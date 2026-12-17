extends RefCounted
## The made things of Map 1's open ground (map1_open_ground.gd): what stands on a car park, an
## empty lot, a square and a park. Cut with the street props' own kit (map1_prop_kit.gd), so they
## share its one material and a cell of them is one draw.
##
## A piece is cut on y 0 about the middle of its footprint, facing +z, and hands back what is solid
## of it as [middle, size, turn about y] boxes, as tall as it is drawn. The runs (fences, walls,
## hoarding, chains) are laid straight into a cell's kit in the cell's own space instead: they
## follow the ground post by post.
##
## Every shape is one a real thing has: no stripes, ribs or seams drawn on to stand for detail.

const Kit := preload("res://scripts/map1/map1_prop_kit.gd")

const GALV := Color(0.56, 0.57, 0.57)
const CONCRETE := Color(0.53, 0.52, 0.49)
const BLOCK := Color(0.57, 0.56, 0.52)
const DARK := Color(0.08, 0.08, 0.085)
const SOIL := Color(0.17, 0.14, 0.11)
const AZALEA: Array[Color] = [Color(0.20, 0.25, 0.13), Color(0.24, 0.28, 0.15), Color(0.18, 0.22, 0.13), Color(0.27, 0.29, 0.17)]


## A coin car park's pay machine: a cream steel cabinet on a concrete plinth under its own hood,
## the screen and the slots on its face.
static func pay_machine(k: Kit, dice: RandomNumberGenerator) -> Array:
	k.paint(CONCRETE, Kit.CONCRETE)
	k.box(Vector3(0, 0.05, 0), Vector3(0.72, 0.10, 0.56), 0.01)
	var body := Color(0.80, 0.79, 0.74).lerp(Color(0.70, 0.71, 0.70), dice.randf())
	k.paint(body, Kit.PAINT)
	k.box(Vector3(0, 0.75, 0), Vector3(0.56, 1.30, 0.40), 0.03)
	k.paint(Color(0.28, 0.30, 0.31), Kit.PAINT)
	k.box(Vector3(0, 1.43, 0.03), Vector3(0.64, 0.05, 0.50), 0.012)
	# The face: a dark moulded panel, the screen in it, the notes slot, the coin slot, the tray.
	k.paint(Color(0.13, 0.14, 0.15), Kit.PLASTIC)
	k.box(Vector3(0, 1.0, 0.205), Vector3(0.44, 0.52, 0.02), 0.01)
	k.paint(Color(0.42, 0.56, 0.50), Kit.LIT)
	k.box(Vector3(-0.06, 1.15, 0.217), Vector3(0.22, 0.13, 0.006))
	k.paint(Color(0.62, 0.64, 0.62), Kit.CHROME)
	k.box(Vector3(0.13, 1.16, 0.218), Vector3(0.07, 0.10, 0.01), 0.004)
	k.box(Vector3(0.0, 0.93, 0.218), Vector3(0.16, 0.022, 0.012))
	k.paint(Color(0.86, 0.52, 0.12), Kit.PLASTIC)
	for i: int in 3: k.box(Vector3(-0.12 + 0.07 * float(i), 0.84, 0.218), Vector3(0.045, 0.045, 0.012), 0.008)
	k.paint(DARK, Kit.PLASTIC)
	k.box(Vector3(0, 0.40, 0.205), Vector3(0.26, 0.10, 0.03), 0.01)
	# The name band across the top of the face, in the operator's blue.
	k.paint(Color(0.13, 0.25, 0.47), Kit.PAINT)
	k.box(Vector3(0, 1.335, 0.203), Vector3(0.52, 0.09, 0.006))
	k.paint(Color(0.94, 0.94, 0.90), Kit.PAINT)
	k.words("精算機", Transform3D(Basis.IDENTITY, Vector3(0, 1.335, 0.2075)), 0.30, 0.06, 7.0)
	return [[Vector3(0, 0.72, 0), Vector3(0.64, 1.45, 0.50), 0.0]]


## The car park's sign on its pole: the white P on blue, lit at night, and the tariff under it.
static func park_sign(k: Kit) -> Array:
	k.paint(GALV, Kit.STEEL)
	k.box(Vector3(0, 1.5, 0), Vector3(0.09, 3.0, 0.09), 0.012)
	k.paint(Color(0.10, 0.20, 0.42), Kit.ENAMEL)
	k.box(Vector3(0, 2.62, 0.075), Vector3(0.74, 0.74, 0.05), 0.02)
	k.paint(Color(0.93, 0.93, 0.90), Kit.LIT)
	for way: float in [1.0, -1.0]:
		k.words("P", Transform3D(Basis(Vector3.UP, 0.0 if way > 0.0 else PI), Vector3(0, 2.63, 0.075 + way * 0.0262)), 0.46, 0.56, 6.0)
	k.paint(Color(0.90, 0.89, 0.84), Kit.ENAMEL)
	k.box(Vector3(0, 2.08, 0.075), Vector3(0.74, 0.30, 0.03), 0.01)
	k.paint(Color(0.12, 0.12, 0.13), Kit.PAINT)
	k.words("30分 200円", Transform3D(Basis.IDENTITY, Vector3(0, 2.08, 0.0915)), 0.62, 0.15, 7.0)
	k.paint(Color(0.40, 0.42, 0.43), Kit.STEEL)
	for y: float in [2.18, 2.88]: k.box(Vector3(0, y, 0.04), Vector3(0.12, 0.05, 0.04))
	return [[Vector3(0, 1.5, 0), Vector3(0.1, 3.0, 0.1), 0.0]]


## A steel bollard with its domed cap, 78 cm.
static func bollard(k: Kit, stone: bool) -> Array:
	if stone:
		# Granite, sawn and its top rounded off.
		k.paint(Color(0.56, 0.55, 0.52), Kit.CONCRETE)
		k.box(Vector3(0, 0.30, 0), Vector3(0.25, 0.60, 0.25), 0.05)
		return [[Vector3(0, 0.3, 0), Vector3(0.25, 0.6, 0.25), 0.0]]
	k.paint(Color(0.30, 0.31, 0.32), Kit.PAINT)
	k.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0, 0), Vector2(0.062, 0), Vector2(0.060, 0.74), Vector2(0.052, 0.77), Vector2(0.030, 0.795), Vector2(0, 0.80)]), 10)
	k.paint(Color(0.66, 0.64, 0.55), Kit.PAINT)
	k.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0605, 0.62), Vector2(0.0605, 0.66)]), 10)
	return [[Vector3(0, 0.4, 0), Vector3(0.13, 0.8, 0.13), 0.0]]


## A concrete trough with azalea clipped in it: the bushes cut back as one mound, which never
## quite comes out level or square.
static func planter(k: Kit, long: float, dice: RandomNumberGenerator) -> Array:
	var deep := 0.72
	var high := 0.52
	k.paint(CONCRETE.lerp(Color(0.47, 0.46, 0.43), dice.randf()), Kit.CONCRETE)
	k.box(Vector3(0, high * 0.5, deep * 0.5 - 0.035), Vector3(long, high, 0.07), 0.012)
	k.box(Vector3(0, high * 0.5, -deep * 0.5 + 0.035), Vector3(long, high, 0.07), 0.012)
	k.box(Vector3(long * 0.5 - 0.035, high * 0.5, 0), Vector3(0.07, high, deep - 0.14), 0.012)
	k.box(Vector3(-long * 0.5 + 0.035, high * 0.5, 0), Vector3(0.07, high, deep - 0.14), 0.012)
	k.paint(SOIL, Kit.MATTE)
	k.box(Vector3(0, high - 0.06, 0), Vector3(long - 0.14, 0.02, deep - 0.14))
	shrub(k, Vector3(0, high - 0.07, 0), Vector2(long - 0.12, deep - 0.10), 0.42, dice)
	return [[Vector3(0, high * 0.5, 0), Vector3(long, high, deep), 0.0]]


## Azalea cut back into one mound: a cloud of rounded growths, the tallest towards the middle,
## each a slightly other green, with the new shoots the shears missed standing out of it.
static func shrub(k: Kit, foot: Vector3, size: Vector2, high: float, dice: RandomNumberGenerator) -> void:
	var base := AZALEA[dice.randi() % AZALEA.size()]
	# The body of the mound, which the growths only break the line of.
	k.paint(base * 0.82, Kit.LEAF)
	k.box(Vector3(foot.x, foot.y + high * 0.36, foot.z), Vector3(size.x - 0.06, high * 0.72, size.y - 0.06), minf(0.16, high * 0.34))
	var count := maxi(4, int(size.x * size.y * 8.0))
	var arc := PackedVector2Array()
	for s: int in 7:
		var a := -PI * 0.5 + PI * float(s) / 6.0
		arc.append(Vector2(cos(a), sin(a)))
	for i: int in count:
		var at := Vector2(dice.randf_range(-0.5, 0.5) * (size.x - 0.30), dice.randf_range(-0.5, 0.5) * (size.y - 0.28))
		var middle := 1.0 - clampf(maxf(absf(at.x) / (size.x * 0.5), absf(at.y) / (size.y * 0.5)), 0.0, 1.0)
		var r := dice.randf_range(0.20, 0.32)
		var lift := high * (0.62 + 0.3 * middle) - r * 0.35 + dice.randf_range(-0.03, 0.03)
		var profile := PackedVector2Array()
		for p: Vector2 in arc: profile.append(Vector2(p.x * r, p.y * r * 0.55))
		k.paint(base.lerp(AZALEA[dice.randi() % AZALEA.size()], 0.4) * dice.randf_range(0.86, 1.02), Kit.LEAF)
		var centre := foot + Vector3(at.x, maxf(lift, r * 0.3), at.y)
		k.lathe(Transform3D(Basis(Vector3.UP, dice.randf() * TAU), centre), profile, 6)
		for n: int in 3:
			var out := Vector3(dice.randfn(), absf(dice.randfn()) + 0.6, dice.randfn()).normalized()
			sprig(k, centre + out * r * Vector3(1, 0.55, 1), out, dice.randf_range(0.05, 0.09), base.lightened(0.10))


## A shoot standing out of a clipped bush: one leafy blade, seen from both sides.
static func sprig(k: Kit, at: Vector3, out: Vector3, long: float, colour: Color) -> void:
	k.paint(colour, Kit.LEAF)
	var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized() * long * 0.28
	var normal := side.cross(out).normalized()
	if normal.y < 0.0: normal = -normal
	var tip := at + out * long
	var a := k.vertex(at - out * 0.01, normal)
	var b := k.vertex(at + out * long * 0.5 + side, normal)
	var c := k.vertex(tip, normal)
	var d := k.vertex(at + out * long * 0.5 - side, normal)
	k.face(a, b, c)
	k.face(a, c, d)
	var n := k.idx.size()
	for p: int in [n - 6, n - 3]:
		for i: int in [0, 2, 1]: k.idx.append(k.idx[p + i])


## A dry fountain in a square: a round basin with a moulded rim, a column and a bowl, the water
## off and leaves lying in the bottom.
static func fountain(k: Kit, dice: RandomNumberGenerator) -> Array:
	var stone := Color(0.58, 0.57, 0.53).lerp(Color(0.50, 0.50, 0.48), dice.randf())
	k.paint(stone, Kit.CONCRETE)
	k.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.62, -0.05), Vector2(1.62, 0.40), Vector2(1.58, 0.46), Vector2(1.42, 0.46), Vector2(1.40, 0.40), Vector2(1.40, 0.14)]), 28)
	k.paint(stone * 0.62, Kit.CONCRETE)
	k.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.40, 0.14), Vector2(0.0, 0.14)]), 28)
	k.paint(stone, Kit.CONCRETE)
	k.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0, 0.14), Vector2(0.36, 0.14), Vector2(0.34, 0.30), Vector2(0.20, 0.42), Vector2(0.17, 1.05), Vector2(0.26, 1.12), Vector2(0.58, 1.20), Vector2(0.62, 1.27), Vector2(0.55, 1.29), Vector2(0.0, 1.22)]), 20)
	for i: int in 26:
		var a := dice.randf() * TAU
		var r := sqrt(dice.randf()) * 1.3
		var at := Vector3(cos(a) * r, 0.146, sin(a) * r)
		if r < 0.4: continue
		k.paint(Color(0.30, 0.20, 0.10).lerp(Color(0.42, 0.33, 0.16), dice.randf()), Kit.PAPER)
		var turn := Basis(Vector3.UP, dice.randf() * TAU)
		var long := dice.randf_range(0.04, 0.07)
		k.quad(at + turn * Vector3(-long * 0.4, 0, -long), at + turn * Vector3(long * 0.4, 0.004, -long * 0.2), at + turn * Vector3(0, 0.006, long), at + turn * Vector3(-long * 0.4, 0.003, 0.1 * long), Vector3.UP)
	var solids: Array = []
	for q: int in 4:
		var a := float(q) * PI * 0.5
		solids.append([Vector3(cos(a) * 1.51, 0.23, sin(a) * 1.51), Vector3(0.24, 0.46, 2.2), a])
	solids.append([Vector3(0, 0.7, 0), Vector3(0.4, 1.3, 0.4), 0.0])
	return solids


## A square's kiosk, shut: a little steel-clad booth under a flat roof, its shutter down, the
## name on the fascia, the air-con unit at the back.
static func kiosk(k: Kit, wide: float, deep: float, dice: RandomNumberGenerator) -> Array:
	var body: Color = [Color(0.82, 0.80, 0.74), Color(0.72, 0.74, 0.72), Color(0.78, 0.74, 0.66)][dice.randi() % 3]
	var trade: Array = [["宝くじ", Color(0.62, 0.17, 0.13)], ["たばこ", Color(0.20, 0.32, 0.30)], ["売店", Color(0.18, 0.26, 0.42)], ["花", Color(0.30, 0.38, 0.22)], ["鍵・靴修理", Color(0.36, 0.28, 0.20)]][dice.randi() % 5]
	k.paint(CONCRETE, Kit.CONCRETE)
	k.box(Vector3(0, 0.06, 0), Vector3(wide + 0.12, 0.12, deep + 0.12), 0.01)
	k.paint(body, Kit.PAINT)
	k.box(Vector3(0, 0.12 + 1.21, 0), Vector3(wide, 2.42, deep), 0.02)
	k.paint(Color(0.36, 0.37, 0.37), Kit.PAINT)
	k.box(Vector3(0, 2.60, 0.12), Vector3(wide + 0.36, 0.10, deep + 0.48), 0.012)
	k.paint(trade[1], Kit.PAINT)
	k.box(Vector3(0, 2.44, deep * 0.5 + 0.34), Vector3(wide + 0.36, 0.30, 0.04), 0.008)
	k.paint(Color(0.94, 0.93, 0.88), Kit.LIT)
	k.words(trade[0], Transform3D(Basis.IDENTITY, Vector3(0, 2.44, deep * 0.5 + 0.3615)), minf(wide * 0.6, 1.6), 0.2, 7.0)
	# The shutter, down, in its box.
	k.paint(Color(0.58, 0.60, 0.60), Kit.PAINT)
	k.box(Vector3(0, 0.14 + 0.95, deep * 0.5 + 0.016), Vector3(wide - 0.5, 1.90, 0.03), 0.004)
	k.paint(Color(0.46, 0.48, 0.48), Kit.PAINT)
	k.box(Vector3(0, 2.15, deep * 0.5 + 0.09), Vector3(wide - 0.4, 0.22, 0.18), 0.02)
	k.paint(DARK, Kit.STEEL)
	k.box(Vector3(0, 0.22, deep * 0.5 + 0.035), Vector3(0.14, 0.03, 0.02), 0.005)
	# The door on the side, and the unit at the back.
	var side := 1.0 if dice.randf() < 0.5 else -1.0
	k.paint(body * 0.86, Kit.PAINT)
	k.box(Vector3(side * (wide * 0.5 + 0.012), 1.10, -deep * 0.15), Vector3(0.02, 1.95, 0.78), 0.004)
	k.paint(Color(0.80, 0.80, 0.77), Kit.PAINT)
	k.box(Vector3(-side * wide * 0.2, 0.43, -deep * 0.5 - 0.18), Vector3(0.78, 0.56, 0.28), 0.02)
	k.paint(DARK, Kit.PLASTIC)
	k.lathe(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-side * wide * 0.2 + 0.12, 0.43, -deep * 0.5 - 0.325)), PackedVector2Array([Vector2(0.2, 0), Vector2(0.0, 0)]), 14)
	return [[Vector3(0, 1.35, 0), Vector3(wide + 0.12, 2.7, deep + 0.12), 0.0], [Vector3(0, 2.6, 0.12), Vector3(wide + 0.36, 0.1, deep + 0.48), 0.0]]


## A square's clock on its post: the double face under a little hood, stopped when the power went.
static func clock_post(k: Kit, dice: RandomNumberGenerator) -> Array:
	k.paint(CONCRETE, Kit.CONCRETE)
	k.box(Vector3(0, 0.12, 0), Vector3(0.42, 0.24, 0.42), 0.02)
	var paint := Color(0.22, 0.27, 0.25)
	k.paint(paint, Kit.PAINT)
	k.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0, 0.24), Vector2(0.10, 0.24), Vector2(0.09, 0.42), Vector2(0.066, 0.50), Vector2(0.052, 3.05), Vector2(0, 3.05)]), 10)
	# The head: a drum turned to face both ways along z.
	var head := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 3.40, -0.08))
	k.lathe(head, PackedVector2Array([Vector2(0, 0), Vector2(0.31, 0), Vector2(0.33, 0.03), Vector2(0.33, 0.13), Vector2(0.31, 0.16), Vector2(0, 0.16)]), 20)
	k.box(Vector3(0, 3.06, 0), Vector3(0.12, 0.06, 0.12), 0.01)
	var stopped := dice.randf() * TAU
	for way: float in [1.0, -1.0]:
		var face := Transform3D(Basis(Vector3.UP, 0.0 if way > 0.0 else PI), Vector3(0, 3.40, way * 0.0825))
		k.paint(Color(0.90, 0.88, 0.80), Kit.ENAMEL)
		k.lathe(face * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), PackedVector2Array([Vector2(0.27, 0.0), Vector2(0, 0.0)]), 20)
		k.paint(Color(0.10, 0.10, 0.10), Kit.PAINT)
		for q: int in 4:
			var a := float(q) * PI * 0.5
			k.box(face * Vector3(sin(a) * 0.22, cos(a) * 0.22, 0.004), Vector3(0.014, 0.05, 0.004), 0.0, face.basis * Basis(Vector3.BACK, -a))
		var hour := stopped * way
		var minute := stopped * 12.0
		k.box(face * Vector3(sin(hour) * 0.07, cos(hour) * 0.07, 0.008), Vector3(0.018, 0.15, 0.004), 0.0, face.basis * Basis(Vector3.BACK, -hour))
		k.box(face * Vector3(sin(minute) * 0.10, cos(minute) * 0.10, 0.011), Vector3(0.012, 0.21, 0.004), 0.0, face.basis * Basis(Vector3.BACK, -minute))
	return [[Vector3(0, 0.12, 0), Vector3(0.42, 0.24, 0.42), 0.0], [Vector3(0, 1.7, 0), Vector3(0.14, 3.0, 0.14), 0.0]]


## The U of galvanised pipe that keeps cars out of a park's way in.
static func car_stop(k: Kit) -> Array:
	k.paint(GALV, Kit.STEEL)
	var points := PackedVector3Array([Vector3(-0.42, 0, 0), Vector3(-0.42, 0.58, 0)])
	for i: int in 7:
		var a := PI - PI * float(i) / 6.0
		points.append(Vector3(cos(a) * 0.42, 0.58 + sin(a) * 0.14, 0))
	points.append(Vector3(0.42, 0.58, 0))
	points.append(Vector3(0.42, 0, 0))
	k.pipe(points, 0.03, 8)
	return [[Vector3(0, 0.36, 0), Vector3(0.9, 0.72, 0.07), 0.0]]


## A heap of what the demolition left: earth and broken concrete, a bent bar or two.
static func rubble(k: Kit, wide: float, deep: float, high: float, dice: RandomNumberGenerator) -> Array:
	var rings := 4
	var sides := 13
	var lumps: Array[float] = []
	for s: int in sides: lumps.append(dice.randf_range(0.72, 1.12))
	var top := Vector2(dice.randf_range(-0.2, 0.2) * wide, dice.randf_range(-0.2, 0.2) * deep)
	var ids: Array = []
	for r: int in rings + 1:
		var f := float(r) / float(rings)
		var row: Array[int] = []
		for s: int in sides:
			var a := TAU * float(s) / float(sides)
			var out := Vector2(cos(a) * wide * 0.5, sin(a) * deep * 0.5) * lumps[s] * (1.0 - f) + top * f
			var y := high * (1.0 - pow(1.0 - f, 1.8)) * lerpf(0.85, 1.1, lumps[(s + r) % sides] - 0.6)
			if r == 0: y = -0.04
			var tone := Color(0.30, 0.27, 0.22).lerp(Color(0.50, 0.49, 0.46), clampf(dice.randf() * 0.8 + f * 0.3 - 0.2, 0.0, 1.0))
			k.paint(tone, Kit.MATTE)
			row.append(k.vertex(Vector3(out.x, y, out.y), Vector3(cos(a) * (1.0 - f), 0.9 + f, sin(a) * (1.0 - f)).normalized()))
		ids.append(row)
	k.paint(Color(0.40, 0.38, 0.33), Kit.MATTE)
	var peak := k.vertex(Vector3(top.x, high, top.y), Vector3.UP)
	for r: int in rings:
		for s: int in sides:
			var a: int = ids[r][s]
			var b: int = ids[r][(s + 1) % sides]
			var c: int = ids[r + 1][(s + 1) % sides]
			var d: int = ids[r + 1][s]
			k.face(a, b, c)
			k.face(a, c, d)
	for s: int in sides: k.face(ids[rings][s], ids[rings][(s + 1) % sides], peak)
	# Broken slab and block lying in it and round its foot.
	for i: int in dice.randi_range(6, 10):
		var a := dice.randf() * TAU
		var f := dice.randf_range(0.0, 1.05)
		var at := Vector3(cos(a) * wide * 0.5 * f, 0, sin(a) * deep * 0.5 * f)
		at.y = high * (1.0 - f) * 0.8
		var size := Vector3(dice.randf_range(0.18, 0.6), dice.randf_range(0.08, 0.2), dice.randf_range(0.15, 0.45))
		k.paint(Color(0.55, 0.54, 0.51).lerp(Color(0.44, 0.43, 0.40), dice.randf()), Kit.CONCRETE)
		k.box(at, size, 0.015, Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, dice.randf_range(-0.4, 0.4)))
	k.paint(Color(0.30, 0.16, 0.09), Kit.RUSTY)
	for i: int in 2:
		var a := dice.randf() * TAU
		var from := Vector3(cos(a) * wide * 0.2, high * 0.5, sin(a) * deep * 0.2)
		k.pipe(PackedVector3Array([from, from + Vector3(dice.randf_range(-0.3, 0.3), 0.35, dice.randf_range(-0.3, 0.3)), from + Vector3(dice.randf_range(-0.7, 0.7), 0.5, dice.randf_range(-0.7, 0.7))]), 0.008, 4)
	return [[Vector3(0, high * 0.32, 0), Vector3(wide * 0.75, high * 0.64, deep * 0.75), 0.0]]


## The sign a plot for sale has on two posts: 売地, and who to ask.
static func sale_board(k: Kit, dice: RandomNumberGenerator) -> Array:
	k.paint(GALV, Kit.STEEL)
	for x: float in [-0.5, 0.5]: k.box(Vector3(x, 0.9, 0), Vector3(0.05, 1.8, 0.05), 0.008)
	k.paint(Color(0.92, 0.92, 0.89).lerp(Color(0.86, 0.84, 0.78), dice.randf()), Kit.ENAMEL)
	k.box(Vector3(0, 1.35, 0.04), Vector3(1.2, 0.85, 0.02), 0.004)
	k.paint(Color(0.68, 0.11, 0.09), Kit.PAINT)
	k.words("売地", Transform3D(Basis.IDENTITY, Vector3(0, 1.48, 0.0515)), 0.9, 0.38, 6.0)
	k.paint(Color(0.12, 0.14, 0.22), Kit.PAINT)
	k.words("お問い合わせは不動産まで", Transform3D(Basis.IDENTITY, Vector3(0, 1.10, 0.0515)), 1.0, 0.07, 9.0)
	return [[Vector3(-0.5, 0.9, 0), Vector3(0.06, 1.8, 0.06), 0.0], [Vector3(0.5, 0.9, 0), Vector3(0.06, 1.8, 0.06), 0.0]]


## The board on a hoarding that says what is to be built.
static func notice_board(k: Kit) -> void:
	k.paint(Color(0.93, 0.93, 0.91), Kit.ENAMEL)
	k.box(Vector3(0, 1.55, 0.0), Vector3(0.9, 1.2, 0.02), 0.004)
	k.paint(Color(0.12, 0.14, 0.22), Kit.PAINT)
	k.words("建築計画のお知らせ", Transform3D(Basis.IDENTITY, Vector3(0, 2.02, 0.0115)), 0.78, 0.09, 8.0)
	k.paint(Color(0.55, 0.57, 0.60), Kit.PAINT)
	k.box(Vector3(0, 1.40, 0.0105), Vector3(0.74, 0.70, 0.002))


# ---- runs, laid in a cell's own space -------------------------------------------------------

## A concrete block wall from `a` to `b` (on the ground at each end), with its coping.
static func block_wall(k: Kit, a: Vector3, b: Vector3, high: float, tone: Color) -> void:
	var along := Vector3(b.x - a.x, 0, b.z - a.z)
	var long := along.length()
	if long < 0.2: return
	var x := along / long
	var turn := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	var low := minf(a.y, b.y)
	var mid := Vector3((a.x + b.x) * 0.5, low, (a.z + b.z) * 0.5)
	var extra := absf(a.y - b.y)
	k.paint(tone, Kit.CONCRETE)
	k.box(mid + Vector3.UP * (high + extra) * 0.5 - Vector3.UP * 0.1, Vector3(long, high + extra + 0.2, 0.12), 0.0, turn)
	k.paint(tone.lerp(Color(0.62, 0.61, 0.57), 0.5), Kit.CONCRETE)
	k.box(Vector3(mid.x, maxf(a.y, b.y) + high + 0.03, mid.z), Vector3(long + 0.02, 0.06, 0.16), 0.012, turn)


## Steel pipe rails on posts from `a` to `b`, the posts standing on the ground at `posts`.
static func pipe_fence(k: Kit, posts: Array, high: float, rails: int, tone: Color, upstand := 0.0) -> void:
	if posts.size() < 2: return
	k.paint(tone, Kit.PAINT)
	for p: Vector3 in posts: k.rod(p + Vector3.UP * (upstand - 0.05), p + Vector3.UP * (high + upstand), 0.034, 8)
	for r: int in rails:
		var y := upstand + high - 0.04 - float(r) * (high - 0.25) / maxf(1.0, float(rails - 1)) if rails > 1 else upstand + high - 0.04
		var line := PackedVector3Array()
		for p: Vector3 in posts: line.append(p + Vector3.UP * y)
		k.pipe(line, 0.022, 6, false, false)
	if upstand > 0.0:
		k.paint(CONCRETE, Kit.CONCRETE)
		for i: int in posts.size() - 1:
			var a: Vector3 = posts[i]
			var b: Vector3 = posts[i + 1]
			var along := Vector3(b.x - a.x, 0, b.z - a.z)
			var long := along.length()
			if long < 0.05: continue
			var x := along / long
			k.box((a + b) * 0.5 + Vector3.UP * (upstand * 0.5 - 0.05), Vector3(long + 0.14, upstand + 0.1 + absf(a.y - b.y), 0.14), 0.01, Basis(x, Vector3.UP, x.cross(Vector3.UP)))


## Short steel posts with a chain hanging between them.
static func chain_posts(k: Kit, posts: Array, dice: RandomNumberGenerator) -> void:
	for p: Vector3 in posts:
		k.paint(Color(0.62, 0.62, 0.60).lerp(Color(0.45, 0.46, 0.45), dice.randf()), Kit.PAINT)
		k.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0, -0.05), Vector2(0.038, -0.05), Vector2(0.038, 0.74), Vector2(0.025, 0.76), Vector2(0, 0.77)]), 8)
	k.paint(Color(0.20, 0.19, 0.17), Kit.RUSTY)
	for i: int in posts.size() - 1:
		var a: Vector3 = posts[i] + Vector3.UP * 0.68
		var b: Vector3 = posts[i + 1] + Vector3.UP * 0.68
		var sag := a.distance_to(b) * dice.randf_range(0.05, 0.09)
		var line := PackedVector3Array()
		for s: int in 9:
			var f := float(s) / 8.0
			line.append(a.lerp(b, f) - Vector3.UP * sag * 4.0 * f * (1.0 - f))
		k.pipe(line, 0.008, 4, false, false)


## Site hoarding: flat steel panels on a scaffold-tube frame braced from behind, a skirting
## board at the foot, a gate. `posts` are the frame's uprights along the line, `inside` the
## way into the site. The panels come from other jobs: no two quite the same white.
static func hoarding(k: Kit, posts: Array, inside: Vector3, high: float, dice: RandomNumberGenerator) -> void:
	for i: int in posts.size() - 1:
		var a: Vector3 = posts[i]
		var b: Vector3 = posts[i + 1]
		var along := Vector3(b.x - a.x, 0, b.z - a.z)
		var long := along.length()
		if long < 0.1: continue
		var x := along / long
		var out := x.cross(Vector3.UP)
		if out.dot(inside) > 0.0: out = -out
		var turn := Basis(x, Vector3.UP, out)
		var foot := minf(a.y, b.y) - 0.05
		var extra := absf(a.y - b.y)
		var count := maxi(1, roundi(long / 0.92))
		for p: int in count:
			var c := (a + (b - a) * (float(p) + 0.5) / float(count))
			var tone := Color(0.86, 0.87, 0.85).lerp(Color(0.74, 0.75, 0.73), dice.randf())
			if dice.randf() < 0.12: tone = Color(0.66, 0.69, 0.68)
			var middle := Vector3(c.x, foot + 0.22 + (high + extra) * 0.5, c.z) + out * dice.randf_range(-0.004, 0.004)
			var size := Vector3(long / float(count) - 0.008, high + extra - 0.04, 0.03)
			k.paint(tone, Kit.PAINT)
			k.box(middle, size, 0.004, turn)
			# The splash of the street up its foot, outside: rain off the road, never washed.
			graded(k, middle + out * 0.0165 - Vector3.UP * (size.y * 0.5 - 0.55), Vector2(size.x, 1.1), turn, tone, tone.lerp(Color(0.36, 0.33, 0.27), dice.randf_range(0.5, 0.75)))
		k.paint(Color(0.30, 0.31, 0.31), Kit.PAINT)
		k.box(Vector3((a.x + b.x) * 0.5, foot + 0.12, (a.z + b.z) * 0.5) + out * 0.01, Vector3(long, 0.24 + extra, 0.035), 0.0, turn)
		# The frame behind: three runners and a brace back to the ground.
		k.paint(Color(0.48, 0.49, 0.48), Kit.STEEL)
		for y: float in [0.45, high * 0.55, high - 0.15]:
			k.rod(Vector3(a.x, foot + 0.22 + y, a.z) - out * 0.05, Vector3(b.x, foot + 0.22 + y, b.z) - out * 0.05, 0.024, 6)
		k.rod(a - out * 0.05 + Vector3.UP * -0.05, a - out * 0.05 + Vector3.UP * (high + 0.2), 0.024, 6)
		if i % 2 == 0:
			k.rod(a - out * 0.05 + Vector3.UP * (high * 0.8), a - out * 1.45 + Vector3.UP * -0.05, 0.024, 6)
	var last: Vector3 = posts[posts.size() - 1]
	k.paint(Color(0.48, 0.49, 0.48), Kit.STEEL)
	k.rod(last + Vector3.UP * -0.05, last + Vector3.UP * (high + 0.2), 0.024, 6)


## A flat face (facing +z of `turn`) fading from `top` at its upper edge to `foot` at its lower.
static func graded(k: Kit, middle: Vector3, size: Vector2, turn: Basis, top: Color, foot: Color) -> void:
	var x := turn.x * size.x * 0.5
	var y := turn.y * size.y * 0.5
	var normal := turn.z
	k.paint(foot, Kit.PAINT)
	var a := k.vertex(middle - x - y, normal)
	var b := k.vertex(middle + x - y, normal)
	k.paint(top, Kit.PAINT)
	var c := k.vertex(middle + x + y, normal)
	var d := k.vertex(middle - x + y, normal)
	k.face(a, b, c)
	k.face(a, c, d)