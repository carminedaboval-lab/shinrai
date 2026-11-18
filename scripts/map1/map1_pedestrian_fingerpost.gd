extends RefCounted
## One pedestrian fingerpost: a painted post on a bolted flange, two bevelled metal direction arms,
## and native glyphs on both faces of each arm.
##
## **Promoted from Codex's reviewed staging prototype**, `shop_row_wayfinding_prototype.gd` at
## SHA-256 `98987C5011A9B7B1CFA8540F9817AB79FDF385D7CBFF980BD8EB7A02F0EACF1E`. Every dimension,
## polygon, material value and triangle order below is that artifact's; what is new here is the
## formatting, these comments and a production home. The reviewed hash is recorded in
## `map1_shop_row_wayfinding.gd` as provenance and asserted by the probe, not re-checked at runtime:
## a game that makes a sign vanish because someone edited a comment is a worse failure than the one
## such a guard prevents, and the gate catches it at the moment the edit is made instead.
##
## **It directs; it does not measure.** Each arm is aimed by an explicit world XZ direction the
## caller supplies — never a postal id, never a route computed from the road graph — and no
## distance is printed, because a printed distance is a claim about a walk nobody has taken.
## `route_verified` stays false until somebody walks it.
##
## It creates no collision and no lights. A first collider here is a separate deliberate decision
## and not a thing to add in passing.

const Kit := preload("res://scripts/interior_kit/house_kit.gd")

const POST_HEIGHT := 2.66
const POST_RADIUS := 0.038
## The two arms, lower and upper. Their bodies are 0.18 m deep, so the lower one's underside at
## 2.11 m is the lowest thing anybody walks under.
const ARM_HEIGHTS := [2.20, 2.47]
const ARM_BOTTOM := 2.11
## Half the arm body's height and half the depth of its recessed painted face. The body outline
## below is written with the reviewed literals rather than derived from these, because `.090 - .002`
## and `.088` are not the same float and the grain of a reviewed artifact is not worth a tidier line.
const ARM_HALF_HEIGHT := 0.09
const ARM_HALF_DEPTH := 0.012
## The arm's outline and the half-depth of its metal edge, named because they are also the shape
## anything solid should take. `map1_shop_row_wayfinding.gd` builds its collision hull from these,
## so the hull and the drawn arm cannot drift apart: a box proxy to the arrow tip would overhang
## the taper by up to 90 mm, and a copied polygon would be correct exactly until someone edited one.
## A plain Array, not a `PackedVector2Array`: packed arrays are not constant expressions, so this
## is converted where a polygon is wanted rather than declared as one.
const ARM_OUTLINE := [Vector2(.070, -.090), Vector2(.740, -.090), Vector2(.930, 0), Vector2(.740, .090), Vector2(.070, .090)]
const ARM_EDGE_HALF_DEPTH := 0.010

var errors: Array[String] = []
var glyph_records: Array = []
var _paint: StandardMaterial3D
var _metal: StandardMaterial3D
var _ink: StandardMaterial3D
var _post: StandardMaterial3D


## Build one post from `spec.destinations`: exactly two, each with Japanese and English wording and
## an explicit `direction_xz`. Anything missing or degenerate is refused rather than guessed at,
## because a fingerpost that points somewhere plausible is worse than one that fails to build.
func build(spec: Dictionary) -> Dictionary:
	errors.clear()
	glyph_records.clear()
	var items: Array = spec.get("destinations", [])
	if items.size() != 2:
		return {"ok": false, "errors": ["exactly two measured destinations required"]}
	for item: Dictionary in items:
		if str(item.get("japanese", "")).is_empty() or str(item.get("english", "")).is_empty():
			errors.append("both face labels required")
		var direction: Variant = item.get("direction_xz")
		if not direction is Array or direction.size() != 2:
			errors.append("explicit world XZ direction required")
			continue
		var delta := Vector2(float(direction[0]), float(direction[1]))
		if not is_finite(delta.x) or not is_finite(delta.y) or delta.length() < 0.01:
			errors.append("invalid destination direction")
	if not errors.is_empty():
		return {"ok": false, "errors": errors.duplicate()}

	# Uniform paint is dielectric; the separate exposed hardware is metallic.
	_paint = _material(Color("#263e38"), 0.61, 0.0)
	_metal = _material(Color("#9c9e9b"), 0.34, 1.0)
	_ink = _material(Color("#e9e6d8"), 0.74, 0.0)
	_post = _material(Color("#454c49"), 0.55, 0.0)

	var group := Node3D.new()
	group.name = "PedestrianFingerpost"
	group.set_meta("purpose", "pedestrian_direction_only")
	_cylinder(group, "PaintedPost", Vector3(0, POST_HEIGHT * .5, 0), POST_RADIUS, POST_HEIGHT, 16, _post)
	_cylinder(group, "BaseFlange", Vector3(0, .010, 0), .104, .020, 16, _metal)
	_cylinder(group, "PostCap", Vector3(0, POST_HEIGHT + .005, 0), POST_RADIUS + .002, .010, 16, _post)
	for k: int in 4:
		var angle := float(k) * TAU / 4.0 + PI * .25
		_cylinder(group, "FootBolt%d" % k, Vector3(cos(angle) * .078, .025, sin(angle) * .078), .009, .010, 6, _metal)

	var item_records: Array = []
	for index: int in items.size():
		var item: Dictionary = items[index]
		var delta := Vector2(float(item.direction_xz[0]), float(item.direction_xz[1])).normalized()
		var arm := Node3D.new()
		arm.name = "Direction%d" % index
		group.add_child(arm)
		arm.position.y = ARM_HEIGHTS[index]
		# Local +X — the shaped arrow tip — physically points along the measured bearing.
		arm.rotation.y = atan2(-delta.y, delta.x)
		_body(arm)
		for side: int in [-1, 1]:
			_letters(arm, str(item.japanese), Vector3(.427, .027, float(side) * .0126), side, .60, .065)
			_letters(arm, str(item.english), Vector3(.427, -.040, float(side) * .0126), side, .60, .030)
		# A real split clamp and two visible bolt heads hold each arm to the post.
		_cylinder(arm, "Clamp", Vector3(0, 0, 0), .049, .100, 16, _metal)
		for offset: float in [-.031, .031]:
			var bolt := _cylinder(arm, "ClampBolt", Vector3(.054, offset, .036), .006, .014, 6, _metal)
			bolt.rotation.x = PI * .5
		item_records.append({
			"japanese": item.japanese, "english": item.english, "direction_xz": [delta.x, delta.y],
			"arm_yaw_radians": arm.rotation.y, "arm_centre_height_m": ARM_HEIGHTS[index],
			"tip_local_x_m": .93, "printed_distance": false,
		})

	var report: Dictionary = {
		"ok": errors.is_empty(), "errors": errors.duplicate(), "root": group,
		"collision_created": false, "lights_created": 0,
		"post_radius_m": POST_RADIUS, "flange_radius_m": .104, "post_height_m": POST_HEIGHT + .010,
		"lowest_panel_height_m": ARM_BOTTOM, "arm_length_from_axis_m": .93,
		"destinations": item_records, "glyphs": glyph_records.duplicate(true),
		"scope": "one bespoke pedestrian direction post; not a route-distance proof, a postal-address system or a regulatory sign",
	}
	if not errors.is_empty():
		group.free()
		report.erase("root")
	return report


func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.metallic_specular = .35
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## A cylinder as its own node. `material_override` is safe here and only here: a `CylinderMesh` has
## one surface, so the override cannot silently repaint a second one.
func _cylinder(parent: Node3D, label: String, at: Vector3, radius: float, height: float, sides: int, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.position = at
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node)
	return node


func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	tool.set_normal(normal)
	tool.add_vertex(a)
	tool.set_normal(normal)
	tool.add_vertex(b)
	tool.set_normal(normal)
	tool.add_vertex(c)


func _plane(tool: SurfaceTool, polygon: PackedVector2Array, z: float, normal: Vector3) -> void:
	var indices := Geometry2D.triangulate_polygon(polygon)
	if indices.is_empty():
		errors.append("fingerpost face triangulation failed")
		return
	for offset: int in range(0, indices.size(), 3):
		var points: Array[Vector3] = []
		for k: int in 3:
			points.append(Vector3(polygon[indices[offset + k]].x, polygon[indices[offset + k]].y, z))
		if normal.z > 0: _triangle(tool, points[0], points[2], points[1], normal)
		else: _triangle(tool, points[0], points[1], points[2], normal)


## The arm: a recessed painted face inside a bevelled metal edge, built as two surfaces of one mesh
## so the paint and the hardware keep their own material rather than sharing one.
func _body(parent: Node3D) -> void:
	var outer := PackedVector2Array(ARM_OUTLINE)
	var inner := PackedVector2Array([Vector2(.072, -.088), Vector2(.739, -.088), Vector2(.9265, 0), Vector2(.739, .088), Vector2(.072, .088)])
	var faces := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	_plane(faces, inner, ARM_HALF_DEPTH, Vector3.FORWARD * -1)
	_plane(faces, inner, -ARM_HALF_DEPTH, Vector3.FORWARD)
	faces.index()
	faces.set_material(_paint)
	var mesh := faces.commit()
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in outer.size():
		var next: int = (k + 1) % outer.size()
		var a := Vector3(outer[k].x, outer[k].y, ARM_EDGE_HALF_DEPTH)
		var b := Vector3(outer[next].x, outer[next].y, ARM_EDGE_HALF_DEPTH)
		var c := Vector3(outer[next].x, outer[next].y, -ARM_EDGE_HALF_DEPTH)
		var d := Vector3(outer[k].x, outer[k].y, -ARM_EDGE_HALF_DEPTH)
		var normal := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		_triangle(edge, a, b, c, normal)
		_triangle(edge, a, c, d, normal)
		for side: int in [-1, 1]:
			var oa := Vector3(outer[k].x, outer[k].y, float(side) * ARM_EDGE_HALF_DEPTH)
			var ob := Vector3(outer[next].x, outer[next].y, float(side) * ARM_EDGE_HALF_DEPTH)
			var ia := Vector3(inner[k].x, inner[k].y, float(side) * ARM_HALF_DEPTH)
			var ib := Vector3(inner[next].x, inner[next].y, float(side) * ARM_HALF_DEPTH)
			var bevel_normal: Vector3 = (normal + Vector3(0, 0, float(side))).normalized()
			_triangle(edge, oa, ob, ib, bevel_normal)
			_triangle(edge, oa, ib, ia, bevel_normal)
	edge.index()
	edge.set_material(_metal)
	edge.commit(mesh)
	var node := MeshInstance3D.new()
	node.name = "BevelledMetalDirectionArm"
	node.mesh = mesh
	parent.add_child(node)


## Real glyph geometry from the kit's own sign shaper, scaled to fit the band it is given and turned
## to face its side of the arm. Not a billboard and not emissive: it is paint on metal.
func _letters(parent: Node3D, words: String, centre: Vector3, side: int, width: float, height: float) -> void:
	var glyphs: Dictionary = Kit.sign_shape(words)
	if glyphs.get("corners", PackedVector3Array()).is_empty():
		errors.append("native sign glyphs unavailable for " + words)
		return
	var glyph_size: Vector2 = glyphs.size
	var factor := minf(width / glyph_size.x, height / glyph_size.y)
	var turn := Basis(Vector3.UP, PI if side < 0 else 0.0)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in glyphs.corners:
		tool.set_normal(turn.z)
		tool.add_vertex(centre + turn * (p * factor))
	tool.index()
	tool.set_material(_ink)
	var node := MeshInstance3D.new()
	node.name = "PrintedFace"
	node.mesh = tool.commit()
	parent.add_child(node)
	glyph_records.append({
		"words": words, "side": side,
		"actual_width_m": glyph_size.x * factor, "actual_height_m": glyph_size.y * factor,
		"base_triangles": int(glyphs.corners.size() / 3), "billboard": false, "emission": false,
	})
