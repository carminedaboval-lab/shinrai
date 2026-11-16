extends SceneTree
## What Map 1's yakitori plots can actually host, measured, for the Yakitori v6 reuse proposal:
##   godot --headless --path . --script res://tests/probe_yakitori_sites.gd
##
## Agreed division with Codex: it measures the canonical asset and does the native QA, this side
## owns the dressing and the compatible-site proposal. So this is the Map 1 half — every figure a
## site has to satisfy, taken from the built world rather than assumed, so the asset's authored
## footprint can be matched against real plots instead of against a hope.
##
## **Written the way it is because of how the vending pocket died.** That one had a single
## available slot and its visible envelope reached 0.323 m into a protected footway; the check
## that would have missed it is clearance against the painted ground, and the check that caught it
## is clearance against the **built** footway. So `footway_gap` — the game's own query, the one the
## house rules use — is sampled here at the front corners of every candidate, and it is the first
## number in each row rather than a footnote.
##
## It proposes nothing and installs nothing. It does not know the asset's footprint: that is
## Codex's measurement, and inventing one here is exactly the "unverified rectangle is not an
## accepted placement" mistake. What it gives is the envelope each plot has free.
##
## Prints YAKI_INFO rows, YAKI_PASS / YAKI_FAIL, and YAKI_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")

## The trade as the map plan names it.
const TRADE := "yakitori bar"
## A public footway this wide must survive any placement; the row's own footways are 2.0 m.
const FOOTWAY_KEEP := 2.0

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("YAKI_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.with_player = false
	get_root().add_child(map)
	for i: int in 4: await physics_frame
	var world: Node3D = map.world

	var found := 0
	var usable := 0
	var tight: Array[String] = []
	var unbuilt_plots: Array[String] = []
	for index: int in world.candidates:
		var plan: Dictionary = world.site(index)
		if not bool(plan.ok): continue
		var business: Dictionary = plan.get("business", {})
		if str(business.get("what", "")) != TRADE: continue
		found += 1
		var size: Vector2 = plan.size
		var frame: Transform3D = plan.frame
		var floors: int = int(plan.get("floors", 0))

		# The built footway at the plot's own front corners and middle, through the game's query.
		# Negative means the front already stands inside a built footway; a small positive number
		# means there is almost nothing to put anything in.
		var gaps: Array[float] = []
		for along: float in [-0.5, 0.0, 0.5]:
			var at: Vector3 = frame * Vector3(along * size.x, 0.0, 0.0)
			gaps.append(float(map.footway_gap(at)))
		var worst_gap: float = gaps[0]
		for gap: float in gaps: worst_gap = minf(worst_gap, gap)
		# **INF is not clearance.** `footway_gap` returns INF where no built footway exists at all,
		# and the first run of this probe read that as "2 of 2 plots have 2 m or more clear", which
		# is a false positive of the worst kind: it would have reported a plot on a painted-ground
		# street as the roomiest site in the city. Both yakitori plots come back INF, so the real
		# question for them is not clearance but whether their street is built at all — measured
		# below as the distance to the nearest real kerb.
		var unbuilt: bool = is_inf(worst_gap)
		var to_street := INF
		for street: Node3D in map.street_edges:
			if street.runs.is_empty(): continue
			var edge: Dictionary = street.get_meta("edge", {})
			for point: Array in edge.get("points", []):
				to_street = minf(to_street, Vector2(float(point[0]), float(point[1])).distance_to(Vector2((frame * Vector3.ZERO).x, (frame * Vector3.ZERO).z)))

		# What the frontage has free in front of the wall, and where the door sits, since a
		# building scene has to land without sealing its own entrance.
		var door_z: float = float(plan.get("door_z", 0.0))
		var door_clear: float = float(plan.get("door_clear", 0.0))
		var drop: float = float(plan.get("door_drop", 0.0))
		var step: float = float(plan.get("step_depth", 0.0))
		print("YAKI_INFO box %d: %.2f x %.2f m, %d floor(s), plan '%s'" % [
			index, size.x, size.y, floors, str(plan.get("plan", "?"))])
		if unbuilt:
			print("YAKI_INFO   NO built footway at its front (footway_gap INF at all three samples): its street is still painted ground, %.0f m from the nearest real kerb" % to_street)
		else:
			print("YAKI_INFO   built footway gap at its front, left/middle/right: %.2f / %.2f / %.2f m (worst %.2f)" % [
				gaps[0], gaps[1], gaps[2], worst_gap])
		print("YAKI_INFO   door: porch z %.2f, clear %.2f m, drop %.2f m, step depth %.2f m" % [door_z, door_clear, drop, step])
		if unbuilt:
			unbuilt_plots.append("box %d (%.0f m from a built kerb)" % [index, to_street])
		elif worst_gap < FOOTWAY_KEEP:
			tight.append("box %d (%.2f m)" % [index, worst_gap])
		else:
			usable += 1

	_check(found >= 1, "the map has %d %s plot(s) to consider" % [found, TRADE])
	# Not a verdict on the asset — it is the envelope. A plot whose own front is already within
	# the footway cannot take a building whose authored footprint is larger than the plot's, and a
	# plot with room still has to be matched against Codex's measured footprint before anyone
	# calls it a site.
	print("YAKI_INFO of %d plots: %d with %.1f m or more of built footway clear, %d too tight, %d on streets with no built footway at all%s" % [
		found, usable, FOOTWAY_KEEP, tight.size(), unbuilt_plots.size(),
		"" if unbuilt_plots.is_empty() else " - " + ", ".join(unbuilt_plots)])
	# The consequence worth stating rather than leaving to be inferred.
	if unbuilt_plots.size() == found:
		print("YAKI_INFO So NO yakitori plot stands on a finished street. That cuts both ways: the failure that killed vending - a visible envelope overhanging a protected built footway - cannot happen at either plot today, because there is no built footway to overhang; and a finished building would stand on painted ground, which is the same mismatch as one kerb family done well beside flat colour. It also means a footway conflict could appear LATER, when that street is built, and nothing would re-check it.")
	print("YAKI_INFO NOT measured here, by agreement: the asset's own footprint, its collision, its nine sockets, and whether any of this fits them. That is Codex's half.")
	print("YAKI_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
