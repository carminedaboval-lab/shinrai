extends SceneTree
## Aiming down the sights, for every gun: how long the raise takes, whether the sights stay on the
## line the bullet takes while he breathes, walks and shoots, and what the kick does.
##   godot --headless --path . --fixed-fps 60 --script res://tests/probe_aim_feel.gd [-- --only=uzi,hayate]
##   ... -- --map        in the city: one shot a click, and back on his feet after a fall
##   godot --path . --fixed-fps 60 --resolution 960x540 --script res://tests/probe_aim_feel.gd -- --strips [--only=..]
##                       (windowed) strips of raising, firing and walking into reports/aim/
## The real player on a plain floor. The mouse is never captured.

const ControllerInput := preload("res://scripts/shinrai_input.gd")
const Catalog := preload("res://scripts/extraction_weapon_catalog.gd")
const Player := preload("res://scripts/player.gd")
const Zombie := preload("res://scripts/zombie/zombie.gd")
const GUNS := ["uzi", "akane", "shigure", "kite", "raiden_r56", "tobikage", "hayate", "yuzuru"]
const SIGHTED := [["hayate", "scope_01"], ["raiden_r56", "reflex_01"], ["kite", "prism_01"]]
const WIDE := Vector2i(800, 450)

var passed := 0
var failed := 0
var yard: Node3D
var player: CharacterBody3D
var wall: Node3D


## A target that remembers where it was hit.
class Board extends StaticBody3D:
	var hits: Array[Vector3] = []
	func receive_bullet_hit(_damage: float, _source: Object, at: Vector3, _way: Vector3) -> bool:
		hits.append(at)
		return true


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("AIM_%s %s" % ["PASS" if ok else "FAIL", what])


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _hold(action: String, on: bool) -> void:
	if on: Input.action_press("sr_" + action)
	else: Input.action_release("sr_" + action)


func _solid(body: StaticBody3D, at: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var look := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	look.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.9
	look.material_override = paint
	body.add_child(look)
	body.position = at
	yard.add_child(body)
	return body


func _build() -> void:
	yard = Node3D.new()
	root.add_child(yard)
	current_scene = yard
	_solid(StaticBody3D.new(), Vector3(0, -0.5, -40), Vector3(120, 1, 160), Color(0.40, 0.40, 0.39))
	wall = _solid(Board.new(), Vector3(0, 10, -60), Vector3(60, 24, 1), Color(0.62, 0.60, 0.56))
	player = Player.new()
	player.test_input_override = true
	player.parkour_enabled = true
	player.position = Vector3(0, 0.1, 0)
	yard.add_child(player)
	physics_frame.connect(_keep_input)


func _keep_input() -> void:
	ControllerInput._focused = true
	ControllerInput._release_required = false
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _run() -> void:
	var only: Array = []
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--only="): only = Array(arg.trim_prefix("--only=").split(","))
	if args.has("--map"):
		await _city()
		_finish()
		return
	_build()
	await _ticks(60)
	if args.has("--strips"):
		await _strips(only)
		quit()
		return
	_check(player.aim_pivot != null and player.camera.get_parent() == player.aim_pivot, "the eye hangs from the aim pivot")
	for id: String in GUNS:
		if only.is_empty() or only.has(id): await _gun(id, "")
	for pair: Array in SIGHTED:
		if only.is_empty() or only.has(pair[0]): await _gun(pair[0], pair[1])
	if only.is_empty() or only.has("zombie"): await _zombies()
	_finish()


func _finish() -> void:
	print("AIM_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _equip(id: String, sight: String) -> bool:
	for action: String in ["aim", "fire", "move_forward"]: _hold(action, false)
	var holds := int(Catalog.WEAPONS[id].magazine)
	if not player.apply_weapon_loadout(id, {"optic": sight, "ammo": holds, "reserve": holds * 3, "chambered": true}): return false
	player.global_position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	player.stamina = player.max_stamina
	for i: int in 600:
		await _ticks(1)
		var vm: Node3D = player.uzi_viewmodel
		if i > 130 and not player.weapon_transition_pending and player._weapon_ready_for_input() and not vm._hands_busy(): return true
	return false


## The two sight points as the shot sees them, in the camera's own space.
func _sights() -> PackedVector3Array:
	var vm: Node3D = player.uzi_viewmodel
	var points := PackedVector3Array()
	if vm.has_method("_shot_reference_point") and vm.assembly != null:
		var holder: Node = vm.optic_model if is_instance_valid(vm.optic_model) else vm.assembly
		var names := ["RearSight", "FrontSight"] if is_instance_valid(vm.optic_model) else ["IronRearSight", "IronFrontSight"]
		for each: String in names: points.append(vm._shot_reference_point((holder.get_node(each) as Node3D).global_position))
	else: points = vm.get_sight_world_points()
	return PackedVector3Array([player.camera.to_local(points[0]), player.camera.to_local(points[1])])


## How far the line through the sights is off the line of the eye: degrees.
func _off() -> float:
	var s := _sights()
	return rad_to_deg((s[1] - s[0]).angle_to(Vector3.FORWARD))


## ... and how far the rear sight is from that line, millimetres.
func _aside() -> float:
	var s := _sights()
	return Vector2(s[0].x, s[0].y).length() * 1000.0


func _look() -> Vector2:
	var way: Vector3 = -player.camera.global_transform.basis.z
	return Vector2(rad_to_deg(asin(clampf(way.y, -1.0, 1.0))), rad_to_deg(atan2(-way.x, -way.z)))


func _until_aligned(limit: int) -> int:
	for i: int in limit:
		if player.uzi_viewmodel.is_sight_aligned(): return i
		await _ticks(1)
	return -1


func _gun(id: String, sight: String) -> void:
	var name := id + ("+" + sight if sight != "" else "")
	if not await _equip(id, sight):
		_check(false, name + " comes to hand")
		return
	var spec: Dictionary = player.weapon_definition
	var should := 1.0 / float(spec.ads_speed)

	# The raise.
	_hold("aim", true)
	var zoom_at := -1
	var sights_at := -1
	var half_at := -1
	# "Zoom there" = within the same share of the zoom's travel as 0.15 deg was of 73 -> ~48:
	# a fixed 0.15 deg arrives early with a narrower hip view (the FOV setting, 58.7 default).
	var zoom_near := maxf(absf(preload("res://scripts/shinrai_settings.gd").hip_fov_v() - float(spec.ads_fov)) * 0.006, 0.02)
	for i: int in 120:
		await _ticks(1)
		if half_at < 0 and player._aim_weight() >= 0.5: half_at = i + 1
		if zoom_at < 0 and absf(player.camera.fov - float(spec.ads_fov)) < zoom_near: zoom_at = i + 1
		if sights_at < 0 and _off() < 0.15 and _aside() < 1.0: sights_at = i + 1
		if zoom_at > 0 and sights_at > 0: break
	_check(sights_at > 0 and float(sights_at) / 60.0 <= should + 0.034 and absi(sights_at - zoom_at) <= 4, "%s: sights on the eye %.2f s after the press, zoom there at %.2f s, half way at %.2f s (raise %.2f s)" % [name, sights_at / 60.0, zoom_at / 60.0, half_at / 60.0, should])
	await _ticks(20)

	# Held still: the aim drifts, the sights stay on it.
	var worst := 0.0
	var aside := 0.0
	var low := _look()
	var high := low
	for i: int in 300:
		await _ticks(1)
		worst = maxf(worst, _off())
		aside = maxf(aside, _aside())
		low = low.min(_look())
		high = high.max(_look())
	var drift := (high - low).length()
	_check(worst < 0.15 and aside < 1.0, "%s: held 5 s, sights never more than %.3f degrees and %.2f mm off the eye's line" % [name, worst, aside])
	_check(drift > 0.03 and drift < 0.8, "%s: breathing moves the aim by %.2f degrees in all" % [name, drift])

	# Walking with it up.
	_hold("move_forward", true)
	worst = 0.0
	aside = 0.0
	var pace := 0.0
	for i: int in 110:
		await _ticks(1)
		worst = maxf(worst, _off())
		aside = maxf(aside, _aside())
		pace = maxf(pace, Vector2(player.velocity.x, player.velocity.z).length())
	_hold("move_forward", false)
	_check(worst < 0.15 and aside < 1.0, "%s: walking aimed at %.2f m/s, sights within %.3f degrees and %.2f mm" % [name, pace, worst, aside])
	await _ticks(40)

	# The shot: where the sights point, and what it does to the aim.
	wall.hits.clear()
	var before_pitch: float = player.head.rotation.x
	var eye: Vector3 = player.camera.global_position
	var s := _sights()
	var line: Vector3 = (player.camera.global_transform.basis * (s[1] - s[0])).normalized()
	var rounds: int = player.ammo
	_hold("fire", true)
	await _ticks(1)
	var fired_at := 1
	while player.ammo == rounds and fired_at < 10:
		eye = player.camera.global_position
		s = _sights()
		line = (player.camera.global_transform.basis * (s[1] - s[0])).normalized()
		await _ticks(1)
		fired_at += 1
	_hold("fire", false)
	var rise: Array[float] = []
	worst = _off()
	aside = _aside()
	for i: int in 75:
		rise.append(rad_to_deg(player.head.rotation.x - before_pitch + player.aim_feel._back.x))
		if not player.bolt_cycle_active:
			worst = maxf(worst, _off())
			aside = maxf(aside, _aside())
		await _ticks(1)
	var missed := 99.0
	if not wall.hits.is_empty(): missed = rad_to_deg((wall.hits[0] - eye).angle_to(line))
	_check(missed < 0.2, "%s: the first aimed shot lands %.3f degrees from where the sights point" % [name, missed])
	var top: float = rise.max()
	var top_at := rise.find(top)
	var kept: float = rise.back()
	_check(top > 0.1 and rise[0] < top * 0.92 and top_at >= 1 and kept < top * 0.85 and kept > top * 0.4, "%s: the kick climbs %.2f degrees over %d ticks (first %.2f) and settles to %.2f" % [name, top, top_at + 1, rise[0], kept])
	_check(worst < 0.15 and aside < 1.0, "%s: through the kick the sights keep to %.3f degrees and %.2f mm" % [name, worst, aside])

	# Held through the bolt, and through a reload: the aim comes back by itself.
	if player._uses_manual_bolt():
		while player.bolt_cycle_active: await _ticks(1)
		var after := await _until_aligned(120)
		_check(after >= 0 and after / 60.0 <= should + 0.12, "%s: aim still held, the sights are back %.2f s after the bolt closes" % [name, after / 60.0])
	player.start_reload()
	_check(player.reloading and not player.ads, "%s: a reload takes the gun down" % name)
	for i: int in 600:
		if not player.reloading: break
		await _ticks(1)
	var back := await _until_aligned(150)
	_check(back >= 0 and back / 60.0 <= should + 0.30, "%s: aim still held, the sights are back %.2f s after the reload" % [name, back / 60.0])

	# A shot let go the moment the gun looks aimed.
	_hold("aim", false)
	await _ticks(60)
	_hold("aim", true)
	for i: int in 90:
		await _ticks(1)
		if player._aim_weight() >= 0.97: break
	_check(player._get_shot_spread() < float(spec.spread_ads) * 1.6 + 0.0004, "%s: as soon as it looks aimed it shoots as aimed (spread %.5f, aimed %.5f, hip %.5f)" % [name, player._get_shot_spread(), float(spec.spread_ads), float(spec.spread_hip)])

	# The hand's movement goes as far across the picture as the zoom says.
	await _ticks(20)
	var scale: float = player._aim_look_scale(1.0)
	var wanted: float = tan(deg_to_rad(float(spec.ads_fov)) * 0.5) / tan(deg_to_rad(preload("res://scripts/shinrai_settings.gd").hip_fov_v()) * 0.5) / player._sight_magnification()
	_check(absf(scale - wanted) < 0.01, "%s: the view turns %.2f as fast aimed" % [name, scale])
	_hold("aim", false)
	await _ticks(30)


func _zombies() -> void:
	if not await _equip("raiden_r56", ""):
		_check(false, "a rifle for the zombies")
		return
	var one: CharacterBody3D = Zombie.new()
	one.seed_number = 23
	# Placed before it enters the world: added at the origin it would stand where the player
	# stands, become his floor, and the move to 7 m in one tick would hand him that floor's speed
	# (about 800 m/s), as a moving platform does.
	one.position = Vector3(0, 0.05, -7.0)
	one.rotation.y = PI * 0.5        # side on: its arms reach out to one side
	yard.add_child(one)
	await _ticks(40)
	one.state = Zombie.State.CHASE
	one.body.move_as(1.0)
	await _ticks(40)
	one.set_physics_process(false)
	await _ticks(2)
	var reach := {"gap": 0.0}
	for side: String in ["Left", "Right"]:
		var hand: Vector3 = one.body.bone_at(side + "Hand")
		var gap := Vector2(hand.x - one.global_position.x, hand.z - one.global_position.z).length()
		if gap > float(reach.gap): reach = {"gap": gap, "at": hand, "side": side.to_lower()}
	print("AIM_NOTE reaching hand %.2f m from the middle of the zombie, whose walking shape is %.2f m round" % [reach.gap, Zombie.RADIUS])
	var eye: Vector3 = player.camera.global_position
	var way: Vector3 = ((reach.at as Vector3) - eye).normalized()
	var hit: Dictionary = player._trace_bullet(eye, eye + way * 40.0, player._bullet_exclusions())
	var what: String = str((hit.get("collider") as Node).name) if not hit.is_empty() else "nothing"
	_check(float(reach.gap) > Zombie.RADIUS and what.begins_with("Hit_" + str(reach.side)), "a shot at a reaching hand finds the arm (%s)" % what)

	# Past the neck, inside the old upright shape but clear of the body: it goes by.
	var neck: Vector3 = one.body.bone_at("HeadTop_End") + Vector3(0.26, -0.02, 0)
	var past: Dictionary = player._trace_bullet(eye, eye + (neck - eye).normalized() * 40.0, player._bullet_exclusions())
	_check(past.is_empty() or not str((past.collider as Node).name).begins_with("Hit_") and past.collider != one, "a shot beside the head goes by (%s)" % (str((past.collider as Node).name) if not past.is_empty() else "nothing"))

	# The park's fruit are on the same layer as the parts: they must not stop a bullet.
	var fruit := Area3D.new()
	fruit.collision_layer = 1 << 20
	var ball := CollisionShape3D.new()
	var round_shape := SphereShape3D.new()
	round_shape.radius = 0.2
	ball.shape = round_shape
	fruit.add_child(ball)
	yard.add_child(fruit)
	fruit.global_position = eye + way * 3.0
	await _ticks(2)
	hit = player._trace_bullet(eye, eye + way * 40.0, player._bullet_exclusions())
	what = str((hit.get("collider") as Node).name) if not hit.is_empty() else "nothing"
	_check(what.begins_with("Hit_"), "fruit in the way does not stop it (%s)" % what)
	fruit.queue_free()

	# Shot with the real gun: the marker, then the kill's own.
	_hold("aim", true)
	await _ticks(40)
	await _point_at(one.body.bone_at("Spine2"))
	var marked := await _click(one)
	_check(marked.hit and not marked.kill, "a hit on it shows the hit marker and not the kill's")
	for i: int in 12:
		if not one.is_alive(): break
		await _point_at((one.body.bone_at("Head") + one.body.bone_at("HeadTop_End")) * 0.5)
		marked = await _click(one)
	_check(not one.is_alive() and marked.kill and player.kills > 0, "the shot that ends it shows the kill marker (kills %d)" % player.kills)
	_hold("aim", false)
	one.queue_free()
	await _ticks(10)


func _point_at(at: Vector3) -> void:
	for i: int in 25:
		var way: Vector3 = at - player.camera.global_position
		player.rotation.y = atan2(-way.x, -way.z)
		player.head.rotation.x = atan2(way.y, Vector2(way.x, way.z).length()) - player.aim_pivot.rotation.x
		await _ticks(1)


func _click(_one: Node) -> Dictionary:
	var seen := {"hit": false, "kill": false}
	_hold("fire", true)
	await _ticks(1)
	_hold("fire", false)
	for i: int in 4:
		seen.hit = seen.hit or player.tactical_crosshair._hit > 0.0
		seen.kill = seen.kill or player.tactical_crosshair._kill > 0.0
		await _ticks(1)
	return seen


# ---- in the city --------------------------------------------------------------------------------

func _mouse(button: int, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button as MouseButton
	event.pressed = down
	event.position = Vector2(200, 200)
	Input.parse_input_event(event)


func _city() -> void:
	physics_frame.connect(_keep_input)
	var map: Node = (load("res://scenes/shinrai_map1_blockout.tscn") as PackedScene).instantiate()
	root.add_child(map)
	current_scene = map
	for i: int in 3000:
		await process_frame
		if is_instance_valid(map.player): break
	if not is_instance_valid(map.player):
		_check(false, "the city has a player")
		return
	player = map.player
	player.test_input_override = true
	await _ticks(240)
	_check(player.ammo == player.mag_size and player.reserve >= 60, "he starts with %d in the gun and %d over" % [player.ammo, player.reserve])
	var told := [0]
	player.shot_fired.connect(func() -> void: told[0] += 1)
	var start: int = player.ammo
	for i: int in 5:
		_mouse(MOUSE_BUTTON_LEFT, true)
		await _ticks(2)
		_mouse(MOUSE_BUTTON_LEFT, false)
		await _ticks(20)
	_check(start - player.ammo == 5 and told[0] == 5, "five clicks, %d rounds gone, %d shots" % [start - player.ammo, told[0]])
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _ticks(30)
	_check(player.ads and player.uzi_viewmodel.is_sight_aligned(), "the right button brings the sights up in the city")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	_hold("move_forward", true)
	await _ticks(60 * 5)
	_hold("move_forward", false)
	var fell: Vector3 = player.global_position
	player.take_damage(1000.0)
	_check(not player.alive, "enough damage puts him down")
	await _ticks(60)
	print("AIM_NOTE a second after the fall the eyes are %.2f m up, view rolled %.0f degrees" % [player.camera.global_position.y - player.global_position.y, rad_to_deg(player.aim_pivot.rotation.z)])
	await _ticks(60 * 4)
	var gap: float = player.global_position.distance_to(fell)
	_check(player.alive and player.health >= 100.0 and gap < 80.0 and player.is_on_floor(), "he is up again %.1f m from where he fell, health %.0f, on his feet" % [gap, player.health])
	_check(player.ammo == player.mag_size and absf(player.head.position.y - 1.58) < 0.1 and player.aim_pivot.rotation.length() < 0.02, "with a full magazine and a level view (eyes %.2f m)" % player.head.position.y)
	var from: Vector3 = player.global_position
	_hold("move_forward", true)
	await _ticks(60)
	_hold("move_forward", false)
	_check(player.global_position.distance_to(from) > 1.0, "and he walks: %.1f m in a second" % player.global_position.distance_to(from))


# ---- pictures -----------------------------------------------------------------------------------

func _strips(only: Array) -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://reports/aim"))
	root.size = WIDE
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var air := WorldEnvironment.new()
	air.environment = env
	yard.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 38, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 50.0
	yard.add_child(sun)
	# Something to aim past, and a man's height at 20 m to aim at.
	_solid(StaticBody3D.new(), Vector3(-7, 1.5, -14), Vector3(4, 3, 5), Color(0.50, 0.42, 0.34))
	_solid(StaticBody3D.new(), Vector3(8, 2.5, -26), Vector3(6, 5, 6), Color(0.45, 0.48, 0.44))
	var man: CharacterBody3D = Zombie.new()
	man.seed_number = 23
	yard.add_child(man)
	man.global_position = Vector3(0, 0.05, -20)
	man.rotation.y = PI
	await _ticks(60)
	man.set_physics_process(false)
	for id: String in GUNS:
		if not only.is_empty() and not only.has(id): continue
		if await _equip(id, ""): await _strip(id, "")
	for pair: Array in SIGHTED:
		if only.has(pair[0] + "+" + pair[1]) and await _equip(pair[0], pair[1]): await _strip(pair[0], "_" + pair[1])
	print("AIM_STRIPS_DONE")


func _picture() -> Image:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	if shot.get_size() != WIDE: shot.resize(WIDE.x, WIDE.y, Image.INTERPOLATE_BILINEAR)
	return shot


func _sheet(shots: Array[Image], path: String) -> void:
	var rows := ceili(shots.size() / 4.0)
	var sheet := Image.create(WIDE.x * 4, WIDE.y * rows, false, Image.FORMAT_RGB8)
	for k: int in shots.size(): sheet.blit_rect(shots[k], Rect2i(Vector2i.ZERO, WIDE), Vector2i((k % 4) * WIDE.x, (k / 4) * WIDE.y))
	sheet.save_jpg(path, 0.9)
	print("AIM_STRIP ", path)


func _strip(id: String, tail: String) -> void:
	var out := "res://reports/aim/%s%s_" % [id, tail]
	player.rotation.y = 0.0
	player.head.rotation.x = deg_to_rad(-0.8)
	await _ticks(20)
	var shots: Array[Image] = [await _picture()]
	var last := int(ceil(60.0 / float(player.weapon_definition.ads_speed))) + 3
	_hold("aim", true)
	var next := 1
	for i: int in range(1, last + 1):
		await _ticks(1)
		if i >= int(round(next * last / 7.0)):
			shots.append(await _picture())
			print("AIM_FRAME %s raise tick %d weight %.2f off %.2f deg %.1f mm" % [id, i, player._aim_weight(), _off(), _aside()])
			next += 1
	_sheet(shots, out + "raise.jpg")
	await _ticks(40)
	(await _picture()).save_jpg(out + "sights.jpg", 0.95)
	# One shot, tick by tick.
	shots = [await _picture()]
	var rounds: int = player.ammo
	_hold("fire", true)
	var tick := 0
	while player.ammo == rounds and tick < 10:
		await _ticks(1)
		tick += 1
	_hold("fire", false)
	for i: int in 30:
		if i in [0, 1, 2, 4, 7, 12, 24]:
			shots.append(await _picture())
			print("AIM_FRAME %s shot +%d ticks back %.1f mm, kick %.2f deg, off %.2f deg" % [id, i, (player.uzi_viewmodel._kick as Transform3D).origin.z * 1000.0, rad_to_deg(player.head.rotation.x + player.aim_feel._back.x), _off()])
		await _ticks(1)
	_sheet(shots, out + "shot.jpg")
	while player.bolt_cycle_active: await _ticks(1)
	await _ticks(60)
	# A stride and a half, aimed.
	shots = []
	_hold("move_forward", true)
	await _ticks(30)
	for i: int in 8:
		shots.append(await _picture())
		await _ticks(8)
	_hold("move_forward", false)
	_sheet(shots, out + "walk.jpg")
	_hold("aim", false)
	await _ticks(40)
