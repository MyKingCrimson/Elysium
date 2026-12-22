"""Auramvale's second pair: the Arena champion and the keeper of the bird stall in the Fey Marketplace.

Purpose: Brannagh the Wall (orc; fights honestly inside an agreed result, remembers arenas from other lives) and the woman
with the birds (sells voices; the price is not always money). Neither wears anything that tells how the bout ends.
Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_gear.py (body frame, skirt), npc_brewham.py, npc_vessina.py (cape).
Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from npc_brewham import _box
from npc_gear import _hug, _on, _skirt
from npc_vessina import _cape, _hem

WORKSHOP = S

BRASS = K.BRASS

# --------------------------------------------------------------------------
# Brannagh the Wall: brick, bone and brass
# --------------------------------------------------------------------------
BRICK, BRICK_DARK, MORTAR = "Leather#A65A40~s3~h0.5", "Leather#7E3E2E~s3~h0.5", "Leather#D9C8A4~s4~h0.3"
HIDE, HIDE_DARK = "Leather#7A5A3E~s3~h0.6", "Leather#4E3828~s4~h0.5"


def _bricks(u, v, rows: float, cols: float):
    """(joint, dark) masks of a brick bond; u down, v across."""
    row = np.floor(u * rows)
    x = v * cols + 0.5 * (row % 2)
    joint = (np.abs((u * rows) % 1 - 0.5) > 0.42) | (np.abs(x % 1 - 0.5) > 0.455)
    return joint, (np.sin(row * 12.9 + np.floor(x) * 78.2) * 43758.5) % 1 > 0.66


def brannagh():
    """A fighter's harness with a ring on the breast, and a cord of tokens from arenas nobody in the city can name."""
    straps = []
    for x in (-1, 1):
        for y, tag in ((-1, "F"), (1, "B")):
            straps.append(S.bar(f"Strap{tag}{x}", "Leather", [(x * 0.62, y * 0.3, 0.86), (x * 0.6, y * 0.58, 0.74), (x * 0.14, y * 0.6, 0.28), (0, y * 0.6, 0.2)], [(0.11, 0.022)] * 4, side=(0.75, 0, 0.66 * x), fine_family=HIDE, smooth=1))
            straps.append(S.bar(f"Low{tag}{x}", "Leather", [(x * 0.1, y * 0.6, 0.18), (x * 0.7, y * 0.585, 0.02), (x * 1.045, y * 0.42, -0.08), (x * 1.06, 0, -0.1)], [(0.1, 0.022)] * 4, side=(0, 0, 1), fine_family=HIDE, smooth=1))
    ring = S.loop("Ring", "Brass", lambda u: (0.17 * np.sin(2 * np.pi * u), -0.63 + 0 * u, 0.22 + 0.17 * np.cos(2 * np.pi * u)), (0.04, 0.04), 12, 5, side=(0, 1, 0), families=[BRASS])
    back = S.turned("BackBoss", "Brass", [(0, 0.05), (0.12, 0.03), (0.16, -0.02)], 8, at=(0, 0.6, 0.22), rot=(-90, 0, 0), fine_family=BRASS)
    at = lambda t: np.array([-0.6 + 1.2 * t, -0.66 - 0.05 * np.sin(np.pi * t), 0.66 - 1.02 * np.sin(np.pi * t) ** 0.8 * 0.72])
    cord = S.bar("Cord", "Cloth", [(-0.62, -0.3, 0.86)] + [tuple(at(t)) for t in np.linspace(0, 1, 7)] + [(0.62, -0.3, 0.86)], [(0.024, 0.02)] * 9, segs=4, square=2, fine_family="Cloth#4E3B2C~s3")
    tokens = []  # each from another arena, each another shape and another age
    for i, (t, family, sides, r) in enumerate(((0.16, "Bone#D8C9A6~r1.2~h0.3", 6, 0.1), (0.33, "Copper#5E8E78~r1.5~h0.4", 4, 0.105), (0.5, "Rock#8E8880~r1.4~h0.5", 8, 0.125), (0.67, BRASS, 3, 0.11), (0.84, "Bone#8A5A44~r1.3~h0.3", 5, 0.1))):
        x, y, z = at(t)
        tokens.append(S.turned(f"Token{i}", "Iron", [(0, 0.02), (r, 0.02), (r, -0.02)], sides, at=(x, y - 0.035, z - r * 0.8), rot=(90, 0, 0), fine_family=family, fine_profile=[(0, 0.012), (r * 0.35, 0.012), (r * 0.42, 0.024), (r * 0.6, 0.024), (r * 0.66, 0.012), (r * 0.85, 0.012), (r * 0.9, 0.024), (r, 0.02), (r, -0.02)]))
    return _on("UpperTorso", [straps, ring, back, cord, tokens])


def brannagh_wall():
    """The shoulder that gave them the name: three courses of leather bricks, laid like a wall and patched in five places."""
    plates = []
    for i, (top, low, out) in enumerate(((0.74, 0.34, 0.62), (0.44, 0.02, 0.655), (0.14, -0.3, 0.69))):
        def surf(u, v, top=top, low=low, out=out, i=i):  # v from the front of the arm over the outside to the back
            a = np.pi * (v - 0.5) * 1.12
            s, c = np.sin(a), np.cos(a)
            round_ = lambda k: np.sign(k) * np.abs(k) ** 0.45
            x = out * round_(np.maximum(c, 0)) - 0.1 * (np.abs(v - 0.5) > 0.42)
            z = top + (low - top) * u
            inward = np.clip(1 - u * 3.0, 0, 1) if i == 0 else 0 * u
            return x * (1 - 0.75 * inward) + 0.04 * u, (out + 0.02) * round_(s) * (1 - 0.45 * inward), z + 0.06 * inward

        def paint(u, v, i=i):
            joint, dark = _bricks(u, v, 2, 5)
            return np.where((u > 0.93) | (u < 0.04), 3, np.where(joint, 2, np.where(dark, 1, 0)))
        plates.append(S.skin(f"Course{i}", "Leather", surf, (0, 0.33, 1) if i == 0 else (0, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: -0.014 * _bricks(u, v, 2, 5)[0] + 0.012 * (u > 0.93), [BRICK, BRICK_DARK, MORTAR, HIDE_DARK], paint, fine=(150, 420)))
    strap = S.loop("ArmStrap", "Leather", lambda u: (0.565 * np.sin(2 * np.pi * u) / np.maximum(np.maximum(np.abs(np.sin(2 * np.pi * u)), np.abs(np.cos(2 * np.pi * u))), 0.72) * 0.94, 0.565 * np.cos(2 * np.pi * u) / np.maximum(np.maximum(np.abs(np.sin(2 * np.pi * u)), np.abs(np.cos(2 * np.pi * u))), 0.72) * 0.94, -0.16 + 0 * u), (0.1, 0.025), 12, 4, side=(0, 0, 1), square=5, families=[HIDE])
    rivets = [S.stud((0.66 + 0.035 * i, y, 0.62 - 0.3 * i), 0.035, BRASS, 0) for i in range(3) for y in (-0.34, 0.34)]
    return _on("UpperArm", [plates, strap, rivets])


def brannagh_belt():
    """The champion's belt: a gate in a wall, in brass. Below it hang leather strips, one for each season held."""
    girdle = S.loop("Girdle", "Leather", lambda u: (*_hug(u, 1.06, 0.6, 0.57), 0.08 + 0 * u), (0.34, 0.04), 24, 4, side=(0, 0, 1), square=6, families=[HIDE, HIDE_DARK], region=lambda u, v: (np.abs(np.sin(2 * np.pi * v)) > 0.94).astype(int), relief=lambda u, v: 0.008 * (np.abs((u * 44) % 1 - 0.5) < 0.1))

    def plate(u, v):
        a = 2 * np.pi * v
        r = np.maximum(u, 0)
        return 0.42 * r * np.sin(a), -0.68 - 0.06 * (1 - r ** 2), 0.08 + 0.3 * r * np.cos(a)

    def wall(u, v):
        a = 2 * np.pi * v
        x, z = u * np.sin(a), u * np.cos(a)
        gate = (np.abs(x) < 0.2) & (z < 0.1) & (z > -0.62) | (np.hypot(x, z - 0.1) < 0.2)
        joint = (np.abs((z * 5) % 1 - 0.5) > 0.42) | (np.abs((x * 4 + 0.5 * (np.floor(z * 5) % 2)) % 1 - 0.5) > 0.44)
        return x, z, gate, joint
    disc = S.skin("Plate", "Brass", plate, (0, 0.55, 1), np.linspace(0, 1, 13), 0.04, lambda u, v: np.where(u > 0.86, 0.03, np.where(wall(u, v)[2], -0.03, np.where(wall(u, v)[3], -0.012, 0.008))), [BRASS, "Iron#4A3A2A~r1~w0.2~h0.2"], lambda u, v: ((u < 0.84) & wall(u, v)[2]).astype(int), fine=(160, 360))
    strips = []
    for y, side in ((-1, "F"), (1, "B")):
        for i in range(5):
            x = (i - 2) * 0.38
            fam = (BRICK, HIDE)[i % 2]
            long = 0.95 - 0.1 * abs(i - 2)
            strips.append(S.bar(f"Strip{side}{i}", "Leather", [(x, y * 0.61, -0.04), (x * 1.03, y * 0.68, -0.4), (x * 1.06, y * 0.7, -0.04 - long)], [(0.165, 0.02), (0.17, 0.02), (0.15, 0.014)], side=(1, 0, 0), square=5, fine_family=fam))
            strips.append(S.stud((x * 1.05, y * 0.735, -0.86 + 0.1 * abs(i - 2)), 0.05, BRASS, 0))
    return _on("LowerTorso", [girdle, disc, strips])


# --------------------------------------------------------------------------
# The woman with the birds: dusk and moth white, and somebody else's voices on her shoulders
# --------------------------------------------------------------------------
DUSK, DUSK_DARK, MOTH = "Cloth#5F629E~s1.2", "Cloth#363660~s1.2", "Cloth#DDD6C6~s1.3"


def _bird(name: str, at, turn: float, scale: float, coat: str, wing: str, breast: str, beak: str = "Bone#D9A24A~r0.8~h0.1", key: bool = False) -> list:
    """A small songbird that looks the way `turn` points (degrees, 0 = to the front)."""
    body = S.bar(name, "Cloth", [(0, 0.34, 0.02), (0, 0.17, 0.1), (0, -0.02, 0.17), (0, -0.14, 0.3), (0, -0.2, 0.42), (0, -0.2, 0.52)], [(0.04, 0.02), (0.1, 0.085), (0.145, 0.14), (0.115, 0.11), (0.105, 0.105), (0.04, 0.04)], side=(1, 0, 0), segs=7, square=2, fine_family=coat, smooth=2)
    tail = S.bar(name + "Tail", "Cloth", [(0, 0.26, 0.07), (0, 0.44, -0.02), (0, 0.66, -0.14)], [(0.05, 0.02), (0.065, 0.018), (0.085, 0.01)], side=(1, 0, 0), square=4, fine_family=wing)
    wings = [S.bar(f"{name}Wing{x}", "Cloth", [(x * 0.12, -0.1, 0.27), (x * 0.16, 0.08, 0.19), (x * 0.1, 0.36, 0.04)], [(0.03, 0.05), (0.025, 0.105), (0.012, 0.02)], side=(1, 0, 0), square=2.5, fine_family=wing, smooth=1) for x in (-1, 1)]
    bill = S.bar(name + "Bill", "Bone", [(0, -0.29, 0.43), (0, -0.44, 0.4)], [(0.035, 0.03), (0.006, 0.006)], side=(1, 0, 0), segs=4, square=2, fine_family=beak)
    eyes = [S.stud((x * 0.085, -0.27, 0.46), 0.022, "Gem#1C1A20~s0.1~h0", 0) for x in (-1, 1)]
    chest = S.detail(forge.place(forge.lathe(name + "Breast", breast, [(0, 0.1), (0.05, 0.09), (0.09, 0.05), (0.1, 0.0)], 20), at=(0, -0.085, 0.225), rot=(118, 0, 0)))
    parts = [body, tail, wings, bill, eyes, chest]
    if key:
        parts.append(S.loop(name + "KeyRing", "Brass", lambda u: (0.07 * np.sin(2 * np.pi * u), -0.42 + 0 * u, 0.32 + 0.07 * np.cos(2 * np.pi * u)), (0.022, 0.022), 8, 4, side=(0, 1, 0), families=[BRASS]))
        parts.append(S.bar(name + "KeyStem", "Brass", [(0, -0.42, 0.25), (0, -0.42, 0.02)], [(0.018, 0.018)] * 2, segs=4, square=2, fine_family=BRASS))
        parts.append(_box(name + "KeyBit", "Brass", BRASS, (0.045, -0.42, 0.06), (0.045, 0.014, 0.035)))
    out = []
    for o in S._flat(parts):
        o.scale = (scale,) * 3
        out.append(forge.place(o, at=at, rot=(0, 0, turn)))
    return out


def stallkeeper():
    """A cape of cloth feathers and a crooked perch across her shoulders, three birds on it."""
    def feather(u, v):  # rows of overlapping feathers: (edge, quill)
        rows, cols = 6, 26
        r = u * rows
        x = (v * cols + 0.5 * (np.floor(r) % 2)) % 1 - 0.5
        tip = (r % 1) - (1 - 1.7 * x ** 2 * 1.4)
        return np.abs(tip) < 0.1, np.abs(x) < 0.05
    def paint(u, v):
        edge, quill = feather(u, v)
        return np.where(edge, 2, np.where(np.floor(u * 6) % 2 == 0, 0, 1))
    cape = _cape("Cape", [DUSK, DUSK_DARK, MOTH], 0.1, 0.8, 1.32, -0.35, -1.2, deep=0.7, ranks=21, folds=5, paint=paint, relief=lambda u, v: 0.012 * feather(u, v)[0] + 0.006 * feather(u, v)[1])
    bark = "Timber#9A8468~g~s2"
    perch = S.bar("Perch", "Timber", [(-1.62, 0.02, 1.02), (-1.1, 0.12, 1.1), (-0.5, 0.42, 1.0), (0.1, 0.5, 1.02), (0.7, 0.36, 1.08), (1.2, 0.1, 1.0), (1.66, 0.0, 1.1)], [(0.03, 0.03), (0.05, 0.05), (0.06, 0.06), (0.065, 0.065), (0.06, 0.06), (0.05, 0.05), (0.028, 0.028)], segs=6, square=2, fine_family=bark, smooth=1)
    twigs = [S.bar(f"Twig{i}", "Timber", [a, b], [(0.026, 0.026), (0.01, 0.01)], segs=4, square=2, fine_family=bark) for i, (a, b) in enumerate((((-1.35, 0.06, 1.06), (-1.5, 0.2, 1.3)), ((0.98, 0.22, 1.04), (1.1, 0.36, 1.26))))]
    ties = [S.bar(f"PerchTie{x}", "Cloth", [(x * 0.62, 0.36, 1.1), (x * 0.66, 0.1, 0.98), (x * 0.6, -0.5, 0.78)], [(0.05, 0.016)] * 3, side=(1, 0, 0), fine_family=MOTH) for x in (-1, 1)]
    birds = [_bird("Teller", (1.34, 0.06, 1.0), -18, 1.0, "Cloth#3E8C8A~s1", "Cloth#27595E~s1.2", "Cloth#E8A24C~s1", key=True),
             _bird("Listener", (-1.24, 0.08, 1.06), 30, 0.85, "Cloth#C95E58~s1", "Cloth#7E3440~s1.2", "Cloth#F0DEC0~s1"),
             _bird("Sleeper", (-0.86, 0.26, 1.0), 160, 0.72, "Cloth#E6E0D2~s1", "Cloth#8C88A8~s1.2", "Cloth#FFFFFF~s1")]
    clasp = S.turned("Clasp", "Bone", [(0, 0.05), (0.1, 0.03), (0.13, -0.02)], 8, at=(0, -0.68, 0.72), rot=(90, 0, 0), fine_family="Bone#EDE6DA~r0.5~h0")
    return _on("UpperTorso", [cape, perch, twigs, ties, birds, clasp])


def stallkeeper_skirt():
    """A gown the colour of dusk, and a bundle of name tags on ribbons. There is nothing written on them any more."""
    moth = lambda u, v: np.minimum(np.hypot(((v * 16) % 1 - 0.36) / 0.13, (u - 0.8) / 0.032), np.hypot(((v * 16) % 1 - 0.64) / 0.13, (u - 0.8) / 0.032)) < 1
    band = lambda u: (u > 0.9) & (u < 0.93) | (u > 0.97)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.36, 1.18), 2.9, 9, [DUSK_DARK, MOTH, DUSK], lambda u, v: np.where(moth(u, v) | band(u), 1, np.where(u > 0.68, 2, 0)), lambda u, v: 0.006 * (moth(u, v) | band(u)), train=0.12)
    sash = S.loop("Sash", "Cloth", lambda u: (*_hug(u, 1.06, 0.6, 0.6), 0.3 + 0 * u), (0.26, 0.03), 24, 4, side=(0, 0, 1), square=6, families=[MOTH], relief=lambda u, v: 0.008 * np.sin(2 * np.pi * 4 * v))
    tags = []
    for i, (x, long) in enumerate(((0.34, 0.62), (0.5, 0.9), (0.66, 0.5), (0.8, 0.78))):
        y = -0.7 - 0.13 * long
        tags.append(S.bar(f"Ribbon{i}", "Cloth", [(0.58 + (x - 0.58) * 0.3, -0.64, 0.2), (x, -0.73, 0.0), (x, y, 0.1 - long)], [(0.018, 0.01)] * 3, side=(1, 0, 0), fine_family=DUSK))
        tags.append(S.bar(f"Tag{i}", "Bone", [(x, y - 0.012, 0.12 - long), (x, y - 0.03, 0.04 - long), (x, y - 0.06, -0.2 - long)], [(0.03, 0.014), (0.085, 0.016), (0.085, 0.016)], side=(1, 0, 0), square=6, fine_family="Bone#EFE5CC~r1.3~h0.15"))
    return _on("LowerTorso", [skirt, sash, tags])


ITEMS = {"NpcBrannagh": brannagh, "NpcBrannaghWall": brannagh_wall, "NpcBrannaghBelt": brannagh_belt, "NpcStallkeeper": stallkeeper, "NpcStallkeeperSkirt": stallkeeper_skirt}
UNIT_OF = {"NpcBrannagh": "UpperTorso", "NpcBrannaghWall": "UpperArm", "NpcBrannaghBelt": "LowerTorso", "NpcStallkeeper": "UpperTorso", "NpcStallkeeperSkirt": "LowerTorso"}
MAP_SIZE = {name: 512 for name in ITEMS}
S.CAGE_OF.update({"NpcBrannagh": 0.05, "NpcBrannaghWall": 0.05, "NpcBrannaghBelt": 0.12, "NpcStallkeeper": 0.05, "NpcStallkeeperSkirt": 0.12})
