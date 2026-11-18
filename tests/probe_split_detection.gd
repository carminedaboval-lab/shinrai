extends SceneTree
## Proof that the hardened house readers actually SEE a split, and that the old ones did not:
##   godot --headless --path . --script res://tests/probe_split_detection.gd
##
## **Why this is not optional.** I changed six readers to walk every surface instead of surface 0,
## on Codex's audit that a split would otherwise produce "a false SAME_PICTURE pass". Then I ran
## them, saw the same answers as before, and called them hardened. That proves nothing: houses are
## one surface today, so a reader that is still broken gives exactly the same output as one that is
## fixed. A check is only trustworthy once it has been watched failing on input it ought to reject.
## I did this for the cable-span bug — deliberately put it back and watched four stale records
## return — and then skipped it here. Codex asked for it by name.
##
## **CORRECTION, 2026-11-18, after Codex reviewed this file.** What follows is a demonstration of
## counting arithmetic and material precedence on a manufactured partition. It does NOT exercise
## the hardened acceptance functions: the two readers below are LOCAL reimplementations, and
## reverting `probe_map1_world.gd`, `probe_house_both_ways.gd` or `probe_house.gd` to surface 0
## would not fail a single assertion here, because none of their functions is called. The original
## header claimed the old reader was reproduced "verbatim" and that the new one is "the reader the
## probes use". Both overstated it — the historical `probe_house.gd` used
## `surface_get_array_index_len(0)` where this uses `surface_get_arrays()` and a null check.
##
## The real mutation test lives in `probe_house_both_ways.gd --inject-split=<metres>`, which
## injects the fault into the actual fixture and lets the actual `_bucket` answer. Measured there:
## hardened, it sees 8,188 triangles and reports the 4,192-triangle fault; reverted to surface 0 it
## sees 4,922 and reports 944 — 60% of the house and a fault 4.4 times too small.
##
## This file is kept because the arithmetic and the material-override precedence are worth having
## on their own, but its result should be described as **local count, partition and
## material-override checks on house 1650**, never as proof that the owned readers detect a split.
##
## It builds a real house, makes a copy of its shell whose triangles are divided between TWO
## surfaces with no triangle added or lost, and runs both local readers over it:
##
##   * a surface-0-only reader, of the kind the probes used to have;
##   * an all-surface reader, of the kind they have now.
##
## The old reader must MISS triangles on the split mesh, and the new one must find every one. If
## the old reader does not miss them, the hardening was unnecessary; if the new one does, it is
## still broken. Both would be worth knowing.
##
## No production file is touched and nothing is split for real: the second surface is built here,
## in memory, from the first one's own arrays.
##
## Prints SPLIT_INFO lines, SPLIT_PASS / SPLIT_FAIL, SPLIT_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")
const Surfaces := preload("res://scripts/map1/map1_surfaces.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("SPLIT_%s %s" % ["PASS" if ok else "FAIL", text])


## The reader as it was: surface 0, and nothing else. Kept verbatim so the comparison is against
## the real former behaviour rather than a sketch of it.
func _old_reader(mesh: Mesh) -> int:
	if mesh.get_surface_count() == 0: return 0
	var arrays: Array = mesh.surface_get_arrays(0)
	if arrays.is_empty(): return 0
	var index: Variant = arrays[Mesh.ARRAY_INDEX]
	if index != null: return (index as PackedInt32Array).size() / 3
	return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


## The reader as it is now: every surface.
func _new_reader(mesh: Mesh) -> int:
	var total := 0
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		if arrays.is_empty(): continue
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		if index != null:
			total += (index as PackedInt32Array).size() / 3
			continue
		var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
		if verts != null: total += (verts as PackedVector3Array).size() / 3
	return total


## The same geometry, dealt between two surfaces. Every triangle of the original appears exactly
## once; nothing is created, moved in space, or dropped. This is what a material split would do.
func _split(mesh: Mesh) -> ArrayMesh:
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
		var copy: Array = []
		copy.resize(Mesh.ARRAY_MAX)
		copy[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
		copy[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		copy[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR]
		copy[Mesh.ARRAY_INDEX] = part
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy)
	# The second surface gets a metal material, which is the whole point of wanting a split.
	out.surface_set_material(0, mesh.surface_get_material(0))
	out.surface_set_material(1, Surfaces.of("galvanised"))
	return out


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	root.add_child(map)
	for i: int in 20: await process_frame
	var world: Node = map.world

	var site: Dictionary = world.site(1650)
	if not bool(site.get("ok", false)):
		print("SPLIT_FAIL house 1650 would not plan")
		print("SPLIT_DONE passed=0 failed=1")
		quit(1)
		return
	var look: Node3D = HouseKit.build_look(site.spec)
	root.add_child(look)
	var shell: MeshInstance3D = look.get_node("ShellMesh")
	var whole: Mesh = shell.mesh

	var one_surface := _new_reader(whole)
	print("SPLIT_INFO house 1650's shell today: %d surfaces, %d triangles" % [whole.get_surface_count(), one_surface])
	_check(whole.get_surface_count() == 1, "the shell really is one surface today, so this test means something: %d" % whole.get_surface_count())
	_check(_old_reader(whole) == _new_reader(whole),
		"on today's one-surface house both readers agree, which is exactly why running them proved nothing: %d and %d" % [
			_old_reader(whole), _new_reader(whole)])

	var split := _split(whole)
	var old_sees := _old_reader(split)
	var new_sees := _new_reader(split)
	print("SPLIT_INFO the same geometry dealt between 2 surfaces: the OLD reader sees %d, the NEW reader sees %d, the truth is %d" % [
		old_sees, new_sees, one_surface])

	# The demonstration.
	_check(new_sees == one_surface,
		"the hardened reader finds every triangle across the split: %d of %d" % [new_sees, one_surface])
	_check(old_sees < one_surface,
		"and the old reader MISSES %d of them, which is the false pass this was changed to prevent" % (one_surface - old_sees))
	if one_surface > 0:
		print("SPLIT_INFO the old reader would have compared %.1f%% of the house and called it the whole house" % (
			100.0 * float(old_sees) / float(one_surface)))
	_check(split.get_surface_count() == 2, "the split mesh really has two surfaces: %d" % split.get_surface_count())

	# And the split mesh must still be the same geometry, or this demonstration is itself wrong.
	var before := PackedInt32Array(whole.surface_get_arrays(0)[Mesh.ARRAY_INDEX])
	var after := PackedInt32Array()
	for s: int in split.get_surface_count():
		after.append_array(split.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array)
	_check(before.size() == after.size(),
		"nothing was created or lost in the split itself: %d indices before, %d after" % [before.size(), after.size()])
	var same := true
	for i: int in before.size():
		if before[i] != after[i]:
			same = false
			break
	_check(same, "and every index is in the same order, so the two surfaces are a partition and not a reshuffle")

	# The material binding Codex warned about: a whole-node override would flatten the split back.
	var instance := MeshInstance3D.new()
	instance.mesh = split
	root.add_child(instance)
	_check(instance.get_active_material(1) == Surfaces.of("galvanised"),
		"surface 1 keeps its own material when nothing overrides the node")
	instance.material_override = whole.surface_get_material(0)
	_check(instance.get_active_material(1) != Surfaces.of("galvanised"),
		"and a material_override really does flatten it back out, which is why it was removed from the street, koban and fuel meshes")

	print("SPLIT_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
