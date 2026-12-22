"""What tells a named character apart: one piece that changes the outline and one object of their trade.

Purpose: worn over the drawn clothes of lore/NpcOutfits.lua, never armour, never a weapon or a lamp.
Each model is built in studs round the centre of its body part on the reference Human (mannequin.BODY)
and stored for a part of 1 x 1 x 1, so ItemModels.wear fits it to a Dwarf as well.
Dependencies: sculpt.py, forge.py, weapon_kit.py, goods.py (stitches, rings). Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import math

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from goods import HIDE, HIDE_DARK, THREAD, _stitch

WORKSHOP = S

PART = {"UpperTorso": (2.0, 1.0, 1.6), "LowerTorso": (2.0, 1.0, 0.4), "UpperArm": (1.0, 1.0, 1.2)}  # width, depth, height in studs
CLAY, CORD = "Bone#B98A66~r1.3~h0.3", "Cloth#5B4A3A~s3"


def _on(part: str, parts) -> list:
    """From studs on the Human to the 1 x 1 x 1 part the game scales up again."""
    parts = S._flat(parts)
    S._select(parts)
    S.bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    size = np.array(PART[part])
    return S.warp(parts, lambda co: co / size)


def _drop(top: float, length: float, half, out: float = 0.62, wrap: float = 0.3, folds: float = 0.0):
    """Cloth hanging down the front: u from the top edge down, v from its right edge to its left; half(u) = half its width."""
    def surf(u, v):
        x = (v - 0.5) * 2
        y = -(out + 0.1 * u) + wrap * np.abs(x) ** 3 * (1 - 0.4 * u) + folds * u * np.cos(v * 5 * np.pi)
        return x * half(u), y, top - length * u + 0.05 * np.abs(x) ** 2 * u
    return surf


def _band(name: str, z: float, high: float, family: str, wide=(1.09, 0.6)) -> list:
    """A sash round the hips."""
    square = lambda k: np.sign(k) * np.abs(k) ** 0.3
    ring = lambda u: (wide[0] * square(np.sin(2 * np.pi * u)), wide[1] * square(np.cos(2 * np.pi * u)), z + 0 * u)
    return S.loop(name, "Cloth", ring, (high, 0.035), 20, 4, side=(0, 0, 1), square=3, families=[family])


def joe():
    """The tavern keeper: a long linen apron, tied in front, with a pewter tankard hung from the knot."""
    linen, seam, stain = "Cloth#CDBD9C~s1.5", "Cloth#A08B66~s2", "Cloth#A98F6E~s1.5"
    half = lambda u: 0.86 + 0.12 * u
    edge = lambda u, v: np.minimum((1 - u) * 1.55, (0.5 - np.abs(v - 0.5)) * 1.8)
    spill = lambda u, v: np.hypot((v - 0.32) * 2.2, u - 0.62) + 0.05 * np.sin(v * 31 + 5 * np.sin(u * 17)) < 0.17
    apron = S.skin("Apron", "Cloth", _drop(0.16, 1.55, half, folds=0.045), (0, 0.3, 0.65, 1), np.linspace(0, 1, 11), 0.035,
                   lambda u, v: 0.008 * (edge(u, v) < 0.06) + 0.008 * u * np.sin(v * 30), [linen, seam, stain],
                   lambda u, v: np.where(edge(u, v) < 0.06, 1, np.where(spill(u, v), 2, 0)), fine=(200, 220))
    sash = _band("Sash", 0.14, 0.075, seam)
    tails = [S.bar(f"Tail{i}", "Cloth", [(-0.42 + 0.02 * i, -0.68, 0.13), (-0.44 + 0.1 * i, -0.75, -0.15), (-0.46 + 0.16 * i, -0.76, -0.5 + 0.08 * i)], [(0.03, 0.014), (0.045, 0.014), (0.05, 0.012)], side=(1, 0, 0), fine_family=linen) for i in (0, 1)]
    knot = S.solid(forge.place(S.detail(forge.lathe("Knot", seam, [(0, 0.05), (0.06, 0.03), (0.075, 0), (0.06, -0.03), (0, -0.05)], 10)), at=(-0.42, -0.7, 0.13), rot=(90, 0, 0)))
    pewter = "Iron#86847E~r1.1~w0.6~h0.2"
    mug = S.turned("Tankard", "Iron", [(0, -0.2), (0.17, -0.2), (0.15, -0.1), (0.14, 0.17), (0.125, 0.17), (0.12, 0.1), (0, 0.1)], 10, at=(0.52, -0.9, -0.2), fine_family=pewter,
                   fine_profile=[(0, -0.2), (0.165, -0.2), (0.172, -0.185), (0.165, -0.165), (0.15, -0.15), (0.146, -0.03), (0.155, -0.02), (0.155, 0.01), (0.145, 0.02), (0.138, 0.14), (0.15, 0.15), (0.148, 0.172), (0.125, 0.172), (0.12, 0.1), (0, 0.1)])
    ear = S.bar("Ear", "Iron", [(0.65, -0.9, -0.09), (0.76, -0.9, -0.08), (0.79, -0.9, -0.2), (0.75, -0.9, -0.31), (0.66, -0.9, -0.32)], [(0.022, 0.016)] * 5, fine_family=pewter, smooth=2)
    thong = S.bar("Thong", "Leather", [(0.6, -0.62, 0.15), (0.67, -0.75, 0.1), (0.73, -0.9, -0.06)], [(0.018, 0.012)] * 3, side=(1, 0, 0), fine_family=HIDE_DARK)
    return _on("LowerTorso", [apron, sash, tails, knot, mug, ear, thong])


def wenna():
    """The shrine keeper: a heavy fringed shawl, deep down the back, and a cord of clay prayer tablets."""
    wool, trim, inlay = "Cloth#66737E~s1.5", "Cloth#C8BC9E~s2", "Cloth#8E9AA2~s1.5"

    def shawl(u, v):  # u from the neck out and down, v round from the front opening over the back
        a = 2 * np.pi * (0.012 + 0.976 * v)
        c, s = np.sin(a), -np.cos(a)
        sq = lambda k: np.sign(k) * np.abs(k) ** 0.55
        out = np.interp(u, (0, 0.25, 0.5, 1), (0.5, 0.98, 1.24, 1.3))
        low = 0.08 - 0.62 * np.clip(s, 0, 1) ** 3 - 0.42 * np.clip(-s, 0, 1) ** 6  # long behind, two points in front
        down = np.interp(u, (0, 0.25, 0.5), (1.0, 0.96, 0.72)) + np.clip((u - 0.5) / 0.5, 0, 1) * (low - 0.72)
        return sq(c) * out, sq(s) * out * np.interp(u, (0, 0.25, 1), (0.95, 0.66, 0.62)), down + 0.02 * np.sin(9 * a) * u
    rows = lambda u: (u > 0.8) & (u < 0.835) | (u > 0.62) & (u < 0.645)
    wedge = lambda u, v: (u > 0.68) & (u < 0.77) & (np.abs((v * 34) % 1 - 0.5) < 0.42 * (u - 0.68) / 0.09)
    paint = lambda u, v: np.where((u > 0.93) | rows(u) | wedge(u, v), 1, np.where((u > 0.62) & (u < 0.835), 2, 0))
    cape = S.skin("Shawl", "Cloth", shawl, (0, 0.25, 0.5, 0.75, 1), np.linspace(0, 1, 19), 0.045,
                  lambda u, v: 0.007 * rows(u) + 0.012 * u * np.sin(v * 50) - 0.02 * (u > 0.93) * (((v * 110) % 1) > 0.7), [wool, trim, inlay], paint, fine=(170, 480))
    neck = lambda u: (0.72 * np.sin(2 * np.pi * u), 0.02 + 0.66 * -np.cos(2 * np.pi * u) * 1.0, 0.98 - 0.12 * np.cos(2 * np.pi * u) ** 2 * (np.cos(2 * np.pi * u) > 0))
    crease = lambda u, v: np.sin(2 * np.pi * (3 * v + 7 * u))
    roll = S.loop("Roll", "Cloth", neck, (0.13, 0.13), 14, 6, side=(0, 0, 1), relief=lambda u, v: 0.018 * crease(u, v), families=[wool, inlay], region=lambda u, v: (crease(u, v) < -0.85).astype(int))
    cord = S.bar("Cord", "Cloth", [(-0.42, -0.86, 0.38), (-0.2, -0.93, 0.16), (0, -0.95, 0.08), (0.2, -0.93, 0.16), (0.42, -0.86, 0.38)], [(0.02, 0.02)] * 5, segs=5, square=2, fine_family=CORD, smooth=2)
    tablets = []
    for x, z, high in ((-0.27, 0.04, 0.13), (0, -0.09, 0.17), (0.27, 0.04, 0.13)):
        m = S.Mask(200, 240)
        for k, (du, dv, turn) in enumerate(((0.27, 0.7, 180), (0.73, 0.7, 180), (0.5, 0.28, 90))):
            m.wedge(du, dv, 0.42, 0.3, turn, 1)
        w = 0.115
        point = lambda s, t, x=x, z=z, high=high: (x + (s - 0.5) * 2 * w, z + (t - 0.5) * 2 * high)
        mark = lambda u, v, m=m: m.at(u, v)
        face = lambda u, v, x=x, z=z, high=high: (x + (v - 0.5) * 2 * w, -0.985 + 0 * u, z + (0.5 - u) * 2 * high)
        tablets.append(S.skin(f"Tablet{len(tablets)}", "Bone", face, (0, 1), (0, 1), 0.05, lambda u, v, m=m: -0.012 * m.soft(v, 1 - u), [CLAY, "Bone#7C5238~r1.5~h0"], lambda u, v, m=m: (m.at(v, 1 - u) > 0).astype(int), fine=(70, 60)))
    return _on("UpperTorso", [cape, roll, cord, tablets])


def haldor():
    """The smith: a scorched leather apron up to the chest, a thick guard on the hammer shoulder, tongs through the strap."""
    hide, dark, burnt = "Leather#A87850~s3~h0.6", "Leather#6A4C38~s4~h0.5", "Leather#4E3A2E~s3~h0.6"
    half = lambda u: np.interp(u, (0, 0.3, 0.42, 1), (0.5, 0.66, 0.92, 1.0))
    edge = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 2.15, (0.5 - np.abs(v - 0.5)) * 1.8 * half(u))
    scorch = lambda u, v: np.minimum(np.hypot((v - 0.6) * 1.8, (u - 0.72) * 2.1), np.hypot((v - 0.35) * 1.8, (u - 0.5) * 2.1) + 0.06) + 0.03 * np.sin(v * 37 + 4 * np.sin(u * 23)) < 0.16
    paint = lambda u, v: np.where(edge(u, v) < 0.05, 1, np.where(_stitch(np.where(np.minimum(u, 1 - u) * 2.15 < (0.5 - np.abs(v - 0.5)) * 1.8 * half(u), v * 1.8, u * 2.15), edge(u, v) - 0.085, 0.009, 0.08), 3, np.where(scorch(u, v), 2, 0)))
    apron = S.skin("Apron", "Leather", _drop(0.62, 2.15, half, out=0.6, wrap=0.12), (0, 0.3, 0.42, 0.7, 1), np.linspace(0, 1, 8), 0.05,
                   lambda u, v: 0.01 * (edge(u, v) < 0.05) + 0.008 * S.noise(v * 9, u * 9, 1, 4), [hide, dark, burnt, THREAD], paint, fine=(260, 200))
    straps = [S.bar(f"Strap{i}", "Leather", [(x * 0.42, -0.63, 0.56), (x * 0.44, -0.6, 0.8), (x * 0.45, -0.3, 0.88), (x * 0.4, 0.3, 0.88), (x * 0.36, 0.59, 0.78), (x * 0.2, 0.6, 0.2), (0, 0.61, -0.2)], [(0.075, 0.018)] * 7, side=(1, 0, 0), fine_family=dark, smooth=2) for i, x in enumerate((-1, 1))]
    belt = S.loop("Belt", "Leather", lambda u: (1.07 * np.sign(np.sin(2 * np.pi * u)) * np.abs(np.sin(2 * np.pi * u)) ** 0.42, 0.62 * np.sign(np.cos(2 * np.pi * u)) * np.abs(np.cos(2 * np.pi * u)) ** 0.42, -0.42 + 0 * u), (0.1, 0.03), 14, 4, side=(0, 0, 1), square=4, families=[dark])

    rivets = [S.stud((x, -0.67, 0.5), 0.04, K.BRASS, 0) for x in (-0.42, 0.42)]
    iron = K.STEEL if hasattr(K, "STEEL") else K.IRON
    tongs = []
    for i, x in enumerate((-1, 1)):  # two reins crossing at the pivot, jaws up
        tongs.append(S.bar(f"Rein{i}", "Iron", [(0.52 + x * 0.09, -0.8, -1.05), (0.52 + x * 0.075, -0.8, -0.6), (0.52 - x * 0.03, -0.8 - 0.02 * x, -0.2), (0.52 - x * 0.09, -0.8, -0.06), (0.52 - x * 0.03, -0.8, 0.1)],
                           [(0.022, 0.022), (0.026, 0.026), (0.04, 0.02), (0.034, 0.026), (0.026, 0.026)], fine_family=K.IRON, smooth=2))
    pivot = S.stud((0.52, -0.85, -0.23), 0.045, K.BRASS, 0)
    return _on("UpperTorso", [apron, straps, belt, rivets, tongs, pivot])


def haldor_pad():
    """The guard on his hammer arm: two thick leather lames, riveted."""
    hide, dark = "Leather#A87850~s3~h0.6", "Leather#6A4C38~s4~h0.5"
    square = lambda k: np.sign(k) * np.abs(k) ** 0.5

    def lame(name, wide, top, low):
        def cap(u, v):  # u from the crown out and down, v round
            a = 2 * np.pi * v
            out = np.interp(u, (0, 0.35, 0.7, 1), (0.02, 0.62, 0.97, 1.06)) * wide
            return -out * square(np.sin(a)), out * square(np.cos(a)), np.interp(u, (0, 0.35, 0.7, 1), (top, top - 0.03, top - 0.16, low))
        rim = lambda u, v: u > 0.9
        return S.skin(name, "Leather", cap, (0, 0.35, 0.7, 1), np.linspace(0, 1, 17), 0.05, lambda u, v: 0.012 * rim(u, v), [hide, dark, THREAD],
                      lambda u, v: np.where(rim(u, v), 1, np.where(_stitch(v * 4, (u - 0.84) * 0.8, 0.01, 0.09), 2, 0)), fine=(80, 260))
    rivets = [S.stud((x, -0.68, 0.24), 0.045, K.BRASS, 0) for x in (-0.35, 0.35)]
    return _on("UpperArm", [lame("Under", 0.6, 0.66, -0.08), lame("Over", 0.68, 0.76, 0.2), rivets])


def isolde():
    """The lady of the keep: a tall fan of a collar, and the household's keys on a chain."""
    silk, lining, gold = "Cloth#5A2C3C~s1.2~r0.8", "Cloth#C9A66B~s1.2", "Gold~r0.9~h0.1"

    def fan(u, v):  # u up from the shoulders, v round the back from ear to ear
        a = np.pi * (v - 0.5) * 1.22
        u = np.maximum(u, 0)
        r = 0.72 + 0.42 * u ** 1.4
        tall = 0.86 * np.maximum(np.cos(a * 0.72), 0) ** 0.7
        point = 0.05 * np.abs(np.cos(v * 9 * np.pi)) * u ** 3
        return -np.sin(a) * r * 1.12, np.cos(a) * r * 0.98 + 0.02, 0.8 + (tall + point) * u
    ribs = lambda v: np.abs((v * 9) % 1 - 0.5) > 0.46
    rim = lambda u, v: np.minimum(1 - u, np.minimum(v, 1 - v) * 4) < 0.07
    collar = S.skin("Collar", "Cloth", fan, (0, 0.5, 1), np.linspace(0, 1, 19), 0.035, lambda u, v: 0.012 * ribs(v) + 0.012 * rim(u, v), [silk, gold, lining],
                    lambda u, v: np.where(rim(u, v) | ribs(v), 1, 0), fine=(120, 420))

    def cape(u, v):  # a short yoke the collar stands on
        a = 2 * np.pi * (0.005 + 0.99 * v)  # the edges meet under the clasp
        c, s = np.sin(a), -np.cos(a)
        sq = lambda k: np.sign(k) * np.abs(k) ** 0.62  # a rounded yoke: no stiff corners at the front
        out = np.interp(u, (0, 0.5, 1), (0.6, 1.06, 1.16))
        return sq(c) * out, sq(s) * out * np.interp(u, (0, 0.5, 1), (0.9, 0.62, 0.6)), np.interp(u, (0, 0.5, 1), (0.92, 0.88, 0.5)) - 0.1 * np.clip(-s, 0, 1) ** 4 * u
    fringe = lambda u, v: (u > 0.62) & (u < 0.86) & (np.abs((v * 36) % 1 - 0.5) < 0.4 * (0.86 - u) / 0.24)
    yoke = S.skin("Yoke", "Cloth", cape, (0, 0.5, 1), np.linspace(0, 1, 17), 0.035, lambda u, v: 0.008 * ((u > 0.92) | fringe(u, v)), [silk, gold], lambda u, v: ((u > 0.92) | fringe(u, v)).astype(int), fine=(90, 420))
    clasp = S.turned("Clasp", "Gold", [(0, 0.06), (0.1, 0.045), (0.13, 0)], 10, at=(0, -0.68, 0.6), rot=(90, 0, 0), fine_family=gold,
                     fine_profile=[(0, 0.065), (0.045, 0.055), (0.055, 0.03), (0.085, 0.03), (0.095, 0.05), (0.12, 0.045), (0.13, 0)])
    beads = lambda u, v: 0.008 * np.sin(2 * np.pi * u * 22)
    chain = [S.bar("Chain", "Gold", [(0, -0.7, 0.56), (0.12, -0.68, 0.1), (0.34, -0.66, -0.3), (0.5, -0.7, -0.62)], [(0.016, 0.016)] * 4, segs=5, square=2, fine_family=gold, smooth=2)]
    ring = S.loop("Ring", "Iron", lambda u: (0.5 + 0.11 * np.sin(2 * np.pi * u), -0.73 + 0 * u, -0.72 + 0.11 * np.cos(2 * np.pi * u)), (0.016, 0.016), 12, 4, families=[K.IRON])
    keys = []
    for i, (x, lean, long) in enumerate(((0.41, -14, 0.34), (0.5, 0, 0.42), (0.59, 14, 0.36))):
        dx = math.sin(math.radians(lean))
        at = lambda d, x=x, dx=dx: (x + dx * d, -0.74 - 0.012 * i, -0.8 - d)
        fam = gold if i == 1 else K.IRON
        swatch = "Gold" if i == 1 else "Iron"
        keys.append(S.bar(f"Key{i}", swatch, [at(0), at(long)], [(0.018, 0.018)] * 2, segs=5, square=2, fine_family=fam))
        keys.append(S.bar(f"Bit{i}", swatch, [at(long - 0.11), at(long - 0.02)], [(0.05, 0.014)] * 2, side=(1, 0, 0), fine_family=fam))
        keys.append(S.loop(f"Bow{i}", swatch, lambda u, c=at(-0.02): (c[0] + 0.05 * np.sin(2 * np.pi * u), c[1] + 0 * u, c[2] + 0.05 * np.cos(2 * np.pi * u)), (0.014, 0.014), 8, 4, families=[fam]))
    return _on("UpperTorso", [collar, yoke, clasp, chain, ring, keys])


ITEMS = {"NpcJoe": joe, "NpcWenna": wenna, "NpcHaldor": haldor, "NpcHaldorPad": haldor_pad, "NpcIsolde": isolde}
UNIT_OF = {"NpcJoe": "LowerTorso", "NpcWenna": "UpperTorso", "NpcHaldor": "UpperTorso", "NpcHaldorPad": "UpperArm", "NpcIsolde": "UpperTorso"}
MAP_SIZE = {name: 256 if name == "NpcHaldorPad" else 512 for name in ITEMS}
S.CAGE_OF.update({"NpcJoe": 0.09, "NpcWenna": 0.05, "NpcHaldor": 0.05, "NpcHaldorPad": 0.06, "NpcIsolde": 0.05})  # in shares of the body part
