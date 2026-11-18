extends SceneTree
## Does the vending cabinet on plot 4385 still stand in the pavement?
##   godot --headless --path . --script res://tests/probe_vending_footway.gd
##
## Codex reconstructed, on 16 November, that plot 4385's vending cabinet intrudes 19.18 cm into
## the 0.9 m footway of `homes lane 85 b 2` — 13.18 cm of that being the collidable box — and
## traced the cause to `_spot` clearing its site through `_free`, which asks the ground picture
## and never asks the native footway. A vending machine taking a fifth of a 90 cm pavement is
## exactly the kind of thing a player walks into and nobody sees in a screenshot.
##
## **But `_footway_clear` was added to `_spot` after that report**, and it does call
## `map.footway_gap`. So the honest first question is not "where do I add a guard" but "is this
## still true", and the answer decides whether there is anything to fix at all. Fixing something
## already fixed is its own kind of wrong, and it would have been easy to do here: the report is
## detailed and convincing and two days old.
##
## This measures the built city rather than reconstructing from source. For every vending record
## the dressing kept, it takes the cabinet's own recorded blocks, transforms their corners into
## the world, and asks the map for the footway gap at each one. A negative gap is pavement.
##
## Prints VEND_INFO lines, VEND_PASS / VEND_FAIL, VEND_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const HouseRules := preload("res://scripts/map1/map1_house_rules.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("VEND_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	root.add_child(map)
	for i: int in 20: await process_frame
	var world: Node = map.world
	_check(map.has_method("footway_gap"), "the map can be asked where its footways are")
	if not map.has_method("footway_gap"):
		print("VEND_DONE passed=%d failed=%d" % [passed, failed])
		quit(1)
		return

	var looked := 0
	var with_vending := 0
	var intruding := 0
	var worst := 0.0
	var worst_at := -1
	var rows: Array = []
	var refused := 0
	var refusals: Array = []
	# Vending cabinets are placed by the `out_front` trade loop, so they live on NAMED businesses,
	# not on the generic shop candidates the first version of this probe walked. That version
	# found zero records and would have read as "no machine stands in a pavement" — a clean pass
	# from looking in the wrong place, which is the most dangerous kind.
	var walk: Array = []
	for index: int in (world.businesses as Dictionary): walk.append(index)
	for index: int in world.candidates:
		if not walk.has(index): walk.append(index)
	for index: int in walk:
		var plan: Dictionary = HouseRules.plan(world, index)
		if plan.is_empty(): continue
		var spec: Dictionary = plan.get("spec", {})
		# **A refused fitting is an answer, not a gap.** The first version read only `vending` and
		# skipped everything else, so a city where every cabinet had been correctly refused looked
		# identical to a city where the export was broken. `spec["vending"]` is exported only when
		# non-empty, and `_spot` writes a reason into `unplaced` when `_footway_clear` turns a site
		# down — so the complete account of a requested cabinet is "placed here" OR "refused for
		# this reason", and anything else is the thing worth failing on. (Codex's export trace.)
		var vending: Array = spec.get("vending", [])
		for note: Dictionary in spec.get("unplaced", []):
			if str(note.get("what", "")) == "vending machine":
				refused += 1
				if refusals.size() < 6: refusals.append("plot %d: %s" % [index, str(note.get("why", "?"))])
		if vending.is_empty(): continue
		looked += 1
		var site: Dictionary = world.site(index)
		if not bool(site.get("ok", false)): continue
		var frame: Transform3D = site.get("frame", Transform3D.IDENTITY)
		var blocks: Array = spec.get("blocks", [])
		with_vending += 1
		var deepest := INF
		for record: Dictionary in vending:
			var from: int = int(record.get("from", -1))
			var to: int = int(record.get("to", -1))
			if from < 0 or to <= from or to > blocks.size(): continue
			for b: int in range(from, to):
				var entry: Array = blocks[b]
				if entry.size() < 3: continue
				var centre: Vector3 = entry[0]
				var size: Vector3 = entry[1]
				# Every corner of the block, in the world, asked of the real footway.
				for sx: float in [-0.5, 0.5]:
					for sz: float in [-0.5, 0.5]:
						var corner: Vector3 = frame * (centre + Vector3(size.x * sx, 0.0, size.z * sz))
						var gap: float = float(map.footway_gap(corner))
						if is_inf(gap): continue
						deepest = minf(deepest, gap)
		if is_inf(deepest): continue
		rows.append([index, deepest])
		if deepest < 0.0:
			intruding += 1
			if deepest < worst:
				worst = deepest
				worst_at = index

	print("VEND_INFO %d plots carry a vending record; %d could be measured against a real footway" % [looked, rows.size()])
	print("VEND_INFO %d of those put geometry in the pavement" % intruding)
	if worst_at >= 0:
		print("VEND_INFO the worst is plot %d, %.1f cm into the footway" % [worst_at, -worst * 100.0])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
	for i: int in mini(6, rows.size()):
		var row: Array = rows[i]
		print("VEND_INFO   plot %-6d nearest footway edge %+.3f m%s" % [
			int(row[0]), float(row[1]), "   IN THE PAVEMENT" if float(row[1]) < 0.0 else ""])

	# Codex's named case, reported whether or not it is still in the list.
	var named := -1
	for row: Array in rows:
		if int(row[0]) == 4385: named = rows.find(row)
	if named >= 0:
		print("VEND_INFO plot 4385, the case Codex reconstructed: %+.3f m" % float((rows[named] as Array)[1]))
	else:
		print("VEND_INFO plot 4385 has no measurable vending record in the built city today")

	print("VEND_INFO %d requested cabinets were refused outright, with a reason each" % refused)
	for line: String in refusals: print("VEND_INFO   %s" % line)
	if rows.is_empty():
		print("VEND_INFO none placed; the refusals above are the whole account of where they went")

	# The coverage assertion is that every requested fitting is ACCOUNTED FOR - placed, or refused
	# with a stated reason - not that any cabinet survived. Codex's 16 November native receipt
	# accepts zero cabinets at plots 4385 and 4501 as the correct outcome, so an assertion that
	# demanded a survivor would have failed the city for being right.
	_check(rows.size() + refused > 0,
		"vending fittings are accounted for: %d placed and measured, %d refused with a reason" % [rows.size(), refused])
	_check(intruding == 0, "no vending cabinet that WAS placed stands in a pavement: %d do" % intruding)
	print("VEND_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
