"""The people without a name: Hearthholm, Sedgecombe (the Riverside hamlet), Astorre, Brewham, Vessina, Siren's End and the road between, dressed like the named ones beside them.

Purpose: a milkmaid, a neighbour with a basket, a farmhand, a fisher (Hearthholm); one cap and one apron that everybody in Sedgecombe wears;
a market woman, a dwarf of the terraces, a student (Astorre); brewers and coopers, wine sellers and the vampires of the dusk, net menders and a skeleton captain, the poor family of the fishing bay, the shop people of Auramvale's coin road, the logging crew of the timber river, the people of Astorre's lower square. PROPS are what they hold, for pictures.
Quest rule for Sedgecombe: they are alike, neat and content. Nothing on them says why.
Dependencies: sculpt.py, forge.py, npc_gear.py, npc_road.py, npc_waystations.py. Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP, PROPS.
"""
from __future__ import annotations

import numpy as np
from mathutils import Matrix

import forge
import sculpt as S
import weapon_kit as K
from goods import HIDE_DARK
from npc_gear import _drop, _hug, _on, _round, _skirt, haldor_glove
from npc_road import HEAD_R, _belt, _head, _pouch
from npc_waystations import OAK, _box, _buckle, _cape, _collar, _edge, _hat, _kerchief, _moved, _prop, _rod, _strap, _vest

WORKSHOP = S
LINEN, LINEN_DARK, WHITE = "Cloth#D6CBB0~s1.5", "Cloth#A8997A~s1.5", "Cloth#E8E2D2~s1.5"
BLUE, BLUE_DARK, BLUE_PALE = "Cloth#6C8BB0~s1.5", "Cloth#46618A~s1.5", "Cloth#B8C8DC~s1.5"
WICKER, WICKER_DARK = "Bone#A8845A~s3~r1.4", "Bone#8A6A46~s3~r1.4"
CRUST = "Bone#B97F45~r1.5~h0.4"


WAIST = (0.96, 0.5)  # half width and depth of the women's waist, where a skirt starts


def _apron_skirt(ground: str, apron: str, trim: str, hem: str, length: float = 2.7, half: float = 0.4, wide=(1.3, 1.12), pattern=None) -> list:
    """A long skirt with an apron over the front; the hem has seen the yard."""
    middle = lambda v: np.abs(v - 0.5) * 2
    front = lambda u, v: (middle(v) < half) & (u < 0.82)
    line = lambda u, v: ((np.abs(middle(v) - half) < 0.014) & (u < 0.82)) | ((np.abs(u - 0.82) < 0.01) & (middle(v) < half)) | (np.abs(u - 0.9) < 0.008)
    dirt = lambda u, v: u > 0.955 + 0.025 * np.sin(v * 37) * np.sin(v * 13)
    dots = pattern or (lambda u, v: np.zeros(np.broadcast(u, v).shape, bool))
    return _skirt("Skirt", WAIST, wide, length, 7, [ground, apron, trim, hem], lambda u, v: np.where(dirt(u, v), 3, np.where(line(u, v), 2, np.where(front(u, v), 1, np.where(dots(u, v), 2, 0)))),
                  lambda u, v: 0.014 * front(u, v), train=0.08)


def _sash(family: str, z: float = 0.12, high: float = 0.09, hips=(1.075, 0.62, 0.61)) -> list:
    """hips = half width, depth in front and behind; WAISTBAND for the women's body."""
    return S.loop("Sash", "Cloth", lambda u: (*_hug(u, *hips), z + 0 * u), (high, 0.03), 24, 4, side=(0, 0, 1), square=3, families=[family])


WAISTBAND = (0.99, 0.545, 0.535)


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
    return _on("LowerTorso", [_apron_skirt(BLUE, WHITE, BLUE_DARK, "Cloth#7C7462~s1.6", pattern=_dots(44, 13, 0.1)), _sash(WHITE, hips=WAISTBAND), towel])


MOSS, OCHRE, OCHRE_DARK = "Cloth#5E7A4A~s1.5", "Cloth#C09A50~s1.5", "Cloth#7E5E2C~s1.5"


def neighbour():
    """A fringed shawl, crossed and tucked in."""
    fringe = lambda u, v: (u > 0.9) & (((v * 90) % 1) > 0.5)
    row = lambda u, v: (np.abs(u - 0.72) < 0.02) | (np.abs(u - 0.82) < 0.012)
    return _on("UpperTorso", [_cape("Shawl", [OCHRE, OCHRE_DARK], -0.05, 0.05, 0.05, lambda u, v: np.where(row(u, v) | fringe(u, v), 1, 0), lambda u, v: 0.01 * row(u, v) - 0.012 * fringe(u, v), 1.16, 6), _collar(OCHRE_DARK, 0.08)])


def neighbour_skirt():
    return _on("LowerTorso", [_apron_skirt("Cloth#6E5238~s1.5", LINEN, MOSS, "Cloth#4C3A28~s1.6", half=0.34), _sash(MOSS, hips=WAISTBAND), _pouch("Purse", (-0.62, -0.84, -0.22), 0.22, 0.26, "Cloth#8E9A6E~s1.6")])


def farmhand_hat():
    straw, dark, band = "Cloth#D0B070~s3", "Cloth#A8864A~s3", "Cloth#4F7480~s1.5"
    rows = lambda u: np.abs((u * 24) % 1 - 0.5) > 0.4
    ribbon = lambda u: (u > 0.43) & (u < 0.52)
    return _on("Head", _hat([straw, dark, band], 1.1, 0.8, 0.03, lambda u, v: np.where(ribbon(u), 2, np.where(rows(u), 1, 0)), lambda u, v: 0.02 * ribbon(u) + 0.01 * np.abs(np.sin(u * 24 * np.pi)) * ~ribbon(u), wave=0.09))


def farmhand_belt():
    """Work gloves through the belt, apples in a cloth."""
    gloves = [S.bar(f"Glove{i}", "Leather", [(x, -0.68, 0.16), (x, -0.76, 0.0), (x + 0.02, -0.78, -0.34), (x + 0.03, -0.77, -0.52)], [(0.09, 0.03), (0.09, 0.035), (0.11, 0.045), (0.05, 0.03)], side=(1, 0, 0), fine_family="Leather#A9845A~s3~h0.6", smooth=1) for i, x in enumerate((0.5, 0.68))]
    return _on("LowerTorso", [_belt("Belt", 0.08, "Leather#6E4E34~s3~h0.6", "Leather#46301F~s4~h0.5", 0.12, 0.6), _buckle(0, 0.08, y=-0.645), gloves, _pouch("Apples", (-0.6, -0.84, -0.3), 0.26, 0.3, "Cloth#B8A47C~s1.6")])


def _knit(wool: str, dark: str, bobble: str | None = None) -> list:
    """A knitted cap, rolled up over the ears."""
    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        return _head(az, np.maximum(u, 0) * (58 + 16 * behind), np.interp(u, (0, 0.35, 0.68, 0.7, 0.85, 1), (0.24, 0.19, 0.13, 0.17, 0.2, 0.15)))
    ribs = lambda u, v: np.sin(2 * np.pi * 42 * v)
    cap = S.skin("Cap", "Cloth", surf, (0, 0.2, 0.42, 0.68, 0.7, 0.85, 1), np.linspace(0, 1, 19), 0.04, lambda u, v: 0.008 * ribs(u, v) * (u > 0.1), [wool, dark], lambda u, v: ((u > 0.67) & (u < 0.72) | (ribs(u, v) < -0.6)).astype(int), fine=(150, 460))
    return [cap, S.turned("Bobble", "Cloth", [(0, 0.1), (0.1, 0.05), (0.11, -0.04), (0, -0.1)], 8, at=(0, 0, 0.88), fine_family=bobble) if bobble else []]


def fisher_cap():
    return _on("Head", _knit("Cloth#B4543A~s1.8", "Cloth#7E3626~s1.8", "Cloth#D8C8A4~s2"))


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
    return _on("LowerTorso", [_apron_skirt(TEAL, "Cloth#D8B468~s1.5", "Cloth#7E4A30~s1.5", "Cloth#4A5A54~s1.6", half=0.42), _sash(RUST, hips=WAISTBAND), beam, pans])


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
    iron = "Bone#6E7074~r0.6~s0.6"
    return _prop([_rod("Handle", (0, 0, 0.28), (0, 0, -1.32), 0.06, "Cloth#C2955F~s0.8"), _box("Head", "Iron", (0.3, 0.5, 0.3), (0, 0, -1.26), iron), _box("Pein", "Iron", (0.22, 0.22, 0.2), (0, 0.32, -1.26), iron),
                  _box("Wedge", "Timber", (0.1, 0.1, 0.04), (0, 0, -1.42), "Timber#B08A5A~g~s2")])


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


# --------------------------------------------------------------------------
# Brewham: hops, malt and barrels
# --------------------------------------------------------------------------
HOP, HOP_DARK, HOP_CONE = "Cloth#5F7F42~s1.6", "Cloth#3E5630~s1.6", "Cloth#B4BE6A~s1.8"
HOOP = "Iron#8E8A82~r1~w0.8~h0.25"


def cooper():
    """Two round hazel hoops hung flat on the chest from a strap over the left shoulder; the z stretch keeps them round on the dwarf's build."""
    def hoop(r, x, y, top, name, family):
        ring = lambda u: (x + r * np.sin(2 * np.pi * u), y + 0 * u, top - (r - r * np.cos(2 * np.pi * u)) / 0.8)
        return S.loop(name, "Timber", ring, (0.035, 0.07), 28, 4, side=(0, 1, 0), square=5, families=[family])
    square = lambda t: np.sign(t) * np.abs(t) ** 0.45
    # over the shoulder: down to the hoops in front, down to the belt behind
    back = lambda u: np.where(np.cos(2 * np.pi * u) > 0, 0.62 + 0.37 * square(np.cos(2 * np.pi * u)), 0.62 + (0.37 + 1.3 * (np.sin(2 * np.pi * u) < 0)) * square(np.cos(2 * np.pi * u)))
    strap = S.loop("HoopStrap", "Leather", lambda u: (0.5 + 0 * u, -0.66 * square(np.sin(2 * np.pi * u)), back(u)), (0.09, 0.03), 24, 4, side=(1, 0, 0), square=5, families=["Cloth#6E4A2C~s0.7"])
    return _on("UpperTorso", [strap, hoop(0.56, 0.44, -0.62, 0.42, "HoopA", "Cloth#CFA76C~s0.8"), hoop(0.46, 0.54, -0.68, 0.38, "HoopB", "Cloth#A67A46~s0.8")])


def closed_glove():
    """The smith's glove with a real front: the fan it ended in let the skin through when seen from the end."""
    return haldor_glove() + _on("Hand", [_box("Fist", "Leather", (0.98, 0.98, 0.1), (0, 0, -0.165), "Leather#3E302A~s3~h0.6")])


def _work_apron(hide: str, rim: str, stain: str, length: float, seed: float) -> list:
    """A leather apron cut up the middle to move in, darker where the work wets it."""
    edge = lambda u, v: np.minimum((1 - u) * 1.5, (0.5 - np.abs(v - 0.5)) * 1.8)
    slit = lambda u, v: (np.abs(v - 0.5) < 0.008) & (u > 0.35)
    wet = lambda u, v: u > 0.7 + 0.07 * np.sin(v * 15 + seed) + 0.03 * np.sin(v * 43)
    return S.skin("Apron", "Leather", _drop(0.12, length, lambda u: 0.92 + 0.07 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.045, lambda u, v: 0.012 * (edge(u, v) < 0.05) - 0.014 * slit(u, v), [hide, rim, stain],
                  lambda u, v: np.where((edge(u, v) < 0.05) | slit(u, v), 1, np.where(wet(u, v), 2, 0)), fine=(200, 220))


def _mallet(x: float, y: float) -> list:
    """A cooper's mallet hung head up in a belt loop."""
    return [_rod("MalletHandle", (x, y, 0.0), (x + 0.03, y - 0.03, -0.72), 0.04, "Timber#C29A62~g~s2"), S.bar("MalletHead", "Timber", [(x - 0.2, y - 0.02, 0.06), (x + 0.2, y - 0.02, 0.06)], [(0.12, 0.12)] * 2, segs=8, square=2, fine_family="Timber#8E6238~g~s2")]


def cooper_apron():
    """Smaller hoops hang at the other hip."""
    rings = [S.loop(f"Ring{i}", "Iron", lambda u, i=i: (-0.66 + 0.02 * i + (0.24 - 0.03 * i) * np.sin(2 * np.pi * u), -0.76 - 0.04 * i + 0 * u, -0.24 + (0.27 - 0.03 * i) * np.cos(2 * np.pi * u)), (0.02, 0.06), 14, 4, families=["Cloth#C8A067~s0.8"]) for i in range(2)]
    return _on("LowerTorso", [_work_apron("Cloth#A9743F~s0.7", "Cloth#5E3C20~s0.7", "Cloth#86582E~s0.7", 1.9, 0.0), _belt("Belt", 0.1, "Leather#5E4632~s3~h0.6", "Leather#3A2A20~s4~h0.5", 0.1, 0.68), rings, _mallet(0.6, -0.84)])


def hop_hat():
    """A straw hat with a hop bine wound round it: leaves and pale cones."""
    straw, dark = "Cloth#DCC284~s3", "Cloth#B49556~s3"
    rows = lambda u: np.abs((u * 22) % 1 - 0.5) > 0.4
    hat = _hat([straw, dark], 1.18, 0.78, 0.1, lambda u, v: rows(u).astype(int), lambda u, v: 0.01 * np.abs(np.sin(u * 22 * np.pi)), wave=0.05)
    round_ = lambda a, r, z: (r * np.sin(a), r * np.cos(a), z)
    bine = S.loop("Bine", "Cloth", lambda u: (0.76 * np.sin(2 * np.pi * u), 0.76 * np.cos(2 * np.pi * u), 0.44 + 0.03 * np.sin(10 * np.pi * u)), (0.05, 0.05), 18, 4, side=(0, 0, 1), families=[HOP_DARK])
    leaves, cones = [], []
    for k in range(11):
        a = 2 * np.pi * k / 11 + 0.2
        leaves.append(_box(f"Leaf{k}", "Cloth", (0.24, 0.05, 0.2), round_(a, 0.83, 0.45 + 0.03 * (-1) ** k), (HOP, HOP_DARK)[k % 2], (-14, 24 * (-1) ** k, -np.degrees(a))))
    for k, a in enumerate(np.radians((150, 172, 196, 214, 20, 48))):
        cones.append(S.turned(f"Cone{k}", "Cloth", [(0, 0.11), (0.06, 0.07), (0.085, 0.0), (0.05, -0.1), (0, -0.13)], 7, at=round_(a, 0.9, 0.42 - 0.05 * (k % 2)), fine_family=HOP_CONE))
    return _on("Head", [hat, bine, leaves, cones])


def hop_skirt():
    """Green, with a clean apron and a row of hop cones stitched along its hem."""
    def cones(u, v):
        x, z = (v * 40) % 1 - 0.5, (u - 0.75) / 0.05
        return (np.hypot(x * 1.5, z) < 0.62) | (np.abs(u - 0.8) < 0.004)
    return _on("LowerTorso", [_apron_skirt(HOP, "Cloth#EADFC4~s1.5", HOP_DARK, "Cloth#4A5236~s1.6", half=0.44, pattern=cones), _sash("Cloth#8A5A34~s1.5", hips=WAISTBAND), _pouch("Purse", (0.64, -0.84, -0.2), 0.2, 0.24, "Leather#7A5536~s3~h0.5")])


def buyer_skirt():
    """A good dark skirt with two bands of braid, no apron: this one is buying."""
    braid = lambda u: (np.abs(u - 0.78) < 0.014) | (np.abs(u - 0.84) < 0.008)
    key = [S.loop("KeyRing", "Iron", lambda u: (0.62 + 0.09 * np.sin(2 * np.pi * u), 0 * u - 0.74, -0.12 + 0.09 * np.cos(2 * np.pi * u)), (0.018, 0.018), 9, 4, families=[HOOP])] + [_rod(f"Key{i}", (0.6 + 0.05 * i, -0.75 - 0.02 * i, -0.2), (0.57 + 0.1 * i, -0.77, -0.46), 0.02, HOOP, "Iron", 4) for i in range(2)]
    return _on("LowerTorso", [_skirt("Skirt", WAIST, (1.34, 1.16), 2.72, 7, ["Cloth#4E3A5C~s1.5", "Cloth#D0A6B8~s1.5"], lambda u, v: braid(u).astype(int), lambda u, v: 0.01 * braid(u), train=0.1), _sash("Cloth#8A5E7A~s1.5", hips=WAISTBAND), key])


def malt_cap():
    """A soft cap sewn from sacking, pale with malt dust on top."""
    sack, dust, band = "Cloth#B8A07A~s2.4", "Cloth#DCD0B4~s2.4", "Cloth#7E6848~s2.4"

    def surf(u, v):
        az = (v - 0.5) * 360
        lean = 0.1 * np.sin(np.radians(az)) * np.sin(np.pi * np.clip(u, 0, 1))
        return _head(az, np.maximum(u, 0) * 62, np.interp(u, (0, 0.4, 0.7, 0.82, 0.84, 1), (0.2, 0.3, 0.3, 0.13, 0.16, 0.15)) + lean + 0.02 * np.cos(np.radians(az) * 6) * np.sin(np.pi * np.clip(u / 0.84, 0, 1)))
    return _on("Head", S.skin("Cap", "Cloth", surf, (0, 0.2, 0.42, 0.62, 0.74, 0.82, 0.84, 1), np.linspace(0, 1, 21), 0.04, lambda u, v: 0.01 * (u > 0.83), [sack, dust, band], lambda u, v: np.where(u > 0.83, 2, np.where(u < 0.34 + 0.06 * np.sin(v * 25), 1, 0)), fine=(170, 420)))


def malt_apron():
    """Half a malt sack for an apron, the barley ear of the maltings still printed on it."""
    def ear(u, v):
        x, z = (v - 0.5) * 1.7, 0.52 - u
        grain = (np.abs(np.abs(x) - 0.075) < 0.055 - 0.5 * np.abs((z * 14) % 1 - 0.5) * 0.09) & (z > -0.06) & (z < 0.28) & (np.abs((z * 14) % 1 - 0.5) < 0.42)
        return grain | ((np.abs(x) < 0.014) & (z > -0.24) & (z < 0.3))
    edge = lambda u, v: np.minimum((1 - u) * 1.5, (0.5 - np.abs(v - 0.5)) * 1.8)
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.7, lambda u: 0.88 + 0.08 * u, folds=0.03), (0, 0.35, 0.7, 1), np.linspace(0, 1, 11), 0.035, lambda u, v: 0.008 * (edge(u, v) < 0.05), ["Cloth#C2AA80~s2.6", "Cloth#8E7650~s2.6", "Cloth#7A4A30~s2"],
                   lambda u, v: np.where(ear(u, v), 2, np.where(edge(u, v) < 0.05, 1, 0)), fine=(240, 260))
    rope = S.loop("Rope", "Cloth", lambda u: (*_hug(u, 1.075, 0.64, 0.6), 0.13 + 0 * u), (0.05, 0.05), 24, 4, side=(0, 0, 1), relief=lambda u, v: 0.014 * np.sin(2 * np.pi * (2 * v + 40 * u)), families=["Cloth#A08050~s2.4"])
    ends = [_rod(f"End{s}", (0.1 * s, -0.7, 0.1), (0.16 * s, -0.78, -0.34), 0.03, "Cloth#A08050~s2.4", "Cloth", 5) for s in (-1, 1)]
    return _on("LowerTorso", [apron, rope, ends])


def drinker_hat():
    """A brown felt hat pushed back, a tally stick in the band: that is how the tavern keeps count."""
    felt, band = "Cloth#6E5A40~s1.2", "Cloth#9A5A34~s1.5"
    return _on("Head", [_hat([felt, band], 1.02, 0.86, -0.04, lambda u, v: ((u > 0.44) & (u < 0.52)).astype(int), lambda u, v: 0.02 * ((u > 0.44) & (u < 0.52)), wave=0.1),
                        _box("Tally", "Timber", (0.09, 0.05, 0.5), (0.58, -0.56, 0.62), "Timber#C8A06A~g~s2", (0, 18, 46)), [_box(f"Notch{k}", "Timber", (0.1, 0.06, 0.02), (0.56 + 0.028 * k, -0.575, 0.6 + 0.085 * k), "Timber#5E4226~s2", (0, 18, 46)) for k in range(3)]])


def drinker_vest():
    """A rust-brown waistcoat with horn buttons, let out once at the side."""
    seam = lambda u, v: (np.abs(v - 0.5) < 0.004) | (u > 0.965) | (u < 0.03)
    buttons = [S.turned(f"Horn{k}", "Bone", [(0, 0.03), (0.05, 0.025), (0.06, -0.01)], 8, at=(0.06, -0.57, 0.4 - 0.27 * k), rot=(90, 0, 0), fine_family="Bone#E0D0A8~r0.8~h0.2") for k in range(4)]
    return _on("UpperTorso", [_vest(["Cloth#9A5A38~s1.5", "Cloth#5E3420~s1.5"], relief=lambda u, v: 0.008 * seam(u, v), region=lambda u, v: seam(u, v).astype(int)), buttons])


# --------------------------------------------------------------------------
# Vessina Sangrata: wine by day, black and garnet at dusk
# --------------------------------------------------------------------------
GARNET, GARNET_DARK, NIGHT, NIGHT_DARK, OLD_GOLD = "Cloth#7A2236~s1.4", "Cloth#4C1424~s1.4", "Cloth#262230~s1.3", "Cloth#17141E~s1.3", "Cloth#C2A052~s1.6"


def wine_apron():
    """The same trade as in Brewham, but the wet here is wine."""
    bungs = [S.turned(f"Bung{i}", "Bone", [(0, 0.09), (0.07, 0.08), (0.055, -0.09), (0, -0.09)], 8, at=(-0.78 + 0.17 * i, -0.8, -0.16 - 0.03 * (i % 2)), fine_family="Bone#C89A64~r1.5~h0.3") for i in range(3)]
    return _on("LowerTorso", [_work_apron("Cloth#B79B72~s0.7", "Cloth#5E4A34~s0.7", "Cloth#7E3448~s0.7", 2.1, 2.0), _belt("Belt", 0.1, "Leather#4E3428~s3~h0.6", "Leather#2E1E18~s4~h0.5", 0.1, 0.68), _mallet(0.6, -0.84), bungs])


def vine_veil():
    """Black lace pinned over the hair, as the older streets still wear it."""
    eye = lambda u, v: np.hypot((v * 34 + 0.5 * (np.floor(u * 12) % 2)) % 1 - 0.5, (u * 12) % 1 - 0.5) < 0.2
    return _on("Head", _kerchief([NIGHT, "Cloth#6E5A6A~s1.5"], lambda u, v: ((u > 0.95) | (eye(u, v) & (u > 0.35))).astype(int), drop=70))


def vine_skirt():
    """Wine red; a vine with grapes runs round it above the hem."""
    def vine(u, v):
        a = v * 2 * np.pi * 9
        stem = np.abs(u - 0.78 - 0.035 * np.sin(a)) < 0.007
        x = (v * 9) % 1
        berry = np.zeros(np.broadcast(u, v).shape, bool)
        for dx, dz in ((0, 0), (-0.05, 0), (0.05, 0), (-0.025, 0.026), (0.025, 0.026), (0, 0.052)):
            berry = berry | (np.hypot((x - 0.75 - dx) * 1.0, (u - 0.775 - dz) * 2.2) < 0.03)
        return stem | berry
    return _on("LowerTorso", [_apron_skirt(GARNET, "Cloth#3A3246~s1.4", OLD_GOLD, GARNET_DARK, half=0.36, pattern=vine), _sash(NIGHT, hips=WAISTBAND), _pouch("Purse", (-0.64, -0.84, -0.2), 0.2, 0.24, GARNET_DARK)])


def dusk_cape():
    """A short evening cape, thrown back over the shoulders, its garnet lining turned out along the edge."""
    turned = lambda u, v: np.minimum(v, 1 - v) < 0.07
    line = lambda u, v: (np.abs(u - 0.93) < 0.012) | (np.abs(np.minimum(v, 1 - v) - 0.076) < 0.006)
    high = lambda u, v: np.where(u > 0.5, 1, 0)

    def collar(u, v):
        a = 2 * np.pi * (0.16 + 0.68 * v)
        r = 0.6 + 0.16 * np.maximum(u, 0)
        return -r * np.sin(a), 0.08 - r * 0.86 * np.cos(a), 0.84 + (0.16 + 0.24 * np.clip(-np.cos(a), 0, 1)) * u
    stand = S.skin("Stand", "Cloth", collar, (0, 1), np.linspace(0, 1, 13), 0.05, None, [NIGHT_DARK, GARNET], high, fine=(60, 300))
    chain = S.bar("Chain", "Brass", [(-0.5, -0.6, 0.72), (-0.2, -0.64, 0.6), (0.2, -0.64, 0.6), (0.5, -0.6, 0.72)], [(0.022, 0.02)] * 4, segs=4, square=2, fine_family=K.BRASS)
    pins = [S.turned(f"Pin{s}", "Brass", [(0, 0.05), (0.08, 0.04), (0.1, -0.02)], 8, at=(0.52 * s, -0.6, 0.72), rot=(90, 0, 0), fine_family=K.BRASS) for s in (-1, 1)]
    return _on("UpperTorso", [_cape("Cape", [NIGHT, GARNET, OLD_GOLD], 0.2, -0.95, 0.2, lambda u, v: np.where(line(u, v), 2, np.where(turned(u, v), 1, 0)), lambda u, v: 0.02 * turned(u, v), 1.24, 6), stand, chain, pins])


def dusk_sash():
    """A garnet sash, and a rolled card with a black ribbon: an invitation, not an order."""
    tail = [S.bar(f"SashTail{i}", "Cloth", [(-0.5 - 0.1 * i, -0.62, 0.06), (-0.56 - 0.1 * i, -0.72, -0.1), (-0.6 - 0.12 * i, -0.72, -0.66 - 0.16 * i)], [(0.09, 0.03), (0.11, 0.026), (0.13, 0.014)], side=(1, 0, 0), square=3, fine_family=GARNET, smooth=1) for i in range(2)]
    card = _moved([_rod("Card", (0, 0, -0.3), (0, 0, 0.3), 0.07, "Cloth#E8DEC8~s2", "Cloth", 8), _rod("Ribbon", (0, 0, -0.05), (0, 0, 0.05), 0.08, NIGHT_DARK, "Cloth", 8)], (0.5, -0.72, 0.14), (0, 24, 0))
    return _on("LowerTorso", [_sash(GARNET, 0.12, 0.17), tail, card])


def dusk_comb():
    """A tall gilt comb behind the crown of hair, a black veil falling from it."""
    def fall(u, v):
        x = (v - 0.5) * 2
        return x * np.interp(u, (0, 0.3, 1), (0.4, 0.78, 0.96)), 0.5 + 0.42 * np.minimum(u * 2.2, 1) - 0.12 * np.abs(x) ** 2 + 0.02 * np.cos(v * 4 * np.pi) * u, 1.12 - 0.1 * np.abs(x) ** 2 - 1.9 * np.maximum(u - 0.06, 0)
    eye = lambda u, v: np.hypot((v * 12 + 0.5 * (np.floor(u * 16) % 2)) % 1 - 0.5, (u * 16) % 1 - 0.5) < 0.17
    veil = S.skin("Veil", "Cloth", fall, (0, 0.06, 0.18, 0.3, 0.4545, 0.7, 1), np.linspace(0, 1, 13), 0.025, None, [NIGHT, "Cloth#5E4A58~s1.5"], lambda u, v: ((np.minimum((1 - u) * 1.6, 0.5 - np.abs(v - 0.5)) < 0.03) | eye(u, v)).astype(int), fine=(240, 240))
    teeth = [S.bar(f"Tine{k}", "Brass", [(0.13 * k, 0.4, 0.62), (0.16 * k, 0.42, 1.18 - 0.02 * k * k)], [(0.03, 0.02), (0.045, 0.02)], segs=4, square=4, fine_family=K.BRASS) for k in range(-3, 4)]
    top = S.bar("Arch", "Brass", [(0.5 * np.sin(t), 0.42, 0.78 + 0.46 * np.cos(t)) for t in np.linspace(-1.3, 1.3, 7)], [(0.05, 0.03)] * 7, segs=4, square=3, fine_family=K.BRASS)
    stones = [S.stud((0.5 * np.sin(t), 0.38, 0.78 + 0.46 * np.cos(t)), 0.05, "Gem#8E2440~s0.15~h0", 0) for t in (-0.8, 0, 0.8)]
    return _on("Head", [veil, teeth, top, stones])


def dusk_gown():
    """Black, open in front over garnet, with a scalloped gold edge."""
    middle = lambda v: np.abs(v - 0.5) * 2
    front = lambda u, v: middle(v) < 0.12 + 0.24 * u
    line = lambda u, v: np.abs(middle(v) - 0.12 - 0.24 * u) < 0.016
    scallop = lambda u, v: np.abs(u - 0.91 + 0.02 * np.abs(np.sin(v * 24 * np.pi))) < 0.007
    diamond = lambda u, v: (np.abs((v * 44) % 1 - 0.5) + np.abs((u * 13) % 1 - 0.5) < 0.2) & front(u, v)
    paint = lambda u, v: np.where(line(u, v) | scallop(u, v), 2, np.where(diamond(u, v), 3, np.where(front(u, v), 1, 0)))
    gown = _skirt("Gown", WAIST, (1.42, 1.24), 2.9, 8, [NIGHT, GARNET, OLD_GOLD, GARNET_DARK], paint, lambda u, v: 0.012 * line(u, v) - 0.01 * front(u, v), train=0.18)
    clasp = S.turned("Clasp", "Brass", [(0, 0.06), (0.1, 0.05), (0.13, -0.02)], 8, at=(0, -0.59, 0.12), rot=(90, 0, 0), fine_family=K.BRASS)
    return _on("LowerTorso", [gown, _sash(GARNET_DARK, 0.12, 0.13, WAISTBAND), clasp])


# --------------------------------------------------------------------------
# Siren's End: nets, bone and weather
# --------------------------------------------------------------------------
OILSKIN, OILSKIN_DARK = "Bone#C8962E~r0.8~h0.2", "Bone#8E6A20~r1~h0.2"


def mender_cap():
    return _on("Head", _knit("Cloth#3E5468~s1.8", "Cloth#26384A~s1.8"))


def mender_belt():
    """Netting needles in a canvas roll, a ball of tarred twine."""
    canvas = "Cloth#A89878~s2"
    needles = [_box(f"Needle{i}", "Bone", (0.07, 0.03, 0.42), (0.5 + 0.12 * i, -0.76, 0.02 + 0.03 * (i % 2)), "Bone#E2D6BA~r1~h0.2", (0, 3 * (i - 1), 0)) for i in range(3)]
    twine = S.turned("Twine", "Cloth", [(0, 0.17), (0.11, 0.13), (0.17, 0), (0.11, -0.13), (0, -0.17)], 10, at=(-0.62, -0.82, -0.26), rot=(20, 0, 0), fine_family="Cloth#5E4A34~s3")
    return _on("LowerTorso", [_belt("Belt", 0.1, "Leather#5E4632~s3~h0.6", "Leather#3A2A20~s4~h0.5", 0.09, 0.6), _buckle(0, 0.1, y=-0.645), _box("Roll", "Cloth", (0.48, 0.1, 0.34), (0.62, -0.7, -0.1), canvas), needles,
                              _rod("Cord", (-0.6, -0.68, 0.08), (-0.62, -0.8, -0.12), 0.018, "Cloth#5E4A34~s3", "Cloth", 4), twine])


def slip_apron():
    """Canvas, white with bone dust; pegs of leviathan bone in the pocket and a folding rule cut from the same."""
    edge = lambda u, v: np.minimum((1 - u) * 1.5, (0.5 - np.abs(v - 0.5)) * 1.8)
    dust = lambda u, v: u > 0.52 + 0.1 * np.sin(v * 11) + 0.04 * np.sin(v * 37)
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.75, lambda u: 0.94 + 0.06 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.045, lambda u, v: 0.012 * (edge(u, v) < 0.05), ["Cloth#6E6656~s2.2", "Leather#4A3828~s4~h0.5", "Cloth#A8A290~s2.2"],
                   lambda u, v: np.where(edge(u, v) < 0.05, 1, np.where(dust(u, v), 2, 0)), fine=(200, 220))
    bone = "Bone#E6DCC4~r1~h0.25"
    pocket = _box("Pocket", "Leather", (0.8, 0.12, 0.4), (-0.36, -0.76, -0.24), "Leather#5E4632~s3~h0.6")
    pegs = [_rod(f"Peg{i}", (-0.66 + 0.15 * i, -0.76, -0.1), (-0.68 + 0.17 * i, -0.77, 0.16 + 0.05 * (i % 2)), 0.05, bone, "Bone", 6) for i in range(5)]
    rule = _moved([_box("RuleA", "Bone", (0.08, 0.03, 0.62), (0, 0, 0), bone), _box("RuleB", "Bone", (0.08, 0.03, 0.5), (0.1, -0.02, -0.04), bone, (0, -14, 0))], (0.62, -0.78, -0.24), (0, 8, 0))
    return _on("LowerTorso", [apron, _belt("Belt", 0.1, "Leather#5E4632~s3~h0.6", "Leather#3A2A20~s4~h0.5", 0.11, 0.68), pocket, pegs, rule])


def souwester():
    """The oiled hat of every pier: short in front, long behind, so the rain runs past the collar."""
    def surf(u, v):
        a = 2 * np.pi * v
        behind = np.clip(np.cos(a), 0, 1)
        at = (0, 0.16, 0.34, 0.5, 0.56, 0.6, 1)
        r = np.interp(u, at, (0.01, 0.38, 0.62, 0.72, 0.75, 0.78, 0.98)) + np.clip((u - 0.6) / 0.4, 0, 1) * 0.42 * behind
        z = np.interp(u, at, (0.9, 0.88, 0.76, 0.46, 0.36, 0.33, 0.28)) - np.clip((u - 0.6) / 0.4, 0, 1) * (0.5 * behind + 0.02)
        return r * np.sin(a), r * np.cos(a), z
    seam = lambda u, v: (np.abs((v * 6) % 1 - 0.5) > 0.485) & (u < 0.55)
    hat = S.skin("Hat", "Leather", surf, (0, 0.16, 0.34, 0.5, 0.56, 0.6, 1), np.linspace(0, 1, 21), 0.05, lambda u, v: 0.014 * seam(u, v) + 0.016 * (u > 0.95) + 0.014 * ((u > 0.5) & (u < 0.58)), [OILSKIN, OILSKIN_DARK], lambda u, v: (seam(u, v) | (u > 0.95) | ((u > 0.5) & (u < 0.58))).astype(int), fine=(200, 420))
    return _on("Head", hat)


def net():
    """A net over the knees, held by its head rope between two hands: corks above, the meshes falling forward."""
    line, tar = "Cloth#8A7650~s2.4", "Cloth#5E4A34~s2.4"
    wide, deep = 1.15, 1.5
    at = lambda x, t: (x * (1 + 0.12 * t) + 0.02 * np.sin(9 * t + 4 * x), -0.08 - 0.34 * np.sin(min(t, 0.5) * np.pi) - 0.16 * max(t - 0.5, 0), 0.02 - 0.1 * np.cos(x * 1.6) * (1 - t) - deep * max(t - 0.12, 0) ** 1.3 + 0.05 * np.cos(5 * x) * t)
    cords = []
    for way in (-1, 1):
        for k in range(-5, 13):
            pts = []
            for j in range(9):
                t = j / 8
                x = -wide + 2 * wide * (k + 5 * t) / 12 if way > 0 else wide - 2 * wide * (k + 5 * t) / 12
                if abs(x) <= wide + 0.001:
                    pts.append(at(x, t))
            if len(pts) > 1:
                cords.append(S.bar(f"Mesh{way}{k}", "Cloth", pts, [(0.017, 0.017)] * len(pts), segs=3, fine_family=line))
    edge = lambda f: [f(q) for q in np.linspace(-1, 1, 9)]
    ropes = [S.bar("HeadRope", "Cloth", edge(lambda q: at(wide * q, 0)), [(0.034, 0.034)] * 9, segs=5, fine_family=tar), S.bar("FootRope", "Cloth", edge(lambda q: at(wide * q, 1)), [(0.03, 0.03)] * 9, segs=5, fine_family=tar)]
    corks = [S.turned(f"Cork{i}", "Bone", [(0, 0.09), (0.075, 0.07), (0.09, 0), (0.075, -0.07), (0, -0.09)], 8, at=at(x, 0), rot=(0, 90, 0), fine_family=("Bone#C89A64~r1.5~h0.3", "Bone#A8483A~r1.3~h0.2")[i % 2]) for i, x in enumerate((-0.78, -0.4, 0.0, 0.4, 0.78))]
    return _prop([cords, ropes, corks])


# --------------------------------------------------------------------------
# The road between the towns: a shepherd
# --------------------------------------------------------------------------
FLEECE, FLEECE_DARK = "Cloth#EEE4CC~s3~h1.4", "Cloth#D3C5A8~s3~h1.4"


def shepherd():
    """A whole sheepskin over the shoulders, wool outward, tied by its forelegs on the chest."""
    curl = lambda u, v: np.sin(v * 150 + 2.6 * np.sin(u * 41 + 1.7 * np.sin(v * 23))) * np.sin(u * 62 + 2.2 * np.sin(v * 71))  # tight locks, no stripes
    ragged = lambda u, v: 0.05 * np.sin(v * 47) * np.sin(v * 19)
    skin = _cape("Fleece", [FLEECE, FLEECE_DARK, "Cloth#CDA878~s1.2"], -0.1, -0.85, 0.045, lambda u, v: np.where(u > 0.97 + ragged(u, v), 2, np.where(curl(u, v) < -0.5, 1, 0)), lambda u, v: 0.045 * curl(u, v) + 0.03, 1.24, 4)
    lining = _moved(_cape("Lining", ["Cloth#D2AE80~s1.2"], -0.08, -0.82, 0.045, wide=1.24, folds=4), (0, 0, 0))
    for o in lining:  # just inside the wool: the hide side, light, for when an arm goes up
        o.data.transform(Matrix.Diagonal((0.968, 0.95, 1, 1)))
    legs = [S.bar(f"Foreleg{s}", "Cloth", [(0.46 * s, -0.7, 0.42), (0.2 * s, -0.8, 0.3), (0.04 * s, -0.84, 0.2), (0.13 * s, -0.85, -0.16), (0.16 * s, -0.84, -0.42)], [(0.16, 0.06), (0.11, 0.06), (0.07, 0.06), (0.09, 0.05), (0.05, 0.03)], side=(1, 0, 0), fine_family=(FLEECE, FLEECE_DARK)[s > 0], smooth=1) for s in (-1, 1)]
    return _on("UpperTorso", [skin, lining, legs, S.turned("Knot", "Cloth", [(0, 0.1), (0.1, 0.05), (0.1, -0.05), (0, -0.1)], 8, at=(0, -0.88, 0.2), rot=(90, 0, 0), fine_family=FLEECE_DARK)])


def shepherd_hood():
    """A close grey hood of felted wool, a braided edge round the face."""
    wool, edge = "Cloth#7C8088~s1.8", "Cloth#C8A25A~s1.8"
    braid = lambda u, v: 0.5 + 0.5 * np.sin(v * 190)
    return _on("Head", _kerchief([wool, edge], lambda u, v: ((u > 0.93) & (braid(u, v) > 0.25)).astype(int), drop=92, puff=0.16))


def shepherd_belt():
    """A felt kilt over the trousers, a wooden flute and a sheep bell at the belt."""
    felt, dark = "Cloth#6A5A4A~s1.8", "Cloth#B49A64~s1.8"
    band = lambda u, v: (np.abs(u - 0.82) < 0.035) & (np.abs((v * 34) % 1 - 0.5) < 0.3)
    kilt = _skirt("Kilt", (1.05, 0.565), (1.24, 0.86), 1.25, 6, [felt, dark], lambda u, v: (band(u, v) | (u > 0.965)).astype(int), lambda u, v: 0.008 * band(u, v))
    flute = [_rod("Flute", (0.56, -0.72, 0.12), (0.72, -0.84, -0.66), 0.045, "Timber#B08A5A~g~s2")] + [S.stud((0.62 + 0.034 * k, -0.81 - 0.025 * k, -0.16 - 0.15 * k), 0.018, "Timber#4A3420~s2", 0) for k in range(3)]
    bell = S.turned("Bell", "Brass", [(0, 0.1), (0.06, 0.09), (0.09, -0.02), (0.13, -0.12), (0.1, -0.12), (0, -0.1)], 9, at=(-0.62, -0.8, -0.18), fine_family=K.BRASS)
    return _on("LowerTorso", [kilt, _belt("Belt", 0.1, "Leather#6E4E34~s3~h0.6", "Leather#46301F~s4~h0.5", 0.1, 0.62), _buckle(0, 0.1, y=-0.665), flute, bell, _rod("Strap", (-0.62, -0.7, 0.06), (-0.62, -0.8, -0.1), 0.02, "Leather#6E4E34~s3~h0.6", "Leather", 4)])


def crook():
    """A shepherd's crook, held upright."""
    bend = [(0.0, 0, 2.5)] + [(0.3 - 0.3 * np.cos(t), 0, 2.55 + 0.34 * np.sin(t)) for t in np.linspace(0.3, 4.1, 9)]
    return _prop([S.bar("Shaft", "Timber", [(0.03, 0, -3.3), (-0.02, 0.02, -1), (0.02, 0, 1.2), *bend], [(0.06, 0.06)] * 4 + [(0.055, 0.055)] * 7 + [(0.04, 0.04), (0.05, 0.05)], segs=6, square=2, fine_family="Timber#8E6A42~g~s2"),
                  S.turned("Binding", "Cloth", [(0.06, 0.12), (0.085, 0.1), (0.085, -0.1), (0.06, -0.12)], 8, at=(0.0, 0, 2.1), fine_family="Cloth#B4543A~s2")])


# --------------------------------------------------------------------------
# Siren's End: a captain dead for generations. Clean, dry bone; nothing under it and nothing on it
# --------------------------------------------------------------------------
BONE, BONE_DARK, HOLLOW = "Bone#F2E9D4~r1~h0.2", "Bone#B8A684~r1.1~h0.2", "Bone#241E1C~r1.6~h0"
NAVY, NAVY_DARK, PIPING, SALT = "Cloth#2C3A52~s1.6", "Cloth#1C2536~s1.5", "Cloth#EFE4C8~s1.6", "Cloth#A4ADB2~s2"


def captain_skull():
    """Worn instead of the head, which the game hides: eye sockets, nose, cheekbones and a shut jaw with its teeth, all of them real shape."""
    bump = lambda d: np.exp(-d ** 2)
    step = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))

    def place(u, v):
        """The spot on the plain head, in shares of its radius: across, up, and how far it faces forward."""
        az, pol = (v - 0.5) * 360, np.clip(u, 0, 1) * 180
        x, y, z = _head(az, pol, 0)
        return az, pol, x / HEAD_R, z / HEAD_R, step(-y / HEAD_R, 0.25, 0.7)

    def socket(X, Z):
        """0 in the middle of a socket, 1 at its rim: a rounded square that droops outward."""
        x, z = np.abs(X) - 0.4, Z + 0.03 + 0.3 * (np.abs(X) - 0.4)
        return (np.abs(x / 0.255) ** 2.6 + np.abs(z / 0.235) ** 2.6) ** (1 / 2.6)

    def nose(X, Z):
        """An upturned heart."""
        half = 0.035 + 0.115 * step(-Z, 0.24, 0.47)
        return np.maximum(np.abs(np.abs(X) - 0.02) / half, np.abs(Z + 0.375) / 0.135)

    def surf(u, v):
        az, pol, X, Z, front = place(u, v)
        side = 1 - front
        lift = 0.0 * X
        lift = lift - 0.2 * front * (1 - step(socket(X, Z), 0.62, 1.12))
        lift = lift + 0.05 * front * bump((Z - 0.27) / 0.1) * bump((np.abs(X) - 0.4) / 0.36)          # brow
        lift = lift + 0.05 * front * bump(X / 0.12) * bump((Z + 0.08) / 0.16)                          # bridge of the nose
        lift = lift - 0.1 * front * (1 - step(nose(X, Z), 0.6, 1.25))
        lift = lift + 0.07 * bump((np.abs(az) - 47) / 20) * bump((Z + 0.3) / 0.1)                      # cheekbone, running back as an arch
        lift = lift - 0.13 * bump((np.abs(az) - 58) / 24) * bump((Z + 0.62) / 0.2)                     # the hollow under it
        lift = lift - 0.07 * bump((np.abs(az) - 78) / 22) * bump((Z - 0.02) / 0.26)                    # temple
        lift = lift + 0.045 * front * bump(X / 0.42) * bump((Z + 0.66) / 0.17)                         # the teeth stand forward
        lift = lift + 0.05 * front * bump(X / 0.3) * bump((Z + 0.95) / 0.12) - 0.1 * step(-Z, 0.5, 0.9) * side
        return _head(az, pol, lift + 0.012)

    def teeth(X, Z):
        z = Z - 0.05 * X ** 2 / 0.25
        gap = (np.abs((X * 7.6) % 1 - 0.5) > 0.42) & (z < -0.52) & (z > -0.82)
        bite = np.abs(z + 0.67) < 0.012
        return (np.abs(X) < 0.52) & (gap | bite), (np.abs(X) < 0.52) & (z < -0.53) & (z > -0.81)

    def crack(X, Z):
        return (np.abs(X - 0.3 - 0.07 * np.sin(Z * 21) - 0.12 * (Z - 0.6)) < 0.009) & (Z > 0.36) & (Z < 0.86)

    def relief(u, v):
        az, pol, X, Z, front = place(u, v)
        line, row = teeth(X, Z)
        f = front > 0.5
        seam = np.abs(np.abs(az) - 104 - 5 * np.sin(pol * 0.9)) < 0.9
        return 0.016 * (row & f) - 0.03 * (line & f) - 0.014 * (crack(X, Z) & f) - 0.008 * (seam & (pol < 88))

    def region(u, v):
        az, pol, X, Z, front = place(u, v)
        line, row = teeth(X, Z)
        f, s = front > 0.4, socket(X, Z)
        glow = np.hypot(np.abs(X) - 0.4, Z + 0.05)
        out = np.where((f & ((s < 1.12) | (nose(X, Z) < 1.3))) | (f & crack(X, Z)) | ((bump((np.abs(az) - 58) / 22) * bump((Z + 0.62) / 0.16)) > 0.72) | (f & (np.abs(Z + 0.86) < 0.015) & (np.abs(X) < 0.46)), 1, 0)
        out = np.where(row & f, 2, out)
        out = np.where(f & ((s < 0.93) | (nose(X, Z) < 0.95) | line), 3, out)
        return np.where(f & (glow < 0.06), 5, np.where(f & (glow < 0.12), 4, out))
    front_ = [0, 5, 9, 14, 19, 24, 29, 34, 39, 46, 56, 70, 90, 115, 145, 180]
    vs = 0.5 + np.array([-a for a in front_[:0:-1]] + front_) / 360
    us = np.array([0.5, 18, 36, 52, 62, 70, 76, 82, 88, 94, 100, 106, 112, 119, 126, 134, 144, 160, 179.5]) / 180
    return _on("Head", S.skin("Skull", "Bone", surf, us, vs, 0.0, relief, [BONE, BONE_DARK, "Bone#FFF8E6~r0.7~h0.1", HOLLOW, "Bone#4E7484~r1~h0", "Bone#BFE0EA~r0.6~h0"], region, fine=(420, 760)))


def captain_hat():
    """A tricorne, piped in bone white, a wine red cockade with a button of bone."""
    def surf(u, v):
        a = 2 * np.pi * v
        up = (0.5 - 0.5 * np.cos(3 * a)) ** 0.8
        at = (0, 0.12, 0.26, 0.4, 0.46, 0.5, 1)
        t = np.clip((u - 0.5) / 0.5, 0, 1)
        r = np.interp(u, at, (0.01, 0.4, 0.58, 0.66, 0.68, 0.7, 1.46)) - 0.56 * up * t
        z = np.interp(u, at, (0.92, 0.9, 0.8, 0.52, 0.42, 0.38, 0.4)) + 0.62 * up * t ** 1.3
        return r * np.sin(a + np.pi), r * np.cos(a + np.pi), z
    hat = S.skin("Hat", "Cloth", surf, (0, 0.12, 0.26, 0.4, 0.46, 0.5, 0.66, 0.83, 1), np.linspace(0, 1, 31), 0.05, lambda u, v: 0.02 * (u > 0.955) + 0.016 * ((u > 0.4) & (u < 0.48)), [NAVY_DARK, PIPING, "Cloth#6A2C34~s1.5"],
                 lambda u, v: np.where(u > 0.955, 1, np.where((u > 0.4) & (u < 0.48), 2, 0)), fine=(200, 520))
    rose = S.turned("Cockade", "Cloth", [(0, 0.03), (0.08, 0.05), (0.17, 0.0), (0.15, -0.03)], 10, at=(-0.62, -0.62, 0.72), rot=(66, 0, -42), fine_family="Cloth#6A2C34~s1.5")
    return _on("Head", [hat, rose, S.stud((-0.65, -0.68, 0.74), 0.06, BONE, 0)])


def captain_coat():
    """The coat's shoulders and chest: a standing collar, lapels, bone fringe, a wine red waistcoat and the leviathan's tooth that marks a house."""
    def collar(u, v):
        a = 2 * np.pi * (0.12 + 0.76 * v)
        r = 0.66 + 0.12 * np.maximum(u, 0)
        return -r * np.sin(a), 0.05 - r * 0.84 * np.cos(a), 0.74 + (0.26 + 0.12 * np.clip(-np.cos(a), 0, 1)) * u
    stand = S.skin("Stand", "Cloth", collar, (0, 1), np.linspace(0, 1, 13), 0.06, lambda u, v: 0.012 * (u > 0.86), [NAVY_DARK, PIPING], lambda u, v: (u > 0.86).astype(int), fine=(60, 300))
    lapels = [S.skin(f"Lapel{s}", "Cloth", lambda u, v, s=s: (s * (0.12 + 0.1 * u + (0.72 - 0.52 * u) * (v if s < 0 else 1 - v)), -0.6 - 0.05 * np.sin(np.pi * np.clip(v, 0, 1)), 0.72 - 1.1 * u - 0.16 * (v if s < 0 else 1 - v) * (1 - u)), (0, 0.5, 1), np.linspace(0, 1, 4), 0.045,
                     lambda u, v: 0.01 * (np.minimum(v, 1 - v) < 0.07), [NAVY_DARK, PIPING], lambda u, v: (np.minimum(v, 1 - v) < 0.05).astype(int), fine=(120, 80)) for s in (-1, 1)]
    vest = S.skin("Waistcoat", "Cloth", lambda u, v: ((v - 0.5) * 0.94, -0.545 + 0 * u, 0.7 - 1.48 * u), (0, 1), (0, 0.5, 1), 0.03, lambda u, v: -0.008 * (np.abs(v - 0.5) < 0.012), ["Cloth#6A2C34~s1.5", "Cloth#42181E~s1.5"], lambda u, v: (np.abs(v - 0.5) < 0.012).astype(int), fine=(120, 80))
    buttons = [S.stud((0.0, -0.585, 0.1 - 0.22 * k), 0.05, BONE, 0) for k in range(4)] + [S.stud((s * 0.66, -0.56, 0.02 - 0.25 * k), 0.055, BONE, 0) for s in (-1, 1) for k in range(3)]
    folds = lambda u, v: np.cos((v - 0.5) * 7 * np.pi)
    scarf = S.skin("Scarf", "Cloth", lambda u, v: ((v - 0.5) * (0.3 + 0.32 * u) + 0.02 * np.sin(5 * u), -0.6 - 0.07 * np.sin(np.pi * np.clip(u, 0, 1)) - 0.02 * folds(u, v) * u, 0.86 - 0.62 * u + 0.05 * np.abs(v - 0.5)), (0, 0.3, 0.65, 1), np.linspace(0, 1, 8), 0.035,
                   lambda u, v: 0.012 * folds(u, v), ["Cloth#A8303C~s1.5", "Cloth#7A1E2A~s1.5"], lambda u, v: ((folds(u, v) < -0.75) | (u > 0.94)).astype(int), fine=(120, 160))
    wrap = _collar("Cloth#A8303C~s1.5", 0.12)
    tooth = S.bar("Tooth", "Bone", [(0.0, -0.73, 0.12), (0.02, -0.76, -0.06), (0.08, -0.77, -0.28)], [(0.075, 0.06), (0.06, 0.05), (0.012, 0.01)], segs=6, fine_family="Bone#FFF8E6~r0.7~h0.1", smooth=1)
    cap = S.turned("Binding", "Brass", [(0.05, 0.05), (0.085, 0.04), (0.085, -0.04), (0.05, -0.05)], 8, at=(0, -0.73, 0.13), fine_family=K.BRASS)
    return _on("UpperTorso", [stand, vest, lapels, buttons, scarf, wrap, tooth, cap])


def captain_shoulder():
    """Bone white fringe on the shoulder, for both arms."""
    board = _box("Board", "Cloth", (1.0, 0.94, 0.09), (0, 0, 0.62), PIPING)
    fringe = S.loop("Fringe", "Cloth", lambda u: (0.56 * _round(np.sin(2 * np.pi * u), 0.3), 0.55 * _round(np.cos(2 * np.pi * u), 0.3), 0.5 + 0 * u), (0.12, 0.035), 16, 4, side=(0, 0, 1), square=4, relief=lambda u, v: 0.014 * np.sin(2 * np.pi * 60 * u), families=[PIPING])
    return _on("UpperArm", [board, fringe])


def captain_cuff():
    """A deep turned-back cuff, white along the edge where the sea has dried in it, and dark inside: the wrist comes out of the dark."""
    ring = lambda z, w: (lambda u: (w * _round(np.sin(2 * np.pi * u), 0.25), w * _round(np.cos(2 * np.pi * u), 0.25), z + 0 * u))
    inside = _box("Inside", "Cloth", (1.02, 1.02, 0.05), (0, 0, -0.565), "Cloth#141217~s1.5")
    return _on("LowerArm", [S.loop("Cuff", "Cloth", ring(-0.33, 0.56), (0.36, 0.04), 16, 4, side=(0, 0, 1), square=6, families=[NAVY_DARK]), S.loop("Hem", "Cloth", ring(-0.68, 0.565), (0.035, 0.045), 16, 4, side=(0, 0, 1), square=4, families=[SALT]),
                            S.loop("Edge", "Cloth", ring(0.02, 0.585), (0.03, 0.03), 16, 4, side=(0, 0, 1), square=4, families=[PIPING]), inside, [S.stud((s * 0.61, -0.26 + 0.26 * k, -0.3), 0.05, BONE, 0) for s in (-1, 1) for k in range(3)]])


def captain_hand():
    """Bones for the hand, which the game hides: the same piece for left and right. Two forearm bones reach back into the dark cuff."""
    arm = [S.bar(f"Forearm{k}", "Bone", [(0, 0.13 * k, 0.16), (0, 0.11 * k, -0.02), (0, 0.13 * k, -0.2)], [(0.1, 0.09), (0.075, 0.07), (0.11, 0.1)], segs=6, fine_family=BONE_DARK) for k in (-1, 1)]
    wrist = S.bar("Wrist", "Bone", [(0, 0, -0.17), (0, 0, -0.3)], [(0.17, 0.27), (0.2, 0.3)], segs=8, square=3, fine_family=BONE)
    palm = [S.bar(f"Palm{k}", "Bone", [(0, -0.24 + 0.16 * k, -0.28), (0, -0.3 + 0.2 * k, -0.6)], [(0.095, 0.075), (0.11, 0.085)], segs=5, fine_family=BONE) for k in range(4)]
    bones = []
    for k in range(4):
        y = -0.3 + 0.2 * k
        for j, (a, b) in enumerate((((0, y, -0.61), (0.03, y * 1.05, -0.86)), ((0.03, y * 1.05, -0.88), (0.0, y * 1.02, -1.08)))):
            bones.append(S.bar(f"Bone{k}{j}", "Bone", [a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2), b], [(0.095, 0.085), (0.065, 0.06), (0.085, 0.08)], segs=5, fine_family=(BONE, "Bone#FFF8E6~r0.7~h0.1")[j]))
    thumb = [S.bar(f"Thumb{j}", "Bone", [a, b], [(0.09, 0.085), (0.07, 0.065)], segs=5, fine_family=BONE) for j, (a, b) in enumerate((((0, -0.28, -0.3), (0.02, -0.5, -0.52)), ((0.02, -0.51, -0.54), (0.02, -0.5, -0.76))))]
    return _on("Hand", _moved([arm, wrist, palm, bones, thumb], (0, 0, -0.16)))


def captain_skirts():
    """The skirts of the coat, open in front, frayed and white with salt at the hem, under a wine red sash."""
    def skirts(u, v):
        a = 2 * np.pi * (0.09 + 0.82 * v)
        u = np.maximum(u, 0)
        fold = 1 + 0.045 * u * np.cos(v * 13 * np.pi)
        corner = 0.24 + 0.16 * u
        return -(1.06 + 0.26 * u) * fold * _round(np.sin(a), corner), -(0.6 + 0.4 * u) * fold * _round(np.cos(a), corner), 0.14 - 1.85 * u - 0.05 * np.sin(v * 61) * (u > 0.97)
    edge = lambda u, v: np.minimum(v, 1 - v) < 0.018
    salt = lambda u, v: u + 0.16 * (S.noise(v * 9, u * 3, 3.0, 4) - 0.5) + 0.05 * (S.noise(v * 9, u * 3, 11.0, 7) - 0.5) > 0.9  # dried sea water, thickest at the hem
    coat = S.skin("Skirts", "Cloth", skirts, (0, 0.2, 0.55, 1), np.linspace(0, 1, 33), 0.05, lambda u, v: 0.014 * edge(u, v), [NAVY, PIPING, SALT], lambda u, v: np.where(edge(u, v), 1, np.where(salt(u, v), 2, 0)), fine=(260, 640))
    return _on("LowerTorso", [coat, _sash("Cloth#6A2C34~s1.5", 0.13, 0.15), _buckle(0, 0.13, y=-0.68)])


# --------------------------------------------------------------------------
# After the first look: a dress that stays a dress, oilskin that hangs, a guard with a helmet and a house
# --------------------------------------------------------------------------
def summer_skirt():
    """The skirt of the summer dress, to the knee: pale yellow with small red flowers, a white hem."""
    def flowers(u, v):
        x, z = (v * 22 + 0.5 * (np.floor(u * 6) % 2)) % 1 - 0.5, ((u * 6) % 1 - 0.5) * 0.9
        return np.hypot(x, z) < 0.13
    def leaves(u, v):
        x, z = (v * 22 + 0.5 * (np.floor(u * 6) % 2)) % 1 - 0.5, ((u * 6) % 1 - 0.5) * 0.9
        return (np.abs(x) < 0.05) & (z > 0) & (z < 0.36)
    hem = lambda u: u > 0.94
    skirt = _skirt("Skirt", (1.03, 0.56), (1.3, 1.1), 1.7, 8, ["Cloth#F0DC8C~s1.5", "Cloth#C4604A~s1.5", "Cloth#6F9450~s1.5", "Cloth#F6F0E0~s1.5"], lambda u, v: np.where(hem(u), 3, np.where(flowers(u, v), 1, np.where(leaves(u, v), 2, 0))), lambda u, v: 0.012 * hem(u))
    return _on("LowerTorso", [skirt, _sash("Cloth#6F9450~s1.5"), S.bar("Bow", "Cloth", [(-0.3, 0.68, 0.16), (0, 0.66, 0.1), (0.3, 0.68, 0.16)], [(0.12, 0.03), (0.04, 0.05), (0.12, 0.03)], side=(0, 0, 1), square=3, fine_family="Cloth#6F9450~s1.5")])


OIL, OIL_DARK = "Cloth#D8A02E~s0.5", "Cloth#96691A~s0.5"


def oilskin():
    """A stiff oiled coat, cut straight like a box so the water runs off it; three wooden toggles."""
    seams = lambda u, v: (np.abs(v - 0.5) < 0.004) | (np.abs(np.abs(v - 0.5) - 0.25) < 0.003)
    yoke = lambda u, v: np.abs(u - 0.26) < 0.012

    def surf(u, v):
        x, y = _hug(v, 1.07, 0.63, 0.6)
        return -x, y, 0.8 - 1.66 * u
    coat = S.skin("Coat", "Cloth", surf, (0, 0.5, 1), np.linspace(0, 1, 25), 0.04, lambda u, v: 0.01 * yoke(u, v) - 0.006 * seams(u, v), [OIL, OIL_DARK], lambda u, v: (seams(u, v) | yoke(u, v)).astype(int), fine=(150, 620))
    top = S.skin("Yoke", "Cloth", lambda u, v: ((0.62 + 0.46 * u) * -np.sin(2 * np.pi * v) * 1.0, -(0.36 + 0.27 * u) * -np.cos(2 * np.pi * v), 0.93 - 0.14 * u), (0, 1), np.linspace(0, 1, 21), 0.03, None, [OIL, OIL_DARK], lambda u, v: (u < 0.12).astype(int), fine=(60, 300))
    toggles = [[_rod(f"Toggle{k}", (-0.13, -0.68, 0.3 - 0.36 * k), (0.13, -0.68, 0.3 - 0.36 * k), 0.04, "Cloth#7A5430~s1", "Timber", 6), _box(f"Tab{k}", "Cloth", (0.44, 0.03, 0.07), (0, -0.655, 0.3 - 0.36 * k), OIL_DARK)] for k in range(3)]
    return _on("UpperTorso", [coat, top, _collar(OIL_DARK, 0.1), toggles])


def oilskin_skirt():
    """The lower half of the coat, straight to above the knee, with one stitched seam round the hem."""
    line = lambda u, v: (np.abs(u - 0.93) < 0.008) | (np.abs(v - 0.5) < 0.004)

    def surf(u, v):
        u = np.maximum(u, 0)
        x, y = _hug(v, 1.08 + 0.1 * u, 0.64 + 0.12 * u, 0.61 + 0.1 * u)
        return -x, y, 0.24 - 1.4 * u
    return _on("LowerTorso", S.skin("Skirts", "Cloth", surf, (0, 0.5, 1), np.linspace(0, 1, 25), 0.045, lambda u, v: -0.006 * line(u, v), [OIL, OIL_DARK], lambda u, v: line(u, v).astype(int), fine=(150, 620)))


STEEL_PALE, STEEL_DARK = "Bone#7F868E~r0.5~s0.6~h0.1", "Bone#4E545C~r0.6~s0.6~h0.1"


def guard_hat():
    """A plain kettle helmet: one ridge, a riveted band, a brim that has turned a few cups."""
    def surf(u, v):
        a = 2 * np.pi * v
        at = (0, 0.16, 0.34, 0.5, 0.56, 0.6, 1)
        r = np.interp(u, at, (0.01, 0.36, 0.6, 0.7, 0.72, 0.75, 1.06))
        z = np.interp(u, at, (0.98, 0.93, 0.78, 0.48, 0.37, 0.34, 0.2))
        return r * np.sin(a), r * np.cos(a), z
    ridge = lambda u, v: (np.minimum(np.abs(v - 0.5), np.minimum(v, 1 - v)) < 0.012) & (u < 0.5)
    band = lambda u, v: (u > 0.47) & (u < 0.585)
    hat = S.skin("Helmet", "Iron", surf, (0, 0.16, 0.34, 0.5, 0.56, 0.6, 1), np.linspace(0, 1, 21), 0.045, lambda u, v: 0.03 * ridge(u, v) + 0.016 * band(u, v) + 0.014 * (u > 0.94), [STEEL_PALE, STEEL_DARK], lambda u, v: (band(u, v) | (u > 0.94)).astype(int), fine=(200, 420))
    rivets = [S.turned(f"Rivet{k}", "Iron", [(0, 0.03), (0.03, 0.02), (0.035, -0.01)], 6, at=(0.75 * np.sin(a), -0.75 * np.cos(a), 0.41), rot=(90, 0, np.degrees(a)), fine_family=STEEL_PALE) for k, a in enumerate(np.linspace(0, 2 * np.pi, 9)[:-1] + 0.2)]
    return _on("Head", [hat, rivets])


# The house mark of the wine merchant, as on the yard's gate pillar and the wine wagon: points of the picture, x from the middle, y down.
EAGLE_WING = ((-26, -58), (-58, -72), (-129, -86), (-138, -8), (-109, 17), (-103, -35), (-105, 25), (-79, 41), (-69, -20), (-73, 42), (-48, 50), (-32, -5), (-10, 0))
EAGLE_BODY = ((-26, -58), (-27, -85), (-10, -97), (13, -96), (29, -77), (28, -58), (35, -8), (16, 38), (39, 75), (0, 100), (-39, 88), (-16, 40), (-32, -2))
EAGLE_BEAK = ((-17, -91), (-38, -88), (-56, -69), (-30, -62), (-25, -80))
EAGLE_GOLD = (((-113, -69), (-54, -54), (-42, -45), (-46, -37), (-107, -58)), ((113, -69), (54, -54), (42, -45), (46, -37), (107, -58)),
              *(((-13, y - 5), (0, y), (17, y - 5), (0, y + 7)) for y in (-26, -4, 18)))
EAGLE_RED = (((-16, -82), (-9, -86), (-4, -79), (-11, -75)), ((-12, 50), (-9, 50), (-19, 88), (-25, 88)), ((13, 47), (16, 47), (26, 80), (20, 82)))


def _eagle(x, y):
    """0 = ground, 1 = ivory, 2 = gold, at points of the picture."""
    def within(points):
        hit = np.zeros(np.broadcast(x, y).shape, bool)
        for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]):
            if y0 != y1:
                hit ^= ((y0 > y) != (y1 > y)) & (x < (x1 - x0) * (y - y0) / (y1 - y0) + x0)
        return hit
    out = (within(EAGLE_WING) | within(tuple((-a, b) for a, b in EAGLE_WING)) | within(EAGLE_BODY)).astype(int)
    for gold in (EAGLE_BEAK, *EAGLE_GOLD):
        out = np.where(within(gold), 2, out)
    for red in EAGLE_RED:
        out = np.where(within(red), 0, out)
    return out


def guard():
    """The merchant's tabard over the quilting: wine red, the house's ivory eagle on the chest and the back."""
    mark = lambda u, v: _eagle((v - 0.5) * 1.3 * 250, (1.5 * u - 0.73) * 250)
    edge = lambda u, v: np.minimum(np.minimum(v, 1 - v) * 1.3, 1 - u) < 0.03
    cloths = []
    for side in (-1, 1):
        surf = lambda u, v, side=side: ((v - 0.5) * 1.3 * (1 if side < 0 else -1), side * (0.585 + 0.03 * u), 0.76 - 1.5 * u)
        cloths.append(S.skin(f"Tabard{side}", "Cloth", surf, (0, 0.5, 1), np.linspace(0, 1, 5), 0.035, lambda u, v: 0.01 * ((mark(u, v) > 0) | edge(u, v)), [GARNET, "Cloth#E8D6B4~s1", "Cloth#DCA440~s1"],
                             lambda u, v: np.where(edge(u, v), 2, mark(u, v)), fine=(360, 320)))
    over = [S.bar(f"Shoulder{x}", "Cloth", [(x, -0.6, 0.7), (x, -0.5, 0.85), (x, 0, 0.87), (x, 0.5, 0.85), (x, 0.6, 0.7)], [(0.17, 0.02)] * 5, side=(1, 0, 0), fine_family=GARNET, follow=True) for x in (-0.46, 0.46)]
    return _on("UpperTorso", [cloths, over])


def slip_harness():
    """The broad straps that carry the apron, crossed on the back and held there by a ring of bone."""
    hide = "Cloth#7A5636~s0.8"
    straps = [_strap(f"Strap{s}", 0.6 * s, 0.42 * s, -0.74, hide, 0.1, 0.015) for s in (-1, 1)]
    cross = S.bar("Cross", "Cloth", [(-0.62, 0.6, -0.1), (0, 0.615, -0.02), (0.62, 0.6, -0.1)], [(0.075, 0.018)] * 3, side=(0, 0, 1), fine_family=hide)
    ring = S.loop("Ring", "Bone", lambda u: (0.15 * np.sin(2 * np.pi * u), 0.64 + 0 * u, -0.02 + 0.15 * np.cos(2 * np.pi * u)), (0.035, 0.035), 14, 5, families=[BONE])
    return _on("UpperTorso", [straps, cross, ring])


def mallet():
    """A cooper's mallet held through the fist at (0, 0, 0): beech head, ash handle, long enough to show on both sides of a broad hand."""
    head = S.turned("Head", "Timber", [(0, 0.36), (0.2, 0.36), (0.235, 0.27), (0.215, 0.0), (0.235, -0.27), (0.2, -0.36), (0, -0.36)], 12, at=(0, 0, -1.18), rot=(90, 0, 0), fine_family="Cloth#C2915A~s0.8")
    rings = [S.turned(f"Ring{k}", "Timber", [(0.2, 0.035), (0.25, 0.03), (0.25, -0.03), (0.2, -0.035)], 12, at=(0, 0.26 * k, -1.18), rot=(90, 0, 0), fine_family="Cloth#6E4A2C~s0.8") for k in (-1, 1)]
    return _prop([_rod("Handle", (0, 0, 0.72), (0, 0, -1.44), 0.065, "Cloth#E2C08C~s0.8"), head, rings])


def pole():
    """A carrying pole for two right shoulders: (0, 0, 0) lies on the shoulder of the one in front, y goes back."""
    return _prop([S.bar("Pole", "Timber", [(0, -2.75, 0), (0, 2.3, 0), (0, 7.4, 0)], [(0.08, 0.08), (0.1, 0.1), (0.08, 0.08)], side=(1, 0, 0), segs=8, fine_family="Timber#B08A56~g~s2")])


def tub():
    """A tub of herring on two ropes, hung over the pole at (0, 0, 0)."""
    rope = "Cloth#B09A68~s2"
    fish = [S.bar(f"Fish{i}", "Bone", [(x, y, -2.0), (x * 0.96, y * 0.96, -1.72), (x * 0.8, y * 0.8, -1.5)], [(0.13, 0.1), (0.15, 0.11), (0.03, 0.025)], segs=6, square=2, fine_family=("Bone#8FA3AE~r0.6~h0.15", "Bone#A9B9C0~r0.6~h0.15", "Bone#7C929E~r0.6~h0.15")[i % 3])
            for i, (x, y) in enumerate([(0, 0)] + [(0.3 * np.cos(t), 0.3 * np.sin(t)) for t in np.linspace(0.3, 5.5, 5)] + [(0.55 * np.cos(t), 0.55 * np.sin(t)) for t in np.linspace(0, 5.6, 9)])]
    staves = S.turned("Tub", "Timber", [(0.72, -1.78), (0.8, -1.78), (0.62, -2.72), (0, -2.72)], 12, fine_family="Timber#A9824F~g~s2")
    hoops = [S.loop(f"Hoop{z}", "Iron", lambda u, z=z, r=r: (r * np.sin(2 * np.pi * u), r * np.cos(2 * np.pi * u), z + 0 * u), (0.05, 0.02), 12, 4, side=(0, 0, 1), families=["Iron#6E6A64~r1.1~w0.6~h0.2"]) for z, r in ((-1.95, 0.79), (-2.5, 0.68))]
    ropes = [_rod(f"Rope{s}", (0, 0.1 * s, -0.02), (0, 0.76 * s, -1.84), 0.035, rope, "Cloth", 5) for s in (-1, 1)]
    knot = S.turned("Knot", "Cloth", [(0.08, 0.16), (0.12, 0.13), (0.12, -0.13), (0.08, -0.16)], 8, rot=(90, 0, 0), fine_family=rope)
    return _prop([staves, hoops, ropes, knot, fish])


def barrel():
    """A cask lying on its side, its axis from left to right, (0, 0, 0) in the middle: it is rolled along by hand."""
    wood = "Timber#B98A54~g~s2"
    staves = S.turned("Cask", "Timber", [(0, 1.18), (0.74, 1.18), (0.78, 1.25), (0.9, 0.7), (0.98, 0), (0.9, -0.7), (0.78, -1.25), (0.74, -1.18), (0, -1.18)], 14, rot=(0, 90, 0), fine_family=wood)
    hoops = [S.turned(f"Hoop{k}", "Iron", [(r - 0.03, 0.09), (r + 0.035, 0.08), (r + 0.035, -0.08), (r - 0.03, -0.09)], 14, at=(k, 0, 0), rot=(0, 90, 0), fine_family="Iron#5E5A56~r1.1~w0.6~h0.2") for k, r in ((-1.02, 0.83), (-0.5, 0.925), (0.5, 0.925), (1.02, 0.83))]
    bung = S.turned("Bung", "Timber", [(0, 0.06), (0.1, 0.05), (0.11, -0.05)], 8, at=(0, 0, 0.93), fine_family="Timber#C49A5E~s2")
    return _prop([staves, hoops, bung])


def bunch():
    """One bunch of dark grapes with its leaf, lying on an open hand (0, 0, 0): big round berries, few enough to tell apart."""
    ball = [(0.155 * np.sin(t), 0.155 * np.cos(t)) for t in np.linspace(0, np.pi, 17)]
    berries = []
    for k, (x, y, z) in enumerate(((-0.34, -0.2, 0.15), (-0.34, 0.2, 0.15), (-0.32, 0, 0.36), (-0.1, -0.29, 0.15), (-0.1, 0.02, 0.16), (-0.1, 0.3, 0.15), (-0.1, -0.15, 0.4), (-0.1, 0.16, 0.41), (0.14, -0.2, 0.15), (0.14, 0.17, 0.15), (0.13, 0.0, 0.37), (0.36, -0.1, 0.14), (0.37, 0.15, 0.14), (0.58, 0.02, 0.13))):
        berries.append(S.turned(f"Grape{k}", "Cloth", [(0, 0.155), (0.11, 0.11), (0.155, 0), (0.11, -0.11), (0, -0.155)], 9, at=(x, y, z), fine_profile=ball, fine_family=("Cloth#7A3672~s0.5", "Cloth#6A2C62~s0.5", "Cloth#8C4684~s0.5")[k % 3]))
    leaf = _box("Leaf", "Cloth", (0.34, 0.36, 0.03), (-0.5, 0.04, 0.42), "Cloth#6F9440~s1", (10, -18, 30))
    return _prop([berries, leaf, _rod("Stem", (-0.36, 0, 0.3), (-0.72, 0.03, 0.4), 0.032, "Cloth#7A5A34~s1", "Timber", 5)])


# --------------------------------------------------------------------------
# The fishing bay below the golden road: one poor family. Undyed wool, old sail and mended net; what they share is
# the string of floats, orange and cream like those in their nets
# --------------------------------------------------------------------------
FLOATS = ("Bone#D8662E~r1.3~h0.2", "Bone#EFE2C0~r1.5~h0.2")
SAIL, SAIL_SEAM, SAIL_RUST, SAIL_WHITE = "Cloth#B9AB8C~s1.8", "Cloth#7C6E54~s2.2", "Cloth#8E4630~s1.8", "Cloth#DDD2B6~s1.8"
TWINE, TARRED = "Cloth#9C8356~s2.4", "Cloth#5E4A34~s2.4"


def _float(name: str, at, which: int, size: float = 0.11, rot=(0, 90, 0)) -> list:
    k = size / 0.11
    return S.turned(name, "Bone", [(0, 0.13 * k), (0.07 * k, 0.1 * k), (0.11 * k, 0), (0.07 * k, -0.1 * k), (0, -0.13 * k)], 8, at=at, rot=rot, fine_family=FLOATS[which % 2])


def bay_cord():
    """Three worn floats on tarred twine round the neck: everybody in the bay has one."""
    line = [(0, 0.44, 0.86), (0.36, 0.34, 0.88), (0.44, 0, 0.88), (0.38, -0.42, 0.86), (0.31, -0.6, 0.66), (0.14, -0.63, 0.38), (0, -0.64, 0.31)]
    line += [(-x, y, z) for x, y, z in line[-2::-1]]
    cord = S.bar("Cord", "Cloth", line, [(0.022, 0.022)] * len(line), segs=5, fine_family=TARRED)
    return _on("UpperTorso", [cord, _float("Float0", (-0.19, -0.7, 0.4), 1, 0.1, (0, 60, 0)), _float("Float1", (0, -0.72, 0.28), 0, 0.13), _float("Float2", (0.19, -0.7, 0.4), 1, 0.1, (0, 120, 0))])


def bay_scarf():
    """A square of old sail over the hair, its hem oversewn in orange."""
    return _on("Head", _kerchief([SAIL_WHITE, "Cloth#C8683A~s1.6"], lambda u, v: (np.abs(u - 0.93) < 0.022).astype(int)))


def bay_shawl():
    """Knitted on netting needles from the wool that was left: wide meshes, one end row in another colour, a pin of whale bone."""
    knots = lambda u, v: np.minimum(np.abs((v * 26 + u * 7) % 1 - 0.5), np.abs((v * 26 - u * 7) % 1 - 0.5)) < 0.09
    hem = lambda u: u > 0.9
    ragged = lambda u, v: 0.03 * np.sin(v * 160)
    shawl = _cape("Shawl", ["Cloth#CFC4AC~s2.4~h1.2", "Cloth#9A8C74~s2.4~h1.2", "Cloth#C8683A~s2~h1"], -0.3, -0.86, 0.02, lambda u, v: np.where(hem(u + ragged(u, v)), 2, np.where(knots(u, v), 1, 0)), lambda u, v: 0.018 * ~knots(u, v), 1.24, 6)
    pin = [_rod("Pin", (-0.24, -0.76, 0.5), (0.26, -0.78, 0.38), 0.028, "Bone#EFE6D0~r0.8~h0.2", "Bone", 6), S.turned("PinHead", "Bone", [(0, 0.06), (0.06, 0), (0, -0.06)], 7, at=(-0.27, -0.76, 0.51), fine_family="Bone#EFE6D0~r0.8~h0.2")]
    return _on("UpperTorso", [shawl, pin])


def bay_skirt():
    """Cut from an old sail: its wide seams still run down it, three patches from other sails, a hem that has stood in the sea."""
    patches = ((0.52, 0.56, 0.05, 0.14, 2), (0.42, 0.8, 0.04, 0.1, 3), (0.9, 0.6, 0.05, 0.13, 3), (0.14, 0.74, 0.045, 0.11, 2))

    def paint(u, v):
        out = np.where(np.abs((v * 9) % 1 - 0.5) > 0.47, 1, 0)
        for x, y, a, b, k in patches:
            d = np.maximum(np.abs(v - x) / a, np.abs(u - y) / b)
            out = np.where(d < 1, np.where((d > 0.8) & (d < 0.9), 1, k), out)
        return np.where(u > 0.93 + 0.02 * np.sin(v * 41), 1, out)
    skirt = _skirt("Skirt", WAIST, (1.26, 1.08), 2.5, 7, [SAIL, SAIL_SEAM, SAIL_RUST, SAIL_WHITE], paint, lambda u, v: 0.012 * (paint(u, v) >= 2), train=0.04)
    return _on("LowerTorso", [skirt, _rope_belt(WAISTBAND)])


def _rope_belt(hips) -> list:
    wide, front, back = hips
    turns = [S.loop(f"Rope{i}", "Cloth", lambda u, i=i: (*_hug(u, wide + 0.02, front + 0.02, back + 0.02), 0.15 - 0.09 * i + 0.015 * np.sin(2 * np.pi * u)), (0.045, 0.045), 24, 5, side=(0, 0, 1), relief=lambda u, v: 0.012 * np.sin(2 * np.pi * (2 * v + 44 * u)), families=[TWINE]) for i in range(2)]
    y = -front - 0.09
    ends = [_rod("End0", (0.3, y, 0.1), (0.36, y - 0.02, -0.38), 0.036, TWINE, "Cloth", 5), _rod("End1", (0.24, y, 0.1), (0.17, y - 0.02, -0.26), 0.036, TWINE, "Cloth", 5)]
    knot = S.turned("Knot", "Cloth", [(0, 0.09), (0.09, 0.05), (0.09, -0.05), (0, -0.09)], 8, at=(0.27, y, 0.1), rot=(0, 90, 0), fine_family=TWINE)
    return [turns, ends, knot, _float("EndFloat", (0.365, y - 0.03, -0.46), 0, 0.1, (0, 0, 0))]


def bay_belt():
    """Rope twice round instead of a belt; a netting needle of bone and a rag for the hands."""
    needle = [_box("Needle", "Bone", (0.09, 0.03, 0.56), (-0.6, -0.74, -0.06), "Bone#E2D6BA~r1~h0.2", (0, 8, 0))]
    rag = S.bar("Rag", "Cloth", [(-0.92, -0.5, 0.12), (-0.98, -0.52, -0.2), (-1.0, -0.5, -0.62)], [(0.09, 0.04), (0.17, 0.05), (0.2, 0.03)], side=(0.5, 0.86, 0), square=3, fine_family=SAIL_WHITE)
    return _on("LowerTorso", [_rope_belt((1.06, 0.6, 0.59)), needle, rag])


def haul_rope():
    """Four studs of laid rope along y; the game stretches it from one pair of hands to the next."""
    return _prop(S.bar("Rope", "Cloth", [(0, -2 + 0.5 * i, 0) for i in range(9)], [(0.062, 0.062)] * 9, side=(1, 0, 0), segs=6, fine_family=TWINE))


def _fish(i, at=(0, 0, 0), turn=0.0, tilt=0.0, roll=0.0, long=1.0):
    """One silver fish a stud long, its nose to -x."""
    silver = ("Bone#B4C6CC~r0.4~h0.2", "Bone#DCE4E2~r0.4~h0.2", "Bone#91A9B3~r0.45~h0.2", "Bone#C9B9A2~r0.45~h0.2")[i % 4]
    body = S.bar(f"Fish{i}", "Bone", [(-0.58, 0, 0), (-0.32, 0, 0), (0.12, 0, 0), (0.5, 0, 0)], [(0.04, 0.05), (0.09, 0.17), (0.08, 0.16), (0.03, 0.04)], side=(0, 1, 0), segs=6, fine_family=silver)
    tail = [_box(f"FishTail{i}{e}", "Bone", (0.24, 0.03, 0.09), (0.58, 0, 0.07 * e), "Bone#5D727C~r0.6~h0.15", (0, 28 * e, 0)) for e in (-1, 1)]
    eye = _box(f"FishEye{i}", "Bone", (0.05, 0.19, 0.05), (-0.42, 0, 0.03), "Bone#1E262B~r0.3~h0")
    return _moved(_moved([body, tail, eye], (0, 0, 0), (roll, 0, 0)), at, (0, tilt, turn))


def haul_net():
    """The full net coming up the sand: open meshes, so the fish show inside. The mouth is pulled up and narrow, behind it the bag
    sags and spreads on the sand under its load. The knot of the two leads is at (0, 0, 0), 1.9 above the ground; the net lies in front of it (-y)."""
    floor, along = -1.9, (0, 0.12, 0.3, 0.5, 0.72, 0.9, 1)

    def bag(u, v, out=0.0):  # v goes round from their right over the top to the ground
        a = 2 * np.pi * v
        wide, top, low = (np.interp(u, along, k) for k in ((0.5, 0.62, 1.15, 1.75, 1.95, 1.3, 0.35), (1.5, 1.25, 0.95, 1.15, 1.2, 0.8, 0.22), (0.95, 0.55, 0.05, 0.03, 0.03, 0.03, 0.05)))
        limp = 0.13 * np.sin(4 * a + 11 * u) * np.sin(np.pi * u) + 0.09 * np.sin(7 * a - 17 * u) * np.sin(np.pi * u)  # it hangs in folds, nothing is stretched
        round_ = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** np.where(np.sin(a) < 0, 0.6, 1.15)
        return round_ * (wide * (1 + limp) + out), -1.3 - 4.3 * u, floor + np.maximum(low + (top * (1 + limp) - low) * (np.sin(a) + 1) / 2 + out * np.sin(a), 0.03)

    fish, seed = [], np.random.default_rng(11)
    for i in range(46):  # a heap: widest on the ground, lying every way
        u, h = 0.27 + 0.62 * (i * 0.7549 % 1), (i * 0.5698 % 1) ** 1.3
        wide, top = np.interp(u, along, (0.5, 0.62, 1.15, 1.75, 1.95, 1.3, 0.35)), np.interp(u, along, (1.5, 1.25, 0.95, 1.15, 1.2, 0.8, 0.22))
        across = (seed.uniform(-1, 1)) * (wide - 0.5) * (1 - 0.65 * h)
        fish.append(_fish(i, (across, -1.3 - 4.3 * u, floor + 0.12 + h * (top - 0.42)), seed.uniform(0, 360), seed.uniform(-16, 16), seed.uniform(35, 90) * (1, -1)[i % 2]))
    cords, count = [], 14
    for way in (-1, 1):
        for k in range(count):
            pts = [tuple(float(c) for c in bag(t, (k + way * 5.2 * t) / count % 1, 0.02)) for t in np.linspace(0, 1, 15)]
            cords.append(S.bar(f"Mesh{way}{k}", "Cloth", pts, [(0.02, 0.02)] * 15, segs=3, fine_family=TWINE))
    rim = [tuple(float(c) for c in bag(0.0, v, 0.03)) for v in np.linspace(0, 1, 13)]
    ropes = [S.bar("Mouth", "Cloth", rim, [(0.05, 0.05)] * 13, segs=5, fine_family=TARRED)]
    ropes += [S.bar(f"Lead{i}", "Cloth", [rim[j], tuple(0.45 * c for c in rim[j]), (0, 0, 0)], [(0.045, 0.045)] * 3, segs=5, fine_family=TWINE) for i, j in enumerate((0, 3, 6))]
    end = tuple(float(c) for c in np.mean([bag(1.0, v) for v in np.linspace(0, 1, 9)[:-1]], axis=0))
    ropes.append(S.bar("Tied", "Cloth", [end, (end[0] + 0.1, end[1] - 0.3, floor + 0.12), (end[0] + 0.34, end[1] - 0.55, floor + 0.06)], [(0.12, 0.12), (0.06, 0.06), (0.05, 0.05)], segs=6, fine_family=TARRED))
    floats = [_float(f"Float{i}", rim[j], i, 0.17) for i, j in enumerate((0, 1, 3, 5, 6))]
    return _prop([fish, cords, ropes, floats, S.turned("Knot", "Cloth", [(0, 0.12), (0.12, 0.06), (0.12, -0.06), (0, -0.12)], 8, rot=(90, 0, 0), fine_family=TWINE)])


def haul_fish():
    """One fish of the catch by itself, for the few that still flap."""
    return _prop(_fish(1))


def haul_coil():
    """The loose end of the rope behind the last pair of hands, fallen in open loops. It begins at (0, 0, 0) on the ground and lies behind it (+y)."""
    pts = []
    for i in range(49):
        t = i / 48
        a, r = 2 * np.pi * 2.6 * t - np.pi / 2, 0.55 + 0.5 * np.sin(2.1 * t * np.pi) + 0.12 * np.sin(9 * t)
        over = 0.1 if 0.36 < t < 0.46 or 0.7 < t < 0.8 else 0.0  # where a loop lies on the one before
        pts.append((r * np.cos(a) + 0.7 * t, 0.62 + 0.75 * r * np.sin(a) + 1.15 * t, 0.065 + over))
    pts = [(p[0] - pts[0][0], p[1] - pts[0][1], p[2]) for p in pts]
    return _prop(S.bar("Coil", "Cloth", pts, [(0.062, 0.062)] * len(pts), side=(0, 0, 1), segs=5, fine_family=TWINE))


def haul_post():
    """A stake in the sand that the rope is made fast to while nobody holds it: 2.6 studs above the ground, two turns of rope round it."""
    stake = S.turned("Stake", "Leather", [(0, 2.6), (0.16, 2.56), (0.2, 2.44), (0.19, 1.2), (0.21, 0.1), (0.24, -0.6), (0, -0.7)], 8, fine_family=TARRED)
    turns = [(0.24 * np.cos(a), 0.24 * np.sin(a), 1.98 + 0.045 * a / np.pi) for a in np.linspace(0, 5 * np.pi, 26)]
    return _prop([stake, S.bar("Turns", "Cloth", turns, [(0.06, 0.06)] * 26, side=(0, 0, 1), segs=5, fine_family=TWINE)])


def haul_trail():
    """Four studs along y of the wet track the net leaves: ragged at the sides, two furrows, thin enough to lie on the sand."""
    def sheet(u, v):
        side = v * 2 - 1
        edge = 1.3 + 0.14 * np.sin(u * 2 * np.pi * 2) + 0.09 * np.sin(u * 2 * np.pi * 5 + 1.3 * np.sign(side))
        return side * edge, 2 - 4 * u, 0.03 + 0.0 * u
    wet = lambda u, v: (np.abs(np.abs(v - 0.5) - 0.2 - 0.02 * np.sin(u * 4 * np.pi)) < 0.05).astype(int)
    return _prop(S.skin("Trail", "Cloth", sheet, np.linspace(0, 1, 17), np.linspace(0, 1, 5), 0.004, None, ["Bone#8A7458~r1", "Bone#7C684E~r1"], wet, fine=(160, 100)))


# --------------------------------------------------------------------------
# Auramvale's coin road: three hundred shopfronts that open together at sunrise. What they share is the licence of the
# street, a teal and gold band on the left arm with half a brass sun on it
# --------------------------------------------------------------------------
GUILD, GUILD_DARK, SUN_GOLD = "Cloth#1F7A70~s1.4", "Cloth#145049~s1.4", "Cloth#E0A93A~s1.5"
CHECK_PLUM, CHECK_CREAM = "Cloth#6A2F52~s1.4", "Cloth#E3C98E~s1.5"
FLOUR, FLOUR_SHADE, CRUST_BAND = "Cloth#EFE8D8~s1.3", "Cloth#CFC2A6~s1.4", "Cloth#C77A3A~s1.5"
SUN_BRASS, SILVER = "Bone#E8B546~r0.6~h0.1", "Bone#DDE0EA~r0.6~h0.1"  # drawn as paint: real metal turns black in shade
CHALK, SLATE = "Bone#EDEBE2~r1.6~h0.1", "Bone#33393E~r1.3~h0.15"
FIGHTERS = ("Bone#2F6E9E~r0.8~h0.15", "Bone#B8442E~r0.8~h0.15", "Bone#D9A436~r0.8~h0.15", "Bone#3F8A58~r0.8~h0.15", "Bone#6E4A86~r0.8~h0.15")  # the colours on the betting board


def _arm_ring(z: float, w: float):
    return lambda u: (w * _round(np.sin(2 * np.pi * u), 0.22), w * _round(np.cos(2 * np.pi * u), 0.22), z + 0 * u)


def stool():
    """A three-legged stool of driftwood with a pad of old sail; (0, 0, 0) is the middle of its seat, 1.4 studs over the ground."""
    wood = "Timber#A3947C~g~s2"
    legs = [_rod(f"Leg{i}", (0.34 * np.cos(a), 0.34 * np.sin(a), -0.14), (0.58 * np.cos(a), 0.58 * np.sin(a), -1.4), 0.085, "Timber#8A7A62~g~s2") for i, a in enumerate(np.radians((90, 210, 330)))]
    seat = S.turned("Seat", "Timber", [(0, -0.07), (0.62, -0.07), (0.65, -0.12), (0.6, -0.24), (0, -0.24)], 10, fine_family=wood)
    pad = S.turned("Pad", "Cloth", [(0, 0.0), (0.42, -0.005), (0.54, -0.05), (0.52, -0.09)], 10, fine_family=SAIL)
    rung = S.loop("Lashing", "Cloth", lambda u: (0.46 * np.sin(2 * np.pi * u), 0.46 * np.cos(2 * np.pi * u), -0.8 + 0 * u), (0.035, 0.035), 9, 5, side=(0, 0, 1), families=[TWINE])
    return _prop([legs, seat, pad, rung])


def au_band():
    """The licence: only for the left arm, the sun on its front."""
    edge = lambda u, v: np.abs(((v * 2 + 0.5) % 1) - 0.5)
    band = S.loop("Band", "Cloth", _arm_ring(0.0, 0.53), (0.21, 0.03), 16, 4, side=(0, 0, 1), square=5, families=[GUILD, SUN_GOLD], region=lambda u, v: np.where(edge(u, v) > 0.33, 1, 0))
    disc = S.turned("Sun", "Brass", [(0, 0.05), (0.15, 0.045), (0.18, 0.0)], 12, at=(0, -0.575, -0.1), rot=(90, 0, 0), fine_family=SUN_BRASS)
    rays = [S.bar(f"Ray{i}", "Brass", [(0.17 * np.cos(a), -0.585, -0.1 + 0.17 * np.sin(a)), (0.36 * np.cos(a), -0.585, -0.1 + 0.36 * np.sin(a))], [(0.05, 0.02), (0.012, 0.014)], side=(-np.sin(a), 0, np.cos(a)), segs=4, square=4, fine_family=SUN_BRASS) for i, a in enumerate(np.linspace(0.0, np.pi, 7))]
    ground = _box("Ground", "Brass", (0.8, 0.07, 0.07), (0, -0.59, -0.15), SUN_BRASS)
    return _on("UpperArm", [band, disc, rays, ground])


def au_band_turned():
    """The same band worn inside out: grey lining, the stitches of the sun, no sun."""
    edge = lambda v: np.abs(((v * 2 + 0.5) % 1) - 0.5)
    ring = lambda u, v: (edge(v) > 0.33) & (np.sin(2 * np.pi * 60 * u) > 0)
    return _on("UpperArm", [S.loop("Band", "Cloth", _arm_ring(0.0, 0.53), (0.21, 0.03), 16, 4, side=(0, 0, 1), square=5, families=["Cloth#8C9090~s1.6", GUILD], region=lambda u, v: np.where(ring(u, v), 1, 0)),
                            _box("Pin", "Iron", (0.03, 0.26, 0.05), (0.57, 0, 0.0), SILVER)])


def _check(across: float, down: float):
    return lambda u, v: (np.floor(u * across) + np.floor(v * down)) % 2


def au_bookmaker():
    """A waistcoat you can find in a crowd: big plum and cream checks, brass buttons, a watch chain."""
    seam = lambda u, v: (np.abs(v - 0.5) < 0.004) | (u > 0.965) | (u < 0.035)
    vest = _vest([CHECK_PLUM, CHECK_CREAM, "Cloth#3E1A30~s1.4"], relief=lambda u, v: 0.006 * seam(u, v), region=lambda u, v: np.where(seam(u, v), 2, _check(6, 22)(u, v)).astype(int))
    buttons = [S.turned(f"Button{k}", "Brass", [(0, 0.035), (0.055, 0.03), (0.07, -0.01)], 8, at=(0, -0.57, 0.46 - 0.3 * k), rot=(90, 0, 0), fine_family=K.BRASS) for k in range(4)]
    chain = S.bar("Chain", "Brass", [(-0.06, -0.6, -0.12), (-0.24, -0.62, -0.27), (-0.44, -0.62, -0.27), (-0.6, -0.6, -0.12)], [(0.026, 0.02)] * 4, segs=5, square=2, fine_family=K.BRASS, smooth=2)
    return _on("UpperTorso", [vest, buttons, chain, _collar(GUILD, 0.09)])


def au_bookmaker_hat():
    """A stiff round hat, betting slips tucked all along the band."""
    hat = _hat(["Cloth#5A4632~s1.1", GUILD], 0.99, 0.98, -0.13, lambda u, v: ((u > 0.43) & (u < 0.53)).astype(int), lambda u, v: 0.022 * ((u > 0.43) & (u < 0.53)), wave=0.03)
    slips = []
    for i, (az, lean) in enumerate(((-34, 10), (-12, -8), (30, 14), (64, -6))):
        a = np.radians(az)
        slips.append(_box(f"Slip{i}", "Cloth", (0.2, 0.025, 0.36), (0.79 * np.sin(a), -0.79 * np.cos(a), 0.6), ("Cloth#F0E6CC~s2", "Cloth#E9C9A0~s2")[i % 2], (-6, lean, az)))
    return _on("Head", [hat, slips])


def au_bookmaker_belt():
    """Tally tokens on a ring, one string for each fighter on the board, and a fat purse."""
    ring = S.loop("Ring", "Brass", lambda u: (0.6 + 0.12 * np.sin(2 * np.pi * u), -0.72 + 0 * u, -0.04 + 0.12 * np.cos(2 * np.pi * u)), (0.024, 0.024), 12, 5, families=[K.BRASS])
    chips = []
    for i, colour in enumerate(FIGHTERS):
        x, low = 0.42 + 0.115 * i, -0.34 - 0.07 * (i % 2)
        chips += [_rod(f"String{i}", (0.6, -0.72, -0.14), (x, -0.76, low), 0.012, TWINE, "Cloth", 4), S.turned(f"Chip{i}", "Bone", [(0, 0.03), (0.09, 0.025), (0.1, 0), (0.09, -0.025), (0, -0.03)], 9, at=(x, -0.77 - 0.012 * i, low - 0.08), rot=(90, 0, 0), fine_family=colour)]
    return _on("LowerTorso", [_belt("Belt", 0.1, "Leather#4E3428~s3~h0.6", "Leather#2E1E18~s4~h0.5", 0.11, 0.6), _buckle(0, 0.1, y=-0.645), ring, chips, _pouch("Purse", (-0.6, -0.74, -0.2), 0.27, 0.32, "Leather#A87040~s3~h0.6")])


def au_baker_cap():
    """A high linen cap, puffed over a gathered band, floury for the day already."""
    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        return _head(az, np.maximum(u, 0) * (50 + 26 * behind), np.interp(u, (0, 0.35, 0.65, 0.8, 0.84, 1), (0.42, 0.44, 0.36, 0.17, 0.16, 0.15)) + 0.025 * np.cos(np.radians(az) * 9) * np.clip(u * 3, 0, 1) * (u < 0.8))
    return _on("Head", S.skin("Cap", "Cloth", surf, (0, 0.16, 0.35, 0.52, 0.65, 0.74, 0.8, 0.84, 1), np.linspace(0, 1, 25), 0.035, lambda u, v: 0.01 * (u > 0.82), [FLOUR, CRUST_BAND, FLOUR_SHADE], lambda u, v: np.where((u > 0.86) & (u < 0.95), 1, np.where(np.abs(u - 0.81) < 0.012, 2, 0)), fine=(160, 420)))


def au_baker_skirt():
    """A warm skirt under a linen apron, white with flour where the hands are wiped: smears, not prints."""
    def flour(u, v):
        rough = 0.05 * np.sin(v * 97 + u * 31) + 0.045 * np.sin(v * 211 - u * 57) + 0.04 * np.sin(u * 143 + 2)
        out = np.zeros(np.broadcast(u, v).shape, bool)
        for x, y, lean in ((0.425, 0.27, 0.05), (0.585, 0.3, -0.07)):
            across = (v - x - lean * (u - y)) * 9.0
            out = out | (np.hypot(across, (u - y) * 3.0) < 0.17 + 1.2 * rough)
            for k in range(3):
                out = out | ((np.abs(across + 0.13 - 0.12 * k) < 0.035 + 0.5 * rough) & (u > y) & (u < y + 0.17 + 0.035 * k + rough))
        return out
    middle = lambda v: np.abs(v - 0.5) * 2
    front = lambda u, v: (middle(v) < 0.4) & (u < 0.82)
    line = lambda u, v: ((np.abs(middle(v) - 0.4) < 0.014) & (u < 0.82)) | ((np.abs(u - 0.82) < 0.01) & (middle(v) < 0.4)) | (np.abs(u - 0.9) < 0.008)
    skirt = _skirt("Skirt", WAIST, (1.3, 1.12), 2.7, 7, ["Cloth#A8583A~s1.5", "Cloth#D8C6A0~s1.4", CRUST_BAND, "Cloth#FBF8F0~s1"], lambda u, v: np.where(line(u, v), 2, np.where(front(u, v), np.where(flour(u, v), 3, 1), 0)), lambda u, v: 0.014 * front(u, v), train=0.08)
    return _on("LowerTorso", [skirt, _sash(CRUST_BAND, hips=WAISTBAND),
                              S.bar("Towel", "Cloth", [(0.86, -0.46, 0.14), (0.95, -0.56, -0.18), (0.99, -0.58, -0.72)], [(0.1, 0.04), (0.17, 0.05), (0.2, 0.03)], side=(0.6, 0.8, 0), square=3, fine_family=GUILD)])


def au_shop():
    """The mapmaker's short cloth collar, and a tube of maps across the back."""
    line = lambda u, v: _edge(u, v) < 0.05
    cape = _cape("Collar", ["Cloth#2E5A86~s1.4", SUN_GOLD], 0.22, 0.1, 0.13, lambda u, v: (np.abs(_edge(u, v) - 0.05) < 0.028).astype(int), lambda u, v: 0.012 * line(u, v), 1.2, 5)
    tube = _moved([S.turned("Tube", "Leather", [(0, 0.92), (0.17, 0.92), (0.17, -0.92), (0, -0.92)], 10, fine_family="Leather#8A5A34~s3~h0.6"),
                   [S.turned(f"Cap{s}", "Brass", [(0.0, 0.1), (0.19, 0.09), (0.2, -0.09), (0.17, -0.1)], 10, at=(0, 0, 0.88 * s), fine_family=K.BRASS) for s in (-1, 1)],
                   S.turned("Map", "Cloth", [(0, 0.3), (0.1, 0.3), (0.11, 0)], 8, at=(0.02, 0, 0.94), fine_family="Cloth#EADFC2~s2")], (0.1, 0.86, 0.05), (0, 38, 0))
    hem = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 1.2, np.minimum(v, 1 - v) * 1.4) < 0.045
    bib = S.skin("Bib", "Cloth", lambda u, v: ((v - 0.5) * 1.5, -0.565 - 0.0 * u, 0.36 - 1.32 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.035, lambda u, v: 0.01 * hem(u, v), ["Cloth#C9B68A~s1.5", "Cloth#2E5A86~s1.4"], lambda u, v: hem(u, v).astype(int), fine=(160, 180))
    loops = [S.bar(f"BibBand{x}", "Cloth", [(x, -0.6, 0.32), (x, -0.57, 0.7), (x, -0.44, 0.87)], [(0.06, 0.018)] * 3, side=(1, 0, 0), square=4, fine_family="Cloth#2E5A86~s1.4") for x in (-0.6, 0.6)]
    return _on("UpperTorso", [cape, bib, loops, tube, _strap("TubeStrap", 0.62, -0.72, -0.5, "Leather#5E4030~s3~h0.6", 0.07, 0.05)])


def au_shop_belt():
    """An apron with ink on it, two rolled maps and a pair of brass dividers in the belt."""
    ink = lambda u, v: (np.hypot((v - 0.66) * 1.5, u - 0.52) < 0.06) | (np.hypot((v - 0.72) * 1.5, u - 0.66) < 0.032) | (np.hypot((v - 0.6) * 1.5, u - 0.7) < 0.022) | (np.hypot((v - 0.3) * 1.5, u - 0.4) < 0.03)
    edge = lambda u, v: np.minimum((1 - u) * 1.5, (0.5 - np.abs(v - 0.5)) * 1.8)
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.7, lambda u: 0.8 + 0.06 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.04, lambda u, v: 0.01 * (edge(u, v) < 0.05), ["Cloth#C9B68A~s1.5", "Cloth#2E5A86~s1.4", "Cloth#28304A~s1.5"],
                   lambda u, v: np.where(ink(u, v), 2, np.where(edge(u, v) < 0.06, 1, 0)), fine=(220, 220))
    rolls = [_moved([_rod("Roll", (0, 0, -0.42), (0, 0, 0.42), 0.075, "Cloth#EADFC2~s2", "Cloth", 8), _rod("Tie", (0, 0, -0.05), (0, 0, 0.05), 0.088, fam, "Cloth", 8)], (-0.62 - 0.19 * k, -0.74 + 0.04 * k, 0.12), (0, 10 - 16 * k, 0)) for k, fam in enumerate((GUILD, CRUST_BAND))]
    dividers = [S.bar(f"Leg{s}", "Brass", [(0.62, -0.73, 0.26), (0.62 + 0.13 * s, -0.75, -0.42)], [(0.034, 0.02), (0.01, 0.01)], segs=4, fine_family=K.BRASS) for s in (-1, 1)] + [S.turned("Joint", "Brass", [(0, 0.04), (0.06, 0.035), (0.06, -0.03)], 8, at=(0.62, -0.74, 0.28), rot=(90, 0, 0), fine_family=K.BRASS)]
    return _on("LowerTorso", [apron, _belt("Belt", 0.1, "Leather#5E4030~s3~h0.6", "Leather#3A2820~s4~h0.5", 0.1, 0.66), rolls, dividers])


def au_sweeper_cap():
    """A flat street cap, a broom twig behind the band."""
    cloth_, dark = "Cloth#7C6A8E~s1.4", "Cloth#54456A~s1.4"

    def surf(u, v):
        az = (v - 0.5) * 360
        front = np.clip(np.cos(np.radians(az)), 0, 1)
        return _head(az, np.maximum(u, 0) * (62 - 10 * front), np.interp(u, (0, 0.45, 0.72, 0.84, 0.88, 1), (0.2, 0.29, 0.3, 0.17, 0.16, 0.15)))
    cap = S.skin("Cap", "Cloth", surf, (0, 0.2, 0.4, 0.58, 0.72, 0.84, 0.88, 1), np.linspace(0, 1, 25), 0.035, lambda u, v: 0.01 * (np.abs((v * 8) % 1 - 0.5) > 0.47) * (u < 0.7), [cloth_, dark], lambda u, v: ((u > 0.85) | ((np.abs((v * 8) % 1 - 0.5) > 0.485) & (u < 0.8))).astype(int), fine=(150, 420))

    def brim(u, v):
        az = (v - 0.5) * 110
        x, y, z = _head(az, 52 + 0 * u, 0.17)
        out = 0.34 * np.maximum(u, 0) * np.cos(np.radians(az * 1.45)) ** 0.7
        return x, y - out, z - 0.22 * out
    peak = S.skin("Peak", "Cloth", brim, (0, 0.5, 1), np.linspace(0, 1, 11), 0.05, None, [dark], None, fine=(40, 120))
    return _on("Head", [cap, peak])


def au_sweeper_belt():
    """A canvas apron, a brass dustpan at the hip, and the coins the broom found, on a string: they go back into the road."""
    pan = _moved([_box("Pan", "Brass", (0.5, 0.06, 0.46), (0, 0, -0.42), K.BRASS), [_box(f"Lip{s}", "Brass", (0.05, 0.16, 0.46), (0.24 * s, -0.06, -0.42), K.BRASS) for s in (-1, 1)], _box("Back", "Brass", (0.5, 0.16, 0.05), (0, -0.06, -0.2), K.BRASS), _rod("Grip", (0, 0, -0.18), (0, 0, 0.2), 0.045, "Timber#8E6238~g~s2")], (0.66, -0.78, 0.04), (0, -6, 0))
    coins = [S.turned(f"Coin{i}", "Brass", [(0, 0.02), (0.1, 0.018), (0.105, 0), (0.1, -0.018), (0, -0.02)], 10, at=(-0.62 - 0.02 * (i % 2), -0.77, -0.1 - 0.15 * i), rot=(90, 0, 8 - 16 * (i % 2)), fine_family=("Brass#C87A44~r0.8~s0.4", SUN_BRASS, SILVER)[i % 3]) for i in range(5)]
    return _on("LowerTorso", [_work_apron("Cloth#A89672~s0.9", "Cloth#54456A~s0.9", "Cloth#8A7856~s0.9", 1.8, 1.0), _belt("Belt", 0.1, "Leather#5E4632~s3~h0.6", "Leather#3A2A20~s4~h0.5", 0.1, 0.68), pan, _rod("CoinString", (-0.62, -0.75, 0.1), (-0.63, -0.75, -0.76), 0.016, TWINE, "Cloth", 5), coins])


def au_sweeper():
    """A marigold neckerchief, and patches on the shirt in whatever cloth the street threw away."""
    neck = lambda u: (0.66 * np.sin(2 * np.pi * u), 0.06 - 0.6 * np.cos(2 * np.pi * u), 0.9 - 0.14 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    roll = S.loop("Scarf", "Cloth", neck, (0.12, 0.09), 14, 6, side=(0, 0, 1), relief=lambda u, v: 0.02 * np.sin(2 * np.pi * (3 * v + 4 * u)), families=[SUN_GOLD, "Cloth#B4583C~s1.5"], region=lambda u, v: (np.abs(((v * 4) % 1) - 0.5) < 0.12).astype(int))
    point = S.skin("Point", "Cloth", lambda u, v: ((v - 0.5) * 1.15 * (1 - u), -0.6 - 0.05 * np.sin(np.pi * u), 0.74 - 0.62 * u), (0, 0.5, 0.97), np.linspace(0, 1, 5), 0.035, None, [SUN_GOLD, "Cloth#B4583C~s1.5"], lambda u, v: (np.minimum(v, 1 - v) * (1 - u) < 0.07).astype(int), fine=(120, 160))
    def patch(name, x, z, wide, tall, side, cloth, turn):
        stitch = lambda u, v: (np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) < 0.1) & (np.sin(2 * np.pi * 9 * (u + v)) > 0)
        c, t = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        def surf(u, v):
            a, b = (v - 0.5) * wide * -side, (0.5 - u) * tall
            return x + a * c - b * t, 0 * u + side * 0.56, z + a * t + b * c
        return S.skin(name, "Cloth", surf, (0, 1), (0, 0.5, 1), 0.02, None, [cloth, "Cloth#F0E6CC~s2"], lambda u, v: stitch(u, v).astype(int), fine=(70, 70))
    return _on("UpperTorso", [roll, point, patch("Patch0", -0.56, -0.2, 0.46, 0.5, -1, "Cloth#7C6A8E~s1.4", 8), patch("Patch1", 0.5, -0.62, 0.52, 0.36, -1, "Cloth#5E8478~s1.4", -5), patch("Patch2", 0.3, 0.1, 0.56, 0.6, 1, "Cloth#B4583C~s1.5", 6)])


def au_yoke():
    """A thick padded collar for the carrying pole: the right shoulder has been mended with a hide patch."""
    line = lambda u, v: np.abs(_edge(u, v) - 0.05) < 0.03
    stitched = lambda u, v: np.abs((v * 18) % 1 - 0.5) > 0.46
    cape = _cape("Yoke", ["Leather#A87A4A~s2~h0.7", "Leather#5E4030~s3~h0.6"], 0.3, 0.2, 0.09, lambda u, v: np.where(line(u, v) | stitched(u, v), 1, 0), lambda u, v: 0.03 * ~stitched(u, v), 1.2, 4)
    roll = S.bar("Roll", "Leather", [(-0.72, 0.52, 0.86), (-0.75, 0.2, 1.0), (-0.75, -0.2, 1.0), (-0.72, -0.52, 0.86)], [(0.2, 0.07), (0.22, 0.1), (0.22, 0.1), (0.2, 0.07)], side=(1, 0, 0), segs=8, square=2.5, fine_family="Leather#5E4030~s2~h0.7", smooth=2)
    toggles = [_rod(f"Toggle{k}", (-0.16, -0.71, 0.58 - 0.2 * k), (0.16, -0.71, 0.58 - 0.2 * k), 0.04, "Bone#D9C9A0~r1~h0.2", "Bone", 6) for k in range(2)]
    return _on("UpperTorso", [cape, roll, toggles])


def au_carrier_belt():
    """A broad back belt, wine stains on the short apron, a tapping cock through the belt."""
    tap = [_rod("Tap", (0.62, -0.72, 0.24), (0.62, -0.74, -0.34), 0.055, K.BRASS, "Brass", 8), _box("Key", "Brass", (0.26, 0.05, 0.07), (0.62, -0.74, 0.28), K.BRASS), _rod("Spout", (0.62, -0.74, -0.18), (0.62, -0.92, -0.26), 0.045, K.BRASS, "Brass", 8)]
    return _on("LowerTorso", [_work_apron("Leather#8C6440~s2~h0.6", "Leather#4E3424~s3~h0.6", "Cloth#6E2C40~s0.8", 1.45, 2.6), _belt("Belt", 0.12, "Leather#5E3A26~s3~h0.6", "Leather#33201A~s4~h0.5", 0.2, 0.68), _buckle(0, 0.12, y=-0.725), tap])


MOTH, MOTH_PALE, MOTH_DARK = "Cloth#6A6488~s1.4", "Cloth#C9C4DE~s1.5", "Cloth#3C3856~s1.4"


def au_trader_hood():
    """A hood the colour of a moth, thrown back off the brow, a pale scalloped edge."""
    limit = lambda az: 44 + 92 * np.clip((np.abs(az) - 26) / 72, 0, 1) ** 0.7

    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        return _head(az, np.maximum(u, 0) * limit(az), 0.17 + 0.08 * np.cos(np.minimum(np.maximum(u, 0) * 2.4, 1) * np.pi / 2) ** 2 + 0.14 * behind * np.sin(np.pi * np.clip(u, 0, 1)))
    scallop = lambda u, v: u > 0.9 + 0.03 * np.abs(np.sin(v * np.pi * 26))
    return _on("Head", S.skin("Hood", "Cloth", surf, (0, 0.09, 0.18, 0.28, 0.4, 0.52, 0.66, 0.8, 0.92, 1), np.linspace(0, 1, 25), 0.045, lambda u, v: 0.014 * scallop(u, v), [MOTH, MOTH_PALE], lambda u, v: scallop(u, v).astype(int), fine=(170, 420)))


def au_trader():
    """A cape with the spots of a moth's wings, and on the back a chest of small drawers, no two alike, that folds shut before the sun comes round."""
    def paint(u, v):
        out = np.zeros(np.broadcast(u, v).shape, int)
        out = np.where(u > 0.88 + 0.035 * np.abs(np.sin(v * np.pi * 22)), 1, out)
        for x in (0.2, 0.8):
            d = np.hypot((v - x) * 5.2, (u - 0.62) * 1.25)
            out = np.where(d < 0.2, 1, out)
            out = np.where(d < 0.13, 2, out)
            out = np.where(d < 0.05, 1, out)
        return out
    cape = _cape("Cape", [MOTH, MOTH_PALE, MOTH_DARK], 0.02, -0.3, 0.13, paint, lambda u, v: 0.01 * (paint(u, v) == 1), 1.22, 6)
    wood, dark = "Timber#6E5A4A~g~s2", "Timber#4A3C36~g~s2"
    fronts = ("Bone#8FA88E~r1~h0.15", "Bone#C9A86A~r1~h0.15", "Bone#A8788E~r1~h0.15", "Bone#7C94B0~r1~h0.15", "Bone#D8CDB4~r1~h0.15", "Bone#8E7AA8~r1~h0.15")
    chest = [_box("Chest", "Timber", (1.36, 0.5, 1.3), (0, 0, 0), wood), _box("Lid", "Timber", (1.5, 0.62, 0.1), (0, 0, 0.69), dark), _box("Foot", "Timber", (1.5, 0.6, 0.08), (0, 0, -0.67), dark)]
    n = 0
    for z, tall, cells in ((0.4, 0.34, 2), (0.0, 0.34, 3), (-0.42, 0.38, 2)):
        for i in range(cells):
            w = 1.24 / cells
            x = -0.62 + w * (i + 0.5)
            chest += [_box(f"Drawer{n}", "Bone", (w - 0.06, 0.05, tall), (x, 0.265, z), fronts[n % 6]), S.turned(f"Knob{n}", "Iron", [(0, 0.05), (0.045, 0.03), (0.03, -0.01)], 7, at=(x, 0.3, z), rot=(-90, 0, 0), fine_family=SILVER)]
            n += 1
    straps = [S.bar(f"PackStrap{s}", "Leather", [(0.62 * s, 0.78, 0.6), (0.62 * s, 0.3, 1.02), (0.62 * s, -0.4, 0.96), (0.6 * s, -0.72, 0.6), (0.58 * s, -0.74, 0.14)], [(0.09, 0.025)] * 5, side=(1, 0, 0), square=3, fine_family="Leather#4A3C36~s3~h0.6", smooth=2) for s in (-1, 1)]
    moth = [S.bar(f"Wing{s}{k}", "Iron", [(0, -0.75, 0.62), (0.17 * s, -0.77, 0.62 + (0.1 if k == 0 else -0.07)), (0.25 * s, -0.75, 0.62 + (0.13 if k == 0 else -0.12))], [(0.03, 0.02), (0.075, 0.02), (0.02, 0.012)], side=(0, 0, 1), segs=5, square=2, fine_family=SILVER) for s in (-1, 1) for k in range(2)]
    return _on("UpperTorso", [cape, _moved(chest, (0, 1.06, 0.02)), straps, moth, _rod("MothBody", (0, -0.79, 0.5), (0, -0.79, 0.75), 0.03, SILVER, "Iron", 6)])


def au_trader_belt():
    """Little corked jars on a sash: petals, seeds, something pale."""
    jars = []
    for i, (x, fill) in enumerate(((-0.74, "Bone#D88FA8~r0.5~h0.1"), (-0.5, "Bone#9FC48E~r0.5~h0.1"), (0.52, "Bone#E9E2F2~r0.5~h0.1"), (0.76, "Bone#E0B85A~r0.5~h0.1"))):
        y = -0.72 + 0.06 * (abs(x) > 0.6)
        jars += [S.turned(f"Jar{i}", "Bone", [(0.05, 0.12), (0.1, 0.07), (0.115, -0.12), (0.08, -0.17), (0, -0.17)], 9, at=(x, y, -0.2), fine_family=fill), S.turned(f"Cork{i}", "Bone", [(0, 0.06), (0.06, 0.05), (0.055, -0.04)], 7, at=(x, y, -0.05), fine_family="Bone#A87C4E~r1.5~h0.3"), _rod(f"Cord{i}", (x, y + 0.02, 0.1), (x, y, -0.06), 0.014, TWINE, "Cloth", 4)]
    tails = [S.bar(f"Tail{i}", "Cloth", [(0.08 * i, -0.64, 0.08), (0.02 + 0.12 * i, -0.72, -0.1), (0.0 + 0.16 * i, -0.72, -0.76 - 0.12 * i)], [(0.09, 0.03), (0.11, 0.026), (0.13, 0.014)], side=(1, 0, 0), square=3, fine_family=MOTH_PALE, smooth=1) for i in range(2)]
    return _on("LowerTorso", [_sash(MOTH_PALE, 0.14, 0.13), tails, jars])


def _half_sun(x, y):
    """The sign of Auramvale's trade: half a sun over a line. x from the middle, y up from the line, in studs."""
    far, turn = np.hypot(x, y), np.degrees(np.arctan2(y, x))
    ray = np.abs((turn / 180 * 6 + 0.5) % 1 - 0.5) * (np.pi / 6) * far < np.interp(far, (0.27, 0.52), (0.055, 0.004))
    return ((y > 0) & ((far < 0.22) | ((far > 0.27) & (far < 0.52) & ray))) | ((np.abs(y + 0.06) < 0.035) & (np.abs(x) < 0.52))


def au_watch():
    """The city watch's tabard: the Guild pays them, so they wear the Guild's teal and the half sun, front and back."""
    mark = lambda u, v: _half_sun((v - 0.5) * 1.36, 0.02 - (1.56 * u - 0.72))
    edge = lambda u, v: np.minimum(np.minimum(v, 1 - v) * 1.36, (1 - u) * 1.56) < 0.075
    cloths = [S.skin(f"Tabard{side}", "Cloth", lambda u, v, side=side: ((v - 0.5) * 1.36 * (1 if side < 0 else -1), side * (0.585 + 0.03 * u), 0.76 - 1.56 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.035,
                     lambda u, v: 0.012 * (mark(u, v) | edge(u, v)), [GUILD, SUN_GOLD], lambda u, v: (mark(u, v) | edge(u, v)).astype(int), fine=(380, 340)) for side in (-1, 1)]
    over = [S.bar(f"Shoulder{x}", "Cloth", [(x, -0.6, 0.7), (x, -0.5, 0.85), (x, 0, 0.87), (x, 0.5, 0.85), (x, 0.6, 0.7)], [(0.19, 0.02)] * 5, side=(1, 0, 0), fine_family=GUILD, follow=True) for x in (-0.47, 0.47)]
    return _on("UpperTorso", [cloths, over, _collar(SUN_GOLD, 0.075)])


def au_watch_belt():
    """The tabard's skirt in two halves, a plain belt, a ring of shop keys."""
    def half(s):
        surf = lambda u, v: (0.36 * s + (v - 0.5) * (0.66 + 0.08 * u), -0.66 - 0.06 * u, 0.1 - 1.2 * u)
        edge = lambda u, v: np.minimum(np.minimum(v, 1 - v) * 0.66, (1 - u) * 1.2) < 0.07
        return S.skin(f"Half{s}", "Cloth", surf, (0, 0.4, 1), (0, 0.5, 1), 0.035, lambda u, v: 0.01 * edge(u, v), [GUILD, SUN_GOLD], lambda u, v: edge(u, v).astype(int), fine=(200, 120))
    ring = S.loop("Ring", "Iron", lambda u: (-0.72 + 0.11 * np.sin(2 * np.pi * u), -0.76 + 0 * u, -0.08 + 0.11 * np.cos(2 * np.pi * u)), (0.02, 0.02), 10, 5, families=[SILVER])
    keys = [[_rod(f"Key{i}", (-0.72 + 0.07 * (i - 1), -0.78 - 0.01 * i, -0.18), (-0.72 + 0.13 * (i - 1), -0.79 - 0.01 * i, -0.52), 0.022, (SILVER, SUN_BRASS, SILVER)[i], "Bone", 5), _box(f"Bit{i}", "Bone", (0.09, 0.03, 0.07), (-0.68 + 0.13 * (i - 1), -0.79 - 0.01 * i, -0.49), (SILVER, SUN_BRASS, SILVER)[i])] for i in range(3)]
    return _on("LowerTorso", [half(-1), half(1), _belt("Belt", 0.12, "Leather#5E4030~s3~h0.6", "Leather#3A2820~s4~h0.5", 0.13, 0.68), _buckle(0, 0.12, y=-0.725), ring, keys])


def au_watch_hat():
    """A plain steel cap with a narrow brim, a teal cloth wound round it and a small brass half sun in front."""
    def surf(u, v):
        a = 2 * np.pi * v
        at = (0, 0.16, 0.34, 0.5, 0.6, 0.72, 1)
        r = np.interp(u, at, (0.01, 0.38, 0.62, 0.725, 0.75, 0.765, 0.93))
        z = np.interp(u, at, (0.96, 0.92, 0.77, 0.52, 0.34, 0.22, 0.13))
        return r * np.sin(a), r * np.cos(a), z
    cap = S.skin("Cap", "Iron", surf, (0, 0.16, 0.34, 0.5, 0.6, 0.72, 1), np.linspace(0, 1, 21), 0.045, lambda u, v: 0.014 * (u > 0.93), [STEEL_PALE, STEEL_DARK], lambda u, v: (u > 0.93).astype(int), fine=(180, 420))
    wind = S.loop("Wind", "Cloth", lambda u: (0.775 * np.sin(2 * np.pi * u), 0.775 * np.cos(2 * np.pi * u), 0.34 + 0 * u), (0.115, 0.05), 20, 5, side=(0, 0, 1), relief=lambda u, v: 0.014 * np.sin(2 * np.pi * (2 * v + 14 * u)), families=[GUILD])
    disc = S.turned("Sun", "Bone", [(0, 0.03), (0.09, 0.028), (0.11, 0)], 10, at=(0, -0.835, 0.3), rot=(90, 0, 0), fine_family=SUN_BRASS)
    rays = [S.bar(f"Ray{i}", "Bone", [(0.1 * np.cos(a), -0.84, 0.3 + 0.1 * np.sin(a)), (0.23 * np.cos(a), -0.83, 0.3 + 0.23 * np.sin(a))], [(0.035, 0.015), (0.008, 0.01)], side=(-np.sin(a), 0, np.cos(a)), segs=4, square=4, fine_family=SUN_BRASS) for i, a in enumerate(np.linspace(0, np.pi, 7))]
    return _on("Head", [cap, wind, disc, rays, _box("Ground", "Bone", (0.5, 0.04, 0.05), (0, -0.84, 0.27), SUN_BRASS)])


def watch_staff():
    """The watch's staff: plain ash, shod for knocking on doors and paving, a brass half sun on top. (0, 0, 0) in the hand."""
    disc = S.turned("Sun", "Bone", [(0, 0.06), (0.18, 0.05), (0.2, 0), (0.18, -0.05), (0, -0.06)], 12, at=(0, 0, 2.5), rot=(90, 0, 0), fine_family=SUN_BRASS)
    rays = [S.bar(f"Ray{i}", "Bone", [(0.18 * np.cos(a), 0, 2.5 + 0.18 * np.sin(a)), (0.4 * np.cos(a), 0, 2.5 + 0.4 * np.sin(a))], [(0.055, 0.035), (0.012, 0.02)], side=(-np.sin(a), 0, np.cos(a)), segs=4, square=4, fine_family=SUN_BRASS) for i, a in enumerate(np.linspace(0, np.pi, 7))]
    wound = S.turned("Wound", "Cloth", [(0.07, 0.3), (0.1, 0.28), (0.1, -0.28), (0.07, -0.3)], 8, at=(0, 0, 1.75), fine_family=GUILD)
    return _prop([_rod("Shaft", (0, 0, -3.1), (0, 0, 2.4), 0.075, "Timber#C2A06C~g~s2", segs=8), disc, rays, _box("Ground", "Bone", (0.86, 0.1, 0.09), (0, 0, 2.42), SUN_BRASS), wound, S.turned("Shoe", "Iron", [(0.08, 0.2), (0.1, 0.18), (0.1, -0.12), (0, -0.14)], 8, at=(0, 0, -3.05), fine_family="Iron#5E5A56~r1.1~w0.6~h0.2")])


def slate_board():
    """The bookmaker's slate, held at its lower edge (0, 0, 0): five marks in the fighters' colours and chalk strokes after each."""
    rows = []
    for i, colour in enumerate(FIGHTERS):
        z = 1.16 - 0.235 * i
        rows.append(S.turned(f"Mark{i}", "Bone", [(0, 0.03), (0.08, 0.025), (0.085, 0)], 9, at=(-0.42, -0.05, z), rot=(90, 0, 0), fine_family=colour))
        rows += [_box(f"Stroke{i}{k}", "Bone", (0.028, 0.016, 0.13), (-0.22 + 0.085 * k, -0.045, z), CHALK, (0, 7, 0)) for k in range((5, 3, 6, 2, 4)[i])]
    frame = [_box("Top", "Timber", (1.3, 0.12, 0.09), (0, 0, 1.36), "Timber#A8743E~g~s2"), _box("Bottom", "Timber", (1.3, 0.12, 0.09), (0, 0, 0.02), "Timber#A8743E~g~s2"), [_box(f"Side{s}", "Timber", (0.09, 0.12, 1.42), (0.62 * s, 0, 0.69), "Timber#A8743E~g~s2") for s in (-1, 1)]]
    return _prop([_box("Slate", "Bone", (1.2, 0.06, 1.3), (0, 0, 0.69), SLATE), frame, rows])


def chalk():
    return _prop(_rod("Chalk", (0, 0, 0.02), (0, 0, -0.34), 0.05, CHALK, "Bone", 7))


def bread_tray():
    """A long tray of the first batch, carried by its two ends: (0, 0, 0) in the middle of its floor, the grips at x = -1.5 and 1.5."""
    wood, dark = "Timber#C29A62~g~s2", "Timber#8E6238~g~s2"
    walls = [_box(f"Long{s}", "Timber", (2.7, 0.08, 0.22), (0, 0.62 * s, 0.09), wood) for s in (-1, 1)] + [_box(f"Short{s}", "Timber", (0.08, 1.3, 0.22), (1.32 * s, 0, 0.09), wood) for s in (-1, 1)]
    grips = [S.bar(f"Grip{s}", "Timber", [(1.34 * s, -0.34, 0.06), (1.5 * s, -0.26, 0.06), (1.5 * s, 0.26, 0.06), (1.34 * s, 0.34, 0.06)], [(0.05, 0.05)] * 4, side=(0, 0, 1), segs=6, square=2, fine_family=dark) for s in (-1, 1)]
    loaves = []
    for i in range(4):  # long loaves with three cuts
        x = -0.96 + 0.42 * i
        loaves.append(S.bar(f"Long loaf{i}", "Bone", [(x, -0.5, 0.17), (x, -0.36, 0.2), (x, 0.0, 0.22), (x, 0.36, 0.2), (x, 0.5, 0.17)], [(0.06, 0.05), (0.16, 0.12), (0.18, 0.15), (0.16, 0.12), (0.06, 0.05)], side=(1, 0, 0), segs=8, square=2, fine_family=("Bone#C98A48~r1.5~h0.4", "Bone#B97634~r1.5~h0.4")[i % 2], smooth=2))
        loaves += [_box(f"Cut{i}{k}", "Bone", (0.2, 0.05, 0.03), (x, -0.22 + 0.22 * k, 0.365 - 0.02 * abs(k - 1)), "Bone#EBCB92~r1.5~h0.3", (0, 0, 28)) for k in range(3)]
    for i, (x, y, z) in enumerate(((0.76, -0.38, 0.2), (0.76, 0.02, 0.2), (0.76, 0.4, 0.2), (1.12, -0.2, 0.2), (1.12, 0.22, 0.2), (0.93, -0.12, 0.42), (0.93, 0.24, 0.42))):
        loaves += S.turned(f"Bun{i}", "Bone", [(0, 0.16), (0.12, 0.13), (0.19, 0.02), (0.16, -0.08), (0, -0.09)], 9, at=(x, y, z), fine_family=("Bone#D49A56~r1.4~h0.3", "Bone#C48440~r1.4~h0.3")[i % 2])
    return _prop([_box("Floor", "Timber", (2.66, 1.26, 0.06), (0, 0, 0.01), wood), walls, grips, loaves])


def shutter_pole():
    """An ash pole with an iron fork that takes the edge of a shutter; the fork's saddle is at (0, 0, 3.2)."""
    iron = "Iron#5E5A56~r1.1~w0.6~h0.2"
    fork = [S.bar(f"Tine{s}", "Iron", [(0, 0, 3.02), (0, 0.13 * s, 3.18), (0, 0.15 * s, 3.46)], [(0.05, 0.05), (0.045, 0.045), (0.035, 0.035)], side=(1, 0, 0), segs=5, square=3, fine_family=iron, smooth=2) for s in (-1, 1)]
    return _prop([_rod("Pole", (0, 0, -2.6), (0, 0, 3.05), 0.07, "Timber#C2A06C~g~s2"), S.turned("Socket", "Iron", [(0.075, 0.22), (0.1, 0.2), (0.1, -0.2), (0.075, -0.22)], 8, at=(0, 0, 2.9), fine_family=iron), fork, S.turned("Knob", "Timber", [(0, 0.1), (0.1, 0.06), (0.11, -0.04), (0, -0.09)], 8, at=(0, 0, -2.62), fine_family="Timber#8E6238~g~s2")])


def street_broom():
    """A long street broom, held aslant: (0, 0, 0) in the lower hand, the upper one at z = 1.6.
    The shaft leans 45.5 degrees towards +x, and the head is set on at that angle, so all of it lies on the paving."""
    lean, foot = 45.5, -3.2
    c, k = np.cos(np.radians(lean)), np.sin(np.radians(lean))
    spot = lambda a, b: (a * c + b * k, 0, foot - a * k + b * c)  # a along the paving, b upwards
    straw = [_box(f"Tuft{i}", "Timber", (0.17, 0.32 - 0.02 * (i % 2), 0.6), spot(-0.7 + 0.175 * i, -0.38 - 0.02 * (i % 2)), ("Timber#C9A45C~g~s3", "Timber#B08A46~g~s3")[i % 2], (0, lean + 3.0 * (4 - i), 0)) for i in range(9)]
    return _prop([_rod("Shaft", (0, 0, foot), (0, 0, 2.6), 0.07, "Timber#B08A5A~g~s2"), S.turned("Knob", "Timber", [(0, 0.1), (0.1, 0.06), (0.11, -0.04), (0, -0.09)], 8, at=(0, 0, 2.62), fine_family="Timber#7A4E30~g~s2"),
                  _box("Block", "Timber", (1.6, 0.34, 0.2), spot(0, 0), "Timber#7A4E30~g~s2", (0, lean, 0)), _box("Stripe", "Cloth", (1.64, 0.37, 0.05), spot(0, -0.09), GUILD, (0, lean, 0)), straw])


def slung_cask():
    """A wine cask lying in two rope slings under a pole at (0, 0, 0); the pole and the cask both run along y."""
    wood, iron, rope = "Timber#A8743E~g~s2", "Iron#5E5A56~r1.1~w0.6~h0.2", "Cloth#C2A874~s2"
    z = -1.52
    staves = S.turned("Cask", "Timber", [(0, 1.04), (0.62, 1.04), (0.66, 1.12), (0.78, 0.6), (0.85, 0), (0.78, -0.6), (0.66, -1.12), (0.62, -1.04), (0, -1.04)], 14, at=(0, 0, z), rot=(90, 0, 0), fine_family=wood)
    hoops = [S.turned(f"Hoop{k}", "Iron", [(r - 0.03, 0.08), (r + 0.03, 0.07), (r + 0.03, -0.07), (r - 0.03, -0.08)], 14, at=(0, k, z), rot=(90, 0, 0), fine_family=iron) for k, r in ((-0.92, 0.72), (-0.3, 0.835), (0.3, 0.835), (0.92, 0.72))]
    slings = []
    for s in (-1, 1):
        y, r = 0.62 * s, 0.84
        path = [(0.0, y, 0.14)] + [(r * np.cos(a) * (0.3 if k in (0, 8) else 1), y, z + r * np.sin(a) if k not in (0, 8) else -0.34) for k, a in enumerate(np.linspace(0.5, -np.pi - 0.5, 9))] + [(0.0, y, 0.14)]
        slings += [S.bar(f"Sling{s}", "Cloth", path, [(0.05, 0.05)] * len(path), segs=6, square=2, fine_family=rope), S.turned(f"Knot{s}", "Cloth", [(0, 0.1), (0.09, 0.05), (0.09, -0.05), (0, -0.1)], 8, at=(0, y, 0.12), rot=(0, 90, 0), fine_family=rope)]
    sun = [S.turned("Brand", "Bone", [(0, 0.012), (0.17, 0.01), (0.18, 0)], 12, at=(0, -1.045, z), rot=(90, 0, 0), fine_family="Bone#4E2E1E~r1.2~h0.2")]
    return _prop([staves, hoops, slings, sun, S.turned("Bung", "Timber", [(0, 0.06), (0.09, 0.05), (0.1, -0.05)], 8, at=(0, 0, z + 0.86), fine_family="Timber#C49A5E~s2")])


def folded_cloth():
    """The trader's stall, folded: a striped cloth roll tied with two cords, held in both arms."""
    stripe = lambda u, v: ((u * 9) % 1 < 0.3).astype(int)
    roll = S.bar("Roll", "Cloth", [(-1.0, 0, 0), (-0.96, 0, 0), (0.96, 0, 0), (1.0, 0, 0)], [(0.18, 0.18), (0.24, 0.24), (0.24, 0.24), (0.18, 0.18)], side=(0, 1, 0), segs=9, square=2, fine_family=MOTH)
    bands = [_rod(f"Band{k}", (x - 0.06, 0, 0), (x + 0.06, 0, 0), 0.252, MOTH_PALE, "Cloth", 9) for k, x in enumerate((-0.78, -0.26, 0.26, 0.78))]
    ties = [_rod(f"Tie{s}", (0.52 * s - 0.025, 0, 0), (0.52 * s + 0.025, 0, 0), 0.268, TWINE, "Cloth", 9) for s in (-1, 1)]
    return _prop([roll, bands, ties])


# --------------------------------------------------------------------------
# The timber river below Astorre: one crew of the logging camps of Beleth West. The dark wood swallows people, so all of
# them wear the same red neckcloth, and on a cord a slice of the first tree they brought down, with the crew's mark burnt in
# --------------------------------------------------------------------------
MADDER, MADDER_DARK, SPOT = "Cloth#C2422C~s1.5", "Cloth#7E281C~s1.5", "Cloth#F2E6CC~s1.5"
HEARTWOOD, BARK, BURNT = "Cloth#E6C48C~s0.8", "Bone#6A4A34~r1.6~h0.8", "Bone#40281A~r1.4~h0.1"
RESIN, FELT_PINE, FELT_DARK = "Bone#C98A34~r0.4~h0.1", "Cloth#4E6B50~s1.5", "Cloth#33493A~s1.5"
HIDE, HIDE_RIM = "Cloth#A9794A~s0.7", "Cloth#5E4028~s0.7"  # drawn as cloth: tinted leather and timber come out nearly black
CAMP_IRON = "Bone#7C7A76~r0.7~h0.3"


def _crew_mark(x, y):
    """A pine standing in the river: x across, y up, both in shares of the round's radius."""
    tree = np.zeros(np.broadcast(x, y).shape, bool)
    for low, wide, high in ((-0.12, 0.46, 0.36), (0.14, 0.36, 0.32), (0.38, 0.26, 0.32)):
        tree = tree | ((y > low) & (y < low + high) & (np.abs(x) < wide * (1 - (y - low) / high)))
    trunk = (np.abs(x) < 0.07) & (y > -0.34) & (y < 0)
    wave = np.abs(y + 0.48 - 0.07 * np.sin(x * 11)) < 0.06
    return tree | trunk | (wave & (np.abs(x) < 0.6))


def _slice(name: str, at, r: float, thick: float = 0.07, turn=(0, 0, 0)) -> list:
    """A slice of a branch, bark on, the crew's mark burnt into the pale wood. Faces -y."""
    rings = lambda u, v: (np.abs((u * 5) % 1 - 0.5) > 0.44) & (u < 0.86)
    mark = lambda u, v: _crew_mark(-u * np.sin(2 * np.pi * v) / 0.86, u * np.cos(2 * np.pi * v) / 0.86)
    face = S.skin(name, "Timber", lambda u, v: (-r * u * np.sin(2 * np.pi * v), -thick + 0 * u, r * u * np.cos(2 * np.pi * v)), (0, 1), np.linspace(0, 1, 11), 0.0, lambda u, v: -0.012 * mark(u, v), [HEARTWOOD, BURNT, "Cloth#CFA568~s0.8"],
                  lambda u, v: np.where(mark(u, v), 1, np.where(rings(u, v), 2, 0)), fine=(110, 260))
    rim = S.loop(name + "Bark", "Bone", lambda u: (1.03 * r * np.sin(2 * np.pi * u), -0.5 * thick + 0 * u, 1.03 * r * np.cos(2 * np.pi * u)), (0.62 * thick, 0.03), 11, 4, side=(0, 1, 0), square=4, families=[BARK])
    return _moved([face, rim], at, turn)


def _waist(family: str, top: float = 0.17) -> object:
    """The shirt inside the belt: whoever bends or turns at the waist shows cloth there and no hollow."""
    return S.skin("Waist", "Cloth", lambda u, v: (-1.03 * u * np.sin(2 * np.pi * v), -0.56 * u * np.cos(2 * np.pi * v), top + 0.07 * (1 - u * u)), (0, 0.5, 1), np.linspace(0, 1, 13), 0.0, None, [family], lambda u, v: np.zeros(np.shape(u), int), fine=(24, 60))


def timber_neck():
    """The red neckcloth with its spots, and the slice of wood on a cord. Everybody in the crew."""
    neck = lambda u: (0.67 * np.sin(2 * np.pi * u), 0.06 - 0.62 * np.cos(2 * np.pi * u), 0.9 - 0.14 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    dots = lambda u, v: np.hypot((u * 19 + 0.5 * (np.floor(v * 3) % 2)) % 1 - 0.5, ((v * 3) % 1 - 0.5) * 0.85) < 0.25
    roll = S.loop("Scarf", "Cloth", neck, (0.13, 0.1), 14, 6, side=(0, 0, 1), relief=lambda u, v: 0.018 * np.sin(2 * np.pi * (3 * v + 4 * u)), families=[MADDER, SPOT], region=lambda u, v: dots(u, v).astype(int))
    rim = lambda u, v: np.minimum(v, 1 - v) * (1 - u) < 0.045
    spots = lambda u, v: np.hypot(((v - 0.5) * (1 - u) * 9 + 0.5 * (np.floor(u * 6) % 2)) % 1 - 0.5, (u * 6) % 1 - 0.5) < 0.2
    point = S.skin("Point", "Cloth", lambda u, v: ((v - 0.5) * 1.3 * (1 - u), -0.63 - 0.05 * np.sin(np.pi * u), 0.76 - 0.6 * u), (0, 0.5, 0.97), np.linspace(0, 1, 5), 0.035, None, [MADDER, SPOT, MADDER_DARK],
                   lambda u, v: np.where(rim(u, v), 2, np.where(spots(u, v), 1, 0)), fine=(200, 260))
    knot = S.turned("Knot", "Cloth", [(0, 0.1), (0.1, 0.06), (0.11, 0), (0.1, -0.06), (0, -0.1)], 8, at=(0, 0.7, 0.86), rot=(0, 90, 0), fine_family=MADDER)
    tails = [S.bar(f"Tail{s}", "Cloth", [(0.04 * s, 0.72, 0.86), (0.14 * s, 0.75, 0.66), (0.2 * s, 0.72, 0.42)], [(0.05, 0.03), (0.1, 0.02), (0.12, 0.014)], side=(1, 0, 0), fine_family=MADDER, smooth=2) for s in (-1, 1)]
    cord = [_rod(f"Cord{s}", (0.36 * s, -0.7, 0.72), (0.03 * s, -0.71, 0.04), 0.02, HIDE_DARK, "Leather", 5) for s in (-1, 1)]
    return _on("UpperTorso", [roll, point, knot, tails, cord, _slice("Slice", (0, -0.7, -0.17), 0.21)])


def _knit_cap(ground: str, pattern: str, rolled: str, tassel: str | None) -> list:
    """A high knitted cap, a row of pines round it, pulled down over the brow."""
    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        lift = np.interp(u, (0, 0.2, 0.5, 0.74, 0.76, 0.88, 1), (0.62, 0.5, 0.3, 0.13, 0.17, 0.21, 0.15))
        return _head(az, np.maximum(u, 0) * (59 + 17 * behind), lift)

    def paint(u, v):
        across, up = (v * 18) % 1 - 0.5, (0.66 - u) / 0.24
        pine = (up > 0) & (up < 1) & (np.abs(across) < 0.42 * (1 - (up * 2) % 1 * 0.75) * (1.15 - up))
        line = (np.abs(u - 0.7) < 0.012) | (np.abs(u - 0.36) < 0.012)
        return np.where(u > 0.75, 2, np.where(pine | line, 1, 0))
    ribs = lambda u, v: np.sin(2 * np.pi * 46 * v)
    cap = S.skin("Cap", "Cloth", surf, (0, 0.2, 0.42, 0.6, 0.74, 0.76, 0.88, 1), np.linspace(0, 1, 21), 0.04, lambda u, v: 0.009 * ribs(u, v) * (u > 0.1), [ground, pattern, rolled], paint, fine=(230, 640))
    top = [S.turned("Tassel", "Cloth", [(0, 0.16), (0.07, 0.13), (0.09, 0.02), (0.15, -0.04), (0.17, -0.1), (0, -0.12)], 9, at=(0, 0, 1.33), fine_family=tassel)] if tassel else []
    return [cap, top]


def sawyer_cap():
    return _on("Head", _knit_cap(FELT_PINE, SPOT, FELT_DARK, SPOT))


def sawyer_band():
    """A broad knitted band over the brow and the ears, the hair free above it."""
    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        return _head(az, 47 + 24 * u + 17 * behind, 0.13 + 0.05 * np.sin(np.pi * np.clip(u, 0, 1)) + 0.04 * behind)
    ribs = lambda u, v: np.sin(2 * np.pi * 46 * v)
    zig = lambda u, v: np.abs(u - 0.5 - 0.22 * (np.abs((v * 20) % 1 - 0.5) * 4 - 1)) < 0.09
    return _on("Head", S.skin("Band", "Cloth", surf, (0, 0.3, 0.7, 1), np.linspace(0, 1, 23), 0.05, lambda u, v: 0.008 * ribs(u, v), [OCHRE, SPOT, OCHRE_DARK], lambda u, v: np.where(zig(u, v), 1, np.where(np.abs(u - 0.5) > 0.42, 2, 0)), fine=(110, 640)))


def _jerkin(hide: str, rim: str, seed: float) -> list:
    """A sleeveless leather jerkin, laced in front, resin on it that no washing takes out."""
    front = lambda v: np.abs(v - 0.5)
    lace = lambda u, v: (front(v) < 0.034) & (np.abs((u * 6 + np.sign(v - 0.5) * (v - 0.5) * 17) % 1 - 0.5) < 0.1)
    seam = lambda u, v: (u < 0.05) | (u > 0.955) | (front(v) < 0.006)
    drip = lambda u, v: (S.noise(v * 34, u * 4, 1.0, int(seed)) > 0.9) & (front(v) < 0.22) & (u > 0.3)
    over = [S.bar(f"Yoke{s}", "Leather", [(0.74 * s, -0.545, 0.7), (0.74 * s, -0.5, 0.82), (0.74 * s, 0, 0.83), (0.74 * s, 0.5, 0.82), (0.74 * s, 0.545, 0.7)], [(0.26, 0.018)] * 5, side=(1, 0, 0), fine_family=hide, follow=True) for s in (-1, 1)]
    return over + _vest([hide, rim, SPOT, RESIN], relief=lambda u, v: 0.012 * seam(u, v) + 0.012 * lace(u, v) + 0.01 * drip(u, v), region=lambda u, v: np.where(lace(u, v), 2, np.where(seam(u, v), 1, np.where(drip(u, v), 3, 0))))


def sawyer():
    return _on("UpperTorso", _jerkin(HIDE, HIDE_RIM, 4))


def sawyer_two():
    """The other end of the saw: the same jerkin in darker hide. Her whetstone hangs on the belt."""
    return _on("UpperTorso", [_jerkin("Cloth#7E563A~s0.7", "Cloth#432C1E~s0.7", 9)])


def sawyer_belt():
    """Three beech wedges, the short maul that drives them, and a rag stiff with resin."""
    wedges = [_moved(S.bar(f"Wedge{i}", "Timber", [(0, 0, 0.24), (0, 0, 0.2), (0, 0, -0.42)], [(0.09, 0.075), (0.1, 0.085), (0.075, 0.012)], side=(1, 0, 0), square=8, fine_family=("Cloth#D9AE6E~s0.8", "Cloth#C99A58~s0.8")[i % 2]), (-0.44 - 0.23 * i, -0.72 + 0.03 * i, 0.12), (0, 6 - 6 * i, 0)) for i in range(3)]
    maul = [_rod("MaulHandle", (0.66, -0.76, 0.22), (0.68, -0.78, -0.74), 0.048, "Cloth#C2915A~s0.8"), S.turned("MaulHead", "Timber", [(0, 0.2), (0.14, 0.2), (0.16, 0), (0.14, -0.2), (0, -0.2)], 10, at=(0.66, -0.77, 0.36), rot=(0, 90, 0), fine_family="Cloth#8A5E34~s0.8")]
    rag = S.bar("Rag", "Cloth", [(0.96, -0.36, 0.14), (1.04, -0.4, -0.2), (1.06, -0.4, -0.6)], [(0.09, 0.04), (0.17, 0.05), (0.19, 0.03)], side=(0.3, 0.95, 0), square=3, fine_family=LINEN)
    return _on("LowerTorso", [_waist("Cloth#8A5A36~s0.8"), _belt("Belt", 0.1, "Leather#5E4030~s3~h0.6", "Leather#36261C~s4~h0.5", 0.13, 0.64), _buckle(0, 0.1, y=-0.685), wedges, maul, rag])


def sawyer_belt_two():
    """She keeps the saw sharp: a long whetstone in its leather holder, an oil horn, and the rag that wipes the teeth."""
    stone = _moved([_box("Whetstone", "Bone", (0.24, 0.13, 0.98), (0, 0, 0.06), "Bone#A9ADA8~r0.9~h0.25"), _box("Holder", "Cloth", (0.38, 0.25, 0.6), (0, 0, -0.24), HIDE), _box("HolderRim", "Cloth", (0.43, 0.3, 0.09), (0, 0, 0.07), HIDE_RIM),
                    _box("HolderToe", "Cloth", (0.43, 0.3, 0.1), (0, 0, -0.52), HIDE_RIM), [S.stud((x, -0.13, z), 0.022, "Bone#E6D3A6~r0.8", 0) for x in (-0.13, 0.13) for z in (-0.06, -0.2, -0.34)]], (-0.62, -0.77, 0.02), (0, 9, 0))
    horn = [S.bar("OilHorn", "Bone", [(0.52, -0.76, 0.06), (0.56, -0.8, -0.2), (0.7, -0.79, -0.44), (0.88, -0.74, -0.54)], [(0.13, 0.12), (0.11, 0.1), (0.075, 0.07), (0.03, 0.03)], side=(1, 0, 0), segs=8, fine_family="Bone#E2CF9E~r0.7", smooth=2),
            S.turned("HornCap", "Bone", [(0, 0.05), (0.15, 0.04), (0.155, -0.05), (0, -0.05)], 9, at=(0.52, -0.755, 0.1), fine_family="Cloth#8A5E34~s0.8"), _rod("HornCord", (0.52, -0.73, 0.2), (0.52, -0.75, 0.08), 0.025, HIDE_RIM, "Cloth", 5)]
    rag = S.bar("Rag", "Cloth", [(0.96, -0.36, 0.14), (1.04, -0.4, -0.2), (1.06, -0.4, -0.6)], [(0.09, 0.04), (0.17, 0.05), (0.19, 0.03)], side=(0.3, 0.95, 0), square=3, fine_family=LINEN)
    return _on("LowerTorso", [_waist("Cloth#5E3C28~s0.8"), _belt("Belt", 0.1, "Leather#5E4030~s3~h0.6", "Leather#36261C~s4~h0.5", 0.13, 0.64), _buckle(0, 0.1, y=-0.685), stone, horn, rag])


def _curl(name: str, at, size: float, turn, family: str = "Cloth#D8A45E~s0.8") -> list:
    """A strip of bark that rolled itself up as it came off."""
    line = [(size * (1 - 0.1 * k) * np.cos(t), 0, size * (1 - 0.1 * k) * np.sin(t)) for k, t in enumerate(np.linspace(0, 5.6, 7))]
    return _moved(S.bar(name, "Timber", line, [(0.075, 0.016)] * 7, side=(0, 1, 0), fine_family=family, follow=True), at, turn)


def barker_hat():
    """A felt hat gone soft with rain; a curl of bark that nobody has mentioned yet."""
    felt, dark = "Cloth#7A6248~s1.4", "Cloth#4A3A2A~s1.4"
    ribbon = lambda u: (u > 0.43) & (u < 0.52)
    hat = _hat([felt, dark, MADDER], 1.04, 0.92, 0.16, lambda u, v: np.where(ribbon(u), 2, np.where(u > 0.95, 1, 0)), lambda u, v: 0.02 * ribbon(u) + 0.012 * S.noise(u * 7, v * 12, 1, 5), wave=0.09)
    return _on("Head", [hat, _curl("Curl0", (0.62, -0.62, 0.42), 0.15, (0, 0, 40)), _curl("Curl1", (0.45, 0.68, 0.36), 0.12, (20, 0, -30), "Cloth#B9834A~s0.8")])


def barker_apron():
    """A bib apron of thick hide down to the shins, resin run down it, strips of bark caught in the belt."""
    resin = lambda u, v: (S.noise(v * 17, u * 2.0, 1.6, 12) > 0.87) & (u > 0.12)
    slit = lambda u, v: (np.abs(v - 0.5) < 0.008) & (u > 0.35)
    edge = lambda u, v: np.minimum((1 - u) * 1.9, (0.5 - np.abs(v - 0.5)) * 1.9)
    apron = S.skin("Apron", "Leather", _drop(0.12, 2.05, lambda u: 0.94 + 0.08 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: 0.012 * (edge(u, v) < 0.05) - 0.014 * slit(u, v) + 0.012 * resin(u, v), [HIDE, HIDE_RIM, RESIN],
                   lambda u, v: np.where((edge(u, v) < 0.05) | slit(u, v), 1, np.where(resin(u, v), 2, 0)), fine=(260, 240))
    curls = [_curl(f"Curl{i}", at, r, turn, fam) for i, (at, r, turn, fam) in enumerate((((-0.62, -0.8, 0.12), 0.15, (0, 0, 15), "Cloth#D8A45E~s0.8"), ((0.55, -0.8, -0.02), 0.13, (0, 30, -10), "Cloth#B9834A~s0.8"), ((-0.3, -0.84, -0.7), 0.11, (0, 50, 0), "Cloth#E2B878~s0.8")))]
    return _on("LowerTorso", [_waist("Cloth#7F95A0~s0.8"), apron, _belt("Belt", 0.12, "Leather#5E4030~s3~h0.6", "Leather#36261C~s4~h0.5", 0.11, 0.68), curls])


def barker():
    """The bib of the apron on two crossed straps."""
    hem = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 1.4, np.minimum(v, 1 - v) * 1.5) < 0.05
    resin = lambda u, v: S.noise(v * 13, u * 2.4, 1.6, 3) > 0.88
    bib = S.skin("Bib", "Leather", lambda u, v: ((v - 0.5) * (1.3 + 0.3 * u), -0.57 + 0 * u, 0.44 - 1.36 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.045, lambda u, v: 0.012 * hem(u, v) + 0.01 * resin(u, v), [HIDE, HIDE_RIM, RESIN], lambda u, v: np.where(hem(u, v), 1, np.where(resin(u, v), 2, 0)), fine=(200, 200))
    straps = [S.bar(f"Strap{s}", "Leather", [(0.56 * s, -0.6, 0.38), (0.58 * s, -0.5, 0.86), (0.56 * s, 0, 0.88), (0.5 * s, 0.5, 0.86), (0.4 * s, 0.57, 0.66), (-0.62 * s, 0.575, -0.72)], [(0.075, 0.018)] * 6, side=(1, 0, 0), fine_family=HIDE_RIM, follow=True) for s in (-1, 1)]
    return _on("UpperTorso", [bib, straps])


def roller():
    """A pad of sheepskin on the right shoulder for the pole, held by a harness for the dragging rope."""
    path = np.array([(-0.68, 0.1), (-0.63, 0.66), (-0.44, 0.9), (0, 0.95), (0.44, 0.9), (0.63, 0.66), (0.68, 0.1)], float)
    run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(path, axis=0).T))])
    run /= run[-1]
    curl = lambda u, v: np.sin(v * 31 + 2.4 * np.sin(u * 37)) * np.sin(u * 58 + 2.0 * np.sin(v * 19))
    pad = S.skin("Pad", "Cloth", lambda u, v: (-0.68 - (v - 0.5) * 0.6, np.interp(u, run, path[:, 0]), np.interp(u, run, path[:, 1]) + 0.05 * np.sin(np.pi * v)), run, np.linspace(0, 1, 5), 0.1, lambda u, v: 0.035 * curl(u, v), [FLEECE, FLEECE_DARK], lambda u, v: (curl(u, v) < -0.5).astype(int), fine=(320, 120))
    ring = S.loop("Ring", "Iron", lambda u: (0.15 * np.sin(2 * np.pi * u), 0.66 + 0 * u, 0.05 + 0.15 * np.cos(2 * np.pi * u)), (0.03, 0.03), 14, 6, families=[CAMP_IRON])
    girth = S.loop("Girth", "Leather", lambda u: (*_hug(u, 1.04, 0.565, 0.56), -0.42 + 0 * u), (0.1, 0.022), 24, 4, side=(0, 0, 1), square=5, families=[HIDE, HIDE_RIM], region=lambda u, v: (np.abs(((v * 2 + 0.5) % 1) - 0.5) > 0.36).astype(int))
    return _on("UpperTorso", [pad, _strap("Harness0", -0.62, 0.74, -0.42, HIDE, 0.085, 0.01), _strap("Harness1", 0.62, -0.74, -0.42, HIDE, 0.085, 0.03), girth, _buckle(0.0, -0.42, CAMP_IRON, -0.62), ring])


def roller_belt():
    """A broad back belt; a coil of rope on one hip, two iron dogs that pin a log down on the other."""
    coil = [S.loop(f"Coil{i}", "Cloth", lambda u, i=i: (1.12 + 0.07 * (i % 2), 0.02 + (0.32 + 0.03 * i) * np.sin(2 * np.pi * u), -0.36 + (0.4 + 0.03 * i) * np.cos(2 * np.pi * u)), (0.05, 0.05), 14, 5, relief=lambda u, v: 0.012 * np.sin(2 * np.pi * (2 * v + 30 * u)), families=[TWINE]) for i in range(3)]
    tie = _rod("CoilTie", (1.02, 0.02, 0.12), (1.22, 0.02, -0.06), 0.045, TARRED, "Cloth", 6)
    dogs = [S.bar(f"Dog{i}", "Iron", [(-0.4 - 0.05 * i, -0.76 - 0.05 * i, -0.24), (-0.4 - 0.05 * i, -0.76 - 0.05 * i, 0.06 - 0.12 * i), (-0.86 - 0.05 * i, -0.72 - 0.05 * i, 0.06 - 0.12 * i), (-0.86 - 0.05 * i, -0.72 - 0.05 * i, -0.24)], [(0.012, 0.012), (0.045, 0.045), (0.045, 0.045), (0.012, 0.012)], side=(0, 1, 0), segs=4, square=4, fine_family=CAMP_IRON) for i in range(2)]
    return _on("LowerTorso", [_waist("Cloth#CFC09A~s0.8"), _belt("Belt", 0.1, "Leather#7A4E30~s3~h0.6", "Leather#3E281C~s4~h0.5", 0.2, 0.64), _buckle(0, 0.1, CAMP_IRON, -0.685), coil, tie, dogs])


def calks():
    """Iron teeth on two straps under the shoe, to stand on wet logs."""
    band = lambda y: S.loop(f"Strap{y}", "Leather", lambda u, y=y: (0.585 * _round(np.sin(2 * np.pi * u), 0.25), y + 0 * u, 0.02 + 0.18 * _round(np.cos(2 * np.pi * u), 0.35)), (0.06, 0.02), 14, 4, side=(0, 1, 0), square=5, families=["Leather#4A3022~s3~h0.6"])
    teeth = [S.turned(f"Tooth{x}{y}", "Iron", [(0, 0.05), (0.06, 0.04), (0.02, -0.1), (0, -0.11)], 6, at=(x, y, -0.16), fine_family=CAMP_IRON) for x in (-0.38, 0.38) for y in (-0.46, 0.2)]
    return _on("Foot", [band(-0.38), band(0.22), teeth, [_box(f"Clasp{y}", "Iron", (0.03, 0.16, 0.14), (0.62 * 0.98, y, 0.02), CAMP_IRON) for y in (-0.38, 0.22)]])


REED, REED_DARK, REED_PALE = "Cloth#B9A45E~s2.4~h1", "Cloth#7E7440~s2.4~h1", "Cloth#D8C98A~s2.4~h1"


def rafter_hat():
    """A wide low hat of river reeds, plaited from the crown out, a heron's feather and two fish hooks in the band."""
    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, (0, 0.3, 0.42, 1), (0.01, 0.62, 0.8, 1.27))
        z = np.interp(u, (0, 0.12, 0.3, 0.42, 1), (1.0, 0.95, 0.7, 0.52, 0.3)) + 0.02 * np.cos(3 * a) * u - 0.17 * r * np.cos(a)
        return r * np.sin(a), r * np.cos(a), z
    plait = lambda u, v: np.sin(2 * np.pi * (v * 34 + u * 5)) * np.sin(2 * np.pi * (v * 34 - u * 5))
    band = lambda u: (u > 0.36) & (u < 0.44)
    hat = S.skin("Hat", "Cloth", surf, (0, 0.12, 0.3, 0.42, 0.7, 1), np.linspace(0, 1, 19), 0.045, lambda u, v: 0.012 * plait(u, v), [REED, REED_DARK, MADDER, REED_PALE], lambda u, v: np.where(band(u), 2, np.where(u > 0.95, 1, np.where(plait(u, v) < -0.35, 1, np.where(plait(u, v) > 0.7, 3, 0)))), fine=(240, 620))
    feather = [S.bar("Feather", "Cloth", [(0.74, 0.2, 0.5), (0.86, 0.46, 0.74), (0.92, 0.78, 0.9), (0.9, 1.08, 0.94)], [(0.02, 0.012), (0.1, 0.014), (0.11, 0.012), (0.02, 0.008)], side=(0.3, -0.5, 0.8), square=2, fine_family="Cloth#8FA2B2~s2", smooth=3), S.bar("Quill", "Bone", [(0.73, 0.18, 0.49), (0.865, 0.45, 0.75), (0.925, 0.78, 0.915), (0.9, 1.1, 0.95)], [(0.014, 0.02)] * 4, segs=4, fine_family="Bone#EFE6D0~r1~h0.1", smooth=3)]
    return _on("Head", [hat, feather])


def rafter():
    """A short cape of reeds against the spray, three rows laid one over the other."""
    row = lambda u: (np.maximum(u - 0.16, 0) / 0.84 * 3) % 1
    stem = lambda u, v: (v * 130 + 0.3 * np.sin(u * 9 + v * 40)) % 1
    ragged = lambda u, v: row(u) > 0.86 + 0.1 * np.sin(np.floor(v * 130) * 2.4)
    cape = _cape("Reeds", [REED, REED_DARK, REED_PALE], -0.02, -0.2, 0.09, lambda u, v: np.where(ragged(u, v) | (stem(u, v) < 0.2), 1, np.where(stem(u, v) > 0.8, 2, 0)), lambda u, v: 0.05 * row(u) * (u > 0.16) + 0.01 * (stem(u, v) > 0.2), 1.26, 5)
    return _on("UpperTorso", cape)


def rafter_belt():
    """A sash the green of deep water, a wooden whistle for those downstream, a short line with its float."""
    sash = S.loop("Sash", "Cloth", lambda u: (*_hug(u, 1.06, 0.6, 0.57), 0.08 + 0 * u), (0.17, 0.035), 24, 4, side=(0, 0, 1), square=4, families=["Cloth#2F7A74~s1.5", "Cloth#1E524E~s1.5"], relief=lambda u, v: 0.014 * np.sin(2 * np.pi * 7 * v), region=lambda u, v: (np.sin(2 * np.pi * 7 * v) < -0.6).astype(int))
    ends = [S.bar(f"SashEnd{i}", "Cloth", [(0.66, -0.68, 0.1), (0.7 + 0.1 * i, -0.78, -0.2), (0.7 + 0.14 * i, -0.8, -0.86 + 0.2 * i)], [(0.07, 0.03), (0.13, 0.025), (0.16, 0.016)], side=(1, 0, 0), square=3, fine_family="Cloth#2F7A74~s1.5", smooth=2) for i in (-1, 1)]
    whistle = [_rod("WhistleCord", (-0.54, -0.66, 0.1), (-0.56, -0.76, -0.26), 0.018, TARRED, "Cloth", 5), _rod("Whistle", (-0.56, -0.77, -0.22), (-0.6, -0.8, -0.66), 0.06, "Cloth#E2BE84~s0.8"), S.detail(S.stud((-0.575, -0.84, -0.36), 0.03, BURNT, 0))]
    return _on("LowerTorso", [_waist("Cloth#A9C8D8~s0.8"), sash, ends, whistle, _rod("Line", (-0.8, -0.6, 0.08), (-0.88, -0.66, -0.3), 0.018, TWINE, "Cloth", 5), _float("LineFloat", (-0.89, -0.67, -0.4), 0, 0.12, (0, 0, 0))])


def cook_hat():
    """A soft round cap of old blanket, the big wooden spoon stuck through its band where it can be found."""
    cap = _knit("Cloth#8A7A9A~s1.8", "Cloth#5E5070~s1.8")
    wood = "Cloth#C2915A~s0.8"
    spoon = _moved([S.bar("Spoon", "Timber", [(0, 0, -0.78), (0, 0, 0.62)], [(0.045, 0.036), (0.055, 0.036)], side=(1, 0, 0), segs=6, square=2, fine_family=wood),
                    S.turned("SpoonBowl", "Timber", [(0, 0.26), (0.16, 0.18), (0.21, 0), (0.15, -0.19), (0, -0.26)], 9, squash=0.4, at=(0, 0, 0.8), fine_family=wood)], (0.3, -0.12, 0.56), (0, -48, 0))  # in at the rolled edge, out through the crown
    return _on("Head", [cap, spoon])


def cook():
    """Sleeves up, a flour sack for a bib."""
    hem = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 1.4, np.minimum(v, 1 - v) * 1.6) < 0.035
    soup = lambda u, v: (np.hypot((v - 0.7) * 1.6, u - 0.72) < 0.07) | (np.hypot((v - 0.76) * 1.6, u - 0.86) < 0.04) | (np.hypot((v - 0.3) * 1.6, u - 0.88) < 0.05)
    bib = S.skin("Bib", "Cloth", lambda u, v: ((v - 0.5) * 1.62, -0.57 + 0 * u, 0.42 - 1.34 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.04, lambda u, v: 0.01 * hem(u, v), ["Cloth#E6DAC0~s1", "Cloth#B49C70~s1.4", "Cloth#5E7A8A~s1.6", "Cloth#C0803C~s1.5"], lambda u, v: np.where(hem(u, v), 1, np.where(soup(u, v), 3, 0)), fine=(260, 260))
    straps = [S.bar(f"Strap{s}", "Cloth", [(0.62 * s, -0.6, 0.36), (0.62 * s, -0.5, 0.86), (0.6 * s, 0, 0.88), (0.5 * s, 0.5, 0.86), (0.4 * s, 0.57, 0.66), (-0.6 * s, 0.575, -0.72)], [(0.07, 0.016)] * 6, side=(1, 0, 0), fine_family="Cloth#B49C70~s1.4", follow=True) for s in (-1, 1)]
    return _on("UpperTorso", [bib, straps])


def cook_apron():
    """The rest of the sack down to the knee, its stamp upside down, a thick cloth for hot handles, onions on a string."""
    edge = lambda u, v: np.minimum((1 - u) * 1.5, (0.5 - np.abs(v - 0.5)) * 1.8)
    soup = lambda u, v: (np.hypot((v - 0.2) * 1.4, u - 0.34) < 0.05) | (np.hypot((v - 0.25) * 1.4, u - 0.47) < 0.028) | (np.hypot((v - 0.84) * 1.4, u - 0.7) < 0.055)
    stamp = lambda u, v: _crew_mark((v - 0.5) * 3.7, (u - 0.5) * 3.4)
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.75, lambda u: 0.88 + 0.08 * u, folds=0.03), (0, 0.35, 1), np.linspace(0, 1, 9), 0.04, lambda u, v: 0.01 * (edge(u, v) < 0.05), ["Cloth#E6DAC0~s1", "Cloth#B49C70~s1.4", "Cloth#C0803C~s1.5", "Cloth#5E7A8A~s1.6"], lambda u, v: np.where(edge(u, v) < 0.05, 1, np.where(stamp(u, v), 3, np.where(soup(u, v), 2, 0))), fine=(300, 300))
    string = _rod("OnionString", (0.72, -0.7, 0.12), (0.76, -0.8, -0.86), 0.03, TWINE, "Cloth", 5)
    onions = [S.turned(f"Onion{i}", "Bone", [(0, 0.2), (0.03, 0.15), (0.12, 0.07), (0.15, -0.02), (0.1, -0.12), (0, -0.14)], 9, at=(0.76 + 0.1 * (-1) ** i, -0.84, -0.14 - 0.17 * i), rot=(0, 20 * (-1) ** i, 0), fine_family=("Bone#C98A3E~r0.7~h0.2", "Bone#B5713A~r0.7~h0.2")[i % 2]) for i in range(5)]
    cloth = S.bar("PotCloth", "Cloth", [(-0.86, -0.46, 0.14), (-0.95, -0.56, -0.18), (-0.99, -0.58, -0.66)], [(0.1, 0.04), (0.18, 0.05), (0.21, 0.03)], side=(-0.6, 0.8, 0), square=3, fine_family=MADDER)
    return _on("LowerTorso", [_waist("Cloth#7A3E58~s0.8"), apron, _belt("Belt", 0.12, "Leather#6E4E34~s3~h0.6", "Leather#46301F~s4~h0.5", 0.1, 0.66), string, onions, cloth])


JAY = "Cloth#3E86B8~s2"


def forewoman_hat():
    """A stiff felt hat of the camp's own green, a jay's feather, the red band."""
    ribbon = lambda u: (u > 0.42) & (u < 0.53)
    hat = _hat([FELT_PINE, FELT_DARK, MADDER], 1.12, 1.02, 0.05, lambda u, v: np.where(ribbon(u), 2, np.where(u > 0.95, 1, 0)), lambda u, v: 0.022 * ribbon(u), wave=0.1)
    bars = [S.bar("Feather", "Cloth", [(-0.72, -0.24, 0.42), (-0.82, -0.12, 0.76), (-0.86, 0.08, 1.12), (-0.8, 0.24, 1.36)], [(0.02, 0.012), (0.1, 0.014), (0.11, 0.012), (0.02, 0.008)], side=(0.2, 0.9, -0.3), square=2, fine_family=JAY, smooth=3)]
    bars += [_box(f"Bar{k}", "Cloth", (0.05, 0.19, 0.035), tuple(np.array((-0.8, -0.16, 0.68)) + k * np.array((-0.018, 0.07, 0.13))), ("Cloth#1E2C3C~s2", "Cloth#EFF2F2~s2")[k % 2], (-24, 0, 0)) for k in range(4)]
    return _on("Head", [hat, bars])


def forewoman():
    """A short waxed cape against the wet."""
    wax, seam = "Cloth#6F7D46~s0.7", "Cloth#3E4A2A~s0.7"
    line = lambda u, v: np.abs(_edge(u, v) - 0.05) < 0.028
    cape = _cape("Cape", [wax, seam], 0.12, -0.3, 0.1, lambda u, v: np.where(line(u, v), 1, 0), lambda u, v: 0.012 * line(u, v) + 0.014 * S.noise(u * 6, v * 16, 1, 7), 1.25, 5)
    lining = _cape("Lining", ["Cloth#9A7E54~s1.4"], 0.14, -0.27, 0.1, wide=1.25, folds=5)
    for o in lining:
        o.data.transform(Matrix.Diagonal((0.968, 0.95, 1, 1)))
    return _on("UpperTorso", [cape, lining])


def forewoman_belt():
    """The skirts of a riding coat over the trousers, open in front; a measuring cord with knots, red chalk in brass,
    and a bunch of tally sticks: one for every raft this year."""
    wool, edge = "Cloth#4A5A68~s1.5", "Cloth#2E3A46~s1.5"
    gap = lambda v: np.abs(v - 0.5) < 0.012
    trim = lambda u, v: (u > 0.93) | (np.abs(v - 0.5) < 0.034)
    coat = _skirt("Coat", (1.05, 0.565), (1.24, 0.92), 1.75, 6, [wool, edge, "Cloth#7A6E58~s1.6"], lambda u, v: np.where(gap(v), 1, np.where(trim(u, v), 1, np.where(u > 0.86 + 0.04 * np.sin(v * 37), 2, 0))), lambda u, v: 0.01 * trim(u, v) - 0.02 * gap(v))
    cord = [S.loop(f"Measure{i}", "Cloth", lambda u, i=i: (-0.7 + (0.17 + 0.03 * i) * np.sin(2 * np.pi * u), -0.78 - 0.04 * i, -0.2 + (0.26 + 0.03 * i) * np.cos(2 * np.pi * u)), (0.026, 0.026), 12, 5, families=[SPOT]) for i in range(3)]
    knots = [S.turned(f"Knot{k}", "Cloth", [(0, 0.05), (0.05, 0.02), (0.05, -0.02), (0, -0.05)], 6, at=(-0.7 + 0.23 * np.sin(a), -0.87, -0.2 + 0.32 * np.cos(a)), fine_family=MADDER) for k, a in enumerate((0.6, 1.9, 3.2, 4.5))]
    chalk_ = [_rod("ChalkHolder", (-0.3, -0.7, 0.16), (-0.32, -0.76, -0.26), 0.055, K.BRASS, "Brass", 8), _rod("RedChalk", (-0.32, -0.76, -0.24), (-0.33, -0.78, -0.42), 0.042, "Bone#C2422C~r1.6~h0.1", "Bone", 8)]
    sticks = [S.loop("TallyRing", "Brass", lambda u: (0.6 + 0.15 * np.sin(2 * np.pi * u), -0.75 + 0 * u, -0.1 + 0.15 * np.cos(2 * np.pi * u)), (0.026, 0.026), 12, 5, families=[K.BRASS])]
    for k in range(6):
        lean, y = np.radians(-30 + 12 * k), -0.8 - 0.035 * (k % 2)
        long_ = 0.62 + 0.09 * ((k * 5) % 3)
        spot = lambda d, off=0.0: (0.6 + 0.1 * np.sin(lean) + d * np.sin(lean), y + off, -0.18 - d * np.cos(lean))
        sticks.append(_box(f"Tally{k}", "Timber", (0.105, 0.045, long_), spot(long_ / 2), ("Cloth#E6C48C~s0.8", "Cloth#C99A58~s0.8", "Cloth#D8B074~s0.8")[k % 3], (0, -np.degrees(lean), 0)))
        sticks += [S.detail(o) for i in range(4) for o in _box(f"Notch{k}{i}", "Timber", (0.11, 0.014, 0.022), spot(0.2 + 0.1 * i, -0.022), BURNT, (0, -np.degrees(lean), 0))[1:]]
    return _on("LowerTorso", [_waist("Cloth#7F8E6A~s0.8"), coat, _belt("Belt", 0.1, "Leather#5E4030~s3~h0.6", "Leather#36261C~s4~h0.5", 0.12, 0.62), _buckle(0, 0.1, y=-0.665), cord, knots, chalk_, sticks])


# The camp's tools. None of them is a weapon: a saw for two, a blunt iron for bark, a hook that turns logs, a pole, a stamp
def cross_saw():
    """A saw for two, along x: (0, 0, 0) in the middle of the blade's back; a fist round each upright grip at x = -2.75 and 2.75, z = 0.1."""
    steel, edge = "Bone#A9B2B6~r0.5~h0.15", "Bone#7E868A~r0.6~h0.15"
    long_ = 2.55
    belly = lambda x: -0.36 - 0.34 * (1 - (x / long_) ** 2)
    blade = S.skin("Blade", "Iron", lambda u, v: ((v - 0.5) * 2 * long_, -0.02 + 0 * u, 0.06 * (1 - ((v - 0.5) * 2) ** 2) + (belly((v - 0.5) * 2 * long_) - 0.06) * u), (0, 1), np.linspace(0, 1, 13), 0.04, None, [steel, edge], lambda u, v: (u > 0.84).astype(int), fine=(60, 400))
    teeth = [S.bar(f"Tooth{k}", "Iron", [(x, 0, belly(x) + 0.05), (x, 0, belly(x) - 0.13)], [(0.085, 0.018), (0.012, 0.012)], side=(1, 0, 0), square=8, fine_family=edge) for k, x in enumerate(np.linspace(-2.3, 2.3, 24))]
    grips = [[_rod(f"Grip{s}", (2.75 * s, 0, -0.98), (2.75 * s, 0, 1.06), 0.1, "Cloth#8E5E34~s0.8", segs=8), S.turned(f"Cap{s}", "Timber", [(0, 0.08), (0.11, 0.05), (0.13, -0.04), (0, -0.08)], 8, at=(2.75 * s, 0, 1.1), fine_family="Cloth#6E4526~s0.8"), _box(f"Tang{s}", "Iron", (0.36, 0.07, 0.2), (2.62 * s, 0, -0.16), edge)] for s in (-1, 1)]
    return _prop([blade, teeth, grips])


def bark_iron():
    """A long ash handle, a blunt spoon of iron at its end that slides between wood and bark. (0, 0, 0) at the lower hand, the iron at z = -2.3."""
    spoon = S.slab("Spoon", "Iron", lambda s, t: ((t - 0.5) * 2 * np.interp(s, (0, 0.3, 0.75, 1), (0.08, 0.2, 0.27, 0.2)), -1.95 - 0.62 * s), lambda s, t: 0.035 - 0.022 * s, (0, 0.3, 0.75, 1), (0, 0.5, 1), families=[CAMP_IRON, "Bone#C2C8CA~r0.5~h0.1"], region=lambda s, t: (s > 0.86).astype(int), fine=(80, 60))
    return _prop([_rod("Handle", (0, 0, -1.7), (0, 0, 2.5), 0.075, "Cloth#C99A5C~s0.8", segs=8), S.turned("Knob", "Timber", [(0, 0.1), (0.11, 0.06), (0.12, -0.04), (0, -0.1)], 8, at=(0, 0, 2.54), fine_family="Cloth#8E5E34~s0.8"), S.turned("Socket", "Iron", [(0.07, 0.24), (0.11, 0.2), (0.1, -0.24), (0.05, -0.3)], 8, at=(0, 0, -1.72), fine_family=CAMP_IRON), spoon])


def hook_pole():
    """The pole that turns logs: a thick handle, an iron nose, a swinging hook that bites into the bark towards -y. (0, 0, 0) at the lower hand."""
    hook = S.bar("Hook", "Iron", [(0, -0.06, -1.55), (0, -0.62, -1.7), (0, -1.0, -2.1), (0, -1.02, -2.56), (0, -0.74, -2.86)], [(0.05, 0.05), (0.055, 0.05), (0.055, 0.05), (0.045, 0.04), (0.012, 0.012)], side=(1, 0, 0), segs=6, square=3, fine_family=CAMP_IRON, smooth=3)
    pin = S.turned("Pin", "Iron", [(0, 0.16), (0.07, 0.15), (0.07, -0.15), (0, -0.16)], 8, at=(0, -0.06, -1.55), rot=(0, 90, 0), fine_family="Iron#5E5A56~r1.1~w0.6~h0.2")
    bands = [S.turned(f"Band{z}", "Iron", [(0.09, 0.09), (0.135, 0.08), (0.135, -0.08), (0.09, -0.09)], 8, at=(0, 0, z), fine_family=CAMP_IRON) for z in (-1.55, -2.35)]
    wrap = S.turned("Wrap", "Leather", [(0.08, 0.36), (0.115, 0.33), (0.115, -0.33), (0.08, -0.36)], 8, at=(0, 0, 1.5), fine_family=HIDE_RIM)
    return _prop([S.turned("Handle", "Timber", [(0, 2.45), (0.07, 2.42), (0.085, 1.2), (0.11, -1.4), (0.12, -2.4), (0, -2.42)], 8, fine_family="Cloth#B98A54~s0.8"), S.turned("Nose", "Iron", [(0.09, 0.2), (0.12, 0.16), (0.1, -0.1), (0.015, -0.42), (0, -0.42)], 8, at=(0, 0, -2.44), fine_family=CAMP_IRON), hook, pin, bands, wrap])


def raft_pole():
    """A long peeled fir pole with an iron shoe, for the river bed and for other people's logs. (0, 0, 0) at the lower hand."""
    shoe_ = [S.turned("Shoe", "Iron", [(0.07, 0.26), (0.1, 0.22), (0.085, -0.1), (0.015, -0.4), (0, -0.4)], 8, at=(0, 0, -4.2), fine_family=CAMP_IRON), S.bar("Barb", "Iron", [(0, 0.06, -4.1), (0, 0.24, -4.24), (0, 0.27, -4.06)], [(0.035, 0.035), (0.035, 0.03), (0.01, 0.01)], side=(1, 0, 0), segs=5, fine_family=CAMP_IRON, smooth=2)]
    paint = [S.turned(f"Ring{k}", "Cloth", [(0.06, 0.07), (0.098, 0.06), (0.098, -0.06), (0.06, -0.07)], 8, at=(0, 0, -0.9 - 0.5 * k), fine_family=(MADDER, SPOT)[k % 2]) for k in range(6)]
    return _prop([S.bar("Pole", "Timber", [(0.03, 0, -4.1), (-0.02, 0.02, -1.5), (0.03, 0, 1.2), (0, 0, 3.6)], [(0.085, 0.085), (0.085, 0.085), (0.075, 0.075), (0.06, 0.06)], segs=8, square=2, fine_family="Cloth#DDBB84~s0.8", smooth=2), shoe_, paint])


def mark_hammer():
    """The stamp: a hammer whose iron face carries the crew's pine, turned round so that it reads right on the log. Held at (0, 0, 0), it strikes towards -y."""
    face = S.skin("Face", "Iron", lambda u, v: (-0.24 * u * np.sin(2 * np.pi * v), -0.36 + 0 * u, 0.95 + 0.24 * u * np.cos(2 * np.pi * v)), (0, 1), np.linspace(0, 1, 11), 0.0, lambda u, v: 0.03 * _crew_mark(u * np.sin(2 * np.pi * v), u * np.cos(2 * np.pi * v)), [CAMP_IRON, "Bone#C2C8CA~r0.5~h0.1"], lambda u, v: _crew_mark(u * np.sin(2 * np.pi * v), u * np.cos(2 * np.pi * v)).astype(int), fine=(90, 200))
    head = S.turned("Head", "Iron", [(0, 0.44), (0.12, 0.44), (0.15, 0.1), (0.13, -0.06), (0.24, -0.16), (0.245, -0.35), (0.235, -0.36)], 11, at=(0, 0, 0.95), rot=(-90, 0, 0), fine_family="Bone#6A6864~r0.7~h0.3")
    return _prop([_rod("Handle", (0, 0, -0.7), (0, 0, 1.14), 0.07, "Cloth#C99A5C~s0.8", segs=8), head, face, S.turned("Wrap", "Cloth", [(0.06, 0.24), (0.1, 0.2), (0.1, -0.2), (0.06, -0.24)], 8, at=(0, 0, -0.36), fine_family=MADDER)])


def _log(name: str, long_: float, r: float, peeled: float = 0.0, marked: bool = False) -> list:
    """A pine trunk along x. peeled = the share of its length, from +x, that is already without bark; marked = the crew's stamp on both ends."""
    half = long_ / 2
    bark = lambda u, v: S.noise(v * 22, u * long_ * 1.1, 1.0, 21)
    bare = lambda u, v: u > 1 - peeled + 0.03 * np.sin(v * 21) + 0.02 * np.sin(v * 47)
    girth = lambda u, v: r * (1 + 0.02 * np.sin(2 * np.pi * 3 * v + 1) - 0.05 * bare(u, v))
    body = S.skin(name, "Bone", lambda u, v: ((u - 0.5) * long_, -girth(u, v) * np.sin(2 * np.pi * v), girth(u, v) * np.cos(2 * np.pi * v)), (0, 0.34, 0.67, 1), np.linspace(0, 1, 13), 0.0, lambda u, v: 0.05 * (bark(u, v) - 0.5) * ~bare(u, v),
                  ["Bone#7A5640~r1.6~h0.8", "Bone#5A3E2E~r1.6~h0.8", "Cloth#E3BF84~s0.8", "Cloth#D0A566~s0.8"], lambda u, v: np.where(bare(u, v), np.where(bark(u, v) > 0.72, 3, 2), (bark(u, v) < 0.42).astype(int)), fine=(260, 260))
    ends = []
    for s in (-1, 1):
        rings = lambda u, v: np.abs((u * 7 + 0.12 * np.sin(2 * np.pi * v * 2)) % 1 - 0.5) > 0.42
        mark = lambda u, v: _crew_mark(u * np.sin(2 * np.pi * v) * 2.1, u * np.cos(2 * np.pi * v) * 2.1) & marked
        ends.append(S.skin(f"{name}End{s}", "Bone", lambda u, v, s=s: (half * s, -s * -1.0 * 1.0 * r * u * np.sin(2 * np.pi * v), r * u * np.cos(2 * np.pi * v)), (0, 1), np.linspace(0, 1, 13), 0.0, lambda u, v: -0.02 * mark(u, v), ["Cloth#E6C48C~s0.8", "Cloth#C99A58~s0.8", BURNT], lambda u, v: np.where(mark(u, v), 2, np.where(rings(u, v), 1, 0)), fine=(110, 260)))
    return [body, ends]


def _trestle(name: str, x: float, top: float, deep: float) -> list:
    """Two crossed poles that hold a log; `top` = where they cross."""
    return [_rod(f"{name}{s}", (x + 0.08 * s, -0.5 * s, top + 0.5), (x + 0.08 * s, 0.62 * s, top - deep), 0.11, "Cloth#8E6A44~s0.8", segs=7) for s in (-1, 1)]


def saw_log():
    """The log on two trestles that the saw works on: (0, 0, 0) on top of the log, over the cut; it lies along x, 3 studs over the ground."""
    r = 0.62
    return _prop([_moved(_log("Log", 6.4, r, marked=True), (0.9, 0, -r)), _trestle("TrestleA", -1.5, -1.42, 1.58), _trestle("TrestleB", 3.2, -1.42, 1.58)])


def peel_log():
    """A log half out of its bark, low on two trestles: (0, 0, 0) on its top, 1.95 studs over the ground."""
    r = 0.62
    return _prop([_moved(_log("Log", 6.6, r, peeled=0.45), (0.5, 0, -r)), _trestle("TrestleA", -1.9, -1.36, 0.59), _trestle("TrestleB", 2.9, -1.36, 0.59), [_curl(f"Curl{k}", (x, y, -1.8), a, (0, 0, t), fam) for k, (x, y, a, t, fam) in enumerate(((1.6, 0.9, 0.22, 30, "Cloth#D8A45E~s0.8"), (2.3, 0.7, 0.18, -40, "Cloth#B9834A~s0.8"), (0.6, 0.8, 0.2, 80, "Cloth#D8A45E~s0.8"), (1.2, -0.9, 0.2, 10, "Cloth#B9834A~s0.8")))]])


def roll_log():
    """The log on its way to the water: (0, 0, 0) in its middle, along x; it turns round that line."""
    return _prop(_log("Log", 5.6, 0.75, marked=True))


def cook_pot():
    """The camp's iron pot on three legs, pease soup in it; (0, 0, 0) in the middle of the soup, 1.9 studs over the ground."""
    iron = "Bone#55524E~r1~h0.4"
    pot = S.turned("Pot", "Iron", [(0.0, -1.42), (0.62, -1.3), (1.0, -0.86), (1.04, -0.42), (0.86, 0.06), (0.98, 0.16), (0.9, 0.2), (0.78, 0.06), (0.76, -0.1)], 14, fine_family=iron)
    soup = S.turned("Soup", "Bone", [(0, 0.0), (0.8, 0.0), (0.78, -0.05)], 14, fine_family="Bone#B9A24A~r0.6~h0.3")
    bits = [S.turned(f"Bit{k}", "Bone", [(0, 0.05), (0.09, 0.02), (0.1, -0.03)], 6, at=(x, y, 0.0), fine_family=fam) for k, (x, y, fam) in enumerate(((0.3, 0.2, "Bone#D8602E~r1"), (-0.35, -0.15, "Bone#6E8A46~r1"), (0.05, -0.45, "Bone#D8602E~r1"), (-0.2, 0.4, "Bone#E6D7A0~r1")))]
    legs = [_rod(f"Leg{a}", (0.66 * np.cos(np.radians(a)), 0.66 * np.sin(np.radians(a)), -1.1), (0.86 * np.cos(np.radians(a)), 0.86 * np.sin(np.radians(a)), -1.9), 0.09, iron, "Iron", 6) for a in (90, 210, 330)]
    ears = [S.loop(f"Ear{s}", "Iron", lambda u, s=s: (1.02 * s + 0.0 * u, 0.2 * np.sin(2 * np.pi * u), 0.0 + 0.2 * np.cos(2 * np.pi * u)), (0.05, 0.05), 10, 5, side=(1, 0, 0), families=[iron]) for s in (-1, 1)]
    return _prop([pot, soup, bits, legs, ears])


def camp_ladle():
    """The camp's ladle, for a crew that eats a pot at a time."""
    wood = "Cloth#A8743E~s0.8"
    return _prop([S.bar("Ladle", "Timber", [(0, 0, 0.8), (0, 0, 0), (0, -0.05, -1.1)], [(0.075, 0.05), (0.06, 0.045), (0.065, 0.05)], side=(1, 0, 0), fine_family=wood, smooth=2),
                  S.turned("Scoop", "Timber", [(0, -0.23), (0.24, -0.15), (0.32, 0.09), (0.26, 0.09), (0, 0.03)], 11, at=(0, -0.25, -1.22), fine_family=wood)])


def camp_bowl():
    """Pease soup in a deep wooden bowl."""
    return _prop([S.turned("Bowl", "Timber", [(0, -0.26), (0.27, -0.26), (0.51, 0.0), (0.6, 0.22), (0.52, 0.22), (0, 0.12)], 13, fine_family="Cloth#B8844A~s0.8"),
                  S.turned("Soup", "Bone", [(0, 0.15), (0.53, 0.15), (0.5, 0.08)], 13, fine_family="Bone#B9A24A~r0.6~h0.3"),
                  [S.stud((x, y, 0.15), 0.075, fam, 0) for x, y, fam in ((0.15, 0.08, "Bone#D8602E~r1"), (-0.18, 0.15, "Bone#6E8A46~r1"), (-0.05, -0.22, "Bone#E6D7A0~r1"))]])


def bark_strip():
    """One strip of bark as the peeling iron lifts it: (0, 0, 0) where it still holds to the trunk, it rises towards -x and curls over, bark outside, pale inside."""
    x, z, heading, pts, out = 0.0, 0.0, 0.05, [], []
    for i in range(13):
        pts.append((x, z))
        out.append((-np.sin(heading), np.cos(heading)))
        heading += 0.09 + 0.022 * i
        x, z = x + 0.137 * np.cos(heading), z + 0.137 * np.sin(heading)
    side = lambda k: [(-(a + k * o[0]), 0.0, b + k * o[1]) for (a, b), o in zip(pts, out)]
    width = [0.2 + 0.035 * np.sin(1.7 * i) - (0.09 if i in (0, 12) else 0) for i in range(13)]
    return _prop([S.bar("Bark", "Bone", side(0.03), [(w, 0.035) for w in width], side=(0, 1, 0), segs=4, square=2, fine_family="Bone#7A5640~r1.6~h0.8", smooth=1),
                  S.bar("Bast", "Cloth", side(-0.02), [(w * 0.97, 0.025) for w in width], side=(0, 1, 0), segs=4, square=2, fine_family="Cloth#E3BF84~s0.8", smooth=1)])


def log_mark():
    """The crew's pine as it stays in the end of a log: burnt in, thin, (0, 0, 0) in its middle on the wood; it faces -y."""
    r = 0.36
    pine = [S.bar(f"Pine{k}", "Bone", [(0, 0, low * r), (0, 0, (low + high * 0.5) * r), (0, 0, (low + high) * r)], [(wide * r, 0.012), (wide * r * 0.5, 0.012), (0.004, 0.012)], side=(1, 0, 0), segs=4, square=2, fine_family=BURNT)
            for k, (low, wide, high) in enumerate(((-0.12, 0.46, 0.36), (0.14, 0.36, 0.32), (0.38, 0.26, 0.32)))]
    trunk = S.bar("Stem", "Bone", [(0, 0, -0.34 * r), (0, 0, 0)], [(0.07 * r, 0.012)] * 2, side=(1, 0, 0), segs=4, square=2, fine_family=BURNT)
    wave = S.bar("Wave", "Bone", [(x * r, 0, (-0.48 + 0.07 * np.sin(x * 11)) * r) for x in np.linspace(-0.6, 0.6, 9)], [(0.012, 0.06 * r)] * 9, side=(0, 1, 0), segs=4, square=2, fine_family=BURNT, smooth=2)
    return _prop([pine, trunk, wave])


# --------------------------------------------------------------------------
# Astorre's lower square: two peoples under one line of kings, so everybody who works for the city wears two rings that
# hold each other, one of copper for the roofs below, one of iron for the rock above
# --------------------------------------------------------------------------
ROOF, ROOF_DARK, ROOF_PALE = "Cloth#4F9A84~s1.4", "Cloth#2C6656~s1.4", "Cloth#8CC4AE~s1.5"  # the green of old copper
TILE, TILE_DARK, TILE_PALE = "Cloth#5B7086~s1.4", "Cloth#35465A~s1.4", "Cloth#8398AC~s1.5"
FORGE, FORGE_DARK, FORGE_PALE = "Cloth#B8582E~s1.5", "Cloth#6E301C~s1.5", "Cloth#E8C58A~s1.5"
RED_COPPER, ROCK_IRON = "Bone#C8723E~r0.6~h0.1", "Bone#6C737C~r0.6~h0.1"  # drawn as paint: real metal turns black in shade
WASHED, WASHED_DARK, SUDS = "Cloth#E9DFC8~s1.4", "Cloth#B7A47E~s1.5", "Bone#EEF2F0~r0.7~h0.1"


def _linked(at, r: float, thick: float = 0.036) -> list:
    """The two rings, facing -y: iron on the figure's right, copper on its left, each through the other."""
    x, y, z = at
    parts = []
    for name, s, family in (("Iron", -1, ROCK_IRON), ("Copper", 1, RED_COPPER)):
        # each ring leans a little, so at one crossing it lies in front and at the other behind
        parts.append(S.loop(f"Ring{name}", "Bone", lambda u, s=s: (x + s * 0.58 * r + r * np.sin(2 * np.pi * u), y - s * 0.75 * thick * np.cos(2 * np.pi * u), z + r * np.cos(2 * np.pi * u)), (thick, thick), 18, 6, families=[family]))
    return parts


def as_rings():
    """A cord of two colours twisted round the neck, the two rings hanging from it."""
    neck = lambda u: (0.68 * np.sin(2 * np.pi * u), 0.06 - 0.63 * np.cos(2 * np.pi * u), 0.9 - 0.22 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 3)
    cord = S.loop("Cord", "Cloth", neck, (0.075, 0.075), 16, 6, side=(0, 0, 1), relief=lambda u, v: 0.016 * np.sin(2 * np.pi * (2 * v + 11 * u)), families=[TILE_DARK, FORGE], region=lambda u, v: (np.sin(2 * np.pi * (v + 11 * u)) > 0).astype(int))
    return _on("UpperTorso", [cord, _linked((0, -0.7, 0.46), 0.17), _rod("Loop", (0, -0.65, 0.7), (0, -0.7, 0.56), 0.035, TILE_DARK, "Cloth", 6)])


def _scales(rows: float, across: float):
    """Slates laid like fish scales: how deep inside its own slate a point lies, 0 at the lower round edge; and which slate."""
    def cut(u, v):
        row = np.floor(u * rows)
        x = (v * across + 0.5 * (row % 2)) % 1 - 0.5
        return 1 - (u * rows) % 1 - 0.38 * (2 * np.abs(x)) ** 2.2, row * 7 + np.floor(v * across + 0.5 * (row % 2)) * 3
    return cut


def as_weigher_cap():
    """A flat, wide felt cap, a copper pin through it."""
    def surf(u, v):
        a = 2 * np.pi * v
        at = (0, 0.2, 0.42, 0.62, 0.78, 0.86, 1)
        r = np.interp(u, at, (0.01, 0.45, 0.82, 0.96, 0.84, 0.76, 0.75))
        z = np.interp(u, at, (0.86, 0.85, 0.77, 0.6, 0.46, 0.4, 0.24)) - 0.1 * r * np.cos(a - 0.5)
        return r * np.sin(a), r * np.cos(a) + 0.03, z
    seam = lambda u, v: (np.abs((v * 8) % 1 - 0.5) > 0.485) & (u < 0.8)
    cap = S.skin("Cap", "Cloth", surf, (0, 0.2, 0.42, 0.62, 0.78, 0.86, 1), np.linspace(0, 1, 21), 0.045, lambda u, v: -0.012 * seam(u, v), [ROOF, ROOF_DARK], lambda u, v: np.where((u > 0.84) | seam(u, v), 1, 0), fine=(180, 460))
    pin = [_rod("Pin", (-0.5, -0.8, 0.44), (-0.2, -0.9, 0.62), 0.026, RED_COPPER, "Bone", 6), S.turned("PinHead", "Bone", [(0, 0.07), (0.06, 0.04), (0.07, 0), (0.05, -0.05), (0, -0.06)], 8, at=(-0.18, -0.905, 0.63), fine_family=RED_COPPER)]
    return _on("Head", [cap, pin])


def as_weigher():
    """A shoulder cape sewn like the roofs of the lower city: round slates, row over row."""
    cut = _scales(5, 20)
    ground = lambda u, v: np.where(_edge(u, v) < 0.035, 1, np.where(cut(u, v)[0] < 0.1, 1, np.where(cut(u, v)[1] % 5 == 0, 2, np.where(cut(u, v)[1] % 11 == 3, 3, 0))))
    cape = _cape("Slates", [TILE, TILE_DARK, TILE_PALE, ROOF], -0.02, -0.1, 0.1, ground, lambda u, v: 0.035 * (1 - np.clip(cut(u, v)[0], 0, 1)) * (cut(u, v)[0] > 0), 1.24, 4)
    return _on("UpperTorso", cape)


def as_weigher_skirt():
    """A long wool skirt with a hem of slates, the weights of her office on a strap, largest first."""
    cut = _scales(24, 40)
    low = lambda u: (u > 0.79) & (u < 0.96)
    skirt = _skirt("Skirt", WAIST, (1.26, 1.08), 2.72, 7, [TILE_DARK, ROOF, ROOF_PALE, TILE], lambda u, v: np.where(u > 0.965, 1, np.where(low(u), np.where(cut(u, v)[0] < 0.16, 2, 1), np.where(np.abs(u - 0.775) < 0.009, 2, 0))), lambda u, v: 0.012 * low(u) * (1 - np.clip(cut(u, v)[0], 0, 1)), train=0.08)
    strap = S.bar("WeightStrap", "Leather", [(-0.86, -0.6, 0.02), (-0.4, -0.78, -0.2), (0.1, -0.8, -0.26), (0.55, -0.74, -0.12), (0.86, -0.58, 0.06)], [(0.05, 0.02)] * 5, side=(0, 0, 1), fine_family=HIDE_RIM, smooth=2)
    weights = []
    for k, (x, z, r) in enumerate(((-0.6, -0.12, 0.155), (-0.29, -0.23, 0.132), (-0.02, -0.265, 0.11), (0.21, -0.25, 0.09), (0.4, -0.2, 0.073))):
        y = -0.83 - 0.1 * r
        weights += [S.turned(f"Weight{k}", "Bone", [(0, 0.1 * r), (0.35 * r, 0.05 * r), (0.4 * r, -0.35 * r), (0.95 * r, -0.6 * r), (r, -1.0 * r), (1.02 * r, -2.4 * r), (0.95 * r, -2.55 * r), (0, -2.6 * r)], 10, at=(x, y, z - 0.03), fine_family=SUN_BRASS),
                    S.loop(f"Eye{k}", "Bone", lambda u, x=x, y=y, z=z, r=r: (x + 0.42 * r * np.sin(2 * np.pi * u), y, z + 0.02 + 0.42 * r * np.cos(2 * np.pi * u)), (0.022, 0.022), 9, 5, families=[SUN_BRASS])]
    book = _moved([_box("Pages", "Cloth", (0.34, 0.13, 0.46), (0, 0, 0), WHITE), [_box(f"Cover{s}", "Cloth", (0.4, 0.035, 0.52), (0, 0.08 * s, 0), FORGE_DARK) for s in (-1, 1)], _box("Spine", "Cloth", (0.04, 0.18, 0.52), (-0.19, 0, 0), FORGE_DARK), _rod("BookCord", (0, -0.02, 0.24), (0, 0.06, 0.52), 0.02, HIDE_RIM, "Cloth", 5)], (0.84, -0.62, -0.42), (0, -6, 38))
    back = S.skin("BackPiece", "Cloth", lambda u, v: (0.8 * np.sin(1.9 * (v - 0.5)), 0.3 + 0.36 * np.cos(1.9 * (v - 0.5)), 0.72 - 0.62 * u), (0, 0.5, 1), np.linspace(0, 1, 7), 0.04, None, [TILE_DARK, ROOF], lambda u, v: (u < 0.12).astype(int), fine=(90, 200))  # the skirt is cut high behind
    return _on("LowerTorso", [_waist(TILE), skirt, back, _sash(ROOF, hips=WAISTBAND), strap, weights, book])


def as_fitter_cap():
    """A browband of hide with three chips of ore on it: what the city buys, sells and forges."""
    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        return _head(az, 53 + 13 * u + 18 * behind, 0.13 + 0.035 * np.sin(np.pi * np.clip(u, 0, 1)) + 0.05 * behind)
    stitch = lambda u, v: (np.abs(np.abs(u - 0.5) - 0.38) < 0.045) & ((v * 60) % 1 < 0.6)
    band = S.skin("Band", "Cloth", surf, (0, 0.5, 1), np.linspace(0, 1, 23), 0.045, lambda u, v: 0.008 * stitch(u, v), [HIDE, HIDE_RIM, FORGE_PALE], lambda u, v: np.where(stitch(u, v), 2, np.where(np.abs(u - 0.5) > 0.46, 1, 0)), fine=(70, 560))
    chips = []
    for k, (az, family) in enumerate(((-17, ROCK_IRON), (0, SUN_BRASS), (17, RED_COPPER))):
        x, y, z = _head(az, 59.5, 0.2)
        chips.append(S.turned(f"Chip{k}", "Bone", [(0, 0.07), (0.07, 0.05), (0.105, -0.02), (0.1, -0.05)], 6, at=(x, y, z), rot=(62, 0, az), fine_family=family))
    return _on("Head", [band, chips])


def as_fitter():
    """A bib of thick hide on crossed straps, a measuring ribbon round the neck with its ends hanging."""
    hem = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 1.4, np.minimum(v, 1 - v) * 1.5) < 0.05
    burn = lambda u, v: S.noise(v * 11, u * 9, 1.2, 8) > 0.9
    bib = S.skin("Bib", "Cloth", lambda u, v: ((v - 0.5) * (1.34 + 0.24 * u), -0.575 + 0 * u, 0.36 - 1.28 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.045, lambda u, v: 0.012 * hem(u, v), [HIDE, HIDE_RIM, "Cloth#8A5E38~s0.8"], lambda u, v: np.where(hem(u, v), 1, np.where(burn(u, v), 2, 0)), fine=(200, 200))
    straps = [S.bar(f"Strap{s}", "Leather", [(0.58 * s, -0.61, 0.3), (0.6 * s, -0.5, 0.86), (0.58 * s, 0, 0.88), (0.5 * s, 0.5, 0.86), (0.4 * s, 0.57, 0.66), (-0.62 * s, 0.575, -0.72)], [(0.075, 0.018)] * 6, side=(1, 0, 0), fine_family=HIDE_RIM, follow=True) for s in (-1, 1)]
    marks = lambda u, v: ((u * 14) % 1 < 0.16) & ((v > 0.45) | ((u * 14) % 2 < 0.2))
    def end(name, x, low, lean):
        surf = lambda u, v: (x + lean * u + (v - 0.5) * 0.17, np.interp(u, (0, 0.18, 0.4, 1), (-0.46, -0.62, -0.66, -0.67)), np.interp(u, (0, 0.18, 1), (0.92, 0.7, low)))
        return S.skin(name, "Cloth", surf, (0, 0.18, 0.4, 1), (0, 0.5, 1), 0.022, None, [WASHED, FORGE_DARK, RED_COPPER], lambda u, v: np.where(u > 0.955, 2, marks(u, v).astype(int)), fine=(300, 40))
    behind = S.bar("Ribbon", "Cloth", [(-0.46, -0.46, 0.92), (-0.64, 0.05, 0.97), (-0.4, 0.55, 0.96), (0.4, 0.55, 0.96), (0.64, 0.05, 0.97), (0.46, -0.46, 0.92)], [(0.085, 0.014)] * 6, side=(0, 0, 1), fine_family=WASHED, smooth=2)
    return _on("UpperTorso", [bib, straps, end("End0", -0.46, -0.52, -0.05), end("End1", 0.46, -0.26, 0.04), behind])


def as_fitter_apron():
    """The apron's skirt, split for a wide stand; sample plates on a ring, a pair of calipers, a pouch of rivets."""
    slit = lambda u, v: (np.abs(v - 0.5) < 0.008) & (u > 0.3)
    edge = lambda u, v: np.minimum((1 - u) * 1.6, (0.5 - np.abs(v - 0.5)) * 1.9)
    burn = lambda u, v: S.noise(v * 13, u * 9, 1.2, 21) > 0.9
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.7, lambda u: 0.93 + 0.08 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: 0.012 * (edge(u, v) < 0.05) - 0.014 * slit(u, v), [HIDE, HIDE_RIM, "Cloth#8A5E38~s0.8"], lambda u, v: np.where((edge(u, v) < 0.05) | slit(u, v), 1, np.where(burn(u, v), 2, 0)), fine=(260, 240))
    ring = S.loop("SampleRing", "Bone", lambda u: (-0.62 + 0.13 * np.sin(2 * np.pi * u), -0.78 + 0 * u, -0.04 + 0.13 * np.cos(2 * np.pi * u)), (0.026, 0.026), 12, 5, families=[ROCK_IRON])
    plates = [_box(f"Sample{k}", "Bone", (0.19, 0.05, 0.42), (-0.62 + 0.36 * np.sin(np.radians(a)), -0.8 - 0.035 * (k % 2), -0.1 - 0.34 * np.cos(np.radians(a))), family, (0, -a, 0)) for k, (a, family) in enumerate(((-34, ROCK_IRON), (-11, RED_COPPER), (12, SUN_BRASS), (35, "Bone#A9B2BA~r0.5~h0.1")))]
    legs = [S.bar(f"Caliper{s}", "Bone", [(0.56, -0.77, 0.2), (0.56 + 0.17 * s, -0.79, 0.0), (0.56 + 0.2 * s, -0.8, -0.26), (0.56 + 0.05 * s, -0.8, -0.52)], [(0.04, 0.02), (0.045, 0.02), (0.04, 0.02), (0.012, 0.014)], side=(0, 1, 0), segs=4, fine_family="Bone#A9B2BA~r0.5~h0.1", smooth=2) for s in (-1, 1)]
    joint = S.turned("Joint", "Bone", [(0, 0.05), (0.075, 0.04), (0.08, -0.03)], 9, at=(0.56, -0.79, 0.2), rot=(90, 0, 0), fine_family=RED_COPPER)
    return _on("LowerTorso", [_waist(FORGE), apron, _belt("Belt", 0.12, "Leather#6E4632~s3~h0.6", "Leather#3E2A20~s4~h0.5", 0.13, 0.68), _buckle(0, 0.12, y=-0.725), ring, plates, legs, joint, _pouch("Rivets", (1.08, -0.2, -0.22), 0.24, 0.3, "Leather#8E5A38~s3~h0.6")])


def as_lift_hat():
    """A cap like one of the lift's great spools: a rim above, a rim below, cable wound between them; a wooden ticket tucked in."""
    def surf(u, v):
        a = 2 * np.pi * v
        at = (0, 0.3, 0.36, 0.42, 0.48, 0.76, 0.82, 0.92, 1)
        r = np.interp(u, at, (0.01, 0.78, 0.84, 0.82, 0.7, 0.72, 0.86, 0.88, 0.78))
        z = np.interp(u, at, (0.95, 0.95, 0.9, 0.82, 0.78, 0.4, 0.36, 0.27, 0.23)) - 0.08 * r * np.cos(a)
        return r * np.sin(a), r * np.cos(a), z
    wood = lambda u, v: (np.abs((v * 12) % 1 - 0.5) > 0.47) & (u < 0.36)
    cap = S.skin("Cap", "Cloth", surf, (0, 0.3, 0.36, 0.42, 0.48, 0.76, 0.82, 0.92, 1), np.linspace(0, 1, 23), 0.045, None, [ROOF, ROOF_DARK, RED_COPPER], lambda u, v: np.where(wood(u, v) | (np.abs(u - 0.1) < 0.012), 1, np.where((np.abs(u - 0.38) < 0.03) | (np.abs(u - 0.88) < 0.045), 2, 0)), fine=(220, 420))
    lift = lambda u: -0.08 * 0.76 * np.cos(2 * np.pi * u)
    cable = [S.loop(f"Cable{k}", "Cloth", lambda u, k=k: (0.765 * np.sin(2 * np.pi * u), 0.765 * np.cos(2 * np.pi * u), 0.44 + 0.105 * k + lift(u)), (0.052, 0.05), 20, 5, side=(0, 0, 1), relief=lambda u, v: 0.012 * np.sin(2 * np.pi * (2 * v + 30 * u)), families=[TWINE, TARRED], region=lambda u, v: (np.sin(2 * np.pi * (2 * v + 30 * u)) < -0.7).astype(int)) for k in range(4)]
    a = np.radians(34)
    ticket = _box("Ticket", "Timber", (0.22, 0.035, 0.42), (0.85 * np.sin(a), -0.85 * np.cos(a), 0.74), HEARTWOOD, (-4, 9, 34))
    return _on("Head", [cap, cable, ticket])


def as_lift():
    """A close green jacket front with two rows of copper buttons, a strap for the ticket box, a whistle."""
    seam = lambda u, v: (np.abs(v - 0.5) < 0.004) | (u > 0.955) | (u < 0.045)
    rail = lambda u, v: np.abs(np.abs(v - 0.5) - 0.1) < 0.006
    vest = _vest([ROOF, ROOF_DARK, ROOF_PALE], relief=lambda u, v: 0.008 * seam(u, v) + 0.008 * rail(u, v), region=lambda u, v: np.where(seam(u, v), 1, np.where(rail(u, v), 2, 0)))
    buttons = [S.turned(f"Button{s}{k}", "Bone", [(0, 0.05), (0.05, 0.045), (0.075, 0.0), (0.07, -0.02)], 8, at=(0.25 * s, -0.575, 0.3 - 0.3 * k), rot=(90, 0, 0), fine_family=RED_COPPER) for s in (-1, 1) for k in range(4)]
    return _on("UpperTorso", [vest, buttons, _strap("BoxStrap", 0.64, -0.78, -0.62, HIDE_RIM, 0.065, 0.045)])


def as_lift_belt():
    """The ticket box with its slot, the greased gloves of the cable room through the belt, a small lead weight on a cord."""
    box = _moved([_box("Box", "Timber", (0.66, 0.34, 0.6), (0, 0, 0), "Cloth#A8703C~s0.8"), _box("Lid", "Timber", (0.72, 0.4, 0.1), (0, 0, 0.32), "Cloth#7E4E2A~s0.8"), _box("Slot", "Bone", (0.36, 0.06, 0.02), (0, -0.02, 0.376), "Bone#2A1C14~r1.6~h0"),
                  [_box(f"Corner{sx}{sz}", "Bone", (0.12, 0.36, 0.12), (0.28 * sx, -0.01, 0.0 + 0.26 * sz - 0.03), RED_COPPER) for sx in (-1, 1) for sz in (-1, 1)], _linked((0, -0.2, 0.0), 0.1, 0.026)], (-0.72, -0.84, -0.36), (0, 0, 10))
    glove = [S.bar(f"Glove{k}", "Cloth", [(0.52 + 0.17 * k, -0.68, 0.2), (0.55 + 0.17 * k, -0.77 - 0.04 * k, -0.06), (0.56 + 0.2 * k, -0.8 - 0.04 * k, -0.46)], [(0.1, 0.05), (0.13, 0.05), (0.11, 0.035)], side=(1, 0, 0), square=3, fine_family=("Cloth#C9A468~s0.8", "Cloth#B58E52~s0.8")[k], smooth=1) for k in range(2)]
    thumb = [S.bar(f"Thumb{k}", "Cloth", [(0.66 + 0.18 * k, -0.79 - 0.04 * k, -0.1), (0.76 + 0.17 * k, -0.8 - 0.04 * k, -0.28)], [(0.045, 0.035), (0.03, 0.025)], side=(1, 0, 0), square=3, fine_family=("Cloth#C9A468~s0.8", "Cloth#B58E52~s0.8")[k]) for k in range(2)]
    return _on("LowerTorso", [_waist(ROOF), _belt("Belt", 0.1, "Leather#5E4030~s3~h0.6", "Leather#36261C~s4~h0.5", 0.12, 0.62), _buckle(0.06, 0.1, y=-0.665), box, glove, thumb])


def as_washer():
    """A bib of waxed cloth, wet to the chest, and a neckerchief to wipe the face with."""
    hem = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 1.4, np.minimum(v, 1 - v) * 1.6) < 0.04
    wet = lambda u, v: u > 0.7 + 0.08 * np.sin(v * 15) + 0.03 * np.sin(v * 41)
    bib = S.skin("Bib", "Cloth", lambda u, v: ((v - 0.5) * 1.6, -0.575 + 0 * u, 0.4 - 1.32 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.04, lambda u, v: 0.01 * hem(u, v), ["Cloth#6FA3AE~s0.7", "Cloth#3E6A78~s0.7", "Cloth#51848F~s0.6"], lambda u, v: np.where(hem(u, v), 1, np.where(wet(u, v), 2, 0)), fine=(220, 220))
    straps = [S.bar(f"Strap{s}", "Cloth", [(0.62 * s, -0.6, 0.36), (0.62 * s, -0.5, 0.86), (0.6 * s, 0, 0.88), (0.5 * s, 0.5, 0.86), (0.4 * s, 0.57, 0.66), (-0.6 * s, 0.575, -0.72)], [(0.07, 0.016)] * 6, side=(1, 0, 0), fine_family="Cloth#3E6A78~s0.7", follow=True) for s in (-1, 1)]
    return _on("UpperTorso", [bib, straps])


def as_washer_apron():
    """The rest of the waxed apron, a tide mark on it; a ball of soap on a rope, a rag, a scoop for coins that came loose."""
    edge = lambda u, v: np.minimum((1 - u) * 1.8, (0.5 - np.abs(v - 0.5)) * 1.9)
    tide = lambda u, v: u - 0.58 - 0.05 * np.sin(v * 13) - 0.025 * np.sin(v * 37)
    apron = S.skin("Apron", "Cloth", _drop(0.12, 2.0, lambda u: 0.95 + 0.08 * u, folds=0.03), (0, 0.35, 1), np.linspace(0, 1, 9), 0.045, lambda u, v: 0.01 * (edge(u, v) < 0.05), ["Cloth#6FA3AE~s0.7", "Cloth#3E6A78~s0.7", "Cloth#51848F~s0.6", "Cloth#A9CBD0~s0.8"], lambda u, v: np.where(edge(u, v) < 0.05, 1, np.where(np.abs(tide(u, v)) < 0.012, 3, np.where(tide(u, v) > 0, 2, 0))), fine=(300, 260))
    soap = [_rod("SoapRope", (0.62, -0.72, 0.12), (0.66, -0.84, -0.42), 0.028, TWINE, "Cloth", 5), S.turned("Soap", "Bone", [(0, 0.17), (0.12, 0.13), (0.17, 0.0), (0.12, -0.13), (0, -0.17)], 10, at=(0.665, -0.88, -0.56), fine_family="Bone#E8D9A0~r0.7~h0.2")]
    scoop = _moved([S.skin("Scoop", "Bone", lambda u, v: ((0.16 + 0.04 * u) * np.sin(np.pi * (v - 0.5)), 0.12 - 0.17 * np.cos(np.pi * (v - 0.5)), -0.42 * u), (0, 1), np.linspace(0, 1, 7), 0.03, None, [RED_COPPER], None, fine=(60, 80)), _rod("ScoopGrip", (0, 0.03, -0.02), (0, 0.03, 0.34), 0.045, "Cloth#8E5E34~s0.8"), _box("ScoopBack", "Bone", (0.32, 0.18, 0.03), (0, 0.04, 0.0), RED_COPPER)], (-0.62, -0.86, -0.06), (0, 8, 0))
    rag = S.bar("Rag", "Cloth", [(0.96, -0.36, 0.14), (1.05, -0.42, -0.2), (1.08, -0.42, -0.66)], [(0.09, 0.04), (0.17, 0.05), (0.2, 0.03)], side=(0.3, 0.95, 0), square=3, fine_family=WASHED)
    return _on("LowerTorso", [_waist(WASHED), apron, _sash("Cloth#3E6A78~s0.7", 0.12, 0.08), soap, scoop, rag])


def as_bell_cap():
    """A padded cap with fleece flaps down over the ears: it is a loud office."""
    def limit(az):
        side = np.exp(-((np.abs(az) - 88) / 26) ** 2)
        return 50 + 26 * np.clip((np.abs(az) - 40) / 60, 0, 1) + 38 * side

    def surf(u, v):
        az = (v - 0.5) * 360
        return _head(az, np.maximum(u, 0) * limit(az), 0.14 + 0.05 * np.sin(np.pi * np.clip(u, 0, 1)) + 0.05 * (u > 0.8))
    curl = lambda u, v: np.sin(v * 90 + 2.4 * np.sin(u * 37)) * np.sin(u * 50 + 2.0 * np.sin(v * 60))
    seam = lambda u, v: np.abs((v * 8 + 0.5) % 1 - 0.5) < 0.02
    fleece = lambda u, v: u > np.where(np.abs(np.abs((v - 0.5) * 360) - 88) < 34, 0.6, 0.84)
    cap = S.skin("Cap", "Cloth", surf, (0, 0.2, 0.4, 0.6, 0.76, 0.86, 1), np.linspace(0, 1, 29), 0.05, lambda u, v: np.where(fleece(u, v), 0.03 + 0.02 * curl(u, v), -0.014 * seam(u, v)), [FORGE, FORGE_DARK, FLEECE, FLEECE_DARK], lambda u, v: np.where(fleece(u, v), np.where(curl(u, v) < -0.5, 3, 2), seam(u, v).astype(int)), fine=(260, 640))
    return _on("Head", [cap, S.turned("Button", "Cloth", [(0, 0.05), (0.08, 0.04), (0.1, 0)], 9, at=(0, 0, 0.83), fine_family=FORGE_DARK)])


def _way_sun(x, y, r: float):
    """The Viatics' road running up to a small round sun."""
    sun = np.hypot(x, y - 0.42 * r) < 0.3 * r
    turn = np.degrees(np.arctan2(y - 0.42 * r, x))
    far = np.hypot(x, y - 0.42 * r)
    rays = (far > 0.38 * r) & (far < 0.6 * r) & (np.abs((turn / 30 + 0.5) % 1 - 0.5) < 0.17)
    road = (y < 0.02 * r) & (y > -r) & (np.abs(np.abs(x) - (0.16 - 0.2 * y / r) * r) < 0.055 * r)
    coin = (y < -0.1 * r) & (y > -r) & (np.abs(x) < 0.05 * r) & (((-y / r) * 5) % 1 < 0.55)
    return sun | (rays & (y > 0.1 * r)) | road | coin


def as_bell():
    """The long undyed apron of those who serve a chapel of the road, its sun and road worked in thread."""
    mark = lambda u, v: _way_sun((v - 0.5) * 1.3, 0.34 - (1.56 * u - 0.76), 0.44)
    edge = lambda u, v: np.minimum(np.minimum(v, 1 - v) * 1.3, 9) < 0.07
    cloths = [S.skin(f"Panel{side}", "Cloth", lambda u, v, side=side: ((v - 0.5) * 1.3 * (1 if side < 0 else -1), side * (0.585 + 0.03 * u), 0.76 - 1.56 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.035, lambda u, v: 0.01 * (mark(u, v) | edge(u, v)), [WASHED, FORGE, SUN_GOLD], lambda u, v: np.where(edge(u, v), 1, np.where(mark(u, v), 2, 0)), fine=(380, 340)) for side in (-1, 1)]
    over = [S.bar(f"Shoulder{x}", "Cloth", [(x, -0.6, 0.7), (x, -0.5, 0.85), (x, 0, 0.87), (x, 0.5, 0.85), (x, 0.6, 0.7)], [(0.18, 0.02)] * 5, side=(1, 0, 0), fine_family=WASHED, follow=True) for x in (-0.46, 0.46)]
    return _on("UpperTorso", [cloths, over])


def as_bell_belt():
    """The panels go on to the shins; a belt of bell rope, its tufted end, and one wooden peg for each priest on the road north."""
    def panel(side):
        surf = lambda u, v: ((v - 0.5) * (1.3 + 0.1 * u) * (1 if side < 0 else -1), side * (0.66 + 0.1 * u), 0.12 - 2.0 * u)
        edge = lambda u, v: np.minimum(np.minimum(v, 1 - v) * 1.3, (1 - u) * 2.0) < 0.075
        return S.skin(f"Panel{side}", "Cloth", surf, (0, 0.3, 0.65, 1), np.linspace(0, 1, 5), 0.035, lambda u, v: 0.01 * edge(u, v), [WASHED, FORGE], lambda u, v: edge(u, v).astype(int), fine=(320, 220))
    twist = lambda u, v: 0.02 * np.sin(2 * np.pi * (2 * v + 40 * u))
    rope = [S.loop(f"Rope{k}", "Cloth", lambda u, k=k: (*_hug(u, 1.07, 0.74, 0.7), 0.16 - 0.13 * k + 0 * u), (0.065, 0.06), 24, 6, side=(0, 0, 1), relief=twist, families=[TWINE, TARRED], region=lambda u, v: (np.sin(2 * np.pi * (2 * v + 40 * u)) < -0.8).astype(int)) for k in range(2)]
    tail = [S.bar("RopeEnd", "Cloth", [(0.52, -0.8, 0.08), (0.56, -0.86, -0.3), (0.55, -0.88, -0.72)], [(0.06, 0.06)] * 3, side=(1, 0, 0), segs=6, square=2, fine_family=TWINE, smooth=2),
            S.turned("Tuft", "Cloth", [(0, 0.22), (0.08, 0.2), (0.1, 0.1), (0.13, -0.05), (0.14, -0.24), (0, -0.26)], 9, at=(0.55, -0.88, -0.92), fine_family=FORGE)]
    cord = _rod("PegCord", (-0.86, -0.8, -0.02), (-0.2, -0.82, -0.02), 0.022, HIDE_RIM, "Cloth", 5)
    pegs = [_box(f"Peg{k}", "Timber", (0.085, 0.06, 0.3 + 0.05 * ((k * 3) % 4)), (-0.8 + 0.115 * k, -0.85 - 0.015 * (k % 2), -0.2 - 0.02 * ((k * 3) % 4)), (HEARTWOOD, "Cloth#C99A58~s0.8", "Cloth#D8B074~s0.8")[k % 3], (0, (-5, 4, -2, 6, 0)[k % 5], 0)) for k in range(5)]
    return _on("LowerTorso", [_waist("Cloth#8A6248~s1.4"), panel(-1), panel(1), rope, tail, cord, pegs])


BOLTS = ("Cloth#A8384A~s1.4", "Cloth#D9A441~s1.5", "Cloth#3E6E9A~s1.4", "Cloth#7A4A86~s1.4", "Cloth#5E8A4E~s1.5", "Cloth#D9764A~s1.5", "Cloth#E6D8B4~s1.5")  # one for each loom street


def as_cloth_hat():
    """A soft plum hat, its tip fallen to one side, four ribbons off the stall wound round it."""
    def surf(u, v):
        a = 2 * np.pi * v
        at = (0, 0.12, 0.3, 0.5, 0.72, 0.8, 1)
        r = np.interp(u, at, (0.01, 0.2, 0.42, 0.62, 0.74, 0.78, 1.08))
        z = np.interp(u, at, (1.1, 1.2, 1.12, 0.84, 0.44, 0.35, 0.33)) + 0.05 * np.cos(2 * a + 0.4) * (u > 0.8)
        x = np.interp(u, at, (0.66, 0.5, 0.2, 0.04, 0, 0, 0))
        return r * np.sin(a) + x, r * np.cos(a) + 0.3 * x, z - 0.1 * r * np.cos(a)
    band = lambda u: np.floor((u - 0.5) / 0.062)
    wound = lambda u: (u > 0.5) & (u < 0.748)
    hat = S.skin("Hat", "Cloth", surf, (0, 0.12, 0.3, 0.5, 0.72, 0.8, 1), np.linspace(0, 1, 23), 0.045, lambda u, v: 0.026 * wound(u) * np.abs(np.sin(np.pi * (u - 0.5) / 0.062)), ["Cloth#5A3E62~s1.3", BOLTS[1], BOLTS[2], BOLTS[5], BOLTS[6], "Cloth#3E2A46~s1.3"], lambda u, v: np.where(wound(u), 1 + np.clip(band(u).astype(int), 0, 3), np.where(u > 0.955, 5, 0)), fine=(320, 460))
    return _on("Head", hat)


def as_cloth():
    """A sash of samples from the shoulder to the hip: small squares of cloth, each with a cut edge."""
    samples = []
    for k in range(9):
        t = k / 8
        x, z = 0.62 - 1.24 * t, 0.62 - 1.24 * t
        family = BOLTS[(k * 3) % 7]
        plain = lambda u, v: np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) < 0.07
        weave = (lambda u, v: (v * 6) % 1 < 0.3, lambda u, v: ((u * 5) % 1 < 0.25) | ((v * 5) % 1 < 0.25), lambda u, v: np.hypot((u * 4) % 1 - 0.5, (v * 4) % 1 - 0.5) < 0.2)[k % 3]
        def surf(u, v, x=x, z=z, k=k):
            a, b, c = (v - 0.5) * 0.44, (0.32 - u) * 0.48, np.radians(-34 + 5 * (k % 2))
            return x + a * np.cos(c) - b * np.sin(c), -0.585 - 0.012 * k - 0.05 * u, z + a * np.sin(c) + b * np.cos(c)
        samples.append(S.skin(f"Sample{k}", "Cloth", surf, (0, 0.5, 1), (0, 0.5, 1), 0.022, None, [family, "Cloth#F2E8D0~s1.5", BOLTS[(k * 3 + 2) % 7]], lambda u, v, p=plain, w=weave: np.where(p(u, v), 1, np.where(w(u, v), 2, 0)), fine=(80, 80)))
    return _on("UpperTorso", [_strap("SampleStrap", 0.66, -0.74, -0.72, "Cloth#3C3450~s1.3", 0.09, 0.005), samples])


def as_cloth_belt():
    """A wrap of three cloths, the longest below; shears in a sheath, a pincushion like a small apple."""
    def wrap(name, low, wide, family, trim, deep, start, stop, lean=0.18):
        """Round the hips from one side to the other, open where the layers end."""
        def surf(u, v):
            a = 2 * np.pi * (start + (stop - start) * v)
            u = np.maximum(u, 0)
            open_ = u ** 0.75
            x, y = (1.05 + (wide - 1.05) * open_) * _round(np.sin(a), 0.24 + 0.16 * u), (0.6 + deep + (wide * 0.8 - 0.6) * open_) * _round(np.cos(a), 0.24 + 0.16 * u)
            wave = 1 + 0.03 * u * np.cos(16 * np.pi * v)
            return -x * wave, -y * wave, 0.14 - low * u * (1 - lean * v)
        line = lambda u, v: (np.abs(u - 0.9) < 0.022) | (u > 0.975) | ((stop - start < 1) & (np.minimum(v, 1 - v) < 0.012))
        return S.skin(name, "Cloth", surf, (0, 0.12, 0.45, 1), np.linspace(0, 1, 23), 0.03, lambda u, v: 0.008 * line(u, v), [family, trim], lambda u, v: line(u, v).astype(int), fine=(200, 640))
    layers = [wrap("Wrap0", 2.0, 1.2, "Cloth#7A4A86~s1.4", "Cloth#D9A441~s1.5", 0.0, -0.5, 0.5, 0.0), wrap("Wrap1", 1.5, 1.2, "Cloth#D9764A~s1.5", "Cloth#F2E8D0~s1.5", 0.035, -0.62, 0.3), wrap("Wrap2", 0.95, 1.17, "Cloth#3E6E9A~s1.4", "Cloth#D9A441~s1.5", 0.07, -0.72, 0.12)]
    sheath = _moved([_box("Sheath", "Cloth", (0.24, 0.1, 0.62), (0, 0, -0.2), HIDE), _box("SheathRim", "Cloth", (0.28, 0.14, 0.09), (0, 0, 0.1), HIDE_RIM)] + [S.loop(f"Bow{s}", "Bone", lambda u, s=s: (0.1 * s + 0.09 * np.sin(2 * np.pi * u), 0 * u, 0.29 + 0.13 * np.cos(2 * np.pi * u)), (0.026, 0.026), 11, 5, families=[ROCK_IRON]) for s in (-1, 1)], (0.66, -0.84, -0.08), (0, -7, 0))
    apple = S.turned("Cushion", "Cloth", [(0, 0.12), (0.1, 0.13), (0.17, 0.04), (0.15, -0.08), (0, -0.12)], 10, at=(-0.58, -0.86, -0.14), fine_family=BOLTS[0])
    pins = [_rod(f"Pin{k}", (-0.58 + 0.07 * np.sin(a), -0.92, -0.08 + 0.05 * np.cos(a)), (-0.58 + 0.17 * np.sin(a), -1.06, -0.02 + 0.13 * np.cos(a)), 0.013, SILVER, "Bone", 4) for k, a in enumerate((-1.2, -0.2, 0.7, 1.7))]
    return _on("LowerTorso", [layers, _sash("Cloth#3C3450~s1.3", 0.14, 0.1, (1.1, 0.72, 0.7)), sheath, apple, pins])


def as_warden_hat():
    """A slate-grey cap in three low steps, like the terraces of the upper city; each step ends in one thin copper edge."""
    at = (0, 0.18, 0.2, 0.34, 0.37, 0.5, 0.52, 0.68, 0.71, 0.82, 0.84, 1)
    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, at, (0.01, 0.46, 0.485, 0.5, 0.52, 0.69, 0.715, 0.73, 0.75, 0.9, 0.925, 0.94))
        z = np.interp(u, at, (0.9, 0.9, 0.885, 0.71, 0.69, 0.685, 0.67, 0.47, 0.45, 0.435, 0.42, 0.2))
        return r * np.sin(a), r * np.cos(a), z - 0.05 * r * np.cos(a)
    tops = ((0.185, 0.34, 9), (0.505, 0.68, 13), (0.825, 0.99, 17))
    edge = lambda u: np.any([np.abs(u - low - 0.012) < 0.013 for low, _, _ in tops], axis=0)
    def joint(u, v):  # the blocks of each wall
        return np.any([(u > low + 0.025) & (u < high) & (np.abs((v * n) % 1 - 0.5) > 0.47) for low, high, n in tops], axis=0)
    cap = S.skin("Cap", "Iron", surf, at, np.linspace(0, 1, 27), 0.045, lambda u, v: 0.012 * edge(u) - 0.01 * joint(u, v), ["Bone#74808C~r0.8~s0.6~h0.2", "Bone#525C67~r0.8~s0.6~h0.2", RED_COPPER], lambda u, v: np.where(edge(u), 2, np.where(joint(u, v), 1, 0)), fine=(320, 520))
    return _on("Head", cap)


def _halves(u, v, marks, trim):
    return np.where(marks, 2, np.where(trim, 3, (v > 0.5).astype(int)))


def as_warden():
    """The tabard of the two thrones: slate on one side, forge red on the other, the rings across the seam."""
    def mark(u, v):
        x, y = (v - 0.5) * 1.4, 0.06 - (1.56 * u - 0.72)
        left, right = np.abs(np.hypot(x + 0.17, y) - 0.27) < 0.052, np.abs(np.hypot(x - 0.17, y) - 0.27) < 0.052
        return left | right
    edge = lambda u, v: np.minimum(np.minimum(v, 1 - v) * 1.4, (1 - u) * 1.56) < 0.07
    cloths = [S.skin(f"Tabard{side}", "Cloth", lambda u, v, side=side: ((v - 0.5) * 1.4 * (1 if side < 0 else -1), side * (0.585 + 0.03 * u), 0.76 - 1.56 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.035, lambda u, v: 0.014 * (mark(u, v) | edge(u, v)), [TILE, FORGE, FORGE_PALE, TILE_DARK], lambda u, v: _halves(u, v, mark(u, v), edge(u, v)), fine=(400, 360)) for side in (-1, 1)]
    over = [S.bar(f"Shoulder{x}", "Cloth", [(x, -0.6, 0.7), (x, -0.5, 0.85), (x, 0, 0.87), (x, 0.5, 0.85), (x, 0.6, 0.7)], [(0.2, 0.02)] * 5, side=(1, 0, 0), fine_family=TILE if x < 0 else FORGE, follow=True) for x in (-0.48, 0.48)]
    return _on("UpperTorso", [cloths, over])


def as_warden_belt():
    """The tabard goes on in two halves; a broad belt, the key to the gates of the square, a sandglass for the market's hours."""
    def half(s):
        surf = lambda u, v: (0.37 * s + (v - 0.5) * (0.68 + 0.08 * u), -0.68 - 0.06 * u, 0.1 - 1.25 * u)
        edge = lambda u, v: np.minimum(np.minimum(v, 1 - v) * 0.68, (1 - u) * 1.25) < 0.065
        return S.skin(f"Half{s}", "Cloth", surf, (0, 0.4, 1), (0, 0.5, 1), 0.035, lambda u, v: 0.01 * edge(u, v), [TILE if s < 0 else FORGE, TILE_DARK], lambda u, v: edge(u, v).astype(int), fine=(200, 120))
    key = _moved([S.loop("Bow", "Bone", lambda u: (0.15 * np.sin(2 * np.pi * u), 0 * u, 0.15 * np.cos(2 * np.pi * u)), (0.036, 0.036), 13, 6, families=[ROCK_IRON]), _rod("Shaft", (0, 0, -0.14), (0, 0, -0.86), 0.045, ROCK_IRON, "Bone", 7), _box("Bit", "Bone", (0.26, 0.05, 0.2), (0.14, 0, -0.72), ROCK_IRON), _box("Bit2", "Bone", (0.18, 0.05, 0.07), (0.1, 0, -0.52), ROCK_IRON), _box("KeyLoop", "Cloth", (0.09, 0.07, 0.3), (0, 0.0, 0.26), HIDE_RIM)], (-0.72, -0.88, -0.1), (0, 5, 0))
    glass = _moved([S.turned("Sand", "Bone", [(0, 0.17), (0.09, 0.16), (0.1, 0.09), (0.025, 0.0), (0.1, -0.09), (0.09, -0.16), (0, -0.17)], 9, fine_family="Bone#EAD9A8~r0.5~h0.1"), [_box(f"End{s}", "Bone", (0.28, 0.24, 0.05), (0, 0, 0.19 * s), RED_COPPER) for s in (-1, 1)], [_rod(f"Post{k}", (0.11 * np.sin(a), 0.09 * np.cos(a), -0.18), (0.11 * np.sin(a), 0.09 * np.cos(a), 0.18), 0.018, RED_COPPER, "Bone", 5) for k, a in enumerate((0.8, 2.4, 3.9, 5.5))], _rod("GlassCord", (0, 0.02, 0.2), (0, 0.06, 0.44), 0.024, HIDE_RIM, "Cloth", 5)], (0.68, -0.86, -0.3))
    return _on("LowerTorso", [_waist(TILE), half(-1), half(1), _belt("Belt", 0.12, "Leather#5E4030~s3~h0.6", "Leather#3A2820~s4~h0.5", 0.16, 0.7), _buckle(0, 0.12, y=-0.745), key, glass])


# What they hold. None of it is a weapon
ARM, DROP, PIVOT = 1.28, 0.95, -0.62  # the balance: half its beam, from a beam's end down to its pan, from the fist down to the pivot


def scale_grip():
    """What the fist closes round: a wooden bar, two cords, the ring and the tongue's fork. (0, 0, 0) in the fist."""
    cords = [_rod(f"Cord{s}", (0.6 * s, 0, 0), (0.05 * s, 0, PIVOT + 0.3), 0.03, HIDE_RIM, "Cloth", 6) for s in (-1, 1)]
    ring = S.loop("Ring", "Bone", lambda u: (0.11 * np.sin(2 * np.pi * u), 0 * u, PIVOT + 0.2 + 0.11 * np.cos(2 * np.pi * u)), (0.032, 0.032), 12, 5, families=[SUN_BRASS])
    return _prop([_rod("Bar", (-0.7, 0, 0), (0.7, 0, 0), 0.075, HEARTWOOD, "Timber", 8), cords, ring, _rod("Fork", (0, 0, PIVOT + 0.15), (0, 0, PIVOT - 0.04), 0.045, SUN_BRASS, "Bone", 6)])


def scale_beam():
    """The beam, thick in its middle, and the iron tongue that shows when it is level. (0, 0, 0) on the pivot."""
    beam = S.bar("Beam", "Bone", [(-ARM, 0, 0), (-0.6, 0, 0.05), (0, 0, 0.07), (0.6, 0, 0.05), (ARM, 0, 0)], [(0.035, 0.03), (0.055, 0.04), (0.1, 0.055), (0.055, 0.04), (0.035, 0.03)], side=(0, 1, 0), fine_family=SUN_BRASS, smooth=2)
    return _prop([beam, [S.stud((s * ARM, 0, 0), 0.07, SUN_BRASS, 0) for s in (-1, 1)], S.bar("Tongue", "Bone", [(0, -0.07, 0.04), (0, -0.07, -0.42)], [(0.04, 0.016), (0.01, 0.01)], segs=4, fine_family=ROCK_IRON)])


def _pan(load):
    chains = [_rod(f"Chain{k}", (0, 0, 0), (0.52 * np.sin(a), 0.52 * np.cos(a), -DROP + 0.05), 0.02, SUN_BRASS, "Bone", 5) for k, a in enumerate((0.3, 2.4, 4.5))]
    dish = S.turned("Pan", "Bone", [(0, -0.05), (0.32, -0.02), (0.55, 0.09), (0.58, 0.06), (0.34, -0.09), (0, -0.12)], 16, at=(0, 0, -DROP), fine_family=SUN_BRASS)
    return _prop([chains, dish, load])


def _weight(name, x, y, r):
    """One of the weights at her belt, standing."""
    return [S.turned(name, "Bone", [(0, 1.55 * r), (0.35 * r, 1.5 * r), (0.4 * r, 1.15 * r), (0.95 * r, 0.9 * r), (r, 0.5 * r), (1.02 * r, 0), (0, -0.02)], 11, at=(x, y, -DROP - 0.03), fine_family=ROCK_IRON),
            S.loop(name + "Eye", "Bone", lambda u: (x + 0.4 * r * np.sin(2 * np.pi * u), y, -DROP + 1.75 * r + 0.4 * r * np.cos(2 * np.pi * u)), (0.03, 0.03), 10, 5, families=[ROCK_IRON])]


def scale_pan_weights():
    """The pan with the weight already on it; (0, 0, 0) where it hangs from the beam."""
    return _pan(_weight("Load", -0.16, 0.05, 0.22))


def scale_pan_ore():
    """The pan with the haulier's copper ore; (0, 0, 0) where it hangs from the beam."""
    return _pan([_box(f"Ore{k}", "Bone", (0.3, 0.27, 0.24), (0.2 * np.sin(a), 0.2 * np.cos(a), -DROP + 0.06 + 0.17 * (k == 3)), RED_COPPER if k % 2 else ROCK_IRON, (20 * k, 15, 40 * k)) for k, a in enumerate((0.4, 2.6, 4.6, 0.0))])


def scale_weight():
    """The small weight she adds; (0, 0, 0) where the pan hangs, so that it stands beside the other."""
    return _prop(_weight("Small", 0.2, -0.08, 0.16))


def hand_scales():
    """The whole balance, the ore a little heavier. (0, 0, 0) in the fist."""
    a = np.radians(7)
    end = lambda s: (s * ARM * np.cos(a), 0, PIVOT + s * ARM * np.sin(a))
    return [scale_grip(), _moved(scale_beam(), (0, 0, PIVOT), (0, -np.degrees(a), 0)), _moved(scale_pan_weights(), end(1)), _moved(scale_pan_ore(), end(-1))]


def shoulder_plate():
    """A new shoulder for an Aesir: a broad steel cap with a raised neck guard, three plates stepping down the arm, a hide strap. (0, 0, 0) between the hands."""
    steel, edge = "Bone#B4BCC4~r0.45~h0.1", "Bone#868F99~r0.5~h0.1"
    turn = 1.16 * np.pi

    def shell(name, r, families, paint):
        def cap(u, v):
            a, p = turn * (v - 0.5), np.clip(u / 0.7, 0, 1) * np.pi / 2
            q = r * np.sin(p) * (1 + 0.06 * np.exp(-(a / 0.2) ** 2))
            return 1.12 * q * np.sin(a), 0.25 - q * np.cos(a), 0.16 + 0.5 * np.maximum(np.cos(p), 0) * r / 0.72 - 0.16 * np.clip((u - 0.7) / 0.3, 0, 1)
        rim = lambda u, v: (u > 0.86) | (np.minimum(v, 1 - v) < 0.03)
        return S.skin(name, "Iron", cap, (0, 0.13, 0.26, 0.38, 0.5, 0.6, 0.7, 0.85, 1), np.linspace(0, 1, 19), 0.045, (lambda u, v: 0.02 * rim(u, v)) if paint else None, families, (lambda u, v: rim(u, v).astype(int)) if paint else None, fine=(160, 320))
    parts = [shell("Cap", 0.72, [steel, RED_COPPER], True), shell("Lining", 0.672, [HIDE], False)]
    for k in range(3):  # each plate a little narrower than the one above, as an arm is
        r, top, low = 0.67 - 0.055 * k, 0.04 - 0.22 * k, -0.27 - 0.22 * k
        def band(u, v, r=r, top=top, low=low):
            a = turn * (v - 0.5)
            q = (r + 0.035 * u) * (1 + 0.06 * np.exp(-(a / 0.2) ** 2))
            return 1.12 * q * np.sin(a), 0.25 - q * np.cos(a), top + (low - top) * u - 0.07 * np.cos(a) * u
        rim = lambda u, v: u > 0.8
        parts.append(S.skin(f"Plate{k}", "Iron", band, (0, 0.5, 1), np.linspace(0, 1, 17), 0.045, lambda u, v, rim=rim: 0.016 * rim(u, v), [steel, edge], lambda u, v, rim=rim: rim(u, v).astype(int), fine=(120, 300)))
        parts += [S.turned(f"Rivet{k}{s}", "Bone", [(0, 0.05), (0.045, 0.035), (0.06, 0)], 7, at=(1.12 * (r + 0.03) * np.sin(s), 0.25 - (r + 0.03) * np.cos(s), low + 0.13), rot=(90, 0, np.degrees(s)), fine_family=RED_COPPER) for s in (-1.15, 1.15)]

    def guard(u, v):  # the upright plate that keeps a blow off the neck
        a = -1.25 + 1.15 * (v - 0.5)
        r = 0.6 + 0.12 * u
        return 1.12 * r * np.sin(a), 0.25 - r * np.cos(a), 0.2 + (0.62 * np.sin(np.pi * np.clip(v, 0, 1)) ** 0.45) * u
    parts.append(S.skin("Guard", "Iron", guard, (0, 0.5, 1), np.linspace(0, 1, 11), 0.05, lambda u, v: 0.016 * (u > 0.86), [steel, RED_COPPER], lambda u, v: (u > 0.86).astype(int), fine=(120, 200)))
    strap = [S.bar("Strap", "Cloth", [(0.5, -0.3, 0.3), (0.66, -0.42, 0.02), (0.63, -0.46, -0.45), (0.6, -0.4, -1.0)], [(0.1, 0.03)] * 4, side=(1, 0.4, 0), square=6, fine_family=HIDE), _box("Buckle", "Bone", (0.27, 0.07, 0.2), (0.63, -0.47, -0.4), BRASS if "BRASS" in globals() else RED_COPPER, (0, 0, 22))]
    return _prop([_moved(parts + strap, (0, 0, 0.12), (0, 0, -18))])


def ticket_board():
    """The lift's board: wooden tickets on hooks, one row for people, one for beasts, one for wagons. Held at its lower edge (0, 0, 0)."""
    frame = [_box("Board", "Timber", (1.24, 0.07, 1.36), (0, 0.02, 0.72), ROOF_DARK), _box("Top", "Timber", (1.36, 0.14, 0.12), (0, 0, 1.42), RED_COPPER), _box("Bottom", "Timber", (1.36, 0.14, 0.12), (0, 0, 0.02), RED_COPPER), [_box(f"Side{s}", "Timber", (0.12, 0.14, 1.5), (0.64 * s, 0, 0.72), RED_COPPER) for s in (-1, 1)]]
    rows = []
    ink = "Bone#40281A~r1.4~h0.1"
    for r in range(3):
        z = 1.2 - 0.43 * r
        rows += [_box(f"Ticket{r}{k}", "Timber", (0.2, 0.05, 0.3), (-0.2 + 0.24 * k, -0.055, z - 0.05), (HEARTWOOD, "Cloth#D8B074~s0.8", "Cloth#C99A58~s0.8")[(r + k) % 3], (0, (-3, 4, -2)[(r + k) % 3], 0)) for k in range(4) if (r, k) not in ((1, 3), (2, 1))]
        rows += [S.turned(f"Hook{r}{k}", "Bone", [(0, 0.07), (0.022, 0.06), (0.022, -0.02)], 6, at=(-0.2 + 0.24 * k, -0.05, z + 0.08), rot=(90, 0, 0), fine_family=ROCK_IRON) for k in range(4)]
        at = -0.46
        if r == 0:
            rows += [S.turned("Man", "Bone", [(0, 0.05), (0.05, 0.03), (0.05, -0.03), (0, -0.05)], 8, at=(at, -0.03, z + 0.06), fine_family=WASHED), _box("ManBody", "Bone", (0.12, 0.03, 0.17), (at, -0.03, z - 0.08), WASHED)]
        elif r == 1:
            rows += [_box("Ox", "Bone", (0.2, 0.03, 0.1), (at, -0.03, z), WASHED), _box("OxHead", "Bone", (0.07, 0.03, 0.08), (at - 0.12, -0.03, z + 0.04), WASHED), [_box(f"OxLeg{s}", "Bone", (0.03, 0.03, 0.1), (at + 0.07 * s, -0.03, z - 0.09), WASHED) for s in (-1, 1)]]
        else:
            rows += [_box("Wagon", "Bone", (0.24, 0.03, 0.08), (at, -0.03, z), WASHED), [S.turned(f"Wheel{s}", "Bone", [(0, 0.02), (0.05, 0.015), (0.05, -0.01)], 9, at=(at + 0.07 * s, -0.03, z - 0.08), rot=(90, 0, 0), fine_family=WASHED) for s in (-1, 1)]]
    return _prop([frame, rows])


def scrub_brush():
    """A long-handled scrubbing brush: (0, 0, 0) at the lower hand, the bristles at z = -2.9."""
    block = _moved([_box("Block", "Timber", (0.44, 1.35, 0.2), (0, 0, 0.12), "Cloth#A8703C~s0.8"), S.bar("Bristles", "Cloth", [(0, -0.64, -0.08), (0, 0.64, -0.08)], [(0.18, 0.13)] * 2, side=(1, 0, 0), square=6, fine_family="Cloth#E2CF9A~s2.4~h1")], (0, 0, -2.72), (0, 30, 0))  # it lies flat when the handle leans to the side
    return _prop([_rod("Handle", (0, 0, -2.6), (0, 0, 1.62), 0.075, "Cloth#C2915A~s0.8", segs=8), S.turned("Knob", "Timber", [(0, 0.1), (0.1, 0.06), (0.11, -0.04), (0, -0.1)], 8, at=(0, 0, 1.64), fine_family="Cloth#8E5E34~s0.8"), S.turned("Socket", "Bone", [(0.07, 0.2), (0.12, 0.16), (0.12, -0.1)], 8, at=(0, 0, -2.5), fine_family=RED_COPPER), block])


def suds_pail():
    """A tub of soap suds; (0, 0, 0) on the ground."""
    tub = S.turned("Tub", "Timber", [(0, 0.06), (0.56, 0.06), (0.58, 0.0), (0.62, 0.04), (0.72, 0.98), (0.66, 0.98), (0.6, 0.6)], 16, fine_family="Cloth#B98A52~s0.8")
    hoops = [S.loop(f"Hoop{k}", "Bone", lambda u, r=r, z=z: (r * np.sin(2 * np.pi * u), r * np.cos(2 * np.pi * u), z + 0 * u), (0.05, 0.02), 20, 4, side=(0, 0, 1), families=[RED_COPPER]) for k, (r, z) in enumerate(((0.645, 0.22), (0.72, 0.8)))]
    water = S.turned("Water", "Bone", [(0, 0.82), (0.67, 0.82), (0.67, 0.7)], 16, fine_family="Bone#8FB8C2~r0.4~h0.1")
    rng = np.random.default_rng(4)
    foam = []
    for k in range(15):
        a, far, r = rng.uniform(0, 2 * np.pi), 0.5 * np.sqrt(rng.uniform()), rng.uniform(0.1, 0.2)
        foam.append(S.turned(f"Suds{k}", "Bone", [(0, r), (0.7 * r, 0.7 * r), (r, 0), (0.7 * r, -0.6 * r)], 8, at=(far * np.sin(a), far * np.cos(a), 0.86), fine_family=SUDS))
    handle = S.bar("Handle", "Bone", [(-0.72, 0, 0.9), (-0.66, 0.3, 1.08), (0, 0.56, 1.2), (0.66, 0.3, 1.08), (0.72, 0, 0.9)], [(0.03, 0.03)] * 5, segs=6, square=2, fine_family=ROCK_IRON, smooth=2)
    return _prop([tub, hoops, water, foam, handle])


def hand_bell():
    """The chapel's bell: bronze, on an ash handle. (0, 0, 0) in the fist, its mouth at z = -1.2."""
    bronze, dark = "Bone#C8984A~r0.5~h0.1", "Bone#8E6630~r0.6~h0.1"
    prof = [(0, -0.3), (0.17, -0.31), (0.24, -0.38), (0.27, -0.6), (0.33, -0.88), (0.46, -1.12), (0.5, -1.2), (0.44, -1.2), (0.3, -0.9), (0.2, -0.45)]
    lines = [S.loop(f"Line{k}", "Bone", lambda u, r=r, z=z: (r * np.sin(2 * np.pi * u), r * np.cos(2 * np.pi * u), z + 0 * u), (0.022, 0.022), 18, 5, side=(0, 0, 1), families=[dark]) for k, (r, z) in enumerate(((0.265, -0.5), (0.475, -1.13)))]
    clapper = [_rod("Rod", (0, 0, -0.45), (0.05, 0, -1.12), 0.03, ROCK_IRON, "Bone", 6), S.turned("Clapper", "Bone", [(0, 0.1), (0.09, 0.05), (0.1, -0.03), (0, -0.1)], 9, at=(0.055, 0, -1.18), fine_family=ROCK_IRON)]
    grip = S.turned("Grip", "Timber", [(0, 0.46), (0.1, 0.43), (0.12, 0.34), (0.075, 0.24), (0.095, 0.0), (0.08, -0.22), (0.12, -0.3), (0, -0.32)], 10, fine_family="Cloth#8E5E34~s0.8")
    return _prop([S.turned("Bell", "Bone", prof, 18, fine_family=bronze), lines, clapper, grip])


def square_glass():
    """The square's sandglass: it hangs in two pins on its post, so that it can be turned over. (0, 0, 0) in its waist."""
    glass = S.turned("Glass", "Bone", [(0, 0.62), (0.3, 0.6), (0.34, 0.36), (0.07, 0.0), (0.34, -0.36), (0.3, -0.6), (0, -0.62)], 14, fine_family="Bone#BFD3D2~r0.3~h0.1")
    sand = S.turned("Sand", "Bone", [(0, -0.2), (0.24, -0.34), (0.35, -0.42), (0.315, -0.6), (0, -0.61)], 14, fine_family="Bone#E8C878~r0.7~h0.1")
    ends = [S.turned(f"End{s}", "Timber", [(0, 0.06), (0.42, 0.06), (0.45, 0), (0.42, -0.06), (0, -0.06)], 14, at=(0, 0, 0.66 * s), fine_family=HEARTWOOD) for s in (-1, 1)]
    rods = [_rod(f"Rod{k}", (0.38 * np.cos(a), 0.38 * np.sin(a), -0.62), (0.38 * np.cos(a), 0.38 * np.sin(a), 0.62), 0.035, RED_COPPER if k % 2 else ROCK_IRON, "Bone", 6) for k, a in enumerate((0, np.pi / 2, np.pi, 3 * np.pi / 2))]
    return _prop([glass, sand, ends, rods, _rod("Pin", (-0.62, 0, 0), (0.62, 0, 0), 0.05, ROCK_IRON, "Bone", 6)])


def ring_staff():
    """The warden's staff: ash, shod for knocking the hours on the paving, the two rings on top. (0, 0, 0) in the hand."""
    wound = S.turned("Wound", "Cloth", [(0.07, 0.34), (0.105, 0.32), (0.105, -0.32), (0.07, -0.34)], 8, at=(0, 0, 1.7), fine_family=TILE_DARK)
    top = [S.turned("Cup", "Bone", [(0, 0.12), (0.14, 0.1), (0.11, -0.02), (0.13, -0.12), (0.08, -0.16)], 9, at=(0, 0, 2.2), fine_family=RED_COPPER), _linked((0, 0, 2.62), 0.33, 0.062)]
    return _prop([_rod("Shaft", (0, 0, -3.1), (0, 0, 2.2), 0.08, "Timber#C2A06C~g~s2", segs=8), wound, top, S.turned("Shoe", "Bone", [(0.09, 0.24), (0.11, 0.2), (0.11, -0.12), (0, -0.14)], 8, at=(0, 0, -3.05), fine_family=ROCK_IRON)])


def measure_ribbon():
    """The fitter's ribbon where it comes out of the hand: (0, 0, 0) at its upper end, one stud long, its marks to both sides."""
    marks = lambda u, v: ((u * 12) % 1 < 0.2) & ((v > 0.45) | ((u * 12) % 2 < 0.25))
    faces = [S.skin(f"Face{s}", "Cloth", lambda u, v, s=s: ((v - 0.5) * 0.24 * s, -0.012 * s + 0.03 * u * u, -1.0 * u), (0, 0.5, 1), (0, 0.5, 1), 0.015, None, [WASHED, FORGE_DARK, RED_COPPER], lambda u, v: np.where(u > 0.955, 2, marks(u, v).astype(int)), fine=(300, 40)) for s in (1, -1)]
    return _prop(faces)


def cloth_rod():
    """The rod the open cloth hangs from, across the fist; (0, 0, 0) in its middle."""
    return _prop([_rod("Rod", (-1.05, 0, 0), (1.05, 0, 0), 0.065, "Cloth#C2915A~s0.8", segs=8), [S.turned(f"Knob{s}", "Timber", [(0, 0.08), (0.1, 0.04), (0.1, -0.04), (0, -0.08)], 8, at=(1.08 * s, 0, 0), rot=(0, 90, 0), fine_family=RED_COPPER) for s in (-1, 1)]])


CLOTH_WIDE, CLOTH_PIECE = 1.8, 0.44


def cloth_piece():
    """One of the five pieces the open cloth hangs in: (0, 0, 0) in the middle of its upper edge. Each carries one row of the pattern, so they read as one length."""
    def paint(u, v):
        x = (v * 12) % 1 - 0.5
        gem = np.abs(x) * 1.6 + np.abs(u - 0.5) * 2.6 < 0.42
        return np.where(np.abs(v - 0.5) > 0.465, 3, np.where(gem, 3, np.where((u < 0.1) | (u > 0.9), 1, np.where((np.abs(u - 0.16) < 0.03) | (np.abs(u - 0.84) < 0.03), 2, 0))))
    families = ["Cloth#7D6F96~s1.4", "Cloth#4D4166~s1.4", "Cloth#D8D0E2~s1.4", "Cloth#E0B45A~s1.4"]
    sides = [S.skin(f"Side{s}", "Cloth", lambda u, v, s=s: ((v - 0.5) * CLOTH_WIDE * s, -0.012 * s, 0.01 - (CLOTH_PIECE + 0.02) * u), (0, 1), np.linspace(0, 1, 5), 0.015, None, families, paint, fine=(120, 480)) for s in (1, -1)]
    return _prop(sides)


def lift_ticket():
    """A ticket off its hook; (0, 0, 0) in the fingers."""
    return _prop([_box("Ticket", "Timber", (0.22, 0.045, 0.4), (0, 0, 0.18), "Cloth#D8B074~s0.8"), _box("Notch", "Bone", (0.13, 0.055, 0.05), (0, 0, 0.27), RED_COPPER)])


GLASS_UP = 2.55


def glass_post():
    """The stone post the square's sandglass hangs in, its fork of iron. (0, 0, 0) on the ground, the pins at GLASS_UP."""
    top = GLASS_UP - 0.92
    post = S.turned("Post", "Bone", [(0, top), (0.36, top), (0.42, top - 0.1), (0.36, top - 0.24), (0.42, 0.34), (0.56, 0.24), (0.58, 0), (0, 0)], 8, fine_family="Bone#8E8A82~r1.2~h0.3")
    fork = [_box("Bar", "Bone", (1.5, 0.3, 0.14), (0, 0, top + 0.04), ROCK_IRON), [_box(f"Arm{s}", "Bone", (0.11, 0.2, 1.04), (0.66 * s, 0, top + 0.5), ROCK_IRON) for s in (-1, 1)], [S.stud((0.735 * s, 0, GLASS_UP), 0.09, RED_COPPER, 0) for s in (-1, 1)]]
    return _prop([post, fork])


# --- Hearthholm's two who always have something to tell each other: what their people wear round the neck, and mended elbows

def _village_cloth(ground: str, line: str, edge: str, at_side: float) -> list:
    """A neckcloth in checks: rolled round the neck, its corner on the chest, knotted at the side (at_side = degrees from the front)."""
    neck = lambda u: (0.67 * np.sin(2 * np.pi * u), 0.06 - 0.62 * np.cos(2 * np.pi * u), 0.9 - 0.14 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    check = lambda a, b: ((np.abs(a % 1 - 0.5) < 0.13) | (np.abs(b % 1 - 0.5) < 0.13)).astype(int)
    roll = S.loop("Scarf", "Cloth", neck, (0.14, 0.11), 14, 6, side=(0, 0, 1), relief=lambda u, v: 0.02 * np.sin(2 * np.pi * (3 * v + 4 * u)), families=[ground, line], region=lambda u, v: check(u * 16, v * 3))
    rim = lambda u, v: np.minimum(v, 1 - v) * (1 - u) < 0.045
    point = S.skin("Point", "Cloth", lambda u, v: ((v - 0.5) * 1.5 * (1 - u) + 0.05 * u, -0.63 - 0.06 * np.sin(np.pi * u), 0.78 - 0.78 * u), (0, 0.5, 0.97), np.linspace(0, 1, 5), 0.035, None, [ground, line, edge],
                   lambda u, v: np.where(rim(u, v), 2, check((v - 0.5) * (1 - u) * 7, u * 5)), fine=(200, 260))
    a = np.radians(at_side)
    x, y = 0.72 * np.sin(a), 0.06 - 0.68 * np.cos(a)
    knot = S.turned("Knot", "Cloth", [(0, 0.11), (0.11, 0.06), (0.12, 0), (0.11, -0.06), (0, -0.11)], 8, at=(x, y, 0.82), rot=(0, 90, 0), fine_family=ground)
    tails = [S.bar(f"Tail{k}", "Cloth", [(x, y - 0.02, 0.8), (x + 0.05 * k, y - 0.08, 0.6), (x + 0.12 * k, y - 0.07, 0.34 + 0.05 * k)], [(0.05, 0.03), (0.11, 0.022), (0.13, 0.014)], side=(1, 0, 0), fine_family=(edge, ground)[k > 0], smooth=2) for k in (-1, 1)]
    return [roll, point, knot, tails]


def village_neck():
    """His: mustard with walnut checks, knotted at the side."""
    return _on("UpperTorso", _village_cloth("Cloth#C79A48~s1.5", "Cloth#7A5030~s1.5", "Cloth#8E6430~s1.5", 38))


def village_neck_two():
    """Hers: madder with cream checks, knotted at the back like for work, so the corner lies smooth in front."""
    return _on("UpperTorso", _village_cloth("Cloth#B4523E~s1.5", "Cloth#E6CDA0~s1.5", "Cloth#7E3428~s1.5", 180))


def village_cuff():
    """A patch of hide sewn over a worn elbow, wide enough to be seen from the side."""
    def surf(u, v):
        half = 128 * np.sqrt(np.clip(1 - (2 * u - 1) ** 2 * 0.72, 0, 1))
        az = np.radians(180 + (v - 0.5) * 2 * half)
        x, y = _round(np.sin(az), 0.25), -_round(np.cos(az), 0.25)
        return 0.535 * x, 0.535 * y, 0.46 - 0.6 * u
    edge = lambda u, v: np.minimum(np.minimum(v, 1 - v) * 3.2, np.minimum(u, 1 - u))
    stitch = lambda u, v: (np.abs(edge(u, v) - 0.11) < 0.028) & ((v * 26) % 1 < 0.6)
    patch = S.skin("Patch", "Leather", surf, np.linspace(0, 1, 7), np.linspace(0, 1, 15), 0.03, None, ["Leather#6E4A30~s2~h0.4", "Cloth#D8C08C~s1.5", "Leather#4E3422~s2~h0.4"],
                   lambda u, v: np.where(stitch(u, v), 1, np.where(edge(u, v) < 0.05, 2, 0)), fine=(200, 420))
    return _on("LowerArm", [patch])



ASTORRE = {"NpcAs": as_rings, "NpcAsWeighCap": as_weigher_cap, "NpcAsWeigh": as_weigher, "NpcAsWeighSkirt": as_weigher_skirt, "NpcAsFitCap": as_fitter_cap, "NpcAsFit": as_fitter, "NpcAsFitApron": as_fitter_apron,
           "NpcAsLiftHat": as_lift_hat, "NpcAsLift": as_lift, "NpcAsLiftBelt": as_lift_belt, "NpcAsWash": as_washer, "NpcAsWashApron": as_washer_apron, "NpcAsBellCap": as_bell_cap, "NpcAsBell": as_bell, "NpcAsBellBelt": as_bell_belt,
           "NpcAsClothHat": as_cloth_hat, "NpcAsCloth": as_cloth, "NpcAsClothBelt": as_cloth_belt, "NpcAsWardHat": as_warden_hat, "NpcAsWard": as_warden, "NpcAsWardBelt": as_warden_belt}
ASTORRE_PROPS = {"PropHandScales": hand_scales, "PropScaleGrip": scale_grip, "PropScaleBeam": scale_beam, "PropScalePanW": scale_pan_weights, "PropScalePanO": scale_pan_ore, "PropScaleWeight": scale_weight, "PropShoulderPlate": shoulder_plate, "PropTicketBoard": ticket_board, "PropScrubBrush": scrub_brush, "PropSudsPail": suds_pail, "PropHandBell": hand_bell, "PropRingStaff": ring_staff, "PropSquareGlass": square_glass,
                 "PropMeasureRibbon": measure_ribbon, "PropClothRod": cloth_rod, "PropClothPiece": cloth_piece, "PropLiftTicket": lift_ticket, "PropGlassPost": glass_post}

# --------------------------------------------------------------------------
# The road, the fields and the working wood: people outside any town. None of them has a name or a quest
# --------------------------------------------------------------------------
BLUEBELL, BLUEBELL_DARK, BLUEBELL_PALE = "Cloth#6F7FB4~s1.5", "Cloth#444F80~s1.5", "Cloth#C4CCE4~s1.5"
OLD_WOOL, OLD_WOOL_DARK, OLD_WOOL_PALE = "Cloth#8D8778~s2~h1.1", "Cloth#5E594E~s2~h1.1", "Cloth#C9C2AE~s2~h1.1"
WAY_STONE = "Bone#EFECE2~r1.2~h0.35"
STRAW, STRAW_DARK, STRAW_PALE = "Cloth#DDB75E~s2.4~h1", "Cloth#A67F36~s2.4~h1", "Cloth#F0D68E~s2.4~h1"
POPPY, CORNFLOWER = "Cloth#C8402E~s1.5", "Cloth#4F74B8~s1.5"
SOOT, SOOT_DARK, SACKING, SACKING_DARK = "Cloth#57504A~s1.5", "Cloth#2F2B29~s1.5", "Cloth#B59E74~s2.2~h1", "Cloth#7F6A48~s2.2~h1"
COAL, EMBER = "Bone#2B2928~r1.1~h0.5", "Cloth#D9702E~s1.4"
TURF, TURF_DARK, EARTH = "Cloth#6E9A48~s3~h1.4", "Cloth#4C7434~s3~h1.4", "Bone#6B4A32~r1.6~h0.8"
HONEY, HONEY_DARK, WAX = "Bone#E0A030~r0.5~h0.15", "Cloth#B87A22~s1.5", "Bone#EBC978~r0.7~h0.2"


def _straw(u, v, rows: float, turns: float):
    """Plaited straw: rows laid round, the strands crossing each other."""
    return np.sin(2 * np.pi * (v * turns + 0.5 * np.floor(u * rows))) * np.abs(np.sin(np.pi * u * rows))


def _wheat(name: str, at, rot, size: float = 1.0) -> list:
    """One ear on its stalk."""
    ear = S.turned(name, "Cloth", [(0, 0.3), (0.045, 0.22), (0.06, 0.08), (0.045, -0.05), (0, -0.09)], 6, fine_family=STRAW)
    return _moved([ear, _rod(name + "Stalk", (0, 0, -0.42), (0, 0, -0.05), 0.016, STRAW_PALE, "Cloth", 4)], at, rot)


def _patches(u, v, places):
    """0 outside, else the number of the patch; its stitched edge is -1."""
    out = np.zeros(np.broadcast(u, v).shape, int)
    for k, (x, y, a, b) in enumerate(places):
        d = np.maximum(np.abs(v - x) / a, np.abs(u - y) / b)
        out = np.where(d < 1, np.where((d > 0.76) & (d < 0.9), -1, k + 1), out)
    return out


def wood_woman_scarf():
    """A kerchief the blue of the flowers in that wood, washed pale, a white line round its edge."""
    bell = lambda u, v: np.hypot(((v * 14 + 0.5 * np.floor(u * 7)) % 1 - 0.5) * 1.1, (u * 7) % 1 - 0.5) < 0.17
    return _on("Head", _kerchief([BLUEBELL, BLUEBELL_PALE, BLUEBELL_DARK], lambda u, v: np.where(np.abs(u - 0.92) < 0.024, 1, np.where(u > 0.965, 2, np.where(bell(u, v) & (u < 0.88), 1, 0))), drop=88, puff=0.17))


def wood_woman():
    """A heavy old shawl, mended in four other wools, a fringe left on it; one of the road's white stones on a cord, worn through in the middle."""
    places = ((0.3, 0.62, 0.05, 0.13), (0.62, 0.72, 0.06, 0.12), (0.47, 0.5, 0.045, 0.1), (0.83, 0.66, 0.04, 0.12))
    fringe = lambda u, v: (u > 0.9) & (np.abs((v * 60) % 1 - 0.5) > 0.3)
    line = lambda u: np.abs(u - 0.86) < 0.018
    def paint(u, v):
        p = _patches(u, v, places)
        return np.where(fringe(u, v), 1, np.where(line(u), 2, np.where(p < 0, 2, np.where(p > 0, 2 + p, 0))))
    shawl = _cape("Shawl", [OLD_WOOL, OLD_WOOL_DARK, OLD_WOOL_PALE, BLUEBELL_DARK, "Cloth#7E5C48~s2~h1.1", "Cloth#6E7A56~s2~h1.1", "Cloth#8A6A7C~s2~h1.1"], -0.34, -1.0, 0.045, paint, lambda u, v: 0.02 * (_patches(u, v, places) > 0) - 0.03 * fringe(u, v), 1.25, 5)
    ends = [S.bar(f"End{s}", "Cloth", [(0.3 * s, -0.76, 0.36), (0.1 * s, -0.84, 0.16), (0.14 * s, -0.84, -0.22), (0.2 * s, -0.82, -0.56)], [(0.13, 0.05), (0.08, 0.05), (0.13, 0.045), (0.17, 0.03)], side=(1, 0, 0), square=3, fine_family=(OLD_WOOL, OLD_WOOL_DARK)[s > 0], smooth=1) for s in (-1, 1)]
    cord = [S.bar(f"Cord{s}", "Cloth", [(0.4 * s, -0.56, 0.8), (0.3 * s, -0.62, 0.5), (0.2 * s, -0.8, 0.2), (0.05 * s, -0.94, 0.08)], [(0.016, 0.016)] * 4, segs=5, fine_family=OLD_WOOL_PALE, smooth=2) for s in (-1, 1)]
    # a flat chip, broken off the row along the road: thin, no two sides alike, and a hole no wider than the cord needs
    edge = lambda v: 0.25 + 0.035 * np.sin(2 * np.pi * (v + 0.1)) + 0.03 * np.sin(6 * np.pi * v + 0.6)
    chip = lambda u, v: 0.04 + (edge(v) - 0.04) * u
    stone = S.skin("Stone", "Bone", lambda u, v: (chip(u, v) * np.sin(2 * np.pi * v), -0.96 - 0.012 * np.sin(5 * u + 9 * v) * u, -0.12 + 1.2 * chip(u, v) * np.cos(2 * np.pi * v)), (0, 0.8, 1), np.linspace(0, 1, 9), 0.06, None, [WAY_STONE])
    return _on("UpperTorso", [shawl, ends, S.turned("Knot", "Cloth", [(0, 0.1), (0.11, 0.05), (0.11, -0.05), (0, -0.1)], 8, at=(0, -0.83, 0.22), rot=(90, 0, 0), fine_family=OLD_WOOL_DARK), cord, stone])


def wood_woman_skirt():
    """Two skirts, the older one showing under the hem of the other, dust of the road on both; a bunch of dried herbs."""
    places = ((0.56, 0.52, 0.05, 0.1), (0.4, 0.68, 0.045, 0.09), (0.12, 0.6, 0.05, 0.1))
    dust = lambda u, v: u > 0.95 + 0.02 * np.sin(v * 37) * np.sin(v * 13)
    under = _skirt("Under", WAIST, (1.27, 1.09), 2.72, 7, [BLUEBELL_DARK, OLD_WOOL_DARK, BLUEBELL], lambda u, v: np.where(dust(u, v), 1, np.where(np.abs(u - 0.915) < 0.01, 2, 0)), train=0.1)
    over = _skirt("Over", (0.99, 0.53), (1.27, 1.09), 2.28, 7, ["Cloth#6E5440~s1.6", "Cloth#4C382A~s1.6", "Cloth#8D8778~s1.8", "Cloth#7E8A5E~s1.6", BLUEBELL], lambda u, v: np.where(u > 0.955, 1, np.where(_patches(u, v, places) < 0, 1, np.where(_patches(u, v, places) > 0, 1 + _patches(u, v, places), 0))), lambda u, v: 0.014 * (_patches(u, v, places) != 0), train=0.08)
    herbs = [S.bar(f"Herb{k}", "Cloth", [(-0.6, -0.76, 0.06), (-0.6 + 0.07 * (k - 2), -0.84 - 0.02 * (k % 2), -0.24), (-0.6 + 0.12 * (k - 2), -0.86 - 0.03 * (k % 2), -0.5 - 0.05 * (k % 3))], [(0.02, 0.02), (0.05, 0.035), (0.035, 0.03)], side=(1, 0, 0), segs=5, fine_family=("Cloth#8E9A62~s2.4~h1", "Cloth#A48AB8~s2.4~h1", "Cloth#6E7C4A~s2.4~h1")[k % 3]) for k in range(5)]
    return _on("LowerTorso", [_waist(OLD_WOOL), under, over, _sash("Cloth#4C382A~s1.6", hips=WAISTBAND), herbs, _rod("Tie", (-0.7, -0.78, 0.0), (-0.5, -0.78, 0.0), 0.04, TWINE, "Cloth", 5)])


def wood_stick():
    """A blackthorn stick, crooked as it grew, its foot worn; the knots of cloth from travellers who listened. (0, 0, 0) in the fist. The strips are wood_rags."""
    shaft = S.bar("Stick", "Bone", [(0.05, 0, -3.35), (-0.05, 0.03, -2.3), (0.06, -0.02, -1.2), (-0.02, 0, 0), (0.02, 0, 0.5), (0.12, 0, 0.78), (0.3, 0, 0.86)], [(0.06, 0.06), (0.075, 0.075), (0.08, 0.08), (0.085, 0.085), (0.09, 0.09), (0.11, 0.1), (0.08, 0.08)], segs=7, square=2, fine_family="Cloth#9A7C5C~s0.8", smooth=2)
    stubs = [_rod(f"Stub{k}", (x, 0, z), (x + 0.14 * s, 0.02, z + 0.1), 0.035, "Cloth#7E6248~s0.8", "Cloth", 5) for k, (x, z, s) in enumerate(((0.03, -0.9, 1), (0.04, -1.6, -1), (-0.04, -2.4, 1)))]
    ties = [S.turned(f"Tie{k}", "Cloth", [(0.08, 0.075), (0.125, 0.06), (0.125, -0.06), (0.08, -0.075)], 8, at=(0.03, 0, z), fine_family=RAG_WOOL[k]) for k, (z, _) in enumerate(RAGS)]
    return _prop([shaft, stubs, ties])


RAG_WOOL = (BLUEBELL_PALE, "Cloth#B9776A~s1.8", "Cloth#DCCB9C~s1.8", "Cloth#8FA08A~s1.8", BLUEBELL, "Cloth#CFC6B4~s1.8", "Cloth#A98A9C~s1.8", "Cloth#C49A62~s1.8")
RAGS = ((0.8, 1.15), (0.6, 1.45), (0.4, 1.05), (-0.62, 1.3), (-0.86, 0.95), (-1.12, 1.4), (-1.4, 1.05), (-1.66, 1.1))  # where on the stick, how long


def wood_rags(first: int):
    """Every second strip on her stick, hanging straight down while she holds it slanted (50 degrees) across the way in; the act lets them swing about the stick."""
    slant = np.radians(50)
    rags = []
    for k, (z, long_) in enumerate(RAGS):
        if k % 2 != first:
            continue
        x, up, w = z * np.sin(slant), z * np.cos(slant), (-1) ** (k // 2)
        points = [(x + 0.03 * w * np.sin(4 * t), -0.1 - 0.05 * np.sin(5 * t + k), up - 0.02 - long_ * t) for t in (0, 0.3, 0.65, 1)]
        rags.append(S.bar(f"Strip{k}", "Cloth", points, [(0.07, 0.03), (0.095, 0.022), (0.105, 0.018), (0.08, 0.01)], side=(1, 0, 0), square=3, fine_family=RAG_WOOL[k], smooth=1))
    return _prop(rags)


def _straw_hat(brim: float, droop: float, band: str, seed: float, frayed: float = 0.0):
    ribbon = lambda u: (u > 0.43) & (u < 0.53)
    plait = lambda u, v: _straw(u, v, 17, 70)
    torn = lambda u, v: (u > 0.955 - frayed * S.noise(v * 40, 0 * u, 1.0, int(seed)))
    return _hat([STRAW, STRAW_DARK, band, STRAW_PALE], brim, 0.86, droop, lambda u, v: np.where(ribbon(u), 2, np.where(torn(u, v), 1, np.where(plait(u, v) < -0.45, 1, np.where(plait(u, v) > 0.75, 3, 0)))), lambda u, v: 0.02 * ribbon(u) + 0.014 * plait(u, v) * ~ribbon(u), wave=0.09)


def binder_hat():
    """A wide straw hat, a red ribbon, field flowers and three ears of the first sheaf stuck in it."""
    def bloom(name, az, z, family, r):
        a = np.radians(az)
        at = np.array((0.77 * np.sin(a), -0.77 * np.cos(a), z))
        petals = [_moved(S.turned(f"{name}{k}", "Cloth", [(0, 0.035), (0.6 * r, 0.03), (0.7 * r, 0), (0, -0.02)], 7, fine_family=family), (at[0] + 0.62 * r * np.cos(t) * np.cos(a) + 0.03 * np.sin(a), at[1] + 0.62 * r * np.cos(t) * np.sin(a) - 0.03 * np.cos(a), at[2] + 0.62 * r * np.sin(t)), (72, 0, az)) for k, t in enumerate(np.linspace(0.4, 0.4 + 1.6 * np.pi, 5))]
        return [petals, S.stud(tuple(at + np.array((0.07 * np.sin(a), -0.07 * np.cos(a), 0))), 0.06, SOOT_DARK, 0)]
    flowers = [bloom("Poppy", 34, 0.47, POPPY, 0.17), bloom("Corn", 58, 0.42, CORNFLOWER, 0.12), bloom("PoppyTwo", 78, 0.5, POPPY, 0.13)]
    ears = [_wheat(f"Ear{k}", (0.72 * np.sin(a), -0.72 * np.cos(a), 0.7 + 0.05 * k), (-8, 22 + 14 * k, 50)) for k, a in enumerate(np.radians((50, 66, 86)))]
    return _on("Head", [_straw_hat(1.26, 0.16, POPPY, 3), flowers, ears])


def binder_skirt():
    """A sea-green skirt, one side tucked up into the belt out of the stubble, a pale one under it; straw bands ready over the belt."""
    tuck = lambda v: np.exp(-((v - 0.36) / 0.1) ** 2)
    line = lambda u: (np.abs(u - 0.9) < 0.012) | (u > 0.965)
    under = _skirt("Under", WAIST, (1.24, 1.06), 2.66, 7, [LINEN, LINEN_DARK], lambda u, v: (u > 0.97).astype(int), train=0.05)
    over = _skirt("Over", (1.0, 0.54), (1.3, 1.12), 2.2, 7, ["Cloth#3E8478~s1.5", "Cloth#27584F~s1.5", STRAW_PALE], lambda u, v: np.where(line(u), 2, np.where(np.abs((v * 21) % 1 - 0.5) > 0.47, 1, 0)), lambda u, v: 0.01 * line(u))
    def lift(co):
        turn = (np.arctan2(co[:, 0], co[:, 1]) / (2 * np.pi)) % 1
        up = np.exp(-((((turn - 0.58) + 0.5) % 1 - 0.5) / 0.09) ** 2) * np.clip((0.1 - co[:, 2]) / 2.1, 0, 1)
        co = co.copy()
        co[:, 2] += 0.95 * up
        co[:, :2] *= (1 - 0.15 * up)[:, None]  # it lies on the pale one, or a dark gap opens at her side
        return co
    over = S.warp(S._flat(over), lift)
    bands = [S.bar(f"Band{k}", "Cloth", [(-0.5 - 0.1 * k, -0.7, 0.2), (-0.52 - 0.1 * k, -0.84, 0.06), (-0.56 - 0.12 * k, -0.88, -0.34), (-0.6 - 0.14 * k, -0.88, -0.86 + 0.1 * (k % 2))], [(0.035, 0.03), (0.04, 0.03), (0.045, 0.035), (0.03, 0.02)], side=(1, 0, 0), segs=5, fine_family=(STRAW, STRAW_PALE)[k % 2], smooth=1) for k in range(4)]
    return _on("LowerTorso", [_waist(LINEN), under, over, _sash(POPPY, 0.12, 0.1, WAISTBAND), bands])


def binder():
    """A laced bodice and a red spotted kerchief against the dust of the ears."""
    lace = lambda u, v: (np.abs(v - 0.5) < 0.034) & (np.abs((u * 6 + np.sign(v - 0.5) * (v - 0.5) * 17) % 1 - 0.5) < 0.1)
    edge = lambda u, v: (u < 0.07) | (np.abs(v - 0.5) < 0.006)
    body = S.skin("Bodice", "Cloth", lambda u, v: (-_hug(v, 1.01, 0.56, 0.54)[0], _hug(v, 1.01, 0.56, 0.54)[1], 0.16 - 0.96 * u), (0, 0.5, 1), np.linspace(0, 1, 25), 0.03, lambda u, v: 0.012 * (lace(u, v) | edge(u, v)), ["Cloth#8A5638~s1.5", "Cloth#56331F~s1.5", STRAW_PALE], lambda u, v: np.where(lace(u, v), 2, np.where(edge(u, v), 1, 0)), fine=(120, 560))
    return _on("UpperTorso", body)


def loader_hat():
    """The same field, an older hat: its brim frayed by many summers, a sky-blue band, one ear chewed on."""
    return _on("Head", [_straw_hat(1.2, 0.1, "Cloth#7FA6C4~s1.5", 8, 0.16), _wheat("Ear", (-0.66, -0.34, 0.6), (10, -30, -60))])


def loader():
    """A sleeveless waistcoat of blue stripes, open over the shirt, a sack folded on the shoulders where the sheaves press."""
    stripe = lambda u, v: np.abs((v * 34) % 1 - 0.5) < 0.13
    gap = 0.036
    def side(s):
        def surf(u, v):
            t = (gap + (0.5 - gap) * v) * s
            x, y = _hug(0.5 + t, 1.02, 0.555, 0.54)
            return -x, y, 0.72 - 1.5 * u
        edge = lambda u, v: (v < 0.05) | (u > 0.955)
        return S.skin(f"Side{s}", "Cloth", surf, (0, 0.5, 1), np.linspace(0, 1, 15), 0.03, lambda u, v: 0.012 * edge(u, v), ["Cloth#8AA4B8~s1.5", "Cloth#4E6A84~s1.5", "Cloth#3A4E64~s1.5"], lambda u, v: np.where(edge(u, v), 2, stripe(u, v).astype(int)), fine=(130, 300))
    weave = lambda u, v: np.sin(u * 190) * np.sin(v * 190)
    path = lambda u: (np.interp(u, (0, 0.18, 0.32, 0.68, 0.82, 1), (-0.72, -0.62, -0.42, 0.42, 0.62, 0.7)), np.interp(u, (0, 0.18, 0.32, 0.68, 0.82, 1), (0.36, 0.8, 0.94, 0.94, 0.78, -0.1)))
    pad = [S.skin(f"Sack{s}", "Cloth", lambda u, v, s=s: (s * (0.48 + 0.5 * v), path(u)[0], path(u)[1] - 0.05 * v), (0, 0.18, 0.32, 0.5, 0.68, 0.82, 1), (0, 0.5, 1), 0.07, lambda u, v: 0.008 * weave(u, v), [SACKING, SACKING_DARK], lambda u, v: np.where((np.minimum(v, 1 - v) < 0.07) | (np.minimum(u, 1 - u) < 0.03), 1, 0), fine=(240, 110)) for s in (-1, 1)]
    return _on("UpperTorso", [side(-1), side(1), pad])


def loader_belt():
    """A gourd of water, a rag for the neck, an armful of straw bands tied in a hank."""
    gourd = [S.turned("Gourd", "Bone", [(0, 0.36), (0.05, 0.35), (0.055, 0.24), (0.12, 0.17), (0.13, 0.08), (0.09, 0.0), (0.19, -0.14), (0.21, -0.28), (0.13, -0.42), (0, -0.45)], 12, at=(-0.64, -0.86, -0.3), fine_family="Bone#C98F46~r0.7~h0.2"), S.turned("Cork", "Cloth", [(0, 0.06), (0.04, 0.05), (0.045, -0.03)], 7, at=(-0.64, -0.86, 0.09), fine_family=HIDE_RIM),
             _rod("GourdCord", (-0.62, -0.7, 0.12), (-0.64, -0.86, -0.26), 0.026, TWINE, "Cloth", 5)]
    rag = S.bar("Rag", "Cloth", [(0.96, -0.36, 0.14), (1.04, -0.4, -0.2), (1.06, -0.4, -0.6)], [(0.09, 0.04), (0.17, 0.05), (0.19, 0.03)], side=(0.3, 0.95, 0), square=3, fine_family="Cloth#7FA6C4~s1.5")
    hank = [S.bar(f"Hank{k}", "Cloth", [(0.5 + 0.07 * k, -0.7, 0.2), (0.5 + 0.08 * k, -0.84, 0.04), (0.5 + 0.1 * k, -0.86, -0.62 + 0.09 * (k % 2))], [(0.035, 0.03), (0.04, 0.03), (0.035, 0.02)], side=(1, 0, 0), segs=5, fine_family=(STRAW_PALE, STRAW)[k % 2], smooth=1) for k in range(4)]
    return _on("LowerTorso", [_waist("Cloth#C9B27A~s1.4"), _belt("Belt", 0.1, "Leather#7A5234~s3~h0.6", "Leather#46301F~s4~h0.5", 0.11, 0.62), _buckle(0, 0.1, y=-0.665), gourd, rag, hank])


def sheaf():
    """A bound sheaf, ears up. (0, 0, 0) in its straw band, 1.7 up and 1.6 down."""
    straw = lambda u, v: np.sin(2 * np.pi * (v * 46 + 0.6 * np.sin(u * 9)))
    body = S.skin("Body", "Cloth", lambda u, v: ((r := np.interp(u, (0, 0.25, 0.44, 0.52, 0.72, 1), (0.52, 0.44, 0.31, 0.29, 0.4, 0.5))) * np.sin(2 * np.pi * v), r * np.cos(2 * np.pi * v), 0.85 - 2.4 * u), (0, 0.25, 0.44, 0.52, 0.72, 1), np.linspace(0, 1, 15), 0.0, lambda u, v: 0.03 * straw(u, v), [STRAW, STRAW_DARK, STRAW_PALE], lambda u, v: np.where(straw(u, v) < -0.6, 1, np.where(straw(u, v) > 0.72, 2, 0)), fine=(170, 420))
    foot = S.turned("Foot", "Cloth", [(0, -1.5), (0.49, -1.55), (0.45, -1.4)], 14, fine_family=STRAW_PALE)
    rng = np.random.default_rng(6)
    ears = []
    for k in range(30):
        ring = 0 if k < 6 else 1 if k < 16 else 2
        a = 2 * np.pi * (k / (6, 10, 14)[ring]) + rng.uniform(-0.2, 0.2)
        r, lean = (0.13, 0.32, 0.5)[ring], (5, 14, 27)[ring] + rng.uniform(-4, 4)
        ears.append(_moved(S.turned(f"Ear{k}", "Cloth", [(0, 0.46), (0.06, 0.32), (0.085, 0.12), (0.06, -0.1), (0, -0.18)], 5, fine_family=(STRAW, STRAW_PALE, STRAW)[k % 3]), (r * np.sin(a), r * np.cos(a), (1.2, 1.08, 0.9)[ring] + rng.uniform(-0.05, 0.08)), (0, lean, 90 - np.degrees(a))))
    crown = S.turned("Crown", "Cloth", [(0, 1.05), (0.3, 1.0), (0.52, 0.84)], 12, fine_family=STRAW_DARK)
    band = [S.loop("Band", "Cloth", lambda u: (0.33 * np.sin(2 * np.pi * u), 0.33 * np.cos(2 * np.pi * u), -0.3 + 0 * u), (0.075, 0.06), 14, 5, side=(0, 0, 1), relief=lambda u, v: 0.02 * np.sin(2 * np.pi * (2 * v + 16 * u)), families=[STRAW_DARK, STRAW_PALE], region=lambda u, v: (np.sin(2 * np.pi * (2 * v + 16 * u)) > 0).astype(int)), _rod("Twist", (-0.12, -0.38, -0.3), (0.16, -0.4, -0.14), 0.05, STRAW_PALE, "Cloth", 5)]
    return _prop(_moved([body, foot, crown, ears, band], (0, 0, 0.3)))


def coal_neck(up: float = 0.0):
    """The burners' neckcloth, over the nose when the wind turns (up = 1). Orange once; its edge is scorched."""
    scorched = lambda u, v: v > 0.8 + 0.1 * np.sin(u * 47) * np.sin(u * 19)
    def ring(u, v):
        a = 2 * np.pi * u
        out = np.interp(v, (0, 0.35, 0.7, 1), (0.5, 0.63, 0.74, 0.8))
        front = np.clip(-np.cos(a), 0, 1)
        return out * np.sin(a), out * 0.86 * np.cos(a) - 0.06 * front, np.interp(v, (0, 0.35, 0.7, 1), (0.98 - 0.1 * (1 - up), 1.08 - 0.17 * (1 - up), 0.94 - 0.1 * (1 - up), 0.84 - 0.04 * (1 - up))) - 0.1 * front * v
    cloth = S.skin("Neckcloth", "Cloth", lambda u, v: ring(v, u), (0, 0.35, 0.7, 1), np.linspace(0, 1, 19), 0.05, lambda u, v: 0.014 * np.sin(2 * np.pi * (3 * u + 4 * np.sin(2 * np.pi * v))), [EMBER, SOOT_DARK], lambda u, v: scorched(v, u).astype(int), fine=(110, 420))
    point = S.skin("Point", "Cloth", lambda u, v: ((v - 0.5) * 1.15 * np.maximum(1 - u, 0.04) ** 0.9, -0.71 - 0.06 * np.sin(np.pi * np.clip(u, 0, 1)) + 0.05 * u, 0.8 + 0.06 * up - 0.8 * u), (0, 0.35, 0.7, 1), np.linspace(0, 1, 7), 0.03, None, [EMBER, SOOT_DARK], lambda u, v: ((np.minimum(v, 1 - v) < 0.09 + 0.03 * np.sin(u * 40)) | (u > 0.86)).astype(int), fine=(160, 160))
    return _on("UpperTorso", [cloth, point])


def _coal_apron(length: float, half: float, hide: str, hand: bool, seed: float, flare: float = 0.0) -> list:
    """Hide black with the work, scorch holes at its foot, and where the hands are wiped a pale palm."""
    def palm(u, v, x, y):
        a, b = (v - x) * 2 * half, (y - u) * length
        fingers = np.any([np.hypot(np.clip(np.abs(a - (0.085 * (k - 1.5))) - 0.018, 0, 9), np.maximum(np.maximum(b - (0.27 - 0.03 * abs(k - 1.6)), 0.06 - b), 0)) < 0.018 for k in range(4)], axis=0)
        return (np.hypot(a / 1.25, b) < 0.115) | fingers
    burnt = lambda u, v: (S.noise(v * 17, u * 12, 1.3, int(seed)) > 0.97 - 0.2 * np.clip((u - 0.6) / 0.4, 0, 1)) | (u > 0.9 + 0.05 * np.sin(v * 31) * np.sin(v * 13))
    edge = lambda u, v: np.minimum((1 - u) * length, (0.5 - np.abs(v - 0.5)) * 2 * half) < 0.08
    marks = lambda u, v: palm(u, v, 0.28, 0.42) | palm(u, v, 0.72, 0.36) if hand else np.zeros(np.broadcast(u, v).shape, bool)
    hang = _drop(0.12, length, lambda u: half + 0.08 * u, folds=0.02)
    def surf(u, v):  # flare = how far it stands out over a skirt
        x, y, z = hang(u, v)
        return x, y - flare * np.maximum(u, 0) ** 0.75, z
    return S.skin("Apron", "Cloth", surf, (0, 0.35, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: 0.012 * edge(u, v), [hide, SOOT_DARK, "Cloth#B39A7A~s0.8"], lambda u, v: np.where(edge(u, v), 1, np.where(marks(u, v), 2, np.where(burnt(u, v), 1, 0))), fine=(300, 280))


def stacker_cap():
    """A round cap of thick felt, singed on top, its edge turned up; a birch splinter for lighting behind the band."""
    def surf(u, v):
        a = 2 * np.pi * v
        at = (0, 0.25, 0.5, 0.7, 0.78, 0.9, 1)
        r = np.interp(u, at, (0.01, 0.46, 0.68, 0.75, 0.86, 0.88, 0.8))
        z = np.interp(u, at, (0.96, 0.92, 0.72, 0.3, 0.24, 0.42, 0.5))
        return r * np.sin(a), r * np.cos(a), z - 0.05 * r * np.cos(a)
    singe = lambda u, v: u < 0.17 + 0.07 * np.sin(v * 2 * np.pi * 5) * np.sin(v * 2 * np.pi * 3)
    cap = S.skin("Cap", "Cloth", surf, (0, 0.25, 0.5, 0.7, 0.78, 0.9, 1), np.linspace(0, 1, 21), 0.045, lambda u, v: 0.014 * S.noise(u * 9, v * 20, 1, 2), ["Cloth#7C6650~s1.4", SOOT_DARK, EMBER], lambda u, v: np.where((u > 0.71) & (u < 0.775), 2, np.where(singe(u, v) | (u > 0.95), 1, 0)), fine=(200, 420))
    return _on("Head", [cap, _box("Splinter", "Bone", (0.1, 0.05, 0.66), (0.72, -0.5, 0.62), "Bone#EFE6D2~r1.2~h0.3", (0, 16, 55))])


def stacker():
    """Thick hide on both shoulders for the billets, held by one strap."""
    stitch = lambda u, v: (np.abs(np.minimum(v, 1 - v) - 0.09) < 0.02) & ((u * 26) % 1 < 0.6)
    line = lambda u: (np.interp(u, (0, 0.2, 0.34, 0.66, 0.8, 1), (-0.66, -0.63, -0.44, 0.44, 0.63, 0.66)), np.interp(u, (0, 0.2, 0.34, 0.66, 0.8, 1), (0.1, 0.72, 0.93, 0.93, 0.72, 0.1)))
    pads = [S.skin(f"Pad{s}", "Cloth", lambda u, v, s=s: (s * (0.42 + 0.58 * v), *line(u)), (0, 0.2, 0.34, 0.5, 0.66, 0.8, 1), (0, 0.5, 1), 0.075, lambda u, v: 0.012 * stitch(u, v), [HIDE, HIDE_RIM, SOOT], lambda u, v: np.where(stitch(u, v), 1, np.where(S.noise(u * 8, v * 5, 1.2, 4) > 0.9, 2, 0)), fine=(240, 130)) for s in (-1, 1)]
    return _on("UpperTorso", [pads, _strap("Strap", 0.62, -0.74, -0.6, HIDE_RIM, 0.075, 0.03)])


def stacker_belt():
    """A short apron, a string with a knot for each layer of the mound, a wooden mallet's worth of pegs in a pouch."""
    string = [_rod(f"String{k}", (-0.62 + 0.13 * k, -0.78, 0.06), (-0.62 + 0.13 * k, -0.86, -0.5 - 0.16 * k), 0.022, TWINE, "Cloth", 5) for k in range(3)]
    knots = [S.stud((-0.62 + 0.13 * k, -0.84 - 0.005 * j, -0.14 - 0.15 * j), 0.04, SUN_BRASS if False else WASHED, 0) for k in range(3) for j in range(2 + k)]
    return _on("LowerTorso", [_waist("Cloth#8E7A5E~s1.4"), _coal_apron(1.35, 0.9, "Cloth#7A5A40~s0.8", False, 5), _belt("Belt", 0.12, "Leather#5E4030~s3~h0.6", "Leather#36261C~s4~h0.5", 0.13, 0.68), _buckle(0, 0.12, CAMP_IRON, -0.725), string, knots, _pouch("Pegs", (0.66, -0.84, -0.3), 0.24, 0.34, "Leather#8E5A38~s3~h0.6")])


def watcher_scarf():
    """Wet sacking over the head against the heat, a scorched edge."""
    weave = lambda u, v: np.sin(u * 120) * np.sin(v * 260)
    return _on("Head", _kerchief([SACKING, SACKING_DARK, SOOT_DARK], lambda u, v: np.where(u > 0.93 + 0.03 * np.sin(v * 60) * np.sin(v * 23), 2, np.where(weave(u, v) > 0.7, 1, 0)), drop=94, puff=0.16))


def watcher():
    """A cape of old sacks, the burner's mark still on the back of it: a mound and its smoke."""
    def mark(u, v):
        x, y = (v - 0.5) * 5.0, (0.72 - u) * 1.55
        mound = (np.hypot(x, y * 1.25) < 0.46) & (y > 0)
        smoke = (np.abs(x - 0.13 * np.sin(y * 8)) < 0.055) & (y > 0.44) & (y < 0.88)
        return (mound & ~(np.hypot(x, y * 1.25) < 0.3)) | smoke | ((np.abs(y) < 0.05) & (np.abs(x) < 0.6))
    weave = lambda u, v: np.sin(u * 90) * np.sin(v * 330)
    singe = lambda u, v: u > 0.93 + 0.05 * np.sin(v * 53) * np.sin(v * 17)
    cape = _cape("Cape", [SACKING, SACKING_DARK, SOOT_DARK], -0.2, -0.95, 0.09, lambda u, v: np.where(singe(u, v) | mark(u, v), 2, np.where(weave(u, v) > 0.75, 1, 0)), lambda u, v: 0.008 * weave(u, v), 1.23, 4)
    return _on("UpperTorso", cape)


def watcher_skirt():
    """A wool skirt cut short above the embers, the black apron over it with two pale hands on it; a clay whistle to wake the others."""
    skirt = _skirt("Skirt", WAIST, (1.24, 1.05), 2.3, 7, ["Cloth#7C4A44~s1.6", SOOT_DARK, "Cloth#A8685A~s1.6"], lambda u, v: np.where(u > 0.94 + 0.02 * np.sin(v * 50), 1, np.where(np.abs(u - 0.88) < 0.012, 2, 0)), train=0.04)
    whistle = [S.turned("Whistle", "Bone", [(0, 0.12), (0.08, 0.1), (0.11, 0), (0.07, -0.13), (0, -0.14)], 9, at=(0.7, -0.86, -0.34), rot=(0, 40, 0), fine_family="Bone#C27A4A~r1~h0.25"), _rod("WhistleCord", (0.62, -0.74, 0.1), (0.68, -0.85, -0.24), 0.022, TWINE, "Cloth", 5)]
    return _on("LowerTorso", [_waist("Cloth#7C4A44~s1.6"), skirt, _coal_apron(1.7, 0.72, "Cloth#8A7560~s0.8", True, 11, 0.36), _sash(EMBER, 0.12, 0.09, (1.0, 0.7, 0.545)), whistle])


def raker():
    """The bib of a smith's apron, two palms wiped on it, crossed straps."""
    hem = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 1.4, np.minimum(v, 1 - v) * 1.5) < 0.06
    dirty = lambda u, v: u > 0.86 + 0.06 * np.sin(v * 23)
    bib = S.skin("Bib", "Cloth", lambda u, v: ((v - 0.5) * (1.4 + 0.26 * u), -0.575 + 0 * u, 0.4 - 1.32 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.045, lambda u, v: 0.012 * hem(u, v), ["Cloth#7A5A40~s0.8", SOOT_DARK, SOOT], lambda u, v: np.where(hem(u, v), 1, np.where(dirty(u, v), 2, 0)), fine=(200, 200))
    straps = [S.bar(f"Strap{s}", "Leather", [(0.6 * s, -0.6, 0.34), (0.6 * s, -0.5, 0.86), (0.58 * s, 0, 0.88), (0.5 * s, 0.5, 0.86), (0.4 * s, 0.57, 0.66), (-0.62 * s, 0.575, -0.72)], [(0.08, 0.018)] * 6, side=(1, 0, 0), fine_family=HIDE_RIM, follow=True) for s in (-1, 1)]
    return _on("UpperTorso", [bib, straps])


def raker_cap():
    """A cap that was sacking once and is soot now, slouched to one side; a flap of it behind keeps the sparks out of the neck."""
    def surf(u, v):
        a = 2 * np.pi * v
        at = (0, 0.2, 0.42, 0.6, 0.78, 0.84, 1)
        r = np.interp(u, at, (0.01, 0.44, 0.74, 0.86, 0.76, 0.82, 0.8))
        z = np.interp(u, at, (1.02, 1.0, 0.82, 0.58, 0.38, 0.36, 0.2))
        over = np.clip((z - 0.4) / 0.6, 0, 1)
        return r * np.sin(a) + 0.34 * over, r * np.cos(a) + 0.12 * over, z - 0.2 * over * r * np.sin(a) - 0.05 * r * np.cos(a)
    fold = lambda u, v: np.sin(2 * np.pi * (5 * v + 1.3 * np.sin(4 * u))) * np.exp(-((u - 0.62) / 0.16) ** 2)
    dust = lambda u, v: S.noise(u * 7, v * 16, 1.2, 9)
    cap = S.skin("Cap", "Cloth", surf, (0, 0.2, 0.42, 0.6, 0.78, 0.84, 1), np.linspace(0, 1, 19), 0.045, lambda u, v: 0.03 * fold(u, v), ["Cloth#2B2826~s1.5", "Cloth#46403B~s1.5", SACKING_DARK], lambda u, v: np.where(u > 0.965, 2, (dust(u, v) > 1.25).astype(int)), fine=(200, 420))
    def flap(u, v):
        a = np.pi * (0.5 + 1.0 * (v - 0.5) * 0.92)
        r = 0.81 + 0.1 * u
        return r * np.cos(a), r * np.sin(a) + 0.02, 0.26 - 0.95 * u + 0.04 * np.sin(v * 21) * u
    neck = S.skin("Flap", "Cloth", flap, (0, 0.5, 1), np.linspace(0, 1, 9), 0.035, lambda u, v: 0.015 * np.sin(v * 40) * u, ["Cloth#2B2826~s1.5", "Cloth#46403B~s1.5", SACKING_DARK], lambda u, v: np.where((u > 0.94) | (np.minimum(v, 1 - v) < 0.03), 2, (dust(u, v) > 1.25).astype(int)), fine=(150, 260))
    return _on("Head", [cap, neck])


def raker_cuff():
    """Sleeves tied down at the wrist and black to the elbow, where the soot runs out into the linen."""
    def surf(u, v):
        x, y = _round(np.sin(2 * np.pi * v), 0.25), _round(np.cos(2 * np.pi * v), 0.25)
        w = np.interp(u, (0, 0.5, 0.82, 0.88, 1), (0.545, 0.56, 0.57, 0.545, 0.56))
        return w * x, w * y, 0.5 - 1.02 * u
    # it thins out upwards in blots and smears, thickest under the arm that leans on the mound
    soot = lambda u, v: np.clip((u - 0.06) / 0.62, 0, 1) + 0.42 * S.noise(u * 7, v * 13, 1.0, 3) + 0.2 * S.noise(u * 22, v * 40, 1.0, 5) + 0.12 * np.sin(2 * np.pi * 2 * v)
    crease = lambda u, v: np.sin(2 * np.pi * (4 * u + 0.35 * np.sin(2 * np.pi * 2 * v)))
    sleeve = S.skin("Sleeve", "Cloth", surf, (0, 0.5, 0.82, 0.88, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: 0.012 * crease(u, v), ["Cloth#2B2826~s1.5", "Cloth#57504A~s1.5", "Cloth#B8AA8A~s1.5"], lambda u, v: np.where(soot(u, v) < 0.3, 2, np.where(soot(u, v) < 0.62, 1, 0)), fine=(200, 360))
    tie = S.loop("Tie", "Cloth", lambda u: (0.58 * _round(np.sin(2 * np.pi * u), 0.25), 0.58 * _round(np.cos(2 * np.pi * u), 0.25), -0.39 + 0 * u), (0.035, 0.03), 16, 4, side=(0, 0, 1), square=4, families=[TWINE])
    return _on("LowerArm", [sleeve, tie])


def raker_belt():
    """The long apron, split to step over the mound; three empty sacks folded over the belt behind, a needle and twine to sew them shut."""
    sacks = [S.bar(f"Sack{k}", "Cloth", [(0.02 * k, 0.6 + 0.07 * k, 0.24), (0.02 * k, 0.76 + 0.06 * k, 0.1), (0.02 * k, 0.8 + 0.07 * k, -0.62 - 0.1 * (2 - k))], [(0.72 - 0.05 * k, 0.035)] * 3, side=(1, 0, 0), square=5, fine_family=(SACKING, SACKING_DARK, SACKING)[k]) for k in range(3)]
    ball = [S.turned("Twine", "Cloth", [(0, 0.17), (0.12, 0.12), (0.17, 0), (0.12, -0.12), (0, -0.17)], 10, at=(-0.7, -0.88, -0.2), fine_family=TWINE), _rod("Needle", (-0.95, -0.98, -0.06), (-0.46, -1.0, -0.32), 0.022, STEEL_PALE, "Bone", 5), _rod("TwineTie", (-0.68, -0.72, 0.1), (-0.7, -0.88, -0.1), 0.026, TWINE, "Cloth", 5)]
    return _on("LowerTorso", [_waist("Cloth#A89A7C~s1.4"), _coal_apron(1.85, 0.94, "Cloth#7A5A40~s0.8", True, 23), _belt("Belt", 0.12, "Leather#5E4030~s3~h0.6", "Leather#36261C~s4~h0.5", 0.13, 0.68), _buckle(0, 0.12, CAMP_IRON, -0.725), sacks, ball])


def billets():
    """An armful of split wood for the mound, lying across the arms. (0, 0, 0) under it, between the hands."""
    rng = np.random.default_rng(3)
    parts = []
    for k, (y, z) in enumerate(((-0.4, 0.17), (0.0, 0.16), (0.4, 0.18), (-0.2, 0.47), (0.22, 0.48))):
        long_, r, turn = rng.uniform(1.75, 2.0), 0.2, rng.uniform(0, 360)
        wood = [S.turned(f"Billet{k}", "Timber", [(0, long_), (r, long_), (r * 1.03, long_ - 0.05), (r * 1.03, 0.05 - long_), (r, -long_), (0, -long_)], 7, fine_family=(BARK, "Bone#7C5A42~r1.6~h0.8")[k % 2]),
                [S.turned(f"Cut{k}{s}", "Timber", [(0, 0.02), (r * 0.86, 0.02), (r * 0.86, -0.02)], 7, at=(0, 0, s * long_), rot=(0 if s > 0 else 180, 0, 0), fine_family=HEARTWOOD) for s in (-1, 1)]]
        parts.append(_moved(_moved(wood, (0, 0, 0), (0, 0, turn)), (rng.uniform(-0.12, 0.12), y, z), (0, 90, rng.uniform(-4, 4))))
    return _prop(parts)


def turf_sod():
    """A sod of turf, grass side up, roots and earth below. (0, 0, 0) under it, between the hands."""
    blade = lambda u, v: np.sin(u * 60 + 3 * np.sin(v * 31)) * np.sin(v * 70 + 2 * np.sin(u * 23))
    top = S.skin("Grass", "Cloth", lambda u, v: ((v - 0.5) * 1.75 * (1 + 0.03 * np.sin(u * 9)), (u - 0.5) * 1.15 * (1 + 0.04 * np.sin(v * 11)), 0.37 + 0.06 * np.sin(v * 5) * np.sin(u * 6) - 0.1 * np.maximum(np.abs(u - 0.5), np.abs(v - 0.5)) ** 3 * 8), np.linspace(0, 1, 5), np.linspace(0, 1, 6), 0.1, lambda u, v: 0.05 * blade(u, v), [TURF, TURF_DARK], lambda u, v: (blade(u, v) < -0.2).astype(int), fine=(150, 220))
    earth = _box("Earth", "Bone", (1.66, 1.06, 0.3), (0, 0, 0.17), EARTH)
    rng = np.random.default_rng(5)
    roots = [_rod(f"Root{k}", (x, y, 0.1), (x + rng.uniform(-0.1, 0.1), y + rng.uniform(-0.08, 0.02), -0.16 - rng.uniform(0, 0.16)), 0.018, "Cloth#B79A6C~s2", "Cloth", 4) for k, (x, y) in enumerate(((-0.6, -0.5), (-0.25, -0.52), (0.1, -0.5), (0.42, -0.52), (0.66, -0.46), (-0.8, 0.1), (0.8, 0.1)))]
    tufts = [_rod(f"Blade{k}", (x, y, 0.4), (x + rng.uniform(-0.08, 0.08), y + rng.uniform(-0.05, 0.05), 0.62 + rng.uniform(0, 0.12)), 0.024, (TURF, TURF_DARK)[k % 2], "Cloth", 4) for k, (x, y) in enumerate(rng.uniform((-0.75, -0.45), (0.75, 0.45), (16, 2)))]
    return _prop([top, earth, roots, tufts])


def coal_rake():
    """A long ash handle, a broad wooden head with blunt pegs, black to the elbow. (0, 0, 0) at the lower hand, the pegs at z = -3.0."""
    pegs = [S.bar(f"Peg{k}", "Bone", [(-0.75 + 0.25 * k, 0.02, -2.9), (-0.75 + 0.25 * k, -0.36, -2.98)], [(0.055, 0.055), (0.045, 0.045)], segs=5, fine_family=SOOT_DARK) for k in range(7)]
    return _prop([_rod("Handle", (0, 0, -2.9), (0, 0, 1.9), 0.078, "Cloth#C2915A~s0.8", segs=8), S.turned("Black", "Cloth", [(0.08, -1.7), (0.09, -1.76), (0.09, -2.88), (0.07, -2.9)], 8, fine_family=SOOT), _box("Head", "Timber", (1.9, 0.2, 0.22), (0, 0, -2.9), "Cloth#5A463A~s0.8"), pegs, [_rod(f"Brace{s}", (0, 0, -2.2), (0.55 * s, 0, -2.84), 0.045, SOOT, "Cloth", 5) for s in (-1, 1)]])


def coal_heap():
    """For the picture: a raked heap of charcoal and a full sack. (0, 0, 0) on the ground."""
    rng = np.random.default_rng(8)
    lumps = []
    for k in range(46):
        a, r = rng.uniform(0, 2 * np.pi), 0.95 * np.sqrt(rng.uniform())
        lumps.append(_box(f"Lump{k}", "Bone", (rng.uniform(0.22, 0.42), rng.uniform(0.16, 0.26), rng.uniform(0.14, 0.22)), (r * np.sin(a), 0.7 * r * np.cos(a), 0.08 + 0.52 * (1 - r) + rng.uniform(-0.03, 0.05)), (COAL, "Bone#3A3735~r0.9~h0.4")[k % 2], tuple(rng.uniform(-30, 30, 3))))
    mound = S.turned("Mound", "Bone", [(0, 0.5), (0.35, 0.42), (0.95, 0.02), (0, 0)], 11, fine_family=COAL)
    sack = _moved([_pouch("Sack", (0, 0, 0), 0.62, 0.95, "Cloth#B59E74~s2.2~h1")], (1.75, 0.35, 0.95))
    return _prop([lumps, mound, sack])


def _bee(name: str, at, turn=(0, 0, 0), size: float = 1.0) -> list:
    body = S.skin(name, "Bone", lambda u, v: ((r := size * 0.07 * np.sin(np.pi * np.clip(u, 0.02, 0.98)) ** 0.7) * np.sin(2 * np.pi * v), size * 0.24 * (u - 0.5), r * np.cos(2 * np.pi * v)), np.linspace(0, 1, 6), np.linspace(0, 1, 7), 0.0, None, ["Bone#E8A92E~r0.8~h0.2", "Bone#3A2A1C~r0.9~h0.2"], lambda u, v: ((u * 5 + 0.5) % 1 < 0.5).astype(int), fine=(40, 30))
    wings = [_box(f"{name}Wing{s}", "Bone", (0.15 * size, 0.08 * size, 0.012), (0.1 * s * size, 0.0, 0.07 * size), "Bone#F4F2E8~r0.4~h0", (0, -18 * s, 20 * s)) for s in (-1, 1)]
    return _moved([body, wings], at, turn)


def keeper_hat():
    """A hat wound of straw rope like a hive, with the hive's little door; the linen that closes round the face is rolled up, and falls behind."""
    rows = 9
    def surf(u, v):
        a = 2 * np.pi * v
        at = (0, 0.12, 0.3, 0.5, 0.7, 0.76, 1)
        r = np.interp(u, at, (0.01, 0.3, 0.56, 0.72, 0.78, 0.86, 1.2))
        z = np.interp(u, at, (1.36, 1.3, 1.06, 0.72, 0.36, 0.3, 0.2)) + 0.2 - 0.13 * r * np.cos(a)
        return r * np.sin(a), r * np.cos(a), z
    coil = lambda u, v: np.abs(np.sin(np.pi * (u * (rows + 3) + v)))
    tie = lambda u, v: np.abs((v * 26 + 0.5 * np.floor(u * (rows + 3) + v)) % 1 - 0.5) < 0.07
    door = lambda u, v: np.hypot((((v - 0.5) + 0.5) % 1 - 0.5) * 5.2, (u - 0.6) * 1.9) < 0.15
    hat = S.skin("Hat", "Cloth", surf, (0, 0.12, 0.3, 0.5, 0.7, 0.76, 1), np.linspace(0, 1, 23), 0.05, lambda u, v: 0.05 * coil(u, v) - 0.05 * door(u, v), [STRAW, STRAW_DARK, SOOT_DARK, STRAW_PALE], lambda u, v: np.where(door(u, v), 2, np.where(coil(u, v) < 0.3, 1, np.where(tie(u, v), 1, np.where(coil(u, v) > 0.93, 3, 0)))), fine=(300, 520))
    def veil(u, v):
        a = 2 * np.pi * (0.27 + 0.46 * v) + np.pi
        r = np.interp(u, (0, 0.3, 1), (0.98, 0.98, 1.08)) * (1 + 0.03 * np.cos(v * 9 * 2 * np.pi))
        return r * np.sin(a), 0.94 * r * np.cos(a), 0.36 - 1.4 * u
    line = lambda u, v: (np.abs(u - 0.9) < 0.03)
    cloth = S.skin("Veil", "Cloth", veil, (0, 0.3, 1), np.linspace(0, 1, 15), 0.025, None, [WASHED, HONEY_DARK], lambda u, v: line(u, v).astype(int), fine=(180, 360))
    roll = S.bar("Roll", "Cloth", [(1.0 * np.sin(a), -0.98 * np.cos(a), 0.36 + 0.13 * np.cos(a)) for a in np.linspace(-1.55, 1.55, 11)], [(0.075, 0.07)] * 11, side=(0, 0, 1), segs=6, square=2, fine_family=WASHED)
    ties = [_rod(f"Tie{k}", (1.0 * np.sin(a), -1.06 * np.cos(a), 0.55), (1.0 * np.sin(a), -1.05 * np.cos(a), 0.34), 0.028, HONEY_DARK, "Cloth", 5) for k, a in enumerate((-0.75, 0.75))]
    return _on("Head", [hat, cloth, roll, ties, _bee("BeeA", (-0.5, -0.6, 0.98), (50, 0, -35), 1.0), _bee("BeeB", (0.92, -0.3, 0.64), (10, 0, 60), 0.9)])


def keeper():
    """A bib of waxed linen, six cells of comb sewn on it in honey thread."""
    cells = [(0, 0)] + [(np.sin(t), np.cos(t)) for t in np.linspace(0, 2 * np.pi, 7)[:-1] + np.pi / 6]
    def comb(u, v):
        x, y = (v - 0.5) * 1.5, 0.02 - (1.3 * u - 0.6)
        out = np.zeros(np.broadcast(u, v).shape, int)
        for k, (a, b) in enumerate(cells):
            p, q = np.abs(x - 0.35 * a), np.abs(y - 0.35 * b)
            d = np.maximum(p * 0.866 + q * 0.5, q)
            d = np.maximum(q * 0.866 + p * 0.5, p)
            out = np.where(d < 0.125, 2 if k in (0, 2, 5) else 3, np.where(d < 0.172, 1, out))
        return out
    hem = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 1.3, np.minimum(v, 1 - v) * 1.5) < 0.05
    bib = S.skin("Bib", "Cloth", lambda u, v: ((v - 0.5) * 1.5, -0.575 + 0 * u, 0.42 - 1.3 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.04, lambda u, v: 0.014 * (comb(u, v) == 1) + 0.01 * hem(u, v), [WASHED, HONEY_DARK, "Cloth#E8B648~s1.5", "Cloth#F2DC9C~s1.5"], lambda u, v: np.where(hem(u, v), 1, comb(u, v)), fine=(320, 340))
    straps = [S.bar(f"Strap{s}", "Cloth", [(0.6 * s, -0.6, 0.38), (0.6 * s, -0.5, 0.86), (0.58 * s, 0, 0.88), (0.5 * s, 0.5, 0.86), (0.4 * s, 0.57, 0.66), (-0.6 * s, 0.575, -0.72)], [(0.07, 0.016)] * 6, side=(1, 0, 0), fine_family=HONEY_DARK, follow=True) for s in (-1, 1)]
    return _on("UpperTorso", [bib, straps, _bee("BeeC", (0.66, -0.66, 0.3), (80, 0, 25), 1.0)])


def keeper_belt():
    """A half apron; a jar of honey in a net of string, a cake of wax, a goose wing to brush the bees off gently."""
    edge = lambda u, v: np.minimum((1 - u) * 1.3, (0.5 - np.abs(v - 0.5)) * 1.8) < 0.055
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.3, lambda u: 0.88 + 0.08 * u, folds=0.03), (0, 0.35, 1), np.linspace(0, 1, 9), 0.04, lambda u, v: 0.01 * edge(u, v), [WASHED, HONEY_DARK], lambda u, v: edge(u, v).astype(int), fine=(220, 240))
    jar = [S.turned("Jar", "Bone", [(0, 0.2), (0.12, 0.2), (0.13, 0.12), (0.2, 0.05), (0.21, -0.2), (0.14, -0.27), (0, -0.27)], 12, at=(-0.66, -0.88, -0.34), fine_family=HONEY), S.turned("JarCloth", "Cloth", [(0, 0.05), (0.14, 0.04), (0.19, -0.05)], 10, at=(-0.66, -0.88, -0.11), fine_family="Cloth#C8583A~s1.5"),
           [_rod(f"Net{k}", (-0.66 + 0.21 * np.sin(a), -0.88 + 0.21 * np.cos(a), -0.52), (-0.66 + 0.05 * np.sin(a), -0.84 + 0.05 * np.cos(a), 0.08), 0.016, TWINE, "Cloth", 4) for k, a in enumerate(np.linspace(0, 2 * np.pi, 6)[:-1])]]
    wing = [S.bar(f"Feather{k}", "Cloth", [(0.62 + 0.03 * k, -0.76 - 0.02 * k, 0.16), (0.66 + 0.07 * k, -0.86 - 0.02 * k, -0.2), (0.66 + 0.13 * k, -0.86 - 0.02 * k, -0.62 + 0.09 * k)], [(0.03, 0.02), (0.075, 0.018), (0.025, 0.01)], side=(1, 0, 0), square=2, fine_family=("Cloth#F2F0E6~s2", "Cloth#CFCCBE~s2")[k % 2], smooth=1) for k in range(4)]
    wax = _box("Wax", "Bone", (0.3, 0.16, 0.24), (-0.2, -0.88, -0.02), WAX, (0, 6, 0))
    return _on("LowerTorso", [_waist(WASHED), apron, _belt("Belt", 0.12, "Leather#8A5E38~s3~h0.6", "Leather#54381F~s4~h0.5", 0.1, 0.68), _buckle(0.02, 0.12, y=-0.725), jar, wing, wax])


def smoke_pot():
    """A clay pot with holes in its lid and dry moss glowing in it; it only smokes. (0, 0, 0) in the fist on its wooden handle."""
    clay, dark = "Bone#B8683E~r1~h0.25", "Bone#7E4226~r1~h0.25"
    at = (0, -0.62, 0.02)
    pot = S.turned("Pot", "Bone", [(0, 0.2), (0.3, 0.2), (0.39, 0.02), (0.35, -0.24), (0.22, -0.36), (0, -0.36)], 14, at=at, fine_family=clay)
    lid = S.turned("Lid", "Bone", [(0, 0.5), (0.09, 0.48), (0.12, 0.4), (0.28, 0.3), (0.33, 0.2), (0.3, 0.16)], 14, at=at, fine_family=dark)
    holes = [S.stud((at[0] + 0.24 * np.sin(a), at[1] - 0.24 * np.cos(a), 0.36), 0.045, SOOT_DARK, 0) for a in np.linspace(0, 2 * np.pi, 7)[:-1]]
    return _prop([pot, lid, holes, _rod("Grip", (0, -0.28, 0), (0, 0.42, 0), 0.085, "Cloth#8E5E34~s0.8", segs=8)])


# --------------------------------------------------------------------------
# The old war's wood: a woman of Brewham brings the flowers, as her mother did and her grandmother before her
# --------------------------------------------------------------------------
INK_WOOL, INK_WOOL_DARK, CREAM_WOOL = "Cloth#39425F~s2~h1.1", "Cloth#262C44~s2~h1.1", "Cloth#EADFC6~s1.8"
DAISY, STEM = "Cloth#F4EFE2~s1.5", "Cloth#5E8A4A~s2"


def _bloom(name: str, at, family: str, r: float, rot=(0, 0, 0), eye: str = "Cloth#E0B040~s1.5") -> list:
    """A flower of one piece, five petals, its face along z."""
    a = np.radians(np.arange(5) * 72)
    petals = [_moved(S.turned(f"{name}{k}", "Cloth", [(0, 0.05 * r / 0.12), (0.5 * r, 0.03), (0.62 * r, 0), (0, -0.02)], 6, fine_family=family), (0.58 * r * np.cos(t), 0.58 * r * np.sin(t), 0.0), (0, 0, 0)) for k, t in enumerate(a)]
    return _moved([*petals, S.stud((0, 0, 0.03), 0.34 * r, eye, 0)], at, rot)


def flower_shawl():
    """Her grandmother's shawl: one stitched flower for every year somebody went. Three hands, three wools; the last row is not full yet."""
    FRONT, BACK, OPEN, WIDE, N = -0.42, -1.0, 0.045, 1.22, 34  # 34 + 34 + 22 flowers: the war ended 90 years ago
    # v runs along the hem in studs, not by angle: every flower is as wide as the next
    def surf(u, t):
        a = 2 * np.pi * (OPEN + (1 - 2 * OPEN) * t)
        out = np.interp(u, (0, 0.14, 0.3, 1), (0.5, 0.92, 1.13, WIDE))
        low = FRONT + (BACK - FRONT) * np.clip(-np.cos(a), 0, 1) ** 0.8
        z = np.where(u < 0.3, np.interp(u, (0, 0.14, 0.3), (0.98, 0.93, 0.7)), 0.7 + (low - 0.7) * (u - 0.3) / 0.7)
        deep = np.interp(u, (0, 0.14, 0.3, 1), (0.9, 0.68, 0.58, 0.68))
        fold = 1 + 0.035 * np.clip((u - 0.25) / 0.75, 0, 1) * np.cos(t * 8 * np.pi)
        return -out * fold * _round(np.sin(a), 0.5), -out * deep * fold * _round(np.cos(a), 0.5), z
    way = np.linspace(-1, 1, 8001)
    ts = 0.5 + 0.5 * np.sign(way) * np.abs(way) ** 3  # close steps at the middle of the back, where the square outline runs fastest
    x, y, _ = surf(np.ones_like(ts), ts)
    along = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))])
    even = along / along[-1]
    cell = along[-1] / N
    def paint(u, v):
        low = FRONT + (BACK - FRONT) * np.clip(-np.cos(2 * np.pi * (OPEN + (1 - 2 * OPEN) * np.interp(v, even, ts))), 0, 1) ** 0.8
        up, way = (1 - u) * (0.7 - low) / 0.7, v * N  # studs above the hem
        out = np.where(up < 0.075, np.where(np.abs((way * 3) % 1 - 0.5) > 0.3, 1, 0), np.where(np.abs(up - 0.1) < 0.014, 2, 0))
        for k, (at, room, color) in enumerate(((0.76, 0, 4), (0.51, 0, 5), (0.26, 6, 6))):  # room: the free cells each side of the middle of the back
            n = np.floor(way)
            sewn = np.abs(n + 0.5 - N / 2) > room
            dx, dy = (way % 1 - 0.5) * cell, up - at - 0.02 * np.sin(2.1 * n + k)
            r, t = np.hypot(dx, dy), np.arctan2(dy, dx)
            out = np.where(sewn & (r < 0.07 + 0.024 * np.cos(5 * t + 1.3 * n)), color, out)
            out = np.where(sewn & (r < 0.03), 3, out)
        return out
    colors = [INK_WOOL, INK_WOOL_DARK, CREAM_WOOL, "Cloth#E0B040~s1.5", "Cloth#A9A0A8~s1.8", "Cloth#C98468~s1.8", "Cloth#E8604A~s1.6"]
    shawl = S.skin("Shawl", "Cloth", lambda u, v: surf(u, np.interp(v, even, ts)), (0, 0.14, 0.3, 0.6, 1), np.interp(np.linspace(0, 1, 20), ts, even), 0.04, None, colors, paint, fine=(220, 640))
    # both ends drawn together under the pin
    ends = [S.bar(f"End{s}", "Cloth", [(0.98 * s, -0.53, 0.66), (0.86 * s, -0.7, 0.6), (0.54 * s, -0.8, 0.42), (0.2 * s, -0.87, 0.2), (0.05 * s, -0.88, 0.08), (0.13 * s, -0.86, -0.18), (0.2 * s, -0.84, -0.42)],
                  [(0.1, 0.015), (0.2, 0.04), (0.2, 0.045), (0.13, 0.05), (0.09, 0.05), (0.13, 0.04), (0.17, 0.028)], side=(0.45 * s, 0, 0.9), square=3, fine_family=(INK_WOOL, "Cloth#313956~s2~h1.1")[s > 0], smooth=1) for s in (-1, 1)]
    pin = [S.turned("Pin", "Bone", [(0, 0.05), (0.11, 0.03), (0.13, 0), (0, -0.05)], 9, at=(0, -0.96, 0.12), rot=(90, 0, 0), fine_family="Bone#C9A24A~r0.4~h0.15"), S.stud((0, -1.01, 0.12), 0.05, "Bone#F4EFE2~r0.6", 0)]
    return _on("UpperTorso", [shawl, ends, pin])


def flower_hair():
    """What was left of the bunch, over one ear."""
    a = np.radians(58)
    at = lambda z, out=0.0, turn=0.0: ((0.68 + out) * np.sin(a + turn), -(0.68 + out) * np.cos(a + turn), z)
    return _on("Head", [_bloom("Poppy", at(0.34), POPPY, 0.2, (90, 0, 58), SOOT_DARK), _bloom("Daisy", at(0.42, 0.0, -0.3), DAISY, 0.16, (90, 0, 41)), _bloom("Corn", at(0.24, 0.0, 0.3), CORNFLOWER, 0.15, (90, 0, 75), "Cloth#33497A~s1.5")])


def flower_skirt():
    """An oat-coloured Sunday skirt with a madder hem, damp and green at the knees from kneeling."""
    band = lambda u: (u > 0.86) & (u < 0.945)
    def paint(u, v):
        wave = np.abs(u - 0.9 - 0.016 * np.sin(2 * np.pi * v * 26)) < 0.008
        knees = np.exp(-(((v - 0.42) / 0.05) ** 2 + ((u - 0.55) / 0.1) ** 2)) + np.exp(-(((v - 0.58) / 0.05) ** 2 + ((u - 0.57) / 0.1) ** 2))
        stain = knees > 0.55 + 0.3 * np.sin(u * 40 + v * 50) * np.sin(v * 90)
        earth = knees > 0.92 + 0.25 * np.sin(u * 90 + 1) * np.sin(v * 170)
        return np.where(wave, 2, np.where(band(u), 1, np.where(stain, np.where(earth, 5, 3), np.where(np.abs((v * 23) % 1 - 0.5) > 0.47, 4, 0))))
    skirt = _skirt("Skirt", WAIST, (1.28, 1.1), 2.68, 7, ["Cloth#CDB98E~s1.6", MADDER, CREAM_WOOL, "Cloth#A3A068~s1.6", "Cloth#A8946A~s1.6", "Cloth#90794F~s1.6"], paint, lambda u, v: 0.012 * band(u), train=0.08)
    ribbon = [S.bar(f"Ribbon{k}", "Cloth", [(0.62, -0.72, 0.14), (0.62 + 0.05 * k, -0.84, -0.1), (0.66 + 0.1 * k, -0.9, -0.62 + 0.14 * k)], [(0.06, 0.025), (0.07, 0.02), (0.06, 0.012)], side=(1, 0, 0), square=3, fine_family=f) for k, f in enumerate((DAISY, POPPY, CORNFLOWER))]
    return _on("LowerTorso", [_waist(LINEN), skirt, _sash("Cloth#6E3A30~s1.6", 0.12, 0.1, WAISTBAND), ribbon])


def _bunch_of(n: int, spread_: float, tall: float, seed: int) -> list:
    out, colors = [], ((POPPY, SOOT_DARK), (DAISY, "Cloth#E0B040~s1.5"), (CORNFLOWER, "Cloth#33497A~s1.5"))
    for k in range(n):
        t, d = 2.4 * k + seed, spread_ * np.sqrt((k + 0.4) / n)
        x, y, z = d * np.cos(t), d * np.sin(t) * 0.8, tall - 0.9 * d * d + 0.05 * ((k * 7) % 3)
        out += _bloom(f"Bloom{k}", (x, y, z), colors[k % 3][0], (0.2, 0.17, 0.155)[k % 3], (58 * -y / max(spread_, 0.1), 58 * x / max(spread_, 0.1), 40 * k), colors[k % 3][1])
    return out


def flower_basket(full: bool = True):
    """The basket at its handle (0, 0, 0): red, white and blue flowers of the meadow heaped over the rim, two stems hanging out, and the new ribbon
    for the spear on the way. Empty, for the way home: a few leaves and one petal on its cloth."""
    down = 1.02
    rest = [_bunch_of(16, 0.56, 0.3, 1), *[_rod(f"Stem{k}", (x, -0.3, 0.05), (x * 1.5, -0.66, -0.12), 0.025, STEM, "Cloth", 5) for k, x in enumerate((-0.25, 0.1, 0.3))]] if full else [
        S.turned("Petal", "Cloth", [(0, 0.03), (0.09, 0)], 6, at=(0.2, -0.1, 0.08), fine_family=POPPY), *[_rod(f"Stem{k}", (x, 0.1 * k, 0.09), (x + 0.22, 0.12 * k - 0.14, 0.07), 0.025, STEM, "Cloth", 5) for k, x in enumerate((-0.3, 0.02))]]
    base = _moved([_basket(0.62, 0.46), S.turned("Lining", "Cloth", [(0, 0.05), (0.54, 0.02)], 12, squash=0.78, fine_family=STEM if full else LINEN), rest], (0, 0, -down), (0, 0, 0))
    spare = [S.bar("Spare", "Cloth", [(-0.2, -0.34, -down + 0.12), (-0.24, -0.52, -down + 0.06), (-0.22, -0.56, -down - 0.16), (-0.28, -0.52, -down - 0.42)], [(0.07, 0.015)] * 4, side=(1, 0, 0), square=3, fine_family=MADDER)] if full else []
    handle = S.bar("Handle", "Bone", [(-0.57, 0, -down - 0.04), (-0.52, 0, -0.36), (0, 0, 0), (0.52, 0, -0.36), (0.57, 0, -down - 0.04)], [(0.045, 0.035)] * 5, segs=5, square=2, fine_family=WICKER_DARK, smooth=1)
    return _prop([base, spare, handle])


def spear_ribbon():
    """The new ribbon as it sits on the shaft: wound twice, a knot in front (0, 0, 0 = the middle of the shaft), two long tails."""
    wound = [S.loop(f"Turn{k}", "Cloth", lambda u, k=k: (0.115 * np.cos(2 * np.pi * u), 0.115 * np.sin(2 * np.pi * u), 0.05 - 0.1 * k + 0.02 * np.sin(2 * np.pi * u)), (0.055, 0.02), 9, 4, side=(0, 0, 1), square=6, families=[MADDER]) for k in range(2)]
    tails = [S.bar(f"Tail{s}", "Cloth", [(0.02 * s, -0.13, 0), (0.12 * s, -0.17, -0.14), (0.1 * s, -0.13, -0.45), (0.19 * s, -0.16, -0.78 - 0.08 * s)], [(0.03, 0.03), (0.07, 0.016), (0.075, 0.014), (0.07, 0.01)], side=(1, 0, 0), square=3, fine_family=(MADDER, MADDER_DARK)[s > 0]) for s in (-1, 1)]
    return _prop([wound, tails, S.turned("Knot", "Cloth", [(0, 0.07), (0.075, 0), (0, -0.07)], 7, at=(0, -0.14, 0), fine_family=MADDER)])


def posy():
    """One bunch, tied with a white thread, held at the stems (0, 0, 0)."""
    stems = [_rod(f"Stem{k}", (0.07 * np.cos(a), 0.07 * np.sin(a), -0.42 + 0.05 * (k % 2)), (0.17 * np.cos(a + 0.5), 0.15 * np.sin(a + 0.5), 0.5), 0.026, STEM, "Cloth", 5) for k, a in enumerate(np.arange(7) * 0.9)]
    return _prop([stems, S.turned("Thread", "Cloth", [(0.06, 0.07), (0.12, 0.05), (0.12, -0.05), (0.06, -0.07)], 8, at=(0, 0, 0.16), fine_family=DAISY), _bunch_of(9, 0.3, 0.58, 2)])


WOODFOLK = {"NpcFoFlowerShawl": flower_shawl, "NpcFoFlowerHair": flower_hair, "NpcFoFlowerSkirt": flower_skirt, "NpcFoWomanScarf": wood_woman_scarf, "NpcFoWoman": wood_woman, "NpcFoWomanSkirt": wood_woman_skirt, "NpcFoBindHat": binder_hat, "NpcFoBind": binder, "NpcFoBindSkirt": binder_skirt, "NpcFoLoadHat": loader_hat, "NpcFoLoad": loader, "NpcFoLoadBelt": loader_belt,
            "NpcFoCoal": coal_neck, "NpcFoCoalUp": lambda: coal_neck(1.0), "NpcFoStackCap": stacker_cap, "NpcFoStack": stacker, "NpcFoStackBelt": stacker_belt, "NpcFoWatchScarf": watcher_scarf, "NpcFoWatch": watcher, "NpcFoWatchSkirt": watcher_skirt, "NpcFoRake": raker, "NpcFoRakeCap": raker_cap, "NpcFoRakeCuff": raker_cuff, "NpcFoRakeBelt": raker_belt,
            "NpcFoKeepHat": keeper_hat, "NpcFoKeep": keeper, "NpcFoKeepBelt": keeper_belt}
WOODFOLK_PROPS = {"PropFlowerBasket": flower_basket, "PropEmptyBasket": lambda: flower_basket(False), "PropSpearRibbon": spear_ribbon, "PropPosy": posy, "PropWoodStick": wood_stick, "PropWoodRagsA": lambda: wood_rags(0), "PropWoodRagsB": lambda: wood_rags(1), "PropSheaf": sheaf, "PropBillets": billets, "PropTurf": turf_sod, "PropCoalRake": coal_rake, "PropCoalHeap": coal_heap, "PropSmokePot": smoke_pot}

ITEMS = {**ASTORRE, **WOODFOLK, "NpcVillage": village_neck, "NpcVillageTwo": village_neck_two, "NpcVillageCuff": village_cuff, "NpcTi": timber_neck, "NpcTiSawCap": sawyer_cap, "NpcTiSaw": sawyer, "NpcTiSawBelt": sawyer_belt, "NpcTiSawBeltTwo": sawyer_belt_two, "NpcTiBandCap": sawyer_band, "NpcTiSawTwo": sawyer_two, "NpcTiPeelHat": barker_hat, "NpcTiPeel": barker, "NpcTiPeelApron": barker_apron,
         "NpcTiRoll": roller, "NpcTiRollBelt": roller_belt, "NpcTiCalk": calks, "NpcTiRaftHat": rafter_hat, "NpcTiRaft": rafter, "NpcTiRaftBelt": rafter_belt, "NpcTiCookCap": cook_hat, "NpcTiCook": cook, "NpcTiCookApron": cook_apron,
         "NpcTiForeHat": forewoman_hat, "NpcTiFore": forewoman, "NpcTiForeBelt": forewoman_belt,
         "NpcBayCord": bay_cord, "NpcBayScarf": bay_scarf, "NpcBay": bay_shawl, "NpcBaySkirt": bay_skirt, "NpcBayBelt": bay_belt,
         "NpcAuPad": au_band, "NpcAuTurnedPad": au_band_turned, "NpcAuBook": au_bookmaker, "NpcAuBookHat": au_bookmaker_hat, "NpcAuBookBelt": au_bookmaker_belt, "NpcAuBakerCap": au_baker_cap, "NpcAuBakerSkirt": au_baker_skirt,
         "NpcAuShop": au_shop, "NpcAuShopBelt": au_shop_belt, "NpcAuSweepCap": au_sweeper_cap, "NpcAuSweepBelt": au_sweeper_belt, "NpcAuSweep": au_sweeper, "NpcAuWatch": au_watch, "NpcAuWatchBelt": au_watch_belt, "NpcAuWatchHat": au_watch_hat, "NpcAuYoke": au_yoke, "NpcAuCarryBelt": au_carrier_belt, "NpcAuTraderCap": au_trader_hood, "NpcAuTrader": au_trader, "NpcAuTraderBelt": au_trader_belt,
         "NpcDairyScarf": dairy_scarf, "NpcDairySkirt": dairy_skirt, "NpcNeighbour": neighbour, "NpcNeighbourSkirt": neighbour_skirt, "NpcFarmhandHat": farmhand_hat, "NpcFarmhandBelt": farmhand_belt,
         "NpcFisherCap": fisher_cap, "NpcFisherBelt": fisher_belt, "NpcSameCap": same_cap, "NpcSameApron": same_apron, "NpcMarketScarf": market_scarf, "NpcMarketSkirt": market_skirt,
         "NpcTerrace": terrace, "NpcTerraceBelt": terrace_belt, "NpcStudent": student, "NpcStudentBelt": student_belt,
         "NpcCooper": cooper, "NpcHaldorGlove": closed_glove, "NpcCooperApron": cooper_apron, "NpcHopHat": hop_hat, "NpcHopSkirt": hop_skirt, "NpcBuyerSkirt": buyer_skirt, "NpcMaltCap": malt_cap, "NpcMaltApron": malt_apron, "NpcDrinkerHat": drinker_hat,
         "NpcWineApron": wine_apron, "NpcVineScarf": vine_veil, "NpcVineSkirt": vine_skirt, "NpcDusk": dusk_cape, "NpcDuskBelt": dusk_sash, "NpcDuskCap": dusk_comb, "NpcDuskSkirt": dusk_gown,
         "NpcMenderCap": mender_cap, "NpcMenderBelt": mender_belt, "NpcSlipApron": slip_apron, "NpcSouwesterHat": souwester,
         "NpcShepherd": shepherd, "NpcShepherdScarf": shepherd_hood, "NpcShepherdBelt": shepherd_belt,
         "NpcCaptainSkull": captain_skull, "NpcCaptainHat": captain_hat, "NpcCaptain": captain_coat, "NpcCaptainPad": captain_shoulder, "NpcCaptainCuff": captain_cuff, "NpcCaptainHand": captain_hand, "NpcCaptainSkirt": captain_skirts,
         "NpcDrinker": drinker_vest, "NpcSummerSkirt": summer_skirt, "NpcOilskin": oilskin, "NpcOilskinSkirt": oilskin_skirt, "NpcGuardHat": guard_hat, "NpcGuard": guard, "NpcSlip": slip_harness}
PROPS = {**ASTORRE_PROPS, **WOODFOLK_PROPS, "PropSawLog": saw_log, "PropPeelLog": peel_log, "PropRollLog": roll_log, "PropCookPot": cook_pot, "PropCampLadle": camp_ladle, "PropCampBowl": camp_bowl, "PropBarkStrip": bark_strip, "PropLogMark": log_mark, "PropCrossSaw": cross_saw, "PropBarkIron": bark_iron, "PropHookPole": hook_pole, "PropRaftPole": raft_pole, "PropMarkHammer": mark_hammer, "PropStool": stool, "PropWatchStaff": watch_staff, "PropSlate": slate_board, "PropChalk": chalk, "PropTray": bread_tray, "PropShutterPole": shutter_pole, "PropStreetBroom": street_broom, "PropSlungCask": slung_cask, "PropClothRoll": folded_cloth, "PropHaulRope": haul_rope, "PropHaulNet": haul_net, "PropHaulFish": haul_fish, "PropHaulCoil": haul_coil, "PropHaulTrail": haul_trail, "PropHaulPost": haul_post, "PropPole": pole, "PropTub": tub, "PropBarrel": barrel, "PropMallet": mallet, "PropBunch": bunch, "PropNet": net, "PropCrook": crook, "PropShopping": shopping, "PropCatch": catch, "PropGrapes": grapes, "PropHammer": hammer, "PropRake": rake, "PropBroom": broom, "PropPail": pail, "PropLoaf": loaf, "PropReading": reading}
UNIT_OF = {n: "Head" if n.endswith(("Cap", "Scarf", "Hat", "Skull")) else "UpperArm" if n.endswith("Pad") else "LowerArm" if n.endswith("Cuff") else "Hand" if n.endswith(("Hand", "Glove")) else "Foot" if n.endswith("Calk") else "LowerTorso" if n.endswith(("Apron", "Belt", "Skirt")) else "UpperTorso" for n in ITEMS}
ITEMS |= PROPS
MAP_SIZE = {name: 256 if name in PROPS else 512 for name in ITEMS}
S.CAGE_OF.update({n: 0.09 if u == "LowerTorso" else 0.05 for n, u in UNIT_OF.items()})
