"""AKANE / A-9 rebuilt as its real counterpart: Glock 17 Gen 5 (MOS), 9x19.

Blender 5.2:  blender --background --python tools/weapon_real/akane_glock17.py
Dimensions traced in millimetres from a calibrated left-side photograph
(Wikimedia Commons "Glock 17 Gen 5 Gun white bg crop.png") and checked against
factory figures: length 202 mm, slide 186 mm, height 139 mm, width 34 mm,
barrel 114 mm. Reference frame: x = mm behind the muzzle crown, y = mm below
the top of the sights, z = mm to the gun's left. The 2050 variant has flush optical
electronics; its laser markings sit where the factory's do, with in-game names.
Side-surface detail (takedown pad, slide-stop shelf, dust-cover step, thumb-rest
scallop, pins, catch, extractor pocket) was placed from the GLOCK 360-degree
side frames in refs/photos/glock17_gen5 (3.48 px/mm, measuring only).
"""
import sys, math
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
import wr
from trace import shape
from akane_electronics import build as build_electronics

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / 'assets/weapons/akane/akane_geometry.glb'
X0, BORE_Y, BORE_MM = -0.113, 0.020, 15.0


def P(x, y, z=0.0):
    return (X0 + x / 1000.0, BORE_Y - (y - BORE_MM) / 1000.0, z / 1000.0)


def XY(pts):
    return [P(x, y)[:2] for x, y in pts]


def arc(cx, cy, r, a0, a1, n=8):
    # Angles in degrees in the (x right, y down) photo frame.
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def side(name, pts, half, m, z=0.0):
    return wr.extrude_xy(name, XY(pts), (z - half) / 1000, (z + half) / 1000, m)


def section(name, pts_zy, x0, x1, m):
    return wr.extrude_zy(name, [(z / 1000, P(0, y)[1]) for z, y in pts_zy], P(x0, 0)[0], P(x1, 0)[0], m)


def top(name, pts_xz, y0, y1, m):
    return wr.extrude_xz(name, [(P(x, 0)[0], z / 1000) for x, z in pts_xz], P(0, y1)[1], P(0, y0)[1], m)


def luminous(m, strength):
    """Sight paint is bright against the dark slide even in its own shadow:
    a faint self-glow keeps the dot and U outline readable when aimed."""
    bs = m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Emission Color'].default_value = (1.0, 1.0, 0.96, 1.0)
    bs.inputs['Emission Strength'].default_value = strength
    return m


wr.reset()
M = dict(
    slide=wr.mat('A9 nDLC slide', (0.019, 0.021, 0.023), 0.57, 0.54),
    frame=wr.mat('A9 frame polymer', (0.016, 0.017, 0.018), 0.0, 0.67),
    grip=wr.mat('A9 grip texture', (0.017, 0.018, 0.019), 0.0, 0.75),
    small=wr.mat('A9 blackened steel', (0.055, 0.058, 0.060), 0.85, 0.36),
    bright=wr.mat('A9 bright steel', (0.50, 0.50, 0.49), 1.0, 0.28),
    barrel=wr.mat('A9 nDLC barrel', (0.040, 0.042, 0.044), 0.80, 0.30),
    bore=wr.mat('A9 bore', (0.010, 0.010, 0.010), 0.9, 0.45),
    white=luminous(wr.mat('A9 sight white', (0.82, 0.82, 0.78), 0.0, 0.45), 0.35),
    sight=wr.mat('A9 sight polymer', (0.025, 0.026, 0.027), 0.0, 0.55),
    mag=wr.mat('A9 magazine polymer', (0.017, 0.018, 0.019), 0.0, 0.6),
    brass=wr.mat('A9 brass', (0.72, 0.52, 0.24), 1.0, 0.28),
    copper=wr.mat('A9 copper jacket', (0.70, 0.36, 0.20), 1.0, 0.30),
    follower=wr.mat('A9 orange follower', (0.85, 0.30, 0.05), 0.0, 0.5),
)

# ---------------------------------------------------------------- slide ----
SLIDE_TOP, SLIDE_BOT, SLIDE_HALF = 4.2, 27.6, 12.75
FRONT, REAR = 1.6, 184.0
prof = arc(5.8, 8.4, 4.2, 180, 270, 8) + [(REAR - 0.6, SLIDE_TOP), (REAR, SLIDE_TOP + 0.6), (REAR, SLIDE_BOT), (FRONT + 1.6, SLIDE_BOT), (FRONT, SLIDE_BOT - 1.8)]
slide = side('Slide', prof, SLIDE_HALF, M['slide'])
# Gen 5 slide section: flat sides, flat top, broad 45-degree top chamfers.
sec = [(-SLIDE_HALF, SLIDE_BOT + 1), (SLIDE_HALF, SLIDE_BOT + 1), (SLIDE_HALF, 8.6), (SLIDE_HALF - 0.6, 7.7), (8.9, SLIDE_TOP), (-8.9, SLIDE_TOP), (-SLIDE_HALF + 0.6, 7.7), (-SLIDE_HALF, 8.6)]
wr.boolean(slide, section('slide_section', sec, -2, 190, None), 'INTERSECT')
# Gen 5 nose is radiused in plan view as well.
R_NOSE = 3.6
right = [(FRONT - 0.3 + R_NOSE - R_NOSE * math.cos(math.radians(a)), -(SLIDE_HALF - R_NOSE) - R_NOSE * math.sin(math.radians(a))) for a in range(0, 91, 15)]
plan = right + [(FRONT + 8, -SLIDE_HALF - 1), (REAR + 2, -SLIDE_HALF - 1), (REAR + 2, SLIDE_HALF + 1), (FRONT + 8, SLIDE_HALF + 1)] + [(x, -z) for x, z in reversed(right)]
plan_cut = top('slide_plan', plan, -2, 40, None)
wr.boolean(slide, plan_cut, 'INTERSECT')

cuts = []
PITCH = 5.08
for k in range(7):
    for cx, rear in ((144.5 + PITCH * k, True), (10.6 + PITCH * k, False)):
        for s in (1, -1):
            # Gen 5 serrations are narrow sawtooth cuts (about 1.3 mm across on
            # the 5.08 mm pitch, measured on the left factory photo): a steep
            # wall the thumb pushes against (facing the muzzle on the rear set,
            # the rear on the front set) and a short ramp back up to the flat,
            # with a small radius at the root. They stop under the top chamfer
            # (the top-rear photo shows a clean chamfer) and run out through the
            # bottom edge. 0.85 mm deep.
            H = SLIDE_HALF
            wall = cx - 0.35 if rear else cx + 0.35
            ramp = cx + 0.95 if rear else cx - 0.95
            root = wall + (ramp - wall) * 0.22
            pts = [(wall, s * (H + 1.0)), (ramp, s * (H + 1.0)), (ramp, s * (H - 0.01)),
                   (root + (ramp - wall) * 0.18, s * (H - 0.74)), (root, s * (H - 0.85)), (wall, s * (H - 0.78))]
            cuts.append(top('serration', pts, 8.9, 29.0, None))
# Ejection port: right side, opening across the top to just past centreline.
# Glock port: the top opening runs across nearly the full slide top so the
# whole barrel hood shows from above; only the left top chamfer is left.
port = [(78.0, -1), (117.0, -1), (117.0, 12.5)] + arc(115.0, 12.5, 2.0, 0, 90, 4)[1:] + arc(80.0, 12.5, 2.0, 90, 180, 4)
cuts.append(side('ejection_port', port, 11.65, None, z=-3.1))
# Muzzle: barrel bore and recoil-spring tunnel.
# MOS cut and rear-sight dovetail recess on the top flat.
cuts.append(top('mos_cut', wr.rounded_rect(149.0, 0, 31.0, 17.0, 2.5, 4), SLIDE_TOP - 1, SLIDE_TOP + 1.35, None))
cuts.append(top('rear_dovetail', [(168.4, -8.6), (176.4, -8.6), (176.4, 8.6), (168.4, 8.6)], SLIDE_TOP - 1, SLIDE_TOP + 1.2, None))
cuts.append(top('front_dovetail', [(9.2, -1.7), (13.0, -1.7), (13.0, 1.7), (9.2, 1.7)], SLIDE_TOP - 1, SLIDE_TOP + 0.6, None))
# Extractor pocket (right side): the flat extractor sits flush in a milled
# pocket, so only its outline seam shows, as on the factory right-side photo.
EXT = [(117.4, 9.6), (133.5, 9.6), (134.5, 10.8), (134.5, 14.0), (117.4, 14.0)]
EXT_OUT = [(117.0, 9.3), (133.65, 9.3), (134.8, 10.7), (134.8, 14.3), (117.0, 14.3)]
cuts.append(side('extractor_pocket', EXT_OUT, 0.55, None, z=-SLIDE_HALF))
# Slide cover plate seam on the rear face.
wr.boolean(slide, cuts, 'DIFFERENCE')
seam = section('cover_plate_seam', [(z, y) for z, y in wr.rounded_rect(0, 16.2, 15.6, 20.2, 1.6, 3)], REAR - 0.25, REAR + 1, None)
inner = section('cover_plate_inner', [(z, y) for z, y in wr.rounded_rect(0, 16.2, 15.0, 19.6, 1.3, 3)], REAR - 1, REAR + 1, None)
wr.boolean(seam, inner, 'DIFFERENCE')
wr.boolean(slide, seam, 'DIFFERENCE')
wr.bevel(slide, 0.00035, 2, 30)
# Keyhole muzzle opening (barrel over recoil-spring tunnel), cut after the
# edge bevel so the round openings stay clean.
wr.boolean(slide, [wr.cylinder('barrel_hole', P(-3, BORE_MM), P(14, BORE_MM), 0.0069, None, 56), wr.cylinder('spring_hole', P(-3, 23.0), P(10, 23.0), 0.0037, None, 40)], 'DIFFERENCE')
wr.clean_slots(slide, M['slide'])
wr.smooth(slide, 30)

slide_parts = [slide]
# The flush electronics replace the cover plate and retain its two screws.
for sx in (137.5, 160.5):
    slide_parts.append(wr.cylinder('mos_screw', P(sx, SLIDE_TOP + 0.05), P(sx, SLIDE_TOP - 0.22), 0.0021, M['small'], 20))
    slide_parts.append(wr.cylinder('mos_screw_socket', P(sx, SLIDE_TOP - 0.2), P(sx, SLIDE_TOP - 0.24), 0.0011, M['bore'], 6))
# Rear sight: polymer, sloped face, factory square notch (3.5 mm wide, 2.4 mm
# deep) framed by the white "U" outline, which is square too: two side bars
# and a bottom bar around the notch, not a ring.
NOTCH_HW, NOTCH_BOT, NOTCH_TOP = 1.75, 3.4, 1.0


def square_notch(hw, bottom, top_y, r=0.22):
    return [(hw, top_y), (hw, bottom - r), (hw - r, bottom), (-hw + r, bottom), (-hw, bottom - r), (-hw, top_y)]


rs_sec = [(-8.3, SLIDE_TOP + 1.2), (8.3, SLIDE_TOP + 1.2), (8.0, SLIDE_TOP - 0.4), (6.4, NOTCH_TOP)] + square_notch(NOTCH_HW, NOTCH_BOT, NOTCH_TOP) + [(-6.4, NOTCH_TOP), (-8.0, SLIDE_TOP - 0.4)]
rear_sight = section('rear_sight', rs_sec, 168.6, 176.2, M['sight'])
slope = side('rear_sight_slope', [(166, -3), (171.5, -3), (167.5, 3.6), (166, 3.6)], 12, None)
wr.boolean(rear_sight, slope, 'DIFFERENCE')
wr.bevel(rear_sight, 0.0003, 2, 30)
slide_parts.append(rear_sight)
# The outline bars are 0.9 mm, a touch bolder than factory paint so the sight
# picture still reads at game resolution.
u_white = section('rear_sight_u', square_notch(NOTCH_HW + 0.9, NOTCH_BOT + 0.9, NOTCH_TOP, 0.3), 176.15, 176.3, M['white'])
wr.boolean(u_white, section('u_inner', square_notch(NOTCH_HW, NOTCH_BOT, NOTCH_TOP - 2.0), 175, 177, None), 'DIFFERENCE')
slide_parts.append(u_white)
# Front sight: polymer post with white dot facing the shooter.
fs = section('front_sight', [(-1.65, SLIDE_TOP + 0.6), (1.65, SLIDE_TOP + 0.6), (1.5, 1.4), (1.1, 1.0), (-1.1, 1.0), (-1.5, 1.4)], 9.3, 13.0, M['sight'])
fs_slope = side('fs_slope', [(7.0, 6), (7.0, -2), (11.2, -2), (9.0, 4.6)], 5, None)
wr.boolean(fs, fs_slope, 'DIFFERENCE')
wr.bevel(fs, 0.00025, 2, 30)
slide_parts.append(fs)
slide_parts.append(wr.cylinder('front_dot', P(12.95, 2.25), P(13.1, 2.25), 0.0009, M['white'], 18))
# Extractor plate and loaded-chamber bump behind the port (right side).
# Same nitrided finish as the slide, so it reads as a flush plate in its seam.
ext = side('extractor', EXT, 0.3, M['slide'], z=-(SLIDE_HALF - 0.25))
wr.bevel(ext, 0.00012, 1, 30)
slide_parts.append(ext)
# Loaded-chamber indicator: the extractor's front lug, a wedge that stands
# about 0.6 mm proud at the port edge and ramps back to flush.
lci = top('extractor_lug', [(117.6, -(SLIDE_HALF - 0.1)), (117.6, -(SLIDE_HALF + 0.45)), (118.6, -(SLIDE_HALF + 0.6)), (122.6, -(SLIDE_HALF + 0.02)), (122.6, -(SLIDE_HALF - 0.1))], 10.6, 13.2, M['slide'])
wr.bevel(lci, 0.0001, 1, 30)
slide_parts.append(lci)
# Laser markings: the factory spots (left: maker box, model, origin, calibre;
# right: serial under the port and on the barrel hood), in-game names only.
# Laser marking on nitrided steel is a matte grey discolouration with no
# depth, so it is a flat film on the face.
mark = wr.mat('A9 laser marking', (0.06, 0.062, 0.064), 0.2, 0.7)
LZ = SLIDE_HALF


def mark_left(body, x, y, size, align='CENTER'):
    return wr.text_flat('mark', body, P(x, y, LZ), size / 1000, mark, normal=(0, 0, 1), up=(0, 1, 0), lift=0.00003, align=align, resolution=3)


def mark_right(body, x, y, size, z=-LZ, align='CENTER'):
    return wr.text_flat('mark', body, P(x, y, z), size / 1000, mark, normal=(0, 0, -1), up=(0, 1, 0), lift=0.00003, align=align, resolution=3)


box_w, box_h, st = 11.4, 4.9, 0.32
slide_parts.append(wr.quads('mark_box', [(-box_w / 2000, -box_h / 2000, box_w / 2000, (-box_h / 2 + st) / 1000), (-box_w / 2000, (box_h / 2 - st) / 1000, box_w / 2000, box_h / 2000),
                                         (-box_w / 2000, -box_h / 2000, (-box_w / 2 + st) / 1000, box_h / 2000), ((box_w / 2 - st) / 1000, -box_h / 2000, box_w / 2000, box_h / 2000)],
                            P(88.0, 15.6, LZ), (0, 0, 1), (0, 1, 0), mark))
slide_parts.append(mark_left('AKANE', 88.0, 15.7, 3.0))
slide_parts.append(mark_left('A9', 101.6, 15.2, 5.6))
slide_parts.append(mark_left('JAPAN', 115.6, 15.9, 2.9))
slide_parts.append(mark_left('9x19', 130.4, 15.9, 2.9))
slide_parts.append(mark_right('AKN0417', 96.0, 18.2, 2.5))
slide_obj = wr.join('Slide', slide_parts)

# --------------------------------------------------------------- barrel ----
barrel_parts = [wr.tube('barrel_tube', P(FRONT - 0.1, BORE_MM), P(80, BORE_MM), 0.0068, 0.0045, M['barrel'], 40)]
crown = wr.cylinder('bore_shadow', P(FRONT + 3.0, BORE_MM), P(FRONT + 6.0, BORE_MM), 0.00452, M['bore'], 32)
barrel_parts.append(crown)
hood = section('barrel_hood', wr.rounded_rect(0, 13.4, 16.6, 18.4, 1.2, 3), 78.0, 116.5, M['barrel'])
wr.bevel(hood, 0.0003, 2, 30)
barrel_parts.append(hood)
# Barrel serial on the hood's right face, read through the ejection port.
barrel_parts.append(mark_right('AKN0417', 97.5, 10.2, 2.3, z=-8.3))
barrel_parts.append(wr.cylinder('chamber_mouth', P(115.0, BORE_MM), P(116.6, BORE_MM), 0.0049, M['bore'], 24))
barrel_obj = wr.join('Barrel', barrel_parts)

# ---------------------------------------------------------------- frame ----
F_HALF = 11.9
frame_parts = []


def rot_rect(cx, cy, w, h, r, deg, seg=4):
    """Rounded rectangle w (across) x h (along), its h axis turned `deg` from
    the photo's down direction (positive = bottom toward the rear)."""
    t = math.radians(-deg)
    return [(cx + x * math.cos(t) - y * math.sin(t), cy + x * math.sin(t) + y * math.cos(t)) for x, y in wr.rounded_rect(0, 0, w, h, r, seg)]


def surf(o, x, y, s, start=40.0):
    """Godot z (mm) of the part's outer surface at photo (x, y) on side s."""
    from mathutils import Vector
    gx, gy, _ = P(x, y)
    hit, loc, _n, _i = o.ray_cast(Vector((gx, -s * start / 1000, gy)), Vector((0, s, 0)))
    return -loc.y * 1000 if hit else s * F_HALF


upper = [(4.0, 27.0), (186.0, 27.0), (188.0, 28.4), (188.0, 31.2), (185.5, 33.6), (183.0, 34.3), (180.0, 35.0), (177.0, 36.6), (174.0, 39.4), (171.0, 44.6), (169.6, 48.5), (160.0, 60.0), (118.0, 60.0), (113.0, 42.0), (64.0, 41.6), (6.4, 41.6), (4.9, 41.1), (4.2, 39.8)]
# Flat-bottomed dust cover: the accessory rail is cut into it below (side
# grooves and the single cross slot), as on the real moulded frame.
frame_upper = side('frame_upper', upper, F_HALF, M['frame'])
# FS frames: the dust-cover nose is bevelled in plan to match the slide nose.
R_FN = 3.2
fr = [(4.2 + R_FN - R_FN * math.cos(math.radians(a)), -(F_HALF - R_FN) - R_FN * math.sin(math.radians(a))) for a in range(0, 91, 15)]
fplan = fr + [(12.0, -F_HALF - 1), (200.0, -F_HALF - 1), (200.0, F_HALF + 1), (12.0, F_HALF + 1)] + [(x, -z) for x, z in reversed(fr)]
wr.boolean(frame_upper, top('frame_plan', fplan, 20, 70, None), 'INTERSECT')
# Trigger opening, cut before the moulding pass so its inner edges come out
# with the same moulded radius as the outside of the guard.
opening = [(75.0, 52.0)] + arc(80.0, 47.2, 5.0, 180, 270, 5)[1:] + [(106.0, 42.2), (110.5, 43.5), (113.5, 46.5), (116.0, 51.0), (117.2, 55.0), (116.6, 58.6), (114.2, 62.4), (111.6, 64.6), (108.0, 66.1), (80.0, 66.4), (76.5, 64.5), (75.0, 60.0)]
soft_cuts = [side('trigger_opening', opening, 20, None)]
for s in (1, -1):
    # The dust cover (rail section) is a step slimmer than the frame body; the
    # shoulder sits 55 mm behind the muzzle on both factory side photos.
    soft_cuts.append(top('dust_step', [(-5, s * (F_HALF - 0.6)), (54.6, s * (F_HALF - 0.6)), (55.9, s * (F_HALF + 0.05)), (55.9, s * (F_HALF + 3)), (-5, s * (F_HALF + 3))], 25.0, 43.0, None))
    # Frame rails: the top outer edge is chamfered back under the slide, so a
    # dark line separates slide and frame along the whole length.
    soft_cuts.append(section('frame_top_chamfer', [(s * (F_HALF - 0.8), 27.6), (s * (F_HALF - 0.8), 25.0), (s * (F_HALF + 3), 25.0), (s * (F_HALF + 3), 31.4)], 0.0, 190.0, None))
wr.boolean(frame_upper, soft_cuts, 'DIFFERENCE', solver='MANIFOLD')
frame_parts.append(frame_upper)
# Takedown pad: the raised, rounded-back shield around the takedown lever
# (86-101 mm behind the muzzle, 27-39 mm down; both factory side photos).
PAD = [(86.0, 27.4), (99.2, 27.4), (100.8, 29.6), (101.0, 33.4), (99.6, 37.2), (96.6, 39.3), (89.6, 39.3), (87.2, 38.2), (86.4, 36.4)]
frame_parts.append(side('takedown_pad', PAD, F_HALF + 0.6, M['frame']))
# Moulded shelf under the slide-stop tab that keeps a holster from tripping it.
SHELF = [(124.6, 33.4), (140.6, 33.4), (142.4, 34.4), (141.4, 36.0), (125.6, 36.0), (124.2, 34.9)]
frame_parts.append(side('stop_shelf', SHELF, F_HALF + 1.0, M['frame']))
# Squared Gen 5 trigger guard with the small hook at its lower front corner and
# the undercut that lets the middle finger ride high where it meets the strap.
guard = [(62.0, 40.0), (118.0, 40.0), (120.5, 60.0), (118.6, 63.4), (117.0, 65.8), (115.4, 67.6), (113.6, 68.9), (111.6, 69.9), (110.0, 70.6), (74.0, 70.5), (70.5, 70.3), (68.4, 69.9), (67.4, 68.6), (68.0, 67.2), (69.4, 66.0), (69.2, 47.0), (68.0, 45.2), (66.0, 43.3), (64.0, 42.2)]
tguard = side('trigger_guard', guard, 5.6, M['frame'])
# The guard bar narrows toward its bottom (about 10 mm across at the floor).
taper = [(5.7, 38.0), (5.7, 57.0), (5.55, 62.0), (5.3, 65.5), (4.95, 68.5), (4.5, 70.8), (4.2, 71.6)]
wr.boolean(tguard, section('guard_taper', [(-z, y) for z, y in reversed(taper)] + taper, 58.0, 125.0, None), 'INTERSECT')
wr.boolean(tguard, side('trigger_opening', opening, 20, None), 'DIFFERENCE', solver='MANIFOLD')
frame_parts.append(tguard)


def fstrap(y):
    if y < 60:
        return 110.0
    if y < 66:
        return 110.0 + (y - 60) / 6 * 6.5
    return 116.5 + (y - 66) * (30.5 / 65.0)


BACK = [(48.5, 169.6), (52, 171.0), (57, 172.4), (62.8, 174.0), (71.4, 177.0), (77.6, 180.0), (83.3, 183.0), (88.5, 186.0), (92.8, 189.0), (98.5, 192.0), (104.4, 195.0), (112.4, 198.0), (118.0, 199.1), (123.0, 199.0), (126.5, 198.0), (129.4, 196.0), (131.5, 193.4)]


def bstrap(y):
    for (y0, x0), (y1, x1) in zip(BACK, BACK[1:]):
        if y0 <= y <= y1:
            return x0 + (x1 - x0) * (y - y0) / (y1 - y0)
    return BACK[-1][1]


rings = []
levels = [48.5 + i * 2.75 for i in range(31)]
levels[-1] = 132.0
for y in levels:
    xf, xr = fstrap(y), bstrap(y)
    depth = xr - xf
    width = 29.6 + max(0.0, (y - 120) / 11.5) * 1.6  # Gen 5 flared magwell
    if y < 64.0:  # blend out of the frame body above the grip
        t = max(0.0, (y - 48.5) / 15.5)
        width = 2 * F_HALF + (29.6 - 2 * F_HALF) * (t * t * (3 - 2 * t))
    r = min(10.5, depth / 2 - 0.3, width / 2 - 0.3)
    pts = wr.rounded_rect((xf + xr) / 2, 0.0, depth, width, r, 5)
    rings.append([P(x, y, z) for x, z in pts])
grip = wr.loft('grip', rings, M['frame'])
wr.boolean(grip, side('trigger_opening', opening, 20, None), 'DIFFERENCE', solver='MANIFOLD')
frame_parts.append(grip)
frame = wr.join('Receiver', frame_parts)
wr.moulded(frame, voxel=0.00042, smooth_factor=0.55, smooth_iter=6, ratio=1.0)


def tex_inside(xm, ym, zm):
    """mm inside the textured grip field (negative outside): the side panels
    stop at the thumb-rest line, 118 mm behind the muzzle at the front and at
    the magwell lip below, and leave a smooth relief round the magazine catch."""
    if xm < 117.0 or ym > 132.0:
        return -1.0
    edge = 58.5 + (45.6 - 58.5) * (min(max(xm, 126), 169) - 126) / 43.0 + 2.0
    d = min((ym - edge) * 0.958, xm - 118.0, 131.0 - ym)
    if zm > 10.0:
        d = min(d, (math.sqrt(((xm - 131.0) / 10.0) ** 2 + ((ym - 60.0) / 8.2) ** 2) - 1.0) * 8.2)
    if zm < -10.0:
        d = min(d, (math.sqrt(((xm - 131.0) / 9.0) ** 2 + ((ym - 60.0) / 7.6) ** 2) - 1.0) * 7.6)
    # Backstrap: its own field, about 17 mm wide, with smooth bands down both
    # rear corners between it and the side panels (factory rear photo).
    # It stops above the lanyard hole.
    d = min(d, max(min(8.6 - abs(zm), 116.0 - ym), bstrap(ym) - 7.0 - xm))
    # Smooth moulded name panels inside the texture (left: the small maker box
    # low on the grip; right: the longer origin panel), from the side photos.
    for (cx, cy, hw, hh, rr), sgn in (((174.0, 104.0, 5.0, 3.6, 1.2), 1), ((171.0, 108.5, 12.5, 4.6, 1.6), -1)):
        if sgn * zm > 10.0:
            qx, qy = abs(xm - cx) - (hw - rr), abs(ym - cy) - (hh - rr)
            outside = math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - rr
            d = min(d, outside)
    return d


def smooth01(e0, e1, v):
    t = min(max((v - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3 - 2 * t)


# Shaped on the dense moulding, before it is decimated:
#  - the thumb-rest scallop above the grip, behind the slide stop (a smooth
#    0.8 mm dish, darker in the factory side photos), and
#  - the textured field sits 0.18 mm below the smooth frame, so it ends at a
#    real moulded step instead of a change of shader.
frame.data.update()
for v in frame.data.vertices:
    c, n = v.co, v.normal
    xm, ym, zm = (c.x - X0) * 1000, BORE_MM - (c.z - BORE_Y) * 1000, -c.y * 1000
    nz = -n.y
    off = 0.0
    if abs(zm) > 8.0 and abs(nz) > 0.35:
        r2 = ((xm - 157.0) / 11.0) ** 2 + ((ym - 46.5) / 7.0) ** 2
        if r2 < 1.0:
            # Over the magazine well the frame wall is too thin to carve
            # (the well's rear wall runs up the grip at the 22-degree rake),
            # so the scallop fades out in front of it.
            well_rear = 181.8 - 0.4045 * (126.0 - ym)
            safe = smooth01(0.6, 2.4, xm - well_rear)
            c.y -= -math.copysign(0.8 * safe * (1.0 - r2) ** 2, zm) / 1000  # toward the centre plane
    d = tex_inside(xm, ym, zm)
    if d > -0.1:
        v.co = v.co - n * (0.18 * smooth01(-0.1, 0.5, d) / 1000)
dec = frame.modifiers.new('decimate', 'DECIMATE')
dec.ratio = 0.30
dec.use_collapse_triangulate = True
wr._apply_mod(frame, dec)

fcuts = []
TRIG_PIN = (104.8, 36.8)  # measured on the left factory photo
# Magazine well, along the 22-degree magazine axis.
ang = math.radians(22.0)
ax = (-math.sin(ang), -math.cos(ang))  # photo frame: up the grip


def mag_ring(t, depth, width, rr=3.0, cx=166.4, cy=132.2):
    # t = mm up the magazine axis from the base-plate top.
    ox, oy = cx + ax[0] * t, cy + ax[1] * t
    pts = wr.rounded_rect(0, 0, depth, width, rr, 3)
    # Section plane is perpendicular to the axis: local u along the grip
    # front-back direction (perpendicular to axis in the side plane).
    ux, uy = math.cos(ang), -math.sin(ang)
    return [P(ox + ux * u, oy + uy * u, z) for u, z in pts]


fcuts.append(wr.loft('magwell', [mag_ring(-4, 34.4, 24.6, 3.4), mag_ring(12, 33.2, 23.4, 3.2), mag_ring(96, 33.2, 23.4, 3.2)], None))
# No half-moon cutout: the FS (front-serration) Gen 5 frames dropped it.
# Takedown lever: a narrow steel tab leaning about 15 degrees (bottom to the
# rear) in a slot through the pad.
LEVER = dict(cx=93.5, cy=33.2, w=3.0, h=10.0, deg=15.0)
STOP = [(125.6, 27.4), (135.4, 27.4), (135.6, 30.4), (134.2, 32.6), (126.4, 32.6), (125.4, 31.2)]
STOP_WIN = [(125.0, 26.5), (136.0, 26.5), (136.2, 30.6), (134.6, 33.4), (126.1, 33.4), (124.8, 31.5)]
pad_z = {s: surf(frame, 93.5, 33.2, s) for s in (1, -1)}
pin_z = {s: surf(frame, TRIG_PIN[0], TRIG_PIN[1], s) for s in (1, -1)}
rpin_z = {s: surf(frame, 166.0, 52.8, s) for s in (1, -1)}
catch_z = {s: surf(frame, 131.0, 60.0, s) for s in (1, -1)}
print('A9 surfaces pad', pad_z, 'pin', pin_z, 'rear pin', rpin_z, 'catch', catch_z)
for s in (1, -1):
    fcuts.append(side('lever_slot', rot_rect(LEVER['cx'], LEVER['cy'], LEVER['w'] + 0.7, LEVER['h'] + 0.7, 1.2, LEVER['deg']), 1.3, None, z=pad_z[s]))
    fcuts.append(side('stop_window', STOP_WIN, 0.8, None, z=s * F_HALF))
    # Pins sit in chamfered holes, so each shows a thin bright ring of moulding.
    for (px, py), zz in ((TRIG_PIN, pin_z[s]), ((166.0, 52.8), rpin_z[s])):
        fcuts.append(wr.revolve('pin_sink', P(px, py, zz), (0, 0, s), [(-0.0012, 0.00145), (-0.00045, 0.00145), (0.0, 0.0022), (0.0010, 0.0022)], None, 28))
# Right side: the far end of the reversible magazine catch shows as a square
# outline in the frame (factory right-side photo).
fcuts.append(side('catch_ring', rot_rect(131.0, 60.0, 12.6, 10.2, 2.0, 22.0), 0.6, None, z=catch_z[-1]))
# Lanyard hole low on the backstrap (factory rear photo).
fcuts.append(wr.cylinder('lanyard_hole', P(193.5, 119.0), P(203.0, 119.0), 0.0016, None, 24))
# Gen 5 rail: grooves moulded into both sides of the dust cover (flat top
# face, 45-degree lip below) and its single cross slot cut up from below.
for s in (1, -1):
    g = [(10.0, 38.3), (14.0, 38.3), (14.0, 40.9), (12.0, 40.9), (10.0, 39.3)]
    fcuts.append(section('rail_groove', [(s * z, y) for z, y in g], 0.0, 49.5, None))
fcuts.append(side('rail_slot', [(20.4, 39.0), (23.9, 39.0), (23.9, 44.0), (20.4, 44.0)], 14, None))
wr.boolean(frame, fcuts, 'DIFFERENCE', solver='MANIFOLD')
# The catch ring leaves the catch end itself standing inside it: refill it.
catch_end = side('catch_end', rot_rect(131.0, 60.0, 11.9, 9.5, 1.7, 22.0), 0.38, None, z=catch_z[-1] + 0.45)
wr.boolean(frame, catch_end, 'UNION', solver='MANIFOLD')
wr.clean_slots(frame, M['frame'])
# The decimated moulding has long triangles; without a split at the crisp
# cut edges the pin chamfers and slots smear their slope across the flat
# frame side as a dark wedge of shading.
wr.smooth(frame, 35)
# Textured grip: Gen 5 texture on both sides, front strap and backstrap,
# bounded above by the thumb-rest line.


def textured(x, y, z):
    # The same field as the moulded step above: faces on the step's floor.
    return tex_inside((x - X0) * 1000, BORE_MM - (y - BORE_Y) * 1000, z * 1000) > 0.2


wr.assign_faces(frame, M['grip'], textured)
frame_parts = [frame]
for s in (1, -1):
    # Takedown lever with five pull grooves across its face.
    lever = side('takedown_lever', rot_rect(LEVER['cx'], LEVER['cy'], LEVER['w'], LEVER['h'], 1.1, LEVER['deg']), 0.55, M['small'], z=pad_z[s] - s * 0.25)
    t = math.radians(LEVER['deg'])
    lever_cuts = []
    for k in (-3.0, -1.5, 0.0, 1.5, 3.0):
        gx, gy = LEVER['cx'] + k * math.sin(t), LEVER['cy'] + k * math.cos(t)
        lever_cuts.append(side('lever_groove', rot_rect(gx, gy, LEVER['w'] + 2.0, 0.6, 0.05, LEVER['deg'], 1), 0.3, None, z=pad_z[s] + s * 0.32))
    wr.boolean(lever, lever_cuts, 'DIFFERENCE')
    wr.clean_slots(lever, M['small'])
    wr.bevel(lever, 0.00012, 1, 30)
    frame_parts.append(lever)
    # Ambidextrous slide stop: the tab in its frame window, with a raised,
    # serrated thumb pad at the rear (the stop lever itself is inside the frame).
    stop = side('slide_stop', STOP, 0.9, M['small'], z=s * (F_HALF + 0.45))
    wr.bevel(stop, 0.0003, 2, 30)
    frame_parts.append(stop)
    pad = side('slide_stop_pad', [(x, y) for x, y in wr.rounded_rect(132.6, 30.0, 5.6, 4.6, 1.6, 4)], 0.45, M['small'], z=s * (F_HALF + 1.6))
    wr.boolean(pad, [side('stop_ridge', [(gx - 0.2, 26.0), (gx + 0.2, 26.0), (gx + 0.2, 34.0), (gx - 0.2, 34.0)], 0.5, None, z=s * (F_HALF + 2.3)) for gx in (130.9, 132.1, 133.3, 134.5)], 'DIFFERENCE')
    wr.clean_slots(pad, M['small'])
    wr.bevel(pad, 0.0002, 2, 30)
    frame_parts.append(pad)
    # Trigger pin and trigger-housing pin: blackened steel, slightly domed ends
    # just below the surface of their chamfered holes.
    for (px, py), zz in ((TRIG_PIN, pin_z[s]), ((166.0, 52.8), rpin_z[s])):
        frame_parts.append(wr.revolve('pin', P(px, py, zz), (0, 0, s), [(-0.0016, 0.00142), (-0.00022, 0.00142), (-0.00013, 0.00128), (-0.00007, 0.0009), (-0.00005, 0.0)], M['small'], 24))
# Magazine catch (left side): polymer button with ridges running along the
# grip axis, set at the grip's 22-degree rake (factory left photo).
CATCH = rot_rect(131.0, 60.0, 12.0, 9.6, 1.8, 22.0)
cz = catch_z[1]
catch = side('mag_catch', CATCH, 1.2, M['frame'], z=cz + 0.2)
t = math.radians(22.0)
ridges = []
for u in (-4.2, -2.8, -1.4, 0.0, 1.4, 2.8, 4.2):
    gx, gy = 131.0 + u * math.cos(t), 60.0 - u * math.sin(t)
    ridges.append(side('catch_ridge', rot_rect(gx, gy, 0.5, 14.0, 0.05, 22.0, 1), 0.5, None, z=cz + 1.4 + 0.15))
wr.boolean(catch, ridges, 'DIFFERENCE')
wr.clean_slots(catch, M['frame'])
wr.bevel(catch, 0.00015, 2, 30)
frame_parts.append(catch)


def moulded_text(body, x, y, size, s, rise=0.16):
    """Raised moulded lettering standing `rise` mm off the frame surface."""
    zs = surf(frame, x, y, s)
    bpy.ops.object.text_add()
    o = bpy.context.object
    o.data.body = body
    o.data.size = size / 1000
    o.data.extrude = rise / 1000
    o.data.resolution_u = 3
    o.data.align_x = 'CENTER'
    o.data.align_y = 'CENTER'
    o.data.space_character = 1.08
    o.rotation_euler = (math.pi / 2, 0, 0) if s > 0 else (math.pi / 2, 0, math.pi)
    o.location = wr.cv(P(x, y, zs))
    bpy.ops.object.convert(target='MESH')
    o = bpy.context.object
    wr.apply(o)
    o.data.materials.clear()
    o.data.materials.append(M['frame'])
    wr.flat(o)
    return o


frame_parts.append(moulded_text('AKANE', 174.0, 104.0, 2.5, 1))
frame_parts.append(moulded_text('MADE IN JAPAN', 171.0, 108.5, 2.3, -1))
# Captive recoil-spring guide rod end, seen in the lower muzzle opening.
frame_parts.append(wr.cylinder('guide_rod', P(3.4, 23.0), P(40.0, 23.0), 0.0021, M['small'], 24))
frame_parts.append(wr.cylinder('guide_rod_cap', P(3.2, 23.0), P(4.4, 23.0), 0.0029, M['small'], 24))
frame_parts.append(wr.box('serial_plate', P(57.0, 41.58, 0), (0.0115, 0.0002, 0.0072), M['bright']))
frame_obj = wr.join('Receiver', frame_parts)

# -------------------------------------------------------------- trigger ----
tf = [(101.2, 43.0), (100.6, 48.0), (99.4, 52.6), (97.4, 56.0), (95.2, 59.2), (93.8, 62.2)]
tr = [(108.6, 43.0), (108.2, 52.0), (106.4, 57.6), (103.6, 61.2), (100.4, 63.4), (97.2, 65.0)]
SHOE = [(101.6, 40.0)] + tf + arc(95.4, 63.2, 1.8, 160, 75, 4) + list(reversed(tr)) + [(109.0, 40.0)]
shoe = side('trigger_shoe', SHOE, 3.8, M['frame'])
# Real Glock shoe: the finger face is crowned across its width and every edge
# is a soft moulded radius, not a 6.6 mm flat-sided plate.
shape(shoe, P, SHOE, 3.3, r=1.7, crown=0.45, step=0.6, margin=0.3)
wr.boolean(shoe, side('safety_slot', [(x - 1.2, y) for x, y in tf[1:-1]] + [(x + 1.6, y) for x, y in reversed(tf[1:-1])], 1.25, None), 'DIFFERENCE')
wr.bevel(shoe, 0.0004, 2, 30)
# Glock trigger shoe and safety blade are black polymer, not steel.
# Trigger safety ('Safe Action'): the hinged blade in the middle of the face.
# At rest it stands ~1.3 mm proud of the shoe, so the trigger can't move until
# the finger presses it flush. Rounded nose, slight taper toward the tip.
BLADE = [(x - 1.3 - 0.25 * i / 3.0, y) for i, (x, y) in enumerate(tf[1:-1])] + [(x + 1.8, y) for x, y in reversed(tf[1:-1])]
blade = side('trigger_safety', BLADE, 1.25, M['frame'])
shape(blade, P, BLADE, 1.1, r=0.9, crown=0.15, step=0.5, margin=0.2)
wr.bevel(blade, 0.0002, 2, 30)
trigger_obj = wr.join('Trigger', [shoe, blade])

# ------------------------------------------------------------- magazine ----
mag_parts = [wr.loft('mag_body', [mag_ring(0, 31.6, 22.4, 2.6), mag_ring(78, 31.6, 22.4, 2.6), mag_ring(92, 30.4, 19.6, 2.6), mag_ring(99, 29.0, 14.6, 2.4)], M['mag'])]
for i, t in enumerate((20, 33, 46, 59, 72)):
    # Rear witness holes along the spine.
    cx, cy = 166.4 + ax[0] * t + math.cos(ang) * 15.9, 132.2 + ax[1] * t - math.sin(ang) * 15.9
    hole = wr.cylinder('witness', P(cx - math.cos(ang) * 2, cy + math.sin(ang) * 2), P(cx + math.cos(ang) * 1, cy - math.sin(ang) * 1), 0.0016, M['bore'], 16)
    mag_parts.append(hole)
# Gen 5 floor plate with its forward pull lip.
base = [(147.0, 133.0), (147.8, 132.0), (186.4, 132.0), (187.4, 133.4), (187.0, 139.6), (185.6, 140.8), (146.0, 140.8), (143.6, 140.0), (142.8, 138.6), (143.2, 137.0), (144.6, 135.6), (146.2, 134.6)]
bp = side('base_plate', base, 13.4, M['mag'])
wr.bevel(bp, 0.0009, 3, 30)
# The floor plate's release hole: a punch pushes the insert through it to
# slide the plate off. The insert's face shows a little way up the hole.
wr.boolean(bp, wr.cylinder('release_hole', P(171.0, 138.6), P(171.0, 142.0), 0.0013, None, 24), 'DIFFERENCE', solver='MANIFOLD')
wr.clean_slots(bp, M['mag'])
# The cut leaves the bevel's custom normals torn across the floor: reshade.
bpy.ops.object.select_all(action='DESELECT')
bp.select_set(True)
bpy.context.view_layer.objects.active = bp
bpy.ops.mesh.customdata_custom_splitnormals_clear()
wr.smooth(bp, 30)
mag_parts.append(bp)
mag_parts.append(wr.cylinder('plate_insert', P(171.0, 138.7), P(171.0, 139.2), 0.00128, M['mag'], 24))
top_t = 99.0
tx, ty = 166.4 + ax[0] * top_t, 132.2 + ax[1] * top_t
mag_parts.append(wr.cylinder('top_case', P(tx + 9.0, ty - 3.0, -2.6), P(tx - 10.4, ty - 3.0, -2.6), 0.00495, M['brass'], 24))
mag_parts.append(wr.cylinder('top_bullet', P(tx - 10.4, ty - 3.0, -2.6), P(tx - 17.0, ty - 3.0, -2.6), 0.00451, M['copper'], 24, radius_b=0.0022))
mag_parts.append(wr.loft('follower_edge', [mag_ring(97.6, 27.0, 12.6, 2.0), mag_ring(98.6, 27.0, 12.6, 2.0)], M['follower']))
mag_obj = wr.join('Magazine', mag_parts)

objs = [slide_obj, barrel_obj, frame_obj, trigger_obj, mag_obj]
for o in objs:
    bpy.context.view_layer.objects.active = o
print('A9 verts', {o.name: len(o.data.vertices) for o in objs}, 'total', wr.stats(objs))
print('A9 tris', {o.name: wr.tri_count([o]) for o in objs}, 'total', wr.tri_count(objs))
print('A9 bounds mm', [[round(v * 1000, 1) for v in b] for b in wr.godot_bounds(objs)])
# Baked wear (tools/weapon_real/akane_wear.py): every mark is placed by the use
# that makes it (holster, hands, magazines, the barrel cycling, the gas), not
# by noise. Two textures per part: <Part>_masks.png and <Part>_use.png.
if '--no-bake' not in sys.argv:
    import akane_wear
    akane_wear.bake_raw(objs, {'Slide': 2048, 'Receiver': 2048, 'Barrel': 1024, 'Trigger': 512, 'Magazine': 1024}, akane_wear.DEFAULT_CACHE)
    akane_wear.compose(akane_wear.DEFAULT_CACHE, REPO / 'assets/weapons/akane/baked')
electronics = build_electronics(P)
electronics.parent = slide_obj
if '--blend' in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=str(REPO / 'tools/weapon_real/akane_glock17.blend'))
wr.export(OUT, objs)
print('EXPORTED', OUT)
