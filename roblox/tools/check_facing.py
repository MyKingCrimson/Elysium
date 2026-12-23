"""Finds armour sheets that look into the body: Roblox draws front faces only, so they would be invisible in the game.

Purpose: a check before packing; Blender renders both sides, so a picture never shows this fault.
Dependencies: the armour modules in models/items (their ITEMS) and plate.py. Not run by the game.
Usage: python roblox/tools/check_facing.py module [module ...]   (prints every suspect; exit code 1 when there are any)
"""
from __future__ import annotations

import importlib
import re
import sys
from pathlib import Path

import numpy as np

MODELS = Path(__file__).resolve().parents[1] / "models"
sys.path[:0] = [str(MODELS / "items"), str(MODELS / "cloth")]
import plate as K  # noqa: E402

TWINS = ("Halo", "GreatMoon")  # drawn as a front and a back sheet: one of the two rightly looks forward


def facing(surf) -> float:
    """1 = every bit of the sheet looks away from what it lies on, -1 = every bit looks into it."""
    u, v = np.meshgrid(surf.us, surf.vs, indexing="ij")
    p = surf.at(u, v)
    a, b, c, d = p[:-1, :-1], p[1:, :-1], p[1:, 1:], p[:-1, 1:]
    normal = 0.5 * np.cross(c - a, d - b) * (-1 if surf.flip else 1)
    middle = (a + b + c + d) / 4
    low, high = p.reshape(-1, 3).min(0), p.reshape(-1, 3).max(0)
    centre = (low + high) / 2
    if surf.closed and np.hypot(*centre[:2]) > 0.25:  # a ring round something of its own (a strap round a bedroll, a bead)
        seat = centre
    elif np.hypot(*centre[:2]) > 0.45 and max(high - low) < 0.7:  # a small fitting on the outside
        seat = centre * (0.35, 0.35, 1)
    else:
        seat = centre * (0, 0, 1) if high[2] - low[2] > 0.3 else np.zeros(3)
    side = ((middle - seat) * normal).sum(-1)
    return float(side.sum() / (np.abs(side).sum() + 1e-9))


def main(modules: list[str]) -> int:
    found: dict[tuple[str, str], list[tuple[float, str]]] = {}
    for module in modules:
        for item, build in importlib.import_module(module).ITEMS.items():
            for surf in K._list([build()]):
                name = re.sub(r"[-\d]+$", "", surf.name)
                if not surf.back and name not in TWINS and (score := facing(surf)) < -0.05:
                    found.setdefault((module, name), []).append((score, item))
    for (module, name), hits in sorted(found.items()):
        print(f"{module} {name}: {len(hits)} x, {np.mean([s for s, _ in hits]):.2f}, e.g. {hits[0][1]}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
