"""One people, male and female side by side, in Lumengard's evening light (low warm sun, cool haze, pale stone behind).
Run: python light_sheet.py <out.png> <People> [close] [side] [Slot=Shape ...]; env LIGHT=court|night. Needs what preview.py needs."""
from __future__ import annotations

import math
import os
import sys
from pathlib import Path

import bpy

import preview as P

R = P.R
FEMALE_HAIR = {"Tiefling": "LongWaves", "Werewolf": "LooseMane", "Human": "LongStraight", "Dwarf": "TwinBraids", "Vampire": "LongStraight", "HighElf": "ElvenHalf",
               "WoodElf": "LongWaves", "Orc": "WarBraids", "Vanir": "LongWaves", "Aesir": "SideBraid"}
LIGHTS = {  # sun energy + colour, sky colour + strength, haze colour (the wall fades towards it)
    "court": (3.6, (1, .80, .60), (.34, .37, .50), 1.0, (.62, .56, .55)),
    "night": (.55, (.62, .74, 1), (.07, .09, .16), 1.0, (.10, .12, .2)),
}


def box(size, at, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    o = bpy.context.object
    o.scale = size
    o.data.materials.append(mat)
    return o


def stone(name, a, b, scale, haze, k, bricks=True):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = .85
    t = nt.nodes.new("ShaderNodeTexBrick")
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Rotation"].default_value = (math.pi / 2 if bricks else 0, 0, 0)
    nt.links.new(geo.outputs["Position"], mp.inputs[0])
    nt.links.new(mp.outputs[0], t.inputs["Vector"])
    t.inputs["Scale"].default_value = scale
    t.inputs["Mortar Size"].default_value = .012
    t.inputs["Color1"].default_value, t.inputs["Color2"].default_value = (*a, 1), (*b, 1)
    t.inputs["Mortar"].default_value = (*[c * .55 for c in a], 1)
    nt.links.new(t.outputs[0], bs.inputs["Base Color"])
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = (*haze, 1)
    mix = nt.nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = k
    nt.links.new(bs.outputs[0], mix.inputs[1])
    nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], nt.nodes["Material Output"].inputs[0])
    return m


def main():
    out, people = Path(sys.argv[1]), sys.argv[2]
    close = "close" in sys.argv
    turn = (78, -78) if "side" in sys.argv else (30, -12)
    picks = dict(a.split("=") for a in sys.argv[3:] if "=" in a)
    power, sun, sky, strength, haze = LIGHTS[os.environ.get("LIGHT", "court")]
    sc = R.scene()
    for o in [o for o in sc.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o)
    fresh, R.scene = R.scene, lambda: sc  # the second body joins the first one's scene
    h, w = P.LOOKS[people][0][0], P.LOOKS[people][0][1]
    look = P.LOOKS[people]
    apart = 2.05 * w + 2.1
    for i, body in enumerate(("male", "female")):
        os.environ["PREVIEW_BODY"] = body
        P.FACE_NO = i + 1
        hair = look[4] if body == "male" else (FEMALE_HAIR[people], look[4][1])
        P.LOOKS[people] = (*look[:4], hair, *look[5:])
        _, root = P.build(people, "new", picks | ({"Beard": "none"} if body == "female" else {}))
        root.location.x = (i - .5) * 2 * (apart if not close else 3.0 if people in ("HighElf", "WoodElf", "Vanir") else 2.5) * .5
        root.rotation_euler = (0, 0, math.radians(turn[i]))
    R.scene = fresh
    sc.render.threads = int(os.environ.get("PREVIEW_THREADS", 2))
    bg = sc.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value, bg.inputs[1].default_value = (*sky, 1), strength
    for rot, e, c, soft in (((66, 0, 42), power, sun, .03), ((70, 0, -160), power * .22, (.75, .82, 1), .3)):
        l = bpy.data.lights.new("s", "SUN")
        l.energy, l.color, l.angle = e, c, soft
        o = bpy.data.objects.new("s", l)
        o.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(o)
    pale = stone("pale", (.62, .56, .52), (.50, .46, .45), .22, haze, .35)
    box((90, 1, 60), (0, 34, 30), pale)
    for x in (-16, 0, 16):
        box((3.2, 3, 60), (x + 5, 32.4, 30), pale)
    box((90, 60, .2), (0, 10, -.1), stone("ground", (.30, .24, .18), (.24, .19, .15), .45, haze, .06, False))
    cam = bpy.data.cameras.new("c")
    co = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    size = int(os.environ.get("PREVIEW_SIZE", 900))
    if close:
        cam.angle, dist, look_at, asp = math.radians(21 if people in ("HighElf", "WoodElf", "Vanir", "Aesir") else 19), 15.5, 5.2 * h + (.35 if people in ("Aesir", "Vanir") else 0), .62
    else:
        cam.angle, dist, look_at, asp = math.radians(30), 20, 3.35, .8
    co.location = (0, -dist, look_at + .5)
    co.rotation_euler = (math.pi / 2 - math.atan2(.5, dist), 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = size, round(size * asp)
    sc.cycles.samples = int(os.environ.get("PREVIEW_SAMPLES", 24))
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
