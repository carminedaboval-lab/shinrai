extends RefCounted
## How a gun is raised, held and how it kicks. The numbers of the aiming, in one place.
##
## THE RULE: everything that moves the aim moves the EYE (the player's aim pivot, which carries
## the camera). The gun, its sights and the bullet hang from that, so they stay on one line
## whatever the hands do, and a shot always goes where the sights point. What moves the gun alone
## (the push into the shoulder, the twist of a shot, the step of a walk) runs along the sight line
## or turns about it, so it can never take the sights off the target.
##
## Two users: the player (camera, climb, sway, zoom) and the viewmodel (the gun's own motion).

const HIP_FOV := 58.7   # = player.gd HIP_FOV (73 until 2026-12-16; now BF6 default 90 across)
const Settings := preload("res://scripts/shinrai_settings.gd")   # the player's FOV (HIP_FOV is its default)
const SWAY_FROM := 0.60            # how far up the gun is before breathing shows
const CLIMB_TIME := 0.016          # 1/e of a kick's rise: most of it lands within three ticks
const LOOK_SHARE := 0.90           # 1 = the picture moves past the sights exactly as at the hip
const STICK_SHARE := 0.78          # the same for a stick, which is harder to place

## The peeps whose hole is too small to see a man through, and the radius it is opened to (metres).
## They were modelled with 1.15, 1.40 and 0.95 mm.
const PEEPS := {"yuzuru": 0.0036, "shigure": 0.0029, "raiden_r56": 0.0020}
const PEEP_DEEP := 0.012           # how far along the gun from its mark a rear sight reaches
const RIM := 28                    # sides of the opened hole


## One raise or lowering of the gun. Given how far through it is (0..1, at a steady rate), says
## how far the gun has come: off quickly, then a soft arrival with no stop in it. Lowering runs
## the same shape the other way, and a change of mind half way carries on from where it is.
class Raise extends RefCounted:
	var weight := 0.0
	var _blend := 0.0
	var _from_blend := 0.0
	var _from_weight := 0.0
	var _way := 0

	func follow(blend: float) -> float:
		blend = clampf(blend, 0.0, 1.0)
		var way := int(signf(blend - _blend))
		if way != 0 and way != _way:
			_way = way
			_from_blend = _blend
			_from_weight = weight
		_blend = blend
		if blend >= 1.0: weight = 1.0
		elif blend <= 0.0: weight = 0.0
		elif way > 0: weight = lerpf(_from_weight, 1.0, shape((blend - _from_blend) / maxf(1.0 - _from_blend, 0.0001)))
		elif way < 0: weight = lerpf(_from_weight, 0.0, shape((_from_blend - blend) / maxf(_from_blend, 0.0001)))
		return weight

	## A hand does not travel in a straight line: 0 at either end, 1 half way.
	func arc() -> float:
		return 4.0 * weight * (1.0 - weight)

	static func shape(t: float) -> float:
		t = clampf(t, 0.0, 1.0)
		var left := 1.0 - t
		return 1.0 - left * left * left * (1.0 + 2.0 * t)


## A blow that rises in a few hundredths of a second and dies away without swinging back.
## The same at any frame rate.
class Blow extends RefCounted:
	var at := 0.0
	var going := 0.0
	var rate := 28.0

	func _init(quickness: float = 28.0) -> void:
		rate = quickness

	## `peak`: how far one blow on its own goes, 1 / rate seconds from now.
	func hit(peak: float) -> void:
		going += peak * rate * 2.718282

	func step(delta: float) -> float:
		var push := going + rate * at
		var fade := exp(-rate * delta)
		at = (at + push * delta) * fade
		going = (going - rate * push * delta) * fade
		if absf(at) < 0.0000005 and absf(going) < 0.0001:
			at = 0.0
			going = 0.0
		return at

	func stop() -> void:
		at = 0.0
		going = 0.0


var mass := 3.25
## How hard the round hits back, about 0.45 for a 9 mm to 1.2 for the big rifles.
var punch := 0.5
## What the eye is turned by: pitch (up +), yaw (left +) and roll, radians. Degrees of zoom.
var offset := Vector2.ZERO
var roll := 0.0
var zoom := 0.0
## 1 as made; lower for players who asked for less motion.
var motion := 1.0

var _recovery := 9.0
var _climb := Vector2.ZERO         # still to be given to the player's own aim, which keeps it
var _rise := Vector2.ZERO          # still to be added to what comes back on its own
var _back := Vector2.ZERO          # what comes back on its own
var _roll := Blow.new(20.0)
var _zoom := Blow.new(22.0)
var _breath := 0.0
var _step := 0.0
var _pace := 0.0
var _tired := 0.0


func configure(spec: Dictionary) -> void:
	mass = clampf(float(spec.get("handling_total_mass_kg", spec.get("handling_mass_kg", 3.25))), 0.5, 12.0)
	punch = clampf(float(spec.get("visual_recoil_impulse", 0.5)), 0.1, 2.0)
	_recovery = clampf(float(spec.get("recoil_recovery", 18.0)) * 0.5, 4.0, 12.0)
	reset()


func reset() -> void:
	offset = Vector2.ZERO
	roll = 0.0
	zoom = 0.0
	_climb = Vector2.ZERO
	_rise = Vector2.ZERO
	_back = Vector2.ZERO
	_roll.stop()
	_zoom.stop()


## A shot's climb in degrees (up, and left +). About two thirds of it is the player's to pull
## down again; the rest settles back by itself as the shoulder takes it.
func add_shot(vertical: float, lateral: float, aiming: float) -> void:
	var whole := Vector2(deg_to_rad(vertical), deg_to_rad(lateral))
	var kept := lerpf(0.82, 0.65, clampf(aiming, 0.0, 1.0))
	_climb += whole * kept
	_rise += whole * (1.0 - kept)
	var side := -1.0 if lateral < 0.0 else 1.0
	_roll.hit(deg_to_rad(0.5) * punch * side * lerpf(0.6, 1.0, aiming))
	_zoom.hit(0.9 * punch)


## This tick's share of the climb, for the player's own aim. Once a tick, after the shots.
func take_climb(delta: float) -> Vector2:
	var share := 1.0 - exp(-delta / CLIMB_TIME)
	if _climb.length_squared() + _rise.length_squared() < 0.0000000001: share = 1.0
	var given := _climb * share
	_climb -= given
	_back *= exp(-_recovery * delta)
	_back += _rise * share
	_rise -= _rise * share
	return given


## The breathing and the walk, on top of what is left of the kick. `stance`: 1 standing, less
## crouched or lying. `breath`: stamina, 0..1. `magnification`: of the glass, if there is one.
func tick(delta: float, weight: float, speed: float, stance: float, breath: float, magnification: float) -> void:
	_tired = lerpf(_tired, 1.0 - clampf(breath, 0.0, 1.0), 1.0 - exp(-1.5 * delta))
	_breath += delta * (1.0 + 0.5 * _tired)
	_pace = lerpf(_pace, clampf(speed / 2.8, 0.0, 1.3), 1.0 - exp(-8.0 * delta))
	if _pace < 0.0005: _pace = 0.0
	_step = fposmod(_step + delta * 1.9 * clampf(_pace, 0.6, 1.2), 2.0)
	var shown := smoothstep(SWAY_FROM, 1.0, weight)
	var sway := Vector2.ZERO
	if shown > 0.0:
		var t := _breath * TAU
		var drift := Vector2(sin(t * 0.25) * 0.10 + sin(t * 0.83 + 1.1) * 0.03, sin(t * 0.17 + 0.6) * 0.07 + sin(t * 0.61) * 0.025)
		# Two steps to a stride: the gun dips on every step and swings across once a stride.
		var walk := Vector2(-cos(_step * TAU) * 0.12, sin(_step * PI) * 0.08) * _pace
		var held := clampf(sqrt(mass / 3.25), 0.7, 1.45) * stance
		sway = (drift * lerpf(1.0, 1.8, _tired) + walk) * held / sqrt(maxf(magnification, 1.0))
		sway = Vector2(deg_to_rad(sway.x), deg_to_rad(sway.y)) * shown * motion
	offset = sway + _back
	roll = _roll.step(delta) * motion
	zoom = _zoom.step(delta) * motion


## How much slower the view turns while aimed, so that a hand's movement carries the target the
## same way across the picture at any zoom.
static func look_scale(fov: float, magnification: float, weight: float, share: float) -> float:
	var matched := tan(deg_to_rad(fov) * 0.5) / tan(deg_to_rad(Settings.hip_fov_v()) * 0.5) / maxf(magnification, 1.0)
	return lerpf(1.0, matched * share, clampf(weight, 0.0, 1.0))


## Walking with the gun up: a pistol hardly slows a man, a ten-round rifle does.
static func aimed_pace(kilos: float) -> float:
	return clampf(0.87 - 0.045 * kilos, 0.58, 0.85)


## Opens a peep that is too small to see a man through: a clean round hole cut through the sight's
## own mesh about the sight line, with a wall of its own, so the middle, which is what is aimed
## with, stays where it was. The dropped and shown guns keep the mesh as it was made.
static func open_peep(assembly: Node3D, weapon_key: String) -> bool:
	if not PEEPS.has(weapon_key) or assembly == null: return false
	var part := assembly.get_node_or_null("Geometry/IronSights") as MeshInstance3D
	var mark := assembly.get_node_or_null("IronRearSight") as Node3D
	if part == null or mark == null or part.mesh == null: return false
	if not _opened.has(weapon_key):
		var to_assembly := part.transform
		var above := part.get_parent()
		while above != null and above != assembly:
			if above is Node3D: to_assembly = (above as Node3D).transform * to_assembly
			above = above.get_parent()
		_opened[weapon_key] = _cut_hole(part.mesh, to_assembly, mark.position, float(PEEPS[weapon_key]))
	if _opened[weapon_key] == null: return false
	part.mesh = _opened[weapon_key]
	return true


static var _opened: Dictionary = {}     # gun -> its sight with the hole cut, made once


## The sight line runs along the gun's X. Everything inside a round (a RIM-sided one) of `radius`
## about it, within PEEP_DEEP of the mark, is taken out; a triangle across the edge is cut there.
static func _cut_hole(mesh: Mesh, to_assembly: Transform3D, mark: Vector3, radius: float) -> ArrayMesh:
	var rim := PackedVector2Array()
	var sides := PackedVector2Array()
	for i: int in RIM:
		rim.append(Vector2.from_angle(TAU * i / RIM) * radius)
		sides.append(Vector2.from_angle(TAU * (i + 0.5) / RIM))
	var flat := radius * cos(PI / RIM)
	var near := PackedFloat32Array()
	var far := PackedFloat32Array()
	near.resize(RIM)
	far.resize(RIM)
	near.fill(INF)
	far.fill(-INF)
	var made: Array = []
	var wall_on := -1
	var wall_like := 0
	for surface: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
		var at := PackedVector3Array()
		at.resize(points.size())
		for i: int in points.size(): at[i] = to_assembly * points[i] - mark
		var kept := PackedInt32Array()
		var fresh: Array = []           # [three corners, three weights] of each new triangle's points
		for n: int in range(0, order.size(), 3):
			var a := at[order[n]]
			var b := at[order[n + 1]]
			var c := at[order[n + 2]]
			var apart: bool = minf(absf(a.x), minf(absf(b.x), absf(c.x))) > PEEP_DEEP
			apart = apart or minf(a.y, minf(b.y, c.y)) >= radius or maxf(a.y, maxf(b.y, c.y)) <= -radius
			apart = apart or minf(a.z, minf(b.z, c.z)) >= radius or maxf(a.z, maxf(b.z, c.z)) <= -radius
			if not apart:
				_mark_rim(a, b, c, rim, near, far)
				var corners := PackedInt32Array([order[n], order[n + 1], order[n + 2]])
				var pieces: Array = []
				if _cut_triangle(a, b, c, sides, flat, pieces):
					for piece: PackedVector3Array in pieces:
						for k: int in range(1, piece.size() - 1):
							for weight: Vector3 in [piece[0], piece[k], piece[k + 1]]: fresh.append([corners, weight])
					if wall_on < 0:
						wall_on = surface
						wall_like = order[n]
					continue
			kept.append_array([order[n], order[n + 1], order[n + 2]])
		var first := points.size()
		for each: Array in fresh: _blend_point(arrays, each[0], each[1])
		for k: int in fresh.size(): kept.append(first + k)
		arrays[Mesh.ARRAY_INDEX] = kept
		made.append(arrays)
	if wall_on < 0: return null
	_add_wall(made[wall_on], wall_like, to_assembly.affine_inverse(), mark, rim, near, far)
	var cut := ArrayMesh.new()
	for surface: int in made.size():
		cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made[surface])
		cut.surface_set_material(surface, mesh.surface_get_material(surface))
	return cut


## Where along the gun the metal begins and ends at each point of the hole's edge.
static func _mark_rim(a: Vector3, b: Vector3, c: Vector3, rim: PackedVector2Array, near: PackedFloat32Array, far: PackedFloat32Array) -> void:
	var u := Vector2(b.y - a.y, b.z - a.z)
	var v := Vector2(c.y - a.y, c.z - a.z)
	var whole := u.cross(v)
	if absf(whole) < 0.0000000000001: return
	for i: int in RIM:
		var r := rim[i] * 1.002 - Vector2(a.y, a.z)
		var s := r.cross(v) / whole
		var t := u.cross(r) / whole
		if s < 0.0 or t < 0.0 or s + t > 1.0: continue
		var x := a.x + s * (b.x - a.x) + t * (c.x - a.x)
		near[i] = minf(near[i], x)
		far[i] = maxf(far[i], x)


## Cuts a triangle by the hole's sides one after the other. What lies outside goes to `pieces`, as
## weights of its three corners. False if none of it was inside: the triangle stays as it is.
static func _cut_triangle(a: Vector3, b: Vector3, c: Vector3, sides: PackedVector2Array, flat: float, pieces: Array) -> bool:
	var left := PackedVector3Array([Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)])
	for side: Vector2 in sides:
		# How far each corner is outside this side; a point's distance is its weights' mix of them.
		var out := Vector3(a.y * side.x + a.z * side.y, b.y * side.x + b.z * side.y, c.y * side.x + c.z * side.y) - Vector3.ONE * flat
		var inside := PackedVector3Array()
		var outside := PackedVector3Array()
		for k: int in left.size():
			var p := left[k]
			var q := left[(k + 1) % left.size()]
			var dp := p.dot(out)
			var dq := q.dot(out)
			if dp < 0.0: inside.append(p)
			else: outside.append(p)
			if (dp < 0.0) != (dq < 0.0):
				var between := p.lerp(q, dp / (dp - dq))
				inside.append(between)
				outside.append(between)
		if outside.size() >= 3: pieces.append(outside)
		left = inside
		if left.size() < 3: return false
	return true


## A new point on a triangle, everything the mesh knows of its corners mixed by weight.
static func _blend_point(arrays: Array, corners: PackedInt32Array, weight: Vector3) -> void:
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for kind: int in Mesh.ARRAY_MAX:
		if kind == Mesh.ARRAY_INDEX or arrays[kind] == null: continue
		var list: Variant = arrays[kind]
		var each: int = list.size() / count
		if list is PackedFloat32Array:
			for j: int in each:
				var mixed: float = list[corners[0] * each + j] * weight.x + list[corners[1] * each + j] * weight.y + list[corners[2] * each + j] * weight.z
				if kind == Mesh.ARRAY_TANGENT and j == 3: mixed = list[corners[0] * each + j]
				list.append(mixed)
		elif list is PackedVector3Array or list is PackedVector2Array or list is PackedColorArray:
			var mixed: Variant = list[corners[0]] * weight.x + list[corners[1]] * weight.y + list[corners[2]] * weight.z
			if kind == Mesh.ARRAY_NORMAL: mixed = mixed.normalized()
			list.append(mixed)
		else:
			for j: int in each: list.append(list[corners[0] * each + j])
		arrays[kind] = list


## The wall of the hole, from where the metal begins to where it ends, facing the sight line.
static func _add_wall(arrays: Array, like: int, back: Transform3D, mark: Vector3, rim: PackedVector2Array, near: PackedFloat32Array, far: PackedFloat32Array) -> void:
	var corners := PackedInt32Array([like, like, like])
	for i: int in RIM:
		var j := (i + 1) % RIM
		if near[i] == INF or near[j] == INF: continue
		var quad: Array[Vector3] = [Vector3(near[i], rim[i].x, rim[i].y), Vector3(far[i], rim[i].x, rim[i].y), Vector3(far[j], rim[j].x, rim[j].y), Vector3(near[j], rim[j].x, rim[j].y)]
		var first: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for point: Vector3 in quad: _blend_point(arrays, corners, Vector3(1, 0, 0))
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for k: int in 4:
			points[first + k] = back * (quad[k] + mark)
			normals[first + k] = (back.basis * Vector3(0.0, -quad[k].y, -quad[k].z)).normalized()
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		# (Godot's front faces go clockwise.)
		var facing := (points[first + 2] - points[first]).cross(points[first + 1] - points[first]).dot(normals[first])
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for k: int in ([0, 1, 2, 0, 2, 3] if facing > 0.0 else [0, 2, 1, 0, 3, 2]): order.append(first + k)
		arrays[Mesh.ARRAY_INDEX] = order
