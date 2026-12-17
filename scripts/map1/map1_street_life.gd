extends Node3D
## What people left in Map 1's streets (2026-12-15). The city was cleared in a day, weeks ago:
## cars still stand at the kerb and in carports, some where the traffic stopped, a few with a
## door open; bicycles lean where they were leant; the drinks machines are still on.
##
## What each thing looks like is cut in map1_prop_vehicle.gd, map1_prop_street.gd and
## map1_prop_sites.gd. This file decides where it stands, and keeps these rules:
##   - a thing has a reason to be where it is: against a wall, at a shop's front, by a door, in
##     a bay, at a kerb;
##   - nothing stands in a doorway or a gate's way in, at a lowered kerb, in a side street's
##     mouth, on another thing or in a building (`_clear`, which knows all of them);
##   - on a built footway at least WALK metres stay open between the kerb and what stands there;
##   - one seed, so the city is the same every time.
##
## How it is drawn: the things of one CELL square are one mesh in three bands of distance (small,
## middling, tall), so a street costs a few draws. A car is a node of its own, whole near by and
## a plain body further off under it; the whole one fades out over the plain one.

const Kit := preload("res://scripts/map1/map1_prop_kit.gd")
const Vehicle := preload("res://scripts/map1/map1_prop_vehicle.gd")
const Props := preload("res://scripts/map1/map1_prop_street.gd")
const Sites := preload("res://scripts/map1/map1_prop_sites.gd")
const Street := preload("res://scripts/map1/map1_street.gd")
const PRINTS := "res://assets/shinrai/map1_props/prints.res"

const SEED := 20501215
const WALK := 0.9
const CELL := 64.0
const REACH := [85.0, 165.0, 330.0]      # how far each band is drawn, from a cell's middle
const FADE := 18.0
const CAR_NEAR := 46.0
const CAR_FAR := 620.0

const SMALL := 0
const MIDDLE := 1
const TALL := 2
const BAND := {
	"papers": SMALL, "leaves": SMALL, "litter": SMALL, "belongings": SMALL, "bag": SMALL, "suitcase down": SMALL, "pot": SMALL, "stool": SMALL, "umbrellas": SMALL,
	"vending": TALL, "nobori": TALL, "hydrant sign": TALL, "stop sign": TALL, "post box": TALL, "cabinet": TALL,
}
## What a person bumps into: how much of its size is solid.
const SOLID := {
	"vending": Vector3(1, 1, 1), "can bin": Vector3(1, 1, 1), "crates": Vector3(1, 1, 1), "bin": Vector3(0.9, 1, 0.9), "barrier": Vector3(0.95, 1, 0.6), "a board": Vector3(1, 1, 0.8),
	"boxes": Vector3(0.95, 0.4, 0.8), "post box": Vector3(1, 1, 1), "hydrant sign": Vector3(0.1, 1, 0.3), "stop sign": Vector3(0.08, 1, 0.3), "gas bottles": Vector3(1, 1, 1),
	"cabinet": Vector3(1, 1, 1), "bicycle": Vector3(0.95, 0.9, 0.3), "refuse": Vector3(0.8, 0.5, 0.7), "pots": Vector3(0.95, 0.35, 0.6), "cone": Vector3(0.5, 1, 0.5), "suitcase": Vector3(0.95, 0.66, 0.9),
}
const CAR_PAINT: Array[Color] = [Color(0.72, 0.72, 0.70), Color(0.72, 0.72, 0.70), Color(0.66, 0.64, 0.58), Color(0.47, 0.48, 0.49), Color(0.47, 0.48, 0.49), Color(0.07, 0.07, 0.08), Color(0.20, 0.21, 0.22), Color(0.48, 0.55, 0.56), Color(0.13, 0.18, 0.28), Color(0.34, 0.10, 0.10), Color(0.33, 0.35, 0.29), Color(0.42, 0.36, 0.28)]
const PLATES := {"kei": [1, 2, 4, 5, 6, 8, 9, 11, 12], "white": [0, 3, 7, 10, 13], "goods": [15, 15, 14]}

var report := {}
## Everything that was stood somewhere: {what, at, yaw, size, where}. For the checks.
var placed: Array = []
var cars: Array = []
## The ways in that are kept open: {c, x, hx, hz, what}. For the checks.
var ways: Array = []
var stops: Array = []

var _map: Node3D
var _dice := RandomNumberGenerator.new()
var _library := {}
var _cells := {}
var _rects := {}              # a 4 m square -> what stands or must stay open there
var _body: StaticBody3D
var _stuff: ShaderMaterial
var _pane: ShaderMaterial
var _car_stuff: ShaderMaterial
var _car_pane: ShaderMaterial
var _car_meshes := {}
var _houses := {}             # box index -> site, of every house along a built street
var _triangles := 0
var _counts := {}
var _poles: Array = []
var _taken_grid := {}
var _pole_sets: Array = []
var _spent := {"cutting cars": 0, "cutting things": 0, "stamping": 0}      # microseconds, for the report


static func install(map: Node3D) -> Node3D:
	var made := new()
	made.name = "StreetLife"
	map.add_child(made)
	made._build(map)
	return made


func _build(map: Node3D) -> void:
	_map = map
	if not ResourceLoader.exists(PRINTS) or map.world == null: return
	_dice.seed = SEED
	_more.seed = SEED + 77
	_round2 = not "--no-street-round2" in OS.get_cmdline_user_args()
	var clock := Time.get_ticks_msec()
	var times := {}
	_body = StaticBody3D.new()
	_body.name = "StreetLifeBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	_materials()
	_know_the_place()
	times["know"] = Time.get_ticks_msec() - clock
	clock = Time.get_ticks_msec()
	_blockers()
	_tram_stops()
	_sites()
	_lots()
	_carports()
	_street_cars()
	_road_cars()
	times["cars_sites"] = Time.get_ticks_msec() - clock
	clock = Time.get_ticks_msec()
	_signs()
	_shop_fronts()
	_house_fronts()
	_machines()
	_street_things()
	times["props"] = Time.get_ticks_msec() - clock
	clock = Time.get_ticks_msec()
	if _round2:
		_lane_cars()
		_works()
		_crashes()
		_police_spots()
		_shop_signs()
		_route_debris()
	times["works, wrecks, signs"] = Time.get_ticks_msec() - clock
	clock = Time.get_ticks_msec()
	_overhead()
	times["overhead"] = Time.get_ticks_msec() - clock
	clock = Time.get_ticks_msec()
	_commit()
	add_child(_body)
	times["commit"] = Time.get_ticks_msec() - clock
	for what: String in _spent: times[what] = int(_spent[what]) / 1000
	report = {"cars": cars.size(), "things": placed.size(), "counts": _counts, "cell_triangles": _triangles, "cells": _cells.size(), "solids": _body.get_child_count(), "poles": _poles.size(), "ms": times, "lights": _lights, "beams": _beams, "seen_at": _seen_at}


func _materials() -> void:
	var prints: Texture2D = load(PRINTS)
	var dark := 1.0 if Street.lamps_lit else 0.0
	_stuff = ShaderMaterial.new()
	_stuff.shader = load("res://scripts/map1/map1_prop.gdshader")
	_car_stuff = ShaderMaterial.new()
	_car_stuff.shader = load("res://scripts/map1/map1_prop_car.gdshader")
	for skin: ShaderMaterial in [_stuff, _car_stuff]:
		skin.set_shader_parameter("prints", prints)
		skin.set_shader_parameter("after_dark", dark)
	_pane = ShaderMaterial.new()
	_pane.shader = load("res://scripts/map1/map1_prop_glass.gdshader")
	_pane.set_shader_parameter("clear", 0.82)
	_car_pane = ShaderMaterial.new()
	_car_pane.shader = _pane.shader


# ---- knowing what is there ----------------------------------------------------------------

## Everything already standing and every way in that must stay open.
func _know_the_place() -> void:
	for entry: Array in _map.taken: _note_taken(entry)
	_keep_walking_line()
	# The fixtures of the other street files, by the shapes they gave themselves.
	for child: Node in _map.get_children():
		if child == self or child == _map.solids or child == _map.ground_body or child == _map.tree_trunks or child == _map.world or child == _map.player: continue
		for found: Node in child.find_children("*", "CollisionShape3D", true, false):
			var shape := (found as CollisionShape3D).shape
			var size := Vector3.ZERO
			if shape is BoxShape3D: size = (shape as BoxShape3D).size
			elif shape is CylinderShape3D: size = Vector3((shape as CylinderShape3D).radius * 2.0, (shape as CylinderShape3D).height, (shape as CylinderShape3D).radius * 2.0)
			else: continue
			var at := (found as CollisionShape3D).global_transform
			var foot: float = _map.ground_height(at.origin.x, at.origin.z)
			var up := absf(at.basis.x.y) * size.x * 0.5 + absf(at.basis.y.y) * size.y * 0.5 + absf(at.basis.z.y) * size.z * 0.5
			if at.origin.y + up < foot + 0.2 or at.origin.y - up > foot + 2.2 or maxf(size.x, size.z) > 14.0: continue
			_rect(Vector2(at.origin.x, at.origin.z), at.basis.x, size.x * 0.5, size.z * 0.5, "fixture")
	for tree: Array in _map.data.trees: _rect(Vector2(float(tree[0]), float(tree[1])), Vector3.RIGHT, 0.4, 0.4, "tree")
	var seen := {}
	for street: Node3D in _map.street_edges:
		for s: float in street.poles:
			var foot: Vector3 = street.at(s, float(street.pole_out))
			_rect(Vector2(foot.x, foot.z), street.at(s + 1.0, 0.0) - street.at(s, 0.0), 0.24, 0.24, "pole")
		for drop: Vector2 in street.drops:
			var middle: Vector3 = street.at((drop.x + drop.y) * 0.5, float(street.half) + float(street.footway_wide) * 0.5 - 1.1)
			_way(middle, street.at(drop.y + 0.01, 0.0) - street.at(drop.x, 0.0), (drop.y - drop.x) * 0.5 + 1.2, float(street.footway_wide) * 0.5 + 1.4, "lowered kerb")
		var edge: Dictionary = street.get_meta("edge")
		if bool(street.is_round) or seen.has(edge.name): continue
		seen[edge.name] = true
		for crossing: Dictionary in edge.get("crossings", []):
			for entry: Dictionary in crossing.sides:
				if not is_equal_approx(float(entry.side), float(street.side)) and float(entry.side) * float(street.side) < 0.0: pass
				var mid := (float(entry.from) + float(entry.to)) * 0.5
				var off := float(street.half) + float(street.footway_wide) * 0.5
				_way(street.at(mid, off * (1.0 if is_equal_approx(float(entry.side), float(street.side)) else -1.0)), street.at(mid + 1.0, 0.0) - street.at(mid, 0.0), (float(entry.to) - float(entry.from)) * 0.5 + 1.0, off + 1.0, "side street")
		for index: int in _map._houses_near(edge): _know_house(index)
	for index: int in _map.world.businesses:
		if (_map.world.candidates as PackedInt32Array).has(index): _know_house(index)
	# The doors of the buildings nobody can go into, and of their shop fronts.
	var facades := _map.get_node_or_null("Facades")
	if facades != null:
		for unit: Array in facades.placed:
			if str(unit[1]) != "door": continue
			var foot: Vector3 = unit[2]
			var out: Vector3 = unit[3]
			_way(foot + out * 1.2, out.cross(Vector3.UP), 1.1, 1.4, "street door")
	var tenants := _map.get_node_or_null("TallShopfronts")
	if tenants != null:
		for tenant: Node in tenants.get_children():
			if not tenant is Node3D: continue
			var out := (tenant as Node3D).global_basis.z.normalized()
			var wide := float(tenant.get("frontage")) if tenant.get("frontage") != null else 5.0
			_way((tenant as Node3D).global_position + out * 0.8 - out.cross(Vector3.UP) * wide * -0.31, out.cross(Vector3.UP), 1.1, 1.2, "shop door")


## The walking line the long run is checked along (tests/probe_map1_world.gd `_long_walk`): east
## on the long road, down the lane, west, up the lane and along the house street. Nothing of this
## layer stands within 1.3 m of it, so a body can get round the whole loop without steering.
const WALKING_LINE := [Vector2(30.0, 411.0), Vector2(92.0, 411.0), Vector2(224.5, 411.0), Vector2(224.5, 493.0), Vector2(83.0, 493.0), Vector2(83.0, 447.0), Vector2(92.0, 447.0), Vector2(92.0, 411.0)]

func _keep_walking_line() -> void:
	for i: int in WALKING_LINE.size() - 1:
		var a: Vector2 = WALKING_LINE[i]
		var b: Vector2 = WALKING_LINE[i + 1]
		var mid := (a + b) * 0.5
		_way(Vector3(mid.x, 0, mid.y), Vector3(b.x - a.x, 0, b.y - a.y), a.distance_to(b) * 0.5 + 1.3, 1.3, "walking line")


func _know_house(index: int) -> void:
	if _houses.has(index): return
	var site: Dictionary = _map.world.site(index)
	if not bool(site.ok): return
	_houses[index] = site
	var frame: Transform3D = site.frame
	var door := float(site.spec.doors[0].at)
	var gap := float(_map.footway_gap(frame * Vector3(door, 0, 0)))
	var reach := clampf((gap if is_finite(gap) and gap > 0.0 else 2.2) + 1.0, 1.8, 6.5)
	_way(frame * Vector3(door, 0, 0.3 - (reach + 0.3) * 0.5), frame.basis.x, 1.0, (reach + 0.3) * 0.5, "front door")
	# What the house itself has standing outside: walls, hedges, its own bicycles, its signs.
	var size: Vector2 = site.size
	for block: Array in site.spec.get("blocks", []):
		var c: Vector3 = block[0]
		var b: Vector3 = block[1]
		if c.y - b.y * 0.5 > 1.9 or c.y + b.y * 0.5 < 0.06: continue
		if c.z > 0.1 and c.z < size.y - 0.1 and c.x > 0.1 and c.x < size.x - 0.1: continue
		var turn := float(block[4]) if block.size() > 4 and (block[4] is float or block[4] is int) else 0.0
		var at := frame * c
		_rect(Vector2(at.x, at.z), frame.basis * Basis(Vector3.UP, turn) * Vector3.RIGHT, b.x * 0.5, b.z * 0.5, "house")


func _note_taken(entry: Array) -> void:
	var at: Vector3 = entry[0]
	if at.y > float(_map.ground_height(at.x, at.z)) + 2.3: return
	_rect(Vector2(at.x, at.z), Vector3.RIGHT, float(entry[1]) * 0.8, float(entry[1]) * 0.8, "taken")


func _rect(c: Vector2, along: Vector3, hx: float, hz: float, what: String) -> Dictionary:
	var flat := Vector2(along.x, along.z).normalized()
	var made := {"c": c, "x": flat if flat.length_squared() > 0.5 else Vector2.RIGHT, "hx": hx, "hz": hz, "what": what}
	var x: Vector2 = made.x
	var reach := Vector2(absf(x.x) * hx + absf(x.y) * hz, absf(x.y) * hx + absf(x.x) * hz)
	for i: int in range(floori((c.x - reach.x) / 4.0), floori((c.x + reach.x) / 4.0) + 1):
		for j: int in range(floori((c.y - reach.y) / 4.0), floori((c.y + reach.y) / 4.0) + 1):
			var key := Vector2i(i, j)
			if not _rects.has(key): _rects[key] = []
			(_rects[key] as Array).append(made)
	return made


func _way(at: Vector3, along: Vector3, hx: float, hz: float, what: String) -> void:
	ways.append(_rect(Vector2(at.x, at.z), along, hx, hz, what))


static func _apart(a: Dictionary, b: Dictionary, room: float) -> bool:
	var d: Vector2 = (b.c as Vector2) - (a.c as Vector2)
	for which: Dictionary in [a, b]:
		var x: Vector2 = which.x
		for axis: Vector2 in [x, Vector2(-x.y, x.x)]:
			var ra := absf(axis.dot(a.x)) * float(a.hx) + absf(axis.dot(Vector2(-a.x.y, a.x.x))) * float(a.hz)
			var rb := absf(axis.dot(b.x)) * float(b.hx) + absf(axis.dot(Vector2(-b.x.y, b.x.x))) * float(b.hz)
			if absf(d.dot(axis)) > ra + rb + room: return true
	return false


## Whether a box of ground is free: no building, nothing standing, no way in. `skip` is a house
## whose own outline may be come up to (its wall is the thing leant on).
func _clear(at: Vector3, along: Vector3, hx: float, hz: float, room := 0.04, skip := -1, pass_ways := false) -> bool:
	var flat := Vector2(along.x, along.z).normalized()
	var mine := {"c": Vector2(at.x, at.z), "x": flat, "hx": hx, "hz": hz}
	var side := Vector2(-flat.y, flat.x)
	var across := maxi(2, ceili(hx / 0.7))
	var deep := maxi(2, ceili(hz / 0.7))
	for i: int in across + 1:
		for j: int in deep + 1:
			var p: Vector2 = mine.c + flat * lerpf(-hx, hx, float(i) / float(across)) + side * lerpf(-hz, hz, float(j) / float(deep))
			if _map.world.solid_at(p.x, p.y, skip): return false
	var reach := Vector2(absf(flat.x) * hx + absf(flat.y) * hz, absf(flat.y) * hx + absf(flat.x) * hz)
	for i: int in range(floori((at.x - reach.x - room) / 4.0), floori((at.x + reach.x + room) / 4.0) + 1):
		for j: int in range(floori((at.z - reach.y - room) / 4.0), floori((at.z + reach.y + room) / 4.0) + 1):
			for other: Dictionary in _rects.get(Vector2i(i, j), []):
				if pass_ways and other.what == "lowered kerb": continue
				if not _apart(mine, other, room): return false
	return true


## No building anywhere under a box, asked every 30 cm: `_clear` asks about every 0.7 m, and a
## building's corner can come in between (one cafe table stood 4 cm into a wall that way).
func _solid_free(at: Vector3, along: Vector3, hx: float, hz: float) -> bool:
	var flat := Vector3(along.x, 0, along.z).normalized()
	var side := Vector3(-flat.z, 0, flat.x)
	var across := maxi(2, ceili(hx * 2.0 / 0.3))
	var deep := maxi(2, ceili(hz * 2.0 / 0.3))
	for i: int in across + 1:
		for j: int in deep + 1:
			var p := at + flat * lerpf(-hx, hx, float(i) / float(across)) + side * lerpf(-hz, hz, float(j) / float(deep))
			if _map.world.solid_at(p.x, p.z): return false
	return true


## The footway a point lies on: [street, along, out], or [] for none.
func _footway_at(p: Vector3, slack := 0.0) -> Array:
	for entry: Array in _map._gap_reach:
		if p.x < float(entry[1]) - slack or p.x > float(entry[3]) + slack or p.z < float(entry[2]) - slack or p.z > float(entry[4]) + slack: continue
		var found := _on_footway_of(entry[0], p, slack)
		if not found.is_empty(): return found
	# (A bent street has no box in that list and is always asked: leaving these out is what put
	# ~70 leaves, papers and bags 13 cm down in the paving of the bent streets.)
	if _always_boxes.is_empty(): _box_always()
	for entry: Array in _always_boxes:
		if p.x < float(entry[1]) - slack or p.x > float(entry[3]) + slack or p.z < float(entry[2]) - slack or p.z > float(entry[4]) + slack: continue
		var found := _on_footway_of(entry[0], p, slack)
		if not found.is_empty(): return found
	return []


## Boxes round the bent streets (the map keeps none for them): every point of the centre line
## grown by the footway's far side and a metre, which a bend cannot get past.
var _always_boxes: Array = []

func _box_always() -> void:
	_always_boxes.append([null, INF, INF, -INF, -INF])
	for street: Node3D in _map._gap_always:
		var pts: Array = (street.get_meta("edge", {}) as Dictionary).get("points", [])
		var reach := float(street.half) + float(street.footway_wide) + 1.5
		if pts.is_empty() or bool(street.is_round):
			_always_boxes.append([street, -INF, -INF, INF, INF])
			continue
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for q: Array in pts:
			low = low.min(Vector2(float(q[0]), float(q[1])))
			high = high.max(Vector2(float(q[0]), float(q[1])))
		_always_boxes.append([street, low.x - reach, low.y - reach, high.x + reach, high.y + reach])


func _on_footway_of(street: Node3D, p: Vector3, slack: float) -> Array:
	var out := float(street.out_of(p))
	if out < float(street.half) or out > float(street.half) + float(street.footway_wide) + slack: return []
	var s := float(street.along_of(p))
	if not bool(street.beside(p, s)): return []
	for run: Vector2 in street.runs:
		if s >= run.x and s <= run.y: return [street, s, out]
	return []


## The top of whatever a thing stands on there: footway, forecourt, road or bare ground.
func _ground(p: Vector3) -> float:
	var on := _footway_at(p)
	if not on.is_empty(): return float((on[0] as Node3D).top(on[1]))
	return float(_map.ground_height(p.x, p.z)) + float(_map.paving_lift(p.x, p.z))


const PAVEMENT := [Color8(148, 146, 140), Color8(150, 150, 148)]

## 0 neither, 1 the carriageway, 2 a pavement, as the ground picture has it.
func _painted(x: float, z: float) -> int:
	if not _map.world.road_at(x, z): return 0
	var image: Image = _map.ground_image
	var pixel := image.get_pixel(clampi(int(x - _map.frame.position.x), 0, image.get_width() - 1), clampi(int(z - _map.frame.position.y), 0, image.get_height() - 1))
	for pale: Color in PAVEMENT:
		if absi(pixel.r8 - pale.r8) < 3 and absi(pixel.g8 - pale.g8) < 3 and absi(pixel.b8 - pale.b8) < 3: return 2
	return 1


func _picture(x: float, z: float) -> Color:
	var image: Image = _map.ground_image
	return image.get_pixel(clampi(int(x - _map.frame.position.x), 0, image.get_width() - 1), clampi(int(z - _map.frame.position.y), 0, image.get_height() - 1))


# ---- standing things ----------------------------------------------------------------------

func _cut(what: String, variant: int) -> Kit:
	var key := "%s %d" % [what, variant]
	if not _library.has(key):
		var began := Time.get_ticks_usec()
		_library[key] = Props.make(what, variant)
		_spent["cutting things"] += Time.get_ticks_usec() - began
	return _library[key]


const VARIANTS := {"bicycle": 12, "bicycle down": 4, "vending": 8, "crates": 6, "pot": 12, "pots": 8, "refuse": 4, "bin": 3, "a board": 7, "nobori": 10, "boxes": 6, "suitcase": 4, "suitcase down": 4, "bag": 3, "belongings": 6, "papers": 5, "leaves": 8, "litter": 4, "stool": 3, "cabinet": 2, "can bin": 2}

func _band(at: Vector3, band: int) -> Kit:
	var key := Vector3i(floori(at.x / CELL), floori(at.z / CELL), band)
	if not _cells.has(key): _cells[key] = Kit.new()
	return _cells[key]


func _origin(at: Vector3) -> Vector3:
	return Vector3((floorf(at.x / CELL) + 0.5) * CELL, 0.0, (floorf(at.z / CELL) + 0.5) * CELL)


## Copies a cut thing into its cell.
func _stamp(made: Kit, spot: Transform3D, band: int) -> void:
	var cell := _band(spot.origin, band)
	var local := Transform3D(spot.basis, spot.origin - _origin(spot.origin))
	var began := Time.get_ticks_usec()
	cell.stamp(made, local)
	if made.glass != null: cell.pane().stamp(made.glass, local)
	_spent["stamping"] += Time.get_ticks_usec() - began


## Stands `what` at `at` (its y is worked out), its front towards `facing`, if there is room.
func _put(what: String, at: Vector3, facing: Vector3, where: String, variant := -1, room := 0.04, skip := -1, y := NAN) -> bool:
	var size: Vector3 = Props.SIZES[what]
	var flat := Vector3(facing.x, 0, facing.z).normalized()
	var along := Vector3.UP.cross(flat)
	# A residential footway under 2 m is kept clear of anything solid: on a street like that the
	# bicycles, cabinets and pots stand on the plots, and a walker must get down its whole length.
	if SOLID.has(what):
		var on := _footway_at(at)
		if not on.is_empty() and float((on[0] as Node3D).footway_wide) < 2.0: return false
	if not _clear(at, along, size.x * 0.5, size.z * 0.5, room, skip): return false
	if variant < 0: variant = _dice.randi() % int(VARIANTS.get(what, 1))
	var foot := Vector3(at.x, y if not is_nan(y) else _ground(at), at.z)
	var basis := Basis(along, Vector3.UP, flat)
	_stamp(_cut(what, variant), Transform3D(basis, foot), int(BAND.get(what, MIDDLE)))
	if not what in ["papers", "leaves", "litter"]: _rect(Vector2(at.x, at.z), along, size.x * 0.5, size.z * 0.5, what)
	if SOLID.has(what):
		var part: Vector3 = SOLID[what]
		_box(Transform3D(basis, foot + Vector3.UP * size.y * part.y * 0.5), size * part)
	(_map.taken as Array).append([foot, maxf(size.x, size.z) * 0.5])
	placed.append({"what": what, "at": foot, "along": along, "size": size, "where": where})
	_counts[what] = int(_counts.get(what, 0)) + 1
	# A drinks machine is the brightest thing left in a street after dark: its window lights the
	# ground in front of it and the wall it stands against.
	if what == "vending": _glow(foot + flat * 0.62 + Vector3.UP * 1.2, Color(0.84, 0.92, 1.0), 1.25, 4.2)
	return true


func _box(at: Transform3D, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = at
	_body.add_child(shape)


func _built_piece(made: Kit, solids: Array, spot: Transform3D, band: int, what: String, size: Vector2) -> void:
	_stamp(made, spot, band)
	for solid: Array in solids: _box(spot * Transform3D(Basis(Vector3.UP, float(solid[2])), solid[0]), solid[1])
	_rect(Vector2(spot.origin.x, spot.origin.z), spot.basis.x, size.x * 0.5, size.y * 0.5, what)
	(_map.taken as Array).append([spot.origin, maxf(size.x, size.y) * 0.5])
	placed.append({"what": what, "at": spot.origin, "along": spot.basis.x, "size": Vector3(size.x, 1.0, size.y), "where": "site"})
	_counts[what] = int(_counts.get(what, 0)) + 1


# ---- cars ---------------------------------------------------------------------------------

const CAR_SIZE := {"tall wagon": Vector2(3.40, 1.70), "box van": Vector2(3.40, 1.70), "hatchback": Vector2(3.95, 1.92), "delivery van": Vector2(5.20, 2.12), "kei truck": Vector2(3.40, 1.72), "box truck": Vector2(7.32, 2.30), "town bus": Vector2(10.6, 2.72)}

func _car_mesh(kind: String, far: bool, open: bool, wreck := 0) -> ArrayMesh:
	var key := "%s %s %s %d" % [kind, far, open, wreck]
	if not _car_meshes.has(key):
		var began := Time.get_ticks_usec()
		var made := Vehicle.make(kind, far, open)
		if wreck != 0: Vehicle.crumple(made, kind, wreck)
		_car_meshes[key] = made.mesh(_car_stuff, _car_pane)
		_spent["cutting cars"] += Time.get_ticks_usec() - began
	return _car_meshes[key]


## Whether a car's footprint stays off every car stood so far.
func _cars_clear(at: Vector3, along: Vector3, hx: float, hz: float, room: float) -> bool:
	var flat := Vector2(along.x, along.z).normalized()
	var mine := {"c": Vector2(at.x, at.z), "x": flat, "hx": hx, "hz": hz}
	var reach := hx + hz + room
	for i: int in range(floori((at.x - reach) / 4.0), floori((at.x + reach) / 4.0) + 1):
		for j: int in range(floori((at.z - reach) / 4.0), floori((at.z + reach) / 4.0) + 1):
			for other: Dictionary in _rects.get(Vector2i(i, j), []):
				if other.what == "car" and not _apart(mine, other, room): return false
	return true


const LAMPS_OFF := 0
const HEAD_ON := 1
const HAZARDS := 2
var _beams := 0

## A car left with its lamps on: its sidelights and tail lamps lit, or its hazards going. After
## dark one with its headlamps on throws them up the road (a few dozen at most in the city).
func _lamps(which: int, mode: int) -> void:
	if not _round2: return
	var car: Dictionary = cars[which]
	car["lamps"] = mode
	for node: MeshInstance3D in car.nodes: node.set_instance_shader_parameter("lamps", float(mode))
	_counts["lamps left on" if mode == HEAD_ON else "hazards left on"] = int(_counts.get("lamps left on" if mode == HEAD_ON else "hazards left on", 0)) + 1
	if mode != HEAD_ON or not Street.lamps_lit or _beams >= 40: return
	_beams += 1
	var spot: Transform3D = car.at
	var front := float(Vehicle.KINDS[car.kind].get("middle", 0.0)) + float(Vehicle.KINDS[car.kind].long) * 0.5
	var beam := SpotLight3D.new()
	beam.name = "Headlamps_%d" % which
	# (Down the road ahead of it and a little down, as dipped beams are set.)
	beam.transform = spot * Transform3D(Basis.looking_at(Vector3(1.0, -0.09, 0.0)), Vector3(front + 0.05, 0.68, 0.0))
	beam.light_color = Color(1.0, 0.93, 0.82)
	beam.light_energy = 3.2
	beam.spot_range = 22.0
	beam.spot_angle = 30.0
	beam.spot_angle_attenuation = 1.6
	beam.spot_attenuation = 1.1
	beam.shadow_enabled = false
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 110.0
	beam.distance_fade_length = 30.0
	add_child(beam)


## Stands a car with its nose towards `nose`, sat on the ground under its four wheels.
func _car(kind: String, at: Vector3, nose: Vector3, where: String, open := false, room := 0.15, sure := false, lift := 0.0, wreck := 0) -> bool:
	var size: Vector2 = CAR_SIZE[kind]
	var along := Vector3(nose.x, 0, nose.z).normalized()
	var right := along.cross(Vector3.UP)
	if not sure:
		if not _clear(at, along, size.x * 0.5, size.y * 0.5, room): return false
		if open and not _clear(at + right * (size.y * 0.5 + 0.35) + along * 0.5, along, 0.7, 0.4, 0.05): return false
	var base := float(Vehicle.KINDS[kind].wheels[0]) * 0.9
	var heights: Array[float] = []
	for p: Vector3 in [at + along * base + right * 0.65, at + along * base - right * 0.65, at - along * base + right * 0.65, at - along * base - right * 0.65]: heights.append(float(_map.ground_height(p.x, p.z)))
	var ahead := (along * base * 2.0 + Vector3.UP * ((heights[0] + heights[1]) - (heights[2] + heights[3])) * 0.5).normalized()
	var across := (right * 1.3 + Vector3.UP * ((heights[0] + heights[2]) - (heights[1] + heights[3])) * 0.5).normalized()
	var up := across.cross(ahead).normalized()
	var spot := Transform3D(Basis(ahead, up, ahead.cross(up)), Vector3(at.x, (heights[0] + heights[1] + heights[2] + heights[3]) * 0.25 + lift, at.z))
	var kei: bool = kind in ["tall wagon", "box van", "kei truck"]
	var goods: bool = kind in ["box truck", "town bus", "delivery van"]
	var paint := CAR_PAINT[_dice.randi() % CAR_PAINT.size()]
	if kind == "kei truck" or kind == "delivery van" or (kind == "box van" and _dice.randf() < 0.6): paint = CAR_PAINT[[0, 0, 3][_dice.randi() % 3]]
	if kind == "town bus": paint = [Color(0.62, 0.60, 0.52), Color(0.60, 0.63, 0.60)][_dice.randi() % 2]
	if kind == "box truck": paint = [Color(0.16, 0.26, 0.40), Color(0.70, 0.70, 0.68), Color(0.22, 0.32, 0.30)][_dice.randi() % 3]
	var plates: Array = PLATES.kei if kei else (PLATES.goods if goods else PLATES.white)
	var plate := float(plates[_dice.randi() % plates.size()])
	var dust := _dice.randf_range(0.28, 0.62)
	var reach := CAR_NEAR + (14.0 if size.x > 6.0 else 0.0)
	var nodes: Array[MeshInstance3D] = []
	for far: bool in [false, true]:
		var node := MeshInstance3D.new()
		node.name = "%s_%d%s" % [kind.to_pascal_case(), cars.size(), "_far" if far else ""]
		node.mesh = _car_mesh(kind, far, open, wreck)
		node.transform = spot
		node.set_instance_shader_parameter("paint", paint)
		node.set_instance_shader_parameter("plate_number", plate)
		node.set_instance_shader_parameter("dust", dust)
		if far:
			node.transform = spot * Transform3D(Basis.from_scale(Vector3(0.994, 0.994, 0.985)), Vector3.ZERO)
			node.visibility_range_begin = reach - 9.0
			node.visibility_range_end = CAR_FAR
		else:
			node.visibility_range_end = reach
			node.visibility_range_end_margin = 7.0
			node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(node)
		nodes.append(node)
	for solid: Array in Vehicle.solids(kind): _box(spot * Transform3D(Basis.IDENTITY, solid[0]), solid[1])
	_rect(Vector2(at.x, at.z), along, size.x * 0.5, size.y * 0.5, "car")
	if open:
		var leaf := at + right * (size.y * 0.5 + 0.35) + along * 0.5
		_rect(Vector2(leaf.x, leaf.z), along, 0.7, 0.4, "car door")
	(_map.taken as Array).append([spot.origin, size.x * 0.5])
	cars.append({"kind": kind, "at": spot, "size": size, "where": where, "open": open, "nodes": nodes, "lamps": LAMPS_OFF})
	_counts[kind] = int(_counts.get(kind, 0)) + 1
	return true


func _small_car(roll: float) -> String:
	return "tall wagon" if roll < 0.40 else ("hatchback" if roll < 0.68 else ("box van" if roll < 0.87 else "kei truck"))


## The plan's road blocks: what were grey boxes are a bus, a truck or a van, each where its box
## was. Their boxes are no longer drawn or solid; the vehicle is.
func _blockers() -> void:
	var kinds: Array = _map.data.kinds
	for index: int in (_map.data.boxes as Array).size():
		var box: Array = _map.data.boxes[index]
		if str(kinds[int(box[7])]) != "vehicle": continue
		var long := float(box[3])
		var turn := Basis(Vector3.UP, deg_to_rad(float(box[6])))
		var nose := turn * Vector3.RIGHT * (1.0 if _dice.randf() < 0.5 else -1.0)
		# (A bus only where the box is as long as one: in a shorter box it ran into the next vehicle.)
		var kind := "town bus" if long >= 10.4 else ("box truck" if long > 7.0 else ("delivery van" if _dice.randf() < 0.6 else _small_car(_dice.randf())))
		if long > 9.0 and _dice.randf() < 0.35: kind = "box truck"
		_map.set_box_drawn(index, false)
		_map.set_box_solid(index, false)
		# Two of the plan's boxes stand nose to tail closer than a bus and a van are long: the
		# vehicle that fits there is the next smaller one, not one driven into the other.
		var middle := Vector3(float(box[0]), 0, float(box[2]))
		for smaller: String in [kind, "box truck", "delivery van", "hatchback", "tall wagon"]:
			if CAR_SIZE[smaller].x > CAR_SIZE[kind].x + 0.01: continue
			kind = smaller
			if _cars_clear(middle, nose, CAR_SIZE[smaller].x * 0.5, CAR_SIZE[smaller].y * 0.5, 0.25): break
		_car(kind, middle, nose, "road block", kind in ["tall wagon", "hatchback", "box van"] and _dice.randf() < 0.5, 0.0, true)
		# (Stopped where the queue stopped, and left with its hazards going.)
		if _more.randf() < 0.3: _lamps(cars.size() - 1, HAZARDS)
		if _dice.randf() < 0.5:
			var beside := Vector3(float(box[0]), 0, float(box[2])) + turn * Vector3(_dice.randf_range(-2.0, 2.0), 0, (float(box[5]) * 0.5 + 1.1) * (1.0 if _dice.randf() < 0.5 else -1.0))
			_dropped(beside, nose, "road block")


## What somebody put down and did not pick up again.
func _dropped(at: Vector3, facing: Vector3, where: String) -> void:
	var what: String = ["belongings", "suitcase", "suitcase down", "bag", "belongings", "papers"][_dice.randi() % 6]
	_put(what, at, facing.rotated(Vector3.UP, _dice.randf() * TAU), where)


func _carports() -> void:
	for index: int in _houses:
		var site: Dictionary = _houses[index]
		if not bool(site.on_road) or not "carport" in str(site.features.plot): continue
		if _dice.randf() < 0.25: continue
		for lean: Dictionary in (site.spec as Dictionary).get("lean_tos", []):
			var a: Vector2 = lean.a
			var b: Vector2 = lean.b
			if a.y >= -0.2 or not is_equal_approx(absf(b.x - a.x), 5.0): continue
			var deep := float(lean.run)
			var frame: Transform3D = site.frame
			var at := frame * Vector3((a.x + b.x) * 0.5 + _dice.randf_range(-0.2, 0.2), 0, -0.3 - deep * 0.5 - 0.13)
			var kind: String = ["tall wagon", "box van", "tall wagon"][_dice.randi() % 3]
			if _car(kind, at, frame.basis.x * (1.0 if _dice.randf() < 0.5 else -1.0), "carport", false, 0.0, false, maxf(frame.origin.y - float(_map.ground_height(at.x, at.z)), 0.0)): break


## Cars stood in a piece of open ground that is for cars: in bays, nose in or nose out, with the
## bays' own gaps left where somebody drove off.
func _fill_lot(front: Vector3, inward: Vector3, wide: float, deep: float, where: String) -> int:
	var along := Vector3.UP.cross(inward)
	var bays := floori((wide - 0.3) / 2.5)
	var stood := 0
	if bays <= 0 or deep < 4.4:
		if wide >= 4.2 and deep >= 2.1 and _car(_small_car(_dice.randf()), front + inward * deep * 0.5, along, where): return 1
		return 0
	for row: int in (2 if deep > 15.5 else 1):
		for i: int in bays:
			var across := (float(i) + 0.5) * 2.5 - float(bays) * 1.25
			var back := deep - 2.6 if row == 0 else 2.6
			var at := front + along * across + inward * back
			_bay(at, along, inward if row == 0 else -inward)
			if _dice.randf() < 0.42: continue
			var nose := inward if (_dice.randf() < 0.35) == (row == 0) else -inward
			var kind := _small_car(_dice.randf())
			if _car(kind, at + inward * _dice.randf_range(-0.25, 0.15) + along * _dice.randf_range(-0.12, 0.12), nose.rotated(Vector3.UP, _dice.randf_range(-0.035, 0.035)), where, kind != "kei truck" and _dice.randf() < 0.12): stood += 1
	return stood


## A bay's paint and its wheel stop.
func _bay(at: Vector3, along: Vector3, inward: Vector3) -> void:
	if not _clear(at, along, 1.1, 2.2, 0.0): return
	var y := float(_map.ground_height(at.x, at.z))
	var cell := _band(at, MIDDLE)
	cell.at = Transform3D(Basis(along, Vector3.UP, inward * -1.0), Vector3(at.x, y, at.z) - _origin(at))
	cell.paint(Color(0.56, 0.56, 0.53), Kit.CONCRETE)
	for side: float in [-1.0, 1.0]: cell.quad(Vector3(side * 1.25 - 0.04, 0.012, -2.4), Vector3(side * 1.25 + 0.04, 0.012, -2.4), Vector3(side * 1.25 + 0.04, 0.012, 2.4), Vector3(side * 1.25 - 0.04, 0.012, 2.4), Vector3.UP)
	cell.paint(Color(0.45, 0.45, 0.43), Kit.CONCRETE)
	for side: float in [-0.52, 0.52]: cell.box(Vector3(side, 0.05, -1.75), Vector3(0.58, 0.12, 0.14), 0.02)
	cell.at = Transform3D.IDENTITY


## The side of an open plot its road is on: [middle of that side, the way in, width, depth].
func _road_side(space: Dictionary) -> Array:
	var c := Vector3(float(space.x), 0, float(space.z))
	var w := float(space.w)
	var d := float(space.d)
	var best: Array = []
	var most := -1.0
	for way: Array in [[Vector3(0, 0, 1), w, d], [Vector3(0, 0, -1), w, d], [Vector3(1, 0, 0), d, w], [Vector3(-1, 0, 0), d, w]]:
		var out: Vector3 = way[0]
		var along := Vector3.UP.cross(out)
		var score := 0.0
		for off: float in [-0.3, 0.0, 0.3]:
			for beyond: float in [1.0, 2.5, 4.5, 7.0]:
				var p := c + out * (float(way[2]) * 0.5 + beyond) + along * off * float(way[1])
				if _map.world.solid_at(p.x, p.z): break
				if _map.world.road_at(p.x, p.z):
					score += 1.0 / beyond
					break
		if score > most:
			most = score
			best = [c + out * float(way[2]) * 0.5, -out, float(way[1]), float(way[2])]
	return best


func _lots() -> void:
	for space: Dictionary in _map.data.spaces:
		if str(space.kind) != "coin car park": continue
		if bool(space.get("row_gap", false)):
			# (This one has its bays, locks and machine already: cars only, over the locks.)
			var out := Vector3(float(space.street[0]), 0, float(space.street[1]))
			var right := float(space.w) * 0.5 - 0.48
			var bay := minf(6.0, float(space.d) - 0.16 - 5.0)
			for i: int in [0, 2, 3]:
				var at := Vector3(float(space.x) + right - (4.0 - float(i)) * 2.5 + 1.25, 0, float(space.z) + float(space.d) * 0.5 - bay - 2.45)
				_car(["tall wagon", "hatchback", "box van", "hatchback"][i], at, out if i != 2 else -out, "coin car park", false, 0.0, true, 0.012)
			continue
		var side := _road_side(space)
		_fill_lot(side[0], side[1], side[2], side[3], "coin car park")
	# The car-park grey behind the built footways.
	for street: Node3D in _map.street_edges:
		if bool(street.is_round): continue
		for spot: Dictionary in street.car_parks(2.6):
			var p: Vector3 = spot.at
			var along: Vector3 = (street.at(1.0, 0.0) - street.at(0.0, 0.0)).normalized()
			var out: Vector3 = (street.at(0.0, 1.0) - street.at(0.0, 0.0)).normalized()
			var grey := func(q: Vector3) -> bool:
				var c := _picture(q.x, q.z)
				return absi(c.r8 - 112) < 2 and absi(c.b8 - 114) < 2
			var left := 0.0
			var right := 0.0
			var deep := 0.0
			while left < 14.0 and bool(grey.call(p - along * (left + 0.5))): left += 0.5
			while right < 14.0 and bool(grey.call(p + along * (right + 0.5))): right += 0.5
			while deep < 16.0 and bool(grey.call(p + out * (deep + 0.5))): deep += 0.5
			_fill_lot(p + along * (right - left) * 0.5, out, left + right, deep, "car park")


func _corner_free(street: Node3D, s: float, room: float) -> bool:
	var on := false
	for run: Vector2 in street.runs:
		if s >= run.x + room and s <= run.y - room: on = true
	return on


## Cars at the kerb of the built streets, on one side of a narrow one, facing the way traffic
## runs there (Japan keeps left). A few were left standing out from it, a door open.
func _street_cars() -> void:
	var done := {}
	for street: Node3D in _map.street_edges:
		if bool(street.is_round) or float(street.footway_wide) < 0.5: continue
		var edge: Dictionary = street.get_meta("edge")
		var narrow := float(street.half) < 4.0
		# Nobody parks along a lane under 8 m in Japan: the car lives in the carport, and one left
		# at the kerb closed the lane to anyone walking down its middle. Wider streets keep theirs.
		if narrow: continue
		if str(edge.name).begins_with("tram"): continue
		var length := 0.0
		for run: Vector2 in street.runs: length += run.y - run.x
		if length < 14.0: continue
		if narrow and hash(str(edge.name)) % 2 == 0 and float(street.side) > 0.0: continue
		done[edge.name] = true
		for run: Vector2 in street.runs:
			var s := run.x + _dice.randf_range(5.0, 20.0)
			while s < run.y - 4.5:
				var kind := _small_car(_dice.randf())
				if not narrow and _dice.randf() < 0.22: kind = "delivery van"
				var size: Vector2 = CAR_SIZE[kind]
				var out: Vector3 = (street.at(s, 1.0) - street.at(s, 0.0)).normalized()
				var nose := Vector3.UP.cross(-out)
				var stray := not narrow and _dice.randf() < 0.22
				var at: Vector3 = street.at(s, float(street.half) - 0.34 - size.y * 0.5 - (_dice.randf_range(0.6, 1.3) if stray else 0.0))
				if stray: nose = nose.rotated(Vector3.UP, _dice.randf_range(-0.42, 0.42))
				var open: bool = kind in ["tall wagon", "hatchback", "box van"] and (stray or _dice.randf() < 0.16) and not narrow
				if _car(kind, at, nose.rotated(Vector3.UP, _dice.randf_range(-0.03, 0.03)), "kerb", open, 0.2, false, 0.012):
					_left_running(cars.size() - 1, 0.05, 0.06)
					if open: _dropped(at + nose.cross(Vector3.UP) * (size.y * 0.5 + 1.5) + nose * _dice.randf_range(-1.0, 1.0), nose, "beside a car")
					s += size.x + (_dice.randf_range(1.2, 3.0) if not narrow and _dice.randf() < 0.3 else _dice.randf_range(16.0, 46.0))
				else: s += 2.5


## Cars along the roads that are only painted yet, by the plan's own lines.
func _road_cars() -> void:
	var junctions: Array = _map.data.junctions
	for road: Dictionary in _map.plan.roads:
		var every: float = {"grid": 34.0, "collector": 42.0, "old": 55.0, "arterial": 70.0}.get(str(road["class"]), 0.0)
		if every == 0.0: continue
		var half := float(road.width) * 0.5
		for i: int in (road.points as Array).size() - 1:
			var a := Vector3(float(road.points[i][0]), 0, float(road.points[i][1]))
			var b := Vector3(float(road.points[i + 1][0]), 0, float(road.points[i + 1][1]))
			var long := a.distance_to(b)
			var along := (b - a) / maxf(long, 0.01)
			for side: float in [-1.0, 1.0]:
				var out := Vector3(-along.z, 0, along.x) * side
				var s := _dice.randf_range(6.0, every)
				while s < long - 6.0:
					var kind := _small_car(_dice.randf()) if _dice.randf() > 0.2 else ("delivery van" if _dice.randf() < 0.7 else "box truck")
					var size: Vector2 = CAR_SIZE[kind]
					var at := a + along * s + out * (half - 0.55 - size.y * 0.5)
					var step := every * _dice.randf_range(0.35, 1.8)
					var fits := _painted(at.x, at.z) == 1
					for corner: float in [-1.0, 1.0]:
						var p := at + along * corner * (size.x * 0.5 + 1.5)
						var q := at + along * corner * (size.x * 0.5 + 4.0) + out * (size.y * 0.5 + 2.2)
						if _painted(p.x, p.z) != 1 or _painted(q.x, q.z) == 1: fits = false
					if fits:
						for junction: Dictionary in junctions:
							if absf(float(junction.x) - at.x) < 16.0 and absf(float(junction.z) - at.z) < 16.0: fits = false
					if fits and not _on_built(at, 14.0):
						var nose := Vector3.UP.cross(-out)
						var open: bool = kind in ["tall wagon", "hatchback", "box van"] and _dice.randf() < 0.18
						if _car(kind, at, nose.rotated(Vector3.UP, _dice.randf_range(-0.04, 0.04) if _dice.randf() < 0.85 else _dice.randf_range(-0.3, 0.3)), "road side", open, 0.3):
							_left_running(cars.size() - 1, 0.06, 0.09)
							if open: _dropped(at + nose.cross(Vector3.UP) * (size.y * 0.5 + 1.5), nose, "beside a car")
					s += step


## A few cars along the narrow lanes too: on one side only, against the kerb, far apart, each
## leaving 2.6 m of lane beside it. (The footway is never touched: they stand in the road.)
func _lane_cars() -> void:
	_more.seed = SEED + 1001
	for street: Node3D in _map.street_edges:
		if bool(street.is_round) or float(street.footway_wide) < 0.5 or float(street.half) >= 4.0: continue
		var edge: Dictionary = street.get_meta("edge")
		if str(edge.name).begins_with("tram") or (hash(str(edge.name)) % 2 == 0) != (float(street.side) > 0.0): continue
		for run: Vector2 in street.runs:
			var s := run.x + _more.randf_range(8.0, 40.0)
			while s < run.y - 6.0:
				var kind := _small_car(_more.randf())
				var size: Vector2 = CAR_SIZE[kind]
				if float(street.half) * 2.0 - 0.34 - size.y < 2.6 or not _corner_free(street, s, size.x * 0.5 + 3.0):
					s += 6.0
					continue
				var out: Vector3 = (street.at(s, 1.0) - street.at(s, 0.0)).normalized()
				var nose := Vector3.UP.cross(-out)
				var at: Vector3 = street.at(s, float(street.half) - 0.30 - size.y * 0.5)
				if _car(kind, at, nose.rotated(Vector3.UP, _more.randf_range(-0.025, 0.025)), "lane kerb", false, 0.25, false, 0.012):
					_left_running(cars.size() - 1, 0.05, 0.08)
					_note_seen("lane car", at, out)
					s += size.x + _more.randf_range(34.0, 95.0)
				else: s += 3.0


func _on_built(p: Vector3, room: float) -> bool:
	for street: Node3D in _map.street_edges:
		if bool(street.is_round): continue
		var s := float(street.along_of(p))
		var near: Vector3 = street.at(s, 0.0)
		if Vector2(near.x - p.x, near.z - p.z).length() < room: return true
	return false


# ---- tram stops and open plots ------------------------------------------------------------

const BED := Color8(86, 82, 72)

func _tram_stops() -> void:
	var loop: Array = _map.plan.rail.loop
	for station: Dictionary in _map.plan.stations:
		var here := Vector3(float(station.x), 0, float(station.z))
		var along := Vector3.RIGHT
		var gap := INF
		for i: int in loop.size() - 1:
			var a := Vector3(float(loop[i][0]), 0, float(loop[i][1]))
			var b := Vector3(float(loop[i + 1][0]), 0, float(loop[i + 1][1]))
			var near := Geometry3D.get_closest_point_to_segment(here, a, b)
			if near.distance_to(here) < gap and a.distance_to(b) > 60.0:
				gap = near.distance_to(here)
				along = (b - a).normalized()
		var long := 11.0
		var found := false
		for t: int in 24:
			var off := float((t + 1) / 2) * 4.0 * (1.0 if t % 2 else -1.0)
			for side: float in [1.0, -1.0]:
				var out := Vector3(-along.z, 0, along.x) * side
				var middle := here + along * off + out * 3.02
				var good := true
				for k: int in 7:
					var p := middle + along * (float(k) / 6.0 - 0.5) * (long + 5.0)
					var bed := _picture(p.x - out.x * 2.0, p.z - out.z * 2.0)
					if gap < 30.0 and (absi(bed.r8 - BED.r8) > 6 or absi(bed.b8 - BED.b8) > 6): good = false
					if gap < 30.0 and _painted(p.x + out.x * 1.2, p.z + out.z * 1.2) != 1: good = false
				# (The line of a lane's mouth stays open across the road.)
				if good and _clear(middle + out * Sites.STOP_WIDE * 0.5, along, long * 0.5, Sites.STOP_WIDE * 0.5, 0.3):
					var kit := Kit.new()
					var x := Vector3.UP.cross(out)
					var solids := Sites.tram_stop(kit, str(station.id), long, _dice)
					var y := float(_map.ground_height(middle.x, middle.z))
					var spot := Transform3D(Basis(x, Vector3.UP, out), Vector3(middle.x, y, middle.z))
					_stamp(kit, spot, TALL)
					for solid: Array in solids: _box(spot * Transform3D(Basis(Vector3.UP, float(solid[2])), solid[0]), solid[1])
					var c := middle + out * Sites.STOP_WIDE * 0.5
					_rect(Vector2(c.x, c.z), along, long * 0.5, Sites.STOP_WIDE * 0.5, "tram stop")
					(_map.taken as Array).append([spot.origin, long * 0.5])
					stops.append({"id": station.id, "at": spot})
					found = true
					break
			if found: break
	_counts["tram stop"] = stops.size()


## The open plots the plan names: what each is for, stood with its back to the neighbours and
## its face to the road.
func _sites() -> void:
	for space: Dictionary in _map.data.spaces:
		var kind := str(space.kind)
		if not kind in ["vending corner", "bicycle park", "market stalls", "public toilet", "playground", "cafe terrace", "pocket park"]: continue
		var side := _road_side(space)
		var front: Vector3 = side[0]
		var inward: Vector3 = side[1]
		var wide: float = side[2]
		var deep: float = side[3]
		var x := Vector3.UP.cross(-inward)
		var spot := func(across: float, back: float) -> Vector3: return front + x * across + inward * back
		var facing := -inward
		match kind:
			"vending corner":
				var count := clampi(floori((wide - 1.0) / 1.25), 2, 4)
				var back := deep - 0.6
				# (Up against whatever wall closes the plot, if one stands nearer than its line.)
				while back > 1.5 and _map.world.solid_at((spot.call(0.0, back + 0.4) as Vector3).x, (spot.call(0.0, back + 0.4) as Vector3).z): back -= 0.25
				for i: int in count: _put("vending", spot.call((float(i) - float(count - 1) * 0.5) * 1.06, back), facing, kind)
				_put("can bin", spot.call(float(count) * 0.53 + 0.35, back), facing, kind)
				_put("stool", spot.call(-float(count) * 0.53 - 0.6, back - 0.4), facing, kind)
				_piece("bench", spot.call(0.0, maxf(back - 3.2, 1.0)), -facing, kind)
				_put("litter", spot.call(float(count) * 0.5, back - 0.9), facing, kind)
			"bicycle park":
				var bays := clampi(floori((wide - 1.4) / 0.6), 3, 14)
				var rows := clampi(floori((deep - 0.8) / 3.6), 1, 2)
				for row: int in rows:
					var back := deep - 1.35 - 3.6 * float(row)
					var stand := Kit.new()
					var at: Vector3 = spot.call(0.0, back)
					if not _clear(at, x, float(bays) * 0.3 + 0.1, 1.05, 0.05): continue
					at.y = float(_map.ground_height(at.x, at.z))
					var solids := Sites.bicycle_stand(stand, bays, row == 0 and bays > 4)
					var place := Transform3D(Basis(x, Vector3.UP, facing), at)
					_stamp(stand, place, TALL if row == 0 else MIDDLE)
					for solid: Array in solids: _box(place * Transform3D(Basis.IDENTITY, solid[0]), solid[1])
					_counts["bicycle stand"] = int(_counts.get("bicycle stand", 0)) + 1
					var fallen := false
					for i: int in bays:
						if _dice.randf() < 0.45: continue
						var p := at + x * (-float(bays) * 0.3 + 0.3 + 0.6 * float(i)) + facing * _dice.randf_range(0.05, 0.22)
						# (Its nose in the stand: along the way in.)
						var lean := inward.rotated(Vector3.UP, _dice.randf_range(-0.07, 0.07))
						_stamp(_cut("bicycle", _dice.randi() % 12), Transform3D(Basis(lean, Vector3.UP, lean.cross(Vector3.UP)), p), MIDDLE)
						_counts["bicycle"] = int(_counts.get("bicycle", 0)) + 1
						fallen = fallen or _dice.randf() < 0.2
					_box(Transform3D(place.basis, at + Vector3.UP * 0.45), Vector3(float(bays) * 0.6, 0.9, 1.5))
					_rect(Vector2(at.x, at.z), x, float(bays) * 0.3 + 0.1, 1.05, "bicycle stand")
					(_map.taken as Array).append([at, float(bays) * 0.3])
					if fallen: _put("bicycle down", spot.call(_dice.randf_range(-wide * 0.3, wide * 0.3), back - 2.1), facing, kind)
			"market stalls":
				var across := maxi(1, floori((wide - 0.6) / 3.0))
				for row: int in (2 if deep > 9.0 else 1):
					for i: int in across:
						var stall := Kit.new()
						var at: Vector3 = spot.call((float(i) - float(across - 1) * 0.5) * 3.0 + _dice.randf_range(-0.15, 0.15), 1.9 if row == 0 and deep > 9.0 else minf(deep - 1.4, 6.4))
						var turn := (facing if row == 1 or deep <= 9.0 else -facing).rotated(Vector3.UP, _dice.randf_range(-0.06, 0.06))
						if not _clear(at, Vector3.UP.cross(turn), 1.3, 1.0, 0.05): continue
						var solids := Sites.stall(stall, _dice.randi() % 4, _dice)
						at.y = _ground(at)
						_built_piece(stall, solids, Transform3D(Basis(Vector3.UP.cross(turn), Vector3.UP, turn), at), MIDDLE, "stall", Vector2(2.6, 2.0))
						if _dice.randf() < 0.7: _put(["crates", "boxes", "stool", "hand truck"][_dice.randi() % 4], at - turn * 1.45 + turn.cross(Vector3.UP) * _dice.randf_range(-0.8, 0.8), turn, kind)
				_put("papers", spot.call(0.0, deep * 0.5), facing, kind)
				_put("litter", spot.call(_dice.randf_range(-1.5, 1.5), deep * 0.4), facing, kind)
			"public toilet":
				var block := Kit.new()
				var turn := facing
				var at: Vector3 = spot.call(0.0, deep - 2.1)
				if wide >= 5.4 and _clear(at, x, 2.4, 1.6, 0.05):
					at.y = float(_map.ground_height(at.x, at.z))
					_built_piece(block, Sites.toilet(block), Transform3D(Basis(Vector3.UP.cross(turn), Vector3.UP, turn), at), TALL, "public toilet", Vector2(4.8, 3.2))
				_piece("bench", spot.call(-wide * 0.5 + 1.2, deep * 0.35), facing, kind)
				_put("bin", spot.call(wide * 0.5 - 0.7, deep * 0.35), facing, kind)
			"playground":
				var turn := facing if wide >= deep else x
				_piece("swings", spot.call(0.0, deep - 1.6), facing, kind)
				_piece("slide", spot.call(-wide * 0.18, deep * 0.45), turn, kind)
				_piece("rider", spot.call(wide * 0.5 - 1.0, deep * 0.52), facing.rotated(Vector3.UP, 0.5), kind)
				_piece("rider2", spot.call(wide * 0.5 - 1.1, deep * 0.30), facing.rotated(Vector3.UP, -0.7), kind)
				_piece("bench", spot.call(-wide * 0.5 + 1.1, 1.3), inward, kind)
				_put("belongings", spot.call(0.6, 1.6), facing, kind)
				if _dice.randf() < 0.5: _put("bicycle down", spot.call(wide * 0.25, 1.4), facing, kind)
			"cafe terrace":
				for i: int in clampi(floori(wide * deep / 14.0), 1, 6):
					var at: Vector3 = spot.call(_dice.randf_range(-wide * 0.5 + 1.1, wide * 0.5 - 1.1), _dice.randf_range(1.2, deep - 1.1))
					if not _clear(at, x, 1.0, 1.0, 0.1) or not _solid_free(at, x, 1.05, 1.05): continue
					var table := Kit.new()
					at.y = _ground(at)
					_built_piece(table, Sites.cafe_table(table, _dice.randi() % 6, _dice), Transform3D(Basis(x, Vector3.UP, facing), at), MIDDLE, "cafe table", Vector2(2.0, 2.0))
					if i % 2 == 0:
						var shade := Kit.new()
						for solid: Array in Sites.parasol(shade, _dice.randi() % 6): _box(Transform3D(Basis.IDENTITY, at + x * 0.62) * Transform3D(Basis.IDENTITY, solid[0]), solid[1])
						_stamp(shade, Transform3D(Basis(Vector3.UP, _dice.randf()), at + x * 0.62), MIDDLE)
				_put("a board", spot.call(wide * 0.5 - 0.7, 0.7), facing, kind, 3)
				_put("pots", spot.call(-wide * 0.5 + 0.7, 0.5), facing, kind)
				_put("pots", spot.call(-wide * 0.5 + 1.8, 0.5), facing, kind)
			"pocket park":
				_piece("bench", spot.call(0.0, deep - 1.2), facing, kind)
				if wide > 7.0: _piece("bench", spot.call(-wide * 0.5 + 1.0, deep * 0.5), x, kind)
				if _dice.randf() < 0.5: _put("bin", spot.call(1.35, deep - 1.0), facing, kind)
				_put("leaves", spot.call(0.4, deep - 1.9), facing, kind)
				if _dice.randf() < 0.3: _dropped(spot.call(-1.2, deep - 2.0), facing, kind)


func _piece(what: String, at: Vector3, facing: Vector3, _where: String) -> void:
	var size: Vector2 = {"bench": Vector2(1.7, 0.75), "swings": Vector2(4.0, 2.2), "slide": Vector2(4.0, 1.0), "rider": Vector2(1.1, 0.6), "rider2": Vector2(1.1, 0.6)}[what]
	var x := Vector3.UP.cross(facing)
	if not _clear(at, x, size.x * 0.5, size.y * 0.5, 0.1): return
	var made := Kit.new()
	var solids: Array = []
	match what:
		"bench": solids = Sites.bench(made)
		"swings": solids = Sites.swings(made)
		"slide": solids = Sites.slide(made)
		"rider": solids = Sites.rider(made, 0)
		"rider2": solids = Sites.rider(made, 1)
	_built_piece(made, solids, Transform3D(Basis(x, Vector3.UP, facing), Vector3(at.x, _ground(at), at.z)), TALL if what in ["swings", "slide"] else MIDDLE, what, size)


# ---- along the built streets ---------------------------------------------------------------

func _out(street: Node3D, s: float) -> Vector3:
	return (street.at(s, 1.0) - street.at(s, 0.0)).normalized()


## A place at the footway's back edge for something, if WALK metres stay open in front of it.
func _at_back(what: String, street: Node3D, s: float, where: String, variant := -1) -> bool:
	var size: Vector3 = Props.SIZES[what]
	var wide := float(street.footway_wide)
	if wide - size.z - 0.03 < WALK or not _corner_free(street, s, 1.2): return false
	# (Its height is the footway's own: found again from the point, the back edge can fall just
	# outside the footway's line and the thing went 13 cm down into the paving.)
	return _put(what, street.at(s, float(street.half) + wide - size.z * 0.5 - 0.02), -_out(street, s), where, variant, 0.04, -1, float(street.top(s)))


## The wall behind the footway at `s`: how far out it stands and the way it faces, or [].
func _wall_behind(street: Node3D, s: float, wide: float, reach := 3.2) -> Array:
	var from := float(street.half) + float(street.footway_wide)
	var outs: Array[float] = []
	for off: float in [-wide * 0.5, 0.0, wide * 0.5]:
		var hit := NAN
		var out := from - 0.1
		while out < from + reach:
			var p: Vector3 = street.at(s + off, out)
			if _map.world.solid_at(p.x, p.z):
				hit = out
				break
			out += 0.04
		if is_nan(hit): return []
		outs.append(hit)
	if absf((outs[0] + outs[2]) * 0.5 - outs[1]) > 0.08: return []
	var along: Vector3 = (street.at(s + wide * 0.5, outs[2]) - street.at(s - wide * 0.5, outs[0]))
	along.y = 0.0
	var away := along.normalized().cross(Vector3.UP)
	if away.dot(_out(street, s)) > 0.0: away = -away
	return [street.at(s, outs[1]), away, minf(outs[0], minf(outs[1], outs[2]))]


## Stands a thing with its back to the wall behind the footway.
func _at_wall(what: String, street: Node3D, s: float, where: String, variant := -1, gap := 0.05) -> bool:
	var size: Vector3 = Props.SIZES[what]
	if not _corner_free(street, s, size.x * 0.5 + 0.6): return false
	# A drinks machine and its can bin stand on the street, backed onto a wall at the footway's
	# edge, where people walking past can use them. Searched 3.2 m deep, the first solid could be
	# a house front behind a garden, and the owner found one stood between the hedge and the
	# house, facing a bush. So these look no further than 0.6 m past the footway.
	var reach := 0.6 if what in ["vending", "can bin"] else 3.2
	var wall := _wall_behind(street, s, size.x, reach)
	if wall.is_empty() or float(wall[2]) - size.z - gap - 0.04 < float(street.half) + WALK: return false
	var at: Vector3 = (wall[0] as Vector3) + (wall[1] as Vector3) * (size.z * 0.5 + gap)
	if _at_window(at, wall[1], size): return false
	# (A wall that is not quite straight can take a corner of it in: asked closely here.)
	if not _solid_free(at, Vector3.UP.cross(wall[1]), size.x * 0.5 + 0.03, size.z * 0.5 + 0.03): return false
	return _put(what, at, wall[1], where, variant, 0.03)


## Whether something as tall as a drinks machine would stand across a ground-floor window.
func _at_window(at: Vector3, _facing: Vector3, size: Vector3) -> bool:
	if size.y < 1.2: return false
	if _taken_grid.is_empty():
		_taken_grid[Vector2i(9999, 9999)] = []
		var facades := _map.get_node_or_null("Facades")
		if facades != null:
			for unit: Array in facades.placed:
				var foot: Vector3 = unit[2]
				if foot.y > float(_map.ground_height(foot.x, foot.z)) + 1.6: continue
				var key := Vector2i(floori(foot.x / 4.0), floori(foot.z / 4.0))
				if not _taken_grid.has(key): _taken_grid[key] = []
				(_taken_grid[key] as Array).append(Vector2(foot.x, foot.z))
	var here := Vector2(at.x, at.z)
	for i: int in range(floori((at.x - 2.0) / 4.0), floori((at.x + 2.0) / 4.0) + 1):
		for j: int in range(floori((at.z - 2.0) / 4.0), floori((at.z + 2.0) / 4.0) + 1):
			for foot: Vector2 in _taken_grid.get(Vector2i(i, j), []):
				if foot.distance_to(here) < size.x * 0.5 + 0.95: return true
	return false


func _signs() -> void:
	# A stop sign on the driver's left where a lane comes out onto a built street.
	var seen := {}
	for street: Node3D in _map.street_edges:
		var edge: Dictionary = street.get_meta("edge")
		if bool(street.is_round) or seen.has(edge.name): continue
		seen[edge.name] = true
		for crossing: Dictionary in edge.get("crossings", []):
			for entry: Dictionary in crossing.sides:
				var way := 1.0 if is_equal_approx(float(entry.side), float(street.side)) else -1.0
				var mid := (float(entry.from) + float(entry.to)) * 0.5
				var lane_half := (float(entry.to) - float(entry.from)) * 0.5
				var mouth: Vector3 = street.at(mid, (float(street.half) + float(street.footway_wide)) * way)
				var heading: Vector3 = -(street.at(mid, way) - street.at(mid, 0.0)).normalized()
				var left := Vector3.UP.cross(heading)
				for back: float in [1.6, 2.4, 3.4]:
					var at := mouth - heading * back + left * (lane_half + 0.30)
					if not _footway_at(at).is_empty() and _put("stop sign", at, -heading, "lane mouth", -1, 0.02): break
	# Hydrant signs, at the kerb side of the footway, far apart.
	for street: Node3D in _map.street_edges:
		if bool(street.is_round) or float(street.footway_wide) < 1.4: continue
		for run: Vector2 in street.runs:
			if run.y - run.x < 24.0 or _dice.randf() < 0.35: continue
			var s := run.x + _dice.randf_range(9.0, minf(run.y - run.x - 6.0, 70.0))
			var along: Vector3 = (street.at(s + 1.0, 0.0) - street.at(s, 0.0)).normalized()
			if _put("hydrant sign", street.at(s, float(street.half) + 0.34), along, "kerb", -1, 0.04, -1, float(street.top(s))):
				# The cover it marks is in the road; its cabinet stands a step along.
				pass


## What a trade puts outside: its board, its banner, its crates.
func _shop_fronts() -> void:
	var banners := {"ramen shop": 5, "izakaya": 4, "yakitori bar": 2, "coffee shop": 9, "set-meal diner": 7, "soba shop": 3, "curry shop": 6}
	var boards := {"ramen shop": 1, "izakaya": 0, "yakitori bar": 0, "coffee shop": 3, "set-meal diner": 1, "convenience store": 4, "grocer": 4, "rice and liquor shop": 4}
	for index: int in _map.world.businesses:
		var what := str(_map.world.businesses[index].what)
		var origin := Vector3.ZERO
		var out := Vector3.ZERO
		var wide := 5.0
		var door := 0.0
		if _houses.has(index):
			var site: Dictionary = _houses[index]
			var frame: Transform3D = site.frame
			wide = float(site.size.x)
			origin = frame * Vector3(wide * 0.5, 0, 0)
			out = -frame.basis.z
			door = float(site.spec.doors[0].at) - wide * 0.5
			if frame.basis.x.dot(Vector3.UP.cross(out)) < 0.0: door = -door
		else:
			var tenant := _map.get_node_or_null("TallShopfronts/Tenant_%d" % index) as Node3D
			if tenant == null: continue
			origin = tenant.global_position
			out = tenant.global_basis.z.normalized()
			wide = float(tenant.get("frontage")) if tenant.get("frontage") != null else 5.0
			door = -0.31 * wide
		var x := Vector3.UP.cross(out)
		var stand := func(what_: String, across: float, variant: int, yaw := 0.0) -> bool:
			var size: Vector3 = Props.SIZES[what_]
			if absf(across) > wide * 0.5 - size.x * 0.4: return false
			for back: float in [size.z * 0.5 + 0.10, size.z * 0.5 + 0.45, size.z * 0.5 + 0.8]:
				var at: Vector3 = origin + x * across + out * back
				if not _keeps_walk(at, x, size): continue
				if _put(what_, at, out.rotated(Vector3.UP, yaw), "shop front", variant): return true
			return false
		var first := 1.0 if door < 0.0 else -1.0
		var sides: Array[float] = [first, -first]
		for side: float in sides:
			if bool(stand.call("a board", door + side * _dice.randf_range(1.45, 1.9), int(boards.get(what, _dice.randi() % 7)), _dice.randf_range(-0.2, 0.2))): break
		if banners.has(what) and _dice.randf() < 0.85:
			for side: float in sides:
				if bool(stand.call("nobori", door + side * _dice.randf_range(2.2, 2.8), int(banners[what]))): break
		for more: String in ["crates", "pots", "boxes", "umbrellas", "stool", "bicycle", "can bin"]:
			if _dice.randf() < 0.42: stand.call(more, _dice.randf_range(-wide * 0.45, wide * 0.45), -1, _dice.randf_range(-0.08, 0.08))


## On a footway: is WALK left between the kerb and this? Off one: yes, unless it stands in the road.
func _keeps_walk(at: Vector3, along: Vector3, size: Vector3) -> bool:
	var deep := Vector3.UP.cross(along).normalized()
	for side: float in [-0.5, 0.0, 0.5]:
		for fore: float in [-0.5, 0.5]:
			var p := at + along * side * size.x + deep * fore * size.z
			var on := _footway_at(p)
			if on.is_empty():
				if not is_inf(float(_map.footway_gap(p))): continue
				if _painted(p.x, p.z) == 1: return false
			elif float(on[2]) - float((on[0] as Node3D).half) < WALK: return false
	return true


func _house_fronts() -> void:
	for index: int in _houses:
		if _map.world.businesses.has(index): continue
		var site: Dictionary = _houses[index]
		if not bool(site.on_road): continue
		var frame: Transform3D = site.frame
		var size: Vector2 = site.size
		var out := -frame.basis.z
		var door := float(site.spec.doors[0].at)
		var gap := float(_map.footway_gap(frame * Vector3(size.x * 0.5, 0, 0)))
		if is_inf(gap): continue
		var walled := "block wall" in str(site.features.plot)
		# Against the house's own front, inside its yard if it has one.
		for what: String in ["pots", "bicycle", "umbrellas", "boxes", "pot", "bin"]:
			if _dice.randf() > float({"pots": 0.5, "bicycle": 0.26, "umbrellas": 0.16, "boxes": 0.10, "pot": 0.4, "bin": 0.18}[what]): continue
			var deep: float = Props.SIZES[what].z
			for attempt: int in 3:
				var at := frame * Vector3(_dice.randf_range(0.6, size.x - 0.6), 0, -(deep * 0.5 + 0.07))
				if gap < deep + 0.1 and not _keeps_walk(at, frame.basis.x, Props.SIZES[what]): continue
				if _put(what, at, out, "house front"): break
		# Pots put out on the footway along the garden wall, as people do who have no more yard.
		if walled and gap > 0.4 and _dice.randf() < 0.45:
			var p := frame * Vector3(_dice.randf_range(0.3, size.x - 0.3), 0, -gap)
			var on := _street_at(p)
			if not on.is_empty(): _at_back(["pots", "pot", "pots", "bin"][_dice.randi() % 4], on[0], on[1], "garden wall")
		# Gas bottles down the side, where the gas man can get to them.
		if _dice.randf() < 0.5:
			for side: float in [-1.0, 1.0]:
				var facing := frame.basis.x * side
				var x := 0.0 if side < 0.0 else size.x
				var at := frame * Vector3(x + side * 0.29, 0, _dice.randf_range(0.9, 2.2))
				if _put("gas bottles", at, facing, "house side", -1, 0.03, -1): break
		# Somebody left by this door in a hurry.
		if _dice.randf() < 0.20: _dropped(frame * Vector3(door + _dice.randf_range(1.5, 2.2) * (1.0 if _dice.randf() < 0.5 else -1.0), 0, -clampf(gap * 0.5, 0.5, 2.5)), out, "by a door")


## The built street whose footway's back a point is at: [street, along], or [].
func _street_at(p: Vector3) -> Array:
	for entry: Array in _map._gap_reach:
		if p.x < float(entry[1]) or p.x > float(entry[3]) or p.z < float(entry[2]) or p.z > float(entry[4]): continue
		var street: Node3D = entry[0]
		var gap := float(street.plot_gap(p))
		if is_finite(gap) and absf(gap) < 0.4: return [street, float(street.along_of(p))]
	for street: Node3D in _map._gap_always:
		var gap := float(street.plot_gap(p))
		if is_finite(gap) and absf(gap) < 0.4: return [street, float(street.along_of(p))]
	return []


func _machines() -> void:
	var last: Array[Vector3] = []
	for street: Node3D in _map.street_edges:
		if bool(street.is_round) or float(street.footway_wide) < 1.4: continue
		for run: Vector2 in street.runs:
			var s := run.x + _dice.randf_range(2.0, 9.0)
			while s < run.y - 1.5:
				var here: Vector3 = street.at(s, 0.0)
				var near := false
				for other: Vector3 in last: near = near or other.distance_to(here) < 42.0
				if not near and _at_wall("vending", street, s, "street wall"):
					last.append(here)
					if _dice.randf() < 0.5: _at_wall("vending", street, s + 1.06, "street wall")
					if not _at_wall("can bin", street, s - 0.78, "street wall"): _at_wall("can bin", street, s + 1.85, "street wall")
					s += 30.0
				s += 1.3


func _street_things() -> void:
	for street: Node3D in _map.street_edges:
		if bool(street.is_round) or float(street.footway_wide) < 1.2: continue
		var half := float(street.half)
		var wide := float(street.footway_wide)
		for run: Vector2 in street.runs:
			var long := run.y - run.x
			if long < 5.0: continue
			# Each kind goes looking from its own place, so that nothing keeps a beat.
			for kind: Array in [["refuse", 62.0], ["cabinet", 75.0], ["post box", 190.0], ["bicycle", 34.0], ["bin", 60.0], ["pots", 30.0], ["boxes", 80.0], ["cone", 70.0], ["crates", 95.0]]:
				var what := str(kind[0])
				var s := run.x + _dice.randf() * float(kind[1]) * 1.2
				while s < run.y - 1.2:
					var stood := false
					for tries: int in 5:
						stood = _at_wall(what, street, s, "street wall") or (Props.SIZES[what].z <= wide - WALK - 0.03 and not what in ["post box", "crates", "boxes"] and _at_back(what, street, s, "footway back"))
						if stood: break
						s += 1.7
					if stood and what == "bicycle" and _dice.randf() < 0.4: _at_wall("bicycle", street, s + 1.85, "street wall")
					s += float(kind[1]) * _dice.randf_range(0.5, 1.7)
			# Leaves and paper, where the wind drops them: at the back of the footway and along
			# the gutter; thicker in one place than another.
			var s := run.x + _dice.randf() * 4.0
			while s < run.y - 1.0:
				var out := _out(street, s)
				# (On the footway these take the paving's own height, street.top, as the other
				# footway things do: street.at's height can sit off it where the street bends.)
				if _dice.randf() < 0.6: _put("leaves", street.at(s, half + wide - 0.27), -out, "footway", -1, -0.1, -1, float(street.top(s)))
				else: _put("leaves", street.at(s, half - 0.50), -out, "gutter", -1, 0.0, -1, float(street.at(s, half - 0.5).y) + 0.016)
				# (Litter and paper fall a little further along: only while that is still this run of
				# footway. Past its end lies a side street's mouth, with no paving under them, and they
				# hung at kerb height over the road.)
				if _dice.randf() < 0.16 and s + 1.2 < run.y - 0.3: _put("litter", street.at(s + 1.2, half + wide - 0.28), -out, "footway", -1, -0.05, -1, float(street.top(s + 1.2)))
				if _dice.randf() < 0.13 and s + 2.0 < run.y - 0.4: _put("papers", street.at(s + 2.0, half + wide * 0.5), out.rotated(Vector3.UP, _dice.randf() * 3.0), "footway", -1, -0.2, -1, float(street.top(s + 2.0)))
				s += pow(_dice.randf(), 1.6) * 13.0 + 0.9
	# Kerb kept for a lorry that never came: cones, and a works board, on the wide streets.
	for street: Node3D in _map.street_edges:
		if bool(street.is_round) or float(street.half) < 5.5 or float(street.runs[0].y - street.runs[0].x if not street.runs.is_empty() else 0.0) < 40.0: continue
		var run: Vector2 = street.runs[0]
		for n: int in 2:
			var s := lerpf(run.x + 8.0, run.y - 14.0, _dice.randf())
			var out := _out(street, s)
			if _put("barrier", street.at(s, float(street.half) - 1.2), -out, "kerb", -1, 0.2, -1, float(street.at(s, float(street.half) - 1.2).y) + 0.012):
				for k: int in 4: _put("cone", street.at(s + 2.2 + 2.1 * float(k) + _dice.randf_range(-0.3, 0.3), float(street.half) - 1.9 + _dice.randf_range(-0.2, 0.2)), -out, "kerb", -1, 0.1, -1, float(street.at(s + 2.2 + 2.1 * float(k), float(street.half) - 1.9).y) + 0.012)


# ---- after dark, works, wrecks (2026-12-16) -----------------------------------------------
# All of this throws its own dice, so that adding it moved nothing that stood before.

var _more := RandomNumberGenerator.new()
## Where the new kinds of place were made (a few of each), for pictures and the checks.
var _seen_at := {}
## The second street pass (night lights, works, wrecks, signs, lane cars, route debris): off with
## `-- --no-street-round2` for same-camera pictures and costs without it.
var _round2 := true
var _lights := 0
const LIGHTS_MAX := 320

## A small light that gives a lit thing its spill on the ground and on the wall behind it: after
## dark only, no shadow, faded out with distance so that it never pops.
func _glow(at: Vector3, colour: Color, energy: float, reach: float, fade := 60.0) -> void:
	if not _round2 or not Street.lamps_lit or _lights >= LIGHTS_MAX: return
	_lights += 1
	var light := OmniLight3D.new()
	light.name = "Glow_%d" % _lights
	light.position = at
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.5
	light.light_specular = 0.35
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = fade
	light.distance_fade_length = 20.0
	add_child(light)


## Some of the cars that were left were left in a hurry: lamps on, or hazards going.
func _left_running(which: int, head: float, hazards: float) -> void:
	if not _round2: return
	# (By where the car is, not by the dice: what other layers stand changes how many cars came
	# before, and a car's lamps should not change with that.)
	var o: Vector3 = (cars[which].at as Transform3D).origin
	var roll := float(absi(hash(Vector2i(roundi(o.x * 10.0), roundi(o.z * 10.0)))) % 10007) / 10007.0
	if roll < head: _lamps(which, HEAD_ON)
	elif roll < head + hazards: _lamps(which, HAZARDS)


## What a shop hangs out above its awning to be found by from down the street, lit after dark.
const SIGN_TEXT := {"ramen shop": ["らーめん", Color(0.86, 0.78, 0.30), Color(0.62, 0.08, 0.05)], "izakaya": ["居酒屋", Color(0.84, 0.80, 0.70), Color(0.10, 0.10, 0.10)],
	"yakitori bar": ["やきとり", Color(0.84, 0.81, 0.72), Color(0.60, 0.07, 0.05)], "coffee shop": ["珈琲", Color(0.80, 0.72, 0.56), Color(0.24, 0.13, 0.07)],
	"set-meal diner": ["定食", Color(0.85, 0.84, 0.80), Color(0.10, 0.22, 0.45)], "soba shop": ["そば", Color(0.84, 0.82, 0.74), Color(0.10, 0.10, 0.12)],
	"curry shop": ["カレー", Color(0.88, 0.70, 0.22), Color(0.36, 0.10, 0.04)], "convenience store": ["たばこ", Color(0.70, 0.10, 0.08), Color(0.92, 0.92, 0.90)],
	"grocer": ["青果", Color(0.84, 0.84, 0.80), Color(0.12, 0.36, 0.16)], "rice and liquor shop": ["酒", Color(0.84, 0.83, 0.78), Color(0.12, 0.17, 0.38)]}

func _shop_signs() -> void:
	_more.seed = SEED + 1005
	for index: int in _map.world.businesses:
		var what := str(_map.world.businesses[index].what)
		if not SIGN_TEXT.has(what) or _more.randf() < 0.2: continue
		var origin := Vector3.ZERO
		var out := Vector3.ZERO
		var wide := 5.0
		if _houses.has(index):
			var site: Dictionary = _houses[index]
			var frame: Transform3D = site.frame
			wide = float(site.size.x)
			origin = frame * Vector3(wide * 0.5, 0, 0)
			out = -frame.basis.z
		else:
			var tenant := _map.get_node_or_null("TallShopfronts/Tenant_%d" % index) as Node3D
			if tenant == null: continue
			origin = tenant.global_position
			out = tenant.global_basis.z.normalized()
			wide = float(tenant.get("frontage")) if tenant.get("frontage") != null else 5.0
		out = Vector3(out.x, 0, out.z).normalized()
		var x := Vector3.UP.cross(out)
		var side := 1.0 if _more.randf() < 0.5 else -1.0
		for attempt: int in 2:
			var foot := origin + x * side * (wide * 0.5 - 0.32)
			# (On the wall, not past its corner, and not where the wall steps back.)
			var behind := foot - out * 0.25
			if _map.world.solid_at(behind.x, behind.z) and not _map.world.solid_at(foot.x + out.x * 0.7, foot.z + out.z * 0.7):
				var entry: Array = SIGN_TEXT[what]
				var high := 0.82 + 0.16 * float(str(entry[0]).length() - 2)
				var key := "sign " + what
				if not _library.has(key):
					_library[key] = Kit.new()
					Sites.light_box(_library[key], str(entry[0]), entry[1], entry[2], high)
				var kit: Kit = _library[key]
				var y := float(_map.ground_height(foot.x, foot.z)) + maxf(origin.y - float(_map.ground_height(origin.x, origin.z)), 0.0) + 3.15 + high * 0.5
				var spot := Transform3D(Basis(x, Vector3.UP, out), Vector3(foot.x, y, foot.z))
				_stamp(kit, spot, TALL)
				_counts["shop sign"] = int(_counts.get("shop sign", 0)) + 1
				_note_seen("shop sign", spot.origin, out)
				_glow(spot * Vector3(0, -0.25, 0.42), (entry[1] as Color).lerp(Color.WHITE, 0.5), 0.32, 2.8)
				break
			side = -side


## Road works left as the crew left them: in a lane by the kerb of the wide built streets, and
## here and there on the painted roads, never at a junction.
func _works() -> void:
	_more.seed = SEED + 1002
	var seen := {}
	for street: Node3D in _map.street_edges:
		var edge: Dictionary = street.get_meta("edge")
		if bool(street.is_round) or float(street.half) < 5.0 or seen.has(edge.name) or _more.randf() < 0.35: continue
		for run: Vector2 in street.runs:
			if run.y - run.x < 34.0: continue
			var long := _more.randf_range(5.6, 8.4)
			var s := lerpf(run.x + 10.0, run.y - 12.0 - long, _more.randf())
			var kerb := -_out(street, s + long * 0.5)
			var along: Vector3 = (street.at(s + long, 0.0) - street.at(s, 0.0)).normalized()
			if _works_at(street.at(s + long * 0.5, float(street.half) - 1.55), along, kerb, long):
				seen[edge.name] = true
				break
	var junctions: Array = _map.data.junctions
	for road: Dictionary in _map.plan.roads:
		if not str(road["class"]) in ["arterial", "collector", "grid"] or str(road.name).begins_with("Tram"): continue
		var half := float(road.width) * 0.5
		for i: int in (road.points as Array).size() - 1:
			var a := Vector3(float(road.points[i][0]), 0, float(road.points[i][1]))
			var b := Vector3(float(road.points[i + 1][0]), 0, float(road.points[i + 1][1]))
			var long_road := a.distance_to(b)
			if long_road < 70.0 or _more.randf() > 0.16: continue
			var along := (b - a) / long_road
			var side := 1.0 if _more.randf() < 0.5 else -1.0
			var out := Vector3(-along.z, 0, along.x) * side
			var long := _more.randf_range(5.6, 9.0)
			var at := a + along * _more.randf_range(25.0, long_road - 25.0) + out * (half - 1.6)
			var near := false
			for junction: Dictionary in junctions:
				if absf(float(junction.x) - at.x) < 22.0 and absf(float(junction.z) - at.z) < 22.0: near = true
			if near or _on_built(at, 14.0): continue
			var fits := true
			for t: float in [-0.5, 0.0, 0.5]:
				for o: float in [-1.2, 1.4]:
					var p := at + along * t * (long + 3.0) - out * o
					if _painted(p.x, p.z) != 1: fits = false
			if fits: _works_at(at, along, out, long)


func _works_at(mid: Vector3, along: Vector3, kerb: Vector3, long: float) -> bool:
	# (z out from the kerb into the traffic, x along so that x, up, z turn the right way.)
	var z := -Vector3(kerb.x, 0, kerb.z).normalized()
	var x := Vector3.UP.cross(z).normalized()
	if not _clear(mid + x * -0.55, x, long * 0.5 + 1.75, 1.35, 0.3): return false
	var kit := Kit.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = SEED + 31 * _counts.get("road works", 0) + 7
	var solids := Sites.road_works(kit, long, dice)
	var spot := Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(mid.x, float(_map.ground_height(mid.x, mid.z)) + 0.004, mid.z))
	_stamp(kit, spot, MIDDLE)
	for solid: Array in solids: _box(spot * Transform3D(Basis(Vector3.UP, float(solid[2])), solid[0]), solid[1])
	var c := mid + x * -0.55
	_rect(Vector2(c.x, c.z), x, long * 0.5 + 1.75, 1.35, "road works")
	(_map.taken as Array).append([spot.origin, long * 0.5 + 1.0])
	placed.append({"what": "road works", "at": Vector3(c.x, spot.origin.y, c.z), "along": x, "size": Vector3(long + 3.5, 1.0, 2.7), "where": "road"})
	_counts["road works"] = int(_counts.get("road works", 0)) + 1
	_note_seen("road works", spot.origin, x)
	# After dark the flashers are what is seen first; a little amber falls round the site.
	_glow(spot * Vector3(0, 0.9, 0.6), Color(1.0, 0.55, 0.12), 0.45, 4.5, 90.0)
	return true


## A car that went into another where two roads meet, as the evacuation traffic came apart:
## the one that was hit dented in its side, the other's front crushed against it, glass and trim
## thrown on, the driver's door left open, a few cones and police tape round them since.
func _crashes() -> void:
	_more.seed = SEED + 1003
	var junctions: Array = (_map.data.junctions as Array).duplicate()
	for i: int in range(junctions.size() - 1, 0, -1):
		var j := _more.randi() % (i + 1)
		var keep: Variant = junctions[i]
		junctions[i] = junctions[j]
		junctions[j] = keep
	var done := 0
	for junction: Dictionary in junctions:
		if done >= 4: break
		var c := Vector3(float(junction.x), 0, float(junction.z))
		if _painted(c.x, c.z) != 1 or _on_built(c, 10.0): continue
		# The way one of its roads runs: the longest stretch of road out from the middle.
		var best := -1.0
		var dir := Vector3.RIGHT
		for k: int in 24:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(k) / 24.0)
			var run := 0.0
			while run < 16.0 and _painted(c.x + d.x * (run + 1.0), c.z + d.z * (run + 1.0)) == 1: run += 1.0
			if run > best:
				best = run
				dir = d
		if best < 12.0: continue
		var kind_b := _small_car(_more.randf())
		var kind_a := _small_car(_more.randf())
		if kind_a == "kei truck": kind_a = "hatchback"
		var b_at := c + dir * _more.randf_range(1.0, 4.0) + dir.cross(Vector3.UP) * _more.randf_range(-1.6, -0.6)
		var right := dir.cross(Vector3.UP)
		var size_b: Vector2 = CAR_SIZE[kind_b]
		var size_a: Vector2 = CAR_SIZE[kind_a]
		var contact := b_at + dir * (float(Vehicle.KINDS[kind_b].wheels[0]) - 0.75) + right * (size_b.y * 0.5 - 0.30)
		var heading := (-right).rotated(Vector3.UP, _more.randf_range(-0.45, 0.45))
		var a_at := contact - heading * (size_a.x * 0.5 - 0.30)
		var ok := true
		for p: Vector3 in [b_at, a_at, a_at - heading * size_a.x * 0.5, b_at + dir * size_b.x * 0.5, b_at - dir * size_b.x * 0.5]:
			if _painted(p.x, p.z) != 1: ok = false
		if not ok or not _clear(b_at, dir, size_b.x * 0.5 + 0.3, size_b.y * 0.5 + 0.3, 0.2) or not _clear(a_at, heading, size_a.x * 0.5 + 0.3, size_a.y * 0.5 + 0.3, 0.2): continue
		_car(kind_b, b_at, dir.rotated(Vector3.UP, _more.randf_range(-0.12, 0.12)), "crash", false, 0.0, true, 0.0, 3)
		_lamps(cars.size() - 1, HAZARDS)
		_car(kind_a, a_at, heading, "crash", kind_a != "kei truck", 0.0, true, 0.0, 1 if _more.randf() < 0.5 else 2)
		_lamps(cars.size() - 1, HEAD_ON)
		var glass := Kit.new()
		var dice := RandomNumberGenerator.new()
		dice.seed = SEED + 101 + done
		Sites.shards(glass, dice)
		var y := float(_map.ground_height(contact.x, contact.z))
		_stamp(glass, Transform3D(Basis(heading.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, heading), Vector3(contact.x, y, contact.z)), SMALL)
		_counts["crash"] = int(_counts.get("crash", 0)) + 1
		_note_seen("crash", contact, heading)
		var middle := (a_at + b_at) * 0.5
		_cordon(middle, dir, 4.6, 4.0)
		_dropped(a_at + heading.cross(Vector3.UP) * 2.2, heading, "crash")
		done += 1


## Cones round a place and police tape from cone to cone, one side left open where the police
## car would have stood.
func _cordon(middle: Vector3, along: Vector3, hx: float, hz: float) -> void:
	var x := Vector3(along.x, 0, along.z).normalized()
	var z := x.cross(Vector3.UP)
	var corners := [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)]
	var open := _more.randi() % corners.size()
	var kit := Kit.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = SEED + 211 + int(_counts.get("cordon", 0))
	var line: Array = []
	# Round from the gap and back to it: the tape is not tied across the gap.
	for k: int in corners.size():
		var corner: Vector2 = corners[(open + 1 + k) % corners.size()]
		var at := middle + x * corner.x * hx + z * corner.y * hz + x * _more.randf_range(-0.25, 0.25)
		var stood := false
		if _road_or_bare(at):
			var y := _ground(at)
			if _put("cone", at, x.rotated(Vector3.UP, _more.randf() * TAU), "cordon", -1, 0.02, -1, y + 0.004):
				line.append(Vector3(at.x - middle.x, y + 0.66, at.z - middle.z))
				stood = true
		if not stood:
			if line.size() > 1: Sites.tape(kit, line, dice)
			line = []
	if line.size() > 1: Sites.tape(kit, line, dice)
	if kit.v.is_empty(): return
	# (Cut about the middle of the place and stamped there, so it falls in that place's cell.)
	_stamp(kit, Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.0, middle.z)), MIDDLE)
	_counts["cordon"] = int(_counts.get("cordon", 0)) + 1

func _note_seen(what: String, at: Vector3, facing: Vector3) -> void:
	if not _seen_at.has(what): _seen_at[what] = []
	if (_seen_at[what] as Array).size() < 8: (_seen_at[what] as Array).append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1), snappedf(facing.x, 0.01), snappedf(facing.z, 0.01)])


func _road_or_bare(p: Vector3) -> bool:
	return _footway_at(p).is_empty() and not _map.world.solid_at(p.x, p.z)


## Cordons round some of the cars left standing open in the road, as the police went round
## them before they left too.
func _police_spots() -> void:
	_more.seed = SEED + 1004
	var made := 0
	for which: int in cars.size():
		if made >= 6: break
		var car: Dictionary = cars[which]
		if str(car.where) != "road side" or not bool(car.open) or _more.randf() < 0.55: continue
		var spot: Transform3D = car.at
		_cordon(spot.origin, spot.basis.x, float(car.size.x) * 0.5 + 1.1, float(car.size.y) * 0.5 + 1.0)
		made += 1


## What people dropped along the ways out: a case burst open at the kerb, a bag, papers blown
## along the gutter, a bicycle let fall. Thicker on the big roads, which is where they walked.
func _route_debris() -> void:
	_more.seed = SEED + 1006
	var junctions: Array = _map.data.junctions
	for road: Dictionary in _map.plan.roads:
		var every: float = {"arterial": 38.0, "collector": 55.0, "grid": 70.0, "old": 80.0}.get(str(road["class"]), 0.0)
		if every == 0.0: continue
		var half := float(road.width) * 0.5
		for i: int in (road.points as Array).size() - 1:
			var a := Vector3(float(road.points[i][0]), 0, float(road.points[i][1]))
			var b := Vector3(float(road.points[i + 1][0]), 0, float(road.points[i + 1][1]))
			var long := a.distance_to(b)
			var along := (b - a) / maxf(long, 0.01)
			var s := _more.randf_range(4.0, every)
			while s < long - 4.0:
				var side := 1.0 if _more.randf() < 0.5 else -1.0
				var out := Vector3(-along.z, 0, along.x) * side
				var at := a + along * s + out * (half - _more.randf_range(0.6, 2.4))
				var clear_of_junction := true
				for junction: Dictionary in junctions:
					if absf(float(junction.x) - at.x) < 9.0 and absf(float(junction.z) - at.z) < 9.0: clear_of_junction = false
				if clear_of_junction and _painted(at.x, at.z) == 1:
					var many := 1 + int(_more.randf() < 0.45) + int(_more.randf() < 0.2)
					for m: int in many:
						var p := at + along * _more.randf_range(-1.8, 1.8) + out * _more.randf_range(-0.5, 0.4)
						var what: String = ["suitcase down", "bag", "belongings", "papers", "papers", "suitcase", "litter", "bicycle down", "belongings", "bag"][_more.randi() % 10]
						var y := float(_map.ground_height(p.x, p.z)) + float(_map.paving_lift(p.x, p.z))
						_put(what, p, along.rotated(Vector3.UP, _more.randf_range(-PI, PI)), "route", -1, 0.05, -1, y + 0.006)
				s += every * _more.randf_range(0.4, 1.9)
	# And in the gutters of the built streets, where people walked out between the parked cars:
	# blown paper and leaves caught at the kerb, now and then something dropped.
	for street: Node3D in _map.street_edges:
		if bool(street.is_round) or float(street.half) < 2.5: continue
		var half := float(street.half)
		for run: Vector2 in street.runs:
			var s := run.x + _more.randf_range(2.0, 14.0)
			while s < run.y - 2.0:
				var out := _out(street, s)
				var p: Vector3 = street.at(s, half - _more.randf_range(0.35, 1.5))
				var roll := _more.randf()
				var what: String = "papers" if roll < 0.34 else ("litter" if roll < 0.56 else ("leaves" if roll < 0.74 else ["bag", "belongings", "suitcase down", "suitcase", "bicycle down"][_more.randi() % 5]))
				_put(what, p, out.rotated(Vector3.UP, _more.randf_range(-PI, PI)), "gutter", -1, 0.04, -1, float(p.y) + 0.008)
				s += pow(_more.randf(), 1.4) * 34.0 + 6.0


# ---- overhead -----------------------------------------------------------------------------

const POLE_SETS := 8

func _overhead() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = SEED + 4
	for i: int in POLE_SETS:
		var kit := Kit.new()
		var ties := Sites.pole_kit(kit, i, dice)
		_pole_sets.append([kit, ties])
	var at_set: Array = []
	for i: int in POLE_SETS: at_set.append({})
	var number := 0
	# The built streets' poles: their line carries on as it is; this is what hangs below it.
	for street: Node3D in _map.street_edges:
		if (street.poles as PackedFloat32Array).is_empty(): continue
		var line: Array = []
		for s: float in street.poles:
			var foot: Vector3 = street._lifted(s, float(street.pole_out), float(street.top(s)))
			var road := -_out(street, s)
			line.append(_stand_pole(at_set, foot, road, number, street))
			number += 1
		_string(line, dice)
		for pole: Dictionary in line: _feed(pole, street, dice)
	_join_lines(dice)
	_painted_road_poles(at_set, number, dice)
	for i: int in POLE_SETS:
		var kit: Kit = _pole_sets[i][0]
		var mesh := kit.mesh(_stuff)
		for key: Vector2i in at_set[i]:
			var list: Array = at_set[i][key]
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = mesh
			many.instance_count = list.size()
			var middle := Vector3.ZERO
			for t: Transform3D in list: middle += t.origin / float(list.size())
			for k: int in list.size(): many.set_instance_transform(k, Transform3D((list[k] as Transform3D).basis, (list[k] as Transform3D).origin - middle))
			var node := MultiMeshInstance3D.new()
			node.name = "PoleFittings_%d_%d_%d" % [i, key.x, key.y]
			node.multimesh = many
			node.position = middle
			node.visibility_range_end = 330.0
			node.visibility_range_end_margin = 30.0
			node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(node)


func _stand_pole(at_set: Array, foot: Vector3, road: Vector3, number: int, street: Node3D) -> Dictionary:
	var spot := Transform3D(Basis(Vector3.UP.cross(road), Vector3.UP, road), foot)
	var which := number % POLE_SETS
	var key := Vector2i(floori(foot.x / 128.0), floori(foot.z / 128.0))
	if not at_set[which].has(key): at_set[which][key] = []
	(at_set[which][key] as Array).append(spot)
	var pole := {"at": spot, "ties": _pole_sets[which][1], "street": street, "links": 0}
	_poles.append(pole)
	return pole


func _wire(a: Vector3, b: Vector3, sag: float, radius: float, colour := Color(0.055, 0.056, 0.06)) -> void:
	var cell := _band((a + b) * 0.5, TALL)
	var base := _origin((a + b) * 0.5)
	cell.paint(colour, Kit.RUBBER)
	Sites.cable(cell, a - base, b - base, sag, radius, 7, 3 if radius < 0.012 else 4)


## The low line and the telephone bundles from pole to pole.
func _string(line: Array, dice: RandomNumberGenerator) -> void:
	for i: int in line.size() - 1: _span(line[i], line[i + 1], dice)


func _span(a: Dictionary, b: Dictionary, dice: RandomNumberGenerator) -> void:
	var pa: Transform3D = a.at
	var pb: Transform3D = b.at
	var long := pa.origin.distance_to(pb.origin)
	if long > 48.0 or long < 3.0: return
	var by := minf(long / 32.0, 1.2)
	a.links += 1
	b.links += 1
	for k: int in 3: _wire(pa * (a.ties.low[k] as Vector3), pb * (b.ties.low[k] as Vector3), (0.42 + 0.05 * float(k)) * by, 0.009)
	var thick: Array[float] = [0.026, 0.016, 0.020]
	for k: int in 3:
		var p: Vector3 = pa * (a.ties.comms[k] as Vector3)
		var q: Vector3 = pb * (b.ties.comms[k] as Vector3)
		var sag := ([0.62, 0.48, 0.55][k] as float) * by * dice.randf_range(0.85, 1.2)
		_wire(p, q, sag, thick[k])
		# (The thin one it is slung from, a hand above it.)
		if k != 1: _wire(p + Vector3.UP * 0.05, q + Vector3.UP * 0.05, sag * 0.86, 0.005)
		if k == 0 or dice.randf() < 0.35:
			var t := 1.3 / long
			var at := p.lerp(q, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
			var cell := _band(at, TALL)
			var along := (q - p) + Vector3.DOWN * sag * 4.0 * (1.0 - 2.0 * t)
			Sites.joint(cell, at - _origin(at) - Vector3.UP * 0.02, along, dice.randf() < 0.6)


## The cables from a pole to the houses round it: a power drop to each the street did not feed
## already, and a telephone wire beside every one.
func _feed(pole: Dictionary, street: Node3D, dice: RandomNumberGenerator) -> void:
	var foot: Vector3 = (pole.at as Transform3D).origin
	for drop: Dictionary in street.service_drop_log:
		if Vector2((drop.pole as Vector3).x - foot.x, (drop.pole as Vector3).z - foot.z).length() > 0.3: continue
		pole.fed = [int(drop.building)]
		_phone(pole, drop.landing, dice)
	var fed: Array = pole.get("fed", [])
	var near: Array = []
	for pair: Array in street._drop_candidates():
		var box: Array = pair[1]
		if absf(float(box[0]) - foot.x) > 24.0 or absf(float(box[2]) - foot.z) > 24.0 or fed.has(int(pair[0])) or _fed.has(int(pair[0])): continue
		near.append(pair)
	for n: int in 4:
		if near.is_empty(): return
		var start: Vector3 = foot + Vector3.UP * (8.65 - 0.28 * float(n % 3))
		var chosen: Array = street._drop_landing(start, near)
		if chosen.is_empty() or float(chosen[3]) > 19.0: return
		var index := int(chosen[1])
		for k: int in range(near.size() - 1, -1, -1):
			if int(near[k][0]) == index: near.remove_at(k)
		_fed[index] = true
		var landing: Vector3 = chosen[0]
		if not _sky_clear(start, landing, index): continue
		var away := (start - landing) * Vector3(1, 0, 1)
		var tie := landing + away.normalized() * 0.12
		_wire(landing, tie, 0.0, 0.016)
		_wire(start, tie, 0.22 + 0.015 * float(chosen[3]), 0.010)
		_wire(start + Vector3.DOWN * 0.03, tie + Vector3.DOWN * 0.015, 0.27 + 0.015 * float(chosen[3]), 0.010)
		_phone(pole, landing, dice)
		_counts["house drop"] = int(_counts.get("house drop", 0)) + 1


var _fed := {}

func _phone(pole: Dictionary, landing: Vector3, dice: RandomNumberGenerator) -> void:
	var from: Vector3 = (pole.at as Transform3D) * (pole.ties.comms[dice.randi() % 3] as Vector3)
	var away := ((from - landing) * Vector3(1, 0, 1)).normalized()
	var to := landing + away * 0.05 + away.cross(Vector3.UP) * 0.22 + Vector3.DOWN * 0.30
	if from.y < to.y + 0.2: return
	_wire(from, to, 0.30, 0.0055)


func _sky_clear(a: Vector3, b: Vector3, skip: int) -> bool:
	for k: int in range(1, 9):
		var p := a.lerp(b, float(k) / 10.0)
		if _map.world.solid_at(p.x, p.z, skip): return false
	return true


## Where one street's line ends near another's, a span goes over to it: a line that fed nothing
## and came from nowhere would only be scenery.
func _join_lines(dice: RandomNumberGenerator) -> void:
	for i: int in _poles.size():
		var a: Dictionary = _poles[i]
		if int(a.links) > 1: continue
		var best := -1
		var gap := 46.0
		for j: int in _poles.size():
			var b: Dictionary = _poles[j]
			if i == j or b.street == a.street or a.get("joined", -1) == j: continue
			var d := (a.at as Transform3D).origin.distance_to((b.at as Transform3D).origin)
			if d < gap and d > 5.0 and _sky_clear((a.at as Transform3D).origin, (b.at as Transform3D).origin, -1):
				gap = d
				best = j
		if best < 0: continue
		_poles[best]["joined"] = i
		_span(a, _poles[best], dice)
		# (The high line goes over too.)
		for off: float in [-0.5, 0.0, 0.5]:
			var pa: Transform3D = a.at
			var pb: Transform3D = _poles[best].at
			_wire(pa * Vector3(0.1, 10.5, off), pb * Vector3(0.1, 10.5, off), 0.5 * minf(gap / 32.0, 1.0), 0.013)


## A pole line down one side of the older roads that are only painted yet, with the same poles.
func _painted_road_poles(at_set: Array, number: int, dice: RandomNumberGenerator) -> void:
	var bare := Kit.new()
	_bare_pole(bare)
	var mesh := bare.mesh(_stuff)
	var stood := {}
	for road: Dictionary in _map.plan.roads:
		if not str(road["class"]) in ["collector", "old"] or str(road.name).begins_with("Tram"): continue
		var half := float(road.width) * 0.5
		var side := 1.0 if hash(str(road.name)) % 2 else -1.0
		var line: Array = []
		for i: int in (road.points as Array).size() - 1:
			var a := Vector3(float(road.points[i][0]), 0, float(road.points[i][1]))
			var b := Vector3(float(road.points[i + 1][0]), 0, float(road.points[i + 1][1]))
			var long := a.distance_to(b)
			var along := (b - a) / maxf(long, 0.01)
			var out := Vector3(-along.z, 0, along.x) * side
			var s := 8.0
			while s < long - 3.0:
				var found := Vector3.INF
				for try: int in 6:
					for off: float in [0.9, 1.6]:
						var p := a + along * (s + float(try) * 1.5) + out * (half + off)
						if _painted(p.x, p.z) == 1 or _painted(p.x - out.x * 2.4, p.z - out.z * 2.4) != 1: continue
						if not _clear(p, along, 0.25, 0.25, 0.15) or _on_built(p, 12.0): continue
						found = p
						break
					if found.is_finite(): break
				if found.is_finite():
					found.y = float(_map.ground_height(found.x, found.z))
					var pole := _stand_pole(at_set, found, -out, number, null)
					number += 1
					line.append(pole)
					_rect(Vector2(found.x, found.z), along, 0.24, 0.24, "pole")
					(_map.taken as Array).append([found, 0.4])
					_box(Transform3D(Basis.IDENTITY, found + Vector3.UP * 5.5), Vector3(0.27, 11.0, 0.27))
					var key := Vector2i(floori(found.x / 256.0), floori(found.z / 256.0))
					if not stood.has(key): stood[key] = []
					(stood[key] as Array).append(pole.at)
				elif not line.is_empty() and _is_gap(line, a + along * s):
					_string_all(line, dice)
					line = []
				s += 33.0
		_string_all(line, dice)
	for key: Vector2i in stood:
		var list: Array = stood[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = list.size()
		var middle := Vector3.ZERO
		for t: Transform3D in list: middle += t.origin / float(list.size())
		for k: int in list.size(): many.set_instance_transform(k, Transform3D((list[k] as Transform3D).basis, (list[k] as Transform3D).origin - middle))
		var node := MultiMeshInstance3D.new()
		node.name = "Poles_%d_%d" % [key.x, key.y]
		node.multimesh = many
		node.position = middle
		node.visibility_range_end = 900.0
		add_child(node)
	_counts["road poles"] = number


func _is_gap(line: Array, p: Vector3) -> bool:
	return (line[line.size() - 1].at as Transform3D).origin.distance_to(p) > 46.0


func _string_all(line: Array, dice: RandomNumberGenerator) -> void:
	_string(line, dice)
	for i: int in line.size() - 1:
		var pa: Transform3D = line[i].at
		var pb: Transform3D = line[i + 1].at
		if pa.origin.distance_to(pb.origin) > 48.0: continue
		for seat: float in [-0.75, -0.3, 0.6]: _wire(pa * Vector3(0.145, 10.57, seat), pb * Vector3(0.145, 10.57, seat), 0.55, 0.013)


## The pole itself, as map1_street.gd makes one: concrete, its cross-arm, three insulators.
func _bare_pole(kit: Kit) -> void:
	kit.paint(Street.POLE_CONCRETE, Kit.CONCRETE)
	kit.rod(Vector3(0, -0.2, 0), Vector3(0, Street.POLE_HIGH, 0), Street.POLE_FOOT_RADIUS, 16, Street.POLE_TOP_RADIUS)
	kit.paint(Color(0.50, 0.51, 0.52), Kit.STEEL)
	kit.box(Vector3(Street.POLE_TOP_RADIUS + 0.05, Street.POLE_HIGH - Street.ARM_BELOW_TOP, 0), Vector3(0.075, 0.075, 1.8), 0.006)
	kit.paint(Color(0.66, 0.65, 0.61), Kit.ENAMEL)
	for seat: float in Street.ARM_SEATS: kit.lathe(Transform3D(Basis.IDENTITY, Vector3(Street.POLE_TOP_RADIUS + 0.05, Street.POLE_HIGH - Street.ARM_BELOW_TOP + 0.0375, seat)), PackedVector2Array([Vector2(0.045, 0), Vector2(0.048, 0.03), Vector2(0.03, 0.06), Vector2(0.04, 0.09), Vector2(0.028, 0.13), Vector2(0, 0.135)]), 10)


# ---- drawing ------------------------------------------------------------------------------

func _commit() -> void:
	for key: Vector3i in _cells:
		var kit: Kit = _cells[key]
		if kit.v.is_empty(): continue
		_triangles += kit.triangles()
		var node := MeshInstance3D.new()
		node.name = "Things_%d_%d_%d" % [key.x, key.y, key.z]
		node.mesh = kit.mesh(_stuff, _pane)
		node.position = Vector3((float(key.x) + 0.5) * CELL, 0, (float(key.y) + 0.5) * CELL)
		node.visibility_range_end = float(REACH[key.z])
		node.visibility_range_end_margin = FADE
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if key.z == SMALL: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_cells.clear()
	_library.clear()
