"""Checks the hair under open helms against the real helms: where does a style stand out through the metal?

Usage: python check_caps.py helms <roblox/models/items of a checkout with the ladies' sets> <helm-dir> [Set ...]   (once, ~30 s)
       python check_caps.py <helm-dir> [Style ...]
Prints one line per style that pokes out: helm, points, studs. A few points on hanging side ornaments are fine (hair lies
over them); anything on the brow or the crown is not. Helms that show all the hair (armour_lady_helms.HAIR) are measured against the
whole style, the others against the trimmed one. First it names the places where a trimming helm leaves bare scalp. render.py draws a saved helm with HAIR_HELM=<helm-dir>/<Set>.npz.
Dependencies: bpy, numpy, caps.py, styles.py; for "helms" also plate.py and the ladies' modules.
"""
from __future__ import annotations

import collections
import importlib
import sys
from multiprocessing import Pool
from pathlib import Path

import bpy  # noqa: F401  (brings mathutils)
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import caps  # noqa: E402
import styles  # noqa: E402

LADIES = ("CopperLady", "IronLady", "ColdIronLady", "MithralLady", "AdamantineLady", "SilverLady", "GoldLady", "PlatinumLady", "ObsidianLady", "SteelLady", "CrimsonSteelLady", "WayfarerLady", "WardenLady", "VanguardLady", "WarlordLady")
SOURCES = ("armour_lady_helms", "armour_ladies_road", "armour_ladies_hunt", "armour_ladies_legend", "armour_ladies_realms", "armour_ladies_cuts", "armour_ladies_crowns")
DEEP = ("Adamantine", "Silver", "Copper", "Warden", "Warlord", "Hare", "Boar", "Bear", "Thane", "Leviathan", "Aesir", "Gladiator")  # as ArmorVisuals OPEN_CAP must say it
WHOLE = ("Mithral", "CrimsonSteel", "Gold")
FROM = {"all": -.1, "cap": -.1, "deep": -.47}  # lower than this hair hangs free
SLACK = .005  # studs that do not show
_helms: dict = {}  # name: (tree, "all" | "cap" | "deep")


def save_helm(job: tuple):
    items, out, name = job
    sys.path.insert(0, items)
    import plate
    source = next(m for m in map(importlib.import_module, SOURCES) if name + "Helm" in m.ITEMS)
    mesh = plate.finish(name + "Helm", source.ITEMS[name + "Helm"]()).data
    tris = [(p.vertices[0], p.vertices[i], p.vertices[i + 1]) for p in mesh.polygons for i in range(1, len(p.vertices) - 1)]
    np.savez(Path(out) / f"{name}.npz", v=np.array([tuple(v.co) for v in mesh.vertices]), f=np.array(tris), mode="deep" if name.removesuffix("Lady") in DEEP else "all" if name.removesuffix("Lady") in WHOLE else "cap")


def load(folder: str):
    for file in sorted(Path(folder).glob("*.npz")):
        d = np.load(file)
        _helms[file.stem] = BVHTree.FromPolygons(d["v"].tolist(), d["f"].tolist()), str(d["mode"])


def bare(tree: BVHTree) -> list[int]:
    """Directions (degrees, 0 = face, + = her left) in which scalp above the cut lies open."""
    out = []
    for deg in range(-180, 180, 5):
        a = np.radians(deg)
        way = Vector((np.sin(a), -np.cos(a), 0))
        if abs(deg) > 55 and any(tree.ray_cast(way * 3 + Vector((0, 0, z)), -way, 2.45)[0] is None for z in (caps.CUT + .01, .4, .5)):
            out.append(deg)
    return out


def over(v: np.ndarray, tree: BVHTree, low: float) -> list[float]:
    """How far each point that stands out through the helm stands out."""
    out = []
    v = v[(v[:, 2] > low) & (np.hypot(v[:, 0], v[:, 1]) > .1)]
    for p in v:
        r = float(np.hypot(p[0], p[1]))
        way = Vector((p[0] / r, p[1] / r, 0))
        hit = tree.ray_cast(way * 3 + Vector((0, 0, p[2])), -way)
        if hit[0] is not None and 3 - hit[3] > .45 and r - (3 - hit[3]) > SLACK:
            out.append(r - (3 - hit[3]))
    for p in v[v[:, 2] > caps.CUT]:  # through the crown
        hit = tree.ray_cast(Vector((p[0], p[1], 3)), Vector((0, 0, -1)))
        if hit[0] is not None and p[2] - hit[0].z > SLACK and hit[0].z > caps.CUT:
            out.append(p[2] - hit[0].z)
    return out


def trimmed(style: str, deep: bool = False) -> tuple:
    hair = styles.build(style)
    cap = caps.capped(hair)
    if cap.mode == "as":
        return cap.mode, trimmed(cap.other, deep)[1]
    whole = [np.array(p, float) for p in hair.v.values() if len(p)]
    shown = [caps.deep_cap(cap) if deep else cap.v] if cap.v is not None else []
    return cap.mode, shown + (whole if cap.mode == "all" else [np.array(hair.v[c], float) for c in cap.keep if len(hair.v[c])])


def pokes(style: str) -> tuple:
    mode, shown = trimmed(style)
    other = caps.DEEP.get(style, style)
    by_mode = {"all": [np.array(p, float) for p in styles.build(style).v.values() if len(p)], "cap": shown,
               "deep": trimmed(other, True)[1] if other else []}
    out = {}
    for name, (tree, worn) in _helms.items():
        parts = by_mode[worn]
        found = over(np.concatenate(parts), tree, FROM[worn]) if parts else []
        if found:
            out[name] = f"{len(found)} points, {max(found):.2f}"
    return style, mode, out


def main():
    if sys.argv[1] == "helms":
        Path(sys.argv[3]).mkdir(parents=True, exist_ok=True)
        with Pool(4) as pool:
            pool.map(save_helm, [(sys.argv[2], sys.argv[3], n) for n in sys.argv[4:] or LADIES])
        return
    load(sys.argv[1])
    for name, (tree, worn) in _helms.items():
        if worn != "all" and bare(tree):
            print("bare scalp", name, bare(tree))
    with Pool(4, load, (sys.argv[1],)) as pool:
        rows = pool.map(pokes, sys.argv[2:] or list(styles.STYLES), chunksize=4)
    print(dict(collections.Counter(mode for _, mode, _ in rows)))
    for style, mode, out in rows:
        if out:
            print(style, mode, out)


if __name__ == "__main__":
    main()
