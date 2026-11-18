extends RefCounted
## Approved original Mori craft, scoped to coffee188's independently fitted plan.
## The FULL house owns this subtree, so normal World demotion frees it as well.
## No asset/helper load while off; source and plan drift fail closed for re-review.
const TARGET := 188
const GROUP_NAME := "OriginalCafeCraft"
const ADAPTER_ID := "map1_coffee188_original_craft_v1"
const DETAILS_PATH := "res://scripts/midori_south_street_details.gd"
const ASSET_PATH := "res://assets/shinrai/streets/midori_shop_craft/"
const FILES := ["artisan_espresso.glb", "artisan_pastry.glb"]
const LABELS := ["OriginalEspresso", "OriginalPastry"]
const SOURCE_SHA256 := [
	"cb8efe0d92e0f11a982df3f6eb9928352c4f269700566f82600fa87ba1910567",
	"132a88eecf6ab02212c0f1f3834755470fb40f41aecfca4b3a1c3275091239e8"]
const IMPORT_SHA256 := [
	"673c3a4de4ad81e7bcddeb6ef479608c52df643394f5bafa62bfaaebb454dc6c",
	"6cb22ec9e29647bc120e4adaef500390653d1624256c73eba62fe6937d17d6d9"]
const DETAILS_SHA256 := "f963a056d980140c2c114d48e2df5cc9088d4601bf4a5b545b2eca2f3fbe09e4"
const FITTED_SPEC_SHA256 := "3fc2bf9bbd0eeadddca0ee6cd0849338d8f89eedecfcc76a5ba2953578db26b0"
const ITEM_GAP := 0.04
# Referenced native mesh bounds from original_cafe_counter_fit_74_native.json.
# Exact source hashes bind these measurements; neither old shop dimensions nor
# rounded world coordinates are used to place the new house-owned instances.
const BOUNDS := [
	AABB(Vector3(-0.4099999666213989, 0.0, -0.20999999344348907), Vector3(0.8199999332427979, 0.48000001907348633, 0.42000001668930054)),
	AABB(Vector3(-0.10000000149011612, 0.0, -0.06499999761581421), Vector3(0.20000000298023224, 0.08500000089406967, 0.12999999523162842))]


## What `Details._cup` reads its materials from. It asks for `detail_ceramic` and
## `detail_chocolate` by name off a node's `materials`, and this house has no midori street to ask.
class CupHost extends Node3D:
	var materials := {}


## One of the original street's own detail materials, by its registered albedo and roughness.
## `midori_south_street_details.gd::_materials` gives these two no texture, so these two values are
## the whole material rather than a stand-in for one.
static func _tint(colour: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	return material


static func install(house: Node3D, site: Dictionary, enabled: bool = false) -> Dictionary:
	if not is_instance_valid(house) or house.is_queued_for_deletion():
		return _fail("house missing or queued for deletion")
	if not enabled: return uninstall(house)
	if int(site.get("index", -1)) != TARGET:
		return {"ok":true, "installed":false, "reason":"outside approved coffee188 scope"}
	if not bool(site.get("ok", false)) or str((site.get("business", {}) as Dictionary).get("what", "")) != "coffee shop":
		return _fail("target is not a valid native coffee site")
	if not house.has_meta("map1_house") or int(house.get_meta("map1_house")) != TARGET:
		return _fail("house identity differs from target")
	var spec: Dictionary = site.get("spec", {})
	if var_to_bytes(spec).hex_encode().sha256_text() != FITTED_SPEC_SHA256:
		return _fail("native plan changed since approved fit; review required")
	# Do not preload the craft scenes (or their original helper) into distant/off
	# buildings. Only this one approved FULL house reaches these reads/loads.
	for n: int in FILES.size():
		var path: String = ASSET_PATH + FILES[n]
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != SOURCE_SHA256[n]:
			return _fail("original source changed or missing: " + FILES[n])
		if not FileAccess.file_exists(path + ".import") or FileAccess.get_sha256(path + ".import") != IMPORT_SHA256[n]:
			return _fail("original import settings changed or missing: " + FILES[n])
	if FileAccess.get_sha256(DETAILS_PATH) != DETAILS_SHA256:
		return _fail("original craft helper changed; review required")
	var existing := house.get_node_or_null(NodePath(GROUP_NAME))
	if existing != null:
		# The two craft props plus the cup. This counted `FILES.size()` until the cup was added, so
		# a second install would have refused its own completed subtree as incomplete — the guard
		# would have started reporting the thing it was meant to protect as damage.
		if str(existing.get_meta("adapter_id", "")) != ADAPTER_ID or existing.get_child_count() != FILES.size() + 1:
			return _fail("craft name occupied or owned subtree incomplete")
		var report: Dictionary = existing.get_meta("installation_report", {})
		return report.duplicate(true)
	var counters: Array = spec.get("counters", [])
	var counter: Dictionary = {}
	for entry: Dictionary in counters:
		if int(entry.get("level", -1)) == 0:
			counter = entry
			break
	if counter.is_empty(): return _fail("fitted ground-floor counter absent")
	var worktop: Rect2 = counter.worktop
	var wall: Vector2 = counter.to_wall
	var basis := Basis(Vector3.UP, atan2(wall.x, wall.y))
	var along := Vector2(basis.x.x, basis.x.z)
	var first: AABB = BOUNDS[0]
	var second: AABB = BOUNDS[1]
	var width: float = first.size.x + ITEM_GAP + second.size.x
	var offsets: Array[float] = [-width * 0.5 + first.size.x * 0.5, width * 0.5 - second.size.x * 0.5]
	var details := load(DETAILS_PATH) as Script
	if details == null: return _fail("original material-preserving craft helper missing")
	var group := Node3D.new()
	group.name = GROUP_NAME
	group.set_meta("adapter_id", ADAPTER_ID)
	var items: Array = []
	for n: int in FILES.size():
		var bounds: AABB = BOUNDS[n]
		var centre: Vector2 = worktop.get_center() + along * offsets[n]
		var target := Vector3(centre.x, float(counter.top), centre.y)
		var bottom_centre := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
		var pose := Transform3D(basis, target - basis * bottom_centre)
		# The native top already contains the floor datum. Add it exactly once.
		# _artisan_prop retains authored materials and enables linear pastry COLOR_0.
		var node := details.call("_artisan_prop", group, FILES[n], LABELS[n], Vector3.ZERO, 1.0, 0.0) as Node3D
		if node == null:
			group.free()
			return _fail("could not instantiate original craft: " + FILES[n])
		node.transform = pose
		items.append({"source":ASSET_PATH + FILES[n], "source_sha256":SOURCE_SHA256[n], "plot_pose":pose})

	# **One original cup on the free worktop, beside the espresso machine.**
	#
	# The counter's two items are centred, so a margin is left at each end. The cup goes in the
	# espresso side's margin, because that is where a poured coffee would be put down and that is
	# the only reason a cup belongs anywhere in particular.
	#
	# **The handle is the part that has to be thought about.** `Details._cup` puts the body on the
	# axis at radius .046 but hangs the handle at local X +.052 with a torus outer radius .029, so
	# the cup's real envelope runs −.046 to +.081 — not the body circle. The cup is turned so its
	# handle points away from the machine: the fragile part is not against the equipment, and the
	# whole envelope stays over the worktop rather than overhanging an edge the body alone clears.
	#
	# The helper fills the cup, and that is kept deliberately. A cup beside a working espresso
	# machine is a poured coffee, not clean stock; an empty one would be a quieter claim about the
	# room than it looks.
	var length: float = absf(along.x) * worktop.size.x + absf(along.y) * worktop.size.y
	var margin: float = length * 0.5 - width * 0.5
	var cup_at: Vector2 = worktop.get_center() + along * -(width * 0.5 + margin * 0.5)
	var cup := Node3D.new()
	cup.name = "OriginalCounterCup"
	group.add_child(cup)
	cup.transform = Transform3D(Basis(Vector3.UP, atan2(wall.x, wall.y) + PI), Vector3(cup_at.x, float(counter.top), cup_at.y))
	var china := CupHost.new()
	china.materials["detail_ceramic"] = _tint(Color("#dfd5b9"), 0.38)
	china.materials["detail_chocolate"] = _tint(Color("#694c38"), 0.70)
	details.call("_cup", china, cup, Vector3.ZERO)
	china.free()
	items.append({"source":"midori_south_street_details.gd::_cup", "label":"OriginalCounterCup",
		"plot_pose":cup.transform, "body_radius_m":0.046, "handle_reach_m":0.081,
		"margin_m":margin, "filled":true})
	var report := {"ok":true, "installed":true, "site":TARGET, "count":items.size(), "items":items,
		"spec_sha256":FITTED_SPEC_SHA256, "adapter_id":ADAPTER_ID,
		"ownership":"FULL_house_child", "original_materials":true, "pastry_linear_vertex_colors":true,
		"collision_created":false, "lights_created":0}
	group.set_meta("installation_report", report.duplicate(true))
	house.add_child(group)
	return report


static func uninstall(house: Node3D) -> Dictionary:
	if not is_instance_valid(house): return _fail("house missing")
	var group := house.get_node_or_null(NodePath(GROUP_NAME))
	if group != null:
		if str(group.get_meta("adapter_id", "")) != ADAPTER_ID:
			return _fail("refusing to remove unrelated node using craft name")
		# Remove synchronously so off/on in the same frame cannot duplicate a group.
		house.remove_child(group)
		group.free()
	return {"ok":true, "installed":false, "reason":"disabled", "count":0}


static func _fail(reason: String) -> Dictionary:
	return {"ok":false, "installed":false, "reason":reason}
