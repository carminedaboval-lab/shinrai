extends SceneTree
## In-game hip and aimed views of the RAIDEN / R-56 (M4A1) in the Map 1 street, for judging its
## wear and finish where the eye actually sees them (irons and chosen sights, day or night).
##   godot --path . --resolution 1600x900 --fixed-fps 60 --script res://tests/raiden_wear_ads.gd -- --out=<dir> [--sights=,aimpoint_t2] [--night] [--tag=before]
## Writes <out>/<tag>_<sight|irons>_<day|night>_<hip|ads>.png and prints RWEAR_ lines.

const ControllerInput := preload("res://scripts/shinrai_input.gd")
const Catalog := preload("res://scripts/extraction_weapon_catalog.gd")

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


func _shot(dir: String, file: String) -> void:
	await _ticks(3)
	await RenderingServer.frame_post_draw
	var path := dir.path_join(file)
	root.get_texture().get_image().save_png(path)
	print("RWEAR_SAVED ", path)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var night := args.has("--night")
	var out := OS.get_user_data_dir().path_join("raiden_wear")
	var tag := "shot"
	var sights: Array = ["", "aimpoint_t2"]
	for arg: String in args:
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--tag="): tag = arg.trim_prefix("--tag=")
		if arg.begins_with("--sights="): sights = Array(arg.trim_prefix("--sights=").split(","))
	DirAccess.make_dir_recursive_absolute(out)
	map = (load("res://scenes/shinrai_map1_blockout.tscn") as PackedScene).instantiate()
	root.add_child(map)
	current_scene = map
	for i: int in 900:
		await process_frame
		if is_instance_valid(map.get("player")): break
	player = map.get("player")
	if player == null:
		print("RWEAR_FAIL no player")
		quit(1)
		return
	player.test_input_override = true
	physics_frame.connect(_hold_aim)
	await _ticks(240)
	var stamp := "night" if night else "day"
	var t_frame := 0.0
	for sight: String in sights:
		aiming = false
		var holds := int(Catalog.WEAPONS["raiden_r56"].magazine)
		if not player.apply_weapon_loadout("raiden_r56", {"optic": sight, "ammo": holds, "reserve": holds * 3, "chambered": true}):
			print("RWEAR_FAIL could not fit '%s'" % sight)
			continue
		await _ticks(200)
		# Look a little down the street and slightly toward the sun side so the
		# receiver top catches the light the way it does in play.
		player.head.rotation.x = deg_to_rad(-2.0)
		player.aim_feel.motion = 0.0
		var name := sight if not sight.is_empty() else "irons"
		await _shot(out, "%s_%s_%s_hip.png" % [tag, name, stamp])
		aiming = true
		await _ticks(90)
		await _shot(out, "%s_%s_%s_ads.png" % [tag, name, stamp])
		# Frame time while aimed (rendering included), averaged over 120 frames.
		var t0 := Time.get_ticks_usec()
		await _ticks(120)
		t_frame = float(Time.get_ticks_usec() - t0) / 120000.0
		print("RWEAR_FRAME %s %s %.2f ms (fps %.0f)" % [name, stamp, t_frame, Engine.get_frames_per_second()])
		aiming = false
		player.aim_feel.motion = 1.0
		await _ticks(30)
	print("RWEAR_DONE")
	quit(0)
