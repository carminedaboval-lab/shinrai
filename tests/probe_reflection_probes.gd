extends SceneTree
## Are the street reflection probes actually there, and what do they cover?
##   godot --headless --path . --script res://tests/probe_reflection_probes.gd
##
## Written because turning reflections on changed the rendered picture by **zero subpixels**,
## twice: first with screen-space reflections, then with reflection probes. Two identical
## renders in a row is the signature of a change that never reached the scene at all, and the
## difference between "the effect does nothing visible" and "the effect was never built" is not
## something a picture can tell you. So this counts the probes rather than looking at them.
##
## Prints RPROBE_INFO rows, RPROBE_PASS / RPROBE_FAIL, and RPROBE_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("RPROBE_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.with_world = false
	map.with_player = false
	get_root().add_child(map)
	await process_frame

	var probes: Array[ReflectionProbe] = []
	for child: Node in map.get_children():
		var probe := child as ReflectionProbe
		if probe != null: probes.append(probe)

	print("RPROBE_INFO the blockout reports %d probes made; %d ReflectionProbe nodes are in the tree" % [
		int(map.reflection_probe_count), probes.size()])
	print("RPROBE_INFO built street stretches available to place them on: %d sides" % (map.street_edges as Array).size())
	for i: int in mini(probes.size(), 6):
		var probe: ReflectionProbe = probes[i]
		print("RPROBE_INFO   %s at (%.1f, %.1f, %.1f), size %s, update %s, max distance %.0f" % [
			probe.name, probe.position.x, probe.position.y, probe.position.z, str(probe.size),
			"ONCE" if probe.update_mode == ReflectionProbe.UPDATE_ONCE else "ALWAYS", probe.max_distance])

	_check(probes.size() > 0, "reflection probes exist in the scene at all: %d" % probes.size())
	# **Godot's reflection atlas holds 32.** Past that the renderer writes "Maximum amount of
	# reflection probes in use (32) may have been exceeded, reflections will not display
	# properly" to stderr and the probes stop working — so a count over the cap is worse than
	# having none, and it is silent unless somebody reads that channel. 45 of them shipped for
	# several hours before this check existed.
	_check(probes.size() <= 32, "the count is inside Godot's reflection atlas of 32, or they break: %d" % probes.size())
	_check(int(map.reflection_probe_count) == probes.size(), "the count the builder reports matches the nodes present: %d against %d" % [
		int(map.reflection_probe_count), probes.size()])
	print("RPROBE_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
