extends SceneTree
## Rolling while prone (scripts/prone_roll.gd): onto a side, onto the back to look at the sky, and
## back onto the belly before crawling the way he looks.
##   godot --headless --path . --fixed-fps 60 --script res://tests/probe_prone_roll.gd
## The real player on a plain floor, driven by the same key events a person makes. The mouse is
## never captured. Prints PRONE_ lines and PRONE_DONE.

const ControllerInput := preload("res://scripts/shinrai_input.gd")
const Player := preload("res://scripts/player.gd")
const Roll := preload("res://scripts/prone_roll.gd")

var passed := 0
var failed := 0
var player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PRONE_%s %s" % ["PASS" if ok else "FAIL", what])


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


## A key press as the game sees one: the event, then the action held while `hold` ticks pass.
func _tap(action: String, hold := 3) -> void:
	var down := InputEventAction.new()
	down.action = "sr_" + action
	down.pressed = true
	Input.parse_input_event(down)
	await _ticks(hold)
	var up := InputEventAction.new()
	up.action = "sr_" + action
	up.pressed = false
	Input.parse_input_event(up)
	await _ticks(1)


func _keep_input() -> void:
	ControllerInput._focused = true
	ControllerInput._release_required = false
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _run() -> void:
	var yard := Node3D.new()
	root.add_child(yard)
	current_scene = yard
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	yard.add_child(floor_body)
	player = Player.new()
	player.test_input_override = true
	player.parkour_enabled = true
	player.position = Vector3(0, 0.05, 0)
	yard.add_child(player)
	physics_frame.connect(_keep_input)
	await _ticks(160)

	await _tap("prone")
	await _ticks(70)
	_check(player.prone, "Z lies him down")
	player.head.rotation.x = deg_to_rad(80.0)
	await _ticks(2)
	_check(rad_to_deg(player.head.rotation.x) <= Roll.BELLY_UP + 0.5, "on the belly he cannot look far up (%.0f degrees)" % rad_to_deg(player.head.rotation.x))
	var eye_belly: float = player.head.position.y
	var cam_x: float = player.camera.position.x

	await _tap("lean_left")
	await _ticks(30)
	_check(player.prone_roll.turn == -1 and absf(player.prone_roll.roll) > deg_to_rad(20.0), "Q rolls him onto his left side, the view tilted (%.0f degrees)" % rad_to_deg(player.prone_roll.roll))
	_check(absf(player.camera.position.x - cam_x) < 0.01, "and does not lean while lying down")

	await _tap("lean_left")
	await _ticks(45)
	_check(absi(player.prone_roll.turn) == 2 and absf(player.prone_roll.roll) < 0.02, "Q again rolls him onto his back (turn %d)" % player.prone_roll.turn)
	_check(rad_to_deg(player.head.rotation.x) >= Roll.BACK_LOOK - 2.0, "on his back he is looking up (%.0f degrees)" % rad_to_deg(player.head.rotation.x))
	player.head.rotation.x = deg_to_rad(88.0)
	await _ticks(2)
	_check(rad_to_deg(player.head.rotation.x) > 85.0, "and can look straight up at the sky (%.0f degrees)" % rad_to_deg(player.head.rotation.x))
	_check(player.head.position.y < eye_belly - 0.05, "his eyes are lower on his back (%.2f against %.2f)" % [player.head.position.y, eye_belly])

	# He can shoot from his back, a little wider.
	var spread_back: float = player._get_shot_spread()
	var before: int = player.ammo
	player._fire_requested = true
	await _ticks(6)
	_check(int(player.ammo) < before, "he can fire lying on his back (%d rounds)" % (before - int(player.ammo)))
	_check(player.prone_roll.spread_scale() > 1.1, "off the belly the shot goes %.0f %% wider" % ((player.prone_roll.spread_scale() - 1.0) * 100.0))

	# A move key rolls him back onto the belly first, then he crawls the way he looks.
	player.head.rotation.x = 0.4
	var start: Vector3 = player.global_position
	Input.action_press("sr_move_forward")
	await _ticks(10)
	var moved_while_rolling: float = Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	_check(player.prone_roll.turn == 0 and moved_while_rolling < 0.05, "a move key rolls him back onto his belly before he crawls (moved %.2f m meanwhile)" % moved_while_rolling)
	await _ticks(90)
	Input.action_release("sr_move_forward")
	var crawled := player.global_position - start
	var ahead: Vector3 = -player.global_transform.basis.z
	_check(player.prone_roll.on_belly() and Vector2(crawled.x, crawled.z).dot(Vector2(ahead.x, ahead.z)) > 0.4, "then crawls the way he is looking (%.2f m)" % Vector2(crawled.x, crawled.z).length())
	_check(rad_to_deg(player.head.rotation.x) <= Roll.BELLY_UP + 0.5, "back on his belly the look is limited again (%.0f degrees)" % rad_to_deg(player.head.rotation.x))

	# C rolls the other way round; getting up leaves nothing behind.
	await _tap("lean_right")
	await _ticks(30)
	_check(player.prone_roll.turn == 1, "C rolls him onto his right side")
	await _tap("prone")
	await _ticks(90)
	_check(not player.prone and player.prone_roll.turn == 0 and absf(player.prone_roll.roll) < 0.001, "getting up resets the roll")
	print("PRONE_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
