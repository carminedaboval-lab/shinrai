extends SceneTree
## Does coffee 188 actually have a counter, and what exactly is it?
##   godot --headless --path . --script res://tests/probe_cafe_counter.gd
##
## Codex's gate for the Mori café-craft adapter, in its words: the exact existing-counter
## descriptor must identify its real frame, support rectangle, top Y, wall direction and owned
## block indices, **"or refuse the adapter"**, and **"do not identify it by matching box sizes"**.
## The reason is sound — `Dress._fixtures` only gets a counter if `_place` finds room for a
## 2.4 × 0.62 m rectangle, then a 1.8 × 0.62 fallback, and **it may find none at all**; a
## size match would then pick up some other cabinet and call it the counter.
##
## So the dressing records each counter into `spec["counters"]` and this asks the question for
## real: has box 188 got one, where, and what is the clear height over it. The answer decides
## whether there is an adapter to write at all.
##
## It loads no asset. The espresso and pastry figures below are Codex's read of the original
## models, used to say whether this counter could take them — not to place anything.
##
## Prints CAFE_INFO rows, CAFE_PASS / CAFE_FAIL, and CAFE_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")

## The one the proposal is about: the coffee shop on the finished shop row.
const TRADE := "coffee shop"
## Codex's measurements of the two original craft models, for a fit statement only.
const ESPRESSO := Vector3(0.82, 0.48, 0.42)   # wide, tall, deep, authored front -Z
const PASTRY_CASE_TALL := 0.586
## The kit's ground-floor offset. **Not added to the recorded heights:** `floor_y` already
## includes it, so the descriptor's `top` is already a site-space height. The first run of this
## probe added it again and printed the worktop at 1.160 and the cupboard at 1.750 — and the only
## reason the double count was caught is that Codex had independently stated 1.01 and 1.60 from
## the source formulas. Kept here as the number the agreement is checked against.
const L0 := 0.15
const CODEX_TOP := 1.01
const CODEX_CUPBOARD := 1.60

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("CAFE_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.with_player = false
	get_root().add_child(map)
	for i: int in 4: await physics_frame
	var world: Node3D = map.world

	var shops := 0
	var with_counter := 0
	var checked := 0
	var body_wrong := 0
	var agreed := 0
	for index: int in world.candidates:
		var plan: Dictionary = world.site(index)
		if not bool(plan.ok): continue
		if str((plan.get("business", {}) as Dictionary).get("what", "")) != TRADE: continue
		shops += 1
		var counters: Array = plan.spec.get("counters", [])
		var size: Vector2 = plan.size
		if counters.is_empty():
			print("CAFE_INFO box %d (%.2f x %.2f m): NO counter - `_place` found no room for one, so there is nothing to stand craft on" % [index, size.x, size.y])
			continue
		with_counter += 1
		var blocks: Array = plan.spec.get("blocks", [])
		for counter: Dictionary in counters:
			checked += 1
			var rect: Rect2 = counter.rect
			var worktop: Rect2 = counter.worktop
			var to_wall: Vector2 = counter.to_wall
			var from: int = int(counter.from)
			var to: int = int(counter.to)
			print("CAFE_INFO box %d (%.2f x %.2f m): counter %.2f x %.2f m at (%.2f, %.2f), against wall (%.0f, %.0f), floor level %d" % [
				index, size.x, size.y, rect.size.x, rect.size.y, rect.position.x, rect.position.y, to_wall.x, to_wall.y, int(counter.level)])
			print("CAFE_INFO   worktop top %.3f m, cupboard bottom %.3f m, headroom %.3f m, blocks [%d,%d)" % [
				float(counter.top), float(counter.cupboard_bottom), float(counter.headroom), from, to])
			agreed += 1 if absf(float(counter.top) - CODEX_TOP) < 0.005 and absf(float(counter.cupboard_bottom) - CODEX_CUPBOARD) < 0.005 else 0
			# The range must be real and its first block must BE the cabinet at this rectangle:
			# the descriptor computes its own indices from the three blocks just appended, which
			# is an implicit coupling, so it is checked rather than trusted.
			if from < 0 or to <= from or to > blocks.size():
				body_wrong += 1
				continue
			var body: Array = blocks[from]
			var centre: Vector3 = body[0]
			var box: Vector3 = body[1]
			if not (is_equal_approx(box.x, rect.size.x) and is_equal_approx(box.z, rect.size.y)
					and absf(centre.x - rect.get_center().x) < 0.001 and absf(centre.z - rect.get_center().y) < 0.001):
				body_wrong += 1

			# Could the original craft stand on it? A statement about this counter, not a placement.
			var along: float = rect.size.x if absf(to_wall.y) > 0.0 else rect.size.y
			var across: float = rect.size.y if absf(to_wall.y) > 0.0 else rect.size.x
			print("CAFE_INFO   the espresso is %.2f wide x %.2f deep: across this counter's %.2f m depth it %s, and its %.2f m top leaves %.3f m under the cupboard" % [
				ESPRESSO.x, ESPRESSO.z, across, "fits" if ESPRESSO.z <= across else "DOES NOT FIT",
				ESPRESSO.y, float(counter.headroom) - ESPRESSO.y])
			print("CAFE_INFO   Codex's warning holds: turned the old layout's way, %.2f m would lie across that %.2f m depth and overhang by %.2f m" % [
				ESPRESSO.x, across, maxf(ESPRESSO.x - across, 0.0)])
			print("CAFE_INFO   the complete old pastry CASE is %.3f m tall and would leave %.3f m under the cupboard - which is why Codex says measure the chosen display, not the case" % [
				PASTRY_CASE_TALL, float(counter.headroom) - PASTRY_CASE_TALL])
			print("CAFE_INFO   usable length along the wall: %.2f m" % along)
			# What fits on it, with the 4 cm separation `_place` itself uses between things.
			var spare: float = along - ESPRESSO.x - 0.04
			print("CAFE_INFO   with the espresso on it, %.2f m of worktop is left, which takes %d of the 0.20 m pastries at 4 cm apart" % [
				spare, maxi(int(floor((spare + 0.04) / 0.24)), 0)])

			# **Can any of it be seen from the street?** Codex's native read corrected an assumption
			# of mine here: this shop's front window is NOT floor-length shop glass but 1.69 m wide
			# with its sill at 0.83 and head at 2.0. That changes the question from "is there glass"
			# to "does the counter fall inside a 1.17 m tall opening", so it is measured off the
			# plot's own recorded windows rather than assumed either way.
			# The field is `width`, not `wide`, and the floor is `floor`: a first version asked for
			# `wide` and silently printed nothing at all, which reads as "this shop has no front
			# window" rather than "the probe asked for a field that does not exist". So the walls
			# actually present are listed when nothing matches.
			var fronts := 0
			var walls := PackedStringArray()
			for window: Dictionary in (plan.spec.get("windows", []) as Array):
				walls.append("%s/f%d" % [str(window.get("wall", "?")), int(window.get("floor", -1))])
				if int(window.get("floor", 0)) != int(counter.level): continue
				if str(window.get("wall", "")) != "front": continue
				fronts += 1
				var w_at: float = float(window.get("at", 0.0))
				var w_wide: float = float(window.get("width", 0.0))
				var sill: float = float(window.get("sill", 0.0))
				var head: float = float(window.get("head", 0.0))
				var share: float = minf(rect.position.x + rect.size.x, w_at + w_wide * 0.5) - maxf(rect.position.x, w_at - w_wide * 0.5)
				var top_in: bool = float(counter.top) >= sill and float(counter.top) + ESPRESSO.y <= head
				print("CAFE_INFO   front window at x %.2f, %.2f m wide, sill %.2f head %.2f: %.2f m of this counter lies within its width, and the espresso's %.2f-%.2f m band is %s the opening; the counter stands %.2f m back from the front wall" % [
					w_at, w_wide, sill, head, maxf(share, 0.0), float(counter.top), float(counter.top) + ESPRESSO.y,
					"inside" if top_in else "OUTSIDE", rect.position.y])
			if fronts == 0:
				print("CAFE_INFO   no front window on this counter's floor; the plot's windows are: %s" % ", ".join(walls))

	_check(shops >= 1, "the map has %d %s(s)" % [shops, TRADE])
	_check(checked == 0 or body_wrong == 0, "every counter descriptor's own blocks are where it says they are: %d wrong of %d" % [body_wrong, checked])
	# **The gate.** If no coffee shop has a counter there is no adapter to write, and saying so is
	# the useful answer rather than a placement nobody verified.
	_check(with_counter >= 1, "at least one coffee shop has a real counter to stand craft on: %d of %d" % [with_counter, shops])
	# Two paths, one answer: Codex read 1.01 and 1.60 off the source formulas, this reads them off
	# the built blocks. Agreement is what makes either figure usable.
	_check(checked == 0 or agreed == checked, "every counter's measured top and cupboard match Codex's source-derived %.2f m and %.2f m: %d of %d" % [CODEX_TOP, CODEX_CUPBOARD, agreed, checked])
	if with_counter == 0:
		print("CAFE_INFO So the café-craft pocket has no socket either, for the same kind of reason the others failed: the capability exists in the source and the instance does not.")
	print("CAFE_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
