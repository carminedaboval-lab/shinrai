extends SceneTree
## What the iris prototype actually builds, as opposed to what it says it builds:
##   godot --headless --path . --script res://tests/probe_plaza_iris.gd
##
## **This enables nothing.** `Blockout.plaza_planting` stays false and this never touches the map;
## it calls the module directly on a flat stub, reads what came out, and frees it. The owner has
## not answered the question about putting these plants in Map 1 and this does not pre-empt it.
##
## **Why it exists.** The module was written, parsed clean, passed the gates with its flag off —
## and had never once been run. Its report carries a `triangles` figure that is ARITHMETIC,
## `fans * 616 + shoots * 6353`, not a measurement, and Codex asked for actual counts rather than
## predicted ones. Reporting a computed number as though it were observed is the exact mistake
## that produced the SSR claim, the probe-count claim and the window-brightness claim this week.
## So this counts the triangles in the meshes that were really instantiated and compares.
##
## Prints IRIS_INFO lines, IRIS_PASS / IRIS_FAIL, IRIS_DONE passed=N failed=M.

const Planting := preload("res://scripts/map1/map1_plaza_planting.gd")

var passed := 0
var failed := 0


## The flat stub the other Map 1 probes use. `on_ground` is all the module asks of a map.
class FlatGround extends Node3D:
	var ground_image: Image = null
	var frame := Rect2()
	func ground_height(_x: float, _z: float) -> float: return 0.0
	func on_ground(x: float, z: float, lift: float = 0.0) -> Vector3:
		return Vector3(x, lift, z)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("IRIS_%s %s" % ["PASS" if ok else "FAIL", text])


func _all(node: Node) -> Array:
	var out: Array = [node]
	for child: Node in node.get_children():
		out.append_array(_all(child))
	return out


func _mesh_triangles(mesh: Mesh) -> int:
	var tris := 0
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		if arrays.is_empty(): continue
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		if index != null:
			tris += (index as PackedInt32Array).size() / 3
			continue
		var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
		if verts != null: tris += (verts as PackedVector3Array).size() / 3
	return tris


func _run() -> void:
	var ground := FlatGround.new()
	get_root().add_child(ground)
	var parent := Node3D.new()
	parent.name = "PitHost"
	ground.add_child(parent)

	var report: Dictionary = Planting.install(ground, parent)
	print("IRIS_INFO report: %s" % str(report))

	if not bool(report.ok):
		print("IRIS_INFO it refused with '%s', so there is nothing to measure" % str(report.refused))
		_check(false, "the module planted something: refused '%s'" % str(report.refused))
		print("IRIS_DONE passed=%d failed=%d" % [passed, failed])
		quit(1)
		return

	# ---- what is really in the tree ----
	var clumps := 0
	var fans := 0
	var shoots := 0
	var measured := 0
	var colliders := 0
	var overridden := 0
	var leaf_tris := 0
	var stem_tris := 0
	for node: Node in _all(parent):
		var name := String(node.name)
		if name.begins_with("Clump"): clumps += 1
		if node is CollisionShape3D or node is StaticBody3D or node is Area3D: colliders += 1
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null: continue
		var tris := _mesh_triangles(instance.mesh)
		measured += tris
		if name.begins_with("LeafFan"):
			fans += 1
			leaf_tris = tris
		elif name.begins_with("FlowerStem"):
			shoots += 1
			stem_tris = tris
		# A material override here would throw away the scanned textures the asset was chosen for.
		if instance.material_override != null: overridden += 1

	print("IRIS_INFO built %d clumps, %d leaf fans, %d flowering shoots" % [clumps, fans, shoots])
	print("IRIS_INFO one LeafFan is %d triangles and one FlowerStem is %d, measured from the instantiated meshes" % [leaf_tris, stem_tris])
	print("IRIS_INFO MEASURED total %s triangles; the module's report says %s" % [
		_grouped(measured), _grouped(int(report.triangles))])
	if not (report.skipped as Array).is_empty():
		print("IRIS_INFO positions skipped: %s" % str(report.skipped))

	# ---- the counts it claims are the counts it built ----
	_check(clumps == int(report.clumps), "clumps built match clumps reported: %d and %d" % [clumps, int(report.clumps)])
	_check(fans == int(report.fans), "leaf fans built match fans reported: %d and %d" % [fans, int(report.fans)])
	_check(shoots == int(report.shoots), "shoots built match shoots reported: %d and %d" % [shoots, int(report.shoots)])
	_check(clumps == 3 and fans == 18 and shoots == 1,
		"the agreed composition is three six-fan clumps and one shoot: %d / %d / %d" % [clumps, fans, shoots])

	# ---- the triangle figure, which was arithmetic and is now measured ----
	_check(measured == int(report.triangles),
		"the reported triangle count is the real one: measured %s against reported %s" % [
			_grouped(measured), _grouped(int(report.triangles))])
	_check(leaf_tris == 616, "a LeafFan is the 616 triangles the source said: %d" % leaf_tris)
	_check(stem_tris == 6353, "a FlowerStem is the 6,353 triangles the source said: %d" % stem_tris)

	# ---- the things it promised not to do ----
	_check(colliders == 0, "a planted pit stops nobody: %d collision nodes" % colliders)
	_check(overridden == 0, "the GLB's own materials are untouched: %d overrides" % overridden)

	# ---- it is idempotent and it goes away again ----
	var twice: Dictionary = Planting.install(ground, parent)
	_check(not bool(twice.ok) and str(twice.refused) == "already_installed",
		"installing twice refuses rather than doubling the planting: '%s'" % str(twice.refused))
	_check(Planting.uninstall(parent), "it can be taken out again")
	for i: int in 2: await process_frame
	_check(not Planting.uninstall(parent), "taking it out when it is not there reports false rather than erroring")

	print("IRIS_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _grouped(n: int) -> String:
	var text := str(n)
	var out := ""
	var count := 0
	for i: int in range(text.length() - 1, -1, -1):
		out = text[i] + out
		count += 1
		if count % 3 == 0 and i > 0: out = "," + out
	return out
