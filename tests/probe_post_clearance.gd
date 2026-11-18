extends SceneTree
## Did making the fingerpost solid put a blocker in the footway?
##   godot --path . --script res://tests/probe_post_clearance.gd
##
## Until `84f906d` a player walked through this post. Now they cannot, and that is an improvement
## only if there is still room to walk past it. A 76 mm pole in the middle of a 0.9 m footway is a
## worse bug than a pole you can walk through, and it is one I would have introduced myself.
##
## I told Codex this was the one thing about the post I could not answer from my own source. That
## was true of the source and false of the built world, which is the better evidence anyway: the
## footway is right there to measure.
##
## So this measures rather than asserts. It casts clearance rays from the post at waist height with
## the post's own body excluded, then walks a 0.36 m capsule along both axes to find where a player
## can actually stand, and finally sweeps one past the post on the clearer axis.
##
## Prints GAP_ lines only.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Wayfinding := preload("res://scripts/map1/map1_shop_row_wayfinding.gd")

const CAPSULE_RADIUS := 0.36
const CAPSULE_HEIGHT := 1.75
## Where a standing player's waist is, for the clearance rays.
const WAIST := 1.0
## How far a standing capsule's bottom clears the floor it stands on. The first run of this file
## had none, so every sample reported "blocked" — by the pavement, which a capsule centred at
## exactly half its height rests tangent to and a 1 mm query margin then counts as contact. A probe
## that reports a floor as an obstruction is measuring its own arithmetic. Codex's accepted sink
## samples use the same 30 mm, with a floor at .15 and a centre at 1.055.
const STAND_CLEAR := 0.03


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	map.shop_row_wayfinding = true
	root.add_child(map)
	for i: int in 30: await process_frame
	for i: int in 4: await physics_frame

	var posts: Array = map.find_children(Wayfinding.NODE_NAME, "Node3D", true, false)
	if posts.is_empty():
		print("GAP_INFO no post installed; nothing to measure")
		quit(1)
		return
	var post: Node3D = posts[0]
	var at: Vector3 = post.global_position
	print("GAP_INFO the post stands at (%.3f, %.3f, %.3f)" % [at.x, at.y, at.z])

	# Its own body must not answer every question asked of the space around it.
	var mine: Array[RID] = []
	for own: Node in post.find_children("*", "CollisionObject3D", true, false):
		mine.append((own as CollisionObject3D).get_rid())
	var space := post.get_world_3d().direct_space_state

	# ---- how far to the nearest thing, four ways ----
	var ways := {"-X (plaza)": Vector3.LEFT, "+X (cafe)": Vector3.RIGHT, "-Z": Vector3.FORWARD, "+Z": Vector3.BACK}
	for name: String in ways:
		var way: Vector3 = ways[name]
		var from := at + Vector3(0, WAIST, 0)
		var query := PhysicsRayQueryParameters3D.create(from, from + way * 8.0)
		query.exclude = mine
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			print("GAP_RAY %-12s nothing within 8 m" % name)
		else:
			print("GAP_RAY %-12s %.3f m away, at (%.2f, %.2f, %.2f)" % [
				name, from.distance_to(hit.position as Vector3),
				(hit.position as Vector3).x, (hit.position as Vector3).y, (hit.position as Vector3).z])

	# ---- where can a player actually stand? ----
	# A capsule, not a point: the question is whether a body fits, and the post's own collider is
	# NOT excluded here, because the post is exactly what it might not fit past.
	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = CAPSULE_HEIGHT
	for axis: String in ["X", "Z"]:
		var row: Array = []
		for step: float in [-1.6, -1.2, -0.9, -0.6, -0.4, 0.0, 0.4, 0.6, 0.9, 1.2, 1.6]:
			var where: Vector3 = at + Vector3(0, CAPSULE_HEIGHT * 0.5 + STAND_CLEAR, 0)
			if axis == "X": where.x += step
			else: where.z += step
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = capsule
			query.transform = Transform3D(Basis.IDENTITY, where)
			query.margin = 0.001
			query.collide_with_areas = false
			var free: bool = space.intersect_shape(query, 1).is_empty()
			# **Clear is not the same as walkable.** `intersect_shape` reports no overlap for a
			# capsule hanging over the road just as readily as for one on the pavement, so each
			# sample also asks what is under it. A step with no floor is not somewhere to walk past.
			var down := PhysicsRayQueryParameters3D.create(where, where - Vector3(0, CAPSULE_HEIGHT, 0))
			down.exclude = mine
			var floor: Dictionary = space.intersect_ray(down)
			var mark := "XX"
			if free: mark = "ok" if not floor.is_empty() else "~~"
			row.append("%+0.1f:%s" % [step, mark])
		print("GAP_STAND along %s  %s   (ok = fits and has floor, ~~ = fits over nothing, XX = blocked)" % [axis, " ".join(row)])

	# ---- and can one walk past it? ----
	# A sweep along each axis through the post's own line, which is the path somebody following the
	# footway would take. `--` above says where a body fits standing; this says whether it can pass.
	for axis: String in ["X", "Z"]:
		var span := Vector3(3.0, 0, 0) if axis == "X" else Vector3(0, 0, 3.0)
		var from: Vector3 = at + Vector3(0, CAPSULE_HEIGHT * 0.5 + STAND_CLEAR, 0) - span
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis.IDENTITY, from)
		query.motion = span * 2.0
		query.margin = 0.001
		query.collide_with_areas = false
		var start_blocked: bool = not space.intersect_shape(query, 1).is_empty()
		var travel: Array = space.cast_motion(query)
		print("GAP_PASS along %s  starts %s, travels %.2f of the way before contact" % [
			axis, "blocked" if start_blocked else "clear", float(travel[0]) if travel.size() > 0 else -1.0])

	# ---- Codex's two proposed corridors, walked with real physics ----
	#
	# Its source cross-section supplies what my clearance rays could not: they run at waist height,
	# so a 0.13 m kerb 2.21 m away is invisible to them by construction. "Nothing within 8 m" meant
	# no wall, not open ground. Its measured lines are the flat footway at Z −440.000 and the apron
	# at Z −437.800, over X −275.0 to −272.8, and it asked for actual queries on them rather than
	# more source arithmetic.
	#
	# The apron falls about 59 mm per metre, so a capsule held at one height would plough into it
	# or float. Each sample finds its own support first, which is what Codex meant by not reusing
	# the flat-footway height.
	for line: Array in [["flat footway", -440.000], ["sloped apron", -437.800]]:
		var z: float = line[1]
		var blocked := 0
		var unsupported := 0
		var samples := 0
		var lowest := INF
		var highest := -INF
		var x := -275.0
		while x <= -272.8001:
			samples += 1
			var probe := Vector3(x, at.y + 2.0, z)
			var down := PhysicsRayQueryParameters3D.create(probe, probe - Vector3(0, 4.0, 0))
			down.exclude = mine
			var floor: Dictionary = space.intersect_ray(down)
			if floor.is_empty():
				unsupported += 1
				x += 0.1
				continue
			var support: float = (floor.position as Vector3).y
			lowest = minf(lowest, support)
			highest = maxf(highest, support)
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = capsule
			query.transform = Transform3D(Basis.IDENTITY, Vector3(x, support + CAPSULE_HEIGHT * 0.5 + STAND_CLEAR, z))
			query.margin = 0.001
			query.collide_with_areas = false
			if not space.intersect_shape(query, 1).is_empty(): blocked += 1
			x += 0.1
		print("GAP_LINE %-14s Z %.3f: %d samples, %d blocked, %d unsupported, support %.4f..%.4f" % [
			line[0], z, samples, blocked, unsupported, lowest, highest])

	print("GAP_DONE")
	quit(0)
