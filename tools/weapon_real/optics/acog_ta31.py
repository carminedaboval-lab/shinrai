"""TAKA / T4 PRISM: 4x32 fixed-power prism sight, real counterpart Trijicon
ACOG TA31F (4x32, red .223 BAC chevron, fibre optic + tritium) on its TA51
flattop thumbscrew mount.

Blender 5.2:
  blender --background --factory-startup --python tools/weapon_real/optics/acog_ta31.py [-- --no-bake]
Traced in millimetres from the calibrated maker photos in
tools/weapon_real/refs/photos/acog_ta31 (left and right sides at 6.01 px/mm,
scaled from the published 151.9 mm length) and checked against the spec sheet
(150 x 51 x 64 mm without mount, 4x, 32 mm objective, 38.1 mm eye relief).
Measurement only: no photo is shipped or textured. In-game maker marks replace
the real ones; the real name lives only in the scene metadata and docs.
"""
import sys, math
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import bpy, bmesh
from mathutils import Vector
import wr


class Frame:
    def __init__(self, s0):
        self.s0 = s0

    def P(self, s, y, z=0.0):
        return ((s - self.s0) / 1000.0, y / 1000.0, z / 1000.0)

    def X(self, s):
        return (s - self.s0) / 1000.0

    def XY(self, pts):
        return [self.P(s, y)[:2] for s, y in pts]


def arc(cx, cy, r, a0, a1, n=8):
    """Points on an arc, degrees, counter-clockwise from +x (s or z) toward +y."""
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def rrect(cx, cy, w, h, r, seg=4):
    return wr.rounded_rect(cx, cy, w, h, r, seg)


def side(F, name, pts, z0, z1, m):
    """Side-view outline (s, y) in mm extruded across z0..z1 mm."""
    return wr.extrude_xy(name, F.XY(pts), z0 / 1000.0, z1 / 1000.0, m)


def front(F, name, pts_zy, s0, s1, m):
    """Front-view outline (z, y) in mm extruded from station s0 to s1."""
    return wr.extrude_zy(name, [(z / 1000.0, y / 1000.0) for z, y in pts_zy], F.X(s0), F.X(s1), m)


def top(F, name, pts_sz, y0, y1, m):
    """Top-view outline (s, z) in mm extruded from height y0 to y1."""
    return wr.extrude_xz(name, [(F.X(s), z / 1000.0) for s, z in pts_sz], y0 / 1000.0, y1 / 1000.0, m)


def disc_z(F, name, s, y, z0, z1, r, m, seg=32, r1=None):
    """Cylinder whose axis runs across the sight (along z)."""
    return wr.cylinder(name, F.P(s, y, z0), F.P(s, y, z1), r / 1000.0, m, seg, None if r1 is None else r1 / 1000.0)


def disc_y(F, name, s, z, y0, y1, r, m, seg=32, r1=None):
    return wr.cylinder(name, F.P(s, y0, z), F.P(s, y1, z), r / 1000.0, m, seg, None if r1 is None else r1 / 1000.0)


def disc_x(F, name, y, z, s0, s1, r, m, seg=40, r1=None):
    return wr.cylinder(name, F.P(s0, y, z), F.P(s1, y, z), r / 1000.0, m, seg, None if r1 is None else r1 / 1000.0)


def lathe(F, name, prof, yc, m, zc=0.0, seg=48, cap=True):
    """Revolve a profile [(s, r)] about the line y = yc, z = zc (along the sight)."""
    rings = []
    for s, r in prof:
        rings.append([F.P(s, yc + r * math.cos(2 * math.pi * k / seg), zc + r * math.sin(2 * math.pi * k / seg)) for k in range(seg)])
    o = wr.loft(name, rings, m, cap=cap)
    wr.smooth(o, 40)
    return o


def lathe_axis(name, prof, centre, axis, m, seg=40):
    """Revolve [(t, r)] about an arbitrary axis through centre (Godot metres, mm profile)."""
    a = Vector(axis).normalized()
    u = a.orthogonal().normalized()
    v = a.cross(u)
    c = Vector(centre)
    rings = []
    for t, r in prof:
        rings.append([tuple(c + a * (t / 1000.0) + (u * math.cos(2 * math.pi * k / seg) + v * math.sin(2 * math.pi * k / seg)) * (r / 1000.0)) for k in range(seg)])
    o = wr.loft(name, rings, m)
    wr.smooth(o, 40)
    return o


def star(cx, cy, r_out, r_in, teeth, phase=0.0):
    """Knurl or torx outline: alternating outer/inner radius, rounded by 3 points per flank."""
    pts = []
    n = teeth * 4
    for i in range(n):
        a = 2 * math.pi * i / n + phase
        k = i % 4
        r = (r_out, r_out, r_in, r_in)[k]
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def torx(cx, cy, r):
    """Six-lobe socket outline of outer radius r."""
    pts = []
    for i in range(48):
        a = 2 * math.pi * i / 48
        rr = r * (0.80 + 0.20 * math.cos(6 * a))
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return pts


def hexagon(cx, cy, r, phase=0.0):
    return [(cx + r * math.cos(phase + math.pi / 3 * i), cy + r * math.sin(phase + math.pi / 3 * i)) for i in range(6)]


def tris(objs):
    total = 0
    per = {}
    for o in objs:
        n = 0
        for c in [o] + list(o.children_recursive):
            if c.type == 'MESH':
                n += sum(len(p.vertices) - 2 for p in c.data.polygons)
        per[o.name] = n
        total += n
    return total, per


def bbox_mm(objs):
    lo = [1e9] * 3
    hi = [-1e9] * 3
    for o in objs:
        for c in [o] + list(o.children_recursive):
            if c.type != 'MESH':
                continue
            for v in c.data.vertices:
                w = c.matrix_world @ v.co
                g = (w.x, w.z, -w.y)  # Godot x, y, z
                for i in range(3):
                    lo[i] = min(lo[i], g[i])
                    hi[i] = max(hi[i], g[i])
    return [round((hi[i] - lo[i]) * 1000, 1) for i in range(3)], [round(l * 1000, 1) for l in lo], [round(h * 1000, 1) for h in hi]


def glass_mat(name, color, alpha):
    m = wr.mat(name, color, 0.0, 0.04)
    bs = m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Alpha'].default_value = alpha
    try:
        m.surface_render_method = 'BLENDED'
    except Exception:
        pass
    try:
        m.blend_method = 'BLEND'
    except Exception:
        pass
    return m


def emissive_mat(name, color, strength=1.0, rough=0.4):
    m = wr.mat(name, color, 0.0, rough)
    bs = m.node_tree.nodes.get('Principled BSDF')
    try:
        bs.inputs['Emission Color'].default_value = (*color, 1)
        bs.inputs['Emission Strength'].default_value = strength
    except KeyError:
        pass
    return m

def txt(name, body, center, size, material, side=1, depth=0.00004, rotate=0.0, align='CENTER'):
    """wr.text with a coarse curve resolution: engraved letters a few mm high
    need 2-3 segments per curve, not Blender's default 12."""
    bpy.ops.object.text_add()
    o = bpy.context.object
    o.data.body = body
    o.data.size = size
    o.data.extrude = depth
    o.data.resolution_u = 2
    o.data.align_x = align
    o.data.align_y = 'CENTER'
    if side > 0:
        o.rotation_euler = (math.pi / 2, rotate, 0)
    else:
        o.rotation_euler = (math.pi / 2, -rotate, math.pi)
    o.location = wr.cv(center)
    bpy.ops.object.convert(target='MESH')
    o = bpy.context.object
    o.name = name
    wr.apply(o)
    o.data.materials.clear()
    o.data.materials.append(material)
    return o

def screw_head(name, centre, axis, r, h, m, seg=20):
    """Button head with a turned chamfer (no razor rim), axis pointing out."""
    return lathe_axis(name, [(0.0, r), (h * 0.6, r), (h, r * 0.86), (h, r * 0.3)], centre, axis, m, seg)


def lin(c):
    """sRGB albedo (as the finish table writes it) -> Blender linear factor."""
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c)


def conform(o, target, offset=0.00005):
    """Lay a flat marking onto a curved surface (shrinkwrap, then apply)."""
    m = o.modifiers.new('sw', 'SHRINKWRAP')
    m.target = target
    m.wrap_method = 'NEAREST_SURFACEPOINT'
    m.offset = offset
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def quad_face(name, corners, m):
    bm = bmesh.new()
    vs = [bm.verts.new(wr.cv(c)) for c in corners]
    bm.faces.new(vs)
    return wr._obj(name, bm, m)


# =================================================================== build ==
REPO = Path(__file__).resolve().parents[3]
OUT_DIR = REPO / 'assets/weapons/optics/acog_ta31'
OUT = OUT_DIR / 'taka_t4_geometry.glb'

# Photo frame (trijicon_TA31F_90.jpg / _270.jpg at 6.01 px/mm, mirrored so the
# objective is at s = 0): s = mm behind the front of the objective hood,
# yp = mm above the bottom of the TA51 mount. The rail top is 5.0 mm above
# the mount bottom (jaws under the Picatinny flanks): y = yp - 5.
S0 = 44.0          # middle of the mount: the optic's origin
YR = 5.0
AX = 46.0          # optical axis, yp (eyepiece 45.5, objective ring 46.6)
F = Frame(S0)


def Y(yp):
    return yp - YR


def sd(name, pts, z0, z1, m):
    return side(F, name, [(s, Y(y)) for s, y in pts], z0, z1, m)


def fr(name, pts, s0, s1, m):
    return front(F, name, [(z, Y(y)) for z, y in pts], s0, s1, m)


def P(s, yp, z=0.0):
    return F.P(s, Y(yp), z)


wr.reset()
M = {
    # Forged 7075, hard anodised matte black; the mount is the same alloy.
    'alu': wr.mat('T4 forged anodized aluminium', lin((0.105, 0.107, 0.11)), 0.2, 0.62),
    'mount': wr.mat('T4 mount anodized aluminium', lin((0.115, 0.117, 0.12)), 0.22, 0.58),
    'letter': wr.mat('T4 moulded lettering anodized', lin((0.15, 0.152, 0.156)), 0.2, 0.7),
    'steel': wr.mat('T4 blackened steel', lin((0.12, 0.122, 0.126)), 0.65, 0.45),
    'mark': wr.mat('T4 laser marking', lin((0.62, 0.63, 0.64)), 0.1, 0.6),
    'fiber': emissive_mat('T4 fiber optic red', lin((0.85, 0.06, 0.05)), 0.6, 0.35),
    'fiber_win': glass_mat('T4 fiber window glass', lin((0.92, 0.9, 0.9)), 0.28),
    # Objective/eyepiece coatings read blue-green in the maker photos.
    'glass': glass_mat('T4 OpticGlass coated', lin((0.35, 0.62, 0.58)), 0.18),
}

# --------------------------------------------------------------- housing ---
# Cross-section rings: a superellipse body (flat cheeks) whose upper half is
# raised into a gable ridge where the fibre window sits.
def foot_at(s):
    pts = [(0.0, 22.6), (2.8, 22.7), (18.0, 24.8), (30.0, 27.0), (84.6, 28.6), (120.0, 28.6)]
    for a, c in zip(pts[:-1], pts[1:]):
        if a[0] <= s <= c[0]:
            return a[1] + (c[1] - a[1]) * (s - a[0]) / (c[0] - a[0])
    return 28.6


def roof_at(s):
    return 71.8 - (s - 4.0) * 11.0 / 76.0


STATIONS = [  # s, yc, w, Rt, Rb, gable on
    (0.0, 46.6, 21.0, 18.0, 19.6, 1), (20.0, 46.6, 21.0, 17.8, 19.6, 1), (45.0, 46.6, 21.0, 17.0, 19.4, 1),
    (62.0, 46.4, 20.6, 15.6, 19.0, 1), (74.0, 46.2, 19.6, 14.2, 18.0, 1), (82.0, 46.0, 19.0, 14.6, 17.4, 1),
    (92.0, 46.0, 18.8, 15.0, 16.8, 0), (100.0, 46.0, 18.0, 15.2, 16.0, 0), (106.0, 46.0, 17.2, 15.2, 15.6, 0),
    (108.0, 46.0, 16.8, 15.0, 15.2, 0)]
N_RING = 48


def station(s):
    for a, b in zip(STATIONS[:-1], STATIONS[1:]):
        if a[0] <= s <= b[0]:
            t = (s - a[0]) / (b[0] - a[0])
            t = t * t * (3 - 2 * t)
            return [a[i] + (b[i] - a[i]) * t for i in range(1, 6)]
    return list(STATIONS[-1][1:])


def ring(s):
    yc, w, rt, rb, g = station(s)
    n = 3.0
    pts = []
    for k in range(N_RING):
        a = 2 * math.pi * k / N_RING
        c, sn = math.cos(a), math.sin(a)
        z = w * math.copysign(abs(c) ** (2 / n), c)
        R = rt if sn > 0 else rb
        y = yc + R * math.copysign(abs(sn) ** (2 / n), sn)
        if sn < 0 and s < 90.0:
            # Forged foot: the underside flows down into the integral base
            # (no web box), fading out where the turret block begins.
            fy = foot_at(s)
            fw = 11.0
            t = min(max((abs(z) - (fw - 7.0)) / 10.0, 0.0), 1.0)
            t = t * t * (3 - 2 * t)
            k = 1.0 if s < 78.0 else max(0.0, (90.0 - s) / 12.0)
            y = y + (min(y, fy + (y - fy) * t) - y) * k
        if sn > 0 and g > 0.01:
            gable = roof_at(s) - max(0.0, abs(z) - 3.8) * 1.15
            if gable > y:
                y += (gable - y) * g
        pts.append(P(s, y, z))
    return pts


stations = [i * 2.5 for i in range(int(108 / 2.5) + 1)] + [108.0]
housing = wr.loft('Housing', [ring(s) for s in stations], M['alu'])
wr.smooth(housing, 40)
# Integral base under the hood (its foot drops into the mount's top pocket).
BASE = [(1.5, 10.5), (1.5, 19.6), (3.0, 21.6), (8.0, 22.8), (16.0, 24.9), (24.0, 26.9), (40.0, 28.0), (84.6, 28.6), (86.5, 26.6), (86.5, 10.5)]
base_plate = sd('base_plate', BASE, -12.4, 12.4, M['alu'])
# Elevation boss on top, windage boss on the right, blind plug boss on the left.
e_boss = wr.cylinder('e_boss', P(92.0, 52.0), P(92.0, 63.6), 0.0098, M['alu'], 40)
w_boss = wr.cylinder('w_boss', P(87.0, 45.0, -8.0), P(87.0, 45.0, -16.6), 0.0100, M['alu'], 40)
l_boss = wr.cylinder('l_boss', P(89.0, 44.0, 8.0), P(89.0, 44.0, 17.4), 0.0068, M['alu'], 32)
wr.boolean(housing, [base_plate, e_boss, w_boss, l_boss], 'UNION')
# Raked front of the hood: the top overhangs the lens by about 19 mm.
rake = sd('rake', [(-10.0, 95.0), (3.0, 95.0), (3.0, 75.5), (22.0, 26.8), (1.5, 26.8), (1.5, 0.0), (-10.0, 0.0)], -40, 40, None)
bore = wr.cylinder('bore', P(-6.0, AX), P(30.0, AX), 0.0172, None, 48)
wr.boolean(housing, [rake, bore], 'DIFFERENCE')
# Lightening slot through the base under the hood (seen in the 3/4 photos).
slot = wr.extrude_xz('slot', [(F.X(s), z / 1000) for s, z in rrect(10.5, 0.0, 10.0, 6.0, 2.8, 4)], Y(8.0) / 1000, Y(26.0) / 1000)
wr.boolean(housing, slot, 'DIFFERENCE')
wr.bevel(housing, 0.0004, 3, 32)

# ------------------------------------------------------- eyepiece collar ---
# Lofted so its front flows out of the body tube (a forged boss, not a box).
cr = [[P(s, AX + yy, zz) for zz, yy in rrect(0.0, 0.0, w, h, r, 5)] for s, w, h, r in ((104.5, 30.0, 30.0, 13.0), (108.0, 34.0, 36.4, 9.0), (109.6, 35.0, 37.6, 8.0), (122.6, 35.0, 37.6, 8.0), (123.6, 33.8, 36.4, 8.0))]
collar = wr.loft('collar', cr, M['alu'])
wr.bevel(collar, 0.0006, 3, 30)
eyepiece = lathe(F, 'eyepiece_tube', [(121.5, 15.2), (139.6, 15.2), (140.4, 15.7), (145.6, 15.7), (146.4, 16.2), (150.9, 16.2),
                                       (151.9, 15.3), (151.9, 12.7), (150.9, 12.1), (148.6, 12.1)], Y(AX), M['alu'], 0.0, 48)
tabs = []
for sg in (1, -1):
    t = sd('tab', rrect(135.6, 46.4, 9.0, 6.4, 1.2, 3), sg * 14.0, sg * 17.6, M['alu'])
    wr.bevel(t, 0.0003, 2, 30)
    tabs.append(t)
eye = wr.join('Eyepiece', [collar, eyepiece] + tabs)

# ---------------------------------------------------------------- turrets --
def knurl_y(name, s, z, y0, y1, r_out, r_in, teeth=40):
    return wr.extrude_xz(name, [(F.X(p), q / 1000) for p, q in star(s, z, r_out, r_in, teeth)],
                         Y(y0) / 1000, Y(y1) / 1000, M['alu'])


def knurl_z(name, s, yp, z0, z1, r_out, r_in, teeth=40):
    return wr.extrude_xy(name, [(F.X(p), Y(q) / 1000) for p, q in star(s, yp, r_out, r_in, teeth)], z0 / 1000, z1 / 1000, M['alu'])


turret = []
# Elevation cap (top): two knurled bands, a plain groove, chamfered flat top.
turret += [knurl_y('e_kn1', 92.0, 0.0, 63.4, 65.6, 10.6, 10.15), knurl_y('e_kn2', 92.0, 0.0, 66.4, 68.6, 10.6, 10.15)]
turret.append(lathe_axis('e_cap', [(0.0, 9.9), (5.4, 9.9), (5.6, 10.2), (10.1, 10.2), (11.1, 9.3), (11.1, 3.0)], P(92.0, 63.4), (0, 1, 0), M['alu'], 48))
# Windage cap (right side), same construction about the cross axis.
turret += [knurl_z('w_kn1', 87.0, 45.0, -16.4, -18.6, 11.0, 10.55), knurl_z('w_kn2', 87.0, 45.0, -19.4, -21.6, 11.0, 10.55)]
turret.append(lathe_axis('w_cap', [(0.0, 10.3), (5.4, 10.3), (5.6, 10.6), (8.1, 10.6), (9.1, 9.7), (9.1, 3.0)], P(87.0, 45.0, -16.4), (0, 0, -1), M['alu'], 48))
# Blind plug on the left, smooth with a shallow coin slot.
plug = lathe_axis('l_plug', [(0.0, 6.2), (7.3, 6.2), (8.1, 5.5), (8.1, 2.0)], P(89.0, 44.0, 17.2), (0, 0, 1), M['alu'], 32)
wr.boolean(plug, sd('plug_slot', rrect(89.0, 44.0, 1.4, 8.0, 0.5, 2), 24.7, 26.0, None), 'DIFFERENCE')
turret.append(plug)
turrets = wr.join('Turrets', turret)

# ------------------------------------------------------------ fibre optic --
COVER = [(2.4, 73.6), (3.6, 75.0), (79.0, 64.1), (80.6, 63.0), (80.6, 60.4), (4.4, 70.6), (2.4, 71.4)]
cover = sd('FiberWindow', COVER, -4.6, 4.6, M['fiber_win'])
wr.bevel(cover, 0.0003, 3, 30)
FIB = [(6.0, 72.6), (77.6, 62.4), (77.6, 60.8), (6.0, 71.0)]
fiber = sd('FiberOptic', FIB, -2.6, 2.6, M['fiber'])
wr.bevel(fiber, 0.00015, 2, 30)
# Black end block at the front of the window (holds the fibre's open end).
fcap = sd('fiber_end', rrect(3.6, 73.4, 3.4, 3.4, 1.0, 3), -4.0, 4.0, M['alu'])
wr.bevel(fcap, 0.0002, 2, 30)
fend = wr.cylinder('fiber_tip', P(1.6, 73.4), P(2.2, 73.4), 0.0008, M['fiber'], 12)
fiber = wr.join('FiberOptic', [fiber, fend])
housing = wr.join('Housing', [housing, fcap])

# ------------------------------------------------------------ TA51 mount ---
MOUNT = [(0.0, 1.0), (0.0, 13.2), (1.0, 14.2), (87.0, 14.2), (88.0, 13.2), (88.0, 1.0), (87.0, 0.0), (1.0, 0.0)]
mount = sd('mount_body', MOUNT, -13.0, 13.0, M['mount'])
CH = [(-10.75, 5.3), (10.75, 5.3), (10.75, 3.6), (8.15, 1.0), (8.15, -1.0), (-8.15, -1.0), (-8.15, 1.0), (-10.75, 3.6)]
pocket = sd('pocket', [(1.2, 10.4), (86.8, 10.4), (86.8, 15.0), (1.2, 15.0)], -12.5, 12.5, None)
wr.boolean(mount, [fr('channel', CH, -5.0, 95.0, None), pocket], 'DIFFERENCE')
wr.bevel(mount, 0.0004, 3, 30)
# The base sits in the pocket: refill the pocket around it as a lip.
# Cross-bolt recoil lugs: 60 mm apart on the 10 mm slot pitch, sitting in the
# 5.23 mm slots no deeper than the 3.0 mm slot floor (y = -2.9 at the bottom).
LUGS = (16.0, 76.0)
KY = 4.3           # thumbscrew / cross-bolt axis, yp (0.7 mm below the rail top)
lug_bars = [fr('recoil_lug', rrect(0.0, 4.3, 16.0, 2.0, 0.5, 2), s - 2.0, s + 2.0, M['steel']) for s in LUGS]
for o in lug_bars:
    wr.bevel(o, 0.0002, 2, 30)
mount = wr.join('Mount', [mount] + lug_bars)

thumbs = []
for s in LUGS:
    kn = knurl_z('kn', s, KY, 13.0, 20.6, 9.5, 9.05, 44)
    wr.set_material(kn, M['steel'])
    face = lathe_axis('kface', [(0.0, 8.6), (0.8, 8.6), (1.4, 7.6), (1.4, 3.6), (2.2, 3.0), (2.2, 0.5)], P(s, KY, 20.6), (0, 0, 1), M['steel'], 32)
    wing = sd('wing', [(s - 7.0, KY - 0.5), (s - 1.5, KY - 1.2), (s + 1.5, KY - 1.2), (s + 7.0, KY - 0.5), (s + 7.0, KY + 0.5), (s + 1.5, KY + 1.2), (s - 1.5, KY + 1.2), (s - 7.0, KY + 0.5)],
              21.6, 23.4, M['steel'])
    wing.rotation_euler = (0, 0, 0)
    wr.bevel(wing, 0.00025, 2, 30)
    # Turn the wing about the knob axis (they sit at different angles).
    ang = math.radians(-28.0 if s < 40 else 34.0)
    c = wr.cv(P(s, KY, 22.5))
    from mathutils import Matrix
    wing.data.transform(Matrix.Translation(c) @ Matrix.Rotation(ang, 4, wr.cv((0, 0, 1)) - wr.cv((0, 0, 0))) @ Matrix.Translation(-c))
    shaft = wr.cylinder('shaft', P(s, KY, -13.6), P(s, KY, 13.0), 0.0022, M['steel'], 20)
    bolt = lathe_axis('xbolt', [(0.0, 3.8), (0.7, 3.8), (1.1, 3.3), (1.1, 1.0)], P(s, KY, -13.0), (0, 0, -1), M['steel'], 24)
    thumbs += [kn, face, wing, shaft, bolt]
thumbs = wr.join('Thumbscrews', thumbs)

# ---------------------------------------------------------------- screws ---
screws = []
for z in (-13.0, 13.0):
    for yp in (AX + 14.2, AX - 14.2):
        h = lathe_axis('collar_screw', [(0.0, 2.1), (0.8, 2.1), (1.2, 1.8), (1.2, 0.6)], P(123.6, yp, z), (1, 0, 0), M['steel'], 16)
        wr.boolean(h, wr.extrude_zy('hx', [(a / 1000, Y(b) / 1000) for a, b in hexagon(z, yp, 0.8)], F.X(124.2), F.X(125.2)), 'DIFFERENCE')
        screws.append(h)
screws = wr.join('Screws', screws)

# -------------------------------------------------------------- markings ---
# In-game maker TAKA. Right side: raised moulded TAKA / T4 on the hood cheek
# and the model strip on the lower ledge (as the real logo side). Left side:
# laser-white 2D code, serial and tritium notice; raised MADE IN JAPAN.
marks = []
yc, w = station(54.0)[0], station(54.0)[1]
for body, sp, yp, size in (('TAKA', 54.0, 49.4, 0.0062), ('T4', 56.0, 42.8, 0.0058)):
    t = txt('logo_' + body, body, P(sp, yp, -(w + 0.05)), size, M['letter'], -1, 0.00030)
    marks.append(t)
strip = txt('strip', 'T4X32.BAC.223', P(67.0, 31.4, -22.0), 0.0019, M['letter'], -1, 0.0)
conform(strip, housing, 0.00006)
marks.append(strip)
# Left: 14 x 14 data-matrix code (finder L on two edges, clock on the others).
code = []
cs = 0.5
cx0, cy0 = 63.4, 49.2
seed = 0x5EED
for i in range(14):
    for j in range(14):
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        on = (i == 0) or (j == 0) or (j == 13 and i % 2 == 0) or (i == 13 and j % 2 == 1) or (0 < i < 13 and 0 < j < 13 and (seed >> 16) & 1)
        if on:
            s0, y0 = cx0 + i * cs, cy0 + j * cs
            code.append(quad_face('cell', [P(s0, y0, 22.5), P(s0 + cs, y0, 22.5), P(s0 + cs, y0 + cs, 22.5), P(s0, y0 + cs, 22.5)], M['mark']))
code = wr.join('code', code)
conform(code, housing, 0.00008)
marks.append(code)
for body, yp, size in (('S/N TK431207', 47.2, 0.0016), ('TAKA T4X32  CONTAINS TRITIUM (H-3)', 44.6, 0.00115),
                       ('THE OWNER IS EXEMPT FROM ANY', 43.0, 0.00115), ('REGULATORY RESPONSIBILITY', 41.4, 0.00115),
                       ('TAKA OPTICAL WORKS  KOBE JAPAN', 39.8, 0.00115)):
    t = txt('mk', body, P(66.8, yp, 22.5), size, M['mark'], 1, 0.0)
    conform(t, housing, 0.00009)
    marks.append(t)
made = txt('made', 'MADE IN JAPAN', P(69.0, 31.0, 22.0), 0.0019, M['letter'], 1, 0.0)
conform(made, housing, 0.00006)
marks.append(made)
markings = wr.join('Markings', marks)

# ------------------------------------------------------------------ glass --
g_front = disc_x(F, 'OpticGlass_Front', Y(AX), 0.0, 29.4, 30.4, 17.3, M['glass'], 48)
g_rear = disc_x(F, 'OpticGlass_Rear', Y(AX), 0.0, 148.4, 149.2, 12.2, M['glass'], 40)

objs = [housing, eye, turrets, fiber, cover, mount, thumbs, screws, markings, g_front, g_rear]
names = ['Housing', 'Eyepiece', 'Turrets', 'FiberOptic', 'FiberWindow', 'Mount', 'Thumbscrews', 'Screws', 'Markings', 'OpticGlass_Front', 'OpticGlass_Rear']
for o, n in zip(objs, names):
    o.name = n
    o.data.name = n
total, per = tris(objs)
size, lo, hi = bbox_mm(objs)
print('T4 TRIS', total, per)
print('T4 BBOX mm (L x H x W)', size, 'lo', lo, 'hi', hi, 'published 151.9 (with TA51) x 75 (measured, with mount) x 51')
opt = [o for o in objs if o.name not in ('Mount', 'Thumbscrews')]
print('T4 OPTIC ONLY BBOX mm', bbox_mm(opt)[0], 'published 150 x 64 x 51 (spec sheet, without mount)')
print('T4 SIGHT LINE y mm above rail', Y(AX), 'rear lens s', 148.8, 'objective s', 29.9)
if '--no-bake' not in sys.argv:
    wr.bake_masks([o for o in objs if o.name in ('Housing', 'Eyepiece', 'Turrets', 'Mount', 'Thumbscrews', 'Screws')], OUT_DIR / 'baked',
                  sizes={'Housing': 2048, 'Eyepiece': 1024, 'Turrets': 512, 'Mount': 1024, 'Thumbscrews': 512, 'Screws': 256}, samples=16)
if '--blend' in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).resolve().parent / 'acog_ta31.blend'))
OUT_DIR.mkdir(parents=True, exist_ok=True)
wr.export(OUT, objs)
print('EXPORTED', OUT)
