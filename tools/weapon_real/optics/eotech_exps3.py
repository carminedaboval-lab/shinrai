"""HOTARU / HX3 HOLO: holographic sight, real counterpart EOTech HWS EXPS3-0
(68 MOA ring + 1 MOA dot, CR123, side buttons, QD lever base raised 7 mm).

Blender 5.2:
  blender --background --factory-startup --python tools/weapon_real/optics/eotech_exps3.py [-- --no-bake]
Traced in millimetres from the calibrated maker photos in
tools/weapon_real/refs/photos/eotech_exps3 (left side 17.53 px/mm, front and
rear 5.75 px/mm, right side by proportion) and checked against the published
96.5 x 58.4 x 73.7 mm. Measurement only: no photo is shipped or textured.
In-game maker marks replace the real ones; the real name lives only in the
scene metadata and docs.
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

def flat_dot(F, name, s, y, z, r, m, facing, n=6):
    """Single-face painted dot on a side face (facing = +1 left, -1 right)."""
    bm = bmesh.new()
    vs = [bm.verts.new(wr.cv(F.P(s + r * math.cos(2 * math.pi * i / n), y + r * math.sin(2 * math.pi * i / n), z))) for i in range(n)]
    f = bm.faces.new(vs)
    f.normal_update()
    # Godot +Z is Blender -Y.
    if (f.normal.y < 0) != (facing > 0):
        f.normal_flip()
    o = wr._obj(name, bm, m)
    return o


def move(o, d):
    """Translate an object by a Godot-space offset in mm and apply."""
    o.location = o.location + wr.cv((d[0] / 1000.0, d[1] / 1000.0, d[2] / 1000.0))
    wr.apply(o)
    return o


# =================================================================== build ==
REPO = Path(__file__).resolve().parents[3]
OUT_DIR = REPO / 'assets/weapons/optics/eotech_exps3'
OUT = OUT_DIR / 'hotaru_hx3_geometry.glb'

# Photo frame (eotech_exps3_clear_ls_2048.png at 17.53 px/mm, front to the
# left): s = mm behind the front of the battery housing, yp = mm above the
# bottom of the base clamp. The rail top sits 5.0 mm above the clamp bottom
# (the jaws hook under the Picatinny flanks), so y = yp - 5.
S0 = 58.5          # middle of the rail clamp: the optic's origin
YR = 5.0
F = Frame(S0)


def Y(yp):
    return yp - YR


def sd(name, pts, z0, z1, m):
    return side(F, name, [(s, Y(y)) for s, y in pts], z0, z1, m)


def fr(name, pts, s0, s1, m):
    return front(F, name, [(z, Y(y)) for z, y in pts], s0, s1, m)


def dz(name, s, yp, z0, z1, r, m, seg=32, r1=None):
    return disc_z(F, name, s, Y(yp), z0, z1, r, m, seg, r1)


def lin(c):
    """sRGB albedo (as the finish table writes it) -> Blender linear factor."""
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c)


wr.reset()
M = {

    # Matte black hard anodising, the same albedo as the A2's housing (the maker photos read near
    # black). It was sRGB 0.15, which lit the whole rear face up as a pale grey slab when aimed.
    'alu': wr.mat('HX hard anodized aluminium', lin((0.105, 0.107, 0.11)), 0.22, 0.6),
    'alu_dark': wr.mat('HX window frame anodized', lin((0.07, 0.071, 0.074)), 0.2, 0.55),
    'rubber': wr.mat('HX button rubber', lin((0.075, 0.076, 0.078)), 0.0, 0.85),
    'rubber_mark': wr.mat('HX button paint grey', lin((0.30, 0.31, 0.32)), 0.0, 0.7),
    'steel': wr.mat('HX blackened steel', lin((0.11, 0.112, 0.116)), 0.65, 0.45),
    'mark': wr.mat('HX laser marking', lin((0.58, 0.59, 0.60)), 0.1, 0.62),
    # The rear cover's maker mark is moulded into the black plate (rear photo): it shows by its
    # sheen, not as pale ink. Pale, it read as a big logo box in the middle of the aimed view.
    'mould': wr.mat('HX rear cover marking moulded', lin((0.15, 0.153, 0.158)), 0.15, 0.38),
    'dots': wr.mat('HX index paint white', lin((0.80, 0.80, 0.78)), 0.0, 0.6),
    'yellow': wr.mat('HX label paint yellow', lin((0.86, 0.72, 0.05)), 0.0, 0.5),
    'black': wr.mat('HX label paint black', lin((0.03, 0.03, 0.03)), 0.0, 0.55),
    'lanyard': wr.mat('HX lanyard steel', lin((0.20, 0.20, 0.21)), 0.85, 0.35),
    # Holographic window: thin hard-coated plates with a faint green-gold cast
    # (the real EXPS3 window reads gold-green in reflection, near clear through).
    # Through the window the real sight is near neutral with a faint cool cast;
    # the earlier olive (0.70, 0.74, 0.46) at 10 % turned the whole view khaki in game.
    # A pale albedo is lit like paint: at 7 % it laid a milky blue-grey veil over the view (aimed at
    # night the window read ~3x brighter than the street behind it, the zombie barely visible).
    # Glass passes light, it does not scatter it: a dark cool tint only takes ~8 % of the light
    # away, as the real window does, and keeps its sharp reflections (roughness 0.04).
    'glass': glass_mat('HX OpticGlass coated', lin((0.035, 0.045, 0.05)), 0.08),
}

# ------------------------------------------------------------------- hood ---
# Wrap-around aluminium hood: a U band over the window, ears down both sides.
HOOD_SIDE = [(31.0, 44.0), (34.6, 46.6), (37.8, 49.8), (39.7, 53.6), (40.8, 57.6), (41.3, 62.0), (41.5, 71.6),
             (42.0, 73.0), (43.0, 73.7), (82.0, 73.7), (83.0, 73.1), (83.3, 72.0), (83.0, 66.0), (83.4, 60.0),
             (84.9, 55.2), (87.6, 51.2), (91.2, 48.4), (93.8, 46.6), (95.3, 44.0)]
# The right ear lies flush with the body's right face (the adjuster legends
# run across the joint); the left ear stops short of the thicker button panel.
outer = arc(24.5 - 7.0, 73.7 - 7.0, 7.0, 0, 90, 6) + arc(-23.05 + 7.0, 73.7 - 7.0, 7.0, 90, 180, 6)
inner = arc(-21.0 + 5.0, 71.6 - 5.0, 5.0, 180, 90, 6) + arc(22.4 - 5.0, 71.6 - 5.0, 5.0, 90, 0, 6)
U = [(24.5, 45.3)] + outer + [(-23.05, 45.3), (-21.0, 45.3)] + inner + [(22.4, 45.3)]
hood = fr('Hood', U, 28.0, 98.0, M['alu'])
hood_cut = sd('hood_side', HOOD_SIDE, -30, 30, None)
wr.boolean(hood, hood_cut, 'INTERSECT')
wr.bevel(hood, 0.00035, 3, 30)

# -------------------------------------------------------------- main body ---
BODY_SIDE = [(26.0, 14.6), (26.0, 39.6), (26.6, 42.4), (28.4, 44.4), (31.0, 45.6), (95.5, 45.6), (95.5, 12.6),
             (94.6, 11.0), (66.5, 10.9), (63.8, 11.6), (60.8, 13.4), (58.6, 14.6)]
body = sd('body_lower', BODY_SIDE, -23.0, 25.2, M['alu'])
# Elevation (rear) and windage (front) adjuster wells in the right side.
DIALS = [(70.0, 31.4), (39.6, 26.0)]
wells = [dz('well', s, y, -26.0, -20.6, 10.2, None, 36) for s, y in DIALS]
# Cross-bolt pocket low on the right side and the button guard well on the left.
pocket = sd('xbolt_pocket', rrect(48.5, 8.4, 30.0, 8.6, 4.2, 5), -24.0, -21.0, None)
# The window's clear opening runs through the housing to the rear face, so nothing of the body
# stands in the bottom of the window as the eye looks through it (the rear photo: the frame's
# lower border is the top of the rear face).
wr.boolean(body, wells + [fr('win_through', rrect(0.0, 53.6, 31.1, 22.6, 3.0, 5), 40.0, 97.0, None)], 'DIFFERENCE')
wr.bevel(body, 0.0004, 3, 30)
# Window frame: a rounded-rectangle tube under the hood, open front and rear.
# Window measured on the maker's rear photo (eotech_exps3_br.png, 5.41 px/mm from the 58.4 mm
# width and 73.7 mm height): 30.9 x 22.4 mm clear, centre 53.6 mm above the base bottom, frame
# 39.7 mm wide with its top 69.1 mm up, 2.4 mm under the hood band. Retailers quote 1.20 x 0.85 in.
# (It was 30.5 x 21.6 centred 1.7 mm higher, which made the housing under it read taller.)
WIN_C, WIN_W, WIN_H = 53.6, 30.9, 22.4
frame = fr('frame', rrect(0.0, WIN_C, 39.6, 31.0, 5.0, 5), 42.4, 82.9, M['alu'])
wr.boolean(frame, fr('win', rrect(0.0, WIN_C, WIN_W, WIN_H, 3.0, 5), 40.0, 86.0, None), 'DIFFERENCE')
# Rear lip of the frame: a 1.2 mm raised bezel the eye looks through.
bezel = fr('bezel', rrect(0.0, WIN_C, 35.5, 27.0, 4.0, 5), 82.9, 83.8, M['alu'])
wr.boolean(bezel, fr('win2', rrect(0.0, WIN_C, WIN_W, WIN_H, 3.0, 5), 80.0, 86.0, None), 'DIFFERENCE')
for o in (frame, bezel):
    wr.bevel(o, 0.0003, 2, 30)
    wr.set_material(o, M['alu_dark'])
# Rear cover plate (holds the laser diode module): screws at its corners.
rear = fr('rear_cover', rrect(0.0, 26.0, 39.5, 28.0, 3.0, 4), 95.3, 96.0, M['alu'])
wr.bevel(rear, 0.0003, 2, 30)
body = wr.join('Body', [body, frame, bezel, rear])

# ------------------------------------------------------- battery housing ---
# Transverse CR123 tube: D-shaped side, cap on the right.
BATT = arc(14.2, 28.0, 14.0, 90, 270, 14) + [(29.5, 14.0), (29.5, 42.0)]
batt = sd('BatteryHousing', BATT, -23.0, 26.2, M['alu'])
wr.bevel(batt, 0.0008, 4, 30)
# Lanyard boss on the top rear of the housing (the cap's tether anchors here).
boss = dz('lanyard_boss', 27.0, 42.4, -23.0, -20.5, 1.6, M['alu'], 16)
batt = wr.join('BatteryHousing', [batt, boss])

# ----------------------------------------------------------- battery cap ---
cap_ring = wr.extrude_xy('cap_ring', [(F.X(s), Y(y) / 1000.0) for s, y in star(12.6, 28.0, 12.3, 11.75, 30)], -0.0279, -0.0230, M['alu'])
cap_face = dz('cap_face', 12.6, 28.0, -27.8, -29.2, 10.6, M['alu'], 32, 10.2)
slot = sd('coin_slot', rrect(12.6, 28.0, 1.7, 17.0, 0.6, 2), -29.8, -28.5, None)
plus = [sd('plus_a', rrect(7.4, 29.0, 4.0, 0.9, 0.3, 2), -29.8, -28.9, None),
        sd('plus_b', rrect(7.4, 29.0, 0.9, 4.0, 0.3, 2), -29.8, -28.9, None)]
wr.boolean(cap_face, [slot] + plus, 'DIFFERENCE')
wr.bevel(cap_face, 0.00015, 2, 40)
# Tether: thin braided wire from the cap's rim to the boss on the housing.
pts = [F.P(19.5 + 8.5 * math.cos(math.radians(a)), Y(42.0 + 6.5 * math.sin(math.radians(a))), -24.6) for a in range(180, -1, -15)]
wire = []
for a, b in zip(pts[:-1], pts[1:]):
    wire.append(wr.cylinder('wire', a, b, 0.00045, M['lanyard'], 6))
cap = wr.join('BatteryCap', [cap_ring, cap_face] + wire)

# ----------------------------------------------------------------- base ---
BASE_SIDE = [(22.6, 0.4), (22.6, 14.6), (58.6, 14.6), (61.0, 13.2), (64.0, 11.4), (66.5, 10.9), (94.6, 10.9),
             (94.6, 1.0), (93.6, 0.0), (23.6, 0.0)]
base = sd('base_body', BASE_SIDE, -22.0, 24.2, M['alu'])
# MIL-STD-1913 channel: the jaws hook under the rail's 45-degree flanks.
CH = [(-10.75, 5.3), (10.75, 5.3), (10.75, 3.6), (8.15, 1.0), (8.15, -1.0), (-8.15, -1.0), (-8.15, 1.0), (-10.75, 3.6)]
channel = fr('channel', CH, 20.0, 97.0, None)
lever_slot = sd('lever_slot', rrect(44.4, 10.8, 15.2, 6.0, 2.6, 3), 22.4, 30.0, None)
wr.boolean(base, [channel, pocket, lever_slot], 'DIFFERENCE')
wr.bevel(base, 0.0004, 3, 30)
# Recoil lug across the channel (sits in a rail slot) and the cross bolt.
lug = fr('recoil_lug', rrect(0.0, 4.4, 16.0, 2.0, 0.5, 2), 46.6, 51.6, M['steel'])
xbolt = dz('xbolt', 48.5, 8.4, 22.5, -23.6, 4.3, M['steel'], 20)
xhead = dz('xbolt_head', 48.5, 8.4, -22.0, -23.8, 4.4, M['steel'], 20)
wr.boolean(xhead, sd('hex', hexagon(48.5, 8.4, 2.2), -25.0, -22.9, None), 'DIFFERENCE')
wr.bevel(xhead, 0.00015, 2, 40)
for o in (lug, xbolt):
    wr.bevel(o, 0.0002, 2, 30)
# No block on the rear face over the rail: the maker's rear photo (eotech_exps3_br.png) shows only
# the plate's lower edge and the rail channel there. The small step past the rear face in the side
# photo (s 94-97) is the bottom screws' bosses, not a nut. A 12 x 7 mm black block stood here, dead
# centre under the window in the aimed view.
base = wr.join('Base', [base, lug, xbolt, xhead])

# -------------------------------------------------------------- QD lever ---
# Throw lever lying along the base's left side: tab at the front, pivot aft.
# The tab (front, low) is what the thumb pushes; the arm lies in a slot cut
# into the base side and turns the cross shaft at its rear pivot.
tab = sd('lever_tab', rrect(31.8, 6.6, 10.6, 9.8, 1.8, 3), 23.6, 28.8, M['alu'])
wr.boolean(tab, sd('tab_grip', rrect(27.6, 6.6, 2.2, 6.0, 0.9, 3), 28.1, 29.6, None), 'DIFFERENCE')
wr.bevel(tab, 0.0004, 3, 30)
arm = sd('lever_arm', rrect(44.2, 10.8, 13.6, 4.4, 2.0, 3), 22.8, 24.0, M['alu'])
wr.bevel(arm, 0.0003, 2, 30)
lever = wr.join('QDLever', [tab, arm])
pivot = dz('lever_pivot', 49.0, 10.8, 23.0, 24.6, 1.8, M['steel'], 18)
wr.boolean(pivot, sd('pivot_hex', hexagon(49.0, 10.8, 0.9), 24.0, 25.2, None), 'DIFFERENCE')
wr.bevel(pivot, 0.00012, 2, 40)
lever = wr.join('QDLever', [lever, pivot])

# --------------------------------------------------------------- buttons ---
# Left side: NV button in a round guard, down/up buttons in a shared guard.
nv_guard = lathe_axis('nv_guard', [(0.0, 8.6), (0.6, 8.6), (0.9, 8.25), (0.9, 5.35), (0.6, 5.0), (0.0, 5.0)], F.P(82.6, Y(37.0), 25.0), (0, 0, 1), M['alu'], 32)
dn_guard = sd('btn_guard', rrect(78.0, 22.0, 28.6, 14.0, 3.6, 5), 25.0, 25.9, M['alu'])
wr.boolean(dn_guard, [sd('hole', rrect(c, 21.8, 10.6, 9.6, 1.2, 3), 25.2, 26.5, None) for c in (72.2, 84.2)], 'DIFFERENCE')
wr.bevel(dn_guard, 0.0003, 1, 30)
nv = dz('nv_button', 82.6, 37.0, 25.0, 26.3, 4.6, M['rubber'], 40, 4.2)
wr.bevel(nv, 0.0003, 3, 30)
btns = [nv]
for c, up in ((72.2, False), (84.2, True)):
    b = sd('btn', rrect(c, 21.8, 9.8, 8.8, 1.0, 2), 25.0, 26.1, M['rubber'])
    wr.bevel(b, 0.0003, 2, 30)
    k = 1 if up else -1
    arrow = [(c - 1.3, 21.8 - 2.6 * k), (c + 1.3, 21.8 - 2.6 * k), (c + 1.3, 21.8 + 0.2 * k), (c + 3.0, 21.8 + 0.2 * k),
             (c, 21.8 + 3.0 * k), (c - 3.0, 21.8 + 0.2 * k), (c - 1.3, 21.8 + 0.2 * k)]
    if not up:
        arrow = list(reversed(arrow))
    a = sd('arrow', arrow, 25.9, 26.25, M['rubber_mark'])
    btns += [b, a]
nv_txt = txt('nv_txt', 'NV', F.P(82.6, Y(37.0), 26.32), 0.0036, M['rubber_mark'], 1, 0.00012)
buttons = wr.join('Buttons', [nv_guard, dn_guard, nv_txt] + btns)

# ------------------------------------------------------- adjuster knobs ---
knobs = []
for s, y in DIALS:
    k = dz('knob', s, y, -20.4, -22.3, 7.4, M['alu'], 32)
    wr.bevel(k, 0.0002, 2, 30)
    bar = sd('slot_bar', rrect(s, y, 9.6, 2.8, 1.1, 3), -22.2, -23.4, M['alu'])
    wr.bevel(bar, 0.0002, 2, 30)
    # Index pip on the bar end (the zero mark).
    pip = dz('pip', s, y - 3.6, -22.2, -22.6, 0.55, M['dots'], 10)
    knobs += [k, bar, pip]
knobs = wr.join('AdjusterKnobs', knobs)

# ---------------------------------------------------------------- screws ---
screws = []
for s, y in ((33.6, 18.6), (58.0, 18.6)):
    ring = dz('cbore', s, y, 25.0, 25.35, 4.4, M['alu'], 32)
    head = screw_head('head', F.P(s, Y(y), 25.0), (0, 0, 1), 3.2, 1.1, M['steel'])
    wr.boolean(head, sd('hexsock', hexagon(s, y, 1.25), 25.6, 26.6, None), 'DIFFERENCE')
    screws += [ring, head]
for s, y, z0, z1 in ((88.0, 16.6, -23.0, -24.2),):
    head = screw_head('torx_head', F.P(s, Y(y), z0), (0, 0, -1), 3.2, 1.2, M['steel'])
    wr.boolean(head, sd('torx', torx(s, y, 1.45), -24.8, -23.6, None), 'DIFFERENCE')
    screws.append(head)
# Rear cover and base screws, seen from behind.
for z, yp in ((-14.5, 35.6), (14.5, 35.6)):
    h = screw_head('rear_screw', F.P(95.9, Y(yp), z), (1, 0, 0), 2.5, 0.7, M['steel'], 16)
    # Phillips cross recess, as on the maker's rear cover screws.
    wr.boolean(h, [wr.extrude_zy('rs_x', [(a / 1000, Y(b) / 1000) for a, b in rrect(z, yp, w, hh, 0.12, 1)], F.X(96.15), F.X(97.0)) for w, hh in ((3.0, 0.62), (0.62, 3.0))], 'DIFFERENCE')
    screws.append(h)
for z, yp in ((-14.5, 6.2), (14.5, 6.2)):
    h = screw_head('base_screw', F.P(94.6, Y(yp), z), (1, 0, 0), 2.8, 1.0, M['steel'], 16)
    wr.boolean(h, [wr.extrude_zy('bs_x', [(a / 1000, Y(b) / 1000) for a, b in rrect(z, yp, w, hh, 0.12, 1)], F.X(95.1), F.X(96.2)) for w, hh in ((3.4, 0.7), (0.7, 3.4))], 'DIFFERENCE')
    screws.append(h)
screws = wr.join('Screws', screws)

# ------------------------------------------------------------- markings ---
# In-game maker HOTARU: a rounded box mark (ring-and-dot device) above the
# word, laser-etched pale grey on both hood ears where the real one carries
# its maker's mark; DOWN / RIGHT with arrows and index dots by the
# adjusters; a yellow laser-class label on the left; mark on the rear cover.
marks = []
for sgn in (1, -1):
    z = (24.5 if sgn > 0 else 23.05) * sgn + 0.01 * sgn
    zz = (z, z + 0.12 * sgn) if sgn > 0 else (z + 0.12 * sgn, z)
    box = sd('logo_box', rrect(60.8, 60.8, 11.0, 8.4, 1.6, 4), zz[0], zz[1], M['mark'])
    wr.boolean(box, sd('logo_in', rrect(60.8, 60.8, 9.0, 6.4, 0.9, 4), zz[0] - 1, zz[1] + 1, None), 'DIFFERENCE')
    ringm = dz('logo_ring', 60.8, 60.8, zz[0], zz[1], 2.5, M['mark'], 32)
    wr.boolean(ringm, dz('logo_ring_in', 60.8, 60.8, zz[0] - 1, zz[1] + 1, 1.75, None, 32), 'DIFFERENCE')
    dot = dz('logo_dot', 60.8, 60.8, zz[0], zz[1], 0.65, M['mark'], 16)
    word = txt('logo_word', 'HOTARU', F.P(60.8, Y(53.9), z), 0.0024, M['mark'], sgn, 0.0001)
    marks += [box, ringm, dot, word]
# Right-side adjuster legends and index dots (painted white).
for (s, y), word, ang in ((DIALS[0], 'DOWN', 62.0), (DIALS[1], 'RIGHT', 62.0)):
    t = txt('adj_word', word, F.P(s + 11.8, Y(y + 11.4), -23.02), 0.0023, M['dots'], -1, 0.0001, math.radians(ang))
    marks.append(t)
    shaft = sd('arrow_shaft', rrect(s + 14.8, y - 1.0, 0.8, 5.6, 0.3, 2), -23.15, -22.95, M['dots'])
    head = sd('arrow_head', [(s + 13.6, y + 1.6), (s + 16.0, y + 1.6), (s + 14.8, y + 3.6)], -23.15, -22.95, M['dots'])
    marks += [shaft, head]
    for i in range(30):
        a = 2 * math.pi * i / 30
        marks.append(flat_dot(F, 'index', s + 12.3 * math.cos(a), Y(y + 12.3 * math.sin(a)), -23.03, 0.34, M['dots'], -1))
# Laser-class label (left side, between the screws and the NV guard).
lab = sd('label', rrect(62.6, 38.2, 22.8, 10.2, 0.6, 2), 25.2, 25.32, M['black'])
lab_y = sd('label_y', rrect(61.4, 38.2, 19.4, 8.8, 0.3, 2), 25.3, 25.38, M['yellow'])
tri = sd('label_tri', [(53.0, 34.6), (58.2, 34.6), (55.6, 39.4)], 25.36, 25.42, M['black'])
wr.boolean(tri, sd('label_tri_in', [(53.9, 35.1), (57.3, 35.1), (55.6, 38.3)], 25.3, 25.5, None), 'DIFFERENCE')
arrow_lab = sd('label_arrow', [(72.6, 34.0), (73.4, 34.0), (73.4, 40.6), (74.0, 40.6), (73.0, 42.4), (72.0, 40.6), (72.6, 40.6)], 25.36, 25.42, M['black'])
l1 = txt('label_l1', 'CLASS 1 LASER PRODUCT', F.P(64.1, Y(40.9), 25.4), 0.00125, M['black'], 1, 0.00004)
l2 = txt('label_l2', 'IEC 60825-1:2014', F.P(64.1, Y(37.4), 25.4), 0.00105, M['black'], 1, 0.00004)
marks += [lab, lab_y, tri, arrow_lab, l1, l2]
# Rear cover: maker mark, model and serial (moulded/etched, low contrast).
rbox = wr.extrude_zy('rear_box', [(a / 1000, Y(b) / 1000) for a, b in rrect(0.0, 29.8, 8.0, 6.4, 1.2, 4)], F.X(96.0), F.X(96.12), M['mould'])
wr.boolean(rbox, wr.extrude_zy('rear_box_in', [(a / 1000, Y(b) / 1000) for a, b in rrect(0.0, 29.8, 6.6, 5.0, 0.7, 4)], F.X(95.8), F.X(96.4)), 'DIFFERENCE')
marks.append(rbox)
rt = txt('rear_word', 'HX3', (0.0, Y(23.6) / 1000.0, 0.0), 0.0022, M['mould'], 1, 0.0001)
# Turn the side-reading text to face the rear (+X): Blender Rz = Godot Ry.
rt.rotation_euler = (0, 0, math.radians(90))
wr.apply(rt)
rt.location = wr.cv((F.X(96.06), 0.0, 0.0))
wr.apply(rt)
marks.append(rt)
markings = wr.join('Markings', marks)

# ---------------------------------------------------------------- glass ---
g_front = fr('OpticGlass_Front', rrect(0.0, WIN_C, WIN_W + 1.6, WIN_H + 1.6, 3.6, 5), 45.0, 46.2, M['glass'])
g_rear = fr('OpticGlass_Rear', rrect(0.0, WIN_C, WIN_W + 1.6, WIN_H + 1.6, 3.6, 5), 80.2, 81.4, M['glass'])

objs = [hood, body, batt, cap, base, lever, buttons, knobs, screws, markings, g_front, g_rear]
names = ['Hood', 'Body', 'BatteryHousing', 'BatteryCap', 'Base', 'QDLever', 'Buttons', 'AdjusterKnobs', 'Screws', 'Markings', 'OpticGlass_Front', 'OpticGlass_Rear']
for o, n in zip(objs, names):
    o.name = n
    o.data.name = n
total, per = tris(objs)
size, lo, hi = bbox_mm(objs)
print('HX3 TRIS', total, per)
print('HX3 BBOX mm (L x H x W)', size, 'lo', lo, 'hi', hi, 'published 96.5 x 73.7 x 58.4')
print('HX3 SIGHT LINE y mm above rail', Y(WIN_C), 'rear s', 83.8, 'front s', 42.4)
if '--no-bake' not in sys.argv:
    wr.bake_masks([o for o in objs if not o.name.startswith('OpticGlass') and o.name != 'Markings'], OUT_DIR / 'baked',
                  sizes={'Hood': 1024, 'Body': 1024, 'BatteryHousing': 1024, 'Base': 1024, 'BatteryCap': 512, 'QDLever': 512,
                         'Buttons': 512, 'AdjusterKnobs': 512, 'Screws': 256}, samples=16)
if '--blend' in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).resolve().parent / 'eotech_exps3.blend'))
OUT_DIR.mkdir(parents=True, exist_ok=True)
wr.export(OUT, objs)
print('EXPORTED', OUT)
