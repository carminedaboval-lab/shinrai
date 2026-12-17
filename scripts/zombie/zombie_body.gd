extends Node3D
## A zombie's body: what it looks like, how it holds itself, and what happens to it when it is hit.
##
## The owner's direction (2026-11-29): zombies whose limbs come off, gory, and that move well.
## The body is a human model the project already owns (a mixamo rig with walking, running and
## idle clips), so nothing is brought in from outside. On top of the clip that is playing, a
## pass over the skeleton every frame makes it a zombie's: the back hunched, the head hung to
## one side, the arms up and reaching when it has seen somebody, one leg dragged. A hit drives
## the struck part back on a spring, so the body answers every blow where it landed.
##
## THE BODY IS IN PARTS. Each has its own health (zombie.gd keeps it):
##   head, torso, and on each side: upper arm, forearm, thigh, shin.
## A part that is destroyed comes OFF: its bones are drawn in to the joint it hung from, so
## the limb is gone from the body; the joint is closed with a stump of flesh and bone; and
## the limb itself is thrown clear as a real loose piece (ZombieGore.limb): the same model
## again with everything but that limb drawn in to its cut end, riding a rigid body. Taking
## the upper arm takes the forearm with it, and a thigh takes its shin.
##
## Which part a shot hit is worked out from the shot itself: the part whose bone the line of
## the shot passes nearest (part_on_line). No hit shapes ride the bones, so any weapon that
## reaches the zombie at all can ask.

const MODEL := "res://assets/characters/urban_explorer_2050/urban_explorer_2050_body.glb"
const SKIN_SHADER := "res://scripts/zombie/zombie_skin.gdshader"
const Gore := preload("res://scripts/zombie/zombie_gore.gd")
const GONE := Vector3(0.0001, 0.0001, 0.0001)
## The layer the parts' hit shapes are on: in no body's mask, so nothing walks into them; a shot
## (whose line looks at every layer) finds them.
const HIT_LAYER := 1 << 20
## A forearm's shape goes on past the wrist by this much: a reaching hand can be shot too.
const HAND_LONG := 0.12
## An attack's timing (seconds from its start): the hands land, the teeth land, it is over.
const GRAB_LANDS := 0.20
const SWIPE_WIND := 0.16           # the swiping arm drawn back
const SWIPE_LANDS := 0.28
const BITE_LANDS := 0.42
const ATTACK_LASTS := 0.95
## The dragged foot's toe is kept this high off the ground (skeleton space, metres).
const TOE_LOW := 0.035
const TOE_HIGH := 0.06
const TWITCH_RISE := 0.05        # seconds a misfiring muscle takes to pull
## Jiggle: the loose parts of the body lag behind where the clip and the pass put them and
## overshoot a little, as flesh and limp limbs do (the owner, 2026-11-30: "a sort of jiggle ...
## to be more real looking"). Each is a spring on the bone's far end, in the world, so it is
## driven by what the body really does: its steps, turns, stops, surges and hits. An arm held
## out is stiff (its muscles are working); hanging, it is loose, but never so loose that it
## swings in time with the steps (each step would pump it up, as a push does a swing): every
## spring here springs back faster than a step comes. The hands have none: a hand is 6 cm to the
## knuckles, so the same lag is a large turn of it, it shook, and a real wrist hardly flops; it
## rides its forearm. And every spring is damped nearly to the point where it settles without
## bouncing (the arms exactly to it: they lag and follow, never overshoot): the parts lag and swing out from what the body does, but do not wobble after (a
## bouncier tuning made the hanging hands shake). Per bone: its far end, how
## stiff loose and held (1/s²), how damped loose and held (1/s), and the most it may lag (rad).
const JIGGLE := [
	["Spine2", "Neck", 300.0, 300.0, 21.0, 21.0, 0.12],
	["Head", "HeadTop_End", 120.0, 120.0, 12.0, 12.0, 0.25],
	["LeftArm", "LeftForeArm", 130.0, 230.0, 23.0, 30.0, 0.35],
	["LeftForeArm", "LeftHand", 160.0, 260.0, 25.0, 32.0, 0.35],
	["RightArm", "RightForeArm", 130.0, 230.0, 23.0, 30.0, 0.35],
	["RightForeArm", "RightHand", 160.0, 260.0, 25.0, 32.0, 0.35],
]
## A part: the bone it starts at, the bone its far end is, how thick it is, and what goes with it.
const PARTS := {
	"head": {"bone": "Head", "end": "HeadTop_End", "thick": 0.11, "with": []},
	"torso": {"bone": "Spine", "end": "Neck", "thick": 0.19, "with": []},
	"left_upper_arm": {"bone": "LeftArm", "end": "LeftForeArm", "thick": 0.055, "with": ["left_forearm"]},
	"left_forearm": {"bone": "LeftForeArm", "end": "LeftHand", "thick": 0.045, "with": []},
	"right_upper_arm": {"bone": "RightArm", "end": "RightForeArm", "thick": 0.055, "with": ["right_forearm"]},
	"right_forearm": {"bone": "RightForeArm", "end": "RightHand", "thick": 0.045, "with": []},
	"left_thigh": {"bone": "LeftUpLeg", "end": "LeftLeg", "thick": 0.085, "with": ["left_shin"]},
	"left_shin": {"bone": "LeftLeg", "end": "LeftFoot", "thick": 0.060, "with": []},
	"right_thigh": {"bone": "RightUpLeg", "end": "RightLeg", "thick": 0.085, "with": ["right_shin"]},
	"right_shin": {"bone": "RightLeg", "end": "RightFoot", "thick": 0.060, "with": []},
}


const Ragdoll := preload("res://scripts/zombie/zombie_ragdoll.gd")
## Bones whose drawn place is kept each frame, in the world (`posed`): for the zombie and tests.
const WATCHED := ["Hips", "Spine2", "Neck", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "LeftToe_End", "RightToe_End"]


## The pass over the skeleton, after the clip has posed it.
class Pose extends SkeletonModifier3D:
	var body: Node3D
	func _process_modification_with_delta(delta: float) -> void:
		var started := Time.get_ticks_usec()
		if is_instance_valid(body): body.pose(delta)
		ZombieTime.spent += Time.get_ticks_usec() - started


## How long every zombie's pass over its skeleton has taken, all told (microseconds), for a test.
class ZombieTime:
	static var spent := 0


var model: Node3D
var skeleton: Skeleton3D
var animator: AnimationPlayer
var ready_for_use := false
## Set by the zombie: how far the arms are up (0 hanging, 1 reaching), whether it is on its
## belly, and how far through dying it is (0 alive, 1 down).
var reach := 0.0
var crawling := false
var dying := 0.0
## Which side it drags (-1 left, +1 right) and how badly (0..1); which way the head hangs.
var limp_side := 1.0
var limp := 0.5
var head_hang := 1.0
## How this one holds itself, set by the zombie from its own dice so no two are alike (the
## owner, 2026-11-29: "the poses are all the same"). Per arm, [left, right]: how far it comes
## up when it reaches (one may stay hanging), how high it is held (+ up), how wide, how bent at
## the elbow. And how bent the wrist is, how hunched the back, one shoulder dropped, and where
## in its sway and its walk it is (so a crowd does not move in step).
var arm_up := [1.0, 1.0]
var arm_high := [-0.1, -0.1]
var arm_wide := [0.16, 0.16]
var arm_bend := [0.22, 0.22]
var wrist := 0.05
var hunch := 1.0
var shoulder_drop := 0.0
var time_offset := 0.0
## Set by the zombie when it is infected (zombie.gd): its walk locked where it is (seized).
var clip_hold := false
var _started := false
var gone: Dictionary = {}          # part -> true once it is off
var drawn: Dictionary = {}         # bone index -> its pose as drawn (skeleton space), see drawn_pose
var _drawn_bones: Array[int] = []
var _hit_shapes: Dictionary = {}   # part -> its HitShape
## Where the watched bones are drawn now, in the world (after every pass, ragdoll included).
var posed: Dictionary = {}
## Dead: the ragdoll its body has become (zombie_ragdoll.gd), once it has been built.
var ragdoll: Node3D
var _pass_over: SkeletonModifier3D
var _limp_wanted: Dictionary = {}  # set at death until the next pass builds the ragdoll

var _bones: Dictionary = {}        # short name -> bone index
var _up := Vector3.UP              # up, in the skeleton's own space (a rig may be built lying down)
var _forward := Vector3.BACK       # the way the body faces, in the skeleton's own space
var _pitch_axis := Vector3.RIGHT   # turning about this tips the top of the body forward
var _kicks: Dictionary = {}        # bone index -> {"at": Vector3 (axis * angle), "going": Vector3}
var _clip := ""
var _time := 0.0
var _crawl := 0.0
var _hips_rest := Vector3.ZERO
var _stumps: Dictionary = {}
## Set by the zombie: how far into a rush it is (0..1); how far its arms are put out to catch a
## fall (0..1), and which way the ground is that they reach for (in the world).
var lunge := 0.0
var brace := 0.0
var brace_toward := Vector3.DOWN
var pike := 0.0                   # going over: how far it folds at the hips and its knee gives
var _brace_way := Vector3.DOWN
var _attack := ""                 # "grab" or "bite" while one is under way
var _attack_t := 0.0
var _swipe_side := 1                # which arm swipes: -1 left, +1 right
var _attack_at := Vector3.ZERO
var _buckle := [0.0, 0.0]         # left, right knee: how far a hit has folded it (on springs)
var _buckle_v := [0.0, 0.0]
var _lean := Vector3.ZERO         # the upper body on springs: x forward, y turned, z to the side
var _lean_v := Vector3.ZERO
var _head_lag := 0.0
var _head_lag_v := 0.0
var _neck_was := 0.0
var _neck_rise := 0.0
var _neck_accel := 0.0
var _last_yaw := 0.0
var _last_moving := Vector3.ZERO
var _body_accel := Vector3.ZERO    # the body's speeding up / slowing down (world), for the jiggle
var _bad_down := 0.0               # +1 while the dragged leg's foot is the one down
var _still := false                # standing still (move_as): the zombie's own idle takes over
var _idle := 0.0
var _idle_raw := 0.0
var _toe_fix := 0.0               # the dragged knee's correction (radians), changed smoothly
var _idle_bones: Array[int] = []
const IDLE_BONES := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]
var _jiggle: Dictionary = {}       # bone index -> [far end where it lags to (world), its velocity]
var _arm_held := [0.0, 0.0]        # how far each arm is held up by its muscles this frame
## For a test: the most any part lagged behind its pose this frame (radians, as drawn).
var jiggle_lag := 0.0
## For a test: the jiggle can be switched off, to measure what the clip does on its own.
var jiggle_on := true
var jiggle_worst := ""


func _ready() -> void:
	_time = time_offset
	if not ResourceLoader.exists(MODEL): return
	model = (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	for found: Node in model.find_children("*", "Skeleton3D", true, false):
		skeleton = found as Skeleton3D
		break
	for found: Node in model.find_children("*", "AnimationPlayer", true, false):
		animator = found as AnimationPlayer
		break
	if skeleton == null: return
	for i: int in skeleton.get_bone_count():
		_bones[skeleton.get_bone_name(i).trim_prefix("mixamorig_")] = i
	for needed: String in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftToeBase"]:
		if not _bones.has(needed):
			push_warning("zombie body: the model has no bone %s" % needed)
			return
	# The skeleton's own space is not always upright (this rig's armature is turned to stand
	# it up), so up and forward are found in it rather than assumed. Up: the model's up, carried
	# into the skeleton's space. Forward: from heel to toe, with whatever of that is up taken out.
	var to_model: Basis = (model.global_transform.affine_inverse() * skeleton.global_transform).basis.orthonormalized()
	_up = (to_model.inverse() * Vector3.UP).normalized()
	var toe: Vector3 = skeleton.get_bone_global_rest(_bones.LeftToeBase).origin - skeleton.get_bone_global_rest(_bones.LeftFoot).origin
	toe -= _up * toe.dot(_up)
	if toe.length() > 0.01: _forward = toe.normalized()
	_pitch_axis = _up.cross(_forward).normalized()
	_hips_rest = skeleton.get_bone_rest(_bones.Hips).origin
	# The model is turned so that it faces the way its owner does (a body's forward is -Z).
	var in_model: Vector3 = to_model * _forward
	model.rotation.y = PI - atan2(in_model.x, in_model.z)
	print_verbose("zombie body: skeleton up %s forward %s, model turned %.2f" % [str(_up), str(_forward), model.rotation.y])
	if animator != null:
		for clip: String in animator.get_animation_list():
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# Dead, and it shows: the whole body ashen, and blood where it has fed and where it was hurt.
	# One overlay over every part of the model; where the blood lies is this zombie's own.
	if ResourceLoader.exists(SKIN_SHADER):
		var shift := Vector2(randf(), randf())
		var bloody := randf_range(0.35, 0.9)
		var front_in_model: Vector3 = to_model * _forward
		for found: Node in model.find_children("*", "MeshInstance3D", true, false):
			var part := found as MeshInstance3D
			# Up, front and where the feet are, in this mesh's own space (a rig's meshes are
			# not always upright either).
			var to_mesh: Transform3D = part.global_transform.affine_inverse() * model.global_transform
			var skin := ShaderMaterial.new()
			skin.shader = load(SKIN_SHADER)
			skin.set_shader_parameter("blots", Gore.blot_sheet())
			skin.set_shader_parameter("shift", shift)
			skin.set_shader_parameter("bloody", bloody)
			skin.set_shader_parameter("body_up", (to_mesh.basis * Vector3.UP).normalized())
			skin.set_shader_parameter("body_front", (to_mesh.basis * front_in_model).normalized())
			skin.set_shader_parameter("feet", to_mesh.origin)
			skin.set_shader_parameter("metres", 1.0 / maxf(to_mesh.basis.get_scale().y, 0.0001))
			part.material_overlay = skin
	var pass_over := Pose.new()
	pass_over.name = "ZombiePose"
	pass_over.body = self
	skeleton.add_child(pass_over)
	_pass_over = pass_over
	for part: String in PARTS:
		for short: String in [PARTS[part].bone, PARTS[part].end]:
			if _bones.has(short) and not _drawn_bones.has(_bones[short]): _drawn_bones.append(_bones[short])
	_build_hit_shapes()
	for short: String in IDLE_BONES:
		if _bones.has(short): _idle_bones.append(_bones[short])
	ready_for_use = true


## Dead: the body goes limp. On the next pass the ragdoll is built from the pose as drawn.
## `moving` is how it was moving; the push is the killing hit's (which bone, which way, N s).
func go_limp(moving: Vector3, push_bone: String, push_way: Vector3, push: float) -> void:
	if ragdoll != null or skeleton == null: return
	_limp_wanted = {"moving": moving, "bone": push_bone, "way": push_way, "push": push}


func _build_ragdoll(globals: Array, locals: Array) -> void:
	if ragdoll != null: return
	ragdoll = Ragdoll.new()
	ragdoll.name = "Ragdoll"
	add_child(ragdoll)
	ragdoll.build(self, globals, locals, _limp_wanted.moving, _limp_wanted.bone, _limp_wanted.way, _limp_wanted.push)
	_limp_wanted = {}


## The ragdoll has come to rest and written its pose into the skeleton: nothing more is drawn
## over it. (What came off stays drawn in.)
func freeze() -> void:
	for part: String in gone: skeleton.set_bone_pose_scale(_bones[PARTS[part].bone], GONE)
	if _pass_over != null: _pass_over.active = false
	_watch()


func _watch() -> void:
	var to_world := skeleton.global_transform
	for short: String in WATCHED:
		if _bones.has(short): posed[short] = to_world * skeleton.get_bone_global_pose(_bones[short]).origin
	# The bones of every part as drawn, for working out what a shot hit (see drawn_pose).
	for i: int in _drawn_bones: drawn[i] = skeleton.get_bone_global_pose(i)
	_place_hit_shapes(to_world)


## A bone's pose as the body is DRAWN (in the skeleton's space): after the clip and every pass
## over it. Outside the pass the skeleton only knows the clip's pose: an upright walk with the
## arms at the sides, not the hunched, reaching body on the screen, so a shot judged by that
## missed what the player aimed at (the owner, 2026-11-30: "i cant aim or shoot any of them").
func drawn_pose(index: int) -> Transform3D:
	return drawn.get(index, skeleton.get_bone_global_pose(index))


## A part's hit shape: a capsule riding the part's bones as drawn, on its own layer (nothing
## walks into it; a shot finds it). A shot that finds it is passed to the zombie with the part.
class HitShape extends StaticBody3D:
	var zombie: Node
	var part := ""
	func receive_bullet_hit(damage: float, attacker: Object, at: Vector3, direction: Vector3) -> bool:
		return is_instance_valid(zombie) and zombie.has_method("hit_part") and bool(zombie.hit_part(part, damage, attacker, at, direction))


func _build_hit_shapes() -> void:
	for part: String in PARTS:
		var spec: Dictionary = PARTS[part]
		if not _bones.has(spec.bone) or not _bones.has(spec.end): continue
		var shape := HitShape.new()
		shape.name = "Hit_" + part
		shape.zombie = get_parent()
		shape.part = part
		shape.collision_layer = HIT_LAYER
		shape.collision_mask = 0
		shape.top_level = true
		var hold := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = float(spec.thick) + 0.02
		var length: float = skeleton.get_bone_global_rest(_bones[spec.bone]).origin.distance_to(skeleton.get_bone_global_rest(_bones[spec.end]).origin)
		if part.ends_with("forearm"): length += HAND_LONG
		capsule.height = maxf(length + capsule.radius * 2.0, capsule.radius * 2.0 + 0.01)
		# The torso is wide: its round ends would stand a whole radius past the neck, beside the
		# head, and take a shot that missed the head. Its ends stop just past the bones instead.
		if part == "torso": capsule.height = maxf(length + capsule.radius * 0.4, capsule.radius * 2.0 + 0.01)
		hold.shape = capsule
		shape.add_child(hold)
		add_child(shape)
		_hit_shapes[part] = shape


func _place_hit_shapes(to_world: Transform3D) -> void:
	for part: String in _hit_shapes:
		var shape: StaticBody3D = _hit_shapes[part]
		if gone.has(part) or ragdoll != null:
			shape.queue_free()
			_hit_shapes.erase(part)
			continue
		var spec: Dictionary = PARTS[part]
		var a: Vector3 = to_world * drawn_pose(_bones[spec.bone]).origin
		var b: Vector3 = to_world * drawn_pose(_bones[spec.end]).origin
		var along := b - a
		if along.length() < 0.01: continue
		var y := along.normalized()
		if part.ends_with("forearm"): b += y * HAND_LONG
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		shape.global_transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)

## Plays the clip a pace calls for: standing, walking or running, at a speed that matches.
## `backward`: the feet step back (the walk played in reverse), as when it is shoved back.
##
## The stride is not even: a body with a bad leg gets off it quickly and hangs on the good one,
## so the walk runs faster through the bad leg's step and slower through the good one's. How
## uneven is this zombie's own limp.
func move_as(speed: float, backward: bool = false) -> void:
	if animator == null: return
	_still = speed <= 0.1 and not clip_hold
	if clip_hold and _clip != "":
		# Seized: the step stops where it is, a foot maybe still off the ground.
		_ease_clip(0.03 * signf(animator.speed_scale if animator.speed_scale != 0.0 else 1.0))
		return
	var wanted := "Idle_02"
	var rate := 1.0
	if speed > 2.6:
		wanted = "Running"
		rate = clampf(speed / 4.2, 0.6, 1.5)
	elif speed > 0.1:
		wanted = "Walking"
		rate = clampf(speed / 1.35, 0.45, 1.6)
	if not animator.has_animation(wanted): return
	if wanted != _clip:
		_clip = wanted
		animator.play(wanted, 0.4)
		# The first time only: each one starts somewhere of its own in its step, so a crowd is not
		# in step; after that each keeps its own pace. (Jumping to a new point every time it set off
		# showed as a snap of the arms.)
		if not _started:
			_started = true
			animator.seek(fposmod(time_offset * 0.37, maxf(animator.current_animation_length, 0.1)), true)
	if wanted == "Walking" and not backward:
		# Which foot is down is read off the clip as it plays (pose() keeps it).
		rate *= 1.0 + 0.45 * limp * _bad_down
	# (A surge needs nothing more here: its speed is already in `speed`, so the feet keep to the
	# ground. Running the walk faster again on top of it made the arms whip.)
	_ease_clip(-rate if backward else rate)


## The walk's speed changes over about a twentieth of a second, never in one frame: a limb in
## mid-swing cannot stop or start at once (it made the hands whip and shake). Called each physics
## frame (60 a second).
func _ease_clip(wanted: float) -> void:
	animator.speed_scale = lerpf(animator.speed_scale, wanted, 0.3)


## Where a bone is now, in the world.
func bone_at(short: String) -> Vector3:
	if not _bones.has(short): return global_position
	return skeleton.global_transform * drawn_pose(_bones[short]).origin


## The part a shot's line meets first, among the parts still on the body, as they are drawn: of
## the parts it passes through, the one nearest along the line, as a bullet stops at the first thing in its way (an arm held out in front of
## the face takes a shot aimed at the face). "torso" if it passes through none.
func part_on_line(from: Vector3, direction: Vector3) -> String:
	var best := "torso"
	var first := INF
	var nearest_part := "torso"
	var nearest := INF
	var to_local := skeleton.global_transform.affine_inverse()
	var a := to_local * from
	var d := (to_local.basis * direction).normalized()
	for part: String in PARTS:
		if gone.has(part): continue
		var spec: Dictionary = PARTS[part]
		var p0: Vector3 = drawn_pose(_bones[spec.bone]).origin
		var p1: Vector3 = drawn_pose(_bones[spec.end]).origin if _bones.has(spec.end) else p0 + _up * 0.15
		var met: Vector2 = _line_to_segment(a, d, p0, p1)
		var gap: float = met.x - float(spec.thick)
		if gap < 0.02 and met.y < first:
			first = met.y
			best = part
		if gap < nearest:
			nearest = gap
			nearest_part = part
	if first < INF: return best
	# Through none of them: the one it passes nearest, if it comes within a little of it.
	return nearest_part if nearest < 0.10 else "torso"


## Where a line (a point and a direction, forward only) passes a segment: how near it comes (x)
## and how far along the line that is (y).
static func _line_to_segment(a: Vector3, d: Vector3, p0: Vector3, p1: Vector3) -> Vector2:
	var least := INF
	var at := 0.0
	for n: int in 9:
		var p := p0.lerp(p1, float(n) / 8.0)
		var along := maxf((p - a).dot(d), 0.0)
		var gap := (a + d * along).distance_to(p)
		if gap < least:
			least = gap
			at = along
	return Vector2(least, at)

## Takes a part off: it and whatever hangs from it are drawn in to the joint, and the joint is
## closed with a stump. Returns the parts that went (empty if it was already gone).
func take_off(part: String) -> Array[String]:
	var went: Array[String] = []
	if not PARTS.has(part) or part == "torso" or gone.has(part): return went
	went.append(part)
	for more: String in PARTS[part].with:
		if not gone.has(more): went.append(more)
	for one: String in went: gone[one] = true
	return went


## A blow lands on a part, from `direction` (in the world): the part is driven back and springs
## home. `hard` is how hard, about 1 for a pistol round.
func strike(part: String, direction: Vector3, hard: float = 1.0) -> void:
	if skeleton == null: return
	var way := (skeleton.global_transform.basis.inverse() * direction).normalized()
	var axis := _up.cross(way)
	if axis.length() < 0.05: axis = _pitch_axis
	axis = axis.normalized()
	var bones: Array = []
	match part:
		"head": bones = [["Neck", 0.55], ["Head", 0.45], ["Spine2", 0.12]]
		"torso": bones = [["Spine1", 0.22], ["Spine2", 0.30], ["Neck", -0.12]]
		_:
			bones = [[PARTS[part].bone, 0.75], ["Spine2", 0.10]]
	for entry: Array in bones:
		if not _bones.has(entry[0]): continue
		var index: int = _bones[entry[0]]
		var kick: Dictionary = _kicks.get(index, {"at": Vector3.ZERO, "going": Vector3.ZERO})
		kick.going += axis * float(entry[1]) * hard * 9.0
		_kicks[index] = kick


func _turn(bone: int, axis: Vector3, angle: float) -> void:
	if absf(angle) < 0.0001: return
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(axis, angle) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


## Its teeth or hands go for `at` (a point in the world: the chest of the one it caught).
## "grab": the hands close on it, then the bite; "bite": the bite alone (no arms, or lying down).
func attack(kind: String, at: Vector3, side: int = 1) -> void:
	_attack = kind
	_swipe_side = side
	_attack_t = 0.0
	_attack_at = at


## A muscle fires on its own (an infected one, zombie.gd): the bone jerks about `axis` (skeleton
## space) and springs back, as a struck one does.
func twitch(short: String, axis: Vector3, hard: float) -> void:
	if skeleton == null or not _bones.has(short) or axis.length() < 0.01: return
	var index: int = _bones[short]
	var kick: Dictionary = _kicks.get(index, {"at": Vector3.ZERO, "going": Vector3.ZERO})
	# A muscle takes a few hundredths of a second to pull: the push builds over that, not at once.
	kick.drive = (kick.get("drive", Vector3.ZERO) as Vector3) + axis.normalized() * hard
	_kicks[index] = kick


## Called off (it was hit, or died) part way through.
func stop_attack() -> void:
	_attack = ""


func _grab_weight() -> float:
	if _attack != "grab": return 0.0
	return smoothstep(0.0, GRAB_LANDS, _attack_t) * (1.0 - smoothstep(0.72, ATTACK_LASTS, _attack_t))


func _swipe_weight() -> float:
	if _attack != "swipe": return 0.0
	return smoothstep(0.0, SWIPE_WIND, _attack_t) * (1.0 - smoothstep(0.45, 0.75, _attack_t))


func _bite_weight() -> float:
	if _attack != "grab" and _attack != "bite": return 0.0
	return smoothstep(BITE_LANDS - 0.24, BITE_LANDS, _attack_t) * (1.0 - smoothstep(BITE_LANDS + 0.10, BITE_LANDS + 0.38, _attack_t))


func _arm_count() -> int:
	var count := 0
	for side: String in ["left", "right"]:
		if not gone.has(side + "_upper_arm") and not gone.has(side + "_forearm"): count += 1
	return count


## A hit throws the body about: `way` is the shot's way (in the world), `hard` about 1 for a
## pistol round. Its push turns the upper body about the hips as a shove on that spot would
## (a shoulder hit turns the torso, a hit in the back pitches it forward); a hard hit to a leg
## buckles that knee.
func react(part: String, way: Vector3, hard: float) -> void:
	if skeleton == null: return
	var push := (skeleton.global_transform.basis.inverse() * way).normalized()
	if part.contains("thigh") or part.contains("shin"):
		if hard >= 0.7:
			var i := 0 if part.begins_with("left") else 1
			_buckle_v[i] = float(_buckle_v[i]) + 9.0 * hard
		return
	var lever := _up * 0.35
	match part:
		"head": lever = _up * 0.6
		"left_upper_arm", "left_forearm": lever = _up * 0.4 + _pitch_axis * 0.20
		"right_upper_arm", "right_forearm": lever = _up * 0.4 - _pitch_axis * 0.20
	var turn := lever.cross(push)
	_lean_v += Vector3(turn.dot(_pitch_axis), turn.dot(_up), turn.dot(_forward)) * 12.0 * hard


## The springs the upper body rides on, and what drives them: the body's own turning and
## speeding up or slowing down (it lags behind both), and the shoulders' rise and fall, which
## the loose head follows late.
func _body_motion(delta: float) -> void:
	if delta <= 0.0: return
	var owner := get_parent() as Node3D
	var turn_rate := 0.0
	var ahead_accel := 0.0
	if owner != null:
		var yaw := owner.global_rotation.y
		turn_rate = clampf(wrapf(yaw - _last_yaw, -PI, PI) / delta, -6.0, 6.0)
		_last_yaw = yaw
		if owner is CharacterBody3D:
			var moving := (owner as CharacterBody3D).velocity
			moving.y = 0.0
			var accel := (moving - _last_moving) / delta
			_last_moving = moving
			_body_accel = _body_accel.lerp(accel, clampf(delta * 20.0, 0.0, 1.0))
			ahead_accel = clampf(accel.dot(-owner.global_transform.basis.z), -8.0, 8.0)
	var drive := Vector3(-ahead_accel * 0.9, -turn_rate * 3.6, 0.0) * (1.0 - _crawl)
	_lean_v += (-_lean * 60.0 - _lean_v * 9.0 + drive) * delta
	_lean += _lean_v * delta
	_lean = _lean.clamp(Vector3.ONE * -0.6, Vector3.ONE * 0.6)
	for i: int in 2:
		var b: float = _buckle[i]
		var bv: float = _buckle_v[i]
		bv += (-b * 45.0 - bv * 8.0) * delta
		b = clampf(b + bv * delta, 0.0, 1.2)
		if b <= 0.0: bv = maxf(bv, 0.0)
		_buckle[i] = b
		_buckle_v[i] = bv
	# The neck's rise and fall from the clip; the head is a weight on it that lags.
	var neck_height := skeleton.get_bone_global_pose(_bones.Neck).origin.dot(_up)
	var rise := (neck_height - _neck_was) / delta
	_neck_accel = lerpf(_neck_accel, clampf((rise - _neck_rise) / delta, -30.0, 30.0), clampf(delta * 15.0, 0.0, 1.0))
	_neck_was = neck_height
	_neck_rise = rise
	_head_lag_v += (-_head_lag * 110.0 - _head_lag_v * 7.0 + _neck_accel * 1.2 * (1.0 - _crawl)) * delta
	_head_lag = clampf(_head_lag + _head_lag_v * delta, -0.3, 0.3)
	if _attack != "": _attack_t += delta
	if _attack_t >= ATTACK_LASTS: _attack = ""


## The dragged foot is kept with its toes on the ground: lifted if the clip would put it into
## the ground, let down if the clip would lift it clear. Done by the knee's bend alone.
func _toe_on_ground(knee: int, toe: int, weight: float, delta: float) -> void:
	# The bend that would put the toe where it belongs this frame...
	var needed := 0.0
	for n: int in 2:
		var height := skeleton.get_bone_global_pose(toe).origin.dot(_up)
		var wanted := clampf(height, TOE_LOW, TOE_HIGH)
		if absf(wanted - height) < 0.002: break
		_turn(knee, _pitch_axis, 0.05)
		var tried := skeleton.get_bone_global_pose(toe).origin.dot(_up)
		_turn(knee, _pitch_axis, -0.05)
		var slope := (tried - height) / 0.05
		# (A leg nearly straight barely lifts its toe by bending: no answer there, leave it.)
		if absf(slope) < 0.03: break
		var step := clampf((wanted - height) / slope, -0.3, 0.3)
		_turn(knee, _pitch_axis, step)
		needed += step
	# ...but the knee only goes there as fast as a knee moves; worked out afresh every frame it
	# could flip from one answer to another (it snapped 30 degrees in one frame).
	_turn(knee, _pitch_axis, -needed)
	_toe_fix = move_toward(_toe_fix, needed, delta * 10.0)
	_turn(knee, _pitch_axis, _toe_fix * weight)


## Reaching, the palm faces down (the owner, 2026-11-30: "i want the palms to face down more"):
## the hand is rolled about the forearm's line until its palm faces the ground, most of the roll
## in the forearm (a forearm turns the hand over, the wrist does not twist) and the rest at the
## wrist. Which way the palm faces is read from the fingers, which curl toward it.
func _palm_down(fore: int, hand: int, side: float, weight: float) -> void:
	var prefix := "Left" if side < 0.0 else "Right"
	var knuckle: int = _bones.get(prefix + "HandMiddle1", -1)
	var tip: int = _bones.get(prefix + "HandMiddle3", -1)
	if knuckle < 0 or tip < 0: return
	var hand_at := skeleton.get_bone_global_pose(hand).origin
	var along := (skeleton.get_bone_global_pose(hand).origin - skeleton.get_bone_global_pose(fore).origin).normalized()
	var curl := skeleton.get_bone_global_pose(tip).origin - skeleton.get_bone_global_pose(knuckle).origin
	curl -= along * curl.dot(along)
	var down := -_up - along * (-_up).dot(along)
	if curl.length() < 0.004 or down.length() < 0.1: return
	var roll := curl.normalized().signed_angle_to(down.normalized(), along) * weight
	_turn(fore, along, roll * 0.65)
	_turn(hand, along, roll * 0.35)


## Two bones, an upper arm and a forearm, turned so the hand reaches `target` (skeleton space),
## the elbow bending toward `pole`. `weight` 0..1 blends from the pose as it was.
func _reach(arm: int, fore: int, hand: int, target: Vector3, pole: Vector3, weight: float) -> void:
	var a := skeleton.get_bone_global_pose(arm).origin
	var e := skeleton.get_bone_global_pose(fore).origin
	var h := skeleton.get_bone_global_pose(hand).origin
	var upper := a.distance_to(e)
	var lower := e.distance_to(h)
	var to := target - a
	var dir := to.normalized()
	var d := clampf(to.length(), 0.05, (upper + lower) * 0.995)
	var cos_a := clampf((upper * upper + d * d - lower * lower) / (2.0 * upper * d), -1.0, 1.0)
	var bend := pole - dir * pole.dot(dir)
	if bend.length() < 0.01: bend = _pitch_axis.cross(dir)
	bend = bend.normalized()
	var elbow := a + dir * (cos_a * upper) + bend * (sqrt(1.0 - cos_a * cos_a) * upper)
	var pose := skeleton.get_bone_global_pose(arm)
	pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion((e - a).normalized(), (elbow - a).normalized()), weight)) * pose.basis
	skeleton.set_bone_global_pose(arm, pose)
	var fore_pose := skeleton.get_bone_global_pose(fore)
	var hand_now := skeleton.get_bone_global_pose(hand).origin
	var wrist := a + dir * d
	fore_pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion((hand_now - fore_pose.origin).normalized(), (wrist - fore_pose.origin).normalized()), weight)) * fore_pose.basis
	skeleton.set_bone_global_pose(fore, fore_pose)


## The jiggle springs, one step (see JIGGLE). Lying down or bracing on its hands, the arms carry
## weight and do not swing; a hand closing on somebody is held where it closes.
func _jiggle_pass(delta: float) -> void:
	var dt := clampf(delta, 0.001, 0.05)
	var to_world := skeleton.global_transform
	var from_world := to_world.affine_inverse()
	var free := (1.0 - _crawl) * (1.0 - brace)
	var grab := _grab_weight()
	jiggle_lag = 0.0
	# The body's own speeding up and slowing down, felt by its loose parts as a push the other way.
	var shove: Vector3 = (to_world.basis.inverse() * _body_accel).limit_length(25.0)
	for spec: Array in JIGGLE:
		if not _bones.has(spec[0]) or not _bones.has(spec[1]): continue
		var short: String = spec[0]
		var side := 0 if short.begins_with("Left") else (1 if short.begins_with("Right") else -1)
		var held := 1.0
		var amount := free
		if side >= 0:
			var name := "left" if side == 0 else "right"
			if gone.has(name + "_upper_arm") or (gone.has(name + "_forearm") and not short.ends_with("Arm")): continue
			held = float(_arm_held[side])
			amount *= 1.0 - maxf(grab, _swipe_weight() if (side == 0 and _swipe_side < 0) or (side == 1 and _swipe_side > 0) else 0.0)
		var bone: int = _bones[short]
		var pose := skeleton.get_bone_global_pose(bone)
		# In the body's own space: a body walking steadily does not leave its arms behind (worked in
		# the world, a steady walk held every spring trailing, the arms lifted up and out); only the
		# body speeding up, slowing down and bobbing moves them, through `shove` below.
		var origin: Vector3 = pose.origin
		var target: Vector3 = skeleton.get_bone_global_pose(_bones[spec[1]]).origin
		var length := origin.distance_to(target)
		if length < 0.005: continue
		var state: Array = _jiggle.get(bone, [])
		if state.is_empty() or (state[0] as Vector3).distance_to(target) > 0.8: state = [target, Vector3.ZERO]
		var p: Vector3 = state[0]
		var v: Vector3 = state[1]
		var stiff := lerpf(spec[2], spec[3], held)
		var damp := lerpf(spec[4], spec[5], held)
		# In short steps, so a slow frame cannot make the spring overshoot and shake.
		var steps := ceili(dt / 0.006)
		var h := dt / float(steps)
		for s: int in steps:
			v += ((target - p) * stiff - v * damp - shove) * h
			p += v * h
		p = origin + (p - origin).normalized() * length
		var now := (target - origin).normalized()
		var want := (p - origin).normalized()
		var lag := now.angle_to(want)
		# A soft limit (it gets harder to lag further), never a hard stop.
		var most: float = spec[6]
		var allowed := most * tanh(lag / most)
		if lag > 0.0001 and allowed < lag:
			want = now.slerp(want, allowed / lag)
			p = origin + want * length
			lag = allowed
		_jiggle[bone] = [p, v]
		if amount < 0.01 or lag < 0.0005: continue
		if lag * amount > jiggle_lag: jiggle_worst = short
		jiggle_lag = maxf(jiggle_lag, lag * amount)
		var arc := Quaternion(now, want)
		pose.basis = Basis(Quaternion.IDENTITY.slerp(arc, amount)) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)


## The face never hangs further down than this (radians): a hunched body lifts its head to see
## what it is after (the owner, 2026-11-30: "head lays too low at times"). Coming at somebody
## about 20 degrees down at most; standing with nothing to see, about 32.
const FACE_DOWN_HUNTING := 0.35
const FACE_DOWN_STANDING := 0.56


## After everything else: if the face points further down than it may, the neck and head lift it
## back to the limit, the neck taking some and the head the rest. It can still hang to the side.
func _keep_head_up() -> void:
	if _crawl > 0.3 or brace > 0.3 or gone.has("head") or _bite_weight() > 0.05: return
	var most := lerpf(FACE_DOWN_HUNTING, FACE_DOWN_STANDING, _idle * (1.0 - clampf(reach, 0.0, 1.0)))
	for step: Array in [[_bones.Neck, 0.4], [_bones.Head, 1.0]]:
		var face := _face()
		var down := asin(clampf(-face.dot(_up), -1.0, 1.0))
		if down <= most: return
		var flat := face - _up * face.dot(_up)
		if flat.length() < 0.05: flat = _forward
		var wanted := (flat.normalized() * cos(most) - _up * sin(most)).normalized()
		var pose := skeleton.get_bone_global_pose(step[0])
		pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(face, wanted), float(step[1]))) * pose.basis
		skeleton.set_bone_global_pose(step[0], pose)


## Which way the face points now (skeleton space).
func _face() -> Vector3:
	var rest := skeleton.get_bone_global_rest(_bones.Head).basis.orthonormalized()
	var held := skeleton.get_bone_global_pose(_bones.Head).basis.orthonormalized()
	return (held * (rest.inverse() * _forward)).normalized()


## The pass itself: called by the skeleton once the clip has posed it.
func pose(delta: float) -> void:
	if not ready_for_use: return
	if ragdoll != null:
		# Dead: the bones follow the ragdoll's pieces; what came off stays drawn in.
		ragdoll.write()
		for part: String in gone: skeleton.set_bone_pose_scale(_bones[PARTS[part].bone], GONE)
		_watch()
		return
	_time += delta
	_crawl = move_toward(_crawl, 1.0 if crawling else 0.0, delta * 2.2)
	var standing := (1.0 - _crawl) * (1.0 - brace)
	# The clip must not walk the body off its owner: the hips stay over the feet's middle.
	var hips := skeleton.get_bone_pose_position(_bones.Hips)
	var hips_parent := skeleton.get_bone_parent(_bones.Hips)
	if hips_parent < 0:
		# Only its height is the clip's; across the ground it stays where the rig rests.
		skeleton.set_bone_pose_position(_bones.Hips, _hips_rest + _up * (hips - _hips_rest).dot(_up))
	var slow: int = _bones.LeftUpLeg if limp_side < 0.0 else _bones.RightUpLeg
	var knee: int = _bones.LeftLeg if limp_side < 0.0 else _bones.RightLeg
	var foot: int = _bones.LeftFoot if limp_side < 0.0 else _bones.RightFoot
	var toe: int = _bones.get("LeftToe_End" if limp_side < 0.0 else "RightToe_End", foot)
	var good_toe: int = _bones.get("RightToe_End" if limp_side < 0.0 else "LeftToe_End", foot)
	# Which foot the clip has down now (the walk's timing hangs on it: see move_as).
	var bad_low := skeleton.get_bone_global_pose(toe).origin.dot(_up) - skeleton.get_bone_global_pose(good_toe).origin.dot(_up)
	_bad_down = lerpf(_bad_down, clampf(-bad_low * 25.0, -1.0, 1.0), clampf(delta * 12.0, 0.0, 1.0))
	_body_motion(delta)
	# Standing still. The model's own idle is a living person at ease (a hand on the hip, weight
	# shifting, looking about: the owner, 2026-11-30, "that pose ... needs to go"). Standing, a
	# zombie has no will to hold itself: the body sags from the rig's plain standing pose, the bad
	# leg loose (the drag below lets it trail, toes down), the hips dropped onto the good one, the
	# arms hanging dead (below), the head lolling, a slow sway.
	# Eased in and out, never at a constant rate: a constant rate starts the arms moving at full
	# speed in one frame (it showed as the hands jumping when it set off).
	_idle_raw = move_toward(_idle_raw, 1.0 if _still and _crawl < 0.01 and brace < 0.01 and _attack == "" else 0.0, delta * 2.0)
	_idle = smoothstep(0.0, 1.0, _idle_raw)
	if _idle > 0.001:
		for bone: int in _idle_bones:
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion(), _idle))
		var sag := skeleton.get_bone_pose_position(_bones.Hips)
		skeleton.set_bone_pose_position(_bones.Hips, sag.lerp(_hips_rest - _up * 0.03 + _pitch_axis * limp_side * 0.035, _idle))
		var good_knee: int = _bones.RightLeg if limp_side < 0.0 else _bones.LeftLeg
		var good_thigh: int = _bones.RightUpLeg if limp_side < 0.0 else _bones.LeftUpLeg
		_turn(good_thigh, _pitch_axis, -0.07 * _idle)
		_turn(good_knee, _pitch_axis, 0.14 * _idle)
	# The dragged leg: it swings half as far, trails behind, its toes pointed down and kept on the
	# ground, scraping, instead of lifting clear the way the clip lifts it.
	skeleton.set_bone_pose_rotation(slow, skeleton.get_bone_rest(slow).basis.get_rotation_quaternion().slerp(skeleton.get_bone_pose_rotation(slow), 1.0 - 0.55 * limp))
	skeleton.set_bone_pose_rotation(knee, skeleton.get_bone_rest(knee).basis.get_rotation_quaternion().slerp(skeleton.get_bone_pose_rotation(knee), 1.0 - 0.65 * limp))
	if standing > 0.01:
		_turn(slow, _pitch_axis, 0.16 * limp * standing)
		_turn(foot, _pitch_axis, 0.38 * limp * standing)
		_toe_on_ground(knee, toe, standing, delta)
	# A hard hit to a leg buckles that knee: it folds, the hips drop over it and the body leans
	# onto that side, then it straightens as the leg takes the weight again.
	for i: int in 2:
		var b: float = _buckle[i]
		if b < 0.001: continue
		var up_leg: int = _bones.LeftUpLeg if i == 0 else _bones.RightUpLeg
		var shin: int = _bones.LeftLeg if i == 0 else _bones.RightLeg
		_turn(up_leg, _pitch_axis, -0.45 * b * standing)
		_turn(shin, _pitch_axis, 1.05 * b * standing)
		var hip_pose := skeleton.get_bone_pose_position(_bones.Hips)
		skeleton.set_bone_pose_position(_bones.Hips, hip_pose - _up * 0.10 * b * standing)
	if pike > 0.001:
		_turn(_bones.Spine, _pitch_axis, 0.5 * pike)
		_turn(_bones.Spine1, _pitch_axis, 0.2 * pike)
		for shin: int in [_bones.LeftLeg, _bones.RightLeg]: _turn(shin, _pitch_axis, 0.7 * pike)
		for thigh: int in [_bones.LeftUpLeg, _bones.RightUpLeg]: _turn(thigh, _pitch_axis, -0.35 * pike)
	# Hunched, the head hung to one side and forward, swaying a little out of step with the walk.
	var sway := (sin(_time * 1.3) * 0.035 + sin(_time * 2.9 + 1.7) * 0.015) * (1.0 + 1.2 * _idle)
	_turn(_bones.Spine, _forward, limp_side * 0.05 * limp + sway + _lean.z * 0.7)
	# The upper body is carried on springs (_body_motion): it lags behind a turn, rocks back when
	# the body sets off and forward when it stops, and is thrown about by hits.
	_turn(_bones.Spine, _pitch_axis, _lean.x * 0.55)
	_turn(_bones.Spine1, _up, _lean.y * 0.5)
	_turn(_bones.Spine2, _up, _lean.y * 0.5)
	_turn(_bones.Spine1, _pitch_axis, (0.14 * hunch + 0.12 * lunge) * (1.0 - _crawl) + _lean.x * 0.3)
	_turn(_bones.Spine2, _pitch_axis, (0.17 * hunch + 0.14 * lunge) * (1.0 - _crawl))
	_turn(_bones.Spine2, _forward, shoulder_drop * (1.0 - _crawl))
	_turn(_bones.Neck, _pitch_axis, lerpf(0.20 - 0.14 * lunge + 0.22 * _idle, -0.75, _crawl) - 0.5 * brace)
	_turn(_bones.Head, _forward, head_hang * (0.26 + 0.12 * _idle) + sin(_time * 0.7) * (0.03 + 0.05 * _idle))
	# The head is loose on a dead neck: it nods behind every rise and fall of the shoulders.
	_turn(_bones.Head, _pitch_axis, _head_lag)
	# The arms: hanging dead by its sides as the clip carries them, or up and reaching: each
	# upper arm is AIMED where a zombie's goes (out in front, a little down, a little wide), so
	# the reach is the same whatever the clip was doing with the arms. Rushing, they are thrown
	# out level at what it wants. Falling, they are put out to the ground to catch it. On its
	# belly they reach ahead along the ground in turn and pull it along.
	var to_skeleton := skeleton.global_transform.affine_inverse()
	var going_for: Vector3 = to_skeleton * _attack_at
	# A swipe: the torso turns away as the arm is drawn back, then whips round into the blow.
	var swipe := _swipe_weight()
	if swipe > 0.001:
		var s := float(_swipe_side)
		var twist := (-0.35 * s * smoothstep(0.0, SWIPE_WIND, _attack_t) + 0.8 * s * smoothstep(SWIPE_WIND, SWIPE_LANDS + 0.06, _attack_t)) * (1.0 - smoothstep(0.45, 0.75, _attack_t))
		_turn(_bones.Spine1, _up, twist * 0.5)
		_turn(_bones.Spine2, _up, twist * 0.5)
	_brace_way = (to_skeleton.basis * brace_toward).normalized()
	for side: float in [-1.0, 1.0]:
		var arm: int = _bones.LeftArm if side < 0.0 else _bones.RightArm
		var fore: int = _bones.LeftForeArm if side < 0.0 else _bones.RightForeArm
		var hand: int = _bones.LeftHand if side < 0.0 else _bones.RightHand
		var i := 0 if side < 0.0 else 1
		var wide := _pitch_axis * (-side) * float(arm_wide[i])       # the body's own left is along the pitch axis
		var weight := clampf(maxf(reach * float(arm_up[i]), lunge), 0.0, 1.0)
		_arm_held[i] = weight
		var held := weight
		var aim := _forward * 0.95 + _up * (float(arm_high[i]) + sin(_time * (1.7 + 0.5 * float(i)) + side * 1.3) * 0.05) + wide
		# Standing and not reaching: hanging dead, a little forward of the thighs.
		var hang := clampf(_idle * (1.0 - weight), 0.0, 1.0)
		if hang > 0.0:
			aim = aim.lerp(-_up + _forward * 0.12 + wide * 0.7, hang)
			weight = maxf(weight, hang)
		aim = aim.lerp(_forward * 0.95 - _up * 0.02 + wide * 0.7, lunge)
		if brace > 0.0:
			aim = aim.lerp(_brace_way + wide * 1.4, brace)
			weight = maxf(weight, brace)
		if _crawl > 0.0:
			# Lying down, ahead is where its head points: the skeleton's up.
			var pull := sin(_time * 3.2 + (0.0 if side < 0.0 else PI))
			var ahead := _up * (0.75 + 0.2 * pull) + _forward * (0.45 - 0.25 * pull) + wide * 1.6
			aim = aim.lerp(ahead, _crawl)
			weight = maxf(weight, _crawl)
		if weight > 0.001:
			# The elbow the clip bends is eased partly out (not stretched straight: the owner,
			# 2026-11-30, "the arm less stretched"), then the arm is aimed.
			skeleton.set_bone_pose_rotation(fore, skeleton.get_bone_pose_rotation(fore).slerp(skeleton.get_bone_rest(fore).basis.get_rotation_quaternion(), weight * 0.55))
			var pose := skeleton.get_bone_global_pose(arm)
			var now: Vector3 = (skeleton.get_bone_global_pose(fore).origin - pose.origin).normalized()
			var arc := Quaternion(now, aim.normalized())
			# The shoulder blade goes some of the way with the arm, as it does in a body; the arm
			# alone turning at the joint pinched the shoulder out of place.
			var blade: int = _bones.get("LeftShoulder" if side < 0.0 else "RightShoulder", -1)
			if blade >= 0:
				var blade_pose := skeleton.get_bone_global_pose(blade)
				blade_pose.basis = Basis(Quaternion.IDENTITY.slerp(arc, 0.22 * weight)) * blade_pose.basis
				skeleton.set_bone_global_pose(blade, blade_pose)
				pose = skeleton.get_bone_global_pose(arm)
				now = (skeleton.get_bone_global_pose(fore).origin - pose.origin).normalized()
				arc = Quaternion(now, aim.normalized())
			pose.basis = Basis(Quaternion.IDENTITY.slerp(arc, weight)) * pose.basis
			skeleton.set_bone_global_pose(arm, pose)
			# The forearm: this one's own bend when reaching; hanging, the hands a little forward.
			_turn(fore, _pitch_axis, float(arm_bend[i]) * held * (1.0 - brace) - 0.25 * hang)			# The hand: the clip lets it flop from the wrist; reaching, it is held out along the
			# forearm, cocked as this one holds it (clawing up, or level).
			var finger: int = _bones.get("LeftHandMiddle1" if side < 0.0 else "RightHandMiddle1", -1)
			if hand >= 0 and finger >= 0:
				var hand_pose := skeleton.get_bone_global_pose(hand)
				var fore_way: Vector3 = (hand_pose.origin - skeleton.get_bone_global_pose(fore).origin).normalized()
				var hand_way: Vector3 = (skeleton.get_bone_global_pose(finger).origin - hand_pose.origin).normalized()
				var want: Vector3 = Basis(_pitch_axis, wrist * (1.0 - hang)) * fore_way
				hand_pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(hand_way, want.normalized()), weight * (1.0 - brace))) * hand_pose.basis
				skeleton.set_bone_global_pose(hand, hand_pose)
				if held > 0.01: _palm_down(fore, hand, side, held * (1.0 - brace))
		# The grab: the hands close on the one it caught, either side of the chest.
		var grab := _grab_weight()
		if grab > 0.001 and not gone.has(("left" if side < 0.0 else "right") + "_forearm") and not gone.has(("left" if side < 0.0 else "right") + "_upper_arm"):
			var at := going_for + wide * 1.05 - _forward * 0.12
			_reach(arm, fore, hand, at, -_up + wide * 2.0 - _forward * 0.4, grab)
			if hand >= 0: _turn(hand, _pitch_axis, -0.4 * grab)
		# The swipe: one arm drawn back and out, then raked across through where the victim is and
		# on past it, the elbow out.
		if swipe > 0.001 and int(side) == _swipe_side:
			var out := _pitch_axis * (-side)
			var shoulder := skeleton.get_bone_global_pose(arm).origin
			var drawn_back := shoulder + out * 0.45 + _up * 0.10 - _forward * 0.05
			var blow := going_for + out * 0.05
			var past := going_for - out * 0.5 - _up * 0.15 + _forward * 0.05
			var at := drawn_back
			if _attack_t > SWIPE_WIND: at = drawn_back.lerp(blow, smoothstep(SWIPE_WIND, SWIPE_LANDS, _attack_t))
			if _attack_t > SWIPE_LANDS: at = blow.lerp(past, smoothstep(SWIPE_LANDS, SWIPE_LANDS + 0.12, _attack_t))
			_reach(arm, fore, hand, at, -_up + out - _forward * 0.3, swipe)
	# The bite: the head driven forward and down at the throat, the chest behind it.
	var bite := _bite_weight()
	if bite > 0.001:
		var armless := _arm_count() == 0
		_turn(_bones.Spine2, _pitch_axis, (0.20 if not armless else 0.34) * bite)
		var neck_pose := skeleton.get_bone_global_pose(_bones.Neck)
		var head_now: Vector3 = (skeleton.get_bone_global_pose(_bones.Head).origin - neck_pose.origin).normalized()
		var throat := going_for + _up * 0.18
		var want: Vector3 = (throat - neck_pose.origin).normalized()
		var arc := Quaternion(head_now, want)
		neck_pose.basis = Basis(Quaternion.IDENTITY.slerp(arc, 0.75 * bite)) * neck_pose.basis
		skeleton.set_bone_global_pose(_bones.Neck, neck_pose)
		_turn(_bones.Head, _pitch_axis, 0.35 * bite)
	# Blows: every struck bone is on a spring.
	for index: int in _kicks.keys():
		var kick: Dictionary = _kicks[index]
		var at: Vector3 = kick.at
		var going: Vector3 = kick.going
		var drive: Vector3 = kick.get("drive", Vector3.ZERO)
		if drive.length_squared() > 0.0:
			var used := drive * clampf(delta / TWITCH_RISE, 0.0, 1.0)
			going += used
			drive -= used
			if drive.length() < 0.01: drive = Vector3.ZERO
			kick.drive = drive
		going += (-at * 150.0 - going * 15.0) * delta
		at += going * delta
		kick.at = at
		kick.going = going
		if at.length() < 0.002 and going.length() < 0.02 and drive == Vector3.ZERO:
			_kicks.erase(index)
			continue
		_turn(index, at.normalized(), minf(at.length(), 1.1))
	if jiggle_on: _jiggle_pass(delta)
	_keep_head_up()
	# What has come off is drawn in to its joint. Last, so nothing above opens it out again.
	for part: String in gone:
		skeleton.set_bone_pose_scale(_bones[PARTS[part].bone], GONE)
	_watch()
	# Just died: the pose as drawn now is where the ragdoll starts (built once this pass is over).
	if not _limp_wanted.is_empty() and ragdoll == null:
		var globals: Array = []
		var locals: Array = []
		for i: int in skeleton.get_bone_count():
			globals.append(skeleton.get_bone_global_pose(i))
			locals.append(skeleton.get_bone_pose(i))
		_build_ragdoll.call_deferred(globals, locals)
