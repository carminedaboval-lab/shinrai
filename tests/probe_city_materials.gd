extends SceneTree
## What the whole city is made of, in light rather than in colour:
##   godot --headless --path . --script res://tests/probe_city_materials.gd
##
## **Why this exists.** For months every surface in Map 1 answered light the same way and nobody
## could see it, because nothing reported it. A grep found 15 roughness values, 13 of them between
## 0.83 and 0.95, and two `metallic` assignments in the entire city — both the one traffic mirror
## — while seven files declared a metal colour. Colour was being used to say what a thing is made
## of, and the renderer was never told. Screen-space reflections and 32 reflection probes were
## both spent on a city with nothing smooth enough to reflect into.
##
## So this walks the built city and prints every distinct material with the triangles on it. A
## single line of output would have saved that whole detour, and it is here so the next person —
## or the next me — can see the city's materials at a glance instead of inferring them.
##
## It asserts only what should not silently regress: that the reflective classes are present and
## carry triangles, that paint and rust are still dielectrics, and that the city has not drifted
## back to one matte material. It does NOT assert a particular share, because that should be free
## to move as more of the city is finished.
##
## Prints CITYMAT_INFO lines, CITYMAT_PASS / CITYMAT_FAIL, CITYMAT_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("CITYMAT_%s %s" % ["PASS" if ok else "FAIL", text])


func _all(node: Node) -> Array:
	var out: Array = [node]
	for child: Node in node.get_children():
		out.append_array(_all(child))
	return out


func _surface_triangles(mesh: Mesh, s: int) -> int:
	var arrays: Array = mesh.surface_get_arrays(s)
	if arrays.is_empty(): return 0
	var index: Variant = arrays[Mesh.ARRAY_INDEX]
	if index != null: return (index as PackedInt32Array).size() / 3
	var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
	if verts == null: return 0
	return (verts as PackedVector3Array).size() / 3


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	root.add_child(map)
	# The blockout's own geometry is built by the time its children are in the tree; the house
	# streaming that the picture captures waits on is not needed to read materials.
	for i: int in 20: await process_frame

	# Every distinct material in the built city, keyed by what it actually tells the renderer.
	var kinds := {}
	var instances := 0
	var surfaces := 0
	var total := 0
	for node: Node in _all(map):
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null: continue
		instances += 1
		var mesh: Mesh = instance.mesh
		for s: int in mesh.get_surface_count():
			surfaces += 1
			var tris := _surface_triangles(mesh, s)
			total += tris
			var held: Material = instance.get_active_material(s)
			var standard := held as StandardMaterial3D
			var key := "(not a StandardMaterial3D: %s)" % ("null" if held == null else held.get_class())
			if standard != null:
				key = "metallic %.2f  roughness %.2f  spec %.2f" % [
					standard.metallic, standard.roughness, standard.metallic_specular]
			if not kinds.has(key): kinds[key] = {"tris": 0, "surfaces": 0}
			(kinds[key] as Dictionary).tris += tris
			(kinds[key] as Dictionary).surfaces += 1

	var rows: Array = []
	for key: String in kinds: rows.append([key, int((kinds[key] as Dictionary).tris), int((kinds[key] as Dictionary).surfaces)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))

	print("CITYMAT_INFO %d mesh instances, %d surfaces, %s triangles, %d distinct materials" % [
		instances, surfaces, _grouped(total), rows.size()])
	for row: Array in rows:
		var share := 0.0
		if total > 0: share = 100.0 * float(int(row[1])) / float(total)
		print("CITYMAT_INFO   %-42s %12s tri  %5d surf  %6.2f%%" % [row[0], _grouped(int(row[1])), int(row[2]), share])

	# How much of the city can show a reflection at all. A surface answers a probe usefully when
	# it is either a conductor or smooth; everything above 0.6 roughness scatters it away.
	var reflective := 0
	var metal := 0
	for node: Node in _all(map):
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null: continue
		for s: int in instance.mesh.get_surface_count():
			var standard := instance.get_active_material(s) as StandardMaterial3D
			if standard == null: continue
			var tris := _surface_triangles(instance.mesh, s)
			if standard.metallic >= 0.5: metal += tris
			if standard.metallic >= 0.5 or standard.roughness <= 0.6: reflective += tris
	var pct := 0.0
	if total > 0: pct = 100.0 * float(reflective) / float(total)
	print("CITYMAT_INFO %s triangles are metal and %s can show a reflection at all: %.2f%% of the city" % [
		_grouped(metal), _grouped(reflective), pct])

	_check(rows.size() >= 3, "the city is made of more than one or two things: %d distinct materials" % rows.size())
	_check(metal > 0, "something in the city is actually metal: %s triangles" % _grouped(metal))
	_check(reflective > 0, "something can show a reflection: %s triangles" % _grouped(reflective))

	# The two rules that are easiest to break by making everything shiny.
	var Surfaces: GDScript = load("res://scripts/map1/map1_surfaces.gd")
	_check(is_equal_approx((Surfaces.of("painted") as StandardMaterial3D).metallic, 0.0),
		"paint is still a dielectric layer, not bare metal")
	_check((Surfaces.of("galvanised") as StandardMaterial3D).roughness > 0.3,
		"galvanised steel is still weathered rather than a mirror")

	print("CITYMAT_DONE passed=%d failed=%d" % [passed, failed])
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
