"""What tells a named character apart: full clothes, one large piece that shows the role, one small thing that tells their story.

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

PART = {"Head": (1.2, 1.2, 1.2), "LowerLeg": (1.0, 1.0, 1.2), "UpperTorso": (2.0, 1.0, 1.6), "LowerTorso": (2.0, 1.0, 0.4), "UpperArm": (1.0, 1.0, 1.2), "LowerArm": (1.0, 1.0, 1.05), "Hand": (1.0, 1.0, 0.3), "Foot": (1.0, 1.0, 0.3)}  # width, depth, height in studs
CLAY, CORD = "Bone#B98A66~r1.3~h0.3", "Cloth#5B4A3A~s3"


def _disc(name, at, r, ground, mark, draw, flat=0.02, back=False):
    """A round badge facing the front (or the back): draw(x, z) gives the raised mark."""
    turn = -1 if back else 1
    x0, y0, z0 = at
    pick = lambda u, v: draw(-u * np.sin(2 * np.pi * v), u * np.cos(2 * np.pi * v))
    return S.skin(name, "Iron", lambda u, v: (x0 - turn * r * u * np.sin(2 * np.pi * v), y0 - turn * flat * (1 - u ** 2), z0 + r * u * np.cos(2 * np.pi * v)), (0, 1), np.linspace(0, 1, 11), 0.035,
                  lambda u, v: np.where(u > 0.88, 0.014, 0.012 * pick(u, v)), [ground, mark], lambda u, v: ((u > 0.88) | pick(u, v)).astype(int), fine=(100, 220))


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


def _even(sharp: float, depth: float, corners: float) -> tuple[np.ndarray, np.ndarray]:
    """Equal steps round a squared loop (depth = its depth over its width). corners = extra share of the points spent on
    its four corners, so few straight pieces still turn them."""
    q = np.linspace(0, 1, 1801)  # close steps near the middle of each side, where the power makes the first one leap
    q = q ** 5 / (q ** 5 + (1 - q) ** 5)
    a = np.pi / 2 * np.concatenate([[0]] + [k + q[1:] for k in range(4)])
    x, y = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** sharp, np.sign(np.cos(a)) * np.abs(np.cos(a)) ** sharp
    dx, dy = np.diff(x), np.diff(depth * y)
    long = np.hypot(dx, dy)
    real = long > 1e-5  # a step of no length has no direction
    way = np.interp(np.arange(len(long)), np.flatnonzero(real), np.unwrap(np.arctan2(dy[real], dx[real])))
    bend = np.abs(np.diff(way, append=way[0] + np.sign(way[-1] - way[0]) * 2 * np.pi))
    run = np.concatenate([[0], np.cumsum(long / long.sum() + corners * bend / bend.sum())])
    return run / run[-1], a


EVEN, EVEN_HEM = _even(0.2, 0.6, 1.0), _even(0.42, 0.85, 0.0)


def _hug(u, side: float = 1.03, front: float = 0.6, back: float = 0.535):
    """A line close round the hips: straight along the body, tight at the corners, further out only over an apron in front."""
    a = np.interp(np.asarray(u) % 1.0, *EVEN)
    s, c = np.sin(a), np.cos(a)
    c = np.where(np.abs(c) < 1e-9, 0, c)
    x, y = np.sign(s) * np.abs(s) ** 0.2, np.sign(c) * np.abs(c) ** 0.2
    return side * x, y * np.where(c < 0, front, back)


def _band(name: str, z: float, high: float, family: str, side: float = 1.03, front: float = 0.6, back: float = 0.535, thick: float = 0.028) -> list:
    """A sash round the hips."""
    ring = lambda u: (*_hug(u, side, front, back), z + 0 * u)
    return S.loop(name, "Cloth", ring, (high, thick), 24, 4, side=(0, 0, 1), square=3, families=[family])


def _round(k, sharp: float):
    """The sine or cosine of a rounded box: sharp 1 = a circle, near 0 = square."""
    return np.sign(k) * np.abs(k) ** sharp


def _skirt(name: str, top, hem, fall: float, folds: int, families, region=None, relief=None, waist: float = 0.16, train: float = 0.0) -> list:
    """A skirt from the hips to the ankles, wide enough for a walking leg. top and hem = half width, half depth."""
    def surf(u, v):  # u from the waist down, v round, starting behind
        turn, a, u = 2 * np.pi * v, np.interp(v % 1.0, *EVEN_HEM), np.maximum(u, 0)
        open_ = u ** 0.75
        wave = 1 + 0.05 * u * np.cos(folds * turn)
        corner = 0.22 + 0.2 * u  # square over the hips, rounder at the hem
        x = (top[0] + (hem[0] - top[0]) * open_) * wave * _round(np.sin(a), corner)
        y = (top[1] + (hem[1] - top[1]) * open_) * wave * _round(np.cos(a), corner)
        return -x, y + train * u ** 3 * np.clip(np.cos(a), 0, 1), waist - fall * u
    return S.skin(name, "Cloth", surf, (0, 0.12, 0.45, 1), np.linspace(0, 1, 4 * folds + 1), 0.035, relief, families, region, fine=(260, 700))


def joe():
    """The tavern keeper: a short stained apron, a wooden tankard, and the belt of a sword he no longer wears."""
    linen, seam, stain = "Cloth#CDBD9C~s1.5", "Cloth#A08B66~s2", "Cloth#A98F6E~s1.5"
    half = lambda u: 0.84 + 0.1 * u
    edge = lambda u, v: np.minimum((1 - u) * 1.4, (0.5 - np.abs(v - 0.5)) * 1.8)
    spill = lambda u, v: np.hypot((v - 0.62) * 2.2, u - 0.66) + 0.05 * np.sin(v * 31 + 5 * np.sin(u * 17)) < 0.15
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.4, half, folds=0.045), (0, 0.3, 0.65, 1), np.linspace(0, 1, 11), 0.035,
                   lambda u, v: 0.008 * (edge(u, v) < 0.06) + 0.008 * u * np.sin(v * 30), [linen, seam, stain],
                   lambda u, v: np.where(edge(u, v) < 0.06, 1, np.where(spill(u, v), 2, 0)), fine=(200, 220))
    sash = _band("Sash", 0.27, 0.2, linen, front=0.585)  # wound broad, over the belt line of the drawn tunic

    # the sword belt: slung from his right hip to his left, good leather gone dull, its frog empty
    worn, rim = "Leather#7A5236~s3~h0.6", "Leather#4A3226~s4~h0.5"
    slope = lambda x: -0.12 - 0.2 * x
    belt_at = lambda u: (*_hug(u, 1.045, 0.68, 0.545), slope(_hug(u, 1.045)[0]))
    across = lambda v: np.abs(((v * 2 + 0.5) % 1) - 0.5)  # 0 in the middle of a face, 0.5 at its edges
    belt = S.loop("SwordBelt", "Leather", belt_at, (0.12, 0.028), 24, 4, side=(0, 0, 1), square=5, families=[worn, rim, THREAD],
                  region=lambda u, v: np.where(across(v) > 0.33, 1, 0))
    plate = S.loop("Buckle", "Brass", lambda u: (-0.12 + 0.16 * _round(np.sin(2 * np.pi * u), 0.45), -0.76 + 0 * u, slope(-0.12) + 0.17 * _round(np.cos(2 * np.pi * u), 0.45)), (0.03, 0.028), 12, 4, families=[K.BRASS])
    tongue = S.bar("Tongue", "Brass", [(-0.27, -0.78, slope(-0.27)), (0.04, -0.79, slope(0.04))], [(0.018, 0.018)] * 2, fine_family=K.BRASS)
    x, z = 0.62, slope(0.62)
    hanger = [S.bar(f"Hanger{i}", "Leather", [(x + d, -0.77, z + 0.03), (x + d * 1.1, -0.84, z - 0.2), (x + 0.04 + d * 1.2, -0.86, z - 0.36)], [(0.045, 0.016)] * 3, side=(1, 0, 0), fine_family=worn, smooth=2) for i, d in enumerate((-0.1, 0.1))]
    lean = 0.2  # the empty ring tips forward, so one looks through it
    frog = S.loop("Frog", "Leather", lambda u: (x + 0.04 + 0.21 * np.sin(2 * np.pi * u), -0.9 + lean * np.cos(2 * np.pi * u) * 0.5, z - 0.5 + lean * np.cos(2 * np.pi * u)), (0.075, 0.026), 14, 4, side=(0, 0.89, -0.45), square=4,
                  families=[worn, rim], region=lambda u, v: np.where(across(v) > 0.36, 1, 0))
    rivets = [S.stud((x + d, -0.8, z + 0.03), 0.04, K.BRASS, 0) for d in (-0.1, 0.1)]

    # the tankard: oak staves held by two hoops
    oak, hoop = "Timber#A07850~g~s2", "Iron#6E6A64~r1.1~w0.6~h0.2"
    cx, cy, cz = -0.66, -0.98, -0.42
    radius = lambda z_: 0.225 - 0.045 * (z_ + 0.27) / 0.54
    stave = lambda a: np.abs((a / (2 * np.pi) * 11) % 1 - 0.5) > 0.44
    band = lambda z_: (np.abs(z_ + 0.17) < 0.032) | (np.abs(z_ - 0.15) < 0.032)
    mug = S.tube("Tankard", "Timber", lambda a, z_: radius(z_), (-0.27, 0.27), 12, fine_radius=lambda a, z_: radius(z_) - 0.012 * stave(a) * ~band(z_) + 0.012 * band(z_),
                 families=[oak, hoop], region=lambda a, z_: band(z_).astype(int), fine=(120, 132))
    ale = S.detail(forge.lathe("Ale", "Timber#4A3020~s2", [(0, 0.285), (0.14, 0.285), (0.14, 0.26), (0, 0.26)], 24))
    ear = S.bar("Ear", "Timber", [(-0.19, 0, 0.17), (-0.33, 0, 0.16), (-0.36, 0, 0), (-0.32, 0, -0.15), (-0.2, 0, -0.17)], [(0.035, 0.028)] * 5, fine_family=oak, smooth=2)
    thong = S.bar("Thong", "Leather", [(-0.3, 0.38, 0.52), (-0.33, 0.24, 0.42), (-0.35, 0.02, 0.1)], [(0.02, 0.014)] * 3, side=(1, 0, 0), fine_family=HIDE_DARK)
    for o in S._flat([mug, ale, ear, thong]):
        forge.place(o, at=(cx, cy, cz))
    return _on("LowerTorso", [apron, sash, belt, plate, tongue, hanger, frog, rivets, mug, ale, ear, thong])


def joe_towel():
    """The cloth over his shoulder."""
    linen, stripe = "Cloth#DDD3BC~s1.5", "Cloth#6E7F86~s1.5"
    path = np.array([(-0.68, -0.3), (-0.62, 0.3), (-0.58, 0.72), (-0.42, 0.87), (0, 0.9), (0.42, 0.87), (0.58, 0.72), (0.61, 0.35), (0.66, 0.0)], float)  # y, z from the front hem to the back
    run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(path, axis=0).T))])
    run /= run[-1]

    def surf(u, v):
        y, z = np.interp(u, run, path[:, 0]), np.interp(u, run, path[:, 1])
        hang = np.abs(u - 0.5) * 2
        fold = 0.03 * np.sin(v * 3 * np.pi + 1) * hang ** 2
        side = np.sign(u - 0.5)
        return 0.62 + (v - 0.5) * (0.5 + 0.08 * hang), y + side * fold, z + 0.02 * np.cos(v * 3 * np.pi) * (1 - hang) - 0.05 * (v - 0.4) * hang
    ends = lambda u: np.minimum(u, 1 - u) * 2.7
    lines = lambda u: (np.abs(ends(u) - 0.17) < 0.028) | (np.abs(ends(u) - 0.26) < 0.012)
    return _on("UpperTorso", [S.skin("Towel", "Cloth", surf, run, np.linspace(0, 1, 6), 0.045, lambda u, v: 0.008 * (ends(u) < 0.05), [linen, stripe], lambda u, v: lines(u).astype(int), fine=(320, 80))])


def joe_cuff():
    """His sleeve, rolled above the elbow."""
    wool, crease = "Cloth#6E7560~s1.5", "Cloth#4C5342~s2"
    ring = lambda out, z: lambda u: (out * _round(np.sin(2 * np.pi * u), 0.32), out * _round(np.cos(2 * np.pi * u), 0.32), z + 0.02 * np.sin(4 * np.pi * u))
    turn = lambda u, v: np.abs((3 * v + 0.05 * np.sin(6 * np.pi * u)) % 1 - 0.5) > 0.45
    return _on("UpperArm", [S.loop(f"Roll{i}", "Cloth", ring(out, z), (high, 0.05), 12, 5, side=(0, 0, 1), square=2.6, relief=lambda u, v: -0.012 * turn(u, v), families=[wool, crease], region=lambda u, v: turn(u, v).astype(int))
                            for i, (out, z, high) in enumerate(((0.545, -0.06, 0.1), (0.56, -0.2, 0.09)))])


def wenna():
    """The shrine keeper: a heavy fringed shawl, deep down the back, and a cord of clay prayer tablets."""
    wool, trim, inlay = "Cloth#66737E~s1.5", "Cloth#C8BC9E~s2", "Cloth#8E9AA2~s1.5"

    def shawl(u, v):  # u from the neck out and down, v round from the front opening over the back
        a = 2 * np.pi * (0.012 + 0.976 * v)
        c, s = np.sin(a), -np.cos(a)
        sq = lambda k: np.sign(k) * np.abs(k) ** 0.55
        out = np.interp(u, (0, 0.25, 0.5, 1), (0.5, 0.98, 1.24, 1.3))
        low = -0.1 - 0.98 * np.clip(s, 0, 1) ** 2 - 0.72 * np.clip(-s, 0, 1) ** 6  # down to the hips behind, two long points in front
        down = np.interp(u, (0, 0.25, 0.5), (1.0, 0.96, 0.72)) + np.clip((u - 0.5) / 0.5, 0, 1) * (low - 0.72)
        return sq(c) * out, sq(s) * out * np.interp(u, (0, 0.25, 1), (0.95, 0.66, 0.62)), down + 0.02 * np.sin(9 * a) * u
    rows = lambda u: (u > 0.8) & (u < 0.835) | (u > 0.62) & (u < 0.645)
    wedge = lambda u, v: (u > 0.68) & (u < 0.77) & (np.abs((v * 34) % 1 - 0.5) < 0.42 * (u - 0.68) / 0.09)
    paint = lambda u, v: np.where((u > 0.93) | rows(u) | wedge(u, v), 1, np.where((u > 0.62) & (u < 0.835), 2, 0))
    cape = S.skin("Shawl", "Cloth", shawl, (0, 0.25, 0.5, 0.75, 1), np.linspace(0, 1, 19), 0.045,
                  lambda u, v: 0.007 * rows(u) + 0.012 * u * np.sin(v * 50) - 0.02 * (u > 0.93) * (((v * 110) % 1) > 0.7), [wool, trim, inlay], paint, fine=(260, 960))
    neck = lambda u: (0.72 * np.sin(2 * np.pi * u), 0.02 + 0.66 * -np.cos(2 * np.pi * u) * 1.0, 0.98 - 0.12 * np.cos(2 * np.pi * u) ** 2 * (np.cos(2 * np.pi * u) > 0))
    crease = lambda u, v: np.sin(2 * np.pi * (3 * v + 7 * u))
    roll = S.loop("Roll", "Cloth", neck, (0.13, 0.13), 14, 6, side=(0, 0, 1), relief=lambda u, v: 0.018 * crease(u, v), families=[wool, inlay], region=lambda u, v: (crease(u, v) < -0.85).astype(int))
    cord = S.bar("Cord", "Cloth", [(-0.42, -0.86, 0.38), (-0.2, -0.93, 0.16), (0, -0.95, 0.08), (0.2, -0.93, 0.16), (0.42, -0.86, 0.38)], [(0.02, 0.02)] * 5, segs=5, square=2, fine_family=CORD, smooth=2)
    tablets = []
    for x, z, high in ((-0.33, 0.0, 0.165), (0, -0.14, 0.215), (0.33, 0.0, 0.165)):
        m = S.Mask(200, 240)
        for k, (du, dv, turn) in enumerate(((0.27, 0.7, 180), (0.73, 0.7, 180), (0.5, 0.28, 90))):
            m.wedge(du, dv, 0.42, 0.3, turn, 1)
        w = 0.15
        point = lambda s, t, x=x, z=z, high=high: (x + (s - 0.5) * 2 * w, z + (t - 0.5) * 2 * high)
        mark = lambda u, v, m=m: m.at(u, v)
        face = lambda u, v, x=x, z=z, high=high: (x + (v - 0.5) * 2 * w, -0.985 + 0 * u, z + (0.5 - u) * 2 * high)
        tablets.append(S.skin(f"Tablet{len(tablets)}", "Bone", face, (0, 1), (0, 1), 0.05, lambda u, v, m=m: -0.012 * m.soft(v, 1 - u), [CLAY, "Bone#7C5238~r1.5~h0"], lambda u, v, m=m: (m.at(v, 1 - u) > 0).astype(int), fine=(70, 60)))
    return _on("UpperTorso", [cape, roll, cord, tablets])


def wenna_skirt():
    """Her long wool skirt, muddy at the hem, and the herbs she picked on the way to the shrine."""
    wool, band, mud, patch = "Cloth#6A6152~s1.5", "Cloth#8C8069~s1.5", "Cloth#4C4436~s1.5", "Cloth#7C6A58~s2"
    ragged = lambda u, v: u > 0.955 - 0.03 * np.abs(np.sin(9 * v * np.pi) + 0.6 * np.sin(23 * v * np.pi))
    ribbon = lambda u: (u > 0.8) & (u < 0.835) | (u > 0.86) & (u < 0.872)
    sewn = lambda u, v: (np.abs(v - 0.4) < 0.03) & (np.abs(u - 0.62) < 0.07)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.32, 1.17), 2.9, 7, [wool, band, mud, patch],
                   lambda u, v: np.where(ragged(u, v), 2, np.where(ribbon(u), 1, np.where(sewn(u, v), 3, 0))), lambda u, v: 0.008 * sewn(u, v) + 0.006 * ribbon(u), train=0.12)
    sash = _band("Sash", 0.13, 0.09, CORD, side=1.075, front=0.61, back=0.61)
    leaf, pale, stem, bloom = "Cloth#5E7446~s1.2", "Cloth#8A9A62~s1.2", "Cloth#6B5A3C~s2", "Cloth#D8CFA8~s1.2"
    x0, y0, z0 = -0.62, -0.78, 0.0
    herbs = []
    for i, (lean, out, long) in enumerate(((-0.24, 0.0, 0.62), (-0.12, 0.09, 0.74), (0.0, 0.02, 0.82), (0.12, 0.1, 0.7), (0.24, 0.0, 0.6))):
        at = lambda d: (x0 + lean * d, y0 - out * d - 0.03 * (i % 2), z0 + 0.12 - long * d)
        herbs.append(S.bar(f"Sprig{i}", "Cloth", [at(0), at(0.35), at(0.65), at(1)], [(0.02, 0.018), (0.035, 0.02), (0.1, 0.035), (0.02, 0.012)], side=(1, 0, 0), square=2, fine_family=pale if i % 2 else leaf, smooth=2))
        for k in range(6):  # small leaves in pairs, seen in the maps only
            d, side = 0.45 + 0.09 * k, -1 if k % 2 else 1
            x, y, z = at(d)
            herbs.append(S.detail(S.bar(f"Leaf{i}{k}", "Cloth", [(x, y - 0.03, z), (x + side * 0.05, y - 0.05, z - 0.06), (x + side * 0.08, y - 0.04, z - 0.13)], [(0.012, 0.006), (0.03, 0.008), (0.004, 0.004)], side=(1, 0, 0), square=2, fine_family=leaf if i % 2 else pale)[1]))
    herbs.append([S.stud((x0 + dx, y0 - 0.14, z0 - dz), 0.035, bloom, 0) for dx, dz in ((-0.1, 0.5), (0.02, 0.62), (0.1, 0.47), (-0.03, 0.4))])
    tie = S.loop("Tie", "Cloth", lambda u: (x0 + 0.075 * np.sin(2 * np.pi * u), y0 - 0.02 + 0.06 * np.cos(2 * np.pi * u), z0 + 0 * u), (0.045, 0.02), 8, 4, side=(0, 0, 1), families=[stem])
    return _on("LowerTorso", [skirt, sash, herbs, tie])


def shoe():
    """A plain turned shoe with a stitched top, for townsfolk who own no boots. The same mesh serves both feet."""
    hide, sole = "Leather#6E4E38~s3~h0.6", "Leather#3A2A20~s4~h0.4"

    def surf(u, v):  # u from under the sole up to the ankle
        a = 2 * np.pi * v
        at = (0, 0.08, 0.16, 0.3, 0.7, 1)
        out = np.interp(u, at, (0.02, 0.52, 0.56, 0.555, 0.53, 0.5))  # drawn in to the leg, or its corners stand out as points when the ankle bends
        toe = 0.13 * np.clip(-np.cos(a), 0, 1) * np.interp(u, at, (0, 1, 1, 0.95, 0.4, 0))
        square = np.interp(u, at, (0.25, 0.25, 0.25, 0.27, 0.4, 0.62))  # the block of the foot runs into a round top
        return out * _round(np.sin(a), square), out * _round(np.cos(a), square) - toe, np.interp(u, at, (-0.15, -0.15, -0.12, -0.06, 0.16, 0.3))
    seam = lambda u, v: _stitch(v * 4, (u - 0.88) * 0.5, 0.01, 0.1)
    return _on("Foot", [S.skin("Shoe", "Leather", surf, (0, 0.08, 0.16, 0.3, 0.7, 1), np.linspace(0, 1, 17), 0.0, lambda u, v: 0.012 * (u < 0.27) + 0.01 * (u > 0.93), [hide, sole, THREAD],
                               lambda u, v: np.where((u < 0.27) | (u > 0.93), 1, np.where(seam(u, v), 2, 0)), fine=(120, 300))])


def haldor():
    """The smith: a scorched leather apron up to the chest, a thick guard on the hammer shoulder, tongs through the strap."""
    hide, dark, burnt, soot = "Leather#A87850~s3~h0.6", "Leather#6A4C38~s4~h0.5", "Leather#4E3A2E~s3~h0.6", "Leather#7E5C42~s3~h0.6"
    half = lambda u: np.interp(u, (0, 0.3, 0.42, 1), (0.5, 0.66, 0.92, 1.0))
    edge = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 2.15, (0.5 - np.abs(v - 0.5)) * 1.8 * half(u))
    scorch = lambda u, v: np.minimum(np.hypot((v - 0.6) * 1.8, (u - 0.72) * 2.1), np.hypot((v - 0.35) * 1.8, (u - 0.5) * 2.1) + 0.06) + 0.03 * np.sin(v * 37 + 4 * np.sin(u * 23)) < 0.16
    sooty = lambda u, v: S.noise(v * 1.8, u * 2.6, 2.2, 7) * 0.7 + S.noise(v * 1.8, u * 2.6, 9, 3) * 0.3 + 0.35 * u > 0.78  # worst low down, where he leans on the hearth
    paint = lambda u, v: np.where(edge(u, v) < 0.05, 1, np.where(_stitch(np.where(np.minimum(u, 1 - u) * 2.15 < (0.5 - np.abs(v - 0.5)) * 1.8 * half(u), v * 1.8, u * 2.15), edge(u, v) - 0.085, 0.009, 0.08), 3, np.where(scorch(u, v), 2, np.where(sooty(u, v), 4, 0))))
    apron = S.skin("Apron", "Leather", _drop(0.62, 2.75, half, out=0.6, wrap=0.12), (0, 0.3, 0.42, 0.7, 1), np.linspace(0, 1, 8), 0.05,
                   lambda u, v: 0.01 * (edge(u, v) < 0.05) + 0.008 * S.noise(v * 9, u * 9, 1, 4), [hide, dark, burnt, THREAD, soot], paint, fine=(320, 240))
    straps = [S.bar(f"Strap{i}", "Leather", [(x * 0.42, -0.63, 0.56), (x * 0.44, -0.6, 0.8), (x * 0.45, -0.3, 0.88), (x * 0.4, 0.3, 0.88), (x * 0.36, 0.59, 0.78), (x * 0.2, 0.6, 0.2), (0, 0.61, -0.2)], [(0.075, 0.018)] * 7, side=(1, 0, 0), fine_family=dark, smooth=2) for i, x in enumerate((-1, 1))]
    belt = S.loop("Belt", "Leather", lambda u: (*_hug(u, 1.035, 0.665, 0.545), -0.42 + 0 * u), (0.1, 0.026), 24, 4, side=(0, 0, 1), square=4, families=[dark])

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
            out = np.interp(u, (0, 0.35, 0.55, 0.7, 1), (0.02, 0.88, 0.985, 1.0, 1.03)) * wide
            return -out * square(np.sin(a)), out * square(np.cos(a)), np.interp(u, (0, 0.35, 0.55, 0.7, 1), (top, top - 0.012, top - 0.07, top - 0.19, low))
        rim = lambda u, v: u > 0.9
        return S.skin(name, "Leather", cap, (0, 0.35, 0.55, 0.7, 1), np.linspace(0, 1, 17), 0.028, lambda u, v: 0.012 * rim(u, v), [hide, dark, THREAD],
                      lambda u, v: np.where(rim(u, v), 1, np.where(_stitch(v * 4, (u - 0.84) * 0.8, 0.01, 0.09), 2, 0)), fine=(80, 260))
    rivets = [S.stud((x, -0.595, 0.2), 0.04, K.BRASS, 0) for x in (-0.35, 0.35)]
    return _on("UpperArm", [lame("Under", 0.54, 0.625, -0.16), lame("Over", 0.575, 0.665, 0.14), rivets])


def haldor_glove():
    """Forge gloves: thick hide to the elbow side of the wrist, black at the fingers. The same mesh serves both hands."""
    hide, dark, soot = "Leather#8E6444~s3~h0.6", "Leather#5E4232~s4~h0.5", "Leather#3E302A~s3~h0.6"

    def surf(u, v):  # u from under the fist up to the cuff
        a = 2 * np.pi * v
        out = np.interp(u, (0, 0.06, 0.12, 0.4, 0.5, 1), (0.02, 0.49, 0.545, 0.545, 0.535, 0.61))
        return out * _round(np.sin(a), 0.3), out * _round(np.cos(a), 0.3), np.interp(u, (0, 0.06, 0.12, 0.4, 0.5, 1), (-0.19, -0.19, -0.14, 0.17, 0.24, 0.66))
    finger = lambda u, v: (u < 0.33) & (np.abs((v * 16) % 1 - 0.5) > 0.44)
    rim = lambda u: u > 0.93
    seam = lambda u, v: _stitch(v * 4.4, (u - 0.89) * 1.1, 0.012, 0.1) | _stitch(v * 4.4, (u - 0.5) * 1.1, 0.012, 0.1)
    black = lambda u, v: u + 0.12 * S.noise(v * 12, u * 6, 1, 5) < 0.28
    glove = S.skin("Glove", "Leather", surf, (0, 0.06, 0.12, 0.4, 0.5, 1), np.linspace(0, 1, 13), 0.05, lambda u, v: 0.02 * rim(u) - 0.02 * finger(u, v), [hide, dark, soot, THREAD],
                   lambda u, v: np.where(rim(u) | finger(u, v), 1, np.where(seam(u, v), 3, np.where(black(u, v), 2, 0))), fine=(200, 420))
    return _on("Hand", [glove])


def isolde():
    """The lady of the keep: a tall fan of a collar, and the household's keys on a chain."""
    silk, lining, gold = "Cloth#6A2835~s1.2~r0.8", "Cloth#C9A66B~s1.2", "Gold~r0.9~h0.1"

    def fan(u, v):  # u up from the shoulders, v round the back from ear to ear
        a = np.pi * (v - 0.5) * 1.22
        u = np.maximum(u, 0)
        r = 0.5 + 0.64 * u ** 0.85  # it grows out of the yoke at the neck, so no gap shows behind
        tall = 0.86 * np.maximum(np.cos(a * 0.72), 0) ** 0.7
        point = 0.05 * np.abs(np.cos(v * 9 * np.pi)) * u ** 3
        return -np.sin(a) * r * 1.12, np.cos(a) * r * 0.98 + 0.02, 0.84 + (tall + point) * u ** 1.15
    ribs = lambda v: np.abs((v * 9) % 1 - 0.5) > 0.46
    rim = lambda u, v: np.minimum(1 - u, np.minimum(v, 1 - v) * 4) < 0.07
    collar = S.skin("Collar", "Cloth", fan, (0, 0.25, 0.6, 1), np.linspace(0, 1, 19), 0.035, lambda u, v: 0.012 * ribs(v) + 0.012 * rim(u, v), [silk, gold, lining],
                    lambda u, v: np.where(rim(u, v) | ribs(v), 1, 0), fine=(120, 420))

    def cape(u, v):  # a short yoke the collar stands on
        a = 2 * np.pi * (0.005 + 0.99 * v)  # the edges meet under the clasp
        c, s = np.sin(a), -np.cos(a)
        sq = lambda k: np.sign(k) * np.abs(k) ** 0.62  # a rounded yoke: no stiff corners at the front
        out = np.interp(u, (0, 0.5, 1), (0.6, 1.06, 1.16))
        return sq(c) * out, sq(s) * out * np.interp(u, (0, 0.5, 1), (0.9, 0.62, 0.6)), np.interp(u, (0, 0.5, 1), (0.92, 0.88, 0.5)) - 0.1 * np.clip(-s, 0, 1) ** 4 * u
    fringe = lambda u, v: (u > 0.62) & (u < 0.86) & (np.abs((v * 26) % 1 - 0.5) < 0.42 * (0.86 - u) / 0.24)
    yoke = S.skin("Yoke", "Cloth", cape, (0, 0.5, 1), np.linspace(0, 1, 17), 0.035, lambda u, v: 0.008 * ((u > 0.92) | fringe(u, v)), [silk, gold], lambda u, v: ((u > 0.92) | fringe(u, v)).astype(int), fine=(220, 1248))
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


def isolde_gown():
    """Her gown: wine silk to the floor, a paler front panel, a gold hem and girdle."""
    silk, panel, gold = "Cloth#6A2835~s1.2~r0.8", "Cloth#96525A~s1.2~r0.8", "Gold~r0.9~h0.1"
    middle = lambda u, v: np.abs(v - 0.5) * 2 / (0.13 + 0.09 * u)  # 1 at the sides of the front panel
    trim = lambda u, v: np.abs(middle(u, v) - 1) < 0.09
    hem = lambda u: (u > 0.965) | (u > 0.845) & (u < 0.857)
    wedge = lambda u, v: (u > 0.875) & (u < 0.945) & (np.abs((v * 42) % 1 - 0.5) < 0.42 * (u - 0.875) / 0.07)
    gilt = lambda u, v: hem(u) | trim(u, v) | wedge(u, v)
    skirt = _skirt("Gown", (1.05, 0.565), (1.33, 1.1), 2.98, 7, [silk, panel, gold], lambda u, v: np.where(gilt(u, v), 2, np.where(middle(u, v) < 1, 1, 0)), lambda u, v: 0.008 * gilt(u, v), train=0.3)
    girdle = _band("Girdle", 0.13, 0.085, "Gold~r0.9~h0.2", side=1.075, front=0.61, back=0.61)
    return _on("LowerTorso", [skirt, girdle])


def isolde_sleeve():
    """A long sleeve that opens from the elbow and falls behind the hand. The same mesh serves both arms."""
    silk, lining, gold = "Cloth#6A2835~s1.2~r0.8", "Cloth#96525A~s1.2~r0.8", "Gold~r0.9~h0.1"

    def surf(u, v):  # u from the elbow down, v round, starting in front
        a, u = 2 * np.pi * v, np.maximum(u, 0)
        back = np.clip(0.5 - 0.5 * np.cos(a), 0, 1)
        out = 0.545 + 0.1 * u ** 1.5
        return -out * _round(np.sin(a), 0.4), -out * _round(np.cos(a), 0.4) + 0.24 * back * u ** 2, 0.5 - u * (0.92 + 0.75 * back ** 2)
    rim = lambda u: (u > 0.93) | (np.abs(u - 0.86) < 0.012)
    return _on("LowerArm", [S.skin("Sleeve", "Cloth", surf, (0, 0.3, 0.65, 1), np.linspace(0, 1, 17), 0.035, lambda u, v: 0.01 * rim(u), [silk, gold, lining], lambda u, v: rim(u).astype(int), fine=(180, 300))])


ITEMS = {"NpcShoe": shoe, "NpcJoe": joe, "NpcJoeTowel": joe_towel, "NpcJoeCuff": joe_cuff, "NpcWenna": wenna, "NpcWennaSkirt": wenna_skirt,
         "NpcHaldor": haldor, "NpcHaldorPad": haldor_pad, "NpcHaldorGlove": haldor_glove,
         "NpcIsolde": isolde, "NpcIsoldeGown": isolde_gown, "NpcIsoldeSleeve": isolde_sleeve}
UNIT_OF = {"NpcShoe": "Foot", "NpcJoe": "LowerTorso", "NpcJoeTowel": "UpperTorso", "NpcJoeCuff": "UpperArm", "NpcWenna": "UpperTorso", "NpcWennaSkirt": "LowerTorso",
           "NpcHaldor": "UpperTorso", "NpcHaldorPad": "UpperArm", "NpcHaldorGlove": "Hand",
           "NpcIsolde": "UpperTorso", "NpcIsoldeGown": "LowerTorso", "NpcIsoldeSleeve": "LowerArm"}
SMALL = {"NpcShoe", "NpcJoeTowel", "NpcJoeCuff", "NpcHaldorPad", "NpcHaldorGlove", "NpcIsoldeSleeve"}
MAP_SIZE = {name: 256 if name in SMALL else 512 for name in ITEMS}
S.CAGE_OF.update({"NpcJoe": 0.09, "NpcWenna": 0.05, "NpcHaldor": 0.05, "NpcHaldorPad": 0.06, "NpcIsolde": 0.05, "NpcWennaSkirt": 0.09, "NpcIsoldeGown": 0.09, "NpcJoeTowel": 0.04, "NpcJoeCuff": 0.05, "NpcHaldorGlove": 0.08, "NpcShoe": 0.08, "NpcIsoldeSleeve": 0.05})  # in shares of the body part
