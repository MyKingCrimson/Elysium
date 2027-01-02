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
from npc_gear import _disc, _hug, _on, _skirt
from npc_vessina import _cape, _hem

WORKSHOP = S

BRASS = K.BRASS

# --------------------------------------------------------------------------
# Brannagh the Wall: brick, bone and brass
# --------------------------------------------------------------------------
BRICK, BRICK_DARK, MORTAR = "Bone#B4634A~r1.4~h0.5", "Bone#8C4433~r1.4~h0.5", "Bone#DCCDAC~r1.6~h0.3"
HIDE, HIDE_DARK = "Leather#7A5A3E~s3~h0.6", "Leather#4E3828~s4~h0.5"


def _bricks(u, v, rows: float, cols: float):
    """(joint, dark) masks of a brick bond; u down, v across."""
    row = np.floor(u * rows)
    x = v * cols + 0.5 * (row % 2)
    joint = (np.abs((u * rows) % 1 - 0.5) > 0.42) | (np.abs(x % 1 - 0.5) > 0.455)
    return joint, (np.sin(row * 12.9 + np.floor(x) * 78.2) * 43758.5) % 1 > 0.66


def brannagh():
    """A fighter's harness, and a cord of tokens from arenas nobody in the city can name."""
    straps = []
    for x in (-1, 1):
        over = [(0, -0.6, 0.16), (x * 0.36, -0.6, 0.5), (x * 0.6, -0.55, 0.8), (x * 0.64, 0, 0.86), (x * 0.6, 0.55, 0.8), (x * 0.36, 0.6, 0.5), (0, 0.6, 0.16)]
        straps.append(S.bar(f"Over{x}", "Leather", over, [(0.11, 0.022)] * 7, side=(1, 0, 0), fine_family=HIDE, follow=True))
        straps.append(S.bar(f"Under{x}", "Leather", [(0, -0.6, 0.18), (x * 0.7, -0.585, 0.0), (x * 1.045, -0.42, -0.08), (x * 1.06, 0, -0.1), (x * 1.045, 0.42, -0.08), (x * 0.7, 0.585, 0.0), (0, 0.6, 0.18)], [(0.1, 0.022)] * 7, side=(0, 0, 1), fine_family=HIDE, follow=True))
    bosses = [S.turned(f"Boss{y}", "Brass", [(0, 0.05), (0.14, 0.03), (0.18, -0.02)], 8, at=(0, y * 0.61, 0.18), rot=(-90 * y, 0, 0), fine_family=BRASS) for y in (-1, 1)]
    at = lambda t: np.array([-0.62 + 1.24 * t, -0.65 - 0.05 * np.sin(np.pi * t), 0.6 - 0.72 * np.sin(np.pi * t) ** 0.7])
    cord = S.bar("Cord", "Cloth", [(-0.5, -0.645, 0.66)] + [tuple(at(t)) for t in np.linspace(0, 1, 7)] + [(0.5, -0.645, 0.66)], [(0.024, 0.02)] * 9, segs=4, square=2, fine_family="Cloth#4E3B2C~s3")
    ang = lambda x, z: (np.arctan2(x, z) / (2 * np.pi)) % 1
    signs = (lambda x, z: (np.hypot(x, z) < 0.3) | ((np.hypot(x, z) > 0.42) & (np.hypot(x, z) < 0.74) & (np.abs((ang(x, z) * 8) % 1 - 0.5) < 0.2)),  # a sun
             lambda x, z: (np.abs(((z - 0.12 * np.sin(x * 9)) * 2.4) % 1 - 0.5) < 0.2) & (np.hypot(x, z) < 0.72),  # water
             lambda x, z: (np.abs(x) < 0.34) & (z > -0.56) & (z < 0.36) & ~((np.abs(x) < 0.12) & (z < -0.1)) | ((np.abs(x) < 0.44) & (z >= 0.3) & (z < 0.6) & (np.abs((x * 3.4) % 1 - 0.5) > 0.22)),  # a tower
             lambda x, z: (np.abs(np.hypot(x - 0.12, z) - 0.42) < 0.13) & (x < 0.3) | (np.hypot(x - 0.28, z) < 0.14),  # moon and star
             lambda x, z: (np.abs(np.abs(x) - np.abs(z)) < 0.12) & (np.hypot(x, z) < 0.74))  # crossed blades
    tokens = []  # coins from five arenas, each struck with another sign and worn to another age
    for i, (t, ground, mark, r) in enumerate(((0.1, "Bone#D8C9A6~r1.2~h0.3", "Bone#8E7A54~r1.2~h0.2", 0.125), (0.3, "Bone#6E9C86~r1.2~h0.3", "Bone#C4DCC8~r1~h0.2", 0.13), (0.5, "Bone#A29C92~r1.2~h0.4", "Bone#E2DDD2~r1~h0.2", 0.16), (0.7, "Bone#B08A48~r0.8~h0.2", "Bone#EFD592~r0.7~h0.1", 0.13), (0.9, "Bone#94583E~r1.2~h0.3", "Bone#DDA782~r1~h0.2", 0.125))):
        x, y, z = at(t)
        tokens.append(_disc(f"Token{i}", (x, y - 0.03, z - r * 0.8), r, ground, mark, signs[i]))
    return _on("UpperTorso", [straps, bosses, cord, tokens])


def brannagh_wall():
    """The shoulder that gave them the name: three courses of leather bricks, laid like a wall."""
    square = lambda k: np.sign(k) * np.abs(k) ** 0.42

    def course(name, wide, flare, top, low, crown):
        ts = (0, 0.3, 0.42, 1) if crown else (0, 1)

        def surf(u, v):  # u from the crown out and down, v round the arm
            a = 2 * np.pi * v
            out = np.interp(u, (0, 0.3, 0.42, 1), (0.02, 0.92, 1.0, 1.0)) if crown else 1 + 0 * u
            out = out * (wide + flare * np.clip((u - 0.42) / 0.58, 0, 1) if crown else wide + flare * u)
            z = np.interp(u, (0, 0.3, 0.42, 1), (top + 0.05, top, top - 0.08, low)) if crown else top + (low - top) * u
            return -out * square(np.sin(a)), out * square(np.cos(a)), z
        rows = 3 if crown else 2
        rim = lambda u: u > 0.94
        bond = lambda u, v: _bricks(u, v, rows, 12)
        return S.skin(name, "Bone", surf, ts, np.linspace(0, 1, 13), 0.04, lambda u, v: np.where(rim(u), 0.014, -0.016 * bond(u, v)[0]), [BRICK, BRICK_DARK, MORTAR, HIDE_DARK],
                      lambda u, v: np.where(rim(u), 3, np.where(bond(u, v)[0], 2, np.where(bond(u, v)[1], 1, 0))), fine=(150, 620))
    plates = [course("Low", 0.555, 0.045, 0.16, -0.26, False), course("Mid", 0.585, 0.045, 0.42, 0.02, False), course("Crown", 0.605, 0.045, 0.72, 0.3, True)]
    return _on("UpperArm", plates)


def brannagh_belt():
    """The champion's belt: a gate in a wall, in brass. Below it hang leather strips, one for each season held."""
    girdle = S.loop("Girdle", "Leather", lambda u: (*_hug(u, 1.06, 0.6, 0.57), 0.08 + 0 * u), (0.34, 0.04), 24, 4, side=(0, 0, 1), square=6, families=[HIDE, HIDE_DARK], region=lambda u, v: (np.abs(np.sin(2 * np.pi * v)) > 0.94).astype(int), relief=lambda u, v: 0.008 * (np.abs((u * 44) % 1 - 0.5) < 0.1))

    wall = lambda u, v: ((v - 0.5) * 2, 1 - 2 * u)

    def plate(u, v):
        x, z = wall(u, v)
        return 0.5 * x, -0.655 - 0.07 * (1 - x ** 2), 0.08 + 0.3 * z

    def gate(u, v):
        x, z = wall(u, v)
        return (np.abs(x) < 0.27) & (z < 0.1) | (np.hypot(x / 0.27, (z - 0.1) / 0.45) < 1)

    def bars(u, v):
        x, z = wall(u, v)
        return gate(u, v) & ((np.abs((x / 0.54 * 4) % 1 - 0.5) > 0.36) | (np.abs((z * 3.4) % 1 - 0.5) > 0.4))
    joint = lambda u, v: _bricks(u, v, 5, 5)[0]
    disc = [S.skin("Plate", "Brass", plate, (0, 1), np.linspace(0, 1, 6), 0.045, lambda u, v: np.where(bars(u, v), 0.0, np.where(gate(u, v), -0.035, np.where(joint(u, v), -0.016, 0.008))), [BRASS, "Bone#3E2F24~r1~h0.2"],
                   lambda u, v: ((gate(u, v) & ~bars(u, v)) | (joint(u, v) & ~gate(u, v))).astype(int), fine=(170, 260))]
    disc += [_box(f"Merlon{i}", "Brass", BRASS, (x, -0.66 - 0.07 * (1 - (x / 0.5) ** 2), 0.44), (0.085, 0.035, 0.07)) for i, x in enumerate((-0.4, -0.135, 0.135, 0.4))]
    strips = []
    for y, side in ((-1, "F"), (1, "B")):
        for i in range(5):
            x = (i - 2) * 0.35
            fam = (BRICK, HIDE)[i % 2]
            long = 0.95 - 0.1 * abs(i - 2)
            strips.append(S.bar(f"Strip{side}{i}", "Leather", [(x, y * 0.54, 0.12), (x * 1.02, y * 0.6, -0.1), (x * 1.03, y * 0.68, -0.4), (x * 1.06, y * 0.7, -0.04 - long)], [(0.165, 0.02), (0.165, 0.02), (0.17, 0.02), (0.15, 0.014)], side=(1, 0, 0), square=5, fine_family=fam))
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
    wings = [S.bar(f"{name}Wing{x}", "Cloth", [(x * 0.12, -0.1, 0.27), (x * 0.16, 0.08, 0.19), (x * 0.1, 0.36, 0.04)], [(0.03, 0.05), (0.025, 0.105), (0.012, 0.02)], side=(1, 0, 0), square=2.5, fine_family=wing, follow=True) for x in (-1, 1)]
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
    perch = S.bar("Perch", "Timber", [(-1.98, -0.2, 0.98), (-1.35, 0.0, 0.92), (-0.6, 0.42, 1.0), (0.1, 0.52, 1.0), (0.7, 0.38, 1.02), (1.35, 0.0, 0.92), (2.0, -0.22, 1.02)], [(0.03, 0.03), (0.05, 0.05), (0.06, 0.06), (0.065, 0.065), (0.06, 0.06), (0.05, 0.05), (0.028, 0.028)], segs=6, square=2, fine_family=bark, follow=True)
    twigs = [S.bar(f"Twig{i}", "Timber", [a, b], [(0.026, 0.026), (0.01, 0.01)], segs=4, square=2, fine_family=bark) for i, (a, b) in enumerate((((-1.8, -0.14, 0.96), (-1.98, 0.02, 1.2)), ((1.1, 0.14, 0.96), (1.24, 0.3, 1.16))))]
    ties = [S.bar(f"PerchTie{x}", "Cloth", [(x * 0.62, 0.36, 1.1), (x * 0.66, 0.1, 0.98), (x * 0.6, -0.5, 0.78)], [(0.05, 0.016)] * 3, side=(1, 0, 0), fine_family=MOTH) for x in (-1, 1)]
    birds = [_bird("Teller", (1.62, -0.1, 0.87), -14, 1.05, "Cloth#3E8C8A~s1", "Cloth#27595E~s1.2", "Cloth#E8A24C~s1", key=True),
             _bird("Listener", (-1.62, -0.1, 0.92), 26, 0.95, "Cloth#C95E58~s1", "Cloth#7E3440~s1.2", "Cloth#F0DEC0~s1"),
             _bird("Sleeper", (-1.12, 0.12, 0.92), 168, 0.75, "Cloth#E6E0D2~s1", "Cloth#8C88A8~s1.2", "Cloth#FFFFFF~s1")]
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
        y = -0.72 - 0.24 * long
        tags.append(S.bar(f"Ribbon{i}", "Cloth", [(0.58 + (x - 0.58) * 0.3, -0.64, 0.2), (x, -0.73, 0.0), (x, y, 0.1 - long)], [(0.018, 0.01)] * 3, side=(1, 0, 0), fine_family=DUSK))
        tags.append(S.bar(f"Tag{i}", "Bone", [(x, y - 0.012, 0.12 - long), (x, y - 0.03, 0.04 - long), (x, y - 0.06, -0.2 - long)], [(0.03, 0.014), (0.085, 0.016), (0.085, 0.016)], side=(1, 0, 0), square=6, fine_family="Bone#EFE5CC~r1.3~h0.15"))
    return _on("LowerTorso", [skirt, sash, tags])


ITEMS = {"NpcBrannagh": brannagh, "NpcBrannaghWall": brannagh_wall, "NpcBrannaghBelt": brannagh_belt, "NpcStallkeeper": stallkeeper, "NpcStallkeeperSkirt": stallkeeper_skirt}
UNIT_OF = {"NpcBrannagh": "UpperTorso", "NpcBrannaghWall": "UpperArm", "NpcBrannaghBelt": "LowerTorso", "NpcStallkeeper": "UpperTorso", "NpcStallkeeperSkirt": "LowerTorso"}
MAP_SIZE = {name: 512 for name in ITEMS}
S.CAGE_OF.update({"NpcBrannagh": 0.05, "NpcBrannaghWall": 0.05, "NpcBrannaghBelt": 0.12, "NpcStallkeeper": 0.05, "NpcStallkeeperSkirt": 0.12})
