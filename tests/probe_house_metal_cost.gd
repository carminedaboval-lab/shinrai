extends SceneTree
## How many houses would actually gain a surface if their metal were split out:
##   godot --headless --path . --script res://tests/probe_house_metal_cost.gd
##
## **Replacing a number I made up.** I told Codex that splitting house materials would cost "about
## +317 draw calls on 2,226", and it correctly answered that the figure is not independently
## verified. It was not a measurement; it was 317 LOOK houses times one assumed extra surface. A
## house only gains a surface if it HAS metal dressing in it, and most of a residential street may
## not. The difference between +317 and +40 decides whether the per-surface split is affordable at
## all, and therefore whether the harder vertex-attribute route is needed.
##
## **Why the vertex-attribute route is not simply better.** `ShellMesh.box` already spends the
## vertex COLOR channel: `vertex_colour.a = 0.2 + 0.3 * height` encodes wall height for the garden
## wall decoder, and a nameplate face overwrites R, G, B *and* A with atlas ticks, a palette index
## and a 0.8 marker. There is no free bit in COLOR. A real attribute would have to be ARRAY_CUSTOM0,
## which ShellMesh does not write today and which every producer, merge and reader would have to
## carry. So the cheap-looking option is not cheap, and this measurement is what chooses.
##
## This builds nothing and changes nothing: it reads each house's dressing spec and counts the
## blocks whose colour is the dressing's own STEEL, which is what would move to a metal surface.
##
## Prints METALCOST_INFO lines, METALCOST_PASS / METALCOST_FAIL, METALCOST_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const HouseRules := preload("res://scripts/map1/map1_house_rules.gd")
const Dress := preload("res://scripts/map1/map1_house_dress.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("METALCOST_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	root.add_child(map)
	for i: int in 20: await process_frame
	var world: Node = map.world
	if world == null:
		print("METALCOST_FAIL there is no world to read")
		print("METALCOST_DONE passed=0 failed=1")
		quit(1)
		return

	# Every box the world could make a house of, from its own list rather than a guess at one.
	var indices: Array = []
	if world.has_method("makeable"):
		indices = world.makeable()
	else:
		for index: int in world.boxes.size() if ("boxes" in world) else 0:
			indices.append(index)
	if indices.is_empty():
		# Fall back to what the map names, which is a floor on the real answer rather than all.
		for index: int in (world.businesses as Dictionary): indices.append(index)
		print("METALCOST_INFO no makeable list; measuring the %d named businesses as a floor" % indices.size())

	var houses := 0
	var with_metal := 0
	var metal_blocks := 0
	var total_blocks := 0
	var most := 0
	var most_at := -1
	var by_count := {}
	for index: int in indices:
		var plan: Dictionary = HouseRules.plan(world, index)
		if plan.is_empty(): continue
		var spec: Dictionary = plan.get("spec", {})
		if spec.is_empty(): continue
		var blocks: Array = spec.get("blocks", [])
		if blocks.is_empty(): continue
		houses += 1
		total_blocks += blocks.size()
		var steel := 0
		for entry: Array in blocks:
			if entry.size() < 3: continue
			var colour: Color = entry[2]
			# The dressing's own STEEL, and its darkened variant used on an extractor hood.
			if colour.is_equal_approx(Dress.STEEL) or colour.is_equal_approx(Dress.STEEL.darkened(0.25)):
				steel += 1
		if steel > 0:
			with_metal += 1
			metal_blocks += steel
			if steel > most:
				most = steel
				most_at = index
		var bucket := "0" if steel == 0 else ("1-4" if steel <= 4 else ("5-9" if steel <= 9 else "10+"))
		by_count[bucket] = int(by_count.get(bucket, 0)) + 1

	print("METALCOST_INFO %d houses have a readable dressing spec, %s blocks between them" % [houses, _grouped(total_blocks)])
	print("METALCOST_INFO %d of them carry any steel at all: %s blocks, the most in one house %d (box %d)" % [
		with_metal, _grouped(metal_blocks), most, most_at])
	if houses > 0:
		print("METALCOST_INFO so a per-surface split adds ONE surface to %.1f%% of houses, not to all of them" % (100.0 * float(with_metal) / float(houses)))
	for bucket: String in ["0", "1-4", "5-9", "10+"]:
		if by_count.has(bucket):
			print("METALCOST_INFO   houses with %-4s steel blocks: %d" % [bucket, int(by_count[bucket])])

	# The figure that matters is per house on screen, not per house in the map. A LOOK budget of
	# 520 outsides is the ceiling the world already works to.
	if houses > 0:
		var share: float = float(with_metal) / float(houses)
		print("METALCOST_INFO at the world's 520-outside ceiling that is about %d extra surfaces in the worst case, against my unverified guess of 317" % int(round(520.0 * share)))

	_check(houses > 0, "houses could be read: %d" % houses)
	_check(total_blocks > 0, "their dressing has blocks in it: %s" % _grouped(total_blocks))
	print("METALCOST_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _grouped(n: int) -> String:
	var text := str(n)
	var out := ""
	var count := 0
	for i: int in range(text.length() - 1, -1, -1):
		out = text[i] + out
		count += 1
		if count % 3 == 0 and i > 0: out = "," + out
	return out
