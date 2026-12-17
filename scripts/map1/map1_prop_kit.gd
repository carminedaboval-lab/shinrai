extends RefCounted
## The mesh maker the Map 1 street props are cut with (scripts/map1/map1_prop_*.gd).
##
## One surface, one material: a vertex carries its colour as it is seen (sRGB) and, in the
## colour's alpha, what it is made of (the marks below), which map1_prop.gdshader reads. A pane
## that is seen through goes on a second surface (`glass`).
##
## `at` places everything that is made until it is changed. Lengths are metres, y is up.

enum {
	MATTE, PAINT, RUBBER, CHROME, STEEL, DARK_GLASS, LENS, PLASTIC, LIT, PRINT, PLATE, CLOTH, PAPER, WOOD, CONCRETE, LEAF, TERRACOTTA, ENAMEL, LIT_PRINT, RUSTY, BLINK
}

const PRINTS := 2048.0

var at := Transform3D.IDENTITY
var tint := Color(0.5, 0.5, 0.5, 0.0)
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var idx := PackedInt32Array()
## The triangles of what was stamped, three corners to a Vector3: a whole copy's corners are then
## renumbered in one step instead of one at a time.
var stamped := PackedVector3Array()
var _as_threes := PackedVector3Array()
var glass: RefCounted = null
## The part of the print sheet a turned piece wears, in pixels (none: its size is nothing).
var print_cell := Rect2()


## The colour and the stuff of what is made next.
func paint(colour: Color, mark := MATTE) -> void:
	tint = Color(colour.r, colour.g, colour.b, (float(mark) * 8.0 + 4.0) / 255.0)


func pane() -> RefCounted:
	if glass == null: glass = (get_script() as GDScript).new()
	glass.at = at
	return glass


func triangles() -> int:
	@warning_ignore("integer_division")
	return idx.size() / 3 + stamped.size() + (glass.triangles() if glass != null else 0)


func vertex(p: Vector3, normal: Vector3, where := Vector2.ZERO) -> int:
	v.append(at * p)
	n.append((at.basis * normal).normalized())
	c.append(tint)
	uv.append(where)
	return v.size() - 1


## A triangle turned so that it is seen from the side its corners' normals point to.
func face(a: int, b: int, d: int) -> void:
	var across := (v[b] - v[a]).cross(v[d] - v[a])
	if across.dot(n[a] + n[b] + n[d]) > 0.0:
		idx.append(a); idx.append(d); idx.append(b)
	else:
		idx.append(a); idx.append(b); idx.append(d)


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, normal: Vector3, cell := Rect2()) -> void:
	var i := vertex(a, normal, cell.position + Vector2(0, cell.size.y))
	var j := vertex(b, normal, cell.end)
	var k := vertex(d, normal, cell.position + Vector2(cell.size.x, 0))
	var l := vertex(e, normal, cell.position)
	face(i, j, k)
	face(i, k, l)


## A printed (or plain) panel facing +z of `spot`, `wide` by `tall` about its middle. `cell` is
## its place on the print sheet in pixels.
func panel(spot: Transform3D, wide: float, tall: float, cell := Rect2()) -> void:
	var r := Rect2(cell.position / PRINTS, cell.size / PRINTS)
	var x := spot.basis.x * wide * 0.5
	var y := spot.basis.y * tall * 0.5
	quad(spot.origin - x - y, spot.origin + x - y, spot.origin + x + y, spot.origin - x + y, spot.basis.z.normalized(), r)


## A box about `mid`. With `round_by` its edges are cut off at that size and shaded as rounded.
func box(mid: Vector3, size: Vector3, round_by := 0.0, turn := Basis.IDENTITY) -> void:
	var h := size * 0.5
	if round_by <= 0.0:
		for axis: int in 3:
			for way: float in [-1.0, 1.0]:
				var normal := Vector3.ZERO
				normal[axis] = way
				var a := Vector3.ZERO
				var b := Vector3.ZERO
				a[(axis + 1) % 3] = h[(axis + 1) % 3]
				b[(axis + 2) % 3] = h[(axis + 2) % 3]
				var o := normal * h[axis]
				quad(mid + turn * (o - a - b), mid + turn * (o + a - b), mid + turn * (o + a + b), mid + turn * (o - a + b), turn * normal)
		return
	var r := minf(round_by, minf(h.x, minf(h.y, h.z)) * 0.98)
	# Each corner of the box has three points, one on each of its faces.
	var ids := {}
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			for sz: int in [-1, 1]:
				var s := Vector3(sx, sy, sz)
				for axis: int in 3:
					var p := s * (h - Vector3(r, r, r))
					p[axis] = s[axis] * h[axis]
					var normal := Vector3.ZERO
					normal[axis] = s[axis]
					ids[Vector4i(sx, sy, sz, axis)] = vertex(mid + turn * p, turn * normal)
	for axis: int in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for way: int in [-1, 1]:
			var ring: Array[int] = []
			for pair: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var s := Vector3i.ZERO
				s[axis] = way
				s[u] = pair.x
				s[w] = pair.y
				ring.append(ids[Vector4i(s.x, s.y, s.z, axis)])
			face(ring[0], ring[1], ring[2])
			face(ring[0], ring[2], ring[3])
		# The four edges along this axis.
		for pair: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
			var s0 := Vector3i.ZERO
			s0[axis] = -1
			s0[u] = pair.x
			s0[w] = pair.y
			var s1 := s0
			s1[axis] = 1
			var a: int = ids[Vector4i(s0.x, s0.y, s0.z, u)]
			var b: int = ids[Vector4i(s1.x, s1.y, s1.z, u)]
			var d: int = ids[Vector4i(s1.x, s1.y, s1.z, w)]
			var e: int = ids[Vector4i(s0.x, s0.y, s0.z, w)]
			face(a, b, d)
			face(a, d, e)
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			for sz: int in [-1, 1]: face(ids[Vector4i(sx, sy, sz, 0)], ids[Vector4i(sx, sy, sz, 1)], ids[Vector4i(sx, sy, sz, 2)])


## Turned work: `profile` is (radius, height) up the y axis of `spot`. Corners sharper than
## about 30 degrees stay sharp.
func lathe(spot: Transform3D, profile: PackedVector2Array, sides: int, inside := false, from := 0.0, sweep := TAU) -> void:
	var rings := sides if absf(sweep - TAU) > 0.001 else sides
	for k: int in profile.size() - 1:
		var a := profile[k]
		var b := profile[k + 1]
		if a.distance_squared_to(b) < 1e-10: continue
		var here := _out(a, b)
		var na := here
		var nb := here
		if k > 0 and profile[k - 1].distance_squared_to(a) > 1e-10:
			var before := _out(profile[k - 1], a)
			if before.dot(here) > 0.82: na = (before + here).normalized()
		if k < profile.size() - 2 and profile[k + 2].distance_squared_to(b) > 1e-10:
			var after := _out(b, profile[k + 2])
			if after.dot(here) > 0.82: nb = (after + here).normalized()
		if inside:
			na = -na
			nb = -nb
		var first := v.size()
		for i: int in rings + 1:
			var turn := from + sweep * float(i) / float(rings)
			var d := Vector3(cos(turn), 0.0, sin(turn))
			var along := float(i) / float(rings)
			vertex(spot * (d * a.x + Vector3.UP * a.y), spot.basis * (d * na.x + Vector3.UP * na.y), (print_cell.position + print_cell.size * Vector2(1.0 - along, 1.0)) / PRINTS)
			vertex(spot * (d * b.x + Vector3.UP * b.y), spot.basis * (d * nb.x + Vector3.UP * nb.y), (print_cell.position + print_cell.size * Vector2(1.0 - along, 0.0)) / PRINTS)
		for i: int in rings:
			var p := first + i * 2
			if a.x > 1e-5: face(p, p + 2, p + 1)
			if b.x > 1e-5: face(p + 1, p + 2, p + 3)


static func _out(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(b.y - a.y, a.x - b.x).normalized()


func rod(a: Vector3, b: Vector3, radius: float, sides := 6, radius_b := -1.0, capped := true) -> void:
	if radius_b < 0.0: radius_b = radius
	var along := b - a
	var tall := along.length()
	if tall < 1e-5: return
	var profile := PackedVector2Array([Vector2(radius, 0), Vector2(radius_b, tall)])
	if capped: profile = PackedVector2Array([Vector2(0, 0), Vector2(radius, 0), Vector2(radius_b, tall), Vector2(0, tall)])
	lathe(Transform3D(standing(along / tall), a), profile, sides)


## A basis whose y runs along `up`.
static func standing(up: Vector3) -> Basis:
	var side := Vector3.RIGHT if absf(up.y) > 0.9 else Vector3.UP
	var x := side.cross(up).normalized()
	if absf(up.y) > 0.9999: return Basis(Vector3.RIGHT, up, Vector3.BACK * signf(up.y))
	return Basis(x, up, x.cross(up).normalized())


## A bar bent along a line of points, one radius, its corners mitred and shaded round.
func pipe(points: PackedVector3Array, radius: float, sides := 6, shut := false, capped := true) -> void:
	var count := points.size()
	if count < 2: return
	var first := v.size()
	var across := Vector3.ZERO
	for i: int in count + (1 if shut else 0):
		var p := points[i % count]
		var before := points[(i - 1 + count) % count] if (shut or i > 0) else p
		var after := points[(i + 1) % count] if (shut or i < count - 1) else p
		var along := ((p - before).normalized() + (after - p).normalized()).normalized()
		if along.length_squared() < 0.5: along = (after - before).normalized()
		if across == Vector3.ZERO:
			across = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			across = (across - along * across.dot(along)).normalized()
		var other := along.cross(across)
		for k: int in sides + 1:
			var turn := TAU * float(k) / float(sides)
			var d := across * cos(turn) + other * sin(turn)
			vertex(p + d * radius, d)
	for i: int in count - (0 if shut else 1):
		for k: int in sides:
			var a := first + i * (sides + 1) + k
			face(a, a + 1, a + sides + 1)
			face(a + 1, a + sides + 2, a + sides + 1)
	if capped and not shut:
		for end: int in [0, count - 1]:
			var out := (points[end] - points[1 if end == 0 else end - 1]).normalized()
			var hub := vertex(points[end], out)
			var ring := first + end * (sides + 1)
			for k: int in sides:
				var a := vertex(at.affine_inverse() * v[ring + k], out)
				var b := vertex(at.affine_inverse() * v[ring + k + 1], out)
				face(hub, a, b)


## A flat shape of `outline` (in the x, y of `spot`) `deep` thick along z, its middle at z 0.
func plate(spot: Transform3D, outline: PackedVector2Array, deep: float, smooth := false) -> void:
	var ids := Geometry2D.triangulate_polygon(outline)
	for way: float in [-0.5, 0.5]:
		var first := v.size()
		for p: Vector2 in outline: vertex(spot * Vector3(p.x, p.y, deep * way), spot.basis.z * signf(way))
		for k: int in range(0, ids.size(), 3): face(first + ids[k], first + ids[k + 1], first + ids[k + 2])
	if deep <= 0.0: return
	var turning := 1.0 if Geometry2D.is_polygon_clockwise(outline) else -1.0
	var count := outline.size()
	for i: int in count:
		var a := outline[i]
		var b := outline[(i + 1) % count]
		var e := (b - a).normalized()
		var out := Vector2(-e.y, e.x) * turning
		var na := out
		var nb := out
		if smooth:
			var p := (a - outline[(i - 1 + count) % count]).normalized()
			var q := (outline[(i + 2) % count] - b).normalized()
			na = (out + Vector2(-p.y, p.x) * turning).normalized()
			nb = (out + Vector2(-q.y, q.x) * turning).normalized()
		var h := deep * 0.5
		var i0 := vertex(spot * Vector3(a.x, a.y, -h), spot.basis * Vector3(na.x, na.y, 0))
		var i1 := vertex(spot * Vector3(b.x, b.y, -h), spot.basis * Vector3(nb.x, nb.y, 0))
		var i2 := vertex(spot * Vector3(b.x, b.y, h), spot.basis * Vector3(nb.x, nb.y, 0))
		var i3 := vertex(spot * Vector3(a.x, a.y, h), spot.basis * Vector3(na.x, na.y, 0))
		face(i0, i1, i2)
		face(i0, i2, i3)


## Lays a flat region (an outline less its holes, in the u, v of a curved surface) onto that
## surface. `surface` takes (u, v) to a point; `out` is +1 or -1, the side it is seen from;
## `us` and `vs` are where it is cut so that it follows the curve; `lift` moves it along its
## own normal.
func drape(outline: PackedVector2Array, holes: Array, surface: Callable, out: float, us: PackedFloat32Array, vs: PackedFloat32Array, lift := 0.0, cells := Rect2()) -> void:
	var bounds := _bounds(outline)
	var hole_bounds: Array[Rect2] = []
	for hole: PackedVector2Array in holes: hole_bounds.append(_bounds(hole))
	var known := {}
	for i: int in us.size() - 1:
		if us[i + 1] <= bounds.position.x or us[i] >= bounds.end.x: continue
		for j: int in vs.size() - 1:
			if vs[j + 1] <= bounds.position.y or vs[j] >= bounds.end.y: continue
			var cell := Rect2(us[i], vs[j], us[i + 1] - us[i], vs[j + 1] - vs[j])
			var square := PackedVector2Array([cell.position, Vector2(cell.end.x, cell.position.y), cell.end, Vector2(cell.position.x, cell.end.y)])
			var pieces: Array = Geometry2D.intersect_polygons(square, outline)
			for h: int in holes.size():
				if pieces.is_empty(): break
				if not cell.intersects(hole_bounds[h]): continue
				var left: Array = []
				for piece: PackedVector2Array in pieces:
					var cut: Array = Geometry2D.clip_polygons(piece, holes[h])
					var ringed := false
					for part: PackedVector2Array in cut:
						if Geometry2D.is_polygon_clockwise(part): ringed = true
					if not ringed:
						left.append_array(cut)
						continue
					# (A hole wholly inside the piece: cut the piece through the hole's middle first.)
					var middle := hole_bounds[h].get_center().x
					for half: Rect2 in [Rect2(middle - 50.0, -50.0, 50.0, 100.0), Rect2(middle, -50.0, 50.0, 100.0)]:
						var strip := PackedVector2Array([half.position, Vector2(half.end.x, half.position.y), half.end, Vector2(half.position.x, half.end.y)])
						for part: PackedVector2Array in Geometry2D.intersect_polygons(piece, strip): left.append_array(Geometry2D.clip_polygons(part, holes[h]))
				pieces = left
			for piece: PackedVector2Array in pieces:
				if piece.size() < 3 or Geometry2D.is_polygon_clockwise(piece): continue
				var ids := PackedInt32Array([0, 1, 2, 0, 2, 3]) if piece.size() == 4 and _convex(piece) else Geometry2D.triangulate_polygon(piece)
				var made := PackedInt32Array()
				for p: Vector2 in piece:
					var key := Vector2i(roundi(p.x * 20000.0), roundi(p.y * 20000.0))
					if not known.has(key):
						var here: Vector3 = surface.call(p.x, p.y)
						var du: Vector3 = (surface.call(p.x + 0.004, p.y) as Vector3) - (surface.call(p.x - 0.004, p.y) as Vector3)
						var dv: Vector3 = (surface.call(p.x, p.y + 0.004) as Vector3) - (surface.call(p.x, p.y - 0.004) as Vector3)
						var normal := du.cross(dv).normalized() * out
						var where := Vector2.ZERO
						if cells.size.x > 0.0:
							where = (cells.position + cells.size * Vector2((p.x - bounds.position.x) / bounds.size.x, 1.0 - (p.y - bounds.position.y) / bounds.size.y)) / PRINTS
						known[key] = vertex(here + normal * lift, normal, where)
					made.append(known[key])
				for k: int in range(0, ids.size(), 3): face(made[ids[k]], made[ids[k + 1]], made[ids[k + 2]])


## A thin strip of the region's edge, turned in by `deep` (a window's reveal, a wheel well).
func reveal(outline: PackedVector2Array, surface: Callable, out: float, deep: float, below := -INF) -> void:
	var count := outline.size()
	var middle := Vector2.ZERO
	for p: Vector2 in outline: middle += p / float(count)
	var centre: Vector3 = surface.call(middle.x, middle.y)
	for i: int in count:
		var a := outline[i]
		var b := outline[(i + 1) % count]
		if a.y < below and b.y < below: continue
		var pa: Vector3 = surface.call(a.x, maxf(a.y, below))
		var pb: Vector3 = surface.call(b.x, maxf(b.y, below))
		var du: Vector3 = (surface.call(a.x + 0.004, a.y) as Vector3) - (surface.call(a.x - 0.004, a.y) as Vector3)
		var dv: Vector3 = (surface.call(a.x, a.y + 0.004) as Vector3) - (surface.call(a.x, a.y - 0.004) as Vector3)
		var inward := -du.cross(dv).normalized() * out * deep
		var side := (pb - pa).cross(inward).normalized()
		if side.dot(centre - pa) < 0.0: side = -side
		quad(pa, pb, pb + inward, pa + inward, side)


static func _bounds(points: PackedVector2Array) -> Rect2:
	var low := points[0]
	var high := points[0]
	for p: Vector2 in points:
		low = low.min(p)
		high = high.max(p)
	return Rect2(low, high - low)


static func _convex(p: PackedVector2Array) -> bool:
	for i: int in p.size():
		if (p[(i + 1) % p.size()] - p[i]).cross(p[(i + 2) % p.size()] - p[(i + 1) % p.size()]) <= 0.0: return false
	return true


## An outline with its corners rounded: `points` are (x, y, radius).
static func rounded(points: Array, step := 0.35, shut := true) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := points.size()
	for i: int in count:
		var p: Vector3 = points[i]
		var here := Vector2(p.x, p.y)
		if p.z <= 0.0 or (not shut and (i == 0 or i == count - 1)):
			out.append(here)
			continue
		var q: Vector3 = points[(i - 1 + count) % count]
		var r: Vector3 = points[(i + 1) % count]
		var a := (Vector2(q.x, q.y) - here)
		var b := (Vector2(r.x, r.y) - here)
		var between := absf(a.angle_to(b))
		if between > PI - 0.02:
			out.append(here)
			continue
		var back := minf(p.z / tan(between * 0.5), minf(a.length(), b.length()) * 0.48)
		var radius := back * tan(between * 0.5)
		var middle := here + (a.normalized() + b.normalized()).normalized() * (radius / sin(between * 0.5))
		var start := (here + a.normalized() * back - middle).angle()
		var turn := angle_difference(start, (here + b.normalized() * back - middle).angle())
		var pieces := maxi(1, ceili(absf(turn) / step))
		for k: int in pieces + 1: out.append(middle + Vector2.from_angle(start + turn * float(k) / float(pieces)) * radius)
	return out


## Letters cut flat into the mesh, facing +z of `spot`, fitted into `wide` by `tall`.
func words(text: String, spot: Transform3D, wide: float, tall: float, curve_step := 4.0) -> void:
	var cut := TextMesh.new()
	cut.text = text
	cut.font_size = 48
	cut.pixel_size = 0.01
	cut.depth = 0.0
	cut.curve_step = curve_step
	cut.line_spacing = -8.0
	var size := cut.get_aabb()
	if cut.get_surface_count() == 0 or size.size.x <= 0.0: return
	var by := minf(wide / size.size.x, tall / size.size.y)
	var middle := size.get_center()
	var arrays := cut.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var facing: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var where := PackedInt32Array()
	where.resize(points.size())
	where.fill(-1)
	for k: int in range(0, ids.size(), 3):
		if facing[ids[k]].z < 0.5: continue
		for m: int in 3:
			if where[ids[k + m]] < 0: where[ids[k + m]] = vertex(spot * Vector3((points[ids[k + m]].x - middle.x) * by, (points[ids[k + m]].y - middle.y) * by, 0.0), spot.basis.z)
		face(where[ids[k]], where[ids[k + 1]], where[ids[k + 2]])


func arrays() -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_TEX_UV] = uv
	var all := idx.duplicate()
	if not stamped.is_empty(): all.append_array(PackedInt32Array(Array(stamped.to_byte_array().to_float32_array())))
	out[Mesh.ARRAY_INDEX] = all
	return out


func mesh(material: Material, glass_material: Material = null) -> ArrayMesh:
	var made := ArrayMesh.new()
	if v.is_empty(): return made
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	made.surface_set_material(0, material)
	if glass != null and not glass.v.is_empty():
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, glass.arrays())
		made.surface_set_material(1, glass_material)
	return made


## Everything of `other` again, at `spot`.
func stamp(other: RefCounted, spot: Transform3D) -> void:
	var base := v.size()
	var place := at * spot
	v.append_array(place * (other.v as PackedVector3Array))
	var turn := Transform3D(place.basis.orthonormalized(), Vector3.ZERO)
	n.append_array(turn * (other.n as PackedVector3Array))
	c.append_array(other.c)
	uv.append_array(other.uv)
	var along := Transform3D(Basis.IDENTITY, Vector3(base, base, base))
	stamped.append_array(along * (other.threes() as PackedVector3Array))
	if not (other.stamped as PackedVector3Array).is_empty(): stamped.append_array(along * (other.stamped as PackedVector3Array))


func threes() -> PackedVector3Array:
	@warning_ignore("integer_division")
	if _as_threes.size() != idx.size() / 3: _as_threes = PackedFloat32Array(Array(idx)).to_byte_array().to_vector3_array()
	return _as_threes