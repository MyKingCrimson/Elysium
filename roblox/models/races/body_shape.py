"""The female torso: the standard Roblox torso drawn in at the waist, with a modest bust as one smooth shape.

Purpose: UpperTorso and LowerTorso as light meshes that fill the same boxes as the standard parts (2 x 1.6 x 1 and
2 x 0.4 x 1 studs), so size, joints, attachments, hits and armour scaling stay the same. The male body is Roblox's own.
Dependencies: numpy, scipy. Public API: torso(part, cut) -> Mesh, PARTS, CUTS, RINGS (half width, depths per height; the armour
thread's female armours are fitted to these numbers).
Space: studs above the ground of a Human, x to the viewer's right, -y front, z up.
UV: the 388 x 272 texture Roblox composes for an R15 torso out of a classic shirt and trousers, so drawn clothes fit.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

import numpy as np
from scipy.interpolate import PchipInterpolator

PARTS = {"UpperTorso": (3.1, 4.7), "LowerTorso": (2.7, 3.1)}  # heights of the parts, bottom and top
# height: half width, front depth in the middle, front depth at the edges, back depth, squareness of the outline
# Full width and square corners beside the arms and above the legs, or dark gaps show there.
RINGS = {
    4.70: (1.00, .42, .42, .46, 40),
    4.45: (1.00, .435, .41, .50, 40),
    4.28: (1.00, .47, .395, .50, 40),
    4.05: (.985, .50, .38, .48, 20),
    3.80: (.89, .425, .36, .42, 7),
    3.45: (.79, .355, .335, .38, 5.5),
    3.10: (.87, .40, .38, .44, 7),
    2.92: (.985, .465, .45, .49, 24),
    2.84: (1.00, .49, .48, .50, 40),
    2.70: (1.00, .50, .50, .50, 40),
}
# How much of the shape a body gets, (width, depth): a short, broad people would look pinched by the full waist
CUTS = {"Female": (1, 1), "FemaleBroad": (.67, .85), "FemaleStout": (.5, .8)}  # Dwarf: stout, Werewolf: broad
ROWS = {"UpperTorso": 14, "LowerTorso": 5}
ACROSS, DEEP = 10, 4  # faces across the front or back, and along a side
TEXTURE = (388, 272)
SEAM = 170  # pixel row where the upper torso ends and the lower one starts
_ZS = sorted(RINGS)
_AT = PchipInterpolator(_ZS, np.array([RINGS[z] for z in _ZS]))


@dataclass
class Mesh:
    verts: np.ndarray  # studs
    faces: list[tuple[int, ...]]
    uv: list[list[tuple[float, float]]]  # per face corner, 0..1, v up


def profile(z: float, cut: str) -> tuple[float, ...]:
    """Half width, front depth in the middle and at the edges, back depth and squareness at one height."""
    half, front, edge, back, square = _AT(z)
    wide, deep = CUTS[cut]
    return 1 - (1 - half) * wide, *(.5 - (.5 - d) * deep for d in (front, edge, back)), square


def swelling(across):
    """1 in the middle of the front, 0 at its edges; across = share of the half width."""
    s = np.clip((.92 - np.abs(across)) / .62, 0, 1)
    return s * s * (3 - 2 * s)


def sunk(part: str, cut: str, rows: int, columns: int) -> dict[str, np.ndarray]:
    """How far the surface lies inside the part's box, in shares of its depth (Front, Back) or width (Side; columns
    run from front to back). Rows run from the bottom up, columns over the whole face."""
    low, high = PARTS[part]
    out = {k: np.zeros((rows, columns)) for k in ("Front", "Back", "Side")}
    at = np.linspace(-1, 1, columns)
    for r, z in enumerate(np.linspace(low, high, rows)):
        half, front, edge, back, square = profile(z, cut)
        across = np.clip(at / half, -.97, .97)
        round_off = (1 - np.abs(across) ** square) ** (1 / square)
        out["Front"][r] = .5 - (edge + (front - edge) * swelling(across)) * round_off
        out["Back"][r] = .5 - back * round_off
        deep = np.clip(at * .5 / np.where(at < 0, edge, back), -.97, .97)
        out["Side"][r] = (1 - half * (1 - np.abs(deep) ** square) ** (1 / square)) / 2
    return {k: np.where(v < 4e-3, 0, v) for k, v in out.items()}


def ring(z: float, cut: str) -> np.ndarray:
    """The outline at one height, from the front right corner (-x, -y) round by the left side and the back."""
    half, front, edge, back, square = profile(z, cut)
    a, b = np.linspace(-1, 1, ACROSS + 1)[:-1], np.linspace(-1, 1, DEEP + 1)[:-1]
    box = np.concatenate([np.stack([a, -np.ones_like(a)], 1), np.stack([np.ones_like(b), b], 1), np.stack([-a, np.ones_like(a)], 1), np.stack([-np.ones_like(b), -b], 1)])
    p = box / (np.abs(box) ** square).sum(1, keepdims=True) ** (1 / square)
    depth = np.where(p[:, 1] < 0, edge + (front - edge) * swelling(p[:, 0]), back)
    return np.stack([p[:, 0] * half, p[:, 1] * depth, np.full(len(p), z)], 1)


def torso(part: str, cut: str = "Female") -> Mesh:
    low, high = PARTS[part]
    heights = np.linspace(high, low, ROWS[part] + 1)
    n = 2 * (ACROSS + DEEP)
    verts = np.concatenate([ring(z, cut) for z in heights])
    # fill the part's box exactly: its Size must stay the standard one
    for axis, half in ((0, 1.0), (1, .5)):
        verts[np.isclose(verts[:, axis], half, atol=4e-3), axis] = half
        verts[np.isclose(verts[:, axis], -half, atol=4e-3), axis] = -half
    top_px, bottom_px = (75, SEAM) if part == "UpperTorso" else (SEAM, 201)  # a hair inside the strip
    around = np.concatenate([2 + 128 * np.arange(ACROSS) / ACROSS, 130 + 64 * np.arange(DEEP) / DEEP, 194 + 128 * np.arange(ACROSS) / ACROSS, 322 + 64 * np.arange(DEEP + 1) / DEEP])
    w, h = TEXTURE
    at = lambda x, y: (float(x) / w, 1 - float(y) / h)
    down = lambda r: top_px + (bottom_px - top_px) * (high - heights[r]) / (high - low)
    faces, uv = [], []
    for r in range(ROWS[part]):
        for k in range(n):
            q = (k + 1) % n
            faces.append((r * n + k, (r + 1) * n + k, (r + 1) * n + q, r * n + q))
            uv.append([at(around[k], down(r)), at(around[k], down(r + 1)), at(around[k + 1], down(r + 1)), at(around[k + 1], down(r))])
    # the ends: the shoulders and the crotch have their own place in the texture, the seam at the waist repeats its edge
    for r, up in ((0, True), (ROWS[part], False)):
        base, z = r * n, heights[r]
        own = up == (part == "UpperTorso")
        middle = len(verts)
        verts = np.concatenate([verts, [[0, 0, z]]])

        def place(v, k):
            if own:
                x, y = verts[v][:2]
                return at(66 + 62 * x, 42 - 60 * y if up else 234 + 60 * y)  # a hair inside, so no bare edge shows
            return at(66 if k is None else around[k], down(r) + (-1.5 if not up else 1.5))
        for k in range(n):
            q = (k + 1) % n
            a, b = (base + k, base + q) if up else (base + q, base + k)
            ka, kb = (k, q) if up else (q, k)
            faces.append((a, b, middle))
            uv.append([place(a, ka), place(b, kb), place(middle, None)])
    return Mesh(verts, faces, uv)


def clothing_uv(corners: list[tuple[float, float]]) -> list[tuple[float, float]]:
    """The same face on the classic 585 x 559 clothing sheet, for renders outside Roblox."""
    middle = sum(u for u, _ in corners) / len(corners) * TEXTURE[0]
    across = 229 if middle < 130 else 231 if middle < 194 else 233 if middle < 322 else -157
    out = []
    for u, v in corners:
        x, y = u * TEXTURE[0], (1 - v) * TEXTURE[1]
        y += -2 if y < 74 else 2 if y > 202 else 0
        out.append(((x + across) / 585, 1 - y / 559))
    return out


if __name__ == "__main__":
    for cut, name in ((c, p) for c in CUTS for p in PARTS):
        m = torso(name, cut)
        print(cut, name, "size", np.ptp(m.verts, 0).round(4), "centre", ((m.verts.max(0) + m.verts.min(0)) / 2).round(4), "triangles", sum(len(f) - 2 for f in m.faces))
