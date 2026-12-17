extends SceneTree
## Part B of the Map 1 loot slice, checked in a small yard (no map build): Map 1's host for the
## game's one inventory (the cargo, its cells and kilograms, the existing cargo and container
## screens), the tool contract other parts call, the crowbar's wear (owner: about 50 kills, a
## board one kill, a lock two), the repair kit, no heavy bar in the V cycle, the respawn rule,
## the crowbar in the hand and its swing, gloves on the gun's hands across a gun change, bleeding.
##   godot --headless --path . --script res://tests/probe_loot_items.gd
##   godot --fixed-fps 60 --path . --script res://tests/probe_loot_items.gd -- --shots=<dir>   (also pictures)
## Prints PROBE_LOOT_ITEMS <passed>/<total> and exits 1 on any failure.

const LootApi = preload("res://scripts/loot/loot_api.gd")
const Items = preload("res://scripts/loot/items/item_db.gd")
const Door = preload("res://scripts/interior_kit/door.gd")
const InventoryPanel = preload("res://scripts/extraction_inventory.gd")
const LootPanel = preload("res://scripts/extraction_loot_panel.gd")
const LootContainer = preload("res://scripts/loot/furnish/loot_container.gd")
const Rolls = preload("res://scripts/loot/furnish/loot_rolls.gd")

var passed := 0
var failed := 0
var map: Node3D
var player: Node3D
var loot: Node3D
var bag: Node
var screen: Node
var hold: Node
var gloves: Node
var bleeding: Node
var shots := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func frames(n: int) -> void:
	for i: int in n:
		await physics_frame
		await process_frame


## A stand-in for map1_blockout.gd: the two things the inventory uses from it.
func _stub_map() -> Node3D:
	var script := GDScript.new()
	script.source_code = "extends Node3D\nvar player: Node3D\nvar carried: Array[Dictionary] = []\nvar _carried_index := -1\n"
	script.reload()
	var made := Node3D.new()
	made.set_script(script)
	return made


## A container as part A will make one: the contract only.
class TestBox extends StaticBody3D:
	var contents: Array = []
	var lock_tier := 0
	func loot_key() -> String: return "h0:c0"
	func loot_title() -> String: return "Kitchen drawer"
	func loot_contents() -> Array: return contents
	func loot_take(index: int) -> Dictionary:
		if index < 0 or index >= contents.size(): return {}
		var out: Dictionary = contents[index]
		contents.remove_at(index)
		return out


## Something to hit that counts the blows (a zombie answers the same call).
class Dummy extends StaticBody3D:
	var blows: Array[float] = []
	func receive_bullet_hit(damage: float, _attacker: Object, _at: Vector3, _way: Vector3) -> bool:
		blows.append(damage)
		return true


func run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.size = Vector2i(1600, 900)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(40, 1, 40)
	floor_mesh.mesh = bm
	floor_body.add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -35, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	# A sky, so steel has something to reflect, as it does in the city.
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = e
	world.add_child(env)
	map = _stub_map()
	world.add_child(map)
	loot = LootApi.install(map)
	player = load("res://scripts/player.gd").new()
	player.set("extraction_mode", false)
	player.position = Vector3(0, 0.2, 0)
	map.set("player", player)
	world.add_child(player)
	await frames(30)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set("test_input_override", true)
	player.apply_weapon_loadout("akane", {"optic": "", "ammo": 17, "reserve": 51, "chambered": true})
	map.carried.append({"id": "akane", "optic": "", "ammo": 17, "reserve": 51, "chambered": true})
	map._carried_index = 0
	await frames(60)
	bag = get_first_node_in_group(LootApi.GROUP_INVENTORY)
	screen = get_first_node_in_group(LootApi.GROUP_UI)
	gloves = loot.find_child("Gloves", true, false)
	bleeding = loot.find_child("Bleeding", true, false)
	hold = player.get("camera").find_child("LootToolHold", false, false)
	check(bag != null and screen == bag and gloves != null and bleeding != null, "installer: one inventory node (both the contract and the screens), gloves and bleeding are under the Loot node")
	check(hold != null, "installer: the bar-in-hand hangs on the player's camera once he exists")
	check((loot.get_meta("report") as Dictionary).has("items"), "LootApi.install ran part B's installer and kept its report")
	check(not ResourceLoader.exists("res://scripts/loot/items/loot_screen.gd"), "the slice's own bag screen is retired (one inventory, not two)")
	await _bag_checks()
	await _tool_checks()
	await _screen_checks()
	await _respawn_checks(world)
	await _hold_checks(world)
	await _glove_checks()
	await _bleed_checks()
	print("PROBE_LOOT_ITEMS %d/%d" % [passed, passed + failed])
	quit(1 if failed > 0 else 0)


func _bag_checks() -> void:
	var missing: Array[String] = []
	for id: String in LootApi.PLACEABLE:
		if not Items.has(id): missing.append(id)
	check(missing.is_empty(), "every placeable id has a record in the game's one catalogue (extraction_loot_containers.gd) %s" % [missing])
	check(not LootApi.PLACEABLE.has(LootApi.HEAVY_BAR), "the heavy bar is not placeable in this slice")
	check(int(bag.capacity()) == 13 and is_equal_approx(float(bag.cargo_limit_kg()), 20.0), "the cargo is the game's own rule: %d cells from the outfit's pockets, %.0f kg" % [int(bag.capacity()), float(bag.cargo_limit_kg())])
	check(bag.add_item(LootApi.item("bandage", 7)) == 7 and bag.count_of("bandage") == 7, "seven bandages taken, one cargo record each, as the raid keeps them")
	check(int(bag.cargo_cells_used()) == 7, "they fill seven cells (%d)" % int(bag.cargo_cells_used()))
	var water_room: int = bag.room_for(LootApi.item("bottled_water_closed", 20))
	var took: int = bag.add_item(LootApi.item("bottled_water_closed", 20))
	check(took == water_room and took > 0 and took < 20 and int(bag.cargo_cells_used()) <= int(bag.capacity()), "the cells stop it: %d of 20 bottles taken (%d of %d cells)" % [took, int(bag.cargo_cells_used()), int(bag.capacity())])
	check(bag.add_item(LootApi.item("bottled_water_closed", 1)) == 0 and not str(bag.refused).is_empty(), "a full cargo refuses, and says why (%s)" % str(bag.refused))
	check(bag.remove("bottled_water_closed", 99) == took, "taking them all back out")
	bag.remove("bandage", 5)
	check(bag.add_item(LootApi.item("weapon_akane")) == 0, "a second AKANE is refused (he carries one)")
	check(bag.add_item(LootApi.item("ammo_556x45", 2)) == 2 and bag.count_of("ammo_556x45") == 2, "rounds for a gun he does not carry wait in the cargo")
	check(bag.add_item(LootApi.item("weapon_raiden_r56")) == 1, "a RAIDEN found is taken")
	var record: Dictionary = {}
	for one: Dictionary in map.carried: if str(one.id) == "raiden_r56": record = one
	check(not record.is_empty() and int(record.reserve) == 40 and int(record.ammo) == 0 and bag.count_of("ammo_556x45") == 0, "it joins the guns Y changes between, empty, with the 40 rounds from the cargo as its spare")
	var before := int(player.get("reserve"))
	bag.add_item(LootApi.item("ammo_9x19", 2))
	check(int(player.get("reserve")) == before + 30, "boxes for the gun in his hands go straight to its spare rounds (+30)")


func _tool_checks() -> void:
	await frames(2)
	check(bag.tool_tier() == LootApi.TIER_NONE and not bool(player.get_meta("has_crowbar", false)), "no bar: tier none, and the door's has_crowbar flag is off")
	check(LootApi.tool_tier(player) == LootApi.TIER_NONE, "LootApi.tool_tier asks the inventory")
	bag.add_item(LootApi.item("crowbar", 1, 1.0))
	await frames(2)
	check(bag.tool_tier() == LootApi.TIER_CROWBAR and bool(player.get_meta("has_crowbar", false)), "a crowbar: tier 1, and the inventory sets has_crowbar for door.gd")
	check(Door.has_crowbar(player), "interior_kit/door.gd sees the crowbar with no change to it")
	check(is_equal_approx(LootApi.job_seconds(player, "board"), 1.6), "a board takes 1.6 s with the crowbar")
	check(is_equal_approx(float(LootApi.WEAR.board), float(LootApi.KILL_WEAR)) and is_equal_approx(float(LootApi.WEAR.lock), 2.0 * float(LootApi.KILL_WEAR)) and is_equal_approx(float(LootApi.KILL_WEAR), 0.02),
		"wear from one place: a kill 0.02, a board one kill, a lock two kills, a hit %.4f" % float(LootApi.WEAR.melee_hit))
	var boards := 0
	var broke_on := -1
	for n: int in 80:
		boards += 1
		if not LootApi.wear_tool(player, "board"):
			broke_on = boards
			break
	await frames(2)
	check(broke_on == 50, "a crowbar lasts 50 boards, a kill's wear each (broke on board %d)" % broke_on)
	check(bag.tool_tier() == LootApi.TIER_NONE and not bool(player.get_meta("has_crowbar", false)) and not bag.has_item("crowbar"), "the broken bar is gone, the tier and the flag with it")
	bag.add_item(LootApi.item("crowbar", 1, 1.0))
	var hits := 0
	var hit_broke := -1
	var index: int = bag.tool_index()
	for n: int in 400:
		hits += 1
		if not bag.wear_entry(index, "melee_hit"):
			hit_broke = hits
			break
	check(hit_broke >= 224 and hit_broke <= 226, "and about 225 hits that land, 50 kills of 4.5 hits (broke on hit %d)" % hit_broke)
	bag.add_item(LootApi.item("crowbar", 1, 1.0))
	LootApi.wear_tool(player, "lock")
	check(is_equal_approx(float(bag.bag[bag.tool_index()].durability), 0.96), "forcing a lock costs two kills' wear (1.00 -> %.2f)" % float(bag.bag[bag.tool_index()].durability))
	bag.remove("crowbar", 9)
	# The heavy bar: not placed, and not offered by V unless it is the one in the hands.
	bag.bag.append({"id": LootApi.HEAVY_BAR, "title": "Forcible-entry bar", "value": 0, "mass_kg": 5.2, "count": 1, "durability": 1.0})
	bag.add_item(LootApi.item("crowbar", 1, 0.4))
	var offered: Array[String] = []
	for n: int in bag.bar_indices(): offered.append(str(bag.bag[n].id))
	check(offered == [LootApi.CROWBAR], "V offers only the crowbar, not a heavy bar he is not holding (%s)" % [offered])
	for n: int in range(bag.bag.size() - 1, -1, -1): if str(bag.bag[n].id) == LootApi.HEAVY_BAR: bag.bag.remove_at(n)
	# The repair kit: back 30 % of the wear, never a new bar.
	bag.add_item(LootApi.item(LootApi.CROWBAR_REPAIR_KIT))
	var kit := -1
	for n: int in bag.bag.size(): if str(bag.bag[n].id) == LootApi.CROWBAR_REPAIR_KIT: kit = n
	check(kit >= 0 and bag.repair_crowbar(kit), "the repair kit mends the crowbar")
	var mended := -1.0
	for one: Dictionary in bag.bag: if str(one.id) == LootApi.CROWBAR: mended = float(one.durability)
	check(is_equal_approx(mended, 0.4 + 0.6 * LootApi.REPAIR_SHARE) and bag.count_of(LootApi.CROWBAR_REPAIR_KIT) == 0, "a 40 %% crowbar comes back to %.0f %% (30 %% of its wear), and the kit is used" % (mended * 100.0))
	bag.remove("crowbar", 9)
	bag.add_item(LootApi.item("crowbar", 1, 0.6))


func _screen_checks() -> void:
	var box := TestBox.new()
	box.contents = [LootApi.item("canned_mackerel", 2), LootApi.item("gloves_leather"), LootApi.item("adhesive_plasters", 1)]
	map.add_child(box)
	LootApi.open_container(player, box)
	var panels := bag.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n.get_script() == LootPanel)
	check(bag.is_open() and bag.container == box and panels.size() == 1, "a searched container opens on the game's own container screen (extraction_loot_panel.gd)")
	check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "the mouse is free while it is open (and a test never captures it)")
	var got: int = bag.take_all()
	check(got == 3 and box.contents.is_empty(), "take all empties it (%d lines)" % got)
	check(bag.count_of("canned_mackerel") == 2 and bag.has_item("gloves_leather"), "and everything is in the cargo")
	check(not bag.is_open(), "an emptied container's screen closes")
	box.contents = [LootApi.item("weapon_akane")]
	LootApi.open_container(player, box)
	check(not bag.take(0) and box.contents.size() == 1, "an item the inventory cannot take is left where it was, never half taken")
	bag.close()
	check(not bag.is_open(), "closing it")
	box.queue_free()
	# The cargo screen: the game's FIELD KIT screen, fed from the same records.
	bag.open_bag()
	await frames(3)
	var screens := bag.find_children("*", "VBoxContainer", true, false).filter(func(n: Node) -> bool: return n.get_script() == InventoryPanel)
	check(screens.size() == 1 and int((screens[0] as Node).get("entries").size()) == bag.bag.size(), "I: the game's own inventory screen (extraction_inventory.gd) opens on the cargo (%d records)" % bag.bag.size())
	var at := -1
	for n: int in bag.bag.size(): if str(bag.bag[n].id) == LootApi.CROWBAR: at = n
	var actions: Array = bag.item_actions({"bag_index": at})
	check(not actions.is_empty() and str(actions[0][1]).begins_with("loot_hold:"), "the crowbar's page offers HOLD (%s)" % [actions])
	if not shots.is_empty():
		await frames(4)
		await _shot("inventory_screen")
	bag.close()
	await frames(2)
	check(not bag.is_open() and bag.find_children("*", "VBoxContainer", true, false).filter(func(n: Node) -> bool: return n.get_script() == InventoryPanel and not n.is_queued_for_deletion()).is_empty(), "I again: it closes")


## The owner's respawn rule: a cleared container fills again only when nobody has been within
## 240 m of it for 14 minutes; otherwise taken stays taken.
func _respawn_checks(world: Node3D) -> void:
	LootApi.clock = 5000.0
	var entry := {"slot": "c0", "kind": "fridge", "title": "Fridge", "size": Vector3(0.6, 1.6, 0.06), "at": Vector3(2, 1, 2), "yaw": 0.0, "lock_tier": 0,
		"items": [LootApi.item("bottled_water_closed", 1)]}
	var fridge: Node3D = LootContainer.make(90001, entry)
	world.add_child(fridge)
	var key: String = fridge.loot_key()
	var state: Dictionary = {"searched": true}
	LootApi.set_state(key, state)
	fridge.loot_take(0)
	check(fridge.loot_contents().is_empty(), "the fridge is emptied")
	var near: Array = [player.global_position]
	var far: Array = [player.global_position + Vector3(1000, 0, 0)]
	LootApi.respawn_tick(near)
	LootApi.clock = 5000.0 + 3600.0
	LootApi.respawn_tick(near)
	check(fridge.loot_contents().is_empty() and LootApi.generation(key) == 0, "an hour with the player near: taken stays taken")
	LootApi.respawn_tick(near)
	LootApi.clock += 13.0 * 60.0
	LootApi.respawn_tick(far)
	check(LootApi.generation(key) == 0, "13 minutes with nobody within 240 m: still empty")
	LootApi.clock += 61.0
	var refilled: Array[String] = LootApi.respawn_tick(far)
	var expect: Array = Rolls.roll("fridge", LootApi.refill_dice(key)).map(func(one: Dictionary) -> String: return str(one.id))
	var now: Array = fridge.loot_contents().map(func(one: Dictionary) -> String: return str(one.id))
	check(refilled.has(key) and LootApi.generation(key) == 1 and not fridge.searched() and now == expect, "14 minutes alone: it refills with a fresh roll from its own seed (%s)" % [now])
	LootApi.clock = -1.0
	fridge.queue_free()


func _hold_checks(world: Node3D) -> void:
	var dummy := Dummy.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	shape.shape = capsule
	dummy.add_child(shape)
	world.add_child(dummy)
	var cam: Camera3D = player.get("camera")
	dummy.global_position = cam.global_position - cam.global_transform.basis.z * 1.1 - Vector3.UP * 0.6
	await frames(3)
	check(hold.draw("crowbar"), "V: the crowbar comes out")
	await frames(40)
	var posture: Node3D = player.get("weapon_posture")
	check(bool(player.get("weapon_input_locked")) and posture != null and not posture.visible, "the gun is put out of sight and its trigger locked")
	# The fist closes on the shaft: the hole of the fist is where the bar's grip is.
	var skeleton: Skeleton3D = hold.get("_skeleton")
	var hand: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(hold.B_HAND))
	var fist: Vector3 = skeleton.global_transform * (hand * (hold.get("_grip_in_hand") as Transform3D)).origin
	var bar: MeshInstance3D = hold.get("_bar")
	check(float(hold.thumb_fit_mm) >= 0.0 and float(hold.thumb_fit_mm) < 35.0, "the thumb closes over the shaft (tip %.1f mm from its place)" % float(hold.thumb_fit_mm))
	check(fist.distance_to(bar.global_position) < 0.004, "the fist is closed round the bar's grip (%.1f mm off)" % (fist.distance_to(bar.global_position) * 1000.0))
	var wrist: Vector3 = skeleton.global_transform * hand.origin
	var on_screen := not cam.is_position_behind(bar.global_position + bar.global_transform.basis.y * 0.25) and Rect2(Vector2.ZERO, Vector2(root.size)).has_point(cam.unproject_position(bar.global_position + bar.global_transform.basis.y * 0.25))
	check(on_screen, "the bar's upper half is in view")
	var elbow: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(hold.B_FORE)).origin
	var shoulder: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(hold.B_UPPER)).origin
	var l1: float = (hold.get("_rest")[hold.B_UPPER] as Transform3D).origin.distance_to((hold.get("_rest")[hold.B_FORE] as Transform3D).origin)
	check(absf(shoulder.distance_to(elbow) - l1) < 0.002 and (cam.global_transform.affine_inverse() * elbow).y < (cam.global_transform.affine_inverse() * wrist).y + 0.05, "the arm keeps its length and the elbow hangs below the wrist")
	if not shots.is_empty():
		await _shot("crowbar_rest")
		# Close-ups of the grip from three sides, with the viewmodel layer in view.
		var probe := Camera3D.new()
		probe.top_level = true
		probe.fov = 30.0
		probe.near = 0.01
		probe.cull_mask = cam.cull_mask
		root.add_child(probe)
		var grip_at: Vector3 = bar.global_position
		var views := {"grip_front": cam.global_transform.basis * Vector3(0.0, 0.05, -0.32), "grip_outside": cam.global_transform.basis * Vector3(0.32, 0.02, 0.0),
			"grip_inside": cam.global_transform.basis * Vector3(-0.30, 0.06, -0.06), "grip_below": cam.global_transform.basis * Vector3(0.05, -0.30, -0.05)}
		for view: String in views:
			probe.global_position = grip_at + views[view]
			probe.look_at(grip_at, cam.global_transform.basis.y if view != "grip_below" else -cam.global_transform.basis.z)
			probe.current = true
			await frames(3)
			await _shot(view)
		cam.current = true
		probe.queue_free()
	var start: float = bag.entries[hold.held_index()].durability
	check(hold.swing(), "left mouse: a swing starts")
	var apart := 0.0
	for f: int in 30:
		await frames(1)
		var h: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(hold.B_HAND))
		apart = maxf(apart, (skeleton.global_transform * (h * (hold.get("_grip_in_hand") as Transform3D)).origin).distance_to(bar.global_position))
		if not shots.is_empty() and f == 5: await _shot("crowbar_windup")
		if not shots.is_empty() and float(hold.get("_swing")) >= 0.27 and float(hold.get("_swing")) < 0.5 and not FileAccess.file_exists(shots.path_join("crowbar_strike.png")): await _shot("crowbar_strike")
	await frames(24)
	check(apart < 0.004, "through the whole swing the fist never leaves the bar (worst %.1f mm)" % (apart * 1000.0))
	check(dummy.blows.size() == 1 and is_equal_approx(dummy.blows[0], 35.0), "the blow lands once, 35 damage (%s)" % [dummy.blows])
	var after: float = bag.entries[hold.held_index()].durability
	check(is_equal_approx(start - after, float(LootApi.WEAR.melee_hit)), "the hit wears the bar by %.4f, a 225th of it (%.4f)" % [float(LootApi.WEAR.melee_hit), start - after])
	check(not hold.draw("forcible_entry_bar"), "there is no heavy bar to draw")
	# A bar worn to nothing on a blow leaves the hands.
	bag.entries[hold.held_index()]["durability"] = 0.003
	hold.swing()
	await frames(60)
	check(not bool(hold.drawn) and not bag.has_item("crowbar") and not bool(player.get("weapon_input_locked")), "a crowbar that gives out on a blow is gone; the gun comes back")
	await frames(30)
	check(posture.visible, "and the gun is in sight again")
	dummy.queue_free()
	bag.add_item(LootApi.item("crowbar", 1, 0.9))


func _glove_checks() -> void:
	var at := -1
	for n: int in bag.entries.size(): if str(bag.entries[n].id) == "gloves_leather": at = n
	check(at >= 0 and bag.wear_gloves_at(at), "the leather gloves go on")
	for f: int in 90:
		await frames(1)
		if gloves.gun_glove() == "gloves_leather": break
	check(gloves.gun_glove() == "gloves_leather", "the gun's hands wear them (%s)" % gloves.last_route)
	check(is_equal_approx(bag.tool_seconds(1.6), 1.6 * 0.95), "leather grips a bar a little quicker (x0.95)")
	player.apply_weapon_loadout("raiden_r56", {"optic": "", "ammo": 30, "reserve": 60, "chambered": true})
	var vm_before: Node = player.get("uzi_viewmodel")
	for f: int in 180:
		await frames(1)
		if not bool(player.get("weapon_transition_pending")) and gloves.gun_glove() == "gloves_leather": break
	check(player.get("uzi_viewmodel") == vm_before and gloves.gun_glove() == "gloves_leather", "after a gun change the new gun's hands wear them too (%s)" % gloves.last_route)
	var arms: Node3D = hold.get("_arms")
	var shells := 0
	for found: Node in arms.find_children("*", "MeshInstance3D", true, false):
		var m := found as MeshInstance3D
		if m.mesh != null and str(m.mesh.resource_name) == "Glove_gloves_leather" and not m.is_queued_for_deletion(): shells += 1
	check(shells == 1, "and so do the hands that hold the bar, one pair (%d)" % shells)
	# Changing gloves leaves one pair on, not two.
	bag.add_item(LootApi.item("gloves_winter"))
	for n: int in bag.entries.size(): if str(bag.entries[n].id) == "gloves_winter": bag.wear_gloves_at(n); break
	await frames(30)
	var pairs := 0
	for found: Node in arms.find_children("*", "MeshInstance3D", true, false):
		var m := found as MeshInstance3D
		if m.mesh != null and str(m.mesh.resource_name).begins_with("Glove_") and not m.is_queued_for_deletion(): pairs += 1
	check(pairs == 1 and gloves.gun_glove() == "gloves_winter", "changing gloves leaves one pair on the hands (%d, gun: %s)" % [pairs, gloves.gun_glove()])
	bag.take_off_gloves()
	await frames(30)
	check(gloves.gun_glove() == "", "gloves off: bare hands again")
	for n: int in bag.entries.size(): if str(bag.entries[n].id) == "gloves_leather": bag.wear_gloves_at(n); break
	await frames(30)
	if not shots.is_empty():
		hold.draw("crowbar")
		await frames(40)
		await _shot("crowbar_leather_gloves")
		for id: String in ["gloves_tactical", "gloves_winter", "gloves_work_thin"]:
			bag.add_item(LootApi.item(id))
			for n: int in bag.entries.size(): if str(bag.entries[n].id) == id: bag.wear_gloves_at(n); break
			await frames(20)
			await _shot("crowbar_" + id)
		hold.holster()
		await frames(40)
		await _shot("rifle_gloves")


func _bleed_checks() -> void:
	bleeding.bleed = 1
	var before := float(player.get("health"))
	await frames(120)
	var lost := before - float(player.get("health"))
	check(lost > 0.3 and lost < 0.7, "a light bleed takes about 0.22 health a second (%.2f in 2 s)" % lost)
	var bandages: int = bag.count_of("bandage")
	check(bleeding.treat() and str(bleeding.treating) == "bandage", "H: a bandage goes on")
	await frames(200)
	check(int(bleeding.bleed) == 0 and bag.count_of("bandage") == bandages - 1, "after 3 s the bleeding stops and one bandage is used")
	bleeding.bleed = 2
	bag.remove("tourniquet", 9)
	check(not bleeding.treat(), "a heavy bleed is not stopped by a bandage")
	bag.add_item(LootApi.item("tourniquet"))
	check(bleeding.treat() and str(bleeding.treating) == "tourniquet", "a tourniquet is used for it")
	await frames(320)
	check(int(bleeding.bleed) == 0, "and stops it")
	var hits := 0
	for n: int in 30:
		player.set("health", 100.0)
		player.call("take_damage", 5.0)
		if int(bleeding.bleed) > 0: hits += 1
		bleeding.bleed = 0
	check(hits > 4 and hits < 22, "a zombie's blow opens a wound some of the time (%d of 30)" % hits)


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null: return
	DirAccess.make_dir_recursive_absolute(shots)
	image.save_png(shots.path_join(label + ".png"))
	print("SHOT ", shots.path_join(label + ".png"))
