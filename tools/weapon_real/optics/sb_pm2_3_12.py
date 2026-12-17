"""TSURUGI / T-12 SCOPE: 3-12x50 first-focal-plane sniper scope in 34 mm rings.

Real counterpart (shape and every size): Schmidt & Bender PM II 3-12x50 (the
M40A5's scope) in Badger Ordnance 34 mm, 1.0 in rings (306-75). References
(measuring only, never shipped): tools/weapon_real/refs/photos/sb_pm2_3_12
(SOURCES.md, specs.json). Side profile traced from S&B's transparent right
side PNG at 3.39 px/mm (length 342 mm). That image reads 3.5 % small across
the tube against the published 34 / 57 / 43.1 mm diameters, so radii use the
published numbers and traced radii between them are scaled by 1.037; lengths
are as photographed. Rings measured on Badger's end-on photo from the 34 mm
bore (13.05 px/mm): bore centre 26.9 mm above the rail top, 48 mm wide.

Blender 5.2:
  blender --background --factory-startup --python tools/weapon_real/optics/sb_pm2_3_12.py [-- --bake]

Optic space as in lpvo_1_6.py: +Z forward, +Y up, +X = the optic's left,
origin on the rail top midway between the two rings.
"""
import bpy, math, os, sys
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lpvo_1_6 as K
from lpvo_1_6 import wr, MM, lathe, disc, bevel, flutes, ribbed_band, socket_head, stamp, on_plane, on_arc, on_drum, on_tube, tick_marks

AXIS_Y = 26.9 * MM        # Badger 306-75: bore centre above the rail top, measured
S0 = 166.75               # z = (S0 - s) mm; rings centred at s = 127 and 206.5
SC = 1.037                # photo radius correction
OUT_DIR = os.path.join(K.REPO, 'assets', 'weapons', 'optics', 'sb_pm2_3_12')
RINGS_S = (127.0, 206.5)
RING_W = 22.2             # ring width along the tube (estimate; not published)


def Z(s):
    return (S0 - s) * MM


def A(s, x=0.0, y=0.0):
    return (x * MM, AXIS_Y + y * MM, Z(s))


def prof(pts):
    return [(s * MM, r * MM) for s, r in pts]


def build():
    wr.reset()
    m = dict(
        anod=wr.mat('T12 hard anodised', (0.024, 0.025, 0.027), 0.2, 0.5),
        ring=wr.mat('T12 ring anodised', (0.032, 0.033, 0.035), 0.2, 0.62),
        bore=K.paint_mat('T12 bore black paint', (0.006, 0.006, 0.006), 0.9),
        white=K.paint_mat('T12 white marking paint', (0.82, 0.82, 0.80), 0.55),
        yellow=K.paint_mat('T12 yellow marking paint', (0.85, 0.66, 0.05), 0.5),
        engrave=wr.mat('T12 ring engraving', (0.30, 0.30, 0.31), 0.4, 0.55),
        steel=wr.mat('T12 screw black oxide steel', (0.05, 0.05, 0.052), 0.7, 0.42),
        nut=wr.mat('T12 nut parkerised steel', (0.035, 0.035, 0.034), 0.35, 0.65),
        coat=K.glass_mat('T12 objective lens glass blue-green coating', (0.05, 0.17, 0.13), 0.5),
        ocular=K.glass_mat('T12 ocular lens glass amber coating', (0.30, 0.20, 0.08), 0.35),
        inner=K.glass_mat('T12 inner lens glass', (0.02, 0.035, 0.04), 0.85, 0.05),
    )
    ax = (0, 0, -1)
    org = A(0)
    objs = []
    R_OBJ, R_TUBE, R_OC = 28.5, 17.0, 21.55

    # --- main tube, objective bell, rear housing, eyepiece ------------------
    outer = [(0, 26.0), (0, 27.7), (0.8, R_OBJ), (59.0, R_OBJ), (61.5, 28.2), (64.0, 27.6), (98.5, 18.2), (101.0, 17.4), (103.5, R_TUBE),
             (227.0, R_TUBE), (227.3, 17.6), (227.6, 18.05), (256.6, 18.05), (280.6, 18.05), (281.0, 18.6), (283.5, 21.0), (286.0, R_OC),
             (322.0, R_OC), (322.6, 21.0), (323.2, 20.1), (331.4, 20.1), (332.0, 20.8), (333.0, R_OC), (337.0, R_OC), (338.5, 21.0),
             (340.8, 20.2), (342.0, 19.0), (342.0, 17.6), (341.0, 17.1), (340.4, 16.9)]
    inner = [(340.4, 14.0), (106.0, 14.0), (101.0, 15.2), (64.0, 25.3), (5.8, 25.3), (5.8, 25.7), (0.6, 25.7), (0.25, 26.0)]
    body = lathe('Body', prof(outer + inner), m['anod'], org, ax, seg=48, closed=True)
    # turret saddle 151-186 mm, 18.2 above / 19.75 below the axis (traced), round side bosses
    sil = wr.rounded_rect(Z(168.5), AXIS_Y - 0.8 * MM, 35.0 * MM, 37.9 * MM, 7.5 * MM, seg=6)
    saddle = wr.extrude_zy('Saddle', sil, -20.0 * MM, 20.0 * MM, m['anod'])
    bevel(saddle, 1.4 * MM, 2, 30)
    bosses = [lathe('Boss', prof([(0.0, 0), (0.0, 18.0), (22.3, 18.0), (22.3, 0)]), m['anod'], A(168.5), (sx, 0, 0), seg=40) for sx in (-1, 1)]
    body = wr.join('Body', [body, saddle] + bosses)
    wr.assign_faces(body, m['bore'], lambda x, y, z: math.hypot(x, y - AXIS_Y) < 25.4 * MM and Z(340.0) < z < Z(6.0) and
                    math.hypot(x, y - AXIS_Y) < (14.2 * MM if z < Z(105) else 25.4 * MM))
    objs.append(body)

    # --- elevation turret: two-turn scale, ribbed grip, cap with turn windows
    eorg = A(168.5)
    up = (0, 1, 0)
    elev = lathe('ElevationTurret', prof([(16.0, 0), (16.0, 17.9), (18.2, 17.9), (18.8, 17.3), (19.3, 16.25), (36.4, 16.25), (36.8, 16.55),
                                          (45.0, 16.55), (45.4, 13.4), (49.6, 13.4), (50.4, 12.6), (50.4, 0)]),
                 m['anod'], eorg, up, seg=48)
    elev = wr.join('ElevationTurret', [elev, ribbed_band('Grip', eorg, up, 17.2 * MM, 36.8 * MM, 45.0 * MM, 36, 0.6 * MM, m['anod'])])
    objs.append(elev)

    # --- windage turret (right, -X) and side-focus parallax (left, +X) ------
    side_prof = prof([(19.0, 0), (19.0, 17.6), (22.3, 17.6), (22.8, 17.0), (23.2, 16.25), (31.5, 16.25), (31.9, 16.65),
                      (38.0, 16.65), (38.6, 16.0), (39.0, 15.4), (39.0, 0)])
    wind = lathe('WindageTurret', side_prof, m['anod'], eorg, (-1, 0, 0), seg=48)
    wind = wr.join('WindageTurret', [wind, ribbed_band('Grip', eorg, (-1, 0, 0), 17.3 * MM, 31.9 * MM, 38.0 * MM, 36, 0.6 * MM, m['anod'])])
    objs.append(wind)
    para = lathe('ParallaxTurret', side_prof, m['anod'], eorg, (1, 0, 0), seg=48)
    para = wr.join('ParallaxTurret', [para, ribbed_band('Grip', eorg, (1, 0, 0), 17.3 * MM, 31.9 * MM, 38.0 * MM, 36, 0.6 * MM, m['anod'])])
    objs.append(para)

    # --- illumination knob with its battery cap (left, on the rear housing) -
    iorg = A(242.0)
    illum = lathe('IlluminationTurret', prof([(16.0, 0), (16.0, 13.9), (22.2, 13.9), (22.6, 12.95), (30.8, 12.95), (31.2, 12.7), (31.4, 12.4), (31.4, 0)]),
                  m['anod'], iorg, (1, 0, 0), seg=48)
    illum = wr.join('IlluminationTurret', [illum, ribbed_band('Grip', iorg, (1, 0, 0), 13.5 * MM, 22.6 * MM, 30.8 * MM, 32, 0.55 * MM, m['anod'])])
    objs.append(illum)
    capd = lathe('BatteryCapDisc', prof([(31.2, 0), (31.2, 12.0), (32.6, 12.0), (33.0, 11.6), (33.0, 0)]), m['anod'], iorg, (1, 0, 0), seg=48)
    bars = []
    for k in range(2):
        rot = math.radians(90 * k)   # '+' grip bars, as on the real battery cap
        dz, dy = math.cos(rot), math.sin(rot)
        b = wr.box('Bar', (0, 0, 0), (4.0 * MM, 3.0 * MM, 15.0 * MM), m['anod'])
        b.location = (0, 0, 0)
        import mathutils
        R = mathutils.Matrix.Rotation(-rot, 4, 'X')
        b.matrix_world = mathutils.Matrix.Translation(K.V((35.5 * MM, AXIS_Y, Z(242.0)))) @ R
        wr.apply(b)
        bevel(b, 0.8 * MM, 2, 30)
        bars.append(b)
    objs.append(wr.join('BatteryCap', [capd] + bars))

    # --- power ring ----------------------------------------------------------
    ring = lathe('PowerRing', prof([(256.7, 18.05), (256.8, 19.9), (271.6, 19.9), (272.0, 19.75), (279.9, 19.75), (280.5, 19.1), (280.6, 18.05)]),
                 m['anod'], org, ax, seg=56, closed=True)
    ring = wr.join('PowerRing', [ring, ribbed_band('Grip', org, ax, 20.5 * MM, 256.9 * MM, 271.7 * MM, 32, 0.6 * MM, m['anod'], chamfer=0.6 * MM)])
    objs.append(ring)

    # --- glass ----------------------------------------------------------------
    objs.append(lathe('ObjectiveLens', prof([(13.4, 0), (13.6, 12.0), (14.0, 25.4), (16.6, 25.4), (16.4, 0)]), m['coat'], org, ax, seg=64))
    objs.append(disc('InnerLens', A(70.0), (0, 0, 1), 22.0 * MM, m['inner'], 48))
    # Eye side of the bore shoulder at s 340.4 (at 340.3 the 14 mm shoulder hid
    # the glass rim and cut the eyepiece field from 21.1 to about 17.7 deg).
    objs.append(disc('OpticGlassRear', A(340.5), (0, 0, -1), 16.8 * MM, m['ocular'], 48))

    # --- markings (in-game maker TSURUGI KOGAKU; real names only in metadata)
    W, Y = m['white'], m['yellow']
    marks = []
    # elevation: 0.1 mrad clicks, 12 mrad a turn, first turn white 0-11, second yellow 12-23
    ent = []
    for k in range(120):
        ent.append((k * 3.0, 2.3 * MM if k % 10 == 0 else (1.6 * MM if k % 5 == 0 else 1.0 * MM)))
    marks.append(tick_marks('ElevTicks', eorg, up, (0, 0, -1), 16.25 * MM, 19.6 * MM, ent, 0.17 * MM, W))
    for k in range(12):
        ang = math.radians(k * 30.0)
        d = (-math.sin(ang), 0, -math.cos(ang))
        marks.append(stamp('ElevNum%d' % k, str(k), 4.4 * MM, on_drum(Vector(eorg) + Vector((0, 25.6 * MM, 0)), up, d, 16.25 * MM), W))
        marks.append(stamp('ElevNumB%d' % k, str(k + 12), 4.4 * MM, on_drum(Vector(eorg) + Vector((0, 31.9 * MM, 0)), up, d, 16.25 * MM), Y))
    # turn-indicator windows on the cap (yellow), four round the cap
    for k in range(8):
        ang = math.radians(22.5 + 45 * k)
        d = (math.sin(ang), 0, -math.cos(ang))
        marks.append(tick_marks('CapWindow%d' % k, eorg, up, d, 13.4 * MM, 46.4 * MM, [(0.0, 2.4 * MM)], 2.2 * MM, Y))
    # windage drum: R arrows and 0-5 each way
    wd = Vector(eorg)
    for k in range(-5, 6):
        ang = math.radians(k * 30.0)
        d = (0, math.cos(ang), math.sin(ang))
        marks.append(stamp('WindNum%d' % k, str(abs(k)), 2.8 * MM, on_drum(wd + Vector((-27.4 * MM, 0, 0)), (-1, 0, 0), d, 16.25 * MM), W))
    went = [(k * 15.0, 1.9 * MM if k % 2 == 0 else 1.2 * MM) for k in range(-11, 12)]
    marks.append(tick_marks('WindTicks', wd, (-1, 0, 0), (0, 1, 0), 16.25 * MM, 23.4 * MM, went, 0.17 * MM, W))
    # windage cap face
    wf = wd + Vector((-39.0 * MM, 0, 0))
    marks.append(stamp('WindFaceClick', '1 CLICK = 0.1MRAD', 3.4 * MM, on_arc(wf, (0, 0, 1), (0, 1, 0), 8.4 * MM, 90, True), W))
    marks.append(stamp('WindFaceModel', 'T II', 4.8 * MM, on_plane(wf + Vector((0, -10.0 * MM, 0)), (0, 0, 1), (0, 1, 0)), W))
    # parallax drum distances (m) and face
    for k, txt in enumerate(('50', '100', '200', '300', '500', '1000', 'INF')):
        ang = math.radians(-75 + k * 25.0)
        d = (0, math.cos(ang), -math.sin(ang))
        marks.append(stamp('Para%s' % txt, txt if txt != 'INF' else 'âˆž', 2.4 * MM, on_drum(wd + Vector((27.4 * MM, 0, 0)), (1, 0, 0), d, 16.25 * MM), W))
    # dot-and-ring on both side caps (as the real caps)
    for sx, name in ((-1, 'Wind'), (1, 'Para')):
        cface = wd + Vector((sx * 39.0 * MM, 0, 0))
        marks.append(lathe(name + 'CapRing', prof([(0.0, 4.6), (0.0, 5.1), (0.04, 5.1), (0.04, 4.6)]), W, cface, (sx, 0, 0), seg=40, closed=True))
        marks.append(lathe(name + 'CapDot', prof([(0.0, 0), (0.0, 0.8), (0.04, 0.8), (0.04, 0)]), W, cface, (sx, 0, 0), seg=16))
    # illumination positions 1-11 on the knob base
    for k in range(11):
        ang = math.radians(-100 + k * 20.0)
        d = (0, math.cos(ang), -math.sin(ang))
        marks.append(stamp('Illum%d' % (k + 1), str(k + 1), 2.0 * MM, on_drum(Vector(iorg) + Vector((20.0 * MM, 0, 0)), (1, 0, 0), d, 13.9 * MM), W))
    # magnification 3-12 round the front of the eyepiece
    for k in range(10):
        ang = math.radians(90 + 22.5 * k)
        d = (math.cos(ang), math.sin(ang), 0)
        marks.append(stamp('Mag%d' % (k + 3), str(k + 3), 3.4 * MM, on_drum(A(276.0), (0, 0, -1), d, 19.75 * MM), W))
    marks.append(lathe('MagIndexDot', prof([(0.0, 0), (0.0, 0.7), (0.04, 0.7), (0.04, 0)]), W, A(286.8, 0, R_OC), (0, 1, 0), seg=16))
    # maker on both sides of the eyepiece, model and origin on top
    for sx in (1, -1):
        d = (sx, 0, 0)
        along = (0, 0, -1) if sx > 0 else (0, 0, 1)
        marks.append(stamp('MakerA%d' % sx, 'TSURUGI', 4.6 * MM, on_tube(A(305.4 if sx > 0 else 310.6), along, d, R_OC * MM), W, align='RIGHT'))
        cdot = Vector(A(308.0)) + Vector(d) * (R_OC + 0.04) * MM
        marks.append(lathe('MakerRing%d' % sx, prof([(0.0, 1.55), (0.0, 1.95), (0.04, 1.95), (0.04, 1.55)]), W, cdot, d, seg=24, closed=True))
        marks.append(lathe('MakerDot%d' % sx, prof([(0.0, 0), (0.0, 0.55), (0.04, 0.55), (0.04, 0)]), W, cdot, d, seg=12))
        marks.append(stamp('MakerB%d' % sx, 'KOGAKU', 4.6 * MM, on_tube(A(310.6 if sx > 0 else 305.4), along, d, R_OC * MM), W, align='LEFT'))
    topc = (0, 0, -1)
    marks.append(stamp('TopModel', '3-12x50', 2.4 * MM, on_drum(A(291.0), topc, (0, 1, 0), R_OC * MM), W))
    marks.append(stamp('TopName', 'T II', 3.0 * MM, on_drum(A(301.0), topc, (0, 1, 0), R_OC * MM), W))
    marks.append(stamp('TopOrigin', 'Made in Japan', 2.2 * MM, on_drum(A(311.5), topc, (0, 1, 0), R_OC * MM), W))
    marks.append(stamp('TopDiopter', '+ 0 -', 2.4 * MM, on_drum(A(321.0), topc, (0, 1, 0), R_OC * MM), W))
    objs.append(wr.join('Markings', [x for x in marks if x is not None]))

    # --- Badger-pattern 34 mm rings ----------------------------------------
    half = [(0, 20.2), (7.5, 20.2), (24.0, 8.7), (24.0, -8.9), (18.0, -13.2), (18.0, -25.4), (16.4, -27.0), (16.4, -32.5),
            (8.8, -32.5), (10.6, -29.7), (7.84, -26.9)]
    outline = half + [(-x, y) for x, y in reversed(half) if x != 0]
    outline = [p for p in outline]
    bases, caps, hardware, engr = [], [], [], []
    for i, s in enumerate(RINGS_S):
        zc = Z(s)
        z0, z1 = zc - RING_W / 2 * MM, zc + RING_W / 2 * MM
        pts = [(x * MM, AXIS_Y + y * MM) for x, y in outline]
        rb = wr.extrude_xy('RingBase', pts, z0, z1, m['ring'])
        wr.boolean(rb, wr.cylinder('cut', (0, AXIS_Y, z0 - 0.01), (0, AXIS_Y, z1 + 0.01), 17.0 * MM, None, seg=36), 'DIFFERENCE')
        rc = rb.copy()
        rc.data = rb.data.copy()
        bpy.context.collection.objects.link(rc)
        wr.boolean(rb, wr.box('cut', (0, AXIS_Y + (3.9 + 15) * MM, zc), (60 * MM, 30 * MM, 40 * MM), None), 'DIFFERENCE')
        wr.boolean(rc, wr.box('cut', (0, AXIS_Y + (4.5 - 30) * MM, zc), (60 * MM, 60 * MM, 40 * MM), None), 'DIFFERENCE')
        # cross-bolt hole
        wr.boolean(rb, wr.cylinder('cut', (-0.03, AXIS_Y - 23.9 * MM, zc), (0.03, AXIS_Y - 23.9 * MM, zc), 3.1 * MM, None, seg=16), 'DIFFERENCE')
        # six cap screws in the 45-degree facets, three a side (Torx)
        nrm = Vector((11.5, 16.5, 0)).normalized()
        for sx in (-1, 1):
            n = Vector((sx * nrm.x, nrm.y, 0))
            for dz in (-7.0, 0.0, 7.0):
                c = Vector((sx * 15.75 * MM, AXIS_Y + 14.45 * MM, zc + dz * MM))
                wr.boolean(rc, wr.cylinder('cut', c - n * 0.002, c + n * 0.004, 2.8 * MM, None, seg=8), 'DIFFERENCE')
                hardware.append(socket_head('CapScrew', c - n * 0.0013, n, 5.3 * MM, 1.0 * MM, m['steel'], 'torx', 10))
        bevel(rb, 0.5 * MM, 1, 30)
        bevel(rc, 0.5 * MM, 1, 30)
        rb.name = 'RingBase%d' % i
        bases.append(rb)
        caps.append(rc)
        # cross bolt: round head right, hex nut and domed bolt end left
        hardware.append(lathe('BoltHead', prof([(18.0, 0), (18.0, 5.0), (19.2, 5.0), (19.8, 4.4), (19.8, 0)]), m['nut'], A(s, 0, -23.9), (-1, 0, 0), seg=12))
        nut = lathe('Nut', prof([(18.0, 0), (18.0, 6.7), (27.0, 6.7), (27.6, 6.1), (27.6, 0)]), m['nut'], A(s, 0, -23.9), (1, 0, 0), seg=6, angle=20, phase=math.radians(30))
        bevel(nut, 0.35 * MM, 2, 25)
        hardware.append(nut)
        hardware.append(lathe('BoltEnd', prof([(27.5, 0), (27.5, 3.0), (28.4, 2.7), (29.0, 1.6), (29.2, 0)]), m['nut'], A(s, 0, -23.9), (1, 0, 0), seg=12))
        # engraving on the ring's front face (in-game part number and maker)
        face_z = z1 + 0.03 * MM
        engr.append(stamp('RingNo%d' % i, 'R3410', 3.4 * MM, on_plane((0, AXIS_Y - 19.3 * MM, face_z), (1, 0, 0), (0, 1, 0)), m['engrave']))
        engr.append(stamp('RingMk%d' % i, 'SHINRAI', 3.0 * MM, on_plane((0, AXIS_Y - 23.6 * MM, face_z), (1, 0, 0), (0, 1, 0)), m['engrave']))
    objs.append(wr.join('Rings', bases))
    objs.append(wr.join('RingCaps', caps))
    objs.append(wr.join('RingHardware', hardware))
    objs.append(wr.join('RingEngraving', engr))
    return objs, m


def main():
    objs, m = build()
    scope = [o for o in objs if not o.name.startswith('Ring')]
    rings = [o for o in objs if o.name.startswith('Ring')]
    slo, shi = K.bbox_mm(scope)
    rlo, rhi = K.bbox_mm([o for o in rings if o.name in ('Rings', 'RingCaps')])
    K.report('T12', objs, {
        'scope length (342)': (shi.z - slo.z, 342.0),
        'main tube diameter (34)': (34.0, 34.0),
        'objective outer diameter (57)': (2 * 28.5, 57.0),
        'ocular outer diameter (43.1)': (2 * 21.55, 43.1),
        'tube bottom to turret top (traced 67.4)': (shi.y - (AXIS_Y * 1000 - 17.0), 65.0 * SC),
        'width across side turrets (top photo ~78)': (shi.x - slo.x, 78.0),
        'ring bore centre above rail (meas. 26.9)': (AXIS_Y * 1000, 26.9),
        'ring width across (meas. 48)': (rhi.x - rlo.x, 48.0),
    })
    os.makedirs(OUT_DIR, exist_ok=True)
    if K.want_bake():
        bakeable = [o for o in objs if o.name in ('Body', 'ElevationTurret', 'WindageTurret', 'ParallaxTurret', 'IlluminationTurret',
                                                  'BatteryCap', 'PowerRing', 'Rings', 'RingCaps')]
        wr.bake_masks(bakeable, os.path.join(OUT_DIR, 'baked'), sizes={'Body': 2048, 'Rings': 1024, 'RingCaps': 1024, 'ElevationTurret': 1024,
                                                                     'WindageTurret': 1024, 'ParallaxTurret': 1024, 'PowerRing': 1024,
                                                                     'IlluminationTurret': 512, 'BatteryCap': 512}, samples=16)
    wr.export(os.path.join(OUT_DIR, 'sb_pm2_3_12_geometry.glb'), objs)
    print('T12 EXPORTED')


if __name__ == '__main__':
    main()
