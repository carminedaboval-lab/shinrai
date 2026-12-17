extends SceneTree
## Pictures inside the furnished houses and shops of the loot slice (part A), from where a
## player would stand: each camera is put in front of one container, as far back as the room
## allows (measured with a ray against the built house), at eye height, looking at it.
##   godot --path . --resolution 1600x900 --fixed-fps 60 --script res://tests/loot_furnish_capture.gd
##   ... -- --night          the same cameras at night
##   ... -- --no-furnish     the same cameras with the houses as they were (a before picture)
## Writes reports/loot_slice/furnish_<view>[_night][_before].jpg and prints MAP1_VIEW_COST lines.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const World := preload("res://scripts/map1/map1_world.gd")
const OUT := "reports/loot_slice"

## [view name, box, container kind to look at, which one of that kind (0 = first)]
const VIEWS := [
	["kitchen", 781, "fridge", 0],
	["kitchen_b", 4398, "wall_cupboard", 0],
	["lounge", 4398, "tv_cabinet", 0],
	["washstand", 1729, "mirror_cabinet", 0],
	["store_room", 1729, "shelves", 0],
	["bedroom", 4392, "wardrobe", 0],
	["washitsu", 1731, "tansu", 0],
	["genkan", 4419, "shoe_cupboard", 0],
	["shop_stripped", 2301, "shop_shelves", 0],
	["shop_counter", 2301, "shop_counter", 0],
	["aid_post", 1734, "medical_case", 0],
	["back_room", 1710, "staff_locker", 0],
	["konbini", 2056, "cold_case", 0],
	["gun_safe", 1731, "gun_safe", 0],
]

var map: Node3D
var world: Node3D
var camera: Camera3D
var only: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--views="): only = arg.trim_prefix("--views=").split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT))
	map = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	if "--night" in OS.get_cmdline_user_args(): map.night = true
	root.add_child(map)
	world = map.world
	camera = Camera3D.new()
	camera.far = 20000.0
	root.add_child(camera)
	camera.make_current()
	world.set_viewer(camera, null)
	for i: int in 12: await process_frame
	var suffix := ("_night" if "--night" in OS.get_cmdline_user_args() else "") + ("_before" if "--no-furnish" in OS.get_cmdline_user_args() else "")
	# The street at the spawn, for what the furniture costs to draw where the most furnished
	# houses are in view: [name, eye x, z, height, target x, z, height].
	for street: Array in [["street_spawn", 99.0, 447.5, 1.7, 155.0, 448.0, 2.5], ["street_long", 34.0, 411.0, 1.7, 190.0, 411.0, 3.0], ["street_roof", 96.0, 470.0, 15.0, 128.0, 441.0, 2.0]]:
		if not only.is_empty() and not only.has(str(street[0])): continue
		camera.global_position = map.on_ground(float(street[1]), float(street[2]), float(street[3]))
		camera.look_at(map.on_ground(float(street[4]), float(street[5]), float(street[6])))
		camera.fov = 73.0
		camera.near = 0.1
		world.cut()
		for i: int in 4: await process_frame
		var waited := 0
		while (world.covered or world.fade > 0.0) and waited < 900:
			await process_frame
			waited += 1
		for i: int in 150: await process_frame
		var cost: Array = await _cost()
		print("MAP1_VIEW_COST %s%s gpu_ms=%.2f cpu_ms=%.2f draws=%d prims=%d looks=%d full=%d" % [street[0], suffix, cost[0], cost[1], cost[2], cost[3], world.count(World.Level.LOOK), world.count(World.Level.FULL)])
		root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path("res://%s/furnish_%s%s.jpg" % [OUT, street[0], suffix]), 0.9)
	for view: Array in VIEWS:
		if not only.is_empty() and not only.has(str(view[0])): continue
		var plan: Dictionary = world.site(int(view[1]))
		if not bool(plan.get("ok", false)):
			print("LOOT_CAPTURE %s: box %d cannot be made" % [view[0], view[1]])
			continue
		# The container to look at. With --no-furnish there are none: take the furnished plan's
		# figures from a second planning of the same house.
		var entry := _entry(plan, str(view[2]), int(view[3]))
		if entry.is_empty():
			var furnish := load("res://scripts/loot/furnish/map1_house_furnish.gd")
			var was: int = furnish.get("_arg_off")
			furnish.set("_arg_off", 0)
			var again: Dictionary = load("res://scripts/map1/map1_house_rules.gd").call("plan", world, int(view[1]))
			furnish.set("_arg_off", was)
			entry = _entry(again, str(view[2]), int(view[3]))
		if entry.is_empty():
			print("LOOT_CAPTURE %s: box %d has no %s" % [view[0], view[1], view[2]])
			continue
		var frame: Transform3D = plan.frame
		var target: Vector3 = frame * (entry.at as Vector3)
		var facing: Vector3 = (frame.basis * Basis(Vector3.UP, float(entry.yaw)) * Vector3(0, 0, 1)).normalized()
		var floor_y := float(frame.origin.y) + (2.75 if (entry.at as Vector3).y > 2.9 else 0.15)
		# First stand close so the house is made full, then step back as far as the room allows.
		camera.global_position = Vector3(target.x, floor_y + 1.6, target.z) + facing * 1.2
		camera.look_at(Vector3(target.x, maxf(target.y, floor_y + 0.9), target.z))
		world.cut()
		for i: int in 4: await process_frame
		var waited := 0
		while (world.covered or world.fade > 0.0) and waited < 900:
			await process_frame
			waited += 1
		for i: int in 30: await physics_frame
		var start := Vector3(target.x, floor_y + 1.55, target.z) + facing * 0.15
		var hit := camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + facing * 3.2, 1))
		var room := 3.0 if hit.is_empty() else start.distance_to(hit.position) - 0.2
		var back := clampf(room, 0.9, 2.8)
		var side := facing.cross(Vector3.UP).normalized() * 0.25
		camera.global_position = start + facing * back + side + Vector3(0, 0.05, 0)
		camera.look_at(Vector3(target.x, maxf(target.y, floor_y + 0.8), target.z) - side * 0.5)
		camera.fov = 75.0
		camera.near = 0.05
		for i: int in 90: await process_frame
		var cost: Array = await _cost()
		print("MAP1_VIEW_COST furnish_%s%s gpu_ms=%.2f cpu_ms=%.2f draws=%d prims=%d" % [view[0], suffix, cost[0], cost[1], cost[2], cost[3]])
		var path := ProjectSettings.globalize_path("res://%s/furnish_%s%s.jpg" % [OUT, view[0], suffix])
		root.get_texture().get_image().save_jpg(path, 0.9)
		print("LOOT_CAPTURE %s box %d %s at %s, stood back %.2f m, full=%d" % [path, view[1], view[2], str(target.snapped(Vector3.ONE * 0.01)), back, world.count(World.Level.FULL)])
	quit(0)


func _entry(plan: Dictionary, kind: String, nth: int) -> Dictionary:
	var seen := 0
	for entry: Dictionary in (plan.get("spec", {}) as Dictionary).get("containers", []):
		if str(entry.kind) != kind: continue
		if seen == nth: return entry
		seen += 1
	return {}


func _cost() -> Array:
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var gpu := 0.0
	var cpu := 0.0
	for i: int in 40:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	return [gpu / 40.0, cpu / 40.0,
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))]
