extends SceneTree
## The windows, doors and roof edges on the buildings nobody can go into (map1_facades.gd):
##   godot --headless --path . --script res://tests/probe_map1_facades.gd
##
## Builds the map with its world, asks the facades to keep a list of what they placed, and walks
## it. A window is a few dozen triangles drawn tens of thousands of times with no collision and
## no test that would ever bump into one, so one put inside a neighbour, under the ground or
## off the end of its wall would sit there unseen. Prints FACADE_ lines and FACADE_DONE.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Facades := preload("res://scripts/map1/map1_facades.gd")
const Rules := preload("res://scripts/map1/map1_house_rules.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("FACADE_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	Facades.record = true
	var map: Node3D = Blockout.new()
	map.with_player = false
	map.facades = true
	root.add_child(map)
	for i: int in 4: await physics_frame
	var facades := map.get_node_or_null("Facades")
	_check(facades != null, "the facades were built")
	if facades == null:
		print("FACADE_DONE passed=%d failed=%d" % [passed, failed])
		quit(1)
		return
	var report: Dictionary = facades.report
	print("FACADE_INFO %s" % JSON.stringify(report))
	var boxes: Array = map.data.boxes
	var placed: Array = facades.placed
	_check(int(report.get("buildings", 0)) >= 500 and placed.size() == int(report.get("windows", 0)) + int(report.get("doors", 0)), "%d buildings were given %d windows and %d doors, and the list kept is as long as the count (%d)" % [int(report.get("buildings", 0)), int(report.get("windows", 0)), int(report.get("doors", 0)), placed.size()])
	# None of them is a building the world builds for real.
	var real: Dictionary = {}
	for index: int in map.world.candidates: real[index] = true
	var both := 0
	for index: int in facades.dressed:
		if real.has(index): both += 1
	_check(both == 0, "no building has both a kit house and stand-in windows: %d have" % both)
	# Every window is on its own building's wall, inside the wall, above the ground, under the roof.
	var off_wall := 0
	var off_end := 0
	var buried := 0
	var over_roof := 0
	var in_neighbour := 0
	var worst_wall := 0.0
	var tenants: Dictionary = {}
	for business: Dictionary in map.data.get("businesses", []): tenants[int(business.get("box", -1))] = true
	var per_building: Dictionary = {}
	for entry: Array in placed:
		var index := int(entry[0])
		var unit: Dictionary = Facades.UNITS[str(entry[1])]
		var at: Vector3 = entry[2]
		var out: Vector3 = entry[3]
		var box: Array = boxes[index]
		var turn := Rules.box_basis(box)
		var local := turn.inverse() * (at - Vector3(box[0], 0, box[2]))
		var local_out := turn.inverse() * out
		var half := Vector2(float(box[3]), float(box[5])) * 0.5
		# How far the unit's foot is from the wall plane it says it is on, and along that wall.
		var from_wall := 0.0
		var along := 0.0
		var wall_half := 0.0
		if absf(local_out.z) > 0.5:
			from_wall = absf(absf(local.z) - half.y)
			along = local.x
			wall_half = half.x
		else:
			from_wall = absf(absf(local.x) - half.x)
			along = local.z
			wall_half = half.y
		worst_wall = maxf(worst_wall, from_wall)
		if from_wall > 0.002: off_wall += 1
		if absf(along) + float(unit.w) * 0.5 > wall_half - Facades.WALL_END + 0.002: off_end += 1
		var ground := float(map.ground_height(at.x + out.x * 0.3, at.z + out.z * 0.3))
		if at.y < ground - 0.001: buried += 1
		if at.y + float(unit.h) > float(box[1]) + float(box[4]) - 0.2: over_roof += 1
		# The middle of the glass, 0.3 m out, is not inside another building that reaches the sill.
		var probe := at + out * 0.3
		for other: int in boxes.size():
			if other == index: continue
			var b: Array = boxes[other]
			if absf(float(b[0]) - probe.x) > 70.0 or absf(float(b[2]) - probe.z) > 70.0: continue
			if not Facades.blocks_a_window(str(map.data.kinds[int(b[7])]), b): continue
			var t := deg_to_rad(float(b[6]))
			var dx := probe.x - float(b[0])
			var dz := probe.z - float(b[2])
			if absf(dx * cos(t) - dz * sin(t)) <= float(b[3]) * 0.5 and absf(dx * sin(t) + dz * cos(t)) <= float(b[5]) * 0.5 and float(b[1]) + float(b[4]) > at.y:
				in_neighbour += 1
				if in_neighbour <= 5: print("FACADE_INFO box %d's %s at %.1f, %.1f, %.1f looks into box %d (a %s, top %.1f)" % [index, str(entry[1]), at.x, at.y, at.z, other, str(map.data.kinds[int(b[7])]), float(b[1]) + float(b[4])])
				break
		if not per_building.has(index): per_building[index] = 0
		per_building[index] = int(per_building[index]) + 1
	_check(off_wall == 0, "every unit stands on its own building's wall: worst %.4f m off, %d off by more than 2 mm" % [worst_wall, off_wall])
	_check(off_end == 0, "none runs nearer a corner than %.2f m: %d do" % [Facades.WALL_END, off_end])
	_check(buried == 0, "none has its sill or threshold under the ground: %d do" % buried)
	_check(over_roof == 0, "none reaches into the top 0.2 m of its box: %d do" % over_roof)
	_check(in_neighbour == 0, "none looks straight into another building that stands against the wall above its sill: %d do" % in_neighbour)
	var most := 0
	var most_index := -1
	for index: int in per_building:
		if int(per_building[index]) > most:
			most = int(per_building[index])
			most_index = index
	print("FACADE_INFO the most on one building is %d (box %d, a %s of %.0f x %.0f x %.0f m)" % [most, most_index, str(map.data.kinds[int(boxes[most_index][7])]), float(boxes[most_index][3]), float(boxes[most_index][4]), float(boxes[most_index][5])])
	print("FACADE_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
