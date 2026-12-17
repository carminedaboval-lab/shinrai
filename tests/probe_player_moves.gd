extends SceneTree
## The real player's jumping and climbing, on a course whose every size is known.
##   godot --headless --path . --fixed-fps 60 --script res://tests/probe_player_moves.gd
##   ... -- --only=speed_vault,slide
##   ... -- --map     on Map 1 itself instead: he runs at whatever stands round him, all over the city
##
## For every move: it is the one that was called for, the body's capsule and the eyes are in
## nothing solid on any tick, the first motion shows within two ticks, stamina is charged,
## collision, capsule, view and gun are back afterwards, the run is kept where it should be, the
## hands meet their edges and no wrist is folded. Then every move is cut short at random moments
## by a stun, a death, fly mode, a redeploy and being moved elsewhere.

const Course := preload("res://tests/player_moves_course.gd")

var passed := 0
var failed := 0
var yard: Node3D
var body: CharacterBody3D


func _check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("MOVES_%s %s" % ["PASS" if ok else "FAIL", what])


func _in_solid(shape: Shape3D, at: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = at
	query.collision_mask = 3
	query.margin = 0.0
	query.exclude = [body.get_rid()]
	var ground := get_first_node_in_group("course_ground") as StaticBody3D
	if ground != null: query.exclude = [body.get_rid(), ground.get_rid()]
	return not body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _body_in_solid() -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = body.body_capsule.radius - 0.002
	# (The ground is left out: a fast fall sinks into it for one tick, with or without climbing.
	# So is the last of the capsule's foot, for the tops he stands on.)
	shape.height = maxf(body.body_capsule.height - 0.03, shape.radius * 2.0)
	var inside := _in_solid(shape, body.body_collision.global_transform.translated(Vector3.UP * 0.013))
	if inside: print("MOVES_INSIDE show %s at %.2f s, body %v moving %v, capsule %.2f" % [body.parkour.show, body.parkour.show_time, body.global_position, body.velocity, body.body_capsule.height])
	return inside


func _eyes_in_solid() -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.05
	return _in_solid(ball, Transform3D(Basis.IDENTITY, body.camera.global_position))


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if "--map" in OS.get_cmdline_user_args():
		await _on_the_map()
		return
	var only: Array = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = Array(arg.trim_prefix("--only=").split(","))
	yard = Node3D.new()
	root.add_child(yard)
	Course.build(yard, [], null, null)
	body = Course.player(yard)
	for i: int in 5: await physics_frame
	for n: int in Course.LANES.size():
		# (A lane that needs presses only the picture-taker makes, such as stopping on a hang and
		# aiming from it, is checked in probe_armed_climb.gd instead.)
		if Course.LANES[n].has("hold_for"): continue
		if only.is_empty() or only.has(Course.LANES[n].id): await _lane(n)
	if only.is_empty() or only.has("cut"):
		await _cut_short()
		await _rules()
	Course.let_go()
	print("MOVES_DONE passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _lane(n: int) -> void:
	var lane: Dictionary = Course.LANES[n]
	Course.place(body, n)
	for i: int in 12: await physics_frame
	body.parkour.moves_done.clear()
	var state := {}
	var t := 0.0
	var solid := 0
	var blind := 0
	var began := -1.0
	var moved_at := -1.0
	var spent := false
	var fastest := 0.0
	var after := 0.0
	var reach := 0.0
	var fold := 0.0
	var ends := 0
	var planted := 0
	var long := 0.0
	var eye_before: Transform3D = body.camera.global_transform
	var stow_before := 0.0
	var full: float = body.stamina
	while t < float(lane.time):
		Course.drive(lane, state, body.global_position.z, t)
		await physics_frame
		t += 1.0 / 60.0
		if body.parkour.busy():
			long += 1.0 / 60.0
			if began < 0.0: began = t
		elif began >= 0.0 and after == 0.0:
			if lane.has("feet") and body.is_on_floor(): state.stop = true
			after = Vector2(body.velocity.x, body.velocity.z).length()
		if _body_in_solid(): solid += 1
		if began >= 0.0 and not body.parkour.busy() and lane.has("feet") and (body.is_on_floor() or lane.has("past")): state.stop = true
		if _eyes_in_solid(): blind += 1
		spent = spent or body.stamina < full - 5.0
		if state.get("tapped", false) and moved_at < 0.0 and body.parkour.show != "" and body.parkour.stow > stow_before: moved_at = t - float(state.tap_time)
		if not state.get("tapped", false): stow_before = body.parkour.stow
		body.parkour_hands.pose()
		if body.parkour_hands.visible:
			for h: int in 2:
				if body.parkour_hands.ends_seen[h]: ends += 1
				if body.parkour_hands.on_world[h]:
					planted += 1
					reach = maxf(reach, body.parkour_hands.misses[h])
					fold = maxf(fold, body.parkour_hands.wrists[h])
		fastest = maxf(fastest, Vector2(body.velocity.x, body.velocity.z).length())
	Course.let_go()
	for i: int in 40: await physics_frame
	var done: Dictionary = body.parkour.moves_done
	var feet: float = body.global_position.y
	var said := "moves %s, %.2f s carried, feet %.2f, z %.2f, after %.1f m/s, seen %.3f s after the press, planted %d, miss %.3f m, wrist %.0f deg" % [str(done), long, feet, body.global_position.z, after, moved_at, planted, reach, fold]
	_check(done.has(lane.expect) and (not lane.has("also") or done.has(lane.also)) and not done.has(lane.get("never", "-")), "%s: the right move (%s)" % [lane.id, said])
	_check(solid == 0 and blind == 0, "%s: nothing is passed through (body in solid %d ticks, eyes %d)" % [lane.id, solid, blind])
	if lane.has("feet"): _check(absf(feet - float(lane.feet)) < 0.08, "%s: ends with the feet at %.2f (%.2f)" % [lane.id, lane.feet, feet])
	if lane.has("past"): _check(body.global_position.z < float(lane.past), "%s: ends past it" % lane.id)
	if lane.has("keeps"): _check(after > float(lane.keeps), "%s: the run is kept: %.1f m/s" % [lane.id, after])
	if not lane.has("free"): _check(spent, "%s: it costs stamina" % lane.id)
	if moved_at >= 0.0: _check(moved_at < 2.5 / 60.0, "%s: the first motion comes within two ticks (%.3f s)" % [lane.id, moved_at])
	_check(reach < 0.02 and fold < 88.0 and ends == 0, "%s: the hands meet their marks (miss %.3f m, wrist %.0f deg, arm ends in view %d)" % [lane.id, reach, fold, ends])
	_restored(lane.id)


func _restored(what: String) -> void:
	var low: bool = body.crouching
	var ok: bool = body.collision_layer == 1 and body.collision_mask == 3 and not body.mantle_active and is_equal_approx(body.body_capsule.radius, 0.36)
	ok = ok and is_equal_approx(body.body_capsule.height, 1.10 if low else 1.75)
	ok = ok and body.view_pivot.position.length() < 0.03 and absf(body.view_pivot.rotation.x) < 0.03 and absf(body.view_pivot.rotation.z) < 0.03
	ok = ok and body.parkour.stow < 0.01 and not body.parkour_hands.visible
	_check(ok, "%s: collision, capsule, view and gun are back (layer %d mask %d, capsule %.2f, pivot %v %v, stow %.2f, arms %s)" % [what, body.collision_layer, body.collision_mask, body.body_capsule.height, body.view_pivot.position, body.view_pivot.rotation, body.parkour.stow, body.parkour_hands.visible])


## Every move, cut short at random moments, five ways.
func _cut_short() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 20261215
	var ways: Array[String] = ["stun", "death", "fly", "redeploy", "moved"]
	for n: int in Course.LANES.size():
		var lane: Dictionary = Course.LANES[n]
		if lane.id in ["jump", "running_jump", "late_jump", "too_high", "no_room", "early_press", "close_press"]: continue
		for way: String in ways:
			Course.place(body, n)
			for i: int in 8: await physics_frame
			var state := {}
			var t := 0.0
			var wait := dice.randf_range(0.02, 0.9)
			var in_move := 0.0
			while t < float(lane.time) and in_move < wait:
				Course.drive(lane, state, body.global_position.z, t)
				await physics_frame
				t += 1.0 / 60.0
				if body.parkour.busy(): in_move += 1.0 / 60.0
				elif in_move > 0.0: break
			var during: bool = body.parkour.busy()
			var name := "%s cut by %s at %.2f s%s" % [lane.id, way, in_move, "" if during else " (just over)"]
			Course.let_go()
			match way:
				"stun": body.apply_stun(0.4)
				"death": body.take_damage(1000.0)
				"fly": body._set_fly_mode(true)
				"redeploy": body.reset_survival()
				"moved": body.global_position = Vector3(Course.LANE * float(n), 0.05, 6.0)
			if way == "fly":
				await physics_frame
				body.global_position += Vector3.UP * 4.0
				body._set_fly_mode(false)
			if way == "death":
				var freed: bool = not body.mantle_active and body.collision_layer == 1 and body.collision_mask == 3
				for i: int in 30: await physics_frame
				body.alive = true
				body.health = 100.0
				_check(freed, name + ": the collision is back at once")
			var solid := 0
			for i: int in 130:
				await physics_frame
				if _body_in_solid(): solid += 1
			body.stun_remaining = 0.0
			body.stun_immunity_remaining = 0.0
			_check(solid == 0 and body.global_position.y > -0.1 and body.is_on_floor(), name + ": he is on the ground and in nothing solid (%d)" % solid)
			_restored(name)


func _rules() -> void:
	var wall := 0
	for n: int in Course.LANES.size():
		if Course.LANES[n].id == "climb_up": wall = n
	var at := Vector3(Course.LANE * float(wall), 0.02, -3.2)
	var tries := {
		"a reload": func() -> void: body.reloading = true,
		"a crouch": func() -> void: body._set_crouch_state(true),
		"a stun": func() -> void: body.stun_remaining = 1.0,
		"no stamina": func() -> void: body.stamina = 5.0,
	}
	for what: String in tries:
		Course.place(body, wall)
		body.global_position = at
		for i: int in 6: await physics_frame
		(tries[what] as Callable).call()
		var before: float = body.stamina
		_check(not body._try_start_mantle(Vector3.FORWARD) and is_equal_approx(before, body.stamina) and body.collision_layer == 1, what + " refuses a climb and costs nothing")
		body.reloading = false
		body.stun_remaining = 0.0
	# A press a moment before the feet are down still jumps.
	Course.place(body, 0)
	body.global_position.y = 0.40
	await physics_frame
	var rose := false
	var t := 0.0
	body.parkour.moves_done.clear()
	while t < 0.8:
		Course.key(KEY_SPACE, t >= 0.12 and t < 0.18)
		Input.flush_buffered_events()
		await physics_frame
		t += 1.0 / 60.0
		if body.velocity.y > 3.0: rose = true
	_check(rose, "a jump pressed just before the feet are down still goes")
	# A shot takes the gun back from a jump.
	Course.place(body, 0)
	for i: int in 10: await physics_frame
	Course.key(KEY_SPACE, true)
	Input.flush_buffered_events()
	for i: int in 8: await physics_frame
	Course.key(KEY_SPACE, false)
	var put_away: float = body.parkour.stow
	body.ads = true
	body.parkour.tick_view(body, 1.0 / 60.0)
	_check(put_away > 0.5 and body.parkour.show_time >= body.parkour.show_length, "aiming in a jump calls the gun back at once (stow was %.2f)" % put_away)
	body.ads = false
	# Off, the old rules stand.
	body.parkour_enabled = false
	Course.place(body, wall)
	body.global_position = at
	for i: int in 6: await physics_frame
	_check(not body._try_start_mantle(Vector3.FORWARD), "with climbing off a 2.3 m wall is out of reach, as before")


## How high above `ground` the top of what was hit is, just in from its face.
func _top_of(at: Vector3, out: Vector3, ground: float) -> float:
	var over := at - out * 0.04
	var query := PhysicsRayQueryParameters3D.create(Vector3(over.x, ground + 3.4, over.z), Vector3(over.x, ground + 0.1, over.z), 3, [body.get_rid()])
	query.hit_from_inside = true
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	return 99.0 if hit.is_empty() else float(hit.position.y) - ground


## What it is that was hit: a car by its kind, anything else by its body's name without numbers.
func _name_of(map: Node3D, hit: Dictionary) -> String:
	var of: Node = hit.collider
	var life: Node = map.get_node_or_null("StreetLife")
	if life != null and of.get_parent() == life:
		for car: Dictionary in life.cars:
			if Vector2(car.at.origin.x - hit.position.x, car.at.origin.z - hit.position.z).length() < float(car.size.x) * 0.5 + 0.2: return "car (%s)" % car.kind
		return "street things"
	return String(of.name).rstrip("0123456789_-")


## The real city: at many places, run at the nearest faces that could be a wall, a car, a gate or
## a building and press jump. Nothing is passed through, nobody is left stuck, and the things
## that are climbed are counted.
func _on_the_map() -> void:
	var map: Node3D = load("res://scripts/map1/map1_blockout.gd").new()
	root.add_child(map)
	body = map.player
	body.test_input_override = true
	for i: int in 120: await physics_frame
	var places: Array[Vector3] = []
	for view: Dictionary in map.viewpoints: places.append(view.at)
	for spot: Vector2 in [Vector2(104.0, 448.5), Vector2(0.0, -424.0), Vector2(60.0, 300.0), Vector2(-120.0, 200.0), Vector2(150.0, 420.0)]: places.append(map.on_ground(spot.x, spot.y, 0.3))
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var made := {}
	var things := {}
	var tried := 0
	var sorts := {}
	var inside := 0
	var lost := 0
	body.parkour.move_started.connect(func(which: String) -> void: made[which] = int(made.get(which, 0)) + 1)
	for place: Vector3 in places:
		if tried >= 220: break
		Course.let_go()
		body.reset_survival()
		body.global_position = place
		body.velocity = Vector3.ZERO
		map.world.cut()
		for i: int in 90: await physics_frame
		var home: Vector3 = body.global_position
		if not body.is_on_floor(): continue
		var here := {}
		for turn: int in 48:
			var yaw := TAU * float(turn) / 48.0 + dice.randf_range(-0.05, 0.05)
			var way := Vector3(-sin(yaw), 0, -cos(yaw))
			var hit := {}
			for high: float in [0.45, 0.85, 1.4]:
				var query := PhysicsRayQueryParameters3D.create(home + Vector3.UP * high, home + Vector3.UP * high + way * 16.0, 3, [body.get_rid()])
				hit = body.get_world_3d().direct_space_state.intersect_ray(query)
				if not hit.is_empty(): break
			if hit.is_empty(): continue
			var out: Vector3 = hit.normal
			out.y = 0.0
			if out.length() < 0.5: continue
			out = out.normalized()
			# Only what could be climbed, and not the same sort of thing over and over.
			var high := _top_of(hit.position, out, home.y)
			if high < 0.36 or high > 2.9: continue
			var sort := "%s, %s" % [_name_of(map, hit), "under 0.6 m" if high < 0.6 else ("0.6 to 1.25 m" if high < 1.25 else "over 1.25 m")]
			if int(sorts.get(sort, 0)) >= 9 or int(here.get(sort, 0)) >= 2: continue
			# Straight at its face, from a run or a walk.
			var run := dice.randf() < 0.6
			var from: Vector3 = hit.position + out * (4.2 if run else 2.4)
			var floor_hit := body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(from.x, home.y + 1.2, from.z), Vector3(from.x, home.y - 2.5, from.z), 3, [body.get_rid()]))
			if floor_hit.is_empty(): continue
			body.reset_survival()
			body.global_position = floor_hit.position + Vector3.UP * 0.05
			body.velocity = Vector3.ZERO
			body.rotation = Vector3(0, atan2(out.x, out.z), 0)
			for i: int in 4: await physics_frame
			if not body._standing_capsule_clear(body.global_position): continue
			tried += 1
			sorts[sort] = int(sorts.get(sort, 0)) + 1
			here[sort] = int(here.get(sort, 0)) + 1
			var before := made.duplicate()
			var t := 0.0
			var tapped := -1.0
			var press_gap := dice.randf_range(0.6, 1.9) if run else dice.randf_range(0.5, 1.2)
			while t < 3.2:
				var gap: float = (body.global_position - hit.position).dot(out)
				if tapped < 0.0 and gap < press_gap: tapped = t
				Course.key(KEY_W, t < 2.0)
				Course.key(KEY_SHIFT, run)
				Course.key(KEY_SPACE, tapped >= 0.0 and t - tapped < 0.08)
				Input.flush_buffered_events()
				await physics_frame
				t += 1.0 / 60.0
				if body.parkour.busy():
					if _body_in_solid(): inside += 1
					if _eyes_in_solid(): inside += 1
			Course.let_go()
			if body.global_position.y < home.y - 8.0: lost += 1
			if not body._standing_capsule_clear(body.global_position) and not body._crouch_capsule_clear():
				lost += 1
				print("MOVES_STUCK at %v facing %v" % [body.global_position, -out])
			for which: String in made:
				if int(made[which]) > int(before.get(which, 0)) and not which.contains("jump") and not which.contains("landing"):
					things[sort + " -> " + which] = int(things.get(sort + " -> " + which, 0)) + 1
	for what: String in sorts: print("MOVES_TRIED ", what, " x", sorts[what])
	for what: String in things: print("MOVES_ON ", what, " x", things[what])
	print("MOVES_MAP tried %d, moves %s, ticks inside something %d, lost or stuck %d" % [tried, made, inside, lost])
	_check(tried > 40 and inside == 0 and lost == 0, "on the map: nothing is passed through and nobody is stuck")
	print("MOVES_DONE passed=%d failed=%d" % [passed, failed])
	quit()