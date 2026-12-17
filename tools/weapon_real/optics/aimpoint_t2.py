"""AKARI / A2 MICRO DOT = Aimpoint Micro T-2, 2 MOA, on Aimpoint's LRP mount with
the 39 mm spacer (item 200198, lower-1/3 co-witness on an AR), flip covers open.

Blender 5.2:
  blender --background --factory-startup --python tools/weapon_real/optics/aimpoint_t2.py -- [--no-bake]

Published numbers (tools/weapon_real/refs/photos/aimpoint_t2/specs.json):
sight 68 long x 41 wide x 36 high, 18 mm clear aperture, optical axis 39 mm
above the rail top, 79 mm long with the covers. The side outline is traced
from Primary Arms' item photo 200198_03 (right side, square on) at 18.7 px/mm,
scaled from the 68 mm lens-rim to lens-rim length; the 3/4 item photos give
the left side, the turret recess, covers and lever. No photo is a texture.

Built in the weapon frame (-X forward, +Y up, +Z left), origin on the rail top
under the middle of the mount, then turned into the optic-scene frame
(+Z forward, +X left) before export. In-game marks replace the maker's
("AKARI" where the logo is, "Micro A-2 2MOA # ..." where the model line is).
"""
import sys, math
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import bpy, bmesh
from mathutils import Vector, Matrix
import wr

REPO = Path(__file__).resolve().parents[3]
OUT_DIR = REPO / 'assets/weapons/optics/aimpoint_t2'
OUT = OUT_DIR / 'aimpoint_t2_geometry.glb'
M = 0.001
L = 68.0                  # lens rim to lens rim
AX = 39.0                 # optical axis above the rail top (published)
BASE_BOT = 19.8           # underside of the sight's own base on the spacer (36 mm sight height)
HW = 15.0                 # housing half width (41 total with the battery cap)
FONT = 'C:/Windows/Fonts/arial.ttf'
FONT_B = 'C:/Windows/Fonts/arialbd.ttf'


def X(f):
    """mm from the front lens rim -> Godot x (metres, -X forward)."""
    return (f - L / 2) * M


def G(f, y, z):
    return (X(f), y * M, z * M)


wr.reset()
ANOD = wr.mat('AKARI hard anodised', (0.0105, 0.011, 0.012), 0.25, 0.55)
MNT = wr.mat('AKARI mount anodised', (0.012, 0.0125, 0.013), 0.25, 0.6)
LEVER = wr.mat('AKARI lever anodised', (0.33, 0.29, 0.21), 0.55, 0.45)
RUB = wr.mat('AKARI rubber cover', (0.012, 0.012, 0.012), 0.0, 0.85)
KNURL = wr.mat('AKARI knob anodised', (0.012, 0.0125, 0.013), 0.3, 0.5)
STEEL = wr.mat('AKARI black oxide steel', (0.03, 0.03, 0.032), 0.75, 0.4)
BRIGHT = wr.mat('AKARI bright steel', (0.55, 0.55, 0.54), 1.0, 0.3)
ENGR = wr.mat('AKARI engraving', (0.5, 0.5, 0.49), 0.0, 0.6)
LOGO = wr.mat('AKARI logo marking', (0.004, 0.004, 0.0045), 0.2, 0.25)
BORE = wr.mat('AKARI bore black', (0.004, 0.004, 0.004), 0.0, 0.9)
# Objective coat reads yellow-green in the maker photos (not amber).
GLASS_O = wr.mat('AKARI objective lens glass', (0.34, 0.6, 0.07), 0.0, 0.05)
GLASS_R = wr.mat('AKARI ocular lens glass', (0.8, 0.85, 0.9), 0.0, 0.05)
WINDOW = wr.mat('AKARI cover window glass', (0.85, 0.85, 0.85), 0.0, 0.05)
RETI = wr.mat('AKARI reticle glass', (0.9, 0.9, 0.9), 0.0, 0.05)
for g in (GLASS_O, GLASS_R, WINDOW, RETI):
    g.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value = 0.1
    g.surface_render_method = 'BLENDED'

# ------------------------------------------------------------------ housing
# Top line of the housing (f from the front rim, height above the rail),
# from photo 200198_03: low front over the objective, rising at f 32-37 to
# the turret block that carries the elevation adjuster, falling at the rear.
TOP = [(7.0, 50.4), (10.7, 50.6), (15.0, 50.9), (19.3, 51.2), (23.5, 51.5), (27.8, 51.8), (29.9, 52.0),
       (32.1, 52.6), (34.2, 53.9), (35.6, 55.2), (37.0, 55.9), (38.5, 56.1), (56.0, 56.1), (57.4, 55.0),
       (58.6, 52.6), (60.6, 50.0)]
# The photo scale (from the 68 mm length) puts the turret block 17.1 mm over
# the axis, which with the published 36 mm height would leave no base under
# the axis; heights over the axis are pulled in 3.5 % to honour both numbers.
TOP = [(f, AX + (y - AX) * 0.965) for f, y in TOP]


def top_at(f):
    for (f0, y0), (f1, y1) in zip(TOP, TOP[1:]):
        if f0 <= f <= f1:
            t = (f - f0) / (f1 - f0)
            return y0 + (y1 - y0) * t
    return TOP[0][1] if f < TOP[0][0] else TOP[-1][1]


def section(f, n_top=10, n_bot=4):
    """Housing cross-section at f: flat sides, rounded top shoulders whose
    radius grows as the top comes down toward the axis (the front reads as a
    tube, the turret block as a box), flat bottom on the base."""
    yt = top_at(f)
    rt = min(9.5, max(5.0, 9.5 - (yt - 50.4) * 0.8))
    rb = 3.0
    yb = BASE_BOT + 1.2
    pts = []
    # start bottom right (z<0), go round counter-clockwise seen from the front
    for i in range(n_bot + 1):
        a = -math.pi / 2 + math.pi / 2 * i / n_bot
        pts.append((HW - rb + rb * math.cos(a), yb + rb + rb * math.sin(a)))
    for i in range(n_top + 1):
        a = math.pi / 2 * i / n_top
        pts.append((HW - rt + rt * math.cos(a), yt - rt + rt * math.sin(a)))
    for i in range(n_top + 1):
        a = math.pi / 2 + math.pi / 2 * i / n_top
        pts.append((-HW + rt + rt * math.cos(a), yt - rt + rt * math.sin(a)))
    for i in range(n_bot + 1):
        a = math.pi + math.pi / 2 * i / n_bot
        pts.append((-HW + rb + rb * math.cos(a), yb + rb + rb * math.sin(a)))
    # Godot points: z = -first (so the list runs right side -> left side)
    return [(X(f), y * M, z * M) for z, y in pts]


stations = [7.4, 8.0, 10.0, 13.0, 16.0, 20.0, 24.0, 28.0, 30.5, 32.5, 34.0, 35.3, 36.6, 38.0, 40.0,
            44.0, 48.0, 52.0, 55.0, 56.5, 57.6, 58.7, 59.8, 60.6]
housing = wr.loft('Housing', [section(f) for f in stations], ANOD)
# lens rims at both ends (the cover bands sit on them)
rim_f = wr.revolve('rim', G(0, AX, 0), (-1, 0, 0), [(-8.0 * M, 14.2 * M), (-0.25 * M, 14.2 * M), (0.0, 13.6 * M),
                                                     (0.0, 0.0)], ANOD, seg=56)
rim_r = wr.revolve('rim', G(L, AX, 0), (1, 0, 0), [(-8.5 * M, 14.2 * M), (-0.25 * M, 14.2 * M), (0.0, 13.6 * M),
                                                    (0.0, 0.0)], ANOD, seg=56)
wr.boolean(housing, [rim_f, rim_r], 'UNION')
cut = [wr.cylinder('bore', G(-2, AX, 0), G(L + 2, AX, 0), 10.2 * M, seg=48)]
# transverse channel for the elevation adjuster between its two guards
cut.append(wr.box('chan', G(47.9, 57.2, 0), (10.8 * M, 12.0 * M, 40 * M)))   # floor at 51.2
wr.boolean(housing, cut)

wr.bevel(housing, width=0.00025, segments=3, angle=30)
wr.clean_slots(housing, ANOD)
bore_liner = wr.tube('BoreLiner', G(-0.1, AX, 0), G(L + 0.1, AX, 0), 10.15 * M, 9.95 * M, BORE, seg=48)

# the sight's own base on the spacer
base_pts = wr.rounded_rect(0, 0, 40.0, 25.0, 3.0, seg=4)
sight_base = wr.extrude_xz('SightBase', [(X(34.0 + a), b * M) for a, b in base_pts], BASE_BOT * M, (BASE_BOT + 3.2) * M, ANOD)
wr.bevel(sight_base, width=0.0002, segments=2, angle=30)

# ------------------------------------------------------------- adjusters
def knob(name, centre, axis, profile, flutes, depth, material, seg=48):
    return wr.revolve(name, centre, axis, profile, material, seg=seg, flutes=flutes, flute_depth=depth)


# elevation: straight-knurled cap in its channel, bright spring washer under it
elev = knob('ElevationCap', G(47.9, 51.2, 0), (0, 1, 0),
            [(0.0, 4.6 * M), (3.6 * M, 4.6 * M), (3.7 * M, 5.1 * M), (4.4 * M, 5.1 * M), (4.7 * M, 4.8 * M),
             (4.75 * M, 0.0)], 30, 0.35 * M, KNURL)
washer = wr.revolve('washer', G(47.9, 51.2, 0), (0, 1, 0), [(-0.05 * M, 5.0 * M), (0.6 * M, 5.0 * M), (0.6 * M, 3.0 * M)], BRIGHT, seg=32, cap=False)
elev = wr.join('ElevationCap', [elev, washer])

# windage (right side, low at the rear): knurled cap with two drive pins
WF, WY = 49.2, 36.1
wind = knob('WindageCap', G(WF, WY, -HW + 0.4), (0, 0, -1),
            [(0.0, 5.2 * M), (1.0 * M, 5.2 * M), (1.1 * M, 6.2 * M), (4.6 * M, 6.2 * M), (5.0 * M, 5.8 * M),
             (5.1 * M, 0.0)], 36, 0.32 * M, KNURL)
pins = [wr.cylinder('pin', G(WF + dx, WY + dy, -HW + 0.4 - 5.0), G(WF + dx, WY + dy, -HW + 0.4 - 5.9), 0.75 * M, KNURL, seg=12)
        for dx, dy in ((-1.3, 1.3), (1.3, -1.3))]
wind_ring = wr.revolve('wring', G(WF, WY, -HW + 0.4), (0, 0, -1), [(-0.4 * M, 6.4 * M), (0.6 * M, 6.4 * M), (0.6 * M, 5.2 * M)], BRIGHT, seg=36, cap=False)
wind = wr.join('WindageCap', [wind] + pins + [wind_ring])

# battery cap + rotary intensity switch (right side, forward)
BF, BY = 27.3, 33.4
boss = wr.revolve('boss', G(BF, BY, -HW + 1.0), (0, 0, -1), [(0.0, 13.6 * M), (3.2 * M, 13.6 * M), (3.6 * M, 13.2 * M), (3.6 * M, 0.0)], ANOD, seg=64)
wr.boolean(housing, boss, 'UNION')
ring = knob('IntensityRing', G(BF, BY, -HW - 2.6), (0, 0, -1),
            [(0.0, 13.3 * M), (1.9 * M, 13.3 * M), (2.0 * M, 13.55 * M), (5.6 * M, 13.55 * M), (5.9 * M, 13.2 * M),
             (5.9 * M, 0.0)], 60, 0.35 * M, KNURL, seg=120)
cap = wr.revolve('BatteryCap', G(BF, BY, -HW - 8.5), (0, 0, -1),
                 [(0.0, 12.3 * M), (1.6 * M, 12.3 * M), (2.2 * M, 11.8 * M), (2.5 * M, 10.8 * M), (2.55 * M, 0.0)], ANOD, seg=72)
# coin slot across the face, on the 45 deg diagonal seen in the photos
slot = wr.box('slot', (0, 0, 0), (14.0 * M, 1.0 * M, 2.0 * M))
slot.matrix_world = Matrix.Translation(wr.cv(G(BF, BY, -HW - 8.5 - 2.55))) @ Matrix.Rotation(math.radians(-50), 4, 'Y')
wr.apply(slot)
wr.boolean(cap, slot)
wr.bevel(cap, width=0.0001, segments=2, angle=30)

# ------------------------------------------------------------------ mount
# spacer (39 mm riser): flat-sided block with rounded vertical edges
SP_F0, SP_F1, SP_Y0 = 9.6, 58.0, 4.2
sp_pts = wr.rounded_rect(0, 0, SP_F1 - SP_F0, 26.0, 3.5, seg=4)
spacer = wr.extrude_xz('Spacer', [(X((SP_F0 + SP_F1) / 2 + a), b * M) for a, b in sp_pts], SP_Y0 * M, BASE_BOT * M, MNT)
# lightening step on each side: the upper column is 1 mm slimmer (photo 03 band)
# a shallow groove under the sight's base, as on the real spacer
steps = [wr.box('st', G((SP_F0 + SP_F1) / 2, BASE_BOT - 1.4, s * 13.2), ((SP_F1 - SP_F0 + 2) * M, 0.6 * M, 1.0 * M)) for s in (-1, 1)]
wr.boolean(spacer, steps)
wr.bevel(spacer, width=0.00025, segments=3, angle=30)

# LRP base: clamp body with the rail channel (Picatinny dovetail) underneath
LB_F0, LB_F1 = 8.0, 57.2
lb_pts = wr.rounded_rect(0, 0, LB_F1 - LB_F0, 31.0, 3.0, seg=4)
lrp = wr.extrude_xz('LRPBase', [(X((LB_F0 + LB_F1) / 2 + a), b * M) for a, b in lb_pts], -8.0 * M, SP_Y0 * M, MNT)
chan = [(-10.6, 0.0), (-10.6, -0.7), (-7.9, -3.4), (-10.6, -6.1), (-10.6, -9.0), (10.6, -9.0), (10.6, -6.1), (7.9, -3.4), (10.6, -0.7), (10.6, 0.0)]
ch = wr.extrude_zy('rail_ch', [(z * M, y * M) for z, y in chan], X(LB_F0 - 1), X(LB_F1 + 1))
wr.boolean(lrp, ch)
lug = wr.box('lug', G(34.0, -1.45, 0), (5.0 * M, 2.9 * M, 21.0 * M), MNT)
wr.boolean(lrp, lug, 'UNION')
wr.bevel(lrp, width=0.00025, segments=3, angle=30)
wr.clean_slots(lrp, MNT)
# cross-bolt hex head (right side) and lever pivot / tension knob (left)
# socket-head cap screw end, flush in the clamp side: a short collar and a
# hex socket (six-sided pocket with a floor)
collar = wr.revolve('CrossBoltNut', G(34.2, 0.4, -15.5), (0, 0, -1),
                    [(0.0, 2.0 * M), (0.3 * M, 2.0 * M), (0.45 * M, 1.8 * M), (0.45 * M, 1.2 * M)], STEEL, seg=24, cap=False)
hexp = wr.revolve('hexp', G(34.2, 0.4, -15.5), (0, 0, -1),
                  [(0.45 * M, 1.15 * M), (-0.6 * M, 1.15 * M), (-0.6 * M, 0.0)], STEEL, seg=6, cap=False)
nut = wr.join('CrossBoltNut', [collar, hexp])
knob_t = knob('TensionKnob', G(11.0, 0.4, 18.2), (0, 0, 1),
              [(0.0, 4.6 * M), (4.8 * M, 4.6 * M), (5.3 * M, 4.1 * M), (5.4 * M, 0.0)], 18, 0.35 * M, KNURL, seg=36)

# throw lever along the left of the clamp, tip flared out at the rear
LEV = [(9.0, -2.4), (14.0, -2.8), (48.0, -2.6), (56.0, -2.2), (60.5, -1.4), (61.6, 0.6), (60.8, 3.0),
       (56.0, 3.9), (48.0, 3.6), (16.0, 3.8), (11.0, 4.6), (8.0, 3.4), (7.2, 0.6)]
lever = wr.extrude_xy('Lever', [(X(f), y * M) for f, y in LEV], 15.6 * M, 18.2 * M, LEVER)
# grip grooves across the tip (three, as on the real lever)
gro = [wr.box('g', G(f, 0.8, 18.25), (0.7 * M, 8.0 * M, 0.9 * M)) for f in (55.2, 57.0, 58.8)]
wr.boolean(lever, gro)
# flare: bend everything behind f=44 outward by 9 deg about a vertical axis
piv = Vector(wr.cv(G(44.0, 0, 15.6)))
for v in lever.data.vertices:
    gx = v.co.x
    if gx > piv.x:
        d = gx - piv.x
        a = math.radians(9.0) * min(1.0, d / 0.004)
        # Blender y = -Godot z; outward (+Godot z) is -Blender y
        v.co.y -= d * math.tan(a) * 0.9
wr.bevel(lever, width=0.00022, segments=3, angle=30)

# ------------------------------------------------------------------ glass
obj = wr.cylinder('LensObjective', G(2.6, AX, 0), G(4.2, AX, 0), 10.3 * M, GLASS_O, seg=48)
ocu = wr.cylinder('LensOcular', G(64.6, AX, 0), G(65.6, AX, 0), 10.3 * M, GLASS_R, seg=48)
bm = bmesh.new()
bmesh.ops.create_circle(bm, cap_ends=True, cap_tris=False, segments=40, radius=9.9 * M)
me = bpy.data.meshes.new('OpticGlassRear')
bm.to_mesh(me)
bm.free()
reticle = bpy.data.objects.new('OpticGlassRear', me)
bpy.context.collection.objects.link(reticle)
reticle.matrix_world = Matrix.Translation(wr.cv(G(65.9, AX, 0))) @ Matrix.Rotation(math.pi / 2, 4, 'Y')
wr.apply(reticle)
reticle.data.materials.append(RETI)

# ------------------------------------------------------------------ covers
def band(name, f0, f1, front):
    """Rubber cover band on a lens rim, with the hinge knuckles on top."""
    s = -1 if front else 1
    prof = [(0.0, 14.25 * M), (0.0, 16.6 * M), ((f1 - f0) * 0.2 * M, 17.1 * M), ((f1 - f0) * 0.85 * M, 17.1 * M),
            ((f1 - f0) * M, 16.6 * M), ((f1 - f0) * M, 14.25 * M)]
    b = wr.revolve(name, G(f0, AX, 0), (1, 0, 0), prof, RUB, seg=56, cap=False)

    fh = f0 if front else f1
    hinge_f = fh + s * 1.2
    blk = wr.box('hb', G(fh - s * 2.0, AX + 17.4, 0), (5.5 * M, 3.2 * M, 9.0 * M), RUB)
    wr.bevel(blk, width=0.0003, segments=2, angle=30)
    kn = [wr.cylinder('kn', G(hinge_f, AX + 18.0, z0), G(hinge_f, AX + 18.0, z1), 1.5 * M, RUB, seg=16)
          for z0, z1 in ((-5.6, -2.0), (2.0, 5.6))]
    pin = wr.cylinder('pin', G(hinge_f, AX + 18.0, -5.8), G(hinge_f, AX + 18.0, 5.8), 0.55 * M, BRIGHT, seg=10)
    return wr.join(name, [b, blk] + kn + [pin]), (hinge_f, AX + 18.0)


band_f, hinge_front = band('CoverBandFront', -1.6, 7.6, True)
band_r, hinge_rear = band('CoverBandRear', 60.4, 69.6, False)


def lid(name, window):
    """Flip lid built closed at the origin facing -X (Godot), centred on
    the axis; the caller hangs it from its hinge and swings it open."""
    # Moulded rubber caps as on the real Aimpoint flip covers: a thick rolled
    # rim (17.6 mm radius, about 4 mm deep) standing proud of a stepped face,
    # not a flat disc. x < 0 is the outer face.
    if window:
        prof = [(0.0, 10.6 * M), (-0.9 * M, 11.0 * M), (-1.1 * M, 12.6 * M), (-0.7 * M, 14.2 * M), (-0.9 * M, 16.0 * M),
                (-0.4 * M, 17.2 * M), (0.6 * M, 17.6 * M), (2.6 * M, 17.6 * M), (3.3 * M, 17.1 * M), (3.4 * M, 15.8 * M),
                (3.4 * M, 10.6 * M)]
        o = wr.revolve(name, (0, 0, 0), (1, 0, 0), prof, RUB, seg=56, cap=False)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bnd = [e for e in bm.edges if e.is_boundary]
        bmesh.ops.bridge_loops(bm, edges=bnd)
        bm.to_mesh(o.data)
        bm.free()
        win = wr.cylinder('CoverWindowRear', (0.9 * M, 0, 0), (1.9 * M, 0, 0), 10.7 * M, WINDOW, seg=40)
    else:
        # solid front cap: raised centre boss, a sunk ring, then the rolled rim
        prof = [(-1.5 * M, 0.0), (-1.5 * M, 8.6 * M), (-1.3 * M, 9.6 * M), (-0.5 * M, 10.4 * M), (-0.4 * M, 12.6 * M),
                (-0.8 * M, 14.0 * M), (-1.1 * M, 15.8 * M), (-0.6 * M, 17.2 * M), (0.6 * M, 17.6 * M), (2.6 * M, 17.6 * M),
                (3.3 * M, 17.1 * M), (3.4 * M, 15.6 * M), (3.4 * M, 13.6 * M), (2.9 * M, 13.2 * M), (2.9 * M, 0.0)]
        o = wr.revolve(name, (0, 0, 0), (1, 0, 0), prof, RUB, seg=56)
        win = None
    tab = wr.box('tab', (0.0012, -0.0178, 0), (2.6 * M, 3.0 * M, 8.0 * M), RUB)
    wr.bevel(tab, width=0.0003, segments=2, angle=30)
    o = wr.join(name, [o, tab])
    return o, win


def hang(objs, hinge, closed_centre_f, angle_deg):
    """Move a lid from the origin to its closed place, then swing it about
    the hinge axis (Godot z) by angle_deg (positive = free edge to the rear)."""
    H = Vector(wr.cv(G(hinge[0], hinge[1], 0)))
    place = Matrix.Translation(wr.cv(G(closed_centre_f, AX, 0)))
    swing = Matrix.Translation(H) @ Matrix.Rotation(math.radians(-angle_deg), 4, 'Y') @ Matrix.Translation(-H)
    for o in objs:
        if o is None:
            continue
        o.matrix_world = swing @ place @ o.matrix_world
        wr.apply(o)


lid_f, _ = lid('CoverLidFront', False)
CLOSED = '--closed' in sys.argv      # comparison builds only (photo 200198_03 has the covers shut)
hang([lid_f], hinge_front, -4.6, 0.0 if CLOSED else -200.0)
lid_r, win_r = lid('CoverLidRear', True)
# the rear lid's plug faces forward onto its band: turn the build round
for o in (lid_r, win_r):
    o.matrix_world = Matrix.Rotation(math.pi, 4, 'Z')
    wr.apply(o)
hang([lid_r, win_r], hinge_rear, 73.0, 0.0 if CLOSED else 172.0)

# --------------------------------------------------------------- markings
marks, logos = [], []
LEFT, RIGHT, UPV = (0, 0, 1), (0, 0, -1), (0, 1, 0)
logos.append(wr.text_flat('l', 'AKARI', G(37.5, 31.5, HW), 5.2 * M, LOGO, LEFT, UPV, font_path=FONT_B, lift=0.00002, resolution=5))
marks.append(wr.text_flat('m', 'Micro A-2 2MOA # A0418827', G(36.0, 25.7, HW), 2.0 * M, ENGR, LEFT, UPV, font_path=FONT))
# intensity scale on the battery cap face: INTENSITY along the lower arc,
# a double-headed arrow under it, x (off) and - at its ends
face_c = G(BF, BY, -HW - 8.5 - 2.56)
letters = 'INTENSITY'
for i, ch in enumerate(letters):
    # angle a on the cap face seen from the right: 0 = toward the front
    # (the viewer's right), 90 = up; letters stand with their tops to the centre
    a = math.radians(238 + (302 - 238) * i / (len(letters) - 1))
    r = 8.9
    pos = (X(BF) - r * math.cos(a) * M, face_c[1] + r * math.sin(a) * M, face_c[2])
    marks.append(wr.text_flat('m', ch, pos, 2.2 * M, ENGR, RIGHT, (math.cos(a), -math.sin(a), 0), font_path=FONT_B))
arc = []
for k in range(14):
    a0 = math.radians(232 + (308 - 232) * k / 14)
    a1 = math.radians(232 + (308 - 232) * (k + 1) / 14)
    pts = []
    for a, rr in ((a0, 10.25), (a1, 10.25), (a1, 10.75), (a0, 10.75)):
        pts.append((rr * math.cos(a) * M, rr * math.sin(a) * M))
    arc.append(pts)
for a_end, d in ((232, -1), (308, 1)):
    a = math.radians(a_end)
    t = (-math.sin(a) * d, math.cos(a) * d)
    tip = ((10.5 * math.cos(a) + 1.1 * t[0]) * M, (10.5 * math.sin(a) + 1.1 * t[1]) * M)
    arc.append([((9.8 * math.cos(a)) * M, (9.8 * math.sin(a)) * M), tip, ((11.2 * math.cos(a)) * M, (11.2 * math.sin(a)) * M)])
# polys() lays (a, b) with a to the viewer's right; on the right side that is
# toward the front, which is what cos(a) > 0 means here
marks.append(wr.polys('m', arc, face_c, RIGHT, UPV, ENGR))
marks.append(wr.text_flat('m', 'x', (X(BF + 8.6), face_c[1] - 6.9 * M, face_c[2]), 2.0 * M, ENGR, RIGHT, UPV, font_path=FONT_B))
marks.append(wr.text_flat('m', '-', (X(BF - 8.6), face_c[1] - 6.9 * M, face_c[2]), 2.0 * M, ENGR, RIGHT, UPV, font_path=FONT_B))
# switch positions 0-12 on the smooth band of the rotary ring
for i in range(13):
    a = math.radians(95 + 290 * i / 12)
    rr = 13.32
    nrm = (-math.cos(a), math.sin(a), 0)       # radial, in the side plane
    pos = (X(BF) - rr * math.cos(a) * M, (BY + rr * math.sin(a)) * M, (-HW - 3.55) * M)
    marks.append(wr.text_flat('m', str(i), pos, 1.45 * M, ENGR, nrm, (0, 0, -1), font_path=FONT, lift=0.00004))
markings = wr.join('Markings', marks)
logo = wr.join('LogoMarking', logos)

housing.name = 'Housing'
parts = [housing, bore_liner, sight_base, elev, wind, ring, cap, spacer, lrp, nut, knob_t, lever,
         band_f, band_r, lid_f, lid_r, win_r, obj, ocu, reticle, markings, logo]
wr.to_optic_frame(parts)

lo, hi = wr.godot_bounds([o for o in parts if o.name != 'OpticGlassRear'])
sight_only = [housing, elev, wind, ring, cap, sight_base]
slo, shi = wr.godot_bounds(sight_only)
print('T2_TRIS', wr.tri_count(parts))
for o in parts:
    print('  PART', o.name, wr.tri_count([o]))
print('T2_SIZE_MM all (x=width, y=height above rail, z=length)', [round((hi[i] - lo[i]) * 1000, 2) for i in range(3)],
      'min y', round(lo[1] * 1000, 2), 'max y', round(hi[1] * 1000, 2))
print('T2_SIGHT_ONLY_MM', [round((shi[i] - slo[i]) * 1000, 2) for i in range(3)], 'published 41 x 36 x 68 (W x H x L)')
print('T2_AXIS_ABOVE_RAIL_MM', AX)

if '--no-bake' not in sys.argv:
    wr.bake_masks([housing, sight_base, elev, wind, ring, cap, spacer, lrp, knob_t, lever, band_f, band_r, lid_f, lid_r],
                  OUT_DIR / 'baked',
                  sizes={'Housing': 1024, 'Spacer': 1024, 'LRPBase': 1024, 'IntensityRing': 512, 'BatteryCap': 512,
                         'Lever': 512, 'SightBase': 512, 'CoverBandFront': 512, 'CoverBandRear': 512,
                         'CoverLidFront': 512, 'CoverLidRear': 512, 'ElevationCap': 256, 'WindageCap': 256,
                         'CrossBoltNut': 128, 'TensionKnob': 256}, samples=24, wear_radius=0.0005, ao_distance=0.008)
if '--out' in sys.argv:
    OUT = Path(sys.argv[sys.argv.index('--out') + 1])
wr.export(OUT, parts)
print('T2_EXPORTED', OUT)
