extends Node3D
## Windows, a street door and a roof edge for the buildings nobody can go into.
##
## A town building of three floors or more, an apartment block, an office or a shut building is
## one box in the blockout (map1_blockout.gd), and stays one: the world (map1_world.gd) only
## stands real kit houses in for the low open ones. With the look pass those boxes got a wall
## surface, but a wall with nothing in it is still the first thing in a street view that says
## "model". This puts on each of them what such a building has on the outside:
##   - sash windows, floor by floor and bay by bay, on every side that has room for one;
##   - a glazed street door on the side that faces a road;
##   - an upstand round the roof.
## The box itself is not touched: it is still the wall, still solid, still the same colour.
##
## How, and why this way:
##   - A window is one small mesh (sash frame, sill, glass, the dark of a room, two curtains),
##     drawn as MultiMesh instances a 200 m cell at a time, so tens of thousands of them cost a
##     list of positions to make and the engine leaves out the cells that are out of view. They
##     cast no shadow.
##   - The sash stands a few centimetres proud of the wall, as a half-external aluminium sash
##     does on a panel or rendered wall. Nothing is cut into the box, so no window is recessed.
##   - Nothing here is made when the player comes near and nothing is swapped: it is all there
##     from the start, so nothing can pop.
##   - A window is left out where another building stands against that wall higher than the
##     sill, where the ground rises over the sill, and on the ground floor of a street front
##     that a named business has (map1_upper_shopfront.gd dresses that).
## What it is not: these are closed, curtained windows on buildings that are shut. There is no
## room behind the glass, only its dark. Balconies, access corridors, stairs and roof plant are
## not built yet.

const Rules := preload("res://scripts/map1/map1_house_rules.gd")
const WINDOW_SHADER := "res://scripts/map1/map1_facade_window.gdshader"
const GLASS_SHADER := "res://scripts/interior_kit/kit_glass.gdshader"
## Windows are drawn in square cells of this many metres (the trees' own figure).
const CELL := 200.0

## What each kind of building is given. `storey` is floor to floor; `bay` the least and most
## distance from one window to the next; `unit` the window on a long wall and `end` the one on
## a wall under END_UNDER metres; `curtains` how many windows in ten have any.
const KINDS := {
	"building": {"storey": 3.2, "bay": [2.5, 3.3], "unit": "sash", "end": "narrow", "curtains": 7},
	"apartment": {"storey": 2.85, "bay": [2.9, 3.6], "unit": "sash", "end": "narrow", "curtains": 9},
	"luxury": {"storey": 3.2, "bay": [3.2, 4.0], "unit": "wide", "end": "sash", "curtains": 8},
	"office": {"storey": 3.6, "bay": [3.0, 3.6], "unit": "wide", "end": "sash", "curtains": 3},
	"house": {"storey": 2.9, "bay": [2.6, 3.4], "unit": "sash", "end": "narrow", "curtains": 9},
	"timber": {"storey": 2.9, "bay": [2.6, 3.4], "unit": "sash", "end": "narrow", "curtains": 9},
	"shop": {"storey": 3.0, "bay": [2.6, 3.4], "unit": "sash", "end": "narrow", "curtains": 8},
}
const END_UNDER := 5.0
## Each window: width, height, sill above the floor, and whether two sashes meet in the middle.
const UNITS := {
	"sash": {"w": 1.65, "h": 1.25, "sill": 0.90, "meeting": true},
	"narrow": {"w": 0.80, "h": 1.10, "sill": 1.00, "meeting": false},
	"wide": {"w": 2.40, "h": 1.50, "sill": 0.85, "meeting": true},
	"door": {"w": 1.70, "h": 2.15, "sill": 0.0, "meeting": true},
}
## Sash finishes a building may have (linear colour): silver anodised, bronze, white, black.
const SASH: Array[Color] = [Color(0.36, 0.37, 0.38), Color(0.055, 0.045, 0.038), Color(0.66, 0.66, 0.64), Color(0.022, 0.022, 0.025)]
const FRAME := 0.045          # the face width of a sash member
const PROUD := 0.045          # how far the sash stands off the wall
const WALL_END := 0.55        # no window nearer a corner than this
const ROOF_ZONE := 0.45       # the top of the box is roof slab and upstand, not a storey
const UPSTAND := Vector2(0.14, 0.32)   # the roof edge: thickness and height

var report := {}
## Set before the map is built to have every window and door kept in `placed` as
## [box index, unit name, foot of the unit on the wall, the way out of the wall], for a check
## to walk (tests/probe_map1_facades.gd). Off in play: it is a list of tens of thousands.
static var record := false
var placed: Array = []
## The box indices that were given anything.
var dressed := PackedInt32Array()

var _grid: Dictionary = {}
var _boxes: Array = []
var _kinds: Array = []
var _units: Dictionary = {}
var _cells: Dictionary = {}


static func install(map: Node3D) -> Node3D:
	var group := new()
	group.name = "Facades"
	map.add_child(group)
	group._build(map)
	return group


## Which KINDS entry a box takes, or "" if it gets no windows: not a building, or a low open
## house the world builds for real.
static func facade_kind(kind: String, box: Array) -> String:
	var base := kind.get_slice("-", 0)
	if not KINDS.has(base): return ""
	if Rules.LOW_KINDS.has(base):
		# A shut low house is a pitched-roof house that has not been built: it stays a box.
		if kind != base or Rules.floors_of(box) <= 2: return ""
	return base


## Whether a box is something a window cannot look into: a building or other bulk. A pole, a
## signal, a strip of wall or a road deck overhead is not; a window with a pole in front of it
## is still a window.
static func blocks_a_window(kind: String, box: Array) -> bool:
	if kind == "deck" or kind == "charger" or kind == "charger_light" or kind == "robot": return false
	return minf(float(box[3]), float(box[5])) >= 1.0


func _build(map: Node3D) -> void:
	var started := Time.get_ticks_usec()
	_boxes = map.data.boxes
	_kinds = map.data.kinds
	if map.world == null or not ResourceLoader.exists(WINDOW_SHADER) or not ResourceLoader.exists(GLASS_SHADER): return
	for index: int in _boxes.size():
		var box: Array = _boxes[index]
		var kind := str(_kinds[int(box[7])])
		if not blocks_a_window(kind, box): continue
		var reach := Vector2(float(box[3]), float(box[5])).length() * 0.5
		for gx: int in range(floori((float(box[0]) - reach) / 16.0), floori((float(box[0]) + reach) / 16.0) + 1):
			for gz: int in range(floori((float(box[2]) - reach) / 16.0), floori((float(box[2]) + reach) / 16.0) + 1):
				var cell := Vector2i(gx, gz)
				if not _grid.has(cell): _grid[cell] = []
				(_grid[cell] as Array).append(index)
	var tenants: Dictionary = {}
	for business: Dictionary in map.data.get("businesses", []): tenants[int(business.get("box", -1))] = true
	var upstands: Dictionary = {}
	var buildings := 0
	var windows := 0
	var doors := 0
	for index: int in _boxes.size():
		var box: Array = _boxes[index]
		var kind := str(_kinds[int(box[7])])
		var what := facade_kind(kind, box)
		if what == "": continue
		var made := _dress(map, index, box, KINDS[what], tenants.has(index))
		if made.x + made.y == 0: continue
		buildings += 1
		dressed.append(index)
		windows += made.x
		doors += made.y
		if not upstands.has(kind): upstands[kind] = []
		(upstands[kind] as Array).append(index)
	var drawn := 0
	var triangles := 0
	for key: Array in _cells:
		var unit: Dictionary = _unit(str(key[2]))
		var buffer := PackedFloat32Array(_cells[key] as Array)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = unit.mesh
		multimesh.instance_count = buffer.size() / 16
		multimesh.buffer = buffer
		var instance := MultiMeshInstance3D.new()
		instance.name = "Windows_%s_%d_%d" % [key[2], key[0], key[1]]
		instance.multimesh = multimesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		drawn += 1
		triangles += int(unit.triangles) * multimesh.instance_count
	_cells.clear()
	var upstand_boxes := _build_upstands(map, upstands)
	report = {"buildings": buildings, "windows": windows, "doors": doors, "cells": drawn, "triangles": triangles + upstand_boxes * 12, "upstand_boxes": upstand_boxes, "build_ms": (Time.get_ticks_usec() - started) / 1000}
	print("MAP1_FACADES ", JSON.stringify(report))


## The top of whatever other building covers this point, or -INF if none does.
func _neighbour_top(x: float, z: float, skip: int) -> float:
	var top := -INF
	for index: int in (_grid.get(Vector2i(floori(x / 16.0), floori(z / 16.0)), []) as Array):
		if index == skip: continue
		var box: Array = _boxes[index]
		var turn := deg_to_rad(float(box[6]))
		var dx := x - float(box[0])
		var dz := z - float(box[2])
		if absf(dx * cos(turn) - dz * sin(turn)) <= float(box[3]) * 0.5 and absf(dx * sin(turn) + dz * cos(turn)) <= float(box[5]) * 0.5:
			top = maxf(top, float(box[1]) + float(box[4]))
	return top


## The side of a box that faces a street, chosen as map1_upper_shopfront.gd chooses it, so a
## building's door is on the side its shop front is on. Returns [side, reached a road].
func _street_side(map: Node3D, index: int, box: Array) -> Array:
	var centre := Vector3(box[0], 0, box[2])
	var turn := Rules.box_basis(box)
	var best := -INF
	var side_best := 0
	var reached := false
	for side: int in 4:
		var out: Vector3 = turn * [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
		var along := Vector3(out.z, 0, -out.x)
		var wid := float(box[3] if side % 2 == 0 else box[5])
		var deep := float(box[5] if side % 2 == 0 else box[3])
		var wall := centre + out * (deep * 0.5)
		var nearest := INF
		var open := 0.0
		for edge: float in [-0.28, 0, 0.28]:
			for n: int in range(1, 29):
				var step := wall + along * wid * edge + out * n
				if map.world.solid_at(step.x, step.z, index): break
				open += 1.0
				if map.world.road_at(step.x, step.z):
					nearest = minf(nearest, n)
					break
		var quality := (100.0 - nearest if nearest < INF else open / 3.0) + minf(wid, 10) * 0.04
		if quality <= best: continue
		best = quality
		side_best = side
		reached = nearest < INF
	return [side_best, reached]


## Puts one building's windows and door into the cell lists. Returns (windows, doors).
func _dress(map: Node3D, index: int, box: Array, rule: Dictionary, tenant: bool) -> Vector2i:
	var rng := RandomNumberGenerator.new()
	rng.seed = Rules.seed_of(box) ^ 0x5fac
	var base := float(box[1])
	var height := float(box[4])
	var storey := float(rule.storey)
	var floors := maxi(1, roundi((height - ROOF_ZONE) / storey))
	storey = (height - ROOF_ZONE) / float(floors)
	if storey < 2.5: return Vector2i.ZERO
	var bay: float = rng.randf_range(float(rule.bay[0]), float(rule.bay[1]))
	var sash: Color = SASH[rng.randi() % SASH.size()]
	var curtains := int(rule.curtains)
	var centre := Vector3(box[0], 0, box[2])
	var turn := Rules.box_basis(box)
	var front: Array = _street_side(map, index, box)
	var windows := 0
	var doors := 0
	for side: int in 4:
		var out: Vector3 = turn * [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
		var along := Vector3(out.z, 0, -out.x)
		var wid := float(box[3] if side % 2 == 0 else box[5])
		var deep := float(box[5] if side % 2 == 0 else box[3])
		var wall := centre + out * (deep * 0.5)
		var unit_name: String = str(rule.end) if wid < END_UNDER else str(rule.unit)
		var unit: Dictionary = UNITS[unit_name]
		var room := wid - 2.0 * WALL_END
		if room < float(unit.w): continue
		var count := maxi(1, floori((room - float(unit.w)) / bay) + 1)
		var is_front := side == int(front[0])
		# The street door stands in the middle bay of the street front, if the front reached
		# a road and no shop has it.
		var door_column := -1
		if is_front and bool(front[1]) and not tenant:
			# (Only where the door, which is wider than a narrow window, still clears the corner.)
			var middle := count / 2
			if absf((float(middle) - float(count - 1) * 0.5) * bay) + float(UNITS.door.w) * 0.5 <= wid * 0.5 - WALL_END: door_column = middle
		for column: int in count:
			var offset := (float(column) - float(count - 1) * 0.5) * bay
			var foot := wall + along * offset
			# What stands against this strip of wall, and how high the ground comes up it.
			# (Looked for at two distances: a neighbour may stand a hand's width off or a
			# stride off, and either way the window would look at its wall.)
			var blocked_to := maxf(_neighbour_top(foot.x + out.x * 0.3, foot.z + out.z * 0.3, index), _neighbour_top(foot.x + out.x * 0.9, foot.z + out.z * 0.9, index))
			var ground := float(map.ground_height(foot.x + out.x * 0.3, foot.z + out.z * 0.3))
			for level: int in floors:
				var floor_at := base + float(level) * storey
				if level == 0 and column == door_column:
					var door: Dictionary = UNITS.door
					var step := maxf(ground, base) + 0.02
					if blocked_to > step + 1.0 or step + float(door.h) > base + storey - 0.25: continue
					_add(foot + Vector3.UP * step, along, out, "door", sash, 1.12)
					if record: placed.append([index, "door", foot + Vector3.UP * step, out])
					doors += 1
					continue
				if level == 0 and is_front and tenant: continue
				var sill := floor_at + float(unit.sill)
				if sill < ground + 0.35 or blocked_to > sill: continue
				# (1.12 takes a curtain's free edge past its fixed one: the face turns its back
				# and is not drawn, which is a window with no curtains.)
				var drawn_back := 1.12
				if rng.randi() % 10 < curtains: drawn_back = float([0.0, 0.0, 0.45, 0.85][rng.randi() % 4])
				_add(foot + Vector3.UP * sill, along, out, unit_name, sash, drawn_back)
				if record: placed.append([index, unit_name, foot + Vector3.UP * sill, out])
				windows += 1
	return Vector2i(windows, doors)


func _add(at: Vector3, along: Vector3, out: Vector3, unit: String, sash: Color, drawn_back: float) -> void:
	var key := [floori(at.x / CELL), floori(at.z / CELL), unit]
	# (A plain Array per cell, packed once at the end: a packed array kept in a Dictionary is
	# copied whole every time it is added to.)
	if not _cells.has(key): _cells[key] = []
	# Basis columns: along the wall, up, out of the wall. Then the custom data.
	(_cells[key] as Array).append_array([
		along.x, 0.0, out.x, at.x,
		along.y, 1.0, out.y, at.y,
		along.z, 0.0, out.z, at.z,
		sash.r, sash.g, sash.b, drawn_back])


## The mesh of one window (made once): surface 0 the solid parts, surface 1 the glass.
func _unit(which: String) -> Dictionary:
	if _units.has(which): return _units[which]
	var spec: Dictionary = UNITS[which]
	var w := float(spec.w)
	var h := float(spec.h)
	var hw := w * 0.5
	var solid := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sash_mark := Color(1, 1, 1, 0.0)
	var room := Color(0.012, 0.014, 0.016, 1.0)
	var curtain := Color(0.50, 0.48, 0.43, 1.0)
	var none := Vector2.ZERO
	var count := 0
	# The dark of the room, just off the wall.
	count += _face(solid, [Vector3(-hw + FRAME, FRAME, 0.004), Vector3(hw - FRAME, FRAME, 0.004), Vector3(hw - FRAME, h - FRAME, 0.004), Vector3(-hw + FRAME, h - FRAME, 0.004)], Vector3.BACK, room, [none, none, none, none])
	# Two curtains, hung from the sides: the free edge of each starts at the middle and the
	# shader slides it back towards its own side.
	if which != "door":
		var travel := (hw - FRAME) * 0.9
		for way: float in [-1.0, 1.0]:
			var fixed := way * (hw - FRAME)
			var free := Vector2(way, travel)
			count += _face(solid, [Vector3(fixed, FRAME, 0.012), Vector3(0.0, FRAME, 0.012), Vector3(0.0, h - FRAME, 0.012), Vector3(fixed, h - FRAME, 0.012)], Vector3.BACK, curtain, [none, free, free, none])
	# The sash frame: a ring with a face, an outside and an inside.
	var outer := [Vector2(-hw, 0.0), Vector2(hw, 0.0), Vector2(hw, h), Vector2(-hw, h)]
	var inner := [Vector2(-hw + FRAME, FRAME), Vector2(hw - FRAME, FRAME), Vector2(hw - FRAME, h - FRAME), Vector2(-hw + FRAME, h - FRAME)]
	for i: int in 4:
		var j := (i + 1) % 4
		var o0 := Vector3(outer[i].x, outer[i].y, 0.0)
		var o1 := Vector3(outer[j].x, outer[j].y, 0.0)
		var i0 := Vector3(inner[i].x, inner[i].y, 0.0)
		var i1 := Vector3(inner[j].x, inner[j].y, 0.0)
		var front := Vector3(0, 0, PROUD)
		count += _face(solid, [o0 + front, o1 + front, i1 + front, i0 + front], Vector3.BACK, sash_mark, [none, none, none, none])
		var side_normal := Vector3(1 if i == 1 else (-1 if i == 3 else 0), 1 if i == 2 else (-1 if i == 0 else 0), 0)
		count += _face(solid, [o0, o1, o1 + front, o0 + front], side_normal, sash_mark, [none, none, none, none])
		count += _face(solid, [i0, i1, i1 + front, i0 + front], -side_normal, sash_mark, [none, none, none, none])
	# Where two sashes meet in the middle.
	if bool(spec.meeting):
		var m := 0.022
		var z0 := 0.014
		var z1 := PROUD - 0.006
		count += _face(solid, [Vector3(-m, FRAME, z1), Vector3(m, FRAME, z1), Vector3(m, h - FRAME, z1), Vector3(-m, h - FRAME, z1)], Vector3.BACK, sash_mark, [none, none, none, none])
		count += _face(solid, [Vector3(-m, FRAME, z0), Vector3(-m, FRAME, z1), Vector3(-m, h - FRAME, z1), Vector3(-m, h - FRAME, z0)], Vector3.LEFT, sash_mark, [none, none, none, none])
		count += _face(solid, [Vector3(m, FRAME, z0), Vector3(m, FRAME, z1), Vector3(m, h - FRAME, z1), Vector3(m, h - FRAME, z0)], Vector3.RIGHT, sash_mark, [none, none, none, none])
	# A sill under a window, wider than the sash and further out, to throw the rain off.
	if which != "door":
		var a := Vector3(-hw - 0.03, -0.03, 0.0)
		var b := Vector3(hw + 0.03, 0.0, PROUD + 0.03)
		count += _face(solid, [Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], Vector3.UP, sash_mark, [none, none, none, none])
		count += _face(solid, [Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], Vector3.BACK, sash_mark, [none, none, none, none])
		count += _face(solid, [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)], Vector3.DOWN, sash_mark, [none, none, none, none])
		count += _face(solid, [Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z)], Vector3.LEFT, sash_mark, [none, none, none, none])
		count += _face(solid, [Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z)], Vector3.RIGHT, sash_mark, [none, none, none, none])
	var mesh := solid.commit()
	var solid_material := ShaderMaterial.new()
	solid_material.shader = load(WINDOW_SHADER)
	mesh.surface_set_material(0, solid_material)
	# The glass, inside the frame and behind its face.
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	count += _face(glass, [Vector3(-hw + FRAME, FRAME, 0.03), Vector3(hw - FRAME, FRAME, 0.03), Vector3(hw - FRAME, h - FRAME, 0.03), Vector3(-hw + FRAME, h - FRAME, 0.03)], Vector3.BACK, Color.WHITE, [none, none, none, none])
	glass.commit(mesh)
	var glass_material := ShaderMaterial.new()
	glass_material.shader = load(GLASS_SHADER)
	mesh.surface_set_material(1, glass_material)
	# A curtain's free edge moves, so the mesh's own bounds would not hold it: say so.
	mesh.custom_aabb = AABB(Vector3(-hw - 0.05, -0.05, -0.01), Vector3(w + 0.1, h + 0.1, PROUD + 0.06))
	_units[which] = {"mesh": mesh, "triangles": count}
	return _units[which]


## One flat four-cornered face, turned to face `normal`. Returns its triangle count.
func _face(tool: SurfaceTool, corners: Array, normal: Vector3, colour: Color, uvs: Array) -> int:
	var order := [0, 1, 2, 3]
	var a: Vector3 = corners[0]
	var b: Vector3 = corners[1]
	var d: Vector3 = corners[3]
	# Godot's front face is the one whose corners run clockwise as it is looked at.
	if (b - a).cross(d - a).dot(normal) > 0.0: order = [0, 3, 2, 1]
	for n: int in [0, 1, 2, 0, 2, 3]:
		tool.set_normal(normal)
		tool.set_color(colour)
		tool.set_uv(uvs[order[n]])
		tool.add_vertex(corners[order[n]])
	return 2


## An upstand round the roof of every dressed building: four boxes on the roof's edge, in the
## building's own wall material. Returns how many boxes were made.
func _build_upstands(map: Node3D, by_kind: Dictionary) -> int:
	var made := 0
	var unit := BoxMesh.new()
	for kind: String in by_kind:
		var source := map.get_node_or_null("Boxes_" + kind.replace("-", "_shut")) as MultiMeshInstance3D
		if source == null: continue
		var list: Array = by_kind[kind]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = unit
		multimesh.instance_count = list.size() * 4
		var n := 0
		for index: int in list:
			var box: Array = _boxes[index]
			var turn := Rules.box_basis(box)
			var top := float(box[1]) + float(box[4])
			var half := Vector2(float(box[3]), float(box[5])) * 0.5
			for side: int in 4:
				var along_x := side % 2 == 0
				var length := (half.x * 2.0) if along_x else (half.y * 2.0 - UPSTAND.x * 2.0)
				var size := Vector3(length, UPSTAND.y, UPSTAND.x) if along_x else Vector3(UPSTAND.x, UPSTAND.y, length)
				var local := Vector3(0.0, UPSTAND.y * 0.5, (half.y - UPSTAND.x * 0.5) * (1.0 if side == 0 else -1.0)) if along_x else Vector3((half.x - UPSTAND.x * 0.5) * (1.0 if side == 1 else -1.0), UPSTAND.y * 0.5, 0.0)
				multimesh.set_instance_transform(n, Transform3D(turn * Basis.from_scale(size), Vector3(box[0], top, box[2]) + turn * local))
				n += 1
		var instance := MultiMeshInstance3D.new()
		instance.name = "RoofEdge_" + kind.replace("-", "_shut")
		instance.multimesh = multimesh
		instance.material_override = source.material_override
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		made += list.size() * 4
	return made
