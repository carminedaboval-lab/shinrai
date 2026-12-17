extends SceneTree
## Map 1 hunger (2026-12-16), checked in a small yard (no map build): the park raid's food reserve
## (extraction_metabolism.gd), held by the loot slice's inventory node, ticked by Map 1's own
## _tick_hunger and shown as HUNGER next to HP. Starts at 100, falls, eating raises it by the item's
## own value (canned mackerel more than emergency biscuits), at 0 health drains slowly, below 20 a
## warning line.
##   godot --headless --path . --script res://tests/probe_hunger.gd
## Prints PROBE_HUNGER <passed>/<total> and exits 1 on any failure.

const LootApi = preload("res://scripts/loot/loot_api.gd")

var passed := 0
var failed := 0
var map: Node3D
var player: Node3D
var bag: Node


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func frames(n: int) -> void:
	for i: int in n:
		await physics_frame
		await process_frame


## Map 1 itself, without building the city: its _ready is skipped, its hunger code is the real one.
func _map1_without_city() -> Node3D:
	var script := GDScript.new()
	script.source_code = "extends \"res://scripts/map1/map1_blockout.gd\"\nfunc _ready() -> void:\n\tpass\n"
	script.reload()
	var made := Node3D.new()
	made.set_script(script)
	return made


## Ticks Map 1's hunger for `seconds` in 0.25 s steps, as frames would; returns food lost per minute.
func _run(seconds: float) -> float:
	var before: float = bag.metabolism.food
	var t := 0.0
	while t < seconds:
		map._tick_hunger(0.25)
		t += 0.25
	return (before - float(bag.metabolism.food)) / (seconds / 60.0)


func _index_of(id: String) -> int:
	for n: int in bag.bag.size():
		if str(bag.bag[n].id) == id: return n
	return -1


func run() -> void:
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
	map = _map1_without_city()
	world.add_child(map)
	bag = load("res://scripts/loot/items/loot_inventory.gd").new()
	bag.name = "Inventory"
	bag.map = map
	map.add_child(bag)
	player = load("res://scripts/player.gd").new()
	player.set("extraction_mode", false)
	player.position = Vector3(0, 0.2, 0)
	map.set("player", player)
	world.add_child(player)
	await frames(20)
	player.set("test_input_override", true)
	check(get_first_node_in_group(LootApi.GROUP_INVENTORY) == bag, "one inventory node, holding the raid's food reserve (%s)" % bag.metabolism.get_script().resource_path)

	# ---- starts at 100, on the HUD next to HP -------------------------------------------------
	var hud: Label = player.get("hud_hunger")
	check(hud != null and not hud.visible, "before Map 1 runs hunger the HUD label is hidden (other modes show no hunger)")
	map._tick_hunger(0.0)
	check(is_equal_approx(float(bag.metabolism.food), 100.0) and is_equal_approx(float(player.hunger), 100.0), "hunger starts at 100")
	check(hud.visible and hud.text == "HUNGER 100" and hud.get_parent() == player.get("hud_health").get_parent() and hud.get_index() == player.get("hud_health").get_index() + 1, "HUD shows '%s' right after '%s' in the top row" % [hud.text, player.get("hud_health").text])

	# ---- falls over time, faster when sprinting -----------------------------------------------
	player.velocity = Vector3.ZERO
	player.sprinting = false
	_run(60.0)
	var standing := _run(300.0)
	player.velocity = Vector3(3.0, 0.0, 0.0)
	_run(60.0)
	var walking := _run(300.0)
	player.sprinting = true
	player.velocity = Vector3(6.0, 0.0, 0.0)
	_run(60.0)
	var sprinting := _run(300.0)
	player.sprinting = false
	player.velocity = Vector3.ZERO
	print("HUNGER per minute: standing %.3f (%.0f min to empty), walking %.3f (%.0f min), sprinting %.3f (%.0f min)" % [standing, 100.0 / standing, walking, 100.0 / walking, sprinting, 100.0 / sprinting])
	check(standing > 0.0 and walking > standing and sprinting > walking, "hunger falls, faster walking than standing, faster sprinting than walking")
	check(100.0 / walking > 75.0 and 100.0 / walking < 105.0, "walking empties it in about 90 minutes (%.0f min)" % (100.0 / walking))
	check(int(ceil(float(player.hunger))) == int(ceil(float(bag.metabolism.food))) and hud.text == "HUNGER %d" % int(ceil(float(bag.metabolism.food))), "HUD follows the reserve (%s)" % hud.text)
	var fly_before: float = bag.metabolism.food
	player.fly_mode = true
	_run(30.0)
	player.fly_mode = false
	check(is_equal_approx(float(bag.metabolism.food), fly_before), "no hunger while flying (F3)")

	# ---- eating from the inventory's Use button raises it by the item's own value -------------
	bag.metabolism.food = 40.0
	check(bag.add_item(LootApi.item("canned_mackerel")) == 1 and bag.add_item(LootApi.item("hardtack")) == 1, "a mackerel tin and emergency biscuits go in the bag")
	bag._on_action("open_can:%d" % _index_of("canned_mackerel"))
	var tin := _index_of("canned_mackerel_open")
	check(tin >= 0, "the tin opens by its pull tab (the inventory's own Open action)")
	bag._on_action("consume_provision:%d" % tin)
	var after_tin: float = bag.metabolism.food
	bag._on_action("consume_provision:%d" % _index_of("hardtack"))
	var after_biscuit: float = bag.metabolism.food
	map._tick_hunger(0.0)
	print("ATE mackerel 40 -> %.1f, biscuits -> %.1f" % [after_tin, after_biscuit])
	check(is_equal_approx(after_tin, 75.0), "canned mackerel gives its own 35 (40 -> %.1f)" % after_tin)
	check(is_equal_approx(after_biscuit - after_tin, 20.0), "emergency biscuits give 20, less than the tin (%.1f)" % (after_biscuit - after_tin))
	check(_index_of("canned_mackerel_open") < 0 and _index_of("hardtack") < 0, "what was eaten left the bag")
	check(hud.text == "HUNGER 95", "HUD shows the meal (%s)" % hud.text)
	var foods_ok := true
	for id: String in LootApi.FOOD:
		if id.begins_with("canned_"): continue
		if not bag.metabolism.PROVISIONS.has(id): foods_ok = false
	check(foods_ok, "every food and drink the Map 1 slice places can be eaten or drunk (sealed tins after opening)")

	# ---- below 20 a warning line; at 0 health drains slowly -----------------------------------
	bag.metabolism.food = 19.5
	map._message = ""
	map._tick_hunger(0.25)
	check(str(map._message).contains("hungry"), "below 20 a short warning: '%s'" % map._message)
	check(hud.modulate != Color.WHITE, "the HUNGER number turns amber below 20")
	bag.metabolism.food = 0.0
	player.health = 100.0
	player.damage_flash = 0.0
	map._message = ""
	_run(10.0)
	var lost := 100.0 - float(player.health)
	check(lost > 2.0 and lost < 3.0 and player.alive, "at 0 health drains slowly: %.2f HP in 10 s, still standing" % lost)
	check(float(player.damage_flash) == 0.0, "starving makes no hit flash or shake")
	check(str(map._message).contains("Starving"), "at 0 a warning: '%s'" % map._message)
	_run(400.0)
	check(not player.alive, "left at 0 long enough, he goes down (after about 6 1/2 minutes, no instant death)")
	print("PROBE_HUNGER %d/%d" % [passed, passed + failed])
	quit(1 if failed > 0 else 0)
