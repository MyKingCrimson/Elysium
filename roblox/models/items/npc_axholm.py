"""The people of Axholm, the foresters' town where the great pines are felled for Dalbry's shipyards.

Purpose: a wedge on a cord for everybody who works the timber, one woven border (pines, red and cream) on whatever is made at home, fur from the
passes of Houlgate at the neck, strap dresses with two brooches, tar and resin on the aprons. PROPS are what they hold and work on.
Quest rule for Axholm: nobody says what its ships sail out for. A seller, a sail and a silence, no more. No fur here is a wolf's: wolves are holy in the north-west.
Dependencies: sculpt.py, forge.py, npc_gear.py, npc_road.py, npc_waystations.py, npc_villagers.py. Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP, PROPS.
"""
from __future__ import annotations

import numpy as np

import sculpt as S
from npc_gear import _drop, _hug, _on, _round, _skirt
from npc_road import _belt, _pouch
from npc_villagers import BARK, HEARTWOOD, WAIST, WAISTBAND, _basket, _knit_cap, _log, _sash, _trestle, _waist
from npc_waystations import _box, _buckle, _cape, _edge, _moved, _prop, _rod, _strap

WORKSHOP = S
RED, RED_DARK, CREAM = "Cloth#A8432F~s1.6", "Cloth#74301F~s1.6", "Cloth#E6DABA~s1.6"
GREY_WOOL, GREY_WOOL_DARK = "Cloth#A9A392~s2~h1.1", "Cloth#7C7667~s2~h1.1"
WOAD, WOAD_DARK, LICHEN, LICHEN_DARK = "Cloth#5E7C92~s1.7", "Cloth#3E566A~s1.7", "Cloth#B98E48~s1.7", "Cloth#7E5E2C~s1.7"
LINEN, MUD = "Cloth#DCD0B2~s1.5", "Cloth#7A6A52~s1.6"
HARE, HARE_DARK, HARE_PALE = "Cloth#A5906F~s2.6~h1.4", "Cloth#83694C~s2.6~h1.4", "Cloth#CDBD9E~s2.6~h1.4"
FELT, FELT_SEAM = "Cloth#5E6E54~s1.5", "Cloth#38452F~s1.5"
HIDE, HIDE_RIM = "Leather#8A5E3A~s3~h0.6", "Leather#4A3222~s4~h0.5"
BRONZE, BRONZE_DARK = "Bone#C08A44~r0.55~h0.2", "Bone#6E4A22~r0.8~h0.2"
TAR, TAR_WET, TARRED_HIDE = "Bone#1E1A18~r0.35~h0.2", "Bone#2E2620~r0.25~h0.1", "Leather#9A7048~s2.4~h0.6"
PALE_WOOD, PALE_WOOD_DARK, IRON = "Cloth#E3C48E~s0.8", "Cloth#BF955C~s0.8", "Bone#7C7A76~r0.7~h0.3"
MOSS, MOSS_DARK, PEAT, PEAT_DARK = "Cloth#6C7350~s1.8", "Cloth#4C5338~s1.8", "Cloth#7A5E46~s2~h1.1", "Cloth#523C2C~s2~h1.1"
FELT_BROWN, FELT_RED = "Cloth#86684A~s1.5", "Cloth#8E4436~s1.5"
SEA_GREY, SEA_DEEP, SALT = "Cloth#76858A~s1.8~h0.8", "Cloth#55646B~s1.8~h0.8", "Cloth#C6CCC6~s2~h0.8"
NEEDLE, NEEDLE_DARK, SOIL = "Cloth#4E7A48~s1.8", "Cloth#335A36~s1.8", "Bone#5A4030~r1.6~h0.8"


def _pines(u, v, top: float, low: float, turns: float):
    """The town's border between u = top and u = low: 0 nothing, 1 the red ground, 2 cream pines and edges."""
    t = (u - top) / (low - top)
    across = np.abs((v * turns) % 1 - 0.5)
    tree = (t > 0.18) & (t < 0.82) & (across < 0.1 + 0.36 * (((t - 0.18) / 0.32) % 1) * (0.55 + 0.45 * (t > 0.5)))
    line = (np.abs(t - 0.06) < 0.05) | (np.abs(t - 0.94) < 0.05)
    return np.where((t < 0) | (t > 1), 0, np.where(tree | line, 2, 1))


def _fur(u, v, across: float, down: float):
    """Hair by hair, lying along u: about -1 in the gaps, 1 on the longest locks; across, down = how many."""
    lock = S.noise(v * across * 0.32, u * down * 0.5, 1.0, 7)
    hair = S.noise(v * across + 3 * lock, u * down, 1.0, 11)
    return 1.1 * hair + 0.9 * lock - 1.0


def _boss(name: str, at, r: float, dome: float, families, mark) -> object:
    """A round piece of metal on the chest, facing -y, domed in the middle; mark(x, z) = what is worked into it, x and z in studs."""
    flat = lambda u, v: (-r * u * np.sin(2 * np.pi * v), r * u * np.cos(2 * np.pi * v))
    def surf(u, v):
        x, z = flat(u, v)
        return at[0] + x, at[1] - dome * (1 - np.clip(u, 0, 1) ** 2) ** 0.6, at[2] + z
    return S.skin(name, "Brass", surf, (0, 0.55, 0.85, 1), np.linspace(0, 1, 11), 0.02, lambda u, v: 0.012 * mark(*flat(u, v)), families, lambda u, v: mark(*flat(u, v)).astype(int), fine=(70, 160))


# --------------------------------------------------------------------------
# What several of them wear
# --------------------------------------------------------------------------
def wedge_cord():
    """The wedge that brought down their first tree, on a plaited cord. It never goes back into a trunk."""
    neck = lambda u: (0.67 * np.sin(2 * np.pi * u), 0.09 - 0.6 * np.cos(2 * np.pi * u), 0.9 - 0.18 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)  # close to the chest: a beard falls over it
    roll = S.loop("Cord", "Cloth", neck, (0.055, 0.055), 14, 5, side=(0, 0, 1), relief=lambda u, v: 0.02 * np.sin(2 * np.pi * (2 * v + 34 * u)), families=[RED, CREAM], region=lambda u, v: (np.sin(2 * np.pi * (2 * v + 34 * u)) > 0.45).astype(int))
    hang = [S.bar(f"Hang{s}", "Cloth", [(0.34 * s, -0.55, 0.7), (0.17 * s, -0.56, 0.42), (0.02 * s, -0.66, 0.2)], [(0.03, 0.024)] * 3, segs=5, square=2, fine_family=RED) for s in (-1, 1)]
    grain = lambda u, v: np.abs((v * 7 + 0.4 * np.sin(u * 5)) % 1 - 0.5) > 0.42
    notch = lambda u, v: (np.abs((u * 14) % 1 - 0.5) > 0.36) & (u > 0.3) & (u < 0.62) & (v < 0.3)
    width, thick = (lambda u: 0.19 - 0.045 * u), (lambda u: 0.085 * (1 - u) + 0.012)
    faces = [S.skin(f"Wedge{s}", "Timber", lambda u, v, s=s: ((v - 0.5) * 2 * width(u) * -s, -0.7 + s * thick(u), 0.24 - 0.68 * u), (0, 1), (0, 1), 0.0, lambda u, v: -0.014 * notch(u, v), [HEARTWOOD, "Cloth#C4935A~s0.8", BARK],
                    lambda u, v: np.where(notch(u, v), 2, np.where(grain(u, v), 1, 0)), fine=(180, 90)) for s in (-1, 1)]
    core = S.bar("Core", "Timber", [(0, -0.7, 0.245), (0, -0.7, -0.44)], [(0.188, 0.08), (0.142, 0.012)], side=(1, 0, 0), square=10, fine_family=PALE_WOOD_DARK)
    lash = S.loop("Lash", "Cloth", lambda u: (0.19 * np.sin(2 * np.pi * u), -0.7 + 0.1 * np.cos(2 * np.pi * u), 0.15 + 0 * u), (0.05, 0.02), 10, 4, side=(0, 0, 1), square=4, families=[RED])
    return _on("UpperTorso", [roll, hang, core, faces, lash])


def fur_cape():
    """Hare from the passes of Houlgate, worn hair outward over the shoulders, shut with one bone toggle."""
    fluff = lambda u, v: _fur(u, v, 230, 9)
    cape = _cape("Fur", [HARE, HARE_DARK, HARE_PALE], 0.22, -0.12, 0.075, lambda u, v: np.where(_edge(u, v) < 0.05, 2, np.where(fluff(u, v) < -0.3, 1, np.where(fluff(u, v) > 0.5, 2, 0))), lambda u, v: 0.035 * fluff(u, v) + 0.03 * (_edge(u, v) < 0.05), 1.2, 4)
    neck = lambda u: (0.72 * np.sin(2 * np.pi * u), 0.07 - 0.64 * np.cos(2 * np.pi * u), 0.9 - 0.22 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    tuft = lambda u, v: _fur(v, u, 190, 5)
    ruff = S.loop("Ruff", "Cloth", neck, (0.13, 0.12), 16, 6, side=(0, 0, 1), relief=lambda u, v: 0.03 * tuft(u, v), families=[HARE_PALE, HARE], region=lambda u, v: (tuft(u, v) < -0.1).astype(int))
    toggle = [_rod("Toggle", (-0.2, -0.76, 0.5), (0.2, -0.76, 0.5), 0.05, "Bone#E0D2AC~r1~h0.2", "Bone", 6), S.loop("Eye", "Leather", lambda u: (0.13 * np.sin(2 * np.pi * u), -0.75 + 0 * u, 0.5 + 0.09 * np.cos(2 * np.pi * u)), (0.025, 0.02), 9, 4, families=[HIDE_RIM])]
    return _on("UpperTorso", [cape, ruff, toggle])


def fur_cap():
    """Four pieces of felt sewn to a point, a brim of hare that stays clear of the eyes."""
    at = (0, 0.12, 0.36, 0.6, 0.78, 1)

    def crown(u, v):
        a = 2 * np.pi * v
        r, z = np.interp(u, at, (0.01, 0.2, 0.5, 0.7, 0.75, 0.77)), np.interp(u, at, (1.14, 1.08, 0.86, 0.56, 0.36, 0.2))
        return r * np.sin(a), r * np.cos(a) + 0.03, z
    seam = lambda u, v: np.abs((v * 4 + 0.5) % 1 - 0.5) < 0.03 + 0.05 * (1 - u)
    cap = S.skin("Crown", "Cloth", crown, at, np.linspace(0, 1, 17), 0.045, lambda u, v: 0.02 * seam(u, v), [FELT, RED], lambda u, v: seam(u, v).astype(int), fine=(180, 420))
    ring = lambda u: (0.79 * np.sin(2 * np.pi * u), 0.03 - 0.8 * np.cos(2 * np.pi * u), 0.45 - 0.26 * np.clip(-np.cos(2 * np.pi * u), 0, 1))
    tuft = lambda u, v: _fur(v, u, 200, 5)
    brim = S.loop("Brim", "Cloth", ring, (0.17, 0.1), 18, 7, side=(0, 0, 1), relief=lambda u, v: 0.03 * tuft(u, v), families=[HARE, HARE_DARK, HARE_PALE], region=lambda u, v: np.where(tuft(u, v) < -0.3, 1, np.where(tuft(u, v) > 0.45, 2, 0)))
    return _on("Head", [cap, brim])


def child_cap():
    """The knitter's cap with the pines, in the blue she gives the small ones."""
    return _on("Head", _knit_cap(WOAD, CREAM, RED, CREAM))


def _tunic_hem(ground: str, dark: str):
    """The skirt of a long wool tunic, open at the sides, the border woven at home; a plain belt with its tongue hanging."""
    def paint(u, v):
        band = _pines(u, v, 0.76, 0.96, 34)
        slit = (np.abs(np.abs(v - 0.5) - 0.25) < 0.006) & (u > 0.35)
        return np.where(slit, 3, np.where(band > 0, band, np.where(u > 0.965, 3, 0)))
    skirt = _skirt("Hem", (1.05, 0.575), (1.2, 0.8), 1.2, 5, [ground, RED, CREAM, dark], paint, lambda u, v: 0.01 * (_pines(u, v, 0.76, 0.96, 34) == 2) - 0.02 * ((np.abs(np.abs(v - 0.5) - 0.25) < 0.008) & (u > 0.35)))
    tongue = S.bar("Tongue", "Leather", [(0.16, -0.67, 0.08), (0.26, -0.72, -0.06), (0.27, -0.76, -0.52)], [(0.055, 0.018)] * 3, side=(1, 0, 0), square=8, fine_family=HIDE)
    return _on("LowerTorso", [_waist(ground), skirt, _belt("Belt", 0.1, HIDE, HIDE_RIM, 0.1, 0.62), _buckle(0.02, 0.1, BRONZE, -0.665), tongue])


def tunic_hem():
    return _tunic_hem(GREY_WOOL, GREY_WOOL_DARK)


def tunic_hem_two():
    """The same tunic in peat brown, for whoever kneels in the beds."""
    return _tunic_hem(PEAT, PEAT_DARK)


def shawl():
    """A thick wool shawl with the town's pines along its edge, the ends crossed and pinned with a bronze shell."""
    row = lambda u, v: _pines(u, v, 0.74, 0.96, 30)
    rib = lambda u, v: np.sin(2 * np.pi * 26 * u) * 0.6 + np.sin(2 * np.pi * 90 * v) * 0.4

    def surf(u, v):  # closed in front, and scooped there so that mouth and chin stay free
        a = 2 * np.pi * v
        front, behind = np.clip(np.cos(a), 0, 1), np.clip(-np.cos(a), 0, 1)
        out, deep = np.interp(u, (0, 0.14, 0.3, 1), (0.5, 0.92, 1.13, 1.24)), np.interp(u, (0, 0.14, 0.3, 1), (0.6, 0.63, 0.62, 0.7))
        top = np.interp(u, (0, 0.14, 0.3), (0.98, 0.93, 0.7)) - 0.34 * front ** 1.5 * np.interp(u, (0, 0.3), (1, 0))
        z = np.where(u < 0.3, top, 0.7 + (-0.26 - 0.36 * behind ** 0.8 - 0.7) * (u - 0.3) / 0.7)
        fold = 1 + 0.035 * np.clip((u - 0.25) / 0.75, 0, 1) * np.cos(10 * a)
        return -out * fold * _round(np.sin(a), 0.5), -deep * fold * _round(np.cos(a), 0.5), z
    cape = S.skin("Shawl", "Cloth", surf, (0, 0.14, 0.3, 0.6, 1), np.linspace(0, 1, 21), 0.04, lambda u, v: 0.014 * rib(u, v) * (row(u, v) == 0), [GREY_WOOL, RED, CREAM, GREY_WOOL_DARK],
                  lambda u, v: np.where(u > 0.965, 3, np.where(row(u, v) > 0, row(u, v), np.where(rib(u, v) < -0.7, 3, 0))), fine=(220, 640))
    pin = _boss("Pin", (0, -0.7, 0.36), 0.14, 0.07, [BRONZE, BRONZE_DARK], lambda x, z: np.abs(np.hypot(x, z) - 0.1) < 0.012)
    return _on("UpperTorso", [cape, _cape_neck(), pin])


def _cape_neck() -> list:
    neck = lambda u: (0.68 * np.sin(2 * np.pi * u), 0.07 - 0.66 * np.cos(2 * np.pi * u), 0.9 - 0.27 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    return S.loop("Neck", "Cloth", neck, (0.12, 0.09), 14, 5, side=(0, 0, 1), relief=lambda u, v: 0.016 * np.sin(2 * np.pi * (3 * v + 5 * u)), families=[GREY_WOOL])


def _felt_cap(ground: str, seam_: str, band: bool, flaps: bool) -> list:
    """A low round cap of felt with a rim of hare; band = the town's pines round it, flaps = two pieces that keep the ears warm."""
    at = (0, 0.3, 0.55, 0.72, 1)

    def crown(u, v):
        a = 2 * np.pi * v
        r, z = np.interp(u, at, (0.01, 0.46, 0.7, 0.77, 0.78)), np.interp(u, at, (0.92, 0.89, 0.76, 0.6, 0.22))
        return r * np.sin(a), r * np.cos(a) + 0.03, z
    quarter = lambda u, v: (np.abs((v * 6 + 0.5) % 1 - 0.5) < 0.02 + 0.03 * (1 - u)) & (u < 0.66)
    row = lambda u, v: _pines(u, v, 0.66, 0.9, 24) if band else np.zeros(np.broadcast(u, v).shape, int)
    cap = S.skin("Crown", "Cloth", crown, at, np.linspace(0, 1, 17), 0.045, lambda u, v: 0.016 * quarter(u, v), [ground, RED, CREAM, seam_], lambda u, v: np.where(row(u, v) > 0, row(u, v), np.where(quarter(u, v), 3, 0)), fine=(200, 460))
    ring = lambda u: (0.79 * np.sin(2 * np.pi * u), 0.03 - 0.8 * np.cos(2 * np.pi * u), 0.4 - 0.2 * np.clip(-np.cos(2 * np.pi * u), 0, 1))
    tuft = lambda u, v: _fur(v, u, 200, 5)
    parts = [cap, S.loop("Brim", "Cloth", ring, (0.12, 0.08), 18, 6, side=(0, 0, 1), relief=lambda u, v: 0.026 * tuft(u, v), families=[HARE, HARE_DARK, HARE_PALE], region=lambda u, v: np.where(tuft(u, v) < -0.3, 1, np.where(tuft(u, v) > 0.45, 2, 0)))]
    if flaps:
        parts += [S.bar(f"Flap{s}", "Cloth", [(0.74 * s, 0.12, 0.36), (0.8 * s, 0.1, 0.0), (0.77 * s, 0.04, -0.42), (0.74 * s, 0.0, -0.56)], [(0.3, 0.05), (0.29, 0.05), (0.2, 0.05), (0.08, 0.04)], side=(0, 1, 0), square=5, fine_family=HARE) for s in (-1, 1)]
        parts += [S.bar(f"Tie{s}", "Leather", [(0.74 * s, 0.0, -0.54), (0.78 * s, -0.04, -0.86)], [(0.025, 0.02)] * 2, segs=5, square=2, fine_family=HIDE_RIM) for s in (-1, 1)]
    return parts


def felt_cap():
    return _on("Head", _felt_cap(FELT_RED, RED_DARK, True, False))


def flap_cap():
    return _on("Head", _felt_cap(FELT_BROWN, "Cloth#5A4430~s1.5", False, True))


def garden_skirt():
    """Moss-green wool with the border, a sacking apron over it with earth on the knees, a cloth and a hand hoe in the string."""
    spots = ((0.1, 0.66, 0.05), (-0.22, 0.6, 0.035), (0.26, 0.5, 0.03), (-0.1, 0.78, 0.04), (0.16, 0.84, 0.03))
    earth = lambda u, v: (S.noise(v * 9, u * 7, 1.0, 5) + 2.2 * np.exp(-((u - 0.6) / 0.1) ** 2 - ((v - 0.44) / 0.2) ** 2) > 1.5) | np.any([np.hypot(v - 0.5 - x, (u - y) * 1.3) < k for x, y, k in spots], axis=0)
    weft = lambda u, v: np.abs((u * 34) % 1 - 0.5) > 0.4
    edge = lambda u, v: np.minimum((1 - u) * 1.7, (0.5 - np.abs(v - 0.5)) * 1.8)
    def hang(u, v):  # follows the wool under it, a finger's width in front
        x, down = (v - 0.5) * 2, 1.8 * u
        wide = 0.6 + 0.16 * u
        return x * wide, -(0.6 + 0.535 * ((down + 0.04) / 2.62) ** 0.75 + 0.05 * u) + 0.16 * np.abs(x) ** 3, 0.12 - down
    apron = S.skin("Apron", "Cloth", hang, (0, 0.2, 0.5, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: 0.012 * (edge(u, v) < 0.05), ["Cloth#B9A078~s1.4", "Cloth#8E744C~s1.4", MUD],
                   lambda u, v: np.where(earth(u, v), 2, np.where((edge(u, v) < 0.05) | weft(u, v), 1, 0)), fine=(240, 240))
    hoe = [_rod("Handle", (0.86, -0.7, 0.34), (0.9, -0.76, -0.5), 0.045, PALE_WOOD_DARK), S.bar("Blade", "Iron", [(0.9, -0.76, -0.48), (0.9, -0.92, -0.62), (0.9, -0.98, -0.8)], [(0.05, 0.03), (0.13, 0.02), (0.15, 0.012)], side=(1, 0, 0), square=8, fine_family=IRON)]
    return _on("LowerTorso", [_waist(MOSS), _strap_dress("Skirt", MOSS, MOSS_DARK, True), apron, _sash(RED, 0.12, 0.08, WAISTBAND), hoe])


def knitter_skirt():
    """Brown sheep's wool with the border, two balls of yarn and the shears at the belt."""
    yarn = [S.turned(f"Yarn{k}", "Cloth", [(0, 0.15), (0.11, 0.1), (0.15, 0), (0.11, -0.1), (0, -0.15)], 9, at=(0.6 + 0.2 * k, -0.78 + 0.1 * k, -0.2 - 0.1 * k), fine_family=(WOAD, RED)[k]) for k in range(2)]
    shears = [_rod(f"Shear{s_}", (-0.6, -0.72, 0.1), (-0.6 + 0.05 * s_, -0.84, -0.42), 0.028, IRON, "Iron", 5) for s_ in (-1, 1)]
    return _on("LowerTorso", [_waist(PEAT), _strap_dress("Skirt", PEAT, PEAT_DARK, True), _sash(WOAD_DARK, 0.12, 0.08, WAISTBAND), yarn, shears])


def sea_cloak():
    """A cloak that was blue once. The sea has dried on it in rings, one above the other; nobody in this town has seen a sea do that."""
    tide = lambda v, k: (0.6, 0.76, 0.88)[k] + 0.018 * np.sin(v * 17 + 2 * k) + 0.014 * S.noise(v * 12, 0 * v + k, 1.0, 6)
    ring = lambda u, v: np.any([np.abs(u - tide(v, k)) < 0.004 + 0.002 * k for k in range(3)], axis=0)
    crust = lambda u, v: S.noise(v * 190, u * 70, 1.0, 9) > 2.1 - 1.7 * np.clip((u - 0.5) / 0.5, 0, 1) ** 1.5
    fray = lambda u, v: u > 0.965 + 0.02 * np.sin(v * 61) * np.sin(v * 19)
    cloak = _cape("Cloak", [SEA_GREY, SEA_DEEP, SALT], -0.85, -1.5, 0.035, lambda u, v: np.where(ring(u, v) | crust(u, v), 2, np.where(fray(u, v) | (u < 0.3) & (S.noise(v * 60, u * 20, 1.0, 4) > 0.8), 1, 0)), lambda u, v: 0.012 * ring(u, v), 1.26, 6)
    neck = lambda u: (0.78 * np.sin(2 * np.pi * u), 0.12 - 0.68 * np.cos(2 * np.pi * u), 0.92 - 0.42 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    hood = S.loop("Hood", "Cloth", neck, (0.17, 0.15), 16, 6, side=(0, 0, 1), relief=lambda u, v: 0.03 * np.sin(2 * np.pi * (2 * v + 4 * u)) + 0.02 * S.noise(u * 20, v * 5, 1.0, 5), families=[SEA_GREY, SEA_DEEP, SALT],
                  region=lambda u, v: np.where(S.noise(u * 40, v * 9, 1.0, 3) > 1.1, 2, (np.sin(2 * np.pi * (2 * v + 4 * u)) < -0.6).astype(int)))
    toggle = [_rod("Peg", (-0.24, -0.76, 0.52), (0.24, -0.76, 0.5), 0.045, "Bone#D8D2C2~r1.2~h0.4", "Bone", 6), S.loop("Rope", "Cloth", lambda u: (0.16 * np.sin(2 * np.pi * u), -0.745 + 0 * u, 0.51 + 0.09 * np.cos(2 * np.pi * u)), (0.03, 0.022), 10, 4, families=["Cloth#B8AE94~s1.4"])]
    return _on("UpperTorso", [cloak, hood, toggle])


def sea_boot():
    """Oiled boots to the knee with the top turned down, white where the water stood. No river wants boots like these."""
    white = lambda v: 0.72 + 0.05 * np.sin(v * 2 * np.pi * 3) + 0.03 * np.sin(v * 2 * np.pi * 7 + 1)
    round_ = lambda a: (np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.4, np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.4)
    def surf(u, v):
        x, y = round_(2 * np.pi * v)
        r = np.interp(u, (0, 0.22, 0.24, 1), (0.6, 0.62, 0.55, 0.545))
        return -r * x, -r * y, np.interp(u, (0, 0.22, 0.24, 1), (0.52, 0.2, 0.2, -0.56))
    boot = S.skin("Boot", "Leather", surf, (0, 0.21, 0.24, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: 0.012 * (np.abs(u - white(v)) < 0.012), ["Leather#4E4238~s3~h0.6", "Leather#7A6450~s3~h0.6", SALT],
                  lambda u, v: np.where(np.abs(u - white(v)) < 0.016 + 0.012 * S.noise(v * 30, u, 1.0, 4), 2, np.where(u < 0.215, 1, 0)), fine=(200, 320))
    return _on("LowerLeg", [boot])


def _strap_dress(name: str, ground: str, dark: str, hem: bool) -> list:
    def paint(u, v):
        band = _pines(u, v, 0.82, 0.935, 42) if hem else np.zeros(np.broadcast(u, v).shape, int)
        dirt = u > 0.965 + 0.02 * np.sin(v * 37) * np.sin(v * 13)
        weave = np.abs((v * 60) % 1 - 0.5) > 0.44
        return np.where(dirt, 4, np.where(band > 0, band, np.where(weave, 3, 0)))
    return _skirt(name, WAIST, (1.27, 1.08), 2.62, 7, [ground, RED, CREAM, dark, MUD], paint, lambda u, v: 0.01 * (_pines(u, v, 0.82, 0.935, 42) > 0), train=0.08)


def strap_skirt():
    return _on("LowerTorso", [_waist(WOAD), _strap_dress("Skirt", WOAD, WOAD_DARK, True), _sash(RED, 0.12, 0.08, WAISTBAND), _pouch("Purse", (-0.62, -0.84, -0.2), 0.2, 0.25, HIDE)])


def strap_skirt_two():
    """The same dress in lichen yellow, with the keys of the house and a linen towel."""
    towel = S.bar("Towel", "Cloth", [(0.6, -0.68, 0.2), (0.6, -0.76, 0.0), (0.62, -0.88, -0.74)], [(0.14, 0.02), (0.17, 0.02), (0.2, 0.016)], side=(1, 0, 0), fine_family=LINEN)
    keys = [S.loop("KeyRing", "Iron", lambda u: (-0.6 + 0.12 * np.sin(2 * np.pi * u), -0.76 + 0 * u, 0.0 + 0.13 * np.cos(2 * np.pi * u)), (0.022, 0.022), 10, 4, families=[IRON]),
            [_rod(f"Key{k}", (-0.6 + 0.07 * k, -0.77 - 0.02 * k, -0.1), (-0.62 + 0.12 * k, -0.84, -0.46 + 0.06 * k), 0.026, IRON, "Iron", 5) for k in range(-1, 2)]]
    return _on("LowerTorso", [_waist(LICHEN), _strap_dress("Skirt", LICHEN, LICHEN_DARK, True), _sash(WOAD_DARK, 0.12, 0.08, WAISTBAND), towel, keys])


def _bodice(ground: str, dark: str) -> list:
    """The top of a strap dress over a shirt: two straps, a bronze shell on each, a string of beads from one to the other."""
    def surf(u, v):
        x, y = _hug(v, 1.0, 0.63, 0.535)
        return -x, y, 0.4 - 1.22 * u
    body = S.skin("Bodice", "Cloth", surf, (0, 0.5, 1), np.linspace(0, 1, 25), 0.03, lambda u, v: 0.012 * (u < 0.13), [ground, RED, CREAM, dark],
                  lambda u, v: np.where(_pines(u, v, 0.0, 0.14, 40) > 0, _pines(u, v, 0.0, 0.14, 40), np.where(np.abs((v * 60) % 1 - 0.5) > 0.44, 3, 0)), fine=(190, 620))
    straps = [S.bar(f"Strap{s}", "Cloth", [(0.46 * s, -0.63, 0.34), (0.48 * s, -0.56, 0.74), (0.5 * s, -0.42, 0.87), (0.5 * s, 0, 0.88), (0.48 * s, 0.44, 0.86), (0.44 * s, 0.56, 0.7), (0.4 * s, 0.56, 0.34)], [(0.095, 0.02)] * 7, side=(1, 0, 0), fine_family=ground, follow=True) for s in (-1, 1)]
    worked = lambda x, z: (np.abs(np.hypot(x, z) - 0.125) < 0.013) | ((np.hypot(x, z) < 0.09) & (np.abs(x * z) < 0.0006))
    shell = [_boss(f"Brooch{s}", (0.46 * s, -0.655, 0.42), 0.17, 0.085, [BRONZE, BRONZE_DARK], worked) for s in (-1, 1)]
    beads = []
    for k, t in enumerate(np.linspace(-1, 1, 9)):
        beads += S.turned(f"Bead{k}", "Bone", [(0, 0.055), (0.05, 0.03), (0.05, -0.03), (0, -0.055)], 6, at=(0.36 * t, -0.69, 0.36 - 0.22 * (1 - t * t)), rot=(0, 90, 0), fine_family=("Bone#C8502E~r0.6~h0.1", "Bone#E8B24A~r0.4~h0.1", "Bone#5E8A9A~r0.5~h0.1")[k % 3])
    return [body, straps, shell, beads]


def strap_top():
    return _on("UpperTorso", _bodice(WOAD, WOAD_DARK))


def strap_top_two():
    return _on("UpperTorso", _bodice(LICHEN, LICHEN_DARK))


# --------------------------------------------------------------------------
# One trade each
# --------------------------------------------------------------------------
def tar_apron():
    """Hide that has caught every drip of the tar kiln; a brush for the seams of a hull through the belt."""
    line = lambda v: 0.5 + 0.16 * S.noise(v * 9, 0 * v, 1.0, 5) + 0.1 * np.sin(v * 23)
    wet = lambda u, v: (u > line(v)) | ((S.noise(v * 26, u * 2.4, 1.2, 8) > 0.9) & (u > 0.2))
    edge = lambda u, v: np.minimum((1 - u) * 1.9, (0.5 - np.abs(v - 0.5)) * 1.9)
    apron = S.skin("Apron", "Leather", _drop(0.12, 2.0, lambda u: 0.92 + 0.08 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: 0.012 * (edge(u, v) < 0.05) + 0.016 * wet(u, v), [TARRED_HIDE, HIDE_RIM, TAR],
                   lambda u, v: np.where(wet(u, v), 2, np.where(edge(u, v) < 0.05, 1, 0)), fine=(260, 240))
    brush = [_rod("Handle", (0.6, -0.8, 0.42), (0.62, -0.84, -0.16), 0.05, PALE_WOOD, segs=6), S.turned("Bristles", "Cloth", [(0.07, 0.14), (0.1, 0.1), (0.15, -0.16), (0, -0.18)], 8, at=(0.63, -0.86, -0.3), fine_family=TAR)]
    return _on("LowerTorso", [_waist("Cloth#8E8470~s0.8"), apron, _belt("Belt", 0.12, HIDE, HIDE_RIM, 0.11, 0.68), brush])


def toll_sash():
    """The lords' toll: a red sash over one shoulder with a lead seal for each of the three towns, and the tally sticks of the day."""
    def seal(k):
        return lambda x, z: ((np.hypot(x, z) < 0.075) & (np.cos((3, 2, 4)[k] * np.arctan2(x, z)) > 0.3)) | (np.abs(np.hypot(x, z) - 0.1) < 0.008)
    seals = [_boss(f"Seal{k}", (x, -0.64, z), 0.125, 0.03, ["Bone#A9ADAB~r0.7~h0.2", "Bone#6E7270~r0.8~h0.2"], seal(k)) for k, (x, z) in enumerate(((-0.2, 0.42), (0.04, 0.1), (0.28, -0.22)))]
    line = [(-0.5, 0, 0.87), (-0.5, -0.44, 0.86), (-0.47, -0.585, 0.7), (0.08, -0.585, 0.04), (0.64, -0.585, -0.62), (0.7, 0.0, -0.7), (0.64, 0.585, -0.62), (0.08, 0.585, 0.04), (-0.47, 0.585, 0.7), (-0.5, 0.44, 0.86), (-0.5, 0, 0.87)]
    wide = [0.05, 0.06, 0.11, 0.13, 0.13, 0.1, 0.13, 0.13, 0.11, 0.06, 0.05]  # gathered on the shoulder, or its edge stands up beside the neck
    sash = S.bar("Sash", "Cloth", line, [(w, 0.016) for w in wide], side=(-0.45, 0, 0.9), fine_family=RED, follow=True)
    return _on("UpperTorso", [sash, seals])


def seed_belt():
    """Twelve small pines in a hip basket, wrapped in moss; the dibber that makes the hole."""
    pines = []
    for k in range(7):
        a = 0.9 * k
        x, y = 0.26 * np.cos(a) * (k > 0), 0.2 * np.sin(a) * (k > 0)
        pines += [_rod(f"Stem{k}", (x, y, -0.05), (1.3 * x, 1.3 * y, 0.3), 0.02, "Bone#7A5640~r1.6~h0.8", "Bone", 4)]
        pines += [S.turned(f"Tree{k}{j}", "Cloth", [(0, 0.17), (0.11 - 0.025 * j, -0.05), (0, -0.03)], 6, at=(1.3 * x, 1.3 * y, 0.22 + 0.13 * j), fine_family=(NEEDLE, NEEDLE_DARK)[(k + j) % 2]) for j in range(2)]
    basket = _moved([_basket(0.4, 0.42), pines], (1.3, -0.16, -0.14), (0, 0, 90))
    dibber = [_rod("Dibber", (-0.62, -0.8, 0.34), (-0.6, -0.84, -0.5), 0.05, PALE_WOOD, segs=6), S.turned("Point", "Iron", [(0.055, 0.1), (0.05, 0), (0.0, -0.2)], 6, at=(-0.6, -0.84, -0.5), fine_family=IRON), _rod("Cross", (-0.76, -0.8, 0.36), (-0.48, -0.8, 0.36), 0.05, PALE_WOOD_DARK, segs=6)]
    return _on("LowerTorso", [_belt("Belt", 0.1, HIDE, HIDE_RIM, 0.12, 0.6), _buckle(0, 0.1, BRONZE, -0.645), basket, dibber])


ITEMS = {"NpcAx": wedge_cord, "NpcAxFur": fur_cape, "NpcAxCap": fur_cap, "NpcAxKidCap": child_cap, "NpcAxHem": tunic_hem, "NpcAxHemTwo": tunic_hem_two, "NpcAxShawl": shawl, "NpcAxFeltCap": felt_cap, "NpcAxFlapCap": flap_cap, "NpcAxGardenSkirt": garden_skirt, "NpcAxKnitSkirt": knitter_skirt, "NpcAxSeaCloak": sea_cloak, "NpcAxSeaBoot": sea_boot,
         "NpcAxSkirt": strap_skirt, "NpcAxSkirtTwo": strap_skirt_two, "NpcAxStrap": strap_top, "NpcAxStrapTwo": strap_top_two,
         "NpcAxTarApron": tar_apron, "NpcAxToll": toll_sash, "NpcAxSeedBelt": seed_belt}


# --------------------------------------------------------------------------
# What they hold and work on
# --------------------------------------------------------------------------
def split_log():
    """A trunk split lengthwise, never sawn, because a cloven plank bends without breaking: its top (0, 0, 0), three wedges in the crack, one plank already off."""
    r = 0.62
    crack = S.bar("Crack", "Bone", [(-2.6, 0, 0.012), (0.4, 0, 0.02), (2.9, 0, 0.012)], [(0.02, 0.01), (0.075, 0.02), (0.02, 0.01)], side=(0, 1, 0), square=6, fine_family="Bone#3E2A1E~r1.4~h0.4")
    wedges = [S.bar(f"Wedge{k}", "Timber", [(x, 0, 0.4 - 0.06 * k), (x, 0, -0.16)], [(0.15, 0.11), (0.13, 0.015)], side=(1, 0, 0), square=10, fine_family=PALE_WOOD) for k, x in enumerate((-1.1, 0.0, 1.1))]
    plank = _box("Plank", "Timber", (5.6, 0.95, 0.13), (0.1, 1.35, -2.55), PALE_WOOD, (12, 0, 3))
    return _prop([_moved(_log("Log", 5.8, r), (0, 0, -r)), crack, wedges, plank, _trestle("TrestleA", -1.9, -1.42, 1.58), _trestle("TrestleB", 1.9, -1.42, 1.58)])


def oar():
    """An oar across two trestles, half its blade already pale and smooth: (0, 0, 0) on top of the shaft where the knife runs; it lies along x."""
    shaft = _rod("Shaft", (-3.4, 0, -0.1), (1.6, 0, -0.1), 0.1, PALE_WOOD, segs=8)
    blade = S.bar("Blade", "Timber", [(1.5, 0, -0.1), (2.0, 0, -0.1), (2.7, 0, -0.1), (3.6, 0, -0.1)], [(0.1, 0.09), (0.2, 0.06), (0.3, 0.05), (0.27, 0.035)], side=(0, 1, 0), square=5, fine_family=PALE_WOOD)
    shavings = [S.bar(f"Curl{k}", "Cloth", [((0.06 + 0.03 * j) * np.cos(1.3 * j) - 2.9 + 0.36 * k, 0.24 * (-1) ** k, -2.98 + (0.06 + 0.03 * j) * np.sin(1.3 * j)) for j in range(6)], [(0.1, 0.02)] * 6, side=(0, 1, 0), square=6, fine_family="Cloth#EBD3A2~s0.8") for k in range(5)]
    return _prop([shaft, blade, shavings, _trestle("TrestleA", -2.2, -0.62, 2.4), _trestle("TrestleB", 2.0, -0.62, 2.4)])


def drawknife():
    """A blade between two grips, pulled towards the body: grips at x = -0.6 and 0.6, the edge forward (-y)."""
    blade = S.bar("Blade", "Iron", [(-0.5, -0.12, 0), (0, -0.17, 0), (0.5, -0.12, 0)], [(0.09, 0.018)] * 3, side=(0, 1, 0), square=8, fine_family="Bone#A9B2B6~r0.5~h0.15")
    return _prop([blade, [[_rod(f"Tang{s}", (0.5 * s, -0.12, 0), (0.6 * s, 0.0, 0), 0.03, IRON, "Iron", 5), _rod(f"Grip{s}", (0.6 * s, -0.04, 0), (0.62 * s, 0.32, 0), 0.075, PALE_WOOD_DARK, segs=7)] for s in (-1, 1)]])


def knitting():
    """Half a cap on two needles, held between the hands: the pines are done, the ball of wool hangs in front."""
    cloth = S.skin("Work", "Cloth", lambda u, v: ((v - 0.5) * 0.92, -0.12 - 0.1 * np.sin(np.pi * v) - 0.05 * u, 0.02 - 0.72 * u), (0, 0.5, 1), np.linspace(0, 1, 7), 0.05, lambda u, v: 0.012 * np.sin(2 * np.pi * 26 * v), [WOAD, RED, CREAM], lambda u, v: _pines(u, v, 0.42, 0.8, 7), fine=(180, 180))
    needles = [S.bar(f"Needle{s}", "Bone", [(0.62 * s, -0.02, 0.1), (-0.34 * s, -0.2, 0.05 + 0.05 * s)], [(0.022, 0.022)] * 2, segs=5, square=2, fine_family="Bone#E8DDC0~r0.8~h0.2") for s in (-1, 1)]
    return _prop([cloth, needles, _rod("Thread", (0.4, -0.18, -0.02), (0.5, -0.36, -0.5), 0.012, CREAM, "Cloth", 4)])


def seedling():
    """One small pine with its root in a ball of moss, lying in two hands."""
    ball = S.turned("Ball", "Cloth", [(0, 0.2), (0.16, 0.14), (0.24, -0.02), (0.18, -0.18), (0, -0.22)], 9, fine_family="Cloth#6E7A3E~s3~h1.4")
    tree = [S.turned(f"Tier{j}", "Cloth", [(0, 0.32), (0.3 - 0.07 * j, -0.06), (0.1, -0.02), (0, 0)], 8, at=(0, 0, 0.42 + 0.24 * j), rot=(0, 0, 21 * j), fine_family=(NEEDLE, NEEDLE_DARK)[j % 2]) for j in range(3)]
    return _prop([ball, _rod("Stem", (0, 0, 0.1), (0, 0, 0.6), 0.035, BARK, "Bone", 5), tree])


def pelt():
    """A winter fox laid over both arms, its tail over one side."""
    fluff = lambda u, v: _fur(v, u, 60, 34)
    skin = S.skin("Pelt", "Cloth", lambda u, v: ((v - 0.5) * 2.2, -0.05 + 0.62 * np.sin(np.clip(u, 0, 1) * np.pi - np.pi / 2) * (1 - 0.35 * (2 * np.abs(v - 0.5)) ** 3), 0.2 - 1.15 * np.abs(2 * u - 1) ** 2.2 * (1 - 0.2 * (2 * np.abs(v - 0.5)) ** 2)), np.linspace(0, 1, 9), np.linspace(0, 1, 9), 0.07, lambda u, v: 0.04 * fluff(u, v),
                  ["Cloth#C47A42~s2.6~h1.4", "Cloth#A8622F~s2.6~h1.4", "Cloth#EADCC2~s2.6~h1.4"], lambda u, v: np.where((v < 0.1) | (v > 0.93), 2, np.where(fluff(u, v) < -0.45, 1, 0)), fine=(260, 260))
    tail = S.bar("Tail", "Cloth", [(1.05, -0.3, 0.12), (1.3, -0.42, -0.1), (1.38, -0.46, -0.5), (1.34, -0.46, -0.95), (1.33, -0.46, -1.1)], [(0.09, 0.07), (0.15, 0.11), (0.19, 0.13), (0.13, 0.09), (0.02, 0.02)], segs=8, square=2, fine_family="Cloth#C47A42~s2.6~h1.4", smooth=1)
    return _prop([skin, tail])


def toy_boat():
    """A longship as long as a hand, whittled from pine, one scrap of striped cloth for a sail."""
    hull = S.skin("Hull", "Timber", lambda u, v: ((u - 0.5) * 1.1, 0.19 * np.sin(np.pi * np.clip(u, 0.02, 0.98)) ** 0.7 * np.sin((v - 0.5) * np.pi), 0.36 * np.abs(2 * u - 1) ** 3 - 0.16 * np.cos((v - 0.5) * np.pi) * np.sin(np.pi * np.clip(u, 0.02, 0.98)) ** 0.5), np.linspace(0, 1, 9), np.linspace(0, 1, 7), 0.03, None, [PALE_WOOD, PALE_WOOD_DARK], lambda u, v: (np.abs((v * 5) % 1 - 0.5) > 0.42).astype(int), fine=(160, 120))
    sail = S.skin("Sail", "Cloth", lambda u, v: ((v - 0.5) * 0.12 - 0.08 * np.sin(np.pi * u), (v - 0.5) * 0.52, 0.72 - 0.5 * u), (0, 0.5, 1), (0, 0.5, 1), 0.02, None, [CREAM, RED], lambda u, v: (((v * 4) % 1) > 0.5).astype(int), fine=(90, 90))
    return _prop([hull, _rod("Mast", (0.02, 0, -0.1), (0.02, 0, 0.8), 0.022, PALE_WOOD_DARK, segs=5), sail])


def sail_cloth():
    """A striped sail over the knees, one seam open between the hands; most of it lies folded on the ground."""
    drop = S.skin("Sail", "Cloth", lambda u, v: ((v - 0.5) * 2.1 * (1 + 0.12 * u), np.interp(u, (0, 0.3, 0.5, 1), (0.25, -0.3, -0.55, -0.72)) + 0.05 * u * np.cos(v * 17), np.interp(u, (0, 0.3, 0.5, 1), (0.02, -0.1, -0.35, -3.05))), (0, 0.15, 0.3, 0.4, 0.5, 0.75, 1), np.linspace(0, 1, 13), 0.05, None,
                  [CREAM, RED, "Cloth#C9BB98~s1.6"], lambda u, v: np.where(np.abs((v * 5) % 1 - 0.5) > 0.47, 2, (((v * 2.5) % 1) > 0.5).astype(int)), fine=(260, 300))
    heap = [S.bar(f"Fold{k}", "Cloth", [(-1.1 + 0.1 * k, -0.9 - 0.24 * k, -3.16 - 0.02 * k), (0, -1.0 - 0.24 * k, -3.1 - 0.02 * k), (1.1 - 0.08 * k, -0.88 - 0.24 * k, -3.16 - 0.02 * k)], [(0.2, 0.11)] * 3, segs=6, square=3, fine_family=(CREAM, RED, CREAM)[k], smooth=1) for k in range(3)]
    return _prop([drop, heap])


def tar_paddle():
    """A long stick that has stirred tar for years: a fist at z = 0 and z = 1.3, black from below."""
    return _prop([_rod("Shaft", (0, 0, 2.0), (0, 0, -1.5), 0.075, "Cloth#8E6A44~s0.8", segs=7), S.bar("Blade", "Timber", [(0, 0, -1.3), (0, 0, -1.7), (0, 0, -2.6)], [(0.09, 0.08), (0.2, 0.05), (0.18, 0.04)], side=(1, 0, 0), square=6, fine_family=TAR)])


def tar_kettle():
    """An iron kettle of pine tar on three stones, embers under it: (0, 0, 0) = the ground under its middle, mouth at 1.55 so a dwarf stirs it with low hands."""
    soot = lambda u, v: S.noise(v * 12, u * 6, 1.0, 5) > 0.7
    pot = lambda u, v: (np.interp(u, (0, 0.06, 0.12, 0.5, 0.8, 1), (0.98, 0.99, 0.86, 1.0, 0.72, 0.01)) * np.sin(2 * np.pi * v), np.interp(u, (0, 0.06, 0.12, 0.5, 0.8, 1), (0.98, 0.99, 0.86, 1.0, 0.72, 0.01)) * np.cos(2 * np.pi * v), np.interp(u, (0, 0.06, 0.12, 0.5, 0.8, 1), (1.55, 1.5, 1.42, 0.92, 0.45, 0.33)))
    body = S.skin("Kettle", "Iron", pot, (0, 0.06, 0.12, 0.3, 0.5, 0.8, 1), np.linspace(0, 1, 17), 0.05, lambda u, v: 0.01 * soot(u, v), ["Bone#33302E~r0.8~h0.4", "Bone#1C1A19~r1.2~h0.5"], lambda u, v: soot(u, v).astype(int), fine=(160, 360))
    ears = [S.loop(f"Ear{s}", "Iron", lambda u, s=s: (s * (0.97 + 0.17 * np.cos(2 * np.pi * u)), 0.17 * np.sin(2 * np.pi * u), 1.27 + 0 * u), (0.035, 0.035), 10, 4, side=(0, 0, 1), families=["Bone#33302E~r0.8~h0.4"]) for s in (-1, 1)]
    top = S.turned("Tar", "Bone", [(0, 1.42), (0.88, 1.4)], 14, fine_family=TAR_WET)
    runs = [S.bar(f"Run{k}", "Bone", [(0.93 * np.sin(a), 0.93 * np.cos(a), 1.58), (1.0 * np.sin(a), 1.0 * np.cos(a), 1.45), (1.02 * np.sin(a), 1.02 * np.cos(a), 1.0 - l)], [(0.09, 0.05), (0.08, 0.05), (0.05, 0.03)], segs=6, square=2, fine_family=TAR) for k, (a, l) in enumerate(((2.9, 0.1), (3.6, -0.1)))]
    stones = [S.turned(f"Stone{k}", "Bone", [(0, 0.58), (0.24, 0.52), (0.36, 0.2), (0.34, 0)], 7, at=(0.74 * np.cos(2.1 * k + 0.5), 0.74 * np.sin(2.1 * k + 0.5), 0), fine_family="Bone#8E8A80~r1.6~h0.8") for k in range(3)]
    wood = [_rod(f"Brand{k}", (0.95 * np.cos(a), 0.95 * np.sin(a), 0.08), (0.1 * np.cos(a), 0.1 * np.sin(a), 0.16), 0.09, ("Bone#2E2620~r1.4~h0.8", BARK)[k % 2], "Bone", 6) for k, a in enumerate((-0.6, -1.6, 1.5, 3.6))]
    return _prop([body, ears, top, runs, stones, wood])


def ash_staff():
    """A plain staff of peeled ash with an iron foot, a red wool band at the grip: (0, 0, 0) at the hand."""
    band = S.loop("Band", "Cloth", lambda u: (0.105 * np.sin(2 * np.pi * u), 0.105 * np.cos(2 * np.pi * u), 0.5 + 0 * u), (0.16, 0.02), 9, 4, side=(0, 0, 1), square=6, families=[RED])
    return _prop([_rod("Staff", (0, 0, 2.4), (0, 0, -2.5), 0.085, PALE_WOOD_DARK, segs=7), S.turned("Foot", "Iron", [(0.1, 0.16), (0.11, 0), (0.0, -0.16)], 7, at=(0, 0, -2.5), fine_family=IRON), S.turned("Head", "Timber", [(0, 0.14), (0.13, 0.08), (0.15, 0), (0.1, -0.1)], 8, at=(0, 0, 2.46), fine_family=PALE_WOOD_DARK), band])


def chalk_board():
    """A board off a wagon's side, two chalk drawings on it: a ring of people, and a small one carried on a back."""
    def person(x, y, at, up, k):
        a, b = (x - at) / k, (y - up) / k
        ring = np.abs(np.hypot(a, b - 0.3) - 0.1) < 0.03
        body = (np.abs(a) < 0.03) & (b < 0.2) & (b > -0.12)
        legs = (np.abs(np.abs(a) - 0.35 * (-0.12 - b)) < 0.035) & (b < -0.12) & (b > -0.36)
        arms = (np.abs(b - 0.1 + 0.3 * np.abs(a)) < 0.03) & (np.abs(a) < 0.24)
        return ring | body | legs | arms
    def chalk(u, v):
        x, y = (v - 0.5) * 1.7, (0.5 - u) * 1.05
        drawn = person(x, y, -0.6, 0, 0.8) | person(x, y, -0.28, 0.02, 0.8) | person(x, y, 0.36, -0.04, 1.0) | person(x, y, 0.47, 0.24, 0.5)
        return drawn & (S.noise(u * 60, v * 90, 1.0, 3) < 0.9)
    front = S.skin("Front", "Timber", lambda u, v: ((v - 0.5) * 1.9, -0.05 + 0 * u, 0.6 - 1.2 * u), (0, 1), (0, 1), 0.0, None, ["Cloth#6A4A32~s0.8", "Cloth#4A3222~s0.8", "Cloth#EDE8DC~s1.2"], lambda u, v: np.where(chalk(u, v), 2, np.where(np.abs((u * 3) % 1 - 0.5) > 0.47, 1, 0)), fine=(260, 400))
    return _prop([_box("Board", "Timber", (1.9, 0.09, 1.2), (0, 0, 0), "Cloth#6A4A32~s0.8"), front])


PROPS = {"PropSplitLog": split_log, "PropOar": oar, "PropDrawknife": drawknife, "PropKnitting": knitting, "PropSeedling": seedling, "PropPelt": pelt, "PropToyBoat": toy_boat, "PropSailCloth": sail_cloth, "PropTarPaddle": tar_paddle, "PropTarKettle": tar_kettle,
         "PropAshStaff": ash_staff, "PropChalkBoard": chalk_board}
UNIT_OF = {n: "Head" if n.endswith("Cap") else "LowerTorso" if n.endswith(("Apron", "Belt", "Skirt", "SkirtTwo", "Hem", "HemTwo")) else "LowerLeg" if n.endswith("Boot") else "UpperTorso" for n in ITEMS}
ITEMS |= PROPS
MAP_SIZE = {name: 256 if name in PROPS else 512 for name in ITEMS}
S.CAGE_OF.update({n: 0.09 if u == "LowerTorso" else 0.05 for n, u in UNIT_OF.items()})
