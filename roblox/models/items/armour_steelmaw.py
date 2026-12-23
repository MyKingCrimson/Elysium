"""Steelmaw: a forged wolf with a real wolf's jaw riveted to its steel, worn over a coat of wolfskin (owner, Dec 22: its own set, half craft, half smithing).

Purpose: steel locks that lap each other and end in fur; the lower jaw is clean old bone. Wolf and Alpha Wolf keep their pelt heads (armour_hunt.py).
Dependencies: plate.py, armour_regalia.py (face, dome), armour_smith.py (visor, tones), armour_cast.py (crown_leaf), armour_hunt.py (coat, fur), wolf_heads.py (tufts, bone).
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cast as C
import armour_hunt as H
import armour_regalia as G
import armour_shapes as S
import armour_smith as A
import wolf_heads as W
from armour_smith import FULL, near
from plate import disc, limb, noise, ridge, roll, shard, smooth, surface

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
STEEL, RIM = replace(A.ST, base="#6E7178", light="#BFC4CB", dark="#2A2C31", rough=0.42), replace(A.ST, base="#9A9488", light="#DAD4C4", dark="#4A463E")
PELT = replace(H.PELTS["Wolf"], coat=H.leather("#3E3A38"), fur=H.hair("#56524E"), tip=H.hair("#B8B2A6"))

SKULL = [(-0.62, 0.70, 0.73), (0.10, 0.70, 0.72), (0.36, 0.70, 0.72), (0.60, 0.60, 0.62), (0.77, 0.36, 0.38), (0.83, 0.004, 0.004)]
EYES = ((0.13, -0.085, 0.012), (0.29, -0.020, 0.036), (0.52, 0.115, 0.010))


def on_skull(theta, z, lift, n=2.6):
    """The point over the skull at an angle (0 = front) and a height, `lift` studs off the steel."""
    z0, wide, deep = (np.array(k) for k in zip(*SKULL))
    a, s, c = np.interp(z, z0, wide) + lift, np.sin(np.radians(theta)), -np.cos(np.radians(theta))
    b = np.interp(z, z0, deep) + lift
    k = (np.abs(s / a) ** n + np.abs(c / b) ** n) ** (-1 / n)
    return np.stack([k * s, k * c, z], -1)


def swept(steel_edge):
    """A lock's skin: one rib off the middle, strands following it, a worn bright rim."""
    def relief(c):
        across = (c.u - 0.5) * c.width
        c.rim = np.minimum(c.e, 1.0)
        return 0.020 * np.abs(np.sin(across * 21 + 1.2 * np.sin(c.v * 4))) ** 0.7 * smooth(0.02, 0.07, c.e) + ridge(c.e - 0.012, 0.014, 0.010)
    return dict(relief=relief, layers=lambda c, h: [(0.85 * smooth(0.028, 0.016, c.rim), steel_edge)])


def lock(name, path, width, tone, edge, lift=(0.03, 0.10), flare=0.08):
    """A pointed steel lock lying round the head. path = [(angle, height)] from root to tip."""
    path = np.array(path, float)
    side = 1 if path[-1, 0] >= path[0, 0] else -1
    at, share = [0, 0.15, 0.40, 0.70, 1], [0.55, 0.90, 1.0, 0.68, 0.04]
    knots = np.linspace(0, 1, len(path))
    curve = [np.polyfit(knots, path[:, k], len(path) - 1) for k in (0, 1)]

    def base(u, v):
        th, z = np.polyval(curve[0], v), np.polyval(curve[1], v)
        dth, dz = np.polyval(np.polyder(curve[0]), v) * math.pi / 180 * 0.72, np.polyval(np.polyder(curve[1]), v)
        size = np.hypot(dth, dz)
        off = (u * 2 - 1) * np.interp(v, at, share) * width / 2 * side
        crown = 0.038 * np.interp(u, [0, 0.5, 1], [0, 1, 0]) * np.interp(v, [0, 0.4, 1], [0.6, 1, 0.4])
        return on_skull(th - off * dz / size * 180 / math.pi / 0.72, z + off * dth / size, lift[0] + (lift[1] - lift[0]) * v + flare * v ** 3 + crown)
    return surface(name, base, [0, 0.25, 0.5, 0.75, 1], [0, 0.12, 0.28, 0.46, 0.64, 0.82, 1], tone, thick=0.045, rims="lrbt", back=True, **swept(edge))


def muzzle(steel, edge):
    """The face: a smooth forged muzzle, heavy brows, amber in the eye slits, a mouth line with two fangs. It lifts on the visor key."""
    rows = [(-0.50, 0.58, 0.66), (-0.34, 0.68, 0.73), (-0.05, 0.72, 0.76), (0.20, 0.705, 0.735), (0.36, 0.70, 0.725)]

    def planes(a, z, c):
        brow = 0.065 * np.exp(-((z - 0.085 - 0.38 * (a - 0.24)) / 0.050) ** 2) * smooth(0.04, 0.14, a) * smooth(0.68, 0.5, a)
        cheek = 0.045 * smooth(-0.075, 0.0, z + 0.13 - 0.34 * a) * smooth(0.06, -0.10, z + 0.02 - 0.34 * a) * smooth(0.16, 0.30, a)  # one cheekbone, no lines
        return brow + cheek + 0.030 * smooth(0.05, 0.0, a) * smooth(0.0, 0.16, z)
    mouth = lambda a, z: smooth(0.010, 0.003, np.abs(z + 0.385 - 0.16 * a - 0.030 * np.abs(((a / 0.10) % 1) - 0.5) * 2)) * (a < 0.42)
    parts = G.face(steel, EYES, planes, mouth, A.BLACK, rows=rows, half=74, chin=0.22, bulge=0.07, nose=0.05, lit=None,
                   high=lambda th: 0.20 * np.exp(-(near(th, 0) / 18) ** 2) - 0.10 * smooth(40, 74, near(th, 0)))
    mask = parts[0]
    painted = mask.layers
    mask.layers = lambda c, h: painted(c, h) + [(smooth(-0.008, -0.014, c.slit), W.AMBER)]

    def snout(q):
        k = np.exp(-(q[..., 0] / 0.20) ** 2) * np.exp(-((q[..., 2] + 0.27) / 0.20) ** 2) * (q[..., 1] < 0)
        return q + np.stack([0 * k, -0.32 * k, -0.02 * k], -1)
    mask.moves.append(snout)
    nose = disc("Nose", (0, -1.095, -0.215), (0, -1, 0.55), 0.088, [(1, -0.04), (0.8, 0.02), (0, 0.03)], A.BLACK, 8)
    fangs = [G.horn(f"Fang{s}", [(s * 0.13, -1.0, -0.39), (s * 0.14, -1.02, -0.47), (s * 0.13, -0.99, -0.56)], 0.030, edge, 5, 6) for s in (-1, 1)]
    return parts + A.visor(nose, *fangs)


def ear(s, steel, edge, fur, coat, tall):
    """A steel ear cupped forward, rooted in a thick tuft of fur."""
    root, tip = (s * 0.43, -0.16, 0.52), (s * 0.66, 0.20, 0.62 + tall)
    inner = lambda c, h: [(smooth(0.075, 0.12, c.e) * smooth(0.95, 0.6, c.v), A.BLACK), (0.85 * smooth(0.028, 0.016, c.e), edge)]
    parts = [shard(f"Ear{s}", root, tip, 0.50, steel, (s * 0.42, -1, 0.25), thick=-0.09, belly=0.34, curl=-0.05, us=7, vs=(0, 0.2, 0.4, 0.6, 0.8, 1), rims="btlr", back=True, blunt=0.05,
                   relief=lambda c: ridge(c.e - 0.02, 0.022, 0.018), layers=inner)]
    ring = [(s * 0.17, -0.30, 0.72), (s * 0.40, -0.43, 0.62), (s * 0.66, -0.22, 0.46), (s * 0.68, 0.10, 0.44), (s * 0.46, 0.22, 0.66)]
    parts.append(roll(f"EarFur{s}", ring, lambda u: 0.125 * np.sin(np.pi * np.clip(0.12 + 0.76 * u, 0, 1)) ** 0.8 * (1 + 0.12 * np.sin(u * 31)), fur, us=10, sides=6, thick=0, **coat))
    return parts


def jaw():
    """A wolf's lower jaw, old and clean, hung under the steel muzzle: two branches meeting at the chin, teeth up, bound on with rivets and hide."""
    parts = []
    for s in (-1, 1):
        path = [(s * 0.865, -0.08, -0.12), (s * 0.835, -0.36, -0.33), (s * 0.645, -0.71, -0.52), (s * 0.32, -1.00, -0.60), (s * 0.07, -1.20, -0.575)]
        parts.append(roll(f"Jaw{s}", path, lambda u: 0.095 - 0.032 * np.sin(np.pi * np.clip(u, 0, 1)) ** 2 * (u > 0.5) - 0.012 * u, W.BONE, us=9, sides=6, relief=lambda c: 0.016 * (noise(c.x, c.y, 3, 4) - 0.5), thick=0))
        parts.append(shard(f"Ramus{s}", (s * 0.855, -0.22, -0.26), (s * 0.87, -0.02, 0.08), 0.24, W.BONE, (s, -0.3, 0), thick=0.05, belly=0.35, us=5, vs=(0, 0.3, 0.6, 1), rims="btlr", back=True, blunt=0.35))
        teeth = [((0.10, -1.205, -0.54), 0.27, 0.046), ((0.215, -1.09, -0.545), 0.10, 0.032), ((0.33, -0.985, -0.54), 0.125, 0.042), ((0.44, -0.875, -0.52), 0.14, 0.046), ((0.545, -0.76, -0.485), 0.12, 0.044)]
        for i, ((x, y, z), tall, wide) in enumerate(teeth):
            parts.append(roll(f"JawTooth{s}{i}", [(s * x, y, z - 0.02), (s * (x + 0.015), y - 0.02, z + tall * 0.55), (s * (x + (0.03 if i == 0 else 0)), y + 0.015, z + tall)], lambda u, w=wide: w * (1.02 - u) ** 0.6, W.BONE, us=4, sides=5, thick=0))
        for i, (x, y, z) in enumerate(((0.87, -0.09, -0.10), (0.855, -0.27, -0.27))):  # rivets through bone and steel
            parts.append(disc(f"Rivet{s}{i}", (s * (x + 0.055), y, z), (s, -0.25, 0), 0.052, [(1, -0.03), (0.85, 0.025), (0, 0.045)], RIM, 9))
        for i, d in enumerate((0.0,)):  # raw hide wound round the branch
            ring = [(s * (0.690 + d * 0.6) + s * 0.115 * math.cos(a) * 0.7, -0.58 + d + 0.115 * math.cos(a) * 0.55 * -1, -0.475 + d * -0.35 + 0.125 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 7)]
            parts.append(roll(f"Binding{s}{i}", ring, 0.045, PELT.trim, us=7, sides=4, thick=0))
    return A.visor(*parts)


def mane(p, coat):
    """A crest of real fur down the middle of the steel, and cheek fur breaking out from under the locks."""
    path = [(0, -0.52, 0.66), (0, -0.20, 0.86), (0, 0.22, 0.90), (0, 0.60, 0.72), (0, 0.84, 0.36), (0, 0.92, -0.05)]
    thick = lambda u: 0.27 * np.sin(np.pi * np.clip(0.06 + 0.86 * u, 0, 1)) ** 0.7
    parts = [roll("Crest", path, thick, p.fur, us=15, sides=7, thick=0, **coat)]
    for s in (-1, 1):
        span = (44, 112) if s > 0 else (-112, -44)
        parts.append(H.pelt(f"CheekFur{s}", [(-0.78, 1.00, 1.04), (-0.46, 0.94, 0.98), (-0.10, 0.80, 0.84), (0.12, 0.71, 0.73)], span, p, us=13, n=2.6, ragged=0.17 + 0.01 * s, size=0.24))
    return parts


def helm():
    p = PELT
    skin = H.tufts(p.tip, 0.20, 0.06)
    parts = [limb("Skull", SKULL[1:], FULL, 2.6, us=17, vs=5, tone=STEEL, rims="b", thick=0.045)]
    parts.append(H.pelt("NapeFur", [(-1.05, 0.96, 1.10), (-0.55, 0.88, 0.96), (-0.12, 0.76, 0.80), (0.20, 0.70, 0.72)], (72, 288), p, us=23, n=2.6, ragged=0.18, size=0.30))
    parts.append(H.pelt("Scruff", [(-0.52, 0.93, 1.03), (-0.10, 0.88, 0.96), (0.30, 0.78, 0.84), (0.52, 0.66, 0.69)], (98, 262), p, us=17, n=2.6, ragged=0.15, size=0.26))
    parts += muzzle(STEEL, RIM) + jaw() + mane(p, H.tufts(p.tip, 0.24, 0.06, 7))
    for s in (-1, 1):
        for i, (path, wide) in enumerate((([(58, -0.30), (88, -0.44), (118, -0.62)], 0.32), ([(56, -0.04), (92, -0.14), (130, -0.32)], 0.36), ([(48, 0.24), (90, 0.16), (138, -0.02)], 0.38))):
            parts.append(lock(f"Lock{s}{i}", [(s * t, z) for t, z in path], wide, STEEL, RIM, (0.09 + 0.015 * i, 0.15), 0.03))
        crown = C.crown_leaf(f"Crown{s}", (10, 146), s * 27, 44, 0.035)
        crown.tone, skin_of = STEEL, swept(RIM)
        crown.relief, crown.layers = skin_of["relief"], skin_of["layers"]
        parts.append(crown)
        parts += ear(s, STEEL, RIM, p.fur, skin, 0.62)
    return parts


def torso():
    """A wolfskin coat under one breastplate of steel locks; a great fur mantle lies over both."""
    p = PELT
    parts = [H.core(p), G.shell(STEEL, lambda c: A.border(c, 0.045, 0.026, 0.015, "bt")[0], lambda c, h: [(G.rim_of(c, 0.045, "bt"), RIM)], keel=0.05)]
    for i, (t, half, foot, top, out) in enumerate(((-62, 30, -0.62, 0.30, 0.03), (62, 30, -0.62, 0.30, 0.03), (0, 34, -0.78, 0.28, 0.05), (-33, 30, -0.36, 0.62, 0.085), (33, 30, -0.36, 0.62, 0.085))):  # locks lapping downward like a wolf's chest
        parts.append(limb(f"Chest{i}", [(foot, 1.0 + out, 0.62 + out), ((foot + top) / 2, 1.03 + out, 0.665 + out), (top, 1.02 + out, 0.65 + out)], (t - half, t + half), 5, us=7, vs=6, tone=STEEL, rims="btlr", thick=0.045, sides=lambda v, h=half: h * 0.96 * (1 - min(v / 0.62, 1)) ** 1.5, **swept(RIM)))
    parts.append(H.pelt("Mantle", [(0.10, 1.10, 0.80), (0.40, 1.09, 0.84), (0.66, 1.04, 0.86), (0.84, 0.95, 0.84)], (30, 330), p, us=33, n=4.0, ragged=0.20, size=0.28, low=H.rounded(30)))
    parts.append(H.pelt("MantleTop", [(0.46, 1.05, 0.86), (0.68, 1.02, 0.88), (0.90, 0.92, 0.84), (0.98, 0.80, 0.76)], (40, 320), p, us=29, n=4.0, ragged=0.14, size=0.24, low=H.rounded(40)))
    parts += H.belt(p)
    for t in (-104, -56, 56, 104):  # steel locks over fur on the hips
        parts.append(H.pelt(f"HipFur{t}", [(-1.55, 1.13, 0.74), (-1.15, 1.07, 0.67), (-0.78, 1.02, 0.61)], (t - 27, t + 27), p, us=9, n=5, ragged=0.13, size=0.24))
        parts.append(limb(f"Hip{t}", [(-1.42, 1.19, 0.80), (-1.12, 1.13, 0.73), (-0.88, 1.08, 0.67)], (t - 21, t + 21), 5, us=5, vs=5, tone=STEEL, rims="btlr", back=True, thick=0.045, sides=lambda v: 20 * (1 - min(v / 0.6, 1)) ** 1.4, **swept(RIM)))
    return parts + [H.tusk("Fang", [(0, -0.80, 0.40), (0.02, -0.84, 0.20), (-0.02, -0.80, 0.0)], 0.062), disc("FangCap", (0, -0.82, 0.40), (0, -1, 0.3), 0.075, [(1, -0.03), (0.9, 0.03), (0, 0.045)], RIM, 8)]


def pauldron():
    """Fur to the elbow, three steel locks lying on it."""
    p = PELT
    parts = H.furred(p, -0.14, 0.26)
    for i, (t, foot, out) in enumerate(((36, -0.10, 0.80), (144, -0.10, 0.80), (90, -0.34, 0.835))):
        parts.append(limb(f"Lock{i}", [(foot, out + 0.05, out + 0.04), (foot + 0.36, out + 0.02, out + 0.01), (0.50, out - 0.03, out - 0.04), (0.74, 0.60, 0.60), (0.92, 0.03, 0.03)], (t - 42, t + 42), 3.2, us=7, vs=7, tone=STEEL, rims="blr", back=True, thick=0.05, sides=lambda v: 40 * (1 - min(v / 0.45, 1)) ** 1.4, **swept(RIM)))
    return parts


def bracer():
    return H.ARMS["Wolf"](PELT) + [limb("Vane", [(-0.46, 0.66, 0.66), (0.0, 0.68, 0.68), (0.46, 0.70, 0.70)], (42, 138), 5, us=7, vs=6, tone=STEEL, rims="btlr", back=True, thick=0.05, sides=lambda v: 44 * (0.92 * (1 - min(v / 0.62, 1)) ** 1.3 + 0.10 * v), **swept(RIM))]


def greave():
    return H.tall_boot(PELT, 2, True) + [limb("Shin", [(-0.46, 0.63, 0.67), (0.0, 0.65, 0.70), (0.52, 0.68, 0.74)], (-40, 40), 5, us=7, vs=6, tone=STEEL, rims="btlr", back=True, thick=0.05, sides=lambda v: 38 * (0.92 * (1 - min(v / 0.62, 1)) ** 1.3 + 0.10 * v), **swept(RIM))]


BUILDERS = {"Steelmaw": {"Helm": helm, "Torso": torso, "Pauldron": pauldron, "Bracer": bracer, "Glove": lambda: H.gloves(PELT), "Cuisse": lambda: H.breeches(PELT), "Greave": greave, "Boot": lambda: H.shoes(PELT)}}
DRAPES = {"Steelmaw": [("SplitSkirtLong", "#4A4644")]}
HINGES = {"SteelmawHelm": A.hinge(0.14)}
_T = S.tables(BUILDERS)
_T.size.update(SteelmawHelm=1024)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
