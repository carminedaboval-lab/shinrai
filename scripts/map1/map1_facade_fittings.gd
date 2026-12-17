extends Node3D
## What is fixed to the outside of the buildings nobody can go into: balconies with their
## dividing boards, air-con units and washing; air-con units on brackets by other windows;
## rainwater pipes, gas risers with a heater at each floor, electricity meters, extract hoods;
## a steel stair up the rear of some; a canopy over the street door; and on the roof the stair
## head, a water tank on its stand, condensers, aerials, panels and rails.
##
## map1_facades.gd decides where the windows, balconies and stairs are and leaves it in `plans`;
## this only builds to that, so a unit is beside a window that is there and a balcony has a window
## to step out of. Everything goes somewhere: a rain pipe runs from the roof edge to a gully, a
## gas riser from its meter to its heaters, a unit's pipes into the wall by its window, a tank's
## feed into the stair head. What a building has is thrown from where it stands.
##
## How it is drawn: every kind of thing is one mesh, in MultiMesh cells. The plain parts are a box
## or a pipe stretched to size. What gives a building its outline (slabs, balcony fronts, stairs,
## roof plant) is drawn at any distance and casts shadows; the small things are in cells of 150 or 200 m
## that fade out where the nearest is over 100 m off and a few pixels high.
##
## What is big enough to stand on or take hold of is solid (layer 1): balcony slabs, fronts and
## ends, stair flights and landings, wall units, roof plant. The box shapes are shared by size.

const Facades := preload("res://scripts/map1/map1_facades.gd")
const Shapes := preload("res://scripts/map1/map1_fitting_shapes.gd")
const FITTING_SHADER := "res://scripts/map1/map1_fitting.gdshader"
const CLOTH_SHADER := "res://scripts/map1/map1_fitting_cloth.gdshader"
const GLOW_SHADER := "res://scripts/map1/map1_fitting_glow.gdshader"
const TONE := "res://assets/shinrai/near_city/textures/plastered_wall_03_diff.jpg"

## Each kind of thing: [cell in metres, how far the middle of a cell may be and still be drawn
## (0 at any distance), whether it casts a shadow].
const SORTS := {
	"slab": [200.0, 0.0, true],
	"roof_block": [200.0, 520.0, false], "roof_pipe": [200.0, 460.0, false], "tank": [200.0, 900.0, false], "roof_unit": [200.0, 560.0, true], "aerial": [200.0, 420.0, false],
	"block": [150.0, 245.0, false], "pipe": [150.0, 245.0, false], "unit": [150.0, 245.0, false], "wall_unit": [150.0, 245.0, false], "heater": [200.0, 265.0, false],
	"meter": [200.0, 250.0, false], "hood": [200.0, 250.0, false], "washing": [150.0, 245.0, false],
	# (Round 2.) Pot plants and dishes on balconies; the light a lamp throws on the wall and floor
	# round it, at dusk only.
	"plant": [150.0, 200.0, false], "dish": [200.0, 300.0, false], "glow": [200.0, 320.0, false],
}
## Round 2 (2026-12-16): open corridors with their doors and lamps, what a blank side wall carries,
## balconies that differ home by home, dressed stair heads, the small hoods and shutter boxes of
## a shut house, and lamps at doors, landings and corridors that are lit at dusk. Its own dice, so
## everything round 1 put down stays where it was; `-- --no-fittings2` leaves all of it out.
var _round2 := true
var _dice := RandomNumberGenerator.new()
var _dark := 0.0
const LAMP := Color(1.0, 0.86, 0.66)
const COOL_LAMP := Color(0.86, 0.92, 1.0)
const FADE := 18.0
## What a thing is made of: for the plain parts drawn with the wall's own shader...
const SHEET := 6.0       # milky sheet
const PAINT := 7.0       # painted metal
## ...and for the rest (map1_fitting.gdshader).
const PLASTIC := 0.0
const STEEL := 1.0
const STONE := 2.0
const DARK_GLASS := 3.0
const IVORY := Color(0.60, 0.585, 0.53)
const PALE := Color(0.64, 0.64, 0.62)
const GREY := Color(0.30, 0.31, 0.31)
const ZINC := Color(0.50, 0.52, 0.53)
const CLOTHS: Array[Color] = [Color(0.78, 0.78, 0.75), Color(0.74, 0.75, 0.76), Color(0.70, 0.66, 0.58), Color(0.06, 0.085, 0.17), Color(0.20, 0.23, 0.27), Color(0.30, 0.43, 0.52), Color(0.52, 0.36, 0.34), Color(0.09, 0.09, 0.10), Color(0.46, 0.50, 0.42)]
## Every aerial in town looks at the same transmitter.
const TRANSMITTER := Vector3(0.83, 0.0, -0.56)

var report := {}
var _map: Node3D
var _facades: Node3D
var _lists: Dictionary = {}
var _counts: Dictionary = {}
var _solids: Dictionary = {}
var _here: Dictionary = {}
var _solids_here: Array = []
var _boxes: Dictionary = {}
var _solid_count := 0
var _wires: Array = []
var _rng := RandomNumberGenerator.new()
# The wall being worked on: a point on it at height 0, along it, and out of it.
var _wall := Vector3.ZERO
var _along := Vector3.RIGHT
var _out := Vector3.BACK


static func install(map: Node3D) -> Node3D:
	var facades := map.get_node_or_null("Facades")
	if facades == null or (facades.plans as Dictionary).is_empty(): return null
	var group := new()
	group.name = "FacadeFittings"
	map.add_child(group)
	group._build(map, facades)
	return group


func _build(map: Node3D, facades: Node3D) -> void:
	var started := Time.get_ticks_usec()
	var memory := Performance.get_monitor(Performance.MEMORY_STATIC)
	_map = map
	_facades = facades
	for sort: String in SORTS: _lists[sort] = {}
	_round2 = not ("--no-fittings2" in OS.get_cmdline_user_args())
	_dark = Facades.after_dark
	# Where the street's own wires run, pole to pole: nothing is hung out into them.
	for street: Node3D in map.street_edges:
		var last := Vector3.INF
		for s: float in street.poles:
			var at: Vector3 = street.at(s, street.pole_out)
			_wires.append([at if last == Vector3.INF else last, at])
			last = at
	for index: int in facades.plans:
		var plan: Dictionary = facades.plans[index]
		_rng.seed = hash([index, roundi((plan.centre as Vector3).x * 10.0), 0xf177])
		if (plan.windows as Array).is_empty(): continue
		_dice.seed = hash([index, 0x2f17])
		plan["corridor"] = -1
		_stand_in_cell(plan.centre)
		_balconies(plan)
		if not (plan.stair as Dictionary).is_empty(): _stair(plan)
		if _round2: _corridor(plan)
		var used := _services(plan)
		_wall_units(plan, used)
		_street_door(plan)
		if _round2: _grilles(plan)
		if bool(plan.low):
			_gutters(plan)
			if _round2: _house_bits(plan)
		else:
			_rain_pipes(plan)
			_roof(index, plan)
			if _round2: _blank_walls(plan)
			if int(plan.finish) in [Facades.CONCRETE, Facades.LONG_TILE]:
				_face_wall(plan.sides[int(plan.front)])
				_example("finish_%d" % int(plan.finish), _spot(0.0, 0.0, 0.0))
	var placed_ms := (Time.get_ticks_usec() - started) / 1000
	var before := Performance.get_monitor(Performance.MEMORY_STATIC)
	_make_solids()
	var solids_mb := (Performance.get_monitor(Performance.MEMORY_STATIC) - before) / 1048576.0
	var solids_ms := (Time.get_ticks_usec() - started) / 1000 - placed_ms
	var drawn := _commit()
	facades.plans.clear()
	_lists.clear()
	var near: Dictionary = {}
	for what: String in _examples:
		var list: Array = _examples[what]
		list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		near[what] = list.slice(0, 6)
	report = {"round2": _round2, "near": near, "counts": _counts, "cells": drawn.x, "triangles": drawn.y, "solids": _solid_count, "solid_bodies": _solids.size(), "box_shapes": _boxes.size(), "solids_mb": snappedf(solids_mb, 0.1), "solids_ms": solids_ms, "memory_mb": snappedf((Performance.get_monitor(Performance.MEMORY_STATIC) - memory) / 1048576.0, 0.1), "place_ms": placed_ms, "build_ms": (Time.get_ticks_usec() - started) / 1000}


# ---- putting things down ------------------------------------------------------------------

func _face_wall(side: Dictionary) -> void:
	_wall = side.wall
	_along = side.along
	_out = side.out


## A point on the wall: `s` along it, at height `y`, `d` out.
func _spot(s: float, y: float, d: float) -> Vector3:
	return Vector3(_wall.x + _along.x * s + _out.x * d, y, _wall.z + _along.z * s + _out.z * d)


## Everything on one building goes in the cells its middle is in: the lists are looked up once.
func _stand_in_cell(centre: Vector3) -> void:
	for sort: String in SORTS:
		var size: float = SORTS[sort][0]
		var key := Vector2i(floori(centre.x / size), floori(centre.z / size))
		if not _lists[sort].has(key): _lists[sort][key] = []
		_here[sort] = _lists[sort][key]
	var solid_key := Vector2i(floori(centre.x / 100.0), floori(centre.z / 100.0))
	if not _solids.has(solid_key): _solids[solid_key] = []
	_solids_here = _solids[solid_key]


func _put(sort: String, at: Vector3, x: Vector3, y: Vector3, z: Vector3, colour: Color, made: float, own := 0.0, glow := 0.0) -> void:
	(_here[sort] as Array).append_array([x.x, y.x, z.x, at.x, x.y, y.y, z.y, at.y, x.z, y.z, z.z, at.z, colour.r, colour.g, colour.b, 1.0, made, own, glow, 0.0])


## A plain box on the wall being worked on, from its middle and size. `glow` (fitting shader
## sorts only) is how bright it shines at dusk.
func _bar(sort: String, s: float, y: float, d: float, wide: float, high: float, deep: float, colour: Color, made: float, own := 0.35, glow := 0.0) -> void:
	(_here[sort] as Array).append_array([
		_along.x * wide, 0.0, _out.x * deep, _wall.x + _along.x * s + _out.x * d,
		0.0, high, 0.0, y,
		_along.z * wide, 0.0, _out.z * deep, _wall.z + _along.z * s + _out.z * d,
		colour.r, colour.g, colour.b, 1.0, made, own if made < 4.0 else 0.0, glow, 0.0])


## A round pipe from one point to another.
func _pipe(a: Vector3, b: Vector3, across: float, colour: Color, made := STEEL, sort := "pipe") -> void:
	var run := b - a
	var up := run.normalized()
	var x := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	_put(sort, (a + b) * 0.5, x * across, run, x.cross(up) * across, colour, made, 0.4)


## Something solid, from its middle, its axes and its size.
func _solid(at: Vector3, turn: Basis, size: Vector3) -> void:
	_solids_here.append([Transform3D(turn, at), Vector3i(maxi(1, roundi(size.x * 20.0)), maxi(2, roundi(size.y * 50.0)), maxi(2, roundi(size.z * 50.0)))])
	_solid_count += 1


## One body a 100 m cell, with no node for each shape. Boxes of one size are one shape.
func _make_solids() -> void:
	for key: Vector2i in _solids:
		if (_solids[key] as Array).is_empty(): continue
		var body := StaticBody3D.new()
		body.name = "FittingSolids_%d_%d" % [key.x, key.y]
		# (Layer 2: met by the player, zombies and bullets; left out of the world's look test, which
		# would take a small fitting for something that hides a building and swap it in sight.)
		body.collision_layer = 2
		body.collision_mask = 0
		for entry: Array in _solids[key]:
			var sized: Vector3i = entry[1]
			if not _boxes.has(sized):
				var shape := BoxShape3D.new()
				shape.size = Vector3(sized) * Vector3(0.05, 0.02, 0.02)
				_boxes[sized] = shape
			var holder := body.create_shape_owner(body)
			body.shape_owner_set_transform(holder, entry[0])
			body.shape_owner_add_shape(holder, _boxes[sized])
		add_child(body)


func _solid_bar(s: float, y: float, d: float, size: Vector3) -> void:
	_solid(_spot(s, y, d), Basis(_along, Vector3.UP, _out), size)


func _tally(what: String, n := 1) -> void:
	_counts[what] = int(_counts.get(what, 0)) + n


func _ground(s: float, d: float, paved := false) -> float:
	var at := _spot(s, 0.0, d)
	return float(_map.ground_height(at.x, at.z)) + (float(_map.paving_lift(at.x, at.z)) if paved else 0.0)


## Whether another building comes higher than `y` at this spot off the wall.
func _crowded(index_top: float, s: float, d: float) -> bool:
	var at := _spot(s, 0.0, d)
	return float(_facades._neighbour_top(at.x, at.z, -1)) > index_top


# ---- balconies ----------------------------------------------------------------------------

func _balconies(plan: Dictionary) -> void:
	if int(plan.terrace) < 0: return
	var side: Dictionary = plan.sides[int(plan.terrace)]
	_face_wall(side)
	var wide: float = side.wide
	var storey: float = plan.storey
	var bay: float = plan.bay
	var depth := _rng.randf_range(0.98, 1.28)
	# The front: 0 solid in the wall's own finish, 1 solid to the thigh with a rail over it,
	# 2 milky glass between posts.
	var style: int = [0, 0, 1, 1, 2][_rng.randi() % 5] if str(plan.what) != "luxury" else [0, 2, 2][_rng.randi() % 3]
	var colour: Color = plan.colour
	var made := float(plan.finish)
	var front_colour := colour
	var front_made := made
	if _rng.randf() < 0.35:
		# A dark building often has pale fronts, and a pale one its fronts a shade down.
		front_colour = Color(0.58, 0.57, 0.53) if colour.get_luminance() < 0.22 else colour * 0.72
		front_made = float(Facades.RENDER)
	var slab_colour := Color(0.50, 0.49, 0.46) if _rng.randf() < 0.5 else colour.lerp(Color(0.5, 0.5, 0.48), 0.4)
	var rail_colour: Color = [Color(0.36, 0.37, 0.38), Color(0.055, 0.045, 0.038), Color(0.60, 0.60, 0.58), Color(0.03, 0.03, 0.033)][int(plan.sash)]
	var split := _rng.randf() < 0.30
	var rows: Array = plan.balconies
	var per := 1 if bay >= 3.2 else 2
	var top_level := -1
	var hung_levels: Dictionary = {}
	for row: Array in rows:
		var level: int = row[1]
		var count: int = row[2]
		var floor_at := float(plan.base) + float(level) * storey
		if _in_wires(wide, depth, floor_at):
			_window_rails(plan, level, rail_colour)
			continue
		top_level = maxi(top_level, level)
		hung_levels[level] = true
		var homes := maxi(1, roundi(float(count) / float(per)))
		var columns := float(count) / float(homes)
		# Where one home ends and the next begins, along the wall: always between two windows.
		var edges: Array[float] = []
		for n: int in homes + 1: edges.append((float(roundi(float(n) * columns)) - float(count) * 0.5) * bay)
		edges[0] = -wide * 0.5 + 0.10
		edges[homes] = wide * 0.5 - 0.10
		var apart := split and homes > 1
		if not apart: _balcony(edges[0], edges[homes], floor_at, depth, style, slab_colour, front_colour, front_made, rail_colour)
		for n: int in homes:
			var from := edges[n]
			var to := edges[n + 1]
			if apart:
				from += 0.0 if n == 0 else 0.22
				to -= 0.0 if n == homes - 1 else 0.22
				_balcony(from, to, floor_at, depth, style, slab_colour, front_colour, front_made, rail_colour)
			elif n > 0:
				# The board between two homes, light enough to be kicked through in a fire.
				_bar("slab", from, floor_at + 0.07 + minf(1.82, storey - 0.5) * 0.5, depth * 0.5 - 0.02, 0.035, minf(1.82, storey - 0.5), depth - 0.16, Color(0.56, 0.56, 0.53), float(Facades.RENDER))
				for d: float in [0.05, depth - 0.12]: _bar("block", from, floor_at + storey * 0.5 - 0.1, d, 0.045, storey - 0.2, 0.035, rail_colour, PLASTIC)
				_solid_bar(from, floor_at + 0.95, depth * 0.5, Vector3(0.05, 1.8, depth - 0.1))
			_home(plan, from, to, floor_at, depth, level)
	if top_level < 0: return
	# A slab over the top balcony too, on most: the one below it has the balcony above.
	if _rng.randf() < 0.65 and top_level == int(plan.floors) - 1:
		_bar("slab", 0.0, float(plan.top) - 0.10, depth * 0.5, wide - 0.20, 0.14, depth, slab_colour, float(Facades.CONCRETE))
		_solid_bar(0.0, float(plan.top) - 0.10, depth * 0.5, Vector3(wide - 0.20, 0.14, depth))
	# The balconies' own drain, down through every slab to the ground.
	if str(plan.trade) == "" or int(plan.terrace) != int(plan.front):
		var s := (wide * 0.5 - 0.19) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var foot := _ground(s, 0.1)
		_pipe(_spot(s, float(plan.base) + float(top_level) * storey, 0.10), _spot(s, foot, 0.10), 0.075, IVORY, PLASTIC)
		_bar("block", s, foot + 0.02, 0.12, 0.26, 0.05, 0.26, GREY, STONE)


## The slab and front of one stretch of balcony, and what makes them solid.
func _balcony(from: float, to: float, floor_at: float, depth: float, style: int, slab_colour: Color, front_colour: Color, front_made: float, rail: Color) -> void:
	var long := to - from
	var mid := (from + to) * 0.5
	_tally("balconies")
	_bar("slab", mid, floor_at - 0.10, depth * 0.5, long - (0.04 if style < 2 else 0.0), 0.17, depth, slab_colour, float(Facades.CONCRETE))
	_solid_bar(mid, floor_at - 0.10, depth * 0.5, Vector3(long, 0.17, depth))
	_solid_bar(mid, floor_at + 0.53, depth - 0.05, Vector3(long, 1.10, 0.10))
	for end: float in [from + 0.05, to - 0.05]: _solid_bar(end, floor_at + 0.53, depth * 0.5, Vector3(0.10, 1.10, depth - 0.2))
	if style < 2:
		var high := 1.10 if style == 0 else 0.72
		# (The front laps down over the slab's edge, so the joint is not a line across it.)
		_bar("slab", mid, floor_at - 0.19 + (high + 0.19) * 0.5, depth - 0.045, long + 0.012, high + 0.19, 0.10, front_colour, front_made)
		for end: float in [from + 0.05, to - 0.05]: _bar("slab", end, floor_at - 0.19 + (high + 0.19) * 0.5, depth * 0.5 - 0.05, 0.10, high + 0.19, depth - 0.095, front_colour, front_made)
		_bar("slab", mid, floor_at + high + 0.012, depth - 0.045, long + 0.05, 0.026, 0.15, rail, PAINT)
	if style == 0: return
	var posts := maxi(2, ceili(long / 1.45))
	var low := 0.72 if style == 1 else -0.02
	for n: int in posts + 1:
		var s := lerpf(from + 0.03, to - 0.03, float(n) / float(posts))
		_bar("slab", s, floor_at + (low + 1.10) * 0.5, depth - 0.05, 0.035, 1.10 - low, 0.04, rail, PAINT)
	_bar("slab", mid, floor_at + 1.11, depth - 0.05, long, 0.05, 0.065, rail, PAINT)
	for end: float in [from + 0.03, to - 0.03]: _bar("slab", end, floor_at + 1.11, depth * 0.5, 0.05, 0.05, depth - 0.05, rail, PAINT)
	if style == 2:
		var sheet := Color(0.46, 0.53, 0.52)
		for n: int in posts:
			var a := lerpf(from + 0.03, to - 0.03, float(n) / float(posts)) + 0.03
			var b := lerpf(from + 0.03, to - 0.03, float(n + 1) / float(posts)) - 0.03
			_bar("slab", (a + b) * 0.5, floor_at + 0.55, depth - 0.045, b - a, 0.94, 0.012, sheet, SHEET)
		for end: float in [from + 0.03, to - 0.03]: _bar("slab", end, floor_at + 0.55, depth * 0.5 - 0.02, 0.012, 0.94, depth - 0.16, sheet, SHEET)
		_bar("slab", mid, floor_at + 0.045, depth - 0.05, long, 0.04, 0.05, rail, PAINT)


## What one home keeps on its balcony: the air-con's outdoor unit, a pole for the washing, and
## on some the washing.
func _home(plan: Dictionary, from: float, to: float, floor_at: float, depth: float, level: int) -> void:
	var storey: float = plan.storey
	var unit_at := INF
	if _rng.randf() < 0.86:
		# At the end of the balcony away from the window's own stretch, its back to the wall.
		var last := -INF
		var half := 0.83
		for window: Array in plan.windows:
			if int(window[2]) != int(plan.terrace) or int(window[3]) != level: continue
			var offset: float = window[4]
			if offset > from and offset < to: last = maxf(last, offset)
			half = float(Facades.UNITS[str(window[0])].w) * 0.5
		var s := to - 0.56 if last == -INF else minf(to - 0.56, last + half + 0.50)
		_unit(s, floor_at - 0.015, 0.25)
		unit_at = s
		_tally("balcony_units")
		var top := floor_at + minf(2.16, storey - 0.35)
		_pipe_cover(s + 0.36, floor_at + 0.30, top, 0.10)
	if _rng.randf() < 0.55 and to - from > 1.7:
		var y := floor_at + minf(1.78, storey - 0.75)
		var d := depth * 0.66
		var a := from + 0.30
		var b := minf(to - 0.30, from + 3.2)
		for s: float in [a + 0.12, b - 0.12]: _bar("block", s, y + 0.03, d * 0.5, 0.022, 0.03, d + 0.06, PALE, PLASTIC)
		_pipe(_spot(a, y, d), _spot(b, y, d), 0.030, ZINC)
		_tally("washing_poles")
		if _rng.randf() < 0.50:
			var s := a + 0.40
			var kind := _rng.randi() % 3
			while s < b - 0.30 and _rng.randf() < 0.88:
				if _rng.randf() < 0.4: kind = _rng.randi() % 3
				var size := _rng.randf_range(0.85, 1.05)
				var lean := _out.rotated(Vector3.UP, _rng.randf_range(-0.10, 0.10) if kind == 0 else _rng.randf_range(-0.5, 0.5))
				_put("washing", _spot(s, y + 0.014, d), Vector3.UP.cross(lean) * size, Vector3(0, size * (0.9 if storey < 2.8 else 1.0), 0), lean, CLOTHS[_rng.randi() % CLOTHS.size()], float(kind), _rng.randf())
				_tally("washing")
				s += (0.70 if kind == 0 else 0.52) * size + _rng.randf_range(0.02, 0.22)
	if _round2: _belongings(plan, from, to, floor_at, depth, level, unit_at)


## A rail across each tall window that was to have a balcony and cannot.
func _window_rails(plan: Dictionary, level: int, rail: Color) -> void:
	for window: Array in plan.windows:
		if int(window[2]) != int(plan.terrace) or int(window[3]) != level: continue
		var floor_at: float = (window[1] as Vector3).y
		var half := float(Facades.UNITS[str(window[0])].w) * 0.5 + 0.06
		for y: float in [0.18, 1.06]: _bar("block", window[4], floor_at + y, 0.09, half * 2.0, 0.04, 0.035, rail, PLASTIC)
		for n: int in 5: _bar("block", float(window[4]) + lerpf(-half, half, float(n) / 4.0), floor_at + 0.62, 0.09, 0.022, 0.88, 0.022, rail, PLASTIC)
		for s: float in [-half, half]: _bar("block", float(window[4]) + s, floor_at + 1.06, 0.045, 0.03, 0.03, 0.09, rail, PLASTIC)
		_tally("window_rails")


## Whether the street's poles or wires pass where this balcony would hang.
func _in_wires(wide: float, depth: float, floor_at: float) -> bool:
	for run: Array in _wires:
		var a: Vector3 = (run[0] as Vector3) - _wall
		var b: Vector3 = (run[1] as Vector3) - _wall
		var a2 := Vector2(a.dot(_along), a.x * _out.x + a.z * _out.z)
		var b2 := Vector2(b.dot(_along), b.x * _out.x + b.z * _out.z)
		var reach := wide * 0.5 + 0.35
		if maxf(a2.x, b2.x) < -reach or minf(a2.x, b2.x) > reach or minf(a2.y, b2.y) > depth + 0.45 or maxf(a2.y, b2.y) < -0.3: continue
		# (The pole itself at any height; the wires between only as high as they hang.)
		for pole: Vector2 in [a2, b2]:
			if absf(pole.x) < reach and pole.y > -0.2 and pole.y < depth + 0.45: return true
		if floor_at + 2.4 < (run[0] as Vector3).y + 6.4: continue
		if absf(b2.x - a2.x) < 0.01: return true
		for s: float in [-reach, 0.0, reach]:
			var t := (s - a2.x) / (b2.x - a2.x)
			if t < 0.0 or t > 1.0: continue
			var d := lerpf(a2.y, b2.y, t)
			if d > -0.3 and d < depth + 0.45: return true
	return false


# ---- on the walls -------------------------------------------------------------------------

## An outdoor unit standing at `y`, its middle `d` out of the wall.
func _unit(s: float, y: float, d: float, sort := "unit") -> void:
	var size := _rng.randf_range(0.94, 1.06) if sort == "unit" else 1.0
	_put(sort, _spot(s, y, d), _along * size, Vector3(0, size, 0), _out, IVORY.lerp(PALE, _rng.randf()) * _rng.randf_range(0.86, 1.04), PLASTIC, _rng.randf_range(0.1, 0.75))


## The cover over a unit's pipes: out of its side, up the wall, and in by the window's head.
func _pipe_cover(s: float, from: float, to: float, d: float) -> void:
	var tint := IVORY * _rng.randf_range(0.82, 1.05)
	_bar("block", s, (from + to) * 0.5, 0.034, 0.072, to - from, 0.062, tint, PLASTIC)
	_bar("block", s, to + 0.03, 0.040, 0.105, 0.115, 0.080, tint, PLASTIC)
	if d > 0.0: _bar("block", s, from + 0.02, (d + 0.03) * 0.5 + 0.02, 0.060, 0.055, d + 0.05, Color(0.50, 0.49, 0.45), PLASTIC)


## Units beside or under the windows of the walls with no balcony.
func _wall_units(plan: Dictionary, used: Dictionary) -> void:
	# (A block of flats has most of its units out on the balconies.)
	var share := 0.12 if str(plan.what) == "office" else (0.24 if not (plan.balconies as Array).is_empty() else 0.42)
	var bay: float = plan.bay
	var chosen: Dictionary = {}
	for window: Array in plan.windows:
		var name_of := str(window[0])
		var side: int = window[2]
		var level: int = window[3]
		if name_of in ["door", "steel", "terrace", "terrace_wide"]: continue
		var wide: float = plan.sides[side].wide
		var half := float(Facades.UNITS[name_of].w) * 0.5
		var high := float(Facades.UNITS[name_of].h)
		var offset: float = window[4]
		var sill: float = (window[1] as Vector3).y
		var is_front := side == int(plan.front) and bool(plan.on_road)
		_face_wall(plan.sides[side])
		# The flats over each other are the same flat: what one has beside a window, so have most.
		var key := Vector2i(side, roundi(offset * 100.0))
		if not chosen.has(key): chosen[key] = [_rng.randf() < share * (0.55 if is_front else 1.0), _rng.randf() < (0.06 if is_front else 0.24)]
		if bool(chosen[key][0]) and _rng.randf() < 0.74 and not (level == 0 and is_front) and side != int(plan.corridor):
			var beside := bay - half * 2.0 >= 1.06 and offset + half + 1.12 < wide * 0.5 - 0.3 and not used.has(side)
			var s := offset + half + 0.60 if beside else offset + (half - 0.40 if half > 0.5 else 0.0)
			var y := sill - 0.06 if beside else sill - 0.76
			var d := 0.225
			var ground := _ground(offset, 0.3) if level == 0 else 0.0
			if level == 0:
				y = ground + 0.05
				d = 0.27
				if y + 0.64 > sill and not beside: continue
			if _crowded(y, s, 0.55): continue
			_unit(s, y, d, "unit" if level == 0 else "wall_unit")
			_tally("wall_units")
			_solid_bar(s, y + 0.31, d, Vector3(0.80, 0.62, 0.30))
			if level == 0:
				for x: float in [-0.29, 0.29]: _bar("block", s + x, ground + 0.02, d, 0.11, 0.08, 0.40, GREY, STONE)
				(_map.taken as Array).append([_spot(s, ground, d), 0.5])
			var up := sill + high - 0.06 if beside else sill - 0.10
			if beside: _pipe_cover(s + 0.36, y + 0.25, up, 0.10 if level == 0 else 0.0)
			else:
				# Under a window the pipes go in through the wall below the sill.
				_bar("block", s + 0.47, y + 0.40, 0.05, 0.10, 0.30, 0.09, IVORY, PLASTIC)
		if bool(chosen[key][1]) and name_of != "wide" and offset - half - 0.30 > -wide * 0.5 + 0.35 and side != int(plan.corridor):
			_put("hood", _spot(offset - half - 0.27, sill + high - 0.12, 0.0), _along, Vector3.UP, _out, ZINC if _rng.randf() < 0.6 else PALE, STEEL, _rng.randf_range(0.2, 0.9))
			_tally("hoods")


## Gas up the back and electricity up the side. Returns the sides whose windows have something
## beside them already.
func _services(plan: Dictionary) -> Dictionary:
	var used: Dictionary = {}
	var storey: float = plan.storey
	if str(plan.what) != "office" and _rng.randf() < 0.75:
		# A wall that is neither the front nor the balconies', and a column of windows on it.
		var first := _rng.randi() % 4
		for n: int in 4:
			var side := (first + n) % 4
			if side == int(plan.front) or side == int(plan.terrace) or side == int(plan.corridor): continue
			var column: Array = []
			for window: Array in plan.windows:
				if int(window[2]) != side or str(window[0]) == "steel": continue
				if column.is_empty() or absf(float(window[4]) - float(column[0][4])) < 0.05: column.append(window)
			if column.size() < 1: continue
			_face_wall(plan.sides[side])
			var half := float(Facades.UNITS[str(column[0][0])].w) * 0.5
			var s := float(column[0][4]) - half - 0.42
			if s < -float(plan.sides[side].wide) * 0.5 + 0.55 or (not (plan.stair as Dictionary).is_empty() and int(plan.stair.side) == side): continue
			if _crowded(float(plan.base) + 0.6, s, 0.35): continue
			used[side] = true
			var ground := _ground(s, 0.1)
			var riser := s - 0.27
			var top := ground + 1.3
			for window: Array in column:
				var y := float(plan.base) + float(window[3]) * storey + 1.45
				if y < ground + 1.2: continue
				_put("heater", _spot(s, y, 0.0), _along, Vector3.UP, _out, PALE * _rng.randf_range(0.82, 1.02), PLASTIC, _rng.randf_range(0.15, 0.7))
				_bar("block", s - 0.09, y - 0.49, 0.055, 0.36, 0.022, 0.022, IVORY, PLASTIC)
				_tally("heaters")
				top = maxf(top, y - 0.48)
			_pipe(_spot(riser, ground, 0.055), _spot(riser, top, 0.055), 0.036, IVORY, PLASTIC)
			for m: int in clampi(column.size(), 1, 3):
				_bar("block", riser + 0.02 + float(m) * 0.34, ground + 0.62, 0.11, 0.25, 0.30, 0.17, Color(0.46, 0.46, 0.43), PLASTIC)
				_bar("block", riser + 0.02 + float(m) * 0.34, ground + 0.66, 0.20, 0.12, 0.07, 0.012, Color(0.05, 0.055, 0.06), DARK_GLASS)
				_tally("gas_meters")
			_bar("block", riser + 0.30, ground + 0.84, 0.055, 0.70, 0.030, 0.030, IVORY, PLASTIC)
			break
	# The electricity comes in at the side near the street: a conduit down to a meter each.
	for side: int in [posmod(int(plan.front) + 1, 4), posmod(int(plan.front) + 3, 4)]:
		if side == int(plan.terrace) or side == int(plan.corridor): continue
		_face_wall(plan.sides[side])
		var to_front := signf((plan.sides[int(plan.front)].out as Vector3).dot(_along))
		var s := to_front * (float(plan.sides[side].wide) * 0.5 - 0.80)
		var ground := _ground(s, 0.1)
		var meters := clampi(int(plan.floors), 1, 4)
		var clear := not _crowded(ground + 1.0, s, 0.35) and not _crowded(ground + 1.0, s, 0.9)
		for window: Array in plan.windows:
			if int(window[2]) != side or int(window[3]) > 1: continue
			if absf(float(window[4]) - s) < float(Facades.UNITS[str(window[0])].w) * 0.5 + 0.16 * float(meters): clear = false
		if not clear: continue
		for m: int in meters:
			_put("meter", _spot(s + (float(m) - float(meters - 1) * 0.5) * 0.27, ground + 1.72, 0.0), _along, Vector3.UP, _out, Color.WHITE, PLASTIC, _rng.randf_range(0.1, 0.6))
		_tally("meters", meters)
		var high := minf(float(plan.top) - 0.5, ground + 5.4)
		_bar("block", s, ground + 1.40, 0.03, 0.27 * float(meters), 0.05, 0.05, IVORY, PLASTIC)
		_bar("block", s, ground + 2.02, 0.03, 0.27 * float(meters), 0.05, 0.05, IVORY, PLASTIC)
		_pipe(_spot(s, ground + 2.0, 0.045), _spot(s, high, 0.045), 0.048, IVORY, PLASTIC)
		_pipe(_spot(s, high, 0.045), _spot(s, high + 0.06, 0.20), 0.050, IVORY, PLASTIC)
		_bar("block", s + 0.12, high + 0.02, 0.07, 0.05, 0.10, 0.14, ZINC, STEEL)
		break
	return used


## Rain pipes from the roof edge to a gully in the ground, at the corners away from the front.
func _rain_pipes(plan: Dictionary) -> void:
	var tint: Color = [IVORY, PALE * 0.9, Color(0.16, 0.12, 0.10), GREY][_rng.randi() % 4]
	for side: int in [posmod(int(plan.front) + 1, 4), posmod(int(plan.front) + 3, 4)]:
		_face_wall(plan.sides[side])
		var to_front := signf((plan.sides[int(plan.front)].out as Vector3).dot(_along))
		for end: float in [-1.0, 1.0]:
			if end > 0.0 and _rng.randf() < 0.45: continue
			var s := end * to_front * (float(plan.sides[side].wide) * 0.5 - 0.17)
			if not (plan.stair as Dictionary).is_empty() and int(plan.stair.side) == side and absf(s - float(plan.stair.at)) < Facades.STAIR.x * 0.5 + 0.15: continue
			if side == int(plan.terrace) or side == int(plan.corridor): continue
			var ground := _ground(s, 0.08)
			if _crowded(ground + 0.6, s, 0.16) or _crowded(ground + 0.6, s, 0.5): continue
			var top: float = float(plan.top) + 0.02
			_pipe(_spot(s, top - 0.30, 0.085), _spot(s, ground, 0.085), 0.092, tint, PLASTIC)
			_bar("block", s, top - 0.18, 0.10, 0.25, 0.26, 0.19, tint, PLASTIC)
			var y := ground + 1.1
			while y < top - 0.8:
				_bar("block", s, y, 0.07, 0.15, 0.028, 0.14, tint * 0.85, PLASTIC)
				y += 1.8
			_bar("block", s, ground + 0.015, 0.14, 0.30, 0.05, 0.30, GREY, STONE)
			_tally("rain_pipes")


## A low house's rain: a gutter along each eave and a pipe down from one end of it.
func _gutters(plan: Dictionary) -> void:
	var half: Vector2 = plan.half
	var ridge_x := half.x >= half.y
	var deep := minf(half.x, half.y)
	var fall := float(plan.rise) / deep
	var tint: Color = [Color(0.10, 0.08, 0.07), GREY, IVORY][_rng.randi() % 3]
	for side: int in ([0, 2] if ridge_x else [1, 3]):
		_face_wall(plan.sides[side])
		var y := float(plan.top) - fall * 0.45 - 0.01
		var long: float = plan.sides[side].wide
		_bar("block", 0.0, y, 0.52, long + 0.66, 0.085, 0.11, tint, PLASTIC)
		var s := (long * 0.5 - 0.12) * (1.0 if side < 2 else -1.0)
		var ground := _ground(s, 0.08)
		if _crowded(ground + 0.6, s, 0.16): continue
		_pipe(_spot(s, y - 0.03, 0.50), _spot(s, y - 0.34, 0.07), 0.060, tint, PLASTIC)
		_pipe(_spot(s, y - 0.32, 0.07), _spot(s, ground, 0.07), 0.060, tint, PLASTIC)
		_tally("rain_pipes")


## Over the street door: a canopy on two ties with a lamp under it, the step, the bell, and at a
## block of flats the letter boxes.
func _street_door(plan: Dictionary) -> void:
	for window: Array in plan.windows:
		if str(window[0]) != "door": continue
		_face_wall(plan.sides[int(window[2])])
		var s: float = window[4]
		var y: float = (window[1] as Vector3).y
		var paint: Color = [Color(0.10, 0.10, 0.105), Color(0.30, 0.30, 0.29), Color(0.085, 0.065, 0.055)][_rng.randi() % 3]
		var deep := _rng.randf_range(0.75, 1.0)
		if not _in_wires(2.3, deep, y) and int(plan.corridor) != int(window[2]):
			_bar("slab", s, y + 2.36, deep * 0.5, 2.25, 0.085, deep, paint, PAINT)
			_bar("slab", s, y + 2.35, deep - 0.01, 2.29, 0.13, 0.03, paint * 0.8, PAINT)
			_bar("block", s, y + 2.305, deep * 0.45, 0.34, 0.035, 0.14, Color(0.80, 0.80, 0.76), PLASTIC, 0.0, 1.0 if _round2 else 0.0)
			if _round2: _spill(s, y + 2.28, deep * 0.45, 1.1, 0.7, LAMP)
			for x: float in [-0.98, 0.98]: _pipe(_spot(s + x, y + 2.40, deep - 0.14), _spot(s + x, y + 2.40 + deep * 0.42, 0.01), 0.026, paint, STEEL)
			_solid_bar(s, y + 2.36, deep * 0.5, Vector3(2.25, 0.10, deep))
			_tally("canopies")
		elif _round2 and int(plan.corridor) == int(window[2]):
			# (Under an open corridor the slab over it is the canopy: a lamp on the wall instead.)
			_wall_lamp(s + 1.06, y + 2.25, 1.0, y, 1.1)
		var ground := _ground(s, 0.35, true)
		if y - ground > 0.03: _bar("slab", s, (y + ground) * 0.5 - 0.03, 0.32, 2.1, y - ground + 0.05, 0.64, Color(0.30, 0.30, 0.29), float(Facades.CONCRETE))
		_bar("block", s + 1.06, y + 1.34, 0.02, 0.13, 0.26, 0.035, ZINC, STEEL)
		_bar("block", s + 1.06, y + 1.385, 0.0385, 0.075, 0.06, 0.004, Color(0.02, 0.022, 0.025), DARK_GLASS)
		if str(plan.what) in ["apartment", "luxury"] and float(plan.bay) > 2.85:
			for i: int in 2:
				for j: int in 4: _bar("block", s - 1.20 - float(i) * 0.275, y + 0.95 + float(j) * 0.145, 0.075, 0.268, 0.138, 0.15, ZINC * 0.9, STEEL)


# ---- the stair up the back ----------------------------------------------------------------

func _stair(plan: Dictionary) -> void:
	var side: Dictionary = plan.sides[int(plan.stair.side)]
	_face_wall(side)
	var middle: float = plan.stair.at
	var size := Facades.STAIR
	var paint: Color = [Color(0.20, 0.215, 0.215), Color(0.36, 0.34, 0.29), Color(0.42, 0.43, 0.42), Color(0.15, 0.11, 0.09)][_rng.randi() % 4]
	var storey: float = plan.storey
	var run := size.x - size.z * 2.0
	var ground := _ground(middle, size.y * 0.5)
	var last := int(plan.floors) - 1
	_tally("stairs")
	(_map.taken as Array).append([_spot(middle, ground, size.y * 0.5), size.x * 0.5 + 0.3])
	for level: int in last:
		var dir := 1.0 if level % 2 == 0 else -1.0        # (it starts from the end its landing is at)
		var y0 := ground if level == 0 else float(plan.base) + float(level) * storey
		var y1 := float(plan.base) + float(level + 1) * storey
		var rise := y1 - y0
		var steps := maxi(8, roundi(rise / 0.195))
		var lane := 0.49 if level % 2 == 0 else 1.36
		var start := middle - dir * run * 0.5
		for i: int in steps - 1:
			_bar("block", start + dir * (float(i) + 0.5) * run / float(steps - 1), y0 + float(i + 1) * rise / float(steps), lane, run / float(steps - 1) + 0.035, 0.035, 0.78, paint * 1.15, PLASTIC, 0.6)
		# The flight's strings and hand rail slope with it.
		var slope := (_along * dir * run + Vector3(0, rise, 0))
		var square := slope.cross(_out).normalized()
		if square.y < 0.0: square = -square
		for d: float in [lane - 0.405, lane + 0.405]:
			_put("slab", _spot(middle, (y0 + y1) * 0.5 - 0.01, d), slope * 1.03, square * 0.21, _out * 0.022, paint, PAINT)
			_put("slab", _spot(middle, (y0 + y1) * 0.5 + 1.02, d), slope, square * 0.042, _out * 0.042, paint, PAINT)
			for t: float in [0.06, 0.36, 0.66, 0.94]: _bar("block", middle + dir * run * (t - 0.5), lerpf(y0, y1, t) + 0.52, d, 0.032, 1.0, 0.032, paint, PLASTIC)
			_put("block", _spot(middle, (y0 + y1) * 0.5 + 0.56, d), slope, square * 0.026, _out * 0.026, paint, PLASTIC, 0.4)
		var length := slope.length()
		_solid(_spot(middle, (y0 + y1) * 0.5, lane) - square * 0.05, Basis(slope / length, square, (slope / length).cross(square)), Vector3(length, 0.10, 0.80))
		# The landing it comes up to, at the door of the next floor.
		var at := middle + dir * (run * 0.5 + size.z * 0.5)
		_bar("slab", at, y1 - 0.06, size.y * 0.5 + 0.02, size.z, 0.10, size.y - 0.02, paint, PAINT)
		_solid_bar(at, y1 - 0.06, size.y * 0.5 + 0.02, Vector3(size.z, 0.10, size.y))
		# (Round 2.) A lamp by the steel door, lit at dusk.
		if _round2: _wall_lamp(at - dir * 0.66, y1 + 2.18, 1.0 if level % 3 != 1 else 2.0, y1, 1.2)
		var edge := at + dir * (size.z * 0.5 - 0.025)
		for y: float in [0.55, 1.08]:
			_bar("slab", edge, y1 + y, size.y * 0.5, 0.042, 0.042, size.y, paint, PAINT)
			_bar("slab", at, y1 + y, size.y - 0.02, size.z, 0.042, 0.042, paint, PAINT)
		for d: float in [size.y * 0.5]: _bar("block", edge, y1 + 0.55, d, 0.034, 1.06, 0.034, paint, PLASTIC)
		_solid_bar(edge, y1 + 0.55, size.y * 0.5, Vector3(0.05, 1.10, size.y))
		_solid_bar(at, y1 + 0.55, size.y - 0.02, Vector3(size.z, 1.10, 0.04))
	# The posts it all hangs from, each on a concrete pad.
	for end: float in [-1.0, 1.0]:
		var highest := last if (last % 2 == 1) == (end > 0.0) else last - 1
		if highest < 1: continue
		var top := float(plan.base) + float(highest) * storey + 1.10
		for x: float in [size.x * 0.5 - 0.06, run * 0.5 + 0.04]:
			_bar("slab", middle + end * x, (top + ground) * 0.5, size.y - 0.02, 0.075, top - ground, 0.075, paint, PAINT)
			_bar("block", middle + end * x, ground + 0.03, size.y - 0.02, 0.30, 0.10, 0.30, GREY, STONE)


# ---- the roof -----------------------------------------------------------------------------

## Where something `size` (half its width and depth) can stand on the roof, clear of the edge, of
## what is there already and of any roof box the map put there: Vector2, or INF.
func _roof_place(plan: Dictionary, held: Array, size: Vector2, corner := false) -> Vector2:
	var free: Vector2 = (plan.half as Vector2) - size - Vector2(0.55, 0.55)
	if free.x < 0.0 or free.y < 0.0: return Vector2.INF
	for n: int in 14:
		var at := Vector2(_rng.randf_range(-free.x, free.x), _rng.randf_range(-free.y, free.y))
		if corner and n < 8: at = Vector2(free.x * (1.0 if n % 2 == 0 else -1.0), free.y * (1.0 if n % 4 < 2 else -1.0))
		var clear := true
		for other: Rect2 in held:
			if Rect2(at - size, size * 2.0).grow(0.45).intersects(other): clear = false
		for c: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			if not clear: break
			if _crowded(float(plan.top) + 0.15, at.x + size.x * c.x, at.y + size.y * c.y): clear = false
		if not clear: continue
		held.append(Rect2(at - size, size * 2.0))
		return at
	return Vector2.INF


func _roof(_index: int, plan: Dictionary) -> void:
	# (On the roof "along" is the box's own x, "out" its own z, and the wall point its middle.)
	var turn: Basis = plan.turn
	_wall = plan.centre
	_along = turn.x
	_out = turn.z
	var top: float = plan.top
	var half: Vector2 = plan.half
	var what := str(plan.what)
	var floors := int(plan.floors)
	var held: Array = []
	var head := Vector2.INF
	var colour: Color = plan.colour
	if floors >= 3 and _rng.randf() < (0.80 if (plan.stair as Dictionary).is_empty() else 0.25):
		var size := Vector2(1.15, 1.45)
		head = _roof_place(plan, held, size, true)
		if head != Vector2.INF:
			_tally("stair_heads")
			_bar("slab", head.x, top + 1.22, head.y, size.x * 2.0, 2.45, size.y * 2.0, colour, float(plan.finish))
			_bar("slab", head.x, top + 2.50, head.y, size.x * 2.0 + 0.24, 0.13, size.y * 2.0 + 0.24, Color(0.29, 0.29, 0.28), float(Facades.CONCRETE))
			_solid_bar(head.x, top + 1.28, head.y, Vector3(size.x * 2.0, 2.56, size.y * 2.0))
			# Its door looks across the roof.
			var way := -1.0 if head.y > 0.0 else 1.0
			var face := head.y + way * size.y
			var leaf: Color = [Color(0.36, 0.37, 0.35), Color(0.17, 0.21, 0.22), Color(0.42, 0.38, 0.30)][_rng.randi() % 3]
			_bar("roof_block", head.x - 0.35, top + 1.06, face + way * 0.015, 0.92, 2.02, 0.05, leaf * 0.6, PLASTIC)
			_bar("roof_block", head.x - 0.35, top + 1.05, face + way * 0.036, 0.80, 1.94, 0.03, leaf, PLASTIC)
			_bar("roof_block", head.x - 0.05, top + 1.02, face + way * 0.075, 0.13, 0.022, 0.05, ZINC, STEEL)
			_bar("roof_block", head.x - 0.35, top + 0.05, face + way * 0.30, 1.0, 0.10, 0.55, GREY, STONE)
			_bar("roof_block", head.x + 0.36, top + 1.95, face + way * 0.05, 0.11, 0.16, 0.09, PALE, PLASTIC)
			if _round2: _stair_head(plan, head, size, way, face, colour)
	if floors >= 3 and minf(half.x, half.y) > 2.0 and _rng.randf() < float({"apartment": 0.60, "luxury": 0.4, "office": 0.5, "building": 0.42}.get(what, 0.15)): _tank(plan, held, head)
	var plant := 0
	if what == "office": plant = _rng.randi_range(2, 6)
	elif what == "building" or what == "shop": plant = _rng.randi_range(0, 3)
	elif what == "luxury": plant = _rng.randi_range(0, 2)
	while plant > 0 and 0.53 * float(plant) > half.x - 0.7: plant -= 1
	if plant > 0:
		var at := _roof_place(plan, held, Vector2(0.53 * float(plant), 0.45))
		if at != Vector2.INF:
			_bar("roof_block", at.x, top + 0.06, at.y - 0.28, 1.06 * float(plant) + 0.1, 0.12, 0.14, GREY, STONE)
			_bar("roof_block", at.x, top + 0.06, at.y + 0.28, 1.06 * float(plant) + 0.1, 0.12, 0.14, GREY, STONE)
			var worn := _rng.randf_range(0.1, 0.6)
			for n: int in plant:
				var s := at.x + (float(n) - float(plant - 1) * 0.5) * 1.06
				_put("roof_unit", _spot(s, top + 0.12, at.y), _along, Vector3.UP, _out, IVORY.lerp(PALE, 0.5), PLASTIC, worn)
				_solid_bar(s, top + 0.12 + 0.86, at.y, Vector3(0.95, 1.72, 0.78))
				_tally("roof_units")
			# Their pipes share one covered run to the stair head, or over the edge and down.
			var end := head.y if head != Vector2.INF else (half.y - 0.16) * (1.0 if at.y > 0.0 else -1.0)
			_bar("roof_block", at.x, top + 0.17, (at.y + end) * 0.5, 0.26, 0.13, absf(end - at.y), ZINC * 0.9, STEEL)
			if head != Vector2.INF and absf(head.x - at.x) > 1.15: _bar("roof_block", (at.x + head.x) * 0.5, top + 0.17, end, absf(head.x - at.x), 0.13, 0.26, ZINC * 0.9, STEEL)
	if what in ["luxury", "office", "apartment"] and _rng.randf() < 0.22: _panels(plan, held)
	# Soil pipes and a fan or two come up through the roof where the bathrooms are below.
	for n: int in _rng.randi_range(1, 3):
		var at := _roof_place(plan, held, Vector2(0.15, 0.15))
		if at == Vector2.INF: break
		var high := _rng.randf_range(0.45, 0.8)
		_pipe(_spot(at.x, top, at.y), _spot(at.x, top + high, at.y), 0.11, PALE, PLASTIC, "roof_pipe")
		_pipe(_spot(at.x, top + high - 0.02, at.y), _spot(at.x, top + high + 0.09, at.y), 0.21, ZINC, STEEL, "roof_pipe")
		_bar("roof_block", at.x, top + high + 0.09, at.y, 0.20, 0.02, 0.20, ZINC, STEEL)
	if what != "office" and _rng.randf() < 0.62:
		# The aerial's mast is strapped to the stair head, or to the upstand at a corner.
		var s := (half.x - 0.22) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var d := (half.y - 0.22) * (1.0 if _rng.randf() < 0.5 else -1.0)
		if head != Vector2.INF:
			s = head.x + 1.19
			d = head.y + _rng.randf_range(-1.0, 1.0)
		var high := (2.6 if head != Vector2.INF else 0.0) + _rng.randf_range(1.5, 2.3)
		_pipe(_spot(s, top + (1.5 if head != Vector2.INF else 0.0), d), _spot(s, top + high, d), 0.038, ZINC, STEEL, "roof_pipe")
		_put("aerial", _spot(s, top + high - 0.12, d), Vector3.UP.cross(TRANSMITTER), Vector3.UP, TRANSMITTER, ZINC, STEEL, 0.3)
		if _rng.randf() < 0.4: _put("aerial", _spot(s, top + high - 0.75, d), Vector3.UP.cross(TRANSMITTER) * 1.4, Vector3.UP, TRANSMITTER * 0.8, ZINC, STEEL, 0.5)
		_tally("aerials")
	if floors <= 6 and _rng.randf() < 0.34:
		# Where people do come up here, a rail on the upstand.
		var rail: Color = [ZINC, Color(0.30, 0.29, 0.26), Color(0.48, 0.49, 0.47)][_rng.randi() % 3]
		_tally("roof_rails")
		for side: Dictionary in plan.sides:
			_face_wall(side)
			var long: float = float(side.wide) - 0.14
			for y: float in [0.72, 1.12]: _pipe(_spot(-long * 0.5, top + y, -0.07), _spot(long * 0.5, top + y, -0.07), 0.045, rail, STEEL, "roof_pipe")
			var posts := maxi(1, roundi(long / 1.9))
			for n: int in posts: _bar("roof_block", lerpf(-long * 0.5, long * 0.5, float(n) / float(posts)), top + 0.72, -0.07, 0.04, 0.82, 0.04, rail, STEEL)


## The water tank on its steel stand, with a ladder up to it, its feed and its way down.
func _tank(plan: Dictionary, held: Array, head: Vector2) -> void:
	var top: float = plan.top
	var size := _rng.randf_range(0.62, 1.05) if float(plan.floors) < 5.5 else _rng.randf_range(0.9, 1.3)
	size = minf(size, minf((plan.half as Vector2).x, (plan.half as Vector2).y) * 0.42)
	var tall := size * _rng.randf_range(0.72, 0.95)
	var at := _roof_place(plan, held, Vector2(size + 0.15, size + 0.15))
	if at == Vector2.INF: return
	var stand := _rng.randf_range(0.45, 1.5)
	var steel: Color = [Color(0.34, 0.35, 0.35), Color(0.20, 0.24, 0.25), Color(0.40, 0.36, 0.29)][_rng.randi() % 3]
	_tally("tanks")
	_put("tank", _spot(at.x, top + stand, at.y), _along * size, Vector3(0, tall, 0), _out * size, [Color(0.66, 0.64, 0.56), Color(0.62, 0.64, 0.63), Color(0.50, 0.57, 0.58)][_rng.randi() % 3], PLASTIC, _rng.randf_range(0.2, 0.7))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_bar("slab", at.x + x * (size - 0.06), top + stand * 0.5 - 0.06, at.y + z * (size - 0.06), 0.09, stand - 0.1, 0.09, steel, PAINT)
			_bar("roof_block", at.x + x * (size - 0.06), top + 0.05, at.y + z * (size - 0.06), 0.28, 0.10, 0.28, GREY, STONE)
		_bar("slab", at.x + x * (size - 0.06), top + stand - 0.07, at.y, 0.08, 0.14, size * 2.0 + 0.06, steel, PAINT)
		_bar("slab", at.x, top + stand - 0.07, at.y + x * (size - 0.06), size * 2.0 + 0.06, 0.14, 0.08, steel, PAINT)
	_solid_bar(at.x, top + (stand + tall * 2.0) * 0.5, at.y, Vector3(size * 2.0, stand + tall * 2.0, size * 2.0))
	var up := stand + tall * 2.0
	var rung := top + 0.3
	for x: float in [-0.19, 0.19]: _bar("roof_block", at.x - size * 0.45 + x, top + up * 0.5 + 0.1, at.y + size + 0.14, 0.03, up + 0.2, 0.03, ZINC, STEEL)
	while rung < top + up:
		_bar("roof_block", at.x - size * 0.45, rung, at.y + size + 0.14, 0.36, 0.022, 0.022, ZINC, STEEL)
		rung += 0.30
	# Down from its side, along the roof, and into the stair head where there is one.
	var s := at.x + size + 0.12
	var d := at.y - size * 0.4
	_pipe(_spot(s - 0.10, top + stand + 0.22, d), _spot(s, top + stand + 0.22, d), 0.07, PALE, PLASTIC, "roof_pipe")
	_pipe(_spot(s, top + stand + 0.25, d), _spot(s, top + 0.12, d), 0.07, PALE, PLASTIC, "roof_pipe")
	if head != Vector2.INF:
		_pipe(_spot(s, top + 0.12, d), _spot(s, top + 0.12, head.y), 0.07, PALE, PLASTIC, "roof_pipe")
		_pipe(_spot(s, top + 0.12, head.y), _spot(head.x, top + 0.12, head.y), 0.07, PALE, PLASTIC, "roof_pipe")
	else: _bar("roof_block", s, top + 0.05, d, 0.28, 0.14, 0.28, GREY, STONE)


## A few panels on low frames, all facing south whatever way the building stands.
func _panels(plan: Dictionary, held: Array) -> void:
	var half: Vector2 = plan.half
	var count := clampi(floori((half.x * 2.0 - 1.8) / 1.12), 0, 6)
	if count < 2 or half.y < 2.2: return
	var top: float = plan.top
	for row: int in 3:
		var at := _roof_place(plan, held, Vector2(0.56 * float(count), 0.95))
		if at == Vector2.INF: return
		var face := 1.0 if _out.z >= 0.0 else -1.0
		var tilt := deg_to_rad(12.0)
		var up := (Vector3.UP * cos(tilt) + _out * face * sin(tilt)).normalized()
		var down := _along.cross(up).normalized()
		for n: int in count:
			var s := at.x + (float(n) - float(count - 1) * 0.5) * 1.12
			_put("roof_block", _spot(s, top + 0.48, at.y), _along * 1.10, up * 0.035, down * 1.72, Color(0.42, 0.43, 0.44), STEEL, 0.1)
			_put("roof_block", _spot(s, top + 0.48, at.y) + up * 0.016, _along * 1.06, up * 0.008, down * 1.68, Color(0.010, 0.014, 0.026), DARK_GLASS, 0.1)
		for s: float in [-0.5, 0.5]:
			for d: float in [-0.7, 0.7]: _bar("roof_block", at.x + s * 1.12 * float(count - 1), top + 0.24 - d * face * 0.10, at.y + d, 0.05, 0.48 - d * face * 0.20, 0.05, ZINC, STEEL)
		_tally("panels", count)


# ---- round 2: lamps -----------------------------------------------------------------------

## The few of each new thing nearest the homes street, for a camera to be aimed at: where the
## wall is and the way out of it. (In the report as `near`.)
var _examples: Dictionary = {}

func _example(what: String, at: Vector3) -> void:
	if not _examples.has(what): _examples[what] = []
	(_examples[what] as Array).append([Vector2(at.x - 110.0, at.z - 430.0).length(), snappedf(at.x, 0.1), snappedf(at.z, 0.1), snappedf(_out.x, 0.01), snappedf(_out.z, 0.01)])


## The light a lamp at `at` throws, at dusk only: a pool down the wall behind it (`out` is the
## wall's way out) and, where `floor_y` is given, one on the floor in front. Nothing by day.
func _glow_at(at: Vector3, along: Vector3, out: Vector3, reach: float, strength: float, colour: Color, floor_y := -INF) -> void:
	if _dark <= 0.0: return
	_put("glow", at + out * 0.016 - Vector3.UP * reach * 0.3, along * reach * 2.0, Vector3.UP * reach * 2.0, out, colour, 0.0, strength)
	if floor_y > -INF:
		_put("glow", Vector3(at.x, floor_y + 0.018, at.z) + out * reach * 0.55, along * reach * 2.0, out * reach * 1.1, Vector3.UP, colour, 1.0, strength * 0.8)
	_tally("light_pools")


func _spill(s: float, y: float, _d: float, reach: float, strength: float, colour: Color, floor_y := -INF) -> void:
	_glow_at(_spot(s, y, 0.0), _along, _out, reach, strength, colour, floor_y)


## A bulkhead lamp on the wall being worked on: `hue` 1 a warm lamp, 2 a cool one.
func _wall_lamp(s: float, y: float, hue: float, floor_y := -INF, reach := 1.1) -> void:
	_bar("block", s, y, 0.02, 0.12, 0.19, 0.04, Color(0.20, 0.20, 0.20), PLASTIC, 0.3)
	_bar("block", s, y - 0.01, 0.055, 0.09, 0.13, 0.035, Color(0.93, 0.91, 0.85), PLASTIC, 0.1, hue)
	_glow_at(_spot(s, y, 0.0), _along, _out, reach, 0.75, COOL_LAMP if hue > 1.5 else LAMP, floor_y)
	_tally("lamps")


## A round lamp in the ceiling of a corridor, `d` out from the wall, and its light on the floor
## (as wide as the corridor, no wider) and on the wall by the door.
func _ceiling_lamp(s: float, y: float, d: float, deep: float, floor_y: float, hue: float) -> void:
	_bar("block", s, y - 0.028, d, 0.24, 0.056, 0.24, Color(0.92, 0.91, 0.88), PLASTIC, 0.1, hue)
	_tally("lamps")
	if _dark <= 0.0: return
	var colour := COOL_LAMP if hue > 1.5 else LAMP
	_put("glow", _spot(s, floor_y + 0.018, (deep - 0.12) * 0.5), _along * 2.4, _out * (deep - 0.12), Vector3.UP, colour, 2.0, 0.6)
	_put("glow", _spot(s, (y + floor_y) * 0.5 + 0.2, 0.016), _along * 2.2, Vector3(0, y - floor_y + 0.3, 0), _out, colour, 3.0, 0.5)
	_tally("light_pools")


# ---- round 2: open corridors --------------------------------------------------------------

## Whether this side has a window at this floor in the column at `offset`.
func _has_window(plan: Dictionary, side: int, level: int, offset: float) -> bool:
	for window: Array in plan.windows:
		if int(window[2]) == side and int(window[3]) == level and absf(float(window[4]) - offset) < 0.05: return true
	return false


## Whether nothing that was put in a wall (a window, a door) comes into this patch of it.
func _clear_of_windows(plan: Dictionary, side: int, s0: float, s1: float, y0: float, y1: float) -> bool:
	for window: Array in plan.windows:
		if int(window[2]) != side: continue
		var unit: Dictionary = Facades.UNITS[str(window[0])]
		var o: float = window[4]
		var y: float = (window[1] as Vector3).y
		if s1 > o - float(unit.w) * 0.5 - 0.08 and s0 < o + float(unit.w) * 0.5 + 0.08 and y1 > y - 0.12 and y0 < y + float(unit.h) + 0.15: return false
	return true


## The open corridor a block of flats so often has along the face away from its balconies: a slab
## at each floor with a solid or railed front, closed at one end by the wall of the stair and lift
## core, a steel door to each flat beside its kitchen window, the bell and name plate between, the
## meter cupboard on the other side, and a round lamp in the ceiling over each door. Only where the
## whole face has clear air at every floor and the first is high over the ground.
func _corridor(plan: Dictionary) -> void:
	# (map1_facades.gd chose the face, and gave it the small kitchen windows a corridor face has.)
	var floors := int(plan.floors)
	var side := int(plan.get("corridor_side", -1))
	if side < 0: return
	var wall: Dictionary = plan.sides[side]
	var wide: float = wall.wide
	if wide < 7.5: return
	_face_wall(wall)
	var base: float = plan.base
	var storey: float = plan.storey
	var top: float = plan.top
	var deep := _dice.randf_range(1.15, 1.35)
	# Each flat on this face has its kitchen window here, in the same column at every floor.
	var columns: Dictionary = {}
	for window: Array in plan.windows:
		if int(window[2]) != side or str(window[0]) == "door": continue
		columns[roundi(float(window[4]) * 10.0)] = [float(window[4]), float(Facades.UNITS[str(window[0])].w) * 0.5]
	if columns.size() < 2: return
	for level: int in range(1, floors):
		var floor_at := base + float(level) * storey
		if _in_wires(wide, deep, floor_at): return
		for s: float in [-wide * 0.42, -wide * 0.15, wide * 0.15, wide * 0.42]:
			for d: float in [0.3, 0.9, deep + 0.3]:
				if _crowded(floor_at - 0.4, s, d): return
				if level == 1 and floor_at - 0.25 < _ground(s, d) + 2.55: return
	plan.corridor = side
	_tally("corridors")
	_example("corridor", _spot(0.0, 0.0, 0.0))
	var colour: Color = plan.colour
	var style: int = [0, 0, 0, 1, 2][_dice.randi() % 5]
	var front_colour := colour
	var front_made := float(plan.finish)
	if _dice.randf() < 0.4:
		front_colour = Color(0.58, 0.57, 0.53) if colour.get_luminance() < 0.22 else colour * 0.8
		front_made = float(Facades.RENDER)
	var slab := colour.lerp(Color(0.5, 0.5, 0.48), 0.45)
	var rail: Color = [Color(0.36, 0.37, 0.38), Color(0.055, 0.045, 0.038), Color(0.60, 0.60, 0.58), Color(0.03, 0.03, 0.033)][int(plan.sash)]
	var leaf: Color = [Color(0.42, 0.42, 0.40), Color(0.25, 0.20, 0.16), Color(0.60, 0.59, 0.55), Color(0.19, 0.24, 0.24), Color(0.31, 0.23, 0.18)][_dice.randi() % 5]
	# (The meter cupboard's door is pressed steel painted like the flat's door, a shade lighter.)
	var cupboard := leaf.lerp(Color(0.62, 0.62, 0.60), 0.3)
	var core := 1.0 if _dice.randf() < 0.5 else -1.0
	var hue := 2.0 if _dice.randf() < 0.6 else 1.0
	for level: int in range(1, floors):
		_balcony(-wide * 0.5 + 0.02, wide * 0.5 - 0.02, base + float(level) * storey, deep, style, slab, front_colour, front_made, rail)
		_tally("balconies", -1)
		_tally("corridor_floors")
	_bar("slab", 0.0, top - 0.10, deep * 0.5, wide - 0.04, 0.16, deep, slab, float(Facades.CONCRETE))
	_solid_bar(0.0, top - 0.10, deep * 0.5, Vector3(wide - 0.04, 0.16, deep))
	# The core's wall closes one end, from the first corridor to the roof.
	var fin := core * (wide * 0.5 - 0.09)
	var fin_foot := base + storey - 0.19
	_bar("slab", fin, (fin_foot + top) * 0.5, deep * 0.5 + 0.01, 0.18, top - fin_foot, deep + 0.02, colour, float(plan.finish))
	_solid_bar(fin, (fin_foot + top) * 0.5, deep * 0.5, Vector3(0.18, top - fin_foot, deep))
	# Where each door goes: beside its window on the side with room, the same at every floor.
	var doors: Array = []
	# (The building's own glazed street door may be on this face too: the flats' doors keep off it.)
	var entrances: Array[float] = []
	for window: Array in plan.windows:
		if int(window[2]) == side and str(window[0]) == "door": entrances.append(float(window[4]))
	for key: int in columns:
		var offset: float = columns[key][0]
		var half: float = columns[key][1]
		var first := 1.0 if _dice.randf() < 0.5 else -1.0
		for way: float in [first, -first]:
			var s := offset + way * (half + 0.60)
			if absf(s) + 0.55 > wide * 0.5 - 0.25: continue
			var free := true
			for other: int in columns:
				if other != key and absf(s - float(columns[other][0])) < float(columns[other][1]) + 0.52: free = false
			for taken: Array in doors:
				if absf(s - float(taken[0])) < 1.1: free = false
			for entrance: float in entrances:
				if absf(s - entrance) < 1.45: free = false
			if not free: continue
			var cupboard_at := s + way * 0.78
			var room := absf(cupboard_at) + 0.3 < wide * 0.5 - 0.25
			for other: int in columns:
				if other != key and absf(cupboard_at - float(columns[other][0])) < float(columns[other][1]) + 0.32: room = false
			for taken: Array in doors:
				if absf(cupboard_at - float(taken[0])) < 0.75: room = false
			for entrance: float in entrances:
				if absf(cupboard_at - entrance) < 1.15: room = false
			doors.append([s, way, room, offset, half])
			break
	var ground := _ground(0.0, 0.6)
	for level: int in floors:
		if level == 0 and absf(ground - base) > 0.35: continue
		var floor_at := base + float(level) * storey
		var y0 := floor_at if level > 0 else maxf(base, ground) + 0.01
		var ceiling := (top - 0.18) if level == floors - 1 else floor_at + storey - 0.185
		for door: Array in doors:
			var s: float = door[0]
			var way: float = door[1]
			var offset: float = door[3]
			var half: float = door[4]
			if not _has_window(plan, side, level, offset): continue
			_bar("block", s, y0 + 1.045, 0.018, 0.96, 2.09, 0.036, rail.lerp(ZINC, 0.4), STEEL, 0.3)
			_bar("block", s, y0 + 1.0, 0.042, 0.84, 1.99, 0.02, leaf, PLASTIC, _dice.randf_range(0.1, 0.5))
			_bar("block", s - way * 0.33, y0 + 1.0, 0.065, 0.025, 0.16, 0.035, ZINC, STEEL)
			var gap := offset + way * (half + 0.065)
			_bar("block", gap, y0 + 1.36, 0.028, 0.07, 0.11, 0.022, PALE, PLASTIC)
			if _dice.randf() < 0.8: _bar("block", gap, y0 + 1.55, 0.022, 0.11, 0.06, 0.01, Color(0.78, 0.77, 0.72), PLASTIC)
			if bool(door[2]):
				var at := s + way * 0.78
				_bar("block", at, y0 + 0.98, 0.022, 0.52, 1.86, 0.03, cupboard, PLASTIC, 0.35)
				_bar("block", at, y0 + 1.79, 0.039, 0.40, 0.09, 0.008, cupboard * 0.55, PLASTIC)
			if level > 0: _ceiling_lamp(s, ceiling, deep * 0.5, deep, y0, hue)
			else: _wall_lamp(s - way * 0.62, y0 + 2.15, hue, y0, 1.0)
			_tally("corridor_doors")


# ---- round 2: balconies that differ home by home ------------------------------------------

## What one home keeps on its balcony besides the unit and the washing, thrown home by home: the
## whole front closed in with frosted sliding panels, a sun shade hung from the slab's edge, pot
## plants inside the front, a storage box, a dish on the rail where it can see the satellite.
func _belongings(plan: Dictionary, from: float, to: float, floor_at: float, depth: float, level: int, unit_at: float) -> void:
	var storey: float = plan.storey
	var room_to := (unit_at - 0.62) if unit_at < INF else to - 0.25
	var under_slab := level < int(plan.floors) - 1
	var ceiling := floor_at + storey - 0.185
	var roll := _dice.randf()
	if under_slab and roll < 0.07 and to - from > 1.6:
		var frame: Color = [Color(0.62, 0.63, 0.63), Color(0.30, 0.27, 0.22), Color(0.12, 0.12, 0.12)][_dice.randi() % 3]
		var sheet := Color(0.50, 0.55, 0.54)
		var y0 := floor_at + 1.13
		var high := ceiling - y0
		var mid := (from + to) * 0.5
		var long := to - from - 0.1
		var leaves := maxi(2, roundi(long / _dice.randf_range(0.8, 1.05)))
		_bar("slab", mid, y0 + high * 0.5, depth - 0.06, long, high, 0.012, sheet, SHEET)
		for end: float in [from + 0.06, to - 0.06]: _bar("slab", end, y0 + high * 0.5, depth * 0.5, 0.012, high, depth - 0.14, sheet, SHEET)
		for y: float in [y0 + 0.02, ceiling - 0.02]: _bar("block", mid, y, depth - 0.06, long + 0.04, 0.04, 0.06, frame, STEEL)
		for n: int in leaves + 1:
			var s := lerpf(from + 0.05, to - 0.05, float(n) / float(leaves))
			_bar("block", s, y0 + high * 0.5, depth - 0.06 + (0.02 if n % 2 == 1 else 0.0), 0.045, high, 0.05, frame, STEEL)
		_tally("closed_balconies")
		_example("closed_balcony", _spot(mid, floor_at, 0.0))
		return
	if under_slab and roll < 0.13:
		var cloth: Color = [Color(0.55, 0.51, 0.42), Color(0.36, 0.38, 0.30), Color(0.40, 0.44, 0.47), Color(0.62, 0.60, 0.55)][_dice.randi() % 4]
		var a := from + 0.2
		var b := to - 0.2
		if b - a > 2.6:
			var wide := _dice.randf_range(1.8, 2.6)
			a = lerpf(a, b - wide, _dice.randf())
			b = a + wide
		var high := ceiling - (floor_at + 1.22)
		_bar("block", (a + b) * 0.5, floor_at + 1.22 + high * 0.5, depth + 0.03, b - a, high, 0.008, cloth, PLASTIC, 0.3)
		_tally("sun_shades")
	if _dice.randf() < 0.30:
		var s := from + _dice.randf_range(0.25, 0.5)
		var count := _dice.randi_range(1, 4)
		while count > 0 and s < room_to:
			var size := _dice.randf_range(0.7, 1.35)
			var turn := _dice.randf() * TAU
			_put("plant", _spot(s, floor_at - 0.015, depth - 0.26), _along.rotated(Vector3.UP, turn) * size, Vector3(0, size, 0), _out.rotated(Vector3.UP, turn) * size, Color.WHITE * _dice.randf_range(0.8, 1.1), PLASTIC, _dice.randf_range(0.1, 0.6))
			_tally("pot_plants")
			if level == 1: _example("plants_low", _spot(s, floor_at, 0.0))
			s += 0.30 * size + _dice.randf_range(0.12, 0.55)
			count -= 1
	if _dice.randf() < 0.16 and to - from > 2.0:
		var tint: Color = [Color(0.62, 0.60, 0.55), Color(0.35, 0.37, 0.36), Color(0.52, 0.47, 0.38)][_dice.randi() % 3]
		var s := from + 0.55 if unit_at > (from + to) * 0.5 else to - 0.55
		_bar("block", s, floor_at + 0.25, 0.30, 0.85, 0.50, 0.45, tint, PLASTIC, 0.4)
		_bar("block", s, floor_at + 0.515, 0.30, 0.88, 0.035, 0.48, tint * 0.9, PLASTIC, 0.4)
		_tally("storage_boxes")
	if _dice.randf() < 0.10:
		# Broadcast satellites hang in the south-west sky from Japan: a dish only where it can see them.
		var south_west := Vector3(-0.707, 0.0, 0.707)
		if _out.dot(south_west) > 0.4:
			var look := (south_west * cos(deg_to_rad(38.0)) + Vector3.UP * sin(deg_to_rad(38.0))).normalized()
			var x := Vector3.UP.cross(look).normalized()
			var s := lerpf(from + 0.4, to - 0.4, _dice.randf())
			_put("dish", _spot(s, floor_at + 1.14, depth - 0.05) + look * 0.22 + Vector3.UP * 0.08, x, look.cross(x), look, Color(0.92, 0.92, 0.90) * _dice.randf_range(0.85, 1.0), PLASTIC, _dice.randf_range(0.2, 0.7))
			_tally("dishes")


# ---- round 2: blank walls, stair heads, shut houses ----------------------------------------

## What a wall with no windows on most floors carries, where it can be seen: a column of air-con
## units on brackets for the flats behind it, a soil stack up to a vent over the roof, a cat ladder
## to the roof, a shop's kitchen extract duct, another rain pipe, and the flats' own extract hoods
## and small frosted windows. Each in a lane of its own, so nothing crosses anything.
func _blank_walls(plan: Dictionary) -> void:
	var storey: float = plan.storey
	var base: float = plan.base
	var top: float = plan.top
	var floors := int(plan.floors)
	for side: int in 4:
		if side == int(plan.terrace) or side == int(plan.corridor): continue
		if not (plan.stair as Dictionary).is_empty() and int(plan.stair.side) == side: continue
		var wall: Dictionary = plan.sides[side]
		var wide: float = wall.wide
		if wide < 3.4: continue
		var lit: Array[bool] = []
		lit.resize(floors)
		lit.fill(false)
		for window: Array in plan.windows:
			if int(window[2]) == side: lit[int(window[3])] = true
		_face_wall(wall)
		# The floors of this wall with no window that can still be seen from somewhere: open ground
		# in front of them, out to a stride and out to a lane's width.
		var blank: Array[int] = []
		for level: int in floors:
			if lit[level]: continue
			var seen := 0
			for s: float in [-wide * 0.3, 0.0, wide * 0.3]:
				var y := base + float(level) * storey + 1.2
				if not _crowded(y, s, 0.5) and not _crowded(y, s, 2.5): seen += 1
			if seen >= 2: blank.append(level)
		if blank.is_empty() or float(blank.size()) * storey < 2.8: continue
		_tally("blank_walls")
		_example("blank_wall", _spot(0.0, 0.0, 0.0))
		var usable := wide * 0.5 - 1.35
		var lanes: Array[float] = []
		var count := clampi(int(usable * 2.0 / 1.25) + 1, 1, 5) if usable > 0.3 else 1
		for n: int in count: lanes.append((lerpf(-usable, usable, (float(n) + 0.5) / float(count)) if count > 1 else 0.0) + _dice.randf_range(-0.12, 0.12))
		lanes.shuffle()
		var is_front := side == int(plan.front)
		var trade := str(plan.trade) != "" or str(plan.what) == "shop"
		# (What runs the whole height only where the foot of the wall is in sight too.)
		var whole := blank[0] <= 1 and blank.size() >= 2
		if not lanes.is_empty() and _dice.randf() < 0.5: _ac_column(plan, lanes.pop_back(), blank)
		if not lanes.is_empty() and whole and floors >= 3 and _dice.randf() < 0.5: _soil_stack(plan, lanes.pop_back(), blank)
		if not lanes.is_empty() and whole and not is_front and floors >= 3 and _dice.randf() < 0.32: _cat_ladder(plan, lanes.pop_back())
		if not lanes.is_empty() and whole and not is_front and _dice.randf() < (0.45 if trade else 0.12): _duct(plan, lanes.pop_back())
		if not lanes.is_empty() and whole and wide > 8.0 and _dice.randf() < 0.45:
			var s: float = lanes.pop_back()
			var ground := _ground(s, 0.08)
			if not _crowded(ground + 0.6, s, 0.3):
				var tint: Color = [IVORY, PALE * 0.9, GREY][_dice.randi() % 3]
				_pipe(_spot(s, top - 0.30, 0.085), _spot(s, ground, 0.085), 0.092, tint, PLASTIC)
				_bar("block", s, top - 0.18, 0.10, 0.25, 0.26, 0.19, tint, PLASTIC)
				_bar("block", s, ground + 0.015, 0.14, 0.30, 0.05, 0.30, GREY, STONE)
				_tally("rain_pipes")
		# The flats' own small things, in what lanes are left.
		var hood_lane: float = lanes.pop_back() if not lanes.is_empty() else INF
		var small_lane: float = lanes.pop_back() if not lanes.is_empty() else INF
		for level: int in blank:
			if level == 0 and is_front: continue
			var floor_at := base + float(level) * storey
			if hood_lane < INF and _dice.randf() < 0.85 and not _crowded(floor_at + 2.0, hood_lane, 0.4):
				_put("hood", _spot(hood_lane + _dice.randf_range(-0.06, 0.06), floor_at + 2.15, 0.0), _along, Vector3.UP, _out, ZINC if _dice.randf() < 0.6 else PALE, STEEL, _dice.randf_range(0.2, 0.9))
				_tally("hoods")
			if small_lane < INF and level > 0 and _dice.randf() < 0.8 and not _crowded(floor_at + 1.0, small_lane, 0.4):
				var y := floor_at + 1.55
				_bar("block", small_lane, y, 0.02, 0.52, 0.66, 0.05, Color(0.62, 0.63, 0.63), STEEL, 0.3)
				_bar("block", small_lane, y, 0.035, 0.42, 0.56, 0.03, Color(0.50, 0.53, 0.53), DARK_GLASS, 0.1, 0.35 if _dice.randf() < 0.35 else 0.0)
				_bar("block", small_lane, y - 0.35, 0.06, 0.58, 0.03, 0.10, Color(0.55, 0.55, 0.53), STEEL, 0.4)
				_tally("small_windows")


## A column of air-con units on brackets, one for most floors, each with its pipe cover up the wall.
func _ac_column(plan: Dictionary, s: float, blank: Array[int]) -> void:
	var storey: float = plan.storey
	for level: int in blank:
		if level == 0 or _dice.randf() < 0.2: continue
		var floor_at := float(plan.base) + float(level) * storey
		var at := s + _dice.randf_range(-0.10, 0.10)
		var y := floor_at + 0.22 + _dice.randf_range(-0.04, 0.06)
		if _crowded(y, at, 0.55): continue
		_unit(at, y, 0.225, "wall_unit")
		_solid_bar(at, y + 0.31, 0.225, Vector3(0.80, 0.62, 0.30))
		_pipe_cover(at + 0.36, y + 0.25, floor_at + 2.25, 0.0)
		_tally("wall_units")


## A soil and vent stack from the ground to above the roof, a branch into the wall at each floor.
func _soil_stack(plan: Dictionary, s: float, blank: Array[int]) -> void:
	var ground := _ground(s, 0.1)
	if _crowded(ground + 0.6, s, 0.3): return
	var top: float = plan.top
	var tint: Color = [IVORY, PALE * 0.85, Color(0.40, 0.40, 0.38)][_dice.randi() % 3]
	_pipe(_spot(s, ground, 0.11), _spot(s, top + 0.62, 0.11), 0.115, tint, PLASTIC)
	_pipe(_spot(s, top + 0.60, 0.11), _spot(s, top + 0.70, 0.11), 0.17, ZINC, STEEL)
	_bar("block", s, ground + 0.20, 0.13, 0.20, 0.16, 0.18, tint * 0.9, PLASTIC)
	for level: int in blank:
		if level == 0: continue
		var floor_at := float(plan.base) + float(level) * float(plan.storey)
		var way := 1.0 if (level + int(s * 10.0)) % 2 == 0 else -1.0
		_pipe(_spot(s, floor_at + 0.42, 0.11), _spot(s + way * 0.32, floor_at + 0.24, 0.04), 0.085, tint, PLASTIC)
		_bar("block", s, floor_at + 0.75, 0.07, 0.17, 0.05, 0.15, tint * 0.85, PLASTIC)
	_tally("soil_stacks")


## A steel cat ladder from out of reach of the street to over the roof edge, caged above that.
func _cat_ladder(plan: Dictionary, s: float) -> void:
	var ground := _ground(s, 0.5)
	var top: float = plan.top
	var foot := ground + 2.5
	if _crowded(ground + 1.0, s, 0.5) or _crowded(ground + 1.0, s, 1.0) or top - foot < 4.0: return
	var steel: Color = [ZINC, Color(0.30, 0.30, 0.28), Color(0.46, 0.44, 0.38)][_dice.randi() % 3]
	var high := top + 1.0 - foot
	for r: float in [-0.2, 0.2]:
		_bar("block", s + r, foot + high * 0.5, 0.18, 0.04, high, 0.04, steel, STEEL, 0.5)
		_bar("block", s + r, top + 1.0, 0.0, 0.04, 0.04, 0.40, steel, STEEL, 0.5)
		var y := foot + 0.6
		while y < top - 0.2:
			_bar("block", s + r, y, 0.09, 0.03, 0.03, 0.18, steel, STEEL, 0.5)
			y += 1.9
	var rung := foot + 0.15
	while rung < top + 0.4:
		_bar("block", s, rung, 0.18, 0.40, 0.025, 0.025, steel, STEEL, 0.5)
		rung += 0.30
	var hoop := foot + 0.4
	while hoop < top + 0.6:
		for r: float in [-0.36, 0.36]: _bar("block", s + r, hoop, 0.48, 0.03, 0.05, 0.62, steel, STEEL, 0.5)
		_bar("block", s, hoop, 0.78, 0.75, 0.05, 0.03, steel, STEEL, 0.5)
		hoop += 1.15
	for strap: Vector2 in [Vector2(-0.36, 0.48), Vector2(0.36, 0.48), Vector2(0.0, 0.78)]:
		_bar("block", s + strap.x, (foot + 0.4 + top + 0.6) * 0.5, strap.y, 0.03 if strap.x != 0.0 else 0.04, top + 0.2 - foot, 0.03, steel, STEEL, 0.5)
	_solid_bar(s, foot + high * 0.5, 0.18, Vector3(0.46, high, 0.08))
	_tally("cat_ladders")


## A galvanised extract duct from a fan box over the ground floor up past the roof, for a kitchen.
func _duct(plan: Dictionary, s: float) -> void:
	var ground := _ground(s, 0.3)
	var top: float = plan.top
	if _crowded(ground + 2.0, s, 0.5): return
	var zinc := ZINC * _dice.randf_range(0.85, 1.05)
	var fan := ground + 2.55
	_bar("block", s, fan, 0.25, 0.62, 0.50, 0.46, zinc, STEEL, 0.6)
	_bar("block", s, fan - 0.30, 0.25, 0.10, 0.10, 0.36, zinc * 0.8, STEEL, 0.5)
	_bar("block", s, (fan + 0.25 + top + 0.85) * 0.5, 0.21, 0.36, top + 0.6 - fan, 0.28, zinc, STEEL, 0.35)
	_bar("block", s, top + 0.90, 0.21, 0.50, 0.05, 0.42, zinc * 0.9, STEEL, 0.5)
	for strut: float in [-0.13, 0.13]: _bar("block", s + strut, top + 0.87, 0.21, 0.02, 0.06, 0.02, zinc, STEEL)
	var y := fan + 1.4
	while y < top - 0.3:
		_bar("block", s, y, 0.18, 0.44, 0.04, 0.36, zinc * 0.75, STEEL, 0.5)
		y += _dice.randf_range(1.9, 2.6)
	_solid_bar(s, fan, 0.25, Vector3(0.62, 0.50, 0.46))
	_tally("ducts")


## What a stair head has besides its door: a concrete hood over the door, the lamp by it lit at
## dusk, a vent through one side and a small window through the other, its own spout, and on some
## a ladder up to its roof.
func _stair_head(plan: Dictionary, head: Vector2, size: Vector2, way: float, face: float, colour: Color) -> void:
	var top: float = plan.top
	_tally("stair_heads_dressed")
	_bar("roof_block", head.x - 0.35, top + 2.17, face + way * 0.23, 1.25, 0.07, 0.46, colour.lerp(Color(0.32, 0.32, 0.31), 0.6), STONE)
	_bar("roof_block", head.x + 0.36, top + 1.95, face + way * 0.105, 0.08, 0.11, 0.035, Color(0.95, 0.93, 0.86), PLASTIC, 0.1, 2.0)
	_glow_at(_spot(head.x + 0.36, top + 1.95, face), _along, _out * way, 1.6, 1.0, COOL_LAMP, top)
	var vent := 1.0 if _dice.randf() < 0.5 else -1.0
	var x := head.x + vent * (size.x + 0.012)
	var along := head.y + _dice.randf_range(-0.5, 0.5)
	_bar("roof_block", x, top + 1.9, along, 0.03, 0.42, 0.42, Color(0.55, 0.56, 0.56), STEEL)
	_bar("roof_block", x + vent * 0.01, top + 1.9, along, 0.02, 0.32, 0.32, Color(0.03, 0.03, 0.035), DARK_GLASS)
	if _dice.randf() < 0.6:
		var x2 := head.x - vent * (size.x + 0.012)
		_bar("roof_block", x2, top + 1.6, head.y, 0.03, 0.62, 0.50, ZINC, STEEL)
		_bar("roof_block", x2 - vent * 0.01, top + 1.6, head.y, 0.02, 0.54, 0.42, Color(0.52, 0.56, 0.56), DARK_GLASS, 0.1, 0.3 if _dice.randf() < 0.5 else 0.0)
	var back := head.y - way * size.y
	var spout := head.x + vent * (size.x - 0.25)
	_pipe(_spot(spout, top + 2.40, back + way * 0.05), _spot(spout, top + 2.40, back - way * 0.25), 0.07, Color(0.40, 0.40, 0.38), PLASTIC, "roof_pipe")
	if _dice.randf() < 0.4:
		var lx := head.x - vent * 0.45
		var ld := back - way * 0.16
		for r: float in [-0.2, 0.2]:
			_bar("roof_block", lx + r, top + 1.75, ld, 0.035, 3.4, 0.035, ZINC, STEEL)
			for y: float in [0.8, 2.2]: _bar("roof_block", lx + r, top + y, back - way * 0.08, 0.03, 0.03, 0.16, ZINC, STEEL)
		var y := top + 0.35
		while y < top + 3.2:
			_bar("roof_block", lx, y, ld, 0.40, 0.024, 0.024, ZINC, STEEL)
			y += 0.30
		_solid_bar(lx, top + 1.7, ld, Vector3(0.46, 3.3, 0.06))
		_tally("stair_head_ladders")


## The windows a passer-by could reach from the ground have an aluminium grille on some buildings:
## a frame on four stand-offs and upright bars, one pattern and one finish for the whole building.
func _grilles(plan: Dictionary) -> void:
	if _dice.randf() >= (0.3 if bool(plan.low) else 0.42): return
	var metal: Color = [Color(0.62, 0.63, 0.63), Color(0.30, 0.27, 0.22), Color(0.14, 0.14, 0.14)][_dice.randi() % 3]
	var gap := _dice.randf_range(0.10, 0.13)
	var sashes := not bool(plan.low) or _dice.randf() < 0.4
	for window: Array in plan.windows:
		var name_of := str(window[0])
		if not (name_of == "narrow" or (name_of == "sash" and sashes)): continue
		var side: int = window[2]
		if side == int(plan.corridor) and int(window[3]) > 0: continue
		_face_wall(plan.sides[side])
		var s: float = window[4]
		var y: float = (window[1] as Vector3).y
		# (Only where it can be reached and seen: not a window looking at a neighbour's wall.)
		if y - _ground(s, 0.3) > 1.6 or _crowded(y + 0.5, s, 1.2): continue
		var unit: Dictionary = Facades.UNITS[name_of]
		var w := float(unit.w)
		var h := float(unit.h)
		var d := 0.075
		for at: float in [y - 0.02, y + h + 0.02]: _bar("block", s, at, d, w + 0.08, 0.03, 0.03, metal, STEEL, 0.3)
		for end: float in [-1.0, 1.0]:
			_bar("block", s + end * (w * 0.5 + 0.04), y + h * 0.5, d, 0.03, h + 0.07, 0.03, metal, STEEL, 0.3)
			for at: float in [y + 0.08, y + h - 0.08]: _bar("block", s + end * (w * 0.5 + 0.04), at, d * 0.5, 0.022, 0.022, d, metal, STEEL)
		var bars := maxi(3, roundi(w / gap)) - 1
		for n: int in bars: _bar("block", s - w * 0.5 + float(n + 1) * w / float(bars + 1), y + h * 0.5, d, 0.016, h + 0.02, 0.016, metal, STEEL, 0.3)
		_tally("grilles")


## A shut house's small things: a sheet-steel hood over each window, a shutter box beside some of
## the big ones with its rails, all in one paint for the house.
func _house_bits(plan: Dictionary) -> void:
	var paint: Color = [Color(0.24, 0.23, 0.22), Color(0.45, 0.44, 0.41), Color(0.62, 0.61, 0.57), Color(0.20, 0.15, 0.12)][_dice.randi() % 4]
	var hooded := _dice.randf() < 0.75
	var boxes := _dice.randf() < 0.6
	_face_wall(plan.sides[int(plan.front)])
	_example("shut_house", _spot(0.0, 0.0, 0.0))
	# The roof space breathes through a louvred vent high in each gable.
	var half: Vector2 = plan.half
	var vent := Color(0.40, 0.40, 0.38) if _dice.randf() < 0.5 else paint
	for side: int in ([1, 3] if half.x >= half.y else [0, 2]):
		_face_wall(plan.sides[side])
		var y := float(plan.top) + float(plan.rise) * 0.42
		_bar("block", 0.0, y, 0.025, 0.42, 0.30, 0.05, vent, PLASTIC, 0.5)
		_bar("block", 0.0, y, 0.04, 0.34, 0.22, 0.03, Color(0.04, 0.04, 0.045), DARK_GLASS)
		_bar("block", 0.0, y + 0.03, 0.06, 0.36, 0.025, 0.04, vent, PLASTIC, 0.5)
		_bar("block", 0.0, y - 0.05, 0.06, 0.36, 0.025, 0.04, vent, PLASTIC, 0.5)
		_tally("gable_vents")
	for window: Array in plan.windows:
		var name_of := str(window[0])
		if name_of in ["door", "steel"]: continue
		var side: int = window[2]
		_face_wall(plan.sides[side])
		var wide: float = plan.sides[side].wide
		var unit: Dictionary = Facades.UNITS[name_of]
		var w := float(unit.w)
		var h := float(unit.h)
		var y: float = (window[1] as Vector3).y
		var s: float = window[4]
		if hooded and _crowded(y + h, s, 0.45) == false:
			_bar("block", s, y + h + 0.13, 0.18, w + 0.30, 0.035, 0.36, paint, PLASTIC, 0.45)
			_bar("block", s, y + h + 0.11, 0.355, w + 0.30, 0.075, 0.012, paint * 0.9, PLASTIC, 0.45)
			_tally("window_hoods")
		if boxes and name_of == "sash" and int(window[3]) == 0:
			var way := 1.0 if hash([s, side]) % 2 == 0 else -1.0
			var at := s + way * (w * 0.5 + 0.43)
			# (Its own window is beside it, so the check starts a hand clear of that.)
			var a := at - way * 0.25
			var b := at + way * 0.42
			if absf(at) + 0.42 > wide * 0.5 - 0.12 or not _clear_of_windows(plan, side, minf(a, b), maxf(a, b), y, y + h): continue
			if _crowded(y + 0.5, at, 0.3): continue
			_bar("block", at, y + h * 0.5 + 0.02, 0.075, 0.82, h + 0.16, 0.14, paint, PLASTIC, 0.45)
			_bar("block", s + way * 0.21, y + h + 0.035, 0.07, w + 0.42, 0.045, 0.11, paint * 0.92, PLASTIC, 0.4)
			_bar("block", s + way * 0.21, y - 0.02, 0.07, w + 0.42, 0.035, 0.11, paint * 0.92, PLASTIC, 0.4)
			_tally("shutter_boxes")


# ---- drawing ------------------------------------------------------------------------------

## Makes the MultiMeshes. Returns (how many, the triangles in all of them).
func _commit() -> Vector2i:
	var material := ShaderMaterial.new()
	material.shader = load(FITTING_SHADER)
	material.set_shader_parameter("tone", load(TONE))
	material.set_shader_parameter("after_dark", _dark)
	var cloth := ShaderMaterial.new()
	cloth.shader = load(CLOTH_SHADER)
	var shapes := Shapes.new()
	var meshes: Dictionary = {}
	meshes["slab"] = shapes.block(Facades.wall_material(_map))
	meshes["block"] = shapes.block(material)
	meshes["roof_block"] = meshes["block"]
	meshes["pipe"] = shapes.pipe(material)
	meshes["roof_pipe"] = meshes["pipe"]
	meshes["unit"] = shapes.condenser(material)
	meshes["wall_unit"] = shapes.condenser(material, true)
	meshes["roof_unit"] = shapes.roof_unit(material)
	meshes["tank"] = shapes.tank(material)
	meshes["heater"] = shapes.heater(material)
	meshes["meter"] = shapes.meter(material)
	meshes["hood"] = shapes.hood(material)
	meshes["aerial"] = shapes.aerial(material)
	meshes["washing"] = shapes.washing(cloth)
	meshes["plant"] = shapes.plant(material)
	meshes["dish"] = shapes.dish(material)
	var glow := ShaderMaterial.new()
	glow.shader = load(GLOW_SHADER)
	glow.set_shader_parameter("after_dark", _dark)
	meshes["glow"] = shapes.glow(glow)
	var made := 0
	var triangles := 0
	for sort: String in SORTS:
		var mesh: ArrayMesh = meshes[sort]
		var each := mesh.surface_get_array_index_len(0) / 3
		for key: Vector2i in _lists[sort]:
			if (_lists[sort][key] as Array).is_empty(): continue
			var buffer := PackedFloat32Array(_lists[sort][key] as Array)
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.use_colors = true
			multimesh.use_custom_data = true
			multimesh.mesh = mesh
			multimesh.instance_count = buffer.size() / 20
			multimesh.buffer = buffer
			var instance := MultiMeshInstance3D.new()
			instance.name = "%s_%d_%d" % [sort, key.x, key.y]
			instance.multimesh = multimesh
			instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(SORTS[sort][2]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if float(SORTS[sort][1]) > 0.0:
				instance.visibility_range_end = SORTS[sort][1]
				instance.visibility_range_end_margin = FADE
				instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(instance)
			made += 1
			triangles += each * multimesh.instance_count
			_tally("drawn_" + sort, multimesh.instance_count)
	return Vector2i(made, triangles)
