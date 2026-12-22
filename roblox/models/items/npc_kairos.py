"""The people of the City of Kairos, dressed like the rest of the named people: full clothes, a role piece, a story detail.

Purpose: Hesper Valk (clerk of welcome), Notary Corvin Ashe (undead ninety years), Houndmaster Ysolde Marr, Nim Calloway
(apprentice at a prosthetic atelier), the Soulful Dead, a Thinking Machine that sorts the dead files, Luprecal (lich).
Quest rule: no vial, no dead file, no reported face; nothing on Nim or on Luprecal tells which side they are on.
The dead are well kept and tidy: no wounds, no blood, no open flesh anywhere (rule of the owner).
Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_gear.py, npc_road.py, npc_brewham.py, npc_vessina.py.
Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from npc_brewham import _box
from npc_gear import _band, _on, _round, _skirt
from npc_road import _belt
from npc_vessina import SILVER, _cape, _collar, _hem, _sash

WORKSHOP = S

BRASS = K.BRASS
FELL, FELL_DARK, FELL_PALE = "Cloth#5E8F72~s1.2", "Cloth#35523F~s1.2", "Cloth#CFE0CE~s1.2"  # the green twilight of the city


def _fine(parts) -> list:
    """Only the baked layer of a block: seen in the maps, costs no triangles."""
    return [o for o in S._flat(parts) if o.get("layer", "hi") == "hi"]


def _jelly(x, z):
    """The city's jellyfish: (bell, arms), x and z in -1..1."""
    bell = (np.hypot(x / 0.62, (z - 0.12) / 0.62) < 1) & (z > 0.12 - 0.08 * np.abs(np.sin(x * 14)))
    arms = (z < 0.1) & (z > -0.85) & (np.abs(((x - 0.09 * np.sin(z * 9)) / 0.24 + 0.5) % 1 - 0.5) < 0.12) & (np.abs(x) < 0.5)
    return bell, arms


def _disc(name, at, r, ground, mark, draw, flat=0.02, back=False):
    """A round badge facing the front (or the back): draw(x, z) gives the raised mark."""
    turn = -1 if back else 1
    x0, y0, z0 = at
    pick = lambda u, v: draw(u * np.sin(2 * np.pi * v), u * np.cos(2 * np.pi * v))
    return S.skin(name, "Iron", lambda u, v: (x0 + turn * r * u * np.sin(2 * np.pi * v), y0 - turn * flat * (1 - u ** 2), z0 + r * u * np.cos(2 * np.pi * v)), (0, 1), np.linspace(0, 1, 11), 0.035,
                  lambda u, v: np.where(u > 0.88, 0.014, 0.012 * pick(u, v)), [ground, mark], lambda u, v: ((u > 0.88) | pick(u, v)).astype(int), fine=(100, 220))


# --------------------------------------------------------------------------
# Hesper Valk: sea-glass green and white, the friendliest thing in the fog
# --------------------------------------------------------------------------
def hesper():
    """A clerk's short cape with the city's jellyfish on the back, and a tall lantern-shaped collar; three buttons for three manners."""
    where = lambda u, v: ((v - 0.5) * 7.0, (0.62 - u) * 3.6)
    jelly = lambda u, v: np.where(np.maximum(np.abs(where(u, v)[0]), np.abs(where(u, v)[1])) < 1, _jelly(*where(u, v))[0] | _jelly(*where(u, v))[1], False)
    paint = lambda u, v: np.where(jelly(u, v) | (np.abs(np.minimum((1 - u) * 1.6, np.minimum(v, 1 - v) * 4.5) - 0.09) < 0.014), 1, np.where(_hem(u, v, 0.04), 2, 0))
    cape = _cape("Cape", [FELL, FELL_PALE, FELL_DARK], 0.09, 0.82, 1.24, -0.3, -0.85, deep=0.62, ranks=21, folds=4, paint=paint, relief=lambda u, v: 0.007 * jelly(u, v))
    collar = _collar("Collar", [FELL_PALE, FELL], 0.3, 0.22, gap=0.12)
    front = S.skin("Front", "Cloth", lambda u, v: ((v - 0.5) * 1.1, -0.54 - 0.025 * np.sin(np.pi * np.clip(v, 0, 1)), 0.76 - 1.5 * u), (0, 1), np.linspace(0, 1, 4), 0.02, lambda u, v: 0.006 * (np.abs(np.abs(v - 0.5) - 0.24) < 0.02), [FELL_PALE, "Cloth#9DB8A2~s1.2"], lambda u, v: (np.abs(np.abs(v - 0.5) - 0.24) < 0.02).astype(int), fine=(150, 120))
    buttons = [S.turned(f"Manner{i}", "Brass", [(0, 0.03), (0.075, 0.02), (0.08, -0.02)], 8, at=(0, -0.58, 0.42 - 0.34 * i), rot=(90, 0, 0), fine_family=BRASS, fine_profile=[(0, 0.035), (0.03, 0.03), (0.036, 0.012), (0.055, 0.012), (0.062, 0.03), (0.08, 0.0), (0.08, -0.02)]) for i in range(3)]
    return _on("UpperTorso", [cape, collar, front, buttons])


def hesper_skirt():
    """A narrow city skirt, a guest bell to ring people in, and a posy for whoever steps off the ferry."""
    wave = lambda u, v: (np.abs(((u - 0.86 + 0.012 * np.sin(v * 2 * np.pi * 21)) * 26) % 1 - 0.5) < 0.14) & (u > 0.8) & (u < 0.96)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.28, 1.21), 2.84, 7, [FELL_DARK, FELL_PALE, FELL], lambda u, v: np.where(wave(u, v), 1, np.where(u > 0.8, 2, 0)), lambda u, v: 0.005 * wave(u, v), train=0.1)
    sash = _sash("Sash", FELL_PALE, 0.22, 0.2, side=1.06, front=0.61, back=0.6)
    bell = [S.turned("Bell", "Brass", [(0, 0.2), (0.07, 0.18), (0.11, 0.02), (0.19, -0.16), (0.16, -0.16), (0, -0.02)], 10, at=(-0.58, -0.86, -0.34), fine_family=BRASS),
            S.turned("Clapper", "Brass", [(0, 0.04), (0.045, 0), (0, -0.045)], 6, at=(-0.58, -0.86, -0.53), fine_family=BRASS),
            S.bar("BellStrap", "Cloth", [(-0.58, -0.62, 0.14), (-0.58, -0.8, 0.08), (-0.58, -0.86, -0.15)], [(0.045, 0.014)] * 3, side=(1, 0, 0), fine_family=FELL)]
    posy = []
    for i, (x, y, z, colour) in enumerate(((0.5, -0.8, 0.06, "#E9E4C8"), (0.66, -0.82, 0.12, "#A9CDB4"), (0.58, -0.92, 0.2, "#E9E4C8"), (0.72, -0.78, -0.04, "#C9B7D6"))):
        posy.append(S.turned(f"Bloom{i}", "Cloth", [(0, 0.05), (0.06, 0.07), (0.115, 0.03), (0.05, -0.05)], 7, at=(x, y, z), rot=(35, 12 * (i - 1.5), 0), fine_family=f"Cloth{colour}~s1", fine_profile=[(0, 0.03), (0.03, 0.045), (0.045, 0.02), (0.08, 0.06), (0.115, 0.03), (0.05, -0.05)]))
        posy.append(S.bar(f"Stem{i}", "Cloth", [(x, y, z), (0.6 + 0.2 * (x - 0.6), -0.75, -0.2), (0.6 - 0.25 * (x - 0.6), -0.74, -0.46)], [(0.014, 0.014)] * 3, segs=3, square=2, fine_family="Cloth#5C7A4E~s1.5"))
    return _on("LowerTorso", [skirt, sash, bell, posy])


# --------------------------------------------------------------------------
# Notary Corvin Ashe: ninety years dead and never late. Ink black, ivory, one ribbon of contract green
# --------------------------------------------------------------------------
INK, INK_DARK, IVORY = "Cloth#4A4A56~s1.2", "Cloth#2E2E38~s1.2", "Cloth#E6DEC8~s1.1"


def corvin_hat():
    at = (0, 0.14, 0.2, 0.66, 0.72, 1)

    def surf(u, v):  # a stovepipe hat, a fashion of ninety years ago, brushed every morning
        a = 2 * np.pi * v
        r = np.interp(u, at, (0.01, 0.64, 0.68, 0.7, 0.76, 1.0))
        z = np.interp(u, at, (1.62, 1.61, 1.56, 0.5, 0.42, 0.42)) + 0.05 * np.abs(np.sin(a)) ** 3 * np.clip((u - 0.72) / 0.28, 0, 1)
        return r * np.sin(a), r * np.cos(a), z
    ribbon = lambda u: (u > 0.56) & (u < 0.67)
    hat = S.skin("Hat", "Cloth", surf, at, np.linspace(0, 1, 17), 0.045, lambda u, v: 0.014 * ribbon(u) + 0.008 * (u > 0.96), [INK, FELL, INK_DARK], lambda u, v: np.where(ribbon(u), 1, np.where(u > 0.96, 2, 0)), fine=(220, 380))
    return _on("Head", [hat])


def corvin():
    """A notary's cape and bands, and the Contract itself: a scroll that starts over his shoulder and reaches his knee."""
    paint = lambda u, v: _hem(u, v, 0.03).astype(int)
    cape = _cape("Cape", [INK, INK_DARK], 0.08, 0.84, 1.26, -0.2, -0.9, deep=0.64, ranks=21, folds=5, paint=paint, relief=lambda u, v: 0.008 * _hem(u, v, 0.03))
    bands = [S.bar(f"Band{x}", "Cloth", [(x * 0.03, -0.6, 0.8), (x * 0.09, -0.68, 0.5), (x * 0.14, -0.67, 0.1)], [(0.06, 0.03), (0.1, 0.02), (0.13, 0.014)], side=(1, 0, 0), square=5, fine_family=IVORY) for x in (-1, 1)]

    def scroll(u, v):
        x = (v - 0.5) * 2
        y = np.interp(u, (0, 0.12, 0.22, 0.34, 0.5, 1), (0.84, 0.76, 0.24, -0.72, -0.8, -1.0))
        z = np.interp(u, (0, 0.12, 0.22, 0.34, 0.5, 1), (0.3, 0.94, 1.05, 0.99, 0.3, -1.95))
        return 0.62 + 0.27 * x + 0.03 * np.sin(u * 9), y - 0.02 * np.cos(x * 1.6), z
    line = lambda u, v: (np.abs((u * 46) % 1 - 0.5) < 0.14) & (v > 0.14) & (v < 0.5 + 0.36 * np.abs(np.sin(np.floor(u * 46) * 1.7))) & (S.noise(v * 30, np.floor(u * 46) * 3.0, 1.0, 5) > -0.4) & (u > 0.3) & (u < 0.86)
    paper = S.skin("Contract", "Bone", scroll, (0, 0.12, 0.22, 0.34, 0.5, 0.75, 1), np.linspace(0, 1, 3), 0.03, None, ["Bone#EFE4C8~r1.3~h0.12", "Bone#4A443C~r1.1~h0"], lambda u, v: line(u, v).astype(int), fine=(520, 90))
    foot = [S.turned("Roller", "Timber", [(0, 0.34), (0.05, 0.33), (0.055, 0), (0.05, -0.33), (0, -0.34)], 7, at=(0.64, -0.99, -1.97), rot=(0, 90, 0), fine_family="Bone#5A4636~s2~r0.7")]
    seal = [_disc("Seal", (0.62, -0.93, -1.42), 0.13, "Bone#4E7E62~r0.6~h0.1", "Bone#77A889~r0.6~h0.1", lambda x, z: _jelly(x * 1.3, z * 1.3)[0] | _jelly(x * 1.3, z * 1.3)[1])]
    return _on("UpperTorso", [cape, bands, paper, foot, seal])


def corvin_belt():
    """The skirts of an old frock coat; a stamp, a row of pens; a pocket watch that stopped ninety years ago."""
    def surf(u, v):
        a = 2 * np.pi * (0.1 + 0.8 * v)
        grow = np.maximum(u, 0) ** 0.8
        return -(1.07 + 0.14 * grow) * _round(np.sin(a), 0.32), -(0.585 + 0.22 * grow) * _round(np.cos(a), 0.32), 0.16 - 1.55 * u
    vent = lambda u, v: (np.abs(v - 0.5) < 0.0015) & (u > 0.25)
    skirts = S.skin("Skirts", "Cloth", surf, (0, 0.2, 1), np.linspace(0, 1, 19), 0.04, lambda u, v: 0.008 * _hem(u, v, 0.03, 2.4) - 0.01 * vent(u, v), [INK, INK_DARK], lambda u, v: (_hem(u, v, 0.03, 2.4) | vent(u, v)).astype(int), fine=(150, 560))
    y = -0.72
    watch = [_disc("Watch", (-0.5, y - 0.06, -0.34), 0.19, "Bone#EFE8D6~r0.8~h0.05", "Bone#4A4438~r0.8~h0", lambda x, z: ((np.abs(x) < 0.05) & (z > -0.05) & (z < 0.6)) | ((np.abs(z) < 0.05) & (x > -0.05) & (x < 0.45)) | ((np.hypot(x, z) > 0.68) & (np.abs((np.arctan2(x, z) / (2 * np.pi) * 12) % 1 - 0.5) > 0.43))),
             S.bar("WatchChain", "Iron", [(-0.5, y - 0.04, -0.18), (-0.42, y - 0.03, -0.02), (-0.2, -0.65, -0.06), (0.02, -0.62, 0.08)], [(0.018, 0.018)] * 4, segs=4, square=2, fine_family=SILVER)]
    pens = [S.bar(f"Pen{i}", "Bone", [(-0.14 + 0.1 * i, -0.66, 0.02), (-0.14 + 0.1 * i, -0.67, 0.3), (-0.12 + 0.1 * i, -0.68, 0.62)], [(0.014, 0.014), (0.02, 0.014), (0.045, 0.01)], side=(1, 0, 0), square=2.5, fine_family=("Cloth#F4EFE2~s1", "Cloth#5E9A74~s1", "Cloth#3E3E4A~s1")[i], follow=True) for i in range(3)]
    loop = S.bar("PenLoop", "Leather", [(-0.22, -0.6, 0.12), (-0.04, -0.7, 0.12), (0.14, -0.6, 0.12)], [(0.05, 0.014)] * 3, side=(0, 0, 1), fine_family="Leather#6A5648~s3~h0.4")
    return _on("LowerTorso", [skirts, _belt("Belt", 0.1, "Leather#6A5648~s3~h0.6", "Leather#3E3430~s4~h0.5", 0.11, front=0.6), watch, pens, loop])


# --------------------------------------------------------------------------
# Ysolde Marr: rust red leather and bronze; a coat for running beside something fast
# --------------------------------------------------------------------------
RUST, RUST_DARK, TANNED = "Leather#B0603E~s3~h0.4", "Leather#6E3A28~s3~h0.4", "Leather#C09468~s3~h0.4"


def ysolde():
    """A padded handler's coat, thick on the arm the lead pulls; the long lead worn across her, its collar still buckled and kept oiled."""
    def surf(u, v):
        a = 2 * np.pi * (0.03 + 0.94 * v)
        s, c = np.sin(a), -np.cos(a)
        out = np.interp(u, (0, 0.14, 0.3, 1), (0.56, 0.94, 1.05, 1.06))
        deep = np.interp(u, (0, 0.14, 0.3, 1), (0.9, 0.63, 0.545, 0.55))
        return -out * _round(s, 0.4), out * deep * _round(c, 0.4), np.interp(u, (0, 0.14, 0.3, 1), (0.92, 0.88, 0.7, -0.86))
    quilt = lambda u, v: (np.abs((u * 7 + v * 26) % 1 - 0.5) > 0.46) | (np.abs((u * 7 - v * 26) % 1 - 0.5) > 0.46)
    coat = S.skin("Coat", "Leather", surf, (0, 0.14, 0.3, 1), np.linspace(0, 1, 21), 0.04, lambda u, v: np.where(_hem(u, v, 0.03, 2.2), 0.012, -0.014 * quilt(u, v)), [RUST, RUST_DARK], lambda u, v: (_hem(u, v, 0.03, 2.2) | quilt(u, v)).astype(int), fine=(220, 660))
    collar = _collar("Collar", [RUST_DARK, TANNED], 0.16, 0.14, gap=0.1)
    lead = S.loop("Lead", "Leather", lambda u: (0.04 + 0.9 * np.sin(2 * np.pi * u), 0.68 * -_round(np.cos(2 * np.pi * u), 0.6), 0.12 - 0.94 * np.sin(2 * np.pi * u)), (0.1, 0.03), 20, 4, side=(-0.7, 0, 0.7), square=5, families=[TANNED, RUST_DARK], region=lambda u, v: (np.abs(np.abs(((v * 2) % 1) - 0.5) - 0.36) < 0.03).astype(int))
    ring = S.loop("HoundCollar", "Leather", lambda u: (0.42 + 0.27 * np.sin(2 * np.pi * u), 0.86 + 0.05 * np.cos(2 * np.pi * u), 0.02 + 0.27 * np.cos(2 * np.pi * u)), (0.09, 0.035), 14, 4, side=(0, 1, 0), square=5, families=["Leather#8E4A34~s3~h0.4"])
    studs = [S.stud((0.42 + 0.3 * np.sin(t), 0.86, 0.02 + 0.3 * np.cos(t)), 0.04, BRASS, 0) for t in np.linspace(0, 2 * np.pi, 9)[:-1]]
    whistle = [S.bar("WhistleCord", "Cloth", [(-0.44, -0.62, 0.78), (-0.2, -0.7, 0.4), (0.0, -0.72, 0.18), (0.2, -0.7, 0.4), (0.44, -0.62, 0.78)], [(0.016, 0.016)] * 5, segs=4, square=2, fine_family="Cloth#E0D2B0~s2"),
               S.turned("Whistle", "Brass", [(0, 0.16), (0.045, 0.15), (0.045, 0.02), (0.07, -0.04), (0.06, -0.13), (0, -0.14)], 7, at=(0, -0.74, 0.06), fine_family=BRASS)]
    return _on("UpperTorso", [coat, collar, lead, ring, studs, whistle])


def ysolde_arm():
    """The lead arm: a thick quilted sleeve with a bronze ring to clip to. Right arm only."""
    quilt = lambda u, v: np.abs((u * 6) % 1 - 0.5) > 0.44
    pad = S.skin("Pad", "Leather", lambda u, v: (np.interp(u, (0, 0.1, 0.2, 0.9, 1), (0.01, 0.52, 0.6, 0.63, 0.57)) * _round(np.sin(2 * np.pi * v), 0.28), np.interp(u, (0, 0.1, 0.2, 0.9, 1), (0.01, 0.52, 0.6, 0.63, 0.57)) * _round(np.cos(2 * np.pi * v), 0.28), np.interp(u, (0, 0.1, 0.2, 1), (0.72, 0.7, 0.6, -0.62))),
                 (0, 0.1, 0.2, 0.9, 1), np.linspace(0, 1, 13), 0.0, lambda u, v: -0.03 * quilt(u, v), [TANNED, RUST_DARK], lambda u, v: quilt(u, v).astype(int), fine=(170, 260))
    ring = S.loop("ArmRing", "Brass", lambda u: (-0.68 + 0 * u, 0.13 * np.sin(2 * np.pi * u), -0.1 + 0.13 * np.cos(2 * np.pi * u)), (0.03, 0.03), 9, 4, side=(1, 0, 0), families=[BRASS])
    return _on("UpperArm", [pad, ring])


def ysolde_belt():
    """The coat's tails; a tin of something good for a Hound that has done well."""
    def surf(u, v):
        a = 2 * np.pi * (0.13 + 0.74 * v)
        grow = np.maximum(u, 0) ** 0.8
        return -(1.07 + 0.2 * grow) * _round(np.sin(a), 0.32), -(0.585 + 0.4 * grow) * _round(np.cos(a), 0.32), 0.16 - 1.3 * u
    tails = S.skin("Tails", "Leather", surf, (0, 0.3, 1), np.linspace(0, 1, 19), 0.045, lambda u, v: 0.01 * _hem(u, v, 0.035, 2.4), [RUST, RUST_DARK], lambda u, v: _hem(u, v, 0.035, 2.4).astype(int), fine=(130, 560))
    tin = [S.turned("Tin", "Iron", [(0, 0.15), (0.17, 0.14), (0.17, -0.14), (0, -0.15)], 10, at=(0.6, -0.84, -0.22), fine_family="Bone#A9A08C~r0.6~h0.2", fine_profile=[(0, 0.15), (0.18, 0.15), (0.18, 0.06), (0.165, 0.055), (0.165, -0.13), (0, -0.15)]),
           S.bar("TinStrap", "Leather", [(0.6, -0.62, 0.16), (0.6, -0.8, 0.02), (0.6, -1.03, -0.05), (0.6, -1.03, -0.4)], [(0.045, 0.014)] * 4, side=(1, 0, 0), fine_family=RUST_DARK)]
    clip = [S.loop("Clip", "Brass", lambda u: (-0.55 + 0.07 * np.sin(2 * np.pi * u), -0.7 + 0 * u, -0.12 + 0.14 * np.cos(2 * np.pi * u)), (0.022, 0.022), 10, 4, side=(0, 1, 0), families=[BRASS])]
    return _on("LowerTorso", [_belt("Belt", 0.1, TANNED, RUST_DARK, 0.14, front=0.6), tails, tin, clip])


# --------------------------------------------------------------------------
# Nim Calloway: a work apron too big for them, pockets full of careful little hands
# --------------------------------------------------------------------------
OATMEAL, PLUMGREY, CORAL = "Cloth#D9C6A0~s1.5", "Cloth#7A6478~s1.4", "Cloth#D87E62~s1.3"


def nim():
    """A coral scarf, an apron to the chin, and a wooden hand on a stand of its own in the top pocket, half finished."""
    def bib(u, v):
        x = (v - 0.5) * 2
        return x * (0.62 + 0.14 * u), -0.55 - 0.03 * (1 - x ** 2), 0.52 - 1.36 * u
    pocket = lambda u, v: np.maximum(np.abs(v - 0.62) / 0.24, np.abs(u - 0.5) / 0.2)
    edge = lambda u, v: (np.abs(v - 0.5) > 0.455) | (u < 0.04)
    front = S.skin("Bib", "Cloth", bib, (0, 1), np.linspace(0, 1, 5), 0.04, lambda u, v: 0.008 * edge(u, v) + 0.016 * (pocket(u, v) < 1), [OATMEAL, "Cloth#A08A62~s1.5", "Cloth#C6B086~s1.5"], lambda u, v: np.where(edge(u, v) | (np.abs(pocket(u, v) - 0.94) < 0.06), 1, np.where(pocket(u, v) < 1, 2, 0)), fine=(200, 200))
    straps = [S.bar(f"Strap{x}", "Cloth", [(x * 0.52, -0.58, 0.46), (x * 0.56, -0.5, 0.82), (x * 0.52, 0.2, 0.88), (x * 0.3, 0.55, 0.6), (-x * 0.5, 0.56, -0.7)], [(0.075, 0.018)] * 5, side=(1, 0, 0), fine_family="Cloth#A08A62~s1.5", follow=True) for x in (-1, 1)]
    wood = "Bone#D2A56E~s2~r1.1"
    x, y, z = 0.17, -0.66, 0.0
    hand = [S.bar("Palm", "Timber", [(x, y, z - 0.1), (x, y, z + 0.1), (x, y, z + 0.18)], [(0.075, 0.035), (0.1, 0.04), (0.095, 0.035)], side=(1, 0, 0), square=4, fine_family=wood)]
    hand += [S.bar(f"Finger{k}", "Timber", [(x - 0.075 + 0.05 * k, y, z + 0.17), (x - 0.085 + 0.056 * k, y - 0.01, z + 0.27), (x - 0.09 + 0.06 * k, y - 0.03, z + (0.34, 0.38, 0.37, 0.32)[k])], [(0.022, 0.022)] * 3, side=(1, 0, 0), segs=4, square=2.5, fine_family=wood) for k in range(4)]
    hand += [S.bar("Thumb", "Timber", [(x + 0.08, y, z + 0.04), (x + 0.16, y - 0.02, z + 0.13), (x + 0.17, y - 0.03, z + 0.21)], [(0.026, 0.024)] * 3, side=(1, 0, 0), segs=4, square=2.5, fine_family=wood)]
    joints = [S.stud((x - 0.085 + 0.056 * k, y - 0.03, z + 0.27), 0.018, BRASS, 0) for k in range(4)]
    wrap = S.loop("Scarf", "Cloth", lambda u: (0.74 * np.sin(2 * np.pi * u), 0.02 - 0.63 * np.cos(2 * np.pi * u), 0.88 - 0.1 * np.cos(2 * np.pi * u)), (0.19, 0.14), 16, 6, side=(0, 0, 1), square=2.4, relief=lambda u, v: 0.016 * np.sin(2 * np.pi * (3 * v + 5 * u)), families=[CORAL])
    tail = S.skin("ScarfTail", "Cloth", lambda u, v: (0.4 + (v - 0.5) * 0.34, 0.58 + 0.16 * np.sin(np.pi * 0.5 * u) + 0.03 * np.cos(8 * u), 0.84 - 1.2 * u), np.linspace(0, 1, 4), np.linspace(0, 1, 3), 0.045, lambda u, v: 0.01 * np.sin(2 * np.pi * v * 4), [CORAL, "Cloth#9C4E3E~s1.3"], lambda u, v: (u > 0.9).astype(int), fine=(160, 60))
    return _on("UpperTorso", [front, straps, hand, joints, wrap, tail])


def nim_belt():
    """The apron's lower half, stained with walnut oil; a roll of small tools; a bundle for a delivery, plainly wrapped."""
    def surf(u, v):
        a = np.interp(v, (0, 1), (-1.85, 1.85))
        grow = np.maximum(u, 0) ** 0.8
        return (1.07 + 0.1 * grow) * _round(np.sin(a), 0.32), -(0.6 + 0.2 * grow) * _round(np.cos(a), 0.32), 0.14 - 1.75 * u
    stain = lambda u, v: S.noise(u * 4, v * 9, 1.0, 12) > 0.55
    lower = S.skin("Apron", "Cloth", surf, (0, 0.25, 1), np.linspace(0, 1, 13), 0.04, lambda u, v: 0.008 * _hem(u, v, 0.03, 2.2), [OATMEAL, "Cloth#A08A62~s1.5", "Cloth#C0A272~s1.5"], lambda u, v: np.where(_hem(u, v, 0.03, 2.2), 1, stain(u, v).astype(int) * 2), fine=(190, 380))
    roll = S.turned("ToolRoll", "Cloth", [(0, 0.3), (0.12, 0.29), (0.12, -0.29), (0, -0.3)], 8, at=(-0.56, -0.8, 0.0), rot=(0, 90, 0), fine_family=PLUMGREY)
    tools = [S.bar(f"Tool{i}", "Iron", [(-0.76 + 0.1 * i, -0.86, 0.05), (-0.77 + 0.1 * i, -0.87, 0.24 + 0.05 * (i % 2))], [(0.018, 0.018), (0.024, 0.014)], side=(1, 0, 0), segs=4, square=3, fine_family=(SILVER, "Bone#8A5A3A~r1", BRASS, "Bone#8A5A3A~r1")[i]) for i in range(4)]
    parcel = [_box("Parcel", "Bone", "Bone#C9AE84~r1.5~h0.2", (0.6, -0.84, -0.3), (0.2, 0.12, 0.16)),
              S.bar("ParcelString", "Cloth", [(0.6, -0.62, 0.12), (0.6, -0.8, -0.02), (0.6, -0.975, -0.12), (0.6, -0.975, -0.47)], [(0.018, 0.014)] * 4, side=(1, 0, 0), fine_family="Cloth#EFE8D8~s2"),
              S.bar("ParcelString2", "Cloth", [(0.4, -0.975, -0.3), (0.8, -0.975, -0.3)], [(0.018, 0.012)] * 2, side=(0, 0, 1), fine_family="Cloth#EFE8D8~s2")]
    return _on("LowerTorso", [_band("Tie", 0.12, 0.08, "Cloth#A08A62~s1.5", side=1.075, front=0.63, back=0.61), lower, roll, tools, parcel])


# --------------------------------------------------------------------------
# The Soulful Dead: he remembers everything, so he carries it. Warm brown and candle gold in a green city
# --------------------------------------------------------------------------
UMBER, UMBER_DARK, CANDLE = "Cloth#9A6A48~s1.4", "Cloth#5E3E2C~s1.4", "Cloth#E3B860~s1.2"


def soulful():
    """A coat mended so often that the mends are the coat, and two halves of a brothers' scarf, both of them worn by him."""
    colours = [UMBER, UMBER_DARK, "Cloth#B5895A~s1.5", "Cloth#7E7A5A~s1.5", "Cloth#A85E48~s1.4", "Cloth#C8AE7C~s1.6"]
    cells = lambda u, v: (np.floor(u * 6 + 0.35 * np.sin(np.floor(v * 13) * 2.1)), np.floor(v * 13 + 0.3 * np.sin(np.floor(u * 6) * 1.7)))
    which = lambda u, v: (np.abs(np.sin(cells(u, v)[0] * 12.99 + cells(u, v)[1] * 78.23) * 43758.5) % 1)
    seam = lambda u, v: (np.abs((u * 6 + 0.35 * np.sin(np.floor(v * 13) * 2.1)) % 1 - 0.5) > 0.465) | (np.abs((v * 13 + 0.3 * np.sin(np.floor(u * 6) * 1.7)) % 1 - 0.5) > 0.465)
    paint = lambda u, v: np.where(seam(u, v), 1, np.select([which(u, v) < 0.45, which(u, v) < 0.6, which(u, v) < 0.75, which(u, v) < 0.88], [0, 2, 3, 4], 5))
    cloak = _cape("Cloak", colours, 0.09, 0.82, 1.34, -1.2, -2.1, deep=0.76, ranks=21, folds=6, paint=paint, relief=lambda u, v: -0.01 * seam(u, v))
    scarf = []
    for x, colour, low in ((-1, CANDLE, -0.55), (1, "Cloth#6E8CA6~s1.3", -0.3)):
        scarf.append(S.bar(f"Scarf{x}", "Cloth", [(-x * 0.2, 0.62, 0.88), (x * 0.62, 0.3, 0.94), (x * 0.58, -0.45, 0.9), (x * 0.3, -0.72, 0.62), (x * 0.24, -0.72, 0.1), (x * 0.27, -0.7, low)], [(0.12, 0.06), (0.13, 0.07), (0.13, 0.07), (0.14, 0.05), (0.16, 0.03), (0.17, 0.018)], side=(1, 0, 0.3), square=3, fine_family=colour, follow=True))
    knot = S.turned("ScarfKnot", "Cloth", [(0, 0.12), (0.13, 0.05), (0.13, -0.05), (0, -0.12)], 7, at=(0, -0.76, 0.56), rot=(0, 90, 0), fine_family=CANDLE)
    return _on("UpperTorso", [cloak, scarf, knot])


def soulful_belt():
    """What he keeps for his brother: a boy's wooden horse, a bundle of letters, a cup with two handles."""
    wood = "Bone#C79A62~s2~r1.2"
    x, y, z = 0.58, -0.86, -0.34
    horse = [S.bar("HorseBody", "Timber", [(x - 0.17, y, z), (x + 0.15, y, z)], [(0.075, 0.06)] * 2, side=(0, 0, 1), square=3, segs=6, fine_family=wood),
             S.bar("HorseNeck", "Timber", [(x + 0.11, y, z + 0.02), (x + 0.2, y, z + 0.2), (x + 0.3, y, z + 0.17)], [(0.065, 0.045), (0.055, 0.04), (0.03, 0.03)], side=(0.5, 0, -0.6), square=3, segs=5, fine_family=wood),
             [S.bar(f"HorseLeg{i}", "Timber", [(x + dx, y + dy, z - 0.04), (x + dx * 1.15, y + dy, z - 0.25)], [(0.03, 0.026), (0.024, 0.022)], side=(1, 0, 0), segs=4, square=3, fine_family=wood) for i, (dx, dy) in enumerate(((-0.13, -0.04), (-0.13, 0.04), (0.12, -0.04), (0.12, 0.04)))],
             S.bar("HorseTie", "Cloth", [(x, -0.62, 0.14), (x, -0.78, 0.06), (x, y, z + 0.07)], [(0.018, 0.018)] * 3, segs=4, square=2, fine_family="Cloth#E3D7B8~s2")]
    letters = [_box(f"Letter{i}", "Bone", ("Bone#EADFC4~r1.3~h0.15", "Bone#D8C8A2~r1.4~h0.2", "Bone#EFE6CE~r1.3~h0.15")[i], (-0.58 + 0.02 * i, -0.7 - 0.05 * i, -0.24 - 0.02 * i), (0.2, 0.02, 0.15)) for i in range(3)]
    string = [S.bar("LetterString", "Cloth", [(-0.55, -0.62, 0.12), (-0.55, -0.8, -0.06), (-0.55, -0.835, -0.1), (-0.55, -0.835, -0.42)], [(0.02, 0.012)] * 4, side=(1, 0, 0), fine_family="Cloth#6E8CA6~s1.3")]
    return _on("LowerTorso", [_belt("Belt", 0.08, "Leather#8A6242~s3~h0.6", "Leather#503A2A~s4~h0.5"), horse, letters, string])


# --------------------------------------------------------------------------
# A Thinking Machine: a smooth white mask, a clean canvas case, one drawer for every kind of page
# --------------------------------------------------------------------------
CANVAS, CANVAS_DARK, PORCELAIN = "Cloth#A9AD9E~s1.6", "Cloth#6A6E64~s1.6", "Bone#E8E6DC~r0.4~h0.05"


def sorter_mask():
    """The face its maker gave it: porcelain, two slots, no mouth, because nobody asked it to have one."""
    from npc_road import _head

    def surf(u, v):
        az, pol = -78 + 156 * v, 42 + 96 * u
        return _head(az, pol, 0.07 + 0.03 * np.cos(np.radians(az)) * np.sin(np.pi * np.clip(u, 0, 1)))
    ax, az_ = lambda v: (v - 0.5) * 156, lambda u: 42 + 96 * u
    slot = lambda u, v: (np.abs(np.abs(ax(v)) - 24) < 13) & (np.abs(az_(u) - 87) < 3.4)
    line = lambda u, v: (np.abs(ax(v)) < 0.9) & (np.abs(az_(u) - 87) > 9) | (np.abs(np.abs(ax(v)) - 24) < 0.9) & (az_(u) > 94)
    edge = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 0.62, np.minimum(v, 1 - v)) < 0.03
    mask = S.skin("Mask", "Bone", surf, np.linspace(0, 1, 6), np.linspace(0, 1, 11), 0.045, lambda u, v: np.where(slot(u, v), -0.03, -0.008 * line(u, v) + 0.01 * edge(u, v)), [PORCELAIN, "Bone#2A3A32~r0.6~h0", "Brass#B99A5A~r0.6~h0.1", "Bone#A9B8AC~r0.5~h0"], lambda u, v: np.where(slot(u, v), 1, np.where(edge(u, v), 2, np.where(line(u, v), 3, 0))), fine=(220, 330))
    hood = S.skin("Hood", "Cloth", lambda u, v: _head((v - 0.5) * 360, u * (40 + 90 * np.clip((np.abs((v - 0.5) * 360) - 46) / 40, 0, 1) ** 0.6), 0.12), (0, 0.25, 0.5, 0.75, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: 0.01 * (u > 0.93), [CANVAS, CANVAS_DARK], lambda u, v: ((u > 0.93) | (np.abs(v - 0.5) < 0.006)).astype(int), fine=(130, 340))
    return _on("Head", [mask, hood])


def sorter():
    """A cabinet of nine drawers on its back; tags on each say living, continued or dead. One drawer is not quite shut."""
    vest = S.skin("Vest", "Cloth", lambda u, v: _case(u, v), (0, 0.14, 0.3, 1), np.linspace(0, 1, 21), 0.035, lambda u, v: -0.01 * (np.abs((v * 8) % 1 - 0.5) > 0.48), [CANVAS, CANVAS_DARK], lambda u, v: ((np.abs((v * 8) % 1 - 0.5) > 0.48) | (u > 0.96)).astype(int), fine=(200, 520))
    wood, dark = "Bone#8C7A5E~s2~r1", "Bone#5C4E3C~s2~r1"
    cabinet = [_box("Cabinet", "Timber", dark, (0, 0.98, 0.1), (0.84, 0.36, 0.92)), _box("Top", "Timber", wood, (0, 0.98, 1.04), (0.9, 0.41, 0.045))]
    tags = ("Bone#A9D0B2~r1.2~h0.1", "Bone#E6DAB2~r1.2~h0.1", "Bone#8E8E92~r1.2~h0.1")
    for row in range(3):
        for col in range(3):
            out = 0.16 if (row, col) == (2, 2) else 0.0
            x, z = -0.54 + 0.54 * col, 0.7 - 0.6 * row
            cabinet.append(_box(f"Drawer{row}{col}", "Timber", wood, (x, 1.32 + out, z), (0.235, 0.06 + out / 2, 0.255)) if out else _fine(_box(f"Drawer{row}{col}", "Timber", wood, (x, 1.33, z), (0.235, 0.03, 0.255))))
            cabinet.append(_fine(_box(f"Tag{row}{col}", "Bone", tags[row], (x, 1.372 + out * 1.5, z + 0.08), (0.12, 0.008, 0.07))))
            cabinet.append(S.stud((x, 1.375 + out * 1.5, z - 0.1), 0.035, BRASS, 0))
    page = S.skin("LoosePage", "Bone", lambda u, v: (0.54 + (v - 0.5) * 0.34 + 0.05 * u, 1.46 + 0.05 * np.sin(u * 3), -0.24 + 0.34 * u), (0, 1), (0, 1), 0.02, None, ["Bone#EFE6CE~r1.3~h0.15"], fine=(40, 30))
    straps = [S.bar(f"CaseStrap{x}", "Leather", [(x * 0.66, 0.62, 0.7), (x * 0.7, 0.3, 0.92), (x * 0.7, -0.42, 0.88), (x * 0.76, -0.62, 0.4), (x * 1.0, -0.5, -0.2), (x * 1.07, 0.2, -0.45), (x * 0.66, 0.64, -0.6)], [(0.07, 0.02)] * 7, side=(1, 0, 0), fine_family="Leather#6E6252~s3~h0.4", follow=True) for x in (-1, 1)]
    plate = [_box("Task", "Brass", BRASS, (0, -0.6, 0.28), (0.24, 0.02, 0.1))] + [_fine(_box(f"TaskLine{i}", "Brass", "Bone#3E3626~r1~h0", (0, -0.623, 0.31 - 0.055 * i), (0.17 - 0.05 * i, 0.004, 0.011))) for i in range(2)]
    return _on("UpperTorso", [vest, cabinet, page, straps, plate])


def _case(u, v):
    a = 2 * np.pi * v
    out = np.interp(u, (0, 0.14, 0.3, 1), (0.56, 0.94, 1.03, 1.03))
    deep = np.interp(u, (0, 0.14, 0.3, 1), (0.88, 0.62, 0.53, 0.53))
    return -out * _round(np.sin(a), 0.38), out * deep * _round(np.cos(a), 0.38), np.interp(u, (0, 0.14, 0.3, 1), (0.88, 0.86, 0.72, -0.84))


def sorter_skirt():
    """A canvas skirt to the floor, so nobody has to see how it walks; a ring of a hundred index cards."""
    seam = lambda u, v: np.abs((v * 8) % 1 - 0.5) > 0.482
    skirt = _skirt("Skirt", (1.05, 0.565), (1.29, 1.23), 2.94, 7, [CANVAS, CANVAS_DARK], lambda u, v: (seam(u, v) | (u > 0.965)).astype(int), lambda u, v: -0.01 * seam(u, v), train=0.08)
    band = _band("Band", 0.13, 0.1, CANVAS_DARK, side=1.075, front=0.62, back=0.61)
    ring = S.loop("CardRing", "Brass", lambda u: (0.58 + 0.12 * np.sin(2 * np.pi * u), -0.76 + 0 * u, 0.0 + 0.12 * np.cos(2 * np.pi * u)), (0.02, 0.02), 10, 4, side=(0, 1, 0), families=[BRASS])
    cards = [forge.place(o, at=(0.58 + 0.03 * np.sin(i * 2.1), -0.7 - 0.045 * i, -0.24), rot=(0, 9 * np.sin(i * 1.9), 0)) for i in range(4) for o in S._flat(_box(f"Cards{i}", "Bone", ("Bone#EFE6CE~r1.3~h0.15", "Bone#A9D0B2~r1.3~h0.1", "Bone#EFE6CE~r1.3~h0.15", "Bone#CFC8B6~r1.3~h0.15")[i], (0, 0, 0), (0.15, 0.016, 0.2)))]
    return _on("LowerTorso", [skirt, band, ring, cards])


# --------------------------------------------------------------------------
# Luprecal: the most loyal lich in the city, if you ask his clothes
# --------------------------------------------------------------------------
LICH, LICH_DARK, LICH_GOLD, PALE = "Cloth#3E6A62~s1.1", "Cloth#22403C~s1.1", "Cloth#CDB26A~s2.5", "Cloth#D7E4D8~s1.1"


def luprecal():
    """Court dress with his master's jellyfish embroidered larger than anyone else's, and a high ruff that covers the whole neck."""
    where = lambda u, v: ((v - 0.5) * 4.4, (0.6 - u) * 2.9)
    on_back = lambda u, v: np.maximum(np.abs(where(u, v)[0]), np.abs(where(u, v)[1])) < 1
    bell = lambda u, v: on_back(u, v) & _jelly(*where(u, v))[0]
    arms = lambda u, v: on_back(u, v) & _jelly(*where(u, v))[1]
    small = lambda u, v: _hem(u, v, 0.09) & ~_hem(u, v, 0.075)
    paint = lambda u, v: np.where(bell(u, v), 3, np.where(arms(u, v) | small(u, v), 2, np.where(_hem(u, v, 0.075), 1, 0)))
    cope = _cape("Cope", [LICH, LICH_DARK, LICH_GOLD, PALE], 0.1, 0.8, 1.44, -1.5, -2.4, deep=0.84, ranks=21, folds=6, paint=paint, relief=lambda u, v: 0.008 * (bell(u, v) | arms(u, v) | small(u, v)))
    folds = 18

    def ruff(u, v):  # set close under the jaw all the way round
        a = 2 * np.pi * v
        r = 0.56 + 0.36 * np.clip(u, 0, 1)
        return -r * np.sin(a), 0.04 - r * 0.94 * np.cos(a), 0.93 + 0.1 * u + 0.055 * np.sin(a * folds) * np.clip(u * 1.5, 0, 1) + 0.12 * np.clip(-np.cos(a), 0, 1) * u
    neck = S.skin("Ruff", "Cloth", ruff, (0, 0.5, 1), np.linspace(0, 1, 2 * folds + 1), 0.04, None, [PALE, LICH_GOLD], lambda u, v: (u > 0.93).astype(int), fine=(80, 640))
    chain = S.bar("Office", "Brass", [(0.62 * np.sin(t), -0.66 - 0.05 * np.cos(t), 0.7 - 0.56 * np.cos(t) ** 2) for t in np.linspace(-1.3, 1.3, 9)], [(0.045, 0.02)] * 9, segs=4, square=3, fine_family=BRASS)
    likeness = _disc("Likeness", (0, -0.74, 0.02), 0.19, "Bone#22302C~r0.6~h0", BRASS, lambda x, z: (np.hypot(x / 0.34, (z - 0.12) / 0.42) < 1) | ((z < -0.28) & (np.abs(x) < 0.62 * np.clip(-z + 0.1, 0, 1) + 0.1)) | ((np.abs(x) < 0.36) & (z > 0.5) & (z < 0.62 + 0.16 * np.abs(np.sin(x * 13)))))
    return _on("UpperTorso", [cope, neck, chain, likeness])


def luprecal_robe():
    """A robe with sixty-four small gold flames, one for each of his Lordship's faces. He has counted them often."""
    grid = lambda u, v: ((v * 16) % 1 - 0.5, ((u - 0.2) / 0.19) % 1 - 0.5)
    drop = lambda x, z: np.abs(x) < 0.2 * np.clip(0.5 - z * 1.2, 0, 1) * np.clip((z + 0.36) * 5, 0, 1)
    spark = lambda u, v: drop(grid(u, v)[0] * 1.0, -grid(u, v)[1]) & (u > 0.2) & (u < 0.96)
    robe = _skirt("Gown", (1.05, 0.565), (1.36, 1.18), 2.94, 7, [LICH_DARK, LICH_GOLD, LICH], lambda u, v: np.where(spark(u, v) | (u > 0.975), 1, 0), lambda u, v: 0.006 * spark(u, v), train=0.12)
    sash = _sash("Sash", PALE, 0.34, 0.31, side=1.06, front=0.6, back=0.6)
    return _on("LowerTorso", [robe, sash])


ITEMS = {"NpcHesper": hesper, "NpcHesperSkirt": hesper_skirt, "NpcCorvinHat": corvin_hat, "NpcCorvin": corvin, "NpcCorvinBelt": corvin_belt,
         "NpcYsolde": ysolde, "NpcYsoldeArm": ysolde_arm, "NpcYsoldeBelt": ysolde_belt, "NpcNim": nim, "NpcNimApron": nim_belt,
         "NpcSoulful": soulful, "NpcSoulfulBelt": soulful_belt, "NpcSorterMask": sorter_mask, "NpcSorter": sorter, "NpcSorterSkirt": sorter_skirt,
         "NpcLuprecal": luprecal, "NpcLuprecalRobe": luprecal_robe}
UNIT_OF = {"NpcHesper": "UpperTorso", "NpcHesperSkirt": "LowerTorso", "NpcCorvinHat": "Head", "NpcCorvin": "UpperTorso", "NpcCorvinBelt": "LowerTorso",
           "NpcYsolde": "UpperTorso", "NpcYsoldeArm": "UpperArm", "NpcYsoldeBelt": "LowerTorso", "NpcNim": "UpperTorso", "NpcNimApron": "LowerTorso",
           "NpcSoulful": "UpperTorso", "NpcSoulfulBelt": "LowerTorso", "NpcSorterMask": "Head", "NpcSorter": "UpperTorso", "NpcSorterSkirt": "LowerTorso",
           "NpcLuprecal": "UpperTorso", "NpcLuprecalRobe": "LowerTorso"}
MAP_SIZE = {name: 256 if UNIT_OF[name] in ("Head", "UpperArm") else 512 for name in ITEMS}
S.CAGE_OF.update({name: {"LowerTorso": 0.12}.get(part, 0.05) for name, part in UNIT_OF.items()})  # in shares of the body part
