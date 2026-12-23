"""The realms' armours, the female versions, second part: Fell-Legion, Vessina Veil, Arrendell Grownwood, Aesir Runescale, Auramvale Gladiator.

Purpose: as armour_ladies_realms.py.
Fell-Legion = a long parade coat closed with rib bones, thin green seams; an iron crown like a broken skyline and a jaw of bone.
Vessina Veil = a battledress, its wine skirt pinned up on one side; a tall comb of house glass carries the lace veil.
Arrendell Grownwood = bark spirals round the body into a skirt of living leaves; a garland in flower lies on her hair, ivy hanging from it.
Aesir Runescale = a coat of rune scales to the knee under a deep fur mantle; a ridged helm with folded raven wings.
Auramvale Gladiator = one fully armoured arm, a plated kilt and a long sash; a bronze crest that ends above the brow in a griffin's head.
Dependencies: armour_realms.py (tones and motifs), armour_ladies_legend.py, armour_ladies_hunt.py, armour_ladies_myth.py, armour_ladies_realms.py (shared shapes), lady_kit.py, panel_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN, EARS_ONLY (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_head_fit
import armour_ladies_hunt as L
import armour_ladies_road as R
import armour_lady_helms as W
import armour_mithral as M
import armour_realms as Z
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_cuts import shade
from armour_ladies_legend import arm_plate, body, cap, forearm, rad, shin, shoes
from armour_ladies_myth import drawn_in, out_at, rim_of
from armour_ladies_realms import GOLD, edge, knee, quilt, to_cheeks
from armour_regalia import runes, shingle
from armour_smith import FULL, near
from plate import disc, groove, limb, noise, ridge, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
SNUG = Y.SNUG


# ===================================================================================== Fell-Legion
BLACK, BONE, RIM, WOOL = Z.FE_BLACK, Z.FE_BONE, Z.FE_EDGE, Z.FELL.cloth
PANES = tuple(K.Tone(a, b, c, rough=0.12, metal=0.0, streak=0.0, mottle=0.18, shine=0.35, edge=0.2) for a, b, c in (("#5E1022", "#B4485C", "#2A060E"), ("#1B2E5C", "#5C78B8", "#0A1228"), ("#8E5A14", "#DCA650", "#432806"), ("#1D4A34", "#5A9A78", "#0A2016")))  # wine, night blue, amber, bottle green
FIRE = replace(Z.FE_EDGE, base="#2E8A58", light="#7CE0A4", dark="#0E3A24", metal=0.0)


def seams(c, count=6, wide=0.010):
    """Thin green lines where the coat is closed."""
    return smooth(wide, wide * 0.5, np.abs(((c.u * count) % 1) - 0.5) * c.width / count) * smooth(0.02, 0.06, np.minimum(c.eb, c.et))


def bone(name, path, r, us=9):
    return roll(name, path, lambda u: r * np.interp(u, [0, 0.08, 0.3, 0.7, 0.92, 1], [0.9, 1.25, 0.75, 0.75, 1.20, 0.7]), BONE, us=us, sides=7, relief=lambda c: 0.006 * noise(c.x, c.y, 6, 5))


def fell_helm():
    """A crown like a broken skyline: tall iron spires lean over her left temple, fire in their slits, and fall away to stumps on the other side, and the lower jaw of a skull laid along her own."""
    parts = [limb("Band", [(0.260, 0.790, 0.732), (0.34, 0.812, 0.754), (0.44, 0.800, 0.744)], FULL, 2.2, us=25, vs=4, tone=BLACK, at=SNUG, rims="bt", back=True, thick=0.05, low=Y.nape(0.10), high=Y.nape(0.08), relief=lambda c: 0.014 * rim_of(c, 0.030, "bt"), layers=lambda c, h: [(rim_of(c, 0.028, "bt"), RIM)])]
    # a broken skyline: tall spires lean together over her left temple and fall away to stumps on the other side
    for i, (t, h, r_) in enumerate(((58, 1.02, 0.088), (36, 0.72, 0.074), (82, 0.80, 0.080), (14, 0.50, 0.068), (106, 0.56, 0.074), (-7, 0.33, 0.064), (131, 0.38, 0.066), (-28, 0.21, 0.066), (158, 0.25, 0.066), (-52, 0.12, 0.072), (-80, 0.09, 0.076), (-110, 0.13, 0.070), (-145, 0.10, 0.074), (-174, 0.17, 0.066))):
        a = np.array(W.skin(t, 0.40 - 0.09 * smooth(80, 150, abs(t)), 0.040))
        o = np.array(out_at(t))
        lean = np.array((0.17 * h, 0.12 * h, 0.0))  # all of them lean the same way, as after one blow
        at = lambda f, a=a, lean=lean, h=h: tuple(a + lean * f ** 1.4 + (0, 0, h * f))
        if h > 0.3:
            parts.append(roll(f"Spire{i}", [at(0), at(0.34), at(0.38), at(0.70), at(1.0)], lambda u, r_=r_: r_ * np.interp(u, [0, 0.33, 0.37, 0.43, 0.70, 0.74, 1], [1.0, 0.84, 1.10, 0.72, 0.50, 0.40, 0.04]), BLACK, us=[0, 0.33, 0.37, 0.43, 0.70, 0.74, 1], sides=4, relief=lambda c: 0.010 * noise(c.x, c.y, 6, 3)))
            k = a + o * (r_ * 0.86) + (0, 0, 0.05)
            parts.append(shard(f"Slit{i}", tuple(k), tuple(k + lean * 0.10 + (0, 0, 0.16 + 0.08 * h)), 0.044, FIRE, tuple(o), thick=0.012, belly=0.5))
        else:  # broken off
            parts.append(roll(f"Stump{i}", [at(0), at(0.8), at(1.0)], lambda u, r_=r_: r_ * np.interp(u, [0, 0.80, 1], [1.0, 0.86, 0.30]), BLACK, us=[0, 0.8, 1], sides=4, relief=lambda c: 0.022 * noise(c.x, c.y, 9, 3), layers=lambda c, h_: [(smooth(0.72, 0.86, c.v), RIM)]))
    # the jaw: bone along her own, teeth up to under her lip; the mouth stays free above it
    teeth = lambda c: smooth(0.030, 0.038, np.abs((c.u * 13) % 1 - 0.5) * c.width / 13) * smooth(0.16, 0.13, c.et)
    jaw = limb("Jaw", [(-0.670, 0.630, 0.655), (-0.55, 0.670, 0.690), (-0.42, 0.675, 0.680)], (-92, 92), 2.3, us=23, vs=4, tone=BONE, rims="btlr", back=True, thick=0.045, high=lambda th: 0.34 * smooth(48, 92, near(th, 0)), relief=lambda c: 0.012 * (noise(c.x, c.y, 5, 6) - 0.5) - 0.018 * teeth(c) + 0.010 * rim_of(c, 0.03, "blr"), layers=lambda c, h: [(0.85 * teeth(c), A.BLACK)])
    parts.append(jaw)
    return parts + [disc("StoneRim", tuple(W.skin(0, 0.345, 0.085)), (0, -1, 0.05), 0.110, [(1, -0.03), (0.94, 0.032), (0.74, 0.036), (0.64, 0.012), (0, 0.0)], RIM, 6), disc("Stone", tuple(W.skin(0, 0.345, 0.092)), (0, -1, 0.05), 0.070, [(1, 0.0), (0.75, 0.036), (0, 0.050)], A.GEM, 8)]


def fell_torso():
    """The parade coat: close, black, a high collar; six rib bones close it down the front like frogging, each on a green cord."""
    parts = [Y.bodice(WOOL), Y.neck(WOOL, 0.88)]
    dart = lambda c: smooth(0.010, 0.005, np.abs(np.abs(c.P[..., 0]) - 0.52 + 0.18 * smooth(0.6, -0.5, c.P[..., 2])))
    parts.append(L.fitted("Coat", WOOL, 0.050, -0.62, 0.82, relief=lambda c: 0.010 * (noise(c.x, c.y, 1.5, 4) - 0.5) - 0.010 * dart(c) - 0.016 * smooth(0.012, 0.004, np.abs(c.P[..., 0])), layers=lambda c, h: [(np.maximum(dart(c), smooth(0.010, 0.005, np.abs(c.P[..., 0]))), FIRE)]))
    for i, (z, w) in enumerate(((0.62, 0.42), (0.42, 0.50), (0.22, 0.48), (0.02, 0.40), (-0.18, 0.32), (-0.38, 0.26))):
        for s in (-1, 1):
            parts.append(bone(f"Rib{i}{s}", [body(s * w, z + 0.10, 0.075), body(s * w * 0.6, z + 0.05, 0.105), body(s * 0.055, z, 0.115)], 0.040, 8))
        parts.append(disc(f"Toggle{i}", body(0, z - 0.005, 0.120), (0, -1, 0), 0.052, [(1, -0.01), (0.85, 0.028), (0, 0.040)], RIM, 8))
    parts.append(limb("Collar", [(0.76, 0.720, 0.590), (0.86, 0.720, 0.650), (0.96, 0.770, 0.740)], (24, 336), 2.6, us=21, vs=4, tone=WOOL, rims="btlr", back=True, thick=0.05, high=lambda th: 0.24 * smooth(120, 30, near(th, 180)), relief=lambda c: 0.012 * rim_of(c, 0.026, "tlr"), layers=lambda c, h: [(rim_of(c, 0.024, "tlr"), FIRE)]))
    for i in range(4):  # the spine worn outside
        a = body(0, 0.60 - 0.26 * i, 0.09, True)
        parts.append(disc(f"Spine{i}", a, (0, 1, 0), 0.125, [(1, -0.04), (0.8, 0.040), (0.4, 0.070), (0, 0.060)], BONE, 6, back=True, edge=lambda d: 1 + 0.22 * np.cos(np.radians(d) * 2)))
    parts += [Y.yoke(WOOL), Y.ring("Belt", -0.60, 0.17, 0.088, Z.FELL.leather, lip=0.0, rims="bt", back=True, thick=0.045, relief=lambda c: 0.012 * rim_of(c, 0.022, "bt"), layers=lambda c, h: [(rim_of(c, 0.018, "bt"), RIM)])]
    at = body(0, -0.51, 0.125)
    return parts + [disc("Buckle", at, (0, -1, 0), 0.125, [(1, -0.04), (0.94, 0.034), (0.72, 0.038), (0.62, 0.010), (0, 0.012)], BLACK, 6), disc("BuckleStone", (at[0], at[1] - 0.012, at[2]), (0, -1, 0), 0.070, [(1, 0.0), (0.75, 0.036), (0, 0.050)], A.GEM, 8)]


def fell_pauldron():
    """A round black plate, five finger bones lying over it as if a hand had stayed there."""
    e = edge(RIM, 0.030, "b")
    parts = [Y.sleeve(WOOL), cap(BLACK, e["relief"], e["layers"], 0.24, 0.035)]
    for i, y in enumerate((-0.42, -0.21, 0.0, 0.21, 0.42)):
        parts.append(bone(f"Finger{i}", [(0.20, y * 0.55, 0.830), (0.46, y * 0.85, 0.830), (0.665, y, 0.66)], 0.038, 7))
        parts.append(bone(f"Tip{i}", [(0.675, y, 0.63), (0.700, y * 1.03, 0.46), (0.690, y * 1.05, 0.30 - 0.05 * (i == 2))], 0.032, 6))
    return parts + [arm_plate("Band", BLACK, [(-0.16, 0.590, 0.588), (0.02, 0.605, 0.600), (0.14, 0.600, 0.596)], e["relief"], lambda c, h: [(rim_of(c, 0.026, "bt"), RIM)], None, 90)]


def fell_bracer():
    e = edge(RIM, 0.028, "bt")
    return [*Y.under(WOOL), Y.drum(A.ELBOW, WOOL), forearm(BLACK, e["relief"], e["layers"], 0.24), *[bone(f"Bone{i}", [(0.612, y, -0.40), (0.630, y, -0.10), (0.650, y * 0.8, 0.22 - 0.05 * abs(i - 1))], 0.036, 7) for i, y in enumerate((-0.20, 0.0, 0.20))]]


def fell_cuisse():
    return [Y.hose(WOOL, relief=lambda c: 0.010 * (noise(c.x, c.y, 1.6, 4) - 0.5) - 0.010 * smooth(0.012, 0.005, np.abs(c.u - 0.75) * c.width), layers=lambda c, h: [(smooth(0.012, 0.006, np.abs(c.u - 0.75) * c.width), FIRE)])]


def fell_greave():
    e = edge(RIM, 0.030, "bt")
    parts = [Y.hose(WOOL, True), Y.drum(A.KNEE, WOOL), shin(BLACK, lambda c: e["relief"](c) + ridge(np.abs(c.P[..., 0]), 0.05, 0.020) * (c.P[..., 1] < 0), e["layers"], 0.0)]
    return parts + [knee(BLACK, RIM)] + [bone(f"Rib{i}{s}", [(s * 0.46, -0.600, 0.20 - 0.18 * i), (s * 0.24, -0.660, 0.12 - 0.18 * i), (s * 0.04, -0.680, 0.06 - 0.18 * i)], 0.030, 6) for i in range(3) for s in (-1, 1)]


# ===================================================================================== Vessina Veil
WINE, JET, IRON, LACE, CREAM = Z.VE_WINE, Z.VE_BLACK, Z.VE_IRON, Z.VE_LACE, Z.VE_COAT.lining
DUSK = replace(WINE, base="#3C1420")


def vessina_helm():
    """The high comb of Vessina, a fan of coloured house glass in black iron, stands behind her pinned hair; the lace falls from it over her shoulders."""
    parts = []
    root = np.array((0, SNUG[1] + 0.16, 0.66))
    n, spread = 9, rad(76)
    dirs = lambda a: np.array((math.sin(a), 0.10 * math.cos(a), math.cos(a)))
    long = lambda a: 0.80 - 0.14 * (a / spread) ** 2
    for i in range(n):  # panes
        a0, a1 = -spread + 2 * spread * i / n, -spread + 2 * spread * (i + 1) / n
        mid = (a0 + a1) / 2
        tone = PANES[i % 4]
        for f in (-1, 1):
            def pane(u, v, a0=a0, a1=a1, mid=mid, f=f):
                a = a0 + (a1 - a0) * (u if f > 0 else 1 - u)
                d = np.stack([np.sin(a), 0.10 * np.cos(a), np.cos(a)], -1)
                r = (0.24 + (long(mid) - 0.24 + 0.06 * np.sin(np.pi * np.clip(u, 0, 1))) * v)
                return root + d * r[..., None] + np.array((0, -0.012 * f, 0))
            parts.append(K.surface(f"Pane{i}{f}", pane, 5, 4, tone, thick=0.01, rims="", relief=lambda c: 0.010 * (noise(c.x, c.y, 3, 5) - 0.5), layers=lambda c, h, i=i: [(smooth(0.42, 0.40, c.v) * 1.0, PANES[(i + 2) % 4]), (smooth(0.014, 0.008, np.abs(c.v - 0.42) * 0.55), IRON)]))
    for i in range(n + 1):
        a = -spread + 2 * spread * i / n
        parts.append(roll(f"Lead{i}", [tuple(root + dirs(a) * 0.20), tuple(root + dirs(a) * (long(a) + 0.03))], lambda u: 0.022 + 0.004 * np.asarray(u), IRON, us=3, sides=5))
        parts.append(disc(f"Point{i}", tuple(root + dirs(a) * (long(a) + 0.05) + (0, -0.02, 0)), (0, -1, 0), 0.044, [(1, -0.03), (0.85, 0.014), (0, 0.030)], GOLD, 7, back=True))
    for r, wd in ((0.235, 0.030), (0.52, 0.018)):
        parts.append(roll(f"Arc{r}", [tuple(root + dirs(a) * r) for a in np.linspace(-spread, spread, 13)], wd, IRON, us=17, sides=5))
    rim = [tuple(root + dirs(a) * (long(-spread + 2 * spread * (min(int((a + spread) / (2 * spread) * n), n - 1) + 0.5) / n) + 0.06 * abs(math.sin(math.pi * (a + spread) / (2 * spread) * n)))) for a in np.linspace(-spread, spread, 4 * n + 1)]
    parts.append(roll("Rim", rim, 0.024, IRON, us=4 * n + 1, sides=5))
    net = lambda c: Z.lace(c, 0.15)
    parts.append(limb("Seat", [(0.44, 0.560, 0.500), (0.58, 0.600, 0.540), (0.72, 0.500, 0.440)], (100, 260), 2.2, us=11, vs=3, tone=IRON, at=(0, SNUG[1] + 0.12), rims="btlr", back=True, thick=0.05, relief=lambda c: 0.014 * np.abs(np.sin(c.x * 22)), layers=lambda c, h: [(rim_of(c, 0.024), GOLD)]))

    def veil(u, v):  # from the comb's points back and down, spreading over the shoulders
        a = (2 * u - 1) * spread * 0.98
        top = root + np.stack([np.sin(a), 0.10 * np.cos(a), np.cos(a)], -1) * (0.74 - 0.12 * (2 * u - 1) ** 2)[..., None] + np.array((0, 0.035, 0))
        th = np.radians(180 - (2 * u - 1) * 78)
        foot = np.stack([0.93 * np.sin(th), SNUG[1] - 0.92 * np.cos(th) + 0.10, -0.92 - 0.22 * np.cos((2 * u - 1) * np.pi / 2)], -1)
        over = np.stack([0.90 * np.sin(th), SNUG[1] - 0.86 * np.cos(th), 0.10 + 0 * u], -1)
        w = v[..., None]
        q = (1 - w) ** 2 * top + 2 * w * (1 - w) * (over + np.array((0, 0.20, 0.62))) + w ** 2 * foot
        return q + np.stack([0 * u, 0.045 * np.cos(u * 2 * np.pi * 8) * v, 0 * u], -1)
    edge_ = lambda c: smooth(0.075, 0.060, np.minimum(c.et, c.es))
    parts.append(K.surface("Veil", veil, 33, [0, 0.10, 0.22, 0.36, 0.52, 0.68, 0.84, 1], LACE, thick=0.025, rims="btlr", back=True, relief=lambda c: 0.010 * net(c) + 0.010 * edge_(c), layers=lambda c, h: [(0.75 * net(c), replace(WINE, base="#8E3A50")), (0.9 * edge_(c), GOLD)]))
    at = np.array(W.skin(-62, 0.34, 0.10))  # a glass rose over one ear
    parts += [disc("Rose", tuple(at), out_at(-62, 0.15), 0.185, [(1, -0.05), (0.92, 0.030), (0.62, 0.075), (0.3, 0.055), (0, 0.085)], PANES[0], 15, relief=lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 5 + c.v * 5)))] + [shard(f"RoseLeaf{i}", tuple(at), tuple(at + np.array(q)), 0.13, PANES[3], out_at(-62, 0.2), thick=0.025, belly=0.45, rims="btlr", back=True) for i, q in enumerate(((-0.06, 0.24, 0.16), (0.02, 0.22, -0.20)))]
    return parts


def stripes(c, count, wide=0.10):
    return smooth(wide, wide * 0.7, np.abs(((c.u * count) % 1) - 0.5))


def vessina_torso():
    """A wine doublet with a pointed waist, cream showing in its slashes, a ruff of lace round the throat and the window of her house on a chain."""
    parts = [Y.bodice(WINE), Y.neck(CREAM, 0.86)]
    slash = lambda c: smooth(0.036, 0.022, np.abs(np.abs(c.P[..., 0]) - 0.24 - 0.30 * smooth(-0.4, 0.7, c.P[..., 2]))) * smooth(-0.44, -0.30, c.P[..., 2]) * smooth(0.70, 0.56, c.P[..., 2]) * (c.P[..., 1] < 0)
    parts.append(L.fitted("Doublet", WINE, 0.055, -0.62, 0.80, rims="b", low=lambda th: -0.18 * np.clip(1 - near(th, 0) / 34, 0, 1), relief=lambda c: -0.022 * slash(c) + 0.012 * smooth(0.055, 0.045, np.abs(slash(c) - 0.5)) + 0.012 * rim_of(c, 0.030, "b"), layers=lambda c, h: [(slash(c), CREAM), (smooth(0.35, 0.10, np.abs(slash(c) - 0.5)), GOLD), (rim_of(c, 0.028, "b"), GOLD)]))
    parts += [disc(f"Button{i}", body(0, 0.50 - 0.17 * i, 0.090), (0, -1, 0), 0.042, [(1, -0.01), (0.85, 0.026), (0, 0.036)], GOLD, 8) for i in range(6)]
    wave = lambda th, z: 0.050 * np.where(np.round((np.asarray(th) + 180) / 360 * 40).astype(int) % 2, 1, -1) * 1.0
    parts.append(limb("Ruff", [(0.78, 0.640, 0.560), (0.87, 0.860, 0.790), (0.95, 0.660, 0.620)], FULL, 2.5, us=41, vs=3, tone=CREAM, rims="bt", back=True, thick=0.025, bulge=lambda th, z: 0.0 * z, high=lambda th: 0.04 * np.where(np.round((np.asarray(th) + 180) / 360 * 40).astype(int) % 2, 1, -1), low=lambda th: 0.03 * np.where(np.round((np.asarray(th) + 180) / 360 * 40).astype(int) % 2, 1, -1), relief=lambda c: 0.006 * np.sin(c.y * 60), layers=lambda c, h: [(0.7 * smooth(0.03, 0.02, np.abs(c.v - 0.5) * c.height), GOLD)]))
    at = body(0.30, 0.20, 0.125)
    parts += Z.glass_window("House", at, 0.200)
    parts.append(roll("Chain", [body(0.62, 0.70, 0.09), body(0.44, 0.44, 0.115), (at[0], at[1] + 0.01, at[2] + 0.21), body(0.02, 0.36, 0.115), body(-0.42, 0.52, 0.10), body(-0.64, 0.70, 0.09)], 0.020, GOLD, us=21, sides=5, relief=lambda c: 0.009 * np.sin(c.y * 70)))
    parts += [Y.yoke(WINE), Y.ring("Belt", -0.62, 0.12, 0.088, JET, lip=0.0, rims="bt", back=True, thick=0.04, low=lambda th: -0.14 * np.clip(1 - near(th, 0) / 40, 0, 1), high=lambda th: -0.14 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=lambda c: 0.012 * rim_of(c, 0.022, "bt"), layers=lambda c, h: [(rim_of(c, 0.018, "bt"), GOLD)])]
    pin = body(-0.52, -0.62, 0.17)  # the rose that pins the skirt up
    return parts + [disc("PinRim", pin, (-0.4, -1, 0), 0.150, [(1, -0.04), (0.94, 0.030), (0.74, 0.034), (0.64, 0.010), (0, 0.0)], GOLD, 12), disc("PinRose", (pin[0] - 0.006, pin[1] - 0.015, pin[2]), (-0.4, -1, 0), 0.105, [(1, 0.0), (0.7, 0.050), (0.35, 0.040), (0, 0.062)], PANES[0], 12, relief=lambda c: 0.020 * np.abs(np.sin(c.u * math.pi * 5 + c.v * 5)))]


def vessina_pauldron():
    """A small slashed puff, gathered in a gold band."""
    puff = limb("Puff", [(0.06, 0.590, 0.588), (0.20, 0.690, 0.680), (0.46, 0.715, 0.705), (0.66, 0.640, 0.635), (0.78, 0.38, 0.38), (0.830, 0.004, 0.004)], FULL, 3.4, us=29, vs=8, tone=WINE, rims="b", back=True, thick=0.035, low=lambda th: 0.10 * A.window(th, -90, 50, 24), relief=lambda c: 0.050 * np.abs(np.cos(c.u * math.pi * 9)) ** 0.6 * smooth(0, 0.12, c.v), layers=lambda c, h: [(smooth(0.13, 0.07, np.abs(((c.u * 9) % 1) - 0.5)) * smooth(0.02, 0.14, c.v) * smooth(0.95, 0.78, c.v), CREAM)])
    band = limb("Band", [(0.02, 0.590, 0.588), (0.07, 0.606, 0.604), (0.12, 0.592, 0.590)], FULL, 7, us=A.BOX, vs=3, tone=GOLD, rims="bt", back=True, thick=0.03)
    return [Y.sleeve(WINE, relief=lambda c: 0.012 * np.abs(np.sin(c.u * math.pi * 22))), puff, band]


def vessina_bracer():
    n = 33
    zig = lambda th: 0.035 * np.where(np.round((np.asarray(th) + 180) / 360 * (n - 1)).astype(int) % 2, 1, -1)
    frill = limb("Frill", [(-0.56, 0.690, 0.690), (-0.46, 0.640, 0.640), (-0.36, 0.590, 0.590)], FULL, 6, us=n, vs=3, tone=CREAM, rims="b", back=True, thick=0.025, low=zig, relief=lambda c: 0.006 * np.sin(c.y * 60), layers=lambda c, h: [(0.7 * smooth(0.024, 0.016, c.eb), GOLD)])
    e = edge(GOLD, 0.026, "bt")
    net = lambda c: Z.lace(c, 0.15) * smooth(0.03, 0.05, np.minimum(c.eb, c.et))
    return [*Y.under(WINE), Y.drum(A.ELBOW, WINE), frill, forearm(JET, lambda c: e["relief"](c) + 0.008 * net(c), lambda c, h: [(0.8 * net(c), WINE), (rim_of(c, 0.026, "bt"), GOLD)], 0.20, rows=((-0.38, 0.590, 0.590), (-0.10, 0.604, 0.604), (0.12, 0.615, 0.618)))]


def vessina_cuisse():
    return [Y.hose(DUSK, relief=lambda c: 0.012 * (noise(c.x, c.y, 1.6, 4) - 0.5)), Y.full("Breeches", [(-0.66, 0.556, 0.560), (-0.40, 0.605, 0.610), (0.10, 0.590, 0.595), (0.42, 0.552, 0.556)], DUSK, 0.02, 9, 0.036)]


def vessina_greave():
    """Tall fencing boots with a turned top and a row of small gold buttons."""
    top = limb("Top", [(0.08, 0.600, 0.640), (0.26, 0.628, 0.690), (0.44, 0.640, 0.680)], FULL, 9, us=A.BOX, vs=4, tone=WINE, rims="bt", back=True, thick=0.04, high=lambda th: 0.10 * np.clip(1 - near(th, 0) / 50, 0, 1) - 0.12 * smooth(110, 170, near(th, 0)), relief=lambda c: 0.012 * rim_of(c, 0.028, "bt"), layers=lambda c, h: [(rim_of(c, 0.026, "bt"), GOLD)])
    return [Y.hose(DUSK, True), Y.drum(A.KNEE, DUSK), shin(JET, lambda c: 0.012 * (noise(c.x, c.y, 1.6, 4) - 0.5), None, 0.0, "Boot"), top] + [disc(f"Button{i}", (0.578, -0.10, -0.62 + 0.15 * i), (1, 0, 0), 0.034, [(1, 0), (0.85, 0.024), (0, 0.032)], GOLD, 7) for i in range(5)]


# ===================================================================================== Arrendell Grownwood
WOOD, PALE, LEAF, MOSS = Z.AD_WOOD, Z.AD_PALE, Z.AD_LEAF, Z.AD_MOSS
FERN = replace(Z.ARRENDELL.cloth, base="#4E5E36")
YOUNG = replace(LEAF, base="#7C9C46", light="#CDE48C")
PETAL = K.Tone("#E6D8DC", "#FFFFFF", "#A87A8C", rough=0.6, metal=0.0, streak=0.0, mottle=0.05, shine=0.05, edge=0.3)


def spiral(name, path, wide, tone=PALE, **kw):
    """A strip of bark growing round the body."""
    return K.ribbon(name, path, wide, tone, across=kw.pop("across", (0, 0, 1)), us=kw.pop("us", 25), vs=4, bow=0.045, thick=0.05, rims="btlr", relief=lambda c: Z.grain(c) + 0.014 * rim_of(c, 0.030, "bt"), layers=lambda c, h: [(0.85 * smooth(0.5, 0.85, noise(c.x, c.y, 2.0, 21) + 0.6 * smooth(0.10, 0.0, c.et) - 0.2), MOSS)], **kw)


def leaflet(name, at, tip, width, out, tone=None, vs=(0, 0.4, 0.75, 1)):
    """Z.leaf for a set that is all leaves: a quarter of the triangles, the veins and the pale edge are in the picture."""
    vein = lambda c: 0.014 * np.abs(np.sin((c.v * 7 + np.abs(c.u - 0.5) * 5) * math.pi)) - 0.016 * smooth(0.03, 0.0, np.abs(c.u - 0.5))
    return shard(name, at, tip, width, tone or LEAF, out, thick=0.03, belly=0.42, us=3, vs=vs, curl=0.06, rims="", back=True, relief=vein, layers=lambda c, h: [(0.6 * np.maximum(smooth(0.022, 0.010, c.es), smooth(0.02, 0.008, np.abs(c.u - 0.5) * width)), YOUNG)])


def flower(name, at, out, r=0.12, back=True):
    """Five pale petals round a gold heart."""
    at, o = np.array(at, float), np.array(out, float)
    o /= np.linalg.norm(o)
    side = np.cross(o, (0.1, 0.2, 1.0))
    side /= np.linalg.norm(side)
    up = np.cross(side, o)
    parts = []
    for i in range(5):
        a = 2 * math.pi * i / 5
        d = math.cos(a) * side + math.sin(a) * up
        parts.append(shard(f"{name}P{i}", tuple(at + d * r * 0.10), tuple(at + d * r + o * r * 0.28), r * 0.95, PETAL, tuple(o), thick=0.015, belly=0.62, us=3, vs=(0, 0.6, 1), blunt=0.35, rims="", back=back))
    return parts + [disc(name + "Heart", tuple(at + o * 0.02), tuple(o), r * 0.26, [(1, 0.0), (0, 0.034)], GOLD, 6)]


def arrendell_helm():
    """A garland that never stopped growing: twisted vine lies tilted on her hair, thick with blossom over the left temple, thinning to buds behind the right ear, and ivy hangs from it into her hair."""
    height = lambda t: 0.36 - 0.10 * (1 - math.cos(rad(t))) / 2 + 0.06 * math.sin(rad(t))  # higher on the side of the blossom
    parts = []
    rope = lambda c: ((c.y * 5.5 + c.u * 3) % 1)  # three vines wound round one another, carved in one cord
    way = [tuple(np.array(W.skin(t, height(t) + 0.016 * math.sin(rad(t * 5)), 0.040 + 0.012 * math.cos(rad(t * 7))))) for t in np.linspace(-180, 180, 25)]
    parts.append(roll("Vine", way, 0.062, WOOD, us=25, sides=6, relief=lambda c: 0.034 * np.sqrt(np.abs(np.sin(np.pi * rope(c)))), layers=lambda c, h: [(0.9 * smooth(0.30, 0.02, np.minimum(rope(c), 1 - rope(c))), shade(WOOD, 0.35)), (0.35 * (((c.y * 5.5 + c.u * 3) // 1) % 3 == 1), PALE)]))

    def on(t, dz=0.0, off=0.09):
        return np.array(W.skin(t, height(t) + dz, off))
    for i, (t, dz, off, r) in enumerate(((50, 0.03, 0.115, 0.270), (16, 0.05, 0.085, 0.185), (96, 0.03, 0.110, 0.215), (30, 0.21, 0.060, 0.150), (78, 0.24, 0.055, 0.165), (132, 0.02, 0.10, 0.170), (-172, 0.03, 0.09, 0.130))):  # the blossom, biggest over the temple
        out = np.array(out_at(t - 14, 0.25 + 1.2 * dz))
        parts += flower(f"Flower{i}", tuple(on(t, dz, off)), tuple(out), r, r > 0.18)
    for i, (t, dz) in enumerate(((-6, 0.05), (-34, 0.06), (-62, 0.05), (-112, 0.05), (-142, 0.04))):  # buds, still closed
        a, o = on(t, 0.0, 0.07), np.array(out_at(t, 0.8))
        o /= np.linalg.norm(o)
        parts.append(roll(f"Bud{i}", [tuple(a), tuple(a + o * 0.05), tuple(a + o * 0.12), tuple(a + o * 0.17)], lambda u: np.interp(u, [0, 0.35, 0.7, 1], [0.020, 0.046, 0.034, 0.004]), PETAL if i % 2 else YOUNG, us=[0, 0.4, 1], sides=4))
    for i, (t, dt, dz, w) in enumerate(((6, -20, 0.05, 0.16), (-20, -20, -0.01, 0.15), (-48, -20, 0.05, 0.16), (-78, -20, -0.02, 0.17), (-98, -20, 0.06, 0.16), (-128, -20, -0.02, 0.17), (-158, -18, 0.05, 0.16), (150, 20, -0.04, 0.18), (112, 22, -0.13, 0.19), (62, -24, -0.13, 0.17), (76, 26, -0.13, 0.20), (36, -20, 0.20, 0.17), (100, 22, 0.20, 0.18))):  # leaves lie along the vine
        parts.append(leaflet(f"Leaf{i}", tuple(on(t, 0.3 * dz, 0.060)), tuple(on(t + dt, dz * 1.25, 0.075)), w, out_at(t + dt / 2, 0.2), LEAF if i % 3 else YOUNG))
    for i, (t, foot) in enumerate(((112, -0.86), (150, -1.02), (-150, -0.62))):  # ivy down into her hair
        drop = [np.array(W.skin(t + 5 * math.sin(3.2 * f + i), height(t) - 0.02 + (foot - height(t)) * f, 0.075 + 0.05 * f)) for f in np.linspace(0, 1, 7)]
        parts.append(roll(f"Ivy{i}", [tuple(q) for q in drop], lambda u: 0.020 - 0.010 * np.asarray(u), WOOD, us=5, sides=3))
        for k in range(1, 7):
            a, sway = drop[k], (1 if k % 2 else -1)
            o = np.array(out_at(t))
            side = np.array((-o[1], o[0], 0.0)) * sway
            parts.append(shard(f"IvyLeaf{i}{k}", tuple(a), tuple(a + side * 0.15 + o * 0.03 + (0, 0, -0.12)), 0.160 - 0.009 * k, YOUNG if k % 3 == 0 else LEAF, tuple(o), thick=0.018, belly=0.45, us=3, vs=(0, 0.45, 1), rims="", back=True, layers=lambda c, h: [(0.6 * smooth(0.012, 0.005, np.abs(c.u - 0.5) * 0.1), YOUNG)]))
    return drawn_in(parts, by=0.050, back=0.060)


def arrendell_torso():
    """Two strips of living bark wind upward round her from the hip to the shoulder, moss and leaves in the gaps."""
    parts = [Y.bodice(FERN), Y.neck(FERN, 0.86), L.fitted("Moss", FERN, 0.040, -0.62, 0.82, relief=lambda c: 0.030 * noise(c.x, c.y, 7, 3), layers=lambda c, h: [(0.7 * smooth(0.45, 0.75, noise(c.x, c.y, 5, 9)), MOSS)])]

    def turn(z0, z1, a0, turns, out):
        """A path round the body; it is sampled on the fitted body so the bark lies close."""
        pts = []
        for k in np.linspace(0, 1, int(turns * 18) + 1):
            a, z = rad(a0) + k * turns * 2 * math.pi, z0 + (z1 - z0) * k
            gx, gy = float(Y.girth(z, 1, out)), float(Y.girth(z, 2, out))
            e = 2 / 5.0
            sx, cy = math.sin(a), -math.cos(a)
            x = gx * math.copysign(abs(sx) ** e, sx)
            y = gy * math.copysign(abs(cy) ** e, cy)
            if y < 0:
                y = min(y, body(np.clip(x, -0.8, 0.8), z, out)[1]) if abs(x) < 0.8 else y
            pts.append((x, y, z))
        return pts
    for i, a0 in enumerate((70, 250)):
        parts.append(spiral(f"Bark{i}", turn(-0.50, 0.58, a0, 1.15, 0.085), 0.30, WOOD if i else PALE, us=25))
    for i, (x, z, tx, tz, w) in enumerate(((0.30, 0.62, 0.86, 0.52, 0.30), (0.22, 0.58, 0.62, 0.22, 0.30), (0.08, 0.56, 0.22, 0.10, 0.28))):  # a collar of leaves
        for s in (-1, 1):
            for back in (False, True):
                parts.append(leaflet(f"Collar{i}{s}{int(back)}", body(s * x, z + 0.10, 0.085 + 0.014 * i, back), body(s * tx, tz + 0.06, 0.130 + 0.016 * i, back), w, (0, 1 if back else -1, 0.1), YOUNG if i % 2 else LEAF))
    parts += [disc("Knot", body(0, 0.60, 0.13), (0, -1, 0.1), 0.150, [(1, -0.05), (0.92, 0.045), (0.72, 0.052), (0.56, 0.0), (0, 0.0)], PALE, 11, relief=lambda c: 0.012 * np.sin(c.v * 40 + np.sin(c.u * 12))), disc("Sap", body(0, 0.60, 0.135), (0, -1, 0.1), 0.090, [(1, 0.0), (0.7, 0.045), (0, 0.062)], A.GEM, 10)]
    parts += [Y.yoke(FERN)] + [Y.roll_round(f"Root{i}", -0.52 - 0.07 * i, 0.080, 0.044 - 0.006 * i, WOOD if i % 2 else PALE, us=17, sides=4, relief=lambda c, i=i: 0.018 * np.sin(c.y * 9 + i) + 0.010 * np.sin(c.y * 31)) for i in range(3)]
    return parts + flower("Bloom0", body(-0.40, -0.44, 0.15), (-0.2, -1, 0.1), 0.115) + flower("Bloom1", body(-0.56, -0.56, 0.16), (-0.4, -1, 0), 0.090)


def arrendell_pauldron():
    """Three shelves of fungus-smooth bark on moss, a leaf tucked under each."""
    parts = [Y.sleeve(FERN, relief=lambda c: 0.022 * noise(c.x, c.y, 6, 3)), cap(MOSS, lambda c: 0.030 * noise(c.x, c.y, 8, 3), None, 0.34, 0.0)]
    for i, (z, r, h) in enumerate(((0.52, 0.690, 84), (0.24, 0.710, 76), (-0.02, 0.715, 66))):
        parts.append(limb(f"Shelf{i}", [(z, r + 0.045, r + 0.035), (z + 0.08, r + 0.030, r + 0.020), (z + 0.22, r - 0.05, r - 0.06), (z + 0.27, r - 0.16, r - 0.16)], (90 - h, 90 + h), 4, us=9, vs=3, tone=PALE if i % 2 else WOOD, rims="btlr", back=True, thick=0.05, sides=lambda v, h=h: h * 0.22 * v ** 2, low=lambda th: 0.030 * np.sin(np.radians(np.asarray(th)) * 6), relief=lambda c: 0.022 * np.sin(c.y * 34 + 0.5 * np.sin(c.x * 4)) * smooth(1.0, 0.4, c.v), layers=lambda c, h_: [(0.8 * smooth(0.6, 0.9, c.v), MOSS)]))
    return parts + [leaflet(f"Leaf{i}", (0.64 * math.sin(rad(t)), -0.64 * math.cos(rad(t)), z), (0.76 * math.sin(rad(t + 8)), -0.76 * math.cos(rad(t + 8)), z - 0.34), 0.28, out_at(t, 0.3), YOUNG if i % 2 else LEAF) for i, (t, z) in enumerate(((60, 0.02), (96, -0.02), (132, 0.02)))]


def arrendell_bracer():
    pts = [(0.605 * math.sin(a) if abs(math.sin(a)) < 0.7 else math.copysign(0.605, math.sin(a)), -0.605 * math.cos(a) if abs(math.cos(a)) < 0.7 else -math.copysign(0.605, math.cos(a)), -0.40 + 0.56 * k) for k, a in ((k, 2 * math.pi * 1.5 * k) for k in np.linspace(0, 1, 25))]
    return [*Y.under(FERN), Y.drum(A.ELBOW, FERN), forearm(WOOD, lambda c: Z.grain(c), Z.mossy, 0.0, rows=((-0.46, 0.556, 0.556), (-0.14, 0.572, 0.572), (0.12, 0.590, 0.592))), spiral("Vine", pts, 0.13, PALE, us=17), leaflet("Leaf0", (0.640, -0.05, 0.02), (0.700, 0.18, 0.30), 0.22, (1, 0, 0.1), YOUNG), leaflet("Leaf1", (0.640, 0.05, -0.18), (0.690, -0.20, -0.02), 0.18, (1, 0, 0.1))]


def arrendell_cuisse():
    return [Y.hose(FERN, relief=lambda c: 0.022 * noise(c.x, c.y, 6, 3)), limb("Bark", [(-0.40, 0.565, 0.572), (0.0, 0.575, 0.588), (0.34, 0.560, 0.572)], (-50, 112), 10, us=11, vs=4, tone=WOOD, rims="btlr", back=True, thick=0.045, low=lambda th: 0.05 * np.sin(np.radians(np.asarray(th)) * 5), sides=lambda v: 9 * abs(2 * v - 1) ** 2, relief=lambda c: Z.grain(c) + 0.014 * rim_of(c, 0.03, "btlr"), layers=Z.mossy)]


def arrendell_greave():
    parts = [Y.hose(FERN, True), Y.drum(A.KNEE, FERN), shin(WOOD, lambda c: Z.grain(c), Z.mossy, 0.0)]
    parts += [Z.branch(f"Root{s}", [(s * 0.50, -0.50, -0.70), (s * 0.36, -0.655, -0.42), (s * 0.12, -0.690, -0.10), (s * -0.10, -0.690, 0.14), (s * -0.22, -0.66, 0.34)], 0.050, PALE, 7) for s in (-1, 1)]
    return parts + [leaflet(f"Knee{i}", (x * 0.3, -0.655, 0.02), (x, -0.700, z), w, (0, -1, 0.1), YOUNG if i else LEAF) for i, (x, z, w) in enumerate(((0.0, 0.50, 0.32), (-0.26, 0.36, 0.22), (0.26, 0.36, 0.22)))]


# ===================================================================================== Aesir Runescale
BRONZE, STEEL, BLUE, TAN = Z.AE_BRONZE, Z.AE_STEEL, Z.AE_BLUE, Z.AESIR.leather
FUR = K.Tone("#A89C8A", "#EDE4D4", "#4A4036", rough=0.95, metal=0.0, streak=0.0, mottle=0.12, shine=0.0, edge=0.8)
SOFT = L.H.tufts(FUR, 0.20, 0.060)


def scale_paint(c, h):
    return [(c.mark if hasattr(c, "mark") else 0 * c.x, A.BLACK), (rim_of(c, 0.034, "bt"), STEEL)]


def aesir_helm():
    """A smooth steel helm with a bronze boar ridge; two raven wings lie folded back along its sides, feathers pointing down behind the ears."""
    rows = [(0.270, 0.792, 0.734), (0.44, 0.795, 0.740), (0.62, 0.710, 0.665), (0.745, 0.500, 0.480), (0.815, 0.240, 0.235), (0.830, 0.004, 0.004)]
    low = lambda th: 0.08 * np.clip(1 - near(th, 0) / 50, 0, 1) - 0.36 * smooth(70, 104, near(th, 0))
    def scroll(c):  # bronze inlaid in the steel on each side of the ridge: two lines, and lozenges between brow and crown
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        lines = np.maximum(smooth(0.014, 0.008, np.abs(a - 0.185)), smooth(0.010, 0.005, np.abs(a - 0.225)))
        k = ((c.P[..., 1] + 0.09) / 0.18) % 1 - 0.5
        loz = np.abs(k) * 0.18 / 0.060 + np.abs(a - 0.33) / 0.075
        return np.maximum(lines, smooth(1.0, 0.85, loz) * smooth(0.45, 0.62, loz)) * smooth(0.45, 0.48, z)
    skull = limb("Skull", rows, FULL, 2.3, us=[-180, -155, -130, -110, -92, -76, -60, -45, -30, -15, 0, 15, 30, 45, 60, 76, 92, 110, 130, 155, 180], vs=[0, 0.15, 0.32, 0.5, 0.7, 0.86, 1], tone=STEEL, at=SNUG, rims="b", back=True, thick=0.05, low=low, relief=lambda c: 0.008 * (noise(c.x, c.y, 5, 3) - 0.5) + 0.016 * scroll(c), layers=lambda c, h: [(0.9 * scroll(c), BRONZE)])
    cut = lambda c: runes(c, 0.055, 0.095, 6) * smooth(0.03, 0.05, c.e)
    band = limb("Brow", [(0.262, 0.812, 0.754), (0.34, 0.826, 0.768), (0.425, 0.812, 0.755)], FULL, 2.3, us=25, vs=4, tone=BRONZE, at=SNUG, rims="bt", back=True, thick=0.045, low=lambda th: low(th) * 0.9, high=lambda th: low(th) * 0.9, relief=lambda c: 0.012 * rim_of(c, 0.024, "bt") - 0.016 * cut(c), layers=lambda c, h: [(cut(c), A.BLACK)])
    ridge_ = roll("Ridge", [(0, SNUG[1] - 0.80, 0.42), (0, SNUG[1] - 0.70, 0.66), (0, SNUG[1] - 0.36, 0.86), (0, SNUG[1] + 0.05, 0.92), (0, SNUG[1] + 0.46, 0.82), (0, SNUG[1] + 0.72, 0.56), (0, SNUG[1] + 0.80, 0.24)], lambda u: np.interp(u, [0, 0.08, 0.5, 0.92, 1], [0.040, 0.070, 0.090, 0.070, 0.030]), BRONZE, us=21, sides=8, relief=lambda c: 0.022 * np.abs(np.sin(c.y * 24)))
    parts = [skull, band, ridge_]
    vane = lambda c: 0.012 * np.abs(np.sin((c.v * 14 + np.abs(c.u - 0.5) * 4) * math.pi)) + ridge(np.abs(c.u - 0.5) * 0.2, 0.012, 0.012)
    for s in (-1, 1):
        for i in range(5):  # long feathers, lowest first
            t0 = 62 + 9 * i
            a = np.array(W.skin(s * t0, 0.20 + 0.075 * i, 0.070 + 0.016 * i))
            t1 = 128 + 8 * i
            b = np.array(W.skin(s * t1, -0.62 + 0.27 * i, 0.27 + 0.02 * i))
            m = np.array(W.skin(s * (t0 + t1) / 2, (0.20 + 0.075 * i - 0.62 + 0.27 * i) / 2 + 0.10, 0.17 + 0.016 * i))
            parts.append(W.feather(f"Feather{s}{i}", [tuple(a), tuple(m), tuple(b)], 0.25, BRONZE if i % 2 else STEEL, tuple(np.array(out_at(s * 95)) + (0, 0, 0.1)), us=5, count=8))
        for i in range(3):  # the short ones that cover their roots
            a, b = np.array(W.skin(s * (56 + 7 * i), 0.26 + 0.09 * i, 0.115)), np.array(W.skin(s * (92 + 8 * i), 0.10 + 0.13 * i, 0.180))
            parts.append(shard(f"Covert{s}{i}", tuple(a), tuple(b), 0.22, BRONZE, out_at(s * 80, 0.1), thick=0.03, belly=0.5, us=3, vs=(0, 0.35, 0.7, 1), blunt=0.25, rims="btlr", back=True, relief=vane))
        parts.append(disc(f"Boss{s}", tuple(W.skin(s * 56, 0.34, 0.125)), out_at(s * 56), 0.105, [(1, -0.05), (0.94, 0.030), (0.74, 0.036), (0.62, 0.012), (0, 0.040)], BRONZE, 12))
        parts.append(to_cheeks(limb(f"Cheek{s}", [(-0.46, 0.745, 0.715), (-0.20, 0.785, 0.735), (0.24, 0.800, 0.742)], tuple(sorted((s * 60, s * 92))), 2.3, us=5, vs=4, tone=STEEL, at=SNUG, rims="blr", back=True, thick=0.045, sides=lambda v: 9 * (1 - v) ** 1.5, **edge(BRONZE, 0.030, "blr")), 0.655, 60, 92, 0.12))
    return parts + [disc("Stone", tuple(W.skin(0, 0.40, 0.095)), (0, -1, 0.05), 0.082, [(1, -0.01), (0.75, 0.038), (0, 0.054)], A.GEM, 10), disc("StoneRim", tuple(W.skin(0, 0.40, 0.085)), (0, -1, 0.05), 0.120, [(1, -0.03), (0.94, 0.030), (0.74, 0.034), (0.66, 0.010), (0, 0.0)], BRONZE, 12)]


def aesir_torso():
    """Rune scales from collar to hip, a broad belt of bronze knots, a fur mantle clasped with two brooches and three strings of beads."""
    parts = [Y.bodice(BLUE), Y.neck(BLUE, 0.86)]

    def scales(c):
        return 0.8 * Z.runescale(c)
    parts.append(L.fitted("Scales", BRONZE, 0.060, -0.62, 0.70, relief=scales, layers=scale_paint))
    tip = lambda u, v: 0.0 * u
    way = [body(0.42, 0.66, 0.14), (0.86, -0.30, 0.76), (0.96, 0.10, 0.80), (0.72, 0.62, 0.80), (0.0, 0.76, 0.80), (-0.72, 0.62, 0.80), (-0.96, 0.10, 0.80), (-0.86, -0.30, 0.76), body(-0.42, 0.66, 0.14)]
    parts.append(L.fringe_of("Mantle", way, lambda u: np.interp(np.minimum(u, 1 - u), [0, 0.04, 0.15, 0.5], [0.06, 0.150, 0.190, 0.200]), FUR, FUR, 41, 10))
    brooch = lambda s: body(s * 0.42, 0.60, 0.22)
    for s in (-1, 1):
        parts += [disc(f"Brooch{s}", brooch(s), (s * 0.2, -1, 0.1), 0.150, [(1, -0.04), (0.94, 0.036), (0.74, 0.050), (0.40, 0.040), (0, 0.075)], BRONZE, 16, relief=lambda c: 0.014 * np.abs(np.sin(c.u * math.pi * 6 + c.v * 6)))]
    for i, drop in enumerate((0.02, -0.12, -0.27)):
        a, b = np.array(brooch(1)), np.array(brooch(-1))
        m = np.array(body(0, 0.46 + drop, 0.130))
        parts.append(roll(f"Beads{i}", [tuple(a), tuple((a + m) / 2 + (0.03, -0.03, -0.09)), tuple(m), tuple((b + m) / 2 + (-0.03, -0.03, -0.09)), tuple(b)], 0.032, (STEEL, replace(BLUE, base="#3E5E94", light="#9AC0F0", rough=0.3), BRONZE)[i], us=33, sides=6, relief=lambda c: 0.022 * np.abs(np.sin(c.y * 30)) - 0.010))
    knot = lambda c: np.maximum(ridge(np.abs(c.P[..., 2] + 0.50 - 0.050 * np.sin(c.x * 22)), 0.022, 1.0), ridge(np.abs(c.P[..., 2] + 0.50 + 0.050 * np.sin(c.x * 22)), 0.022, 1.0))
    parts.append(Y.ring("Belt", -0.61, 0.22, 0.092, TAN, lip=0.0, rims="bt", back=True, thick=0.05, relief=lambda c: 0.018 * knot(c) + 0.012 * rim_of(c, 0.024, "bt"), layers=lambda c, h: [(np.maximum(smooth(0.3, 0.6, knot(c)), rim_of(c, 0.022, "bt")), BRONZE)]))
    at = body(0, -0.50, 0.135)
    return parts + [Y.yoke(BLUE), disc("Clasp", at, (0, -1, 0), 0.140, [(1, -0.04), (0.94, 0.036), (0.72, 0.040), (0.62, 0.012), (0, 0.014)], BRONZE, 14), disc("ClaspStone", (at[0], at[1] - 0.012, at[2]), (0, -1, 0), 0.082, [(1, 0.0), (0.75, 0.040), (0, 0.056)], A.GEM, 10)]


def aesir_pauldron():
    """The mantle's fur over the shoulder, scales under it, a bronze arm ring."""
    fall = L.fringe_of("Fur", [(0.70 * math.sin(rad(t)) * 0.94, -0.70 * math.cos(rad(t)) * 0.94, 0.30 + 0.05 * math.sin(rad(t))) for t in range(-10, 191, 20)], 0.150, FUR, FUR, 25, 9)
    return [Y.sleeve(BLUE, relief=quilt(0.18)), cap(FUR, SOFT["relief"], SOFT["layers"], 0.34, 0.045), fall, arm_plate("Scales", BRONZE, [(-0.14, 0.640, 0.630), (0.10, 0.655, 0.645), (0.30, 0.640, 0.630)], lambda c: 0.8 * Z.runescale(c), lambda c, h: [(c.mark, A.BLACK)], lambda th: -0.05 * np.abs(np.sin(np.radians(np.asarray(th)) * 6)), 90), limb("Ring", [(-0.36, 0.572, 0.572), (-0.30, 0.592, 0.592), (-0.24, 0.572, 0.572)], FULL, 7, us=A.BOX, vs=3, tone=BRONZE, rims="bt", back=True, thick=0.035, relief=lambda c: 0.012 * np.sin(c.x * 34 + c.v * 5))]


def aesir_bracer():
    cut = lambda c: runes(c, 0.24, 0.16, 5) * smooth(0.05, 0.07, np.minimum(c.eb, c.et))
    cuff = L.fringe_of("Fur", [(0.60 * math.copysign(min(abs(math.sin(a)) * 1.3, 1), math.sin(a)), -0.60 * math.copysign(min(abs(math.cos(a)) * 1.3, 1), math.cos(a)), 0.22) for a in np.linspace(0, 2 * math.pi, 17)], 0.085, FUR, FUR, 25, 7)
    return [*Y.under(BLUE, relief=quilt(0.18)), Y.drum(A.ELBOW, BLUE), forearm(BRONZE, lambda c: 0.012 * rim_of(c, 0.03) - 0.018 * cut(c), lambda c, h: [(cut(c), A.BLACK), (rim_of(c, 0.028), STEEL)], 0.0), cuff]


def aesir_cuisse():
    return [Y.hose(BLUE, relief=quilt(0.18))]


def aesir_greave():
    """Boots of tan hide wound with thongs, fur at the top, a steel knee."""
    wound = lambda c: np.minimum(np.abs(((c.y + 0.5 * np.abs(c.u - 0.5) * c.width * 0.6) / 0.30) % 1 - 0.5), np.abs(((c.y - 0.5 * np.abs(c.u - 0.5) * c.width * 0.6) / 0.30) % 1 - 0.5)) * 0.30
    fur = L.fringe_of("Fur", [(0.60 * math.copysign(min(abs(math.sin(a)) * 1.25, 1), math.sin(a)), -0.64 * math.copysign(min(abs(math.cos(a)) * 1.25, 1), math.cos(a)), 0.14) for a in np.linspace(0, 2 * math.pi, 17)], 0.095, FUR, FUR, 25, 7)
    return [Y.hose(BLUE, True), Y.drum(A.KNEE, BLUE), shin(TAN, lambda c: 0.022 * smooth(0.040, 0.028, wound(c)) + 0.010 * (noise(c.x, c.y, 1.6, 4) - 0.5), lambda c, h: [(smooth(0.036, 0.028, wound(c)), replace(TAN, base="#8A6440"))], 0.0, "Boot"), fur, limb("Knee", [(0.22, 0.600, 0.660), (0.38, 0.606, 0.672), (0.54, 0.580, 0.620)], (-46, 46), 7, us=9, vs=4, tone=STEEL, rims="btlr", back=True, thick=0.045, sides=lambda v: 12 * abs(2 * v - 1) ** 2, **edge(BRONZE))]


# ===================================================================================== Auramvale Gladiator
BRASS, SAND_RED, HIDE = Z.GD_BRONZE, Z.GD_RED, Z.GD_LEATHER
HORSE = K.Tone("#9A2E22", "#D8604A", "#3A0C08", rough=0.8, metal=0.0, streak=0.0, mottle=0.10, shine=0.02, edge=0.5)
LINEN = replace(SAND_RED, base="#C8B48C", light="#EADCB8", dark="#6A5634")


def gladiator_helm():
    """An open bronze helm with cheek leaves; a low bronze crest runs over it from nape to brow and ends in a griffin's head, a short mane of red feathers behind it."""
    low = lambda th: 0.09 * np.clip(1 - near(th, 0) / 52, 0, 1) - 0.34 * smooth(76, 110, near(th, 0))
    rows = [(0.262, 0.796, 0.738), (0.44, 0.795, 0.740), (0.62, 0.710, 0.665), (0.745, 0.500, 0.480), (0.815, 0.240, 0.235), (0.830, 0.004, 0.004)]
    curl = lambda c: smooth(0.018, 0.006, np.abs(np.hypot((np.abs(near(np.degrees(np.arctan2(c.P[..., 0], -c.P[..., 1])), 0) - 40)) * 0.0125, c.P[..., 2] - 0.50) - 0.10))
    parts = [limb("Skull", rows, FULL, 2.3, us=[-180, -155, -130, -112, -96, -80, -64, -48, -32, -16, 0, 16, 32, 48, 64, 80, 96, 112, 130, 155, 180], vs=[0, 0.15, 0.32, 0.5, 0.7, 0.86, 1], tone=BRASS, at=SNUG, rims="b", back=True, thick=0.05, low=low, relief=lambda c: 0.018 * curl(c) + 0.014 * rim_of(c, 0.040, "b"), layers=lambda c, h: [(np.maximum(rim_of(c, 0.038, "b"), 0.9 * curl(c)), GOLD)])]
    parts.append(limb("Brow", [(0.36, 0.806, 0.748), (0.43, 0.822, 0.762), (0.49, 0.800, 0.742)], (-78, 78), 2.3, us=19, vs=4, tone=GOLD, at=SNUG, rims="btlr", back=True, thick=0.045, sides=lambda v: 10 * v, high=lambda th: 0.05 * np.clip(1 - near(th, 0) / 30, 0, 1) ** 1.3, relief=lambda c: 0.016 * np.abs(np.sin(c.x * 15)) * smooth(0.02, 0.05, c.e)))
    crest = K.PchipInterpolator([0, 0.18, 0.40, 0.64, 0.86, 1], np.array([(0, SNUG[1] - 0.715, 0.600), (0, SNUG[1] - 0.560, 0.745), (0, SNUG[1] - 0.200, 0.850), (0, SNUG[1] + 0.250, 0.820), (0, SNUG[1] + 0.600, 0.620), (0, SNUG[1] + 0.760, 0.360)]))
    parts.append(roll("Rail", [tuple(crest(k)) for k in np.linspace(0, 1, 11)], lambda u: np.interp(u, [0, 0.1, 0.8, 1], [0.070, 0.066, 0.052, 0.020]), GOLD, us=13, sides=6, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 16))))
    up_ = lambda k: np.cross((1, 0, 0), crest.derivative()(k)) / np.linalg.norm(crest.derivative()(k))
    for i in range(11):  # the mane: short feathers in two leaning rows
        k = 0.17 + 0.070 * i
        for s in (-1, 1):
            q, n = crest(k + 0.02 * (s > 0)), up_(k)
            n = n if n[2] > 0 or k > 0.8 else -n
            tip = q + n * (0.590 - 0.20 * smooth(0.6, 0.9, k)) * (1.0, 0.80, 1.14, 0.90)[(i + 2 * (s > 0)) % 4] * (0.62 + 0.38 * smooth(0.15, 0.32, k)) + crest.derivative()(k) / np.linalg.norm(crest.derivative()(k)) * 0.13 + (s * (0.03, 0.15, 0.09)[i % 3], 0, 0)
            parts.append(shard(f"Mane{i}{s}", tuple(q + (s * 0.02, 0, 0)), tuple(tip), 0.150, HORSE, (s, 0, 0.15), thick=0.022, belly=0.6, us=3, vs=(0, 0.35, 0.75, 1), blunt=0.25, rims="", back=True, relief=lambda c: 0.012 * np.abs(np.sin((c.v * 9 + np.abs(c.u - 0.5) * 5) * math.pi)), layers=lambda c, h: [(0.8 * smooth(0.80, 0.95, c.v), LINEN), (0.7 * smooth(0.05, 0.02, np.abs(c.u - 0.5)), shade(HORSE, 0.5))]))
    # the griffin: it lies on the brow of the helm and looks down it
    h0 = np.array((0, SNUG[1] - 0.690, 0.640))
    parts.append(roll("Head", [tuple(h0 + np.array(q) * (1.25, 1.0, 1.25)) for q in ((0, 0.16, 0.110), (0, 0.06, 0.075), (0, -0.045, 0.010), (0, -0.085, -0.055))], lambda u: np.interp(u, [0, 0.35, 0.7, 1], [0.090, 0.128, 0.116, 0.066]), GOLD, us=7, sides=8, relief=lambda c: 0.010 * np.abs(np.sin(c.y * 40 + c.u * 9)) * smooth(0.6, 0.3, c.v)))
    parts.append(roll("Beak", [tuple(h0 + np.array(q) * (1.25, 1.0, 1.25)) for q in ((0, -0.060, -0.020), (0, -0.115, -0.070), (0, -0.112, -0.135), (0, -0.080, -0.175))], lambda u: np.interp(u, [0, 0.4, 1], [0.074, 0.058, 0.005]), BRASS, us=6, sides=6))
    for s in (-1, 1):
        parts += [shard(f"Ear{s}", tuple(h0 + (s * 0.085, 0.05, 0.115)), tuple(h0 + (s * 0.200, 0.17, 0.190)), 0.090, GOLD, (s, -0.5, 0.2), thick=0.025, belly=0.4, back=True), disc(f"Look{s}", tuple(h0 + (s * 0.098, -0.066, 0.036)), (s, -0.75, 0.25), 0.032, [(1, 0.0), (0, 0.016)], A.GEM, 8)]
    for s in (-1, 1):
        point = lambda th, s=s: 0.36 * np.abs(near(th, s * 66) / 26) ** 1.5  # a leaf, its point beside the chin
        leaf = to_cheeks(limb(f"Cheek{s}", [(-0.56, 0.745, 0.700), (-0.20, 0.785, 0.735), (0.24, 0.800, 0.742)], tuple(sorted((s * 48, s * 96))), 2.3, us=9, vs=5, tone=BRASS, at=SNUG, rims="blr", back=True, thick=0.045, low=point, sides=lambda v: 0 * v, relief=lambda c: 0.014 * rim_of(c, 0.034, "blr") + 0.016 * curl(c), layers=lambda c, h: [(rim_of(c, 0.032, "blr"), GOLD)]), 0.655, 60, 96, 0.14)
        parts += [leaf, disc(f"Boss{s}", tuple(W.skin(s * 86, 0.18, 0.090)), out_at(s * 86), 0.120, [(1, -0.05), (0.94, 0.032), (0.72, 0.038), (0.60, 0.012), (0, 0.050)], GOLD, 14)]
    return parts


def gladiator_torso():
    """A muscled-leather bodice laced at the sides, one broad bronze band under the breast, crossed straps meeting in the sun of Auramvale."""
    parts = [Y.bodice(SAND_RED), Y.neck(SAND_RED, 0.82)]
    parts.append(L.fitted("Leather", HIDE, 0.050, -0.62, 0.62, rims="t", high=lambda th: 0.10 * np.abs(np.sin(np.radians(th))) ** 2, relief=lambda c: R.sewn(c) + 0.010 * (noise(c.x, c.y, 1.5, 5) - 0.5), layers=R.SEWN))
    tongues = lambda c: smooth(0.030, 0.018, np.abs(np.abs(((c.x / 0.20) % 1) - 0.5) * 0.20 - 0.082))
    band = lambda th: -0.08 * np.clip(1 - near(th, 0) / 40, 0, 1)
    parts.append(L.fitted("Band", BRASS, 0.085, -0.22, 0.06, rims="bt", back=True, thick=0.05, low=band, high=band, relief=lambda c: 0.014 * rim_of(c, 0.032, "bt") + 0.018 * smooth(0.075, 0.055, np.abs(((c.x / 0.21) % 1) - 0.5) * 0.21) * smooth(0.05, 0.07, c.e), layers=lambda c, h: [(np.maximum(rim_of(c, 0.030, "bt"), smooth(0.060, 0.050, np.abs(((c.x / 0.21) % 1) - 0.5) * 0.21) * smooth(0.06, 0.08, c.e)), GOLD)]))
    for s in (-1, 1):
        for back in (False, True):
            way = [body(s * 0.70, 0.74, 0.085, back), body(s * 0.36, 0.52, 0.100, back), body(0, 0.30, 0.110, back), body(-s * 0.36, 0.10, 0.105, back)]
            way = way if (s > 0) != back else way[::-1]
            parts.append(K.ribbon(f"Strap{s}{int(back)}", way, 0.125, HIDE, across=(0.5 * s * (1 if (s > 0) != back else -1), 0, 1) if False else (0, 0, 1), us=9, vs=3, thick=0.03, bow=0.02, rims="bt", back=True, relief=R.sewn, layers=R.SEWN))
    at = body(0, 0.30, 0.140)
    rays = lambda d: 1 + 0.10 * np.cos(np.radians(d) * 12)
    parts += [disc("Sun", at, (0, -1, 0.05), 0.225, [(1, -0.04), (0.94, 0.030), (0.66, 0.042), (0.56, 0.014), (0, 0.0)], GOLD, 24, edge=rays), disc("SunStone", (at[0], at[1] - 0.012, at[2]), (0, -1, 0.05), 0.122, [(1, 0.0), (0.75, 0.044), (0, 0.062)], A.GEM, 12)]
    parts.append(L.sash(SAND_RED, tall=0.22, out=0.085))
    plates = [K.panel(f"Plate{i}", (x, body(x, -0.52, 0.125)[1] if abs(x) < 0.8 else -0.5, -0.50), [(-0.085, 0.080, 0.0), (0.085, 0.080, 0.0)], BRASS, us=3, bow=0.012, rims="btlr", back=True, thick=0.04, vs=3, relief=lambda c: 0.012 * rim_of(c, 0.022), layers=lambda c, h: [(rim_of(c, 0.020), GOLD)]) for i, x in enumerate((-0.57, -0.38, -0.19, 0.0, 0.19, 0.38, 0.57))]
    knot = body(-0.74, -0.50, 0.12)
    return parts + [Y.yoke(SAND_RED), *plates, disc("Knot", knot, (-0.7, -1, 0), 0.130, [(1, -0.08), (0.9, 0.040), (0.5, 0.085), (0, 0.080)], SAND_RED, 9, relief=lambda c: 0.022 * np.abs(np.sin(c.u * 14 + c.v * 5)))]


def gladiator_arm(left=False):
    if not left:  # the bare side: a gathered sleeve and one strap
        return [Y.sleeve(LINEN), Y.full("Sleeve", [(-0.30, 0.566, 0.566), (-0.06, 0.640, 0.632), (0.26, 0.625, 0.618), (0.50, 0.580, 0.580)], LINEN, 0.02, 11, 0.040), cap(SAND_RED, lambda c: 0.024 * np.abs(np.sin(c.u * math.pi * 9)) * smooth(0.9, 0.4, c.v), lambda c, h: [(rim_of(c, 0.032, "b"), GOLD)], 0.36, 0.02), limb("Strap", [(-0.40, 0.572, 0.572), (-0.30, 0.576, 0.576)], FULL, 9, us=A.BOX, vs=2, tone=HIDE, rims="bt", back=True, thick=0.035)]
    e = lambda c: 0.014 * rim_of(c, 0.030, "bt")
    paint = lambda c, h: [(rim_of(c, 0.028, "b"), GOLD)]
    parts = [Y.sleeve(SAND_RED, relief=quilt(0.18))]
    for i, z in enumerate((-0.52, -0.34, -0.16, 0.02, 0.20)):  # the manica: bronze hoops, each over the one below
        r = 0.590 + 0.020 * i
        parts.append(limb(f"Hoop{i}", [(z, r + 0.018, r + 0.014), (z + 0.12, r + 0.010, r + 0.006), (z + 0.23, r - 0.008, r - 0.012)], (-24, 204), 6, us=17, vs=3, tone=BRASS, rims="blr", back=True, thick=0.04, relief=e, layers=paint))
    parts.append(cap(BRASS, lambda c: 0.014 * rim_of(c, 0.036, "b"), lambda c, h: [(rim_of(c, 0.034, "b"), GOLD)], 0.34, 0.060))
    wall = limb("Guard", [(0.70, 0.560, 0.640), (0.86, 0.600, 0.680), (1.02, 0.660, 0.730)], (28, 152), 3.4, us=11, vs=4, tone=BRASS, rims="btlr", back=True, thick=0.055, sides=lambda v: 16 * v ** 2, relief=lambda c: 0.014 * rim_of(c, 0.036), layers=lambda c, h: [(rim_of(c, 0.034), GOLD)])
    return parts + [wall, disc("Face", (0.665, 0, 0.88), (1, 0, 0.1), 0.125, [(1, -0.04), (0.94, 0.030), (0.70, 0.038), (0.58, 0.012), (0, 0.052)], GOLD, 14)]


def gladiator_bracer():
    hoops = [limb(f"Hoop{i}", [(z, 0.606 + 0.008 * i, 0.606 + 0.008 * i), (z + 0.10, 0.598 + 0.008 * i, 0.598 + 0.008 * i), (z + 0.18, 0.580 + 0.008 * i, 0.580 + 0.008 * i)], FULL, 12, us=A.BOX, vs=3, tone=BRASS, rims="b", back=True, thick=0.04, relief=lambda c: 0.012 * rim_of(c, 0.026, "b"), layers=lambda c, h: [(rim_of(c, 0.024, "b"), GOLD)]) for i, z in enumerate((-0.46, -0.32, -0.18, -0.04))]
    return [*Y.under(SAND_RED, relief=quilt(0.18)), Y.drum(A.ELBOW, SAND_RED), *hoops]


def gladiator_cuisse():
    return [Y.hose(LINEN), Y.full("Trouser", [(-0.70, 0.560, 0.565), (-0.36, 0.606, 0.612), (0.10, 0.588, 0.594), (0.42, 0.552, 0.556)], LINEN, 0.02, 11, 0.034)]


def gladiator_greave():
    """High bronze greaves with a sun on the knee."""
    e = edge(GOLD, 0.032, "bt")
    swirl = lambda c: smooth(0.016, 0.006, np.abs(np.hypot(np.abs(c.P[..., 0]) - 0.22, c.P[..., 2] + 0.20) - 0.13)) * (c.P[..., 1] < 0)
    return [Y.hose(LINEN, True), Y.drum(A.KNEE, LINEN), shin(BRASS, lambda c: e["relief"](c) + ridge(np.abs(c.P[..., 0]), 0.05, 0.022) * (c.P[..., 1] < 0) + 0.014 * swirl(c), lambda c, h: [(np.maximum(rim_of(c, 0.032, "bt"), swirl(c)), GOLD)], 0.0), knee(BRASS, GOLD), disc("Sun", (0, -0.700, 0.31), (0, -1, 0.05), 0.130, [(1, -0.03), (0.94, 0.028), (0.62, 0.040), (0, 0.056)], GOLD, 24, edge=lambda d: 1 + 0.12 * np.cos(np.radians(d) * 12))]


# =====================================================================================
BUILDERS = {
    "FellLegionLady": dict(Helm=fell_helm, Torso=fell_torso, Pauldron=fell_pauldron, Bracer=fell_bracer, Glove=L.gloved(Z.FELL.leather), Cuisse=fell_cuisse, Greave=fell_greave, Boot=shoes(Z.FELL.leather)),
    "VessinaLady": dict(Helm=vessina_helm, Torso=vessina_torso, Pauldron=vessina_pauldron, Bracer=vessina_bracer, Glove=L.gloved(JET), Cuisse=vessina_cuisse, Greave=vessina_greave, Boot=shoes(JET)),
    "ArrendellLady": dict(Helm=arrendell_helm, Torso=arrendell_torso, Pauldron=arrendell_pauldron, Bracer=arrendell_bracer, Glove=L.gloved(Z.ARRENDELL.leather), Cuisse=arrendell_cuisse, Greave=arrendell_greave, Boot=shoes(Z.ARRENDELL.leather)),
    "AesirLady": dict(Helm=aesir_helm, Torso=aesir_torso, Pauldron=aesir_pauldron, Bracer=aesir_bracer, Glove=L.gloved(TAN), Cuisse=aesir_cuisse, Greave=aesir_greave, Boot=shoes(TAN)),
    "GladiatorLady": dict(Helm=gladiator_helm, Torso=gladiator_torso, Pauldron=gladiator_arm, PauldronL=lambda: gladiator_arm(True), Bracer=gladiator_bracer, Glove=L.gloved(HIDE), Cuisse=gladiator_cuisse, Greave=gladiator_greave, Boot=shoes(HIDE)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"FellLegionLady": [("ParadeCoat", "#FFFFFF")], "VessinaLady": [("PinnedSkirt", "#FFFFFF")], "ArrendellLady": [("LivingSkirt", "#FFFFFF")], "AesirLady": [("ScaleCoat", "#FFFFFF"), ("FurMantle", "#FFFFFF")], "GladiatorLady": [("PlatedKilt", "#FFFFFF")]}
HAIR = {"FellLegionLady": "all", "VessinaLady": "all", "ArrendellLady": "all", "AesirLady": "deep", "GladiatorLady": "deep"}
EARS_HIDDEN = ("AesirLady", "GladiatorLady")
EARS_ONLY = ("FellLegionLady", "VessinaLady", "ArrendellLady")
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
