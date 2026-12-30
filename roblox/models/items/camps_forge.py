"""What the furnace pair of Lumengard shares, his and hers: cast iron, fire brick, red forge leather and the cold grate.

Purpose: his furnace (armour_camps.py) and hers (armour_ladies_camps.py) are built from one masonry and one grate.
Dependencies: plate.py, armour_hunt.py (leather tones).
Public API: IRON, IRON_WORN, BRICK, HIDE, ASH, SOOT, bricks, courses, riveted, arch.
Rules (critic, Dec 30): the furnace is cold: no flames, no glow. Brick on limbs that bend is small tile sewn on leather.
"""
from __future__ import annotations

import math

import numpy as np

import plate as K
from plate import Tone, noise, roll, smooth

IRON = Tone("#3C3A40", "#87848C", "#1A191D", rough=0.58, metal=0.85, streak=0.0, mottle=0.16, shine=0.16, edge=0.8)
IRON_WORN = Tone("#5C595E", "#A8A5AA", "#29272B", rough=0.50, metal=0.9, streak=0.02, mottle=0.12, shine=0.16)
BRICK = Tone("#99513A", "#C98A6C", "#57291C", rough=0.90, metal=0.0, streak=0.0, mottle=0.26, shine=0.04, edge=0.5)
MORTAR = Tone("#3A2A24", "#4A3830", "#241814", rough=0.95, metal=0.0, streak=0.0, mottle=0.10, edge=0.0)
HIDE = Tone("#86301F", "#B8604A", "#431309", rough=0.72, metal=0.0, streak=0.0, mottle=0.20, shine=0.08, edge=0.6)
ASH = Tone("#6A5E54", "#94877A", "#3A322C", rough=0.92, metal=0.0, streak=0.0, mottle=0.12, edge=0.3)
SOOT = Tone("#17130F", "#2A231E", "#0A0806", rough=0.95, metal=0.0, streak=0.0, mottle=0.10, edge=0.0)


def bricks(c, high=0.13, wide=0.30, gap=0.013, x=None, y=None):
    """(0..1 on the joints, a number for every brick) for a plate laid in courses."""
    x, y = c.x if x is None else x, c.y if y is None else y
    row = np.floor(y / high)
    place = x / wide + 0.5 * (row % 2)
    cell = np.floor(place)
    d = np.minimum(np.minimum(place - cell, 1 - place + cell) * wide, np.minimum(y / high - row, 1 - y / high + row) * high)
    return smooth(gap + 0.006, gap - 0.004, d), (np.sin(cell * 12.9 + row * 78.2) * 43758.5) % 1


def courses(high=0.13, wide=0.30, soot=0.0):
    """dict(relief=, layers=) for a plate of fire brick; soot = studs from the top edge that are blackened."""
    def relief(c):
        joint, one = bricks(c, high, wide)
        return -0.020 * joint + 0.008 * one * (1 - joint) + 0.008 * (noise(c.x, c.y, 7, 4) - 0.5)

    def layers(c, h):
        joint, one = bricks(c, high, wide)
        out = [(0.34 * smooth(0.45, 0.95, one) * (1 - joint), SOOT), (0.9 * joint, MORTAR)]
        return out + ([(0.75 * smooth(soot, 0.0, c.et + 0.05 * noise(c.x, c.y, 4, 6)), SOOT)] if soot else [])
    return dict(relief=relief, layers=layers)


def riveted(step=0.30, inset=0.060, sides="b", r=0.022):
    """dict(relief=, layers=): cast iron with a raised lip and a row of rivet heads along the named edges."""
    def heads(c):
        out = np.zeros_like(c.x)
        for k, d in (("b", c.eb), ("t", c.et)):
            if k in sides:
                out = np.maximum(out, smooth(r, r * 0.45, np.hypot(((c.x / step) % 1 - 0.5) * step, d - inset)))
        return out
    lip = lambda c: np.max([smooth(0.030, 0.018, d) for k, d in (("b", c.eb), ("t", c.et)) if k in sides] or [0 * c.x], axis=0)
    return dict(relief=lambda c: 0.022 * heads(c) + 0.012 * lip(c) + 0.010 * (noise(c.x, c.y, 6, 3) - 0.5), layers=lambda c, h: [(0.8 * heads(c), IRON_WORN), (0.5 * lip(c), IRON_WORN)])


def arch(at, half, foot, spring, out, wide=0.13, bars=4, stones=11):
    """The furnace mouth on a breast. at(x, z, out) = a point `out` studs off the body; half = half width of the mouth,
    foot and spring = heights where it stands and where the arch begins; wide = the brick ring round it."""
    posts = (spring - foot) / (spring - foot + math.pi / 2 * half)

    def line(u, r):  # along the arch from the wearer's right foot over the top to the left foot
        a = np.clip((u - posts / 2) / (1 - posts), 0, 1) * math.pi
        x = -np.cos(a) * r
        z = spring + np.sin(a) * r - (spring - foot) * (np.clip(1 - u / (posts / 2), 0, 1) + np.clip(1 - (1 - u) / (posts / 2), 0, 1))
        return x, z

    def place(x, z, o):
        x, z, o = np.broadcast_arrays(x, z, o)
        return np.array([at(float(a), float(b), float(c)) for a, b, c in zip(x.ravel(), z.ravel(), o.ravel())]).reshape(*x.shape, 3)

    def ring(u, v):
        x, z = line(u, half + wide * v)
        return place(x, z, out + 0.045 + 0.012 * np.sin(math.pi * v))
    joint = lambda c: smooth(0.10, 0.04, np.minimum((c.u * stones) % 1, 1 - (c.u * stones) % 1))
    one = lambda c: (np.sin(np.floor(c.u * stones) * 12.9) * 43758.5) % 1
    ends = np.unique(np.concatenate([[0, posts / 2, 1 - posts / 2, 1], np.linspace(posts / 2, 1 - posts / 2, 9)]))
    parts = [K.surface("Arch", ring, ends, 2, BRICK, thick=0.050, rims="btlr", back=False, flip=False, relief=lambda c: -0.020 * joint(c) + 0.008 * one(c), layers=lambda c, h: [(0.35 * smooth(0.5, 0.95, one(c)), SOOT), (0.9 * joint(c), MORTAR), (0.7 * smooth(0.035, 0.0, c.eb), SOOT)])]

    def mouth(u, v):
        x = (2 * u - 1) * half * 1.04
        top = spring + np.sqrt(np.maximum(half ** 2 - np.minimum(np.abs(x), half) ** 2, 0)) + 0.02
        return place(x, foot + (top - foot) * v, out + 0.004)
    parts.append(K.surface("Mouth", mouth, 9, 4, SOOT, thick=0.0, rims=""))
    for i in range(bars):
        x = half * ((i + 0.5) / bars * 2 - 1) * 1.02
        top = spring + math.sqrt(max(half ** 2 - x ** 2, 0)) + 0.01
        parts.append(roll(f"Bar{i}", [at(x, foot - 0.02, out + 0.050), at(x, (foot + top) / 2, out + 0.056), at(x, top, out + 0.050)], 0.022, IRON_WORN, us=3, sides=5))
    z = foot + 0.36 * (spring + half - foot)
    parts.append(roll("CrossBar", [at(-half, z, out + 0.074), at(0, z, out + 0.080), at(half, z, out + 0.074)], 0.020, IRON_WORN, us=5, sides=5))
    return parts
