extends Node3D
## One searchable place in a furnished Map 1 house: a fridge, a drawer, a wardrobe, a locker
## (part A of the loot slice). Invisible: the furniture is the house's own mesh, and this is
## only the volume on its face that the player aims at.
##
## It answers the map's own E loop (group building_access_targets, see loot_api.gd) and the
## container contract (group loot_containers): loot_key, loot_title, loot_contents, loot_take,
## lock_tier. What was taken, and whether it was searched or forced, lives in LootApi's session
## store under loot_key(), because the house this hangs on is freed when the player walks
## away and built again from its plan when he comes back.

const LootApi := preload("res://scripts/loot/loot_api.gd")
const Rolls := preload("res://scripts/loot/furnish/loot_rolls.gd")

var key := ""
var kind := ""
var title := ""
## The box this volume covers, in its own frame (centred on the node).
var size := Vector3(0.5, 0.5, 0.06)
## What was put in it when the house was planned, before anything was taken.
var items: Array = []
## A house left nearly bare: a refill gives it no more than it had.
var bare := false
var _rolled_gen := 0
var _rolled: Array = []
var lock_tier := LootApi.TIER_NONE
var job := "lock"
var search_seconds := 1.0

var _held := 0.0
var _last_hold := -1.0


static func make(house_index: int, entry: Dictionary) -> Node3D:
	var one: Node3D = load("res://scripts/loot/furnish/loot_container.gd").new()
	one.name = "Loot_%s" % str(entry.slot)
	one.key = LootApi.key_for(house_index, str(entry.slot))
	one.kind = str(entry.kind)
	one.title = str(entry.title)
	one.size = entry.size
	one.items = (entry.items as Array).duplicate(true)
	one.bare = bool(entry.get("bare", false))
	one.lock_tier = int(entry.lock_tier)
	one.job = str(entry.get("job", "lock"))
	one.search_seconds = float(entry.get("search", 1.0))
	one.position = entry.at
	one.rotation.y = float(entry.yaw)
	return one


func _ready() -> void:
	add_to_group(LootApi.GROUP_TARGETS)
	add_to_group(LootApi.GROUP_CONTAINERS)
	# For the respawn rule: the store needs to know where this container stands.
	LootApi.note_place(key, global_position)


# ---- the container contract ------------------------------------------------------------------

func loot_key() -> String:
	return key


func loot_title() -> String:
	return title


func _state() -> Dictionary:
	return LootApi.get_state(key, {}) as Dictionary


func _save(state: Dictionary) -> void:
	LootApi.set_state(key, state)


func searched() -> bool:
	return bool(_state().get("searched", false))


func forced() -> bool:
	return lock_tier <= LootApi.TIER_NONE or bool(_state().get("opened", false))


## What it holds in its present fill: as planned, or after a respawn (LootApi.respawn_tick) a fresh
## roll of its kind's table from its own seed and generation, plus the fixed finds placed in it
## (a crowbar, a gun, the household's gloves or emergency box) put back as they were.
func _fill() -> Array:
	var generation := LootApi.generation(key)
	if generation == 0: return items
	if _rolled_gen != generation:
		_rolled_gen = generation
		_rolled = []
		if not bare: _rolled = Rolls.roll(kind, LootApi.refill_dice(key))
		for one: Dictionary in items:
			if bare or bool((one.get("data", {}) as Dictionary).get("fixed", false)): _rolled.append(one.duplicate(true))
	return _rolled


func loot_contents() -> Array:
	var taken: Array = _state().get("taken", [])
	var left: Array = []
	var fill := _fill()
	for n: int in fill.size():
		if not taken.has(n): left.append((fill[n] as Dictionary).duplicate(true))
	return left


func loot_take(index: int) -> Dictionary:
	var state := _state()
	var taken: Array = (state.get("taken", []) as Array).duplicate()
	var seen := -1
	var fill := _fill()
	for n: int in fill.size():
		if taken.has(n): continue
		seen += 1
		if seen == index:
			taken.append(n)
			state["taken"] = taken
			_save(state)
			return (fill[n] as Dictionary).duplicate(true)
	return {}


# ---- the map's E loop --------------------------------------------------------------------------

## Only what the player is aiming at, within reach, with nothing solid in between. Returned
## shortened, so a container aimed at wins over a door that happens to be a little nearer.
func interaction_distance(actor: Node3D) -> float:
	if not is_instance_valid(actor) or not is_inside_tree(): return INF
	var eye := _eye(actor)
	var ray: Vector3 = eye[1]
	var from: Vector3 = eye[0]
	var hit := _ray_hit(from, ray)
	# Something low (a toolbox on the bottom shelf, a cupboard under the sink) is reached by
	# bending down, so the eye may be further from it than from a thing at chest height.
	var reach := LootApi.INTERACT_REACH
	if from.y - (global_position.y + size.y * 0.5) > 1.0: reach += 0.4
	if hit > reach: return INF
	var point := from + ray * maxf(hit - 0.04, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, point, 1)
	if actor is CollisionObject3D: query.exclude = [(actor as CollisionObject3D).get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty(): return INF
	# Two volumes on one line of sight (a toolbox on the bottom shelf, the shelving over it): the
	# one whose middle the eye is aimed at, and the smaller, wins, not merely the one the line
	# meets first.
	var off_centre := (global_position - from).cross(ray.normalized()).length()
	return hit * 0.35 + off_centre * 0.5 + size.length() * 0.1


func interaction_prompt(actor: Node3D) -> String:
	if not forced():
		var have := LootApi.tool_tier(actor)
		if have < lock_tier:
			return "%s · locked · needs a crowbar" % title
		return "Hold E  ·  prise open the %s" % title.to_lower()
	if not searched(): return "Hold E  ·  search the %s" % title.to_lower()
	var left := loot_contents()
	if left.is_empty(): return "%s · nothing left" % title
	var names := PackedStringArray()
	for one: Dictionary in left:
		var count := int(one.get("count", 1))
		names.append(_item_name(str(one.id)) + ("" if count <= 1 else " x%d" % count))
	return "E  ·  %s: %s" % [title, ", ".join(names)]


## The item's in-game name from part B's list when it is installed, else its id in words.
static func _item_name(id: String) -> String:
	const DB := "res://scripts/loot/items/item_db.gd"
	if ResourceLoader.exists(DB):
		var named := str(load(DB).title(id))
		if not named.is_empty(): return named
	return id.replace("_", " ")


func interact(actor: Node3D) -> bool:
	if not searched() or not forced(): return false
	LootApi.open_container(actor, self)
	return true


func hold_interact(actor: Node3D, delta: float) -> float:
	if searched() and forced(): return 0.0
	var now := Time.get_ticks_msec() / 1000.0
	if _last_hold < 0.0 or now - _last_hold > 0.25: _held = 0.0
	_last_hold = now
	var need := search_seconds
	if not forced():
		if LootApi.tool_tier(actor) < lock_tier: return 0.0
		need = LootApi.job_seconds(actor, job) + search_seconds
	_held += delta
	var done := clampf(_held / maxf(need, 0.05), 0.0, 1.0)
	if done < 1.0: return done
	_held = 0.0
	var state := _state()
	if not forced():
		LootApi.wear_tool(actor, job)
		LootApi.make_noise(actor, global_position, float(LootApi.NOISE.get("lock", 35.0)), &"loot_lock")
		state["opened"] = true
	state["searched"] = true
	_save(state)
	LootApi.open_container(actor, self)
	return 1.0


# ---- aiming ------------------------------------------------------------------------------------

## [where the eye is, which way it looks]: the camera if the actor's is current, else his head.
func _eye(actor: Node3D) -> Array:
	var camera := get_viewport().get_camera_3d()
	if camera != null and (camera == actor or actor.is_ancestor_of(camera)):
		return [camera.global_position, -camera.global_transform.basis.z]
	var head := actor.global_position + Vector3.UP * 1.6
	return [head, -actor.global_transform.basis.z]


## How far along the ray the volume is met, or INF.
func _ray_hit(from: Vector3, ray: Vector3) -> float:
	var inv := global_transform.affine_inverse()
	var o := inv * from
	var d := inv.basis * ray
	var h := size * 0.5
	var near := -INF
	var far := INF
	for axis: int in 3:
		if absf(d[axis]) < 0.000001:
			if o[axis] < -h[axis] or o[axis] > h[axis]: return INF
			continue
		var t0 := (-h[axis] - o[axis]) / d[axis]
		var t1 := (h[axis] - o[axis]) / d[axis]
		near = maxf(near, minf(t0, t1))
		far = minf(far, maxf(t0, t1))
	if near > far or far < 0.0: return INF
	return maxf(near, 0.0)
