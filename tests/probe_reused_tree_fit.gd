extends SceneTree
## Does the citywide trunk collider fit the REUSED original trees, not just the placeholder?
##   godot --headless --path . --script res://tests/probe_reused_tree_fit.gd
##
## `Blockout._tree_colliders` gives every entry in `data.trees` a cylinder of **0.22 of the row's
## scale** in radius and **3.2 of it** tall, and those numbers were read off the placeholder
## trunk mesh: rungs at -1.6 and 1.6, widths flaring 0.38 at the ground and tapering
## 0.26 / 0.20 / 0.15 up it.
##
## But 24 of those trees are no longer that mesh. `map1_original_street_trees.gd` (Codex's
## adapter) replaces the shop-row anchors with original Midori models and suppresses the
## placeholder instances by **scaling them to zero** — the rows stay in `data.trees`, so my
## collider loop still gives those 24 a placeholder-shaped cylinder for a tree that is no longer
## placeholder-shaped. Codex asked for exactly this check and its own report says in terms
## "no collision or FPS claim", so nobody has measured the fit yet.
##
## The adapter normalises each model to `HEIGHT` metres and then applies the row's scale
## (`native.basis * Basis.from_scale(ONE * HEIGHT / info.height)`), so both the model and my
## cylinder scale linearly with the row and the comparison can be made once at unit scale.
##
## What a mismatch means, in the two directions:
##   * collider **thinner** than the bark — a player's capsule pushes into the visible trunk
##     before anything stops it, and the tree looks soft.
##   * collider **thicker** than the bark — a player is held off the trunk by an invisible wall,
##     which is the worse of the two because there is nothing on screen to explain it.
##
## Read-only: it loads the prototypes and measures them. It builds no world and edits nothing.
## Prints FIT_INFO lines, FIT_PASS / FIT_FAIL, and FIT_DONE passed=N failed=M.

const Landscape = preload("res://scripts/midori_south_street_landscape.gd")
const MeshArrays = preload("res://scripts/midori_south_street_mesh_arrays.gd")

const MODELS := ["Tree EZTree0.Medium011", "Tree EZTree0.Medium010"]
const HEIGHT := 6.4                  # the adapter's target height per unit of row scale
## What `Blockout._tree_colliders` now gives each kind, per unit of row scale. The two model
## figures are Codex's, from 64-ray cross-sections of the installed trees; this probe measures the
## prototypes on disk and so is a cross-check from an independent path, NOT the source of them.
## Where the two disagree, the live scene wins: see the dedup note in `_bark`.
const RADIUS_BY_MODEL := {
	"Tree EZTree0.Medium011": 0.15,
	"Tree EZTree0.Medium010": 0.14,
}
const MY_RADIUS := 0.25              # the placeholder's figure, used where a model has none
const MY_HIGH := 3.2                 # ditto, the cylinder's height
## The heights a player's capsule actually meets a trunk at, measured from the trunk's foot.
const BANDS: Array[float] = [0.2, 0.6, 1.0, 1.4, 1.8]
## The bark part is the whole woody tree, limbs included, and the first run of this probe reported
## the reused models as "10.6x too thin" at 1.4 m because a limb reaches 2.3 m out there. A limb
## is not a trunk: it is collided for the same reason a crown is, which is to say not at all — you
## duck under it or push through it, and a solid one would wall off a footway. So the trunk is
## taken as the bark within this distance of the tree's own axis, and everything beyond it is
## reported separately as the spread rather than silently averaged in.
const TRUNK_COLUMN := 0.6
## Up to here the verdict is asserted; above it the readings are printed and not judged. A player
## pushes against a tree with their legs and chest, and above about this height both models stop
## being a trunk at all: Medium010's column reads 0.574 m at 1.8 m up because that is where it
## forks, and a cylinder that fattened to half a metre at head height to "fit" would be a
## wall nobody can see. Under-covering a fork is the correct behaviour, not a tolerated error.
const ASSERT_UP_TO := 1.0
## The placeholder trunk's own profile, read off `Blockout._tree_trunk_mesh`: heights above the
## foot against the authored half-width there. Here so that one shared radius can be judged
## against both the mesh it was derived from and the models that replaced it.
const PLACEHOLDER: Array[Vector2] = [Vector2(0.0, 0.38), Vector2(0.5, 0.26), Vector2(2.0, 0.20), Vector2(3.2, 0.15)]

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("FIT_%s %s" % ["PASS" if ok else "FAIL", text])


## The bark of one original model, normalised exactly as the adapter normalises it: every bark
## vertex as a height above the trunk's foot and a distance out from its axis.
func _bark(model: String) -> Dictionary:
	var prototype: Node3D = Landscape._prototype(Landscape.TREE_PACK, model)
	if prototype == null: return {"ok": false, "error": "missing prototype " + model}
	var bark: MeshInstance3D = null
	var bounds := AABB()
	var first := true
	var bark_points: Array[Vector3] = []
	var bark_raw: Array[Vector3] = []
	for child: Node in prototype.get_children():
		var part := child as MeshInstance3D
		if part == null or part.mesh == null: continue
		var arrays: Array = MeshArrays.read(part.mesh, 0)
		if arrays.size() != Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX] == null: continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			var point: Vector3 = part.transform * vertex
			bounds = AABB(point, Vector3.ZERO) if first else bounds.expand(point)
			first = false
		if str(part.name).to_lower().contains("branches"):
			bark = part
			# **Deduplicated AND left in raw vertex space, both as the adapter does.** Two separate
			# mistakes here gave this probe a wrong anchor and so wrong radii throughout: taking
			# every vertex of every triangle instead of the unique ones, and — the one that
			# actually mattered — looking for the lowest authored ring *after* `part.transform`
			# rather than before it. The bark part is rotated, so the authored bottom ring is not
			# the lowest row of points once transformed, and the ring came back as ONE vertex
			# instead of seven. The anchor was then a single off-centre point and every radius was
			# measured from the wrong axis. That is how this probe reported these trunks as
			# 0.24-0.28 when Codex's 64-ray measurement of the same trees in the live scene says
			# 0.15-0.21, and why a 0.25 collider got installed on all 24 of them.
			var unique := {}
			for vertex: Vector3 in vertices: unique[vertex] = true
			for vertex: Vector3 in unique: bark_raw.append(vertex)
	if bark == null or bark_raw.is_empty() or bounds.size.y <= 0.001:
		prototype.free()
		return {"ok": false, "error": model + " has no bark part or no bounds"}
	for vertex: Vector3 in bark_raw: bark_points.append(bark.transform * vertex)
	# The adapter's own anchor: the centre of the lowest authored bark ring, found in raw vertex
	# space and only then transformed.
	var low := INF
	for vertex: Vector3 in bark_raw: low = minf(low, vertex.y)
	var ring: Array[Vector3] = []
	for vertex: Vector3 in bark_raw:
		if absf(vertex.y - low) <= 0.0001: ring.append(bark.transform * vertex)
	# The adapter asserts this ring is exactly seven vertices and refuses the asset otherwise, so
	# anything else here means this probe is not looking at what the adapter looks at.
	if ring.size() != 7:
		prototype.free()
		return {"ok": false, "error": "%s lowest bark ring is %d vertices, not the 7 the adapter requires - the anchor would be wrong" % [model, ring.size()]}
	var anchor := Vector3.ZERO
	var ring_low := INF
	for point: Vector3 in ring:
		anchor += point
		ring_low = minf(ring_low, point.y)
	anchor /= float(ring.size())
	anchor.y = ring_low
	var norm: float = HEIGHT / bounds.size.y
	var out: Array = []
	for point: Vector3 in bark_points:
		out.append(Vector2(
			(point.y - anchor.y) * norm,                                   # height above the foot
			Vector2(point.x - anchor.x, point.z - anchor.z).length() * norm))  # out from the axis
	var triangles: int = bark_points.size() / 3
	prototype.free()
	return {"ok": true, "points": out, "norm": norm, "raw_height": bounds.size.y, "ring": ring.size(), "bark_vertices": bark_points.size(), "triangles": triangles}


func _run() -> void:
	print("FIT_INFO my collider, per unit of row scale: radius %.3f m, height %.2f m, taken off the placeholder trunk" % [MY_RADIUS, MY_HIGH])
	var worst_ratio := 0.0
	var worst_text := ""
	var measured := 0
	for model: String in MODELS:
		var bark: Dictionary = _bark(model)
		if not bool(bark.get("ok", false)):
			_check(false, "could not measure %s: %s" % [model, str(bark.get("error", "?"))])
			continue
		measured += 1
		print("FIT_INFO %s: authored %.3f m tall, normalised by %.4f to reach %.2f m; bark %d vertices, lowest ring %d" % [
			model, float(bark.raw_height), float(bark.norm), HEIGHT, int(bark.bark_vertices), int(bark.ring)])
		var points: Array = bark.points
		# Each model against ITS own radius, not one shared number: the whole finding here is that
		# these two trees and the placeholder are three different trunks.
		var radius: float = float(RADIUS_BY_MODEL.get(model, MY_RADIUS))
		for band: float in BANDS:
			# Every bark vertex within 20 cm of this height: the trunk column and the limbs beyond
			# it counted apart, because only the column is what a collider should be matching.
			var trunk := 0.0
			var spread := 0.0
			var near := 0
			for pair: Vector2 in points:
				if absf(pair.x - band) > 0.2: continue
				near += 1
				spread = maxf(spread, pair.y)
				if pair.y <= TRUNK_COLUMN: trunk = maxf(trunk, pair.y)
			if near == 0:
				print("FIT_INFO   %.1f m up: no bark authored at this height" % band)
				continue
			if trunk <= 0.0:
				print("FIT_INFO   %.1f m up: no trunk within %.1f m of the axis, only limbs out to %.2f m" % [band, TRUNK_COLUMN, spread])
				continue
			var ratio: float = trunk / radius
			var away: float = maxf(ratio, 1.0 / maxf(ratio, 0.0001))
			print("FIT_INFO   %.1f m up: trunk %.3f m, limbs out to %.2f m; its cylinder %.3f m, %s by %.2fx" % [
				band, trunk, spread, radius, "too thin" if ratio > 1.0 else "too thick", away])
			if band <= ASSERT_UP_TO and away > worst_ratio:
				worst_ratio = away
				worst_text = "%s at %.1f m up: trunk %.3f m against its %.3f m" % [model, band, trunk, radius]

	# The placeholder's own profile against the same radius, so the verdict is about one shared
	# shape fitting two different trees rather than about the reused models alone.
	var worst_placeholder := 0.0
	for pair: Vector2 in PLACEHOLDER:
		if pair.x > MY_HIGH: continue
		var ratio: float = pair.y / MY_RADIUS
		var away: float = maxf(ratio, 1.0 / maxf(ratio, 0.0001))
		# The flare at the very foot is excluded: it is 0.38 at ground level and a player's capsule
		# never meets it, being wider than the step it would have to stand on.
		if pair.x >= 0.4: worst_placeholder = maxf(worst_placeholder, away)
		print("FIT_INFO placeholder at %.1f m up: authored %.3f m against my %.3f m (%.2fx)%s" % [
			pair.x, pair.y, MY_RADIUS, away, "  [foot flare, not counted]" if pair.x < 0.4 else ""])

	_check(measured == MODELS.size(), "both reused models could be measured: %d of %d" % [measured, MODELS.size()])
	_check(worst_placeholder <= 1.25, "the same radius still fits the placeholder trunk within a quarter: worst %.2fx" % worst_placeholder)
	# A quarter either way is the line: a player's capsule is 0.36 m in radius, so being out by
	# more than about 5 cm on a 0.22 m trunk is the difference between brushing bark and being
	# stopped by nothing. This is the whole point of the probe, so it is an assertion and not a
	# printed note.
	_check(worst_ratio > 0.0 and worst_ratio <= 1.25, "the collider fits the reused trunks within a quarter from the ground to %.1f m: worst %.2fx (%s)" % [ASSERT_UP_TO, worst_ratio, worst_text])
	print("FIT_INFO the 24 reused trees keep their row scale, so a ratio here applies at every one of them")
	print("FIT_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
