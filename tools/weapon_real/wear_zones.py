"""Cause-driven wear bake for the real-counterpart guns (first used by the RAIDEN / M4A1).

wr.bake_masks() lets a large noise decide where edges wear through. On a real
service rifle wear has a cause and a place: the hands, the sling, the cheek,
magazine changes, the holster, the ground. This bake takes a list of contact
zones (capsules in the gun's own frame, in millimetres), and only edges and
faces inside a zone wear in earnest; everywhere else gets just the light
lightening every exposed edge of an issued rifle shows.

Two textures per part, laid out on one smart-projected UV set:
  <Part>_masks.png   R edge wear through to bare metal, G crevice dirt, B AO
                     (same channels as wr.bake_masks, so the shader's existing
                     mask path reads it)
  <Part>_masks2.png  R handling polish on faces (anodising and phosphate rubbed
                     smooth and a shade lighter by hands, cheek and kit), G carbon
                     (muzzle, port, bolt), B brass smear (cases striking the
                     deflector and the rear of the port)

Zone kinds: 'wear' (edges through to metal, faces polished), 'rub' (faces
polished, edges a little), 'carbon', 'brass'. A zone is
(kind, (d, y, z), (d, y, z), radius_mm, strength); d = mm behind the muzzle,
y = mm above the bore, z = mm to the gun's left. The frame is mapped to
Blender by a callback so each builder keeps its own origin.

The zone edge is never a clean circle: wear thins out raggedly, so the
distance is perturbed by a 6-12 mm noise; inside a wear zone the edge is
broken by a 2-4 mm noise (finish lets go in flakes, not as a painted line).
Everything is evaluated per pixel in OSL from the real geometry (bevel-normal
edges, ambient occlusion) - no texture photos, no overlays.
"""
import os, math
import bpy

KINDS = {'wear': 0, 'rub': 1, 'carbon': 2, 'brass': 3}


def _osl(zones, to_gun):
    """OSL source: Position (Blender, metres) -> gun frame mm -> zone fields."""
    sx, sy, sz, ox, oy, oz = to_gun
    lines = []
    for kind, a, b, r, s in zones:
        lines.append('    zone(%d, point(%f,%f,%f), point(%f,%f,%f), %f, %f, q, W, R, C, B);'
                     % (KINDS[kind], a[0], a[1], a[2], b[0], b[1], b[2], r, s))
    body = '\n'.join(lines)
    return '''
void zone(int kind, point a, point b, float r, float s, point q,
          output float W, output float R, output float C, output float B)
{
    vector ab = b - a;
    float L = dot(ab, ab);
    float t = L > 1e-6 ? clamp(dot(q - a, ab) / L, 0.0, 1.0) : 0.0;
    float d = length(q - (a + t * ab));
    // Ragged boundary: wear thins out over a third of the radius, unevenly.
    float n = noise("perlin", q * 0.11) * 0.5 + noise("perlin", q * 0.23 + 7.1) * 0.25;
    // Wear and brass thin out raggedly; soot and rubbing fade more evenly.
    float rag = kind == 0 ? 0.35 : (kind == 3 ? 0.3 : (kind == 1 ? 0.2 : 0.1));
    d += n * r * rag;
    float g = s * (1.0 - smoothstep(r * 0.55, r, d));
    if (kind == 0) { W = max(W, g); R = max(R, g * 0.6); }
    else if (kind == 1) { R = max(R, g); W = max(W, g * 0.25); }
    else if (kind == 2) { C = max(C, g); }
    else { B = max(B, g); }
}

shader wear_zones(point Pos = P, normal Nrm = N, normal BevN = N, normal BevL = N, float AO = 1.0,
                  output float Wear = 0, output float Dirt = 0, output float Polish = 0,
                  output float Carbon = 0, output float Brass = 0, output float Occl = 1)
{
    // Blender (x, y, z) -> gun frame mm (d behind muzzle, y above bore, z left).
    point q = point((Pos[0] - %f) * %f, (Pos[2] - %f) * %f, (-Pos[1] - %f) * %f);
    float W = 0, R = 0, C = 0, B = 0;
%s
    // Sharp machined edges (0.9 mm probe) and the broad rounds of moulded and
    // radiused parts (3 mm probe), both convex-only through the AO term.
    float edge = clamp(max((1.0 - dot(Nrm, BevN)) * 9.0, (1.0 - dot(Nrm, BevL)) * 5.0), 0.0, 1.0);
    float exposed = AO * AO;
    // Finish lets go in flakes along a worn edge.
    float chips = clamp((noise("uperlin", q * 0.38) - 0.22) * 2.4, 0.0, 1.0);
    float flake = mix(0.45, 1.0, chips);
    // Every exposed edge of an issued rifle is a little lighter (0.12); inside
    // a contact zone it goes through to metal.
    Wear = clamp(edge * exposed * (0.12 + 1.7 * W) * flake + W * W * W * 0.1 * exposed, 0.0, 1.0);
    // Faces in contact: smoothed and a shade lighter, in the palm/cheek-sized
    // patch the zone describes, uneven like real rubbing.
    float rubn = mix(0.75, 1.0, noise("uperlin", q * 0.07 + 3.3));
    Polish = clamp(R * exposed * rubn, 0.0, 1.0);
    // Soot sits thickest in the recesses next to its source.
    Carbon = clamp(C * mix(0.75, 1.0, 1.0 - AO) * mix(0.88, 1.0, noise("uperlin", q * 0.3)), 0.0, 1.0);
    Brass = clamp(B * mix(0.4, 1.0, noise("uperlin", q * 0.5 + 2.0)), 0.0, 1.0);
    // Dirt and old oil in real crevices only, a little thicker near carbon.
    Dirt = clamp(pow(1.0 - AO, 1.6) * mix(0.55, 1.05, noise("uperlin", q * 0.06)) + C * 0.15 * (1.0 - AO), 0.0, 1.0);
    Occl = AO;
}
''' % (ox, sx, oy, sy, oz, sz, body)


def bake(objects, out_dir, zones, to_gun, sizes=None, samples=24, wear_radius=0.0009, ao_distance=0.012,
         isolate=(), margin=8):
    """zones: {object name: [zone, ...]} (a '*' entry applies to every part).
    to_gun: (sx, sy, sz, ox, oy, oz) so gun mm = ((Bx-ox)*sx, (Bz-oy)*sy, (-By-oz)*sz)."""
    os.makedirs(out_dir, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.shading_system = True  # OSL
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.render.bake.margin = margin
    sizes = sizes or {}
    for o in objects:
        if o.type != 'MESH':
            continue
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        # One clean UV set: joined parts can carry several (primitives, text),
        # and the exporter's TEXCOORD_0 must be the layer the bake used.
        for uv in list(o.data.uv_layers):
            o.data.uv_layers.remove(uv)
        uv = o.data.uv_layers.new(name='UVMap')
        o.data.uv_layers.active = uv
        uv.active_render = True
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.003, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode='OBJECT')
        size = sizes.get(o.name, 2048)
        part_zones = list(zones.get('*', [])) + list(zones.get(o.name, []))
        text = bpy.data.texts.new(o.name + '_wear.osl')
        text.from_string(_osl(part_zones, to_gun))
        imgs = []
        for suffix in ('_masks', '_masks2'):
            img = bpy.data.images.new(o.name + suffix, size, size, alpha=False, float_buffer=False)
            img.colorspace_settings.name = 'Non-Color'
            imgs.append(img)
        bm = bpy.data.materials.new(o.name + '_wearbake')
        bm.use_nodes = True
        nt = bm.node_tree
        for n in list(nt.nodes):
            nt.nodes.remove(n)
        out = nt.nodes.new('ShaderNodeOutputMaterial')
        emit = nt.nodes.new('ShaderNodeEmission')
        geo = nt.nodes.new('ShaderNodeNewGeometry')
        bev = nt.nodes.new('ShaderNodeBevel')
        bev.samples = 8
        bev.inputs['Radius'].default_value = wear_radius
        bevl = nt.nodes.new('ShaderNodeBevel')
        bevl.samples = 8
        bevl.inputs['Radius'].default_value = 0.003
        ao = nt.nodes.new('ShaderNodeAmbientOcclusion')
        ao.samples = 16
        ao.inputs['Distance'].default_value = ao_distance
        osl = nt.nodes.new('ShaderNodeScript')
        osl.mode = 'INTERNAL'
        osl.script = text
        if 'Pos' not in osl.inputs:
            raise RuntimeError('OSL script did not compile (no Pos socket)')
        nt.links.new(geo.outputs['Position'], osl.inputs['Pos'])
        nt.links.new(geo.outputs['Normal'], osl.inputs['Nrm'])
        nt.links.new(bev.outputs['Normal'], osl.inputs['BevN'])
        nt.links.new(bevl.outputs['Normal'], osl.inputs['BevL'])
        nt.links.new(ao.outputs['AO'], osl.inputs['AO'])
        comb = nt.nodes.new('ShaderNodeCombineColor')
        nt.links.new(comb.outputs['Color'], emit.inputs['Color'])
        nt.links.new(emit.outputs['Emission'], out.inputs['Surface'])
        tex = nt.nodes.new('ShaderNodeTexImage')
        nt.nodes.active = tex
        saved = [m for m in o.data.materials]
        for i in range(len(o.data.materials)):
            o.data.materials[i] = bm
        if not saved:
            o.data.materials.append(bm)
        hidden = [x for x in objects if o.name in isolate and x is not o and not x.hide_render]
        for x in hidden:
            x.hide_render = True
        for img, chans in zip(imgs, (('Wear', 'Dirt', 'Occl'), ('Polish', 'Carbon', 'Brass'))):
            for i, ch in enumerate(chans):
                for l in list(comb.inputs[i].links):
                    nt.links.remove(l)
                nt.links.new(osl.outputs[ch], comb.inputs[i])
            tex.image = img
            bpy.ops.object.select_all(action='DESELECT')
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.bake(type='EMIT', use_clear=True)
            img.filepath_raw = os.path.join(str(out_dir), img.name + '.png')
            img.file_format = 'PNG'
            img.save()
            print('BAKED', img.name, size, img.filepath_raw)
        for x in hidden:
            x.hide_render = False
        if saved:
            for i, m in enumerate(saved):
                o.data.materials[i] = m
        else:
            o.data.materials.clear()
        bpy.data.materials.remove(bm)
