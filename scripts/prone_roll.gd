extends RefCounted
## Rolling while prone (the owner, 2026-12-16): "when we go prone ... we can turn around on our
## backs ... if I want to look up in the sky I could do that because I'm laying on my back ... if I
## want to look to my side, I could do that because I'm laying on my side ... if you want to move,
## we'll go back to the [way] we were looking and crawl that way."
##
## Lying down there are five ways to be: on the belly, on the left side, on the back, on the right
## side. Q rolls one quarter to the left, C one quarter to the right (the lean keys, which do not
## lean while prone). A move key rolls back onto the belly the short way, and only then crawls,
## in the direction he is looking. Each quarter takes about a third of a second.
##
## What each way of lying allows (defaults, the owner's to tune):
##   belly: look up to 35 degrees, down to 45 (the neck only bends back so far lying face down);
##   side:  up to 70, down to 60, the view tilted 32 degrees toward the ground;
##   back:  up to 89 (the sky), down to 20, the eyes a little lower.
## Shots from the side or the back go 20 % wider; none while rolling.

const QUARTER_SECONDS := 0.32
const BELLY_UP := 35.0
const BELLY_DOWN := 45.0
const SIDE_UP := 70.0
const SIDE_DOWN := 60.0
const SIDE_TILT := 32.0
const BACK_UP := 89.0
const BACK_DOWN := 20.0
const BACK_LOOK := 30.0          # rolled onto the back, the eyes go at least this far up
const BACK_EYES := 0.24          # head height on the back (prone on the belly is 0.34)
const SIDE_EYES := 0.38
const OFF_BELLY_SPREAD := 1.20

## Where he is going, in quarter turns: 0 belly, -1 left side, 1 right side, 2 or -2 back.
var turn := 0
## Where he is now, eased toward `turn`.
var shown := 0.0
## The view's tilt this moment, radians (put on the aim pivot by the player).
var roll := 0.0


func reset() -> void:
	turn = 0
	shown = 0.0
	roll = 0.0


## One quarter to the left (-1) or right (+1). From the back it goes on round.
func roll_toward(way: int) -> void:
	turn += way
	if turn > 2: turn -= 4
	if turn < -2: turn += 4
	# Keep `shown` on the same side of the circle as `turn`, so the roll goes the short way.
	if absf(float(turn) - shown) > 2.0: shown += 4.0 * signf(float(turn) - shown)


## Back onto the belly the short way (asked by a move key).
func to_belly() -> void:
	turn = 0


func on_belly() -> bool:
	return turn == 0 and absf(shown) < 0.02


func rolling() -> bool:
	return absf(float(turn) - shown) > 0.04


## How far onto the back he is, 0..1, and how far onto a side (signed, -1..1).
func _back() -> float:
	return clampf(absf(shown) - 1.0, 0.0, 1.0)


func _side() -> float:
	var a := absf(shown)
	return signf(shown) * (a if a <= 1.0 else 2.0 - a)


func tick(delta: float, prone: bool) -> void:
	if not prone:
		reset()
		return
	shown = move_toward(shown, float(turn), delta / QUARTER_SECONDS)
	roll = -deg_to_rad(SIDE_TILT) * sin(_side() * PI * 0.5)


## The pitch he may look between, radians (down, up).
func pitch_range() -> Vector2:
	var side := absf(_side())
	var back := _back()
	var up := lerpf(lerpf(BELLY_UP, SIDE_UP, side), BACK_UP, back)
	var down := lerpf(lerpf(BELLY_DOWN, SIDE_DOWN, side), BACK_DOWN, back)
	return Vector2(-deg_to_rad(down), deg_to_rad(up))


## The lowest pitch the eyes are eased up to: rolled onto the back, he is looking up.
func least_pitch() -> float:
	return deg_to_rad(BACK_LOOK) * _back()


func eye_height(belly: float) -> float:
	return lerpf(lerpf(belly, SIDE_EYES, absf(_side())), BACK_EYES, _back())


func spread_scale() -> float:
	return OFF_BELLY_SPREAD if turn != 0 else 1.0
