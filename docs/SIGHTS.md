# Sights

Six real-counterpart sights, built to their published sizes. Each one has an in-game name and no real trademarks or logos on the model. The real counterpart appears only in the scene metadata (`real_counterpart`), in the catalogue, and in this file.

In this pass the sights are fitted only to the guns in `Play Zombie Fight.cmd`: the Glock, the M4A1 and the M40A5.

| Key | In game | Real counterpart | Power | Fitted to now |
|---|---|---|---|---|
| `rmr` | TAKA / R3 MINI DOT | Trijicon RMR Type 2 RM06, 3.25 MOA dot | 1x | akane (Glock 17 MOS) |
| `aimpoint_t2` | AKARI / A2 MICRO DOT | Aimpoint Micro T-2, 2 MOA, on an LRP mount with a 39 mm lower-1/3 spacer | 1x | raiden_r56 (M4A1) |
| `eotech_exps3` | HOTARU / HX3 HOLO | EOTech EXPS3-0: 68 MOA ring, 1 MOA dot | 1x | raiden_r56 |
| `acog_ta31` | TAKA / T4 PRISM | Trijicon ACOG TA31F 4x32 on a TA51 mount | 4x | raiden_r56 |
| `lpvo_1_6` | KAGEROU / K6 LPVO | 1-6x24 LPVO (Nightforce NX8 body; Vortex Razor Gen II 1-6 power and second focal plane) in a cantilever mount | 1-6x, second focal plane | raiden_r56 |
| `sb_pm2_3_12` | TSURUGI / T-12 SCOPE | Schmidt & Bender PM II 3-12x50 (the M40A5's own scope), in 34 mm rings | 3-12x, first focal plane | hayate (M40A5) |

Not fitted yet: kite, shigure, tobikage and yuzuru. Their catalogue entries are unchanged.

The builders are in `tools/weapon_real/optics/`. The scenes are in `assets/weapons/optics/<key>/`, and the comparison sheets in `reports/optics/<key>_vs_reference.jpg`.

## Controls (Map 1)

- **T** on the keyboard, **View** on the pad: puts the next sight the gun takes on it, ending with iron sights. The sight's name shows for a moment under the centre of the view. The gun keeps its rounds.
  - On the M4 the order is HX3, A2, T4, K6, then irons.
  - The T key is otherwise bound only in extraction runs (track). Map 1 does not use it.
  - The pad's D-pad left/right is lean, so the swap uses the View button, which Map 1 leaves free.
- **Mouse wheel** up/down, or **D-pad up/down** on the pad, while aimed through the K6 or the T-12: turns the power ring one mark.
  - K6 marks: 1, 2, 3, 4, 5, 6.
  - T-12 marks: 3, 4, 5, 6, 8, 10, 12.
  - The power shows briefly on the HUD.
  - Not aimed, or on a fixed-power sight, the wheel and the D-pad do what they did before.

## How a sight is mounted

- **Catalogue** (`scripts/extraction_weapon_catalog.gd`):
  - `OPTICS` holds one entry per sight: its `weapons` list, `magnification` (the power it starts at), `zoom_steps`, `focal_plane`, `eye_relief_m`, `aperture_radius_m` and `replaces`.
  - Each gun has `compatible_optics` (its own order), `optic_rail_offset_m` and `optic_eye_behind_socket_m`.
- **Offered sights.** `offered_optics(gun)` lists every compatible sight except an older one that a compatible newer sight `replaces`:
  - the AME reflex is replaced by the R3, A2 and HX3;
  - the TOBI prism is replaced by the T4 and K6;
  - the KASUMI scope is replaced by the T-12.

  The old sights still mount, so saved loadouts and old tests keep working. They are only no longer offered.
- **Rail position.** The sight sits on the gun's `OpticSocket`, moved along the rail by `optic_rail_offset_m`. Every offset puts the mount's recoil lug in a rail slot (on the M4, slot centres are 3 mm + n x 10 mm ahead of the socket).
- **Eye position.** The eye stays at the gun's cheek weld (`optic_eye_behind_socket_m`, the same place the irons are seen from):
  - a 1x sight is seen from there, so changing sights never moves the head;
  - a magnified sight is mounted with its eyepiece as close to that point as the rail allows, and seen at its published eye relief.
- **M40A5 base.** The Hayate's scope base is a sloped (30 MOA) rail, so its `OpticSocket` now sits on the spline tops and follows the slope (`assets/weapons/hayate/hayate_weapon.tscn`).
- **Reticles.** The viewmodels load each scene's `reticle_shader` metadata for the rear glass. Magnified sights get `magnification`, `eye_relief_m`, `aperture_radius_m` and `calibration_magnification`.
  - A first-focal-plane reticle (T-12) grows with the power.
  - A second-focal-plane reticle (K6) keeps its size in the eye and is true at 6x.
  - The new sights keep their own coated glass. The old amber pane goes only on the old sights.
- **Scope picture** (`scripts/extraction_prism_scope_view.gd`):
  - It is rendered as plain linear scene light: no exposure of its own, no tone mapping, no glow, in a float buffer. The main view grades it once, like everything else. Before this, it was graded twice: too dark by day and washed out at night.
  - Only the field the eyepiece can show is rendered, so the picture stays sharp at 12x.
  - Viewmodel layer 20 is excluded, as before.
- **Look speed.** The look speed follows the power the ring is set to (`player._sight_magnification()` asks the viewmodel).

## Measured (tests/probe_sights.gd)

| Gun + sight | Sight line over bore | Over rail | Eye relief in game | Mount |
|---|---|---|---|---|
| akane + R3 | 24.4 mm | 13.6 mm (10.4 mm above the irons) | 239 mm | on the slide in front of the rear sight, moves with the slide |
| raiden + HX3 | 77.8 mm | 48.6 mm (window centre, measured on the maker's rear photo) | 164 mm (`optic_rail_offset_m` -0.006; it was -0.026, 144 mm, until 14:22 on 2026-12-16) | lug in a slot, -0.17 mm |
| raiden + A2 | 68.2 mm | 39.0 mm (lower 1/3) | 115 mm (rear of the upper's rail, just ahead of where the folded rear sight sits) | lug in a slot, 0.00 mm |
| raiden + T4 | 70.2 mm | 41.0 mm | 38 mm (published) | both cross-bolt lugs in slots, +0.14 mm |
| raiden + K6 | 69.6 mm | 40.4 mm | 95 mm (published) | lug in a slot, -0.07 mm |
| hayate + T-12 | 53.6 mm | 25.5 mm at the socket | 90 mm (published) | rings on the sloped base, -0.08 mm |

On every pair, the first aimed shot at 25 m and at 100 m lands on the reticle's aim point, within the gun's own aimed spread.

## Owner's play test, 2026-12-16

- **Glock + R3, shots low of the dot.** Measured in the running Map 1 game (tests/probe_dot_on_shot_line.gd): still, the dot sat on the screen centre (0.00 MOA, also the rendered spot), but each shot flipped the pistol 5.4 degrees up and it took 0.5 s to come back. At 0.30 s between shots the dot was still 28 MOA (33 at most) above the shot line, so hits landed 81 / 198 / 409 mm under the dot at 10 / 25 / 50 m; at 0.12 s, 211 MOA. The flip was the Akane's cosmetic muzzle rise (assets/weapons/akane/akane_viewmodel.gd), which turned the gun, and the slide-mounted dot with it, off the eye's line. It now fades out as the gun comes to the eye (_flip_share()): aimed, the kick is the eye's climb and zoom punch plus the gun's travel back along the sight line. After: 0.00 MOA at every shot, hits within 0 to 5 mm of the dot (spread aside) at 10, 25 and 50 m, day and night. The M4 with the A2 measured 0.00 MOA before and after (its kick only twists about the sight line).
- **A2 too small.** It sat 165 mm in front of the eye; moved back 50 mm (five slots) to 115 mm, at the rear of the upper's rail. The tube's rear ring is 43 % larger on screen and the clear view through it (limited by the 18 mm objective) 27 % larger.
- **HX3 a big box.** Measured on the maker's rear photo at 5.41 px/mm: the real EXPS3 is also a window over a full-height rear cover (window 30.9 x 22.4 mm, centre 53.6 mm above the base bottom, 42.3 mm of housing under it). The model was within 2 mm, but its window sat 1.7 mm too high and was 0.4 x 0.8 mm small, and its anodising and rear mark were too pale. Now: real window size and height (sight line 48.6 mm over the rail), the body cut clear of the window, frame 39.6 x 31.0 mm, near-black anodising (sRGB 0.105, as the A2) and a moulded, not pale, rear mark. On screen the window is 10 % taller, the housing under it 2.5 % shorter and the rear face about 40 % darker. Its place on the rail is unchanged: moving it back one slot makes the window 7 % bigger but the box 8 % bigger too.
- **Checker pass (same day).** Three things the fix above left:
  - The HX3 window glass was a pale albedo at 7 % alpha, so it was lit like paint and laid a milky blue-grey veil over the view: aimed at night the window centre read 121/255 against a dark street, the zombie barely visible; by day the view through it had half the contrast of the street around it. The glass is now a dark cool tint at 8 % (it takes light away, as real glass does, and keeps its reflections): night 48/255, contrast through the window 2.1x (night) and 1.8x (day) what it was.
  - A 12 x 7 mm black block (a "cross-bolt nut" read off the side photo) sat dead centre on the rear face over the rail. The maker's rear photo has nothing there; the step in the side photo is the bottom screws' bosses. Removed.
  - The HX3's rail offset was changed from -0.026 to -0.006 by another session at 14:22 (two slots forward), so the eye relief is 164 mm, not 144: the window is back to 112 px tall at 1600 x 900 (it was 124 after the fix) and the rear face about 12 % smaller on screen (144/164).

## Known problems

- **TAKA T4 mount:** fixed in the review pass. The cross-bolt lugs are now 60 mm apart (s 16 and 76) on the 10 mm slot pitch, 4.4 mm bolts sitting 2.9 mm deep in the 3.0 mm slots. The probe passes (77/0).
- **Hayate scope base:** it slopes up toward the muzzle. A real 30 MOA base slopes the other way. Hits are unaffected (the shot follows the eye), but the scope sits 28 MOA nose-up to the bore.
- **TAKA R3 on the Akane:** the slide's rear round counter glows just under the R3 window.

## Tests

- `tests/probe_sights.gd` (windowed, `--fixed-fps 60`) checks every gun-and-sight pair:
  - mounted on the rail, with no floating or clipping;
  - the reticle axis on the bullet's line;
  - first aimed shot at 25 m and 100 m;
  - the window or eyepiece picture fully in view;
  - every zoom mark, with the look speed, reticle and picture following;
  - the HUD power readout;
  - the T and View swap cycle.

  `--fit` runs only the bench checks. To add a gun, give it catalogue entries and add its key to `GUNS`.
- `tests/probe_dot_on_shot_line.gd` (windowed, `--fixed-fps 60`) loads Map 1 as Play Zombie Fight.cmd does and measures, with sway and recoil on, where the dot is against the screen centre: still, at every shot of strings at 0.30 s and 0.12 s, and after, with boards at 10, 25 and 50 m. `--sight=raiden_r56:aimpoint_t2` tries another pair, `--trace` prints the dot tick by tick after one shot.
- `tests/sight_ads_capture.gd` writes `reports/optics/ads_<gun>_<sight>_<day|night>[_<power>x].jpg` in the Map 1 street.
