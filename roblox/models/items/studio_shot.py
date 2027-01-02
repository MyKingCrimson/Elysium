"""Pictures of finished weapons in the game's mist light.

Purpose: judge a weapon as in the game: whole, head and grip close by, beside a body for size. Reads only the game files (fbx + maps).
Dependencies: bpy. Usage: python3 studio_shot.py <built> <out dir> <Name> <whole|head|grip|hand> [width]
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
import forge  # noqa: E402

# per weapon: z range, and the close views' centre (x, z) and height in studs
# the hafted ones are wide or long: their head view centres on the head
SPAN = {
    "Bellbreaker": ((-1.85, 5.6), (0.18, 4.3, 2.9), (0.0, -0.2, 2.9)), "Ribcleaver": ((-1.5, 5.75), (0.1, 3.7, 2.9), (0.0, 0.25, 3.2)),
    "Longsword": ((-1.45, 4.4), (0, 2.9, 2.2), (0, -0.05, 2.75)), "Drakespine": ((-1.75, 5.15), (-0.25, 3.3, 3.0), (0, 0.1, 3.3)),
    "GraveScythe": ((-2.6, 5.35), (1.2, 4.2, 3.4), (0, 0.3, 3.4)), "Doubletide": ((-4.5, 4.5), (0.1, 2.9, 3.2), (0, 0, 2.9)),
    "Battleaxe": ((-2.15, 3.55), (0.12, 2.4, 2.7), (0, -0.9, 2.8)), "Gatekey": ((-3.3, 5.85), (0.05, 4.6, 2.7), (0, -2.1, 2.5)),
    "Rapier": ((-1.0, 4.15), (0, 2.9, 2.2), (-0.1, 0.12, 2.15)), "Sabre": ((-0.8, 3.55), (-0.3, 2.5, 2.0), (0.04, 0.1, 1.9)),
    "Katana": ((-0.9, 3.7), (-0.2, 2.8, 1.9), (-0.02, 0.0, 1.85)), "Greatsword": ((-1.75, 5.25), (0, 3.6, 3.0), (0, 0.12, 3.5)),
}


def area(at, target, size, power, colour):
    light = bpy.data.objects.new("Light", bpy.data.lights.new("Light", "AREA"))
    light.data.shape, light.data.size, light.data.size_y = "RECTANGLE", *size
    light.data.energy, light.data.color = power, colour
    light.location = at
    light.rotation_euler = (Vector(target) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(light)


def stage(x: float, z: float, tall: float, width: int, height: int, rise: float, spread: float = 1.0, turn: float = 0.0) -> None:
    """Camera, mist light and sky round a point; tall = studs from top to bottom of the picture."""
    scene = bpy.context.scene
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.lens, cam.data.sensor_fit, cam.data.sensor_height = 85, "VERTICAL", 24
    far = tall * 85 / 24
    side = math.radians(turn)
    cam.location = (x + far * math.sin(side) * math.cos(rise), -far * math.cos(rise) * math.cos(side), z + far * math.sin(rise))
    cam.rotation_euler = (math.pi / 2 - rise, 0, side)
    scene.collection.objects.link(cam)
    scene.camera = cam
    s = tall * spread
    area((x - 1.0 * s, -0.9 * s, z + 0.9 * s), (x, 0, z), (0.5 * s, 1.1 * s), 62 * s * s, (1, 0.9, 0.76))  # low sun through mist
    area((x + 1.1 * s, 0.7 * s, z + 0.5 * s), (x, 0, z), (0.3 * s, 1.3 * s), 80 * s * s, (0.72, 0.84, 1))  # cold rim from behind
    area((x + 0.9 * s, -1.2 * s, z - 0.3 * s), (x, 0, z), (1.2 * s, 1.2 * s), 9 * s * s, (0.66, 0.74, 0.84))
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    nt = world.node_tree
    ramp, sep, geo = nt.nodes.new("ShaderNodeValToRGB"), nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeTexCoord")
    add = nt.nodes.new("ShaderNodeMapRange")
    add.inputs["From Min"].default_value = -1
    nt.links.new(geo.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], add.inputs["Value"])
    nt.links.new(add.outputs[0], ramp.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.3, (0.05, 0.047, 0.04, 1)
    e[1].position, e[1].color = 1, (0.34, 0.4, 0.47, 1)
    mid = ramp.color_ramp.elements.new(0.53)
    mid.color = (0.62, 0.58, 0.5, 1)
    nt.links.new(ramp.outputs[0], nt.nodes["Background"].inputs["Color"])
    nt.nodes["Background"].inputs["Strength"].default_value = 0.55
    scene.world = world
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising = 40, True
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.film_transparent = True
    scene.view_settings.view_transform, scene.view_settings.look = "AgX", "AgX - Medium High Contrast"


def main() -> None:
    folder, out, name, view = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4]
    width = int(sys.argv[5]) if len(sys.argv) > 5 else 900
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(folder / f"{name}.fbx"))
    parts = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    forge.baked_material(parts, {m: folder / f"{name}_{m}.png" for m in ("Color", "Normal", "Roughness", "Metalness")}, None)
    (low, high), head, grip = SPAN[name]
    pivot = bpy.data.objects.new("Pivot", None)
    bpy.context.scene.collection.objects.link(pivot)
    for o in parts:
        o.parent = pivot
    pivot.rotation_euler = (0, 0, math.radians({"whole": 28, "head": 33, "grip": 26, "edge": -78}[view]))
    x, z, tall = {"whole": (0.1 if name != "GraveScythe" else 1.0, (low + high) / 2, (high - low) * 1.06), "edge": (0.0, (low + high) / 2, (high - low) * 1.06), "head": head, "grip": grip}[view]
    ratio = {"whole": 2.3 if name != "GraveScythe" else 1.7, "edge": 4.2, "head": 1.15, "grip": 1.15}[view]
    stage(x, z, tall, width, int(width * ratio), 0.0 if view in ("whole", "edge") else 0.16)
    bpy.context.scene.view_settings.exposure = 0.45
    path = out / f"{name}-{view}.png"
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    mist(path)


def mist(path: Path) -> None:
    """Lays the picture over a bank of pale mist that swallows a far treeline."""
    import numpy as np
    from PIL import Image
    from scipy.ndimage import gaussian_filter
    a = np.asarray(Image.open(path).convert("RGBA")).astype(float)
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w] / np.array([h, w])[:, None, None]
    rng = np.random.default_rng(3)
    cloud = gaussian_filter(rng.normal(0, 1, (h, w)), (h / 22, w / 5))
    cloud /= np.abs(cloud).max()
    glow = np.exp(-(((x - 0.2) / 0.55) ** 2 + ((y - 0.3) / 0.4) ** 2))
    back = np.array([74, 76, 76])[None, None] + glow[..., None] * np.array([62, 54, 42]) + cloud[..., None] * 9 - (np.clip(y - 0.55, 0, 1) * 62)[..., None]
    alpha = a[..., 3:] / 255
    Image.fromarray(np.clip(a[..., :3] * alpha + back * (1 - alpha), 0, 255).astype(np.uint8)).save(path.with_suffix(".jpg"), quality=93)
    path.unlink()


if __name__ == "__main__":
    main()
