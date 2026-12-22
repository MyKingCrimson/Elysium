"""The people of Sedgecombe, the village where nobody asks questions.

Purpose: Nell (a child, the only bright thing in the village, full of questions) and Barnaby Cole the reeve (content, kind, blank).
Quest rule: nothing on them points at the well, the tunnels or what floats there.
Dependencies: sculpt.py, forge.py, npc_gear.py (body frame, skirt), npc_road.py (head frame, belt), npc_vessina.py (cape).
Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import numpy as np

import sculpt as S
from npc_brewham import _box
from npc_gear import _hug, _on, _skirt
from npc_road import _belt
from npc_vessina import _cape, _hem

WORKSHOP = S

SUN, SUN_DARK, SKY = "Cloth#E8B83E~s1.4", "Cloth#B07E22~s1.4", "Cloth#5E8FA8~s1.4"
OAT, OAT_DARK = "Cloth#B8AC94~s1.8", "Cloth#867B66~s1.8"


def nell():
    """The bib of a pinafore with crossed straps, and a scarf far too long for a child."""
    top = 0.34

    def bib(u, v):
        x = (v - 0.5) * 2
        return x * (0.56 + 0.1 * u), -0.545 - 0.02 * (1 - x ** 2), top - 1.18 * u
    patch = lambda u, v: (np.abs(v - 0.3) < 0.13) & (np.abs(u - 0.36) < 0.12)
    edge = lambda u, v: (np.abs(v - 0.5) > 0.46) | (u < 0.04)
    front = S.skin("Bib", "Cloth", bib, (0, 1), np.linspace(0, 1, 5), 0.035, lambda u, v: 0.01 * (edge(u, v) | patch(u, v)), [SUN, SUN_DARK, SKY], lambda u, v: np.where(edge(u, v), 1, np.where(patch(u, v), 2, 0)), fine=(200, 200))
    straps = [S.bar(f"Strap{x}", "Cloth", [(x * 0.46, -0.585, 0.2), (x * 0.5, -0.58, 0.66), (x * 0.54, -0.5, 0.83), (x * 0.5, 0.2, 0.86), (x * 0.3, 0.55, 0.6), (-x * 0.5, 0.56, -0.7)], [(0.085, 0.018)] * 6, side=(1, 0, 0), fine_family=SUN, smooth=1) for x in (-1, 1)]
    buttons = [S.stud((x * 0.48, -0.6, 0.24), 0.05, "Bone#6A4A34~r1", 0) for x in (-1, 1)]
    wrap = S.loop("Scarf", "Cloth", lambda u: ((0.72 + 0.03 * np.sin(4 * np.pi * u)) * np.sin(2 * np.pi * u), 0.02 - 0.62 * np.cos(2 * np.pi * u), 0.86 - 0.09 * np.cos(2 * np.pi * u)), (0.17, 0.13), 16, 6, side=(0, 0, 1), square=2.4, relief=lambda u, v: 0.014 * np.sin(2 * np.pi * (3 * v + 5 * u)), families=[SKY, "Cloth#E6DCC4~s1.4"], region=lambda u, v: (np.sin(2 * np.pi * 9 * u) > 0.55).astype(int))
    tail = S.skin("ScarfTail", "Cloth", lambda u, v: (-0.4 + (v - 0.5) * 0.36 - 0.06 * u, 0.6 + 0.2 * np.sin(np.pi * 0.5 * u) + 0.03 * np.cos(9 * u), 0.84 - 2.0 * u), np.linspace(0, 1, 5), np.linspace(0, 1, 3), 0.045, lambda u, v: 0.01 * np.sin(2 * np.pi * v * 4), [SKY, "Cloth#E6DCC4~s1.4"], lambda u, v: (np.sin(2 * np.pi * 5 * u) > 0.55).astype(int), fine=(240, 60))
    return _on("UpperTorso", [front, straps, buttons, wrap, tail])


def nell_skirt():
    """A pinafore skirt to the shins. In the big pocket: a paper boat, because somebody once said there is a sea."""
    hem = lambda u: (u > 0.84) & (u < 0.875) | (u > 0.955)
    pocket = lambda u, v: np.maximum(np.abs(v - 0.545) / 0.062, np.abs(u - 0.36) / 0.19)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.42, 1.22), 1.95, 9, [SUN, SUN_DARK, SKY], lambda u, v: np.where(pocket(u, v) < 0.9, 2, np.where(hem(u) | (pocket(u, v) < 1), 1, 0)), lambda u, v: 0.008 * hem(u) + 0.014 * (pocket(u, v) < 1), train=0.0)
    band = S.loop("Band", "Cloth", lambda u: (*_hug(u, 1.065, 0.6, 0.6), 0.14 + 0 * u), (0.11, 0.03), 24, 4, side=(0, 0, 1), square=6, families=[SUN_DARK])
    paper = "Bone#F3ECDA~r1.3~h0.1"
    at = np.array([0.42, -0.85, -0.18])
    hull = [S.skin(f"Hull{s}", "Bone", lambda u, v, s=s: (at[0] + (v - 0.5) * 2 * (0.2 + 0.12 * u), at[1] + s * 0.07 * np.sin(np.pi * v) * u + 0.012 * s, at[2] + 0.17 * u - 0.07 + 0.05 * np.abs(v - 0.5) * 2 * u), (0, 1), (0, 0.5, 1), 0.02, None, [paper], fine=(30, 60)) for s in (-1, 1)]
    sail = S.bar("Sail", "Bone", [(at[0], at[1], at[2] + 0.05), (at[0], at[1], at[2] + 0.34)], [(0.17, 0.014), (0.008, 0.008)], side=(1, 0, 0), segs=4, square=3, fine_family=paper)
    bow = [S.bar(f"Bow{x}", "Cloth", [(0, 0.7, 0.14), (x * 0.24, 0.76, 0.25), (x * 0.38, 0.75, 0.05), (x * 0.04, 0.71, 0.1)], [(0.05, 0.02), (0.1, 0.022), (0.09, 0.022), (0.04, 0.02)], side=(0, 0.2, 1), fine_family=SUN, smooth=1) for x in (-1, 1)]
    ends = [S.bar(f"BowEnd{x}", "Cloth", [(x * 0.03, 0.72, 0.12), (x * 0.14, 0.82, -0.25), (x * 0.2, 0.93, -0.62)], [(0.05, 0.016), (0.075, 0.016), (0.09, 0.012)], side=(1, 0, 0), fine_family=SUN, smooth=1) for x in (-1, 1)]
    return _on("LowerTorso", [skirt, band, hull, sail, bow, ends])


def reeve():
    """A smock-coloured cape, and the reeve's chain. The plate where the village seal should be was never filled in."""
    cape = _cape("Cape", [OAT, OAT_DARK], 0.09, 0.82, 1.2, -0.1, -0.5, deep=0.6, ranks=21, folds=5, paint=lambda u, v: _hem(u, v, 0.045).astype(int), relief=lambda u, v: 0.01 * _hem(u, v, 0.045) + 0.006 * (np.abs((v * 60) % 1 - 0.5) < 0.2) * (u > 0.25) * (u < 0.5))
    pewter = "Bone#B9B5AB~r0.6~s0.8~h0.2"
    at = lambda t: (-0.62 + 1.24 * t, -0.66 - 0.1 * np.sin(np.pi * t), 0.76 - 0.62 * np.sin(np.pi * t) ** 0.8)
    chain = S.bar("Chain", "Iron", [(-0.64, -0.2, 0.92)] + [at(t) for t in np.linspace(0, 1, 7)] + [(0.64, -0.2, 0.92)], [(0.04, 0.025)] * 9, segs=4, square=3, fine_family="Bone#8F8B82~r0.8~h0.3")
    links = [S.stud(np.array(at(t)) + (0, -0.03, 0), 0.055, pewter, 0) for t in np.linspace(0.06, 0.94, 11)]
    plate = S.turned("Plate", "Iron", [(0, 0.02), (0.2, 0.03), (0.22, -0.02)], 10, squash=1.0, at=(0, -0.8, 0.0), rot=(90, 0, 0), fine_family=pewter, fine_profile=[(0, 0.0), (0.155, 0.0), (0.165, 0.03), (0.2, 0.035), (0.22, 0.0), (0.22, -0.02)])
    return _on("UpperTorso", [cape, chain, links, plate])


def reeve_belt():
    """A basket of loaves, every one exactly like the next, and a gate key rusted shut in its own ring."""
    x, y = 0.66, -1.0
    basket = S.turned("Basket", "Bone", [(0.36, 0.1), (0.4, 0.12), (0.4, 0.06), (0.3, -0.26), (0, -0.27)], 12, squash=0.8, at=(x, y, -0.42), fine_family="Bone#A8845A~s3~r1.4", fine_profile=[(0.34, 0.06), (0.36, 0.12), (0.4, 0.12), (0.41, 0.07)] + [(0.39 - 0.02 * k + (0.012 if k % 2 else -0.004), 0.05 - 0.062 * k) for k in range(5)] + [(0.29, -0.26), (0, -0.27)])
    cloth_ = S.turned("Lining", "Cloth", [(0, 0.05), (0.35, 0.09)], 10, squash=0.8, at=(x, y, -0.42), fine_family="Cloth#E2D8C2~s1.6")
    loaves = [S.turned(f"Loaf{i}", "Bone", [(0, 0.14), (0.1, 0.12), (0.17, 0.03), (0.16, -0.04)], 8, at=(x + dx, y + dy, -0.27), fine_family="Bone#B97F45~r1.5~h0.4") for i, (dx, dy) in enumerate(((-0.17, -0.1), (0.17, -0.1), (0, 0.12)))]
    handle = S.bar("Handle", "Bone", [(x - 0.37, y, -0.34), (x - 0.24, y + 0.2, 0.02), (x - 0.06, y + 0.4, 0.14), (x + 0.24, y + 0.2, 0.02), (x + 0.37, y, -0.34)], [(0.035, 0.03)] * 5, segs=5, square=2, fine_family="Bone#8A6A46~s3~r1.4", smooth=1)
    rust = "Iron#8A5638~r1.6~w0.1~h0.6"
    ring = S.loop("KeyRing", "Iron", lambda u: (-0.56 + 0.13 * np.sin(2 * np.pi * u), -0.68 + 0 * u, -0.02 + 0.13 * np.cos(2 * np.pi * u)), (0.03, 0.03), 9, 4, side=(0, 1, 0), families=[rust])
    stem = S.bar("KeyStem", "Iron", [(-0.56, -0.7, -0.12), (-0.56, -0.74, -0.62)], [(0.036, 0.036)] * 2, segs=5, square=2, fine_family=rust)
    bits = [_box(f"KeyBit{i}", "Iron", rust, (-0.48, -0.735, z), (0.07, 0.022, 0.035)) for i, z in enumerate((-0.48, -0.59))]
    return _on("LowerTorso", [_belt("Belt", 0.08, "Leather#6E5A46~s3~h0.6", "Leather#4A3C2E~s4~h0.5"), basket, cloth_, loaves, handle, ring, stem, bits])


def reeve_hat():
    """A straw hat that has never been rained on."""
    at = (0, 0.2, 0.36, 0.48, 0.55, 0.8, 1)

    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, at, (0.01, 0.42, 0.6, 0.7, 0.76, 1.06, 1.3))
        z = np.interp(u, at, (0.99, 0.97, 0.84, 0.46, 0.4, 0.37, 0.3))
        return r * np.sin(a), r * np.cos(a), z + 0.03 * np.sin(3 * a) * np.clip((u - 0.55) / 0.45, 0, 1)
    ribbon = lambda u: (u > 0.4) & (u < 0.52)
    weave = lambda u, v: 0.008 * np.sin(2 * np.pi * u * 26) + 0.004 * np.sin(2 * np.pi * v * 70)
    hat = S.skin("Hat", "Cloth", surf, at, np.linspace(0, 1, 17), 0.04, lambda u, v: np.where(ribbon(u), 0.014, weave(u, v)), ["Bone#D3B679~s3~r1.4", OAT_DARK], lambda u, v: ribbon(u).astype(int), fine=(260, 420))
    return _on("Head", [hat])


ITEMS = {"NpcNell": nell, "NpcNellSkirt": nell_skirt, "NpcReeve": reeve, "NpcReeveBelt": reeve_belt, "NpcReeveHat": reeve_hat}
UNIT_OF = {"NpcNell": "UpperTorso", "NpcNellSkirt": "LowerTorso", "NpcReeve": "UpperTorso", "NpcReeveBelt": "LowerTorso", "NpcReeveHat": "Head"}
MAP_SIZE = {name: 256 if name == "NpcReeveHat" else 512 for name in ITEMS}
S.CAGE_OF.update({"NpcNell": 0.05, "NpcNellSkirt": 0.12, "NpcReeve": 0.05, "NpcReeveBelt": 0.12, "NpcReeveHat": 0.05})
