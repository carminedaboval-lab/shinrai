extends SceneTree
## How many of Map 1's shops are given a house's entrance hall and shoe cupboard:
##   godot --headless --path . --script res://tests/probe_shop_genkan.gd
##
## **The question, and why it is a real one.** Codex's 185 room brief noticed that the ramen shop
## still carries residential `genkan` and `shoe_cupboard` feature flags while `washitsu` is false.
## It said that should be reviewed deliberately rather than blindly called an appropriate fitout.
## Reading the source says why it happens:
##
##     "centre", "side_left", "side_right": layout = _hall_plan(which, size, floors, dice, recess, genkan)
##     "back":                              layout = _back_plan(size, floors, dice, recess, genkan, kind == "shop")
##
## `_back_plan` is told whether it is building a shop. `_hall_plan` is not, and it sets
## `layout["genkan"]` and `genkan_free_x` unconditionally. `_fixtures` then places a shoe cupboard
## on `layout.has("genkan")` alone, with no test of the building's kind. So every shop on a centre
## or side hall plan gets a house's entrance, and a ramen counter gets a shoe cupboard.
##
## **What is actually right in Japan**, which is the rule worth encoding rather than "shops have no
## genkan": you take your shoes off where there is tatami to step onto. A restaurant with a zashiki
## room has a 下駄箱 at its entrance; a ramen counter, a coffee shop or a set-meal diner does not —
## you keep your shoes on throughout. The map already decides tatami per building: `_uses` sets
## `c.features["washitsu"]`, and shops roll it at 0.4. So the test should be whether this shop has
## a tatami room, not whether it is a shop.
##
## **This probe changes nothing.** It measures how many buildings the current rule affects, before
## anyone edits it, so the fix is sized rather than guessed at. Printed, not asserted, apart from
## guards on the measurement itself.
##
## Prints GENKAN_INFO lines, GENKAN_PASS / GENKAN_FAIL, GENKAN_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const HouseRules := preload("res://scripts/map1/map1_house_rules.gd")

var passed := 0
var failed := 0
var world: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("GENKAN_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	root.add_child(map)
	for i: int in 20: await process_frame
	world = map.world
	if world == null:
		print("GENKAN_FAIL there is no world to read")
		print("GENKAN_DONE passed=0 failed=1")
		quit(1)
		return

	var businesses: Dictionary = world.businesses
	print("GENKAN_INFO the map names %d businesses" % businesses.size())

	var shops := 0
	var with_cupboard := 0
	var with_washitsu := 0
	var wrong := 0                 # a shoe cupboard with no tatami to take them off for
	var right := 0                 # a shoe cupboard in a shop that really does have a zashiki
	var by_trade := {}
	var examples: Array = []
	for index: int in businesses:
		var plan: Dictionary = HouseRules.plan(world, index)
		if plan.is_empty(): continue
		var features: Dictionary = plan.get("features", {})
		if features.is_empty(): continue
		shops += 1
		var cupboard := bool(features.get("shoe_cupboard", false))
		var tatami := bool(features.get("washitsu", false))
		if cupboard: with_cupboard += 1
		if tatami: with_washitsu += 1
		var trade := str((businesses[index] as Dictionary).get("what", "?"))
		if cupboard and not tatami:
			wrong += 1
			if not by_trade.has(trade): by_trade[trade] = 0
			by_trade[trade] = int(by_trade[trade]) + 1
			if examples.size() < 10: examples.append("%d %s" % [index, trade])
		elif cupboard and tatami:
			right += 1

	print("GENKAN_INFO %d shops have a readable plan" % shops)
	print("GENKAN_INFO %d of them are given a shoe cupboard, and %d have a tatami room" % [with_cupboard, with_washitsu])
	print("GENKAN_INFO %d have a shoe cupboard WITH a tatami room, which is a real zashiki restaurant and correct" % right)
	print("GENKAN_INFO %d have a shoe cupboard and NO tatami: a counter shop asking customers to take their shoes off for a stool" % wrong)
	if shops > 0:
		print("GENKAN_INFO that is %.1f%% of the named businesses in the city" % (100.0 * float(wrong) / float(shops)))
	var trades: Array = []
	for trade: String in by_trade: trades.append([trade, int(by_trade[trade])])
	trades.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	for row: Array in trades:
		print("GENKAN_INFO   %-28s %d" % [str(row[0]), int(row[1])])
	if not examples.is_empty():
		print("GENKAN_INFO examples: %s" % ", ".join(PackedStringArray(examples)))

	# Guards on the measurement, not on the city: this is a survey, and the number it finds is
	# allowed to be anything, including zero.
	_check(businesses.size() > 0, "the map names businesses to measure: %d" % businesses.size())
	_check(shops > 0, "their plans can be read: %d" % shops)
	print("GENKAN_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
