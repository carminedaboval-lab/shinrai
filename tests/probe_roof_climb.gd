extends SceneTree
## Why the armed player (scripts/player.gd, parkour_enabled) does not get onto roofs in the Map 1
## city. A measurement only: nothing in the game is changed.
##   godot --headless --path . --fixed-fps 60 --script res://tests/probe_roof_climb.gd
##
## The real city is built with its own player (the armed one, parkour on, roof_reach as in play).
## Real roof edges are found near real houses that the world has made FULL: lean-tos and carport
## roofs, one-storey eaves, two-storey eaves from a low roof, the flat tops of low stand-in boxes,
## and a neighbour's roof from a roof. At each the player is put facing the edge and jump is
## pressed as the moves probe does it, standing, walking and sprinting, with forward held in the
## air. After every tick in which the moves helper would try a move, the same decision is worked
## out again here (a copy of try_start, find_ledge and _begin_climb with every refusal named), so
## that each failed attempt says which test refused it and with what numbers.
## Then the roofs themselves: heights, overhangs, pitches, and what a body does standing on one.

const Course := preload("res://tests/player_moves_course.gd")
const PM := preload("res://scripts/parkour/parkour_moves.gd")
const Player := preload("res://scripts/player.gd")
const Blockout := preload("res://scripts/map1/map1_blockout.gd")

var map: Node3D
var world: Node3D
var body: Player
var pk: PM
var started_moves: Array = []
var attempts: Array = []
var by_reason: Dictionary = {}
var by_kind: Dictionary = {}
var eaves_seen: Array = []          # {kind, floors, high, over, ny}
var pitches: Dictionary = {}        # "main 0.45" -> count
var full_near: Array = []           # [within 16 m, FULL among them]
var walk_notes: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _out(text: String) -> void:
	print("ROOF_ ", text)


func _run() -> void:
	var started := Time.get_ticks_msec()
	map = Blockout.new()
	root.add_child(map)
	world = map.get("world")
	body = map.get("player")
	body.test_input_override = true
	pk = body.parkour
	pk.move_started.connect(func(which: String) -> void: started_moves.append(which))
	for i: int in 60: await physics_frame
	_out("setup %d ms, parkour_enabled %s, roof_reach %.1f, floor_max_angle %.1f deg, floor_snap %.2f, stop_on_slope %s, gravity %.2f, jump_velocity %.2f" % [Time.get_ticks_msec() - started, str(body.parkour_enabled), float(world.get("roof_reach")), rad_to_deg(body.floor_max_angle), body.floor_snap_length, str(body.floor_stop_on_slope), body.gravity, body.jump_velocity])
	_capsule_arithmetic()
	_city_stats()
	var centres: Array[Vector3] = []
	var views: Array = map.get("viewpoints")
	for view: Dictionary in views: centres.append(view.at)
	centres.append(map.call("on_ground", 0.0, -424.0, 0.3))
	centres.append(map.call("on_ground", 60.0, 300.0, 0.3))
	centres.append(map.call("on_ground", -120.0, 200.0, 0.3))
	var spots: Array = []
	var used: Dictionary = {}
	var centre_n := 0
	for centre: Vector3 in centres:
		if spots.size() >= 60: break
		var near := _houses_near(centre, 6, used)
		if near.is_empty(): continue
		centre_n += 1
		await _put(centre, true)
		for index: int in near:
			used[index] = true
			var made: Array = await _spots_of(index)
			spots.append_array(made)
		if centre_n <= 3:
			for spot: Dictionary in await _stand_ins_near(centre): spots.append(spot)
	# Steep roofs on purpose: one-storey houses and lean-tos at rise 0.42 or more.
	var steep := _steep_houses(8, used)
	_out("steep one-storey houses picked: %s" % str(steep))
	for index: int in steep:
		var site: Dictionary = world.call("site", index)
		var frame: Transform3D = site.frame
		await _put(frame * Vector3((site.spec.size as Vector2).x * 0.5, 0.0, -5.0) + Vector3.UP * 0.5, true)
		used[index] = true
		var made: Array = await _spots_of(index)
		for spot: Dictionary in made: spot["steep_pick"] = true
		spots.append_array(made)
	_out("spots found: %d" % spots.size())
	for spot: Dictionary in spots:
		await _try_spot(spot)
	await _roof_walks(spots)
	_report()
	Course.let_go()
	quit(0)


# ---- the capsule on a slope, by arithmetic -------------------------------------------------------

## _fits puts a capsule of radius 0.355 with its foot FOOT_GAP + 0.005 over the point. On a plane
## at angle a through that point the lower sphere's middle is (0.03 + 0.355) cos a from it.
func _capsule_arithmetic() -> void:
	var notes: PackedStringArray = []
	for rise: float in [0.05, 0.15, 0.28, 0.30, 0.40, 0.42, 0.45, 0.50, 0.60]:
		var angle := atan(rise)
		var gap := (PM.FOOT_GAP + 0.005 + 0.355) * cos(angle)
		notes.append("rise %.2f (%.1f deg, normal.y %.3f): sphere to plane %.4f m vs radius 0.355 -> %s" % [rise, rad_to_deg(angle), cos(angle), gap, "fits" if gap >= 0.355 else "INTO THE ROOF by %.1f mm" % ((0.355 - gap) * 1000.0)])
	_out("capsule arithmetic: " + " | ".join(notes))


# ---- the whole city, from the plans -------------------------------------------------------------

## Every low open house's plan: its roof pitch, and how high its eaves and lean-to edges stand over
## the ground there (from HouseKit's sizes: ground floor 0.15, storey 2.6, ceiling 2.4, plate 0.10).
func _city_stats() -> void:
	var started := Time.get_ticks_msec()
	var by_pitch: Dictionary = {}
	var eave_1f: Array[float] = []
	var eave_2f: Array[float] = []
	var leans: Array[float] = []
	var lean_pitch: Dictionary = {}
	var steep_1f := 0
	var ones := 0
	var twos := 0
	var count := 0
	for index: int in world.get("candidates"):
		var site: Dictionary = world.call("site", index)
		if not bool(site.ok): continue
		count += 1
		var spec: Dictionary = site.spec
		var frame: Transform3D = site.frame
		var size: Vector2 = spec.size
		var floors := clampi(int(spec.get("floors", 2)), 1, 2)
		if floors == 1: ones += 1
		else: twos += 1
		var roof: Dictionary = spec.get("roof", {})
		var pitch := float(roof.get("pitch", 0.45))
		var o := float(roof.get("eave", 0.45))
		var thick := float(roof.get("thick", 0.14))
		var bucket := "%dF rise %.2f" % [floors, snappedf(pitch, 0.05)]
		by_pitch[bucket] = int(by_pitch.get(bucket, 0)) + 1
		if floors == 1 and pitch >= 0.42: steep_1f += 1
		var inset: Dictionary = spec.get("upper", {}) if floors == 2 else {}
		var rect := Rect2(float(inset.get("left", 0.0)), float(inset.get("front", 0.0)), size.x - float(inset.get("left", 0.0)) - float(inset.get("right", 0.0)), size.y - float(inset.get("front", 0.0)) - float(inset.get("back", 0.0)))
		var along_x := str(roof.get("ridge", "x")) == "x"
		var length := rect.size.x if along_x else rect.size.y
		var span := rect.size.y if along_x else rect.size.x
		if str(roof.get("form", "gable")) != "gable" and length < span: along_x = not along_x
		var top := 0.15 + 2.6 * float(floors - 1) + 2.4 + 0.10 + float(roof.get("wall_extra", 0.0))
		var edge_local := Vector3(rect.position.x + rect.size.x * 0.5, 0.0, rect.position.y - o) if along_x else Vector3(rect.position.x - o, 0.0, rect.position.y + rect.size.y * 0.5)
		var edge := frame * edge_local
		var ground: float = map.call("ground_height", edge.x, edge.z)
		var high := frame.origin.y + top - o * pitch + thick - ground
		if floors == 1: eave_1f.append(high)
		else: eave_2f.append(high)
		for lean: Dictionary in spec.get("lean_tos", []):
			var a: Vector2 = lean.a
			var b: Vector2 = lean.b
			var inward: Vector2 = lean.inward
			var low := (a + b) * 0.5 - inward * float(lean.get("eave", 0.0))
			var at := frame * Vector3(low.x, 0.0, low.y)
			var lg: float = map.call("ground_height", at.x, at.z)
			var lp := float(lean.get("pitch", 0.0))
			leans.append(frame.origin.y + float(lean.y) - float(lean.get("eave", 0.0)) * lp + float(lean.get("thick", thick)) - lg)
			var lk := "rise %.2f" % snappedf(lp, 0.02)
			lean_pitch[lk] = int(lean_pitch.get(lk, 0)) + 1
	_out("CITY %d houses with plans (%d one-storey, %d two-storey) in %d ms" % [count, ones, twos, Time.get_ticks_msec() - started])
	_out("CITY roof rise by floors: %s; one-storey at rise >= 0.42 (the capsule check fails from 0.42): %d of %d" % [str(by_pitch), steep_1f, ones])
	for pair: Array in [["one-storey main eave top over the ground", eave_1f], ["two-storey main eave top over the ground", eave_2f], ["lean-to low edge top over the ground", leans]]:
		var hs: Array[float] = pair[1]
		if hs.is_empty(): continue
		hs.sort()
		var under_26 := 0
		var under_29 := 0
		var under_272 := 0
		for h: float in hs:
			if h <= 2.60: under_26 += 1
			if h <= 2.90: under_29 += 1
			if h <= 2.72: under_272 += 1
		_out("CITY %s: n=%d, p10 %.2f, median %.2f, p90 %.2f, min %.2f, max %.2f; within standing reach 2.60: %d, within a jump's catch (<= 2.72): %d, within running reach 2.90: %d" % [pair[0], hs.size(), hs[hs.size() / 10], hs[hs.size() / 2], hs[hs.size() * 9 / 10], hs[0], hs[-1], under_26, under_272, under_29])
	_out("CITY lean-to rise: %s" % str(lean_pitch))


func _steep_houses(count: int, used: Dictionary) -> Array[int]:
	var picked: Array[int] = []
	var leaned: Array[int] = []
	for index: int in world.get("candidates"):
		if used.has(index): continue
		var site: Dictionary = world.call("site", index)
		if not bool(site.ok): continue
		var spec: Dictionary = site.spec
		var pitch := float((spec.get("roof", {}) as Dictionary).get("pitch", 0.45))
		if int(spec.get("floors", 2)) == 1 and pitch >= 0.45 and picked.size() < count: picked.append(index)
		var steep_lean := false
		for lean: Dictionary in spec.get("lean_tos", []):
			if float(lean.get("pitch", 0.0)) >= 0.40: steep_lean = true
		if steep_lean and leaned.size() < 3: leaned.append(index)
		if picked.size() >= count and leaned.size() >= 3: break
	picked.append_array(leaned)
	return picked


# ---- finding places ---------------------------------------------------------------------------

func _houses_near(centre: Vector3, count: int, used: Dictionary) -> Array[int]:
	var found: Array[Vector2] = []
	var boxes: Array = map.get("data").boxes
	for index: int in world.get("candidates"):
		var box: Array = boxes[index]
		var gap := Vector2(float(box[0]) - centre.x, float(box[2]) - centre.z).length()
		if gap < 90.0 and not used.has(index): found.append(Vector2(gap, index))
	found.sort()
	var picked: Array[int] = []
	var ones := 0
	var twos := 0
	for entry: Vector2 in found:
		if picked.size() >= count: break
		var site: Dictionary = world.call("site", int(entry.y))
		if not bool(site.ok): continue
		var floors := int((site.spec as Dictionary).get("floors", 2))
		# A mix: about half one-storey where there are any.
		if floors == 1 and ones >= count / 2 + 1: continue
		if floors == 2 and twos >= count / 2 + 1: continue
		if floors == 1: ones += 1
		else: twos += 1
		picked.append(int(entry.y))
	return picked


func _put(at: Vector3, cut: bool) -> void:
	Course.let_go()
	pk.reset(body)
	body.reset_survival()
	body.global_position = at
	body.velocity = Vector3.ZERO
	if cut:
		world.call("cut")
		await physics_frame
		var waited := 0
		while bool(world.get("covered")) and waited < 2400:
			await physics_frame
			waited += 1
	for i: int in 6: await physics_frame


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 3, [body.get_rid()])
	return body.get_world_3d().direct_space_state.intersect_ray(query)


func _house_of(what: Object) -> int:
	var node := what as Node
	for step: int in 4:
		if node == null: return -1
		if node.has_meta("map1_house"): return int(node.get_meta("map1_house"))
		node = node.get_parent()
	return -1


func _what(what: Object) -> String:
	if what == null: return "nothing"
	var node := what as Node
	if node == null: return str(what)
	var house := _house_of(what)
	if house >= 0: return "house %d %s" % [house, String(node.name)]
	return "%s/%s" % [String(node.get_parent().name) if node.get_parent() != null else "", String(node.name)]


func _ground(x: float, z: float, above: float) -> Dictionary:
	return _ray(Vector3(x, above, z), Vector3(x, above - 12.0, z))


## Walking in from `outside` along -out: the first thing of house `index` (any thing if -1) that
## stands higher than `least` over `base_y`. Its top, its normal, how far in it was.
func _edge_scan(outside: Vector3, out: Vector3, base_y: float, index: int, least: float, deepest: float, ceiling: float = 9.0) -> Dictionary:
	var s := 0.0
	while s < deepest:
		var q := outside - out * s
		var hit := _ray(Vector3(q.x, base_y + ceiling, q.z), Vector3(q.x, base_y + least, q.z))
		if not hit.is_empty() and (index < 0 or _house_of(hit.collider) == index):
			return {"top": hit.position, "normal": hit.normal, "in": s, "collider": hit.collider}
		s += 0.02
	return {}


## How far the face under an edge is set back from it (the overhang), at `drop` below its top.
func _overhang(edge: Vector3, out: Vector3, drop: float) -> float:
	var from := edge + out * 0.3 + Vector3.DOWN * drop
	var hit := _ray(from, from - out * 3.0)
	if hit.is_empty(): return INF
	return (from - (hit.position as Vector3)).dot(out) - 0.3


func _wait_full(index: int) -> bool:
	for i: int in 400:
		if int(world.call("level_of", index)) == 2: return true
		await physics_frame
	return false


func _spots_of(index: int) -> Array:
	var made: Array = []
	var site: Dictionary = world.call("site", index)
	var spec: Dictionary = site.spec
	var frame: Transform3D = site.frame
	var size: Vector2 = spec.size
	var floors := int(spec.get("floors", 2))
	var roof: Dictionary = spec.get("roof", {})
	var key := "main %.2f %s" % [float(roof.get("pitch", 0.45)), str(roof.get("form", "gable"))]
	pitches[key] = int(pitches.get(key, 0)) + 1
	# Stand by the house so the world makes it the full house.
	var front := frame * Vector3(size.x * 0.5, 0.0, -4.0)
	await _put(Vector3(front.x, frame.origin.y + 1.0, front.z), false)
	var g := _ground(front.x, front.z, frame.origin.y + 3.0)
	if not g.is_empty(): body.global_position = (g.position as Vector3) + Vector3.UP * 0.05
	var ok: bool = await _wait_full(index)
	# How many houses are within roof_reach of the feet, and how many of them are FULL.
	var within := 0
	var fulls := 0
	for other: int in world.get("candidates"):
		if float(world.call("outline_gap", other, body.global_position)) <= float(world.get("roof_reach")):
			within += 1
			if int(world.call("level_of", other)) == 2: fulls += 1
	full_near.append([within, fulls])
	if not ok:
		_out("house %d never became FULL (level %d); its roof is the grey box's top" % [index, int(world.call("level_of", index))])
		made.append({"kind": "(not FULL) house", "index": index, "skip": true})
		return made
	var turn := frame.basis.orthonormalized()
	# Every lean-to the plan has: its low edge.
	for lean: Dictionary in spec.get("lean_tos", []):
		var a: Vector2 = lean.a
		var b: Vector2 = lean.b
		var inward: Vector2 = lean.inward
		var mid := (a + b) * 0.5 - inward * float(lean.get("eave", 0.0))
		var out := turn * Vector3(-inward.x, 0.0, -inward.y)
		out.y = 0.0
		out = out.normalized()
		var low := frame * Vector3(mid.x, float(lean.y), mid.y)
		var sort := "lean-to"
		if a.y < -0.2 and is_equal_approx(absf(b.x - a.x), 5.0): sort = "carport roof"
		elif float(lean.get("pitch", 0.0)) <= 0.16: sort = "awning/canopy lean-to"
		var spot := _spot_at(index, sort, low + out * 2.5, out, floors, low.y)
		if not spot.is_empty():
			spot["pitch"] = float(lean.get("pitch", 0.0))
			made.append(spot)
			key = "lean %.2f" % float(lean.get("pitch", 0.0))
			pitches[key] = int(pitches.get(key, 0)) + 1
	# The four walls: what edge is first met coming in from outside, at a third and the middle.
	for side: Array in [[Vector3(size.x * 0.5, 0, 0), Vector3(0, 0, -1)], [Vector3(size.x * 0.5, 0, size.y), Vector3(0, 0, 1)], [Vector3(0, 0, size.y * 0.5), Vector3(-1, 0, 0)], [Vector3(size.x, 0, size.y * 0.5), Vector3(1, 0, 0)]]:
		var wall := frame * (side[0] as Vector3)
		var out := turn * (side[1] as Vector3)
		out.y = 0.0
		out = out.normalized()
		var spot := _spot_at(index, "eave", wall + out * 3.0, out, floors, frame.origin.y)
		if spot.is_empty(): continue
		spot["pitch"] = float(roof.get("pitch", 0.45))
		var high: float = spot.high
		if high < 3.3: spot.kind = "one-storey eave" if floors == 1 and high > 2.3 else "low roof (porch/lean-to) %s" % ("1F" if floors == 1 else "2F")
		else: spot.kind = "eave out of reach from the ground (%dF, %.1f m)" % [floors, high]
		if absf(float((spot.normal as Vector3).y)) > 0.995: spot.kind = "flat edge (gable wall top / balcony / sill) %dF" % floors
		made.append(spot)
		# A two-storey house with a low roof under the upper eave: from that roof, the upper eave.
		if floors == 2 and high < 3.3 and (spot.normal as Vector3).y > 0.6:
			var on := _upper_from_low(index, spot, out)
			if not on.is_empty(): made.append(on)
	# A neighbour's roof, from this roof.
	if floors == 1:
		var hop := _neighbour_hop(index, frame, size, turn)
		if not hop.is_empty(): made.append(hop)
	return made


## A spot facing the first edge of house `index` found coming in from `outside`.
func _spot_at(index: int, kind: String, outside: Vector3, out: Vector3, floors: int, near_y: float, least: float = 2.0) -> Dictionary:
	var g := _ground(outside.x, outside.z, near_y + 2.0)
	if g.is_empty(): return {}
	var base_y: float = (g.position as Vector3).y
	# (Above garden-wall height, so a wall in front is not taken for the roof.)
	var found := _edge_scan(outside, out, base_y, index, least, 4.0)
	if found.is_empty(): return {}
	var edge: Vector3 = found.top
	# The ground right in front of the edge.
	var stand := edge + out * 0.75
	var under := _ray(Vector3(stand.x, edge.y - 0.3, stand.z), Vector3(stand.x, edge.y - 8.0, stand.z))
	if under.is_empty(): return {}
	var ground_y: float = (under.position as Vector3).y
	var record := {"kind": kind, "index": index, "edge": edge, "out": out, "ground": ground_y, "high": edge.y - ground_y, "normal": found.normal, "over": _overhang(edge, out, 0.45), "floors": floors, "collider": _what(found.collider)}
	eaves_seen.append({"kind": kind, "floors": floors, "high": edge.y - ground_y, "over": record.over, "ny": (found.normal as Vector3).y})
	return record


## Standing on a low roof of a two-storey house, facing the wall: the upper eave over it.
func _upper_from_low(index: int, low: Dictionary, out: Vector3) -> Dictionary:
	var edge: Vector3 = low.edge
	# Onto the low roof, as far in as it goes before the wall, minus a body.
	var wall := _ray(edge + Vector3.UP * 0.6 + out * 0.2, edge + Vector3.UP * 0.6 - out * 4.0)
	if wall.is_empty(): return {}
	var gap := (edge + Vector3.UP * 0.6 + out * 0.2 - (wall.position as Vector3)).dot(out) - 0.2
	if gap < 0.9: return {}
	var at := edge - out * (gap - 0.8)
	var top := _ray(Vector3(at.x, edge.y + 1.5, at.z), Vector3(at.x, edge.y - 0.5, at.z))
	if top.is_empty(): return {}
	var floor_y: float = (top.position as Vector3).y
	var found := _edge_scan(at + out * 0.0, out, floor_y, index, 1.3, 1.6, 4.5)
	var up_edge := Vector3.INF
	if not found.is_empty(): up_edge = found.top
	else:
		# The upper eave may overhang the low roof all the way: look straight up instead.
		var sky := _ray(Vector3(at.x, floor_y + 0.3, at.z), Vector3(at.x, floor_y + 4.5, at.z))
		if sky.is_empty(): return {}
		found = _edge_scan(at + out * 1.6, out, floor_y, index, 1.3, 3.2, 4.5)
		if found.is_empty(): return {}
		up_edge = found.top
	var record := {"kind": "two-storey eave from a low roof", "index": index, "edge": up_edge, "out": out, "ground": floor_y, "high": up_edge.y - floor_y, "normal": found.normal, "over": _overhang(up_edge, out, 0.45), "floors": 2, "collider": _what(found.collider), "on_roof": true, "stand_at": Vector3(at.x, floor_y, at.z)}
	eaves_seen.append({"kind": record.kind, "floors": 2, "high": record.high, "over": record.over, "ny": (found.normal as Vector3).y})
	return record


## From the roof of a one-storey house, a neighbour's roof across a gap.
func _neighbour_hop(index: int, frame: Transform3D, size: Vector2, turn: Basis) -> Dictionary:
	for side: Array in [[Vector3(size.x * 0.5, 0, 0), Vector3(0, 0, -1)], [Vector3(size.x * 0.5, 0, size.y), Vector3(0, 0, 1)], [Vector3(0, 0, size.y * 0.5), Vector3(-1, 0, 0)], [Vector3(size.x, 0, size.y * 0.5), Vector3(1, 0, 0)]]:
		var wall := frame * (side[0] as Vector3)
		var out := turn * (side[1] as Vector3)
		out.y = 0.0
		out = out.normalized()
		var own := _edge_scan(wall + out * 2.0, out, frame.origin.y, index, 1.5, 3.0)
		if own.is_empty(): continue
		var edge: Vector3 = own.top
		if (own.normal as Vector3).y > 0.995 or (own.normal as Vector3).y < 0.6: continue
		# Something of another house within 4 m past the edge, about as high.
		var s := 0.3
		while s < 4.0:
			var q := edge + out * s
			var hit := _ray(Vector3(q.x, edge.y + 2.5, q.z), Vector3(q.x, edge.y - 1.5, q.z))
			if not hit.is_empty():
				var other := _house_of(hit.collider)
				if other >= 0 and other != index:
					var back := edge - out * 1.4
					var on := _ray(Vector3(back.x, edge.y + 2.0, back.z), Vector3(back.x, edge.y - 0.5, back.z))
					if on.is_empty(): return {}
					var far_out := -out
					var record := {"kind": "neighbour roof from a roof (gap %.1f m)" % s, "index": other, "edge": hit.position, "out": far_out, "ground": (on.position as Vector3).y, "high": (hit.position as Vector3).y - (on.position as Vector3).y, "normal": hit.normal, "over": 0.0, "floors": 1, "collider": _what(hit.collider), "on_roof": true, "stand_at": on.position, "hop_edge": edge, "hop_out": out, "gap": s}
					return record
			s += 0.05
	return {}


## The flat tops of low stand-in boxes (blockout buildings that are not houses).
func _stand_ins_near(centre: Vector3) -> Array:
	var made: Array = []
	var boxes: Array = map.get("data").boxes
	var houses: Dictionary = {}
	for index: int in world.get("candidates"): houses[index] = true
	var found: Array[Vector2] = []
	for index: int in boxes.size():
		if houses.has(index): continue
		var box: Array = boxes[index]
		if float(box[4]) < 1.8 or float(box[4]) > 4.5: continue
		var gap := Vector2(float(box[0]) - centre.x, float(box[2]) - centre.z).length()
		if gap < 120.0: found.append(Vector2(gap, index))
	found.sort()
	for entry: Vector2 in found:
		if made.size() >= 3: break
		var box: Array = boxes[int(entry.y)]
		var turn := Basis(Vector3.UP, deg_to_rad(float(box[6]) if box.size() > 6 else 0.0))
		var out := turn * Vector3(0, 0, -1)
		var wall := Vector3(float(box[0]), float(box[1]), float(box[2])) + out * float(box[5]) * 0.5
		await _put(wall + out * 4.0 + Vector3.UP * 2.0, false)
		var spot := _spot_at(-1, "stand-in box top (box %d, %.1f m tall)" % [int(entry.y), float(box[4])], wall + out * 2.5, out, 1, float(box[1]), 1.5)
		if spot.is_empty() or absf(float((spot.edge as Vector3).y) - (float(box[1]) + float(box[4]))) > 0.6: continue
		made.append(spot)
	return made


# ---- the attempts ---------------------------------------------------------------------------

func _face(way: Vector3) -> void:
	body.rotation = Vector3(0.0, atan2(-way.x, -way.z), 0.0)
	body.head.rotation = Vector3.ZERO


func _try_spot(spot: Dictionary) -> void:
	if spot.get("skip", false):
		_tally(spot, "", {"why": "house not FULL: only the grey box is solid", "stage": 2})
		return
	var out: Vector3 = spot.out
	var edge: Vector3 = spot.edge
	# Keep the house FULL: stand near it first.
	var variants: Array = [["stand, no W", 0.75, false, false, -1.0], ["stand, W held", 0.75, true, false, 0.2], ["walk-up", 3.0, true, false, 1.0], ["sprint-up", 6.5, true, true, 1.5], ["against the wall under it, W held", 0.9, true, false, -2.0]]
	if spot.get("on_roof", false):
		variants = [["stand, no W", 0.75, false, false, -1.0], ["stand, W held", 0.75, true, false, 0.2], ["walk-up", 1.8, true, false, 0.9]]
		if String(spot.kind).begins_with("neighbour"): variants = [["sprint across", 0.0, true, true, 0.0], ["walk across", 0.0, true, false, 0.0]]
	for v: Array in variants:
		var start: Vector3
		var face_way := -out
		if String(spot.kind).begins_with("neighbour"):
			start = spot.stand_at
			face_way = spot.hop_out
		else:
			start = edge + out * float(v[1])
			var floor_hit := _ray(Vector3(start.x, float(spot.ground) + 1.2, start.z), Vector3(start.x, float(spot.ground) - 2.0, start.z))
			if floor_hit.is_empty() or absf(float((floor_hit.position as Vector3).y) - float(spot.ground)) > 0.6:
				_tally(spot, String(v[0]), {"why": "(no floor for this start: skipped)", "stage": -1, "skipped": true})
				continue
			start = (floor_hit.position as Vector3)
		await _put(start + Vector3.UP * 0.05, false)
		_face(face_way)
		for i: int in 6: await physics_frame
		if not body.is_on_floor() or not body._standing_capsule_clear(body.global_position):
			_tally(spot, String(v[0]), {"why": "(start not standable: skipped) on_floor %s" % str(body.is_on_floor()), "stage": -1, "skipped": true})
			continue
		await _attempt(spot, v)


func _attempt(spot: Dictionary, v: Array) -> void:
	var out: Vector3 = spot.out
	var edge: Vector3 = spot.edge
	var hop := String(spot.kind).begins_with("neighbour")
	var hold_w: bool = v[2]
	var sprint: bool = v[3]
	var press_gap: float = v[4]
	started_moves.clear()
	var tiles_before := pk.tiles_knocked
	var t := 0.0
	var tapped := -1.0
	var diags: Array = []
	var ended_move := false
	var after_move := 0.0
	var top_feet := -INF
	while t < 3.0:
		var gap: float = (body.global_position - edge).dot(out)
		if hop: gap = ((spot.hop_edge as Vector3) - body.global_position).dot(spot.hop_out as Vector3)
		var press := false
		if tapped < 0.0:
			if press_gap < -1.5:
				if t >= 1.0: press = true
			elif press_gap < 0.0 and t >= 0.15: press = true
			elif press_gap >= 0.0 and not hop and gap < press_gap and t > 0.12: press = true
			elif hop and gap < 0.35 and t > 0.12: press = true
		if tapped < 0.0 and t >= 1.6: press = true
		if press: tapped = t
		var wish := Vector3.ZERO
		if hold_w and t > 0.05 and t < 2.6: wish = -body.global_transform.basis.z
		wish.y = 0.0
		Course.key(KEY_W, hold_w and t > 0.05 and t < 2.6)
		Course.key(KEY_SHIFT, sprint and t > 0.05 and t < 2.6)
		Course.key(KEY_SPACE, tapped >= 0.0 and t - tapped < 0.08)
		Input.flush_buffered_events()
		# The press is taken in the coming tick, before the body moves: ask now what it will find.
		if press and body.is_on_floor() and not pk.busy():
			var d0 := _diagnose(wish, true)
			d0["t"] = 0.0
			d0["grounded"] = true
			diags.append(d0)
		await physics_frame
		t += 1.0 / 60.0
		top_feet = maxf(top_feet, body.global_position.y)
		if pk.busy():
			continue
		if _has_climb():
			after_move += 1.0 / 60.0
			if after_move > 0.5: break
			continue
		if tapped < 0.0: continue
		var grounded := body.is_on_floor()
		if not grounded and pk._asked_in_air:
			var d := _diagnose(wish, pk._buffer > 0.0)
			d["t"] = t - tapped
			d["grounded"] = false
			diags.append(d)
		if grounded and t - tapped > 1.0: break
	Course.let_go()
	var climbs: Array = []
	for m: String in started_moves:
		if not m.contains("jump") and not m.contains("landing"): climbs.append(m)
	var feet := body.global_position
	var on_top := body.is_on_floor() and feet.y > edge.y - 0.25
	var verdict := {}
	if not climbs.is_empty():
		verdict = {"why": "CLIMBED (%s), %s" % [",".join(climbs), "standing on top" if on_top else "ended %.2f m below the edge top" % (edge.y - feet.y)], "stage": 10}
	elif on_top:
		verdict = {"why": "ON TOP by a plain jump", "stage": 10}
	else:
		verdict = _worst(diags)
	verdict["tiles"] = pk.tiles_knocked - tiles_before
	_tally(spot, String(v[0]), verdict, diags)


func _has_climb() -> bool:
	for m: String in started_moves:
		if not m.contains("jump") and not m.contains("landing"): return true
	return false


## The furthest any test got in an attempt, and the refusal there.
func _worst(diags: Array) -> Dictionary:
	if diags.is_empty(): return {"why": "no tick where a move was tried (press never counted)", "stage": 0}
	var best: Dictionary = diags[0]
	var counts: Dictionary = {}
	for d: Dictionary in diags:
		counts[d.why] = int(counts.get(d.why, 0)) + 1
	for d: Dictionary in diags:
		if int(d.stage) > int(best.stage) or (int(d.stage) == int(best.stage) and int(counts[d.why]) > int(counts[best.why])): best = d
	var copy := best.duplicate()
	copy["seen"] = counts
	return copy


func _tally(spot: Dictionary, variant: String, verdict: Dictionary, diags: Array = []) -> void:
	var kind := String(spot.kind)
	var short := kind
	if kind.begins_with("eave out of reach"): short = "eave out of reach from the ground"
	elif kind.begins_with("neighbour"): short = "neighbour roof from a roof"
	elif kind.begins_with("stand-in"): short = "stand-in box top"
	elif kind.begins_with("flat edge"): short = "flat edge (gable top / balcony / sill)"
	var why := String(verdict.why)
	if not verdict.get("skipped", false):
		by_reason[why] = int(by_reason.get(why, 0)) + 1
		if not by_kind.has(short): by_kind[short] = {}
		(by_kind[short] as Dictionary)[why] = int((by_kind[short] as Dictionary).get(why, 0)) + 1
	var extra := ""
	for k: String in ["high", "reach", "detail"]:
		if verdict.has(k): extra += " %s=%s" % [k, str(verdict[k]) if not (verdict[k] is float) else "%.3f" % float(verdict[k])]
	var spot_note := ""
	if spot.has("high"): spot_note = "edge %.2f m over the feet, normal.y %.3f, overhang %.2f, pitch %.2f, %s" % [float(spot.high), float((spot.normal as Vector3).y), float(spot.over), float(spot.get("pitch", -1.0)), String(spot.get("collider", ""))]
	_out("ATTEMPT [%s] house %d, %s | %s -> %s%s%s" % [kind, int(spot.get("index", -1)), variant, spot_note, why, extra, (" | seen " + str(verdict.seen)) if verdict.has("seen") else ""])


# ---- the copy of the decision, with every refusal named ----------------------------------------

func _why(text: String, stage: int, more: Dictionary = {}) -> Dictionary:
	var made := {"why": text, "stage": stage}
	made.merge(more)
	return made


func _diagnose(wish: Vector3, asked: bool) -> Dictionary:
	var p := body
	if pk.busy(): return _why("busy", 0)
	if not pk._hands_free(p): return _why("try_start:339 hands not free", 0)
	if p.crouching: return _why("try_start:339 crouching", 0)
	if p.stun_remaining > 0.0: return _why("try_start:339 stunned", 0)
	if asked and p._jump_recovery > 0.0: return _why("try_start:340 jump recovery", 0)
	var grounded := p.is_on_floor()
	if grounded and not asked: return _why("try_start:342 grounded, no press", 0)
	var forward := Vector3(wish.x, 0.0, wish.z)
	if forward.length_squared() < 0.01:
		if not asked: return _why("try_start:345 no forward and no press", 0)
		forward = -p.global_transform.basis.z
		forward.y = 0.0
	forward = forward.normalized()
	if not grounded:
		if pk._air_time < 0.10: return _why("try_start:350 air time under 0.10 s", 0)
		if p.velocity.y > 2.8: return _why("try_start:350 still rising (vy > 2.8)", 0)
		if p.velocity.y < -12.0: return _why("try_start:350 falling too fast", 0)
		if not asked and forward.dot(-p.global_transform.basis.z) < 0.3: return _why("try_start:352 forward not where he looks", 0)
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	var reach := PM.CATCH_HIGH if not grounded else (PM.CLIMB_HIGH if speed >= PM.RUN_PACE - 0.6 else PM.CLIMB_STANDING)
	var ledge := _find(forward, reach, grounded)
	if ledge.has("why"): return ledge
	var high: float = ledge.high
	var wanted := asked or pk._asked_in_air
	if not grounded and high < 0.9 and not wanted: return _why("try_start:359 low and not wanted", 1)
	if high <= PM.VAULT_HIGH:
		var beyond: Dictionary = pk._beyond(p, forward, ledge)
		if not beyond.is_empty() and (speed > 1.0 or wish.length_squared() > 0.01): return _why("vault branch at %.2f m (not copied)" % high, 3, {"high": high})
		if not grounded and high < 0.5: return _why("try_start:364 low catch refused", 3)
		return _why("step-up branch at %.2f m (not copied)" % high, 3, {"high": high})
	return _climb(forward, ledge, speed, grounded, wish.length_squared() > 0.01)


func _find(forward: Vector3, reach: float, grounded: bool) -> Dictionary:
	var p := body
	var feet := p.global_position
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	var far := 1.0 + clampf((speed - 2.0) * 0.31, 0.0, 1.45)
	if not grounded: far = 0.95
	var ahead := 0.30
	var low := 0
	var steep := 0
	var steepest := 1.0
	while ahead < far:
		ahead += 0.045
		var over := feet + forward * ahead
		var hit: Dictionary = pk._ray(p, over + Vector3.UP * (reach + 0.25), over + Vector3.UP * 0.25)
		if hit.is_empty(): continue
		var top: Vector3 = hit.position
		var high := top.y - feet.y
		if high < PM.LOWEST:
			low += 1
			continue
		if high > reach + 0.001: return _why("find_ledge:386 top above reach", 2, {"high": high, "reach": reach, "detail": "%s at %.2f m ahead" % [_what(hit.collider), ahead]})
		if (hit.normal as Vector3).y < PM.WALKABLE:
			steep += 1
			steepest = minf(steepest, (hit.normal as Vector3).y)
			continue
		if pk._not_for_hands(hit.collider, high): return _why("find_ledge:388 _not_for_hands", 3, {"high": high, "detail": _what(hit.collider)})
		var level := feet + Vector3.UP * (high + 0.16)
		var block: Dictionary = pk._ray(p, level, level + forward * (ahead + 0.12))
		if not block.is_empty(): return _why("find_ledge:391 something just over the top level (eave/overhead)", 3, {"high": high, "reach": reach, "detail": "%s hit %.2f m out, edge %.2f m out" % [_what(block.collider), (block.position as Vector3 - level).length(), ahead]})
		var under := feet + Vector3.UP * (high - 0.07)
		var face: Dictionary = pk._ray(p, under, under + forward * (ahead + 0.1))
		var lip := ahead - 0.05
		var into := forward
		if not face.is_empty():
			lip = (face.position as Vector3 - under).length()
			var out: Vector3 = face.normal
			out.y = 0.0
			if out.length_squared() > 0.1 and -out.normalized().dot(forward) > 0.55: into = -out.normalized()
			elif out.length_squared() > 0.1: return _why("find_ledge:401 face too oblique", 3, {"high": high, "detail": "face normal %v" % face.normal})
		if grounded and lip > 0.9:
			for share: float in [0.35, 0.6, 0.85]:
				var step := feet + forward * lip * share
				if pk._ray(p, step + Vector3.UP * 0.4, step + Vector3.DOWN * 0.5).is_empty(): return _why("find_ledge:406 no ground on the run-in", 3, {"high": high})
		return {"top": top, "high": high, "lip": maxf(lip, 0.05), "into": into, "ahead": ahead, "collider": hit.collider}
	if steep > 0: return _why("find_ledge:387 only tops steeper than WALKABLE (0.64) in range", 2, {"reach": reach, "detail": "steepest normal.y %.3f" % steepest})
	return _why("find_ledge: nothing above 0.36 m within %.2f m ahead (under reach %.2f)" % [far, reach], 1, {"reach": reach})


func _climb(forward: Vector3, ledge: Dictionary, speed: float, grounded: bool, pushing: bool) -> Dictionary:
	var p := body
	var high: float = ledge.high
	var info := {"high": high}
	if p.stamina < PM.COST_CLIMB: return _why("_begin_climb:598 stamina", 4, info)
	var start := p.global_position
	var into: Vector3 = ledge.into
	var top_y: float = (ledge.top as Vector3).y
	var lip: Vector3 = start + forward * float(ledge.lip)
	var face: Vector3 = pk._face_point(start, lip, into)
	var which := "climb-up"
	if not grounded: which = "ledge catch"
	elif speed >= PM.RUN_PACE - 0.6 and high > PM.WALL_RUN_FROM: which = "wall run"
	var e: Dictionary = pk._edge(p, lip, into, top_y, 1.0)
	if not (bool(e.left.held) or bool(e.right.held)): return _why("_begin_climb:609 _hand_hold found no hold (%s)" % which, 4, info)
	var hang_y := maxf(start.y, top_y - (PM.EYE_STAND + 0.17))
	if not grounded: hang_y = top_y - (PM.EYE_STAND + 0.17)
	var run_in := Vector2(face.x - start.x, face.z - start.z).length()
	var keys: Array = [{"at": start, "t": 0.0}]
	var t := 0.0
	if grounded and run_in > 0.95:
		var off_at := start.lerp(Vector3(face.x, start.y, face.z), 1.0 - 0.80 / run_in)
		var under: Dictionary = pk._ray(p, off_at + Vector3.UP * 0.45, off_at + Vector3.DOWN * 0.45)
		if not under.is_empty(): off_at.y = maxf((under.position as Vector3).y, start.y) + 0.01
		t = (run_in - 0.80) / maxf(speed, 2.5)
		keys.append({"at": off_at, "t": t})
		run_in = 0.80
	if which == "wall run":
		t += maxf(run_in / maxf(speed * 0.85, 3.0), 0.10)
		keys.append({"at": Vector3(face.x, minf(start.y + 0.42, hang_y), face.z), "t": t})
		t += maxf((hang_y - start.y - 0.42) / 3.6, 0.10)
	elif which == "ledge catch":
		t += clampf(Vector2(run_in, hang_y - start.y).length() / 4.5, 0.10, 0.26)
	else:
		t += maxf(maxf(run_in / 3.4, (hang_y - start.y) / 3.1), 0.17)
	var hands_at := t
	keys.append({"at": Vector3(face.x, hang_y, face.z), "t": t})
	var hang_key := keys.size() - 1
	t += 0.10 if which == "wall run" else (0.18 if which == "ledge catch" else 0.07)
	keys.append({"at": Vector3(face.x, hang_y, face.z), "t": t})
	var pull_at := t
	var chest_y := maxf(hang_y, top_y - 1.12)
	t += maxf((chest_y - hang_y) / 1.75, 0.12)
	keys.append({"at": Vector3(face.x, chest_y, face.z), "t": t})
	var turn_at := t
	var up := Vector3(face.x, top_y + PM.CLEAR, face.z)
	t += 0.36
	keys.append({"at": up, "t": t})
	var up_at := t
	var on_top: Vector3 = pk._standing_place(p, lip, into, top_y)
	var over := {}
	if pushing:
		over = pk._beyond(p, into, {"top": ledge.top, "lip": pk._flat_gap(start, lip, into)})
		if not over.is_empty() and float(over.through) > 0.42: over = {}
	var exit := Vector3.ZERO
	var over_at := t
	var end_low := false
	if not over.is_empty():
		var far := up + into * (float(over.through) + PM.STAND_OFF * 2.0)
		t += 0.34
		over_at = t
		keys.append({"at": far, "t": t})
		var below: Dictionary = pk._ray(p, far, far + Vector3.DOWN * 1.3)
		var land := far + Vector3.DOWN * 0.8
		if not below.is_empty(): land.y = (below.position as Vector3).y + 0.012
		t += maxf((far.y - land.y) / 4.2, 0.10)
		keys.append({"at": land, "t": t})
		exit = into * 1.6 + (Vector3.DOWN * 3.6 if below.is_empty() else Vector3.ZERO)
		if not pk._path_clear(p, keys, PM.STAND_HIGH, PM.LOW_HIGH, hang_key):
			over = {}
			keys.resize(keys.size() - 2)
			t = up_at
	if over.is_empty():
		if on_top == Vector3.INF: return _why("_begin_climb:675 no standing place (_standing_place:1113 found no top with normal.y >= 0.64)", 5, info)
		var stand_ok := pk._fits(p, on_top, PM.STAND_HIGH)
		var low_ok := pk._fits(p, on_top, PM.LOW_HIGH)
		if not (stand_ok or low_ok):
			var n := _ray(on_top + Vector3.UP * 0.2, on_top + Vector3.DOWN * 0.2)
			var ny: float = (n.normal as Vector3).y if not n.is_empty() else -1.0
			var lift := -1.0
			for up_by: float in [0.005, 0.01, 0.02, 0.03, 0.05, 0.08, 0.12]:
				if pk._fits(p, on_top + Vector3.UP * up_by, PM.STAND_HIGH):
					lift = up_by
					break
			var what := _blocker(on_top, PM.LOW_HIGH)
			return _why("_begin_climb:675 _fits:1156 refused the standing place (capsule into the roof)", 6, {"high": high, "detail": "top normal.y %.3f, place %.2f m in, fits if lifted %.3f m, overlaps %s" % [ny, (on_top - lip).dot(into), lift, what]})
		end_low = not stand_ok
		t += 0.24
		over_at = t
		keys.append({"at": Vector3(on_top.x, maxf(up.y, on_top.y + 0.012), on_top.z), "t": t})
		t += 0.20
		keys.append({"at": on_top + Vector3.UP * 0.012, "t": t})
		exit = into * (1.4 if pushing else 0.2)
		if not pk._path_clear(p, keys, PM.STAND_HIGH, PM.LOW_HIGH, hang_key):
			var bad := -1
			for n: int in range(1, keys.size()):
				if not pk._clear(p, keys[n - 1].at, keys[n].at, PM.STAND_HIGH if n <= hang_key else PM.LOW_HIGH):
					bad = n
					break
			var piece := "piece %d of %d (%s)" % [bad, keys.size() - 1, ["", "run-in/hands", "hang", "pull", "chest->top", "over the top", "down onto the place", "", ""][clampi(bad - (1 if keys.size() > 7 else 0), 0, 8)]]
			var at_from: Vector3 = keys[maxi(bad - 1, 0)].at
			var at_to: Vector3 = keys[maxi(bad, 0)].at
			return _why("_begin_climb:683 _path_clear:1168 a piece of the path is blocked", 7, {"high": high, "detail": "%s from %.2f to %.2f over the top, blocked by %s" % [piece, at_from.y - top_y, at_to.y - top_y, _blocker(at_to, PM.LOW_HIGH)]})
	var slower := lerpf(1.0, 1.18, p.cargo_load_ratio)
	for key: Dictionary in keys: key.t = float(key.t) * slower
	hands_at *= slower; pull_at *= slower; turn_at *= slower; up_at *= slower; over_at *= slower
	var length := t * slower
	var eye0: Vector3 = pk._eye_now(p)
	var hang_eye := hang_y + PM.EYE_STAND
	var jolt := 0.10 if which == "ledge catch" else 0.0
	var last_y: float = (keys.back().at as Vector3).y + (PM.EYE_CROUCH if end_low else PM.EYE_STAND) - 0.10
	if exit.y < -1.0: last_y = top_y + 0.35
	var saved: Array = pk._eyes
	pk._eyes = [pk._eye(0.0, eye0.y, 0.0), pk._eye(hands_at, hang_eye, -0.04), pk._eye(lerpf(hands_at, pull_at, 0.55), hang_eye - jolt, -0.07),
		pk._eye(turn_at, maxf(top_y + 0.36, hang_eye), 0.0), pk._eye(up_at, top_y + 0.68, 0.10), pk._eye(over_at, top_y + 0.95, 0.04), pk._eye(length, last_y, 0.0)]
	var eyes_ok := pk._eyes_clear(p, keys, into, length)
	pk._eyes = saved
	if not eyes_ok: return _why("_begin_climb:698 _eyes_clear:1175 the head's way is blocked", 8, info)
	return _why("would start: %s" % which, 9, info)


## What a body of this height at these feet would overlap.
func _blocker(feet: Vector3, high: float) -> String:
	var query: PhysicsShapeQueryParameters3D = pk._shape_query(body, feet, high, 0.355)
	var hits := body.get_world_3d().direct_space_state.intersect_shape(query, 3)
	var names: PackedStringArray = []
	for hit: Dictionary in hits: names.append(_what(hit.collider))
	return ", ".join(names) if not names.is_empty() else "nothing"


# ---- standing on a roof -----------------------------------------------------------------------

func _roof_walks(spots: Array) -> void:
	var done := 0
	var seen_houses: Dictionary = {}
	for spot: Dictionary in spots:
		if done >= 10: break
		var kind := String(spot.get("kind", ""))
		if not (kind.begins_with("one-storey eave") or kind == "lean-to" or kind.begins_with("low roof")): continue
		# One per house.
		if seen_houses.has(int(spot.index)): continue
		seen_houses[int(spot.index)] = true
		var out: Vector3 = spot.out
		var edge: Vector3 = spot.edge
		await _put(edge + out * 3.0 + Vector3.UP * 0.3, true)
		if not await _wait_full(int(spot.index)): continue
		var at := edge - out * (1.4 if kind.begins_with("one-storey") else 0.5)
		var top := _ray(Vector3(at.x, edge.y + 3.0, at.z), Vector3(at.x, edge.y - 0.5, at.z))
		if top.is_empty() or _house_of(top.collider) < 0: continue
		done += 1
		var normal: Vector3 = top.normal
		var notes: PackedStringArray = ["house %d, roof normal.y %.3f (%.1f deg)" % [int(spot.index), normal.y, rad_to_deg(acos(normal.y))]]
		for test: Array in [["idle", false, false, -out], ["walk up", true, false, -out], ["sprint up", true, true, -out], ["walk down", true, false, out], ["sprint along", true, true, out.cross(Vector3.UP)]]:
			await _put((top.position as Vector3) + Vector3.UP * 0.08, false)
			_face(test[3] as Vector3)
			var tiles := pk.tiles_knocked
			Course.let_go()
			for i: int in 3: await physics_frame
			var from := body.global_position
			var floor_ticks := 0
			var sprint_ticks := 0
			var steps := 0
			var speed_sum := 0.0
			for i: int in 90:
				Course.key(KEY_W, bool(test[1]))
				Course.key(KEY_SHIFT, bool(test[2]))
				Input.flush_buffered_events()
				await physics_frame
				if body.is_on_floor(): floor_ticks += 1
				if body.sprinting: sprint_ticks += 1
				speed_sum += Vector2(body.velocity.x, body.velocity.z).length()
				steps += 1
			Course.let_go()
			var moved := body.global_position - from
			notes.append("%s: 1.5 s moved %.2f m level, %+.2f m up, on floor %d/90, sprinting %d/90, mean level speed %.2f m/s (flat walk %.2f), tiles %d" % [test[0], Vector2(moved.x, moved.z).length(), moved.y, floor_ticks, sprint_ticks, speed_sum / float(steps), body.movement_speed() if not bool(test[2]) else -1.0, pk.tiles_knocked - tiles])
		walk_notes.append(" | ".join(notes))
		_out("ROOFWALK " + walk_notes.back())


# ---- the report -------------------------------------------------------------------------------

func _report() -> void:
	var ordered: Array = []
	for why: String in by_reason: ordered.append([int(by_reason[why]), why])
	ordered.sort()
	ordered.reverse()
	var total := 0
	for entry: Array in ordered: total += int(entry[0])
	_out("SUMMARY %d attempts" % total)
	for entry: Array in ordered: _out("SUMMARY  %4d  %s" % [entry[0], entry[1]])
	for kind: String in by_kind: _out("BYKIND %s: %s" % [kind, str(by_kind[kind])])
	# Heights.
	var groups: Dictionary = {}
	for e: Dictionary in eaves_seen:
		var k := String(e.kind)
		if k.begins_with("eave out of reach"): k = "eave out of reach %dF" % int(e.floors)
		elif k.begins_with("stand-in"): k = "stand-in box top"
		if not groups.has(k): groups[k] = []
		(groups[k] as Array).append(e)
	for k: String in groups:
		var hs: Array[float] = []
		var overs: Array[float] = []
		var nys: Array[float] = []
		for e: Dictionary in groups[k]:
			hs.append(float(e.high))
			if float(e.over) < 10.0: overs.append(float(e.over))
			nys.append(float(e.ny))
		hs.sort()
		overs.sort()
		nys.sort()
		_out("HEIGHTS %s: n=%d, high min %.2f median %.2f max %.2f; overhang median %s; normal.y min %.3f median %.3f max %.3f; all highs %s" % [k, hs.size(), hs[0], hs[hs.size() / 2], hs[-1], ("%.2f" % overs[overs.size() / 2]) if not overs.is_empty() else "-", nys[0], nys[nys.size() / 2], nys[-1], str(hs.map(func(x: float) -> String: return "%.2f" % x))])
	_out("PITCHES %s" % str(pitches))
	var within_sum := 0
	var full_sum := 0
	var worst := 1.0
	for pair: Array in full_near:
		within_sum += int(pair[0])
		full_sum += int(pair[1])
		if int(pair[0]) > 0: worst = minf(worst, float(pair[1]) / float(pair[0]))
	_out("FULL within roof_reach: %d of %d houses over %d stops (worst stop %.0f %%), FULL_BUDGET 24; samples %s" % [full_sum, within_sum, full_near.size(), worst * 100.0, str(full_near)])
	for note: String in walk_notes: _out("ROOFWALK " + note)
	_out("DONE")
