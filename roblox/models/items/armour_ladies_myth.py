"""The legends, the female versions, second part: the Drowning Light, the First Flame, Born Between, the Crimson King's Harness.

Purpose: as armour_ladies_legend.py; the stories stay, the cuts are her own.
Drowning Light = a battledress of sea scales whose skirt opens like overlapping fins, edged with pearls; fins sweep back from her temples.
First Flame = a processional robe under a tall stole, the hem cut as rising fire; her headdress is one tall flame, standing still.
Born Between = two halves: a breaking wave and a long fall of blue cloth on her left, leaves and leaf armour on her right, gold lightning between.
Crimson King's Harness = black plate drawn like a cathedral: a crown of open arches, a pointed collar, a ribbed skirt like buttresses.
Dependencies: armour_legend.py (tones and motifs), armour_ladies_legend.py and armour_ladies_hunt.py (shared shapes), lady_kit.py, panel_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN, EARS_ONLY (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np
from scipy.interpolate import PchipInterpolator

import armour_head_fit
import armour_cuts as Q
import armour_ladies_hunt as L
import armour_ladies_legend as E
import armour_lady_helms as W
import armour_legend as G
import armour_mithral as M
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_ladies_legend import arm_plate, body, cap, forearm, rad, shin, shoes
from armour_regalia import edged, shingle
from armour_smith import FULL, border, near
from plate import disc, groove, limb, noise, ridge, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
SNUG = Y.SNUG
rim_of = lambda c, wide=0.036, sides="bt": smooth(wide + 0.004, wide - 0.004, np.min([getattr(c, {"b": "eb", "t": "et", "l": "es", "r": "es"}[k]) for k in sides], axis=0))


def out_at(t, up=0.0):
    return (math.sin(rad(t)), -math.cos(rad(t)), up)


# ===================================================================================== the Drowning Light
SHELL, DEEP, CORAL, PEARL = G.SEA_SHELL, G.SEA_DEEP, G.SEA_CORAL, G.SEA_PEARL
NACRE = replace(PEARL, base="#C9DAD8", light="#FFFFFF", dark="#6E8E96")


def scales(c, w=0.155, h=0.080):
    c.s = shingle(c, w, h)
    return 0.032 * c.s


FISH = lambda c, h: [(0.75 * smooth(0.84, 0.97, c.s), NACRE), (0.55 * smooth(0.40, 0.12, c.s), DEEP)]


def pearls(name, pts, r=0.038, step=0.085, us=None):
    r, step = r * 1.12, step * 1.35  # few and round: every pearl costs twenty triangles
    long = sum(math.dist(a, b) for a, b in zip(pts, pts[1:]))
    n = max(3, round(long / step))
    return roll(name, pts, lambda u: r * (0.45 + 0.55 * np.abs(np.sin(np.pi * n * np.asarray(u)))), PEARL, us=us or 2 * n + 1, sides=5)


def fin(name, root, spread, centre, tone=SHELL, ribs=6, out=(0, 0, 1), edge=0.10):
    """A fan of skin between ribs. spread = the ribs' tips in order; every rib runs from `root`."""
    o = np.array(root, float)
    tips = np.array(spread, float)
    f = K.PchipInterpolator(np.linspace(0, 1, len(tips)), tips)

    def base(u, v):
        scoop = 1 - edge * (0.5 - 0.5 * np.cos(2 * np.pi * ribs * u))  # the skin hangs in between the ribs
        q = o + (f(u) - o) * (v * scoop)[..., None]
        return q + np.array(out, float) * (centre * np.sin(np.pi * np.clip(v, 0, 1)))[..., None]
    bone = lambda c: 0.5 + 0.5 * np.cos(2 * np.pi * ribs * c.u)
    return K.surface(name, base, np.linspace(0, 1, 2 * ribs + 1), [0.06, 0.4, 0.75, 1], tone, rims="btlr", back=True, thick=0.03, relief=lambda c: 0.026 * smooth(0.80, 0.97, bone(c)), layers=lambda c, h: [(0.85 * smooth(0.80, 0.95, bone(c)), NACRE), (0.6 * smooth(0.55, 0.0, c.v), DEEP)])


def _draw(q, by, back):
    t = np.degrees(np.arctan2(np.abs(q[..., 0]), -(q[..., 1] - SNUG[1])))
    return by * smooth(20, 75, t) + back * smooth(105, 165, t)


def drawn_in(parts, by=0.070, back=0.055):
    """Headgear pulled in beside and behind the head, where the hair is thinner than W.skin()."""
    for part in parts:
        part.moves.append(lambda q: q - np.stack([q[..., 0], q[..., 1] - SNUG[1], 0 * q[..., 2]], -1) * _draw(q, by, back)[..., None])
    return parts


def tide_helm():
    """Fins of scale sweep back from her temples, a small fan shell on the brow between ropes of pearls, coral growing from one side. Her hair is free."""
    parts = []
    dip = lambda t: 0.330 - 0.10 * float(smooth(60, 170, near(np.array(float(t)), 0)))
    parts.append(limb("Diadem", [(0.255, 0.780, 0.722), (0.305, 0.795, 0.737), (0.350, 0.782, 0.726)], FULL, 2.2, us=21, vs=3, tone=SHELL, at=SNUG, rims="bt", back=True, thick=0.035, low=Y.nape(0.08), high=lambda th: Y.nape(0.08)(th) + 0.10 * np.clip(1 - near(th, 0) / 30, 0, 1) ** 1.4, relief=lambda c: border(c, 0.016, 0.010, 0.008, "bt")[0], layers=lambda c, h: [(rim_of(c, 0.018), PEARL)]))
    shell = Q.shade(PEARL, 1.0)
    ray = lambda c: 0.030 * np.abs(np.cos((c.u - 0.5) * math.pi * 7)) * smooth(0.0, 0.35, c.v)
    o = np.array(W.skin(0, 0.275, 0.030))

    def fan(u, v):
        a = (u - 0.5) * rad(150)
        r = 0.255 * v * (1 + 0.05 * np.abs(np.cos((u - 0.5) * math.pi * 7)))
        y = -0.045 * np.sin(np.pi * np.clip(v, 0, 1)) + 0.055 * v * v
        return o + np.stack([np.sin(a) * r, y, np.cos(a) * r], -1)
    parts += [K.surface("Shell", fan, 15, [0.05, 0.4, 0.75, 1], shell, rims="btlr", back=True, thick=0.035, relief=ray, layers=lambda c, h: [(0.5 * smooth(0.4, 0.9, np.sin(c.v * 20)), SHELL)]), disc("Drop", tuple(o + (0, -0.036, 0.005)), (0, -1, 0), 0.062, [(1, -0.02), (0.75, 0.026), (0, 0.040)], A.GEM, 10)]
    for s in (-1, 1):
        root = W.skin(s * 72, 0.22, 0.03)
        tips = [(s * 1.10, 0.10, 0.86), (s * 1.30, 0.30, 0.70), (s * 1.42, 0.52, 0.46), (s * 1.40, 0.66, 0.18), (s * 1.24, 0.72, -0.10), (s * 1.02, 0.66, -0.30)]
        parts.append(fin(f"Fin{s}", tuple(root), tips, 0.07 * s, SHELL, 6, (1, -0.4, 0)))
        parts.append(fin(f"FinLow{s}", tuple(root + (0, 0.02, -0.10)), [(s * 1.12, 0.16, 0.40), (s * 1.18, 0.32, 0.20), (s * 1.12, 0.42, -0.02), (s * 0.98, 0.44, -0.18)], 0.11 * s, NACRE, 4, (1, -0.4, 0)))
        parts.append(disc(f"Hinge{s}", tuple(root + np.array((s * 0.04, -0.03, 0))), (s, -0.45, 0), 0.115, [(1, -0.04), (0.92, 0.030), (0.70, 0.030), (0.55, 0.050), (0, 0.075)], PEARL, 12))
        for i, (z, drop) in enumerate(((0.36, 0.10), (0.34, 0.24))):  # ropes of pearls hang across the hair
            a, b = W.skin(s * 66, z - 0.10, 0.06), W.skin(s * 150, z - 0.16, 0.05)
            m = W.skin(s * 108, z - 0.12 - drop, 0.075)
            parts.append(pearls(f"Rope{s}{i}", [tuple(a), tuple(W.skin(s * 86, z - 0.11 - 0.75 * drop, 0.075)), tuple(m), tuple(W.skin(s * 130, z - 0.13 - 0.75 * drop, 0.07)), tuple(b)], 0.034, 0.095))
    # coral from the right temple
    a = W.skin(-50, 0.33, 0.04)
    for i, (dx, dy, dz, r) in enumerate(((-0.10, 0.02, 0.60, 0.052), (-0.28, 0.02, 0.42, 0.040), (0.10, 0.06, 0.42, 0.036))):
        tip = a + (dx, dy, dz)
        parts.append(G.horn(f"Coral{i}", [tuple(a + (0, 0.02, -0.02)), tuple(a + np.array((dx * 0.35 + 0.03, dy, dz * 0.45))), tuple(tip)], r, CORAL, 6, 6, relief=lambda c: 0.010 * noise(c.x, c.y, 14, 4)))
        if i < 2:
            m = a + np.array((dx * 0.55, dy, dz * 0.62))
            parts.append(G.horn(f"Twig{i}", [tuple(m), tuple(m + (0.09 - 0.20 * i, -0.02, 0.10)), tuple(m + (0.11 - 0.24 * i, -0.02, 0.22))], 0.026, CORAL, 4, 5))
    return drawn_in(parts)


def collar_shell(name, th, half, foot, tone, out=0.0):
    """One shell of the wide collar."""
    rows = [(foot, 0.985 + out, 0.735 + out), (0.52, 0.940 + out, 0.700 + out), (0.74, 0.760 + out, 0.620 + out)]
    ribs = 7
    return limb(name, rows, (th - half, th + half), 3.6, us=2 * ribs + 1, vs=5, tone=tone, rims="blr", back=True, thick=0.04, low=lambda t: -0.035 * np.abs(np.cos((np.asarray(t) - th) / (2 * half) * ribs * math.pi)) + 0.10 * ((np.asarray(t) - th) / half) ** 2, sides=lambda v: half * 0.55 * v ** 1.5,
                relief=lambda c: 0.028 * np.abs(np.cos((c.u - 0.5) * math.pi * ribs)) ** 0.8, layers=lambda c, h: [(0.45 * smooth(0.55, 0.95, np.sin(c.v * 18) * 0.5 + 0.5), SHELL if tone is PEARL else NACRE)])


def tide_torso():
    """Scales from throat to hip under a wide collar of shells; a rope of pearls marks the high waist."""
    parts = [Y.bodice(DEEP), Y.neck(DEEP, 0.84)]
    parts.append(L.fitted("Scales", SHELL, 0.052, -0.64, 0.78, relief=lambda c: scales(c) + border(c, 0.030, 0.014, 0.010, "b")[0], layers=lambda c, h: [*FISH(c, h), (rim_of(c, 0.032, "b"), PEARL)]))
    for i, (t, half, foot, tone, o) in enumerate(((38, 24, 0.30, SHELL, 0.0), (-38, 24, 0.30, SHELL, 0.0), (142, 24, 0.30, SHELL, 0.0), (-142, 24, 0.30, SHELL, 0.0), (0, 24, 0.16, PEARL, 0.045), (180, 24, 0.20, PEARL, 0.03))):
        s = collar_shell(f"Shell{i}", t, half, foot, tone, o)
        if t == 0:
            s.moves.append(lambda q: q - np.stack([0 * q[..., 0], 0.085 * np.exp(-((q[..., 2] - 0.20) / 0.24) ** 2), 0 * q[..., 0]], -1))  # over the breast
        parts.append(s)
    parts.append(disc("Drop", body(0, 0.60, 0.115), (0, -1, 0.25), 0.090, [(1, -0.03), (0.95, 0.030), (0.78, 0.034), (0.70, 0.020), (0, 0.070)], A.GEM, 12, layers=lambda c, h: [(smooth(0.32, 0.26, c.v), PEARL)]))
    parts += [pearls("Throat", [(0.56 * math.sin(t), -0.50 * math.cos(t) - 0.02, 0.86) for t in np.linspace(-math.pi, math.pi, 13)], 0.040, 0.10)]
    for i, z in enumerate((-0.42, -0.60)):
        ring = Y.roll_round(f"Waist{i}", z, 0.085 + 0.01 * i, 0.040, PEARL, us=41, relief=lambda c: 0.0 * c.x)
        parts.append(ring)
    parts.append(Y.ring("Belt", -0.575, 0.140, 0.072, CORAL, lip=0.0, rims="bt", back=True, thick=0.04, relief=lambda c: 0.018 * np.abs(np.sin(c.u * math.pi * 40 + 6 * c.v))))
    for s in (-1, 1):  # pearls loop over the hips
        parts.append(pearls(f"Loop{s}", [body(s * 0.10, -0.60, 0.13), body(s * 0.30, -0.80, 0.17), body(s * 0.60, -0.82, 0.17), body(s * 0.84, -0.62, 0.13)], 0.036, 0.10))
    return parts + [Y.yoke(DEEP), G.scallop("Clasp", [(-0.68, 1.0, 0.690), (-0.54, 1.0, 0.700), (-0.36, 0.98, 0.670)], 0, 15, PEARL, 5, 5)]


def tide_arm(left=False):
    fold = lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 12 + 0.8 * np.sin(c.v * 4)))

    def shell(name, rows, tone, half, ribs):
        return limb(name, rows, (90 - half, 90 + half), 4, us=2 * ribs + 1, vs=5, tone=tone, rims="blr", back=True, thick=0.045, low=lambda t: -0.040 * np.abs(np.cos((np.asarray(t) - 90) / (2 * half) * ribs * math.pi)) + 0.10 * (near(t, 90) / half) ** 2, sides=lambda v: half * 0.40 * v ** 1.6,
                    relief=lambda c: 0.030 * np.abs(np.cos((c.u - 0.5) * math.pi * ribs)) ** 0.8, layers=lambda c, h: [(0.45 * smooth(0.55, 0.95, np.sin(c.v * 20) * 0.5 + 0.5), SHELL if tone is PEARL else NACRE)])
    parts = [Y.sleeve(DEEP, relief=fold), cap(SHELL, scales, FISH, 0.34, 0.0), shell("Under", [(-0.16, 0.700, 0.680), (0.12, 0.680, 0.665), (0.38, 0.650, 0.640)], SHELL, 84, 9), shell("Over", [(0.10, 0.740, 0.720), (0.42, 0.705, 0.690), (0.70, 0.58, 0.57), (0.80, 0.42, 0.41)], PEARL, 82, 9)]
    if left:
        parts += [G.horn(f"Coral{i}", [(0.42, 0.10, 0.70), tuple(m), tuple(t)], 0.050 - 0.008 * i, CORAL, 5, 6, relief=lambda c: 0.010 * noise(c.x, c.y, 14, 4)) for i, (m, t) in enumerate((((0.50, 0.16, 0.92), (0.44, 0.22, 1.12)), ((0.62, 0.10, 0.88), (0.72, 0.12, 1.02)), ((0.46, 0.30, 0.86), (0.54, 0.44, 0.98))))]
    return parts + [disc("Pearl", (0.52, 0, 0.785), (0.6, 0, 1), 0.080, [(1, -0.03), (0.75, 0.045), (0, 0.075)], PEARL, 10)]


def tide_bracer():
    ribs = 5
    sail = fin("Sail", (0.58, 0.10, -0.34), [(0.66, 0.30, -0.44), (0.86, 0.46, -0.20), (0.92, 0.50, 0.10), (0.80, 0.42, 0.36), (0.62, 0.26, 0.42)], 0.02, SHELL, ribs, (0.4, -1, 0))
    return [*Y.under(DEEP), Y.drum(A.ELBOW, DEEP), forearm(SHELL, lambda c: scales(c) + border(c, 0.030, 0.012, 0.010, "bt")[0], lambda c, h: [*FISH(c, h), (rim_of(c, 0.032), PEARL)], 0.10), sail]


def tide_cuisse():
    return [Y.hose(DEEP, relief=lambda c: 0.014 * np.abs(np.sin(c.u * math.pi * 14)))]


def tide_greave():
    knee = limb("Knee", [(0.02, 0.600, 0.630), (0.26, 0.610, 0.665), (0.46, 0.585, 0.625)], (-46, 46), 6, us=11, vs=5, tone=PEARL, rims="btlr", back=True, thick=0.04, low=lambda t: -0.035 * np.abs(np.cos(np.asarray(t) / 92 * 5 * math.pi)), sides=lambda v: 24 * v ** 1.6, relief=lambda c: 0.026 * np.abs(np.cos((c.u - 0.5) * math.pi * 5)), layers=lambda c, h: [(0.4 * smooth(0.55, 0.95, np.sin(c.v * 18) * 0.5 + 0.5), SHELL)])
    return [Y.hose(DEEP, True), Y.drum(A.KNEE, DEEP), shin(SHELL, scales, FISH, 0.0), knee]


# ===================================================================================== the First Flame
WHITE, BRASS, EMBER, CHAR = G.FL_WHITE, G.FL_BRASS, G.FL_EMBER, G.FL_CHAR
FIRE = replace(EMBER, base="#C8541E", light="#F0A040")
tongue = G.tongue


def blaze(name, root, tip, wide, out, sway=0.06, twist=0.5, tone=None):
    """One broad smooth tongue of fire, beaten from a single sheet: it swells, sways once and turns a little about itself."""
    a, b, o = (np.array(k, float) for k in (root, tip, out))
    d = b - a
    o -= d * (o @ d) / (d @ d)
    o /= np.linalg.norm(o)
    side = np.cross(d, o)
    side /= np.linalg.norm(side)
    grown = PchipInterpolator([0, 0.28, 0.55, 0.80, 1], [0.62, 1.0, 0.74, 0.36, 0.02])

    def sheet(u, v):
        s, w, t = 2 * u - 1, wide / 2 * grown(v), twist * (v - 0.25)
        across, face = (side * np.cos(t)[..., None] + o * np.sin(t)[..., None]), (o * np.cos(t)[..., None] - side * np.sin(t)[..., None])
        line = a + d * v[..., None] + side * (sway * np.sin(v * math.pi * 1.7))[..., None]
        return line + across * (s * w)[..., None] + face * (0.36 * w * (1 - s * s))[..., None]
    return K.surface(name, sheet, 7, [0, 0.14, 0.28, 0.43, 0.58, 0.73, 0.88, 1], tone or BRASS, thick=0.040, rims="btlr", back=True, relief=lambda c: 0.012 * smooth(0.040, 0.026, c.es) + 0.010 * smooth(0.10, 0.0, np.abs(c.u - 0.5 - 0.16 * np.sin(c.v * 5))))


def flame_helm():
    """One tall flame of beaten brass, five broad tongues, standing on a narrow band; low fire runs all round. Her own hair falls free behind it."""
    parts = []
    parts.append(limb("Band", [(0.255, 0.785, 0.727), (0.315, 0.800, 0.742), (0.375, 0.785, 0.728)], FULL, 2.2, us=21, vs=3, tone=BRASS, at=SNUG, rims="bt", back=True, thick=0.04, low=Y.nape(0.06), high=Y.nape(0.06), relief=lambda c: 0.018 * np.abs(np.sin(c.x * 13)) * smooth(0.0, 0.03, c.e)))
    # five tongues, the tallest in the middle; two of glowing copper show between them
    plan = [(0, 1.16, 0.42, 0.05, 0.08, 0.55, BRASS), (-21, 0.80, 0.38, 0.015, -0.07, -0.55, BRASS), (22, 0.88, 0.38, 0.015, 0.07, 0.60, BRASS), (-42, 0.50, 0.34, 0.03, -0.05, -0.50, BRASS), (43, 0.56, 0.34, 0.03, 0.05, 0.50, BRASS), (-10, 0.98, 0.32, -0.04, -0.09, -0.35, FIRE), (12, 0.94, 0.32, -0.04, 0.09, 0.35, FIRE)]
    for i, (t, h, w, fore, sway, twist, tone) in enumerate(plan):
        a = np.array(W.skin(t, 0.32, 0.022 + fore * 0.5))
        parts.append(blaze(f"Flame{i}", tuple(a), (a[0] * 0.62 + 0.05 * h, a[1] * 0.74 + 0.06 - fore, 0.32 + h), w, out_at(t, 0.05), sway, twist, tone))
    for i, (t, h) in enumerate(((180, 0.50), (146, 0.40), (-146, 0.44), (112, 0.34), (-112, 0.32), (78, 0.40), (-78, 0.36))):  # low fire all round
        a = np.array(W.skin(t, 0.27 if abs(t) > 100 else 0.32, 0.035))
        parts.append(blaze(f"Low{i}", tuple(a), (a[0] * 0.94, a[1] * 0.94 + 0.02, a[2] + h), 0.27, out_at(t, 0.1), 0.035 * (1 if i % 2 else -1), 0.4 * (1 if i % 2 else -1)))
    parts += [disc("GemRim", tuple(W.skin(0, 0.330, 0.060)), (0, -1, 0.05), 0.105, [(1, -0.03), (0.96, 0.032), (0.74, 0.036), (0.66, 0.012), (0, 0.0)], BRASS, 12), disc("Gem", tuple(W.skin(0, 0.330, 0.066)), (0, -1, 0.05), 0.072, [(1, 0.0), (0.75, 0.035), (0, 0.050)], A.GEM, 10)]
    return drawn_in(parts)


def fire_edge(c, y, high=0.26, wide=0.20):
    """0..1 inside a row of flames that rise `high` studs from y = 0."""
    k = np.floor(c.x / wide)
    x = c.x / wide - k - 0.5
    tall = high * (0.62 + 0.38 * np.sin(k * 2.7 + 1))
    t = np.clip(y / tall, 0, 1)
    half = 0.5 * (1 - t) ** 0.8 * (0.75 + 0.25 * np.cos(t * 3))
    return smooth(half + 0.04, half - 0.04, np.abs(x - 0.10 * np.sin(t * 5 + k))) * (y < tall)


def flame_torso():
    """A white robe, close to the hips, under a tall ember stole; its neck is a low collar of brass flames."""
    parts = [Y.bodice(WHITE), Y.neck(WHITE, 0.84)]
    parts.append(L.fitted("Robe", WHITE, 0.045, -0.62, 0.82, relief=lambda c: 0.018 * np.abs(np.sin(c.u * math.pi * 30)) + 0.008 * noise(c.x, c.y, 1.6, 3)))
    # the stole: over both shoulders, meeting on the breast, one strip down to the belt
    for s in (-1, 1):
        for back in (False, True):
            way = [body(s * 0.52, 0.80, 0.090, back), body(s * 0.44, 0.54, 0.105, back), body(s * 0.26, 0.16, 0.110, back), body(s * 0.15, -0.20, 0.110, back), body(s * 0.13, -0.56, 0.110, back)]
            parts.append(K.ribbon(f"Stole{s}{int(back)}", way[::-1] if (s > 0) == back else way, 0.255, EMBER, across=(1, 0, 0.30 * s) if (s > 0) != back else (-1, 0, -0.30 * s), us=9, vs=4, bow=0.02, thick=0.035, rims="bt", back=True, flip=False,
                                  relief=lambda c: 0.012 * smooth(0.032, 0.024, np.minimum(c.eb, c.et)), layers=lambda c, h: [(smooth(0.032, 0.024, np.minimum(c.eb, c.et)), BRASS), (0.9 * smooth(0.10, 0.45, np.sin(c.x * 21 + 2.4 * np.sin(c.y * 26))) * (np.minimum(c.eb, c.et) > 0.05), FIRE)]))
    for i, t in enumerate((-150, -120, -92, -66, -42, 42, 66, 92, 120, 150, 180)):  # collar of flames lying outward
        s, k = math.sin(rad(t)), -math.cos(rad(t))
        parts.append(tongue(f"Collar{i}", (0.56 * s, 0.50 * k, 0.86), (0.90 * s, 0.73 * k, 0.70 if near(np.array(float(t)), 90) > 40 and near(np.array(float(t)), -90) > 40 else 0.82), 0.26, (s * 0.5, k * 0.5, 1), 0.03 * (1 if i % 2 else -1)))
    hearth = body(0, 0.30, 0.150)
    parts += [disc("Hearth", hearth, (0, -1, 0), 0.215, [(1, -0.04), (0.96, 0.040), (0.78, 0.044), (0.70, 0.014), (0, 0.016)], BRASS, 16, layers=lambda c, h: [(smooth(0.70, 0.76, c.v), CHAR)])]
    parts += [tongue(f"Fire{i}", (x, hearth[1] - 0.03, 0.20), (x * 1.6, hearth[1] - 0.045, 0.20 + h), 0.12, (0, -1, 0), 0.025 * (1 if x >= 0 else -1)) for i, (x, h) in enumerate(((0, 0.42), (-0.075, 0.27), (0.075, 0.30)))]
    parts.append(Y.yoke(WHITE))
    return parts + [Y.ring("Girdle", -0.60, 0.25, 0.095, BRASS, lip=0.0, rims="bt", back=True, thick=0.05, high=lambda th: 0.10 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=lambda c: 0.024 * np.abs(np.sin(c.x * 11 + 1.6 * np.sin(c.y * 13))) + border(c, 0.020, 0.010, 0.010, "bt")[0], layers=lambda c, h: [(0.8 * smooth(0.007, 0.0, 0.024 * np.abs(np.sin(c.x * 11 + 1.6 * np.sin(c.y * 13)))) * (np.minimum(c.eb, c.et) > 0.03), CHAR)])]


def flame_pauldron():
    """Three broad tongues folded down over the shoulder, on a full white sleeve."""
    parts = [Y.full("Sleeve", [(-0.60, 0.560, 0.560), (-0.30, 0.625, 0.620), (0.10, 0.610, 0.605), (0.40, 0.570, 0.570)], WHITE, 0.03, 10, 0.040), Y.sleeve(WHITE), cap(CHAR, None, lambda c, h: [(smooth(0.040, 0.032, c.eb), BRASS)], 0.40, 0.0)]
    lick = lambda t, r, z: (r * math.sin(rad(t)), -r * math.cos(rad(t)), z)
    for i, (t, foot, w) in enumerate(((14, 0.16, 0.34), (166, 0.16, 0.34), (44, 0.02, 0.42), (136, 0.02, 0.42), (90, -0.16, 0.56))):  # the tongues hang from the rim of the cap
        parts.append(tongue(f"Flame{i}", lick(t, 0.600, 0.715), lick(t, 0.755, foot), w, out_at(t, 0.15), 0.05 * (1 if i % 2 else -1), BRASS if i % 2 == 0 else FIRE))
    for i in range(9):  # and a low fire lies on its top, round the pin
        t = 40 * i
        parts.append(tongue(f"Lick{i}", (0.20 + 0.07 * math.sin(rad(t)), -0.07 * math.cos(rad(t)), 0.785), (0.20 + (0.27 + 0.07 * (i % 2)) * math.sin(rad(t)), -(0.36 + 0.10 * (i % 2)) * math.cos(rad(t)), 0.768), 0.17, (0, 0, 1), 0.03 * (1 if i % 2 else -1), BRASS))
    return parts + [disc("Pin", (0.20, 0, 0.798), (0.05, 0, 1), 0.110, [(1, -0.03), (0.9, 0.032), (0.6, 0.030), (0, 0.055)], BRASS, 12)]


def flame_bracer():
    """A wide sleeve lined with ember, its edge a row of flames; a brass cuff closes at the wrist."""
    bell = limb("Bell", [(-0.38, 0.760, 0.740), (-0.10, 0.660, 0.650), (0.10, 0.570, 0.570)], FULL, 5, us=21, vs=4, tone=WHITE, rims="b", back=True, thick=0.03, low=lambda th: -0.16 * A.window(th, 90, 60, 45), relief=lambda c: 0.024 * np.abs(np.sin(c.u * math.pi * 12)) * (1 - 0.5 * c.v), layers=lambda c, h: [(fire_edge(c, c.eb), EMBER), (0.9 * fire_edge(c, c.eb, 0.15), BRASS)])
    return [*Y.under(CHAR), Y.drum(A.ELBOW, WHITE), bell, limb("Cuff", [(-0.50, 0.556, 0.556), (-0.40, 0.572, 0.572), (-0.24, 0.560, 0.560)], FULL, 14, us=A.BOX, vs=3, tone=BRASS, rims="bt", back=True, thick=0.04, relief=lambda c: 0.016 * np.abs(np.sin(c.x * 13)))]


def flame_cuisse():
    return [Y.hose(CHAR)]


def flame_greave():
    licks = [tongue(f"Lick{i}", (x, -0.600, -0.50), (x * 1.1, -0.640, -0.50 + h), w, (0, -1, 0), 0.04 * (1 if x >= 0 else -1)) for i, (x, h, w) in enumerate(((0.0, 0.84, 0.34), (-0.25, 0.60, 0.28), (0.25, 0.64, 0.28)))]
    return [Y.hose(CHAR, True), Y.drum(A.KNEE, CHAR), shin(G.FLAME.leather, lambda c: 0.012 * (noise(c.x, c.y, 1.6, 4) - 0.5), lambda c, h: [(smooth(0.040, 0.032, c.et), BRASS)], 0.0, "Boot"), *licks]


# ===================================================================================== Born Between
CLOUD, SEA, WILD, BOLT, NIGHT = G.ST_CLOUD, G.ST_SEA, G.ST_WILD, G.ST_BOLT, G.STORM.cloth
FOAM = replace(SEA, base="#A9D4D2", light="#FFFFFF", dark="#4A8A94")
GREEN = replace(NIGHT, base="#4E6A3E")


def leaf(name, root, tip, wide, out, curl=0.05, tone=WILD):
    return shard(name, root, tip, wide, tone, out, thick=0.045, belly=0.42, curl=curl, us=5, vs=(0, 0.25, 0.5, 0.75, 1), rims="btlr", back=True, relief=lambda c: 0.014 * np.abs(np.sin((c.v * 7 + np.abs(c.u - 0.5) * 5) * math.pi)) + ridge(np.abs(c.u - 0.5) * c.width, 0.020, 0.020), layers=lambda c, h: [(0.6 * smooth(0.020, 0.008, c.e), G.metal("#A6C088", A.ST))])


def breaker(name, foot, lo, hi, high, reach, us=17):
    """A wave about to break, one sheet of water standing on a curve: foot(t) gives its root and the way outward at angle t; it leans out, rises, and curls back in over what it stands on.
    high = studs at its tallest, reach = how far the crest comes back over; both die away toward its ends."""
    #        outward, up, back over: one clean curl
    line = np.array([(0.00, 0.00, 0.00), (0.09, 0.24, 0.00), (0.13, 0.50, 0.00), (0.10, 0.76, 0.06), (0.02, 0.95, 0.30), (0.00, 1.00, 0.62), (0.00, 0.90, 0.92), (0.00, 0.70, 1.02), (0.00, 0.55, 0.88), (0.00, 0.56, 0.70)])
    path = PchipInterpolator(np.linspace(0, 1, len(line)), line)

    def base(u, v):
        t = lo + (hi - lo) * u
        root, out = foot(t)
        size = 0.20 + 0.80 * np.sin(np.pi * np.clip(0.04 + 0.92 * u, 0, 1)) ** 0.9
        q = path(v)
        r = (q[..., 0] * high - q[..., 2] * reach) * size
        return root + out * r[..., None] + np.stack([0 * r, 0 * r, q[..., 1] * high * size], -1)
    torn = lambda c: 0.47 + 0.045 * np.sin(c.u * 26) + 0.03 * np.sin(c.u * 61 + 1)
    comb = lambda c: smooth(torn(c), torn(c) + 0.03, c.v)  # the pale edge of foam along the whole crest
    trail = lambda c: smooth(0.030, 0.012, np.abs(((c.u * 6 + 0.9 * c.v) % 1) - 0.5) * 0.5) * smooth(0.12, 0.40, c.v)  # a few lines of water drawn up the face
    water = replace(SEA, rough=0.42, metal=min(SEA.metal, 0.15), streak=0)
    return K.surface(name, base, us, [0, 0.12, 0.24, 0.36, 0.47, 0.57, 0.67, 0.77, 0.88, 1], water, thick=0.05, rims="btlr", back=True, relief=lambda c: 0.012 * trail(c) + 0.028 * comb(c) * (0.7 + 0.3 * noise(c.x, c.y, 9, 3)), layers=lambda c, h: [(0.55 * smooth(0.30, 0.0, c.v), replace(water, base=SEA.dark, light=SEA.base)), (0.55 * trail(c), FOAM), (comb(c), replace(FOAM, base="#D6EEEA", dark="#8CC0C0", metal=0.0, rough=0.7))])


def between_helm():
    """No helm at all: on her left a wave rises out of the band and breaks over her hair, on her right leaves lie back along it; lightning joins them on the brow."""
    parts = [limb("Band", [(0.255, 0.782, 0.724), (0.310, 0.797, 0.739), (0.362, 0.783, 0.727)], FULL, 2.2, us=25, vs=3, tone=CLOUD, at=SNUG, rims="bt", back=True, thick=0.04, low=Y.nape(0.08), high=Y.nape(0.08), relief=lambda c: border(c, 0.018, 0.010, 0.008, "bt")[0], layers=lambda c, h: [(rim_of(c, 0.020), BOLT), ((c.P[..., 0] > 0) * (1 - rim_of(c, 0.020)), SEA), ((c.P[..., 0] <= 0) * (1 - rim_of(c, 0.020)), WILD)])]
    # the great wave stands on the band from her brow to behind the ear; a smaller one follows it
    def foot(t, off=0.030):
        root = W.skin(t, 0.26, off)
        out = np.stack([np.sin(np.radians(t)), -np.cos(np.radians(t)), 0 * t], -1)
        return root, out
    parts.append(breaker("Wave0", foot, 26, 150, 0.92, 0.42, 23))
    # the leaves: laid back along the hair in three rows, each over the root of the next
    for row, (z, n, wide) in enumerate(((0.20, 5, 0.25), (0.33, 6, 0.27), (0.47, 5, 0.25))):
        for i in range(n):
            t = -(30 + 23 * i + 10 * (row % 2))
            a, b = np.array(W.skin(t, z, 0.030 + 0.012 * row)), np.array(W.skin(t - 33, z + 0.075 - 0.02 * i, 0.075 + 0.012 * row))
            parts.append(leaf(f"Leaf{row}{i}", tuple(a), tuple(b), wide, out_at(t - 16, 0.15), 0.02))
    # the lightning on the brow
    zig = [(0.10, 0.52), (-0.02, 0.41), (0.05, 0.38), (-0.06, 0.24)]
    parts.append(roll("Bolt", [tuple(W.skin(math.degrees(math.asin(x / 0.75)), z, 0.075)) for x, z in zig], lambda u: 0.034 * (1.15 - 0.85 * np.asarray(u)), BOLT, us=[0, 0.30, 0.36, 0.55, 0.62, 1], sides=5))
    parts.append(disc("Eye", tuple(W.skin(0, 0.330, 0.050)), (0, -1, 0.05), 0.100, [(1, -0.03), (0.94, 0.028), (0.70, 0.032), (0, 0.020)], CLOUD, 12))
    return drawn_in(parts, 0.060)


def between_torso():
    """Scales of water on her left, leaves on her right, and one gold bolt where they meet."""
    parts = [Y.bodice(NIGHT), Y.neck(NIGHT, 0.84)]
    centre = lambda c: smooth(0.040, 0.018, np.abs(c.P[..., 0] - 0.060 * (2 * np.abs(((c.P[..., 2] * 2.6) % 1) - 0.5) * 2 - 1)))
    halves = lambda c: np.where(c.P[..., 0] > 0, 0.034 * shingle(c, 0.17, 0.085), 0.75 * G.C_leaves(c)) * (1 - centre(c)) + 0.045 * centre(c)
    parts.append(L.fitted("Plate", WILD, 0.055, -0.44, 0.80, relief=lambda c: halves(c) * (1 - rim_of(c, 0.040)) + 0.020 * rim_of(c, 0.040), layers=lambda c, h: [((c.P[..., 0] > 0) * 1.0, SEA), (0.5 * (c.P[..., 0] > 0) * smooth(0.024, 0.033, halves(c)), FOAM), (np.maximum(centre(c), rim_of(c, 0.040)), BOLT)], rims="bt"))
    for i, (z, o) in enumerate(((0.60, 0.090), (0.40, 0.10))):  # her left: two waves lie across the breast; her right: leaves
        parts.append(roll(f"Swell{i}", [body(0.10, z - 0.26, o), body(0.34, z - 0.12, o + 0.02), body(0.62, z - 0.04, o + 0.02), body(0.86, z + 0.10, o)], lambda u: 0.060 * np.sin(np.pi * np.clip(np.asarray(u) * 0.86 + 0.10, 0, 1)) ** 0.6, SEA, us=9, sides=7, layers=lambda c, h: [(0.8 * smooth(0.2, 0.8, np.cos(c.v * 2 * math.pi)), FOAM)]))
    for i, (x, z, tx, tz) in enumerate(((0.62, 0.70, 0.86, 0.22), (0.42, 0.66, 0.58, 0.10), (0.24, 0.62, 0.28, 0.02))):
        for back in (False, True):
            parts.append(leaf(f"Breast{i}{int(back)}", body(-x, z, 0.085 + 0.016 * i, back), body(-tx, tz, 0.105 + 0.018 * i, back), 0.34, (-0.2, 1 if back else -1, 0.1)))
    eye = body(0.0, 0.14, 0.140)
    parts += [disc("Eye", eye, (0, -1, 0), 0.165, [(1, -0.04), (0.95, 0.034), (0.62, 0.055), (0, 0.040)], CLOUD, 14, relief=lambda c: ridge(np.abs(((c.u * 3 + c.v * 1.4) % 1) - 0.5) * 0.3, 0.030, 0.022), layers=lambda c, h: [(smooth(0.026, 0.018, c.eb), BOLT)]), disc("EyeStone", (eye[0], eye[1] - 0.035, eye[2]), (0, -1, 0), 0.062, [(1, 0.0), (0.7, 0.035), (0, 0.048)], A.GEM, 10)]
    parts.append(Y.yoke(NIGHT))
    return parts + [Y.ring("Belt", -0.60, 0.22, 0.085, CLOUD, lip=0.0, rims="bt", back=True, thick=0.05, high=lambda th: 0.05 * np.sin(np.radians(th)), relief=lambda c: border(c, 0.024, 0.012, 0.010, "bt")[0] + 0.5 * G.curls(c, 0.075), layers=lambda c, h: [(rim_of(c, 0.026), BOLT)])]


def between_arm(left=False):
    fold = lambda c: 0.018 * np.abs(np.sin(c.u * math.pi * 12 + 0.8 * np.sin(c.v * 4)))
    parts = [Y.sleeve(NIGHT if left else GREEN, relief=fold)]
    if left:
        parts.append(cap(SEA, lambda c: 0.034 * shingle(c, 0.17, 0.085), lambda c, h: [(smooth(0.036, 0.028, c.eb), BOLT)], 0.22, 0.03))
        def foot(t):
            a = np.radians(t)
            return np.stack([0.675 * np.sin(a), -0.675 * np.cos(a), 0.34 + 0 * t], -1), np.stack([np.sin(a), -np.cos(a), 0 * t], -1)
        parts.append(breaker("Wave", foot, 22, 158, 0.58, 0.26, 19))
        return parts
    parts.append(cap(WILD, lambda c: 0.7 * G.C_leaves(c), None, 0.40, 0.0))
    for i, (t, foot, w) in enumerate(((14, 0.10, 0.42), (166, 0.10, 0.42), (52, -0.08, 0.46), (128, -0.08, 0.46), (90, -0.24, 0.50))):
        s, k = math.sin(rad(t)), -math.cos(rad(t))
        parts.append(leaf(f"Leaf{i}", (0.40 * s, 0.40 * k, 0.755 + 0.008 * i), (0.750 * s, 0.750 * k, foot), w, (s, k, 0.55)))
    return parts


def between_bracer():
    ink = lambda c: G.bolt(c, c.width * 0.25, 1, 0.026) * smooth(0.03, 0.05, np.minimum(c.eb, c.et))
    return [*Y.under(NIGHT), Y.drum(A.ELBOW, NIGHT), forearm(CLOUD, lambda c: border(c, 0.034, 0.014, 0.010, "bt")[0] + 0.022 * ink(c), lambda c, h: [(np.maximum(rim_of(c), ink(c)), BOLT)], 0.20)]


def between_cuisse():
    lay = [leaf(f"Leaf{i}", (0.530 * math.sin(rad(t)), -0.560 * math.cos(rad(t)), 0.46 - 0.24 * (i > 2)), (0.620 * math.sin(rad(t)), -0.650 * math.cos(rad(t)), -0.12 - 0.24 * (i > 2)), 0.42, out_at(t, 0.1)) for i, t in enumerate((2, 44, 88, 22, 66))]
    return [Y.hose(NIGHT), *lay]


def between_greave():
    ink = lambda c: G.bolt(c, c.width * 0.5, 2, 0.026) * smooth(0.03, 0.05, np.minimum(c.eb, c.et))
    return [Y.hose(NIGHT, True), Y.drum(A.KNEE, NIGHT), shin(CLOUD, lambda c: border(c, 0.034, 0.014, 0.010, "bt")[0] + 0.022 * ink(c), lambda c, h: [(np.maximum(rim_of(c), ink(c)), BOLT)], 0.20)]


# ===================================================================================== the Crimson King's Harness
BLACK, WINE, SILVER, CLOTH = G.NO_BLACK, G.NO_WINE, G.NO_SILVER, G.NOCTYR.cloth
SOOT = Q.shade(CLOTH, 0.9)


def windows(c, w=0.17, h=0.30):
    return 0.75 * G.tracery(c, w, h)


def silvered(relief=None, wide=0.034, sides="bt"):
    return dict(relief=lambda c: (relief(c) if relief else 0.0 * c.x) * (1 - rim_of(c, wide, sides)) + 0.018 * rim_of(c, wide, sides), layers=lambda c, h: [(rim_of(c, wide, sides), SILVER)])


def noctyr_helm():
    """A crown built like a cathedral: open pointed arches with a spire between each two, a dark lace over the brow."""
    parts = [limb("Base", [(0.250, 0.785, 0.727), (0.330, 0.805, 0.747), (0.400, 0.800, 0.742)], FULL, 2.2, us=25, vs=3, tone=BLACK, at=SNUG, rims="bt", back=True, thick=0.045, low=lambda th: Y.nape(0.05)(th) - 0.11 * np.clip(1 - near(th, 0) / 17, 0, 1), **silvered(lambda c: 0.6 * G.tracery(c, 0.11, 0.14), 0.020))]
    n = 9
    feet = [-180 + 360 * (i + 0.5) / n for i in range(n)]
    height = lambda t: 0.36 + 0.44 * float(smooth(150, 0, near(np.array(float(t)), 0)))  # low behind, highest over the brow
    flare = lambda z: 0.030 + 0.10 * (z - 0.38)
    for i, t in enumerate(feet):
        t2 = t + 360 / n
        mid = (t + t2) / 2
        top = 0.38 + height(mid)
        side = lambda a, k: [tuple(W.skin(a, min(0.38, 0.38), flare(0.38)))] + [_lift(a + (mid - a) * p, 0.38 + (top - 0.38) * q, flare(0.38 + (top - 0.38) * q)) for p, q in ((0.03, 0.30), (0.16, 0.56), (0.45, 0.80), (1.0, 1.0))]
        parts += [roll(f"Arch{i}{k}", side(a, k), 0.034, BLACK, us=9, sides=5, layers=lambda c, h: [(0.8 * smooth(0.55, 0.9, np.cos(c.v * 2 * math.pi)), SILVER)]) for k, a in enumerate((t, t2))]
        foot = np.array(W.skin(t, 0.38, 0.035))
        tall = height(t) * 1.16
        tip = np.array(_lift(t, 0.38 + tall, flare(0.38 + tall)))
        parts.append(roll(f"Spire{i}", [tuple(foot), tuple(foot + (tip - foot) * 0.35), tuple(foot + (tip - foot) * 0.70), tuple(tip)], lambda u: np.interp(u, [0, 0.10, 0.16, 0.45, 0.52, 0.60, 1], [0.060, 0.060, 0.042, 0.036, 0.056, 0.036, 0.006]), SILVER if i % 2 else BLACK, us=[0, 0.10, 0.16, 0.45, 0.52, 0.60, 1], sides=6))
        # the little rose under each arch
        if near(np.array(float(mid)), 0) < 100:
            parts.append(roll(f"Mullion{i}", [tuple(W.skin(mid, 0.36, 0.030)), _lift(mid, 0.38 + (top - 0.38) * 0.50, flare(0.6) - 0.012), _lift(mid, top, flare(top))], 0.017, SILVER, us=4, sides=4))
            parts.append(disc(f"Rose{i}", _lift(mid, 0.38 + (top - 0.38) * 0.50, flare(0.6)), out_at(mid, 0.05), 0.070, [(1, -0.02), (0.90, 0.024), (0.62, 0.020), (0, 0.035)], SILVER, 8, back=True, layers=lambda c, h: [(smooth(0.42, 0.50, c.v), WINE)]))
    parts += [disc("StoneRim", tuple(W.skin(0, 0.325, 0.055)), (0, -1, 0.05), 0.110, [(1, -0.03), (0.96, 0.034), (0.74, 0.038), (0.66, 0.012), (0, 0.0)], SILVER, 12), disc("Stone", tuple(W.skin(0, 0.325, 0.062)), (0, -1, 0.05), 0.076, [(1, 0.0), (0.75, 0.038), (0, 0.055)], RUBY, 8)]
    for s in (-1, 1):  # long drops beside the cheeks
        for i, (t, long) in enumerate(((62, 0.52), (74, 0.68), (86, 0.52))):
            a = np.array(W.skin(s * t, 0.24, 0.055))
            parts.append(roll(f"Drop{s}{i}", [tuple(a), tuple(a + (s * 0.02, 0, -long * 0.6)), tuple(a + (s * 0.03, 0, -long))], lambda u: np.interp(u, [0, 0.70, 0.80, 0.90, 1], [0.012, 0.012, 0.040, 0.030, 0.004]), SILVER, us=[0, 0.35, 0.70, 0.80, 0.90, 1], sides=5))
    return drawn_in(parts, 0.060)


RUBY = replace(A.GEM, base="#7A1024", light="#F05A70", dark="#2A0410")


def _lift(t, z, off):
    """A point straight above the band, `off` studs outside it: W.skin() closes over the crown, this does not."""
    a = np.array(W.skin(t, 0.36, off))
    return (float(a[0]), float(a[1]), float(z))


def noctyr_torso():
    """Black steel in pointed windows, cut to a long point over the skirt; a wine collar stands in two sharp wings behind the head."""
    parts = [Y.bodice(SOOT), Y.neck(SOOT, 0.84)]
    parts.append(L.fitted("Plate", BLACK, 0.058, -0.50, 0.78, low=lambda th: -0.24 * np.clip(1 - near(th, 0) / 42, 0, 1) - 0.10 * np.clip(1 - near(th, 180) / 42, 0, 1), rims="bt", **silvered(lambda c: windows(c) + 0.020 * smooth(0.05, 0.0, np.abs(c.P[..., 0])))))
    parts.append(limb("Collar", [(0.66, 0.830, 0.620), (0.84, 0.780, 0.690), (1.02, 0.830, 0.790), (1.20, 0.920, 0.900)], (44, 316), 2.8, us=[44, 58, 74, 92, 110, 128, 146, 163, 180, 197, 214, 232, 250, 268, 286, 302, 316], vs=5, tone=WINE, rims="tlr", back=True, thick=0.045,
                      high=lambda th: 0.24 * np.clip(1 - np.abs(near(th, 180) - 62) / 40, 0, 1) - 0.18 * smooth(80, 130, near(th, 180)), relief=lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 10)) + 0.014 * rim_of(c, 0.030, "t"), layers=lambda c, h: [(np.maximum(rim_of(c, 0.030, "t"), smooth(0.030, 0.022, c.es)), SILVER)]))
    at = body(0, 0.24, 0.100)
    petals = lambda c: ridge(np.abs(np.sin(c.u * math.pi * 8)) * 0.12 * (1 - c.v), 0.018, 0.022) * (c.v > 0.14) * (c.v < 0.68)
    parts += [disc("Window", at, (0, -1, 0), 0.215, [(1, -0.04), (0.97, 0.038), (0.80, 0.042), (0.74, 0.014), (0.36, 0.014), (0.30, 0.036), (0, 0.036)], WINE, 16, relief=petals, layers=lambda c, h: [(np.maximum(smooth(0.010, 0.016, petals(c)), smooth(0.24, 0.20, c.v)), SILVER)]), disc("WindowStone", (at[0], at[1] - 0.04, at[2]), (0, -1, 0), 0.062, [(1, 0.0), (0.7, 0.036), (0, 0.050)], RUBY, 8)]
    for s in (-1, 1):  # two ribs run from the window over the shoulders, like buttresses
        for i, (x, z) in enumerate(((0.66, 0.70), (0.76, 0.44))):
            a, m, b = body(s * 0.18, 0.32 - 0.12 * i, 0.105), body(s * 0.44, 0.44 - 0.14 * i, 0.130), body(s * x, z, 0.115)
            parts.append(roll(f"Rib{s}{i}", [a, m, b], 0.026, SILVER, us=6, sides=5))
    parts.append(Y.yoke(SOOT))
    return parts + [Y.ring("Belt", -0.66, 0.15, 0.100, BLACK, lip=0.0, rims="bt", back=True, thick=0.045, low=lambda th: -0.22 * np.clip(1 - near(th, 0) / 42, 0, 1) - 0.08 * np.clip(1 - near(th, 180) / 42, 0, 1), high=lambda th: -0.22 * np.clip(1 - near(th, 0) / 42, 0, 1) - 0.08 * np.clip(1 - near(th, 180) / 42, 0, 1), **silvered(None, 0.024))]


def noctyr_pauldron():
    """Narrow pointed lames, one spire standing on the shoulder."""
    point = lambda k: (lambda th: -k * np.clip(1 - near(th, 90) / 46, 0, 1))
    s = silvered(windows, 0.030, "blr")
    parts = [Y.sleeve(SOOT, relief=lambda c: 0.014 * np.abs(np.sin(c.u * math.pi * 14)))]
    for i, (z, r) in enumerate(((-0.10, 0.655), (0.10, 0.675))):
        parts.append(arm_plate(f"Lame{i}", BLACK, [(z, r + 0.016, r + 0.006), (z + 0.14, r, r - 0.010), (z + 0.26, r - 0.02, r - 0.03)], s["relief"], s["layers"], point(0.16), 80))
    c0 = silvered(windows, 0.032, "b")
    parts.append(cap(BLACK, c0["relief"], c0["layers"], 0.34, 0.06, low=lambda th: L.CLEAR(th) - 0.14 * np.clip(1 - near(th, 90) / 46, 0, 1)))
    return parts + [roll("Spire", [(0.44, 0, 0.74), (0.52, 0, 0.90), (0.58, 0, 1.06), (0.62, 0, 1.24)], lambda u: np.interp(u, [0, 0.12, 0.20, 0.45, 0.55, 0.65, 1], [0.085, 0.080, 0.050, 0.044, 0.066, 0.042, 0.006]), SILVER, us=[0, 0.12, 0.20, 0.45, 0.55, 0.65, 1], sides=6)]


def noctyr_bracer():
    s = silvered(windows)
    return [*Y.under(SOOT), Y.drum(A.ELBOW, WINE), forearm(BLACK, s["relief"], s["layers"], 0.26), roll("Fin", [(0.590, 0, -0.38), (0.655, 0.02, -0.14), (0.700, 0.06, 0.12), (0.715, 0.10, 0.34)], lambda u: np.interp(u, [0, 0.4, 0.8, 1], [0.012, 0.045, 0.040, 0.006]), SILVER, us=7, sides=5)]


def noctyr_cuisse():
    return [Y.hose(SOOT, relief=lambda c: 0.014 * np.abs(np.sin(c.u * math.pi * 14)))]


def noctyr_greave():
    s = silvered(windows, 0.030)
    return [Y.hose(SOOT, True), Y.drum(A.KNEE, SOOT), shin(BLACK, s["relief"], s["layers"], 0.34)]


# =====================================================================================
BUILDERS = {
    "TideLady": dict(Helm=tide_helm, Torso=tide_torso, Pauldron=tide_arm, PauldronL=lambda: tide_arm(True), Bracer=tide_bracer, Glove=L.gloved(G.TIDE.leather), Cuisse=tide_cuisse, Greave=tide_greave, Boot=shoes(G.TIDE.leather)),
    "FirstFlameLady": dict(Helm=flame_helm, Torso=flame_torso, Pauldron=flame_pauldron, Bracer=flame_bracer, Glove=L.gloved(G.FLAME.leather), Cuisse=flame_cuisse, Greave=flame_greave, Boot=shoes(G.FLAME.leather)),
    "BornBetweenLady": dict(Helm=between_helm, Torso=between_torso, Pauldron=between_arm, PauldronL=lambda: between_arm(True), Bracer=between_bracer, Glove=L.gloved(G.STORM.leather), Cuisse=between_cuisse, Greave=between_greave, Boot=shoes(G.STORM.leather)),
    "NoctyrLady": dict(Helm=noctyr_helm, Torso=noctyr_torso, Pauldron=noctyr_pauldron, Bracer=noctyr_bracer, Glove=L.gloved(G.NOCTYR.leather), Cuisse=noctyr_cuisse, Greave=noctyr_greave, Boot=shoes(G.NOCTYR.leather)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"TideLady": [("FinSkirt", "#FFFFFF")], "FirstFlameLady": [("FlameRobe", "#FFFFFF")], "BornBetweenLady": [("WaveSkirt", "#FFFFFF")], "NoctyrLady": [("ButtressSkirt", "#FFFFFF")]}
HAIR = {"TideLady": "all", "FirstFlameLady": "all", "BornBetweenLady": "all", "NoctyrLady": "all"}
EARS_HIDDEN = ()
EARS_ONLY = ("TideLady", "FirstFlameLady", "BornBetweenLady", "NoctyrLady")
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
