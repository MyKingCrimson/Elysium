"""Finds dark openings between locks: looks at a style from eight sides and from above and measures narrow, deep slits.

Usage: python check_gaps.py [--save <dir>] [Style ...]   exits 1 when a style is over its limit.
A pixel is an opening when it lies more than DEEP studs behind the hair on both sides of it within WIDE studs.
The notches between the points of a hem and the space beside the cheeks open onto the face or the air and do not count.
--save writes the depth pictures with the openings in red. A loose tail (Swing) may stand off the head and is left out. Dependencies: bpy (mathutils), kit.py, styles.py.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy  # noqa: F401  (brings mathutils)
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import kit  # noqa: E402
import styles  # noqa: E402

STEP = .0125  # studs per pixel
WIDE, DEEP = .11, .075  # studs
LIMIT = .09  # square studs of openings allowed in any one view: the notches of a layered cut stay under it
LOOSE = {"Braids", "Curls", "Locs", "WarBraids"}  # groups and styles of separate strands: dark hair shows between them, so they get more room
LOOSE_LIMIT = .27
FAR = 9.0
VIEWS = [(a, 8) for a in range(0, 360, 45)] + [(0, 80)]


def head():
    verts, faces = [], []
    for r in range(25):
        verts += [tuple(kit.on(s * 7.5, 180 * r / 24)) for s in range(48)]
    for r in range(24):
        for s in range(48):
            a, b = r * 48 + s, r * 48 + (s + 1) % 48
            faces.append((a, a + 48, b + 48, b))
    return verts, faces


def depth(tree, skin: int, az: float, up: float, lo: float, hi: float) -> tuple[np.ndarray, np.ndarray]:
    """Distance to the first surface for every pixel of a flat view on the head from azimuth az, up degrees above level,
    and which pixels show hair (the first `skin` faces are the head)."""
    a, e = math.radians(az), math.radians(up)
    look = -Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    right = Vector((math.cos(a), math.sin(a), 0))
    upward = right.cross(look)
    xs = np.arange(-1.05, 1.05, STEP)
    zs = np.arange(hi, lo, -STEP)
    out = np.full((len(zs), len(xs)), FAR, np.float32)
    hair = np.zeros(out.shape, bool)
    for i, z in enumerate(zs):
        base = upward * float(z) - look * 4
        for j, x in enumerate(xs):
            hit = tree.ray_cast(base + right * float(x), look, FAR)
            if hit[3] is not None:
                out[i, j] = hit[3]
                hair[i, j] = hit[2] >= skin
    return out, hair


def openings(d: np.ndarray, hair: np.ndarray) -> np.ndarray:
    size = 2 * round(WIDE / STEP / 2) + 1
    im = Image.fromarray(np.clip((FAR - d) / FAR * 65535, 0, 65535).astype(np.int32), "I")
    near = np.array(im.filter(ImageFilter.MaxFilter(size)).filter(ImageFilter.MinFilter(size)), float)
    bad = near / 65535 * FAR - (FAR - d) > DEEP
    bad[-size:] = False  # the cut at the shoulders
    outside = ~hair & ~bad  # flood in from the open face and air through whatever is not hair
    for _ in range(40):
        grown = np.array(Image.fromarray(outside).convert("L").filter(ImageFilter.MaxFilter(3))) > 0
        grown &= ~hair
        if (grown == outside).all():
            break
        outside = grown
    return bad & ~outside


def check(name: str, save: Path | None = None) -> list[float]:
    hair = styles.build(name)
    hv, hf = head()
    verts, faces = list(hv), list(hf)
    for c in ("Hair", "Stubble"):
        faces += [tuple(i + len(verts) for i in f) for f in hair.f[c]]
        verts += [tuple(p) for p in hair.v[c]]
    tree = BVHTree.FromPolygons(verts, faces)
    areas, tiles = [], []
    for az, up in VIEWS:
        d, on_hair = depth(tree, len(hf), az, up, -.62 if up < 45 else -1.05, 1.05)  # above the shoulders, where a slit shows skin or scalp
        bad = openings(d, on_hair)
        areas.append(float(bad.sum()) * STEP ** 2)
        if save:
            g = np.clip((5.0 - d) / 2 * 255, 0, 255).astype(np.uint8)
            rgb = np.stack([g] * 3, 2)
            rgb[bad] = (255, 30, 30)
            t = Image.new("RGB", (168, 168))
            t.paste(Image.fromarray(rgb), (0, 0))
            tiles.append(t)
    if save:
        sheet = Image.new("RGB", (168 * len(tiles), 168))
        for i, t in enumerate(tiles):
            sheet.paste(t, (168 * i, 0))
        sheet.save(save / f"gaps_{name}.png")
    return areas


if __name__ == "__main__":
    args = sys.argv[1:]
    out = None
    if args and args[0] == "--save":
        out = Path(args[1])
        out.mkdir(parents=True, exist_ok=True)
        args = args[2:]
    failed = 0
    for n in args or list(styles.STYLES):
        a = check(n, out)
        ok = max(a) <= (LOOSE_LIMIT if LOOSE & {n, styles.STYLES[n]["group"]} else LIMIT)
        failed += not ok
        print(f"{'ok  ' if ok else 'GAPS'} {n:16} worst {max(a):.3f}  " + " ".join(f"{x:.3f}" for x in a), flush=True)
    sys.exit(1 if failed else 0)
