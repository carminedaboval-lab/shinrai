extends SceneTree
## Close-ups of the RAIDEN / R-56 finish and wear (no map boot): the views the eye
## sees over the gun when aimed, and the controls the hands wear.
##   godot --path . --fixed-fps 60 --script res://tests/raiden_wear_closeups.gd -- --out=<dir> [--tag=x] [--night]
## Gun frame: metres, -X forward (muzzle), +Y up, right side = -Z.

const SCENE := "res://assets/weapons/raiden_r56/raiden_r56_weapon.tscn"
const SIZE := Vector2i(1600, 1000)

var viewport: SubViewport
var camera: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="): return a.trim_prefix("--" + name + "=")
	return fallback


func _run() -> void:
	var out := _arg("out", OS.get_user_data_dir().path_join("raiden_closeups"))
	var tag := _arg("tag", "shot")
	var night := OS.get_cmdline_user_args().has("--night")
	DirAccess.make_dir_recursive_absolute(out)
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = 0.02
	if night:
		sm.sky_top_color = Color(0.02, 0.025, 0.04)
		sm.sky_horizon_color = Color(0.05, 0.05, 0.06)
		sm.ground_bottom_color = Color(0.01, 0.01, 0.01)
		sm.ground_horizon_color = Color(0.03, 0.03, 0.035)
		env.ambient_light_energy = 0.4
	else:
		sm.sky_top_color = Color(0.45, 0.58, 0.78)
		sm.sky_horizon_color = Color(0.75, 0.76, 0.76)
		sm.ground_bottom_color = Color(0.18, 0.17, 0.16)
		sm.ground_horizon_color = Color(0.42, 0.41, 0.39)
		env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	viewport.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 140, 0)
	sun.light_energy = 0.08 if night else 2.2
	sun.light_color = Color(0.7, 0.78, 1.0) if night else Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 3.0
	viewport.add_child(sun)
	if night:
		# A street lamp up and to the right, sodium-warm.
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.6, 1.6, -1.2)
		lamp.omni_range = 6.0
		lamp.light_energy = 2.5
		lamp.light_color = Color(1.0, 0.72, 0.42)
		lamp.shadow_enabled = true
		viewport.add_child(lamp)
	camera = Camera3D.new()
	camera.near = 0.005
	viewport.add_child(camera)
	camera.current = true
	var gun := (load(SCENE) as PackedScene).instantiate() as Node3D
	viewport.add_child(gun)
	await process_frame
	for mesh: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		var m := mesh.get_surface_override_material(0) as ShaderMaterial
		print("RCLOSE_MESH %s surfaces=%d masks=%s masks2=%s" % [mesh.name, mesh.mesh.get_surface_count(),
			str(m.get_shader_parameter("use_masks")) if m else "-", str(m.get_shader_parameter("use_masks2")) if m else "-"])
		var arr := mesh.mesh.surface_get_arrays(0)
		var uvs = arr[Mesh.ARRAY_TEX_UV]
		if uvs != null and uvs.size() > 0:
			var lo := Vector2(9, 9)
			var hi := Vector2(-9, -9)
			for uv: Vector2 in uvs:
				lo = lo.min(uv)
				hi = hi.max(uv)
			print("RCLOSE_UV %s n=%d %s..%s" % [mesh.name, uvs.size(), str(lo), str(hi)])
		else:
			print("RCLOSE_UV %s none" % mesh.name)
	if OS.get_cmdline_user_args().has("--debugmask"):
		# Show the cause-baked mask itself (R polish, G carbon, B brass) unlit.
		for mesh: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
			var m := mesh.get_surface_override_material(0) as ShaderMaterial
			if m == null: continue
			var dbg := StandardMaterial3D.new()
			dbg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dbg.albedo_texture = m.get_shader_parameter("wear_masks2")
			mesh.material_override = dbg
	if OS.get_cmdline_user_args().has("--debugsoot"):
		var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color(0, 1, 0))
		var tex := ImageTexture.create_from_image(img)
		for mesh: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
			var m := mesh.get_surface_override_material(0) as ShaderMaterial
			if m != null and str(mesh.name) == "Barrel":
				m.set_shader_parameter("wear_masks2", tex)
				print("RCLOSE_SOOT ", m.get_shader_parameter("use_masks2"), " ", m.shader.resource_path)
	if OS.get_cmdline_user_args().has("--probe"):
		quit(0)
		return
	var rear: Vector3 = (gun.get_node("IronRearSight") as Node3D).position
	var views := [
		# name, eye, target, fov
		["eye_irons", rear + Vector3(0.085, 0.0, 0.0), rear + Vector3(-1.0, 0.0, 0.0), 48.0],
		["eye_over", rear + Vector3(0.10, 0.012, -0.006), Vector3(-0.1, 0.03, 0.0), 48.0],
		["upper_right", Vector3(0.10, 0.11, -0.16), Vector3(-0.02, 0.04, -0.005), 30.0],
		["upper_top", Vector3(0.16, 0.16, -0.05), Vector3(0.06, 0.06, 0.0), 32.0],
		["lower_left", Vector3(0.05, 0.02, 0.20), Vector3(0.02, 0.0, 0.0), 32.0],
		["stock_cheek", Vector3(0.48, 0.12, 0.14), Vector3(0.30, 0.04, 0.0), 32.0],
		["handguard_rear", Vector3(-0.10, 0.12, -0.18), Vector3(-0.19, 0.05, 0.0), 32.0],
		["muzzle", Vector3(-0.38, 0.10, -0.12), Vector3(-0.44, 0.057, 0.0), 30.0],
	]
	for v: Array in views:
		camera.fov = v[3]
		camera.look_at_from_position(v[1], v[2], Vector3.UP)
		for i: int in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := out.path_join("%s_%s_%s.png" % [tag, v[0], "night" if night else "day"])
		viewport.get_texture().get_image().save_png(path)
		print("RCLOSE_SAVED ", path)
	print("RCLOSE_DONE")
	quit(0)
