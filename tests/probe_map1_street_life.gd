extends SceneTree
## What stands in Map 1's streets (map1_street_life.gd), walked round and checked:
##   godot --headless --path . --script res://tests/probe_map1_street_life.gd
##
## The layer keeps its own list of what it must not block, so asking that list would only ask it
## to agree with itself. The ways in are found again here from the houses, the stand-in fronts
## and the streets, and asked of the physics world: does a body as wide as a person meet anything
## that this layer made solid? Prints LIFE_ lines and LIFE_DONE.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Vehicle := preload("res://scripts/map1/map1_prop_vehicle.gd")

const WALK := 0.9
const FLAT := ["papers", "leaves", "litter"]      # lying on the ground, stepped over

var passed := 0
var failed := 0
var map: Node3D
var life: Node3D
var space: PhysicsDirectSpaceState3D
var mine: RID


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String, bad: Array = []) -> void:
	if ok: passed += 1
	else: failed += 1
	print("LIFE_%s %s" % ["PASS" if ok else "FAIL", text])
	for i: int in mini(bad.size(), 8): print("LIFE_BAD   %s" % str(bad[i]))


## What of this layer a box meets, or "".
func _meets(at: Transform3D, size: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box
	ask.transform = at
	for hit: Dictionary in space.intersect_shape(ask, 32):
		if hit.rid == mine: return true
	return false


## The ground or paving under a point, this layer left out; NAN for none.
func _floor(p: Vector3) -> float:
	# (A ray straight down exactly on a line of the ground's 2.5 m height grid slips through the
	# engine's height-map shape and finds nothing, so it is asked a centimetre off the line.)
	p += Vector3(0.011, 0.0, 0.013)
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p + Vector3.DOWN * 3.0)
	ray.exclude = [mine, map.solids.get_rid()]
	var hit := space.intersect_ray(ray)
	return float((hit.position as Vector3).y) if not hit.is_empty() else NAN


func _upright(out: Vector3) -> Basis:
	var flat := Vector3(out.x, 0, out.z).normalized()
	return Basis(Vector3.UP.cross(flat), Vector3.UP, flat)


func _run() -> void:
	map = Blockout.new()
	map.with_player = false
	root.add_child(map)
	for i: int in 4: await physics_frame
	life = map.get_node_or_null("StreetLife")
	_check(life != null and not (life.get("placed") as Array).is_empty(), "the layer was built and stood things")
	if life == null:
		print("LIFE_DONE passed=%d failed=%d" % [passed, failed])
		quit(1)
		return
	print("LIFE_INFO %s" % JSON.stringify(life.report))
	space = map.get_world_3d().direct_space_state
	mine = (life.get_node("StreetLifeBody") as StaticBody3D).get_rid()
	_ways_in()
	_streets()
	_things()
	_cars()
	print("LIFE_DONE passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _ways_in() -> void:
	# A way 0.9 m wide from every door, out to 1.2 m before it.
	var bad: Array = []
	var asked := 0
	var seen := {}
	for street: Node3D in map.street_edges:
		for index: int in map._houses_near(street.get_meta("edge")): seen[index] = true
	for index: int in map.world.businesses:
		if (map.world.candidates as PackedInt32Array).has(index): seen[index] = true
	for index: int in seen:
		var site: Dictionary = map.world.site(index)
		if not bool(site.ok): continue
		asked += 1
		var frame: Transform3D = site.frame
		var door := frame * Vector3(float(site.spec.doors[0].at), 0, -0.65)
		if _meets(Transform3D(frame.basis.orthonormalized(), Vector3(door.x, maxf(frame.origin.y, float(map.ground_height(door.x, door.z))) + 1.1, door.z)), Vector3(WALK, 1.6, 1.1)): bad.append("house %d at %s" % [index, door])
	_check(bad.is_empty() and asked > 100, "%d house and shop doors open onto a clear way: %d blocked" % [asked, bad.size()], bad)
	bad = []
	asked = 0
	var facades := map.get_node_or_null("Facades")
	for unit: Array in (facades.placed if facades != null else []):
		if str(unit[1]) != "door": continue
		asked += 1
		var out: Vector3 = unit[3]
		var at: Vector3 = (unit[2] as Vector3) + out * 0.65
		if _meets(Transform3D(_upright(out), at + Vector3.UP * 1.1), Vector3(WALK, 1.6, 1.1)): bad.append("door of box %s at %s" % [unit[0], at])
	_check(bad.is_empty() and asked > 500, "%d street doors of the stand-in buildings are clear: %d blocked" % [asked, bad.size()], bad)
	bad = []
	asked = 0
	var done := {}
	for street: Node3D in map.street_edges:
		for gate: Vector3 in map._gates_near(street.get_meta("edge")):
			var key := Vector2i(roundi(gate.x * 10.0), roundi(gate.z * 10.0))
			if done.has(key): continue
			done[key] = true
			asked += 1
			if _meets(Transform3D(Basis.IDENTITY, Vector3(gate.x, float(map.ground_height(gate.x, gate.z)) + 1.1, gate.z)), Vector3(WALK, 1.6, WALK)): bad.append("gate at %s" % gate)
	_check(bad.is_empty() and asked > 20, "%d garden gates are clear: %d blocked" % [asked, bad.size()], bad)


func _streets() -> void:
	var narrow: Array = []
	var steps := 0
	var tightest := INF
	var kerbs: Array = []
	var drops := 0
	var mouths: Array = []
	var crossings := 0
	for street: Node3D in map.street_edges:
		if bool(street.is_round): continue
		var half := float(street.half)
		var wide := float(street.footway_wide)
		var named := str((street.get_meta("edge") as Dictionary).name)
		for run: Vector2 in street.runs:
			if wide < 0.5: break
			var s := run.x + 0.3
			while s < run.y - 0.3:
				# Slid across the footway in 5 cm steps: the widest stretch with nothing of ours in it.
				steps += 1
				var out: Vector3 = (street.at(s, 1.0) - street.at(s, 0.0)).normalized()
				var turn := _upright(out)
				var whole: Vector3 = street.at(s, half + wide * 0.5)
				var y := float(street.top(s))
				if _meets(Transform3D(turn, Vector3(whole.x, y + 1.05, whole.z)), Vector3(0.3, 1.7, wide)):
					var best := 0.0
					var here := 0.0
					var o := 0.0
					while o < wide - 0.001:
						var p: Vector3 = street.at(s, half + o + 0.025)
						if _meets(Transform3D(turn, Vector3(p.x, y + 1.05, p.z)), Vector3(0.3, 1.7, 0.045)): here = 0.0
						else: here += 0.05
						best = maxf(best, here)
						o += 0.05
					tightest = minf(tightest, best)
					if best < WALK - 0.051: narrow.append("%s at %.1f m: %.2f m of %.2f left" % [named, s, best, wide])
				s += 0.5
		for drop: Vector2 in street.drops:
			drops += 1
			var middle: Vector3 = street.at((drop.x + drop.y) * 0.5, half + wide * 0.5)
			var along: Vector3 = street.at((drop.x + drop.y) * 0.5, 1.0) - street.at((drop.x + drop.y) * 0.5, 0.0)
			if _meets(Transform3D(_upright(along), middle + Vector3.UP * 1.1), Vector3(drop.y - drop.x, 1.6, wide + 0.8)): kerbs.append("%s at %.1f m" % [named, drop.x])
		for crossing: Dictionary in (street.get_meta("edge") as Dictionary).get("crossings", []):
			for entry: Dictionary in crossing.sides:
				if not is_equal_approx(float(entry.side), float(street.side)): continue
				crossings += 1
				var mid := (float(entry.from) + float(entry.to)) * 0.5
				var middle: Vector3 = street.at(mid, half + wide * 0.5)
				var along: Vector3 = street.at(mid, 1.0) - street.at(mid, 0.0)
				if _meets(Transform3D(_upright(along), middle + Vector3.UP * 1.1), Vector3(float(entry.to) - float(entry.from) - 0.4, 1.6, wide + 1.0)): mouths.append("%s, mouth at %.1f m" % [named, mid])
	_check(narrow.is_empty() and steps > 2000, "%.1f m is left to walk in wherever something stands on a built footway (%d places asked, tightest %.2f m): %d too narrow" % [WALK, steps, tightest, narrow.size()], narrow)
	_check(kerbs.is_empty() and drops >= 20, "%d lowered kerbs are clear: %d blocked" % [drops, kerbs.size()], kerbs)
	_check(mouths.is_empty() and crossings > 10, "%d side streets' mouths are clear: %d blocked" % [crossings, mouths.size()], mouths)


func _corners(c: Vector3, along: Vector3, size: Vector3, by := 1.0) -> Array[Vector3]:
	var x := Vector3(along.x, 0, along.z).normalized() * size.x * 0.5 * by
	var z := Vector3(-along.z, 0, along.x).normalized() * size.z * 0.5 * by
	return [c + x + z, c + x - z, c - x - z, c - x + z, c]


func _things() -> void:
	var inside: Array = []
	var off: Array = []
	var asked := 0
	var worst := 0.0
	var lap: Array = []
	var all: Array = []
	for thing: Dictionary in life.placed:
		for p: Vector3 in _corners(thing.at, thing.along, thing.size, 0.96):
			if map.world.solid_at(p.x, p.z):
				inside.append("%s (%s) at %s" % [thing.what, thing.where, thing.at])
				break
		var under := _floor(thing.at)
		asked += 1
		if is_nan(under):
			var tall_ray := PhysicsRayQueryParameters3D.create((thing.at as Vector3) + Vector3.UP * 60.0, (thing.at as Vector3) + Vector3.DOWN * 60.0)
			var found := space.intersect_ray(tall_ray)
			off.append("%s at %s: no ground under it (ground_height %.2f, long ray %s)" % [thing.what, thing.at, map.ground_height(thing.at.x, thing.at.z), ("%s at %.2f" % [(found.collider as Node).name, (found.position as Vector3).y]) if not found.is_empty() else "nothing"])
		else:
			var gap := float((thing.at as Vector3).y) - under
			worst = maxf(worst, absf(gap))
			if absf(gap) > 0.06: off.append("%s (%s) at %s: %.3f m" % [thing.what, thing.where, thing.at, gap])
		if not FLAT.has(thing.what): all.append([thing.what, thing.at, thing.along, thing.size])
	for car: Dictionary in life.cars: all.append([car.kind, (car.at as Transform3D).origin, (car.at as Transform3D).basis.x, Vector3(car.size.x, 1.0, car.size.y), car.where])
	_check(inside.is_empty(), "nothing of %d things stands in a building: %d do" % [asked, inside.size()], inside)
	_check(off.is_empty(), "every thing stands on the ground (furthest %.3f m): %d do not" % [worst, off.size()], off)
	for i: int in all.size():
		for j: int in range(i + 1, all.size()):
			if (all[i][1] as Vector3).distance_squared_to(all[j][1]) > 120.0: continue
			# (The two cars of a crash meet on purpose: one is crushed into the other.)
			if all[i].size() > 4 and all[j].size() > 4 and str(all[i][4]) == "crash" and str(all[j][4]) == "crash": continue
			if _over(all[i], all[j]): lap.append("%s and %s at %s" % [all[i][0], all[j][0], all[i][1]])
	_check(lap.is_empty(), "no two of %d things and cars overlap: %d do" % [all.size(), lap.size()], lap)


## Whether two footprints share ground, 3 cm of touching allowed.
func _over(a: Array, b: Array) -> bool:
	var pa := _corners(a[1], a[2], a[3])
	var pb := _corners(b[1], b[2], b[3])
	for axis: Vector3 in [pa[0] - pa[1], pa[1] - pa[2], pb[0] - pb[1], pb[1] - pb[2]]:
		var n := Vector2(axis.x, axis.z).normalized()
		var la := INF
		var ha := -INF
		var lb := INF
		var hb := -INF
		for k: int in 4:
			la = minf(la, n.dot(Vector2(pa[k].x, pa[k].z)))
			ha = maxf(ha, n.dot(Vector2(pa[k].x, pa[k].z)))
			lb = minf(lb, n.dot(Vector2(pb[k].x, pb[k].z)))
			hb = maxf(hb, n.dot(Vector2(pb[k].x, pb[k].z)))
		if la > hb - 0.03 or lb > ha - 0.03: return false
	return true


func _cars() -> void:
	var inside: Array = []
	var off: Array = []
	var worst := 0.0
	var tall: Array = []
	for car: Dictionary in life.cars:
		var spot: Transform3D = car.at
		# (A road block stands where the plan's grey box was. The layer hides that box and takes its
		# collision away, but the world's footprint list still holds it, so it is not a building.)
		for p: Vector3 in ([] if str(car.where) == "road block" else _corners(spot.origin, spot.basis.x, Vector3(car.size.x, 1, car.size.y), 0.95)):
			if map.world.solid_at(p.x, p.z):
				inside.append("%s (%s) at %s" % [car.kind, car.where, spot.origin])
				break
		var wheels: Array = Vehicle.KINDS[car.kind].wheels
		for x: float in [float(wheels[0]), float(wheels[wheels.size() - 1])]:
			for z: float in [-0.65, 0.65]:
				var foot := spot * Vector3(x, 0, z)
				var under := _floor(foot)
				if is_nan(under): continue
				worst = maxf(worst, absf(foot.y - under))
				if absf(foot.y - under) > 0.09: off.append("%s (%s) at %s: %.3f m" % [car.kind, car.where, foot, foot.y - under])
		# Its roof is solid at the height it is drawn at: people climb on these.
		var ray := PhysicsRayQueryParameters3D.create(spot * Vector3(-0.4, 5.0, 0), spot * Vector3(-0.4, 0.2, 0))
		ray.exclude = [map.solids.get_rid()]
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.rid != mine: tall.append("%s at %s: nothing solid" % [car.kind, spot.origin])
	_check(inside.is_empty() and life.cars.size() > 100, "none of %d cars stands in a building: %d do" % [life.cars.size(), inside.size()], inside)
	_check(off.is_empty(), "every car's wheels are on the ground (furthest %.3f m): %d are not" % [worst, off.size()], off)
	_check(tall.is_empty(), "every car can be stood on: %d cannot" % tall.size(), tall)
	for kind: String in life.CAR_SIZE:
		var mesh: ArrayMesh = Vehicle.make(kind).mesh(null, null)
		var top := 0.0
		for solid: Array in Vehicle.solids(kind): top = maxf(top, float((solid[0] as Vector3).y) + float((solid[1] as Vector3).y) * 0.5)
		var drawn := mesh.get_aabb()
		var size: Vector2 = life.CAR_SIZE[kind]
		_check(absf(drawn.end.y - top) < 0.12 and drawn.size.x <= size.x + 0.25, "%s: %d triangles, drawn %.2f long, %.2f wide, %.2f high, solid to %.2f" % [kind, mesh.surface_get_array_index_len(0) / 3, drawn.size.x, drawn.size.z, drawn.end.y, top])
