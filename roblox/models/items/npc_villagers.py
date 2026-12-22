"""The people without a name in Hearthholm, Sedgecombe (the Riverside hamlet) and Astorre, dressed like the named ones beside them.

Purpose: a milkmaid, a neighbour with a basket, a farmhand, a fisher (Hearthholm); one cap and one apron that everybody in Sedgecombe wears;
a market woman, a dwarf of the terraces, a student (Astorre). PROPS are what they hold, for pictures.
Quest rule for Sedgecombe: they are alike, neat and content. Nothing on them says why.
Dependencies: sculpt.py, forge.py, npc_gear.py, npc_road.py, npc_waystations.py. Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP, PROPS.
"""
from __future__ import annotations

import numpy as np

import sculpt as S
import weapon_kit as K
from goods import HIDE_DARK
from npc_gear import _drop, _hug, _on, _round, _skirt
from npc_road import _belt, _head, _pouch
from npc_waystations import OAK, _box, _buckle, _cape, _collar, _edge, _hat, _kerchief, _moved, _prop, _rod, _strap

WORKSHOP = S
LINEN, LINEN_DARK, WHITE = "Cloth#D6CBB0~s1.5", "Cloth#A8997A~s1.5", "Cloth#E8E2D2~s1.5"
BLUE, BLUE_DARK, BLUE_PALE = "Cloth#6C8BB0~s1.5", "Cloth#46618A~s1.5", "Cloth#B8C8DC~s1.5"
WICKER, WICKER_DARK = "Bone#A8845A~s3~r1.4", "Bone#8A6A46~s3~r1.4"
CRUST = "Bone#B97F45~r1.5~h0.4"


def _apron_skirt(ground: str, apron: str, trim: str, hem: str, length: float = 2.7, half: float = 0.4, wide=(1.3, 1.12), pattern=None) -> list:
    """A long skirt with an apron over the front; the hem has seen the yard."""
    middle = lambda v: np.abs(v - 0.5) * 2
    front = lambda u, v: (middle(v) < half) & (u < 0.82)
    line = lambda u, v: ((np.abs(middle(v) - half) < 0.014) & (u < 0.82)) | ((np.abs(u - 0.82) < 0.01) & (middle(v) < half)) | (np.abs(u - 0.9) < 0.008)
    dirt = lambda u, v: u > 0.955 + 0.025 * np.sin(v * 37) * np.sin(v * 13)
    dots = pattern or (lambda u, v: np.zeros(np.broadcast(u, v).shape, bool))
    return _skirt("Skirt", (1.05, 0.565), wide, length, 7, [ground, apron, trim, hem], lambda u, v: np.where(dirt(u, v), 3, np.where(line(u, v), 2, np.where(front(u, v), 1, np.where(dots(u, v), 2, 0)))),
                  lambda u, v: 0.014 * front(u, v), train=0.08)


def _sash(family: str, z: float = 0.12, high: float = 0.09) -> list:
    return S.loop("Sash", "Cloth", lambda u: (*_hug(u, 1.075, 0.62, 0.61), z + 0 * u), (high, 0.03), 24, 4, side=(0, 0, 1), square=3, families=[family])


def _dots(across: float, down: float, r: float = 0.16):
    """Small printed dots in staggered rows."""
    return lambda u, v: np.hypot((v * across + 0.5 * (np.floor(u * down) % 2)) % 1 - 0.5, (u * down) % 1 - 0.5) < r


# --------------------------------------------------------------------------
# Hearthholm: work clothes, each with the thing they were doing
# --------------------------------------------------------------------------
def dairy_scarf():
    dots = _dots(26, 9, 0.17)
    return _on("Head", _kerchief([WHITE, BLUE], lambda u, v: np.where((u > 0.93) | dots(u, v), 1, 0)))


def dairy_skirt():
    towel = S.bar("Towel", "Cloth", [(0.6, -0.68, 0.2), (0.6, -0.76, 0.0), (0.62, -0.86, -0.7)], [(0.14, 0.02), (0.17, 0.02), (0.2, 0.016)], side=(1, 0, 0), fine_family=BLUE_PALE)
    return _on("LowerTorso", [_apron_skirt(BLUE, WHITE, BLUE_DARK, "Cloth#7C7462~s1.6", pattern=_dots(44, 13, 0.1)), _sash(WHITE), towel])


MOSS, OCHRE, OCHRE_DARK = "Cloth#5E7A4A~s1.5", "Cloth#C09A50~s1.5", "Cloth#7E5E2C~s1.5"


def neighbour():
    """A fringed shawl, crossed and tucked in."""
    fringe = lambda u, v: (u > 0.9) & (((v * 90) % 1) > 0.5)
    row = lambda u, v: (np.abs(u - 0.72) < 0.02) | (np.abs(u - 0.82) < 0.012)
    return _on("UpperTorso", [_cape("Shawl", [OCHRE, OCHRE_DARK], -0.05, 0.05, 0.05, lambda u, v: np.where(row(u, v) | fringe(u, v), 1, 0), lambda u, v: 0.01 * row(u, v) - 0.012 * fringe(u, v), 1.16, 6), _collar(OCHRE_DARK, 0.08)])


def neighbour_skirt():
    return _on("LowerTorso", [_apron_skirt("Cloth#6E5238~s1.5", LINEN, MOSS, "Cloth#4C3A28~s1.6", half=0.34), _sash(MOSS), _pouch("Purse", (-0.62, -0.84, -0.22), 0.22, 0.26, "Cloth#8E9A6E~s1.6")])


def farmhand_hat():
    straw, dark, band = "Cloth#D0B070~s3", "Cloth#A8864A~s3", "Cloth#4F7480~s1.5"
    rows = lambda u: np.abs((u * 24) % 1 - 0.5) > 0.4
    ribbon = lambda u: (u > 0.43) & (u < 0.52)
    return _on("Head", _hat([straw, dark, band], 1.1, 0.8, 0.03, lambda u, v: np.where(ribbon(u), 2, np.where(rows(u), 1, 0)), lambda u, v: 0.02 * ribbon(u) + 0.01 * np.abs(np.sin(u * 24 * np.pi)) * ~ribbon(u), wave=0.09))


def farmhand_belt():
    """Work gloves through the belt, apples in a cloth."""
    gloves = [S.bar(f"Glove{i}", "Leather", [(x, -0.68, 0.16), (x, -0.76, 0.0), (x + 0.02, -0.78, -0.34), (x + 0.03, -0.77, -0.52)], [(0.09, 0.03), (0.09, 0.035), (0.11, 0.045), (0.05, 0.03)], side=(1, 0, 0), fine_family="Leather#A9845A~s3~h0.6", smooth=1) for i, x in enumerate((0.5, 0.68))]
    return _on("LowerTorso", [_belt("Belt", 0.08, "Leather#6E4E34~s3~h0.6", "Leather#46301F~s4~h0.5", 0.12, 0.6), _buckle(0, 0.08, y=-0.645), gloves, _pouch("Apples", (-0.6, -0.84, -0.3), 0.26, 0.3, "Cloth#B8A47C~s1.6")])


def fisher_cap():
    """A knitted cap, rolled up over the ears."""
    wool, dark = "Cloth#B4543A~s1.8", "Cloth#7E3626~s1.8"

    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        return _head(az, np.maximum(u, 0) * (58 + 16 * behind), np.interp(u, (0, 0.35, 0.68, 0.7, 0.85, 1), (0.24, 0.19, 0.13, 0.17, 0.2, 0.15)))
    ribs = lambda u, v: np.sin(2 * np.pi * 42 * v)
    cap = S.skin("Cap", "Cloth", surf, (0, 0.2, 0.42, 0.68, 0.7, 0.85, 1), np.linspace(0, 1, 19), 0.04, lambda u, v: 0.008 * ribs(u, v) * (u > 0.1), [wool, dark], lambda u, v: ((u > 0.67) & (u < 0.72) | (ribs(u, v) < -0.6)).astype(int), fine=(150, 460))
    return _on("Head", [cap, S.turned("Bobble", "Cloth", [(0, 0.1), (0.1, 0.05), (0.11, -0.04), (0, -0.1)], 8, at=(0, 0, 0.88), fine_family="Cloth#D8C8A4~s2")])


def fisher_belt():
    """A short oiled apron, wet at the hem, and cork floats on a line."""
    oil, dark, wet = "Bone#A08A4E~r0.9~h0.25", "Bone#5E5030~r1.1~h0.25", "Bone#7A6A3E~r0.6~h0.2"
    edge = lambda u, v: np.minimum((1 - u) * 1.5, (0.5 - np.abs(v - 0.5)) * 1.8)
    apron = S.skin("Apron", "Leather", _drop(0.1, 1.5, lambda u: 0.86 + 0.08 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.04, lambda u, v: 0.01 * (edge(u, v) < 0.05), [oil, dark, wet],
                   lambda u, v: np.where(edge(u, v) < 0.05, 1, np.where(u > 0.72 + 0.05 * np.sin(v * 17), 2, 0)), fine=(200, 200))
    line = S.bar("FloatLine", "Cloth", [(0.5, -0.66, 0.1), (0.6, -0.8, -0.1), (0.64, -0.84, -0.8)], [(0.016, 0.016)] * 3, segs=5, fine_family="Cloth#C8B88C~s2")
    floats = [S.turned(f"Float{i}", "Bone", [(0, 0.08), (0.08, 0.07), (0.11, 0), (0.08, -0.07), (0, -0.08)], 8, at=(0.61 + 0.012 * i, -0.86, -0.2 - 0.21 * i), fine_family=("Bone#C89A64~r1.5~h0.3", "Bone#A8483A~r1.3~h0.2")[i % 2]) for i in range(3)]
    return _on("LowerTorso", [apron, _belt("Belt", 0.1, "Leather#5E4632~s3~h0.6", "Leather#3A2A20~s4~h0.5", 0.1, 0.66), line, floats])


# --------------------------------------------------------------------------
# Sedgecombe: one cap and one apron, the same for everybody, as clean as on the first day
# --------------------------------------------------------------------------
def same_cap():
    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        return _head(az, np.maximum(u, 0) * (56 + 30 * behind), np.interp(u, (0, 0.5, 0.84, 0.9, 1), (0.17, 0.19, 0.17, 0.18, 0.15)))
    return _on("Head", S.skin("Cap", "Cloth", surf, (0, 0.12, 0.25, 0.38, 0.5, 0.62, 0.74, 0.84, 0.9, 1), np.linspace(0, 1, 25), 0.035, lambda u, v: 0.008 * (u > 0.88), [LINEN, LINEN_DARK], lambda u, v: (np.abs(u - 0.87) < 0.012).astype(int), fine=(150, 420)))


def same_apron():
    middle = lambda v: np.abs(v - 0.5)
    edge = lambda u, v: np.minimum((1 - u) * 1.5, (0.5 - middle(v)) * 1.8)
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.95, lambda u: 0.86 + 0.08 * u, folds=0.03), (0, 0.3, 0.65, 1), np.linspace(0, 1, 11), 0.035, lambda u, v: 0.008 * (edge(u, v) < 0.05), [LINEN, LINEN_DARK],
                   lambda u, v: ((np.abs(edge(u, v) - 0.06) < 0.012)).astype(int), fine=(200, 220))
    return _on("LowerTorso", [apron, _sash(LINEN, 0.16, 0.08)])


# --------------------------------------------------------------------------
# Astorre: the market below, the terraces above, the library between them
# --------------------------------------------------------------------------
RUST, TEAL = "Cloth#B4583C~s1.5", "Cloth#3E7078~s1.5"


def market_scarf():
    stripe = lambda u: np.abs((u * 5) % 1 - 0.5) < 0.1
    return _on("Head", _kerchief([RUST, "Cloth#E4C88A~s1.5"], lambda u, v: ((u > 0.93) | stripe(u)).astype(int)))


def market_skirt():
    """An apron with a pocket for the change, a small brass scale at the hip."""
    x, y = 0.62, -0.86
    beam = [S.bar("Beam", "Brass", [(x - 0.26, y, -0.12), (x, y, -0.06), (x + 0.26, y, -0.12)], [(0.022, 0.022)] * 3, fine_family=K.BRASS), _rod("Hook", (x, y + 0.2, 0.12), (x, y, -0.06), 0.018, K.BRASS, "Brass", 5)]
    pans = [[S.turned(f"Pan{s}", "Brass", [(0, -0.05), (0.09, -0.04), (0.14, 0.02), (0.12, 0.02), (0, -0.02)], 9, at=(x + 0.26 * s, y, -0.52), fine_family=K.BRASS)] + [_rod(f"Cord{s}{k}", (x + 0.26 * s, y, -0.12), (x + 0.26 * s + 0.11 * k, y, -0.5), 0.009, "Cloth#C8B88C~s2", "Cloth", 4) for k in (-1, 1)] for s in (-1, 1)]
    return _on("LowerTorso", [_apron_skirt(TEAL, "Cloth#D8B468~s1.5", "Cloth#7E4A30~s1.5", "Cloth#4A5A54~s1.6", half=0.42), _sash(RUST), beam, pans])


SLATE, SLATE_DARK, STONE = "Cloth#3E4E5C~s1.4", "Cloth#26323E~s1.4", "Cloth#B9A574~s1.6"


def terrace():
    """A short mantle with a stepped border: the terraces of the upper city, one over the other."""
    step = lambda u, v: np.abs(u - 0.84 - 0.05 * (((v * 26) % 1) > 0.5)) < 0.02
    return _on("UpperTorso", [_cape("Mantle", [SLATE, SLATE_DARK, STONE], 0.1, 0.12, 0.13, lambda u, v: np.where(step(u, v), 2, np.where(_edge(u, v) < 0.05, 1, 0)), lambda u, v: 0.012 * step(u, v), 1.2, 5), _collar(SLATE_DARK, 0.11),
                              S.turned("Clasp", "Brass", [(0, 0.05), (0.09, 0.05), (0.13, 0.0), (0.13, -0.02)], 8, at=(0, -0.66, 0.62), rot=(90, 0, 0), fine_family=K.BRASS)])


def terrace_belt():
    """The broad belt of a householder: brass plates cut like doors, and the key to his own."""
    plates = [_box(f"Plate{i}", "Brass", (0.3, 0.05, 0.26), (x, -0.66, 0.08), K.BRASS) for i, x in enumerate((-0.36, 0, 0.36))]
    doors = [_box(f"Door{i}", "Leather", (0.12, 0.03, 0.16), (x, -0.69, 0.05), "Leather#46301F~s4~h0.5") for i, x in enumerate((-0.36, 0, 0.36))]
    key = _moved([S.loop("Bow", "Iron", lambda u: (0.09 * np.sin(2 * np.pi * u), 0 * u, 0.09 * np.cos(2 * np.pi * u)), (0.025, 0.025), 9, 4, families=["Iron#8E8C88~r0.9~w0.8~h0.2"]), _rod("Shaft", (0, 0, -0.08), (0, 0, -0.5), 0.026, "Iron#8E8C88~r0.9~w0.8~h0.2", "Iron", 5),
                  _box("Bit", "Iron", (0.14, 0.03, 0.12), (0.07, 0, -0.42), "Iron#8E8C88~r0.9~w0.8~h0.2")], (0.7, -0.74, -0.16), (0, 6, 0))
    return _on("LowerTorso", [_belt("Belt", 0.08, "Leather#6E4632~s3~h0.6", "Leather#3E2A20~s4~h0.5", 0.18, 0.6), plates, doors, key])


def student():
    """A satchel strap, an ink-blue scarf thrown over one shoulder."""
    scarf = S.bar("ScarfEnd", "Cloth", [(0.3, -0.5, 0.86), (0.38, -0.62, 0.6), (0.4, -0.63, 0.1), (0.42, -0.64, -0.22)], [(0.13, 0.05), (0.15, 0.04), (0.17, 0.03), (0.18, 0.022)], side=(1, 0, 0), fine_family="Cloth#3A5482~s1.5", smooth=1)
    return _on("UpperTorso", [_strap("Strap", 0.62, -0.74, -0.66, HIDE_DARK, 0.05), _collar("Cloth#3A5482~s1.5", 0.12), scarf])


def student_belt():
    """The satchel, too full to close: rolled papers and a book for each day it is overdue."""
    x, y, z = -0.72, -0.78, -0.34
    hide, dark = "Leather#8E6442~s3~h0.6", "Leather#5A3E2A~s4~h0.5"
    bag = [_box("Bag", "Leather", (0.72, 0.26, 0.56), (0, 0, 0), hide), _box("Flap", "Leather", (0.74, 0.05, 0.34), (0, -0.15, 0.12), dark), _box("Tab", "Brass", (0.1, 0.04, 0.12), (0, -0.19, -0.06), K.BRASS)]
    books = [_box(f"Book{i}", "Leather", (0.11, 0.2, 0.34), (-0.24 + 0.14 * i, 0.0, 0.34 + 0.03 * (i % 2)), fam) for i, fam in enumerate(("Leather#7A3A30~s3~h0.5", "Leather#3E5A50~s3~h0.5", "Leather#4A4E72~s3~h0.5"))]
    rolls = [_rod(f"Roll{i}", (0.2 + 0.1 * i, 0, 0.1), (0.24 + 0.14 * i, 0.02, 0.62 - 0.08 * i), 0.05, "Cloth#E2D8BE~s3", "Cloth", 7) for i in range(2)]
    return _on("LowerTorso", [_belt("Belt", 0.1, "Leather#6E4E34~s3~h0.6", "Leather#46301F~s4~h0.5", 0.09, 0.6), _buckle(0.1, 0.1, y=-0.645), _moved([bag, books, rolls], (x, y, z), (0, 5, 8))])


# --------------------------------------------------------------------------
# Held, in studs, built round the point where the hand (or both hands) holds them
# --------------------------------------------------------------------------
def _basket(r: float, deep: float) -> list:
    """Woven, open at the top; the rim at z = 0."""
    return S.turned("Basket", "Bone", [(r * 0.9, 0), (r, 0.03), (r, -0.04), (r * 0.76, -deep), (0, -deep - 0.01)], 12, squash=0.78, fine_family=WICKER,
                    fine_profile=[(r * 0.86, -0.05), (r * 0.9, 0.03), (r, 0.03), (r * 1.02, -0.03)] + [(r * (0.98 - 0.045 * k) + (0.014 if k % 2 else -0.004), -0.06 - (deep - 0.08) * k / 5) for k in range(5)] + [(r * 0.75, -deep), (0, -deep - 0.01)])


def _loaf(name: str, at) -> list:
    return S.turned(name, "Bone", [(0, 0.16), (0.12, 0.13), (0.2, 0.03), (0.18, -0.06), (0, -0.07)], 9, at=at, fine_family=CRUST)


def shopping():
    """A basket on both arms: greens, apples, eggs."""
    greens = [S.turned(f"Leek{i}", "Cloth", [(0, 0.34), (0.05, 0.3), (0.035, -0.1), (0, -0.12)], 6, at=(-0.36 + 0.1 * i, 0.08, 0.1), rot=(-14, -16 + 9 * i, 0), fine_family=("Cloth#5E8A4A~s2", "Cloth#7EA45E~s2")[i % 2]) for i in range(3)]
    apples = [S.stud((x, y, 0.02), 0.13, fam, 0) for x, y, fam in ((0.05, -0.18, "Bone#B8402E~r0.7~h0.15"), (0.3, -0.12, "Bone#C8963C~r0.7~h0.15"), (0.17, 0.1, "Bone#B8402E~r0.7~h0.15"))]
    cloth_ = S.turned("Lining", "Cloth", [(0, -0.02), (0.52, 0.0)], 12, squash=0.78, fine_family=WHITE)
    handle = S.bar("Handle", "Bone", [(-0.55, 0, -0.04), (-0.4, 0, 0.42), (0, 0, 0.6), (0.4, 0, 0.42), (0.55, 0, -0.04)], [(0.04, 0.03)] * 5, segs=5, square=2, fine_family=WICKER_DARK, smooth=1)
    return _prop([_basket(0.6, 0.42), cloth_, greens, apples, handle])


def hammer():
    """A one-hand hammer, held at the grip (0, 0, 0), its head down: long enough to show beyond a broad fist."""
    iron = "Iron#5A5752~r1.1~w0.6~h0.25"
    return _prop([_rod("Handle", (0, 0, 0.28), (0, 0, -1.02), 0.05), _box("Head", "Iron", (0.26, 0.42, 0.26), (0, 0, -0.98), iron), _box("Pein", "Iron", (0.2, 0.2, 0.18), (0, 0.27, -0.98), iron),
                  _box("Wedge", "Timber", (0.1, 0.1, 0.04), (0, 0, -1.12), "Timber#B08A5A~g~s2")])


def grapes():
    """The shopping basket at the vintage: bunches heaped over the rim, two leaves on top."""
    bunches = []
    for i, (x, y, turn) in enumerate(((-0.3, -0.1, 20), (0.05, -0.17, 75), (0.32, -0.06, -30), (0.0, 0.14, 150), (-0.3, 0.16, 50), (0.3, 0.17, 115))):
        c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        for k in range(8):
            along, side = -0.15 + 0.044 * k, (0.075 - 0.008 * k) * (-1) ** k
            bunches.append(S.stud((x + along * c - side * s, y + along * s + side * c, 0.07 + 0.035 * ((k * 5) % 3)), 0.075, ("Bone#4A2450~r0.6~h0.1", "Bone#5C2E62~r0.6~h0.1", "Bone#3A1C44~r0.6~h0.1")[(i + k) % 3], 0))
    leaves = [_box(f"Leaf{i}", "Cloth", (0.24, 0.2, 0.02), (x, y, 0.2), "Cloth#5F7A3C~s2", (14, -10, a)) for i, (x, y, a) in enumerate(((-0.18, 0.02, 25), (0.2, 0.06, -40)))]
    handle = S.bar("Handle", "Bone", [(-0.55, 0, -0.04), (-0.4, 0, 0.42), (0, 0, 0.6), (0.4, 0, 0.42), (0.55, 0, -0.04)], [(0.04, 0.03)] * 5, segs=5, square=2, fine_family=WICKER_DARK, smooth=1)
    return _prop([_basket(0.6, 0.42), S.turned("Bed", "Cloth", [(0, 0.02), (0.5, 0.0)], 12, squash=0.78, fine_family="Bone#3A1C44~r0.8"), bunches, leaves, handle])


def catch():
    """The morning's catch in a flat basket."""
    fish = []
    for i, (x, y, turn) in enumerate(((-0.24, -0.1, 12), (0.1, -0.16, -8), (-0.05, 0.12, 5), (0.32, 0.06, 20))):
        body = S.bar(f"Fish{i}", "Bone", [(-0.36, 0, 0), (-0.2, 0, 0.01), (0.05, 0, 0.02), (0.26, 0, 0.0), (0.34, 0, 0)], [(0.02, 0.015), (0.09, 0.06), (0.115, 0.075), (0.04, 0.03), (0.02, 0.012)], side=(0, 1, 0), segs=6, square=2, fine_family=("Bone#8FA3AC~r0.5~h0.15", "Bone#A9B4B0~r0.5~h0.15")[i % 2], smooth=1)
        tail = _box(f"Tail{i}", "Bone", (0.12, 0.2, 0.02), (0.38, 0, 0), "Bone#6E828C~r0.6~h0.15")
        fish.append(_moved([body, tail], (x, y, 0.06 + 0.03 * i), (0, 0, turn + 90 * 0)))
    return _prop([_basket(0.72, 0.26), S.turned("Reeds", "Cloth", [(0, -0.01), (0.62, 0.0)], 12, squash=0.78, fine_family="Cloth#8A9A62~s2"), fish])


def rake():
    """A wooden hay rake, held upright, its teeth up."""
    teeth = [_rod(f"Tooth{i}", (-0.7 + 0.2 * i, 0, 2.3), (-0.7 + 0.2 * i, -0.24, 2.32), 0.026, "Timber#B8925E~g~s2", segs=4) for i in range(8)]
    return _prop([_rod("Shaft", (0, 0, -3.3), (0, 0, 2.3), 0.065), S.bar("Head", "Timber", [(-0.82, 0, 2.3), (0.82, 0, 2.3)], [(0.07, 0.06)] * 2, segs=4, square=6, fine_family="Timber#8E6238~g~s2"), teeth,
                  [_rod(f"Brace{s}", (0, 0, 1.75), (0.4 * s, 0, 2.28), 0.03, segs=4) for s in (-1, 1)]])


def broom():
    """A besom: a stick with twigs bound round its lower end."""
    twigs = [_rod(f"Twig{i}", (0.07 * np.cos(a), 0.05 * np.sin(a), -1.5), ((0.3 + 0.05 * (i % 3)) * np.cos(a), 0.2 * np.sin(a), -2.72 - 0.09 * (i % 4)), 0.022, "Timber#8E6B3A~g~s2", segs=4) for i, a in enumerate(np.linspace(0, 2 * np.pi, 11)[:-1])]
    head = S.turned("Twigs", "Timber", [(0.05, -1.36), (0.13, -1.44), (0.13, -1.72), (0.24, -2.2), (0.31, -2.66), (0, -2.6)], 10, squash=0.7, fine_family="Timber#A8834A~g~s3")
    bands = [S.turned(f"Band{k}", "Cloth", [(0.12, z + 0.05), (0.155, z + 0.03), (0.155, z - 0.03), (0.12, z - 0.05)], 10, squash=0.8, fine_family="Cloth#6E3A2A~s3") for k, z in enumerate((-1.5, -1.68))]
    return _prop([_rod("Shaft", (0, 0, -1.6), (0.03, 0, 2.2), 0.06), head, twigs, bands])


def pail():
    """A pail of milk, carried by the handle: the hand is at the top."""
    wood = "Timber#B08A5A~g~s2"
    hoops = [S.loop(f"Hoop{z}", "Iron", lambda u, z=z, r=r: (r * np.sin(2 * np.pi * u), r * np.cos(2 * np.pi * u), z + 0 * u), (0.05, 0.02), 12, 4, side=(0, 0, 1), families=["Iron#6E6A64~r1.1~w0.6~h0.2"]) for z, r in ((-0.62, 0.45), (-1.06, 0.4))]
    return _prop([S.turned("Pail", "Timber", [(0.42, -0.5), (0.46, -0.5), (0.38, -1.18), (0, -1.18)], 12, fine_family=wood), S.turned("Milk", "Bone", [(0, -0.56), (0.43, -0.56)], 12, fine_family="Bone#EFEADC~r0.5~h0.05"), hoops,
                  S.bar("Bail", "Iron", [(-0.45, 0, -0.55), (-0.34, 0, -0.16), (0, 0, 0), (0.34, 0, -0.16), (0.45, 0, -0.55)], [(0.022, 0.022)] * 5, segs=5, fine_family="Iron#6E6A64~r1.1~w0.6~h0.2", smooth=1)])


def loaf():
    return _prop([_loaf("Loaf", (0, 0, 0))])


def reading():
    """A small book, open, held in both hands."""
    lines = [S.detail(o) for s in (-1, 1) for k in range(6) for o in _box(f"Line{s}{k}", "Cloth", (0.26 - 0.05 * (k % 3), 0.01, 0.01), (s * 0.22, 0.2 - 0.08 * k, 0.07), "Cloth#4E4034~s3")[1:]]
    return _prop([_box("Cover", "Leather", (0.94, 0.68, 0.05), (0, 0, -0.03), "Leather#3E5A50~s3~h0.5"), [_box(f"Leaf{s}", "Cloth", (0.42, 0.6, 0.08), (0.22 * s, 0, 0.03), "Cloth#E6DCC2~s3", (0, -7 * s, 0)) for s in (-1, 1)], lines])


ITEMS = {"NpcDairyScarf": dairy_scarf, "NpcDairySkirt": dairy_skirt, "NpcNeighbour": neighbour, "NpcNeighbourSkirt": neighbour_skirt, "NpcFarmhandHat": farmhand_hat, "NpcFarmhandBelt": farmhand_belt,
         "NpcFisherCap": fisher_cap, "NpcFisherBelt": fisher_belt, "NpcSameCap": same_cap, "NpcSameApron": same_apron, "NpcMarketScarf": market_scarf, "NpcMarketSkirt": market_skirt,
         "NpcTerrace": terrace, "NpcTerraceBelt": terrace_belt, "NpcStudent": student, "NpcStudentBelt": student_belt}
PROPS = {"PropShopping": shopping, "PropCatch": catch, "PropGrapes": grapes, "PropHammer": hammer, "PropRake": rake, "PropBroom": broom, "PropPail": pail, "PropLoaf": loaf, "PropReading": reading}
UNIT_OF = {n: "Head" if n.endswith(("Cap", "Scarf", "Hat")) else "LowerTorso" if n.endswith(("Apron", "Belt", "Skirt")) else "UpperTorso" for n in ITEMS}
ITEMS |= PROPS
MAP_SIZE = {name: 256 if name in PROPS else 512 for name in ITEMS}
S.CAGE_OF.update({n: 0.09 if u == "LowerTorso" else 0.05 for n, u in UNIT_OF.items()})
