extends SceneTree
## Can the armed player really get in at part C's open top-floor windows? For each one he is put on
## the roof next door, a pace from the wall, facing the window's open half, and does what a player
## does: holds W and presses Space. Passes if he ends up standing or crouched in the room.
##   godot --path . --fixed-fps 60 --script res://tests/probe_loot_entries_climb.gd
## (Windowed: the player's moves run on physics ticks with real input events.) Prints CLIMB_ lines.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const LootApi := preload("res://scripts/loot/loot_api.gd")
const Course := preload("res://tests/player_moves_course.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("CLIMB_%s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var map: Node3D = Blockout.new()
	root.add_child(map)
	var body: CharacterBody3D = map.player
	body.test_input_override = true
	for i: int in 60: await physics_frame
	var loot := map.get_node_or_null("Loot")
	if loot == null: loot = LootApi.install(map)
	var entries: Node = loot.get_node("Entries")
	var space := map.get_world_3d().direct_space_state
	for room: Dictionary in entries.rooms:
		var index := int(room.report.box)
		var sill: Vector3 = room.sill_world
		var out: Vector3 = room.out
		var along: Vector3 = room.along
		var open_at := sill + along * (float(room.open_u) - float(room.report.at))
		var best := ""
		for tries: Array in [[0.75, false], [1.1, false], [1.6, true]]:
			Course.let_go()
			body.reset_survival()
			var from := open_at + out * float(tries[0])
			# Find the roof under that point once the house next door is built for real.
			body.global_position = from + Vector3.UP * 0.5
			body.velocity = Vector3.ZERO
			map.world.cut()
			for i: int in 120: await physics_frame
			var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.3, from + Vector3.DOWN * 4.0, 1, [body.get_rid()])
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				print("CLIMB_INFO %d: no roof under %.2f m out" % [index, float(tries[0])])
				continue
			body.global_position = (hit.position as Vector3) + Vector3.UP * 0.05
			body.velocity = Vector3.ZERO
			body.rotation = Vector3(0, atan2(out.x, out.z), 0)
			body.head.rotation = Vector3.ZERO
			for i: int in 20: await physics_frame
			var start := body.global_position
			var moves: Array[String] = []
			var listen := func(which: String) -> void: moves.append(which)
			body.parkour.move_started.connect(listen)
			var t := 0.0
			while t < 3.5:
				Course.key(KEY_W, t > 0.05 and t < 3.0)
				Course.key(KEY_SHIFT, bool(tries[1]) and t < 1.0)
				Course.key(KEY_SPACE, t > 0.15 and t < 0.25)
				Input.flush_buffered_events()
				await physics_frame
				t += 1.0 / 60.0
			body.parkour.move_started.disconnect(listen)
			Course.let_go()
			for i: int in 30: await physics_frame
			var at := body.global_position
			var inside := (at - sill).dot(-out)
			var floor_y := sill.y - 0.9
			var ok := inside > 0.25 and absf(at.y - floor_y) < 0.3
			best = "from %.2f m out (roof %.2f m under the sill): moves %s, ended %.2f m inside at %.2f m over the room's floor" % [float(tries[0]), sill.y - start.y, str(moves), inside, at.y - floor_y]
			if ok:
				best = "in " + best
				break
			print("CLIMB_INFO %d try: %s" % [index, best])
		_check(best.begins_with("in "), "%d: the player climbs in at the open window %s" % [index, best])
	print("CLIMB_DONE passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
