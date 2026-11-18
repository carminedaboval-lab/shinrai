extends SceneTree
## Where the roadside shrine really went, and how big it really is:
##   godot --headless --path . --script res://tests/probe_street_shrine.gd
##
## The first picture taken of it showed a grey blockout box and some trees, which proves nothing
## either way: a camera pointed at the wrong place looks exactly like a build that did not happen.
## So this asks the build instead of the lens — did it install, where is the mesh, how large is it,
## and is it the size a hokora should be rather than the size a mistake would be.
##
## Prints SHRINE_INFO lines, SHRINE_PASS / SHRINE_FAIL, SHRINE_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const StreetShrine := preload("res://scripts/map1/map1_street_shrine.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("SHRINE_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	# `--off` builds the city without the shrines, so this probe's own assertions can be checked
	# for the fault that ran through the ramen probe: a check that passes whether or not the
	# thing it tests is there. Forty-seven of fifty-four did, over there. These are the same
	# author's checks and deserve the same suspicion rather than the benefit of the doubt.
	map.street_shrines = not ("--off" in OS.get_cmdline_user_args())
	root.add_child(map)
	for i: int in 20: await process_frame

	var report: Dictionary = map.street_shrine_report
	print("SHRINE_INFO report: %s" % str(report))
	_check(not report.is_empty(), "the installer ran at all")
	_check(int(report.get("built", 0)) > 0, "it built something: %d" % int(report.get("built", 0)))
	if not (report.get("skipped", []) as Array).is_empty():
		print("SHRINE_INFO skipped: %s" % str(report.skipped))

	var group: Node = map.get_node_or_null(StreetShrine.GROUP)
	_check(group != null, "the group node is in the tree")
	if group == null:
		print("SHRINE_DONE passed=%d failed=%d" % [passed, failed])
		quit(1)
		return

	for child: Node in group.get_children():
		var instance := child as MeshInstance3D
		if instance == null or instance.mesh == null: continue
		var box: AABB = instance.mesh.get_aabb()
		var at: Vector3 = instance.global_transform * box.get_center()
		print("SHRINE_INFO %s: centre of its geometry at (%.1f, %.2f, %.1f), size %.2f x %.2f x %.2f m" % [
			String(instance.name), at.x, at.y, at.z, box.size.x, box.size.y, box.size.z])
		print("SHRINE_INFO   %d triangles, %d surfaces" % [
			instance.mesh.get_faces().size() / 3, instance.mesh.get_surface_count()])
		var held := instance.get_active_material(0) as StandardMaterial3D
		if held != null:
			print("SHRINE_INFO   material: metallic %.2f, roughness %.2f" % [held.metallic, held.roughness])
			_check(held.roughness > 0.5 and held.roughness < 0.75,
				"weathered granite, not polished and not render: roughness %.2f" % held.roughness)

		# A hokora is about a metre tall with a plinth under a metre wide. Anything metres across
		# is a mistake that a picture would have taken a while to show.
		_check(box.size.y > 0.6 and box.size.y < 1.6,
			"it is shrine-sized in height: %.2f m" % box.size.y)
		_check(box.size.x < 2.0 and box.size.z < 2.0,
			"and in plan: %.2f x %.2f m" % [box.size.x, box.size.z])

		# It must stand ON the ground, not float above it or sink into it.
		var ground: Vector3 = map.on_ground(at.x, at.z, 0.0)
		var foot: float = (instance.global_transform * (box.position)).y
		print("SHRINE_INFO   its lowest point is %.3f m above the ground there" % (foot - ground.y))
		_check(absf(foot - ground.y) < 0.12,
			"it sits on the ground rather than floating or sinking: %.3f m" % (foot - ground.y))

		# And it should be near the plot the plan named, not somewhere else entirely.
		var plot: Vector2 = StreetShrine.SITES[0]
		var gap := Vector2(at.x, at.z).distance_to(plot)
		print("SHRINE_INFO   %.1f m from the plot centre the plan named at (%.1f, %.1f)" % [gap, plot.x, plot.y])
		_check(gap < StreetShrine.TOWARD_ROAD + 2.0,
			"it is on its own plot: %.1f m from the centre" % gap)

	print("SHRINE_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
