"""The people of Astorre, dressed like Hearthholm and the Gilded Path: full clothes, a role piece, a story detail.

Purpose: Bram Tolliver (founded a mining guild on the plain), Gunnhild Ashdelve (dwarven smith), Orrin Vael (reads for the
throne), an Aesir trader down from the Fringe. Quest rule: nobody carries ore from the seam, the report or the agreement.
Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_gear.py, npc_road.py, npc_brewham.py, npc_vessina.py, npc_auramvale.py.
Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from npc_brewham import _box
from npc_gear import _band, _on, _round, _skirt
from npc_road import _belt, _head, _pouch
from npc_vessina import _cape, _collar, _hem, _sash

WORKSHOP = S

BRASS = K.BRASS
COPPER_METAL = "Brass#C0703E~r0.7~h0.2"

# --------------------------------------------------------------------------
# Bram Tolliver: verdigris and copper, all of it bought this year
# --------------------------------------------------------------------------
VERDIGRIS, VERDIGRIS_DARK, WHEAT = "Cloth#4E9484~s1.2", "Cloth#2E5C54~s1.2", "Cloth#E2CE98~s1.3"


def tolliver_hat():
    """A miner's hard hat of boiled leather with a stub of candle, kept because it is where he started."""
    at = (0, 0.25, 0.5, 0.72, 0.78, 1)

    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, at, (0.01, 0.42, 0.68, 0.74, 0.78, 0.96))
        z = np.interp(u, at, (1.02, 0.96, 0.74, 0.44, 0.4, 0.34)) - 0.05 * np.clip(-np.cos(a), 0, 1) * np.clip(u - 0.7, 0, 1)
        return r * np.sin(a), r * np.cos(a), z
    rib = lambda u, v: (np.abs((v * 4) % 1 - 0.5) > 0.465) & (u < 0.72)
    hat = S.skin("Hat", "Leather", surf, at, np.linspace(0, 1, 17), 0.045, lambda u, v: 0.016 * rib(u, v) + 0.01 * (u > 0.94), ["Leather#A8764A~s3~h0.4", "Leather#6A4630~s3~h0.4"], lambda u, v: (rib(u, v) | (u > 0.94)).astype(int), fine=(170, 380))
    dish = S.turned("Dish", "Brass", [(0, 0.02), (0.12, 0.04), (0.12, 0.0), (0, -0.03)], 8, at=(0, -0.84, 0.66), fine_family=COPPER_METAL)
    arm = S.bar("DishArm", "Brass", [(0, -0.6, 0.7), (0, -0.8, 0.63)], [(0.03, 0.02)] * 2, segs=4, square=3, fine_family=COPPER_METAL)
    candle = S.turned("Candle", "Bone", [(0, 0.17), (0.055, 0.15), (0.06, 0.0)], 7, at=(0, -0.84, 0.67), fine_family="Bone#F1E4C2~r0.7~h0.1", fine_profile=[(0, 0.16), (0.03, 0.15), (0.045, 0.17), (0.06, 0.13), (0.06, 0.0)])
    return _on("Head", [hat, dish, arm, candle])


def tolliver():
    """A guildmaster's coat with copper edges, the badge of the Copper Plain, and a surveyor's level across the back."""
    def surf(u, v):
        a = 2 * np.pi * (0.06 + 0.88 * v)
        s, c = np.sin(a), -np.cos(a)
        out = np.interp(u, (0, 0.14, 0.3, 1), (0.56, 0.94, 1.05, 1.07))
        deep = np.interp(u, (0, 0.14, 0.3, 1), (0.9, 0.63, 0.54, 0.55))
        return -out * _round(s, 0.42), out * deep * _round(c, 0.42), np.interp(u, (0, 0.14, 0.3, 1), (0.92, 0.88, 0.7, -0.86))
    coat = S.skin("Coat", "Cloth", surf, (0, 0.14, 0.3, 1), np.linspace(0, 1, 21), 0.04, lambda u, v: 0.01 * _hem(u, v, 0.035, 2.2), [VERDIGRIS, "Cloth#C27A44~s1.2"], lambda u, v: _hem(u, v, 0.035, 2.2).astype(int), fine=(220, 620))
    collar = _collar("Collar", [VERDIGRIS_DARK, "Cloth#C27A44~s1.2"], 0.1, 0.12, gap=0.09)
    scarf = [S.bar("Cravat", "Cloth", [(0, -0.56, 0.82), (0, -0.66, 0.62), (0, -0.6, 0.3)], [(0.12, 0.06), (0.17, 0.05), (0.1, 0.016)], side=(1, 0, 0), square=2.6, fine_family=WHEAT, smooth=2)]

    def ear(u, v):  # the badge: a pick standing in a wheat field
        x, z = u * np.sin(2 * np.pi * v), u * np.cos(2 * np.pi * v)
        shaft = (np.abs(x) < 0.05) & (np.abs(z) < 0.62)
        head = (np.abs(z - 0.42 + 0.45 * x ** 2) < 0.08) & (np.abs(x) < 0.55)
        corn = (z < -0.1) & (np.abs((x * 7) % 1 - 0.5) < 0.16) & (np.abs(x) > 0.1) & (z > -0.62)
        return shaft | head | corn
    badge = S.skin("Badge", "Brass", lambda u, v: (0.62 - 0.21 * u * np.sin(2 * np.pi * v), -0.63 - 0.04 * (1 - u ** 2), 0.28 + 0.21 * u * np.cos(2 * np.pi * v)), (0, 1), np.linspace(0, 1, 11), 0.035, lambda u, v: np.where(u > 0.86, 0.016, np.where(ear(u, v), 0.014, 0)), [COPPER_METAL, "Cloth#2E5C54~s1"], lambda u, v: ((u < 0.86) & ~ear(u, v)).astype(int), fine=(90, 200))
    pole = "Bone#C69A62~s2~r1.4"
    legs = [S.bar(f"Leg{i}", "Timber", [(-0.95 + d, 0.68 + e, -1.0), (0.62 + d * 0.4, 0.74, 1.12)], [(0.04, 0.035)] * 2, segs=5, square=3, fine_family=pole) for i, (d, e) in enumerate(((0, 0), (0.17, 0.06), (0.08, 0.14)))]
    level = [S.turned("LevelTube", "Brass", [(0, 0.34), (0.085, 0.34), (0.085, -0.34), (0, -0.34)], 8, at=(0.72, 0.76, 1.24), rot=(0, 90, 0), fine_family=COPPER_METAL, fine_profile=[(0, 0.33), (0.07, 0.34), (0.1, 0.34), (0.1, 0.24), (0.08, 0.23), (0.08, -0.23), (0.1, -0.24), (0.1, -0.34), (0, -0.34)]),
             S.turned("LevelHead", "Brass", [(0, 0.06), (0.1, 0.05), (0.13, -0.07), (0, -0.07)], 8, at=(0.66, 0.74, 1.14), fine_family=COPPER_METAL)]
    strap = S.bar("LevelStrap", "Leather", [(-0.5, 0.72, -0.4), (-1.05, 0.3, -0.3), (-1.06, -0.4, -0.2), (-0.3, -0.62, 0.2), (0.4, -0.62, 0.7), (0.5, 0.1, 0.92), (0.44, 0.7, 0.75)], [(0.055, 0.018)] * 7, side=(0.5, 0, -0.85), fine_family="Leather#8A5E3E~s3~h0.5", follow=True)
    return _on("UpperTorso", [coat, collar, scarf, badge, legs, level, strap])


def tolliver_belt():
    """The coat's skirts, a full purse, and a gilded pick so new that it has never touched rock."""
    def surf(u, v):
        a = 2 * np.pi * (0.1 + 0.8 * v)
        grow = np.maximum(u, 0) ** 0.8
        return -(1.07 + 0.14 * grow) * _round(np.sin(a), 0.32), -(0.585 + 0.2 * grow) * _round(np.cos(a), 0.32), 0.16 - 0.95 * u
    skirts = S.skin("Skirts", "Cloth", surf, (0, 0.3, 1), np.linspace(0, 1, 19), 0.04, lambda u, v: 0.01 * _hem(u, v, 0.05, 2.4), [VERDIGRIS, "Cloth#C27A44~s1.2"], lambda u, v: _hem(u, v, 0.05, 2.4).astype(int), fine=(110, 560))
    gilt = "Brass#E0B860~r0.5~h0.05"
    pick = [S.bar("PickHaft", "Timber", [(-0.56, -0.86, 0.2), (-0.5, -0.94, -0.86)], [(0.04, 0.045)] * 2, segs=6, square=2.4, fine_family="Bone#8A4E30~s2~r0.8"),
            S.bar("PickHead", "Brass", [(-0.98, -0.88, 0.02), (-0.78, -0.86, 0.17), (-0.56, -0.855, 0.22), (-0.34, -0.86, 0.17), (-0.16, -0.88, 0.04)], [(0.01, 0.012), (0.045, 0.045), (0.07, 0.065), (0.045, 0.045), (0.035, 0.012)], side=(0, 0, 1), segs=5, square=3, fine_family=gilt, follow=True)]
    loop = S.bar("PickLoop", "Leather", [(-0.68, -0.66, 0.05), (-0.62, -0.97, -0.02), (-0.44, -0.97, -0.02), (-0.4, -0.66, 0.05)], [(0.05, 0.014)] * 4, side=(0, 0, 1), fine_family="Leather#6A4630~s3~h0.5")
    return _on("LowerTorso", [skirts, _belt("Belt", 0.12, "Leather#8A5E3E~s3~h0.6", "Leather#4A3626~s4~h0.5", 0.12, front=0.61), pick, loop, _pouch("Purse", (0.6, -0.86, -0.22), 0.21, 0.27, "Leather#A8764A~s3~h0.5")])


# --------------------------------------------------------------------------
# Gunnhild Ashdelve: slate blue and garnet, and a bar of every metal she will work
# --------------------------------------------------------------------------
SLATE, SLATE_DARK, GARNET = "Leather#6E8494~s3~h0.4", "Leather#46545E~s3~h0.4", "Cloth#9C3E44~s1.3"


def gunnhild():
    """A sledge on her back as tall as the counter she leans it on; a bandolier of proof bars, one of each metal."""
    top = 0.52

    def bib(u, v):
        x = (v - 0.5) * 2
        return x * (0.5 + 0.34 * np.clip(u, 0, 1) ** 1.5), -0.55 - 0.025 * (1 - x ** 2), top - 1.36 * u
    stitch = lambda u, v: ((np.abs(np.abs(v - 0.5) - 0.44) < 0.008) | (np.abs(u - 0.05) < 0.006)) & (np.abs((u * 30 + v * 30) % 1 - 0.5) < 0.3)
    burn = lambda u, v: S.noise(u * 5, v * 5, 1.0, 5) > 0.62
    apron = S.skin("Bib", "Leather", bib, (0, 1), np.linspace(0, 1, 5), 0.05, lambda u, v: 0.008 * stitch(u, v), [SLATE, SLATE_DARK, GARNET], lambda u, v: np.where(stitch(u, v), 2, burn(u, v).astype(int)), fine=(200, 200))
    halter = [S.bar(f"Halter{x}", "Leather", [(x * 0.42, -0.58, 0.46), (x * 0.5, -0.5, 0.82), (x * 0.5, 0.1, 0.88), (x * 0.3, 0.55, 0.6), (-x * 0.55, 0.56, -0.7)], [(0.07, 0.02)] * 5, side=(1, 0, 0), fine_family=SLATE_DARK, follow=True) for x in (-1, 1)]
    line = lambda t: np.array([-0.78 + 1.6 * t, -0.65, 0.66 - 1.2 * t])
    sling = S.bar("ProofBelt", "Leather", [(-0.8, 0.1, 0.9), (-0.8, -0.46, 0.84), tuple(line(0.04)), tuple(line(0.5)), tuple(line(1)), (1.05, -0.2, -0.68), (1.0, 0.5, -0.5), (-0.2, 0.62, 0.4), (-0.76, 0.5, 0.82)], [(0.1, 0.02)] * 9, side=(0.6, 0, 0.8), fine_family="Leather#8A6242~s3~h0.5", follow=True)
    metals = ("Bone#8E9196~r0.5~h0.1", COPPER_METAL, "Bone#D8D4CC~r0.35~h0.05", "Brass#D8A84A~r0.5~h0.1", "Bone#A8505A~r0.4~h0.1", "Bone#6E9A84~r0.45~h0.1", "Bone#A9C4D8~r0.4~h0.1")
    bars = []
    for i, metal in enumerate(metals):
        x, y, z = line(0.12 + 0.125 * i)
        bars.append([forge.place(o, at=(x, y - 0.045, z), rot=(0, 53, 0)) for o in S._flat(_box(f"Proof{i}", "Iron", metal, (0, 0, 0), (0.15, 0.035, 0.042)))])
    haft = S.bar("SledgeHaft", "Timber", [(0.72, 0.74, -1.5), (-0.5, 0.82, 1.0)], [(0.06, 0.055)] * 2, segs=6, square=2.4, fine_family="Bone#A87C50~s2~r1.3")
    lean = np.degrees(np.arctan2(1.22, 2.5))
    head = [forge.place(o, at=(-0.56, 0.84, 1.12), rot=(0, -lean, 0)) for o in S._flat([
        S.bar("SledgeHead", "Iron", [(-0.46, 0, 0), (-0.44, 0, 0), (0.44, 0, 0), (0.46, 0, 0)], [(0.23, 0.23), (0.25, 0.25), (0.25, 0.25), (0.23, 0.23)], side=(0, 1, 0), segs=4, square=14, fine_family="Bone#77797E~r0.9~h0.2"),
        S.bar("Wedge", "Iron", [(0, 0, 0.23), (0, 0, 0.27)], [(0.09, 0.075)] * 2, side=(1, 0, 0), segs=4, square=5, fine_family="Bone#A87C50~s2~r1.3")])]
    ring = S.loop("BackRing", "Leather", lambda u: (0.05 + 0.16 * np.sin(2 * np.pi * u), 0.74 + 0.13 * np.cos(2 * np.pi * u), -0.1 + 0 * u), (0.05, 0.02), 9, 4, side=(0, 0, 1), square=5, families=[SLATE_DARK])
    return _on("UpperTorso", [apron, halter, sling, bars, haft, head, ring])


def gunnhild_apron():
    """The apron split for kneeling at the anvil, chalk marks where she measures; a maker's stamp older than the city on a thong."""
    def half(side):
        def surf(u, v):
            x = side * (0.03 + (0.86 + 0.06 * u) * v)
            return x, -0.62 - 0.13 * np.sin(np.pi * 0.5 * np.clip(u * 1.2, 0, 1)) + 0.1 * v ** 3, 0.1 - 1.75 * u - 0.06 * np.sin(np.pi * v)
        chalk = lambda u, v: (np.abs((u * 14) % 1 - 0.5) < 0.05) & (v > 0.72) & (v < np.where(np.floor(u * 14) % 5 == 0, 0.95, 0.84)) & (u < 0.8) & (u > 0.08)
        edge = lambda u, v: (u > 0.95) | (np.minimum(v, 1 - v) < 0.035)
        return S.skin(f"Half{side}", "Leather", surf, (0, 0.35, 1), np.linspace(0, 1, 4), 0.045, lambda u, v: 0.008 * edge(u, v), [SLATE, SLATE_DARK, "Bone#E9E3D2~r1.5~h0.1"], lambda u, v: np.where(edge(u, v), 1, np.where(chalk(u, v) & (side > 0), 2, 0)), fine=(220, 130))
    sash = _band("Sash", 0.12, 0.12, GARNET, side=1.075, front=0.66, back=0.61)
    thong = S.bar("Thong", "Cloth", [(-0.5, -0.68, 0.14), (-0.5, -0.8, 0.0), (-0.5, -0.84, -0.18)], [(0.016, 0.016)] * 3, segs=4, square=2, fine_family="Cloth#4A3A30~s2")
    wedge = lambda x, z: (np.abs(x) < 0.32 * np.clip(z + 0.1, 0, 1)) & (z < 0.62) | ((np.abs(z + 0.42) < 0.12 * np.clip(1 - np.abs(x) / 0.6, 0, 1) + 0.02) & (np.abs(x) < 0.6))
    at = lambda u, v: ((v - 0.5) * 2, 1 - 2 * u)
    stamp = S.skin("Stamp", "Iron", lambda u, v: (-0.5 + (v - 0.5) * 0.34, -0.86 - 0.0 * u, -0.2 - 0.42 * u), (0, 1), np.linspace(0, 1, 3), 0.07, lambda u, v: np.where(wedge(*at(u, v)), -0.03, 0.006 * S.noise(u * 9, v * 9, 1.0, 2)), ["Bone#5E7A70~r1.2~h0.5", "Bone#2E3A36~r1.4~h0.3"], lambda u, v: wedge(*at(u, v)).astype(int), fine=(90, 80))
    return _on("LowerTorso", [half(-1), half(1), sash, thong, stamp])


# --------------------------------------------------------------------------
# Orrin Vael: dusk violet and parchment, with everything he is allowed to read on his back
# --------------------------------------------------------------------------
VIOLET, VIOLET_DARK, PARCHMENT = "Cloth#6E5C80~s1.2", "Cloth#463A54~s1.2", "Bone#E6D6AE~r1.3~h0.15"


def orrin():
    """A scholar's tabard and a frame of rolled stone rubbings. One roll is tied shut with the throne's own ribbon."""
    def front(side):
        def surf(u, v):
            x = (v - 0.5) * 2
            return x * (0.66 + 0.1 * u), side * (0.55 + 0.025 * (1 - x ** 2)), 0.8 - 1.7 * u
        edge = lambda u, v: np.abs(v - 0.5) > 0.44
        script = lambda u, v: edge(u, v) & (np.abs((u * 26) % 1 - 0.5) < 0.18) & (np.abs(np.abs(v - 0.5) - 0.47) < 0.016)
        return S.skin(f"Tabard{side}", "Cloth", surf, (0, 1), np.linspace(0, 1, 5), 0.035, lambda u, v: 0.008 * edge(u, v), [VIOLET, VIOLET_DARK, "Cloth#CDB27A~s2"], lambda u, v: np.where(script(u, v), 2, edge(u, v).astype(int)), fine=(220, 160))
    yoke = _cape("Yoke", [VIOLET_DARK, "Cloth#CDB27A~s2"], 0.06, 0.88, 1.08, 0.42, 0.3, deep=0.6, ranks=19, folds=3, paint=lambda u, v: _hem(u, v, 0.05).astype(int), relief=lambda u, v: 0.008 * _hem(u, v, 0.05))
    frame = "Bone#8E6A46~s2~r1.2"
    rack = [S.bar(f"Post{x}", "Timber", [(x * 0.62, 0.68, -0.95), (x * 0.62, 0.7, 1.25)], [(0.04, 0.04)] * 2, segs=4, square=5, fine_family=frame) for x in (-1, 1)]
    rack += [S.bar(f"Rung{i}", "Timber", [(-0.66, 0.7, z), (0.66, 0.7, z)], [(0.035, 0.035)] * 2, segs=4, square=5, fine_family=frame) for i, z in enumerate((-0.85, 1.1))]
    rolls = []
    for i, (x, y, r, low, high) in enumerate(((-0.42, 0.92, 0.16, -0.8, 1.5), (-0.1, 0.9, 0.14, -0.8, 1.22), (0.16, 0.94, 0.17, -0.8, 1.72), (0.48, 0.9, 0.13, -0.8, 1.36), (0.02, 1.16, 0.13, -0.8, 1.05))):
        mid, half = (low + high) / 2, (high - low) / 2
        rolls.append(S.turned(f"Roll{i}", "Bone", [(0, half - 0.03), (r, half), (r, -half), (0, -half)], 8, at=(x, y, mid), fine_family=(PARCHMENT, "Bone#D2BE92~r1.4~h0.2")[i % 2], fine_profile=[(0, half - 0.09), (r * 0.3, half - 0.09), (r * 0.34, half - 0.01), (r * 0.55, half - 0.01), (r * 0.6, half - 0.07), (r * 0.78, half - 0.07), (r * 0.82, half), (r, half), (r, -half), (0, -half)]))
    ties = [S.loop(f"RackTie{i}", "Cloth", lambda u, z=z: (0.03 + 0.66 * _round(np.sin(2 * np.pi * u), 0.75), 0.95 + 0.36 * _round(np.cos(2 * np.pi * u), 0.75), z + 0 * u), (0.04, 0.022), 14, 4, side=(0, 0, 1), square=4, families=["Leather#6A4A30~s3~h0.5"]) for i, z in enumerate((-0.5, 0.55))]
    ribbon = [S.detail(forge.place(forge.lathe("ThroneRibbon", "Cloth#B8433E~s1.3", [(0.17, 0.05), (0.19, 0.045), (0.19, -0.045), (0.17, -0.05)], 24), at=(0.16, 0.94, 1.38))), S.turned("ThroneSeal", "Bone", [(0, 0.05), (0.1, 0.03), (0.11, -0.02)], 8, at=(0.16, 1.13, 1.38), rot=(-90, 0, 0), fine_family="Bone#B8433E~r0.6~h0.1")]
    straps = [S.bar(f"PackStrap{x}", "Leather", [(x * 0.62, 0.66, 0.5), (x * 0.68, 0.3, 0.9), (x * 0.68, -0.4, 0.87), (x * 0.76, -0.62, 0.4), (x * 0.98, -0.5, -0.2), (x * 1.04, 0.2, -0.4), (x * 0.62, 0.66, -0.5)], [(0.06, 0.018)] * 7, side=(1, 0, 0), fine_family="Leather#8A6242~s3~h0.5", follow=True) for x in (-1, 1)]
    return _on("UpperTorso", [front(-1), front(1), yoke, rack, rolls, ties, ribbon, straps])


def orrin_loupe():
    """His reading glass, pushed up on its strap: both eyes stay free, because his face is his only answer."""
    lift = lambda a: np.interp(np.abs(a), (0, 50, 80, 180), (0.03, 0.03, 0.045, 0.1))
    pol = lambda a: np.interp(np.abs(a), (0, 60, 180), (60, 66, 82))

    def ring(u):
        a = (u - 0.5) * 360
        return _head(a, pol(a), lift(a))
    strap = S.loop("LoupeStrap", "Leather", ring, (0.045, 0.014), 20, 4, side=(0, 0, 1), square=5, families=["Leather#5E4630~s4~h0.4"])
    at = np.array(_head(-19, 57, 0.075))
    out = np.array((-0.3, -0.85, 0.45)) / np.linalg.norm((-0.3, -0.85, 0.45))
    right = np.cross((0, 0, 1), out) / np.linalg.norm(np.cross((0, 0, 1), out))
    up = np.cross(out, right)
    rim = S.loop("LoupeRim", "Brass", lambda u: tuple(at[k] + 0.15 * (np.sin(2 * np.pi * u) * right[k] + np.cos(2 * np.pi * u) * up[k]) for k in range(3)), (0.026, 0.034), 14, 6, side=tuple(out), families=[BRASS])
    glass = S.skin("LoupeGlass", "Bone", lambda u, v: tuple(at[k] + 0.14 * u * (-np.sin(2 * np.pi * v) * right[k] + np.cos(2 * np.pi * v) * up[k]) + (0.012 + 0.018 * (1 - u * u)) * out[k] for k in range(3)),
                   (0.02, 1), np.linspace(0, 1, 13), 0.02, None, ["Bone#A9BBB8~r0.25~h0.05"])
    return _on("Head", [strap, rim, glass])


def orrin_skirt():
    """A scholar's gown to the shins, charcoal at the cuffs of it; the reading glass and a bag of rubbing chalk."""
    smear = lambda u, v: (S.noise(u * 7, v * 22, 1.0, 8) > 0.45) & (np.abs(v - 0.5) < 0.2) & (u > 0.2) & (u < 0.6)
    hem = lambda u: (u > 0.88) & (u < 0.91) | (u > 0.96)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.31, 1.2), 2.5, 7, [VIOLET, "Cloth#CDB27A~s2", VIOLET_DARK], lambda u, v: np.where(hem(u), 1, np.where(smear(u, v), 2, 0)), lambda u, v: 0.006 * hem(u), train=0.1)
    sash = _sash("Sash", "Cloth#CDB27A~s1.4", 0.24, 0.22, side=1.06, front=0.6, back=0.6)
    lens = [S.loop("LensRim", "Brass", lambda u: (0.58 + 0.17 * np.sin(2 * np.pi * u), -0.85 + 0 * u, -0.5 + 0.17 * np.cos(2 * np.pi * u)), (0.03, 0.026), 12, 5, side=(0, 1, 0), families=[BRASS]),
            S.turned("Lens", "Iron", [(0, 0.03), (0.15, 0.0), (0, -0.03)], 10, at=(0.58, -0.85, -0.5), rot=(90, 0, 0), fine_family="Gem#BCD6DC~s0.1~h0"),
            S.bar("LensHandle", "Timber", [(0.58, -0.85, -0.33), (0.58, -0.82, 0.02)], [(0.03, 0.03), (0.042, 0.042)], segs=6, square=2, fine_family="Bone#6A4630~s2~r0.9"),
            S.bar("LensCord", "Cloth", [(0.52, -0.63, 0.14), (0.58, -0.76, 0.1), (0.58, -0.82, 0.0)], [(0.018, 0.018)] * 3, segs=4, square=2, fine_family="Cloth#CDB27A~s2")]
    return _on("LowerTorso", [skirt, sash, lens, _pouch("Chalk", (-0.6, -0.86, -0.24), 0.19, 0.25, "Cloth#B8AE9A~s1.6")])


# --------------------------------------------------------------------------
# An Aesir trader: white fur, frost blue, and one shoulder short
# --------------------------------------------------------------------------
FUR, FUR_DARK, FROST, HIDE = "Cloth#E6E2D8~s2.2", "Cloth#A9A498~s2.2", "Cloth#7FA6BE~s1.3", "Leather#8E7256~s3~h0.5"


def haggler():
    """A mantle of winter fur over one shoulder; on the other the empty harness where a troll's shoulder used to sit."""
    tuft = lambda u, v: np.sin(2 * np.pi * (v * 15 + 0.5 * (np.floor(u * 5) % 2))) * np.sin(np.pi * ((u * 5) % 1))
    mantle = S.skin("Mantle", "Cloth", lambda u, v: _fur_side(u, v), (0, 0.18, 0.4, 0.7, 1), np.linspace(0, 1, 15), 0.09, lambda u, v: 0.03 * tuft(u, v), [FUR, FUR_DARK], lambda u, v: ((u * 5) % 1 > 0.93 - 0.1 * np.abs(np.sin(np.pi * v * 30))).astype(int), fine=(220, 420))
    ruff = S.loop("Ruff", "Cloth", lambda u: (0.88 * np.sin(2 * np.pi * u), 0.04 - 0.66 * _round(np.cos(2 * np.pi * u), 0.8), 0.9 - 0.27 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2), (0.17, 0.16), 16, 6, side=(0.2, 0, 1), relief=lambda u, v: 0.03 * np.sin(2 * np.pi * (15 * u + 1 * v)) * np.sin(2 * np.pi * (2 * v + 5 * u)), families=[FUR])
    toggle = S.turned("Toggle", "Bone", [(0, 0.2), (0.045, 0.16), (0.055, 0), (0.045, -0.16), (0, -0.2)], 6, at=(0.0, -0.78, 0.46), rot=(0, 78, 0), fine_family="Bone#CDB48A~r1.1~h0.4")
    harness = [S.bar(f"Harness{i}", "Leather", path, [(0.08, 0.02)] * len(path), side=side, fine_family=HIDE, follow=True) for i, (path, side) in enumerate((
        ([(-0.1, -0.6, 0.3), (-0.62, -0.6, 0.1), (-1.04, -0.42, -0.06), (-1.06, 0.4, -0.06), (-0.5, 0.6, 0.12), (0.1, 0.6, 0.3)], (0, 0, 1)),
        ([(-0.66, -0.67, -0.7), (-0.68, -0.66, 0.5), (-0.7, -0.47, 0.88), (-0.7, 0.45, 0.86), (-0.68, 0.6, 0.5), (-0.66, 0.6, -0.6)], (1, 0, 0))))]
    return _on("UpperTorso", [mantle, ruff, toggle, harness])


def _fur_side(u, v):
    """The mantle's sheet: from the neck out over the character's left shoulder, front to back."""
    a = np.pi * (0.02 + 0.96 * v)
    s, c = np.sin(a), -np.cos(a)
    out = np.interp(u, (0, 0.18, 0.4, 1), (0.5, 0.98, 1.36, 1.5))
    low = -0.35 - 0.5 * np.clip(c * 0.5 + 0.5, 0, 1)
    z = np.where(u < 0.4, np.interp(u, (0, 0.18, 0.4), (0.96, 0.95, 0.74)), 0.74 + (low - 0.74) * (u - 0.4) / 0.6)
    z = z - 0.24 * np.clip(-c, 0, 1) ** 2 * np.clip(1 - u / 0.5, 0, 1)  # lower in front: the mouth stays free when they look down
    deep = np.interp(u, (0, 0.18, 0.4, 1), (0.6, 0.62, 0.68, 0.76))
    return out * _round(s, 0.5) - 0.16, deep * _round(c, 0.5), z


def haggler_empty():
    """The empty bracket on the arm: four studs, a strap, a paler square of skin's worth of leather. Right arm only."""
    pad = S.skin("Pad", "Leather", lambda u, v: (-0.565 - 0.0 * u, (v - 0.5) * 0.8, 0.56 - 0.62 * u), (0, 1), (0, 0.5, 1), 0.05, lambda u, v: 0.01 * ((np.abs(v - 0.5) > 0.42) | (np.abs(u - 0.5) > 0.42)), [HIDE, "Leather#C2A47C~s3~h0.3"], lambda u, v: ((np.abs(v - 0.5) < 0.42) & (np.abs(u - 0.5) < 0.42)).astype(int), fine=(100, 120))
    studs = [S.turned(f"Stud{y}{z}", "Iron", [(0, 0.1), (0.045, 0.09), (0.045, 0), (0, 0)], 6, at=(-0.6, y, z), rot=(0, -90, 0), fine_family="Bone#8C8984~r0.6~h0.2") for y in (-0.26, 0.26) for z in (0.42, 0.08)]
    strap = S.loop("Strap", "Leather", lambda u: (0.55 * _round(np.sin(2 * np.pi * u), 0.27), 0.55 * _round(np.cos(2 * np.pi * u), 0.27), -0.2 + 0 * u), (0.07, 0.022), 12, 4, side=(0, 0, 1), square=5, families=[HIDE])
    return _on("UpperArm", [pad, studs, strap])


def haggler_belt():
    """A frost-blue kilt, four ingots on a thong (his last offer) and a tally stick with every price crossed out."""
    stripe = lambda u, v: (np.abs((v * 22) % 1 - 0.5) < 0.05) | (np.abs((u * 5) % 1 - 0.5) < 0.05)
    kilt = S.skin("Kilt", "Cloth", lambda u, v: _kilt(u, v), (0, 0.3, 1), np.linspace(0, 1, 25), 0.045, lambda u, v: 0.02 * np.cos(2 * np.pi * v * 22) * u + 0.03 * (u > 0.88), [FROST, "Cloth#4E7088~s1.3", FUR], lambda u, v: np.where(u > 0.88, 2, stripe(u, v).astype(int)), fine=(130, 640))
    thong = S.bar("Thong", "Leather", [(0.58, -0.64, 0.1), (0.58, -0.84, 0.0), (0.58, -0.9, -0.95)], [(0.025, 0.018)] * 3, side=(1, 0, 0), fine_family=HIDE)
    ingots = [S.bar(f"Ingot{i}", "Iron", [(0.38, -0.93, -0.16 - 0.21 * i), (0.78, -0.93, -0.16 - 0.21 * i)], [(0.075, 0.065)] * 2, side=(0, 0, 1), segs=4, square=6, fine_family=("Bone#9FA3A8~r0.5~h0.2", COPPER_METAL, "Bone#9FA3A8~r0.5~h0.2", "Brass#D8A84A~r0.5~h0.1")[i]) for i in range(4)]
    notch = lambda t: (np.abs((t * 13) % 1 - 0.5) < 0.12)
    tally = S.skin("Tally", "Timber", lambda u, v: (-0.58 + (v - 0.5) * 0.17 - 0.06 * u, -0.8 - 0.06 * u, 0.02 - 0.95 * u), (0, 1), (0, 0.5, 1), 0.05, lambda u, v: -0.025 * (notch(u) & (v < 0.6)), ["Bone#D3B684~s2~r1.3", "Bone#6A4630~r1.2", "Cloth#B8433E~s1"],
                   lambda u, v: np.where(np.abs(v - 0.55 - 0.25 * np.sin(u * 40)) < 0.05, 2, np.where(notch(u) & (v < 0.6), 1, 0)), fine=(200, 50))
    sling = S.bar("TallySling", "Leather", [(-0.58, -0.62, 0.14), (-0.58, -0.76, 0.1), (-0.58, -0.8, 0.0)], [(0.03, 0.014)] * 3, side=(1, 0, 0), fine_family=HIDE)
    return _on("LowerTorso", [kilt, _belt("Belt", 0.13, HIDE, "Leather#5A4636~s4~h0.5", 0.14, front=0.61), thong, ingots, tally, sling])


def _kilt(u, v):
    a, grow = 2 * np.pi * v, np.maximum(u, 0) ** 0.8
    return (1.06 + 0.16 * grow) * _round(np.sin(a), 0.32), (0.585 + 0.24 * grow) * _round(np.cos(a), 0.32), 0.16 - 1.05 * u


ITEMS = {"NpcTolliverHat": tolliver_hat, "NpcTolliver": tolliver, "NpcTolliverBelt": tolliver_belt, "NpcGunnhild": gunnhild, "NpcGunnhildApron": gunnhild_apron,
         "NpcOrrin": orrin, "NpcOrrinSkirt": orrin_skirt, "NpcOrrinLoupe": orrin_loupe, "NpcHaggler": haggler, "NpcHagglerPad": haggler_empty, "NpcHagglerKilt": haggler_belt}
UNIT_OF = {"NpcTolliverHat": "Head", "NpcTolliver": "UpperTorso", "NpcTolliverBelt": "LowerTorso", "NpcGunnhild": "UpperTorso", "NpcGunnhildApron": "LowerTorso",
           "NpcOrrin": "UpperTorso", "NpcOrrinSkirt": "LowerTorso", "NpcOrrinLoupe": "Head", "NpcHaggler": "UpperTorso", "NpcHagglerPad": "UpperArm", "NpcHagglerKilt": "LowerTorso"}
MAP_SIZE = {name: 256 if UNIT_OF[name] in ("Head", "UpperArm") else 512 for name in ITEMS}
S.CAGE_OF.update({name: {"LowerTorso": 0.12}.get(part, 0.05) for name, part in UNIT_OF.items()})  # in shares of the body part
