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
##   - A window is one flat pane the size of its opening, drawn as MultiMesh instances a 200 m
##     cell at a time. The depth is worked out in the pane's shader (map1_facade_window.gdshader):
##     the sides of the opening, the sash set back in it, the curtains and a room with a floor
##     and a back wall. Until 2026-12-15 it was a little mesh proud of the wall, and read as a
##     sticker. Near by, the sash has its rain sill sticking out as well.
##   - Every building has its own finish (tile, render, siding, cast concrete) in a colour of its
##     own, thrown from where it stands, and weathered (map1_box_wall.gdshader).
##   - Nothing here is made when the player comes near and nothing is swapped: it is all there
##     from the start, so nothing can pop.
##   - A window is left out where another building stands against that wall higher than the
##     sill, where the ground rises over the sill, and on the ground floor of a street front
##     that a named business has (map1_upper_shopfront.gd dresses that).
##   - A shut low house gets windows too, and a pitched roof: its box is drawn (and is solid) only
##     up to the eaves, and the roof stands on it, ridge where the box's top was.
##   - Where the facade fittings are on (`record`), some fronts are given windows down to the
##     floor with a balcony to step out on, and some rears a steel stair with a door at each
##     floor. This file decides where, since it owns the windows; map1_facade_fittings.gd builds
##     them from `plans`.
## What it is not: these are closed windows on buildings that are shut. The room behind the glass
## is drawn, not built.

const Rules := preload("res://scripts/map1/map1_house_rules.gd")
const WINDOW_SHADER := "res://scripts/map1/map1_facade_window.gdshader"
const WALL_SHADER := "res://scripts/map1/map1_box_wall.gdshader"
const ROOF_SHADER := "res://scripts/map1/map1_fitting_roof.gdshader"
const SURFACES := "res://assets/shinrai/near_city/textures/"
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
	"terrace": {"w": 1.65, "h": 2.00, "sill": 0.06, "meeting": true},
	"terrace_wide": {"w": 2.40, "h": 2.05, "sill": 0.06, "meeting": true},
	"steel": {"w": 0.85, "h": 2.02, "sill": 0.02, "meeting": false},
}
## What the walls are made of (map1_box_wall.gdshader's numbers).
const RENDER := 1
const TILE := 2
const LONG_TILE := 3
const CONCRETE := 4
const SIDING := 5
## The finishes of each sort of building: [what it is made of, colour as it looks, how many in
## the hat]. White, warm grey and brown tile are most of a Japanese town; brick red, ochre and
## charcoal are the odd one in a row.
const FINISHES := {
	"block": [
		[TILE, Color(0.74, 0.73, 0.69), 3], [LONG_TILE, Color(0.77, 0.75, 0.70), 2], [TILE, Color(0.59, 0.54, 0.47), 3], [TILE, Color(0.39, 0.315, 0.265), 3],
		[TILE, Color(0.42, 0.295, 0.255), 2], [TILE, Color(0.50, 0.49, 0.47), 3], [TILE, Color(0.58, 0.49, 0.37), 2], [TILE, Color(0.25, 0.25, 0.26), 1],
		[RENDER, Color(0.75, 0.74, 0.71), 1], [RENDER, Color(0.61, 0.59, 0.55), 2]],
	"town": [
		[RENDER, Color(0.75, 0.74, 0.71), 2], [RENDER, Color(0.62, 0.60, 0.56), 3], [RENDER, Color(0.53, 0.53, 0.52), 3], [RENDER, Color(0.67, 0.61, 0.51), 2],
		[CONCRETE, Color(0.54, 0.53, 0.50), 3], [TILE, Color(0.39, 0.315, 0.265), 3], [TILE, Color(0.73, 0.72, 0.68), 2], [LONG_TILE, Color(0.72, 0.70, 0.64), 1],
		[TILE, Color(0.42, 0.295, 0.255), 1], [TILE, Color(0.26, 0.26, 0.27), 1], [TILE, Color(0.50, 0.49, 0.47), 3], [SIDING, Color(0.62, 0.61, 0.58), 2]],
	"office": [
		[TILE, Color(0.53, 0.52, 0.50), 3], [LONG_TILE, Color(0.75, 0.74, 0.71), 2], [CONCRETE, Color(0.56, 0.55, 0.52), 2], [TILE, Color(0.27, 0.27, 0.28), 2],
		[TILE, Color(0.62, 0.57, 0.50), 2], [RENDER, Color(0.48, 0.52, 0.55), 1]],
	"home": [
		[SIDING, Color(0.72, 0.71, 0.67), 2], [SIDING, Color(0.61, 0.55, 0.47), 2], [SIDING, Color(0.35, 0.29, 0.25), 2], [SIDING, Color(0.56, 0.56, 0.55), 2],
		[RENDER, Color(0.75, 0.74, 0.70), 2], [RENDER, Color(0.70, 0.65, 0.56), 2], [RENDER, Color(0.31, 0.32, 0.33), 1]],
}
const FINISH_OF := {"building": "town", "apartment": "block", "luxury": "block", "office": "office", "house": "home", "timber": "home", "shop": "town"}
## Roof coverings of the low houses (as they look): dark slate, brown, grey steel, deep blue tile.
const ROOFS: Array[Color] = [Color(0.22, 0.23, 0.25), Color(0.29, 0.23, 0.20), Color(0.38, 0.40, 0.41), Color(0.17, 0.22, 0.30), Color(0.24, 0.25, 0.25)]
const WALL_END := 0.55        # no window nearer a corner than this
const ROOF_ZONE := 0.45       # the top of the box is roof slab and upstand, not a storey
const UPSTAND := Vector2(0.14, 0.32)   # the roof edge: thickness and height
## A steel stair against a wall: how long and how deep it is, and its landing at each end.
const STAIR := Vector3(5.3, 1.86, 0.95)

var report := {}
## Set before the map is built to have every window and door kept in `placed` as
## [box index, unit name, foot of the unit on the wall, the way out of the wall], for a check
## to walk (tests/probe_map1_facades.gd). Off in play: it is a list of tens of thousands.
static var record := false
## How strongly the lit rooms glow (0 by day): set by the map before it builds.
static var after_dark := 0.0
## A lighter window for cells whose middle is more than FAR_FROM metres away (a cell is CELL
## across, so the nearest window drawn that way is about 100 m off). Off, every window is the
## whole one at any distance.
static var far_windows := true
const FAR_FROM := 240.0
const FAR_MARGIN := 12.0
var placed: Array = []
## The box indices that were given anything.
var dressed := PackedInt32Array()

var _grid: Dictionary = {}
var _boxes: Array = []
var _kinds: Array = []
var _walls: Dictionary = {}
## What each dressed box is to look like: [colour, custom data, height to draw it to or 0].
var _skins: Dictionary = {}
var _roofs: Array = []
static var _wall_skin: ShaderMaterial
## Where `record` is set, what was decided for each building, by its box index: for the fittings
## to build from (map1_facade_fittings.gd, which empties it when it is done).
var plans: Dictionary = {}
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
		# An open low house is built for real by the world.
		if kind == base and Rules.floors_of(box) <= 2: return ""
	return base


## A shut low house: it has its windows under a pitched roof.
static func is_low(kind: String, box: Array) -> bool:
	return Rules.LOW_KINDS.has(kind.get_slice("-", 0)) and Rules.floors_of(box) <= 2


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
	if map.world == null or not ResourceLoader.exists(WINDOW_SHADER): return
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
	for business: Dictionary in map.data.get("businesses", []): tenants[int(business.get("box", -1))] = str(business.get("what", "shop"))
	var buildings := 0
	var windows := 0
	var doors := 0
	for index: int in _boxes.size():
		var box: Array = _boxes[index]
		var kind := str(_kinds[int(box[7])])
		var what := facade_kind(kind, box)
		if what == "": continue
		var made := _dress(map, index, box, what, kind, str(tenants.get(index, "")))
		if made.x + made.y == 0: continue
		buildings += 1
		dressed.append(index)
		windows += made.x
		doors += made.y
	var drawn := 0
	var triangles := 0
	var sun := map.get_node_or_null("Sun") as Node3D
	var near_pane := _pane(true, sun, map)
	var far_pane := _pane(false, sun, map)
	for key: Vector2i in _cells:
		var buffer := PackedFloat32Array(_cells[key] as Array)
		# Each cell is drawn twice over, never both at once: with the rain sills while the cell is
		# near, and without them (they are under a pixel beyond 100 m) once its middle is FAR_FROM
		# away. The pane itself is the same pane in the same place, so nothing is seen to change.
		for far: bool in ([false, true] if far_windows else [false]):
			var instance := _instances("Windows_%d_%d%s" % [key.x, key.y, "_far" if far else ""], far_pane if far else near_pane, buffer)
			if far_windows:
				if far:
					instance.visibility_range_begin = FAR_FROM
					instance.visibility_range_begin_margin = FAR_MARGIN
				else:
					instance.visibility_range_end = FAR_FROM
					instance.visibility_range_end_margin = FAR_MARGIN
			if not far:
				drawn += 1
				triangles += 2 * instance.multimesh.instance_count
	_cells.clear()
	var upstand_boxes := 0
	var unit := BoxMesh.new()
	unit.material = wall_material(map)
	for key: Vector2i in _walls:
		upstand_boxes += _instances("RoofEdge_%d_%d" % [key.x, key.y], unit, PackedFloat32Array(_walls[key] as Array)).multimesh.instance_count
	_walls.clear()
	var low := _build_roofs()
	_skin(map)
	report = {"buildings": buildings, "windows": windows, "doors": doors, "cells": drawn, "triangles": triangles + upstand_boxes * 12, "upstand_boxes": upstand_boxes, "low_roofs": low, "build_ms": (Time.get_ticks_usec() - started) / 1000}
	print("MAP1_FACADES ", JSON.stringify(report))


## One MultiMesh of `mesh` from a list of twenty numbers an instance: place, colour, custom data.
func _instances(called: String, mesh: Mesh, buffer: PackedFloat32Array) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = buffer.size() / 20
	multimesh.buffer = buffer
	var instance := MultiMeshInstance3D.new()
	instance.name = called
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


## The wall surface as a material of its own, for the parts of a building that are not its box
## (roof edges here; balconies, stairs and roof plant in the fittings). One, shared.
static func wall_material(map: Node3D) -> ShaderMaterial:
	if _wall_skin != null: return _wall_skin
	_wall_skin = ShaderMaterial.new()
	_wall_skin.shader = load(WALL_SHADER)
	for key: String in map.BOX_WALL_MAPS: _wall_skin.set_shader_parameter(key, load(map.BOX_WALL_MAPS[key]))
	_finish_maps(_wall_skin)
	return _wall_skin


## The photographs of tile and siding the dressed buildings need besides the map's own.
static func _finish_maps(material: ShaderMaterial) -> void:
	# (Round 2 of the fittings, 2026-12-16, also changed the wall surface: `-- --no-fittings2` puts it back.)
	material.set_shader_parameter("round2", 0.0 if "--no-fittings2" in OS.get_cmdline_user_args() else 1.0)
	for pair: Array in [["tile", "rectangular_facade_tiles"], ["long", "long_white_tiles"], ["siding", "exterior_wall_cladding"]]:
		for part: Array in [["_tone", "_diff.jpg"], ["_normal", "_nor.jpg"]]:
			var path := SURFACES + str(pair[1]) + str(part[1])
			if ResourceLoader.exists(path): material.set_shader_parameter(str(pair[0]) + str(part[0]), load(path))


## A building's own finish: [what it is made of, its colour (linear)], from its place and sort.
static func finish_of(what: String, shut: bool, box: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = Rules.seed_of(box) ^ 0x71e5
	var hat: Array = FINISHES[FINISH_OF[what]]
	var all := 0
	for entry: Array in hat: all += int(entry[2])
	var pick := rng.randi() % all
	var chosen: Array = hat[0]
	for entry: Array in hat:
		pick -= int(entry[2])
		if pick < 0:
			chosen = entry
			break
	# (Two buildings of one colour were not painted on one day: a little lighter or darker, a
	# little warmer or cooler. One that has stood shut is dingier.)
	var tone: Color = chosen[1]
	var worth := rng.randf_range(0.93, 1.05) * (0.86 if shut else 1.0)
	var warm := rng.randf_range(-0.012, 0.012)
	return [int(chosen[0]), Color(tone.r * worth + warm, tone.g * worth, tone.b * worth - warm).srgb_to_linear()]


## Gives the dressed boxes their colour and finish, and draws a low house's only to its eaves.
func _skin(map: Node3D) -> void:
	var kinds_of: Dictionary = {}
	for index: int in _boxes.size():
		var kind := str(_kinds[int(_boxes[index][7])])
		if not kinds_of.has(kind): kinds_of[kind] = []
		(kinds_of[kind] as Array).append(index)
	for kind: String in kinds_of:
		var any := false
		for index: int in kinds_of[kind]: any = any or _skins.has(index)
		var source := map.get_node_or_null("Boxes_" + kind.replace("-", "_shut")) as MultiMeshInstance3D
		if not any or source == null or not source.material_override is ShaderMaterial: continue
		var multimesh := source.multimesh
		var count := multimesh.instance_count
		# (What an instance carries can only be changed while there are none.)
		multimesh.instance_count = 0
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		multimesh.instance_count = count
		for index: int in kinds_of[kind]:
			var slot: int = map._box_slot[index]
			map.set_box_drawn(index, map.is_box_drawn(index))
			var skin: Array = _skins.get(index, [Color.WHITE, Color(0, 0, 0, 0), 0.0])
			multimesh.set_instance_color(slot, skin[0])
			multimesh.set_instance_custom_data(slot, skin[1])
			if float(skin[2]) <= 0.0: continue
			var box: Array = _boxes[index]
			var size := Vector3(box[3], skin[2], box[5])
			var at := Vector3(box[0], float(box[1]) + size.y * 0.5, box[2])
			multimesh.set_instance_transform(slot, Transform3D(Rules.box_basis(box) * Basis.from_scale(size), at))
			var solid: CollisionShape3D = map._box_shape[index]
			if solid != null:
				(solid.shape as BoxShape3D).size = size
				solid.position = at
		_finish_maps(source.material_override)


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
func _dress(map: Node3D, index: int, box: Array, what: String, kind: String, trade: String) -> Vector2i:
	var rule: Dictionary = KINDS[what]
	var tenant := trade != ""
	var rng := RandomNumberGenerator.new()
	rng.seed = Rules.seed_of(box) ^ 0x5fac
	var base := float(box[1])
	var height := float(box[4])
	var low := is_low(kind, box)
	var rise := clampf(minf(float(box[3]), float(box[5])) * 0.22, 0.7, height * 0.30) if low else 0.0
	height -= rise
	var top_zone := 0.25 if low else ROOF_ZONE
	var storey := float(rule.storey)
	var floors := maxi(1, roundi((height - top_zone) / storey))
	storey = (height - top_zone) / float(floors)
	if storey < 2.5 and low and floors > 1:
		floors -= 1
		storey = (height - top_zone) / float(floors)
	if storey < 2.5: return Vector2i.ZERO
	var bay: float = rng.randf_range(float(rule.bay[0]), float(rule.bay[1]))
	var sash: int = rng.randi() % 4
	var curtains := int(rule.curtains)
	var centre := Vector3(box[0], 0, box[2])
	var turn := Rules.box_basis(box)
	var front: Array = _street_side(map, index, box)
	# What the walls are, and whether the ground storey is faced in something darker.
	var finish: Array = finish_of(what, kind != what, box)
	var colour: Color = finish[1]
	# (A second set of dice for what came later, so the windows stay the windows they were.)
	var more := RandomNumberGenerator.new()
	more.seed = Rules.seed_of(box) ^ 0x3a17
	var faced := not low and not tenant and floors >= 3 and more.randf() < 0.30 and colour.get_luminance() > 0.12
	_skins[index] = [colour, Color(float(finish[0]) + (10.0 if faced else 0.0), clampf(float(map.ground_height(centre.x, centre.z)) - base, 0.0, 6.0), bay + (10.0 if str(rule.unit) == "wide" else 0.0), storey), height if low else 0.0]
	var sides: Array = []
	for side: int in 4:
		var out: Vector3 = turn * [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
		var wid := float(box[3] if side % 2 == 0 else box[5])
		var deep := float(box[5] if side % 2 == 0 else box[3])
		sides.append({"out": out, "along": Vector3(out.z, 0, -out.x), "wide": wid, "wall": centre + out * (deep * 0.5)})
	var terrace := -1
	var stair: Dictionary = {}
	var corridor := -1
	var plan: Dictionary = {}
	if record:
		terrace = _terrace_side(index, what, low, floors, base, storey, sides, int(front[0]), more)
		stair = _stair_place(map, index, what, low, floors, base, storey, sides, int(front[0]), terrace, more)
		corridor = _corridor_side(map, index, box, what, floors, base, storey, sides, terrace, stair)
		plan = {"corridor_side": corridor,"what": what, "shut": kind != what, "low": low, "rise": rise, "base": base, "top": base + height, "storey": storey, "floors": floors, "bay": bay, "sash": sash, "finish": int(finish[0]), "colour": colour, "front": int(front[0]), "on_road": bool(front[1]), "trade": trade, "sides": sides, "stair": stair, "terrace": terrace, "balconies": [], "windows": [], "half": Vector2(float(box[3]), float(box[5])) * 0.5, "centre": centre, "turn": turn}
		plans[index] = plan
	var windows := 0
	var doors := 0
	for side: int in 4:
		var out: Vector3 = sides[side].out
		var along: Vector3 = sides[side].along
		var wid: float = sides[side].wide
		var wall: Vector3 = sides[side].wall
		var unit_name: String = str(rule.end) if wid < END_UNDER else str(rule.unit)
		if side == terrace and unit_name == "narrow": unit_name = "sash"
		# (Along an open corridor each flat has its door and a small kitchen window beside it.)
		if side == corridor: unit_name = "narrow"
		var unit: Dictionary = UNITS[unit_name]
		var room := wid - 2.0 * WALL_END
		if room < float(unit.w): continue
		var count := maxi(1, floori((room - float(unit.w)) / bay) + 1)
		var is_front := side == int(front[0])
		# The floors of this wall that have a balcony along them.
		var balcony: Array[bool] = []
		for level: int in floors: balcony.append(side == terrace and _balcony_clear(map, index, base + float(level) * storey, level, trade, is_front, sides[side]))
		# The street door stands in the middle bay of the street front, if the front reached
		# a road and no shop has it.
		var door_column := -1
		if is_front and bool(front[1]) and not tenant:
			# (Only where the door, which is wider than a narrow window, still clears the corner.)
			var middle := count / 2
			if absf((float(middle) - float(count - 1) * 0.5) * bay) + float(UNITS.door.w) * 0.5 <= wid * 0.5 - WALL_END: door_column = middle
		for column: int in count:
			var offset := (float(column) - float(count - 1) * 0.5) * bay
			# (The strip a stair stands against has its own doors, below.)
			if not stair.is_empty() and int(stair.side) == side and absf(offset - float(stair.at)) < STAIR.x * 0.5 + float(unit.w) * 0.5 + 0.1: continue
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
					_add(foot + Vector3.UP * step, along, out, "door", colour, sash + 16, 1.12, more.randf(), 4)
					_note(index, "door", foot + Vector3.UP * step, out, plan, side, level, offset)
					doors += 1
					continue
				if level == 0 and is_front and tenant: continue
				var here := unit_name
				if balcony[level]: here = "terrace_wide" if unit_name == "wide" else "terrace"
				var sill := floor_at + float(UNITS[here].sill)
				if sill < ground + 0.35 or blocked_to > sill: continue
				# (A shop's board reaches 3 m up its wall; a window behind it would be boarded over.)
				if tenant and is_front and sill < ground + 3.05: continue
				# (1.12 takes a curtain's free edge past its fixed one: a window with no curtains.)
				var drawn_back := 1.12
				if rng.randi() % 10 < curtains: drawn_back = float([0.0, 0.0, 0.45, 0.85][rng.randi() % 4])
				var own := more.randf()
				var hung := 4
				if drawn_back < 1.1:
					drawn_back = clampf(drawn_back + (more.randf() - 0.35) * 0.3, 0.0, 0.95)
					hung = int([0, 0, 0, 1, 1, 2][more.randi() % 6])
					if what == "office": hung = 2
					if hung == 2: drawn_back = more.randf_range(0.0, 0.7)
				# The small window of a bath or a kitchen is frosted.
				if here == "narrow" and what != "office" and more.randf() < 0.45: hung = 3
				_add(foot + Vector3.UP * sill, along, out, here, colour, sash + (8 if bool(UNITS[here].meeting) else 0), drawn_back, own, hung)
				_note(index, here, foot + Vector3.UP * sill, out, plan, side, level, offset)
				windows += 1
		if side == terrace:
			for level: int in floors:
				if balcony[level]: (plan.balconies as Array).append([side, level, count, unit_name])
	if not stair.is_empty():
		# A steel door on every landing.
		var place: Dictionary = sides[int(stair.side)]
		for level: int in range(1, floors):
			var end := -1.0 if level % 2 == 0 else 1.0
			var at: Vector3 = place.wall + (place.along as Vector3) * (float(stair.at) + end * (STAIR.x - STAIR.z) * 0.5) + Vector3.UP * (base + float(level) * storey + float(UNITS.steel.sill))
			_add(at, place.along, place.out, "steel", colour, sash + 24, 0.0, more.randf(), 4)
			_note(index, "steel", at, place.out, plan, int(stair.side), level, 0.0)
			doors += 1
	if windows + doors > 0:
		if low: _roofs.append([index, height, rise, colour, more.randi() % ROOFS.size()])
		else: _upstand(box, turn, colour, int(finish[0]))
	else:
		_skins.erase(index)
	return Vector2i(windows, doors)


func _note(index: int, unit: String, at: Vector3, out: Vector3, plan: Dictionary, side: int, level: int, offset: float) -> void:
	if not record: return
	placed.append([index, unit, at, out])
	(plan.windows as Array).append([unit, at, side, level, offset])


## Which side has the balconies, or -1. People live behind most of the blocks and a good half of
## the small town buildings. The balconies go where there is light and air: the longest side that
## stands open, the street before the back, the south before the north.
func _terrace_side(index: int, what: String, low: bool, floors: int, base: float, storey: float, sides: Array, front: int, dice: RandomNumberGenerator) -> int:
	var share := float({"apartment": 1.0, "luxury": 1.0, "building": 0.62, "house": 0.45, "timber": 0.35, "shop": 0.35}.get(what, 0.0))
	if low or floors < 2 or dice.randf() >= share: return -1
	var best := -1
	var most := 3.0
	for side: int in 4:
		var wide: float = sides[side].wide
		if wide < 3.0: continue
		var out: Vector3 = sides[side].out
		var open := 0
		for along: float in [-0.35, 0.0, 0.35]:
			for away: float in [0.8, 2.2, 4.0]:
				var at: Vector3 = sides[side].wall + (sides[side].along as Vector3) * wide * along + out * away
				if _neighbour_top(at.x, at.z, index) < base + storey * maxf(1.0, float(floors) * 0.5): open += 1
		if open < 6: continue
		var worth := float(open) * 0.5 + minf(wide, 24.0) * 0.16 + (1.6 if side == front else 0.0) + out.z * 1.2
		if worth > most:
			most = worth
			best = side
	return best


## Whether the wall at this floor has clear air to hang a balcony in.
func _balcony_clear(map: Node3D, index: int, floor_at: float, level: int, trade: String, is_front: bool, side: Dictionary) -> bool:
	if level == 0: return false
	# (The diner's tall blade sign hangs where a first-floor balcony would be.)
	if trade == "set-meal diner" and is_front and level == 1: return false
	for along: float in [-0.48, -0.2, 0.2, 0.48]:
		for away: float in [0.25, 0.9, 1.7]:
			var at: Vector3 = side.wall + (side.along as Vector3) * float(side.wide) * along + (side.out as Vector3) * away
			if _neighbour_top(at.x, at.z, index) > floor_at - 0.35: return false
			if floor_at - 0.2 < float(map.ground_height(at.x, at.z)) + 2.75: return false
	return true


## Which side has an open corridor to the flats' doors, or -1 (2026-12-16): the face away from the
## balconies of a block of flats with no steel stair, where every floor above the ground has clear
## air in front of it. The fittings build the corridor; this only gives that face the small kitchen
## windows a corridor face has. Its own dice, so nothing else here changes.
func _corridor_side(map: Node3D, index: int, box: Array, what: String, floors: int, base: float, storey: float, sides: Array, terrace: int, stair: Dictionary) -> int:
	if terrace < 0 or floors < 3 or floors > 12 or not stair.is_empty(): return -1
	if "--no-fittings2" in OS.get_cmdline_user_args(): return -1
	var dice := RandomNumberGenerator.new()
	dice.seed = Rules.seed_of(box) ^ 0xc0dd
	if dice.randf() >= float({"apartment": 0.62, "building": 0.30, "luxury": 0.20}.get(what, 0.0)): return -1
	var side := posmod(terrace + 2, 4)
	if float(sides[side].wide) < 7.5: return -1
	var face: Dictionary = sides[side]
	for level: int in range(1, floors):
		var floor_at := base + float(level) * storey
		for along: float in [-0.42, -0.15, 0.15, 0.42]:
			for away: float in [0.3, 0.9, 1.6]:
				var at: Vector3 = face.wall + (face.along as Vector3) * float(face.wide) * along + (face.out as Vector3) * away
				if _neighbour_top(at.x, at.z, index) > floor_at - 0.4: return -1
				if level == 1 and floor_at - 0.25 < float(map.ground_height(at.x, at.z)) + 2.55: return -1
	return side


## Where a steel stair goes, or {}: at one end of a wall that is neither the street front nor the
## balcony side, with nothing standing in front of it. {side, at: the middle of it along the wall}.
func _stair_place(map: Node3D, index: int, what: String, low: bool, floors: int, base: float, storey: float, sides: Array, front: int, terrace: int, dice: RandomNumberGenerator) -> Dictionary:
	var share := float({"apartment": 0.75, "luxury": 0.4, "building": 0.6, "office": 0.6, "shop": 0.3}.get(what, 0.0))
	if low or floors < 3 or floors > 9 or dice.randf() >= share: return {}
	var first := dice.randi() % 4
	for n: int in 4:
		var side := (first + n) % 4
		if side == front or side == terrace: continue
		var wide: float = sides[side].wide
		var reach := wide * 0.5 - WALL_END - STAIR.x * 0.5
		if reach < 0.0: continue
		for end: float in ([1.0, -1.0] if dice.randf() < 0.5 else [-1.0, 1.0]):
			var clear := true
			for along: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
				for away: float in [0.2, 1.0, STAIR.y + 0.35]:
					var at: Vector3 = sides[side].wall + (sides[side].along as Vector3) * (end * reach + along * (STAIR.x + 0.8)) + (sides[side].out as Vector3) * away
					var ground := float(map.ground_height(at.x, at.z))
					if _neighbour_top(at.x, at.z, index) > ground + 0.05 or map.world.road_at(at.x, at.z) or ground > base + storey - 2.3 or base + storey - ground > 5.0: clear = false
			if clear: return {"side": side, "at": end * reach}
	return {}


func _add(at: Vector3, along: Vector3, out: Vector3, unit: String, wall: Color, sort: int, drawn_back: float, own: float, hung: int) -> void:
	var key := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	# (A plain Array per cell, packed once at the end: a packed array kept in a Dictionary is
	# copied whole every time it is added to.)
	if not _cells.has(key): _cells[key] = []
	var w := float(UNITS[unit].w)
	var h := float(UNITS[unit].h)
	# Basis columns: along the wall, up, out of the wall. Then the colour and the custom data.
	(_cells[key] as Array).append_array([
		along.x * w, 0.0, out.x, at.x + out.x * 0.006,
		along.y * w, h, out.y, at.y,
		along.z * w, 0.0, out.z, at.z + out.z * 0.006,
		wall.r, wall.g, wall.b, 1.0,
		float(sort), drawn_back, own, float(hung)])


## The pane every window is: a unit square, and near by the rain sill under it.
func _pane(with_sill: bool, sun: Node3D, map: Node3D) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var none := Vector2.ZERO
	_face(tool, [Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)], Vector3.BACK, 0.0, [none, none, none, none])
	if with_sill:
		# (The sill is wider than the opening and hangs under it by so many metres, whatever the
		# window's size: that is what each corner's second UV adds.)
		var l := Vector2(-0.03, 0.0)
		var r := Vector2(0.03, 0.0)
		var ld := Vector2(-0.03, -0.035)
		var rd := Vector2(0.03, -0.035)
		var z := 0.055
		_face(tool, [Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 0, z), Vector3(-0.5, 0, z)], Vector3.UP, 1.0, [l, r, r, l])
		_face(tool, [Vector3(-0.5, 0, z), Vector3(0.5, 0, z), Vector3(0.5, 0.001, z), Vector3(-0.5, 0.001, z)], Vector3.BACK, 1.0, [ld, rd, r, l])
		_face(tool, [Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 0, z), Vector3(-0.5, 0, z)], Vector3.DOWN, 1.0, [ld, rd, rd, ld])
		_face(tool, [Vector3(-0.5, 0, 0), Vector3(-0.5, 0, z), Vector3(-0.5, 0.001, z), Vector3(-0.5, 0.001, 0)], Vector3.LEFT, 1.0, [ld, ld, l, l])
		_face(tool, [Vector3(0.5, 0, 0), Vector3(0.5, 0, z), Vector3(0.5, 0.001, z), Vector3(0.5, 0.001, 0)], Vector3.RIGHT, 1.0, [rd, rd, r, r])
	var mesh := tool.commit()
	var material := ShaderMaterial.new()
	material.shader = load(WINDOW_SHADER)
	material.set_shader_parameter("after_dark", after_dark)
	if sun != null: material.set_shader_parameter("to_sun", sun.global_basis.z)
	material.set_shader_parameter("sun_up", 0.0 if bool(map.evening) else 1.0)
	mesh.surface_set_material(0, material)
	mesh.custom_aabb = AABB(Vector3(-0.6, -0.1, -0.01), Vector3(1.2, 1.2, 0.1))
	return mesh


## One flat four-cornered face, turned to face `normal`.
func _face(tool: SurfaceTool, corners: Array, normal: Vector3, part: float, adds: Array) -> void:
	var order := [0, 1, 2, 3]
	var a: Vector3 = corners[0]
	var b: Vector3 = corners[1]
	var d: Vector3 = corners[3]
	# Godot's front face is the one whose corners run clockwise as it is looked at.
	if (b - a).cross(d - a).dot(normal) > 0.0: order = [0, 3, 2, 1]
	for n: int in [0, 1, 2, 0, 2, 3]:
		tool.set_normal(normal)
		tool.set_color(Color.WHITE)
		tool.set_uv(Vector2(part, 0.0))
		tool.set_uv2(adds[order[n]])
		tool.add_vertex(corners[order[n]])


## An upstand round the roof: four boxes on the roof's edge, in the building's own finish.
func _upstand(box: Array, turn: Basis, colour: Color, made_of: int) -> void:
	var key := Vector2i(floori(float(box[0]) / CELL), floori(float(box[2]) / CELL))
	if not _walls.has(key): _walls[key] = []
	var top := float(box[1]) + float(box[4])
	var half := Vector2(float(box[3]), float(box[5])) * 0.5
	for side: int in 4:
		var along_x := side % 2 == 0
		var length := (half.x * 2.0) if along_x else (half.y * 2.0 - UPSTAND.x * 2.0)
		var size := Vector3(length, UPSTAND.y, UPSTAND.x) if along_x else Vector3(UPSTAND.x, UPSTAND.y, length)
		var local := Vector3(0.0, UPSTAND.y * 0.5, (half.y - UPSTAND.x * 0.5) * (1.0 if side == 0 else -1.0)) if along_x else Vector3((half.x - UPSTAND.x * 0.5) * (1.0 if side == 1 else -1.0), UPSTAND.y * 0.5, 0.0)
		var at := Vector3(box[0], top, box[2]) + turn * local
		var x := turn.x * size.x
		var z := turn.z * size.z
		(_walls[key] as Array).append_array([x.x, 0.0, z.x, at.x, 0.0, size.y, 0.0, at.y, x.z, 0.0, z.z, at.z, colour.r, colour.g, colour.b, 1.0, float(made_of), 0.0, 1.0, 0.0])


## The pitched roofs of the shut low houses: two slopes with a gable under each end, the ridge
## along the longer side, and the same shape solid. Returns how many.
func _build_roofs() -> int:
	if _roofs.is_empty(): return 0
	var solid := StaticBody3D.new()
	solid.name = "RoofSolids"
	# (Layer 2: the player, the zombies and bullets meet it, but the world's look test, which sees
	# layer 1 only, does not take a rooftop tank for a wall that hides a whole building.)
	solid.collision_layer = 2
	solid.collision_mask = 0
	var cells: Dictionary = {}
	for entry: Array in _roofs:
		var box: Array = _boxes[int(entry[0])]
		var wide := float(box[3])
		var deep := float(box[5])
		var turn := Rules.box_basis(box)
		if deep > wide:
			turn = turn * Basis(Vector3.UP, PI * 0.5)
			var was := wide
			wide = deep
			deep = was
		var rise := float(entry[2])
		var at := Vector3(box[0], float(box[1]) + float(entry[1]), box[2])
		var tile: Color = ROOFS[int(entry[4])].srgb_to_linear()
		var wall: Color = entry[3]
		var key := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		if not cells.has(key): cells[key] = []
		var x := turn.x * wide
		var z := turn.z * deep
		(cells[key] as Array).append_array([x.x, 0.0, z.x, at.x, 0.0, rise, 0.0, at.y, x.z, 0.0, z.z, at.z, tile.r, tile.g, tile.b, 1.0, wall.r, wall.g, wall.b, 1.0])
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array([Vector3(-wide * 0.5, 0, -deep * 0.5), Vector3(wide * 0.5, 0, -deep * 0.5), Vector3(-wide * 0.5, 0, deep * 0.5), Vector3(wide * 0.5, 0, deep * 0.5), Vector3(-wide * 0.5, rise, 0), Vector3(wide * 0.5, rise, 0)])
		var holder := solid.create_shape_owner(solid)
		solid.shape_owner_set_transform(holder, Transform3D(turn, at))
		solid.shape_owner_add_shape(holder, shape)
	add_child(solid)
	var mesh := _roof_mesh()
	for key: Vector2i in cells:
		var instance := _instances("LowRoofs_%d_%d" % [key.x, key.y], mesh, PackedFloat32Array(cells[key] as Array))
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return _roofs.size()


## A gable roof on a unit plan: UV2 is what a corner adds in metres (the overhang and the
## thickness of the eave), UV.x is 1 on the gable wall under it.
func _roof_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(points: Array, gable: float) -> void:
		for n: int in ([0, 1, 2, 0, 2, 3] if points.size() == 4 else [0, 1, 2]):
			var p: Array = points[n]
			tool.set_normal(Vector3.UP)
			tool.set_color(Color.WHITE)
			tool.set_uv(Vector2(gable, 0.0))
			tool.set_uv2(Vector2(p[1], p[2]))
			tool.add_vertex(p[0])
	# Each corner: [place on the unit plan, how much further out along x, how much to lift].
	for way: float in [1.0, -1.0]:
		var ridge_l := Vector3(-0.5, 1, 0)
		var ridge_r := Vector3(0.5, 1, 0)
		var eave_l := Vector3(-0.5, 0, 0.5 * way)
		var eave_r := Vector3(0.5, 0, 0.5 * way)
		# The slope, its underside, the eave's edge and the two verges.
		put.call([[eave_l, -1.0, 1.0], [ridge_l, -1.0, 1.0], [ridge_r, 1.0, 1.0], [eave_r, 1.0, 1.0]], 0.0)
		put.call([[eave_l, -1.0, 0.0], [eave_r, 1.0, 0.0], [ridge_r, 1.0, 0.0], [ridge_l, -1.0, 0.0]], 0.0)
		put.call([[eave_l, -1.0, 0.0], [eave_l, -1.0, 1.0], [eave_r, 1.0, 1.0], [eave_r, 1.0, 0.0]], 0.0)
		for end: float in [1.0, -1.0]:
			var e := Vector3(0.5 * end, 0, 0.5 * way)
			var r := Vector3(0.5 * end, 1, 0)
			put.call([[e, end, 0.0], [e, end, 1.0], [r, end, 1.0], [r, end, 0.0]], 0.0)
	for end: float in [1.0, -1.0]:
		put.call([[Vector3(0.5 * end, 0, -0.5), 0.0, 0.0], [Vector3(0.5 * end, 1, 0), 0.0, 0.0], [Vector3(0.5 * end, 0, 0.5), 0.0, 0.0]], 1.0)
	var mesh := tool.commit()
	var material := ShaderMaterial.new()
	material.shader = load(ROOF_SHADER)
	material.set_shader_parameter("tone", load(SURFACES + "plastered_wall_03_diff.jpg"))
	mesh.surface_set_material(0, material)
	mesh.custom_aabb = AABB(Vector3(-0.6, -0.5, -0.65), Vector3(1.2, 1.8, 1.3))
	return mesh
