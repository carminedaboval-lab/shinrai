extends RefCounted
## The climbing and jumping of the real player (scripts/player.gd), as a helper he owns. The
## moves and their figures come from scripts/parkour/parkour_player.gd and docs/PARKOUR.md; what
## is new is that the body never goes through anything.
##
## A played move is a line of straight pieces for the BODY and a separate, smooth line for the
## EYES. The body is lifted clear of the edge first and crosses after, and every piece is swept
## with the body's own capsule before the move is allowed to begin. The eyes do not copy that
## corner: in a real vault the legs tuck up while the head stays nearly level.
##
## The moves only say what is happening (`show`, `show_time`, `marks`, `edge`). The arms
## (parkour_hands.gd) and the legs (parkour_legs.gd) read that and draw it.
##
## Nothing here runs unless the player's `parkour_enabled` is true.

const Controls := preload("res://scripts/shinrai_input.gd")
const RoofTiles := preload("res://scripts/parkour/roof_tiles.gd")

signal move_started(move: String)
signal move_finished(move: String)

const RADIUS := 0.36
const STAND_HIGH := 1.75
const LOW_HIGH := 1.10
const SLIDE_HIGH := 0.72          # (twice the radius: anything less would shrink the capsule for good)
const FOOT_GAP := 0.025           # the capsule's bottom above the feet, as in player.gd
const STAND_OFF := 0.385          # the body's middle from a face it is held against
const CLEAR := 0.04               # feet over a top while crossing it
const EYE_STAND := 1.58
const EYE_CROUCH := 0.93

# What counts as which move. Heights above the feet.
const LOWEST := 0.36
const HURDLE_HIGH := 0.62
const VAULT_HIGH := 1.25
const VAULT_THROUGH := 1.0
const RUN_PACE := 4.5
## (2.80, up from the study's 2.60: most one-storey eaves and lean-to roofs in the city are 2.6 to
## 2.9 m up, and the owner asked for roofs to be climbable. Default, his to tune.)
const CLIMB_STANDING := 2.80
const CLIMB_HIGH := 2.90
const CATCH_HIGH := 2.25        # (up from 2.00, for the same roofs: default)
const WALL_RUN_FROM := 1.90
const WALKABLE := 0.64
const HEAVY_FALL := 8.0
const HARD_FALL := 10.4
const COYOTE := 0.10
const BUFFER := 0.12
const SLIDE_SECONDS := 0.85
const ROLL_SECONDS := 0.70
const HAND_HALF := 0.21
const HAND_AHEAD := 0.74          # a hand goes down this far in front of the body

## Chest to neck high (the owner, 2026-12-16): one hand pulls him up and the other keeps the gun
## up, so he can aim and fire through the climb and is never stuck in it. The gun held in one hand
## is less accurate and kicks more, by his figures: spread 22 to 27 % wider, recoil 7 to 14 %
## harder, the more so the higher the edge (default: rising with the height across the band).
## (From knee height: the owner asked on 2026-12-16 for short climbs to take the aim as well.)
const ARMED_FROM := 0.45
const ARMED_TO := 1.60
const ARMED_SPREAD := Vector2(1.22, 1.27)
const ARMED_RECOIL := Vector2(1.07, 1.14)
## The head's dip toward the edge is kept this small on a one-handed climb, so the aim stays on
## what he is shooting at.
const ARMED_LOOK := 0.30
## Springing off the top of a climb (see `_spring_off`): up a little more than a standing jump,
## on at a jog, so a gap of about 2 m to an edge at the same height is caught (defaults).
const SPRING_UP := 5.4
const SPRING_AHEAD := 3.6
const COST_HURDLE := 12.0
const COST_CLIMB := 18.0
const COST_SLIDE := 8.0
const COST_JUMP := 12.0

## One number for how much the moves turn and dip the view: 0 none, 1 all of it.
var camera_motion := 0.8

## What the arms and legs are to show: the move's name, its clock, when its parts happen, and
## the edge the hands are on. `serial` changes with every new one.
var show := ""
var show_time := 0.0
var show_length := 0.0
var serial := 0
var marks: Dictionary = {}
var edge: Dictionary = {}

var last_move := ""
var moves_done: Dictionary = {}
var tiles_knocked := 0

## 0 the gun is up, 1 it is put away. The player's weapon posture reads it.
var stow := 0.0
## A climb in the chest-to-neck band starts with both hands; aiming during it brings the gun back
## up in the right hand and the rest is climbed one-handed (the owner, 2026-12-16: "start the
## climb with 2 hands but then if you aim in is pretty quick not as quick when playing normally").
## `drawable`: this climb may be finished one-handed. `armed`: the gun is up now.
var drawable := false
var armed := false
## How fast the gun comes to the eye on a climb, against on the ground (default 0.75), and how
## fast it comes back out of the put-away pose (default 7 a second, against 4.4 after a move).
var armed_raise := 0.75
const DRAW_RATE := 7.0
## Aiming on a climb slows the rest of it by 18 % (the owner, 2026-12-16): the body and the hands
## run at this share of their pace once the gun is up.
const ARMED_PACE := 0.82
var armed_spread := 1.0
var armed_recoil := 1.0
var view_offset := Vector3.ZERO   # the eyes from where the stance has them, in the body's frame
var view_pitch := 0.0
var view_roll := 0.0

var _path: Array = []             # {at, t}
var _eyes: Array = []             # {t, y, out}: height in the world, and how far ahead of the body
var _turns: Array = []            # {t, pitch, roll}
var _way := Vector3.FORWARD
var _exit := Vector3.ZERO
var _end_low := false
var _soft := 0.0
var _eye_flat := Vector3.ZERO
var _last_at := Vector3.ZERO
var _holding := false             # a hang: the end of the path waits for the player

var _timed := ""                  # "slide" or "roll"
var _timed_at := 0.0
var _timed_way := Vector3.ZERO
var _timed_pace := 0.0

var _buffer := 0.0
var _coyote := 0.0
var _air_time := 0.0
var _asked_in_air := false
var _crouch_was := false
var _climb_crouch_was := false
var _climb_jump_was := false
var _slow := 0.0
var _slow_to := 1.0
var _offset_speed := Vector3.ZERO
var _pitch_speed := 0.0
var _roll_speed := 0.0
var _dip := Vector2.ZERO          # a heavy landing's crouch: how deep, for how long
var _stride := 0.0
var _query_low := CapsuleShape3D.new()


## A move is carrying the body, or it is sliding or rolling.
## True while a one-handed climb is under way: the gun may be aimed and fired.
func armed_climb() -> bool:
	return armed and not _path.is_empty()


## Whether the gun may be brought up now, part-way through a climb.
func can_draw() -> bool:
	return (drawable or _holding) and not armed and not _path.is_empty()


## The gun comes up in the right hand; the left finishes the climb. From here the head only
## glances toward the edge, so the aim stays where he points it.
func draw(p: CharacterBody3D) -> void:
	if not can_draw(): return
	armed = true
	if _holding:
		# Hanging from one hand is the worst of it: the top of the owner's figures (default).
		armed_spread = ARMED_SPREAD.y
		armed_recoil = ARMED_RECOIL.y
	var now: float = p.mantle_elapsed
	for k: int in _turns.size():
		if float(_turns[k].t) <= now: continue
		_turns[k].pitch = float(_turns[k].pitch) * ARMED_LOOK
		_turns[k].roll = float(_turns[k].roll) * ARMED_LOOK


## Whether an edge this high, met this way, is climbed with one hand, and the gun's penalty if so.
func _armed_for(high: float, grounded: bool, left_hand: bool) -> Dictionary:
	if not grounded or not left_hand or high < ARMED_FROM or high > ARMED_TO: return {}
	var f := clampf(inverse_lerp(ARMED_FROM, ARMED_TO, high), 0.0, 1.0)
	return {"armed": true, "spread": lerpf(ARMED_SPREAD.x, ARMED_SPREAD.y, f), "recoil": lerpf(ARMED_RECOIL.x, ARMED_RECOIL.y, f)}


func busy() -> bool:
	return not _path.is_empty() or _timed != ""


func has_path() -> bool:
	return not _path.is_empty()


func timed() -> String:
	return _timed


func pace() -> float:
	return _slow_to if _slow > 0.0 else 1.0


# ---- the player's tick --------------------------------------------------------------------------

## The clocks, and a slide or a roll. True when one of those owns this tick.
func tick_timed(p: CharacterBody3D, delta: float, input_vec: Vector2, crouch: bool, jump_down: bool) -> bool:
	var grounded := p.is_on_floor()
	var pressed: bool = jump_down and not p.jump_was_down
	var crouch_pressed := crouch and not _crouch_was
	_crouch_was = crouch
	_buffer = BUFFER if pressed else maxf(0.0, _buffer - delta)
	_slow = maxf(0.0, _slow - delta)
	if grounded:
		_coyote = COYOTE
		_air_time = 0.0
		_asked_in_air = false
	else:
		_coyote = maxf(0.0, _coyote - delta)
		_air_time += delta
		if pressed: _asked_in_air = true
	if _timed == "":
		if not (crouch_pressed and grounded and _hands_free(p) and not p.crouching): return false
		var flat := Vector3(p.velocity.x, 0.0, p.velocity.z)
		if flat.length() < RUN_PACE + 0.2 or input_vec.y > -0.3 or p.stamina < COST_SLIDE: return false
		p._spend_stamina(COST_SLIDE)
		_begin_timed(p, "slide", flat.normalized(), flat.length())
	_timed_at += delta
	var whole := SLIDE_SECONDS if _timed == "slide" else ROLL_SECONDS
	var left := clampf(1.0 - _timed_at / whole, 0.0, 1.0)
	var go := _timed_pace
	if _timed == "slide": go = maxf(_timed_pace * 1.05 * (0.42 + 0.58 * left), 1.6)
	p.velocity.x = _timed_way.x * go
	p.velocity.z = _timed_way.z * go
	p.velocity.y = -0.5 if grounded else p.velocity.y - p.gravity * delta
	var before := p.global_position
	p.move_and_slide()
	var moved := (p.global_position - before).length()
	var stuck := moved < 0.3 * delta and _timed_at > 0.12
	var room: bool = p._crouch_capsule_clear()
	if room and (_timed_at >= whole or stuck or (_timed == "slide" and _timed_at > 0.15 and (_buffer > 0.0 or not p.is_on_floor()))):
		_finish_timed(p, crouch)
	elif stuck and _timed_at > whole + 0.4:
		# Wedged under something too low to crouch beneath: he lies there and can crawl out.
		_timed = ""
		p._set_prone_state(true)
		_end_show()
	return true


func _begin_timed(p: CharacterBody3D, which: String, way: Vector3, speed: float) -> void:
	_timed = which
	_timed_at = 0.0
	_timed_way = way
	_timed_pace = speed
	p.sprinting = false
	# A slide keeps the gun in his hands, aimed if he was aiming (the owner, 2026-12-16: "if its a
	# normal slide and has a gun he holds it"). A roll still puts it away.
	if which != "slide": p.ads = false
	p.crouching = true
	_capsule(p, SLIDE_HIGH if which == "slide" else LOW_HIGH)
	var ground := p.global_position.y
	if which == "slide": _note(which)
	var when := {"ground": ground}
	if which == "slide": when["gun"] = -1.0
	_begin_show(which, SLIDE_SECONDS if which == "slide" else ROLL_SECONDS, when)


func _finish_timed(p: CharacterBody3D, crouch: bool) -> void:
	var done := _timed
	_timed = ""
	_stance(p, crouch or not _fits(p, p.global_position, STAND_HIGH))
	p._sprint_fire_delay = maxf(p._sprint_fire_delay, 0.22)
	_end_show()
	move_finished.emit(done)


## A jump press lives on for a moment, so that one made just before landing still counts.
func pressed(_p: CharacterBody3D) -> bool:
	return _buffer > 0.0


## Just off an edge, a jump still goes.
func late_jump(p: CharacterBody3D) -> bool:
	return _buffer > 0.0 and _coyote > 0.0 and not p.is_on_floor() and p.velocity.y <= 0.0 and p._jump_recovery <= 0.0


func jumped(p: CharacterBody3D, speed: float) -> void:
	_buffer = 0.0
	_coyote = 0.0
	_asked_in_air = true
	if p.stamina >= COST_JUMP: p._spend_stamina(COST_JUMP)
	_offset_speed.y -= 0.9 * camera_motion
	_note("jump" if speed < RUN_PACE else "running jump")
	if _arms_free(p): _begin_show(last_move, 0.62, {})


func landed(p: CharacterBody3D, falling: float, crouch: bool) -> void:
	if falling < 2.0: return
	var flat := Vector3(p.velocity.x, 0.0, p.velocity.z)
	p._ground_contact_time = 0.0
	if falling < HEAVY_FALL:
		# The knees take a jump: no pace is lost, and the next press counts at once.
		p._jump_recovery = 0.0
		p._landing_recovery = 0.0
		_offset_speed.y -= falling * 0.46 * camera_motion
		_pitch_speed -= falling * 0.07
		if _arms_free(p) and not _is_vault(show): _begin_show("landing", 0.34, {})
		return
	if crouch and flat.length() > 2.0 and not p.reloading:
		_note("roll")
		_begin_timed(p, "roll", flat.normalized(), maxf(flat.length() * 0.80, 2.4))
		return
	var hard := falling >= HARD_FALL
	_slow = 1.0 if hard else 0.55
	_slow_to = 0.35
	p._jump_recovery = 0.5 if hard else 0.35
	p._landing_recovery = _slow
	p.velocity.x *= 0.25
	p.velocity.z *= 0.25
	p.sprinting = false
	_dip = Vector2(0.86 if hard else 0.76, 0.90 if hard else 0.66)
	_note("heavy landing")
	if _hands_free(p):
		var way := -p.global_transform.basis.z
		_begin_show("heavy landing", _dip.y, {})
		edge = _ground_hands(p, way)
		p._sprint_fire_delay = maxf(p._sprint_fire_delay, _dip.y)


## One foot comes down every stride; sprinting up a tiled roof it can knock a tile loose.
func stride(p: CharacterBody3D, before: Vector3) -> void:
	var gone := p.global_position - before
	_stride += Vector2(gone.x, gone.z).length()
	if _stride < (1.35 if p.sprinting else 0.75): return
	_stride = 0.0
	if not p.sprinting: return
	var slope := p.get_floor_normal()
	if slope.y > 0.985 or slope.y < WALKABLE or gone.y <= 0.02: return
	var under := _ray(p, p.global_position + Vector3.UP * 0.3, p.global_position + Vector3.DOWN * 0.4)
	if under.is_empty(): return
	tiles_knocked += RoofTiles.knock(under.collider, under.position, under.normal, Vector3(gone.x, 0.0, gone.z).normalized(), p.camera)


## Whether the hands may leave the gun for a move. `_arms_free` is the same for a jump, which
## gives way to aiming and shooting.
func _hands_free(p: CharacterBody3D) -> bool:
	return p.alive and not p.reloading and not p.healing_active and not p._is_legacy_stunned() and not p.is_swimming and not p.fly_mode and not (p.extraction_mode and p.medical.leg_impaired())


func _arms_free(p: CharacterBody3D) -> bool:
	return _hands_free(p) and not p.ads and p.ads_blend < 0.1 and not p._trigger_was_down and not p.bolt_cycle_active and not p.weapon_input_locked


# ---- choosing a move ----------------------------------------------------------------------------

## Starts the move the thing ahead calls for. `asked` is a jump press; without one only a catch
## from the air is made. Nothing is charged or changed unless the whole move is clear.
func try_start(p: CharacterBody3D, wish: Vector3, asked: bool) -> bool:
	if busy() or not _hands_free(p) or p.crouching or p.stun_remaining > 0.0: return false
	if asked and p._jump_recovery > 0.0: return false
	var grounded := p.is_on_floor()
	if grounded and not asked: return false
	var forward := Vector3(wish.x, 0.0, wish.z)
	if forward.length_squared() < 0.01:
		if not asked: return false
		forward = -p.global_transform.basis.z
		forward.y = 0.0
	forward = forward.normalized()
	if not grounded:
		if _air_time < 0.10 or p.velocity.y > 2.8 or p.velocity.y < -12.0: return false
		# The hands go to what the eyes are toward, not to a wall behind the back.
		if not asked and forward.dot(-p.global_transform.basis.z) < 0.3: return false
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	# (A walk already carries him up as a run-up does: from 2.5 m/s the full reach.)
	var reach := CATCH_HIGH if not grounded else (CLIMB_HIGH if speed >= 2.5 else CLIMB_STANDING)
	var ledge := find_ledge(p, forward, reach, grounded)
	if ledge.is_empty(): return false
	var high: float = ledge.high
	var wanted := asked or _asked_in_air
	if not grounded and high < 0.9 and not wanted: return false
	if high <= VAULT_HIGH:
		var beyond := _beyond(p, forward, ledge)
		if not beyond.is_empty() and (speed > 1.0 or wish.length_squared() > 0.01):
			if _begin_vault(p, forward, ledge, beyond, speed, grounded): return true
		if not grounded and high < 0.5: return false
		return _begin_step_up(p, forward, ledge, speed)
	return _begin_climb(p, forward, ledge, speed, grounded, wish.length_squared() > 0.01)


## The first thing ahead that stands above the feet and can be gone over, stood on or caught.
## Felt for every 4.5 cm: a rail or a fence is hardly thicker than that.
func find_ledge(p: CharacterBody3D, forward: Vector3, reach: float, grounded := true) -> Dictionary:
	var feet := p.global_position
	# The press counts a little early: a runner takes off from further out than a walker.
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	var far := 1.0 + clampf((speed - 2.0) * 0.31, 0.0, 1.45)
	if not grounded: far = 0.95
	var ahead := 0.30
	while ahead < far:
		ahead += 0.045
		var over := feet + forward * ahead
		var hit := _ray(p, over + Vector3.UP * (reach + 0.25), over + Vector3.UP * 0.25)
		if hit.is_empty(): continue
		var top: Vector3 = hit.position
		var high := top.y - feet.y
		if high < LOWEST: continue
		if high > reach + 0.001: return {}
		if (hit.normal as Vector3).y < WALKABLE: continue
		if _not_for_hands(hit.collider, high): continue
		# Nothing between the body and the space just over the top, and nothing overhead. (A sill
		# or a window head on the way is not the edge: the search goes on past it to a higher one.)
		var level := feet + Vector3.UP * (high + 0.16)
		if not _ray(p, level, level + forward * (ahead + 0.12)).is_empty(): continue
		var under := feet + Vector3.UP * (high - 0.07)
		var face := _ray(p, under, under + forward * (ahead + 0.1))
		var lip := ahead - 0.05
		var into := forward
		if not face.is_empty():
			lip = (face.position as Vector3 - under).length()
			var out: Vector3 = face.normal
			out.y = 0.0
			if out.length_squared() > 0.1 and -out.normalized().dot(forward) > 0.55: into = -out.normalized()
			elif out.length_squared() > 0.1: return {}      # too much along the wall to be meant at it
		# An overhang (an eave, a canopy): the level feeler went in under the roof's edge and met
		# the wall behind it. The hands take the roof's own front edge, where the top began.
		if lip > ahead + 0.08: lip = maxf(ahead - 0.03, 0.05)
		# The run-in wants ground under it all the way: across a gap it is a jump, and a catch.
		if grounded and lip > 0.9:
			for share: float in [0.35, 0.6, 0.85]:
				var step := feet + forward * lip * share
				if _ray(p, step + Vector3.UP * 0.4, step + Vector3.DOWN * 0.5).is_empty(): return {}
		return {"top": top, "high": high, "lip": maxf(lip, 0.05), "into": into, "ahead": ahead, "collider": hit.collider}
	return {}


## A tree's collider is a cut-off post with a crown drawn over it, a swinging door is no wall,
## and nobody is climbed over.
func _not_for_hands(what: Object, high: float) -> bool:
	if what is CharacterBody3D: return true
	if not what is Node: return false
	var named := String((what as Node).name)
	return named.begins_with("TreeTrunk") or (named.begins_with("HingedLeaf") and high > 1.7)


## How far through an obstacle is. Empty when it is deep enough to be stood on.
func _beyond(p: CharacterBody3D, forward: Vector3, ledge: Dictionary) -> Dictionary:
	var feet := p.global_position
	var top_y: float = (ledge.top as Vector3).y
	var out := float(ledge.lip) + 0.05
	var last := float(ledge.lip) + VAULT_THROUGH
	while out <= last:
		var over := feet + forward * out
		if _ray(p, Vector3(over.x, top_y + 0.4, over.z), Vector3(over.x, top_y - 0.34, over.z)).is_empty():
			return {"through": out - float(ledge.lip)}
		out += 0.07
	return {}


# ---- the moves the body is carried through --------------------------------------------------------

## Over something thin. The run is not stopped: the body keeps most of its pace all the way.
func _begin_vault(p: CharacterBody3D, forward: Vector3, ledge: Dictionary, beyond: Dictionary, speed: float, grounded: bool) -> bool:
	var start := p.global_position
	var top_y: float = (ledge.top as Vector3).y
	var high: float = ledge.high
	var lip: float = ledge.lip
	var through: float = beyond.through
	var square := maxf(forward.dot(ledge.into), 0.5)
	var off := STAND_OFF / square
	var running := speed >= RUN_PACE
	var which := "step vault"
	if high < HURDLE_HIGH and through <= 0.55: which = "hurdle"
	elif running and through > 0.45: which = "kong vault"
	elif running: which = "speed vault"
	var cost := COST_HURDLE if which == "hurdle" else COST_CLIMB
	if p.stamina < cost: return false
	var go := clampf(speed * 0.82, 2.2, 6.0)
	match which:
		"hurdle": go = clampf(speed, 2.8, 7.0)
		"step vault": go = 1.55
	var body_high := STAND_HIGH if which == "hurdle" else LOW_HIGH
	var up := top_y + CLEAR
	var near := maxf(lip - off, 0.0)
	var past := lip + through + off
	var keys: Array = [{"at": start, "t": 0.0}]
	var t := 0.0
	# The run-in, on the ground, when the press came early; then the take-off.
	var leap := 1.25 if running else 0.7
	if grounded and near > leap + 0.15:
		var off_at := start + forward * (near - leap)
		var under := _ray(p, off_at + Vector3.UP * 0.45, off_at + Vector3.DOWN * 0.45)
		if not under.is_empty(): off_at.y = maxf((under.position as Vector3).y, start.y) + 0.01
		t = (near - leap) / maxf(speed, go)
		keys.append({"at": off_at, "t": t})
		near = leap
	var from: Vector3 = keys.back().at
	var over_near := start + forward * maxf(lip - off, 0.0)
	over_near.y = maxf(up, from.y)
	var rise := over_near.y - from.y
	t += maxf(near / go, maxf(rise / (5.2 if which != "step vault" else 2.6), 0.07))
	keys.append({"at": over_near, "t": t})
	var on_at := t
	var over_far := start + forward * past
	over_far.y = over_near.y
	t += (past - maxf(lip - off, 0.0)) / go
	keys.append({"at": over_far, "t": t})
	var off_top := t
	# Down the other side, running on if there is room for it.
	var landed_path := false
	for further: float in [0.95 if running else 0.35, 0.45, 0.06]:
		var land := start + forward * (past + further)
		var floor_hit := _ray(p, Vector3(land.x, over_near.y + 0.1, land.z), Vector3(land.x, over_near.y - 1.75, land.z))
		var falls := floor_hit.is_empty() or (floor_hit.normal as Vector3).y < WALKABLE
		if falls and not floor_hit.is_empty(): continue
		land.y = over_near.y - 0.95 if falls else (floor_hit.position as Vector3).y + 0.012
		if land.y > over_near.y: continue
		if not _clear(p, over_far, land, body_high): continue
		var down := over_near.y - land.y
		t += maxf(further / go, down / 5.4)
		keys.append({"at": land, "t": t})
		_exit = forward * (clampf(speed * 0.95, 1.6, 6.6) if which != "step vault" else minf(maxf(speed * 0.75, 1.8), 3.2))
		if falls: _exit.y = -4.0
		landed_path = true
		break
	if not landed_path: return false
	var slower := lerpf(1.0, 1.18, p.cargo_load_ratio)
	for key: Dictionary in keys: key.t = float(key.t) * slower
	if not _path_clear(p, keys, body_high, body_high, 99): return false
	var length: float = keys.back().t
	edge = _edge(p, start + forward * lip, ledge.into, top_y, through)
	# When a hand can first meet the top, and when the body has gone past it.
	var plant_out := lip + minf(0.10, through * 0.5)
	if which == "kong vault": plant_out = lip + clampf(through * 0.45, 0.10, 0.40)
	var plant_at := maxf(_time_at(keys, forward, plant_out - HAND_AHEAD), 0.10 * slower)
	var leave_at := clampf(_time_at(keys, forward, plant_out + 0.10), plant_at + 0.10, length)
	var ends_y: float = (keys.back().at as Vector3).y + EYE_STAND
	if not _exit.y >= 0.0: ends_y = over_near.y + 0.75
	var mid_y := top_y + 0.66
	var eyes0 := _eye_now(p)
	match which:
		"hurdle":
			_eyes = [_eye(0.0, eyes0.y, 0.0), _eye(on_at, maxf(eyes0.y + 0.06, top_y + 1.12), 0.06), _eye(off_top, maxf(eyes0.y + 0.07, top_y + 1.14), 0.04), _eye(length, ends_y - 0.05, 0.0)]
			_turns = [_turn(0.0, view_pitch, view_roll), _turn(on_at, -0.06, 0.035), _turn(off_top, -0.02, -0.02), _turn(length, 0.0, 0.0)]
		"kong vault":
			_eyes = [_eye(0.0, eyes0.y, 0.0), _eye(plant_at, mid_y + 0.04, 0.10), _eye(leave_at, mid_y + 0.14, 0.05), _eye(length, ends_y - 0.16, 0.0)]
			_turns = [_turn(0.0, view_pitch, view_roll), _turn(plant_at, -0.50, 0.0), _turn(leave_at, -0.26, 0.0), _turn(length, 0.0, 0.0)]
		"speed vault":
			_eyes = [_eye(0.0, eyes0.y, 0.0), _eye(plant_at, mid_y, 0.08), _eye(leave_at, mid_y + 0.04, 0.02), _eye(length, ends_y - 0.12, 0.0)]
			_turns = [_turn(0.0, view_pitch, view_roll), _turn(plant_at, -0.50, 0.17), _turn(leave_at, -0.34, 0.22), _turn(length, 0.0, 0.0)]
		_:
			_eyes = [_eye(0.0, eyes0.y, 0.0), _eye(plant_at, mid_y + 0.06, 0.06), _eye(lerpf(on_at, off_top, 0.5), mid_y + 0.22, 0.06), _eye(off_top, mid_y + 0.22, 0.05), _eye(length, ends_y - 0.08, 0.0)]
			_turns = [_turn(0.0, view_pitch, view_roll), _turn(plant_at, -0.62, -0.07), _turn(off_top, -0.46, -0.05), _turn(length, 0.0, 0.0)]
	if not _eyes_clear(p, keys, forward, length): return false
	p._spend_stamina(cost)
	_soft = 0.0
	_begin_path(p, which, keys, forward, body_high, {"plant": plant_at, "leave": leave_at, "on": on_at, "off": off_top, "end": length, "gun": off_top + 0.10 if which == "step vault" else maxf(leave_at, on_at) + 0.04})
	return true


## Onto something low: both hands on it, press, a foot up, and stand.
func _begin_step_up(p: CharacterBody3D, forward: Vector3, ledge: Dictionary, speed: float) -> bool:
	var high: float = ledge.high
	var stride_up := high < HURDLE_HIGH
	var cost := COST_HURDLE if stride_up else COST_CLIMB
	if p.stamina < cost: return false
	var start := p.global_position
	var into: Vector3 = ledge.into
	var top_y: float = (ledge.top as Vector3).y
	var lip: Vector3 = start + forward * float(ledge.lip)
	var face := _face_point(start, lip, into)
	var on_top := _standing_place(p, lip, into, top_y)
	if on_top == Vector3.INF: return false
	var crouched := not _fits(p, on_top, STAND_HIGH)
	if crouched and not _fits(p, on_top, LOW_HIGH): return false
	var run_in := Vector2(face.x - start.x, face.z - start.z).length()
	var lift := lerpf(0.20, 0.34, inverse_lerp(LOWEST, VAULT_HIGH, high))
	var t := maxf(run_in / maxf(speed, 3.2), lift)
	var up := Vector3(face.x, maxf(top_y, on_top.y) + CLEAR, face.z)
	var keys: Array = [{"at": start, "t": 0.0}]
	# Close in first where there is a way to go, then straight up.
	if run_in > 0.25:
		keys.append({"at": Vector3(face.x, start.y + 0.02, face.z).lerp(start, 0.35), "t": t * 0.5})
	var slower := lerpf(1.0, 1.18, p.cargo_load_ratio)
	t = (t + (0.12 if run_in > 0.25 else 0.0)) * slower
	keys.append({"at": up, "t": t})
	var up_at := t
	var over := Vector3(on_top.x, up.y, on_top.z)
	t += (0.20 if stride_up else 0.26) * slower
	keys.append({"at": over, "t": t})
	var over_at := t
	t += (0.10 if stride_up else 0.16) * slower
	keys.append({"at": on_top + Vector3.UP * 0.012, "t": t})
	if not _path_clear(p, keys, LOW_HIGH, LOW_HIGH, 99): return false
	var length := t
	edge = _edge(p, lip, into, top_y, 1.0)
	if not stride_up and not (edge.left.held or edge.right.held): return false
	var plant_at := maxf(0.12 * slower, _time_at(keys, into, _flat_gap(start, lip, into) + 0.085 - HAND_AHEAD + 0.06))
	var eye0 := _eye_now(p)
	var rest := EYE_CROUCH if crouched else EYE_STAND
	if stride_up:
		_eyes = [_eye(0.0, eye0.y, 0.0), _eye(up_at, eye0.y + 0.05, 0.05), _eye(length, on_top.y + rest - 0.10, 0.0)]
		_turns = [_turn(0.0, view_pitch, view_roll), _turn(up_at, -0.12, 0.03), _turn(length, 0.0, 0.0)]
	else:
		var lean := top_y + 0.60
		_eyes = [_eye(0.0, eye0.y, 0.0), _eye(plant_at + 0.04, lean, 0.04), _eye(up_at, lean + 0.14, 0.08), _eye(over_at, lean + 0.42, 0.04), _eye(length, on_top.y + rest - 0.12, 0.0)]
		_turns = [_turn(0.0, view_pitch, view_roll), _turn(plant_at + 0.04, -0.62, 0.0), _turn(up_at, -0.66, 0.02), _turn(over_at, -0.30, 0.02), _turn(length, 0.0, 0.0)]
	if not _eyes_clear(p, keys, into, length): return false
	p._spend_stamina(cost)
	_soft = 0.04
	_end_low = crouched
	_exit = forward * clampf(speed * 0.6, 1.0, 3.6)
	var when := {"plant": plant_at, "leave": up_at + 0.05 * slower, "on": up_at, "off": over_at, "end": length, "gun": up_at + 0.16}
	when.merge(_armed_for(high, true, stride_up or bool(edge.left.held)))
	_begin_path(p, "stride up" if stride_up else "step-up", keys, into, LOW_HIGH, when)
	return true


## Up a wall as high as the hands reach: catch the edge, hang, pull, turn the hands over into a
## press, and up. From a run one foot goes on the wall first (a wall run); from the air the
## hands catch what the jump fell short of. A thin top is gone over, not balanced on, when he is
## pushing on toward the other side.
func _begin_climb(p: CharacterBody3D, forward: Vector3, ledge: Dictionary, speed: float, grounded: bool, pushing: bool) -> bool:
	if p.stamina < COST_CLIMB: return false
	var start := p.global_position
	var into: Vector3 = ledge.into
	var top_y: float = (ledge.top as Vector3).y
	var high: float = ledge.high
	var lip: Vector3 = start + forward * float(ledge.lip)
	var face := _face_point(start, lip, into)
	var which := "climb-up"
	if not grounded: which = "ledge catch"
	elif speed >= RUN_PACE - 0.6 and high > WALL_RUN_FROM: which = "wall run"
	edge = _edge(p, lip, into, top_y, 1.0)
	if not (edge.left.held or edge.right.held): return false

	var hang_y := maxf(start.y, top_y - (EYE_STAND + 0.17))
	if not grounded: hang_y = top_y - (EYE_STAND + 0.17)
	var run_in := Vector2(face.x - start.x, face.z - start.z).length()
	var keys: Array = [{"at": start, "t": 0.0}]
	var t := 0.0
	var foot_at := 0.0
	if grounded and run_in > 0.95:
		# Run on to a leg's length out, then up.
		var off_at := start.lerp(Vector3(face.x, start.y, face.z), 1.0 - 0.80 / run_in)
		var under := _ray(p, off_at + Vector3.UP * 0.45, off_at + Vector3.DOWN * 0.45)
		if not under.is_empty(): off_at.y = maxf((under.position as Vector3).y, start.y) + 0.01
		t = (run_in - 0.80) / maxf(speed, 2.5)
		keys.append({"at": off_at, "t": t})
		run_in = 0.80
	# Under an overhang (an eave, a canopy) the body first comes out level from under it to the
	# edge's line, then goes up: rising straight away swept the head through the roof's underside.
	if Vector3(face.x - start.x, 0.0, face.z - start.z).dot(into) < -0.03:
		t += 0.09
		keys.append({"at": Vector3(face.x, start.y, face.z), "t": t})
	if which == "wall run":
		t += maxf(run_in / maxf(speed * 0.85, 3.0), 0.10)
		foot_at = t
		keys.append({"at": Vector3(face.x, minf(start.y + 0.42, hang_y), face.z), "t": t})
		t += maxf((hang_y - start.y - 0.42) / 3.6, 0.10)
	elif which == "ledge catch":
		t += clampf(Vector2(run_in, hang_y - start.y).length() / 4.5, 0.10, 0.26)
	else:
		t += maxf(maxf(run_in / 3.4, (hang_y - start.y) / 3.1), 0.17)
	var hands_at := t
	keys.append({"at": Vector3(face.x, hang_y, face.z), "t": t})
	var hang_key := keys.size() - 1
	var hang := 0.10 if which == "wall run" else (0.18 if which == "ledge catch" else 0.07)
	t += hang
	keys.append({"at": Vector3(face.x, hang_y, face.z), "t": t})
	var pull_at := t
	var chest_y := maxf(hang_y, top_y - 1.12)
	t += maxf((chest_y - hang_y) / 1.75, 0.12)
	keys.append({"at": Vector3(face.x, chest_y, face.z), "t": t})
	var turn_at := t
	var up := Vector3(face.x, top_y + CLEAR, face.z)
	t += 0.36
	keys.append({"at": up, "t": t})
	var up_at := t

	# The top: somewhere to stand, or over a thin one.
	_end_low = false
	var on_top := _standing_place(p, lip, into, top_y)
	var over := {}
	if pushing:
		over = _beyond(p, into, {"top": ledge.top, "lip": _flat_gap(start, lip, into)})
		if not over.is_empty() and float(over.through) > 0.42: over = {}
	var stands := on_top != Vector3.INF and (_fits(p, on_top, STAND_HIGH) or _fits(p, on_top, LOW_HIGH))
	var over_at := t
	if not over.is_empty():
		var far := up + into * (float(over.through) + STAND_OFF * 2.0)
		t += 0.34
		over_at = t
		keys.append({"at": far, "t": t})
		var below := _ray(p, far, far + Vector3.DOWN * 1.3)
		var land := far + Vector3.DOWN * 0.8
		if not below.is_empty(): land.y = (below.position as Vector3).y + 0.012
		t += maxf((far.y - land.y) / 4.2, 0.10)
		keys.append({"at": land, "t": t})
		_exit = into * 1.6 + (Vector3.DOWN * 3.6 if below.is_empty() else Vector3.ZERO)
		if not _path_clear(p, keys, STAND_HIGH, LOW_HIGH, hang_key):
			over = {}
			keys.resize(keys.size() - 2)
			t = up_at
	if over.is_empty():
		if not stands: return false
		_end_low = not _fits(p, on_top, STAND_HIGH)
		t += 0.24
		over_at = t
		keys.append({"at": Vector3(on_top.x, maxf(up.y, on_top.y + 0.012), on_top.z), "t": t})
		t += 0.20
		keys.append({"at": on_top + Vector3.UP * 0.012, "t": t})
		_exit = into * (1.4 if pushing else 0.2)
		if not _path_clear(p, keys, STAND_HIGH, LOW_HIGH, hang_key): return false
	var slower := lerpf(1.0, 1.18, p.cargo_load_ratio)
	for key: Dictionary in keys: key.t = float(key.t) * slower
	foot_at *= slower; hands_at *= slower; pull_at *= slower; turn_at *= slower; up_at *= slower; over_at *= slower
	var length := t * slower
	var eye0 := _eye_now(p)
	var hang_eye := hang_y + EYE_STAND
	var jolt := 0.10 if which == "ledge catch" else 0.0
	var last_y: float = (keys.back().at as Vector3).y + (EYE_CROUCH if _end_low else EYE_STAND) - 0.10
	if _exit.y < -1.0: last_y = top_y + 0.35
	_eyes = [_eye(0.0, eye0.y, 0.0), _eye(hands_at, hang_eye, -0.04), _eye(lerpf(hands_at, pull_at, 0.55), hang_eye - jolt, -0.07),
		_eye(turn_at, maxf(top_y + 0.36, hang_eye), 0.0), _eye(up_at, top_y + 0.68, 0.10), _eye(over_at, top_y + 0.95, 0.04), _eye(length, last_y, 0.0)]
	var sway := 0.07 if which == "wall run" else 0.0
	_turns = [_turn(0.0, view_pitch, view_roll), _turn(maxf(hands_at * 0.55, 0.06), 0.22 if which != "ledge catch" else 0.10, sway), _turn(hands_at, 0.26 if high > 1.75 or not grounded else -0.25, -sway * 0.5), _turn(pull_at, 0.16 if high > 1.75 or not grounded else -0.35, 0.0),
		_turn(turn_at, -0.50, 0.03), _turn(up_at, -0.68, -0.02), _turn(over_at, -0.26, 0.0), _turn(length, 0.0, 0.0)]
	if not _eyes_clear(p, keys, into, length): return false
	p._spend_stamina(COST_CLIMB)
	_soft = 0.05
	var when := {"foot": foot_at, "hands": hands_at, "pull": pull_at, "turn": turn_at, "on": up_at, "leave": up_at + 0.07, "off": over_at, "end": length, "gun": over_at - 0.04, "low_from": float(keys[hang_key].t)}
	if which == "climb-up": when.merge(_armed_for(high, grounded, bool(edge.left.held)))
	_begin_path(p, which, keys, into, STAND_HIGH, when)
	return true


## Backing off an edge in a crouch: down onto the hands, and hang there. Crouch again lets go,
## jump or forward climbs back up.
func try_hang(p: CharacterBody3D, input_vec: Vector2) -> bool:
	if busy() or not _hands_free(p) or not p.crouching or p.prone or input_vec.y < 0.3 or p.stamina < COST_CLIMB: return false
	if not p.is_on_floor(): return false
	var back := p.global_transform.basis.z
	back.y = 0.0
	back = back.normalized()
	var feet := p.global_position
	# The edge behind the heels, and a real drop past it.
	var ahead := feet + back * 0.55
	if not _ray(p, ahead + Vector3.UP * 0.3, ahead + Vector3.DOWN * 2.2).is_empty(): return false
	var face := _ray(p, ahead + Vector3.DOWN * 0.12, feet - back * 0.4 + Vector3.DOWN * 0.12)
	if face.is_empty(): return false
	var out: Vector3 = face.normal
	out.y = 0.0
	if out.length_squared() < 0.5: return false
	out = out.normalized()
	if out.dot(back) < 0.7: return false
	var lip: Vector3 = face.position
	lip.y = feet.y
	edge = _edge(p, lip, -out, feet.y, 1.0)
	if not (edge.left.held and edge.right.held): return false
	var outside := lip + out * STAND_OFF
	var hang_y := feet.y - (EYE_STAND + 0.17)
	var keys: Array = [{"at": feet, "t": 0.0}, {"at": Vector3(feet.x, feet.y + CLEAR, feet.z), "t": 0.05}, {"at": Vector3(outside.x, feet.y + CLEAR, outside.z), "t": 0.38}, {"at": Vector3(outside.x, hang_y, outside.z), "t": 0.85}]
	if not _path_clear(p, keys, LOW_HIGH, LOW_HIGH, 99): return false
	if not _fits(p, keys.back().at, STAND_HIGH): return false
	_eyes = [_eye(0.0, _eye_now(p).y, 0.0), _eye(0.30, feet.y + 0.66, 0.0), _eye(0.85, hang_y + EYE_STAND, -0.05)]
	_turns = [_turn(0.0, view_pitch, view_roll), _turn(0.30, -0.70, 0.0), _turn(0.60, -0.30, 0.0), _turn(0.85, 0.16, 0.0)]
	if not _eyes_clear(p, keys, -out, 0.85): return false
	p._spend_stamina(COST_HURDLE)
	_soft = 0.04
	_exit = Vector3.ZERO
	_begin_path(p, "hang", keys, -out, LOW_HIGH, {"plant": 0.20, "over": 0.34, "hands": 0.47, "end": 0.85})
	_holding = true
	return true


## Whether this moment of the move is one to spring off from: the chest is up at the edge of a
## climb (from the turn over onto the top until he stands), or a step-up is most of the way up.
func _can_spring(p: CharacterBody3D) -> bool:
	if p.stamina < COST_JUMP: return false
	var t: float = p.mantle_elapsed
	if show in ["climb-up", "wall run", "ledge catch"] and marks.has("turn") and marks.has("off"):
		return t >= float(marks.turn) - 0.04 and t < float(marks.off)
	if show == "step-up" and marks.has("on") and marks.has("off"):
		return t >= float(marks.on) * 0.6 and t < float(marks.off)
	return false


## Springs off the top of a climb: the move ends where he is and he leaves it on a jump, up and on
## the way he was climbing, keeping a run's pace for a catch on the next edge (forward held in the
## air catches as any jump does). Refused, and the climb goes on, if he would not fit there.
func _spring_off(p: CharacterBody3D) -> bool:
	var at := p.global_position
	var lift := -1.0
	for up: float in [0.0, 0.08, 0.16, 0.24]:
		if _fits(p, at + Vector3.UP * up, LOW_HIGH):
			lift = up
			break
	if lift < 0.0: return false
	var way := Vector3(_way.x, 0.0, _way.z).normalized()
	_path = []
	_holding = false
	armed = false
	drawable = false
	p.global_position = at + Vector3.UP * lift
	p.collision_layer = p.mantle_saved_layer
	p.collision_mask = p.mantle_saved_mask
	p.mantle_active = false
	_stance(p, true)
	_end_low = false
	p.velocity = way * SPRING_AHEAD + Vector3.UP * SPRING_UP
	p._air_speed_limit = SPRING_AHEAD
	p._landing_recovery = 0.0
	p._jump_recovery = 0.0
	p._ground_contact_time = 0.0
	p._movement_was_grounded = false
	_air_time = 0.0
	_asked_in_air = false
	_coyote = 0.0
	_buffer = 0.0
	p._spend_stamina(COST_JUMP)
	_offset_speed.y -= 0.6 * camera_motion
	# One step of the jump at once: the body still thinks it stands where the climb began, and
	# the next ground tick would take the rise away and snap it down.
	p.move_and_slide()
	var done := show
	_end_show()
	move_finished.emit(done)
	_note("climb jump")
	_begin_show("running jump", 0.62, {})
	return true


## A climb stopped on its hang (the owner, 2026-12-16: "stop the climb by hang ... hang and aim
## around you"): the body settles where the hands caught the edge and waits there, as the hang
## off an edge does. Jump or forward climbs on, crouch lets go, aim brings the gun up in the free
## hand (see `draw`).
func _stop_into_hang(p: CharacterBody3D) -> void:
	var hang_at := _at(_path, float(marks.pull))
	_path = [{"at": p.global_position, "t": 0.0}, {"at": hang_at, "t": 0.15}]
	p.mantle_elapsed = 0.0
	p.mantle_duration = 0.15
	_eyes = [_eye(0.0, hang_at.y + EYE_STAND, -0.04), _eye(0.15, hang_at.y + EYE_STAND, -0.05)]
	_turns = [_turn(0.0, view_pitch, view_roll), _turn(0.15, 0.10, 0.0)]
	_exit = Vector3.ZERO
	_holding = true
	_crouch_was = true          # the press that stopped the climb does not also let go
	# (The pad's B is a toggle: it is taken back here, so the next tap of B is a fresh press.)
	p._controller_crouch = false
	_capsule(p, LOW_HIGH)
	_note("hang")
	_begin_show("hang", 0.15, {"hands": 0.0, "end": 0.15, "from_climb": true})


## What the player does while hanging: true while he still hangs.
func _hold(p: CharacterBody3D) -> bool:
	var input: Vector2 = Controls.movement() if p._controller_gameplay_allowed() else Vector2.ZERO
	var jump: bool = p._controller_gameplay_allowed() and Controls.down("jump")
	var down: bool = p._controller_gameplay_allowed() and (Input.is_key_pressed(KEY_CTRL) or p._controller_crouch)
	if not down: _crouch_was = false
	if show_time > float(marks.end) + 0.12 and (jump or input.y < -0.5) and p.stamina >= COST_CLIMB:
		return not _climb_from_hang(p)
	if down and not _crouch_was:
		_crouch_was = true
		p._controller_crouch = false
		_holding = false
		_exit = -_way * 0.4
		return false
	return true


func _climb_from_hang(p: CharacterBody3D) -> bool:
	var ledge := {"top": Vector3(edge.lip.x, edge.top_y, edge.lip.z), "high": float(edge.top_y) - p.global_position.y, "lip": _flat_gap(p.global_position, edge.lip, _way), "into": _way}
	var old_layer: int = p.mantle_saved_layer
	var old_mask: int = p.mantle_saved_mask
	var way := _way
	_path = []
	_holding = false
	p.mantle_active = false
	p.collision_layer = old_layer
	p.collision_mask = old_mask
	_capsule(p, STAND_HIGH)
	if _begin_climb(p, way, ledge, 0.0, false, false):
		marks["from_hang"] = true
		return true
	# No room above after all: he lets go and falls.
	_end_show()
	return true


# ---- playing a path -------------------------------------------------------------------------------

func _begin_path(p: CharacterBody3D, which: String, keys: Array, way: Vector3, high: float, when: Dictionary) -> void:
	_path = keys
	_way = way
	_holding = false
	_buffer = 0.0
	_coyote = 0.0
	if which != "step-up" and which != "stride up" and not when.has("low_from"): _end_low = false
	# Every climb starts with both hands and the gun put away; see `draw` for the rest.
	drawable = bool(when.get("armed", false))
	armed = false
	armed_spread = float(when.get("spread", 1.0))
	armed_recoil = float(when.get("recoil", 1.0))
	p.sprinting = false
	p.ads = false
	p.crouching = false
	p.mantle_start = keys[0].at
	p.mantle_target = keys.back().at
	p.mantle_elapsed = 0.0
	p.mantle_duration = keys.back().t
	p.mantle_saved_layer = p.collision_layer
	p.mantle_saved_mask = p.collision_mask
	p.collision_layer = 0
	p.collision_mask = 0
	p.velocity = Vector3.ZERO
	p.mantle_active = true
	if is_instance_valid(p.head):
		# From a crouch the eyes stay where they are; the stance is the standing one from here.
		view_offset.y += p.head.position.y - EYE_STAND
		p.head.position.y = EYE_STAND
	_capsule(p, high)
	_last_at = p.global_position
	_eye_flat = p.global_position
	# (The press that began the move is still held: only a new one springs off.)
	_climb_jump_was = p._controller_gameplay_allowed() and Controls.down("jump")
	_climb_crouch_was = p._controller_gameplay_allowed() and (Input.is_key_pressed(KEY_CTRL) or p._controller_crouch)
	_note(which)
	_begin_show(which, float(keys.back().t), when)


## One tick of a played move. The player's _process_mantle hands over to this.
func advance(p: CharacterBody3D, delta: float) -> void:
	if _path.is_empty(): return
	# Somebody has put him elsewhere (a redeploy, a jump to a place): the move is over.
	if p.global_position.distance_to(_last_at) > 0.5:
		interrupt(p)
		return
	p.mantle_elapsed += delta * (ARMED_PACE if armed else 1.0)
	# Jump pressed again once the chest is at the edge: he springs off the top instead of standing
	# up on it, on to the next thing (the owner, 2026-12-16).
	var jump: bool = p._controller_gameplay_allowed() and Controls.down("jump")
	var jump_fresh := jump and not _climb_jump_was
	_climb_jump_was = jump
	if jump_fresh and not _holding and _can_spring(p) and _spring_off(p): return
	# Crouch pressed while the hands are on the edge and before the pull: he stops and hangs there.
	var down: bool = p._controller_gameplay_allowed() and (Input.is_key_pressed(KEY_CTRL) or p._controller_crouch)
	var fresh := down and not _climb_crouch_was
	_climb_crouch_was = down
	if fresh and not _holding and marks.has("pull") and marks.has("turn") and show in ["climb-up", "wall run", "ledge catch"] and p.mantle_elapsed >= float(marks.hands) - 0.02 and p.mantle_elapsed < float(marks.turn):
		_stop_into_hang(p)
		return
	var last: Dictionary = _path.back()
	var t := minf(p.mantle_elapsed, float(last.t))
	p.global_position = _at(_path, t)
	_last_at = p.global_position
	if marks.has("low_from") and t > float(marks.low_from): _capsule(p, LOW_HIGH)
	# The aim eases out here, since the tick that does it on the ground is not run. (On a
	# one-handed climb it is run, and the gun stays up.)
	if not armed:
		p.ads_blend = move_toward(p.ads_blend, 0.0, delta * 8.0)
		if is_instance_valid(p.camera): p.camera.fov = lerpf(73.0, float(p.weapon_definition.get("ads_fov", 73.0)), smoothstep(0.0, 1.0, p.ads_blend))
	if p.mantle_elapsed < float(last.t): return
	if _holding:
		if _hold(p): return
		if _path.is_empty(): return
		if show != "hang": return       # he is climbing back up
	_finish(p)


func _finish(p: CharacterBody3D) -> void:
	var done := show
	var leaving := _exit
	_path = []
	_holding = false
	armed = false
	drawable = false
	p.collision_layer = p.mantle_saved_layer
	p.collision_mask = p.mantle_saved_mask
	p.mantle_active = false
	_stance(p, _end_low or not _fits(p, p.global_position, STAND_HIGH))
	_end_low = false
	p.velocity = leaving
	p._air_speed_limit = Vector2(leaving.x, leaving.z).length()
	p._landing_recovery = 0.0
	p._jump_recovery = 0.08
	p._ground_contact_time = 0.0
	p._movement_was_grounded = false
	p._sprint_fire_delay = maxf(p._sprint_fire_delay, 0.24)
	_air_time = 0.0
	_asked_in_air = false
	last_move = done
	_end_show()
	move_finished.emit(done)


## Ends whatever is being done, at once and safely: collision, capsule, view and gun are put
## back. A stun, a death, fly mode and a redeploy all come through here.
func interrupt(p: CharacterBody3D) -> void:
	if not _path.is_empty():
		p.collision_layer = p.mantle_saved_layer
		p.collision_mask = p.mantle_saved_mask
		p.mantle_active = false
		p.velocity = Vector3.ZERO
		_path = []
		_stance(p, not _fits(p, p.global_position, STAND_HIGH))
	elif _timed != "":
		_timed = ""
		if p._crouch_capsule_clear(): _stance(p, not _fits(p, p.global_position, STAND_HIGH))
		else: p._set_prone_state(true)
	_holding = false
	armed = false
	drawable = false
	_end_low = false
	_dip = Vector2.ZERO
	_slow = 0.0
	_end_show()


func reset(p: CharacterBody3D) -> void:
	interrupt(p)
	show = ""
	stow = 0.0
	_buffer = 0.0
	_coyote = 0.0
	_air_time = 0.0
	_asked_in_air = false
	view_offset = Vector3.ZERO
	view_pitch = 0.0
	view_roll = 0.0
	_offset_speed = Vector3.ZERO
	_pitch_speed = 0.0
	_roll_speed = 0.0
	_place_view(p)


# ---- the eyes and the gun ---------------------------------------------------------------------------

## Once a tick, after the body has moved: where the eyes are, how the head is turned, and how far
## the gun is put away. Called by the arms, which every real player has.
func tick_view(p: CharacterBody3D, delta: float) -> void:
	if show != "":
		# (The hands keep step with the body: slowed together on an aimed climb.)
		show_time += delta * (ARMED_PACE if armed_climb() else 1.0)
		# A shot or an aim takes the gun back from a jump at once.
		if not busy() and show != "heavy landing" and not _arms_free(p) and (p.ads or p._trigger_was_down or p.reloading): show_time = maxf(show_time, show_length)
		if not busy() and show_time > show_length + _outro(): show = ""
	# The gun starts back up as the hands come free, so the picture is never empty for long.
	var away := not armed and show != "" and (_holding or show_time < float(marks.get("gun", show_length - 0.12)))
	stow = move_toward(stow, 1.0 if away else 0.0, delta * (12.0 if away else (DRAW_RATE if armed else 4.4)))
	if not _path.is_empty():
		var t := minf(p.mantle_elapsed, float(_path.back().t))
		var eye := _eye_at(t)
		# The run stops against a wall; the head gives a little after it.
		if _soft > 0.0: _eye_flat = _eye_flat.lerp(p.global_position, 1.0 - exp(-delta / _soft))
		else: _eye_flat = p.global_position
		var want := Vector3(_eye_flat.x, eye.y, _eye_flat.z) + _way * eye.x
		var offset := p.global_transform.basis.inverse() * (want - p.global_position) - Vector3.UP * EYE_STAND
		_offset_speed = (offset - view_offset) / maxf(delta, 0.0001)
		view_offset = offset
		var turn := _turn_at(t)
		_pitch_speed = (turn.x - view_pitch) / maxf(delta, 0.0001)
		_roll_speed = (turn.y - view_roll) / maxf(delta, 0.0001)
		view_pitch = turn.x
		view_roll = turn.y
	else:
		var rest := Vector3.ZERO
		var pitch := 0.0
		var roll := 0.0
		var quick := 13.0
		if _timed == "slide":
			rest = Vector3(0.0, 0.62 - p.head.position.y, 0.10)
			pitch = -0.26
			roll = -0.07
		elif _timed == "roll":
			# Over the shoulder: the head tucks and the view sweeps down and up again. It is not
			# turned right over: that is what makes people ill.
			var through := clampf(_timed_at / ROLL_SECONDS, 0.0, 1.0)
			rest = Vector3(0.0, lerpf(0.60, EYE_CROUCH, through * through) - p.head.position.y, 0.0)
			pitch = -sin(through * PI) * 1.05
			roll = sin(through * PI) * 0.30
			quick = 17.0
		elif _dip.y > 0.0:
			var left := show_time / _dip.y if show == "heavy landing" else 1.0
			if left >= 1.0: _dip = Vector2.ZERO
			else:
				var deep := sin(clampf(left * 1.15, 0.0, 1.0) * PI)
				rest.y = -_dip.x * deep
				pitch = -0.80 * deep
				quick = 24.0
		_spring(delta, rest, pitch, roll, quick)
	_place_view(p)


func _spring(delta: float, rest: Vector3, pitch: float, roll: float, quick: float) -> void:
	# Critically damped, so a move hands its speed on and nothing bounces.
	var fade := exp(-quick * delta)
	var gap := view_offset - rest
	var push := (_offset_speed + gap * quick) * delta
	view_offset = rest + (gap + push) * fade
	_offset_speed = (_offset_speed - push * quick) * fade
	var p_gap := view_pitch - pitch
	var p_push := (_pitch_speed + p_gap * quick) * delta
	view_pitch = pitch + (p_gap + p_push) * fade
	_pitch_speed = (_pitch_speed - p_push * quick) * fade
	var r_gap := view_roll - roll
	var r_push := (_roll_speed + r_gap * quick) * delta
	view_roll = roll + (r_gap + r_push) * fade
	_roll_speed = (_roll_speed - r_push * quick) * fade


func _place_view(p: CharacterBody3D) -> void:
	if not is_instance_valid(p.view_pivot): return
	var pivot: Node3D = p.view_pivot
	pivot.position = p.head.transform.basis.inverse() * view_offset
	var look: float = p.head.rotation.x
	pivot.rotation = Vector3(clampf(view_pitch * camera_motion, -1.50 - look, 1.50 - look), 0.0, view_roll * camera_motion)


# ---- what is shown ------------------------------------------------------------------------------------

func _begin_show(which: String, length: float, when: Dictionary) -> void:
	show = which
	show_time = 0.0
	show_length = length
	marks = when
	serial += 1


func _end_show() -> void:
	show_time = maxf(show_time, show_length)


## How long the arms take to leave the picture after a move.
func _outro() -> float:
	return 0.22


func _note(which: String) -> void:
	last_move = which
	moves_done[which] = int(moves_done.get(which, 0)) + 1
	move_started.emit(which)


func _is_vault(which: String) -> bool:
	return which.ends_with("vault") or which == "hurdle"


# ---- small parts ---------------------------------------------------------------------------------------

func _eye(t: float, y: float, out: float) -> Dictionary:
	return {"t": t, "y": y, "out": out}


func _turn(t: float, pitch: float, roll: float) -> Dictionary:
	return {"t": t, "pitch": pitch, "roll": roll}


func _eye_now(p: CharacterBody3D) -> Vector3:
	return p.global_position + Vector3.UP * (p.head.position.y + view_offset.y)


func _span(keys: Array, t: float) -> Array:
	for n: int in range(1, keys.size()):
		if t <= float(keys[n].t):
			return [keys[n - 1], keys[n], clampf((t - float(keys[n - 1].t)) / maxf(float(keys[n].t) - float(keys[n - 1].t), 0.0001), 0.0, 1.0)]
	return [keys.back(), keys.back(), 1.0]


## The body goes in straight pieces (they are what was swept), each at an even pace.
func _at(keys: Array, t: float) -> Vector3:
	var s := _span(keys, t)
	return (s[0].at as Vector3).lerp(s[1].at, s[2])


func _eye_at(t: float) -> Vector2:
	var s := _span(_eyes, t)
	var f := smoothstep(0.0, 1.0, s[2])
	return Vector2(lerpf(s[0].out, s[1].out, f), lerpf(s[0].y, s[1].y, f))


func _turn_at(t: float) -> Vector2:
	var s := _span(_turns, t)
	var f := smoothstep(0.0, 1.0, s[2])
	return Vector2(lerpf(s[0].pitch, s[1].pitch, f), lerpf(s[0].roll, s[1].roll, f))


## When along the path the body is `out` metres on from its start.
func _time_at(keys: Array, forward: Vector3, out: float) -> float:
	var start: Vector3 = keys[0].at
	for n: int in range(1, keys.size()):
		var b := (keys[n].at as Vector3 - start).dot(forward)
		if b < out: continue
		var a := (keys[n - 1].at as Vector3 - start).dot(forward)
		return lerpf(keys[n - 1].t, keys[n].t, clampf((out - a) / maxf(b - a, 0.0001), 0.0, 1.0))
	return float(keys.back().t)


func _flat_gap(from: Vector3, to: Vector3, along: Vector3) -> float:
	return maxf(Vector3(to.x - from.x, 0.0, to.z - from.z).dot(along), 0.05)


## Where the body stands against the face, in front of the edge. Never further back than he is.
func _face_point(start: Vector3, lip: Vector3, into: Vector3) -> Vector3:
	var gap := Vector3(lip.x - start.x, 0.0, lip.z - start.z).dot(into)
	if gap < STAND_OFF + 0.05: return start + into * minf(gap - STAND_OFF, 0.0)
	return Vector3(lip.x, start.y, lip.z) - into * STAND_OFF


func _standing_place(p: CharacterBody3D, lip: Vector3, into: Vector3, top_y: float) -> Vector3:
	for out: float in [RADIUS + 0.06, 0.20, 0.07]:
		var over := lip + into * out
		var hit := _ray(p, Vector3(over.x, top_y + 0.5, over.z), Vector3(over.x, top_y - 0.3, over.z))
		if not hit.is_empty() and (hit.normal as Vector3).y >= WALKABLE:
			# On a pitched roof the body's round foot touches the slope uphill of the point under
			# its middle: it stands that much higher, or it would be tested as inside the roof
			# (measured: every roof over about 23 degrees was refused for under 3 cm).
			var up_y: float = (hit.normal as Vector3).y
			return (hit.position as Vector3) + Vector3.UP * (maxf(0.0, RADIUS / up_y - RADIUS) + 0.005)
	return Vector3.INF


func _capsule(p: CharacterBody3D, high: float) -> void:
	p.body_capsule.height = high
	p.body_collision.position.y = high * 0.5 + FOOT_GAP


## Puts the body in a stance at once, the eyes staying where they are.
func _stance(p: CharacterBody3D, low: bool) -> void:
	p._set_crouch_state(low)
	if not is_instance_valid(p.head): return
	var rest := EYE_CROUCH if low else EYE_STAND
	view_offset.y += p.head.position.y - rest
	p.head.position.y = rest


func _ray(p: CharacterBody3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, _mask(p), [p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(query)


func _mask(p: CharacterBody3D) -> int:
	return p.mantle_saved_mask if p.collision_mask == 0 else p.collision_mask


func _shape_query(p: CharacterBody3D, feet: Vector3, high: float, radius: float) -> PhysicsShapeQueryParameters3D:
	_query_low.radius = radius
	_query_low.height = maxf(high, radius * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _query_low
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (high * 0.5 + FOOT_GAP + 0.005))
	query.exclude = [p.get_rid()]
	query.collision_mask = _mask(p)
	query.margin = 0.0
	return query


func _fits(p: CharacterBody3D, feet: Vector3, high: float) -> bool:
	return p.get_world_3d().direct_space_state.intersect_shape(_shape_query(p, feet, high, 0.355), 1).is_empty()


func _clear(p: CharacterBody3D, from: Vector3, to: Vector3, high: float) -> bool:
	var query := _shape_query(p, from, high, 0.355)
	query.motion = to - from
	if query.motion.length_squared() < 0.000001: return true
	var safe := p.get_world_3d().direct_space_state.cast_motion(query)
	return safe.size() >= 2 and safe[0] >= 0.999 and _fits(p, to, high)


func _path_clear(p: CharacterBody3D, keys: Array, first: float, after: float, change_at: int) -> bool:
	for n: int in range(1, keys.size()):
		if not _clear(p, keys[n - 1].at, keys[n].at, first if n <= change_at else after): return false
	return true


## The head's own way, felt with a small ball: it rides above the low capsule in a climb.
func _eyes_clear(p: CharacterBody3D, keys: Array, way: Vector3, length: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.exclude = [p.get_rid()]
	query.collision_mask = _mask(p)
	var space := p.get_world_3d().direct_space_state
	for n: int in range(1, 13):
		var t := length * float(n) / 12.0
		var at := _at(keys, t)
		var eye := _eye_at(t)
		query.transform.origin = Vector3(at.x, eye.y, at.z) + way * eye.x
		if not space.intersect_shape(query, 1).is_empty(): return false
	return true


## Where each hand goes on an edge: its top is felt for there, not taken from the middle.
func _edge(p: CharacterBody3D, lip: Vector3, into: Vector3, top_y: float, through: float) -> Dictionary:
	var across := into.cross(Vector3.UP).normalized()
	var made := {"lip": Vector3(lip.x, top_y, lip.z), "into": into, "across": across, "top_y": top_y, "through": through}
	made["left"] = _hand_hold(p, made, -1.0)
	made["right"] = _hand_hold(p, made, 1.0)
	return made


func _hand_hold(p: CharacterBody3D, on: Dictionary, side: float) -> Dictionary:
	var into: Vector3 = on.into
	for half: float in [HAND_HALF, 0.13, 0.05]:
		var base: Vector3 = on.lip + (on.across as Vector3) * side * half
		var first := -1.0
		var last := -1.0
		var normal := Vector3.UP
		var y := 0.0
		for n: int in 17:
			var out := -0.06 + float(n) * 0.03
			var over := base + into * out
			var hit := _ray(p, over + Vector3.UP * 0.22, over + Vector3.DOWN * 0.16)
			if hit.is_empty() or (hit.normal as Vector3).y < 0.5:
				if first >= 0.0: break
				continue
			if first < 0.0:
				first = out
				y = (hit.position as Vector3).y
			last = out
			if out - first < 0.12: normal = hit.normal
		if first < 0.0: continue
		var near := base + into * (first - 0.015)
		# The face may not be under the probe's first step: ask it where it is.
		var face := _ray(p, near - into * 0.15 + Vector3.DOWN * 0.04, near + into * 0.1 + Vector3.DOWN * 0.04)
		if not face.is_empty(): near = Vector3(face.position.x, near.y, face.position.z)
		near.y = y
		return {"held": true, "near": near, "deep": last - first + 0.03, "normal": normal}
	return {"held": false, "near": on.lip, "deep": 0.0, "normal": Vector3.UP}


## A heavy landing's hands go down on the ground in front.
func _ground_hands(p: CharacterBody3D, way: Vector3) -> Dictionary:
	way.y = 0.0
	way = way.normalized()
	var across := way.cross(Vector3.UP).normalized()
	var made := {"lip": p.global_position, "into": way, "across": across, "top_y": p.global_position.y, "through": 1.0}
	for side: float in [-1.0, 1.0]:
		var over := p.global_position + way * (0.60 + 0.05 * side) + across * side * 0.23
		var hit := _ray(p, over + Vector3.UP * 0.6, over + Vector3.DOWN * 0.3)
		var held := not hit.is_empty() and (hit.normal as Vector3).y > 0.5 and absf((hit.position as Vector3).y - p.global_position.y) < 0.28
		made["left" if side < 0.0 else "right"] = {"held": held, "near": hit.position if held else over, "deep": 1.0, "normal": hit.normal if held else Vector3.UP}
	return made
