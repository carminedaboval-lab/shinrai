extends SceneTree
## What giving Map 1's trees collision would cost, three ways:
##   godot --headless --path . --script res://tests/probe_tree_collision_cost.gd
##
## All 9,776 trees are walk-through. `Blockout._build_trees` makes two MultiMeshes, sets each
## instance's transform and colour, and creates no body or shape of any kind, so a player walks
## through every trunk in the city. That is a bug rather than an unfinished finish level, and it
## is the one open city item a person would hit in their first minute on foot.
##
## **The fix is a choice, not a line of code**, which is why this measures before anything is
## installed. Three shapes it could take, all with ONE shared `CylinderShape3D` resource because
## 9,776 copies of an identical shape is waste nobody intended:
##
##   A. a `StaticBody3D` per tree          - simplest, 9,776 bodies in the tree
##   B. one `StaticBody3D`, all the shapes - 1 body, 9,776 owners on it
##   C. a body per 64 m cell               - what streaming would need, and what a far tier
##                                           could switch off wholesale
##
## **What this cannot tell you:** the physics step cost. A headless `SceneTree` script does not
## run frames, so the figures here are construction and memory only. Which shape is cheapest to
## *simulate* needs a real viewport with a player capsule in it, and must be measured where the
## game runs rather than guessed from body counts.
##
## **And a scope warning that matters more than the costs.** A Python pass over the export found
## 1,344 trees within 2 m of a built street, a planned road or a public space, 1,664 within 8 m,
## and 5,793 more than 32 m from any of them. It is tempting to read that as "only 17% need
## collision". **That reading is wrong**: the proxy for "where a player stands" was roads and
## squares, and this map's terrain is walkable everywhere - the forest ridge, the valley, the
## park and the countryside are all on foot. A tree 64 m from a road is not out of reach, it is
## just not beside a kerb. So the 1,344 are the trees a player brushes past *constantly*, not
## the only ones that need a trunk. Scope the fix by where the player can be, which is
## everywhere, or by streaming - never by this number.
##
## Prints TREECOL_INFO lines, TREECOL_PASS / TREECOL_FAIL, and TREECOL_DONE passed=N failed=M.

const TRUNK_RADIUS := 0.26
const TRUNK_HIGH := 4.0
const CELL := 64.0

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("TREECOL_%s %s" % ["PASS" if ok else "FAIL", text])


## One shape for every trunk in the map. A tree's radius varies with its scale, and a single
## shape cannot follow that - which is a real limitation of the cheap options and is stated
## rather than hidden: a shared cylinder fits the median trunk and is wrong at the extremes by
## the spread of the scale factor.
func _shape() -> CylinderShape3D:
	var shape := CylinderShape3D.new()
	shape.radius = TRUNK_RADIUS
	shape.height = TRUNK_HIGH
	return shape


func _body_per_tree(parent: Node3D, trees: Array, shape: Shape3D) -> Dictionary:
	var bodies := 0
	for tree: Array in trees:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = Vector3(0.0, TRUNK_HIGH * 0.5, 0.0)
		body.position = Vector3(float(tree[0]), 0.0, float(tree[1]))
		body.add_child(collider)
		parent.add_child(body)
		bodies += 1
	return {"bodies": bodies, "shapes": bodies}


func _one_body(parent: Node3D, trees: Array, shape: Shape3D) -> Dictionary:
	var body := StaticBody3D.new()
	parent.add_child(body)
	for tree: Array in trees:
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = Vector3(float(tree[0]), TRUNK_HIGH * 0.5, float(tree[1]))
		body.add_child(collider)
	return {"bodies": 1, "shapes": trees.size()}


func _per_cell(parent: Node3D, trees: Array, shape: Shape3D) -> Dictionary:
	var cells := {}
	for tree: Array in trees:
		var key := Vector2i(int(floor(float(tree[0]) / CELL)), int(floor(float(tree[1]) / CELL)))
		if not cells.has(key):
			var body := StaticBody3D.new()
			body.name = "TreeCell%d_%d" % [key.x, key.y]
			parent.add_child(body)
			cells[key] = body
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = Vector3(float(tree[0]), TRUNK_HIGH * 0.5, float(tree[1]))
		(cells[key] as StaticBody3D).add_child(collider)
	return {"bodies": cells.size(), "shapes": trees.size()}


func _measure(label: String, trees: Array, how: Callable) -> Dictionary:
	var parent := Node3D.new()
	get_root().add_child(parent)
	var before := OS.get_static_memory_usage()
	var started := Time.get_ticks_usec()
	var shape := _shape()
	var counts: Dictionary = how.call(parent, trees, shape)
	var usec := Time.get_ticks_usec() - started
	var after := OS.get_static_memory_usage()
	var row := {
		"label": label,
		"usec": usec,
		"bodies": int(counts.bodies),
		"shapes": int(counts.shapes),
		"bytes": after - before,
	}
	print("TREECOL_INFO %-26s %7.1f ms  %6d bodies  %6d shapes  %7.2f MiB" % [
		label, usec / 1000.0, int(counts.bodies), int(counts.shapes), float(after - before) / 1048576.0])
	parent.free()
	return row


func _run() -> void:
	var file := FileAccess.open("res://data/map1/generated/map1_blockout.json", FileAccess.READ)
	if file == null:
		print("TREECOL_FAIL the generated map file is not there")
		print("TREECOL_DONE passed=0 failed=1")
		quit(1)
		return
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	var trees: Array = data.get("trees", [])
	print("TREECOL_INFO %d trees in the export, none of which has a collider today" % trees.size())

	var rows: Array = []
	rows.append(_measure("A: a body per tree", trees, _body_per_tree))
	rows.append(_measure("B: one body, all shapes", trees, _one_body))
	rows.append(_measure("C: a body per 64 m cell", trees, _per_cell))

	var cheapest: Dictionary = rows[0]
	for row: Dictionary in rows:
		if int(row.usec) < int(cheapest.usec): cheapest = row
	print("TREECOL_INFO cheapest to build: %s at %.1f ms" % [cheapest.label, float(int(cheapest.usec)) / 1000.0])
	var cells: Dictionary = rows[2]
	print("TREECOL_INFO the cell option makes %d bodies, so streaming or a far tier can switch whole cells" % int(cells.bodies))
	print("TREECOL_INFO these are CONSTRUCTION and memory only - the physics step cost is not measurable headless and must be taken where the game runs")

	# Guards on the measurement.
	_check(trees.size() > 9000, "the export really carries the map's trees: %d" % trees.size())
	for row: Dictionary in rows:
		_check(int(row.shapes) == trees.size(), "%s covers every tree: %d shapes" % [row.label, int(row.shapes)])
	_check(int(cells.bodies) > 1 and int(cells.bodies) < trees.size(), "the cell option is between the two extremes: %d bodies for %d trees" % [int(cells.bodies), trees.size()])
	print("TREECOL_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
