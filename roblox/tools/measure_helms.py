"""How far a helmet stands off the head, in studs: python3 tools/measure_helms.py <module>[:Set,Set] ...

Counts the shells only: surfaces that close round more than half of the head. Crests, brims, horns and loose fur are left out.
Rule (Dec 23): closed helms at most 1.45 studs wide and deep, 0.15 above the skull; the bare head is 1.2 studs in every direction.
"""
import importlib
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "models" / "items"))
import plate as K  # noqa: E402

HALF = 0.60
WORN = 1.25 / 1.2  # ItemModels.Clearance.Head on either side


def shells(parts):
    for s in K._list(parts):
        u, v = np.meshgrid(np.linspace(0, 1, 73), np.linspace(0, 1, 25), indexing="ij")
        with np.errstate(all="ignore"):
            p = np.nan_to_num(np.asarray(s.at(u, v), float)) * WORN
        belt = np.abs(p[..., 2]) < 0.35  # brow to cheek
        if belt.sum() < 40:
            continue
        ring = np.degrees(np.arctan2(p[..., 0], -p[..., 1]))[belt]
        if len(np.unique(np.round(ring / 10))) >= 18:
            yield s.name, p, belt


for spec in sys.argv[1:]:
    module, _, only = spec.partition(":")
    items = importlib.import_module(module).ITEMS
    for item in items:
        if not item.endswith("Helm") or (only and item[:-4] not in only.split(",")):
            continue
        found = list(shells(items[item]()))
        if not found:
            print(f"{item:26s} no closed shell")
            continue
        wide = max(((2 * np.abs(p[..., 0][b]).max(), n) for n, p, b in found))
        front = max((-p[..., 1][b]).max() for _, p, b in found) - HALF
        back = max((p[..., 1][b]).max() for _, p, b in found) - HALF
        top = max(p[..., 2].max() for _, p, _ in found) - HALF
        print(f"{item:26s} wide {wide[0]:.2f} ({wide[0] / 1.2:.2f}x, {wide[1]})  front +{front:.2f}  back +{back:.2f}  top +{top:.2f}")
