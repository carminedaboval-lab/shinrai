extends Node3D
## The player's own two arms while he jumps and climbs: the bare arms the project already owns
## (assets/characters/player_wardrobe/first_person_arms.glb), life size, drawn like a gun's
## arms are. Each move has its own line of keys for each hand. A key is either in the view (an
## arm swung for balance) or on the world: the hand then stays on the spot it was put down on
## while the body goes past it.
##
## No animation files and no modifiers: every frame the bones are set from rest, the shoulders
## are brought near enough, and each arm is solved to its hand as two bones.

const ARMS := "res://assets/characters/player_wardrobe/first_person_arms.glb"
const LAYER := 1 << 19
const REACH := 0.472              # shoulder to wrist with the elbow not quite locked
const PALM_THICK := 0.026         # the middle of the palm's bones to the skin of it
const KNUCKLE_THICK := 0.014
const WRIST_LIMIT := 70.0         # how far a hand bends back on its arm before its heel lifts
const SHOULDER := Vector3(0.175, -0.27, 0.03)
## How much further the thumb folds, towards the palm, when the hand hangs on an edge: it goes over
## the top with the fingers instead of standing up behind them.
const THUMB_OVER := 1.1

# Finger bends in degrees from a flat hand: knuckle, middle joint, tip.
const FLAT: Array[float] = [4.0, 6.0, 4.0]
const OPEN: Array[float] = [12.0, 16.0, 10.0]
const EASY: Array[float] = [26.0, 34.0, 20.0]
const GRIP: Array[float] = [42.0, 58.0, 34.0]
const HOOK: Array[float] = [78.0, 20.0, 12.0]
const FIST: Array[float] = [66.0, 82.0, 48.0]

enum { VIEW, BODY, WORLD }

var player: CharacterBody3D
var moves: RefCounted
var rig: Skeleton3D
var light: OmniLight3D
## For the tests: how far each hand is from where it should be, how far each wrist is bent, and
## whether a shoulder's cut end could be in the picture.
var misses: Array[float] = [0.0, 0.0]
var wrists: Array[float] = [0.0, 0.0]
var ends_seen: Array[bool] = [false, false]
var on_world: Array[bool] = [false, false]

var _root: Node3D
var _arms: Array[Dictionary] = []
var _rests: Array[Transform3D] = []      # each bone's rest in its parent
var _keys: Array = [[], []]
var _serial := -1
var _chest := false                       # the picture is the chest camera's
var _world_to_rig := Transform3D.IDENTITY


func setup(owner_player: CharacterBody3D) -> void:
	player = owner_player
	moves = player.parkour


func _ready() -> void:
	name = "ParkourHands"
	top_level = true
	process_priority = 1000
	var packed := load(ARMS) as PackedScene
	if packed == null:
		push_error("The climbing arms are missing: " + ARMS)
		return
	_root = packed.instantiate() as Node3D
	add_child(_root)
	for node: Node in _root.find_children("*", "", true, false):
		if node is Skeleton3D: rig = node as Skeleton3D
		if node is MeshInstance3D:
			var mesh := node as MeshInstance3D
			mesh.layers = LAYER
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.extra_cull_margin = 2.0
	# The same soft light that the guns' arms have, so the skin does not change between them.
	light = OmniLight3D.new()
	light.light_color = Color(0.88, 0.93, 1.0)
	light.light_energy = 0.0
	light.light_specular = 0.12
	light.omni_range = 4.0
	light.shadow_enabled = false
	light.light_cull_mask = LAYER
	add_child(light)
	for bone: int in rig.get_bone_count(): _rests.append(rig.get_bone_rest(bone))
	_arms = [_read_arm("L", -1.0), _read_arm("R", 1.0)]
	visible = false


func _bone(begins: String, side: String) -> int:
	for bone: int in rig.get_bone_count():
		if rig.get_bone_name(bone).begins_with(begins + "." + side + "_"): return bone
	return -1


## An arm's bones, and its hand's own axes: along the fingers, out of the palm.
func _read_arm(side: String, sign_side: float) -> Dictionary:
	var chain: Array[int] = []
	for part: String in ["DEF-upper_arm", "DEF-upper_arm.", "DEF-forearm", "DEF-forearm.", "DEF-hand"]:
		if part.ends_with("."):
			for bone: int in rig.get_bone_count():
				if rig.get_bone_name(bone).begins_with(part + side + ".001_"): chain.append(bone)
		else:
			chain.append(_bone(part, side))
	var hand := rig.get_bone_global_rest(chain[4])
	var to_hand := hand.affine_inverse()
	var index := to_hand * rig.get_bone_global_rest(_bone("DEF-f_index.01", side)).origin
	var middle := to_hand * rig.get_bone_global_rest(_bone("DEF-f_middle.01", side)).origin
	var pinky := to_hand * rig.get_bone_global_rest(_bone("DEF-f_pinky.01", side)).origin
	var along := middle.normalized()
	var palm := along.cross(index - pinky).normalized() * -sign_side
	along = (along - palm * along.dot(palm)).normalized()
	var hinge := along.cross(palm).normalized()
	var fingers: Array = []
	for finger: String in ["f_index", "f_middle", "f_ring", "f_pinky"]:
		var bones: Array[int] = []
		var bends: Array[float] = []
		for joint: int in 3:
			var bone := _bone("DEF-%s.0%d" % [finger, joint + 1], side)
			bones.append(bone)
			var turn := to_hand.basis * rig.get_bone_global_rest(bone).basis.y
			bends.append(atan2(turn.dot(palm), turn.dot(along)))
		fingers.append({"bones": bones, "bends": bends})
	# At rest the thumb points out of the palm: on a surface it has to lie beside the hand, or it
	# goes into what the hand is on. Measured here: the turn at its root that brings its tip level.
	var thumb: Array[Transform3D] = []
	for joint: int in 3: thumb.append(to_hand * rig.get_bone_global_rest(_bone("DEF-thumb.0%d" % (joint + 1), side)))
	var tip := thumb[2].origin + (thumb[2].origin - thumb[1].origin) * 1.0 - thumb[0].origin
	var level := asin(clampf(tip.dot(palm) / tip.length(), -1.0, 1.0))
	var root_high := thumb[0].origin.dot(palm)
	var thumb_flat := asin(clampf((PALM_THICK - 0.011 - root_high) / tip.length(), -1.0, 1.0)) - level
	var thumb_hook := asin(clampf((KNUCKLE_THICK - 0.007 - root_high) / tip.length(), -1.0, 1.0)) - level
	var shoulder := rig.get_bone_global_rest(chain[0]).origin
	var elbow := rig.get_bone_global_rest(chain[2]).origin
	var globals: Array[Transform3D] = []
	for bone: int in chain: globals.append(rig.get_bone_global_rest(bone))
	return {"side": sign_side, "chain": chain, "globals": globals, "along": along, "palm": palm, "hinge": hinge,
		"axes": Basis(along, palm, hinge), "centre": middle * 0.62 + palm * PALM_THICK, "knuckles": middle + palm * KNUCKLE_THICK,
		"fingers": fingers, "thumb": _bone("DEF-thumb.01", side), "thumb_at": thumb[0], "thumb_axis": tip.cross(palm).normalized(), "thumb_turns": [0.0, thumb_flat, thumb_hook, thumb_hook + THUMB_OVER], "upper": shoulder.distance_to(elbow), "lower": elbow.distance_to(hand.origin)}


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or moves == null or not player.parkour_enabled: return
	moves.tick_view(player, delta)


func _process(_delta: float) -> void:
	pose()
	_free_gun_hand(is_instance_valid(player) and moves != null and player.parkour_enabled and moves.armed_climb())


## On a one-handed climb the gun's own left arm lets go of it, or there would be two left hands:
## its upper arm is drawn in to nothing at the shoulder, below the picture, while the bare left
## arm takes the edge. Put back the moment the climb ends. This runs after the gun has posed its
## arms (a late process priority), so the gun's own pass does not undo it within the frame.
var _gun_arm_off := false
var _right_off := -1       # the move whose right hand has gone to the gun
func _free_gun_hand(off: bool) -> void:
	if off == _gun_arm_off and not off: return
	var gun: Node = player.get("uzi_viewmodel")
	if not is_instance_valid(gun): return
	for found: Node in gun.find_children("*", "Skeleton3D", true, false):
		var skeleton := found as Skeleton3D
		for bone: int in skeleton.get_bone_count():
			if skeleton.get_bone_name(bone).begins_with("DEF-upper_arm.L_"):
				skeleton.set_bone_pose_scale(bone, Vector3.ONE * (0.001 if off else 1.0))
	_gun_arm_off = off


## Sets both arms for this moment.
func pose() -> void:
	if rig == null or not is_instance_valid(player) or not is_instance_valid(player.camera): return
	var shown: bool = player.parkour_enabled and player.alive and not player.fly_mode and moves.show != ""
	if visible != shown: visible = shown
	if not shown:
		_serial = -1
		return
	if _serial != moves.serial:
		_serial = moves.serial
		_right_off = -1
		_keys = _lines_for(moves.show, moves.marks, moves.edge)
	# The gun brought up part-way through a climb: the right hand keeps what it has done so far,
	# then leaves the edge and goes down out of the picture to take the gun.
	if moves.armed and _right_off != _serial:
		_right_off = _serial
		var now: float = moves.show_time
		var kept: Array = []
		for key: Dictionary in _keys[1]:
			if float(key.t) <= now: kept.append(key)
		if kept.is_empty(): kept.append(_away(0.0, 1.0))
		kept.append(_away(now + 0.14, 1.0))
		_keys[1] = kept
	var eye: Transform3D = player.camera.global_transform
	var lens := get_viewport().get_camera_3d()
	_chest = lens != null and is_instance_valid(player.bodycam) and lens == player.bodycam.lens
	# The arms' own space: feet under the eyes, turned with the body.
	var body := Basis(Vector3.UP, player.global_rotation.y)
	_root.global_transform = Transform3D(body * Basis(Vector3.UP, PI), eye.origin - Vector3.UP * 1.58)
	_world_to_rig = rig.global_transform.affine_inverse()
	light.global_position = eye * Vector3(0.0, 0.28, 0.18)
	light.light_energy = 0.85
	for bone: int in _rests.size():
		rig.set_bone_pose_position(bone, _rests[bone].origin)
		rig.set_bone_pose_rotation(bone, _rests[bone].basis.get_rotation_quaternion())
	for n: int in 2: _pose_arm(n, eye, body)


# ---- one arm --------------------------------------------------------------------------------------

func _pose_arm(n: int, eye: Transform3D, body: Basis) -> void:
	var arm: Dictionary = _arms[n]
	var now := _hand_at(_keys[n], moves.show_time, eye, body, arm)
	var hand: Transform3D = now.hand
	on_world[n] = now.world
	var side: float = arm.side
	var bend: Array = now.bend
	# The shoulders lean with half of the head's nod, then come as near as the hand needs,
	# always staying under the bottom of the picture: their cut ends are never seen.
	var nod := clampf(eye.basis.get_euler().x, -1.2, 0.9)
	var trunk := body * Basis(Vector3.RIGHT, nod * 0.45)
	var shoulder := eye.origin + trunk * Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)
	var view := eye.affine_inverse()
	var half := tan(deg_to_rad(player.camera.fov * 0.5) + 0.05)
	var lens := get_viewport().get_camera_3d()
	var plain := not _chest
	var upper: float = arm.upper
	var lower: float = arm.lower
	var wrist := hand.origin
	var start := shoulder
	var elbow := shoulder
	var direction := Vector3.DOWN
	var fold := 0.0
	var pole := Vector3.DOWN
	for attempt: int in 3:
		shoulder = _lean_to(start, wrist, view if plain else lens.global_transform.affine_inverse(), eye if plain else lens.global_transform, half, plain)
		var reach := wrist.distance_to(shoulder)
		# Nothing more to give: the hand comes short of its mark instead of the arm stretching.
		if reach > upper + lower - 0.002: wrist = shoulder + (wrist - shoulder).normalized() * (upper + lower - 0.002)
		var distance := wrist.distance_to(shoulder)
		direction = (wrist - shoulder) / maxf(distance, 0.0001)
		# The elbow hangs down and out; the hand pulls it into line with its own fingers a
		# little, which is what keeps a planted wrist from folding.
		var fingers := (hand.basis * (arm.along as Vector3)).normalized()
		pole = body * Vector3(0.62 * side, -0.80, 0.42) - fingers * 0.55
		pole = pole - direction * pole.dot(direction)
		if pole.length_squared() < 0.0001: pole = body * Vector3(side, 0.0, 0.0)
		pole = pole.normalized()
		var along := (upper * upper - lower * lower + distance * distance) / (2.0 * maxf(distance, 0.0001))
		elbow = shoulder + direction * along + pole * sqrt(maxf(0.0, upper * upper - along * along))
		fold = rad_to_deg((wrist - elbow).angle_to(fingers))
		if attempt == 2 or fold < WRIST_LIMIT: break
		# A wrist bends back so far and no further: past that the heel of the hand comes up and
		# the hand rolls over its knuckles, the fingers staying where they are.
		var tip := deg_to_rad(minf(fold - WRIST_LIMIT + 6.0, 40.0))
		var pivot := hand * (arm.knuckles as Vector3)
		var hinge := (hand.basis * (arm.hinge as Vector3)).normalized()
		hand.basis = Basis(hinge, tip) * hand.basis
		hand.origin = pivot - hand.basis * (arm.knuckles as Vector3)
		bend[0] = float(bend[0]) - rad_to_deg(tip)
		wrist = hand.origin
	var loose: float = now.loose
	if loose > 0.0 and fold > 8.0:
		# A hand that holds nothing lies nearly in line with its arm.
		var fingers := (hand.basis * (arm.along as Vector3)).normalized()
		var fore := (wrist - elbow).normalized()
		var about := fingers.cross(fore)
		if about.length_squared() > 0.0001:
			var ease := deg_to_rad(fold) * 0.62 * loose
			hand.basis = Basis(about.normalized(), ease) * hand.basis
			fold -= rad_to_deg(ease)
	misses[n] = wrist.distance_to(hand.origin)
	var seen := view * shoulder
	ends_seen[n] = plain and seen.z < 0.06 and seen.y > -half * maxf(-seen.z, 0.0) - 0.07
	hand.origin = wrist
	wrists[n] = fold

	# Into the arms' own space, and onto the bones.
	var turn := _world_to_rig.basis
	var s := _world_to_rig * shoulder
	var e := _world_to_rig * elbow
	var w := _world_to_rig * wrist
	var hand_rig := Basis((turn * hand.basis).orthonormalized())
	var rests: Array[Transform3D] = arm.globals
	var chain: Array[int] = arm.chain
	var up_rest := (rests[2].origin - rests[0].origin).normalized()
	var low_rest := (rests[4].origin - rests[2].origin).normalized()
	# Both long bones turn about the same hinge, so the elbow bends the way an elbow does.
	var plane_rest := up_rest.cross(low_rest).normalized()
	var up_now := (e - s).normalized()
	var low_now := (w - e).normalized()
	var plane_now := up_now.cross(low_now)
	plane_now = plane_now.normalized() if plane_now.length_squared() > 0.0004 else (turn * pole).cross(up_now).normalized()
	var up_turn := _frame(up_now, plane_now) * _frame(up_rest, plane_rest).inverse()
	var low_turn := _frame(low_now, plane_now) * _frame(low_rest, plane_rest).inverse()
	# The forearm takes the hand's twist along its length; the wrist itself does not twist.
	var settled := low_turn * rests[4].basis
	var swing := Quaternion(low_now, low_now)
	var palm_want := hand_rig * (arm.palm as Vector3)
	var palm_has := settled * (arm.palm as Vector3)
	palm_want = (palm_want - low_now * palm_want.dot(low_now))
	palm_has = (palm_has - low_now * palm_has.dot(low_now))
	var twist := 0.0
	if palm_want.length_squared() > 0.01 and palm_has.length_squared() > 0.01:
		twist = palm_has.normalized().signed_angle_to(palm_want.normalized(), low_now)
	swing = Quaternion(low_now, twist)
	var half_turn := Basis(Quaternion(low_now, twist * 0.35)) * low_turn
	var full_turn := Basis(swing.slerp(Quaternion.IDENTITY, 0.18)) * low_turn
	var upper_turn := Basis(Quaternion(up_now, twist * 0.10)) * up_turn
	rig.set_bone_global_pose(chain[0], Transform3D(upper_turn * rests[0].basis, s))
	rig.set_bone_global_pose(chain[1], Transform3D(upper_turn * rests[1].basis, s + up_turn * (rests[1].origin - rests[0].origin)))
	rig.set_bone_global_pose(chain[2], Transform3D(half_turn * rests[2].basis, e))
	rig.set_bone_global_pose(chain[3], Transform3D(full_turn * rests[3].basis, e + low_turn * (rests[3].origin - rests[2].origin)))
	rig.set_bone_global_pose(chain[4], Transform3D(hand_rig, w))

	# The fingers, each joint about the knuckles' line, from how it lies at rest to the bend asked.
	var f := 0
	for finger: Dictionary in arm.fingers:
		var parent := Transform3D(hand_rig, w)
		var whole := 0.0
		var given := 0.0
		for joint: int in 3:
			var bone: int = finger.bones[joint]
			var pose_now := parent * _rests[bone]
			# The little finger's side closes a touch more than the first finger's.
			whole += deg_to_rad(float(bend[joint]) * (0.94 + 0.05 * float(f)))
			var need := whole - float(finger.bends[joint]) - given
			given += need
			pose_now.basis = Basis((hand_rig * (arm.hinge as Vector3)).normalized(), need) * pose_now.basis
			rig.set_bone_global_pose(bone, pose_now)
			parent = pose_now
		f += 1
	var thumb: Transform3D = arm.thumb_at
	thumb.basis = Basis(arm.thumb_axis as Vector3, float(now.thumb)) * thumb.basis
	rig.set_bone_global_pose(arm.thumb, Transform3D(hand_rig, w) * thumb)


## A shoulder brought near enough for the hand, always staying under the bottom of the picture
## or behind the eyes.
func _lean_to(shoulder: Vector3, wrist: Vector3, view: Transform3D, eye: Transform3D, half: float, plain: bool) -> Vector3:
	for _pass: int in 6:
		var gap := wrist - shoulder
		if gap.length() > REACH: shoulder += gap.normalized() * (gap.length() - REACH)
		var at := view * shoulder
		if not plain:
			# The chest camera sits between the shoulders: they stay beside its glass, not in front.
			at.z = maxf(at.z, 0.03)
			at.x = maxf(absf(at.x), 0.21) * signf(at.x)
			shoulder = eye * at
			continue
		if -at.z <= -0.06: continue
		var low := -half * maxf(-at.z, 0.0) - 0.125
		if at.y > low:
			at.y = low
			shoulder = eye * at
	return shoulder


func _frame(x: Vector3, z: Vector3) -> Basis:
	z = (z - x * z.dot(x)).normalized()
	return Basis(x, z.cross(x), z)


## Where a hand is now: between two keys, each worked out in the world as it stands this frame.
func _hand_at(keys: Array, t: float, eye: Transform3D, body: Basis, arm: Dictionary) -> Dictionary:
	var a: Dictionary = keys[0]
	var b: Dictionary = keys[0]
	var f := 0.0
	for n: int in range(1, keys.size()):
		b = keys[n]
		if t <= float(b.t):
			f = clampf((t - float(a.t)) / maxf(float(b.t) - float(a.t), 0.0001), 0.0, 1.0)
			break
		a = b
	f = smoothstep(0.0, 1.0, f)
	var one := _placed(a, eye, body, arm)
	var two := _placed(b, eye, body, arm)
	var bend: Array[float] = []
	for joint: int in 3: bend.append(lerpf(a.bend[joint], b.bend[joint], f))
	var turned := one.basis.get_rotation_quaternion().slerp(two.basis.get_rotation_quaternion(), f)
	var turns: Array = arm.thumb_turns
	var thumb := lerpf(turns[a.thumb], turns[b.thumb], f)
	return {"thumb": thumb, "hand": Transform3D(Basis(turned), one.origin.lerp(two.origin, f)), "bend": bend, "loose": (1.0 - f if a.space == VIEW else 0.0) + (f if b.space == VIEW else 0.0), "world": (a.down and b.down) or (a.down and f < 0.01) or (b.down and f > 0.99)}


func _placed(key: Dictionary, eye: Transform3D, body: Basis, arm: Dictionary) -> Transform3D:
	var along: Vector3 = key.along
	var palm: Vector3 = key.palm
	var at: Vector3 = key.at
	match int(key.space):
		VIEW:
			along = eye.basis * along
			palm = eye.basis * palm
			# From the chest more is seen below, so out of the picture is further down.
			if key.away and _chest: at += Vector3(0.0, -0.42, 0.40)
			at = eye * at
		BODY:
			along = body * along
			palm = body * palm
			at = eye.origin + body * at
	along = along.normalized()
	palm = (palm - along * palm.dot(along)).normalized()
	var hand := Basis(along, palm, along.cross(palm)) * (arm.axes as Basis).inverse()
	var held: Vector3 = arm.knuckles if key.hooked else arm.centre
	return Transform3D(hand, at - hand * held)


# ---- each move's own lines ---------------------------------------------------------------------------

func _key(t: float, space: int, at: Vector3, along: Vector3, palm: Vector3, bend: Array[float], hooked := false) -> Dictionary:
	# (A hand hooked over an edge lays its thumb on the top beside the first finger, as a flat hand
	# does: with the hooked turn it stood up and back, and read as a pointing finger from behind.)
	return {"t": t, "space": space, "at": at, "along": along, "palm": palm, "bend": bend, "hooked": hooked, "thumb": 0 if space != WORLD else (3 if hooked else 1), "down": space == WORLD, "away": false}


## Out of the picture, under its lower edge, hanging easily.
func _away(t: float, s: float) -> Dictionary:
	var key := _key(t, VIEW, Vector3(0.23 * s, -0.46, -0.26), Vector3(-0.12 * s, 0.35, -1.0), Vector3(-0.35 * s, -1.0, -0.2), EASY)
	key.away = true
	return key


func _swung(t: float, at: Vector3, along: Vector3, palm: Vector3, bend: Array[float]) -> Dictionary:
	return _key(t, VIEW, at, along, palm, bend)


## Flat on a top, the heel of the hand just in from the edge; on a thin rail the fingers close
## over the far side of it.
func _flat_on(t: float, on: Dictionary, hold: Dictionary, s: float, lifted := 0.0, deep := -1.0) -> Dictionary:
	var up: Vector3 = hold.normal
	var into: Vector3 = on.into
	var thin: bool = float(hold.deep) < 0.13
	var out := minf(0.075, float(hold.deep) * 0.5) if thin else 0.085
	if deep >= 0.0 and not thin: out = clampf(deep, 0.085, maxf(float(hold.deep) - 0.08, 0.085))
	var along := (into - (on.across as Vector3) * s * 0.10).normalized()
	along = (along - up * along.dot(up)).normalized()
	var at: Vector3 = (hold.near as Vector3) + into * out + up * lifted - into * lifted * 0.5
	var bend := FLAT
	if lifted > 0.0: bend = OPEN
	elif thin: bend = GRIP
	var key := _key(t, WORLD, at, along, -up, bend)
	key.down = lifted <= 0.0
	return key


## Hung on an edge: the palm to the wall, the fingers bent over and lying on the top.
func _hooked_on(t: float, on: Dictionary, hold: Dictionary, s: float, lifted := 0.0) -> Dictionary:
	var into: Vector3 = on.into
	var along := (Vector3.UP - (on.across as Vector3) * s * 0.06).normalized()
	var at: Vector3 = (hold.near as Vector3) - into * (0.004 + lifted * 0.6) + Vector3.UP * (0.006 + lifted)
	var key := _key(t, WORLD, at, along, into, OPEN if lifted > 0.0 else HOOK, true)
	key.down = lifted <= 0.0
	return key


func _lines_for(which: String, m: Dictionary, on: Dictionary) -> Array:
	var lines: Array = [[], []]
	for n: int in 2:
		var s := -1.0 if n == 0 else 1.0
		var hold: Dictionary = on.get("left" if n == 0 else "right", {"held": false})
		lines[n] = _line(which, m, on, hold, s)
	return lines


func _line(which: String, m: Dictionary, on: Dictionary, hold: Dictionary, s: float) -> Array:
	var left := s < 0.0
	var end: float = m.get("end", moves.show_length)
	match which:
		"jump":
			# From a stand both arms are thrown up together and pull the body after them.
			return [_away(0.0, s),
				_swung(0.09, Vector3(0.22 * s, -0.25, -0.40), Vector3(-0.10 * s, 0.55, -1.0), Vector3(-0.30 * s, -1.0, -0.4), OPEN),
				_swung(0.22, Vector3(0.235 * s, -0.085, -0.46), Vector3(-0.16 * s, 0.95, -0.75), Vector3(-0.25 * s, -0.6, -1.0), OPEN),
				_swung(0.42, Vector3(0.26 * s, -0.16, -0.45), Vector3(-0.05 * s, 0.35, -1.0), Vector3(-0.15 * s, -1.0, -0.2), OPEN),
				_away(0.66, s)]
		"running jump":
			# On the run the arms go opposite ways, as the legs do, and change over in the air.
			if left:
				return [_away(0.0, s),
					_swung(0.10, Vector3(-0.15, -0.20, -0.46), Vector3(0.22, 0.45, -1.0), Vector3(0.75, -0.75, 0.0), EASY),
					_swung(0.26, Vector3(-0.17, -0.13, -0.50), Vector3(0.18, 0.30, -1.0), Vector3(0.55, -1.0, 0.0), OPEN),
					_swung(0.46, Vector3(-0.33, -0.23, -0.40), Vector3(-0.30, 0.10, -1.0), Vector3(0.15, -1.0, -0.1), OPEN),
					_away(0.70, s)]
			return [_away(0.0, s),
				_swung(0.14, Vector3(0.42, -0.33, -0.30), Vector3(0.45, -0.05, -1.0), Vector3(-0.30, -1.0, 0.1), EASY),
				_swung(0.28, Vector3(0.40, -0.24, -0.38), Vector3(0.50, 0.10, -1.0), Vector3(-0.10, -1.0, 0.0), OPEN),
				_swung(0.48, Vector3(0.24, -0.20, -0.46), Vector3(-0.10, 0.25, -1.0), Vector3(-0.35, -1.0, 0.0), OPEN),
				_away(0.72, s)]
		"landing":
			return [_away(0.0, s),
				_swung(0.09, Vector3(0.27 * s, -0.25, -0.40), Vector3(0.20 * s, 0.10, -1.0), Vector3(0.0, -1.0, -0.25), OPEN),
				_away(0.32, s)]
		"heavy landing":
			if not bool(hold.get("held", false)):
				return [_away(0.0, s), _swung(0.14, Vector3(0.34 * s, -0.18, -0.42), Vector3(0.35 * s, 0.2, -1.0), Vector3(0.0, -1.0, -0.2), OPEN), _away(end * 0.9, s)]
			var late := 0.02 if left else 0.0
			return [_away(0.0, s), _flat_on(0.11 + late, on, hold, s, 0.16, 0.0), _flat_on(0.20 + late, on, hold, s, 0.0, 0.0), _flat_on(end * 0.60 + late * 2.0, on, hold, s, 0.0, 0.0),
				_away(end * 0.95, s)]
		"hurdle":
			# No hand goes down. The arm on the side of the trailing leg reaches out over the leading one.
			if left:
				return [_away(0.0, s),
					_swung(lerpf(0.0, float(m.on), 0.7), Vector3(-0.10, -0.21, -0.48), Vector3(0.50, 0.05, -1.0), Vector3(0.15, -1.0, 0.1), EASY),
					_swung(m.off, Vector3(-0.07, -0.25, -0.46), Vector3(0.62, -0.05, -1.0), Vector3(0.1, -1.0, 0.1), EASY),
					_away(end + 0.14, s)]
			return [_away(0.0, s),
				_swung(m.off, Vector3(0.47, -0.34, -0.26), Vector3(0.65, -0.2, -1.0), Vector3(-0.6, -1.0, 0.3), FIST),
				_away(end + 0.10, s)]
		"stride up":
			return [_away(0.0, s),
				_swung(float(m.on) * 0.8, Vector3(0.21 * s, (-0.20 if left else -0.32), -0.42), Vector3(-0.15 * s, 0.25, -1.0), Vector3(-0.6 * s, -1.0, 0.0), EASY),
				_away(end, s)]
		"speed vault":
			if left and bool(hold.get("held", false)):
				return [_away(0.0, s), _flat_on(maxf(float(m.plant) - 0.06, 0.03), on, hold, s, 0.10), _flat_on(m.plant, on, hold, s), _flat_on(m.leave, on, hold, s),
					_swung(float(m.leave) + 0.12, Vector3(-0.36, -0.44, -0.18), Vector3(-0.35, -0.2, -1.0), Vector3(0.2, -1.0, 0.3), EASY), _away(end + 0.12, s)]
			# The free arm goes forward and across, to keep the shoulders square to the run.
			return [_away(0.0, s),
				_swung(m.plant, Vector3(0.27 * s, -0.20, -0.46), Vector3(-0.45 * s, 0.12, -1.0), Vector3(-0.35 * s, -1.0, 0.0), EASY),
				_swung(m.leave, Vector3(0.31 * s, -0.15, -0.47), Vector3(-0.25 * s, 0.22, -1.0), Vector3(-0.20 * s, -1.0, -0.1), OPEN),
				_away(end + 0.12, s)]
		"kong vault":
			if not bool(hold.get("held", false)): return [_away(0.0, s), _swung(m.plant, Vector3(0.26 * s, -0.16, -0.50), Vector3(0, 0.1, -1), Vector3(0, -1, 0), OPEN), _away(end, s)]
			# A dive: both arms go out long in front, the hands strike together and push behind.
			var far := clampf(float(on.through) * 0.45, 0.10, 0.40)
			return [_away(0.0, s),
				_swung(float(m.plant) * 0.55, Vector3(0.19 * s, -0.11, -0.52), Vector3(-0.04 * s, 0.15, -1.0), Vector3(0.0, -1.0, -0.15), OPEN),
				_flat_on(m.plant, on, hold, s, 0.0, far), _flat_on(m.leave, on, hold, s, 0.0, far),
				# After the push the arms come back round in front for the landing, palms down, so the
				# picture is never empty between the push and the gun coming back up.
				_swung(float(m.leave) + 0.08, Vector3(0.33 * s, -0.36, -0.30), Vector3(0.20 * s, -0.2, -1.0), Vector3(-0.2 * s, -1.0, 0.3), EASY),
				_swung(lerpf(float(m.leave), end, 0.75), Vector3(0.28 * s, -0.27, -0.42), Vector3(0.10 * s, 0.05, -1.0), Vector3(-0.15 * s, -1.0, -0.1), EASY),
				_away(end + 0.16, s)]
		"step vault":
			if not left and bool(hold.get("held", false)):
				return [_away(0.0, s), _flat_on(maxf(float(m.plant) - 0.08, 0.04), on, hold, s, 0.09), _flat_on(m.plant, on, hold, s), _flat_on(m.leave, on, hold, s),
					_away(float(m.leave) + 0.22, s)]
			# The other arm rides out to the side and comes forward as that leg goes through.
			return [_away(0.0, s),
				_swung(lerpf(float(m.plant), float(m.off), 0.35), Vector3(0.36 * s, -0.14, -0.40), Vector3(0.45 * s, 0.25, -1.0), Vector3(0.15 * s, -1.0, -0.1), OPEN),
				_swung(m.off, Vector3(0.25 * s, -0.19, -0.45), Vector3(0.0, 0.15, -1.0), Vector3(-0.25 * s, -1.0, 0.0), EASY),
				_away(float(m.off) + 0.17, s)]
		"step-up":
			if not bool(hold.get("held", false)): return [_away(0.0, s), _swung(m.on, Vector3(0.34 * s, -0.2, -0.42), Vector3(0.3 * s, 0.1, -1), Vector3(0, -1, 0), OPEN), _away(end, s)]
			var lag := 0.0 if left else 0.03
			return [_away(0.0, s), _flat_on(float(m.plant) - 0.05 + lag, on, hold, s, 0.10), _flat_on(float(m.plant) + lag, on, hold, s), _flat_on(float(m.leave) + lag, on, hold, s),
				_away(float(m.leave) + 0.22, s)]
		"climb-up", "wall run", "ledge catch":
			return _climb_line(which, m, on, hold, s)
		"hang":
			if not bool(hold.get("held", false)): return [_away(0.0, s)]
			# Stopped part-way up a climb: the hands are already over the edge and stay there.
			if bool(m.get("from_climb", false)): return [_hooked_on(0.0, on, hold, s), _hooked_on(100000.0, on, hold, s)]
			return [_away(0.0, s), _flat_on(m.plant, on, hold, s), _flat_on(m.over, on, hold, s), _hooked_on(lerpf(m.over, m.hands, 0.5), on, hold, s, 0.05), _hooked_on(m.hands, on, hold, s), _hooked_on(100000.0, on, hold, s)]
		"slide":
			# He keeps the gun in both hands through a slide (the owner, 2026-12-16): no bare arm
			# shows; the gun's own arms hold it and he can aim and fire.
			return [_away(0.0, s)]
		"roll":
			# Over one shoulder: the right arm is laid across in front, the left hand takes the ground.
			if left:
				return [_away(0.0, s),
					_swung(0.09, Vector3(-0.17, -0.05, -0.40), Vector3(0.25, 0.75, -0.8), Vector3(0.1, -0.5, -1.0), OPEN),
					_swung(0.26, Vector3(-0.22, 0.02, -0.33), Vector3(0.55, 0.65, -0.6), Vector3(0.1, -0.2, -1.0), OPEN),
					_swung(0.42, Vector3(-0.24, -0.20, -0.30), Vector3(0.60, 0.30, -0.7), Vector3(0.3, -0.8, -0.4), EASY),
					_away(0.62, s)]
			return [_away(0.0, s),
				_swung(0.10, Vector3(0.10, -0.12, -0.36), Vector3(-0.90, 0.35, -0.45), Vector3(-0.2, -0.6, -1.0), EASY),
				_swung(0.30, Vector3(0.00, -0.13, -0.29), Vector3(-1.0, 0.10, -0.15), Vector3(-0.1, -0.5, -1.0), FIST),
				_swung(0.46, Vector3(0.10, -0.24, -0.32), Vector3(-0.8, 0.10, -0.6), Vector3(-0.2, -1.0, -0.2), EASY),
				_away(0.64, s)]
	return [_away(0.0, s)]


## Up a wall. Standing, both hands go up and take the edge together. In a wall run the right
## hand pushes off the wall below it first and the left one takes the edge before the right. A
## catch from the air is one blow of both hands. Then the hands turn over into a press, one
## before the other, and stay down until the feet are up.
func _climb_line(which: String, m: Dictionary, on: Dictionary, hold: Dictionary, s: float) -> Array:
	var left := s < 0.0
	if not bool(hold.get("held", false)): return [_away(0.0, s), _swung(m.hands, Vector3(0.3 * s, -0.1, -0.4), Vector3(0, 0.7, -1), Vector3(0, -0.6, -1), OPEN), _away(m.on, s)]
	var line: Array = []
	var takes: float = m.hands
	var turns := lerpf(float(m.pull), float(m.turn), 0.62)
	var first := left
	if m.get("from_hang", false):
		line = [_hooked_on(0.0, on, hold, s)]
	else:
		line = [_away(0.0, s)]
		match which:
			"wall run":
				if not left:
					var slap: Vector3 = (hold.near as Vector3) - (on.into as Vector3) * 0.004 + (on.across as Vector3) * 0.06
					slap.y = lerpf(player.global_position.y + 1.62, float(on.top_y), 0.35)
					var touch := maxf(float(m.foot) - 0.02, 0.07)
					line.append(_key(touch, WORLD, slap, Vector3(0, 1, 0) + (on.across as Vector3) * 0.25, on.into, FLAT))
					line.append(_key(maxf(lerpf(float(m.foot), takes, 0.45), touch + 0.04), WORLD, slap - Vector3.UP * 0.03, Vector3(0, 1, 0) + (on.across as Vector3) * 0.25, on.into, FLAT))
					takes += 0.07
				else: takes -= 0.03
				first = not left
			"ledge catch":
				line.append(_swung(maxf(takes * 0.45, 0.04), Vector3(0.22 * s, 0.02, -0.44), Vector3(-0.05 * s, 0.9, -0.7), Vector3(0, -0.6, -1), OPEN))
			_:
				line.append(_swung(takes * 0.5, Vector3(0.21 * s, 0.00, -0.42), Vector3(-0.05 * s, 1.0, -0.6), Vector3(0, -0.5, -1), OPEN))
				if left: takes += 0.02
		line.append(_hooked_on(takes - 0.035, on, hold, s, 0.05))
		line.append(_hooked_on(takes, on, hold, s))
	var over := turns - (0.10 if first else 0.0)
	if which == "ledge catch": over = turns - 0.05
	line.append(_hooked_on(over - 0.04, on, hold, s))
	line.append(_flat_on(over + 0.05, on, hold, s, 0.06))
	line.append(_flat_on(over + 0.13, on, hold, s))
	line.append(_flat_on(float(m.leave) - (0.0 if first else 0.05), on, hold, s))
	line.append(_away(float(m.off) + 0.18, s))
	return line
