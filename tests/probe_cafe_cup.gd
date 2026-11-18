extends SceneTree
## The one original cup on 188's worktop: is it on the counter, is the HANDLE supported, and did
## adding it move anything that was already approved?
##   godot --path . --script res://tests/probe_cafe_cup.gd
##
## `original_cafe_craft` is false in the city and stays false. This enables the adapter in memory
## for one privately built house, which is how the craft can be checked without the production
## flag moving — the same boundary Codex uses for its own installed fixtures.
##
## **The check that matters is the handle.** `Details._cup` puts the body on the axis at radius
## .046 but hangs the handle at local X +.052 with a torus outer radius .029, so the real envelope
## is −.046 to +.081. A check written against the body circle would pass with 35 mm of handle
## hanging over the edge of the worktop, which is the sort of thing you only notice in a picture.
##
## **And the pair must not have moved.** The espresso and pastry are already placed and approved.
## Fitting a third object by nudging two approved ones is a layout change and is the owner's call,
## so this asserts their offsets are still the centred pair's, computed as they always were.
##
## Prints CUP_INFO lines, CUP_PASS / CUP_FAIL, CUP_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Craft := preload("res://scripts/map1/map1_original_cafe_craft.gd")
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")

const TRADE := "coffee shop"
## The cup's own envelope along its local X, from the helper's own numbers.
const BODY_BACK := -0.046
const HANDLE_REACH := 0.081

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok:
		passed += 1
		print("CUP_PASS ", text)
	else:
		failed += 1
		print("CUP_FAIL ", text)


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	root.add_child(map)
	for i: int in 20: await process_frame
	var world: Node = map.world

	# The production flag is never read here and never written.
	_check(not bool(map.original_cafe_craft), "the city's own craft flag is still false: %s" % str(map.original_cafe_craft))

	var plan: Dictionary = world.site(Craft.TARGET)
	var spec: Dictionary = plan.get("spec", {})
	var counter: Dictionary = {}
	for entry: Dictionary in spec.get("counters", []):
		if int(entry.get("floor", 0)) == 0: counter = entry
	_check(not counter.is_empty(), "box %d still has its fitted ground-floor counter" % Craft.TARGET)
	if counter.is_empty():
		print("CUP_DONE passed=%d failed=%d" % [passed, failed])
		quit(1)
		return

	var house: Node3D = HouseKit.build(spec, true)
	# The world stamps this on the houses it builds; the adapter refuses any house that is not
	# provably its target, which is right and which a bare `HouseKit.build` does not satisfy.
	house.set_meta("map1_house", Craft.TARGET)
	root.add_child(house)
	var report: Dictionary = Craft.install(house, plan, true)
	for i: int in 2: await process_frame
	_check(bool(report.get("installed", false)), "the adapter installs when enabled in memory: %s" % str(report.get("reason", "")))
	if not bool(report.get("installed", false)):
		print("CUP_DONE passed=%d failed=%d" % [passed, failed])
		quit(1)
		return

	var cup: Node3D = house.find_child("OriginalCounterCup", true, false)
	_check(cup != null, "the cup is on the counter")
	if cup == null:
		print("CUP_DONE passed=%d failed=%d" % [passed, failed])
		quit(1)
		return

	# ---- is it standing on the worktop? ----
	var worktop: Rect2 = counter.worktop
	var top: float = float(counter.top)
	print("CUP_INFO worktop %.3f x %.3f at centre (%.3f, %.3f), top %.3f" % [
		worktop.size.x, worktop.size.y, worktop.get_center().x, worktop.get_center().y, top])
	_check(absf(cup.global_position.y - top) < 0.0005,
		"its base sits on the worktop surface, applied once: %.4f against %.4f" % [cup.global_position.y, top])

	# **The envelope, not the body.** Both extremes of the cup's own X, turned into plot space.
	var axis: Vector3 = cup.global_transform.basis * Vector3.RIGHT
	var back: Vector3 = cup.global_position + axis * BODY_BACK
	var reach: Vector3 = cup.global_position + axis * HANDLE_REACH
	for named: Array in [["the body's far side", back], ["the handle's outer edge", reach]]:
		var at: Vector3 = named[1]
		var inside: bool = worktop.has_point(Vector2(at.x, at.z))
		_check(inside, "%s is over the worktop, not past its edge: (%.3f, %.3f)" % [str(named[0]), at.x, at.z])
	# How much is left, since "inside" alone would pass at a tenth of a millimetre.
	var slack := INF
	for at: Vector3 in [back, reach]:
		slack = minf(slack, minf(
			minf(at.x - worktop.position.x, worktop.end.x - at.x),
			minf(at.z - worktop.position.y, worktop.end.y - at.z)))
	print("CUP_INFO the tightest edge clearance is %.1f mm" % (slack * 1000.0))
	_check(slack > 0.010, "with real room rather than a hair's breadth: %.1f mm" % (slack * 1000.0))

	# ---- and nothing approved moved ----
	# The two craft items are centred as a pair. If a later change nudges them to make room for
	# something, this fails — which is the point, because that is the owner's decision, not ours.
	var width: float = (Craft.BOUNDS[0] as AABB).size.x + Craft.ITEM_GAP + (Craft.BOUNDS[1] as AABB).size.x
	var wall: Vector2 = counter.to_wall
	var basis := Basis(Vector3.UP, atan2(wall.x, wall.y))
	var along := Vector2(basis.x.x, basis.x.z)
	var moved := 0
	var placed := 0
	for n: int in Craft.LABELS.size():
		var item: Node3D = house.find_child(str(Craft.LABELS[n]), true, false)
		if item == null: continue
		placed += 1
		var offset: float = -width * 0.5 + (Craft.BOUNDS[0] as AABB).size.x * 0.5 if n == 0 else width * 0.5 - (Craft.BOUNDS[1] as AABB).size.x * 0.5
		var want: Vector2 = worktop.get_center() + along * offset
		var at: Vector2 = Vector2(item.global_position.x, item.global_position.z)
		# The prop is posed by its own bottom centre, so compare along the counter only.
		if absf((at - worktop.get_center()).dot(along) - offset) > 0.001: moved += 1
	_check(placed == 2, "both approved craft items are still installed: %d" % placed)
	_check(moved == 0, "and neither was nudged along the counter to make room for the cup: %d moved" % moved)

	# ---- what it is not ----
	var bodies := 0
	var lights := 0
	for node: Node in cup.find_children("*", "", true, false):
		if node is CollisionObject3D or node is CollisionShape3D: bodies += 1
		if node is Light3D: lights += 1
	_check(bodies == 0, "the cup adds no collider, like the craft beside it: %d" % bodies)
	_check(lights == 0 and int(report.get("lights_created", 0)) == 0, "and no light: %d" % lights)
	_check(bool(report.get("original_materials", false)), "the adapter still reports original materials")

	house.free()
	print("CUP_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
