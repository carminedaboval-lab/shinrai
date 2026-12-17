"""TAKA / R3 MINI DOT = Trijicon RMR Type 2 Adjustable LED (RM06, 3.25 MOA).

Blender 5.2:
  blender --background --factory-startup --python tools/weapon_real/optics/rmr.py -- [--no-bake]

Sizes are the published ones (tools/weapon_real/refs/photos/rmr/specs.json):
45.72 long, 27.94 wide (30.0 across the brightness-button covers), 25.4 high,
22 x 16 mm window. The outlines are traced from Trijicon's turntable photos in
the same folder (left 270 at 54.3 px/mm, right 90 at 55.8 px/mm, top at
54.0 px/mm; heights rescaled by 25.4/28.9 because the camera sits about 7.5 deg
above the axis). No photo is used as a texture.

Built in the weapon frame (-X forward, +Y up, +Z left, origin on the mounting
face under the middle of the sight), turned into the optic-scene frame
(+Z forward, +X left) just before export. Real-world marks are replaced with
in-game ones in the same places and styles (TAKA, the in-game maker shared with
the T4 PRISM / ACOG, where the maker's triangle is, model code where RM06 is, serial and data-matrix plate).
"""
import sys, math
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import bpy, bmesh
from mathutils import Vector, Matrix
import wr

REPO = Path(__file__).resolve().parents[3]
OUT_DIR = REPO / 'assets/weapons/optics/rmr'
OUT = OUT_DIR / 'rmr_geometry.glb'
M = 0.001
L, W, H = 45.72, 27.94, 25.4
BASE_TOP = 9.7           # top of the base behind the hood (near top edge, photo 90)
WIN_W, WIN_H, WIN_BOT = 22.0, 16.0, 5.6
AXIS_Y = WIN_BOT + WIN_H / 2   # dot centred in the window: 13.6 mm
FONT = 'C:/Windows/Fonts/arial.ttf'
FONT_B = 'C:/Windows/Fonts/arialbd.ttf'


def X(f):
    """mm from the front face of the hood -> Godot x (metres, -X forward)."""
    return (f - L / 2) * M


def G(f, y, z):
    return (X(f), y * M, z * M)


wr.reset()
# Blender base colours are linear; Godot shows them as sRGB (0.019 -> ~0.15).
# Near-black hard anodise (the maker photos read about sRGB 50-60 on white).
ANOD = wr.mat('TAKA hard anodised', (0.0115, 0.012, 0.0128), 0.25, 0.6)
ANOD_DIAL = wr.mat('TAKA dial anodised', (0.014, 0.0145, 0.015), 0.3, 0.5)
# Black-oxide screws: dark, satin, never bright.
SCREW = wr.mat('TAKA black oxide screw', (0.016, 0.016, 0.017), 0.45, 0.5)
POLY = wr.mat('TAKA emitter polymer', (0.012, 0.012, 0.013), 0.0, 0.5)
LED = wr.mat('TAKA emitter lens', (0.25, 0.02, 0.015), 0.0, 0.15)
ENGR = wr.mat('TAKA engraving', (0.52, 0.52, 0.5), 0.0, 0.62)
# Dichroic lens coat: amber-gold reflection (the game shader adds the blue-violet shift).
GLASS = wr.mat('TAKA lens glass', (0.85, 0.6, 0.28), 0.0, 0.05)
RETI = wr.mat('TAKA reticle glass', (0.9, 0.9, 0.9), 0.0, 0.05)
for g in (GLASS, RETI):
    bs = g.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Alpha'].default_value = 0.08
    g.surface_render_method = 'BLENDED'

# --------------------------------------------------------------------- body
# Side silhouette (f mm from the hood front, y mm), traced from photo 270 and
# checked against 90: raked hood front, flat hood top 8-15.5, sloped hood
# back, base top at 9.7 (heights = photo silhouette minus the 3.5 mm of top surface the\n# raised camera adds), rounded rear top edge.
SIDE = [(0.7, 0.0), (0.0, 0.8), (0.0, 2.6), (0.3, 8.0), (0.6, 13.0), (1.0, 16.0), (1.6, 18.6), (2.5, 20.9),
        (3.6, 22.8), (4.9, 24.1), (6.3, 24.9), (7.8, 25.3), (9.0, H), (15.6, H), (16.4, 25.1), (17.0, 24.2), (17.6, 22.4),
        (18.2, 20.4), (19.0, 18.1), (20.0, 15.7), (21.0, 13.4), (22.0, 11.5), (23.0, 10.4), (24.2, 9.85),
        (25.2, BASE_TOP), (42.6, BASE_TOP), (43.6, 9.4), (44.4, 8.6), (45.1, 7.4), (L, 6.2), (L, 0.8), (L - 0.7, 0.0)]
body = wr.extrude_xy('Body', [(X(f), y * M) for f, y in SIDE], -W / 2 * M, W / 2 * M, ANOD)


def rrect_fz(f0, f1, hw, rf, rr, n=6):
    """Top-view outline (x, z) with front corner radius rf and rear rr."""
    pts = []
    for cf, cz, r, a0 in ((f1 - rr, -hw + rr, rr, -90), (f1 - rr, hw - rr, rr, 0),
                          (f0 + rf, hw - rf, rf, 90), (f0 + rf, -hw + rf, rf, 180)):
        for s in range(n + 1):
            a = math.radians(a0 + 90 * s / n)
            pts.append((X(cf + r * math.cos(a)), (cz + r * math.sin(a)) * M))
    return pts


top = wr.extrude_xz('top_cut', rrect_fz(0.0 - 0.01, L + 0.01, W / 2, 2.0, 2.8), -1 * M, 30 * M)
wr.boolean(body, top, 'INTERSECT')

# Front/rear-view outline: near-vertical sides, rounded top corners, and the
# saddle (concave) hood top seen in the front and rear photos: 1.5 mm dip.
# The hood sides carry about 2.2 deg of forging draft above the base (the rear
# photo measures 27.7 mm across at mid height, 26.2 mm 4 mm under the top).
DRAFT = math.tan(math.radians(2.2))
DRAFT_Y0, CORNER_Y = 11.0, H - 2.2


def side_z(y):
    """|z| of the hood side face at height y (mm)."""
    return W / 2 - max(0.0, min(y, CORNER_Y) - DRAFT_Y0) * DRAFT


front = []
for i in range(13):
    z = -9.0 + 18.0 * i / 12
    front.append((z * M, (H - 1.5 * (1 - (z / 9.0) ** 2) ** 2) * M))
zc = side_z(CORNER_Y)
outline = []
for i in range(9):        # left top corner, from the saddle end down the side
    a = math.pi / 2 * i / 8
    outline.append(((9.0 + (zc - 9.0) * math.sin(a)) * M, (CORNER_Y + 2.2 * math.cos(a)) * M))
outline += [(W / 2 * M, DRAFT_Y0 * M), (W / 2 * M, -1 * M), (-W / 2 * M, -1 * M), (-W / 2 * M, DRAFT_Y0 * M)]
for i in range(9):
    a = math.pi / 2 * (8 - i) / 8
    outline.append(((-9.0 - (zc - 9.0) * math.sin(a)) * M, (CORNER_Y + 2.2 * math.cos(a)) * M))
outline += front[1:-1]
fv = wr.extrude_zy('front_cut', list(reversed(outline)), X(-1), X(L + 1))
wr.boolean(body, fv, 'INTERSECT')


def arch(f0, f1, inset=0.0, name='win'):
    """Window tunnel along x: flat bottom, straight sides, arched top."""
    hw = WIN_W / 2 - inset
    bot = WIN_BOT + inset
    side_top = 17.2 - inset * 0.3
    top_y = WIN_BOT + WIN_H - inset
    sag = top_y - side_top
    R = (hw * hw + sag * sag) / (2 * sag)
    cy = top_y - R
    pts = [(-hw + 1.4, bot), (hw - 1.4, bot)]
    for s in range(1, 4):
        a = math.pi / 2 * s / 3
        pts.append((hw - 1.4 + 1.4 * math.sin(a), bot + 1.4 - 1.4 * math.cos(a)))
    pts.append((hw, side_top))
    a_end = math.asin(hw / R)
    for s in range(1, 14):
        a = a_end - 2 * a_end * s / 14
        pts.append((R * math.sin(a), cy + R * math.cos(a)))
    pts.append((-hw, side_top))
    for s in range(0, 3):
        a = math.pi / 2 * s / 3
        pts.append((-hw + 1.4 - 1.4 * math.cos(a), bot + 1.4 - 1.4 * math.sin(a)))
    return pts


win = wr.extrude_zy('win_cut', [(z * M, y * M) for z, y in arch(0, 0)], X(-1.0), X(17.5))
# Behind the hood the window's arch carries on through the sloped back of
# the hood (the upper part only); below the base top the sight line runs in
# a narrow emitter trough, necked by the two screw counterbores and
# square-ended at the LED (top photo).
win_b = wr.extrude_zy('win_b', [(z * M, y * M) for z, y in arch(0, 0)], X(17.0), X(22.5))
wr.boolean(win_b, wr.box('keep', G(19.75, 20.0, 0.0), (7 * M, 20.4 * M, 30 * M)), 'INTERSECT')
tr = [(17.0, -7.0), (21.0, -6.6), (29.3, -6.5)]
for s in range(1, 4):
    a = -math.pi / 2 + math.pi / 2 * s / 4
    tr.append((29.3 + 2.0 * math.cos(a), -4.5 + 2.0 * math.sin(a)))
tr += [(31.3, -4.5), (31.3, 4.5)]
for s in range(1, 4):
    a = math.pi / 2 * s / 4
    tr.append((29.3 + 2.0 * math.cos(a), 4.5 + 2.0 * math.sin(a)))
tr += [(29.3, 6.5), (21.0, 6.6), (17.0, 7.0)]
trough = wr.extrude_xz('trough_cut', [(X(f), z * M) for f, z in tr], WIN_BOT * M, 30 * M)
# the trough only opens to the sky behind the slope (f > 21); in front of
# that it stays under the arch
wr.boolean(trough, wr.box('keep', G(26.0, 15.0, 0.0), (10.6 * M, 32 * M, 20 * M)), 'INTERSECT')
TL = [(16.5, -11.0), (22.0, -11.0), (23.0, -9.9), (23.7, -7.6), (24.8, -6.6), (24.8, 6.6), (23.7, 7.6), (23.0, 9.9), (22.0, 11.0), (16.5, 11.0)]
trough_low = wr.extrude_xz('trough_low', [(X(f), z * M) for f, z in TL], WIN_BOT * M, 10.9 * M)
SF, SZ = 26.0, 9.3        # mounting screws: f and |z| (top photo)
EF, EZ = 39.7, 0.2        # elevation adjuster
cutters = [win, win_b, trough, trough_low]
for zs in (-1, 1):
    cutters.append(wr.cylinder('cb', G(SF, 6.0, zs * SZ), G(SF, 30, zs * SZ), 3.5 * M, seg=28))
    cutters.append(wr.cylinder('th', G(SF, -1, zs * SZ), G(SF, 7.0, zs * SZ), 1.9 * M, seg=20))
    # blind cross hole low on each side behind the button cover (photos 270/90)
    cutters.append(wr.cylinder('sh', G(30.5, 4.8, zs * (W / 2 + 1)), G(30.5, 4.8, zs * (W / 2 - 3.5)), 1.8 * M, seg=20))
    # relief notch on the bottom edge just behind the button cover
    cutters.append(wr.box('notch', G(25.5, 0.6, zs * (W / 2)), (8.0 * M, 3.4 * M, 1.6 * M)))
# dial pockets
cutters.append(wr.cylinder('wp', G(37.0, 4.6, -(W / 2 - 0.7)), G(37.0, 4.6, -(W / 2 + 1)), 3.45 * M, seg=32))
cutters.append(wr.cylinder('ep', G(EF, BASE_TOP - 0.7, EZ), G(EF, BASE_TOP + 1, EZ), 3.35 * M, seg=32))
wr.boolean(body, cutters)
wr.bevel(body, width=0.00036, segments=3, angle=30)

# ----------------------------------------------------- brightness buttons
# Brightness-button cover outline traced from photo 270 at 20 px/mm.
PAD = [(2.6, 1.4), (21.6, 1.4), (21.8, 2.4), (20.6, 7.0), (18.3, 12.5), (15.8, 17.4), (13.6, 19.6), (9.4, 20.5),
       (6.0, 20.1), (4.4, 18.9), (3.4, 15.0), (2.4, 3.0)]
BTN = (10.5, 10.5)


def smooth_outline(pts, r=1.6, n=4):
    """Round every corner of a polygon with a fillet of radius r."""
    out = []
    k = len(pts)
    for i in range(k):
        p0, p1, p2 = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % k])
        a, b = (p0 - p1), (p2 - p1)
        la, lb = a.length, b.length
        rr = min(r, la * 0.45, lb * 0.45)
        a.normalize(); b.normalize()
        s, e = p1 + a * rr, p1 + b * rr
        for t in range(n + 1):
            u = t / n
            q = s * (1 - u) ** 2 + p1 * 2 * u * (1 - u) + e * u * u
            out.append((q.x, q.y))
    return out


def offset_poly(pts, d):
    """Inset a convex-ish closed outline by d (mm)."""
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    s = 1.0 if area > 0 else -1.0
    out = []
    k = len(pts)
    for i in range(k):
        p0, p1, p2 = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % k])
        e0, e1 = (p1 - p0).normalized(), (p2 - p1).normalized()
        n0, n1 = Vector((-e0.y, e0.x)) * s, Vector((-e1.y, e1.x)) * s
        n = (n0 + n1)
        n = n.normalized() if n.length > 1e-9 else n0
        c = max(n.dot(n0), 0.3)
        q = p1 + n * (d / c)
        out.append((q.x, q.y))
    return out


pad_pts = smooth_outline(PAD, 2.4, 4)
plateau_pts = offset_poly(pad_pts, 1.1)
parts = []
for zs, name, sign in ((1, 'ButtonCoverLeft', '+'), (-1, 'ButtonCoverRight', '-')):
    z_in, z_out = zs * (W / 2 - 0.15), zs * 14.5
    pad = wr.extrude_xy(name, [(X(f), y * M) for f, y in pad_pts], min(z_in, z_out) * M, max(z_in, z_out) * M, ANOD)
    wr.bevel(pad, width=0.0002, segments=3, angle=30)
    # the cover's raised centre (the photos show a stepped inner outline)
    pl = wr.extrude_xy(name + 'Plateau', [(X(f), y * M) for f, y in plateau_pts], min(zs * 14.3, zs * 14.68) * M,
                       max(zs * 14.3, zs * 14.68) * M, ANOD)
    wr.bevel(pl, width=0.00016, segments=3, angle=30)
    btn = wr.revolve(name + 'Btn', G(BTN[0], BTN[1], zs * 14.68), (0, 0, zs),
                     [(-0.2 * M, 4.0 * M), (0.05 * M, 4.0 * M), (0.14 * M, 3.8 * M), (0.16 * M, 3.5 * M), (0.16 * M, 0.0)],
                     ANOD, seg=40)
    bars = [wr.box('bar', G(BTN[0], BTN[1], zs * 14.9), (5.4 * M, 1.15 * M, 0.2 * M))]
    if sign == '+':
        bars.append(wr.box('bar', G(BTN[0], BTN[1], zs * 14.9), (1.15 * M, 5.4 * M, 0.2 * M)))
    if len(bars) == 2:
        wr.boolean(bars[0], bars[1], 'UNION')
        bars = bars[:1]
    for b in bars:
        wr.bevel(b, width=0.00012, segments=2, angle=30)
    pad = wr.join(name, [pad, pl, btn] + bars)
    parts.append(pad)

# ---------------------------------------------------------------- dials
def dial(name, centre, axis, r, slot_angle):
    """Slotted adjuster screw, face 0.15 mm under the surface."""
    d = wr.revolve(name, centre, axis, [(-0.75 * M, r * M), (-0.25 * M, r * M), (-0.15 * M, (r - 0.15) * M), (-0.15 * M, 0.0)],
                   ANOD_DIAL, seg=36)
    # slot: a box across the face, turned in the face plane
    s = wr.box('slot', (0, 0, 0), (2 * r * M * 1.1, 1.6 * M, 1.0 * M))
    # orient: box long axis X, thin Y, depth Z (Godot) -> into the face
    w = wr.cv(axis).normalized()
    up = Vector((0, 0, 1)) if abs(w.z) < 0.9 else Vector((0, 1, 0))
    u = up.cross(w).normalized()
    v = w.cross(u)
    rot = Matrix.Rotation(slot_angle, 3, w)
    R = Matrix((rot @ u, rot @ v, w)).transposed().to_4x4()
    s.matrix_world = Matrix.Translation(wr.cv(centre)) @ R
    wr.apply(s)
    wr.boolean(d, s)
    wr.bevel(d, width=0.00008, segments=2, angle=30)
    return d


wind = dial('WindageDial', G(37.0, 4.6, -W / 2), (0, 0, -1), 3.2, math.radians(72))
elev = dial('ElevationDial', G(EF, BASE_TOP, EZ), (0, 1, 0), 3.1, math.radians(-68))
parts += [wind, elev]

# ------------------------------------------------- mounting screws (fitted)
screws = []
for zs in (-1, 1):
    c = G(SF, 6.0, zs * SZ)
    hd = wr.revolve('scr', c, (0, 1, 0), [(0.0, 2.7 * M), (2.6 * M, 2.7 * M), (3.0 * M, 2.35 * M), (3.0 * M, 0.0)], SCREW, seg=28)
    hexp = [(1.44 * math.cos(math.pi / 3 * k + 0.4), 1.44 * math.sin(math.pi / 3 * k + 0.4)) for k in range(6)]
    sock = wr.extrude_xz('sock', [(X(SF) + a * M, zs * SZ * M + b * M) for a, b in hexp], 7.2 * M, 10 * M)
    wr.boolean(hd, sock)
    wr.bevel(hd, width=0.00006, segments=2, angle=30)
    screws.append(hd)
    shank = wr.cylinder('shank', G(SF, 0.3, zs * SZ), G(SF, 6.05, zs * SZ), 1.7 * M, SCREW, seg=16)
    screws.append(shank)
mscrews = wr.join('MountScrews', screws)
parts.append(mscrews)

# ------------------------------------------------------- emitter (LED)
em = wr.box('Emitter', G(29.8, WIN_BOT + 1.1, 0.0), (2.4 * M, 2.2 * M, 4.2 * M), POLY)
wr.bevel(em, width=0.0001, segments=2, angle=30)
led = wr.revolve('led', G(28.6, WIN_BOT + 1.35, 0.0), (-1, 0, 0), [(0.0, 0.55 * M), (0.12 * M, 0.55 * M), (0.2 * M, 0.3 * M), (0.2 * M, 0.0)], LED, seg=16)
emitter = wr.join('Emitter', [em, led])
parts.append(emitter)

# ------------------------------------------------------------ the lens
# A thick (2.4 mm) tempered doublet seated in the hood, leaning back about
# 10 deg at the top as in the 3/4 photos; reflective coating seen cyan.
lens_pts = arch(0, 0, inset=0.35)
lens = wr.extrude_zy('LensCoated', [(z * M, y * M) for z, y in lens_pts], X(9.0), X(11.4), GLASS)
# meniscus: both faces bowed forward on a 60 mm sphere (the 3/4 photos show
# the curved top edge of the lens), so the lens reads as an optic, not a pane
bm = bmesh.new()
bm.from_mesh(lens.data)
bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 0.004], cuts=3, use_grid_fill=True)
for v in bm.verts:
    gz, gy = -v.co.y / M, v.co.z / M - AXIS_Y
    v.co.x -= (60.0 - math.sqrt(max(60.0 ** 2 - gz * gz - gy * gy, 0.0))) * M
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.to_mesh(lens.data)
bm.free()
piv = wr.cv(G(10.2, AXIS_Y, 0.0))
lens.matrix_world = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(10), 4, 'Y') @ Matrix.Translation(-piv)
wr.apply(lens)
wr.bevel(lens, width=0.0001, segments=2, angle=40)
# Reticle carrier: the eye-side face of the lens (the dot is collimated, so
# only its outline matters). Its name is what the viewmodels look for.
ret_pts = arch(0, 0, inset=0.5)
bm = bmesh.new()
vs = [bm.verts.new(wr.cv(G(13.2, y, z))) for z, y in reversed(ret_pts)]
bm.faces.new(vs)
bmesh.ops.triangulate(bm, faces=bm.faces)
me = bpy.data.meshes.new('OpticGlassRear')
bm.to_mesh(me)
bm.free()
reticle = bpy.data.objects.new('OpticGlassRear', me)
bpy.context.collection.objects.link(reticle)
reticle.data.materials.append(RETI)

# --------------------------------------------------------------- markings
marks = []
LEFT, RIGHT, UP = (0, 0, 1), (0, 0, -1), (0, 1, 0)
zl, zr = W / 2, -W / 2
DN = (0, DRAFT, 1)        # normals of the drafted hood sides
DNR = (0, DRAFT, -1)
marks.append(wr.text_flat('m', 'PATENT', G(8.9, 22.6, side_z(22.6)), 2.05 * M, ENGR, DN, UP, font_path=FONT, spacing=1.12))
marks.append(wr.text_flat('m', 'MADE IN', G(24.4, 5.75, zl), 1.85 * M, ENGR, LEFT, UP, font_path=FONT, spacing=1.12))
marks.append(wr.text_flat('m', 'JAPAN', G(24.4, 3.85, zl), 1.85 * M, ENGR, LEFT, UP, font_path=FONT, spacing=1.12))
# maker's mark where the real logo triangle sits: the TAKA word mark (same
# in-game maker as the T4 PRISM) over the model name, no device
marks.append(wr.text_flat('m', 'TAKA', G(38.6, 6.3, zl), 2.7 * M, ENGR, LEFT, UP, font_path=FONT_B, spacing=1.1))
marks.append(wr.text_flat('m', 'R3', G(38.6, 3.3, zl), 1.85 * M, ENGR, LEFT, UP, font_path=FONT, spacing=1.12))
# right side: model code on the hood, data matrix, serial, windage scale
marks.append(wr.text_flat('m', 'TR03', G(9.3, 23.1, -side_z(23.1)), 2.0 * M, ENGR, DNR, UP, font_path=FONT, spacing=1.08))
marks.append(wr.text_flat('m', '3.25MOA', G(9.3, 21.4, -side_z(21.4)), 1.8 * M, ENGR, DNR, UP, font_path=FONT, spacing=1.08))
marks.append(wr.text_flat('m', '261140', G(25.5, 1.25, zr + 0.8), 1.75 * M, ENGR, RIGHT, UP, font_path=FONT, spacing=1.08))
import random
rnd = random.Random(3105)
cells, n, cs = [], 12, 4.0 / 12
for i in range(n):
    for j in range(n):
        on = (i == 0) or (j == 0) or (i == n - 1 and j % 2 == 0) or (j == n - 1 and i % 2 == 1)
        if not (i in (0, n - 1) or j in (0, n - 1)):
            on = rnd.random() < 0.5
        if on:
            cells.append(((i - n / 2) * cs * M, (j - n / 2) * cs * M, (i + 1 - n / 2) * cs * M, (j + 1 - n / 2) * cs * M))
marks.append(wr.quads('m', cells, G(24.8, 4.7, zr), RIGHT, UP, ENGR))


def tick_ring(centre, normal, up, r0, r1, count, a_from=0.0, a_to=360.0, w=0.17):
    rects = []
    polys = []
    for k in range(count):
        a = math.radians(a_from + (a_to - a_from) * k / (count - (0 if a_to - a_from >= 359 else 1)))
        c, s = math.cos(a), math.sin(a)
        p = [(r0 * c - w / 2 * -s, r0 * s - w / 2 * c), (r1 * c - w / 2 * -s, r1 * s - w / 2 * c),
             (r1 * c + w / 2 * -s, r1 * s + w / 2 * c), (r0 * c + w / 2 * -s, r0 * s + w / 2 * c)]
        polys.append([(x * M, y * M) for x, y in p])
    return wr.polys('m', polys, centre, normal, up, ENGR)


marks.append(tick_ring(G(37.0, 4.6, zr), RIGHT, UP, 3.7, 4.2, 21, -60, 240))
marks.append(wr.text_flat('m', 'R', G(41.9, 6.6, zr), 1.7 * M, ENGR, RIGHT, UP, font_path=FONT))


def arc_arrow(centre, normal, up, r, a0, a1, w=0.2, head=0.7):
    polys = []
    n = 10
    for k in range(n):
        t0 = math.radians(a0 + (a1 - a0) * k / n)
        t1 = math.radians(a0 + (a1 - a0) * (k + 1) / n)
        polys.append([((r - w / 2) * math.cos(t0) * M, (r - w / 2) * math.sin(t0) * M),
                      ((r + w / 2) * math.cos(t0) * M, (r + w / 2) * math.sin(t0) * M),
                      ((r + w / 2) * math.cos(t1) * M, (r + w / 2) * math.sin(t1) * M),
                      ((r - w / 2) * math.cos(t1) * M, (r - w / 2) * math.sin(t1) * M)])
    t = math.radians(a1)
    d = 1 if a1 > a0 else -1
    tip = ((r * math.cos(t) - d * head * math.sin(t)) * M, (r * math.sin(t) + d * head * math.cos(t)) * M)
    polys.append([((r - head * 0.55) * math.cos(t) * M, (r - head * 0.55) * math.sin(t) * M), tip,
                  ((r + head * 0.55) * math.cos(t) * M, (r + head * 0.55) * math.sin(t) * M)])
    return wr.polys('m', polys, centre, normal, up, ENGR)


# windage arrow sweeps down the rear side of the dial (seen from the right the
# rear is on the left of the dial)
marks.append(arc_arrow(G(37.0, 4.6, zr), RIGHT, UP, 5.3, 168, 226))
# top: elevation scale, "1 CLICK = 1 MOA", UP arrow
marks.append(tick_ring(G(EF, BASE_TOP, EZ), UP, (-1, 0, 0), 3.65, 4.5, 17, 130, 380))
marks.append(wr.text_flat('m', '1 CLICK = 1 MOA', G(33.5, BASE_TOP, 0.0), 2.05 * M, ENGR, UP, (-1, 0, 0), font_path=FONT, spacing=1.12))
marks.append(wr.text_flat('m', 'UP', G(36.6, BASE_TOP, -5.1), 2.4 * M, ENGR, UP, (-1, 0, 0), font_path=FONT_B))
marks.append(arc_arrow(G(EF, BASE_TOP, EZ), UP, (-1, 0, 0), 5.1, 40, 122))
markings = wr.join('Markings', marks)

objs = [body] + parts + [lens, reticle, markings]
wr.to_optic_frame(objs)

lo, hi = wr.godot_bounds([o for o in objs if o.name not in ('OpticGlassRear',)])
size = [round((hi[i] - lo[i]) * 1000, 2) for i in range(3)]
body_lo, body_hi = wr.godot_bounds([body])
print('RMR_TRIS', wr.tri_count(objs))
for o in objs:
    print('  PART', o.name, wr.tri_count([o]))
print('RMR_SIZE_MM (x=width incl. buttons, y=height, z=length)', size,
      'published W 30.0 (27.94 body) H 25.4 L 45.72; body only',
      [round((body_hi[i] - body_lo[i]) * 1000, 2) for i in range(3)])
print('RMR_SIGHT_AXIS_MM', AXIS_Y)

if '--no-bake' not in sys.argv:
    wr.bake_masks([body, parts[0], parts[1], wind, elev, mscrews], OUT_DIR / 'baked',
                  sizes={'Body': 1024, 'ButtonCoverLeft': 512, 'ButtonCoverRight': 512, 'WindageDial': 256,
                         'ElevationDial': 256, 'MountScrews': 256}, samples=24, wear_radius=0.0005, ao_distance=0.006)
if '--blend' in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(sys.argv[-1]) if sys.argv[-1].endswith('.blend') else OUT_DIR / 'rmr.blend'))
wr.export(OUT, objs)
print('RMR_EXPORTED', OUT)
