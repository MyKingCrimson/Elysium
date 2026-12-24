"""Item model workshop: mesh helpers, family shaders and the bake to one map set.

Purpose: build an item as a real mesh, paint it from the shared material
families with wear that follows its edges and creases, and bake Color, Normal,
Roughness and Metalness maps for a Roblox SurfaceAppearance.
Dependencies: bpy (pip), numpy, the painted swatches in roblox/textures/maps.
Public API: reset(), sweep(), lathe(), arc(), rock(), place(), finish(), bake(), split_meshes(), baked_material(), export(), triangles().
Units: 1 Blender unit = 1 stud. +Z is up (the blade or head direction).
"""
from __future__ import annotations

import math
from pathlib import Path

import bpy  # isort: skip  (bmesh only loads once bpy has)
import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise

SWATCHES = Path(__file__).resolve().parents[2] / "textures" / "maps"
SWATCH_TILE = 1.5  # studs covered by one swatch
METALS = {"Iron", "Steel", "Copper", "Silver", "Gold", "CrimsonSteel", "Lead", "ColdIron", "Platinum",
          "Electrum", "Brass", "Mithral", "Adamantine", "Mail", "Metal"}
GLASSY = {"Gem", "Obsidian", "GlacialObsidian"}  # smooth minerals: no edge wear, crisp facets
TINTED = {"Metal", "Gem"}  # pale neutral families: their faces become a separate "_Tint" mesh the game colours
# How wear shows: metal brightens and smooths on edges; stone, wood and bone lighten.
EDGE_LIGHTEN = {"metal": 0.45, "other": 0.12, "glassy": 0.0}
CREASE_DARKEN = 0.6  # ambient occlusion painted in creases only (no cast light)
GRIME = 0.28  # broad soot and handling dirt, heavier low on the piece, to sit with the worn drawn clothing
RELIEF = 1.0  # strength of the swatches' own height in the normal map
BEVEL_RADIUS = 0.03  # studs: the rounded edge baked into the normal map
EDGE_WEAR_RADIUS = 0.05  # studs: how far wear reaches in from an edge
MAP_SIZE = 512  # small props: 256 or 512


def reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 8
    scene.render.bake.margin = 6


# --------------------------------------------------------------------------
# Mesh helpers. Each returns a new object whose faces all carry `family`.
# --------------------------------------------------------------------------
def _object(name: str, bm: bmesh.types.BMesh, family: str) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["family"] = family
    return obj


def _frames(path: list[Vector], side: Vector) -> list[Matrix]:
    """One frame per path point: local X = `side`-ish, local Z = along the path."""
    frames = []
    for i, p in enumerate(path):
        tangent = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        y = tangent.cross(side).normalized()
        x = y.cross(tangent).normalized()
        m = Matrix((x, y, tangent)).transposed().to_4x4()
        m.translation = p
        frames.append(m)
    return frames


def sweep(name: str, family: str, section: list[tuple[float, float]], path: list[tuple[float, float, float]],
          scales: list[tuple[float, float]] | None = None, side=(1, 0, 0), cap: bool = True) -> bpy.types.Object:
    """Carries a closed section (x, y) along a path; scales[i] sizes it at point i.
    A scale of (0, 0) closes the sweep to a point."""
    pts = [Vector(p) for p in path]
    scales = scales or [(1, 1)] * len(pts)
    bm = bmesh.new()
    rings = []
    for frame, (sx, sy) in zip(_frames(pts, Vector(side)), scales):
        if sx == 0 and sy == 0:
            rings.append([bm.verts.new(frame.translation)])
        else:
            rings.append([bm.verts.new(frame @ Vector((x * sx, y * sy, 0))) for x, y in section])
    n = len(section)
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        for ring in (rings[0], rings[-1]):
            if len(ring) > 2:
                bm.faces.new(ring)
    return _object(name, bm, family)


def lathe(name: str, family: str, profile: list[tuple[float, float]], segments: int = 16,
          squash: float = 1.0, square: float = 2.0) -> bpy.types.Object:
    """Turns a profile of (radius, z) around Z. squash < 1 flattens it along Y (an
    oval grip); square > 2 pushes the round towards a rounded box (armour that
    must enclose a blocky limb)."""
    def corner(v: float) -> float:
        return math.copysign(abs(v) ** (2 / square), v)

    ring = [(corner(math.cos(a)), corner(math.sin(a)) * squash) for a in (2 * math.pi * (i + 0.5) / segments for i in range(segments))]
    path = [(0, 0, z) for _, z in profile]
    scales = [(r, r) for r, _ in profile]
    return sweep(name, family, ring, path, scales)


def rock(name: str, family: str, radius: tuple[float, float, float], seed: int, rough: float = 0.35,
         detail: int = 2) -> bpy.types.Object:
    """A broken lump with flat fracture faces."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1)
    offset = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
    for v in bm.verts:
        n = noise.noise(v.co * 1.3 + offset) + 0.5 * noise.noise(v.co * 3.1 + offset)
        v.co *= 1 + rough * n
        v.co = Vector((v.co.x * radius[0], v.co.y * radius[1], v.co.z * radius[2]))
    for edge in bm.edges:
        edge.smooth = False  # every facet keeps its own normal
    return _object(name, bm, family)


def arc(name: str, family: str, radius: float, angle0: float, angle1: float, wall: list[tuple[float, float]],
        segments: int = 10, flare: list[float] | None = None) -> bpy.types.Object:
    """Part of a shell: a wall section of (height z, radial offset) carried round
    Z from angle0 to angle1 (degrees; 0 looks along -Y, the face side)."""
    path = []
    for i in range(segments + 1):
        a = math.radians(angle0 + (angle1 - angle0) * i / segments)
        path.append((radius * math.sin(a), -radius * math.cos(a), 0))
    scales = [(f, 1) for f in flare] if flare else None
    return sweep(name, family, wall, path, scales, side=(0, 0, 1))


def place(obj: bpy.types.Object, at=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)) -> bpy.types.Object:
    obj.location = at
    obj.rotation_euler = [math.radians(a) for a in rot]
    obj.scale = scale
    return obj


# --------------------------------------------------------------------------
# Shaders: one material per family, switchable to emit a single channel.
# --------------------------------------------------------------------------
def _image(path: Path, data: bool) -> bpy.types.Image:
    img = bpy.data.images.load(str(path), check_existing=True)
    img.colorspace_settings.name = "Non-Color" if data else "sRGB"
    return img


def _options(text: str) -> tuple[bool, float, float, float, float, float]:
    """Shader options after "~" in a family: g = grain along +Z, r0.5 = roughness
    times 0.5, s2 = swatch twice as fine, w0.5 = half the edge wear,
    h0.2 = a fifth of the swatch's own relief, a0.5 = half the crease dirt."""
    grain, values = False, {"r": 1.0, "s": 1.0, "w": 1.0, "h": 1.0, "a": 1.0}
    for option in filter(None, text.split("~")):
        if option == "g":
            grain = True
        else:
            values[option[0]] = float(option[1:])
    return grain, values["r"], values["s"], values["w"], values["h"], values["a"]


def family_material(family: str, seam: str | None = None) -> bpy.types.Material:
    """Painted family, box-projected in object space, with edge wear and crease
    dirt. `seam` adds veins of a second family through the first (ore)."""
    key = family + ("+" + seam if seam else "")
    if key in bpy.data.materials:
        return bpy.data.materials[key]
    family = family.partition("@")[0]  # "@Visor" only names the mesh the faces end up in
    family, _, options = family.partition("~")  # "Timber#8A6A4A~g~r0.8": shader options, see _options()
    grain, polish, tile, wear, relief, crease = _options(options)
    family, _, dye = family.partition("#")  # "Cloth#8A3A3A": a pale family dyed with a plant or mineral colour
    mat = bpy.data.materials.new(key)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    new, link = nt.nodes.new, nt.links.new

    coord = new("ShaderNodeTexCoord")
    mapping = new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (tile / SWATCH_TILE,) * 3
    if grain:  # the swatch's grain runs across the image: turn it to run up +Z on every side of a shaft
        split, turned, across = new("ShaderNodeSeparateXYZ"), new("ShaderNodeCombineXYZ"), new("ShaderNodeMath")
        link(coord.outputs["Object"], split.inputs[0])
        link(split.outputs["X"], across.inputs[0])
        link(split.outputs["Y"], across.inputs[1])
        link(split.outputs["Z"], turned.inputs["X"])
        link(split.outputs["Z"], turned.inputs["Y"])
        link(across.outputs[0], turned.inputs["Z"])
        link(turned.outputs[0], mapping.inputs["Vector"])
    else:
        link(coord.outputs["Object"], mapping.inputs["Vector"])

    def swatch(name: str, kind: str):
        node = new("ShaderNodeTexImage")
        node.image = _image(SWATCHES / f"{name}_{kind}.png", data=kind != "Color")
        node.projection = "BOX"
        node.projection_blend = 0.25
        link(mapping.outputs["Vector"], node.inputs["Vector"])
        return node.outputs["Color"]

    def mix(a, b, factor, blend="MIX"):
        node = new("ShaderNodeMix")
        node.data_type = "RGBA"
        node.blend_type = blend
        for socket, value in ((node.inputs[0], factor), (node.inputs[6], a), (node.inputs[7], b)):
            if hasattr(value, "is_linked") or isinstance(value, bpy.types.NodeSocket):
                link(value, socket)
            elif isinstance(value, (int, float)):
                socket.default_value = value
            else:
                socket.default_value = value
        return node.outputs[2]

    def math_node(op, a, b=None):
        node = new("ShaderNodeMath")
        node.operation = op
        node.use_clamp = True
        for socket, value in ((node.inputs[0], a), (node.inputs[1], b)):
            if value is None:
                continue
            if isinstance(value, bpy.types.NodeSocket):
                link(value, socket)
            else:
                socket.default_value = value
        return node.outputs[0]

    color, rough, height = swatch(family, "Color"), swatch(family, "Roughness"), swatch(family, "Height")
    metal: object = 1.0 if family in METALS else 0.0
    if polish != 1:
        rough = math_node("MULTIPLY", rough, polish)
    if dye:
        rgb = [(int(dye[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]
        color = mix(color, (*rgb, 1), 1.0, "MULTIPLY")
    if seam:
        veins = new("ShaderNodeTexNoise")
        veins.inputs["Scale"].default_value = 2.2
        veins.inputs["Detail"].default_value = 3
        link(coord.outputs["Object"], veins.inputs["Vector"])
        ramp = new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.56
        ramp.color_ramp.elements[1].position = 0.6
        link(veins.outputs["Fac"], ramp.inputs["Fac"])
        mask = ramp.outputs["Color"]
        color = mix(color, swatch(seam, "Color"), mask)
        rough = mix(rough, swatch(seam, "Roughness"), mask)
        metal = mask if seam in METALS else 0.0

    # edge wear: where the rounded normal leaves the true one
    bevel = new("ShaderNodeBevel")
    bevel.samples = 8
    bevel.inputs["Radius"].default_value = EDGE_WEAR_RADIUS
    geometry = new("ShaderNodeNewGeometry")
    dot = new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    link(bevel.outputs["Normal"], dot.inputs[0])
    link(geometry.outputs["Normal"], dot.inputs[1])
    edge = math_node("SUBTRACT", math_node("MULTIPLY", math_node("SUBTRACT", 1.0, dot.outputs["Value"]), 16.0), 0.2)
    breakup = new("ShaderNodeTexNoise")
    breakup.inputs["Scale"].default_value = 9
    link(coord.outputs["Object"], breakup.inputs["Vector"])
    edge = math_node("MULTIPLY", edge, math_node("ADD", breakup.outputs["Fac"], 0.25))
    lighten = EDGE_LIGHTEN["metal" if family in METALS else "glassy" if family in GLASSY else "other"] * wear
    color = mix(color, (0.82, 0.78, 0.72, 1), math_node("MULTIPLY", edge, lighten))
    if family in METALS:
        rough = mix(rough, (0.15, 0.15, 0.15, 1), math_node("MULTIPLY", edge, 0.6))

    # crease dirt: occlusion only, short range, so nothing reads as a cast shadow
    ao = new("ShaderNodeAmbientOcclusion")
    ao.samples = 8
    ao.inputs["Distance"].default_value = 0.25
    shade = math_node("ADD", math_node("MULTIPLY", ao.outputs["AO"], CREASE_DARKEN * crease), 1 - CREASE_DARKEN * crease)
    color = mix((0.06, 0.05, 0.045, 1), color, shade)

    # grime: large soft blotches, stronger toward the bottom of the piece
    if family not in GLASSY:
        soot = new("ShaderNodeTexNoise")
        soot.inputs["Scale"].default_value = 3.5
        soot.inputs["Detail"].default_value = 3
        link(coord.outputs["Object"], soot.inputs["Vector"])
        separate = new("ShaderNodeSeparateXYZ")
        link(coord.outputs["Generated"], separate.inputs["Vector"])
        low = math_node("SUBTRACT", 1.15, separate.outputs["Z"])
        amount = math_node("MULTIPLY", math_node("MULTIPLY", soot.outputs["Fac"], low), GRIME * 1.6)
        color = mix(color, (0.09, 0.075, 0.06, 1), amount)

    # surface relief: the family's height, plus the rounded edge
    small_bevel = new("ShaderNodeBevel")
    small_bevel.samples = 8
    small_bevel.inputs["Radius"].default_value = BEVEL_RADIUS
    bump = new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35 * relief * RELIEF
    bump.inputs["Distance"].default_value = 0.02
    link(height, bump.inputs["Height"])
    link(small_bevel.outputs["Normal"], bump.inputs["Normal"])

    bsdf = new("ShaderNodeBsdfPrincipled")
    link(color, bsdf.inputs["Base Color"])
    link(rough, bsdf.inputs["Roughness"])
    if isinstance(metal, bpy.types.NodeSocket):
        link(metal, bsdf.inputs["Metallic"])
    else:
        bsdf.inputs["Metallic"].default_value = metal
    link(bump.outputs["Normal"], bsdf.inputs["Normal"])
    out = new("ShaderNodeOutputMaterial")
    link(bsdf.outputs["BSDF"], out.inputs["Surface"])

    emit = new("ShaderNodeEmission")
    emit.name = "ChannelEmit"
    # remember what to emit for each baked channel
    for label, value in (("Color", color), ("Roughness", rough), ("Metalness", metal)):
        hold = new("NodeReroute")
        hold.name = "Channel" + label
        if isinstance(value, bpy.types.NodeSocket):
            link(value, hold.inputs[0])
        else:
            constant = new("ShaderNodeValue")
            constant.outputs[0].default_value = value
            link(constant.outputs[0], hold.inputs[0])
    target = new("ShaderNodeTexImage")
    target.name = "BakeTarget"
    return mat


# --------------------------------------------------------------------------
# Finish, bake, export
# --------------------------------------------------------------------------
def finish(name: str, parts: list[bpy.types.Object], seams: dict[str, str] | None = None) -> bpy.types.Object:
    """Joins the parts into one mesh with one UV layout; faces keep their family."""
    seams = seams or {}
    for obj in parts:
        family = obj["family"]
        obj.data.materials.append(family_material(family, seams.get(obj.name)))
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    item = bpy.context.view_layer.objects.active
    item.name = name
    bpy.ops.object.shade_auto_smooth(angle=math.radians(38))
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    return item


def bake(item: bpy.types.Object, out: Path, size: int = MAP_SIZE) -> dict[str, Path]:
    """Bakes Color, Roughness, Metalness (as emission, exact values) and Normal."""
    out.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    bpy.ops.object.select_all(action="DESELECT")
    item.select_set(True)
    bpy.context.view_layer.objects.active = item
    paths = {}
    for channel in ("Color", "Roughness", "Metalness", "Normal"):
        image = bpy.data.images.new(f"{item.name}_{channel}", size, size, alpha=False)
        image.colorspace_settings.name = "sRGB" if channel == "Color" else "Non-Color"
        for slot in item.material_slots:
            nt = slot.material.node_tree
            target = nt.nodes["BakeTarget"]
            target.image = image
            nt.nodes.active = target
            surface = nt.nodes["Material Output"].inputs["Surface"]
            if channel == "Normal":
                nt.links.new(nt.nodes["Principled BSDF"].outputs["BSDF"], surface)
            else:
                emit = nt.nodes["ChannelEmit"]
                nt.links.new(nt.nodes["Channel" + channel].outputs[0], emit.inputs["Color"])
                nt.links.new(emit.outputs["Emission"], surface)
        bpy.ops.object.bake(type="NORMAL" if channel == "Normal" else "EMIT")
        path = out / f"{item.name}_{channel}.png"
        image.filepath_raw = str(path)
        image.file_format = "PNG"
        image.save()
        paths[channel] = path
    return paths


def split_meshes(item: bpy.types.Object) -> list[bpy.types.Object]:
    """After the bake: one mesh per moving piece ("@Visor") and, within each,
    the pale neutral faces on their own ("_Tint") so the game can colour them. All meshes
    keep the one UV layout and read the same maps."""
    def suffix(material_name: str) -> str:
        family = material_name.split("+")[0]
        piece = family.partition("@")[2]
        tinted = family.partition("@")[0].partition("~")[0].partition("#")[0] in TINTED
        return ("_" + piece if piece else "") + ("_Tint" if tinted else "")

    suffixes = [suffix(slot.material.name) for slot in item.material_slots]
    kinds = sorted(set(suffixes))
    if len(kinds) == 1:
        item.name += kinds[0]
        return [item]
    base = item.name
    keep = "" if "" in kinds else kinds[0]
    result = [item]
    for kind in kinds:
        if kind == keep:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        item.select_set(True)
        bpy.context.view_layer.objects.active = item
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="DESELECT")
        bpy.ops.object.mode_set(mode="OBJECT")
        for poly in item.data.polygons:
            poly.select = suffixes[poly.material_index] == kind
        before = set(bpy.data.objects)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        piece = (set(bpy.data.objects) - before).pop()
        piece.name = base + kind
        result.append(piece)
    item.name = base + keep
    return result


def baked_material(objects: list[bpy.types.Object], maps: dict[str, Path], tint: tuple | None = (1, 1, 1)) -> None:
    """Replaces the family shaders by materials that read the baked maps, as a
    SurfaceAppearance will in Roblox. A "_Tint" mesh is multiplied by `tint`;
    pass None to leave the colour map wired straight in, as an FBX export needs."""
    for obj in objects:
        mat = bpy.data.materials.new(obj.name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes["Principled BSDF"]

        def tex(channel: str):
            node = nt.nodes.new("ShaderNodeTexImage")
            node.image = _image(maps[channel], data=channel != "Color")
            return node.outputs["Color"]

        colour = tex("Color")
        if tint and obj.name.endswith("_Tint"):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
            mix.inputs[0].default_value = 1
            mix.inputs[7].default_value = (*tint, 1)
            nt.links.new(colour, mix.inputs[6])
            colour = mix.outputs[2]
        nt.links.new(colour, bsdf.inputs["Base Color"])
        nt.links.new(tex("Roughness"), bsdf.inputs["Roughness"])
        nt.links.new(tex("Metalness"), bsdf.inputs["Metallic"])
        normal = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex("Normal"), normal.inputs["Color"])
        nt.links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
        obj.data.materials.clear()
        obj.data.materials.append(mat)


def export(objects: list[bpy.types.Object], out: Path) -> Path:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    path = out / f"{objects[0].name}.fbx"
    bpy.ops.export_scene.fbx(filepath=str(path), use_selection=True, mesh_smooth_type="FACE",
                             bake_space_transform=True, add_leaf_bones=False)
    return path


def triangles(objects: list[bpy.types.Object]) -> int:
    return sum(len(p.vertices) - 2 for obj in objects for p in obj.data.polygons)
