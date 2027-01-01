"""Checks the finished skirts: does a leg or a boot come through the cloth at any step the game lets a skirt's wearer take?

Purpose: worn skirts are stiff, so Locomotion.skirt holds the steps short. This lays each built skirt on the game's own R15 body, as
NpcService.hem shortens it, and walks legs and boots through every limit.
Dependencies: bpy, numpy; drape_cuts.py for the body's measures; the built <Piece>.fbx files. LIMIT follows Locomotion.Skirt.
Usage: python tools/check_walking_skirts.py <built-dir> [Piece ...]     every skirt of NpcOutfits.lua without names. Exit code 1 when something shows.
"""
from __future__ import annotations

import itertools
import re
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "models" / "items"))
import drape_cuts as D  # noqa: E402

LIMIT = {"hip": (4.5, 2, 1.5), "knee": 2, "ankle": 8, "twist": 2}  # degrees, Locomotion.Skirt
FOOT = np.array([1.06, 1.06, 0.365])  # what the unit boot is stretched to
FOOT_Z = -2.05
SEEN = 0.02  # studs a leg has to stand out before anybody sees it
HEM_AIR = 0.12 * 0.46


def load(path: Path) -> list[tuple[np.ndarray, list]]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(path))
    out = []
    for obj in [o for o in bpy.data.objects if o.type == "MESH"]:
        co = np.empty(len(obj.data.vertices) * 3, np.float32)
        obj.data.vertices.foreach_get("co", co)
        out.append((D.move(co.reshape(-1, 3), np.array(obj.matrix_world)), [tuple(p.vertices) for p in obj.data.polygons]))
    return out


def turned(degrees: float) -> np.ndarray:
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def leg() -> np.ndarray:
    ring = [(x, y) for x in np.linspace(-0.5, 0.5, 7) for y in np.linspace(-0.5, 0.5, 7) if max(abs(x), abs(y)) == 0.5]
    return np.array([(x, y, z) for z in np.linspace(-0.5, D.ANKLE, 14) for x, y in ring])


def check(name: str, built: Path, boot: np.ndarray) -> tuple[float, str]:
    cloth = []
    for points, faces in load(built / f"{name}.fbx"):
        cloth.append((points * D.TORSO, faces))
    top, low = max(p[:, 2].max() for p, _ in cloth), min(p[:, 2].min() for p, _ in cloth)
    share = min((top - low) * D.KIT, top - D.GROUND - HEM_AIR) / (top - low)
    points, faces = [], []
    for p, f in cloth:
        start = sum(len(q) for q in points)
        q = p.copy()
        q[:, 2] = top - (top - p[:, 2]) * share
        points.append(q)
        faces += [tuple(i + start for i in poly) for poly in f]
    tree = BVHTree.FromPolygons([Vector(v) for v in np.concatenate(points)], faces)
    hem = top - (top - low) * share
    worst, where = 0.0, ""
    hp, hy, hr = LIMIT["hip"]
    for what, body in (("leg", leg()), ("boot", boot)):
        for pitch, yaw, roll, knee, ankle, twist, side in itertools.product((-hp, 0, hp), (-hy, hy), (-hr, hr), (0, LIMIT["knee"]), (-LIMIT["ankle"], LIMIT["ankle"]), (-LIMIT["twist"], LIMIT["twist"]), (1, -1)):
            if what == "leg" and ankle > 0:
                continue
            x = side * D.HIP[0]
            p = body.copy()
            if what == "boot":
                p = D.move(p, D.about((0, 0, D.ANKLE), D.pitch(ankle)))
            p = D.move(p, D.about((0, 0, D.KNEE), D.pitch(-knee))) + (x, 0, 0)
            p = D.move(p, D.about((x, 0, D.HIP[1]), turned(yaw) @ D.spread(roll) @ D.pitch(pitch))) @ turned(twist).T
            for v in p[(p[:, 2] > hem + 0.01) & (np.hypot(p[:, 0], p[:, 1]) > 0.3)]:
                out = Vector((v[0], v[1], 0)).normalized()
                at = Vector(v)
                if tree.ray_cast(at, out, 3)[0] is not None:
                    continue
                hit = tree.ray_cast(at, -out, np.hypot(v[0], v[1]))
                if hit[0] is not None and hit[3] > worst:
                    worst, where = hit[3], f"{what} at {np.round(v, 2)}, hip {pitch}/{yaw}/{roll}"
    return worst, where


def main() -> int:
    built = Path(sys.argv[1])
    every = dict.fromkeys(re.findall(r'model = "(\w+)", part = "LowerTorso", skirt = true', (ROOT / "lore/NpcOutfits.lua").read_text()))
    names = sys.argv[2:] or list(every)
    boot = np.concatenate([p for p, _ in load(built / "NpcShoe.fbx")]) * FOOT + (0, 0, FOOT_Z)
    bad = 0
    for name in names:
        if not (built / f"{name}.fbx").exists():
            print(f"{name}: no FBX")
            continue
        worst, where = check(name, built, boot)
        bad += worst > SEEN
        print(f"{name}: {'OUT ' if worst > SEEN else 'ok  '}{worst:.3f} {where}", flush=True)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
