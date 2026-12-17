extends RefCounted
## The made shapes of the facade fittings (map1_facade_fittings.gd): an air-con outdoor unit, a
## water tank, a roof condenser, a gas water heater, an extract hood, an aerial, washing on a
## pole. Each is one small mesh drawn many times over. Sizes are the real things' own, in metres:
## x along the wall, y up from what it stands on (or its middle, where it hangs), z out of the
## wall. Colours are the thing's own, as light (linear), multiplied by the instance's colour.

var tool: SurfaceTool
var triangles := 0


func begin() -> void:
	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	triangles = 0


func done(material: Material) -> ArrayMesh:
	tool.index()
	var mesh := tool.commit()
	mesh.surface_set_material(0, material)
	return mesh


func tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, colour: Color, mark := Vector2.ZERO) -> void:
	# Godot's front face is the one whose corners run clockwise as it is looked at.
	var points := [a, b, c] if (b - a).cross(c - a).dot(normal) < 0.0 else [a, c, b]
	for point: Vector3 in points:
		tool.set_normal(normal)
		tool.set_color(colour)
		tool.set_uv(mark)
		tool.add_vertex(point)
	triangles += 1


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, colour: Color, mark := Vector2.ZERO) -> void:
	tri(a, b, c, normal, colour, mark)
	tri(a, c, d, normal, colour, mark)


## A box from its middle and size. `skip` names faces nobody can see ("back", "under").
func box(middle: Vector3, size: Vector3, colour: Color, skip := "") -> void:
	var h := size * 0.5
	for axis: int in 3:
		for way: float in [-1.0, 1.0]:
			if axis == 2 and way < 0.0 and "back" in skip: continue
			if axis == 1 and way < 0.0 and "under" in skip: continue
			var n := Vector3.ZERO
			n[axis] = way
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var c := middle + n * h[axis]
			quad(c - u - v, c + u - v, c + u + v, c - u + v, n, colour)


## A flat ring (or a disc, with no hole) facing `n`.
func ring(middle: Vector3, n: Vector3, inner: float, outer: float, sides: int, colour: Color) -> void:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	for i: int in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var da := u * cos(a) + v * sin(a)
		var db := u * cos(b) + v * sin(b)
		if inner <= 0.0: tri(middle, middle + da * outer, middle + db * outer, n, colour)
		else: quad(middle + da * inner, middle + da * outer, middle + db * outer, middle + db * inner, n, colour)


## A round bar from one point to another.
func rod(a: Vector3, b: Vector3, radius: float, sides: int, colour: Color) -> void:
	var n := (b - a).normalized()
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	for i: int in sides:
		var p := TAU * i / sides
		var q := TAU * (i + 1) / sides
		var dp := u * cos(p) + v * sin(p)
		var dq := u * cos(q) + v * sin(q)
		for corner: Array in [[a + dp * radius, dp], [b + dp * radius, dp], [b + dq * radius, dq]]: _point(corner, colour, dp + dq)
		for corner: Array in [[a + dp * radius, dp], [b + dq * radius, dq], [a + dq * radius, dq]]: _point(corner, colour, dp + dq)
		triangles += 2


var _held: Array = []

func _point(corner: Array, colour: Color, outward: Vector3) -> void:
	_held.append(corner)
	if _held.size() < 3: return
	var a: Vector3 = _held[0][0]
	var b: Vector3 = _held[1][0]
	var c: Vector3 = _held[2][0]
	for k: int in ([0, 1, 2] if (b - a).cross(c - a).dot(outward) < 0.0 else [0, 2, 1]):
		tool.set_normal(_held[k][1])
		tool.set_color(colour)
		tool.set_uv(Vector2.ZERO)
		tool.add_vertex(_held[k][0])
	_held.clear()


const WHITE := Color(1, 1, 1)
const SHADE := Color(0.055, 0.058, 0.06)
const DARK := Color(0.16, 0.165, 0.17)

## 0.80 x 0.60 x 0.29: a pressed case with a fan behind a wire guard, the valve cover on its right.
## `bracketed`, it hangs on a wall 0.225 behind its middle: two steel arms with a brace each, in
## place of the feet.
func condenser(material: Material, bracketed := false) -> ArrayMesh:
	begin()
	if bracketed:
		var zinc := Color(0.62, 0.64, 0.66)
		for x: float in [-0.29, 0.29]:
			box(Vector3(x, -0.02, -0.02), Vector3(0.040, 0.040, 0.41), zinc, "back")
			box(Vector3(x, -0.17, -0.207), Vector3(0.040, 0.34, 0.035), zinc, "back")
			rod(Vector3(x, -0.31, -0.20), Vector3(x, -0.03, 0.13), 0.013, 5, zinc)
		# The pipes run back from the valves to the wall.
		box(Vector3(0.36, 0.26, -0.17), Vector3(0.060, 0.055, 0.11), Color(0.84, 0.83, 0.78), "back")
	box(Vector3(0, 0.325, 0), Vector3(0.80, 0.55, 0.28), WHITE, "under")
	# The lid laps over the case, and the feet hold it off the ground.
	box(Vector3(0, 0.607, 0), Vector3(0.815, 0.022, 0.295), Color(0.93, 0.93, 0.92))
	for x: float in [-0.29, 0.29]: box(Vector3(x, 0.025, 0), Vector3(0.06, 0.05, 0.34), DARK, "under")
	var face := 0.1405
	var eye := Vector3(-0.115, 0.325, face)
	ring(eye, Vector3.BACK, 0.0, 0.228, 18, SHADE)
	# Three broad blades, a hub, and the guard standing proud in front.
	for i: int in 3:
		var a := TAU * i / 3.0 + 0.35
		var p := Vector3(cos(a), sin(a), 0)
		var q := Vector3(cos(a + 0.95), sin(a + 0.95), 0)
		tri(eye + Vector3(0, 0, 0.002), eye + p * 0.20 + Vector3(0, 0, 0.002), eye + q * 0.20 + Vector3(0, 0, 0.002), Vector3.BACK, Color(0.13, 0.135, 0.14))
	var guard := eye + Vector3(0, 0, 0.014)
	ring(guard, Vector3.BACK, 0.222, 0.240, 18, Color(0.82, 0.82, 0.80))
	ring(guard, Vector3.BACK, 0.150, 0.157, 14, Color(0.62, 0.62, 0.60))
	ring(guard, Vector3.BACK, 0.086, 0.093, 12, Color(0.62, 0.62, 0.60))
	ring(guard, Vector3.BACK, 0.0, 0.040, 8, Color(0.70, 0.70, 0.68))
	for i: int in 3:
		var a := TAU * i / 6.0 + 0.26
		var d := Vector3(cos(a), sin(a), 0) * 0.225
		var w := Vector3(-sin(a), cos(a), 0) * 0.004
		quad(guard - d - w, guard + d - w, guard + d + w, guard - d + w, Vector3.BACK, Color(0.62, 0.62, 0.60))
	# The service panel and the cover over the valves, where the pipes go in.
	box(Vector3(0.272, 0.325, face + 0.002), Vector3(0.21, 0.50, 0.006), Color(0.96, 0.96, 0.95), "back")
	box(Vector3(0.428, 0.215, -0.02), Vector3(0.058, 0.24, 0.17), Color(0.90, 0.90, 0.88))
	box(Vector3(0.272, 0.50, face + 0.006), Vector3(0.09, 0.028, 0.003), Color(0.35, 0.38, 0.42), "back")
	return done(material)


## A roof condenser, 0.94 x 1.68 x 0.77: coil on three sides behind a guard, two fans on top.
func roof_unit(material: Material) -> ArrayMesh:
	begin()
	box(Vector3(0, 0.86, 0), Vector3(0.94, 1.60, 0.77), WHITE, "under")
	for x: float in [-0.38, 0.38]: box(Vector3(x, 0.03, 0), Vector3(0.08, 0.06, 0.80), DARK, "under")
	for z: float in [-1.0, 1.0]:
		var face := Vector3(0, 1.10, 0.387 * z)
		quad(face + Vector3(-0.41, -0.46, 0), face + Vector3(0.41, -0.46, 0), face + Vector3(0.41, 0.46, 0), face + Vector3(-0.41, 0.46, 0), Vector3(0, 0, z), SHADE)
		box(face + Vector3(0, 0, 0.006 * z), Vector3(0.03, 0.92, 0.014), Color(0.80, 0.80, 0.78))
	for x: float in [-1.0, 1.0]:
		var face := Vector3(0.472 * x, 1.10, 0)
		quad(face + Vector3(0, -0.46, -0.33), face + Vector3(0, -0.46, 0.33), face + Vector3(0, 0.46, 0.33), face + Vector3(0, 0.46, -0.33), Vector3(x, 0, 0), SHADE)
	for x: float in [-0.235, 0.235]:
		rod(Vector3(x, 1.66, 0), Vector3(x, 1.72, 0), 0.215, 14, Color(0.85, 0.85, 0.83))
		ring(Vector3(x, 1.70, 0), Vector3.UP, 0.0, 0.205, 14, SHADE)
		ring(Vector3(x, 1.715, 0), Vector3.UP, 0.10, 0.112, 10, Color(0.55, 0.55, 0.54))
		ring(Vector3(x, 1.715, 0), Vector3.UP, 0.0, 0.05, 8, Color(0.60, 0.60, 0.58))
	return done(material)


## A moulded water tank, one metre panels pressed out into shallow pyramids so they do not bulge.
## 2 x 2 x 2 m; its manhole on top.
func tank(material: Material) -> ArrayMesh:
	begin()
	for side: int in 5:
		var n: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3.UP][side]
		var v := Vector3.UP if side < 4 else Vector3.FORWARD
		var u := v.cross(n)
		for i: int in 2:
			for j: int in 2:
				var middle := Vector3(0, 1, 0) + n + u * (i - 0.5) + v * (j - 0.5)
				var rim: Array[Vector3] = []
				var lip: Array[Vector3] = []
				for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					rim.append(middle + (u * c.x + v * c.y) * 0.5)
					lip.append(middle + (u * c.x + v * c.y) * 0.43)
				for k: int in 4:
					var m := (k + 1) % 4
					quad(rim[k], rim[m], lip[m], lip[k], n, Color(0.86, 0.86, 0.84))
					var peak := middle + n * 0.075
					tri(lip[k], lip[m], peak, (lip[m] - lip[k]).cross(peak - lip[k]).normalized() * (1.0 if (lip[m] - lip[k]).cross(peak - lip[k]).dot(n) > 0.0 else -1.0), WHITE)
	rod(Vector3(0.5, 2.0, 0.5), Vector3(0.5, 2.17, 0.5), 0.30, 12, Color(0.80, 0.80, 0.78))
	ring(Vector3(0.5, 2.17, 0.5), Vector3.UP, 0.0, 0.32, 12, Color(0.90, 0.90, 0.88))
	return done(material)


## A gas water heater on the wall, 0.36 x 0.56 x 0.20, its flue above and its pipes below.
## (Its middle is the middle of the case.)
func heater(material: Material) -> ArrayMesh:
	begin()
	box(Vector3(0, 0, 0.10), Vector3(0.36, 0.56, 0.19), WHITE, "back")
	box(Vector3(0, -0.02, 0.198), Vector3(0.32, 0.46, 0.008), Color(0.95, 0.95, 0.94), "back")
	box(Vector3(0, 0.20, 0.215), Vector3(0.17, 0.10, 0.04), Color(0.50, 0.50, 0.49), "back")
	quad(Vector3(-0.07, 0.17, 0.2355), Vector3(0.07, 0.17, 0.2355), Vector3(0.07, 0.23, 0.2355), Vector3(-0.07, 0.23, 0.2355), Vector3.BACK, SHADE)
	# Cold in, hot out and gas, bending back into the wall.
	var copper := Color(0.36, 0.17, 0.09)
	for pipe: Array in [[-0.09, copper, 0.011], [0.0, Color(0.60, 0.60, 0.58), 0.016], [0.10, Color(0.62, 0.58, 0.40), 0.013]]:
		var x: float = pipe[0]
		rod(Vector3(x, -0.28, 0.10), Vector3(x, -0.48, 0.10), pipe[2], 6, pipe[1])
		rod(Vector3(x, -0.48, 0.105), Vector3(x, -0.48, 0.0), pipe[2], 6, pipe[1])
	return done(material)


## A meter on its board, 0.20 x 0.42 x 0.13: the electricity meter's glass over its terminal box.
func meter(material: Material) -> ArrayMesh:
	begin()
	box(Vector3(0, 0, 0.012), Vector3(0.22, 0.44, 0.024), Color(0.42, 0.34, 0.24), "back")
	box(Vector3(0, 0.07, 0.065), Vector3(0.17, 0.22, 0.09), Color(0.62, 0.62, 0.60), "back")
	box(Vector3(0, -0.12, 0.055), Vector3(0.15, 0.13, 0.07), Color(0.30, 0.30, 0.30), "back")
	quad(Vector3(-0.055, 0.06, 0.1115), Vector3(0.055, 0.06, 0.1115), Vector3(0.055, 0.14, 0.1115), Vector3(-0.055, 0.14, 0.1115), Vector3.BACK, Color(0.09, 0.11, 0.10))
	return done(material)


## A stainless extract cap, 0.20 across: a half dome over the duct with its mouth underneath.
func hood(material: Material) -> ArrayMesh:
	begin()
	ring(Vector3(0, 0, 0.006), Vector3.BACK, 0.0, 0.115, 14, Color(0.75, 0.75, 0.74))
	var rows := 3
	for i: int in 8:
		var a := PI * i / 8.0
		var b := PI * (i + 1) / 8.0
		for j: int in rows:
			var s0 := PI * 0.5 * j / rows
			var s1 := PI * 0.5 * (j + 1) / rows
			var at := func(t: float, s: float) -> Vector3: return Vector3(cos(t) * cos(s) * 0.095, sin(t) * cos(s) * 0.095 - 0.02, sin(s) * 0.10 + 0.006)
			var p: Vector3 = at.call(a, s0)
			var q: Vector3 = at.call(b, s0)
			var r: Vector3 = at.call(b, s1)
			var t: Vector3 = at.call(a, s1)
			var n := (p + q + r + t) * 0.25 - Vector3(0, -0.02, 0.006)
			tri(p, q, r, n.normalized(), WHITE)
			tri(p, r, t, n.normalized(), WHITE)
	# The skirt below the dome, and the dark of the duct.
	for i: int in 6:
		var a := PI * i / 6.0
		var b := PI * (i + 1) / 6.0
		var p := Vector3(cos(a) * 0.095, -0.02, sin(a) * 0.10 + 0.006)
		var q := Vector3(cos(b) * 0.095, -0.02, sin(b) * 0.10 + 0.006)
		quad(p, q, q + Vector3(0, -0.055, 0), p + Vector3(0, -0.055, 0), Vector3((p.x + q.x), 0, (p.z + q.z)).normalized(), WHITE)
		tri(Vector3(0, -0.06, 0.006), p + Vector3(0, -0.04, 0), q + Vector3(0, -0.04, 0), Vector3.DOWN, SHADE)
	return done(material)


## A television aerial on its boom, 1.1 m long: the mast is drawn apart.
func aerial(material: Material) -> ArrayMesh:
	begin()
	rod(Vector3(0, 0, -0.35), Vector3(0, 0, 0.75), 0.011, 5, WHITE)
	var at := -0.30
	for width: float in [0.30, 0.27, 0.22, 0.21, 0.20, 0.19, 0.18]:
		box(Vector3(0, 0.0, at), Vector3(width, 0.008, 0.008), WHITE)
		at += 0.165
	for y: float in [-0.16, 0.16]: box(Vector3(0, y, -0.36), Vector3(0.36, 0.012, 0.012), WHITE)
	box(Vector3(0, 0, -0.36), Vector3(0.012, 0.36, 0.012), WHITE)
	return done(material)


## Washing over a pole that runs along x, its top at y = 0. One mesh holds a towel, a shirt and a
## pair of trousers; UV.x says which, and the shader (map1_fitting_cloth.gdshader) keeps the one
## the instance asks for. UV.y is how free to move a point is.
func washing(material: Material) -> ArrayMesh:
	begin()
	# The towel: folded over the pole, the back shorter than the front.
	var steps := 4
	for x: int in 3:
		var x0 := -0.32 + 0.64 * x / 3.0
		var x1 := -0.32 + 0.64 * (x + 1) / 3.0
		for j: int in steps:
			_cloth(0.0, Vector2(x0, x1), Vector2(x0, x1), -0.66 * j / steps, -0.66 * (j + 1) / steps, 0.022)
		_cloth(0.0, Vector2(x0, x1), Vector2(x0, x1), 0.0, -0.36, -0.022)
	# The shirt, on a hanger: shoulders, sleeves and body, front and back a little apart.
	for z: float in [0.018, -0.018]:
		_cloth(1.0, Vector2(-0.09, 0.09), Vector2(-0.22, 0.22), -0.10, -0.17, z)
		_cloth(1.0, Vector2(-0.22, 0.22), Vector2(-0.235, 0.235), -0.17, -0.42, z)
		_cloth(1.0, Vector2(-0.235, 0.235), Vector2(-0.24, 0.24), -0.42, -0.78, z)
		for way: float in [-1.0, 1.0]:
			var s: Array[Vector3] = [Vector3(0.22 * way, -0.17, z), Vector3(0.36 * way, -0.36, z), Vector3(0.27 * way, -0.42, z), Vector3(0.225 * way, -0.30, z)]
			_leaf(s, 1.0, 0.35)
	box(Vector3(0, -0.06, 0), Vector3(0.012, 0.12, 0.012), Color(0.5, 0.5, 0.5))
	# The trousers, hung by the waist.
	for z: float in [0.02, -0.02]:
		_cloth(2.0, Vector2(-0.19, 0.19), Vector2(-0.21, 0.21), -0.05, -0.28, z)
		for way: float in [-1.0, 1.0]:
			_cloth(2.0, Vector2(0.004, 0.21) * way, Vector2(0.022, 0.175) * way, -0.28, -0.92, z)
	return done(material)


func _cloth(which: float, top: Vector2, bottom: Vector2, y0: float, y1: float, z: float) -> void:
	var free0 := clampf(-y0, 0.0, 1.0)
	var free1 := clampf(-y1, 0.0, 1.0)
	var points: Array = [[Vector3(top.x, y0, z), free0], [Vector3(top.y, y0, z), free0], [Vector3(bottom.y, y1, z), free1], [Vector3(bottom.x, y1, z), free1]]
	for n: int in [0, 1, 2, 0, 2, 3]:
		tool.set_normal(Vector3(0, 0, signf(z)))
		tool.set_color(WHITE)
		tool.set_uv(Vector2(which, points[n][1]))
		tool.add_vertex(points[n][0])
	triangles += 2


func _leaf(points: Array[Vector3], which: float, free: float) -> void:
	for n: int in [0, 1, 2, 0, 2, 3]:
		tool.set_normal(Vector3(0, 0, signf(points[0].z)))
		tool.set_color(WHITE)
		tool.set_uv(Vector2(which, free))
		tool.add_vertex(points[n])
	triangles += 2


## A pot plant on a balcony floor, about 0.65 high: a tapered plastic pot with its soil, and a
## clipped evergreen over it in a few clumps of leaf, each clump rounded (its normals point out
## from its own middle), the darker green underneath where the light does not reach.
func plant(material: Material) -> ArrayMesh:
	begin()
	var pot := Color(0.20, 0.19, 0.18)
	var sides := 8
	for i: int in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		quad(da * 0.10, db * 0.10, db * 0.135 + Vector3(0, 0.26, 0), da * 0.135 + Vector3(0, 0.26, 0), (da + db).normalized() + Vector3(0, 0.12, 0), pot)
		quad(da * 0.135 + Vector3(0, 0.26, 0), db * 0.135 + Vector3(0, 0.26, 0), db * 0.145 + Vector3(0, 0.285, 0), da * 0.145 + Vector3(0, 0.285, 0), (da + db).normalized(), pot * 1.15)
	ring(Vector3(0, 0.27, 0), Vector3.UP, 0.0, 0.14, sides, Color(0.12, 0.09, 0.07))
	# The clumps: one in the middle standing up, the rest leaning out round it at their own heights.
	var leaf := Color(0.17, 0.21, 0.11)
	_lump(Vector3(0.0, 0.47, 0.0), Vector3(0.13, 0.19, 0.12), leaf)
	_lump(Vector3(0.09, 0.40, 0.05), Vector3(0.10, 0.12, 0.10), leaf * 1.12)
	_lump(Vector3(-0.08, 0.38, 0.07), Vector3(0.11, 0.10, 0.09), leaf * 0.92)
	_lump(Vector3(-0.03, 0.42, -0.10), Vector3(0.10, 0.13, 0.09), leaf * 1.05)
	_lump(Vector3(0.06, 0.56, -0.03), Vector3(0.07, 0.09, 0.07), leaf * 1.2)
	return done(material)


func _lump(middle: Vector3, radii: Vector3, colour: Color) -> void:
	var around := 7
	var rows := 4
	for i: int in around:
		for j: int in rows:
			var corners: Array[Vector3] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := TAU * float(i + c.x) / float(around) + float(j + c.y) * 0.4
				var t := PI * float(j + c.y) / float(rows) - PI * 0.5
				corners.append(Vector3(cos(a) * cos(t), sin(t), sin(a) * cos(t)))
			for k: Array in [[0, 1, 2], [0, 2, 3]]:
				var p: Vector3 = corners[k[0]]
				var q: Vector3 = corners[k[1]]
				var r: Vector3 = corners[k[2]]
				var order := [p, q, r] if (q - p).cross(r - p).dot(p + q + r) < 0.0 else [p, r, q]
				for unit: Vector3 in order:
					tool.set_normal(unit)
					tool.set_color(colour * (0.7 + 0.3 * (unit.y * 0.5 + 0.5)))
					tool.set_uv(Vector2.ZERO)
					tool.add_vertex(middle + unit * radii)
				triangles += 1


## A broadcast satellite dish 0.45 across, looking along +z, its middle at the origin: the bowl, the
## arm to the receiver at its focus, and the clamp behind and below that holds it to a rail.
func dish(material: Material) -> ArrayMesh:
	begin()
	var sides := 14
	var rim := 0.225
	var back := Color(0.80, 0.80, 0.78)
	for i: int in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var pa := Vector3(cos(a) * rim, sin(a) * rim * 1.08, 0.0)
		var pb := Vector3(cos(b) * rim, sin(b) * rim * 1.08, 0.0)
		var ma := pa * 0.55 + Vector3(0, 0, -0.03)
		var mb := pb * 0.55 + Vector3(0, 0, -0.03)
		var c := Vector3(0, 0, -0.045)
		quad(pa, pb, mb, ma, Vector3.BACK, WHITE)
		tri(ma, mb, c, Vector3.BACK, Color(0.96, 0.96, 0.95))
		quad(pa, pb, mb, ma, Vector3.FORWARD, back)
		tri(ma, mb, c, Vector3.FORWARD, back)
	rod(Vector3(0, -0.215, 0.0), Vector3(0, -0.05, 0.27), 0.010, 5, Color(0.70, 0.70, 0.68))
	box(Vector3(0, -0.04, 0.29), Vector3(0.05, 0.06, 0.09), Color(0.25, 0.25, 0.26))
	rod(Vector3(0, 0, -0.045), Vector3(0, -0.06, -0.19), 0.016, 6, Color(0.55, 0.55, 0.54))
	box(Vector3(0, -0.08, -0.21), Vector3(0.07, 0.08, 0.06), Color(0.45, 0.45, 0.44))
	return done(material)


## The light a lamp throws on a surface: one square, UV 0 to 1 across it (map1_fitting_glow).
func glow(material: Material) -> ArrayMesh:
	begin()
	for p: Array in [[Vector3(-0.5, -0.5, 0), Vector2(0, 0)], [Vector3(0.5, -0.5, 0), Vector2(1, 0)], [Vector3(0.5, 0.5, 0), Vector2(1, 1)], [Vector3(-0.5, -0.5, 0), Vector2(0, 0)], [Vector3(0.5, 0.5, 0), Vector2(1, 1)], [Vector3(-0.5, 0.5, 0), Vector2(0, 1)]]:
		tool.set_normal(Vector3.BACK)
		tool.set_color(WHITE)
		tool.set_uv(p[1])
		tool.add_vertex(p[0])
	triangles += 2
	var mesh := done(material)
	mesh.custom_aabb = AABB(Vector3(-0.6, -0.6, -0.1), Vector3(1.2, 1.2, 0.2))
	return mesh


## A pipe of a metre's length and breadth, to be stretched, open at its ends.
func pipe(material: Material) -> ArrayMesh:
	begin()
	rod(Vector3(0, -0.5, 0), Vector3(0, 0.5, 0), 0.5, 7, WHITE)
	return done(material)


## A box to be stretched, for the fittings' own plain parts.
func block(material: Material) -> ArrayMesh:
	begin()
	box(Vector3.ZERO, Vector3.ONE, WHITE)
	return done(material)
