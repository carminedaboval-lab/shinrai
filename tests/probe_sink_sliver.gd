extends SceneTree
## What are the two white blades standing over the 185 wash run in Root's render?
##   godot --path . --script res://tests/probe_sink_sliver.gd
##
## Root's native FULL/LOOK capture of the sink room shows two thin, pure-white, tapering blades
## rising roughly half a metre off the worktop behind the tap. Nothing this fitout builds is white
## and nothing it builds is that high: the tap's bend at y 1.372 is the tallest thing on the run.
##
## Searching the room by volume did not find them, because a blade that LOOKS like it stands over
## the sink may be anywhere along that line of sight. So this asks the question the way the picture
## poses it: it rebuilds Root's exact camera — EYE, TARGET and FOV read from its render script, in
## a viewport of the same 1600x1000 — projects every emitted triangle to screen, and reports what
## actually lands on the blades' pixels, nearest to the camera first.
##
## Prints SLIVER_ lines only. It asserts nothing; the point is to find out what is there.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Fitout := preload("res://scripts/map1/map1_ramen_fitout.gd")
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")

## Root's camera, from sink185_render_20261118.gd lines 12-14 and 108.
const EYE := Vector3(5.55, 1.73, 5.80)
const TARGET := Vector3(6.31, 1.03, 7.25)
const VIEW_FOV := 65.0
const VIEW_SIZE := Vector2i(1600, 1000)

## Where the blades are in that image, measured off the capture.
const BLADE_FROM := Vector2(862.0, 200.0)
const BLADE_TO := Vector2(918.0, 390.0)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	map.ramen_fitout = not ("--off" in OS.get_cmdline_user_args())
	root.add_child(map)
	for i: int in 20: await process_frame
	var world: Node = map.world

	var plan: Dictionary = world.site(Fitout.BOX)
	var house: Node3D = HouseKit.build_look(plan.get("spec", {}))

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	root.add_child(viewport)
	viewport.add_child(house)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.near = .02
	camera.far = 30
	camera.fov = VIEW_FOV
	camera.position = EYE
	camera.look_at(TARGET, Vector3.UP)
	camera.make_current()
	for i: int in 4: await process_frame

	var window := Rect2(BLADE_FROM, BLADE_TO - BLADE_FROM)
	print("SLIVER_INFO fitout %s; what lands on pixels %.0f..%.0f x %.0f..%.0f of %dx%d" % [
		"OFF" if map.ramen_fitout == false else "ON",
		BLADE_FROM.x, BLADE_TO.x, BLADE_FROM.y, BLADE_TO.y, VIEW_SIZE.x, VIEW_SIZE.y])
	var found: Array = []
	_gather(house, camera, window, "", found)
	found.sort_custom(func(p, q): return float(p.away) < float(q.away))
	print("SLIVER_INFO %d triangles project into that rectangle" % found.size())

	var groups := {}
	for row: Dictionary in found:
		var key: String = "%s | %s" % [row.where, (row.colour as Color).to_html(false)]
		if not groups.has(key): groups[key] = {"n": 0, "near": INF, "low": INF, "high": -INF}
		var g: Dictionary = groups[key]
		g.n += 1
		g.near = minf(g.near, float(row.away))
		g.low = minf(g.low, float(row.at.y))
		g.high = maxf(g.high, float(row.at.y))
	for key: String in groups:
		var g: Dictionary = groups[key]
		print("SLIVER_GROUP %-40s %4d tris  nearest %.2f m  y %.3f..%.3f" % [key, g.n, g.near, g.low, g.high])

	for i: int in mini(10, found.size()):
		var row: Dictionary = found[i]
		print("SLIVER_NEAR %-26s %s  %.2f m  at (%.3f,%.3f,%.3f)  screen (%.0f,%.0f)" % [
			row.where, (row.colour as Color).to_html(false), float(row.away),
			row.at.x, row.at.y, row.at.z, row.screen.x, row.screen.y])

	print("SLIVER_DONE triangles=%d" % found.size())
	quit(0)


## Every triangle whose centroid projects into `window`, with what emits it and its first colour.
func _gather(node: Node, camera: Camera3D, window: Rect2, path: String, out: Array) -> void:
	var here: String = path + "/" + str(node.name)
	var instance := node as MeshInstance3D
	if instance != null and instance.mesh != null:
		var to_world: Transform3D = instance.global_transform
		for s: int in instance.mesh.get_surface_count():
			var arrays: Array = instance.mesh.surface_get_arrays(s)
			if arrays.is_empty(): continue
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colours: Variant = arrays[Mesh.ARRAY_COLOR]
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			var total: int = (index as PackedInt32Array).size() if index != null else points.size()
			for n: int in range(0, total, 3):
				var i0: int = index[n] if index != null else n
				var at: Vector3 = to_world * ((points[i0] + points[index[n + 1] if index != null else n + 1] \
					+ points[index[n + 2] if index != null else n + 2]) / 3.0)
				if camera.is_position_behind(at): continue
				var screen: Vector2 = camera.unproject_position(at)
				if not window.has_point(screen): continue
				out.append({
					"where": here.substr(maxi(0, here.length() - 26)),
					"colour": (colours as PackedColorArray)[i0] if colours != null else Color.MAGENTA,
					"at": at, "screen": screen, "away": camera.global_position.distance_to(at),
				})
	for child: Node in node.get_children(): _gather(child, camera, window, here, out)
