extends Node3D
## The town's street lights seen from afar, after dark (night pass, 2026-12-16).
##
## Only about 2 km of Map 1's 35 km of road has real street sides, and only those have street
## lamps. By day nobody notices, but after dark every other road was a black gap: from a roof,
## or down a long arterial, the town had lit windows and no street lighting at all, which is
## the first thing that gives a night city away as fake.
##
## So, at dusk and at night only, the roads of the plan get the light of their lamps as seen from
## a distance: a small glowing lens at the height a lamp hangs, and the faint pool it throws on
## the road. They are drawn only beyond FADE_BEGIN and come in smoothly by FADE_FULL, so up close
## the real lamps (and the real dark) are what is there; at 120 m a lamp's head is four pixels
## and its pole is invisible at night anyway. Nothing collides: nothing here can be reached.
##
## Placed by rule from a seed: spacing by road class, jittered, a lamp now and then dead, old
## sodium lamps mixed in among the white LED ones (more of them on the old roads), one side or
## both by class, and none within REAL_CLEAR of a real lamp. Two MultiMeshes, two draw calls.
## Lanes with no centre line are found in the ground picture (_lay_lanes).
## Off with `map.night_far_lamps = false` (command line: -- --no-far-lamps).

const FADE_BEGIN := 120.0
const FADE_FULL := 170.0
const REAL_CLEAR := 26.0
## [spacing m, both sides, head height m, sodium share]
const CLASSES := {
	"ring": [31.0, true, 8.5, 0.15],
	"arterial": [33.0, true, 9.0, 0.12],
	"grid": [35.0, true, 7.5, 0.15],
	"collector": [38.0, false, 4.8, 0.18],
	"old": [30.0, false, 4.8, 0.55],
	"country": [72.0, false, 4.8, 0.40],
}
const LED := Color(0.96, 0.95, 0.90)
const SODIUM := Color(1.0, 0.66, 0.32)

var report: Dictionary = {}

const LENS_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
uniform float fade_begin = 150.0;
uniform float fade_full = 205.0;
uniform float energy = 30.0;
varying float fade;
varying float dim;
void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float dist = length(centre);
	// Never smaller than about a pixel and a half, so a far lamp does not crawl; what is spread
	// wider is dimmed to the same light.
	float size = max(0.42, dist * 0.0021);
	dim = (0.42 * 0.42) / (size * size);
	fade = smoothstep(fade_begin, fade_full, dist);
	VERTEX = centre + vec3(VERTEX.xy * size, 0.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p, p);
	float core = exp(-r * 9.0) + 0.18 * exp(-r * 2.2);
	ALBEDO = COLOR.rgb * core * fade * dim * energy;
}
"""

const POOL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float fade_begin = 150.0;
uniform float fade_full = 205.0;
uniform float energy = 0.30;
varying float fade;
void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	fade = smoothstep(fade_begin, fade_full, length(centre));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Brightest under the lamp, falling off as a spot's pool does, slightly longer along the road.
	float r = dot(p * vec2(1.0, 1.25), p * vec2(1.0, 1.25));
	float pool = exp(-r * 3.2) * (1.0 - smoothstep(0.7, 1.0, r));
	ALBEDO = COLOR.rgb * pool * fade * energy;
}
"""


## The player's camera carries its own CameraAttributesPractical (for the aim's depth of field,
## player.gd), and a camera's own attributes replace the WorldEnvironment's whole: so in play the
## dusk and night camera never opened up as it does in every capture, and the owner played a
## different exposure from the one tuned here. After dark, whatever camera is current and has
## attributes of its own without auto exposure gets the map's auto exposure copied onto that
## same object (its depth of field untouched). Checked twice a second: a current-camera lookup.
var _since_check := 0.0
var cameras_matched := 0


func _process(delta: float) -> void:
	_since_check += delta
	if _since_check < 0.5: return
	_since_check = 0.0
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera == null: return
	var own := camera.attributes as CameraAttributesPractical
	if own == null or own.auto_exposure_enabled: return
	var sky := get_parent().get_node_or_null("Sky") as WorldEnvironment
	if sky == null: return
	var want := sky.camera_attributes as CameraAttributesPractical
	if want == null or want == own or not want.auto_exposure_enabled: return
	own.auto_exposure_enabled = true
	own.auto_exposure_scale = want.auto_exposure_scale
	own.auto_exposure_speed = want.auto_exposure_speed
	own.auto_exposure_min_sensitivity = want.auto_exposure_min_sensitivity
	own.auto_exposure_max_sensitivity = want.auto_exposure_max_sensitivity
	cameras_matched += 1
	print("MAP1_NIGHT camera exposure matched to the map's (", camera.get_path(), ")")


static func install(map: Node3D) -> Node3D:
	var node := new()
	node.name = "NightFarLamps"
	map.add_child(node)
	# The real lamps are built after this is installed (with the street sides), so the far ones,
	# which keep clear of them, are laid once the whole map is up.
	node.call_deferred("_lay", map)
	return node


func _lay(map: Node3D) -> void:
	if not bool(map.get("night_far_lamps")): return
	var began := Time.get_ticks_usec()
	var real: Array[Vector2] = []
	for edge: Node3D in map.street_edges:
		for child: Node in edge.get_children():
			if child is Node3D and str(child.name).begins_with("Lamp_"):
				var at := (child as Node3D).global_position
				real.append(Vector2(at.x, at.z))
	var grid := {}
	for at: Vector2 in real:
		var key := Vector2i(floori(at.x / REAL_CLEAR), floori(at.y / REAL_CLEAR))
		if not grid.has(key): grid[key] = []
		grid[key].append(at)
	var heads: Array[Transform3D] = []
	var pools: Array[Transform3D] = []
	var colours: Array[Color] = []
	var dead := 0
	var near_real := 0
	var rng := RandomNumberGenerator.new()
	var road_index := 0
	for road: Dictionary in map.plan.get("roads", []):
		road_index += 1
		var kind := str(road.get("class", ""))
		if not CLASSES.has(kind): continue
		var rule: Array = CLASSES[kind]
		var spacing: float = rule[0]
		var both: bool = rule[1]
		var high: float = rule[2]
		var sodium_share: float = rule[3]
		rng.seed = hash("night_lamps_%d_%s" % [road_index, str(road.get("name", ""))])
		var half := float(road.get("width", 8.0)) * 0.5
		var points: Array = road.get("points", [])
		# A road is lit by one contractor at a time: its lamps share a kind, mostly.
		var road_sodium := rng.randf() < sodium_share
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var carry := rng.randf_range(0.2, 0.9) * spacing
		for i: int in range(points.size() - 1):
			var a := Vector2(float(points[i][0]), float(points[i][1]))
			var b := Vector2(float(points[i + 1][0]), float(points[i + 1][1]))
			var length := a.distance_to(b)
			if length < 1.0: continue
			var dir := (b - a) / length
			var normal := Vector2(-dir.y, dir.x)
			var s := carry
			var count := 0
			while s < length:
				count += 1
				# Staggered on a two-sided road; on a one-sided road the line now and then
				# crosses over, as a pole line does where it changes sides.
				var this_side := side
				if both: this_side = side * (1.0 if count % 2 == 0 else -1.0)
				elif rng.randf() < 0.06: side = -side
				var foot := a + dir * s
				var head := foot + normal * this_side * maxf(half - 0.9, 1.0)
				s += spacing * rng.randf_range(0.82, 1.18)
				if rng.randf() < 0.05:
					dead += 1
					continue
				if _near(grid, head):
					near_real += 1
					continue
				var y: float = map.ground_height(head.x, head.y)
				var lift := high + rng.randf_range(-0.25, 0.25)
				heads.append(Transform3D(Basis(), Vector3(head.x, y + lift, head.y)))
				var pool_at := foot + normal * this_side * maxf(half - 2.6, 0.0)
				var py: float = map.ground_height(pool_at.x, pool_at.y) + 0.12
				var reach := clampf(lift * 1.6, 7.0, 15.0)
				var yaw := atan2(dir.x, dir.y)
				pools.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(reach, 1.0, reach)), Vector3(pool_at.x, py, pool_at.y)))
				var odd := rng.randf() < 0.07   # the odd replacement of the other kind
				var warm := road_sodium != odd
				var colour := SODIUM if warm else LED
				# LED heads differ a little in colour from batch to batch; sodium ones in age.
				colour = colour.lerp(Color(0.85, 0.92, 1.0) if not warm else Color(1.0, 0.55, 0.25), rng.randf() * 0.35)
				colours.append(colour)
			carry = s - length
	var on_plan_roads := heads.size()
	_lay_lanes(map, grid, heads, pools, colours)
	_multi(heads, colours, _lens_mesh(), LENS_SHADER, "Lenses")
	_multi(pools, colours, _pool_mesh(), POOL_SHADER, "Pools")
	report = {"lamps": heads.size(), "on_plan_roads": on_plan_roads, "on_lanes": heads.size() - on_plan_roads, "dead": dead, "near_real_skipped": near_real, "real_lamps": real.size(), "lay_ms": float(Time.get_ticks_usec() - began) / 1000.0}
	print("MAP1_NIGHT_FAR_LAMPS ", JSON.stringify(report))


## The town's lanes and side streets have no centre line anywhere, only the ground picture (a
## pixel a metre). Their lamps go along the picture's road edges: every 4 m sample that is road
## with a non-road neighbour is a place a pole could stand. Visited in a seeded shuffle and kept
## only where no lamp is nearer than a lamp spacing, they fall along each lane at irregular
## intervals, on whichever side came first, the way pole lamps do.
const LANE_STEP := 4
const LANE_SPACING := 27.0
const WIDE_SPACING := 33.0


func _lay_lanes(map: Node3D, real_grid: Dictionary, heads: Array[Transform3D], pools: Array[Transform3D], colours: Array[Color]) -> void:
	var image: Image = map.get("ground_image")
	var world: Node3D = map.get("world")
	if image == null or world == null: return
	var roads: Dictionary = world.get("_roads")
	if roads == null or roads.is_empty(): return
	var cols := image.get_width() / LANE_STEP
	var rows := image.get_height() / LANE_STEP
	var mask := PackedByteArray()
	mask.resize(cols * rows)
	for j: int in rows:
		for i: int in cols:
			var c := image.get_pixel(i * LANE_STEP, j * LANE_STEP)
			if roads.has(Color8(c.r8, c.g8, c.b8).to_rgba32()): mask[j * cols + i] = 1
	var candidates: Array[Vector4i] = []
	for j: int in range(1, rows - 1):
		for i: int in range(1, cols - 1):
			var here := j * cols + i
			if mask[here] == 0: continue
			var out := Vector2i.ZERO
			if mask[here + 1] == 0: out = Vector2i(1, 0)
			elif mask[here - 1] == 0: out = Vector2i(-1, 0)
			elif mask[here + cols] == 0: out = Vector2i(0, 1)
			elif mask[here - cols] == 0: out = Vector2i(0, -1)
			if out != Vector2i.ZERO: candidates.append(Vector4i(i * LANE_STEP, j * LANE_STEP, out.x, out.y))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311
	for k: int in range(candidates.size() - 1, 0, -1):
		var other := rng.randi_range(0, k)
		var keep := candidates[k]
		candidates[k] = candidates[other]
		candidates[other] = keep
	var placed := {}
	for t: Transform3D in heads: _place(placed, Vector2(t.origin.x, t.origin.z))
	var origin: Vector2 = map.frame.position
	for cand: Vector4i in candidates:
		var rough := origin + Vector2(cand.x, cand.y)
		if _crowded(placed, rough, LANE_SPACING) or _near(real_grid, rough): continue
		# The last road pixel before the edge, and how wide the road is from there across.
		var edge := Vector2i(cand.x, cand.y)
		for step: int in LANE_STEP:
			if not _road(image, roads, edge + Vector2i(cand.z, cand.w)): break
			edge += Vector2i(cand.z, cand.w)
		var wide := 0
		while wide < 40 and _road(image, roads, edge - Vector2i(cand.z, cand.w) * wide): wide += 1
		if wide < 4: continue   # a footpath or a gap between buildings: no lamp
		var inward := -Vector2(cand.z, cand.w)
		var head := origin + Vector2(edge) + Vector2(0.5, 0.5) + inward * 0.7
		if wide >= 12 and _crowded(placed, head, WIDE_SPACING): continue
		if world.call("solid_at", head.x, head.y): continue
		_place(placed, head)
		if rng.randf() < 0.05: continue   # a dead lamp
		var high := (8.5 if wide >= 12 else 4.8) + rng.randf_range(-0.2, 0.2)
		heads.append(Transform3D(Basis(), Vector3(head.x, map.ground_height(head.x, head.y) + high, head.y)))
		var pool_at := head + inward * minf(wide * 0.35, 3.0)
		var reach := clampf(high * 1.6, 7.0, 14.0)
		pools.append(Transform3D(Basis(Vector3.UP, atan2(inward.x, inward.y)).scaled(Vector3(reach, 1.0, reach)), Vector3(pool_at.x, map.ground_height(pool_at.x, pool_at.y) + 0.12, pool_at.y)))
		# A neighbourhood keeps the lamps it was given: old sodium in some, white LED in most.
		var patch := Vector2i(floori(head.x / 140.0), floori(head.y / 140.0))
		var warm := (absi(hash(patch)) % 100) < 18
		if rng.randf() < 0.07: warm = not warm
		var colour := SODIUM if warm else LED
		colours.append(colour.lerp(Color(0.85, 0.92, 1.0) if not warm else Color(1.0, 0.55, 0.25), rng.randf() * 0.35))


func _road(image: Image, roads: Dictionary, p: Vector2i) -> bool:
	if p.x < 0 or p.y < 0 or p.x >= image.get_width() or p.y >= image.get_height(): return false
	var c := image.get_pixel(p.x, p.y)
	return roads.has(Color8(c.r8, c.g8, c.b8).to_rgba32())


func _place(placed: Dictionary, at: Vector2) -> void:
	var key := Vector2i(floori(at.x / WIDE_SPACING), floori(at.y / WIDE_SPACING))
	if not placed.has(key): placed[key] = []
	placed[key].append(at)


func _crowded(placed: Dictionary, at: Vector2, spacing: float) -> bool:
	var key := Vector2i(floori(at.x / WIDE_SPACING), floori(at.y / WIDE_SPACING))
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			for other: Vector2 in placed.get(key + Vector2i(dx, dz), []):
				if other.distance_to(at) < spacing: return true
	return false


func _near(grid: Dictionary, at: Vector2) -> bool:
	var key := Vector2i(floori(at.x / REAL_CLEAR), floori(at.y / REAL_CLEAR))
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			for other: Vector2 in grid.get(key + Vector2i(dx, dz), []):
				if other.distance_to(at) < REAL_CLEAR: return true
	return false


func _lens_mesh() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	return quad


func _pool_mesh() -> Mesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	return plane


func _multi(transforms: Array[Transform3D], colours: Array[Color], mesh: Mesh, code: String, called: String) -> void:
	if transforms.is_empty(): return
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("fade_begin", FADE_BEGIN)
	material.set_shader_parameter("fade_full", FADE_FULL)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i: int in transforms.size():
		multi.set_instance_transform(i, transforms[i])
		multi.set_instance_color(i, colours[i])
	var drawn := MultiMeshInstance3D.new()
	drawn.name = called
	drawn.multimesh = multi
	drawn.material_override = material
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# The whole town in one object: it must never be culled as a whole.
	drawn.custom_aabb = AABB(Vector3(-3000, -200, -3000), Vector3(6000, 800, 6000))
	add_child(drawn)
