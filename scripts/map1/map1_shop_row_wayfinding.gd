extends RefCounted
## The shop-row fingerpost: the canonical material pass over `map1_pedestrian_fingerpost.gd`, and
## the one installer that puts a single post in Map 1.
##
## **Two layers, because they answer different questions.** The producer owns the hardware and the
## glyphs. This owns how that hardware responds to light: it swaps each of the producer's four
## private `StandardMaterial3D` instances for a private copy of the matching canonical class in
## `map1_surfaces.gd`, keeping the producer's own albedo and cull state and taking the canonical
## roughness and metallic. Private copies, never the shared cached instances, because mutating a
## cached material repaints every other thing in the city that uses it.
##
## **Default off.** `install()` does nothing unless `map.shop_row_wayfinding` is true, and it is
## false in `map1_blockout.gd`. Codex reviewed this post and judges it ready, which is a colleague's
## judgement and not the owner's permission to put a sign in his city. He has not seen it. The flag
## is one line for him to flip once he has.
##
## **One post, one caller.** `map1_shop_row_boards.gd::install` calls this exactly once, and that
## is itself called once from `map1_blockout.gd::_ready` under `with_world`. This is the first
## installation of the reviewed post, not a citywide rollout and not a second post.

const Producer := preload("res://scripts/map1/map1_pedestrian_fingerpost.gd")
const Surfaces := preload("res://scripts/map1/map1_surfaces.gd")

## The flag on the map, and the name the installed root takes.
const FLAG := "shop_row_wayfinding"
const NODE_NAME := "ShopRowWayfinding"

## Where it stands, and the lift the native capture used. `map.on_ground` adds the lift itself, so
## nothing here may add it a second time.
const AT := Vector2(-273.8, -438.65)
const LIFT := 0.012
## How far above and below the provisional height to look for the paving that actually carries the
## post. `on_ground` answers from the terrain heightmap, and the shop row's paving is built on top
## of it: at this spot the accepted capture found its support 97 mm higher. A post placed on the
## datum alone has its flange buried in the pavement, which no view from standing height shows.
const SETTLE_ABOVE := 0.60
const SETTLE_BELOW := 0.30

## The agreed wording and bearings. The cafe arm points east to the existing zebra; the accepted
## route then crosses north and turns left, west, to the actual door. That sentence is why the
## label says "cross, then left" rather than naming a direct westward crossing that does not exist.
## No distance is printed, and `route_verified` is false because nobody has walked it.
const DESTINATIONS := [
	{"japanese": "広場", "english": "Plaza", "direction_xz": [-1.0, 0.0]},
	{"japanese": "珈琲　渡って左", "english": "Cafe: cross, then left", "direction_xz": [1.0, 0.0]},
]

## Provenance of the two reviewed staging artifacts this was promoted from. These are a record, not
## a runtime check: `tests/probe_shop_row_wayfinding.gd` asserts the promoted producer still makes
## what they describe. A hash guard inside `build()` would make a sign disappear from the city
## because somebody fixed a comment, and would report it through a channel nobody reads.
const REVIEWED_PRODUCER_SHA := "98987C5011A9B7B1CFA8540F9817AB79FDF385D7CBFF980BD8EB7A02F0EACF1E"
const REVIEWED_ADAPTER_SHA := "1CD675A23A487C0C4DE430D5327FC9FA275897178D366EF8586089C489EF105F"
const REVIEWED_LAYOUT_SHA := "52E13B653F2A62BB9CFD287EEBDA5B9D332D130FC0D4C5DCAEB48F2899FCB0A0"


## Put the one post in the map. Returns what it did, including why it did nothing.
static func install(map: Node3D) -> Dictionary:
	if not bool(map.get(FLAG)):
		return {"ok": true, "installed": false, "why": "%s is false" % FLAG}
	var report: Dictionary = new().build({"destinations": DESTINATIONS})
	if not bool(report.get("ok", false)):
		push_warning("shop row wayfinding: %s" % str(report.get("errors", [])))
		report["installed"] = false
		return report
	var sign := report["root"] as Node3D
	sign.name = NODE_NAME
	map.add_child(sign)
	# `on_ground` applies the lift. The root keeps identity yaw and scale; each arm carries its own
	# yaw from its bearing, which is the producer's business and not this one's.
	var provisional: Vector3 = map.on_ground(AT.x, AT.y, LIFT)
	sign.global_position = provisional
	report["installed"] = true
	report["posts"] = 1
	report["route_verified"] = false
	report["provisional_at"] = provisional
	report["at"] = provisional
	report["settled"] = false
	# Started, not awaited: the caller runs inside `_ready` and the paving has no collider to find
	# until physics has registered it. The report is the same object the caller stores, so the
	# settled height reaches it.
	_settle(sign, report)
	return report


## Put the post on whatever actually carries it, once physics knows the paving is there.
##
## The accepted capture of this post did not leave it at `on_ground`. It waited two physics frames
## and took `max(provisionalY, supportHitY)`, which here is the shop row's paved edge 97 mm above
## the terrain datum. Reproducing that is the difference between a post standing on the pavement
## and a post standing in it.
##
## `max`, not the support outright: where the paving is lower than the datum, or missing, the
## terrain answer is the right one. And no second lift — the 12 mm belongs to the datum, and adding
## it again on top of a support hit would float the flange by exactly the amount nobody notices.
static func _settle(sign: Node3D, report: Dictionary) -> void:
	await sign.get_tree().physics_frame
	await sign.get_tree().physics_frame
	if not is_instance_valid(sign): return
	var provisional: Vector3 = report["provisional_at"]
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(provisional.x, provisional.y + SETTLE_ABOVE, provisional.z),
		Vector3(provisional.x, provisional.y - SETTLE_BELOW, provisional.z))
	query.collide_with_areas = false
	var hit: Dictionary = sign.get_world_3d().direct_space_state.intersect_ray(query)
	var support := NAN
	if not hit.is_empty(): support = (hit.position as Vector3).y
	sign.global_position = Vector3(provisional.x, provisional.y if is_nan(support) else maxf(provisional.y, support), provisional.z)
	report["support_y"] = support
	report["at"] = sign.global_position
	report["settled"] = true


## The canonical material pass over one built post.
func build(spec: Dictionary) -> Dictionary:
	var producer := Producer.new()
	var report: Dictionary = producer.build(spec)
	if not bool(report.get("ok", false)):
		return report
	var group := report["root"] as Node3D

	# The producer shares four private instances between many nodes. Match them by identity rather
	# than by node name: repeated `PrintedFace` and `ClampBolt` names are uniquified by the scene
	# tree, so a name is not an answer to "which material is this".
	var originals := {}
	for field: String in ["_paint", "_post", "_metal", "_ink"]:
		var source := producer.get(field) as StandardMaterial3D
		if source == null:
			return _abort(report, group, "producer material missing: " + field)
		originals[source.get_instance_id()] = {
			"material": source,
			"class": "galvanised" if field == "_metal" else "painted",
			"field": field,
		}

	var variants := {}
	var assignments: Array[Dictionary] = []
	for node: MeshInstance3D in group.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			return _abort(report, group, "mesh missing on " + str(node.name))
		# Read the active materials BEFORE clearing the producer's whole-node override, or there is
		# nothing left to read.
		var replacements: Array[Material] = []
		for surface: int in node.mesh.get_surface_count():
			var source := node.get_active_material(surface) as StandardMaterial3D
			if source == null or not originals.has(source.get_instance_id()):
				return _abort(report, group, "unrecognised producer material on " + str(node.name))
			# These meshes carry no authored vertex colour, which is what lets the private copies
			# turn vertex albedo off. If one ever does, that colour is an input and refusing is the
			# only honest answer.
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_COLOR] != null:
				for colour: Color in (arrays[Mesh.ARRAY_COLOR] as PackedColorArray):
					if colour != Color.WHITE:
						return _abort(report, group, "unexpected authored vertex colour; preserve it explicitly before adapting")
			var id := source.get_instance_id()
			var entry: Dictionary = originals[id]
			if not variants.has(id):
				var tinted := (Surfaces.of(str(entry["class"])) as StandardMaterial3D).duplicate() as StandardMaterial3D
				tinted.vertex_color_use_as_albedo = false
				tinted.albedo_color = source.albedo_color
				tinted.cull_mode = source.cull_mode
				variants[id] = tinted
			var replacement: StandardMaterial3D = variants[id]
			replacements.append(replacement)
			assignments.append({
				"node": str(group.get_path_to(node)), "surface": surface,
				"producer_field": entry["field"], "canonical_class": entry["class"],
				"albedo": replacement.albedo_color.to_html(true),
				"roughness": replacement.roughness, "metallic": replacement.metallic,
				"cull_mode": replacement.cull_mode,
			})
		node.material_override = null
		for surface: int in replacements.size():
			node.set_surface_override_material(surface, replacements[surface])

	report["material_variant"] = {
		"private_material_count": variants.size(), "assignments": assignments,
		"shared_material_properties_mutated": false, "geometry_rebuilt_by_adapter": false,
		"reviewed_producer_sha256": REVIEWED_PRODUCER_SHA,
		"reviewed_adapter_sha256": REVIEWED_ADAPTER_SHA,
		"reviewed_layout_sha256": REVIEWED_LAYOUT_SHA,
	}
	return report


func _abort(report: Dictionary, group: Node3D, reason: String) -> Dictionary:
	var errors: Array = report.get("errors", []).duplicate()
	errors.append(reason)
	report["ok"] = false
	report["errors"] = errors
	group.free()
	report.erase("root")
	return report
