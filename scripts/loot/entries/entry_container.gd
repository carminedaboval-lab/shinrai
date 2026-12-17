extends Node3D
## A searchable piece of furniture in one of part C's open top-floor rooms (a chest of drawers, a
## shelf of cartons). It keeps the loot slice's container contract (scripts/loot/loot_api.gd), so
## part B's screen opens it like any of part A's: loot_key, loot_title, loot_contents, loot_take,
## lock_tier. Its contents are rolled once from its own dice (LootApi.dice_for) and what has been
## taken is kept in the session's state store.
##
## Its origin is the middle of the furniture's front face at the height a hand goes in; `reach_box`
## is the furniture's size, for the reach test. Hold E to search (SEARCH_SECONDS), then the
## contents are shown.

const LootApi := preload("res://scripts/loot/loot_api.gd")

## (default) Seconds of holding E to go through it.
const SEARCH_SECONDS := 1.2
const HOLD_GAP_TICKS := 2

var lock_tier := LootApi.TIER_NONE
var key := ""
var title := "Drawers"
var rolled: Array = []
## Its stock table ([id, chance, most]), for a fresh roll when it respawns (LootApi.respawn_tick).
var table: Array = []
var _rolled_gen := 0
var _refill: Array = []
var reach_box := Vector3(0.8, 1.0, 0.45)
var _held := 0.0
var _hold_frame := -1000


func setup(state_key: String, label: String, items: Array, size: Vector3) -> void:
	key = state_key
	title = label
	rolled = items
	reach_box = size
	name = "Container_%s" % label.replace(" ", "_")
	add_to_group(LootApi.GROUP_TARGETS)
	add_to_group(LootApi.GROUP_CONTAINERS)


func _ready() -> void:
	# For the respawn rule: the store needs to know where this container stands.
	LootApi.note_place(key, global_position)


func loot_key() -> String:
	return key


## What it holds in its present fill: as rolled, or after a respawn a fresh roll of its table from
## its own seed and generation.
func _fill() -> Array:
	var generation := LootApi.generation(key)
	if generation == 0: return rolled
	if _rolled_gen != generation:
		_rolled_gen = generation
		_refill = []
		var roll := LootApi.refill_dice(key)
		for row: Array in table:
			if roll.randf() < float(row[1]):
				_refill.append(LootApi.item(str(row[0]), 1 + roll.randi() % int(row[2])))
	return _refill


func loot_title() -> String:
	return title


func _taken() -> Array:
	return (LootApi.get_state(key, {}) as Dictionary).get("taken", [])


func searched() -> bool:
	return bool((LootApi.get_state(key, {}) as Dictionary).get("searched", false))


## What is still in it, in the item shape LootApi.item() makes.
func loot_contents() -> Array:
	var left: Array = []
	var taken := _taken()
	var fill := _fill()
	for i: int in fill.size():
		if not taken.has(i): left.append((fill[i] as Dictionary).duplicate(true))
	return left


## Removes the index-th of loot_contents() and returns it ({} if there is none).
func loot_take(index: int) -> Dictionary:
	var taken := _taken().duplicate()
	var seen := 0
	var fill := _fill()
	for i: int in fill.size():
		if taken.has(i): continue
		if seen == index:
			taken.append(i)
			var kept: Dictionary = (LootApi.get_state(key, {}) as Dictionary).duplicate()
			kept["taken"] = taken
			LootApi.set_state(key, kept)
			return (fill[i] as Dictionary).duplicate(true)
		seen += 1
	return {}


func interaction_distance(actor: Node3D) -> float:
	if not is_instance_valid(actor) or not is_inside_tree(): return INF
	var eye := to_local(actor.global_position + Vector3.UP * 1.5)
	if eye.z < -0.1: return INF          # from behind it
	var half := reach_box * 0.5
	var near := Vector3(clampf(eye.x, -half.x, half.x), clampf(eye.y, -reach_box.y + 0.1, 0.4), clampf(eye.z, -reach_box.z, 0.0))
	var gap := eye.distance_to(near)
	return gap if gap <= LootApi.INTERACT_REACH + 0.2 else INF


func interaction_prompt(_actor: Node3D) -> String:
	if searched():
		return "E  ·  Look in the %s%s" % [title.to_lower(), "" if not loot_contents().is_empty() else " (nothing left)"]
	return "Hold E  ·  Search the %s" % title.to_lower()


func interact(actor: Node3D) -> bool:
	if not searched(): return false
	LootApi.open_container(actor, self)
	return true


func hold_interact(actor: Node3D, delta: float) -> float:
	if searched() or interaction_distance(actor) == INF: return 0.0
	var frame := Engine.get_physics_frames()
	if frame - _hold_frame > HOLD_GAP_TICKS: _held = 0.0
	_hold_frame = frame
	_held += delta
	if _held < SEARCH_SECONDS: return _held / SEARCH_SECONDS
	var kept: Dictionary = (LootApi.get_state(key, {}) as Dictionary).duplicate()
	kept["searched"] = true
	LootApi.set_state(key, kept)
	LootApi.open_container(actor, self)
	return 1.0
