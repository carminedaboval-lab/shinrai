extends SceneTree
## What the player sees and where his hands are, for every move: eight frames across each one,
## from his own eyes, side by side in one picture.
##   godot --path . --fixed-fps 60 --resolution 960x540 --script res://tests/player_moves_capture.gd -- [--only=a,b] [--bodycam] [--side] [--out=res://reports/parkour]
## --side looks at him from beside instead (his whole body shown), --fine takes every tick of
## the first half second. The yard loads in seconds and the mouse is never captured.

const Course := preload("res://tests/player_moves_course.gd")
const WIDE := Vector2i(640, 360)

var yard: Node3D
var body: CharacterBody3D
var side_view: Camera3D


func _initialize() -> void:
	call_deferred("_run")


func _grain(light: Color, dark: Color, seed_number: int) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_number
	noise.frequency = 0.02
	noise.fractal_octaves = 5
	var image := noise.get_seamless_image(512, 512)
	var out := Image.create(512, 512, false, Image.FORMAT_RGB8)
	for y: int in 512:
		for x: int in 512: out.set_pixel(x, y, dark.lerp(light, image.get_pixel(x, y).r))
	out.generate_mipmaps()
	var made := StandardMaterial3D.new()
	made.albedo_texture = ImageTexture.create_from_image(out)
	made.uv1_triplanar = true
	made.uv1_world_triplanar = true
	made.uv1_scale = Vector3(0.4, 0.4, 0.4)
	made.roughness = 0.9
	return made


func _run() -> void:
	var only: Array = []
	var out_dir := "res://reports/parkour"
	var bodycam := false
	var side := false
	var fine := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = Array(arg.trim_prefix("--only=").split(","))
		if arg.begins_with("--out="): out_dir = arg.trim_prefix("--out=")
		if arg == "--bodycam": bodycam = true
		if arg == "--side": side = true
		if arg == "--fine": fine = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	yard = Node3D.new()
	root.add_child(yard)
	current_scene = yard
	root.size = WIDE
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	var world := WorldEnvironment.new()
	world.environment = env
	yard.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 38, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	yard.add_child(sun)
	Course.build(yard, [], _grain(Color(0.66, 0.64, 0.60), Color(0.50, 0.49, 0.47), 3), _grain(Color(0.38, 0.38, 0.38), Color(0.27, 0.27, 0.28), 8))
	body = Course.player(yard)
	side_view = Camera3D.new()
	side_view.fov = 50.0
	yard.add_child(side_view)
	for i: int in 90: await process_frame
	if bodycam: body.bodycam.toggle()
	if side:
		for node: Node in body.find_children("*", "UrbanExplorerBody", true, false): node.queue_free()
		for child: Node in body.get_children():
			if child.has_method("set_first_person"): child.set_first_person(false)
		side_view.make_current()
	for n: int in Course.LANES.size():
		var lane: Dictionary = Course.LANES[n]
		if only.is_empty() or only.has(lane.id): await _strip(n, lane, out_dir, ("_bodycam" if bodycam else "") + ("_side" if side else "") + ("_fine" if fine else ""), side, fine)
	Course.let_go()
	print("MOVES_CAPTURE_DONE")
	quit()


func _strip(n: int, lane: Dictionary, out_dir: String, tail: String, side: bool, fine: bool) -> void:
	Course.place(body, n)
	for i: int in 20: await physics_frame
	body.parkour.moves_done.clear()
	var state := {}
	var t := 0.0
	var shots: Array[Image] = []
	var notes: Array[String] = []
	var since := -1.0
	while t < float(lane.time):
		Course.drive(lane, state, body.global_position.z, t)
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
		var on: bool = body.parkour.moves_done.has(lane.expect) or (lane.has("also") and body.parkour.moves_done.has(lane.also))
		if not on: continue
		if since < 0.0: since = 0.0
		since += 1.0 / 60.0
		# (A lane that stops on the hang: crouch pressed once, part-way up.)
		if lane.has("crouch_since"): body._controller_crouch = since >= float(lane.crouch_since) and since < float(lane.crouch_since) + 0.06
		# (Forward held at a hang climbs on: a lane that hangs lets go of it once the climb starts.)
		if lane.has("hold_for"): state.stop = true
		# (A lane that aims part-way up: the gun comes up in one hand and fires.)
		if lane.has("aim_at") and since >= float(lane.aim_at): Input.action_press("sr_aim")
		if lane.has("fire_at"):
			if since >= float(lane.fire_at) and since < float(lane.fire_at) + 0.1: Input.action_press("sr_fire")
			else: Input.action_release("sr_fire")
		if lane.has("feet") and not body.parkour.busy() and body.is_on_floor(): state.stop = true
		if body.parkour.show == "" and since > 0.4: break
		if side:
			side_view.global_position = body.global_position + Vector3(3.2, 1.2, -0.3)
			side_view.look_at(body.global_position + Vector3(0, 0.9, -0.3))
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		if shot.get_size() != WIDE: shot.resize(WIDE.x, WIDE.y, Image.INTERPOLATE_BILINEAR)
		shots.append(shot)
		var hands: Node3D = body.parkour_hands
		notes.append("%.2f s %s stow %.2f on %s miss %.2f %.2f wrist %.0f %.0f ends %s eye %.2f" % [body.parkour.show_time, body.parkour.show, body.parkour.stow, hands.on_world, hands.misses[0], hands.misses[1], hands.wrists[0], hands.wrists[1], hands.ends_seen, body.camera.global_position.y])
	Input.action_release("sr_aim")
	Input.action_release("sr_fire")
	if shots.is_empty():
		print("MOVES_CAPTURE_NONE ", lane.id, " ", body.parkour.moves_done)
		return
	var many := mini(8, shots.size())
	var last := float(shots.size() - 1) if not fine else minf(24.0, float(shots.size() - 1))
	var sheet := Image.create(WIDE.x * 4, WIDE.y * 2, false, Image.FORMAT_RGB8)
	for k: int in many:
		var which := int(round(lerpf(1.0, last, float(k) / float(maxi(many - 1, 1)))))
		which = clampi(which, 0, shots.size() - 1)
		sheet.blit_rect(shots[which], Rect2i(Vector2i.ZERO, WIDE), Vector2i((k % 4) * WIDE.x, (k / 4) * WIDE.y))
		print("MOVES_FRAME %s %d %s" % [lane.id, k, notes[which]])
	sheet.save_jpg("%s/%s%s.jpg" % [out_dir, lane.id, tail], 0.9)
