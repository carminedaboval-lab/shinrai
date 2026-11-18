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
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")
const Joinery := preload("res://scripts/midori_shop_joinery.gd")

## What Codex's analytic pass predicts for the whole fitting, in plot coordinates.
const EXPECT_MIN := Vector3(6.14, 2.20, 8.85)
const EXPECT_MAX := Vector3(6.38, 2.44, 9.14)
## The clear bore, and the segment air must take leaving the cowl downward, both in the member
## frame. Nothing may be inside either.
const BORE_MIN := Vector3(-0.10, -0.10, -0.075)
const BORE_MAX := Vector3(0.10, 0.10, 0.075)
const EXIT_FROM := Vector3(0.0, -0.13, -0.145)
const EXIT_TO := Vector3(0.0, 0.0, -0.145)
## The player capsule's radius, for saying what a clearance figure means rather than implying it.
const CAPSULE_RADIUS := 0.36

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

	# **Refuse to grade a house that has not got the thing.**
	#
	# Run with `--off`, 47 of this probe's 54 checks used to pass. Most of them read the fitout's
	# static data — `bench_boxes()`, `hood_boxes()`, `duct_boxes()`, `pot_profile()` — which are
	# constants and answer the same whether the decorator ran or not. They are worth having, as
	# guards on the arithmetic, and they are NOT evidence that anything was installed. Three were
	# worse than useless: "the vent is really emitted" passed on 2 stray background triangles
	# because its floor was zero, and two emission comparisons passed on 0 against 0, which is
	# not parity, it is absence twice.
	#
	# So the expectation is now stated up front and inverted under `--off`. A probe that reports
	# forty-seven green ticks for a feature that is not there is worse than no probe, because it
	# is an argument against looking.
	if "--off" in OS.get_cmdline_user_args():
		print("RAMEN_INFO running with the fitout OFF: everything below should be ABSENT")
		_check(openings.is_empty(), "no service opening on an undecorated plan: %d" % openings.size())
		var off_blocks: Array = spec.get("blocks", [])
		var off_found := 0
		for box: Dictionary in Fitout.member_boxes(spec.get("size", Vector2.ZERO)):
			for entry: Array in off_blocks:
				if entry.size() >= 2 and (entry[0] as Vector3).distance_to(box.centre as Vector3) < 0.001: off_found += 1
		_check(off_found == 0, "and none of the vent's members reached its blocks: %d" % off_found)
		# The house has drums of its own, so "no drums" would be wrong. What must be absent is MY
		# pots. (The first draft of this line was `size() == 0 or true`, which is a check that
		# cannot fail — in a probe whose whole purpose here is to catch checks that cannot fail.)
		var off_drums: Array = spec.get("drums", [])
		var off_pots := 0
		for pot: Array in Fitout.pot_drums():
			for entry: Array in off_drums:
				if entry.size() >= 2 and (entry[0] as Vector3).distance_to(pot[0] as Vector3) < 0.001: off_pots += 1
		_check(off_pots == 0, "and none of the pots are among the house's own %d drums: %d" % [off_drums.size(), off_pots])
		print("RAMEN_DONE passed=%d failed=%d" % [passed, failed])
		quit(1 if failed > 0 else 0)
		return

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

	# ---- the cooking bench ----
	var bench: Array = Fitout.bench_boxes()
	var bench_low := Vector3(INF, INF, INF)
	var bench_high := Vector3(-INF, -INF, -INF)
	for piece: Dictionary in bench:
		var half: Vector3 = (piece.size as Vector3) * 0.5
		var at: Vector3 = piece.centre
		bench_low = Vector3(minf(bench_low.x, at.x - half.x), minf(bench_low.y, at.y - half.y), minf(bench_low.z, at.z - half.z))
		bench_high = Vector3(maxf(bench_high.x, at.x + half.x), maxf(bench_high.y, at.y + half.y), maxf(bench_high.z, at.z + half.z))
	print("RAMEN_INFO the bench is %d pieces spanning plot %.3f..%.3f x %.3f..%.3f x %.3f..%.3f" % [
		bench.size(), bench_low.x, bench_high.x, bench_low.y, bench_high.y, bench_low.z, bench_high.z])
	# Codex's brief: footprint X 5.96..6.56, Z 4.20..5.60, body standing on the 0.15 floor.
	_check(absf(bench_low.x - 5.96) < 0.002 and absf(bench_high.x - 6.56) < 0.002,
		"its footprint is where the brief puts it in X: %.3f..%.3f against 5.96..6.56" % [bench_low.x, bench_high.x])
	_check(absf(bench_low.z - 4.20) < 0.002 and absf(bench_high.z - 5.60) < 0.002,
		"and in Z: %.3f..%.3f against 4.20..5.60" % [bench_low.z, bench_high.z])
	_check(absf(bench_low.y - 0.15) < 0.002, "it stands on the floor rather than floating: %.3f" % bench_low.y)
	_check(bench_high.y < 2.55, "and it is under the ceiling: %.3f against 2.55" % bench_high.y)

	# **The wells are holes.** This is the whole difference between a hob and a picture of one,
	# and it is the same failure the vent's bore check guards: a later edit filling a well with a
	# plate would look plausible and would stop being a cooking position.
	var in_well := 0
	var blocked: Array = []
	for well: AABB in Fitout.well_volumes():
		for piece: Dictionary in bench:
			var half: Vector3 = (piece.size as Vector3) * 0.5
			var at: Vector3 = piece.centre
			if _overlaps(at - half, at + half, well.position, well.position + well.size):
				in_well += 1
				blocked.append(str(piece.id))
	_check(in_well == 0, "both burner wells are open holes, not squares drawn on a plate: %s" % (
		"clear" if in_well == 0 else ", ".join(PackedStringArray(blocked))))

	# The loot marker sits in the working aisle, and this says exactly what it measures.
	#
	# It was worded "the bench leaves the loot marker reachable", which it does not test: this is
	# the distance from a POINT to the bench front, and says nothing about capsule occupancy, the
	# interaction target, crouch or standing reach, line of sight, or whether a controller can
	# walk there. Codex caught the overstatement and did the arithmetic I had skipped — with a
	# 0.36 m capsule the spare is 75 mm, which is tight rather than comfortable. The number is
	# printed so it cannot hide behind the word "reachable".
	var loot_gap: float = bench_low.x - 5.525
	var capsule_spare: float = loot_gap - CAPSULE_RADIUS
	print("RAMEN_INFO the loot marker at (5.525, 4.50) is %.3f m from the bench front; a %.2f m capsule standing on it has %.0f mm of lateral spare" % [
		loot_gap, CAPSULE_RADIUS, capsule_spare * 1000.0])
	_check(loot_gap > 0.2, "the bench front stops clear of the loot point: %.3f m, which is a distance and not a reachability result" % loot_gap)
	_check(capsule_spare > 0.0, "and a standing capsule on that point is not inside the bench: %.0f mm spare" % (capsule_spare * 1000.0))
	# And the bench must not have wandered into the vent, which is on the far wall.
	_check(bench_high.z < EXPECT_MIN.z, "the bench is nowhere near the rear vent: %.2f against %.2f" % [bench_high.z, EXPECT_MIN.z])

	# ---- the sink: cabinet, basin, tap ----
	var timber: Array = Fitout.cabinet_timber()
	var plain: Array = Fitout.cabinet_plain()
	print("RAMEN_INFO the cabinet is %d timber members and %d plain ones" % [timber.size(), plain.size()])
	_check(timber.size() == 20 and plain.size() == 7,
		"twenty timber and seven plain, as the supply table says: %d and %d" % [timber.size(), plain.size()])
	var dark := 0
	var pale := 0
	for member: Array in timber:
		if str(member[3]) == Fitout.DARKWOOD: dark += 1
		else: pale += 1
	_check(dark == 9 and pale == 11,
		"two material groups kept apart, nine darkwood and eleven wood: %d and %d" % [dark, pale])

	# **The bearer must be gone.** The original carries a slab straight across the bowl opening,
	# so an unrepaired cabinet puts a plank through the basin. Its absence is asserted here rather
	# than trusted to a comment, by looking for anything of its size at its place.
	var bearer_found := 0
	for member: Array in timber:
		if (member[1] as Vector3).distance_to(Fitout.REMOVED_BEARER.at as Vector3) < 0.001 \
			and (member[2] as Vector3).distance_to(Fitout.REMOVED_BEARER.size as Vector3) < 0.001:
			bearer_found += 1
	_check(bearer_found == 0, "the under-top bearer that crossed the bowl is NOT carried: %d found" % bearer_found)
	# And its four replacements are, or the top has nothing holding it.
	var repairs := 0
	for member: Array in timber:
		if str(member[0]).begins_with("RepairedUnderTop"): repairs += 1
	_check(repairs == 4, "its four narrower replacements are: %d" % repairs)

	# The appended channel really carries the timber, with real sources and two materials.
	var appended: Array = spec.get("appended", [])
	var materials: Array = []
	var with_uv := 0
	for entry: Array in appended:
		if entry.size() < 3: continue
		if not materials.has(entry[2]): materials.append(entry[2])
		var source: Mesh = entry[0]
		if source != null and source.get_surface_count() > 0:
			var arrays: Array = source.surface_get_arrays(0)
			if not arrays.is_empty() and arrays[Mesh.ARRAY_TEX_UV] != null: with_uv += 1
	print("RAMEN_INFO %d appended timber records across %d materials; %d carry UVs" % [appended.size(), materials.size(), with_uv])
	# **Codex's mandatory contract: 21 timber members, 924 triangles, 9 darkwood and 12 wood.**
	# My first version had 20 — it omitted the cutting board after being told twice not to, and
	# that one member is the difference between matching the original fixture and not.
	# The channel now carries the dish rack's crockery as well, so "21" is counted among the timber
	# rather than over the whole channel. Timber comes from `Joinery`, whose materials are
	# ShaderMaterials; the ceramic is an ordinary StandardMaterial3D, so the two are separable
	# without naming either.
	# The channel now carries the rack's two shelves as well, which are Joinery timber like the
	# cabinet's, so the cabinet's own 21 are picked out by NOT standing where a shelf stands.
	var timber_records := 0
	var shelf_records := 0
	for entry: Array in appended:
		if entry.size() < 3 or not (entry[2] is ShaderMaterial): continue
		var where: Vector3 = (entry[1] as Transform3D).origin
		var is_shelf := false
		for shelf: Dictionary in Fitout.rack_shelves():
			if where.distance_to(shelf.centre as Vector3) < 0.001: is_shelf = true
		if is_shelf: shelf_records += 1
		else: timber_records += 1
	_check(timber_records == 21, "all TWENTY-ONE cabinet timber members reached the appended channel, cutting board included: %d" % timber_records)
	# **Not boxes.** I shipped these as blocks and Codex caught it: every `detail_wood` member goes
	# through Joinery whatever its label, so a shelf is chamfered timber with grain, not a box.
	_check(shelf_records == 2, "and the rack's two shelves are real Joinery timber, not boxes: %d" % shelf_records)
	_check(appended.size() == 33, "with the ten pieces of crockery, thirty-three records in all: %d" % appended.size())
	var board := 0
	for member: Array in Fitout.sink_timber_extra():
		if str(member[0]) == "CuttingBoard": board += 1
	_check(board == 1, "the cutting board is carried: %d" % board)
	# Ten: a prep top, two rim sides, two rim ends, a basin bottom, two basin sides, two basin
	# ends. (Written as nine first — I counted the recipe wrong in the assertion while correcting
	# the recipe itself, and the check caught my arithmetic rather than the geometry.)
	_check(Fitout.sink_metal().size() == 10,
		"and the wash run's steel is all ten boxes, not the five a partial quotation suggested: %d" % Fitout.sink_metal().size())
	var timber_materials := 0
	for material: Variant in materials:
		if material is ShaderMaterial: timber_materials += 1
	_check(timber_materials == 2 and materials.size() == 3,
		"two timber materials and the one ceramic, kept apart: %d of %d" % [timber_materials, materials.size()])
	# **The whole point of not using boxes.** If these arrive without UVs the grain is gone and a
	# box would have been just as good.
	_check(with_uv == appended.size(),
		"every appended member carries its grain UVs, which a spec box could not: %d of %d" % [with_uv, appended.size()])

	# ---- the dish rack, against Codex's independently derived bounds ----
	#
	# **The comparison that has earned its place twice.** My arithmetic agreeing with my arithmetic
	# is how a vent once landed 5.79 m from where it belonged with every check passing. Codex sited
	# this rack from the same original recipe by its own route and published the envelope; if the
	# two derivations disagree anywhere, one of us has made an error worth finding.
	var rack_low := Vector3(INF, INF, INF)
	var rack_high := Vector3(-INF, -INF, -INF)
	for piece: Dictionary in (Fitout.rack_shelves() + Fitout.rack_metal()):
		var half: Vector3 = (piece.size as Vector3) * 0.5
		rack_low = rack_low.min((piece.centre as Vector3) - half)
		rack_high = rack_high.max((piece.centre as Vector3) + half)
	# The crockery's own meshes, so the envelope includes what stands on the shelves.
	for entry: Array in spec.get("appended", []):
		if entry.size() < 3 or entry[2] is ShaderMaterial: continue
		var box: AABB = (entry[1] as Transform3D) * (entry[0] as Mesh).get_aabb()
		rack_low = rack_low.min(box.position)
		rack_high = rack_high.max(box.end)
	print("RAMEN_INFO the rack spans plot %.3f..%.3f x %.3f..%.3f x %.3f..%.3f" % [
		rack_low.x, rack_high.x, rack_low.y, rack_high.y, rack_low.z, rack_high.z])
	_check(rack_low.distance_to(Vector3(6.29, 1.45, 6.45)) < 0.002 and rack_high.distance_to(Vector3(6.58, 2.055, 8.05)) < 0.002,
		"it lands exactly where Codex sited it, crockery included")
	# Backed onto the right wall's inner face at 6.58, which carries no openings; the back window
	# at Z 8.925 is clear of the rack's far end.
	_check(absf(rack_high.x - 6.58) < 0.002, "its back is flush with the wall's inner face: %.3f" % rack_high.x)
	_check(rack_high.z < 8.925, "and it ends well before the back window: %.3f against 8.925" % rack_high.z)
	# The tap is the thing most likely to be fouled: its envelope tops out at 1.372.
	_check(rack_low.y > 1.372, "nothing on the rack reaches down into the tap's envelope: %.3f against 1.372" % rack_low.y)

	# ---- the shelves' grain seed ----
	#
	# **The mistake this guards against has been warned about twice and made once.** A Joinery
	# member's grain comes from `(label + str(position)).hash()`, and the position must be the
	# ORIGINAL recipe's, never the plot position the member ends up at. Reseed by where it now
	# stands and you get a different plank: same size, same material, different wood.
	#
	# The expected mesh is rebuilt here from the original recipe's own literals — label
	# `WallRackShelf` at `(2.385, 1.56|1.95, 3.30)` — rather than from anything `rack_shelves()`
	# returns, so changing production to seed by plot position fails this.
	#
	# **And the negative half, which is the point.** The seed moves UVs rather than vertices, so a
	# check that only compared geometry would pass whatever seed was used and report a green tick
	# for a test that cannot fail. The wrong seed is therefore built too, and must NOT match.
	var seeded := 0
	var wrong_matched := 0
	for shelf_y: float in [1.56, 1.95]:
		var original := Vector3(2.385, shelf_y, 3.30)
		var size := Vector3(.29, .025, 1.60)
		var want: Mesh = Joinery.member_source(size, ("WallRackShelf" + str(original)).hash())
		var astray: Mesh = Joinery.member_source(size, ("WallRackShelf" + str(Fitout.RACK_AT + original)).hash())
		for entry: Array in spec.get("appended", []):
			if entry.size() < 3: continue
			if (entry[1] as Transform3D).origin.distance_to(Fitout.RACK_AT + original) > 0.001: continue
			if _same_grain(entry[0] as Mesh, want): seeded += 1
			if _same_grain(entry[0] as Mesh, astray): wrong_matched += 1
	_check(seeded == 2, "both shelves carry the grain the ORIGINAL recipe seeds, not their plot position: %d" % seeded)
	_check(wrong_matched == 0, "and the plot-seeded grain really is a different plank, so this check can fail: %d matched" % wrong_matched)

	# ---- does 16 mm actually separate the dishes? ----
	#
	# Codex established the original 12 mm pitch interpenetrates, from the profile table: maximum
	# vertical ceramic thickness 15.368 mm at radius 55. I changed the pitch on the strength of
	# that and asserted nothing, which leaves the fix resting on someone else's arithmetic about a
	# shape neither of us had measured as built.
	#
	# Two identical coaxial dishes offset by `pitch` miss each other exactly when the ceramic's
	# vertical thickness at every radius is less than the pitch. So this measures that thickness on
	# the emitted lathe: vertices binned by radius, and the worst bin's Y span taken. It is the
	# same claim, made against the mesh rather than the recipe, and it would have failed at 12 mm.
	var dish: Mesh = null
	for entry: Array in spec.get("appended", []):
		if entry.size() < 3 or entry[2] is ShaderMaterial: continue
		if absf((entry[1] as Transform3D).origin.y - (Fitout.RACK_AT.y + 1.573)) < 0.001: dish = entry[0]
	_check(dish != null, "the first dish is there to measure")
	if dish != null:
		# **Measured on the surface, not on its corners.** The first version of this binned vertices
		# by radius and reported 9 mm — because a lathe only has vertices at its profile's
		# breakpoints, and the thickest section at radius 55 falls in the middle of a segment where
		# the inner wall has no vertex at all. It read the one radius where both surfaces happen to
		# have a vertex, the axis, and called that the maximum. The negative half of this check is
		# what caught it: 9 mm would have been safe at 12 mm pitch too, so the assertion that the
		# original was unsafe failed and said so.
		#
		# So the surface is crossed rather than sampled: every mesh edge that spans a given radius
		# is interpolated to find where the ceramic actually is at that radius.
		var arrays: Array = dish.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		var total: int = (index as PackedInt32Array).size() if index != null else points.size()
		var edges: Array = []
		for n: int in range(0, total, 3):
			var corner: Array = []
			for k: int in 3:
				var p: Vector3 = points[index[n + k] if index != null else n + k]
				corner.append(Vector2(Vector2(p.x, p.z).length(), p.y))
			for pair: Array in [[corner[0], corner[1]], [corner[1], corner[2]], [corner[2], corner[0]]]:
				edges.append(pair)
		var thickest := 0.0
		var at_radius := 0
		for step: int in range(1, 121):
			var r := float(step) * 0.001
			var under := INF
			var over := -INF
			for pair: Array in edges:
				var a: Vector2 = pair[0]
				var b: Vector2 = pair[1]
				if absf(a.x - b.x) < 0.000001:
					if absf(a.x - r) > 0.0005: continue
					under = minf(under, minf(a.y, b.y))
					over = maxf(over, maxf(a.y, b.y))
					continue
				if r < minf(a.x, b.x) or r > maxf(a.x, b.x): continue
				var y: float = a.y + (b.y - a.y) * ((r - a.x) / (b.x - a.x))
				under = minf(under, y)
				over = maxf(over, y)
			if over - under > thickest:
				thickest = over - under
				at_radius = step
		print("RAMEN_INFO the dish's thickest ceramic is %.3f mm at radius %d mm, against a %.0f mm pitch" % [
			thickest * 1000.0, at_radius, Fitout.DISH_PITCH * 1000.0])
		_check(thickest < Fitout.DISH_PITCH,
			"so the stack really is separated, measured on the mesh and not the recipe: %.3f mm under %.0f" % [
				thickest * 1000.0, Fitout.DISH_PITCH * 1000.0])
		# And the figure that made the original wrong, so this check is known to discriminate.
		_check(thickest > 0.012, "while the original 12 mm pitch would not have been: %.3f mm over 12" % (thickest * 1000.0))

	# ---- the folded hood ----
	# The INTACT hood, because the duct removes its rear end for the port — these checks are about
	# the member set the Yakitori source supplies, not about what the duct then does to it.
	var hood: Array = Fitout.hood_boxes(false)
	var hood_low := Vector3(INF, INF, INF)
	var hood_high := Vector3(-INF, -INF, -INF)
	var baffles := 0
	for piece: Dictionary in hood:
		if str(piece.id) == "hood_baffle": baffles += 1
		var half: Vector3 = (piece.size as Vector3) * 0.5
		var at: Vector3 = piece.centre
		hood_low = Vector3(minf(hood_low.x, at.x - half.x), minf(hood_low.y, at.y - half.y), minf(hood_low.z, at.z - half.z))
		hood_high = Vector3(maxf(hood_high.x, at.x + half.x), maxf(hood_high.y, at.y + half.y), maxf(hood_high.z, at.z + half.z))
	print("RAMEN_INFO the hood is %d members (%d baffles) spanning plot %.4f..%.4f x %.4f..%.4f x %.4f..%.4f" % [
		hood.size(), baffles, hood_low.x, hood_high.x, hood_low.y, hood_high.y, hood_low.z, hood_high.z])
	_check(hood.size() == 10 and baffles == 5, "a top, two sides, two ends and five baffles: %d members, %d baffles" % [hood.size(), baffles])
	# Codex's envelope, derived by it from the same Yakitori source and mapping. Two routes again.
	_check(absf(hood_low.x - 5.9725) < 0.001 and absf(hood_high.x - 6.5475) < 0.001,
		"its X matches Codex's envelope: %.4f..%.4f against 5.9725..6.5475" % [hood_low.x, hood_high.x])
	_check(absf(hood_low.z - 3.8775) < 0.001 and absf(hood_high.z - 5.9225) < 0.001,
		"its Z too: %.4f..%.4f against 3.8775..5.9225" % [hood_low.z, hood_high.z])
	_check(absf(hood_low.y - 2.25) < 0.001 and absf(hood_high.y - 2.4825) < 0.001,
		"and its Y: %.4f..%.4f against 2.25..2.4825" % [hood_low.y, hood_high.y])
	_check(hood_high.y < 2.55, "it clears the ceiling underside by %.0f mm" % ((2.55 - hood_high.y) * 1000.0))
	# The riser the original builds straight after the baffles must NOT have come along.
	_check(hood_high.y < 2.6, "the ExtractDuctToCeiling riser was left behind, as agreed: top is %.4f" % hood_high.y)
	# **The underside stays open.** An extract canopy with a closed mouth is a lid.
	var mouth := Fitout.hood_underside()
	var closing: Array = []
	for piece: Dictionary in hood:
		if str(piece.id) == "hood_baffle": continue
		var half: Vector3 = (piece.size as Vector3) * 0.5
		var at: Vector3 = piece.centre
		if _overlaps(at - half, at + half, mouth.position, mouth.position + mouth.size): closing.append(str(piece.id))
	for piece: Dictionary in Fitout.bench_boxes():
		var half: Vector3 = (piece.size as Vector3) * 0.5
		var at: Vector3 = piece.centre
		if _overlaps(at - half, at + half, mouth.position, mouth.position + mouth.size): closing.append(str(piece.id))
	_check(closing.is_empty(), "the hood's underside is open: %s" % ("clear" if closing.is_empty() else ", ".join(PackedStringArray(closing))))
	# And it must actually be over the pots rather than beside them.
	_check(hood_low.z < 4.55 and hood_high.z > 5.20 and hood_low.x < 6.26 and hood_high.x > 6.26,
		"both cooking positions are under it")

	# ---- the duct from hood to wall ----
	# The TUBE, without the port pieces: those are as wide as the hood panel they replace, so
	# measuring both against one envelope made a correct port look like a geometry fault.
	var duct: Array = Fitout.duct_tube_boxes()
	var duct_low := Vector3(INF, INF, INF)
	var duct_high := Vector3(-INF, -INF, -INF)
	for piece: Dictionary in duct:
		var half: Vector3 = (piece.size as Vector3) * 0.5
		var at: Vector3 = piece.centre
		duct_low = Vector3(minf(duct_low.x, at.x - half.x), minf(duct_low.y, at.y - half.y), minf(duct_low.z, at.z - half.z))
		duct_high = Vector3(maxf(duct_high.x, at.x + half.x), maxf(duct_high.y, at.y + half.y), maxf(duct_high.z, at.z + half.z))
	print("RAMEN_INFO the duct is %d pieces spanning plot %.3f..%.3f x %.3f..%.3f x %.3f..%.3f" % [
		duct.size(), duct_low.x, duct_high.x, duct_low.y, duct_high.y, duct_low.z, duct_high.z])
	_check(absf(duct_low.x - 6.158) < 0.001 and absf(duct_high.x - 6.362) < 0.001,
		"its X matches Codex's envelope: %.3f..%.3f against 6.158..6.362" % [duct_low.x, duct_high.x])
	_check(absf(duct_high.y - 2.454) < 0.001 and absf(duct_low.y - 2.218) < 0.001,
		"and its Y: %.3f..%.3f against 2.218..2.454" % [duct_low.y, duct_high.y])
	# The narrowest clear section anywhere along the path — inside each run and across each
	# junction. The old step pinched this to 167 mm and Codex rejected it; the chamber holds the
	# full port width because the path drops INSIDE it rather than through a shared prism.
	var clear := Fitout.duct_narrowest()
	print("RAMEN_INFO the narrowest clear section along the duct is %.0f mm; the rejected step pinched it to 167" % (clear * 1000.0))
	_check(clear >= 0.199, "the duct holds its port width the whole way: %.0f mm" % (clear * 1000.0))
	# **It butts the sleeve and never enters it.** 204 mm outer will not fit a 200 mm bore.
	_check(absf(duct_high.z - 8.85) < 0.001,
		"it stops dead on the sleeve's indoor face rather than entering the bore: %.3f against 8.85" % duct_high.z)
	_check(duct_high.z <= EXPECT_MIN.z + 0.001,
		"so nothing of it is inside the wall: %.3f against the aperture at %.3f" % [duct_high.z, EXPECT_MIN.z])
	# **The lumen stays clear.** A duct with a blocked bore is a steel bar with a tidy outline.
	var in_lumen: Array = []
	var every: Array = Fitout.duct_boxes() + Fitout.hood_boxes() + Fitout.bench_boxes() + Fitout.member_boxes(spec.get("size", Vector2.ZERO))
	for air: AABB in Fitout.duct_lumen():
		for piece: Dictionary in every:
			var half: Vector3 = (piece.size as Vector3) * 0.5
			var at: Vector3 = piece.centre
			if _overlaps(at - half, at + half, air.position, air.position + air.size): in_lumen.append(str(piece.id))
	_check(in_lumen.is_empty(), "the duct's lumen is clear from hood to wall: %s" % (
		"clear" if in_lumen.is_empty() else ", ".join(PackedStringArray(in_lumen))))
	# The hood's rear end must have been removed, or the duct opens into a closed panel.
	var ends := 0
	for piece: Dictionary in Fitout.hood_boxes():
		if str(piece.id) == "hood_end": ends += 1
	_check(ends == 1, "the hood's rear end was removed for the port rather than left in place: %d ends remain" % ends)
	_check(Fitout.hood_boxes(false).size() == 10, "and with the duct off the hood is whole again: %d members" % Fitout.hood_boxes(false).size())
	_check(duct_high.y < 2.55, "the duct clears the ceiling by %.0f mm" % ((2.55 - duct_high.y) * 1000.0))

	# ---- the stockpots ----
	var pots: Array = Fitout.pot_drums()
	var spec_drums: Array = spec.get("drums", [])
	_check(pots.size() == 10, "two pots as a four-segment turned profile plus broth: %d drums" % pots.size())

	# **The profile must be a chain.** Each segment has to begin exactly where the last one ended,
	# in height AND radius. The previous version put a wider ring above the body with a bare
	# 12 mm radial gap between them — it looked like a lip from the side and was a hole from
	# everywhere else, and Codex's rays went through it. A gap of any size fails this.
	for pot: Dictionary in Fitout.POTS:
		var chain: Array = Fitout.pot_profile(pot)
		var broken := 0
		for i: int in chain.size() - 1:
			var here: Array = chain[i]
			var next: Array = chain[i + 1]
			if absf(float(here[1]) - float(next[0])) > 0.0001: broken += 1      # height
			if absf(float(here[3]) - float(next[2])) > 0.0001: broken += 1      # radius
		_check(broken == 0, "the pot at z %.2f is a connected profile with no gap between segments: %d breaks" % [float(pot.z), broken])
	# And the rim must really roll: out past the body, then back in. A profile that only widens
	# is a funnel, not a pot.
	for pot: Dictionary in Fitout.POTS:
		var chain: Array = Fitout.pot_profile(pot)
		var widest := 0.0
		for seg: Array in chain: widest = maxf(widest, maxf(float(seg[2]), float(seg[3])))
		var last: Array = chain[chain.size() - 1]
		_check(widest > float(pot.radius) and float(last[3]) < float(pot.radius),
			"its rim rolls out to %.4f and back in to %.4f, inside the body's %.4f" % [widest, float(last[3]), float(pot.radius)])
	var drums_found := 0
	for pot: Array in pots:
		for entry: Array in spec_drums:
			if entry.size() < 5: continue
			if (entry[0] as Vector3).distance_to(pot[0] as Vector3) > 0.001: continue
			if absf(float(entry[1]) - float(pot[1])) > 0.001: continue
			drums_found += 1
			break
	_check(drums_found == pots.size(), "and all of them reached the spec's drums: %d of %d" % [drums_found, pots.size()])

	# The hob frame's upper face: a pot stands on it, because at 0.22 lip radius and more it is
	# far wider than a 0.22 well and bridges the ring rather than dropping into it.
	var stand: float = Fitout.BENCH_TOP_Y + Fitout.BENCH_TOP.y * 0.5 + Fitout.HOB_RISE
	var lowest := INF
	var highest := -INF
	var widest := 0.0
	for pot: Array in pots:
		var at: Vector3 = pot[0]
		var h := float(pot[2])
		lowest = minf(lowest, at.y - h * 0.5)
		highest = maxf(highest, at.y + h * 0.5)
		widest = maxf(widest, float(pot[1]))
	print("RAMEN_INFO the pots stand on %.3f and reach %.3f; widest radius %.4f against a %.2f well" % [
		lowest, highest, widest, Fitout.WELL])
	_check(absf(lowest - stand) < 0.001, "they stand on the hob frame rather than floating or sinking: %.3f against %.3f" % [lowest, stand])
	_check(widest * 2.0 > Fitout.WELL,
		"and each really is too wide to drop into its well, which is why it sits on the frame: %.4f across against %.2f" % [widest * 2.0, Fitout.WELL])
	_check(highest < 2.55, "their rims are under the ceiling: %.3f against 2.55" % highest)
	# The broth must be inside the pot, below the rim — a disc sitting on top of the lip would
	# read as a lid and the original's recipe puts it under.
	var broth_high := -INF
	for pot: Array in pots:
		if (pot[4] as Color).is_equal_approx(Fitout.BROTH): broth_high = maxf(broth_high, float((pot[0] as Vector3).y))
	_check(broth_high < highest, "the broth sits below the rim, not on it: %.3f against %.3f" % [broth_high, highest])

	# ---- what the two representations actually EMIT round the vent ----
	#
	# Codex's review named this limit exactly: everything above is source and data evidence, and
	# none of it builds the house. So this builds BOTH representations from the decorated spec and
	# compares the opaque triangles they really emit in the vent's neighbourhood.
	#
	# **Scoped to the vent on purpose.** LOOK and FULL legitimately partition the whole house
	# differently — LOOK merges closed door leaves into the shell and pools glazing into one Panes
	# mesh where FULL keeps separate nodes — so a whole-house comparison would fail for reasons
	# that have nothing to do with this component. The claim being tested is "the vent is the same
	# in both", and that is what is tested. The wider parity question is not answered here and is
	# not implied.
	var look: Node3D = HouseKit.build_look(spec)
	var full: Node3D = HouseKit.build(spec, true)
	root.add_child(look)
	root.add_child(full)
	for i: int in 2: await process_frame
	var near := AABB(EXPECT_MIN - Vector3.ONE * 0.05, (EXPECT_MAX - EXPECT_MIN) + Vector3.ONE * 0.10)
	var look_tris := _triangles_near(look, look, near)
	var full_tris := _triangles_near(full, full, near)
	print("RAMEN_INFO round the vent, LOOK emits %d opaque triangles and FULL emits %d" % [look_tris.size(), full_tris.size()])
	# **A floor, not "more than nothing".** This said `> 0` and passed on 2 stray triangles of
	# background wall when the fitout was off — a check whose entire job is proving emission,
	# satisfied by the absence of what it was proving. Eight members are 96 triangles before the
	# wall's own cut pieces, so anything near zero is the feature missing, not a thin vent.
	_check(look_tris.size() >= 96,
		"the vent is really emitted, not merely specified: %d triangles in LOOK, against 96 for its eight members alone" % look_tris.size())
	_check(look_tris.size() == full_tris.size() and look_tris.size() > 0,
		"LOOK and FULL emit the same number of triangles there: %d and %d" % [look_tris.size(), full_tris.size()])
	# Counts can match while the geometry differs, so every triangle is paired by position.
	var unpaired := 0
	var taken := {}
	for a: Vector3 in look_tris:
		var hit := -1
		for j: int in full_tris.size():
			if taken.has(j): continue
			if a.distance_to(full_tris[j]) < 0.0015:
				hit = j
				break
		if hit < 0: unpaired += 1
		else: taken[hit] = true
	_check(unpaired == 0,
		"and every one of them has its twin in the other, to 1.5 mm: %d without one" % unpaired)

	# **The bench needs the same evidence, and Codex was right to say so.** Everything above about
	# the bench reads `bench_boxes()` — source data. That the decorator appends those records
	# correctly does not establish that the kit emitted them, which is a different claim and the
	# one a player actually sees. So the same extraction runs over the bench's own neighbourhood.
	var bench_box := AABB(bench_low - Vector3.ONE * 0.05, (bench_high - bench_low) + Vector3.ONE * 0.10)
	var look_bench := _triangles_near(look, look, bench_box)
	var full_bench := _triangles_near(full, full, bench_box)
	print("RAMEN_INFO round the bench, LOOK emits %d opaque triangles and FULL emits %d" % [look_bench.size(), full_bench.size()])
	_check(look_bench.size() >= 108,
		"the bench is really emitted, not merely specified: %d triangles, against 108 for nine plain boxes" % look_bench.size())
	# `> 0` as well as equal: zero against zero is absence twice, not agreement.
	_check(look_bench.size() == full_bench.size() and look_bench.size() > 0,
		"LOOK and FULL emit the same number there: %d and %d" % [look_bench.size(), full_bench.size()])
	var bench_unpaired := 0
	var bench_taken := {}
	for a: Vector3 in look_bench:
		var hit := -1
		for j: int in full_bench.size():
			if bench_taken.has(j): continue
			if a.distance_to(full_bench[j]) < 0.0015:
				hit = j
				break
		if hit < 0: bench_unpaired += 1
		else: bench_taken[hit] = true
	_check(bench_unpaired == 0, "and each has its twin to 1.5 mm: %d without one" % bench_unpaired)

	# **Is the broth actually visible, or sealed under a lid?**
	#
	# The record check below says the broth sits under the rim, and it passed perfectly while both
	# pots were closed cylinders: `ShellMesh.drum` caps BOTH ends, so each pot had a steel lid over
	# its contents and nothing at the record level could tell. Codex found it by reading the
	# primitive. The only way to answer it is to look at emitted geometry down the pot's axis.
	#
	# A column on each pot's centreline, from just above the broth to above the lip. The lip ring
	# sits at r + 0.012, far outside this column, so anything found in it is a cap.
	var lidded := 0
	for pot: Dictionary in Fitout.POTS:
		var stand_y: float = Fitout.BENCH_TOP_Y + Fitout.BENCH_TOP.y * 0.5 + Fitout.HOB_RISE
		var broth_top: float = stand_y + float(pot.tall) - Fitout.POT_BROTH_BELOW + 0.002
		var rim: float = stand_y + float(pot.tall) + Fitout.POT_LIP_TALL + 0.005
		var column := AABB(Vector3(Fitout.BENCH_X - 0.10, broth_top + 0.003, float(pot.z) - 0.10),
			Vector3(0.20, rim - broth_top, 0.20))
		var over := _triangles_near(look, look, column)
		if not over.is_empty(): lidded += 1
		print("RAMEN_INFO above the broth in the pot at z %.2f: %d emitted triangles (0 means you can see into it)" % [
			float(pot.z), over.size()])
	_check(lidded == 0, "neither pot has a lid over its broth: %d do" % lidded)
	# And the broth must really be there to see, not merely absent of a cap.
	var broth_seen := 0
	for pot: Dictionary in Fitout.POTS:
		var stand_y: float = Fitout.BENCH_TOP_Y + Fitout.BENCH_TOP.y * 0.5 + Fitout.HOB_RISE
		var at_broth: float = stand_y + float(pot.tall) - Fitout.POT_BROTH_BELOW
		var disc := AABB(Vector3(Fitout.BENCH_X - 0.10, at_broth - 0.006, float(pot.z) - 0.10), Vector3(0.20, 0.012, 0.20))
		if not _triangles_near(look, look, disc).is_empty(): broth_seen += 1
	_check(broth_seen == Fitout.POTS.size(), "and there is broth in both to look at: %d of %d" % [broth_seen, Fitout.POTS.size()])

	# ---- does the cost report see the appended channel? ----
	#
	# **It did not, and nothing in this file noticed.** The appended timber channel landed while
	# `house_kit`'s cost report still summed the shell, the doors and the panes alone, so this house
	# reported the same 3624 triangles whether or not it carried 924 of real cabinet timber. Codex
	# found it by comparing the reported delta against the emitted delta, which is the only
	# comparison that could have: every number the report produced agreed with every other one.
	#
	# So that is the comparison here. The same spec builds twice, once with `appended` erased, and
	# the house's own reported total is set against the triangles it really emits. Nothing in the
	# first check trusts 924 — the two measurements are compared with each other, and 924 is pinned
	# separately as Codex's independently measured figure.
	var bare: Dictionary = spec.duplicate()
	bare.erase("appended")
	var bare_look: Node3D = HouseKit.build_look(bare)
	root.add_child(bare_look)
	for i: int in 2: await process_frame
	var reported := int(look.get_meta("triangles")) - int(bare_look.get_meta("triangles"))
	var emitted := _emitted_triangles(look) - _emitted_triangles(bare_look)
	print("RAMEN_INFO the appended channel: %d triangles reported, %d emitted (totals %d and %d)" % [
		reported, emitted, int(look.get_meta("triangles")), int(bare_look.get_meta("triangles"))])
	_check(reported == emitted,
		"the cost report sees the appended timber: %d more reported against %d more emitted" % [reported, emitted])
	# **Codex's 924 stays pinned as its own number.** The rack added 1,920 triangles of crockery to
	# the same channel, and letting the verified figure dissolve into a larger total would quietly
	# discard an independently measured result. So the timber is counted separately and both are
	# asserted: ten lathes at 192 each — sixteen segments by six profile rows by two — and the 924
	# that Codex matched attribute by attribute.
	var cabinet_triangles := 0
	var shelf_triangles := 0
	for entry: Array in spec.get("appended", []):
		if entry.size() < 3 or not (entry[2] is ShaderMaterial): continue
		var source: Mesh = entry[0]
		if source == null: continue
		var here := 0
		for s: int in source.get_surface_count():
			var arrays: Array = source.surface_get_arrays(s)
			if arrays.is_empty(): continue
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			var count: int = (index as PackedInt32Array).size() if index != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			here += count / 3
		var where: Vector3 = (entry[1] as Transform3D).origin
		var is_shelf := false
		for shelf: Dictionary in Fitout.rack_shelves():
			if where.distance_to(shelf.centre as Vector3) < 0.001: is_shelf = true
		if is_shelf: shelf_triangles += here
		else: cabinet_triangles += here
	print("RAMEN_INFO of that, %d are cabinet timber, %d the rack's shelves, %d its crockery" % [
		cabinet_triangles, shelf_triangles, emitted - cabinet_triangles - shelf_triangles])
	_check(cabinet_triangles == 924, "the cabinet timber is still Codex's independently measured 924: %d" % cabinet_triangles)
	_check(shelf_triangles == 88, "the two shelves are 44 triangles each, which is what a chamfered Joinery member costs: %d" % shelf_triangles)
	_check(emitted - cabinet_triangles - shelf_triangles == 1920, "and the ten lathes are 192 each: %d" % (emitted - cabinet_triangles - shelf_triangles))
	_check(int(look.get_meta("appended_triangles")) == emitted,
		"the house names the channel rather than folding it into the shell's figure: %d" % int(look.get_meta("appended_triangles")))
	bare_look.free()

	# ---- the two plain tints ----
	#
	# **The check that was missing while three invented colours shipped.** The cream door panels and
	# every metal member ride the shared house material, so their one surviving original property is
	# the vertex colour. I had written `#e6e0cf`, `#b9bdc0` and `#aeb3b6` — a near-white and two
	# light stainless greys — where the original fixture is a warm tan and a dark green-grey, which
	# bleached the door panels and turned painted metal into chrome on the pulls, the basin, the prep
	# top, the rims and the tap. Every check in this file read geometry, so none of them cared.
	#
	# The authority is `source_albedo_rgba` in Codex's member export, identical across every member
	# of each key, and matching `midori_south_street_details.gd::_materials`. The first check names
	# it; the next two read colour back out of the built mesh, because a right constant that never
	# reaches a vertex is no better than a wrong one. The last is the regression guard: the three
	# values I invented must appear on nothing.
	var original_cream := Color("#c5b591")
	var original_metal := Color("#404b44")
	_check(Fitout.CREAM.is_equal_approx(original_cream) and Fitout.FIXTURE_METAL.is_equal_approx(original_metal),
		"the fixture's two plain tints are the original's own: %s and %s" % [Fitout.CREAM.to_html(false), Fitout.FIXTURE_METAL.to_html(false)])
	var cream_seen := _colour_count(look, original_cream)
	var metal_seen := _colour_count(look, original_metal)
	print("RAMEN_INFO emitted vertices at the original tints: %d cream, %d metal" % [cream_seen, metal_seen])
	# Two cream boxes and fifteen metal ones reach the blocks channel, at 24 vertices a box.
	_check(cream_seen >= 48, "the cream panels really emit the original's tan: %d vertices" % cream_seen)
	_check(metal_seen >= 360, "and the metalwork the original's dark green-grey: %d vertices" % metal_seen)
	var invented := 0
	for wrong: Color in [Color("#e6e0cf"), Color("#b9bdc0"), Color("#aeb3b6")]:
		invented += _colour_count(look, wrong)
	_check(invented == 0, "and nothing is left wearing a colour I invented: %d vertices" % invented)

	look.free()
	full.free()

	print("RAMEN_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


## Do two Joinery members carry the same grain? Compared on UVs, because that is where the seed
## lives: two members of one size differ in their grain mapping and not in their corners.
func _same_grain(a: Mesh, b: Mesh) -> bool:
	if a == null or b == null or a.get_surface_count() == 0 or b.get_surface_count() == 0: return false
	var one: Array = a.surface_get_arrays(0)
	var two: Array = b.surface_get_arrays(0)
	if one.is_empty() or two.is_empty(): return false
	if one[Mesh.ARRAY_TEX_UV] == null or two[Mesh.ARRAY_TEX_UV] == null: return false
	var first: PackedVector2Array = one[Mesh.ARRAY_TEX_UV]
	var second: PackedVector2Array = two[Mesh.ARRAY_TEX_UV]
	if first.size() != second.size(): return false
	for i: int in first.size():
		if not first[i].is_equal_approx(second[i]): return false
	return true


## Centroids of every opaque triangle a built house emits inside `box`, in house-local space.
##
## House-local, accumulated down from the house root rather than taken through a global inverse:
## the comparison means "are these built the same", which should not depend on where they stand.
## Every surface of every mesh, because a reader that stops at surface 0 reports half a house.
func _triangles_near(node: Node, house: Node3D, box: AABB) -> Array:
	var out: Array = []
	var instance := node as MeshInstance3D
	if instance != null and instance.mesh != null:
		var pane: Material = preload("res://scripts/interior_kit/window.gd").pane_material()
		var to_house: Transform3D = house.global_transform.affine_inverse() * instance.global_transform
		for s: int in instance.mesh.get_surface_count():
			if instance.get_active_material(s) == pane: continue
			var arrays: Array = instance.mesh.surface_get_arrays(s)
			if arrays.is_empty(): continue
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			var total: int = (index as PackedInt32Array).size() if index != null else points.size()
			for n: int in range(0, total, 3):
				var a: Vector3 = to_house * points[index[n] if index != null else n]
				var b: Vector3 = to_house * points[index[n + 1] if index != null else n + 1]
				var c: Vector3 = to_house * points[index[n + 2] if index != null else n + 2]
				var middle := (a + b + c) / 3.0
				if box.has_point(middle): out.append(middle)
	for child: Node in node.get_children(): out.append_array(_triangles_near(child, house, box))
	return out


## Every triangle a built tree really emits, across every surface of every mesh, panes included.
## This counts what the house is, not what is opaque, because that is what a cost report claims to.
func _emitted_triangles(node: Node) -> int:
	var total := 0
	var instance := node as MeshInstance3D
	if instance != null and instance.mesh != null:
		for s: int in instance.mesh.get_surface_count():
			var arrays: Array = instance.mesh.surface_get_arrays(s)
			if arrays.is_empty(): continue
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			if index != null and (index as PackedInt32Array).size() > 0:
				total += (index as PackedInt32Array).size() / 3
			else:
				total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	for child: Node in node.get_children(): total += _emitted_triangles(child)
	return total


## How many emitted vertices carry `want`, anywhere in a built tree. Within 1/255 per channel,
## because a committed surface may hold its colours packed to eight bits a channel.
func _colour_count(node: Node, want: Color) -> int:
	var total := 0
	var instance := node as MeshInstance3D
	if instance != null and instance.mesh != null:
		for s: int in instance.mesh.get_surface_count():
			var arrays: Array = instance.mesh.surface_get_arrays(s)
			if arrays.is_empty() or arrays[Mesh.ARRAY_COLOR] == null: continue
			for c: Color in (arrays[Mesh.ARRAY_COLOR] as PackedColorArray):
				if absf(c.r - want.r) < 0.004 and absf(c.g - want.g) < 0.004 and absf(c.b - want.b) < 0.004:
					total += 1
	for child: Node in node.get_children(): total += _colour_count(child, want)
	return total
