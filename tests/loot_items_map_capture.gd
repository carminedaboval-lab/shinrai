extends SceneTree
## Part B of the loot slice in the real Map 1, at the zombie-fight spawn: the crowbar in the hand,
## gloves on, the bag screen, and what drawing the bar costs to render (same camera, gun vs bar).
##   godot --fixed-fps 60 --resolution 1600x900 --path . --script res://tests/loot_items_map_capture.gd -- --spawn=100,448.5,-90 [--night] --out=<dir>
## Prints LOOT_VIEW_COST lines (GPU and CPU ms, averaged over 40 frames) and writes PNGs.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const LootApi := preload("res://scripts/loot/loot_api.gd")

var out := "user://loot_items_capture"
var tag := "day"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg == "--night": tag = "night"
	_run.call_deferred()


func frames(n: int) -> void:
	for i: int in n:
		await physics_frame
		await process_frame


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.size = Vector2i(1600, 900)
	DirAccess.make_dir_recursive_absolute(out)
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	root.add_child(map)
	current_scene = map
	await frames(30)
	var player: Node3D = map.get("player")
	if player == null:
		print("LOOT_CAPTURE no player")
		quit(1)
		return
	player.set("test_input_override", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Let the houses near the spawn come in and the gun settle.
	await frames(360)
	var bag: Node = get_first_node_in_group(LootApi.GROUP_INVENTORY)
	var screen: Node = get_first_node_in_group(LootApi.GROUP_UI)
	var hold: Node = player.get("camera").find_child("LootToolHold", false, false)
	print("LOOT_CAPTURE parts bag=%s screen=%s hold=%s" % [bag != null, screen != null, hold != null])
	var gun_cost: Array = await _cost()
	print("LOOT_VIEW_COST %s gun gpu_ms=%.2f cpu_ms=%.2f draws=%d" % [tag, gun_cost[0], gun_cost[1], gun_cost[2]])
	await _shot("gun_" + tag)
	bag.add_item(LootApi.item("crowbar", 1, 0.86))
	bag.add_item(LootApi.item("bandage", 2))
	bag.add_item(LootApi.item("gloves_work_thin"))
	hold.draw("crowbar")
	await frames(60)
	var bar_cost: Array = await _cost()
	print("LOOT_VIEW_COST %s crowbar gpu_ms=%.2f cpu_ms=%.2f draws=%d" % [tag, bar_cost[0], bar_cost[1], bar_cost[2]])
	await _shot("crowbar_" + tag)
	for n: int in bag.entries.size():
		if str(bag.entries[n].id) == "gloves_work_thin":
			bag.wear_gloves_at(n)
			break
	await frames(30)
	await _shot("crowbar_knit_gloves_" + tag)
	hold.swing()
	for f: int in 40:
		await frames(1)
		if float(hold.get("_swing")) >= 0.27:
			await _shot("crowbar_strike_" + tag)
			break
	await frames(60)
	screen.open_bag()
	await frames(4)
	await _shot("bag_" + tag)
	screen.close()
	print("LOOT_CAPTURE done")
	quit(0)


func _cost() -> Array:
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var gpu := 0.0
	var cpu := 0.0
	for i: int in 40:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	return [gpu / 40.0, cpu / 40.0, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))]


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null: return
	image.save_png(out.path_join(label + ".png"))
	print("SHOT ", out.path_join(label + ".png"))
