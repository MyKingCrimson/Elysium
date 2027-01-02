"""Painted look for mining and smithing: big clean planes, pale edges, dark roots and bright tips.

Purpose: the bolder shapes and their painted surface (user, Dec 30: "more stylized"). Our own designs; no game's models.
A family "Paint#hex" keeps its colour, "PaintTint" becomes the pale "_Tint" mesh the game colours, "Glow" a neon piece.
Options after "~": r roughness, m metalness, e edge light, d how dark the root gets, g wood grain up the piece, t dirt and grain in stone,
y = drying splits in old timber (1 upright, 2 along x), x = the star of a star sapphire (STAR), w = one hard gleam across the piece, c = cut-gem fire (hard-edged reflections, colour in the edges), f = light running along the edges,
FIRE = the light that stands in the foot of a vein: it colours what is near and goes to the "Emissive" picture; None = no light.
i icy pale edges, b soft round edges (studs), h dents, q wet patches, k wreck wood (1) or rope (2) from the islands' own pictures, s salt line and damp foot, o rust, v green copper.
Dependencies: forge.py, sculpt.py. Public API: material, facet, crystal, blade, block, spread.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

import forge
import sculpt as S

SURFACES = Path(__file__).parent / "surfaces"  # wood, rope, copper: the same pictures the islands below use
TILE = 14.0  # studs one surface picture covers
EDGE = 0.075  # studs: width of the painted light along an edge
FIRE: dict | None = None  # {"at": (x, y, z), "reach": studs up, "wide": studs aside, "hex": colour, "ore": 0-1, "stone": 0-1, "period": studs between copies baked aside}
STAR = (0.0, 3.9, 3.3)  # middle of the star (x, z) and how far its rays reach
GLEAM = (0.0, 0.0, 0.0, 1.0)  # the plane x*a + z*b = c the gleam lies on, and half its width
COLD = (0.30, 0.33, 0.50, 1)  # shadows lean to blue


def material(key: str):
    """A plain painted surface with the same bake channels as forge.family_material."""
    if key in bpy.data.materials:
        return bpy.data.materials[key]
    head, *options = key.partition("@")[0].split("~")
    name, _, dye = head.partition("#")
    v = {"r": 0.8, "m": 0.0, "e": 0.5, "d": 0.8, "g": 0.0, "t": 0.0, "i": 0.0, "q": 0.0, "k": 0.0, "s": 0.0, "o": 0.0, "v": 0.0, "b": 0.05, "h": 0.0, "y": 0.0, "x": 0.0, "w": 0.0, "c": 0.0, "f": 0.0, **dict.fromkeys("LPJUNWHRIQ", 0.0)}
    v.update({o[0]: float(o[1:] or 1) for o in options})
    rgb = [(int(dye[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)] if dye else [0.66] * 3
    mat = bpy.data.materials.new(key)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    def node(kind, inputs=(), **props):
        n = nt.nodes.new(kind)
        for k, value in props.items():
            setattr(n, k, value)
        for k, value in dict(inputs).items():
            if isinstance(value, bpy.types.NodeSocket):
                nt.links.new(value, n.inputs[k])
            else:
                n.inputs[k].default_value = value
        return n

    def calc(op, a, b=0.0):
        return node("ShaderNodeMath", {0: a, 1: b}, operation=op, use_clamp=True).outputs[0]

    def mix(a, b, f, blend="MIX"):
        return node("ShaderNodeMix", {0: f, 6: a, 7: b}, data_type="RGBA", blend_type=blend).outputs[2]

    geo, coord = node("ShaderNodeNewGeometry"), node("ShaderNodeTexCoord").outputs["Object"]
    color = node("ShaderNodeRGB").outputs[0]
    color.default_value = (*rgb, 1)
    metal, rough, shine, relief = v["m"], v["r"], 0.0, None
    if name != "Glow":
        up = node("ShaderNodeSeparateXYZ", {0: geo.outputs["Normal"]}).outputs["Z"]
        stretch = node("ShaderNodeMapping", {"Vector": coord, "Scale": (7, 7, 0.55) if v["g"] else (0.9, 0.9, 1.6)}).outputs[0]
        brush = node("ShaderNodeTexNoise", {"Vector": stretch, "Scale": 1.0, "Detail": 3.0 if v["g"] else 1.0}).outputs[0]
        deep = 0.5 if v["g"] else 0.28
        value = calc("ADD", calc("MULTIPLY", calc("ADD", calc("MULTIPLY", up, 0.5), 0.5), 0.3), calc("ADD", calc("MULTIPLY", brush, deep), 0.72 - deep / 2))
        color = mix(node("ShaderNodeMix", {0: 1.0, 6: color, 7: COLD}, data_type="RGBA", blend_type="MULTIPLY").outputs[2], color, value)
        if v["k"]:
            board = node("ShaderNodeUVMap", uv_map="board").outputs[0]
            if v["k"] == 2:
                board = node("ShaderNodeMapping", {"Vector": board, "Scale": (3.5, 3.5, 1)}).outputs[0]
            tile = node("ShaderNodeTexImage", {"Vector": board}, image=bpy.data.images.load(str(SURFACES / ("rope.png" if v["k"] == 2 else "wood.png")), check_existing=True)).outputs[0]
            color = mix(node("ShaderNodeMix", {0: 1.0, 6: tile, 7: (*[c / 0.18 for c in rgb], 1)}, data_type="RGBA", blend_type="MULTIPLY").outputs[2], mix(tile, (0.55, 0.6, 0.72, 1), 1.0, "MULTIPLY"), calc("SUBTRACT", 0.55, value))
        if v["v"]:
            bloom_ = node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 1.5, "Detail": 6.0, "Roughness": 0.65}).outputs[0]
            green = calc("MULTIPLY", calc("SUBTRACT", bloom_, 0.62 - 0.22 * v["v"]), 6.0)
            streak = node("ShaderNodeTexNoise", {"Vector": node("ShaderNodeMapping", {"Vector": coord, "Scale": (6, 6, 0.7)}).outputs[0], "Scale": 1.0, "Detail": 3.0}).outputs[0]
            color = mix(color, mix((0.030, 0.105, 0.088, 1), (0.13, 0.30, 0.235, 1), streak), green)
            rough, metal = calc("ADD", rough, calc("MULTIPLY", green, 0.4)), calc("SUBTRACT", metal, calc("MULTIPLY", green, metal))
        if v["o"]:
            flake = node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 2.2, "Detail": 8.0, "Roughness": 0.72}).outputs[0]
            rust = calc("MULTIPLY", calc("SUBTRACT", flake, 0.60 - 0.18 * v["o"]), 7.0)
            tone = node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 9.0, "Detail": 4.0}).outputs[0]
            color = mix(color, mix((0.045, 0.016, 0.008, 1), (0.21, 0.075, 0.026, 1), tone), rust)
            rough, metal = calc("ADD", rough, calc("MULTIPLY", rust, 0.45)), calc("SUBTRACT", metal, calc("MULTIPLY", rust, metal))
        if v["t"]:
            wide = node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 0.35, "Detail": 2.0}).outputs[0]
            color = mix(color, mix(color, (1.0, 0.66, 0.42, 1), 1.0, "MULTIPLY"), calc("MULTIPLY", calc("MULTIPLY", calc("SUBTRACT", wide, 0.46), 6.0), 0.55 * v["t"]))
            grit = node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 3.2, "Detail": 6.0, "Roughness": 0.7}).outputs[0]
            color = mix(color, mix(color, (0.34, 0.33, 0.40, 1), 1.0, "MULTIPLY"), calc("MULTIPLY", calc("MULTIPLY", calc("SUBTRACT", grit, 0.47), 5.0), 0.7 * v["t"]))
            pits = node("ShaderNodeTexVoronoi", {"Vector": coord, "Scale": 1.6}).outputs[0]
            color = mix(color, mix(color, (1.35, 1.3, 1.22, 1), 1.0, "MULTIPLY"), calc("MULTIPLY", calc("SUBTRACT", 0.32, pits), 1.4 * v["t"]))
        if v["c"]:  # what a cut stone throws back: hard-edged planes from deep blue to white
            turned = node("ShaderNodeMapping", {"Vector": coord, "Rotation": (0.5, 0.35, 0.6), "Scale": (0.95, 0.95, 0.6)}).outputs[0]
            chance = node("ShaderNodeSeparateColor", {0: node("ShaderNodeTexVoronoi", {"Vector": turned, "Scale": 1.0, "Randomness": 0.9}).outputs["Color"]}).outputs
            fire = node("ShaderNodeValToRGB", {0: chance[0]}).outputs
            ramp = fire[0].node.color_ramp
            ramp.interpolation = "CONSTANT"
            ramp.elements[0].color, ramp.elements[1].position, ramp.elements[1].color = (0.03, 0.12, 0.28, 1), 0.91, (0.95, 1.0, 1.0, 1)
            for at_, tone_ in ((0.24, (0.11, 0.33, 0.52, 1)), (0.48, (0.27, 0.56, 0.72, 1)), (0.72, (0.52, 0.80, 0.90, 1))):
                ramp.elements.new(at_).color = tone_
            color = mix(color, fire[0], 0.7 * v["c"])
            shine = calc("MULTIPLY", calc("GREATER_THAN", chance[0], 0.91), 0.55)
        if v["y"]:
            along = (1.5, 1.5, 0.10) if v["y"] == 1 else (0.10, 1.5, 1.5)
            drift = node("ShaderNodeTexNoise", {"Vector": node("ShaderNodeMapping", {"Vector": coord, "Scale": along}).outputs[0], "Scale": 1.0, "Detail": 2.5}).outputs[0]
            split = calc("SUBTRACT", 1.0, node("ShaderNodeMath", {0: node("ShaderNodeMath", {0: node("ShaderNodeMath", {0: drift, 1: 0.5}, operation="SUBTRACT").outputs[0]}, operation="ABSOLUTE").outputs[0], 1: 70.0}, operation="MULTIPLY").outputs[0])
            some = calc("MULTIPLY", calc("SUBTRACT", node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 0.45, "Detail": 0.0}).outputs[0], 0.44), 12.0)
            color = mix(color, (0.012, 0.008, 0.006, 1), calc("MULTIPLY", calc("MULTIPLY", split, 1.6), some))
        if any(v[k] for k in "LPJUNWHRI"):  # what a real specimen shows: beds, grain, joints, stains, dirt
            color, rough, relief = _specimen(node, calc, mix, coord, geo, color, rough, v)
        level = node("ShaderNodeAttribute", attribute_name="root").outputs["Fac"]
        if v["Q"]:  # quartz: the colour sits in the point, the foot is milky
            color = mix(color, (0.62, 0.56, 0.68, 1), calc("MULTIPLY", calc("SUBTRACT", level, 0.1), 0.9 * v["Q"]))
        root, tip = calc("POWER", calc("ADD", level, 0.0), 0.75), calc("MULTIPLY", level, -1.0)
        color = mix(color, (0.50, 0.80, 1.0, 1) if v["i"] else (*[min(1.0, 0.25 + 1.1 * c) for c in rgb], 1), calc("MULTIPLY", tip, 0.75))
        color = mix(color, node("ShaderNodeMix", {0: 1.0, 6: color, 7: (0.035, 0.035, 0.075, 1)}, data_type="RGBA", blend_type="MULTIPLY").outputs[2], calc("MULTIPLY", root, v["d"]))
        ao = node("ShaderNodeAmbientOcclusion", {"Distance": 0.45}, samples=16).outputs["AO"]
        color = mix(mix(color, (0.34, 0.34, 0.44, 1), 1.0, "MULTIPLY"), color, calc("ADD", calc("MULTIPLY", ao, 1.25), -0.1))
        bevel = node("ShaderNodeBevel", {"Radius": EDGE}, samples=16).outputs[0]
        dot = node("ShaderNodeVectorMath", {0: bevel, 1: geo.outputs["Normal"]}, operation="DOT_PRODUCT").outputs["Value"]
        soft = node("ShaderNodeBevel", {"Radius": EDGE * 3.2}, samples=16).outputs[0]
        far = node("ShaderNodeVectorMath", {0: soft, 1: geo.outputs["Normal"]}, operation="DOT_PRODUCT").outputs["Value"]
        dabs = node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 1.7, "Detail": 2.0}).outputs[0]
        press = calc("MULTIPLY", calc("SUBTRACT", dabs, 0.3), 2.6)  # the brush lifts here and there, so no edge reads as a wire
        edge = calc("ADD", calc("MULTIPLY", calc("MULTIPLY", calc("SUBTRACT", 1.0, dot), 7.0), press), calc("MULTIPLY", calc("SUBTRACT", 1.0, far), 2.2))
        edge = calc("MULTIPLY", edge, calc("MULTIPLY", calc("SUBTRACT", ao, 0.62), 4.0))  # only edges that stand out, never the joints
        pale = [min(1.0, 0.45 + 0.75 * c) for c in rgb] if name == "Paint" else [1.0] * 3
        if v["i"]:
            pale = [0.72, 0.92, 1.0]
        if v["q"]:  # water stands in the hollows: darker and glossy
            pool = calc("MULTIPLY", calc("SUBTRACT", node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 0.16, "Detail": 3.0}).outputs[0], 0.52), 9.0)
            color = mix(color, mix(color, (0.30, 0.32, 0.38, 1), 1.0, "MULTIPLY"), pool)
            rough = calc("SUBTRACT", rough, calc("MULTIPLY", pool, rough - 0.06))
        if v["s"]:  # the tide has stood here: dark wet foot, a ragged white line above it, salt bloom higher up
            z = node("ShaderNodeSeparateXYZ", {0: coord}).outputs["Z"]
            ragged = node("ShaderNodeTexNoise", {"Vector": node("ShaderNodeMapping", {"Vector": coord, "Scale": (2.2, 2.2, 0.5)}).outputs[0], "Scale": 1.0, "Detail": 5.0}).outputs[0]
            level_ = node("ShaderNodeMath", {0: z, 1: node("ShaderNodeMath", {0: ragged, 1: 1.7 * v["s"]}, operation="MULTIPLY").outputs[0]}, operation="SUBTRACT").outputs[0]  # 0 at the line
            wet = calc("MULTIPLY", node("ShaderNodeMath", {0: 0.05, 1: level_}, operation="SUBTRACT").outputs[0], 4.0)
            line = calc("SUBTRACT", 1.0, calc("MULTIPLY", node("ShaderNodeMath", {0: node("ShaderNodeMath", {0: level_, 1: 0.1}, operation="SUBTRACT").outputs[0]}, operation="ABSOLUTE").outputs[0], 7.0))
            crust = node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 5.0, "Detail": 6.0, "Roughness": 0.7}).outputs[0]
            bloom = calc("MULTIPLY", calc("SUBTRACT", 1.0, calc("MULTIPLY", node("ShaderNodeMath", {0: level_, 1: 0.1}, operation="SUBTRACT").outputs[0], 1.1)), calc("SUBTRACT", 1.0, wet))
            color = mix(color, mix(color, (0.36, 0.42, 0.40, 1), 1.0, "MULTIPLY"), wet)
            color = mix(color, (0.46, 0.47, 0.44, 1), calc("MULTIPLY", calc("MULTIPLY", calc("SUBTRACT", crust, 0.40), 5.0), calc("ADD", calc("MULTIPLY", line, 0.75), calc("MULTIPLY", bloom, 0.16))))
            rough = calc("SUBTRACT", rough, calc("MULTIPLY", wet, 0.4))
        rim = (*pale, 1)
        if v["c"]:  # white light broken into its colours along the edges
            hue = node("ShaderNodeMath", {0: node("ShaderNodeSeparateXYZ", {0: coord}).outputs["Z"], 1: 0.55}, operation="MULTIPLY").outputs[0]
            hue = node("ShaderNodeMath", {0: node("ShaderNodeMath", {0: hue, 1: node("ShaderNodeSeparateXYZ", {0: coord}).outputs["X"]}, operation="ADD").outputs[0]}, operation="FRACT").outputs[0]
            rim = mix((1, 1, 1, 1), node("ShaderNodeCombineColor", {0: hue, 1: 0.9, 2: 1.0}, mode="HSV").outputs[0], 0.8)
            edge = calc("MULTIPLY", edge, 1.8)
        if v["w"]:  # one hard gleam, as if a lamp stood in a polished wall
            place = node("ShaderNodeVectorMath", {0: _home(node, coord), 1: (GLEAM[0], 0.0, GLEAM[1])}, operation="DOT_PRODUCT").outputs["Value"]
            away = node("ShaderNodeMath", {0: node("ShaderNodeMath", {0: place, 1: GLEAM[2]}, operation="SUBTRACT").outputs[0]}, operation="ABSOLUTE").outputs[0]
            thin = node("ShaderNodeMath", {0: node("ShaderNodeMath", {0: node("ShaderNodeMath", {0: place, 1: GLEAM[2] - 1.9 * GLEAM[3]}, operation="SUBTRACT").outputs[0]}, operation="ABSOLUTE").outputs[0], 1: 0.28 * GLEAM[3]}, operation="LESS_THAN").outputs[0]
            band = calc("MULTIPLY", calc("ADD", calc("LESS_THAN", away, GLEAM[3]), thin), v["w"])
            color, shine = mix(color, (1, 1, 1, 1), calc("MULTIPLY", band, 0.9)), calc("MAXIMUM", shine, calc("MULTIPLY", band, 0.8))
        if v["x"]:
            here = node("ShaderNodeSeparateXYZ", {0: _home(node, coord)}).outputs
            plain = lambda op, a_, b_=0.0: node("ShaderNodeMath", {0: a_, 1: b_}, operation=op).outputs[0]
            dx, dz = plain("SUBTRACT", here["X"], STAR[0]), plain("SUBTRACT", here["Z"], STAR[1])
            aside = plain("SQRT", plain("ADD", plain("MULTIPLY", dx, dx), plain("MULTIPLY", dz, dz)))
            star = plain("MULTIPLY", 0.0, 0.0)
            for k in range(3):
                t = math.radians(15 + 60 * k)
                off = plain("ABSOLUTE", plain("ADD", plain("MULTIPLY", dx, math.sin(t)), plain("MULTIPLY", dz, -math.cos(t))))
                width = plain("ADD", 0.03, plain("MULTIPLY", calc("SUBTRACT", 1.0, plain("DIVIDE", aside, STAR[2])), 0.24))
                star = plain("MAXIMUM", star, calc("MULTIPLY", calc("SUBTRACT", 1.0, plain("DIVIDE", off, width)), calc("SUBTRACT", 1.15, plain("DIVIDE", aside, STAR[2]))))
            star = calc("ADD", star, calc("SUBTRACT", 0.75, plain("MULTIPLY", aside, 1.2)))
            star = calc("MULTIPLY", star, calc("LESS_THAN", node("ShaderNodeSeparateXYZ", {0: geo.outputs["Normal"]}).outputs["Y"], -0.05))
            color, shine = mix(color, (0.72, 0.86, 1.0, 1), star), calc("MAXIMUM", shine, calc("MULTIPLY", star, 0.85))
        if v["f"]:
            shine = calc("MAXIMUM", shine, calc("MULTIPLY", calc("MULTIPLY", edge, edge), 0.75 * v["f"]))
        color = mix(color, rim, calc("MULTIPLY", edge, calc("MULTIPLY", v["e"], calc("SUBTRACT", 1.0, calc("MULTIPLY", root, 0.75)))))
        if FIRE:
            color, shine = _firelight(node, calc, mix, coord, geo, color, shine, bool(v["t"]))
    bsdf = node("ShaderNodeBsdfPrincipled", {"Base Color": color, "Roughness": rough, "Metallic": metal})
    if name == "Glow":
        nt.links.new(color, bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.6
    else:
        normal = node("ShaderNodeBevel", {"Radius": v["b"]}, samples=8 if v["b"] <= 0.05 else 24).outputs[0]
        if v["h"]:  # shallow dents, as if grown and struck
            dent = node("ShaderNodeTexVoronoi", {"Vector": coord, "Scale": 1.7}, feature="SMOOTH_F1").outputs[0]
            normal = node("ShaderNodeBump", {"Height": dent, "Strength": min(1.0, v["h"]), "Distance": 0.35, "Normal": normal}).outputs[0]
        if relief is not None:
            normal = node("ShaderNodeBump", {"Height": relief, "Strength": 0.9, "Distance": 0.10, "Normal": normal}).outputs[0]
        nt.links.new(normal, bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs[0], node("ShaderNodeOutputMaterial", name="Material Output").inputs["Surface"])
    node("ShaderNodeEmission", name="ChannelEmit")
    for label, value in (("Color", color), ("Roughness", rough), ("Metalness", metal), ("Emissive", shine)):
        hold = node("NodeReroute", name="Channel" + label)
        nt.links.new(value if isinstance(value, bpy.types.NodeSocket) else node("ShaderNodeValue").outputs[0], hold.inputs[0])
        if not isinstance(value, bpy.types.NodeSocket):
            hold.inputs[0].links[0].from_socket.default_value = value
    node("ShaderNodeTexImage", name="BakeTarget")
    return mat


def _specimen(node, calc, mix, coord, geo, color, rough, v):
    """Surface detail taken from real rocks. L beds, P speckles, J joints, U soil, N grain, W the cross pattern of iron from the sky, H tarnish, R ripples of broken glass, I rust stains."""
    raw = lambda op, a, b=0.0: node("ShaderNodeMath", {0: a, 1: b}, operation=op).outputs[0]
    noise = lambda scale, detail=2.0, at=coord, rough_=0.6: node("ShaderNodeTexNoise", {"Vector": at, "Scale": scale, "Detail": detail, "Roughness": rough_}).outputs[0]
    turned = lambda scale, rot: node("ShaderNodeMapping", {"Vector": coord, "Scale": scale, "Rotation": rot}).outputs[0]
    times = lambda c, tone, f: mix(c, mix(c, (*tone, 1), 1.0, "MULTIPLY"), f)
    height = raw("MULTIPLY", 0.0, 0.0)
    if v["L"]:
        bed = noise(1.0, 4.0, turned((0.16, 0.16, 2.6), (0.10, 0.12, 0)))
        step = calc("MULTIPLY", calc("SUBTRACT", bed, 0.42), 7.0)
        color = times(times(color, (1.45, 1.36, 1.22), calc("MULTIPLY", step, 0.75 * v["L"])), (0.42, 0.40, 0.44), calc("MULTIPLY", calc("MULTIPLY", calc("SUBTRACT", 0.44, bed), 9.0), 0.85 * v["L"]))
        height = raw("ADD", height, raw("MULTIPLY", step, 0.7 * v["L"]))
    if v["N"]:
        grain = noise(3.6, 9.0, coord, 0.74)
        color = times(times(color, (0.45, 0.44, 0.48), calc("MULTIPLY", calc("MULTIPLY", calc("SUBTRACT", 0.48, grain), 6.0), 0.8 * v["N"])), (1.5, 1.45, 1.35), calc("MULTIPLY", calc("MULTIPLY", calc("SUBTRACT", grain, 0.54), 6.0), 0.6 * v["N"]))
        height = raw("ADD", height, raw("MULTIPLY", grain, 2.2 * v["N"]))
    if v["P"]:
        chance = node("ShaderNodeSeparateColor", {0: node("ShaderNodeTexVoronoi", {"Vector": coord, "Scale": 6.5}).outputs["Color"]}).outputs[0]
        color = mix(times(color, (0.18, 0.18, 0.22), calc("MULTIPLY", calc("LESS_THAN", chance, 0.24), 0.9 * v["P"])), (0.75, 0.75, 0.78, 1), calc("MULTIPLY", calc("GREATER_THAN", chance, 0.90), 0.75 * v["P"]))
    bent = node("ShaderNodeVectorMath", {0: coord, 1: node("ShaderNodeVectorMath", {0: node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 0.9, "Detail": 4.0}).outputs["Color"], 1: (0.9, 0.9, 0.9)}, operation="MULTIPLY").outputs[0]}, operation="ADD").outputs[0]
    if v["J"]:
        far = node("ShaderNodeTexVoronoi", {"Vector": bent, "Scale": 0.62}, feature="DISTANCE_TO_EDGE").outputs[0]
        joint = calc("SUBTRACT", 1.0, calc("MULTIPLY", far, 26.0))
        color = mix(color, (0.018, 0.016, 0.020, 1), calc("MULTIPLY", joint, 0.9 * v["J"]))
        height = raw("SUBTRACT", height, raw("MULTIPLY", joint, 1.6 * v["J"]))
    if v["I"]:
        stain = calc("MULTIPLY", calc("SUBTRACT", noise(0.9, 6.0, bent, 0.65), 0.55), 7.0)
        color = mix(color, mix((0.26, 0.085, 0.022, 1), (0.42, 0.20, 0.06, 1), noise(4.0, 4.0)), calc("MULTIPLY", stain, 0.8 * v["I"]))
    if v["R"]:
        rings = raw("SINE", raw("MULTIPLY", node("ShaderNodeTexVoronoi", {"Vector": coord, "Scale": 0.34}, feature="SMOOTH_F1").outputs[0], 62.0))
        height = raw("ADD", height, raw("MULTIPLY", rings, 0.22 * v["R"]))
        color = mix(color, times(color, (2.6, 2.4, 3.0), 1.0), calc("MULTIPLY", rings, 0.35 * v["R"]))
    if v["W"]:
        xyz = node("ShaderNodeSeparateXYZ", {0: coord}).outputs
        lines = raw("MULTIPLY", 0.0, 0.0)
        for k, wide in enumerate((0.30, 0.22, 0.26)):
            t = math.radians(12 + 60 * k)
            along_ = raw("ADD", raw("MULTIPLY", xyz["X"], math.cos(t)), raw("MULTIPLY", xyz["Z"], math.sin(t)))
            across = raw("ADD", raw("MULTIPLY", xyz["X"], -math.sin(t)), raw("MULTIPLY", xyz["Z"], math.cos(t)))
            band = calc("LESS_THAN", raw("FRACT", raw("ADD", raw("MULTIPLY", across, 2.8), 50.3)), wide)
            patch = node("ShaderNodeTexNoise", {"Vector": node("ShaderNodeCombineXYZ", {0: raw("MULTIPLY", along_, 0.24), 1: raw("FLOOR", raw("ADD", raw("MULTIPLY", across, 2.8), 50.3)), 2: 7.0 * k}).outputs[0], "Scale": 1.0, "Detail": 0.0}).outputs[0]
            lines = raw("MAXIMUM", lines, raw("MULTIPLY", calc("MULTIPLY", band, calc("GREATER_THAN", patch, 0.47)), 0.55 + 0.22 * k))
        color = mix(times(color, (0.40, 0.44, 0.52), 0.8 * v["W"]), (0.50, 0.58, 0.67, 1), calc("MULTIPLY", lines, 0.8 * v["W"]))
        height = raw("ADD", height, raw("MULTIPLY", lines, 0.5 * v["W"]))
    if v["H"]:
        dull = calc("MULTIPLY", calc("SUBTRACT", noise(1.3, 6.0, coord, 0.68), 0.60 - 0.16 * v["H"]), 5.0)
        color = mix(color, (0.030, 0.026, 0.028, 1), calc("MULTIPLY", dull, 0.85))
        rough = calc("ADD", rough, calc("MULTIPLY", dull, 0.35))
    if v["U"]:
        split = node("ShaderNodeSeparateXYZ", {0: geo.outputs["Normal"]}).outputs["Z"]
        z = node("ShaderNodeSeparateXYZ", {0: coord}).outputs["Z"]
        lies = calc("MULTIPLY", calc("SUBTRACT", raw("ADD", raw("MULTIPLY", split, 0.55), raw("MULTIPLY", noise(1.1, 6.0, coord, 0.7), 1.1)), raw("ADD", 0.78, raw("MULTIPLY", z, 0.085))), 5.0)
        color = mix(color, mix((0.050, 0.034, 0.022, 1), (0.125, 0.088, 0.056, 1), noise(5.0, 5.0)), calc("MULTIPLY", lies, 0.9 * v["U"]))
        rough = calc("ADD", rough, calc("MULTIPLY", lies, 0.5))
    return color, rough, height


def _home(node, coord):
    """Where a point would lie on the whole vein: the copies baked aside stand a whole period further along x."""
    if not FIRE or not FIRE.get("period"):
        return coord
    p = node("ShaderNodeSeparateXYZ", {0: coord}).outputs
    lap = node("ShaderNodeMath", {0: node("ShaderNodeMath", {0: p["X"], 1: FIRE["period"]}, operation="DIVIDE").outputs[0]}, operation="ROUND").outputs[0]
    x = node("ShaderNodeMath", {0: p["X"], 1: node("ShaderNodeMath", {0: lap, 1: FIRE["period"]}, operation="MULTIPLY").outputs[0]}, operation="SUBTRACT").outputs[0]
    return node("ShaderNodeCombineXYZ", {0: x, 1: p["Y"], 2: p["Z"]}).outputs[0]


def _firelight(node, calc, mix, coord, geo, color, shine, stone: bool):
    """The light in the foot: on crystal it stands inside and climbs, on stone it falls only on the sides turned to it. Off for the copies baked aside."""
    raw = lambda op, a, b=0.0: node("ShaderNodeMath", {0: a, 1: b}, operation=op).outputs[0]
    place = _home(node, coord)
    x, y, z = (node("ShaderNodeSeparateXYZ", {0: place}).outputs[k] for k in "XYZ")
    cx, cy, cz = FIRE["at"]
    aside = raw("SQRT", raw("ADD", raw("POWER", raw("SUBTRACT", x, cx), 2.0), raw("POWER", raw("SUBTRACT", y, cy), 2.0)))
    flick = node("ShaderNodeTexNoise", {"Vector": coord, "Scale": 0.9, "Detail": 2.0}).outputs[0]
    climb = calc("POWER", calc("SUBTRACT", raw("ADD", 0.86, raw("MULTIPLY", flick, 0.28)), raw("DIVIDE", raw("SUBTRACT", z, cz), FIRE["reach"])), 1.35)
    near = calc("SUBTRACT", 1.25, raw("DIVIDE", aside, FIRE["wide"]))
    toward = node("ShaderNodeVectorMath", {0: node("ShaderNodeVectorMath", {0: (cx, cy, cz + 0.4), 1: place}, operation="SUBTRACT").outputs[0]}, operation="NORMALIZE").outputs[0]
    facing = calc("ADD", node("ShaderNodeVectorMath", {0: toward, 1: geo.outputs["Normal"]}, operation="DOT_PRODUCT").outputs["Value"], 0.12)
    here = calc("MULTIPLY", climb, near)
    if FIRE.get("period"):
        here = calc("MULTIPLY", here, calc("LESS_THAN", node("ShaderNodeSeparateXYZ", {0: coord}).outputs["X"], FIRE["period"] / 2))
    power = calc("MULTIPLY", here, calc("MULTIPLY", facing, FIRE["stone"]) if stone else calc("MULTIPLY", calc("MULTIPLY", facing, 1.6) if FIRE.get("facing") else calc("ADD", calc("MULTIPLY", facing, 0.45), 0.6), FIRE["ore"]))
    hue = tuple((int(FIRE["hex"][i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4))
    lit = (*hue, 1) if stone else mix((*hue, 1), (*[0.45 + 0.55 * c for c in hue], 1), calc("POWER", power, 3.0))
    return mix(color, lit, calc("MULTIPLY", power, 0.62 if stone else 0.92)), calc("MAXIMUM", shine, calc("MULTIPLY", power, 0.45 if stone else 0.95))


# --------------------------------------------------------------------------
# Shapes: every one is drawn the same in the light mesh and in the source of the maps
# --------------------------------------------------------------------------
def _piece(bm: bmesh.types.BMesh, family: str, root=None, weight: float = 1.0, along=None) -> list:
    """root(co) -> 1 dark root, 0 plain, -1 bright tip."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    if root:
        layer = bm.verts.layers.float.new("root")
        for v in bm.verts:
            v[layer] = min(1.0, max(-1.0, root(v.co)))
    if "~k" in family:
        _boards(bm, along)
    return S.solid(forge._object("Piece", bm, family), weight)


def _boards(bm, along=None) -> None:
    """UV layer "board": grain along the piece's longest direction, one tile = TILE studs, a narrow piece keeps inside one board."""
    points = np.array([v.co for v in bm.verts])
    centre = points.mean(0)
    along = Vector(along if along is not None else np.linalg.svd(points - centre)[2][0]).normalized()
    layer = bm.loops.layers.uv.new("board")
    rng = np.random.default_rng(int(abs(centre @ (917.0, 331.0, 127.0))) % 100003)
    lane, start = (int(rng.integers(12)) + 0.5) / 12, rng.random()
    for f in bm.faces:
        n = f.normal
        if abs(n.dot(along)) > 0.8:  # sawn ends
            side = along.orthogonal().normalized()
            up = along.cross(side)
        else:
            side, up = along.cross(n).normalized(), along
        spread_ = [(loop.vert.co - f.calc_center_median()).dot(side) for loop in f.loops]
        narrow = max(points @ np.array(side)) - min(points @ np.array(side)) < 1.1
        middle = f.calc_center_median() - Vector(centre) if not narrow else Vector()
        for loop, s in zip(f.loops, spread_):
            u = (loop.vert.co - Vector(centre)).dot(side)
            loop[layer].uv = (u / TILE + lane, (loop.vert.co - Vector(centre)).dot(up) / TILE + start)


def low(top: float, bottom: float):
    """Darker towards the ground."""
    return lambda co: (top - co.z) / (top - bottom)


def _hull(points, merge: float = 14) -> bmesh.types.BMesh:
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    done = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=list({v for v in done["geom_interior"] + done["geom_unused"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(merge), verts=bm.verts, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    return bm


def facet(family: str, at, half, seed: int, planes: int = 13, rot=(0, 0, 0), top: float = 0.7, root=None, weight: float = 1.0, squash: float = 0.35) -> list:
    """A stone cut by a few planes, like a rough gem: every side is one clean face. top = how much narrower it is above."""
    from scipy.spatial import HalfspaceIntersection
    rng = np.random.default_rng(seed)
    i = np.arange(planes) + 0.5
    z, a = 1 - 2 * i / planes, math.pi * (1 + 5 ** 0.5) * i + rng.uniform(0, 6.3)
    n = np.stack([np.sqrt(1 - z * z) * np.cos(a), np.sqrt(1 - z * z) * np.sin(a), z], 1) + rng.normal(scale=0.17, size=(planes, 3))
    n /= np.linalg.norm(n, axis=1)[:, None]
    sides = np.concatenate([n, np.eye(3), -np.eye(3)])
    far = np.concatenate([rng.uniform(1 - squash, 1.0, planes), rng.uniform(0.9, 1.0, 6)])
    points = HalfspaceIntersection(np.c_[sides, -far], np.zeros(3)).intersections
    points = points[np.isfinite(points).all(1)]
    points = np.clip(points, -1.15, 1.15)
    points[:, :2] *= (1 + (top - 1) * (points[:, 2:] + 1) / 2)
    move = Matrix.Translation(at) @ forge_turn(rot)
    return _piece(_hull([move @ Vector(p * np.array(half)) for p in points]), family, root, weight)


def forge_turn(rot) -> Matrix:
    from mathutils import Euler
    return Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()


def aim(way) -> Matrix:
    return Vector(way).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()


def crystal(family: str, at, way, radius: float, tall: float, sides: int = 6, spin: float = 0.0, tip: float = 0.34, chisel: float = 0.45, flare: float = 0.74, dark: float = 0.6, weight: float = 1.0) -> list:
    """One big crystal: narrow at the root, widest at the shoulder, with a slanted point."""
    move = Matrix.Translation(at) @ aim(way)
    rings = [(-0.12 * tall, flare), (tall * (1 - tip), 1.0)]
    points = []
    for k, (z, r) in enumerate(rings):
        for j in range(sides):
            a = 2 * math.pi * j / sides + spin
            points.append((r * radius * math.cos(a), r * radius * math.sin(a), z + (k * chisel * radius * math.cos(a))))
    points.append((0.28 * radius, 0.12 * radius, tall))
    back = move.inverted()
    return _piece(_hull([move @ Vector(p) for p in points], 4), family, lambda co: 1 - ((back @ co).z / (tall * dark)), weight)


def blade(family: str, at, way, bend, wide: float, thick: float, tall: float, steps: int = 4, dark: float = 0.55, weight: float = 1.0, edge: float = 0.0) -> list:
    """A long shard, thin as glass, bending over towards its tip. way = where it grows, bend = where the tip hangs."""
    way, bend = Vector(way).normalized(), Vector(bend)
    across = way.cross(bend).normalized()
    bm, rows = bmesh.new(), []
    for i in range(steps + 1):
        t = i / steps
        c = Vector(at) + way * tall * (t * 1.05 - 0.05) + bend * (t * t)
        ahead = (way * tall + bend * (2 * t)).normalized()
        out = across.cross(ahead).normalized()
        w, h = wide * (0.55 + 0.5 * t - 1.05 * t ** 5), thick * (1 - 0.75 * t)
        if i == steps:
            rows.append([bm.verts.new(c)])
        else:  # keen along the curve, a ridge down each broad side
            rows.append([bm.verts.new(c + v) for v in (-out * w, across * h + out * w * 0.42, out * w * (1 - edge), -across * h - out * w * 0.3)])
    for a, b in zip(rows, rows[1:]):
        for j in range(4):
            k = (j + 1) % 4
            if len(b) == 1:
                bm.faces.new((a[j], a[k], b[0]))
            else:
                bm.faces.new((a[j], a[k], b[k]))
                bm.faces.new((a[j], b[k], b[j]))
    bm.faces.new(rows[0][::-1])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    start = Vector(at)
    return _piece(bm, family, lambda co: 1 - ((co - start).dot(way) / (tall * dark)), weight)


def sheet(family: str, at, lean: float, curl: float, wide: float, tall: float, thick: float, seed: int, turn: float = 0.0, cut: float = 0.16, dark: float = 0.6, reach: float = 1.0, shift: float = 0.0, weight: float = 1.0) -> list:
    """A broad curved sheet of volcanic glass that bends over to the right, snapped off across the top, chipped along its keen edges.
    lean = degrees at the foot, curl = degrees more at the top, cut = how slanted the break is, reach / shift = a shorter, sideways copy (the light between sheets)."""
    rng = np.random.default_rng(seed)
    rows = np.array([0, 0.2, 0.42, 0.62, 0.8, 1.0])
    left = np.array([-0.78, -0.92, -1.0, -1.0, -0.98, -0.9]) + np.r_[0, rng.uniform(-0.09, 0.09, 5)]
    right = np.array([0.74, 0.9, 1.0, 0.98, 0.92, 0.8]) + np.r_[0, rng.uniform(-0.09, 0.09, 5)]
    il, ir = left * rng.uniform(0.62, 0.86, 6), right * rng.uniform(0.62, 0.86, 6)
    ground = Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z")

    def spot(u, v, d):
        v = v * reach
        a0, k = math.radians(lean), math.radians(curl)
        n, x, z = 14, 0.0, 0.0
        for i in range(n):  # walk along the curve
            q = a0 + k * ((i + 0.5) / n * v) ** 2.1
            x, z = x + math.sin(q) * v * tall / n, z + math.cos(q) * v * tall / n
        q = a0 + k * v ** 2.1
        u = (u + shift) * wide
        return ground @ Vector((x + math.cos(q) * u, d, z - math.sin(q) * u))
    bm, grid, level = bmesh.new(), [], {}
    for i, v in enumerate(rows):
        t = thick * (1 - 0.45 * v) / 2
        ring = []
        for u, d in ((left[i], 0.12), (il[i], -1), (ir[i], -1), (right[i], 0.12), (ir[i], 1), (il[i], 1)):
            h = v - (cut * (u + 1) / 2 if i == 5 else 0) + (0 if i in (0, 5) else rng.uniform(-0.03, 0.03))
            vert = bm.verts.new(spot(u, h, d * t))
            level[vert] = 1 - h / dark if d != 0.12 else 1 - 2.4 * h / dark  # the keen edges let light through
            ring.append(vert)
        grid.append(ring)
    for a, b in zip(grid, grid[1:]):
        for j in range(6):
            k = (j + 1) % 6
            bm.faces.new((a[j], a[k], b[k]))
            bm.faces.new((a[j], b[k], b[j]))
    bmesh.ops.triangulate(bm, faces=[bm.faces.new(grid[0][::-1]), bm.faces.new(grid[-1])])
    heights = {tuple(round(c, 3) for c in v.co): h for v, h in level.items()}
    return _piece(bm, family, lambda co: heights[tuple(round(c, 3) for c in co)], weight)


def kernel(family: str, at, way, radius: float, tall: float, start: float = 0.1, end: float = 0.62, spin: float = 0.0, side: int = 4, flare: float = 0.74, fat: float = 0.13) -> list:
    """Light breaking out of a crystal along one of its long edges: thin at both ends."""
    move = Matrix.Translation(at) @ aim(way)
    a = 2 * math.pi * side / 6 + spin
    out, across = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
    wall = lambda t: radius * (flare + (1 - flare) * (t + 0.12) / 0.78)
    points = []
    for t, k in ((start, 0.0), (start + (end - start) * 0.3, 1.0), (start + (end - start) * 0.62, 0.8), (end, 0.0)):
        centre = out * wall(t) * 0.97 + Vector((0, 0, t * tall))
        points += [centre - out * wall(t) * 0.04] if k == 0 else [centre + out * 0.05 * radius, centre + across * radius * fat * k - out * 0.02 * radius, centre - across * radius * fat * k - out * 0.02 * radius, centre - out * radius * 0.3]
    return _piece(_hull([move @ p for p in points], 2), family)


def cut(parts: list, at, normal) -> list:
    """Snaps pieces off along a plane; what lies on the side of `normal` is gone, the break is closed."""
    for o in S._flat(parts):
        bm = bmesh.new()
        bm.from_mesh(o.data)
        done = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=Vector(at), plane_no=Vector(normal), clear_outer=True)
        rim = [e for e in done["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if rim:
            made = bmesh.ops.triangle_fill(bm, edges=rim, use_beauty=True)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(o.data)
        bm.free()
    return parts


def crack(family: str, onto, start, path, wide: float = 0.12) -> list:
    """A jagged line of light laid on the pieces in `onto`: path = (dx, dz) steps from start, thrown onto the stone along +Y."""
    from mathutils.bvhtree import BVHTree
    trees = [BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons]) for o in S._flat(onto) if o["layer"] == "lo"]

    def hit(x, z, y0):
        found = [h for h in (t.ray_cast(Vector((x, y0, z)), Vector((0, 1, 0)), 40) for t in trees) if h[0]]
        return min(found, key=lambda h: h[3])[:2] if found else None
    x, y0, z = start
    spots = [hit(x, z, y0)]
    for dx, dz in path:
        for k in (0.5, 1.0):
            spots.append(hit(x + dx * k, z + dz * k, y0))
        x, z = x + dx, z + dz
    bm, total = bmesh.new(), len(spots)
    for i, (a, b) in enumerate(zip(spots, spots[1:])):
        if not a or not b or (a[0] - b[0]).length > 2.4:
            continue
        run = b[0] - a[0]
        side_a, side_b = run.cross(a[1]).normalized(), run.cross(b[1]).normalized()
        wa, wb = wide * (1 - i / total) + 0.015, wide * (1 - (i + 1) / total) + 0.015
        quad = [bm.verts.new(p) for p in (a[0] + a[1] * 0.03 - side_a * wa, a[0] + a[1] * 0.03 + side_a * wa, b[0] + b[1] * 0.03 + side_b * wb, b[0] + b[1] * 0.03 - side_b * wb)]
        bm.faces.new(quad)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    return S.solid(forge._object("Crack", bm, family))


def block(family: str, at, half, rot=(0, 0, 0), taper=(1.0, 1.0), chip: float = 0.07, seed: int = 0, root=None, weight: float = 1.0, shear=(0, 0)) -> list:
    """A hand-hewn block: corners not quite square, one or two of them knocked off."""
    rng = np.random.default_rng(seed)
    x, y, z = half
    points = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                k = (taper[0], taper[1]) if sz > 0 else (1, 1)
                c = Vector((sx * x * k[0] + (shear[0] if sz > 0 else 0), sy * y * k[1] + (shear[1] if sz > 0 else 0), sz * z))
                c += Vector(rng.uniform(-1, 1, 3) * chip * 0.5)
                if seed and rng.random() < 0.22:
                    cut = chip * rng.uniform(2.2, 3.6)
                    points += [c - Vector((sx * cut, 0, 0)), c - Vector((0, sy * cut, 0)), c - Vector((0, 0, sz * cut))]
                else:
                    points.append(c)
    move = Matrix.Translation(at) @ forge_turn(rot)
    grain = move.to_3x3() @ Vector([float(i == int(np.argmax(half))) for i in range(3)])
    return _piece(_hull([move @ Vector(p) for p in points], 9), family, root, weight, grain)


_family_material = forge.family_material


def _route(family: str, seam: str | None = None):
    return material(family) if family.startswith(("Paint", "Glow")) else _family_material(family, seam)


forge.family_material = _route  # sculpt.py asks forge for every surface; painted ones are made here
forge.TINTED.add("PaintTint")
