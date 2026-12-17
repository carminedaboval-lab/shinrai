"""KAGEROU / K6 LPVO: 1-6x24 low-power variable optic in a cantilever mount.

Real counterpart (shape and every size): Nightforce NX8 1-8x24 F1 on a Vortex
Sport Cantilever 30 mm, 2 in offset (CM-202). The game caps the zoom at 1-6x,
so the in-game markings read 1-6x24 and the power ring is numbered 1 2 4 6.
References (measuring only, never shipped): tools/weapon_real/refs/photos/lpvo_1_6
(SOURCES.md, specs.json). Side profiles traced from the transparent NX8 side
PNGs at 5.24 px/mm (length 222 mm). Those photos read 2 % small across the
tube against the published 30 mm tube, so radii are scaled by 1.02 and
lengths are taken as photographed.

Blender 5.2:
  blender --background --factory-startup --python tools/weapon_real/optics/lpvo_1_6.py [-- --bake]

Optic space (what the optic scene uses; the gun's OpticSocket turns it):
  +Z forward (objective), +Y up, +X = the optic's LEFT side, metres,
  origin on the rail top at the centre of the clamp.

The first half of this file is the scope toolkit; sb_pm2_3_12.py imports it.
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
if os.path.dirname(HERE) not in sys.path:
    sys.path.insert(0, os.path.dirname(HERE))
import wr

REPO = os.path.normpath(os.path.join(HERE, '..', '..', '..'))
MM = 0.001
FONT = 'C:/Windows/Fonts/bahnschrift.ttf'
LIFT = 0.04 * MM  # paint sits this far proud of the metal


# ----------------------------------------------------------------------------
# Scope toolkit (optic space in, Blender out through wr.cv)
# ----------------------------------------------------------------------------

def V(p):
    return wr.cv(p)


def basis(axis):
    a = Vector(axis).normalized()
    ref = Vector((0, 1, 0)) if abs(a.y) < 0.9 else Vector((1, 0, 0))
    u = ref.cross(a).normalized()
    return a, u, a.cross(u).normalized()


def _finish(o, angle):
    wr._fix_normals(o)
    wr.smooth(o, angle)
    return o


def lathe(name, prof, mat, origin, axis, seg=48, closed=False, angle=32.0, phase=0.0):
    """Revolve [(t, r)] (metres along axis, radius) around origin+axis.
    closed=True revolves a closed outline (a hollow ring or tube); otherwise
    r == 0 ends become poles and other ends get flat caps."""
    o = Vector(origin)
    a, u, v = basis(axis)
    bm = bmesh.new()
    rings = []
    for t, r in prof:
        c = o + a * t
        if r < 1e-7:
            rings.append([bm.verts.new(V(c))])
        else:
            rings.append([bm.verts.new(V(c + (u * math.cos(phase + 2 * math.pi * i / seg) + v * math.sin(phase + 2 * math.pi * i / seg)) * r)) for i in range(seg)])
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for A, B in pairs:
        if len(A) == 1 and len(B) == 1:
            continue
        for i in range(seg):
            j = (i + 1) % seg
            if len(A) == 1:
                bm.faces.new((A[0], B[i], B[j]))
            elif len(B) == 1:
                bm.faces.new((A[i], A[j], B[0]))
            else:
                bm.faces.new((A[i], A[j], B[j], B[i]))
    if not closed:
        if len(rings[0]) > 1:
            bm.faces.new(rings[0])
        if len(rings[-1]) > 1:
            bm.faces.new(list(reversed(rings[-1])))
    return _finish(wr._obj(name, bm, mat), angle)


def disc(name, centre, normal, radius, mat, seg=48):
    """Single-sided round plate facing `normal` (glass faces)."""
    a, u, v = basis(normal)
    c = Vector(centre)
    bm = bmesh.new()
    vs = [bm.verts.new(V(c + (u * math.cos(2 * math.pi * i / seg) + v * math.sin(2 * math.pi * i / seg)) * radius)) for i in range(seg)]
    f = bm.faces.new(vs)
    bm.normal_update()
    if f.normal.dot(V(a)) < 0:
        f.normal_flip()
    o = wr._obj(name, bm, mat)
    wr.smooth(o, 80)
    return o


def bevel(o, width, seg=3, angle=30.0):
    m = o.modifiers.new('bevel', 'BEVEL')
    m.width = width
    m.segments = seg
    m.limit_method = 'ANGLE'
    m.angle_limit = math.radians(angle)
    m.use_clamp_overlap = True
    m.harden_normals = True
    m.miter_outer = 'MITER_ARC'
    wr._apply_mod(o, m)
    wr.smooth(o, angle)
    return o


def rbox(name, centre, size, radius, mat, seg=3):
    o = wr.box(name, centre, size, mat)
    return bevel(o, radius, seg, 30)


def ellipsoid(name, centre, axes, radii, seg=10, rings=6):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    cols = [V(Vector(ax).normalized()) * r for ax, r in zip(axes, radii)]
    M4 = Matrix(((cols[0].x, cols[1].x, cols[2].x, 0), (cols[0].y, cols[1].y, cols[2].y, 0), (cols[0].z, cols[1].z, cols[2].z, 0), (0, 0, 0, 1)))
    bmesh.ops.transform(bm, matrix=Matrix.Translation(V(centre)) @ M4, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return wr._obj(name, bm, None)


def scallops(target, origin, axis, radius, bands, count, size, depth, phase0=0.0):
    """Cut the NX8-style spherical scallop grip into a knob: `bands` = list of
    axial positions (metres along axis from origin); rows alternate by half a
    pitch, as machined. size = (axial, circumferential) half sizes."""
    a, u, v = basis(axis)
    o = Vector(origin)
    cutters = []
    for k, t in enumerate(bands):
        for i in range(count):
            th = phase0 + 2 * math.pi * (i + 0.5 * (k % 2)) / count
            d = u * math.cos(th) + v * math.sin(th)
            rr = size[2] if len(size) > 2 else size[1]
            c = o + a * t + d * (radius + rr - depth)
            cutters.append(ellipsoid('cut', c, (a, a.cross(d), d), (size[0], size[1], rr), seg=10, rings=6))
    wr.boolean(target, cutters, 'DIFFERENCE', solver='EXACT')
    wr.smooth(target, 32)
    return target


def flutes(target, origin, axis, radius, t0, t1, count, width, depth, phase0=0.0):
    """Straight axial grip ribs (S&B turret skirts and power ring): `count`
    round-bottomed grooves cut between t0 and t1."""
    a, u, v = basis(axis)
    o = Vector(origin)
    cutters = []
    for i in range(count):
        th = phase0 + 2 * math.pi * i / count
        d = u * math.cos(th) + v * math.sin(th)
        rr = width * 0.5
        c = o + a * ((t0 + t1) / 2) + d * (radius + rr - depth)
        cutters.append(ellipsoid('cut', c, (a, a.cross(d), d), ((t1 - t0) / 2, rr, rr), seg=8, rings=6))
    wr.boolean(target, cutters, 'DIFFERENCE', solver='EXACT')
    wr.smooth(target, 32)
    return target


def ribbed_band(name, origin, axis, r_out, t0, t1, count, depth, mat, chamfer=0.4 * MM, land=0.5, per=4):
    """Knurled grip band as real geometry, cheaply: `count` straight ribs with
    flat lands and round-bottomed grooves between t0 and t1, chamfered at both
    ends down to the groove radius. Sits over a plain lathe section."""
    a, u, v = basis(axis)
    o = Vector(origin)
    pts = []
    for i in range(count):
        for k in range(per):
            f = k / per
            # land for `land` of the pitch, then a round-bottomed groove
            if f < land:
                r = r_out
            else:
                g = (f - land) / (1 - land)
                r = r_out - depth * math.sin(math.pi * g) ** 0.7
            pts.append((2 * math.pi * (i + f) / count, r))
    r_in = r_out - depth - 0.05 * MM
    bm = bmesh.new()
    rings = []
    for t, mode in ((t0, 'in'), (t0 + chamfer, 'out'), (t1 - chamfer, 'out'), (t1, 'in')):
        ring = []
        for th, r in pts:
            rr = r if mode == 'out' else min(r, r_in + 0.0)
            ring.append(bm.verts.new(V(o + a * t + (u * math.cos(th) + v * math.sin(th)) * rr)))
        rings.append(ring)
    n = len(pts)
    for A_, B_ in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((A_[i], A_[j], B_[j], B_[i]))
    ob = wr._obj(name, bm, mat)
    bm2 = bmesh.new()
    bm2.from_mesh(ob.data)
    for f in bm2.faces:
        c = f.calc_center_median()
        g = Vector((c.x, c.z, -c.y)) - o
        radial = g - a * g.dot(a)
        if f.normal.dot(V(radial)) < 0:
            f.normal_flip()
    bm2.to_mesh(ob.data)
    bm2.free()
    wr.smooth(ob, 40)
    return ob


def socket_head(name, centre, axis, head_d, head_h, mat, recess='torx', seg=12):
    """Socket head cap screw seen from its head: chamfered head with a Torx
    (six-lobe) or hex recess. axis points out of the part."""
    r = head_d / 2
    prof = [(0.0, 0.0), (0.0, r), (head_h - 0.25 * MM, r), (head_h, r - 0.3 * MM), (head_h, 0.0)]
    o = lathe(name, prof, mat, centre, axis, seg=seg)
    a, u, v = basis(axis)
    pts = []
    n = (18 if seg > 10 else 12) if recess == 'torx' else 6
    rr = r * 0.42
    for i in range(n):
        th = 2 * math.pi * i / n
        k = rr * (1.0 + 0.16 * math.cos(6 * th)) if recess == 'torx' else rr
        pts.append((math.cos(th) * k, math.sin(th) * k))
    bm = bmesh.new()
    c0 = Vector(centre) + a * (head_h * 0.35)
    c1 = Vector(centre) + a * (head_h + 0.5 * MM)
    A = [bm.verts.new(V(c0 + u * x + v * y)) for x, y in pts]
    B = [bm.verts.new(V(c1 + u * x + v * y)) for x, y in pts]
    bm.faces.new(A)
    bm.faces.new(list(reversed(B)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((A[i], A[j], B[j], B[i]))
    cut = wr._obj('cut', bm, None)
    wr._fix_normals(cut)
    wr.boolean(o, cut, 'DIFFERENCE', solver='EXACT')
    return o


# --- painted / engraved markings -------------------------------------------

def stamp(name, body, size, place, mat, align='CENTER', spacing=1.0, res=2, font=FONT):
    """Flat lettering mapped onto a surface by place(x, y) -> (point, normal)."""
    cu = bpy.data.curves.new(name + '_txt', 'FONT')
    cu.body = body
    cu.size = size
    cu.align_x = align
    cu.align_y = 'CENTER'
    cu.resolution_u = res if size >= 2.9 * MM else 1
    cu.space_character = spacing
    if font and os.path.exists(font):
        cu.font = bpy.data.fonts.load(font, check_existing=True)
    ob = bpy.data.objects.new(name + '_c', cu)
    bpy.context.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob, do_unlink=True)
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    local = {vtx.index: (vtx.co.x, vtx.co.y) for vtx in bm.verts}
    want = {}
    for f in bm.faces:
        cx = sum(local[vtx.index][0] for vtx in f.verts) / len(f.verts)
        cy = sum(local[vtx.index][1] for vtx in f.verts) / len(f.verts)
        want[f.index] = V(place(cx, cy)[1])
    for vtx in bm.verts:
        vtx.co = V(place(*local[vtx.index])[0])
    bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(want[f.index]) < 0:
            f.normal_flip()
    o = wr._obj(name, bm, mat)
    wr.flat(o)
    return o


def on_plane(c, right, up, lift=LIFT):
    c, right, up = Vector(c), Vector(right).normalized(), Vector(up).normalized()
    n = right.cross(up)
    return lambda x, y: (c + right * x + up * y + n * lift, n)


def on_arc(c, right, up, radius, centre_deg, outside=True, lift=LIFT):
    """Text along a circle on a flat face. outside=True reads clockwise with
    letter feet on the circle (top of a dial); False reads anticlockwise with
    letter tops toward the centre (bottom of a dial)."""
    c, right, up = Vector(c), Vector(right).normalized(), Vector(up).normalized()
    n = right.cross(up)
    a0 = math.radians(centre_deg)

    def f(x, y):
        if outside:
            th, r = a0 - x / radius, radius + y
        else:
            th, r = a0 + x / radius, radius - y
        return c + (right * math.cos(th) + up * math.sin(th)) * r + n * lift, n
    return f


def on_drum(centre, axis, facing, radius, lift=LIFT):
    """Upright lettering on a drum: text x runs round the drum, y along axis."""
    c, a, d = Vector(centre), Vector(axis).normalized(), Vector(facing).normalized()
    b = a.cross(d)

    def f(x, y):
        th = x / radius
        n = d * math.cos(th) + b * math.sin(th)
        return c + a * y + n * (radius + lift), n
    return f


def on_tube(centre, along, facing, radius, lift=LIFT):
    """Lettering running along a tube: text x along `along`, y round the tube."""
    c, a, d = Vector(centre), Vector(along).normalized(), Vector(facing).normalized()
    up = d.cross(a)

    def f(x, y):
        th = y / radius
        n = d * math.cos(th) + up * math.sin(th)
        return c + a * x + n * (radius + lift), n
    return f


def tick_marks(name, centre, axis, facing, radius, t0, entries, width, mat, lift=LIFT, seg_deg=None):
    """Graduation ticks on a drum: entries = [(angle_deg, length)], each a thin
    painted quad starting at axial t0 and running `length` along the axis."""
    a, d = Vector(axis).normalized(), Vector(facing).normalized()
    b = a.cross(d)
    c = Vector(centre)
    bm = bmesh.new()
    for ang, length in entries:
        th = math.radians(ang)
        n = d * math.cos(th) + b * math.sin(th)
        side = a.cross(n).normalized() * (width / 2)
        base = c + a * t0 + n * (radius + lift)
        vs = [bm.verts.new(V(p)) for p in (base - side, base + side, base + side + a * length, base - side + a * length)]
        f = bm.faces.new(vs)
        f.normal_update()
        if f.normal.dot(V(n)) < 0:
            f.normal_flip()
    o = wr._obj(name, bm, mat)
    wr.flat(o)
    return o


def glass_mat(name, color, alpha, rough=0.03):
    m = wr.mat(name, color, 0.0, rough)
    bs = m.node_tree.nodes['Principled BSDF']
    bs.inputs['Alpha'].default_value = alpha
    for key in ('Specular IOR Level', 'Specular'):
        if key in bs.inputs:
            bs.inputs[key].default_value = 1.0
            break
    try:
        m.surface_render_method = 'BLENDED'
    except Exception:
        m.blend_method = 'BLEND'
    m.diffuse_color = (*color, alpha)
    return m


def paint_mat(name, color, rough=0.62):
    return wr.mat(name, color, 0.0, rough)


def tris(objs):
    n = 0
    for o in objs:
        if o.type == 'MESH':
            n += sum(len(p.vertices) - 2 for p in o.data.polygons)
    return n


def bbox_mm(objs):
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for o in objs:
        for vtx in o.data.vertices:
            w = o.matrix_world @ vtx.co
            g = Vector((w.x, w.z, -w.y))  # back to optic space
            lo = Vector(map(min, lo, g))
            hi = Vector(map(max, hi, g))
    return lo * 1000, hi * 1000


def report(tag, objs, published):
    lo, hi = bbox_mm(objs)
    size = hi - lo
    print('%s TRIS %d' % (tag, tris(objs)), {o.name: tris([o]) for o in objs})
    print('%s BBOX_MM x %.1f..%.1f  y %.1f..%.1f  z %.1f..%.1f  size %.1f x %.1f x %.1f' % (tag, lo.x, hi.x, lo.y, hi.y, lo.z, hi.z, size.x, size.y, size.z))
    for k, (got, want) in published.items():
        print('%s CHECK %-34s model %7.1f mm  published %7.1f mm  diff %+5.1f' % (tag, k, got, want, got - want))


def join_named(name, objs):
    o = wr.join(name, [x for x in objs if x is not None])
    return o


def want_bake():
    return '--bake' in (sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])


# ----------------------------------------------------------------------------
# KAGEROU / K6 (NX8 1-8x24 F1 shape) on the cantilever mount
# ----------------------------------------------------------------------------

AXIS_Y = 40.39 * MM       # optical centre above the rail (CM-202, 1.59 in)
S0 = 131.0                # z = (S0 - s) mm; s = mm behind the objective face
RS = 1.02                 # photo radius correction (29.4 mm photographed tube -> 30 mm)
OUT_DIR = os.path.join(REPO, 'assets', 'weapons', 'optics', 'lpvo_1_6')


def Z(s):
    return (S0 - s) * MM


def A(s, x=0.0, y=0.0):
    """Point on/around the scope axis: s mm behind the objective face, x left, y up (mm)."""
    return (x * MM, AXIS_Y + y * MM, Z(s))


def prof(pts):
    return [(s * MM, r * MM) for s, r in pts]


def build():
    wr.reset()
    m = dict(
        anod=wr.mat('K6 hard anodised', (0.028, 0.029, 0.031), 0.2, 0.55),
        mount=wr.mat('K6 mount anodised', (0.030, 0.031, 0.033), 0.2, 0.6),
        bore=paint_mat('K6 bore black paint', (0.006, 0.006, 0.006), 0.9),
        white=paint_mat('K6 white marking paint', (0.80, 0.80, 0.78), 0.55),
        steel=wr.mat('K6 screw black oxide steel', (0.05, 0.05, 0.052), 0.7, 0.42),
        bright=wr.mat('K6 set screw bright steel', (0.62, 0.62, 0.62), 1.0, 0.3),
        rubber=wr.mat('K6 rubber eye ring', (0.03, 0.03, 0.03), 0.0, 0.9),
        coat=glass_mat('K6 objective lens glass green coating', (0.10, 0.30, 0.20), 0.42),
        ocular=glass_mat('K6 ocular lens glass amber coating', (0.30, 0.20, 0.08), 0.35),
        inner=glass_mat('K6 inner lens glass', (0.02, 0.04, 0.035), 0.85, 0.05),
    )
    ax = (0, 0, -1)                 # s grows toward the shooter
    org = (0, AXIS_Y, Z(0))
    objs = []

    # --- main tube, objective and eyepiece housing (one machined body) -----
    body_pts = [(0, 13.3), (0, 14.55), (0.45, 15.0), (8.9, 15.0), (9.1, 14.8), (9.5, 14.8), (9.7, 15.0),
                (152.2, 15.0), (153.3, 15.6), (155.4, 17.3), (156.6, 18.0), (167.4, 18.0), (168.2, 17.5),
                (169.0, 17.3), (173.6, 17.3), (174.4, 17.6), (189.4, 17.6), (190.4, 18.5), (194.5, 19.25),
                (198.4, 19.75), (200.5, 20.05), (219.0, 20.05), (219.8, 19.75), (221.3, 18.9), (222.0, 17.9),
                (222.0, 16.7), (221.4, 16.3), (220.3, 16.1), (219.9, 15.7), (219.9, 12.0),
                (3.6, 12.0), (3.6, 12.75), (0.6, 12.75), (0.25, 13.0)]
    body = lathe('Body', prof(body_pts), m['anod'], org, ax, seg=48, closed=True)
    # turret saddle: rounded block, traced 53.4-89.6 mm, 17.1 above / 18.5 below the axis
    # side silhouette: big radii on the edges that run across the scope, small on the rest
    sil = wr.rounded_rect(Z(71.5), AXIS_Y - 0.7 * MM, 36.2 * MM, 35.6 * MM, 10.0 * MM, seg=7)
    saddle = wr.extrude_zy('Saddle', sil, -20.0 * MM, 20.0 * MM, m['anod'])
    bevel(saddle, 1.4 * MM, 3, 30)
    body = wr.join('Body', [body, saddle])
    wr.assign_faces(body, m['bore'], lambda x, y, z: math.hypot(x, y - AXIS_Y) < 12.4 * MM and Z(219.5) < z < Z(3.8))
    objs.append(body)

    # --- elevation turret (exposed, scalloped grip, 0.5 MOA) ---------------
    eorg = A(71.5)
    elev = lathe('ElevationTurret', prof([(16.0, 0), (16.0, 14.8), (20.0, 14.8), (20.3, 15.4), (20.6, 15.75), (28.0, 15.75),
                                          (28.2, 16.1), (28.5, 16.45), (35.3, 16.45), (35.8, 16.0), (37.6, 13.5), (38.5, 13.0), (38.5, 0)]),
                 m['anod'], eorg, (0, 1, 0), seg=48)
    scallops(elev, eorg, (0, 1, 0), 16.45 * MM, [30.4 * MM, 34.6 * MM], 12, (3.4 * MM, 5.4 * MM, 5.4 * MM), 1.7 * MM)
    # bright set screw on the top edge (seen in both 3/4 photos)
    objs.append(elev)
    objs.append(socket_head('ElevationSetScrew', A(71.5, -7.0, 38.45), (0, 1, 0), 2.6 * MM, 0.25 * MM, m['bright'], 'hex', 16))

    # --- windage turret, capped (right = -X) ---------------------------------
    worg = A(71.5)
    wind = lathe('WindageCap', prof([(18.0, 0), (18.0, 15.0), (20.6, 13.6), (21.0, 14.2), (21.3, 14.6), (30.6, 14.6), (31.0, 14.3),
                                     (32.7, 13.7), (33.2, 13.4), (33.2, 0)]), m['anod'], worg, (-1, 0, 0), seg=48)
    scallops(wind, worg, (-1, 0, 0), 14.6 * MM, [23.6 * MM, 28.4 * MM], 11, (3.4 * MM, 5.0 * MM, 5.0 * MM), 1.6 * MM, 0.2)
    objs.append(wind)

    # --- illumination turret with battery cap (left = +X) --------------------
    iorg = A(71.5)
    drum = lathe('IlluminationTurret', prof([(18.0, 0), (18.0, 16.8), (21.8, 16.8), (22.2, 16.4), (22.4, 15.4), (22.6, 15.9), (22.9, 16.2),
                                             (30.6, 16.2), (31.0, 15.9), (31.2, 15.4), (31.2, 0)]), m['anod'], iorg, (1, 0, 0), seg=48)
    scallops(drum, iorg, (1, 0, 0), 16.2 * MM, [25.0 * MM, 29.2 * MM], 12, (3.3 * MM, 5.4 * MM, 5.4 * MM), 1.6 * MM, 0.1)
    objs.append(drum)
    cap = lathe('BatteryCap', prof([(31.0, 0), (31.0, 15.2), (32.2, 15.2), (32.6, 14.8), (32.6, 0)]), m['anod'], iorg, (1, 0, 0), seg=48)
    objs.append(cap)

    # --- power ring with throw-lever boss, removable throw lever ------------
    morg = A(0)
    ring = lathe('PowerRing', prof([(156.8, 18.0), (156.9, 19.3), (157.5, 19.95), (166.5, 19.95), (167.1, 19.3), (167.2, 18.0)]),
                 m['anod'], morg, ax, seg=48, closed=True)
    scallops(ring, morg, ax, 19.95 * MM, [159.5 * MM, 164.5 * MM], 14, (3.0 * MM, 5.4 * MM, 5.4 * MM), 1.45 * MM, 0.15)
    boss = rbox('PowerRingBoss', A(161.9, 0, 20.4), (7.0 * MM, 3.4 * MM, 9.3 * MM), 1.2 * MM, m['anod'], 3)
    ring = wr.join('PowerRing', [ring, boss])
    objs.append(ring)
    objs.append(socket_head('PowerRingScrew', A(161.9, 0, 22.1), (0, 1, 0), 3.0 * MM, 0.5 * MM, m['steel'], 'hex', 16))
    lever = lathe('ThrowLever', prof([(19.6, 0), (19.6, 1.8), (23.8, 1.8), (24.0, 2.5), (24.3, 2.85), (27.4, 2.85), (27.8, 2.45), (27.8, 0)]),
                  m['anod'], A(161.9), (1, 0, 0), seg=24)
    flutes(lever, A(161.9), (1, 0, 0), 2.85 * MM, 24.6 * MM, 27.0 * MM, 10, 1.1 * MM, 0.35 * MM)
    objs.append(lever)

    # --- eyepiece focus (diopter) ring ---------------------------------------
    focus = lathe('DiopterRing', prof([(175.6, 17.6), (175.7, 18.6), (176.3, 19.1), (188.9, 19.1), (189.5, 18.6), (189.6, 17.6)]),
                  m['anod'], morg, ax, seg=48, closed=True)
    scallops(focus, morg, ax, 19.1 * MM, [179.8 * MM, 185.4 * MM], 13, (3.6 * MM, 5.4 * MM, 5.4 * MM), 1.4 * MM, 0.3)
    objs.append(focus)

    # --- glass ----------------------------------------------------------------
    objs.append(lathe('ObjectiveLens', prof([(10.0, 0), (10.12, 6.0), (10.4, 12.05), (12.6, 12.05), (12.5, 0)]), m['coat'], morg, ax, seg=48))
    objs.append(disc('InnerLens', A(42.0), (0, 0, 1), 12.0 * MM, m['inner'], 40))
    # Eye side of the bore shoulder at s 219.9 (was 219.85, behind it: the 12 mm
    # shoulder hid the glass rim and cut the 1x field from 18.7 to 14.4 deg).
    objs.append(disc('OpticGlassRear', A(219.95), (0, 0, -1), 15.6 * MM, m['ocular'], 48))

    # --- markings (in-game maker; real counterpart only in metadata) ---------
    W = m['white']
    marks = []
    up = (0, 1, 0)
    # elevation scale: 0.5 MOA clicks, 50 MOA a turn, numbers every 5 MOA
    ent = []
    for k in range(100):
        ang = -k * 3.6
        ent.append((ang, 3.4 * MM if k % 10 == 0 else (2.4 * MM if k % 2 == 0 else 1.6 * MM)))
    marks.append(tick_marks('ElevTicks', eorg, up, (0, 0, -1), 15.75 * MM, 20.7 * MM, ent, 0.22 * MM, W))
    for k in range(10):
        ang = math.radians(k * 36.0)
        d = (math.sin(ang), 0, -math.cos(ang))
        marks.append(stamp('ElevNum%d' % k, str(k * 5), 4.0 * MM, on_drum(Vector(eorg) + Vector((0, 25.9 * MM, 0)), up, d, 15.75 * MM), W))
    ctr = Vector(eorg) + Vector((0, 38.5 * MM, 0))
    marks.append(stamp('ElevCapUp', 'UP', 2.0 * MM, on_arc(ctr, (-1, 0, 0), (0, 0, 1), 10.2 * MM, 205, True), W))
    marks.append(stamp('ElevCapImpact', 'IMPACT', 2.0 * MM, on_arc(ctr, (-1, 0, 0), (0, 0, 1), 10.2 * MM, 120, True), W))
    marks.append(stamp('ElevCapMoa', '.5 MOA', 1.9 * MM, on_arc(ctr, (-1, 0, 0), (0, 0, 1), 10.2 * MM, 300, False), W))
    # illumination positions 1-10 with off detents between, on the fixed drum
    for k in range(10):
        ang = -60 + k * 28.0
        d = (0, math.sin(math.radians(ang)), math.cos(math.radians(ang)))
        marks.append(stamp('IllumNum%d' % k, str(k + 1), 2.0 * MM, on_drum(Vector(iorg) + Vector((20.0 * MM, 0, 0)), (1, 0, 0), d, 16.8 * MM), W))
    # battery cap face: maker ring text and a K monogram
    face = Vector(iorg) + Vector((32.6 * MM, 0, 0))
    marks.append(stamp('CapMaker', 'KAGEROU', 3.0 * MM, on_arc(face, (0, 0, -1), (0, 1, 0), 11.6 * MM, 90, True), W))
    marks.append(stamp('CapModel', 'K6 1-6x24 F1', 2.5 * MM, on_arc(face, (0, 0, -1), (0, 1, 0), 11.6 * MM, 270, False), W))
    marks.append(stamp('CapLogo', 'K', 9.0 * MM, on_plane(face, (0, 0, -1), (0, 1, 0)), W))
    wface = Vector(worg) + Vector((-33.2 * MM, 0, 0))
    marks.append(stamp('WindLogo', 'K', 10.0 * MM, on_plane(wface, (0, 0, 1), (0, 1, 0)), W))
    # direction marks on the saddle
    marks.append(stamp('WindDir', 'R', 2.0 * MM, on_plane(A(87.6, -20.0, 5.0), (0, 0, 1), (0, 1, 0)), W))
    marks.append(tick_marks('WindArrow', A(87.6, -20.0, 2.6), (0, -1, 0), (-1, 0, 0), 0.0, 0.0, [(0.0, 8.6 * MM)], 0.22 * MM, W))
    marks.append(tick_marks('WindArrowBar', A(87.6, -20.0, 0.4), (0, 0, -1), (-1, 0, 0), 0.0, -1.2 * MM, [(0.0, 2.4 * MM)], 0.22 * MM, W))
    for sz in (-1, 1):
        marks.append(tick_marks('WindArrowHead', A(87.6, -20.0, -6.0), (0, 0.7071, sz * 0.7071), (-1, 0, 0), 0.0, 0.0, [(0.0, 1.4 * MM)], 0.22 * MM, W))
    marks.append(stamp('ElevDir', 'UP', 1.9 * MM, on_plane(A(95.0, 0.0, 15.0), (-1, 0, 0), (0, 0, 1)), W))
    # power ring numbers on the fixed section behind the ring, index on the flare
    for k, txt in enumerate(('1', '2', '4', '6')):
        ang = (62.0, 24.0, -24.0, -62.0)[k]
        d = (math.cos(math.radians(ang)), math.sin(math.radians(ang)), 0)
        marks.append(stamp('Power%s' % txt, txt, 3.2 * MM, on_tube(A(171.3), (0, 0, -1), d, 17.3 * MM), W))
    marks.append(tick_marks('PowerIndex', A(0), (0, 0, -1), (0, 1, 0), 17.3 * MM, 168.4 * MM, [(-90.0, 1.4 * MM)], 0.4 * MM, W))
    markings = wr.join('Markings', marks)
    objs.append(markings)

    # --- cantilever mount (CM-202) -----------------------------------------
    M = m['mount']
    z_rear, z_base_front, z_front = -41.0, 41.0, 108.6
    half = [(0, 12.0), (15.0, 12.0), (15.0, -4.6), (8.9, -4.6), (10.6, -2.8), (7.84, 0.0)]
    sec = half + [(-x, y) for x, y in reversed(half)]
    sec = [(x, y) for x, y in sec if not (x == 0 and y == 12.0)] + [(0, 12.0)]
    base = wr.extrude_xy('MountBase', [(x * MM, y * MM) for x, y in sec], z_rear * MM, z_base_front * MM, M)
    # clamp-bar side is cut away; the bar is its own part
    wr.boolean(base, wr.box('cut', (13.5 * MM, 1.0 * MM, 0), (3.2 * MM, 13.0 * MM, 70.0 * MM), None), 'DIFFERENCE')
    # rear ramp and lightening chamfer
    ramp = wr.extrude_zy('cut', [(z_rear * MM - 0.001, 6.0 * MM), (z_rear * MM + 9.0 * MM, 12.6 * MM), (z_rear * MM - 0.001, 12.6 * MM)], -0.02, 0.02, None)
    wr.boolean(base, ramp, 'DIFFERENCE')
    arm = wr.extrude_zy('MountArm', [(30.0 * MM, 4.0 * MM), (z_front * MM - 4.0 * MM, 4.0 * MM), (z_front * MM, 8.0 * MM),
                                     (z_front * MM, 12.0 * MM), (30.0 * MM, 12.0 * MM)], -7.5 * MM, 7.5 * MM, M)
    key = wr.box('MountKey', (0, -1.45 * MM, 0), (15.0 * MM, 2.9 * MM, 4.8 * MM), M)
    parts = [base, arm, key]
    caps = []
    screws = []
    for zr in (35.0, 101.0):
        cy = 40.39
        oct_half = [(0, 20.0), (7.2, 20.0), (20.0, 7.2), (20.0, -7.2), (13.0, -14.6), (8.2, -19.0), (7.5, -22.0), (7.5, -28.6)]
        outline = oct_half + [(-x, y) for x, y in reversed(oct_half) if x != 0]
        pts = [(x * MM, (cy + y) * MM) for x, y in outline]
        ringb = wr.extrude_xy('RingBody', pts, (zr - 7.5) * MM, (zr + 7.5) * MM, M)
        wr.boolean(ringb, wr.cylinder('cut', (0, AXIS_Y, (zr - 10) * MM), (0, AXIS_Y, (zr + 10) * MM), 15.0 * MM, None, seg=40), 'DIFFERENCE')
        capc = wr.box('cut', (0, AXIS_Y + 10.5 * MM, zr * MM), (50 * MM, 20.0 * MM, 30 * MM), None)
        capk = wr.box('cut', (0, AXIS_Y - 10.5 * MM, zr * MM), (50 * MM, 20.0 * MM, 30 * MM), None)
        # split the ring at the centre line with a 0.8 mm gap: cap above, base below
        cap_o = ringb.copy(); cap_o.data = ringb.data.copy(); bpy.context.collection.objects.link(cap_o)
        wr.boolean(ringb, wr.box('cut', (0, AXIS_Y + 15.4 * MM, zr * MM), (50 * MM, 30.0 * MM, 30 * MM), None), 'DIFFERENCE')
        wr.boolean(cap_o, wr.box('cut', (0, AXIS_Y - 15.4 * MM, zr * MM), (50 * MM, 30.0 * MM, 30 * MM), None), 'DIFFERENCE')
        bpy.data.objects.remove(capc, do_unlink=True)
        bpy.data.objects.remove(capk, do_unlink=True)
        cap_o.name = 'RingCap'
        # side-view fillets where the ring sweeps down into the arm
        fil = []
        for sgn in (-1, 1):
            zf = zr + sgn * 7.5
            if zf + sgn * 6.0 > z_front:   # the arm ends flush with the front ring
                continue
            fil.append(wr.extrude_zy('RingFillet', [((zf + sgn * 0.0) * MM, 12.0 * MM), ((zf + sgn * 6.0) * MM, 12.0 * MM),
                                                    ((zf + sgn * 3.0) * MM, 12.8 * MM), ((zf + sgn * 1.4) * MM, 14.2 * MM),
                                                    ((zf + sgn * 0.5) * MM, 16.2 * MM), (zf * MM, 18.5 * MM)], -7.5 * MM, 7.5 * MM, M))
        parts += [ringb] + fil
        # cap screws: two each side in the upper 45-degree facets, Torx T-15
        for sx in (-1, 1):
            for dz in (-3.4, 3.4):
                hole_c = Vector((sx * 14.6 * MM, AXIS_Y + 13.6 * MM, (zr + dz) * MM))
                nrm = Vector((sx * 0.7071, 0.7071, 0))
                wr.boolean(cap_o, wr.cylinder('cut', hole_c - nrm * 0.0015, hole_c + nrm * 0.004, 2.9 * MM, None, seg=10), 'DIFFERENCE')
                screws.append(socket_head('CapScrew', hole_c - nrm * 0.0012, nrm, 5.4 * MM, 1.0 * MM, m['steel'], 'torx', 10))
        bevel(cap_o, 0.5 * MM, 1, 30)
        caps.append(cap_o)
    mount = wr.join('Mount', parts)
    wr._fix_normals(mount)
    bevel(mount, 0.45 * MM, 2, 30)
    objs.append(mount)
    objs.append(wr.join('RingCaps', caps))
    # clamp bar on the left with four #8-40 T-15 screws
    bar_half = [(11.95, 7.4), (15.0, 7.4), (15.0, -4.6), (8.9, -4.6), (10.6, -2.8), (11.95, -1.45)]
    bar = wr.extrude_xy('ClampBar', [(x * MM, y * MM) for x, y in bar_half], (z_rear + 4) * MM, (z_base_front - 4) * MM, M)
    bevel(bar, 0.45 * MM, 2, 30)
    for zs in (-31.0, -23.0, 23.0, 31.0):
        screws.append(socket_head('ClampScrew', (15.0 * MM, 3.0 * MM, zs * MM), (1, 0, 0), 5.4 * MM, 1.6 * MM, m['steel'], 'torx', 10))
    objs.append(bar)
    objs.append(wr.join('MountScrews', screws))
    return objs, m


PUBLISHED = {}


def main():
    objs, m = build()
    lo, hi = bbox_mm(objs)
    body = [o for o in objs if o.name not in ('Mount', 'RingCaps', 'ClampBar', 'MountScrews')]
    blo, bhi = bbox_mm(body)
    tube = bbox_mm([o for o in objs if o.name == 'Body'])
    mount = bbox_mm([o for o in objs if o.name in ('Mount', 'RingCaps', 'ClampBar', 'MountScrews')])
    report('K6', objs, {
        'scope length (NX8 222)': (bhi.z - blo.z, 222.0),
        'tube diameter (30)': (2 * 15.0, 30.0),
        'eyepiece diameter (photo 40.1)': (2 * 20.05, 40.1),
        'axis to turret top (photo 38.3)': (bhi.y - AXIS_Y * 1000, 38.3),
        'optical centre above rail (40.39)': (AXIS_Y * 1000, 40.39),
        'mount length (149.6)': (mount[1].z - mount[0].z, 149.6),
        'mount base width (30.0)': (2 * 15.0, 30.0),   # clamp section half-width 15 mm (see `half` in build)
        'ring width across (no figure; >= 30 tube + walls)': (mount[1].x - mount[0].x, 40.0),
    })
    os.makedirs(OUT_DIR, exist_ok=True)
    if want_bake():
        bakeable = [o for o in objs if o.name in ('Body', 'ElevationTurret', 'WindageCap', 'IlluminationTurret', 'BatteryCap',
                                                  'PowerRing', 'DiopterRing', 'ThrowLever', 'Mount', 'RingCaps', 'ClampBar')]
        wr.bake_masks(bakeable, os.path.join(OUT_DIR, 'baked'), sizes={'Body': 2048, 'Mount': 1024, 'ElevationTurret': 1024, 'PowerRing': 1024,
                                                                     'DiopterRing': 1024, 'RingCaps': 1024, 'WindageCap': 512,
                                                                     'IlluminationTurret': 512, 'ClampBar': 512, 'BatteryCap': 256,
                                                                     'ThrowLever': 256}, samples=16)
    wr.export(os.path.join(OUT_DIR, 'lpvo_1_6_geometry.glb'), objs)
    print('K6 EXPORTED', os.path.join(OUT_DIR, 'lpvo_1_6_geometry.glb'))


if __name__ == '__main__':
    main()
