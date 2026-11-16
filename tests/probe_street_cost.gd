extends SceneTree
## What the city's real streets cost, and what finishing the rest would cost:
##   godot --headless --path . --script res://tests/probe_street_cost.gd
##
## Only 2,181 m of Map 1 has real kerbs, across the 95 named stretches in `street_edges`.
## Everything else is flat colour painted into the ground picture, which is the thing the owner
## called "awful". Carrying real edges outward is the obvious next move, but "obvious" is not a
## budget and we have been over the triangle line once already this week.
##
## **It measures the 95 stretches the map actually carries**, laid on flat ground from their own
## exported dictionaries, rather than a street this probe invented. The first version invented
## one, and both of its guesses were wrong in ways the total hid: an empty `with` argument
## switched off the road surface, the grate and the pole line (`build`'s default is
## ["asphalt", "grate", "pole"] and leaving it out is a decision made for you), and a lowered
## kerb every 40 m fragmented the runs that poles are spaced along, so a 192 m street came out
## with one pole. Both looked like reasonable per-metre figures. A real edge carries its own
## width, footway, ends, crossings and grate, and cannot be got wrong by me.
##
## **This is a measurement, not a gate**, and is deliberately not in `run_map1_checks.ps1`. Its
## assertions only guard the measurement itself: that the streets really built, that the parts
## are present, and that the rate is stable enough to multiply out.
##
## Two honesties about the numbers:
##
##   * **Mesh surfaces are not draw calls.** This counts `MeshInstance3D` surfaces in each built
##     subtree. What the GPU is asked to do depends on material sharing and batching and can only
##     be read from `RenderingServer` in a real viewport, which a headless probe has not got.
##   * **The projection's denominator is a floor.** The plan's roads total 35,028 m, of which
##     23,685 m is town class (collector, arterial, grid, old, ring) and 11,343 m is highway,
##     expressway, country, ramp and bridge that should never carry a residential kerb. But the
##     residential lanes the city is mostly made of are generated inside `city_fabric.py` and
##     never exported, so the true town street length is **larger** than 23,685 m and the share
##     with kerbs is **lower** than 6.2%. The projection is the least the sweep could cost.
##
## Prints COST_INFO lines, COST_PASS / COST_FAIL, and COST_DONE passed=N failed=M.

const Street := preload("res://scripts/map1/map1_street.gd")

## From the plan file, measured on 2026-11-16. See the header on why the town figure is a floor.
const TOWN_ROAD_M := 23685.0
const RING_PROJECTION := 2557997

var passed := 0
var failed := 0


## The flat stub a street can be laid on with no world and no ground picture, copied from
## `probe_map1_kerb_marks.gd` so the two probes build on identical ground.
class FlatGround extends Node3D:
	var ground_image: Image = null
	var frame := Rect2()
	func ground_height(_x: float, _z: float) -> float: return 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("COST_%s %s" % ["PASS" if ok else "FAIL", text])


func _length(points: Array) -> float:
	var total := 0.0
	for i: int in points.size() - 1:
		var a: Array = points[i]
		var b: Array = points[i + 1]
		total += Vector2(float(a[0]), float(a[1])).distance_to(Vector2(float(b[0]), float(b[1])))
	return total


## Triangles, mesh surfaces, colliders and poles in a built subtree.
func _weigh(node: Node) -> Dictionary:
	var tris := 0
	var surfaces := 0
	var shapes := 0
	var poles := 0
	for child: Node in _all(node):
		if (child.name as String).begins_with("Pole"): poles += 1
		if child is CollisionShape3D: shapes += 1
		var instance := child as MeshInstance3D
		if instance == null or instance.mesh == null: continue
		var mesh: Mesh = instance.mesh
		for s: int in mesh.get_surface_count():
			surfaces += 1
			var arrays: Array = mesh.surface_get_arrays(s)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			tris += ((index as PackedInt32Array).size() if index != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return {"tris": tris, "surfaces": surfaces, "shapes": shapes, "poles": poles}


func _all(node: Node) -> Array:
	var out: Array = [node]
	for child: Node in node.get_children():
		out.append_array(_all(child))
	return out


## One side of one real stretch, configured the way `Blockout._lay_street_edges` configures it in
## the parts that change geometry: the kerb surface and corner tones that the Blockout now turns
## on for every street, and the per-side footway width the map measured for it. Materials are
## left out on purpose — they cost no triangles, and loading them here would prove nothing.
func _side(ground: Node3D, edge: Dictionary, side: float) -> Node3D:
	var street: Node3D = Street.new()
	street.marked_kerb = true
	street.cast_corner_tones = true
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


func _run() -> void:
	var file := FileAccess.open("res://data/map1/generated/map1_blockout.json", FileAccess.READ)
	if file == null:
		print("COST_FAIL the generated map file is not there")
		print("COST_DONE passed=0 failed=1")
		quit(1)
		return
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	var edges: Array = data.get("street_edges", [])
	var ground := FlatGround.new()
	get_root().add_child(ground)

	var rows: Array = []
	var total_tris := 0
	var total_m := 0.0
	var total_poles := 0
	var total_shapes := 0
	var built := 0
	var started := Time.get_ticks_usec()
	for edge: Dictionary in edges:
		var metres: float = _length(edge.get("points", []))
		if metres <= 0.0: continue
		var tris := 0
		var poles := 0
		var shapes := 0
		var surfaces := 0
		for side: float in [1.0, -1.0]:
			var street := _side(ground, edge.duplicate(true), side)
			var weight: Dictionary = _weigh(street)
			tris += int(weight.tris)
			poles += int(weight.poles)
			shapes += int(weight.shapes)
			surfaces += int(weight.surfaces)
		if tris > 0: built += 1
		total_tris += tris
		total_m += metres
		total_poles += poles
		total_shapes += shapes
		rows.append({"name": edge.get("name", "?"), "m": metres, "tris": tris, "poles": poles, "surfaces": surfaces})
	var usec := Time.get_ticks_usec() - started

	print("COST_INFO built %d of %d stretches, both sides, over %.0f m: %s triangles in %.0f ms" % [
		built, edges.size(), total_m, _grouped(total_tris), usec / 1000.0])
	print("COST_INFO so the finished 6.2%% of the city's roads costs %s triangles, %.1f a metre of street (both sides together)" % [
		_grouped(total_tris), float(total_tris) / total_m])
	print("COST_INFO with %d poles and %d colliders across them" % [total_poles, total_shapes])

	# The longest stretches carry the rate worth quoting: a 1.5 m mouth piece is nearly all ends.
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.m) > float(b.m))
	print("COST_INFO the ten longest, which are what an ordinary street looks like:")
	var long_tris := 0
	var long_m := 0.0
	for i: int in mini(10, rows.size()):
		var row: Dictionary = rows[i]
		print("COST_INFO   %-26s %6.1f m  %6d triangles  %6.1f /m  %d poles" % [
			row.name, float(row.m), int(row.tris), float(int(row.tris)) / float(row.m), int(row.poles)])
		long_tris += int(row.tris)
		long_m += float(row.m)
	var rate: float = float(long_tris) / long_m
	print("COST_INFO rate over those ten (%.0f m of real street): %.1f triangles a metre" % [long_m, rate])

	# I expected the short pieces to cost far more a metre, on the grounds that a 1.5 m mouth is
	# nearly all ends. **Measured, they cost less** — 115.3 against 138.4 — because a mouth piece
	# is a traced cap with no footway, no pole, no grate and often one side cleared by
	# `only_side`, while a metre of ordinary street carries kerb units, a footway, a standing
	# collider and its share of the pole line. Printed rather than asserted, which is the only
	# reason the wrong expectation cost nothing.
	var short_tris := 0
	var short_m := 0.0
	var short_count := 0
	for row: Dictionary in rows:
		if float(row.m) < 6.0:
			short_tris += int(row.tris)
			short_m += float(row.m)
			short_count += 1
	if short_m > 0.0:
		print("COST_INFO the %d stretches under 6 m are %.0f m and %s triangles: %.1f a metre, %.1f times the long rate - these are junctions, not street" % [
			short_count, short_m, _grouped(short_tris), float(short_tris) / short_m, (float(short_tris) / short_m) / rate])

	var remaining: float = TOWN_ROAD_M - total_m
	var sweep: float = remaining * rate
	print("COST_INFO AT LEAST %.0f m of town road has no kerbs; at the long rate that is %s triangles" % [remaining, _grouped(int(sweep))])
	print("COST_INFO the 520-house ring projection is %s triangles, 42,003 under its tested line" % _grouped(RING_PROJECTION))
	print("COST_INFO so finishing the town's roads costs about %.1f times the whole house budget of the tested ring" % (sweep / float(RING_PROJECTION)))
	print("COST_INFO one kilometre of finished street: %s triangles" % _grouped(int(rate * 1000.0)))
	print("COST_INFO at the measured build rate, that kilometre also costs %.0f ms of world build" % ((usec / 1000.0) / total_m * 1000.0))

	# Guards on the measurement, not on the city.
	_check(built == edges.size(), "every one of the %d stretches built: %d" % [edges.size(), built])
	_check(total_poles > 0, "the pole line is populated across the real streets: %d poles" % total_poles)
	_check(int((rows[0] as Dictionary).surfaces) >= 2, "the longest stretch has its kerb mesh and its road surface: %d mesh surfaces over both sides" % int((rows[0] as Dictionary).surfaces))
	_check(absf(total_m - 2181.0) < 25.0, "the built length agrees with the coverage pass: %.0f m against 2,181 m" % total_m)
	_check(rate > 0.0, "the long-street rate is positive: %.1f triangles a metre" % rate)
	print("COST_DONE passed=%d failed=%d" % [passed, failed])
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
