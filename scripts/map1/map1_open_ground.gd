extends Node3D
## Map 1's open ground (2026-12-16): the plots the plan leaves unbuilt, each given what it is by
## what the map data says it is. Installed by map1_greening.gd at the end of its build, behind
## its own switch (`open_ground`, `--no-open-ground` on the command line).
##
##   - the ground itself, in map1_ground.gdshader (`open_ground`): car-park grey drawn as asphalt,
##     the empty-lot brown as rubbly earth with weeds, the plan's gravel and sand as themselves,
##     a square's paving as flags; and the plazas' own paving laid as flags too;
##   - a coin car park: its pay machine where the plan's stand-in box was, the P sign at the
##     road, a low upstand and rails where it meets an open neighbour;
##   - an empty lot: what the demolition left in a heap, weeds, and at the road either site
##     hoarding with its gate and notice, or posts and a chain and a for-sale board;
##   - a square: planters of clipped azalea, benches, bollards at the road, a clock on a post in a
##     big one, bicycle racks at a station;
##   - a park: a rail fence round it, gaps with car stops where the paths come in from the road,
##     benches, its play pieces where the plan's boxes stood.
##
## Everything keeps off the roads, the built footways, the buildings and what the other layers
## have stood (`map.taken`), and goes into `map.taken` itself. What a person bumps into or climbs
## on is solid on layer 1, as tall as it is drawn. One seed: the same city every time.
##
## Drawn as the street props are: the things of one CELL square in one mesh per band of size,
## faded out with distance; weeds as one MultiMesh per cell in the greening layer's grass shader.

const Kit := preload("res://scripts/map1/map1_prop_kit.gd")
const Props := preload("res://scripts/map1/map1_prop_street.gd")
const Sites := preload("res://scripts/map1/map1_prop_sites.gd")
const Pieces := preload("res://scripts/map1/map1_ground_pieces.gd")
const Street := preload("res://scripts/map1/map1_street.gd")
const FLAGS := preload("res://scripts/map1/map1_ground_flags.gdshader")
const GRASS := preload("res://scripts/map1/map1_green_grass.gdshader")
const PRINTS := "res://assets/shinrai/map1_props/prints.res"
const PLAZA_SURFACE := "res://scripts/map1/map1_shop_forecourt.tres"

const SEED := 20261216
const CELL := 64.0
const LOW := 0
const TALL := 1
const REACH := [110.0, 260.0]
const FADE := 16.0
const WEED_CELL := 64.0
const LIFT := 0.012           # the plazas' paving over the ground (map1_plaza.gd)

var report := {}
## Everything stood: {what, at, size, where}. For the checks.
var placed: Array = []

var _map: Node3D
var _green: Node3D
var _dice := RandomNumberGenerator.new()
var _cells := {}
var _weeds := {}
var _library := {}
var _body: StaticBody3D
var _stuff: ShaderMaterial
var _taken := {}              # a 4 m square -> [[Vector2, radius], ...]
var _boxes := {}              # a 16 m square -> box indices (small, landmark, mast)
var _counts := {}
var _triangles := 0
var _paved: Array = []        # Rect2s of the plazas' paving, whose top is LIFT over the ground
var report_cells := 0
var _lie_spent := 0


static func install(map: Node3D, green: Node3D) -> Node3D:
	var made := new()
	made.name = "OpenGround"
	map.add_child(made)
	made._build(map, green)
	return made


func _build(map: Node3D, green: Node3D) -> void:
	_map = map
	_green = green
	if map.world == null or not ResourceLoader.exists(PRINTS): return
	_dice.seed = SEED
	var clock := Time.get_ticks_msec()
	var times := {}
	_body = StaticBody3D.new()
	_body.name = "OpenGroundBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	_stuff = ShaderMaterial.new()
	_stuff.shader = load("res://scripts/map1/map1_prop.gdshader")
	_stuff.set_shader_parameter("prints", load(PRINTS))
	_stuff.set_shader_parameter("after_dark", 1.0 if Street.lamps_lit else 0.0)
	_surfaces()
	_know()
	times["know"] = Time.get_ticks_msec() - clock
	clock = Time.get_ticks_msec()
	var spent := {}
	for space: Dictionary in map.data.get("spaces", []):
		var kind := str(space.kind)
		var began := Time.get_ticks_usec()
		_kind_time(spent, kind, began)
		if bool(space.get("row_plaza", false)):
			_plaza(space)
			continue
		match kind:
			"coin car park":
				if not bool(space.get("row_gap", false)): _car_park(space)
			"empty lot", "billboard": _empty_lot(space)
			"pocket square", "square", "station square": _square(space)
			"park": _park(space)
	_kind_time(spent, "", Time.get_ticks_usec())
	spent.erase("_last")
	spent.erase("_from")
	times["by_kind"] = spent
	times["lie"] = _lie_spent / 1000
	times["sites"] = Time.get_ticks_msec() - clock
	clock = Time.get_ticks_msec()
	_commit()
	add_child(_body)
	times["commit"] = Time.get_ticks_msec() - clock
	report = {"things": placed.size(), "counts": _counts, "triangles": _triangles, "cells": report_cells, "weed_cells": _weeds.size(), "solids": _body.get_child_count(), "ms": times}


## Adds the time since the last space to the kind of that space (milliseconds).
static func _kind_time(spent: Dictionary, kind: String, now: int) -> void:
	if spent.has("_last"):
		var last := str(spent["_last"])
		spent[last] = int(spent.get(last, 0)) + (now - int(spent["_from"])) / 1000
	spent["_last"] = kind
	spent["_from"] = now


# ---- the ground ---------------------------------------------------------------------------

func _surfaces() -> void:
	var ground := _map.get_node_or_null("Ground")
	if ground != null:
		var piece := (ground.get_child(0) if ground.get_child_count() > 0 else ground) as GeometryInstance3D
		var skin := piece.material_override as ShaderMaterial if piece != null else null
		if skin != null: skin.set_shader_parameter("open_ground", true)
	# The plazas' paving, laid as flags.
	var old: ShaderMaterial = load(PLAZA_SURFACE) if ResourceLoader.exists(PLAZA_SURFACE) else null
	var flags := ShaderMaterial.new()
	flags.shader = FLAGS
	if old != null:
		flags.set_shader_parameter("surface_color", old.get_shader_parameter("surface_color"))
		flags.set_shader_parameter("surface_orm", old.get_shader_parameter("surface_orm"))
	for child: Node in _map.get_children():
		var paving := child.get_node_or_null("Paving") as MeshInstance3D
		if paving == null or not child.get("space") is Dictionary or not bool((child.get("space") as Dictionary).get("row_plaza", false)): continue
		paving.material_override = flags
		var aabb := paving.get_aabb()
		_paved.append(Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z))
		_counts["flagged plaza"] = int(_counts.get("flagged plaza", 0)) + 1


# ---- knowing what is there ----------------------------------------------------------------

func _know() -> void:
	for entry: Array in _map.taken:
		var at: Vector3 = entry[0]
		if at.y > float(_map.ground_height(at.x, at.z)) + 2.3: continue
		_note_grid(Vector2(at.x, at.z), float(entry[1]))
	for tree: Array in _map.data.trees: _note_grid(Vector2(float(tree[0]), float(tree[1])), 0.45)
	var kinds: Array = _map.data.kinds
	var boxes: Array = _map.data.boxes
	for index: int in boxes.size():
		var kind := str(kinds[int(boxes[index][7])])
		if not kind in ["small", "landmark", "mast"]: continue
		var key := Vector2i(floori(float(boxes[index][0]) / 16.0), floori(float(boxes[index][2]) / 16.0))
		if not _boxes.has(key): _boxes[key] = []
		(_boxes[key] as Array).append(index)


func _note_grid(c: Vector2, r: float) -> void:
	for i: int in range(floori((c.x - r) / 4.0), floori((c.x + r) / 4.0) + 1):
		for j: int in range(floori((c.y - r) / 4.0), floori((c.y + r) / 4.0) + 1):
			var key := Vector2i(i, j)
			if not _taken.has(key): _taken[key] = []
			(_taken[key] as Array).append([c, r])


## Something stood at `p`, `r` across: kept clear of by this layer and the next.
func _note(p: Vector3, r: float) -> void:
	_note_grid(Vector2(p.x, p.z), r)
	(_map.taken as Array).append([p, r])


func _pixel(x: float, z: float) -> Color:
	var image: Image = _map.ground_image
	return image.get_pixel(clampi(int(x - _map.frame.position.x), 0, image.get_width() - 1), clampi(int(z - _map.frame.position.y), 0, image.get_height() - 1))


## The footway of a built street a point lies on, if any (the street life layer's test).
func _on_footway(p: Vector3, slack := 0.25) -> bool:
	for entry: Array in _map._gap_reach:
		if p.x < float(entry[1]) - slack or p.x > float(entry[3]) + slack or p.z < float(entry[2]) - slack or p.z > float(entry[4]) + slack: continue
		var street: Node3D = entry[0]
		var out := float(street.out_of(p))
		if out < float(street.half) - slack or out > float(street.half) + float(street.footway_wide) + float(street.forecourt) + slack: continue
		var s := float(street.along_of(p))
		if not bool(street.beside(p, s)): continue
		for run: Vector2 in street.runs:
			if s >= run.x - slack and s <= run.y + slack: return true
	return false


## Whether `r` metres about `p` are free: no building, road, built footway or thing stood there.
## `small_only`: only the small things count (a fence may run past a parked car's corner).
func _free(p: Vector3, r: float, small_only := false) -> bool:
	var world: Node = _map.world
	if world.solid_at(p.x, p.z) or world.road_at(p.x, p.z): return false
	for d: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if world.solid_at(p.x + d.x, p.z + d.y) or world.road_at(p.x + d.x, p.z + d.y): return false
	if _on_footway(p, r): return false
	var c := Vector2(p.x, p.z)
	for i: int in range(floori((c.x - r - 3.0) / 4.0), floori((c.x + r + 3.0) / 4.0) + 1):
		for j: int in range(floori((c.y - r - 3.0) / 4.0), floori((c.y + r + 3.0) / 4.0) + 1):
			for other: Array in _taken.get(Vector2i(i, j), []):
				var er := float(other[1])
				# (A car is kept as a circle of its half length: a fence may pass its side, not cross it.)
				var reach := er * (0.62 if small_only and er > 1.2 else 0.8)
				if c.distance_to(other[0]) < r + reach: return false
	return true


## The top of the ground at a point: the plazas' paving where it is laid.
func _ground(x: float, z: float) -> float:
	var y := float(_map.ground_height(x, z))
	for rect: Rect2 in _paved:
		if rect.has_point(Vector2(x, z)): return y + LIFT
	return y


func _on(p: Vector3) -> Vector3:
	return Vector3(p.x, _ground(p.x, p.z), p.z)


# ---- a plot's lie -------------------------------------------------------------------------

## How a plot lies: its middle, its two axes, its half sizes, and which side its road is on.
## The plan keeps a plot's size but not its turn, so the turn is found again from the ground
## picture: the angle at which the plot's own colour fills the rectangle and stops at its edge.
func _lie(space: Dictionary) -> Dictionary:
	var began := Time.get_ticks_usec()
	var c := Vector3(float(space.x), 0, float(space.z))
	var hw := float(space.w) * 0.5
	var hd := float(space.d) * 0.5
	var want := _pixel(c.x, c.z)
	var best := -INF
	var angle := 0.0
	for step: int in 36:
		var a := deg_to_rad(float(step) * 5.0)
		var score := _fit(c, a, hw, hd, want)
		if score > best:
			best = score
			angle = a
	var coarse := angle
	for step: int in range(-4, 5):
		var a := coarse + deg_to_rad(float(step))
		var score := _fit(c, a, hw, hd, want)
		if score > best:
			best = score
			angle = a
	if best < 8.0: angle = 0.0
	var u := Vector3(cos(angle), 0, sin(angle))
	var v := Vector3(-sin(angle), 0, cos(angle))
	# Its road: the side from which a road is nearest, probed outwards.
	var sides: Array = []
	for way: Array in [[v, hd, hw, u], [-v, hd, hw, u], [u, hw, hd, v], [-u, hw, hd, v]]:
		var out: Vector3 = way[0]
		var across: Vector3 = way[3]
		var score := 0.0
		for off: float in [-0.3, 0.0, 0.3]:
			for beyond: float in [1.0, 2.5, 4.5, 7.0]:
				var p := c + out * (float(way[1]) + beyond) + across * off * float(way[2]) * 2.0
				if _map.world.solid_at(p.x, p.z): break
				if _map.world.road_at(p.x, p.z):
					score += 1.0 / beyond
					break
		sides.append({"out": out, "half": float(way[1]), "across": across, "span": float(way[2]), "road": score})
	var front: Dictionary = sides[0]
	for side: Dictionary in sides:
		if float(side.road) > float(front.road): front = side
	var inward: Vector3 = -(front.out as Vector3)
	_lie_spent += Time.get_ticks_usec() - began
	return {"c": c, "u": u, "v": v, "hw": hw, "hd": hd, "sides": sides, "front_side": front,
		"front": c + (front.out as Vector3) * float(front.half), "inward": inward, "x": Vector3.UP.cross(-inward),
		"wide": float(front.span) * 2.0, "deep": float(front.half) * 2.0, "road": float(front.road) > 0.0, "fit": best}


func _fit(c: Vector3, a: float, hw: float, hd: float, want: Color) -> float:
	var u := Vector3(cos(a), 0, sin(a))
	var v := Vector3(-sin(a), 0, cos(a))
	var score := 0.0
	for f: float in [-0.8, -0.4, 0.0, 0.4, 0.8]:
		for side: Array in [[u * hw * f, v, hd], [u * hw * f, -v, hd], [v * hd * f, u, hw], [v * hd * f, -u, hw]]:
			var base: Vector3 = c + (side[0] as Vector3)
			var out: Vector3 = side[1]
			var inside := base + out * (float(side[2]) - 0.7)
			var outside := base + out * (float(side[2]) + 1.3)
			if _pixel(inside.x, inside.z).is_equal_approx(want): score += 1.0
			if _pixel(outside.x, outside.z).is_equal_approx(want): score -= 0.6
	return score


## A point of the plot `across` metres along its road side from the middle and `back` metres in.
static func _spot(lie: Dictionary, across: float, back: float) -> Vector3:
	return (lie.front as Vector3) + (lie.x as Vector3) * across + (lie.inward as Vector3) * back


## The plan's stand-in boxes on the plot, of these kinds.
func _boxes_on(lie: Dictionary, kinds: Array) -> Array:
	var found: Array = []
	var c: Vector3 = lie.c
	var reach := maxf(float(lie.hw), float(lie.hd)) + 1.0
	var boxes: Array = _map.data.boxes
	var names: Array = _map.data.kinds
	for i: int in range(floori((c.x - reach) / 16.0), floori((c.x + reach) / 16.0) + 1):
		for j: int in range(floori((c.z - reach) / 16.0), floori((c.z + reach) / 16.0) + 1):
			for index: int in _boxes.get(Vector2i(i, j), []):
				var box: Array = boxes[index]
				if not str(names[int(box[7])]) in kinds: continue
				var d := Vector3(float(box[0]), 0, float(box[2])) - c
				if absf(d.dot(lie.u)) > float(lie.hw) + 0.5 or absf(d.dot(lie.v)) > float(lie.hd) + 0.5: continue
				if not _map.is_box_drawn(index): continue
				if (_map.world.candidates as PackedInt32Array).has(index): continue
				found.append(index)
	return found


## Takes the plan's box out: neither drawn nor solid (what replaces it brings its own).
func _replace_box(index: int) -> Vector3:
	var box: Array = _map.data.boxes[index]
	_map.set_box_drawn(index, false)
	_map.set_box_solid(index, false)
	return Vector3(float(box[0]), 0, float(box[2]))


# ---- standing things ----------------------------------------------------------------------

func _band(at: Vector3, band: int) -> Kit:
	var key := Vector3i(floori(at.x / CELL), floori(at.z / CELL), band)
	if not _cells.has(key):
		var kit := Kit.new()
		kit.at = Transform3D(Basis.IDENTITY, -_origin(at))
		_cells[key] = kit
	return _cells[key]


func _origin(at: Vector3) -> Vector3:
	return Vector3((floorf(at.x / CELL) + 0.5) * CELL, 0.0, (floorf(at.z / CELL) + 0.5) * CELL)


func _box(at: Transform3D, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = at
	_body.add_child(shape)


func _count(what: String) -> void:
	_counts[what] = int(_counts.get(what, 0)) + 1


## A cut piece stood at `at` facing `facing`, if `r` metres round it are free. `make` cuts it
## into a kit and hands back its solids; cut once per `key`.
func _stand(what: String, key: String, make: Callable, at: Vector3, facing: Vector3, r: float, band: int, where: String, check := true) -> bool:
	if check and not _free(at, r): return false
	if not _library.has(key):
		var k := Kit.new()
		var solids: Array = make.call(k)
		_library[key] = [k, solids]
	var entry: Array = _library[key]
	var flat := Vector3(facing.x, 0, facing.z).normalized()
	var spot := Transform3D(Basis(Vector3.UP.cross(flat), Vector3.UP, flat), _on(at))
	var cell := _band(spot.origin, band)
	cell.stamp(entry[0], spot)
	for solid: Array in entry[1]: _box(spot * Transform3D(Basis(Vector3.UP, float(solid[2])), solid[0]), solid[1])
	_note(spot.origin, r)
	placed.append({"what": what, "at": spot.origin, "size": r * 2.0, "where": where})
	_count(what)
	return true


func _prop(what: String, at: Vector3, facing: Vector3, where: String) -> bool:
	var variant := _dice.randi() % 4
	var size: Vector3 = Props.SIZES[what]
	return _stand(what, "%s %d" % [what, variant], func(k: Kit) -> Array:
		k.stamp(Props.make(what, variant), Transform3D.IDENTITY)
		return [] if what in ["litter", "papers", "leaves"] else [[Vector3(0, size.y * 0.5, 0), size * Vector3(0.9, 1.0, 0.9), 0.0]],
		at, facing, maxf(size.x, size.z) * 0.5, LOW if size.y < 1.2 else TALL, where)


## Weeds about `at`: `count` tufts within `spread`, coming up thicker in its middle.
func _tufts(at: Vector3, spread: Vector2, along: Vector3, count: int, big: float) -> void:
	var side := Vector3.UP.cross(along)
	for n: int in count:
		var p := at + along * _dice.randfn(0.0, spread.x * 0.5) + side * _dice.randfn(0.0, spread.y * 0.5)
		if _map.world.solid_at(p.x, p.z) or _map.world.road_at(p.x, p.z): continue
		p.y = _ground(p.x, p.z) - 0.01
		var tall := _dice.randf_range(0.6, 1.0) * big
		var key := [floori(p.x / WEED_CELL), floori(p.z / WEED_CELL)]
		if not _weeds.has(key): _weeds[key] = []
		(_weeds[key] as Array).append(_green.row(Transform3D(Basis(Vector3.UP, _dice.randf() * TAU) * Basis.from_scale(Vector3(tall * 1.15, tall, tall * 1.15)), p), _green.weed_tone(_dice), Color(0, 0, 0, 0)))


# ---- runs along a plot's edges ------------------------------------------------------------

## The stretches of one side of a plot where a boundary belongs: open ground beyond (not a
## building, which is boundary enough, nor a road) and the line itself free. [from, to] along it.
func _open_stretches(lie: Dictionary, side: Dictionary, inset: float, roads_ok := false) -> Array:
	var out: Vector3 = side.out
	var across: Vector3 = side.across
	var half := float(side.half)
	var span := float(side.span)
	var runs: Array = []
	var from := NAN
	var s := -span + 0.4
	while s <= span - 0.4 + 0.001:
		var edge: Vector3 = (lie.c as Vector3) + out * (half - inset) + across * s
		var beyond: Vector3 = (lie.c as Vector3) + out * (half + 0.7) + across * s
		var ok: bool = not _map.world.solid_at(beyond.x, beyond.z) and (roads_ok or not _map.world.road_at(beyond.x, beyond.z)) and _free(edge, 0.25, true)
		if ok and is_nan(from): from = s
		if (not ok or s + 1.0 > span - 0.4) and not is_nan(from):
			var to := s if ok else s - 1.0
			if to - from >= 1.5: runs.append(Vector2(from, to))
			from = NAN
		s += 1.0
	return runs


## Posts along a straight line from `a` to `b`, about `every` apart, each on the ground.
func _posts(a: Vector3, b: Vector3, every: float) -> Array:
	var long := Vector2(b.x - a.x, b.z - a.z).length()
	var count := maxi(1, roundi(long / every))
	var posts: Array = []
	for i: int in count + 1:
		posts.append(_on(a.lerp(b, float(i) / float(count))))
	return posts


## Lays a run (a callable taking the cell's kit and the posts in its space) and makes it solid.
func _run(what: String, posts: Array, high: float, thick: float, lay: Callable, band := TALL) -> void:
	if posts.size() < 2: return
	var a: Vector3 = posts[0]
	var b: Vector3 = posts[posts.size() - 1]
	var mid := (a + b) * 0.5
	var kit := _band(mid, band)
	lay.call(kit, posts)
	var along := Vector3(b.x - a.x, 0, b.z - a.z)
	var long := along.length()
	if long < 0.1: return
	var x := along / long
	var low := minf(a.y, b.y)
	_box(Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(mid.x, low + (high + absf(a.y - b.y)) * 0.5, mid.z)), Vector3(long, high + absf(a.y - b.y), thick))
	var s := 0.0
	while s <= long:
		_note(a + x * s, 0.5)
		s += 1.0
	placed.append({"what": what, "at": mid, "size": long, "where": "boundary"})
	_count(what)
	_counts[what + " m"] = snappedf(float(_counts.get(what + " m", 0.0)) + long, 0.1)


## A boundary along each open stretch of the plot's sides except its road side.
func _bound(lie: Dictionary, kind: String, skip_front := true) -> void:
	for side: Dictionary in lie.sides:
		if skip_front and side == lie.front_side: continue
		if float(side.road) > 0.6 and side != lie.front_side: continue
		for run: Vector2 in _open_stretches(lie, side, 0.12):
			var a: Vector3 = (lie.c as Vector3) + (side.out as Vector3) * (float(side.half) - 0.12) + (side.across as Vector3) * run.x
			var b: Vector3 = (lie.c as Vector3) + (side.out as Vector3) * (float(side.half) - 0.12) + (side.across as Vector3) * run.y
			_boundary(kind, a, b, -(side.out as Vector3))


func _boundary(kind: String, a: Vector3, b: Vector3, inside: Vector3) -> void:
	match kind:
		"wall":
			var high: float = [0.62, 0.82, 1.02][_dice.randi() % 3]
			var tone := Pieces.BLOCK.lerp(Color(0.48, 0.47, 0.44), _dice.randf())
			var posts := _posts(a, b, 1.8)
			_run("block wall", posts, high, 0.14, func(k: Kit, p: Array) -> void:
				for i: int in p.size() - 1: Pieces.block_wall(k, p[i], p[i + 1], high, tone))
		"rails":
			var tone: Color = [Color(0.56, 0.57, 0.57), Color(0.27, 0.33, 0.30), Color(0.46, 0.44, 0.40)][_dice.randi() % 3]
			var posts := _posts(a, b, 2.0)
			_run("rail fence", posts, 1.0, 0.1, func(k: Kit, p: Array) -> void: Pieces.pipe_fence(k, p, 0.8, 2, tone, 0.18))
		"park rails":
			var posts := _posts(a, b, 2.0)
			_run("park fence", posts, 0.9, 0.1, func(k: Kit, p: Array) -> void: Pieces.pipe_fence(k, p, 0.85, 2, Color(0.30, 0.36, 0.31)))
		"chain":
			var posts := _posts(a, b, 2.2)
			var dice := _dice
			_run("chain and posts", posts, 0.72, 0.08, func(k: Kit, p: Array) -> void: Pieces.chain_posts(k, p, dice), LOW)
		"hoarding":
			var posts := _posts(a, b, 1.84)
			var dice := _dice
			_run("hoarding", posts, 3.2, 0.12, func(k: Kit, p: Array) -> void: Pieces.hoarding(k, p, inside, 3.0, dice))
	var along := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	# Weeds where the mower and the broom do not reach: in clumps along its foot, not a row.
	var long := a.distance_to(b)
	for i: int in maxi(1, int(long / 3.5)):
		if _dice.randf() < 0.35: continue
		_tufts(a.lerp(b, _dice.randf()) + inside * 0.22, Vector2(_dice.randf_range(0.5, 2.5), 0.3), along, _dice.randi_range(3, 12 if kind == "hoarding" else 8), 1.7)


# ---- the plots ----------------------------------------------------------------------------

func _car_park(space: Dictionary) -> void:
	var lie := _lie(space)
	var where := "coin car park"
	var machine := Vector3.INF
	for index: int in _boxes_on(lie, ["small"]):
		var box: Array = _map.data.boxes[index]
		if float(box[4]) < 1.8 or float(box[3]) > 1.2: continue
		machine = _replace_box(index)
		break
	var wide := float(lie.wide)
	if machine == Vector3.INF: machine = _spot(lie, -wide * 0.5 + 0.6, 0.9)
	var toward := ((lie.c as Vector3) - machine)
	toward.y = 0.0
	var facing: Vector3 = lie.inward if toward.length() < 0.5 else (lie.x as Vector3) * signf(toward.dot(lie.x))
	var dice := _dice
	if not _stand("pay machine", "pay machine %d" % (_dice.randi() % 3), func(k: Kit) -> Array: return Pieces.pay_machine(k, dice), machine, facing, 0.4, TALL, where):
		_stand("pay machine", "pay machine 0", func(k: Kit) -> Array: return Pieces.pay_machine(k, dice), _spot(lie, wide * 0.5 - 0.6, float(lie.deep) - 0.7), -(lie.inward as Vector3), 0.4, TALL, where)
	if bool(lie.road):
		for across: float in [wide * 0.5 - 0.35, -wide * 0.5 + 0.35]:
			if _stand("car park sign", "car park sign", Callable(Pieces, "park_sign"), _spot(lie, across, 0.3), -(lie.inward as Vector3), 0.15, TALL, where): break
	_bound(lie, "rails" if _dice.randf() < 0.85 else "wall")


func _empty_lot(space: Dictionary) -> void:
	var lie := _lie(space)
	var where := str(space.kind)
	var wide := float(lie.wide)
	var deep := float(lie.deep)
	var dice := _dice
	if where == "empty lot":
		for index: int in _boxes_on(lie, ["small"]):
			var box: Array = _map.data.boxes[index]
			var at := _replace_box(index)
			var size := Vector3(float(box[3]), float(box[5]), float(box[4]))
			var seed := _dice.randi()
			_stand("rubble", "rubble %d" % seed, func(k: Kit) -> Array:
				var own := RandomNumberGenerator.new()
				own.seed = seed
				return Pieces.rubble(k, size.x * 1.25, size.y * 1.4, clampf(size.z * 1.1, 0.5, 1.1), own),
				at, (lie.x as Vector3).rotated(Vector3.UP, _dice.randf() * TAU), 0.3, LOW, where, false)
			_tufts(at, Vector2(size.x * 2.2, size.y * 2.2), lie.x, 40, 2.0)
	# Weeds over all of it, thickest along the edges.
	var area := wide * deep
	_tufts(_spot(lie, 0.0, deep * 0.5), Vector2(wide * 0.8, deep * 0.8), lie.x, int(area * 0.35), 1.7)
	# What somebody dumped over the front.
	for i: int in _dice.randi_range(0, 2):
		_prop(["refuse", "boxes", "crates", "litter", "papers"][_dice.randi() % 5], _spot(lie, _dice.randf_range(-wide * 0.4, wide * 0.4), _dice.randf_range(1.0, 3.0)), (lie.inward as Vector3).rotated(Vector3.UP, _dice.randf_range(-1.0, 1.0)), where)
	if bool(lie.road):
		var roll := float(_green.own(int(absf(float(space.x)) * 7.0 + absf(float(space.z)) * 13.0), 3))
		var a := _spot(lie, -wide * 0.5 + 0.2, 0.25)
		var b := _spot(lie, wide * 0.5 - 0.2, 0.25)
		if where == "empty lot" and roll < 0.45 and wide >= 7.0:
			# Hoarding, with a gate in it 4 m wide where the lorries go in.
			var gate := _dice.randf_range(-wide * 0.2, wide * 0.2)
			var g0 := _spot(lie, gate - 2.0, 0.25)
			var g1 := _spot(lie, gate + 2.0, 0.25)
			for pair: Array in [[a, g0], [g1, b]]:
				if (pair[0] as Vector3).distance_to(pair[1]) > 1.2 and _free(((pair[0] as Vector3) + (pair[1] as Vector3)) * 0.5, 0.3, true):
					_boundary("hoarding", pair[0], pair[1], lie.inward)
			# The gate: two leaves drawn shut across the opening, in the same panels on a frame.
			var leaves := _posts(g0, g1, 1.0)
			_run("site gate", leaves, 2.4, 0.1, func(k: Kit, p: Array) -> void: Pieces.hoarding(k, p, lie.inward, 2.2, dice))
			var board_at := _spot(lie, gate - 3.4, 0.25 - 0.06)
			_band(board_at, TALL).stamp(_notice(), Transform3D(Basis(Vector3.UP.cross(-(lie.inward as Vector3)), Vector3.UP, -(lie.inward as Vector3)), _on(board_at)))
			_count("notice board")
		elif roll < 0.75:
			_boundary("chain", a, b, lie.inward)
			_stand("sale board", "sale board", func(k: Kit) -> Array: return Pieces.sale_board(k, dice), _spot(lie, _dice.randf_range(-wide * 0.25, wide * 0.25), 0.9), -(lie.inward as Vector3), 0.6, TALL, where)
		else:
			_boundary("rails", a, b, lie.inward)
			if where == "empty lot": _stand("sale board", "sale board", func(k: Kit) -> Array: return Pieces.sale_board(k, dice), _spot(lie, _dice.randf_range(-wide * 0.25, wide * 0.25), 0.8), -(lie.inward as Vector3), 0.6, TALL, where)
	_bound(lie, "wall")


func _notice() -> Kit:
	if not _library.has("notice"):
		var k := Kit.new()
		Pieces.notice_board(k)
		_library["notice"] = [k, []]
	return _library["notice"][0]


func _square(space: Dictionary) -> void:
	var lie := _lie(space)
	var where := str(space.kind)
	var wide := float(lie.wide)
	var deep := float(lie.deep)
	var dice := _dice
	var inward: Vector3 = lie.inward
	var x: Vector3 = lie.x
	# The plan's stand-ins: a bench box becomes a bench, a kiosk box a kiosk, the monument a
	# dry fountain.
	for index: int in _boxes_on(lie, ["small", "landmark"]):
		var box: Array = _map.data.boxes[index]
		var turn := Basis(Vector3.UP, deg_to_rad(float(box[6])))
		var centre := Vector3(float(box[0]), 0, float(box[2]))
		var face := turn * Vector3.BACK
		if face.dot((lie.c as Vector3) - centre) < 0.0: face = -face
		if str(_map.data.kinds[int(box[7])]) == "landmark":
			if where != "square" or float(box[1]) > float(_map.ground_height(centre.x, centre.z)) + 1.0: continue
			_replace_box(index)
			_stand("fountain", "fountain %d" % (_dice.randi() % 2), func(k: Kit) -> Array: return Pieces.fountain(k, dice), centre, face, 1.7, TALL, where, false)
			continue
		if float(box[4]) <= 0.8 and float(box[3]) <= 2.6:
			_replace_box(index)
			_stand("bench", "bench", Callable(Sites, "bench"), centre, face, 0.85, LOW, where, false)
		elif float(box[4]) > 2.0 and float(box[4]) < 3.4 and float(box[3]) < 4.6:
			_replace_box(index)
			var w := float(box[3])
			var d := float(box[5])
			var seed := _dice.randi()
			# (Turned to face the square: its width runs across the way it faces.)
			if absf(face.dot(turn * Vector3.RIGHT)) > 0.5:
				var swap := w
				w = d
				d = swap
			_stand("kiosk", "kiosk %d" % seed, func(k: Kit) -> Array:
				var own := RandomNumberGenerator.new()
				own.seed = seed
				return Pieces.kiosk(k, w - 0.1, d - 0.1, own),
				centre, face, maxf(w, d) * 0.5, TALL, where, false)
	# Planters along the back and the sides, benches between them facing in.
	var long := clampf(wide * 0.18, 1.4, 3.2)
	var count := clampi(int(wide * deep / 140.0), 1, 5)
	var spots: Array = [[_spot(lie, -wide * 0.5 + 1.2, deep - 1.0), x], [_spot(lie, wide * 0.5 - 1.2, deep - 1.0), x],
		[_spot(lie, -wide * 0.5 + 0.7, deep * 0.5), inward], [_spot(lie, wide * 0.5 - 0.7, deep * 0.5), inward], [_spot(lie, 0.0, deep - 0.8), x]]
	for i: int in mini(count, spots.size()):
		var one: Array = spots[i]
		var length := long * _dice.randf_range(0.8, 1.1)
		var seed := _dice.randi()
		_stand("planter", "planter %d" % seed, func(k: Kit) -> Array:
			var own := RandomNumberGenerator.new()
			own.seed = seed
			return Pieces.planter(k, length, own),
			one[0], (one[1] as Vector3).cross(Vector3.UP), length * 0.5 + 0.1, LOW, where)
	for i: int in clampi(int(wide * deep / 220.0), 1, 4):
		var at := _spot(lie, (float(i) - 1.0) * 3.4 + _dice.randf_range(-0.4, 0.4), deep - 2.0 - _dice.randf() * 0.4)
		_stand("bench", "bench", Callable(Sites, "bench"), at, (-inward).rotated(Vector3.UP, _dice.randf_range(-0.05, 0.05)), 0.85, LOW, where)
	if _dice.randf() < 0.7: _prop("bin", _spot(lie, wide * 0.5 - 1.6, deep - 2.2), -inward, where)
	# Bollards where the square meets its road, to keep cars off it.
	if bool(lie.road) and wide >= 5.0:
		var stone := _dice.randf() < 0.4
		var n := maxi(2, floori((wide - 1.0) / 1.6))
		for i: int in n:
			var across := (float(i) - float(n - 1) * 0.5) * 1.6
			_stand("bollard", "bollard %s" % stone, func(k: Kit) -> Array: return Pieces.bollard(k, stone), _spot(lie, across, 0.35), -inward, 0.12, LOW, where)
	# A big square has its clock, and a station's has its bicycles.
	if wide * deep > 700.0:
		_stand("clock post", "clock post %d" % (_dice.randi() % 3), func(k: Kit) -> Array: return Pieces.clock_post(k, dice), _spot(lie, -wide * 0.25, deep * 0.35), -inward, 0.3, TALL, where)
	if where == "station square" or (where == "square" and _dice.randf() < 0.5):
		_racks(_spot(lie, wide * 0.18, deep - 1.6), -inward, mini(12, floori(wide * 0.3)), where)
	if where == "station square":
		for i: int in 2: _prop("vending", _spot(lie, wide * 0.5 - 0.7 - float(i) * 1.06, deep - 0.5), -inward, where)
	for i: int in _dice.randi_range(1, 3): _tufts(_spot(lie, _dice.randf_range(-0.45, 0.45) * wide, deep - 0.25), Vector2(_dice.randf_range(0.6, 2.2), 0.25), x, _dice.randi_range(3, 9), 1.2)


## A row of bicycle racks, half of them in use.
func _racks(at: Vector3, facing: Vector3, bays: int, where: String) -> void:
	if bays < 3 or not _free(at, float(bays) * 0.3): return
	var x := Vector3.UP.cross(facing)
	_stand("bicycle racks", "racks %d" % bays, func(k: Kit) -> Array: return Sites.bicycle_stand(k, bays, false), at, facing, float(bays) * 0.3, LOW, where, false)
	for i: int in bays:
		if _dice.randf() < 0.5: continue
		var p := at + x * (-float(bays) * 0.3 + 0.3 + 0.6 * float(i)) + facing * _dice.randf_range(0.05, 0.2)
		var lean := (-facing).rotated(Vector3.UP, _dice.randf_range(-0.07, 0.07))
		var variant := _dice.randi() % 12
		var key := "bicycle %d" % variant
		if not _library.has(key): _library[key] = [Props.make("bicycle", variant), []]
		var spot := Transform3D(Basis(lean, Vector3.UP, lean.cross(Vector3.UP)), _on(p))
		_band(spot.origin, LOW).stamp(_library[key][0], spot)
		_count("bicycle")
	_box(Transform3D(Basis(x, Vector3.UP, facing), _on(at) + Vector3.UP * 0.45), Vector3(float(bays) * 0.6, 0.9, 1.5))


func _plaza(space: Dictionary) -> void:
	# The deep part of the plaza along the shop row: beds of azalea and a clock, bicycles parked
	# by the trees, benches facing the beds. (Its paving, pits, benches and lamps are its own.)
	var back := float(space.get("back", space.z))
	var side := float(space.get("side", 1.0))
	var x0 := float(space.x) - float(space.w) * 0.5
	var long := float(space.w)
	var deep := float(space.d)
	var dice := _dice
	var inward := Vector3(0, 0, side)
	var x := 9.0 + _dice.randf() * 6.0
	while x < long - 6.0:
		var at := Vector3(x0 + x, 0, back + side * _dice.randf_range(14.0, deep - 10.0))
		if _paved_at(at):
			var length := _dice.randf_range(2.2, 3.2)
			var seed := _dice.randi()
			if _stand("planter", "planter %d" % seed, func(k: Kit) -> Array:
					var own := RandomNumberGenerator.new()
					own.seed = seed
					return Pieces.planter(k, length, own),
					at, Vector3(0, 0, 1) if _dice.randf() < 0.7 else Vector3(1, 0, 0), length * 0.5 + 0.2, LOW, "plaza"):
				if _dice.randf() < 0.6: _stand("bench", "bench", Callable(Sites, "bench"), at + Vector3(_dice.randf_range(-0.5, 0.5), 0, -side * 1.3), -inward, 0.85, LOW, "plaza")
		x += _dice.randf_range(9.0, 17.0)
	for k: int in 2:
		var at := Vector3(x0 + long * (0.3 + 0.4 * float(k)) + _dice.randf_range(-6, 6), 0, back + side * _dice.randf_range(9.0, 12.0))
		if _paved_at(at): _stand("clock post", "clock post %d" % k, func(kit: Kit) -> Array: return Pieces.clock_post(kit, dice), at, -inward, 0.3, TALL, "plaza")
	for k: int in 3:
		var at := Vector3(x0 + long * (0.2 + 0.3 * float(k)) + _dice.randf_range(-5, 5), 0, back + side * 6.2)
		if _paved_at(at): _racks(at, inward, 8 + _dice.randi() % 5, "plaza")


func _paved_at(at: Vector3) -> bool:
	for rect: Rect2 in _paved:
		if rect.has_point(Vector2(at.x, at.z)): return true
	return false


func _park(space: Dictionary) -> void:
	var lie := _lie(space)
	var where := "park"
	# The plan's climbing boxes become the park's play pieces.
	var pieces := [["swings", Callable(Sites, "swings"), 2.2], ["slide", Callable(Sites, "slide"), 2.0], ["rider", func(k: Kit) -> Array: return Sites.rider(k, 0), 0.6]]
	var n := 0
	for index: int in _boxes_on(lie, ["small"]):
		if n >= pieces.size(): break
		var box: Array = _map.data.boxes[index]
		var at := Vector3(float(box[0]), 0, float(box[2]))
		var piece: Array = pieces[n]
		var face := ((lie.c as Vector3) - at)
		face.y = 0.0
		if face.length() < 0.5: face = lie.inward
		_replace_box(index)
		if _stand(piece[0], piece[0], piece[1], at, face.normalized(), float(piece[2]), TALL, where, false): n += 1
	# The fence, with a way in from each road it faces.
	for side: Dictionary in lie.sides:
		var gates: Array = []
		if float(side.road) > 0.0: gates.append(_dice.randf_range(-float(side.span) * 0.4, float(side.span) * 0.4))
		for run: Vector2 in _open_stretches(lie, side, 0.45, true):
			var pieces_of: Array = [run]
			for g: float in gates:
				var split: Array = []
				for r: Vector2 in pieces_of:
					if g > r.x + 1.6 and g < r.y - 1.6:
						split.append(Vector2(r.x, g - 1.1))
						split.append(Vector2(g + 1.1, r.y))
						for k: float in [-0.5, 0.5]:
							var stop: Vector3 = (lie.c as Vector3) + (side.out as Vector3) * (float(side.half) - 0.45) + (side.across as Vector3) * (g + k)
							_stand("car stop", "car stop", Callable(Pieces, "car_stop"), stop, side.out, 0.1, LOW, where, false)
					else: split.append(r)
				pieces_of = split
			for r: Vector2 in pieces_of:
				if r.y - r.x < 1.2: continue
				var a: Vector3 = (lie.c as Vector3) + (side.out as Vector3) * (float(side.half) - 0.45) + (side.across as Vector3) * r.x
				var b: Vector3 = (lie.c as Vector3) + (side.out as Vector3) * (float(side.half) - 0.45) + (side.across as Vector3) * r.y
				_boundary("park rails", a, b, -(side.out as Vector3))
	var wide := float(lie.wide)
	var deep := float(lie.deep)
	for i: int in 2:
		_stand("bench", "bench", Callable(Sites, "bench"), _spot(lie, (-0.3 + 0.6 * float(i)) * wide + _dice.randf_range(-1, 1), deep - 1.4), -(lie.inward as Vector3), 0.85, LOW, where)
	if _dice.randf() < 0.6: _prop("bin", _spot(lie, wide * 0.5 - 1.5, deep - 1.6), -(lie.inward as Vector3), where)


# ---- drawing ------------------------------------------------------------------------------

func _commit() -> void:
	for key: Vector3i in _cells:
		var kit: Kit = _cells[key]
		if kit.v.is_empty(): continue
		_triangles += kit.triangles()
		var node := MeshInstance3D.new()
		node.name = "Ground_%d_%d_%d" % [key.x, key.y, key.z]
		node.mesh = kit.mesh(_stuff)
		node.position = Vector3((float(key.x) + 0.5) * CELL, 0, (float(key.y) + 0.5) * CELL)
		node.visibility_range_end = float(REACH[key.z])
		node.visibility_range_end_margin = FADE
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if key.z == LOW: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	var grass := ShaderMaterial.new()
	grass.shader = GRASS
	grass.set_shader_parameter("fade_from", 34.0)
	grass.set_shader_parameter("fade_to", 52.0)
	var tuft: Mesh = _green.tuft_mesh()
	var tufts := 0
	for key: Array in _weeds:
		var middle := Vector3((float(key[0]) + 0.5) * WEED_CELL, 0, (float(key[1]) + 0.5) * WEED_CELL)
		var node := MultiMeshInstance3D.new()
		node.name = "Weeds_%d_%d" % [key[0], key[1]]
		node.multimesh = _green.many(tuft, _green.pack(_weeds[key], middle))
		node.material_override = grass
		node.position = middle
		node.visibility_range_end = 100.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(node)
		tufts += (_weeds[key] as Array).size()
	_counts["weed tufts"] = tufts
	report_cells = _cells.size()
	_cells.clear()
	_library.clear()
