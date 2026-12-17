extends SceneTree
# M4 (raiden_r56) support-thumb fit probe: skins the bare left thumb's vertices with the final
# rendered pose and measures them against the gun's triangles, in gun axes, millimetres
# (+x rear, +y up, +z the gun's left). Optional candidate thumb bends to compare in one boot.
#   godot --fixed-fps 60 --path . --script res://tests/probe_m4_support_thumb.gd -- [--cands=<json file>]
# json: [[[x,y,z],[x,y,z],[x,y,z]], ...] knuckle, middle, tip degrees (support_finger_relax Thumb).
var player: Node
var vm: Node
var rig: Skeleton3D
var arms: MeshInstance3D
var thumb_verts: Array = []   # [vertex, bones PackedInt32Array, weights PackedFloat32Array, distal weight]
var _want := false
var _got: Array = []
var tris: Array = []          # gun triangles near the hand, gun mm

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)
	player = load("res://scripts/player.gd").new()
	player.set("extraction_mode", true)
	player.position = Vector3(0, 0.2, 0)
	world.add_child(player)
	await frames(60)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set("test_input_override", true)
	player.apply_weapon_loadout("raiden_r56", {"optic": "", "ammo": 30, "reserve": 60, "chambered": true, "bolt_locked": false})
	await frames(200)
	vm = player.get("uzi_viewmodel")
	arms = vm.find_child("BareArms", true, false) as MeshInstance3D
	rig = arms.get_node(arms.skeleton) as Skeleton3D
	_collect_thumb()
	rig.skeleton_updated.connect(_on_updated)
	var assembly: Node3D = vm.get("assembly")
	var inv := assembly.global_transform.affine_inverse()
	print("PROBE muzzle_gun_mm=%s gripleft_gun_mm=%s thumb_verts=%d" % [(inv * (assembly.get_node("Muzzle") as Node3D).global_position * 1000.0).round(), (inv * (assembly.get_node("GripLeft") as Node3D).global_position * 1000.0).round(), thumb_verts.size()])
	var cands: Array = [null]
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cands="):
			cands = JSON.parse_string(FileAccess.get_file_as_string(a.substr(8)))
		if a == "--grid":
			cands = [null]
			for ky in [30, 40, 50, 60, 70]:
				for kz in [-10, 0, 10, 20, 30]:
					for my in [0, 15]:
						for ty in [0, 12]:
							cands.append([[0, ky, kz], [0, my, 0], [0, ty, 0]])
	var aims := [false, true]
	if OS.get_cmdline_user_args().has("--hip-only"):
		aims = [false]
	# Candidates go to the hip-only thumb (support_thumb_hip); the aimed thumb is never changed.
	var original: Array = vm.support_thumb_hip.duplicate()
	_collect_tris(assembly)
	for aim: bool in aims:
		if aim:
			Input.action_press("sr_aim")
		else:
			Input.action_release("sr_aim")
		for f in 90:
			await frames(1)
		print("PROBE state aim=%s ads=%s" % [aim, player.ads])
		for c in (cands if not aim else [null]):
			var bend: Array = original
			if c != null:
				bend = []
				for j: Array in c:
					bend.append(Vector3(j[0], j[1], j[2]))
			vm.support_thumb_hip = bend
			await frames(4)
			_want = true
			await frames(2)
			_measure(assembly, "aim" if aim else "hip", bend)
	Input.action_release("sr_aim")
	quit(0)

func _collect_thumb() -> void:
	var skin := arms.skin
	var thumb_binds := {}
	var distal_binds := {}
	for b in skin.get_bind_count():
		var n := String(skin.get_bind_name(b))
		if n.contains("thumb") and n.contains(".L"):
			thumb_binds[b] = true
			if n.contains("thumb.03"):
				distal_binds[b] = true
	for s in arms.mesh.get_surface_count():
		var arr := arms.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		if bones.is_empty():
			continue
		var k := bones.size() / verts.size()
		for i in verts.size():
			var tw := 0.0
			var dw := 0.0
			var bb := PackedInt32Array()
			var ww := PackedFloat32Array()
			for j in k:
				var w := weights[i * k + j]
				if w <= 0.0:
					continue
				bb.append(bones[i * k + j])
				ww.append(w)
				if thumb_binds.has(bones[i * k + j]):
					tw += w
				if distal_binds.has(bones[i * k + j]):
					dw += w
			var key := Vector3i((verts[i] * 2000.0).round())
			if tw > 0.6 and not _seen.has(key):
				_seen[key] = true
				thumb_verts.append([verts[i], bb, ww, dw])

var _seen := {}

func _on_updated() -> void:
	if not _want:
		return
	_want = false
	var skin := arms.skin
	var poses := {}
	_got = []
	for tv: Array in thumb_verts:
		var p := Vector3.ZERO
		for j in (tv[1] as PackedInt32Array).size():
			var b: int = tv[1][j]
			if not poses.has(b):
				var bone := skin.get_bind_bone(b)
				if bone < 0:
					bone = rig.find_bone(skin.get_bind_name(b))
				poses[b] = rig.global_transform * rig.get_bone_global_pose(bone) * skin.get_bind_pose(b)
			p += (poses[b] as Transform3D) * (tv[0] as Vector3) * float(tv[2][j])
		_got.append(p)

func _collect_tris(assembly: Node3D) -> void:
	tris = []
	var inv := assembly.global_transform.affine_inverse()
	var g := inv * (assembly.get_node("GripLeft") as Node3D).global_position * 1000.0
	for mesh: MeshInstance3D in assembly.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var to_gun := inv * mesh.global_transform
		for s in mesh.mesh.get_surface_count():
			var arr := mesh.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var n := idx.size() if not idx.is_empty() else v.size()
			for t in range(0, n, 3):
				var a := to_gun * v[idx[t] if not idx.is_empty() else t] * 1000.0
				var b := to_gun * v[idx[t + 1] if not idx.is_empty() else t + 1] * 1000.0
				var c := to_gun * v[idx[t + 2] if not idx.is_empty() else t + 2] * 1000.0
				if absf((a.x + b.x + c.x) / 3.0 - g.x) < 200.0 and absf((a.y + b.y + c.y) / 3.0 - g.y) < 150.0:
					tris.append([a, b, c])
	# Left-surface height map: for each 2 mm (x, y) cell, the gun's largest z (its left face).
	hz.clear()
	for t: Array in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var d := (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
		if absf(d) < 1e-6:
			continue
		for cx in range(int(floor(minf(a.x, minf(b.x, c.x)) / 2.0)), int(ceil(maxf(a.x, maxf(b.x, c.x)) / 2.0)) + 1):
			for cy in range(int(floor(minf(a.y, minf(b.y, c.y)) / 2.0)), int(ceil(maxf(a.y, maxf(b.y, c.y)) / 2.0)) + 1):
				var px := cx * 2.0
				var py := cy * 2.0
				var l1 := ((b.x - px) * (c.y - py) - (c.x - px) * (b.y - py)) / d
				var l2 := ((c.x - px) * (a.y - py) - (a.x - px) * (c.y - py)) / d
				var l3 := 1.0 - l1 - l2
				if l1 < -0.001 or l2 < -0.001 or l3 < -0.001:
					continue
				var z := l1 * a.z + l2 * b.z + l3 * c.z
				var key := Vector2i(cx, cy)
				if z > hz.get(key, -INF):
					hz[key] = z
	if not _printed_section:
		_printed_section = true
		for x_mm: int in [-260, -300, -340]:
			var line := "PROBE_SECTION x=%d left z by y:" % x_mm
			for cy in range(-10, 50, 3):
				line += " %d:%s" % [cy * 2, str(snappedf(hz.get(Vector2i(x_mm / 2, cy), -999.0), 1))]
			print(line)

var hz := {}
var _printed_section := false

func _gun_z(p: Vector3) -> float:
	return hz.get(Vector2i(roundi(p.x / 2.0), roundi(p.y / 2.0)), -INF)

func _measure(assembly: Node3D, label: String, bend: Array) -> void:
	var inv := assembly.global_transform.affine_inverse()
	var pts: Array = []
	for p: Vector3 in _got:
		pts.append(inv * p * 1000.0)
	if pts.is_empty():
		print("PROBE %s no skin capture" % label)
		return
	# Rail top at the thumb's x span: highest gun point within 14 mm of the centre line.
	var xmin := INF
	var xmax := -INF
	for p: Vector3 in pts:
		xmin = minf(xmin, p.x)
		xmax = maxf(xmax, p.x)
	var rail_top := -INF
	var side_z := -INF
	for t: Array in tris:
		for q: Vector3 in t:
			if q.x > xmin - 5 and q.x < xmax + 5 and absf(q.z) < 14.0:
				rail_top = maxf(rail_top, q.y)
	var thumb_top := -INF
	var min_gap := INF
	var sinking := 0
	var distal_gaps: Array = []
	var tip := Vector3.ZERO
	var tip_far := -1.0
	var base := Vector3.ZERO
	var base_n := 0
	var dy_sum := 0.0
	var dy_n := 0
	for i in pts.size():
		var p: Vector3 = pts[i]
		thumb_top = maxf(thumb_top, p.y)
		var dw: float = thumb_verts[i][3]
		if dw < 0.05:
			base += p
			base_n += 1
		if dw > 0.5:
			dy_sum += p.y
			dy_n += 1
		var hit_z := _gun_z(p)
		if hit_z > -INF:
			var gap := p.z - hit_z
			min_gap = minf(min_gap, gap)
			if gap < -1.0:
				sinking += 1
			if dw > 0.5:
				distal_gaps.append(gap)
				side_z = maxf(side_z, hit_z)
	base /= maxi(base_n, 1)
	for i in pts.size():
		if float(thumb_verts[i][3]) > 0.5:
			var d := (pts[i] as Vector3).distance_to(base)
			if d > tip_far:
				tip_far = d
				tip = pts[i]
	distal_gaps.sort()
	var dir := (tip - base).normalized()
	print("PROBE %s base=%s" % [label, base.round()])
	print("PROBE %s bend=%s rail_top=%.1f thumb_top=%.1f (above rail %.1f) tip=%s min_gap=%.1f sinking=%d distal_gap_min=%.1f distal_gap_med=%.1f distal_hits=%d dir=%s fwd_angle=%.0f distal_y=%.0f" % [
		label, bend, rail_top, thumb_top, thumb_top - rail_top, tip.round(), min_gap, sinking,
		distal_gaps[0] if not distal_gaps.is_empty() else 999.0, distal_gaps[distal_gaps.size() / 2] if not distal_gaps.is_empty() else 999.0,
		distal_gaps.size(), dir.snapped(Vector3.ONE * 0.01), rad_to_deg(dir.angle_to(Vector3(-1, 0, 0))), dy_sum / maxi(dy_n, 1)])
