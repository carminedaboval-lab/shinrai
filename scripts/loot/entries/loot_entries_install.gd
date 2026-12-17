extends Node3D
## Part C of the Map 1 loot slice: boarded-up houses and open top-floor windows.
##
##   - BOARDED: houses within the slice whose ground-floor doors and windows were boarded up when
##     their people left (board_set.gd). Every board is its own piece, prised off one at a time with
##     a crowbar (loot_board.gd). Drawn the same on the far-off look of the house and on the full
##     house, from the session's state store, so nothing changes when one stands in for the other.
##   - WINDOWS: top-floor windows of three-floor stand-in buildings left open where a kit house's
##     roof is close under them, so a climber on that roof gets in (open_window_room.gd).
##
## Installed by scripts/loot/loot_api.gd (LootApi.install), which calls install(map, root).
## Nothing in the map's own files is changed: the boards are hung on the World's houses as they
## enter the tree (World.child_entered_tree fires in the same frame a look or a full house is added).

const LootApi := preload("res://scripts/loot/loot_api.gd")
const BoardSet := preload("res://scripts/loot/entries/board_set.gd")
const Board := preload("res://scripts/loot/entries/loot_board.gd")
const WindowRoom := preload("res://scripts/loot/entries/open_window_room.gd")

## (default) The boarded houses, nearest first among those that qualify: low open houses of the
## slice, more than BOARD_MIN_GAP from the spawn, not a shop, no locked room (part A keeps those for
## its own loot). The first BOARDED_COUNT that qualify are boarded. 781 stands on the spawn's own
## street, further east.
const BOARDED_CANDIDATES: Array[int] = [781, 4374, 1654, 4389, 2133, 4348, 4381, 2135]
const BOARDED_COUNT := 5
const BOARD_MIN_GAP := 40.0

## (default) The open windows, measured in the built map (tests/probe_loot_entries_measure.gd):
## each the top floor of a three-floor stand-in with a kit house's roof under it, the sill 1.5 to
## 2.0 m above the roof surface (a climb-up from a stand reaches 2.6 m, docs/PARKOUR.md).
##   box, side (map1_facades.gd's numbering), at (metres along that side from its middle),
##   room: what the room is.
const WINDOWS: Array[Dictionary] = [
	{"box": 1720, "side": 1, "at": 0.9, "room": "store"},     # over 1721's roof, sill 1.95 m above it
	{"box": 1659, "side": 1, "at": 1.53, "room": "bedroom"},  # an existing facade window over 1660's roof, 1.55 m
	{"box": 2316, "side": 1, "at": -1.2, "room": "store"},    # over 2315's roof, 1.45 m
]

var map: Node3D
var world: Node3D
## Per boarded house index: {"openings": [...], "boards": [...], "by_slot": {slot: board}}.
var sets: Dictionary = {}
var rooms: Array = []
var fallen: Node3D
var report := {}


static func install(the_map: Node3D, root: Node3D) -> Dictionary:
	var node := new()
	node.name = "Entries"
	root.add_child(node)
	return node._install(the_map)


func _install(the_map: Node3D) -> Dictionary:
	var started := Time.get_ticks_usec()
	map = the_map
	world = map.get("world")
	fallen = Node3D.new()
	fallen.name = "FallenBoards"
	add_child(fallen)
	if world == null:
		report = {"ok": false, "why": "no world"}
		return report
	var chosen: Array[int] = []
	var refused: Dictionary = {}
	for index: int in BOARDED_CANDIDATES:
		if chosen.size() >= BOARDED_COUNT: break
		var why := _refuse(index)
		if why != "":
			refused[index] = why
			continue
		var plan: Dictionary = world.site(index)
		var openings := BoardSet.openings_of(plan.spec)
		if openings.is_empty():
			refused[index] = "no ground-floor openings"
			continue
		var boards := BoardSet.plan_boards(index, openings)
		var by_slot := {}
		for board: Dictionary in boards: by_slot[board.slot] = board
		sets[index] = {"openings": openings, "boards": boards, "by_slot": by_slot}
		chosen.append(index)
	var board_count := 0
	for index: int in sets: board_count += (sets[index].boards as Array).size()
	var boards_usec := Time.get_ticks_usec() - started
	world.child_entered_tree.connect(_on_world_child)
	world.changing.connect(_on_changing)
	# Anything already standing (a world that was running before this was installed).
	for index: int in world.looks: _dress_look(world.looks[index], index)
	for index: int in world.houses: _dress_full(world.houses[index], index)
	var window_report: Array = []
	for entry: Dictionary in WINDOWS:
		if not LootApi.in_slice(float(map.data.boxes[int(entry.box)][0]), float(map.data.boxes[int(entry.box)][2]), int(entry.box)): continue
		var room: Dictionary = WindowRoom.build(map, self, entry)
		window_report.append(room.get("report", {}))
		if bool(room.get("ok", false)): rooms.append(room)
	report = {"ok": true, "boarded": chosen, "refused": refused, "boards": board_count,
		"windows": window_report, "boards_ms": snappedf(boards_usec / 1000.0, 0.1),
		"install_ms": snappedf((Time.get_ticks_usec() - started) / 1000.0, 0.1)}
	print("LOOT_ENTRIES ", JSON.stringify(report))
	return report


## Why a house is not boarded, or "".
func _refuse(index: int) -> String:
	if index < 0 or index >= (map.data.boxes as Array).size(): return "no such box"
	var box: Array = map.data.boxes[index]
	if not LootApi.in_slice(float(box[0]), float(box[2]), index): return "outside the slice"
	if Vector2(float(box[0]), float(box[2])).distance_to(LootApi.SLICE_CENTRE) < BOARD_MIN_GAP: return "too near the spawn"
	if world.kind_of(index) != "house": return "not a house"
	if world.has_locked_room(index): return "has a locked room"
	if not (world.business_of(index) as Dictionary).is_empty(): return "a business"
	var plan: Dictionary = world.site(index)
	if not bool(plan.get("ok", false)): return "no plan: " + str(plan.get("reason", ""))
	return ""


# ---- hanging the boards on the houses -------------------------------------------------------

func _on_world_child(node: Node) -> void:
	if not node is Node3D: return
	if node.has_meta("map1_house"):
		_dress_full(node, int(node.get_meta("map1_house")))
	elif str(node.name).begins_with("Look_"):
		_dress_look(node, int(str(node.name).trim_prefix("Look_")))


## How far a board has been prised already (a half-prised board stays half out, on both pictures).
func _lift_of(board: Dictionary) -> Transform3D:
	var kept: Dictionary = LootApi.get_state(LootApi.key_for(int(board.box), str(board.slot)), {})
	if float(kept.get("progress", 0.0)) <= 0.0: return Transform3D.IDENTITY
	return Board.lift_pose(board, float(kept.progress), float(kept.get("end", 1.0)))


## A full house about to go back to its far look: the look is drawn again first, so a board half
## prised since it was last drawn is drawn half prised there too.
func _on_changing(index: int, from: int, to: int, _why: int) -> void:
	if sets.has(index) and from == 2 and to == 1 and world.looks.has(index): _dress_look(world.looks[index], index)


func is_on(board: Dictionary) -> bool:
	return not bool((LootApi.get_state(LootApi.key_for(int(board.box), str(board.slot)), {}) as Dictionary).get("off", false))


func board_blocked(board: Dictionary) -> bool:
	var house_set: Dictionary = sets.get(int(board.box), {})
	for slot: String in board.blocked_by:
		var over: Dictionary = (house_set.get("by_slot", {}) as Dictionary).get(slot, {})
		if not over.is_empty() and is_on(over): return true
	return false


func boards_left(board: Dictionary) -> int:
	var count := 0
	for other: Dictionary in sets[int(board.box)].boards:
		if other.opening == board.opening and is_on(other): count += 1
	return count


## The far-off look: every board still on as one mesh, in the house's own space.
func _dress_look(look: Node3D, index: int) -> void:
	if not sets.has(index): return
	var old := look.get_node_or_null("LootBoards")
	if old != null:
		look.remove_child(old)
		old.free()
	var mesh := BoardSet.boards_mesh(sets[index].boards, is_on, _lift_of)
	if mesh == null: return
	var node := MeshInstance3D.new()
	node.name = "LootBoards"
	node.mesh = mesh
	look.add_child(node)


## The full house: each board still on as a board of its own; the doors and windows behind them
## taken off the map's E list until their last board is off.
func _dress_full(house: Node3D, index: int) -> void:
	if not sets.has(index): return
	for board: Dictionary in sets[index].boards:
		if not is_on(board): continue
		var node: StaticBody3D = Board.new()
		node.setup(self, board, BoardSet.board_mesh(board))
		house.add_child(node)
	for opening: Dictionary in sets[index].openings: _refresh_opening(house, index, opening)


## A door or window is usable again only once no board is left over it.
func _refresh_opening(house: Node3D, index: int, opening: Dictionary) -> void:
	var target: Node = null
	var label := str(opening.label)
	if opening.kind == "door": target = (house.get("doors") as Dictionary).get(label)
	else: target = (house.get("windows") as Dictionary).get(label)
	if target == null: return
	var any := false
	for board: Dictionary in sets[index].boards:
		if board.opening == opening.name and is_on(board): any = true
	if any and target.is_in_group(LootApi.GROUP_TARGETS): target.remove_from_group(LootApi.GROUP_TARGETS)
	elif not any and not target.is_in_group(LootApi.GROUP_TARGETS): target.add_to_group(LootApi.GROUP_TARGETS)


## A board has come off: kept in the state store, dropped as a loose board, the look made again
## without it and the opening given back if it was the last.
func board_off(node: StaticBody3D, _actor: Node3D, tool_whole: bool) -> void:
	var board: Dictionary = node.board
	var index := int(board.box)
	LootApi.set_state(node.key, {"off": true, "progress": 1.0})
	var at: Transform3D = node.mesh_node.global_transform
	var house := node.get_parent() as Node3D
	node.remove_from_group(LootApi.GROUP_TARGETS)
	node.remove_from_group(LootApi.GROUP_BOARDS)
	# The loose board: the same mesh, falling from where it was, pulled off the wall.
	var loose := RigidBody3D.new()
	loose.name = "Fallen_%s" % str(board.slot)
	loose.mass = 1.2      # 12 x 180 mm cedar, 1.5 m: about 1.2 kg
	loose.collision_layer = 1
	loose.collision_mask = 1
	loose.continuous_cd = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(board.length), float(board.wide), BoardSet.THICK)
	shape.shape = box
	shape.position = Vector3(0, 0, BoardSet.THICK * 0.5)
	loose.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = node.mesh_node.mesh
	loose.add_child(mesh)
	fallen.add_child(loose)
	loose.global_transform = at
	var out: Vector3 = at.basis.z.normalized()
	var dice := LootApi.dice_for(node.key + ":fall")
	loose.linear_velocity = out * dice.randf_range(0.8, 1.4) + Vector3.UP * dice.randf_range(0.2, 0.6)
	loose.angular_velocity = Vector3(dice.randf_range(-1.5, 1.5), dice.randf_range(-1.0, 1.0), dice.randf_range(-2.0, 2.0))
	_settle(loose)
	node.queue_free()
	if world != null and world.looks.has(index): _dress_look(world.looks[index], index)
	if house != null:
		for opening: Dictionary in sets[index].openings:
			if opening.name == board.opening: _refresh_opening(house, index, opening)
	var said := "The board comes away."
	if boards_left(board) == 0: said = "The last board is off."
	if not tool_whole: said += "  The crowbar broke."
	if map != null and map.has_method("_say"): map._say(said)


## A loose board is left to fall and come to rest, then frozen where it lies: it is not swept
## away when the house behind it goes back to its far-off look.
func _settle(loose: RigidBody3D) -> void:
	var waited := 0.0
	while waited < 10.0:
		await get_tree().create_timer(0.25, false, true).timeout
		waited += 0.25
		if not is_instance_valid(loose): return
		# At rest: asleep, or barely moving once it has had time to land.
		if waited >= 0.75 and (loose.sleeping or (loose.linear_velocity.length() < 0.05 and loose.angular_velocity.length() < 0.1)): break
	if is_instance_valid(loose):
		loose.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		loose.freeze = true


func boards_total() -> int:
	var total := 0
	for index: int in sets: total += (sets[index].boards as Array).size()
	return total
