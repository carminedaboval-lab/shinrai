extends SceneTree
## Checks the loot slice's part A (scripts/loot/furnish/): the furniture and containers in the
## houses and shops within 200 m of the spawn. Headless, about two minutes:
##   godot --headless --path . --script res://tests/probe_loot_furnish.gd
##
## Every slice house is planned twice, without and with its furniture, so what part A added is
## known exactly (and nothing outside the slice may change). Then:
##   - every added piece stands inside a room, between its floor and ceiling, and is held up by
##     the floor, a wall or another piece (a flood fill: nothing floats);
##   - no added piece stands in a door's swing or on the stair;
##   - every container is inside a room of its own floor, and holds only what belongs there:
##     no food or water outside kitchens, shops and the household emergency kit;
##   - the fixed counts: 4 crowbars, none within 40 m of the spawn; no heavy bar and no lock a crowbar cannot open; fewer repair kits than crowbars; about 5 finds of rounds for each gun found; one
##     each of the three guns; 2 pairs of tactical gloves;
##   - homes hold about 3 to 5 items each, shops 0 to 2 off the shop floor;
##   - a house far outside the slice is exactly as it was;
##   - the far-off look and the full house of a furnished house are the same picture;
##   - what part A adds to a look house, in triangles (the 520-house ring's budget);
##   - a container hung on a full house can be aimed at, searched, locked against a player
##     without a crowbar, and remembers what was taken after its house is freed and rebuilt.
## Prints LOOT_FURNISH lines and a summary; exits 1 on any failure.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const HouseRules := preload("res://scripts/map1/map1_house_rules.gd")
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")
const Furnish := preload("res://scripts/loot/furnish/map1_house_furnish.gd")
const LootApi := preload("res://scripts/loot/loot_api.gd")
const Rolls := preload("res://scripts/loot/furnish/loot_rolls.gd")
const TriangleMatch := preload("res://tests/triangle_match.gd")

const KITCHEN_KINDS: Array[String] = ["fridge", "wall_cupboard", "under_sink", "kitchen_drawers", "shop_shelves", "shop_counter", "cartons", "rack", "staff_locker", "cold_case", "restaurant_counter"]

var map: Node3D
var world: Node3D
var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("LOOT_FURNISH %s  %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	map = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	root.add_child(map)
	world = map.world
	for i: int in 3: await process_frame
	var slice: Array[int] = []
	for index: int in world.candidates:
		var at: Vector3 = world.centre_of(index)
		if LootApi.in_slice(at.x, at.z, index): slice.append(index)
	print("LOOT_FURNISH %d candidate buildings in the slice" % slice.size())

	var counts := {}
	var kinds := {}
	var floating: Array[String] = []
	var in_door: Array[String] = []
	var on_stair: Array[String] = []
	var outside: Array[String] = []
	var bad_place: Array[String] = []
	var bad_food: Array[String] = []
	var crowbar_near: Array[String] = []
	var home_items: Array[int] = []
	var bare_homes := 0
	var ammo_finds := 0
	var gun_finds := 0
	var heavy_locks: Array[String] = []
	var shop_floor_items: Array[int] = []
	var added_blocks := 0
	var added_drums := 0
	var furnished := 0
	var look_plain := 0
	var look_full := 0
	var plan_usec_plain := 0
	var plan_usec_full := 0
	var listing: Array[String] = []
	for index: int in slice:
		Furnish.force_off = true
		var began := Time.get_ticks_usec()
		var plain: Dictionary = HouseRules.plan(world, index)
		plan_usec_plain += Time.get_ticks_usec() - began
		Furnish.force_off = false
		began = Time.get_ticks_usec()
		var plan: Dictionary = world.site(index)
		plan_usec_full += Time.get_ticks_usec() - began
		if not bool(plan.ok) or not bool(plain.ok): continue
		var spec: Dictionary = plan.spec
		var base: Dictionary = plain.spec
		var cons: Array = spec.get("containers", [])
		var at: Vector3 = world.centre_of(index)
		var far := Vector2(at.x, at.z).distance_to(LootApi.SLICE_CENTRE)
		var business: Dictionary = plan.get("business", {})
		var kinds_here := PackedStringArray()
		for entry: Dictionary in cons: kinds_here.append(str(entry.kind))
		listing.append("%d %.0fm %s%s %dF locked=%s: %s" % [index, far, str(plan.kind), (" " + str(business.get("what", ""))) if not business.is_empty() else "", int(plan.floors), str(plan.locked_door), ",".join(kinds_here)])
		if not cons.is_empty(): furnished += 1
		# What part A added: every block past the baseline's count, and every one it changed.
		var blocks: Array = spec.blocks
		var before: Array = base.blocks
		var added: Array = []
		for n: int in blocks.size():
			if n >= before.size() or var_to_str(blocks[n]) != var_to_str(before[n]): added.append(n)
		added_blocks += blocks.size() - before.size()
		added_drums += (spec.get("drums", []) as Array).size() - (base.get("drums", []) as Array).size()
		plan["_baseline_blocks"] = before
		_pieces(index, spec, plan, added, floating, in_door, on_stair, outside)
		plan.erase("_baseline_blocks")
		# The containers and what is in them.
		var total := 0
		var floor_items := 0
		var bare := false
		for entry: Dictionary in cons:
			if bool(entry.get("bare", false)): bare = true
			if int(entry.lock_tier) > LootApi.TIER_CROWBAR: heavy_locks.append("%d %s" % [index, str(entry.kind)])
			kinds[entry.kind] = int(kinds.get(entry.kind, 0)) + 1
			if not _in_room(plan, entry.at, int(entry.floor)): bad_place.append("%d %s" % [index, str(entry.kind)])
			for one: Dictionary in entry.items:
				var id := str(one.id)
				var n := int(one.get("count", 1))
				counts[id] = int(counts.get(id, 0)) + (1 if id.begins_with("weapon") or id.begins_with("gloves") or id == LootApi.CROWBAR or id == LootApi.HEAVY_BAR else n)
				if LootApi.AMMO.has(id): ammo_finds += 1
				if LootApi.WEAPONS.has(id): gun_finds += 1
				total += 1
				if str(entry.kind) == "shop_shelves": floor_items += 1
				if LootApi.FOOD.has(id) and not KITCHEN_KINDS.has(str(entry.kind)):
					if not (Rolls.KIT_IN.has(str(entry.kind)) and id in ["hardtack", "bottled_water_closed"]): bad_food.append("%d %s in %s" % [index, id, str(entry.kind)])
				if id == LootApi.CROWBAR and far < 40.0: crowbar_near.append(str(index))
		if business.is_empty() and str(plan.kind) != "shop":
			home_items.append(total)
			if bare:
				bare_homes += 1
				if total > 1: bad_place.append("%d is a bare home with %d things" % [index, total])
		elif str(plan.kind) == "shop": shop_floor_items.append(floor_items)
		# Triangles: the look house with and without.
		var look_a: Node3D = HouseKit.build_look(base)
		var look_b: Node3D = HouseKit.build_look(spec)
		look_plain += int(look_a.get_meta("triangles", 0))
		look_full += int(look_b.get_meta("triangles", 0))
		look_a.free()
		look_b.free()
	for line: String in listing: print("LOOT_FURNISH_HOUSE ", line)
	print("LOOT_FURNISH container kinds ", JSON.stringify(kinds))
	print("LOOT_FURNISH items ", JSON.stringify(counts))
	print("LOOT_FURNISH %d houses furnished; %d blocks and %d prisms added" % [furnished, added_blocks, added_drums])
	print("LOOT_FURNISH look triangles over the slice: %d plain, %d furnished (+%d, %.0f a furnished house); plan time %.1f ms plain, %.1f ms furnished" % [
		look_plain, look_full, look_full - look_plain, float(look_full - look_plain) / maxf(furnished, 1), plan_usec_plain / 1000.0, plan_usec_full / 1000.0])
	print("LOOT_FURNISH furnishing alone: %d houses, %.2f ms each on average, worst %.2f ms" % [int(Furnish.cost[0]), float(Furnish.cost[1]) / maxf(float(Furnish.cost[0]), 1.0) / 1000.0, float(Furnish.cost[2]) / 1000.0])
	_check(furnished >= 150, "%d of %d slice buildings have containers" % [furnished, slice.size()])
	_check(floating.is_empty(), "every added piece rests on the floor, a wall or another piece: %d floating%s" % [floating.size(), _few(floating)])
	_check(outside.is_empty(), "every added piece is inside a room, floor to ceiling: %d outside%s" % [outside.size(), _few(outside)])
	_check(in_door.is_empty(), "no added piece stands in a door's swing: %d%s" % [in_door.size(), _few(in_door)])
	_check(on_stair.is_empty(), "no added piece stands on the stair or its landing: %d%s" % [on_stair.size(), _few(on_stair)])
	_check(bad_place.is_empty(), "every container is inside a room of its own floor: %d not%s" % [bad_place.size(), _few(bad_place)])
	_check(bad_food.is_empty(), "food and water only in kitchens, shops and the emergency kit: %d not%s" % [bad_food.size(), _few(bad_food)])
	_check(int(counts.get(LootApi.CROWBAR, 0)) == 4 and crowbar_near.is_empty(), "4 crowbars in the slice, none within 40 m of the spawn: %d, %d near" % [int(counts.get(LootApi.CROWBAR, 0)), crowbar_near.size()])
	_check(int(counts.get(LootApi.HEAVY_BAR, 0)) == 0 and heavy_locks.is_empty(), "no heavy bar anywhere, and every lock, locker and safe opens with the crowbar: %d bars, %d heavier locks%s" % [int(counts.get(LootApi.HEAVY_BAR, 0)), heavy_locks.size(), _few(heavy_locks)])
	var kits := int(counts.get(LootApi.CROWBAR_REPAIR_KIT, 0))
	_check(kits >= 1 and kits < int(counts.get(LootApi.CROWBAR, 0)), "crowbar repair kits are rarer than crowbars: %d kits, %d crowbars" % [kits, int(counts.get(LootApi.CROWBAR, 0))])
	var ratio := float(ammo_finds) / maxf(float(gun_finds), 1.0)
	_check(gun_finds == 3 and ratio >= 4.0 and ratio <= 6.0, "about 5 finds of rounds for each gun found: %d finds of rounds, %d guns (%.1f to 1)" % [ammo_finds, gun_finds, ratio])
	_check(bare_homes >= 10, "some homes are nearly bare, one thing at most: %d of %d homes" % [bare_homes, home_items.size()])
	for gun: String in LootApi.WEAPONS:
		_check(int(counts.get(gun, 0)) == 1, "one %s, with its rounds: %d gun, %d rounds" % [gun, int(counts.get(gun, 0)), int(counts.get(LootApi.AMMO_FOR[gun], 0))])
	_check(int(counts.get(LootApi.GLOVES_TACTICAL, 0)) == 2, "2 pairs of tactical gloves: %d" % int(counts.get(LootApi.GLOVES_TACTICAL, 0)))
	var mean := 0.0
	for n: int in home_items: mean += n
	mean /= maxf(home_items.size(), 1)
	_check(mean >= 2.2 and mean <= 5.5, "homes hold about 3 to 5 items each, the bare ones counted in: mean %.2f over %d homes" % [mean, home_items.size()])
	var worst_shelf := 0
	for n: int in shop_floor_items: worst_shelf = maxi(worst_shelf, n)
	_check(worst_shelf <= 2, "a stripped shop's shelves give at most 2 things: worst %d over %d shops" % [worst_shelf, shop_floor_items.size()])
	_outside_slice()
	await _same_picture(slice)
	await _containers(slice)
	print("LOOT_FURNISH_SUMMARY passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _few(list: Array[String]) -> String:
	if list.is_empty(): return ""
	return " (" + ", ".join(PackedStringArray(list.slice(0, 8))) + (" ..." if list.size() > 8 else "") + ")"


## Inside the house's walls, on that floor (rooms are not in the spec, so this is the outline
## less its outer walls; the probe's door and stair checks do the finer work).
func _in_room(plan: Dictionary, at: Vector3, level: int) -> bool:
	var size: Vector2 = plan.spec.size
	var inset: Dictionary = plan.spec.get("upper", {"front": 0.0, "back": 0.0, "left": 0.0, "right": 0.0}) if level == 1 else {"front": 0.0, "back": 0.0, "left": 0.0, "right": 0.0}
	var inner := Rect2(float(inset.left) + HouseKit.WALL_OUTER - 0.1, float(inset.front) + HouseKit.WALL_OUTER - 0.1,
		size.x - float(inset.left) - float(inset.right) - HouseKit.WALL_OUTER * 2.0 + 0.2, size.y - float(inset.front) - float(inset.back) - HouseKit.WALL_OUTER * 2.0 + 0.2)
	var floor_y := Furnish.L1 if level == 1 else 0.0
	return inner.has_point(Vector2(at.x, at.z)) and at.y > floor_y - 0.01 and at.y < floor_y + Furnish.L0 + HouseKit.CEILING_HEIGHT


## The added pieces of one house: inside, held up, out of door swings and off the stair.
func _pieces(index: int, spec: Dictionary, plan: Dictionary, added: Array, floating: Array[String], in_door: Array[String], on_stair: Array[String], outside: Array[String]) -> void:
	if added.is_empty(): return
	var blocks: Array = spec.blocks
	var size: Vector2 = spec.size
	# Every indoor box as an axis-aligned box (turned ones by their turned corners).
	var boxes: Array = []
	for n: int in blocks.size(): boxes.append(_aabb(blocks[n]))
	var wall_lines := _walls(spec)
	var held := {}
	var queue: Array = []
	# Prisms (a tap's body, a pan's burner) carry what is fixed to them; they are counted as held
	# here and are not themselves checked.
	for entry: Array in spec.get("drums", []):
		var turn: Basis = entry[8] if entry.size() > 8 and entry[8] is Basis else Basis.IDENTITY
		var r := float(entry[1])
		var half := Vector3(r, float(entry[2]) * 0.5, r)
		var reach := Vector3(absf(turn.x.x) * half.x + absf(turn.y.x) * half.y + absf(turn.z.x) * half.z,
			absf(turn.x.y) * half.x + absf(turn.y.y) * half.y + absf(turn.z.y) * half.z,
			absf(turn.x.z) * half.x + absf(turn.y.z) * half.y + absf(turn.z.z) * half.z)
		held[boxes.size()] = true
		queue.append(boxes.size())
		boxes.append(AABB((entry[0] as Vector3) - reach, reach * 2.0))
	for n: int in added:
		var box: AABB = boxes[n]
		var level := 1 if box.position.y > Furnish.L1 - 0.05 else 0
		var floor_y := Furnish.L1 if level == 1 else 0.0
		if not _in_room(plan, box.get_center(), level) or box.end.y > floor_y + Furnish.L0 + HouseKit.CEILING_HEIGHT + 0.01:
			outside.append("%d#%d" % [index, n])
		var on_floor := absf(box.position.y - floor_y) < 0.02 or absf(box.position.y - floor_y - Furnish.L0) < 0.02
		if on_floor or _on_wall(box, wall_lines, level):
			held[n] = true
			queue.append(n)
	# What touches something held is held, out to every piece.
	var indoor: Array = []
	for n: int in boxes.size():
		var c: Vector3 = (boxes[n] as AABB).get_center()
		if c.x > 0.0 and c.x < size.x and c.z > 0.0 and c.z < size.y: indoor.append(n)
	while not queue.is_empty():
		var n: int = queue.pop_back()
		var grown := (boxes[n] as AABB).grow(0.012)
		for m: int in indoor:
			if held.has(m): continue
			if grown.intersects(boxes[m]):
				held[m] = true
				queue.append(m)
	# Old blocks Dress laid count as held already (they are its business).
	for n: int in added:
		if not held.has(n):
			var touching := false
			var grown := (boxes[n] as AABB).grow(0.012)
			for m: int in indoor:
				if m != n and not added.has(m) and grown.intersects(boxes[m]): touching = true
			if not touching: floating.append("%d#%d@%s size %s" % [index, n, str((boxes[n] as AABB).get_center().snapped(Vector3.ONE * 0.01)), str((boxes[n] as AABB).size.snapped(Vector3.ONE * 0.01))])
	# Door swings and the stair.
	var doors := _door_rects(spec, plan)
	var stair := Rect2()
	if spec.has("stair") and int(spec.floors) == 2: stair = _flight(spec.stair)
	var before: Array = plan.get("_baseline_blocks", [])
	for n: int in added:
		var box: AABB = boxes[n]
		if box.size.y < 0.02: continue      # torn cardboard lying flat
		# A box Dress laid that part A only repainted is Dress's placement, not part A's.
		if n < before.size() and (before[n] as Array)[0] == (blocks[n] as Array)[0] and (before[n] as Array)[1] == (blocks[n] as Array)[1]: continue
		var level := 1 if box.position.y > Furnish.L1 - 0.05 else 0
		var flat := Rect2(box.position.x, box.position.z, maxf(box.size.x, 0.012), maxf(box.size.z, 0.012)).grow(-0.005)
		for door: Array in doors:
			if str(door[2]) == "front": continue     # opens outwards; the genkan cupboard stands beside it by design
			if int(door[1]) == level and box.position.y < (Furnish.L1 if level == 1 else 0.0) + 2.0 and flat.intersects(door[0]):
				in_door.append("%d#%d door %s at %s box %s" % [index, n, str(door[2]), str((door[0] as Rect2).get_center()), str(box.get_center().snapped(Vector3.ONE * 0.01))])
				break
		if stair.size != Vector2.ZERO and flat.intersects(stair) and _under_flight(spec.stair, box, level): on_stair.append("%d#%d stair %s rect %s box %s" % [index, n, str(spec.stair), str(stair), str(box.get_center().snapped(Vector3.ONE * 0.01))])


## The flight itself and a step's room at its foot and head (the stair's own frame, as house_kit
## builds it: x across from the wall side, z up the flight).
func _flight(stair: Dictionary) -> Rect2:
	var turn: float = {"+z": 0.0, "-z": PI, "+x": PI * 0.5, "-x": -PI * 0.5}.get(str(stair.get("dir", "+z")), 0.0)
	var frame := Transform3D(Basis(Vector3.UP, turn), Vector3(float(stair.x), 0.0, float(stair.z)))
	var lo := Vector2(INF, INF)
	var hi := -lo
	for corner: Vector3 in [Vector3(0.02, 0, -0.5), Vector3(0.78, 0, -0.5), Vector3(0.02, 0, 3.1), Vector3(0.78, 0, 3.1)]:
		var p := frame * corner
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	return Rect2(lo, hi - lo)


## Does a box over the flight's footprint get in its way? Upstairs, anything over the flight is
## over the hole. Downstairs, the flight rises 0.2 m every 0.22 m from its first riser, so a
## cupboard under its high end has headroom; one under its low end does not.
func _under_flight(stair: Dictionary, box: AABB, level: int) -> bool:
	if level == 1: return true
	var turn: float = {"+z": 0.0, "-z": PI, "+x": PI * 0.5, "-x": -PI * 0.5}.get(str(stair.get("dir", "+z")), 0.0)
	var inverse := Transform3D(Basis(Vector3.UP, turn), Vector3(float(stair.x), 0.0, float(stair.z))).affine_inverse()
	var nearest := INF
	for sx: float in [box.position.x, box.end.x]:
		for sz: float in [box.position.z, box.end.z]:
			nearest = minf(nearest, (inverse * Vector3(sx, 0.0, sz)).z)
	var underside := Furnish.L0 + maxf(nearest, 0.0) * (HouseKit.STAIR_RISE / HouseKit.STAIR_GOING) - 0.25
	return box.end.y > underside


func _aabb(entry: Array) -> AABB:
	var frame := Transform3D(Basis(Vector3.UP, float(entry[4])) if entry.size() > 4 else Basis.IDENTITY, entry[0])
	var h: Vector3 = (entry[1] as Vector3) * 0.5
	var box := AABB(frame * -h, Vector3.ZERO)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				box = box.expand(frame * Vector3(h.x * sx, h.y * sy, h.z * sz))
	return box


## Every wall face on the plan, per floor: [level, along_x, line, from, to].
func _walls(spec: Dictionary) -> Array:
	var out: Array = []
	var size: Vector2 = spec.size
	var t := HouseKit.WALL_OUTER
	for level: int in int(spec.floors):
		var inset: Dictionary = spec.get("upper", {"front": 0.0, "back": 0.0, "left": 0.0, "right": 0.0}) if level == 1 else {"front": 0.0, "back": 0.0, "left": 0.0, "right": 0.0}
		out.append([level, true, float(inset.front) + t, 0.0, size.x])
		out.append([level, true, size.y - float(inset.back) - t, 0.0, size.x])
		out.append([level, false, float(inset.left) + t, 0.0, size.y])
		out.append([level, false, size.x - float(inset.right) - t, 0.0, size.y])
	for part: Dictionary in spec.partitions:
		var a: Vector2 = part.a
		var b: Vector2 = part.b
		for level: int in (part.floors as Array):
			if is_equal_approx(a.y, b.y):
				out.append([level, true, a.y - HouseKit.WALL_INNER * 0.5, minf(a.x, b.x), maxf(a.x, b.x)])
				out.append([level, true, a.y + HouseKit.WALL_INNER * 0.5, minf(a.x, b.x), maxf(a.x, b.x)])
			else:
				out.append([level, false, a.x - HouseKit.WALL_INNER * 0.5, minf(a.y, b.y), maxf(a.y, b.y)])
				out.append([level, false, a.x + HouseKit.WALL_INNER * 0.5, minf(a.y, b.y), maxf(a.y, b.y)])
	return out


func _on_wall(box: AABB, walls: Array, level: int) -> bool:
	for wall: Array in walls:
		if int(wall[0]) != level: continue
		var line := float(wall[2])
		if bool(wall[1]):
			if (absf(box.position.z - line) < 0.02 or absf(box.end.z - line) < 0.02) and box.end.x > float(wall[3]) and box.position.x < float(wall[4]): return true
		else:
			if (absf(box.position.x - line) < 0.02 or absf(box.end.x - line) < 0.02) and box.end.z > float(wall[3]) and box.position.z < float(wall[4]): return true
	return false


## Each door's swing: the leaf (0.9 m) and a margin, both sides of its wall. [Rect2, level].
func _door_rects(spec: Dictionary, plan: Dictionary) -> Array:
	var out: Array = []
	for door: Dictionary in spec.doors:
		var at := float(door.at)
		var p := Vector2.INF
		match str(door.wall):
			"front": p = Vector2(at, HouseKit.WALL_OUTER * 0.5)
			"entry": p = Vector2(at, float((spec.get("recess", {}) as Dictionary).get("depth", 0.0)) + HouseKit.WALL_OUTER * 0.5)
			_:
				for part: Dictionary in spec.partitions:
					if str(part.id) == str(door.wall) and (part.floors as Array).has(int(door.floor)):
						var a: Vector2 = part.a
						var b: Vector2 = part.b
						p = Vector2(a.x, at) if is_equal_approx(a.x, b.x) else Vector2(at, a.y)
		if p == Vector2.INF: continue
		out.append([Rect2(p.x - 0.55, p.y - 0.55, 1.1, 1.1), int(door.floor), str(door.name)])
	return out


## A house far from the slice is described exactly as before.
func _outside_slice() -> void:
	var tried := 0
	var same := 0
	for index: int in world.candidates:
		var at: Vector3 = world.centre_of(index)
		if Vector2(at.x, at.z).distance_to(LootApi.SLICE_CENTRE) < 400.0: continue
		var plan: Dictionary = world.site(index)
		if not bool(plan.ok): continue
		Furnish.force_off = true
		var plain: Dictionary = HouseRules.plan(world, index)
		Furnish.force_off = false
		tried += 1
		if HouseRules.signature(plain.spec) == HouseRules.signature(plan.spec) and not (plan.spec as Dictionary).has("containers"): same += 1
		if tried >= 40: break
	_check(tried > 0 and same == tried, "houses outside the slice are described exactly as before: %d of %d" % [same, tried])


## The look and the full house of furnished houses: the same picture, triangle for triangle.
func _same_picture(slice: Array[int]) -> void:
	var compared := 0
	var different: Array[String] = []
	for index: int in slice:
		var plan: Dictionary = world.site(index)
		if not bool(plan.ok) or not (plan.spec as Dictionary).has("containers"): continue
		if compared >= 12: break
		var full_house: Node3D = HouseKit.build(plan.spec, true)
		var look_house: Node3D = HouseKit.build_look(plan.spec)
		root.add_child(full_house)
		root.add_child(look_house)
		full_house.global_position = Vector3(3000.0, 0.0, 3000.0)
		look_house.global_position = Vector3(3000.0, 0.0, 3000.0)
		var a: Array = []
		var b: Array = []
		_triangles(full_house, full_house.global_transform, a)
		_triangles(look_house, look_house.global_transform, b)
		compared += 1
		if a.is_empty() or TriangleMatch.new().unmatched(a, b, false) > 0: different.append(str(index))
		full_house.free()
		look_house.free()
	_check(compared > 0 and different.is_empty(), "furnished houses look the same from outside and inside: %d compared, %d different%s" % [compared, different.size(), _few(different)])


func _triangles(node: Node, frame: Transform3D, into: Array) -> void:
	var pane: Material = preload("res://scripts/interior_kit/window.gd").pane_material()
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and (node as Node3D).is_visible_in_tree():
		var instance := node as MeshInstance3D
		var to_frame: Transform3D = frame.affine_inverse() * instance.global_transform
		for s: int in instance.mesh.get_surface_count():
			if instance.get_active_material(s) == pane: continue
			var arrays: Array = instance.mesh.surface_get_arrays(s)
			if arrays.is_empty(): continue
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colours: Variant = arrays[Mesh.ARRAY_COLOR]
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			var total: int = (indices as PackedInt32Array).size() if indices != null else points.size()
			for n: int in range(0, total, 3):
				var ia: int = indices[n] if indices != null else n
				var ib: int = indices[n + 1] if indices != null else n + 1
				var ic: int = indices[n + 2] if indices != null else n + 2
				var p: Vector3 = to_frame * points[ia]
				var q: Vector3 = to_frame * points[ib]
				var r: Vector3 = to_frame * points[ic]
				var cross := (q - p).cross(r - p)
				into.append([(p + q + r) / 3.0, cross.normalized(), (colours[ia] as Color) if colours != null else Color.WHITE, cross.length() * 0.5])
	for child: Node in node.get_children(): _triangles(child, frame, into)


## A container on a full house, used as the player would use one.
func _containers(slice: Array[int]) -> void:
	var loot_root: Node3D = LootApi.install(map)
	var report: Dictionary = loot_root.get_meta("report", {})
	_check((report as Dictionary).has("furnish"), "the loot layer's installer runs part A's installer: %s" % JSON.stringify(report))
	# Pick a furnished house with a fridge and one with a locked container, and build them full.
	var with_fridge := -1
	var with_lock := -1
	for index: int in slice:
		var plan: Dictionary = world.site(index)
		if not bool(plan.ok): continue
		for entry: Dictionary in (plan.spec as Dictionary).get("containers", []):
			if str(entry.kind) == "fridge" and with_fridge < 0 and not (entry.items as Array).is_empty(): with_fridge = index
			if int(entry.lock_tier) == LootApi.TIER_CROWBAR and with_lock < 0: with_lock = index
	_check(with_fridge >= 0 and with_lock >= 0, "the slice has a fridge with something in it (box %d) and a locked container (box %d)" % [with_fridge, with_lock])
	if with_fridge < 0 or with_lock < 0: return
	var actor := CharacterBody3D.new()
	actor.name = "TestActor"
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	shape.shape = capsule
	actor.add_child(shape)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.6, 0)
	actor.add_child(camera)
	root.add_child(actor)
	camera.make_current()
	var house := _build_full(with_fridge)
	await physics_frame
	await physics_frame
	var fridge: Node3D = null
	for child: Node in house.get_children():
		if child.is_in_group(LootApi.GROUP_CONTAINERS) and str(child.get("kind")) == "fridge": fridge = child
	_check(fridge != null, "the full house got its containers when it entered the world (%d hung)" % house.get_tree().get_nodes_in_group(LootApi.GROUP_CONTAINERS).size())
	if fridge == null: return
	# Stand a metre in front of the fridge's face, looking at it.
	var face: Vector3 = fridge.global_transform * Vector3(0, 0, 0)
	var out: Vector3 = fridge.global_transform.basis.z.normalized()
	actor.global_position = Vector3(face.x, house.global_position.y + Furnish.L0 + (Furnish.L1 if fridge.position.y > Furnish.L1 else 0.0), face.z) + out * 0.9
	camera.look_at(face, Vector3.UP)
	await physics_frame
	var d: float = fridge.interaction_distance(actor)
	_check(d < INF, "a player a metre from the fridge, looking at it, can reach it (%.2f)" % d)
	camera.rotate_y(PI * 0.6)
	_check(fridge.interaction_distance(actor) == INF, "looking away, he cannot")
	camera.look_at(face, Vector3.UP)
	var progress := 0.0
	for i: int in 120:
		progress = fridge.hold_interact(actor, 1.0 / 60.0)
		if progress >= 1.0: break
	_check(progress >= 1.0 and fridge.searched(), "holding E searches it (in %.1f s)" % float(fridge.get("search_seconds")))
	var before: int = fridge.loot_contents().size()
	var took: Dictionary = fridge.loot_take(0)
	_check(not took.is_empty() and fridge.loot_contents().size() == before - 1, "taking one thing leaves %d of %d" % [fridge.loot_contents().size(), before])
	var key: String = fridge.loot_key()
	# The house is freed (back to a look) and built again: what was taken stays taken.
	house.free()
	house = _build_full(with_fridge)
	var again: Node3D = null
	for child: Node in house.get_children():
		if child.is_in_group(LootApi.GROUP_CONTAINERS) and str(child.call("loot_key")) == key: again = child
	_check(again != null and again.loot_contents().size() == before - 1 and again.searched(), "rebuilt, the fridge still has %d and is still searched" % (again.loot_contents().size() if again != null else -1))
	house.free()
	# A locked staff locker: no crowbar, no way in; with one (the old stand-in flag), it opens.
	house = _build_full(with_lock)
	await physics_frame
	var locker: Node3D = null
	for child: Node in house.get_children():
		if child.is_in_group(LootApi.GROUP_CONTAINERS) and int(child.get("lock_tier")) == LootApi.TIER_CROWBAR: locker = child
	if locker != null:
		actor.set_meta("has_crowbar", false)
		var bar := LootApi.inventory(actor) != null
		var said: String = locker.interaction_prompt(actor)
		var stuck := 0.0
		for i: int in 60: stuck = maxf(stuck, locker.hold_interact(actor, 1.0 / 60.0))
		_check(bar or (stuck == 0.0 and said.contains("needs a crowbar")), "a locked %s will not open without a crowbar: \"%s\"" % [str(locker.get("title")), said])
		actor.set_meta("has_crowbar", true)
		var opened := 0.0
		for i: int in 900:
			opened = locker.hold_interact(actor, 1.0 / 60.0)
			if opened >= 1.0: break
		_check(bar or (opened >= 1.0 and locker.forced()), "with a crowbar it is prised open (%.1f s)" % (LootApi.job_seconds(actor, str(locker.get("job"))) + float(locker.get("search_seconds"))))
	house.free()
	actor.free()


func _build_full(index: int) -> Node3D:
	var plan: Dictionary = world.site(index)
	var house: Node3D = HouseKit.build(plan.spec, true)
	house.transform = plan.frame
	house.set_meta("map1_house", index)
	world.add_child(house)
	return house
