# Aiming down the sights

Started 2026-12-15, hooked into the player 2026-12-16. The owner: "better shooting, how they aim
down sights". Numbers and shapes live in `scripts/weapon_aim_feel.gd`; `player.gd` and the
viewmodels use them.

## The one rule

Whatever moves the aim moves the EYE (`aim_pivot`, between the view pivot and the camera). The gun,
its sights and the bullet hang from the eye, so they stay on one line through breathing, walking
and the kick. What moves the gun alone runs along the sight line or turns about it, so it cannot
take the sights off the target. A sideways push on the gun of more than 1 mm, or a turn of more
than 0.15 degrees, would quietly give the shot hip spread: do not add one.

## What it does

- **Held is enough.** With the aim button held the sights come back by themselves after a reload,
  the bolt, a stun, a magazine check or a climb (`_can_aim`).
- **The raise.** Quick off, soft arrival, a little low and wide on the way (`Raise`). The zoom
  follows the same curve, so gun and zoom arrive together. The last of a sprint's tilt goes with it.
- **Spread** follows where the gun is seen to be. Once it looks aimed, it shoots as aimed.
- **The kick** rises over about three ticks. About 65% is the player's to pull down again; the rest
  settles by itself, kept apart from his aim so it never fights the mouse. The gun comes back along
  the sight line and twists about it, the view rolls and widens a hair, all by calibre
  (`visual_recoil_impulse`). The shake of the picture is for hip fire only: while aimed it would
  slide the near sight off the far one.
- **Breathing and walking** move the aim: more when tired or with a heavy gun, less crouched, prone
  or through glass.
- **Sensitivity** follows the zoom and the glass. One knob: `ads_mouse_multiplier` in `player.gd`
  (0.90; 1.0 carries the picture past the sights as at the hip).
- **Weight.** Pace while aimed goes by the gun's mass: about 0.83 for the pistol, 0.58 for Yuzuru.
- **Crosshair** fades as the gun comes up. Hit markers show on zombies, red and larger for a kill.
- **Peeps.** The holes of Yuzuru, Shigure and Raiden were too small to see a man through. They are
  opened in the hand-held gun's own mesh about the same centre (`open_peep`); the aim line and the
  dropped guns are untouched.
- **Zombies** are shot by their parts, so a reaching arm can be hit and a shot beside the neck
  misses. The parts share layer 20 with the park's fruit; the fruit are areas, so that query takes
  bodies only.

## In the city

Killed, the player goes down, and after 3.6 s stands up on the trail he walked, at the last place
with no zombie within 16 m, with a full magazine and at least four spare. `-- --gun=hayate` or
`-- --gun=hayate,scope_01` starts with another gun. He starts with the UZI, 30 and 120.

## Sounds still missing

Only Akane (the pistol) has a shot. The repo owns no other gunshot. `assets/audio/weapon_mechanics/
akane/shot_01..04.wav` (CC0, on record there) are 9 mm, so they could serve the UZI and Shigure as
they are. For the rifles they would only be a stand-in. `extraction_weapon_audio.gd` plays them.

## Tests

`tests/probe_aim_feel.gd` (headless), `-- --map` for the city, `-- --strips` (windowed) for the
pictures in `reports/aim/`.
