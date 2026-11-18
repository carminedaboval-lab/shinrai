extends SceneTree
## One house built both ways, compared as a multiset instead of by nearest neighbour:
##   godot --headless --path . --script res://tests/probe_house_both_ways.gd -- --plans=1650,1981,2189
##
## The world probe's `same_picture` check matches each triangle of the full house to a twin in
## the outside-only house by searching within 1.5 mm. That is a greedy search, and a gate's name
## plate puts hundreds of glyph slivers less than a millimetre apart, where greedy matching can
## take the wrong partner and orphan the rest even though both houses hold the same triangles.
## This settles which it is: it buckets every triangle by its place and size and compares the
## two counts, which no matching order can affect.
##
## **What it is not.** It compares a triangle's centre and area and nothing else — not its
## corners, not its winding, not its colour. Two different triangles of the same area about the
## same point fall in the same bucket. So this is evidence that two builds hold the same
## triangles in the same places, and it is not a proof that the two houses are identical from
## outside. For ordered geometry use Codex's native checker. (Codex, 2026-11-16.)
## Prints BOTH_PASS / BOTH_FAIL lines and BOTH_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("BOTH_%s %s" % ["PASS" if ok else "FAIL", text])


## Every solid triangle a node draws, as a count of how many land in each bucket of place and
## size. `grain` is how finely the place is cut, in metres.
func _bucket(node: Node, frame: Transform3D, grain: float, into: Dictionary) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var instance := node as MeshInstance3D
		var pane: Material = preload("res://scripts/interior_kit/window.gd").pane_material()
		var to_frame: Transform3D = frame.affine_inverse() * instance.global_transform
		# Per surface. Classifying the whole mesh from material 0 made every further surface
		# vanish from the comparison, so LOOK and FULL could differ by a whole surface's worth of
		# geometry and this would still have reported them identical. (Codex's surface-0 audit,
		# 2026-11-18.) A disagreement should be loud; silence from a check is the worst outcome.
		for s: int in instance.mesh.get_surface_count():
			if instance.get_active_material(s) == pane: continue
			var arrays: Array = instance.mesh.surface_get_arrays(s)
			if arrays.is_empty(): continue
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			var total: int = (indices as PackedInt32Array).size() if indices != null else points.size()
			for n: int in range(0, total, 3):
				var a: Vector3 = to_frame * points[indices[n] if indices != null else n]
				var b: Vector3 = to_frame * points[indices[n + 1] if indices != null else n + 1]
				var c: Vector3 = to_frame * points[indices[n + 2] if indices != null else n + 2]
				var middle := (a + b + c) / 3.0
				var area: float = (b - a).cross(c - a).length() * 0.5
				var key := "%d,%d,%d,%d" % [roundi(middle.x / grain), roundi(middle.y / grain), roundi(middle.z / grain), roundi(area / (grain * grain))]
				into[key] = int(into.get(key, 0)) + 1
	for child: Node in node.get_children(): _bucket(child, frame, grain, into)


## `--inject-split=<metres>` replaces the LOOK shell with the SAME triangles dealt between two
## surfaces, the second surface's vertices displaced by that distance along +X. Off by default and
## never used by an ordinary run.
##
## **This is a mutation test of `_bucket` itself, not a demonstration of arithmetic.** The first
## version of this proof built its own local copies of the old and new readers and compared those,
## which Codex correctly pointed out proves nothing about the readers actually in use: reverting
## `_bucket` to surface 0 would not have failed a single assertion, because `_bucket` was never
## called. This injects the fault into the real fixture and lets the real reader answer. With
## `_bucket` hardened it must REPORT the displaced half; reverted to surface 0 it must miss it and
## report a match, which is the false pass measured rather than inferred.
func _inject(mesh: Mesh, shift: float) -> ArrayMesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var triangles := index.size() / 3
	var cut := triangles / 2
	var out := ArrayMesh.new()
	for half: int in 2:
		var from: int = 0 if half == 0 else cut
		var to: int = cut if half == 0 else triangles
		var part := PackedInt32Array()
		for t: int in range(from, to):
			part.append(index[t * 3])
			part.append(index[t * 3 + 1])
			part.append(index[t * 3 + 2])
		# Surface 1 gets its own vertex array, moved. Only the triangles its own indices name are
		# therefore displaced; surface 0 keeps the originals untouched.
		var points := PackedVector3Array(arrays[Mesh.ARRAY_VERTEX])
		if half == 1:
			for i: int in points.size(): points[i] = points[i] + Vector3(shift, 0.0, 0.0)
		var copy: Array = []
		copy.resize(Mesh.ARRAY_MAX)
		copy[Mesh.ARRAY_VERTEX] = points
		copy[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		copy[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR]
		copy[Mesh.ARRAY_INDEX] = part
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy)
	out.surface_set_material(0, mesh.surface_get_material(0))
	out.surface_set_material(1, mesh.surface_get_material(0))
	return out


func _run() -> void:
	var plans: Array[int] = [1650, 1981, 2189]
	var inject := 0.0
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--inject-split="): inject = float(argument.substr(15))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--plans="):
			plans = []
			for part: String in argument.substr(8).split(","): plans.append(int(part))
	var map: Node3D = Blockout.new()
	map.with_player = false
	root.add_child(map)
	for i: int in 4: await physics_frame
	var world: Node3D = map.world
	for index: int in plans:
		var plan: Dictionary = world.site(index)
		if not bool(plan.ok):
			_check(false, "plan %d has no house to build" % index)
			continue
		var full: Node3D = HouseKit.build(plan.spec, true)
		var look: Node3D = HouseKit.build_look(plan.spec)
		var twin: Node3D = HouseKit.build_look(plan.spec)
		if inject > 0.0:
			# **Both** houses are split the same way, and only the outside-only one's SECOND
			# surface is moved. That is what makes this a false-pass test rather than a
			# missing-triangle test: surface 0 is then byte-identical between the two, so a
			# surface-0-only reader sees two matching houses and says so, while an all-surface
			# reader sees the displaced half. Splitting only one house would have failed either
			# reader, for the wrong reason, and would have proved nothing.
			# The twin is moved exactly as the outside-only house is, so the repeatability check
			# stays green and the ONLY thing this injection disturbs is the full-against-outside
			# comparison under test.
			for pair: Array in [[full, 0.0], [look, inject], [twin, inject]]:
				var shell := (pair[0] as Node3D).get_node_or_null("ShellMesh") as MeshInstance3D
				if shell != null and shell.mesh != null and shell.mesh.get_surface_count() == 1:
					shell.mesh = _inject(shell.mesh, float(pair[1]))
			print("BOTH_INFO plan %d: both houses split in two; the outside-only house's surface 1 moved %.3f m. Surface 0 is identical between them." % [index, inject])
		for one: Node3D in [full, look, twin]:
			root.add_child(one)
			one.global_position = Vector3(3000.0, 0.0, 3000.0)
		var a := {}
		var b := {}
		var again := {}
		_bucket(full, full.global_transform, 0.0005, a)
		_bucket(look, look.global_transform, 0.0005, b)
		_bucket(twin, twin.global_transform, 0.0005, again)
		# **The same comparison again with the houses at the origin**, reported beside the one
		# above rather than in place of it.
		#
		# Codex's reading: this fixture stands the houses at (3000, 0, 3000), where float32
		# spacing is 2^-12 m = 0.244 mm — comparable with the 0.5 mm this buckets centroids to.
		# FULL keeps its closed door leaves as nested Node3D transforms while LOOK bakes the same
		# boxes into the shell in house coordinates, so the two paths compose their transforms in
		# a different order and can round differently before `frame.affine_inverse()` subtracts
		# the big origin back off. If the gap closes at the origin, the difference is this
		# harness's arithmetic; if it survives, the houses really do differ and the distance was
		# never the point. Printed as a diagnostic, never as a pass: moving a fixture until a
		# check agrees with you is not evidence.
		var near_full: Node3D = HouseKit.build(plan.spec, true)
		var near_look: Node3D = HouseKit.build_look(plan.spec)
		for one: Node3D in [near_full, near_look]:
			root.add_child(one)
			one.global_position = Vector3.ZERO
		var near_a := {}
		var near_b := {}
		_bucket(near_full, near_full.global_transform, 0.0005, near_a)
		_bucket(near_look, near_look.global_transform, 0.0005, near_b)
		var near_only_full := 0
		var near_only_look := 0
		for key: String in near_a:
			var near_gap: int = int(near_a[key]) - int(near_b.get(key, 0))
			if near_gap > 0: near_only_full += near_gap
		for key: String in near_b:
			var near_gap_back: int = int(near_b[key]) - int(near_a.get(key, 0))
			if near_gap_back > 0: near_only_look += near_gap_back
		print("BOTH_INFO plan %d at the origin instead of 3000 m out: %d in the full house only, %d in the outside-only house only" % [
			index, near_only_full, near_only_look])
		near_full.free()
		near_look.free()
		# First: is one build path even repeatable? Two outside-only houses from one spec.
		var wobble := 0
		for key: String in b: wobble += absi(int(b[key]) - int(again.get(key, 0)))
		_check(wobble == 0, "plan %d: the same spec built the same way twice gives the same triangles: %d buckets apart" % [index, wobble])
		twin.free()
		var only_full := 0
		var only_look := 0
		var worst := ""
		for key: String in a:
			var gap: int = int(a[key]) - int(b.get(key, 0))
			if gap > 0:
				only_full += gap
				if worst == "": worst = key
		for key: String in b:
			only_look += maxi(int(b[key]) - int(a.get(key, 0)), 0)
		var total: int = 0
		for key: String in a: total += int(a[key])
		_check(only_full == 0 and only_look == 0, "plan %d: %d solid triangles, %d in the full house only, %d in the outside-only house only%s" % [index, total, only_full, only_look, "" if worst == "" else " (first at bucket %s)" % worst])
		full.free()
		look.free()
	_done()


func _done() -> void:
	print("BOTH_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
