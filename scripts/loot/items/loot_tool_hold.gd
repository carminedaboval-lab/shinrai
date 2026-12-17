extends Node3D
## A prying bar in the player's hands, first person (part B of the loot slice, 2026-12-16).
##
## Hung on the player's camera while a bar is drawn. The gun is put out of sight (its posture node
## hidden, its input locked through player.gd's own `weapon_input_locked`), and the bar is held in
## the right hand of the same bare arms every gun wears (ViewmodelHands.bare_arms(), loaded read
## only): the right arm is solved to the grip each frame (two bones, elbow down and out), the
## fingers close round the shaft, and the left arm is folded away out of view, as a one-handed carry.
##
## Left mouse swings it: a wind-up over the shoulder, a diagonal blow down and across, a recovery.
## The blow is tested along the view where the bar lands; a zombie hit takes the bar's damage
## (zombie.gd receive_bullet_hit picks the part on the line), the bar wears LootApi.WEAR.melee_hit,
## and the knock is heard LootApi.NOISE.melee_hit away. A bar worn through leaves the hands.

const LootApi = preload("res://scripts/loot/loot_api.gd")
const Items = preload("res://scripts/loot/items/item_db.gd")
const Bars = preload("res://scripts/loot/items/loot_bar_models.gd")
const Hands = preload("res://scripts/viewmodel_hands.gd")

const VIEWMODEL_LAYER := 1 << 19          # the guns' own viewmodel layer (uzi_viewmodel.gd)
## Where the right shoulder joint sits from the eye (camera space, m).
const SHOULDER := Vector3(0.19, -0.23, 0.07)
## (default) The carry: grip point and the way the shaft points (claw end), camera space.
const REST_GRIP := Vector3(0.21, -0.165, -0.37)
const REST_AXIS := Vector3(-0.03, 0.755, -0.655)
const WIND_GRIP := Vector3(0.30, -0.02, -0.30)
const WIND_AXIS := Vector3(0.25, 0.92, 0.15)
const STRIKE_GRIP := Vector3(0.06, -0.13, -0.42)
const STRIKE_AXIS := Vector3(-0.85, 0.08, -0.52)
const FOLLOW_GRIP := Vector3(0.0, -0.28, -0.34)
const FOLLOW_AXIS := Vector3(-0.75, -0.55, -0.35)
const DOWN_GRIP := Vector3(0.26, -0.55, -0.26)
## Seconds of a swing: wind-up ends, the blow lands (tested), follow-through ends.
const WIND_END := 0.20
const LAND_AT := 0.30
const FOLLOW_END := 0.40
const DRAW_SECONDS := 0.35
## Degrees each finger joint closes round the shaft (+Y closes the donor fingers: uzi_viewmodel.gd).
const CURL := [72.0, 88.0, 62.0]
## The fist's hole sits this far from the joints' middle towards the palm; the bar's corner radius;
## the thumb's last bone from its joint to the tip.
const HOLE_TO_PALM := 0.006
const BAR_RADIUS := 0.0127
const THUMB_TIP := 0.024

## Right-arm bone names in akane_arms.glb (Skeleton3D, 40 bones).
const B_UPPER := "DEF-upper_arm.R_0579"
const B_UPPER2 := "DEF-upper_arm.R.001_0580"
const B_FORE := "DEF-forearm.R_0581"
const B_FORE2 := "DEF-forearm.R.001_0582"
const B_HAND := "DEF-hand.R_0583"
const B_LEFT_UPPER := "DEF-upper_arm.L_0454"
const FINGERS := {"index": ["DEF-f_index.01.R_0591", "DEF-f_index.02.R_0572", "DEF-f_index.03.R_0573"],
	"middle": ["DEF-f_middle.01.R_0624", "DEF-f_middle.02.R_0625", "DEF-f_middle.03.R_0626"],
	"ring": ["DEF-f_ring.01.R_0643", "DEF-f_ring.02.R_0644", "DEF-f_ring.03.R_0645"],
	"pinky": ["DEF-f_pinky.01.R_0662", "DEF-f_pinky.02.R_0663", "DEF-f_pinky.03.R_0664"]}
const THUMB := ["DEF-thumb.01.R_0595", "DEF-thumb.02.R_0596", "DEF-thumb.03.R_0597"]

signal swung(hit: Object, damage: float)

var player: Node3D
var inventory: Node
## The bag entry's id in the hands ("" when holstered).
var tool_id := ""
var drawn := false
var swings := 0
var hits := 0
var last_hit: Object = null
## How far the thumb's tip ended from where it should close, mm (the probe reads it).
var thumb_fit_mm := -1.0

var _camera: Camera3D
var _arms: Node3D
var _skeleton: Skeleton3D
var _bar: MeshInstance3D
var _ids := {}
var _rest := {}                 # bone -> global rest Transform3D (skeleton space)
var _grip_in_hand := Transform3D.IDENTITY   # the fist's hole, in the hand bone's frame
var _draw := 0.0                # 0 holstered .. 1 up
var _swing := -1.0              # seconds into a swing, -1 none
var _cooldown := 0.0
var _landed := false
var _locked_before := false
var _bob := 0.0
var _glove: Resource = null
const LootGloveStrip = preload("res://scripts/loot/items/loot_gloves.gd")


func setup(body: Node3D, bag: Node) -> void:
	player = body
	inventory = bag
	_camera = body.get("camera")
	name = "LootToolHold"
	visible = false
	if _camera != null: _camera.add_child(self)
	_build_arms()


func _build_arms() -> void:
	var scene := Hands.bare_arms()
	if scene == null: return
	_arms = scene.instantiate() as Node3D
	_arms.name = "BarArms"
	add_child(_arms)
	_arms.rotation.y = PI            # the source faces +Z; the camera looks down -Z
	_skeleton = _arms.find_child("Skeleton3D", true, false) as Skeleton3D
	for mesh: Node in _arms.find_children("*", "MeshInstance3D", true, false):
		var m := mesh as MeshInstance3D
		m.layers = VIEWMODEL_LAYER
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 2.0
	var bare := _arms.find_child(Hands.ARM_MESH, true, false) as MeshInstance3D
	if bare != null: Hands.split_hands(bare)
	_bar = MeshInstance3D.new()
	_bar.name = "Bar"
	_bar.layers = VIEWMODEL_LAYER
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bar)
	var fill := OmniLight3D.new()
	fill.name = "BarFillLight"
	fill.position = Vector3(0.35, 0.28, 0.18)
	fill.light_color = Color(0.88, 0.93, 1.0)
	# (default) The guns' fill by day; after dark a quarter of it, or a pale glove glows in a dark street.
	var dark: bool = player != null and player.get_parent() != null and player.get_parent().get("evening") == true
	fill.light_energy = 0.22 if dark else 0.85
	fill.light_specular = 0.22
	fill.omni_range = 4.0
	fill.light_cull_mask = VIEWMODEL_LAYER
	add_child(fill)
	if _skeleton == null: return
	for bone: String in [B_UPPER, B_UPPER2, B_FORE, B_FORE2, B_HAND, B_LEFT_UPPER] + THUMB:
		_ids[bone] = _skeleton.find_bone(bone)
	for finger: String in FINGERS:
		for bone: String in FINGERS[finger]: _ids[bone] = _skeleton.find_bone(bone)
	for bone: String in _ids:
		if int(_ids[bone]) >= 0: _rest[bone] = _skeleton.get_bone_global_rest(int(_ids[bone]))
	# Put the right shoulder where a shoulder is, relative to the eye.
	var shoulder_now := _cam_from_skel() * (_rest[B_UPPER] as Transform3D).origin
	_arms.position += SHOULDER - shoulder_now
	# The left arm is not used: folded to nothing at its shoulder, behind the eye.
	if int(_ids[B_LEFT_UPPER]) >= 0: _skeleton.set_bone_pose_scale(int(_ids[B_LEFT_UPPER]), Vector3.ONE * 0.001)
	_close_fist()


## Camera space from skeleton space (both fixed under this node).
func _cam_from_skel() -> Transform3D:
	return transform * _arms.transform * _skel_in_arms()


func _skel_in_arms() -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = _skeleton
	while n != null and n != _arms:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Curls the fingers and measures where the fist's hole is, in the hand bone's frame.
func _close_fist() -> void:
	for finger: String in FINGERS:
		var bones: Array = FINGERS[finger]
		for j: int in 3:
			var id := int(_ids[bones[j]])
			if id < 0: continue
			var rest := _skeleton.get_bone_rest(id).basis.get_rotation_quaternion()
			_skeleton.set_bone_pose_rotation(id, rest * Quaternion(Vector3.UP, deg_to_rad(float(CURL[j]))))
	# Rest arm, curled fingers: where is the hole? The joints of each finger ring it; the palm side
	# of the ring is the palm itself, so the middle sits a little towards it.
	var hand_id := int(_ids[B_HAND])
	var hand_pose := _skeleton.get_bone_global_pose(hand_id)
	var centre := Vector3.ZERO
	var n := 0
	for finger: String in ["index", "middle", "ring", "pinky"]:
		for bone: String in FINGERS[finger]:
			var id := int(_ids[bone])
			if id < 0: continue
			centre += _skeleton.get_bone_global_pose(id).origin
			n += 1
	if n == 0: return
	centre /= float(n)
	var index_root := _skeleton.get_bone_global_pose(int(_ids[FINGERS.index[0]])).origin
	var pinky_root := _skeleton.get_bone_global_pose(int(_ids[FINGERS.pinky[0]])).origin
	var axis := (index_root - pinky_root).normalized()
	var palm := (hand_pose.origin - centre)
	palm = (palm - axis * palm.dot(axis)).normalized()
	centre += palm * HOLE_TO_PALM
	var grip := Transform3D(Basis(palm, axis, palm.cross(axis)).orthonormalized(), centre)
	_grip_in_hand = hand_pose.affine_inverse() * grip
	_wrap_thumb(centre, palm, axis)


## The thumb closes over the shaft, across the first two fingers, as on any hammer or bar. Its
## bones are turned about their hinge (Y) and across the palm (Z) to whichever pose brings its
## tip nearest that spot while keeping every joint clear of the steel; searched once.
func _wrap_thumb(centre: Vector3, palm: Vector3, axis: Vector3) -> void:
	var ids: Array[int] = []
	for bone: String in THUMB: ids.append(int(_ids[bone]))
	if ids.has(-1): return
	var rests: Array[Quaternion] = []
	for id: int in ids: rests.append(_skeleton.get_bone_rest(id).basis.get_rotation_quaternion())
	var target := centre - palm * (BAR_RADIUS + 0.010) + axis * 0.012
	var best := INF
	var best_pose: Array[Quaternion] = []
	for spread: int in range(-60, 61, 10):
		for bend0: int in range(-30, 91, 10):
			for bend1: int in range(0, 81, 20):
				var bend2 := float(bend1) * 0.8
				var pose: Array[Quaternion] = [
					rests[0] * Quaternion(Vector3.BACK, deg_to_rad(spread)) * Quaternion(Vector3.UP, deg_to_rad(bend0)),
					rests[1] * Quaternion(Vector3.UP, deg_to_rad(bend1)),
					rests[2] * Quaternion(Vector3.UP, deg_to_rad(bend2))]
				for k: int in 3: _skeleton.set_bone_pose_rotation(ids[k], pose[k])
				var score := 0.0
				var tip_pose := _skeleton.get_bone_global_pose(ids[2])
				var tip := tip_pose.origin + tip_pose.basis.x.normalized() * THUMB_TIP
				score += tip.distance_to(target)
				for point: Vector3 in [_skeleton.get_bone_global_pose(ids[1]).origin, tip_pose.origin, tip]:
					var off := point - centre
					var clear := (off - axis * off.dot(axis)).length()
					if clear < BAR_RADIUS + 0.008: score += (BAR_RADIUS + 0.008 - clear) * 20.0
				if score < best:
					best = score
					best_pose = pose
	for k: int in 3: _skeleton.set_bone_pose_rotation(ids[k], best_pose[k])
	thumb_fit_mm = best * 1000.0


# ---- drawing and holstering ----------------------------------------------------------------------

## Takes the bar `id` out (the best one in the bag when ""). False if he has none.
func draw(id: String = "") -> bool:
	if inventory == null or _skeleton == null: return false
	var choices: Array[int] = inventory.bar_indices()
	if choices.is_empty(): return false
	var pick: int = choices[0]
	if not id.is_empty():
		pick = -1
		for n: int in choices:
			if str(inventory.entries[n].id) == id: pick = n
		if pick < 0: return false
	tool_id = str(inventory.entries[pick].id)
	_bar.mesh = Bars.mesh_for(tool_id)
	if not drawn:
		_locked_before = (player.get("weapon_input_locked") == true)
		_draw = 0.0
	drawn = true
	visible = true
	_swing = -1.0
	_cooldown = 0.0
	player.set("weapon_input_locked", true)
	player.set("ads", false)
	return true


func holster() -> void:
	if not drawn: return
	drawn = false
	_swing = -1.0
	player.set("weapon_input_locked", _locked_before)


## V: the next bar he carries, then the gun again.
func cycle() -> void:
	if inventory == null: return
	var ids: Array[String] = []
	for n: int in inventory.bar_indices():
		var id := str(inventory.entries[n].id)
		if not ids.has(id): ids.append(id)
	if ids.is_empty():
		holster()
		return
	if not drawn:
		draw(ids[0])
		return
	var at := ids.find(tool_id)
	if at < 0 or at + 1 >= ids.size(): holster()
	else: draw(ids[at + 1])


## The bag entry of the bar in the hands (-1 if it has gone).
func held_index() -> int:
	if inventory == null or tool_id.is_empty(): return -1
	var best := -1
	for n: int in inventory.entries.size():
		var one: Dictionary = inventory.entries[n]
		if str(one.id) != tool_id or float(one.get("durability", 1.0)) <= 0.0: continue
		if best < 0 or float(one.durability) < float(inventory.entries[best].durability): best = n
	return best


## A glove (viewmodel_hands.gd's hook: null bare, a Material, or a skinned PackedScene) on the
## arms that hold the bar.
func set_glove(glove: Resource) -> void:
	_glove = glove
	if _arms == null: return
	var bare := _arms.find_child(Hands.ARM_MESH, true, false)
	if bare != null: LootGloveStrip.strip(bare.get_parent())
	Hands.wear_gloves(_arms, glove)


# ---- swinging -------------------------------------------------------------------------------------

func swing() -> bool:
	if not drawn or _draw < 0.95 or _swing >= 0.0 or _cooldown > 0.0: return false
	if not (player.get("alive") != false): return false
	_swing = 0.0
	_landed = false
	swings += 1
	return true


func _land() -> void:
	_landed = true
	var stats: Dictionary = Items.MELEE.get(tool_id, Items.MELEE.crowbar)
	var from := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	var right := _camera.global_transform.basis.x
	var up := _camera.global_transform.basis.y
	var space := player.get_world_3d().direct_space_state
	var best: Dictionary = {}
	var thing: Object = null
	# Five lines through where the head of the bar comes down: the centre first.
	for offset: Vector2 in [Vector2.ZERO, Vector2(0.10, 0.0), Vector2(-0.10, 0.0), Vector2(0.0, 0.10), Vector2(0.0, -0.10)]:
		var way := (forward + right * offset.x + up * offset.y).normalized()
		var query := PhysicsRayQueryParameters3D.create(from, from + way * float(stats.reach))
		query.exclude = [player.get_rid()]
		query.collide_with_areas = true
		var hit := space.intersect_ray(query)
		if hit.is_empty(): continue
		var found := _striker_target(hit.collider)
		if found != null:
			best = hit
			thing = found
			break
		if best.is_empty(): best = hit
	if best.is_empty(): return
	var index := held_index()
	var point: Vector3 = best.position
	var way_hit := (point - from).normalized()
	if thing != null:
		var damage := float(stats.damage)
		var did := false
		if thing.has_method("receive_bullet_hit"): did = bool(thing.receive_bullet_hit(damage, player, point, way_hit))
		if did:
			hits += 1
			last_hit = thing
			swung.emit(thing, damage)
	LootApi.make_noise(player, point, float(LootApi.NOISE.melee_hit), &"melee_hit")
	# Steel on bone or on a wall: either wears the bar.
	if index >= 0 and not inventory.wear_entry(index, "melee_hit"):
		_broke()


func _striker_target(collider: Object) -> Object:
	var what: Object = collider
	for _step: int in 4:
		if what == null: return null
		if what.has_method("receive_bullet_hit"): return what
		what = (what as Node).get_parent() if what is Node else null
	return null


## The bar gave out in his hands: it is gone from the bag already; the hands go back to the gun.
func _broke() -> void:
	var next := held_index()
	if next >= 0: return
	holster()


# ---- each frame ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or _skeleton == null: return
	if drawn and held_index() < 0: holster()
	_draw = move_toward(_draw, 1.0 if drawn else 0.0, delta / DRAW_SECONDS)
	visible = _draw > 0.001
	var posture: Node3D = player.get("weapon_posture")
	if drawn:
		if posture != null and posture.visible: posture.visible = false
		player.set("weapon_input_locked", true)
		var cross: Node = player.get("tactical_crosshair")
		if cross != null and "ticks_visible" in cross: cross.set("ticks_visible", false)
	elif _draw <= 0.001 and posture != null and not posture.visible and not str(player.get("weapon_id")).is_empty():
		posture.visible = true
	if not visible: return
	_cooldown = maxf(0.0, _cooldown - delta)
	var stats: Dictionary = Items.MELEE.get(tool_id, Items.MELEE.crowbar)
	var grip := REST_GRIP
	var axis := REST_AXIS.normalized()
	if _swing >= 0.0:
		var slow := float(stats.interval) / 0.72      # the heavy bar is slower through every phase
		_swing += delta / slow
		var t := _swing
		if t < WIND_END:
			var k := ease(t / WIND_END, 0.5)
			grip = REST_GRIP.lerp(WIND_GRIP, k); axis = REST_AXIS.normalized().slerp(WIND_AXIS.normalized(), k)
		elif t < LAND_AT:
			# The blow: accelerating all the way down, so it arrives as the hit is tested.
			var k := ease((t - WIND_END) / (LAND_AT - WIND_END), 1.6)
			grip = WIND_GRIP.lerp(STRIKE_GRIP, k); axis = WIND_AXIS.normalized().slerp(STRIKE_AXIS.normalized(), k)
		elif t < FOLLOW_END:
			if not _landed: _land()
			var k := ease((t - LAND_AT) / (FOLLOW_END - LAND_AT), 0.4)
			grip = STRIKE_GRIP.lerp(FOLLOW_GRIP, k); axis = STRIKE_AXIS.normalized().slerp(FOLLOW_AXIS.normalized(), k)
		else:
			if not _landed: _land()
			var k := ease(clampf((t - FOLLOW_END) / (0.72 - FOLLOW_END), 0.0, 1.0), -1.6)
			grip = FOLLOW_GRIP.lerp(REST_GRIP, k); axis = FOLLOW_AXIS.normalized().slerp(REST_AXIS.normalized(), k)
			if t >= 0.72:
				_swing = -1.0
				_cooldown = 0.0
	# Walking: a small bob from his own speed. Drawing: up from below the view.
	var speed := Vector2(player.velocity.x, player.velocity.z).length() if "velocity" in player else 0.0
	_bob += delta * (1.6 + speed * 1.7)
	var sway := Vector3(sin(_bob) * 0.006, -absf(cos(_bob)) * 0.008, 0.0) * clampf(speed / 4.0, 0.15, 1.0)
	grip = DOWN_GRIP.lerp(grip, ease(_draw, 0.6)) + sway
	_pose(grip, axis)


## Puts the bar's grip at `grip` with its shaft along `axis` (camera space), the right hand closed
## on it and the arm solved to the hand.
func _pose(grip: Vector3, axis: Vector3) -> void:
	var skel_from_cam := _cam_from_skel().affine_inverse()
	var shoulder := (_rest[B_UPPER] as Transform3D).origin
	# Roll the grip about the shaft so the wrist lies back towards the shoulder, not twisted.
	var hand_off := _grip_in_hand.affine_inverse().origin          # hand bone origin, grip frame
	var g_cam := Transform3D(_frame(axis, Vector3.ZERO), grip)
	var g := skel_from_cam * g_cam
	var a := g.basis.y.normalized()
	var want := shoulder - g.origin
	want = (want - a * want.dot(a)).normalized()
	var have := g.basis * hand_off
	have = (have - a * have.dot(a)).normalized()
	if want.length() > 0.5 and have.length() > 0.5:
		var roll := have.signed_angle_to(want, a)
		g.basis = Basis(a, roll) * g.basis
	var hand := g * _grip_in_hand.affine_inverse()
	# Out of the arm's reach, the bar comes back with the hand rather than leave it.
	var p_reach := (_rest[B_UPPER] as Transform3D).origin.distance_to((_rest[B_FORE] as Transform3D).origin) + (_rest[B_FORE] as Transform3D).origin.distance_to((_rest[B_HAND] as Transform3D).origin)
	var over := hand.origin.distance_to(shoulder) - (p_reach - 0.012)
	if over > 0.0:
		var back := (shoulder - hand.origin).normalized() * over
		g.origin += back
		hand.origin += back
	_bar.transform = _cam_from_skel_relative() * g
	# Two bones: shoulder to elbow to wrist, the elbow down and out.
	var p_up := (_rest[B_UPPER] as Transform3D).origin
	var p_fore := (_rest[B_FORE] as Transform3D).origin
	var p_hand := (_rest[B_HAND] as Transform3D).origin
	var l1 := p_up.distance_to(p_fore)
	var l2 := p_fore.distance_to(p_hand)
	var target := hand.origin
	var reach := target - shoulder
	var dist := clampf(reach.length(), 0.05, l1 + l2 - 0.001)
	var dir := reach.normalized()
	var pole_cam := Vector3(0.55, -0.80, 0.15).normalized()
	var pole := (skel_from_cam.basis * pole_cam).normalized()
	pole = (pole - dir * pole.dot(dir)).normalized()
	var cos_a := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var elbow := shoulder + dir * (l1 * cos_a) + pole * (l1 * sqrt(1.0 - cos_a * cos_a))
	var wrist := shoulder + dir * dist
	var r1 := _arc(p_fore - p_up, elbow - shoulder)
	var r2 := _arc(p_hand - p_fore, wrist - elbow)
	_set_global(B_UPPER, Transform3D(r1 * (_rest[B_UPPER] as Transform3D).basis, shoulder))
	_set_global(B_UPPER2, Transform3D(r1 * (_rest[B_UPPER2] as Transform3D).basis, shoulder + r1 * ((_rest[B_UPPER2] as Transform3D).origin - p_up)))
	# The forearm takes the wrist's roll along its length, so the skin does not wring at the wrist.
	var fore_axis := (wrist - elbow).normalized()
	var carried := r2 * (_rest[B_HAND] as Transform3D).basis
	var twist := _twist_about(hand.basis * carried.inverse(), fore_axis)
	_set_global(B_FORE, Transform3D(Basis(fore_axis, twist * 0.3) * r2 * (_rest[B_FORE] as Transform3D).basis, elbow))
	_set_global(B_FORE2, Transform3D(Basis(fore_axis, twist * 0.75) * r2 * (_rest[B_FORE2] as Transform3D).basis, elbow + r2 * ((_rest[B_FORE2] as Transform3D).origin - p_fore)))
	_set_global(B_HAND, Transform3D(hand.basis, wrist))


func _cam_from_skel_relative() -> Transform3D:
	# The bar is a child of this node, so it wants this node's space, not the camera's.
	return _arms.transform * _skel_in_arms()


func _set_global(bone: String, pose: Transform3D) -> void:
	var id := int(_ids.get(bone, -1))
	if id >= 0: _skeleton.set_bone_global_pose(id, pose)


## A frame whose Y is `axis` and whose X is as near camera-right as it can be.
static func _frame(axis: Vector3, _unused: Vector3) -> Basis:
	var y := axis.normalized()
	var x := Vector3.RIGHT - y * Vector3.RIGHT.dot(y)
	if x.length() < 0.1: x = Vector3.FORWARD - y * Vector3.FORWARD.dot(y)
	x = x.normalized()
	return Basis(x, y, x.cross(y)).orthonormalized()


## The shortest turn taking direction `from` to direction `to`.
static func _arc(from: Vector3, to: Vector3) -> Basis:
	var a := from.normalized()
	var b := to.normalized()
	var c := a.cross(b)
	if c.length() < 0.00001: return Basis.IDENTITY
	return Basis(c.normalized(), a.angle_to(b))


## How far `turn` rolls about `axis` (the swing-twist split's twist), radians.
static func _twist_about(turn: Basis, axis: Vector3) -> float:
	var q := turn.get_rotation_quaternion()
	var v := Vector3(q.x, q.y, q.z)
	var p := axis * v.dot(axis)
	var twist := Quaternion(p.x, p.y, p.z, q.w)
	if twist.length() < 0.00001: return 0.0
	twist = twist.normalized()
	var angle := 2.0 * acos(clampf(twist.w, -1.0, 1.0))
	if Vector3(twist.x, twist.y, twist.z).dot(axis) < 0.0: angle = -angle
	return wrapf(angle, -PI, PI)
