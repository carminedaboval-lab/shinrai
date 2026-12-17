# Parkour

The owner's direction, 2026-11-29 (his words): "the game has to have parkour built in it", "i want also players to parkour around top of houses", "animation can be simple for now but they have to imitate real parkour we can do it first without the weapons", "dont forget study parkour movements", and for roofs: "players should be able to go up a small slope but make it that if they sprint up it a piece of tile falls of where the player stepped or maybe 2 if they have them".

## What is built (first pass, uncommitted)

- `scripts/parkour/parkour_player.gd`: a weapon-free first-person body with the moves below. It stands beside `scripts/player.gd` and touches none of it; it is to be merged into the real player once the moves are right. Speeds, gravity, jump and body size are the real player's own.
- `scripts/parkour/roof_tiles.gd`: tiles that come loose under a sprinting foot.
- `scripts/map1/map1_blockout.gd`: `parkour` (or `-- --parkour`) spawns that body; `Play Map Parkour.cmd` starts on the homes street.
- `scripts/map1/map1_world.gd`: `roof_reach`. Every house within 16 m of the parkour player is the full house at any height, so walls, balconies and roofs within a run and a jump have real collision. Before this a player high up was "on no street" and the houses under him went back to their grey boxes.
- `tests/probe_parkour.gd`: 22 checks, 16 on a course of boxes at stated sizes and 6 on a real Map 1 house. `-- --course-only` skips the map. It never grabs the mouse.

Run: `godot --headless --path . --fixed-fps 60 --script res://tests/probe_parkour.gd` (through `tools/godot_locked.ps1`).

## Controls

Jump is the one button for every upward move: pressed at something, it does the move that thing calls for; pressed at nothing, it jumps. Holding forward in the air catches a ledge within reach. Shift sprints. Crouch at a sprint slides; crouch held as a long drop lands rolls.

## The moves and the real ones they follow

Heights are above the feet. "Thin" is under a metre through with ground beyond.

| Obstacle | Pace | Move | Time | Run kept |
|---|---|---|---|---|
| up to 0.35 m | any | walked up | - | all |
| 0.45 to 0.6 m, thin | any | hurdle: a stride over, no hands | 0.3 to 0.6 s | all |
| 0.6 to 1.25 m, thin | run | speed vault: one hand, body level on its side, outer leg leads | 0.5 to 0.7 s | 90 % |
| 0.6 to 1.25 m, thin | walk | step vault: hand, outer foot on top, inner leg through | 0.9 to 1.15 s | about half |
| 0.6 to 1.25 m, 0.45 to 1 m through | run | kong vault: dive, both hands, knees through the arms | 0.6 to 0.9 s | 85 % |
| 0.45 to 1.25 m, deep | any | step-up onto it | 0.4 to 0.6 s | little |
| 1.25 to 2.6 m | from a stand | jump, catch, climb-up | 1.0 to 2.0 s | none |
| up to 2.9 m | from a run | wall run, cat hang, climb-up | 0.85 to 1.9 s | none |
| a ledge 0.9 to 2.0 m above the feet, in the air | - | cat leap: hands catch, then climb-up | 0.8 to 1.6 s | none |
| a drop of 1.8 m or more, crouch held | moving | roll | 0.7 s | 75 % |
| the same drop, no crouch | - | plain landing: the run stops for half a second, a second from 3 m | - | a quarter |
| crouch at a sprint | - | slide | 0.85 s | - |

The camera follows what the head does in the real move: low and tilted toward the planted hand in a speed vault; down at the hand spot then up in a kong; in a climb, to just under the edge, held there for the hang, then over it looking down and forward as the chest clears.

## What the study found (2026-11-29)

Sources: Breaking Muscle's parkour coaching articles (vaults, wall run, climb-up, precision, rails), MovNat's vaulting guide, American Parkour's speed vault tutorial, the Wikibooks Parkour book, Wikipedia's vault article, Translate Parkour (wall run, roll), and papers: Croft et al. on the wall run (2019) and on when traceurs roll (2017), Puddle and Maulder and Standing and Maulder on landing forces, Grosprêtre on traceurs' jumps. Roof footing is from roofing guidance (IIBEC), not from a parkour source.

- **Vaults** suit obstacles from mid-thigh to the ribs, about 0.65 to 1.25 m; higher is climbed. Under that a thin thing is strode over.
- **Speed vault:** take off from the vaulting hand's side at about 45 degrees; the hand only balances; land on the inner foot striding. The eyes go beyond the landing.
- **Kong:** for deep obstacles; hips rise over the hands, knees between the arms.
- **Wall run:** an intermediate run-up is best, not a flat sprint; take off a leg's length out; the foot strikes at thigh to waist height. A trained person tops out a wall of 2.7 to 3.0 m; the record is 4.0 m.
- **Climb-up:** arms long, feet staggered on the wall; the upper leg drives as the arms pull; the hands turn into a press; the feet land between the hands, never the knees. About 2 s for a competent person.
- **Cat leap:** the balls of the feet meet the wall first, the hands a split second later.
- **Running gap jump:** about 3 m for most people, 3.5 to 4.5 m trained. The body here clears 3.8 m.
- **Roll:** used for drops above about the body's own height; diagonal, over the back of one shoulder to the opposite hip. No single threshold: some never roll below 2.3 m, some roll from 1.2 m.
- **Reach, 1.75 m adult:** standing grip about 2.14 m; standing jump 0.5 to 0.6 m, so a standing jump's hands reach about 2.7 m.
- **Tiled roofs:** stepping in the middle of a tile cracks it and loose-laid tiles dislodge; steep or wet tile is dangerous. Upright footing to about 30 to 35 degrees is an estimate.
- **Not found in any coaching source: the slide.** A traceur goes under a bar with an underbar, a crouched run or a roll.

Where the game departs from the study, and why:
- **Climb-up time is about half the real 2.6 to 2.9 s** for a wall at the limit. The real time would stop the game for nearly three seconds. The owner's to tune (`_begin_climb`, the `whole` line).
- **The slide is kept** as a game move although it is not parkour. The owner's to keep or drop once the underbar exists.
- **The jump is the real player's** (0.72 m), a little more than a real standing jump, so reach figures were set to end at the real totals (2.6 m from a stand, 2.9 m from a run).

## Roof tiles

Sprinting UP a kit house's tiled roof knocks one tile loose per stride where the foot came down, two about three times in ten. Each is a real loose piece (2.6 kg) that slides, goes over the eave and lands; the roof keeps a dark patch of underlay where it lay. Walking knocks none. Only a kit house's own roof counts; a lean-to, a stand-in building's flat top and a wall do not. A loose tile is never removed while it is in view; past 36 the oldest out of sight goes. A house with a mark is treated as touched, so it is not swapped back to its far-off look in view.

## Not built yet

- No hands or body are drawn: the moves are camera and timing only.
- No sound (footsteps, a hand slapping a wall, a tile breaking). That belongs to the sound pass.
- Moves from the study not yet in: lazy vault (an oblique approach), dash vault, tic-tac, underbar, precision landing, balance on narrow tops (a wall top is run at full speed today, which is wrong: 0.8 to 1.2 m/s on a rail, 3 to 5 on a top 20 cm wide), hang-and-drop from high edges.
- No stamina, no fall damage: this body has neither yet.
- Stand-in buildings (the blocks with drawn-on windows) are still plain boxes to climb: no ledges, pipes or balconies.
- Not played by a person yet. The checks say the moves trigger and end where they should; they cannot say how it feels.
- Merging into `scripts/player.gd` (weapons, bodycam rig, medical) is a later step; that file has other sessions' uncommitted work in it.

## 2026-12-15: on the real player, with hands

The moves are now on the real player (`scripts/player.gd`), with the gun, and every move has its own first-person animation. `parkour_player.gd` stays as the weapon-free test body. They run only where `player.parkour_enabled` is true; Map 1 sets it. It is false everywhere else, and then every old movement rule stands.

### Files

- `scripts/parkour/parkour_moves.gd`: chooses the move, sweeps its path, carries the body and the eyes. One helper owned by the player (`player.parkour`).
- `scripts/parkour/parkour_hands.gd`: the two bare arms (`first_person_arms.glb`, life size). No animation files: each move is a line of keys per hand, either in the view or on the world, and each arm is solved as two bones to its hand.
- `scripts/parkour/parkour_legs.gd`: the legs of the player's own body in a slide, vault, climb and heavy landing.
- Small hooks in `player.gd`, `fx/bodycam_rig.gd` (pitch and roll), `urban_explorer_body.gd` and the player part of `map1_blockout.gd`.
- `tests/player_moves_course.gd` (the course), `tests/probe_player_moves.gd` (checks), `tests/player_moves_capture.gd` (strips of 8 frames in `reports/parkour/`; `--bodycam`, `--side`, `--fine`).

### Moves and their hands

| Move | When | Hands | Stamina |
|---|---|---|---|
| jump | Space, standing | both arms thrown up together | 12 |
| running jump | Space, over 4.5 m/s | arms go opposite ways and change over in the air | 12 |
| light landing | 2 to 8 m/s down | a short dip; no pace lost | 0 |
| heavy landing | from 8 m/s down, about 1.8 m | both hands down on the ground, deep crouch | 0 |
| roll | heavy, moving, crouch held | one arm laid across, the other to the ground | 0 |
| hurdle | 0.36 to 0.62 m, thin | none planted; one arm across for balance | 12 |
| speed vault | 0.62 to 1.25 m, thin, running | left hand flat on the top, right arm forward | 18 |
| step vault | the same, walking | right hand and left foot on the top | 18 |
| kong vault | 0.45 to 1 m through, running | both hands strike together and push behind | 18 |
| stride up | low and deep | none planted | 12 |
| step-up | 0.62 to 1.25 m, deep | both hands flat, then a foot between them | 18 |
| climb-up | to 2.6 m, 2.9 m with a run-up | both hook the edge, pull, turn over into a press | 18 |
| wall run | over 1.9 m, running | right hand slaps the wall, left takes the edge first | 18 |
| ledge catch | falling short, in the air | one blow of both hands, a jolt, then the climb | 18 |
| slide | crouch at a sprint | left hand skims the ground, right arm up | 8 |
| hang and drop | crouched, back off an edge | flat, then hooked; crouch lets go, Space or W climbs | 12 |

### Rules worth knowing

- **Nothing is passed through.** The body is lifted clear of the edge first and crosses after. Every straight piece is swept with the body's own capsule before the move may begin, and the eyes' way is felt too. If any piece is blocked, the move is refused and costs nothing.
- **Timing.** 0.10 s of coyote time, 0.12 s of buffer. At a run a press up to about 2.4 m before an obstacle still counts: he runs in and takes off by himself.
- **`camera_motion`** (default 0.8) is the one number for how much the moves turn and dip the view.
- **The gun** drops away as a hand move begins and starts back up as the hands come free. Aiming, shooting or reloading takes it back from a jump at once.
- **Interrupting.** Stun, death, fly mode, redeploy or being moved elsewhere all go through `interrupt()`, which restores collision, capsule, view and gun.
- **Refused:** during a reload, healing, a stun, or crouched; and on tree trunks (their collider is a cut-off post under a crown), open house doors and people.

### Measured

Run 2026-12-16 on the finished code: `probe_player_moves.gd` 374 passed, 0 failed (the car bonnet hand is fixed); `test_mantle_physics` 18/0, `test_survival_physics` 38/0, `probe_parkour --course-only` 16/0. Strips looked at: a hand hooked over an edge stood its thumb up and back, reading as a pointing finger from behind; it now folds over the top with the fingers (`THUMB_OVER` in `parkour_hands.gd`). The kong vault left the picture empty for a moment after the push; the arms now come back round in front for the landing.

## 2026-12-16: aiming through a climb, hanging, rolling while prone

The owner: "you're never really stuck in an animation".

- **One-handed climb, chest to neck (1.10 to 1.60 m).** It starts with both hands on the edge and the gun put away, like any climb. Aim pressed on the way up: the right hand lets go and brings the gun up, the left finishes the climb, and the gun aims and fires through it. The gun reaches the eye at 0.75 of the ground speed (`armed_raise`), the rest of the climb runs 18 % slower (`ARMED_PACE` 0.82), shots go 22 to 27 % wider and kick 7 to 14 % harder, rising with the height of the edge (the owner's figures). The head's dip toward the edge is cut to 30 % once aimed, so the aim stays put. The gun's own left arm is drawn in at the shoulder while the bare left hand holds the edge, so there are never two left hands. Over the head or under the chest the climb stays two-handed, as before.
- **Hanging.** Crouch while the hands are on the edge of a climb (before the pull) stops there in a hang. From any hang (this one, or backing off an edge crouched) aim brings the gun up in the free hand: the top of the penalty, 27 % and 14 % (default). Jump or forward climbs on; crouch lets go.
- **Prone rolling** (`scripts/prone_roll.gd`). Z lies down (now in the city too, not only in a raid). Lying down, Q rolls a quarter to the left and C to the right (the lean keys, which no longer lean while prone): belly, side, back. On the belly the look goes up only 35 degrees; on a side 70, with the view tilted 32 degrees; on the back up to 89, the sky, with the eyes lower. A move key rolls back onto the belly first, then he crawls the way he is looking. Shots from a side or the back go 20 % wider, none mid-roll. All figures defaults for the owner to tune.
- Tests: `tests/probe_armed_climb.gd` (48 checks: which heights go one-handed, the draw on aim, the penalties, 1.23 times as long aimed, the hang, aiming and firing from it, climbing on), `tests/probe_prone_roll.gd` (15 checks). Strips: `reports/parkour/armed_climb.jpg`, `hang_aim.jpg`.
- **Not done:** the player's own visible body keeps its belly-down prone pose on a side or the back; the right hand is the gun's gloved one while the left is bare; mouse turns while hanging are not limited, so a hand can be stretched far from the edge.
- **Later, by the owner:** zip lines across the city, underground tunnels, other ways through.
### Not done

- The hands are bare while most guns still have their own enlarged gloved hands, so the skin changes between a gun and a move.
- No sound for hands, feet or landings.
- The body's torso keeps one upright pose in a move. It shows only from outside.
- Not played by a person yet. Timings and camera are first guesses for the owner to tune.
