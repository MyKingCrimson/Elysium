"""The people of Brewham, dressed like Hearthholm and the Gilded Path: full clothes, a role piece, a story detail.

Purpose: Rosamund Hale (landlady; the road fund's two keys), Wat Fenner (brewer in debt), Corrado Vell (factor of House Montefalcor).
Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_gear.py (body frame, belts, skirt), npc_road.py (head frame, belt, pouch).
Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from goods import HIDE_DARK, THREAD, _stitch
from npc_gear import _band, _hug, _on, _round, _skirt
from npc_road import _belt

WORKSHOP = S

OAK, IRON, BRASS = "Timber#C89C62~g~s2", "Iron#8C8880~r1.1~w0.6~h0.2", K.BRASS
WINE, WINE_DARK, SILK = "Cloth#6E2434~s1.4", "Cloth#421622~s1.4", "Cloth#8E2F4C~s0.8~r0.6"


def _box(name: str, family: str, fine: str, at, half) -> list:
    """A block with softened edges."""
    x, y, z = half
    return [forge.place(o, at=at) for o in S.bar(name, family, [(-x, 0, 0), (x, 0, 0)], [(z, y)] * 2, side=(0, 0, 1), square=14, fine_family=fine)]


# --------------------------------------------------------------------------
# Rosamund Hale: hop green and barley, two keys at her belt (the chest itself is stolen in the quest, so she never wears it)
# --------------------------------------------------------------------------
HOP, HOP_DARK, BARLEY, BARLEY_DARK = "Cloth#5C7146~s1.4", "Cloth#3C4C30~s1.4", "Cloth#D9B96C~s1.4", "Cloth#A98842~s1.4"


def rosamund():
    """A barley shawl crossed over the breast and tied behind."""
    def surf(u, v):  # u from the neck down, v from one front corner round the back to the other
        a = 2 * np.pi * (0.06 + 0.88 * v)
        s, c = np.sin(a), -np.cos(a)
        out = np.interp(u, (0, 0.2, 0.42, 1), (0.52, 0.92, 1.1, 1.13))
        low = 0.02 + 0.42 * np.clip(-c, 0, 1) ** 2 - 0.6 * np.clip(c, 0, 1) ** 1.5
        z = np.where(u < 0.42, np.interp(u, (0, 0.2, 0.42), (0.92, 0.88, 0.68)), 0.68 + (low - 0.68) * (u - 0.42) / 0.58)
        fold = 1 + 0.045 * np.cos(v * 14 * np.pi) * u
        return -out * fold * _round(s, 0.5), out * np.interp(u, (0, 0.2, 1), (0.95, 0.68, 0.56)) * fold * _round(c, 0.5), z
    line = lambda u, v: u > 0.9
    ears = lambda u, v: (u > 0.7) & (u < 0.86) & (np.abs((v * 22) % 1 - 0.5) < 0.3 * np.sin(np.pi * np.clip((u - 0.7) / 0.16, 0, 1))) & (np.abs((v * 22) % 1 - 0.5) > 0.03)
    shawl = S.skin("Shawl", "Cloth", surf, (0, 0.2, 0.42, 0.7, 1), np.linspace(0, 1, 23), 0.03, lambda u, v: 0.012 * line(u, v) + 0.006 * ears(u, v), [BARLEY, BARLEY_DARK, HOP_DARK],
                    lambda u, v: np.where(ears(u, v), 2, np.where(line(u, v), 1, 0)), fine=(220, 640))
    ends = [S.bar(f"End{x}", "Cloth", [(x * 0.86, -0.6, 0.7), (x * 0.42, -0.65, 0.46), (x * 0.06, -0.66 - 0.03 * x, 0.26), (-x * 0.32, -0.61 - 0.03 * x, -0.18), (-x * 0.62, -0.56, -0.6), (-x * 0.7, -0.53, -0.86)], [(0.17, 0.03), (0.17, 0.035), (0.12, 0.035), (0.16, 0.03), (0.12, 0.025), (0.1, 0.02)], side=(0.7, 0, 0.7 * x), square=3, fine_family=BARLEY, smooth=2) for x in (-1, 1)]
    knot = S.turned("Knot", "Cloth", [(0, 0.1), (0.1, 0.05), (0.11, -0.03), (0, -0.09)], 8, at=(0, -0.72, 0.17), rot=(90, 0, 0), fine_family=BARLEY)
    return _on("UpperTorso", [shawl, ends, knot])


def rosamund_skirt():
    """A plain work skirt; below it, where few look, the edge of a silk one. At her belt the two keys of the road fund, and a tap for a new cask."""
    under = lambda u: u > 0.955
    worn = lambda u, v: (u > 0.9) & (u < 0.955) & (S.noise(v * 30, u * 9, 1.7, 4) > 0.35)
    tuck = lambda u: (np.abs(u - 0.78) < 0.006) | (np.abs(u - 0.84) < 0.006)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.36, 1.18), 2.86, 7, [HOP, HOP_DARK, SILK, "Cloth#75765A~s1.6"], lambda u, v: np.where(under(u), 2, np.where(worn(u, v), 3, np.where(tuck(u), 1, 0))),
                   lambda u, v: -0.02 * under(u) - 0.008 * tuck(u), train=0.12)
    sash = _band("Sash", 0.13, 0.09, HOP_DARK, side=1.075, front=0.62, back=0.61)
    bright = BRASS  # easy to see against the green
    ring = S.loop("KeyRing", "Iron", lambda u: (0.42 + 0.15 * np.sin(2 * np.pi * u), -0.74, 0.0 + 0.15 * np.cos(2 * np.pi * u)), (0.022, 0.022), 12, 4, families=[bright])
    keys = []
    for i, (x, turn, long) in enumerate(((0.36, 7, 0.62), (0.52, -9, 0.54))):
        bow = S.loop(f"Bow{i}", "Iron", lambda u: (0.095 * np.sin(2 * np.pi * u), 0 * u, -0.07 + 0.085 * np.cos(2 * np.pi * u)), (0.022, 0.026), 10, 4, families=[bright])
        stem = S.bar(f"Stem{i}", "Iron", [(0, 0, -0.14), (0, 0, -long)], [(0.03, 0.028)] * 2, segs=6, square=2, fine_family=bright)
        teeth = [_box(f"Tooth{i}{k}", "Iron", bright, (0.07, 0, -long + 0.04 + 0.11 * k), (0.065, 0.02, 0.035)) for k in range(2 + i % 2)]
        keys.append([forge.place(o, at=(o.location[0] + x, -0.79 - 0.05 * i, o.location[2] - 0.12), rot=(0, turn, 0)) for o in S._flat([bow, stem])])
        for o in S._flat(teeth):
            c, s_ = np.cos(np.radians(turn)), np.sin(np.radians(turn))
            lx, lz = o.location[0], o.location[2]
            keys.append(forge.place(o, at=(x + lx * c + lz * s_, -0.79 - 0.05 * i, -0.12 - lx * s_ + lz * c), rot=(0, turn, 0)))
    tap = [S.turned("Tap", "Timber", [(0, 0.26), (0.07, 0.25), (0.075, 0.1), (0.05, 0.06), (0.06, -0.08), (0.045, -0.3), (0, -0.31)], 8, at=(-0.6, -0.78, -0.2), rot=(0, 5, 0), fine_family=OAK),
           S.bar("Spout", "Timber", [(-0.6, -0.8, -0.2), (-0.6, -1.0, -0.22), (-0.6, -1.03, -0.34)], [(0.045, 0.045), (0.042, 0.042), (0.036, 0.036)], segs=6, square=2, fine_family=OAK),
           S.turned("Peg", "Timber", [(0, 0.09), (0.05, 0.08), (0.05, -0.08), (0, -0.09)], 6, at=(-0.6, -0.86, -0.02), rot=(0, 90, 0), fine_family=OAK)]
    loop = S.bar("Loop", "Leather", [(-0.72, -0.6, 0.06), (-0.69, -0.86, 0.03), (-0.51, -0.86, 0.03), (-0.48, -0.6, 0.06)], [(0.05, 0.014)] * 4, side=(0, 0, 1), fine_family=HIDE_DARK)
    return _on("LowerTorso", [skirt, sash, ring, keys, tap, loop])


# --------------------------------------------------------------------------
# Wat Fenner: third of his name, with the mash paddle on his back and a paper he does not show
# --------------------------------------------------------------------------
APRON, APRON_DARK = "Cloth#C08A4C~s1.6", "Leather#5E4024~s4~h0.4"


def wat():
    """The bib of his apron, three hop cones on it for three Fenners, a kerchief, and the paddle that stirs the mash."""
    def bib(u, v):
        x = (v - 0.5) * 2
        return x * (0.56 + 0.34 * u), -0.55 - 0.05 * (1 - np.abs(x) ** 3), 0.52 - 1.4 * u
    edge = lambda u, v: np.minimum(u * 1.4, 0.55 * (1 - np.abs(v - 0.5) * 2)) < 0.05

    def cone(x, z):  # a hop cone: overlapping scales in the outline of an egg
        inside = (x / 0.62) ** 2 + (z / 1.0) ** 2 < 1
        return inside & (np.abs((z * 3 + 1.6 * np.abs(((x * 2.2 + np.floor(z * 3) * 0.5) % 1) - 0.5)) % 1 - 0.5) < 0.34)
    cones = lambda u, v: sum(((i + 1) * cone(((v - 0.5) * 1.5 - at) / 0.13, (0.42 - u) * 1.4 / 0.17)).astype(int) for i, at in enumerate((-0.34, 0.0, 0.34)))
    front = S.skin("Bib", "Cloth", bib, (0, 0.5, 1), np.linspace(0, 1, 7), 0.035, lambda u, v: 0.01 * edge(u, v) + 0.008 * (cones(u, v) > 0), [APRON, APRON_DARK, "Cloth#7A5C34~s2", "Cloth#DCC98C~s2", "Cloth#5E8038~s2"],
                   lambda u, v: np.where(cones(u, v) > 0, cones(u, v) + 1, np.where(edge(u, v), 1, 0)), fine=(240, 260))
    straps = [S.bar(f"Strap{x}", "Leather", [(x * 0.5, -0.56, 0.48), (x * 0.52, -0.52, 0.78), (x * 0.52, 0, 0.83), (x * 0.5, 0.52, 0.78), (x * -0.2, 0.55, 0.1), (x * -0.86, 0.53, -0.7)], [(0.06, 0.016)] * 6, side=(1, 0, 0), fine_family=APRON_DARK) for x in (-1, 1)]
    scarf = S.loop("Kerchief", "Cloth", lambda u: (0.6 * np.sin(2 * np.pi * u), 0.04 - 0.58 * np.cos(2 * np.pi * u), 0.86 - 0.12 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2), (0.09, 0.09), 12, 5, side=(0, 0, 1), relief=lambda u, v: 0.014 * np.sin(2 * np.pi * (2 * v + 5 * u)), families=[BARLEY])
    # the mash paddle, an oar with holes, slung across his back
    lean = lambda s: (-0.92 + 1.75 * s, 0.68, -1.55 + 2.85 * s)
    shaft = S.bar("Shaft", "Timber", [lean(0.36), lean(0.6), lean(0.86)], [(0.065, 0.06)] * 3, segs=6, square=2, fine_family=OAK)
    grip = S.bar("Grip", "Timber", [(lean(0.86)[0] - 0.17, 0.68, lean(0.86)[2] + 0.105), (lean(0.86)[0] + 0.17, 0.68, lean(0.86)[2] - 0.105)], [(0.045, 0.045)] * 2, segs=6, square=2, fine_family=OAK)
    along, over = np.array([1.75, 2.85]) / np.hypot(1.75, 2.85), np.array([2.85, -1.75]) / np.hypot(1.75, 2.85)
    base = np.array([lean(0.4)[0], lean(0.4)[2]])

    def blade(s, t):  # s from the shaft down to the tip
        half = np.interp(s, (0, 0.15, 0.7, 1), (0.08, 0.34, 0.42, 0.33))
        return tuple(base[k] - along[k] * 1.45 * s + over[k] * half * (t - 0.5) * 2 for k in (0, 1))
    holes = lambda s, t: (np.abs(np.abs(t - 0.5) - 0.2) < 0.1) & (np.abs((s * 4) % 1 - 0.5) < 0.24) & (s > 0.25) & (s < 1)
    oar = S.slab("Oar", "Timber", blade, lambda s, t: 0.05 + 0 * s, (0, 0.15, 0.7, 1), (0, 0.5, 1), fine_thick=lambda s, t: 0.05 - 0.035 * holes(s, t), families=[OAK, "Timber#3E2A1A~s2"], region=lambda s, t: holes(s, t).astype(int), fine=(150, 80))
    for o in oar:
        forge.place(o, at=(0, 0.68, 0))
    sling = S.bar("Sling", "Leather", [(-0.72, 0.56, 0.3), (-0.3, 0.77, 0.02), (0.1, 0.77, -0.24), (0.5, 0.56, -0.5)], [(0.06, 0.016)] * 4, side=(0.5, 0, 0.85), fine_family=APRON_DARK)
    return _on("UpperTorso", [front, straps, scarf, shaft, grip, oar, sling])


def wat_apron():
    """The skirt of the apron, wet with ale, and the corner of a folded paper in the pocket."""
    def fall(u, v):
        x = (v - 0.5) * 2
        return x * (0.94 + 0.08 * u), -(0.6 + 0.12 * u) + 0.12 * np.abs(x) ** 3 * (1 - 0.3 * u) + 0.03 * u * np.cos(v * 5 * np.pi), 0.2 - 1.85 * u
    edge = lambda u, v: np.minimum((1 - u) * 1.8, 0.95 * (1 - np.abs(v - 0.5) * 2)) < 0.06
    wet = lambda u, v: u + 0.12 * S.noise(v * 7, u * 3, 2.1, 5) > 0.82
    pocket = lambda u, v: (np.abs(v - 0.72) < 0.15) & (u > 0.24) & (u < 0.5)
    sewn = lambda u, v: _stitch((v - 0.57) * 1.9, (u - 0.24) * 1.8 - 0.05, 0.012, 0.09) & (u < 0.32) & (np.abs(v - 0.72) < 0.15) | pocket(u, v) & ((np.abs(np.abs(v - 0.72) - 0.143) < 0.006) | (u > 0.487))
    apron = S.skin("Apron", "Cloth", fall, (0, 0.35, 0.7, 1), np.linspace(0, 1, 11), 0.04, lambda u, v: 0.01 * edge(u, v) + 0.014 * pocket(u, v), [APRON, APRON_DARK, "Cloth#94632F~s1.6", THREAD],
                   lambda u, v: np.where(sewn(u, v), 3, np.where(edge(u, v), 1, np.where(wet(u, v), 2, 0))), fine=(260, 280))
    letter = S.slab("Letter", "Cloth", lambda s, t: (0.42 + 0.34 * (t - 0.5) * (1 - 0.8 * s) + 0.05 * s, -0.27 + 0.16 * s), lambda s, t: 0.012 + 0 * s, (0, 1), (0, 1), families=["Cloth#E8DFC8~s1~h0.1"], fine=(60, 50))
    for o in letter:
        forge.place(o, at=(0, -0.7, 0))
    rag = S.bar("Rag", "Cloth", [(-0.62, -0.62, 0.12), (-0.64, -0.75, 0.05), (-0.66, -0.76, -0.4), (-0.62, -0.75, -0.75)], [(0.08, 0.03), (0.1, 0.035), (0.14, 0.03), (0.17, 0.02)], side=(1, 0, 0), square=3, fine_family="Cloth#CFC4A8~s2", smooth=2)
    return _on("LowerTorso", [apron, _belt("Belt", 0.08, "Leather#6A4A30~s3~h0.6", APRON_DARK, 0.09, front=0.67), letter, rag])


# --------------------------------------------------------------------------
# Corrado Vell: wine and cream, a ledger on a chain, a counting frame
# --------------------------------------------------------------------------
CREAM = "Cloth#E2D6BC~s1.2"


def corrado_cap():
    """A soft cap worn to one side, two vine leaves on it."""
    at = (0, 0.3, 0.62, 0.8, 1)

    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, at, (0.01, 0.52, 0.98, 0.96, 0.7))
        z = np.interp(u, at, (0.86, 0.87, 0.74, 0.62, 0.52))
        tip = np.clip(r - 0.5, 0, 1)
        return r * np.sin(a) - 0.2 * tip, r * np.cos(a) + 0.04, z + 0.22 * np.sin(a) * tip - 0.06 * np.exp(-(r / 0.3) ** 2)
    band = lambda u: u > 0.9
    pleat = lambda u, v: 0.02 * np.cos(2 * np.pi * v * 16) * np.clip((u - 0.3) * 2, 0, 1) * (u < 0.9)
    cap = S.skin("Cap", "Cloth", surf, at, np.linspace(0, 1, 19), 0.04, lambda u, v: pleat(u, v) + 0.015 * band(u), [WINE, WINE_DARK], lambda u, v: band(u).astype(int), fine=(160, 420))

    def leaf(name, at_, turn, size, family):
        lobes = lambda t: np.interp(np.abs(t - 0.5) * 2, (0, 0.25, 0.4, 0.62, 0.8, 1), (1, 0.66, 0.86, 0.55, 0.62, 0.3))
        c, s_ = np.cos(turn), np.sin(turn)

        def spot(s, t):
            a = (t - 0.5) * 2 * 2.5
            r = size * s * lobes(t)
            x, z = r * np.sin(a), r * np.cos(a)
            return x * c - z * s_, x * s_ + z * c
        vein = lambda s, t: np.abs((t - 0.5) * 2 * 2.5 - np.round((t - 0.5) * 2 * 2.5 / 1.0) * 1.0) * s < 0.05
        return [forge.place(o, at=at_, rot=(-16, 0, 26)) for o in S.slab(name, "Cloth", spot, lambda s, t: 0.014 + 0 * s, (0.02, 1), (0, 0.2, 0.31, 0.5, 0.69, 0.8, 1), families=[family, "Cloth#C8C08A~s2"], region=lambda s, t: vein(s, t).astype(int), fine=(50, 120))]
    leaves = [leaf("LeafA", (0.42, -0.93, 0.8), -0.25, 0.34, "Cloth#7C8C4A~s1.2"), leaf("LeafB", (0.6, -0.86, 0.8), -1.25, 0.26, "Cloth#A8603A~s1.2")]
    return _on("Head", [cap, leaves])


def corrado_cape():
    """A half cape over one shoulder, a cream collar, a vine worked along the hem."""
    def surf(u, v):  # over his left arm, from the breast round to the back
        a = 2 * np.pi * (0.0 + 0.56 * v) + 0.12
        s, c = np.sin(a), -np.cos(a)
        out = np.interp(u, (0, 0.18, 0.36, 1), (0.5, 0.98, 1.2, 1.32))
        low = -0.3 - 1.1 * np.clip(c + 0.55, 0, 1) ** 0.9
        z = np.where(u < 0.36, np.interp(u, (0, 0.18, 0.36), (0.93, 0.9, 0.7)), 0.7 + (low - 0.7) * (u - 0.36) / 0.64)
        fold = 1 + 0.035 * np.clip((u - 0.3) / 0.7, 0, 1) * np.cos(v * 11 * np.pi)
        return out * fold * _round(s, 0.5), out * np.interp(u, (0, 0.18, 1), (0.95, 0.68, 0.6)) * fold * _round(c, 0.5), z
    rim = lambda u, v: np.minimum((1 - u) * 1.8, np.minimum(v, 1 - v) * 3.6) < 0.06
    wave = lambda v: 0.86 + 0.025 * np.sin(v * 2 * np.pi * 9)
    vine = lambda u, v: np.abs(u - wave(v)) < 0.008
    grape = lambda u, v: ((((v * 18) % 1 - 0.5) / 0.2) ** 2 + ((u - 0.86 - 0.035 * np.sign(np.sin(np.pi * np.floor(v * 18) + 0.5 * np.pi))) / 0.022) ** 2 < 1)
    cape = S.skin("Cape", "Cloth", surf, (0, 0.18, 0.36, 0.65, 1), np.linspace(0, 1, 17), 0.045, lambda u, v: 0.01 * rim(u, v) + 0.006 * (vine(u, v) | grape(u, v)), [WINE, CREAM, WINE_DARK],
                   lambda u, v: np.where(rim(u, v) | vine(u, v) | grape(u, v), 1, 0), fine=(240, 520))
    collar = S.loop("Collar", "Cloth", lambda u: (0.62 * np.sin(2 * np.pi * u), 0.05 - 0.58 * np.cos(2 * np.pi * u), 0.88 - 0.12 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2), (0.1, 0.05), 16, 4, side=(0, 0, 1), relief=lambda u, v: 0.02 * np.sin(2 * np.pi * 24 * u), families=[CREAM])
    cord = S.bar("Cord", "Cloth", [(0.3, -0.7, 0.6), (-0.2, -0.62, 0.42), (-0.7, -0.56, 0.6), (-0.78, -0.4, 0.83)], [(0.03, 0.03)] * 4, segs=5, square=2, fine_family=CREAM, smooth=2)
    clasp = S.turned("Clasp", "Brass", [(0, 0.03), (0.1, 0.02), (0.11, -0.02)], 8, at=(0.3, -0.75, 0.6), rot=(90, 0, 0), fine_family=BRASS, fine_profile=[(0, 0.05), (0.04, 0.04), (0.05, 0.012), (0.08, 0.012), (0.09, 0.03), (0.11, -0.02)])
    return _on("UpperTorso", [cape, collar, cord, clasp])


def corrado_sleeve():
    """The full cream sleeve of a man who never lifts anything, tight at a wine-red cuff. Serves both arms."""
    def surf(u, v):
        out = np.interp(u, (0, 0.12, 0.6, 0.8, 0.86, 1), (0.52, 0.55, 0.6, 0.545, 0.55, 0.555)) * (1 + 0.025 * np.cos(2 * np.pi * v * 9) * np.sin(np.pi * np.clip(u / 0.82, 0, 1)))
        return out * _round(np.sin(2 * np.pi * v), 0.3), out * _round(np.cos(2 * np.pi * v), 0.3), 0.7 - 1.22 * u
    cuff = lambda u: u > 0.82
    sleeve = S.skin("Sleeve", "Cloth", surf, (0, 0.12, 0.6, 0.8, 1), np.linspace(0, 1, 13), 0.0, lambda u, v: 0.012 * cuff(u), [CREAM, WINE, BRASS], lambda u, v: np.where(cuff(u), np.where((np.abs(u - 0.91) < 0.03) & (np.abs((v * 4) % 1 - 0.5) < 0.05), 2, 1), 0), fine=(130, 260))
    return _on("LowerArm", [sleeve])


def corrado_cuff():
    """The top of the sleeve, where it comes out of the short tunic. Serves both arms."""
    ring = lambda u: 0.495 + 0.02 * np.clip(u, 0, 1)
    sleeve = S.skin("Cuff", "Cloth", lambda u, v: (ring(u) * _round(np.sin(2 * np.pi * v), 0.25), ring(u) * _round(np.cos(2 * np.pi * v), 0.25), -0.12 - 0.5 * u), (0, 1), np.linspace(0, 1, 13), 0.0, lambda u, v: 0.008 * np.cos(2 * np.pi * v * 9), [CREAM], fine=(60, 260))
    return _on("UpperArm", [sleeve])


def corrado_belt():
    """The ledger, chained so that no page is ever lost, and the frame he counts on."""
    hide, page = "Leather#6A2A34~s3~h0.4", "Bone#E0D4B4~r1.4~h0.1"
    x, y, z = -0.6, -0.84, -0.56
    book = [_box("Pages", "Bone", page, (x, y, z), (0.24, 0.085, 0.3))]
    book += [_box(f"Cover{d}", "Leather", hide, (x, y + d, z), (0.265, 0.016, 0.325)) for d in (-0.095, 0.095)]
    book += [_box("Spine", "Leather", hide, (x - 0.255, y, z), (0.02, 0.1, 0.325)), _box("Hasp", "Brass", BRASS, (x + 0.2, y, z), (0.075, 0.118, 0.045))]
    corners = [_box(f"Corner{i}", "Brass", BRASS, (x + 0.225 * a, y - 0.112, z + 0.285 * b), (0.045, 0.008, 0.045)) for i, (a, b) in enumerate(((-1, 1), (1, 1), (-1, -1), (1, -1)))]
    mark = S.turned("Diamond", "Brass", [(0, 0.008), (0.1, 0.006), (0.1, -0.012)], 4, squash=0.7, at=(x, y - 0.115, z), rot=(90, 90, 0), fine_family=BRASS)
    chain = [S.loop(f"Link{i}", "Iron", lambda u, i=i: (x + 0.045 * np.sin(2 * np.pi * u) * (i % 2 == 0), y + 0.05 + 0.045 * np.sin(2 * np.pi * u) * (i % 2), z + 0.36 + 0.105 * i + 0.075 * np.cos(2 * np.pi * u)), (0.018, 0.018), 8, 4, side=(0, 1, 0) if i % 2 == 0 else (1, 0, 0), families=["Iron#B8B2A6~r0.9~w0.5~h0.15"]) for i in range(3)]
    # the counting frame: three wires of beads
    cx, cy, cz = 0.58, -0.74, -0.3
    frame = [_box("Top", "Timber", OAK, (cx, cy, cz + 0.27), (0.24, 0.035, 0.03)), _box("Foot", "Timber", OAK, (cx, cy, cz - 0.27), (0.24, 0.035, 0.03))]
    frame += [_box(f"Side{d}", "Timber", OAK, (cx + d, cy, cz), (0.028, 0.035, 0.26)) for d in (-0.22, 0.22)]
    beads = []
    for i, (dz, near) in enumerate(((0.14, 3), (0.0, 1), (-0.14, 2))):
        wire = S.detail(forge.place(forge.lathe(f"Wire{i}", IRON, [(0.008, 0.2), (0.008, -0.2)], 8), at=(cx, cy, cz + dz), rot=(0, 90, 0)))
        beads.append(wire)
        for k, d in enumerate([-0.165 + 0.062 * j for j in range(near)] + [0.165 - 0.062 * j for j in range(4 - near)]):
            beads += S.turned(f"Bead{i}{k}", "Bone", [(0, 0.028), (0.052, 0), (0, -0.028)], 5, at=(cx + d, cy, cz + dz), rot=(0, 90, 0), fine_family="Cloth#7A2436~s0.5~r0.6" if k % 2 else page, fine_profile=[(0.01, 0.028), (0.045, 0.016), (0.052, 0), (0.045, -0.016), (0.01, -0.028)])
    hook = S.bar("Hook", "Leather", [(cx, -0.58, 0.14), (cx, -0.7, 0.1), (cx, cy, cz + 0.27)], [(0.045, 0.014)] * 3, side=(1, 0, 0), fine_family=HIDE_DARK)
    sash = S.loop("Sash", "Cloth", lambda u: (*_hug(u, 1.035, 0.565, 0.55), 0.32 + 0 * u), (0.37, 0.03), 24, 4, side=(0, 0, 1), square=6, families=[CREAM],
                  relief=lambda u, v: 0.008 * np.sin(2 * np.pi * 5 * v))  # wound broad, over the belt line of the drawn tunic
    return _on("LowerTorso", [sash, book, corners, mark, chain, frame, beads, hook])


ITEMS = {"NpcRosamund": rosamund, "NpcRosamundSkirt": rosamund_skirt, "NpcWat": wat, "NpcWatApron": wat_apron,
         "NpcCorradoCap": corrado_cap, "NpcCorradoCape": corrado_cape, "NpcCorradoBelt": corrado_belt,
         "NpcCorradoSleeve": corrado_sleeve, "NpcCorradoCuff": corrado_cuff}
UNIT_OF = {"NpcRosamund": "UpperTorso", "NpcRosamundSkirt": "LowerTorso", "NpcWat": "UpperTorso", "NpcWatApron": "LowerTorso",
           "NpcCorradoCap": "Head", "NpcCorradoCape": "UpperTorso", "NpcCorradoBelt": "LowerTorso", "NpcCorradoSleeve": "LowerArm", "NpcCorradoCuff": "UpperArm"}
MAP_SIZE = {name: 256 if name in ("NpcCorradoSleeve", "NpcCorradoCuff") else 512 for name in ITEMS}
S.CAGE_OF.update({name: {"Head": 0.05, "UpperTorso": 0.05, "LowerTorso": 0.09, "LowerArm": 0.05, "UpperArm": 0.05}[part] for name, part in UNIT_OF.items()})  # in shares of the body part
S.CAGE_OF["NpcRosamund"] = 0.08  # the ties run under the shawl's edge
S.CAGE_OF["NpcCorradoBelt"] = 0.14  # the sash is wound high above the hips
