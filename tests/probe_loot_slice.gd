extends SceneTree
## The whole Map 1 loot slice working together, as "Play Zombie Fight.cmd" builds it (headless):
##   godot --headless --path . --script res://tests/probe_loot_slice.gd -- --spawn=100,448.5,-90 --zombies=1 --guns=raiden_r56:eotech_exps3,akane:rmr,hayate:sb_pm2_3_12
## The three parts (furnish A, items B, entries C) all installed on one map with the real player.
## Then what the owner will do: stand in a house in front of a container and find it is what the
## map's own E loop picks, search it and take what is in it, find a crowbar in a store room, take
## food, water and a bandage from a kitchen, prise a board off a boarded house with the crowbar
## (the bar wears), draw the crowbar and hit a zombie with it, wear gloves on the gun's hands.
## Prints SLICE_ lines and SLICE_DONE; exits 1 on any failure.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const LootApi := preload("res://scripts/loot/loot_api.gd")
const Furnish := preload("res://scripts/loot/furnish/map1_house_furnish.gd")

var passed := 0
var failed := 0
var map: Node3D
var world: Node3D
var player: CharacterBody3D
var bag: Node
var screen: Node
var gloves: Node
var hold: Node
var entries: Node
var _why := ""


func _initialize() -> void:
	_run.call_deferred()
	# A script error stops _run but not the game: leave rather than sit there.
	create_timer(420.0).timeout.connect(func() -> void:
		print("SLICE_FAIL the probe did not finish (a script error above?)")
		failed += 1
		_done())


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("SLICE_%s %s" % ["PASS" if ok else "FAIL", text])


func _done() -> void:
	print("SLICE_DONE passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _frames(n: int) -> void:
	for i: int in n: await physics_frame


func _run() -> void:
	var started := Time.get_ticks_msec()
	map = Blockout.new()
	root.add_child(map)
	await _frames(4)
	world = map.world
	player = map.player
	var loot: Node = map.get_node_or_null("Loot")
	var report: Dictionary = loot.get_meta("report", {}) if loot != null else {}
	_check(loot != null and report.has("items") and report.has("furnish") and report.has("entries"),
		"all three parts installed on the map: %s" % JSON.stringify(report))
	if loot == null or player == null:
		_done()
		return
	bag = loot.find_child("Inventory", true, false)
	# One inventory: the same node holds the cargo and shows the game's own screens.
	screen = bag
	gloves = loot.find_child("Gloves", true, false)
	entries = loot.get_node_or_null("Entries")
	for i: int in 30:
		if screen != null and screen.get("hold") != null: break
		await physics_frame
	hold = screen.get("hold") if screen != null else null
	_check(bag != null and hold != null and gloves != null and entries != null and not ResourceLoader.exists("res://scripts/loot/items/loot_screen.gd"), "the inventory (the game's own screens), bar-in-hand, gloves and the boarded entries are wired to the player")
	print("SLICE_INFO map and slice built in %d ms" % (Time.get_ticks_msec() - started))
	if bag == null or hold == null:
		_done()
		return
	player.set("test_input_override", true)

	# ---- the crowbar, in a store room, reached on foot --------------------------------------
	var crowbar_house: int = Furnish.CROWBAR_HOUSES[0]
	var house := await _full(crowbar_house)
	var bar_box: Node3D = null
	for box: Node3D in _containers(house):
		for one: Dictionary in box.loot_contents():
			if str(one.id) == LootApi.CROWBAR: bar_box = box
	_check(bar_box != null, "house %d has a crowbar in its %s" % [crowbar_house, bar_box.loot_title() if bar_box != null else "-"])
	if bar_box == null:
		_done()
		return
	var stood := await _stand_at(bar_box)
	_check(stood, "the player can stand in front of the %s and it is what the map's E picks" % bar_box.loot_title())
	_search(bar_box)
	_check(screen.is_open() and screen.get("container") == bar_box, "holding E searches it and the container screen opens")
	var took := int(screen.take_all())
	screen.close()
	_check(bag.has_item(LootApi.CROWBAR) and bag.tool_tier() == LootApi.TIER_CROWBAR, "take all: the crowbar is in the bag (%d things taken, tier %d)" % [took, bag.tool_tier()])

	# ---- the reach of every container in a few homes ----------------------------------------
	var total := 0
	var reached := 0
	var missed: PackedStringArray = []
	for index: int in [crowbar_house, Furnish.CROWBAR_HOUSES[1], Furnish.POLICE_HOUSE]:
		var h := await _full(index)
		for box: Node3D in _containers(h):
			total += 1
			if await _stand_at(box): reached += 1
			else:
				missed.append("%d %s" % [index, box.loot_title()])
				print("SLICE_INFO missed ", _why)
	_check(total > 0 and reached == total, "containers a player can walk up to and aim at: %d of %d (missed: %s)" % [reached, total, ", ".join(missed)])

	# ---- food, water and a bandage from homes -----------------------------------------------
	var got := {}
	for index: int in _slice_houses(30):
		var h := await _full(index)
		for box: Node3D in _containers(h):
			if box.lock_tier > LootApi.TIER_NONE: continue
			var ids: Array = box.loot_contents().map(func(e: Dictionary) -> String: return str(e.id))
			var useful := false
			for id: String in ids:
				if LootApi.FOOD.has(id) or id == "bandage": useful = true
			if not useful: continue
			_search(box)
			# Only what is wanted here: the cargo has 13 cells.
			var lines: Array = box.loot_contents()
			for n: int in range(lines.size() - 1, -1, -1):
				var id := str((lines[n] as Dictionary).id)
				if LootApi.FOOD.has(id) or id == "bandage": screen.take(n)
			screen.close()
		for id: String in LootApi.FOOD + ["bandage"]:
			if bag.has_item(id): got[id] = bag.count_of(id)
		if got.has("bandage") and got.has("bottled_water_closed") and got.size() >= 3: break
	_check(got.has("bandage") and got.size() >= 3, "food, drink and a bandage taken from home containers: %s" % JSON.stringify(got))

	# ---- a board prised off with the crowbar --------------------------------------------------
	var board_house: int = (entries.sets as Dictionary).keys()[0]
	var bh := await _full(board_house)
	var board: Node = null
	for child: Node in bh.get_children():
		if str(child.name).begins_with("Board_") and not child.blocked(): board = child; break
	_check(board != null, "boarded house %d has a board that can come off first" % board_house)
	if board != null:
		# Walk up to it from outside (a house far from the player goes back to its far-off look).
		var face: Vector3 = (board as Node3D).global_transform.basis.z
		face.y = 0.0
		face = face.normalized()
		var bp: Vector3 = (board as Node3D).global_position
		for sign: float in [1.0, -1.0]:
			var spot := bp + face * sign * 1.0
			if not world.solid_at(spot.x, spot.z):
				player.global_position = map.on_ground(spot.x, spot.z, 0.4)
				break
		player.velocity = Vector3.ZERO
		await _frames(2)
		if not is_instance_valid(board):
			bh = await _full(board_house)
			for child: Node in bh.get_children():
				if str(child.name).begins_with("Board_") and not child.blocked(): board = child; break
	if board != null and is_instance_valid(board):
		var record: Dictionary = board.board
		var before := _bar_durability()
		var tries := 0
		var done := 0.0
		while done < 1.0 and tries < 400 and is_instance_valid(board):
			done = float(board.hold_interact(player, 1.0 / 60.0))
			tries += 1
			await process_frame
		var after := _bar_durability()
		_check(done >= 1.0 and not entries.is_on(record), "holding E with the crowbar prises it off (%.1f s)" % (tries / 60.0))
		_check(absf((before - after) - float(LootApi.WEAR.board)) < 0.005, "the crowbar wore %.3f for the board (%.2f -> %.2f)" % [before - after, before, after])

	# ---- the crowbar as a melee weapon -----------------------------------------------------
	player.global_position = map.on_ground(100.0, 448.5, 0.4)
	player.velocity = Vector3.ZERO
	await _frames(3)
	hold.cycle()
	for i: int in 40: await process_frame
	_check(bool(hold.drawn) and bool(player.get("weapon_input_locked")), "V: the crowbar is in the hands and the gun is put away")
	var holder: Node = map.get("_zombie_holder")
	var zombie: Node3D = null
	if holder != null:
		for one: Node in holder.get_children():
			if one.has_method("is_alive") and one.is_alive(): zombie = one; break
	_check(zombie != null, "a zombie stands on the map")
	if zombie != null:
		var cam: Camera3D = player.get("camera")
		var ahead := -player.global_transform.basis.z
		ahead.y = 0.0
		zombie.global_position = map.on_ground(player.global_position.x + ahead.normalized().x * 1.0, player.global_position.z + ahead.normalized().z * 1.0, 0.15)
		zombie.set_physics_process(false)
		zombie.set_process(false)
		await _frames(2)
		# Aim at its chest.
		var chest := zombie.global_position + Vector3.UP * 1.2
		var head_node: Node3D = player.get("head")
		if head_node != null and cam != null:
			var to := chest - cam.global_position
			head_node.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		await _frames(2)
		var before_hits := int(hold.hits)
		var wear_before := _bar_durability()
		hold.swing()
		for i: int in 70: await process_frame
		_check(int(hold.hits) > before_hits, "left mouse: the crowbar hits the zombie (%d hit)" % (int(hold.hits) - before_hits))
		_check(_bar_durability() < wear_before, "and the blow wears the bar (%.3f -> %.3f)" % [wear_before, _bar_durability()])
		if head_node != null: head_node.rotation.x = 0.0
	hold.cycle()
	for i: int in 40: await process_frame
	_check(not bool(hold.drawn), "V again: the gun is back")

	# ---- gloves on the gun's hands ------------------------------------------------------------
	bag.add_item(LootApi.item(LootApi.GLOVES_LEATHER))
	var at := -1
	for n: int in bag.entries.size(): if str(bag.entries[n].id) == LootApi.GLOVES_LEATHER: at = n
	var worn: bool = at >= 0 and bag.wear_gloves_at(at)
	for i: int in 120:
		if gloves.gun_glove() == LootApi.GLOVES_LEATHER: break
		await process_frame
	_check(worn and gloves.gun_glove() == LootApi.GLOVES_LEATHER, "leather gloves worn show on the gun's hands (%s)" % gloves.last_route)

	_done()


# ---- helpers -----------------------------------------------------------------------------------

func _full(index: int) -> Node3D:
	await process_frame
	# Made full now and used at once: the world sends houses far from the player back to their
	# far-off look on its own clock.
	if not world.houses.has(index) or not is_instance_valid(world.houses[index]):
		world._prepare(index)
		world._to_full(index)
	return world.houses[index]


func _containers(house: Node3D) -> Array:
	var found: Array = []
	for child: Node in house.get_children():
		if child.is_in_group(LootApi.GROUP_CONTAINERS): found.append(child)
	return found


func _slice_houses(limit: int) -> Array:
	var found: Array = []
	var boxes: Array = map.data.boxes
	var order: Array = []
	for index: int in boxes.size():
		var box: Array = boxes[index]
		var gap := Vector2(float(box[0]), float(box[2])).distance_to(LootApi.SLICE_CENTRE)
		if gap <= LootApi.SLICE_RADIUS: order.append([gap, index])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for pair: Array in order:
		var spec: Dictionary = (world.call("site", int(pair[1])) as Dictionary).get("spec", {})
		if not (spec.get("containers", []) as Array).is_empty(): found.append(int(pair[1]))
		if found.size() >= limit: break
	return found


func _search(box: Node3D) -> void:
	for i: int in 600:
		if float(box.hold_interact(player, 1.0 / 60.0)) >= 1.0 or box.searched(): break
	if not screen.is_open(): box.interact(player)


func _bar_durability() -> float:
	var best := -1.0
	for one: Dictionary in bag.entries:
		if str(one.id) == LootApi.CROWBAR: best = maxf(best, float(one.get("durability", 1.0)))
	return best


## Puts the player on the floor in front of the container's face, looking at it, and asks the
## map's own E loop what it would use. Tries spots straight out from each side of the volume.
func _stand_at(box: Node3D) -> bool:
	var basis := box.global_transform.basis
	var centre := box.global_position
	var cam: Camera3D = player.get("camera")
	var head_node: Node3D = player.get("head")
	for crouch: bool in [false, true]:
		player.set("crouching", crouch)
		for way: Vector3 in [basis.z, -basis.z, basis.x, -basis.x]:
			way.y = 0.0
			if way.length() < 0.01: continue
			way = way.normalized()
			for out: float in [0.75, 1.0, 0.55, 0.4]:
				var spot := centre + way * (out + float(box.size.z) * 0.5)
				var query := PhysicsRayQueryParameters3D.create(Vector3(spot.x, centre.y + 0.6, spot.z), Vector3(spot.x, centre.y - 2.6, spot.z), 1)
				query.exclude = [player.get_rid()]
				var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
				if hit.is_empty(): continue
				player.global_position = (hit.position as Vector3) + Vector3.UP * 0.05
				player.velocity = Vector3.ZERO
				player.rotation.y = atan2(way.x, way.z)
				await _frames(20 if crouch else 2)
				# The bodycam sits ahead of the neck, so the eye moves as he looks down: aim again.
				for k: int in 6:
					if cam != null and head_node != null:
						var to := centre - cam.global_position
						player.rotation.y = atan2(-to.x, -to.z)
						head_node.rotation.x += atan2(to.y, Vector2(to.x, to.z).length()) - cam.global_rotation.x
					await _frames(3)
				var seen: Object = map._nearest_target()
				_why = "%s out %.2f: picks %s, own distance %.2f, size %s" % [box.loot_title(), out, (str(seen.name) + " " + (seen.loot_title() if seen.has_method("loot_title") else "") + " " + (str(seen.size) + " at " + str(seen.global_position - box.global_position) if "size" in seen else "")) if seen != null else "nothing", box.interaction_distance(player), str(box.size)] + _los(box)
				if seen == box:
					if head_node != null: head_node.rotation.x = 0.0
					player.set("crouching", false)
					return true
	if head_node != null: head_node.rotation.x = 0.0
	player.set("crouching", false)
	return false


func _los(box: Node3D) -> String:
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var own: Camera3D = player.get("camera")
	var from := cam.global_position
	var ray := -cam.global_transform.basis.z
	var hit: float = box._ray_hit(from, ray)
	var q := PhysicsRayQueryParameters3D.create(from, box.global_position, 1)
	q.exclude = [player.get_rid()]
	var r := player.get_world_3d().direct_space_state.intersect_ray(q)
	return " | aim hit %.2f, eye %.2f over box, flat %.2f, cams same %s, cam pitch %.0f, head %.0f, wanted %.0f, blocked by %s at %.2f" % [hit, from.y - box.global_position.y, Vector2(from.x - box.global_position.x, from.z - box.global_position.z).length(), str(cam == own), rad_to_deg(cam.global_rotation.x), rad_to_deg((player.get("head") as Node3D).rotation.x), rad_to_deg(atan2(box.global_position.y - from.y, Vector2(from.x - box.global_position.x, from.z - box.global_position.z).length())), str((r.collider as Node).name) + "/" + str((r.collider as Node).get_parent().name) if not r.is_empty() else "-", from.distance_to(r.position) if not r.is_empty() else -1.0]
