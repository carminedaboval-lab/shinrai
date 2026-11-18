extends RefCounted
## The rear extract vent on the shop-row ramen shop, box 185. **Default off, one building.**
##
## A hood that ducts into a solid wall is a prop. If 185 is going to have a hot line, the extract
## has to leave the building somewhere, and the back of a small Japanese restaurant — a painted
## cowl over a sleeve, high on the wall, dripping down the render — is one of the most
## recognisable things about that elevation. So this is the hole and the ironmongery around it,
## and nothing else: no bench, no hob, no pots, no hood, no duct run. Those come after, and each
## of them is a separate argument.
##
## **Why it decorates the cached plan rather than the two build calls.** `map1_world.gd::site()`
## works a plan out once and keeps it; `_prepare()` builds LOOK from `plan.spec` and `_to_full()`
## builds FULL from the same `plan.spec`. Decorating at that one cached point means both
## representations are built from the identical dictionary **by construction** — there is no
## second call site to keep in step and nothing to drift. A feature added to the FULL path alone
## would not satisfy SAME_PICTURE, and one added to both separately is one edit away from not.
##
## **The aperture is cut by the shared kit, not by this file.** `spec["service_openings"]` is
## consumed in `HouseKit._build()`, which both paths enter, and the existing `Geometry.cut()` ->
## `_block()` -> `_solid()` chain removes the region from the shell geometry AND the FULL
## collision together. Codex's detached slab fixture put nine rays through this exact cut: all
## nine miss, the baseline wall centre hits, four surround controls hit in both representations.
##
## **The members are Codex's measured candidate, re-derived here rather than pasted.** It supplied
## eight wall-local boxes; this file carries them in that local frame and maps them into plot
## coordinates with the wall's own origin and basis, so the arithmetic is visible and can be
## checked against the AABB its own analysis predicts: plot 6.14..6.38 x 2.20..2.44 x 8.85..9.14.
## Pasting its plot numbers would have hidden a sign error until something looked wrong.
##
## **What this does NOT claim.** No ventilation performance, no discharge clearance, no structural
## adequacy, no rendered parity. The sleeve and cowl currently render on the house's one shared
## material at roughness 0.88, because the citywide material split is parked — so their intended
## finish, painted steel, is in the colour and not yet in the light. LOOK and FULL therefore match
## trivially, which is worth saying plainly rather than claiming as a parity result.

const Joinery := preload("res://scripts/midori_shop_joinery.gd")
## The original shop this fitout's rack comes from. Its `_plate` and `_cup` build the crockery, so
## the profiles live there and nowhere else.
const Yakitori := preload("res://scripts/midori_yakitori_layout.gd")

## `Joinery.material()` caches on a host's `materials` dictionary and is typed to `Node3D`, so a
## plain RefCounted will not do. One is made for the single house this fitout decorates and freed
## straight after; the ShaderMaterials it returns are resources and outlive it.
## `detail_ceramic` exactly as the original registers it: albedo and roughness, no texture, so
## these two values are the whole material and not an approximation of one.
static func _ceramic() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = "SouthStreet_" + CERAMIC
	material.albedo_color = CERAMIC_TINT
	material.roughness = CERAMIC_ROUGH
	return material


## One dish or one cup, built by the original producer on a throwaway host, and the mesh taken off
## it. Calling `Yakitori._plate` rather than copying its profile is the point: the shape stays in
## one place, so the rack cannot drift from the shop it came from.
static func _crockery_mesh(host: Node3D, plate: bool) -> Mesh:
	var made: int = host.get_child_count()
	if plate: Yakitori._plate(host, host, Vector3.ZERO)
	else: Yakitori._cup(host, host, Vector3.ZERO)
	if host.get_child_count() <= made:
		push_warning("ramen fitout: the original crockery producer emitted nothing")
		return null
	var node := host.get_child(made) as MeshInstance3D
	return node.mesh if node != null else null


class JoineryHost extends Node3D:
	var materials := {}

const GROUP_FLAG := "ramen_fitout"
## The one building this applies to. The generic kit knows nothing about it; the site lives here.
const BOX := 185
const TRADE := "ramen shop"

## **The cooking bench, and the one thing I promised not to do with it.**
##
## Codex's hot-station brief gives the bench body and top, and then says the line worth keeping:
## "A bench with pots alone must not be labelled a functional stove." So the hob here is not a
## rectangle sitting on a worktop. It is a raised frame with two **real recessed wells** cut
## through it — five plate pieces around the holes rather than one plate with squares drawn on,
## the same way the shrine's niche is four pieces round a void and not a dark rectangle painted
## on a box. The worktop forms the floor of each well, which is what you would actually see
## looking down into a two-position top, and a shallow element plate sits in each.
##
## Stainless, against the right exterior wall, with the native rear worktop left as cold prep.
## Measurements are Codex's: body centre (6.26, 0.59, 4.90) 0.56 x 0.88 x 1.40 standing on the
## 0.15 floor, top centre (6.26, 1.045, 4.90) 0.60 x 0.03 x 1.40, hob 0.54 x 1.20 and 0.025 proud.
## The two wells sit under the pot positions it measured, plot Z 4.55 and 5.20.
const BENCH_X := 6.26
const BENCH_Z := 4.90
const BENCH_BODY := Vector3(0.56, 0.88, 1.40)
const BENCH_BODY_Y := 0.59
const BENCH_TOP := Vector3(0.60, 0.03, 1.40)
const BENCH_TOP_Y := 1.045
## The hob frame: 0.54 x 1.20 in plan, from the worktop's top face up by this much.
const HOB_PLAN := Vector2(0.54, 1.20)
const HOB_RISE := 0.025
## A well per cooking position, square and open to the worktop below.
const WELL := 0.22
const WELL_Z: Array = [4.55, 5.20]
## The element in the bottom of each well.
const ELEMENT := Vector3(0.18, 0.006, 0.18)

const STEEL := Color("#a9adb0")
const STEEL_DARK := Color("#8b8f92")

## **The stockpots, from the original ramen shop's own recipe rather than invented.**
##
## `midori_near_city_ramen.gd` builds its pots as lathes from `pots := [.34, .3, ...]` with
## `r := pots[i] * .62` and `tall := .34 + .1 * (i % 2)` — which is where .2108 and .186 come
## from, and why the two differ in height. Its profile carries a lip a little proud of the body,
## and a disc of broth just under the rim. All three are kept: a stockpot with no broth in it is
## a saucepan, and the brown disc is most of what says this kitchen is working.
##
## Built as drums rather than a lathe because the spec's `drums` channel is what reaches both
## LOOK and FULL. That is an approximation of the original's turned profile and is said to be
## one; what it preserves is the round section, the radii, the heights and the tint.
##
## They sit ON the hob frame, not down in the wells: at 0.2228 and 0.198 lip radius they are far
## wider than a 0.22 well, so a pot bridges its ring exactly as a large pot does on a real range.
## That is also why Codex's interface arithmetic puts their tops at 1.445 and 1.545.
const POTS: Array = [
	{"z": 4.55, "radius": 0.2108, "tall": 0.34},
	{"z": 5.20, "radius": 0.186, "tall": 0.44},
]
## The original's lip stands this far proud of the body, and the broth sits this far below the rim.
const POT_LIP := 0.012
const POT_LIP_TALL := 0.02
const POT_BROTH_INSET := 0.02
const POT_BROTH_BELOW := 0.01
const POT_SIDES := 20
const BROTH := Color("#a87a3e")
## The original's own pot tint, not the bench's steel. Codex spotted the substitution; keeping
## the source tint costs nothing and the pots are not the same metal as the range.
const POT_STEEL := Color("#b6babc")

## **The folded hood, read out of `midori_yakitori_layout.gd:64-72` rather than invented.**
##
## That file builds it as a sheet-metal canopy with an open underside: one top, two folded sides,
## two ends and five grease baffles. It also builds an `ExtractDuctToCeiling` immediately after,
## and **that one is deliberately left behind** — along with the firebox, grate, skewers, chicken
## and wall rack, which belong to a charcoal grill and not to a ramen range. Taking the whole
## group because it is adjacent in one function is how a yakitori bar ends up inside a noodle
## shop.
##
## Members are carried in the Yakitori file's own coordinates and mapped here, so the arithmetic
## can be checked rather than trusted: its authored centre (x 2.225, z 5.375) goes to this bench
## at (6.26, 4.90), and everything rises 0.04 because that file's floor is 0.11 where 185's is
## 0.15. Working that mapping through its members reproduces Codex's envelope on all four bounds
## — X 5.9725..6.5475, Z 3.8775..5.9225, Y 2.25..2.4825 — which is the same independent-agreement
## check that caught the vent being 5.79 m out.
##
## The hood keeps its original 2.045 m length over a 1.40 m bench. That is not an oversight: a
## real extract canopy oversails the equipment it serves, or the steam leaves at the edges.
const HOOD_FROM := Vector3(2.225, 0.0, 5.375)      # the Yakitori file's own centre
const HOOD_LIFT := 0.04                            # its floor is 0.11, 185's is 0.15
const HOOD: Array = [
	{"id": "hood_top", "at": Vector3(2.225, 2.43, 5.375), "size": Vector3(0.575, 0.025, 2.02), "ink": false},
	{"id": "hood_side", "at": Vector3(1.95, 2.32, 5.375), "size": Vector3(0.025, 0.22, 2.02), "ink": false},
	{"id": "hood_side", "at": Vector3(2.50, 2.32, 5.375), "size": Vector3(0.025, 0.22, 2.02), "ink": false},
	{"id": "hood_end", "at": Vector3(2.225, 2.32, 4.365), "size": Vector3(0.575, 0.22, 0.025), "ink": false},
	{"id": "hood_end", "at": Vector3(2.225, 2.32, 6.385), "size": Vector3(0.575, 0.22, 0.025), "ink": false},
	{"id": "hood_baffle", "at": Vector3(2.25, 2.38, 4.70), "size": Vector3(0.50, 0.025, 0.23), "ink": true},
	{"id": "hood_baffle", "at": Vector3(2.25, 2.38, 5.05), "size": Vector3(0.50, 0.025, 0.23), "ink": true},
	{"id": "hood_baffle", "at": Vector3(2.25, 2.38, 5.40), "size": Vector3(0.50, 0.025, 0.23), "ink": true},
	{"id": "hood_baffle", "at": Vector3(2.25, 2.38, 5.75), "size": Vector3(0.50, 0.025, 0.23), "ink": true},
	{"id": "hood_baffle", "at": Vector3(2.25, 2.38, 6.10), "size": Vector3(0.50, 0.025, 0.23), "ink": true},
]
## The baffles are the original's `detail_ink`: grease-darkened where the sheet is not.
const HOOD_INK := Color("#5c5f61")

## **The duct, from the hood's rear port to the sleeve in the wall.** Codex's candidate.
##
## Its rear end panel comes off and three pieces replace it round a 204 mm port: two stiles and a
## top strip. No bottom rail, because the port starts at the hood's own lip and such a rail would
## have zero height.
##
## **One deliberate deviation, stated rather than smoothed over.** The candidate slopes its
## transition, dropping the centreline 32 mm over 300 mm. The spec channel this reaches both
## representations through carries axis-aligned boxes with a yaw, and a 6-degree pitch is not a
## yaw — so a faithful slope is not available here. This builds the drop as a STEP at the joint
## with a shoulder plate above and below, which is what a stepped duct reducer actually looks
## like, rather than pretending a box is a wedge. The candidate's own note that the sloping
## section would have 198.87 mm perpendicular clear rather than 200 is moot in a stepped version.
##
## **It butts the sleeve and never enters it.** 204 mm outer does not fit a 200 mm bore, so the
## run stops dead on the plane at Z 8.85 against the sleeve's indoor face. No flange, no seal, no
## insertion, and no claim of one.
const DUCT_OUTER_X := Vector2(6.158, 6.362)
const DUCT_INNER_X := Vector2(6.160, 6.360)
const DUCT_SHEET := 0.002
## Each run as [from_z, to_z, outer_y_low, outer_y_high].
## **A chamber instead of a step**, which is Codex's correction and the better answer.
##
## Stepping two 200 mm runs left their common section at 167 mm, and it rejected that pinch. The
## fix is not a sloped sweep — which my box channel cannot express anyway — but a short chamber
## tall enough to contain BOTH openings, with the full 200 mm clear at each port. Air entering at
## the hood's height leaves at the sleeve's height by dropping inside the chamber, and the
## narrowest section anywhere along that path is 200 mm, at the ports.
##
## It also changes what the lumen check means. The common-section measure was right for a straight
## prism and wrong here: a chamber's whole purpose is that the path is not straight. So the runs
## are checked individually and at their junctions, and the narrowest section along the way is
## reported — which is the number that was really being asked for all along.
const DUCT_RUNS: Array = [
	[5.88, 5.94, 2.250, 2.454],      # the neck, inside the hood, at the port's own height
	[5.94, 6.24, 2.218, 2.454],      # the chamber, tall enough for both openings
	[6.24, 8.85, 2.218, 2.422],      # the main run, at the sleeve's height, to the wall face
]
## The port pieces that replace the hood's removed rear end.
const DUCT_PORT: Array = [
	{"at": Vector3(6.06525, 2.36, 5.91), "size": Vector3(0.1855, 0.22, 0.025)},
	{"at": Vector3(6.45475, 2.36, 5.91), "size": Vector3(0.1855, 0.22, 0.025)},
	{"at": Vector3(6.26, 2.462, 5.91), "size": Vector3(0.204, 0.016, 0.025)},
]
## The hood end this replaces, identified by where it stands rather than by an index.
const DUCT_REPLACES_END_Z := 5.91

## **The wash and prep run: the original Yakitori cabinet, repaired, with its basin and tap.**
##
## The cabinet is twenty bevelled timber members and seven plain ones. The timber goes through
## the `appended` channel with its real `Joinery` geometry and materials — not through spec boxes,
## which would match every dimension in Codex's table and throw away the bevels, the grain UVs and
## the timber shader. In a 1.75 m cabinet a metre from the player, that is the difference between
## reuse and a convincing-looking lie about reuse.
##
## **The repair.** The original carries an `InteriorCabinetUnderTopBearer` slab straight across the
## bowl opening, so dropping a basin into the unmodified cabinet puts a plank through it. Codex
## established that and repaired it: the bearer comes out and four narrower supports go in, keeping
## the original 44 mm depth while leaving the bowl clear. This file carries the four and **not** the
## bearer, and the probe asserts the bearer's absence rather than trusting this paragraph.
##
## **Seeds are the original expressions, not tidied decimals.** Each member's grain comes from
## `(label + str(cabinet_local_position)).hash()`, so a position written as a rounded literal
## instead of the arithmetic that produced it would change the hash in its last bits and reseed the
## grain. The door positions are therefore still written `cx + .2535`.
const SINK_PLOT := Vector3(6.31, 0.04, 7.25)      # cabinet-local origin in plot space, yaw +PI/2
const SINK_HOST := Vector3(4.030, 0.040, 3.875)   # the candidate's own host frame into plot space
const DARKWOOD := "detail_darkwood"
const PALEWOOD := "detail_wood"
## **The original fixture's own two plain tints, read off the emitted export instead of guessed.**
##
## `detail_cream` is `#c5b591` at roughness .80 and `detail_metal` is `#404b44` at roughness .55,
## both from `midori_south_street_details.gd::_materials` and confirmed against the
## `source_albedo_rgba` of every member in Codex's export. I had written `#e6e0cf`, `#b9bdc0` and
## `#aeb3b6`: a near-white and two light stainless greys. That bleached the cabinet door panels and
## turned a dark green-grey painted metal into chrome — on the pulls, the basin, the prep top, the
## rims and the tap, which is every metal member the fixture has. The albedo is restorable here.
## The roughness is not, because these members ride the shared house material, and that waits on
## the parked citywide split.
##
## One metal constant, not two. The pulls and the basin steel are the same `detail_metal` in the
## original, and keeping two names for one colour is how they came to hold two wrong values.
const CREAM := Color("#c5b591")
const FIXTURE_METAL := Color("#404b44")

## The member this fitout must NOT carry: the original bearer, verified before removal.
const REMOVED_BEARER := {"at": Vector3(0, .978, 0), "size": Vector3(1.714, .044, .404)}


## The cabinet's timber members, cabinet-local, as [label, centre, size, material key].
static func cabinet_timber() -> Array:
	var out: Array = []
	out.append(["InteriorCabinetRecessedToeKick", Vector3(0, .145, .035), Vector3(1.65, .070, .370), DARKWOOD])
	for s: float in [-1.0, 1.0]:
		out.append(["InteriorCabinet18mmEnd", Vector3(s * .866, .590, 0), Vector3(.018, .820, .440), DARKWOOD])
	out.append(["InteriorCabinet18mmFloor", Vector3(0, .189, 0), Vector3(1.714, .018, .422), DARKWOOD])
	out.append(["InteriorCabinetThinRearPanel", Vector3(0, .590, .214), Vector3(1.714, .820, .012), DARKWOOD])
	# The four repairs that replace the bearer.
	out.append(["RepairedUnderTopFrontRail", Vector3(0, .978, -.211), Vector3(1.714, .044, .018), DARKWOOD])
	out.append(["RepairedUnderTopRearRail", Vector3(0, .978, .211), Vector3(1.714, .044, .018), DARKWOOD])
	out.append(["RepairedUnderTopPrepBridge", Vector3(.4595, .978, 0), Vector3(.795, .044, .404), DARKWOOD])
	out.append(["RepairedUnderTopEndBridge", Vector3(-.8145, .978, 0), Vector3(.085, .044, .404), DARKWOOD])
	for cx: float in [-.57, 0.0]:
		for d: float in [-.2535, .2535]:
			out.append(["InteriorCabinetDoorStile", Vector3(cx + d, .5725, -.211), Vector3(.060, .785, .018), PALEWOOD])
		for yy: float in [.210, .935]:
			out.append(["InteriorCabinetDoorRail", Vector3(cx, yy, -.211), Vector3(.447, .060, .018), PALEWOOD])
	for yy: float in [.315833333333, .5775, .839166666667]:
		out.append(["InteriorThreeDrawerFront", Vector3(.57, yy, -.210), Vector3(.567, .258666666667, .020), PALEWOOD])
	return out


## The seven plain members: two cream door panels and five metal pulls and mounts. These are
## ordinary boxes in the original too, so spec blocks reproduce their geometry exactly; only their
## own StandardMaterial3D values are lost to the shared house material, as everywhere else in this
## fitout while the citywide material split stays parked.
static func cabinet_plain() -> Array:
	var out: Array = []
	for cx: float in [-.57, 0.0]:
		out.append({"centre": Vector3(cx, .5725, -.201), "size": Vector3(.447, .665, .008), "colour": CREAM, "solid": true})
		out.append({"centre": Vector3(cx + .1596, .6325, -.224), "size": Vector3(.012, .100, .020), "colour": FIXTURE_METAL, "solid": false})
	for yy: float in [.315833333333, .5775, .839166666667]:
		out.append({"centre": Vector3(.57, yy, -.230), "size": Vector3(.120, .012, .020), "colour": FIXTURE_METAL, "solid": false})
	return out


## Cabinet-local to plot, applied once: yaw +PI/2 about the sink origin. `(x,y,z)` reaches
## `(6.31+z, .04+y, 7.25-x)`, which Codex derived from the source and this file reproduces.
static func cabinet_frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * 0.5), SINK_PLOT)


## **The wash run's steelwork, read off the recipe rather than inferred from a quotation.**
##
## The first version of this had five boxes and two of them in the wrong place — basin sides at
## 2.09/2.47 against the real 2.095/2.465, ends at 3.32/4.14 against 3.33/4.13 — because I built
## from the handful of lines a review document happened to quote instead of opening the recipe I
## already had. It also omitted the prep top and the two rim sides and ends entirely. A partial
## quotation reads like a complete list when you want it to be one.
##
## Nine boxes, in the candidate's own host frame, which reaches plot by pure translation because
## the whole fixture has no yaw of its own.
static func sink_metal() -> Array:
	var out: Array = []
	out.append({"centre": SINK_HOST + Vector3(2.28, 1.025, 2.86), "size": Vector3(.48, .04, .72)})
	for x: float in [2.065, 2.495]:
		out.append({"centre": SINK_HOST + Vector3(x, 1.025, 3.72), "size": Vector3(.05, .04, .94)})
	for z: float in [3.28, 4.19]:
		out.append({"centre": SINK_HOST + Vector3(2.28, 1.025, z), "size": Vector3(.38, .04, .06)})
	out.append({"centre": SINK_HOST + Vector3(2.28, .855, 3.73), "size": Vector3(.38, .018, .82)})
	for x: float in [2.095, 2.465]:
		out.append({"centre": SINK_HOST + Vector3(x, .94, 3.73), "size": Vector3(.018, .17, .82)})
	for z: float in [3.33, 4.13]:
		out.append({"centre": SINK_HOST + Vector3(2.28, .94, z), "size": Vector3(.38, .17, .018)})
	return out


## **The dish rack over the wash run.** A wash station with nowhere to put what you wash is a gap
## you notice without being able to say why, so this is the original Yakitori `PrepWallDishRack`
## from `midori_yakitori_layout.gd:73-81` recomposed once onto 185's right wall.
##
## One pure translation, no yaw and no scale, which Codex derived and this reproduces: the original
## recipe's `(x,y,z)` reaches plot `(x,y,z) + (4.05,.04,3.95)`. The `.04` is the floor difference,
## 185's .15 against the original's .11. The original `build` then shifts its rack parent X by
## −.24; that belongs to the old shop and is **not** applied here — it is provenance, not an offset.
##
## The right wall's inner face is at X 6.58 and carries no openings at all, so the shelves back onto
## solid wall. The back window is at Z 8.925, clear of the rack's 6.45..8.05.
const RACK_AT := Vector3(4.05, 0.04, 3.95)
## `detail_wood`'s own albedo. Its walnut texture is lost to the shared house material, as every
## other tint in this file is while the citywide split stays parked.
const RACK_WOOD := Color("#96714c")
const CERAMIC := "detail_ceramic"
## `detail_ceramic` as `midori_south_street_details.gd::_materials` registers it: no texture, so
## these two values are the whole material rather than a stand-in for one.
const CERAMIC_TINT := Color("#dfd5b9")
const CERAMIC_ROUGH := 0.38


## **The two shelves, which are not boxes.** I shipped them as blocks first, and Codex caught it:
## `Details._b` reaches the street's `_box`, and `Joinery.applies` returns true for every
## `detail_wood` member regardless of its label, so each shelf is a chamfered 44-triangle Joinery
## mesh with grain UVs and the timber shader — not the 12-triangle box I gave it. That is precisely
## the substitution the integration contract warned about for the cabinet, made again one file
## later: "plain ShellMesh boxes would match the bounding dimensions but discard the timber bevels,
## UVs and material response."
##
## So they ride the appended channel like the cabinet timber, and carry the original label and the
## original UNSHIFTED recipe position for the grain seed. Not the plot position: the seed is
## `(label + str(position)).hash()` as the original producer computed it, and a shelf reseeded by
## where it now stands would be a different plank.
static func rack_shelves() -> Array:
	var out: Array = []
	for y: float in [1.56, 1.95]:
		var local := Vector3(2.385, y, 3.30)
		out.append({"label": "WallRackShelf", "local": local, "centre": RACK_AT + local, "size": Vector3(.29, .025, 1.60)})
	return out


## The brackets: a wall plate and a support under each end of each shelf. Eight small members,
## none of them solid, on the same principle as the cabinet's five pulls.
static func rack_metal() -> Array:
	var out: Array = []
	for y: float in [1.56, 1.95]:
		for z: float in [2.60, 4.0]:
			out.append({"centre": RACK_AT + Vector3(2.52, y - .07, z), "size": Vector3(.02, .16, .035)})
			out.append({"centre": RACK_AT + Vector3(2.39, y - .025, z), "size": Vector3(.27, .025, .025)})
	return out


## Where the crockery sits: five dishes stacked 12 mm apart on the lower shelf, five cups spaced
## 160 mm on the upper. The SHAPES are not here — they are the original lathes, fetched from the
## original producer, for the same reason the cabinet timber is: a 16-segment profile with shared
## smooth tangents is not something the blocks channel can approximate, and copying the profile
## into this file would be correct exactly until somebody edited one of the two copies.
## **The stack pitch is 16 mm, not the original's 12.** Codex worked the dish profile out: the
## ceramic's maximum vertical thickness is 15.368 mm at radius 55 mm, so identical coaxial dishes
## at the original 12 mm pitch interpenetrate by up to 3.368 mm. That is an inherited defect of the
## recipe rather than anything this port introduced, and in the original shop it was presumably
## never looked at closely. Here the stack sits at eye level on an open rack over a wash station,
## and five dishes merged into each other is exactly the kind of thing that reads as made by a
## machine that never looked. 16 mm leaves 0.63 mm of separation.
##
## The geometry, the profile and the material are untouched; only the spacing moves, and it moves
## deliberately and on the record rather than being preserved as a flaw out of deference.
const DISH_PITCH := 0.016
static func rack_crockery() -> Array:
	var out: Array = []
	for i: int in 5:
		out.append(["plate", RACK_AT + Vector3(2.36, 1.573 + float(i) * DISH_PITCH, 2.75)])
		out.append(["cup", RACK_AT + Vector3(2.36, 1.963, 3.13 + float(i) * .16)])
	return out


## The cutting board: the one timber member outside the cabinet, and the one Codex told me twice
## not to omit before I omitted it. Host frame, so its seed uses the host position the original
## producer passed, not a cabinet-local one.
static func sink_timber_extra() -> Array:
	return [["CuttingBoard", Vector3(2.27, 1.057, 2.89), Vector3(.34, .025, .44), PALEWOOD]]


## The tap: an upright and a spout. The spout lies along -X, which is why the drums channel
## needed a basis — a drum runs along its frame's Y and nothing else could express it.
static func sink_tap() -> Array:
	var foot: Vector3 = SINK_HOST + Vector3(2.46, 1.045, 3.80)
	var bend: Vector3 = SINK_HOST + Vector3(2.46, 1.32, 3.80)
	var nose: Vector3 = SINK_HOST + Vector3(2.20, 1.32, 3.80)
	var upright := (bend.y - foot.y)
	var reach := (bend - nose).length()
	return [
		[Vector3(foot.x, foot.y + upright * 0.5, foot.z), .012, upright, 12, FIXTURE_METAL, true, true, -1.0, Basis.IDENTITY],
		[(bend + nose) * 0.5, .012, reach, 12, FIXTURE_METAL, true, true, -1.0, Basis(Vector3.FORWARD, PI * 0.5)],
	]


## Where the extract leaves: high on the back wall, right of the rear window and below the ceiling.
const OPENING := {
	"name": "ramen_extract_rear",
	"wall": "back", "floor": 0,
	"at": 6.26, "width": 0.24,
	"bottom_y": 2.20, "top_y": 2.44,
}
## Half the wall's own thickness; the back wall's midplane sits this far in from the plot face.
const WALL_HALF := 0.075
## Painted steel. The colour is the finish; the light response waits on the parked material split.
const VENT_PAINT := Color("#8e908c")

## Codex's eight members, in ITS local frame: x along the wall, y up, **z indoors and negative z
## outdoors**, origin at the rough aperture's centre on the wall midplane. Four sleeve pieces
## border the 0.20 clear bore through the 0.15 wall; the cowl is top, two sides and a front, with
## **no bottom panel** — that is deliberate, and it is how a wall vent sheds rain and discharges
## downward. Anyone later "completing" the cowl with a fifth face closes the outlet.
##
## The 0.24 rough / 0.02 border / 0.20 clear / 0.15 wall figures are the agreed interface. The
## 0.14 projection and 0.002 sheet thickness are its authored proposals, taken here under this
## file's ownership rather than treated as settled.
const MEMBERS: Array = [
	{"id": "sleeve_left",  "at": Vector3(-0.11, 0.0, 0.0),      "size": Vector3(0.02, 0.24, 0.15)},
	{"id": "sleeve_right", "at": Vector3(0.11, 0.0, 0.0),       "size": Vector3(0.02, 0.24, 0.15)},
	{"id": "sleeve_top",   "at": Vector3(0.0, 0.11, 0.0),       "size": Vector3(0.20, 0.02, 0.15)},
	{"id": "sleeve_floor", "at": Vector3(0.0, -0.11, 0.0),      "size": Vector3(0.20, 0.02, 0.15)},
	{"id": "cowl_top",     "at": Vector3(0.0, 0.119, -0.145),   "size": Vector3(0.24, 0.002, 0.14)},
	{"id": "cowl_left",    "at": Vector3(-0.119, -0.001, -0.145), "size": Vector3(0.002, 0.238, 0.14)},
	{"id": "cowl_right",   "at": Vector3(0.119, -0.001, -0.145),  "size": Vector3(0.002, 0.238, 0.14)},
	{"id": "cowl_front",   "at": Vector3(0.0, -0.001, -0.214),  "size": Vector3(0.236, 0.238, 0.002)},
]


## True where this plan is the one building this fitout is for.
static func applies(world: Node, index: int, plan: Dictionary) -> bool:
	if index != BOX or not bool(plan.get("ok", false)): return false
	if plan.get("spec", {}).is_empty(): return false
	# The trade is checked as well as the box number, so that a regenerated map which moved the
	# ramen shop elsewhere refuses rather than venting whatever now stands at 185.
	var business: Dictionary = (world.businesses as Dictionary).get(index, {})
	return str(business.get("what", "")) == TRADE


## Returns the plan with the vent added, leaving the one it was given untouched.
##
## The spec and its `blocks` are copied before anything is appended, so a caller still holding the
## original sees what `HouseRules` produced.
static func decorate(world: Node, index: int, plan: Dictionary) -> Dictionary:
	if not applies(world, index, plan): return plan
	var spec: Dictionary = (plan.spec as Dictionary).duplicate()
	var size: Vector2 = spec.get("size", Vector2.ZERO)
	if size.x <= 0.0 or size.y <= 0.0: return plan

	spec["service_openings"] = [OPENING.duplicate()]

	# The back wall's own frame, derived from the plot rather than written down: its midplane sits
	# half a wall thickness in from the plot's back face, its along axis runs back toward x = 0,
	# and its indoor normal points to -z in plot terms. That is the basis diag(-1, 1, -1) with the
	# origin at (width, 0, depth - WALL_HALF), and it reproduces the aperture centre the brief
	# gives for this site: (6.26, 2.32, 8.925).
	var origin := Vector3(size.x, 0.0, size.y - WALL_HALF)
	# **`at` is a plot X, not an along-wall distance.** HouseKit converts it with `_along()`, and
	# this has to do the same or it subtracts twice: taking 6.26 as already-along put the whole
	# fitting at plot X 0.35..0.59 instead of 6.14..6.38 — 5.79 m away, a cowl in the dining room,
	# and with a perfectly tidy box count. Caught by checking against Codex's independently
	# derived AABB rather than against this file's own arithmetic.
	var along := origin.x - float(OPENING.at)
	var middle_y := (float(OPENING.bottom_y) + float(OPENING.top_y)) * 0.5

	var blocks: Array = (spec.get("blocks", []) as Array).duplicate()
	for member: Dictionary in MEMBERS:
		var local: Vector3 = member.at
		var size3: Vector3 = member.size
		# local -> plot: x along the wall runs back from the far corner, z indoors runs back from
		# the midplane. A reflection on both, so the box sizes carry over unchanged per axis.
		var centre := Vector3(
			origin.x - (along + local.x),
			middle_y + local.y,
			origin.z - local.z)
		# **Solid, and that is a decision rather than a default.** The first version made every
		# member visual-only, reasoning that at 2.2 m the cowl is above a player's capsule (radius
		# 0.36, top near 1.78 m) so nothing could ever touch it. That is true of walking into it
		# and irrelevant to the game this is: Shinrai is a shooter, and a steel cowl that bullets
		# pass through is wrong in the one way a player will actually find. The collider costs
		# eight box shapes on one FULL house.
		#
		# Solidity does not close the bore: every sleeve member stops ON the 0.20 boundary rather
		# than inside it (the left jamb spans -0.12..-0.10 against a bore starting at -0.10), and
		# the cowl is a shell with no bottom. The probe asserts that as a volume test rather than
		# trusting this paragraph.
		blocks.append([centre, size3, VENT_PAINT, true, 0.0])
	for piece: Dictionary in bench_boxes():
		blocks.append([piece.centre, piece.size, piece.colour, true, 0.0])
	for piece: Dictionary in hood_boxes():
		blocks.append([piece.centre, piece.size, piece.colour, true, 0.0])
	for piece: Dictionary in duct_boxes():
		blocks.append([piece.centre, piece.size, STEEL, true, 0.0])
	# The cabinet's plain members ride the blocks path, carried into plot space by the same
	# cabinet frame so they stay with the timber they belong to.
	var cabinet := cabinet_frame()
	for piece: Dictionary in cabinet_plain():
		# Position through the cabinet frame, size left alone, and the cabinet's own yaw handed to
		# the blocks channel — which already carries one. Swapping the X and Z extents by hand
		# instead would reach the same box and lose the reason it is turned.
		blocks.append([cabinet * (piece.centre as Vector3), piece.size, piece.colour, bool(piece.solid), PI * 0.5])
	for piece: Dictionary in sink_metal():
		blocks.append([piece.centre, piece.size, FIXTURE_METAL, true, 0.0])
	# The rack's shelves are real timber and reach the appended channel below, not this one. Its
	# eight small brackets are ordinary boxes and are not solid, like the cabinet's five pulls.
	for piece: Dictionary in rack_metal():
		blocks.append([piece.centre, piece.size, FIXTURE_METAL, false, 0.0])
	spec["blocks"] = blocks

	# The pots go on the spec's own `drums` channel, which `HouseKit` renders into both
	# representations exactly as it does the boxes. Copied before appending for the same reason.
	var drums: Array = (spec.get("drums", []) as Array).duplicate()
	drums.append_array(pot_drums())
	drums.append_array(sink_tap())
	spec["drums"] = drums

	# **The cabinet's timber, with its real geometry and materials.** One host for the two
	# material keys, freed as soon as they are in hand: the ShaderMaterials are resources and do
	# not need it afterwards. Each member's grain seed is the original label and the original
	# CABINET-LOCAL position, never the plot position, or every member in the city would reseed
	# the moment the fitout moved.
	var host := JoineryHost.new()
	var frame := cabinet_frame()
	var appended: Array = (spec.get("appended", []) as Array).duplicate()
	for member: Array in cabinet_timber():
		var label := str(member[0])
		var at: Vector3 = member[1]
		var member_size: Vector3 = member[2]
		var source: Mesh = Joinery.member_source(member_size, (label + str(at)).hash())
		if source == null: continue
		# The fourth entry is this member's collision box. All twenty cabinet members get one: the
		# carcass and the four repairs are what you lean on, and the framed doors and drawer fronts
		# are what stops you walking through the front. The board below deliberately gets none.
		appended.append([source, frame * Transform3D(Basis.IDENTITY, at), Joinery.material(host, str(member[3])), member_size])
	# The cutting board stands on the prep top rather than in the cabinet, so it rides the host
	# frame — a pure translation — and its seed uses the host position the original passed.
	for member: Array in sink_timber_extra():
		var label := str(member[0])
		var at: Vector3 = member[1]
		var board_size: Vector3 = member[2]
		var source: Mesh = Joinery.member_source(board_size, (label + str(at)).hash())
		if source == null: continue
		appended.append([source, Transform3D(Basis.IDENTITY, SINK_HOST + at), Joinery.material(host, str(member[3]))])

	# The rack's two shelves, the same way and for the same reason as the cabinet's members. They
	# carry a collision size because a shelf at 1.5875 is below standing height and walking through
	# one is the defect the fingerpost had; the brackets and the crockery carry none.
	for shelf: Dictionary in rack_shelves():
		var shelf_source: Mesh = Joinery.member_source(shelf.size, (str(shelf.label) + str(shelf.local)).hash())
		if shelf_source == null: continue
		appended.append([shelf_source, Transform3D(Basis.IDENTITY, shelf.centre), Joinery.material(host, PALEWOOD), shelf.size])

	# **The crockery, built by the original producer rather than described again here.** One host
	# carrying the one ceramic material, and the original `_plate` and `_cup` called once each for
	# their mesh — five dishes and five cups share two meshes, since `append_from` copies the
	# geometry per record anyway. No collision: a sake cup is a prop, not something you lean on.
	var china := JoineryHost.new()
	china.materials[CERAMIC] = _ceramic()
	var plate_mesh: Mesh = _crockery_mesh(china, true)
	var cup_mesh: Mesh = _crockery_mesh(china, false)
	var ceramic: Material = china.materials[CERAMIC]
	for item: Array in rack_crockery():
		var source: Mesh = plate_mesh if str(item[0]) == "plate" else cup_mesh
		if source == null: continue
		appended.append([source, Transform3D(Basis.IDENTITY, item[1] as Vector3), ceramic])

	spec["appended"] = appended
	host.free()
	china.free()

	var out: Dictionary = plan.duplicate()
	out["spec"] = spec
	return out


## The bench, its worktop, the hob frame cut round two real wells, and the two elements — every
## piece in plot space, so a check can measure them instead of trusting this.
##
## The hob is built as the plate MINUS the wells: a strip each side of them, and three cross
## pieces before, between and after. Where a well would be, nothing is emitted, so the worktop
## below is what you see. That is the difference between a hob and a picture of one, and it is
## the reason this is five pieces and not one.
static func bench_boxes() -> Array:
	var out: Array = []
	out.append({"id": "bench_body", "centre": Vector3(BENCH_X, BENCH_BODY_Y, BENCH_Z), "size": BENCH_BODY, "colour": STEEL_DARK})
	out.append({"id": "bench_top", "centre": Vector3(BENCH_X, BENCH_TOP_Y, BENCH_Z), "size": BENCH_TOP, "colour": STEEL})

	var top_face := BENCH_TOP_Y + BENCH_TOP.y * 0.5          # the worktop's upper surface
	var hob_y := top_face + HOB_RISE * 0.5
	var half_x := HOB_PLAN.x * 0.5
	var well_half := WELL * 0.5
	# The two strips left and right of the wells, running the hob's whole length.
	var side := (HOB_PLAN.x - WELL) * 0.5
	for way: float in [-1.0, 1.0]:
		out.append({
			"id": "hob_side", "colour": STEEL,
			"centre": Vector3(BENCH_X + way * (half_x - side * 0.5), hob_y, BENCH_Z),
			"size": Vector3(side, HOB_RISE, HOB_PLAN.y)})
	# And the cross pieces: before the first well, between the two, after the second. Each is
	# worked out from the well edges rather than written down, so moving a well moves its frame.
	var front := BENCH_Z - HOB_PLAN.y * 0.5
	var back := BENCH_Z + HOB_PLAN.y * 0.5
	var edges: Array = [front, float(WELL_Z[0]) - well_half, float(WELL_Z[0]) + well_half,
		float(WELL_Z[1]) - well_half, float(WELL_Z[1]) + well_half, back]
	for pair: int in [0, 2, 4]:
		var from := float(edges[pair])
		var to := float(edges[pair + 1])
		if to - from <= 0.001: continue
		out.append({
			"id": "hob_cross", "colour": STEEL,
			"centre": Vector3(BENCH_X, hob_y, (from + to) * 0.5),
			"size": Vector3(WELL, HOB_RISE, to - from)})
	# The element lying in the bottom of each well, on the worktop.
	for at_z: float in WELL_Z:
		out.append({
			"id": "hob_element", "colour": STEEL_DARK,
			"centre": Vector3(BENCH_X, top_face + ELEMENT.y * 0.5, at_z),
			"size": ELEMENT})
	return out


## The hood's members in plot space, mapped from the Yakitori file's own coordinates.
static func hood_boxes(drop_rear_end: bool = true) -> Array:
	var out: Array = []
	for member: Dictionary in HOOD:
		var at: Vector3 = member.at
		# The rear end comes off where the duct's port replaces it. Identified by where it ends up
		# standing rather than by its index, so reordering the member list above cannot silently
		# remove the wrong panel and leave the hood open at the front instead.
		var plot_z := at.z - HOOD_FROM.z + BENCH_Z
		if drop_rear_end and str(member.id) == "hood_end" and absf(plot_z - DUCT_REPLACES_END_Z) < 0.001:
			continue
		out.append({
			"id": str(member.id),
			"centre": Vector3(at.x - HOOD_FROM.x + BENCH_X, at.y + HOOD_LIFT, at.z - HOOD_FROM.z + BENCH_Z),
			"size": member.size as Vector3,
			"colour": HOOD_INK if bool(member.ink) else STEEL})
	return out


## The duct: four walls per run, a shoulder plate where the run steps down, and the three port
## pieces. Walls only — never a solid tube, which would close the lumen it exists to carry.
static func duct_boxes() -> Array:
	var out: Array = []
	var inner_mid := (DUCT_INNER_X.x + DUCT_INNER_X.y) * 0.5
	var outer_mid := (DUCT_OUTER_X.x + DUCT_OUTER_X.y) * 0.5
	for run: Array in DUCT_RUNS:
		var z0 := float(run[0])
		var z1 := float(run[1])
		var y0 := float(run[2])
		var y1 := float(run[3])
		var mid_z := (z0 + z1) * 0.5
		var long := z1 - z0
		# Left and right, full outer height.
		for side: float in [DUCT_OUTER_X.x + DUCT_SHEET * 0.5, DUCT_OUTER_X.y - DUCT_SHEET * 0.5]:
			out.append({"id": "duct_side", "centre": Vector3(side, (y0 + y1) * 0.5, mid_z),
				"size": Vector3(DUCT_SHEET, y1 - y0, long)})
		# Top and bottom, between the inner edges so they meet the sides rather than overlap them.
		for level: float in [y0 + DUCT_SHEET * 0.5, y1 - DUCT_SHEET * 0.5]:
			out.append({"id": "duct_face", "centre": Vector3(inner_mid, level, mid_z),
				"size": Vector3(DUCT_INNER_X.y - DUCT_INNER_X.x, DUCT_SHEET, long)})
	# At every junction, a shoulder closes whatever offset the two runs leave — top, bottom, or
	# neither. With the chamber the neck's top aligns and its floor steps down, then the chamber's
	# floor aligns and its ceiling steps down; a hardcoded pair of shoulders written for the old
	# two-run step would have closed the wrong edges and left the duct open to the room.
	for i: int in DUCT_RUNS.size() - 1:
		var here: Array = DUCT_RUNS[i]
		var next: Array = DUCT_RUNS[i + 1]
		var joint := float(here[1])
		for pair: Array in [[float(here[3]), float(next[3])], [float(here[2]), float(next[2])]]:
			var low := minf(float(pair[0]), float(pair[1]))
			var high := maxf(float(pair[0]), float(pair[1]))
			if high - low <= 0.0001: continue
			out.append({"id": "duct_shoulder", "centre": Vector3(outer_mid, (low + high) * 0.5, joint + DUCT_SHEET * 0.5),
				"size": Vector3(DUCT_OUTER_X.y - DUCT_OUTER_X.x, high - low, DUCT_SHEET)})
	for piece: Dictionary in DUCT_PORT:
		out.append({"id": "duct_port", "centre": piece.at as Vector3, "size": piece.size as Vector3})
	return out


## The duct's lumen: the air path that must stay clear from the hood to the wall. Nothing the
## fitout emits may be inside it, or the duct is a solid bar with a tidy outline.
## **The COMMON section**, which is what a continuous path actually means here.
##
## Each run has its own 200 mm clear height, but they sit 32 mm apart, so the air path running
## the whole way is their overlap — and that is the volume nothing may intrude on. Stepping
## instead of sloping costs exactly that 32 mm: the continuous clear height is 168 mm where
## Codex's sloped candidate keeps about 199 mm. That is the price of the deviation and it is
## stated rather than buried in a lumen defined per-run, which would have let the shoulder plates
## sit "outside" a lumen they genuinely reduce.
static func duct_lumen() -> Array:
	var out: Array = []
	var margin := 0.0005
	# **Each run's interior, held clear of the junction planes.** A shoulder sits exactly in the
	# plane where one run hands to the next — it IS the step in the floor or ceiling — so a lumen
	# running to a run's very end contains it and reports the duct blocked by its own wall. The
	# first version of this did precisely that, which is the same badly-chosen-volume mistake as
	# the common-section lumen it replaced, caught one run later. The junction openings are not
	# left untested: `duct_narrowest()` measures what is open across each one.
	var ends := DUCT_SHEET + margin
	for run: Array in DUCT_RUNS:
		var low := float(run[2]) + DUCT_SHEET
		var high := float(run[3]) - DUCT_SHEET
		out.append(AABB(
			Vector3(DUCT_INNER_X.x + margin, low + margin, float(run[0]) + ends),
			Vector3(DUCT_INNER_X.y - DUCT_INNER_X.x - margin * 2.0, high - low - margin * 2.0,
				float(run[1]) - float(run[0]) - ends * 2.0)))
	return out


## The narrowest clear height anywhere along the path: inside each run, and across each junction
## where one run hands over to the next. **This is the number the 167 mm pinch was really about.**
## A straight prism's common section was the right measure while the duct was straight; with a
## chamber in it, the limit is whichever port or run is tightest.
static func duct_narrowest() -> float:
	var least := INF
	for run: Array in DUCT_RUNS:
		least = minf(least, float(run[3]) - float(run[2]) - DUCT_SHEET * 2.0)
	for i: int in DUCT_RUNS.size() - 1:
		var here: Array = DUCT_RUNS[i]
		var next: Array = DUCT_RUNS[i + 1]
		# What is open across the joint: the overlap of the two clear sections.
		var shared := minf(float(here[3]), float(next[3])) - maxf(float(here[2]), float(next[2])) - DUCT_SHEET * 2.0
		least = minf(least, shared)
	return least


## The duct tube alone, without the port pieces that replace the hood's end panel. The port is as
## wide as the panel it replaces; the tube is 204 mm. Comparing the two against one envelope was
## a mistake of mine that read as a geometry fault.
static func duct_tube_boxes() -> Array:
	var out: Array = []
	for piece: Dictionary in duct_boxes():
		if str(piece.id) != "duct_port": out.append(piece)
	return out


## The volume under the hood that must stay open, because the underside of an extract canopy is
## how it works. A later edit closing it with a panel would look like a tidier box and would make
## the hood a lid.
static func hood_underside() -> AABB:
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for piece: Dictionary in hood_boxes():
		if str(piece.id) == "hood_baffle": continue       # baffles hang inside it by design
		var half: Vector3 = (piece.size as Vector3) * 0.5
		var at: Vector3 = piece.centre
		low = Vector3(minf(low.x, at.x - half.x), minf(low.y, at.y - half.y), minf(low.z, at.z - half.z))
		high = Vector3(maxf(high.x, at.x + half.x), maxf(high.y, at.y + half.y), maxf(high.z, at.z + half.z))
	# A slab across the open mouth: inside the sides and ends, below the baffles.
	var margin := 0.03
	return AABB(Vector3(low.x + margin, low.y + 0.002, low.z + margin),
		Vector3(high.x - low.x - margin * 2.0, 0.05, high.z - low.z - margin * 2.0))


## The pots, as `[centre, radius, height, sides, colour]` records for the spec's `drums` channel.
## Each is a body, the lip standing proud of it, and the broth under the rim.
static func pot_drums() -> Array:
	var stand := BENCH_TOP_Y + BENCH_TOP.y * 0.5 + HOB_RISE      # the hob frame's upper face
	var out: Array = []
	for pot: Dictionary in POTS:
		var radius := float(pot.radius)
		var tall := float(pot.tall)
		var at_z := float(pot.z)
		# **The original's profile, turned rather than stacked.** Its lathe runs
		#   (r-.01, 0), (r, .02), (r, tall), (r+.012, tall+.01), (r-.02, tall+.02)
		# so the foot tapers out, the body rises straight, and the rim rolls OUT and then back
		# IN. Two earlier versions got this wrong in different ways: first a capped cylinder that
		# sealed the broth under a lid, then an open cylinder whose wider lip floated above the
		# body with a bare 12 mm gap where metal should be — which Codex's rays went straight
		# through. A profile is a chain, and every segment has to start where the last one ended.
		var steps: Array = [
			[0.0, 0.02, radius - 0.01, radius],                                 # the foot, tapering out
			[0.02, tall, radius, radius],                                       # the body
			[tall, tall + 0.01, radius, radius + POT_LIP],                      # the rim rolling out
			[tall + 0.01, tall + 0.02, radius + POT_LIP, radius - POT_BROTH_INSET],  # and back in
		]
		for i: int in steps.size():
			var step: Array = steps[i]
			var from_y := float(step[0])
			var to_y := float(step[1])
			# Only the foot is closed underneath: a pot has a bottom, even though it never shows.
			out.append([Vector3(BENCH_X, stand + (from_y + to_y) * 0.5, at_z), float(step[2]), to_y - from_y,
				POT_SIDES, POT_STEEL, false, i == 0, float(step[3])])
		out.append([Vector3(BENCH_X, stand + tall - POT_BROTH_BELOW, at_z), radius - POT_BROTH_INSET, 0.004, POT_SIDES, BROTH, true, true])
	return out


## The pot profile as a chain of [bottom_y, top_y, bottom_radius, top_radius] in pot-local terms,
## so a check can walk it and assert that each segment begins where the last one ended. A floating
## ring reads as a lip from one angle and as a hole from every other.
static func pot_profile(pot: Dictionary) -> Array:
	var radius := float(pot.radius)
	var tall := float(pot.tall)
	return [
		[0.0, 0.02, radius - 0.01, radius],
		[0.02, tall, radius, radius],
		[tall, tall + 0.01, radius, radius + POT_LIP],
		[tall + 0.01, tall + 0.02, radius + POT_LIP, radius - POT_BROTH_INSET],
	]


## The two wells as empty volumes. Nothing the bench emits may be inside one, or the hob has
## become a plate with squares drawn on it.
static func well_volumes() -> Array:
	var top_face := BENCH_TOP_Y + BENCH_TOP.y * 0.5
	var out: Array = []
	for at_z: float in WELL_Z:
		# From just above the element to just above the hob frame.
		out.append(AABB(
			Vector3(BENCH_X - WELL * 0.5 + 0.001, top_face + ELEMENT.y + 0.001, at_z - WELL * 0.5 + 0.001),
			Vector3(WELL - 0.002, HOB_RISE, WELL - 0.002)))
	return out


## Every member's plot-space box, for a check that wants to measure the fitting rather than
## rebuild this arithmetic to agree with itself.
static func member_boxes(size: Vector2) -> Array:
	var origin := Vector3(size.x, 0.0, size.y - WALL_HALF)
	var along := origin.x - float(OPENING.at)      # see `decorate`: `at` is a plot X
	var middle_y := (float(OPENING.bottom_y) + float(OPENING.top_y)) * 0.5
	var out: Array = []
	for member: Dictionary in MEMBERS:
		var local: Vector3 = member.at
		var centre := Vector3(origin.x - (along + local.x), middle_y + local.y, origin.z - local.z)
		out.append({"id": str(member.id), "centre": centre, "size": member.size as Vector3})
	return out
