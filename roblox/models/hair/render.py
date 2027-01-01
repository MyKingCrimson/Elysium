"""Preview renders of hairstyles on the game's head, one image per style (three views).

Usage: python render.py <out-dir> [Style ...]   env HAIR_SAMPLES (24), HAIR_SIZE (330), HAIR_VIEWS ("30,115,180"), HAIR_PEOPLE,
    HAIR_DYE=<dye>, HAIR_OUTLINE=1 (black shape), HAIR_ROUGH (.6),
    HAIR_CAP=1 (as worn under an open helm, with a plain helm; HAIR_CAP=deep: one that reaches down to the nape; HAIR_CAP=all: the whole style with the helm over it; HAIR_HELM=<file from check_caps.py> for a real one, HAIR_METAL=<#colour>), HAIR_ARMOUR=<forged set> (over plain grey armour, to see long hair on a thick chest and shoulders)
Dependencies: bpy, kit.py, styles.py, the drawn face layers in roblox/assets/races/faces.
"""
from __future__ import annotations

import math
import os
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import caps  # noqa: E402
import kit  # noqa: E402
import styles  # noqa: E402


FACES = HERE.parents[1] / "assets" / "races" / "faces"
SAMPLES = int(os.environ.get("HAIR_SAMPLES", 24))
SIZE = int(os.environ.get("HAIR_SIZE", 330))
VIEWS = [float(v) for v in os.environ.get("HAIR_VIEWS", "30,115,180").split(",")]
SKINS = ["#e2b48f", "#7c5233", "#f1d3b8", "#a87650", "#4e321f", "#c79a6e"]
DYES = {"black": "#241d1c", "brown": "#4f3220", "auburn": "#7a3a20", "blond": "#b8995a", "silver": "#c8c4bc", "red": "#9a4a24",
        "ash": "#7d766c", "white": "#dedad0", "crimson": "#6a1c22", "moss": "#4a5a3a", "raven": "#2f2a3a", "chestnut": "#66412a"}
# HAIR_PEOPLE=<people> adds that people's race parts, to check hair against ears and horns:
# skin, hair dye, ((mesh, colour, size, offset), ...) with the sizes and offsets of RaceLookData.
PARTS = FACES.parent / "parts"
PEOPLES = {
    "HighElf": ("#e6c7a6", "blond", (("HighElf_Ears_Long_Skin", "#e6c7a6", (2.3508, .4626, .3365), (0, .0788, -.0718)),
                                     ("HighElf_Ears_Long_SkinDark", "#a98a72", (2.0315, .3511, .2125), (0, .0314, -.0756)))),
    "WoodElf": ("#a87650", "moss", (("WoodElf_Ears_Droop_Skin", "#a87650", (2.2129, .3566, .2455), (0, -.0558, -.027)),
                                    ("WoodElf_Ears_Droop_SkinDark", "#7a5238", (1.9425, .3043, .1475), (0, -.0371, -.0419)))),
    "Orc": ("#6f7d57", "black", (("Orc_Ears_Orc_Skin", "#6f7d57", (1.6912, .3071, .1376), (0, .001, .0265)),)),
    "Tiefling": ("#8c4a44", "raven", (("Tiefling_Horns_Ram_Part", "#2b2422", (1.6424 * 1.35, .6537 * 1.35, .7986 * 1.35), (0, .6359 * 1.35, .1983 * 1.35)),)),
}
EAR_ROOT = .06  # RaceBodies.CFG.EarMirror.RootZ
TIES = {"Tie": "#8c6a32"}
BROWS = "Face_{0}_Brows.png"


def lin(h: str) -> tuple:
    return tuple(((int(h[i:i + 2], 16) / 255) ** 2.2) for i in (1, 3, 5))


def material(name, color, rough=.62, vcol=False, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Base Color"].default_value = (*color, 1)
    if vcol:
        a = nt.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        mix = nt.nodes.new("ShaderNodeVectorMath")
        mix.operation = "MULTIPLY"
        mix.inputs[1].default_value = color
        nt.links.new(a.outputs["Color"], mix.inputs[0])
        nt.links.new(mix.outputs[0], b.inputs["Base Color"])
    return m


def to_object(hair: kit.Hair, channel: str):
    me = bpy.data.meshes.new(f"Hair_{hair.name}_{channel}")
    me.from_pydata(hair.v[channel], [], hair.f[channel])
    me.validate()
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    s = np.array(hair.c[channel])
    col.data.foreach_set("color", np.stack([s ** 2.2] * 3 + [np.ones_like(s)], 1).astype(np.float32).ravel())
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(kit.SHARP))
    ob = bpy.data.objects.new(me.name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def head_object(skin: str, face: str, brow: str):
    segs, rows = 64, 40
    verts, faces, uv = [], [], []
    for r in range(rows + 1):
        pol = 180 * r / rows
        for s in range(segs + 1):
            az = -180 + 360 * s / segs
            p = kit.on(az, pol)
            verts.append(p)
            uv.append((.5 + math.radians(az) * .6 / 1.2, .5 + p[2] / 1.2))
    for r in range(rows):
        for s in range(segs):
            a = r * (segs + 1) + s
            faces.append((a, a + segs + 1, a + segs + 2, a + 1))
    me = bpy.data.meshes.new("Head")
    me.from_pydata(verts, [], faces)
    lay = me.uv_layers.new()
    for lp in me.loops:
        lay.data[lp.index].uv = uv[lp.vertex_index]
    me.shade_smooth()
    m = material("Skin", lin(skin), .5)
    nt = m.node_tree
    prev = None
    for name, tint in ((f"Face_{face}_Brows", brow), (f"Face_{face}_Whites", None), (f"Face_{face}_Iris_round", "#5b3b22"), (f"Face_{face}_Shine", None), (f"Face_{face}_Mouth", "#5a2a26")):
        path = FACES / f"{name}.png"
        if not path.exists():
            continue
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(path), check_existing=True)
        t.extension = "CLIP"
        mul = nt.nodes.new("ShaderNodeVectorMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = lin(tint) if tint else (1, 1, 1)
        nt.links.new(t.outputs["Color"], mul.inputs[0])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        nt.links.new(t.outputs["Alpha"], mix.inputs["Factor"])
        if prev is None:
            mix.inputs["A"].default_value = (*lin(skin), 1)
            mix.inputs[6].default_value = (*lin(skin), 1)
        else:
            nt.links.new(prev, mix.inputs[6])
        nt.links.new(mul.outputs[0], mix.inputs[7])
        prev = mix.outputs[2]
    if prev is not None:
        nt.links.new(prev, nt.nodes["Principled BSDF"].inputs["Base Color"])
    me.materials.append(m)
    ob = bpy.data.objects.new("Head", me)
    bpy.context.collection.objects.link(ob)
    return ob


def race_part(name: str, color: str, size, offset):
    pts, faces = [], []
    for line in (PARTS / f"{name}.obj").read_text().splitlines():
        w = line.split()
        if w and w[0] == "v":
            pts.append([float(a) for a in w[1:4]])
        elif w and w[0] == "f":
            faces.append([int(a.split("/")[0]) - 1 for a in w[1:]])
    a = np.array(pts)
    lo, hi = a.min(0), a.max(0)
    a = (a - (lo + hi) / 2) / np.maximum(hi - lo, 1e-6) * np.array(size) + np.array(offset)
    if "_Ears_" in name:
        a[:, 2] = 2 * EAR_ROOT - a[:, 2]
    me = bpy.data.meshes.new(name)
    me.from_pydata(a[:, [0, 2, 1]].tolist(), [], faces)
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(40))
    me.materials.append(material(name, lin(color), .55))
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def armour(style: str) -> list:
    """A forged set's chest, shoulders and arms in plain grey, on the game's body boxes, at the head's height here."""
    os.environ["MANNEQUIN_GREY"] = "1"
    sys.path.insert(0, str(HERE.parent / "items"))
    import mannequin
    out = []
    for ob in mannequin.figure(style, None, Path("/tmp"), None, "Gothic", material("Dummy", lin("#4a4038"), .8)):
        if ob.name.startswith("Cylinder"):  # its stand-in head
            bpy.data.objects.remove(ob)
            continue
        ob.location.y -= 300
        ob.location.z -= mannequin.BODY["Head"][1][1]
        out.append(ob)
    keep = set(out)
    bpy.context.view_layer.update()
    return list(keep)


def helm():
    """A plain open helm of the size every open helm in the game has."""
    a, b, y0 = caps.SHELL
    verts, faces, n = [], [], 48
    real = os.environ.get("HAIR_HELM")
    if real:
        d = np.load(real)
        verts, faces = d["v"].tolist(), d["f"].tolist()
    rows = [(caps.BAND, 1), (.42, 1)] + [(.42 + (caps.DOME - .42) * math.sin(t * math.pi / 16), math.cos(t * math.pi / 16)) for t in range(1, 9)]
    for z, k in [] if real else rows:
        verts += [(a * k * math.sin(2 * math.pi * i / n), y0 - b * k * math.cos(2 * math.pi * i / n), z) for i in range(n)]
    for r in range(0 if real else len(rows) - 1):
        faces += [(r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i) for i in range(n)]
    me = bpy.data.meshes.new("Helm")
    me.from_pydata(verts, [], faces)
    me.shade_smooth()
    me.materials.append(material("Helm", lin(os.environ.get("HAIR_METAL", "#8f8a80")), .4, False, .5))
    ob = bpy.data.objects.new("Helm", me)
    bpy.context.collection.objects.link(ob)
    return ob


def under_helm(hair: kit.Hair) -> kit.Hair:
    """The style as HairVisuals shows it with ElysiumHairCap = "cap" or, with HAIR_CAP=deep, "deep"."""
    cap = caps.capped(hair)
    if cap.mode == "as":
        return under_helm(styles.build(cap.other))
    if cap.mode == "all":
        return hair
    for c in kit.CHANNELS:
        if c not in cap.keep:
            hair.v[c], hair.f[c], hair.c[c] = [], [], []
    if cap.mode == "low":
        hair.v["Hair"], hair.f["Hair"], hair.c["Hair"] = (caps.deep_cap(cap) if os.environ.get("HAIR_CAP") == "deep" else cap.v).tolist(), cap.f, cap.c.tolist()
    return hair


def box(size, at, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    ob = bpy.context.object
    ob.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    b = ob.modifiers.new("b", "BEVEL")
    b.width, b.segments = .05, 2
    ob.data.materials.append(mat)
    return ob


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = SAMPLES
    sc.render.threads_mode, sc.render.threads = "FIXED", int(os.environ.get("HAIR_THREADS", 1))
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 3
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.20, .19, .185, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.5
    sc.world = w
    for rot, e, c in (((52, 0, 28), 3.0, (1, .95, .88)), ((60, 0, -70), 1.0, (.8, .88, 1)), ((65, 0, 170), 1.3, (1, .9, .8))):
        l = bpy.data.lights.new("s", "SUN")
        l.energy, l.color, l.angle = e, c, .15
        o = bpy.data.objects.new("s", l)
        o.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(o)
    return sc


def render(name: str, out: Path):
    st = styles.STYLES[name]
    sc = scene()
    hair = styles.build(name)
    capped = os.environ.get("HAIR_CAP") in ("1", "deep", "all")
    if os.environ.get("HAIR_CAP") == "deep" and name in caps.DEEP:
        hair = under_helm(styles.build(caps.DEEP[name])) if caps.DEEP[name] else kit.Hair(name)
    elif os.environ.get("HAIR_CAP") in ("1", "deep"):
        hair = under_helm(hair)
    i = list(styles.STYLES).index(name)
    skin = st.get("skin") or SKINS[i % len(SKINS)]
    dye = DYES[st.get("dye", "brown")]
    dye = DYES.get(os.environ.get("HAIR_DYE", ""), dye)
    people = PEOPLES.get(os.environ.get("HAIR_PEOPLE", ""))
    if people:
        skin, dye = people[0], DYES[people[1]]
    face = ["Steady", "Keen", "Hooded", "Bright", "Stern", "Sly", "Weary", "Proud", "Grim", "Gentle"][i % 10]
    long = min([v[2] for c in kit.CHANNELS for v in hair.v[c]] or [0])
    parts = [head_object(skin, face, dye)] + ([helm()] if capped else [])
    if os.environ.get("HAIR_ARMOUR"):
        parts += armour(os.environ["HAIR_ARMOUR"])
    parts += [race_part(*p) for p in people[2]] if people else []
    shirt = material("Shirt", lin("#4a4038"), .8)
    sk = material("Skin2", lin(skin), .5)
    parts.append(box((2, 1, 1.6), (0, 0, -1.4), shirt))
    for s in (-1, 1):
        parts.append(box((1, 1, 1.2), (s * 1.5, 0, -1.2), shirt))
    if long < -1.9:
        parts.append(box((2, 1, .4), (0, 0, -2.4), shirt))
    for c in kit.CHANNELS:
        if not hair.v[c]:
            continue
        ob = to_object(hair, c)
        col = lin(dye)
        if c == "Stubble":
            col = tuple(a * .5 + b * .5 for a, b in zip(lin(dye), lin(skin)))
        ob.data.materials.append(material(c, lin(TIES["Tie"]) if c == "Tie" else col, .45 if c == "Tie" else float(os.environ.get("HAIR_ROUGH", .6)), True, .6 if c == "Tie" else 0))
        parts.append(ob)
    # one set per view, side by side
    top = max([v[2] for c in kit.CHANNELS for v in hair.v[c]] or [.6])
    if people and "Horns" in people[2][0][0]:
        top = max(top, 1.35)
    span = max(2.6 if people else 2.1, max(top, .75) + .12 - min(max(long - .1, -2.3), -.95))
    wide = max([abs(v[0]) for c in kit.CHANNELS for v in hair.v[c]] or [0])
    span = max(span, 2 * wide + .15 if wide > .95 else 0)
    mid = max(top, .75) + .12 - span / 2
    if os.environ.get("HAIR_OUTLINE"):  # the shape alone, black on pale grey
        for p in parts:
            p.data.materials.clear()
            p.data.materials.append(material("Black", (0, 0, 0), 1))
            p.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0
        sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.5, .49, .47, 1)
    root0 = bpy.data.objects.new("r0", None)
    sc.collection.objects.link(root0)
    for p in parts:
        p.parent = root0
    for k, v in enumerate(VIEWS):
        if k == 0:
            r = root0
        else:
            r = bpy.data.objects.new(f"r{k}", None)
            sc.collection.objects.link(r)
            for p in parts:
                q = p.copy()
                q.parent = r
                sc.collection.objects.link(q)
        r.location = (k * 60, 0, 0)
        r.rotation_euler = (0, 0, math.radians(v))
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = span
    co = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    sc.render.resolution_x = sc.render.resolution_y = SIZE
    sc.render.image_settings.file_format = "PNG"
    down = math.radians(9)
    from PIL import Image
    tiles = []
    for k in range(len(VIEWS)):
        co.location = (k * 60, -12 * math.cos(down), mid + 12 * math.sin(down))
        co.rotation_euler = (math.pi / 2 - down, 0, 0)
        sc.render.filepath = str(out / f"_{name}_{k}.png")
        bpy.ops.render.render(write_still=True)
        tiles.append(Image.open(sc.render.filepath).convert("RGB"))
    im = Image.new("RGB", (SIZE * len(tiles), SIZE))
    for k, t in enumerate(tiles):
        im.paste(t, (k * SIZE, 0))
    im.save(out / f"{name}.png")
    for k in range(len(tiles)):
        (out / f"_{name}_{k}.png").unlink()
    print("RENDERED", name, hair.tris(), "tris")


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or list(styles.STYLES):
        render(name, out)
