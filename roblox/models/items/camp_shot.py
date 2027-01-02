"""The camp set by firelight: the whole camp at dusk, or single pieces in mist light.

Dependencies: studio_shot.py (mist), forge.py (materials). Usage: python3 camp_shot.py <built> <out.jpg> <camp|cook|spit|Name> [width]
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
import forge  # noqa: E402
import studio_shot as T  # noqa: E402

RIM = 2.05


def put(folder: Path, name: str, at=(0, 0, 0), turn: float = 0.0, pose=None, tint=None):
    bpy.ops.import_scene.fbx(filepath=str(folder / f"{name}.fbx"))
    parts = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    forge.baked_material(parts, {m: folder / f"{name}_{m}.png" for m in ("Color", "Normal", "Roughness", "Metalness")}, None)
    for o in parts:
        o.matrix_world = (pose or Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z")) @ o.matrix_world
        if tint:
            for slot in o.material_slots:
                nt = slot.material.node_tree
                shader = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
                source = shader.inputs["Base Color"].links[0].from_socket
                mul = nt.nodes.new("ShaderNodeMix")
                mul.data_type, mul.blend_type, mul.inputs[0].default_value = "RGBA", "MULTIPLY", 1
                nt.links.new(source, mul.inputs[6])
                mul.inputs[7].default_value = (*tint, 1)
                nt.links.new(mul.outputs[2], shader.inputs["Base Color"])
    return parts


def plain(colour, rough, glow=0.0):
    m = bpy.data.materials.new("Plain")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value = (*colour, 1), rough
    if glow:
        b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (*colour, 1), glow
    return m


def ground() -> None:
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=220, y_subdivisions=220, size=90, location=(0, 20, 0))
    o = bpy.context.active_object
    co = np.empty(len(o.data.vertices) * 3, np.float32)
    o.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    from carve import fbm
    far = np.hypot(co[:, 0], co[:, 1] + 20)
    co[:, 2] = 0.16 * fbm(co, 0.35, 4, 2) * np.clip((far - 2.3) / 2, 0, 1) + 0.03 * fbm(co, 2.5, 3, 4) - 0.02 + np.clip(far - 9, 0, 30) * 0.02
    o.data.vertices.foreach_set("co", co.ravel())
    bpy.ops.object.shade_smooth()
    m = plain((0.05, 0.04, 0.028), 0.95)
    nt = m.node_tree
    place, size = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeVectorMath")
    size.operation, size.inputs[1].default_value = "SCALE", (0, 0, 0)
    size.inputs["Scale"].default_value = 1 / 14
    nt.links.new(place.outputs["Object"], size.inputs[0])
    for kind, target in (("color", "Base Color"), ("normal", "Normal")):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(f"/mnt/project-files/world-surfaces/orchard/{kind}/orchard_b1.png")
        nt.links.new(size.outputs[0], t.inputs[0])
        out = t.outputs[0]
        if kind == "normal":
            t.image.colorspace_settings.name = "Non-Color"
            bump = nt.nodes.new("ShaderNodeNormalMap")
            bump.inputs["Strength"].default_value = 1.6
            nt.links.new(out, bump.inputs["Color"])
            out = bump.outputs[0]
        nt.links.new(out, nt.nodes["Principled BSDF"].inputs[target])
    o.data.materials.append(m)


def food(at, r, colour=(0.16, 0.06, 0.02)):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=0.03, location=at, vertices=48)
    bpy.context.active_object.data.materials.append(plain(colour, 0.35))


def fire() -> None:
    for (x, y, z), power, size in (((0, 0, 1.15), 150, 0.3), ((0.5, -0.9, 0.55), 30, 0.25), ((-0.6, 0.7, 0.6), 25, 0.25)):
        light = bpy.data.objects.new("Fire", bpy.data.lights.new("Fire", "POINT"))
        light.data.energy, light.data.color, light.data.shadow_soft_size = power, (1, 0.5, 0.17), size
        light.location = (x, y, z)
        bpy.context.scene.collection.objects.link(light)


def camera(at, look, lens=50) -> None:
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.lens = lens
    cam.location = at
    cam.rotation_euler = (Vector(look) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam


def dusk(strength=0.6) -> None:
    world = bpy.data.worlds.new("Dusk")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.3, 0.38, 0.5, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = strength
    bpy.context.scene.world = world
    T.area((-9, 7, 7), (0, 0, 1.5), (6, 5), 2600, (0.72, 0.8, 1))
    T.area((10, -12, 9), (0, 0, 2), (9, 7), 900, (1, 0.86, 0.7))


def main() -> None:
    folder, out, what = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    width = int(sys.argv[4]) if len(sys.argv) > 4 else 1400
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    ratio = 0.6
    dip = Matrix.Translation((0.35, -0.3, RIM - 0.06)) @ Matrix.Rotation(math.radians(-38), 4, "Z") @ Matrix.Rotation(math.radians(52), 4, "X")
    if what in ("camp", "cook", "spit"):
        put(folder, "Campfire")
        fire()
        dusk()
        ground()
        if what == "spit":
            put(folder, "Spit")
        else:
            put(folder, "PotRack")
            food((0, 0, RIM - 0.07), 0.82)
            put(folder, "Ladle", pose=dip)
        if what == "camp":
            put(folder, "TrophyPost", (3.4, 1.4, 0), 18)
            put(folder, "Pelt", (3.4, 1.4, 0), 18)
            put(folder, "TrophyPost", (-5.4, 1.6, 0), -24)
            put(folder, "Heart", (-5.4, 1.6, 0), -24)
            put(folder, "Banner", (-2.6, 3.4, 0), -8)
            put(folder, "BannerCloth", (-2.6, 3.4, 0), -8, tint=(0.3, 0.1, 0.07))
            put(folder, "Bowl", (-1.9, -1.75, 0.29), 30)
            camera((0.2, -15.5, 3.3), (-0.5, 0, 4.0), 38)
        else:
            camera((-3.9, -6.2, 4.5), (-0.15, -0.35, 1.45), 39)
            ratio = 0.8
            if what == "cook":
                put(folder, "Bowl", (-1.9, -1.75, 0.29), 30)
                food((-1.9, -1.75, 0.4), 0.36)
        scene.view_settings.exposure = 0.9
    else:
        put(folder, what, (0, 0, 0), 24)
        o = [o for o in scene.objects if o.type == "MESH"]
        corner = np.array([o_.matrix_world @ Vector(c) for o_ in o for c in o_.bound_box])
        mid, size = (corner.min(0) + corner.max(0)) / 2, corner.max(0) - corner.min(0)
        ratio = float(np.clip(size[2] / size[0], 0.6, 1.7))
        T.stage(mid[0], mid[2], max(size[2] * 1.15, size[0] * 1.15 * ratio), width, int(width * ratio), 0.3)
        scene.view_settings.exposure = 0.5
    scene.render.engine, scene.cycles.samples, scene.cycles.use_denoising = "CYCLES", 48, True
    scene.render.resolution_x, scene.render.resolution_y = width, int(width * ratio)
    scene.render.film_transparent = True
    scene.view_settings.view_transform, scene.view_settings.look = "AgX", "AgX - Medium High Contrast"
    path = out.with_suffix(".png")
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    evening(path) if what in ("camp", "cook", "spit") else T.mist(path)


def evening(path: Path) -> None:
    """Behind the camp: the last light, and a wood that fades into the mist."""
    from PIL import Image
    from scipy.ndimage import gaussian_filter
    a = np.asarray(Image.open(path).convert("RGBA")).astype(float)
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w] / np.array([h, w])[:, None, None]
    back = np.array([92, 98, 104]) + np.exp(-(((x - 0.62) / 0.5) ** 2 + ((y - 0.62) / 0.35) ** 2))[..., None] * np.array([84, 62, 36]) - (0.6 - np.clip(y, 0, 0.6))[..., None] * 50
    rng = np.random.default_rng(4)
    for depth, tone in enumerate((0.93, 0.84, 0.7)):  # three rows of spruces, each a little clearer
        shade = np.zeros((h, w))
        cx = -0.02
        while cx < 1.02:
            tall, wide = rng.uniform(0.2, 0.5) * (0.72 + 0.2 * depth), rng.uniform(0.03, 0.055) * (0.8 + 0.25 * depth)
            foot, lean = 0.74, rng.uniform(-0.03, 0.03)
            v = np.clip((y - (foot - tall)) / tall, 0, 1)
            rough = np.interp(v * 60, np.arange(64), rng.uniform(0.35, 1.1, 64)) * (1 + 0.35 * np.sin(v * 90 + np.sign(x - cx) * 2))
            shade = np.maximum(shade, (np.abs(x - cx - lean * (1 - v)) < wide * v ** 0.8 * rough + 0.0012) & (y > foot - tall))
            cx += rng.uniform(0.03, 0.11) * (1.1 - 0.15 * depth)
        shade = gaussian_filter(shade.astype(float), h / (170 + 50 * depth))[..., None]
        back = back * (1 - shade * (1 - tone))
        back = back + np.exp(-((y - 0.7) / 0.16) ** 2)[..., None] * np.array([26, 24, 21])  # mist lies at the foot of each row
    alpha = a[..., 3:] / 255
    Image.fromarray(np.clip(a[..., :3] * alpha + back * (1 - alpha), 0, 255).astype(np.uint8)).save(path.with_suffix(".jpg"), quality=93)
    path.unlink()


if __name__ == "__main__":
    main()
