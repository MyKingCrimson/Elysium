"""Clipping check: does a worn piece cut into a body part it is not strapped to?

Purpose: every armour piece is modelled around one unit body part and sized
to it in the game. Placed on a standing R15 Human (mannequin.BODY), any vertex
that lies inside ANOTHER part's box shows as armour through the body; a vertex
deep inside its OWN part is armour the body hides. Both are counted per piece.
Dependencies: bpy, forge.py, mannequin.py, the armour modules.
Usage: python fit_check.py [module ...]   (default: armour_forged armour_hide)
Prints one line per piece with a problem and exits 1 if any piece fails.
"""
from __future__ import annotations

import importlib
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import forge  # noqa: E402
from fitting import IGNORE  # noqa: E402
from mannequin import BODY, SIDED  # noqa: E402

MARGIN = 0.03  # studs: a vertex this far inside another part's surface counts as clipping
OWN_DEPTH = 0.12  # studs: deeper than this inside its own part, the body pokes through the armour
ALLOWED = 0.01  # share of a piece's vertices that may clip into a neighbour (seams, strap ends)
OWN_ALLOWED = 0.15  # share that may sink into its own part (inner rims hidden by the body)


def boxes():
    out = []
    for part, (size, (px, pz)) in BODY.items():
        for side in ((-1, 1) if part in SIDED else (1,)):
            out.append((part, side, (px * side, 0.0, pz), size))
    return out


def inside(p, centre, size, margin):
    return all(abs(p[i] - centre[i]) < size[i] / 2 - margin for i in range(3))


def check(name: str, builder, part: str, workshop=None) -> tuple[int, dict[str, int], int]:
    forge.reset()
    size, (px, pz) = BODY[part]
    objs = builder()
    if workshop is not None:  # plate.py pieces: one mesh, modelled in studs instead of unit space
        objs, scale = [workshop.finish(name, objs)], (1, 1, 1)
    else:
        scale = size
    verts = []
    for obj in objs:
        bpy.context.view_layer.update()
        m = obj.matrix_world
        for v in obj.data.vertices:
            w = m @ v.co
            verts.append((w.x * scale[0] + px, w.y * scale[1], w.z * scale[2] + pz))  # the right-hand copy (+X)
    hits: dict[str, int] = {}
    own = 0
    for p in verts:
        for other, side, centre, osize in boxes():
            if other == part and (side == 1 or other not in SIDED):
                if inside(p, centre, osize, OWN_DEPTH):
                    own += 1
                continue
            if (part, other) in IGNORE:
                continue
            if inside(p, centre, osize, MARGIN):
                key = other + ("" if other not in SIDED else ("R" if side == 1 else "L"))
                hits[key] = hits.get(key, 0) + 1
    return len(verts), hits, own


def main() -> int:
    names = sys.argv[1:] or ["armour_forged", "armour_hide"]
    failed = 0
    for module_name in names:
        module = importlib.import_module(module_name)
        workshop = getattr(module, "WORKSHOP", None)
        for name, builder in module.ITEMS.items():
            part = module.UNIT_OF[name]
            total, hits, own = check(name, builder, part, workshop)
            bad = sum(hits.values())
            worst = ", ".join(f"{k} {v}" for k, v in sorted(hits.items(), key=lambda kv: -kv[1]))
            if bad > total * ALLOWED or own > total * OWN_ALLOWED:
                failed += 1
                print(f"FAIL {name:24s} {total:6d} verts  into others {bad:5d} ({worst})  inside own {own}")
    print(f"{failed} pieces fail")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
