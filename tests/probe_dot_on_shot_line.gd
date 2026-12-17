extends SceneTree
## Is the red dot on the bullet's line in the real game? (docs/SIGHTS.md)
## Loads the Map 1 city as Play Zombie Fight.cmd does, aims with the breathing, the walk sway and
## the recoil recovery all ON, and measures where the dot is on the screen against the screen
## centre (which is where every shot goes, player.gd shoot()): before shooting, at the moment of
## each shot, and after strings of shots, with boards at 10, 25 and 50 m.
##   godot --path . --fixed-fps 60 --resolution 1600x900 --script res://tests/probe_dot_on_shot_line.gd -- --spawn=100,448.5,-90 --guns=akane:rmr [--night] [--sight=raiden_r56:aimpoint_t2] [--shots=<dir>]
## The dot's place is taken two ways: from the sight's axis (where the collimated dot is drawn)
## and from the rendered picture (the reddest bright spot near the centre).
## Prints DOT_NOTE lines, DOT_PASS / DOT_FAIL and DOT_DONE.

const ControllerInput := preload("res://scripts/shinrai_input.gd")
const MOA := 0.000290888209

var map: Node
var player: CharacterBody3D
var aiming := false
var firing := false
var passed := 0
var failed := 0
var hits: Array[Vector3] = []
var shot_dirs: Array = []      # [camera forward, dot axis] at each shot


class Board extends StaticBody3D:
	var probe: Object
	func receive_bullet_hit(_damage: float, _source: Object, at: Vector3, _way: Vector3) -> bool:
		probe.hits.append(at)
		return true


func _initialize() -> void:
	_run.call_deferred()


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("DOT_%s %s" % ["PASS" if ok else "FAIL", what])


func _inputs() -> void:
	if not is_instance_valid(player): return
	ControllerInput._focused = true
	ControllerInput._release_required = false
	if aiming: Input.action_press("sr_aim")
	else: Input.action_release("sr_aim")
	if firing: Input.action_press("sr_fire")
	else: Input.action_release("sr_fire")


func _axis() -> Vector3:
	return (player.uzi_viewmodel.optic_model as Node3D).global_basis.z.normalized()


## Where the dot is against the screen centre, MOA as the eye sees it: x right +, y up +.
func _dot_moa(axis: Vector3) -> Vector2:
	var local: Vector3 = player.camera.global_basis.inverse() * axis
	return Vector2(atan2(local.x, -local.z), atan2(local.y, -local.z)) / MOA


func _dot_px(axis: Vector3) -> Vector2:
	var cam: Camera3D = player.camera
	return cam.unproject_position(cam.global_position + axis * 1000.0) - Vector2(root.get_visible_rect().size) * 0.5


## The reddest bright spot within 40 px of the centre, relative to the centre (pixels, y down +).
func _rendered_dot() -> Vector2:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var c := Vector2(img.get_width(), img.get_height()) * 0.5
	# The most red-dominant bright pixel: by day the dot is a dim orange-red; at night its core
	# saturates to near white and the red is in the bloom right round it (within 2 px). A centroid
	# was pulled off by the window's coated rim.
	var best := Vector2(INF, INF)
	var best_red := 0.15
	for y: int in range(int(c.y) - 40, int(c.y) + 40):
		for x: int in range(int(c.x) - 40, int(c.x) + 40):
			var p := img.get_pixel(x, y)
			var red := p.r - maxf(p.g, p.b)
			if p.r > 0.5 and red > best_red:
				best_red = red
				best = Vector2(x, y) - c
	return best


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var sight_arg := ""
	var shots_dir := ""
	for arg: String in args:
		if arg.begins_with("--sight="): sight_arg = arg.trim_prefix("--sight=")
		if arg.begins_with("--shots="): shots_dir = arg.trim_prefix("--shots=")
	map = (load("res://scenes/shinrai_map1_blockout.tscn") as PackedScene).instantiate()
	root.add_child(map)
	current_scene = map
	for i: int in 900:
		await process_frame
		if is_instance_valid(map.get("player")): break
	player = map.get("player")
	if player == null:
		print("DOT_FAIL no player")
		quit(1)
		return
	player.test_input_override = true
	physics_frame.connect(_inputs)
	await _ticks(240)
	if not sight_arg.is_empty():
		var bits := sight_arg.split(":")
		var size := int(player.WeaponCatalog.weapon(bits[0]).magazine)
		player.apply_weapon_loadout(bits[0], {"optic": bits[1], "ammo": size, "reserve": size * 4, "chambered": true})
		await _ticks(200)
	var vm: Node3D = player.uzi_viewmodel
	var name := "%s + %s" % [player.weapon_id, vm.optic_id]
	print("DOT_NOTE %s, viewport %s, eye relief %.0f mm, aim_feel.motion %.2f" % [name, str(root.get_visible_rect().size), float(vm.get_ads_eye_relief()) * 1000.0, player.aim_feel.motion])
	var eye0: Vector3 = player.camera.global_position
	var ahead := -player.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var board := Board.new()
	board.probe = self
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 3.0, 0.1)
	shape.shape = box
	board.add_child(shape)
	var face := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	face.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.85, 0.82)
	face.material_override = mat
	board.add_child(face)
	map.add_child(board)
	var worst := 0.0
	if args.has("--trace"):
		aiming = true
		await _ticks(120)
		firing = true
		await _ticks(1)
		firing = false
		for i: int in 45:
			var cam: Camera3D = player.camera
			var asm: Node3D = vm.assembly
			var asm_fwd: Vector3 = cam.global_basis.inverse() * (-asm.global_basis.x.normalized())
			var d := _dot_moa(_axis())
			var kick: Transform3D = vm.get("_kick")
			print("DOT_TRACE t%02d dot_up %.2f MOA, gun_up %.2f MOA, vm.rot %s, vm.pos %s, kick %s, recoil_pitch %.4f, aim_off %s, raise %.3f, ads %.3f, rig_motion %s" % [i, d.y, rad_to_deg(atan2(asm_fwd.y, -asm_fwd.z)) * 60.0, str((vm.rotation * 1000.0).snappedf(0.01)), str((vm.position * 1000.0).snappedf(0.01)), str(kick.basis.get_euler().snappedf(0.0001)), player.recoil_pitch, str(player.aim_feel.offset.snappedf(0.00001)), float(vm.get("_raise").weight), float(vm.ads_blend), str((vm.get("_rig_motion") as Transform3D).basis.get_euler().snappedf(0.0001)) if vm.get("_rig_motion") != null else "-"])
			await _ticks(1)
		aiming = false
		await _ticks(40)
		if args.has("--trace-only"):
			print("DOT_DONE passed=%d failed=%d" % [passed, failed])
			quit(0)
			return
	for distance: float in [10.0, 25.0, 50.0]:
		var centre: Vector3 = eye0 + ahead * distance
		board.global_position = centre
		board.look_at(eye0, Vector3.UP)
		aiming = true
		var look: Vector3 = centre - player.camera.global_position
		player.rotation.y = atan2(-look.x, -look.z)
		player.head.rotation.x = asin(clampf(look.normalized().y, -1.0, 1.0))
		await _ticks(90)
		# Aimed and still: the dot against the centre over two seconds of breathing.
		var still_max := 0.0
		var still_px := Vector2.ZERO
		for i: int in 120:
			await _ticks(1)
			var d := _dot_moa(_axis())
			if d.length() > still_max:
				still_max = d.length()
				still_px = _dot_px(_axis())
		var seen := await _rendered_dot()
		var drawn := _dot_px(_axis())
		print("DOT_NOTE %s at %.0f m, aimed and still: dot %.2f MOA from centre at most (%s px); drawn from the axis at %s px, rendered red spot at %s px" % [name, distance, still_max, str(still_px.round()), str(drawn.snappedf(0.1)), str(seen.snappedf(0.1))])
		if not shots_dir.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(shots_dir.path_join("dot_%s_%s_%dm.jpg" % [player.weapon_id, vm.optic_id, int(distance)]), 0.92)
		# (A 2 MOA dot in daylight may be too faint to pick out: then only the axis counts.)
		if seen.x != INF: _check(seen.distance_to(drawn) < 3.0, "%s at %.0f m: the red spot on the screen is where the sight's axis puts it (%.1f px apart)" % [name, distance, seen.distance_to(drawn) if seen.x != INF else -1.0])
		# Strings of shots at a player's pace (0.30 s) and fast (0.12 s), the dot at each shot.
		for cadence: float in [0.30, 0.12]:
			hits.clear()
			var at_shot: Array[Vector2] = []
			var aim_at: Array[Vector3] = []
			for n: int in 6:
				var rounds: int = player.ammo
				firing = true
				var guard := 0
				while player.ammo == rounds and guard < 30:
					var before_axis := _axis()
					var before_fwd: Vector3 = -player.camera.global_basis.z
					var before_eye: Vector3 = player.camera.global_position
					await _ticks(1)
					guard += 1
					if player.ammo != rounds:
						# The shot was resolved this tick from the camera as it was before it.
						var local: Vector3 = player.camera.global_basis.inverse() * before_axis
						var fwd_local: Vector3 = player.camera.global_basis.inverse() * before_fwd
						at_shot.append(Vector2(atan2(local.x, -local.z) - atan2(fwd_local.x, -fwd_local.z), atan2(local.y, -local.z) - atan2(fwd_local.y, -fwd_local.z)) / MOA)
						aim_at.append(before_eye)
						aim_at.append(before_axis)
				firing = false
				await _ticks(maxi(2, int(cadence * 60.0) - 1))
				if player.ammo <= 1:
					player.ammo = int(player.weapon_definition.magazine)
			await _ticks(40)
			var after := _dot_moa(_axis())
			var vert := 0.0
			var vmax := 0.0
			for d: Vector2 in at_shot:
				vert += d.y / maxf(at_shot.size(), 1)
				vmax = maxf(vmax, absf(d.y))
			# Hits against where the dot pointed at that shot, in the board's plane.
			var below_mm := 0.0
			var count := mini(hits.size(), aim_at.size() / 2)
			for k: int in count:
				var e: Vector3 = aim_at[k * 2]
				var a: Vector3 = aim_at[k * 2 + 1]
				var t := (hits[k] - e).dot(a)
				var dot_point: Vector3 = e + a * t
				below_mm += (dot_point.y - hits[k].y) * 1000.0 / maxf(count, 1)
			worst = maxf(worst, maxf(vmax, absf(after.y)))
			var each: Array[String] = []
			for d: Vector2 in at_shot: each.append("%.1f" % d.y)
			print("DOT_NOTE   per shot, dot above the shot line (MOA): %s" % ", ".join(each))
			print("DOT_NOTE %s at %.0f m, %.2f s between shots: %d shots, %d hits; at the shot the dot sat %.2f MOA above the centre on average (%.2f at most); hits %.0f mm below the dot on average; 40 ticks after: dot %.2f MOA up, %.2f MOA right" % [name, distance, cadence, at_shot.size(), hits.size(), vert, vmax, below_mm, after.y, after.x])
		aiming = false
		await _ticks(40)
	_check(worst < 1.0, "%s: aimed, with sway and recoil on, the dot never sat more than 1 MOA off the shot line (worst %.2f MOA)" % [name, worst])
	print("DOT_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
