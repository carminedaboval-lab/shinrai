extends Node3D
## The door out of an open top-floor room (part C of the loot slice) to the rest of the building,
## which is not built: it will not open, and says why. Something heavy fell against it on the other
## side when the building was left, so it gives a few millimetres and no more. Origin: the middle of
## the leaf's foot, +z into the room.

const LootApi := preload("res://scripts/loot/loot_api.gd")

const REACH := 1.8


func _ready() -> void:
	add_to_group(LootApi.GROUP_TARGETS)


func interaction_distance(actor: Node3D) -> float:
	if not is_instance_valid(actor): return INF
	var at := to_local(actor.global_position)
	if at.z < 0.0 or absf(at.y) > 1.0: return INF
	var gap := Vector2(at.x, at.z).length()
	return gap if gap <= REACH else INF


func interaction_prompt(_actor: Node3D) -> String:
	return "The door gives a few millimetres and stops  ·  something heavy has fallen against it on the other side"


func interact(_actor: Node3D) -> bool:
	return false
