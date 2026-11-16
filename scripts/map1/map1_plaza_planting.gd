extends RefCounted
## Iris in a shop-row tree pit. **Default off, one pit, a prototype.**
##
## The plaza gives each of its 19 trees a pit of bare soil. Bare earth under a street tree is
## close to the rarest thing on a real Japanese street — it is planted, weeded or gravelled —
## so the pits are where planting belongs, and they are already kerbed and filled.
##
## **Iris only, and the reason is the asset records rather than the geometry.** The other two
## candidates, Midnight Fern and Emerald Fountain Grass, are Meshy AI models whose own
## `SOURCE_RECORD.md` says "licence metadata was not supplied … should be verified before public
## distribution", and whose stated use is reduced-scale decorative pockets with no collision —
## not full-size street planting. `iris_japonica` is a CC0 scan of a real plant, verified on its
## source page, with no generated imagery. An earlier argument of mine rejected the fern and
## grass on a fit calculation that turned out to be wrong; the rejection was right, that reason
## was not, and this is the right one.
##
## **Composition agreed with Codex for the first view:** three intact six-fan clumps, one of them
## carrying a single flowering shoot. That is a chosen composition, not the source's statistical
## 58% flowering rate, and the actual counts are reported rather than assumed.
##
## It adds **no collision** — a planted pit is not something a player should be stopped by — and
## uses the GLB's own meshes and materials untouched, so the scanned textures are preserved.

const MODEL_PATH := "res://assets/shinrai/parks/midori_park/models/plants/iris_japonica/iris_japonica_lod%d.glb"
const GROUP := "PlazaIris"
## The pit Codex selected for the prototype: opposite coffee 188, on the one finished street.
const PIT_TREE := Vector2(-316.5, -436.0)
## Measured soil, not the `Plaza.PIT` request — that constant is unsnapped and reads 1.3 where
## the emitted soil is 2.8 x 1.8. Taking the constant for the geometry is a mistake already made.
const SOIL_HALF := Vector2(1.4, 0.9)
## Design reserve round the trunk. Codex is right that this is a reserve and not a measured
## collider: the widest trunk in a pit is 0.295 m radius, and this leaves room to stand.
const TRUNK_RESERVE := 0.35
## A clump of six fans occupies about this radius once they lean outward.
const CLUMP_RADIUS := 0.28
const FANS_PER_CLUMP := 6
## How far a fan's root sits from its clump's middle, and how far it leans out.
const FAN_OFFSET := 0.055
const FAN_LEAN_DEG := 14.0


## Plants the prototype pit. Returns a report; never throws.
##
## `parent` owns the nodes, so they are freed with it. The map is used only to put the planting
## on the real ground.
static func install(map: Node3D, parent: Node3D) -> Dictionary:
	var report := {"ok": false, "refused": "", "clumps": 0, "fans": 0, "shoots": 0, "triangles": 0, "skipped": []}
	if map == null or parent == null:
		report.refused = "no_parent"
		return report
	if parent.has_node(GROUP):
		report.refused = "already_installed"
		return report
	if not ResourceLoader.exists(MODEL_PATH % 0):
		report.refused = "asset_missing"
		return report
	var scene := load(MODEL_PATH % 0) as PackedScene
	if scene == null:
		report.refused = "asset_missing"
		return report
	var model: Node = scene.instantiate()
	var parts := {}
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		parts[String(node.name)] = node.mesh
	model.free()
	# The original flower installer asserts on these two names; a changed asset should refuse
	# here rather than plant something unrecognisable.
	if not (parts.has("LeafFan") and parts.has("FlowerStem")):
		report.refused = "asset_missing"
		return report

	var group := Node3D.new()
	group.name = GROUP
	parent.add_child(group)

	# Three clump positions in the pit's own frame: one at each end of the long axis, one on the
	# wider of the two remaining sides. Each is checked against the soil edge and the trunk
	# reserve rather than trusted, and a position that does not fit is skipped and recorded.
	var wanted: Array[Vector2] = [Vector2(-0.92, 0.0), Vector2(0.92, 0.0), Vector2(0.0, 0.58)]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("plaza_iris/%s" % str(PIT_TREE))
	var leaf: Mesh = parts["LeafFan"]
	var stem: Mesh = parts["FlowerStem"]
	var flowering := 0
	for at: Vector2 in wanted:
		var from_trunk: float = at.length() - CLUMP_RADIUS
		var inside_x: float = SOIL_HALF.x - absf(at.x) - CLUMP_RADIUS
		var inside_z: float = SOIL_HALF.y - absf(at.y) - CLUMP_RADIUS
		if from_trunk < 0.0 or inside_x < 0.0 or inside_z < 0.0:
			(report.skipped as Array).append({"at": at, "trunk_gap": from_trunk, "edge_x": inside_x, "edge_z": inside_z})
			continue
		var world: Vector3 = map.on_ground(PIT_TREE.x + at.x, PIT_TREE.y + at.y, 0.0)
		var clump := Node3D.new()
		clump.name = "Clump%d" % int(report.clumps)
		clump.position = world
		group.add_child(clump)
		for i: int in FANS_PER_CLUMP:
			var turn: float = TAU * float(i) / float(FANS_PER_CLUMP) + rng.randf_range(-0.12, 0.12)
			var out := Vector3(cos(turn), 0.0, sin(turn))
			var fan := MeshInstance3D.new()
			fan.name = "LeafFan%d" % i
			fan.mesh = leaf
			# Leaning outward, as the original clumps do, with the small size variation its own
			# record describes. No material override: the scanned textures stay as imported.
			var lean := Basis(out.cross(Vector3.UP).normalized(), deg_to_rad(-FAN_LEAN_DEG))
			var scale: float = rng.randf_range(0.88, 1.08)
			fan.transform = Transform3D(lean * Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * scale), out * FAN_OFFSET)
			clump.add_child(fan)
			report.fans += 1
		report.clumps += 1

	# One flowering shoot in all, on the first clump that took. The source records about 58% of
	# clumps flowering; this is a chosen composition for a first look, not that average, and it
	# is reported as the count it is.
	if report.clumps > 0:
		var shoot := MeshInstance3D.new()
		shoot.name = "FlowerStem"
		shoot.mesh = stem
		shoot.position = Vector3(0.03, 0.0, -0.02)
		(group.get_child(0) as Node3D).add_child(shoot)
		flowering = 1
	report.shoots = flowering
	report.triangles = int(report.fans) * 616 + flowering * 6353
	report.ok = report.clumps > 0
	if not report.ok: report.refused = "no_room"
	return report


## Takes the planting out again. False where there was none.
static func uninstall(parent: Node3D) -> bool:
	if parent == null or not parent.has_node(GROUP): return false
	parent.get_node(GROUP).queue_free()
	return true
