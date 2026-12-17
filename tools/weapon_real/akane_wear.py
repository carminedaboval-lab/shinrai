"""AKANE (Glock 17 Gen 5 MOS) wear: every mark placed by the use that makes it.

Two steps, so the wear can be tuned without rebuilding the gun:

1. bake_raw(objs, sizes, cache)   (inside Blender, called by akane_glock17.py)
   UV-unwraps each part exactly as it is exported and bakes, per texel, the
   surface position and normal (gun millimetres), two edge widths, and
   ambient occlusion at 2.5 mm and 12 mm. Saved as <cache>/<Part>_raw.npz.

2. compose(cache, out_dir)        (plain numpy: Blender or system Python)
   Turns those facts into two textures per part:
     <Part>_masks.png  R wear through the finish (bare steel on the nDLC
                       slide, scuffed pale polymer on the frame), G grime in
                       recesses, B ambient occlusion
     <Part>_use.png    R carbon, G burnish (holster and hand polish on
                       faces), B individual scratches
   Only causes place marks: the holster (along the bore, strongest at the
   nose, stopping at the holster mouth), the hands (web on the beavertail,
   palm and fingers on the grip, thumbs on the slide stop, mag catch and the
   rear serrations when racking), magazines (magwell flare, base plate drops,
   insertion lines on the mag body), the barrel cycling in the slide (hood
   top, muzzle bushing ring) and the gas (crown, slide nose, port, breech).
   There is no tiling overlay and no noise placing wear.

   python tools/weapon_real/akane_wear.py [--cache DIR] [--out DIR] [--debug DIR]

Frame used below: x = mm behind the muzzle crown, y = mm below the top of the
sights, z = mm to the gun's left (as in akane_glock17.py).
"""
import math
import os
import sys
from pathlib import Path

import numpy as np

X0, BORE_Y, BORE_MM = -0.113, 0.020, 15.0
REPO = Path(__file__).resolve().parents[2]
DEFAULT_CACHE = Path(os.environ.get('SHINRAI_WEAR_CACHE', Path(os.environ.get('TEMP', '/tmp')) / 'shinrai_wear_cache' / 'akane'))
DEFAULT_OUT = REPO / 'assets/weapons/akane/baked'


# --------------------------------------------------------------- Blender ----
def bake_raw(objects, sizes, cache, isolate=('Magazine',)):
    import bpy
    cache = Path(cache)
    cache.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.use_denoising = False
    sc.render.bake.margin = 8
    for o in objects:
        if o.type != 'MESH':
            continue
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        if not o.data.uv_layers:
            o.data.uv_layers.new(name='UVMap')
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode='OBJECT')
        size = sizes.get(o.name, 2048)
        passes = {}
        for tag, samples in (('pos', 1), ('nrm', 1), ('edge', 32), ('ao', 32)):
            img = bpy.data.images.new('%s_%s' % (o.name, tag), size, size, alpha=False, float_buffer=True)
            img.colorspace_settings.name = 'Non-Color'
            m = bpy.data.materials.new('%s_%s_bake' % (o.name, tag))
            m.use_nodes = True
            nt = m.node_tree
            for n in list(nt.nodes):
                nt.nodes.remove(n)
            out = nt.nodes.new('ShaderNodeOutputMaterial')
            emit = nt.nodes.new('ShaderNodeEmission')
            geo = nt.nodes.new('ShaderNodeNewGeometry')
            nt.links.new(emit.outputs['Emission'], out.inputs['Surface'])

            def vmath(op, a, b=None, scale=None):
                v = nt.nodes.new('ShaderNodeVectorMath')
                v.operation = op
                nt.links.new(a, v.inputs[0])
                if b is not None:
                    if isinstance(b, tuple):
                        v.inputs[1].default_value = b
                    else:
                        nt.links.new(b, v.inputs[1])
                if scale is not None:
                    v.inputs[3].default_value = scale
                return v

            def edge_of(radius):
                bev = nt.nodes.new('ShaderNodeBevel')
                bev.samples = 10
                bev.inputs['Radius'].default_value = radius
                d = vmath('DOT_PRODUCT', geo.outputs['Normal'], bev.outputs['Normal'])
                s = nt.nodes.new('ShaderNodeMath')
                s.operation = 'SUBTRACT'
                s.inputs[0].default_value = 1.0
                nt.links.new(d.outputs['Value'], s.inputs[1])
                return s.outputs[0]

            def ao_of(dist):
                a = nt.nodes.new('ShaderNodeAmbientOcclusion')
                a.samples = 24
                a.inputs['Distance'].default_value = dist
                return a.outputs['AO']

            comb = nt.nodes.new('ShaderNodeCombineColor')
            if tag == 'pos':
                v = vmath('ADD', geo.outputs['Position'], (0.5, 0.5, 0.5))
                nt.links.new(v.outputs['Vector'], emit.inputs['Color'])
            elif tag == 'nrm':
                v = vmath('MULTIPLY_ADD', geo.outputs['Normal'], (0.5, 0.5, 0.5))
                v.inputs[2].default_value = (0.5, 0.5, 0.5)
                nt.links.new(v.outputs['Vector'], emit.inputs['Color'])
            elif tag == 'edge':
                nt.links.new(edge_of(0.0006), comb.inputs[0])
                nt.links.new(edge_of(0.0016), comb.inputs[1])
                nt.links.new(geo.outputs['Pointiness'], comb.inputs[2])
                nt.links.new(comb.outputs['Color'], emit.inputs['Color'])
            else:
                nt.links.new(ao_of(0.0025), comb.inputs[0])
                nt.links.new(ao_of(0.012), comb.inputs[1])
                nt.links.new(ao_of(0.035), comb.inputs[2])
                nt.links.new(comb.outputs['Color'], emit.inputs['Color'])
            tex = nt.nodes.new('ShaderNodeTexImage')
            tex.image = img
            nt.nodes.active = tex
            saved = [mm for mm in o.data.materials]
            for i in range(len(o.data.materials)):
                o.data.materials[i] = m
            if not saved:
                o.data.materials.append(m)
            sc.cycles.samples = samples
            bpy.ops.object.select_all(action='DESELECT')
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            hidden = [x for x in objects if o.name in isolate and x is not o and not x.hide_render]
            for x in hidden:
                x.hide_render = True
            bpy.ops.object.bake(type='EMIT', use_clear=True)
            for x in hidden:
                x.hide_render = False
            if saved:
                for i, mm in enumerate(saved):
                    o.data.materials[i] = mm
            else:
                o.data.materials.clear()
            arr = np.empty(size * size * 4, np.float32)
            img.pixels.foreach_get(arr)
            # Position stays float32: float16 near 0.5 rounds to 0.24-0.49 mm,
            # coarser than a texel, which dots fine scratches (see _dequantize).
            passes[tag] = arr.reshape(size, size, 4)[:, :, :3].astype(np.float32 if tag == 'pos' else np.float16)
            bpy.data.images.remove(img)
            bpy.data.materials.remove(m)
        np.savez(cache / ('%s_raw.npz' % o.name), **passes)
        print('WEAR_RAW', o.name, size)


# ----------------------------------------------------------------- numpy ----
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def g(x, c, w):
    return np.exp(-((x - c) / w) ** 2)


def box(x, a, b, soft=1.0):
    return ss(a - soft, a + soft, x) * (1.0 - ss(b - soft, b + soft, x))


def _blur(a, s=1.5):
    r = int(3 * s)
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / s) ** 2)
    k /= k.sum()
    p = np.pad(a, ((r, r), (0, 0)), mode='edge')
    out = sum(kv * p[i:i + a.shape[0]] for i, kv in enumerate(k))
    p = np.pad(out, ((0, 0), (r, r)), mode='edge')
    return sum(kv * p[:, i:i + a.shape[1]] for i, kv in enumerate(k))


def _dequantize(pos, valid):
    """Older caches hold positions as float16 around 0.5 m: steps of 0.24-0.49 mm,
    two to four texels wide (texels are 0.1-0.15 mm). Marks narrower than a step
    then landed only on texels whose rounded position fell inside them, so a
    scratch drew as evenly spaced dots and a soft box edge as stairs. Position is
    near-linear across a face, so a small normalised blur recovers it; where the
    blur strays by more than a step (UV seams, island borders) the rounded value
    is kept."""
    w = _blur(valid.astype(np.float32))
    sm = np.stack([_blur(pos[..., i] * valid) for i in range(3)], axis=2) / np.maximum(w, 1e-6)[..., None]
    keep = valid & (np.abs(sm - pos).max(axis=2) < 0.0005)
    return np.where(keep[..., None], sm, pos)


class Raw:
    def __init__(self, path):
        d = np.load(path)
        pos = d['pos'].astype(np.float32)
        nrm = d['nrm'].astype(np.float32)
        edge = d['edge'].astype(np.float32)
        ao = d['ao'].astype(np.float32)
        self.shape = pos.shape[:2]
        self.valid = pos.sum(axis=2) > 0.05
        if d['pos'].dtype == np.float16:
            pos = _dequantize(pos, self.valid)
        b = pos - 0.5
        # Blender (x, y, z) -> Godot (x, z, -y) -> gun millimetres.
        self.x = (b[..., 0] - X0) * 1000.0
        self.y = BORE_MM - (b[..., 2] - BORE_Y) * 1000.0
        self.z = -b[..., 1] * 1000.0
        n = nrm * 2.0 - 1.0
        self.nx = n[..., 0]
        self.ny = -n[..., 2]
        self.nz = -n[..., 1]
        self.e1 = np.clip(edge[..., 0] * 7.0, 0.0, 1.0)
        self.e2 = np.clip(edge[..., 1] * 5.0, 0.0, 1.0)
        self.point = edge[..., 2]
        self.aoL = ao[..., 0]
        self.aoW = ao[..., 1]
        self.aoX = ao[..., 2]
        # Convex edges stay open to the world at 2.5 mm; concave corners close in.
        self.cv = self.e1 * ss(0.80, 0.95, self.aoL)
        self.cvb = self.e2 * ss(0.78, 0.95, self.aoL)
        self.cc = np.maximum(self.e1, self.e2 * 0.8) * (1.0 - ss(0.62, 0.90, self.aoL))
        self.ex = ss(0.40, 0.85, self.aoW) * ss(0.35, 0.75, self.aoX)


class Marks:
    """Individual scratches laid on a flat face: segments in gun millimetres."""

    def __init__(self, raw):
        self.r = raw
        self.out = np.zeros(raw.shape, np.float32)

    def face(self, normal, plane, tol=0.7, cos=0.9):
        r = self.r
        nn = np.array(normal, np.float32)
        nn /= np.linalg.norm(nn)
        dot = r.nx * nn[0] + r.ny * nn[1] + r.nz * nn[2]
        dist = r.x * nn[0] + r.y * nn[1] + r.z * nn[2] - plane
        idx = np.nonzero(r.valid & (dot > cos) & (np.abs(dist) < tol))
        pts = np.stack([r.x[idx], r.y[idx], r.z[idx]], axis=1)
        return idx, pts, nn

    def line(self, face, a, b, width, strength, entry=True):
        idx, pts, nn = face
        if len(pts) == 0:
            return
        a = np.array(a, np.float32)
        b = np.array(b, np.float32)
        lo = np.minimum(a, b) - width * 2 - 1.0
        hi = np.maximum(a, b) + width * 2 + 1.0
        sel = np.all((pts >= lo) & (pts <= hi), axis=1)
        if not sel.any():
            return
        p = pts[sel]
        v = b - a
        L2 = float(v @ v) + 1e-9
        t = np.clip(((p - a) @ v) / L2, 0.0, 1.0)
        q = a + t[:, None] * v
        dvec = p - q
        dvec -= (dvec @ nn)[:, None] * nn
        d = np.sqrt((dvec * dvec).sum(axis=1))
        # A scratch bites in sharply where the edge or grit meets the surface
        # and lifts off gradually.
        taper = ss(0.0, 0.06, t) * (1.0 - 0.85 * ss(0.45, 1.0, t)) if entry else ss(0.0, 0.5, t) * (1.0 - ss(0.94, 1.0, t))
        val = strength * (1.0 - ss(width * 0.35, width, d)) * taper
        sub = (idx[0][sel], idx[1][sel])
        self.out[sub] = np.maximum(self.out[sub], val)


def _rng(name):
    # Fixed seed per part: the same gun every build (Python's hash() is salted).
    return np.random.default_rng(sum(ord(c) * (i + 7) for i, c in enumerate(name)))


def holster_lines(m, rng, face, xs, ys, plane_axis, n_firm, n_faint, x_bias_front=True, angle_deg=3.0, length=(4.0, 30.0)):
    """Draw marks along the bore (the draw and re-holster stroke)."""
    def one(strength_range, width_range, lrange):
        if x_bias_front:
            x0 = xs[0] + (xs[1] - xs[0]) * rng.triangular(0.0, 0.0, 1.0)
        else:
            x0 = rng.uniform(*xs)
        y0 = rng.uniform(*ys)
        L = rng.uniform(*lrange)
        ang = math.radians(rng.normal(0.0, angle_deg))
        dx, dy = math.cos(ang) * L, math.sin(ang) * L
        a = [x0, y0, plane_axis]
        b = [x0 + dx, y0 + dy, plane_axis]
        m.line(face, a, b, rng.uniform(*width_range), rng.uniform(*strength_range), entry=rng.random() < 0.7)
    for _ in range(n_firm):
        one((0.22, 0.5), (0.08, 0.14), length)
    for _ in range(n_faint):
        one((0.06, 0.18), (0.05, 0.09), (length[0] * 0.5, length[1] * 0.7))


def compose_slide(r):
    x, y, z, nx, ny, nz = r.x, r.y, r.z, r.nx, r.ny, r.nz
    side = np.abs(nz) > 0.85
    in_holster = 1.0 - ss(128.0, 150.0, x)
    rear_serr = box(x, 141.0, 179.0, 1.5)
    front_serr = box(x, 7.5, 44.5, 1.5)
    sight_rear = box(x, 166.0, 178.0, 0.6) * (1.0 - ss(5.0, 6.0, y))
    port = box(x, 76.0, 119.0, 1.0) * (1.0 - ss(13.0, 15.0, y)) * ss(-1.0, -4.0, z)
    mos = box(x, 133.0, 165.5, 0.8) * (1.0 - ss(8.0, 9.5, np.abs(z))) * (1.0 - ss(5.5, 7.0, y))
    rear_face = ss(181.5, 183.5, x)
    nose = 1.0 - ss(8.0, 18.0, x)
    # Wear intensity by cause (0..1 before the edge shape gates it). Most edges
    # only thin the coating (< 0.4); it goes through to steel where a cause
    # bears hard and often, so bare metal comes in places, not as an outline.
    az = np.abs(z)
    chamfer = (1.0 - ss(8.5, 10.0, y)) * ss(7.5, 9.0, az)          # top chamfer arrises
    F = np.full(r.shape, 0.16, np.float32)
    # Holster: hardest at the nose, along the top arrises over the front third.
    F = np.maximum(F, in_holster * chamfer * (0.30 + 0.45 * g(x, 20.0, 35.0)))
    F = np.maximum(F, nose * 0.95)
    # Racking: fingers and thumb grip the middle of the rear serrations.
    F = np.maximum(F, rear_serr * (0.35 + 0.45 * g(y, 17.0, 6.0)))
    F = np.maximum(F, front_serr * (0.25 + 0.30 * g(y, 17.0, 6.0)))
    # Rear face: the corners take the knocks and the holster mouth; the
    # straight runs between them only thin.
    corners = np.maximum(g(y, 6.5, 3.5), g(y, 26.5, 2.5)) * ss(7.0, 11.5, az)
    F = np.maximum(F, rear_face * (0.30 + 0.70 * corners))
    # The top rear arris: the thumb and the holster mouth ride over it on every
    # draw, hardest where it meets the chamfers.
    F = np.maximum(F, rear_face * (1.0 - ss(5.5, 8.5, y)) * (0.22 + 0.68 * ss(5.0, 10.5, az)))
    # Port: brass strikes the rear edge, the holster rubs the top edge.
    F = np.maximum(F, port * (0.30 + 0.60 * ss(111.0, 115.5, x)) * (1.0 - ss(9.0, 11.0, y)))
    F = np.maximum(F, port * 0.75 * ss(112.0, 116.0, x))
    F = np.where(mos > 0.5, 0.10, F)
    F = np.maximum(F, sight_rear * (0.30 + 0.35 * (1.0 - ss(169.0, 172.0, x))))
    down = ss(0.35, 0.85, ny)                       # undersides ride in the frame
    F = F * (1.0 - 0.55 * down)
    wear = r.cv * F
    # At the nose and on the rear corners the holster wears the finish back from
    # the edge onto the face (broad edge), not only along the arris.
    wear = np.maximum(wear, r.cvb * np.maximum(nose, rear_face * corners) * 0.75)
    wear *= r.ex
    # Burnish: holster rub along the flats, hands on the rear serrations.
    burn = side * (0.30 + 0.45 * g(x, 12.0, 40.0)) * in_holster
    burn = np.maximum(burn, side * rear_serr * 0.55)
    top = ny < -0.85
    burn = np.maximum(burn, top * in_holster * (0.12 + 0.25 * g(x, 15.0, 45.0)))
    burn = np.maximum(burn, (nx > 0.85) * rear_face * 0.22)
    burn *= r.ex
    # Grime: deep recesses, serration roots, the sight base, screws.
    grime = (1.0 - r.aoW) ** 1.4 * 0.85
    grime = np.maximum(grime, r.cc * (rear_serr + front_serr) * 0.45)
    grime = np.maximum(grime, r.cc * box(x, 165.0, 179.0, 1.0) * (1.0 - ss(6.0, 8.0, y)) * 0.75)
    grime = np.maximum(grime, r.cc * box(x, 115.0, 136.0, 1.0) * (z < -10) * 0.6)
    # Carbon: crown face of the slide nose, the port and breech, the extractor.
    front = (nx < -0.6) & (x < 5.0)
    rb = np.sqrt((y - BORE_MM) ** 2 + z ** 2)
    rs = np.sqrt((y - 23.0) ** 2 + z ** 2)
    carbon = front * np.maximum(0.95 * np.exp(-np.maximum(rb - 6.9, 0.0) / 2.6), 0.55 * np.exp(-np.maximum(rs - 3.7, 0.0) / 1.6))
    inside_port = box(x, 76.0, 122.0, 1.0) * (1.0 - r.aoW) * (z > -11.0)
    carbon = np.maximum(carbon, inside_port * 0.7)
    carbon = np.maximum(carbon, (nx < -0.6) * box(x, 114.0, 124.0, 1.0) * (np.abs(z) < 11.5) * (y > 7.0) * 0.8)
    carbon = np.maximum(carbon, (nz < -0.8) * g(x, 121.0, 8.0) * g(y, 11.5, 3.5) * 0.38)
    carbon = np.maximum(carbon, port * r.cv * box(x, 112.0, 119.0, 1.0) * 0.4)
    # Scratches.
    m = Marks(r)
    rng = _rng('akane-slide')
    for s in (1, -1):
        f = m.face((0, 0, s), 12.75)
        holster_lines(m, rng, f, (2.0, 140.0), (9.5, 26.5), s * 12.75, 14, 55)
        # Racking: fingertips drag down the rear flats behind the serrations.
        for _ in range(4):
            x0, y0 = rng.uniform(178.0, 183.0), rng.uniform(10.0, 22.0)
            ang = math.radians(rng.uniform(70.0, 110.0))
            L = rng.uniform(2.0, 5.0)
            m.line(f, [x0, y0, s * 12.75], [x0 + math.cos(ang) * L, y0 + math.sin(ang) * L, s * 12.75], rng.uniform(0.07, 0.12), rng.uniform(0.14, 0.3))
    ftop = m.face((0, -1, 0), -4.2)
    for _ in range(8):
        x0 = 2.0 + 125.0 * rng.triangular(0.0, 0.0, 1.0)
        z0 = rng.uniform(-8.0, 8.0)
        L = rng.uniform(5.0, 22.0)
        ang = math.radians(rng.normal(0.0, 2.5))
        m.line(ftop, [x0, 4.2, z0], [x0 + math.cos(ang) * L, 4.2, z0 + math.sin(ang) * L], rng.uniform(0.06, 0.11), rng.uniform(0.18, 0.42))
    for _ in range(30):
        x0 = 2.0 + 125.0 * rng.triangular(0.0, 0.0, 1.0)
        z0 = rng.uniform(-8.5, 8.5)
        L = rng.uniform(2.0, 12.0)
        ang = math.radians(rng.normal(0.0, 4.0))
        m.line(ftop, [x0, 4.2, z0], [x0 + math.cos(ang) * L, 4.2, z0 + math.sin(ang) * L], rng.uniform(0.04, 0.07), rng.uniform(0.05, 0.14))
    # Rear face: the edge of a table, a door frame: a few short knocks.
    frear = m.face((1, 0, 0), 184.0)
    # The readout glass covers the middle; knocks land on the border round it.
    placed = 0
    while placed < 11:
        y0, z0 = rng.uniform(5.0, 27.0), rng.uniform(-12.0, 12.0)
        if 7.0 < y0 < 25.0 and abs(z0) < 10.8:
            continue
        ang = rng.uniform(0, math.pi)
        L = rng.uniform(0.6, 2.6)
        m.line(frear, [184.0, y0, z0], [184.0, y0 + math.sin(ang) * L, z0 + math.cos(ang) * L], rng.uniform(0.12, 0.22), rng.uniform(0.45, 0.85))
        placed += 1
    scratch = m.out * r.ex
    return wear, grime, carbon, burn, scratch


def compose_receiver(r):
    x, y, z, nx, ny, nz = r.x, r.y, r.z, r.nx, r.ny, r.nz
    az = np.abs(z)
    stop = box(x, 124.0, 137.0, 0.6) * box(y, 26.0, 34.0, 0.6) * ss(12.0, 12.6, az)
    pad = box(x, 129.6, 135.8, 0.4) * box(y, 27.2, 32.8, 0.4) * ss(13.6, 14.1, az)
    lever = box(x, 87.0, 94.0, 0.5) * box(y, 27.0, 39.0, 0.5) * ss(11.2, 11.8, az)
    catch = box(x, 122.5, 136.5, 0.6) * box(y, 54.0, 65.5, 0.6) * ss(12.4, 13.0, z)
    nose = 1.0 - ss(12.0, 20.0, x)
    rail = (1.0 - ss(48.0, 52.0, x)) * box(y, 36.5, 42.5, 0.6)
    top_edge = box(y, 26.0, 29.5, 0.6)
    guard = box(x, 60.0, 122.0, 1.0) * box(y, 39.0, 72.0, 1.0) * (1.0 - box(x, 108.0, 125.0, 1.0) * (1.0 - ss(60.0, 64.0, y)))
    guard_front = guard * np.maximum(1.0 - ss(70.0, 76.0, x), ss(66.0, 69.0, y))
    beaver = ss(172.0, 178.0, x) * (1.0 - ss(44.0, 52.0, y))
    well = ss(122.0, 126.0, y)
    grip = box(y, 60.0, 131.0, 1.0) * ss(112.0, 118.0, x)
    F = np.full(r.shape, 0.28, np.float32)
    F = np.maximum(F, nose * 0.8)
    F = np.maximum(F, rail * 0.5)
    F = np.maximum(F, top_edge * 0.42)
    F = np.maximum(F, guard_front * 0.8)
    F = np.maximum(F, beaver * 0.75)
    F = np.maximum(F, well * 0.95)
    F = np.maximum(F, stop * 1.0)
    F = np.maximum(F, lever * 0.85)
    F = np.maximum(F, catch * 0.65)
    wear = r.cv * F
    # The thumb rides the slide-stop pad: worn bright across its crown, not
    # only at the edges.
    wear = np.maximum(wear, pad * ss(0.6, 0.95, az / np.maximum(az, 1e-3) * np.abs(nz)) * 0.62)
    wear = np.maximum(wear, r.cvb * well * 0.6)
    wear *= r.ex
    burn = np.zeros(r.shape, np.float32)
    burn = np.maximum(burn, (nx > 0.3) * ss(150.0, 160.0, x) * box(y, 40.0, 131.0, 2.0) * 0.85)
    burn = np.maximum(burn, beaver * (ny < 0.2) * 0.95)
    burn = np.maximum(burn, (nx < -0.3) * box(x, 108.0, 128.0, 2.0) * box(y, 62.0, 131.0, 2.0) * 0.8)
    burn = np.maximum(burn, (np.abs(nz) > 0.5) * grip * (0.45 + 0.3 * g(y, 82.0, 22.0)))
    burn = np.maximum(burn, guard_front * (nx < -0.5) * 0.6)
    burn = np.maximum(burn, (nz > 0.6) * box(x, 95.0, 124.0, 2.0) * box(y, 28.0, 41.0, 1.0) * 0.5)
    burn = np.maximum(burn, catch * (nz > 0.6) * 0.85)
    burn = np.maximum(burn, pad * 0.9)
    burn = np.maximum(burn, (np.abs(nz) > 0.85) * (1.0 - ss(55.0, 70.0, x)) * box(y, 27.5, 41.0, 0.8) * 0.35)
    burn *= r.ex
    grime = (1.0 - r.aoW) ** 1.4 * 0.85
    grime = np.maximum(grime, r.cc * 0.45)
    carbon = (nx < -0.6) * (x < 6.0) * box(y, 19.0, 28.0, 1.0) * 0.3
    m = Marks(r)
    rng = _rng('akane-frame')
    for s in (1, -1):
        f = m.face((0, 0, s), 11.9)
        holster_lines(m, rng, f, (5.0, 60.0), (28.5, 40.0), s * 11.9, 5, 22, length=(3.0, 18.0))
        # Thumb sweeping down off the slide stop.
        for _ in range(4):
            x0, y0 = rng.uniform(123.0, 138.0), rng.uniform(33.5, 36.0)
            ang = math.radians(rng.uniform(65.0, 115.0))
            L = rng.uniform(1.5, 4.5)
            m.line(f, [x0, y0, s * 11.9], [x0 + math.cos(ang) * L, y0 + math.sin(ang) * L, s * 11.9], rng.uniform(0.08, 0.14), rng.uniform(0.35, 0.7))
        fg = m.face((0, 0, s), 5.6, tol=0.6)
        holster_lines(m, rng, fg, (62.0, 118.0), (42.0, 69.0), s * 5.6, 3, 8, x_bias_front=False, length=(3.0, 12.0))
    # Fingernail marks round the magazine catch (left side), down and back.
    fl = m.face((0, 0, 1), 12.0, tol=1.6, cos=0.8)
    cx, cy = 129.3, 59.6
    for _ in range(9):
        a0 = math.radians(rng.uniform(20.0, 160.0))
        rx, ry = cx + math.cos(a0) * rng.uniform(7.2, 9.5), cy + math.sin(a0) * rng.uniform(5.8, 7.5)
        ang = a0 + rng.normal(0.0, 0.4)
        L = rng.uniform(1.2, 3.5)
        m.line(fl, [rx, ry, 12.0], [rx + math.cos(ang) * L, ry + math.sin(ang) * L, 12.0], rng.uniform(0.07, 0.12), rng.uniform(0.35, 0.75))
    # Magwell flare and frame bottom: knocks from missed reloads and set-downs.
    fb = m.face((0, 1, 0), 132.0, tol=1.5, cos=0.75)
    for _ in range(10):
        x0, z0 = rng.uniform(140.0, 195.0), rng.uniform(-15.0, 15.0)
        ang = rng.uniform(0, math.pi)
        L = rng.uniform(1.0, 4.0)
        m.line(fb, [x0, 132.0, z0], [x0 + math.cos(ang) * L, 132.0, z0 + math.sin(ang) * L], rng.uniform(0.08, 0.16), rng.uniform(0.4, 0.9))
    scratch = m.out * r.ex
    return wear, grime, carbon, burn, scratch


def compose_barrel(r):
    x, y, z, nx, ny, nz = r.x, r.y, r.z, r.nx, r.ny, r.nz
    hood = box(x, 77.5, 117.0, 0.5) * (1.0 - ss(22.0, 23.5, y))
    hood_top = hood * (ny < -0.85)
    bushing = box(x, 1.0, 16.0, 1.5)
    F = 0.2 + 0.35 * hood * (1.0 - ss(6.0, 8.0, y)) + 0.45 * hood * g(x, 82.0, 8.0) * (1.0 - ss(6.0, 8.0, y))
    wear = r.cv * F
    # The hood's front top corners lock up into the port every shot: worn
    # through there, only polished behind.
    wear = np.maximum(wear, hood_top * ss(5.5, 7.8, np.abs(z)) * g(x, 83.0, 7.0) * 0.7)
    rr = np.sqrt((y - BORE_MM) ** 2 + z ** 2)
    tube = (rr > 6.2) & (rr < 7.4)
    wear = np.maximum(wear, bushing * tube * 0.32)
    burn = np.maximum(hood_top * (0.25 + 0.3 * g(x, 84.0, 12.0)), hood * (np.abs(nz) > 0.85) * 0.4)
    burn = np.maximum(burn, bushing * tube * 0.9)
    burn = np.maximum(burn, tube * 0.25)
    grime = (1.0 - r.aoW) ** 1.4 * 0.7
    crown = (nx < -0.6) & (x < 3.0)
    carbon = crown * np.clip(1.15 - (rr - 4.5) * 0.12, 0.4, 1.0)
    carbon = np.maximum(carbon, (rr < 4.7) * 1.0)
    carbon = np.maximum(carbon, tube * (1.0 - ss(1.5, 9.0, x)) * 0.4)
    carbon = np.maximum(carbon, (nx > 0.6) * ss(114.5, 116.0, x) * 0.85)
    carbon = np.maximum(carbon, box(x, 114.0, 117.5, 0.5) * (1.0 - r.aoW) * 0.8)
    m = Marks(r)
    rng = _rng('akane-barrel')
    ft = m.face((0, -1, 0), -4.2, tol=0.5)
    for _ in range(5):
        x0, z0 = rng.uniform(79.0, 114.0), rng.uniform(-7.5, 7.5)
        L = rng.uniform(2.0, 9.0)
        m.line(ft, [x0, 4.2, z0], [x0 + L, 4.2, z0 + rng.normal(0, 0.2)], rng.uniform(0.05, 0.09), rng.uniform(0.12, 0.3))
    scratch = m.out * r.ex
    return wear, grime, carbon, burn, scratch


def compose_trigger(r):
    x, y, nx = r.x, r.y, r.nx
    face = (nx < -0.4) * box(y, 48.0, 64.0, 2.0)
    blade = box(x, 90.0, 103.0, 0.5) * box(y, 45.0, 62.0, 1.0) * (nx < -0.3)
    wear = r.cv * (0.4 + 0.4 * face) * r.ex
    burn = np.maximum(face * 0.75, blade * 0.9) * r.ex
    grime = (1.0 - r.aoW) ** 1.4 * 0.8
    return wear, grime, np.zeros(r.shape, np.float32), burn, np.zeros(r.shape, np.float32)


def compose_magazine(r):
    x, y, z, nx, ny, nz = r.x, r.y, r.z, r.nx, r.ny, r.nz
    base = ss(130.5, 132.0, y)
    lip = base * (1.0 - ss(147.0, 150.0, x))
    top = 1.0 - ss(45.0, 55.0, y)
    F = 0.35 + 0.65 * base
    F = np.maximum(F, lip * 1.0)
    F = np.maximum(F, top * 0.6)
    wear = np.maximum(r.cv * F, r.cvb * base * ss(138.0, 140.5, y) * 0.65) * r.ex
    side = np.abs(nz) > 0.9
    burn = side * (1.0 - base) * 0.38
    burn = np.maximum(burn, base * (ny > 0.85) * 0.55)
    burn *= r.ex
    grime = (1.0 - r.aoW) ** 1.4 * 0.7
    m = Marks(r)
    rng = _rng('akane-mag')
    ang = math.radians(22.0)
    ax = (-math.sin(ang), -math.cos(ang))       # up the magazine
    for s in (1, -1):
        f = m.face((0, 0, s), 11.2, tol=0.6)
        for i in range(36):
            t0 = rng.uniform(5.0, 85.0)
            u = rng.uniform(-14.0, 14.0)
            cx = 166.4 + ax[0] * t0 + math.cos(ang) * u
            cy = 132.2 + ax[1] * t0 - math.sin(ang) * u
            L = rng.uniform(4.0, 26.0) if i < 10 else rng.uniform(2.0, 12.0)
            a = ang + math.radians(rng.normal(0.0, 1.5))
            d = (-math.sin(a), -math.cos(a))
            m.line(f, [cx, cy, s * 11.2], [cx + d[0] * L, cy + d[1] * L, s * 11.2], rng.uniform(0.08, 0.16) if i < 10 else rng.uniform(0.05, 0.1), rng.uniform(0.5, 0.95) if i < 10 else rng.uniform(0.12, 0.3))
        fs = m.face((0, 0, s), 13.4, tol=0.6)
        for _ in range(4):
            x0, y0 = rng.uniform(146.0, 186.0), rng.uniform(133.0, 140.0)
            a = rng.uniform(0, math.pi)
            L = rng.uniform(1.0, 4.0)
            m.line(fs, [x0, y0, s * 13.4], [x0 + math.cos(a) * L, y0 + math.sin(a) * L, s * 13.4], rng.uniform(0.08, 0.15), rng.uniform(0.4, 0.85))
    fb = m.face((0, 1, 0), 140.8, tol=0.6)
    for _ in range(14):
        x0, z0 = rng.uniform(146.0, 186.0), rng.uniform(-12.5, 12.5)
        a = rng.uniform(0, math.pi)
        L = rng.uniform(1.5, 7.0)
        m.line(fb, [x0, 140.8, z0], [x0 + math.cos(a) * L, 140.8, z0 + math.sin(a) * L], rng.uniform(0.09, 0.2), rng.uniform(0.45, 1.0))
    scratch = m.out * r.ex
    return wear, grime, carbon_zero(r), burn, scratch


def carbon_zero(r):
    return np.zeros(r.shape, np.float32)


COMPOSE = {'Slide': compose_slide, 'Receiver': compose_receiver, 'Barrel': compose_barrel, 'Trigger': compose_trigger, 'Magazine': compose_magazine}


def _u8(a):
    return (np.clip(a, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)


def compose(cache=DEFAULT_CACHE, out_dir=DEFAULT_OUT, debug=None, writer=None):
    cache, out_dir = Path(cache), Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    results = {}
    for part, fn in COMPOSE.items():
        path = cache / ('%s_raw.npz' % part)
        if not path.exists():
            print('WEAR_MISSING', path)
            continue
        r = Raw(path)
        wear, grime, carbon, burn, scratch = [np.where(r.valid, np.asarray(a, np.float32), 0.0) for a in fn(r)]
        masks = np.stack([wear, grime, np.where(r.valid, r.aoW, 1.0)], axis=2)
        use = np.stack([carbon, burn, scratch], axis=2)
        # Blender bakes with row 0 at the bottom; image files store the top first.
        masks, use = _u8(masks[::-1]), _u8(use[::-1])
        results[part] = (masks, use)
        (writer or _write_png)(out_dir / ('%s_masks.png' % part), masks)
        (writer or _write_png)(out_dir / ('%s_use.png' % part), use)
        print('WEAR_COMPOSED', part, r.shape[0], 'wear>0.5 %.4f scratch>0.2 %.4f carbon>0.3 %.4f' % ((wear > 0.5).mean(), (scratch > 0.2).mean(), (carbon > 0.3).mean()))
        if debug:
            d = Path(debug)
            d.mkdir(parents=True, exist_ok=True)
            for name, ch in (('wear', wear), ('grime', grime), ('carbon', carbon), ('burn', burn), ('scratch', scratch), ('cv', r.cv), ('cc', r.cc), ('ex', r.ex)):
                (writer or _write_png)(d / ('%s_%s.png' % (part, name)), _u8(np.where(r.valid, ch, 0.0)[::-1]))
    return results


def _write_png(path, arr):
    try:
        from PIL import Image
    except ImportError:
        return _write_png_blender(path, arr)
    Image.fromarray(arr).save(path, optimize=True)


def _write_png_blender(path, arr):
    import bpy
    h, w = arr.shape[:2]
    if arr.ndim == 2:
        arr = np.stack([arr] * 3, axis=2)
    img = bpy.data.images.new(Path(path).stem, w, h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = 'Non-Color'
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = arr[::-1].astype(np.float32) / 255.0
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = str(path)
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]

    def opt(name, default):
        return args[args.index(name) + 1] if name in args else default
    compose(opt('--cache', DEFAULT_CACHE), opt('--out', DEFAULT_OUT), opt('--debug', None))
