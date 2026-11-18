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

const GROUP_FLAG := "ramen_fitout"
## The one building this applies to. The generic kit knows nothing about it; the site lives here.
const BOX := 185
const TRADE := "ramen shop"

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
	spec["blocks"] = blocks

	var out: Dictionary = plan.duplicate()
	out["spec"] = spec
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
