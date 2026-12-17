extends SceneTree
## Pictures of part C of the loot slice in the built Map 1: the boarded houses and the open
## top-floor windows, by day or (-- --night) at night.
##   godot --path . --resolution 1600x900 --fixed-fps 60 --script res://tests/loot_entries_capture.gd [-- --night]
## Writes reports/loot_entries/<view>[_night].jpg and prints LOOTC_COST lines: GPU and CPU ms for
## a view with part C as built and with it hidden (boards hidden, the stand-in box drawn again).

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const LootApi := preload("res://scripts/loot/loot_api.gd")
const OUT := "reports/loot_entries"

var map: Node3D
var world: Node3D
var camera: Camera3D
var entries: Node3D
var night := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	night = "--night" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT))
	map = Blockout.new()
	map.with_player = false
	if night: map.night = true
	root.add_child(map)
	world = map.world
	for label: Label3D in map.labels: label.visible = false
	var loot := map.get_node_or_null("Loot")
	if loot == null: loot = LootApi.install(map)
	entries = loot.get_node("Entries")
	camera = Camera3D.new()
	camera.far = 20000.0
	camera.fov = 70.0
	root.add_child(camera)
	camera.make_current()
	world.set_viewer(camera, null)
	for i: int in 12: await process_frame

	# Boarded houses.
	for index: int in [781, 2133]:
		if not entries.sets.has(index): continue
		var plan: Dictionary = world.site(index)
		var door: Dictionary = entries.sets[index].openings[0]
		for opening: Dictionary in entries.sets[index].openings:
			if opening.kind == "door":
				door = opening
				break
		var f: Transform3D = plan.frame * (door.frame as Transform3D)
		var out := Vector3(f.basis.z.x, 0, f.basis.z.z).normalized()
		var side := Vector3(f.basis.x.x, 0, f.basis.x.z).normalized()
		await _view("board_%d_street" % index, f.origin + out * 9.0 + side * 3.0 + Vector3.UP * 1.6, f.origin + Vector3.UP * 1.2, index == 781)
		await _view("board_%d_door" % index, f.origin + out * 2.6 + side * 0.6 + Vector3.UP * 1.55, f.origin + Vector3.UP * 1.0, false)
		if index == 781:
			await _view("board_781_close", f.origin + out * 0.75 + side * 0.35 + Vector3.UP * 1.3, f.origin + side * 0.55 + Vector3.UP * 1.0, false)
			# Two boards prised off, to see them lying where they fell.
			await _prise(index, door.name, 2)
			await _view("board_781_prised", f.origin + out * 3.2 + side * 1.6 + Vector3.UP * 1.6, f.origin + out * 0.6 + Vector3.UP * 0.4, false)

	# Open windows.
	var gaps := {1720: 1.73, 1659: 1.52, 2316: 1.20}
	for room: Dictionary in entries.rooms:
		var index := int(room.report.box)
		var sill: Vector3 = room.sill_world
		var out: Vector3 = room.out
		var along: Vector3 = room.along
		var roof_eye := sill.y - float(gaps.get(index, 1.5)) + 1.6
		await _view("window_%d_roof" % index, sill + out * 1.8 + along * 1.0 + Vector3(0, roof_eye - sill.y, 0), sill + Vector3.UP * 0.55, index == 1720)
		await _view("window_%d_street" % index, sill + out * 16.0 + along * 9.0 + Vector3(0, -sill.y + map.ground_height(sill.x, sill.z) + 1.7 + 4.0, 0), sill + Vector3.UP * 0.4, false)
		await _view("window_%d_inside" % index, sill - out * 2.75 + along * 0.9 + Vector3.UP * 0.7, sill + Vector3.UP * 0.5 - along * 0.4, false)
		await _view("window_%d_room" % index, sill - out * 0.35 - along * 0.2 + Vector3.UP * 0.75, sill - out * 2.4 + Vector3.UP * -0.2, false)
	print("LOOTC_DONE")
	quit(0)


func _prise(index: int, opening: String, how_many: int) -> void:
	var house: Node3D = world.houses.get(index)
	if house == null: return
	var body := CharacterBody3D.new()
	root.add_child(body)
	body.set_meta("has_crowbar", true)
	var bag := get_first_node_in_group(LootApi.GROUP_INVENTORY)
	if bag != null and int(bag.tool_tier()) < 1: bag.add_item(LootApi.item(LootApi.CROWBAR, 1, 1.0))
	for n: int in how_many:
		var next: Node = null
		for child: Node in house.get_children():
			if str(child.name).begins_with("Board_") and child.is_in_group(LootApi.GROUP_BOARDS) and child.board.opening == opening and not child.blocked():
				next = child
				break
		if next == null: break
		var xf: Transform3D = next.global_transform
		body.global_position = xf.origin + Vector3(xf.basis.z.x, 0, xf.basis.z.z).normalized() * 0.7 + Vector3.DOWN * 1.1
		var k := 0
		while is_instance_valid(next) and next.is_in_group(LootApi.GROUP_BOARDS) and k < 400:
			next.hold_interact(body, 1.0 / 60.0)
			k += 1
			await physics_frame
	for i: int in 150: await physics_frame
	body.queue_free()


func _view(view: String, eye: Vector3, at: Vector3, measure: bool) -> void:
	camera.global_position = eye
	camera.look_at(at, Vector3.UP)
	world.cut()
	for i: int in 4: await process_frame
	var waited := 0
	while (world.covered or world.fade > 0.0) and waited < 900:
		await process_frame
		waited += 1
	for i: int in 120: await process_frame
	var image := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://%s/%s%s.jpg" % [OUT, view, "_night" if night else ""])
	image.save_jpg(path, 0.9)
	print("LOOTC_CAPTURE %s" % path)
	if not measure: return
	var with_c: Array = await _cost()
	_show_part_c(false)
	for i: int in 10: await process_frame
	var without: Array = await _cost()
	_show_part_c(true)
	print("LOOTC_COST %s with gpu_ms=%.2f cpu_ms=%.2f draws=%d prims=%d  without gpu_ms=%.2f cpu_ms=%.2f draws=%d prims=%d" % [view, with_c[0], with_c[1], with_c[2], with_c[3], without[0], without[1], without[2], without[3]])


## Part C shown or hidden: every board (look and full) and the open-window buildings (with the
## map's own box put back while they are hidden).
func _show_part_c(shown: bool) -> void:
	for node: Node in get_nodes_in_group(LootApi.GROUP_BOARDS): (node as Node3D).visible = shown
	for index: int in world.looks:
		var boards := (world.looks[index] as Node3D).get_node_or_null("LootBoards") as Node3D
		if boards != null: boards.visible = shown
	for room: Dictionary in entries.rooms:
		(room.holder as Node3D).visible = shown
		map.set_box_drawn(int(room.report.box), not shown)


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
