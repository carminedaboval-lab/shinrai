extends RefCounted
## The insides of the Map 1 houses and shops near the player's spawn: furniture where a Japanese
## household or a looted shop would have it, and the containers the loot sits in (part A of the
## loot slice, 2026-12-16; plan in the loot planner's PLAN.md, shared calls in loot_api.gd).
##
## Called from map1_house_rules.gd _finish right after Dress.dress(c), so it is part of the
## house's PLAN: the far-off look and the full house are both built from the same spec, face for
## face, and nothing changes when one stands in for the other. Only houses inside the slice
## (LootApi.in_slice) are touched; every other house comes out byte for byte as before, and so
## does its spec (spec["containers"] is only written when there is one).
##
## What it builds, all from plain boxes and prisms in the house's own mesh (no outside model):
##   kitchen   the counter Dress lays (one box, a steel slab, one box over it) remade as a
##             Japanese system kitchen: carcass, doors and a drawer stack with bar handles, a
##             stainless top with a real recessed sink and tap, a two-burner gas hob with the
##             fish-grill drawer under it, wall cupboards with doors and a range hood; a
##             fridge at the end of the run; a dining table and chairs where the room allows
##   living    a two-seat sofa, a TV board with its TV, a low table
##   washitsu  a tansu chest, a round chabudai with zabuton; the oshiire given its sliding panels
##   bedroom   the wardrobe Dress lays given doors; a bed or a futon; a chest of drawers;
##             sometimes a desk and chair
##   genkan    the shoe cupboard given doors and a top board
##   wet strip uprights under the store-room shelves (they floated), a toolbox and boxes on
##             them; a cabinet over the toilet; a washstand with its mirror cabinet and a
##             washing machine on its pan, beside the bath door
##   shops     a closed shop-house stripped weeks ago: wall shelving mostly empty, a unit
##             knocked over with its stock spilled, torn cardboard, the counter; the back room
##             with a steel rack, stock cartons and a staff locker (locked: needs a crowbar);
##             one shop is the evacuation aid post that was left behind
##
## Rules kept: nothing in a door swing, on the way through the house, on the stair or in front
## of a window it would cover; everything stands on the floor, on another piece or on a wall;
## each piece takes its own size and colour from the house's own dice; no stripes, ribs or
## seams are drawn to fake detail (every edge is a real part: a door, a drawer, a cushion).
##
## Containers: spec["containers"] = [{slot, kind, title, floor, at (plan-local Vector3, the
## middle of the search volume on the furniture's face), size, yaw, lock_tier, items}]. Items
## are rolled here, once, from LootApi.dice_for(LootApi.key_for(box, slot)).

const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")
const Dress := preload("res://scripts/map1/map1_house_dress.gd")
const LootApi := preload("res://scripts/loot/loot_api.gd")
const Rolls := preload("res://scripts/loot/furnish/loot_rolls.gd")

const L0 := HouseKit.FLOOR_ABOVE_GROUND
const L1 := Dress.L1
const T := Dress.T
const P := Dress.P

# ---- the special places (labelled defaults, chosen from tests/probe_loot_furnish.gd's list) ---
## Four crowbars in the slice, each in a house with a store room (its shelves) more than 40 m
## from the spawn and not on the spawn's own first street.
const CROWBAR_HOUSES: Array[int] = [1729, 1662, 2073, 1651]
## A licensed hunter's house: the rifle is in a gun safe in a bedroom (the crowbar forces it), and
## the law makes him keep the rounds apart, in a locked box elsewhere in the house.
const HUNTER_HOUSE := 1731
## A police officer's home: the locked room (from the map's encounters) has the pistol in a
## chest of drawers, with tactical gloves.
const POLICE_HOUSE := 4392
## The closed shop-house an evacuation aid post was set up in, and left.
const AID_POST := 1734
## No heavy bar in this slice (owner decision, 2026-12-16): the grocer's staff locker, like every
## lock here, opens with the crowbar and holds only what a staff locker holds.

## Switch for a same-camera before picture: `-- --no-furnish` on any run, or set from a test.
static var force_off := false
static var _arg_off := -1

# ---- colours (plain, matte; laminate and painted finishes, not grained wood boards) ----------
const DOOR_TONES: Array[Color] = [Color(0.93, 0.92, 0.89), Color(0.88, 0.85, 0.78), Color(0.76, 0.66, 0.52), Color(0.63, 0.62, 0.59), Color(0.40, 0.31, 0.23)]
const FRIDGE_TONES: Array[Color] = [Color(0.93, 0.93, 0.92), Color(0.86, 0.83, 0.76), Color(0.72, 0.73, 0.74), Color(0.34, 0.31, 0.29)]
const FABRIC: Array[Color] = [Color(0.46, 0.46, 0.45), Color(0.66, 0.60, 0.50), Color(0.22, 0.25, 0.31), Color(0.38, 0.27, 0.19), Color(0.50, 0.52, 0.45)]
const WOODS: Array[Color] = [Color(0.74, 0.62, 0.46), Color(0.58, 0.43, 0.29), Color(0.36, 0.25, 0.17), Color(0.82, 0.74, 0.60)]
const BEDDING: Array[Color] = [Color(0.90, 0.89, 0.85), Color(0.72, 0.78, 0.84), Color(0.84, 0.78, 0.70), Color(0.62, 0.66, 0.60), Color(0.80, 0.70, 0.72)]
const ZABUTON: Array[Color] = [Color(0.42, 0.20, 0.18), Color(0.20, 0.26, 0.38), Color(0.48, 0.44, 0.30), Color(0.30, 0.34, 0.26)]
const STAINLESS := Color(0.70, 0.71, 0.72)
const SINK_STEEL := Color(0.60, 0.61, 0.62)
const BLACK_GLASS := Color(0.06, 0.06, 0.07)
const HANDLE := Color(0.64, 0.64, 0.63)
const DARK := Color(0.10, 0.10, 0.11)
const IRON := Color(0.16, 0.15, 0.14)
const WHITE := Color(0.92, 0.92, 0.90)
const MIRROR := Color(0.58, 0.63, 0.66)
const SCREEN := Color(0.035, 0.035, 0.04)
const CARDBOARD: Array[Color] = [Color(0.66, 0.52, 0.36), Color(0.60, 0.47, 0.32), Color(0.70, 0.58, 0.42)]
const SHELF_STEEL := Color(0.82, 0.82, 0.80)
const RACK_STEEL := Color(0.30, 0.42, 0.55)
const LOCKER := Color(0.62, 0.64, 0.62)
const OLIVE := Color(0.31, 0.34, 0.25)
const CANVAS := Color(0.40, 0.42, 0.33)
const TOOLBOX_RED := Color(0.62, 0.12, 0.09)
const SAFE := Color(0.20, 0.23, 0.21)
## Small leftovers on a stripped shelf: packets and tins in faded colours, never a brand.
const PACKETS: Array[Color] = [Color(0.78, 0.30, 0.22), Color(0.86, 0.80, 0.55), Color(0.30, 0.45, 0.60), Color(0.88, 0.86, 0.80), Color(0.45, 0.55, 0.32), Color(0.70, 0.66, 0.60)]


static func enabled() -> bool:
	if force_off: return false
	if _arg_off < 0: _arg_off = 1 if "--no-furnish" in OS.get_cmdline_user_args() else 0
	return _arg_off == 0


## The house's middle on the map.
static func middle(c: Dictionary) -> Vector3:
	var size: Vector2 = c.size
	return (c.frame as Transform3D) * Vector3(size.x * 0.5, 0.0, size.y * 0.5)


## What furnishing has cost so far in this process: [houses, total usec, worst usec].
static var cost := [0, 0, 0]


static func furnish(c: Dictionary) -> void:
	c["containers"] = []
	if not enabled(): return
	var index := int(c.index)
	var mid := middle(c)
	if not LootApi.in_slice(mid.x, mid.z, index): return
	var began := Time.get_ticks_usec()
	_furnish(c, index)
	var spent := Time.get_ticks_usec() - began
	cost = [int(cost[0]) + 1, int(cost[1]) + spent, maxi(int(cost[2]), spent)]


static func _furnish(c: Dictionary, index: int) -> void:
	var dice := LootApi.dice_for(LootApi.key_for(index, "furnish"))
	var F := {"c": c, "dice": dice, "index": index, "occ": {0: [], 1: []}, "keep": {0: [], 1: []},
		"win": {0: [], 1: []}, "low": [], "cons": c.containers, "tone": DOOR_TONES[dice.randi_range(0, DOOR_TONES.size() - 1)]}
	_survey(F)
	var business := str(c.business.what) if c.has("business") else ""
	var is_shop_house := str(c.kind) == "shop"
	if business != "":
		_business(F, business)
	else:
		_home(F, is_shop_house)
	_fill(F)


# ---- what is already there, and where nothing may go -------------------------------------

static func _survey(F: Dictionary) -> void:
	var c: Dictionary = F.c
	var size: Vector2 = c.size
	var layout: Dictionary = c.layout
	for rect: Rect2 in layout.get("low", []): (F.low as Array).append(rect.grow(0.15))
	for level: int in int(c.floors):
		var floor_y := L1 if level == 1 else 0.0
		var top := L1 + 2.4 if level == 1 else L1 - 0.15
		# What Dress already stood on this floor (boxes indoors, not the thin floor finishes).
		for entry: Array in c.blocks:
			var centre: Vector3 = entry[0]
			var extent: Vector3 = entry[1]
			if extent.y < 0.03: continue
			if centre.x < T or centre.x > size.x - T or centre.z < T or centre.z > size.y - T: continue
			var y0 := centre.y - extent.y * 0.5
			var y1 := centre.y + extent.y * 0.5
			if y1 < floor_y + 0.02 or y0 > top: continue
			(F.occ[level] as Array).append(Rect2(centre.x - extent.x * 0.5, centre.z - extent.z * 0.5, extent.x, extent.z))
		# Doors and the way through (Dress's own keep-clear list, without its window and genkan
		# parts: those are kept here separately, a window by its sill and the genkan per room).
		var windows := _window_zones(c, level)
		for one: Array in windows: (F.win[level] as Array).append(one)
		for rect: Rect2 in Dress._keep_clear(c, level, true):
			var skip := false
			for low: Rect2 in F.low:
				if rect.is_equal_approx(low): skip = true
			for one: Array in windows:
				if rect.is_equal_approx(one[0]): skip = true
			if not skip: (F.keep[level] as Array).append(rect)
		# The stair and the hole it comes up through, with room to step on and off it.
		if layout.has("stair") and int(c.floors) == 2:
			(F.keep[level] as Array).append(_stair_rect(layout.stair))


## Each window's patch of floor in front of it, with its sill height: [Rect2, sill].
static func _window_zones(c: Dictionary, level: int) -> Array:
	var out: Array = []
	for window: Dictionary in c.windows:
		if int(window.floor) != level: continue
		var g := Dress._wall(c, str(window.wall), level)
		var a := Dress._pt(g, float(window.at) - float(window.width) * 0.5 - 0.1, -T)
		var b := Dress._pt(g, float(window.at) + float(window.width) * 0.5 + 0.1, -T - 0.9)
		out.append([Rect2(minf(a.x, b.x), minf(a.y, b.y), absf(a.x - b.x), absf(a.y - b.y)), float(window.get("sill", HouseKit.WINDOW_SILL))])
	return out


## The stair's footprint on both floors (see house_kit.gd: the point is the wall-side end of
## the first riser, the flight runs away from it, the banister side to the climber's left).
static func _stair_rect(stair: Dictionary) -> Rect2:
	var turn: float = {"+z": 0.0, "-z": PI, "+x": PI * 0.5, "-x": -PI * 0.5}.get(str(stair.get("dir", "+z")), 0.0)
	var frame := Transform3D(Basis(Vector3.UP, turn), Vector3(float(stair.x), 0.0, float(stair.z)))
	var lo := Vector2(INF, INF)
	var hi := -lo
	for corner: Vector3 in [Vector3(-0.15, 0, -0.95), Vector3(1.0, 0, -0.95), Vector3(-0.15, 0, 3.75), Vector3(1.0, 0, 3.75)]:
		var p := frame * corner
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	return Rect2(lo, hi - lo)


static func _floor_y(F: Dictionary, level: int, room: Rect2) -> float:
	if level == 1: return L1
	for rect: Rect2 in (F.c.layout as Dictionary).get("low", []):
		if rect.grow(0.05).has_point(room.get_center()): return 0.0
	return L0


static func _is_low(F: Dictionary, level: int, room: Rect2) -> bool:
	return level == 0 and is_zero_approx(_floor_y(F, level, room))


# ---- the household ---------------------------------------------------------------------------

static func _home(F: Dictionary, shop_house: bool) -> void:
	var c: Dictionary = F.c
	var index: int = F.index
	_genkan(F)
	var counters: Array = c.counters
	if not counters.is_empty(): _kitchen(F, counters[0])
	_wet_strip(F)
	var has_room := false
	for room: Dictionary in c.rooms:
		if int(room.floor) == 0 and not bool(room.get("small", false)) and str(room.get("use", "room")) == "room" and not (F.has("washroom") and (F.washroom as Rect2).is_equal_approx(room.rect)): has_room = true
	var bedrooms := 0
	var back_room := false
	for level: int in int(c.floors):
		for room: Dictionary in c.rooms:
			if int(room.floor) != level or bool(room.get("small", false)): continue
			var rect: Rect2 = room.rect
			var use := str(room.get("use", "bedroom" if level == 1 else "room"))
			var locked := str(room.door) == str(c.locked_room) and str(c.locked_room) != ""
			match use:
				"living":
					_dining(F, rect, level)
					if not has_room and not shop_house: _lounge(F, rect, level)
				"room":
					if F.has("washroom") and (F.washroom as Rect2).is_equal_approx(rect): continue
					# A shop-house keeps its stock in one back room; any other room is lived in.
					if shop_house and not back_room:
						_back_store(F, rect, level)
						back_room = true
					else: _lounge(F, rect, level)
				"washitsu":
					_washitsu(F, rect, level)
				"bedroom":
					_bedroom(F, rect, level, bedrooms, locked)
					bedrooms += 1
				"shop":
					_shop_floor(F, rect, level, "aid_post" if index == AID_POST else "stripped")


## A named business. Only the two that sell off the shelf are fitted out (a grocer, the
## convenience store); a restaurant keeps its own counter, which gets a container under it.
static func _business(F: Dictionary, what: String) -> void:
	var c: Dictionary = F.c
	if what in ["grocer", "convenience store"]:
		var shop_room: Dictionary = {}
		for room: Dictionary in c.rooms:
			if int(room.floor) == 0 and (str(room.get("use", "")) == "shop" or bool(room.get("glass_front", false))):
				shop_room = room
				break
		if not shop_room.is_empty():
			_shop_floor(F, shop_room.rect, 0, "konbini" if what == "convenience store" else "stripped")
		for room: Dictionary in c.rooms:
			if int(room.floor) != 0 or bool(room.get("small", false)) or room == shop_room: continue
			if str(room.get("use", "room")) in ["room", "living"]:
				_back_store(F, room.rect, 0)
				break
		return
	for counter: Dictionary in c.counters:
		var rect: Rect2 = counter.rect
		var to_wall: Vector2 = counter.to_wall
		var along_x := is_zero_approx(to_wall.x)
		var length := rect.size.x if along_x else rect.size.y
		var depth := rect.size.y if along_x else rect.size.x
		var o := _frame_at(rect.get_center() + to_wall * depth * 0.5, float(counter.floor), -to_wall, int(counter.level))
		_container(F, o, "restaurant_counter", -length * 0.5, length * 0.5, 0.1, 0.8, 0.6, 0.66)


# ---- frames and boxes --------------------------------------------------------------------------
# A piece is built in its own frame: x along the wall it stands against, y up from its floor,
# z out from the wall into the room. `b` may mirror x (a kitchen with the sink on the other
# end); `r` never does, and is what turns a lying prism.

static func _yaw(f: Vector2) -> float:
	if f.y > 0.5: return 0.0
	if f.y < -0.5: return PI
	return PI * 0.5 if f.x > 0.0 else -PI * 0.5


static func _frame_at(back: Vector2, floor_y: float, facing: Vector2, level: int, mirror: bool = false, yaw_extra: float = 0.0) -> Dictionary:
	var yaw := _yaw(facing) + yaw_extra
	var r := Basis(Vector3.UP, yaw)
	return {"at": Vector3(back.x, floor_y, back.y), "yaw": yaw, "r": r, "b": r * Basis.from_scale(Vector3(-1.0 if mirror else 1.0, 1.0, 1.0)), "level": level}


static func _free_frame(centre: Vector2, floor_y: float, yaw: float, level: int) -> Dictionary:
	var r := Basis(Vector3.UP, yaw)
	return {"at": Vector3(centre.x, floor_y, centre.y), "yaw": yaw, "r": r, "b": r, "level": level}


## A box from x0..x1, y0..y1, z0..z1 in the piece's frame.
static func _bx(F: Dictionary, o: Dictionary, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, colour: Color, solid: bool = false) -> void:
	var local := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	(F.c.blocks as Array).append([(o.at as Vector3) + (o.b as Basis) * local, Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0)), colour, solid, float(o.yaw)])


## An upright prism (or one lying along the piece's x or z) centred at `local`.
static func _drum(F: Dictionary, o: Dictionary, local: Vector3, radius: float, height: float, sides: int, colour: Color, lie: String = "") -> void:
	var centre: Vector3 = (o.at as Vector3) + (o.b as Basis) * local
	var turn := Basis.IDENTITY
	if lie == "x": turn = Basis(Vector3(0, 0, 1), PI * 0.5)
	elif lie == "z": turn = Basis(Vector3(1, 0, 0), PI * 0.5)
	(F.c.drums as Array).append([centre, radius, height, sides, colour, true, true, -1.0, (o.r as Basis) * turn])


## The plan rectangle a piece's x0..x1, z0..z1 covers.
static func _plan_rect(o: Dictionary, x0: float, x1: float, z0: float, z1: float) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for corner: Vector3 in [Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x0, 0, z1), Vector3(x1, 0, z1)]:
		var p: Vector3 = (o.at as Vector3) + (o.b as Basis) * corner
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	return Rect2(lo, hi - lo)


static func _occupy(F: Dictionary, level: int, rect: Rect2) -> void:
	(F.occ[level] as Array).append(rect)


## A searchable volume on a piece's face (x0..x1, y0..y1, z0..z1 in its frame).
static func _container(F: Dictionary, o: Dictionary, kind: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, lock: String = "none", extra: Array = []) -> Dictionary:
	var local := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var entry := {"kind": kind, "title": Rolls.title(kind), "floor": int(o.level),
		"at": (o.at as Vector3) + (o.b as Basis) * local, "size": Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0)),
		"yaw": float(o.yaw), "lock_tier": int(LootApi.LOCK_TIER_OF.get(lock, LootApi.TIER_NONE)),
		"job": str(Rolls.LOCK_JOB.get(kind, "lock")), "search": float(Rolls.SEARCH.get(kind, 1.0)), "items": [], "extra": extra}
	(F.cons as Array).append(entry)
	return entry


## Door and drawer fronts over a face: `cols` side by side, `rows` stacked, 3 mm apart, each
## with its handle. Real parts with real gaps; nothing is drawn on a surface.
static func _fronts(F: Dictionary, o: Dictionary, x0: float, x1: float, y0: float, y1: float, z: float, cols: int, rows: int, tone: Color, handle: String = "bar", thick: float = 0.018) -> void:
	var gap := 0.003
	var w := (x1 - x0) / float(cols)
	var h := (y1 - y0) / float(rows)
	for i: int in cols:
		for j: int in rows:
			var a := x0 + w * i + gap * 0.5
			var b := x0 + w * (i + 1) - gap * 0.5
			var lo := y0 + h * j + gap * 0.5
			var hi := y0 + h * (j + 1) - gap * 0.5
			_bx(F, o, a, b, lo, hi, z, z + thick, tone)
			var mid := (a + b) * 0.5
			match handle:
				"bar":
					var long := minf((b - a) * 0.55, 0.30)
					_bx(F, o, mid - long * 0.5, mid + long * 0.5, hi - 0.045, hi - 0.033, z + thick, z + thick + 0.02, HANDLE)
				"bar_low":
					var long := minf((b - a) * 0.55, 0.30)
					_bx(F, o, mid - long * 0.5, mid + long * 0.5, lo + 0.03, lo + 0.042, z + thick, z + thick + 0.02, HANDLE)
				"upright":
					# A door hung from its outer edge pulls from its inner one.
					var x := (b - 0.04) if (i % 2 == 0) else (a + 0.04)
					if cols == 1: x = b - 0.04
					elif i == cols - 1: x = a + 0.04
					var mid_y := clampf((lo + hi) * 0.5, lo + 0.15, 1.15)
					_bx(F, o, x - 0.007, x + 0.007, mid_y - 0.12, mid_y + 0.12, z + thick, z + thick + 0.022, HANDLE)
				"iron":
					_bx(F, o, mid - 0.04, mid + 0.04, (lo + hi) * 0.5 - 0.008, (lo + hi) * 0.5 + 0.008, z + thick, z + thick + 0.014, IRON)


# ---- finding room for a piece --------------------------------------------------------------

## Is the room's `side` edge (0 front, 1 right, 2 back, 3 left) a real wall over a0..a1?
static func _walled(F: Dictionary, level: int, side: int, room: Rect2, a0: float, a1: float) -> bool:
	var c: Dictionary = F.c
	var e: float = [room.position.y, room.end.x, room.end.y, room.position.x][side]
	var g := Dress._wall(c, ["front", "right", "back", "left"][side], level)
	var n: Vector2 = g.n
	if absf(e - (float(g.face) - (n.x + n.y) * T)) < 0.04: return true
	var along_x := side % 2 == 0
	var sgn := -1.0 if side == 0 or side == 3 else 1.0
	for part: Dictionary in c.partitions:
		if not (part.floors as Array).has(level): continue
		var a: Vector2 = part.a
		var b: Vector2 = part.b
		if along_x:
			if not is_equal_approx(a.y, b.y) or absf(a.y - (e + sgn * P)) > 0.03: continue
			if minf(a.x, b.x) <= a0 + 0.01 and maxf(a.x, b.x) >= a1 - 0.01: return true
		else:
			if not is_equal_approx(a.x, b.x) or absf(a.x - (e + sgn * P)) > 0.03: continue
			if minf(a.y, b.y) <= a0 + 0.01 and maxf(a.y, b.y) >= a1 - 0.01: return true
	return false


## Does a piece `tall` high over `rect` meet anything it must keep off? (`room` narrows the
## fixed lists to what is near that room, once per room: the way through a house is sampled
## every 0.3 m, so the unfiltered list is long and this is asked thousands of times.)
static func _blocked(F: Dictionary, level: int, rect: Rect2, tall: float, low_room: bool, room: Rect2 = Rect2()) -> bool:
	var near := _near(F, level, room)
	var inside := rect.grow(-0.01)
	for other: Rect2 in F.occ[level]:
		if inside.intersects(other): return true
	for other: Rect2 in near.keep:
		if rect.intersects(other): return true
	if level == 0 and not low_room:
		for other: Rect2 in near.low:
			if rect.intersects(other): return true
	for one: Array in near.win:
		if float(one[1]) < tall + 0.03 and rect.intersects(one[0]): return true
	return false


static func _near(F: Dictionary, level: int, room: Rect2) -> Dictionary:
	if room.size == Vector2.ZERO: return {"keep": F.keep[level], "low": F.low, "win": F.win[level]}
	if not F.has("near"): F["near"] = {}
	var key := "%d:%s" % [level, str(room)]
	if (F.near as Dictionary).has(key): return F.near[key]
	var area := room.grow(1.0)
	var made := {"keep": [], "low": [], "win": []}
	for other: Rect2 in F.keep[level]:
		if area.intersects(other): (made.keep as Array).append(other)
	for other: Rect2 in F.low:
		if area.intersects(other): (made.low as Array).append(other)
	for one: Array in F.win[level]:
		if area.intersects(one[0]): (made.win as Array).append(one)
	F.near[key] = made
	return made


## Somewhere against a wall of `room` for a piece `along` wide and `deep` deep and `tall` high,
## with `front` metres free in front of it to use it. {} when there is none.
static func _wall_spot(F: Dictionary, level: int, room: Rect2, along: float, deep: float, tall: float, front: float = 0.55, near: Vector2 = Vector2.INF) -> Dictionary:
	var low_room := _is_low(F, level, room)
	var found: Array = []
	# Every place along every wall, as one list (side, step) walked from a random start; the
	# first that fits is taken (or, with `near`, the nearest of all that fit).
	var counts: Array[int] = [0, 0, 0, 0]
	var total := 0
	for side: int in 4:
		var along_x := side % 2 == 0
		var length := room.size.x if along_x else room.size.y
		var across := room.size.y if along_x else room.size.x
		if along > length - 0.04 or deep + front > across - 0.02: continue
		counts[side] = int((length - along - 0.04) / 0.1) + 1
		total += counts[side]
	if total == 0: return {}
	var first := (F.dice as RandomNumberGenerator).randi_range(0, total - 1)
	for k: int in total:
		var flat := (first + k) % total
		var side := 0
		while flat >= counts[side]:
			flat -= counts[side]
			side += 1
		var along_x := side % 2 == 0
		if true:
			var s := flat
			var a := 0.02 + float(s) * 0.1
			var rect: Rect2
			var reach: Rect2
			match side:
				0:
					rect = Rect2(room.position.x + a, room.position.y, along, deep)
					reach = Rect2(rect.position.x, rect.end.y, along, front)
				1:
					rect = Rect2(room.end.x - deep, room.position.y + a, deep, along)
					reach = Rect2(rect.position.x - front, rect.position.y, front, along)
				2:
					rect = Rect2(room.position.x + a, room.end.y - deep, along, deep)
					reach = Rect2(rect.position.x, rect.position.y - front, along, front)
				_:
					rect = Rect2(room.position.x, room.position.y + a, deep, along)
					reach = Rect2(rect.end.x, rect.position.y, front, along)
			if _blocked(F, level, rect, tall, low_room, room): continue
			var crowded := false
			for other: Rect2 in F.occ[level]:
				if reach.grow(-0.02).intersects(other): crowded = true
			if crowded: continue
			var a0 := (rect.position.x if along_x else rect.position.y)
			if not _walled(F, level, side, room, a0, a0 + along): continue
			found.append([side, rect])
			if near == Vector2.INF: break
	if found.is_empty(): return {}
	var pick: Array = found[0]
	if near != Vector2.INF:
		var best := INF
		for one: Array in found:
			var d := (one[1] as Rect2).get_center().distance_to(near)
			if d < best:
				best = d
				pick = one
	var side: int = pick[0]
	var rect: Rect2 = pick[1]
	var facing: Vector2 = [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)][side]
	var back := rect.get_center() - facing * (deep * 0.5)
	return {"rect": rect, "side": side, "facing": facing, "back": back, "floor": _floor_y(F, level, room)}


## A free patch of floor `w` by `d` (plus `margin` all round) in a room, near its middle.
static func _floor_spot(F: Dictionary, level: int, room: Rect2, w: float, d: float, margin: float, tall: float) -> Rect2:
	var low_room := _is_low(F, level, room)
	var dice: RandomNumberGenerator = F.dice
	var aim := room.get_center() + Vector2(dice.randf_range(-0.3, 0.3), dice.randf_range(-0.3, 0.3))
	var inner := room.grow(-0.05)
	var step := 0.1
	var nx := int((room.size.x - w) / step)
	var nz := int((room.size.y - d) / step)
	if nx < 0 or nz < 0: return Rect2()
	# Rings outward from the cell nearest the aim: the first free one is (about) the nearest.
	var ai := clampi(roundi((aim.x - w * 0.5 - room.position.x - 0.05) / step), 0, nx)
	var aj := clampi(roundi((aim.y - d * 0.5 - room.position.y - 0.05) / step), 0, nz)
	for ring: int in maxi(nx, nz) + 1:
		for i: int in range(ai - ring, ai + ring + 1):
			if i < 0 or i > nx: continue
			for j: int in range(aj - ring, aj + ring + 1):
				if j < 0 or j > nz or (absi(i - ai) != ring and absi(j - aj) != ring): continue
				var rect := Rect2(room.position.x + 0.05 + i * step, room.position.y + 0.05 + j * step, w, d)
				if not inner.encloses(rect.grow(margin)): continue
				if _blocked(F, level, rect.grow(margin), tall, low_room, room): continue
				return rect
	return Rect2()


static func _pick(F: Dictionary, list: Array) -> Variant:
	return list[(F.dice as RandomNumberGenerator).randi_range(0, list.size() - 1)]


## The block Dress laid that a piece improves on: colour `colour`, height `tall`, inside `room`.
static func _find_block(F: Dictionary, room: Rect2, floor_y: float, colour: Color, tall: float) -> int:
	var blocks: Array = F.c.blocks
	for n: int in blocks.size():
		var entry: Array = blocks[n]
		var centre: Vector3 = entry[0]
		var extent: Vector3 = entry[1]
		if not (entry[2] as Color).is_equal_approx(colour) or absf(extent.y - tall) > 0.005: continue
		if absf(centre.y - extent.y * 0.5 - floor_y) > 0.02: continue
		if room.grow(0.02).has_point(Vector2(centre.x, centre.z)): return n
	return -1


## Which way a box standing flush against one of a room's edges faces, and its back's middle.
static func _facing_of(room: Rect2, rect: Rect2) -> Array:
	var long_x := rect.size.x >= rect.size.y
	if long_x:
		if absf(rect.position.y - room.position.y) < 0.05: return [Vector2(0, 1), Vector2(rect.get_center().x, rect.position.y), rect.size.x, rect.size.y]
		return [Vector2(0, -1), Vector2(rect.get_center().x, rect.end.y), rect.size.x, rect.size.y]
	if absf(rect.position.x - room.position.x) < 0.05: return [Vector2(1, 0), Vector2(rect.position.x, rect.get_center().y), rect.size.y, rect.size.x]
	return [Vector2(-1, 0), Vector2(rect.end.x, rect.get_center().y), rect.size.y, rect.size.x]


static func _block_rect(entry: Array) -> Rect2:
	var centre: Vector3 = entry[0]
	var extent: Vector3 = entry[1]
	return Rect2(centre.x - extent.x * 0.5, centre.z - extent.z * 0.5, extent.x, extent.z)


# ---- the genkan ----------------------------------------------------------------------------

static func _genkan(F: Dictionary) -> void:
	var c: Dictionary = F.c
	var layout: Dictionary = c.layout
	if not layout.has("genkan") or not bool((c.features as Dictionary).get("shoe_cupboard", false)): return
	var genkan: Rect2 = layout.genkan
	var found := _find_block(F, genkan.grow(0.4), 0.0, Dress.CABINET, 0.92)
	if found < 0: return
	var rect := _block_rect(c.blocks[found])
	var facing := Vector2(1, 0) if rect.get_center().x < genkan.get_center().x else Vector2(-1, 0)
	var back := Vector2(rect.position.x if facing.x > 0.0 else rect.end.x, rect.get_center().y)
	var o := _frame_at(back, 0.0, facing, 0)
	var long := rect.size.y
	var tone: Color = F.tone
	(c.blocks[found] as Array)[2] = tone.darkened(0.12)
	_fronts(F, o, -long * 0.5, long * 0.5, 0.07, 0.90, 0.35, 2, 1, tone, "upright")
	_bx(F, o, -long * 0.5 - 0.01, long * 0.5 + 0.01, 0.92, 0.945, -0.0, 0.375, _pick(F, WOODS))
	_container(F, o, "shoe_cupboard", -long * 0.5, long * 0.5, 0.07, 0.90, 0.35, 0.41)


# ---- the kitchen -----------------------------------------------------------------------------

static func _kitchen(F: Dictionary, counter: Dictionary) -> void:
	var c: Dictionary = F.c
	var dice: RandomNumberGenerator = F.dice
	var rect: Rect2 = counter.rect
	var to_wall: Vector2 = counter.to_wall
	var level := int(counter.level)
	var fy := float(counter.floor)
	var along_x := is_zero_approx(to_wall.x)
	var L := rect.size.x if along_x else rect.size.y
	var D := rect.size.y if along_x else rect.size.x
	var back := rect.get_center() + to_wall * D * 0.5
	var mirror := dice.randf() < 0.5
	var o := _frame_at(back, fy, -to_wall, level, mirror)
	var tone: Color = F.tone
	var carcass := tone.darkened(0.15)
	var first := int(counter.from)
	var start := (c.blocks as Array).size()
	var m := 0.05 if L < 2.1 else 0.10
	var sw := 0.70 if L < 2.1 else 0.80
	var xs0 := -L * 0.5 + m
	var xs1 := xs0 + sw
	var xh1 := L * 0.5 - m
	var xh0 := xh1 - 0.60
	var hx0 := xs0 + 0.06
	var hx1 := xs1 - 0.06
	var hz0 := 0.10
	var hz1 := 0.52
	# The three blocks Dress made come first, so they can go back where they were in the list.
	_bx(F, o, xs1, L * 0.5, 0.0, 0.82, 0.0, 0.60, carcass, true)                       # carcass
	_bx(F, o, hx1, L * 0.5 + 0.01, 0.82, 0.86, -0.01, 0.63, STAINLESS)                 # worktop
	_bx(F, o, -L * 0.5, xh0, 1.45, 2.05, 0.0, 0.33, carcass)                            # wall cupboard
	# The rest of the carcass: the end strip and under the sink, low enough for the basin.
	_bx(F, o, -L * 0.5, xs0, 0.0, 0.82, 0.0, 0.60, carcass, true)
	_bx(F, o, xs0, xs1, 0.0, 0.62, 0.0, 0.60, carcass, true)
	# The worktop round the sink's opening, and the basin pressed down into it.
	_bx(F, o, -L * 0.5 - 0.01, hx0, 0.82, 0.86, -0.01, 0.63, STAINLESS)
	_bx(F, o, hx0, hx1, 0.82, 0.86, hz1, 0.63, STAINLESS)
	_bx(F, o, hx0, hx1, 0.82, 0.86, -0.01, hz0, STAINLESS)
	_bx(F, o, hx0, hx1, 0.64, 0.66, hz0, hz1, SINK_STEEL)
	_bx(F, o, hx0 - 0.01, hx0, 0.64, 0.82, hz0, hz1, SINK_STEEL)
	_bx(F, o, hx1, hx1 + 0.01, 0.64, 0.82, hz0, hz1, SINK_STEEL)
	_bx(F, o, hx0, hx1, 0.64, 0.82, hz0 - 0.01, hz0, SINK_STEEL)
	_bx(F, o, hx0, hx1, 0.64, 0.82, hz1, hz1 + 0.01, SINK_STEEL)
	var hcx := (hx0 + hx1) * 0.5
	_drum(F, o, Vector3(hcx + 0.12, 0.6625, (hz0 + hz1) * 0.5), 0.045, 0.005, 10, DARK)
	# A single-lever mixer tap on the back of the sink.
	_drum(F, o, Vector3(hcx, 0.95, 0.05), 0.022, 0.18, 10, STAINLESS)
	_bx(F, o, hcx - 0.012, hcx + 0.012, 1.02, 1.045, 0.05, 0.25, STAINLESS)
	_bx(F, o, hcx - 0.01, hcx + 0.01, 1.04, 1.055, -0.01, 0.06, STAINLESS)
	# The gas hob: black glass top, two burners, the fish grill drawer under it with its knobs.
	_bx(F, o, xh0, xh1, 0.86, 0.868, 0.06, 0.56, BLACK_GLASS)
	for bx: float in [xh0 + 0.16, xh1 - 0.16]:
		_drum(F, o, Vector3(bx, 0.879, 0.30), 0.062, 0.022, 12, SINK_STEEL)
		_drum(F, o, Vector3(bx, 0.893, 0.30), 0.036, 0.008, 10, DARK)
	_bx(F, o, xh0, xh1, 0.69, 0.815, 0.60, 0.625, BLACK_GLASS)
	_bx(F, o, xh0 + 0.19, xh1 - 0.19, 0.785, 0.797, 0.625, 0.643, HANDLE)
	for kx: float in [xh0 + 0.06, xh1 - 0.06]:
		_bx(F, o, kx - 0.018, kx + 0.018, 0.735, 0.77, 0.625, 0.65, HANDLE)
	# Fronts: two doors under the sink, a stack of three drawers, a door under the grill, and
	# the filler at the end.
	_fronts(F, o, -L * 0.5, xs1, 0.10, 0.80, 0.60, 2, 1, tone)
	if xh0 - xs1 > 0.2: _fronts(F, o, xs1, xh0, 0.10, 0.80, 0.60, 1, 3, tone)
	_fronts(F, o, xh0, xh1, 0.10, 0.68, 0.60, 1, 1, tone)
	if m > 0.06: _bx(F, o, xh1 + 0.0015, L * 0.5, 0.10, 0.80, 0.60, 0.618, tone)
	# Wall cupboard doors (handles low, where a hand reaches up for them) and the range hood.
	var cup_w := xh0 + L * 0.5
	_fronts(F, o, -L * 0.5, xh0, 1.452, 2.048, 0.33, maxi(1, roundi(cup_w / 0.45)), 1, tone, "bar_low")
	var hood: Color = WHITE if dice.randf() < 0.6 else STAINLESS
	_bx(F, o, xh0, xh1, 1.56, 1.74, 0.0, 0.56, hood)
	_bx(F, o, xh0 + 0.03, xh1 - 0.03, 1.555, 1.56, 0.08, 0.50, SINK_STEEL)
	_bx(F, o, xh0, xh1, 1.74, 2.05, 0.0, 0.33, hood)
	# What stands on the worktop: a rice cooker, often a kettle.
	var free := xh0 - xs1
	if free > 0.3 and dice.randf() < 0.75:
		_drum(F, o, Vector3(xs1 + free * 0.5, 0.97, 0.30), 0.13, 0.22, 16, _pick(F, [WHITE, Color(0.22, 0.22, 0.23), Color(0.80, 0.76, 0.68)]))
	elif dice.randf() < 0.5:
		_drum(F, o, Vector3(xs1 + free * 0.5, 0.96, 0.22), 0.075, 0.20, 12, _pick(F, [WHITE, STAINLESS]))
	# Dress's three go back to their own places in the list.
	var made: Array = c.blocks
	for k: int in 3: made[first + k] = made[start + k]
	made.remove_at(start)
	made.remove_at(start)
	made.remove_at(start)
	_container(F, o, "under_sink", -L * 0.5, xs1, 0.10, 0.80, 0.62, 0.68)
	if xh0 - xs1 > 0.2: _container(F, o, "kitchen_drawers", xs1, xh0, 0.10, 0.80, 0.62, 0.68)
	_container(F, o, "wall_cupboard", -L * 0.5, xh0, 1.45, 2.05, 0.35, 0.41)
	# The fridge at the end of the run, the sink end first.
	var room := _room_of(F, level, rect.get_center())
	for end: float in [-1.0, 1.0]:
		var x := end * (L * 0.5 + 0.02 + 0.33)
		var at: Vector3 = (o.at as Vector3) + (o.b as Basis) * Vector3(x, 0.0, 0.0)
		var fo := _frame_at(Vector2(at.x, at.z), fy, -to_wall, level)
		var spot := _plan_rect(fo, -0.33, 0.33, 0.0, 0.68)
		if room.size != Vector2.ZERO and room.grow(0.005).encloses(spot) and not _blocked(F, level, spot, 1.8, false, room):
			_fridge(F, fo)
			_occupy(F, level, spot)
			return
	if room.size != Vector2.ZERO:
		var spot := _wall_spot(F, level, room, 0.66, 0.68, 1.8)
		if not spot.is_empty(): _fridge(F, _frame_at(spot.back, float(spot.floor), spot.facing, level))


static func _room_of(F: Dictionary, level: int, point: Vector2) -> Rect2:
	for room: Dictionary in F.c.rooms:
		if int(room.floor) == level and (room.rect as Rect2).grow(0.02).has_point(point): return room.rect
	return Rect2()


static func _fridge(F: Dictionary, o: Dictionary) -> void:
	var dice: RandomNumberGenerator = F.dice
	var h := 1.82 if dice.randf() < 0.6 else 1.62
	var w := 0.65
	var d := 0.66
	var tone: Color = _pick(F, FRIDGE_TONES)
	_bx(F, o, -w * 0.5 + 0.01, w * 0.5 - 0.01, 0.0, 0.035, 0.0, d - 0.08, DARK)
	_bx(F, o, -w * 0.5, w * 0.5, 0.035, h, 0.0, d - 0.04, tone, true)
	var split := h * 0.55
	var mid := h * 0.31
	_bx(F, o, -w * 0.5, -0.0015, split, h, d - 0.04, d, tone)
	_bx(F, o, 0.0015, w * 0.5, split, h, d - 0.04, d, tone)
	_bx(F, o, -w * 0.5, w * 0.5, mid, split - 0.004, d - 0.04, d, tone)
	_bx(F, o, -w * 0.5, w * 0.5, 0.04, mid - 0.004, d - 0.04, d, tone)
	var grip := tone.darkened(0.25)
	_bx(F, o, -0.045, -0.027, split + 0.12, split + 0.42, d, d + 0.022, grip)
	_bx(F, o, 0.027, 0.045, split + 0.12, split + 0.42, d, d + 0.022, grip)
	_bx(F, o, -0.16, 0.16, split - 0.06, split - 0.045, d, d + 0.02, grip)
	_bx(F, o, -0.16, 0.16, mid - 0.06, mid - 0.045, d, d + 0.02, grip)
	_container(F, o, "fridge", -w * 0.5, w * 0.5, 0.05, h - 0.05, d, d + 0.06)


# ---- dining, sitting -----------------------------------------------------------------------

static func _dining(F: Dictionary, room: Rect2, level: int) -> void:
	var dice: RandomNumberGenerator = F.dice
	var long_x := room.size.x >= room.size.y
	var W := 1.2 if dice.randf() < 0.6 else 1.05
	var D := 0.75
	var w := W if long_x else D
	var d := D if long_x else W
	var spot := _floor_spot(F, level, room, w, d, 0.5, 0.75)
	if spot.size == Vector2.ZERO: return
	var fy := _floor_y(F, level, room)
	var o := _free_frame(spot.get_center(), fy, 0.0 if long_x else PI * 0.5, level)
	var wood: Color = _pick(F, WOODS)
	_bx(F, o, -W * 0.5, W * 0.5, 0.685, 0.715, -D * 0.5, D * 0.5, wood, true)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var lx := sx * (W * 0.5 - 0.07)
			var lz := sz * (D * 0.5 - 0.07)
			_bx(F, o, lx - 0.022, lx + 0.022, 0.0, 0.685, lz - 0.022, lz + 0.022, wood.darkened(0.08))
	# Chairs, two or four, pushed back as they were left. (The table is marked as taken after
	# them: a chair is partly under it.)
	var places: Array = [[-W * 0.25, -1.0], [W * 0.25, 1.0]] if dice.randf() < 0.5 else [[-W * 0.25, -1.0], [W * 0.25, -1.0], [-W * 0.25, 1.0], [W * 0.25, 1.0]]
	for place: Array in places:
		var side := float(place[1])
		var out := dice.randf_range(0.08, 0.32)
		var local := Vector3(float(place[0]) + dice.randf_range(-0.05, 0.05), 0.0, side * (D * 0.5 - 0.12 + out))
		var at: Vector3 = (o.at as Vector3) + (o.b as Basis) * local
		var yaw := float(o.yaw) + (0.0 if side < 0.0 else PI) + dice.randf_range(-0.14, 0.14)
		var co := _free_frame(Vector2(at.x, at.z), fy, yaw, level)
		var seat := _plan_rect(co, -0.22, 0.22, -0.22, 0.22)
		if not room.grow(-0.02).encloses(seat) or _blocked(F, level, seat, 0.9, _is_low(F, level, room), room): continue
		_chair(F, co, wood)
		_occupy(F, level, seat)
	_occupy(F, level, spot)


## A dining chair facing its frame's +z: seat, four legs, two back posts and a back rail.
static func _chair(F: Dictionary, o: Dictionary, wood: Color) -> void:
	_bx(F, o, -0.21, 0.21, 0.42, 0.455, -0.21, 0.21, wood)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_bx(F, o, sx * 0.18 - 0.015, sx * 0.18 + 0.015, 0.0, 0.42, sz * 0.18 - 0.015, sz * 0.18 + 0.015, wood.darkened(0.08))
	for sx: float in [-1.0, 1.0]:
		_bx(F, o, sx * 0.18 - 0.015, sx * 0.18 + 0.015, 0.455, 0.88, -0.195, -0.165, wood.darkened(0.08))
	_bx(F, o, -0.165, 0.165, 0.68, 0.86, -0.19, -0.17, wood)


## A sitting room: a two-seat sofa, a TV board with its TV, a low table in front of the sofa.
static func _lounge(F: Dictionary, room: Rect2, level: int) -> void:
	var fabric: Color = _pick(F, FABRIC)
	var sofa := _wall_spot(F, level, room, 1.55, 0.82, 0.80, 1.0)
	if not sofa.is_empty():
		var o := _frame_at(sofa.back, float(sofa.floor), sofa.facing, level)
		_bx(F, o, -0.655, 0.655, 0.0, 0.30, 0.0, 0.80, fabric.darkened(0.1), true)
		_bx(F, o, -0.775, -0.655, 0.0, 0.62, 0.0, 0.80, fabric)
		_bx(F, o, 0.655, 0.775, 0.0, 0.62, 0.0, 0.80, fabric)
		_bx(F, o, -0.655, 0.655, 0.30, 0.80, 0.0, 0.20, fabric)
		_bx(F, o, -0.65, -0.004, 0.30, 0.43, 0.20, 0.79, fabric.lightened(0.04))
		_bx(F, o, 0.004, 0.65, 0.30, 0.43, 0.20, 0.79, fabric.lightened(0.04))
		_occupy(F, level, sofa.rect)
		# The low table, a step in front of it.
		var t := _plan_rect(o, -0.45, 0.45, 1.20, 1.70)
		if room.grow(-0.05).encloses(t) and not _blocked(F, level, t, 0.4, _is_low(F, level, room), room):
			var wood: Color = _pick(F, WOODS)
			_bx(F, o, -0.45, 0.45, 0.35, 0.38, 1.20, 1.70, wood)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [1.26, 1.64]:
					_bx(F, o, sx * 0.40 - 0.02, sx * 0.40 + 0.02, 0.0, 0.35, sz - 0.02, sz + 0.02, wood.darkened(0.1))
			_occupy(F, level, t)
	var tv := _wall_spot(F, level, room, 1.40, 0.40, 1.05, 0.9)
	if tv.is_empty(): return
	var o := _frame_at(tv.back, float(tv.floor), tv.facing, level)
	var board: Color = _pick(F, [F.tone, WOODS[2], WOODS[0], Color(0.15, 0.15, 0.16)])
	_bx(F, o, -0.70, 0.70, 0.0, 0.40, 0.0, 0.38, board.darkened(0.1), true)
	_fronts(F, o, -0.69, 0.69, 0.08, 0.32, 0.38, 2, 1, board, "none")
	_bx(F, o, -0.16, 0.16, 0.40, 0.415, 0.10, 0.30, DARK)
	_bx(F, o, -0.03, 0.03, 0.415, 0.50, 0.16, 0.20, DARK)
	_bx(F, o, -0.485, 0.485, 0.47, 1.04, 0.13, 0.165, SCREEN)
	_occupy(F, level, tv.rect)
	_container(F, o, "tv_cabinet", -0.69, 0.69, 0.06, 0.34, 0.38, 0.44)


# ---- the washitsu ----------------------------------------------------------------------------

static func _washitsu(F: Dictionary, room: Rect2, level: int) -> void:
	var c: Dictionary = F.c
	var fy := _floor_y(F, level, room)
	# The oshiire Dress made: its sliding panels, each with its sunken pull.
	var lower := _find_block(F, room, fy, Dress.FUSUMA, 1.8)
	if lower >= 0:
		var rect := _block_rect(c.blocks[lower])
		var way := _facing_of(room, rect)
		var o := _frame_at(way[1], fy, way[0], level)
		var w: float = way[2]
		var d: float = way[3]
		for band: Array in [[0.02, 1.79], [1.87, 2.37]]:
			_bx(F, o, -w * 0.5, 0.01, band[0], band[1], d, d + 0.012, Dress.FUSUMA)
			_bx(F, o, -0.01, w * 0.5, band[0], band[1], d + 0.012, d + 0.024, Dress.FUSUMA)
		var pull_y := 0.85
		_bx(F, o, -w * 0.5 + 0.09, -w * 0.5 + 0.14, pull_y - 0.03, pull_y + 0.03, d + 0.012, d + 0.016, IRON)
		_bx(F, o, w * 0.5 - 0.14, w * 0.5 - 0.09, pull_y - 0.03, pull_y + 0.03, d + 0.024, d + 0.028, IRON)
		_container(F, o, "oshiire", -w * 0.5, w * 0.5, 0.05, 1.78, d + 0.02, d + 0.08)
	# A tansu chest of paulownia.
	var spot := _wall_spot(F, level, room, 0.90, 0.42, 1.05, 0.6)
	if not spot.is_empty():
		var o := _frame_at(spot.back, fy, spot.facing, level)
		var wood := Color(0.76, 0.64, 0.48)
		_bx(F, o, -0.45, 0.45, 0.0, 1.05, 0.0, 0.40, wood.darkened(0.08), true)
		_fronts(F, o, -0.44, 0.44, 0.83, 1.03, 0.40, 2, 1, wood, "iron")
		_fronts(F, o, -0.44, 0.44, 0.06, 0.83, 0.40, 1, 3, wood, "none")
		for y: float in [0.19, 0.45, 0.70]:
			for x: float in [-0.22, 0.22]:
				_bx(F, o, x - 0.04, x + 0.04, y - 0.008, y + 0.008, 0.418, 0.432, IRON)
		_occupy(F, level, spot.rect)
		_container(F, o, "tansu", -0.45, 0.45, 0.06, 1.03, 0.42, 0.48)
	# The low round table, and cushions round it.
	var table := _floor_spot(F, level, room, 0.84, 0.84, 0.35, 0.35)
	if table.size == Vector2.ZERO: return
	var dice: RandomNumberGenerator = F.dice
	var o := _free_frame(table.get_center(), fy, dice.randf_range(0.0, PI * 0.5), level)
	var wood: Color = _pick(F, [WOODS[1], WOODS[2]])
	_drum(F, o, Vector3(0, 0.3125, 0), 0.42, 0.025, 20, wood)
	for k: int in 4:
		var a := PI * 0.25 + PI * 0.5 * k
		var p := Vector3(cos(a), 0, sin(a)) * 0.26
		_bx(F, o, p.x - 0.02, p.x + 0.02, 0.012, 0.30, p.z - 0.02, p.z + 0.02, wood.darkened(0.1))
	_occupy(F, level, table)
	var cloth: Color = _pick(F, ZABUTON)
	var seats := dice.randi_range(2, 3)
	for k: int in seats:
		var a := TAU * float(k) / float(seats) + dice.randf_range(-0.3, 0.3)
		var centre := Vector2(table.get_center().x + cos(a) * 0.62, table.get_center().y + sin(a) * 0.62)
		var so := _free_frame(centre, fy, a + dice.randf_range(-0.25, 0.25), level)
		var seat := _plan_rect(so, -0.28, 0.28, -0.30, 0.30)
		if not room.grow(-0.02).encloses(seat): continue
		_bx(F, so, -0.275, 0.275, 0.012, 0.07, -0.295, 0.295, cloth)


# ---- bedrooms ----------------------------------------------------------------------------------

static func _bedroom(F: Dictionary, room: Rect2, level: int, nth: int, locked: bool) -> void:
	var c: Dictionary = F.c
	var dice: RandomNumberGenerator = F.dice
	var fy := _floor_y(F, level, room)
	var tone: Color = _pick(F, [WHITE, DOOR_TONES[1], WOODS[0], WOODS[3]])
	# The wardrobe Dress made: doors, handles and a plinth.
	var found := _find_block(F, room, fy, Dress.CABINET, 2.3)
	if found >= 0:
		var rect := _block_rect(c.blocks[found])
		var way := _facing_of(room, rect)
		var o := _frame_at(way[1], fy, way[0], level)
		var w: float = way[2]
		var d: float = way[3]
		(c.blocks[found] as Array)[2] = tone.darkened(0.12)
		_fronts(F, o, -w * 0.5, w * 0.5, 0.07, 2.27, d, 3 if w >= 1.5 else 2, 1, tone, "upright")
		_container(F, o, "wardrobe", -w * 0.5, w * 0.5, 0.1, 2.2, d + 0.02, d + 0.08)
	# The hunter keeps his rifle locked in a safe, as the licence requires.
	if int(F.index) == HUNTER_HOUSE and nth == 0:
		var spot := _wall_spot(F, level, room, 0.44, 0.40, 1.5, 0.6)
		if not spot.is_empty():
			var o := _frame_at(spot.back, fy, spot.facing, level)
			_bx(F, o, -0.22, 0.22, 0.0, 1.48, 0.0, 0.38, SAFE, true)
			_bx(F, o, -0.205, 0.205, 0.03, 1.45, 0.38, 0.395, SAFE.lightened(0.05))
			_drum(F, o, Vector3(0.12, 0.95, 0.41), 0.045, 0.03, 12, HANDLE, "z")
			_bx(F, o, 0.08, 0.16, 1.10, 1.20, 0.395, 0.405, DARK)
			_occupy(F, level, spot.rect)
			_container(F, o, "gun_safe", -0.22, 0.22, 0.03, 1.45, 0.40, 0.46, "crowbar", [
				LootApi.item("weapon_hayate"), LootApi.item("ammo_762x51", 2)])
	# A bed, or a futon laid out on the floor.
	var bed_w := 1.0 if dice.randf() < 0.65 else 1.40
	if dice.randf() < 0.4 and level == 1:
		var spot := _wall_spot(F, level, room, 1.06, 2.10, 0.2, 0.3)
		if not spot.is_empty():
			var o := _frame_at(spot.back, fy, spot.facing, level)
			var sheet: Color = _pick(F, BEDDING)
			_bx(F, o, -0.50, 0.50, 0.0, 0.08, 0.08, 2.08, WHITE.darkened(0.04))
			var jx := dice.randf_range(-0.06, 0.06)
			_bx(F, o, -0.52 + jx, 0.52 + jx, 0.08, 0.15, 0.55, 2.05, sheet)
			_bx(F, o, -0.25, 0.25, 0.08, 0.17, 0.14, 0.44, sheet.lightened(0.1))
			_occupy(F, level, spot.rect)
	else:
		var spot := _wall_spot(F, level, room, bed_w + 0.06, 2.10, 0.82, 0.4)
		if not spot.is_empty():
			var o := _frame_at(spot.back, fy, spot.facing, level)
			var frame_tone: Color = _pick(F, WOODS)
			var sheet: Color = _pick(F, BEDDING)
			var hw := (bed_w + 0.06) * 0.5
			_bx(F, o, -hw, hw, 0.0, 0.80, 0.0, 0.05, frame_tone)
			_bx(F, o, -hw, hw, 0.0, 0.28, 0.05, 2.10, frame_tone.darkened(0.08), true)
			_bx(F, o, -hw + 0.03, hw - 0.03, 0.28, 0.48, 0.07, 2.07, WHITE)
			var jx := dice.randf_range(-0.04, 0.04)
			_bx(F, o, -hw + 0.02 + jx, hw - 0.02 + jx, 0.48, 0.55, 0.62, 2.04, sheet)
			_bx(F, o, -0.26, 0.26, 0.48, 0.58, 0.12, 0.46, sheet.lightened(0.12))
			_occupy(F, level, spot.rect)
	# A chest of drawers; in the police officer's locked room, his service pistol is in it.
	var chest := _wall_spot(F, level, room, 0.80, 0.45, 0.95, 0.6)
	if not chest.is_empty():
		var o := _frame_at(chest.back, fy, chest.facing, level)
		var wood: Color = _pick(F, WOODS)
		_bx(F, o, -0.40, 0.40, 0.0, 0.95, 0.0, 0.43, wood.darkened(0.08), true)
		_fronts(F, o, -0.39, 0.39, 0.06, 0.93, 0.43, 1, 4, wood, "bar")
		_occupy(F, level, chest.rect)
		var extra: Array = []
		if int(F.index) == POLICE_HOUSE and locked:
			extra = [LootApi.item("weapon_akane"), LootApi.item("ammo_9x19", 2), LootApi.item(LootApi.GLOVES_TACTICAL)]
		_container(F, o, "drawers", -0.40, 0.40, 0.06, 0.93, 0.45, 0.51, "none", extra)
	# Sometimes a desk with its chair.
	if dice.randf() < 0.35:
		var desk := _wall_spot(F, level, room, 0.90, 0.55, 0.74, 0.75)
		if not desk.is_empty():
			var o := _frame_at(desk.back, fy, desk.facing, level)
			var wood: Color = _pick(F, WOODS)
			_bx(F, o, -0.45, 0.45, 0.71, 0.74, 0.0, 0.55, wood, true)
			_bx(F, o, -0.45, -0.43, 0.0, 0.71, 0.0, 0.53, wood.darkened(0.08))
			_bx(F, o, 0.43, 0.45, 0.0, 0.71, 0.0, 0.53, wood.darkened(0.08))
			_bx(F, o, -0.43, 0.43, 0.30, 0.71, 0.0, 0.02, wood.darkened(0.08))
			_bx(F, o, -0.05, 0.40, 0.60, 0.70, 0.51, 0.53, wood)
			_bx(F, o, 0.13, 0.22, 0.64, 0.652, 0.53, 0.55, HANDLE)
			var at: Vector3 = (o.at as Vector3) + (o.b as Basis) * Vector3(dice.randf_range(-0.1, 0.1), 0, 0.62)
			var co := _free_frame(Vector2(at.x, at.z), fy, float(o.yaw) + PI + dice.randf_range(-0.3, 0.3), level)
			var seat := _plan_rect(co, -0.22, 0.22, -0.22, 0.22)
			if room.grow(-0.02).encloses(seat) and not _blocked(F, level, seat, 0.9, false, room): _chair(F, co, wood)
			_occupy(F, level, desk.rect)
			_container(F, o, "desk", -0.05, 0.40, 0.58, 0.71, 0.53, 0.59)


# ---- the wet strip: store room, toilet, washstand -------------------------------------------

static func _wet_strip(F: Dictionary) -> void:
	var c: Dictionary = F.c
	if not bool((c.features as Dictionary).get("wet", false)): return
	var host: Rect2 = Rect2()
	var host_use := ""
	var bath_door := Vector2.INF
	for door: Dictionary in c.doors:
		if str(door.name) == "bath": bath_door = Dress._door_point(c, door)
	for room: Dictionary in c.rooms:
		if int(room.floor) != 0 or bool(room.get("small", false)): continue
		if bath_door != Vector2.INF and (room.rect as Rect2).grow(0.2).has_point(bath_door):
			host = room.rect
			host_use = str(room.get("use", "room"))
	# A Japanese house washes in a small room of its own in front of the bath (datsuijo): the
	# washstand and the washing machine go there, never into the living room or a tatami room.
	# Where the bath opens off a living room, the medicine is kept in the toilet's wall cabinet.
	var washroom := host.size != Vector2.ZERO and host_use == "room" and host.get_area() <= 7.5
	if washroom: F["washroom"] = host
	for room: Dictionary in c.rooms:
		if int(room.floor) != 0: continue
		match str(room.get("use", "")):
			"store": _store(F, room.rect)
			"toilet": _toilet(F, room.rect, "toilet_cabinet" if washroom else "medicine_cabinet")
	if not washroom: return
	# The washstand with its mirror cabinet, beside the bath door, and the washing machine.
	var spot := _wall_spot(F, 0, host, 0.75, 0.52, 1.82, 0.6, bath_door)
	if not spot.is_empty():
		var o := _frame_at(spot.back, float(spot.floor), spot.facing, 0)
		var body := WHITE
		_bx(F, o, -0.375, 0.375, 0.0, 0.64, 0.0, 0.48, body.darkened(0.06), true)
		_bx(F, o, -0.375, -0.25, 0.76, 0.80, 0.0, 0.52, body)
		_bx(F, o, 0.25, 0.375, 0.76, 0.80, 0.0, 0.52, body)
		_bx(F, o, -0.25, 0.25, 0.76, 0.80, 0.0, 0.10, body)
		_bx(F, o, -0.25, 0.25, 0.76, 0.80, 0.40, 0.52, body)
		_bx(F, o, -0.25, 0.25, 0.64, 0.66, 0.10, 0.40, body)
		_bx(F, o, -0.26, -0.25, 0.64, 0.76, 0.10, 0.40, body)
		_bx(F, o, 0.25, 0.26, 0.64, 0.76, 0.10, 0.40, body)
		_bx(F, o, -0.25, 0.25, 0.64, 0.76, 0.09, 0.10, body)
		_bx(F, o, -0.25, 0.25, 0.64, 0.76, 0.40, 0.41, body)
		_fronts(F, o, -0.375, 0.375, 0.06, 0.74, 0.48, 2, 1, body, "upright")
		_drum(F, o, Vector3(0.0, 0.87, 0.05), 0.018, 0.14, 10, STAINLESS)
		_bx(F, o, -0.01, 0.01, 0.925, 0.945, 0.05, 0.19, STAINLESS)
		_bx(F, o, -0.375, 0.375, 0.98, 1.76, 0.0, 0.15, body)
		_bx(F, o, -0.37, -0.0015, 1.02, 1.72, 0.15, 0.162, MIRROR)
		_bx(F, o, 0.0015, 0.37, 1.02, 1.72, 0.15, 0.162, MIRROR)
		_bx(F, o, -0.375, 0.375, 1.76, 1.82, 0.0, 0.16, WHITE.lightened(0.05))
		_occupy(F, 0, spot.rect)
		_container(F, o, "mirror_cabinet", -0.375, 0.375, 1.0, 1.74, 0.16, 0.22)
		_container(F, o, "vanity", -0.375, 0.375, 0.06, 0.74, 0.50, 0.56)
	var washer := _wall_spot(F, 0, host, 0.64, 0.64, 1.0, 0.6, bath_door)
	if not washer.is_empty():
		var o := _frame_at(washer.back, float(washer.floor), washer.facing, 0)
		_bx(F, o, -0.32, 0.32, 0.0, 0.05, 0.0, 0.64, Color(0.78, 0.78, 0.76))
		_bx(F, o, -0.29, 0.29, 0.05, 0.93, 0.03, 0.60, WHITE, true)
		_bx(F, o, -0.29, 0.29, 0.93, 1.00, 0.03, 0.15, WHITE.darkened(0.05))
		_bx(F, o, -0.27, 0.27, 0.93, 0.95, 0.17, 0.58, Color(0.74, 0.78, 0.80))
		_occupy(F, 0, washer.rect)


static func _store(F: Dictionary, room: Rect2) -> void:
	var c: Dictionary = F.c
	var lower := -1
	var blocks: Array = c.blocks
	for n: int in blocks.size():
		var entry: Array = blocks[n]
		var centre: Vector3 = entry[0]
		if (entry[2] as Color).is_equal_approx(Dress.CABINET) and absf((entry[1] as Vector3).y - 0.04) < 0.002 and room.grow(0.02).has_point(Vector2(centre.x, centre.z)):
			lower = n
			break
	if lower < 0: return
	var rect := _block_rect(blocks[lower])
	var way := _facing_of(room, rect)
	# The shelves stand 3 cm off the wall: the frame's back is the wall itself.
	var facing: Vector2 = way[0]
	var back: Vector2 = way[1] - facing * 0.03
	var o := _frame_at(back, L0, facing, 0)
	var w: float = way[2]
	var z0 := 0.03
	var z1 := 0.03 + float(way[3])
	for x: float in [-w * 0.5 + 0.015, w * 0.5 - 0.015]:
		for z: float in [z0 + 0.015, z1 - 0.015]:
			_bx(F, o, x - 0.015, x + 0.015, 0.0, 1.42, z - 0.015, z + 0.015, SHELF_STEEL)
	_bx(F, o, -w * 0.5, w * 0.5, 0.10, 0.12, z0, z1, Dress.CABINET)
	var dice: RandomNumberGenerator = F.dice
	# A steel toolbox on the bottom shelf, a carton and a lidded case above.
	var tx := dice.randf_range(-w * 0.5 + 0.25, w * 0.5 - 0.25) if w > 0.6 else 0.0
	_bx(F, o, tx - 0.21, tx + 0.21, 0.12, 0.31, z0 + 0.06, z0 + 0.28, TOOLBOX_RED)
	_bx(F, o, tx - 0.10, tx + 0.10, 0.31, 0.33, z0 + 0.16, z0 + 0.18, DARK)
	var bx := dice.randf_range(-w * 0.5 + 0.2, w * 0.5 - 0.2) if w > 0.5 else 0.0
	# (Dress's shelves are at L0 + 0.75..0.79 and L0 + 1.35..1.39; this frame stands at L0.)
	_bx(F, o, bx - 0.18, bx + 0.18, 1.39, 1.63, z0 + 0.04, z0 + 0.36, _pick(F, CARDBOARD))
	var cx := clampf(-bx, -w * 0.5 + 0.21, w * 0.5 - 0.21)
	_bx(F, o, cx - 0.2, cx + 0.2, 0.79, 1.03, z0 + 0.03, z0 + 0.37, Color(0.86, 0.86, 0.84))
	# The shelves' aim volume starts above the bottom shelf: that one is the toolbox's.
	_container(F, o, "shelves", -w * 0.5, w * 0.5, 0.34, 1.42, z1, z1 + 0.06)
	# The toolbox's aim volume reaches 2 cm past the shelves' own, so aiming at the box picks the
	# box and not the shelving round it (the integration probe found it could never be picked).
	_container(F, o, "toolbox", tx - 0.21, tx + 0.21, 0.12, 0.31, z0 + 0.28, maxf(z0 + 0.34, z1 + 0.08))


static func _toilet(F: Dictionary, room: Rect2, kind: String) -> void:
	var cistern := _find_block(F, room, L0, Dress.SANITARY, 0.80)
	var bowl := _find_block(F, room, L0, Dress.SANITARY, 0.40)
	if cistern < 0 or bowl < 0: return
	var a: Vector3 = (F.c.blocks[cistern] as Array)[0]
	var b: Vector3 = (F.c.blocks[bowl] as Array)[0]
	var way := Vector2(a.x - b.x, a.z - b.z)
	var to_wall := Vector2(signf(way.x), 0) if absf(way.x) > absf(way.y) else Vector2(0, signf(way.y))
	var extent: Vector3 = (F.c.blocks[cistern] as Array)[1]
	var half := absf(extent.dot(Vector3(to_wall.x, 0, to_wall.y))) * 0.5
	var back := Vector2(a.x, a.z) + to_wall * (half + 0.03)
	var o := _frame_at(back, L0, -to_wall, 0)
	_bx(F, o, -0.21, 0.21, 1.45, 1.75, 0.0, 0.16, WHITE.darkened(0.04))
	_bx(F, o, -0.205, 0.205, 1.455, 1.745, 0.16, 0.175, WHITE)
	_bx(F, o, 0.15, 0.17, 1.50, 1.56, 0.175, 0.19, HANDLE)
	_container(F, o, kind, -0.21, 0.21, 1.45, 1.75, 0.18, 0.24)


# ---- shops -------------------------------------------------------------------------------------

## A shop floor: "stripped" (looted weeks ago), "konbini" (the same with its open drinks
## chiller), "aid_post" (the evacuation aid post that was left behind).
static func _shop_floor(F: Dictionary, room: Rect2, level: int, mode: String) -> void:
	var dice: RandomNumberGenerator = F.dice
	var fy := _floor_y(F, level, room)
	var front_door := Dress._door_point(F.c, (F.c.doors as Array)[0])
	if mode == "aid_post":
		_aid_post(F, room, level, fy)
		return
	if mode == "konbini":
		var chill := _wall_spot(F, level, room, 1.8, 0.75, 2.0, 0.9)
		if not chill.is_empty():
			var o := _frame_at(chill.back, fy, chill.facing, level)
			_bx(F, o, -0.90, 0.90, 0.0, 0.22, 0.0, 0.75, DARK, true)
			_bx(F, o, -0.90, 0.90, 0.22, 2.0, 0.0, 0.05, Color(0.20, 0.21, 0.22), true)
			_bx(F, o, -0.90, -0.87, 0.22, 2.0, 0.0, 0.70, WHITE)
			_bx(F, o, 0.87, 0.90, 0.22, 2.0, 0.0, 0.70, WHITE)
			_bx(F, o, -0.90, 0.90, 1.86, 2.0, 0.05, 0.72, WHITE, true)
			for y: float in [0.62, 0.98, 1.34]:
				_bx(F, o, -0.87, 0.87, y, y + 0.02, 0.05, 0.55 - (y - 0.62) * 0.12, SHELF_STEEL)
			_occupy(F, level, chill.rect)
			_container(F, o, "cold_case", -0.88, 0.88, 0.24, 1.84, 0.70, 0.78)
	# The counter, by the front door.
	var desk := _wall_spot(F, level, room, 1.20, 0.58, 0.95, 0.8, front_door)
	if not desk.is_empty():
		var o := _frame_at(desk.back, fy, desk.facing, level)
		_bx(F, o, -0.60, 0.60, 0.0, 0.90, 0.0, 0.55, Color(0.70, 0.68, 0.64), true)
		_bx(F, o, -0.62, 0.62, 0.90, 0.94, 0.0, 0.60, Color(0.32, 0.30, 0.28))
		_bx(F, o, -0.40, -0.10, 0.94, 1.05, 0.10, 0.38, DARK)
		_bx(F, o, -0.36, -0.14, 1.05, 1.17, 0.12, 0.14, SCREEN)
		_occupy(F, level, desk.rect)
		_container(F, o, "shop_counter", -0.60, 0.60, 0.05, 0.88, 0.55, 0.61)
	# Wall shelving in runs, nearly empty: what was left is what nobody wanted.
	for run: int in 2:
		var units := 3
		var spot: Dictionary = {}
		while units > 0:
			spot = _wall_spot(F, level, room, 0.9 * units, 0.45, 1.5, 0.8)
			if not spot.is_empty(): break
			units -= 1
		if spot.is_empty(): break
		var o := _frame_at(spot.back, fy, spot.facing, level)
		for u: int in units:
			var x0 := -0.45 * units + 0.9 * u
			_gondola(F, o, x0, x0 + 0.9, dice)
		_occupy(F, level, spot.rect)
		_container(F, o, "shop_shelves", -0.45 * units, 0.45 * units, 0.1, 1.5, 0.45, 0.51)
	# One unit knocked over, its last stock spilled; torn cardboard on the floor.
	if dice.randf() < 0.75:
		var lie := _floor_spot(F, level, room, 0.95, 0.95, 0.25, 0.5)
		if lie.size != Vector2.ZERO:
			var o := _free_frame(lie.get_center(), fy, dice.randf_range(-PI, PI), level)
			var tone := SHELF_STEEL
			_bx(F, o, -0.45, 0.45, 0.43, 0.45, -0.75, 0.75, tone)
			_bx(F, o, -0.45, -0.43, 0.0, 0.45, -0.75, 0.75, tone)
			_bx(F, o, 0.43, 0.45, 0.0, 0.45, -0.75, 0.75, tone)
			_bx(F, o, -0.45, 0.45, 0.0, 0.45, -0.85, -0.75, tone.darkened(0.2))
			for k: int in dice.randi_range(3, 6):
				var p := Vector3(dice.randf_range(-0.7, 0.7), 0.0, dice.randf_range(0.8, 1.3))
				var where := Vector2((o.at as Vector3).x, (o.at as Vector3).z) + Vector2(p.x, p.z).rotated(-float(o.yaw))
				var lo := _free_frame(where, fy, dice.randf_range(-PI, PI), level)
				if not room.grow(-0.15).has_point(where): continue
				if dice.randf() < 0.5:
					_drum(F, lo, Vector3(0, 0.034, 0), 0.034, 0.11, 10, _pick(F, PACKETS), "x")
				else:
					var s := Vector3(dice.randf_range(0.08, 0.16), dice.randf_range(0.03, 0.06), dice.randf_range(0.10, 0.20))
					_bx(F, lo, -s.x * 0.5, s.x * 0.5, 0.0, s.y, -s.z * 0.5, s.z * 0.5, _pick(F, PACKETS))
			_occupy(F, level, _plan_rect(o, -0.45, 0.45, -0.85, 0.75))
	for k: int in dice.randi_range(3, 5):
		var piece := _floor_spot(F, level, room, 0.4, 0.4, 0.0, 0.0)
		if piece.size == Vector2.ZERO: break
		var o := _free_frame(piece.get_center() + Vector2(dice.randf_range(-0.6, 0.6), dice.randf_range(-0.6, 0.6)), fy, dice.randf_range(-PI, PI), level)
		var a := dice.randf_range(0.28, 0.6)
		var b := dice.randf_range(0.22, 0.45)
		if room.grow(-0.05).encloses(_plan_rect(o, -a * 0.5, a * 0.5, -b * 0.5, b * 0.5)):
			_bx(F, o, -a * 0.5, a * 0.5, 0.0, 0.004 + 0.003 * k, -b * 0.5, b * 0.5, _pick(F, CARDBOARD))


## One wall-shelving unit, x0..x1 along the run: plinth, back, ends, three shelves; a few
## leftovers on it at odd places.
static func _gondola(F: Dictionary, o: Dictionary, x0: float, x1: float, dice: RandomNumberGenerator) -> void:
	_bx(F, o, x0, x1, 0.0, 0.10, 0.0, 0.45, Color(0.30, 0.31, 0.32), true)
	_bx(F, o, x0, x1, 0.10, 1.50, 0.0, 0.02, SHELF_STEEL, true)
	_bx(F, o, x0, x0 + 0.02, 0.10, 1.50, 0.02, 0.45, SHELF_STEEL)
	_bx(F, o, x1 - 0.02, x1, 0.10, 1.50, 0.02, 0.45, SHELF_STEEL)
	for y: float in [0.45, 0.80, 1.15]:
		_bx(F, o, x0 + 0.02, x1 - 0.02, y, y + 0.02, 0.02, 0.41, SHELF_STEEL)
	for k: int in dice.randi_range(0, 2):
		var y: float = [0.10, 0.47, 0.82, 1.17][dice.randi_range(0, 3)]
		var x := dice.randf_range(x0 + 0.12, x1 - 0.12)
		var z := dice.randf_range(0.10, 0.34)
		var s := Vector3(dice.randf_range(0.06, 0.14), dice.randf_range(0.05, 0.16), dice.randf_range(0.05, 0.12))
		_bx(F, o, x - s.x * 0.5, x + s.x * 0.5, y, y + s.y, z - s.z * 0.5, z + s.z * 0.5, _pick(F, PACKETS))


## The back room of a shop: a steel rack with cartons, a stack of stock cartons, a staff
## locker that is locked (the crowbar opens it).
static func _back_store(F: Dictionary, room: Rect2, level: int) -> void:
	var dice: RandomNumberGenerator = F.dice
	var fy := _floor_y(F, level, room)
	var rack := _wall_spot(F, level, room, 1.20, 0.45, 1.8, 0.7)
	if not rack.is_empty():
		var o := _frame_at(rack.back, fy, rack.facing, level)
		for x: float in [-0.585, 0.585]:
			for z: float in [0.015, 0.435]:
				_bx(F, o, x - 0.015, x + 0.015, 0.0, 1.80, z - 0.015, z + 0.015, RACK_STEEL)
		for y: float in [0.10, 0.70, 1.25, 1.76]:
			_bx(F, o, -0.57, 0.57, y, y + 0.025, 0.0, 0.45, SHELF_STEEL)
		for y: float in [0.125, 0.725, 1.275]:
			var x := -0.55
			while x < 0.40:
				var w := dice.randf_range(0.26, 0.42)
				if x + w > 0.55: break
				if dice.randf() < 0.65:
					var h := dice.randf_range(0.18, 0.36)
					_bx(F, o, x, x + w, y, y + minf(h, 0.5), 0.04, dice.randf_range(0.30, 0.42), _pick(F, CARDBOARD))
				x += w + dice.randf_range(0.02, 0.10)
		_occupy(F, level, rack.rect)
		_container(F, o, "rack", -0.585, 0.585, 0.1, 1.78, 0.45, 0.51)
	var stack := _wall_spot(F, level, room, 0.60, 0.45, 1.0, 0.6)
	if not stack.is_empty():
		var o := _frame_at(stack.back, fy, stack.facing, level)
		var y := 0.0
		for k: int in dice.randi_range(2, 3):
			var h := dice.randf_range(0.26, 0.36)
			var sx := dice.randf_range(-0.03, 0.03)
			_bx(F, o, -0.28 + sx, 0.28 + sx, y, y + h, 0.02, 0.43, _pick(F, CARDBOARD), k == 0)
			y += h
		_occupy(F, level, stack.rect)
		_container(F, o, "cartons", -0.30, 0.30, 0.0, y, 0.43, 0.49)
	var locker := _wall_spot(F, level, room, 0.90, 0.50, 1.8, 0.7)
	if not locker.is_empty():
		var o := _frame_at(locker.back, fy, locker.facing, level)
		_bx(F, o, -0.45, 0.45, 0.0, 1.80, 0.0, 0.50, LOCKER.darkened(0.08), true)
		_fronts(F, o, -0.445, 0.445, 0.06, 1.78, 0.50, 2, 1, LOCKER, "upright", 0.012)
		_occupy(F, level, locker.rect)
		_container(F, o, "staff_locker", -0.45, 0.45, 0.06, 1.78, 0.51, 0.57, "crowbar")


## The aid post: folding tables, cases on them and on the floor, a stretcher, the rifle case.
static func _aid_post(F: Dictionary, room: Rect2, level: int, fy: float) -> void:
	var dice: RandomNumberGenerator = F.dice
	var tables := 0
	for k: int in 2:
		var spot := _wall_spot(F, level, room, 1.80, 0.60, 0.75, 0.8)
		if spot.is_empty(): break
		var o := _frame_at(spot.back, fy, spot.facing, level)
		_bx(F, o, -0.90, 0.90, 0.70, 0.73, 0.0, 0.60, Color(0.85, 0.84, 0.80), true)
		for x: float in [-0.82, 0.82]:
			for z: float in [0.06, 0.54]:
				_bx(F, o, x - 0.014, x + 0.014, 0.0, 0.70, z - 0.014, z + 0.014, SHELF_STEEL)
		_occupy(F, level, spot.rect)
		if tables == 0:
			_bx(F, o, -0.80, -0.30, 0.73, 0.98, 0.10, 0.45, OLIVE)
			_bx(F, o, -0.80, -0.30, 0.98, 1.00, 0.10, 0.45, OLIVE.darkened(0.15))
			_container(F, o, "medical_case", -0.80, -0.30, 0.73, 1.0, 0.45, 0.51)
			_bx(F, o, -0.10, 0.88, 0.73, 0.84, 0.12, 0.44, Color(0.15, 0.16, 0.15))
			_container(F, o, "rifle_case", -0.10, 0.88, 0.73, 0.84, 0.44, 0.50, "none", [LootApi.item("weapon_raiden_r56")])
		else:
			_bx(F, o, 0.20, 0.70, 0.73, 0.98, 0.10, 0.45, OLIVE)
			_container(F, o, "medical_case", 0.20, 0.70, 0.73, 0.98, 0.45, 0.51, "none", [LootApi.item(LootApi.GLOVES_TACTICAL)])
		tables += 1
	# The ammunition case on the floor, by the first table.
	var box := _wall_spot(F, level, room, 0.40, 0.25, 0.25, 0.5)
	if not box.is_empty():
		var o := _frame_at(box.back, fy, box.facing, level)
		_bx(F, o, -0.15, 0.15, 0.0, 0.17, 0.02, 0.20, OLIVE.darkened(0.1))
		_bx(F, o, -0.05, 0.05, 0.17, 0.19, 0.10, 0.12, DARK)
		_occupy(F, level, box.rect)
		_container(F, o, "ammo_case", -0.15, 0.15, 0.0, 0.19, 0.20, 0.26, "none", [LootApi.item("ammo_556x45", 2), LootApi.item("ammo_9x19", 1)])
	# A folded-out stretcher left on the floor.
	var lie := _floor_spot(F, level, room, 0.6, 2.1, 0.2, 0.2)
	if lie.size != Vector2.ZERO:
		var o := _free_frame(lie.get_center(), fy, dice.randf_range(-0.2, 0.2), level)
		for x: float in [-0.27, 0.27]:
			_drum(F, o, Vector3(x, 0.10, 0), 0.016, 2.1, 8, SHELF_STEEL, "z")
		_bx(F, o, -0.26, 0.26, 0.095, 0.105, -0.9, 0.9, CANVAS)
		for z: float in [-0.75, 0.75]:
			for x: float in [-0.27, 0.27]:
				_bx(F, o, x - 0.01, x + 0.01, 0.0, 0.09, z - 0.01, z + 0.01, SHELF_STEEL)
		_occupy(F, level, lie)


# ---- what is in the containers -----------------------------------------------------------------

static func _fill(F: Dictionary) -> void:
	var index: int = F.index
	var cons: Array = F.cons
	var by_kind := {}
	for n: int in cons.size():
		var entry: Dictionary = cons[n]
		entry["slot"] = "c%d" % n
		var dice := LootApi.dice_for(LootApi.key_for(index, str(entry.slot)))
		var items: Array = Rolls.roll(str(entry.kind), dice)
		for one: Dictionary in entry.extra: items.append(_fixed(one))
		entry["items"] = items
		entry.erase("extra")
		if not by_kind.has(entry.kind): by_kind[entry.kind] = []
		(by_kind[entry.kind] as Array).append(entry)
	if cons.is_empty(): return
	var house := LootApi.dice_for(LootApi.key_for(index, "household"))
	# Gloves, by household, in the place that household would keep them.
	for glove: String in Rolls.GLOVES_IN:
		var rule: Array = Rolls.GLOVES_IN[glove]
		if house.randf() >= float(rule[0]): continue
		_give(by_kind, rule[1], LootApi.item(glove))
	# The emergency kit: a box at home, never a travel bag.
	if house.randf() < Rolls.KIT_CHANCE:
		var kit: Array = [LootApi.item("hardtack", house.randi_range(1, 2)), LootApi.item("bottled_water_closed", house.randi_range(1, 2)), LootApi.item("bandage")]
		if house.randf() < 0.5: kit.append(LootApi.item("torch"))
		for one: Dictionary in kit: _give(by_kind, Rolls.KIT_IN, one)
	if CROWBAR_HOUSES.has(index):
		_give(by_kind, ["shelves", "shoe_cupboard"], LootApi.item(LootApi.CROWBAR, 1, house.randf_range(0.55, 0.95)))
	# The crowbar repair kit: rarer than the crowbar, kept with the tools.
	if house.randf() < Rolls.REPAIR_KIT_CHANCE: _give(by_kind, Rolls.REPAIR_KIT_IN, LootApi.item(LootApi.CROWBAR_REPAIR_KIT))
	# Ammunition: the hunter's separate box, the police officer's spare box, and in an ordinary
	# home a hunting licence's left-behind box or a box dropped by an evacuation escort.
	var c: Dictionary = F.c
	var home := not c.has("business") and str(c.kind) != "shop"
	var licence := house.randf() < Rolls.LICENCE_HOME_CHANCE
	var dropped := house.randf() < Rolls.DROPPED_AMMO_CHANCE
	var dropped_id: String = Rolls.DROPPED_AMMO[house.randi_range(0, Rolls.DROPPED_AMMO.size() - 1)]
	if index == HUNTER_HOUSE: _give(by_kind, Rolls.LICENCE_AMMO_IN, LootApi.item("ammo_762x51", 2))
	elif index == POLICE_HOUSE: _give(by_kind, ["desk", "tansu", "wardrobe", "shoe_cupboard"], LootApi.item("ammo_9x19", 1))
	elif home and licence: _give(by_kind, Rolls.LICENCE_AMMO_IN, LootApi.item("ammo_762x51", house.randi_range(1, 2)))
	elif home and dropped: _give(by_kind, Rolls.DROPPED_AMMO_IN, LootApi.item(dropped_id, 1))
	# Some homes were picked over before the player came: one thing left, or none.
	var special := CROWBAR_HOUSES.has(index) or index in [HUNTER_HOUSE, POLICE_HOUSE, AID_POST]
	if home and not special and house.randf() < Rolls.BARE_CHANCE:
		var all: Array = []
		for entry: Dictionary in cons:
			entry["bare"] = true
			for one: Dictionary in entry.items: all.append([entry, one])
		var keep: Array = all[house.randi_range(0, all.size() - 1)] if not all.is_empty() else []
		for entry: Dictionary in cons:
			entry["items"] = [keep[1]] if not keep.is_empty() and is_same(keep[0], entry) else []


static func _give(by_kind: Dictionary, kinds: Array, one: Dictionary) -> bool:
	for kind: String in kinds:
		if by_kind.has(kind):
			((by_kind[kind] as Array)[0].items as Array).append(_fixed(one))
			return true
	return false


## A thing placed by rule rather than by its container's table (a crowbar, a gun, the
## household's gloves or emergency box): a refill after a respawn puts it back as it was.
static func _fixed(one: Dictionary) -> Dictionary:
	(one["data"] as Dictionary)["fixed"] = true
	return one
