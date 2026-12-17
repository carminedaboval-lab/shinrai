extends SceneTree
## Part C of the loot slice, checked in the built Map 1 (headless):
##   godot --headless --path . --script res://tests/probe_loot_entries.gd
## Boarded houses: how many boards, each a piece of its own, the same on the far-off look and the
## full house, prised off one at a time with a crowbar and not without, a covered board only after
## the one over it, wear asked of the bar, the door given back after its last board, and what was
## prised off still off after the house went far and came back. Open windows: the building cut
## and solid as it should be, a way in through the open half and not the closed one, a floor
## inside, and the sill's height over the roof next door. Prints ENTRY_ lines and ENTRY_DONE.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const LootApi := preload("res://scripts/loot/loot_api.gd")
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")
const BoardSet := preload("res://scripts/loot/entries/board_set.gd")

const DT := 1.0 / 60.0

var passed := 0
var failed := 0
var map: Node3D
var world: Node3D
var entries: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("ENTRY_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	map = Blockout.new()
	map.with_player = false
	root.add_child(map)
	for i: int in 3: await physics_frame
	world = map.world
	var loot := map.get_node_or_null("Loot")
	if loot == null: loot = LootApi.install(map)
	entries = loot.get_node_or_null("Entries")
	_check(entries != null, "the entries part installed (report %s)" % (JSON.stringify(entries.report) if entries != null else "none"))
	if entries == null:
		_done()
		return
	await _boards()
	await _windows()
	_done()


func _done() -> void:
	print("ENTRY_DONE passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


# ---- boards ---------------------------------------------------------------------------------

func _boards() -> void:
	var sets: Dictionary = entries.sets
	_check(sets.size() == entries.BOARDED_COUNT, "%d houses boarded: %s" % [sets.size(), str(sets.keys())])
	var per_opening_ok := true
	var bad := []
	var total := 0
	for index: int in sets:
		var box: Array = map.data.boxes[index]
		var gap := Vector2(float(box[0]), float(box[2])).distance_to(LootApi.SLICE_CENTRE)
		if gap < entries.BOARD_MIN_GAP or gap > LootApi.SLICE_RADIUS: bad.append("%d at %.0f m" % [index, gap])
		for opening: Dictionary in sets[index].openings:
			var n := 0
			for board: Dictionary in sets[index].boards:
				if board.opening == opening.name and not bool(board.brace): n += 1
			if n < 3 or n > 6:
				per_opening_ok = false
				bad.append("%d %s has %d" % [index, opening.name, n])
		total += (sets[index].boards as Array).size()
		print("ENTRY_INFO house %d at %.0f m: %d openings, %d boards" % [index, gap, (sets[index].openings as Array).size(), (sets[index].boards as Array).size()])
	_check(per_opening_ok and bad.is_empty(), "every boarded opening has 3 to 6 boards across it, every house 40 to 200 m from the spawn (%d boards in all) %s" % [total, str(bad)])
	# No two boards of one opening the same.
	var same := 0
	for index: int in sets:
		var seen := {}
		for board: Dictionary in sets[index].boards:
			var sig := "%.3f/%.3f/%.4f" % [float(board.length), float(board.wide), (board.xf as Transform3D).basis.x.y]
			if seen.has(sig): same += 1
			seen[sig] = true
	_check(same == 0, "no two boards are the same length, width and angle (%d repeats)" % same)

	# One house: look, then full.
	var index: int = sets.keys()[0]
	world._prepare(index)
	var look: Node3D = world.looks[index]
	var look_boards := look.get_node_or_null("LootBoards") as MeshInstance3D
	var look_tris := BoardSet.triangles(look_boards.mesh) if look_boards != null else 0
	_check(look_boards != null and look_tris > 0, "the far-off look of %d carries its boards (%d triangles)" % [index, look_tris])
	world._to_full(index)
	await physics_frame
	var house: Node3D = world.houses[index]
	var nodes: Array = []
	for child: Node in house.get_children():
		if str(child.name).begins_with("Board_"): nodes.append(child)
	var full_tris := 0
	for node: Node in nodes: full_tris += BoardSet.triangles((node.mesh_node as MeshInstance3D).mesh)
	_check(nodes.size() == (sets[index].boards as Array).size() and full_tris == look_tris, "the full house has the same %d boards, %d triangles on both" % [nodes.size(), full_tris])
	# The same faces in the same places: each board's first vertex, look against full.
	var worst := 0.0
	var look_v: PackedVector3Array = look_boards.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cursor := 0
	for node: Node in nodes:
		var v: PackedVector3Array = (node.mesh_node as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for k: int in [0, v.size() - 1]:
			var a: Vector3 = look.global_transform * look_v[cursor + k]
			var b: Vector3 = (node as Node3D).global_transform * v[k]
			worst = maxf(worst, a.distance_to(b))
		cursor += v.size()
	_check(worst < 0.001, "look and full boards stand in the same place (worst %.4f m)" % worst)
	var openings: Array = sets[index].openings
	var hidden := true
	for opening: Dictionary in openings:
		var target: Node = (house.doors if opening.kind == "door" else house.windows).get(opening.label)
		if target != null and target.is_in_group(LootApi.GROUP_TARGETS): hidden = false
	_check(hidden, "behind the boards the doors and windows cannot be used (%d openings)" % openings.size())

	# A body to do the work.
	var body := CharacterBody3D.new()
	body.name = "Tester"
	var capsule := CollisionShape3D.new()
	capsule.shape = CapsuleShape3D.new()
	body.add_child(capsule)
	root.add_child(body)
	# The front door if there is one, else the first opening.
	var door: Dictionary = openings[0]
	for opening: Dictionary in openings:
		if opening.kind == "door":
			door = opening
			break
	var mine: Array = []
	for node: Node in nodes:
		if node.board.opening == door.name: mine.append(node)
	var free_board: Node = null
	var covered: Node = null
	for node: Node in mine:
		if not node.blocked() and free_board == null: free_board = node
		if node.blocked() and covered == null: covered = node
	_stand(body, free_board)
	await physics_frame
	_check(free_board.interaction_distance(body) < INF, "standing in front of the door, a board is in reach (%.2f m)" % free_board.interaction_distance(body))
	body.set_meta("has_crowbar", false)
	var got := 0.0
	for tick: int in 150:
		got = free_board.hold_interact(body, DT)
		await physics_frame
	_check(got == 0.0 and is_instance_valid(free_board) and entries.is_on(free_board.board) and str(free_board.interaction_prompt(body)).contains("crowbar"), "without a crowbar 2.5 s of holding does nothing, and it says a crowbar is needed")
	if covered != null:
		_arm(body)
		_stand(body, covered)
		var c_got := 0.0
		for tick: int in 120:
			c_got = covered.hold_interact(body, DT)
			await physics_frame
		_check(c_got == 0.0 and entries.is_on(covered.board) and str(covered.interaction_prompt(body)).contains("nailed over"), "a board with another nailed over it will not come first (%s)" % covered.board.slot)
	else:
		print("ENTRY_INFO no covered board on %s" % door.name)
	_arm(body)
	_stand(body, free_board)
	var wear_before := _durability()
	var ticks := 0
	var first_board_key: String = free_board.key
	var falling_before: int = entries.fallen.get_child_count()
	while is_instance_valid(free_board) and entries.is_on(free_board.board) and ticks < 400:
		free_board.hold_interact(body, DT)
		ticks += 1
		await physics_frame
	var took := float(ticks) * DT
	_check(absf(took - float(LootApi.SECONDS.board)) < 0.06 and not entries.is_on({"box": index, "slot": str(first_board_key).get_slice(":", 1)}), "with a crowbar a board came off after %.2f s of holding (rule %.1f s), and the store says it is off" % [took, float(LootApi.SECONDS.board)])
	_check(entries.fallen.get_child_count() == falling_before + 1, "it fell off the wall as a loose board")
	if wear_before >= 0.0:
		var wear_after := _durability()
		_check(absf((wear_before - wear_after) - float(LootApi.WEAR.board)) < 0.002, "the crowbar in the inventory lost one board's wear: %.3f -> %.3f (rule %.2f)" % [wear_before, wear_after, float(LootApi.WEAR.board)])
	await create_timer(0.1).timeout
	var look_after := BoardSet.triangles((look.get_node("LootBoards") as MeshInstance3D).mesh)
	_check(look_after < look_tris, "the hidden look lost the same board at once (%d -> %d triangles)" % [look_tris, look_after])
	# Off with the rest of the door's boards, top ones first.
	var guard := 0
	while guard < 40:
		guard += 1
		var next: Node = null
		for child: Node in house.get_children():
			if str(child.name).begins_with("Board_") and child.is_in_group(LootApi.GROUP_BOARDS) and child.board.opening == door.name and not child.blocked():
				next = child
				break
		if next == null: break
		_stand(body, next)
		var k := 0
		while is_instance_valid(next) and next.is_in_group(LootApi.GROUP_BOARDS) and k < 400:
			next.hold_interact(body, DT)
			k += 1
			await physics_frame
	var target: Node = (house.doors if door.kind == "door" else house.windows).get(door.label)
	var left: int = 0
	for board: Dictionary in sets[index].boards:
		if board.opening == door.name and entries.is_on(board): left += 1
	_check(left == 0 and target != null and target.is_in_group(LootApi.GROUP_TARGETS), "every board of %s came off one by one and the %s can be used again" % [door.name, door.kind])
	# Far and back.
	var remaining := 0
	for board: Dictionary in sets[index].boards:
		if entries.is_on(board): remaining += 1
	# (The house only goes back to its far look once the player has walked off: the boards have landed.)
	await create_timer(2.0).timeout
	world._to_look(index, 0)
	await physics_frame
	world._to_full(index)
	await physics_frame
	house = world.houses[index]
	var again := 0
	for child: Node in house.get_children():
		if str(child.name).begins_with("Board_"): again += 1
	target = (house.doors if door.kind == "door" else house.windows).get(door.label)
	_check(again == remaining and target.is_in_group(LootApi.GROUP_TARGETS), "after going far and coming back the house has its %d remaining boards and the opened %s is still usable" % [again, door.kind])
	await create_timer(1.0).timeout
	var frozen := 0
	var on_ground := 0
	for loose: Node in entries.fallen.get_children():
		if (loose as RigidBody3D).freeze: frozen += 1
		var p := (loose as Node3D).global_position
		if p.y - map.ground_height(p.x, p.z) < 0.6: on_ground += 1
		else: print("ENTRY_INFO loose board %s rests %.2f m above the ground at %s" % [loose.name, p.y - map.ground_height(p.x, p.z), str(p)])
	_check(frozen == entries.fallen.get_child_count() and on_ground == frozen, "the loose boards came to rest on the ground and were left there (%d of %d)" % [on_ground, entries.fallen.get_child_count()])
	body.queue_free()


## A crowbar for the tester: in the slice's inventory when part B is installed, else the old flag.
func _arm(body: Node3D) -> void:
	body.set_meta("has_crowbar", true)
	var bag := get_first_node_in_group(LootApi.GROUP_INVENTORY)
	if bag != null and int(bag.tool_tier()) < LootApi.TIER_CROWBAR: bag.add_item(LootApi.item(LootApi.CROWBAR, 1, 1.0))


## The durability of the crowbar in the inventory, or -1 with no inventory.
func _durability() -> float:
	var bag := get_first_node_in_group(LootApi.GROUP_INVENTORY)
	if bag == null: return -1.0
	for entry: Dictionary in bag.entries:
		if str(entry.get("id", "")) == LootApi.CROWBAR: return float(entry.get("durability", -1.0))
	return -1.0


func _stand(body: CharacterBody3D, board: Node) -> void:
	var xf: Transform3D = board.global_transform
	var out := Vector3(xf.basis.z.x, 0, xf.basis.z.z).normalized()
	var feet := xf.origin + out * 0.7
	feet.y = xf.origin.y - 1.1
	body.global_position = feet


# ---- open windows ---------------------------------------------------------------------------

func _windows() -> void:
	var rooms: Array = entries.rooms
	_check(rooms.size() == entries.WINDOWS.size(), "%d of %d open windows built: %s" % [rooms.size(), entries.WINDOWS.size(), JSON.stringify(entries.report.windows)])
	await physics_frame
	await physics_frame
	var space := map.get_world_3d().direct_space_state
	var holder := Node3D.new()
	root.add_child(holder)
	for room: Dictionary in rooms:
		var rep: Dictionary = room.report
		var index := int(rep.box)
		var sill: Vector3 = room.sill_world
		var out: Vector3 = room.out
		var along: Vector3 = room.along
		var open_u := float(room.open_u) - float(rep.at)
		_check(not map.is_box_drawn(index), "%d: the map's own box is out of the picture (drawn again with the hole)" % index)
		var through := _ray(space, sill + along * open_u + out * 1.0 + Vector3.UP * 0.6, sill + along * open_u - out * 2.0 + Vector3.UP * 0.6)
		_check(through.is_empty() or (through.position as Vector3).distance_to(sill + along * open_u) > 1.5, "%d: through the open half the way is clear into the room" % index)
		var closed := _ray(space, sill - along * open_u + out * 1.0 + Vector3.UP * 0.6, sill - along * open_u - out * 2.0 + Vector3.UP * 0.6)
		_check(not closed.is_empty() and (closed.position as Vector3).distance_to(sill - along * open_u + Vector3.UP * 0.6) < 0.25, "%d: the closed half (the two sashes) stops a body" % index)
		var beside := _ray(space, sill + along * 1.4 + out * 1.0 + Vector3.UP * 0.6, sill + along * 1.4 - out * 2.0 + Vector3.UP * 0.6)
		_check(not beside.is_empty() and (beside.position as Vector3).distance_to(sill + along * 1.4 + Vector3.UP * 0.6) < 0.05, "%d: beside the window the wall is solid at its face" % index)
		var inside := sill + along * open_u - out * 1.2 + Vector3.UP * 0.3
		var fq := PhysicsRayQueryParameters3D.create(inside, inside + Vector3.DOWN * 3.0, 1)
		var floor_hit := space.intersect_ray(fq)
		var floor_ok := not floor_hit.is_empty() and absf((floor_hit.position as Vector3).y - (sill.y - 0.9)) < 0.05
		_check(floor_ok, "%d: a floor inside the room, 0.9 m under the sill" % index)
		# The roof next door: build the neighbouring kit houses and look down from outside.
		for other: int in world.candidates:
			var ob: Array = map.data.boxes[other]
			if Vector2(float(ob[0]) - sill.x, float(ob[2]) - sill.z).length() > 14.0: continue
			var plan: Dictionary = world.site(other)
			if not bool(plan.ok): continue
			var h: Node3D = HouseKit.build(plan.spec, false)
			h.transform = plan.frame
			holder.add_child(h)
		await physics_frame
		await physics_frame
		space = map.get_world_3d().direct_space_state
		var best := INF
		for gap: float in [0.4, 0.6, 0.8]:
			var p := sill + along * open_u + out * gap
			var hit := _ray(space, p + Vector3.UP * 0.5, p + Vector3.DOWN * 4.0)
			if not hit.is_empty(): best = minf(best, sill.y - (hit.position as Vector3).y)
		_check(best >= 0.9 and best <= 2.4, "%d: the roof next door is %.2f m under the sill, within 0.8 m of the wall (a climb-up from a stand reaches 2.6 m)" % [index, best])
		print("ENTRY_INFO window %d: %s" % [index, JSON.stringify(rep)])
		for child: Node in holder.get_children(): child.free()


## (The map's grey stand-in boxes are left out: a kit house near the player is its full house,
## and the world takes its box away then; this probe builds the full houses it needs itself.)
func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = [map.solids.get_rid()]
	return space.intersect_ray(q)
