extends SceneTree
## The one shop-row fingerpost: is it off by default, is it the post that was reviewed, and did the
## canonical material pass do its job without repainting the city?
##   godot --path . --script res://tests/probe_shop_row_wayfinding.gd [-- --off]
##
## This is a promotion, not a new design, so the checks compare against the reviewed record rather
## than against anything this repository gets to decide: the dimensions and content in
## `cafe188_production_install_handoff_20261118.md` and its candidate JSON. Transcribing a reviewed
## artifact into production is exactly the kind of work where a single wrong decimal survives every
## test you write from the same file you typed, so the numbers below are the handoff's.
##
## Four things can go wrong and only the first is obvious.
##
## 1. **It does not build.** Obvious.
## 2. **A constant slipped in transcription.** A post 38 mm thick and one 3.8 mm thick both build.
## 3. **The adapter repaints the city.** `Surfaces.of()` returns shared cached instances. Mutating
##    one instead of a private copy would change every galvanised thing in Map 1, and the post
##    itself would look perfectly correct in isolation.
## 4. **The lift is applied twice.** `on_ground` adds it; adding it again puts the flange in the
##    air by 12 mm, which no screenshot would ever show you.
##
## Prints POST_INFO lines, POST_PASS / POST_FAIL, POST_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const Wayfinding := preload("res://scripts/map1/map1_shop_row_wayfinding.gd")
const Surfaces := preload("res://scripts/map1/map1_surfaces.gd")

## From the reviewed handoff, not from the promoted source.
const POST_RADIUS := 0.038
const FLANGE_RADIUS := 0.104
const POST_HEIGHT := 2.670
const LOWEST_PANEL := 2.11
const ARM_LENGTH := 0.93
const ARM_HEIGHTS := [2.20, 2.47]
const AT := Vector2(-273.8, -438.65)
const LIFT := 0.012
## From the accepted native v3 capture's receipt, via Codex's correction to its own handoff: the
## provisional terrain-datum height, and the paved support the post actually stands on.
const PROVISIONAL_Y := 3.0120000839
const SUPPORT_Y := 3.1093492508
const JAPANESE_BAND := 0.065
const ENGLISH_BAND := 0.030
const WORDS := [["広場", "Plaza", -1.0], ["珈琲　渡って左", "Cafe: cross, then left", 1.0]]

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok:
		passed += 1
		print("POST_PASS ", text)
	else:
		failed += 1
		print("POST_FAIL ", text)


func _run() -> void:
	var off := "--off" in OS.get_cmdline_user_args()
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	# The probe turns it on; the city does not.
	map.shop_row_wayfinding = not off
	root.add_child(map)
	for i: int in 30: await process_frame

	var posts: Array = map.find_children(Wayfinding.NODE_NAME, "Node3D", true, false)
	var report: Dictionary = map.shop_row_wayfinding_report

	# **The presence gate, in front of every arithmetic check below.** Run with `--off` these
	# measurements would otherwise all pass: they read a report the installer never wrote and
	# constants that answer the same whether or not anything was built.
	if off:
		print("POST_INFO running with the flag OFF: the post should be ABSENT")
		_check(posts.is_empty(), "no fingerpost in the map: %d" % posts.size())
		_check(not bool(report.get("installed", false)), "and the installer reports it did not install")
		_check(str(report.get("why", "")).contains(Wayfinding.FLAG), "and says which flag stopped it: '%s'" % str(report.get("why", "")))
		print("POST_DONE passed=%d failed=%d" % [passed, failed])
		quit(1 if failed > 0 else 0)
		return

	_check(posts.size() == 1, "exactly one fingerpost is installed, not none and not a second: %d" % posts.size())
	if posts.size() != 1:
		print("POST_DONE passed=%d failed=%d" % [passed, failed])
		quit(1)
		return
	var sign: Node3D = posts[0]
	_check(bool(report.get("installed", false)) and int(report.get("posts", 0)) == 1,
		"and the installer says so too: installed=%s posts=%d" % [report.get("installed", false), int(report.get("posts", 0))])

	# ---- the reviewed dimensions ----
	print("POST_INFO post r=%.4f flange r=%.4f height=%.4f lowest panel=%.3f arm=%.3f" % [
		float(report.post_radius_m), float(report.flange_radius_m), float(report.post_height_m),
		float(report.lowest_panel_height_m), float(report.arm_length_from_axis_m)])
	_check(is_equal_approx(float(report.post_radius_m), POST_RADIUS), "the post is the reviewed %.3f m radius: %.4f" % [POST_RADIUS, float(report.post_radius_m)])
	_check(is_equal_approx(float(report.flange_radius_m), FLANGE_RADIUS), "the flange is %.3f m: %.4f" % [FLANGE_RADIUS, float(report.flange_radius_m)])
	_check(absf(float(report.post_height_m) - POST_HEIGHT) < 0.0005, "it stands %.3f m including the cap: %.4f" % [POST_HEIGHT, float(report.post_height_m)])
	_check(is_equal_approx(float(report.lowest_panel_height_m), LOWEST_PANEL), "the lowest panel clears a head at %.2f m: %.3f" % [LOWEST_PANEL, float(report.lowest_panel_height_m)])
	_check(is_equal_approx(float(report.arm_length_from_axis_m), ARM_LENGTH), "the arms reach %.2f m from the axis: %.3f" % [ARM_LENGTH, float(report.arm_length_from_axis_m)])

	# ---- the reviewed content and bearings ----
	var records: Array = report.destinations
	_check(records.size() == 2, "two destinations, no more: %d" % records.size())
	var wording := 0
	var bearings := 0
	var printed := 0
	for i: int in mini(records.size(), WORDS.size()):
		var record: Dictionary = records[i]
		var want: Array = WORDS[i]
		if str(record.japanese) == str(want[0]) and str(record.english) == str(want[1]): wording += 1
		if is_equal_approx(float(record.direction_xz[0]), float(want[2])) and is_equal_approx(float(record.direction_xz[1]), 0.0): bearings += 1
		if bool(record.printed_distance): printed += 1
		# The arm's own +X, turned into the world, must be the bearing it was given. The yaw is
		# where a sign reversal hides: a post that points confidently the wrong way looks fine.
		var arm: Node3D = sign.get_node_or_null("Direction%d" % i)
		if arm != null:
			var tip: Vector3 = arm.global_transform.basis * Vector3.RIGHT
			_check(absf(tip.x - float(want[2])) < 0.002 and absf(tip.z) < 0.002,
				"arm %d really points %+0.f on X: (%.3f, %.3f)" % [i, float(want[2]), tip.x, tip.z])
		_check(absf(float(record.arm_centre_height_m) - float(ARM_HEIGHTS[i])) < 0.0005,
			"arm %d hangs at %.2f m: %.3f" % [i, float(ARM_HEIGHTS[i]), float(record.arm_centre_height_m)])
	_check(wording == 2, "both arms carry the agreed wording, ideographic space and all: %d of 2" % wording)
	_check(bearings == 2, "and the agreed bearings: %d of 2" % bearings)
	_check(printed == 0, "no distance is printed on either, because nobody has walked the route: %d" % printed)

	# ---- the glyphs ----
	var glyphs: Array = report.glyphs
	_check(glyphs.size() == 8, "eight printed faces: two labels on each of two sides of two arms: %d" % glyphs.size())
	var tall_ok := 0
	var billboards := 0
	for glyph: Dictionary in glyphs:
		var band: float = JAPANESE_BAND if str(glyph.words) == str(WORDS[0][0]) or str(glyph.words) == str(WORDS[1][0]) else ENGLISH_BAND
		if float(glyph.actual_height_m) <= band + 0.0005 and float(glyph.actual_height_m) > 0.0: tall_ok += 1
		if bool(glyph.billboard) or bool(glyph.emission): billboards += 1
		print("POST_INFO glyph '%s' side %d: %.1f mm tall, %.0f mm wide, %d triangles" % [
			str(glyph.words), int(glyph.side), float(glyph.actual_height_m) * 1000.0,
			float(glyph.actual_width_m) * 1000.0, int(glyph.base_triangles)])
	_check(tall_ok == glyphs.size(), "each sits inside its 65 mm or 30 mm band: %d of %d" % [tall_ok, glyphs.size()])
	_check(billboards == 0, "none of them is a billboard or emissive; it is paint on metal: %d" % billboards)

	# ---- where it stands ----
	# **Where it stands, which is NOT where `on_ground` puts it.** Codex corrected its own handoff
	# here: the accepted capture waited two physics frames and took `max(provisionalY, supportY)`,
	# because the shop row's paving is built on top of the terrain heightmap and sits 97 mm above
	# it at this spot. The first version of this installer used `on_ground` alone and buried the
	# flange in the pavement — invisible from standing height, obvious to a ray.
	var provisional: Vector3 = map.on_ground(AT.x, AT.y, LIFT)
	var bare: float = map.ground_height(AT.x, AT.y)
	_check(absf(provisional.y - bare - LIFT) < 0.0005,
		"the provisional height is the datum plus the %.0f mm lift, applied once: %.4f above ground" % [LIFT * 1000.0, provisional.y - bare])
	_check(absf(provisional.y - PROVISIONAL_Y) < 0.001,
		"and it matches the capture's recorded provisional %.4f: %.4f" % [PROVISIONAL_Y, provisional.y])
	_check(bool(report.get("settled", false)), "the installer settled the post rather than leaving it provisional")
	var support: float = float(report.get("support_y", NAN))
	_check(not is_nan(support) and support > provisional.y,
		"it found paving support above the datum, as the capture did: %.4f against %.4f" % [support, provisional.y])
	_check(absf(sign.global_position.y - maxf(provisional.y, support)) < 0.0005,
		"and stands on the higher of the two: %.4f" % sign.global_position.y)
	# The double lift is the quiet one: 12 mm of daylight under a flange nobody photographs.
	_check(absf(sign.global_position.y - support - LIFT) > 0.0005,
		"with no second lift on top of the support: %.4f, not %.4f" % [sign.global_position.y, support + LIFT])
	# Against Codex's receipt from the accepted capture, which is the one figure here this
	# repository does not get to choose. The installer derives it; it must never hardcode it.
	_check(absf(sign.global_position.y - SUPPORT_Y) < 0.001,
		"and it is the reviewed footing %.4f: %.4f" % [SUPPORT_Y, sign.global_position.y])
	_check(absf(sign.global_position.x - AT.x) < 0.0005 and absf(sign.global_position.z - AT.y) < 0.0005,
		"the XZ is the reviewed spot, untouched by settling: (%.3f, %.3f)" % [sign.global_position.x, sign.global_position.z])
	_check(sign.rotation.is_equal_approx(Vector3.ZERO) and sign.scale.is_equal_approx(Vector3.ONE),
		"the root keeps identity yaw and scale, so each arm's own bearing is the only rotation")

	# ---- the canonical material pass ----
	var variant: Dictionary = report.material_variant
	_check(int(variant.private_material_count) == 4, "four private materials, one per producer class: %d" % int(variant.private_material_count))
	# **The check that matters.** `Surfaces.of()` hands out SHARED cached instances. If the adapter
	# tinted one of those rather than a copy, this post would look right and every other galvanised
	# and painted thing in Map 1 would quietly change colour.
	var shared: Array = [Surfaces.of("galvanised"), Surfaces.of("painted")]
	var leaked := 0
	var surfaces_seen := 0
	var canonical_response := 0
	for node: MeshInstance3D in sign.find_children("*", "MeshInstance3D", true, false):
		for s: int in node.mesh.get_surface_count():
			var material := node.get_active_material(s) as StandardMaterial3D
			surfaces_seen += 1
			if material == null: continue
			if material in shared: leaked += 1
			var want: StandardMaterial3D = Surfaces.of("galvanised") if material.metallic > 0.5 else Surfaces.of("painted")
			if is_equal_approx(material.roughness, want.roughness): canonical_response += 1
	print("POST_INFO %d emitted surfaces wear the private copies" % surfaces_seen)
	_check(surfaces_seen > 0, "the post really emits surfaces to check: %d" % surfaces_seen)
	_check(leaked == 0, "not one of them is a shared cached canonical instance: %d leaked" % leaked)
	_check(canonical_response == surfaces_seen,
		"and every one took the canonical roughness rather than the producer's: %d of %d" % [canonical_response, surfaces_seen])
	_check(not bool(variant.shared_material_properties_mutated) and not bool(variant.geometry_rebuilt_by_adapter),
		"the adapter changed no shared property and rebuilt no geometry")
	_check(str(variant.reviewed_producer_sha256).to_lower().begins_with("98987c50"),
		"the reviewed staging producer is recorded as provenance: %s" % str(variant.reviewed_producer_sha256).substr(0, 8))

	# ---- what it is NOT ----
	# The handoff is explicit that first collision is a separate deliberate decision. The report
	# claiming so is not evidence; the built tree is.
	var lights := 0
	for node: Node in sign.find_children("*", "", true, false):
		if node is Light3D: lights += 1
	_check(lights == 0 and int(report.lights_created) == 0, "it has no lights of its own: %d" % lights)

	# ---- deliberate solidity ----
	#
	# The producer still creates nothing physical; that division is deliberate and stays. What is
	# new is the installer's own four shapes, because a 76 mm steel pole on a pavement that a
	# player walks through is the one defect here you meet with your body rather than your eyes.
	_check(not bool(report.collision_created),
		"the producer still creates no collider of its own, as reviewed")
	var bodies: Array = sign.find_children("*", "CollisionObject3D", true, false)
	var shapes: Array = sign.find_children("*", "CollisionShape3D", true, false)
	var solid: Dictionary = report.get("collision", {})
	print("POST_INFO solidity: %d body, %d shapes, layer %d mask %d, omitting %s" % [
		bodies.size(), shapes.size(), int(solid.get("layer", -1)), int(solid.get("mask", -1)), str(solid.get("omitted", []))])
	_check(bodies.size() == 1, "one body carries it all, not one per member: %d" % bodies.size())
	_check(shapes.size() == 4 and int(solid.get("shapes", 0)) == 4,
		"four shapes — post, flange and an arm each: %d" % shapes.size())
	_check(int(solid.get("layer", -1)) == 1 and int(solid.get("mask", -1)) == 0,
		"on layer 1 with mask 0, like the house: it is detected, it does not detect")
	var hulls := 0
	for node: CollisionShape3D in shapes:
		if node.shape is ConvexPolygonShape3D: hulls += 1
	_check(hulls == 2 and int(solid.get("arms", 0)) == 2,
		"the arms are real hulls, not boxes overhanging the arrow tip by 90 mm: %d" % hulls)

	# **Solid where it is, not merely solid.** A collider of the wrong radius or in the wrong place
	# stops a ray just as convincingly, so both rays below check WHERE they stop.
	for i: int in 4: await physics_frame
	var space := sign.get_world_3d().direct_space_state
	var waist := sign.global_position.y + 1.0
	var across := PhysicsRayQueryParameters3D.create(
		Vector3(AT.x - 0.5, waist, AT.y), Vector3(AT.x + 0.5, waist, AT.y))
	var at_post: Dictionary = space.intersect_ray(across)
	var want_post: float = AT.x - POST_RADIUS
	_check(not at_post.is_empty() and absf((at_post.position as Vector3).x - want_post) < 0.001,
		"a ray at waist height stops on the post's own surface: %.4f against %.4f" % [
			(at_post.position as Vector3).x if not at_post.is_empty() else NAN, want_post])
	# And the far arm's tip, which tests the hull's reach and its bearing at once: arm 0 points -X,
	# so its point is 0.93 m that way and nothing should stop the ray before it.
	var high := sign.global_position.y + float(ARM_HEIGHTS[0])
	var along := PhysicsRayQueryParameters3D.create(
		Vector3(AT.x - 1.4, high, AT.y), Vector3(AT.x - 0.5, high, AT.y))
	var at_arm: Dictionary = space.intersect_ray(along)
	var want_arm: float = AT.x - ARM_LENGTH
	_check(not at_arm.is_empty() and absf((at_arm.position as Vector3).x - want_arm) < 0.002,
		"and one at the lower arm stops at its point, 0.93 m along its bearing: %.4f against %.4f" % [
			(at_arm.position as Vector3).x if not at_arm.is_empty() else NAN, want_arm])
	# **The hazard this collider created.** `_settle` casts straight down the post's axis, so the
	# instant the post was solid its own flange became the first thing in the way — and a post that
	# settles on itself rises 20 mm per build, which looks like nothing and is a feedback loop.
	_check(absf(sign.global_position.y - (support + 0.020)) > 0.001,
		"and the post did not settle on its own flange: %.4f, not %.4f" % [sign.global_position.y, support + 0.020])
	_check(not bool(report.route_verified), "route_verified is false, because nobody has walked it")

	print("POST_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
