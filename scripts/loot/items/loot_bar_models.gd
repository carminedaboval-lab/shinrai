extends RefCounted
## The two prying bars as procedural meshes (part B of the loot slice, 2026-12-16).
##
## Built from what the real tools are, not from a texture: a wrecking bar is one length of hex
## steel, forged flat and split at the gooseneck end into a nail claw and drawn to a bent wedge at
## the other; the paint stops where the ends were ground bright at the forge. A forcible-entry bar
## (the firefighter's Halligan pattern) is a forged shaft with a fork at one end and a head with a
## flat adze and a tapered pick at the other. No surface pattern is drawn on either: no knurling,
## no grooves, no stripes.
##
## Local frame of both: +Y runs along the shaft towards the working head (the claw, the adze and
## pick), the origin is where the hand closes on it, the bend of the claw and the fork is in the
## X-Y plane towards +X.

const CROWBAR_PAINT := Color(0.46, 0.055, 0.045)     # deep red enamel
const GROUND_STEEL := Color(0.62, 0.62, 0.60)
const FORGED_STEEL := Color(0.30, 0.30, 0.31)
static var _cache: Dictionary = {}


static func mesh_for(id: String) -> ArrayMesh:
	if _cache.has(id): return _cache[id]
	var made := _forcible_entry_bar() if id == "forcible_entry_bar" else _crowbar()
	_cache[id] = made
	return made


## Painted steel is a dielectric (map1_surfaces.gd: paint is metallic 0); ground steel is a metal.
static func _material(colour: Color, metal: bool, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.metallic = 1.0 if metal else 0.0
	material.roughness = rough
	if not metal:
		material.clearcoat_enabled = true
		material.clearcoat = 0.15
		material.clearcoat_roughness = 0.45
	return material


# ---- a swept section -----------------------------------------------------------------------------
# A path of points, each with a half-size across the bend plane (x) and out of it (z), swept with
# a `sides`-sided section (6: hex bar). Faces keep their own normal around the section (the flats
# of a hex bar are flat) and blend along the path (the bends are smooth).

static func _sweep(tool: SurfaceTool, path: Array[Vector3], half: Array[Vector2], sides: int, turn: float, cap_start: bool, cap_end: bool) -> void:
	var count := path.size()
	var frames: Array[Basis] = []
	for i: int in count:
		var along := (path[mini(i + 1, count - 1)] - path[maxi(i - 1, 0)]).normalized()
		var out := Vector3(0, 0, 1)                       # the bend is in X-Y, so Z stays across it
		var side := along.cross(out).normalized()
		frames.append(Basis(side, along, out))
	var rings: Array = []
	for i: int in count:
		var ring: Array[Vector3] = []
		for k: int in sides:
			var a := turn + TAU * float(k) / float(sides)
			ring.append(path[i] + frames[i].x * cos(a) * half[i].x + frames[i].z * sin(a) * half[i].y)
		rings.append(ring)
	for i: int in count - 1:
		var r0: Array[Vector3] = rings[i]
		var r1: Array[Vector3] = rings[i + 1]
		for k: int in sides:
			var k2 := (k + 1) % sides
			var mid := turn + TAU * (float(k) + 0.5) / float(sides)
			var n0 := (frames[i].x * cos(mid) / maxf(half[i].x, 0.0005) + frames[i].z * sin(mid) / maxf(half[i].y, 0.0005)).normalized()
			var n1 := (frames[i + 1].x * cos(mid) / maxf(half[i + 1].x, 0.0005) + frames[i + 1].z * sin(mid) / maxf(half[i + 1].y, 0.0005)).normalized()
			_quad(tool, r0[k], r0[k2], r1[k2], r1[k], n0, n0, n1, n1)
	if cap_start: _cap(tool, rings[0], -frames[0].y)
	if cap_end: _cap(tool, rings[count - 1], frames[count - 1].y)


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
	# Godot winds a front face clockwise seen from outside.
	for pair: Array in [[a, na], [c, nc], [b, nb], [a, na], [d, nd], [c, nc]]:
		tool.set_normal(pair[1])
		tool.add_vertex(pair[0])


static func _cap(tool: SurfaceTool, ring: Array[Vector3], normal: Vector3) -> void:
	var centre := Vector3.ZERO
	for p: Vector3 in ring: centre += p
	centre /= float(ring.size())
	for k: int in ring.size():
		var a := ring[k]
		var b := ring[(k + 1) % ring.size()]
		var face := (b - centre).cross(a - centre)
		tool.set_normal(normal)
		if face.dot(normal) > 0.0:
			tool.add_vertex(centre); tool.add_vertex(a); tool.add_vertex(b)
		else:
			tool.add_vertex(centre); tool.add_vertex(b); tool.add_vertex(a)


static func _box(tool: SurfaceTool, centre: Vector3, size: Vector3, basis: Basis) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)], [Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)]]
	for f: Array in faces:
		var n: Vector3 = f[0]; var u: Vector3 = f[1]; var v: Vector3 = f[2]
		var c := n * h
		var corners: Array[Vector3] = []
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(centre + basis * (c + u * h * s.x + v * h * s.y))
		var wn := (basis * n).normalized()
		_quad(tool, corners[0], corners[1], corners[2], corners[3], wn, wn, wn, wn)


static func _arc(path: Array[Vector3], centre: Vector3, radius: float, from_angle: float, to_angle: float, steps: int) -> void:
	for s: int in range(1, steps + 1):
		var a := lerpf(from_angle, to_angle, float(s) / float(steps))
		path.append(centre + Vector3(cos(a), sin(a), 0.0) * radius)


static func _finish(paint: SurfaceTool, bright: SurfaceTool, paint_material: Material, bright_material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	paint.commit(mesh)
	mesh.surface_set_material(0, paint_material)
	bright.commit(mesh)
	mesh.surface_set_material(1, bright_material)
	return mesh


# ---- the crowbar ---------------------------------------------------------------------------------
# 750 mm of 22 mm hex (12.7 mm to a corner). Grip 290 mm above the chisel tip. The gooseneck bends
# 165 degrees on a 42 mm radius; the claw runs 70 mm back down, drawn flat and split for a nail.

static func _crowbar() -> ArrayMesh:
	var paint := SurfaceTool.new(); paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bright := SurfaceTool.new(); bright.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.0127
	var low := -0.29
	var top := 0.355
	# Shaft, painted: from where the chisel's grinding stops to where the gooseneck's starts.
	var shaft: Array[Vector3] = []
	var shaft_half: Array[Vector2] = []
	for y: float in [low + 0.055, -0.1, 0.1, top]:
		shaft.append(Vector3(0, y, 0)); shaft_half.append(Vector2(r, r))
	var bend_r := 0.042
	var centre := Vector3(bend_r, top, 0)
	var bend_steps := 14
	var bend_to := PI - deg_to_rad(165.0)
	var neck: Array[Vector3] = [Vector3(0, top, 0)]
	_arc(neck, centre, bend_r, PI, bend_to, bend_steps)
	for p: Vector3 in neck.slice(1): shaft.append(p); shaft_half.append(Vector2(r, r))
	_sweep(paint, shaft, shaft_half, 6, PI / 6.0, true, false)
	# The claw, ground bright: from the end of the bend, 70 mm on, flattening to 2.4 mm thick and
	# widening a little to 26 mm, then split by a V slot over its last 32 mm.
	var end_dir := (neck[neck.size() - 1] - neck[neck.size() - 2]).normalized()
	var start := neck[neck.size() - 1]
	var claw: Array[Vector3] = [start]
	var claw_half: Array[Vector2] = [Vector2(r, r)]
	var slot_at := 0.038
	for d: float in [0.012, 0.024, slot_at]:
		var t := d / slot_at
		claw.append(start + end_dir * d)
		claw_half.append(Vector2(lerpf(r, 0.0032, t), lerpf(r, 0.0130, t)))
	_sweep(bright, claw, claw_half, 6, PI / 6.0, false, false)
	# Two prongs, each its own taper, the slot between them opening to 9 mm at the tip.
	var root := start + end_dir * slot_at
	for side: float in [-1.0, 1.0]:
		var prong: Array[Vector3] = []
		var prong_half: Array[Vector2] = []
		for s: int in 5:
			var t := float(s) / 4.0
			var along := end_dir * (0.032 * t)
			var drop := Vector3(-end_dir.y, end_dir.x, 0) * (0.004 * t * t)     # the claw's curl
			prong.append(root + along + drop + Vector3(0, 0, side * lerpf(0.0065, 0.0085, t)))
			prong_half.append(Vector2(lerpf(0.0032, 0.0011, t), lerpf(0.0065, 0.0040, t)))
		_sweep(bright, prong, prong_half, 6, PI / 6.0, false, true)
	# The chisel, ground bright: 55 mm drawn to a wedge 1.8 mm at the edge, 24 mm across, bent
	# 12 degrees towards the claw side over its last 40 mm.
	var chisel: Array[Vector3] = []
	var chisel_half: Array[Vector2] = []
	var bend := deg_to_rad(12.0)
	for s: int in 7:
		var t := float(s) / 6.0
		var down := 0.055 * t
		var bent := maxf(0.0, down - 0.015)
		var p := Vector3(sin(bend) * bent * (bent / 0.04) * 0.5, low + 0.055 - down, 0)
		chisel.append(p)
		chisel_half.append(Vector2(lerpf(r, 0.0009, t * t), lerpf(r, 0.0120, t)))
	_sweep(bright, chisel, chisel_half, 6, PI / 6.0, false, true)
	return _finish(paint, bright, _material(CROWBAR_PAINT, false, 0.42), _material(GROUND_STEEL, true, 0.34))


# ---- the forcible-entry bar ----------------------------------------------------------------------
# 760 mm forged steel, 25 mm hex shaft (14.4 mm to a corner). Fork at the bottom, 140 mm of two
# bevelled tines curved 12 degrees; at the top a collar, an adze 50 mm wide sloped 10 degrees down,
# and a square pick tapering over 90 mm opposite it.

static func _forcible_entry_bar() -> ArrayMesh:
	var shaft_tool := SurfaceTool.new(); shaft_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bright := SurfaceTool.new(); bright.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.0144
	var low := -0.33
	var top := 0.36
	var shaft: Array[Vector3] = []
	var half: Array[Vector2] = []
	for y: float in [low + 0.10, -0.15, 0.0, 0.15, top - 0.03]:
		shaft.append(Vector3(0, y, 0)); half.append(Vector2(r, r))
	_sweep(shaft_tool, shaft, half, 6, PI / 6.0, false, false)
	# Collar: the head is forged on, a short thicker section.
	var collar: Array[Vector3] = [Vector3(0, top - 0.03, 0), Vector3(0, top - 0.018, 0), Vector3(0, top + 0.022, 0)]
	var collar_half: Array[Vector2] = [Vector2(r, r), Vector2(0.0175, 0.0175), Vector2(0.0175, 0.0175)]
	_sweep(shaft_tool, collar, collar_half, 8, PI / 8.0, false, true)
	# Adze: a flat blade out to -X, 50 mm wide (Z), sloping down 10 degrees, thinning to an edge.
	var adze: Array[Vector3] = []
	var adze_half: Array[Vector2] = []
	var slope := deg_to_rad(10.0)
	for s: int in 6:
		var t := float(s) / 5.0
		var out := 0.012 + 0.085 * t
		adze.append(Vector3(-out, top + 0.004 - sin(slope) * out, 0))
		adze_half.append(Vector2(lerpf(0.0105, 0.0012, t * t), lerpf(0.0150, 0.0250, sqrt(t))))
	_sweep(bright, adze, adze_half, 4, PI / 4.0, false, true)
	# Pick: square, out to +X, tapering to a blunt point, angled 5 degrees down.
	var pick: Array[Vector3] = []
	var pick_half: Array[Vector2] = []
	for s: int in 6:
		var t := float(s) / 5.0
		var out := 0.012 + 0.090 * t
		pick.append(Vector3(out, top + 0.004 - out * 0.087, 0))
		pick_half.append(Vector2(lerpf(0.0110, 0.0018, t), lerpf(0.0110, 0.0018, t)))
	_sweep(bright, pick, pick_half, 4, PI / 4.0, false, true)
	# Fork: from the shaft's foot, a flattening throat, then two tines curving 12 degrees to +X.
	var throat: Array[Vector3] = [Vector3(0, low + 0.10, 0), Vector3(0, low + 0.06, 0), Vector3(0.002, low + 0.03, 0)]
	var throat_half: Array[Vector2] = [Vector2(r, r), Vector2(0.0110, 0.0165), Vector2(0.0075, 0.0190)]
	_sweep(shaft_tool, throat, throat_half, 6, PI / 6.0, false, false)
	for side: float in [-1.0, 1.0]:
		var tine: Array[Vector3] = []
		var tine_half: Array[Vector2] = []
		for s: int in 7:
			var t := float(s) / 6.0
			var down := 0.10 * t
			var curl := deg_to_rad(12.0) * t
			tine.append(Vector3(0.002 + sin(curl) * down * 0.6, low + 0.03 - down, side * lerpf(0.0095, 0.0125, t)))
			tine_half.append(Vector2(lerpf(0.0075, 0.0010, t * t), lerpf(0.0095, 0.0055, t)))
		_sweep(bright, tine, tine_half, 6, PI / 6.0, false, true)
	return _finish(shaft_tool, bright, _material(FORGED_STEEL, true, 0.58), _material(GROUND_STEEL, true, 0.36))
