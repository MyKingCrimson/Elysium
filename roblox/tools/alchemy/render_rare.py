#!/usr/bin/env python3
"""Preview sheet of the rare Alchemy lore blooms WITH their VFX (pip bpy, Cycles CPU).

    python3 roblox/tools/alchemy/render_rare.py [out.jpg]      ONLY=LedgerLily,... to pick

The VFX here are stand-ins built from geometry (motes, rings, ribbons, a dome) to show what the
game will do with parts, beams and ParticleEmitters; the brief for each is in VFX_NOTES.
"""
import json
import math
import os
import random
import sys

import bpy
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import render_flowers as RF  # noqa: E402
from flower_palette import ROSTER  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/flowers/rare-sheet.jpg"
ONLY = os.environ.get("ONLY")
SAMPLES = int(os.environ.get("SAMPLES", "64"))

# ElysiumTheme (Sunless) effect hues: every VFX colour comes from here (VFX master prompt, "Colour and readability")
T = {"Ink": "#E9E3D9", "Alarm": "#D9934A", "Wine": "#C4605A", "WineSoft": "#A8514C", "Gold": "#C2A059",
     "Tide": "#8FB0D6", "Verdigris": "#7FB09A", "Fog": "#4D463F", "Abyss": "#050404"}

VFX_NOTES = {
    "LedgerLily": "Night. Within 25 studs an ink doorway (60% clear) stands behind it; one ink mote falls every 1.5 s, as if counted.",
    "UnstillRose": "Only while your Alchemy is rising. Its colour walks wine, gold, verdigris, tide (20 s a loop); shed petals follow.",
    "SaltlightAnemone": "Tide-pale tips pulse over 2.5 s; one thin ring every 3 s spreads over the rock; small bubbles rise.",
    "Moonwrit": "Full moon. A 12-stud moonbeam fading upward; ink wedge-script marks lift off it and flake like dry clay.",
    "AgnisWick": "An alarm-hued flame that flickers in size, never in brightness; light range 6 to 8; embers rise and go out.",
    "PactBloom": "Fog-grey ash falls on a ring outside it and never inside; a near-invisible tide dome (92% clear) at Q2 and up.",
    "HorsemansStep": "Petals blush wine-soft at the base, gold hearts. One gold ring lights at a time, in walking order. Low haze under 1 stud.",
}
# sky: (night?, ground colour) ; the strike previews' sky and sun (roblox/models/strikefx/preview_render.py)
LOOK = {
    "LedgerLily": (True, "#5d5f4c"),
    "UnstillRose": (False, "#6f7d4f"),
    "SaltlightAnemone": (False, "#6d6a62"),
    "Moonwrit": (True, "#4a5638"),
    "AgnisWick": (False, "#77724f"),
    "PactBloom": (False, "#5a5550"),
    "HorsemansStep": (False, "#66704b"),
}
MID_GREY = "#7a7a7a"


def lin(h):
    return RF.srgb_to_lin(RF.hexc(h))


def emat(name, colour, strength=3.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*lin(colour), 1)
    em.inputs["Strength"].default_value = strength
    if alpha < 1:
        tr = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix = nt.nodes.new("ShaderNodeMixShader")
        mix.inputs["Fac"].default_value = alpha
        nt.links.new(tr.outputs[0], mix.inputs[1])
        nt.links.new(em.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs["Surface"])
    else:
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m


def fade_beam_material(name, colour, base_alpha=0.15):
    """Emission that fades to nothing toward the top of the object (Generated Z)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = base_alpha
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*lin(colour), 1)
    em.inputs["Strength"].default_value = 0.35
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], inv.inputs[1])
    nt.links.new(inv.outputs[0], mul.inputs[0])
    nt.links.new(mul.outputs[0], mix.inputs["Fac"])
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    return m


def mesh_obj(name, verts, faces, material):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(material)
    return ob


def dot(at, r, material):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=at)
    ob = bpy.context.active_object
    ob.data.materials.append(material)
    return ob


def streak(at, length, w, material):
    x, y, z = at
    return mesh_obj("streak", [(x - w, y, z), (x + w, y, z), (x, y, z + length)], [(0, 1, 2)], material)


def ring(at, r, thick, material):
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=thick, location=at, major_segments=48, minor_segments=4)
    ob = bpy.context.active_object
    ob.scale = (1, 1, 0.25)
    ob.data.materials.append(material)
    return ob


def wedge(at, size, yaw, tilt, material):
    """One wedge-script mark: a thin triangular prism, broad head, pointed tail (Unug clay script)."""
    x, y, z = at
    h, w, d = size, size * 0.42, size * 0.12
    pts = [(-w / 2, 0, h / 2), (w / 2, 0, h / 2), (0, 0, -h / 2)]
    verts = []
    for dy in (-d / 2, d / 2):
        verts += [(px, py + dy, pz) for px, py, pz in pts]
    ob = mesh_obj("wedge", verts, [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], material)
    ob.location = (x, y, z)
    ob.rotation_euler = (tilt, 0, yaw)
    return ob


def hue_ramp_material(name):
    """Unstill Rose: the petals' colour walks across the plant here (in game it walks in time)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.7
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -0.45
    mr.inputs["From Max"].default_value = 0.5
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    stops = [T["Wine"], T["Gold"], T["Verdigris"], T["Tide"]]
    cr = ramp.color_ramp
    while len(cr.elements) < len(stops):
        cr.elements.new(0.5)
    for i, h in enumerate(stops):
        cr.elements[i].position = i / (len(stops) - 1)
        cr.elements[i].color = (*lin(h), 1)
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    nt.links.new(sep.outputs["X"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    return m


def sky(night):
    """The strike previews' sky: a vertical gradient (Standard view), sun 3.2 at 8 degrees; night = 0.12 / 0.35."""
    sc = bpy.context.scene
    w = sc.world
    nt = w.node_tree
    bg = nt.nodes["Background"]
    grad = nt.nodes.new("ShaderNodeTexGradient")
    coord = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (*RF.srgb_to_lin((214 / 255, 206 / 255, 186 / 255)), 1)
    ramp.color_ramp.elements[1].color = (*RF.srgb_to_lin((150 / 255, 170 / 255, 182 / 255)), 1)
    mp.inputs["Rotation"].default_value = (0, -math.pi / 2, 0)
    nt.links.new(coord.outputs["Generated"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], grad.inputs["Vector"])
    nt.links.new(grad.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.16 if night else 1.0
    sun = bpy.data.objects["sun"]
    sun.data.energy = 0.45 if night else 3.2
    sun.data.color = lin("#cfdcff") if night else (1, 1, 1)


def figure(x, y, yaw=0.0):
    """The strike previews' blocky figure, for scale (a character is about 5 studs)."""
    body = RF.mat("body", "#5c4a3e")
    skin = RF.mat("skin", "#c4a080")
    emp = bpy.data.objects.new("fig", None)
    bpy.context.collection.objects.link(emp)
    for loc, size, m in [((-0.5, 0, 1), (0.9, 0.9, 2), body), ((0.5, 0, 1), (0.9, 0.9, 2), body), ((0, 0, 3), (2, 1, 2), body),
                         ((-1.5, 0, 3), (0.9, 0.9, 2), body), ((1.5, 0, 3), (0.9, 0.9, 2), body), ((0, 0, 4.6), (1.1, 1.1, 1.2), skin)]:
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
        o = bpy.context.active_object
        o.scale = size
        o.data.materials.append(m)
        o.parent = emp
    emp.location = (x, y, 0)
    emp.rotation_euler = (0, 0, yaw)


def scene_for(key, info, meta, path, grey=False):
    sc, cam = RF.reset()
    sc.cycles.samples = SAMPLES
    sc.cycles.transparent_max_bounces = 32
    sc.render.resolution_x, sc.render.resolution_y = 960, 540
    night, ground_col = LOOK[key]
    if grey:
        night = False
        ground_col = MID_GREY
        sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (*lin(MID_GREY), 1)
        sc.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
    else:
        sky(night)
    rng = random.Random(key)
    # ground: a wide plane like the strike previews (no disc edge), grass sprigs around the plants
    bpy.ops.mesh.primitive_plane_add(size=600, location=(0, 0, 0))
    bpy.context.active_object.data.materials.append(RF.mat("ground", ground_col, rough=1))
    if not grey:
        gm = RF.mat("grass", info["grass"])
        sprigs = [os.path.join(RF.GRASS, n) for n in ("sprig1.obj", "sprig2.obj", "sprig3.obj")]
        for k in range(260):
            a = rng.random() * math.tau
            r = 0.45 + math.sqrt(rng.random()) * 4.5
            if key == "PactBloom" and r > 1.6:
                continue
            if key == "SaltlightAnemone" and rng.random() < 0.7:
                continue
            ob = RF.load_obj(sprigs[k % 3], "g%d" % k)
            s = 0.22 + rng.random() * 0.16
            ob.scale = (s * 0.9, s * 0.9, s)
            ob.location = (math.cos(a) * r, math.sin(a) * r, s / 2)
            ob.rotation_euler = (0, 0, rng.random() * math.tau)
            ob.data.materials.append(gm if key != "PactBloom" else RF.mat("shoot", "#6f9a4a"))
        pass  # no figure: it crowded the 6-stud frame
    bloom_mat = hue_ramp_material("unstill") if key == "UnstillRose" else None
    spots = [((0.0, 0.0, 0.0), 0.3, 1.0), ((0.8, 0.5, 0.0), 2.1, 0.75)]
    if key == "HorsemansStep":
        spots = [((-1.1 + k * 0.75, -0.25 + (k % 2) * 0.5, 0.0), 0.15, 1.0) for k in range(4)]
    for n, (at, yaw, s_) in enumerate(spots):
        for part, p in meta.items():
            ob = RF.load_obj(os.path.join(RF.FLOWERS, "%s_%s.obj" % (key, part)), "%s%d" % (part, n))
            RF.place(ob, p["size"], p["offset"], info["scale"] * s_, at, yaw)
            if part == "Bloom" and bloom_mat:
                ob.data.materials.append(bloom_mat)
            else:
                emit = info.get("glow", {}).get(part, 0)
                ob.data.materials.append(RF.mat(part + str(n), info[part.lower()], emit=emit))
    h = max(p["size"][1] + p["offset"][1] - p["size"][1] / 2 for p in meta.values()) * info["scale"]
    vfx(key, info, rng, h)
    # camera: about 6 studs away, a little above eye level of a kneeling picker
    look = (0.0 if key != "HorsemansStep" else 0.0, 0.3, h * 0.75 + 0.2)
    loc = (2.6, -5.6, 2.6 + h * 0.5)
    import mathutils
    cam.data.lens = 34
    cam.location = loc
    cam.rotation_euler = mathutils.Vector([look[i] - loc[i] for i in range(3)]).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def light(name, colour, energy, at, radius=0.1):
    ld = bpy.data.lights.new(name, "POINT")
    ld.energy = energy
    ld.color = lin(colour)
    ld.shadow_soft_size = radius
    lo = bpy.data.objects.new(name, ld)
    lo.location = at
    bpy.context.collection.objects.link(lo)


def vfx(key, info, rng, h):
    if key == "LedgerLily":
        line = emat("door", T["Ink"], 0.9, alpha=0.4)  # Ink at transparency 0.6
        cx, cy = -0.15, 0.75
        pts = [(cx - 0.55, cy, 0.0), (cx - 0.55, cy, 1.7)]
        for k in range(13):
            a = math.pi - k / 12 * math.pi
            pts.append((cx + math.cos(a) * 0.55, cy, 1.7 + math.sin(a) * 0.55))
        pts.append((cx + 0.55, cy, 0.0))
        for a, b in zip(pts, pts[1:]):
            mesh_obj("post", [(a[0] - 0.018, a[1], a[2]), (a[0] + 0.018, a[1], a[2]), (b[0] + 0.018, b[1], b[2]), (b[0] - 0.018, b[1], b[2])], [(0, 1, 2, 3)], line)
        mote = emat("mote", T["Ink"], 1.2)
        for k in range(3):  # about one mote every 1.5 s: three in the air at once
            z = 0.5 + k * 0.7
            x = 0.05 + math.sin(k * 1.7) * 0.22
            dot((x, -0.1, z), 0.022, mote)
            streak((x, -0.1, z), 0.14, 0.008, emat("trail%d" % k, T["Ink"], 0.8, alpha=0.5))
    elif key == "UnstillRose":
        hues = [T["Wine"], T["Gold"], T["Verdigris"], T["Tide"]]
        for k in range(8):
            a = rng.random() * math.tau
            r = 0.3 + rng.random() * 0.9
            z = 0.5 + rng.random() * 1.4
            m = RF.mat("p%d" % k, hues[k % len(hues)])
            x, y = math.cos(a) * r, math.sin(a) * r
            ob = mesh_obj("petal", [(x, y, z), (x + 0.09, y, z + 0.03), (x + 0.045, y + 0.06, z - 0.02)], [(0, 1, 2)], m)
            ob.rotation_euler = (rng.random() * 3, rng.random() * 3, rng.random() * 3)
    elif key == "SaltlightAnemone":
        for k, r in enumerate((0.7, 1.25)):  # one ring every 3 s: the new one and the fading one
            ring((0, 0, 0.02), r, 0.008, emat("ring%d" % k, T["Tide"], 1.2 - k * 0.5, alpha=0.55 - k * 0.25))
        bub = emat("bubble", T["Ink"], 0.6, alpha=0.45)
        for k in range(6):
            a = rng.random() * math.tau
            r = rng.random() * 0.5
            dot((math.cos(a) * r, math.sin(a) * r, 0.7 + rng.random() * 1.2), 0.014 + rng.random() * 0.012, bub)
        light("salt", T["Tide"], 12, (0, 0, 0.7))
    elif key == "Moonwrit":
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.5, depth=12, location=(0, 0, 6))
        bpy.context.active_object.data.materials.append(fade_beam_material("beam", T["Ink"], 0.15))  # 0.85 clear at the base
        clay = emat("wedges", T["Ink"], 1.0)
        # a line of wedge-script lifting off the flower in a slow spiral; the far end flakes apart
        for g in range(16):
            t = g / 15
            a = -0.6 + t * 3.4
            r = 0.55 + t * 0.35
            z = 1.35 + t * 1.3
            flake = max(0.0, (t - 0.55) / 0.45)
            jitter = (rng.random() - 0.5) * 0.25 * flake
            size = 0.16 * (1 - 0.45 * flake)
            wedge((math.cos(a) * r + jitter, math.sin(a) * r - 0.1 + jitter, z + jitter),
                  size, a + math.pi / 2 + (rng.random() - 0.5) * 2.5 * flake, (g % 3 - 1) * 0.6 + flake * rng.random() * 2, clay)
        light("moon", T["Ink"], 10, (0, 0, 2.2))
    elif key == "AgnisWick":
        light("flame", T["Alarm"], 28, (0, 0, h * 0.95))
        ember = emat("ember", T["Alarm"], 1.5)
        for k in range(7):
            t = k / 6
            a = t * 5.5
            dot((math.cos(a) * 0.12 * (1 + t * 2), math.sin(a) * 0.12 * (1 + t * 2), h + 0.2 + t * 1.3), 0.016 * (1.2 - t * 0.6), ember)
    elif key == "PactBloom":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.9, location=(0, 0, 0))
        dome = bpy.context.active_object
        dome.scale = (1, 1, 0.95)
        dome.data.materials.append(emat("dome", T["Tide"], 0.6, alpha=0.08))  # 92% clear
        ash = RF.mat("ash", "#8d857c")  # fog, lit (LightInfluence 1)
        for k in range(200):  # ash falls from a ring outside the dome, never inside
            a = rng.random() * math.tau
            r = 2.0 + rng.random() * 2.5
            x, y, z = math.cos(a) * r, math.sin(a) * r, rng.random() * 3.5
            ob = mesh_obj("ash", [(x, y, z), (x + 0.07, y, z + 0.02), (x + 0.035, y + 0.05, z - 0.02)], [(0, 1, 2)], ash)
            ob.rotation_euler = (rng.random() * 3, rng.random() * 3, rng.random() * 3)
    elif key == "HorsemansStep":
        gold = emat("gold", T["Gold"], 1.2)
        for k in range(4):
            x, y = -1.1 + k * 0.75, -0.25 + (k % 2) * 0.5
            lit = k == 1  # one ring at a time, in walking order
            ring((x, y, 0.02), 0.48, 0.01, emat("heal%d" % k, T["Gold"], 1.6 if lit else 0.25, alpha=0.75 if lit else 0.2))
            if lit:
                for j in range(4):
                    dot((x + (rng.random() - 0.5) * 0.5, y + (rng.random() - 0.5) * 0.5, 0.4 + rng.random() * 0.9), 0.018, gold)
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=1.9, depth=0.6, location=(0, 0, 0.3))
        bpy.context.active_object.data.materials.append(emat("haze", T["WineSoft"], 0.15, alpha=0.035))


def main():
    meta = json.load(open(os.path.join(RF.FLOWERS, "flowers.json")))
    tmp = "/tmp/flowers"
    os.makedirs(tmp, exist_ok=True)
    keys = [k for k in ROSTER if ROSTER[k].get("rare") and (not ONLY or k in ONLY.split(","))]  # REUSE=1 REDO=a,b
    for key in keys:
        for grey in (False, True):
            path = os.path.join(tmp, "rare_%s%s.png" % (key, "_grey" if grey else ""))
            if os.environ.get("REUSE") and key not in os.environ.get("REDO", "").split(",") and os.path.exists(path):
                continue
            scene_for(key, ROSTER[key], meta[key], path, grey)
    W, H, G, cap = 640, 360, 300, 118
    sheet = Image.new("RGB", (W + G + 24, len(keys) * (H + 12) + 12), (20, 17, 15))
    d = ImageDraw.Draw(sheet)
    f1 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", 20)
    f2 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 12)
    f3 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf", 12)

    def wrap(text, font, width):
        out, line = [], ""
        for w in text.split():
            t = (line + " " + w).strip()
            if d.textlength(t, font=font) > width:
                out.append(line)
                line = w
            else:
                line = t
        return out + [line]

    for i, key in enumerate(keys):
        y = 12 + i * (H + 12)
        sheet.paste(Image.open(os.path.join(tmp, "rare_%s.png" % key)).convert("RGB").resize((W, H)), (12, y))
        grey = Image.open(os.path.join(tmp, "rare_%s_grey.png" % key)).convert("RGB")
        gw = G
        gh = int(grey.height * G / grey.width)
        sheet.paste(grey.resize((gw, gh)), (W + 24 - 12 + 12, y))
        info = ROSTER[key]
        tx = W + 24
        d.text((tx, y + gh + 6), info["name"], fill=(233, 227, 217), font=f1)
        d.text((tx, y + gh + 32), "Alchemy %d  ·  %s" % (info["level"], info["biome"]), fill=(194, 160, 89), font=f2)
        for j, ln in enumerate(wrap(VFX_NOTES[key], f3, G - 6)[:7]):
            d.text((tx, y + gh + 50 + j * 14), ln, fill=(190, 180, 166), font=f3)
    sheet.save(OUT, quality=90)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
