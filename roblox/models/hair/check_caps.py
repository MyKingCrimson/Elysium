"""Checks the hair under open helms against the real helms: where does a style stand out through the metal?

Usage: python check_caps.py helms <roblox/models/items of a checkout with the ladies' sets> <helm-dir>   (once, ~10 s)
       python check_caps.py <helm-dir> [Style ...]
Prints one line per style that pokes out: helm, points, studs. A few points on hanging side ornaments are fine (hair lies
over them); anything on the brow or the crown is not. render.py draws a saved helm with HAIR_HELM=<helm-dir>/<Set>.npz.
Dependencies: bpy, numpy, caps.py, styles.py; for "helms" also plate.py and the ladies' modules.
"""
from __future__ import annotations

import collections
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

LADIES = ("CopperLady", "IronLady", "ColdIronLady", "MithralLady", "AdamantineLady", "SilverLady", "GoldLady", "PlatinumLady", "ObsidianLady")
FROM = -.1  # lower than this hair hangs free
SLACK = .005  # studs that do not show
_helms: dict = {}


def save_helm(job: tuple):
    items, out, name = job
    sys.path.insert(0, items)
    import armour_adamant
    import armour_ladies_raised
    import armour_mithral
    import plate
    build = next(m.BUILDERS[name] for m in (armour_adamant, armour_mithral, armour_ladies_raised) if name in m.BUILDERS)["Helm"]
    mesh = plate.finish(name + "Helm", build()).data
    tris = [(p.vertices[0], p.vertices[i], p.vertices[i + 1]) for p in mesh.polygons for i in range(1, len(p.vertices) - 1)]
    np.savez(Path(out) / f"{name}.npz", v=np.array([tuple(v.co) for v in mesh.vertices]), f=np.array(tris))


def load(folder: str):
    for file in sorted(Path(folder).glob("*.npz")):
        d = np.load(file)
        _helms[file.stem] = BVHTree.FromPolygons(d["v"].tolist(), d["f"].tolist())


def pokes(style: str) -> tuple:
    hair = styles.build(style)
    cap = caps.capped(hair)
    if cap.mode == "as":
        return style, cap.mode, pokes(cap.other)[2]
    shown = [cap.v] if cap.v is not None else []
    shown += [np.array(hair.v[c], float) for c in (hair.v if cap.mode == "all" else cap.keep) if len(hair.v[c])]
    if not shown:
        return style, cap.mode, {}
    v = np.concatenate(shown)
    v = v[(v[:, 2] > FROM) & (np.hypot(v[:, 0], v[:, 1]) > .1)]
    out = {}
    for name, tree in _helms.items():
        over = []
        for p in v:
            r = float(np.hypot(p[0], p[1]))
            way = Vector((p[0] / r, p[1] / r, 0))
            hit = tree.ray_cast(way * 3 + Vector((0, 0, p[2])), -way)
            if hit[0] is not None and 3 - hit[3] > .45 and r - (3 - hit[3]) > SLACK:
                over.append(r - (3 - hit[3]))
        for p in v[v[:, 2] > caps.CUT]:  # through the crown
            hit = tree.ray_cast(Vector((p[0], p[1], 3)), Vector((0, 0, -1)))
            if hit[0] is not None and p[2] - hit[0].z > SLACK and hit[0].z > caps.CUT:
                over.append(p[2] - hit[0].z)
        if over:
            out[name] = f"{len(over)} points, {max(over):.2f}"
    return style, cap.mode, out


def main():
    if sys.argv[1] == "helms":
        Path(sys.argv[3]).mkdir(parents=True, exist_ok=True)
        with Pool(4) as pool:
            pool.map(save_helm, [(sys.argv[2], sys.argv[3], n) for n in LADIES])
        return
    with Pool(4, load, (sys.argv[1],)) as pool:
        rows = pool.map(pokes, sys.argv[2:] or list(styles.STYLES), chunksize=4)
    print(dict(collections.Counter(mode for _, mode, _ in rows)))
    for style, mode, out in rows:
        if out:
            print(style, mode, out)


if __name__ == "__main__":
    main()
