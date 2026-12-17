"""RAIDEN / R-56 rebuilt as its real counterpart: Colt M4A1, SOPMOD Block II
(DD RIS II 12.25, B5 SOPMOD stock, PMAG, KAC flip-up sights), 5.56x45.

blender --background --python tools/weapon_real/raiden_m4a1.py
The side outline is traced from "M4A1 SOPMOD Block II.jpg" (Wikimedia Commons,
7607 px, right side; refs/m4a1_blockii_right.json) at 7.18 px/mm measured from
the 10.0 mm rail slot pitch. The photo's optic, laser, foregrip and suppressor
are replaced by the bare rails and an A2 birdcage. Right-side features
(forward assist, deflector, port, mag release, pins) are placed from the photo;
left-side controls follow AR-15 drawings. Frame: d = mm behind the muzzle,
y = mm above the bore, z = mm to the left.
"""
import sys, math, json
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
import wr
from trace import clean, lathe, grip_loft, clip_convex

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / 'assets/weapons/raiden_r56/raiden_r56_geometry.glb'
REF = json.load(open(REPO / 'tools/weapon_real/refs/m4a1_blockii_right.json'))
S, BYPX = REF['scale_px_per_mm'], REF['bore_y']
CROWN_X = 6010.0
MUZZLE_X = CROWN_X + 44.0 * S  # A2 birdcage stands 44 mm proud of the crown
XM, BY = -0.4585, 0.0568


def N(x, y=0.0):
    return ((MUZZLE_X - x) / S, (BYPX - y) / S)


def D(x):
    return (MUZZLE_X - x) / S


def H(y):
    return (BYPX - y) / S


def P(d, y, z=0.0):
    return (XM + d / 1000.0, BY + y / 1000.0, z / 1000.0)


OUTLINE = [N(x, y) for x, y in REF['outline']]


def side(name, pts, half, m, z=0.0):
    return wr.extrude_xy(name, [P(d, y)[:2] for d, y in clean(pts)], (z - half) / 1000, (z + half) / 1000, m)


def nside(name, native, half, m, z=0.0):
    return side(name, [N(x, y) for x, y in native], half, m, z)


def sec(name, pts_zy, d0, d1, m=None):
    return wr.extrude_zy(name, [(z / 1000, BY + y / 1000) for z, y in pts_zy], P(d0, 0)[0], P(d1, 0)[0], m)


def plan(name, pts_dz, y0, y1, m=None):
    return wr.extrude_xz(name, [(P(d, 0)[0], z / 1000) for d, z in pts_dz], BY + y0 / 1000, BY + y1 / 1000, m)


def cyl(name, d0, d1, r, m, y=0.0, z=0.0, seg=32, r1=None):
    return wr.cylinder(name, P(d0, y, z), P(d1, y, z), r / 1000, m, seg, None if r1 is None else r1 / 1000)


def cyl_z(name, d, y, z0, z1, r, m, seg=24):
    return wr.cylinder(name, P(d, y, z0), P(d, y, z1), r / 1000, m, seg)


def part(name, half, m, native_region):
    o = side(name, OUTLINE, half, m)
    wr.boolean(o, nside('clip', native_region, 90, None), 'INTERSECT')
    return o


def rail_section(top, half_w=10.6, depth=9.5):
    t = top
    return [(-half_w + 1.1, t - depth), (half_w - 1.1, t - depth), (half_w - 1.1, t - 5.6), (half_w, t - 4.5), (half_w, t - 2.4), (half_w - 1.4, t), (-half_w + 1.4, t), (-half_w, t - 2.4), (-half_w, t - 4.5), (-half_w + 1.1, t - 5.6)]


def rail(name, d0, d1, top, m, first=None):
    o = sec(name, rail_section(top), d0, d1, m)
    cuts = []
    c = (d0 + 3.5) if first is None else first
    while c + 5.2 < d1 - 2.5:
        cuts.append(sec('slot', [(-12, top - 3.0), (12, top - 3.0), (12, top + 2), (-12, top + 2)], c, c + 5.23))
        c += 10.0
    if cuts:
        wr.boolean(o, cuts, 'DIFFERENCE')
    wr.bevel(o, 0.0002, 1, 30)
    return o


def renormal(o, angle=35.0):
    """After booleans into a bevelled part: drop the interpolated custom normals
    (they streak across the new long triangles) and re-shade by angle so flat
    machined faces stay dead flat and only the bevels turn."""
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    try:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    except Exception:
        pass
    wr.smooth(o, angle)
    n = o.modifiers.new('weighted', 'WEIGHTED_NORMAL')
    n.mode = 'FACE_AREA'
    n.weight = 100
    n.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=n.name)
    return o


def rot_x(o, deg, axis_y):
    import mathutils
    pivot = wr.cv(P(0, axis_y))
    o.matrix_world = mathutils.Matrix.Translation(pivot) @ mathutils.Matrix.Rotation(math.radians(deg), 4, 'X') @ mathutils.Matrix.Translation(-pivot) @ o.matrix_world
    wr.apply(o)
    return o


wr.reset()
M = dict(
    anod=wr.mat('M4 hard anodized', (0.05, 0.05, 0.052), 0.35, 0.55),
    rail=wr.mat('M4 rail anodized', (0.05, 0.05, 0.052), 0.35, 0.5),
    cover=wr.mat('M4 rail cover', (0.30, 0.25, 0.17), 0.0, 0.62),
    steel=wr.mat('M4 phosphate steel', (0.05, 0.052, 0.05), 0.6, 0.6),
    bolt=wr.mat('M4 bolt carrier', (0.06, 0.06, 0.06), 0.8, 0.4),
    poly=wr.mat('M4 polymer', (0.04, 0.04, 0.042), 0.0, 0.6),
    grip=wr.mat('M4 grip checkering', (0.04, 0.04, 0.042), 0.0, 0.66),
    mag=wr.mat('M4 PMAG polymer', (0.04, 0.04, 0.042), 0.0, 0.62),
    brass=wr.mat('M4 brass', (0.72, 0.52, 0.24), 1.0, 0.3),
    mark=wr.mat('M4 engraving', (0.35, 0.35, 0.34), 0.5, 0.5),
    paint=wr.mat('M4 selector paint', (0.85, 0.85, 0.82), 0.0, 0.5),
    sight=wr.mat('M4 sight steel', (0.06, 0.06, 0.06), 0.7, 0.45),
    pad=wr.mat('M4 rubber pad', (0.03, 0.03, 0.03), 0.0, 0.88),
)
U_HALF, L_HALF, MW_HALF = 11.6, 11.0, 13.6
RAIL_TOP = H(685)
SEAM = H(REF['seam_y'])
body = []

# ---------------------------------------------------------------- upper ----
upper = part('upper', 14.0, M['anod'], [(2075, 700), (3548, 700), (3548, 1052), (2075, 1052)])
# Flat-top section: full width over the bolt carrier, then a rolled shoulder
# (not a single chamfer) up into the rail base.
_sh = [(11.6, 5.0), (11.45, 8.0), (11.05, 10.8), (10.45, 13.2), (9.7, 15.4), (9.0, 17.6), (8.6, 20.6)]
wr.boolean(upper, sec('up_section', [(-11.2, SEAM - 2), (11.2, SEAM - 2), (11.6, -8.0)] + _sh + [(-z, y) for z, y in reversed(_sh)] + [(-11.6, -8.0)], -10, 900), 'INTERSECT')
# Right side, from the photo. Forward assist: the housing is forged into the
# receiver and runs back along the bore, splayed out about 14 degrees, with the
# plunger facing the shooter; the brass deflector is the wedge between it and
# the port. Both are unioned into the upper before the edge bevel so they meet
# the receiver in one forged fillet, then the port is cut through.
import mathutils
FA_C = (502.0, 7.8, -13.4)   # rear face of the housing; the trace point (d 494) is the housing's middle


def fa_rot(o):
    piv = wr.cv(P(*FA_C))
    R = mathutils.Matrix.Rotation(math.radians(14.5), 4, 'Z') @ mathutils.Matrix.Rotation(math.radians(-4.0), 4, 'Y')
    o.matrix_world = mathutils.Matrix.Translation(piv) @ R @ mathutils.Matrix.Translation(-piv) @ o.matrix_world
    wr.apply(o)
    return o


fa_h = fa_rot(cyl('fa_housing', FA_C[0] - 20.0, FA_C[0], 8.6, M['anod'], y=FA_C[1], z=FA_C[2], seg=48))
defl = side('deflector', [(479.2, 13.0), (492.0, 13.0), (492.0, -6.5), (485.0, -6.5), (479.2, -1.0)], 12.0, M['anod'], z=-14.0)
wr.boolean(defl, plan('defl_wedge', [(478.6, -10.0), (492.5, -10.0), (492.5, -19.0), (486.0, -19.0)], -20, 30), 'INTERSECT')
wr.boolean(upper, [fa_h, defl], 'UNION')
wr.boolean(upper, nside('ejection_port', [(2878, 840), (3452, 840), (3452, 975), (2878, 975)], 6.0, None, z=-U_HALF), 'DIFFERENCE')
upper = wr.join('upper', [upper, cyl('upper_front_ring', D(3548), D(3460), 17.6, M['anod'], y=0.6, seg=48)])
wr.bevel(upper, 0.0005, 2, 30)
body.append(upper)
# Plunger: round mushroom button with a serrated rim and a domed face.
fa_b = cyl('forward_assist_knob', FA_C[0] - 1.0, FA_C[0] + 7.2, 7.4, M['steel'], y=FA_C[1], z=FA_C[2], seg=48)
fa_b = wr.join('forward_assist_knob', [fa_b, cyl('fa_dome', FA_C[0] + 7.2, FA_C[0] + 8.6, 7.4, M['steel'], y=FA_C[1], z=FA_C[2], seg=48, r1=5.2)])
_notch = []
for k in range(24):
    th = 2 * math.pi * k / 24
    c_, s_ = math.cos(th), math.sin(th)
    _notch.append(sec('fa_notch', [(FA_C[2] + c_ * r - s_ * t, FA_C[1] + s_ * r + c_ * t) for r, t in ((6.9, -0.42), (8.0, -0.42), (8.0, 0.42), (6.9, 0.42))], FA_C[0] + 0.8, FA_C[0] + 9.0))
wr.boolean(fa_b, _notch, 'DIFFERENCE')
renormal(fa_b, 40.0)
body.append(fa_rot(fa_b))
d_u0, d_u1 = D(3545), D(2080)
body.append(rail('upper_rail', d_u0, d_u1, RAIL_TOP, M['anod']))
for i in range(6):
    body.append(wr.text('rail_no', 'T%d' % (7 + 3 * i), P(d_u0 + 8.5 + 30.0 * i, RAIL_TOP - 3.4, 10.62), 0.0022, M['mark'], 1))
# Right side, from the photo: forward assist, brass deflector, open dust cover.
body.append(cyl('dust_cover_rod', D(3460), D(2870), 1.3, M['steel'], y=H(985), z=-11.8, seg=12))
# Dust cover, hanging open: a pressed steel door with a turned-in lower lip
# and the latch tab at its rear end.
_dc0, _dc1, _dcy0, _dcy1 = D(3452), D(2878), H(985) - 0.8, H(1070)
dc = side('dust_cover', [(_dc0, _dcy0), (_dc1, _dcy0), (_dc1, _dcy1), (_dc0, _dcy1)], 0.55, M['steel'], z=-13.0)
dc = wr.join('dust_cover', [dc, side('dc_lip', [(_dc0 + 1.0, _dcy1), (_dc1 - 1.0, _dcy1), (_dc1 - 1.0, _dcy1 + 1.1), (_dc0 + 1.0, _dcy1 + 1.1)], 0.55, M['steel'], z=-12.3),
                             side('dc_latch', [(_dc1 - 9.0, _dcy0 - 3.0), (_dc1 - 2.0, _dcy0 - 3.0), (_dc1 - 2.0, _dcy0 - 7.5), (_dc1 - 9.0, _dcy0 - 7.5)], 0.45, M['steel'], z=-13.9)])
wr.bevel(dc, 0.0002, 2, 30)
body.append(dc)
# A2 charging handle and latch.
ch_d0, ch_d1 = D(2120), D(1995)
# Mil-spec T-handle is about 39 mm across; the latch sits on the left only.
ch = plan('charging_handle_T', [(ch_d0, -19.5), (ch_d1 + 2, -19.5), (ch_d1, -16), (ch_d1, 16), (ch_d1 + 2, 19.5), (ch_d0, 19.5), (ch_d0 + 2, 14), (ch_d0 + 2, -14)], 13.5, 20.5, M['anod'])
# The wings thin toward their tips (a cast handle, not a plate).
wr.boolean(ch, sec('ch_taper', [(-20.5, 15.4), (-11.0, 13.5), (11.0, 13.5), (20.5, 15.4), (20.5, 19.4), (11.0, 20.5), (-11.0, 20.5), (-20.5, 19.4)], ch_d0 - 3, ch_d1 + 4), 'INTERSECT')
wr.bevel(ch, 0.0008, 2, 30)
body.append(ch)
latch = plan('charging_latch', [(ch_d0 + 4, 6.0), (ch_d1 + 4, 10.0), (ch_d1 + 4, 23.0), (ch_d0 - 3, 23.0)], 14.0, 20.0, M['anod'])
# Finger grooves across the latch's outer end.
wr.boolean(latch, [plan('latch_groove', [(ch_d0 - 5, zg - 0.32), (ch_d1 + 6, zg - 0.32), (ch_d1 + 6, zg + 0.32), (ch_d0 - 5, zg + 0.32)], 19.55, 21.0) for zg in (17.2, 18.8, 20.4, 22.0)], 'DIFFERENCE')
wr.bevel(latch, 0.0004, 2, 30)
body.append(latch)

# ---------------------------------------------------------------- lower ----
lower = part('lower', MW_HALF, M['anod'], [(2075, 1050), (3550, 1050), (3550, 1468), (2962, 1525), (2505, 1525), (2275, 1300), (2075, 1300)])
# Behind the magwell the receiver steps in to the fire-control body (the
# magwell's rear wall is the boss the bolt catch sits behind). The earlier cut
# hollowed the middle instead, so the whole lower stayed magwell-wide and the
# bolt catch and takedown pin head were buried.
wr.boolean(lower, [sec('low_section', [(s * L_HALF, 40), (s * 40, 40), (s * 40, -200), (s * L_HALF, -200)], D(2960) - 1, 900) for s in (1, -1)], 'DIFFERENCE')
lower_body = part('lower_body', L_HALF, M['anod'], [(2075, 1050), (2962, 1050), (2962, 1525), (2505, 1525), (2275, 1300), (2075, 1300)])
lower = wr.join('lower', [lower, lower_body])
GUARD = [(2583, 1376), (2591, 1348), (2618, 1311), (2662, 1287), (2742, 1285), (2860, 1289), (2892, 1303), (2917, 1326), (2929, 1346), (2935, 1368), (2935, 1398), (2929, 1420), (2919, 1446), (2897, 1478), (2848, 1489), (2648, 1489), (2611, 1458), (2599, 1438), (2583, 1406)]
# The trigger guard is a separate 10 mm bar pinned between the receiver's ears,
# not the full width of the lower.
guard_slim = [nside('guard_slim', [(2606, 1480), (2932, 1480), (2932, 1560), (2606, 1560)], 10.0, None, z=s * 15.0) for s in (1, -1)]
wr.boolean(lower, [nside('guard_hole', GUARD, 40, None), nside('magwell', [(2985, 1000), (3470, 1000), (3470, 1600), (2985, 1600)], 11.0, None)] + guard_slim, 'DIFFERENCE')
wr.bevel(lower, 0.0005, 2, 30)
body.append(lower)
# Flared lip around the bottom of the magwell (forged in on the real lower).
flare = part('magwell_flare', MW_HALF + 0.7, M['anod'], [(2966, 1524.6), (3446, 1478.0), (3446, 1452.0), (2966, 1498.6)])
wr.boolean(flare, nside('flare_hole', [(2985, 1000), (3470, 1000), (3470, 1600), (2985, 1600)], 11.0, None), 'DIFFERENCE')
wr.bevel(flare, 0.0005, 2, 30)
body.append(flare)
TRIG = [(2665, 1292), (2742, 1285), (2705, 1318), (2689, 1358), (2689, 1416), (2713, 1470), (2702, 1475), (2687, 1460), (2657, 1404), (2651, 1374), (2651, 1340)]
body.append(nside('trigger', TRIG, 2.6, M['steel']))
# Pins. Pivot (front) and takedown (rear) pins go in from the left: a 9.1 mm
# head with a rounded edge on the left, the plain 6.35 mm end flush in a
# chamfered hole on the right. Trigger and hammer pins are 3.9 mm and sit flush.
LOWER_CUTS = []
for xpin in (2303, 3500):
    dp, yp = D(xpin), H(1080)
    zs = MW_HALF if xpin == 3500 else L_HALF
    head = cyl_z('pin_head', dp, yp, zs - 0.3, zs + 1.35, 4.55, M['steel'], 40)
    wr.bevel(head, 0.0004, 2, 30)
    body.append(head)
    body.append(cyl_z('pin', dp, yp, -zs + 0.4, -zs - 0.12, 3.17, M['steel'], 32))
    LOWER_CUTS.append(wr.cylinder('pin_cs', P(dp, yp, -zs + 0.45), P(dp, yp, -zs - 0.05), 0.00317, None, 32, 0.0037))
for nm, xp, yp_ in (('trigger_pin', 2740, 1190), ('hammer_pin', 2560, 1140)):
    for s in (1, -1):
        body.append(cyl_z(nm, D(xp), H(yp_), s * (L_HALF - 0.3), s * (L_HALF + 0.22), 1.95, M['steel'], 20))
        LOWER_CUTS.append(wr.cylinder('pin_cs', P(D(xp), H(yp_), s * (L_HALF - 0.35)), P(D(xp), H(yp_), s * (L_HALF + 0.05)), 0.00195, None, 20, 0.0025))
# Magazine release: an 11 mm button with a checkered face, ringed by the
# forged fence that stops it being pressed by accident.
MR_D, MR_Y = D(2940) + 3.6, H(1200)   # just clear of the magwell's rear wall
mr = cyl_z('mag_release', MR_D, MR_Y, -L_HALF + 0.3, -L_HALF - 1.9, 5.3, M['steel'], 40)
wr.bevel(mr, 0.0004, 2, 30)
_grooves = []
for k in range(-3, 4):
    for ang in (45, -45):
        a = math.radians(ang)
        ca, sa = math.cos(a), math.sin(a)
        L = 6.0
        off = k * 1.45
        p0 = (MR_D - ca * L - sa * off, MR_Y - sa * L + ca * off)
        p1 = (MR_D + ca * L - sa * off, MR_Y + sa * L + ca * off)
        nx_, ny_ = -sa * 0.28, ca * 0.28
        _grooves.append(side('mr_groove', [(p0[0] + nx_, p0[1] + ny_), (p1[0] + nx_, p1[1] + ny_), (p1[0] - nx_, p1[1] - ny_), (p0[0] - nx_, p0[1] - ny_)], 0.3, None, z=-L_HALF - 1.9))
wr.boolean(mr, _grooves, 'DIFFERENCE')
body.append(mr)
fence = wr.tube('mag_fence', P(MR_D, MR_Y, -L_HALF + 0.5), P(MR_D, MR_Y, -L_HALF - 1.5), 0.0088, 0.0064, M['anod'], 48)
# open at the front where the finger comes in from the trigger guard side
wr.boolean(fence, side('fence_gap', [(MR_D - 12, MR_Y - 5.0), (MR_D - 2.0, MR_Y - 5.0), (MR_D - 2.0, MR_Y + 5.0), (MR_D - 12, MR_Y + 5.0)], 4, None, z=-L_HALF), 'DIFFERENCE')
wr.bevel(fence, 0.0004, 2, 30)
body.append(fence)
# Left side. Bolt catch: pivots behind the magwell's rear wall; serrated upper
# pad (press to release), lower paddle (lift to lock back).
BC = [(471.4, -24.2), (476.6, -23.6), (481.0, -24.4), (482.2, -27.0), (481.6, -32.2), (479.4, -34.6), (480.6, -37.2), (483.4, -39.6), (484.2, -42.0),
      (482.6, -43.6), (478.4, -43.4), (474.6, -41.4), (472.4, -37.6), (471.4, -33.0), (470.9, -28.0)]
bc = side('bolt_catch', BC, 1.35, M['steel'], z=L_HALF + 1.15)
wr.boolean(bc, [side('bc_serr', [(472.0, y0), (482.5, y0), (482.5, y0 + 0.55), (472.0, y0 + 0.55)], 0.4, None, z=L_HALF + 2.5) for y0 in (-31.6, -30.1, -28.6, -27.1, -25.6)], 'DIFFERENCE')
wr.bevel(bc, 0.0003, 2, 30)
body.append(bc)
# Its roll pin shows at the top of the boss, just ahead of the catch.
rp = cyl_z('pin', 469.2, -22.6, L_HALF + 1.2, L_HALF + 2.75, 1.2, M['steel'], 16)
body.append(rp)
# Selector: domed drum, a lever that thickens toward a scalloped thumb paddle
# (on SAFE it points back over the grip) and a pointer on the drum opposite.
sel_d, sel_y = N(2490, 1170)
sd = cyl_z('selector_drum', sel_d, sel_y, L_HALF - 0.3, L_HALF + 1.5, 5.4, M['steel'], 40)
wr.bevel(sd, 0.0004, 2, 30)
body.append(sd)
lever_pts = [(sel_d - 6.2, sel_y + 1.3), (sel_d - 8.4, sel_y), (sel_d - 6.2, sel_y - 1.3), (sel_d - 2.0, sel_y - 3.4), (sel_d + 4.0, sel_y - 3.0), (sel_d + 10.0, sel_y - 3.4),
             (sel_d + 14.0, sel_y - 4.2), (sel_d + 15.6, sel_y - 2.6), (sel_d + 15.0, sel_y), (sel_d + 15.6, sel_y + 2.6), (sel_d + 14.0, sel_y + 4.2), (sel_d + 10.0, sel_y + 3.4), (sel_d + 4.0, sel_y + 3.0), (sel_d - 2.0, sel_y + 3.4)]
sl = side('selector_lever', lever_pts, 1.1, M['steel'], z=L_HALF + 2.6)
wr.bevel(sl, 0.0004, 2, 30)
body.append(sl)
# Markings: engraved into the anodising, then the selector letters filled white.
ENGRAVE = []


def engrave(name, body_txt, d, y, z, size, side_=1, rotate=0.0, fill=None):
    t = wr.text(name + '_cut', body_txt, P(d, y, z), size, M['anod'], side_, depth=0.00016, rotate=rotate)
    ENGRAVE.append(t)
    if fill is not None:
        body.append(wr.text(name, body_txt, P(d, y, z - side_ * 0.1), size, fill, side_, depth=0.00002, rotate=rotate))


engrave('sel_safe', 'SAFE', sel_d - 12.5, sel_y + 6.5, L_HALF, 0.0024, 1, math.radians(-35), M['paint'])
engrave('sel_semi', 'SEMI', sel_d, sel_y + 11.5, L_HALF, 0.0024, 1, 0.0, M['paint'])
engrave('sel_auto', 'AUTO', sel_d + 12.5, sel_y + 6.5, L_HALF, 0.0024, 1, math.radians(35), M['paint'])
mk_d = D(3230)
engrave('mk_maker', 'RAIDEN ARMS', mk_d, SEAM - 6.5, MW_HALF, 0.0029)
engrave('mk_model', 'R-56 CARBINE', mk_d, SEAM - 30.0, MW_HALF, 0.0024)
engrave('mk_cal', 'CAL 5.56 MM', mk_d, SEAM - 34.5, MW_HALF, 0.0024)
engrave('mk_serial', 'RA 0417 26', mk_d, SEAM - 40.0, MW_HALF, 0.0022)
engrave('mk_prop', 'PROPERTY OF', mk_d, SEAM - 11.5, MW_HALF, 0.0018)
engrave('mk_prop2', 'SHINRAI CIVIL DEFENCE', mk_d, SEAM - 14.5, MW_HALF, 0.0018)
# Maker's mark: a lightning bolt in a ring, cut like the rest.
_lm_d, _lm_y = mk_d + 30.0, SEAM - 12.0
ring_o = cyl_z('logo_ring', _lm_d, _lm_y, MW_HALF - 0.16, MW_HALF + 0.3, 4.6, None, 40)
wr.boolean(ring_o, cyl_z('logo_in', _lm_d, _lm_y, MW_HALF - 0.5, MW_HALF + 0.5, 3.9, None, 40), 'DIFFERENCE')
ENGRAVE.append(ring_o)
ENGRAVE.append(side('logo_bolt', [(_lm_d + 1.0, _lm_y + 3.2), (_lm_d - 1.6, _lm_y - 0.2), (_lm_d + 0.2, _lm_y - 0.2), (_lm_d - 1.0, _lm_y - 3.2),
                                  (_lm_d + 1.8, _lm_y + 0.6), (_lm_d - 0.1, _lm_y + 0.6), (_lm_d + 1.0, _lm_y + 3.2)][:-1], 0.23, None, z=MW_HALF + 0.07))
wr.boolean(lower, LOWER_CUTS + ENGRAVE, 'DIFFERENCE')
wr.clean_slots(lower, M['anod'])
renormal(lower)
grip = part('grip', 16.5, M['poly'], [(2240, 1290), (2610, 1290), (2610, 1515), (2480, 1690), (2330, 2010), (1880, 2010), (1880, 1880), (2240, 1385)])
# A2 grip section: egg-shaped (slim front strap, full backstrap), 28 mm at the
# palm, drawing in toward the heel; built along the grip's own rake.
_gp = [clip_convex(OUTLINE, [N(x, y) for x, y in piece]) for piece in
       ([(2240, 1290), (2610, 1290), (2610, 1515), (2480, 1690), (2330, 2010), (2240, 2010)], [(2240, 1385), (2240, 2010), (1880, 2010), (1880, 1880)])]
wr.boolean(grip, grip_loft('grip_sec', P, _gp, 13.2, 14.3, 12.4), 'INTERSECT')
wr.moulded(grip, voxel=0.0006, smooth_factor=0.6, smooth_iter=8, ratio=0.2)   # finer, so the checker panel's edge follows the curvature cleanly
# Checkering only on the flat side panels: the front strap, finger swell,
# backstrap and the rolled edges between stay smooth as on an A2 grip, so the
# panel border follows the grip's own curvature instead of a cut line.
grip.data.materials.append(M['grip'])
_gi = len(grip.data.materials) - 1
for _p in grip.data.polygons:
    _c = grip.matrix_world @ _p.center
    _yy = (_c.z - BY) * 1000
    if abs(_p.normal.y) > 0.86 and -136.0 < _yy < -68.0:
        _p.material_index = _gi
body.append(grip)

# ------------------------------------------------ buffer tube and SOPMOD stock ----
TUBE_Y = H(924)
# Mil-spec carbine receiver extension: a 1.170 in tube with the keel along its
# underside that carries the stock's six position holes (two show ahead of
# the stock at full extension). The traced lathe had swelled where the photo's
# stock collar and shadow met the tube.
_tb = cyl('buffer_tube', D(2045), 712.0, 14.86, M['anod'], y=TUBE_Y, seg=64)
_kl = sec('buffer_keel', [(-4.0, TUBE_Y - 12.0), (4.0, TUBE_Y - 12.0), (4.0, TUBE_Y - 16.4), (2.6, TUBE_Y - 17.9), (-2.6, TUBE_Y - 17.9), (-4.0, TUBE_Y - 16.4)], 603.5, 712.0, M['anod'])
wr.boolean(_tb, _kl, 'UNION')
wr.boolean(_tb, [wr.cylinder('pos_hole', P(dh, TUBE_Y - 19.0), P(dh, TUBE_Y - 11.0), 0.0024, None, 24) for dh in (612.0, 631.0, 650.0, 669.0, 688.0, 707.0)], 'DIFFERENCE')
wr.bevel(_tb, 0.0003, 2, 30)
body.append(_tb)
castle = cyl('castle_nut', D(2075), D(2010), 17.0, M['steel'], y=TUBE_Y, seg=48)
notches = []
for k in range(3):
    th = math.radians(90 + 120 * k)
    c, sn = math.cos(th), math.sin(th)
    pts = [(c * r - sn * t, TUBE_Y + sn * r + c * t) for r, t in ((14.0, -2.4), (19.0, -2.4), (19.0, 2.4), (14.0, 2.4))]
    notches.append(sec('castle_notch', pts, D(2010) - 3.8, D(2010) + 1.0))
wr.boolean(castle, notches, 'DIFFERENCE')
wr.bevel(castle, 0.0003, 2, 30)
body.append(castle)
# End plate, staked into the castle nut: two punch marks beside the lower-left
# notch where the plate's rim was driven into it so the nut cannot back off.
ep = cyl('end_plate', D(2085), D(2070), 18.6, M['steel'], y=TUBE_Y - 1.0, seg=64)
_stk = []
for a in (321.0, 339.0):
    th = math.radians(a)
    _stk.append(cyl('stake_cut', D(2070) - 0.7, D(2070) + 1.0, 0.95, None, y=TUBE_Y + math.sin(th) * 17.7, z=math.cos(th) * 17.7, seg=16, r1=0.55))
wr.boolean(ep, _stk, 'DIFFERENCE')
wr.bevel(ep, 0.0002, 2, 30)
body.append(ep)
# SOPMOD stock, lofted from real cross-sections instead of a traced slab. The
# photo's underside carried pixel steps (lever shadow, sling hardware) that
# moulded into teeth; the side line is redrawn as the stock is made: a flat
# front face over the battery-tube caps, a rounded sweep under them into the
# lever housing, one straight underside to a rounded toe, and a rubber pad.
# Sections: top over the tube, the two battery tubes blended in with a moulded
# fillet, and a web below them that draws in toward the underside (cored and
# drafted like any thick moulding), widening again to meet the butt pad.
BUTT_D = D(320)              # 836.4: back of the pad
PAD_D = BUTT_D - 14.0        # pad joint
ST_D0 = D(1740)              # 638.7: front face
BAT_Y, BAT_Z, BAT_R = TUBE_Y - 21.0, 16.5, 11.0


def _lerp_pts(pts, x):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0) if x1 > x0 else 0.0
            return y0 + (y1 - y0) * t
    return pts[0][1] if x < pts[0][0] else pts[-1][1]


def _arc_pts(c, r, a0, a1, n):
    return [(c[0] + r * math.cos(math.radians(a0 + (a1 - a0) * k / n)), c[1] + r * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]


# Underside, front to back (d, y): front-face round, sweep under the battery
# caps, lever housing, fillet, straight underside, toe round.
_toe = _arc_pts((826.4, -104.5), 10.0, 270, 360, 8)
ST_BOT = ([(ST_D0, -19.0), (639.0, -30.0), (639.6, -35.0), (641.0, -38.2), (644.0, -41.6), (648.5, -45.2), (654.0, -48.6), (660.0, -51.2), (666.0, -52.6), (672.0, -53.6)]
          + [(712.0, -55.6), (718.0, -58.4)]
          + [(718.0 + t, -58.4 - t * 0.515) for t in (10.0, 30.0, 50.0, 70.0, 82.0)]
          + [(805.0, -103.6), (812.0, -107.8), (818.0, -111.0)] + [p for p in _toe if p[0] > 819.0])
# Top: cheek-weld line rising 1.4 mm to the heel, heel round into the pad.
_heel = _arc_pts((827.4, 5.6), 9.0, 90, 0, 8)
ST_TOP = [(ST_D0, 13.0), (640.2, 13.3), (700.0, 13.8), (780.0, 14.4)] + [(827.4 - 9.0 * 0.0, 14.6)] + [p for p in _heel[1:]]


def st_span(d):
    lo = _lerp_pts(ST_BOT, min(d, BUTT_D - 0.01))
    hi = _lerp_pts(ST_TOP, min(d, BUTT_D - 0.01))
    if d > 826.4:  # toe and heel arcs give the rear face its rounded ends
        lo = max(lo, -104.5 - math.sqrt(max(0.0, 100.0 - (d - 826.4) ** 2)))
    return lo, hi


def _smax(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return max(a, b) + h * h * k / 4.0


def st_half_raw(d, y):
    # Body around the buffer tube: 19.5 at the tube, 16.8 at the cheek line.
    if y >= TUBE_Y:
        body_h = 19.5 - (y - TUBE_Y) / (14.6 - TUBE_Y) * 2.7
    elif y >= -40.0:
        body_h = 19.5 - (TUBE_Y - y) / (TUBE_Y + 40.0) * 2.6
    else:
        rear = max(0.0, min(1.0, (d - 760.0) / (PAD_D - 760.0)))
        rear = rear * rear * (3 - 2 * rear)
        bottom = 13.2 + 5.6 * rear
        lo = st_span(d)[0]
        t = max(0.0, min(1.0, (-40.0 - y) / max(1.0, -40.0 - lo)))
        body_h = 16.9 + (bottom - 16.9) * t
    dy = y - BAT_Y
    if abs(dy) < BAT_R and d < PAD_D - 1.0:
        bat = BAT_Z + math.sqrt(BAT_R * BAT_R - dy * dy)
        # the tubes end in a rounded shoulder just before the pad
        fade = max(0.0, min(1.0, (PAD_D - 1.0 - d) / 3.0))
        bat = body_h + (bat - body_h) * math.sqrt(fade) if bat > body_h else bat
        return _smax(body_h, bat, 5.0)
    return body_h


def st_half(d, y, lo, hi):
    rt, rb = 5.0, 6.5
    h = st_half_raw(d, y)
    if y > hi - rt:
        h = min(h, st_half_raw(d, hi - rt) - rt + math.sqrt(max(0.0, rt * rt - (y - (hi - rt)) ** 2)))
    if y < lo + rb:
        h = min(h, st_half_raw(d, lo + rb) - rb + math.sqrt(max(0.0, rb * rb - (lo + rb - y) ** 2)))
    if d >= PAD_D:
        h += 0.6   # the rubber pad stands a little proud of the moulding
    # Rounded end edges: 2 mm at the front face, 3 mm round the back of the pad.
    if d < ST_D0 + 2.0:
        u = ST_D0 + 2.0 - d
        h -= 2.0 - math.sqrt(max(0.0, 4.0 - u * u))
    if d > BUTT_D - 3.0:
        u = d - (BUTT_D - 3.0)
        h -= 3.0 - math.sqrt(max(0.0, 9.0 - u * u))
    return max(h, 0.4)


def stock_loft():
    st = [ST_D0 + 0.02, ST_D0 + 0.3, ST_D0 + 0.7, ST_D0 + 1.2, ST_D0 + 1.7, ST_D0 + 2.0]
    d = ST_D0 + 3.0
    while d < BUTT_D - 3.0:
        st.append(d)
        d += 1.5 if d < 676 or d > 800 else 3.0
    st += [PAD_D - 0.3, PAD_D + 0.3]
    st += [BUTT_D - 3.0 + 3.0 * math.sin(math.pi / 2 * k / 6) for k in range(7)]
    st[-1] = BUTT_D - 0.02
    st = sorted(set(round(s, 3) for s in st))
    st = [s for i, s in enumerate(st) if i == 0 or s - st[i - 1] > 0.15]
    NA, NB = 22, 52
    rings = []
    for d in st:
        lo, hi = st_span(d)
        # Upper samples sit at the same heights on every station (the battery
        # tubes and their fillets run straight), only the web below stretches.
        ys_ = max(-40.0, lo + 1.0)
        ys = []
        for k in range(NA):
            t = k / NA
            ys.append(lo + (ys_ - lo) * (1 - math.cos(math.pi / 2 * t * 1.0)) ** 0.85 if t > 0 else lo)
        for k in range(NB + 1):
            t = k / NB
            g = t if t < 0.86 else 0.86 + 0.14 * math.sin(math.pi / 2 * (t - 0.86) / 0.14)
            ys.append(ys_ + (hi - ys_) * g)
        side_r = [P(d, y, -st_half(d, y, lo, hi)) for y in ys]
        side_l = [P(d, y, st_half(d, y, lo, hi)) for y in reversed(ys)]
        rings.append(side_r + side_l)
    o = wr.loft('stock', rings, M['poly'])
    for p in o.data.polygons:
        p.use_smooth = True
    return o


stock = stock_loft()
cut = [cyl('tube_bore', ST_D0 - 2, D(900), 14.9, None, y=TUBE_Y, seg=48)]
for hole in ('stock_slot', 'sling_slot'):
    cut.append(nside(hole, REF[hole], 60, None))
# Lever housing: the lock lever lies in a slot along the underside between two
# moulded cheeks.
cut.append(side('lever_slot', [(664.0, -44.0), (712.0, -44.0), (712.0, -70.0), (664.0, -70.0)], 4.4, None))
wr.boolean(stock, cut, 'DIFFERENCE')
wr.clean_slots(stock, M['poly'])
wr.assign_faces(stock, M['pad'], lambda x, y, z: (x - XM) * 1000 > PAD_D)
body.append(stock)
# Lock lever, pivoted at the front of the housing; the finger tab hangs below
# the underside at the back where the trace shows it.
lever = side('stock_lever', [(666.0, -45.0), (690.0, -45.0), (704.0, -47.5), (708.6, -51.5), (708.2, -58.0), (705.6, -63.0), (701.0, -65.2), (696.6, -64.2),
                             (694.6, -60.6), (692.0, -57.0), (686.0, -55.2), (670.0, -54.6), (666.4, -52.0), (665.2, -48.5)], 3.9, M['poly'])
wr.bevel(lever, 0.0005, 2, 30)
body.append(lever)
for s in (1, -1):
    hz = st_half(669.5, -49.0, *st_span(669.5))
    body.append(cyl_z('lever_pin', 669.5, -49.0, s * (hz - 0.6), s * (hz + 0.35), 1.7, M['steel'], 20))
# Battery-tube caps: screw caps with a coin slot, standing on the front face.
for s in (1, -1):
    capo = cyl('battery_cap', ST_D0 + 0.5, ST_D0 - 2.6, 9.2, M['poly'], y=BAT_Y, z=s * BAT_Z, seg=40)
    wr.boolean(capo, sec('cap_slot', [(s * BAT_Z - 6.5, BAT_Y - 0.8), (s * BAT_Z + 6.5, BAT_Y - 0.8), (s * BAT_Z + 6.5, BAT_Y + 0.8), (s * BAT_Z - 6.5, BAT_Y + 0.8)], ST_D0 - 3.4, ST_D0 - 1.8), 'DIFFERENCE')
    wr.bevel(capo, 0.0004, 2, 30)
    body.append(capo)
# QD sling sockets: steel cups set in a moulded boss on the battery tube.
for s in (1, -1):
    hz = st_half(734.0, -49.0, *st_span(734.0))
    boss = cyl_z('qd_socket', 734.0, -49.0, s * (hz - 2.0), s * (hz + 1.3), 6.6, M['steel'], 40)
    wr.boolean(boss, cyl_z('qd_hole', 734.0, -49.0, s * (hz - 1.0), s * (hz + 2.0), 4.75, None, 32), 'DIFFERENCE')
    wr.bevel(boss, 0.0004, 2, 30)
    body.append(boss)

# ------------------------------------------------------------- RIS II handguard ----
H_D0, H_D1 = D(5845), D(3545)
HB = H(1100)
HY = (RAIL_TOP + HB) / 2
HR = (RAIL_TOP - HB) / 2 - 3.5
hg_sec = [(23.0 * math.cos(2 * math.pi * (k + 0.5) / 16), HY + HR * math.sin(2 * math.pi * (k + 0.5) / 16)) for k in range(16)]
hg = sec('handguard_body', hg_sec, H_D0 + 3, H_D1 - 1, M['rail'])
wr.boolean(hg, cyl('hg_bore', H_D0 - 5, H_D1 + 5, 15.0, None, seg=32), 'DIFFERENCE')
# The RIS II has no vent holes: it is a two-piece clamshell (the lower rail
# half comes off for the M203) joined by six bolts, three a side, below the
# side rails. The split is a real part line through the wall.
SPLIT_Y = HY - 13.2
wr.boolean(hg, [sec('ris_split', [(s * 15.5, SPLIT_Y - 0.35), (s * 26.0, SPLIT_Y - 0.35), (s * 26.0, SPLIT_Y + 0.35), (s * 15.5, SPLIT_Y + 0.35)], H_D0 - 5, H_D1 + 5) for s in (1, -1)], 'DIFFERENCE')
wr.bevel(hg, 0.0005, 2, 30)
body.append(hg)
# Chamfer face at -45 deg between vertices (k=-1.5, -2.5) of the 16-gon.
a0, a1 = math.radians(-33.75), math.radians(-56.25)
fa = (23.0 * math.cos(a0), HY + HR * math.sin(a0))
fb = (23.0 * math.cos(a1), HY + HR * math.sin(a1))
fc = ((fa[0] + fb[0]) / 2, (fa[1] + fb[1]) / 2)
fn = (fa[1] - fb[1], fa[0] - fb[0])
fl = math.hypot(*fn)
fn = (fn[0] / fl, -fn[1] / fl)
for s in (1, -1):
    for dd in (H_D0 + 22.0, (H_D0 + H_D1) / 2 + 10.0, H_D1 - 22.0):
        cz, cy = s * fc[0], fc[1]
        nz, ny = s * fn[0], fn[1]
        head = wr.cylinder('ris_bolt', P(dd, cy - ny * 0.6, cz - nz * 0.6), P(dd, cy + ny * 1.7, cz + nz * 1.7), 0.0029, M['steel'], 24)
        wr.boolean(head, wr.cylinder('hex', P(dd, cy + ny * 0.6, cz + nz * 0.6), P(dd, cy + ny * 2.5, cz + nz * 2.5), 0.0013, None, 6), 'DIFFERENCE')
        body.append(head)
# Mk12-style low-profile gas block and gas tube, seen through the open front.
GB_D = 222.0
gb = cyl('gas_block', GB_D - 11, GB_D + 11, 12.6, M['steel'], y=1.6, seg=32)
wr.boolean(gb, sec('gb_flat', [(-20, 13.6), (20, 13.6), (20, 30), (-20, 30)], GB_D - 15, GB_D + 15), 'DIFFERENCE')
body.append(gb)
body.append(cyl('gas_tube', GB_D + 8, H_D1 + 6, 2.3, M['steel'], y=11.6, seg=14))
body.append(rail('rail_top', H_D0, H_D1, RAIL_TOP, M['rail'], first=H_D0 + 4.0))
for ang in (90, 180, 270):
    r = rail('rail_%d' % ang, H_D0 + 3, H_D1 - 3, RAIL_TOP, M['rail'], first=H_D0 + 7.0)
    rot_x(r, ang, HY)
    body.append(r)
for s in (1, -1):
    # Full-length moulded panel cover (no ladder slits: at game distance they
    # read as a barcode stripe), domed outward with rounded ends.
    dome = [(s * (24.5 + 5.0 * math.cos(math.pi * (k / 10 - 0.5))), HY + 8.5 * math.sin(math.pi * (k / 10 - 0.5))) for k in range(11)]
    cov = sec('rail_cover', [(s * 24.5, HY - 8.5)] + dome[1:-1] + [(s * 24.5, HY + 8.5)], H_D0 + 60, H_D0 + 170, M['cover'])
    wr.bevel(cov, 0.0012, 3, 30)
    body.append(cov)
body.append(cyl('barrel_nut', H_D1 - 2, H_D1 + 3, 17.4, M['anod'], y=0.6, seg=48))
# The handguard's top rail carries its own slot numbers (left face of the rail).
for i in range(10):
    body.append(wr.text('rail_no', '%d' % (1 + 3 * i), P(H_D0 + 9.0 + 30.0 * i, RAIL_TOP - 3.4, 10.62), 0.0022, M['mark'], 1))

# ------------------------------------------------------ barrel and A2 birdcage ----
# Muzzle end of the M4A1 barrel: 0.75 in (the traced lathe picked up the rail's
# front face here and made a 58 mm disc). Crown sits inside the birdcage.
body.append(cyl('barrel', 45.0, H_D0 + 6.0, 9.3, M['steel'], seg=40))
body.append(cyl('barrel_under_rail', H_D0, H_D1, 9.4, M['steel'], seg=36))
# A2 birdcage: 22 mm body, hollow expansion chamber open at the front, five
# through-slots over the top and sides (bottom closed so it does not kick up
# dust prone), solid rear with the bullet bore, chamfered shoulder.
fh = wr.tube('flash_hider', P(0.0, 0), P(29.0, 0), 0.0111, 0.0064, M['steel'], 48)
slots = []
for k in range(5):
    th = math.radians(-144 + 72 * k)
    c, sn = math.cos(th), math.sin(th)
    w2, r0, r1 = 1.2, 4.0, 13.0
    poly = [(-w2 * c + r0 * sn, r0 * c + w2 * sn), (w2 * c + r0 * sn, r0 * c - w2 * sn), (w2 * c + r1 * sn, r1 * c - w2 * sn), (-w2 * c + r1 * sn, r1 * c + w2 * sn)]
    slots.append(sec('fh_slot', poly, 4.5, 25.5))
wr.boolean(fh, slots, 'DIFFERENCE')
wr.bevel(fh, 0.00025, 2, 40)
body.append(fh)
fh_rear = wr.tube('flash_hider_rear', P(29.0, 0), P(47.0, 0), 0.0111, 0.0031, M['steel'], 48)
body.append(fh_rear)
body.append(cyl('flash_hider_shoulder', 47.0, 56.0, 11.1, M['steel'], seg=48, r1=9.6))
body.append(cyl('crush_washer', 56.0, 57.4, 9.8, M['steel'], seg=40))

# ----------------------------------------------------------------- action ----
act = [cyl('carrier', D(3445), D(2400), 7.4, M['bolt'], y=1.0, seg=40)]
for k in range(9):
    dk = D(2990 - k * 18)
    act.append(side('fa_serration', [(dk, -1.2), (dk + 1.3, -1.2), (dk + 1.3, 6.0), (dk, 6.0)], 0.6, M['steel'], z=-7.4))
act.append(cyl_z('cam_pin', D(3270), 6.0, -1, -8.4, 2.3, M['steel']))
act.append(side('extractor', [(D(3445), 2.0), (D(3280), 2.0), (D(3280), 5.6), (D(3445), 5.6)], 0.5, M['steel'], z=-6.0))
action = wr.join('Action', act)

# --------------------------------------------------------------- magazine ----
# The traced magazine edges carry +-1 mm pixel zigzags that moulded into fake
# horizontal ribs; the PMAG's front and back spines are smooth curves, so the
# silhouette is refit as two quadratic curves through the traced points.
def qbez(p0, c, p2, n=14):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * c[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * c[1] + t * t * p2[1]) for t in (i / n for i in range(n + 1))]


MAG_FRONT = qbez((3445, 1468), (3489, 1852), (3581, 2172))
MAG_REAR = qbez((3102, 2290), (3011, 1929), (2977, 1594))
MAG_POLY = MAG_FRONT + [(3575, 2195), (3550, 2210), (3140, 2328), (3115, 2318)] + MAG_REAR + [(2955, 1550), (2955, 1468)]
mag = nside('pmag', MAG_POLY, 11.4, M['mag'])
mag = wr.join('pmag', [mag, nside('mag_body_top', [(2990, 1040), (3460, 1040), (3460, 1470), (2990, 1470)], 11.0, M['mag'])])
wr.moulded(mag, voxel=0.0006, smooth_factor=0.5, smooth_iter=6, ratio=0.12)
# Grip panel: a shallow moulded recess with rounded corners (Chaikin-rounded,
# not a sharp-cornered box cut), holding seven raised ribs that run across the
# body square to its front spine, as on the PMAG's lower sides (six, 2.1 mm\n# wide: narrower ribs alias into dotted lines at arm's length).
def chaikin(poly, n=3):
    for _ in range(n):
        out = []
        for i in range(len(poly)):
            a, b = poly[i], poly[(i + 1) % len(poly)]
            out += [(0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]), (0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1])]
        poly = out
    return poly


_pq = [N(3080, 1680), N(3330, 1640), N(3400, 2000), N(3160, 2060)]   # rear-top, front-top, front-bottom, rear-bottom
def round_corners(poly, r, n=6):
    out = []
    for i in range(len(poly)):
        p, v, q = poly[i - 1], poly[i], poly[(i + 1) % len(poly)]
        la, lb = math.hypot(p[0] - v[0], p[1] - v[1]), math.hypot(q[0] - v[0], q[1] - v[1])
        a = (v[0] + (p[0] - v[0]) * r / la, v[1] + (p[1] - v[1]) * r / la)
        b = (v[0] + (q[0] - v[0]) * r / lb, v[1] + (q[1] - v[1]) * r / lb)
        for k in range(n + 1):
            t = k / n
            out.append(((1 - t) ** 2 * a[0] + 2 * (1 - t) * t * v[0] + t * t * b[0], (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * v[1] + t * t * b[1]))
    return out


_panel = round_corners(_pq, 6.0)
wr.boolean(mag, [side('grip_panel', _panel, 0.6, None, z=s * 11.4) for s in (1, -1)], 'DIFFERENCE')
# Feed lips: the walls at the top curl over the top round, leaving the gap it
# shows through; the front of the top is stepped down where the bullet sits.
wr.boolean(mag, [side('lip_gap', [(431.0, H(1040) + 2), (463.0, H(1040) + 2), (463.0, H(1040) - 6.0), (431.0, H(1040) - 6.0)], 3.5, None),
                 side('lip_front', [(396.0, H(1040) + 2), (431.0, H(1040) + 2), (431.0, H(1040) - 3.2), (396.0, H(1040) - 3.2)], 12.0, None)], 'DIFFERENCE')
wr.clean_slots(mag, M['mag'])
renormal(mag, 40.0)
mag_parts = [mag, wr.text('mag_logo', 'R-56  30', P(*N(3280, 1560), -11.6), 0.0034, M['mag'], -1, depth=0.0002)]
for s in (1, -1):
    for k in range(6):
        t = 0.15 + 0.70 * k / 5
        ra = (_pq[0][0] + (_pq[3][0] - _pq[0][0]) * t, _pq[0][1] + (_pq[3][1] - _pq[0][1]) * t)
        fr = (_pq[1][0] + (_pq[2][0] - _pq[1][0]) * t, _pq[1][1] + (_pq[2][1] - _pq[1][1]) * t)
        ux_, uy_ = fr[0] - ra[0], fr[1] - ra[1]
        L_ = math.hypot(ux_, uy_)
        ux_, uy_ = ux_ / L_, uy_ / L_
        a_ = (ra[0] + ux_ * 3.2, ra[1] + uy_ * 3.2)
        b_ = (fr[0] - ux_ * 3.2, fr[1] - uy_ * 3.2)
        w_ = 1.05
        rib = side('mag_rib', [(a_[0] - uy_ * w_, a_[1] + ux_ * w_), (b_[0] - uy_ * w_, b_[1] + ux_ * w_), (b_[0] + uy_ * w_, b_[1] - ux_ * w_), (a_[0] + uy_ * w_, a_[1] - ux_ * w_)],
                   0.3, M['mag'], z=s * 11.05)
        wr.bevel(rib, 0.00025, 2, 30)
        mag_parts.append(rib)
# PMAG floorplate: separate slide-on plate, a little wider than the body, with
# a lip standing proud at the front and back.
fa_, fb_ = (3577.0, 2190.0), (3110.0, 2326.0)
ux, uy = fb_[0] - fa_[0], fb_[1] - fa_[1]
ul = math.hypot(ux, uy)
ux, uy = ux / ul, uy / ul
nx, ny = uy, -ux  # points up into the magazine (image y grows downward)
if ny > 0:
    nx, ny = -nx, -ny
fp = [(fa_[0] - ux * 12 - nx * 6, fa_[1] - uy * 12 - ny * 6), (fb_[0] + ux * 10 - nx * 6, fb_[1] + uy * 10 - ny * 6),
      (fb_[0] + ux * 10 + nx * 44, fb_[1] + uy * 10 + ny * 44), (fa_[0] - ux * 12 + nx * 44, fa_[1] - uy * 12 + ny * 44)]
floor = nside('pmag_floorplate', fp, 12.2, M['mag'])
wr.bevel(floor, 0.0006, 2, 30)
mag_parts.append(floor)
# Top round, bullet forward: 5.56 case (base 9.6 mm, 36 mm to the shoulder,
# neck 6.4 mm) and an exposed copper-jacketed ogive.
_ry, _rz = SEAM + 6.5, -2.2
mag_parts.append(cyl('round_case', 463.0, 426.6, 4.75, M['brass'], y=_ry, z=_rz, seg=24, r1=4.5))
mag_parts.append(cyl('round_shoulder', 426.6, 422.6, 4.5, M['brass'], y=_ry, z=_rz, seg=24, r1=3.2))
mag_parts.append(cyl('round_neck', 422.6, 418.0, 3.2, M['brass'], y=_ry, z=_rz, seg=24))
mag_parts.append(cyl('round_bullet', 418.0, 405.6, 2.85, M['brass'], y=_ry, z=_rz, seg=24, r1=0.5))
magazine = wr.join('Magazine', mag_parts)

# ------------------------------------------------- KAC flip-up iron sights ----
irons = []
RT = RAIL_TOP


def clamp_base(name, d0, d1, top):
    """Rail clamp: jaws hook under both sides of the 1913 rail, chamfered top."""
    b = sec(name, [(-12.4, RT - 5.6), (-11.0, RT - 6.4), (11.0, RT - 6.4), (12.4, RT - 5.6), (12.4, top - 2.2), (10.2, top), (-10.2, top), (-12.4, top - 2.2)], d0, d1, M['sight'])
    wr.bevel(b, 0.0006, 2, 30)
    return b


def cross_bolt(dd, y):
    """Clamp cross bolt: thumb nut on the left, slotted head on the right."""
    nut = cyl_z('clamp_nut', dd, y, 12.2, 15.6, 4.6, M['sight'], 32)
    head = cyl_z('clamp_bolt', dd, y, -12.2, -13.6, 3.6, M['sight'], 24)
    wr.boolean(head, side('bolt_slot', [(dd - 3.8, y - 0.45), (dd + 3.8, y - 0.45), (dd + 3.8, y + 0.45), (dd - 3.8, y + 0.45)], 0.8, None, z=-13.6), 'DIFFERENCE')
    return [nut, head]


# KAC 600 m rear: clamp base, protective ears, thin dual-aperture leaf with the
# small (1.8 mm) peep in a countersunk boss, windage drum on the right.
RD = D(2180)
# The base's back is not a wall: it slopes down to the clamp toward the eye
# (seen square-on when aimed), with the jaws' cross bolt below.
_rb = clamp_base('rear_base', RD - 15, RD + 15, RT + 8.0)
wr.boolean(_rb, side('rb_slope', [(RD + 5.5, RT + 8.6), (RD + 16.0, RT + 8.6), (RD + 16.0, RT + 0.4)], 20.0, None), 'DIFFERENCE')
renormal(_rb)
irons.append(_rb)
irons += cross_bolt(RD + 7.5, RT - 1.6)
for sgn in (1, -1):
    ear = side('rear_ear', [(RD - 8, RT + 7), (RD + 8, RT + 7), (RD + 6, 66.0), (RD + 3.5, 70.5), (RD, 71.5), (RD - 3.5, 70.5), (RD - 6, 66.0)], 1.0, M['sight'], z=sgn * 7.4)
    wr.bevel(ear, 0.0003, 2, 30)
    irons.append(ear)
ap = side('rear_aperture', [(RD - 1.5, RT + 7), (RD + 1.5, RT + 7), (RD + 1.5, 68.5), (RD + 0.8, 70.4), (RD - 0.8, 70.4), (RD - 1.5, 68.5)], 4.4, M['sight'])
wr.boolean(ap, cyl('peep_boss', RD + 1.0, RD + 2.6, 3.4, M['sight'], y=66.0, seg=40), 'UNION')
wr.boolean(ap, [cyl('peep', RD - 10, RD + 10, 0.9, None, y=66.0, seg=32), cyl('peep_cs', RD + 0.4, RD + 2.7, 0.9, None, y=66.0, seg=40, r1=2.4)], 'DIFFERENCE')
irons.append(ap)
# Fold hinge: the leaf and ears pivot on a cross pin through the base.
irons.append(cyl_z('rear_hinge_pin', RD + 4.0, RT + 9.5, -9.0, 9.0, 1.3, M['sight'], 16))
irons.append(cyl_z('windage_drum', RD - 4.0, RT + 13.0, -6.4, -11.8, 4.2, M['sight'], 32))
irons.append(cyl_z('windage_cap', RD - 4.0, RT + 13.0, -11.8, -12.6, 3.4, M['sight'], 24))
# KAC folding front: clamp base, ears joined by a bridge, round post on a
# threaded detent housing (post tip on the 66 mm sight line).
FD = D(5745)
irons.append(clamp_base('front_base', FD - 12, FD + 12, RT + 7.0))
irons += cross_bolt(FD + 5.0, RT - 1.6)
for sgn in (1, -1):
    wing = side('front_wing', [(FD - 6, RT + 6), (FD + 6, RT + 6), (FD + 4.5, 66.0), (FD + 2.6, 69.0), (FD - 2.6, 69.0), (FD - 4.5, 66.0)], 1.1, M['sight'], z=sgn * 6.4)
    wr.bevel(wing, 0.0003, 2, 30)
    irons.append(wing)
irons.append(side('front_bridge', [(FD - 6, RT + 6), (FD + 6, RT + 6), (FD + 5, RT + 12), (FD - 5, RT + 12)], 6.4, M['sight']))
irons.append(wr.cylinder('post_housing', P(FD, RT + 11.0, 0), P(FD, RT + 18.0, 0), 0.0024, M['sight'], 24))
irons.append(wr.cylinder('front_post', P(FD, RT + 12, 0), P(FD, 64.8, 0), 0.0009, M['sight'], 16, 0.0008))
irons.append(side('front_post_tip', [(FD - 0.85, 63.6), (FD + 0.85, 63.6), (FD + 0.75, 66.0), (FD - 0.75, 66.0)], 0.75, M['sight']))
iron_sights = wr.join('IronSights', irons)

for _o in body:
    _dims = _o.dimensions
    if max(_dims.y, _dims.z) > 0.075 and _dims.x < 0.05:
        print('BIGDISC', _o.name, tuple(round(v, 3) for v in _dims))
# The body is exported as six parts (one wear-mask texture each, so the upper
# the eye sits behind gets its own 2048 map instead of a share of one for the
# whole rifle). 'Body' stays the upper receiver group.
GROUPS = {
    'Body': ('upper', 'upper_rail', 'forward_assist_housing', 'forward_assist_knob', 'brass_deflector', 'dust_cover_rod',
             'dust_cover', 'charging_handle_T', 'charging_latch', 'charging_shaft', 'fa_boss', 'port_door_rib',
             'cover_spring', 'deflector_web'),
    'Lower': ('lower', 'magwell_flare', 'trigger', 'pin', 'trigger_pin', 'hammer_pin', 'mag_release', 'mag_fence',
              'bolt_catch', 'selector_drum', 'selector_lever', 'sel_safe', 'sel_semi', 'sel_auto', 'mk_maker', 'mk_model',
              'mk_cal', 'pin_head', 'mk_serial', 'mk_prop', 'mk_prop2'),
    'Grip': ('grip',),
    'Stock': ('buffer_tube', 'castle_nut', 'end_plate', 'stock', 'battery_cap', 'qd_socket', 'stake', 'stock_lever', 'lever_pin'),
    'Handguard': ('handguard_body', 'ris_bolt', 'rail_top', 'rail_90', 'rail_180', 'rail_270', 'rail_cover', 'barrel_nut'),
    'Barrel': ('gas_block', 'gas_tube', 'barrel', 'barrel_under_rail', 'flash_hider', 'flash_hider_rear',
               'flash_hider_shoulder', 'crush_washer'),
}
groups = {k: [] for k in GROUPS}
for _o in body:
    base = _o.name.split('.')[0]
    if base == 'rail_no':
        # Slot numbers: the upper's T-marks or the handguard's own.
        cx = (sum((_o.matrix_world @ v.co).x for v in _o.data.vertices) / max(1, len(_o.data.vertices)) - XM) * 1000
        groups['Body' if cx > d_u0 - 1 else 'Handguard'].append(_o)
        continue
    for k, names in GROUPS.items():
        if base in names:
            groups[k].append(_o)
            break
    else:
        raise RuntimeError('unassigned body part ' + _o.name)
parts = [wr.join(k, v) for k, v in groups.items()]
objs = parts + [action, magazine, iron_sights]
print('M4 verts', {o.name: len(o.data.vertices) for o in objs}, 'total', wr.stats(objs), 'tris', wr.tri_count(objs),
      'RD', RD, 'FD', FD, 'rail', RAIL_TOP)

# ------------------------------------------------------------ wear by cause ----
# Zones in the gun frame (d mm behind the muzzle, y mm above the bore, z mm to
# the left); see wear_zones.py. Each one names what rubs there.
RT_ = RAIL_TOP
def both(kind, a, b, r, s):
    return [(kind, a, b, r, s), (kind, (a[0], a[1], -a[2]), (b[0], b[1], -b[2]), r, s)]

ZONES = {
    'Body': [
        ('wear', (392, RT_, 0), (588, RT_, 0), 8, 0.5),          # rail crowns: optics, lights, gear on and off
        ('wear', (452, RT_, 0), (505, RT_, 0), 14, 0.9),         # optic clamp seat (socket at d 477)
        ('wear', (505, RT_, 0), (566, RT_, 0), 8, 0.7),          # rail behind the optic: magnifiers and BUIS slid on and off
        ('wear', (564, RT_, 0), (591, RT_, 0), 14, 1.0),         # rear sight clamp seat (bare even with an optic fitted)
        ('wear', (590, 17, 22), (605, 17, 23), 8, 1.0),          # charging latch: thumb and finger pull
        ('wear', (590, 17, -19), (605, 17, -19), 7, 0.85),       # right horn of the T-handle
        ('rub', (603, 17, -12), (603, 17, 12), 6, 0.7),          # T-handle rear face
        ('rub', (582, 10, -12), (591, 10, 12), 10, 0.6),         # upper's rear face around the handle
        ('wear', (503, 9, -15), (512, 10, -19), 9, 1.0),         # forward assist knob: palm strikes
        ('wear', (402, -20, -12), (590, -20, -12), 5, 0.35),     # right receiver-seam edge: kit and plate carrier
        ('wear', (402, -20, 12), (590, -20, 12), 5, 0.4),        # left seam edge: sling side
        ('wear', (400, -24, -13.4), (480, -24, -13.4), 4, 0.6),  # open dust cover's hanging edge
        ('rub', (410, 15, -12), (475, 15, -12), 10, 0.35),       # right upper above the port: fingers on the deflector side
        ('carbon', (468, -2, -12), (482, -2, -12), 10, 0.8),     # rear of the ejection port: gas blows back out here
        ('carbon', (404, -2, -12), (478, -2, -12), 7, 0.45),     # along the port
        ('brass', (481, 0, -15), (488, 7, -16), 6, 0.75),        # cases strike the deflector
        ('brass', (479, -7, -12), (481, 4, -12), 4, 0.5),        # and the rear lip of the port
    ],
    'Lower': [
        *both('wear', (401, -81, 14), (468, -87.5, 14), 6, 0.9),  # magwell flare lip: mag changes, magwell grip
        ('wear', (400, -30, 0), (401, -82, 0), 12, 0.75),        # front of the magwell: support hand
        *both('rub', (408, -55, 14), (430, -78, 14), 16, 0.6),   # magwell sides: fingers
        ('wear', (475.2, -42.5, -12.5), (475.2, -42.5, -13.0), 6, 1.0),  # mag release button
        ('wear', (466, -40, 14.6), (477, -41, 14.6), 5, 1.0),    # bolt catch lower paddle
        ('wear', (539, -38, 13.6), (549, -38, 13.6), 5, 1.0),    # selector paddle
        ('rub', (524, -31, 11.2), (546, -31, 11.2), 12, 0.6),    # thumb sweep over the selector marks
        *both('wear', (560.3, -25.6, 14.6), (560.3, -25.6, 15), 4, 0.9),  # takedown pin heads
        *both('wear', (393.6, -25.6, 14.6), (393.6, -25.6, 15), 4, 0.9),  # pivot pin heads
        ('wear', (475, -83, 0), (520, -83, 0), 6, 0.7),          # trigger guard bar
        ('rub', (565, -45, 0), (590, -50, 0), 14, 0.8),          # behind the grip: web of the firing hand
        ('wear', (575, -48, 0), (591, -45, 0), 10, 0.6),
        ('rub', (420, -50, -14), (520, -50, -14), 18, 0.35),     # right side against the body
    ],
    'Grip': [
        ('wear', (518, -88, 0), (556, -150, 0), 7, 0.5),         # front strap: fingers
        ('rub', (570, -70, 0), (615, -130, 0), 12, 0.7),         # backstrap: palm
        ('wear', (560, -155, 0), (615, -150, 0), 8, 0.6),        # base: set down on the ground
    ],
    'Stock': [
        ('rub', (690, 5, 15), (800, 5, 15), 18, 0.8),            # cheek weld (right-handed: left top)
        ('wear', (690, 14, 8), (800, 14, 8), 9, 0.45),
        ('wear', (780, -115, 0), (822, -117, 0), 10, 0.6),       # toe of the stock: grounded
        ('wear', (800, 14, 0), (822, 14, 0), 9, 0.5),            # heel
        *both('wear', (734.0, -49.0, 17.5), (734.0, -49.0, 19.5), 7, 1.0),  # QD sling sockets: swivel turns
        ('wear', (592, -4, 0), (601, -4, 0), 20, 0.35),          # castle nut lugs: wrench and knocks
    ],
    'Handguard': [
        ('wear', (225, -30, 0), (315, -30, 0), 12, 0.9),         # support hand (GripLeft at d 268): bottom rail
        *both('wear', (225, 0, 28), (315, 0, 28), 12, 0.8),      # and side rails
        *both('rub', (198, 0, 29), (240, 0, 29), 14, 0.7),       # rear ends of the rail covers
        ('wear', (300, RT_, 0), (385, RT_, 0), 8, 0.3),          # top rail rear: lights and lasers moved about
        ('wear', (69, RT_, 0), (93, RT_, 0), 12, 0.7),           # front sight clamp seat
        ('wear', (67, 0, 0), (74, 0, 0), 30, 0.55),              # front face: barricades
    ],
    'Barrel': [
        ('carbon', (0, 0, 0), (30, 0, 0), 14, 1.0),              # birdcage
        ('carbon', (30, 0, 0), (60, 0, 0), 12, 0.45),
        ('carbon', (55, 0, 0), (78, 0, 0), 11, 0.3),
        ('carbon', (211, 0, 0), (233, 0, 0), 14, 0.25),          # gas block joints
        ('wear', (0, 0, 0), (6, 0, 0), 13, 0.7),                 # birdcage prongs
    ],
    'Action': [
        ('carbon', (398, 1, 0), (426, 1, 0), 10, 0.9),           # bolt and carrier face
        ('carbon', (426, 1, 0), (547, 1, 0), 9, 0.35),
        ('rub', (420, 1, 0), (547, 1, 0), 9, 0.6),               # carrier rides the receiver
        ('wear', (420, 8, 0), (547, 8, 0), 4, 0.6),
    ],
    'Magazine': [
        ('wear', (383, -199, 0), (448, -181, 0), 9, 0.85),       # floorplate: dropped and dragged
        ('wear', (401, -80, 0), (447, -180, 0), 6, 0.4),         # front spine
        *both('rub', (400, -120, 11.4), (440, -160, 11.4), 20, 0.6),  # gripped for changes
    ],
    'IronSights': [
        *both('wear', (570, 71, 7.4), (585, 71, 7.4), 5, 0.9),   # rear ear tops: knocks
        *both('wear', (568, 50, 7.4), (586, 70, 7.4), 6, 0.7),
        ('wear', (575, 70, 0), (580, 70, 0), 5, 0.7),            # aperture leaf: flipped by thumb
        ('wear', (564, 37, 0), (591, 37, 0), 11, 0.75),          # top of the rear base: knocked on doorframes
        ('rub', (593, 34, -6), (593, 34, 6), 9, 0.7),            # back of the base: thumb folding the sight
        ('wear', (573, 42, -12), (573, 42, -12.6), 6, 0.8),      # windage drum
        ('wear', (585, 27.6, 14), (585, 27.6, 16), 6, 0.9),      # rear clamp nut
        *both('wear', (76, 68, 6.4), (86, 68, 6.4), 5, 0.8),     # front wing tops
        ('wear', (86, 27.6, 14), (86, 27.6, 16), 6, 0.9),        # front clamp nut
    ],
}
if '--no-bake' not in sys.argv:
    import wear_zones
    wear_zones.bake(objs, REPO / 'assets/weapons/raiden_r56/baked', ZONES, (1000.0, 1000.0, 1000.0, XM, BY, 0.0),
                    sizes={'Body': 2048, 'Lower': 2048, 'Handguard': 2048, 'Stock': 2048, 'Barrel': 1024, 'Grip': 1024,
                           'Action': 1024, 'Magazine': 1024, 'IronSights': 1024},
                    isolate=('Magazine',), samples=int(next((a.split('=')[1] for a in sys.argv if a.startswith('--samples=')), 24)))
for _o in objs:
    # boolean unions can leave a zero-area face or loose edge; the glTF
    # exporter warns "not valid" on those. Keep the custom normals.
    if _o.data.validate(clean_customdata=False):
        print('VALIDATED', _o.name)
wr.export(OUT, objs)
print('EXPORTED', OUT)
