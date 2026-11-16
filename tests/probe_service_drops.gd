extends SceneTree
## How many electricity service drops the built streets would need, and how long they are:
##   godot --headless --path . --script res://tests/probe_service_drops.gd
##
## The city's built streets carry poles with three wires strung between them, and **not one of
## them connects to a building**. In a Japanese residential street every house takes a drop from
## the nearest pole to a bracket near its eaves, with a meter below it; a pole line that feeds
## nothing is a cause with no effect, which is the kind of thing that reads as scenery rather
## than as a place. This measures the work before any of it is built.
##
## It answers three questions and asserts none of them as policy:
##
##   1. **How many drops** — poles on built streets, and how many have a building within reach.
##   2. **How long each span is** — a real low-voltage drop is a few metres to about 25; anything
##      much longer means the pole is not the one that would feed that house.
##   3. **Where it would land** — the building's own height, since a drop lands near the eaves
##      and a bracket above the roofline would be wrong.
##
## Read-only: it builds the blockout and measures. It adds nothing and changes nothing.
##
## Prints DROP_INFO rows, DROP_PASS / DROP_FAIL, and DROP_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")

## A low-voltage service drop beyond this is not the pole that would feed the house.
const REACH := 25.0
## Below this a box is a wall, a shed or a stall rather than something that takes a supply.
const SUPPLIED_HIGH := 3.0

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("DROP_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	# **With the world on.** The first version ran `with_world = false`, which Codex rightly called
	# a proxy test rather than native attachment proof: without the world there are no houses, so
	# every drop would land on a grey box and the thing most worth checking — that a cable ties to
	# the building actually rendered — could not be checked at all.
	map.with_world = true
	map.with_player = false
	get_root().add_child(map)
	await process_frame

	var boxes: Array = map.data.get("boxes", [])
	# A coarse grid over the buildings, so a few dozen poles do not each sweep 6,411 boxes.
	var cell := 32.0
	var grid: Dictionary = {}
	for index: int in boxes.size():
		var box: Array = boxes[index]
		if float(box[4]) < SUPPLIED_HIGH: continue
		var key := Vector2i(int(floor(float(box[0]) / cell)), int(floor(float(box[2]) / cell)))
		if not grid.has(key): grid[key] = []
		(grid[key] as Array).append(index)

	var streets := 0
	var poles := 0
	var fed := 0
	var orphans := 0
	var spans: Array[float] = []
	var heights: Array[float] = []
	for street: Node3D in map.street_edges:
		var on_this: PackedFloat32Array = street.poles
		if on_this.is_empty(): continue
		streets += 1
		for s: float in on_this:
			poles += 1
			var head: Vector3 = street.at(s, float(street.pole_out))
			var best := INF
			var best_high := 0.0
			var reach := int(ceil(REACH / cell)) + 1
			var home := Vector2i(int(floor(head.x / cell)), int(floor(head.z / cell)))
			for i: int in range(home.x - reach, home.x + reach + 1):
				for j: int in range(home.y - reach, home.y + reach + 1):
					for index: int in (grid.get(Vector2i(i, j), []) as Array):
						var box: Array = boxes[index]
						var flat := Vector2(float(box[0]) - head.x, float(box[2]) - head.z).length()
						# To the box's face rather than its middle: a drop lands on the wall.
						var reduced: float = flat - maxf(float(box[3]), float(box[5])) * 0.5
						if reduced < best:
							best = reduced
							best_high = float(box[4])
			if best > REACH or is_inf(best):
				orphans += 1
				continue
			fed += 1
			spans.append(maxf(best, 0.0))
			heights.append(best_high)

	spans.sort()
	heights.sort()
	print("DROP_INFO %d streets carry poles; %d poles in all" % [streets, poles])
	print("DROP_INFO %d of them have a building of %.1f m or taller within %.0f m; %d have nothing in reach" % [
		fed, SUPPLIED_HIGH, REACH, orphans])
	if not spans.is_empty():
		print("DROP_INFO span from pole to the nearest wall: shortest %.1f m, median %.1f m, longest %.1f m" % [
			spans[0], spans[spans.size() / 2], spans[spans.size() - 1]])
		print("DROP_INFO the building it would land on: lowest %.1f m, median %.1f m, tallest %.1f m" % [
			heights[0], heights[heights.size() / 2], heights[heights.size() - 1]])
		# Cost, so the decision is made with it rather than after it. A drop is one slack cable:
		# the existing wire tube is 5-sided over WIRE_STEPS segments, so a drop is the same again.
		print("DROP_INFO at the existing wire's own 5-sided tube over 12 steps, %d drops is about %d triangles, against the 2.56 M the 520-house ring is tested at" % [
			fed, fed * 12 * 5 * 2])

	# What the street module ACTUALLY built, as against what this probe reckons is possible. The
	# two differ on purpose: the builder skips a block over DROP_MAX_HIGH and anything whose wall
	# would put the bracket under head height, and this estimate does not. A gap here is the
	# rules doing their job; no gap at all would mean the rules are not reached.
	var built := 0
	var with_drops := 0
	var on_house := 0
	var on_box := 0
	var real_spans: Array[float] = []
	for street: Node3D in map.street_edges:
		var made: int = int(street.service_drops)
		built += made
		if made > 0: with_drops += 1
		for record: Dictionary in (street.service_drop_log as Array):
			if str(record.get("source", "")) == "house": on_house += 1
			else: on_box += 1
			real_spans.append(float(record.get("span", 0.0)))
	real_spans.sort()
	if not real_spans.is_empty():
		print("DROP_INFO measured spans from the built landings: shortest %.1f m, median %.1f m, longest %.1f m" % [
			real_spans[0], real_spans[real_spans.size() / 2], real_spans[real_spans.size() - 1]])
	print("DROP_INFO landed on the real house: %d; on a proxy box that is what gets rendered there: %d" % [on_house, on_box])
	var limited := 0
	for street: Node3D in map.street_edges: limited += int(street.eave_limited)
	# Codex's review: do not move the six cables its exact test cleared. This says how many
	# candidate landings the eave rule lowered at all — note it counts candidates considered,
	# which can exceed the drops finally built, since a nearer building may win afterwards.
	print("DROP_INFO the eave-clearance rule lowered %d candidate landings" % limited)
	var slid := 0
	for street: Node3D in map.street_edges: slid += int(street.opening_slides)
	print("DROP_INFO %d landings slid along the wall to miss a window" % slid)
	# **The check that would have caught the stale span.** Each record claims a span; the same
	# record carries the pole and the landing it was measured between. They must agree. They did
	# not for the six cables that slid along a wall, because the span was taken before the slide
	# moved the landing — Codex found that by reading the source, where no aggregate could show
	# it: the medians and extremes are set by other cables entirely and did not move.
	var stale := 0
	var worst_gap := 0.0
	for street: Node3D in map.street_edges:
		for record: Dictionary in (street.service_drop_log as Array):
			var pole: Vector3 = record.get("pole", Vector3.ZERO)
			var landing: Vector3 = record.get("landing", Vector3.ZERO)
			var actual: float = Vector2(landing.x - pole.x, landing.z - pole.z).length()
			var gap: float = absf(actual - float(record.get("span", 0.0)))
			worst_gap = maxf(worst_gap, gap)
			if gap > 0.005: stale += 1
	_check(stale == 0, "every logged span equals the distance between the pole and landing it names: %d stale, worst %.3f m" % [stale, worst_gap])
	print("DROP_INFO the street module built %d drops across %d edges" % [built, with_drops])
	print("DROP_INFO %d poles could reach something; %d got a drop, so %d were refused by the height and bracket rules" % [
		fed, built, fed - built])

	_check(poles > 0, "the built streets actually carry poles to drop from: %d" % poles)
	_check(built > 0, "drops are actually built, not just possible: %d" % built)
	_check(built <= poles, "no pole grew more than one drop: %d drops from %d poles" % [built, poles])
	_check(fed > 0, "poles with a building in reach: %d" % fed)
	# Not a rule about the city, a check that the measurement is sane: a drop longer than the
	# pole spacing would mean the nearest pole is not the feeding one and the whole idea is wrong.
	# Asserted on the spans the builder actually produced, not on this probe's own estimate: the
	# estimate's shortest was a phantom 0.4 m from subtracting half the larger dimension, and the
	# real shortest is 1.6 m. Where both exist the built figure is the one that means anything.
	var longest: float = 0.0 if real_spans.is_empty() else real_spans[real_spans.size() - 1]
	_check(real_spans.is_empty() or longest <= REACH, "no BUILT span exceeds the %.0f m reach: longest %.1f m" % [REACH, longest])
	print("DROP_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
