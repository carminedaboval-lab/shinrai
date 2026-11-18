extends SceneTree
## The 185 rear vent: is it there, is it where it should be, and is the bore still a hole?
##   godot --headless --path . --script res://tests/probe_ramen_fitout.gd
##
## Three things can go wrong with this fitting and only one of them is obvious.
##
## 1. **It does not build.** Obvious.
## 2. **It builds in the wrong place.** The members are carried in Codex's wall-local frame and
##    mapped into plot coordinates here, and that mapping reflects two axes. A sign error puts a
##    cowl inside the dining room and still produces a tidy-looking box count. So the whole
##    fitting's extent is checked against the AABB Codex's own independent analysis predicts:
##    plot 6.14..6.38 x 2.20..2.44 x 8.85..9.14. Two derivations agreeing is the point; if I
##    compared my arithmetic to my own arithmetic it would always agree.
## 3. **The bore fills in.** This is the quiet one. A sleeve is four thin borders around a void,
##    and nothing stops a later edit adding a fifth box across it, or a cowl gaining the bottom
##    panel that a real vent deliberately lacks. The fitting would still look right from outside
##    and would no longer be a vent. So the clear bore and the downward exit are both tested as
##    volumes that NO member may intersect.
##
## It also checks LOOK and FULL receive the same decorated spec — not by comparing them to each
## other after the fact, but by asserting the single cached plan both read from carries it.
##
## Prints RAMEN_INFO lines, RAMEN_PASS / RAMEN_FAIL, RAMEN_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Fitout := preload("res://scripts/map1/map1_ramen_fitout.gd")

## What Codex's analytic pass predicts for the whole fitting, in plot coordinates.
const EXPECT_MIN := Vector3(6.14, 2.20, 8.85)
const EXPECT_MAX := Vector3(6.38, 2.44, 9.14)
## The clear bore, and the segment air must take leaving the cowl downward, both in the member
## frame. Nothing may be inside either.
const BORE_MIN := Vector3(-0.10, -0.10, -0.075)
const BORE_MAX := Vector3(0.10, 0.10, 0.075)
const EXIT_FROM := Vector3(0.0, -0.13, -0.145)
const EXIT_TO := Vector3(0.0, 0.0, -0.145)

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("RAMEN_%s %s" % ["PASS" if ok else "FAIL", text])


## Do two axis-aligned boxes share any volume? Touching faces do not count: the sleeve is meant to
## meet the bore exactly on its boundary.
func _overlaps(a_min: Vector3, a_max: Vector3, b_min: Vector3, b_max: Vector3) -> bool:
	var gap := 0.0005
	return a_min.x < b_max.x - gap and a_max.x > b_min.x + gap \
		and a_min.y < b_max.y - gap and a_max.y > b_min.y + gap \
		and a_min.z < b_max.z - gap and a_max.z > b_min.z + gap


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	# The probe turns it on; the city does not. `--off` leaves it off, which is how the checks
	# below are shown to be sensitive to the thing they test rather than passing on their own:
	# with the decoration absent they must fail, and the member-matching one must find zero.
	map.ramen_fitout = not ("--off" in OS.get_cmdline_user_args())
	root.add_child(map)
	for i: int in 20: await process_frame
	var world: Node = map.world

	var plan: Dictionary = world.site(Fitout.BOX)
	_check(bool(plan.get("ok", false)), "box %d still plans a house" % Fitout.BOX)
	var spec: Dictionary = plan.get("spec", {})
	var openings: Array = spec.get("service_openings", [])
	_check(openings.size() == 1, "the cached plan carries exactly one service opening: %d" % openings.size())
	if openings.size() == 1:
		var cut: Dictionary = openings[0]
		print("RAMEN_INFO opening: %s at %.2f, %.2f wide, y %.2f..%.2f on the %s wall" % [
			str(cut.get("name", "?")), float(cut.at), float(cut.width), float(cut.bottom_y), float(cut.top_y), str(cut.wall)])
		# Absolute plot Y, not window sill/head semantics, which would add the floor and cut high.
		_check(absf(float(cut.bottom_y) - 2.20) < 0.001 and absf(float(cut.top_y) - 2.44) < 0.001,
			"its heights are the absolute plot values 2.20..2.44, not shifted by a floor level")

	# **Both representations read this one cached plan**, so carrying the decoration here is what
	# makes them identical — there is no second spec to compare against.
	_check(world.site(Fitout.BOX) == plan, "LOOK and FULL read the same cached plan object")

	# ---- where the fitting is ----
	var boxes: Array = Fitout.member_boxes(spec.get("size", Vector2.ZERO))
	_check(boxes.size() == 8, "eight members: %d" % boxes.size())
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for box: Dictionary in boxes:
		var centre: Vector3 = box.centre
		var half: Vector3 = (box.size as Vector3) * 0.5
		low = Vector3(minf(low.x, centre.x - half.x), minf(low.y, centre.y - half.y), minf(low.z, centre.z - half.z))
		high = Vector3(maxf(high.x, centre.x + half.x), maxf(high.y, centre.y + half.y), maxf(high.z, centre.z + half.z))
	print("RAMEN_INFO the whole fitting spans plot %.3f..%.3f x %.3f..%.3f x %.3f..%.3f" % [
		low.x, high.x, low.y, high.y, low.z, high.z])
	_check(low.distance_to(EXPECT_MIN) < 0.002 and high.distance_to(EXPECT_MAX) < 0.002,
		"and that is where Codex's independent analysis says it should be, %.3f and %.3f m out" % [
			low.distance_to(EXPECT_MIN), high.distance_to(EXPECT_MAX)])

	# Where to point a camera. Worked out from the plan's own frame rather than read off a
	# picture, because a camera aimed at the wrong place looks exactly like a feature that did not
	# build — which is how an hour went missing on the street shrine.
	var frame: Transform3D = plan.get("frame", Transform3D.IDENTITY)
	var bore_plot := Vector3(float(Fitout.OPENING.at), (float(Fitout.OPENING.bottom_y) + float(Fitout.OPENING.top_y)) * 0.5, (spec.get("size", Vector2.ZERO) as Vector2).y - Fitout.WALL_HALF)
	var bore_world: Vector3 = frame * bore_plot
	print("RAMEN_INFO the bore centre is at world (%.2f, %.2f, %.2f); stand behind the back wall and look at it" % [
		bore_world.x, bore_world.y, bore_world.z])

	# ---- the bore is still a hole ----
	var in_bore: Array = []
	var in_exit: Array = []
	for member: Dictionary in Fitout.MEMBERS:
		var at: Vector3 = member.at
		var half: Vector3 = (member.size as Vector3) * 0.5
		if _overlaps(at - half, at + half, BORE_MIN, BORE_MAX): in_bore.append(str(member.id))
		# The downward exit as a thin box, so a panel across it is caught however thin it is.
		var exit_min := Vector3(minf(EXIT_FROM.x, EXIT_TO.x) - 0.01, minf(EXIT_FROM.y, EXIT_TO.y), minf(EXIT_FROM.z, EXIT_TO.z) - 0.01)
		var exit_max := Vector3(maxf(EXIT_FROM.x, EXIT_TO.x) + 0.01, maxf(EXIT_FROM.y, EXIT_TO.y), maxf(EXIT_FROM.z, EXIT_TO.z) + 0.01)
		if _overlaps(at - half, at + half, exit_min, exit_max): in_exit.append(str(member.id))
	_check(in_bore.is_empty(), "nothing stands in the 0.20 clear bore: %s" % ("none" if in_bore.is_empty() else ", ".join(PackedStringArray(in_bore))))
	_check(in_exit.is_empty(), "and nothing closes the downward outlet, which is why the cowl has no bottom panel: %s" % (
		"none" if in_exit.is_empty() else ", ".join(PackedStringArray(in_exit))))

	# ---- it did not disturb the room ----
	# **Each member is looked for by its own position**, not counted.
	#
	# This asserted `blocks.size() >= 8`, and 185 already carries 22 blocks of its own — so it
	# passed whether or not a single member had been appended, and would have gone on passing if
	# the append were deleted. Codex caught it. It is the same vacuous shape as the vending probe
	# that demanded a surviving cabinet: a check that cannot see the thing it is clearing.
	var blocks: Array = spec.get("blocks", [])
	print("RAMEN_INFO the spec carries %d blocks with the vent in it" % blocks.size())
	var found := 0
	var solid_members := 0
	for box: Dictionary in boxes:
		for entry: Array in blocks:
			if entry.size() < 4: continue
			if (entry[0] as Vector3).distance_to(box.centre as Vector3) > 0.001: continue
			if (entry[1] as Vector3).distance_to(box.size as Vector3) > 0.001: continue
			found += 1
			if bool(entry[3]): solid_members += 1
			break
	_check(found == 8, "all eight members are really in the spec's blocks, matched by position and size: %d of 8" % found)
	# Solidity is asserted because it is a deliberate choice: a steel cowl in a shooter that
	# bullets pass through is wrong in the one way a player will find.
	_check(solid_members == 8, "and each one is solid, so it stops a bullet: %d of 8" % solid_members)
	# The loot marker is a hard constraint, not a thing to move for a tidy layout.
	var loot := Vector3(5.525, 0.0, 4.50)
	var fouled := false
	for box: Dictionary in boxes:
		var centre: Vector3 = box.centre
		if absf(centre.x - loot.x) < 0.5 and absf(centre.z - loot.z) < 0.5: fouled = true
	_check(not fouled, "nothing was put on the right-room loot marker at (5.525, 4.50)")

	print("RAMEN_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
