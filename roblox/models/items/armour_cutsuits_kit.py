"""What his Light and Mystic suits with a cut of their own are made with: garments on his body, and the approved metal set on them.

Purpose: one place for his girth, coats, belts, folds, straps and the heart, back, knee and shoulder plates taken unchanged from armour_cuts.py.
Dependencies: armour_cuts.py, armour_ladies_hunt.py (sleeve head), plate.py.
Public API: girth, at, coat, girdle, strap, standing, metal, seals, heart, breast_sign, hip_belt, shoulder_metal, straps.
Space: as armour_smith.py. His torso is the plain block, one stud to each side and half a stud deep.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as CU
from armour_cuts import plate, shade, sign, stone
from armour_smith import BOX, FULL, near
from plate import disc, groove, limb, noise, ribbon, smooth

N = 7.0  # how square his chest is
ROUND = [-180, -149, -118, -90, -62, -45, -31, -15, 0, 15, 31, 45, 62, 90, 118, 149, 180]


# ===================================================================================== his body
def girth(z, out=0.0):
    """Half width and half depth of a coat lying `out` studs off his body at a height."""
    return tuple(float(np.interp(z, (-1.24, -0.60, 0.0, 0.40, 0.66, 0.80), row)) + out for row in ((0.975, 0.985, 0.995, 0.995, 0.985, 0.955), (0.520, 0.525, 0.545, 0.550, 0.535, 0.500)))


def at(x, z, out=0.05, back=False):
    """A point on the front (or back) of that coat."""
    a, b = girth(z, out)
    return (x, (1 if back else -1) * b * (1 - min(abs(x / a), 0.98) ** N) ** (1 / N), z)


def heights(foot, top, out):
    """Rows of a garment; one that reaches the shoulders lies over them up to the neck."""
    zs = [foot, *[z for z in (-0.90, -0.60, -0.25, 0.10, 0.40, 0.66) if foot + 0.08 < z < top - 0.06], min(top, 0.80)]
    rows = [(z, *girth(z, out)) for z in zs]
    return rows + ([(0.835 + out * 0.6, 0.82 + out * 0.5, 0.43 + out * 0.6), (0.845 + out * 0.6, 0.46, 0.28)] if top > 0.80 else [])


def coat(name, tone, out=0.04, foot=-0.62, top=0.85, relief=None, layers=None, span=FULL, **kw):
    """A garment round his chest, in one piece from the shoulders down."""
    rows = heights(foot, top, out)
    kw.setdefault("us", [k for k in ROUND if span[0] <= k <= span[1]] if span[0] < 0 else [span[0], *[k for k in (45, 62, 90, 118, 149, 180, 211, 242, 270, 298, 315) if span[0] + 6 < k < span[1] - 6], span[1]])
    return limb(name, rows, span, N, vs=len(rows), tone=tone, relief=relief or CU.seams, layers=layers, rims=kw.pop("rims", "b"), back=kw.pop("back", span != FULL), thick=kw.pop("thick", 0.045), **kw)


def girdle(name, foot, tall, out, tone, lip=0.0, span=FULL, **kw):
    """A band round his waist."""
    rows = [(z, *girth(z, out + more)) for z, more in ((foot, lip), (foot + tall / 2, 0.012), (foot + tall, -0.01))]
    kw.setdefault("us", ROUND)
    return limb(name, rows, span, 6, vs=3, tone=tone, rims=kw.pop("rims", "bt"), back=True, thick=kw.pop("thick", 0.04), **kw)


def folded_band(turns=4, deep=0.028):
    """A long cloth wound round and round."""
    return lambda c: deep * np.abs(np.sin(c.v * math.pi * turns + 1.3 * np.sin(c.u * 6.28) + 0.5 * noise(c.x, c.y, 1.0, 3)))


def plain(k=1.0, seed=4):
    return lambda c: 0.5 * k * CU.seams(c) + 0.010 * (noise(c.x, c.y, 1.5, seed) - 0.5)


def standing(tone, trim, high=1.02, gap=30, wide=0.0, points=0.0):
    """A collar standing open in front, its edge bound."""
    line = lambda c: smooth(0.040, 0.032, np.minimum(c.et, c.es))
    peak = (lambda th: points * np.clip(1 - near(np.abs(np.where(np.asarray(th) > 180, np.asarray(th) - 360, th)), gap + 6) / 26, 0, 1)) if points else None
    return limb("Collar", [(0.72, 0.80, 0.600), (0.84, 0.735 + wide / 2, 0.585 + wide / 2), (high, 0.750 + wide, 0.615 + wide)], (gap, 360 - gap), 2.8, us=21, vs=3, tone=tone, rims="tlr", back=True, thick=0.035, high=peak,
                relief=lambda c: 0.012 * line(c), layers=lambda c, h: [(line(c), trim)])


def metal(m, build, *names):
    """The approved metal of a piece, untouched."""
    return CU.keep(build(m), names)


def back_plate(m, push=0.0):
    """The approved plate between the shoulders, moved out over a thicker coat."""
    parts = metal(m, CU.dex_torso, "BackPlate")
    for part in parts:
        part.moves.append(lambda p: p + np.array([0, push, 0]))
    return parts


def knee_plate(m):
    """The approved knee plate, drawn in to the leg so it does not stand off when the knee bends."""
    parts = metal(m, CU.dex_greave, "Knee")
    for part in parts:
        part.moves.append(lambda p: p + np.stack([0 * p[..., 0], 0.03 + 0.05 * smooth(0.55, 0.90, p[..., 2]), 0 * p[..., 2]], -1))
    return parts


def smoothed(tone):
    """A dye without the grain that reads as wood on wide folds."""
    return replace(tone, streak=0.0, mottle=0.08)


def heart(m, turn=0):
    """The plate over the heart with its stone; turned a little outward where the coat stands open."""
    if not turn:
        return metal(m, CU.dex_torso, "HeartPlate", "Gem")
    x = 0.42 + turn / 100
    return [plate(m, "HeartPlate", [(-0.06, 1.0, 0.62), (0.24, 1.0, 0.635), (0.58, 0.98, 0.615)], 33 + turn, 28 - turn / 2, n=5, belly=0.05, thick=0.05), *stone(m, (x, -0.70, 0.28), (0.1, -1, 0.05), 0.075)]


def breast_sign(m):
    """The metal's sign on a Mystic chest, the great stone in its middle."""
    return sign(m, (0, -0.70, 0.18), 0.0, 1.15) + stone(m, (0, -0.775, 0.18), (0, -1, 0), 0.105, 1.1)


def hip_belt(m, tone, z=-0.61):
    """The belt with the metal's buckle and the two pouches."""
    parts = CU.belt(tone, m.rim, z)
    for i, (x, turn) in enumerate(((-0.62, -8), (-0.96, -62))):
        parts += CU.pouch((x, -0.70 + 0.30 * i, z - 0.11), shade(m.leather, 0.85), m.rim, 0.15, turn)
    return parts


def shoulder_metal(m, left):
    """What the approved shoulders carry: a stud on the right, the great plate with the metal's sign on the left."""
    parts = metal(m, lambda q: CU.dex_pauldron(q, left), "Shoulder", "Stud")
    if left:
        parts += sign(m, (0.80, 0, 0.22), 90, 0.85)
    return parts


def straps(tone, spots, r=0.575):
    """Straps that hold a plate on a bare or sleeved limb."""
    return [limb(f"Strap{i}", [(z - 0.045, r, r), (z + 0.045, r + 0.004, r + 0.004)], FULL, 9, us=BOX, vs=2, tone=tone, rims="bt", back=True, thick=0.028, relief=lambda c: 0.005 * smooth(0.020, 0.014, np.minimum(c.eb, c.et))) for i, z in enumerate(spots)]


def strap(name, a, b, wide, tone, out=0.10, back=False, relief=None, layers=None):
    """A strap across the breast, or across the back, from (x, z) to (x, z)."""
    path = [at(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, out, back) for k in np.linspace(0, 1, 7)]
    d = np.array((b[0] - a[0], b[1] - a[1])) / np.hypot(b[0] - a[0], b[1] - a[1])
    return ribbon(name, path, wide, tone, across=(d[1], 0, -d[0]), us=3, vs=7, bow=0.010, thick=0.03, rims="btlr", back=True, flip=back, relief=relief or (lambda c: groove(np.abs(np.minimum(c.u, 1 - c.u) * wide - 0.028), 0.008, 0.007)), layers=layers)


def seals(m, spots, r=0.090, out=0.060):
    """The metal's six small seals, at other places than on the first pattern."""
    return [disc(f"Seal{i}", at(x, z, out), (0.35 * x ** 3, -1, 0), r, [(1, -0.01), (0.94, 0.03), (0.6, 0.035), (0, 0.05)], CU.bright(m), max(m.segs, 5)) for i, (x, z) in enumerate(spots)]
