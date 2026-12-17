extends RefCounted
## Cars, vans, small trucks and a bus for Map 1, made from measured outlines (2026-12-15).
##
## A body is one skin in three parts that meet without a join:
##   the wrap    the side outline of the car (bumper, bonnet, screen, roof, tail) carried across
##               it, a little crowned;
##   the sides   the same outline seen from the side, curved by `_wide`: the plan narrows to the
##               ends, the glass leans in, the wheel arches stand out;
##   the edge    a round between the two.
## Doors, bonnet and tailgate are cut out of it as true gaps 5 mm wide with the dark behind them,
## windows as holes with a rubber, a pane and the inside of the car behind it.
##
## x is forward, y up, z to the car's right, the ground at y 0, the middle of its length at x 0.
## Nothing here is copied from a maker's drawing: the sizes are the class limits (a kei car is
## 3.40 by 1.48 m and at most 2.00 m high) and the faces are this game's own.

const Kit := preload("res://scripts/map1/map1_prop_kit.gd")

const GAP := 0.005
const BLACK := Color(0.025, 0.026, 0.028)
const TRIM := Color(0.075, 0.077, 0.08)
const CABIN := Color(0.13, 0.13, 0.135)
const LINING := Color(0.46, 0.45, 0.42)
const SEAT := Color(0.17, 0.175, 0.185)
const PANE := Color(0.10, 0.125, 0.12)
const FRONT_LENS := Color(0.16, 0.17, 0.18)
const TAIL_LENS := Color(0.34, 0.018, 0.022)
const CLEAR_LENS := Color(0.56, 0.55, 0.54)

## `outline`: (x, y, corner radius) from under the front bumper, over the roof, to under the back
## one. `side_glass`: [see through?, (x, y, radius)...]. `gaps`: lines the body is cut along.
## `door`: the front door's outline, which an open car has standing open on its right.
const KINDS := {
	"tall wagon": {
		"long": 3.395, "wide": 1.475, "high": 1.79, "belt": 1.00, "lean": 0.085, "front_in": 0.085, "back_in": 0.045, "crease": 0.83,
		"edge": 0.075, "end_edge": 0.105, "wheels": [1.205, -1.275], "tyre": 0.282, "rim": 0.185, "tread": 0.155, "spokes": 7,
		"outline": [[1.60, 0.20, 0.05], [1.672, 0.27, 0.06], [1.688, 0.60, 0.5], [1.628, 0.905, 0.12], [1.13, 1.055, 0.30], [0.62, 1.715, 0.22], [-0.40, 1.79, 2.5], [-1.535, 1.735, 0.13], [-1.665, 1.02, 0.6], [-1.69, 0.50, 0.12], [-1.625, 0.20, 0.05]],
		"screen": [1.095, 1.655], "back_glass": [1.06, 1.60],
		"side_glass": [[true, [0.935, 1.045, 0.05], [0.18, 1.02, 0.04], [0.18, 1.575, 0.07], [0.53, 1.575, 0.12]], [false, [0.085, 1.02, 0.04], [-0.80, 1.00, 0.05], [-0.80, 1.565, 0.09], [0.085, 1.575, 0.05]], [false, [-0.905, 1.00, 0.04], [-1.43, 1.00, 0.07], [-1.375, 1.555, 0.10], [-0.905, 1.565, 0.05]]],
		"gaps": [[[0.955, 0.33], [0.965, 1.02], [0.955, 1.10], [0.56, 1.60], [0.50, 1.625], [0.135, 1.63], [0.132, 0.33], [0.16, 0.285], [0.90, 0.285], [0.955, 0.33]], [[0.132, 1.63], [-0.80, 1.62], [-0.855, 1.60], [-0.86, 0.62], [-0.70, 0.40], [-0.66, 0.29], [0.16, 0.285]], [[-0.86, 1.18], [-1.47, 1.16]]],
		"door": [[0.95, 0.335, 0.03], [0.96, 1.02, 0.05], [0.95, 1.10, 0.03], [0.555, 1.595, 0.04], [0.50, 1.62, 0.02], [0.14, 1.625, 0.01], [0.137, 0.335, 0.03], [0.165, 0.29, 0.02], [0.90, 0.29, 0.03]],
		"handles": [[0.245, 0.90], [-0.02, 0.90]], "flap": [-1.36, 0.86],
		"bonnet": [0.885, 1.045], "gate": [0.50, 1.665], "front_lamp": [0.735, 0.875, 0.27], "tail_lamp": [0.86, 1.42, 0.085], "mouth": [0.33, 0.45, 0.40], "skirt": 0.30,
		"plates": [0.545, 0.80], "seats": [[0.42, 0.36, 0.44], [0.42, -0.36, 0.44], [-0.62, 0.0, 1.10]], "dash": 0.93, "mirror": [0.90, 1.10]},
	"box van": {
		"long": 3.395, "wide": 1.475, "high": 1.895, "belt": 1.02, "lean": 0.055, "front_in": 0.075, "back_in": 0.03, "crease": 0.0,
		"edge": 0.07, "end_edge": 0.09, "wheels": [1.02, -1.02], "tyre": 0.272, "rim": 0.158, "tread": 0.15, "spokes": 0,
		"outline": [[1.61, 0.22, 0.05], [1.682, 0.29, 0.05], [1.692, 0.56, 0.4], [1.655, 0.93, 0.16], [1.485, 1.10, 0.35], [1.02, 1.80, 0.17], [0.20, 1.88, 1.6], [-1.585, 1.885, 0.09], [-1.685, 1.05, 0.8], [-1.692, 0.50, 0.10], [-1.63, 0.22, 0.05]],
		"screen": [1.12, 1.735], "back_glass": [1.12, 1.68],
		"side_glass": [[true, [1.315, 1.085, 0.05], [0.62, 1.06, 0.04], [0.62, 1.63, 0.07], [0.975, 1.63, 0.10]], [false, [0.50, 1.06, 0.05], [-0.40, 1.06, 0.05], [-0.40, 1.63, 0.06], [0.50, 1.63, 0.06]], [false, [-0.54, 1.06, 0.05], [-1.46, 1.06, 0.06], [-1.43, 1.63, 0.08], [-0.54, 1.63, 0.06]]],
		"gaps": [[[0.565, 0.40], [0.565, 1.70], [0.99, 1.69], [1.04, 1.665], [1.37, 1.12], [1.385, 1.02], [1.385, 0.64], [1.36, 0.56]], [[0.72, 0.36], [0.565, 0.40]], [[0.565, 1.70], [-0.425, 1.70], [-0.47, 1.68], [-0.47, 0.40], [-0.44, 0.33], [0.52, 0.33], [0.565, 0.40]], [[-0.47, 0.955], [-1.58, 0.955]]],
		"door": [[0.57, 0.405, 0.02], [0.57, 1.695, 0.02], [0.99, 1.685, 0.03], [1.035, 1.66, 0.03], [1.365, 1.12, 0.05], [1.38, 1.02, 0.05], [1.38, 0.64, 0.04], [1.355, 0.56, 0.02], [1.24, 0.52, 0.05], [1.02, 0.60, 0.22], [0.80, 0.52, 0.05], [0.72, 0.37, 0.03]],
		"handles": [[0.67, 0.92], [0.45, 0.92]], "flap": [-0.30, 0.70],
		"bonnet": [0.90, 1.075], "gate": [0.47, 1.80], "front_lamp": [0.66, 0.85, 0.21], "tail_lamp": [0.56, 0.90, 0.10], "mouth": [0.34, 0.43, 0.46], "skirt": 0.36,
		"plates": [0.50, 0.86], "seats": [[0.80, 0.36, 0.44], [0.80, -0.36, 0.44]], "dash": 1.30, "mirror": [1.27, 1.16]},
	"hatchback": {
		"long": 3.95, "wide": 1.695, "high": 1.50, "belt": 0.90, "lean": 0.165, "front_in": 0.15, "back_in": 0.10, "crease": 0.74,
		"edge": 0.10, "end_edge": 0.14, "wheels": [1.22, -1.28], "tyre": 0.302, "rim": 0.200, "tread": 0.185, "spokes": 5,
		"outline": [[1.87, 0.19, 0.05], [1.945, 0.25, 0.08], [1.965, 0.52, 0.30], [1.865, 0.74, 0.16], [1.00, 0.945, 0.9], [0.12, 1.425, 0.75], [-0.55, 1.50, 2.2], [-1.45, 1.415, 0.28], [-1.83, 1.02, 0.35], [-1.945, 0.72, 0.20], [-1.95, 0.45, 0.12], [-1.87, 0.22, 0.05]],
		"screen": [0.985, 1.385], "back_glass": [1.035, 1.37],
		"side_glass": [[true, [0.72, 0.945, 0.05], [-0.22, 0.925, 0.03], [-0.20, 1.315, 0.06], [0.10, 1.30, 0.12]], [false, [-0.31, 0.925, 0.03], [-1.02, 0.955, 0.05], [-0.95, 1.285, 0.08], [-0.29, 1.32, 0.05]], [false, [-1.11, 0.965, 0.03], [-1.50, 1.03, 0.07], [-1.28, 1.235, 0.08], [-1.04, 1.275, 0.04]]],
		"gaps": [[[0.80, 0.36], [0.815, 0.92], [0.765, 0.99], [0.15, 1.335], [0.06, 1.365], [-0.25, 1.375], [-0.262, 0.36], [-0.23, 0.30], [0.74, 0.30], [0.80, 0.36]], [[-0.25, 1.375], [-0.92, 1.34], [-1.00, 1.31], [-1.07, 0.92], [-1.065, 0.78], [-0.93, 0.56], [-0.88, 0.31], [-0.23, 0.30]]],
		"door": [[0.795, 0.365, 0.04], [0.81, 0.92, 0.06], [0.76, 0.985, 0.05], [0.15, 1.33, 0.04], [0.06, 1.36, 0.04], [-0.245, 1.37, 0.01], [-0.257, 0.365, 0.04], [-0.225, 0.305, 0.03], [0.74, 0.305, 0.04]],
		"handles": [[-0.13, 0.80], [-0.93, 0.835]], "flap": [-1.62, 0.80],
		"bonnet": [0.725, 0.94], "gate": [0.56, 1.40], "front_lamp": [0.60, 0.705, 0.34], "tail_lamp": [0.74, 0.93, 0.26], "mouth": [0.29, 0.44, 0.50], "skirt": 0.27,
		"plates": [0.50, 0.66], "seats": [[0.02, 0.38, 0.48], [0.02, -0.38, 0.48], [-0.88, 0.0, 1.20]], "dash": 0.66, "mirror": [0.70, 0.985]},
	"delivery van": {
		"long": 5.20, "wide": 1.88, "high": 2.28, "belt": 1.16, "lean": 0.09, "front_in": 0.12, "back_in": 0.035, "crease": 0.0,
		"edge": 0.10, "end_edge": 0.12, "wheels": [1.55, -1.45], "tyre": 0.335, "rim": 0.205, "tread": 0.20, "spokes": 0,
		"outline": [[2.50, 0.24, 0.05], [2.575, 0.32, 0.07], [2.585, 0.68, 0.45], [2.50, 1.02, 0.20], [2.12, 1.22, 0.5], [1.42, 2.07, 0.35], [0.60, 2.26, 1.8], [-2.43, 2.27, 0.12], [-2.565, 1.20, 1.0], [-2.59, 0.58, 0.12], [-2.52, 0.26, 0.05]],
		"screen": [1.265, 2.00], "back_glass": [1.30, 1.95],
		"side_glass": [[true, [1.95, 1.235, 0.06], [1.02, 1.20, 0.05], [1.02, 1.79, 0.07], [1.46, 1.79, 0.14]]],
		"gaps": [[[0.955, 0.42], [0.955, 1.87], [1.45, 1.87], [1.53, 1.84], [2.00, 1.27], [2.03, 1.16], [2.03, 0.80], [1.99, 0.70]], [[1.13, 0.40], [0.955, 0.42]], [[0.955, 1.87], [-0.20, 1.87], [-0.25, 1.84], [-0.25, 0.46], [-0.21, 0.38], [0.90, 0.38], [0.955, 0.42]], [[-0.25, 1.02], [-2.40, 1.02]]],
		"door": [[0.96, 0.43, 0.02], [0.96, 1.865, 0.02], [1.45, 1.865, 0.05], [1.525, 1.835, 0.05], [1.995, 1.27, 0.06], [2.025, 1.16, 0.05], [2.025, 0.80, 0.05], [1.985, 0.70, 0.03], [1.84, 0.62, 0.05], [1.55, 0.74, 0.28], [1.26, 0.62, 0.05], [1.14, 0.41, 0.03]],
		"handles": [[1.08, 1.06], [0.83, 1.06]], "flap": [-0.02, 0.78],
		"bonnet": [0.99, 1.19], "gate": [0.62, 2.18], "front_lamp": [0.74, 0.93, 0.26], "tail_lamp": [0.78, 1.30, 0.11], "mouth": [0.38, 0.52, 0.62], "skirt": 0.40,
		"plates": [0.60, 1.02], "seats": [[1.22, 0.46, 0.50], [1.22, -0.34, 0.86]], "dash": 1.86, "mirror": [1.90, 1.36], "tall_mirror": true},
	"kei truck": {
		"long": 1.32, "wide": 1.475, "high": 1.765, "belt": 1.02, "lean": 0.075, "front_in": 0.075, "back_in": 0.0, "crease": 0.0, "middle": 1.035,
		"edge": 0.07, "end_edge": 0.09, "back_edge": 0.05, "wheels": [0.965, -0.94], "tyre": 0.268, "rim": 0.155, "tread": 0.145, "spokes": 0,
		"outline": [[1.61, 0.24, 0.05], [1.682, 0.31, 0.05], [1.692, 0.56, 0.4], [1.655, 0.92, 0.16], [1.48, 1.09, 0.35], [1.06, 1.69, 0.16], [0.80, 1.75, 0.5], [0.44, 1.745, 0.07], [0.405, 1.05, 0.5], [0.40, 0.42, 0.04]],
		"screen": [1.115, 1.635], "back_glass": [1.10, 1.56],
		"side_glass": [[true, [1.315, 1.085, 0.05], [0.56, 1.06, 0.04], [0.56, 1.55, 0.07], [1.00, 1.55, 0.10]]],
		"gaps": [[[0.505, 0.50], [0.505, 1.62], [1.03, 1.61], [1.075, 1.585], [1.37, 1.12], [1.385, 1.02], [1.385, 0.64], [1.36, 0.56]], [[0.62, 0.47], [0.505, 0.50]]],
		"door": [[0.51, 0.505, 0.02], [0.51, 1.615, 0.02], [1.03, 1.605, 0.03], [1.07, 1.58, 0.03], [1.365, 1.12, 0.05], [1.38, 1.02, 0.05], [1.38, 0.64, 0.04], [1.355, 0.56, 0.02], [1.20, 0.52, 0.05], [0.965, 0.60, 0.22], [0.73, 0.52, 0.05], [0.62, 0.475, 0.02]],
		"handles": [[0.61, 0.92]],
		"bonnet": [0.90, 1.07], "front_lamp": [0.66, 0.85, 0.21], "mouth": [0.36, 0.44, 0.46], "skirt": 0.38,
		"plates": [0.51], "seats": [[0.74, 0.34, 0.50], [0.74, -0.34, 0.50]], "dash": 1.28, "mirror": [1.27, 1.17], "bed": true},
	"box truck": {
		"long": 1.75, "wide": 2.10, "high": 2.28, "belt": 1.45, "lean": 0.07, "front_in": 0.10, "back_in": 0.0, "crease": 0.0, "middle": 2.80,
		"edge": 0.09, "end_edge": 0.13, "back_edge": 0.05, "wheels": [2.95, -1.55], "tyre": 0.385, "rim": 0.235, "tread": 0.22, "spokes": 0, "twin": true,
		"outline": [[3.58, 0.34, 0.06], [3.655, 0.42, 0.07], [3.668, 0.80, 0.5], [3.635, 1.36, 0.6], [3.40, 2.08, 0.20], [2.95, 2.27, 0.6], [2.00, 2.26, 0.08], [1.955, 1.40, 0.6], [1.95, 0.62, 0.05]],
		"screen": [1.44, 2.05], "back_glass": [],
		"side_glass": [[true, [3.40, 1.45, 0.05], [2.42, 1.38, 0.05], [2.42, 2.02, 0.07], [3.22, 2.02, 0.10]]],
		"gaps": [[[2.34, 0.95], [2.34, 2.10], [3.27, 2.10], [3.33, 2.07], [3.50, 1.45], [3.52, 1.20], [3.50, 0.95], [3.46, 0.86]], [[2.40, 0.90], [2.34, 0.95]]],
		"door": [[2.345, 0.955, 0.02], [2.345, 2.095, 0.02], [3.27, 2.095, 0.04], [3.325, 2.065, 0.04], [3.495, 1.45, 0.05], [3.515, 1.20, 0.05], [3.495, 0.95, 0.04], [3.455, 0.865, 0.02], [3.34, 0.80, 0.03], [2.95, 0.90, 0.30], [2.56, 0.80, 0.03], [2.405, 0.905, 0.02]],
		"handles": [[2.46, 1.24]],
		"bonnet": [1.22, 1.37], "front_lamp": [0.66, 0.84, 0.30], "mouth": [0.46, 0.60, 0.70], "skirt": 0.50,
		"plates": [0.64], "seats": [[2.62, 0.55, 0.50], [2.62, -0.30, 1.00]], "dash": 3.26, "mirror": [3.44, 1.62], "tall_mirror": true, "cargo": [1.86, -3.62, 2.18, 3.18]},
	"town bus": {
		"long": 10.5, "wide": 2.48, "high": 3.02, "belt": 1.20, "lean": 0.05, "front_in": 0.06, "back_in": 0.03, "crease": 0.0,
		"edge": 0.16, "end_edge": 0.18, "wheels": [2.75, -2.75], "tyre": 0.475, "rim": 0.29, "tread": 0.27, "spokes": 0, "coarse": 0.42,
		"outline": [[5.14, 0.30, 0.06], [5.215, 0.38, 0.07], [5.235, 0.95, 1.2], [5.18, 1.70, 1.6], [5.00, 2.86, 0.30], [4.20, 3.00, 1.5], [-5.05, 3.00, 0.20], [-5.21, 2.20, 1.5], [-5.23, 0.60, 0.15], [-5.16, 0.34, 0.06]],
		"screen": [1.22, 2.50], "back_glass": [1.75, 2.45],
		"side_glass": [],
		"gaps": [], "handles": [],
		"front_lamp": [0.72, 0.90, 0.36], "tail_lamp": [0.80, 1.45, 0.14], "mouth": [], "skirt": 0.42,
		"plates": [0.56, 0.98], "seats": [], "dash": 4.80, "mirror": [5.10, 2.15], "tall_mirror": true, "bus": true},
}

var spec: Dictionary
var kit: Kit
var plain := false          # the light version, for far off
var half := 0.0
var front_x := 0.0
var back_x := 0.0
var _s := PackedVector2Array()       # the outline, its length along and the way out of it
var _along := PackedFloat32Array()
var _n := PackedVector2Array()
var _r := PackedFloat32Array()
var _edge := PackedVector2Array()    # the same pulled in by the round: where the sides end
var _across := PackedFloat32Array()  # half the wrap's width at each


static func make(kind: String, far := false, open := false) -> Kit:
	var builder := new()
	builder.spec = KINDS[kind]
	builder.plain = far
	builder.kit = Kit.new()
	builder._build(open)
	return builder.kit


## A car that hit something: the metal of the struck end pushed in, more on the side that met it
## first, the bonnet buckled up off its catch. `how` 1 is the front, offset to the right; 2 the
## front, offset to the left; 3 the right side behind the front wheel (the car that was hit).
static func crumple(made: Kit, kind: String, how: int) -> void:
	var s: Dictionary = KINDS[kind]
	var middle := float(s.get("middle", 0.0))
	var front := middle + float(s.long) * 0.5
	var half_wide := float(s.wide) * 0.5
	var bonnet_y := float(s.get("belt", 1.0)) - 0.12
	for piece: Kit in ([made, made.glass] if made.glass != null else [made]):
		var points := piece.v
		for i: int in points.size():
			var p := points[i]
			if how == 1 or how == 2:
				var deep := 0.62
				var t := clampf((p.x - (front - deep)) / deep, 0.0, 1.0)
				if t <= 0.0: continue
				var lean := (p.z / half_wide) * (1.0 if how == 1 else -1.0)
				var push := t * t * 0.46 * (0.8 + 0.32 * lean)
				p.x -= push
				# (Crushed short, the panel has to go somewhere: up at the bonnet, out at the wings.)
				if p.y > bonnet_y: p.y += sin(t * PI) * 0.075 * (1.0 - absf(p.z) / half_wide * 0.6)
				p.z *= 1.0 + push * 0.10
			else:
				var at_x := float(s.wheels[0]) - 0.75
				var t := clampf(1.0 - absf(p.x - at_x) / 1.05, 0.0, 1.0)
				if t <= 0.0 or p.z < half_wide * 0.25: continue
				var dent := (1.0 - cos(t * PI)) * 0.5 * 0.17 * clampf(1.0 - absf(p.y - 0.75) / 0.9, 0.0, 1.0)
				p.z -= dent
			points[i] = p
		piece.v = points


## What a person walks into and climbs on: [middle, size] boxes true to the roof and the bonnet.
static func solids(kind: String) -> Array:
	var s: Dictionary = KINDS[kind]
	var wide := float(s.wide)
	match kind:
		"kei truck": return [[Vector3(1.04, 1.03, 0), Vector3(1.28, 1.45, wide - 0.06)], [Vector3(-0.66, 0.52, 0), Vector3(2.05, 0.30, 1.43)], [Vector3(-0.66, 0.80, 0.70), Vector3(2.05, 0.30, 0.04)], [Vector3(-0.66, 0.80, -0.70), Vector3(2.05, 0.30, 0.04)], [Vector3(-1.67, 0.80, 0), Vector3(0.04, 0.30, 1.43)]]
		"box truck": return [[Vector3(2.80, 1.28, 0), Vector3(1.70, 1.96, 2.04)], [Vector3(-0.88, 2.01, 0), Vector3(5.48, 2.34, 2.18)], [Vector3(-0.88, 0.62, 0), Vector3(5.4, 0.44, 1.9)]]
		# (Up to the roof units, not the roof skin: a player stands on what he sees.)
		"town bus": return [[Vector3(0, 1.70, 0), Vector3(10.42, 2.84, 2.42)]]
		"box van": return [[Vector3(-0.28, 1.03, 0), Vector3(2.80, 1.70, 1.38)], [Vector3(1.34, 0.62, 0), Vector3(0.68, 0.88, 1.42)]]
		"delivery van": return [[Vector3(-0.60, 1.26, 0), Vector3(3.95, 2.02, 1.76)], [Vector3(1.95, 0.72, 0), Vector3(1.25, 0.94, 1.82)]]
		"hatchback": return [[Vector3(-0.72, 0.84, 0), Vector3(1.55, 1.28, 1.44)], [Vector3(0.0, 0.56, 0), Vector3(3.86, 0.70, 1.64)]]
	return [[Vector3(-0.50, 0.98, 0), Vector3(2.28, 1.56, 1.34)], [Vector3(0.0, 0.60, 0), Vector3(3.34, 0.78, 1.44)]]


func _build(open: bool) -> void:
	half = float(spec.wide) * 0.5
	var middle := float(spec.get("middle", 0.0))
	front_x = middle + float(spec.long) * 0.5
	back_x = middle - float(spec.long) * 0.5
	var points: Array = []
	for p: Array in spec.outline: points.append(Vector3(p[0], p[1], p[2]))
	var bent := Kit.rounded(points, 0.55 if plain else 0.32, false)
	# (Long straight stretches are cut up too: the sides bend along them.)
	var step := 0.9 if plain else float(spec.get("coarse", 0.22))
	for i: int in bent.size():
		if i > 0:
			var pieces := ceili(bent[i].distance_to(bent[i - 1]) / step)
			for k: int in range(1, pieces): _s.append(bent[i - 1].lerp(bent[i], float(k) / float(pieces)))
		_s.append(bent[i])
	# And exactly where a lamp or the bumper's cut begins, so that face and edge agree.
	if spec.has("front_lamp"):
		for y: float in [float(spec.front_lamp[0]), float(spec.front_lamp[1]), _bumper(), _bumper() + GAP]: _cut_outline(y, true)
	if spec.has("tail_lamp"):
		for y: float in [float(spec.tail_lamp[0]), float(spec.tail_lamp[1]), _split()]: _cut_outline(y, false)
	var gone := 0.0
	for i: int in _s.size():
		if i > 0: gone += _s[i].distance_to(_s[i - 1])
		_along.append(gone)
		var t := (_s[mini(i + 1, _s.size() - 1)] - _s[maxi(i - 1, 0)]).normalized()
		_n.append(Vector2(t.y, -t.x))
	_n[0] = Vector2(1, 0)
	_n[_s.size() - 1] = Vector2(-1, 0)
	for i: int in _s.size():
		var round_by := lerpf(float(spec.edge), float(spec.end_edge), _n[i].x * _n[i].x)
		if _n[i].x < -0.3 and spec.has("back_edge"): round_by = float(spec.back_edge)
		_r.append(round_by)
		_edge.append(_s[i] - _n[i] * round_by)
		_across.append(_wide(_edge[i].x, _edge[i].y) - round_by)
	_shell(open)
	for x: float in spec.wheels:
		for side: float in [1.0, -1.0]: _wheel(x, side)
	if spec.has("bed"): _bed()
	if spec.has("cargo"): _cargo()
	if spec.has("bus"): _bus()


## Where the front bumper is cut from the wings, and where a tail lamp's red ends.
func _bumper() -> float: return float(spec.front_lamp[0]) - 0.035
func _split() -> float: return lerpf(float(spec.tail_lamp[0]), float(spec.tail_lamp[1]), 0.30)


func _cut_outline(y: float, front: bool) -> void:
	for n: int in range(1, _s.size()):
		var i := n if front else _s.size() - n
		var a := _s[i - 1]
		var b := _s[i]
		if (b.y > a.y) != front or y <= minf(a.y, b.y) or y > maxf(a.y, b.y): continue
		if absf(y - a.y) < 0.001 or absf(y - b.y) < 0.001: return
		_s.insert(i, a.lerp(b, inverse_lerp(a.y, b.y, y)))
		return


# ---- the shape ----------------------------------------------------------------------------

## Half the car's width at a place on its side.
func _wide(x: float, y: float) -> float:
	var w := half
	var reach := minf(0.95, float(spec.long) * 0.4)
	var f := clampf((x - (front_x - reach)) / reach, 0.0, 1.1)
	w -= float(spec.front_in) * f * f * f
	var b := clampf(((back_x + reach) - x) / reach, 0.0, 1.1)
	w -= float(spec.back_in) * b * b * b
	var belt := float(spec.belt)
	var high := float(spec.high)
	if y > belt: w -= float(spec.lean) * pow((y - belt) / (high - belt), 1.25)
	else:
		var low := (belt * 0.82 - y) / belt
		w -= 0.045 * low * low
	var crease := float(spec.crease)
	if crease > 0.0: w -= 0.009 * smoothstep(crease - 0.004, crease + 0.022, y) * (1.0 - smoothstep(crease + 0.03, crease + 0.16, y))
	var arch := float(spec.tyre) + 0.05
	for wheel: float in spec.wheels:
		var d := Vector2(x - wheel, y - float(spec.tyre)).length() - arch
		if d < 0.07: w += 0.014 * (1.0 - smoothstep(0.0, 0.07, d))
	return w


func _right(x: float, y: float) -> Vector3: return Vector3(x, y, _wide(x, y))
func _left(x: float, y: float) -> Vector3: return Vector3(x, y, -_wide(x, y))


## A point of the wrap: `s` along the outline, `t` across in metres of the car's nominal width.
func _wrap(s: float, t: float) -> Vector3:
	var i := clampi(_along.bsearch(s) - 1, 0, _along.size() - 2)
	var k := (s - _along[i]) / maxf(_along[i + 1] - _along[i], 1e-5)
	var p := _s[i].lerp(_s[i + 1], k)
	var out := _n[i].lerp(_n[i + 1], k)
	var q := t / half
	var crown := (0.016 + 0.030 * absf(out.x)) * (1.0 - q * q)
	return Vector3(p.x + out.x * crown, p.y + out.y * crown, lerpf(_across[i], _across[i + 1], k) * q)


## How far along the outline the front (or the back) reaches a height.
func _front(y: float) -> float:
	for i: int in range(1, _s.size()):
		if _s[i].y >= y and _s[i].y > _s[i - 1].y: return lerpf(_along[i - 1], _along[i], clampf(inverse_lerp(_s[i - 1].y, _s[i].y, y), 0.0, 1.0))
	return 0.0


func _back(y: float) -> float:
	for i: int in range(_s.size() - 2, -1, -1):
		if _s[i].y >= y and _s[i].y > _s[i + 1].y: return lerpf(_along[i + 1], _along[i], clampf(inverse_lerp(_s[i + 1].y, _s[i].y, y), 0.0, 1.0))
	return _along[_along.size() - 1]


func _normal(surface: Callable, u: float, t: float, out: float) -> Vector3:
	var du: Vector3 = (surface.call(u + 0.004, t) as Vector3) - (surface.call(u - 0.004, t) as Vector3)
	var dv: Vector3 = (surface.call(u, t + 0.004) as Vector3) - (surface.call(u, t - 0.004) as Vector3)
	return du.cross(dv).normalized() * out


static func _round_points(list: Array, from := 0) -> PackedVector2Array:
	var points: Array = []
	for i: int in range(from, list.size()): points.append(Vector3(list[i][0], list[i][1], list[i][2]))
	var made := Kit.rounded(points, 0.5)
	if Geometry2D.is_polygon_clockwise(made): made.reverse()
	return made


static func _box(u0: float, v0: float, u1: float, v1: float, round_by := 0.02) -> PackedVector2Array:
	return _round_points([[minf(u0, u1), minf(v0, v1), round_by], [maxf(u0, u1), minf(v0, v1), round_by], [maxf(u0, u1), maxf(v0, v1), round_by], [minf(u0, u1), maxf(v0, v1), round_by]])


## The thin holes a cut line makes, one a straight piece of it.
static func _cuts(line: Array, wide := GAP) -> Array:
	var made: Array = []
	for i: int in line.size() - 1:
		var a := Vector2(line[i][0], line[i][1])
		var b := Vector2(line[i + 1][0], line[i + 1][1])
		var along := (b - a).normalized()
		var off := Vector2(-along.y, along.x) * wide * 0.5
		a -= along * wide * 0.5
		b += along * wide * 0.5
		made.append(PackedVector2Array([a - off, b - off, b + off, a + off]))
	return made


static func _steps(from: float, to: float, step: float, also: Array = []) -> PackedFloat32Array:
	var list: Array[float] = []
	var count := maxi(1, ceili((to - from) / step))
	for i: int in count + 1: list.append(lerpf(from, to, float(i) / float(count)))
	for more: float in also:
		if more <= from or more >= to: continue
		for k: int in range(list.size() - 1, -1, -1):
			if absf(list[k] - more) < step * 0.3 and k > 0 and k < list.size() - 1 and not also.has(list[k]): list.remove_at(k)
		list.append(more)
	list.sort()
	return PackedFloat32Array(list)


static func _grown(p: PackedVector2Array, by: float) -> PackedVector2Array:
	var made: Array = Geometry2D.offset_polygon(p, by)
	return made[0] if not made.is_empty() else p


static func _centre(p: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for q: Vector2 in p: sum += q
	return sum / float(p.size())


# ---- the skin -----------------------------------------------------------------------------

func _shell(open: bool) -> void:
	var side_outline := _edge.duplicate()
	if Geometry2D.is_polygon_clockwise(side_outline): side_outline.reverse()
	var tyre := float(spec.tyre)
	var arch := tyre + 0.05
	var arches: Array = []
	for x: float in spec.wheels:
		var round_arch := PackedVector2Array()
		var pieces := 10 if plain else 22
		for k: int in pieces: round_arch.append(Vector2(x, tyre) + Vector2.from_angle(TAU * float(k) / float(pieces)) * arch)
		arches.append(round_arch)
	var us := _steps(back_x - 0.1, front_x + 0.1, 0.55 if plain else (0.40 if spec.has("coarse") else 0.26))
	var crease := float(spec.crease)
	var bends: Array = []
	if not plain:
		bends.append(float(spec.belt))
		if crease > 0.0: bends.append_array([crease - 0.004, crease + 0.022, crease + 0.10])
	var vs := _steps(0.1, float(spec.high) + 0.1, 0.42 if plain else 0.21, bends)
	var skirt := float(spec.skirt)
	var big := 60.0
	var above := PackedVector2Array([Vector2(-big, skirt), Vector2(big, skirt), Vector2(big, big), Vector2(-big, big)])
	var below := PackedVector2Array([Vector2(-big, -big), Vector2(big, -big), Vector2(big, skirt), Vector2(-big, skirt)])
	# [see through?, outline, the side it is on (both if left out)]
	var glass: Array = []
	for entry: Array in spec.side_glass: glass.append([bool(entry[0]), _round_points(entry, 1)])
	if spec.has("bus"): glass = _bus_glass()
	var door := PackedVector2Array()
	if open and spec.has("door"): door = _round_points(spec.door)
	for side: float in [1.0, -1.0]:
		var surface: Callable = _right if side > 0.0 else _left
		var opened := side > 0.0 and not door.is_empty()
		var holes: Array = arches.duplicate()
		var windows: Array = []
		for entry: Array in glass:
			if entry.size() > 2 and not is_equal_approx(float(entry[2]), side): continue
			if opened and Geometry2D.is_point_in_polygon(_centre(entry[1]), door): continue
			windows.append(entry[1])
		if opened: holes.append(door)
		var outer := holes.duplicate()
		outer.append_array(windows)
		if not plain:
			for line: Array in spec.gaps:
				for cut: PackedVector2Array in _cuts(line):
					if not opened or not Geometry2D.is_point_in_polygon(_centre(cut), _grown(door, 0.02)): outer.append(cut)
			outer.append_array(_cuts([[float(spec.wheels[0]) + arch * 0.8, _bumper() + GAP * 0.5], [front_x + 0.1, _bumper() + GAP * 0.5]]))
			if spec.has("flap") and side < 0.0:
				var fx := float(spec.flap[0])
				var fy := float(spec.flap[1])
				outer.append_array(_cuts([[fx - 0.085, fy - 0.07], [fx + 0.085, fy - 0.07], [fx + 0.085, fy + 0.07], [fx - 0.085, fy + 0.07], [fx - 0.085, fy - 0.07]], 0.0035))
		kit.paint(Color.WHITE, Kit.PAINT)
		for part: PackedVector2Array in Geometry2D.intersect_polygons(side_outline, above): kit.drape(part, outer, surface, side, us, vs)
		kit.paint(TRIM, Kit.PLASTIC)
		for part: PackedVector2Array in Geometry2D.intersect_polygons(side_outline, below): kit.drape(part, outer, surface, side, us, vs)
		# The wells: the arch turned in, and the dark at their backs.
		kit.paint(BLACK, Kit.MATTE)
		for k: int in arches.size():
			kit.reveal(arches[k], surface, side, 0.10 if plain else 0.30, 0.2)
			var x: float = spec.wheels[k]
			var z := (_wide(x, tyre + arch * 0.5) - 0.30) * side
			var first := kit.v.size()
			for p: Vector2 in arches[k]: kit.vertex(Vector3(p.x, maxf(p.y, 0.16), z), Vector3(0, 0, side))
			for m: int in range(1, (arches[k] as PackedVector2Array).size() - 1): kit.face(first, first + m, first + m + 1)
		for entry: Array in glass:
			if windows.has(entry[1]) and (entry.size() < 3 or is_equal_approx(float(entry[2]), side)): _window(kit, entry[1], surface, side, us, vs, bool(entry[0]))
		_mirror(side)
		if plain: continue
		# Behind the skin: the dark the gaps open onto, and the inside of the car.
		var behind := holes.duplicate()
		behind.append_array(windows)
		var wide_us := _steps(back_x - 0.1, front_x + 0.1, 0.60)
		var wide_vs := _steps(0.1, float(spec.high) + 0.1, 0.45)
		kit.paint(BLACK, Kit.MATTE)
		kit.drape(_grown(side_outline, -0.02), behind, surface, side, wide_us, wide_vs, -0.014)
		if not spec.has("bus"):
			kit.paint(CABIN, Kit.PLASTIC)
			kit.drape(_grown(side_outline, -0.03), behind, surface, -side, wide_us, wide_vs, 0.045)
		if opened:
			kit.paint(Color.WHITE, Kit.PAINT)
			kit.reveal(door, surface, side, 0.07)
		for handle: Array in spec.handles:
			if opened and Geometry2D.is_point_in_polygon(Vector2(handle[0], handle[1]), door): continue
			_handle(float(handle[0]), float(handle[1]), surface, side)
	if not door.is_empty(): _open_door(door, glass, us, vs)
	_edges()
	_across_parts()
	if not plain: _inside()


## The rubber and the pane.
func _window(tool: Kit, pane: PackedVector2Array, surface: Callable, out: float, us: PackedFloat32Array, vs: PackedFloat32Array, clear: bool, rubber := 0.016) -> void:
	if plain:
		tool.paint(PANE * 0.5, Kit.DARK_GLASS)
		tool.drape(pane, [], surface, out, us, vs, -0.002)
		return
	var inner := _grown(pane, -rubber)
	tool.paint(BLACK, Kit.RUBBER)
	tool.drape(pane, [inner], surface, out, us, vs, -0.003)
	if clear:
		var see: Kit = tool.pane()
		see.paint(PANE, Kit.DARK_GLASS)
		see.drape(inner, [], surface, out, us, vs, -0.006)
	else:
		tool.paint(PANE * 0.35, Kit.DARK_GLASS)
		tool.drape(inner, [], surface, out, us, vs, -0.006)


func _handle(x: float, y: float, surface: Callable, side: float) -> void:
	var p: Vector3 = surface.call(x, y)
	var normal := _normal(surface, x, y, side)
	var along := (Vector3.RIGHT - normal * normal.x).normalized()
	var turn := Basis(along, normal.cross(along), normal)
	kit.paint(BLACK, Kit.PLASTIC)
	kit.box(p, Vector3(0.10, 0.052, 0.006), 0.0, turn)
	kit.paint(Color.WHITE, Kit.PAINT)
	kit.box(p + normal * 0.028, Vector3(0.175, 0.026, 0.016), 0.007, turn)
	for end: float in [-0.075, 0.075]: kit.box(p + along * end + normal * 0.012, Vector3(0.022, 0.024, 0.030), 0.0, turn)


func _mirror(side: float) -> void:
	var x := float(spec.mirror[0])
	var y := float(spec.mirror[1])
	var root := Vector3(x, y, _wide(x, y) * side)
	if spec.has("bus"):
		kit.paint(BLACK, Kit.PLASTIC)
		kit.pipe(PackedVector3Array([root + Vector3(-0.1, 0.55, -0.1 * side), root + Vector3(0.22, 0.50, 0.04 * side), root + Vector3(0.26, 0.10, 0.10 * side)]), 0.016, 6)
		kit.box(root + Vector3(0.26, -0.06, 0.10 * side), Vector3(0.11, 0.40, 0.22), 0.04)
		kit.paint(Color(0.30, 0.33, 0.36), Kit.CHROME)
		kit.box(root + Vector3(0.203, -0.06, 0.10 * side), Vector3(0.004, 0.34, 0.17))
		return
	var big: bool = spec.has("tall_mirror")
	var tall := 0.27 if big else 0.145
	var out := root + Vector3(-0.015, 0.075 + tall * 0.12, 0.115 * side)
	kit.paint(BLACK, Kit.PLASTIC)
	kit.box(root + Vector3(0.0, 0.02, 0.035 * side), Vector3(0.07, 0.035, 0.11), 0.012)
	var turn := Basis(Vector3.UP, 0.16 * side)
	if not big: kit.paint(Color.WHITE, Kit.PAINT)
	kit.box(out, Vector3(0.085, tall, 0.175), 0.036, turn)
	kit.paint(Color(0.30, 0.33, 0.36), Kit.CHROME)
	kit.box(out + turn * Vector3(-0.0435, 0, 0), Vector3(0.004, tall - 0.05, 0.135), 0.0, turn)


## The right front door standing open, hung from its front edge.
func _open_door(door: PackedVector2Array, glass: Array, us: PackedFloat32Array, vs: PackedFloat32Array) -> void:
	var hinge := -INF
	for p: Vector2 in door: hinge = maxf(hinge, p.x)
	var pin := Vector3(hinge, 0.0, _wide(hinge, 0.8) - 0.02)
	var was := kit.at
	kit.at = was * Transform3D(Basis(Vector3.UP, deg_to_rad(58.0)), pin) * Transform3D(Basis.IDENTITY, -pin)
	var leaf := _grown(door, -0.004)
	var mine: Array = []
	var holes: Array = []
	for entry: Array in glass:
		if Geometry2D.is_point_in_polygon(_centre(entry[1]), door):
			mine.append(entry)
			holes.append(entry[1])
	kit.paint(Color.WHITE, Kit.PAINT)
	kit.drape(leaf, holes, _right, 1.0, us, vs)
	# Its edge, facing away from its middle.
	for i: int in leaf.size():
		var a := _right(leaf[i].x, leaf[i].y)
		var b := _right(leaf[(i + 1) % leaf.size()].x, leaf[(i + 1) % leaf.size()].y)
		var deep := Vector3(0, 0, -0.055)
		var out := (b - a).cross(deep).normalized()
		if out.dot(a - _right(_centre(leaf).x, _centre(leaf).y)) < 0.0: out = -out
		kit.quad(a, b, b + deep, a + deep, out)
	if not plain:
		kit.paint(CABIN, Kit.PLASTIC)
		kit.drape(leaf, holes, _right, -1.0, us, vs, 0.055)
		var belt := float(spec.belt)
		var middle := _centre(door)
		kit.box(Vector3(middle.x - 0.08, belt - 0.24, _wide(middle.x, belt - 0.24) - 0.075), Vector3(0.46, 0.07, 0.06), 0.02)
		for handle: Array in spec.handles:
			if Geometry2D.is_point_in_polygon(Vector2(handle[0], handle[1]), door): _handle(float(handle[0]), float(handle[1]), _right, 1.0)
	for entry: Array in mine: _window(kit, entry[1], _right, 1.0, us, vs, bool(entry[0]))
	kit.at = was


## The round between wrap and sides, all the way over, both edges. Lamps run on round it.
func _edges() -> void:
	var arc := 2 if plain else 4
	var lamps: Array = _lamp_bands()
	var skirt := float(spec.skirt)
	var cut := _near_cut(_front(_bumper()))
	for side: float in [1.0, -1.0]:
		var surface: Callable = _right if side > 0.0 else _left
		var rows: Array = []
		for i: int in _s.size():
			var from := _normal(surface, _edge[i].x, _edge[i].y, side)
			var to := _normal(_wrap, clampf(_along[i], 0.005, _along[_along.size() - 1] - 0.005), half * 0.995 * side, 1.0)
			var centre := Vector3(_edge[i].x, _edge[i].y, _across[i] * side)
			var row: Array = []
			for k: int in arc + 1:
				var turn := PI * 0.5 * float(k) / float(arc)
				var out := Vector3(_n[i].x * sin(turn), _n[i].y * sin(turn), cos(turn) * side)
				row.append([centre + out * _r[i], from.slerp(to, float(k) / float(arc))])
			rows.append(row)
		for i: int in _s.size() - 1:
			var middle := (_along[i] + _along[i + 1]) * 0.5
			kit.paint(Color.WHITE, Kit.PAINT)
			if (_s[i].y + _s[i + 1].y) * 0.5 < skirt: kit.paint(TRIM, Kit.PLASTIC)
			for band: Array in lamps:
				if middle > float(band[0]) and middle < float(band[1]): kit.paint(band[2], Kit.LENS)
			if not plain and absf(_along[i] - cut) < 0.0005 and _along[i + 1] - cut < GAP * 2.0: kit.paint(BLACK, Kit.MATTE)
			for k: int in arc:
				var a := kit.vertex(rows[i][k][0], rows[i][k][1])
				var b := kit.vertex(rows[i + 1][k][0], rows[i + 1][k][1])
				var d := kit.vertex(rows[i + 1][k + 1][0], rows[i + 1][k + 1][1])
				var e := kit.vertex(rows[i][k + 1][0], rows[i][k + 1][1])
				kit.face(a, b, d)
				kit.face(a, d, e)


## The lamps' stretches of the outline, moved to the nearest cut so that edge and face agree.
func _lamp_bands() -> Array:
	var bands: Array = []
	if spec.has("front_lamp"): bands.append([_near_cut(_front(float(spec.front_lamp[0]))), _near_cut(_front(float(spec.front_lamp[1]))), FRONT_LENS, float(spec.front_lamp[2])])
	if spec.has("tail_lamp"):
		bands.append([_near_cut(_back(float(spec.tail_lamp[1]))), _near_cut(_back(_split())), TAIL_LENS, float(spec.tail_lamp[2])])
		bands.append([_near_cut(_back(_split())), _near_cut(_back(float(spec.tail_lamp[0]))), CLEAR_LENS, float(spec.tail_lamp[2])])
	return bands


func _near_cut(s: float) -> float:
	var best := _along[0]
	for cut: float in _along:
		if absf(cut - s) < absf(best - s): best = cut
	return best


## Everything on the wrap: bumpers, bonnet, screen, roof, tail.
func _across_parts() -> void:
	var last := _along[_along.size() - 1]
	var whole := PackedVector2Array([Vector2(0, -half), Vector2(last, -half), Vector2(last, half), Vector2(0, half)])
	var ts := _steps(-half, half, half if plain else half / 2.0)
	var holes: Array = []
	var screens: Array = []
	var deep := half - 0.035
	var s0 := _front(float(spec.screen[0]))
	var s1 := _front(float(spec.screen[1]))
	screens.append([_round_points([[s0, -deep, 0.07], [s1, -deep + 0.015, 0.06], [s1, deep - 0.015, 0.06], [s0, deep, 0.07]]), not spec.has("bus")])
	if not (spec.back_glass as Array).is_empty():
		s0 = _back(float(spec.back_glass[1]))
		s1 = _back(float(spec.back_glass[0]))
		var d := deep - (0.10 if spec.has("gate") else 0.05)
		screens.append([_round_points([[s0, -d, 0.06], [s1, -d, 0.07], [s1, d, 0.07], [s0, d, 0.06]]), spec.has("bed")])
	for screen: Array in screens: holes.append(screen[0])
	var lamps: Array = []
	for band: Array in _lamp_bands():
		for side: float in [1.0, -1.0]:
			var shape := PackedVector2Array([Vector2(band[0], (half - float(band[3])) * side), Vector2(band[1], (half - float(band[3]) * 0.86) * side), Vector2(band[1], (half + 0.01) * side), Vector2(band[0], (half + 0.01) * side)])
			if Geometry2D.is_polygon_clockwise(shape): shape.reverse()
			lamps.append([shape, band[2], side])
			holes.append(_grown(shape, 0.003))
	var mouth := PackedVector2Array()
	if not (spec.mouth as Array).is_empty():
		var wide := float(spec.mouth[2])
		mouth = _round_points([[_front(float(spec.mouth[0])), -wide, 0.03], [_front(float(spec.mouth[0])), wide, 0.03], [_front(float(spec.mouth[1])), wide * 0.92, 0.04], [_front(float(spec.mouth[1])), -wide * 0.92, 0.04]])
		holes.append(mouth)
	if not plain:
		var cut := _near_cut(_front(_bumper()))
		holes.append(PackedVector2Array([Vector2(cut, -half - 0.1), Vector2(cut + GAP, -half - 0.1), Vector2(cut + GAP, half + 0.1), Vector2(cut, half + 0.1)]))
		if spec.has("bonnet"):
			var b0 := _front(float(spec.bonnet[0]))
			var b1 := _front(float(spec.bonnet[1]))
			holes.append_array(_cuts([[b1, -half + 0.012], [b0 + 0.03, -half + 0.03], [b0, -half + 0.09], [b0, half - 0.09], [b0 + 0.03, half - 0.03], [b1, half - 0.012]]))
		if spec.has("gate"):
			var g0 := _back(float(spec.gate[1]))
			var g1 := _back(float(spec.gate[0]))
			holes.append_array(_cuts([[g0, 0.0], [g0, -half + 0.03], [g1 - 0.03, -half + 0.03], [g1, -half + 0.08], [g1, half - 0.08], [g1 - 0.03, half - 0.03], [g0, half - 0.03], [g0, 0.0]]))
	var skirt_front := _front(float(spec.skirt))
	var skirt_back := _back(float(spec.skirt)) if not spec.has("middle") else last
	kit.paint(Color.WHITE, Kit.PAINT)
	kit.drape(PackedVector2Array([Vector2(skirt_front, -half), Vector2(skirt_back, -half), Vector2(skirt_back, half), Vector2(skirt_front, half)]), holes, _wrap, 1.0, _along, ts)
	kit.paint(TRIM, Kit.PLASTIC)
	for part: Array in [[0.0, skirt_front], [skirt_back, last]]:
		if float(part[1]) - float(part[0]) > 0.01: kit.drape(PackedVector2Array([Vector2(part[0], -half), Vector2(part[1], -half), Vector2(part[1], half), Vector2(part[0], half)]), holes, _wrap, 1.0, _along, ts)
	for screen: Array in screens: _window(kit, screen[0], _wrap, 1.0, _along, ts, bool(screen[1]), 0.035)
	# A dark strip from lamp to lamp: there is no grille to cool an engine that is not there.
	var strip := half - float(spec.front_lamp[2]) - 0.012
	var low_y := lerpf(float(spec.front_lamp[0]), float(spec.front_lamp[1]), 0.12)
	var high_y := lerpf(float(spec.front_lamp[0]), float(spec.front_lamp[1]), 0.55)
	kit.paint(BLACK, Kit.LENS)
	kit.drape(_round_points([[_front(low_y), -strip, 0.01], [_front(high_y), -strip, 0.01], [_front(high_y), strip, 0.01], [_front(low_y), strip, 0.01]]), [], _wrap, 1.0, _along, ts, 0.002)
	for lamp: Array in lamps:
		kit.paint(lamp[1], Kit.LENS)
		kit.drape(lamp[0], [], _wrap, 1.0, _along, ts, -0.001)
		if plain or lamp[1] == CLEAR_LENS: continue
		# The light guide inside the lens: a line along its foot in front, up its length behind.
		var low := Kit._bounds(lamp[0])
		var front: bool = lamp[1] == FRONT_LENS
		kit.paint(Color(0.93, 0.94, 0.95) if front else Color(0.72, 0.05, 0.04), Kit.ENAMEL)
		var bar := Rect2(low.position + Vector2(0.018, 0.02), Vector2(0.016, low.size.y - 0.035)) if front else Rect2(low.position + Vector2(0.02, low.size.y * 0.42), Vector2(low.size.x - 0.04, 0.018))
		kit.drape(PackedVector2Array([bar.position, Vector2(bar.end.x, bar.position.y), bar.end, Vector2(bar.position.x, bar.end.y)]), [], _wrap, 1.0, _along, ts, 0.0015)
		if front:
			# The projector.
			var ps := low.position.x + low.size.x * 0.60
			var pt := (half - float(spec.front_lamp[2]) * 0.52) * float(lamp[2])
			var eye := Transform3D(Kit.standing(_normal(_wrap, ps, pt, 1.0)), _wrap(ps, pt))
			kit.paint(Color(0.62, 0.64, 0.66), Kit.CHROME)
			kit.lathe(eye, PackedVector2Array([Vector2(low.size.x * 0.33, 0.0015), Vector2(low.size.x * 0.30, 0.006), Vector2(low.size.x * 0.25, 0.003)]), 14)
			kit.paint(Color(0.30, 0.32, 0.34), Kit.DARK_GLASS)
			kit.lathe(eye, PackedVector2Array([Vector2(low.size.x * 0.25, 0.003), Vector2(low.size.x * 0.15, 0.009), Vector2(0, 0.012)]), 12)
	if not mouth.is_empty():
		kit.paint(BLACK, Kit.MATTE)
		kit.drape(mouth, [], _wrap, 1.0, _along, ts, -0.045)
		if not plain: kit.reveal(mouth, _wrap, 1.0, 0.045)
	_plates()
	if plain: return
	kit.paint(BLACK, Kit.MATTE)
	var behind: Array = []
	for screen: Array in screens: behind.append(screen[0])
	if not mouth.is_empty(): behind.append(mouth)
	var rough := PackedFloat32Array()
	for i: int in range(0, _along.size(), 2): rough.append(_along[i])
	if rough[rough.size() - 1] < last: rough.append(last)
	kit.drape(whole, behind, _wrap, 1.0, rough, _steps(-half, half, half), -0.016)
	if not spec.has("bus"):
		# The headlining, seen from below.
		kit.paint(LINING, Kit.CLOTH)
		kit.drape(whole, behind, _wrap, -1.0, rough, _steps(-half, half, half), 0.05)
	# Wipers, parked at the foot of the screen.
	var foot := _front(float(spec.screen[0]))
	kit.paint(BLACK, Kit.PLASTIC)
	for pair: Array in [[half * 0.52, -half * 0.14], [-half * 0.10, -half * 0.80]]:
		var arm := PackedVector3Array()
		for k: int in 4:
			var t := float(k) / 3.0
			var s := foot + 0.005 + 0.055 * sin(t * PI * 0.62)
			var across := lerpf(float(pair[0]), float(pair[1]), t)
			arm.append(_wrap(s, across) + _normal(_wrap, s, across, 1.0) * (0.028 - 0.014 * t))
		kit.pipe(arm, 0.0055, 4)
		kit.lathe(Transform3D(Kit.standing(_normal(_wrap, foot, float(pair[0]), 1.0)), _wrap(foot + 0.004, float(pair[0]))), PackedVector2Array([Vector2(0.015, 0), Vector2(0.012, 0.034), Vector2(0, 0.036)]), 8)


func _plates() -> void:
	var heights: Array = spec.plates
	for k: int in heights.size():
		var s := _front(float(heights[k])) if k == 0 else _back(float(heights[k]))
		var out := Vector3(1, 0, 0) if k == 0 else Vector3(-1, 0, 0)
		_plate(_wrap(s, 0.0) + out * 0.012, out)


func _plate(p: Vector3, out: Vector3) -> void:
	var turn := Basis(Vector3.UP.cross(out), Vector3.UP, out)
	if not plain:
		kit.paint(TRIM, Kit.PLASTIC)
		kit.box(p - out * 0.004, Vector3(0.345, 0.18, 0.010), 0.0, turn)
	kit.paint(Color.WHITE, Kit.PLATE)
	kit.panel(Transform3D(turn, p + out * 0.0025), 0.33, 0.165, Rect2(0, 0, Kit.PRINTS, Kit.PRINTS))


# ---- inside -------------------------------------------------------------------------------

func _inside() -> void:
	if spec.has("bus"): return
	var floor_y := float(spec.tyre) + 0.12
	var wide := half - 0.07
	kit.paint(BLACK, Kit.CLOTH)
	kit.quad(Vector3(back_x + 0.1, floor_y, -wide), Vector3(front_x - 0.2, floor_y, -wide), Vector3(front_x - 0.2, floor_y, wide), Vector3(back_x + 0.1, floor_y, wide), Vector3.UP)
	# The dash, from side to side, its top falling away to the screen.
	var dash := float(spec.dash)
	var belt := float(spec.belt)
	kit.paint(CABIN, Kit.PLASTIC)
	kit.box(Vector3(dash, belt - 0.10, 0), Vector3(0.36, 0.24, wide * 1.9), 0.06, Basis(Vector3.BACK, -0.10))
	kit.box(Vector3(dash + 0.02, belt - 0.36, 0), Vector3(0.22, 0.40, 0.30), 0.03)
	# The wheel is on the right.
	var driver: Array = spec.seats[0]
	var hub := Vector3(dash - 0.27, belt - 0.01, float(driver[1]))
	var lean := Basis(Vector3.BACK, -0.45)
	var ring := PackedVector3Array()
	for k: int in 14: ring.append(hub + lean * Vector3(0, cos(TAU * float(k) / 14.0), sin(TAU * float(k) / 14.0)) * 0.178)
	kit.paint(BLACK, Kit.PLASTIC)
	kit.pipe(ring, 0.013, 5, true)
	kit.box(hub, Vector3(0.045, 0.10, 0.15), 0.02, lean)
	for z: float in [-0.12, 0.12]: kit.box(hub + Vector3(0, 0, z), Vector3(0.018, 0.028, 0.12), 0.0, lean)
	kit.rod(hub, hub + lean * Vector3(0.26, 0, 0), 0.03, 6)
	for seat: Array in spec.seats:
		var x := float(seat[0])
		var z := float(seat[1])
		var across := float(seat[2])
		var high := floor_y + 0.30
		kit.paint(SEAT, Kit.CLOTH)
		kit.box(Vector3(x, high, z), Vector3(0.48, 0.15, across), 0.05, Basis(Vector3.BACK, 0.06))
		kit.box(Vector3(x - 0.27, high + 0.31, z), Vector3(0.13, 0.56, across), 0.05, Basis(Vector3.BACK, 0.17))
		var heads: Array = [z] if across < 0.6 else [z - across * 0.27, z + across * 0.27]
		for head: float in heads: kit.box(Vector3(x - 0.36, high + 0.69, head), Vector3(0.09, 0.17, 0.25), 0.035, Basis(Vector3.BACK, 0.12))


# ---- wheels -------------------------------------------------------------------------------

func _wheel(x: float, side: float) -> void:
	var tyre := float(spec.tyre)
	var rim := float(spec.rim)
	var tread := float(spec.tread)
	var out := _wide(x, tyre + 0.2) - 0.012
	if x < 0.0 and spec.has("twin"): out = 0.98
	var spot := Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, side), Vector3(0, -side, 0)), Vector3(x, tyre, (out - tread * 0.5) * side))
	var h := tread * 0.5
	var sides := 12 if plain else 22
	kit.paint(BLACK, Kit.RUBBER)
	if plain:
		kit.lathe(spot, PackedVector2Array([Vector2(tyre, -h), Vector2(tyre, h - 0.02), Vector2(tyre - 0.03, h), Vector2(rim, h - 0.004)]), sides)
		kit.paint(Color(0.42, 0.43, 0.44), Kit.STEEL)
		kit.lathe(spot, PackedVector2Array([Vector2(rim, h - 0.02), Vector2(0, h - 0.03)]), sides)
		return
	kit.lathe(spot, PackedVector2Array([Vector2(rim, -h), Vector2(tyre - 0.022, -h), Vector2(tyre - 0.004, -h + 0.016), Vector2(tyre, -h + 0.034), Vector2(tyre, h - 0.034), Vector2(tyre - 0.004, h - 0.016), Vector2(tyre - 0.022, h - 0.001), Vector2((tyre + rim) * 0.5, h + 0.004), Vector2(rim + 0.004, h - 0.006)]), sides)
	kit.paint(Color(0.50, 0.51, 0.52), Kit.STEEL)
	kit.lathe(spot, PackedVector2Array([Vector2(rim + 0.005, h - 0.006), Vector2(rim - 0.006, h - 0.002), Vector2(rim - 0.014, h - 0.012), Vector2(rim - 0.018, h - 0.05)]), sides)
	var spokes := int(spec.spokes)
	if spokes > 0:
		kit.paint(BLACK, Kit.MATTE)
		kit.lathe(spot, PackedVector2Array([Vector2(rim - 0.016, h - 0.05), Vector2(0, h - 0.055)]), 16)
		kit.paint(Color(0.50, 0.51, 0.53), Kit.STEEL)
		for k: int in spokes:
			var turn := TAU * float(k) / float(spokes)
			var d := Vector3(cos(turn), 0, sin(turn))
			var e := Vector3(-sin(turn), 0, cos(turn))
			var a0 := d * 0.035
			var a1 := d * (rim - 0.012)
			var w0 := 0.020
			var w1 := rim * 0.17
			var top0 := Vector3.UP * (h - 0.014)
			var top1 := Vector3.UP * (h - 0.016)
			var low := Vector3.UP * (h - 0.05)
			kit.quad(spot * (a0 - e * w0 + top0), spot * (a1 - e * w1 + top1), spot * (a1 + e * w1 + top1), spot * (a0 + e * w0 + top0), spot.basis * Vector3.UP)
			for way: float in [-1.0, 1.0]: kit.quad(spot * (a0 + e * w0 * way + top0), spot * (a1 + e * w1 * way + top1), spot * (a1 + e * w1 * 1.2 * way + low), spot * (a0 + e * w0 * 1.2 * way + low), spot.basis * (e * way))
		kit.lathe(spot, PackedVector2Array([Vector2(0.052, h - 0.05), Vector2(0.050, h - 0.012), Vector2(0.034, h - 0.008), Vector2(0, h - 0.007)]), 12)
		return
	# A pressed steel disc: dished, with the hub standing through it, its slots and its nuts.
	kit.paint(Color(0.47, 0.48, 0.49), Kit.STEEL)
	kit.lathe(spot, PackedVector2Array([Vector2(rim - 0.016, h - 0.05), Vector2(rim * 0.80, h - 0.036), Vector2(rim * 0.62, h - 0.018), Vector2(rim * 0.46, h - 0.024), Vector2(rim * 0.40, h - 0.036), Vector2(rim * 0.30, h - 0.036), Vector2(rim * 0.28, h - 0.008), Vector2(0, h - 0.004)]), 20)
	kit.paint(BLACK, Kit.MATTE)
	for k: int in 8:
		var turn := TAU * float(k) / 8.0
		var d := Vector3(cos(turn), 0, sin(turn))
		var e := Vector3(-sin(turn), 0, cos(turn))
		var middle := d * rim * 0.78 + Vector3.UP * (h - 0.030)
		var hub := kit.vertex(spot * middle, spot.basis * Vector3.UP)
		var first := kit.v.size()
		for m: int in 8: kit.vertex(spot * (middle + d * cos(TAU * float(m) / 8.0) * rim * 0.085 + e * sin(TAU * float(m) / 8.0) * rim * 0.14), spot.basis * Vector3.UP)
		for m: int in 8: kit.face(hub, first + m, first + (m + 1) % 8)
	kit.paint(Color(0.36, 0.37, 0.38), Kit.STEEL)
	for k: int in 5:
		var turn := TAU * (float(k) + 0.5) / 5.0
		var p := Vector3(cos(turn), 0, sin(turn)) * rim * 0.35
		kit.rod(spot * (p + Vector3.UP * (h - 0.038)), spot * (p + Vector3.UP * (h - 0.018)), 0.010, 6)


# ---- what is behind the cab ---------------------------------------------------------------

## The kei truck's frame and bed: a floor, three drop sides with their catches, a guard behind
## the cab.
func _bed() -> void:
	var x0 := -1.675
	var x1 := 0.355
	var mid := (x0 + x1) * 0.5
	var long := x1 - x0
	kit.paint(BLACK, Kit.STEEL)
	for z: float in [-0.36, 0.36]: kit.box(Vector3(mid + 0.1, 0.46, z), Vector3(long + 0.4, 0.11, 0.06))
	kit.box(Vector3(-0.94, 0.30, 0), Vector3(0.10, 0.10, 1.1))
	kit.paint(Color.WHITE, Kit.PAINT)
	kit.box(Vector3(mid, 0.635, 0), Vector3(long, 0.05, 1.43), 0.008)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(mid, 0.80, side * 0.70), Vector3(long, 0.29, 0.032), 0.012)
		if plain: continue
		kit.box(Vector3(mid, 0.935, side * 0.70), Vector3(long, 0.035, 0.05), 0.012)
		kit.box(Vector3(mid, 0.80, side * 0.717), Vector3(long - 0.08, 0.05, 0.016), 0.006)
	kit.box(Vector3(x0 + 0.016, 0.80, 0), Vector3(0.032, 0.29, 1.40), 0.012)
	kit.box(Vector3(x1 - 0.02, 0.86, 0), Vector3(0.03, 0.42, 1.40), 0.012)
	if plain: return
	kit.box(Vector3(x0 + 0.016, 0.935, 0), Vector3(0.05, 0.035, 1.40), 0.012)
	# The guard behind the cab.
	for z: float in [-0.62, 0.62]: kit.box(Vector3(x1 - 0.01, 1.14, z), Vector3(0.035, 0.74, 0.035), 0.008)
	kit.box(Vector3(x1 - 0.01, 1.49, 0), Vector3(0.035, 0.035, 1.27), 0.008)
	kit.box(Vector3(x1 - 0.01, 1.25, 0), Vector3(0.03, 0.03, 1.24), 0.008)
	kit.paint(Color(0.45, 0.46, 0.47), Kit.STEEL)
	for side: float in [-1.0, 1.0]:
		for x: float in [x0 + 0.05, x1 - 0.06]: kit.box(Vector3(x, 0.86, side * 0.724), Vector3(0.035, 0.13, 0.02), 0.006)
		for x: float in [x0 + 0.35, mid, x1 - 0.35]: kit.box(Vector3(x, 0.655, side * 0.722), Vector3(0.07, 0.05, 0.02), 0.006)
	# Tail lamps and the bar they hang from.
	kit.paint(TRIM, Kit.PLASTIC)
	kit.box(Vector3(x0 + 0.03, 0.50, 0), Vector3(0.05, 0.07, 1.36), 0.01)
	for side: float in [-1.0, 1.0]:
		kit.paint(TRIM, Kit.PLASTIC)
		kit.box(Vector3(x0 + 0.012, 0.50, side * 0.52), Vector3(0.05, 0.11, 0.27), 0.012)
		kit.paint(TAIL_LENS, Kit.LENS)
		kit.box(Vector3(x0 - 0.012, 0.50, side * 0.56), Vector3(0.012, 0.085, 0.14))
		kit.paint(Color(0.62, 0.28, 0.04), Kit.LENS)
		kit.box(Vector3(x0 - 0.012, 0.50, side * 0.45), Vector3(0.012, 0.085, 0.07))
		# A flap behind each back wheel.
		kit.paint(BLACK, Kit.RUBBER)
		kit.box(Vector3(-1.30, 0.42, side * 0.63), Vector3(0.008, 0.30, 0.16))
	_plate(Vector3(x0 - 0.004, 0.50, 0), Vector3(-1, 0, 0))


## The box truck's frame and its aluminium body.
func _cargo() -> void:
	var x1 := float(spec.cargo[0])
	var x0 := float(spec.cargo[1])
	var wide := float(spec.cargo[2])
	var top := float(spec.cargo[3])
	var foot := 0.84
	var mid := (x0 + x1) * 0.5
	kit.paint(BLACK, Kit.STEEL)
	for z: float in [-0.40, 0.40]: kit.box(Vector3(mid + 0.4, 0.66, z), Vector3(x1 - x0 + 0.8, 0.20, 0.07))
	kit.box(Vector3(mid, 0.80, 0), Vector3(x1 - x0 - 0.1, 0.08, wide - 0.2))
	kit.paint(Color(0.80, 0.81, 0.81), Kit.ENAMEL)
	kit.box(Vector3(mid, (foot + top) * 0.5, 0), Vector3(x1 - x0, top - foot, wide), 0.03)
	if plain: return
	# The aluminium corner rails, the back doors with their bars and hinges.
	kit.paint(Color(0.60, 0.61, 0.62), Kit.STEEL)
	for side: float in [-1.0, 1.0]:
		for y: float in [foot + 0.03, top - 0.035]: kit.box(Vector3(mid, y, side * (wide * 0.5 - 0.01)), Vector3(x1 - x0 + 0.02, 0.085, 0.035), 0.008)
		for x: float in [x0, x1]: kit.box(Vector3(x, (foot + top) * 0.5, side * (wide * 0.5 - 0.03)), Vector3(0.035, top - foot + 0.01, 0.085), 0.008)
	for y: float in [foot + 0.03, top - 0.035]: kit.box(Vector3(x0, y, 0), Vector3(0.035, 0.085, wide), 0.008)
	kit.paint(BLACK, Kit.RUBBER)
	kit.box(Vector3(x0 - 0.003, (foot + top) * 0.5, 0), Vector3(0.010, top - foot - 0.12, 0.018))
	for side: float in [-1.0, 1.0]:
		kit.paint(Color(0.52, 0.53, 0.54), Kit.STEEL)
		kit.rod(Vector3(x0 - 0.028, foot - 0.02, side * 0.13), Vector3(x0 - 0.028, top - 0.02, side * 0.13), 0.014, 8)
		kit.box(Vector3(x0 - 0.04, 1.32, side * 0.24), Vector3(0.02, 0.035, 0.24), 0.006)
		for y: float in [foot + 0.25, (foot + top) * 0.5, top - 0.3]: kit.box(Vector3(x0 - 0.014, y, side * (wide * 0.5 - 0.10)), Vector3(0.022, 0.07, 0.17), 0.006)
		kit.paint(TAIL_LENS, Kit.LENS)
		kit.box(Vector3(x0 - 0.03, 0.62, side * 0.84), Vector3(0.03, 0.10, 0.26), 0.01)
		# The side guard between the axles.
		kit.paint(Color(0.55, 0.56, 0.57), Kit.STEEL)
		for y: float in [0.46, 0.66]: kit.box(Vector3(0.55, y, side * 0.97), Vector3(2.3, 0.09, 0.025), 0.008)
		for x: float in [-0.45, 0.55, 1.55]: kit.box(Vector3(x, 0.62, side * 0.94), Vector3(0.05, 0.42, 0.03))
		kit.paint(BLACK, Kit.RUBBER)
		kit.box(Vector3(-2.16, 0.48, side * 0.86), Vector3(0.010, 0.52, 0.42))
	kit.paint(TRIM, Kit.STEEL)
	kit.box(Vector3(x0 + 0.05, 0.50, 0), Vector3(0.10, 0.12, wide - 0.1), 0.01)
	kit.box(Vector3(-0.1, 0.62, -0.72), Vector3(0.62, 0.34, 0.36), 0.04)
	_plate(Vector3(x0 - 0.016, 0.64, 0), Vector3(-1, 0, 0))


## The bus's panes: long ones down both sides, and the two doors on the left.
func _bus_glass() -> Array:
	var list: Array = []
	for side: float in [1.0, -1.0]:
		var at: Array = [4.72, 3.55, 2.02, 0.49, -1.04, -2.57, -4.10]
		for k: int in at.size() - 1:
			if side < 0.0 and (k == 0 or k == 3): continue
			list.append([false, _box(float(at[k + 1]) + 0.045, 1.22 if k > 0 else 1.10, float(at[k]) - 0.045, 2.46, 0.07), side])
	for door: Array in [[4.68, 3.62], [0.46, -1.02]]:
		var mid := (float(door[0]) + float(door[1])) * 0.5
		for pair: Array in [[float(door[0]) - 0.02, mid + 0.02], [mid - 0.02, float(door[1]) + 0.02]]: list.append([false, _box(float(pair[0]), 0.52, float(pair[1]), 2.40, 0.06), -1.0])
	return list


func _bus() -> void:
	kit.paint(PANE * 0.3, Kit.DARK_GLASS)
	var p := _wrap(_front(2.56), 0.0)
	kit.box(p + Vector3(-0.03, 0.10, 0), Vector3(0.10, 0.26, 1.75), 0.03)
	kit.paint(Color(0.72, 0.73, 0.73), Kit.ENAMEL)
	kit.box(Vector3(-2.2, 3.06, 0), Vector3(2.6, 0.20, 1.5), 0.06)
	kit.box(Vector3(1.9, 3.04, 0), Vector3(1.9, 0.16, 1.4), 0.06)
	if plain: return
	kit.paint(Color(0.80, 0.50, 0.12), Kit.ENAMEL)
	kit.words("回送", Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), p + Vector3(0.0225, 0.10, 0)), 0.9, 0.17)
