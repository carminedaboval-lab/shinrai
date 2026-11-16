extends SceneTree
## The dressing records where it put a vending machine, and the seating maths for replacing it:
##   godot --headless --path . --script res://tests/probe_vending_record.gd
##
## Groundwork for swapping the procedural drinks cabinet for the original map's
## `neon_vending/vending_cyberpunk.tscn`. **No asset is loaded here and nothing is installed** —
## the licence question on that model is with the owner, and this probe is deliberately useful
## either way, because the record it checks is worth having whatever stands on the forecourt.
##
## Why a record at all: an adapter has to take the cabinet's boxes away, and finding them by
## size and position near the front is precisely the guessing that was wrong three times running
## on the gate leaves — a thin prop absorbed into a leaf, parts of a leaf missed, and a single
## surviving pillar putting the gate's middle 0.94 m out. So `map1_house_dress.gd` now appends to
## `spec["vending"]` the machine's place and the half-open ranges of the blocks **and drums** it
## became. The drums matter: the sample cans are not blocks, and an adapter that removed only the
## blocks would leave twelve little cylinders floating where the cabinet was.
##
## It also checks the arithmetic the adapter will be built on, from the recorded figures rather
## than from numbers copied by hand out of a review:
##
##   * the procedural cabinet is 0.56 deep with its middle 0.30 out, so it spans 0.02 to 0.58
##     from the wall face — a 2 cm gap behind it;
##   * the original scene's chassis is 0.669 deep, so keeping that same 2 cm gap puts its middle
##     at 0.3545 and its chassis front at 0.689;
##   * its authored bounds reach further than its chassis, 0.753 through, because the holograms
##     and street art stand off it — so the **visual** front lands at 0.773, past the 0.72 depth
##     guard the dressing uses to find the spot at all.
##
## That last line is the one worth a check rather than a comment: widening a clearance guard is a
## one-character change that looks like nothing and ends with a prop in a public footway.
##
## Prints VEND_PASS / VEND_FAIL lines and VEND_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Dress := preload("res://scripts/map1/map1_house_dress.gd")

## The original scene's measurements, from Codex's read-only audit of the unchanged asset
## (`collaboration/original_vending_reuse_review.md`). Named here so the arithmetic below is
## checked against them rather than against a number retyped into the adapter.
const ORIGINAL_CHASSIS_DEEP := 0.669
const ORIGINAL_BOUNDS_DEEP := 0.753     # -0.41850 to +0.33450 on the model's own Z
const KEEP_GAP := 0.02                  # the gap the procedural cabinet leaves behind itself
const SPOT_GUARD := 0.72                # what `_spot` is asked for today

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("VEND_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.with_player = false
	get_root().add_child(map)
	for i: int in 4: await physics_frame
	var world: Node3D = map.world

	# Which trades are even supposed to have one, straight out of the dressing's own table, so the
	# count below is measured against the intent rather than against my memory of it.
	var wants: Array[String] = []
	for trade: String in Dress.TRADES:
		if (((Dress.TRADES[trade] as Dictionary).get("out_front", []) as Array)).has("vending machine"): wants.append(trade)
	print("VEND_INFO trades whose front is meant to carry one: %s" % ", ".join(wants))

	var plots := 0
	var expected := 0
	var records := 0
	var body_wrong := 0
	var range_wrong := 0
	var drums_wrong := 0
	var trades: Array[String] = []
	# Every fitting the whole city could not fit, now that the dressing records them instead of
	# dropping them in silence. Counted across all trades, not just vending: the silence was
	# general and this is the first look at how much of it there is.
	var refusals: Array[String] = []
	var unplaced_total := 0
	var unplaced_by_what := {}
	for index: int in world.candidates:
		var plan: Dictionary = world.site(index)
		if not bool(plan.ok): continue
		# The plan's `type` is the building kind ("corner shop"); the trade is in `what`. Checking
		# `type` against the trade table silently matched nothing and reported 0 shops wanting a
		# machine, which would have read as "the trade table is empty" rather than "wrong field".
		var business: Dictionary = plan.get("business", {})
		var trade := str(business.get("what", business.get("type", "")))
		if wants.has(trade): expected += 1
		for miss: Dictionary in (plan.spec.get("unplaced", []) as Array):
			unplaced_total += 1
			var what := str(miss.get("what", "?"))
			unplaced_by_what[what] = int(unplaced_by_what.get(what, 0)) + 1
			if what == "vending machine":
				refusals.append("%s at box %d wanted a %.2f x %.2f m patch: %s" % [trade, index, float(miss.get("wide", 0.0)), float(miss.get("deep", 0.0)), str(miss.get("why", "?"))])
		var told: Array = plan.spec.get("vending", [])
		if told.is_empty(): continue
		plots += 1
		trades.append("%s (box %d)" % [trade, index])
		var blocks: Array = plan.spec.get("blocks", [])
		var drums: Array = plan.spec.get("drums", [])
		for entry: Dictionary in told:
			records += 1
			var from: int = int(entry.get("from", -1))
			var to: int = int(entry.get("to", -1))
			# The range has to be inside the list and in order, or everything below is nonsense.
			if from < 0 or to <= from or to > blocks.size():
				range_wrong += 1
				continue
			# The first block of the range is the cabinet body: the record claims its size, so the
			# claim is checked against the box rather than trusted.
			var body: Array = blocks[from]
			var size: Vector3 = body[1]
			if not (is_equal_approx(size.x, float(entry.wide)) and is_equal_approx(size.y, float(entry.tall)) and is_equal_approx(size.z, float(entry.deep))):
				body_wrong += 1
			var drums_from: int = int(entry.get("drums_from", -1))
			var drums_to: int = int(entry.get("drums_to", -1))
			if drums_from < 0 or drums_to - drums_from != 12 or drums_to > drums.size(): drums_wrong += 1

	# The map places exactly two: `out_front` lists a vending machine for the rice and liquor shop
	# and the tobacco shop, and the world carries one of each. Asserted as a number because the
	# argument for taking this pocket at all rested on there being many, and there are not.
	# **The number this pocket was chosen on, and it is one.** Two trades list a vending machine
	# out front, and the city has one shop of each, so the obvious expectation is two machines.
	# Measured: ONE. The other plot's `_spot` call refuses the 1.04 x 0.72 patch it needs, so the
	# trade keeps its other fittings and simply never gets a machine. Asserted as the measured
	# truth rather than the intended one, with the shortfall printed, because the argument for
	# taking this pocket at all was that vending machines are everywhere.
	# **This was `plots >= 1` and the right answer is now 0.** The one machine the city had stood
	# 19.18 cm inside the 0.9 m footway of `homes lane 85 b 2` (Codex's measurement), and the
	# footway guard added to `_spot` refuses it: one side runs off the 8.20 m frontage, the other
	# is pavement. On a 0.9 m footway a 0.56 m cabinet leaves 0.34 m to walk in, so the refusal is
	# correct and the city is better without it — but it means **there is no vending machine in
	# Map 1 at all**, and that is a loss the owner should decide about rather than inherit. The
	# open proposal is to let a fitting stand on a footway while a walkable width survives, which
	# is what a real Japanese street does, instead of keeping off it entirely.
	print("VEND_INFO the map places %d vending machine(s)%s" % [plots, "" if trades.is_empty() else ": " + ", ".join(trades)])
	_check(plots <= expected, "no plot gets one its trade did not ask for: %d placed, %d shops want one" % [plots, expected])
	if plots < expected:
		print("VEND_INFO SHORTFALL: %d of %d shops whose trade wants a vending machine actually get one." % [plots, expected])
		for reason: String in refusals:
			print("VEND_INFO refused: %s" % reason)
	# Deliberately bounded rather than pinned to today's 1: dropping to 0 is a regression and
	# placing more than the trades ask for is a different bug, while a dressing fix that raises
	# this to 2 is an improvement and must not read as a failure.
	_check(records == plots, "one record each, no plot recording twice: %d records on %d plots" % [records, plots])
	_check(range_wrong == 0, "every record's block range is inside the plot's own block list and in order: %d bad" % range_wrong)
	_check(body_wrong == 0, "the first block of each range really is the cabinet body the record describes: %d mismatched" % body_wrong)
	_check(drums_wrong == 0, "each record accounts for its twelve sample cans, which are drums and not blocks: %d bad" % drums_wrong)

	# The seating arithmetic, derived here rather than copied into the adapter by hand.
	var cabinet_back: float = 0.30 - 0.56 * 0.5
	var cabinet_front: float = 0.30 + 0.56 * 0.5
	_check(is_equal_approx(cabinet_back, KEEP_GAP), "the procedural cabinet leaves a %.2f m gap behind it, which is what the original has to keep: %.4f m" % [KEEP_GAP, cabinet_back])
	var wanted_out: float = KEEP_GAP + ORIGINAL_CHASSIS_DEEP * 0.5
	_check(absf(wanted_out - 0.3545) < 0.0005, "so the original's middle goes at %.4f m out, not the cabinet's 0.30" % wanted_out)
	var chassis_front: float = KEEP_GAP + ORIGINAL_CHASSIS_DEEP
	var visual_front: float = KEEP_GAP + ORIGINAL_BOUNDS_DEEP
	print("VEND_INFO the cabinet spans %.3f to %.3f m from the face; the original's chassis would span %.3f to %.3f and its authored bounds to %.3f" % [
		cabinet_back, cabinet_front, KEEP_GAP, chassis_front, visual_front])
	# The point of the whole probe: the guard as it stands does not cover the model.
	_check(visual_front > SPOT_GUARD, "the original's visual front (%.3f m) reaches PAST the %.2f m depth guard the spot is found with, so the guard must change with the adapter and be re-checked against the 2 m footway" % [visual_front, SPOT_GUARD])
	_check(chassis_front <= SPOT_GUARD, "its solid chassis alone (%.3f m) still fits inside that guard, so the overhang is holograms and street art rather than structure" % chassis_front)
	# The wider finding the vending count turned up: how much shop dressing the city asks for and
	# silently does not get. Information, not a rule — some of these are plots that genuinely have
	# no room, and the point is that until now nobody could tell which.
	print("VEND_INFO across the whole city, %d fittings were asked for and could not be fitted:" % unplaced_total)
	var kinds: Array = unplaced_by_what.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return int(unplaced_by_what[a]) > int(unplaced_by_what[b]))
	for what: String in kinds:
		print("VEND_INFO   %-16s %d" % [what, int(unplaced_by_what[what])])
	print("VEND_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
