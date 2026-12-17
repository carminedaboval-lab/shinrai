extends RefCounted
## The larger made things of Map 1's street life: a tram stop, a bicycle shelter, market stalls,
## a cafe table, playground pieces, a public toilet, and what hangs on a street's poles.
##
## Each is cut on y 0 about the middle of its footprint, facing +z, and hands back what is solid
## of it as [middle, size, turn about y] boxes, true to the heights a person climbs to.

const Kit := preload("res://scripts/map1/map1_prop_kit.gd")
const Props := preload("res://scripts/map1/map1_prop_street.gd")

const STEEL := Color(0.50, 0.51, 0.52)
const GALV := Color(0.58, 0.59, 0.60)
const CONCRETE := Color(0.47, 0.46, 0.43)
const DARK := Color(0.07, 0.07, 0.075)

const STOP_WIDE := 1.25
const STOP_HIGH := 0.24


## A tram stop in the street: a low platform along the track (which runs along x at z under 0;
## z 0 is the platform's boarding edge, the traffic lane is beyond z STOP_WIDE), a ramp at each
## end, a rail along the lane, a shelter with its bench, the sign and the timetable.
static func tram_stop(k: Kit, name: String, long: float, dice: RandomNumberGenerator) -> Array:
	var half := long * 0.5
	var w := STOP_WIDE
	var y := STOP_HIGH
	var solids: Array = [[Vector3(0, y * 0.5, w * 0.5), Vector3(long - 2.6, y, w), 0.0]]
	var flat := half - 1.3
	k.paint(CONCRETE, Kit.CONCRETE)
	k.box(Vector3(0, y * 0.5 - 0.03, w * 0.5), Vector3(flat * 2.0, y + 0.06 - 0.002, w), 0.012)
	for end: float in [-1.0, 1.0]:
		# The ramp: 1.3 m down to the road.
		var a := Vector3(end * flat, y, 0.0)
		var b := Vector3(end * half, 0.015, 0.0)
		var off := Vector3(0, 0, w)
		var up := Vector3(end * y, 1.3, 0).normalized()
		k.quad(a, b, b + off, a + off, up)
		for side: float in [0.0, 1.0]:
			var z := off * side
			var n := k.vertex(a + z, Vector3(0, 0, side * 2.0 - 1.0))
			var m := k.vertex(b + z, Vector3(0, 0, side * 2.0 - 1.0))
			var l := k.vertex(Vector3(end * half, -0.06, z.z), Vector3(0, 0, side * 2.0 - 1.0))
			var o := k.vertex(Vector3(end * flat, -0.06, z.z), Vector3(0, 0, side * 2.0 - 1.0))
			k.face(n, m, l)
			k.face(n, l, o)
		solids.append([Vector3(end * (flat + 0.32), y * 0.25, w * 0.5), Vector3(0.66, y * 0.5, w), 0.0])
	# The edge a tram stops along, and the line people wait behind.
	k.paint(Color(0.60, 0.59, 0.55), Kit.CONCRETE)
	k.box(Vector3(0, y + 0.001, 0.075), Vector3(flat * 2.0, 0.012, 0.15), 0.004)
	k.paint(Color(0.56, 0.45, 0.12), Kit.RUBBER)
	k.box(Vector3(0, y + 0.002, 0.36), Vector3(flat * 2.0 - 0.3, 0.010, 0.28), 0.003)
	# The rail along the lane, stopping short for the shelter's back.
	var shelter := Vector2(-1.9, 1.7)
	var posts: Array[float] = []
	k.paint(Color(0.34, 0.37, 0.35), Kit.STEEL)
	for run: Vector2 in [Vector2(-flat + 0.1, shelter.x - 0.25), Vector2(shelter.y + 0.25, flat - 0.1)]:
		var count := maxi(1, roundi((run.y - run.x) / 1.7))
		for i: int in count + 1: posts.append(lerpf(run.x, run.y, float(i) / float(count)))
		for rail: float in [0.55, 1.02]: k.pipe(PackedVector3Array([Vector3(run.x, y + rail, w - 0.08), Vector3(run.y, y + rail, w - 0.08)]), 0.024 if rail > 1.0 else 0.016, 7)
		solids.append([Vector3((run.x + run.y) * 0.5, y + 0.53, w - 0.08), Vector3(run.y - run.x, 1.06, 0.06), 0.0])
	for x: float in posts:
		k.rod(Vector3(x, y - 0.02, w - 0.08), Vector3(x, y + 1.02, w - 0.08), 0.024, 7)
		k.box(Vector3(x, y + 0.008, w - 0.08), Vector3(0.13, 0.014, 0.12), 0.004)
	# The shelter: two posts and a roof held out over the platform, a pane at its back.
	for x: float in [shelter.x + 0.25, shelter.y - 0.25]:
		k.box(Vector3(x, y + 1.18, w - 0.11), Vector3(0.09, 2.40, 0.11), 0.014)
		k.box(Vector3(x, y + 2.40, w * 0.5 - 0.02), Vector3(0.07, 0.10, 1.16), 0.014, Basis(Vector3.RIGHT, 0.05))
		k.box(Vector3(x, y + 0.01, w - 0.11), Vector3(0.22, 0.018, 0.20), 0.005)
	k.paint(Color(0.55, 0.57, 0.56), Kit.ENAMEL)
	k.box(Vector3((shelter.x + shelter.y) * 0.5, y + 2.475, w * 0.5 - 0.02), Vector3(shelter.y - shelter.x + 0.3, 0.055, 1.30), 0.018, Basis(Vector3.RIGHT, 0.05))
	k.paint(Color(0.86, 0.87, 0.84), Kit.LIT)
	k.box(Vector3((shelter.x + shelter.y) * 0.5, y + 2.437, w * 0.5 + 0.12), Vector3(2.2, 0.014, 0.07))
	var pane: Kit = k.pane()
	pane.paint(Color(0.30, 0.34, 0.33), Kit.DARK_GLASS)
	for way: float in [-1.0, 1.0]: pane.quad(Vector3(shelter.x + 0.32, y + 0.42, w - 0.10), Vector3(shelter.y - 0.32, y + 0.42, w - 0.10), Vector3(shelter.y - 0.32, y + 2.05, w - 0.10), Vector3(shelter.x + 0.32, y + 2.05, w - 0.10), Vector3(0, 0, way))
	k.paint(Color(0.34, 0.37, 0.35), Kit.STEEL)
	for yy: float in [0.40, 2.07]: k.box(Vector3((shelter.x + shelter.y) * 0.5, y + yy, w - 0.10), Vector3(shelter.y - shelter.x - 0.5, 0.045, 0.04), 0.006)
	solids.append([Vector3((shelter.x + shelter.y) * 0.5, y + 1.05, w - 0.10), Vector3(shelter.y - shelter.x - 0.4, 2.1, 0.10), 0.0])
	solids.append([Vector3((shelter.x + shelter.y) * 0.5, y + 2.475, w * 0.5 - 0.02), Vector3(shelter.y - shelter.x + 0.3, 0.07, 1.30), 0.0])
	# The bench: three boards on two brackets.
	k.paint(Color(0.35, 0.25, 0.16), Kit.WOOD)
	for z: float in [0.0, 0.115, 0.23]: k.box(Vector3(-0.35, y + 0.43, w - 0.46 + z), Vector3(1.9, 0.032, 0.10), 0.008)
	k.paint(STEEL, Kit.STEEL)
	for x: float in [-1.1, 0.4]:
		k.box(Vector3(x, y + 0.395, w - 0.33), Vector3(0.05, 0.04, 0.38), 0.006)
		k.box(Vector3(x, y + 0.20, w - 0.30), Vector3(0.05, 0.40, 0.06), 0.006)
	solids.append([Vector3(-0.35, y + 0.22, w - 0.34), Vector3(1.9, 0.45, 0.36), 0.0])
	# The sign at the head of the platform: the stop's number, its board, the timetable.
	var sx := flat - 0.45
	k.paint(Color(0.34, 0.37, 0.35), Kit.STEEL)
	k.rod(Vector3(sx, y, w - 0.30), Vector3(sx, y + 2.75, w - 0.30), 0.034, 9)
	k.paint(Color(0.10, 0.20, 0.18), Kit.ENAMEL)
	for way: float in [0.0, PI]:
		var spot := Transform3D(Basis(Vector3.UP, PI * 0.5 + way), Vector3(sx, y + 2.52, w - 0.30))
		k.paint(Color(0.10, 0.20, 0.18), Kit.ENAMEL)
		k.lathe(spot * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.02)), PackedVector2Array([Vector2(0.25, -0.02), Vector2(0.25, 0.012), Vector2(0.235, 0.016), Vector2(0, 0.016)]), 24)
		k.paint(Color(0.84, 0.84, 0.80), Kit.ENAMEL)
		k.words(name, spot * Transform3D(Basis.IDENTITY, Vector3(0, 0.035, 0.038)), 0.30, 0.19, 6.0)
		k.words("電停", spot * Transform3D(Basis.IDENTITY, Vector3(0, -0.135, 0.038)), 0.16, 0.075, 8.0)
	k.paint(Color(0.50, 0.51, 0.51), Kit.STEEL)
	var board := Transform3D(Basis(Vector3.UP, PI), Vector3(sx - 0.02, y + 1.42, w - 0.345))
	k.box(board.origin, Vector3(0.50, 0.64, 0.03), 0.006)
	k.paint(Color(0.84, 0.84, 0.82), Kit.PRINT)
	k.panel(board * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0165)), 0.45, 0.56, Rect2(1438, 1032, 400, 496))
	solids.append([Vector3(sx, y + 1.3, w - 0.31), Vector3(0.12, 2.6, 0.12), 0.0])
	k.paint(Color(0.84, 0.84, 0.82), Kit.PRINT)
	k.panel(Transform3D(Basis(Vector3.UP, PI), Vector3(0.95, y + 1.35, w - 0.105)), 0.75, 0.53, Rect2(0, 1032, 360, 256))
	# A yellow-sleeved post at the end the traffic comes to.
	k.paint(Color(0.58, 0.45, 0.10), Kit.PLASTIC)
	k.lathe(Transform3D(Basis.IDENTITY, Vector3(-half + 0.25, 0, w - 0.14)), PackedVector2Array([Vector2(0.075, 0), Vector2(0.075, 0.74), Vector2(0.06, 0.80), Vector2(0, 0.82)]), 12)
	solids.append([Vector3(-half + 0.25, 0.4, w - 0.14), Vector3(0.14, 0.8, 0.14), 0.0])
	if dice.randf() < 0.8:
		k.at = k.at * Transform3D(Basis(Vector3.UP, 2.4), Vector3(0.9, y, w - 0.42))
		k.stamp(Props.make("suitcase", dice.randi() % 4), Transform3D.IDENTITY)
	return solids


## A row of bicycle stands, some under a light roof; `bays` wide of 0.6 m. The bicycles are
## stood in it by whoever places it.
static func bicycle_stand(k: Kit, bays: int, roofed: bool) -> Array:
	var wide := float(bays) * 0.6
	var solids: Array = []
	k.paint(GALV, Kit.STEEL)
	k.pipe(PackedVector3Array([Vector3(-wide * 0.5, 0.055, -0.62), Vector3(wide * 0.5, 0.055, -0.62)]), 0.022, 7)
	for i: int in bays:
		var x := -wide * 0.5 + 0.3 + 0.6 * float(i)
		k.pipe(PackedVector3Array([Vector3(x - 0.035, 0.05, -0.62), Vector3(x - 0.035, 0.42 if i % 2 else 0.56, -0.66), Vector3(x + 0.035, 0.42 if i % 2 else 0.56, -0.66), Vector3(x + 0.035, 0.05, -0.62)]), 0.009, 5)
	if not roofed: return solids
	k.paint(Color(0.36, 0.39, 0.37), Kit.STEEL)
	var posts := maxi(2, ceili(wide / 3.0) + 1)
	for i: int in posts:
		var x := lerpf(-wide * 0.5 + 0.1, wide * 0.5 - 0.1, float(i) / float(posts - 1))
		k.box(Vector3(x, 1.10, -0.95), Vector3(0.09, 2.2, 0.09), 0.012)
		k.box(Vector3(x, 2.17, -0.05), Vector3(0.06, 0.08, 1.95), 0.01, Basis(Vector3.RIGHT, -0.10))
		solids.append([Vector3(x, 1.1, -0.95), Vector3(0.1, 2.2, 0.1), 0.0])
	k.paint(Color(0.56, 0.58, 0.57), Kit.ENAMEL)
	k.box(Vector3(0, 2.235, -0.05), Vector3(wide + 0.3, 0.035, 2.05), 0.01, Basis(Vector3.RIGHT, -0.10))
	solids.append([Vector3(0, 2.235, -0.05), Vector3(wide + 0.3, 0.06, 2.05), 0.0])
	return solids


## A market stall: a trestle, a frame of pipe, an awning that sags between its ribs, and what
## was left on and under it.
static func stall(k: Kit, variant: int, dice: RandomNumberGenerator) -> Array:
	var wide := 2.4
	var deep := 1.5
	k.paint(GALV, Kit.STEEL)
	for x: float in [-wide * 0.5, wide * 0.5]:
		k.rod(Vector3(x, 0, -deep * 0.5), Vector3(x, 2.35, -deep * 0.5), 0.019, 7)
		k.rod(Vector3(x, 0, deep * 0.5), Vector3(x, 2.05, deep * 0.5), 0.019, 7)
		k.rod(Vector3(x, 2.35, -deep * 0.5), Vector3(x, 1.97, deep * 0.5 + 0.35), 0.016, 6)
	for z: Array in [[-deep * 0.5, 2.35], [deep * 0.5, 2.05]]: k.rod(Vector3(-wide * 0.5, z[1], z[0]), Vector3(wide * 0.5, z[1], z[0]), 0.016, 6)
	var tone: Color = [Color(0.40, 0.13, 0.11), Color(0.17, 0.27, 0.36), Color(0.28, 0.32, 0.22), Color(0.58, 0.54, 0.44)][variant % 4]
	k.paint(tone, Kit.CLOTH)
	var columns := 8
	var rows := 4
	for way: float in [1.0, -1.0]:
		var first := k.v.size()
		for j: int in rows + 2:
			for i: int in columns + 1:
				var u := float(i) / float(columns) * 2.0 - 1.0
				var t := minf(float(j) / float(rows), 1.0)
				var z := lerpf(-deep * 0.5 - 0.03, deep * 0.5 + 0.37, t)
				var y := lerpf(2.375, 1.985, t) - 0.055 * (1.0 - u * u) * sin(PI * t)
				if j == rows + 1:
					y -= 0.17 + 0.012 * sin(u * 9.0 + float(variant))
					z += 0.015 * sin(u * 6.0)
				var normal := Vector3(-u * 0.06, 0.97, 0.22).normalized() if j <= rows else Vector3(0, 0.1, 1.0).normalized()
				k.vertex(Vector3(u * (wide * 0.5 + 0.05), y + 0.003 * way, z), normal * way)
		for j: int in rows + 1:
			for i: int in columns:
				var a := first + j * (columns + 1) + i
				k.face(a, a + 1, a + columns + 1)
				k.face(a + 1, a + columns + 2, a + columns + 1)
	k.paint(Color(0.42, 0.33, 0.22), Kit.WOOD)
	k.box(Vector3(0, 0.76, 0.15), Vector3(wide - 0.15, 0.03, 0.85), 0.006)
	k.box(Vector3(0, 0.42, -0.45), Vector3(wide - 0.15, 0.025, 0.40), 0.006)
	k.paint(GALV, Kit.STEEL)
	for x: float in [-0.95, 0.95]:
		for s: float in [-1.0, 1.0]: k.rod(Vector3(x, 0, 0.15 + s * 0.36), Vector3(x, 0.75, 0.15 - s * 0.28), 0.014, 6)
	# Trays, half of them emptied.
	for i: int in 4:
		if dice.randf() < 0.2: continue
		var at := Vector3(-0.84 + 0.56 * float(i), 0.775, 0.15 + dice.randf_range(-0.08, 0.08))
		k.paint([Color(0.17, 0.26, 0.40), Color(0.46, 0.36, 0.22), Color(0.24, 0.33, 0.24)][dice.randi() % 3], Kit.PLASTIC)
		for s: float in [-1.0, 1.0]:
			k.box(at + Vector3(s * 0.235, 0.055, 0), Vector3(0.014, 0.11, 0.36), 0.004)
			k.box(at + Vector3(0, 0.055, s * 0.175), Vector3(0.48, 0.11, 0.014), 0.004)
		k.box(at + Vector3(0, 0.006, 0), Vector3(0.47, 0.01, 0.35))
		if dice.randf() < 0.35: continue
		var fruit: Color = [Color(0.48, 0.24, 0.07), Color(0.40, 0.11, 0.08), Color(0.36, 0.37, 0.18), Color(0.46, 0.40, 0.28)][dice.randi() % 4]
		for n: int in dice.randi_range(5, 14):
			k.paint(fruit.darkened(dice.randf() * 0.3), Kit.TERRACOTTA)
			var r := dice.randf_range(0.032, 0.042)
			k.lathe(Transform3D(Basis(Vector3.RIGHT, dice.randf()), at + Vector3(dice.randf_range(-0.19, 0.19), r + 0.012, dice.randf_range(-0.13, 0.13))), PackedVector2Array([Vector2(0, -r * 0.9), Vector2(r * 0.75, -r * 0.6), Vector2(r, 0), Vector2(r * 0.75, r * 0.6), Vector2(r * 0.2, r * 0.82), Vector2(0, r * 0.75)]), 7)
	return [[Vector3(0, 0.39, 0.1), Vector3(wide - 0.15, 0.78, 0.95), 0.0], [Vector3(0, 2.18, 0.15), Vector3(wide + 0.1, 0.10, deep + 0.4), 0.0]]


static func _chair(k: Kit, spot: Transform3D, tone: Color) -> void:
	var was := k.at
	k.at = was * spot
	k.paint(tone, Kit.ENAMEL)
	for x: float in [-0.19, 0.19]:
		k.pipe(PackedVector3Array([Vector3(x, 0, 0.20), Vector3(x, 0.44, 0.17)]), 0.010, 6)
		k.pipe(PackedVector3Array([Vector3(x, 0, -0.22), Vector3(x, 0.45, -0.17), Vector3(x * 0.95, 0.82, -0.23)]), 0.010, 6)
	k.pipe(PackedVector3Array([Vector3(-0.18, 0.80, -0.227), Vector3(0, 0.83, -0.25), Vector3(0.18, 0.80, -0.227)]), 0.010, 6)
	k.paint(Color(0.36, 0.26, 0.17), Kit.WOOD)
	for z: float in [-0.13, -0.045, 0.04, 0.125]: k.box(Vector3(0, 0.455, z), Vector3(0.40, 0.016, 0.07), 0.005)
	for y: float in [0.62, 0.72]: k.box(Vector3(0, y, -0.205 - (y - 0.62) * 0.2), Vector3(0.36, 0.06, 0.012), 0.004)
	k.at = was


## A cafe's table outside: its chairs as they were left, one on its back, the parasol furled or
## open.
static func cafe_table(k: Kit, variant: int, dice: RandomNumberGenerator) -> Array:
	var metal := Color(0.12, 0.13, 0.13) if variant % 2 else Color(0.48, 0.49, 0.48)
	k.paint(metal, Kit.ENAMEL)
	k.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.21, 0), Vector2(0.21, 0.018), Vector2(0.05, 0.045), Vector2(0.025, 0.07), Vector2(0.025, 0.70)]), 16)
	k.paint(Color(0.50, 0.49, 0.46) if variant % 2 else Color(0.34, 0.24, 0.15), Kit.WOOD)
	k.lathe(Transform3D(Basis.IDENTITY, Vector3(0, 0.70, 0)), PackedVector2Array([Vector2(0, 0), Vector2(0.34, 0), Vector2(0.35, 0.012), Vector2(0.345, 0.026), Vector2(0, 0.027)]), 22)
	var from := dice.randf() * TAU
	for i: int in 2 + variant % 2:
		var turn := from + TAU * float(i) / 2.6
		var out := Vector3(sin(turn), 0, cos(turn))
		if i == 1 and variant % 3 == 0: _chair(k, Transform3D(Basis(Vector3.UP, turn + 0.6) * Basis(Vector3.RIGHT, -PI * 0.5), out * 0.95 + Vector3(0, 0.22, 0)), metal)
		else: _chair(k, Transform3D(Basis(Vector3.UP, turn + PI + dice.randf_range(-0.4, 0.4)), out * dice.randf_range(0.62, 0.80)), metal)
	k.paint(Color(0.66, 0.66, 0.63), Kit.ENAMEL)
	k.lathe(Transform3D(Basis.IDENTITY, Vector3(0.12, 0.727, 0.08)), PackedVector2Array([Vector2(0.065, 0.004), Vector2(0.07, 0.012), Vector2(0.03, 0.006), Vector2(0, 0.005)]), 12)
	k.lathe(Transform3D(Basis.IDENTITY, Vector3(0.12, 0.733, 0.08)), PackedVector2Array([Vector2(0.024, 0), Vector2(0.036, 0.055), Vector2(0.033, 0.055), Vector2(0.022, 0.01)]), 10)
	return [[Vector3(0, 0.364, 0), Vector3(0.6, 0.73, 0.6), 0.0]]


static func parasol(k: Kit, variant: int) -> Array:
	k.paint(CONCRETE, Kit.CONCRETE)
	k.box(Vector3(0, 0.04, 0), Vector3(0.46, 0.08, 0.46), 0.02)
	k.paint(Color(0.44, 0.35, 0.24), Kit.WOOD)
	k.rod(Vector3(0, 0.05, 0), Vector3(0, 2.45, 0), 0.019, 8)
	var tone: Color = [Color(0.56, 0.52, 0.43), Color(0.23, 0.29, 0.22), Color(0.42, 0.16, 0.12)][variant % 3]
	k.paint(tone, Kit.CLOTH)
	if variant % 2:
		k.lathe(Transform3D(Basis.IDENTITY, Vector3(0, 0.95, 0)), PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.10, 0.06), Vector2(0.085, 0.75), Vector2(0.05, 1.35), Vector2(0, 1.52)]), 8)
		return [[Vector3(0, 1.2, 0), Vector3(0.14, 2.4, 0.14), 0.0]]
	for way: float in [1.0, -1.0]:
		for i: int in 8:
			var a := TAU * float(i) / 8.0
			var b := TAU * float(i + 1) / 8.0
			var p := Vector3(cos(a) * 1.25, 1.98, sin(a) * 1.25)
			var q := Vector3(cos(b) * 1.25, 1.98, sin(b) * 1.25)
			var top := Vector3(0, 2.46, 0)
			var mid_p := p.lerp(top, 0.5) + Vector3(0, 0.05, 0)
			var mid_q := q.lerp(top, 0.5) + Vector3(0, 0.05, 0)
			var normal := ((p + q) * 0.25 + Vector3.UP * 1.0).normalized()
			if (normal * Vector3(1, 0, 1)).dot((p + q) * Vector3(1, 0, 1)) < 0.0: normal = Vector3(-normal.x, normal.y, -normal.z)
			k.quad(p, q, mid_q, mid_p, normal * way)
			var x := k.vertex(mid_p, normal * way)
			var y := k.vertex(mid_q, normal * way)
			var z := k.vertex(top, normal * way)
			k.face(x, y, z)
			k.quad(p, q, q + Vector3(0, -0.12, 0), p + Vector3(0, -0.12, 0), Vector3((p + q).x, 0, (p + q).z).normalized() * way)
	return [[Vector3(0, 1.0, 0), Vector3(0.14, 2.0, 0.14), 0.0]]


## Playground things in the plain steel of a small city park: swings, a slide, a rocking rider.
static func swings(k: Kit) -> Array:
	k.paint(Color(0.20, 0.34, 0.40), Kit.ENAMEL)
	k.rod(Vector3(-1.7, 2.2, 0), Vector3(1.7, 2.2, 0), 0.030, 8)
	for x: float in [-1.7, 1.7]:
		for z: float in [-0.75, 0.75]: k.rod(Vector3(x * 1.06, 0, z), Vector3(x, 2.2, 0), 0.027, 8)
		k.rod(Vector3(x * 1.035, 0.9, -0.44), Vector3(x * 1.035, 0.9, 0.44), 0.018, 6)
	for i: int in 2:
		var x := -0.75 + 1.5 * float(i)
		var sway := 0.10 if i == 0 else -0.05
		var turned := 0.0 if i == 0 else 0.25
		k.paint(STEEL, Kit.STEEL)
		for s: float in [-1.0, 1.0]: k.rod(Vector3(x + s * 0.23, 2.18, 0), Vector3(x + s * 0.22, 0.46, sway + s * turned * 0.2), 0.006, 4)
		k.paint(Color(0.10, 0.10, 0.105), Kit.RUBBER)
		k.box(Vector3(x, 0.445, sway), Vector3(0.46, 0.035, 0.19), 0.012, Basis(Vector3.UP, -turned))
	return [[Vector3(-1.75, 1.1, 0), Vector3(0.1, 2.2, 1.3), 0.0], [Vector3(1.75, 1.1, 0), Vector3(0.1, 2.2, 1.3), 0.0], [Vector3(0, 2.2, 0), Vector3(3.4, 0.07, 0.07), 0.0]]


static func slide(k: Kit) -> Array:
	var paint := Color(0.44, 0.33, 0.12)
	k.paint(paint, Kit.ENAMEL)
	for z: float in [-0.27, 0.27]:
		k.pipe(PackedVector3Array([Vector3(-1.55, 0, z), Vector3(-0.95, 1.5, z), Vector3(-0.95, 2.2, z), Vector3(-0.30, 2.2, z), Vector3(-0.28, 1.72, z)]), 0.020, 7)
		k.rod(Vector3(-0.30, 0, z), Vector3(-0.30, 1.5, z), 0.022, 7)
	for i: int in 5: k.rod(Vector3(-1.45 + 0.12 * float(i) * 0.83, 0.27 * (float(i) + 0.9), -0.27), Vector3(-1.45 + 0.12 * float(i) * 0.83, 0.27 * (float(i) + 0.9), 0.27), 0.015, 6)
	k.paint(STEEL, Kit.STEEL)
	k.box(Vector3(-0.62, 1.49, 0), Vector3(0.70, 0.03, 0.56), 0.006)
	# The chute: polished where it was slid on.
	var line: Array[Vector2] = [Vector2(-0.28, 1.50), Vector2(0.0, 1.40), Vector2(1.45, 0.42), Vector2(1.80, 0.28), Vector2(2.15, 0.26)]
	k.paint(Color(0.56, 0.57, 0.58), Kit.CHROME)
	for i: int in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var up := Vector3(a.y - b.y, b.x - a.x, 0).normalized()
		k.quad(Vector3(a.x, a.y, -0.24), Vector3(b.x, b.y, -0.24), Vector3(b.x, b.y, 0.24), Vector3(a.x, a.y, 0.24), up)
	k.paint(paint, Kit.ENAMEL)
	for i: int in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var up := Vector3(a.y - b.y, b.x - a.x, 0).normalized()
		k.quad(Vector3(a.x, a.y - 0.015, -0.24), Vector3(b.x, b.y - 0.015, -0.24), Vector3(b.x, b.y - 0.015, 0.24), Vector3(a.x, a.y - 0.015, 0.24), -up)
		for z: float in [-1.0, 1.0]:
			var p := Vector3(a.x, a.y - 0.02, 0.25 * z)
			var q := Vector3(b.x, b.y - 0.02, 0.25 * z)
			for way: float in [-1.0, 1.0]: k.quad(p, q, q + up * 0.16, p + up * 0.16, Vector3(0, 0, way))
	for z: float in [-0.2, 0.2]: k.rod(Vector3(1.75, 0, z), Vector3(1.75, 0.29, z), 0.018, 6)
	return [[Vector3(-0.62, 0.75, 0), Vector3(0.70, 1.5, 0.56), 0.0], [Vector3(0.35, 0.6, 0), Vector3(1.1, 1.2, 0.52), 0.0], [Vector3(1.4, 0.2, 0), Vector3(1.4, 0.4, 0.52), 0.0]]


static func rider(k: Kit, variant: int) -> Array:
	k.paint(Color(0.16, 0.16, 0.165), Kit.STEEL)
	var coil := PackedVector3Array()
	for i: int in 33: coil.append(Vector3(cos(float(i) * 0.785) * 0.075, 0.03 + 0.011 * float(i), sin(float(i) * 0.785) * 0.075))
	k.pipe(coil, 0.011, 5)
	k.paint([Color(0.42, 0.16, 0.12), Color(0.20, 0.33, 0.30)][variant % 2], Kit.ENAMEL)
	var side := Kit.rounded([Vector3(-0.42, 0.40, 0.08), Vector3(0.22, 0.40, 0.10), Vector3(0.42, 0.62, 0.10), Vector3(0.44, 0.86, 0.10), Vector3(0.22, 0.90, 0.08), Vector3(0.12, 0.66, 0.10), Vector3(-0.22, 0.64, 0.10), Vector3(-0.38, 0.80, 0.06), Vector3(-0.47, 0.72, 0.06)])
	k.plate(Transform3D.IDENTITY, side, 0.11, true)
	k.paint(Color(0.08, 0.08, 0.085), Kit.RUBBER)
	k.rod(Vector3(0.16, 0.78, -0.20), Vector3(0.16, 0.78, 0.20), 0.014, 6)
	k.rod(Vector3(0.05, 0.47, -0.19), Vector3(0.05, 0.47, 0.19), 0.014, 6)
	k.box(Vector3(-0.10, 0.665, 0), Vector3(0.28, 0.03, 0.20), 0.012)
	return [[Vector3(0, 0.45, 0), Vector3(0.85, 0.9, 0.22), 0.0]]


static func bench(k: Kit) -> Array:
	k.paint(Color(0.34, 0.25, 0.17), Kit.WOOD)
	for z: float in [-0.15, -0.03, 0.09, 0.21]: k.box(Vector3(0, 0.425, z), Vector3(1.6, 0.036, 0.10), 0.009)
	for y: float in [0.60, 0.74]: k.box(Vector3(0, y, -0.235 - (y - 0.6) * 0.22), Vector3(1.6, 0.10, 0.03), 0.009, Basis(Vector3.RIGHT, -0.2))
	k.paint(Color(0.15, 0.16, 0.16), Kit.STEEL)
	for x: float in [-0.62, 0.62]:
		k.pipe(PackedVector3Array([Vector3(x, 0, 0.20), Vector3(x, 0.39, 0.20), Vector3(x, 0.39, -0.19), Vector3(x, 0.80, -0.30)]), 0.018, 7)
		k.rod(Vector3(x, 0, -0.22), Vector3(x, 0.39, -0.16), 0.018, 7)
	return [[Vector3(0, 0.22, 0.02), Vector3(1.6, 0.45, 0.46), 0.0], [Vector3(0, 0.6, -0.25), Vector3(1.6, 0.42, 0.10), 0.0]]


## A park's public toilet: a tiled block under a concrete roof, two doorways with screens, a
## high window, a basin outside, and the drain and vent that a toilet has.
static func toilet(k: Kit) -> Array:
	var wide := 4.4
	var deep := 2.6
	var high := 2.55
	var tile := Color(0.50, 0.50, 0.47)
	k.paint(CONCRETE.darkened(0.1), Kit.CONCRETE)
	k.box(Vector3(0, 0.04, 0), Vector3(wide + 0.3, 0.10, deep + 0.3), 0.012)
	k.paint(tile, Kit.CONCRETE)
	# Back, sides, the piers of the front and the wall between the two halves.
	k.box(Vector3(0, high * 0.5, -deep * 0.5 + 0.07), Vector3(wide, high, 0.14))
	for s: float in [-1.0, 1.0]: k.box(Vector3(s * (wide * 0.5 - 0.07), high * 0.5, 0), Vector3(0.14, high, deep))
	k.box(Vector3(0, high * 0.5, 0), Vector3(0.14, high, deep))
	for piece: Array in [[-2.06, -1.75], [-0.85, 0.85], [1.75, 2.06]]: k.box(Vector3((float(piece[0]) + float(piece[1])) * 0.5, high * 0.5, deep * 0.5 - 0.07), Vector3(float(piece[1]) - float(piece[0]), high, 0.14))
	for s: float in [-1.0, 1.0]: k.box(Vector3(s * 1.3, 2.30, deep * 0.5 - 0.07), Vector3(0.90, 0.5, 0.14))
	# Inside: the dark of it, a partition.
	k.paint(Color(0.16, 0.165, 0.16), Kit.MATTE)
	for s: float in [-1.0, 1.0]: k.box(Vector3(s * 1.15, high * 0.5 - 0.1, -0.25), Vector3(1.95, high - 0.3, 0.04))
	k.paint(Color(0.43, 0.425, 0.40), Kit.CONCRETE)
	k.box(Vector3(0, high + 0.09, 0.10), Vector3(wide + 0.7, 0.18, deep + 0.8), 0.03)
	k.paint(Color(0.34, 0.37, 0.36), Kit.DARK_GLASS)
	for s: float in [-1.0, 1.0]: k.box(Vector3(s * (wide * 0.5 + 0.004), 2.08, 0), Vector3(0.02, 0.40, 1.5))
	for s: float in [-1.0, 1.0]:
		k.paint(Color(0.14, 0.22, 0.34) if s < 0.0 else Color(0.44, 0.13, 0.12), Kit.ENAMEL)
		k.box(Vector3(s * 0.55, 1.72, deep * 0.5 + 0.006), Vector3(0.26, 0.26, 0.012), 0.003)
		k.paint(Color(0.82, 0.82, 0.79), Kit.ENAMEL)
		k.words("男" if s < 0.0 else "女", Transform3D(Basis.IDENTITY, Vector3(s * 0.55, 1.72, deep * 0.5 + 0.0135)), 0.18, 0.18, 7.0)
	# The basin between the doors, its tap, its waste into the ground; the vent up the side.
	k.paint(Color(0.62, 0.62, 0.59), Kit.ENAMEL)
	k.box(Vector3(0, 0.80, deep * 0.5 + 0.17), Vector3(0.50, 0.20, 0.34), 0.05)
	k.paint(Color(0.06, 0.06, 0.06), Kit.MATTE)
	k.box(Vector3(0, 0.903, deep * 0.5 + 0.17), Vector3(0.34, 0.002, 0.2))
	k.paint(STEEL, Kit.CHROME)
	k.pipe(PackedVector3Array([Vector3(0, 1.08, deep * 0.5), Vector3(0, 1.08, deep * 0.5 + 0.10), Vector3(0, 1.02, deep * 0.5 + 0.13)]), 0.012, 6)
	k.paint(Color(0.50, 0.50, 0.48), Kit.PLASTIC)
	k.rod(Vector3(0, 0.0, deep * 0.5 + 0.10), Vector3(0, 0.72, deep * 0.5 + 0.10), 0.022, 7)
	k.pipe(PackedVector3Array([Vector3(wide * 0.5 + 0.06, 0.0, -0.9), Vector3(wide * 0.5 + 0.06, 2.9, -0.9)]), 0.045, 8)
	return [[Vector3(0, high * 0.5, -0.14), Vector3(wide, high, deep - 0.28), 0.0], [Vector3(0, high + 0.09, 0.10), Vector3(wide + 0.7, 0.18, deep + 0.8), 0.0], [Vector3(0, 0.6, deep * 0.5 + 0.17), Vector3(0.5, 0.6, 0.34), 0.0], [Vector3(0, high * 0.5, deep * 0.5 - 0.1), Vector3(1.7, high, 0.2), 0.0]]


# ---- what hangs on a pole -----------------------------------------------------------------

const POLE_HIGH := 11.0
const POLE_R0 := 0.15
const POLE_R1 := 0.095

static func pole_radius(y: float) -> float: return lerpf(POLE_R0, POLE_R1, clampf(y / POLE_HIGH, 0.0, 1.0))


static func _band(k: Kit, y: float, high := 0.04) -> void:
	k.lathe(Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), PackedVector2Array([Vector2(pole_radius(y), -high * 0.5), Vector2(pole_radius(y) + 0.008, -high * 0.5), Vector2(pole_radius(y) + 0.008, high * 0.5), Vector2(pole_radius(y), high * 0.5)]), 14)


## The hardware of one pole, in its own frame: the pole's foot at the origin, x along the street,
## z out towards the road. Which of it a pole has depends on `number`: a transformer on some,
## a joint box on others. Returns where the cables it carries are tied, in the same frame.
static func pole_kit(k: Kit, number: int, dice: RandomNumberGenerator) -> Dictionary:
	var cans := [1, 0, 2, 0, 1, 0, 0, 1][number % 8] as int
	var ties := {"low": [], "comms": [], "cans": cans}
	# Steps: bolts up either side, from higher than a child reaches.
	k.paint(Color(0.36, 0.37, 0.38), Kit.STEEL)
	var y := 2.1
	var side := 1.0
	while y < 9.2:
		var r := pole_radius(y)
		k.rod(Vector3(0, y, -side * r), Vector3(0, y, -side * (r + 0.14)) + Vector3(0, 0.0, 0), 0.008, 5)
		y += 0.45
		side = -side
	# The low-voltage line: three spools on a bracket.
	k.paint(Color(0.50, 0.51, 0.52), Kit.STEEL)
	for yy: float in [8.95, 8.35]: _band(k, yy)
	k.box(Vector3(0, 8.65, pole_radius(8.65) + 0.075), Vector3(0.05, 0.78, 0.012))
	for i: int in 3:
		var seat := Vector3(0, 8.93 - 0.28 * float(i), pole_radius(8.65) + 0.10)
		k.paint(Color(0.50, 0.51, 0.52), Kit.STEEL)
		for s: float in [-1.0, 1.0]: k.box(seat + Vector3(0, s * 0.052, -0.01), Vector3(0.035, 0.008, 0.10))
		k.paint(Color(0.66, 0.65, 0.61), Kit.ENAMEL)
		k.lathe(Transform3D(Basis.IDENTITY, seat + Vector3(0, -0.045, 0)), PackedVector2Array([Vector2(0.035, 0), Vector2(0.038, 0.02), Vector2(0.022, 0.045), Vector2(0.038, 0.07), Vector2(0.035, 0.09)]), 9)
		(ties.low as Array).append(seat + Vector3(0, 0, 0.03))
	# Telephone and fibre, lower: two clamps on the road side, one on the plots' side.
	k.paint(Color(0.42, 0.43, 0.44), Kit.STEEL)
	for at: Array in [[6.55, 1.0], [6.20, 1.0], [6.38, -1.0]]:
		_band(k, at[0], 0.035)
		var tie := Vector3(0, at[0], float(at[1]) * (pole_radius(at[0]) + 0.10))
		k.box(tie - Vector3(0, 0, float(at[1]) * 0.05), Vector3(0.04, 0.05, 0.11), 0.006)
		(ties.comms as Array).append(tie)
	# The transformers, each on its own two arms, on the plots' side.
	for i: int in cans:
		var off := Vector3(0, 7.62, -(pole_radius(7.6) + 0.33)) if cans == 1 else Vector3(-0.34 if i == 0 else 0.34, 7.62, -(pole_radius(7.6) + 0.22))
		k.paint(Color(0.45, 0.46, 0.47), Kit.STEEL)
		for yy: float in [-0.26, 0.28]:
			_band(k, 7.62 + yy, 0.05)
			k.box(Vector3(off.x * 0.5, 7.62 + yy, off.z * 0.5), Vector3(0.055, 0.055, off.length() if cans == 1 else 0.48), 0.006, Basis(Vector3.UP, atan2(off.x, off.z)))
		k.paint(Color(0.46, 0.49, 0.49), Kit.ENAMEL)
		k.lathe(Transform3D(Basis.IDENTITY, off + Vector3(0, -0.42, 0)), PackedVector2Array([Vector2(0, 0), Vector2(0.215, 0), Vector2(0.235, 0.03), Vector2(0.235, 0.70), Vector2(0.252, 0.70), Vector2(0.252, 0.735), Vector2(0.20, 0.79), Vector2(0.0, 0.82)]), 18)
		k.box(off + Vector3(0, -0.10, -0.238), Vector3(0.16, 0.20, 0.012), 0.004)
		for s: float in [-0.10, 0.10]:
			var root := off + Vector3(s, 0.36, 0.04)
			k.paint(Color(0.36, 0.24, 0.17), Kit.ENAMEL)
			k.lathe(Transform3D(Basis(Vector3.BACK, -s * 1.6), root), PackedVector2Array([Vector2(0.035, 0), Vector2(0.045, 0.02), Vector2(0.028, 0.05), Vector2(0.042, 0.07), Vector2(0.026, 0.10), Vector2(0.036, 0.12), Vector2(0.014, 0.17), Vector2(0, 0.175)]), 9)
			# Its lead, up to the line on the arm above.
			k.paint(Color(0.05, 0.05, 0.055), Kit.RUBBER)
			k.pipe(PackedVector3Array([root + Vector3(s * 0.26, 0.165, 0), root + Vector3(s * 1.2, 0.75, 0.10), Vector3(s * 1.5, 9.5, -0.12 - absf(s)), Vector3(0.12 + s * 0.3, 10.42, s * 6.5)]), 0.007, 4)
		# And out of its side to the low line.
		for m: int in 2: k.pipe(PackedVector3Array([off + Vector3(0.2 * (1.0 if m == 0 else -1.0), 0.20, 0.12), off + Vector3(0.34 * (1.0 if m == 0 else -1.0), 0.45, 0.26), Vector3(0.20 * (1.0 if m == 0 else -1.0), 8.42, 0.05), Vector3(0.0, 8.40 + 0.26 * float(m), pole_radius(8.4) + 0.12)]), 0.009, 5)
	# Cable guards and the conduit up the down-traffic side, strapped, into a joint box.
	k.paint(Color(0.48, 0.49, 0.49), Kit.PLASTIC)
	var tall := [6.05, 3.4, 6.05, 2.6][number % 4] as float
	var foot := Vector3(-(POLE_R0 + 0.028), 0, -0.02)
	var lean := (POLE_R0 - POLE_R1) / POLE_HIGH
	k.pipe(PackedVector3Array([foot, foot + Vector3(lean * tall, tall, 0)]), 0.024, 7)
	if number % 3 != 1:
		k.paint(Color(0.14, 0.14, 0.145), Kit.PLASTIC)
		k.pipe(PackedVector3Array([foot + Vector3(0.012, 0, -0.055), foot + Vector3(0.012 + lean * 6.2, 6.2, -0.05)]), 0.014, 6)
	k.paint(Color(0.50, 0.51, 0.52), Kit.STEEL)
	var strap := 0.75
	while strap < tall - 0.2:
		_band(k, strap, 0.018)
		k.box(foot + Vector3(lean * strap - 0.004, strap, -0.02), Vector3(0.058, 0.018, 0.12), 0.004)
		strap += 1.25 + 0.1 * float(number % 3)
	if number % 2 == 0:
		k.paint(Color(0.50, 0.51, 0.48), Kit.ENAMEL)
		k.box(Vector3(0, 3.05, -(pole_radius(3.0) + 0.095)), Vector3(0.30, 0.42, 0.17), 0.012)
		k.paint(Color(0.14, 0.14, 0.145), Kit.PLASTIC)
		k.pipe(PackedVector3Array([Vector3(0.07, 2.84, -(pole_radius(3.0) + 0.09)), Vector3(0.07, 2.70, -(pole_radius(3.0) + 0.06)), Vector3(0.0, 2.60, -(pole_radius(2.6) + 0.015)), Vector3(0.0, 0.0, -(POLE_R0 + 0.015))]), 0.013, 6)
		k.pipe(PackedVector3Array([Vector3(-0.06, 3.26, -(pole_radius(3.0) + 0.09)), Vector3(-0.06, 3.42, -(pole_radius(3.4) + 0.03)), Vector3(-0.03, 6.30, -(pole_radius(6.3) + 0.02))]), 0.010, 5)
	# The pole's number, and what is left of a notice.
	k.paint(Color(0.66, 0.67, 0.65), Kit.ENAMEL)
	k.box(Vector3(0, 2.25, pole_radius(2.2) + 0.004), Vector3(0.10, 0.22, 0.004))
	k.paint(Color(0.12, 0.16, 0.24), Kit.ENAMEL)
	k.words("%d\n%s" % [20 + number % 70, ["東", "西", "北", "支"][number % 4]], Transform3D(Basis.IDENTITY, Vector3(0, 2.25, pole_radius(2.2) + 0.0065)), 0.075, 0.17, 10.0)
	if dice.randf() < 0.4:
		k.paint(Color(0.66, 0.65, 0.61), Kit.PRINT)
		k.panel(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.04), Vector3(sin(0.5), 0, cos(0.5)) * (pole_radius(1.6) + 0.012) + Vector3(0, 1.62, 0)), 0.14, 0.19, Rect2(364, 1032, 192, 256) if number % 2 else Rect2(943, 1032, 187, 256))
	return ties


## A cable hung between two ties: lowest in the middle, as its weight makes it. `bound` winds a
## thinner one along it, as a lashed telephone bundle has.
static func cable(k: Kit, a: Vector3, b: Vector3, sag: float, radius: float, steps := 7, sides := 4) -> void:
	var line := PackedVector3Array()
	for i: int in steps + 1:
		var t := float(i) / float(steps)
		line.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	k.pipe(line, radius, sides, false, false)


## A black joint sleeve on a bundle, and a coil of spare fibre hung under it.
static func joint(k: Kit, at: Vector3, along: Vector3, coil: bool) -> void:
	var turn := Kit.standing(along.normalized())
	k.paint(Color(0.055, 0.056, 0.06), Kit.PLASTIC)
	k.lathe(Transform3D(turn, at - along.normalized() * 0.26), PackedVector2Array([Vector2(0.02, 0), Vector2(0.065, 0.06), Vector2(0.07, 0.10), Vector2(0.07, 0.42), Vector2(0.065, 0.46), Vector2(0.02, 0.52)]), 10)
	if not coil: return
	var flat := Vector3(along.x, 0, along.z).normalized()
	var ring := PackedVector3Array()
	for i: int in 27:
		var t := TAU * float(i) / 12.0
		ring.append(at + flat * (0.62 + cos(t) * 0.16) + Vector3(0, -0.20 + sin(t) * 0.19, 0) + flat.cross(Vector3.UP) * 0.004 * float(i % 5))
	k.pipe(ring, 0.008, 4, false, false)


# ---- night, works, wrecks (2026-12-16) ----------------------------------------------------

const AMBER := Color(1.0, 0.60, 0.10)

## A battery flasher clamped to a rail or a cone: a black body and an amber dome facing +z.
## `phase` (0 to 1) is when in the beat it flashes; it rides in the lens's UV for the shader.
static func works_lamp(k: Kit, spot: Transform3D, phase: float) -> void:
	var was := k.at
	k.at = was * spot
	k.paint(Color(0.07, 0.07, 0.075), Kit.PLASTIC)
	k.box(Vector3(0, 0.085, -0.01), Vector3(0.15, 0.17, 0.075), 0.012)
	k.box(Vector3(0, -0.012, -0.03), Vector3(0.05, 0.04, 0.05), 0.006)
	k.paint(AMBER, Kit.BLINK)
	k.print_cell = Rect2(phase * Kit.PRINTS, 0, 0, 0)
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.09, 0.027)), PackedVector2Array([Vector2(0.062, 0), Vector2(0.060, 0.012), Vector2(0.045, 0.028), Vector2(0.0, 0.034)]), 12)
	k.print_cell = Rect2()
	k.at = was


## A light box on a bracket out from a wall, lettered down both faces: the tobacco or drinks sign
## a shop hangs above its awning. The wall is z 0, the box stands out along +z, its faces look
## along x. `face` is the lit panel's colour, `ink` the letters'. Returns its solid (none: it is
## above a reaching hand).
static func light_box(k: Kit, text: String, face: Color, ink: Color, high: float) -> void:
	var out := 0.48
	var deep := 0.16
	var from := 0.10
	k.paint(Color(0.30, 0.31, 0.32), Kit.STEEL)
	for y: float in [high * 0.5 - 0.08, -high * 0.5 + 0.08]:
		k.box(Vector3(0, y, from * 0.5), Vector3(0.05, 0.04, from + 0.02), 0.004)
	k.box(Vector3(0, 0, 0.012), Vector3(0.09, high * 0.8, 0.024), 0.004)
	k.paint(Color(0.82, 0.82, 0.80), Kit.ENAMEL)
	k.box(Vector3(0, 0, from + out * 0.5), Vector3(deep, high, out), 0.018)
	var letters := ""
	for i: int in text.length():
		letters += text[i] + ("\n" if i < text.length() - 1 else "")
	for side: float in [1.0, -1.0]:
		var spot := Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * (deep * 0.5 + 0.003), 0, from + out * 0.5))
		k.paint(face, Kit.LIT)
		var x := side * (deep * 0.5 + 0.002)
		var y := high * 0.5 - 0.035
		k.quad(Vector3(x, -y, from + 0.035), Vector3(x, -y, from + out - 0.035), Vector3(x, y, from + out - 0.035), Vector3(x, y, from + 0.035), Vector3(side, 0, 0))
		k.paint(ink, Kit.LIT)
		k.words(letters, spot * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.004)), out - 0.14, high - 0.16, 6.0)


## Police tape strung through `points`, sagging between them and turned a little in the wind:
## a 7 cm ribbon seen from both sides.
static func tape(k: Kit, points: Array, dice: RandomNumberGenerator) -> void:
	var tone := Color(0.78, 0.66, 0.10)
	for i: int in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var long := a.distance_to(b)
		if long < 0.2: continue
		var steps := clampi(ceili(long / 0.5), 3, 12)
		var along := (b - a) / long
		var side := along.cross(Vector3.UP).normalized()
		var sag := 0.03 + 0.012 * long
		var twist := dice.randf_range(-0.6, 0.6)
		var row: Array = []
		for s: int in steps + 1:
			var t := float(s) / float(steps)
			var p := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t) + side * sin(t * PI) * 0.05 * twist
			var turn := twist * sin(t * PI)
			var up := Vector3.UP.rotated(along, turn)
			row.append([p + up * 0.035, p - up * 0.035, up.cross(along).normalized()])
		k.paint(tone, Kit.PLASTIC)
		for s: int in steps:
			for way: float in [1.0, -1.0]:
				var n0: Vector3 = row[s][2] * way
				var n1: Vector3 = row[s + 1][2] * way
				var i0 := k.vertex(row[s][0], n0)
				var i1 := k.vertex(row[s][1], n0)
				var i2 := k.vertex(row[s + 1][1], n1)
				var i3 := k.vertex(row[s + 1][0], n1)
				k.face(i0, i1, i2)
				k.face(i0, i2, i3)
		# The words on it, where a stretch is long enough to read them.
		if long > 1.6:
			var mid := a.lerp(b, 0.5) + Vector3.DOWN * sag
			var n: Vector3 = row[int(steps * 0.5)][2]
			k.paint(Color(0.05, 0.05, 0.05), Kit.PLASTIC)
			for way: float in [1.0, -1.0]:
				var face_out := n * way
				var x := Vector3.UP.cross(face_out).normalized()
				k.words("立入禁止", Transform3D(Basis(x, Vector3.UP, face_out), mid + face_out * 0.002), 0.34, 0.05, 8.0)


## What a crash leaves on the road: glass from a lamp and a screen, broken trim, a mirror's cap,
## thrown forward in a fan from where the cars met (+z).
static func shards(k: Kit, dice: RandomNumberGenerator) -> void:
	var tones: Array = [[Color(0.30, 0.33, 0.33), Kit.DARK_GLASS], [Color(0.55, 0.56, 0.56), Kit.DARK_GLASS], [Color(0.34, 0.02, 0.02), Kit.LENS], [Color(0.06, 0.06, 0.065), Kit.PLASTIC], [Color(0.62, 0.30, 0.05), Kit.LENS]]
	for i: int in 70:
		var r := pow(dice.randf(), 0.7) * 2.6
		var a := dice.randf_range(-1.1, 1.1)
		var at := Vector3(sin(a) * r * 0.8, 0.004 + dice.randf() * 0.004, cos(a) * r - 0.3)
		var pick: Array = tones[0 if i < 34 else (1 if i < 48 else 2 + i % 3)]
		k.paint(pick[0], pick[1])
		var size := dice.randf_range(0.012, 0.05) * (2.2 if i >= 60 else 1.0)
		var turn := dice.randf() * TAU
		var p0 := at + Vector3(cos(turn), 0, sin(turn)) * size
		var p1 := at + Vector3(cos(turn + 2.2), 0, sin(turn + 2.2)) * size * dice.randf_range(0.5, 1.0)
		var p2 := at + Vector3(cos(turn + 4.0), 0, sin(turn + 4.0)) * size * dice.randf_range(0.4, 1.0)
		k.face(k.vertex(p0, Vector3.UP), k.vertex(p1, Vector3.UP), k.vertex(p2, Vector3.UP))
	# A bumper corner that came away, on its back.
	k.paint(Color(0.12, 0.12, 0.13), Kit.PLASTIC)
	var piece := Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(dice.randf_range(-0.8, 0.8), 0.03, dice.randf_range(0.6, 1.6)))
	k.plate(piece, PackedVector2Array([Vector2(-0.30, -0.06), Vector2(0.28, -0.07), Vector2(0.34, 0.02), Vector2(0.22, 0.08), Vector2(-0.26, 0.06)]), 0.03, true)


## Road works in a lane, set out along x on y 0 (the road), the kerb side at z under 0: the cut
## patched with two steel road plates, the spoil heaped at one end, barriers at both ends with
## their flashers, cones down the traffic side, the works board. `long` is its length.
## Returns the solids.
static func road_works(k: Kit, long: float, dice: RandomNumberGenerator) -> Array:
	var solids: Array = []
	var wide := 2.2
	# The cut, filled with fresh dark asphalt, and the plates over the open part of it.
	k.paint(Color(0.11, 0.11, 0.115), Kit.CONCRETE)
	k.box(Vector3(0, 0.006, 0), Vector3(long - 1.2, 0.012, wide - 0.5))
	# (Worn steel, dull grey; the rust of a plate is at its lifting holes, not across its face.)
	k.paint(Color(0.25, 0.255, 0.25), Kit.MATTE)
	var plate_x := -long * 0.5 + 1.4
	for p: int in 2:
		var c := Vector3(plate_x + 0.76 + float(p) * 1.53, 0.0145, dice.randf_range(-0.05, 0.05))
		k.box(c, Vector3(1.50, 0.025, 1.95), 0.004, Basis(Vector3.UP, dice.randf_range(-0.02, 0.02)))
	# The spoil, beyond the plates.
	var heap := Vector3(long * 0.5 - 1.9, 0.0, -0.1)
	# (Dug earth slumps low and wide, with clods rolled off its foot; one round lump reads as a rock.)
	for m: int in 6:
		var big := m < 2
		var size := Vector3(dice.randf_range(1.1, 1.5), dice.randf_range(0.28, 0.4), dice.randf_range(0.8, 1.1)) if big else Vector3.ONE * dice.randf_range(0.14, 0.26) * Vector3(1.2, 0.6, 1.0)
		var off := Vector3(dice.randf_range(-0.35, 0.35), -size.y * 0.3, dice.randf_range(-0.25, 0.25)) if big else Vector3(dice.randf_range(-0.9, 0.9), -size.y * 0.35, dice.randf_range(-0.7, 0.7))
		Props._lump(k, heap + off, size, Color(0.25, 0.21, 0.16).lerp(Color(0.31, 0.27, 0.21), dice.randf()), dice, false)
	for m: int in 3:
		k.paint(Color(0.35, 0.36, 0.37), Kit.CONCRETE)
		k.box(heap + Vector3(dice.randf_range(-0.9, 0.9), 0.04, dice.randf_range(-0.6, 0.6)), Vector3(dice.randf_range(0.10, 0.22), 0.06, dice.randf_range(0.08, 0.18)), 0.01, Basis(Vector3.UP, dice.randf() * TAU))
	solids.append([heap + Vector3(0, 0.2, 0), Vector3(1.2, 0.4, 1.0), 0.0])
	# Barriers across both ends, each with a flasher on its rail.
	var board := Props.make("barrier", 0)
	for end: float in [-1.0, 1.0]:
		var at := Vector3(end * long * 0.5, 0, 0.1)
		var spot := Transform3D(Basis(Vector3.UP, PI * 0.5 * end), at)
		k.stamp(board, spot)
		solids.append([at + Vector3(0, 0.42, 0), Vector3(0.5, 0.85, 1.3), 0.0])
		works_lamp(k, spot * Transform3D(Basis.IDENTITY, Vector3(0.45 * end, 0.85, 0.0)), dice.randf())
	# Cones down the traffic side, a flasher on every other one.
	var cone := Props.make("cone", 0)
	var n := maxi(2, floori(long / 1.9))
	for i: int in n + 1:
		var x := lerpf(-long * 0.5 + 0.7, long * 0.5 - 0.7, float(i) / float(n))
		var at := Vector3(x + dice.randf_range(-0.1, 0.1), 0, wide * 0.5 + dice.randf_range(-0.06, 0.06))
		k.stamp(cone, Transform3D(Basis(Vector3.UP, dice.randf() * TAU), at))
		solids.append([at + Vector3(0, 0.35, 0), Vector3(0.3, 0.7, 0.3), 0.0])
		if i % 2 == 1: works_lamp(k, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.66, 0.02)), dice.randf())
		# (The bar from one cone's head to the next, the plain yellow kind.)
		if i < n:
			var nx := lerpf(-long * 0.5 + 0.7, long * 0.5 - 0.7, float(i + 1) / float(n))
			k.paint(Color(0.72, 0.60, 0.08), Kit.PLASTIC)
			k.rod(Vector3(x, 0.62, wide * 0.5), Vector3(nx, 0.62, wide * 0.5), 0.022, 6)
	# The works board at the near end: a steel frame, its notice lettered on.
	var sign_at := Vector3(-long * 0.5 - 1.1, 0, -0.2)
	k.paint(Color(0.55, 0.56, 0.57), Kit.STEEL)
	for x: float in [-0.36, 0.36]:
		k.rod(sign_at + Vector3(x, 0, 0.18), sign_at + Vector3(x, 1.45, 0.0), 0.014, 6)
		k.rod(sign_at + Vector3(x, 0, -0.18), sign_at + Vector3(x, 1.45, 0.0), 0.014, 6)
	var face := Transform3D(Basis(Vector3.UP, -PI * 0.5), sign_at + Vector3(0, 1.0, 0))
	k.paint(Color(0.80, 0.80, 0.78), Kit.ENAMEL)
	k.box(face.origin, Vector3(0.03, 0.82, 0.62), 0.004)
	k.paint(Color(0.10, 0.20, 0.50), Kit.ENAMEL)
	k.box(face.origin + Vector3(-0.017, 0.31, 0), Vector3(0.002, 0.16, 0.60))
	k.paint(Color(0.92, 0.92, 0.90), Kit.ENAMEL)
	k.words("工事中", face * Transform3D(Basis.IDENTITY, Vector3(0, 0.31, 0.019)), 0.48, 0.12, 6.0)
	k.paint(Color(0.10, 0.10, 0.10), Kit.ENAMEL)
	k.words("水道管\n入替工事", face * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.017)), 0.50, 0.30, 6.0)
	k.paint(Color(0.55, 0.10, 0.08), Kit.ENAMEL)
	k.words("ご迷惑をおかけします", face * Transform3D(Basis.IDENTITY, Vector3(0, -0.28, 0.017)), 0.54, 0.06, 8.0)
	works_lamp(k, face * Transform3D(Basis(Vector3.UP, 0.0), Vector3(0, 0.47, 0.0)), dice.randf())
	solids.append([sign_at + Vector3(0, 0.7, 0), Vector3(0.45, 1.4, 0.8), 0.0])
	return solids