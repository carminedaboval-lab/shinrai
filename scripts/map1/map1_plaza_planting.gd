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
## Codex's conservative horizontal envelope for a clump, from the raw leaf bounds at the maximum
## proposed tilt and size — not a guess at how wide a clump "looks".
const CLUMP_RADIUS := 0.40644
const FANS_PER_CLUMP := 6
## **The authored assembly, read off the original producer rather than invented.** The leaf
## transform is anisotropic and the rhizome origin is part of it: centring a fan on its own AABB
## or normalising it to a 1 m plant would throw both away. Lean and size variation are the
## original's ranges, and the fan scale is its own `Vector3(1.35, 1.18, 1.35) * size * variation`.
const FAN_SIZE := 1.10
const FAN_SCALE := Vector3(1.35, 1.18, 1.35)
const FAN_LEAN_RAD := Vector2(0.30, 0.50)
const FAN_VARIATION := Vector2(0.80, 1.00)
## Beside clump A, at the original's yaw-relative shoot offset.
const SHOOT_OFFSET := 0.045
## The original embeds a root this far under the soil surface; the pit's soil top is the plaza's
## own ground + LIFT, so the root sits at ground + 0.004.
const ROOT_UNDER_SOIL := 0.008
const SOIL_LIFT := 0.012
## Clump root offsets from the tree centre, with a fixed yaw each. Irregular on purpose: three
## plants round a trunk do not sit on a symmetry. Codex measured these against the soil edge
## (minimum margin 0.0636 m) and the trunk reserve (clearance 0.0651 m).
const CLUMPS: Array = [
	{"at": Vector2(-0.85, -0.35), "yaw": 0.0, "shoot": true},
	{"at": Vector2(0.85, -0.35), "yaw": 2.1, "shoot": false},
	{"at": Vector2(0.70, 0.43), "yaw": 4.2, "shoot": false},
]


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
	# A private sequence, so planting cannot disturb any other RNG stream in the map — the lesson
	# from a colour change that silently re-rolled every tree's pose.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("plaza_iris/%.1f,%.1f" % [PIT_TREE.x, PIT_TREE.y])
	var leaf: Mesh = parts["LeafFan"]
	var stem: Mesh = parts["FlowerStem"]
	for spec: Dictionary in CLUMPS:
		var at: Vector2 = spec.at
		var from_trunk: float = at.length() - CLUMP_RADIUS - TRUNK_RESERVE
		var inside_x: float = SOIL_HALF.x - absf(at.x) - CLUMP_RADIUS
		var inside_z: float = SOIL_HALF.y - absf(at.y) - CLUMP_RADIUS
		if from_trunk < 0.0 or inside_x < 0.0 or inside_z < 0.0:
			(report.skipped as Array).append({"at": at, "trunk_gap": from_trunk, "edge_x": inside_x, "edge_z": inside_z})
			continue
		var ground: Vector3 = map.on_ground(PIT_TREE.x + at.x, PIT_TREE.y + at.y, 0.0)
		var clump := Node3D.new()
		clump.name = "Clump%d" % int(report.clumps)
		# Soil top is the plaza's ground plus its lift; the original embeds the root just under it.
		clump.position = Vector3(ground.x, ground.y + SOIL_LIFT - ROOT_UNDER_SOIL, ground.z)
		clump.rotation.y = float(spec.yaw)
		group.add_child(clump)
		for i: int in FANS_PER_CLUMP:
			var turn: float = TAU * float(i) / float(FANS_PER_CLUMP)
			var out := Vector3(cos(turn), 0.0, sin(turn))
			var fan := MeshInstance3D.new()
			fan.name = "LeafFan%d" % i
			fan.mesh = leaf
			var lean: float = rng.randf_range(FAN_LEAN_RAD.x, FAN_LEAN_RAD.y)
			var variation: float = rng.randf_range(FAN_VARIATION.x, FAN_VARIATION.y)
			# Yaw out, then lean away from the middle, then the authored anisotropic leaf scale.
			# No material override anywhere: the scanned textures stay exactly as imported.
			var basis := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, lean) * Basis.from_scale(FAN_SCALE * FAN_SIZE * variation)
			fan.transform = Transform3D(basis, Vector3.ZERO)
			clump.add_child(fan)
			report.fans += 1
		if bool(spec.shoot):
			var shoot := MeshInstance3D.new()
			shoot.name = "FlowerStem"
			shoot.mesh = stem
			shoot.position = Vector3(SHOOT_OFFSET, 0.0, 0.0)
			clump.add_child(shoot)
			report.shoots += 1
		report.clumps += 1

	# Reported as counted, not as the source's 58% average — and that average would give TWO
	# shoots on three clumps, not one, so the prototype is deliberately sparser than the original
	# roll rather than a sample of it. (Codex's correction.)
	report.triangles = int(report.fans) * 616 + int(report.shoots) * 6353
	report.ok = report.clumps > 0
	if not report.ok: report.refused = "no_room"
	return report


## Takes the planting out again. False where there was none.
static func uninstall(parent: Node3D) -> bool:
	if parent == null or not parent.has_node(GROUP): return false
	parent.get_node(GROUP).queue_free()
	return true
