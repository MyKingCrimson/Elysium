"""Dresses a plain R15 mannequin in an armour set, to judge fit and proportion.

Purpose: review renders of unit-space armour stretched onto real body part
sizes, as the game will do. Dependencies: forge.py, build.py, armour_body.py, armour_head.py.
Usage: python mannequin.py <out-dir> <sheet.png> Style[:Helm[:#tint[:FallbackStyle[:Base[:Pieces]]]]] ...
Base = Shirt#rrggbb+Pants#rrggbb (drawn clothing sheets from roblox/assets/cloth, painted on the body).
Pieces = Torso+Pauldron+... (only these armour pieces are worn; default all).
"""
from __future__ import annotations

import math
import os
import sys
import tempfile
from pathlib import Path

import bpy
import mathutils

sys.path.insert(0, str(Path(__file__).parent))
import armour_body  # noqa: E402
import armour_fantasy  # noqa: E402
import armour_forged  # noqa: E402
import armour_hide  # noqa: E402
import armour_lore  # noqa: E402
import armour_styles  # noqa: E402
import armour_gothic  # noqa: E402
import armour_head  # noqa: E402
import armour_options  # noqa: E402
import build  # noqa: E402
import forge  # noqa: E402

# R15 body parts of a Human: (width, depth, height) in studs and centre (x, z). Sides are mirrored.
BODY = {
    "Head": ((1.2, 1.2, 1.2), (0, 5.3)), "UpperTorso": ((2.0, 1.0, 1.6), (0, 3.9)), "LowerTorso": ((2.0, 1.0, 0.4), (0, 2.9)),
    "UpperArm": ((1.0, 1.0, 1.2), (1.5, 4.1)), "LowerArm": ((1.0, 1.0, 1.05), (1.5, 2.97)), "Hand": ((1.0, 1.0, 0.3), (1.5, 2.3)),
    "UpperLeg": ((1.0, 1.0, 1.2), (0.5, 2.1)), "LowerLeg": ((1.0, 1.0, 1.2), (0.5, 0.9)), "Foot": ((1.0, 1.0, 0.3), (0.5, 0.15)),
}
SIDED = {"UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"}
STEEL = (0.5, 0.53, 0.57)
FIGURE_HEIGHT = 7.0  # studs shown top to bottom
SPACING = float(os.environ.get("MANNEQUIN_SPACING", "4.6"))  # studs between figures: wide enough that cloaks and shoulders never cross into a neighbour's slice
FIGURE_TURN = float(os.environ.get("FIGURE_TURN", 0))  # degrees each figure turns in place (env FIGURE_TURN, 90 = side views)
VIEW_DOWN = float(os.environ.get("VIEW_DOWN", 0))  # degrees the camera looks down on the figures (env VIEW_DOWN, e.g. 55 to judge shoulders from above)
VIEW_TURN = float(os.environ.get("VIEW_TURN", 18))  # degrees the camera stands off to the side (env VIEW_TURN, e.g. 160 to see backs)


def dummy_material() -> bpy.types.Material:
    mat = bpy.data.materials.new("Dummy")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.14, 0.13, 1)
    return mat


CLOTH_DIR = Path(__file__).resolve().parents[2] / "assets" / "cloth"
SHEET_W, SHEET_H = 585, 559
SKIN = (214, 178, 150)
# Classic clothing template: face rectangles (x, y, w, h) and the share of the strip each R15 part takes, top to bottom.
T_TORSO = {"front": (231, 74, 128, 128), "right": (165, 74, 64, 128), "left": (361, 74, 64, 128), "back": (427, 74, 128, 128)}
T_RIGHT = {"left": (19, 355, 64, 128), "back": (85, 355, 64, 128), "right": (151, 355, 64, 128), "front": (217, 355, 64, 128)}
T_LEFT = {"front": (308, 355, 64, 128), "left": (374, 355, 64, 128), "back": (440, 355, 64, 128), "right": (506, 355, 64, 128)}
SPAN = {"UpperTorso": (0.0, 0.8), "LowerTorso": (0.8, 1.0), "UpperArm": (0.0, 0.47), "LowerArm": (0.47, 0.88), "Hand": (0.88, 1.0),
        "UpperLeg": (0.0, 0.445), "LowerLeg": (0.445, 0.89), "Foot": (0.89, 1.0)}


def body_material(base: str, out: Path) -> bpy.types.Material:
    """Skin with the drawn shirt and trousers painted on, as one image laid out like the clothing template."""
    import numpy as np
    from PIL import Image
    canvas = Image.new("RGBA", (SHEET_W, SHEET_H), SKIN + (255,))
    shirt, pants = (base.split("+") + [""])[:2]
    for layer in (pants, shirt):          # the shirt lies over the trousers
        if not layer:
            continue
        name, colour = layer.split("#")
        tint = np.array([int(colour[k:k + 2], 16) for k in (0, 2, 4)]) / 255.0
        pixels = np.asarray(Image.open(CLOTH_DIR / f"{name}.png").convert("RGBA")).astype(float)
        pixels[..., :3] *= tint
        canvas.alpha_composite(Image.fromarray(pixels.astype(np.uint8), "RGBA"))
    path = out / f"body_{base.replace('#', '_').replace('+', '_')}.png"
    canvas.convert("RGB").save(path)
    mat = bpy.data.materials.new("Body")
    mat.use_nodes = True
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(path))
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    return mat


def map_box(box: bpy.types.Object, part: str, side: int) -> None:
    """Lays the template over a body box: every side face takes its strip, cut to the part's share of it."""
    rects = T_TORSO if "Torso" in part else (T_RIGHT if side < 0 else T_LEFT)   # the figure faces -Y: its right is at -X
    top, bottom = SPAN[part]
    mesh = box.data
    uv = mesh.uv_layers.active or mesh.uv_layers.new()
    for poly in mesh.polygons:
        n = poly.normal
        face = "front" if n.y < -0.5 else "back" if n.y > 0.5 else "right" if n.x < -0.5 else "left" if n.x > 0.5 else None
        for loop in poly.loop_indices:
            co = mesh.vertices[mesh.loops[loop].vertex_index].co
            if face is None:
                # the ends inside a joint carry on the cloth of the strip they close
                fx, fy, fw, fh = rects["front"]
                end = top + (0.04 if n.z > 0 else 0.96) * (bottom - top)
                uv.data[loop].uv = ((fx + (co.x + 0.5) * fw) / SHEET_W, 1 - (fy + end * fh) / SHEET_H)
                continue
            fx, fy, fw, fh = rects[face]
            across = {"front": co.x + 0.5, "back": 0.5 - co.x, "right": 0.5 - co.y, "left": co.y + 0.5}[face]
            down = top + (0.5 - co.z) * (bottom - top)
            uv.data[loop].uv = ((fx + across * fw) / SHEET_W, 1 - (fy + down * fh) / SHEET_H)


def figure(style: str, helm: str | None, out: Path, tint, fallback: str, skin, base: str = "", pieces: str = "") -> list[bpy.types.Object]:
    """One dressed dummy. A style study only replaces some pieces; the rest come
    from `fallback`. A piece named <Style><Piece>L is worn on the left side only (+X: the figure faces -Y)."""
    x, scale, made = 0, 1.0, []
    modules = (armour_forged, armour_styles, armour_hide, armour_lore, armour_fantasy, armour_options, armour_gothic, armour_head, armour_body)
    known = {name for mod in modules for name in mod.ITEMS}
    wanted = []
    only = set(pieces.split("+")) if pieces else None
    drawn = body_material(base, out) if base else None
    for piece, (_, part) in armour_body.PIECES.items():
        if only is not None and piece not in only:
            continue
        name = style + piece if style + piece in known else fallback + piece
        left = name + "L" if name + "L" in known else name
        wanted.append((name, part, (-1,) if left != name else ((-1, 1) if part in SIDED else (1,))))
        if left != name:
            wanted.append((left, part, (1,)))
    if helm:
        wanted.append((helm, "Head", (1,)))
    for name, part, sides in wanted:
        module = next(mod for mod in modules if name in mod.ITEMS)
        item = forge.finish(name, module.ITEMS[name]())
        if GREY:  # the plain grey test: shapes only, no paint
            item.data.materials.clear()
            item.data.materials.append(grey_material())
            meshes = [item]
        else:
            maps = forge.bake(item, out, getattr(module, "MAP_SIZE", {}).get(name, forge.MAP_SIZE))
            meshes = forge.split_meshes(item)
            forge.baked_material(meshes, maps, tint)
        size, (px, pz) = BODY[part]
        for n, side in enumerate(sides):
            for mesh in meshes:
                copy = mesh if n == 0 else mesh.copy()
                if n > 0:
                    bpy.context.scene.collection.objects.link(copy)
                copy.scale = (size[0] * scale * side, size[1] * scale, size[2] * scale)
                copy.location = (x + px * side * scale, 300, pz * scale)  # parked away from the next bake
                made.append(copy)
    made += drapes(style, x, scale)
    for part, (size, (px, pz)) in BODY.items():
        for side in ((-1, 1) if part in SIDED else (1,)):
            if part == "Head":  # the default R15 head is round
                bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=1, vertices=20, location=(x, 300, pz * scale))
            else:
                bpy.ops.mesh.primitive_cube_add(size=1, location=(x + px * side * scale, 300, pz * scale))
            box = bpy.context.active_object
            box.scale = tuple(s * scale * 0.98 for s in size)
            if drawn and part != "Head":
                map_box(box, part, side)
                box.data.materials.append(drawn)
            else:
                box.data.materials.append(drawn and SKIN_MAT[0] or skin)
            made.append(box)
    return made


SKIN_MAT: list = []
GREY = bool(os.environ.get("MANNEQUIN_GREY"))


def grey_material() -> bpy.types.Material:
    mat = bpy.data.materials.get("PlainGrey") or bpy.data.materials.new("PlainGrey")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.5, 0.5, 0.5, 1)
    bsdf.inputs["Roughness"].default_value = 0.6
    return mat
CLOTH_ANCHOR = {"Cape": "UpperTorso", "FoldedCape": "UpperTorso", "CoatSkirt": "LowerTorso", "Tabard": "LowerTorso", "BackTabard": "LowerTorso",
                "SplitSkirtKnee": "LowerTorso", "SplitSkirt": "LowerTorso", "SplitSkirtLong": "LowerTorso",
                "ArmingSkirt": "LowerTorso", "ArmingSkirtLong": "LowerTorso", "FoldedTabard": "LowerTorso",
                "ArmCloak": "UpperArm", "ArmCloakTorn": "UpperArm", "ArmCloakGilt": "UpperArm",
                "TornCape": "UpperTorso", "ArmingSkirtCoins": "LowerTorso", "ArmingSkirtVine": "LowerTorso", "ArmingSkirtStep": "LowerTorso", "ArmingSkirtLace": "LowerTorso", "ArmingSkirtPleat": "LowerTorso", "GownSkirt": "LowerTorso", "SweptSkirt": "LowerTorso", "FinTrain": "LowerTorso", "CoatTails": "LowerTorso", "LadyGown": "LowerTorso"}


def drapes(style: str, x: float, scale: float) -> list[bpy.types.Object]:
    """The set's flowing cloths (look.drapes in the game), shown hanging at rest from their real cloth meshes' grids."""
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "cloth"))
    import cloth_meshes  # noqa: E402
    CLOTH_ANCHOR.update(getattr(sys.modules.get("panel_cloths"), "ANCHORS", {}))
    made = []
    for mod in (*(sys.modules.get(f"armour_{m}") for m in ("raised", "cuts", "smith", "irons", "cast", "noble", "hunt", "legend", "realms", "second", "steelmaw", "lady", "road")), armour_forged, armour_styles, armour_hide, armour_lore):
        if made or mod is None:
            continue
        for kind, colour in getattr(mod, "DRAPES", {}).get(style, []):
            colour = "#B4B4B4" if GREY else colour  # the grey test shows the cloth's shape too (the critic's side view)
            skin = cloth_meshes.sheet(kind)
            _, (px, pz) = BODY[CLOTH_ANCHOR[kind]]
            verts = [(x + px + p[0] * scale, 300 + p[1] * scale, pz * scale + p[2] * scale) for p in skin["verts"]]
            faces = skin["faces"]
            mesh = bpy.data.meshes.new(kind)
            mesh.from_pydata(verts, [], faces)
            layer = mesh.uv_layers.new()
            for loop in mesh.loops:
                layer.data[loop.index].uv = skin["uvs"][loop.vertex_index]
            mesh.polygons.foreach_set("use_smooth", [True] * len(faces))
            obj = bpy.data.objects.new(style + kind, mesh)
            bpy.context.scene.collection.objects.link(obj)
            solid = obj.modifiers.new("Solid", "SOLIDIFY")
            solid.thickness = 0.03
            mat = bpy.data.materials.new(style + kind)
            mat.use_nodes = True
            mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = tuple((int(colour.lstrip("#")[k:k + 2], 16) / 255) ** 2.2 for k in (0, 2, 4)) + (1,)
            mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
            if not GREY:  # the cloth's painted map, tinted as the game tints it
                chart = Path(tempfile.mkdtemp()) / f"{kind}.png"
                cloth_meshes.paint_map(chart, coat=kind in cloth_meshes.COATS, kind=kind)
                nodes, links = mat.node_tree.nodes, mat.node_tree.links
                tex, mix = nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeVectorMath")
                tex.image = bpy.data.images.load(str(chart))
                mix.operation = "MULTIPLY"
                mix.inputs[1].default_value = nodes["Principled BSDF"].inputs["Base Color"].default_value[:3]
                links.new(tex.outputs["Color"], mix.inputs[0])
                links.new(mix.outputs[0], nodes["Principled BSDF"].inputs["Base Color"])
            mesh.materials.append(mat)
            made.append(obj)
    return made


def main() -> None:
    out, sheet = Path(sys.argv[1]), Path(sys.argv[2])
    scale = 1.0
    forge.reset()
    skin = dummy_material()
    flesh = bpy.data.materials.new("Skin")
    flesh.use_nodes = True
    flesh.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = tuple((c / 255) ** 2.2 for c in SKIN) + (1,)
    SKIN_MAT.append(flesh)
    groups = []
    for i, spec in enumerate(a for a in sys.argv[3:] if not a.startswith("--") and a != str(scale)):
        fields = spec.split(":") + ["", "", "", "", ""]
        style, helm, colour, fallback = fields[0], fields[1], fields[2] or "#80878F", fields[3] or "Gothic"
        tint = tuple((int(colour.lstrip("#")[k:k + 2], 16) / 255) ** 2.2 for k in (0, 2, 4))
        groups.append(figure(style, helm or None, out, tint, fallback, skin, fields[4], fields[5]))
    build.SHEET_TURN = 0
    for i, group in enumerate(groups):  # stand them in a row, turned a little
        for obj in group:
            obj.location.y -= 300
            obj.location.x += i * SPACING
            if FIGURE_TURN:  # each figure turns on its own spot, so side views stay side by side
                pivot = mathutils.Matrix.Translation((i * SPACING, 0, 0))
                obj.matrix_basis = pivot @ mathutils.Matrix.Rotation(math.radians(FIGURE_TURN), 4, "Z") @ pivot.inverted() @ obj.matrix_basis
    worn = {obj for group in groups for obj in group}
    for obj in bpy.context.scene.objects:  # bake helpers left at the origin must not show at the first figure's feet
        if obj.type == "MESH" and obj not in worn:
            obj.hide_render = True
    scene = bpy.context.scene
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    width = SPACING * len(groups)
    cam.data.ortho_scale = width
    scene.render.resolution_x = round(640 * SPACING / 4.6) * len(groups)
    scene.render.resolution_y = int(scene.render.resolution_x * FIGURE_HEIGHT / width)
    turn = math.radians(VIEW_TURN)
    down = math.radians(VIEW_DOWN)
    aim_z = FIGURE_HEIGHT / 2 - 0.25 + (1.2 if VIEW_DOWN else 0)  # looking down, frame the shoulders rather than the feet
    cam.location = (width / 2 - SPACING / 2 + 40 * math.cos(down) * math.sin(turn), -40 * math.cos(down) * math.cos(turn), aim_z + 40 * math.sin(down))
    cam.rotation_euler = (math.radians(90 - VIEW_DOWN), 0, turn)
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle = 2.0, math.radians(12)
    sun.rotation_euler = (math.radians(55), 0, math.radians(-40))
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.39, 0.35, 1)
    scene.world = world
    scene.render.film_transparent = True
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = str(sheet)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
