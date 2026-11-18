extends Node3D
## A real edge for one side of a Map 1 street: precast gutter and kerb units, and the raised
## footway behind them. The road itself stays the painted ground for now.
##
## Built from one entry of "street_edges" in the generated map file (the street's centre line,
## its width and its footway width). Sizes are a Tokyo homes street's:
##   kerb     14 cm wide, 13 cm high, its top edges chamfered, in units 60 cm long
##   gutter   22 cm wide, cast with the kerb unit, falling towards the kerb so water runs there
##   footway  from the kerb's back to the footway width, level with the kerb's top
## The edge stops wherever the ground picture shows road on that side (a side street, a
## turning circle), one unit short of it: the corner pieces are not built yet.
##
## One mesh and one draw call for the whole edge; one body to stand on. The kerb is a 13 cm
## step, which the player's own step-up (32 cm) takes.

const UNIT := 0.6            # one precast unit along the street
const JOINT := 0.006         # the gap between two units
const KERB_WIDE := 0.14
const KERB_HIGH := 0.13
const CHAMFER := 0.013
const GUTTER_WIDE := 0.22
const GUTTER_LIP := 0.02     # the gutter's road edge stands this far above the painted road
const GUTTER_LOW := 0.008    # and it falls to this at the kerb's foot
const FOOT := 0.05           # how far every piece goes down into the ground
const CONCRETE := Color(0.47, 0.46, 0.43)
const KERB_ALPHA_BASE := 0.2     # alpha = base + scale * (metres above the road at the kerb face)
const KERB_ALPHA_SCALE := 2.0    # -0.05 m to +0.13 m of concrete gives 0.10 to 0.46
const CHANNEL := Color(0.33, 0.34, 0.31)       # the gutter's floor, where the water and the dirt go
const FOOTWAY := Color(0.17, 0.17, 0.18)      # asphalt too, a little lighter than the road's
const IRON := Color(0.20, 0.15, 0.12)          # a cast grate, rusted brown
const PIT := Color(0.02, 0.02, 0.02)           # the dark of the catch pit under it
const POLE_CONCRETE := Color(0.56, 0.56, 0.54)
const GALVANISED := Color(0.62, 0.64, 0.66)
const PORCELAIN := Color(0.78, 0.77, 0.73)
## The road's own surface, laid over the painted ground on this street only: asphalt with a
## worn white edge line. UV is metres: x out from the centre line towards the built side,
## y along the street.
const ASPHALT := preload("res://scripts/map1/map1_trial_asphalt.tres")
## Only for its eave heights, so a service drop lands on the house that is really there rather
## than on the grey box the house replaced. No cycle: the rules do not reference this file.
const Rules := preload("res://scripts/map1/map1_house_rules.gd")
## Read, never written — HouseKit is Codex's lease. Only for the floor heights, so the datum a
## drop lands against is the kit's own rather than a number copied out of a review.
const Kit := preload("res://scripts/interior_kit/house_kit.gd")
const Surfaces := preload("res://scripts/map1/map1_surfaces.gd")
const ASPHALT_LIFT := 0.012   # above the painted ground, below the gutter's road edge
const LINE_WIDE := 0.10
const LINE_GAP := 0.02        # asphalt showing between the white line and the gutter
## The one drain inlet: a narrow grate in place of a gutter unit's channel, this far into
## the longest stretch (a whole number of units).
const GRATE_INTO_RUN := 9.0
const GRATE_BAR := 0.006
const GRATE_PITCH := 0.027
const GRATE_RIM := 0.022
## The one utility pole: a tapered concrete pole 11 m out of the footway, standing just
## behind the kerb at the boundary between two plots.
const POLE_INTO_RUN := 21.0
const POLE_HIGH := 11.0
const POLE_FOOT_RADIUS := 0.15
const POLE_TOP_RADIUS := 0.095
const POLE_BEHIND_KERB := 0.30   # from the kerb's back to the pole's middle
const POLE_SPACING := 32.0       # along the street from one pole to the next
const POLE_NEEDS_FOOTWAY := 0.75 # no pole where the footway is narrower: there would be no way past it
const POLE_AT_BACK_UNDER := 2.0  # on a footway narrower than this the pole stands at its back edge,
                                 # half on the plot, so the walking line past it stays clear
const POLE_CLEAR := 2.0          # clear of a lowered kerb's crossing and of the drain
const WIRE := Color(0.07, 0.07, 0.08)
const WIRE_RADIUS := 0.014
const WIRE_SAG := 0.55           # how far the middle of a span hangs below its ends
const WIRE_STEPS := 8
const ARM_BELOW_TOP := 0.6       # the cross-arm, this far below the pole's top
const ARM_SEATS: Array[float] = [-0.75, -0.3, 0.6]   # the insulators along it
# The service drop: the cable that leaves the pole and feeds a building. Until this existed the
# street's poles carried three wires between them and fed nothing at all, which is a cause with
# no effect — the single most obvious thing missing from the street once you look for it.
const DROP_REACH := 25.0         # beyond this the nearest pole is not the one that feeds a house
const DROP_MIN_HIGH := 3.0       # below this a box is a wall, a shed or a stall, not a dwelling
const DROP_MAX_HIGH := 12.0      # a block taller than this has its own supply, not a street drop
const DROP_BELOW_EAVES := 0.5    # where the bracket sits under the roof edge
const DROP_UNDER_EAVE := 0.08    # clear air between cable and eave where the overhang ends
const OPENING_CLEAR := 0.15      # masonry a bracket keeps beyond a window's edge
const OPENING_SLIDE_MAX := 2.0   # further than this is a different part of the house; refuse
const DROP_BELOW_ARM := 0.9      # the drop leaves the pole below the distribution arm, not on it
const DROP_SAG := 0.35           # a short slack cable hangs less than a 32 m span
const DROP_STEPS := 8
const DROP_BRACKET := 0.12       # how far the bracket stands off the wall
## A lowered kerb at an entrance: the kerb and the whole narrow footway dip to 3 cm over three
## units, with two units of slope to either side (11 cm in 1.2 m, about one in eleven).
const FORECOURT := Color(0.36, 0.355, 0.34)    # old concrete paving, darker than the kerb's
const FORECOURT_END := 0.012   # its edge at the shop fronts stands this far above the ground
## A corner into a side street: the kerb and gutter turn through a quarter circle of this
## radius (to the kerb's road face) in short curved pieces, then run straight along the side
## street to the footway's back and stop there.
const CORNER_R := 0.9
const CORNER_PIECES := 4
const DROP_HIGH := 0.03
const CAR_PARK := Color8(112, 112, 114)   # the ground picture's grey for a plot cars are parked on
const DROP_UNITS := 3
const RAMP_UNITS := 2

var runs: Array[Vector2] = []       # each built stretch: from and to, metres along the street
var opposite_runs: Array[Vector2] = []  # gutter stretches bordering the far edge of the asphalt
var opposite_zones: Array[Vector2] = [] # and the other side's side-street mouths (see mouth_zones)
## How far the road's surface is laid into a side street, past the footway's back.
const MOUTH_DEEP := 3.0
var units := 0
var triangles := 0
var half := 0.0                     # the road's half width: the kerb's road face is here
var footway_wide := 0.0
## A shop forecourt behind the footway, this deep (0: none). The shops stand on the ground,
## 13 cm under the footway, as old shop-houses do beside a pavement raised since: the paving
## falls from the footway's back to the ground at the shop fronts. Set before build().
var forecourt := 0.0
var side := 1.0
## A surface of its own for the footway's top and for the forecourt's, where a material is
## given (set before build()). UV is metres: x out from the kerb's road face, y along the
## street. Without one the top is plain vertex colour in the edge's one mesh.
var footway_material: Material
## Pavement tops on this edge are shaded flat, as the kerb and the traced surfaces are, instead
## of the smooth default. Only the streets that newly took a paving material set it, so the shop
## row keeps exactly the shading it has always had. (Codex found 24 triangles shaded smooth where
## their source was flat, 2026-11-16: the washed, pale look I could see but had misdiagnosed as
## collapsed UVs.)
var flat_paving := false
## The kerb's own vertices carry, in their colour's alpha, how high each one stands above the
## road at the kerb's face: `KERB_ALPHA_BASE + KERB_ALPHA_SCALE * height`, so a surface shader
## can lay contact dirt in the channel and leave the top clean. Unmarked geometry keeps alpha 1.
## Off by default, so every street that has not opted in builds byte-for-byte as it did.
var marked_kerb := false
## Whether a corner, fillet or nose takes the batch tone of the straight units it meets, instead
## of one flat grey. Off by default: it is a colour change a player sees, so it is turned on
## street by street as a recorded pass, not carried in on the back of something else.
var cast_corner_tones := false
## Whether a paved footway keeps the plain `FOOTWAY` tone in its vertex colour for its material
## to tint from. Off by default, so every footway material installed so far sees exactly what it
## always saw. (Asked for by Codex for its local asphalt footway, 2026-11-16.)
var retain_footway_color := false
## And the material that reads it. Null leaves the kerb on its present vertex-colour material.
var kerb_surface_material: Material = null
## Whether the pole's steel and porcelain go onto surfaces of their own, so they answer light as
## metal and as glaze instead of as concrete. This street's colours already said `GALVANISED` and
## `PORCELAIN`; only the response to light was missing, and without it the city's reflection
## probes have nothing smooth enough to show. The concrete pole body, the rusted grate and the
## insulated cable are deliberately NOT included — rust and paint and PVC are not metals, and a
## concrete pole is not one either.
var reflective_surfaces := true
## Counted, not assumed: triangles that ended up on each extra surface.
var metal_triangles := 0
var glazed_triangles := 0
var _metal: SurfaceTool = null
var _glazed: SurfaceTool = null
var forecourt_material: Material
var _tops := {}      # "Footway" / "Forecourt": its SurfaceTool
var grate_at := -1.0                # metres along the street to the grate unit's start, or -1
var pole_at := -1.0                 # metres along the street to the first pole, or -1
var poles := PackedFloat32Array()   # every pole on this edge, metres along; wires run between them
# NOT `drops`: that is already this file's list of lowered kerbs, and reusing the name made the
# whole script fail to parse — which showed up as the world build never finishing and a probe
# that printed nothing, because a script that will not compile looks exactly like one that hangs.
var service_drops := 0              # cables this edge built, pole to building (see _service_drops)
var service_drop_log: Array = []    # one record a drop: building, source kind, span, pole, landing
var eave_limited := 0               # landings the eave-clearance rule actually lowered
var opening_slides := 0             # landings slid along the wall to miss a window
var pole_out := 0.0                 # and how far out from the centre line it stands
var line_out := 0.0                 # the white line's middle, out from the centre line
var drops: Array[Vector2] = []
## Each corner into a side street: {"mouth": metres along to the side street's edge, "dir": +1
## if the side street lies further along than the stretch, -1 if before it, "from": where the
## stretch's whole units stop}.
var corners: Array = []
var _near := 0.5
## Where another built street crosses this one on this side, from the map's own lines (the
## ground picture can be half a metre off): x = from, y = to (metres along), z = 1 if that
## street is built on this side (its own surface starts at the footway's back), else 0.
var _crossings: Array[Vector3] = []
## Ends of this edge that no other street's corner comes round to meet (road lies on both
## sides of the footway there): -1 for the start, +1 for the end. The kerb goes round the
## footway's end in a half circle as wide as the footway. Set before build().
var noses: Array[float] = []
## The rounded nose of another street's footway standing in one of this edge's mouths: the
## mouth's asphalt is cut round it. Each: {"s", "out": the half circle's middle (metres along
## and out on this edge), "radius": to the kerb's face, "kerb": +1 or -1, the way along this
## edge that the nose's straight kerb and gutter lie from the middle}.
var mouth_holes: Array = []
## A nose shared by two lanes' sides (an island too narrow for two footways): its half circle's
## radius, and how far its tip reaches past the last unit (the street it stands in: that
## street's footway width). -1: half the footway, and the footway's width.
var nose_radius := -1.0
var nose_reach := -1.0
## A kerb round a turning circle: the edge is a circle, not a line. Metres along are measured
## round the kerb's face from `round_from` (radians, x towards z), metres out from the centre.
var is_round := false
var round_centre := Vector2.ZERO
var round_from := 0.0
## Where this side flares out into a turning circle: the straight kerb stops at `fillet_at`
## (metres along) and turns on a curve of `fillet_r` through `fillet_angle` (radians) until it
## meets the circle's kerb. -1: no flare.
var fillet_at := -1.0
var fillet_r := 0.0
var fillet_angle := 0.0
var fillet_footway := -1.0   # the footway inside the curve, if not the street's own width (the kerb alone where a traced surface paves it)
var fillet_steps := 3      # the fewest cast pieces round it (a tight tip needs more than its length gives)
## The same curve where a street ends at a wider cross road that is not built (the shop row's
## west end at the Outer ring): it turns a quarter round into the cross road's kerb line and
## stops there, its end closed, with a patch of road out to the corner the two kerb lines make.
var fillet_end := false
## Where a footway ends at the road with nothing to turn into (the shop row's east end, at the
## tram track): metres along its last stretch's end, which it is lowered to meet; -1: none.
var low_end_at := -1.0
## A patch of this street's road surface past its end, out to what lies beyond (world x, z): the
## shop row's east end, up to the painted tram bed's edge. Laid by the side that lays the road.
var end_patch: PackedVector2Array = []
## Where the road's ribbon stops (a turning circle's own surface takes over), or -1.
var ribbon_end := -1.0
## Where a tram runs down the middle of the street: the road's surface leaves this far either
## side of the centre line as it is (the rail bed). 0: none.
var median := 0.0
var _edge_line := true
var _exact := false      # an edge between two built streets: laid for its whole length, no picture test
var _cross_sign := 1.0      # each lowered kerb: from and to along the street, at its lowest

var _points: PackedVector2Array = []
var _lengths := PackedFloat32Array()
var _map: Node3D


## `map` is the blockout (ground_height, ground_image, frame). `which_side` is +1 for the
## left of the street's direction of travel in the plan (x to z turned a quarter), -1 for
## the other.
## Laying comes first and makes nothing to see: it works out where the edge runs, so that the
## houses can be planned up to the footway's back before anything is built.
func lay(map: Node3D, edge: Dictionary, which_side: float) -> void:
	_map = map
	side = which_side
	half = float(edge.w) * 0.5
	footway_wide = float(edge.pavement)
	for point: Array in edge.points: _points.append(Vector2(float(point[0]), float(point[1])))
	_lengths.append(0.0)
	for i: int in range(1, _points.size()): _lengths.append(_lengths[i - 1] + _points[i].distance_to(_points[i - 1]))
	var length := _lengths[_lengths.size() - 1]
	var count := int(floor(length / UNIT))
	_near = 0.5 if footway_wide < 1.8 else 1.2
	_exact = bool(edge.get("exact", false))
	for crossing: Dictionary in edge.get("crossings", []):
		for entry: Dictionary in crossing.sides:
			if is_equal_approx(float(entry.side), side): _crossings.append(Vector3(float(entry.from), float(entry.to), 1.0 if bool(entry.built) else 0.0))
	if _exact and _crossings.is_empty():
		# It is laid for its whole length: whole units from its start, and a cut unit for what
		# is left at its end.
		runs.append(Vector2(0.0, length))
		return
	if _exact:
		_lay_between_crossings(length)
		return
	# Which units have ground, not road, behind them. (A piece laid between built streets that
	# a lower lane crosses: open all along but where the map says the lane crosses.)
	var open: Array[bool] = []
	for i: int in count:
		var s := (float(i) + 0.5) * UNIT
		# (The ground picture can lie up to a metre off a wide road's true edge: an even width
		# falls between its pixels. So the nearer test stands 1.2 m out where the footway has room.)
		open.append(true if _exact else not _behind(s))
	# Road that reaches under three metres behind the footway is not a street: where one road
	# starts from another the picture's paint pokes a little way past the far side. The kerb
	# runs on past it.
	var from_unit := -1
	for i: int in count + 1:
		var shut: bool = i < count and not open[i] and not _exact
		if shut and from_unit < 0: from_unit = i
		elif not shut and from_unit >= 0:
			var deep := false
			for j: int in range(from_unit, i):
				if _road((float(j) + 0.5) * UNIT, half + footway_wide + 3.0): deep = true
			if not deep:
				for j: int in range(from_unit, i): open[j] = true
			from_unit = -1
	# Where a built street crosses, the map's own lines decide, not the picture.
	for crossing: Vector3 in _crossings:
		for i: int in count:
			var middle := (float(i) + 0.5) * UNIT
			if middle > crossing.x - 1.5 and middle < crossing.y + 1.5: open[i] = middle < crossing.x or middle > crossing.y
	var first := -1
	for i: int in count + 1:
		var here: bool = i < count and open[i]
		if here and first < 0: first = i
		elif not here and first >= 0:
			# One unit short of the road at each end; a stretch of under two metres is left out.
			if i - first - 2 >= 4: runs.append(Vector2(float(first + 1) * UNIT, float(i - 1) * UNIT))
			first = -1
	# A piece laid between built streets runs to its own ends, not one unit short of them.
	# (So does a street at an end where a piece carries it on: the shop row at its west end.)
	if bool(edge.get("joined_start", false)) and not runs.is_empty() and open[0] and is_equal_approx(runs[0].x, UNIT): runs[0] = Vector2(0.0, runs[0].y)
	# (And at its far end, where another edge takes over from it: Tram street south at the fork.)
	if bool(edge.get("joined_end", false)) and not runs.is_empty() and open[count - 1] and is_equal_approx(runs[runs.size() - 1].y, float(count - 1) * UNIT): runs[runs.size() - 1] = Vector2(runs[runs.size() - 1].x, length)
	if _exact and not runs.is_empty():
		if open[0] and is_equal_approx(runs[0].x, UNIT): runs[0] = Vector2(0.0, runs[0].y)
		if open[count - 1] and is_equal_approx(runs[runs.size() - 1].y, float(count - 1) * UNIT): runs[runs.size() - 1] = Vector2(runs[runs.size() - 1].x, length)
	# Where a stretch ends at a side street's mouth, the kerb turns the corner into it: the
	# stretch gives up one more unit, and a short cut unit and the curved pieces take its place.
	for index: int in runs.size():
		var run := runs[index]
		var found: Array = []
		for dir: float in [1.0, -1.0]:
			var mouth := _mouth(run.y if dir > 0.0 else run.x, dir, length)
			if not is_nan(mouth): found.append([mouth, dir])
		if run.y - run.x - UNIT * float(found.size()) < 2.0 * UNIT - 0.001: continue
		for pair: Array in found:
			if float(pair[1]) > 0.0: run.y -= UNIT
			else: run.x += UNIT
			var deep := MOUTH_DEEP
			for crossing: Vector3 in _crossings:
				if (is_equal_approx(float(pair[0]), crossing.x) or is_equal_approx(float(pair[0]), crossing.y)) and crossing.z > 0.5: deep = 0.0
			corners.append({"mouth": float(pair[0]), "dir": float(pair[1]), "from": run.y if float(pair[1]) > 0.0 else run.x, "deep": deep})
		runs[index] = run


## A piece laid between built streets that lower lanes cross: a stretch of kerb between each
## two crossings, however short (an island between two lanes), each end turning the corner into
## the lane beside it; the corner's curve is smaller where the stretch is short.
func _lay_between_crossings(length: float) -> void:
	var crossings := _crossings.duplicate()
	crossings.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var from := 0.0
	var bounds: Array = []         # [start, end, the crossing before or null, the crossing after or null]
	var before: Variant = null
	for crossing: Vector3 in crossings:
		if crossing.x > from + 0.05: bounds.append([from, crossing.x, before, crossing])
		from = maxf(from, crossing.y)
		before = crossing
	if length > from + 0.05: bounds.append([from, length, before, null])
	for bound: Array in bounds:
		var a: float = bound[0]
		var b: float = bound[1]
		var turns := (1 if bound[2] != null else 0) + (1 if bound[3] != null else 0)
		# (Between two lanes with too little room for two curves and a unit between them, there is
		# no stretch: that is an island between the lanes, and its own rounded end meets the street.)
		if turns == 2 and b - a < 2.0 * CORNER_R + UNIT: continue
		# Room for the curve at each end turning into a lane: as much of CORNER_R as the stretch
		# leaves, keeping at least a unit of straight kerb between two curves.
		var take := minf(CORNER_R, maxf((b - a - UNIT) / maxf(float(turns), 1.0), 0.0)) if turns > 0 else 0.0
		var run := Vector2(a + (take if bound[2] != null else 0.0), b - (take if bound[3] != null else 0.0))
		if run.y - run.x < 0.05: continue
		runs.append(run)
		for pair: Array in [[bound[3], 1.0, run.y, b], [bound[2], -1.0, run.x, a]]:
			if pair[0] == null: continue
			var crossing: Vector3 = pair[0]
			corners.append({"mouth": float(pair[3]), "dir": float(pair[1]), "from": float(pair[2]), "deep": 0.0 if crossing.z > 0.5 else MOUTH_DEEP})


## Is there road behind the kerb at s: a side street's mouth, a turning circle? Looked for
## a metre past the footway's back, where a side street's road is and a junction's own paint
## on the footway is not.
func _behind(s: float) -> bool:
	return _road(s, half + _near) or _road(s, half + footway_wide - 0.3) or _road(s, half + footway_wide + 1.0)


## Where the road of a side street begins past the end of a stretch (`dir` +1: further along,
## -1: back), or NAN if what lies there is not a side street: ground must come again on this
## side within 24 m past it. (A turning circle or the street's own end has none.)
func _mouth(end: float, dir: float, length: float) -> float:
	for crossing: Vector3 in _crossings:
		var edge := crossing.x if dir > 0.0 else crossing.y
		if (edge - end) * dir >= 0.0 and (edge - end) * dir <= 3.0: return edge
	if _exact: return NAN      # (a piece laid between built streets: only the map's crossings, not the picture)
	var mouth := NAN
	var t := 0.0
	while t <= 3.0:
		var s := end + dir * t
		if s < 0.0 or s > length: return NAN
		if _behind(s):
			mouth = s
			break
		t += 0.05
	if is_nan(mouth): return NAN
	t = 1.0
	while t <= 24.0:
		var s := mouth + dir * t
		if s < 0.0 or s > length: return NAN
		if not _behind(s): return mouth
		t += 0.3
	return NAN


## How far a point (a house's front) stands behind the footway's back edge, or INF where this
## edge has no footway in front of it (the other side of the street, a side street's mouth).
func plot_gap(point: Vector3) -> float:
	var out := out_of(point)
	if out < half or out > half + footway_wide + 12.0: return INF
	var s := along_of(point)
	# A neighbouring strip can have a different width; its cap must not
	# claim a frontage point beyond its own length. Internal bends keep
	# the existing allowance for the outgoing tangent at a polyline vertex.
	var tolerance := 0.2
	if not is_round and (s <= 0.001 or s >= _lengths[_lengths.size() - 1] - 0.001):
		tolerance = 0.001
	if not beside(point, s, tolerance): return INF
	for run: Vector2 in runs:
		if s >= run.x and s <= run.y: return out - half - footway_wide
	return INF


## Whether a point is beside this edge at `s` (its nearest place on the centre line), not off past
## one of its ends: along_of holds a point beyond an end at that end, and a lane's line, carried on
## past its end, would otherwise answer for houses a hundred metres away.
func beside(point: Vector3, s: float, along_tolerance: float = 0.2) -> bool:
	if is_round: return true
	var foot := at(s, 0.0)
	var ahead := at(s + 0.01, 0.0) - foot
	if ahead.length() < 1e-6: return true
	return absf(Vector2(point.x - foot.x, point.z - foot.z).dot(Vector2(ahead.x, ahead.z).normalized())) < along_tolerance


## How far the paving stands above the ground at a point: the footway's height on the footway,
## falling across the forecourt, 0 anywhere else. For what is stood on it.
func lift_at(point: Vector3) -> float:
	var out := out_of(point)
	# (Only where there is a forecourt: on a homes street nothing of a house stands on the footway.)
	if forecourt <= 0.0 or out < half or out > half + footway_wide + forecourt: return 0.0
	var s := along_of(point)
	if not beside(point, s): return 0.0
	for run: Vector2 in runs:
		if s < run.x or s > run.y: continue
		if out <= half + footway_wide: return kerb_high(s)
		return lerpf(kerb_high(s), FORECOURT_END, (out - half - footway_wide) / forecourt)
	return 0.0


## Where a car is parked on open ground behind the footway (the ground picture's car-park
## grey): the middle of each such frontage, for a lowered kerb `wide` metres across.
func car_parks(wide: float) -> Array:
	var found: Array = []
	var image: Image = _map.ground_image
	if image == null: return found
	var frame: Rect2 = _map.frame
	for run: Vector2 in runs:
		var first := -1.0
		var s := run.x
		while s <= run.y + UNIT:
			var here := at(s, half + footway_wide + 1.2)
			var pixel := image.get_pixel(clampi(int(here.x - frame.position.x), 0, image.get_width() - 1), clampi(int(here.z - frame.position.y), 0, image.get_height() - 1))
			var parked := s <= run.y and absf(pixel.r8 - CAR_PARK.r8) <= 1 and absf(pixel.g8 - CAR_PARK.g8) <= 1 and absf(pixel.b8 - CAR_PARK.b8) <= 1
			if parked and first < 0.0: first = s
			elif not parked and first >= 0.0:
				if s - first >= wide: found.append({"at": at((first + s) * 0.5, half + footway_wide + 1.2), "wide": wide, "what": "car park"})
				first = -1.0
			s += UNIT
	return found


## Builds the edge. `entrances`: each lowered kerb wanted, as {"at": where its middle stands in
## the world (behind the footway), "wide": metres}. Those on the other side are passed over.
## `with`: what else this side gets ("asphalt", "grate", "pole"); the road's surface is one
## ribbon, so only one side lays it.
func build(entrances: Array = [], with: Array = ["asphalt", "grate", "pole"]) -> void:
	# A lowered kerb for each entrance, on whole units, where its slopes fit inside a stretch.
	for entrance: Dictionary in entrances:
		var gate: Vector3 = entrance.at
		var out := out_of(gate)
		if out < half + KERB_WIDE or out > half + footway_wide + 12.0: continue      # not on this side
		var middle := along_of(gate)
		var count := int(ceil(float(entrance.wide) / UNIT - 0.001))
		for run: Vector2 in runs:
			var from: float = run.x + roundf((middle - float(count) * UNIT * 0.5 - run.x) / UNIT) * UNIT
			var to: float = from + float(count) * UNIT
			# (Its slopes may run on into a corner that follows the stretch.)
			var low := run.x
			var high := run.y
			for corner: Dictionary in corners:
				if is_equal_approx(float(corner.from), run.x) and float(corner.dir) < 0.0: low = float(corner.mouth)
				if is_equal_approx(float(corner.from), run.y) and float(corner.dir) > 0.0: high = float(corner.mouth)
			if from >= run.x - 0.001 and to <= run.y + 0.001 and from - float(RAMP_UNITS) * UNIT >= low - 0.001 and to + float(RAMP_UNITS) * UNIT <= high + 0.301: drops.append(Vector2(from, to))
	var look := SurfaceTool.new()
	look.begin(Mesh.PRIMITIVE_TRIANGLES)
	look.set_smooth_group(-1)      # every face flat: these are cast concrete edges
	# Steel and glazed porcelain collect on their own tools, to be committed as further surfaces of
	# the same mesh. Left null when the flag is off, and every emit site then falls back to `look`,
	# which is the only way to be sure the off path is the mesh this street has always built.
	if reflective_surfaces:
		_metal = SurfaceTool.new()
		_metal.begin(Mesh.PRIMITIVE_TRIANGLES)
		_metal.set_smooth_group(-1)
		_glazed = SurfaceTool.new()
		_glazed.begin(Mesh.PRIMITIVE_TRIANGLES)
		_glazed.set_smooth_group(-1)
	var stand := SurfaceTool.new()
	stand.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The grate and the pole go on the longest stretch.
	var longest := Vector2.ZERO
	for run: Vector2 in runs:
		if run.y - run.x > longest.y - longest.x: longest = run
	if with.has("grate") and longest.y - longest.x > GRATE_INTO_RUN + 6.0: grate_at = longest.x + round(GRATE_INTO_RUN / UNIT) * UNIT
	# The pole line: poles down the footway about POLE_SPACING apart, with wires strung between
	# them. (A Japanese street is read by its poles and wires as much as by its kerb.) A pole
	# stands only where the footway has room to pass it, and never in a lowered kerb's crossing.
	pole_out = half + KERB_WIDE + POLE_BEHIND_KERB
	if footway_wide < POLE_AT_BACK_UNDER: pole_out = half + footway_wide
	if with.has("pole") and footway_wide >= POLE_NEEDS_FOOTWAY:
		for run: Vector2 in runs:
			if run.y - run.x < POLE_INTO_RUN + 6.0: continue
			var count := maxi(int(round((run.y - run.x - POLE_INTO_RUN - 3.0) / POLE_SPACING)), 0)
			for i: int in count + 1:
				var s := run.x + POLE_INTO_RUN + float(i) * POLE_SPACING
				if s > run.y - 3.0: break
				var clear := true
				for drop: Vector2 in drops:
					if s > drop.x - POLE_CLEAR and s < drop.y + POLE_CLEAR: clear = false
				if grate_at >= 0.0 and absf(s - grate_at) < POLE_CLEAR: clear = false
				if clear: poles.append(s)
	if not poles.is_empty(): pole_at = poles[0]
	line_out = half - GUTTER_WIDE - LINE_GAP - LINE_WIDE * 0.5
	for run: Vector2 in runs:
		var n := int(floor((run.y - run.x) / UNIT + 0.001))
		# (A stretch that is not a whole number of units ends in a cut one.)
		var left := (run.y - run.x) - float(n) * UNIT
		if left > 0.05:
			_unit(look, run.x + float(n) * UNIT + JOINT * 0.5, run.y - JOINT * 0.5)
			units += 1
		for i: int in n:
			var from := run.x + float(i) * UNIT
			var inlet := grate_at >= 0.0 and absf(from - grate_at) < 0.01
			_unit(look, from + JOINT * 0.5, from + UNIT - JOINT * 0.5, inlet)
			if inlet: _grate(look, from + JOINT * 0.5, from + UNIT - JOINT * 0.5)
			units += 1
		_footway(look, run.x, run.y)
		_standing(stand, run.x, run.y)
	if units == 0: return
	# (Which way round a triangle faces up, taken from the footway's own top.)
	var ref_a := at(1.0, half + 0.2)
	var ref_b := at(1.0, half + 1.0)
	var ref_c := at(2.0, half + 1.0)
	_cross_sign = signf(((ref_b if side < 0.0 else ref_c) - ref_a).cross((ref_c if side < 0.0 else ref_b) - ref_a).y)
	for corner: Dictionary in corners: _corner(look, stand, corner)
	for dir: float in noses: _nose(look, stand, dir)
	if fillet_at >= 0.0: _fillet(look, stand)
	for s: float in poles: _pole(look, s)
	_wires(look)
	_service_drops(look)
	look.generate_normals()
	var mesh := ArrayMesh.new()
	look.commit(mesh)
	triangles = mesh.get_faces().size() / 3
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true      # the colours above are as seen, not linear light
	material.roughness = 0.92
	# Surface 0 keeps exactly the material this street has always had: a given kerb material, or
	# the vertex-colour one. `material_override` is gone from here on purpose — it overrides every
	# surface of a mesh, so it would flatten the metal straight back out. The material now sits on
	# the surface it describes.
	mesh.surface_set_material(0, kerb_surface_material if kerb_surface_material != null else material)
	# Only `_pole` feeds the steel and glaze tools, so an edge with no poles has nothing on them,
	# and an empty SurfaceTool is not committed.
	if not poles.is_empty():
		if _metal != null:
			_metal.generate_normals()
			var before_metal := triangles
			_metal.commit(mesh)
			triangles = mesh.get_faces().size() / 3
			metal_triangles = triangles - before_metal
			if metal_triangles > 0:
				mesh.surface_set_material(mesh.get_surface_count() - 1, Surfaces.of("galvanised"))
		if _glazed != null:
			_glazed.generate_normals()
			var before_glaze := triangles
			_glazed.commit(mesh)
			triangles = mesh.get_faces().size() / 3
			glazed_triangles = triangles - before_glaze
			if glazed_triangles > 0:
				mesh.surface_set_material(mesh.get_surface_count() - 1, Surfaces.of("glazed"))
	_metal = null
	_glazed = null
	var instance := MeshInstance3D.new()
	instance.name = "Edge"
	instance.mesh = mesh
	add_child(instance)
	for which: String in _tops:
		var top_tool: SurfaceTool = _tops[which]
		top_tool.generate_normals()
		var top_mesh := top_tool.commit()
		triangles += top_mesh.get_faces().size() / 3
		var paved := MeshInstance3D.new()
		paved.name = which
		paved.mesh = top_mesh
		paved.material_override = footway_material if which == "Footway" else forecourt_material
		add_child(paved)
	var body := StaticBody3D.new()
	body.name = "EdgeBody"
	var shape := CollisionShape3D.new()
	shape.shape = stand.commit().create_trimesh_shape()
	body.add_child(shape)
	for s: float in poles:
		var shaft := CylinderShape3D.new()
		shaft.radius = POLE_FOOT_RADIUS
		shaft.height = POLE_HIGH
		var pole := CollisionShape3D.new()
		pole.name = "Pole"
		pole.shape = shaft
		pole.position = _lifted(s, pole_out, top(s) + POLE_HIGH * 0.5)
		body.add_child(pole)
	add_child(body)
	_mouth_asphalt()
	_edge_line = not with.has("no line")
	if with.has("asphalt"): _asphalt()
	if (with.has("asphalt") or with.has("patch")) and end_patch.size() >= 3: _end_patch_asphalt()
	if fillet_end and fillet_at >= 0.0: _end_corner_asphalt()


## The point `s` metres along the street and `out` metres towards this edge's side, on the
## ground, `lift` above it.
func at(s: float, out: float, lift := 0.0) -> Vector3:
	if is_round:
		var angle := round_from + s / half
		var spot := round_centre + Vector2(cos(angle), sin(angle)) * out
		return Vector3(spot.x, float(_map.ground_height(spot.x, spot.y)) + lift, spot.y)
	var i := 0
	while i < _lengths.size() - 2 and _lengths[i + 1] < s: i += 1
	var a := _points[i]
	var b := _points[i + 1]
	var along := (b - a).normalized()
	var flat := a + along * (s - _lengths[i]) + Vector2(-along.y, along.x) * side * out
	return Vector3(flat.x, float(_map.ground_height(flat.x, flat.y)) + lift, flat.y)


## How high the kerb stands above the road, `s` metres along: 13 cm, less at a lowered kerb.
func kerb_high(s: float) -> float:
	var ramp := float(RAMP_UNITS) * UNIT
	# (A footway that ends where people step off onto the road: its last unit lies low, and the
	# units before it slope down to it, the footway's top, its forecourt edge and what is stood on
	# with them.)
	if low_end_at >= 0.0 and s > low_end_at - UNIT - ramp:
		if s >= low_end_at - UNIT: return DROP_HIGH
		return lerpf(KERB_HIGH, DROP_HIGH, (s - (low_end_at - UNIT - ramp)) / ramp)
	for drop: Vector2 in drops:
		if s <= drop.x - ramp or s >= drop.y + ramp: continue
		if s < drop.x: return lerpf(KERB_HIGH, DROP_HIGH, (s - (drop.x - ramp)) / ramp)
		if s > drop.y: return lerpf(DROP_HIGH, KERB_HIGH, (s - drop.y) / ramp)
		return DROP_HIGH
	return KERB_HIGH


## How far along the street a point lies (the nearest place on its centre line).
func along_of(point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	if is_round: return wrapf(atan2(flat.y - round_centre.y, flat.x - round_centre.x) - round_from, 0.0, TAU) * half
	var best := 0.0
	var gap := INF
	for i: int in _points.size() - 1:
		var a := _points[i]
		var b := _points[i + 1]
		var t := clampf((flat - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var here := flat.distance_to(a.lerp(b, t))
		if here < gap:
			gap = here
			best = _lengths[i] + (_lengths[i + 1] - _lengths[i]) * t
	return best


## How far out from the centre line a point lies, towards this edge's side (less than
## nothing on the other side).
func out_of(point: Vector3) -> float:
	if is_round: return Vector2(point.x, point.z).distance_to(round_centre)
	var s := along_of(point)
	var centre := at(s, 0.0)
	var outward := at(s, 1.0) - centre
	return Vector3(point.x - centre.x, 0.0, point.z - centre.z).dot(Vector3(outward.x, 0.0, outward.z))


## The top of the footway and of the kerb: the kerb's height above the road at its face.
func top(s: float) -> float:
	return at(s, half).y + kerb_high(s)


func _road(s: float, out: float) -> bool:
	var image: Image = _map.ground_image
	if image == null: return false
	var here := at(s, out)
	var centre := at(s, 0.0)
	var frame: Rect2 = _map.frame
	var a := Vector2i(clampi(int(here.x - frame.position.x), 0, image.get_width() - 1), clampi(int(here.z - frame.position.y), 0, image.get_height() - 1))
	var b := Vector2i(clampi(int(centre.x - frame.position.x), 0, image.get_width() - 1), clampi(int(centre.z - frame.position.y), 0, image.get_height() - 1))
	return image.get_pixelv(a).is_equal_approx(image.get_pixelv(b))


## One precast unit from s0 to s1: the gutter and the kerb, with both its ends.
## The shade of the batch a unit came out of. Kerb units arrive by the lorry-load, so a street
## is laid in runs of one casting batch, then the next batch, each a little different: that is
## why a real kerb line is a quiet patchwork and not either one flat grey or a speckle. The runs
## are BATCH units long and their tone comes from where the run lies, so the same stretch is the
## same colour every time the map is built.
const BATCH := 14                              # units laid from one delivery before the next
func _casting(s: float) -> Color:
	var run_at: float = floor(s / (float(BATCH) * UNIT))
	# (A kerb round a turning circle keeps no point list: take its centre instead.)
	var from: Vector2 = round_centre if _points.is_empty() else _points[0]
	var seed_point: Vector2 = from + Vector2(run_at * 37.0, run_at * 61.0)
	var n: float = sin(seed_point.x * 12.9898 + seed_point.y * 78.233) * 43758.5453
	var roll: float = n - floor(n)
	var m: float = sin(seed_point.x * 39.3468 + seed_point.y * 11.1357) * 24634.6345
	var warm: float = (m - floor(m)) - 0.5
	var lift: float = 0.95 + roll * 0.10
	return Color(CONCRETE.r * lift + warm * 0.010, CONCRETE.g * lift, CONCRETE.b * lift - warm * 0.010)


func _unit(tool: SurfaceTool, s0: float, s1: float, inlet := false) -> void:
	# The outline across the street: metres out from the kerb's road face, metres above the
	# road at that face. Clockwise seen from the street's start on side +1.
	var outline: Array[Vector2] = [
		Vector2(-GUTTER_WIDE, -FOOT), Vector2(-GUTTER_WIDE, GUTTER_LIP), Vector2(0.0, GUTTER_LOW),
		Vector2(0.0, KERB_HIGH - CHAMFER), Vector2(CHAMFER, KERB_HIGH), Vector2(KERB_WIDE - CHAMFER, KERB_HIGH),
		Vector2(KERB_WIDE, KERB_HIGH - CHAMFER), Vector2(KERB_WIDE, -FOOT)]
	# At the drain inlet the unit is a kerb only: the grate takes the channel's place.
	if inlet:
		outline = outline.slice(2)
		outline[0] = Vector2(0.0, -FOOT)
	# Each unit is its own casting, so each is its own shade: a real kerb is never one flat colour
	# down a street. The tone comes from where the unit lies, so it is the same every run, and the
	# channel is darker than the kerb above it, as a channel that carries water always is.
	var tint := _casting(s0)
	tool.set_color(tint)
	var y0 := at(s0, half).y
	var y1 := at(s1, half).y
	var near: Array[Vector3] = []
	var far: Array[Vector3] = []
	# At a lowered kerb the unit's top comes down with it: every point above the gutter is
	# lowered by as much as the kerb is, at each end by its own amount.
	var less0 := KERB_HIGH - kerb_high(s0)
	var less1 := KERB_HIGH - kerb_high(s1)
	# Each end keeps its own height: at a ramp the near and far tops are lowered by different
	# amounts, so one shared set of alphas would tag a lowered top as full height.
	var near_high: Array[float] = []
	var far_high: Array[float] = []
	for p: Vector2 in outline:
		var a := at(s0, half + p.x)
		var b := at(s1, half + p.x)
		var kerb_top := p.y > GUTTER_LIP + 0.001
		var up0 := p.y - (less0 if kerb_top else 0.0)
		var up1 := p.y - (less1 if kerb_top else 0.0)
		near.append(Vector3(a.x, y0 + up0, a.z))
		far.append(Vector3(b.x, y1 + up1, b.z))
		near_high.append(KERB_ALPHA_BASE + KERB_ALPHA_SCALE * up0)
		far_high.append(KERB_ALPHA_BASE + KERB_ALPHA_SCALE * up1)
	for i: int in outline.size() - 1:
		# The gutter's floor and its outer face take the channel's darker tone.
		var face := tint.darkened(0.16).lerp(CHANNEL, 0.35) if (i < 2 and not inlet) else tint
		if marked_kerb:
			_quad_marked(tool, face, near[i], near[i + 1], far[i + 1], far[i], near_high[i], near_high[i + 1], far_high[i + 1], far_high[i])
		else:
			if not inlet: tool.set_color(face)
			_quad(tool, near[i], near[i + 1], far[i + 1], far[i])
	# The end fans are left unmarked: they are seen only through a 6 mm joint. Restoring the tint
	# here also clears the marked colour state, which would otherwise leak into them.
	tool.set_color(tint)
	# The two ends, seen through the joints. The outline has a step in it (gutter, then kerb),
	# so each end is closed in two pieces that have none: the gutter's, then the kerb's, both
	# fanned from the point under the kerb's face.
	var a0 := at(s0, half)
	var b0 := at(s1, half)
	var near_foot := Vector3(a0.x, y0 - FOOT, a0.z)
	var far_foot := Vector3(b0.x, y1 - FOOT, b0.z)
	for i: int in outline.size() - 1:
		if i == (0 if inlet else 2): continue      # the kerb's face runs through the fan's own point
		_tri(tool, near_foot, near[i + 1], near[i])
		_tri(tool, far_foot, far[i], far[i + 1])


## The footway of one stretch: its top, its back face and its two ends.
func _footway(tool: SurfaceTool, s0: float, s1: float) -> void:
	tool.set_color(FOOTWAY)
	var steps := maxi(int(round((s1 - s0) / UNIT)), 1)      # a unit at a time, so it dips with a lowered kerb
	var inner := half + KERB_WIDE
	var outer := half + footway_wide
	for i: int in steps:
		var a := lerpf(s0, s1, float(i) / float(steps))
		var b := lerpf(s0, s1, float(i + 1) / float(steps))
		var ia := _lifted(a, inner, top(a))
		var ib := _lifted(b, inner, top(b))
		var oa := _lifted(a, outer, top(a))
		var ob := _lifted(b, outer, top(b))
		if footway_material != null: _paved("Footway", [a, inner, ia.y], [a, outer, oa.y], [b, outer, ob.y], [b, inner, ib.y])
		else: _quad(tool, ia, oa, ob, ib)
		if forecourt <= 0.0:
			_quad(tool, oa, at(a, outer, -FOOT), at(b, outer, -FOOT), ob)
		else:
			# The forecourt: from the footway's back down to the ground at the shop fronts.
			tool.set_color(FORECOURT)
			var fa := at(a, outer + forecourt, FORECOURT_END)
			var fb := at(b, outer + forecourt, FORECOURT_END)
			if forecourt_material != null: _paved("Forecourt", [a, outer, oa.y], [a, outer + forecourt, fa.y], [b, outer + forecourt, fb.y], [b, outer, ob.y])
			else: _quad(tool, oa, fa, fb, ob)
			_quad(tool, fa, at(a, outer + forecourt, -FOOT), at(b, outer + forecourt, -FOOT), fb)
			tool.set_color(FOOTWAY)
	for s: float in [s0, s1]:
		var i0 := _lifted(s, inner, top(s))
		var o0 := _lifted(s, outer, top(s))
		if s == s0: _quad(tool, at(s, inner, -FOOT), at(s, outer, -FOOT), o0, i0)
		else: _quad(tool, i0, o0, at(s, outer, -FOOT), at(s, inner, -FOOT))
		if forecourt > 0.0:
			tool.set_color(FORECOURT)
			var f0 := at(s, outer + forecourt, FORECOURT_END)
			if s == s0: _quad(tool, at(s, outer, -FOOT), at(s, outer + forecourt, -FOOT), f0, o0)
			else: _quad(tool, o0, f0, at(s, outer + forecourt, -FOOT), at(s, outer, -FOOT))
			tool.set_color(FOOTWAY)


## ---- corners ----

func _round(cs: float, cout: float, dir: float, radius: float, angle: float) -> Vector2:
	return Vector2(cs + dir * radius * sin(angle), cout - radius * cos(angle))


func _high(point: Vector2) -> Vector3:
	return at(point.x, point.y, kerb_high(point.x))      # (a lowered kerb's slope may run into a corner)


## A triangle turned so that it faces `toward`.
func _facing(tool: SurfaceTool, p: Vector3, q: Vector3, r: Vector3, toward: Vector3) -> void:
	tool.add_vertex(p)
	if (q - p).cross(r - p).dot(toward) * _cross_sign < 0.0:
		tool.add_vertex(r)
		tool.add_vertex(q)
	else:
		tool.add_vertex(q)
		tool.add_vertex(r)


## An upright face from the ground to the kerb's height between two points, facing `toward`.
func _upright(tool: SurfaceTool, a: Vector2, b: Vector2, toward: Vector3) -> void:
	_facing(tool, at(a.x, a.y, -FOOT), _high(a), _high(b), toward)
	_facing(tool, at(a.x, a.y, -FOOT), _high(b), at(b.x, b.y, -FOOT), toward)


## A piece of the footway's top between three points (metres along, metres out).
func _foot_tri(tool: SurfaceTool, a: Vector2, b: Vector2, c: Vector2) -> void:
	if footway_material == null:
		tool.set_color(FOOTWAY)
		_facing(tool, _high(a), _high(b), _high(c), Vector3.UP)
		return
	if not _tops.has("Footway"):
		var fresh := SurfaceTool.new()
		fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
		if flat_paving: fresh.set_smooth_group(-1)
		_tops["Footway"] = fresh
	var paved: SurfaceTool = _tops["Footway"]
	if retain_footway_color: paved.set_color(FOOTWAY)
	var order: Array[Vector2] = [a, b, c]
	if (_high(b) - _high(a)).cross(_high(c) - _high(a)).y * _cross_sign < 0.0: order = [a, c, b]
	for point: Vector2 in order:
		paved.set_uv(Vector2(point.y - half, point.x))
		paved.add_vertex(_high(point))


func _foot_quad(tool: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	_foot_tri(tool, a, b, c)
	_foot_tri(tool, a, c, d)


## One cast piece of gutter and kerb between two cross-sections. `near_of` and `far_of` give,
## for a distance in from the kerb's road face, the place (metres along, metres out).
func _piece(tool: SurfaceTool, near_of: Callable, far_of: Callable) -> void:
	var outline: Array[Vector2] = [
		Vector2(-GUTTER_WIDE, -FOOT), Vector2(-GUTTER_WIDE, GUTTER_LIP), Vector2(0.0, GUTTER_LOW),
		Vector2(0.0, KERB_HIGH - CHAMFER), Vector2(CHAMFER, KERB_HIGH), Vector2(KERB_WIDE - CHAMFER, KERB_HIGH),
		Vector2(KERB_WIDE, KERB_HIGH - CHAMFER), Vector2(KERB_WIDE, -FOOT)]
	# A curved kerb is cast and delivered like a straight one, so it belongs to the batch its
	# neighbours came from, not to a grey of its own: the tone is taken at the piece's own
	# distance along, which puts it in the same `_casting` run as the units it meets.
	# Off by default and independent of `marked_kerb`, so a street's colours are exactly what they
	# always were until someone asks for this, and marking can still be proved to leave RGB alone.
	var tint := _casting(float(near_of.call(0.0).x)) if cast_corner_tones else CONCRETE
	tool.set_color(tint)
	var near: Array[Vector3] = []
	var far: Array[Vector3] = []
	# Each end of the piece keeps its own height, as in `_unit`: a curve that runs into a lowered
	# kerb comes down across the piece, so one shared set of alphas would tag the low end as full.
	var near_high: Array[float] = []
	var far_high: Array[float] = []
	for p: Vector2 in outline:
		var a: Vector2 = near_of.call(p.x)
		var b: Vector2 = far_of.call(p.x)
		var kerb_top := p.y > GUTTER_LIP + 0.001
		var up0 := p.y - ((KERB_HIGH - kerb_high(a.x)) if kerb_top else 0.0)
		var up1 := p.y - ((KERB_HIGH - kerb_high(b.x)) if kerb_top else 0.0)
		near.append(at(a.x, a.y, up0))
		far.append(at(b.x, b.y, up1))
		near_high.append(KERB_ALPHA_BASE + KERB_ALPHA_SCALE * up0)
		far_high.append(KERB_ALPHA_BASE + KERB_ALPHA_SCALE * up1)
	var n0: Vector2 = near_of.call(0.0)
	var n1: Vector2 = near_of.call(1.0)
	var f0: Vector2 = far_of.call(0.0)
	var inward := (at(n1.x, n1.y) - at(n0.x, n0.y)).normalized()
	var travel := (at(f0.x, f0.y) - at(n0.x, n0.y)).normalized()
	for i: int in outline.size() - 1:
		var step := outline[i + 1] - outline[i]
		var toward := inward * (-step.y) + Vector3.UP * step.x
		# The gutter's floor and its outer face take the channel's darker tone, as they do on the
		# straight: the water and the dirt go round the corner too. Only with the tones asked for.
		var face := tint
		if cast_corner_tones and i < 2: face = tint.darkened(0.16).lerp(CHANNEL, 0.35)
		if marked_kerb:
			_facing_marked(tool, face, near[i], near[i + 1], far[i + 1], toward, near_high[i], near_high[i + 1], far_high[i + 1])
			_facing_marked(tool, face, near[i], far[i + 1], far[i], toward, near_high[i], far_high[i + 1], far_high[i])
		else:
			if cast_corner_tones: tool.set_color(face)
			_facing(tool, near[i], near[i + 1], far[i + 1], toward)
			_facing(tool, near[i], far[i + 1], far[i], toward)
	# The end fans are left unmarked, as in `_unit`. Restoring the colour here also clears the
	# marked alpha, which the last tagged triangle would otherwise leave behind in the tool.
	tool.set_color(tint)
	# The two ends, each closed in two pieces fanned from the point under the kerb's face.
	var near_foot := at(n0.x, n0.y, -FOOT)
	var far_foot := at(f0.x, f0.y, -FOOT)
	for i: int in outline.size() - 1:
		if i == 2: continue
		_facing(tool, near_foot, near[i + 1], near[i], -travel)
		_facing(tool, far_foot, far[i], far[i + 1], travel)


## The kerb, gutter and footway round one corner into a side street, and what one stands on.
func _corner(look: SurfaceTool, stand: SurfaceTool, corner: Dictionary) -> void:
	var dir: float = corner.dir
	var mouth: float = corner.mouth
	var from: float = corner.from
	var radius := minf(CORNER_R, absf(mouth - from))
	var cs := mouth - dir * radius          # the circle's middle: along
	var cout := half + radius               # and out
	var back := half + footway_wide
	var centre := Vector2(cs, cout)
	# The cut unit between the last whole unit and the start of the curve.
	var lo := minf(from, cs)
	var hi := maxf(from, cs)
	if hi - lo > 0.05:
		_unit(look, lo + JOINT * 0.5, hi - JOINT * 0.5)
		_foot_quad(look, Vector2(lo, half + KERB_WIDE), Vector2(lo, back), Vector2(hi, back), Vector2(hi, half + KERB_WIDE))
		_facing(stand, _high(Vector2(lo, half)), _high(Vector2(lo, back)), _high(Vector2(hi, back)), Vector3.UP)
		_facing(stand, _high(Vector2(lo, half)), _high(Vector2(hi, back)), _high(Vector2(hi, half)), Vector3.UP)
		_upright(stand, Vector2(lo, half), Vector2(hi, half), at(lo, half - 1.0) - at(lo, half))
	# The curved pieces.
	for k: int in CORNER_PIECES:
		var a0 := PI * 0.5 * float(k) / float(CORNER_PIECES)
		var a1 := PI * 0.5 * float(k + 1) / float(CORNER_PIECES)
		var joint := JOINT * 0.5 / radius
		_piece(look,
			func(inward: float) -> Vector2: return _round(cs, cout, dir, radius - inward, a0 + joint),
			func(inward: float) -> Vector2: return _round(cs, cout, dir, radius - inward, a1 - joint))
		_foot_tri(look, centre, _round(cs, cout, dir, radius - KERB_WIDE, a0), _round(cs, cout, dir, radius - KERB_WIDE, a1))
		var f0 := _round(cs, cout, dir, radius, a0)
		var f1 := _round(cs, cout, dir, radius, a1)
		_facing(stand, _high(centre), _high(f0), _high(f1), Vector3.UP)
		_upright(stand, f0, f1, at(f0.x, f0.y) - at(cs, cout))
	# Straight on along the side street to the footway's back, where the kerb stops.
	var along_side := at(mouth + dir, back) - at(mouth, back)      # towards the side street
	if back - cout > 0.05:
		_piece(look,
			func(inward: float) -> Vector2: return Vector2(mouth - dir * inward, cout + JOINT * 0.5),
			func(inward: float) -> Vector2: return Vector2(mouth - dir * inward, back))
		_foot_quad(look, centre, Vector2(cs, back), Vector2(mouth - dir * KERB_WIDE, back), Vector2(mouth - dir * KERB_WIDE, cout))
		_facing(stand, _high(centre), _high(Vector2(cs, back)), _high(Vector2(mouth, back)), Vector3.UP)
		_facing(stand, _high(centre), _high(Vector2(mouth, back)), _high(Vector2(mouth, cout)), Vector3.UP)
		_upright(stand, Vector2(mouth, cout), Vector2(mouth, back), along_side)
	# The footway's back face round the corner. (A forecourt stops where the whole units do.)
	if true:
		var behind := at(from, back + 1.0) - at(from, back)
		look.set_color(FOOTWAY)
		_upright(look, Vector2(from, back), Vector2(mouth - dir * KERB_WIDE, back), behind)
		_upright(stand, Vector2(from, back), Vector2(mouth, back), behind)


## The rounded end of a footway that has road on both sides: the kerb and gutter carry on
## past the last unit by half the footway's width, then go round its end in a half circle.
func _nose(look: SurfaceTool, stand: SurfaceTool, dir: float) -> void:
	if runs.is_empty(): return
	var base: float = runs[0].x if dir < 0.0 else runs[runs.size() - 1].y
	var radius := nose_radius if nose_radius > 0.0 else footway_wide * 0.5
	var reach := nose_reach if nose_reach > 0.0 else radius * 2.0
	var cs := base + dir * (reach - radius)
	var cout := half + radius
	var back := half + footway_wide
	var centre := Vector2(cs, cout)
	var lo := minf(base, cs)
	var hi := maxf(base, cs)
	# The straight piece up to the half circle, and the footway behind it.
	_unit(look, lo + JOINT * 0.5, hi - JOINT * 0.5)
	_foot_quad(look, Vector2(lo, half + KERB_WIDE), Vector2(lo, back), Vector2(hi, back), Vector2(hi, half + KERB_WIDE))
	_facing(stand, _high(Vector2(lo, half)), _high(Vector2(lo, back)), _high(Vector2(hi, back)), Vector3.UP)
	_facing(stand, _high(Vector2(lo, half)), _high(Vector2(hi, back)), _high(Vector2(hi, half)), Vector3.UP)
	_upright(stand, Vector2(lo, half), Vector2(hi, half), at(lo, half - 1.0) - at(lo, half))
	var behind := at(base, back + 1.0) - at(base, back)
	look.set_color(FOOTWAY)
	_upright(look, Vector2(lo, back), Vector2(hi, back), behind)
	_upright(stand, Vector2(lo, back), Vector2(hi, back), behind)
	# The half circle, in pieces about as long as a corner's.
	var pieces := _nose_pieces(radius)
	for k: int in pieces:
		var a0 := PI * float(k) / float(pieces)
		var a1 := PI * float(k + 1) / float(pieces)
		var joint := JOINT * 0.5 / radius
		_piece(look,
			func(inward: float) -> Vector2: return _round(cs, cout, dir, radius - inward, a0 + joint),
			func(inward: float) -> Vector2: return _round(cs, cout, dir, radius - inward, a1 - joint))
		_foot_tri(look, centre, _round(cs, cout, dir, radius - KERB_WIDE, a0), _round(cs, cout, dir, radius - KERB_WIDE, a1))
		var f0 := _round(cs, cout, dir, radius, a0)
		var f1 := _round(cs, cout, dir, radius, a1)
		_facing(stand, _high(centre), _high(f0), _high(f1), Vector3.UP)
		_upright(stand, f0, f1, at(f0.x, f0.y) - at(cs, cout))


## A dead end: the lane stops at the boundary of the plot beyond it, a rendered wall across
## the carriageway and the footway, from the centre line to `reach` out, standing just past
## the end (`dir` +1: past the end, -1: before the start).
const END_WALL_THICK := 0.12
const END_WALL_HIGH := 1.2
const COPING_PROUD := 0.03
const COPING_HIGH := 0.06
const RENDER := Color(0.62, 0.61, 0.58)
var end_walls := 0

## ack: how far past the end the wall stands (0: at the end itself). Further back where a
## house's door would otherwise be cut off by it.
func end_wall(dir: float, reach: float, back: float = 0.0) -> void:
	if runs.is_empty(): return
	var edge_s: float = (runs[runs.size() - 1].y if dir > 0.0 else runs[0].x) + dir * back
	var s0 := edge_s if dir > 0.0 else edge_s - END_WALL_THICK
	var s1 := s0 + END_WALL_THICK
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var stand := SurfaceTool.new()
	stand.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(RENDER)
	_solid(tool, stand, s0, s1, 0.0, reach, -FOOT, END_WALL_HIGH)
	tool.set_color(RENDER.lightened(0.08))
	_solid(tool, stand, s0 - COPING_PROUD, s1 + COPING_PROUD, 0.0, reach + COPING_PROUD, END_WALL_HIGH, END_WALL_HIGH + COPING_HIGH)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.94
	var wall := MeshInstance3D.new()
	wall.name = "EndWall%d" % end_walls
	wall.mesh = tool.commit()
	wall.material_override = material
	add_child(wall)
	var body := StaticBody3D.new()
	body.name = "EndWallBody%d" % end_walls
	var shape := CollisionShape3D.new()
	shape.shape = stand.commit().create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	end_walls += 1


## A box between two places along (s), two out and two heights above the ground at the centre
## line's end, every face turned outwards.
func _solid(tool: SurfaceTool, stand: SurfaceTool, s0: float, s1: float, o0: float, o1: float, y0: float, y1: float) -> void:
	var ground := at(s0, 0.0).y
	var c: Array[Vector3] = []
	for corner: Array in [[s0, o0, y0], [s1, o0, y0], [s1, o1, y0], [s0, o1, y0], [s0, o0, y1], [s1, o0, y1], [s1, o1, y1], [s0, o1, y1]]:
		var p := at(float(corner[0]), float(corner[1]))
		c.append(Vector3(p.x, ground + float(corner[2]), p.z))
	var middle := Vector3.ZERO
	for p: Vector3 in c: middle += p / 8.0
	for face: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		var q: Array[Vector3] = [c[int(face[0])], c[int(face[1])], c[int(face[2])], c[int(face[3])]]
		var toward := (q[0] + q[1] + q[2] + q[3]) / 4.0 - middle
		for target: SurfaceTool in [tool, stand]:
			_facing(target, q[0], q[1], q[2], toward)
			_facing(target, q[0], q[2], q[3], toward)


## The paving between this side's footway and another lane's, where the two lanes run so close
## that the ground between them would be a trench: from `out0` to `out1` (metres out from the
## centre line), `s0` to `s1` along. At footway height, with an upright face at each end.
func infill(s0: float, s1: float, out0: float, out1: float, outer_face: bool = false) -> void:
	var look := SurfaceTool.new()
	look.begin(Mesh.PRIMITIVE_TRIANGLES)
	look.set_smooth_group(-1)
	var stand := SurfaceTool.new()
	stand.begin(Mesh.PRIMITIVE_TRIANGLES)
	look.set_color(FOOTWAY)
	var steps := maxi(int(ceil((s1 - s0) / UNIT)), 1)
	for i: int in steps:
		var a := lerpf(s0, s1, float(i) / float(steps))
		var b := lerpf(s0, s1, float(i + 1) / float(steps))
		for tool: SurfaceTool in [look, stand]:
			_facing(tool, _high(Vector2(a, out0)), _high(Vector2(a, out1)), _high(Vector2(b, out1)), Vector3.UP)
			_facing(tool, _high(Vector2(a, out0)), _high(Vector2(b, out1)), _high(Vector2(b, out0)), Vector3.UP)
	var forward := at(s1, out0) - at(s0, out0)
	for tool: SurfaceTool in [look, stand]:
		_upright(tool, Vector2(s0, out0), Vector2(s0, out1), -forward)
		_upright(tool, Vector2(s1, out0), Vector2(s1, out1), forward)
		# (Where nothing stands along its outer edge, that edge's own face: the strip before a set-back end wall.)
		if outer_face: _upright(tool, Vector2(s0, out1), Vector2(s1, out1), at(s0, out1 + 1.0) - at(s0, out1))
	look.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.92
	var instance := MeshInstance3D.new()
	instance.name = "Infill"
	instance.mesh = look.commit()
	instance.material_override = material
	add_child(instance)
	var body := StaticBody3D.new()
	body.name = "InfillBody"
	var shape := CollisionShape3D.new()
	shape.shape = stand.commit().create_trimesh_shape()
	body.add_child(shape)
	add_child(body)


## A wedge of paving behind the footway from s0 to s1: from inner out to outer0 at s0 and to
## outer1 at s1, at the footway's height, with its outer face and its two ends. Where a footway
## carries on from a wider one and the difference is taken up along its length.
## One triangle of pavement top for a surface built after `build()` has finished, with the same
## metre UVs `_foot_tri` uses: across is metres out from the kerb's road face, up is metres along
## the street. `wedge()` and `paving()` make their own meshes, so they cannot write into `_tops`.
func _top_tri(tool: SurfaceTool, a: Vector2, b: Vector2, c: Vector2) -> void:
	var order: Array[Vector2] = [a, b, c]
	if (_high(b) - _high(a)).cross(_high(c) - _high(a)).y * _cross_sign < 0.0: order = [a, c, b]
	for point: Vector2 in order:
		tool.set_uv(Vector2(point.y - half, point.x))
		tool.add_vertex(_high(point))


func wedge(s0: float, s1: float, inner: float, outer0: float, outer1: float) -> void:
	var look := SurfaceTool.new()
	look.begin(Mesh.PRIMITIVE_TRIANGLES)
	look.set_smooth_group(-1)
	var stand := SurfaceTool.new()
	stand.begin(Mesh.PRIMITIVE_TRIANGLES)
	look.set_color(FOOTWAY)
	# Where the street has a paving material, the wedge's top is split off into its own surface
	# with UVs so it matches the footway it carries on from; the upright faces and every triangle
	# of the collider stay exactly as they were.
	var paved_top: SurfaceTool = null
	if footway_material != null:
		paved_top = SurfaceTool.new()
		paved_top.begin(Mesh.PRIMITIVE_TRIANGLES)
		paved_top.set_smooth_group(-1)      # as the surface it was split out of always was
	var steps := maxi(int(ceil((s1 - s0) / UNIT)), 1)
	for i: int in steps:
		var a := lerpf(s0, s1, float(i) / float(steps))
		var b := lerpf(s0, s1, float(i + 1) / float(steps))
		var oa := lerpf(outer0, outer1, float(i) / float(steps))
		var ob := lerpf(outer0, outer1, float(i + 1) / float(steps))
		if paved_top != null:
			_top_tri(paved_top, Vector2(a, inner), Vector2(a, oa), Vector2(b, ob))
			_top_tri(paved_top, Vector2(a, inner), Vector2(b, ob), Vector2(b, inner))
			_facing(stand, _high(Vector2(a, inner)), _high(Vector2(a, oa)), _high(Vector2(b, ob)), Vector3.UP)
			_facing(stand, _high(Vector2(a, inner)), _high(Vector2(b, ob)), _high(Vector2(b, inner)), Vector3.UP)
		else:
			for tool: SurfaceTool in [look, stand]:
				_facing(tool, _high(Vector2(a, inner)), _high(Vector2(a, oa)), _high(Vector2(b, ob)), Vector3.UP)
				_facing(tool, _high(Vector2(a, inner)), _high(Vector2(b, ob)), _high(Vector2(b, inner)), Vector3.UP)
		for tool: SurfaceTool in [look, stand]:
			_upright(tool, Vector2(a, oa), Vector2(b, ob), at(a, oa + 1.0) - at(a, oa))
	var forward := at(s1, inner) - at(s0, inner)
	for tool: SurfaceTool in [look, stand]:
		if outer0 - inner > 0.01: _upright(tool, Vector2(s0, inner), Vector2(s0, outer0), -forward)
		if outer1 - inner > 0.01: _upright(tool, Vector2(s1, inner), Vector2(s1, outer1), forward)
	look.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.92
	if paved_top != null:
		paved_top.generate_normals()
		var paved := MeshInstance3D.new()
		paved.name = "WedgeTop"
		paved.mesh = paved_top.commit()
		paved.material_override = footway_material
		add_child(paved)
	var instance := MeshInstance3D.new()
	instance.name = "Wedge"
	instance.mesh = look.commit()
	instance.material_override = material
	add_child(instance)
	var body := StaticBody3D.new()
	body.name = "WedgeBody"
	var shape := CollisionShape3D.new()
	shape.shape = stand.commit().create_trimesh_shape()
	body.add_child(shape)
	add_child(body)


## Makes this edge the kerb round a turning circle: centre, the kerb face's radius, from one
## angle round to the other (radians, increasing), and the footway's width outside it.
func make_round(map: Node3D, centre: Vector2, kerb_r: float, from_angle: float, to_angle: float, footway: float) -> void:
	_map = map
	is_round = true
	side = -1.0      # (metres out grow away from the centre: faces are turned as on the -1 side of a line)
	half = kerb_r
	footway_wide = footway
	round_centre = centre
	round_from = from_angle
	runs.append(Vector2(0.0, (to_angle - from_angle) * kerb_r))


func fillet_pieces() -> int:
	return maxi(int(ceil(fillet_r * fillet_angle / 0.5)), fillet_steps)


## One paved surface over an outline in the world (the tip of the block at the tram fork, behind
## its two kerbs, where two footways would overlap): at the kerb's height, to walk on, with an
## upright face down into the ground along each edge of the outline listed in `faces` (edge i
## runs from point i to the next).
func paving(outline: PackedVector2Array, faces: PackedInt32Array) -> void:
	var look := SurfaceTool.new()
	look.begin(Mesh.PRIMITIVE_TRIANGLES)
	look.set_smooth_group(-1)
	look.set_color(FOOTWAY)
	var stand := SurfaceTool.new()
	stand.begin(Mesh.PRIMITIVE_TRIANGLES)
	var high := func(p: Vector2) -> Vector3: return Vector3(p.x, float(_map.ground_height(p.x, p.y)) + KERB_HIGH, p.y)
	var low := func(p: Vector2) -> Vector3: return Vector3(p.x, float(_map.ground_height(p.x, p.y)) - FOOT, p.y)
	# (A triangle's front is the side its corners run clockwise on: p, q, r faces `toward` when
	# (q - p) x (r - p) points away from it.)
	var add := func(p: Vector3, q: Vector3, r: Vector3, toward: Vector3) -> void:
		var order: Array[Vector3] = [p, q, r]
		if (q - p).cross(r - p).dot(toward) >= 0.0: order = [p, r, q]
		for tool: SurfaceTool in [look, stand]:
			for point: Vector3 in order: tool.add_vertex(point)
	# The top takes the street's paving material where there is one, with the same metre UVs as a
	# straight footway so the grain runs on across a corner or an island. The carrier's own line
	# gives those coordinates, projected WITHOUT clamping: a traced surface overhangs its carrier's
	# ends, and `along_of` saturates there, which would squash the texture over the overhang.
	var paved_top: SurfaceTool = null
	var straight: bool = _points.size() == 2
	var base: Vector2 = round_centre if _points.is_empty() else _points[0]
	var along_dir := Vector2.RIGHT
	var out_dir := Vector2.DOWN
	if straight:
		along_dir = (_points[1] - _points[0]).normalized()
		out_dir = Vector2(-along_dir.y, along_dir.x) * side
	if footway_material != null:
		paved_top = SurfaceTool.new()
		paved_top.begin(Mesh.PRIMITIVE_TRIANGLES)
		paved_top.set_smooth_group(-1)      # as the surface it was split out of always was
	var uv_of := func(p: Vector3) -> Vector2:
		if straight:
			var flat := Vector2(p.x, p.z) - base
			return Vector2(flat.dot(out_dir) - half, flat.dot(along_dir))
		return Vector2(float(out_of(p)) - half, float(along_of(p)))
	var add_top := func(p: Vector3, q: Vector3, r: Vector3) -> void:
		var order: Array[Vector3] = [p, q, r]
		if (q - p).cross(r - p).dot(Vector3.UP) >= 0.0: order = [p, r, q]
		for point: Vector3 in order:
			if paved_top != null:
				paved_top.set_uv(uv_of.call(point))
				paved_top.add_vertex(point)
			else:
				look.add_vertex(point)
			stand.add_vertex(point)
	var corners := Geometry2D.triangulate_polygon(outline)
	for i: int in range(0, corners.size(), 3):
		add_top.call(high.call(outline[corners[i]]), high.call(outline[corners[i + 1]]), high.call(outline[corners[i + 2]]))
	for i: int in faces:
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var across := Vector2(-(b - a).y, (b - a).x).normalized()
		# (Outward: the side of the edge that is not inside the outline.)
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + across * 0.02, outline): across = -across
		var toward := Vector3(across.x, 0.0, across.y)
		add.call(low.call(a), high.call(a), high.call(b), toward)
		add.call(low.call(a), high.call(b), low.call(b), toward)
	look.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.92
	if paved_top != null:
		paved_top.generate_normals()
		var paved := MeshInstance3D.new()
		paved.name = "PavingTop"
		paved.mesh = paved_top.commit()
		paved.material_override = footway_material
		add_child(paved)
	var instance := MeshInstance3D.new()
	instance.name = "Paving"
	instance.mesh = look.commit()
	instance.material_override = material
	add_child(instance)
	var body := StaticBody3D.new()
	body.name = "PavingBody"
	var shape := CollisionShape3D.new()
	shape.shape = stand.commit().create_trimesh_shape()
	body.add_child(shape)
	add_child(body)


func fillet_point(radius: float, angle: float) -> Vector2:
	return _round(fillet_at, half + fillet_r, 1.0, radius, angle)


## The flare from the straight kerb into a turning circle's: a curve of fillet_r with the road
## round its outside and the footway inside it, as wide as the straight footway, so its back
## runs smoothly from the straight footway's back to the circle's.
func _fillet(look: SurfaceTool, stand: SurfaceTool) -> void:
	var centre := Vector2(fillet_at, half + fillet_r)
	var pieces := fillet_pieces()
	var joint := JOINT * 0.5 / fillet_r
	var wide := footway_wide if fillet_footway < 0.0 else fillet_footway
	for k: int in pieces:
		var a0 := fillet_angle * float(k) / float(pieces)
		var a1 := fillet_angle * float(k + 1) / float(pieces)
		_piece(look,
			func(inward: float) -> Vector2: return fillet_point(fillet_r - inward, a0 + joint),
			func(inward: float) -> Vector2: return fillet_point(fillet_r - inward, a1 - joint))
		_foot_quad(look, fillet_point(fillet_r - KERB_WIDE, a0), fillet_point(fillet_r - wide, a0), fillet_point(fillet_r - wide, a1), fillet_point(fillet_r - KERB_WIDE, a1))
		var f0 := fillet_point(fillet_r, a0)
		var f1 := fillet_point(fillet_r, a1)
		var b0 := fillet_point(fillet_r - wide, a0)
		var b1 := fillet_point(fillet_r - wide, a1)
		_facing(stand, _high(f0), _high(b0), _high(b1), Vector3.UP)
		_facing(stand, _high(f0), _high(b1), _high(f1), Vector3.UP)
		_upright(stand, f0, f1, at(f0.x, f0.y) - at(centre.x, centre.y))
		look.set_color(FOOTWAY)
		_upright(look, b0, b1, at(centre.x, centre.y) - at(b0.x, b0.y))
		_upright(stand, b0, b1, at(centre.x, centre.y) - at(b0.x, b0.y))
	# (At a street's own end the footway stops with the kerb: its end face, toward the cross road.)
	if fillet_end:
		var i0 := fillet_point(fillet_r - KERB_WIDE, fillet_angle)
		var o0 := fillet_point(fillet_r - footway_wide, fillet_angle)
		var onward := at(o0.x, o0.y + 1.0) - at(o0.x, o0.y)
		look.set_color(FOOTWAY)
		_upright(look, i0, o0, onward)
		_upright(stand, fillet_point(fillet_r, fillet_angle), o0, onward)


## The road's surface past the street's end, over `end_patch` (an outline in the world), on the
## ground as the ribbon is, in this street's own metres so its grain carries on from the ribbon's.
func _end_patch_asphalt() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := Geometry2D.triangulate_polygon(end_patch)
	# (Its metres along run on past the end in a straight line: along_of stops at the end, and
	# would stretch the grain into streaks.)
	var last := _points[_points.size() - 1]
	var ahead := (last - _points[_points.size() - 2]).normalized()
	var across := Vector2(-ahead.y, ahead.x) * side
	var length := _lengths[_lengths.size() - 1]
	for i: int in range(0, corners.size(), 3):
		var order: Array[Vector2] = [end_patch[corners[i]], end_patch[corners[i + 1]], end_patch[corners[i + 2]]]
		# (Turned to face up: clockwise seen from above, where +z is down the screen.)
		if (order[1] - order[0]).cross(order[2] - order[0]) < 0.0: order = [order[0], order[2], order[1]]
		for point: Vector2 in order:
			tool.set_uv(Vector2((point - last).dot(across), length + (point - last).dot(ahead)))
			tool.add_vertex(Vector3(point.x, float(_map.ground_height(point.x, point.y)) + ASPHALT_LIFT, point.y))
	tool.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = "EndAsphalt"
	instance.mesh = tool.commit()
	var plain: ShaderMaterial = ASPHALT.duplicate()
	plain.set_shader_parameter("edge_line_offset", 1000.0)
	instance.material_override = plain
	add_child(instance)


## The road between an end corner's curve and the corner its two kerb lines would make: a fan
## from that corner (at the gutter's outer edge) round to the gutter's outer edge on the curve.
## The cross road's own painted surface lies beyond it.
func _end_corner_asphalt() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sharp := Vector2(fillet_at + fillet_r + GUTTER_WIDE, half - GUTTER_WIDE)
	var pieces := fillet_pieces()
	for k: int in pieces:
		var p0 := fillet_point(fillet_r + GUTTER_WIDE, fillet_angle * float(k) / float(pieces))
		var p1 := fillet_point(fillet_r + GUTTER_WIDE, fillet_angle * float(k + 1) / float(pieces))
		var order: Array[Vector2] = [sharp, p0, p1]
		var a := at(sharp.x, sharp.y)
		# (Turned to face up as the footway's own top is: see _facing.)
		if (at(p0.x, p0.y) - a).cross(at(p1.x, p1.y) - a).y * _cross_sign < 0.0: order = [sharp, p1, p0]
		for point: Vector2 in order:
			tool.set_uv(Vector2(point.y, point.x))
			tool.add_vertex(at(point.x, point.y, ASPHALT_LIFT))
	tool.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = "CornerAsphalt"
	instance.mesh = tool.commit()
	var plain: ShaderMaterial = ASPHALT.duplicate()
	plain.set_shader_parameter("edge_line_offset", 1000.0)
	instance.material_override = plain
	add_child(instance)


## The road's surface over a turning circle: a fan from its centre to the outline that runs
## along the outer edge of every cast gutter piece round it (given in the world), and across
## the street where this side's ribbon stops. Grain in this side's own metres, so it carries on
## from the ribbon's.
func circle_asphalt(outline: PackedVector3Array, centre: Vector3) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := at(0.0, 0.0)
	var heading := (at(1.0, 0.0) - origin).normalized()
	var outward := (at(0.0, 1.0) - origin).normalized()
	var points: Array[Vector3] = []
	for p: Vector3 in outline: points.append(Vector3(p.x, float(_map.ground_height(p.x, p.z)) + ASPHALT_LIFT, p.z))
	var middle := Vector3(centre.x, float(_map.ground_height(centre.x, centre.z)) + ASPHALT_LIFT, centre.z)
	for i: int in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var tri: Array[Vector3] = [middle, a, b]
		# (Godot's front faces wind clockwise seen from above.)
		if (a - middle).cross(b - middle).y > 0.0: tri = [middle, b, a]
		for p: Vector3 in tri:
			var flat := p - origin
			tool.set_uv(Vector2(flat.dot(outward), flat.dot(heading)))
			tool.add_vertex(p)
	tool.generate_normals()
	var no_line: ShaderMaterial = ASPHALT.duplicate()
	no_line.set_shader_parameter("edge_line_offset", 1000.0)
	var instance := MeshInstance3D.new()
	instance.name = "CircleAsphalt"
	instance.mesh = tool.commit()
	instance.material_override = no_line
	add_child(instance)


## One piece of a paved top on its own surface. Each corner: metres along, metres out, height.
func _paved(which: String, p0: Array, p1: Array, p2: Array, p3: Array) -> void:
	if not _tops.has(which):
		var fresh := SurfaceTool.new()
		fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
		# The footway's shading policy has to be set where the tool is MADE, and a straight run makes
		# it here before `_foot_tri` ever sees it. (Codex, 2026-11-16: I set it in the other creation
		# path only, so 22 triangles of straight pavement kept the smooth default.) Forecourts keep
		# their own shading either way.
		if flat_paving and which == "Footway": fresh.set_smooth_group(-1)
		_tops[which] = fresh
	var tool: SurfaceTool = _tops[which]
	# A paved footway normally carries no vertex colour: the material is the whole look. Where a
	# material wants the footway's own tone to tint from, this hands it on. Footway only — a
	# forecourt keeps what it had. (Codex's interface request, 2026-11-16.)
	if retain_footway_color and which == "Footway": tool.set_color(FOOTWAY)
	var corners: Array = [p0, p1, p2, p3]
	var order := PackedInt32Array([0, 1, 2, 0, 2, 3]) if side < 0.0 else PackedInt32Array([0, 2, 1, 0, 3, 2])
	for index: int in order:
		var corner: Array = corners[index]
		tool.set_uv(Vector2(float(corner[1]) - half, float(corner[0])))
		tool.add_vertex(_lifted(float(corner[0]), float(corner[1]), float(corner[2])))


## What one stands on: the kerb's face, the top from the kerb to the footway's back, the back
## face and the ends. Plain faces, no chamfer, so a foot meets a clean step.
func _standing(tool: SurfaceTool, s0: float, s1: float) -> void:
	var steps := maxi(int(round((s1 - s0) / UNIT)), 1)
	var outer := half + footway_wide
	for i: int in steps:
		var a := lerpf(s0, s1, float(i) / float(steps))
		var b := lerpf(s0, s1, float(i + 1) / float(steps))
		var fa := _lifted(a, half, top(a))
		var fb := _lifted(b, half, top(b))
		var oa := _lifted(a, outer, top(a))
		var ob := _lifted(b, outer, top(b))
		_quad(tool, at(a, half, -FOOT), fa, fb, at(b, half, -FOOT))
		_quad(tool, fa, oa, ob, fb)
		if forecourt <= 0.0: _quad(tool, oa, at(a, outer, -FOOT), at(b, outer, -FOOT), ob)
		else: _quad(tool, oa, at(a, outer + forecourt, FORECOURT_END), at(b, outer + forecourt, FORECOURT_END), ob)
	for s: float in [s0, s1]:
		var f := _lifted(s, half, top(s))
		var o := _lifted(s, outer, top(s))
		if s == s0: _quad(tool, at(s, half, -FOOT), at(s, outer, -FOOT), o, f)
		else: _quad(tool, f, o, at(s, outer, -FOOT), at(s, half, -FOOT))


func _lifted(s: float, out: float, height: float) -> Vector3:
	var point := at(s, out)
	return Vector3(point.x, height, point.z)


## Faces are given so that they show from outside on side +1; the other side is the mirror,
## so its faces are turned.
## A quad whose four corners each carry their own alpha: the kerb's height encoding. Separate
## from `_quad` on purpose — that one has 41 callers and none of the others wants this.
func _quad_marked(tool: SurfaceTool, tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3, aa: float, ab: float, ac: float, ad: float) -> void:
	_tri_marked(tool, tint, a, b, c, aa, ab, ac)
	_tri_marked(tool, tint, a, c, d, aa, ac, ad)


func _tri_marked(tool: SurfaceTool, tint: Color, a: Vector3, b: Vector3, c: Vector3, aa: float, ab: float, ac: float) -> void:
	# The same winding as `_tri`: a, b, c on side -1 and a, c, b on side +1. Each alpha travels
	# with its own vertex, so reordering cannot separate them. (Codex caught this in review before
	# it ever ran: without the side test every marked face on side +1 would have faced inwards,
	# and the defaults-off probe could not have seen it.)
	var order: Array = [[a, aa], [b, ab], [c, ac]] if side < 0.0 else [[a, aa], [c, ac], [b, ab]]
	for pair: Array in order:
		tool.set_color(Color(tint.r, tint.g, tint.b, float(pair[1])))
		tool.add_vertex(pair[0])


## `_facing` with an alpha on each corner, for the cast pieces of `_piece`. It repeats `_facing`'s
## own turn test rather than `_tri`'s side rule, because that is what the faces beside it use: a
## corner's piece is wound by where its outline step points, not by which side of the street it is
## on. Each alpha travels with its own vertex, so the swap cannot separate them.
func _facing_marked(tool: SurfaceTool, tint: Color, p: Vector3, q: Vector3, r: Vector3, toward: Vector3, ap: float, aq: float, ar: float) -> void:
	var order: Array = [[p, ap], [q, aq], [r, ar]]
	if (q - p).cross(r - p).dot(toward) * _cross_sign < 0.0:
		order = [[p, ap], [r, ar], [q, aq]]
	for pair: Array in order:
		tool.set_color(Color(tint.r, tint.g, tint.b, float(pair[1])))
		tool.add_vertex(pair[0])


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(tool, a, b, c)
	_tri(tool, a, c, d)


## The drain inlet in the gutter of one unit: an iron rim with bars across the channel (across,
## so a bicycle's tyre cannot drop between them), flush with the gutter's road edge, and the
## dark of the catch pit under them.
func _grate(tool: SurfaceTool, s0: float, s1: float) -> void:
	var level := GUTTER_LIP
	var inner := half - GUTTER_WIDE
	# The pit: a dark floor just under the bars. (The pit itself would be under the ground.)
	tool.set_color(PIT)
	_slab(tool, s0, s1, inner, half, level - 0.014, level - 0.013)
	tool.set_color(IRON)
	# The rim: two long sides and two ends.
	_slab(tool, s0, s1, inner, inner + GRATE_RIM, -FOOT, level)
	_slab(tool, s0, s1, half - GRATE_RIM, half, -FOOT, level)
	_slab(tool, s0, s0 + GRATE_RIM, inner + GRATE_RIM, half - GRATE_RIM, -FOOT, level)
	_slab(tool, s1 - GRATE_RIM, s1, inner + GRATE_RIM, half - GRATE_RIM, -FOOT, level)
	# The bars, across the channel, as many as fit at their pitch.
	var room := s1 - s0 - GRATE_RIM * 2.0
	var bars := int(floor((room - GRATE_PITCH + GRATE_BAR) / GRATE_PITCH))
	var first := s0 + GRATE_RIM + (room - float(bars - 1) * GRATE_PITCH - GRATE_BAR) * 0.5
	for i: int in bars:
		var a := first + float(i) * GRATE_PITCH
		_slab(tool, a, a + GRATE_BAR, inner + GRATE_RIM, half - GRATE_RIM, level - 0.012, level)
	# One tie bar along the middle, under the bars' tops, holding them.
	var mid := (inner + half) * 0.5
	_slab(tool, s0 + GRATE_RIM, s1 - GRATE_RIM, mid - 0.004, mid + 0.004, level - 0.012, level - 0.003)


## A block from s0 to s1 along, out0 to out1 across, low to high above the road at the kerb's
## face: its top and its four sides.
func _slab(tool: SurfaceTool, s0: float, s1: float, out0: float, out1: float, low: float, high: float) -> void:
	var y0 := at(s0, half).y
	var y1 := at(s1, half).y
	var a := _lifted(s0, out0, y0 + high)
	var b := _lifted(s0, out1, y0 + high)
	var c := _lifted(s1, out1, y1 + high)
	var d := _lifted(s1, out0, y1 + high)
	var al := _lifted(s0, out0, y0 + low)
	var bl := _lifted(s0, out1, y0 + low)
	var cl := _lifted(s1, out1, y1 + low)
	var dl := _lifted(s1, out0, y1 + low)
	_quad(tool, a, b, c, d)
	_quad(tool, al, bl, b, a)
	_quad(tool, bl, cl, c, b)
	_quad(tool, cl, dl, d, c)
	_quad(tool, dl, al, a, d)


## The utility pole: a tapered concrete shaft out of the footway, a galvanised cable riser
## clamped to it by two bands, and a cross-arm with three insulators near the top. No wires:
## they wait for the rest of the pole line.
func _pole(tool: SurfaceTool, pole_at: float) -> void:
	var foot := _lifted(pole_at, pole_out, top(pole_at))
	var along := (at(pole_at + 1.0, 0.0) - at(pole_at, 0.0)).normalized()
	var across := (at(pole_at, 1.0) - at(pole_at, 0.0)).normalized()
	tool.set_smooth_group(1)
	tool.set_color(POLE_CONCRETE)
	# The pole itself is pre-stressed concrete, which is what a Japanese distribution pole is made
	# of, so it stays on the matte surface with the kerbs. Only the ironmongery bolted to it is
	# metal. Making the whole pole shiny would be the easy mistake and the wrong one.
	_tube(tool, foot, POLE_FOOT_RADIUS, foot + Vector3.UP * POLE_HIGH, POLE_TOP_RADIUS, 18, true)
	# Steel goes to the metal surface and porcelain to the glazed one. With the flag off both are
	# `tool`, and the call order below then reproduces the original sequence exactly.
	var steel: SurfaceTool = _metal if _metal != null else tool
	var glaze: SurfaceTool = _glazed if _glazed != null else tool
	# The riser: a steel pipe up the pole's down-street side, for the cable that goes
	# underground to a house.
	steel.set_smooth_group(1)
	steel.set_color(GALVANISED)
	var pipe_foot := foot + along * (POLE_FOOT_RADIUS + 0.03)
	var lean := (POLE_FOOT_RADIUS - POLE_TOP_RADIUS) / POLE_HIGH
	var pipe_top := pipe_foot + Vector3.UP * 3.2 - along * lean * 3.2
	_tube(steel, pipe_foot, 0.027, pipe_top, 0.027, 10, true)
	# Two bands round the pole, each with a clamp round the pipe.
	for high: float in [0.9, 2.4]:
		var radius := POLE_FOOT_RADIUS - lean * high + 0.004
		_tube(steel, foot + Vector3.UP * high, radius, foot + Vector3.UP * (high + 0.03), radius - lean * 0.03, 18, false)
		var clamp_foot := pipe_foot + Vector3.UP * high - along * lean * high
		_tube(steel, clamp_foot, 0.031, clamp_foot + Vector3.UP * 0.03, 0.031, 10, false)
	steel.set_smooth_group(-1)
	# The cross-arm, across the street's direction, and its three insulators.
	var arm := foot + Vector3.UP * (POLE_HIGH - ARM_BELOW_TOP) + along * (POLE_TOP_RADIUS + 0.05)
	_box(steel, arm, along * 0.0375, Vector3.UP * 0.0375, across * side * 0.9)
	glaze.set_smooth_group(2)
	glaze.set_color(PORCELAIN)
	for offset: float in ARM_SEATS:
		var seat := arm + across * offset + Vector3.UP * 0.0375
		_tube(glaze, seat, 0.045, seat + Vector3.UP * 0.13, 0.03, 10, true)
	glaze.set_smooth_group(-1)


## Where a wire is tied on, at one pole: the top of each insulator on its cross-arm.
func _wire_seats(pole_at: float) -> Array[Vector3]:
	var foot := _lifted(pole_at, pole_out, top(pole_at))
	var along := (at(pole_at + 1.0, 0.0) - at(pole_at, 0.0)).normalized()
	var across := (at(pole_at, 1.0) - at(pole_at, 0.0)).normalized()
	var arm := foot + Vector3.UP * (POLE_HIGH - ARM_BELOW_TOP) + along * (POLE_TOP_RADIUS + 0.05)
	var seats: Array[Vector3] = []
	for offset: float in ARM_SEATS: seats.append(arm + across * offset + Vector3.UP * (0.0375 + 0.13))
	return seats


## The wires between one pole and the next on this edge: each hangs in a curve, lowest in the
## middle of the span, the way a cable hangs under its own weight. Nothing is strung past the
## last pole: that span waits for the next street's poles.
func _wires(tool: SurfaceTool) -> void:
	if poles.size() < 2: return
	tool.set_smooth_group(3)
	tool.set_color(WIRE)
	for i: int in poles.size() - 1:
		var near := _wire_seats(poles[i])
		var far := _wire_seats(poles[i + 1])
		var span := poles[i + 1] - poles[i]
		# (A short span hangs less than a long one, as the same cable would.)
		var sag := WIRE_SAG * minf(span / POLE_SPACING, 1.0)
		for w: int in near.size():
			var last := near[w]
			for k: int in range(1, WIRE_STEPS + 1):
				var t := float(k) / float(WIRE_STEPS)
				var point := near[w].lerp(far[w], t) - Vector3.UP * (sag * 4.0 * t * (1.0 - t))
				_tube(tool, last, WIRE_RADIUS, point, WIRE_RADIUS, 5, false)
				last = point
	tool.set_smooth_group(-1)


## The cable from each pole to the building it feeds, and the bracket it lands on.
##
## A pole line that connects to nothing is scenery. Every house on a Japanese residential street
## takes a drop from the nearest pole to a bracket under its eaves, and the absence of that was
## the loudest missing thing once the street was looked at rather than measured.
##
## The rules it keeps, each with a cause rather than a taste:
##
##   * **Only a building between DROP_MIN_HIGH and DROP_MAX_HIGH.** Measured, one pole has a
##     23.7 m block in reach; a domestic drop climbing to its twenty-third metre would be wrong
##     to anyone who knows these streets, and a block that size has its own supply. Too tall is
##     skipped rather than fudged, and so is too short — a boundary wall takes no electricity.
##   * **It leaves the pole below the distribution arm**, not from a wire seat: the drop and the
##     three-phase wires are different cables and do not share an insulator.
##   * **It lands under the eaves and never above the pole's own arm.** A cable does not run
##     uphill from the pole that feeds it, so the landing is clamped below where it starts.
##   * **The span is measured to the real face of the box, in the box's own frame.** An earlier
##     estimate subtracted half the larger dimension from the centre distance, which
##     over-subtracts on anything not square-on and reported a 0.4 m span that does not exist.
##
## Same radius, colour and sag shape as `_wires`, because it is the same kind of cable; a drop
## that looked newer than the line it comes off would be its own tell.
func _service_drops(tool: SurfaceTool) -> void:
	if poles.is_empty(): return
	# `"data" in _map` first: reading a property a node has not got throws before the type test
	# can reject it, and every probe that lays a street on a flat-ground stub was printing that
	# error on each of 190 sides. The guard was right; it just could not be reached.
	if _map == null or not ("data" in _map) or not (_map.data is Dictionary): return
	var boxes: Array = _drop_candidates()
	if boxes.is_empty(): return
	tool.set_smooth_group(3)
	tool.set_color(WIRE)
	for pole_at: float in poles:
		var foot := _lifted(pole_at, pole_out, top(pole_at))
		var start := foot + Vector3.UP * (POLE_HIGH - ARM_BELOW_TOP - DROP_BELOW_ARM)
		var chosen: Array = _drop_landing(start, boxes)
		if chosen.is_empty(): continue
		var landing: Vector3 = chosen[0]
		# The bracket: a short arm standing off the wall, which is what the cable is tied to.
		var inward := (start - landing)
		inward.y = 0.0
		if inward.length() < 0.001: continue
		var tie: Vector3 = landing + inward.normalized() * DROP_BRACKET
		_tube(tool, landing, WIRE_RADIUS * 1.8, tie, WIRE_RADIUS * 1.8, 5, true)
		# The cable itself, hanging the way the spans between poles hang.
		var last := start
		for k: int in range(1, DROP_STEPS + 1):
			var t := float(k) / float(DROP_STEPS)
			var point := start.lerp(tie, t) - Vector3.UP * (DROP_SAG * 4.0 * t * (1.0 - t))
			_tube(tool, last, WIRE_RADIUS, point, WIRE_RADIUS, 5, false)
			last = point
		service_drops += 1
		# Per drop, so the next observer can check each one rather than take a total on trust:
		# which building it chose, whether that was the real house or the proxy box, where it
		# left the pole and where it landed, and the span measured between them.
		service_drop_log.append({
			"building": int(chosen[1]), "source": str(chosen[2]), "span": float(chosen[3]),
			"eave_limited": bool(chosen[4]), "opening_slid": bool(chosen[5]),
			"pole": start, "landing": landing,
		})
		if bool(chosen[4]): eave_limited += 1
		if bool(chosen[5]): opening_slides += 1
	tool.set_smooth_group(-1)


## Where the drop from `start` lands, or `Vector3.INF` if this pole feeds nothing it should.
## The point is on the chosen box's own wall, under its eaves and never above `start`.
## The boxes a drop could ever land on, worked out **once for the whole map** and kept on the map
## itself, not re-filtered per pole.
##
## The first version of this scanned all 6,411 boxes inside `_drop_landing`, which is called per
## pole, inside `build()`, which is called per street side — and the world build stopped
## finishing at all: no `MAP1_BLOCKOUT` line, no probe output, killed at 600 s where the same
## probe had taken well under a minute. The arithmetic said 28 poles x 6,411 boxes was nothing,
## and the arithmetic was wrong about how many times it actually ran. **Cache the thing that does
## not change per caller.** The filtered list is a few hundred entries and every street shares it.
## How far along the wall the landing must slide to miss every window on it, 0.0 if it is already
## clear, or NAN if that wall has no clear spot at that height.
##
## A service bracket is bolted to masonry. The landing was clamped into the footprint and nothing
## asked whether the point was wall or pane, so three brackets ended up inside window openings —
## found by Codex's facade check, not by eye, because which house and which wall it happens on is
## not predictable from looking at one street.
##
## Window records carry their wall, floor, `at` along that wall, `width`, and `sill`/`head`
## heights above **that floor's** level; the kit puts level 0 at `FLOOR_ABOVE_GROUND` and level 1
## a storey above it. Only openings overlapping the landing's own height matter — a ground-floor
## window is irrelevant to a bracket under the eaves — so the height test comes first rather than
## sliding away from something the cable was never near.
static func _slide_clear(plan: Dictionary, face: String, along: float, y: float, floor_y: float) -> float:
	var spec: Dictionary = plan.get("spec", {})
	var blocked: Array[Vector2] = []     # spans along this wall that are open at this height
	for opening: Dictionary in (spec.get("windows", []) as Array):
		if str(opening.get("wall", "")) != face: continue
		var level: int = int(opening.get("floor", 0))
		var base: float = floor_y + (Kit.FLOOR_ABOVE_GROUND if level == 0 else Kit.FLOOR_ABOVE_GROUND + Kit.CEILING_HEIGHT + Kit.FLOOR_BUILD_UP)
		var sill: float = base + float(opening.get("sill", 0.0))
		var head: float = base + float(opening.get("head", 0.0))
		if y < sill - OPENING_CLEAR or y > head + OPENING_CLEAR: continue
		var half: float = float(opening.get("width", 0.0)) * 0.5 + OPENING_CLEAR
		var at: float = float(opening.get("at", 0.0))
		blocked.append(Vector2(at - half, at + half))
	if blocked.is_empty(): return 0.0
	var inside := false
	for span: Vector2 in blocked:
		if along > span.x and along < span.y: inside = true
	if not inside: return 0.0
	# The nearest edge of whatever it is inside, either way along the wall, taking the smaller
	# move — a bracket beside its window, not one dragged to the far end of the house.
	var best := INF
	for span: Vector2 in blocked:
		if along <= span.x or along >= span.y: continue
		for edge: float in [span.x, span.y]:
			var step: float = edge - along
			var landed: float = along + step
			var still := false
			for other: Vector2 in blocked:
				if landed > other.x and landed < other.y: still = true
			if still: continue
			if absf(step) < absf(best): best = step
	if is_inf(best) or absf(best) > OPENING_SLIDE_MAX: return NAN
	return best


func _drop_candidates() -> Array:
	if _map.has_meta("drop_candidates"): return _map.get_meta("drop_candidates")
	var kept: Array = []
	var boxes: Array = _map.data.get("boxes", [])
	for index: int in boxes.size():
		var box: Array = boxes[index]
		var high := float(box[4])
		if high < DROP_MIN_HIGH or high > DROP_MAX_HIGH: continue
		# The index travels with the box: it is how the real house is looked up.
		kept.append([index, box])
	_map.set_meta("drop_candidates", kept)
	return kept


## **The landing must be on the building that is really rendered, not on the box it replaced.**
##
## Codex caught the first version doing the latter: it took the raw blockout box's face and its
## top minus half a metre. For a plot the world has promoted to a real house that is wrong twice
## over — a two-floor house's upper wall is **set back** from the ground-floor footprint, and its
## eave is at the kit's own height, not at the proxy box's top. A cable tied to either would hang
## off thin air or vanish into the roof. `World.setup` runs before `_build_street_edges`, so the
## real plan is available here and there is no excuse for using the proxy.
##
## Where a plot has no successful plan the box IS what gets rendered, so the box is correct there
## — that case is kept and labelled rather than dropped, and every landing records which it used.
func _drop_landing(start: Vector3, boxes: Array) -> Array:
	var world_node: Node = _map.world if _map.has_method("get") else null
	var best := INF
	var found: Array = []
	for pair: Array in boxes:
		var index: int = pair[0]
		var box: Array = pair[1]
		var centre := Vector3(float(box[0]), 0.0, float(box[2]))
		var flat := Vector2(centre.x - start.x, centre.z - start.z).length()
		# Cheap reject before the frame maths: nothing whose middle is beyond reach plus its own
		# half-diagonal can have a face inside reach.
		if flat - Vector2(float(box[3]), float(box[5])).length() * 0.5 > DROP_REACH: continue

		var plan: Dictionary = {}
		if world_node != null and world_node.has_method("site"): plan = world_node.site(index)
		var native: bool = bool(plan.get("ok", false))
		# Declared out here because the eave-clearance test below needs the roof record too, and
		# scoping it inside the native branch is what made this file stop compiling once.
		var spec: Dictionary = plan.get("spec", {})
		# Per candidate, so the count reported is of cables actually built rather than of every
		# building considered: one pole weighs many, and a global counter mixed the two.
		var limited_here := false
		var opening_slid := false
		var local_face: Array = []
		var wall: Vector3
		var eaves: float
		var floor_y: float
		if native:
			# The house's own frame, footprint and eave. A plot's local origin is its corner, so
			# the footprint runs 0..size, and the upper floor is inset on every side.
			var frame: Transform3D = plan.frame
			var size: Vector2 = plan.size
			var floors: int = int(plan.get("floors", 1))
			# `spec["upper"]` is a Dictionary of per-side set-backs — front, back, left, right —
			# not one number. Treating it as a float threw "Nonexistent 'float' constructor" at
			# runtime, which is a better outcome than silently reading 0 would have been: a real
			# house is inset by different amounts on each side, so one figure could not be right
			# even where it parsed. The axes follow `Rules.fit_upper`: x runs left..size.x-right,
			# z runs front..size.y-back.
			floor_y = float(plan.get("origin_y", float(box[1])))
			# **The eave includes `roof.wall_extra`.** `Rules.EAVE_*` alone is the plate height;
			# HouseKit adds the roof's own wall extra on top, exactly as `Dress` does at its
			# `EAVE_ONE + c.roof.wall_extra`. Leaving it out put the bracket 0.5 + wall_extra
			# below the real eave rather than 0.5 — always low rather than through the roof, but
			# wrong, and wrong by an amount that varies per house. (Codex found it in the source.)
			var wall_extra: float = float((spec.get("roof", {}) as Dictionary).get("wall_extra", 0.0))
			eaves = floor_y + (Rules.EAVE_TWO if floors >= 2 else Rules.EAVE_ONE) + wall_extra - DROP_BELOW_EAVES
			# **Pick the height first, then the footprint it belongs to.** The old order chose the
			# upper rectangle for any two-floor house and only afterwards clamped the height below
			# the pole — so a landing forced down into [origin_y + 2.2, upper datum) was placed on
			# the inset upper wall while actually sitting against the ground floor, i.e. buried in
			# masonry that is further out. The kit changes footprint at its own upper-floor datum,
			# so that is the test. Nobody had demonstrated a house it bit on; it was still a hole.
			var upper_datum: float = floor_y + Kit.FLOOR_ABOVE_GROUND + Kit.CEILING_HEIGHT + Kit.FLOOR_BUILD_UP
			var y_here: float = minf(eaves, start.y - 0.3)
			var upper: Dictionary = (spec.get("upper", {}) as Dictionary) if floors >= 2 and y_here >= upper_datum else {}
			var left: float = float(upper.get("left", 0.0))
			var right: float = float(upper.get("right", 0.0))
			var front: float = float(upper.get("front", 0.0))
			var back: float = float(upper.get("back", 0.0))
			var local: Vector3 = frame.affine_inverse() * start
			var on_face := Vector3(
				clampf(local.x, left, maxf(size.x - right, left)),
				0.0,
				clampf(local.z, front, maxf(size.y - back, front)))
			wall = frame * on_face
			# Which wall the landing is on, and where along it, in the plot's own terms. The plot
			# runs 0..size.x in x and 0..size.y in z, and the dressing names the walls from that:
			# front at z 0, back at z size.y, left at x 0, right at x size.x. The clamped axis
			# with the larger correction is the wall being faced; at a corner that is the nearer
			# one, which is the one a cable would actually reach.
			var dx: float = local.x - on_face.x
			var dz: float = local.z - on_face.z
			if absf(dx) >= absf(dz):
				local_face = ["right" if dx > 0.0 else "left", on_face.z]
			else:
				local_face = ["back" if dz > 0.0 else "front", on_face.x]
		else:
			var turn := Basis(Vector3.UP, deg_to_rad(float(box[6])))
			var local: Vector3 = turn.inverse() * (start - centre)
			var on_face := Vector3(
				clampf(local.x, -float(box[3]) * 0.5, float(box[3]) * 0.5),
				0.0,
				clampf(local.z, -float(box[5]) * 0.5, float(box[5]) * 0.5))
			wall = centre + turn * on_face
			floor_y = float(box[1])
			eaves = floor_y + float(box[4]) - DROP_BELOW_EAVES

		var span := Vector2(wall.x - start.x, wall.z - start.z).length()
		if span > DROP_REACH or span >= best: continue
		# Never above where it leaves the pole, and never below head height on a wall.
		var y: float = minf(eaves, start.y - 0.3)
		# **And it must pass UNDER the eave, not through it.** The bracket sits below the eave on
		# the wall, but the roof overhangs that wall — so a straight line from a pole 10 m up to a
		# point beneath the overhang enters the roof from above and travels inside it to the wall.
		# Codex's roof-prism diagnostic found exactly that on 3 of 9 referrals (buildings 4352,
		# 4370 and 4493), with the last two segments intersecting the plate interior; the other
		# six were clear and only flagged by the broadphase box.
		#
		# The cable is required to be below the eave by `DROP_UNDER_EAVE` at the horizontal
		# distance where the overhang ends, and the landing is lowered until it is. Sag is
		# ignored here, which is the safe direction: sag only pulls the cable further down.
		if native and span > 0.01:
			var over: float = float((spec.get("roof", {}) as Dictionary).get("eave", 0.0))
			var out_of_roof: float = span - over
			if over > 0.0 and out_of_roof > 0.01:
				var limit: float = start.y + (eaves + DROP_BELOW_EAVES - DROP_UNDER_EAVE - start.y) * span / out_of_roof
				# Counted, because Codex's review says in terms not to move the six cables that
				# its broadphase flagged but its exact test cleared. The rule is geometric and
				# cannot lower a cable that already passes under the eave — `limit` is above the
				# landing in that case and `minf` leaves it alone — but "cannot" is reasoning and
				# a count is evidence, so the probe reports how many landings this actually moved.
				if limit < y - 0.0005: limited_here = true
				y = minf(y, limit)
		if y < floor_y + 2.2: continue
		# **And not on a window.** The landing was clamped into the footprint and asked nothing
		# about openings, so a bracket could be bolted to the middle of a pane — Codex's facade
		# check found exactly that on 4455, 4462 and 4449, all three reporting contact inside a
		# window opening. Nobody would have found it by looking: it depends on which house and
		# which wall. The landing slides along the wall to the nearest clear spot, and the
		# building is refused if that wall has no clear spot, the same way the eave rule refuses.
		if native and not local_face.is_empty():
			var moved: float = _slide_clear(plan, str(local_face[0]), float(local_face[1]), y, floor_y)
			if is_nan(moved): continue
			if absf(moved) > 0.0005:
				var run := Vector3(0.0, 0.0, 1.0) if str(local_face[0]) in ["left", "right"] else Vector3(1.0, 0.0, 0.0)
				wall += ((plan.frame as Transform3D).basis * run) * moved
				opening_slid = true
		# **Re-measure after the slide.** `span` was taken before `_slide_clear` moved the landing
		# along the wall, so for the six cables that slid it described a distance they no longer
		# had: the log reported a stale figure, the nearest-building comparison used it, and a
		# slide could push a landing past DROP_REACH with the reach test already behind it.
		# Codex found this reading the source and wrote the correction rather than applying it.
		var final_span := Vector2(wall.x - start.x, wall.z - start.z).length()
		if final_span > DROP_REACH or final_span >= best: continue
		best = final_span
		found = [Vector3(wall.x, y, wall.z), index, "house" if native else "box", final_span, limited_here, opening_slid]
	return found


## A round bar from one point up to another, its radius changing between them; `capped` closes
## its top.
func _tube(tool: SurfaceTool, low: Vector3, low_radius: float, high: Vector3, high_radius: float, sides: int, capped: bool) -> void:
	for i: int in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		_face(tool, low + d0 * low_radius, high + d1 * high_radius, high + d0 * high_radius)
		_face(tool, low + d0 * low_radius, low + d1 * low_radius, high + d1 * high_radius)
		if capped: _face(tool, high, high + d1 * high_radius, high + d0 * high_radius)


## A box about a middle point, given its three half-extents as vectors (x, y, z in turn, a
## right-handed set).
func _box(tool: SurfaceTool, middle: Vector3, x: Vector3, y: Vector3, z: Vector3) -> void:
	for axis: Array in [[x, y, z], [y, z, x], [z, x, y]]:
		for way: float in [1.0, -1.0]:
			var n: Vector3 = (axis[0] as Vector3) * way
			var u: Vector3 = axis[1]
			var v: Vector3 = (axis[2] as Vector3) * way
			_face(tool, middle + n - u - v, middle + n + u + v, middle + n + u - v)
			_face(tool, middle + n - u - v, middle + n - u + v, middle + n + u + v)


## A triangle given the same way round on both sides of the street (the pole is no mirror).
func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)


## Each side street this edge turns into, as the stretch of the street it takes up: from where
## the whole kerb units stop before it to where they start again after it. (A mouth with a
## corner at both ends; known once the edge is laid.)
func mouth_zones() -> Array[Vector2]:
	var zones: Array[Vector2] = []
	for a: Dictionary in corners:
		if float(a.dir) < 0.0: continue
		var best := {}
		for b: Dictionary in corners:
			if float(b.dir) > 0.0 or float(b.mouth) <= float(a.mouth): continue
			if best.is_empty() or float(b.mouth) < float(best.mouth): best = b
		if best.is_empty(): continue
		var between := false
		for run: Vector2 in runs:
			if run.x > float(a.from) - 0.01 and run.y < float(best.from) + 0.01: between = true
		if not between: zones.append(Vector2(float(a.from), float(best.from)))
	# A mouth with a corner on one side only (the other side of the lane has no footway to turn
	# onto): its other edge is the lane's own, from the map's line.
	for corner: Dictionary in corners:
		var from := float(corner.from)
		if float(corner.dir) > 0.0 and not zones.any(func(z: Vector2) -> bool: return is_equal_approx(z.x, from)):
			for crossing: Vector3 in _crossings:
				if is_equal_approx(crossing.x, float(corner.mouth)): zones.append(Vector2(from, crossing.y))
		if float(corner.dir) < 0.0 and not zones.any(func(z: Vector2) -> bool: return is_equal_approx(z.y, from)):
			for crossing: Vector3 in _crossings:
				if is_equal_approx(crossing.y, float(corner.mouth)): zones.append(Vector2(crossing.x, from))
	return zones


## The road's surface in the mouth of each side street: from the gutter line out past the
## footway's back, round the two corners' gutters. The same asphalt, with no line.
func _mouth_asphalt() -> void:
	var zones := mouth_zones()
	if zones.is_empty(): return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var near := half - GUTTER_WIDE
	var back := half + footway_wide
	for zone: Vector2 in zones:
		var a := {}
		var b := {}
		for corner: Dictionary in corners:
			if is_equal_approx(float(corner.from), zone.x) and float(corner.dir) > 0.0: a = corner
			if is_equal_approx(float(corner.from), zone.y) and float(corner.dir) < 0.0: b = corner
		if a.is_empty() and b.is_empty(): continue
		var pair: Array = []
		for corner: Dictionary in [a, b]:
			if not corner.is_empty(): pair.append(corner)
		# (Where the side street is built too, this surface stops at the footway's back, where
		# that street's own begins.)
		var far := back + MOUTH_DEEP
		for corner: Dictionary in pair: far = minf(far, back + float(corner.get("deep", MOUTH_DEEP)))
		# Fine steps round the curves, coarse ones across the open mouth.
		var cuts: Array[float] = []
		var s := zone.x
		while s < zone.y - 0.001:
			cuts.append(s)
			var fine := false
			for corner: Dictionary in pair:
				if absf(s - float(corner.mouth)) < CORNER_R + GUTTER_WIDE + 0.3: fine = true
			s += 0.06 if fine else 0.5
		cuts.append(zone.y)
		# And a cut exactly where each curve starts, where the side street's edge is, and where
		# the gutter of the corner's straight return ends, so no piece straddles one of them.
		for corner: Dictionary in pair:
			var dir: float = corner.dir
			var radius := minf(CORNER_R, absf(float(corner.mouth) - float(corner.from)))
			for mark: float in [float(corner.mouth) - dir * radius, float(corner.mouth), float(corner.mouth) + dir * GUTTER_WIDE]:
				if mark > zone.x + 0.001 and mark < zone.y - 0.001: cuts.append(mark)
			# And at the end of each cast piece of the curve's gutter.
			for k: int in range(1, CORNER_PIECES):
				var piece_end := float(corner.mouth) - dir * radius + dir * (radius + GUTTER_WIDE) * sin(PI * 0.5 * float(k) / float(CORNER_PIECES))
				if piece_end > zone.x + 0.001 and piece_end < zone.y - 0.001: cuts.append(piece_end)
		# And fine cuts across any nose that stands in this mouth, with exact ones at its bounds.
		for hole: Dictionary in mouth_holes:
			var ring := float(hole.radius) + GUTTER_WIDE
			var middle := float(hole.s)
			if middle < zone.x or middle > zone.y: continue
			# (The gutter round a nose is cast in straight pieces: a cut at each piece's end, so the
			# asphalt meets the concrete along the pieces' own outer edges, not along the circle.)
			var pieces := _nose_pieces(float(hole.radius))
			for k: int in pieces + 1:
				var mark := middle + float(hole.kerb) * ring * cos(PI * float(k) / float(pieces))
				if mark > zone.x + 0.001 and mark < zone.y - 0.001: cuts.append(mark)
			var bare := middle - float(hole.kerb) * float(hole.radius)
			if bare > zone.x + 0.001 and bare < zone.y - 0.001: cuts.append(bare)
		cuts.sort()
		for i: int in cuts.size() - 1:
			var s0 := cuts[i]
			var s1 := cuts[i + 1]
			if s1 - s0 < 0.0005: continue
			var hole0 := _hole_span(s0 + 0.0002)
			var hole1 := _hole_span(s1 - 0.0002)
			if hole0.x < INF and hole1.x < INF:
				# Round a nose: the asphalt up to its gutter, and again behind it where it ends.
				var top0 := minf(_mouth_reach(pair, s0 + 0.0002, far).x, hole0.x)
				var top1 := minf(_mouth_reach(pair, s1 - 0.0002, far).x, hole1.x)
				if top0 > near + 0.001 or top1 > near + 0.001:
					_road_shape(tool, [[s0, near], [s0, maxf(top0, near)], [s1, maxf(top1, near)], [s1, near]])
				if hole0.y < far - 0.001 and hole1.y < far - 0.001:
					_road_shape(tool, [[s0, hole0.y], [s0, far], [s1, far], [s1, hole1.y]])
				continue
			# How far out the asphalt reaches from the gutter line at each end of the piece
			# (taken just inside the piece, so a boundary belongs to one piece only).
			var reach0 := _mouth_reach(pair, s0 + 0.0002, far)
			var reach1 := _mouth_reach(pair, s1 - 0.0002, far)
			if reach0.x > near + 0.001 or reach1.x > near + 0.001:
				_road_shape(tool, [[s0, near], [s0, maxf(reach0.x, near)], [s1, maxf(reach1.x, near)], [s1, near]])
		# Behind each corner's straight return, between the side street's edge and the end of
		# the return's gutter: the strip from the footway's back outwards, laid between its
		# exact bounds.
		for corner: Dictionary in pair:
			var dir: float = corner.dir
			var edge := float(corner.mouth)
			var strip_from := minf(edge, edge + dir * GUTTER_WIDE)
			if far - back > 0.01: _road_shape(tool, [[strip_from, back], [strip_from, far], [strip_from + GUTTER_WIDE, far], [strip_from + GUTTER_WIDE, back]])
	tool.generate_normals()
	var mesh := tool.commit()
	if mesh == null or mesh.get_surface_count() == 0: return
	var no_line: ShaderMaterial = ASPHALT.duplicate()
	no_line.set_shader_parameter("edge_line_offset", 1000.0)
	var instance := MeshInstance3D.new()
	instance.name = "MouthAsphalt"
	instance.mesh = mesh
	instance.material_override = no_line
	add_child(instance)


## How many straight pieces the kerb round a nose of this radius is cast in.
func _nose_pieces(radius: float) -> int:
	return maxi(int(ceil(PI * radius / 0.36)), 4)


## Where a nose's gutter stops this edge's mouth asphalt at `s`: x = where the asphalt must end
## (metres out), y = where it may begin again behind the nose (INF if the nose's footway runs
## on behind). Both INF where no nose stands.
func _hole_span(s: float) -> Vector2:
	for hole: Dictionary in mouth_holes:
		var ring := float(hole.radius) + GUTTER_WIDE
		var offset := s - float(hole.s)
		if absf(offset) >= ring: continue
		# The gutter's outer edge is the straight pieces' own: between the ends of the piece
		# this place lies under.
		var pieces := _nose_pieces(float(hole.radius))
		var reach := 0.0
		for k: int in pieces:
			var a0 := PI * float(k) / float(pieces)
			var a1 := PI * float(k + 1) / float(pieces)
			var x0 := float(hole.kerb) * ring * cos(a0)
			var x1 := float(hole.kerb) * ring * cos(a1)
			if (offset - x0) * (offset - x1) <= 0.0 and not is_equal_approx(x0, x1):
				reach = lerpf(ring * sin(a0), ring * sin(a1), (offset - x0) / (x1 - x0))
				break
		# On the kerb's side of the middle, and under the footway, the nose runs on behind. Past
		# the footway's bare back the half circle's gutter ends square at the middle's line.
		var under := offset * float(hole.kerb) > -float(hole.radius) or bool(hole.get("closed", false))
		return Vector2(float(hole.out) - reach, INF if under else float(hole.out))
	return Vector2(INF, INF)


## At `s` in a side street's mouth: x = how far out the asphalt reaches from the gutter line
## before a corner's gutter stops it (`far` if nothing does); y = where it begins again behind
## a corner's straight return (`far` if it does not).
func _mouth_reach(pair: Array, s: float, far: float) -> Vector2:
	var reach := far
	var again := far
	var outer := CORNER_R + GUTTER_WIDE
	for corner: Dictionary in pair:
		var dir: float = corner.dir
		var radius := minf(CORNER_R, absf(float(corner.mouth) - float(corner.from)))
		var u := (s - (float(corner.mouth) - dir * radius)) * dir      # into the mouth from the curve's start
		var ring := radius + GUTTER_WIDE
		if u <= 0.0:
			reach = minf(reach, half - GUTTER_WIDE)
		elif u < ring:
			# The corner's gutter is cast in straight pieces: its outer edge at this place lies
			# between the ends of the piece it is under, not on the circle.
			var depth := 0.0
			for k: int in CORNER_PIECES:
				var a0 := PI * 0.5 * float(k) / float(CORNER_PIECES)
				var a1 := PI * 0.5 * float(k + 1) / float(CORNER_PIECES)
				if u >= ring * sin(a0) and u <= ring * sin(a1):
					depth = lerpf(ring * cos(a0), ring * cos(a1), (u - ring * sin(a0)) / (ring * sin(a1) - ring * sin(a0)))
					break
			reach = minf(reach, half + radius - depth)
			if u >= radius: again = minf(again, half + footway_wide)
	if reach >= far: again = far
	return Vector2(reach, again)


## A four-cornered piece of road surface from corners given as [metres along, metres out],
## in the order (s0, low), (s0, high), (s1, high), (s1, low).
func _road_shape(tool: SurfaceTool, corners_of: Array) -> void:
	var order := PackedInt32Array([0, 1, 2, 0, 2, 3]) if side < 0.0 else PackedInt32Array([0, 2, 1, 0, 3, 2])
	for index: int in order:
		var s: float = corners_of[index][0]
		var out: float = corners_of[index][1]
		tool.set_uv(Vector2(out, s))
		tool.add_vertex(at(s, out, ASPHALT_LIFT))


## The asphalt: a ribbon over the road's width that follows the ground, with the white line
## beside the gutter along each built stretch and none across a side street's mouth.
func _asphalt() -> void:
	var length := _lengths[_lengths.size() - 1]
	var own := length       # (the street's own length: an end corner's ribbon runs on past it)
	if ribbon_end >= 0.0: length = ribbon_end if fillet_end else minf(length, ribbon_end)
	var marks: Array[float] = [0.0, own]
	for run: Vector2 in runs: marks.append_array([run.x, run.y])
	for run: Vector2 in opposite_runs: marks.append_array([run.x, run.y])
	var zones := mouth_zones()
	for zone: Vector2 in zones: marks.append_array([zone.x, zone.y])
	for zone: Vector2 in opposite_zones: marks.append_array([zone.x, zone.y])
	marks.append(length)
	marks.sort()
	var lined := SurfaceTool.new()
	lined.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plain := SurfaceTool.new()
	plain.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any_plain := false
	for i: int in marks.size() - 1:
		# (Only over the street's own length: a run may reach past an end, towards an island's
		# nose in another street's mouth, where that street's surface lies.)
		var s0 := clampf(marks[i], 0.0, length)
		var s1 := clampf(marks[i + 1], 0.0, length)
		if s1 - s0 < 0.01: continue
		var middle := (s0 + s1) * 0.5
		var built := _in_gutter_run(middle, runs)
		var tool := lined if built else plain
		if not built: any_plain = true
		# Up to the gutter where there is one, to the road's edge where there is not.
		# (And to the gutter line across a side street's mouth: the mouth's own surface starts there.)
		var edge := (half - GUTTER_WIDE) if (built or _in_gutter_run(middle, zones)) else half
		var opposite := -half + GUTTER_WIDE if (_in_gutter_run(middle, opposite_runs) or _in_gutter_run(middle, opposite_zones)) else -half
		# (Past an end corner's start, out to the cross road's kerb line: between the two curves'
		# gutters, each side's own patch filling from its gutter round to the corner.)
		if fillet_end and middle > own:
			edge = half - GUTTER_WIDE
			opposite = -half + GUTTER_WIDE
		var strips: Array = [[opposite, -half * 0.5, 0.0, half * 0.5, edge]] if median <= 0.0 else [[opposite, -median], [median, edge]]
		var steps := maxi(int(ceil((s1 - s0) / 1.25)), 1)
		for step: int in steps:
			var a := lerpf(s0, s1, float(step) / float(steps))
			var b := lerpf(s0, s1, float(step + 1) / float(steps))
			for across: Array in strips:
				for column: int in across.size() - 1:
					_road_quad(tool, a, b, float(across[column]), float(across[column + 1]))
	var mesh := ArrayMesh.new()
	lined.generate_normals()
	lined.commit(mesh)
	var with_line: ShaderMaterial = ASPHALT.duplicate()
	with_line.set_shader_parameter("edge_line_offset", line_out if _edge_line else 1000.0)
	with_line.set_shader_parameter("line_width", LINE_WIDE)
	# Metres: corridor-centre magnitude (0 for a shared narrow lane), median half-width.
	# Both ribbon surfaces need it: shop-row crossing paint also covers the no-line surface.
	var wear_layout := Vector2(0.0 if half < 3.0 and median <= 0.0 else (line_out + median) * 0.5, median)
	with_line.set_shader_parameter("traffic_wear_layout", wear_layout)
	mesh.surface_set_material(0, with_line)
	if any_plain:
		plain.generate_normals()
		plain.commit(mesh)
		var no_line: ShaderMaterial = ASPHALT.duplicate()
		no_line.set_shader_parameter("edge_line_offset", 1000.0)
		no_line.set_shader_parameter("traffic_wear_layout", wear_layout)
		mesh.surface_set_material(1, no_line)
	var instance := MeshInstance3D.new()
	instance.name = "Asphalt"
	instance.mesh = mesh
	add_child(instance)


func _in_gutter_run(distance: float, stretches: Array[Vector2]) -> bool:
	for stretch: Vector2 in stretches:
		if distance >= stretch.x and distance <= stretch.y: return true
	return false


func _road_quad(tool: SurfaceTool, s0: float, s1: float, o0: float, o1: float) -> void:
	var corners: Array = [[s0, o0], [s0, o1], [s1, o1], [s1, o0]]
	var order := PackedInt32Array([0, 1, 2, 0, 2, 3]) if side < 0.0 else PackedInt32Array([0, 2, 1, 0, 3, 2])
	for index: int in order:
		var s: float = corners[index][0]
		var out: float = corners[index][1]
		tool.set_uv(Vector2(out, s))
		tool.add_vertex(at(s, out, ASPHALT_LIFT))


func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(a)
	if side < 0.0:
		tool.add_vertex(b)
		tool.add_vertex(c)
	else:
		tool.add_vertex(c)
		tool.add_vertex(b)
