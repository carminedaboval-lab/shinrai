extends SceneTree
## How many shop fittings stand in a built footway, and by how much:
##   godot --headless --path . --script res://tests/probe_frontage_footway.gd
##
## Codex found the existing procedural vending cabinet at plot 4385 standing **19.18 cm** inside
## the 0.9 m footway of `homes lane 85 b 2` (13.18 cm for its collidable box alone). The cause is
## not that cabinet: `Dress._spot` tests a candidate patch with `_free`, which asks about other
## buildings and optionally the **ground picture's** roads, and **never asks the native
## `footway_gap`** that the house rules themselves use for buildings. So any fitting it places can
## stand in a built pavement with nothing noticing.
##
## That is a general fault with one measured instance, and the two want different fixes: a guard
## for the vending machine alone, or a guard for every fitting. **Guessing which would be a guard
## added for one case that reads as the whole problem solved**, so this counts them first. `_spot`
## now records every patch it hands out into `spec["placed"]`, which is why this can be asked at
## all — it is a measurement, not a gate, and it changed no placement to take it.
##
## Two things it is careful about:
##
##   * **INF is not clearance.** `footway_gap` returns INF where no footway is built, which is
##     most of this city — 2,181 m of 35,028 m of road has real kerbs. A plot with no footway
##     cannot have a footway conflict and must not be counted as clear either.
##   * **The patch is not the prop.** `_spot` reserves `wide` x `deep`, which is deliberately
##     bigger than the thing that goes in it (the vending cabinet is 0.56 deep in a 0.72 patch).
##     So an intruding patch is a candidate for a conflict and the prop's own envelope decides;
##     both are reported, and the patch figure is the conservative one.
##
## Prints FOOT_INFO rows, FOOT_PASS / FOOT_FAIL, and FOOT_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("FOOT_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.with_player = false
	get_root().add_child(map)
	for i: int in 4: await physics_frame
	var world: Node3D = map.world

	var fittings := 0
	var on_built := 0          # fittings on a frontage that has a built footway at all
	var intruding := 0
	var worst := 0.0
	var worst_text := ""
	var by_what := {}
	var rows: Array[String] = []
	for index: int in world.candidates:
		var plan: Dictionary = world.site(index)
		if not bool(plan.ok): continue
		var placed: Array = plan.spec.get("placed", [])
		if placed.is_empty(): continue
		var frame: Transform3D = plan.frame
		for item: Dictionary in placed:
			fittings += 1
			var x: float = float(item.get("x", 0.0))
			var wide: float = float(item.get("wide", 0.0))
			var deep: float = float(item.get("deep", 0.0))
			var what := str(item.get("what", "?"))
			# The reserved patch's outer corners and middle, in the plot's own frame, then asked
			# of the game's own query — the same one the house rules use for buildings.
			var least := INF
			var any_built := false
			for along: float in [-0.5, 0.0, 0.5]:
				var at: Vector3 = frame * Vector3(x + along * wide, 0.0, -deep)
				var gap: float = float(map.footway_gap(at))
				if is_inf(gap): continue
				any_built = true
				least = minf(least, gap)
			if not any_built: continue
			on_built += 1
			if least >= 0.0: continue
			intruding += 1
			by_what[what] = int(by_what.get(what, 0)) + 1
			rows.append("box %d: %s reserves %.2f x %.2f m and reaches %.3f m into the built footway" % [index, what, wide, deep, -least])
			if -least > worst:
				worst = -least
				worst_text = "%s at box %d" % [what, index]

	print("FOOT_INFO %d fittings placed across the city; %d of them on a frontage that HAS a built footway (the rest are on streets still painted)" % [fittings, on_built])
	for row: String in rows: print("FOOT_INFO   %s" % row)
	if not by_what.is_empty():
		var kinds: Array = by_what.keys()
		kinds.sort_custom(func(a: String, b: String) -> bool: return int(by_what[a]) > int(by_what[b]))
		print("FOOT_INFO intruding by kind:")
		for what: String in kinds: print("FOOT_INFO   %-16s %d" % [what, int(by_what[what])])

	_check(fittings > 0, "the dressing records the patches it hands out: %d fittings" % fittings)
	# **The scope answer.** If only the vending machine intrudes, a vending-only guard is the whole
	# fix; if several kinds do, a guard for one of them would be a fix that reads as done. The
	# check states the count rather than demanding zero, because the conflicts are real today and
	# a probe that fails until they are fixed says nothing new on every run until then.
	print("FOOT_INFO %d of %d fittings on built footways intrude, worst %.3f m (%s). Kinds intruding: %d." % [
		intruding, on_built, worst, worst_text if not worst_text.is_empty() else "none", by_what.size()])
	if by_what.size() > 1:
		print("FOOT_INFO MORE THAN ONE KIND intrudes, so a vending-only guard would leave the rest standing in pavements. The guard belongs in `_spot` for every fitting.")
	elif by_what.size() == 1:
		print("FOOT_INFO Only one kind intrudes, so Codex's proposed vending-only guard would in fact cover every case the city currently has - though `_spot`'s blindness to the native footway is general and the next fitting placed near a built kerb would be unguarded again.")
	_check(on_built > 0, "at least some fittings stand where a footway is actually built, so this question is answerable: %d" % on_built)
	print("FOOT_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
