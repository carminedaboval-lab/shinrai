extends SceneTree
## Every gun-and-sight pair (docs/SIGHTS.md): is the sight really on the rail, does the aimed
## shot go where the reticle is, can the eye see all of it, does the zoom work, does the swap key.
##   godot --path . --fixed-fps 60 --script res://tests/probe_sights.gd [-- --only=raiden_r56] [--fit]
##   --fit   only the bench checks (no player): mount contact, clipping, heights.
## Windowed (the scope picture needs a real viewport). The mouse is never captured.
## Prints SIGHTS_PASS / SIGHTS_FAIL lines, SIGHTS_NOTE measurements and SIGHTS_DONE.
##
## Adding a gun later: give it compatible_optics / optic_rail_offset_m in the catalogue and add
## its key to GUNS. Every offered sight is tried, so nothing else needs to change here.

const ControllerInput := preload("res://scripts/shinrai_input.gd")
const Catalog := preload("res://scripts/extraction_weapon_catalog.gd")
const Player := preload("res://scripts/player.gd")
const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const GUNS := ["akane", "raiden_r56", "hayate"]
const MOA := 0.000290888209
## How far the reticle reaches from its aim point, MOA as the eye sees it (for "all in view").
const RETICLE_REACH_MOA := {"rmr": 1.7, "aimpoint_t2": 1.0, "eotech_exps3": 44.5, "reflex_01": 1.8}
const CELL := 0.0005

var passed := 0
var failed := 0
var yard: Node3D
var player: CharacterBody3D
var boards := {}


class Board extends StaticBody3D:
	var hits: Array[Vector3] = []
	func receive_bullet_hit(_damage: float, _source: Object, at: Vector3, _way: Vector3) -> bool:
		hits.append(at)
		return true


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("SIGHTS_%s %s" % ["PASS" if ok else "FAIL", what])


func _note(what: String) -> void:
	print("SIGHTS_NOTE " + what)


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _hold(action: String, on: bool) -> void:
	if on: Input.action_press("sr_" + action)
	else: Input.action_release("sr_" + action)


func _pairs(only: Array) -> Array:
	var out := []
	for gun: String in GUNS:
		if not only.is_empty() and not only.has(gun): continue
		if not Catalog.available(gun): continue
		for sight: String in Catalog.offered_optics(gun):
			if Catalog.OPTICS[sight].has("real_counterpart"): out.append([gun, sight])
	return out


func _run() -> void:
	var only: Array = []
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--only="): only = Array(arg.trim_prefix("--only=").split(","))
	var pairs := _pairs(only)
	_check(not pairs.is_empty(), "there are sights to try: %s" % str(pairs))
	for pair: Array in pairs: await _fit(pair[0], pair[1])
	if not args.has("--fit"):
		_build()
		await _ticks(60)
		for pair: Array in pairs: await _live(pair[0], pair[1])
		await _swap_key(only)
	print("SIGHTS_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


# ---------------------------------------------------------------- bench: on the rail

## Triangles of every visible mesh under `node`, in the frame `into`.
func _tris(node: Node3D, into: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
		var xf := into * mesh.global_transform
		for v: Vector3 in mesh.mesh.get_faces(): out.append(xf * v)
	return out


## Heights of a triangle soup on a 1 mm grid over x (right) and z (forward): highest or lowest.
func _raster(tris: PackedVector3Array, lo: Vector2, hi: Vector2, top: bool) -> Dictionary:
	var field := {}
	for i in range(0, tris.size(), 3):
		var a := tris[i]
		var b := tris[i + 1]
		var c := tris[i + 2]
		var x0 := maxf(minf(a.x, minf(b.x, c.x)), lo.x)
		var x1 := minf(maxf(a.x, maxf(b.x, c.x)), hi.x)
		var z0 := maxf(minf(a.z, minf(b.z, c.z)), lo.y)
		var z1 := minf(maxf(a.z, maxf(b.z, c.z)), hi.y)
		if x0 > x1 or z0 > z1: continue
		var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		for xi in range(int(ceil(x0 / CELL - 0.5)), int(floor(x1 / CELL - 0.5)) + 1):
			for zi in range(int(ceil(z0 / CELL - 0.5)), int(floor(z1 / CELL - 0.5)) + 1):
				var px := (xi + 0.5) * CELL
				var pz := (zi + 0.5) * CELL
				var y: float
				if absf(den) < 1e-12:
					y = maxf(a.y, maxf(b.y, c.y)) if top else minf(a.y, minf(b.y, c.y))
				else:
					var w0 := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / den
					var w1 := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / den
					var w2 := 1.0 - w0 - w1
					if w0 < -1e-6 or w1 < -1e-6 or w2 < -1e-6: continue
					y = a.y * w0 + b.y * w1 + c.y * w2
				var key := Vector2i(xi, zi)
				if not field.has(key): field[key] = y
				elif top: field[key] = maxf(field[key], y)
				else: field[key] = minf(field[key], y)
	return field


## Gaps between the sight's underside (moved `shift` cells forward) and the gun's top.
func _gaps(below: Dictionary, above: Dictionary, shift: int, strip: int, clamp_z: Vector2) -> Dictionary:
	var contact := 1e9
	var worst := 1e9
	var at := Vector2.ZERO
	var footprint := 0
	for key: Vector2i in below:
		var ground := Vector2i(key.x, key.y + shift)
		if not above.has(ground): continue
		var gap: float = float(below[key]) - float(above[ground])
		var z := ground.y * CELL
		if absi(key.x) <= strip:
			contact = minf(contact, gap)
			if gap < 0.0005: footprint += 1
		elif z > clamp_z.x + shift * CELL - 0.004 and z < clamp_z.y + shift * CELL + 0.004:
			continue
		if gap < worst:
			worst = gap
			at = Vector2(key.x * CELL, z)
	return {"contact": contact, "worst": worst, "at": at, "footprint": footprint}


func _fit(gun_id: String, sight: String) -> void:
	var name := "%s + %s" % [gun_id, sight]
	var gun := (load(str(Catalog.WEAPONS[gun_id].get("assembly_scene", "res://assets/weapons/%s/%s_weapon.tscn" % [gun_id, gun_id]))) as PackedScene).instantiate() as Node3D
	root.add_child(gun)
	# Rifles stow their irons under a sight (catalogue_rifle_viewmodel); pistols keep them.
	var irons := gun.get_node_or_null(NodePath(str(gun.get_meta("iron_sights_node_path", "Geometry/IronSights")))) as Node3D
	var rifle: bool = irons != null and str(Catalog.WEAPONS[gun_id].category) != "pistol"
	if rifle: irons.visible = false
	var socket := gun.get_node("OpticSocket") as Node3D
	await process_frame
	var into := socket.global_transform.affine_inverse()
	var all_gun := _tris(gun, into)
	var optic := (load(str(Catalog.OPTICS[sight].scene)) as PackedScene).instantiate() as Node3D
	optic.position = Vector3(0, 0, Catalog.rail_offset(gun_id, sight))
	socket.add_child(optic)
	await process_frame
	var optic_tris := _tris(optic, into)
	var box := AABB(optic_tris[0], Vector3.ZERO)
	for v: Vector3 in optic_tris: box = box.expand(v)
	var lo := Vector2(box.position.x - 0.006, box.position.z - 0.006)
	var hi := Vector2(box.end.x + 0.006, box.end.z + 0.006)
	var below := _raster(optic_tris, lo, hi, false)
	var own := PackedVector3Array()
	for i in range(0, all_gun.size(), 3):
		var tri_lo := all_gun[i].min(all_gun[i + 1]).min(all_gun[i + 2])
		var tri_hi := all_gun[i].max(all_gun[i + 1]).max(all_gun[i + 2])
		if tri_hi.x < lo.x or tri_lo.x > hi.x or tri_hi.z < lo.y or tri_lo.z > hi.y: continue
		own.append(all_gun[i]); own.append(all_gun[i + 1]); own.append(all_gun[i + 2])
	var above := _raster(own, lo, hi, true)
	# The clamp: where the sight comes down to the rail top in the middle strip. Beside the
	# rail top (|x| > 7.5 mm) the jaws hook under the dovetail, as real clamps do.
	var strip := int(round(0.0075 / CELL))
	var clamp_z := Vector2(1e9, -1e9)
	for key: Vector2i in below:
		if absi(key.x) <= strip and float(below[key]) < 0.003 and above.has(key) and float(above[key]) > -0.0045:
			clamp_z = Vector2(minf(clamp_z.x, key.y * CELL), maxf(clamp_z.y, key.y * CELL))
	# The recoil lug must drop into a rail slot: try the sight a few millimetres either way so a
	# failure says where it would fit.
	var result := {}
	var best_shift := 0
	for step: int in range(0, 25):
		var shift: int = (step + 1) / 2 * (1 if step % 2 == 1 else -1)
		result[shift] = _gaps(below, above, shift, strip, clamp_z)
		if float(result[shift].worst) > float(result[best_shift].worst) + 0.00005: best_shift = shift
	if OS.get_cmdline_user_args().has("--dump"):
		for xi: int in [0, 6, 10, 13]:
			var row := []
			for zi in range(int(clamp_z.x / CELL) - 8, int(clamp_z.y / CELL) + 9, 2):
				var k := Vector2i(xi, zi)
				row.append("%d:%s/%s" % [zi, ("%.1f" % (float(below[k]) * 1000.0)) if below.has(k) else "-", ("%.1f" % (float(above[k]) * 1000.0)) if above.has(k) else "-"])
			print("SIGHTS_DUMP %s x=%.1f %s" % [name, xi * CELL * 1000.0, " ".join(row)])
	var clean := []
	for shift: int in range(-12, 13):
		if float(result[shift].worst) > -0.0003: clean.append(shift * CELL * 1000.0)
	_note("%s: it sits cleanly at these shifts (mm): %s" % [name, str(clean)])
	var now: Dictionary = result[0]
	var hint := "" if float(now.worst) > -0.0005 else "; it would sit cleanly %.1f mm %s (deepest %.2f mm)" % [absf(best_shift * CELL) * 1000.0, "forward" if best_shift > 0 else "back", float(result[best_shift].worst) * 1000.0]
	_check(float(now.contact) > -0.0005 and float(now.contact) < 0.0006 and int(now.footprint) >= 40, "%s: the base sits on the rail, gap %.2f mm over %.0f mm² of contact, clamp from %.0f to %.0f mm along the socket" % [name, float(now.contact) * 1000.0, int(now.footprint) * CELL * CELL * 1e6, clamp_z.x * 1000.0, clamp_z.y * 1000.0])
	_check(float(now.worst) > -0.0005, "%s: nothing sinks into the gun (deepest %.2f mm at %.1f, %.1f mm)%s" % [name, float(now.worst) * 1000.0, (now.at as Vector2).x * 1000.0, (now.at as Vector2).y * 1000.0, hint])
	# Heights: over the bore, and clear of irons left standing.
	var gun_inv := gun.global_transform.affine_inverse()
	var rear := gun_inv * (optic.get_node("RearSight") as Node3D).global_position
	var front := gun_inv * (optic.get_node("FrontSight") as Node3D).global_position
	var muzzle := gun_inv * (gun.get_node("Muzzle") as Node3D).global_position
	_note("%s: sight line %.1f mm over the bore, %.1f mm off centre, %.1f mm over the rail; tris %d; size %.1f x %.1f x %.1f mm" % [name, (rear.y - muzzle.y) * 1000.0, rear.z * 1000.0, (rear.y - socket.position.y) * 1000.0, optic_tris.size() / 3, box.size.x * 1000.0, box.size.y * 1000.0, box.size.z * 1000.0])
	var pitch_moa := rad_to_deg(atan2(front.y - rear.y, rear.x - front.x)) * 60.0
	_check(absf(rear.z) < 0.0002 and absf(front.z) < 0.0002 and absf(pitch_moa) < 40.0, "%s: the sight line runs straight over the bore, pitched %.1f MOA to it (the rail's own slope)" % [name, pitch_moa])
	if not rifle:
		var iron_top := maxf((gun.get_node("IronRearSight") as Node3D).position.y, (gun.get_node("IronFrontSight") as Node3D).position.y)
		_check(rear.y - iron_top > 0.004, "%s: the dot is %.1f mm above the iron sights, which stay below the window" % [name, (rear.y - iron_top) * 1000.0])
	gun.queue_free()
	await process_frame


# ---------------------------------------------------------------- live: aimed, shooting, zoom

func _solid(body: StaticBody3D, at: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var look := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	look.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	look.material_override = paint
	body.add_child(look)
	body.position = at
	yard.add_child(body)
	return body


func _build() -> void:
	yard = Node3D.new()
	root.add_child(yard)
	current_scene = yard
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	yard.add_child(sun)
	_solid(StaticBody3D.new(), Vector3(0, -0.5, -60), Vector3(80, 1, 160), Color(0.4, 0.4, 0.39))
	# Boards straight ahead at 25 m and 100 m; the near one is low so the far one shows above it.
	boards[25] = _solid(Board.new(), Vector3(0, 0.4, -25), Vector3(6, 0.8, 0.2), Color(0.6, 0.58, 0.55))
	boards[100] = _solid(Board.new(), Vector3(0, 6, -100), Vector3(40, 12, 0.4), Color(0.6, 0.58, 0.55))
	# A dark 40 cm square on the far board where the shots are aimed (looks only, no collision).
	var mark := MeshInstance3D.new()
	var square := BoxMesh.new()
	square.size = Vector3(0.4, 0.4, 0.02)
	mark.mesh = square
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.08, 0.08, 0.09)
	mark.material_override = ink
	mark.position = Vector3(0, 1.6, -99.79)
	yard.add_child(mark)
	player = Player.new()
	player.test_input_override = true
	player.parkour_enabled = true
	player.position = Vector3(0, 0.1, 0)
	yard.add_child(player)
	physics_frame.connect(_keep_input)


func _keep_input() -> void:
	ControllerInput._focused = true
	ControllerInput._release_required = false
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _equip(id: String, sight: String) -> bool:
	for action: String in ["aim", "fire"]: _hold(action, false)
	var holds := int(Catalog.WEAPONS[id].magazine)
	if not player.apply_weapon_loadout(id, {"optic": sight, "ammo": holds, "reserve": holds * 3, "chambered": true}): return false
	player.global_position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	player.stamina = player.max_stamina
	for i: int in 600:
		await _ticks(1)
		var vm: Node3D = player.uzi_viewmodel
		if i > 130 and not player.weapon_transition_pending and player._weapon_ready_for_input() and not vm._hands_busy(): return true
	return false


## Aim the eye at a world point: the eye turns, the body stays.
func _look_at(point: Vector3) -> void:
	var eye: Vector3 = player.camera.global_position
	var way := (point - eye).normalized()
	player.rotation.y = atan2(-way.x, -way.z)
	player.head.rotation.x = asin(clampf(way.y, -1.0, 1.0))


func _optic_axis() -> Vector3:
	var vm: Node3D = player.uzi_viewmodel
	return (vm.optic_model as Node3D).global_basis.z.normalized()


func _live(gun_id: String, sight: String) -> void:
	var name := "%s + %s" % [gun_id, sight]
	if not await _equip(gun_id, sight):
		_check(false, name + ": comes to hand with the sight on")
		return
	var vm: Node3D = player.uzi_viewmodel
	_check(str(vm.optic_id) == sight and is_instance_valid(vm.optic_model), "%s: comes to hand with the sight on" % name)
	player.aim_feel.motion = 0.0      # breathing off: this measures the sight, not the sway
	_hold("aim", true)
	for i: int in 150:
		await _ticks(1)
		if vm.is_sight_aligned() and i > 40: break
	await _ticks(20)
	var axis := _optic_axis()
	var forward: Vector3 = -player.camera.global_basis.z
	var off_moa := rad_to_deg(axis.angle_to(forward)) * 60.0
	var rear_world: Vector3 = (vm.optic_model.get_node("RearSight") as Node3D).global_position
	var rear: Vector3 = player.camera.to_local(rear_world)
	_check(vm.is_sight_aligned() and off_moa < 0.5 and Vector2(rear.x, rear.y).length() < 0.001, "%s: aimed, the reticle axis is %.2f MOA off the bullet's line and the eye %.2f mm off the sight's axis, %.0f mm behind the rear glass" % [name, off_moa, Vector2(rear.x, rear.y).length() * 1000.0, -rear.z * 1000.0])
	# The whole reticle in view: the window (or the scope's exit picture) on screen and wide
	# enough for the reticle, from where the eye is.
	await _in_view(name, sight, vm)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_look_at(Vector3(0, 1.6, -100))
			await _ticks(30)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(arg.trim_prefix("--shots=").path_join("probe_%s_%s.jpg" % [gun_id, sight]), 0.9)
	# First aimed shot at 25 m and 100 m lands on the reticle's aim point (within the gun's
	# aimed spread, which is part of the gun, not the sight).
	var spread: float = float(player.weapon_definition.spread_ads)
	for distance: int in [25, 100]:
		var board: Board = boards[distance]
		var target := Vector3(0, 0.5 if distance == 25 else 1.6, -float(distance))
		_hold("aim", true)
		_look_at(target)
		player.fire_cooldown = 0.0
		for i: int in 60:
			await _ticks(1)
			if vm.is_sight_aligned() and i > 25: break
		board.hits.clear()
		var eye: Vector3 = player.camera.global_position
		var reticle_ray := _optic_axis()
		var rounds: int = player.ammo
		_hold("fire", true)
		for i: int in 12:
			await _ticks(1)
			if player.ammo != rounds: break
			eye = player.camera.global_position
			reticle_ray = _optic_axis()
		_hold("fire", false)
		await _ticks(2)
		var miss := 1e9
		if not board.hits.is_empty():
			var hit: Vector3 = board.hits[0]
			var aim_point: Vector3 = eye + reticle_ray * ((hit - eye).dot(reticle_ray))
			miss = hit.distance_to(aim_point)
		var allowed := (spread + 0.1 * MOA * 3.4377) * float(distance) + 0.003
		_check(miss < allowed, "%s: first aimed shot at %d m lands %.0f mm from the reticle's aim point (aimed spread allows %.0f mm)" % [name, distance, miss * 1000.0, allowed * 1000.0])
		while player._uses_manual_bolt() and (player.bolt_cycle_active or not player.chambered): await _ticks(1)
		await _ticks(30)
	# Zoom: each mark of the ring, the look speed and the reticle follow; first focal plane grows.
	var steps: Array = vm.get_zoom_steps() if vm.has_method("get_zoom_steps") else [1.0]
	if steps.size() > 1:
		await _zoom(name, sight, vm, steps)
	else:
		var ignored: bool = vm.step_zoom(1) if vm.has_method("step_zoom") else false
		_check(not ignored and absf(player._sight_magnification() - float(steps[0])) < 0.001, "%s: fixed %.0fx, the wheel does nothing" % [name, float(steps[0])])
	_hold("aim", false)
	player.aim_feel.motion = 1.0
	await _ticks(30)


func _in_view(name: String, sight: String, vm: Node3D) -> void:
	var cam: Camera3D = player.camera
	var size := Vector2(root.get_visible_rect().size)
	var glass: MeshInstance3D = null
	for mesh: MeshInstance3D in vm.optic_model.find_children("*", "MeshInstance3D", true, false):
		if str(mesh.name).contains("OpticGlass") and str(mesh.name).contains("Rear"): glass = mesh
	var box := glass.get_aabb()
	var on_screen := true
	var eye := cam.global_position
	var axis := _optic_axis()
	var narrowest := 1e9
	var centre := glass.global_transform * box.get_center()
	for i: int in 8:
		var corner := glass.global_transform * box.get_endpoint(i)
		var px := cam.unproject_position(corner)
		on_screen = on_screen and px.x >= 0.0 and px.y >= 0.0 and px.x <= size.x and px.y <= size.y and not cam.is_position_behind(corner)
	# The narrowest half-angle of the window about the reticle's aim point, as the eye sees it.
	# The window's extent across the sight (optic x and y), whatever way its mesh was modelled.
	var to_optic: Transform3D = (vm.optic_model as Node3D).global_transform.affine_inverse() * glass.global_transform
	var span := AABB(to_optic * box.position, Vector3.ZERO)
	for i: int in 8: span = span.expand(to_optic * box.get_endpoint(i))
	var mid := span.get_center()
	for edge_local: Vector3 in [Vector3(span.position.x, mid.y, mid.z), Vector3(span.end.x, mid.y, mid.z), Vector3(mid.x, span.position.y, mid.z), Vector3(mid.x, span.end.y, mid.z)]:
		var edge: Vector3 = (vm.optic_model as Node3D).global_transform * edge_local
		var ray := (edge - eye).normalized()
		narrowest = minf(narrowest, ray.angle_to(axis))
	var magnified: bool = vm.get("_optic_magnified") == true
	if magnified:
		# A scope shows its picture through the eyepiece's clear aperture, a circle.
		var aperture := float(Catalog.OPTICS[sight].get("aperture_radius_m", 0.012))
		var relief := float(vm.get_ads_eye_relief())
		var picture := atan(aperture / relief)
		var screen_half := deg_to_rad(cam.fov) * 0.5
		_check(picture < screen_half, "%s: the eyepiece picture spans %.1f degrees, inside the %.1f degree view" % [name, rad_to_deg(picture) * 2.0, cam.fov])
		var mat: ShaderMaterial = vm.reticle_material
		_check(mat != null and str(mat.shader.resource_path) == str(vm.optic_model.get_meta("reticle_shader", "")), "%s: the reticle is the sight's own (%s)" % [name, str(mat.shader.resource_path).get_file() if mat != null else "none"])
	else:
		var reach := float(RETICLE_REACH_MOA.get(sight, 2.0)) * MOA
		_check(on_screen and narrowest > reach * 1.05, "%s: the window is all on screen and %.0f MOA wide each side of the aim point, the reticle reaches %.1f" % [name, narrowest / MOA, reach / MOA])
	_note("%s: eye relief %.0f mm, view %.1f degrees, window centre on screen at %s" % [name, float(vm.get_ads_eye_relief()) * 1000.0, cam.fov, str(cam.unproject_position(centre).round())])
	await _ticks(1)


func _zoom(name: String, sight: String, vm: Node3D, steps: Array) -> void:
	while vm.step_zoom(-1): pass
	await _ticks(20)
	_check(absf(player._sight_magnification() - float(steps[0])) < 0.001, "%s: the ring turns down to %.0fx" % [name, float(steps[0])])
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	var seen: Array[float] = []
	var scales_ok := true
	var shader_ok := true
	for i: int in steps.size():
		var mag := float(player._sight_magnification())
		seen.append(mag)
		await _ticks(15)
		var scale: float = player._aim_look_scale(1.0)
		var wanted: float = tan(deg_to_rad(float(player.weapon_definition.ads_fov)) * 0.5) / tan(deg_to_rad(preload("res://scripts/shinrai_settings.gd").hip_fov_v()) * 0.5) / mag
		scales_ok = scales_ok and absf(scale - wanted) < 0.002
		var shown: Variant = vm.reticle_material.get_shader_parameter("magnification")
		shader_ok = shader_ok and shown != null and absf(float(shown) - mag) < 0.01 and absf(float(vm.get("_optic_magnification")) - mag) < 0.01
		player._unhandled_input(wheel)     # the wheel, as the player gets it
	var same := seen.size() == steps.size()
	for i: int in mini(seen.size(), steps.size()): same = same and absf(seen[i] - float(steps[i])) < 0.001
	_check(same, "%s: the wheel steps the power %s" % [name, str(seen)])
	_check(scales_ok, "%s: the look speed follows every power (1/magnification of the aimed speed)" % name)
	_check(shader_ok, "%s: the reticle and the scope picture follow every power" % name)
	var plane := str(Catalog.OPTICS[sight].get("focal_plane", "second"))
	_note("%s: %s focal plane: the shader's magnification uniform drives a reticle that %s" % [name, plane, "grows with the picture" if plane == "first" else "keeps its size in the eye"])
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	pad.pressed = true
	player._unhandled_input(pad)
	await _ticks(2)
	_check(absf(player._sight_magnification() - float(steps[steps.size() - 2])) < 0.001, "%s: D-pad down turns it back a mark to %.0fx" % [name, player._sight_magnification()])
	var note: Label = player.get("_sight_note")
	_check(note != null and note.visible and note.text.ends_with("×"), "%s: the power shows on the HUD (%s)" % [name, note.text if note != null else "none"])
	_hold("aim", false)
	await _ticks(10)
	var before := float(player._sight_magnification())
	player._unhandled_input(wheel)
	_check(absf(player._sight_magnification() - before) < 0.001, "%s: not aimed, the wheel leaves the zoom alone" % name)
	_hold("aim", true)
	await _ticks(30)


# ---------------------------------------------------------------- the swap key

func _swap_key(only: Array) -> void:
	var map: Node3D = Blockout.new()     # never entered into the tree: only its key handler
	map.set("player", player)
	for gun: String in GUNS:
		if not only.is_empty() and not only.has(gun): continue
		if not await _equip(gun, ""): continue
		var expected: Array[String] = [""]
		expected.append_array(Catalog.offered_optics(gun))
		var seen: Array[String] = []
		var key := InputEventKey.new()
		key.keycode = KEY_T
		key.pressed = true
		var titles := []
		for i: int in expected.size():
			map._unhandled_input(key)
			await _ticks(3)
			seen.append(str(player.uzi_viewmodel.optic_id))
			var note: Label = player.get("_sight_note")
			titles.append(note.text if note != null else "")
		var cycled: Array[String] = expected.slice(1)
		cycled.append("")
		_check(seen == cycled, "%s: T cycles the sights %s and back to irons (saw %s), naming each: %s" % [gun, str(cycled), str(seen), str(titles)])
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_BACK
		pad.pressed = true
		map._unhandled_input(pad)
		await _ticks(3)
		_check(str(player.uzi_viewmodel.optic_id) == cycled[0], "%s: the pad's View button does the same" % gun)
	map.free()
