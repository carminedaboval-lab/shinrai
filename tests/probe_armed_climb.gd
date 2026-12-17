extends SceneTree
## The one-handed climb (parkour_moves.gd, ARMED_FROM): a wall between chest and neck is climbed
## with the left hand while the right keeps the gun up, aimed and firing; a lower or higher one is
## climbed with both hands and the gun put away, as before.
##   godot --headless --path . --fixed-fps 60 --script res://tests/probe_armed_climb.gd
## The real player on a plain floor. The mouse is never captured. Prints ARMED_ lines and ARMED_DONE.

const ControllerInput := preload("res://scripts/shinrai_input.gd")
const Player := preload("res://scripts/player.gd")
const Moves := preload("res://scripts/parkour/parkour_moves.gd")

var passed := 0
var failed := 0
var yard: Node3D
var player: CharacterBody3D
var wall: StaticBody3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("ARMED_%s %s" % ["PASS" if ok else "FAIL", what])


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _hold(action: String, on: bool) -> void:
	if on: Input.action_press("sr_" + action)
	else: Input.action_release("sr_" + action)


func _keep_input() -> void:
	ControllerInput._focused = true
	ControllerInput._release_required = false
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	yard.add_child(body)
	return body


func _run() -> void:
	yard = Node3D.new()
	root.add_child(yard)
	current_scene = yard
	_box(Vector3(0, -0.5, -20), Vector3(60, 1, 80))
	player = Player.new()
	player.test_input_override = true
	player.parkour_enabled = true
	player.position = Vector3(0, 0.05, 0)
	yard.add_child(player)
	physics_frame.connect(_keep_input)
	await _ticks(160)
	# Chest (1.15), mid (1.40) and neck (1.52) are one-handed; over the head (1.70, 2.10) and
	# under the chest (0.95) are not.
	var aimed_ticks := 0
	for high: float in [1.40, 1.15, 1.52, 1.70, 2.10, 0.95]:
		var took: int = await _climb(high)
		if high == 1.40: aimed_ticks = took
	# The same wall without aiming: aiming slows the climb by 18 %, so it takes about 1.22 as long.
	var plain_ticks: int = await _climb(1.40, false)
	var ratio := float(aimed_ticks) / maxf(float(plain_ticks), 1.0)
	_check(ratio > 1.10 and ratio < 1.30, "aiming makes the climb slower: %d ticks against %d, %.2f times as long" % [aimed_ticks, plain_ticks, ratio])
	await _hang_and_aim()
	await _spring()
	await _slide_with_gun()
	await _roof_footing()
	print("ARMED_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


## Walks at a wall `high` tall, aim held, presses jump at it and watches the climb.
func _climb(high: float, aim := true) -> int:
	if is_instance_valid(wall): wall.queue_free()
	wall = _box(Vector3(0, high * 0.5, -1.6), Vector3(4, high, 2.0))
	for action: String in ["aim", "fire", "jump", "move_forward"]: _hold(action, false)
	player.global_position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	player.stamina = player.max_stamina
	player.ammo = 30
	await _ticks(40)
	var one_handed: bool = high >= Moves.ARMED_FROM and high <= Moves.ARMED_TO
	_hold("move_forward", true)
	await _ticks(6)
	_hold("jump", true)
	await _ticks(2)
	_hold("jump", false)
	var started := false
	var armed_seen := false
	var aimed_in := 0.0
	var gun_away := 0.0
	var spread_ratio := 0.0
	var recoil_ratio := 0.0
	var fired := 0
	var ammo_before: int = player.ammo
	var two_handed_start := false
	var drawn_at := -1
	var took := 0
	for i: int in 150:
		await _ticks(1)
		if not player.mantle_active:
			if started: break
			continue
		took += 1
		if not started:
			started = true
			# It starts with both hands and the gun going away; aim is pressed a moment later.
			two_handed_start = not player._armed_climb()
			if aim: _hold("aim", true)
		if player._armed_climb() and drawn_at < 0: drawn_at = i
		if player._armed_climb():
			armed_seen = true
			aimed_in = maxf(aimed_in, player._aim_weight())
			gun_away = maxf(gun_away, player.parkour.stow)
			if i == 14:
				spread_ratio = player.parkour.armed_spread
				recoil_ratio = player.parkour.armed_recoil
				_hold("fire", true)
			if i == 20: _hold("fire", false)
		else:
			gun_away = maxf(gun_away, player.parkour.stow)
	_hold("fire", false)
	_hold("move_forward", false)
	_hold("aim", false)
	fired = ammo_before - int(player.ammo)
	var where := "%.2f m wall%s" % [high, "" if aim else ", not aimed"]
	_check(started, "%s: a climb starts" % where)
	if not aim:
		_check(not armed_seen, "%s: stays two-handed" % where)
		await _ticks(40)
		return took
	if one_handed:
		var edge: Dictionary = player.parkour.edge
		_check(armed_seen, "%s: climbed with one hand (%s; left hand held %s, top %.2f)" % [where, player.parkour.last_move, edge.get("left", {}).get("held", "?"), float(edge.get("top_y", NAN))])
		_check(two_handed_start, "%s: it starts with both hands" % where)
		_check(aimed_in > 0.9, "%s: aim pressed on the way up brings the gun to the eye (aim %.2f, drawn on tick %d)" % [where, aimed_in, drawn_at])
		_check(fired > 0, "%s: it fires during the climb (%d rounds)" % [where, fired])
		_check(spread_ratio >= 1.22 - 0.001 and spread_ratio <= 1.27 + 0.001, "%s: spread %.0f %% wider (22 to 27)" % [where, (spread_ratio - 1.0) * 100.0])
		_check(recoil_ratio >= 1.07 - 0.001 and recoil_ratio <= 1.14 + 0.001, "%s: recoil %.0f %% harder (7 to 14)" % [where, (recoil_ratio - 1.0) * 100.0])
	else:
		_check(not armed_seen and fired == 0, "%s: both hands, the gun put away, nothing fired though aim was held (%d rounds)" % [where, fired])
	await _ticks(40)
	_check(player.collision_layer != 0 and not player.mantle_active, "%s: on top with collision back" % where)
	_check(not player.parkour.armed, "%s: the one-handed state is over" % where)
	return took


func _reset_at(at: Vector3) -> void:
	for action: String in ["aim", "fire", "jump", "move_forward", "sprint"]: _hold(action, false)
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	player.stamina = player.max_stamina
	player.ammo = 30
	await _ticks(40)


## Up a 2.1 m wall, jump pressed again once the chest is at the edge: he springs off the top.
func _spring() -> void:
	if is_instance_valid(wall): wall.queue_free()
	wall = _box(Vector3(0, 1.05, -1.6), Vector3(4, 2.1, 2.0))
	await _reset_at(Vector3(0, 0.05, 0))
	_hold("move_forward", true)
	await _ticks(6)
	_hold("jump", true)
	await _ticks(2)
	_hold("jump", false)
	var sprung := false
	var rose := 0.0
	for i: int in 120:
		await _ticks(1)
		var marks: Dictionary = player.parkour.marks
		if player.mantle_active and marks.has("turn") and player.mantle_elapsed >= float(marks.turn) + 0.02 and not sprung:
			_hold("jump", true)
			await _ticks(2)
			_hold("jump", false)
			sprung = true
			rose = player.velocity.y
			break
	_hold("move_forward", false)
	_check(sprung and player.parkour.last_move == "climb jump" and not player.mantle_active and player.collision_layer != 0, "a second jump at the top springs off the climb (%s)" % player.parkour.last_move)
	_check(rose > 4.0, "and leaves on a jump, up %.1f m/s" % rose)
	for i: int in 120:
		await _ticks(1)
		if player.is_on_floor(): break
	_check(player.is_on_floor(), "and comes down on its feet (at %.2f)" % player.global_position.y)


## A slide at a run: the gun stays in his hands, he can aim and fire during it.
func _slide_with_gun() -> void:
	if is_instance_valid(wall): wall.queue_free()
	await _reset_at(Vector3(0, 0.05, 10))
	_hold("move_forward", true)
	# (Sprint is the Shift key or the pad's toggle, not an action: the toggle is set.)
	player._controller_sprint = true
	await _ticks(70)
	player._controller_crouch = true
	await _ticks(2)
	var slid: bool = player.parkour.timed() == "slide"
	_hold("aim", true)
	var aimed := 0.0
	var stowed := 0.0
	var before: int = player.ammo
	for i: int in 40:
		await _ticks(1)
		if player.parkour.timed() != "slide": break
		aimed = maxf(aimed, player._aim_weight())
		stowed = maxf(stowed, player.parkour.stow)
		if i == 14: player._fire_requested = true
	player._controller_crouch = false
	_hold("aim", false)
	_hold("sprint", false)
	_hold("move_forward", false)
	_check(slid, "crouch at a sprint slides")
	_check(stowed < 0.05 and aimed > 0.6, "the gun stays in his hands and comes up to aim during the slide (aim %.2f, put away %.2f)" % [aimed, stowed])
	_check(int(player.ammo) < before, "and fires during it (%d rounds)" % (before - int(player.ammo)))
	await _ticks(60)


## On a 25 degree roof he is a little slower and has a little less grip; on the flat, as before.
func _roof_footing() -> void:
	var ramp := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 0.2, 14)
	shape.shape = box
	ramp.add_child(shape)
	ramp.rotation.x = deg_to_rad(25.0)
	ramp.position = Vector3(20, 2.5, -2)
	yard.add_child(ramp)
	await _reset_at(Vector3(20, 0.05, 12))
	_hold("move_forward", true)
	var flat_pace := 0.0
	var roof_pace := 0.0
	var incline := 0.0
	var on_roof := 0
	for i: int in 260:
		await _ticks(1)
		var pace: float = Vector2(player.velocity.x, player.velocity.z).length()
		if player._incline() > 0.3:
			incline = maxf(incline, player._incline())
			on_roof += 1
			# (Read once he has been on it a moment: the first step still carries the flat's pace.)
			if on_roof == 30: roof_pace = pace
		elif player.global_position.z > 6.0 and i > 40:
			flat_pace = maxf(flat_pace, pace)
	_hold("move_forward", false)
	ramp.queue_free()
	_check(incline > 0.5, "a 25 degree roof is felt as an incline (%.2f)" % incline)
	_check(roof_pace > 0.5 and roof_pace < flat_pace * 0.97, "and walked a little slower than the flat (%.2f against %.2f m/s)" % [roof_pace, flat_pace])
	await _ticks(30)


## Up a 2.1 m wall: crouch while the hands are on the edge stops the climb in a hang; aim brings
## the gun up in the free hand and it fires; jump then climbs on to the top.
func _hang_and_aim() -> void:
	if is_instance_valid(wall): wall.queue_free()
	wall = _box(Vector3(0, 1.05, -1.6), Vector3(4, 2.1, 2.0))
	for action: String in ["aim", "fire", "jump", "move_forward"]: _hold(action, false)
	player.global_position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	player.stamina = player.max_stamina
	player.ammo = 30
	await _ticks(40)
	_hold("move_forward", true)
	await _ticks(6)
	_hold("jump", true)
	await _ticks(2)
	_hold("jump", false)
	_hold("move_forward", false)
	var hung := false
	for i: int in 90:
		await _ticks(1)
		var marks: Dictionary = player.parkour.marks
		if player.mantle_active and marks.has("hands") and player.mantle_elapsed >= float(marks.hands) + 0.02:
			# (Crouch here is read from the key or the pad's toggle: the pad's is set, as a press.)
			player._controller_crouch = true
			await _ticks(3)
			player._controller_crouch = false
			hung = player.parkour.show == "hang"
			break
	_check(hung, "2.10 m wall: crouch at the edge stops the climb in a hang (%s)" % player.parkour.show)
	await _ticks(60)
	_check(player.mantle_active and player.parkour.show == "hang", "2.10 m wall: still hanging a second later")
	var y_hang: float = player.global_position.y
	_hold("aim", true)
	await _ticks(45)
	_check(player._armed_climb() and player._aim_weight() > 0.9, "2.10 m wall: aim from the hang brings the gun to the eye (aim %.2f)" % player._aim_weight())
	_check(is_equal_approx(player.parkour.armed_spread, Moves.ARMED_SPREAD.y) and is_equal_approx(player.parkour.armed_recoil, Moves.ARMED_RECOIL.y), "2.10 m wall: hanging one-handed takes the top of the penalty (spread %.2f, recoil %.2f)" % [player.parkour.armed_spread, player.parkour.armed_recoil])
	var before: int = player.ammo
	_hold("fire", true)
	await _ticks(8)
	_hold("fire", false)
	_check(int(player.ammo) < before and absf(player.global_position.y - y_hang) < 0.05, "2.10 m wall: fires from the hang and stays hanging (%d rounds)" % (before - int(player.ammo)))
	_hold("aim", false)
	await _ticks(20)
	_hold("jump", true)
	await _ticks(4)
	_hold("jump", false)
	for i: int in 200:
		await _ticks(1)
		if not player.mantle_active: break
	await _ticks(20)
	_check(not player.mantle_active and player.global_position.y > 2.0 and player.collision_layer != 0, "2.10 m wall: jump climbs on from the hang to the top (feet %.2f)" % player.global_position.y)
