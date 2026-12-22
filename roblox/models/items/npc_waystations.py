"""The keepers, road crews and travellers of the waystations and road works, dressed the same way as the Gilded Path (npc_road.py).

Purpose: Hild Stannard, Perrin Locke, Berit Sand (keepers); Dorrin Pike, Sefa Reddick, a mason, a paver, a coin layer, a novice (crews);
a road priest, a pilgrim, a carter (travellers). PROPS are what they hold in their work poses, for pictures (tools/road_people.py).
The Viatic mark is the sun of the road-coins; the order wears road ochre, and each house of it adds one colour of its own.
Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_gear.py, npc_road.py. Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP, PROPS.
"""
from __future__ import annotations

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from goods import HIDE, HIDE_DARK, THREAD, _stitch
from npc_gear import CORD, _drop, _hug, _on, _round, _skirt
from npc_road import SUN_THREAD, _badge, _belt, _coin, _head, _pouch, _sun

WORKSHOP = S

OCHRE, OCHRE_DARK, CREAM, DUST = "Cloth#B58C46~s1.5", "Cloth#6E5230~s1.5", "Cloth#DDD2B8~s1.4", "Cloth#A39272~s1.7"
OAK, IRON, STEEL, TIN = "Timber#A07850~g~s2", "Iron#6E6A64~r1.1~w0.6~h0.2", "Iron#8E8C88~r0.9~w0.8~h0.2", "Bone#A9ADAB~r0.6~h0.2"
CLAY, PALE_STONE = "Bone#A3664A~r1.5~h0.4", "Bone#C4BEB2~r1.4~h0.3"
COPPER_COIN, SILVER_COIN = "Bone#B8714A~r0.7~h0.15", "Bone#C2C4C4~r0.6~h0.15"


# --------------------------------------------------------------------------
# Shapes that several of them share
# --------------------------------------------------------------------------
def _buckle(x: float, z: float, family: str = K.BRASS, y: float = -0.615) -> list:
    ring = lambda u: (x + 0.11 * _round(np.sin(2 * np.pi * u), 0.45), y + 0 * u, z + 0.13 * _round(np.cos(2 * np.pi * u), 0.45))
    return S.loop("Buckle", "Brass", ring, (0.022, 0.02), 10, 4, families=[family])


def _cape(name: str, families, front: float, back: float, opening: float = 0.15, paint=None, relief=None, wide: float = 1.22, folds: int = 7) -> list:
    """Cloth over the shoulders, open in front. front, back = how low it hangs there; opening = the share of the round left open on each side."""
    def surf(u, v):  # u from the neck down, v from the right front edge over the back to the left one
        a = 2 * np.pi * (opening + (1 - 2 * opening) * v)
        behind = np.clip(-np.cos(a), 0, 1)
        out = np.interp(u, (0, 0.14, 0.3, 1), (0.5, 0.92, 1.13, wide))
        low = front + (back - front) * behind ** 0.8
        z = np.where(u < 0.3, np.interp(u, (0, 0.14, 0.3), (0.98, 0.93, 0.7)), 0.7 + (low - 0.7) * (u - 0.3) / 0.7)
        deep = np.interp(u, (0, 0.14, 0.3, 1), (0.9, 0.68, 0.58, 0.68))
        fold = 1 + 0.035 * np.clip((u - 0.25) / 0.75, 0, 1) * np.cos(v * 2 * folds * np.pi)
        return -out * fold * _round(np.sin(a), 0.5), -out * deep * fold * _round(np.cos(a), 0.5), z
    return S.skin(name, "Cloth", surf, (0, 0.14, 0.3, 0.6, 1), np.linspace(0, 1, 20), 0.04, relief, families, paint, fine=(220, 640))


def _edge(u, v):
    """Under 0.05 along the hem and the two front edges of a _cape."""
    return np.minimum((1 - u) * 1.8, np.minimum(v, 1 - v) * 5)


def _collar(family: str, thick: float = 0.1) -> list:
    neck = lambda u: (0.7 * np.sin(2 * np.pi * u), 0.07 - 0.62 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    return S.loop("Collar", "Cloth", neck, (thick, thick), 12, 5, side=(0, 0, 1), relief=lambda u, v: 0.014 * np.sin(2 * np.pi * (2 * v + 5 * u)), families=[family])


def _vest(families, open_: float = 0.0, relief=None, region=None, low: float = -0.8) -> list:
    """Close round the chest. u runs from the back round to the back, v 0..1 from the top edge down; open_ = half the gap in front."""
    def surf(u, v):
        x, y = _hug(v, 1.01, 0.53, 0.525)
        return -x, y, 0.78 + (low - 0.78) * u
    return S.skin("Vest", "Cloth", surf, (0, 0.5, 1), np.linspace(0, 1, 25), 0.026, relief, families, region, fine=(150, 620))


def _scapular(families, half: float, low: float, paint, relief=None) -> list:
    """The strip of cloth over front and back that a keeper of the order wears: u from the front hem over the shoulders to the back one."""
    path = np.array([(-0.585, low), (-0.56, 0.1), (-0.56, 0.7), (-0.42, 0.84), (0, 0.86), (0.42, 0.84), (0.56, 0.7), (0.56, 0.1), (0.585, low)], float)
    run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(path, axis=0).T))])
    run /= run[-1]
    surf = lambda u, v: ((0.5 - v) * 2 * half, np.interp(u, run, path[:, 0]), np.interp(u, run, path[:, 1]))
    return S.skin("Scapular", "Cloth", surf, run, np.linspace(0, 1, 5), 0.035, relief, families, paint, fine=(520, 200))


def _strap(name: str, start: float, end: float, z_end: float, family: str, wide: float = 0.06, lift: float = 0.0) -> list:
    """A strap from one shoulder (x = start) across the chest to the other hip (x = end), and back the same way."""
    y = 0.575 + lift
    x = lambda t: start + (end - start) * t
    line = [(x(0), 0, 0.86 + lift), (x(0), -0.44, 0.85 + lift), (x(0.06), -y, 0.68), (x(0.5), -y, (0.68 + z_end) / 2), (x(1), -y, z_end), (x(1) + 0.05 * np.sign(end), -0.4, z_end - 0.08), (x(1) + 0.05 * np.sign(end), 0.4, z_end - 0.08),
            (x(1), y, z_end), (x(0.5), y, (0.68 + z_end) / 2), (x(0.06), y, 0.68), (x(0), 0.44, 0.85 + lift), (x(0), 0, 0.86 + lift)]
    return S.bar(name, "Leather", line, [(wide, 0.016)] * len(line), side=(0.45 * np.sign(start), 0, 0.9), fine_family=family, follow=True)


def _box(name: str, swatch: str, size, at, family: str, rot=(0, 0, 0)) -> list:
    w, d, h = (k / 2 for k in size)
    return [forge.place(o, at=at, rot=rot) for o in S.bar(name, swatch, [(-w, 0, 0), (w, 0, 0)], [(d, h)] * 2, side=(0, 1, 0), square=10, fine_family=family)]


def _rod(name: str, start, end, radius: float, family: str = OAK, swatch: str = "Timber", segs: int = 6) -> list:
    return S.bar(name, swatch, [start, end], [(radius, radius)] * 2, segs=segs, square=2, fine_family=family)


def _moved(parts, at, rot=(0, 0, 0)) -> list:
    """Moves parts that already have a place of their own: forge.place alone would forget it."""
    parts = S._flat(parts)
    for o in parts:
        o.data.transform(o.matrix_basis)
        forge.place(o, at=at, rot=rot)
    return parts


def _button(family: str, z: float) -> list:
    return S.turned("Button", "Cloth", [(0, 0.05), (0.09, 0.03), (0.12, -0.05)], 8, at=(0, 0, z), fine_family=family)


def _kerchief(families, paint=None, drop: float = 84, puff: float = 0.135) -> list:
    """A cloth bound over the hair and tied behind."""
    limit = lambda az: 46 + drop * np.clip((np.abs(az) - 28) / 75, 0, 1) ** 0.75

    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        return _head(az, np.maximum(u, 0) * limit(az), puff + 0.05 * behind * np.sin(np.pi * np.clip(u, 0, 1)) + 0.008 * np.cos(np.radians(az) * 9) * u)
    cloth = S.skin("Kerchief", "Cloth", surf, (0, 0.23, 0.4, 0.58, 0.8, 1), np.linspace(0, 1, 19), 0.03, lambda u, v: 0.014 * (u > 0.9), families, paint, fine=(160, 420))
    knot = S.turned("Knot", "Cloth", [(0, 0.1), (0.09, 0.06), (0.11, 0), (0.09, -0.06), (0, -0.1)], 8, at=(0, 0.72, -0.3), rot=(0, 90, 0), fine_family=families[0])
    tails = [S.bar(f"Tail{i}", "Cloth", [(0.02 * s, 0.72, -0.3), (0.12 * s, 0.82, -0.46), (0.2 * s, 0.79, -0.72 - 0.06 * i)], [(0.04, 0.02), (0.09, 0.018), (0.12, 0.012)], side=(1, 0, 0), fine_family=families[0], smooth=2) for i, s in enumerate((-1, 1))]
    return [cloth, knot, tails]


def _hat(families, brim: float, crown: float, droop: float, paint=None, relief=None, swatch: str = "Cloth", wave: float = 0.06) -> list:
    """A brimmed hat with a band; u from the middle of the crown out to the edge of the brim."""
    at = (0, 0.16, 0.3, 0.44, 0.5, 0.54, 0.75, 1)

    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, at, (0.01, 0.4, 0.6, 0.69, 0.71, 0.76, (0.76 + brim) / 2, brim))
        z = np.interp(u, at, (crown, crown + 0.02, crown - 0.07, 0.5, 0.38, 0.34, 0.34 - droop * 0.35, 0.34 - droop))
        out = np.clip((u - 0.54) / 0.46, 0, 1)
        return r * np.sin(a), r * np.cos(a), z + out * wave * np.cos(2 * a + 0.4)
    return S.skin("Hat", swatch, surf, at, np.linspace(0, 1, 19), 0.045, relief, families, paint, fine=(200, 420))


def _robe(families, panel: float, length: float, mark: bool = True, hem_mud: float = 0.95, wide=(1.32, 1.16)) -> list:
    """The order's long robe: ground, panel in front, border, mud. The sun is worked into the panel above the hem."""
    middle = lambda v: np.abs(v - 0.5) * 2
    inside = lambda u, v: middle(v) < panel + 0.04 * u
    line = lambda u, v: np.abs(middle(v) - panel - 0.04 * u) < 0.014
    border = lambda u: (u > 0.86) & (u < 0.885)
    muddy = lambda u, v: u > hem_mud + 0.03 * np.sin(v * 41) * np.sin(v * 17)
    sun = lambda u, v: _sun((v - 0.5) * 6.6 / 0.3, (0.66 - u) * length / 0.3) if mark else np.zeros(np.broadcast(u, v).shape, bool)
    paint = lambda u, v: np.where(sun(u, v), 4, np.where(muddy(u, v), 3, np.where(line(u, v) | border(u), 2, np.where(inside(u, v), 1, 0))))
    return _skirt("Robe", (1.05, 0.565), wide, length, 7, [*families, SUN_THREAD], paint, lambda u, v: 0.012 * inside(u, v) + 0.008 * border(u) + 0.008 * sun(u, v), train=0.1)


# --------------------------------------------------------------------------
# Hild Stannard: the guest book of the busiest station, a ribbon in it for every priest who has not come back
# --------------------------------------------------------------------------
BRICK, BRICK_DARK = "Cloth#8E4A38~s1.4", "Cloth#5E3026~s1.4"


def hild():
    families = [OCHRE, BRICK, SUN_THREAD, OCHRE_DARK]
    border = lambda u, v: np.minimum(v, 1 - v) < 0.1
    sun = lambda u, v: _sun((v - 0.5) * 1.24 / 0.27, (np.interp(u, (0, 0.3), (-0.9, 0.62)) - 0.2) / 0.27) & (u < 0.3)
    cloth = _scapular(families, 0.62, -0.92, lambda u, v: np.where(sun(u, v), 2, np.where(border(u, v), 1, 0)), lambda u, v: 0.008 * sun(u, v) + 0.008 * border(u, v))
    cape = _cape("Cape", [BRICK, BRICK_DARK], 0.34, 0.2, 0.09, lambda u, v: (_edge(u, v) < 0.06).astype(int), lambda u, v: 0.01 * (_edge(u, v) < 0.06), 1.2, 5)
    return _on("UpperTorso", [cloth, cape, _collar(BRICK_DARK)])


def hild_robe():
    """Her book hangs at the hip on a broad strap: brass corners, and red ribbons between the leaves."""
    robe = _robe([OCHRE, CREAM, BRICK, "Cloth#8A7450~s1.8"], 0.3, 2.85)
    x, y, z = 0.6, -0.86, -0.36
    cover, page = "Leather#5E3A2A~s3~h0.6", "Cloth#E2D8BE~s3"
    tilt = (0, -9, 4)
    book = [_box("Cover0", "Leather", (0.78, 0.05, 1.0), (0, -0.14, 0), cover), _box("Cover1", "Leather", (0.78, 0.05, 1.0), (0, 0.14, 0), cover), _box("Pages", "Cloth", (0.7, 0.24, 0.92), (0.02, 0, 0), page),
            S.bar("Spine", "Leather", [(-0.39, 0, -0.5), (-0.39, 0, 0.5)], [(0.165, 0.035)] * 2, side=(0, 1, 0), fine_family=cover)]
    corners = [_box(f"Corner{i}{j}", "Brass", (0.16, 0.03, 0.16), (0.33 * i, -0.165, 0.43 * j), K.BRASS) for i in (-1, 1) for j in (-1, 1)]
    ribbons = [S.bar(f"Ribbon{i}", "Cloth", [(dx, dy, -0.4), (dx + 0.02, dy - 0.02, -0.62), (dx + 0.03 * (-1) ** i, dy - 0.03, -0.72 - 0.07 * (i % 3))], [(0.03, 0.007)] * 3, side=(1, 0, 0), fine_family="Cloth#A8322C~s3") for i, (dx, dy) in enumerate(((-0.24, -0.06), (-0.1, 0.05), (0.03, -0.04), (0.16, 0.06), (0.28, -0.02)))]
    coin = _coin("Seal", (0, -0.18, 0.08), 0.15)
    parts = _moved([book, corners, ribbons, coin], (x, y, z), tilt)
    sling = [S.bar(f"Sling{i}", "Leather", [(x - 0.26 + 0.5 * i, -0.63, 0.1), (x - 0.22 + 0.5 * i, -0.78, 0.14), (x - 0.2 + 0.48 * i, -0.84, 0.06)], [(0.05, 0.014)] * 3, side=(1, 0, 0), fine_family=HIDE_DARK) for i in range(2)]
    return _on("LowerTorso", [robe, _belt("Belt", 0.1, "Leather#6E4E34~s3~h0.6", "Leather#46301F~s4~h0.5", 0.1, 0.62), _buckle(-0.12, 0.1, y=-0.665), parts, sling])


# --------------------------------------------------------------------------
# Perrin Locke: barley soup, and always one bowl more than there are guests
# --------------------------------------------------------------------------
MOSS, MOSS_DARK, STRAW = "Cloth#77824F~s1.5", "Cloth#4C5434~s1.5", "Cloth#CDAE62~s2"


def perrin_cap():
    """A soft cook's cap with an ear of barley in the band."""
    band = lambda u: u > 0.78

    def surf(u, v):
        az = (v - 0.5) * 360
        pol = np.interp(u, (0, 0.4, 0.78, 1), (0, 36, 66, 78))
        fat = np.interp(u, (0, 0.4, 0.6, 0.78, 1), (0.34, 0.33, 0.3, 0.15, 0.14)) + 0.05 * np.clip(-np.cos(np.radians(az)), 0, 1) * (u < 0.7) + 0.02 * np.cos(np.radians(az) * 8) * np.sin(np.pi * np.clip(u / 0.78, 0, 1))
        return _head(az, pol, fat)
    cap = S.skin("Cap", "Cloth", surf, (0, 0.2, 0.4, 0.6, 0.78, 0.8, 1), np.linspace(0, 1, 19), 0.03, lambda u, v: 0.012 * band(u), [CREAM, MOSS], lambda u, v: band(u).astype(int), fine=(140, 380))
    ear = [S.bar("Stalk", "Cloth", [(0.63, -0.42, 0.2), (0.7, -0.36, 0.46), (0.76, -0.24, 0.74)], [(0.014, 0.014)] * 3, fine_family=STRAW, smooth=2),
           S.turned("Ear", "Cloth", [(0, 0.2), (0.05, 0.1), (0.06, -0.06), (0, -0.16)], 6, at=(0.79, -0.18, 0.88), rot=(-22, 14, 0), fine_family=STRAW,
                    fine_profile=[(0, 0.2)] + [(0.055 - 0.035 * (k % 2), 0.15 - 0.03 * k) for k in range(10)] + [(0, -0.16)])]
    return _on("Head", [cap, ear, _button(MOSS, 0.95)])


def perrin():
    """A moss-green waistcoat, buttoned, and the soup cloth over his shoulder."""
    gap = lambda v: np.abs(v - 0.5) < 0.006
    trim = lambda u, v: (u < 0.05) | gap(v)
    button = lambda u, v: np.hypot((v - 0.515) * 5.6, ((u * 5) % 1 - 0.5) * 0.31) < 0.035
    vest = _vest([MOSS, MOSS_DARK, THREAD], relief=lambda u, v: 0.012 * button(u, v) - 0.008 * gap(v), region=lambda u, v: np.where(button(u, v), 2, np.where(trim(u, v), 1, 0)))
    path = np.array([(-0.7, -0.1), (-0.62, 0.45), (-0.58, 0.74), (-0.42, 0.88), (0, 0.9), (0.42, 0.88), (0.58, 0.74), (0.6, 0.45), (0.64, 0.1)], float)
    run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(path, axis=0).T))])
    run /= run[-1]
    hang = lambda u: np.abs(u - 0.5) * 2
    surf = lambda u, v: (-0.62 + (v - 0.5) * (0.46 + 0.1 * hang(u)), np.interp(u, run, path[:, 0]) + np.sign(u - 0.5) * 0.03 * np.sin(v * 3 * np.pi) * hang(u) ** 2, np.interp(u, run, path[:, 1]))
    lines = lambda u: np.abs(np.minimum(u, 1 - u) - 0.075) < 0.014
    towel = S.skin("Towel", "Cloth", surf, run, np.linspace(0, 1, 6), 0.04, None, [CREAM, BRICK], lambda u, v: lines(u).astype(int), fine=(300, 80))
    return _on("UpperTorso", [vest, _badge("Mark", (0.52, -0.56, 0.3), 0.21, OCHRE), towel])


def perrin_apron():
    """A long apron with barley broth down it; four wooden bowls on a cord, a sheaf of barley at the back of the hip."""
    half = lambda u: 0.88 + 0.1 * u
    edge = lambda u, v: np.minimum((1 - u) * 2.1, (0.5 - np.abs(v - 0.5)) * 1.8)
    spill = lambda u, v: np.minimum(np.hypot((v - 0.36) * 2, (u - 0.42) * 2), np.hypot((v - 0.6) * 2, (u - 0.7) * 2) + 0.06) + 0.05 * np.sin(v * 31 + 5 * np.sin(u * 17)) < 0.13
    pocket = lambda u, v: (np.abs(u - 0.26) < 0.008) & (np.abs(v - 0.5) < 0.2)
    apron = S.skin("Apron", "Cloth", _drop(0.12, 2.05, half, folds=0.05), (0, 0.25, 0.6, 1), np.linspace(0, 1, 11), 0.035, lambda u, v: 0.01 * (edge(u, v) < 0.06),
                   [CREAM, MOSS, "Cloth#B79C68~s1.5"], lambda u, v: np.where((edge(u, v) < 0.06) | pocket(u, v), 1, np.where(spill(u, v), 2, 0)), fine=(260, 220))
    sash = S.loop("Sash", "Cloth", lambda u: (*_hug(u, 1.04, 0.62, 0.545), 0.12 + 0 * u), (0.1, 0.028), 24, 4, side=(0, 0, 1), square=3, families=[MOSS_DARK])
    bowls = []
    for i in range(3):  # one inside the other
        r = 0.33
        bowls.append(S.turned(f"Bowl{i}", "Timber", [(0, -0.14), (0.45 * r, -0.14), (0.88 * r, 0.0), (r, 0.12), (0.88 * r, 0.12), (0, 0.0)], 11, at=(0.72, -0.96, -0.62 + 0.13 * i), rot=(3 * (-1) ** i, 4 * (-1) ** i, 0), fine_family=("Timber#B88A58~g~s2", "Timber#94683C~g~s2")[i % 2]))
    cord = [S.bar(f"BowlCord{i}", "Cloth", [(0.72, -0.62, 0.14), (0.72 + dx * 0.3, -0.94, 0.0), (0.72 + dx, -0.96 + dy, -0.26), (0.72 + dx * 0.95, -0.96 + dy, -0.58), (0.72, -0.98, -0.82)], [(0.018, 0.018)] * 5, fine_family=CORD) for i, (dx, dy) in enumerate(((-0.34, 0), (0.34, 0), (0, -0.34)))]
    sheaf = [S.bar(f"Straw{i}", "Cloth", [(-0.66 + 0.05 * k, -0.7 - 0.04 * (i % 2), 0.34), (-0.68, -0.72, 0.0), (-0.68 - 0.1 * k, -0.76 - 0.04 * (i % 2), -0.6)], [(0.05, 0.03), (0.03, 0.03), (0.05, 0.035)], side=(1, 0, 0), square=2, fine_family=STRAW, smooth=2) for i, k in enumerate((-2, -1, 0, 1, 2))]
    heads = [S.turned(f"Head{i}", "Cloth", [(0, 0.16), (0.055, 0.06), (0, -0.16)], 5, at=(-0.68 - 0.13 * k, -0.77 - 0.04 * (i % 2), -0.74), rot=(0, 10 * k, 0), fine_family=STRAW,
                      fine_profile=[(0, 0.16)] + [(0.055 - 0.03 * (j % 2), 0.12 - 0.03 * j) for j in range(8)] + [(0, -0.16)]) for i, k in enumerate((-2, -1, 0, 1, 2))]
    return _on("LowerTorso", [apron, sash, bowls, cord, sheaf, heads])


# --------------------------------------------------------------------------
# Berit Sand: keeps the lamp of the last station lit, and the day cords paladins leave with her
# --------------------------------------------------------------------------
SLATE, SLATE_DARK, FLEECE = "Cloth#5F7080~s1.4", "Cloth#3D4A57~s1.4", "Cloth#CFC6B2~s3"


def berit():
    """A deep slate mantle with a fleece collar, closed with a road-coin."""
    flame = lambda u, v: (u > 0.74) & (u < 0.9) & (np.abs((v * 18) % 1 - 0.5) < 0.34 * np.sin(np.pi * np.clip((u - 0.74) / 0.16, 0, 1)) ** 0.7 * (1.15 - (u - 0.74) / 0.16 * 0.3))
    paint = lambda u, v: np.where(_edge(u, v) < 0.05, 1, np.where(flame(u, v), 2, 0))
    mantle = _cape("Mantle", [SLATE, SLATE_DARK, SUN_THREAD], -0.3, -1.5, 0.12, paint, lambda u, v: 0.01 * (paint(u, v) > 0), 1.24)
    neck = lambda u: (0.76 * np.sin(2 * np.pi * u), 0.06 - 0.68 * np.cos(2 * np.pi * u), 0.88 - 0.24 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    fleece = S.loop("Fleece", "Cloth", neck, (0.15, 0.14), 14, 6, side=(0, 0, 1), relief=lambda u, v: 0.035 * S.noise(u * 9, v * 3, 5, 3), families=[FLEECE])
    return _on("UpperTorso", [mantle, fleece, _badge("Mark", (0, -0.535, 0.02), 0.27, SLATE_DARK), _coin("Clasp", (0, -0.79, 0.62), 0.13)])


def berit_robe():
    """An oil can, a coil of wick and shears for the lamp; a hank of day cords, each knotted as far as its owner had got."""
    robe = _robe([OCHRE, SLATE, OCHRE_DARK, "Cloth#8A7450~s1.8"], 0.24, 2.85)
    can = S.turned("Can", "Bone", [(0, 0.24), (0.05, 0.24), (0.07, 0.1), (0.21, 0.02), (0.22, -0.24), (0, -0.25)], 9, at=(0.66, -0.88, -0.3), fine_family=TIN,
                   fine_profile=[(0, 0.24), (0.05, 0.24), (0.06, 0.12), (0.1, 0.08), (0.21, 0.02), (0.205, 0), (0.205, -0.18), (0.225, -0.2), (0.22, -0.25), (0, -0.25)])
    spout = S.bar("Spout", "Bone", [(0.84, -0.9, -0.36), (0.98, -0.92, -0.2), (1.04, -0.92, 0.0)], [(0.035, 0.035), (0.025, 0.025), (0.016, 0.016)], segs=5, square=2, fine_family=TIN, smooth=2)
    hook = S.bar("CanStrap", "Leather", [(0.64, -0.62, 0.14), (0.65, -0.82, 0.14), (0.66, -0.9, -0.04)], [(0.05, 0.014)] * 3, side=(1, 0, 0), fine_family=HIDE_DARK)
    wick = [S.loop(f"Wick{i}", "Cloth", lambda u, i=i: (0.3 + (0.15 + 0.014 * i) * np.sin(2 * np.pi * u), -0.7 - 0.035 * i, -0.12 + (0.2 + 0.014 * i) * np.cos(2 * np.pi * u)), (0.028, 0.028), 12, 4, side=(0, 1, 0), relief=lambda u, v: 0.006 * np.sin(2 * np.pi * (v + 24 * u)), families=["Cloth#E6DEC8~s3"]) for i in range(2)]
    cords, knots = [], []
    for i, (long, count) in enumerate(((1.3, 9), (0.84, 4), (1.55, 11), (1.1, 7))):
        x, y = -0.78 + 0.13 * i, -0.76 - 0.05 * (i % 2)
        fam = ("Cloth#D8D2C2~s3", "Cloth#AEB8C2~s3")[i % 2]
        cords.append(S.bar(f"DayCord{i}", "Cloth", [(-0.52, -0.67, 0.02), (x, y, -0.16), (x - 0.02, y - 0.16, -long)], [(0.036, 0.036)] * 3, segs=5, square=2, fine_family=fam))
        for k in range(count):
            t = 0.12 + 0.8 * k / 11
            knots.append(S.stud((x - 0.02 * t, y - 0.16 * t * 11 / 12 - 0.03, -0.16 + (0.16 - long) * t * 11 / 12), 0.055, fam, 0))
    return _on("LowerTorso", [robe, _belt("Belt", 0.1, "Leather#5A4A40~s3~h0.6", "Leather#38302C~s4~h0.5", 0.09, 0.62), _buckle(0, 0.1, y=-0.665), can, spout, hook, wick, cords, knots])


# --------------------------------------------------------------------------
# Dorrin Pike: foreman of the quiet end; line and pegs, and the one coin that ever came from Siren's End
# --------------------------------------------------------------------------
RUST, RUST_DARK = "Cloth#A8553A~s1.6", "Cloth#6E3524~s1.6"  # the crews' colour, as on Mags Oakley


def dorrin():
    """The crew's red vest, a coil of setting-out line over it and a quiver of pegs behind."""
    lap = lambda v: np.abs(v - 0.5) < 0.006
    toggle = lambda u, v: (np.abs(v - 0.5) < 0.03) & (np.abs((u * 4) % 1 - 0.5) < 0.09)
    dusty = lambda u, v: u + 0.25 * S.noise(v * 20, u * 5, 1.4, 4) > 1.02
    vest = _vest([RUST, RUST_DARK, THREAD, "Cloth#A98068~s1.8"], relief=lambda u, v: 0.012 * toggle(u, v), region=lambda u, v: np.where(toggle(u, v), 2, np.where((u < 0.06) | lap(v), 1, np.where(dusty(u, v), 3, 0))))
    line = "Cloth#D9C9A0~s3"
    coil = []
    for i in range(4):  # over his left shoulder and under his right arm
        k = 0.055 * i
        pts = [(0.62 + 0.02 * i, 0, 0.87), (0.6 - k, -0.5, 0.8), (0.42 - k, -0.6 - 0.02 * (i % 2), 0.5), (-0.1 - k, -0.62 - 0.02 * (i % 2), -0.05), (-0.62 - k * 0.7, -0.6, -0.5), (-0.98, -0.45, -0.7), (-1.03, 0, -0.76),
               (-0.98, 0.45, -0.7), (-0.6 - k, 0.6, -0.4), (0.0 - k, 0.6, 0.15), (0.6 - k, 0.52, 0.76), (0.62 + 0.02 * i, 0, 0.87)]
        coil.append(S.bar(f"Coil{i}", "Cloth", pts, [(0.03, 0.03)] * len(pts), segs=5, square=2, twist=18, fine_family=line))
    pegs = [_rod(f"Peg{i}", (-0.42 + 0.17 * i, 0.8, -0.35), (-0.5 + 0.2 * i, 0.82 + 0.05 * (i % 2), 0.86 + 0.09 * (i * 7 % 3)), 0.05, ("Timber#C09A68~g~s2", "Timber#A07A4C~g~s2")[i % 2], segs=4) for i in range(6)]
    quiver = S.loop("Quiver", "Leather", lambda u: (0.52 * _round(np.sin(2 * np.pi * u), 0.5), 0.78 - 0.21 * _round(np.cos(2 * np.pi * u), 0.5), -0.1 + 0 * u), (0.36, 0.026), 12, 4, side=(0, 0, 1), square=7, families=["Leather#7A583C~s3~h0.6", HIDE_DARK],
                    region=lambda u, v: (np.abs(((v * 2 + 0.5) % 1) - 0.5) > 0.42).astype(int))
    base = _box("QuiverBase", "Leather", (0.98, 0.38, 0.05), (0, 0.78, -0.45), HIDE_DARK)
    return _on("UpperTorso", [vest, _badge("Mark", (-0.46, -0.56, 0.42), 0.2, RUST_DARK), coil, pegs, quiver, base])


def dorrin_belt():
    """A short hide apron, a wooden level with its plumb bob, and a sea-green coin on a thong of its own."""
    hide, dark = "Bone#94704A~r1.4~h0.3", "Bone#5A422C~r1.4~h0.3"
    edge = lambda u, v: np.minimum((1 - u) * 1.5, (0.5 - np.abs(v - 0.5)) * 1.8)
    mortar = lambda u, v: u + 0.25 * S.noise(v * 5, u * 4, 1.7, 9) > 1.0
    apron = S.skin("Apron", "Leather", _drop(0.08, 1.4, lambda u: 0.86 + 0.08 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.04, lambda u, v: 0.01 * (edge(u, v) < 0.06), [hide, dark, "Bone#B9A98C~r1.5~h0.3"],
                   lambda u, v: np.where(edge(u, v) < 0.06, 1, np.where(mortar(u, v), 2, 0)), fine=(200, 200))
    x, z = -0.62, -0.3
    wood = "Timber#B8925E~g~s2"
    level = [_rod("LegA", (x, -0.8, z + 0.36), (x - 0.27, -0.84, z - 0.42), 0.036, wood, segs=4), _rod("LegB", (x, -0.8, z + 0.36), (x + 0.27, -0.84, z - 0.42), 0.036, wood, segs=4), _rod("Cross", (x - 0.2, -0.86, z - 0.18), (x + 0.2, -0.86, z - 0.18), 0.03, wood, segs=4),
             _rod("Plumb", (x, -0.88, z + 0.3), (x, -0.9, z - 0.14), 0.01, CORD, "Cloth", 4), S.turned("Bob", "Iron", [(0, 0.07), (0.05, 0.04), (0, -0.11)], 7, at=(x, -0.9, z - 0.2), fine_family=IRON)]
    loop = S.bar("LevelLoop", "Leather", [(x - 0.09, -0.62, 0.06), (x - 0.05, -0.84, 0.08), (x + 0.05, -0.84, 0.08), (x + 0.09, -0.62, 0.06)], [(0.05, 0.014)] * 4, side=(0, 0, 1), fine_family=dark)
    thong = S.bar("Thong", "Leather", [(0.42, -0.64, 0.04), (0.42, -0.71, -0.1), (0.42, -0.735, -0.3)], [(0.02, 0.014)] * 3, side=(1, 0, 0), fine_family=dark)
    lone = S.turned("SeaCoin", "Bone", [(0, 0.02), (0.13, 0.02), (0.13, -0.012)], 10, at=(0.42, -0.755, -0.42), rot=(90, 0, 0), fine_family="Bone#5E9A8C~r0.6~h0.2", weight=1.4,
                    fine_profile=[(0, -0.004), (0.034, -0.004), (0.036, 0.014), (0.09, 0.012), (0.1, 0.026), (0.125, 0.026), (0.13, 0.008), (0.13, -0.012)])
    return _on("LowerTorso", [apron, _belt("Belt", 0.06, hide, dark, 0.13, 0.64), _buckle(0.05, 0.06, STEEL, -0.685), level, loop, thong, lone])


# --------------------------------------------------------------------------
# Sefa Reddick: turns the supply wagons round wet mortar with two flags; wears a coin the wheels have worn blank
# --------------------------------------------------------------------------
FLAG_RED = "Cloth#B23A2E~s1.4"


def sefa_scarf():
    band = lambda u: u > 0.88
    return _on("Head", _kerchief([RUST, CREAM], lambda u, v: (band(u) & (np.abs((v * 36) % 1 - 0.5) < 0.25)).astype(int)))


def sefa():
    """A road-dusty sleeveless coat, the two rolled flags crossed on her back, a horn on a strap."""
    canvas, seam, dust = "Cloth#8C7A56~s1.6", "Cloth#5A4C34~s1.6", "Cloth#B5A584~s1.8"
    lapel = lambda u, v: (np.abs(v - 0.5) < 0.07 * (1 - u / 0.55)) & (u < 0.55)
    edge = lambda u, v: np.abs(np.abs(v - 0.5) - 0.07 * np.clip(1 - u / 0.55, 0, 1)) < 0.007
    dusty = lambda u, v: u + 0.3 * S.noise(v * 20, u * 5, 1.4, 8) > 1.0
    coat = _vest([canvas, CREAM, seam, dust], relief=lambda u, v: 0.008 * edge(u, v) - 0.01 * lapel(u, v), region=lambda u, v: np.where(edge(u, v) | (u < 0.04), 2, np.where(lapel(u, v), 1, np.where(dusty(u, v), 3, 0))))
    flags = []
    for i, (s, cloth) in enumerate(((1, FLAG_RED), (-1, CREAM))):
        y = 0.68 + 0.13 * i
        a, b = np.array((-0.62 * s, y, -0.95)), np.array((0.72 * s, y, 1.42))
        way = b - a
        at = lambda t, a=a, way=way: tuple(a + way * t)
        flags += [_rod(f"FlagPole{i}", at(0), at(1), 0.032, OAK), S.bar(f"FlagRoll{i}", "Cloth", [at(0.52), at(0.6), at(0.78), at(0.95), at(0.97)], [(0.06, 0.06), (0.16, 0.13), (0.17, 0.14), (0.16, 0.13), (0.06, 0.06)], side=(0, 1, 0), segs=6, square=2, twist=2, fine_family=cloth, smooth=2),
                  S.bar(f"FlagTie{i}", "Cloth", [at(0.74), at(0.8)], [(0.205, 0.175)] * 2, side=(0, 1, 0), segs=6, square=2, fine_family=OCHRE_DARK)]
    loops = [S.loop(f"FlagLoop{z}", "Leather", lambda u, z=z, w=w: (w * _round(np.sin(2 * np.pi * u), 0.6), 0.71 - 0.2 * _round(np.cos(2 * np.pi * u), 0.6), z + 0 * u), (0.06, 0.016), 10, 4, side=(0, 0, 1), square=5, families=[HIDE_DARK]) for z, w in ((0.23, 0.28), (-0.42, 0.44))]
    horn = S.bar("Horn", "Bone", [(-0.38, -0.7, -0.62), (-0.56, -0.74, -0.7), (-0.74, -0.74, -0.6), (-0.84, -0.72, -0.36)], [(0.035, 0.035), (0.06, 0.06), (0.085, 0.085), (0.12, 0.12)], side=(0, 1, 0), segs=8, square=2, fine_family="Bone#C8B48C~r0.7~h0.2", smooth=2)
    tip = S.bar("HornTip", "Brass", [(-0.33, -0.69, -0.58), (-0.4, -0.71, -0.64)], [(0.045, 0.045)] * 2, side=(0, 1, 0), segs=6, square=2, fine_family=K.BRASS)
    cord = S.bar("BlankCord", "Cloth", [(-0.3, -0.52, 0.76), (-0.16, -0.57, 0.62), (0, -0.585, 0.54), (0.16, -0.57, 0.62), (0.3, -0.52, 0.76)], [(0.016, 0.014)] * 5, fine_family=CORD, follow=True)
    blank = S.turned("BlankCoin", "Gold", [(0, 0.014), (0.115, 0.014), (0.115, -0.01)], 10, at=(0, -0.605, 0.42), rot=(90, 0, 0), fine_family="Gold~r0.6~h0.05", weight=1.4, fine_profile=[(0, -0.004), (0.028, -0.002), (0.04, 0.016), (0.1, 0.012), (0.115, -0.002), (0.115, -0.01)])
    return _on("UpperTorso", [coat, flags, loops, _strap("HornStrap", 0.62, -0.72, -0.52, HIDE_DARK, 0.04), horn, tip, cord, blank])


def sefa_belt():
    """Coat tails to the knee, split before and behind for a woman who runs beside wagons; chalk bag and a tally board."""
    canvas, seam, dust = "Cloth#8C7A56~s1.6", "Cloth#5A4C34~s1.6", "Cloth#B5A584~s1.8"

    def tail(side):
        def surf(u, v):  # v from the front edge round the hip to the back one
            a = np.pi * (0.06 + 0.88 * v)
            k = np.maximum(u, 0)
            out = 1.05 + 0.15 * k
            return side * out * _round(np.sin(a), 0.3), -(0.6 + 0.12 * k) * _round(np.cos(a), 0.4), 0.1 - 1.42 * k
        s = surf if side > 0 else (lambda u, v: surf(u, 1 - v))
        rim = lambda u, v: np.minimum((1 - u) * 1.4, np.minimum(v, 1 - v) * 3) < 0.06
        return S.skin(f"Tail{side}", "Cloth", s, (0, 0.5, 1), np.linspace(0, 1, 10), 0.035, lambda u, v: 0.008 * rim(u, v), [canvas, seam, dust], lambda u, v: np.where(rim(u, v), 1, np.where(u + 0.2 * S.noise(v * 8, u * 5, 1.6, 5) > 0.93, 2, 0)), fine=(160, 240))
    board = _box("Tally", "Timber", (0.36, 0.05, 0.5), (-0.6, -0.86, -0.32), "Timber#5A4634~g~s2", (0, 6, 0))
    marks = [S.detail(o) for i in range(9) for o in _box(f"Stroke{i}", "Bone", (0.018, 0.02, 0.11), (-0.71 + 0.05 * (i % 5) + 0.012 * (i // 5), -0.89, -0.2 - 0.17 * (i // 5)), "Bone#E8E4DA~r1~h0")[1:]]
    hang = S.bar("TallyCord", "Cloth", [(-0.6, -0.63, 0.1), (-0.6, -0.82, 0.06), (-0.6, -0.87, -0.1)], [(0.018, 0.018)] * 3, fine_family=CORD)
    chalk = _pouch("Chalk", (0.6, -0.84, -0.22), 0.2, 0.26, "Leather#A88A64~s3~h0.5")
    return _on("LowerTorso", [tail(-1), tail(1), _belt("Belt", 0.1, "Leather#6A4A34~s3~h0.6", "Leather#40302A~s4~h0.5", 0.1, 0.65), _buckle(0, 0.1, y=-0.695), board, marks, hang, chalk])


# --------------------------------------------------------------------------
# The mason: hide to the shins, tools in a row, his own mark cut in a chip of the first stone he ever laid
# --------------------------------------------------------------------------
def mason_cap():
    """A folded paper-stiff canvas cap against stone dust."""
    def surf(u, v):
        az = (v - 0.5) * 360
        a = np.radians(az)
        r = np.interp(u, (0, 0.25, 0.4, 0.42, 1), (0.01, 0.46, 0.67, 0.72, 0.745))
        z = np.interp(u, (0, 0.25, 0.4, 0.42, 1), (0.68, 0.72, 0.7, 0.6, 0.26)) + 0.08 * np.clip(-np.cos(a), 0, 1) * (u < 0.41) - 0.1 * np.clip(-np.cos(a), 0, 1) * u
        return r * _round(np.sin(a), 0.85), -r * _round(np.cos(a), 0.85), z
    turn = lambda u, v: (np.abs(u - 0.68) < 0.012)
    dust = lambda u, v: S.noise(v * 14, u * 4, 1.4, 6) > 0.66
    return _on("Head", [_button("Cloth#8E7C5C~s1.6", 0.69), S.skin("Cap", "Cloth", surf, (0, 0.25, 0.4, 0.42, 0.7, 1), np.linspace(0, 1, 19), 0.04, lambda u, v: 0.02 * (u > 0.68), ["Cloth#C9BB9C~s1.6", "Cloth#8E7C5C~s1.6", "Cloth#DCD4C2~s2"],
                              lambda u, v: np.where(turn(u, v), 1, np.where(dust(u, v), 2, 0)), fine=(140, 380))])


def mason():
    hide, dark, dust = "Bone#A67E52~r1.4~h0.3", "Bone#69492F~r1.4~h0.3", "Bone#C2AE8C~r1.5~h0.3"
    half = lambda u: np.interp(u, (0, 0.3, 0.42, 1), (0.56, 0.7, 0.92, 0.98))
    edge = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 2.2, (0.5 - np.abs(v - 0.5)) * 1.8 * half(u))
    white = lambda u, v: u + 0.22 * S.noise(v * 4, u * 3, 2.0, 5) > 1.0  # stone dust, up from the hem
    pocket = lambda u, v: (np.abs(np.abs(v - 0.5) - 0.3) < 0.006) & (np.abs(u - 0.57) < 0.075) | (np.abs(v - 0.5) < 0.3) & ((np.abs(u - 0.645) < 0.005) | (np.abs(u - 0.495) < 0.007)) | (np.abs(np.abs(v - 0.5) - 0.1) < 0.005) & (np.abs(u - 0.57) < 0.075)
    apron = S.skin("Apron", "Leather", _drop(0.62, 2.7, half, out=0.6, wrap=0.12), (0, 0.3, 0.42, 0.7, 1), np.linspace(0, 1, 8), 0.05, lambda u, v: 0.01 * (edge(u, v) < 0.05) + 0.012 * pocket(u, v),
                   [hide, dark, dust], lambda u, v: np.where((edge(u, v) < 0.05) | pocket(u, v), 1, np.where(white(u, v), 2, 0)), fine=(340, 260))
    straps = [S.bar(f"Strap{i}", "Leather", [(x * 0.46, -0.63, 0.56), (x * 0.48, -0.6, 0.8), (x * 0.49, -0.3, 0.88), (x * 0.44, 0.3, 0.88), (x * 0.38, 0.59, 0.78), (x * 0.2, 0.6, 0.2), (0, 0.61, -0.2)], [(0.07, 0.018)] * 7, side=(1, 0, 0), fine_family=dark, smooth=2) for i, x in enumerate((-1, 1))]
    belt = S.loop("Belt", "Leather", lambda u: (*_hug(u, 1.035, 0.665, 0.545), -0.38 + 0 * u), (0.08, 0.026), 24, 4, side=(0, 0, 1), square=4, families=[dark])
    tools = []
    for i, x in enumerate((-0.42, -0.3, 0.0, 0.3, 0.42)):  # chisels and a point, a small mallet, in the pocket
        if i == 2:
            tools += [_rod("MalletGrip", (0, -0.77, -0.95), (0, -0.76, -0.45), 0.035, OAK), S.turned("MalletHead", "Timber", [(0, 0.16), (0.13, 0.15), (0.115, -0.12), (0, -0.13)], 9, at=(0, -0.79, -0.36), fine_family="Timber#8E6238~g~s2")]
            continue
        top = -0.42 - 0.07 * (i % 2)
        tools += [_rod(f"Chisel{i}", (x, -0.76, -0.95), (x, -0.75, top), 0.026, STEEL, "Iron", 5), S.turned(f"Struck{i}", "Iron", [(0, 0.03), (0.045, 0.02), (0.035, -0.03), (0, -0.03)], 6, at=(x, -0.75, top), fine_family=STEEL)]
    m = S.Mask(120, 120)
    m.wedge(0.5, 0.62, 0.5, 0.26, 180, 1)
    m.wedge(0.3, 0.32, 0.34, 0.2, 90, 1)
    chip = S.skin("Chip", "Bone", lambda u, v: (-0.76 + (v - 0.5) * 0.3 * (1 - 0.2 * u), -0.73 + 0 * u, -0.72 + (0.5 - u) * 0.32), (0, 1), (0, 1), 0.06, lambda u, v: -0.012 * m.soft(v, 1 - u), [PALE_STONE, "Bone#7C756A~r1.4~h0"], lambda u, v: (m.at(v, 1 - u) > 0).astype(int), fine=(70, 70))
    cord = S.bar("ChipCord", "Cloth", [(-0.76, -0.66, -0.38), (-0.76, -0.74, -0.46), (-0.76, -0.75, -0.6)], [(0.022, 0.018)] * 3, fine_family=CORD)
    return _on("UpperTorso", [apron, straps, belt, tools, chip, cord])


# --------------------------------------------------------------------------
# The paver: stamps the stones down all day; padded shoulder, straw hat, and a daisy chain somebody small made
# --------------------------------------------------------------------------
def paver_hat():
    straw, dark, band = "Cloth#D0B070~s3", "Cloth#A8864A~s3", RUST
    rows = lambda u: np.abs((u * 24) % 1 - 0.5) > 0.4
    ribbon = lambda u: (u > 0.43) & (u < 0.52)
    hat = _hat([straw, dark, band], 1.24, 0.82, 0.12, lambda u, v: np.where(ribbon(u), 2, np.where(rows(u), 1, 0)), lambda u, v: 0.02 * ribbon(u) + 0.012 * np.abs(np.sin(u * 24 * np.pi)) * np.cos(v * 180 * np.pi) * ~ribbon(u), wave=0.05)
    flowers = []
    for k in range(9):
        a = np.radians(-70 + 17.5 * k)
        r = 0.8
        x, y, z = r * np.sin(a), -r * np.cos(a), 0.45 + 0.02 * (-1) ** k
        daisy = S.turned(f"Daisy{k}", "Bone", [(0, 0.04), (0.115, 0.02), (0.11, -0.01)], 7, rot=(90, 0, np.degrees(a)), at=(x, y, z), fine_family="Bone#EFEBDD~r1.2~h0.1", weight=1.2)
        flowers += [daisy, S.stud((x * 1.045, y * 1.045, z), 0.045, "Cloth#D8A83C~s3", np.degrees(a))]
    return _on("Head", [hat, flowers])


def paver():
    """A sleeveless quilted jack, a folded sheepskin on the shoulder that takes the pole, and a sweat cloth."""
    cloth, seam = "Cloth#7E8A78~s1.5", "Cloth#545E50~s1.5"
    quilt = lambda u, v: (np.abs((v * 22) % 1 - 0.5) > 0.44)
    gap = lambda v: np.abs(v - 0.5) < 0.006
    lace = lambda u, v: (np.abs(v - 0.5) < 0.028) & (np.abs((u * 6 + (v - 0.5) * 16) % 1 - 0.5) < 0.12)
    jack = _vest([cloth, seam, THREAD], relief=lambda u, v: 0.022 * np.abs(np.sin(v * 22 * np.pi)) ** 0.5 + 0.01 * lace(u, v), region=lambda u, v: np.where(lace(u, v), 2, np.where(quilt(u, v) | gap(v) | (u < 0.05), 1, 0)))
    path = np.array([(-0.66, 0.2), (-0.62, 0.66), (-0.44, 0.9), (0, 0.94), (0.44, 0.9), (0.62, 0.66), (0.66, 0.2)], float)
    run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(path, axis=0).T))])
    run /= run[-1]
    pad = S.skin("Pad", "Cloth", lambda u, v: (-0.7 - (v - 0.5) * 0.52, np.interp(u, run, path[:, 0]), np.interp(u, run, path[:, 1]) + 0.05 * np.sin(np.pi * v)), run, np.linspace(0, 1, 5), 0.09, lambda u, v: 0.03 * S.noise(u * 9, v * 4, 5, 3), [FLEECE], fine=(240, 90))
    neck = lambda u: (0.68 * np.sin(2 * np.pi * u), 0.04 - 0.62 * np.cos(2 * np.pi * u), 0.88 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    sweat = S.loop("Sweat", "Cloth", neck, (0.09, 0.08), 12, 5, side=(0, 0, 1), relief=lambda u, v: 0.014 * np.sin(2 * np.pi * (2 * v + 5 * u)), families=[RUST])
    ends = [S.bar(f"End{i}", "Cloth", [(0.05 * s, -0.66, 0.7), (0.12 * s, -0.66, 0.5), (0.18 * s, -0.62, 0.2 - 0.05 * i)], [(0.05, 0.03), (0.09, 0.02), (0.12, 0.014)], side=(1, 0, 0), fine_family=RUST, smooth=2) for i, s in enumerate((-1, 1))]
    return _on("UpperTorso", [jack, pad, sweat, ends, _badge("Mark", (0.5, -0.565, 0.1), 0.2, OCHRE)])


def paver_belt():
    hide, dark = "Leather#7A583C~s3~h0.6", "Leather#46341F~s4~h0.5"
    sash = S.loop("Sash", "Cloth", lambda u: (*_hug(u, 1.05, 0.58, 0.555), 0.06 + 0 * u), (0.2, 0.03), 24, 4, side=(0, 0, 1), square=4, families=[RUST, RUST_DARK], relief=lambda u, v: 0.014 * np.sin(2 * np.pi * 7 * v + 1.5 * np.sin(4 * np.pi * u)), region=lambda u, v: 0 * u.astype(int))
    skin = S.turned("Skin", "Leather", [(0, 0.3), (0.05, 0.28), (0.06, 0.18), (0.2, 0.0), (0.22, -0.18), (0.12, -0.32), (0, -0.34)], 9, squash=0.7, at=(0.64, -0.8, -0.34), rot=(0, 8, 0), fine_family=hide)
    sling = S.bar("Sling", "Leather", [(0.58, -0.58, 0.1), (0.61, -0.72, 0.08), (0.61, -0.79, -0.08)], [(0.035, 0.014)] * 3, side=(1, 0, 0), fine_family=dark)
    return _on("LowerTorso", [sash, skin, sling])


# --------------------------------------------------------------------------
# The coin layer: a tray of other people's coins, and one kept apart from the rest
# --------------------------------------------------------------------------
PLUM, PLUM_DARK = "Cloth#6E4A5E~s1.4", "Cloth#472F3E~s1.4"


def coinlayer_scarf():
    """A head wrap wound high, out of the way of the work."""
    def surf(u, v):
        az = (v - 0.5) * 360
        pol = np.interp(u, (0, 0.5, 0.8, 1), (0, 44, 66, 80 + 0 * 1)) + np.interp(u, (0, 0.5, 1), (0, 0, 1)) * 26 * np.clip(-np.cos(np.radians(az)), -0.3, 1)
        return _head(az, pol, np.interp(u, (0, 0.5, 0.8, 0.92, 1), (0.2, 0.24, 0.25, 0.2, 0.14)) + 0.03 * np.clip(-np.cos(np.radians(az)), 0, 1))
    wind = lambda u, v: np.sin(2 * np.pi * (4.5 * u + 1.2 * np.cos(2 * np.pi * v)))
    wrap = S.skin("Wrap", "Cloth", surf, (0, 0.2, 0.38, 0.52, 0.66, 0.8, 0.92, 1), np.linspace(0, 1, 19), 0.03, lambda u, v: 0.008 * wind(u, v), [PLUM, PLUM_DARK, SUN_THREAD], lambda u, v: np.where(wind(u, v) < -0.85, 1, np.where(np.abs(wind(u, v) - 0.9) < 0.06, 2, 0)), fine=(200, 420))
    knot = S.turned("Knot", "Cloth", [(0, 0.12), (0.12, 0.05), (0.13, -0.05), (0, -0.1)], 8, at=(0.36, -0.6, 0.72), rot=(40, 20, 0), fine_family=PLUM)
    return _on("Head", [wrap, knot, _button(PLUM_DARK, 0.835)])


def coinlayer():
    """The crew's red vest cut short, sleeves of road dust; a single coin sewn over the heart."""
    stitched = lambda u, v: (u > 0.9) & (np.abs((v * 60) % 1 - 0.5) < 0.25)
    cross = lambda v: np.abs(v - 0.46) < 0.006
    vest = _vest([RUST, RUST_DARK, SUN_THREAD], relief=lambda u, v: 0.008 * (u < 0.06), region=lambda u, v: np.where(stitched(u, v), 2, np.where((u < 0.06) | cross(v) | (u > 0.965), 1, 0)), low=-0.5)
    kept = _coin("Kept", (0.42, -0.575, 0.36), 0.11)
    ring = [S.stud((0.42 + 0.17 * np.sin(a), -0.565, 0.36 + 0.17 * np.cos(a)), 0.018, THREAD, 0) for a in np.linspace(0, 2 * np.pi, 12, endpoint=False)]
    strap = [S.bar(f"TrayStrap{i}", "Leather", [(x * 0.5, -0.8, -0.86), (x * 0.56, -0.6, -0.1), (x * 0.6, -0.57, 0.68), (x * 0.6, -0.4, 0.84), (x * 0.56, 0.4, 0.84), (x * 0.5, 0.57, 0.68), (-x * 0.5, 0.58, -0.7)], [(0.05, 0.014)] * 7, side=(1, 0, 0), fine_family=HIDE_DARK, follow=True) for i, x in enumerate((-1, 1))]
    return _on("UpperTorso", [vest, kept, ring, strap, _badge("Mark", (-0.36, -0.56, 0.3), 0.19, RUST_DARK)])


def coinlayer_tray():
    """A shallow wooden tray at the waist, in three bins: copper, silver, a little gold."""
    wood, inside = "Timber#8E6A44~g~s2", "Timber#6A4C30~g~s2"
    y0, z0, w, d = -0.98, 0.02, 1.5, 0.66
    parts = [_box("Floor", "Timber", (w, d, 0.05), (0, y0, z0 - 0.1), inside)]
    parts += [_box(f"Long{i}", "Timber", (w + 0.06, 0.05, 0.22), (0, y0 + (i - 0.5) * d, z0), wood) for i in range(2)] + [_box(f"Short{i}", "Timber", (0.05, d, 0.22), ((i - 0.5) * w, y0, z0), wood) for i in range(2)] + [_box(f"Bin{x}", "Timber", (0.03, d, 0.17), (x, y0, z0 - 0.02), wood) for x in (-0.22, 0.32)]
    rng = np.random.default_rng(4)
    heap = []
    for (a, b), fam, n in (((-0.68, -0.28), COPPER_COIN, 9), ((-0.15, 0.25), SILVER_COIN, 8), ((0.4, 0.68), None, 5)):
        fill = S.detail(_box("Fill", "Timber", (b - a + 0.08, d - 0.08, 0.06), ((a + b) / 2, y0, z0 - 0.02), fam or "Gold~r0.9~h0.15")[1])
        heap.append(fill)
        for k in range(n):
            at = (rng.uniform(a, b), y0 + rng.uniform(-0.24, 0.24), z0 + 0.05 + 0.04 * (k % 3))
            r = 0.115
            fine = [(0, -0.004), (r * 0.26, -0.004), (r * 0.27, 0.012), (r * 0.74, 0.01), (r * 0.8, 0.02), (r * 0.97, 0.02), (r, 0.008), (r, -0.012)]
            heap += [forge.place(o, at=at, rot=(rng.uniform(-24, 24), rng.uniform(-24, 24), 0)) for o in S.turned(f"Heap{fam}{k}", "Bone" if fam else "Gold", [(0, 0.012), (r, 0.012), (r, -0.012)], 7, fine_family=fam or "Gold~r0.9~h0.15", fine_profile=fine, weight=1.3)]
    hide, dark = "Leather#7A583C~s3~h0.6", "Leather#46341F~s4~h0.5"
    trowel = [_rod("Setter", (0.92, -0.7, -0.5), (0.9, -0.68, 0.0), 0.04, OAK), _box("SetterFoot", "Iron", (0.16, 0.16, 0.06), (0.925, -0.7, -0.52), STEEL)]
    return _on("LowerTorso", [parts, heap, _belt("Belt", 0.02, hide, dark, 0.1, 0.57), trowel])


# --------------------------------------------------------------------------
# The novice: a robe cut for somebody taller, a map, and six months to walk; one stroke on the strap for every week
# --------------------------------------------------------------------------
def novice():
    undyed, seam = "Cloth#CDBD98~s1.5", "Cloth#94815A~s1.5"
    cape = _cape("Capelet", [undyed, seam], 0.3, 0.12, 0.06, lambda u, v: (_edge(u, v) < 0.06).astype(int), lambda u, v: 0.008 * (_edge(u, v) < 0.06), 1.2, 5)
    neck = lambda u: (0.76 * np.sin(2 * np.pi * u), 0.12 - 0.68 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2 + 0.05 * np.clip(-np.cos(2 * np.pi * u), 0, 1))
    hood = S.loop("Hood", "Cloth", neck, (0.15, 0.14), 14, 6, side=(0, 0, 1), square=2.4, relief=lambda u, v: 0.016 * np.sin(2 * np.pi * (2 * v + 4 * u)), families=[undyed])
    bag = "Leather#8A6242~s3~h0.6"
    strap = _strap("BagStrap", 0.6, -0.8, -0.62, bag, 0.075, 0.06)
    y = -0.665
    strokes = []
    for k in range(14):  # weeks walked; the rest of the strap is still bare
        t = 0.14 + 0.05 * k
        x, z = 0.6 - 1.4 * t, 0.68 - 1.3 * t
        strokes.append(S.detail(S.bar(f"Week{k}", "Bone", [(x - 0.045, y, z - 0.045), (x + 0.045, y, z + 0.045)], [(0.014, 0.01)] * 2, side=(1, 0, -1), fine_family="Bone#EDE6D2~r1~h0")[1]))
    return _on("UpperTorso", [cape, hood, strap, strokes, _badge("Mark", (0, -0.535, 0.0), 0.24, OCHRE)])


def novice_robe():
    """Undyed wool to the knee, taken up with big stitches; the map tube and a very small purse."""
    undyed, seam, mud = "Cloth#CDBD98~s1.5", "Cloth#94815A~s1.5", "Cloth#8A7450~s1.8"
    tuck = lambda u: np.abs(u - 0.76) < 0.016
    big = lambda u, v: _stitch(v * 6.4, (u - 0.72) * 1.4, 0.014, 0.16)
    muddy = lambda u, v: u > 0.93 + 0.05 * np.sin(v * 41) * np.sin(v * 17)
    split = lambda u, v: (np.abs(v - 0.5) < 0.004) & (u > 0.3)
    robe = _skirt("Robe", (1.05, 0.565), (1.2, 0.86), 1.5, 6, [undyed, seam, THREAD, mud], lambda u, v: np.where(big(u, v), 2, np.where(tuck(u) | split(u, v), 1, np.where(muddy(u, v), 3, 0))), lambda u, v: 0.02 * (u > 0.76) + 0.008 * big(u, v))
    rope = S.loop("Rope", "Cloth", lambda u: (*_hug(u, 1.075, 0.62, 0.61), 0.12 + 0 * u), (0.045, 0.04), 24, 5, side=(0, 0, 1), relief=lambda u, v: 0.012 * np.sin(2 * np.pi * (2 * v + 40 * u)), families=["Cloth#A88E5E~s3"])
    ends = [S.bar(f"RopeEnd{i}", "Cloth", [(0.12, -0.68, 0.1), (0.14 + 0.08 * i, -0.72, -0.2), (0.12 + 0.12 * i, -0.76, -0.62 - 0.1 * i)], [(0.032, 0.032)] * 3, segs=5, square=2, fine_family="Cloth#A88E5E~s3") for i in range(2)]
    satchel = [_box("Satchel", "Leather", (0.62, 0.2, 0.5), (-0.78, -0.8, -0.28), "Leather#8A6242~s3~h0.6", (0, 4, 14)), _box("Flap", "Leather", (0.66, 0.05, 0.32), (-0.76, -0.93, -0.18), "Leather#6E4C32~s3~h0.6", (0, 4, 14))]
    chart = [S.turned("Map", "Cloth", [(0, 0.46), (0.085, 0.46), (0.085, -0.46), (0, -0.46)], 8, at=(-0.8, -0.82, 0.08), rot=(0, 74, 14), fine_family="Cloth#E4D8B8~s3"), S.loop("MapTie", "Cloth", lambda u: (-0.8 + 0 * u, -0.82 + 0.1 * np.sin(2 * np.pi * u), 0.08 + 0.1 * np.cos(2 * np.pi * u)), (0.03, 0.012), 8, 4, side=(1, 0, 0), families=[BRICK])]
    purse = _pouch("Purse", (0.6, -0.78, -0.2), 0.14, 0.18, HIDE)
    return _on("LowerTorso", [robe, rope, ends, satchel, chart, purse])


# --------------------------------------------------------------------------
# The road priest: the order's full robe, a stole of the sun, a bedroll; walks on into Beleth in the morning
# --------------------------------------------------------------------------
PINE, PINE_DARK = "Cloth#4E6152~s1.4", "Cloth#33423A~s1.4"


def priest():
    """A pine-green cloak for the snow line; over it the priest's stole with the sun and the road worked into it."""
    paint = lambda u, v: np.where(_edge(u, v) < 0.05, 1, np.where(u + 0.12 * S.noise(v * 18, u * 4, 1.6, 7) > 1.03, 2, 0))
    cloak = _cape("Cloak", [PINE, PINE_DARK, "Cloth#8A8268~s1.8"], -0.35, -1.9, 0.14, paint, lambda u, v: 0.01 * (_edge(u, v) < 0.05), 1.22)
    neck = lambda u: (0.75 * np.sin(2 * np.pi * u), 0.12 - 0.68 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2 + 0.05 * np.clip(-np.cos(2 * np.pi * u), 0, 1))
    hood = S.loop("Hood", "Cloth", neck, (0.14, 0.13), 14, 6, side=(0, 0, 1), square=2.4, relief=lambda u, v: 0.016 * np.sin(2 * np.pi * (2 * v + 4 * u)), families=[PINE_DARK])
    stoles = []
    for i, x in enumerate((-1, 1)):
        surf = lambda u, v, x=x: (x * (0.3 + 0.06 * u) + (v - 0.5) * 0.34, -np.interp(u, (0, 0.32, 0.6, 1), (0.6, 0.61, 0.76, 0.98)), 0.72 - 2.5 * u)
        rim = lambda u, v: np.minimum(np.minimum(v, 1 - v) * 0.34, (1 - u) * 2.5) < 0.03
        sun = lambda u, v: _sun((v - 0.5) * 0.34 / 0.14, (0.86 - u) * 2.5 / 0.14)
        road = lambda u, v: (np.abs(v - 0.5) < 0.07) & (np.abs((u * 14) % 1 - 0.5) < 0.24) & (u < 0.76)  # coin after coin, on to the sun
        kind = lambda u, v, rim=rim, sun=sun, road=road: np.where(sun(u, v) | road(u, v), 2, np.where(rim(u, v), 1, 0))
        stoles.append(S.skin(f"Stole{i}", "Cloth", surf, (0, 0.32, 0.6, 1), (0, 0.5, 1), 0.03, lambda u, v, kind=kind: 0.008 * (kind(u, v) > 0), [CREAM, OCHRE_DARK, SUN_THREAD], kind, fine=(480, 90)))
    roll = S.turned("Bedroll", "Cloth", [(0, 0.8), (0.22, 0.78), (0.23, 0), (0.22, -0.78), (0, -0.8)], 9, at=(0, 0.98, 0.42), rot=(0, 90, 0), fine_family="Cloth#B9A682~s1.6")
    ties = [S.loop(f"RollTie{x}", "Leather", lambda u, x=x: (x + 0 * u, 0.98 + 0.245 * np.sin(2 * np.pi * u), 0.42 + 0.245 * np.cos(2 * np.pi * u)), (0.04, 0.014), 10, 4, side=(1, 0, 0), square=5, families=[HIDE_DARK]) for x in (-0.45, 0.45)]
    return _on("UpperTorso", [cloak, hood, stoles, roll, ties])


def priest_robe():
    """The ochre robe; a copy of the pages he signed out with, folded small behind the belt, and a cord of twelve coins to press on the way."""
    robe = _robe([OCHRE, OCHRE, OCHRE_DARK, "Cloth#8A7450~s1.8"], 0.2, 2.8, mark=False, hem_mud=0.9)
    folded = _box("Page", "Cloth", (0.26, 0.05, 0.4), (-0.52, -0.68, 0.2), "Cloth#E4D8B8~s3", (0, 8, 0))
    pts = [(0.62, -0.68, 0.06), (0.7, -0.76, -0.24), (0.76, -0.82, -0.55), (0.84, -0.8, -0.24), (0.88, -0.66, 0.06)]
    cord = S.bar("CoinCord", "Cloth", pts, [(0.018, 0.018)] * 5, fine_family=CORD, smooth=2)
    coins = [_coin(f"Strung{i}", (0.64 + 0.035 * i, -0.8 - 0.012 * (i % 2), -0.1 - 0.12 * i), 0.09) for i in range(5)]
    return _on("LowerTorso", [robe, _belt("Belt", 0.1, "Leather#6E4E34~s3~h0.6", "Leather#46301F~s4~h0.5", 0.09, 0.62), _buckle(0, 0.1, y=-0.665), folded, cord, coins])


# --------------------------------------------------------------------------
# The pilgrim: walks for two; carries a second bowl and presses a second coin
# --------------------------------------------------------------------------
HEATHER, HEATHER_DARK = "Cloth#8A7690~s1.4", "Cloth#5C4D62~s1.4"


def pilgrim_hood():
    dots = lambda u, v: (u > 0.8) & (u < 0.87) & (np.abs((v * 26) % 1 - 0.5) < 0.2)
    return _on("Head", _kerchief([CREAM, HEATHER], lambda u, v: ((u > 0.94) | dots(u, v)).astype(int), 88, 0.14))


def pilgrim():
    """A heather shawl crossed over the breast; a pilgrim's token board on it, one coin from each city, one place still empty."""
    weave = lambda u, v: (np.abs((u * 9) % 1 - 0.5) > 0.42) | (np.abs((v * 30) % 1 - 0.5) > 0.45)
    fringe = lambda u, v: (u > 0.93) & (((v * 130) % 1) > 0.65)
    shawl = _cape("Shawl", [HEATHER, HEATHER_DARK, "Cloth#B4A4B4~s1.6"], -0.42, -0.85, 0.035, lambda u, v: np.where(u > 0.93, 2, np.where(weave(u, v), 1, 0)), lambda u, v: -0.02 * fringe(u, v), 1.24, 6)
    board = _box("Board", "Timber", (0.62, 0.05, 0.24), (0, -0.83, 0.16), "Timber#6E4E34~g~s2")
    pins = [_coin("Pin0", (-0.2, -0.865, 0.16), 0.08), S.turned("Pin1", "Bone", [(0, 0.014), (0.08, 0.014), (0.08, -0.01)], 8, at=(0, -0.865, 0.16), rot=(90, 0, 0), fine_family=SILVER_COIN)]
    empty = S.detail(S.turned("Empty", "Timber", [(0.055, 0.01), (0.08, 0.016), (0.08, -0.01), (0.055, -0.01)], 18, at=(0.2, -0.862, 0.16), rot=(90, 0, 0), fine_family="Timber#3E2C1E~s2")[1])
    cord = S.bar("BoardCord", "Cloth", [(-0.38, -0.74, 0.66), (-0.27, -0.82, 0.3), (-0.26, -0.85, 0.24)], [(0.016, 0.016)] * 3, fine_family=CORD), S.bar("BoardCord2", "Cloth", [(0.38, -0.74, 0.66), (0.27, -0.82, 0.3), (0.26, -0.85, 0.24)], [(0.016, 0.016)] * 3, fine_family=CORD)
    return _on("UpperTorso", [shawl, board, pins, empty, list(cord), _collar(HEATHER_DARK, 0.09)])


def pilgrim_skirt():
    wool, band, mud, patch = "Cloth#8C7E66~s1.5", "Cloth#B2A382~s1.5", "Cloth#5E5240~s1.6", "Cloth#8A7690~s1.8"
    muddy = lambda u, v: u > 0.9 + 0.05 * np.sin(v * 37) * np.sin(v * 13)
    sewn = lambda u, v: (np.abs(v - 0.42) < 0.035) & (np.abs(u - 0.55) < 0.08) | (np.abs(v - 0.63) < 0.03) & (np.abs(u - 0.72) < 0.06)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.3, 1.12), 2.7, 7, [wool, band, mud, patch], lambda u, v: np.where(muddy(u, v), 2, np.where(sewn(u, v), 3, np.where(np.abs(u - 0.8) < 0.015, 1, 0))), lambda u, v: 0.01 * sewn(u, v), train=0.08)
    bowls = [S.turned(f"Bowl{i}", "Timber", [(0, -0.1), (0.1, -0.1), (0.2, 0.0), (0.23, 0.1), (0.19, 0.1), (0, -0.02)], 10, at=(0.66 + 0.02 * i, -0.8 - 0.1 * i, -0.18 - 0.05 * i), rot=(62, 0, 14), fine_family=("Timber#8E6238~g~s2", "Timber#C09A68~g~s2")[i]) for i in range(2)]  # hers, dark with use; the other as good as new
    thong = S.bar("BowlThong", "Leather", [(0.62, -0.62, 0.14), (0.66, -0.76, 0.1), (0.68, -0.96, -0.08)], [(0.025, 0.014)] * 3, side=(1, 0, 0), fine_family=HIDE_DARK)
    bundle = _pouch("Bundle", (-0.62, -0.84, -0.28), 0.27, 0.32, "Cloth#B4A4B4~s1.6")
    sash = S.loop("Sash", "Cloth", lambda u: (*_hug(u, 1.075, 0.62, 0.61), 0.12 + 0 * u), (0.08, 0.03), 24, 4, side=(0, 0, 1), square=3, families=[HEATHER_DARK])
    return _on("LowerTorso", [skirt, sash, bowls, thong, bundle])


# --------------------------------------------------------------------------
# The carter: sheepskin, driving reins over the shoulder, a bell off the lead horse
# --------------------------------------------------------------------------
def carter_hat():
    felt, dark, band = "Cloth#5E4A3C~s1.4", "Cloth#7A6450~s1.4", "Leather#A07A4C~s4~h0.4"
    ribbon = lambda u: (u > 0.43) & (u < 0.515)
    worn = lambda u, v: (u > 0.965) | (S.noise(v * 14, u * 5, 1.3, 9) > 0.74) & (u > 0.55)
    hat = _hat([felt, dark, band], 1.12, 0.74, -0.06, lambda u, v: np.where(ribbon(u), 2, np.where(worn(u, v), 1, 0)), lambda u, v: 0.02 * ribbon(u), wave=0.12)
    quill = S.bar("Feather", "Cloth", [(0.66, -0.3, 0.42), (0.86, -0.1, 0.72), (0.98, 0.22, 0.98)], [(0.02, 0.012), (0.1, 0.014), (0.02, 0.01)], side=(0, 1, 0.4), square=2, fine_family="Cloth#4E7480~s2", smooth=3)
    return _on("Head", [hat, quill])


def carter():
    hide, fleece = "Leather#9A7450~s3~h0.6", FLEECE
    open_ = lambda u, v: np.abs(v - 0.5) < 0.045 + 0.03 * (1 - u)
    trim = lambda u, v: np.abs(np.abs(v - 0.5) - 0.045 - 0.03 * (1 - u)) < 0.03
    vest = _vest([hide, fleece, "Cloth#7A8C92~s1.5"], relief=lambda u, v: np.where(trim(u, v) | (u < 0.09) | (u > 0.92), 0.008 + 0.012 * S.noise(v * 30, u * 7, 5, 3), 0) - 0.01 * open_(u, v),
                 region=lambda u, v: np.where(trim(u, v) | (u < 0.09) | (u > 0.92), 1, np.where(open_(u, v), 2, 0)))
    roll = _collar(fleece, 0.09)
    reins = []
    for i in range(3):
        k = 0.075 * i
        pts = [(-0.64 + k * 0.4, 0, 0.88 + 0.02 * i), (-0.62 + k, -0.5, 0.82), (-0.45 + k, -0.61, 0.5), (0.06 + k, -0.62, -0.05), (0.62 + k * 0.6, -0.6, -0.5), (0.99, -0.45, -0.7), (1.03, 0, -0.76), (0.99, 0.45, -0.7), (0.6 + k, 0.6, -0.4), (0.0 + k, 0.6, 0.15), (-0.6 + k, 0.52, 0.76), (-0.64 + k * 0.4, 0, 0.88 + 0.02 * i)]
        reins.append(S.bar(f"Rein{i}", "Leather", pts, [(0.034, 0.014)] * len(pts), side=(0.45, 0, -0.9), fine_family=("Leather#4E3828~s4~h0.4", "Leather#6A4A32~s4~h0.4")[i % 2], follow=True))
    bell = S.turned("Bell", "Brass", [(0, 0.12), (0.05, 0.11), (0.08, 0.0), (0.12, -0.1), (0, -0.1)], 9, at=(0.18, -0.72, -0.36), fine_family=K.BRASS, fine_profile=[(0, 0.12), (0.045, 0.11), (0.07, 0.03), (0.085, -0.03), (0.12, -0.09), (0.12, -0.11), (0.09, -0.1), (0.07, -0.02), (0, 0)])
    ribbon = S.bar("BellRibbon", "Cloth", [(0.2, -0.65, -0.14), (0.18, -0.7, -0.24)], [(0.05, 0.014)] * 2, side=(1, 0, 0), fine_family="Cloth#4E7480~s2")
    return _on("UpperTorso", [vest, roll, reins, bell, ribbon])


def carter_belt():
    """A plaid blanket belted on against the box seat, a hoof pick, bread and an onion in a cloth."""
    base, dark, light = "Cloth#4E7480~s1.5", "Cloth#34505A~s1.5", "Cloth#C8B27A~s1.6"
    a = lambda u, v: np.abs((v * 16) % 1 - 0.5) < 0.12
    b = lambda u, v: np.abs((u * 5) % 1 - 0.5) < 0.12
    thin = lambda u, v: (np.abs((v * 16) % 1 - 0.5) > 0.47) | (np.abs((u * 5) % 1 - 0.5) > 0.47)
    kilt = _skirt("Blanket", (1.06, 0.575), (1.18, 0.8), 1.12, 6, [base, dark, light], lambda u, v: np.where(thin(u, v), 2, np.where(a(u, v) | b(u, v), 1, 0)), lambda u, v: -0.02 * (u > 0.95) * (((v * 110) % 1) > 0.65))
    food = _pouch("Food", (-0.6, -0.84, -0.24), 0.24, 0.28, "Cloth#D9CDB2~s1.6")
    pick = [_rod("PickGrip", (0.62, -0.8, 0.06), (0.63, -0.82, -0.26), 0.034, OAK), S.bar("PickHook", "Iron", [(0.63, -0.82, -0.26), (0.64, -0.83, -0.44), (0.72, -0.84, -0.52)], [(0.022, 0.022), (0.02, 0.02), (0.012, 0.012)], fine_family=STEEL, smooth=2)]
    loop = S.bar("PickLoop", "Leather", [(0.5, -0.62, 0.0), (0.56, -0.86, 0.0), (0.7, -0.86, 0.0), (0.76, -0.62, 0.0)], [(0.045, 0.014)] * 4, side=(0, 0, 1), fine_family=HIDE_DARK)
    return _on("LowerTorso", [kilt, _belt("Belt", 0.08, "Leather#5E4230~s3~h0.6", "Leather#3A2A20~s4~h0.5", 0.12, 0.62), _buckle(0, 0.08, y=-0.665), food, pick, loop])


# --------------------------------------------------------------------------
# Held in the work poses, in studs, built round the point where the hand (or both hands) holds them
# --------------------------------------------------------------------------
def _prop(parts):
    parts = S._flat(parts)
    S._select(parts)
    S.bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return parts


def staff():
    return _prop([S.bar("Staff", "Timber", [(0.03, 0, -3.5), (-0.02, 0.03, -1), (0.03, -0.02, 1.2), (0, 0, 2.6)], [(0.06, 0.06), (0.065, 0.065), (0.07, 0.07), (0.09, 0.09)], segs=6, square=2, fine_family="Timber#7E5C3C~g~s2", smooth=2),
                  _coin("StaffCoin", (0, -0.1, 2.3), 0.12), S.turned("Ferrule", "Iron", [(0, 0.12), (0.085, 0.12), (0.06, -0.1), (0, -0.1)], 7, at=(0.03, 0, -3.45), fine_family=IRON)])


def tamper():
    """A pole with a cross grip and a heavy oak foot. Held at the grip, both hands."""
    return _prop([_rod("Pole", (0, 0, -3.3), (0, 0, 0.05), 0.075), _rod("Grip", (-0.95, 0, 0), (0.95, 0, 0), 0.075, "Timber#8E6238~g~s2"),
                  S.turned("Foot", "Timber", [(0, 0.35), (0.3, 0.32), (0.36, -0.3), (0, -0.33)], 8, at=(0, 0, -3.4), fine_family="Timber#8E6A44~g~s2"),
                  [S.loop(f"Hoop{z}", "Iron", lambda u, z=z, r=r: (r * np.sin(2 * np.pi * u), r * np.cos(2 * np.pi * u), z + 0 * u), (0.05, 0.02), 10, 4, side=(0, 0, 1), families=[IRON]) for z, r in ((-3.22, 0.325), (-3.6, 0.36))]])


def bricks():
    """An armful on a carrying board. The hands are at both ends of the board."""
    out = [_box("Board", "Timber", (2.5, 0.8, 0.08), (0, 0, 0), OAK)]
    for row in range(3):
        for i in range(4 - (row == 2)):
            for j in range(2):
                out.append(_box(f"Brick{row}{i}{j}", "Bone", (0.44, 0.36, 0.21), (-0.72 + 0.48 * i + 0.1 * (row % 2) + 0.03 * j, -0.19 + 0.38 * j, 0.15 + 0.22 * row), (CLAY, "Bone#B07A58~r1.5~h0.4", "Bone#8E5640~r1.5~h0.4")[(row + 2 * i + j) % 3], (0, 0, 3 * (-1) ** (i + row))))
    return _prop(out)


def bowl():
    """Soup, steaming hot, in a wooden bowl."""
    return _prop([S.turned("Bowl", "Timber", [(0, -0.17), (0.18, -0.17), (0.34, 0.0), (0.4, 0.15), (0.35, 0.15), (0, 0.08)], 12, fine_family="Timber#A87A4C~g~s2"),
                  S.turned("Soup", "Bone", [(0, 0.1), (0.35, 0.1), (0.33, 0.05)], 12, fine_family="Bone#C08A48~r0.5~h0.1"),
                  [S.stud((x, y, 0.1), 0.05, fam, 0) for x, y, fam in ((0.1, 0.05, "Bone#D8602E~r1"), (-0.12, 0.1, "Cloth#5E7446~s2"))]])


def ladle():
    return _prop([S.bar("Ladle", "Timber", [(0, 0, 0.7), (0, 0, 0), (0, -0.05, -0.9)], [(0.05, 0.03), (0.04, 0.03), (0.045, 0.035)], side=(1, 0, 0), fine_family="Timber#8E6238~g~s2", smooth=2),
                  S.turned("Scoop", "Timber", [(0, -0.15), (0.16, -0.1), (0.21, 0.06), (0.17, 0.06), (0, 0.02)], 10, at=(0, -0.16, -0.98), fine_family="Timber#8E6238~g~s2")])


def book():
    """The guest book, open."""
    cover, page = "Leather#5E3A2A~s3~h0.6", "Cloth#E6DCC2~s3"
    lines = [S.detail(o) for s in (-1, 1) for k in range(7) for o in _box(f"Line{s}{k}", "Cloth", (0.44 - 0.08 * (k % 3), 0.012, 0.012), (s * 0.36 - 0.03 * (k % 3), 0.32 - 0.1 * k, 0.085), "Cloth#4E4034~s3")[1:]]
    ribbons = [S.bar(f"Ribbon{i}", "Cloth", [(x, -0.4, 0.05), (x + 0.02, -0.56, 0.02), (x, -0.62, -0.25 - 0.08 * (i % 2))], [(0.03, 0.007)] * 3, side=(1, 0, 0), fine_family="Cloth#A8322C~s3") for i, x in enumerate((-0.4, -0.15, 0.2, 0.5))]
    return _prop([_box("Cover", "Leather", (1.5, 1.04, 0.05), (0, 0, -0.03), cover), [_box(f"Leaf{s}", "Cloth", (0.68, 0.94, 0.1), (0.36 * s, 0, 0.04), page, (0, -5 * s, 0)) for s in (-1, 1)], lines, ribbons])


def quill():
    return _prop([S.bar("Quill", "Cloth", [(0, -0.02, -0.3), (0.02, 0, 0.0), (0.08, 0.08, 0.36), (0.16, 0.14, 0.6)], [(0.01, 0.008), (0.014, 0.01), (0.09, 0.012), (0.01, 0.008)], side=(1, 0, 0), square=2, fine_family="Cloth#E8E2D2~s3", smooth=2)])


def setter():
    """The short mallet that presses the coins home."""
    return _prop([_rod("Handle", (0, 0, 0.15), (0, 0, -0.55), 0.045), S.turned("Head", "Timber", [(0, 0.24), (0.15, 0.24), (0.165, 0), (0.15, -0.24), (0, -0.24)], 9, at=(0, 0, -0.62), rot=(90, 0, 0), fine_family="Timber#8E6238~g~s2")])


def coin():
    return _prop([_coin("HeldCoin", (0, 0, 0), 0.15)])


def trowel():
    steel = STEEL
    blade = S.slab("Blade", "Iron", lambda s, t: ((t - 0.5) * 2 * np.interp(s, (0, 0.12, 0.3, 1), (0.1, 0.24, 0.25, 0.01)), -0.3 - 0.75 * s), lambda s, t: 0.018 + 0 * s, (0, 0.12, 0.3, 1), (0, 0.5, 1), families=[steel, "Rock#C2BCB0~s2"],
                   region=lambda s, t: (s + 0.35 * S.noise(s * 3, t * 3, 2.2, 6) > 0.6).astype(int), fine=(80, 60))
    return _prop([_moved(blade, (0, -0.12, 0)), S.bar("Neck", "Iron", [(0, 0, 0.0), (0, 0.02, -0.18), (0, -0.12, -0.34)], [(0.025, 0.025)] * 3, fine_family=steel, smooth=2), _rod("Grip", (0, 0, 0.28), (0, 0, -0.06), 0.055)])


def flag():
    """One of Sefa's flags, unrolled."""
    pole = _rod("Pole", (0, 0, -0.9), (0, 0, 2.1), 0.045)
    cloth = S.skin("Flag", "Cloth", lambda u, v: (1.35 * u, 0.12 * np.sin(4.2 * u) * u, 2.05 - 1.0 * v + 0.05 * np.sin(5 * u)), np.linspace(0, 1, 7), (0, 0.5, 1), 0.03, lambda u, v: 0.0 * u, [FLAG_RED, CREAM], lambda u, v: (v > 1.05 - 0.9 * u).astype(int), fine=(160, 90))
    return _prop([pole, cloth])


def bench():
    """A plain bench to rest on, seat at 1.5 studs. Built round the middle of the seat's top."""
    oak = "Timber#8E6A44~g~s2"
    return _prop([_box("Seat", "Timber", (3.4, 1.1, 0.16), (0, 0, -0.08), oak), [_box(f"Leg{x}{y}", "Timber", (0.18, 0.18, 1.35), (x, y, -0.83), oak) for x in (-1.4, 1.4) for y in (-0.36, 0.36)], _box("Rail", "Timber", (2.8, 0.1, 0.14), (0, 0, -1.0), oak)])


ITEMS = {"NpcHild": hild, "NpcHildRobe": hild_robe, "NpcPerrinCap": perrin_cap, "NpcPerrin": perrin, "NpcPerrinApron": perrin_apron, "NpcBerit": berit, "NpcBeritRobe": berit_robe,
         "NpcDorrin": dorrin, "NpcDorrinBelt": dorrin_belt, "NpcSefaScarf": sefa_scarf, "NpcSefa": sefa, "NpcSefaBelt": sefa_belt, "NpcMasonCap": mason_cap, "NpcMason": mason,
         "NpcPaverHat": paver_hat, "NpcPaver": paver, "NpcPaverBelt": paver_belt, "NpcCoinlayerScarf": coinlayer_scarf, "NpcCoinlayer": coinlayer, "NpcCoinlayerTray": coinlayer_tray,
         "NpcNovice": novice, "NpcNoviceRobe": novice_robe, "NpcPriest": priest, "NpcPriestRobe": priest_robe, "NpcPilgrimHood": pilgrim_hood, "NpcPilgrim": pilgrim, "NpcPilgrimSkirt": pilgrim_skirt,
         "NpcCarterHat": carter_hat, "NpcCarter": carter, "NpcCarterBelt": carter_belt}
PROPS = {"PropStaff": staff, "PropTamper": tamper, "PropBricks": bricks, "PropBowl": bowl, "PropLadle": ladle, "PropBook": book, "PropQuill": quill, "PropSetter": setter, "PropCoin": coin, "PropTrowel": trowel, "PropFlag": flag, "PropBench": bench}
_LOW = ("Robe", "Apron", "Belt", "Tray", "Skirt")
UNIT_OF = {n: "Head" if n.endswith(("Cap", "Scarf", "Hat", "Hood")) else "LowerTorso" if n.endswith(_LOW) else "UpperTorso" for n in ITEMS}
ITEMS |= PROPS
MAP_SIZE = {name: 256 if name in PROPS else 512 for name in ITEMS}
S.CAGE_OF.update({n: 0.09 if u == "LowerTorso" else 0.05 for n, u in UNIT_OF.items()})
