"""The people of the Gilded Path, dressed the same way as Hearthholm (npc_gear.py): full clothes, a role piece, a story detail.

Purpose: Brother Ancel (road priest), Brother Tobin (road priest, off the road), Aldith Crane (waystation keeper), Mags Oakley (road crew), Harl (bandit).
Gold appears only as road-coins. Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_gear.py (body frame, belts, skirt).
Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import math

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from goods import HIDE, HIDE_DARK, THREAD, _stitch
from materials import _lump
from npc_gear import CORD, _hug, _on, _round, _skirt

WORKSHOP = S

HEAD_R, HEAD_N = 0.6, 3.6  # the game's head: a sphere pushed towards a box (models/hair/kit.py)
COIN = "Gold~r0.9~h0.15"
SUN_THREAD = "Cloth#E2B95C~s3"


def _head(az, pol, lift):
    """Points `lift` studs off the head: az 0 = the face, growing to the character's left; pol 0 = the crown. Degrees."""
    a, p = np.radians(az), np.radians(pol)
    rho, z = np.sin(p), np.cos(p)
    r = HEAD_R * (np.abs(rho) ** HEAD_N + np.abs(z) ** HEAD_N) ** (-1 / HEAD_N) + lift
    return np.sin(a) * rho * r, -np.cos(a) * rho * r, z * r


def _coin(name: str, at, radius: float = 0.09, facing: float = 0.0, lean: float = 0.0) -> list:
    """A road-coin with its square hole, flat to the front."""
    r = radius
    return S.turned(name, "Gold", [(0, 0.012), (r, 0.012), (r, -0.012)], 8, at=at, rot=(90, lean, facing), fine_family=COIN,
                    fine_profile=[(0, -0.004), (r * 0.26, -0.004), (r * 0.27, 0.012), (r * 0.74, 0.01), (r * 0.8, 0.02), (r * 0.97, 0.02), (r, 0.008), (r, -0.012)], weight=1.4)


def _sun(x, z):
    """The Viatic mark: the sun struck on the road-coins (a ring and eight rays); x and z in shares of its radius."""
    far, turn = np.hypot(x, z), np.arctan2(z, x) / (np.pi / 4)
    off = np.abs(turn - np.round(turn)) * (np.pi / 4) * far
    return (np.abs(far - 0.27) < 0.085) | ((far > 0.45) & (far < 0.8) & (off < 0.09))


def _badge(name: str, at, r: float, ground: str) -> list:
    """The mark stitched on a round of cloth."""
    surf = lambda u, v: (at[0] + r * np.maximum(u, 0) * np.sin(2 * np.pi * v), at[1] + 0.012 * u, at[2] + r * np.maximum(u, 0) * np.cos(2 * np.pi * v))
    mark = lambda u, v: _sun(u * np.sin(2 * np.pi * v), u * np.cos(2 * np.pi * v))
    return S.skin(name, "Cloth", surf, (0.01, 1), np.linspace(0, 1, 11), 0.0, lambda u, v: 0.008 * mark(u, v), [ground, SUN_THREAD, THREAD],
                  lambda u, v: np.where(u > 0.92, 2, mark(u, v)), fine=(90, 260))


def _pouch(name: str, at, wide: float, tall: float, hide: str) -> list:
    """A soft drawstring bag: full and heavy at the bottom, gathered at the neck, hanging a little askew."""
    w, h = wide, tall
    shape = lambda z: np.interp(z / h, (-1, -0.92, -0.6, -0.15, 0.3, 0.56, 0.66, 1), (0.35, 0.75, 1, 0.86, 0.52, 0.3, 0.34, 0.6)) * w
    slump = lambda a, z: shape(z) * (1 + 0.1 * np.cos(2 * a + 0.8) * np.clip(-z / h + 0.3, 0, 1) + 0.12 * np.cos(3 * a) * np.clip(z / h - 0.6, 0, 1))
    crease = lambda a, z: 0.1 * np.cos(8 * a + 1.5 * np.sin(5 * z / h)) * np.exp(-((z / h - 0.45) / 0.35) ** 2) + 0.035 * np.sin(9 * z / h + 2.5 * np.cos(a + 0.6)) * np.clip(0.3 - z / h, 0, 1)
    body = S.tube(name, "Leather", slump, (-h, -0.92 * h, -0.6 * h, -0.1 * h, 0.32 * h, 0.6 * h, h), 8, squash=0.68, fine_radius=lambda a, z: slump(a, z) * (1 + crease(a, z)), families=[hide], fine=(90, 96))
    tie = S.detail(forge.lathe(name + "Tie", CORD, [(0.2 * w, 0.54 * h), (0.37 * w, 0.56 * h), (0.37 * w, 0.66 * h), (0.2 * w, 0.68 * h)], 20))
    hang = lambda co: co + np.stack([0.16 * w * np.clip(0.6 - co[:, 2] / h, 0, 2) ** 1.5, 0 * co[:, 0], 0 * co[:, 0]], 1)
    return [forge.place(o, at=at) for o in S._flat(S.warp(S._flat([body, tie]), hang))]


def _belt(name: str, z: float, hide: str, rim: str, high: float = 0.1, front: float = 0.57) -> list:
    across = lambda v: np.abs(((v * 2 + 0.5) % 1) - 0.5)
    return S.loop(name, "Leather", lambda u: (*_hug(u, 1.04, front, 0.545), z + 0 * u), (high, 0.026), 20, 4, side=(0, 0, 1), square=5, families=[hide, rim], region=lambda u, v: np.where(across(v) > 0.36, 1, 0))


# --------------------------------------------------------------------------
# Brother Ancel: ochre cloak and a hat wide enough for the weather
# --------------------------------------------------------------------------
def ancel_hat():
    felt, dust, band = "Cloth#8E7550~s1.2", "Cloth#A88F68~s1.2", "Leather#4E3828~s4~h0.4"
    at = (0, 0.16, 0.3, 0.44, 0.5, 0.54, 0.75, 1)

    def surf(u, v):  # u from the middle of the crown out to the brim's edge
        a = 2 * np.pi * v
        r = np.interp(u, at, (0.01, 0.4, 0.6, 0.69, 0.71, 0.76, 1.02, 1.32))
        z = np.interp(u, at, (0.84, 0.86, 0.78, 0.5, 0.38, 0.34, 0.33, 0.27))
        brim = np.clip((u - 0.54) / 0.46, 0, 1)
        dent = 0.05 * np.exp(-((r * np.sin(a)) / 0.12) ** 2) * (u < 0.3)
        return r * np.sin(a), r * np.cos(a), z - dent + brim * (0.09 * np.cos(2 * a) + 0.04 * np.sin(3 * a + 1))
    ribbon = lambda u: (u > 0.43) & (u < 0.515)
    worn = lambda u, v: (u > 0.965) | (S.noise(v * 14, u * 5, 1.3, 4) > 0.72) & (u > 0.55)
    hat = S.skin("Hat", "Cloth", surf, at, np.linspace(0, 1, 19), 0.045, lambda u, v: 0.02 * ribbon(u), [felt, band, dust], lambda u, v: np.where(ribbon(u), 1, np.where(worn(u, v), 2, 0)), fine=(200, 420))
    return _on("Head", [hat, _coin("Token", (0.2, -0.73, 0.46), 0.1, facing=16)])


def ancel_cloak():
    ochre, border, dust, patch = "Cloth#B08A48~s1.5", "Cloth#6E5230~s1.5", "Cloth#9C8764~s1.5", "Cloth#8C6A3C~s2"

    def surf(u, v):  # u from the neck down, v from his right front edge over the back to the left one
        a = 2 * np.pi * (0.15 + 0.7 * v)
        s, back = np.sin(a), np.clip(-np.cos(a), 0, 1)
        out = np.interp(u, (0, 0.14, 0.3, 1), (0.5, 0.92, 1.13, 1.22))
        low = -0.42 - 1.75 * back ** 0.8
        z = np.where(u < 0.3, np.interp(u, (0, 0.14, 0.3), (0.98, 0.93, 0.7)), 0.7 + (low - 0.7) * (u - 0.3) / 0.7)
        deep = np.interp(u, (0, 0.14, 0.3, 1), (0.9, 0.68, 0.58, 0.72))
        fold = 1 + 0.04 * np.clip((u - 0.25) / 0.75, 0, 1) * np.cos(v * 14 * np.pi)
        return -out * fold * _round(s, 0.5), -out * deep * fold * _round(np.cos(a), 0.5), z
    line = lambda u, v: np.minimum((1 - u) * 2.2, np.minimum(v, 1 - v) * 5)
    wedge = lambda u, v: (u > 0.86) & (u < 0.93) & (np.abs((v * 26) % 1 - 0.5) < 0.42 * (u - 0.86) / 0.07)
    sewn = lambda u, v: (np.abs(v - 0.62) < 0.045) & (np.abs(u - 0.62) < 0.07)
    muddy = lambda u, v: u > 0.95 + 0.035 * np.sin(v * 21) * np.sin(v * 8)
    paint = lambda u, v: np.where(line(u, v) < 0.05, 1, np.where(wedge(u, v), 1, np.where(sewn(u, v), 3, np.where(muddy(u, v), 2, 0))))
    cloak = S.skin("Cloak", "Cloth", surf, (0, 0.14, 0.3, 0.55, 1), np.linspace(0, 1, 22), 0.04, lambda u, v: 0.01 * (line(u, v) < 0.05) + 0.01 * sewn(u, v), [ochre, border, dust, patch], paint, fine=(260, 700))
    neck = lambda u: (0.7 * np.sin(2 * np.pi * u), 0.07 - 0.62 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    roll = S.loop("Collar", "Cloth", neck, (0.1, 0.1), 12, 5, side=(0, 0, 1), relief=lambda u, v: 0.014 * np.sin(2 * np.pi * (2 * v + 5 * u)), families=[border])
    return _on("UpperTorso", [cloak, roll, _badge("Mark", (0, -0.535, 0.12), 0.27, border)])


def ancel_belt():
    """What the work needs: a purse of road-coins, a string of them ready to press, the mallet that sets them."""
    hide, rim = "Leather#6E4E34~s3~h0.6", "Leather#46301F~s4~h0.5"
    purse = _pouch("Purse", (0.6, -0.76, -0.26), 0.24, 0.32, HIDE)
    string = S.bar("String", "Cloth", [(-0.12, -0.6, -0.02), (-0.14, -0.66, -0.3), (-0.12, -0.67, -0.82)], [(0.016, 0.014)] * 3, side=(1, 0, 0), fine_family=CORD)
    coins = [_coin(f"Coin{i}", (-0.13 + 0.02 * (-1) ** i, -0.69 - 0.012 * (i % 2), -0.32 - 0.12 * i), 0.09, lean=0) for i in range(4)]
    oak, iron = "Timber#A88458~g~s2", "Iron#6E6A64~r1.1~w0.6~h0.2"
    handle = S.bar("Handle", "Timber", [(-0.62, -0.7, 0.16), (-0.66, -0.72, -0.72)], [(0.034, 0.034)] * 2, segs=5, square=2, fine_family=oak)
    head = S.turned("Head", "Timber", [(0, 0.2), (0.12, 0.2), (0.135, 0), (0.12, -0.2), (0, -0.2)], 8, at=(-0.62, -0.74, 0.2), rot=(0, 90, 6), fine_family=oak,
                    fine_profile=[(0, 0.205), (0.11, 0.205), (0.125, 0.17), (0.135, 0), (0.125, -0.17), (0.11, -0.205), (0, -0.205)])
    hoops = [S.detail(forge.place(forge.lathe(f"Hoop{x}", iron, [(0.11, 0.02), (0.14, 0.02), (0.14, -0.02), (0.11, -0.02)], 24), at=(-0.62 + x, -0.74 - x * 0.1, 0.2), rot=(0, 90, 6))) for x in (-0.13, 0.13)]
    strap = S.bar("Loop", "Leather", [(-0.76, -0.6, 0.02), (-0.7, -0.78, 0.0), (-0.54, -0.78, 0.0), (-0.48, -0.6, 0.02)], [(0.05, 0.014)] * 4, side=(0, 0, 1), fine_family=hide)
    buckle = S.loop("Buckle", "Brass", lambda u: (0.2 + 0.11 * _round(np.sin(2 * np.pi * u), 0.45), -0.615 + 0 * u, 0.06 + 0.13 * _round(np.cos(2 * np.pi * u), 0.45)), (0.022, 0.02), 10, 4, families=[K.BRASS])
    return _on("LowerTorso", [_belt("Belt", 0.06, hide, rim), buckle, purse, string, coins, handle, head, hoops, strap])


# --------------------------------------------------------------------------
# Brother Tobin Reeve: a road priest who has slept off the road for days, and carries for two
# --------------------------------------------------------------------------
RAIN, RAIN_DARK, WOOL, RUST_WOOL, TIN = "Cloth#6C7E8C~s1.4", "Cloth#46545F~s1.4", "Cloth#CDBE9C~s1.6", "Cloth#A4573C~s1.5", "Bone#A9ADAB~r0.6~h0.2"


def tobin_cape():
    """A short rain cape with the hood down, leaves and mud along the hem, and a pack of two bedrolls with two tin cups."""
    def surf(u, v):  # u from the neck down, v from his right front edge over the back to the left one
        a = 2 * np.pi * (0.1 + 0.8 * v)
        out = np.interp(u, (0, 0.16, 0.36, 1), (0.5, 0.92, 1.13, 1.24))
        low = -0.12 - 0.3 * np.clip(-np.cos(a), 0, 1)
        z = np.where(u < 0.36, np.interp(u, (0, 0.16, 0.36), (0.97, 0.93, 0.7)), 0.7 + (low - 0.7) * (u - 0.36) / 0.64)
        deep = np.interp(u, (0, 0.16, 0.36, 1), (0.9, 0.68, 0.58, 0.68))
        fold = 1 + 0.03 * np.clip((u - 0.3) / 0.7, 0, 1) * np.cos(v * 10 * np.pi)
        return -out * fold * _round(np.sin(a), 0.5), -out * deep * fold * _round(np.cos(a), 0.5), z
    edge = lambda u, v: np.minimum((1 - u) * 1.6, np.minimum(v, 1 - v) * 5) < 0.05
    muddy = lambda u, v: u > 0.86 + 0.07 * np.sin(v * 23) * np.sin(v * 9 + 1)
    cape = S.skin("Cape", "Cloth", surf, (0, 0.16, 0.36, 1), np.linspace(0, 1, 20), 0.04, lambda u, v: 0.008 * edge(u, v), [RAIN, RAIN_DARK, "Cloth#7E6E54~s1.8"],
                  lambda u, v: np.where(muddy(u, v), 2, edge(u, v).astype(int)), fine=(180, 620))
    neck = lambda u: (0.74 * np.sin(2 * np.pi * u), 0.1 - 0.64 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2 + 0.03 * np.clip(-np.cos(2 * np.pi * u), 0, 1))
    hood = S.loop("Hood", "Cloth", neck, (0.13, 0.13), 14, 6, side=(0, 0, 1), square=2.4, relief=lambda u, v: 0.014 * np.sin(2 * np.pi * (2 * v + 4 * u)), families=[RAIN_DARK])
    rolls = [S.turned(f"Bedroll{i}", "Cloth", [(0, 0.86), (r, 0.84), (r * 1.06, 0), (r, -0.84), (0, -0.86)], 9, at=(0, y, z), rot=(0, 90, 0), fine_family=wool)
             for i, (r, y, z, wool) in enumerate(((0.23, 1.04, -0.12, WOOL), (0.2, 1.02, 0.3, RUST_WOOL)))]
    straps = [S.loop(f"RollStrap{x}", "Leather", lambda u, x=x: (x + 0 * u, 1.03 + 0.27 * _round(np.sin(2 * np.pi * u), 0.7), 0.08 + 0.45 * _round(np.cos(2 * np.pi * u), 0.7)), (0.04, 0.018), 12, 4, side=(1, 0, 0), square=5, families=[HIDE_DARK]) for x in (-0.5, 0.5)]
    cups = []
    for i, (x, z) in enumerate(((-0.72, -0.5), (0.7, -0.54))):  # his own, and one for whoever he walks with
        cups += [S.bar(f"CupCord{i}", "Cloth", [(x * 0.8, 1.1, -0.28), (x, 1.12, z + 0.14)], [(0.014, 0.014)] * 2, segs=4, square=2, fine_family=CORD),
                 S.turned(f"Cup{i}", "Iron", [(0, 0.12), (0.125, 0.12), (0.105, -0.12), (0, -0.12)], 9, at=(x, 1.12, z), rot=(0, 14 * (-1) ** i, 0), fine_family=TIN,
                          fine_profile=[(0, -0.07), (0.1, -0.07), (0.11, 0.11), (0.125, 0.12), (0.12, 0.09), (0.105, -0.12), (0, -0.12)])]
    # the cord of road-coins he marked his way with, round his neck and round the mark: bare but for the last one
    line = [(-0.44, -0.5, 0.74), (-0.4, -0.56, 0.42), (-0.36, -0.565, 0.0), (-0.2, -0.57, -0.27), (0, -0.575, -0.38), (0.2, -0.57, -0.27), (0.36, -0.565, 0.0), (0.4, -0.56, 0.42), (0.44, -0.5, 0.74)]
    cord = S.bar("CoinCord", "Cloth", line, [(0.02, 0.018)] * len(line), side=(0, 0, 1), fine_family=CORD, follow=True)
    knots = [S.stud((x, y - 0.015, z), 0.03, CORD, 0) for x, y, z in ((-0.38, -0.565, 0.2), (-0.29, -0.57, -0.13), (0.29, -0.57, -0.13), (0.38, -0.565, 0.2))]
    last = _coin("LastCoin", (0, -0.6, -0.5), 0.12)
    return _on("UpperTorso", [cape, hood, rolls, straps, cups, _badge("Mark", (0, -0.535, 0.12), 0.25, RAIN_DARK), cord, knots, last])


def tobin_belt():
    """A flask, and bread in a cloth."""
    hide, rim = "Leather#6E4E34~s3~h0.6", "Leather#46301F~s4~h0.5"
    flask = S.turned("Flask", "Leather", [(0, 0.3), (0.06, 0.28), (0.07, 0.16), (0.19, 0.02), (0.2, -0.16), (0.12, -0.27), (0, -0.28)], 9, at=(0.64, -0.79, -0.24), rot=(0, 7, 0), fine_family="Leather#8A5A3A~s3~h0.5")
    sling = S.bar("FlaskSling", "Leather", [(0.6, -0.6, 0.1), (0.63, -0.74, 0.12), (0.67, -0.8, -0.0)], [(0.035, 0.014)] * 3, side=(1, 0, 0), fine_family=rim)
    bread = _pouch("Bread", (-0.72, -0.74, -0.24), 0.2, 0.24, "Cloth#D9CDB2~s1.6")
    buckle = S.loop("Buckle", "Brass", lambda u: (0.28 + 0.1 * _round(np.sin(2 * np.pi * u), 0.45), -0.615 + 0 * u, 0.06 + 0.12 * _round(np.cos(2 * np.pi * u), 0.45)), (0.022, 0.02), 10, 4, families=[K.BRASS])
    return _on("LowerTorso", [_belt("Belt", 0.06, hide, rim), buckle, flask, sling, bread])


# --------------------------------------------------------------------------
# Aldith Crane: indigo skirt and kerchief, and a cord with a token of every guest
# --------------------------------------------------------------------------
INDIGO, INDIGO_DARK, CREAM = "Cloth#50629A~s1.3", "Cloth#38456E~s1.3", "Cloth#E0D6BE~s1.3"


def aldith_scarf():
    limit = lambda az: 47 + 84 * np.clip((np.abs(az) - 28) / 75, 0, 1) ** 0.75

    def surf(u, v):  # u from the crown to the edge, v round from the nape
        az = (v - 0.5) * 360
        pol = np.maximum(u, 0) * limit(az)
        puff = 0.135 + 0.05 * np.clip(-np.cos(np.radians(az)), 0, 1) * np.sin(np.pi * np.clip(u, 0, 1)) + 0.09 * np.clip(-np.cos(np.radians(az)) - 0.2, 0, 1) * np.clip(u, 0, 1) ** 2 + 0.008 * np.cos(np.radians(az) * 9) * u
        return _head(az, pol, puff)
    hem = lambda u: u > 0.9
    dots = lambda u, v: (u > 0.79) & (u < 0.86) & (np.abs((v * 30) % 1 - 0.5) < 0.4 * (u - 0.79) / 0.07)
    cloth = S.skin("Scarf", "Cloth", surf, (0, 0.23, 0.4, 0.58, 0.8, 1), np.linspace(0, 1, 19), 0.03, lambda u, v: 0.014 * hem(u), [INDIGO, CREAM], lambda u, v: (hem(u) | dots(u, v)).astype(int), fine=(160, 420))
    knot = S.turned("Knot", "Cloth", [(0, 0.1), (0.09, 0.06), (0.11, 0), (0.09, -0.06), (0, -0.1)], 8, at=(0, 0.74, -0.42), rot=(0, 90, 0), fine_family=INDIGO)
    tails = [S.bar(f"Tail{i}", "Cloth", [(0.02 * s, 0.74, -0.42), (0.12 * s, 0.82, -0.58), (0.2 * s, 0.78, -0.86 - 0.06 * i)], [(0.04, 0.02), (0.09, 0.018), (0.12, 0.012)], side=(1, 0, 0), fine_family=INDIGO, smooth=2) for i, s in enumerate((-1, 1))]
    skin = "Bone#7C5233~r1.5~h0.08"  # RaceLookData's Brown: her look.skin = 5 (NpcWorld)
    ears = [S.bar(f"Ear{x}", "Bone", [(x * 0.62, -0.06, -0.1), (x * 0.75, 0.0, 0.02), (x * 0.82, 0.06, 0.13), (x * 0.86, 0.11, 0.24)], [(0.1, 0.03), (0.105, 0.028), (0.065, 0.02), (0.008, 0.008)], side=(0, 1, 0.3), square=2.5, fine_family=skin, smooth=2) for x in (-1, 1)]
    return _on("Head", [cloth, knot, tails, ears])


def aldith_cord():
    """A laced bodice, and across it the cord she knots a token into for every traveller who slept under her roof."""
    top = lambda v: 0.2 - 0.2 * np.exp(-((v - 0.5) / 0.07) ** 2)  # cut low in front, where it laces

    def surf(u, v):  # u from the top edge down, v round from the back
        x, y = _hug(v, 1.0, 0.512, 0.505)
        return x, y - 0.012 * np.sin(np.pi * np.clip(u, 0, 1)) * (y < 0), top(v) + (-0.84 - top(v)) * u
    lace = lambda u, v: (np.abs(v - 0.5) < 0.03) & (np.abs((u * 6 + np.sign(v - 0.5) * (v - 0.5) * 14) % 1 - 0.5) < 0.16) & (u > 0.08)
    gap = lambda v: np.abs(np.abs(v - 0.5) - 0.032) < 0.005
    bodice = S.skin("Bodice", "Cloth", surf, (0, 0.5, 1), np.linspace(0, 1, 25), 0.03, lambda u, v: 0.008 * lace(u, v) + 0.006 * (u < 0.09), [INDIGO, CREAM, INDIGO_DARK],
                    lambda u, v: np.where(lace(u, v), 1, np.where((u < 0.09) | gap(v), 2, 0)), fine=(120, 700))
    braces = [S.bar(f"Brace{x}", "Cloth", [(x * 0.62, -0.53, 0.1), (x * 0.56, -0.53, 0.7), (x * 0.54, -0.36, 0.815), (x * 0.54, 0.36, 0.815), (x * 0.56, 0.53, 0.7), (x * 0.62, 0.53, 0.1)], [(0.085, 0.014)] * 6, side=(1, 0, 0), fine_family=INDIGO) for x in (-1, 1)]
    front = [(-0.7, 0.0, 0.84), (-0.7, -0.44, 0.835), (-0.6, -0.57, 0.66), (-0.1, -0.59, 0.12), (0.45, -0.59, -0.42), (0.84, -0.55, -0.8), (0.98, -0.4, -0.9), (1.0, 0.3, -0.92), (0.8, 0.53, -0.8), (0.0, 0.56, 0.05), (-0.6, 0.56, 0.68), (-0.7, 0.44, 0.835), (-0.7, 0.0, 0.84)]
    cord = S.bar("Cord", "Cloth", front, [(0.035, 0.035)] * len(front), segs=5, square=2, twist=30, fine_family="Cloth#9C8258~s3", smooth=2)
    path = np.array(front[2:6])
    along = np.linspace(0.02, 2.95, 13)
    tokens = []
    kinds = (("Bone#D8CDB4~r0.9~h0.2", "Bone"), ("Gold~r0.9~h0.15", "Gold"), ("Bone#A9764F~r1.3~h0.3", "Bone"), ("Iron#7C7A78~r1~w0.6~h0.2", "Iron"), ("Timber#7E5C3C~s2", "Timber"), ("Bone#8FA6A0~r0.6~h0.1", "Bone"))
    for k, t in enumerate(along):
        i = min(int(t), 2)
        x, y, z = path[i] + (path[i + 1] - path[i]) * (t - i)
        side = -1 if k % 2 else 1
        fam, swatch = kinds[k * 5 % 6]
        at = (x + side * 0.055, y - 0.035, z + side * 0.075 - 0.03)
        if swatch == "Gold":
            tokens.append(_coin(f"Token{k}", at, 0.075))
        else:
            r = (0.07, 0.055, 0.08)[k % 3]
            tokens.append(S.turned(f"Token{k}", swatch, [(0, 0.03), (r, 0.012), (r, -0.02)], (6, 4, 7)[k % 3], squash=(1, 1.5, 0.8)[k % 3], at=at, rot=(90, 20 * side, 0), fine_family=fam,
                                   fine_profile=[(0, 0.01), (r * 0.25, 0.012), (r * 0.45, 0.034), (r * 0.8, 0.026), (r, 0.004), (r, -0.02)], weight=1.4))
    return _on("UpperTorso", [bodice, braces, cord, tokens])


def aldith_skirt():
    """An indigo skirt with a cream apron, and the ladle that feeds whoever comes."""
    middle = lambda v: np.abs(v - 0.5) * 2
    apron = lambda u, v: (middle(v) < 0.26 + 0.05 * u) & (u < 0.8)
    seam = lambda u, v: apron(u, v) & ((np.abs(middle(v) - 0.26 - 0.05 * u) < 0.014) | (u > 0.775))
    hem = lambda u: (u > 0.93) & (u < 0.95) | (u > 0.965)
    pocket = lambda u, v: (np.abs(np.abs(v - 0.5) - 0.0) < 0.075) & (np.abs(u - 0.33) < 0.006) | (np.abs(np.abs(v - 0.5) - 0.075) < 0.004) & (u > 0.33) & (u < 0.52)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.34, 1.18), 2.85, 7, [INDIGO, CREAM, INDIGO_DARK], lambda u, v: np.where(seam(u, v) | pocket(u, v), 2, np.where(apron(u, v), 1, np.where(hem(u), 1, 0))),
                   lambda u, v: 0.016 * apron(u, v) - 0.006 * pocket(u, v), train=0.12)
    sash = S.loop("Sash", "Cloth", lambda u: (*_hug(u, 1.075, 0.62, 0.61), 0.13 + 0 * u), (0.08, 0.028), 24, 4, side=(0, 0, 1), square=3, families=[CREAM])
    wood = "Timber#9A7048~g~s2"
    ladle = [S.bar("Ladle", "Timber", [(-0.62, -0.76, 0.24), (-0.64, -0.8, 0.0), (-0.66, -0.88, -0.62)], [(0.036, 0.02), (0.03, 0.022), (0.034, 0.026)], side=(1, 0, 0), fine_family=wood, smooth=2),
             S.turned("Bowl", "Timber", [(0, -0.13), (0.12, -0.09), (0.17, 0.04), (0.14, 0.04), (0.1, -0.05), (0, -0.08)], 9, at=(-0.66, -1.0, -0.68), fine_family=wood)]
    return _on("LowerTorso", [skirt, sash, ladle])


# --------------------------------------------------------------------------
# Mags Oakley: a pannier of paving stone on a rust-red work vest
# --------------------------------------------------------------------------
def mags_hod():
    rust, seam = "Cloth#A8553A~s1.6", "Cloth#6E3524~s1.6"
    edge = lambda v: np.abs(((v * 2 + 0.5) % 1) - 0.5) > 0.45
    split = lambda u: np.abs(u - 0.5) < 0.006
    toggles = lambda u, v: (np.abs(u - 0.5) < 0.02) & (np.abs((((v * 2 + 0.5) % 1) - 0.5) * 9 % 1 - 0.5) < 0.12) & (np.abs(((v * 2 + 0.5) % 1) - 0.5) < 0.4)
    vest = S.loop("Vest", "Cloth", lambda u: (*_hug(u, 1.01, 0.53, 0.525), -0.01 + 0 * u), (0.77, 0.025), 24, 4, side=(0, 0, 1), square=8, families=[rust, seam, THREAD], region=lambda u, v: np.where(toggles(u, v), 2, np.where(edge(v) | split(u), 1, 0)))
    willow, dark, hide = "Timber#A98A5C~s3", "Timber#6E5434~s3", "Leather#5E4230~s4~h0.5"
    cy, high = 1.02, 0.72
    square = lambda k: _round(k, 0.32)
    size = lambda z: 0.82 + 0.12 * (z + high) / (2 * high)

    def weave(a, z):  # over and under, the next row turned round
        row = np.floor((z + high) / 0.085)
        return np.cos(np.pi * (a / (2 * np.pi) * 34 + row)) * np.abs(np.sin(np.pi * (z + high) / 0.085))
    basket = S.skin("Basket", "Timber", lambda u, v: (size(-high + 2 * high * u) * square(np.sin(2 * np.pi * v)), cy + 0.42 * size(-high + 2 * high * u) / 0.9 * square(-np.cos(2 * np.pi * v)), -high + 2 * high * u),
                    (0, 0.5, 1), np.linspace(0, 1, 17), 0.06, lambda u, v: 0.018 * weave(2 * np.pi * v, -high + 2 * high * u), [willow, dark], lambda u, v: (np.abs(weave(2 * np.pi * v, -high + 2 * high * u)) < 0.16).astype(int), fine=(220, 520))
    rim = S.loop("Rim", "Timber", lambda u: (0.95 * square(np.sin(2 * np.pi * u)), cy - 0.44 * square(np.cos(2 * np.pi * u)), high + 0 * u), (0.055, 0.05), 14, 4, side=(0, 0, 1), families=[willow], relief=lambda u, v: 0.012 * np.sin(2 * np.pi * (v + 26 * u)))
    stones = []
    grey, pale = "Bone#A39E94~r1.4~h0.3", "Bone#C4BEB2~r1.4~h0.3"
    for k, (x, y, z, r, lean) in enumerate(((-0.5, 0.98, 0.84, (0.36, 0.3, 0.2), -12), (0.14, 1.08, 0.9, (0.34, 0.32, 0.24), 8), (0.6, 0.94, 0.82, (0.26, 0.3, 0.2), 22), (-0.18, 0.96, 1.14, (0.3, 0.26, 0.16), 14))):
        stones.append(_lump(f"Paver{k}", "Bone", [grey, pale], r, 11 + k, 0.1, 1, lambda co: co[:, 2] > 0.1, at=(x, y, z), rot=(6, lean, 20 * k)))
    clay = "Bone#9C6448~r1.5~h0.4"
    bricks = [forge.place(o, at=at, rot=rot) for k, (at, rot) in enumerate((((0.3, 0.92, 1.08), (8, -14, 24)), ((-0.62, 1.12, 1.0), (-10, 12, -50)))) for o in S.bar(f"Brick{k}", "Bone", [(-0.21, 0, 0), (0.21, 0, 0)], [(0.12, 0.07)] * 2, square=9, fine_family=clay)]
    coins = [_coin(f"Stray{k}", at, 0.085, facing=180, lean=lean) for k, (at, lean) in enumerate((((-0.12, 1.32, 0.86), 20), ((0.5, 1.28, 0.9), -30)))]
    # over her shoulders and under her arms back to the basket, clear of her braids
    straps = [S.bar(f"Strap{i}", "Leather", [(x * 0.8, 0.64, 0.34), (x * 0.8, 0.5, 0.83), (x * 0.79, 0, 0.86), (x * 0.8, -0.49, 0.84), (x * 0.82, -0.59, 0.4), (x * 0.88, -0.58, -0.05), (x * 1.03, -0.36, -0.3), (x * 1.04, 0.36, -0.36), (x * 0.86, 0.66, -0.38)], [(0.09, 0.02)] * 9, side=(1, 0, 0), fine_family=hide, smooth=2) for i, x in enumerate((-1, 1))]
    return _on("UpperTorso", [vest, _badge("Mark", (0, -0.6, 0.16), 0.24, seam), basket, rim, stones, bricks, coins, straps])


def mags_belt():
    """Her trowel, white with mortar, and the crew's bag of coins to press."""
    hide, rim = "Leather#6A4A34~s3~h0.6", "Leather#40302A~s4~h0.5"
    steel, mortar, ash = "Iron#8E8C88~r0.9~w0.8~h0.2", "Rock#C2BCB0~s2", "Timber#B08C5C~g~s2"
    blade = S.slab("Trowel", "Iron", lambda s, t: (-0.62 + (t - 0.5) * 2 * np.interp(s, (0, 0.12, 0.3, 1), (0.08, 0.17, 0.18, 0.01)), -0.36 - 0.52 * s), lambda s, t: 0.014 + 0 * s, (0, 0.12, 0.3, 1), (0, 0.5, 1),
                   families=[steel, mortar], region=lambda s, t: (s + 0.35 * S.noise(s * 3, t * 3, 2.2, 6) > 0.72).astype(int), fine=(80, 60))
    for o in blade:
        forge.place(o, at=(0, -0.7, 0))
    neck = S.bar("Neck", "Iron", [(-0.62, -0.7, -0.38), (-0.62, -0.78, -0.28), (-0.62, -0.76, -0.16)], [(0.02, 0.02)] * 3, fine_family=steel, smooth=2)
    grip = S.turned("Grip", "Timber", [(0, 0.17), (0.05, 0.15), (0.045, -0.12), (0, -0.14)], 7, at=(-0.62, -0.75, 0.0), fine_family=ash)
    loop = S.bar("Loop", "Leather", [(-0.76, -0.58, -0.04), (-0.7, -0.79, -0.05), (-0.54, -0.79, -0.05), (-0.48, -0.58, -0.04)], [(0.045, 0.014)] * 4, side=(0, 0, 1), fine_family=hide)
    bag = _pouch("Bag", (0.55, -0.8, -0.3), 0.3, 0.38, HIDE)
    spill = [_coin("Loose", (0.55, -0.98, 0.0), 0.085, lean=0)]
    buckle = S.loop("Buckle", "Iron", lambda u: (0.13 * _round(np.sin(2 * np.pi * u), 0.45), -0.61 + 0 * u, 0.05 + 0.15 * _round(np.cos(2 * np.pi * u), 0.45)), (0.024, 0.02), 10, 4, families=[steel])
    return _on("LowerTorso", [_belt("Belt", 0.05, hide, rim, 0.12), buckle, blade, neck, grip, loop, bag, spill])


def mags_knee():
    """Knee pads: she works kneeling. The same mesh serves both legs."""
    hide, rim, dust = "Leather#8A6242~s3~h0.6", "Leather#4A3426~s4~h0.5", "Rock#B8B0A2~s2"

    def dome(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, (0, 0.45, 0.8, 1), (0.01, 0.3, 0.44, 0.46))
        return r * _round(np.sin(a), 0.7), np.interp(u, (0, 0.45, 0.8, 1), (-0.74, -0.71, -0.62, -0.52)), 0.4 - 0.8 * r * _round(np.cos(a), 0.7)
    pad = S.skin("Pad", "Leather", dome, (0, 0.45, 0.8, 1), np.linspace(0, 1, 11), 0.0, lambda u, v: 0.016 * (u > 0.86) - 0.014 * (np.abs(u - 0.5) < 0.02), [hide, rim, THREAD, dust],
                 lambda u, v: np.where(u > 0.86, 1, np.where(_stitch(v * 2.4, (u - 0.8) * 0.45, 0.01, 0.09), 2, np.where((u < 0.4) & (S.noise(v * 6, u * 4, 2, 3) > 0.45), 3, 0))), fine=(90, 200))
    straps = [S.loop(f"Strap{i}", "Leather", lambda u, z=z: (*_hug(u, 0.518, 0.53, 0.518), z + 0 * u), (0.05, 0.02), 12, 4, side=(0, 0, 1), square=4, families=[rim]) for i, z in enumerate((0.26, 0.52))]
    return _on("LowerLeg", [pad, straps])


# --------------------------------------------------------------------------
# Harl: a hood, a torn mantle, and coins he dug out of the road
# --------------------------------------------------------------------------
MOSS, MOSS_DARK, STOLEN = "Cloth#4C5646~s1.5", "Cloth#30372E~s1.5", "Cloth#8A5E2C~s1.8"


def harl_hood():
    limit = lambda az: 40 + 98 * (1 / (1 + np.exp(-(np.abs(az) - 47) / 5.5)))

    def surf(u, v):
        az = (v - 0.5) * 360
        u = np.maximum(u, 0)
        front = np.exp(-(az / 48) ** 2)
        lift = 0.135 + 0.08 * front * u ** 3 + 0.09 * np.clip(-np.cos(np.radians(az)), 0, 1) * np.sin(np.pi * np.minimum(u, 1)) + 0.012 * np.cos(np.radians(az) * 7) * u
        return _head(az, u * limit(az), lift)
    hem = lambda u: u > 0.93
    hood = S.skin("Hood", "Cloth", surf, (0, 0.2, 0.31, 0.43, 0.68, 0.88, 1), np.linspace(0, 1, 21), 0.03, lambda u, v: 0.012 * hem(u), [MOSS, MOSS_DARK], lambda u, v: hem(u).astype(int), fine=(170, 480))
    return _on("Head", [hood])


def harl_mantle():
    """A torn mantle, longer on one side, mended with a strip of a stolen Viatic banner; round his neck, coins with the mortar still on."""
    def surf(u, v):
        a = 2 * np.pi * (0.03 + 0.94 * v)
        s, c = np.sin(a), -np.cos(a)
        out = np.interp(u, (0, 0.22, 0.45, 1), (0.52, 0.98, 1.2, 1.27))
        rags = 0.1 * np.abs(np.sin(a * 6.5)) + 0.07 * np.abs(np.sin(a * 11 + 1))
        low = -0.15 - 0.75 * np.clip(c, 0, 1) ** 0.8 - 0.55 * np.clip(-s, 0, 1) + rags
        z = np.where(u < 0.45, np.interp(u, (0, 0.22, 0.45), (1.0, 0.95, 0.7)), 0.7 + (low - 0.7) * (u - 0.45) / 0.55)
        return out * _round(s, 0.52), out * np.interp(u, (0, 0.22, 1), (0.92, 0.66, 0.6)) * _round(c, 0.52), z
    at = lambda u: 0.89 - 0.1 * (u - 0.5)  # over his right shoulder, seen from the front and the side
    strip = lambda u, v: (np.abs(v - at(u)) < 0.088) & (u > 0.32)
    sewn = lambda u, v: (np.abs(np.abs(v - at(u)) - 0.093) < 0.006) & (u > 0.32) & ((u * 26) % 1 < 0.55)
    sign = lambda u, v: _sun((v - at(u)) * 6 / 0.36, (u - 0.66) * 2.5 / 0.36)
    frayed = lambda u, v: u > 0.95 - 0.03 * np.abs(np.sin(v * 60))
    mantle = S.skin("Mantle", "Cloth", surf, (0, 0.22, 0.45, 0.72, 1), np.linspace(0, 1, 24), 0.045, lambda u, v: 0.012 * strip(u, v) + 0.006 * np.sin(v * 48) * u, [MOSS, MOSS_DARK, STOLEN, THREAD, SUN_THREAD],
                    lambda u, v: np.where(sign(u, v), 4, np.where(sewn(u, v), 3, np.where(strip(u, v), 2, np.where(frayed(u, v), 1, 0)))), fine=(240, 720))
    neck = lambda u: (0.72 * np.sin(2 * np.pi * u), 0.02 - 0.66 * np.cos(2 * np.pi * u), 0.94 - 0.12 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    roll = S.loop("Cowl", "Cloth", neck, (0.13, 0.12), 12, 5, side=(0, 0, 1), relief=lambda u, v: 0.02 * np.sin(2 * np.pi * (2 * v + 6 * u)), families=[MOSS_DARK])
    line = [(-0.56, -0.58, 0.88), (-0.5, -0.8, 0.5), (-0.34, -0.86, 0.22), (0, -0.87, 0.04), (0.34, -0.86, 0.22), (0.5, -0.8, 0.5), (0.56, -0.58, 0.88)]
    cord = S.bar("Cord", "Cloth", line, [(0.018, 0.018)] * 7, segs=4, square=2, fine_family=CORD, smooth=2)
    mortar = "Rock#B4AEA2~s2"
    loot = []
    for k, (x, z, r) in enumerate(((-0.35, 0.18, 0.095), (-0.18, 0.04, 0.11), (0.01, -0.03, 0.125), (0.2, 0.05, 0.1), (0.36, 0.2, 0.11))):
        at = (x, -0.91, z)
        loot.append(_coin(f"Loot{k}", at, r, lean=0))
        loot.append(S.detail(forge.place(forge.rock(f"Mortar{k}", mortar, (0.05, 0.02, 0.035), 5 + k, 0.3, 1), at=(x + r * 0.6 * (-1) ** k, -0.93, z - r * 0.55))))
    return _on("UpperTorso", [mantle, roll, cord, loot])


def harl_belt():
    """The bar he lifts them with, and a sack for the rest."""
    hide, rim = "Leather#4E3C30~s3~h0.6", "Leather#2E2520~s4~h0.5"
    iron = "Iron#5E5C5A~r1.1~w0.8~h0.4"
    bar = S.bar("PryBar", "Iron", [(-0.4, -0.72, 0.3), (-0.5, -0.74, 0.26), (-0.55, -0.72, 0.1), (-0.66, -0.72, -0.85), (-0.67, -0.78, -0.98)], [(0.045, 0.014), (0.036, 0.026), (0.034, 0.034), (0.034, 0.034), (0.05, 0.012)], side=(1, 0, 0), fine_family=iron, smooth=2)
    strap = S.bar("Loop", "Leather", [(-0.74, -0.58, 0.0), (-0.68, -0.78, 0.0), (-0.46, -0.78, 0.0), (-0.4, -0.58, 0.0)], [(0.05, 0.014)] * 4, side=(0, 0, 1), fine_family=hide)
    sack = _pouch("Sack", (0.52, -0.82, -0.4), 0.33, 0.45, "Cloth#7A6C54~s2")
    rope = [S.loop(f"Rope{i}", "Cloth", lambda u, i=i: (*_hug(u, 1.045, 0.575, 0.55), 0.09 - 0.1 * i + 0.02 * np.sin(4 * np.pi * u + i)), (0.05, 0.045), 16, 3, side=(0, 0, 1), relief=lambda u, v: 0.012 * np.sin(2 * np.pi * (v + 40 * u)), families=["Cloth#8C7650~s3"]) for i in (0, 1)]
    return _on("LowerTorso", [rope, bar, strap, sack])


ITEMS = {"NpcAncelHat": ancel_hat, "NpcAncelCloak": ancel_cloak, "NpcAncelBelt": ancel_belt,
         "NpcTobin": tobin_cape, "NpcTobinBelt": tobin_belt,
         "NpcAldithScarf": aldith_scarf, "NpcAldithCord": aldith_cord, "NpcAldithSkirt": aldith_skirt,
         "NpcMagsHod": mags_hod, "NpcMagsBelt": mags_belt, "NpcMagsKnee": mags_knee,
         "NpcHarlHood": harl_hood, "NpcHarlMantle": harl_mantle, "NpcHarlBelt": harl_belt}
UNIT_OF = {"NpcAncelHat": "Head", "NpcAncelCloak": "UpperTorso", "NpcAncelBelt": "LowerTorso",
           "NpcTobin": "UpperTorso", "NpcTobinBelt": "LowerTorso",
           "NpcAldithScarf": "Head", "NpcAldithCord": "UpperTorso", "NpcAldithSkirt": "LowerTorso",
           "NpcMagsHod": "UpperTorso", "NpcMagsBelt": "LowerTorso", "NpcMagsKnee": "LowerLeg",
           "NpcHarlHood": "Head", "NpcHarlMantle": "UpperTorso", "NpcHarlBelt": "LowerTorso"}
MAP_SIZE = {name: 256 if name in ("NpcMagsKnee", "NpcHarlHood", "NpcAldithScarf") else 512 for name in ITEMS}
S.CAGE_OF.update({name: {"Head": 0.05, "UpperTorso": 0.05, "LowerTorso": 0.09, "LowerLeg": 0.05}[part] for name, part in UNIT_OF.items()})  # in shares of the body part
S.CAGE_OF["NpcMagsHod"] = 0.07  # the vest's lower edge
