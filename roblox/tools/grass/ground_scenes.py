#!/usr/bin/env python3
"""Drawn pictures of ground in use, planted by the game's own rules (GrassGround.lua runs offline on the scene).

    python ground_scenes.py <out_dir> <luau> <scene>:<today|new>[:<width>[:<samples>]] ...     (needs bpy)
    scenes: camp, street, canal, wood

The buildings are stand-ins for the towns' own models. Light, mist and materials are a renderer's, not Roblox's.
What is true to the game: the plant meshes, their sizes, colours and places. Needs <out_dir>/../new.json.
"""
import json, math, os, random, subprocess, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT, LUAU = sys.argv[1:3]
MESH = json.load(open(os.path.join(OUT, "..", "new.json")))
lin = lambda c: tuple(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c)
rgb = lambda r, g, b: (r / 255, g / 255, b / 255)
mix = lambda a, b, t: tuple(p + (q - p) * t for p, q in zip(a, b))
LOOK, PAINT = "/mnt/project-files/lumengard-look/", os.path.join(OUT, "..", "paint")
FOG = dict(col=rgb(176, 164, 168), dist=150, start=26)
R = random.Random(5)


# ---- materials: one factory, so every surface melts into the same mist ---------------------------------------------
def material(name, col, kind="plain", scale=1.0, col2=None, rough=.9, bump=.3, img=None, tile=(42, 28), turn=False, rimg=None, blend=None):
    key = f"{name}"
    if key in bpy.data.materials: return bpy.data.materials[key]
    m = bpy.data.materials.new(key); m.use_nodes = True
    nt = m.node_tree; N, L = nt.nodes, nt.links; N.clear()
    def node(t, **kw):
        n = N.new(t)
        for k, v in kw.items(): setattr(n, k, v)
        return n
    out, bs = node("ShaderNodeOutputMaterial"), node("ShaderNodeBsdfPrincipled")
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Specular IOR Level"].default_value = .25
    co = node("ShaderNodeTexCoord"); src = co.outputs["Object"]
    mp = node("ShaderNodeMapping"); L.new(src, mp.inputs[0])
    a, b = (*lin(col), 1), (*lin(col2 or mix(col, (0, 0, 0), .3)), 1)
    def mixc(f, x, y):
        n = node("ShaderNodeMix", data_type="RGBA"); 
        if hasattr(f, "links"): L.new(f, n.inputs[0])
        else: n.inputs[0].default_value = f
        for i, v in ((6, x), (7, y)):
            if hasattr(v, "links"): L.new(v, n.inputs[i])
            else: n.inputs[i].default_value = v
        return n.outputs[2]
    def noise(sc, det=4, vec=None):
        n = node("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = sc; n.inputs["Detail"].default_value = det
        L.new(vec or mp.outputs[0], n.inputs["Vector"]); return n.outputs[0]
    def ramp(f, p, q):
        n = node("ShaderNodeMapRange"); L.new(f, n.inputs[0]); n.inputs[1].default_value, n.inputs[2].default_value = p, q; return n.outputs[0]
    height = None
    moss = None
    if kind == "mossy":
        kind, moss = "wood", noise(1.1, 5, src)
    if kind == "bark": moss = noise(1.1, 5, src)
    if kind == "plain":
        c = mixc(ramp(noise(.5 * scale), .35, .7), a, b)
    elif kind == "leafy":  # vertex colour x object colour
        vc, oi = node("ShaderNodeVertexColor", layer_name="Col"), node("ShaderNodeObjectInfo")
        n = node("ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY"); n.inputs[0].default_value = 1
        L.new(vc.outputs[0], n.inputs[6]); L.new(oi.outputs["Color"], n.inputs[7]); c = n.outputs[2]
    elif kind in ("bark", "leaves"):  # a picture on the model's own unwrap; leaves: x object colour, see-through where the picture is
        uv, t = node("ShaderNodeUVMap"), node("ShaderNodeTexImage"); t.image = bpy.data.images.load(img, check_existing=True); L.new(uv.outputs[0], t.inputs[0]); n = node("ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY"); n.inputs[0].default_value = 1; L.new(t.outputs[0], n.inputs[6]); n.inputs[7].default_value = a
        c = n.outputs[2]; height = t.outputs[0] if kind == "bark" else None; see = t.outputs[1]
        if kind == "leaves": oi = node("ShaderNodeObjectInfo"); L.new(oi.outputs["Color"], n.inputs[7])
    elif kind == "wood":
        mp.inputs["Scale"].default_value = (5 * scale, 5 * scale, .35 * scale)
        f = noise(1.6, 5); c = mixc(ramp(f, .3, .7), b, a); height = f
    elif kind == "plank":
        w = node("ShaderNodeTexBrick"); L.new(mp.outputs[0], w.inputs["Vector"]); w.inputs["Scale"].default_value = scale
        w.inputs["Color1"].default_value, w.inputs["Color2"].default_value, w.inputs["Mortar"].default_value = a, b, (*lin(mix(col, (0, 0, 0), .7)), 1)
        w.inputs["Mortar Size"].default_value = .012; w.inputs["Brick Width"].default_value = 3; w.inputs["Row Height"].default_value = .28
        c = w.outputs[0]; height = w.outputs[0]
    elif kind == "brick":  # upright faces: the pattern runs along the wall
        geo = node("ShaderNodeNewGeometry"); sep, sn, cb = node("ShaderNodeSeparateXYZ"), node("ShaderNodeSeparateXYZ"), node("ShaderNodeCombineXYZ")
        L.new(geo.outputs["Position"], sep.inputs[0]); L.new(geo.outputs["True Normal"], sn.inputs[0])
        def ma(op, x, y=None):
            n = node("ShaderNodeMath", operation=op)
            for i, v in enumerate((x, y)):
                if v is None: continue
                if hasattr(v, "links"): L.new(v, n.inputs[i])
                else: n.inputs[i].default_value = v
            return n.outputs[0]
        along = ma("ADD", ma("MULTIPLY", sep.outputs[0], sn.outputs[1]), ma("MULTIPLY", sep.outputs[1], sn.outputs[0]))
        L.new(along, cb.inputs[0]); L.new(sep.outputs[2], cb.inputs[1])
        w = node("ShaderNodeTexBrick"); L.new(cb.outputs[0], w.inputs["Vector"]); w.inputs["Scale"].default_value = scale
        w.inputs["Color1"].default_value, w.inputs["Color2"].default_value, w.inputs["Mortar"].default_value = a, b, (*lin(mix(col, (0, 0, 0), .62)), 1)
        w.inputs["Mortar Size"].default_value = .035; w.inputs["Brick Width"].default_value = 1.9; w.inputs["Row Height"].default_value = .95; w.inputs["Mortar Smooth"].default_value = .4
        damp = ramp(sep.outputs[2], 3.4, -1.5)
        c = mixc(ma("MULTIPLY", damp, ramp(noise(.6, 4, geo.outputs["Position"]), .3, .62)), w.outputs[0], (*lin(rgb(74, 80, 52)), 1)); height = ma("SUBTRACT", 1, w.outputs[1])
    elif kind == "cobble":
        v = node("ShaderNodeTexVoronoi", feature="DISTANCE_TO_EDGE"); v2 = node("ShaderNodeTexVoronoi")
        wob = node("ShaderNodeVectorMath", operation="ADD"); nn = node("ShaderNodeTexNoise"); nn.inputs["Scale"].default_value = .8
        L.new(mp.outputs[0], nn.inputs["Vector"]); L.new(mp.outputs[0], wob.inputs[0]); L.new(nn.outputs[1], wob.inputs[1])
        for q in (v, v2): L.new(wob.outputs[0], q.inputs["Vector"]); q.inputs["Scale"].default_value = scale; q.inputs["Randomness"].default_value = .72
        sp = node("ShaderNodeSeparateColor"); L.new(v2.outputs["Color"], sp.inputs[0])
        stone = mixc(sp.outputs[0], a, b); e = ramp(v.outputs[0], .02, .11)
        c = mixc(e, (*lin(rgb(52, 44, 38)), 1), stone); height = e
        dirt = ramp(noise(.17, 5), .47, .62); c = mixc(dirt, c, (*lin(rgb(74, 60, 48)), 1))
    elif kind == "mud":
        f = noise(.22, 6); c = mixc(ramp(f, .38, .62), a, b); g = noise(1.8, 5)
        peb = node("ShaderNodeTexVoronoi"); peb.inputs["Scale"].default_value = 1.5; L.new(mp.outputs[0], peb.inputs["Vector"])
        st = ramp(peb.outputs["Distance"], .13, .09); keep = ramp(noise(.5, 3), .5, .56)
        q = node("ShaderNodeMath", operation="MULTIPLY"); L.new(st, q.inputs[0]); L.new(keep, q.inputs[1]); c = mixc(q.outputs[0], c, (*lin(rgb(132, 122, 110)), 1))
        q2 = node("ShaderNodeMath", operation="ADD"); L.new(g, q2.inputs[0]); L.new(q.outputs[0], q2.inputs[1]); height = q2.outputs[0]
        n = node("ShaderNodeMapRange"); L.new(f, n.inputs[0]); n.inputs[1].default_value, n.inputs[2].default_value, n.inputs[3].default_value, n.inputs[4].default_value = .56, .66, .85, .16
        L.new(n.outputs[0], bs.inputs["Roughness"])
    elif kind in ("ground", "wall"):  # one of our painted pictures at its real size; col = what it is multiplied by
        geo, sep, cb = node("ShaderNodeNewGeometry"), node("ShaderNodeSeparateXYZ"), node("ShaderNodeCombineXYZ"); L.new(geo.outputs["Position"], sep.inputs[0])
        def ma(op, x, y):
            n = node("ShaderNodeMath", operation=op)
            for i, q in enumerate((x, y)):
                if hasattr(q, "links"): L.new(q, n.inputs[i])
                else: n.inputs[i].default_value = q
            return n.outputs[0]
        X, Y, Z = sep.outputs
        if kind == "wall":
            sn = node("ShaderNodeSeparateXYZ"); L.new(geo.outputs["True Normal"], sn.inputs[0]); X, Y = ma("ADD", ma("MULTIPLY", X, sn.outputs[1]), ma("MULTIPLY", Y, sn.outputs[0])), Z
        elif turn: X, Y = turn(ma, X, Y)
        L.new(ma("DIVIDE", X, tile[0]), cb.inputs[0]); L.new(ma("DIVIDE", Y, tile[1]), cb.inputs[1])
        def pic(path, space):
            t = node("ShaderNodeTexImage"); k = os.path.basename(path) + space; t.image = bpy.data.images.get(k) or bpy.data.images.load(path); t.image.name = k; t.image.colorspace_settings.name = space; t.interpolation = "Cubic"; L.new(cb.outputs[0], t.inputs[0]); return t.outputs[0]
        n = node("ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY"); n.inputs[0].default_value = 1; n.clamp_result = False
        L.new(pic(img, "sRGB"), n.inputs[6]); n.inputs[7].default_value = (*col, 1); c = n.outputs[2]; height = pic(img, "Non-Color")
        if blend:  # (second picture, what it is multiplied by, X or Y -> 0..1 mask): one ground running into another, ragged
            m2 = node("ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY"); m2.inputs[0].default_value = 1; m2.clamp_result = False
            L.new(pic(blend[0], "sRGB"), m2.inputs[6]); m2.inputs[7].default_value = (*blend[1], 1)
            c = mixc(ramp(ma("ADD", blend[2](ma, sep.outputs[0], sep.outputs[1]), ma("MULTIPLY", ma("SUBTRACT", noise(.35, 6, geo.outputs["Position"]), .5), 1.5)), .3, .7), c, m2.outputs[2])
        if rimg: L.new(pic(rimg, "Non-Color"), bs.inputs["Roughness"])
    elif kind == "water":
        c = mixc(ramp(noise(.12, 3), .4, .7), a, b); height = noise(.9, 3)
        bs.inputs["Specular IOR Level"].default_value = .6
    if moss is not None:  # moss creeps up from the ground, first over what faces the sky, patchy at its upper edge
        def mt(op, x, y):
            n = node("ShaderNodeMath", operation=op)
            for i, q in enumerate((x, y)):
                if hasattr(q, "links"): L.new(q, n.inputs[i])
                else: n.inputs[i].default_value = q
            return n.outputs[0]
        geo, sp, sn = node("ShaderNodeNewGeometry"), node("ShaderNodeSeparateXYZ"), node("ShaderNodeSeparateXYZ")
        L.new(geo.outputs["Position"], sp.inputs[0]); L.new(geo.outputs["True Normal"], sn.inputs[0])
        v = mt("ADD", mt("ADD", mt("MULTIPLY", mt("SUBTRACT", moss, .5), 3.4), mt("MULTIPLY", sn.outputs[2], .9)), mt("DIVIDE", mt("SUBTRACT", 2.6, sp.outputs[2]), 3.2))
        c = mixc(ramp(v, .15, .75), c, mixc(ramp(noise(3.5, 4, src), .35, .65), (*lin(rgb(66, 84, 40)), 1), (*lin(rgb(112, 128, 62)), 1)))
    if hasattr(c, "links"): L.new(c, bs.inputs["Base Color"])
    if height is not None and bump:
        bp = node("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = .25
        L.new(height, bp.inputs["Height"]); L.new(bp.outputs[0], bs.inputs["Normal"])
    surf = bs.outputs[0]
    if kind in ("leafy", "leaves"):
        d, t, ms = node("ShaderNodeBsdfDiffuse"), node("ShaderNodeBsdfTranslucent"), node("ShaderNodeMixShader")
        L.new(c, d.inputs[0]); L.new(c, t.inputs[0]); ms.inputs[0].default_value = .45; L.new(d.outputs[0], ms.inputs[1]); L.new(t.outputs[0], ms.inputs[2]); surf = ms.outputs[0]
    if FOG.get("lift"):  # Roblox lights every surface with the place's Ambient, also deep under trees
        am, ad, hue = node("ShaderNodeEmission"), node("ShaderNodeAddShader"), node("ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY"); hue.inputs[0].default_value = 1
        if hasattr(c, "links"): L.new(c, hue.inputs[6])
        else: hue.inputs[6].default_value = c
        hue.inputs[7].default_value = (*FOG["lift"], 1); L.new(hue.outputs[2], am.inputs[0]); L.new(surf, ad.inputs[0]); L.new(am.outputs[0], ad.inputs[1]); surf = ad.outputs[0]
    # mist
    cam, em, fm = node("ShaderNodeCameraData"), node("ShaderNodeEmission"), node("ShaderNodeMixShader")
    em.inputs[0].default_value = (*lin(FOG["col"]), 1); em.inputs[1].default_value = FOG.get("power", 1)
    mr = node("ShaderNodeMath", operation="SUBTRACT"); L.new(cam.outputs["View Distance"], mr.inputs[0]); mr.inputs[1].default_value = FOG["start"]
    dv = node("ShaderNodeMath", operation="DIVIDE", use_clamp=False); L.new(mr.outputs[0], dv.inputs[0]); dv.inputs[1].default_value = -FOG["dist"]
    ex = node("ShaderNodeMath", operation="EXPONENT"); L.new(dv.outputs[0], ex.inputs[0])
    iv = node("ShaderNodeMath", operation="SUBTRACT", use_clamp=True); iv.inputs[0].default_value = 1; L.new(ex.outputs[0], iv.inputs[1])
    lp = node("ShaderNodeLightPath"); mu = node("ShaderNodeMath", operation="MULTIPLY"); L.new(iv.outputs[0], mu.inputs[0]); L.new(lp.outputs["Is Camera Ray"], mu.inputs[1])
    L.new(mu.outputs[0], fm.inputs[0]); L.new(surf, fm.inputs[1]); L.new(em.outputs[0], fm.inputs[2]); L.new(fm.outputs[0], out.inputs[0])
    if kind == "leaves": hole, cut = node("ShaderNodeBsdfTransparent"), node("ShaderNodeMixShader"); L.new(see, cut.inputs[0]); L.new(hole.outputs[0], cut.inputs[1]); L.new(fm.outputs[0], cut.inputs[2]); L.new(cut.outputs[0], out.inputs[0])
    return m


def glow(name, col, power):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    e, o = nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeOutputMaterial")
    e.inputs[0].default_value = (*lin(col), 1); e.inputs[1].default_value = power; nt.links.new(e.outputs[0], o.inputs[0]); return m


# ---- shapes ------------------------------------------------------------------------------------------------------------
def solid(verts, faces, mat, at=(0, 0, 0), yaw=0, use=None, soft=False, tilt=(0, 0)):
    me = bpy.data.meshes.new("m"); me.from_pydata(verts, [], faces); me.update(); me.materials.append(mat)
    ob = bpy.data.objects.new("o", me); bpy.context.scene.collection.objects.link(ob)
    ob.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y")
    if use: ob["use"], ob["wear"], ob["water"] = use
    ob["soft"] = soft
    return ob


BOXF = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
def box(c, s, mat, yaw=0, tilt=(0, 0), top=1, **k):
    x, y, z = (v / 2 for v in s)
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x * top, -y * top, z), (x * top, -y * top, z), (x * top, y * top, z), (-x * top, y * top, z)]
    ob = solid(v, BOXF, mat, c, yaw, tilt=tilt, **k); ob["shut"] = True; return ob


def beam(a, b, w, mat, n=6, w2=None, **k):
    a, b = Vector(a), Vector(b); d = b - a; q = d.to_track_quat("Z", "Y").to_matrix().to_4x4(); w2 = w if w2 is None else w2
    v = [(math.cos(i / n * math.tau) * r, math.sin(i / n * math.tau) * r, h) for h, r in ((0, w), (d.length, w2)) for i in range(n)]
    f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    ob = solid(v, f, mat, **k); ob.matrix_world = Matrix.Translation(a) @ q; return ob


def lathe(rings, mat, at, n=12, yaw=0, tilt=(0, 0), **k):
    v = [(math.cos(i / n * math.tau) * r, math.sin(i / n * math.tau) * r, z) for z, r in rings for i in range(n)]
    f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(rings) - 1) for i in range(n)]
    f += [tuple(range(n))[::-1], tuple(range((len(rings) - 1) * n, len(rings) * n))]
    return solid(v, f, mat, at, yaw, tilt=tilt, **k)


def sheet(fn, nx, ny, mat, two=False, **k):
    v = [fn(i / nx, j / ny) for j in range(ny + 1) for i in range(nx + 1)]
    f = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)]
    return solid(v, f, mat, **k)


def blob(c, r, mat, seed, flat=.6):
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1); rr = random.Random(seed)
    for v in bm.verts: k = 1 + rr.uniform(-.14, .14); v.co = Vector((v.co.x * r * k, v.co.y * r * k, v.co.z * r * flat * k))
    me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free(); me.materials.append(mat)
    ob = bpy.data.objects.new("b", me); ob.location = c; bpy.context.scene.collection.objects.link(ob); ob["soft"] = False; return ob


def barrel(x, y, z=0, s=1, yaw=0, tilt=(0, 0)):
    lathe([(0, .95 * s), (.9 * s, 1.18 * s), (1.8 * s, 1.2 * s), (2.9 * s, .95 * s)], material("oak", rgb(118, 84, 56), "plank", 1.4, rgb(92, 62, 42)), (x, y, z), 12, yaw, tilt)
    for h in (.5, 2.3): lathe([(h * s, 1.13 * s), (h * s + .2, 1.16 * s)], material("iron", rgb(58, 56, 58)), (x, y, z), 12, yaw, tilt)


def crate(x, y, z, s, yaw=0):
    box((x, y, z + s / 2), (s, s, s), material("crate", rgb(142, 106, 70), "plank", 1.3, rgb(116, 84, 56)), yaw)
    for a in (-1, 1):
        for b in (-1, 1): box((x + (a * math.cos(yaw) - b * math.sin(yaw)) * s * .47, y + (a * math.sin(yaw) + b * math.cos(yaw)) * s * .47, z + s / 2), (.28, .28, s * 1.03), material("beam", rgb(82, 58, 42), "wood"), yaw)


def person(x, y, z, yaw, cloth, legs=rgb(58, 48, 44), cape=None, hair=rgb(60, 42, 34)):  # a blocky Roblox figure, 5.2 studs, for the size of things
    M = lambda n, c: material("p%02x%02x%02x" % tuple(int(v * 255) for v in c), c)
    def b(dx, dy, dz, s, c): box((x + dx * math.cos(yaw) - dy * math.sin(yaw), y + dx * math.sin(yaw) + dy * math.cos(yaw), z + dz), s, M("p", c), yaw, soft=True)
    for s in (-.5, .5): b(s, 0, 1, (.94, .94, 2), legs); b(s * 3, 0, 3, (.94, .94, 2), cloth)
    b(0, 0, 3, (2, 1, 2), cloth); b(0, 0, 4.6, (1.15, 1.15, 1.15), rgb(206, 164, 132)); b(0, .08, 4.95, (1.3, 1.3, .75), hair)
    if cape: b(0, .62, 2.6, (2.2, .14, 3.2), cape)


# ---- grass from the game's rules ------------------------------------------------------------------------------------------
def instances():
    data = {}
    leafy = material("leafy", (1, 1, 1), "leafy")
    def get(name):
        if name in data: return data[name]
        m = MESH[name]; w, h = m["size"]
        v = np.array(m["v"]).reshape(-1, 3, 3); n = np.array(m["n"]).reshape(-1, 3, 3); c = np.array(m["c"]).reshape(-1, 3, 3)
        seen, keep = set(), []
        for i in np.argsort(-n[:, :, 1].mean(1), kind="stable"):  # one skin instead of front and back: the one lit from above
            t = v[i]; k = tuple(sorted(tuple(np.round(p, 4)) for p in t))
            if k not in seen: seen.add(k); keep.append(i)
        v, n, c = v[keep], n[keep], c[keep]
        away = (np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]) * n.mean(1)).sum(1) < 0  # corners in the order that faces the light
        for q in (v, n, c): q[away] = q[away][:, ::-1]
        v, n, c = v.reshape(-1, 3), n.reshape(-1, 3), c.reshape(-1, 3)
        me = bpy.data.meshes.new(name); me.from_pydata([(x, -z, y) for x, y, z in v], [], [(i, i + 1, i + 2) for i in range(0, len(v), 3)])
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        l = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
        col.data.foreach_set("color", np.concatenate([l, np.ones((len(l), 1))], 1).astype(np.float32).ravel())
        me.normals_split_custom_set([(a, -k, b) for a, b, k in n]); me.materials.append(leafy); data[name] = me
        return me
    count = [0, 0]
    def put(name, x, y, z, w, h, turn, col, tilt=None):
        ob = bpy.data.objects.new("g", get(name)); bpy.context.scene.collection.objects.link(ob)
        ob.matrix_world = Matrix.Translation((x, y, z)) @ (tilt or Matrix()) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((w, w, h, 1))
        ob.color = (*lin(tuple(min(1, v) for v in col)), 1); count[0] += 1; count[1] += MESH[name]["tris"]
    return put, count


FLOWS = []  # not empty: the water of this scene runs, no lilies
PIERS = []  # x, y, direction x, y, half length, half width of the scene's moorings


def grids(x0, y0, x1, y1, step=.25):
    """What the rays of the game would find: the marked ground and the standing things, on a fine grid."""
    dg = bpy.context.evaluated_depsgraph_get(); dg.update()
    G, O = [], []
    for ob in bpy.context.scene.objects:
        if ob.type != "MESH" or ob.get("soft"): continue
        vs = [ob.matrix_world @ v.co for v in ob.data.vertices]; tree = BVHTree.FromPolygons(vs, [tuple(p.vertices) for p in ob.data.polygons])
        lo = [min(v[k] for v in vs) for k in range(3)]; hi = [max(v[k] for v in vs) for k in range(3)]
        (G if ob.get("use") else O).append((tree, lo, hi, ob))
    def inside(x, y, z):  # within a wall: the first face above is one we leave through
        return any(ob.get("shut") and lo[0] <= x <= hi[0] and lo[1] <= y <= hi[1] and lo[2] < z < hi[2] and (tree.ray_cast(Vector((x, y, z)), Vector((0, 0, 1)))[1] or Vector((0, 0, -1))).z > 0 for tree, lo, hi, ob in O)
    nx, ny = int((x1 - x0) / step), int((y1 - y0) / step)
    kind, hh, wear, wat, obs = [], [], [], [], []
    def cast(L, x, y, top):
        best, who = None, None
        for tree, lo, hi, ob in L:
            if lo[0] <= x <= hi[0] and lo[1] <= y <= hi[1]:
                h = tree.ray_cast(Vector((x, y, top)), Vector((0, 0, -1)))[0]
                if h and (best is None or h.z > best): best, who = h.z, ob
        return best, who
    for j in range(ny):
        for i in range(nx):
            x, y = x0 + (i + .5) * step, y0 + (j + .5) * step
            z, ob = cast(G, x, y, 60)
            kind.append({"Trodden": "T", "Paved": "P", "Bank": "B", "Grass": "G"}[ob["use"]] if ob else "-")
            hh.append(z or 0); wear.append(ob["wear"] if ob else 0); wat.append(ob["water"] if ob else 0)
            o = cast(O, x, y, (z or 0) + 2.6)[0]
            if ob and inside(x, y, z + .7): obs.append("2" if inside(x, y, z + 2) else "1"); continue
            obs.append(("2" if o > z + 2 else "1") if ob and o is not None and o > z + .35 else "0")
    return dict(x0=x0, y0=y0, nx=nx, ny=ny, step=step, kind="".join(kind), h=hh, wear=wear, water=wat, obs="".join(obs))


RANDOM = '''local Random={new=function(seed) local s=seed%2147483647 if s<=0 then s+=2147483646 end return {NextNumber=function(_,a,b) s=s*48271%2147483647 local v=s/2147483647 return a and a+(b-a)*v or v end} end}'''


def plants(g):
    src = open(os.path.join(HERE, "../../src/shared/GrassGround.lua")).read()
    num = lambda a: '"' + ",".join("%.2f" % v for v in a) + '"'
    lua = RANDOM + "\nlocal Ground = (function()\n" + src + "\nend)()\n" + f'''
local X0,Y0,NX,NY,S={g["x0"]},{g["y0"]},{g["nx"]},{g["ny"]},{g["step"]}
local KIND,OBS="{g["kind"]}","{g["obs"]}"
local function nums(s) local t=string.split(s,",") for i,v in t do t[i]=tonumber(v) end return t end
local H,WEAR,WAT=nums({num(g["h"])}),nums({num(g["wear"])}),nums({num(g["water"])})
local names={{T="Trodden",P="Paved",B="Bank"}}
local rays=0
local function at(x,z) local i,j=(x-X0)//S,(z-Y0)//S if i<0 or j<0 or i>=NX or j>=NY then return nil end return j*NX+i+1 end
local function full(x,z,tall) local k=at(x,z) local b=k and string.byte(OBS,k) return b==50 or (not tall and b==49) end
local ask={{rest=function() end}}
function ask.piece(x,z,rough) rays+=1 local k=at(x,z) if not k or (not rough and full(x,z)) then return nil end return names[string.sub(KIND,k,k)],H[k],WEAR[k],WAT[k],{str(bool(FLOWS)).lower()} end
local PIERS={{{",".join("{x=%f,z=%f,wx=%f,wz=%f,long=%f,half=%f}" % q for q in PIERS)}}}
if #PIERS>0 then function ask.pier(x,z) return Ground.nearPier(PIERS,x,z) end end
function ask.open() return true end
function ask.wall(x,y,z,dx,dz,reach) rays+=1 local g=at(x,z) local tall=g and y-H[g]>1.5 for i=0,reach*8 do local d=i/8 if full(x+dx*d,z+dz*d,tall) then
	local nx,nz=0,0 for a=0,15 do local c,s=math.cos(a*math.pi/8),math.sin(a*math.pi/8) if not full(x+dx*d+c*.9,z+dz*d+s*.9) then nx+=c nz+=s end end
	local l=math.sqrt(nx*nx+nz*nz) if l<.01 then return d,-dx,-dz end return d,nx/l,nz/l end end return nil end
for cx=X0//16,(X0+NX*S)//16 do for cz=Y0//16,(Y0+NY*S)//16 do
	local t=os.clock() for _,p in Ground.plants(cx,cz,ask) do print(string.format("%s %.3f %.3f %.3f %.3f %.3f %.3f %.3f %d",p.kind,p.x,p.z,p.y,p.w,p.h,p.turn,p.tone,p.own and 1 or 0)) end end end
print("RAYS",rays)
'''
    p = os.path.join(OUT, "run.lua"); open(p, "w").write(lua)
    r = subprocess.run([LUAU, p], capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr[:2000] + r.stdout[-500:])
    rows = [l.split() for l in r.stdout.splitlines()]
    print("rays", rows[-1][1], "plants", len(rows) - 1)
    return [(q[0], *map(float, q[1:8]), q[8] == "1") for q in rows[:-1]]


DEEP, FRESH, OLIVE = rgb(66, 84, 40), rgb(104, 118, 54), rgb(128, 122, 66)
def grasscol(x, y):
    n = lambda a, b, s: math.sin(x / a + s) * math.cos(y / b + s * 2)
    return mix(mix(DEEP, FRESH, .5 + .35 * n(19, 23, 1) + .15 * n(5, 7, 2)), OLIVE, max(0, .5 * n(31, 27, 4)))


def meadow(put, g, cam, height=lambda x, y: 1.0, skip=None, near=46):
    """Ordinary grass on ground marked Grass: the live rules in short (moving clumps near, thick patches under them)."""
    def at(x, y):
        i, j = int((x - g["x0"]) // g["step"]), int((y - g["y0"]) // g["step"])
        if not (0 <= i < g["nx"] and 0 <= j < g["ny"]): return None
        k = j * g["nx"] + i
        return g["h"][k] if g["kind"][k] == "G" and g["obs"][k] == "0" else None
    r = random.Random(9); x0, y0 = g["x0"], g["y0"]; x1, y1 = x0 + g["nx"] * g["step"], y0 + g["ny"] * g["step"]
    lit = lambda c, k: tuple(min(1, v * k) for v in c)
    for _ in range(int((x1 - x0) * (y1 - y0) * .5)):
        x, y = r.uniform(x0, x1), r.uniform(y0, y1); d = math.hypot(x - cam[0], y - cam[1]); z = at(x, y)
        if z is None or (d > near and r.random() < .5): continue
        k = height(x, y); put(("Clump%d" % r.randint(1, 3)) if d < 34 else "Tuft%d" % r.randint(1, 2), x, y, z - .1, 2.3 + .7 * r.random(), 1.75 * k * r.uniform(.8, 1.2), r.uniform(-.6, .6), lit(grasscol(x, y), 1.5 * r.uniform(.9, 1.1)))
    s = 5.3; i = x0
    while i < x1:
        j = y0
        while j < y1:
            x, y = i + r.uniform(0, 1), j + r.uniform(0, 1); z = at(x, y)
            if z is not None and all(at(x + a * 2, y + b * 2) is not None for a in (-1, 1) for b in (-1, 1)):
                put("Sward%d" % r.randint(1, 2), x, y, z - .08, s * 1.2, 1.4 * height(x, y), r.uniform(-.6, .6), lit(grasscol(x, y), 1.5))
            elif z is not None: put("Trodden%d" % r.randint(1, 2), x, y, z - .02, 3.4, .6, r.random() * 6, lit(grasscol(x, y), 1.3))
            j += s
        i += s


def grow(put, g, eye=(0, -99)):
    """The new ground: exactly what GrassGround answers for this scene."""
    lit = lambda c, k: tuple(min(1, v * k) for v in c)
    for kind, x, y, z, w, h, turn, tone, own in plants(g):
        if math.hypot(x - eye[0], y - eye[1]) < (15 if kind in ("Dock", "Nettle", "Dandelion") else 8): continue  # in front of the lens
        put(kind, x, y, z, w, h, math.pi - turn, (tone,) * 3 if own else lit(grasscol(x, y), 1.45 * tone))


def lawn(put, g, kinds="T", dandelions=True, hgt=.5):
    """What today's rules do with the same ground: the even short grass of settled places."""
    r = random.Random(3); s = 3.2
    lit = lambda c, k: tuple(min(1, v * k) for v in c)
    def at(x, y):
        i, j = int((x - g["x0"]) // g["step"]), int((y - g["y0"]) // g["step"])
        if not (0 <= i < g["nx"] and 0 <= j < g["ny"]): return None
        k = j * g["nx"] + i
        return g["h"][k] if g["kind"][k] in kinds and g["obs"][k] == "0" else None
    def lay(x, y, s, split):
        z = at(x, y); q = [at(x + a * s * .42, y + b * s * .42) for a in (-1, 1) for b in (-1, 1)]
        if z is None or None in q or abs(z - sum(q) / 4) > .6:
            if split:
                for a in (-1, 1):
                    for b in (-1, 1): lay(x + a * s / 4, y + b * s / 4, s / 2, split - 1)
            return
        dx, dy = (q[2] + q[3] - q[0] - q[1]) / (1.68 * s), (q[1] + q[3] - q[0] - q[2]) / (1.68 * s)
        t = Vector((-dx, -dy, 1)).to_track_quat("Z", "Y").to_matrix().to_4x4() if abs(dx) + abs(dy) > .02 else None
        put("Lawn%d" % r.randint(1, 2), x, y, min(z, sum(q) / 4) - .03, s * 1.35, hgt * r.uniform(.9, 1.1), r.random() * 6.28, lit(mix(FRESH, DEEP, .4), 1.65), t)
        if dandelions and r.random() < .06: put("Dandelion", x + r.uniform(-2, 2), y + r.uniform(-2, 2), z, 1.2, .7, r.random() * 6, (1, 1, 1))
    x = g["x0"]
    while x < g["x0"] + g["nx"] * g["step"]:
        y = g["y0"]
        while y < g["y0"] + g["ny"] * g["step"]: lay(x + s / 2, y + s / 2, s, 1); y += s
        x += s


MAP = ""  # Luau that gives the meadow its MeadowMap
WAYS = []  # x, y, direction x, y, half length, half width, reach of the scene's roads and paths


def meadow_rows(g, at, wood, rev=None):
    """The meadow as the game's own GrassMeadow places it round the spot `at` of the map (wood: deep under trees).
    rev: a git revision, to draw the grass as it was."""
    import re
    test = open(os.path.join(HERE, "test_meadow.py")).read()
    src = test[test.index('STUBS = r"""') + 12:]; src = src[:src.index('\n"""')]
    shared = os.path.join(HERE, "../../src/shared")
    def text(n):
        t = subprocess.check_output(["git", "-C", HERE, "show", f"{rev}:roblox/src/shared/{n}.lua"], text=True) if rev else open(os.path.join(shared, n + ".lua")).read()
        return t.replace("--!native", "").replace("--!strict", "").replace("export type", "type")
    lua = src
    for n in ("GrassBiomes", "GrassMeadowMeshes", "GrassMeadow"): lua += f'\ninst("ModuleScript", "{n}", ReplicatedStorage)\nloaders.{n} = function()\n{text(n)}\nend\n'
    x0, z0 = at; x1, z1 = x0 + g["nx"] * g["step"], z0 + g["ny"] * g["step"]
    lua += f"""
do
local B, L = require(ReplicatedStorage.GrassBiomes), require(ReplicatedStorage.GrassMeadow)
local sample = B.sample
if {str(wood).lower()} then
	B.forestAt = function() return 1 end
	B.sample = function(...) local m = sample(...) for i, n in B.ORDER do m.w[i] = if n == "Forest" then 1 else 0 end return m end
end
L.setLook(true)
{MAP if not rev else ''}
{'' if rev else ' '.join('L.addWay(%f,%f,%f,%f,%f,%f,%f)' % (x - g['x0'] + at[0], y - g['y0'] + at[1], wx, wy, lo, ha, re_) for x, y, wx, wy, lo, ha, re_ in WAYS)}
local function out(kind, x, z, w, h, turn, c) print(string.format("%s %.2f %.2f %.3f %.3f %.3f %.4f %.4f %.4f", kind, x, z, w, h, turn, c.R, c.G, c.B)) end
local yaw = L.windYaw()
for cx = {x0} // 16, {x1} // 16 do for cz = {z0} // 16, {z1} // 16 do
	for _, p in L.plants(cx, cz) do
		local s = L.spot(p.x, 60, p.z, "Grass")
		if L.plantGrows(p, s) then local m = L.mesh[p.kind] out(p.kind, p.x, p.z, m.W * p.size, m.H * p.size * math.clamp(s.height, 0.7, 1.15), p.turn or yaw, L.plantColor(p, s)) end
	end
	local r = Random.new(cx * 7919 + cz * 104729)
	for i = 1, 148 do
		local x, z, a, b, c = (cx + r:NextNumber()) * 16, (cz + r:NextNumber()) * 16, r:NextNumber(), r:NextNumber(), r:NextNumber()
		local s = L.spot(x, 60, z, "Grass")
		local ok, share = L.grows(x, z, s.density)
		if ok and share == 1 and not s.lawn then local c1, k = L.lit(s.color), 0.9 + 0.2 * a out("Clump" .. 1 + math.floor(b * 2.999), x, z, (2.3 + 0.7 * c) * (s.slim or 1), 1.75 * s.height * (0.8 + 0.4 * b), yaw + (c - 0.5) * 1.1, Color3.new(math.min(1, c1.R * k), math.min(1, c1.G * k), math.min(1, c1.B * k))) end
	end
	for i = 0, 2 do for j = 0, 2 do
		local x, z = (cx + (i + 0.5) / 3) * 16, (cz + (j + 0.5) / 3) * 16
		local s = L.spot(x, 60, z, "Grass")
		local ok, share = L.grows(x, z, s.density)
		if ok then out(if r:NextNumber() > 0.5 then "Sward1" else "Sward2", x, z, 6.4 * (s.slim or 1), 1.5 * s.height * share * 0.84, yaw + (r:NextNumber() - 0.5) * 1.1, L.lit(s.color)) end
	end end
end end
end
"""
    p = os.path.join(OUT, "meadow.lua"); open(p, "w").write(lua)
    r = subprocess.run([LUAU, p], capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr[:1500] + r.stdout[-800:])
    return [(q[0], *map(float, q[1:])) for q in (l.split() for l in r.stdout.splitlines()) if len(q) == 9]


def real_meadow(put, g, at, wood, rev=None, eye=(0, -99), dark=1.0):
    """at = the spot of the map that lies on the scene's lower left corner."""
    for kind, x, z, w, h, turn, *c in meadow_rows(g, at, wood, rev):
        x, y = x - at[0] + g["x0"], z - at[1] + g["y0"]; i, j = int((x - g["x0"]) // g["step"]), int((y - g["y0"]) // g["step"])
        if not (0 <= i < g["nx"] and 0 <= j < g["ny"]) or math.hypot(x - eye[0], y - eye[1]) < 4.5: continue
        k = j * g["nx"] + i
        if g["kind"][k] != "G" or g["obs"][k] != "0" or (kind.startswith("Clump") and math.hypot(x - eye[0], y - eye[1]) > 78): continue
        put(kind, x, y, g["h"][k] - .1, w, h, -turn, tuple(v * dark for v in c))


# ---- light, camera, render ----------------------------------------------------------------------------------------------
def stage(eye, look, fov, sun, sunc=(1, .8, .58), power=4.2, sky=(rgb(120, 122, 156), rgb(196, 178, 174)), amb=.75, expo=0.0, soft=1.6, top=.55):
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.location = eye; cam.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler(); cam.data.angle = math.radians(fov); cam.data.clip_end = 3000
    l = bpy.data.lights.new("sun", "SUN"); l.energy, l.color, l.angle = power, sunc, math.radians(soft); s = bpy.data.objects.new("sun", l); sc.collection.objects.link(s)
    s.rotation_euler = (-Vector(sun)).to_track_quat("-Z", "Y").to_euler()
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; nt = w.node_tree; bg = nt.nodes["Background"]
    tc, sp, mr, mx = (nt.nodes.new(t) for t in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange", "ShaderNodeMix")); mx.data_type = "RGBA"
    nt.links.new(tc.outputs["Generated"], sp.inputs[0]); nt.links.new(sp.outputs[2], mr.inputs[0]); mr.inputs[1].default_value, mr.inputs[2].default_value = .0, top
    nt.links.new(mr.outputs[0], mx.inputs[0]); mx.inputs[6].default_value = (*lin(sky[1]), 1); mx.inputs[7].default_value = (*lin(sky[0]), 1)
    nt.links.new(mx.outputs[2], bg.inputs[0]); bg.inputs[1].default_value = amb
    sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"; sc.view_settings.exposure = expo


def render(path, width, samples):
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; c = sc.cycles
    c.device, c.samples, c.use_denoising, c.max_bounces, c.diffuse_bounces, c.transmission_bounces = "CPU", samples, True, 4, 3, 3
    c.transparent_max_bounces = 24; c.use_adaptive_sampling = True; c.adaptive_threshold = .03
    sc.render.resolution_x, sc.render.resolution_y = width, int(width * 9 / 16); sc.render.image_settings.file_format = "PNG"; sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    sys.modules["ground_scenes"] = sys.modules["__main__"]
    from ground_places import SCENES  # the places themselves
    for job in sys.argv[3:]:
        p = job.split(":"); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.data.materials.clear() if hasattr(bpy.data.materials, "clear") else None
        R.seed(5)
        n = SCENES[p[0]](p[1])
        path = os.path.join(OUT, f"{p[0]}-{p[1]}.png"); render(path, int(p[2]) if len(p) > 2 else 1600, int(p[3]) if len(p) > 3 else 64)
        print(path, "grass parts", n[0], "triangles", n[1])
