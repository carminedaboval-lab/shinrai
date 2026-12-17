extends SceneTree
## In-game aimed views through every real-counterpart sight (docs/SIGHTS.md), in the Map 1 city,
## with a still zombie 22 m down the street to read the reticle against.
##   godot --path . --resolution 1600x900 --script res://tests/sight_ads_capture.gd -- --spawn=100,448.5,-90 [--night] [--only=raiden_r56]
## Writes reports/optics/ads_<gun>_<sight>_<day|night>[_<power>x].jpg and prints CAPTURE_ lines.

const ControllerInput := preload("res://scripts/shinrai_input.gd")
const Catalog := preload("res://scripts/extraction_weapon_catalog.gd")
const Zombie := preload("res://scripts/zombie/zombie.gd")
const GUNS := ["akane", "raiden_r56", "hayate"]
const OUT := "res://reports/optics"

var map: Node
var player: CharacterBody3D
var aiming := false


func _initialize() -> void:
	_run.call_deferred()


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _hold_aim() -> void:
	if not is_instance_valid(player): return
	ControllerInput._focused = true
	ControllerInput._release_required = false
	if aiming: Input.action_press("sr_aim")
	else: Input.action_release("sr_aim")


func _shot(file: String) -> void:
	await _ticks(3)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(OUT.path_join(file))
	root.get_texture().get_image().save_jpg(path, 0.92)
	print("CAPTURE_SAVED ", path)


func _run() -> void:
	var night := OS.get_cmdline_user_args().has("--night")
	var only: Array = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = Array(arg.trim_prefix("--only=").split(","))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	map = (load("res://scenes/shinrai_map1_blockout.tscn") as PackedScene).instantiate()
	root.add_child(map)
	current_scene = map
	for i: int in 900:
		await process_frame
		if is_instance_valid(map.get("player")): break
	player = map.get("player")
	if player == null:
		print("CAPTURE_FAIL no player")
		quit(1)
		return
	player.test_input_override = true
	physics_frame.connect(_hold_aim)
	await _ticks(240)                      # the street around him built
	var eye: Vector3 = player.global_position
	var ahead := -player.global_basis.z
	var spot: Vector3 = eye + ahead * 22.0
	var still: CharacterBody3D = Zombie.new()
	still.seed_number = 23
	var ground: Vector3 = map.on_ground(spot.x, spot.z, 0.05)
	still.position = ground
	still.rotation.y = player.rotation.y + PI * 0.5
	map.add_child(still)
	await _ticks(40)
	still.body.move_as(1.0)
	await _ticks(20)
	still.set_physics_process(false)
	print("CAPTURE_NOTE zombie put at %s, now at %s" % [str(ground), str(still.global_position)])
	var stamp := "night" if night else "day"
	for gun: String in GUNS:
		if not only.is_empty() and not only.has(gun): continue
		for sight: String in Catalog.offered_optics(gun):
			if not Catalog.OPTICS[sight].has("real_counterpart"): continue
			aiming = false
			var holds := int(Catalog.WEAPONS[gun].magazine)
			if not player.apply_weapon_loadout(gun, {"optic": sight, "ammo": holds, "reserve": holds * 3, "chambered": true}):
				print("CAPTURE_FAIL could not fit %s to %s" % [sight, gun])
				continue
			await _ticks(200)
			# At the zombie's chest where it was put (not where it is now: it is only scenery).
			var look: Vector3 = ground + Vector3.UP * 1.35 - player.camera.global_position
			player.rotation.y = atan2(-look.x, -look.z)
			player.head.rotation.x = asin(clampf(look.normalized().y, -1.0, 1.0))
			player.aim_feel.motion = 0.0
			aiming = true
			await _ticks(90)
			var steps: Array = player.uzi_viewmodel.get_zoom_steps() if player.uzi_viewmodel.has_method("get_zoom_steps") else [1.0]
			if steps.size() > 1:
				while player.uzi_viewmodel.step_zoom(-1): pass
				await _ticks(30)
				await _shot("ads_%s_%s_%s_%sx.jpg" % [gun, sight, stamp, String.num(float(steps[0]), 0)])
				while player.uzi_viewmodel.step_zoom(1): pass
				await _ticks(30)
				await _shot("ads_%s_%s_%s_%sx.jpg" % [gun, sight, stamp, String.num(float(steps.back()), 0)])
			else:
				await _shot("ads_%s_%s_%s.jpg" % [gun, sight, stamp])
			print("CAPTURE_NOTE %s + %s: eye relief %.0f mm, fov %.1f, aligned %s" % [gun, sight, float(player.uzi_viewmodel.get_ads_eye_relief()) * 1000.0, player.camera.fov, str(player.uzi_viewmodel.is_sight_aligned())])
			aiming = false
			player.aim_feel.motion = 1.0
			await _ticks(30)
	print("CAPTURE_DONE")
	quit(0)
