"""The plain gear Lumengard issues to every camp, and the things its people build with it: dull steel, oak, harness, and the small cart wheel.

Purpose: the camps' sets (armour_camps.py his, armour_ladies_camps.py hers) wear one city's steel under their own work, so it is made in one place.
Dependencies: plate.py, armour_smith.py, armour_regalia.py.
Public API: STEEL, SILVER, TYRE, OAK, STRAP, matte, steel_edge, prayers, planks, stitched, cart_wheel, rivets_at.
Rules (critic, Dec 30): dull, never mirror-bright; no gold; wood and iron stay stiff, only cloth and leather bend.
"""
from __future__ import annotations

import math

import numpy as np

import armour_smith as A
import camps_kit as C
import plate as K
from plate import Tone, disc, groove, noise, ridge, roll, smooth


def matte(base, light, dark, rough=0.88, mottle=0.14, edge=0.45, **kw):
    return Tone(base, light, dark, rough=rough, metal=0.0, streak=0.0, mottle=mottle, shine=0.04, edge=edge, **kw)


STEEL = Tone("#7F8890", "#C2CAD0", "#3A4047", rough=0.52, metal=0.80, streak=0.0, mottle=0.10, shine=0.12, edge=0.8)
SILVER = Tone("#A4ADB5", "#E2E8EC", "#4A5159", rough=0.44, metal=0.75, streak=0.0, mottle=0.07, shine=0.12, edge=0.8)
TYRE = Tone("#5F656B", "#9AA1A7", "#2B2F33", rough=0.62, metal=0.80, streak=0.0, mottle=0.18, shine=0.12, edge=0.8)
OAK = matte("#8A6238", "#B98D5C", "#432B14", mottle=0.18)
OAK_DARK = matte("#3A2512", "#4C321A", "#241608", edge=0)
STRAP = matte("#5C3B26", "#86603F", "#2E1B0F", rough=0.74)
THREAD = matte("#CDB184", "#DCC59C", "#9A8055", edge=0)


def steel_edge(sides="bt", wide=0.040):
    """relief: a plain plate with a turned rim and one line beside it, a few old dents."""
    return lambda c: A.border(c, wide, 0.022, 0.013, sides)[0] - 0.007 * smooth(0.72, 0.95, noise(c.x, c.y, 3.0, 7))


def prayers(c, high=0.17, seed=3, rows=99, level=None, margin=0.07, top=0.07, empty=0):
    """(studs, [(mask, Tone)]): rows of wedge writing cut into bright metal, dark in the cut."""
    cut, _ = C._written(c, high, empty, seed, margin, top, level, rows)
    return -0.009 * smooth(0.005, -0.004, cut), [(0.85 * smooth(0.008, -0.002, cut), CUT)]


CUT = matte("#3E454D", "#4A525A", "#2C3238", edge=0)


def planks(wide=0.24, upright=False, seed=2, nails=(), size=0.026):
    """dict(relief=, layers=): sawn oak boards, their grain running along them; nails = shares of the length where a nail holds each board."""
    def lay(c):
        along, over = (c.y, c.x) if upright else (c.x, c.y)
        k = np.floor(over / wide)
        d = np.minimum(over / wide - k, k + 1 - over / wide) * wide
        grain = noise(along * 0.55 + 7.3 * k, over, 1.0, seed) * 0 + noise(along * 0.10 + 3.7 * k, over * 1.6, 15.0, seed)
        return along, over, k, d, grain

    def heads(c):
        along, over, k, d, _ = lay(c)
        length = c.height if upright else c.width
        base = along if upright else along + c.width / 2
        return np.max([smooth(size, size * 0.5, np.hypot(base - q * length, over - (k + 0.5) * wide)) for q in nails], axis=0) if nails else 0 * c.x

    def relief(c):
        _, _, k, d, grain = lay(c)
        return 0.012 * (grain - 0.5) - 0.030 * smooth(0.016, 0.004, d) + 0.010 * ((k * 7 % 3) / 2) + 0.018 * heads(c)

    def layers(c, h):
        _, _, k, d, grain = lay(c)
        return [(0.55 * smooth(0.58, 0.80, grain), OAK_DARK), (0.9 * smooth(0.016, 0.006, d), OAK_DARK), (heads(c), TYRE)]
    return dict(relief=relief, layers=layers)


def stitched(inset=0.045, thread=THREAD, sides="btlr"):
    """dict(relief=, layers=): harness leather, sewn along its edges."""
    def seam(c):
        d = A.border(c, inset, sides=sides)[1]
        return smooth(0.011, 0.005, np.abs(d - inset)) * (np.abs(((c.x + c.y) / 0.075) % 1 - 0.5) < 0.30)
    return dict(relief=lambda c: 0.014 * (noise(c.x, c.y, 2.4, 5) - 0.5) + 0.006 * seam(c), layers=lambda c, h: [(0.85 * seam(c), thread)])


def rivets_at(name, spots, tone=TYRE, r=0.042):
    """Domed rivet heads: spots = [(point, direction)]."""
    return [disc(f"{name}{i}", at, out, r, [(1, -0.02), (0.82, 0.020), (0, 0.032)], tone, 7) for i, (at, out) in enumerate(spots)]


def cart_wheel(name, at, out, r=0.60, spokes=8, up=(0, 0, 1)):
    """A small cart wheel facing `out`: oak felloes in an iron tyre, spokes, and a hub with an iron cap."""
    o = np.array(out, float) / np.linalg.norm(out)
    w = np.array(up, float) - o * (np.array(up, float) @ o)
    w /= np.linalg.norm(w)
    side, at = np.cross(o, w), np.array(at, float)
    point = lambda a, k, h=0.0: tuple(at + side * math.sin(a) * k + w * math.cos(a) * k + o * h)
    joints = lambda c: smooth(0.10, 0.05, np.abs(((c.u * spokes / 2) % 1) - 0.5) * 4)
    ring_ = lambda n, k0, k1, tone, h0, h1, **kw: disc(f"{name}{n}", at, o, r, [(k0, h0), (k0, h1), (k1, h1), (k1, h0)], tone, 24, up=up, rings=[0, 0.30, 0.70, 1], thick=0.0, **kw)
    parts = [ring_("Tyre", 1.10, 0.985, TYRE, -0.075, 0.075), ring_("Felloe", 1.0, 0.76, OAK, -0.055, 0.055, relief=lambda c: -0.014 * joints(c), layers=lambda c, h: [(0.8 * joints(c), OAK_DARK)])]
    for i in range(spokes):
        a = 2 * math.pi * (i + 0.5) / spokes
        parts.append(roll(f"{name}Spoke{i}", [point(a, r * 0.18), point(a, r * 0.50), point(a, r * 0.80)], lambda u: 0.036 + 0.012 * np.abs(u - 0.5), OAK, us=3, sides=5))
    parts.append(disc(f"{name}Hub", at, o, r * 0.27, [(1, -0.06), (1, 0.05), (0.82, 0.110), (0, 0.110)], OAK, 12, up=up))
    parts.append(disc(f"{name}Cap", tuple(at + o * 0.105), o, r * 0.16, [(1, 0.0), (0.92, 0.035), (0.35, 0.050), (0, 0.050)], TYRE, 10, up=up))
    return parts
