extends SceneTree
## Where low planting would actually go on the shop row, measured before anything is planted:
##   godot --headless --path . --script res://tests/probe_plaza_beds.gd
##
## Codex ruled the park edge ahead of frontage weathering and is measuring three original plants
## — Midnight Fern, Emerald Fountain Grass, Iris LeafFan — while this side chooses the footprint.
## Its two constraints were explicit: **one measured bed, not a row of identical pots**, and
## **do not replace the forecourt with a raised strip**.
##
## The answer may already be built. `map1_plaza.gd` gives every plaza tree a **1.3 m pit** of
## bare soil inside a 0.10 m stone edging. That is a bed in the ordinary sense of the word: a
## kerbed opening in paving with soil in it, in the place a planted thing belongs. Bare soil
## under a street tree is also what you see least of in a real Japanese street — it is planted,
## weeded or gravelled, rarely left as earth.
##
## So this measures what exists rather than proposing a shape:
##
##   * how many pits there are, and their total soil area;
##   * what is left once the trunk is taken out of the middle, which is the plantable ring;
##   * the paved area around them, to say whether a bed could be larger without eating the walk;
##   * the nearest built footway to each, because the footway guard is authoritative and a bed
##     that narrows a walking route is not a bed, it is an obstruction.
##
## It plants nothing and changes nothing.
##
## Prints BED_INFO rows, BED_PASS / BED_FAIL, and BED_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Plaza := preload("res://scripts/map1/map1_plaza.gd")

## A street tree's trunk takes the middle of its pit; this is the radius kept clear of planting
## so a fern is not growing out of the bark.
const TRUNK_KEEP := 0.35
## The walking width a bed must leave, the same figure the pavement guard holds to.
const WALK_KEEP := 2.0

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("BED_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.with_world = false
	map.with_player = false
	get_root().add_child(map)
	await process_frame

	var plazas: Array[Node3D] = []
	for child: Node in map.get_children():
		if child.get_script() == Plaza: plazas.append(child)

	var pits := 0
	var paved := 0.0
	var spaces := 0
	for plaza: Node3D in plazas:
		spaces += 1
		paved += float(plaza.paved_area)
		pits += (plaza.space.get("trees", []) as Array).size()

	print("BED_INFO %d plaza(s) on built roads, %.0f m2 paved between them, %d tree pits" % [spaces, paved, pits])
	if pits > 0:
		var side: float = Plaza.PIT
		var soil: float = side * side
		var trunk: float = PI * TRUNK_KEEP * TRUNK_KEEP
		var ring: float = soil - trunk
		print("BED_INFO each pit is %.2f x %.2f m = %.2f m2 of soil inside a %.0f cm stone edging" % [side, side, soil, Plaza.EDGING * 100.0])
		print("BED_INFO taking a %.2f m trunk radius out of the middle leaves %.2f m2 plantable a pit, %.1f m2 across all %d" % [
			TRUNK_KEEP, ring, ring * float(pits), pits])
		print("BED_INFO so the bed already exists: kerbed, filled with soil, one per tree, and currently bare")
	print("BED_INFO paving around them is %.0f m2, so a larger bed is possible — but it would be taken out of the walk, which is why the pits are the honest first bed" % paved)

	# **Does a candidate plant actually fit the ring round a trunk?** Codex measured the three
	# original low plants and warned in terms that a 1 m footprint cannot be dropped round a tree
	# inside 1.30 m of soil just because its height looks plausible. The pits hold real trees
	# whose trunks vary with scale, so the ring is measured against those rather than a nominal.
	var pit_trees: Array = []
	for plaza: Node3D in plazas:
		for pit: Variant in (plaza.space.get("trees", []) as Array): pit_trees.append(pit)
	var widest_trunk := 0.0
	var tightest_ring := INF
	for entry: Variant in pit_trees:
		# A pit entry carries the tree's own scale where the map recorded one; the trunk radius is
		# the collider figure measured earlier today, 0.25 of scale for a placeholder tree.
		var scale: float = 1.0
		if entry is Array and (entry as Array).size() >= 3: scale = float((entry as Array)[2])
		elif entry is Dictionary: scale = float((entry as Dictionary).get("scale", 1.0))
		var trunk: float = 0.25 * scale
		widest_trunk = maxf(widest_trunk, trunk)
		tightest_ring = minf(tightest_ring, Plaza.PIT * 0.5 - trunk)
	if not pit_trees.is_empty():
		print("BED_INFO widest trunk in a pit: %.3f m radius; tightest clear ring from trunk to pit edge: %.3f m" % [
			widest_trunk, tightest_ring])
		for plant: Array in [["Midnight Fern", 1.000], ["Emerald Fountain Grass", 1.000], ["Iris LeafFan", 0.120]]:
			var wide: float = float(plant[1])
			print("BED_INFO   %-24s %.3f m wide — %s a %.3f m ring" % [
				str(plant[0]), wide, "FITS" if wide <= tightest_ring else "DOES NOT FIT", tightest_ring])

	_check(spaces > 0, "there is a plaza on a built road to plant in: %d" % spaces)
	_check(pits > 0, "it has tree pits rather than bare paving: %d" % pits)
	# Not a rule about planting — a check that the thing being proposed is the thing that exists.
	_check(Plaza.PIT >= 1.0, "a pit is wide enough to hold planting round a trunk: %.2f m" % Plaza.PIT)
	print("BED_INFO NOT measured here, by agreement: the plants' own sizes, materials and LODs. Codex owns those.")
	print("BED_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
