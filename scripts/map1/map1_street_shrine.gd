extends RefCounted
## A roadside hokora on the one shrine plot a player can actually reach.
##
## **The map has been asking for these all along.** `map1_plan.json` sites 21 spaces of kind
## `street shrine` and 22 of kind `shrine`, and a grep of every builder in `scripts/map1` for those
## words returns nothing: the generator places them and nothing has ever built one. They have been
## labelled empty ground.
##
## **One, not twenty-one, and the reason is measured.** Only 2,181 m of the city's 35,028 m of road
## has real kerbs. Measuring every street-shrine plot against the 95 built street edges: ONE is
## within 40 m of finished street — (255.0, 518.7), 22 m off `homes lane z497 a` — and the other
## twenty are between 277 m and 1,028 m away, in parts of the city that are still painted ground.
## Building all 21 would be building 20 that nobody can walk to. Three asset-reuse pockets already
## failed this year for exactly that reason, and that was found after the work rather than before.
## When more road is finished, `SITES` grows; the builder does not change.
##
## **What a hokora actually is**, since this is authored geometry and the shapes need real causes:
## a miniature shrine with no interior, small enough to stand on a stone platform or tuck into a
## wall niche, built either as a small wooden cabinet with a miniature roof or as carved stone. A
## roadside one commonly honours Dōsojin, the kami who protects travellers — which is why they
## stand at lane mouths and boundaries rather than in the middle of things.
##
## **Scale, honestly sourced.** No reference gave hokora dimensions; the search for them failed in
## both English and Japanese. What the Japanese stone merchants do publish for carved stone pieces
## of this class is 370 x 170 x 780 mm and 330 x 200 x 660 mm (W x D x H). Those are ornaments
## rather than shrines, and they are used here only to fix the size class — a body about a third of
## a metre wide and two-thirds of a metre tall — not as a hokora specification.
##
## Every shape has a reason and none of it is decoration for its own sake:
##   * the plinth lifts the stone out of ground that is wet for much of the Japanese year;
##   * the roof oversails the body on all four sides so rain leaves the carving rather than runs
##     down its face;
##   * the opening faces the road, because it is there to be prayed at from the road;
##   * the flagstones are where a person stands to do that, so they are in front and no wider than
##     a person;
##   * the offering cup sits on the plinth in front of the opening, where someone reaching in would
##     put it down.
##
## No stripes, ribs, seams or slats anywhere: every face here is a real face of a real piece of
## stone.

const Shell := preload("res://scripts/interior_kit/shell_mesh.gd")
const Surfaces := preload("res://scripts/map1/map1_surfaces.gd")
const GROUP := "StreetShrines"

## Weathered granite, a darker base course, and the moss that grows on a north face.
const GRANITE := Color("#9a9790")
const GRANITE_DARK := Color("#7c7a74")
const MOSS := Color("#6d7358")

## The plots this builds on: the ones within reach of finished street. Measured 2026-11-18 against
## the 95 built edges in `map1_blockout.json`; see the header for why this is one entry and not 21.
const SITES: Array[Vector2] = [Vector2(255.0, 518.7)]
## How far from the plot's centre the shrine stands, toward the road. It sits at the plot edge
## facing the lane, not marooned in the middle of its own ground.
const TOWARD_ROAD := 4.2
## Beyond this there is no road worth facing and the plot is skipped rather than guessed at.
const ROAD_REACH := 60.0

const PLINTH := Vector3(0.62, 0.26, 0.48)
const BODY := Vector3(0.36, 0.52, 0.28)
## The recess the kami sits in: cut into the front face, not a painted-on rectangle.
const OPENING := Vector3(0.21, 0.30, 0.09)
const ROOF_OVERSAIL := 0.11
const ROOF_THICK := 0.07
const ROOF_RIDGE := 0.13
const CUP := Vector3(0.09, 0.06, 0.09)
## Where a person stands. Two slabs, because one person at a time prays at a roadside shrine.
const FLAG := Vector3(0.58, 0.05, 0.52)


## Builds the shrines. Returns a report; never throws.
static func install(map: Node3D) -> Dictionary:
	var report := {"built": 0, "skipped": [], "triangles": 0}
	if map == null or map.has_node(GROUP): return report
	var group := Node3D.new()
	group.name = GROUP
	map.add_child(group)
	# One builder, one surface, one material: all of this is stone. An empty second tool would
	# have committed an empty surface 0, which is the sort of thing that renders as nothing and
	# reads as a build failure.
	var stone := Shell.new()
	for site: Vector2 in SITES:
		var facing := _toward_road(map, site)
		if facing == Vector2.ZERO:
			(report.skipped as Array).append({"at": site, "why": "no road within %.0f m" % ROAD_REACH})
			continue
		_one(map, stone, site, facing)
		report.built += 1
	if int(report.built) == 0:
		group.queue_free()
		return report
	var mesh := ArrayMesh.new()
	stone.commit(mesh, Surfaces.of("weathered_stone"))
	var instance := MeshInstance3D.new()
	instance.name = "ShrineMesh"
	instance.mesh = mesh
	group.add_child(instance)
	report.triangles = mesh.get_faces().size() / 3
	return report


## The way to the nearest built street, as a unit vector, or zero where there is none in reach.
## A shrine that cannot find its road is not placed at all, rather than pointed at a guess.
static func _toward_road(map: Node3D, at: Vector2) -> Vector2:
	if not ("data" in map) or not (map.data is Dictionary): return Vector2.ZERO
	var edges: Array = (map.data as Dictionary).get("street_edges", [])
	var best := ROAD_REACH
	var found := Vector2.ZERO
	for edge: Dictionary in edges:
		var points: Array = edge.get("points", [])
		for i: int in points.size() - 1:
			var a: Array = points[i]
			var b: Array = points[i + 1]
			var pa := Vector2(float(a[0]), float(a[1]))
			var pb := Vector2(float(b[0]), float(b[1]))
			var span := pb - pa
			var along := 0.0 if span.length_squared() <= 0.0 else clampf((at - pa).dot(span) / span.length_squared(), 0.0, 1.0)
			var near := pa + span * along
			var gap := at.distance_to(near)
			if gap < best:
				best = gap
				found = (near - at).normalized()
	return found


## One shrine, standing at the plot edge nearest the road and facing it.
static func _one(map: Node3D, stone: Shell, site: Vector2, facing: Vector2) -> void:
	var at := site + facing * TOWARD_ROAD
	var ground: Vector3 = map.on_ground(at.x, at.y, 0.0)
	# Turned so its front looks down the facing direction.
	var turn := atan2(facing.x, facing.y)
	var frame := Transform3D(Basis(Vector3.UP, turn), ground)

	# The flagstones a person stands on, set into the ground in front.
	stone.box(frame, Vector3(0.0, FLAG.y * 0.5 - 0.02, FLAG.z * 0.5 + 0.34), FLAG, GRANITE_DARK)

	# The plinth: the shrine stands out of wet ground on its own stone.
	stone.box(frame, Vector3(0.0, PLINTH.y * 0.5, 0.0), PLINTH, GRANITE_DARK)
	var body_y := PLINTH.y + BODY.y * 0.5

	# The body, cut as four walls round an opening rather than a box with a rectangle drawn on it:
	# two jambs, a lintel above and a floor below, so the recess is a real hole with real depth.
	var jamb := (BODY.x - OPENING.x) * 0.5
	for side: float in [-1.0, 1.0]:
		stone.box(frame, Vector3(side * (BODY.x - jamb) * 0.5, body_y, 0.0), Vector3(jamb, BODY.y, BODY.z), GRANITE)
	var sill := 0.10
	var head := BODY.y - sill - OPENING.y
	stone.box(frame, Vector3(0.0, PLINTH.y + sill * 0.5, 0.0), Vector3(OPENING.x, sill, BODY.z), GRANITE)
	stone.box(frame, Vector3(0.0, PLINTH.y + BODY.y - head * 0.5, 0.0), Vector3(OPENING.x, head, BODY.z), GRANITE)
	# The back of the recess, set in from the front face by the opening's depth.
	var back := BODY.z - OPENING.z
	stone.box(frame, Vector3(0.0, PLINTH.y + sill + OPENING.y * 0.5, -(BODY.z - back) * 0.5),
		Vector3(OPENING.x, OPENING.y, back), GRANITE_DARK)

	# The roof: two pitches that oversail the body on every side, so rain leaves the stone instead
	# of running down the front of it. Ridge along the shrine's width, gable ends front and back.
	var eave := PLINTH.y + BODY.y
	var roof_w := BODY.x + ROOF_OVERSAIL * 2.0
	var roof_d := BODY.z + ROOF_OVERSAIL * 2.0
	stone.box(frame, Vector3(0.0, eave + ROOF_THICK * 0.5, 0.0), Vector3(roof_w, ROOF_THICK, roof_d), GRANITE)
	# The two slopes, as wedges from the eave line up to the ridge.
	var ridge_y := eave + ROOF_THICK + ROOF_RIDGE
	for side: float in [-1.0, 1.0]:
		var a := frame * Vector3(-roof_w * 0.5, eave + ROOF_THICK, side * roof_d * 0.5)
		var b := frame * Vector3(roof_w * 0.5, eave + ROOF_THICK, side * roof_d * 0.5)
		var c := frame * Vector3(roof_w * 0.5, ridge_y, 0.0)
		var d := frame * Vector3(-roof_w * 0.5, ridge_y, 0.0)
		var out := (frame.basis * Vector3(0.0, ROOF_RIDGE, side * roof_d * 0.5)).normalized()
		stone.quad(a, b, c, d, out, GRANITE)
	# The gable triangles that close the ends of those two slopes.
	for side: float in [-1.0, 1.0]:
		var e0 := frame * Vector3(side * roof_w * 0.5, eave + ROOF_THICK, -roof_d * 0.5)
		var e1 := frame * Vector3(side * roof_w * 0.5, eave + ROOF_THICK, roof_d * 0.5)
		var e2 := frame * Vector3(side * roof_w * 0.5, ridge_y, 0.0)
		stone.triangle(e0, e1, e2, (frame.basis * Vector3(side, 0.0, 0.0)).normalized(), GRANITE)

	# Moss on the lower back corner: the shaded side of a stone that has stood out for decades.
	# One small face, not a pattern sprayed over everything.
	stone.box(frame, Vector3(-BODY.x * 0.5 + 0.03, PLINTH.y + 0.05, -BODY.z * 0.5 - 0.005),
		Vector3(0.06, 0.10, 0.012), MOSS)

	# The offering cup, on the plinth in front of the opening where a hand would set it down.
	stone.box(frame, Vector3(0.0, PLINTH.y + CUP.y * 0.5, PLINTH.z * 0.5 - CUP.z * 0.6), CUP, GRANITE_DARK)


## Takes them out again. False where there were none.
static func uninstall(map: Node3D) -> bool:
	if map == null or not map.has_node(GROUP): return false
	map.get_node(GROUP).queue_free()
	return true
