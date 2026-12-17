extends StaticBody3D
## One board nailed over a ground-floor door or window of a boarded-up house (part C of the loot
## slice). It is solid (a body cannot get past it, nor through broken glass behind it) and takes
## bullets. With a crowbar it is prised off: hold E for LootApi.job_seconds("board"); it creaks
## and squeals while it is worked (LootApi.NOISE.board_pry) and bangs when it comes away
## (NOISE.board_off), costs the bar one board's wear (LootApi.WEAR.board), then falls off the wall
## as a loose board and lies where it lands.
##
## A half-prised board stays half out: letting go keeps how far the nails have come.
## A board with another nailed over it cannot be got at until that one is off.
## Map 1's own E loop finds it (group building_access_targets) and calls the four methods below.

const LootApi := preload("res://scripts/loot/loot_api.gd")
const BoardSet := preload("res://scripts/loot/entries/board_set.gd")

## (default) A hold counts as let go when it misses this many physics ticks.
const HOLD_GAP_TICKS := 2
## (default) Seconds between creaks while a board is worked.
const PRY_NOISE_EVERY := 0.8
## How far the near end comes away from the wall as the nails come out, metres.
const LIFT := 0.035

var entries: Node        # loot_entries_install.gd: told when this board comes off
var board: Dictionary    # board_set.gd's record
var key := ""
var progress := 0.0
var mesh_node: MeshInstance3D
var _hold_frame := -1000
var _noise_at := 0.0
## Which end the claw went in at: the end nearer the player when the work began (+1 or -1).
var _end := 1.0


func setup(owner_entries: Node, record: Dictionary, mesh: ArrayMesh) -> void:
	entries = owner_entries
	board = record
	key = LootApi.key_for(int(record.box), str(record.slot))
	name = "Board_%s" % str(record.slot)
	transform = record.xf
	collision_layer = 1
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(record.length), float(record.wide), BoardSet.THICK)
	shape.shape = box
	shape.position = Vector3(0, 0, BoardSet.THICK * 0.5)
	add_child(shape)
	mesh_node = MeshInstance3D.new()
	mesh_node.name = "Mesh"
	mesh_node.mesh = mesh
	add_child(mesh_node)
	var kept: Dictionary = LootApi.get_state(key, {})
	progress = float(kept.get("progress", 0.0))
	_end = float(kept.get("end", 1.0))
	_pose()
	add_to_group(LootApi.GROUP_TARGETS)
	add_to_group(LootApi.GROUP_BOARDS)


func blocked() -> bool:
	return entries != null and entries.board_blocked(board)


## Eye to the nearest point of the board, if the actor is outside the house in front of it.
func interaction_distance(actor: Node3D) -> float:
	if not is_instance_valid(actor) or not is_inside_tree(): return INF
	var feet := to_local(actor.global_position)
	if feet.z < -0.05: return INF        # from inside the house nobody pries a board off the outside
	var half := Vector2(float(board.length) * 0.5, float(board.wide) * 0.5)
	# The nearest point of the board to a hand at chest or eye height, whichever is nearer.
	var best := INF
	for lift: float in [0.9, 1.5]:
		var hand := to_local(actor.global_position + Vector3.UP * lift)
		var near := Vector3(clampf(hand.x, -half.x, half.x), clampf(hand.y, -half.y, half.y), BoardSet.THICK)
		best = minf(best, hand.distance_to(near))
	if best > LootApi.INTERACT_REACH: return INF
	# The board the player looks at wins over one beside it, and a free one over a covered one.
	var camera := actor.get("camera") as Camera3D
	if camera != null:
		var from := camera.global_position
		var ahead := -camera.global_basis.z
		var middle := global_transform * Vector3(0, 0, BoardSet.THICK)
		var off := (middle - from) - ahead * (middle - from).dot(ahead)
		best += minf(off.length(), 1.0) * 0.5
	if blocked(): best += 0.6
	return best


func interaction_prompt(actor: Node3D) -> String:
	if blocked(): return "Another board is nailed over this one  ·  prise that off first"
	if LootApi.tool_tier(actor) < LootApi.TIER_CROWBAR: return "Boarded up  ·  the boards need prising off with a crowbar"
	var left: int = entries.boards_left(board) if entries != null else 1
	return "Hold E  ·  Prise the board off  (%d on this %s)" % [left, "door" if str(board.opening).begins_with("d_") else "window"]


func interact(_actor: Node3D) -> bool:
	return false


## Every physics tick E is held on this board. 0..1, 1 when it comes off.
func hold_interact(actor: Node3D, delta: float) -> float:
	if blocked() or LootApi.tool_tier(actor) < LootApi.TIER_CROWBAR or interaction_distance(actor) == INF: return 0.0
	var frame := Engine.get_physics_frames()
	if frame - _hold_frame > HOLD_GAP_TICKS:
		_noise_at = 0.0
		if progress <= 0.0:
			# The claw goes in at the end nearer the player.
			_end = 1.0 if to_local(actor.global_position).x >= 0.0 else -1.0
	_hold_frame = frame
	var seconds := maxf(LootApi.job_seconds(actor, "board"), 0.2)
	var worked := progress * seconds
	if worked >= _noise_at:
		_noise_at = worked + PRY_NOISE_EVERY
		LootApi.make_noise(self, global_position, float(LootApi.NOISE.board_pry), &"board_pry")
	progress = minf(progress + delta / seconds, 1.0)
	LootApi.set_state(key, {"progress": progress, "end": _end})
	_pose()
	if progress < 1.0: return progress
	LootApi.make_noise(self, global_position, float(LootApi.NOISE.board_off), &"board_off")
	var whole := LootApi.wear_tool(actor, "board")
	if entries != null: entries.board_off(self, actor, whole)
	return 1.0


## The board as far out as its nails have come: the near end lifts off the wall first.
func _pose() -> void:
	if mesh_node == null: return
	mesh_node.transform = lift_pose(board, progress, _end)


## Where a board that is `progress` prised off at end `end` lies, in its own frame: turned about
## its far end, which is still nailed. (The far-off look draws it the same way.)
static func lift_pose(record: Dictionary, prised: float, end: float) -> Transform3D:
	var lift := LIFT * smoothstep(0.0, 1.0, prised)
	var length := float(record.length)
	var angle := atan2(lift, length) * end
	var pivot := Vector3(-end * length * 0.5, 0, 0)
	return Transform3D(Basis(Vector3.UP, -angle), Vector3.ZERO).translated_local(-pivot).translated(pivot)
