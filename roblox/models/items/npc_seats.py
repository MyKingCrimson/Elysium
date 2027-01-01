"""The Inquisition's grey keep, the seven of the Sovereign Council, and the masons and carters of Lumengard.

Purpose: the Inquisition in grey without a colour, one mark (a narrow slit), everything counted by twelve; the council, one seat for each faith and
one for the Inquisition, each on a chair its own people made, so no two are alike; the masons who cut for the Wall and the carters who bring it there.
Rules: nothing is gold, a weapon or a lamp; nobody shows why the Inquisition fears one name; the Inquisition's highest chair has stood empty for forty years.
Dependencies: sculpt.py, npc_gear.py, npc_road.py, npc_villagers.py, npc_waystations.py, npc_camps.py. Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP, PROPS.
"""
from __future__ import annotations

import numpy as np

import npc_camps as C
import sculpt as S
from npc_camps import BLUE, BLUE_DARK, BLUE_PALE, BONE, CHAR, DUSK, DUSK_DARK, DUSK_PALE, FOAM, GREEN, GREEN_DARK, GREEN_PALE, HIDE, HIDE_DARK, HIDE_PALE, IRON, IRON_DARK, LINEN, LINEN_DARK, RED, RED_DARK, ROPE, SILVER, SLATE, SLATE_CUT, SLATE_DARK, TEAL, TEAL_DARK, WHITE, WHITE_DARK, WOOD, WOOD_DARK, _patch, _stole
import npc_gear
from npc_gear import PART, _drop, _on, _round
from npc_road import _belt
from npc_villagers import WAIST, WAISTBAND, _sash, _waist
from npc_waystations import _box, _buckle, _cape, _edge, _moved, _prop, _rod, _vest

WORKSHOP = S
MUD_PALE = "Cloth#8F8574~s2~h0.8"
GREY, GREY_DARK, GREY_PALE = "Cloth#767A80~s1.5~h0.2", "Cloth#464A51~s1.5~h0.2", "Cloth#ABAFB4~s1.5~h0.2"
ASH, STONE, STONE_DARK, LIME = "Cloth#8E8D8B~s1.8", "Bone#B9B4A8~r1.4~h0.5", "Bone#8F8A80~r1.4~h0.5", "Bone#E6E2D8~r1.5~h0.6"


SEATED = [False]  # while a robe is being made for somebody who sits


def _lap(x, y, z):
    """Cloth over somebody who sits: it rises over the thighs, sinks between them, turns round the knee and falls in folds; what is behind stays on the seat."""
    x, y, z = np.broadcast_arrays(*(np.asarray(n, float) for n in (x, y, z)))
    along = np.clip(0.16 - z, 0, None)
    ahead = np.clip((0.3 - y) / 0.62, 0, 1)
    ahead = ahead * ahead * (3 - 2 * ahead)
    top, bend = 0.92, 0.42  # how far the thigh is level, how round the knee is
    turn = np.clip((along - top) / bend, 0, np.pi / 2)
    fall = np.clip(along - top - bend * np.pi / 2, 0, None)
    out = np.minimum(along, top) + bend * np.sin(turn)
    down = bend * (1 - np.cos(turn)) + fall
    level = 0.16 + 0.26 * np.clip(along / 0.25, 0, 1)
    dip = np.exp(-(x / 0.24) ** 2) * np.clip(along / 0.5, 0, 1)
    side = np.clip((np.abs(x) - 0.78) / 0.32, 0, 1) ** 2
    narrow = np.clip(x, -1.06, 1.06) * (1 - 0.07 * np.clip(fall, 0, 1))
    folds = 0.075 * np.sin(np.abs(x) * 11.5 - 0.6) * np.clip(fall / 0.5, 0, 1)
    front = narrow, -0.5 - out + (0.03 * dip - 0.19) * np.clip(down / 0.4, 0, 1) + 0.08 * side * np.clip(fall / 0.4, 0, 1) + folds, level - down - 0.2 * dip * np.clip(1 - down / 0.6, 0, 1) - 0.16 * side * np.clip(1 - down / 0.6, 0, 1)
    rest = np.clip(along / 0.5, 0, 1)
    behind = x + (np.clip(x, -0.88, 0.88) - x) * rest, y + (np.clip(y, -0.55, 0.3) - y) * rest, np.where(z < -0.5, -0.5 + (z + 0.5) * 0.06, z)
    return tuple(b + (f - b) * ahead for f, b in zip(front, behind))


def _skirt(*args, **kwargs):
    if SEATED[0]:
        if kwargs.get("relief") or len(args) > 7:  # fine pleats would stand up along the bend
            args = list(args)
            lift = args[7] if len(args) > 7 else kwargs.pop("relief")
            args[7:8] = [lambda u, v: 0.35 * lift(u, v)] if len(args) > 7 else []
            if len(args) <= 7:
                kwargs["relief"] = lambda u, v: 0.35 * lift(u, v)
        kwargs |= {"rows": (0, 0.05, 0.12, 0.24, 0.35, 0.42, 0.5, 0.58, 0.72, 0.86, 1), "bend": _lap}
    return npc_gear._skirt(*args, **kwargs)


def _sat(make):
    """The same robe on somebody who sits all day."""
    def seated():
        SEATED[0] = True
        try:
            parts = make()
        finally:
            SEATED[0] = False
        size = np.array(PART["LowerTorso"])

        def hang(co):  # what is sewn or tied to the front goes along; belts stay
            at = co * size
            return np.where(at[:, 2:] > -0.06, co, np.stack(_lap(*at.T), 1) / size)
        S.warp([o for o in parts if not o.name.startswith(("Skirt", "Robe", "Coat", "Tail"))], hang)
        return parts
    seated.__doc__ = f"{make.__doc__ or ''} Made to sit in."
    return seated


def _slit(x, z):
    """The Inquisition's mark: a shut door with one narrow slit."""
    square = np.maximum(np.abs(x), np.abs(z))
    return ((square > 0.7) & (square < 0.86)) | ((np.abs(x) < 0.09) & (np.abs(z) < 0.46))


def _neck(families, high: float = 0.1, thick: float = 0.07, dip: float = 0.2, relief=None, region=None) -> list:
    ring = lambda u: (0.68 * np.sin(2 * np.pi * u), 0.07 - 0.65 * np.cos(2 * np.pi * u), 0.9 - dip * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    return S.loop("Neck", "Cloth", ring, (high, thick), 14, 5, side=(0, 0, 1), relief=relief, families=families, region=region)


def _stand(families, high: float, gap: float = 0.24, flare: float = 0.12, paint=None) -> list:
    """A collar that stands up behind and beside the head, open in front so mouth and chin stay free."""
    def front_open(u, v):  # v runs from the right front edge behind the head to the left one
        a = np.pi * gap + (2 * np.pi - 2 * np.pi * gap) * v
        r = 0.66 + flare * (1 - u)
        return -r * np.sin(a), 0.06 - r * 0.92 * np.cos(a), 0.86 + high * (1 - u) * (0.45 + 0.55 * np.clip(np.sin(np.pi * v), 0, 1))
    paint = paint or (lambda u, v: ((u < 0.12) | (np.minimum(v, 1 - v) < 0.03)).astype(int))
    return S.skin("Collar", "Cloth", front_open, (0, 0.5, 1), np.linspace(0, 1, 17), 0.05, lambda u, v: 0.012 * (paint(u, v) > 0), families, paint, fine=(110, 380))


def _clasps(count: int, top: float, step: float, x: float = 0.0, y: float = -0.6, slope: float = 0.0) -> list:
    """Short iron bars, one above the other."""
    return [[S.bar(f"Clasp{k}", "Iron", [(x - 0.13, y - slope * k, top - step * k), (x + 0.13, y - slope * k, top - step * k)], [(0.028, 0.022)] * 2, segs=6, square=4, fine_family=IRON), S.stud((x + 0.13, y - 0.02 - slope * k, top - step * k), 0.036, SILVER, 0)] for k in range(count)]


# --------------------------------------------------------------------------
# The Inquisition
# --------------------------------------------------------------------------
def initiate():
    """Undyed grey, a strip front and back with the slit on it. She was chosen for what she never says aloud."""
    strip = lambda s: S.skin(f"Strip{s}", "Cloth", lambda u, v: (s * -(v - 0.5) * 1.04 * -1, s * (0.58 + 0.05 * u), 0.8 - 1.55 * u), (0, 0.5, 1), (0, 0.5, 1), 0.035, lambda u, v: 0.01 * _slit((v - 0.5) * 3.4, (0.34 - u) * 5) * (s < 0), [GREY_PALE, GREY_DARK], lambda u, v: np.where((s < 0) & _slit((v - 0.5) * 3.4, (0.34 - u) * 5) | (np.abs(v - 0.5) > 0.46), 1, 0), fine=(200, 150))
    over = [S.bar(f"Over{s}", "Cloth", [(0.4 * s, -0.6, 0.72), (0.42 * s, -0.5, 0.86), (0.44 * s, 0, 0.88), (0.42 * s, 0.5, 0.86), (0.4 * s, 0.6, 0.72)], [(0.14, 0.022)] * 5, side=(1, 0, 0), fine_family=GREY_PALE, follow=True) for s in (-1, 1)]
    return _on("UpperTorso", [strip(-1), strip(1), over, _neck([GREY_DARK], 0.07, 0.05)])


def initiate_skirt():
    """The strips fall on to the shins over a plain grey skirt; a cord with twelve knots, worn smooth already."""
    front = lambda v: (np.abs(v - 0.5) < 0.115) | (np.abs(v - 0.5) > 0.4)
    line = lambda u, v: (np.abs(np.abs(v - 0.5) - 0.115) < 0.006) | (np.abs(np.abs(v - 0.5) - 0.4) < 0.006)
    skirt = _skirt("Skirt", WAIST, (1.18, 0.98), 2.6, 5, [GREY, GREY_PALE, GREY_DARK], lambda u, v: np.where(line(u, v) | (u > 0.965), 2, front(v).astype(int)), lambda u, v: 0.018 * front(v), train=0.06)
    at = lambda t: (0.5 + 0.08 * np.sin(4 * t), -0.76 - 0.16 * t, 0.08 - 1.3 * t)
    cord = S.bar("Cord", "Cloth", [at(t) for t in np.linspace(0, 1, 6)], [(0.024, 0.024)] * 6, segs=5, square=2, fine_family=GREY_DARK)
    knots = [S.turned(f"Knot{k}", "Iron", [(0, 0.045), (0.052, 0), (0, -0.045)], 6, at=at(t), fine_family=IRON) for k, t in enumerate(np.linspace(0.08, 1, 12))]
    return _on("LowerTorso", [_waist(GREY), skirt, _sash(GREY_DARK, 0.12, 0.07, WAISTBAND), cord, knots])


def agent():
    """A travelling cape that shows no dust because it is the colour of it, and a flat case for reports with two seals."""
    edge = lambda u, v: _edge(u, v) < 0.035
    cape = _cape("Cape", [GREY, GREY_DARK, GREY_PALE], -0.5, -0.8, 0.13, lambda u, v: np.where(edge(u, v), 1, np.where(_slit((v - 0.5) * 14, (0.55 - u) * 4), 2, 0)), lambda u, v: 0.012 * edge(u, v), 1.22, 4)
    strap = S.bar("Strap", "Leather", [(-0.56, -0.46, 0.92), (-0.4, -0.66, 0.6), (0.3, -0.68, -0.1), (1.0, -0.55, -0.6), (1.06, 0.2, -0.6), (0.98, 0.9, -0.55)], [(0.07, 0.016)] * 6, side=(0.4, 0, 0.9), fine_family="Leather#36383C~s3~h0.2")
    case = [_box("Case", "Leather", (0.86, 0.2, 0.66), (0.72, 0.98, -0.7), "Leather#36383C~s3~h0.2"), _box("Flap", "Leather", (0.9, 0.23, 0.3), (0.72, 0.98, -0.52), "Leather#54575C~s3~h0.2")]
    seals = [S.turned(f"Seal{s}", "Bone", [(0, 0.03), (0.09, 0.02), (0.09, -0.02), (0, -0.03)], 8, at=(0.72 + 0.24 * s, 1.11, -0.66), rot=(90, 0, 0), fine_family="Bone#C9C9C6~r0.8~h0.2") for s in (-1, 1)]
    return _on("UpperTorso", [cape, _stand([GREY_DARK, GREY_PALE], 0.3, 0.3), strap, case, seals])


def agent_belt():
    """Coat skirts cut to walk in, a register on a chain."""
    slit = lambda u, v: np.abs(v - 0.5) < 0.008 + 0.05 * np.clip(u - 0.1, 0, 1)
    tail = _skirt("Tail", (1.05, 0.575), (1.18, 0.86), 1.9, 4, [GREY, GREY_DARK], lambda u, v: (slit(u, v) | (u > 0.955)).astype(int), lambda u, v: -0.03 * slit(u, v))
    book = [_box("Book", "Leather", (0.4, 0.12, 0.5), (-0.64, -0.82, -0.36), "Leather#54575C~s3~h0.2"), _box("Pages", "Bone", (0.36, 0.13, 0.44), (-0.61, -0.82, -0.36), "Bone#DAD6CC~r1.3~h0.15"), _box("Lock", "Iron", (0.1, 0.16, 0.1), (-0.45, -0.82, -0.36), IRON)]
    chain = [S.loop(f"Link{k}", "Iron", lambda u, k=k: (-0.72 + 0.03 * (k % 2) + 0.04 * np.sin(2 * np.pi * u), -0.78 + 0 * u, 0.04 - 0.09 * k + 0.06 * np.cos(2 * np.pi * u)), (0.014, 0.014), 7, 4, families=[IRON]) for k in range(3)]
    return _on("LowerTorso", [_waist(GREY), tail, _belt("Belt", 0.1, "Leather#36383C~s3~h0.2", GREY_DARK, 0.1, 0.62), _buckle(0, 0.1, IRON, -0.67), book, chain])


def inquisitor():
    """A coat shut with twelve clasps from the throat down, always done up in the same order. The cape sits like a lid."""
    edge = lambda u, v: _edge(u, v) < 0.05
    seam = lambda u, v: (np.abs(v - 0.5) < 0.008)
    chest = _vest([GREY_DARK, "Cloth#2B2E34~s1.5~h0.2"], relief=lambda u, v: 0.012 * seam(u, v), region=lambda u, v: seam(u, v).astype(int))
    cape = _cape("Lid", [GREY, GREY_DARK], 0.34, 0.1, 0.08, lambda u, v: edge(u, v).astype(int), lambda u, v: 0.018 * edge(u, v), 1.24, 1)
    return _on("UpperTorso", [chest, cape, _stand([GREY_DARK, GREY_PALE], 0.42, 0.28, 0.08), _clasps(6, 0.4, 0.21, 0, -0.62)])


def inquisitor_skirt():
    """The coat goes on to the ankles, and so do the clasps; the hem has been in ash."""
    ash = lambda u, v: u > 0.9 + 0.05 * np.sin(v * 31) * np.sin(v * 11) + 0.04 * S.noise(v * 70, u * 30, 1.0, 4)
    open_ = lambda u, v: np.abs(v - 0.5) < 0.006
    coat = _skirt("Coat", (1.06, 0.58), (1.22, 1.0), 2.62, 4, [GREY_DARK, "Cloth#2B2E34~s1.5~h0.2", GREY_PALE], lambda u, v: np.where(ash(u, v), 2, open_(u, v).astype(int)), lambda u, v: -0.014 * open_(u, v), train=0.1)
    return _on("LowerTorso", [_waist(GREY_DARK), coat, _sash(GREY, 0.12, 0.1), _clasps(6, -0.12, 0.21, 0, -0.74, 0.03)])


def burner():
    """Hide over the shoulders, wetted before the work; the list of those handed over today is pinned under the strap."""
    edge = lambda u, v: _edge(u, v) < 0.05
    spark = lambda u, v: S.noise(v * 46, u * 20, 1.0, 3) > 1.0
    yoke = _cape("Yoke", ["Cloth#62666B~s2~h0.2", "Cloth#3A3D42~s2~h0.2", "Cloth#26282B~s2~h0.2"], 0.0, -0.3, 0.06, lambda u, v: np.where(edge(u, v), 1, np.where(spark(u, v), 2, 0)), lambda u, v: 0.014 * edge(u, v), 1.22, 2)
    lines = lambda u, v: (np.abs((u * 9) % 1 - 0.5) < 0.16) & (np.abs(v - 0.5) < 0.38) & (S.noise(v * 12, np.floor(u * 9) * 4, 1.0, 5) > 0.35)
    paper = S.skin("List", "Cloth", lambda u, v: (0.4 + (v - 0.5) * 0.42, -0.79 - 0.05 * np.sin(u * 2.4), 0.32 - 0.62 * u), (0, 0.5, 1), (0, 1), 0.015, None, ["Cloth#D8D4CA~s0.8", GREY_DARK], lambda u, v: lines(u, v).astype(int), fine=(130, 90))
    pin = S.stud((0.4, -0.81, 0.26), 0.05, IRON, 0)
    cloth_ = _neck([GREY_PALE, GREY], 0.12, 0.09, 0.26, lambda u, v: 0.02 * np.sin(2 * np.pi * (2 * v + 5 * u)))
    return _on("UpperTorso", [yoke, cloth_, paper, pin])


def burner_apron():
    """An apron to the ankles, white with ash at the foot."""
    edge = lambda u, v: np.minimum((1 - u) * 1.8, (0.5 - np.abs(v - 0.5)) * 1.8) < 0.045
    ash = lambda u, v: S.noise(v * 40, u * 26, 1.0, 9) < 1.35 * np.clip((u - 0.5) / 0.5, 0, 1)
    char = lambda u, v: S.noise(v * 15, u * 12, 1.0, 21) > 1.12
    apron = S.skin("Apron", "Leather", _drop(0.14, 2.6, lambda u: 0.98 + 0.12 * u, folds=0.03), (0, 0.35, 1), np.linspace(0, 1, 9), 0.055, lambda u, v: 0.014 * edge(u, v), ["Cloth#62666B~s2~h0.2", "Cloth#3A3D42~s2~h0.2", "Cloth#C4C5C6~s2.2~h0.2", "Cloth#26282B~s2~h0.2"], lambda u, v: np.where(edge(u, v), 1, np.where(ash(u, v), 2, np.where(char(u, v), 3, 0))), fine=(280, 240))
    beads = [S.turned(f"Bead{k}", "Iron", [(0, 0.05), (0.055, 0), (0, -0.05)], 6, at=(-0.76 + 0.05 * k, -0.82, 0.02 - 0.32 * np.sin(np.pi * k / 11)), fine_family=IRON) for k in range(12)]
    return _on("LowerTorso", [_waist(GREY_DARK), apron, _belt("Belt", 0.12, "Leather#36383C~s3~h0.2", GREY_DARK, 0.12, 0.7), beads])


def burner_glove():
    """Hide mittens to the elbow, blackened in the palm."""
    ring = C._arm_ring
    def surf(u, v):
        x, y, _ = ring(0, np.interp(u, (0, 0.08, 1), (0.64, 0.66, 0.555)))(-v)
        return x, y, np.interp(u, (0, 1), (0.3, -0.54))
    cuff = S.skin("Mitten", "Leather", surf, (0, 0.08, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: 0.012 * (u < 0.1), ["Cloth#62666B~s2~h0.2", "Cloth#3A3D42~s2~h0.2"], lambda u, v: ((u < 0.1) | (np.abs(u - 0.55) < 0.02)).astype(int), fine=(130, 300))
    return _on("LowerArm", [cuff])


def trainer():
    """She trains every cleric who stands on the Wall: a stiff short mantle in three grey steps, one for each time she has buried a class."""
    step = lambda u: np.clip(np.floor((u - 0.16) * 3.6), 0, 2).astype(int)
    line = lambda u: np.abs(((u - 0.16) * 3.6) % 1 - 0.0) < 0.06
    mantle = _cape("Mantle", [GREY_DARK, GREY, GREY_PALE, "Cloth#2B2E34~s1.5~h0.2"], -0.3, -0.6, 0.03, lambda u, v: np.where(line(u) & (u > 0.2), 3, step(u) + (0 * v).astype(int)), lambda u, v: 0.05 * (((u - 0.16) * 3.6) % 1) * (u > 0.16), 1.26, 2)
    return _on("UpperTorso", [mantle, _stand([GREY_DARK, GREY_PALE], 0.26, 0.3, 0.06), _patch("Slit", (0, -0.87, -0.02), 0.2, GREY_DARK, GREY_PALE, _slit, -0.02)])


def trainer_skirt():
    """Dark grey, twelve pleats, twelve buttons."""
    pleat = lambda v: np.abs((v * 12) % 1 - 0.5)
    skirt = _skirt("Skirt", WAIST, (1.25, 1.06), 2.68, 6, [GREY_DARK, "Cloth#2B2E34~s1.5~h0.2", GREY], lambda u, v: np.where(np.abs(u - 0.9) < 0.012, 2, (pleat(v) > 0.46).astype(int)), lambda u, v: 0.05 * (0.5 - pleat(v)) * np.clip(u * 4, 0, 1), train=0.1)
    return _on("LowerTorso", [_waist(GREY_DARK), skirt, _sash(GREY_PALE, 0.12, 0.1, WAISTBAND)])


# --------------------------------------------------------------------------
# The Sovereign Council: seven seats, no two alike
# --------------------------------------------------------------------------
def seat_noon():
    """White, pleated like an organ, and seven small bells on the hem that everybody hears before he speaks."""
    pleat = lambda v: np.abs((v * 26) % 1 - 0.5) * 2
    mantle = _cape("Mantle", [WHITE, WHITE_DARK, SLATE_DARK], -0.5, -0.85, 0.03, lambda u, v: np.where((np.abs(u - 0.9) < 0.02), 2, np.where(pleat(v) < 0.16, 1, 0)), lambda u, v: 0.06 * (pleat(v) - 0.5) * np.clip((u - 0.15) * 4, 0, 1), 1.3, 2)
    fan = lambda u, v: np.where(np.abs((v * 15) % 1 - 0.5) > 0.42, 1, np.where(u < 0.1, 2, 0))
    bells = []
    for k in range(7):
        a = 2 * np.pi * (0.07 + 0.86 * k / 6)
        behind = max(0.0, -np.cos(a)) ** 0.8
        bells += S.turned(f"Bell{k}", "Bone", [(0, 0.1), (0.05, 0.08), (0.075, -0.03), (0.11, -0.1), (0, -0.09)], 8, at=(-1.31 * float(_round(np.sin(a), 0.5)), -0.92 * float(_round(np.cos(a), 0.5)), -0.62 - 0.35 * behind), fine_family=SILVER)
    return _on("UpperTorso", [mantle, _stand([WHITE, WHITE_DARK, SLATE_DARK], 0.62, 0.36, 0.34, fan), bells])


def seat_noon_skirt():
    pleat = lambda v: np.abs((v * 40) % 1 - 0.5) * 2
    skirt = _skirt("Robe", (1.06, 0.58), (1.27, 1.1), 2.72, 5, [WHITE, WHITE_DARK, SLATE_DARK], lambda u, v: np.where((np.abs(u - 0.9) < 0.02) | (np.abs(u - 0.95) < 0.006), 2, (pleat(v) < 0.15).astype(int)), lambda u, v: 0.03 * (pleat(v) - 0.5) * np.clip(u * 5, 0, 1), train=0.1)
    return _on("LowerTorso", [_waist(WHITE), skirt, _sash(SLATE_DARK, 0.12, 0.1)])


def seat_flame():
    """A mantle made for somebody broader, two generations ago: taken up at the shoulders with iron pins, the old scorch marks left in."""
    burnt = lambda v: 0.84 - 0.13 * np.abs(np.sin(v * 29)) - 0.05 * np.sin(v * 13)
    mantle = _cape("Mantle", [RED, CHAR, "Cloth#C8683A~s1.6", RED_DARK], -0.72, -1.0, 0.1, lambda u, v: np.where(np.abs(u - burnt(v)) < 0.016, 2, np.where(u > burnt(v), 1, np.where(np.abs(np.abs(v - 0.5) - 0.23) < 0.012, 3, 0))), lambda u, v: 0.06 * np.exp(-((np.abs(v - 0.5) - 0.23) / 0.02) ** 2), 1.32, 5)
    pins = [_rod(f"Pin{s}", (0.86 * s, -0.42, 0.86), (1.12 * s, -0.66, 0.4), 0.035, IRON, "Iron", 5) for s in (-1, 1)]
    return _on("UpperTorso", [mantle, _stand([RED, RED_DARK], 0.36, 0.34, 0.2), pins, _patch("Flame", (0, -0.62, 0.14), 0.3, CHAR, "Cloth#D07A44~s1.6", C._flame)])


def seat_flame_skirt():
    """Ash-grey wool, kiln bricks for a pattern."""
    row = lambda u: np.floor(u * 16)
    brick = lambda u, v: (np.abs((u * 16) % 1 - 0.5) > 0.44) | (np.abs((v * 24 + 0.5 * (row(u) % 2)) % 1 - 0.5) > 0.47)
    skirt = _skirt("Skirt", WAIST, (1.27, 1.08), 2.66, 7, [CHAR, RED_DARK, RED], lambda u, v: np.where(u < 0.66, 0, np.where(brick(u, v), 0, 1 + ((np.floor(v * 24 + 0.5 * (row(u) % 2)) * 5 + row(u)) % 3 == 0))), lambda u, v: 0.012 * ((u > 0.66) & ~brick(u, v)), train=0.1)
    return _on("LowerTorso", [_waist(CHAR), skirt, _belt("Belt", 0.1, HIDE_DARK, CHAR, 0.14, 0.66), _buckle(0, 0.1, IRON, -0.72)])


def seat_way():
    """He has not unpacked: the blanket roll stays on his back at the table. The wheel that shuts his cloak is turned from an axle."""
    mud = lambda u, v: S.noise(v * 18, u * 8, 1.0, 7) > 1.25 - 0.75 * np.clip((u - 0.6) / 0.4, 0, 1)
    cloak = _cape("Cloak", [BLUE, BLUE_DARK, "Cloth#77705F~s1.8"], -0.75, -1.0, 0.1, lambda u, v: np.where(_edge(u, v) < 0.035, 1, np.where(mud(u, v) & (u > 0.55), 2, 0)), lambda u, v: 0.014 * (_edge(u, v) < 0.035), 1.25, 5)
    r = 0.26
    clasp = [S.loop("Rim", "Timber", lambda u: (r * np.sin(2 * np.pi * u), -0.78 + 0 * u, 0.36 + r * np.cos(2 * np.pi * u)), (0.05, 0.05), 16, 5, families=[WOOD])] + [_rod(f"Spoke{k}", (-r * np.sin(a), -0.78, 0.36 - r * np.cos(a)), (r * np.sin(a), -0.78, 0.36 + r * np.cos(a)), 0.028, WOOD, segs=5) for k, a in enumerate((0.2, 1.25, 2.3))]
    roll = [S.bar("Roll", "Cloth", [(-1.0, 1.16, 0.42), (1.0, 1.16, 0.42)], [(0.3, 0.3)] * 2, side=(0, 1, 0), segs=9, square=2, fine_family="Cloth#8E8468~s2"), [S.loop(f"Tie{s}", "Leather", lambda u, s=s: (0.6 * s + 0 * u, 1.16 + 0.32 * np.sin(2 * np.pi * u), 0.42 + 0.32 * np.cos(2 * np.pi * u)), (0.06, 0.025), 12, 4, side=(1, 0, 0), square=4, families=[HIDE_DARK]) for s in (-1, 1)]]
    return _on("UpperTorso", [cloak, _neck([BLUE_DARK], 0.13, 0.1), clasp, roll])


def seat_way_belt():
    """Two pairs of soles at the belt: one worn through, one new."""
    tail = _skirt("Tail", (1.05, 0.575), (1.18, 0.86), 1.75, 4, [BLUE_DARK, BLUE], lambda u, v: ((u > 0.95) | (np.abs(v - 0.5) < 0.01)).astype(int))
    sole = lambda name, x, fam: S.bar(name, "Leather", [(x, -0.82, 0.04), (x, -0.86, -0.3), (x, -0.88, -0.62)], [(0.12, 0.03), (0.1, 0.03), (0.15, 0.03)], side=(1, 0, 0), segs=8, square=3, fine_family=fam)
    return _on("LowerTorso", [_waist(BLUE_DARK), tail, _belt("Belt", 0.1, HIDE, HIDE_DARK, 0.13, 0.62), _buckle(0, 0.1, IRON, -0.67), [] if SEATED[0] else [sole("Old", 0.5, "Leather#5E4630~s3~h0.8"), sole("New", 0.76, HIDE_PALE)]])


def seat_root():
    """Summer leaves on one shoulder, winter leaves on the other; round her neck a living willow that is watered before every session."""
    cape = C._leaves("Leaves", (15, 18, 21, 24, 26), -0.55, -1.0, [GREEN, GREEN_DARK, GREEN_PALE, "Cloth#8C7A40~s1.6"])
    ring = lambda k: (lambda u: ((0.86 + 0.04 * k) * np.sin(2 * np.pi * u), 0.1 - (0.74 + 0.03 * k) * np.cos(2 * np.pi * u), 0.84 + 0.1 * k * np.cos(4 * np.pi * u + k) - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2))
    willow = [S.loop(f"Withe{k}", "Timber", ring(k), (0.045, 0.045), 22, 5, families=[(WOOD_DARK, "Cloth#7A6A3E~s0.9", WOOD)[k]]) for k in range(3)]
    sprigs = []
    for k in range(9):
        a = 2 * np.pi * (0.14 + 0.09 * k)
        x, y = 0.96 * np.sin(a), 0.1 - 0.84 * np.cos(a)
        sprigs += S.bar(f"Sprig{k}", "Cloth", [(x, y, 0.88), (x * 1.13, y * 1.13, 1.08), (x * 1.2, y * 1.2, 1.32)], [(0.03, 0.012), (0.1, 0.014), (0.01, 0.01)], side=(float(np.cos(a)), float(np.sin(a)), 0), square=3, fine_family=(GREEN_PALE, GREEN)[k % 2])
    return _on("UpperTorso", [cape, willow, sprigs])


def seat_root_skirt():
    """Bark-brown wool with roots worked up from the hem."""
    def roots(u, v):
        hit = np.zeros(np.broadcast(u, v).shape, bool)
        for k in range(9):
            centre = (k + 0.5) / 9 + 0.02 * np.sin(u * 17 + 3 * k)
            hit |= (np.abs(v - centre - 0.03 * (u - 0.5) * (-1) ** k) < 0.004 + 0.010 * np.clip(u - 0.45, 0, 1)) & (u > 0.45 + 0.05 * (k % 3))
            hit |= (np.abs(v - centre - 0.09 * (u - 0.7) * (-1) ** k) < 0.004) & (u > 0.7)
        return hit
    skirt = _skirt("Skirt", WAIST, (1.27, 1.1), 2.68, 7, ["Cloth#6A573E~s1.8", GREEN_PALE, "Cloth#46382A~s1.8"], lambda u, v: np.where(roots(u, v), 1, np.where(u > 0.965, 2, 0)), lambda u, v: 0.02 * roots(u, v), train=0.12)
    return _on("LowerTorso", [_waist("Cloth#6A573E~s1.8"), skirt, _sash(GREEN_DARK, 0.12, 0.1, WAISTBAND)])


def seat_door():
    """A deep cowl laid back, and two strips to the floor with every name of the last eleven days. He reads them before anybody may vote."""
    cowl = _cape("Cowl", [DUSK_DARK, DUSK, "Cloth#6A5480~s1.6"], -0.2, -0.75, 0.07, lambda u, v: np.where(_edge(u, v) < 0.05, 2, 0), lambda u, v: 0.05 * np.sin(2 * np.pi * (u * 3.2)) * np.clip(1 - u, 0, 1), 1.22, 3)
    hood = _neck([DUSK_DARK, "Cloth#6A5480~s1.6"], 0.2, 0.16, 0.36, lambda u, v: 0.03 * np.sin(2 * np.pi * (2 * v + 2 * u)), lambda u, v: (np.abs(v - 0.02) < 0.04).astype(int))
    def paint(u, w):
        row = np.floor(u * 44)
        name = (u > 0.44) & (np.abs((u * 44) % 1 - 0.5) < 0.24) & (np.abs(w + 0.08) < 0.5 + 0.2 * np.sin(row * 2.3)) & (np.abs((w * 5 + row * 0.37) % 1 - 0.5) < 0.34)
        return np.where(name, 1, np.where(np.abs(w) > 0.9, 2, 0))
    return _on("UpperTorso", [cowl, hood, _stole([DUSK, "Cloth#CFC8D6~s1.5", DUSK_PALE], 0.25, -1.1, paint, 0.16)])


def seat_door_skirt():
    door = lambda u, v: C._m_door(((v * 11) % 1 - 0.5) * 3.4, (0.82 - u) / 0.1)
    skirt = _skirt("Robe", (1.06, 0.58), (1.25, 1.08), 2.72, 5, [DUSK_DARK, "Cloth#6A5480~s1.6"], lambda u, v: (door(u, v) | (np.abs(u - 0.94) < 0.007)).astype(int), lambda u, v: 0.01 * door(u, v), train=0.12)
    return _on("LowerTorso", [_waist(DUSK_DARK), skirt, _sash("Cloth#6A5480~s1.6", 0.12, 0.08)])


def seat_tide():
    """Shoulders of overlapping shell, a harbour rope for a chain of office; the float on it is from the first boat she lost."""
    def scale(u, v):
        row = np.floor(u * 7)
        x = (v * 26 + 0.5 * (row % 2)) % 1 - 0.5
        return np.hypot(x, ((u * 7) % 1 - 0.1) * 0.62) , row
    mantle = _cape("Scales", [TEAL, FOAM, TEAL_DARK], -0.45, -0.85, 0.09, lambda u, v: np.where((scale(u, v)[0] > 0.43) & (scale(u, v)[0] < 0.52), 1, np.where(scale(u, v)[0] >= 0.52, 2, 0)), lambda u, v: 0.05 * ((u * 7) % 1) * (scale(u, v)[0] < 0.5), 1.28, 2)
    line = lambda t: (0.72 * t, -0.8 + 0.12 * t * t, 0.62 - 0.72 * (1 - np.abs(t) ** 2.2))
    rope = S.bar("Rope", "Cloth", [line(t) for t in np.linspace(-1, 1, 11)], [(0.06, 0.06)] * 11, segs=6, square=2, twist=14, fine_family=ROPE)
    float_ = S.turned("Float", "Bone", [(0, 0.2), (0.12, 0.17), (0.17, 0), (0.12, -0.17), (0, -0.2)], 10, at=(0, -0.86, -0.3), fine_family="Bone#A8604A~r0.9~h0.3")
    knots = [S.turned(f"Knot{s}", "Cloth", [(0, 0.11), (0.11, 0.06), (0.11, -0.06), (0, -0.11)], 8, at=line(0.55 * s), rot=(0, 40 * s, 0), fine_family=ROPE) for s in (-1, 1)]
    return _on("UpperTorso", [mantle, _stand([TEAL_DARK, FOAM], 0.34, 0.32, 0.2), rope, knots, float_])


def seat_tide_skirt():
    wave = lambda u, v, k: np.abs(u - k - 0.03 * np.abs(np.sin(v * 2 * np.pi * 7 + 5 * k))) < 0.012
    foam = lambda u, v: np.any([wave(u, v, k) for k in (0.5, 0.64, 0.78, 0.9)], axis=0)
    skirt = _skirt("Skirt", WAIST, (1.27, 1.1), 2.68, 7, [TEAL_DARK, FOAM, TEAL], lambda u, v: np.where(foam(u, v), 1, np.where(u > 0.78, 2, 0)), lambda u, v: 0.02 * foam(u, v), train=0.12)
    return _on("LowerTorso", [_waist(TEAL_DARK), skirt, _sash(ROPE, 0.12, 0.12, WAISTBAND)])


def seat_grey():
    """No mark, no edge, no second colour. Twelve clasps in two rows, and the slit, small, where others wear their god."""
    chest = _vest([GREY, GREY_DARK], relief=lambda u, v: 0.02 * (np.abs(v - 0.5) < 0.11), region=lambda u, v: (np.abs(np.abs(v - 0.5) - 0.11) < 0.005).astype(int))
    pads = [S.skin(f"Pad{s}", "Cloth", lambda u, v, s=s: (s * (0.52 + 0.6 * (v if s > 0 else 1 - v)), -0.62 * np.cos(np.pi * u) * 1.0, 0.84 + 0.1 * np.sin(np.pi * np.clip(u, 0, 1)) ** 0.5 - 0.02 * (v if s > 0 else 1 - v)), np.linspace(0, 1, 9), (0, 0.5, 1), 0.07, lambda u, v: 0.012 * (np.minimum(np.minimum(u, 1 - u) * 2, np.minimum(v, 1 - v)) < 0.06), [GREY, GREY_DARK], lambda u, v: (np.minimum(np.minimum(u, 1 - u) * 2, np.minimum(v, 1 - v)) < 0.06).astype(int), fine=(180, 120)) for s in (-1, 1)]
    clasps = [_moved(_clasps(6, 0.44, 0.21, 0, -0.62), (x, 0, 0)) for x in (-0.3, 0.3)]
    return _on("UpperTorso", [chest, pads, _stand([GREY_DARK, GREY], 0.3, 0.3, 0.04), clasps, _patch("Slit", (0, -0.6, 0.36), 0.13, GREY_DARK, GREY_PALE, _slit)])


def seat_grey_skirt():
    coat = _skirt("Coat", (1.06, 0.58), (1.2, 0.98), 2.6, 4, [GREY, GREY_DARK], lambda u, v: ((np.abs(np.abs(v - 0.5) - 0.06) < 0.004) | (u > 0.97)).astype(int), train=0.06)
    return _on("LowerTorso", [_waist(GREY), coat, _sash(GREY_DARK, 0.12, 0.09)])


# --------------------------------------------------------------------------
# Masons and carters
# --------------------------------------------------------------------------
def master():
    """Hide over the shoulders with a plumb line down the front: she measures the day against it, not the sun. Seven lead tallies, one per camp."""
    edge = lambda u, v: _edge(u, v) < 0.05
    yoke = _cape("Yoke", [HIDE, HIDE_DARK], 0.2, -0.1, 0.05, lambda u, v: edge(u, v).astype(int), lambda u, v: 0.014 * edge(u, v), 1.2, 2)
    line = _rod("Line", (0.0, -0.76, 0.56), (0.0, -0.82, -0.3), 0.014, LINEN, "Cloth", 4)
    bob = S.turned("Bob", "Iron", [(0, 0.12), (0.05, 0.1), (0.1, 0.02), (0.08, -0.08), (0, -0.24)], 9, at=(0, -0.83, -0.4), fine_family=SILVER)
    square = [_box("Long", "Iron", (0.09, 0.03, 0.9), (-0.56, -0.7, -0.18), IRON, (0, 8, 0)), _box("Short", "Iron", (0.5, 0.03, 0.09), (-0.28, -0.7, -0.62), IRON, (0, 8, 0))]
    return _on("UpperTorso", [yoke, _neck([LINEN_DARK], 0.09, 0.07), line, bob, square])


def master_apron():
    """A split apron of thick hide, stone dust in the grain, tallies on the belt in the camps' six colours and one grey."""
    edge = lambda u, v: np.minimum((1 - u) * 1.8, (0.5 - np.abs(v - 0.5)) * 1.8) < 0.05
    slit = lambda u, v: (np.abs(v - 0.5) < 0.008) & (u > 0.3)
    dust = lambda u, v: S.noise(v * 14, u * 10, 1.0, 31) > 0.95
    apron = S.skin("Apron", "Leather", _drop(0.12, 1.95, lambda u: 0.94 + 0.08 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.055, lambda u, v: 0.014 * edge(u, v) - 0.02 * slit(u, v), [HIDE, HIDE_DARK, "Leather#A79A86~s3~h0.8"], lambda u, v: np.where(edge(u, v) | slit(u, v), 1, np.where(dust(u, v), 2, 0)), fine=(240, 240))
    tags = [S.bar(f"Tally{k}", "Cloth", [(-0.66 + 0.22 * k, -0.77, 0.02), (-0.66 + 0.22 * k, -0.81, -0.32)], [(0.07, 0.014)] * 2, side=(1, 0, 0), square=8, fine_family=f) for k, f in enumerate((WHITE, RED, BLUE, GREEN, DUSK, TEAL, GREY))]
    return _on("LowerTorso", [_waist(LINEN_DARK), apron, _belt("Belt", 0.1, HIDE_DARK, CHAR, 0.13, 0.69), _buckle(0, 0.1, IRON, -0.75), tags])


def cap():
    """A mason's square cap, folded from sized linen; the fold keeps dust out of the eyes."""
    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, (0, 0.3, 0.42, 0.9, 1), (0.02, 0.66, 0.76, 0.78, 0.76))
        k = np.interp(u, (0, 0.3, 1), (0.5, 0.55, 0.85))
        return r * _round(np.sin(a), k), r * _round(np.cos(a), k) + 0.03, np.interp(u, (0, 0.3, 0.42, 0.9, 1), (0.9, 0.88, 0.8, 0.34, 0.27))
    fold = lambda u, v: (np.abs(u - 0.7) < 0.02) | (u > 0.97) | (np.abs((v * 4 + 0.5) % 1 - 0.5) < 0.012)
    dust = lambda u, v: S.noise(v * 20, u * 9, 1.0, 3) > 1.05
    return _on("Head", [S.skin("Cap", "Cloth", surf, (0, 0.3, 0.42, 0.9, 1), np.linspace(0, 1, 21), 0.045, lambda u, v: 0.018 * fold(u, v) + 0.02 * (u > 0.7), [LINEN, LINEN_DARK, "Cloth#EDE8DC~s1.8"], lambda u, v: np.where(fold(u, v), 1, np.where(dust(u, v), 2, 0)), fine=(160, 440))])


def lime():
    """Sacking tied over both shoulders, stiff with lime."""
    splash = lambda u, v: S.noise(v * 20, u * 8, 1.0, 13) > 1.15 - 0.5 * u
    cape = _cape("Sacking", ["Cloth#B29B72~s2~h0.9", "Cloth#8C7753~s2~h0.9", "Cloth#EAE6DC~s2.2~h1"], 0.0, -0.45, 0.09, lambda u, v: np.where(splash(u, v), 2, (np.abs((u * 34) % 1 - 0.5) > 0.42).astype(int)), lambda u, v: 0.02 * splash(u, v), 1.2, 4)
    return _on("UpperTorso", [cape, _neck([ROPE], 0.06, 0.06, 0.24, lambda u, v: 0.014 * np.sin(2 * np.pi * (2 * v + 26 * u)))])


def lime_apron():
    """Oiled cloth, more lime than cloth by now."""
    line = lambda v: 0.35 + 0.1 * np.sin(v * 17) + 0.08 * np.sin(v * 41)
    white = lambda u, v: (u > line(v)) & (S.noise(v * 24, u * 14, 1.0, 8) > 0.4) | (S.noise(v * 30, u * 20, 1.0, 2) > 1.2)
    edge = lambda u, v: np.minimum((1 - u) * 1.8, (0.5 - np.abs(v - 0.5)) * 1.8) < 0.045
    apron = S.skin("Apron", "Cloth", _drop(0.12, 2.3, lambda u: 0.96 + 0.08 * u, folds=0.03), (0, 0.35, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: 0.012 * edge(u, v) + 0.016 * white(u, v), ["Cloth#7C6E58~s1.4~h0.6", "Cloth#54493A~s1.4~h0.6", "Cloth#EAE6DC~s2.2~h1"], lambda u, v: np.where(white(u, v), 2, edge(u, v).astype(int)), fine=(280, 260))
    return _on("LowerTorso", [_waist("Cloth#7C6E58~s1.4~h0.6"), apron, _sash(ROPE, 0.12, 0.1)])


def driver():
    """A coat with three capes against the rain on the war road, the wheel on the collar tab, a strap of seven coloured ribbons: one from each gate he may drive through."""
    tier = lambda u: ((u - 0.2) * 3.75) % 1
    capes = _cape("Capes", ["Cloth#6E5B44~s1.7", "Cloth#46392A~s1.7", BLUE], -0.55, -0.85, 0.05, lambda u, v: np.where((tier(u) > 0.9) & (u > 0.2), 2, np.where((tier(u) < 0.12) & (u > 0.25), 1, 0)), lambda u, v: 0.075 * tier(u) * (u > 0.2), 1.25, 3)
    ribbons = [S.bar(f"Ribbon{k}", "Cloth", [(-0.66 + 0.09 * k, -0.86, 0.42 - 0.02 * k), (-0.66 + 0.09 * k, -0.9, 0.14 - 0.02 * k)], [(0.04, 0.012)] * 2, side=(1, 0, 0), square=8, fine_family=f) for k, f in enumerate((WHITE, RED, BLUE_PALE, GREEN_PALE, DUSK, TEAL, GREY_PALE))]
    return _on("UpperTorso", [capes, _stand([BLUE_DARK, BLUE_PALE], 0.24, 0.32, 0.08), ribbons])


def driver_hat():
    """A felt hat, its brim turned down behind for the rain and up in front for the road."""
    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, (0, 0.22, 0.42, 0.5, 1), (0.01, 0.5, 0.74, 0.79, 1.22))
        z = np.interp(u, (0, 0.22, 0.42, 0.5, 1), (0.92, 0.9, 0.62, 0.46, 0.44)) + np.clip((u - 0.5) * 2, 0, 1) ** 1.3 * np.where(np.cos(a) < 0, 0.2 * -np.cos(a), -0.2 * np.cos(a))
        return r * np.sin(a), r * np.cos(a) + 0.03, z
    hat = S.skin("Hat", "Cloth", surf, (0, 0.22, 0.42, 0.5, 0.75, 1), np.linspace(0, 1, 23), 0.05, lambda u, v: 0.012 * (u > 0.96), ["Cloth#5A4B3A~s1.8", "Cloth#3C3126~s1.8"], lambda u, v: ((u > 0.96) | (S.noise(v * 20, u * 9, 1.0, 4) > 1.1)).astype(int), fine=(180, 460))
    band = S.loop("Band", "Cloth", lambda u: (0.8 * np.sin(2 * np.pi * u), 0.03 + 0.8 * np.cos(2 * np.pi * u), 0.52 + 0 * u), (0.07, 0.025), 18, 4, side=(0, 0, 1), square=4, families=[BLUE])
    return _on("Head", [hat, band])


def loader():
    """A quilted pad that takes the sacks, and a hood of sacking laid back; chalk marks for every sack since noon."""
    quilt = lambda u, v: np.minimum(np.abs((u * 6 + v * 5) % 1 - 0.5), np.abs((u * 6 - v * 5) % 1 - 0.5)) < 0.05
    pad = S.skin("Pad", "Cloth", lambda u, v: (-(0.36 + 0.82 * v), np.interp(u, (0, 0.24, 0.5, 0.76, 1), (-0.72, -0.62, 0, 0.62, 0.72)), np.interp(u, (0, 0.24, 0.5, 0.76, 1), (0.05, 0.84, 1.0, 0.84, 0.05)) - 0.1 * v ** 2), np.linspace(0, 1, 9), (0, 0.33, 0.66, 1), 0.13, lambda u, v: -0.03 * quilt(u, v), ["Cloth#A98F66~s1.6", "Cloth#7A6444~s1.6"], lambda u, v: quilt(u, v).astype(int), fine=(220, 140))
    hood = _neck(["Cloth#8F7A5A~s2~h0.9", "Cloth#6B5A42~s2~h0.9"], 0.15, 0.12, 0.3, lambda u, v: 0.03 * np.sin(2 * np.pi * (2 * v + 3 * u)), lambda u, v: (np.sin(2 * np.pi * (2 * v + 3 * u)) < -0.6).astype(int))
    strokes = [S.bar(f"Chalk{k}", "Bone", [(0.3 + 0.1 * k, -0.585, 0.3), (0.32 + 0.1 * k, -0.585, 0.04)], [(0.02, 0.008)] * 2, side=(1, 0, 0), square=4, fine_family="Cloth#EDE8DC~s1.2") for k in range(4)] + [S.bar("Across", "Bone", [(0.24, -0.59, 0.08), (0.7, -0.59, 0.27)], [(0.02, 0.008)] * 2, side=(0, 0, 1), square=4, fine_family="Cloth#EDE8DC~s1.2")]
    strap = S.bar("Strap", "Leather", [(-0.6, -0.72, 0.2), (0.1, -0.6, -0.2), (0.96, -0.5, -0.55), (1.03, 0, -0.6), (0.96, 0.5, -0.55), (0.1, 0.6, -0.2), (-0.6, 0.72, 0.2)], [(0.06, 0.015)] * 7, side=(0.3, 0, 1), fine_family=HIDE_DARK, follow=True)
    return _on("UpperTorso", [pad, hood, strokes, strap])


def runner():
    """A child's satchel twice too large, tags in seven colours hanging out of it."""
    strap = S.bar("Strap", "Leather", [(-0.5, 0, 0.88), (-0.48, -0.5, 0.84), (0.1, -0.62, 0.05), (0.9, -0.5, -0.7), (1.05, 0, -0.8), (0.9, 0.5, -0.7), (0.1, 0.6, 0.05), (-0.48, 0.5, 0.84), (-0.5, 0, 0.88)], [(0.08, 0.016)] * 9, side=(0.5, 0, 0.8), fine_family=HIDE_DARK, follow=True)
    bag = [_box("Bag", "Leather", (0.34, 1.1, 0.9), (1.24, -0.05, -1.15), HIDE), _box("Flap", "Leather", (0.38, 1.14, 0.4), (1.24, -0.05, -0.86), HIDE_DARK)]
    tags = [S.bar(f"Tag{k}", "Cloth", [(-0.34 + 0.15 * k, -0.66, 0.5 - 0.17 * k), (-0.35 + 0.15 * k, -0.7, 0.14 - 0.17 * k)], [(0.062, 0.014)] * 2, side=(1, 0, 0), square=8, fine_family=f) for k, f in enumerate((WHITE, RED, BLUE_PALE, GREEN_PALE, DUSK, TEAL, GREY_PALE))]
    return _on("UpperTorso", [strap, bag, tags, _neck([BLUE, BLUE_PALE], 0.1, 0.08, 0.22, None, lambda u, v: (np.abs((u * 20) % 1 - 0.5) > 0.4).astype(int))])


ITEMS = {"NpcInInit": initiate, "NpcInInitSkirt": initiate_skirt, "NpcInAgent": agent, "NpcInAgentBelt": agent_belt, "NpcInCoat": inquisitor, "NpcInCoatSkirt": inquisitor_skirt, "NpcInBurn": burner, "NpcInBurnApron": burner_apron, "NpcInBurnCuff": burner_glove, "NpcInTrain": trainer, "NpcInTrainSkirt": trainer_skirt,
         "NpcCoNoon": seat_noon, "NpcCoNoonSkirt": seat_noon_skirt, "NpcCoFlame": seat_flame, "NpcCoFlameSkirt": seat_flame_skirt, "NpcCoWay": seat_way, "NpcCoWayBelt": seat_way_belt, "NpcCoRoot": seat_root, "NpcCoRootSkirt": seat_root_skirt,
         "NpcCoDoor": seat_door, "NpcCoDoorSkirt": seat_door_skirt, "NpcCoTide": seat_tide, "NpcCoTideSkirt": seat_tide_skirt, "NpcCoGrey": seat_grey, "NpcCoGreySkirt": seat_grey_skirt,
         "NpcCoNoonSit": _sat(seat_noon_skirt), "NpcCoFlameSit": _sat(seat_flame_skirt), "NpcCoWaySit": _sat(seat_way_belt), "NpcCoRootSit": _sat(seat_root_skirt), "NpcCoDoorSit": _sat(seat_door_skirt), "NpcCoTideSit": _sat(seat_tide_skirt), "NpcCoGreySit": _sat(seat_grey_skirt),
         "NpcMaMaster": master, "NpcMaMasterApron": master_apron, "NpcMaCap": cap, "NpcMaLime": lime, "NpcMaLimeApron": lime_apron, "NpcCaDriver": driver, "NpcCaDriverHat": driver_hat, "NpcCaLoad": loader, "NpcCaRun": runner}


ITEMS |= {"NpcMaShoe": C._soiled(npc_gear.shoe, C.LIME_DUST, MUD_PALE, 0.42), "NpcMaShin": C._soiled(C.shin_wrap, C.LIME_DUST, "Cloth#A39B8A~s2~h0.8", 0.7), "NpcMaWrapCuff": C._soiled(C.wrap_cuff, C.LIME_DUST, C.LIME_DUST, 0.45), "NpcMaWoolCuff": C._soiled(C._sleeve("Cloth#8B7C68~s1.8", "Cloth#695C4C~s1.8", RED_DARK), C.LIME_DUST, C.LIME_DUST, 0.4), "NpcMaMitten": C._soiled(C.mitten, C.LIME_DUST, C.LIME_DUST, 0.2)}
ITEMS["NpcMaMasterApron"] = C._soiled(master_apron, C.LIME_DUST, "Cloth#A39B8A~s2~h0.8", 0.8)
ITEMS["NpcMaMaster"] = C._soiled(master, C.LIME_DUST, C.LIME_DUST, 0.12, 7, 0.4)
ITEMS["NpcMaCap"] = C._soiled(cap, C.LIME_DUST, C.LIME_DUST, 0.0, 7, 0.5)
ITEMS["NpcCaDriver"] = C._soiled(driver, reach=0.3)
ITEMS["NpcCoWayBelt"], ITEMS["NpcCoWaySit"] = C._soiled(seat_way_belt, reach=0.45), C._soiled(_sat(seat_way_belt), reach=0.35)


# --------------------------------------------------------------------------
# What they hold, and the seven chairs. A chair's (0, 0, 0) = the middle of the seat's top; the floor is 1.5 below; its back is at +y.
# --------------------------------------------------------------------------
def hourglass():
    """Sand for one prayer. (0, 0, 0) = its middle."""
    glass = S.turned("Glass", "Bone", [(0, 0.4), (0.24, 0.4), (0.25, 0.26), (0.05, 0.02), (0.05, -0.02), (0.25, -0.26), (0.24, -0.4), (0, -0.4)], 12, fine_family="Bone#B9BDBC~r0.3~h0.1")
    ends = [S.turned(f"End{s}", "Timber", [(0, 0.05), (0.34, 0.05), (0.34, -0.05), (0, -0.05)], 10, at=(0, 0, 0.44 * s), fine_family="Cloth#4A4846~s0.9") for s in (-1, 1)]
    posts = [_rod(f"Post{k}", (0.28 * np.cos(a), 0.28 * np.sin(a), -0.42), (0.28 * np.cos(a), 0.28 * np.sin(a), 0.42), 0.032, IRON, "Iron", 5) for k, a in enumerate((0.5, 2.6, 4.7))]
    return _prop([glass, ends, posts])


def reports():
    """A stack of sealed reports, tied crosswise."""
    sheets = [_box(f"Sheet{k}", "Bone", (0.98 - 0.03 * (k % 3), 0.72, 0.09), (0.02 * (k % 2), 0.01 * (k % 3), -0.3 + 0.1 * k), ("Bone#DAD6CC~r1.3~h0.15", "Bone#C3BFB6~r1.3~h0.15")[k % 2], (0, 0, (-3, 2, 4, -2, 1)[k % 5])) for k in range(6)]
    ties = [_box("TieA", "Cloth", (0.06, 0.78, 0.63), (0, 0, -0.05), GREY_DARK), _box("TieB", "Cloth", (1.03, 0.06, 0.63), (0, 0, -0.05), GREY_DARK)]
    return _prop([sheets, ties, S.turned("Seal", "Bone", [(0, 0.03), (0.12, 0.02), (0.12, -0.02), (0, -0.03)], 9, at=(0, 0, 0.29), fine_family="Bone#77777A~r0.8~h0.2")])


def ash_hook():
    """A long iron rake with one bent tooth, for turning what has to burn through. (0, 0, 0) = the middle of its shaft, upright."""
    shaft = _rod("Shaft", (0, 0, 2.5), (0, 0, -2.4), 0.06, IRON_DARK, "Iron", 6)
    hook = S.bar("Hook", "Iron", [(0, 0, -2.3), (0, -0.05, -2.62), (0, -0.3, -2.74), (0, -0.56, -2.6)], [(0.07, 0.05), (0.08, 0.05), (0.07, 0.045), (0.03, 0.02)], side=(1, 0, 0), segs=6, square=3, fine_family=IRON)
    return _prop([shaft, hook, S.loop("Eye", "Iron", lambda u: (0.13 * np.sin(2 * np.pi * u), 0 * u, 2.6 + 0.13 * np.cos(2 * np.pi * u)), (0.035, 0.035), 10, 5, families=[IRON])])


def plan():
    """The plan of one course of the Wall, held open between two hands."""
    lines = lambda u, v: ((np.abs((u * 7) % 1 - 0.5) > 0.44) | (np.abs((v * 9 + 0.5 * (np.floor(u * 7) % 2)) % 1 - 0.5) > 0.46)) & (u > 0.14) & (u < 0.86) & (v > 0.06) & (v < 0.94)
    sheet = lambda s: S.skin(f"Sheet{s}", "Cloth", lambda u, v: (s * -(v - 0.5) * 1.5, -0.02 * s - 0.08 * np.cos((v - 0.5) * 2.6), 0.45 - 0.9 * u), (0, 1), np.linspace(0, 1, 7), 0.0, None, ["Cloth#E2D8BE~s0.8", "Cloth#5A5F6E~s0.8"], lambda u, v: (lines(u, v) & (s > 0)).astype(int), fine=(170, 220))
    return _prop([sheet(1), sheet(-1), [_rod(f"Roll{s}", (0.78 * s, 0, -0.5), (0.78 * s, 0, 0.5), 0.07, "Cloth#CFC4A6~s0.8", "Cloth", 7) for s in (-1, 1)]])


def block():
    """A block for the Wall on two bearers, one edge already dressed. (0, 0, 0) = the middle of its top."""
    chips = [_box(f"Chip{k}", "Bone", (0.2, 0.14, 0.09), (-1.3 + 0.35 * k, -1.0 - 0.13 * (k % 3), -2.4), STONE, (10 * k, 14, 37 * k)) for k in range(8)]
    tooth = lambda u, v: np.where(v > 0.86, 0.0, 0.045 * S.noise(v * 26, u * 14, 1.0, 3))
    face = S.skin("Face", "Bone", lambda u, v: ((v - 0.5) * 2.2, -0.66 + 0 * u, 0 - 1.15 * u), (0, 1), np.linspace(0, 1, 3), 0.0, tooth, [STONE, STONE_DARK], lambda u, v: ((S.noise(v * 26, u * 14, 1.0, 3) < 0.5) & (v < 0.86)).astype(int), fine=(160, 260))
    body = _box("Block", "Bone", (2.2, 1.3, 1.15), (0, 0, -0.575), STONE)
    mark = S.bar("Line", "Cloth", [(-1.05, -0.52, 0.008), (1.05, -0.52, 0.008)], [(0.02, 0.006)] * 2, side=(0, 1, 0), square=4, fine_family="Cloth#8E3A2A~s1")
    legs = [_box(f"Bearer{s}", "Timber", (0.34, 1.5, 1.3), (0.75 * s, 0, -1.8), WOOD_DARK) for s in (-1, 1)]
    return _prop([body, face, mark, legs, chips])


def lime_tub():
    """A trough of mortar. (0, 0, 0) = the middle of the mortar's surface; the floor is 0.9 below."""
    def wall(u, v):
        a, k = 2 * np.pi * v, np.interp(u, (0, 0.12, 1), (1.0, 1.03, 0.86))
        return -1.25 * k * _round(np.sin(a), 0.35), 0.85 * k * _round(np.cos(a), 0.35), np.interp(u, (0, 0.12, 1), (0.25, 0.25, -0.88))
    sides = S.skin("Trough", "Timber", wall, (0, 0.12, 1), np.linspace(0, 1, 21), 0.08, lambda u, v: -0.02 * (np.abs((u * 3) % 1 - 0.5) > 0.47), [WOOD, WOOD_DARK, "Cloth#E3DED2~s2"], lambda u, v: np.where(S.noise(v * 40, u * 8, 1.0, 2) > 0.6 + 0.9 * u, 2, (np.abs((u * 3) % 1 - 0.5) > 0.46).astype(int)), fine=(120, 360))
    wave = lambda u, v: 0.05 * np.sin(9 * u + 2 * np.pi * 2 * v)
    mix = S.skin("Mortar", "Bone", lambda u, v: (-1.17 * u * _round(np.sin(2 * np.pi * v), 0.35), 0.78 * u * _round(np.cos(2 * np.pi * v), 0.35), 0.0 + 0 * u), (0, 0.5, 1), np.linspace(0, 1, 21), 0.0, wave, [LIME, "Bone#CFCABC~r1.5~h0.6"], lambda u, v: (wave(u, v) < -0.02).astype(int), fine=(120, 260))
    return _prop([sides, mix])


def lime_hoe():
    """(0, 0, 0) = the end of the blade; it stands upright."""
    return _prop([_rod("Shaft", (0, 0, 0.1), (0, 0, 3.4), 0.065, WOOD, segs=6), S.bar("Blade", "Iron", [(0, 0, 0.34), (0, -0.03, 0.16), (0, -0.16, -0.1)], [(0.08, 0.05), (0.26, 0.025), (0.3, 0.02)], side=(1, 0, 0), square=6, fine_family="Bone#D8D3C6~r1.4~h0.6")])


def sack():
    """Grain from Aurumvale, heavy enough to fold over a shoulder. (0, 0, 0) = where it rests, its underside; it lies along y."""
    shape = lambda t: 0.42 * np.sqrt(np.clip(1 - np.abs(t) ** 3.2, 0, 1)) + 0.03
    def surf(u, v):
        t = 2 * u - 1
        a = 2 * np.pi * v
        return -shape(t) * 1.18 * np.sin(a), 1.35 * t, 0.4 - 0.34 * np.abs(t) ** 2 + 0.92 * shape(t) * np.cos(a)
    weft = lambda u, v: np.abs((u * 50) % 1 - 0.5) > 0.42
    band = lambda u, v: np.abs(np.abs(u - 0.5) - 0.12) < 0.018
    body = S.skin("Sack", "Cloth", surf, (0, 0.06, 0.2, 0.4, 0.6, 0.8, 0.94, 1), np.linspace(0, 1, 13), 0.0, lambda u, v: 0.03 * S.noise(v * 9, u * 9, 1.0, 5), ["Cloth#BBA478~s1.8~h0.9", "Cloth#95805A~s1.8~h0.9", BLUE], lambda u, v: np.where(band(u, v), 2, weft(u, v).astype(int)), fine=(240, 200))
    tie = S.turned("Tie", "Cloth", [(0, 0.16), (0.12, 0.13), (0.05, 0), (0.1, -0.1), (0, -0.12)], 8, at=(0, -1.42, 0.02), rot=(70, 0, 0), fine_family=ROPE)
    return _prop([body, tie])


def _slab_seat(family: str, wide: float, deep: float, thick: float) -> list:
    return _box("Seat", "Bone", (wide, deep, thick), (0, 0.05, -thick / 2), family)


def chair_noon():
    """White stone, a bell's arch for a back."""
    arch = [S.bar("Arch", "Bone", [(-1.85, 0.85, -1.5), (-1.7, 0.85, 1.0), (-1.45, 0.85, 3.2), (0, 0.85, 4.9), (1.45, 0.85, 3.2), (1.7, 0.85, 1.0), (1.85, 0.85, -1.5)], [(0.24, 0.24)] * 7, side=(0, 1, 0), square=5, smooth=2, fine_family="Bone#D9D4C8~r1.4~h0.4", follow=True), _box("Back", "Bone", (3.0, 0.16, 3.0), (0, 0.9, 0.8), "Bone#C8C2B4~r1.4~h0.4")]
    return _prop([_slab_seat("Bone#D9D4C8~r1.4~h0.4", 3.2, 1.7, 0.3), _box("Foot", "Bone", (2.6, 1.4, 1.2), (0, 0.1, -0.9), "Bone#C8C2B4~r1.4~h0.4"), arch])


def chair_flame():
    """Kiln bricks, the topmost course never finished."""
    bricks = []
    for r in range(17):
        for k in range(8 if r % 2 else 7):
            if (r == 16 and k > 1) or (r == 15 and k > 3):
                continue
            x = (-1.96 + 0.56 * k) if r % 2 else (-1.68 + 0.56 * k)
            bricks += _box(f"Brick{r}{k}", "Bone", (0.53, 0.34, 0.24), (x, 0.88, 0.12 + 0.27 * r), ("Bone#8E4A36~r1.4~h0.5", "Bone#743A2C~r1.4~h0.5", "Bone#9C5A42~r1.4~h0.5")[(r * 2 + k) % 3])
    return _prop([_box("Base", "Bone", (4.3, 1.9, 1.34), (0, 0.1, -0.83), "Bone#743A2C~r1.4~h0.5"), _box("Plate", "Iron", (4.4, 1.9, 0.16), (0, 0.05, -0.08), IRON_DARK), bricks])


def chair_way():
    """The box seat of a wagon, taken off for the meeting; one wheel of it for a back."""
    wheel_ = _moved(C.wheel_parts(1.95), (0, 0.92, 1.5))
    planks = [_box(f"Plank{k}", "Timber", (3.3, 0.46, 0.14), (0, -0.45 + 0.5 * k, -0.07), (WOOD, WOOD_DARK, WOOD)[k]) for k in range(3)]
    legs = [_box(f"Leg{s}{t}", "Timber", (0.2, 0.2, 1.4), (1.35 * s, 0.05 + 0.5 * t, -0.8), WOOD_DARK) for s in (-1, 1) for t in (-1, 1)]
    return _prop([wheel_, planks, legs])


def chair_root():
    """Not carved but grown: a stump, with its own shoots bent up into a back."""
    stump = S.turned("Stump", "Timber", [(0, 0.0), (1.3, 0.0), (1.36, -0.1), (1.2, -0.8), (1.6, -1.5), (0, -1.5)], 14, at=(0, 0.05, 0), fine_family="Cloth#6E5638~s1.2")
    top = S.turned("Rings", "Timber", [(0, 0.01), (1.2, 0.01), (1.22, 0)], 14, at=(0, 0.05, 0.005), fine_family="Cloth#B4915E~s0.9")
    shoots = [S.bar(f"Shoot{k}", "Timber", [(1.1 * t, 0.8, -0.8), (1.75 * t, 0.95, 0.6), (1.6 * t + 0.14 * np.sin(k), 0.95, 2.3), (0.7 * t, 0.9, 3.9 - 0.5 * abs(t))], [(0.17, 0.17), (0.14, 0.14), (0.1, 0.1), (0.035, 0.035)], segs=6, square=2, smooth=2, fine_family=(WOOD_DARK, "Cloth#7A6A3E~s0.9")[k % 2]) for k, t in enumerate(np.linspace(-1, 1, 7))]
    leaves = [S.bar(f"Leaf{k}", "Cloth", [(1.7 * x, 0.88, 1.6 * z), (1.7 * x + 0.2, 0.84, 1.6 * z + 0.3), (1.7 * x + 0.32, 0.82, 1.6 * z + 0.62)], [(0.02, 0.012), (0.17, 0.016), (0.01, 0.01)], side=(0.8, 0, -0.5), square=3, fine_family=(GREEN_PALE, GREEN)[k % 2]) for k, (x, z) in enumerate(((-0.95, 1.1), (-0.72, 1.75), (-0.3, 2.2), (0.12, 2.35), (0.5, 1.95), (0.82, 1.4), (0.9, 0.8)))]
    return _prop([stump, top, shoots, leaves])


def chair_door():
    """One upright slate with an open door cut through it. Whoever sits there has it behind him."""
    sides = [_box(f"Side{s}", "Bone", (1.15, 0.3, 4.6), (1.3 * s, 0.92, 1.5), SLATE_DARK) for s in (-1, 1)]
    return _prop([_slab_seat(SLATE, 3.2, 1.6, 0.26), _box("Foot", "Bone", (2.3, 1.3, 1.24), (0, 0.1, -0.88), SLATE_DARK), sides, _box("Lintel", "Bone", (3.75, 0.3, 1.5), (0, 0.92, 4.5), SLATE)])


def chair_tide():
    """The stern of a rowing boat, stood on its end."""
    def hull(u, v):
        a = np.pi * (v - 0.5)
        w = np.interp(u, (0, 0.25, 0.7, 1), (0.08, 1.15, 1.75, 1.6))
        return -w * np.sin(a) * -1, 0.3 + 0.42 * w * np.cos(a) + 0.12 * np.sin(np.pi * u), 4.5 - 6.0 * u
    lines = lambda u, v: np.abs((v * 9) % 1 - 0.5) > 0.46
    boat = S.skin("Hull", "Timber", hull, (0, 0.12, 0.25, 0.5, 0.7, 1), np.linspace(0, 1, 13), 0.08, lambda u, v: -0.02 * lines(u, v), ["Cloth#4F8488~s1", "Cloth#2F5A5E~s1", FOAM], lambda u, v: np.where(np.minimum(v, 1 - v) < 0.04, 2, lines(u, v).astype(int)), fine=(260, 260))
    return _prop([boat, _box("Thwart", "Timber", (3.0, 1.4, 0.16), (0, 0.0, -0.08), WOOD), [_box(f"Leg{s}", "Timber", (0.18, 0.9, 1.36), (1.1 * s, -0.1, -0.82), WOOD_DARK) for s in (-1, 1)]])


def chair_grey():
    """A plain stool, the lowest of the seven, by their own wish. The high chair behind it in the keep has been empty for forty years."""
    legs = [_box(f"Leg{s}{t}", "Timber", (0.17, 0.17, 1.4), (1.02 * s, 0.05 + 0.45 * t, -0.8), "Cloth#5A5856~s0.9") for s in (-1, 1) for t in (-1, 1)]
    return _prop([_box("Seat", "Timber", (2.5, 1.3, 0.14), (0, 0.05, -0.07), "Cloth#6E6C69~s0.9"), legs, [_box(f"Rail{s}", "Timber", (0.1, 0.9, 0.12), (1.02 * s, 0.05, -1.0), "Cloth#5A5856~s0.9") for s in (-1, 1)]])


PROPS = {"PropHourglass": hourglass, "PropReports": reports, "PropAshHook": ash_hook, "PropPlan": plan, "PropBlock": block, "PropLimeTub": lime_tub, "PropLimeHoe": lime_hoe, "PropSack": sack,
         "PropSeatNoon": chair_noon, "PropSeatFlame": chair_flame, "PropSeatWay": chair_way, "PropSeatRoot": chair_root, "PropSeatDoor": chair_door, "PropSeatTide": chair_tide, "PropSeatGrey": chair_grey}
UNIT_OF = {n: "Head" if n.endswith(("Cap", "Scarf", "Hat")) else "LowerTorso" if n.endswith(("Apron", "Belt", "Skirt", "Sit")) else "LowerArm" if n.endswith("Cuff") else "Hand" if n.endswith("Mitten") else "LowerLeg" if n.endswith("Shin") else "Foot" if n.endswith("Shoe") else "UpperTorso" for n in ITEMS}
ITEMS |= PROPS
MAP_SIZE = {name: 256 if name in PROPS or name.endswith(("Cuff", "Mitten", "Shin", "Shoe")) else 512 for name in ITEMS}
S.CAGE_OF["PropSack"] = 0.12
S.CAGE_OF.update({n: 0.15 if n.endswith("Sit") else 0.09 if u == "LowerTorso" else 0.05 for n, u in UNIT_OF.items()})
