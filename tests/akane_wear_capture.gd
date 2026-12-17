extends SceneTree
## AKANE wear review (tools/weapon_real/akane_wear.py).
##   Bench close-ups (no map):  godot --path . --script res://tests/akane_wear_capture.gd -- --out=<dir> [--tag=after]
##   Aimed in the Map 1 street: add --aimed [--night]: RMR and iron sights, what the eye sees.
## Writes <out>/akane_<view>_<tag>.png and prints CAPTURE_ lines. Cameras are fixed, so
## before/after shots line up pixel for pixel.

const ControllerInput := preload("res://scripts/shinrai_input.gd")
const Catalog := preload("res://scripts/extraction_weapon_catalog.gd")
const SIZE := Vector2i(1600, 1000)

var out_dir := ""
var tag := "after"
var player: CharacterBody3D
var aiming := false


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.trim_prefix("--" + name + "=")
	return fallback


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _run() -> void:
	out_dir = _arg("out", ProjectSettings.globalize_path("user://akane_wear"))
	tag = _arg("tag", "after")
	DirAccess.make_dir_recursive_absolute(out_dir)
	if OS.get_cmdline_user_args().has("--aimed"):
		await _aimed(OS.get_cmdline_user_args().has("--night"))
	else:
		await _bench()
	print("CAPTURE_DONE")
	quit(0)


# ------------------------------------------------------------------ bench ----
func _bench() -> void:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var stage := Node3D.new()
	vp.add_child(stage)
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.52, 0.72)
	sky_mat.sky_horizon_color = Color(0.70, 0.72, 0.74)
	sky_mat.ground_bottom_color = Color(0.16, 0.15, 0.14)
	sky_mat.ground_horizon_color = Color(0.42, 0.41, 0.39)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 3.0
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	stage.add_child(sun)
	var cam := Camera3D.new()
	cam.near = 0.004
	stage.add_child(cam)
	cam.current = true
	var gun := (load("res://assets/weapons/akane/akane_weapon.tscn") as PackedScene).instantiate() as Node3D
	var before := _arg("before", "")
	if not before.is_empty():
		# An archived build (glb + baked masks on disk, outside the project) with the
		# shared finish it shipped with, in the same scene and markers.
		gun.set_script(load("res://scripts/weapon_real_finish.gd"))
		var old_geo := gun.get_node("Geometry")
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(before.path_join("akane_geometry.glb"), state)
		var geo := doc.generate_scene(state) as Node3D
		for child in old_geo.get_children():
			if child.name == &"Slide":
				for inlay in child.get_children():
					if inlay is MeshInstance3D and inlay.name == &"SlideInlays":
						inlay.reparent(geo.get_node("Slide"), false)
		gun.remove_child(old_geo)
		old_geo.free()
		geo.name = "Geometry"
		gun.add_child(geo)
		stage.add_child(gun)
		preload("res://scripts/weapon_real_finish.gd").apply(geo, "")
		for mesh: MeshInstance3D in geo.find_children("*", "MeshInstance3D", true, false):
			var png := before.path_join("baked/%s_masks.png" % mesh.name)
			if not FileAccess.file_exists(png):
				continue
			var tex := ImageTexture.create_from_image(Image.load_from_file(png))
			for s in mesh.get_surface_override_material_count():
				var m := mesh.get_surface_override_material(s) as ShaderMaterial
				if m != null:
					m = m.duplicate()
					m.set_shader_parameter("use_masks", true)
					m.set_shader_parameter("wear_masks", tex)
					mesh.set_surface_override_material(s, m)
	else:
		stage.add_child(gun)
	var socket := gun.get_node("OpticSocket") as Node3D
	var optic := (load(Catalog.OPTICS["rmr"].scene) as PackedScene).instantiate() as Node3D
	socket.add_child(optic)
	# The socket's local +Z points at the muzzle (rotated -90 degrees about Y).
	optic.position = Vector3(0, 0, Catalog.rail_offset("akane", "rmr"))
	await _ticks(6)
	var r := (gun.get_node("IronRearSight") as Node3D).global_position
	var f := (gun.get_node("IronFrontSight") as Node3D).global_position
	var port := (gun.get_node("EjectionPort") as Node3D).global_position
	var muzzle := (gun.get_node("Muzzle") as Node3D).global_position
	var grip := (gun.get_node("GripRight") as Node3D).global_position
	var views := [
		# Behind the slide, on the sight line, 12 cm out: the face of the slide close up.
		["eye_close", r + Vector3(0.12, 0.012, 0.0), r + Vector3(-0.06, -0.006, 0.0), 34.0, true],
		["eye_close_noptic", r + Vector3(0.12, 0.012, 0.0), r + Vector3(-0.06, -0.006, 0.0), 34.0, false],
		["rear_quarter", r + Vector3(0.11, 0.06, -0.06), r + Vector3(-0.03, -0.012, 0.0), 36.0, false],
		["top_rear", r + Vector3(0.20, 0.24, 0.0), r.lerp(f, 0.45) + Vector3(0, -0.02, 0), 32.0, true],
		["left_rear", r + Vector3(-0.03, 0.0, 0.17), r + Vector3(-0.045, -0.025, 0.0), 32.0, false],
		["right_port", port + Vector3(0.0, 0.02, -0.17), port + Vector3(0.01, -0.012, 0.0), 30.0, false],
		["muzzle", muzzle + Vector3(-0.10, 0.03, -0.05), muzzle + Vector3(0.02, -0.01, 0.0), 30.0, false],
		["grip_back", grip + Vector3(0.16, 0.02, -0.08), grip + Vector3(0.0, -0.02, 0.0), 34.0, false],
		["left_grip", grip + Vector3(0.0, 0.0, 0.22), grip + Vector3(-0.01, -0.01, 0.0), 34.0, false],
		["mag_base", grip + Vector3(-0.08, -0.16, -0.09), grip + Vector3(0.0, -0.08, 0.0), 32.0, false],
	]
	for v: Array in views:
		optic.visible = v[4]
		cam.fov = v[3]
		cam.global_position = v[1]
		cam.look_at(v[2], Vector3.UP)
		await _ticks(8)
		await RenderingServer.frame_post_draw
		var path: String = out_dir.path_join("akane_%s_%s.png" % [v[0], tag])
		vp.get_texture().get_image().save_png(path)
		print("CAPTURE_SAVED ", path)


# ------------------------------------------------------------------ aimed ----
func _hold_aim() -> void:
	if not is_instance_valid(player): return
	ControllerInput._focused = true
	ControllerInput._release_required = false
	if aiming: Input.action_press("sr_aim")
	else: Input.action_release("sr_aim")


func _aimed(night: bool) -> void:
	var map := (load("res://scenes/shinrai_map1_blockout.tscn") as PackedScene).instantiate()
	root.add_child(map)
	current_scene = map
	for i: int in 900:
		await process_frame
		if is_instance_valid(map.get("player")): break
	player = map.get("player")
	if player == null:
		print("CAPTURE_FAIL no player")
		return
	player.test_input_override = true
	physics_frame.connect(_hold_aim)
	await _ticks(240)
	# Same aim point as tests/sight_ads_capture.gd: chest height 22 m down the street.
	var ground: Vector3 = map.on_ground(player.global_position.x - player.global_basis.z.x * 22.0, player.global_position.z - player.global_basis.z.z * 22.0, 0.05)
	var stamp := "night" if night else "day"
	for sight: String in ["rmr", ""]:
		aiming = false
		var holds := int(Catalog.WEAPONS["akane"].magazine)
		if not player.apply_weapon_loadout("akane", {"optic": sight, "ammo": holds, "reserve": holds * 3, "chambered": true}):
			print("CAPTURE_FAIL loadout ", sight)
			continue
		await _ticks(200)
		var look: Vector3 = ground + Vector3.UP * 1.35 - player.camera.global_position
		player.rotation.y = atan2(-look.x, -look.z)
		player.head.rotation.x = asin(clampf(look.normalized().y, -1.0, 1.0))
		player.aim_feel.motion = 0.0
		aiming = true
		await _ticks(90)
		await RenderingServer.frame_post_draw
		var path: String = out_dir.path_join("akane_aimed_%s_%s_%s.png" % [sight if sight != "" else "irons", stamp, tag])
		root.get_texture().get_image().save_png(path)
		print("CAPTURE_SAVED ", path)
		aiming = false
		player.aim_feel.motion = 1.0
		await _ticks(30)
