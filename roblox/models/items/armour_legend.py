"""Legends: thirteen lore armours that nobody can craft, each from one entry of the Elysium sourcebook.

Purpose: awe. Every set tells who wore it (SOURCES names the book's entry); none can be made at a bench, so none has a recipe.
Dependencies: plate.py, armour_regalia.py, armour_cuts.py, armour_hunt.py, armour_smith.py.
Public API: SOURCES, ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as Q
import armour_hunt as H
import armour_irons as I
import armour_noble as N
import armour_regalia as G
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_cuts import hemmed, plate, shade, stone, stroke
from armour_hunt import cloth, dyed, hair, leather
from armour_regalia import edged, horn, look, runes, shingle
from armour_smith import FULL, GEM, GEM_DIM, border, heading, near
from plate import Tone, disc, groove, limb, noise, panel, ribbon, ridge, rivets, roll, shard, smooth, whorl

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
metal = lambda h, like=A.ST, **kw: replace(dyed(h, like), **kw)
rad = math.radians


def round_head(t, r, z, out=1.028):
    """The point at angle t and radius r round the head."""
    return (math.sin(rad(t)) * r, -math.cos(rad(t)) * r * out, z)


# ===================================================================================== Gilgamesh, King of Uruk
UR_GOLD, UR_LAPIS, UR_IVORY = metal("#B98A34", N.GO), metal("#1D3F86", A.ST, metal=0.0, rough=0.28, light="#5F8BD0"), cloth("#CDBE9C")
URUK = look(UR_LAPIS, UR_GOLD, UR_GOLD, cloth("#7E2F2A"), leather("#5C3A26"), "shell", lambda c: 0.0 * c.x, 8)


def rosette(name, at, out, r, petals=12):
    """The daisy of the river kings: petals round a boss."""
    return disc(name, at, out, r, [(1, -0.02), (0.96, 0.02), (0.55, 0.04), (0.34, 0.035), (0.28, 0.07), (0, 0.085)], UR_GOLD, petals, relief=lambda c: (0.024 * np.abs(np.sin(c.u * math.pi * petals)) ** 0.7 - 0.012) * smooth(0.66, 0.60, c.v), layers=lambda c, h: [(smooth(0.60, 0.64, c.v) * smooth(0.86, 0.80, c.v), UR_LAPIS)])


def uruk_helm():
    """The tiered horned cap of kings, above a golden face with waves of beaten hair."""
    parts = [limb("Skull", [(0.10, 0.70, 0.72), (0.46, 0.69, 0.71), (0.78, 0.60, 0.62), (0.98, 0.42, 0.44), (1.02, 0.004, 0.004)], FULL, 2.4, us=17, vs=6, tone=UR_GOLD, rims="b", thick=0.045, relief=lambda c: 0.030 * np.abs(np.cos(c.u * math.pi * 20)) * smooth(0.96, 0.75, c.v)),
             limb("Curls", [(-0.60, 0.83, 0.87), (-0.25, 0.76, 0.79), (0.14, 0.70, 0.72)], (62, 298), 2.6, us=13, vs=4, tone=metal("#2A211C", A.SOOT), rims="blr", back=True, thick=0.05,
                  relief=lambda c: 0.045 * np.clip(1 - np.hypot(((c.x / 0.15 + 0.5 * np.floor(c.y / 0.13)) % 1 - 0.5) * 2, ((c.y / 0.13) % 1 - 0.5) * 2) ** 2, 0, 1), layers=lambda c, h: [(0.7 * smooth(0.030, 0.045, h), UR_GOLD)])]
    for i, (z, r) in enumerate(((0.30, 0.72), (0.52, 0.71), (0.73, 0.65))):
        for s in (-1, 1):
            parts.append(horn(f"Horn{i}{s}", [round_head(s * 181, r + 0.03, z - 0.05), round_head(s * 140, r + 0.04, z - 0.05), round_head(s * 100, r + 0.055, z - 0.05), round_head(s * 52, r + 0.06, z - 0.02), round_head(s * 20, r + 0.05, z + 0.05), round_head(s * 8, r + 0.02, z + 0.17)], 0.062, UR_GOLD, 11))
    parts += [G.ring("Band", UR_LAPIS, 0.175, 0.07), rosette("Star", (0, -0.80, 0.20), (0, -1, 0.05), 0.15, 8)] + [rosette(f"Small{t}", round_head(t, 0.755, 0.18), (math.sin(rad(t)), -math.cos(rad(t)), 0), 0.085, 8) for t in (-44, 44, -88, 88)]
    wave = lambda a, z: smooth(0.014, 0.006, np.abs(((z + 0.60 - 0.035 * np.cos(a * 34)) % 0.085) - 0.042)) * (z < -0.33 - 0.10 * smooth(0.16, 0.0, a) + 0.42 * smooth(0.36, 0.58, a)) * (np.abs(z + 0.455) > 0.05 - a * 0.4)
    return parts + G.face(UR_GOLD, ink=lambda a, z: wave(a, z) + smooth(0.012, 0.005, np.maximum(np.abs(z + 0.43), a - 0.09)), rim=UR_GOLD)


def uruk_torso():
    """Lapis scales under a fringed royal shawl, the great rosette at the breast."""
    def scales(c):
        c.s = shingle(c, 0.20, 0.085, 0.9)
        return 0.045 * c.s
    parts = G.robe(URUK, G.folds(16, 0.03), UR_IVORY, collar=False, top=shade(UR_LAPIS, 0.6))
    parts.append(G.shell(UR_LAPIS, lambda c: scales(c) + border(c, 0.05, 0.03, 0.014, "bt")[0], lambda c, h: [(smooth(0.93, 0.99, c.s), UR_GOLD), (G.rim_of(c, 0.05, sides="bt"), UR_GOLD)]))
    # the shawl runs from the left shoulder to the right hip, before and behind, where the cape hides its end
    red = URUK.cloth
    for i, (y, s) in enumerate(((-0.70, 1), (0.69, -1))):
        path = ([(0.80, y * 0.80, 0.80), (0.44, y * 1.02, 0.50)] if s > 0 else [(0.24, y * 1.00, 0.34)]) + [(-0.06, y * 1.04, 0.08), (-0.54, y * 1.02, -0.36), (-0.98, y * 0.86, -0.74)]
        parts.append(ribbon(f"Shawl{i}", path[::s], 0.46, red, across=(0.66, 0, -0.75), us=9, vs=4, bow=0.05, thick=0.045, rims="bt", back=True, relief=lambda c: 0.030 * np.abs(np.sin(c.y * 17 + 0.4 * np.sin(c.x * 3))) + border(c, 0.045, 0.02, 0.012, "bt")[0], layers=lambda c, h: [(G.rim_of(c, 0.045, sides="bt"), UR_GOLD)]))
    parts += [rosette("GreatStar", (0.10, -0.76, 0.20), (0, -1, 0.04), 0.27, 16)] + stone(URUK, (0.10, -0.83, 0.20), (0, -1, 0), 0.075) + [rosette("Clasp", (0.72, -0.66, 0.66), (0.2, -1, 0.3), 0.13, 8)]
    parts += G.belt(UR_GOLD, UR_GOLD, relief=lambda c: border(c, 0.024, 0.014, 0.010)[0], layers=lambda c, h: [(((c.x % 0.26) < 0.13) * smooth(0.030, 0.036, c.e), UR_LAPIS)], clasp=False)
    return parts + [G.fringe("Fringe", UR_IVORY, [(-1.02, 1.05, 0.70), (-0.68, 1.02, 0.63)], us=41)]


def uruk_pauldron():
    red = URUK.cloth
    return [G.arm(UR_IVORY, G.folds(12, 0.03)), G.fringe("Fringe", UR_IVORY, [(-0.34, 0.76, 0.74), (0.02, 0.73, 0.71)], (-30, 210), 3.6, 29, 0.09),
            G.dome(red, lambda c: 0.030 * np.abs(np.sin(c.v * 14)) + border(c, 0.05, 0.022, 0.012, "b")[0], lambda c, h: [(smooth(0.055, 0.048, c.eb), UR_GOLD)], [(0.0, 0.735, 0.715), (0.42, 0.72, 0.70), (0.66, 0.58, 0.58), (0.81, 0.29, 0.29), (0.845, 0.004, 0.004)]),
            rosette("Rosette", (0.755, 0, 0.32), (1, 0, 0.12), 0.21, 12)] + stone(URUK, (0.835, 0, 0.33), (1, 0, 0.12), 0.055)


def uruk_bracer():
    wedge = lambda c: G.cuneiform(c, 0.15) * smooth(0.06, 0.08, c.e)
    return G.low_sleeve(UR_IVORY, G.folds(12, 0.02)) + [G.vambrace(UR_GOLD, lambda c: border(c, 0.05, 0.022, 0.014)[0] - 0.018 * wedge(c), lambda c, h: [(wedge(c), A.BLACK), (smooth(0.052, 0.046, c.e) * smooth(0.012, 0.018, c.e), UR_LAPIS)]), rosette("Wrist", (0.655, 0, -0.30), (1, 0, 0), 0.13, 10)]


def uruk_greave():
    return G.greave(UR_GOLD, lambda c: border(c, 0.05, 0.022, 0.014, "bt")[0] + 0.022 * shingle(c, 0.20, 0.10) * smooth(0.06, 0.10, c.e), lambda c, h: [(smooth(0.055, 0.048, np.minimum(c.eb, c.et)), UR_LAPIS)], UR_IVORY) + [G.knee_guard(UR_LAPIS, "ziggurat", 0.34, 0.94, 31, layers=lambda c, h: [(smooth(0.036, 0.028, c.e), UR_GOLD)])]


# ===================================================================================== Thane, the revenant
TH_IRON, TH_RUST, TH_BROWN = metal("#6C6A67", I.IR, rough=0.58, light="#A8A49E", dark="#34302E"), metal("#8A5836", I.IR, metal=0.1, rough=0.9, light="#C08A58", dark="#4A2C1C"), cloth("#3A342C")
TH_LINK = metal("#5E4A3E", I.IR, metal=0.6, rough=0.75, light="#A8764E", dark="#241812")


def eaten(c):
    """Old iron: a few pits."""
    c.rot = 0.6 * smooth(1.12, 1.32, noise(c.x, c.y, 5.5, 11) + 0.6 * noise(c.x, c.y, 13.0, 12))
    return -0.016 * c.rot + 0.010 * noise(c.x, c.y, 6, 3)


def runs(across, below, reach, seed=5):
    """Rust that ran down from an edge or a chain in the wet: `below` = studs under it, `reach` = the longest run."""
    flat = np.zeros_like(across)
    long = reach * (0.30 + 0.70 * smooth(0.30, 0.75, noise(across, flat, 5.0, seed)))
    thin = 0.55 + 0.45 * smooth(0.25, 0.65, noise(across, flat, 17.0, seed + 1))
    return smooth(-0.01, 0.02, below) * smooth(long, 0.45 * long, below) * thin


def rusted(c, h):
    return [(0.85 * np.maximum(runs(c.x, c.et, c.height * 0.70), 0.55 * smooth(0.05, 0.0, c.eb)), TH_RUST)]


CHAINS = {"A": [(-0.62, -0.66, 0.74), (-0.56, -0.80, 0.52), (-0.20, -0.81, 0.20), (0.24, -0.81, 0.02), (0.66, -0.80, -0.10), (0.74, -0.80, -0.56)],
          "B": [(0.62, -0.66, 0.74), (0.60, -0.80, 0.50), (0.56, -0.80, 0.16)],
          "C": [(0.60, 0.66, 0.74), (0.56, 0.80, 0.50), (0.14, 0.82, 0.10), (-0.40, 0.81, -0.14), (-0.56, 0.80, -0.58)]}


def chained(c, h):
    """Under every chain the plate is stained; the rest of it is still good iron."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    out = np.zeros_like(x)
    for path in CHAINS.values():
        run = np.array(sorted((p[0], p[2]) for p in path[1:]))
        line = np.interp(x, run[:, 0], run[:, 1])
        near_it = smooth(run[0, 0] - 0.14, run[0, 0] - 0.04, x) * smooth(run[-1, 0] + 0.14, run[-1, 0] + 0.04, x)
        out = np.maximum(out, runs(x, line - z + 0.05, 0.75, 7) * near_it * (y * path[1][1] > 0))
    return [(0.90 * out, TH_RUST)]


THANE = look(TH_IRON, TH_IRON, metal("#77706A", I.IR), TH_BROWN, leather("#3C2C22"), "shield", lambda c: eaten(c) + border(c, 0.036, 0.018, 0.012)[0], 6, layers=rusted)


def links(name, path, count, tone=None, r=0.075, broken=False):
    """A chain, link by link, along a path; a broken one ends in a link torn open."""
    pts = np.array(path, float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    out = []
    for i in range(count):
        at = [float(np.interp((i + 0.5) / count * t[-1], t, pts[:, k])) for k in range(3)]
        ahead = [float(np.interp(min((i + 0.6) / count, 1) * t[-1], t, pts[:, k])) for k in range(3)]
        d = np.array(ahead) - np.array(at)
        d /= np.linalg.norm(d) + 1e-9
        w = np.cross(d, (0.13, 0.9, 0.2))
        w /= np.linalg.norm(w)
        u = np.cross(d, w)
        side = w if i % 2 else u
        ring = [np.array(at) + d * math.cos(a) * r * 1.35 + side * math.sin(a) * r * 0.8 for a in (np.linspace(0.5, 0.5 + 1.45 * math.pi, 9) if broken and i == count - 1 else np.linspace(0, 2 * math.pi, 9))]
        out.append(roll(f"{name}{i}", ring, r * 0.30, tone or TH_IRON, us=9, sides=5, closed=not (broken and i == count - 1)))
    return out


def thane_helm():
    """A knight's great helm, split once and riveted shut again, the visor a plain slot."""
    crack = lambda c: smooth(0.022, 0.006, np.abs(c.P[..., 0] - 0.20 - 0.09 * np.sin(c.P[..., 2] * 11) - 0.05 * np.sin(c.P[..., 2] * 27))) * (c.P[..., 1] < 0)
    relief = lambda c: eaten(c) - 0.035 * crack(c)
    layers = lambda c, h: rusted(c, h) + [(crack(c), A.BLACK)]
    parts = G.skull(TH_IRON, relief, [(0.06, 0.71, 0.74), (0.40, 0.72, 0.75), (0.66, 0.62, 0.65), (0.80, 0.42, 0.45), (0.83, 0.004, 0.004)], -0.60, 60, layers)
    parts += [limb(f"Staple{i}", [(z, 0.735, 0.765), (z + 0.055, 0.735, 0.765)], (2, 32), 2.6, us=4, vs=2, tone=THANE.rim, rims="btlr", thick=0.035, relief=lambda c: rivets(np.abs(c.x) - c.width / 2 + 0.05, c.y - c.height / 2, [(0, 0)], 0.02, 0.014)) for i, z in enumerate((0.26, 0.42, 0.56))]
    slot = ((0.05, -0.040, 0.020), (0.28, -0.046, 0.020), (0.50, -0.036, 0.018))
    holes = lambda a, z: smooth(0.012, 0.004, Q.dots(a, z, [(x, h, 0.012) for x in (0.18, 0.28, 0.38) for h in (-0.24, -0.33, -0.42)]))
    return parts + G.face(TH_IRON, slot, lambda a, z, c: eaten(c), holes, rim=TH_RUST) + [G.ring("Brow", THANE.rim, 0.16, 0.05, 0.725)]


def thane_torso():
    """An honourable knight's plate that lay in chains for ages. The links hang broken."""
    parts = G.robe(THANE, G.folds(10, 0.04))
    parts.append(G.shell(TH_IRON, lambda c: eaten(c) + border(c, 0.045, 0.026, 0.014, "bt")[0] + 0.03 * smooth(0.05, 0.0, np.abs(c.P[..., 0])), chained, keel=0.08))
    # the scar in the back where the blade went in, stapled over
    parts.append(plate(THANE, "Mend", [(-0.30, 1.0, 0.675), (0.06, 1.0, 0.70), (0.42, 1.0, 0.70)], 180, 17, "shield", n=5, belly=0.02))
    parts += [disc("Stud%d" % i, (x, 0.755, z), (0, 1, 0), 0.04, [(1, 0), (0, 0.03)], THANE.rim, 6) for i, (x, z) in enumerate(((-0.20, 0.30), (0.20, 0.30), (-0.17, -0.10), (0.17, -0.10)))]
    parts += [disc("Eyelet", (-0.50, -0.70, 0.60), (0, -1, 0), 0.12, [(1, -0.03), (0.95, 0.04), (0.6, 0.04), (0.5, 0.0), (0, 0)], THANE.rim, 10)]
    for key, path in CHAINS.items():
        long = sum(math.dist(a, b) for a, b in zip(path, path[1:]))
        parts += links("Chain" + key, path, round(long / 0.19), TH_LINK, 0.115, True)
    parts += G.belt(THANE.leather, THANE.rim) + book((0.70, -0.72, -0.78), -8)
    return parts


def book(at, turn, cover=leather("#5A2E24"), leaf=cloth("#C9BC9A")):
    """A borrowed book, strapped to the belt."""
    parts = [limb("Cover", [(-0.22, 0.17, 0.075), (0.22, 0.17, 0.075)], FULL, 9, us=[-180, -114, -66, 0, 66, 114, 180], vs=2, tone=cover, rims="", relief=lambda c: 0.0 * c.x),
             limb("Leaves", [(-0.232, 0.150, 0.055), (0.232, 0.150, 0.055)], FULL, 9, us=[-180, -110, -70, 0, 70, 110, 180], vs=2, tone=leaf, rims="bt", thick=0.03, relief=lambda c: 0.006 * np.sin(c.x * 160)),
             limb("BookStrap", [(-0.02, 0.182, 0.088), (0.05, 0.182, 0.088)], FULL, 9, us=[-180, -114, -66, 0, 66, 114, 180], vs=2, tone=A.HIDE, rims="bt", thick=0.02)]
    return S.small(parts, at, turn)


def thane_pauldron():
    return [G.arm(TH_BROWN, G.folds(10, 0.04)), G.dome(TH_IRON, edged(eaten), rusted)] + G.lames(TH_IRON, ((-0.16, 0.725, 0.30), (0.06, 0.735, 0.30)), edged(eaten), rusted)


def thane_bracer():
    return G.low_sleeve(TH_BROWN, G.folds(10, 0.03)) + [G.vambrace(TH_IRON, edged(eaten), rusted)]


def thane_greave():
    """No plate over the knee, only the strap that held one."""
    strap = limb("KneeStrap", [(0.52, 0.60, 0.62), (0.66, 0.60, 0.62)], FULL, 5.5, us=A.BOX, vs=2, tone=THANE.leather, rims="bt", thick=0.03)
    return G.greave(TH_IRON, edged(eaten, sides="bt"), rusted, TH_BROWN) + [strap]


# ===================================================================================== the Mourner of Ash
AS_GREY, AS_COAL, AS_PALE = cloth("#5E5B58"), Tone("#26231F", "#5A5048", "#0A0908", rough=0.86, metal=0.0, streak=0.05, mottle=0.18, shine=0.05, edge=0.7), cloth("#A6A19A")


def bark(c):
    """Burnt wood: long plates split by deep cracks, ash lying in them."""
    x = c.x + 0.05 * noise(c.x, c.y, 2.0, 4)
    k = np.abs(((x / 0.15 + 0.35 * np.sin(np.floor(c.y / 0.42) * 2.3)) % 1) - 0.5) * 2
    across = np.abs(((c.y / 0.42 + 0.30 * np.sin(np.floor(x / 0.15) * 1.9)) % 1) - 0.5) * 2
    c.gap = np.maximum(smooth(0.80, 0.97, k), smooth(0.90, 0.985, across))
    return 0.045 * (1 - k ** 3) * (1 - 0.6 * smooth(0.8, 1, across)) + 0.012 * noise(c.x, c.y, 7, 6)


ASHY = lambda c, h: [(0.6 * c.gap, AS_PALE)]
MOURNER = look(AS_COAL, AS_COAL, AS_PALE, AS_GREY, leather("#38332E"), "chip", bark, 6, layers=ASHY)


def jungle(name, at, tip, width, out, tone=AS_COAL):
    """A great leaf of the lost jungle, burnt through."""
    vein = lambda c: 0.016 * np.abs(np.sin((c.v * 9 + np.abs(c.u - 0.5) * 5) * math.pi)) - 0.02 * smooth(0.03, 0.0, np.abs(c.u - 0.5))
    return shard(name, at, tip, width, tone, out, thick=0.045, belly=0.42, us=5, vs=(0, 0.25, 0.5, 0.75, 1), curl=0.08, rims="btlr", back=True, relief=vein, layers=lambda c, h: [(0.8 * smooth(0.05, 0.0, c.e) + 0.35 * smooth(0.8, 1.0, c.v), AS_PALE)])


def ash_helm():
    """No features, only two lines where the ash runs from the eyes; a wreath of burnt leaves."""
    eyes = ((0.13, -0.035, 0.020), (0.28, -0.045, 0.030), (0.43, -0.035, 0.020))
    tears = lambda a, z: smooth(0.050, 0.020, np.abs(a - 0.28 - 0.012 * np.sin(z * 22))) * smooth(-0.02, -0.10, z) * (0.75 + 0.25 * np.sin(z * 60))
    plain = Tone("#8D8780", "#C8C2B8", "#3A3632", rough=0.92, metal=0.0, streak=0.02, mottle=0.22, shine=0, edge=0.4)
    parts = [G.hood_cap(shade(AS_GREY, 0.75)), G.veil(shade(AS_GREY, 0.75), AS_COAL, -0.62, 58, 0.84, 9)]
    parts += G.face(plain, eyes, lambda a, z, c: 0.02 * noise(c.x, c.y, 2, 3), tears, AS_COAL, nose=0.012, lip=0.006, lit=None)
    for i, t in enumerate((-165, -128, -92, -58, -26, 26, 58, 92, 128, 165)):
        parts.append(jungle(f"Leaf{i}", round_head(t, 0.70, 0.14), round_head(t * 1.08, 0.90 - 0.05 * (i % 2), 0.50 + 0.10 * (i % 2)), 0.30, (math.sin(rad(t)), -math.cos(rad(t)), 0.3)))
    # a crown of dead branches, each with one broken fork
    for i, (t, top) in enumerate(((-150, 1.10), (-112, 1.30), (-74, 1.16), (-38, 1.34), (-8, 1.14), (24, 1.40), (60, 1.18), (98, 1.32), (136, 1.12), (174, 1.26))):
        a, b = round_head(t, 0.70, 0.22), round_head(t + 5, 0.80, 0.22 + (top - 0.22) * 0.45)
        parts.append(horn(f"Bough{i}", [a, b, round_head(t - 6, 0.78, 0.22 + (top - 0.22) * 0.75), round_head(t + 3, 0.86, top)], 0.062, AS_COAL, 8, 6, relief=lambda c: 0.012 * np.sin(c.y * 36 + 3 * np.sin(c.u * 2 * math.pi))))
        parts.append(horn(f"Fork{i}", [b, round_head(t + 13, 0.88, 0.30 + (top - 0.22) * 0.62), round_head(t + 17, 0.94, 0.26 + (top - 0.22) * 0.86)], 0.036, AS_COAL, 5, 5))
    return parts


def ash_torso():
    parts = G.robe(MOURNER, G.folds(12, 0.05), shade(AS_GREY, 0.8))
    parts.append(G.shell(AS_COAL, bark, ASHY, low=lambda th: -0.10 * np.abs(np.sin(np.radians(th) * 3.5)), rows=[(-0.34, 0.99, 0.605), (-0.05, 1.02, 0.645), (0.36, 1.03, 0.655), (0.70, 1.0, 0.61), (0.83, 0.80, 0.50)]))
    for i, (x, z, tx, tz, w) in enumerate(((-0.52, 0.62, -0.20, 0.06, 0.40), (0.52, 0.62, 0.20, 0.06, 0.40), (-0.12, 0.70, 0.02, -0.04, 0.42), (-0.80, 0.56, -0.62, -0.02, 0.36), (0.80, 0.56, 0.62, -0.02, 0.36))):
        parts.append(jungle(f"Breast{i}", (x, -0.70 - 0.02 * i, z), (tx, -0.75 - 0.02 * i, tz), w, (0, -1, 0.1)))
        parts.append(jungle(f"Back{i}", (x, 0.68 + 0.02 * i, z), (tx, 0.73 + 0.02 * i, tz), w, (0, 1, 0.1)))
    # a living green leaf: the one thing the fire missed
    parts.append(shard("Green", (0.02, -0.86, 0.34), (0.10, -0.90, 0.06), 0.15, Tone("#4E7A3A", "#8FBF6A", "#1E3216", rough=0.6, metal=0.0, streak=0, mottle=0.1, edge=0.3), (0, -1, 0.1), thick=0.025, us=3, rims="btlr", back=True))
    return parts + G.belt(AS_COAL, AS_PALE, relief=lambda c: 0.020 * np.sin(c.u * 150 + c.v * 6), clasp=False)


def ash_pauldron():
    parts = [G.arm(shade(AS_GREY, 0.8), G.folds(10, 0.04)), G.fall(AS_GREY, AS_COAL, -0.44, 0.76, 9), G.dome(AS_COAL, bark, ASHY)]
    for i, (t, foot) in enumerate(((20, -0.10), (62, -0.22), (104, -0.22), (150, -0.10))):
        s, k = math.sin(rad(t)), -math.cos(rad(t))
        parts.append(jungle(f"Leaf{i}", (0.50 * s, 0.50 * k, 0.74), (0.86 * s, 0.84 * k, foot + 0.1), 0.42, (s, k, 0.4)))
    return parts


def ash_bracer():
    return [G.bell(AS_GREY, AS_COAL, 0.80, 9)] + G.low_sleeve(shade(AS_GREY, 0.7), G.folds(9, 0.03)) + [limb("BarkCuff", [(-0.50, 0.58, 0.58), (-0.36, 0.60, 0.60), (-0.18, 0.585, 0.585)], FULL, 5.5, us=A.BOX, vs=3, tone=AS_COAL, relief=bark, layers=ASHY, rims="bt", thick=0.04)]


def ash_greave():
    return G.wraps(shade(AS_GREY, 0.7)) + [plate(MOURNER, "Shin", [(-0.50, 0.59, 0.61), (0.10, 0.60, 0.63), (0.80, 0.585, 0.62)], 0, 34, "ray", n=4.5, us=7, belly=0.06)]


# ===================================================================================== Thanatos, the Appointed Hour
DE_BLACK, DE_BONE, DE_SILVER = cloth("#201E22"), Tone("#CFC8B6", "#F4EFE2", "#6A604E", rough=0.55, metal=0.0, streak=0.04, mottle=0.12, shine=0.1, edge=0.5), metal("#8D9096", A.ST)
LEDGER = look(DE_SILVER, DE_SILVER, DE_SILVER, DE_BLACK, leather("#1E1A1C"), "arch", edged(), 12)


def lines(c, step=0.075):
    """A ledger's ruled page: every line written to its end but one."""
    row = np.floor(c.y / step)
    word = (np.sin(c.x * 60 + row * 9) + np.sin(c.x * 23 + row * 4)) > -0.7
    full = np.where((row % 7) == 3, c.u < 0.45, c.u < 0.90)
    return smooth(0.30, 0.18, np.abs((c.y / step) % 1 - 0.5)) * word * full * (c.u > 0.10) * smooth(0.05, 0.07, np.minimum(c.eb, c.et))


def death_helm():
    """A calm bone face in a deep black veil; the ring of the hours stands behind it."""
    calm = ((0.12, -0.050, 0.006), (0.28, -0.072, 0.012), (0.46, -0.046, 0.006))
    lids = lambda a, z: smooth(0.011, 0.004, np.abs(np.hypot(a - 0.285, (z + 0.02) * 1.5) - 0.17)) * (z > -0.02)
    parts = [G.hood_cap(DE_BLACK), G.veil(DE_BLACK, DE_SILVER, -0.62, 54, 0.88, 11)] + G.face(DE_BONE, calm, None, lambda a, z: lids(a, z) + smooth(0.010, 0.004, np.maximum(np.abs(z + 0.455 - 0.04 * a * a * 20), a - 0.10)), rim=DE_SILVER, lip=0.006)
    # the hours: eleven marks on a ring that stands open where the twelfth should be
    spot = lambda h, r: (math.sin(rad(h * 30)) * r, 0.72, 0.36 + math.cos(rad(h * 30)) * r)
    parts.append(roll("HourRing", [spot(1.42 + 11.16 * k / 24, 0.80) for k in range(25)], 0.034, DE_SILVER, us=25, sides=6))
    for h in (*range(2, 13),):
        long = 0.30 if h % 3 == 0 else 0.17
        at = lambda r: (math.sin(rad(h * 30)) * r, 0.36 + math.cos(rad(h * 30)) * r)
        parts.append(Q.bar(f"Hour{h}", at(0.66 if h % 3 == 0 else 0.72), at(0.82 + long * 0.6), 0.055 if h % 3 == 0 else 0.036, DE_SILVER, 0.79))
    return parts + [G.ring("Fillet", DE_SILVER, 0.19, 0.035, 0.71)] + stone(LEDGER, (0, -0.79, 0.21), (0, -1, 0), 0.055)


def death_torso():
    """A funeral robe under one long page of silver writing. The scales hang level."""
    deep = shade(DE_BLACK, 0.75)
    parts = G.robe(LEDGER, G.folds(18, 0.045), DE_BLACK) + [G.mantle(deep, DE_SILVER, 0.26, 0.10, 17)]
    parts.append(panel("Page", (0, -0.70, 0), [(-1.20, 0.30, -0.10), (-0.60, 0.30, -0.02), (0.0, 0.29, 0.0), (0.40, 0.27, -0.02)], DE_BONE, us=7, bow=0.03, back=True, thick=0.035, relief=lambda c: border(c, 0.03, 0.014, 0.010)[0] - 0.006 * lines(c), layers=lambda c, h: [(lines(c), A.BLACK), (G.rim_of(c, 0.03), DE_SILVER)]))
    # the scales: a beam across the breast with two pans
    parts.append(roll("Beam", [(-0.50, -0.80, 0.50), (-0.25, -0.815, 0.55), (0, -0.82, 0.52), (0.25, -0.815, 0.55), (0.50, -0.80, 0.50)], 0.034, DE_SILVER, us=9, sides=6))
    for s in (-1, 1):
        parts += [roll(f"Cord{s}{k}", [(s * 0.50, -0.80, 0.49), (s * 0.50 + k * 0.13, -0.80, 0.17)], 0.010, DE_SILVER, us=2, sides=4) for k in (-1, 1)]
        parts.append(limb(f"Pan{s}", [(0.09, 0.003, 0.003), (0.11, 0.11, 0.09), (0.17, 0.165, 0.12), (0.172, 0.13, 0.09), (0.13, 0.004, 0.004)], FULL, 2, at=(s * 0.50, -0.80), us=13, vs=5, tone=DE_SILVER, rims=""))
    parts.append(disc("Pivot", (0, -0.83, 0.54), (0, -1, 0), 0.12, [(1, -0.04), (0.94, 0.035), (0.7, 0.04), (0, 0.03)], DE_SILVER, 12))
    parts += stone(LEDGER, (0, -0.86, 0.54), (0, -1, 0), 0.055)
    return parts + G.belt(LEDGER.leather, DE_SILVER, clasp=False) + book((-0.74, -0.70, -0.80), 10, leather("#1C181A"), DE_BONE)


def death_pauldron():
    deep = shade(DE_BLACK, 0.75)
    return [G.arm(DE_BLACK, G.folds(12, 0.04)), G.fall(DE_BLACK, DE_SILVER, -0.46, 0.77, 13), G.dome(deep, **hemmed(12, DE_SILVER, 0.04, 0.05), rows=[(0.02, 0.735, 0.72), (0.42, 0.71, 0.70), (0.66, 0.57, 0.57), (0.81, 0.28, 0.28), (0.845, 0.004, 0.004)])] + [Q.crescent("Sickle", DE_SILVER, 0.21, 100, 0.06, (0.775, 0, 0.30), (1, 0, 0.12))]


def death_bracer():
    return [G.bell(DE_BLACK, DE_SILVER, 0.84, 13)] + G.low_sleeve(shade(DE_BLACK, 0.75), G.folds(12, 0.03)) + [limb("Cuff", [(-0.50, 0.58, 0.58), (-0.42, 0.60, 0.60), (-0.32, 0.58, 0.58)], FULL, 5.5, us=A.BOX, vs=3, tone=DE_SILVER, rims="bt", thick=0.035)]


# ===================================================================================== Thalasys, the Drowning Light
SEA_SHELL, SEA_DEEP, SEA_CORAL, SEA_PEARL = metal("#1F5C6E", A.ST, rough=0.24, light="#7FD0CC", dark="#0A2230"), cloth("#173A4C"), Tone("#C96A5A", "#F2B09C", "#5A221E", rough=0.7, metal=0.0, streak=0, mottle=0.16, shine=0.05, edge=0.5), Tone("#D9D6D2", "#FFFFFF", "#8A8894", rough=0.18, metal=0.15, streak=0, mottle=0.05, shine=0.4, edge=0.3)


def scaled(c):
    c.s = shingle(c, 0.24, 0.10)
    return 0.050 * c.s


FISH = lambda c, h: [(0.8 * smooth(0.82, 0.96, c.s), SEA_PEARL), (0.7 * smooth(0.45, 0.15, c.s), SEA_DEEP)]
TIDE = look(SEA_SHELL, SEA_PEARL, SEA_PEARL, SEA_DEEP, leather("#23353C"), "shell", scaled, 14, layers=FISH)


def scallop(name, rows, centre, half, tone=SEA_PEARL, n=3.2, ribs=9, **kw):
    """A fan shell, ribbed from its hinge at the top to a wavy foot."""
    rays = lambda c: 0.034 * np.abs(np.cos((c.u - 0.5) * math.pi * ribs)) ** 0.8 * smooth(1.0, 0.75, c.v)
    a0 = centre - half
    return limb(name, rows, (a0, centre + half), n, us=2 * ribs + 1, vs=4, tone=tone, rims="blr", back=True, thick=0.05, low=lambda th: -0.05 * np.abs(np.sin((np.asarray(th) - a0) / (2 * half) * ribs * math.pi)), sides=lambda v: half * 0.62 * v ** 1.6, relief=rays, layers=lambda c, h: [(0.45 * smooth(0.55, 0.95, np.sin(c.v * 22) * 0.5 + 0.5), SEA_SHELL)], **kw)


def coral(name, root, tips, r=0.05):
    return [horn(f"{name}{i}", [root, tuple(0.5 * (np.array(root) + np.array(tip)) + np.array((0.03 * (-1) ** i, 0, 0.02))), tip], r * (1 - 0.12 * i), SEA_CORAL, 5, 6, relief=lambda c: 0.010 * noise(c.x, c.y, 14, 4)) for i, tip in enumerate(tips)]


def sea_helm():
    """A mask of mother-of-pearl under fins of scale, with coral growing back from the temples."""
    fin = lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 6))
    parts = G.skull(SEA_SHELL, scaled, layers=FISH) + G.face(SEA_PEARL, ((0.09, -0.030, 0.016), (0.28, -0.065, 0.040), (0.50, 0.005, 0.014)), None, lambda a, z: smooth(0.012, 0.005, np.min([np.abs(np.hypot(a - 0.62, z + 0.42) - r) for r in (0.18, 0.25, 0.32)], axis=0)) * (z < -0.12), SEA_SHELL, rim=SEA_SHELL)
    for s in (-1, 1):
        parts.append(shard(f"Fin{s}", (s * 0.70, -0.10, 0.02), (s * 1.02, 0.52, 0.42), 0.52, SEA_SHELL, (s, -0.4, 0), thick=0.05, belly=0.62, us=7, vs=(0, 0.3, 0.6, 0.85, 1), blunt=0.45, back=True, rims="btlr", relief=fin, layers=lambda c, h: [(0.8 * smooth(0.018, 0.028, fin(c)), SEA_PEARL)]))
        parts += coral(f"Coral{s}", (s * 0.52, -0.34, 0.50), [(s * 0.80, -0.10, 0.92), (s * 0.62, 0.06, 1.00), (s * 0.94, 0.02, 0.70)], 0.062)
    return parts + [G.ring("Tide", SEA_PEARL, 0.175, 0.045, relief=lambda c: 0.02 * np.abs(np.sin(c.x * 22)))] + [scallop("BrowShell", [(0.16, 0.72, 0.78), (0.34, 0.74, 0.80), (0.56, 0.64, 0.72)], 0, 26, n=2.6, ribs=7)] + stone(TIDE, (0, -0.85, 0.22), (0, -1, 0), 0.07)


def sea_torso():
    parts = G.robe(TIDE, G.folds(14, 0.04), SEA_DEEP) + [G.shell(SEA_SHELL, lambda c: scaled(c) + border(c, 0.05, 0.03, 0.016, "bt")[0], lambda c, h: FISH(c, h) + [(G.rim_of(c, 0.05, sides="bt"), SEA_PEARL)])]
    parts += [scallop("GreatShell", [(-0.20, 1.0, 0.72), (0.16, 1.0, 0.76), (0.60, 0.98, 0.70)], 0, 40, n=5, ribs=11)] + stone(TIDE, (0, -0.80, 0.42), (0, -1, 0.1), 0.125, 1.3)
    pearls = [(-0.62, -0.66, 0.66), (-0.34, -0.80, 0.62), (0, -0.83, 0.66), (0.34, -0.80, 0.62), (0.62, -0.66, 0.66)]
    parts.append(roll("Pearls", pearls, lambda u: 0.030 + 0.020 * np.abs(np.sin(u * math.pi * 14)), SEA_PEARL, us=29, sides=6))
    parts += [scallop(f"Hip{t}", [(-1.10, 1.06, 0.70), (-0.86, 1.05, 0.69), (-0.62, 1.02, 0.63)], t, 21, SEA_PEARL if t in (0, 180) else SEA_SHELL, 5, 7) for t in (-90, -46, 0, 46, 90)]
    return parts + G.belt(SEA_PEARL, SEA_CORAL, relief=lambda c: 0.022 * np.abs(np.sin(c.x * 20)), clasp=False) + coral("Spray", (-0.40, -0.74, -0.60), [(-0.58, -0.80, -0.30), (-0.34, -0.82, -0.26), (-0.74, -0.78, -0.42)], 0.05)


def sea_pauldron():
    big = scallop("Shoulder", [(-0.22, 0.86, 0.82), (0.20, 0.80, 0.77), (0.56, 0.69, 0.67), (0.82, 0.36, 0.36)], 90, 84, ribs=11)
    under = scallop("Under", [(-0.46, 0.76, 0.74), (-0.16, 0.74, 0.72), (0.14, 0.72, 0.70)], 90, 78, SEA_SHELL, ribs=9)
    under.sides = None
    return [G.arm(SEA_DEEP, G.folds(12, 0.04)), G.dome(SEA_SHELL, scaled, FISH), under, big] + stone(TIDE, (0.60, 0, 0.78), (0.6, 0, 1), 0.075) + coral("Coral", (0.40, 0.30, 0.76), [(0.60, 0.50, 1.10), (0.38, 0.56, 1.04)], 0.055)


def sea_bracer():
    return G.low_sleeve(SEA_DEEP, G.folds(12, 0.03)) + [G.vambrace(SEA_SHELL, edged(scaled), lambda c, h: FISH(c, h) + [(G.rim_of(c), SEA_PEARL)]), shard("ArmFin", (0.62, 0.10, -0.40), (0.84, 0.42, 0.42), 0.36, SEA_SHELL, (0.5, -1, 0), us=5, vs=(0, 0.3, 0.6, 0.85, 1), blunt=0.4, back=True, relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 5)))]


def sea_greave():
    return G.greave(SEA_SHELL, edged(scaled, sides="bt"), FISH, SEA_DEEP) + [scallop("KneeShell", [(0.26, 0.61, 0.69), (0.58, 0.62, 0.70), (0.96, 0.585, 0.62)], 0, 26, n=4.5, ribs=5)]


# ===================================================================================== the First Flame
FL_WHITE, FL_BRASS, FL_EMBER, FL_CHAR = replace(cloth("#C9BDA6"), streak=0, mottle=0.06), metal("#A8662A", N.GO, light="#E8B060", dark="#3E1E0C"), cloth("#B2481E"), cloth("#33261F")
FLAME = look(FL_BRASS, FL_BRASS, FL_BRASS, FL_WHITE, leather("#5A3420"), "drop", edged(), 12)


def tongue(name, at, tip, width, out, sway=0.0, tone=FL_BRASS):
    """One tongue of beaten flame."""
    lick = lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 3 + 1.2 * np.sin(c.v * 4)))
    made = shard(name, at, tip, width, tone, out, thick=0.05, belly=0.34, us=5, vs=(0, 0.22, 0.46, 0.72, 1), curl=0.05, rims="btlr", back=True, relief=lick, layers=lambda c, h: [(0.85 * smooth(0.45, 0.0, c.v), FL_EMBER)] if tone is FL_EMBER else [])
    side = np.cross(np.array(tip, float) - np.array(at, float), np.array(out, float))
    side /= np.linalg.norm(side) + 1e-9
    a, d = np.array(at, float), np.array(tip, float) - np.array(at, float)
    made.moves.append(lambda q: q + side * (sway * np.sin(np.clip((q - a) @ d / (d @ d), 0, 1) * math.pi * 1.6))[..., None])
    return made


def flame_helm():
    """A brazen face that has looked into the First Flame; its crown is the flame itself."""
    burnt = lambda a, z: np.max([smooth(0.016, 0.006, np.abs(a - x - 0.04 * np.sin((z + k) * 16))) * smooth(-0.55, -0.50, z) * smooth(top, top - 0.10, z) for x, k, top in ((0.16, 0.0, -0.22), (0.29, 0.1, -0.14), (0.42, 0.2, -0.20))], axis=0)
    parts = [G.hood_cap(FL_CHAR), G.veil(FL_WHITE, FL_BRASS, -0.62, 58, 0.82, 11)] + G.face(FL_BRASS, ((0.08, -0.050, 0.012), (0.28, -0.050, 0.034), (0.50, 0.020, 0.012)), None, burnt, rim=FL_BRASS)
    for i, (t, h, w) in enumerate(((0, 0.74, 0.30), (-27, 0.60, 0.27), (27, 0.60, 0.27), (-54, 0.50, 0.27), (54, 0.50, 0.27), (-84, 0.40, 0.27), (84, 0.40, 0.27), (-118, 0.32, 0.27), (118, 0.32, 0.27), (-155, 0.28, 0.27), (155, 0.28, 0.27))):
        out = (math.sin(rad(t)), -math.cos(rad(t)), 0.1)
        parts.append(tongue(f"Flame{i}", round_head(t, 0.72, 0.16), round_head(t, 0.70 - 0.10 * (h > 0.5), 0.18 + h), w, out, 0.05 * (1 if t >= 0 else -1)))
        if i % 2 == 0 and i < 7:
            parts.append(tongue(f"Ember{i}", round_head(t + 13, 0.695, 0.16), round_head(t + 13, 0.68, 0.10 + h), w * 0.8, out, -0.05, FL_EMBER))
    return parts + [G.ring("Band", FL_BRASS, 0.18, 0.05)] + stone(FLAME, (0, -0.80, 0.22), (0, -1, 0.05), 0.085)


def flame_torso():
    parts = G.robe(FLAME, G.folds(18, 0.045), FL_WHITE, collar=False, top=FL_CHAR) + [G.mantle(FL_CHAR, FL_BRASS, 0.30, 0.30, 15)]
    parts.append(panel("Stole", (0, -0.68, 0), [(-1.22, 0.34, -0.11), (-0.60, 0.33, -0.02), (0.0, 0.30, 0.0), (0.30, 0.27, 0.0)], FL_EMBER, us=7, bow=0.03, back=True, thick=0.035, relief=lambda c: border(c, 0.036, 0.02, 0.012)[0], layers=lambda c, h: [(G.rim_of(c, 0.036), FL_BRASS), (smooth(0.0, 0.25, np.sin(c.x * 20 + 2.2 * np.sin(c.y * 7)) - 1.15 + 1.5 * (1 - c.v)) * 0.9, FL_BRASS)]))
    parts.append(disc("Hearth", (0, -0.735, 0.24), (0, -1, 0), 0.30, [(1, -0.03), (0.97, 0.05), (0.74, 0.055), (0.66, 0.02), (0, 0.02)], FL_BRASS, 14, relief=lambda c: 0.014 * np.abs(np.sin(c.u * math.pi * 14)) * (c.v < 0.3)))
    parts += [tongue(f"Fire{i}", (x, -0.78, 0.10), (x * 1.5, -0.80, 0.10 + h), 0.15, (0, -1, 0), 0.03 * (1 if x >= 0 else -1)) for i, (x, h) in enumerate(((0, 0.72), (-0.10, 0.50), (0.10, 0.50), (-0.19, 0.32), (0.19, 0.32)))]
    parts += stone(FLAME, (0, -0.82, 0.16), (0, -1, 0), 0.095, 1.2)
    return parts + G.belt(FL_BRASS, FL_BRASS, clasp=False, relief=lambda c: 0.024 * np.abs(np.sin(c.x * 12)))


def flame_pauldron():
    parts = [G.arm(FL_WHITE, G.folds(12, 0.04)), G.fall(FL_WHITE, FL_BRASS, -0.44, 0.76, 13), G.dome(FL_CHAR, **hemmed(11, FL_BRASS, 0.04, 0.05))]
    for i, (t, h) in enumerate(((30, 0.95), (62, 0.55), (92, 0.50), (124, 0.55), (155, 0.95))):
        parts.append(plate(FLAME, f"Flame{i}", [(-0.02 - 0.16 * (i == 2), 0.79, 0.77), (0.36, 0.78, 0.76), (0.80, 0.36, 0.36)], t, 24, "drop", n=3.2, us=7, belly=0.05, relief=lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 3 + 1.2 * np.sin(c.v * 4))) + border(c)[0]))
    return parts + stone(FLAME, (0.52, 0, 0.80), (0.6, 0, 1), 0.075)


def flame_bracer():
    return [G.bell(FL_WHITE, FL_BRASS, 0.80, 13)] + G.low_sleeve(FL_CHAR, G.folds(10, 0.03)) + [limb("Cuff", [(-0.50, 0.58, 0.58), (-0.42, 0.60, 0.60), (-0.30, 0.58, 0.58)], FULL, 5.5, us=A.BOX, vs=3, tone=FL_BRASS, rims="bt", thick=0.035)]


def flame_greave():
    return G.wraps(FL_CHAR) + [plate(FLAME, "Shin", [(0.02, 0.60, 0.63), (0.30, 0.60, 0.64), (0.70, 0.58, 0.62)], 0, 21, "drop", n=4.5, us=7, belly=0.05, relief=lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 3 + 1.2 * np.sin(c.v * 4))) + border(c)[0])] + [
        tongue(f"Lick{i}", (x, -0.66, 0.10), (x * 1.35, -0.665, 0.10 + h), 0.20, (0, -1, 0), 0.05 * (1 if x >= 0 else -1)) for i, (x, h) in enumerate(((-0.27, 0.50), (0.27, 0.42)))]


# ===================================================================================== Hadad, born between sea and wild
ST_CLOUD, ST_SEA, ST_WILD, ST_BOLT = metal("#59636F", A.ST, light="#B4C2D0", dark="#1C222C"), metal("#2C6A78", A.ST, light="#86C6CC", dark="#0E2A34"), metal("#4F6A3C", A.ST, metal=0.35, light="#A6C088", dark="#1C2A16"), metal("#C8A24A", N.GO)
STORM = look(ST_CLOUD, ST_CLOUD, ST_BOLT, cloth("#2E3A4C"), leather("#33302E"), "round", lambda c: curls(c), 10)


def curls(c, r=0.20):
    """Rolling cloud: rows of raised spirals."""
    k = np.floor(c.y / (r * 1.5))
    x = (c.x / (r * 1.9) + 0.5 * k) % 1 - 0.5
    y = (c.y / (r * 1.5)) % 1 - 0.5
    px, py = x * r * 1.9, y * r * 1.5
    d = np.abs(whorl(px, py, 0.0, 0.0, r * 0.78, 1.6))
    return ridge(d, 0.030, 0.030)


def bolt(c, x0, seed=0, wide=0.020):
    """0..1 on a branch of lightning running down the plate from x0."""
    z = c.y
    k = np.floor(z / 0.16)
    zig = lambda n: 0.075 * np.sin(n * 2.4 + seed) + 0.055 * np.sin(n * 5.1 + seed)
    t = (z / 0.16) % 1
    return smooth(wide, wide * 0.3, np.abs(c.x - x0 - (zig(k) * (1 - t) + zig(k + 1) * t)))


def storm_helm():
    """Half wave, half leaf, and the lightning runs where they meet."""
    split = lambda c: c.P[..., 0] > 0

    def two(c):
        return np.where(split(c), 0.045 * shingle(c, 0.22, 0.095), 0.030 * np.abs(np.sin((c.y * 9 + np.abs(((c.x * 3) % 1) - 0.5) * 4))) + 0.0)
    parts = G.skull(ST_WILD, two, layers=lambda c, h: [(split(c) * 1.0, ST_SEA)])
    jag = lambda a, z: smooth(0.026, 0.010, np.abs(a - 0.0 - 0.05 * np.abs(((z * 5) % 1) - 0.5) * 2)) * (z > -0.42) * (z < 0.18)
    parts += G.face(ST_CLOUD, ((0.10, -0.045, 0.014), (0.28, -0.055, 0.034), (0.50, 0.025, 0.012)), lambda a, z, c: 0.03 * jag(a, z), lambda a, z: jag(a, z) + smooth(0.014, 0.006, np.abs(Q.stroke(a, z, 0.28, -0.12, 0.22, -0.26))) + smooth(0.014, 0.006, Q.stroke(a, z, 0.22, -0.26, 0.34, -0.28)) + smooth(0.014, 0.006, Q.stroke(a, z, 0.34, -0.28, 0.28, -0.46)), ST_BOLT, nose=0.02, rim=ST_BOLT)
    for i in range(4):  # the crest: a wave on one side, leaves on the other
        t = 34 + 38 * i
        out = lambda t: (math.sin(rad(t)), -math.cos(rad(t)), 0.3)
        parts.append(horn(f"Wave{i}", [round_head(t, 0.70, 0.20), round_head(t + 8, 0.84, 0.44), round_head(t + 26, 0.84, 0.62), round_head(t + 40, 0.74, 0.54), round_head(t + 34, 0.70, 0.44)], 0.095, ST_SEA, 10, 7))
        parts.append(plate(STORM, f"Leaf{i}", [(0.16, 0.71, 0.74), (0.42, 0.78, 0.81), (0.70 - 0.05 * i, 0.66, 0.69)], -t, 20, "leaf", ST_WILD, n=2.6, us=5, belly=0.05, relief=C_vein, thick=0.04, rims="btlr"))
    return parts + [G.ring("Band", ST_BOLT, 0.18, 0.04)] + stone(STORM, (0, -0.80, 0.22), (0, -1, 0.05), 0.085)


C_vein = lambda c: 0.018 * np.abs(np.sin((c.v * 7 + np.abs(c.u - 0.5) * 5) * math.pi)) + ridge(np.abs(c.u - 0.5) * c.width, 0.020, 0.022)


def storm_torso():
    parts = G.robe(STORM, G.folds(14, 0.04))
    centre = lambda c: smooth(0.045, 0.018, np.abs(c.P[..., 0] - 0.07 * (2 * np.abs(((c.P[..., 2] * 2.6) % 1) - 0.5) * 2 - 1)))
    halves = lambda c: np.where(c.P[..., 0] > 0, 0.050 * shingle(c, 0.26, 0.11), C_leaves(c)) * (1 - centre(c)) + 0.055 * centre(c)
    parts.append(G.shell(ST_WILD, lambda c: halves(c) + border(c, 0.05, 0.03, 0.016, "bt")[0], lambda c, h: [((c.P[..., 0] > 0) * 1.0, ST_SEA), (np.maximum(centre(c), G.rim_of(c, 0.05, sides="bt")), ST_BOLT)]))
    parts.append(disc("Eye", (0, -0.755, 0.24), (0, -1, 0), 0.31, [(1, -0.03), (0.96, 0.05), (0.55, 0.07), (0, 0.05)], ST_CLOUD, 14, relief=lambda c: ridge(np.abs(((c.u * 3 + c.v * 1.4) % 1) - 0.5) * 0.4, 0.035, 0.030), layers=lambda c, h: [(smooth(0.030, 0.022, c.eb), ST_BOLT)]))
    parts += stone(STORM, (0, -0.815, 0.24), (0, -1, 0), 0.105, 1.2)
    return parts + G.belt(ST_CLOUD, ST_BOLT, relief=lambda c: curls(c, 0.075), clasp=True)


def C_leaves(c):
    """Leaves lying over each other, points down."""
    best = np.zeros_like(c.x)
    for k in (0.0, 0.5):
        y, x = (c.y / 0.30 + k), np.abs(((c.x / 0.24 + k) % 1) - 0.5) * 2
        t = y % 1
        wide = np.sin(np.clip(t * 1.15 + 0.08, 0, 1) * math.pi) ** 0.7
        best = np.maximum(best, np.where(x < wide, (1 - 0.6 * t) * (0.7 + 0.3 * smooth(0.10, 0.0, x)) + 0.10 * np.sin((t * 6 + x * 2) * math.pi), 0))
    return 0.050 * best


def storm_pauldron(left=False):
    """The wearer's left shoulder is the sea, the right one the wild."""
    base = [G.arm(STORM.cloth, G.folds(12, 0.04))]
    if left:
        parts = [G.dome(ST_SEA, edged(lambda c: 0.045 * shingle(c, 0.24, 0.10), sides="b"), lambda c, h: [(G.rim_of(c, sides="b"), ST_BOLT)])] + G.lames(ST_SEA, ((-0.24, 0.735, 0.32), (0.0, 0.745, 0.32)), edged(lambda c: 0.045 * shingle(c, 0.24, 0.10)), lambda c, h: [(G.rim_of(c), ST_BOLT)])
        for i, t in enumerate((40, 90, 140)):
            s, k = math.sin(rad(t)), -math.cos(rad(t))
            parts.append(horn(f"Wave{i}", [(0.60 * s, 0.60 * k, 0.56), (0.80 * s, 0.80 * k, 0.76), (0.80 * s, 0.80 * k, 0.98), (0.62 * s, 0.62 * k, 1.04), (0.56 * s, 0.56 * k, 0.92)], 0.10, ST_SEA, 10, 7))
        return base + parts
    parts = [G.dome(ST_WILD, edged(C_leaves, sides="b"), lambda c, h: [(G.rim_of(c, sides="b"), ST_BOLT)])]
    for i, (t, foot) in enumerate(((14, 0.0), (52, -0.20), (90, -0.28), (128, -0.20), (166, 0.0))):
        parts.append(plate(STORM, f"Leaf{i}", [(foot, 0.76, 0.74), (0.34, 0.77, 0.75), (0.81, 0.38, 0.38)], t, 30, "leaf", ST_WILD, n=3.2, us=7, belly=0.06, relief=C_vein, thick=0.045))
    return base + parts


def storm_bracer():
    return G.low_sleeve(STORM.cloth, G.folds(12, 0.03)) + [G.vambrace(ST_CLOUD, lambda c: edged()(c) + 0.028 * bolt(c, c.width * 0.25, 1), lambda c, h: [(np.maximum(G.rim_of(c), bolt(c, c.width * 0.25, 1)), ST_BOLT)])]


def storm_greave():
    return G.greave(ST_CLOUD, lambda c: edged(sides="bt")(c) + 0.028 * bolt(c, 0.0, 2), lambda c, h: [(np.maximum(G.rim_of(c, sides="bt"), bolt(c, 0.0, 2)), ST_BOLT)], STORM.cloth) + []


# ===================================================================================== Mordryn Noctyr, the Crimson King
NO_BLACK, NO_WINE, NO_SILVER = metal("#2B2830", A.ST, light="#7C7488", dark="#0C0A10"), cloth("#4A1626"), metal("#9A93A0", A.ST)
NOCTYR = look(NO_BLACK, NO_BLACK, NO_SILVER, shade(cloth("#2A2028"), 1.0), leather("#241C20"), "arch", lambda c: tracery(c), 8)


def tracery(c, w=0.26, h=0.42):
    """Cathedral windows pressed into the steel: pointed arches side by side."""
    x, y = np.abs(((c.x / w) % 1) - 0.5) * w, (c.y % h)
    arch = np.where(y < h * 0.5, w * 0.40, np.sqrt(np.clip((w * 0.80) ** 2 - (y - h * 0.5) ** 2, 0, None)) - w * 0.40)
    d = np.abs(x - arch) + 9.0 * (y > h * 0.96) + 9.0 * (y < h * 0.05)
    return ridge(d, 0.016, 0.022) - 0.014 * (x < arch)


def bat(name, s, at, span, tall, lean=(0, 0), tone=NO_BLACK, skin=None):
    """A folded wing: fingers of steel with skin between them."""
    x0, y0, z0 = at
    parts = []
    tips = [(x0 + s * span * k, y0 + lean[0] * k, z0 + tall * h) for k, h in ((0.55, 1.0), (0.95, 0.70), (1.0, 0.30), (0.75, -0.08))]
    for i, tip in enumerate(tips):
        mid = tuple(0.5 * (np.array(at) + np.array(tip)) + np.array((0, lean[1], 0.10 * tall)))
        parts.append(horn(f"{name}Finger{i}", [at, mid, tip], 0.040, tone, 5, 6))
    for i, (a, b) in enumerate(zip(tips, tips[1:])):
        mid = 0.62 * (0.5 * (np.array(a) + np.array(b)) - np.array(at)) + np.array(at)

        def base(u, v, a=np.array(a, float), b=np.array(b, float), o=np.array(at, float)):
            edge = a + (b - a) * u[..., None]
            sag = 1 - 0.30 * np.sin(math.pi * u)
            return o + (edge - o) * (v * sag)[..., None]
        parts.append(K.surface(f"{name}Skin{i}", base, 5, 4, skin or NO_WINE, rims="t", back=True, thick=0.02, flip=(s < 0), relief=lambda c: 0.012 * np.sin(c.v * 14)))
    return parts


def noctyr_helm():
    """A king's black helm: bat wings for a crown, a mouth of steel teeth."""
    parts = G.skull(NO_BLACK, lambda c: tracery(c, 0.30, 0.50) * smooth(0.98, 0.70, c.v))
    teeth = lambda a, z: smooth(0.010, 0.002, np.abs(z + 0.40 - 0.05 * (2 * np.abs(((a / 0.11) % 1) - 0.5)) + 0.10 * a * a)) * (a < 0.42)
    parts += G.face(NO_BLACK, ((0.07, -0.085, 0.010), (0.28, -0.045, 0.032), (0.52, 0.055, 0.010)), lambda a, z, c: 0.04 * smooth(0.09, 0.0, np.abs(z - 0.03 - 0.16 * a)) + 0.03 * smooth(0.05, 0.0, np.abs(a - 0.42 - 0.3 * (z + 0.3))) * (z < -0.12), lambda a, z: teeth(a, z), NO_SILVER, rim=NO_SILVER)
    for s in (-1, 1):
        parts += bat(f"Wing{s}", s, (s * 0.56, -0.40, 0.24), 0.46, 0.72, (0.62, -0.02))
    fang = [horn(f"Fang{s}", [(s * 0.15, -0.80, -0.38), (s * 0.155, -0.83, -0.46), (s * 0.145, -0.80, -0.55)], 0.032, NO_SILVER, 5, 6) for s in (-1, 1)]
    A.visor(*fang)
    ruby = lambda t, h: plate(NOCTYR, f"Point{t}", [(0.16, 0.71, 0.74), (0.16 + h * 0.5, 0.73, 0.76), (0.16 + h, 0.66, 0.69)], t, 13, "ray", n=2.6, us=5, belly=0.03, thick=0.04, rims="btlr")
    return parts + fang + [G.ring("Crown", NO_SILVER, 0.18, 0.05)] + [ruby(t, h) for t, h in ((0, 0.50), (-28, 0.34), (28, 0.34))] + stone(NOCTYR, (0, -0.80, 0.22), (0, -1, 0.05), 0.085)


def noctyr_torso():
    """Black plate built like a cathedral, a high wine collar, a great stone where a rose window would be."""
    parts = G.robe(NOCTYR, G.folds(14, 0.04)) + [G.shell(NO_BLACK, lambda c: tracery(c) + border(c, 0.045, 0.028, 0.014, "bt")[0], lambda c, h: [(G.rim_of(c, 0.045, sides="bt"), NO_SILVER)], keel=0.09, low=lambda th: -0.16 * np.clip(1 - near(th, 0) / 45, 0, 1))]
    parts.append(limb("HighCollar", [(0.62, 1.02, 0.68), (0.84, 0.92, 0.78), (1.06, 0.90, 0.88), (1.34, 0.98, 1.02)], (48, 312), 2.8, us=15, vs=5, tone=NO_WINE, rims="tlr", back=True, thick=0.05, high=lambda th: 0.16 * np.abs(np.cos(np.radians(np.asarray(th) - 180) * 2.7)) - 0.22 * np.clip((near(th, 180) - 96) / 36, 0, 1),
                      relief=lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 8)) + border(c, 0.04, 0.024, 0.014, "tlr")[0], layers=lambda c, h: [(G.rim_of(c, 0.04, sides="tlr"), NO_SILVER)]))
    petals = lambda c: ridge(np.abs(np.sin(c.u * math.pi * 8)) * 0.16 * (1 - c.v), 0.022, 0.030) * (c.v > 0.12) * (c.v < 0.70)
    parts.append(disc("RoseWindow", (0, -0.80, 0.22), (0, -1, 0), 0.33, [(1, -0.04), (0.97, 0.05), (0.80, 0.055), (0.74, 0.02), (0.36, 0.02), (0.30, 0.05), (0, 0.05)], NO_WINE, 16, relief=petals, layers=lambda c, h: [(np.maximum(smooth(0.026, 0.030, petals(c) + 0.004) * 1.0, smooth(0.24, 0.20, c.v)), NO_SILVER)]))
    parts += stone(NOCTYR, (0, -0.865, 0.22), (0, -1, 0), 0.10, 1.2)
    return parts + G.belt(NO_BLACK, NO_SILVER, relief=lambda c: border(c, 0.024, 0.014, 0.010)[0] + tracery(c, 0.13, 0.17), segs=8)


def noctyr_pauldron():
    parts = [G.arm(NOCTYR.cloth, G.folds(12, 0.04)), G.dome(NO_BLACK, edged(tracery, sides="b"), lambda c, h: [(G.rim_of(c, sides="b"), NO_SILVER)])] + G.lames(NO_BLACK, ((-0.30, 0.745, 0.34), (-0.05, 0.755, 0.34)), edged(tracery), lambda c, h: [(G.rim_of(c), NO_SILVER)], low=lambda th: -0.12 * np.clip(1 - near(th, 90) / 40, 0, 1))
    return parts + [horn(f"Spine{i}", [(0.50 * math.sin(rad(t)), -0.50 * math.cos(rad(t)), 0.66), (0.72 * math.sin(rad(t)), -0.72 * math.cos(rad(t)), 0.86), (0.80 * math.sin(rad(t)), -0.80 * math.cos(rad(t)), 1.12)], 0.070, NO_SILVER, 6, 7) for i, t in enumerate((52, 90, 128))]


def noctyr_bracer():
    return G.low_sleeve(NOCTYR.cloth, G.folds(12, 0.03)) + [G.vambrace(NO_BLACK, edged(tracery), lambda c, h: [(G.rim_of(c), NO_SILVER)])] + [horn(f"Spur{i}", [(0.60, 0, z), (0.76, 0.08, z + 0.05), (0.84, 0.22, z + 0.14)], 0.050, NO_SILVER, 5, 6) for i, z in enumerate((-0.22, 0.06, 0.34))]


def noctyr_greave():
    return G.greave(NO_BLACK, edged(tracery, sides="bt"), lambda c, h: [(G.rim_of(c, sides="bt"), NO_SILVER)], NOCTYR.cloth) + [G.knee_guard(NO_BLACK, "spire", 0.02, 1.02, 24, layers=lambda c, h: [(G.rim_of(c), NO_SILVER)])]


# ===================================================================================== the Giants of the Nails
NA_IRON, NA_EDGE, NA_HEAT = metal("#3F3D40", I.IR, rough=0.55), metal("#8A8078", I.IR, rough=0.4), metal("#8C4A2A", I.IR, light="#D88A4A", dark="#3A1C12", metal=0.7)
NAILS = look(NA_IRON, NA_IRON, NA_EDGE, cloth("#5E4A38"), leather("#4A3324"), "block", lambda c: slabbed(c), 4, flat=True)


def slabbed(c):
    return 0.014 * noise(c.x, c.y, 3, 7) + I.drawn(c, 7, 0.24) * 0.7 + I.bevel(c, 0.055, 0.020)


def giant_hide(c):
    """Heavy leather: a few long creases, a seam laced down each side."""
    return 0.030 * (H.creases(c, 5) - 0.5) + groove(np.abs((c.u * 4) % 1 - 0.5) * c.width / 4, 0.016, 0.014)


def nail(name, at, out, r=0.11, tone=NA_EDGE):
    """The square head of a great nail, struck flat."""
    return disc(name, at, out, r, [(1, -0.03), (0.98, 0.05), (0.62, 0.09), (0, 0.095)], tone, 4, relief=lambda c: 0.006 * noise(c.x, c.y, 9, 3))


def nails_helm():
    """A block of iron read by sound: one great nail driven through the crown, a grille to listen through."""
    parts = [S.blockish("Skull", [(0.04, 0.73, 0.75), (0.60, 0.73, 0.75), (0.80, 0.58, 0.60), (0.81, 0.004, 0.004)], NA_IRON, vs=4, relief=slabbed, rims="b", thick=0.055, n=4.0),
             S.blockish("Neck", [(-0.60, 0.80, 0.84), (-0.24, 0.76, 0.79), (0.08, 0.735, 0.755)], NA_IRON, span=(38, 322), us=[38, 62, 90, 118, 149, 180, 211, 242, 270, 298, 322], vs=3, relief=slabbed, rims="blr", back=True, thick=0.055, n=4.0)]
    bars = lambda a, z: smooth(0.024, 0.014, np.abs(((a / 0.115) % 1) - 0.5) * 0.115) * smooth(-0.20, -0.215, z) * smooth(-0.50, -0.485, z) * (a < 0.46)
    parts += G.face(NA_IRON, ((0.06, -0.045, 0.030), (0.28, -0.045, 0.030), (0.48, -0.045, 0.030)), lambda a, z, c: slabbed(c) - 0.02 * bars(a, z), bars, rim=NA_EDGE, nose=0.02, lip=0.02)
    parts.append(disc("NailHead", (0, 0, 0.92), (0, 0, 1), 0.34, [(1, -0.10), (0.98, 0.02), (0.70, 0.07), (0, 0.08)], NA_EDGE, 4, up=(1, 1, 0), relief=lambda c: 0.012 * noise(c.x, c.y, 6, 3)))
    parts.append(S.blockish("Shank", [(0.76, 0.17, 0.17), (0.92, 0.17, 0.17)], NA_EDGE, vs=2, rims="", n=9))
    parts += [nail(f"Rivet{s}", (s * 0.735, -0.10, 0.36), (s, 0, 0), 0.11) for s in (-1, 1)]
    return parts + [limb("BrowBar", [(0.08, 0.76, 0.79), (0.15, 0.785, 0.815), (0.22, 0.76, 0.79)], (-72, 72), 3.6, us=7, vs=3, tone=NA_EDGE, rims="btlr", thick=0.055, relief=lambda c: slabbed(c))]


def nails_torso():
    """Two halves of a girder, wedged shut; the tuning fork hangs at the belt."""
    word = lambda c: runes(c, 0.62, 0.20, 2) * (near(heading(c), 0) < 70)
    parts = G.robe(NAILS, giant_hide)
    breast = G.shell(NA_IRON, lambda c: slabbed(c) - 0.022 * word(c), lambda c, h: [(word(c), NA_HEAT)], [(-0.50, 1.0, 0.62), (-0.10, 1.05, 0.68), (0.42, 1.06, 0.69), (0.74, 1.02, 0.62), (0.85, 0.80, 0.50)], keel=0, n=7, us=[-180, -118, -90, -62, -30, 30, 62, 90, 118, 180])
    parts.append(I.cut(breast))
    parts += [I.cut(limb(f"Girder{i}", [(z - 0.10, 1.07, 0.71), (z, 1.09, 0.74), (z + 0.10, 1.07, 0.71)], FULL, 7, us=[-180, -118, -90, -62, -30, 30, 62, 90, 118, 180], vs=3, tone=NA_EDGE, rims="bt", thick=0.05, relief=slabbed)) for i, z in enumerate((-0.36, 0.52))]
    parts += [nail(f"Nail{i}", (x, y, z), (0, math.copysign(1, y), 0), 0.12) for i, (x, y, z) in enumerate(((-0.72, -0.76, 0.52), (0.72, -0.76, 0.52), (-0.72, -0.76, -0.36), (0.72, -0.76, -0.36), (-0.72, 0.76, 0.52), (0.72, 0.76, 0.52), (-0.72, 0.76, -0.36), (0.72, 0.76, -0.36)))]
    parts += [S.blockish("GreatNail", [(-0.62, 0.003, 0.003), (-0.30, 0.09, 0.07), (0.30, 0.13, 0.09)], NA_EDGE, vs=3, rims="t", n=9, relief=slabbed)]
    parts[-1].moves.append(lambda q: q + np.array([0, -0.80, 0.0]))
    parts.append(disc("GreatHead", (0, -0.80, 0.34), (0, -0.25, 1), 0.25, [(1, -0.09), (0.98, 0.03), (0.7, 0.06), (0, 0.065)], NA_EDGE, 4, up=(1, 1, 0)))
    parts += stone(NAILS, (0, -0.80, 0.52), (0, -1, 0), 0.10, 1.2)
    fork = [roll(f"Fork{s}", [(0.62 + s * 0.07, -0.72, -1.24), (0.62 + s * 0.07, -0.72, -0.96), (0.62 + s * 0.03, -0.72, -0.88), (0.62, -0.72, -0.84)], 0.030, NA_EDGE, us=6, sides=6) for s in (-1, 1)] + [roll("ForkStem", [(0.62, -0.72, -0.86), (0.62, -0.72, -0.66)], 0.034, NA_EDGE, us=2, sides=6)]
    # one of the mountain's own nails, down the whole length of the back
    spike = S.blockish("BackNail", [(-1.02, 0.003, 0.003), (-0.50, 0.105, 0.085), (0.20, 0.155, 0.115), (0.86, 0.175, 0.13)], NA_EDGE, vs=4, rims="t", n=9, relief=slabbed)
    spike.moves.append(lambda q: q + np.array([0, 0.86, 0.0]))
    parts += [spike, disc("BackHead", (0, 0.90, 0.90), (0, 0.18, 1), 0.36, [(1, -0.13), (0.98, 0.02), (0.70, 0.07), (0, 0.08)], NA_EDGE, 4, up=(1, 1, 0), relief=lambda c: 0.012 * noise(c.x, c.y, 6, 3))]
    parts += [I.cut(limb(f"BackClamp{i}", [(-0.075, 0.27, 0.17), (0.075, 0.27, 0.17)], (90, 270), 7, us=[90, 122, 148, 180, 212, 238, 270], vs=2, tone=NA_IRON, rims="btlr", thick=0.05, at=(0, 0.83), relief=slabbed)) for i in range(2)]
    for part, z in zip(parts[-2:], (0.24, -0.30)):
        part.moves.append(lambda q, z=z: q + np.array([0, 0, z]))
    return parts + fork + G.belt(NAILS.leather, NA_EDGE, segs=4)


def nails_pauldron():
    block_ = S.blockish("Block", [(0.10, 0.76, 0.75), (0.40, 0.77, 0.76), (0.62, 0.72, 0.71), (0.86, 0.46, 0.46), (0.87, 0.004, 0.004)], NA_IRON, vs=5, n=4.2, rims="b", back=True, thick=0.055, relief=slabbed, low=G.INNER)
    return [G.arm(NAILS.cloth, giant_hide), block_] + [I.cut(p) for p in G.lames(NA_IRON, ((-0.24, 0.755, 0.36),), slabbed, us=7)] + [disc("NailHead", (0.60, 0, 0.84), (0.7, 0, 1), 0.27, [(1, -0.10), (0.98, 0.04), (0.7, 0.08), (0, 0.085)], NA_EDGE, 4, up=(-1, 1, 0.7), relief=lambda c: 0.010 * noise(c.x, c.y, 6, 3))]


def nails_bracer():
    word = lambda c: runes(c, 0.36, 0.22, 4)
    return G.low_sleeve(NAILS.cloth, giant_hide) + [G.vambrace(NA_IRON, lambda c: slabbed(c) - 0.022 * word(c), lambda c, h: [(word(c), NA_HEAT)], rows=((-0.46, 0.63, 0.63), (-0.05, 0.64, 0.64), (0.34, 0.66, 0.66)), high=lambda th: 0.0 * np.asarray(th), flat=True), nail("Nail", (0.665, 0, -0.32), (1, 0, 0), 0.10)]


def nails_greave():
    return G.greave(NA_IRON, slabbed, None, NAILS.cloth, True, ((-0.60, 0.61, 0.63), (-0.05, 0.62, 0.65), (0.42, 0.61, 0.63))) + [plate(NAILS, "Knee", [(0.34, 0.62, 0.68), (0.62, 0.63, 0.69), (0.92, 0.60, 0.64)], 0, 26, "block", n=4.5, us=5, belly=0.03), nail("KneeNail", (0, -0.74, 0.62), (0, -1, 0), 0.10)]


# ===================================================================================== the Odin-Unit
OD_WHITE, OD_SEAM, OD_GRAPH = Tone("#D8DADC", "#FFFFFF", "#7C828C", rough=0.22, metal=0.05, streak=0.0, mottle=0.03, shine=0.25, edge=0.25), metal("#B98A34", N.GO), Tone("#2B2E35", "#6A707C", "#0E1014", rough=0.5, metal=0.3, streak=0.0, mottle=0.05, edge=0.5)


def fitted(c):
    return 0.010 * smooth(0.0, 0.05, c.e)


def mended(c, seed=0, wide=0.016):
    """0..1 on gold-filled cracks: a few long branching lines."""
    out = np.zeros_like(c.x)
    for k in range(3):
        a = 0.9 * k + seed
        d = np.abs((c.x - c.width * (0.27 * k - 0.27)) * math.cos(a) + (c.y - c.height * 0.5) * math.sin(a) + 0.05 * noise(c.x, c.y, 2.6, seed + k) + 0.03 * noise(c.x, c.y, 7, seed + k))
        out = np.maximum(out, smooth(wide, wide * 0.4, d) * smooth(-0.35, 0.15, noise(c.x, c.y, 0.8, seed + 3 * k + 1)))
    return out


UNIT = look(OD_WHITE, OD_WHITE, OD_SEAM, Tone("#2B2E35", "#5A606C", "#0E1014", rough=0.8, metal=0.0, streak=0.0, mottle=0.05, edge=0.4), OD_GRAPH, "shield", fitted, 16)
VALKNUT = [(0, 0.17, -0.147, -0.085), (-0.147, -0.085, 0.147, -0.085), (0.147, -0.085, 0, 0.17)]


def ribbed(c):
    """The dark joint-stuff under the shell: fine even ribs."""
    return 0.014 * np.abs(np.sin(c.y * 38))


def unit_helm():
    """A face refined past what any face needs: white, whole, and broken once and mended in gold."""
    parts = G.skull(OD_WHITE, lambda c: fitted(c) - 0.010 * mended(c, 2), layers=lambda c, h: [(mended(c, 2), OD_SEAM)], rows=[(0.10, 0.70, 0.72), (0.40, 0.71, 0.73), (0.66, 0.61, 0.63), (0.83, 0.34, 0.36), (0.88, 0.004, 0.004)])
    one = lambda a, z: smooth(0.008, 0.003, np.minimum.reduce([Q.stroke(a, z, 0.0, 0.17, 0.0, -0.10), Q.stroke(a, z, 0.30, -0.13, 0.42, -0.50), Q.stroke(a, z, 0.0, -0.46, 0.10, -0.455)]))
    parts += G.face(OD_WHITE, ((0.10, -0.045, 0.012), (0.28, -0.055, 0.022), (0.48, -0.035, 0.010)), None, one, OD_SEAM, nose=0.03, lip=0.004)
    parts += [limb("Fillet", [(0.16, 0.725, 0.745), (0.215, 0.735, 0.755)], FULL, 2.6, us=17, vs=2, tone=OD_SEAM, rims="bt", thick=0.03)]
    for s in (-1, 1):  # two still wings laid flat along the skull
        for i in range(3):
            parts.append(shard(f"Vane{s}{i}", (s * 0.72, -0.30, 0.10 + 0.10 * i), (s * (0.80 - 0.02 * i), 0.62 + 0.10 * i, 0.44 + 0.17 * i), 0.17, OD_WHITE, (s, 0, 0.1), thick=0.035, belly=0.5, us=3, vs=(0, 0.3, 0.65, 1), rims="btlr", back=True, layers=lambda c, h: [(smooth(0.016, 0.010, c.e), OD_SEAM)]))
    return parts + stone(UNIT, (0, -0.79, 0.22), (0, -1, 0.05), 0.065)


def unit_torso():
    parts = G.robe(UNIT, ribbed, OD_GRAPH, collar=False) + [limb("NeckRing", [(0.76, 0.76, 0.60), (0.88, 0.70, 0.58), (0.91, 0.56, 0.46)], FULL, 3, us=17, vs=3, tone=OD_GRAPH, rims="", relief=ribbed)]
    gold = lambda c: np.maximum(mended(c, 5), 0)
    parts.append(G.shell(OD_WHITE, lambda c: fitted(c) - 0.010 * gold(c) + groove(np.abs(c.P[..., 0]), 0.010, 0.010), lambda c, h: [(np.maximum(gold(c), smooth(0.020, 0.012, np.minimum(c.eb, c.et))), OD_SEAM)], [(-0.16, 0.99, 0.61), (0.10, 1.03, 0.665), (0.42, 1.03, 0.675), (0.70, 1.0, 0.61), (0.83, 0.80, 0.50)], low=lambda th: -0.12 * np.clip(1 - near(th, 0) / 30, 0, 1) + 0.10 * A.window(th, 90, 10, 40) + 0.10 * A.window(th, -90, 10, 40), keel=0.05))
    parts += [disc(f"Clasp{s}", (s * 0.36, 0.74, 0.50), (0, 1, 0), 0.15, [(1, -0.09), (0.95, 0.03), (0.60, 0.04), (0, 0.045)], OD_SEAM, 16) for s in (-1, 1)]  # hold the two straps at the shoulder blades
    for i, z in enumerate((-0.34, -0.58)):  # the waist in fitted rings
        parts.append(limb(f"Waist{i}", [(z - 0.11, 0.985, 0.60 + 0.01 * i), (z, 1.0, 0.625), (z + 0.09, 0.985, 0.60)], (-64, 64), 5, us=9, vs=3, tone=OD_WHITE, rims="btlr", thick=0.04, sides=lambda v: 6 * abs(2 * v - 1), relief=fitted, layers=lambda c, h: [(smooth(0.016, 0.010, c.e), OD_SEAM)]))
    parts.append(disc("SealPlate", (0, -0.745, 0.30), (0, -1, 0), 0.25, [(1, -0.02), (0.97, 0.03), (0, 0.045)], OD_WHITE, 24, relief=lambda c: 0.022 * unit_seal(c), layers=lambda c, h: [(np.maximum(unit_seal(c), smooth(0.022, 0.014, c.eb)), OD_SEAM)]))
    parts += [plate(UNIT, f"Hip{s}", [(-1.18, 1.05, 0.68), (-0.86, 1.04, 0.67), (-0.60, 1.01, 0.62)], s * 78, 28, "shield", n=5, belly=0.04, layers=lambda c, h: [(smooth(0.016, 0.010, c.e), OD_SEAM)]) for s in (-1, 1)]
    return parts


def unit_seal(c, r=0.25):
    a, k = 2 * math.pi * c.u, r * (1 - c.v)
    x, y = np.sin(a) * k, np.cos(a) * k
    d = np.full_like(x, 9.0)
    for ox, oy in ((0, 0.045), (-0.045, -0.03), (0.045, -0.03)):
        d = np.minimum(d, np.min([stroke(x - ox, y - oy, *[q * 0.72 for q in line]) for line in VALKNUT], axis=0))
    return smooth(0.012, 0.005, d)


def unit_pauldron():
    rim = lambda c, h: [(np.maximum(mended(c, 3), smooth(0.018, 0.010, c.eb)), OD_SEAM)]
    return [G.arm(OD_GRAPH, ribbed), G.dome(OD_WHITE, fitted, rim, [(0.10, 0.70, 0.69), (0.46, 0.72, 0.71), (0.68, 0.60, 0.60), (0.83, 0.30, 0.30), (0.865, 0.004, 0.004)])] + G.lames(OD_WHITE, ((-0.24, 0.675, 0.30),), fitted, lambda c, h: [(smooth(0.016, 0.010, c.e), OD_SEAM)], half=70)


TROPHY, TROPHY_RIM = metal("#7A5230", I.IR, light="#C8965C", dark="#2E1C10", rough=0.5), metal("#4A4B50", I.IR, rough=0.5)


def unit_trophy():
    """The left shoulder is not its own: a dented bronze guard from the one it could not better, the blow that split it filled with gold."""
    split = lambda c: smooth(0.026, 0.014, np.abs(c.x - 0.10 - 0.16 * (c.y - 0.4) - 0.05 * np.sin(c.y * 13))) * smooth(0.0, 0.03, c.e)
    def beat(c):
        dents = -0.030 * smooth(0.13, 0.0, np.hypot(c.x + 0.34, c.y - 0.42)) - 0.024 * smooth(0.10, 0.0, np.hypot(c.x - 0.46, c.y - 0.60))
        return A.beaten(c, 6) + dents + border(c, 0.055, 0.030, 0.016)[0] + 0.012 * split(c) + rivets(np.abs(c.x) - c.width / 2 + 0.09, (c.y % 0.24) - 0.12, [(0, 0)], 0.026, 0.020)
    guard = limb("Trophy", [(-0.06, 0.80, 0.78), (0.30, 0.80, 0.79), (0.50, 0.775, 0.765), (0.70, 0.665, 0.665), (0.85, 0.42, 0.42), (0.925, 0.20, 0.20)], (-4, 184), 3.4, us=17, vs=6, tone=TROPHY, rims="btlr", back=True, thick=0.06, relief=beat, layers=lambda c, h: [(G.rim_of(c, 0.055), TROPHY_RIM), (split(c), OD_SEAM)])
    return unit_pauldron() + [guard]


def unit_bracer():
    return G.low_sleeve(OD_GRAPH, ribbed) + [G.vambrace(OD_WHITE, lambda c: fitted(c) - 0.01 * mended(c, 7), lambda c, h: [(np.maximum(mended(c, 7), smooth(0.018, 0.010, c.e)), OD_SEAM)])]


def unit_glove():
    return [S.glove(OD_GRAPH), plate(UNIT, "Back", [(-0.17, 0.59, 0.59), (0.0, 0.60, 0.60), (0.18, 0.61, 0.61)], 90, 48, "shield", belly=0.02, thick=0.04, us=7, layers=lambda c, h: [(smooth(0.016, 0.010, c.e), OD_SEAM)])]


def unit_greave():
    return G.greave(OD_WHITE, lambda c: fitted(c) - 0.01 * mended(c, 9), lambda c, h: [(np.maximum(mended(c, 9), smooth(0.018, 0.010, np.minimum(c.eb, c.et))), OD_SEAM)], OD_GRAPH)


# ===================================================================================== the Coachman of the Carriage of Appointment
CO_GREEN, CO_BLACK, CO_COIN = leather("#24382F"), leather("#1C1A1C"), metal("#B08A3C", N.GO)
COACH = look(CO_COIN, CO_COIN, CO_COIN, cloth("#2E4A3C"), CO_BLACK, "round", edged(), 14)
COAT = H.Pelt(CO_GREEN, CO_BLACK, cloth("#6E5A34"), hair("#3A3A3A"), hair("#8A8A8A"), CO_COIN, ())


def coin(name, at, out, r=0.075, seed=0):
    """A coin of the Gilded Path, no two pressed quite alike."""
    face = lambda c: (0.010 * np.cos(c.u * 2 * math.pi * (3 + seed % 4))) * (c.v > 0.32)
    return disc(name, at, out, r, [(1, -0.01), (0.96, 0.024), (0.80, 0.026), (0.74, 0.014), (0, 0.022)], CO_COIN if seed % 3 else metal("#8E8C84", A.ST), 10, relief=face)


def coach_helm():
    """A tall-collared shade under a driver's hat. Nobody has ever seen who holds the reins."""
    dark = Tone("#020203", "#050506", "#000000", rough=1.0, metal=0.0, streak=0, mottle=0.05, edge=0.1)
    parts = [H.crown(COAT, CO_BLACK, [(0.20, 0.68, 0.70), (0.52, 0.66, 0.68), (0.86, 0.68, 0.70), (0.95, 0.64, 0.66), (0.96, 0.004, 0.004)], lambda c: 0.03 * (noise(c.x, c.y, 1.4, 6) - 0.5)),
             H.brim(COAT, CO_BLACK, 1.06, -0.02, 0.22, up=lambda th: 0.16 * A.window(th, 90, 24, 40) + 0.16 * A.window(th, -90, 24, 40)), H.hatband(COAT, COACH.cloth, 0.33, 0.69)]
    parts += [coin(f"BandCoin{i}", round_head(t, 0.735, 0.33), (math.sin(rad(t)), -math.cos(rad(t)), 0), 0.062, i) for i, t in enumerate(range(-150, 181, 30))]
    parts.append(limb("Shroud", [(-0.60, 0.70, 0.74), (-0.30, 0.70, 0.735), (0.20, 0.67, 0.69)], (52, 308), 2.6, us=17, vs=4, tone=COACH.cloth, rims="blr", back=True, thick=0.04, relief=lambda c: 0.045 * np.abs(np.sin(c.v * 7 + 0.9 * c.u + 0.8 * noise(c.x, c.y, 1.2, 3))) * (near(heading(c), 0) > 40)))
    # no face and no eyes: only the dark between hat and collar
    return parts + [limb("Hollow", [(-0.62, 0.62, 0.66), (0.0, 0.645, 0.675), (0.24, 0.64, 0.67)], (-80, 80), 2.6, us=7, vs=3, tone=dark, rims="")]


def coach_torso():
    """The long green driving coat, three capes deep; the Path itself runs down the front in coins."""
    parts = [H.core(COAT, "double"), H.stand(COAT, 1.24, 40, CO_GREEN)]
    for i, (foot, wide) in enumerate(((-0.02, 0.02), (0.24, 0.045), (0.48, 0.07))):
        parts.append(limb(f"Cape{i}", [(foot, 1.045 + wide, 0.67 + wide), (max(foot + 0.12, 0.58), 1.04 + wide * 0.8, 0.665 + wide * 0.8), (0.76, 1.0, 0.62), (0.88, 0.76, 0.52)], (20, 340), 5, us=17, vs=4, tone=CO_GREEN, rims="blr", back=True, thick=0.04, relief=lambda c: groove(c.eb - 0.066, 0.012, 0.009) + 0.030 * (noise(c.x * 0.8, c.y * 0.4, 2.0, 6) - 0.5), layers=lambda c, h: [(smooth(0.052, 0.044, c.eb), CO_COIN)]))
    seed = 0
    for i, z in enumerate(np.arange(0.62, -1.20, -0.105)):
        for x in ((-0.055, 0.055) if i % 2 else (0.0,)):
            parts.append(coin(f"Path{i}{x > 0}", (x + 0.02 * math.sin(i * 1.9), -0.655, z), (0, -1, 0.05), 0.062 if i % 2 else 0.072, seed))
            seed += 1
    parts += H.buttons(COAT, (-0.42, 0.42), (-0.12, -0.34), 0.06) + H.belt(COAT)[:1]
    # the reins looped at the hip
    parts += [roll(f"Rein{i}", [(-0.62, -0.68, -0.58), (-0.80 - 0.03 * i, -0.70, -0.88 - 0.05 * i), (-0.60, -0.74, -1.10 - 0.07 * i), (-0.42 + 0.03 * i, -0.71, -0.86), (-0.58, -0.68, -0.58)], 0.024, CO_BLACK, us=10, sides=5) for i in range(2)]
    return parts + stone(COACH, (0, -0.72, 0.68), (0, -1, 0.1), 0.095)


def coach_pauldron():
    parts = [H.arm(COAT), H.cap(COAT, CO_GREEN)]
    for i, (foot, r) in enumerate(((-0.18, 0.725), (0.08, 0.742), (0.32, 0.758))):
        parts.append(limb(f"Cape{i}", [(foot, r, r - 0.01), (0.46, 0.70 + 0.017 * i, 0.69 + 0.017 * i), (0.68, 0.57 + 0.017 * i, 0.57 + 0.017 * i), (0.82 + 0.012 * i, 0.28, 0.28), (0.86 + 0.014 * i, 0.004, 0.004)], FULL, 3.4, us=17, vs=5, tone=CO_GREEN, rims="b", back=True, thick=0.04, low=lambda th: 0.42 * A.window(th, -90, 38, 24), relief=lambda c: groove(c.eb - 0.066, 0.012, 0.009) + 0.03 * (noise(c.x, c.y, 1.3, 3) - 0.5), layers=lambda c, h: [(smooth(0.052, 0.044, c.eb), CO_COIN)]))
    return parts


def coach_bracer():
    parts = H.cuffed(COAT, 0.46, 0)
    return parts + [coin(f"CuffCoin{i}", (0.65, 0, -0.32 + 0.15 * i), (1, 0, 0), 0.06, i) for i in range(3)]


# ===================================================================================== the unnamed king of Lumengard
KI_SILVER, KI_GOLD, KI_CLOTH, KI_LEAF = metal("#A9ADB4", A.ST, light="#F0F3F6", dark="#4A505C"), metal("#C09A4A", N.GO), replace(cloth("#C9C6BC"), streak=0, mottle=0.06), metal("#8FA9A0", A.ST, light="#D8EAE2", dark="#3A4C48")
KING = look(KI_SILVER, KI_SILVER, KI_GOLD, KI_CLOTH, leather("#7A6A54"), "leaf", lambda c: C_vein(c) + border(c, 0.030, 0.016, 0.011)[0], 12)


def filigree(c, w=0.30):
    """Elven branchwork: long curling stems with a leaf at every turn."""
    x, y = ((c.x / w) % 1 - 0.5) * w, c.y % (w * 1.4)
    stem = np.abs(x - 0.24 * w * np.sin(y / (w * 1.4) * 2 * math.pi))
    curl = np.minimum(np.abs(whorl(x, y, -0.14 * w, w * 1.05, 0.24 * w, 1.3)), np.abs(whorl(x, y, 0.14 * w, w * 0.35, 0.24 * w, 1.3)))
    return 0.75 * smooth(0.012, 0.004, np.minimum(stem, curl))


def king_helm():
    """A crown whose name has been cut away. The face beneath it is at peace."""
    serene = ((0.11, -0.055, 0.008), (0.28, -0.078, 0.016), (0.47, -0.045, 0.008))
    scar = lambda a, z: smooth(0.010, 0.004, np.min([np.abs(((z + a * 0.5) / 0.05) % 1 - 0.5) * 0.05], axis=0)) * (a < 0.12) * (z > 0.06)
    parts = G.skull(KI_SILVER, lambda c: 0.018 * filigree(c), layers=lambda c, h: [(filigree(c), KI_GOLD)]) + G.face(KI_SILVER, serene, None, lambda a, z: scar(a, z) + smooth(0.010, 0.004, np.maximum(np.abs(z + 0.45 - 0.5 * a * a), a - 0.10)), rim=KI_GOLD, lip=0.006)
    for s in (-1, 1):  # branches rising from the temples and closing behind the head
        parts += [horn(f"Branch{s}{i}", [round_head(s * t, 0.73, 0.16), round_head(s * (t + 12), 0.80, 0.42 + 0.06 * i), round_head(s * (t + 34), 0.78, 0.74 + 0.10 * i), round_head(s * (t + 50), 0.66, 0.98 + 0.12 * i)], 0.052, KI_GOLD, 8, 6) for i, t in enumerate((40, 74, 108))]
        parts += [shard(f"Leaf{s}{i}{k}", round_head(s * (t + 14 * k + 6), 0.80, 0.34 + 0.20 * k + 0.05 * i), round_head(s * (t + 14 * k - 10), 0.88, 0.54 + 0.20 * k + 0.05 * i), 0.13, KI_LEAF, (s * math.sin(rad(t)), -math.cos(rad(t)), 0.1), thick=0.025, us=3, rims="btlr", back=True) for i, t in enumerate((40, 74, 108)) for k in (0, 1, 2)]
    return parts + [G.ring("Crown", KI_GOLD, 0.19, 0.055, relief=lambda c: 0.012 * np.sin(c.x * 40))] + [plate(KING, "BrowLeaf", [(0.14, 0.72, 0.77), (0.42, 0.74, 0.79), (0.78, 0.58, 0.63)], 0, 17, "leaf", KI_GOLD, n=2.6, us=5, belly=0.04, thick=0.04, rims="btlr")] + stone(KING, (0, -0.83, 0.30), (0, -1, 0.05), 0.075)


def king_torso():
    parts = G.robe(KING, G.folds(18, 0.04), KI_CLOTH, collar=False, top=shade(KI_CLOTH, 0.35))
    parts.append(G.shell(KI_SILVER, lambda c: 0.020 * filigree(c) + border(c, 0.05, 0.03, 0.015, "bt")[0] + 0.05 * smooth(0.05, 0.0, np.abs(c.P[..., 0])) * (c.P[..., 1] < 0), lambda c, h: [(np.maximum(filigree(c) * 0.9, G.rim_of(c, 0.05, sides="bt")), KI_GOLD)], low=lambda th: -0.20 * np.clip(1 - near(th, 0) / 50, 0, 1) - 0.12 * np.clip(1 - near(th, 180) / 50, 0, 1), keel=0.09))
    for s in (-1, 1):
        for i, (x, z, tx, tz) in enumerate(((0.10, 0.02, 0.66, 0.58), (0.10, -0.10, 0.80, 0.26), (0.10, -0.22, 0.72, -0.08))):
            parts.append(shard(f"Wing{s}{i}", (s * x, -0.80, z), (s * tx, -0.70 - 0.02 * i, tz), 0.20, KI_LEAF, (0, -1, 0), thick=0.035, belly=0.45, us=5, vs=(0, 0.3, 0.65, 1), rims="btlr", back=True, relief=C_vein, layers=lambda c, h: [(smooth(0.016, 0.010, c.e), KI_GOLD)]))
    parts += [disc("Peace", (0, -0.81, 0.04), (0, -1, 0), 0.20, [(1, -0.03), (0.95, 0.045), (0.7, 0.05), (0, 0.04)], KI_GOLD, 12, relief=lambda c: 0.016 * np.abs(np.sin(c.u * math.pi * 12)))] + stone(KING, (0, -0.86, 0.04), (0, -1, 0), 0.10, 1.2)
    parts += [plate(KING, f"Fauld{t}", [(-1.16, 1.06, 0.70), (-0.84, 1.05, 0.69), (-0.56, 1.02, 0.63)], t, 21, "leaf", n=5, belly=0.04) for t in (-90, -40, 40, 90)]
    return parts + G.belt(KI_GOLD, KI_GOLD, clasp=False, relief=lambda c: 0.016 * np.sin(c.x * 30 + c.v * 5))


def king_pauldron():
    parts = [G.arm(KI_CLOTH, G.folds(12, 0.04)), G.fall(KI_CLOTH, KI_GOLD, -0.46, 0.76, 13), G.dome(KI_SILVER, edged(lambda c: 0.018 * filigree(c), sides="b"), lambda c, h: [(np.maximum(filigree(c), G.rim_of(c, sides="b")), KI_GOLD)])]
    for i, (t, foot) in enumerate(((22, 0.06), (56, -0.14), (90, -0.24), (124, -0.14), (158, 0.06))):
        parts.append(plate(KING, f"Leaf{i}", [(foot, 0.77, 0.75), (0.34, 0.785, 0.765), (0.81, 0.38, 0.38)], t, 25, "leaf", KI_LEAF if i % 2 else KI_SILVER, n=3.2, us=7, belly=0.06, thick=0.045, layers=lambda c, h: [(smooth(0.016, 0.010, c.e), KI_GOLD)]))
    return parts


def king_bracer():
    return [G.bell(KI_CLOTH, KI_GOLD, 0.80, 13)] + G.low_sleeve(shade(KI_CLOTH, 0.8), G.folds(12, 0.03)) + [plate(KING, "Guard", [(-0.44, 0.60, 0.60), (-0.10, 0.70, 0.70), (0.44, 0.63, 0.63)], 90, 40, "leaf", n=5, us=7, belly=0.05), limb("Cuff", [(-0.50, 0.58, 0.58), (-0.42, 0.60, 0.60), (-0.34, 0.58, 0.58)], FULL, 5.5, us=A.BOX, vs=3, tone=KI_GOLD, rims="bt", thick=0.035)]


def king_greave():
    return G.greave(KI_SILVER, edged(lambda c: 0.016 * filigree(c), sides="bt"), lambda c, h: [(np.maximum(filigree(c), G.rim_of(c, sides="bt")), KI_GOLD)], KI_CLOTH) + [shard(f"KneeLeaf{i}", (0.0, -0.66, 0.36), (x, -0.70, z), w, KI_LEAF, (0, -1, 0), thick=0.035, belly=0.45, us=5, vs=(0, 0.3, 0.65, 1), rims="btlr", back=True, relief=C_vein, layers=lambda c, h: [(smooth(0.016, 0.010, c.e), KI_GOLD)]) for i, (x, z, w) in enumerate(((-0.40, 0.74, 0.24), (0.40, 0.74, 0.24), (0.0, 0.98, 0.30)))]


# ===================================================================================== the dragons of the Colum
DR_SCALE, DR_BELLY, DR_HORN = metal("#5A2C22", A.ST, metal=0.25, rough=0.38, light="#C8764A", dark="#1E0C0A"), Tone("#A8895C", "#E0C896", "#4A3620", rough=0.5, metal=0.0, streak=0.04, mottle=0.12, shine=0.1, edge=0.6), Tone("#3A302C", "#B8A48C", "#120E0C", rough=0.45, metal=0.0, streak=0.12, mottle=0.12, shine=0.15, edge=0.7)
DRAGON = look(DR_SCALE, DR_SCALE, DR_HORN, cloth("#3E2A22"), leather("#33241E"), "lancet", lambda c: hide_scales(c), 6)


def hide_scales(c, w=0.26, h=0.13):
    """Keeled scales, each with a ridge, the pointed foot over the next."""
    best, keel = np.zeros_like(c.x), 0
    for k in (0.0, 0.5):
        y = c.y / (2 * h) + k
        ly, lx = (y % 1) * 2 * h, np.abs(((c.x / w + k) % 1) - 0.5) * w
        foot = lx * 0.95
        best = np.maximum(best, np.where(ly > foot, (1 - 0.8 * (ly - foot) / (2 * h)) * (0.72 + 0.28 * smooth(0.03, 0.0, lx)), 0) * smooth(0, 0.012, ly - foot))
    c.s = best
    return 0.055 * best


SCALED = lambda c, h: [(0.55 * smooth(0.80, 1.0, c.s), DR_HORN), (0.65 * smooth(0.40, 0.10, c.s), Tone("#1A0C0A", "#3A1C14", "#0A0504", rough=0.7, metal=0.0, streak=0, mottle=0))]


small_scales = lambda c: 0.55 * hide_scales(c, 0.17, 0.085)  # the soft skin under the great scales


def dragon_helm():
    """Made from what a dragon of the Colum let fall in a century of sleep: brow, horns and jaw."""
    parts = G.skull(DR_SCALE, hide_scales, layers=SCALED)
    fangs = lambda a, z: smooth(0.010, 0.0, z + 0.36 - 0.085 * (2 * np.abs(((a / 0.13) % 1) - 0.5)) + 0.06 * a) * (z > -0.47) * (a < 0.47)
    parts += G.face(DR_SCALE, ((0.09, -0.075, 0.012), (0.28, -0.045, 0.036), (0.50, 0.040, 0.012)), lambda a, z, c: hide_scales(c, 0.20, 0.10) * 0.6 * (z > -0.24) + 0.055 * smooth(0.07, 0.0, np.abs(z - 0.045 - 0.13 * a)), lambda a, z: smooth(-0.27, -0.29, z) * smooth(-0.49, -0.47, z) * (a < 0.48) * (1 - fangs(a, z)), rim=DR_HORN, nose=0.05)
    for s in (-1, 1):
        parts.append(horn(f"Great{s}", [(s * 0.46, -0.40, 0.52), (s * 0.66, -0.06, 0.78), (s * 0.72, 0.44, 0.90), (s * 0.60, 0.92, 0.86), (s * 0.50, 1.16, 0.98)], 0.135, DR_HORN, 12, 8, relief=lambda c: 0.020 * np.abs(np.sin(c.y * 24)) * smooth(1.0, 0.5, c.v)))
        parts += [horn(f"Jaw{s}{i}", [(s * 0.70, -0.16 + 0.24 * i, -0.18 + 0.15 * i), (s * 0.86, 0.06 + 0.24 * i, -0.18 + 0.17 * i), (s * 0.92, 0.30 + 0.24 * i, -0.10 + 0.17 * i)], 0.060, DR_HORN, 6, 7) for i in range(2)]
    parts += [shard(f"Ridge{i}", (0, y - 0.10, z), (0, y + 0.16, z + 0.19), 0.24, DR_HORN, (0.99, 0, 0.1), thick=0.05, belly=0.3, back=True) for i, (y, z) in enumerate(((-0.40, 0.68), (-0.12, 0.82), (0.18, 0.82), (0.46, 0.66), (0.62, 0.40)))]
    return parts + stone(DRAGON, (0, -0.79, 0.27), (0, -1, 0.15), 0.075)


def dragon_torso():
    """Belly plates before, keeled scale on the flanks; the spine behind is cloth (SpineCape)."""
    front = lambda c: smooth(0.47, 0.43, np.abs(c.P[..., 0]) + 0.18 * np.clip(-c.P[..., 2], 0, 1)) * (c.P[..., 1] < 0)

    def relief(c):
        c.front = front(c)
        k = ((c.P[..., 2] + 0.10 * np.abs(c.P[..., 0])) / 0.17) % 1
        return hide_scales(c) * (1 - c.front) + c.front * (0.050 * (1 - k) + 0.015) + border(c, 0.045, 0.02, 0.014, "bt")[0]
    parts = G.robe(DRAGON, small_scales, layers=SCALED) + [G.shell(DR_SCALE, relief, lambda c, h: [(m * (1 - c.front), t) for m, t in SCALED(c, h)] + [(c.front, DR_BELLY)], keel=0.07)]
    parts += [horn(f"Rib{s}{i}", [(s * 0.96, 0.10, z), (s * 0.94, -0.52, z - 0.02), (s * 0.66, -0.76, z - 0.07), (s * 0.44, -0.80, z - 0.13)], 0.060, DR_HORN, 8, 6) for s in (-1, 1) for i, z in enumerate((0.50, 0.24, -0.02))]
    parts += stone(DRAGON, (0, -0.80, 0.32), (0, -1, 0), 0.13, 1.3) + [plate(DRAGON, f"Hip{t}", [(-1.16, 1.06, 0.70), (-0.84, 1.05, 0.69), (-0.56, 1.02, 0.63)], t, 24, "lancet", n=5, belly=0.05, layers=SCALED) for t in (-136, -84, 84, 136, 180)]
    return parts + G.belt(DRAGON.leather, DR_HORN, segs=6)


def dragon_pauldron():
    parts = [G.arm(DRAGON.cloth, small_scales, SCALED), G.dome(DR_SCALE, hide_scales, SCALED)] + G.lames(DR_SCALE, ((-0.32, 0.75, 0.36), (-0.08, 0.765, 0.36)), hide_scales, SCALED, low=lambda th: -0.10 * np.abs(np.cos(np.radians(np.asarray(th) - 90) * 3)))
    return parts + [horn(f"Horn{i}", [(0.52 * math.sin(rad(t)), -0.52 * math.cos(rad(t)), 0.66), (0.78 * math.sin(rad(t)), -0.78 * math.cos(rad(t)), 0.80), (0.98 * math.sin(rad(t)), -0.90 * math.cos(rad(t)), h)], r, DR_HORN, 7, 8, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 30))) for i, (t, h, r) in enumerate(((50, 0.98, 0.080), (92, 1.12, 0.105), (134, 0.98, 0.080)))]


def dragon_bracer():
    return G.low_sleeve(DRAGON.cloth, small_scales, SCALED) + [G.vambrace(DR_SCALE, hide_scales, SCALED)] + [horn(f"Spur{i}", [(0.60, 0.05, z), (0.74, 0.16, z + 0.05), (0.80, 0.34, z + 0.14)], 0.055, DR_HORN, 5, 6) for i, z in enumerate((-0.20, 0.10, 0.38))]


def dragon_glove():
    """Claws on the knuckles."""
    return G.gauntlet(DRAGON) + [horn(f"Claw{i}", [(0.54, y, -0.02), (0.66, y, -0.10), (0.65, y, -0.24)], 0.050, DR_HORN, 5, 6) for i, y in enumerate((-0.32, -0.11, 0.11, 0.32))]


def dragon_greave():
    return G.greave(DR_SCALE, hide_scales, SCALED, DRAGON.cloth) + [horn("KneeHorn", [(0, -0.56, 0.52), (0, -0.78, 0.56), (0, -0.90, 0.72), (0, -0.88, 0.90)], 0.125, DR_HORN, 9, 8, relief=lambda c: 0.014 * np.abs(np.sin(c.y * 26)) * smooth(1.0, 0.5, c.v))]


# =====================================================================================
SOURCES = {  # set: (name in the game, the sourcebook's entry, colours of its cloth, what the item says)
    "Uruk": ("Regalia of Uruk", "Book III, Gilgamesh", [("TuftedSkirt", "#FFFFFF"), ("WovenCape", "#FFFFFF")], "The horned cap and lapis scale of the king who united the Unug. No golden age since has matched his."),
    "Thane": ("Plate of the Long Grudge", "Book II, Thane", [("MendedSkirt", "#FFFFFF"), ("ArmCloakMended", "#FFFFFF")], "An honourable warrior's plate under rust and broken chain. The book on the belt is borrowed and will be brought back."),
    "Mourner": ("Mourner of the Wastes", "Book II, The Aspect of Ash", [("CinderRobe", "#FFFFFF"), ("LeafCape", "#FFFFFF"), ("ArmCloakAsh", "#FFFFFF")], "Leaves of a jungle that is gone. You will remember the words, and not the face."),
    "Ledger": ("The Appointed Hour", "Book II, Thanatos", [("RuledRobe", "#FFFFFF"), ("RuledCape", "#FFFFFF")], "Every line on the page is closed but one. The one who wears it is never early."),
    "Tide": ("The Drowning Light", "Book II, Thalasys", [("FinRobe", "#FFFFFF"), ("FinCape", "#FFFFFF")], "Scale, coral and pearl, given to those who came to the deep with respect."),
    "FirstFlame": ("Vestments of the First Flame", "Book II, Agni; Book IX, Lumengard", [("EmberRobe", "#FFFFFF"), ("FlameCape", "#FFFFFF")], "Worn by the priests who tend the First Flame. Few have ever walked into it. The hem is always warm."),
    "BornBetween": ("Born Between", "Book II, Hadad", [("ClaimedSkirt", "#FFFFFF"), ("ClaimedCape", "#FFFFFF")], "One shoulder is claimed by the sea, the other by the wild. The storm has accepted neither."),
    "Noctyr": ("The Crimson King's Harness", "Book IV, The Age of the Crimson King", [("ArcadeRobe", "#FFFFFF"), ("WindowCape", "#FFFFFF")], "Black plate raised like a cathedral. A continent learned to look down when it passed."),
    "Nailwarden": ("Nail-Warden", "Book VIII, The Giants of the Nails", [("NailedHide", "#FFFFFF")], "Iron cut down from a giant's coat. Strike it, listen, and you will know whether the Nails have moved."),
    "OdinUnit": ("Odin-Unit", "Book VIII, The Aesir and the Vanir", [("PorcelainSkirt", "#FFFFFF"), ("StrapCape", "#FFFFFF")], "Built towards perfect form for its own sake. The gold marks where it met something better."),
    "Coachman": ("Coachman of the Way", "Book II, The Warden of the Way; Book X, Ringbearers and the Carriage", [("BoxCoat", "#FFFFFF")], "Bottle green, cut for long roads and bad weather. The coins on it are worn smooth, every one."),
    "UnnamedKing": ("The Unnamed King", "Book VI, Awen Divarvel", [("TwigRobe", "#FFFFFF"), ("TrainCape", "#FFFFFF")], "Elven silver from the city that no longer says his name. The name on the crown has been sanded away."),
    "Wyrmscale": ("Shed Scale of the Colum", "Book XI, Dragons", [("ShedSkirt", "#FFFFFF"), ("SpineCape", "#FFFFFF"), ("ArmCloakWing", "#FFFFFF")], "Nobody took it from a dragon. A dragon turned over in its sleep, and somebody was brave enough to pick up what fell."),
}
_robe_glove = lambda m: G.soft_glove(m.leather, shade(m.leather, 0.72))
_plate = lambda m, sole: G.shoe(m.leather, plates=sole)
BUILDERS = {
    "Uruk": dict(Helm=uruk_helm, Torso=uruk_torso, Pauldron=uruk_pauldron, Bracer=uruk_bracer, Glove=lambda: G.gauntlet(URUK), Cuisse=lambda: G.thigh(UR_IVORY, G.folds(12, 0.03)), Greave=uruk_greave, Boot=lambda: _plate(URUK, UR_GOLD)),
    "Thane": dict(Helm=thane_helm, Torso=thane_torso, Pauldron=thane_pauldron, Bracer=thane_bracer, Glove=lambda: G.gauntlet(THANE), Cuisse=lambda: G.thigh(TH_BROWN, G.folds(10, 0.04)), Greave=thane_greave, Boot=lambda: _plate(THANE, TH_IRON)),
    "Mourner": dict(Helm=ash_helm, Torso=ash_torso, Pauldron=ash_pauldron, Bracer=ash_bracer, Glove=lambda: _robe_glove(MOURNER), Cuisse=lambda: G.thigh(shade(AS_GREY, 0.7), G.folds(10, 0.04)), Greave=ash_greave, Boot=lambda: G.shoe(MOURNER.leather)),
    "Ledger": dict(Helm=death_helm, Torso=death_torso, Pauldron=death_pauldron, Bracer=death_bracer, Glove=lambda: _robe_glove(LEDGER), Cuisse=lambda: G.thigh(DE_BLACK, G.folds(12, 0.03)), Greave=lambda: G.wraps(shade(DE_BLACK, 0.8)) + [plate(LEDGER, "Shin", [(-0.50, 0.59, 0.61), (0.10, 0.60, 0.63), (0.80, 0.585, 0.62)], 0, 26, "lancet", tone=DE_SILVER, n=4.5, us=7, belly=0.06, relief=lambda c: border(c, 0.03, 0.014, 0.010)[0] - 0.008 * lines(c, 0.09), layers=lambda c, h: [(lines(c, 0.09), A.BLACK)])], Boot=lambda: G.shoe(LEDGER.leather)),
    "Tide": dict(Helm=sea_helm, Torso=sea_torso, Pauldron=sea_pauldron, Bracer=sea_bracer, Glove=lambda: G.gauntlet(TIDE), Cuisse=lambda: G.thigh(SEA_DEEP, G.folds(12, 0.03)), Greave=sea_greave, Boot=lambda: _plate(TIDE, SEA_SHELL)),
    "FirstFlame": dict(Helm=flame_helm, Torso=flame_torso, Pauldron=flame_pauldron, Bracer=flame_bracer, Glove=lambda: _robe_glove(FLAME), Cuisse=lambda: G.thigh(shade(FL_WHITE, 0.8), G.folds(12, 0.03)), Greave=flame_greave, Boot=lambda: G.shoe(FLAME.leather)),
    "BornBetween": dict(Helm=storm_helm, Torso=storm_torso, Pauldron=storm_pauldron, PauldronL=lambda: storm_pauldron(True), Bracer=storm_bracer, Glove=lambda: G.gauntlet(STORM), Cuisse=lambda: G.thigh(STORM.cloth, G.folds(12, 0.03)), Greave=storm_greave, Boot=lambda: _plate(STORM, ST_CLOUD)),
    "Noctyr": dict(Helm=noctyr_helm, Torso=noctyr_torso, Pauldron=noctyr_pauldron, Bracer=noctyr_bracer, Glove=lambda: G.gauntlet(NOCTYR), Cuisse=lambda: G.thigh(NOCTYR.cloth, G.folds(12, 0.03)), Greave=noctyr_greave, Boot=lambda: _plate(NOCTYR, NO_BLACK)),
    "Nailwarden": dict(Helm=nails_helm, Torso=nails_torso, Pauldron=nails_pauldron, Bracer=nails_bracer, Glove=lambda: G.gauntlet(NAILS), Cuisse=lambda: G.thigh(NAILS.cloth, giant_hide), Greave=nails_greave, Boot=lambda: _plate(NAILS, NA_IRON)),
    "OdinUnit": dict(Helm=unit_helm, Torso=unit_torso, Pauldron=unit_pauldron, PauldronL=unit_trophy, Bracer=unit_bracer, Glove=unit_glove, Cuisse=lambda: G.thigh(OD_GRAPH, ribbed), Greave=unit_greave, Boot=lambda: _plate(UNIT, OD_WHITE)),
    "Coachman": dict(Helm=coach_helm, Torso=coach_torso, Pauldron=coach_pauldron, Bracer=coach_bracer, Glove=lambda: H.gloves(COAT), Cuisse=lambda: H.breeches(replace(COAT, lining=cloth("#3A3630"))), Greave=lambda: H.tall_boot(COAT, 3), Boot=lambda: H.shoes(COAT)),
    "UnnamedKing": dict(Helm=king_helm, Torso=king_torso, Pauldron=king_pauldron, Bracer=king_bracer, Glove=lambda: _robe_glove(KING), Cuisse=lambda: G.thigh(KI_CLOTH, G.folds(12, 0.03)), Greave=king_greave, Boot=lambda: _plate(KING, KI_SILVER)),
    "Wyrmscale": dict(Helm=dragon_helm, Torso=dragon_torso, Pauldron=dragon_pauldron, Bracer=dragon_bracer, Glove=dragon_glove, Cuisse=lambda: G.thigh(DRAGON.cloth, small_scales, SCALED), Greave=dragon_greave, Boot=lambda: _plate(DRAGON, DR_SCALE)),
}
DRAPES = {name: row[2] for name, row in SOURCES.items()}
HINGES = {name + "Helm": A.hinge(0.14) for name in BUILDERS if name != "Coachman"}
G.seated(BUILDERS, DRAPES, ("FirstFlame",))  # its mantle already covers the cape's top
_T = S.tables(BUILDERS, DRAPES)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
PACKED = ("Uruk", "Thane", "Mourner", "Ledger")  # packed before the triangle count was cut: their files stay as the user approved them
ITEMS = {name: build if name.startswith(PACKED) else K.thrift(build) for name, build in ITEMS.items()}
