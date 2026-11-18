extends SceneTree
## FULL collision for the 185 wash run: are the 32 chosen boxes there, and is the bowl still a hole?
##   godot --path . --script res://tests/probe_sink_collision.gd [-- --off]
##
## The original fixture had no colliders at all, so this is a deliberate new integration rather
## than something recovered from the asset. Codex chose the set: twenty cabinet timber members, the
## two cream door panels and the ten prep, rim and basin pieces — and deliberately NOT the five
## tiny pulls, the two tap rods or the cutting board, because a cabinet wrapped in its own handles
## is worse than one you can brush past.
##
## **Two kinds of evidence, and the second is the one that matters.**
##
## The first is that all 32 shapes exist where this file's own data says. That is my arithmetic
## checked against my arithmetic, and it would agree with itself even if the mapping were wrong.
##
## The second is Codex's ten ray observations, computed offline from its own box list with explicit
## expected hit coordinates. Those are an independent derivation: if a box is misplaced, a ray
## misses or stops at the wrong depth. Its own warning is the important part — three clear-bowl
## MISSes would also pass with no collision assembly at all, so the seven HITs are the presence
## gate, and the basin-floor hit at Y=0.904 additionally rejects a restored slab above the bowl.
##
## Prints HULL_INFO lines, HULL_PASS / HULL_FAIL, HULL_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Fitout := preload("res://scripts/map1/map1_ramen_fitout.gd")
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")

## Codex's ten proposed observations, verbatim: name, from, to, expected hit (NAN = expected miss),
## and which axis the expected coordinate is on.
const RAYS := [
	["bowl_void_centre", Vector3(6.31, 1.13, 7.6), Vector3(6.31, 0.92, 7.6), NAN, 1],
	["bowl_void_near_left_front", Vector3(6.19, 1.13, 7.33), Vector3(6.19, 0.92, 7.33), NAN, 1],
	["bowl_void_near_right_rear", Vector3(6.43, 1.13, 7.93), Vector3(6.43, 0.92, 7.93), NAN, 1],
	["retained_basin_floor", Vector3(6.31, 1.2, 7.605), Vector3(6.31, 0.85, 7.605), 0.904, 1],
	["retained_basin_inner_side", Vector3(6.31, 0.98, 7.605), Vector3(6.0, 0.98, 7.605), 6.134, 0],
	["cream_door_panel_recess", Vector3(5.9, 0.6125, 7.25), Vector3(6.2, 0.6125, 7.25), 6.105, 0],
	["drawer_front_no_pull_shape", Vector3(5.8, 0.355833, 6.68), Vector3(6.2, 0.355833, 6.68), 6.09, 0],
	["left_rim_top", Vector3(6.095, 1.2, 7.595), Vector3(6.095, 1.0, 7.595), 1.085, 1],
	["prep_top_no_board_shape", Vector3(6.31, 1.2, 6.735), Vector3(6.31, 0.99, 6.735), 1.085, 1],
	["rear_cabinet_end", Vector3(6.31, 0.6, 8.25), Vector3(6.31, 0.6, 8.0), 8.125, 2],
]
const AXIS := ["X", "Y", "Z"]
## A box face found to within a millimetre is the same face. The boxes are nominal source sizes,
## not exact bevelled hulls, so this is a tolerance on arithmetic rather than on geometry.
const CLOSE := 0.001

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok:
		passed += 1
		print("HULL_PASS ", text)
	else:
		failed += 1
		print("HULL_FAIL ", text)


func _run() -> void:
	var off := "--off" in OS.get_cmdline_user_args()
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	map.ramen_fitout = not off
	root.add_child(map)
	for i: int in 20: await process_frame
	var world: Node = map.world

	var plan: Dictionary = world.site(Fitout.BOX)
	var spec: Dictionary = plan.get("spec", {})
	# FULL only. The house is built at the origin, so plot coordinates are world coordinates and
	# Codex's plot-frame rays can be cast exactly as written.
	var house: Node3D = HouseKit.build(spec, true)
	root.add_child(house)
	for i: int in 4: await physics_frame

	var shapes: Array = []
	_gather(house, shapes)
	print("HULL_INFO the FULL house carries %d collision shapes in all" % shapes.size())

	# ---- the 32 chosen boxes ----
	var wanted: Array = []
	var cabinet: Transform3D = Fitout.cabinet_frame()
	for member: Array in Fitout.cabinet_timber():
		wanted.append({"what": str(member[0]), "at": cabinet * (member[1] as Vector3), "size": member[2]})
	for piece: Dictionary in Fitout.cabinet_plain():
		if bool(piece.solid): wanted.append({"what": "CreamDoorPanel", "at": cabinet * (piece.centre as Vector3), "size": piece.size})
	for piece: Dictionary in Fitout.sink_metal():
		wanted.append({"what": "PrepRimBasin", "at": piece.centre, "size": piece.size})
	var matched := 0
	var missing: Array = []
	var taken := {}
	for want: Dictionary in wanted:
		var hit := -1
		for i: int in shapes.size():
			if taken.has(i): continue
			var have: Dictionary = shapes[i]
			if (have.at as Vector3).distance_to(want.at as Vector3) > CLOSE: continue
			if (have.size as Vector3).distance_to(want.size as Vector3) > CLOSE: continue
			hit = i
			break
		if hit < 0: missing.append(str(want.what))
		else:
			taken[hit] = true
			matched += 1
	# Cast Codex's ten before branching, because with the fitout off they are the inverted check.
	var space := house.get_world_3d().direct_space_state
	var results: Array = []
	for row: Array in RAYS:
		var query := PhysicsRayQueryParameters3D.create(row[1] as Vector3, row[2] as Vector3)
		query.collide_with_areas = false
		results.append(space.intersect_ray(query))

	# **The presence gate.** Run with `--off` this probe first reported three bowl MISSes passing
	# and a "the chosen set is 32 shapes" tick, with nothing installed at all — the exact failure
	# Codex's own note warns about, reproduced in the probe written to honour it. Clear-bowl misses
	# prove nothing on their own. So with the feature off the expectation is inverted: every one of
	# the ten observations must find nothing, the seven HIT controls included.
	if off:
		print("HULL_INFO running with the fitout OFF: the chosen boxes should be ABSENT")
		_check(matched == 0, "none of the 32 chosen boxes is in the body: %d" % matched)
		var any := 0
		for result: Dictionary in results:
			if not result.is_empty(): any += 1
		_check(any == 0, "and all ten observations find nothing, the seven HIT controls included: %d found something" % any)
		print("HULL_DONE passed=%d failed=%d" % [passed, failed])
		quit(1 if failed > 0 else 0)
		return

	_check(wanted.size() == 32, "the chosen set is Codex's 32 shapes: %d" % wanted.size())
	_check(matched == 32, "all 32 are really in the built body at their own size: %d, missing %s" % [matched, str(missing)])

	# The envelope of what became solid. Worth printing rather than deriving later: the question
	# "can this new collision reach somebody walking down the aisle" is asked about this box, and
	# the cabinet's shapes are turned by the cabinet's yaw, so their plot extent is not their size.
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for i: int in shapes.size():
		if not taken.has(i): continue
		var box: Dictionary = shapes[i]
		var b: Basis = box.basis
		var h: Vector3 = (box.size as Vector3) * 0.5
		var reach := Vector3(
			absf(b.x.x) * h.x + absf(b.y.x) * h.y + absf(b.z.x) * h.z,
			absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z,
			absf(b.x.z) * h.x + absf(b.y.z) * h.y + absf(b.z.z) * h.z)
		low = low.min(box.at - reach)
		high = high.max(box.at + reach)
	print("HULL_INFO the 32 occupy plot X %.3f..%.3f, Y %.3f..%.3f, Z %.3f..%.3f" % [
		low.x, high.x, low.y, high.y, low.z, high.z])

	# What must NOT have one. A pull is 12 mm of hardware; a cutting board is loose on a worktop.
	var forbidden := 0
	for piece: Dictionary in Fitout.cabinet_plain():
		if bool(piece.solid): continue
		for have: Dictionary in shapes:
			if (have.at as Vector3).distance_to(cabinet * (piece.centre as Vector3)) < CLOSE: forbidden += 1
	for member: Array in Fitout.sink_timber_extra():
		for have: Dictionary in shapes:
			if (have.at as Vector3).distance_to(Fitout.SINK_HOST + (member[1] as Vector3)) < CLOSE: forbidden += 1
	_check(forbidden == 0, "and the five pulls and the cutting board have none, as chosen: %d do" % forbidden)

	# ---- Codex's ten observations ----
	var agreed := 0
	for i: int in RAYS.size():
		var row: Array = RAYS[i]
		var name: String = row[0]
		var result: Dictionary = results[i]
		var want: float = row[3]
		var axis: int = row[4]
		if is_nan(want):
			var ok: bool = result.is_empty()
			if ok: agreed += 1
			_check(ok, "%s: MISS, the bowl is still a hole%s" % [name, "" if ok else " — but something stopped the ray at %s" % str(result.get("position", ""))])
		else:
			var there: bool = not result.is_empty()
			var got: float = (result.position as Vector3)[axis] if there else NAN
			var ok: bool = there and absf(got - want) < CLOSE
			if ok: agreed += 1
			_check(ok, "%s: HIT %s=%.3f, against Codex's %.3f%s" % [name, AXIS[axis], got, want, "" if there else " (nothing there at all)"])
	print("HULL_INFO %d of %d observations agree with Codex's offline arithmetic" % [agreed, RAYS.size()])

	# ---- LOOK keeps none of it ----
	var look: Node3D = HouseKit.build_look(spec)
	root.add_child(look)
	for i: int in 2: await process_frame
	var look_shapes: Array = []
	_gather(look, look_shapes)
	_check(look_shapes.is_empty(), "LOOK carries no collider at all, as it never has: %d" % look_shapes.size())

	house.free()
	look.free()
	print("HULL_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


## Every box collider in a built tree, as its world origin and its own size.
func _gather(node: Node, out: Array) -> void:
	var shape := node as CollisionShape3D
	if shape != null and shape.shape is BoxShape3D:
		out.append({"at": shape.global_position, "size": (shape.shape as BoxShape3D).size, "basis": shape.global_transform.basis})
	for child: Node in node.get_children(): _gather(child, out)
