"""Review renders of a people: body, drawn clothes, face, hair and race parts, as the game will put them together.

Usage: python preview.py <out-dir> <People> [new|old] [views=20,150] [shape per slot, e.g. Horns=Horns_Bull]
Env: PREVIEW_SIZE (520), PREVIEW_CLOSE=1 (head and shoulders), PREVIEW_OUTLINE=1 (black shape), PREVIEW_ARMOUR=<set>,
PREVIEW_METAL and PREVIEW_DYE=#hex (colour of the armour and of the race parts), PREVIEW_SKIN=#hex, PREVIEW_BODY=female, PREVIEW_CLOTHES=<shirt>#hex+<trousers>#hex,
PREVIEW_BEARD=<beard of models/face, male only>.
Needs the hair branch (HAIR_REPO, models/hair), the armour branch (ARMOUR_REPO, models/items) and face pictures in FACE_DIR/p_<People>_1.png,
which faces-v2/draw.cjs writes. Dependencies: bpy, race_shape.py, race_parts.py.
"""
from __future__ import annotations

import math
import os
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
HAIR_REPO = Path(os.environ.get("HAIR_REPO", "/tmp/hairwt")) / "roblox"
FACE_DIR = Path(os.environ.get("FACE_DIR", "/tmp/f2/new"))
ARMOUR_REPO = Path(os.environ.get("ARMOUR_REPO", "/tmp/armwt")) / "roblox"
sys.path[:0] = [str(HERE), str(HAIR_REPO / "models" / "hair"), str(HAIR_REPO / "models" / "face"), str(ARMOUR_REPO / "models" / "items")]
import render as R  # noqa: E402  the hair branch's renderer: scene, materials, head
import kit  # noqa: E402
import styles  # noqa: E402
import beards  # noqa: E402
import armour_smith  # noqa: E402
import forge  # noqa: E402
import mannequin  # noqa: E402
import race_parts  # noqa: E402
import body_shape  # noqa: E402

FIXED = {"gold": "#c9a85c", "iron": "#5a5e62", "gem": "#8a6bb8", "bead": "#e8e2d0", "inner": "#c98a7a", "wood": "#5a4632", "bloom": "#d08aa0", "fang": "#e9dfc6"}
FACE_NO = 1  # which of the two drawn example faces of a people
METAL = {"gold", "iron"}
R.DYES |= {"wolf": "#6b5a48", "copper": "#7a3518", "flax": "#cdbb8a", "bark": "#5a3e28"}
# height, width, depth, head; skin, part dye, fur; hair style and dye; clothes; old meshes (name, channel, size, offset)
LOOKS = {
    "Tiefling": ((1.0, .98, .98, 1.0), "#a8514c", "#6e5e52", "#2a1c1c", ("SidePart", "black"), "LinenShirt#4a4346+ClothTrousers#4a3c3c"),
    "Werewolf": ((1.04, 1.16, 1.12, 1.0), "#c0906a", "#5a3e28", "#5a3e28", ("Shaggy", "bark"), "LeatherJack#9a8a6a+LeatherBreeches#5e5042"),
    "Human": ((1.0, 1.0, 1.0, 1.0), "#e2b48f", "#ffffff", "#4f3220", ("Tousled", "brown"), "LinenShirt#d8cfbd+ClothTrousers#6a5a48"),
    "Dwarf": ((.8, 1.25, 1.2, 1.1), "#c58f6c", "#ffffff", "#7a3518", ("SlickBack", "copper"), "LeatherJack#b9a27a+LeatherBreeches#5a4a3a"),
    "Vampire": ((1.05, .88, .9, .97), "#efe6dc", "#ffffff", "#241d1c", ("SlickLong", "black"), "LinenShirt#7a2e30+ClothTrousers#2e2628"),
    "HighElf": ((1.08, .9, .9, .96), "#eadfd6", "#c9a85c", "#cdbb8a", ("LongStraight", "flax"), "LinenShirt#e6e0d2+ClothTrousers#6e6a7a"),
    "WoodElf": ((1.0, .92, .92, .98), "#5d8055", "#ffffff", "#dedad0", ("ElvenHalf", "white"), "LinenShirt#7d8a6a+ClothTrousers#4a4a3a"),
    "Orc": ((1.08, 1.2, 1.15, 1.05), "#7f8c62", "#efe4cc", "#2a2a1c", ("Topknot", "black"), "LeatherJack#8a7a5a+LeatherBreeches#4a4032"),
    "Vanir": ((1.0, .96, .96, 1.0), "#a8b49a", "#7f9a4e", "#4a5a3a", ("Feathered", "moss"), "LinenShirt#b3a98a+ClothTrousers#56523e"),
    "Aesir": ((1.06, 1.05, 1.0, 1.0), "#cdb9a6", "#e6dcc6", "#8a8478", ("LongLocs", "ash"), "AesirWeave#aab2b6+AesirGreaveweave#7a7e82"),
}
CLEAR = {"Horns": 1.35, "Graft": 1.2, "Growth": 1.2}  # RaceBodies.CFG.HairClearance (old meshes only)


if os.environ.get("PREVIEW_SKIN"):  # another skin colour (#hex) for the people drawn
    LOOKS = {k: (v[0], os.environ["PREVIEW_SKIN"], *v[2:]) for k, v in LOOKS.items()}


if os.environ.get("PREVIEW_CLOTHES"):  # other drawn clothes, <shirt>#hex+<trousers>#hex; their sheets lie in CLOTH_DIR
    LOOKS = {k: (*v[:5], os.environ["PREVIEW_CLOTHES"], *v[6:]) for k, v in LOOKS.items()}
if os.environ.get("PREVIEW_HAIR"):  # another hairstyle, <style>:<dye>
    LOOKS = {k: (*v[:4], tuple(os.environ["PREVIEW_HAIR"].split(":")), *v[5:]) for k, v in LOOKS.items()}
if os.environ.get("CLOTH_DIR"):
    mannequin.CLOTH_DIR = Path(os.environ["CLOTH_DIR"])


def female_torso(material, people):
    """The two torso parts of the female body, wearing the drawn clothes."""
    out = []
    for part in body_shape.PARTS:
        m = body_shape.torso(part, {"Dwarf": "FemaleStout", "Werewolf": "FemaleBroad"}.get(people, "Female"))
        me = bpy.data.meshes.new(part)
        me.from_pydata(m.verts.tolist(), [], m.faces)
        lay = me.uv_layers.new()
        for poly, corners in zip(me.polygons, m.uv):
            for loop, uv in zip(poly.loop_indices, body_shape.clothing_uv(corners)):
                lay.data[loop].uv = uv
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(50))
        me.materials.append(material)
        ob = bpy.data.objects.new(part, me)
        bpy.context.scene.collection.objects.link(ob)
        out.append(ob)
    return out


def darker(h, k):
    return "#" + "".join("%02x" % round(int(h[i:i + 2], 16) * k) for i in (1, 3, 5))


def lighter(h):
    return "#" + "".join("%02x" % round(int(h[i:i + 2], 16) * .4 + 255 * .6) for i in (1, 3, 5))


def dye(people, channel):
    _, skin, part, fur, _, _ = LOOKS[people]
    part = os.environ.get("PREVIEW_DYE", part)
    return {"skin": skin, "skinDark": darker(skin, .78), "hair": fur, "hairTip": lighter(fur), "part": part, "partDark": darker(part, .78)}.get(channel) or FIXED[channel]


def part_objects(people, part):
    out = []
    for ch in part.v:
        me = bpy.data.meshes.new(ch)
        me.from_pydata(part.v[ch], [], part.f[ch])
        me.validate()
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        c = np.array(part.c[ch])
        col.data.foreach_set("color", np.concatenate([c ** 2.2, np.ones((len(c), 1))], 1).astype(np.float32).ravel())
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(50))
        metal = ch in METAL
        me.materials.append(R.material(ch, R.lin(dye(people, ch)), .38 if metal else .6, True, .7 if metal else 0))
        ob = bpy.data.objects.new(ch, me)
        bpy.context.collection.objects.link(ob)
        out.append(ob)
    return out


def head(skin, png):
    ob = R.head_object(skin, "NoSuchFace", "#000000")
    nt = ob.data.materials[0].node_tree
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image, t.extension = bpy.data.images.load(str(png)), "CLIP"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(t.outputs["Alpha"], mix.inputs["Factor"])
    mix.inputs[6].default_value = (*R.lin(skin), 1)
    nt.links.new(t.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], nt.nodes["Principled BSDF"].inputs["Base Color"])
    return ob


def old_parts():
    import re
    lua = (HAIR_REPO / "src/shared/RaceLookData.lua").read_text()

    def of(people):
        body = lua[lua.index("Races = {"):]
        seg = body[re.search(r"\n\t\t%s = \{" % people, body).end():]
        seg = seg[:seg.index("\n\t\t},")]
        out = []
        for sl in re.split(r"slot = ", seg)[1:]:
            slot, waist = re.match(r'"(\w+)"', sl)[1], 'anchor = "Waist"' in sl
            for n, ch, sz, off in re.findall(r'name = "(\w+)", channel = "(\w+)", size = \{([^}]*)\}, offset = \{([^}]*)\}', re.split(r"shape = ", sl)[1]):
                out.append((slot, waist, n, ch, eval("[" + sz + "]"), eval("[" + off + "]")))
        return out
    return of


def forged(style, out, tint, flesh, clothes):
    """A dressed dummy in one of the rebuilt sets (armour_smith.py): the same as mannequin.figure for the older ones."""
    pads = {"UpperTorso": .04, "UpperArm": .075, "LowerArm": .035, "Hand": .025, "LowerLeg": .035, "Foot": .025}
    shop, made = armour_smith.WORKSHOP, []
    cloth = mannequin.body_material(clothes, out)
    for piece, part in (("Torso", "UpperTorso"), ("Pauldron", "UpperArm"), ("Bracer", "LowerArm"), ("Glove", "Hand"), ("Cuisse", "UpperLeg"), ("Greave", "LowerLeg"), ("Boot", "Foot")):
        name = style + piece
        if name not in armour_smith.ITEMS:
            continue
        both = (-1, 1) if part in mannequin.SIDED else (1,)
        for nm, sides in ([(name, (1,)), (name + "L", (-1,))] if name + "L" in armour_smith.ITEMS else [(name, both)]):
            item = shop.finish(nm, armour_smith.ITEMS[nm]())
            maps = shop.bake(item, out, armour_smith.MAP_SIZE.get(nm, 512))
            meshes = forge.split_meshes(item)
            forge.baked_material(meshes, maps, tint)
            size, (x, z) = mannequin.BODY[part]
            pad = 2 * pads.get(part, .03)
            for n, side in enumerate(sides):
                for m in meshes:
                    o = m if n == 0 else m.copy()
                    if n:
                        bpy.context.scene.collection.objects.link(o)
                    o.scale, o.location = ((size[0] + pad) * side, size[1] + pad, size[2] + pad), (x * side, 300, z)
                    made.append(o)
    for part, (size, (x, z)) in mannequin.BODY.items():
        for side in (() if part == "Head" else (-1, 1) if part in mannequin.SIDED else (1,)):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(x * side, 300, z))
            o = bpy.context.active_object
            o.scale = [k * .98 for k in size]
            mannequin.map_box(o, part, side)
            o.data.materials.append(cloth)
            made.append(o)
    return made + mannequin.drapes(style, 0, 1)


def build(people, which, picks):
    (h, w, d, hd), skin, _, _, hair, clothes = LOOKS[people]
    sc = R.scene()
    sc.render.threads = int(os.environ.get("PREVIEW_THREADS", 1))
    root = bpy.data.objects.new("root", None)
    sc.collection.objects.link(root)

    def pivot(at, scale, objs, parent=root):
        e = bpy.data.objects.new("p", None)
        sc.collection.objects.link(e)
        e.parent, e.location, e.scale = parent, at, scale
        for o in objs:
            o.parent = e
        return e

    B = mannequin.BODY
    neck = 4.7 * h
    out = Path("/tmp/rp/body") / f"{people}{skin[1:]}_{os.getpid()}"  # its own folder: several renders run at once
    out.mkdir(parents=True, exist_ok=True)
    armour = os.environ.get("PREVIEW_ARMOUR")
    covered = set()
    if armour:
        mannequin.SKIN = tuple(int(skin[i:i + 2], 16) for i in (1, 3, 5))
        flesh = R.material("Flesh", R.lin(skin), .5)
        mannequin.SKIN_MAT[:] = [flesh]
        tint = R.lin(os.environ.get("PREVIEW_METAL", "#80878F"))
        objs = []
        new = armour + "Torso" in armour_smith.ITEMS
        for ob in forged(armour, out, tint, flesh, clothes) if new else mannequin.figure(armour, None, out, tint, "Gothic", flesh, clothes):
            if ob.name.startswith("Cylinder"):
                bpy.data.objects.remove(ob)
                continue
            ob.location.y -= 300
            objs.append(ob)
        for ob in [o for o in sc.objects if o.type == "MESH" and o not in objs]:
            ob.hide_render = True
        pivot((0, 0, 0), (w, d, h), objs)
        covered = {"UpperTorso", "LeftLowerArm", "RightLowerArm"}
    else:
        mannequin.SKIN = tuple(int(skin[i:i + 2], 16) for i in (1, 3, 5))
        cloth = mannequin.body_material(clothes, out)
        female = os.environ.get("PREVIEW_BODY") == "female"
        no_arms = os.environ.get("PREVIEW_NO_ARMS")  # so a picture from the side shows the body
        boxes = female_torso(cloth, people) if female else []
        for part, (size, (px, pz)) in B.items():
            if part == "Head" or no_arms and part.endswith(("Arm", "Hand")) or female and part in body_shape.PARTS:
                continue
            for side in ((-1, 1) if part in mannequin.SIDED else (1,)):
                bpy.ops.mesh.primitive_cube_add(size=1, location=(px * side, 0, pz))
                o = bpy.context.object
                o.scale = list(size)
                mannequin.map_box(o, part, side)
                b = o.modifiers.new("b", "BEVEL")
                b.width, b.segments = .008, 1
                o.data.materials.append(cloth)
                boxes.append(o)
        pivot((0, 0, 0), (w, d, h), boxes)
    objs = [head(skin, FACE_DIR / f"p_{people}_{FACE_NO}.png")]
    hs = styles.build(hair[0])
    for c in kit.CHANNELS:
        if hs.v[c]:
            ob = R.to_object(hs, c)
            ob.data.materials.append(R.material(c, R.lin(R.TIES["Tie"] if c == "Tie" else R.DYES[hair[1]]), .45 if c == "Tie" else .6, True, .6 if c == "Tie" else 0))
            objs.append(ob)
    beard = os.environ.get("PREVIEW_BEARD")
    if beard and not picks.get("Beard") == "none":
        b = beards.build(beard)
        for c in b.v:
            if b.v[c]:
                ob = R.to_object(b, c)
                col = skin if c == "Stubble" else R.DYES[hair[1]]
                ob.data.materials.append(R.material("Beard" + c, R.lin(col), .6, True, 0))
                objs.append(ob)
    pivot((0, 0, neck + .6 * hd), (hd,) * 3, objs)
    if which == "old":
        for slot, waist, name, ch, size, off in old_parts()(people):
            k = 1 if waist else CLEAR.get(slot, 1)
            ob = R.race_part(name, dye(people, ch), size, off)
            if "Ears_Wolf" in name:  # race_part turns every ear front to back; the game leaves the wolf's as drawn
                ob.scale.y, ob.location.y = -1, 2 * R.EAR_ROOT
            if waist:
                pivot((0, .5 * d, B["LowerTorso"][1][1] * h - .2 * h), (h,) * 3, [ob])
            else:
                pivot((0, 0, neck + .6 * hd), (hd * k,) * 3, [ob])
        return sc, root
    for slot, anchor, shapes in race_parts.PEOPLES.get(people, []):
        if picks.get(slot) == "none" or (people, slot) in race_parts.FORMS and slot not in picks:
            continue
        part = race_parts.SHAPES[picks.get(slot, race_parts.DEFAULTS.get(people, {}).get(slot, shapes[0]))]()
        if anchor == "Head":
            pivot((0, 0, neck + .6 * hd), (hd,) * 3, part_objects(people, part))
        elif anchor == "Waist":
            pivot((0, .5 * d, 2.7 * h), (h,) * 3, part_objects(people, part))
        elif "LowerArm" in anchor and not covered & {"LeftLowerArm"}:
            x, z = B["LowerArm"][1]
            pivot((x * w, 0, z * h), (w, d, h), part_objects(people, part))
            if anchor == "LowerArms":
                pivot((-x * w, 0, z * h), (w, d, h), part_objects(people, part.mirrored()))
    return sc, root


def main():
    out, people = Path(sys.argv[1]), sys.argv[2]
    rest = sys.argv[3:]
    which = "old" if "old" in rest else "new"
    opts = dict(a.split("=") for a in rest if "=" in a)
    views = [float(v) for v in opts.pop("views", "20,150").split(",")]
    tag = opts.pop("tag", which)
    out.mkdir(parents=True, exist_ok=True)
    sc, root = build(people, which, opts)
    h = LOOKS[people][0][0]
    if os.environ.get("PREVIEW_OUTLINE"):
        black = R.material("Black", (0, 0, 0), 1)
        black.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0
        for o in sc.objects:
            if o.type == "MESH":
                o.data.materials.clear()
                o.data.materials.append(black)
        sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.5, .49, .47, 1)
    cam = bpy.data.cameras.new("c")
    co = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    cam.type = "ORTHO"
    size = int(os.environ.get("PREVIEW_SIZE", 520))
    close = os.environ.get("PREVIEW_CLOSE")
    if os.environ.get("PREVIEW_ARM"):  # the left forearm, from its own side
        cam.ortho_scale, mid, asp = 3.2, 3.1 * h, 1
    elif close:
        cam.ortho_scale, mid, asp = 3.7, 4.7 * h + (.85 if people == "Aesir" else .5), 1
    else:
        cam.ortho_scale, mid, asp = 8.4, 3.75, 1.5
    sc.render.resolution_x, sc.render.resolution_y = size, round(size * asp)
    sc.cycles.samples = int(os.environ.get("PREVIEW_SAMPLES", 14))
    down = math.radians(8)
    for v in views:
        root.rotation_euler = (0, 0, math.radians(v))
        co.location.x = 1.5 * math.cos(math.radians(v)) if os.environ.get("PREVIEW_ARM") else 0
        co.location = (co.location.x, -20 * math.cos(down), mid + 20 * math.sin(down))
        co.rotation_euler = (math.pi / 2 - down, 0, 0)
        sc.render.image_settings.file_format = "PNG"
        sc.render.filepath = str(out / f"{people}_{tag}_{int(v)}.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
