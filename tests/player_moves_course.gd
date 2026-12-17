extends RefCounted
## The course both player-move tests use: one lane for each move, every size stated, and the
## keys a person would press on it. The real player (scripts/player.gd) is driven through real
## key events, so what is tested is what the keyboard does.

const Player := preload("res://scripts/player.gd")
const LANE := 14.0

## size and at of each box are in the lane's own space: the run goes toward -z from start.
## press: where (z) jump is tapped; crouch: where crouch goes down; wait: seconds before moving.
const LANES: Array[Dictionary] = [
	{"id": "jump", "expect": "jump", "start": Vector3(0, 0.02, 0), "go": false, "press_at": 0.4, "time": 1.5, "boxes": []},
	{"id": "running_jump", "expect": "running jump", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -5.0, "time": 2.4, "boxes": []},
	{"id": "heavy_landing", "expect": "heavy landing", "free": true, "start": Vector3(0, 2.62, 0), "time": 2.6, "boxes": [[Vector3(4, 2.6, 6), Vector3(0, 1.3, 0)]]},
	{"id": "roll", "expect": "roll", "free": true, "start": Vector3(0, 2.62, 0), "sprint": true, "crouch": -3.4, "uncrouch": -8.0, "time": 2.4, "boxes": [[Vector3(4, 2.6, 6), Vector3(0, 1.3, 0)]]},
	{"id": "hurdle", "expect": "hurdle", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -4.8, "time": 2.4, "keeps": 5.8, "past": -7.0, "boxes": [[Vector3(4, 0.5, 0.1), Vector3(0, 0.25, -6.0)]]},
	{"id": "speed_vault", "expect": "speed vault", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -4.5, "time": 2.4, "keeps": 5.2, "past": -7.0, "boxes": [[Vector3(5, 0.9, 0.15), Vector3(0, 0.45, -6.0)]]},
	{"id": "step_vault", "expect": "step vault", "start": Vector3(0, 0.02, 0), "press": -4.0, "time": 3.6, "past": -5.6, "boxes": [[Vector3(5, 0.9, 0.15), Vector3(0, 0.45, -5.0)]]},
	{"id": "kong_vault", "expect": "kong vault", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -4.2, "time": 2.4, "keeps": 5.0, "past": -7.2, "boxes": [[Vector3(4, 1.0, 0.7), Vector3(0, 0.5, -6.0)]]},
	{"id": "step_up", "expect": "step-up", "start": Vector3(0, 0.02, 0), "press": -3.2, "time": 2.6, "feet": 1.0, "boxes": [[Vector3(4, 1.0, 4.0), Vector3(0, 0.5, -6.0)]]},
	{"id": "stride_up", "expect": "stride up", "start": Vector3(0, 0.02, 0), "press": -3.2, "time": 2.4, "feet": 0.5, "boxes": [[Vector3(4, 0.5, 4.0), Vector3(0, 0.25, -6.0)]]},
	{"id": "climb_up", "expect": "climb-up", "start": Vector3(0, 0.02, 0), "press": -2.9, "time": 3.4, "feet": 2.3, "boxes": [[Vector3(4, 2.3, 4.0), Vector3(0, 1.15, -6.0)]]},
	{"id": "wall_run", "expect": "wall run", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -5.2, "time": 3.6, "feet": 2.8, "boxes": [[Vector3(4, 2.8, 4.0), Vector3(0, 1.4, -9.0)]]},
	{"id": "ledge_catch", "expect": "ledge catch", "start": Vector3(0, 1.22, 0), "sprint": true, "press": -4.6, "time": 3.6, "feet": 3.2, "boxes": [[Vector3(4, 1.2, 10.0), Vector3(0, 0.6, 0.0)], [Vector3(4, 3.2, 4.0), Vector3(0, 1.6, -8.8)]]},
	# Chest to neck: it starts with both hands, aim is pressed on the way up (in the capture only),
	# and the rest is climbed one-handed with the gun at the eye.
	{"id": "armed_climb", "expect": "climb-up", "start": Vector3(0, 0.02, 0), "press": -2.9, "time": 3.0, "feet": 1.4, "aim_at": 0.16, "fire_at": 0.42, "boxes": [[Vector3(4, 1.4, 4.0), Vector3(0, 0.7, -6.0)]]},
	# Up a 2.1 m wall, stopped on the hang by crouch, then aimed and fired from there (capture only).
	{"id": "hang_aim", "expect": "climb-up", "also": "hang", "start": Vector3(0, 0.02, 0), "press": -2.9, "time": 4.0, "feet": 0.0, "crouch_since": 0.30, "aim_at": 0.9, "fire_at": 1.6, "hold_for": 2.4, "boxes": [[Vector3(4, 2.1, 4.0), Vector3(0, 1.05, -6.0)]]},
	{"id": "climb_over","expect": "climb-up", "start": Vector3(0, 0.02, 0), "press": -2.9, "time": 3.2, "past": -4.4, "feet": 0.0, "boxes": [[Vector3(5, 1.8, 0.15), Vector3(0, 0.9, -4.0)]]},
	{"id": "slide", "expect": "slide", "start": Vector3(0, 0.02, 0), "sprint": true, "crouch": -4.6, "uncrouch": -6.0, "time": 2.6, "past": -7.5, "boxes": [[Vector3(5, 1.1, 0.3), Vector3(0, 1.55, -6.6)]]},
	{"id": "hang", "expect": "ledge catch", "start": Vector3(0, 3.02, 0), "go": false, "back": true, "crouch_at": 0.2, "uncrouch_at": 2.4, "press_at": 2.9, "time": 5.0, "feet": 3.0, "also": "hang", "boxes": [[Vector3(4, 3.0, 4.0), Vector3(0, 1.5, -1.0)]]},
	{"id": "hang_drop", "expect": "hang", "start": Vector3(0, 3.02, 0), "go": false, "back": true, "crouch_at": 0.2, "uncrouch_at": 2.4, "recrouch_at": 2.8, "stop_at": 2.3, "time": 4.6, "feet": 0.0, "boxes": [[Vector3(4, 3.0, 4.0), Vector3(0, 1.5, -1.0)]]},
	{"id": "car_bonnet", "expect": "step-up", "start": Vector3(0, 0.02, 0), "press": -2.4, "time": 2.4, "feet": 0.95, "boxes": [[Vector3(1.8, 0.95, 1.1), Vector3(0, 0.475, -4.2)], [Vector3(1.6, 1.45, 2.6), Vector3(0, 0.725, -6.05)]]},
	{"id": "early_press", "expect": "speed vault", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -5.75, "time": 2.6, "past": -9.0, "keeps": 5.0, "boxes": [[Vector3(5, 0.9, 0.15), Vector3(0, 0.45, -8.2)]]},
	{"id": "close_press", "expect": "speed vault", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -7.1, "time": 2.6, "past": -9.0, "boxes": [[Vector3(5, 0.9, 0.15), Vector3(0, 0.45, -8.2)]]},
	{"id": "oblique", "expect": "speed vault", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -5.0, "time": 2.4, "past": -7.0, "boxes": [[Vector3(9, 0.9, 0.15), Vector3(0, 0.45, -6.5), 32.0]]},
	{"id": "late_jump", "expect": "running jump", "start": Vector3(0, 1.22, 0), "sprint": true, "press": -5.28, "time": 2.2, "boxes": [[Vector3(4, 1.2, 10.0), Vector3(0, 0.6, 0.0)]]},
	{"id": "too_high", "expect": "running jump", "never": "wall run", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -5.4, "time": 2.4, "feet": 0.0, "boxes": [[Vector3(4, 3.5, 4.0), Vector3(0, 1.75, -9.0)]]},
	{"id": "no_room", "expect": "jump", "never": "step-up", "start": Vector3(0, 0.02, 0), "press": -2.9, "time": 2.0, "feet": 0.0, "boxes": [[Vector3(4, 1.0, 4.0), Vector3(0, 0.5, -6.0)], [Vector3(4, 1.8, 5.0), Vector3(0, 2.6, -6.0)]]},
	{"id": "railing_balcony", "expect": "wall run", "start": Vector3(0, 0.02, 0), "sprint": true, "press": -5.2, "time": 3.8, "past": -7.4, "feet": 1.6, "boxes": [[Vector3(4, 1.6, 1.6), Vector3(0, 0.8, -7.8)], [Vector3(4, 1.1, 0.06), Vector3(0, 2.15, -7.05)], [Vector3(4, 0.2, 1.8), Vector3(0, 4.3, -7.8)]]},
]


static func key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code as Key
	event.physical_keycode = code as Key
	event.pressed = down
	Input.parse_input_event(event)


static func let_go() -> void:
	for code: int in [KEY_W, KEY_S, KEY_SHIFT, KEY_CTRL, KEY_SPACE]: key(code, false)
	Input.flush_buffered_events()


## The keys for this moment on this lane. `state` remembers the tap. Called once a tick.
static func drive(lane: Dictionary, state: Dictionary, z: float, t: float) -> void:
	key(KEY_W, bool(lane.get("go", true)) and t > 0.1 and not state.get("stop", false))
	key(KEY_S, bool(lane.get("back", false)) and t > 0.5 and t < float(lane.get("stop_at", 2.3)))
	key(KEY_SHIFT, bool(lane.get("sprint", false)) and t > 0.1)
	var tap := false
	if not state.get("tapped", false) and ((lane.has("press") and z <= float(lane.press)) or (lane.has("press_at") and t >= float(lane.press_at))):
		state.tapped = true
		state.tap_time = t
	if state.get("tapped", false) and t - float(state.tap_time) < 0.10: tap = true
	key(KEY_SPACE, tap)
	var crouch := false
	if lane.has("crouch"): crouch = z <= float(lane.crouch) and z > float(lane.get("uncrouch", -999.0))
	if lane.has("crouch_at"): crouch = t >= float(lane.crouch_at) and t < float(lane.get("uncrouch_at", 999.0))
	if lane.has("recrouch_at") and t >= float(lane.recrouch_at) and t < float(lane.recrouch_at) + 0.15: crouch = true
	key(KEY_CTRL, crouch)
	Input.flush_buffered_events()


static func box(parent: Node3D, size: Vector3, at: Vector3, turn: float, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	body.add_child(node)
	if material != null:
		var mesh := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = size
		mesh.mesh = cube
		mesh.material_override = material
		body.add_child(mesh)
	parent.add_child(body)
	body.position = at
	body.rotation.y = deg_to_rad(turn)
	return body


static func build(parent: Node3D, only: Array, wall: Material, ground: Material) -> void:
	var wide := LANE * float(LANES.size())
	var floor_body := box(parent, Vector3(wide + 40.0, 1, 80), Vector3(wide * 0.5, -0.5, -10), 0.0, ground)
	floor_body.add_to_group("course_ground")
	for n: int in LANES.size():
		if not only.is_empty() and not only.has(LANES[n].id): continue
		for part: Array in LANES[n].boxes:
			box(parent, part[0], (part[1] as Vector3) + Vector3(LANE * float(n), 0, 0), float(part[2]) if part.size() > 2 else 0.0, wall)


static func player(parent: Node3D) -> CharacterBody3D:
	var body: CharacterBody3D = Player.new()
	body.test_input_override = true
	body.parkour_enabled = true
	parent.add_child(body)
	return body


static func place(body: CharacterBody3D, lane: int) -> void:
	let_go()
	body.reset_survival()
	body.global_position = (LANES[lane].start as Vector3) + Vector3(LANE * float(lane), 0, 0)
	body.velocity = Vector3.ZERO
	body.rotation = Vector3.ZERO
	body.head.rotation = Vector3.ZERO
