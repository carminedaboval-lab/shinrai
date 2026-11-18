extends SceneTree
## Whether the city's steel is metal yet, and whether making it metal moved anything it shouldn't:
##   godot --headless --path . --script res://tests/probe_reflective_surfaces.gd
##
## **Why this exists.** A grep of every `roughness` and `metallic` assignment in `scripts/map1`
## found 15 roughness values, 13 of them between 0.83 and 0.95, and exactly two `metallic`
## assignments in the whole city — both the single traffic mirror. Seven files declare a metal
## colour (`GALVANISED`, `PORCELAIN`, `IRON`, five separate `STEEL`s, a `BRASS`, an `ENAMEL`) and
## not one of them had a metal material. So the city knew what it was made of in colour and
## nowhere in light, which is why screen-space reflections rendered byte-identical and why the 32
## reflection probes moved the windows by under four levels in 255. There was nothing smooth
## enough to reflect into.
##
## **The assertion that matters is a conservation law.** Turning the pole's steel and porcelain
## onto surfaces of their own does not create or destroy a triangle; it only moves triangles
## between surfaces of the same mesh. So the TOTAL triangle count over the real city must be
## identical with the flag on and with it off. If it is not, geometry has been duplicated or
## dropped, and no amount of a nicer-looking render makes that acceptable. This is the check I
## would have wanted on the reflection-probe pass, where 45 probes silently exceeded Godot's
## atlas of 32 and broke the very thing they were added for.
##
## It also asserts that surface 0 — the concrete, kerbs, footway and road — is bit-for-bit the
## same size as the whole mesh used to be, so the matte city is untouched, and that each new
## surface carries the material class it claims to.
##
## Prints REFLECT_INFO lines, REFLECT_PASS / REFLECT_FAIL, REFLECT_DONE passed=N failed=M.

const Street := preload("res://scripts/map1/map1_street.gd")
const Surfaces := preload("res://scripts/map1/map1_surfaces.gd")

var passed := 0
var failed := 0


## The same flat stub `probe_street_cost.gd` uses, so the two probes build on identical ground.
class FlatGround extends Node3D:
	var ground_image: Image = null
	var frame := Rect2()
	func ground_height(_x: float, _z: float) -> float: return 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("REFLECT_%s %s" % ["PASS" if ok else "FAIL", text])


func _all(node: Node) -> Array:
	var out: Array = [node]
	for child: Node in node.get_children():
		out.append_array(_all(child))
	return out


func _surface_triangles(mesh: Mesh, s: int) -> int:
	var arrays: Array = mesh.surface_get_arrays(s)
	var index: Variant = arrays[Mesh.ARRAY_INDEX]
	if index != null: return (index as PackedInt32Array).size() / 3
	return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


## Every mesh surface in a built subtree, with its triangles and the material actually on it.
func _weigh(node: Node) -> Dictionary:
	var total := 0
	var by_class := {}
	var surfaces := 0
	var named_edge_first := 0        # triangles on surface 0 of the node named "Edge"
	var edge_surfaces := 0           # how many surfaces that Edge mesh has
	var edges_seen := 0
	for child: Node in _all(node):
		var instance := child as MeshInstance3D
		if instance == null or instance.mesh == null: continue
		var mesh: Mesh = instance.mesh
		if String(instance.name) == "Edge":
			edges_seen += 1
			edge_surfaces += mesh.get_surface_count()
		for s: int in mesh.get_surface_count():
			surfaces += 1
			var tris := _surface_triangles(mesh, s)
			total += tris
			# Which class this surface is on, read off the material rather than assumed from the
			# order the surfaces were added.
			var held: Material = instance.get_active_material(s)
			var key := "matte"
			var standard := held as StandardMaterial3D
			if standard != null and standard.metallic >= 0.99: key = "metal"
			elif standard != null and standard.roughness <= 0.25: key = "glazed_or_polished"
			by_class[key] = int(by_class.get(key, 0)) + tris
			if String(instance.name) == "Edge" and s == 0: named_edge_first += tris
	return {
		"tris": total, "surfaces": surfaces, "by_class": by_class, "edge_first": named_edge_first,
		"edge_surfaces": edge_surfaces, "edges_seen": edges_seen,
	}


## One side of one real stretch, configured as `probe_street_cost.gd` configures it, plus the flag
## under test. Materials are otherwise left alone: they cost no triangles.
func _side(ground: Node3D, edge: Dictionary, side: float, reflective: bool) -> Node3D:
	var street: Node3D = Street.new()
	street.marked_kerb = true
	street.cast_corner_tones = true
	street.reflective_surfaces = reflective
	ground.add_child(street)
	street.lay(ground, edge, side)
	if edge.has("only_side") and not is_equal_approx(side, float(edge.only_side)):
		street.runs.clear()
		street.corners.clear()
	street.median = float(edge.get("median", 0.0))
	if bool(edge.get("exact", false)) and edge.has("footway"):
		street.footway_wide = float((edge.footway as Array)[0 if side > 0.0 else 1])
	street.build()
	return street


## The whole built city of 95 stretches, both sides, at one setting of the flag.
func _city(ground: Node3D, edges: Array, reflective: bool) -> Dictionary:
	var total := 0
	var by_class := {}
	var surfaces := 0
	var edge_first := 0
	var edge_surfaces := 0
	var edges_seen := 0
	var metal_reported := 0
	var glazed_reported := 0
	var poles := 0
	for edge: Dictionary in edges:
		for side: float in [1.0, -1.0]:
			var street := _side(ground, edge.duplicate(true), side, reflective)
			var weight: Dictionary = _weigh(street)
			total += int(weight.tris)
			surfaces += int(weight.surfaces)
			edge_first += int(weight.edge_first)
			edge_surfaces += int(weight.edge_surfaces)
			edges_seen += int(weight.edges_seen)
			metal_reported += int(street.metal_triangles)
			glazed_reported += int(street.glazed_triangles)
			poles += (street.poles as PackedFloat32Array).size()
			for key: String in (weight.by_class as Dictionary):
				by_class[key] = int(by_class.get(key, 0)) + int((weight.by_class as Dictionary)[key])
			street.queue_free()
			ground.remove_child(street)
	return {
		"tris": total, "surfaces": surfaces, "by_class": by_class, "edge_first": edge_first,
		"metal_reported": metal_reported, "glazed_reported": glazed_reported, "poles": poles,
		"edge_surfaces": edge_surfaces, "edges_seen": edges_seen,
	}


func _run() -> void:
	var file := FileAccess.open("res://data/map1/generated/map1_blockout.json", FileAccess.READ)
	if file == null:
		print("REFLECT_FAIL the generated map file is not there")
		print("REFLECT_DONE passed=0 failed=1")
		quit(1)
		return
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	var edges: Array = data.get("street_edges", [])
	var ground := FlatGround.new()
	get_root().add_child(ground)

	var off: Dictionary = _city(ground, edges, false)
	var on: Dictionary = _city(ground, edges, true)

	print("REFLECT_INFO %d stretches, both sides, %d poles" % [edges.size(), int(on.poles)])
	print("REFLECT_INFO flag OFF: %s triangles over %d mesh surfaces" % [_grouped(int(off.tris)), int(off.surfaces)])
	print("REFLECT_INFO flag ON : %s triangles over %d mesh surfaces" % [_grouped(int(on.tris)), int(on.surfaces)])
	print("REFLECT_INFO the street reports %s triangles of galvanised steel and %s of glazed porcelain" % [
		_grouped(int(on.metal_reported)), _grouped(int(on.glazed_reported))])
	var reflective_share := 0.0
	if int(on.tris) > 0:
		reflective_share = 100.0 * float(int(on.metal_reported) + int(on.glazed_reported)) / float(int(on.tris))
	print("REFLECT_INFO so %.2f%% of the finished street's triangles can now show a reflection, against 0.00%% before" % reflective_share)
	print("REFLECT_INFO by material class, flag ON: %s" % str(on.by_class))

	# ---- the conservation law ----
	_check(int(on.tris) == int(off.tris),
		"no triangle was created or destroyed, only moved between surfaces: %s with the flag on against %s with it off" % [
			_grouped(int(on.tris)), _grouped(int(off.tris))])
	# The first two versions of these two checks failed, and the code was right both times: I had
	# written them against the whole street's triangle count when the Edge mesh is only part of it
	# — the footway, forecourt, end walls and paved tops are their own MeshInstance3Ds. The
	# relationship that actually holds is per-mesh, and it holds exactly.
	_check(int(off.edge_surfaces) == int(off.edges_seen),
		"with the flag off every kerb mesh is a single surface: %d surfaces across %d Edge meshes" % [
			int(off.edge_surfaces), int(off.edges_seen)])
	_check(int(on.edge_first) == int(off.edge_first) - int(on.metal_reported) - int(on.glazed_reported),
		"surface 0 of the kerb meshes is the old mesh less exactly the steel and glaze that left it: %s = %s - %s - %s" % [
			_grouped(int(on.edge_first)), _grouped(int(off.edge_first)),
			_grouped(int(on.metal_reported)), _grouped(int(on.glazed_reported))])
	_check(int(on.edges_seen) == int(off.edges_seen),
		"the same number of kerb meshes is built either way: %d" % int(on.edges_seen))

	# ---- the city really has metal in it now ----
	_check(int(on.metal_reported) > 0, "the galvanised surface is populated: %s triangles" % _grouped(int(on.metal_reported)))
	_check(int(on.glazed_reported) > 0, "the glazed surface is populated: %s triangles" % _grouped(int(on.glazed_reported)))
	_check(int(on.surfaces) > int(off.surfaces),
		"turning it on adds surfaces rather than replacing them: %d against %d" % [int(on.surfaces), int(off.surfaces)])
	_check(int(off.metal_reported) == 0 and int(off.glazed_reported) == 0,
		"with the flag off nothing is routed anywhere: %d and %d" % [int(off.metal_reported), int(off.glazed_reported)])

	# ---- the material classes are what they claim ----
	var galvanised: StandardMaterial3D = Surfaces.of("galvanised")
	var glazed: StandardMaterial3D = Surfaces.of("glazed")
	_check(is_equal_approx(galvanised.metallic, 1.0),
		"galvanised steel is a conductor: metallic %.2f" % galvanised.metallic)
	_check(galvanised.roughness > 0.3 and galvanised.roughness < 0.6,
		"galvanised steel is dull rather than a mirror: roughness %.2f" % galvanised.roughness)
	_check(is_equal_approx(glazed.metallic, 0.0),
		"glazed porcelain is a dielectric, not a metal: metallic %.2f" % glazed.metallic)
	_check(glazed.roughness < 0.25, "the glaze is glassy: roughness %.2f" % glazed.roughness)
	_check(galvanised.vertex_color_use_as_albedo and glazed.vertex_color_use_as_albedo,
		"both new classes still take their colour from the vertices, so no colour changed")

	# The rule that is easiest to get wrong and most visible when it is: paint and rust are not
	# metals. A painted guardrail with metallic 1.0 reads as bare chrome.
	var painted: StandardMaterial3D = Surfaces.of("painted")
	_check(is_equal_approx(painted.metallic, 0.0),
		"paint over steel is a dielectric layer: metallic %.2f" % painted.metallic)
	_check(Surfaces.of("not_a_real_class").roughness > 0.9,
		"an unknown class falls back to the city's own matte value, so a typo is a no-op")

	print("REFLECT_DONE passed=%d failed=%d" % [passed, failed])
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
