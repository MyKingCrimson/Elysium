"""The other eight metals of her Light and Mystic versions, each a garment of its own.

Purpose: carries on armour_ladies_cutsuits.py: Steel the riding coat, Iron the smith's apron and the tabard, Cold Iron the fur jacket and the long coat,
Silver the half cape and the round cape, Gold the pleated sash and the broad collar, Adamantine the vest and the stole, Obsidian the straps and the shawl, Mithral the leaves.
Dependencies: armour_ladies_cutsuits.py (shared cloth), armour_cuts.py, lady_kit.py, plate.py.
Public API: SUITS_TWO, laid out as SUITS.
Space: as armour_smith.py.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as CU
import armour_ladies as LC
import armour_ladies_hunt as L
import armour_ladies_noble as Q
import armour_lady_helms as W
import armour_noble as N
import armour_smith as A
import lady_kit as Y
from armour_cuts import bright, shade
from armour_ladies_cutsuits import CREAM, corded, edged, full_trousers, legs, ruffled, split_sleeve, wound, woven_edge, wrapped_waist
from armour_ladies_cutsuits import dark, yoke
from armour_ladies_legend import cap, flat_top, rad
from armour_smith import BOX, FULL, near
from plate import disc, groove, limb, noise, ribbon, roll, shard, smooth


# ===================================================================================== shared
def tier(name, rows, count, deep, tone, n=5, span=FULL, first=0.0, wild=0.0, **kw):
    """A layer of cloth or metal whose foot is cut into points; wild = how unequal the points are."""
    step = (span[1] - span[0]) / count
    us = [span[0] + step * k / 2 for k in range(2 * count + 1)]

    def low(th):
        q = (np.asarray(th, float) - span[0]) / step
        k = np.floor(q + 1e-6)
        long = 1 - wild * (np.sin(k * 12.9898 + first) * 43758.5453 % 1)
        return -deep * long * (1 - np.abs((q % 1) - 0.5) * 2)
    kw.setdefault("relief", lambda c: 0.012 * smooth(0.034, 0.026, c.eb) + 0.018 * np.abs(np.sin(c.u * math.pi * count)))
    return limb(name, rows, span, n, us=us, vs=len(rows), tone=tone, rims=kw.pop("rims", "b"), back=True, thick=kw.pop("thick", 0.03), low=low, **kw)


def hemmed_round(zs, out):
    return [(z, Y.girth(z, 1, out + o), Y.girth(z, 2, out + o)) for z, o in zs]


def sleeve_of(tone, rows=None, relief=None, layers=None, n=12, name="Outer", **kw):
    """A sleeve lying over the arm from the shoulder to the elbow."""
    rows = rows or [(-0.60, 0.578, 0.572), (-0.10, 0.585, 0.580), (0.62, 0.598, 0.598), (0.715, 0.582, 0.582), (0.785, 0.48, 0.48), (0.812, 0.004, 0.004)]
    kw.setdefault("low", lambda th: 0.16 * A.window(th, -90, 50, 24))
    return limb(name, rows, FULL, n, us=kw.pop("us", BOX), vs=kw.pop("vs", len(rows)), tone=tone, rims="b", back=True, thick=0.03, relief=relief or (lambda c: 0.5 * CU.seams(c)), layers=layers, **kw)


def lower_sleeve(tone, rows, relief=None, layers=None, n=8, name="Lower", **kw):
    """A sleeve from the elbow down to the wrist."""
    return limb(name, rows, FULL, n, us=kw.pop("us", BOX), vs=kw.pop("vs", len(rows)), tone=tone, rims="b", back=True, thick=0.03, relief=relief or (lambda c: 0.5 * CU.seams(c)), layers=layers, **kw)


def shoulder_plate(m, name="Shoulder", foot=0.20, half=56, out=0.0, shape=None, **kw):
    kw = {"us": 9, "belly": 0.03, "thick": 0.045, "back": True, "n": 4.4, **kw}
    return CU.plate(m, name, [(foot, 0.690 + out, 0.675 + out), (0.52, 0.665 + out, 0.660 + out), (0.70, 0.590 + out, 0.590 + out), (0.835 + out, 0.24, 0.24)], 90, half, shape, **kw)


def guard(m, name="Guard", foot=-0.48, top=0.26, half=48, out=0.0, shape=None, **kw):
    kw = {"us": 7, "n": 10, "belly": 0.02, "thick": 0.04, **kw}
    return CU.plate(m, name, [(foot, 0.606 + out, 0.606 + out), (top, 0.622 + out, 0.622 + out)], 90, half, shape, **kw)


def strap_over(name, x0, z0, x1, z1, wide, tone, out=0.12, back=False, relief=None, layers=None):
    """A strap across the breast, or across the back."""
    pts = []
    for k in np.linspace(0, 1, 7):
        x, z = x0 + (x1 - x0) * k, z0 + (z1 - z0) * k
        p = np.array(L.chest(x, z, out), float)
        if back:
            p[1] = Y.girth(z, 2, out) * (1 - (abs(x) / Y.girth(z, 1, out)) ** 7) ** (1 / 7)
        pts.append(tuple(p))
    d = np.array((x1 - x0, 0, z1 - z0)) / math.hypot(x1 - x0, z1 - z0)
    return ribbon(name, pts, wide, tone, across=(d[2], 0, -d[0]), us=3, vs=7, bow=0.010, thick=0.03, rims="btlr", back=True, flip=back, relief=relief or (lambda c: groove(np.abs(np.minimum(c.u, 1 - c.u) * wide - 0.028), 0.008, 0.007)), layers=layers)


def starmap(c, tone, line=None, size=0.24):
    """Small four-pointed stars strewn over the cloth, a few joined by thin threads."""
    i, j = np.floor(c.x / size), np.floor(c.y / size)
    h = lambda k: (np.sin(i * 12.9898 + j * 78.233 + k * 37.7) * 43758.5453) % 1
    dx, dy = np.abs(c.x / size - i - 0.30 - 0.40 * h(1)) * size, np.abs(c.y / size - j - 0.30 - 0.40 * h(2)) * size
    r = 0.024 + 0.034 * h(3)
    star = smooth(1.0, 0.6, (dx ** 0.5 + dy ** 0.5) / r ** 0.5) * (h(4) > 0.25)
    return star


def round_buttons(m, points, out=0.10, r=0.042, tone=None):
    return L.buttons(points, tone or m.rim, r, out)


# ===================================================================================== Steel, light
def steel_light_torso(m):
    """The rider's short coat, buttoned down her left side; a winged gorget at the throat is all the steel on her breast."""
    coat, line = m.cloth, lambda z: 0.40 - 0.06 * smooth(-0.3, 0.6, z)

    def lap(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        d = x - line(z)
        c.pipe = np.maximum(front * smooth(0.018, 0.011, np.abs(d)), smooth(0.045, 0.037, c.eb))
        dart = np.where(front, np.abs(np.abs(x) - 0.62), np.minimum(np.abs(x), np.abs(np.abs(x) - 0.50)))
        return 0.034 * front * smooth(0.006, -0.006, d) + 0.012 * c.pipe + groove(dart, 0.014, 0.012)
    parts = [Y.bodice(coat), L.fitted("Coat", coat, 0.062, -0.62, 0.83, relief=lap, layers=lambda c, h: [(c.pipe, m.rim)])]
    parts += round_buttons(m, [(line(z) - 0.09, z) for z in (0.42, 0.22, 0.02, -0.18, -0.38)] + [(line(z) - 0.44, z) for z in (0.42, 0.22, 0.02, -0.18, -0.38)], 0.105)
    parts.append(CU.plate(m, "Gorget", [(0.38, 1.00, 0.715), (0.62, 0.93, 0.690), (0.84, 0.72, 0.590)], 0, 58, "shield", n=5, us=11, belly=0.03, thick=0.045))
    parts.append(limb("Collar", [(0.76, 0.74, 0.590), (0.86, 0.700, 0.570), (0.95, 0.710, 0.585)], FULL, 2.8, us=21, vs=3, tone=m.main, rims="t", back=True, thick=0.035, relief=lambda c: 0.014 * smooth(0.040, 0.030, c.et), layers=lambda c, h: [(smooth(0.036, 0.028, c.et), m.rim)]))
    parts += CU.sign(m, L.chest(0, 0.56, 0.135), size=0.62)
    return parts + [Y.ring("Belt", -0.66, 0.15, 0.085, dark(m), lip=0.0, rims="bt", back=True), yoke(coat, relief=lambda c: 0.4 * CU.seams(c)), disc("Buckle", (0, -0.690, -0.585), (0, -1, 0), 0.105, [(1, -0.02), (0.94, 0.030), (0.66, 0.030), (0.58, 0.0), (0, 0.0)], m.rim, 4)]


def steel_light_arm(m):
    trim, paint = edged(m.rim, 0.034)
    return [Y.sleeve(m.cloth), sleeve_of(m.cloth), cap(m.cloth, lambda c: 0.5 * CU.seams(c) + trim(c), paint, 0.34, 0.012)]


def steel_light_forearm(m):
    """A riding glove with a wide cuff, one long fluted plate along the outside."""
    trim, paint = edged(m.rim, 0.030, "t")
    hide = dark(m)
    cuff = limb("Cuff", [(-0.48, 0.548, 0.548), (-0.16, 0.585, 0.585), (0.10, 0.640, 0.640)], FULL, 10, us=BOX, vs=3, tone=hide, rims="bt", back=True, thick=0.04, high=lambda th: 0.10 * np.clip(1 - near(th, 90) / 50, 0, 1), relief=lambda c: 0.5 * CU.seams(c) + trim(c), layers=paint)
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), cuff, guard(m, foot=-0.46, top=0.10, half=30, out=0.040)]


# ===================================================================================== Iron
def iron_light_torso(m):
    """The smith at the forge: a leather apron over a linen shirt, its bib riveted to an iron bar, broad straps crossed behind."""
    apron = LC.APRON
    nails = lambda c: smooth(0.022, 0.014, np.hypot((np.minimum(c.es, 9) - 0.045), ((c.y / 0.13) % 1 - 0.5) * 0.13))
    bib = L.fitted("Bib", apron, 0.088, -0.62, 0.42, span=(-45, 45), rims="btlr", back=True, relief=lambda c: 0.5 * CU.seams(c) + 0.016 * nails(c) + 0.010 * smooth(0.086, 0.078, c.es), layers=lambda c, h: [(nails(c), m.deep)])
    parts = [Y.bodice(LC.LINEN), L.fitted("Shirt", LC.LINEN, 0.040, -0.62, 0.83, relief=ruffled(23, 0.022)), bib]
    parts.append(limb("KerchiefRoll", [(0.74, 0.80, 0.640), (0.83, 0.76, 0.625), (0.92, 0.70, 0.575)], FULL, 2.6, us=19, vs=3, tone=LC.KERCHIEF, rims="", relief=lambda c: 0.026 * np.abs(np.sin(c.v * 9 + 2 * np.sin(c.u * 6.28)))))
    parts.append(shard("KerchiefPoint", (0, -0.660, 0.80), tuple(L.chest(0.06, 0.40, 0.15)), 0.50, LC.KERCHIEF, (0, -1, 0.1), us=3, vs=(0, 0.4, 1), thick=0.03, rims="lr", back=True))
    parts.append(CU.plate(m, "Bar", hemmed_round(((0.24, 0.115), (0.40, 0.112)), 0), 0, 44, "block", n=7, us=9, belly=0.01, thick=0.045))
    parts += [disc(f"Rivet{s}", L.chest(s * 0.56, 0.32, 0.15), (s * 0.3, -1, 0), 0.062, [(1, -0.02), (0.75, 0.034), (0, 0.050)], m.deep, 8) for s in (-1, 1)]
    for s in (-1, 1):
        parts += [strap_over(f"Brace{s}", s * 0.54, 0.36, s * 0.50, 0.80, 0.17, apron, 0.105), strap_over(f"Cross{s}", s * 0.52, 0.80, -s * 0.62, -0.50, 0.17, apron, 0.075 + 0.02 * (s > 0), back=True)]
    parts += [Y.ring("Belt", -0.66, 0.17, 0.110, dark(m), lip=0.0, rims="bt", back=True), yoke(LC.TWILL, relief=lambda c: 0.4 * CU.seams(c))]
    parts.append(disc("Buckle", (0, -0.715, -0.575), (0, -1, 0), 0.130, [(1, -0.02), (0.94, 0.034), (0.62, 0.034), (0.54, 0.0), (0, 0.0)], m.main, 4))
    hip = np.array(L.chest(0.66, -0.66, 0.16))  # the hammer in its loop
    return parts + [roll("Haft", [tuple(hip + (0, 0, 0.16)), tuple(hip + (0.02, -0.04, -0.46))], 0.034, LC.CANVAS, us=2, sides=6), roll("HammerHead", [tuple(hip + (-0.14, -0.02, 0.17)), tuple(hip + (0.15, -0.02, 0.17))], 0.066, m.main, us=[0, 0.1, 0.9, 1], sides=6)]


def iron_light_arm(m):
    """A linen sleeve rolled up over the elbow."""
    puff = sleeve_of(LC.LINEN, [(-0.42, 0.600, 0.595), (-0.10, 0.625, 0.618), (0.40, 0.605, 0.600), (0.64, 0.585, 0.585), (0.745, 0.46, 0.46), (0.780, 0.004, 0.004)], relief=ruffled(11, 0.030), us=21)
    rolls = [limb(f"Roll{i}", [(z - 0.07, 0.585 + o, 0.580 + o), (z, 0.628 + o, 0.622 + o), (z + 0.07, 0.585 + o, 0.580 + o)], FULL, 8, us=BOX, vs=3, tone=LC.LINEN, rims="", low=lambda th: 0.04 * np.sin(np.radians(th)), high=lambda th: 0.04 * np.sin(np.radians(th)), relief=lambda c: 0.012 * np.abs(np.sin(c.u * 30 + c.v * 3))) for i, (z, o) in enumerate(((-0.46, 0.0), (-0.36, 0.022)))]
    return [Y.sleeve(LC.TWILL), puff, *rolls]


def iron_light_forearm(m):
    """A long forge glove, bound with two iron bands."""
    glove = lower_sleeve(LC.APRON, [(-0.48, 0.550, 0.550), (0.05, 0.580, 0.580), (0.30, 0.635, 0.635)], lambda c: 0.7 * CU.seams(c) + 0.012 * smooth(0.036, 0.028, c.et), name="Gauntlet", n=12)
    bands = [CU.plate(m, f"Band{i}", [(z, 0.590 + 0.018 * i, 0.590 + 0.018 * i), (z + 0.15, 0.598 + 0.018 * i, 0.598 + 0.018 * i)], 0, 180, "block", n=12, us=13, belly=0.0, thick=0.035) for i, z in enumerate((-0.40, -0.10))]
    return [*Y.under(LC.TWILL), Y.drum(A.ELBOW, LC.TWILL), glove, *bands]


def iron_mystic_torso(m):
    """A straight tabard, front and back, over a dark close coat; nails all along its edges, an iron yoke across the shoulders."""
    cloth, coat = m.cloth, LC.TWILL
    nail = lambda c, e: smooth(0.024, 0.015, np.hypot(e - 0.055, ((c.y / 0.14) % 1 - 0.5) * 0.14))
    tab = lambda name, span: L.fitted(name, cloth, 0.075, -0.64, 0.66, span=span, rims="blr", back=True, relief=lambda c: 0.016 * nail(c, c.es) + 0.010 * smooth(0.106, 0.098, c.es) + 0.014 * (noise(c.x, c.y, 1.5, 4) - 0.5), layers=lambda c, h: [(nail(c, c.es), m.deep)])
    parts = [Y.bodice(coat), Y.neck(cloth, 0.86), L.fitted("Coat", coat, 0.038, -0.62, 0.82, relief=lambda c: 0.6 * CU.seams(c)), tab("Tabard", (-45, 45)), limb("TabardBack", [(z, Y.girth(z, 1, 0.075), Y.girth(z, 2, 0.075)) for z in (-0.64, -0.18, 0.20, 0.64)], (135, 225), 7, us=7, vs=4, tone=cloth, rims="blr", back=True, thick=0.045, relief=lambda c: 0.016 * nail(c, c.es), layers=lambda c, h: [(nail(c, c.es), m.deep)])]
    parts.append(CU.plate(m, "Yoke", [(0.50, 1.06, 0.750), (0.68, 0.98, 0.725), (0.80, 0.76, 0.640), (0.88, 0.67, 0.565)], 0, 180, "block", n=5, us=17, belly=0.0, thick=0.05))
    parts += [disc(f"Stud{i}", (0.97 * math.sin(rad(t)), -0.745 if abs(t) < 50 else -0.5, 0.60), (math.sin(rad(t)), -1, 0), 0.060, [(1, -0.03), (0.72, 0.034), (0, 0.050)], m.deep, 8) for i, t in enumerate((-40, -14, 14, 40))]
    parts += CU.sign(m, L.chest(0, 0.10, 0.125), size=1.15)
    return parts + [Y.ring("Belt", -0.52, 0.17, 0.100, dark(m), lip=0.0, rims="bt", back=True, relief=lambda c: 0.016 * smooth(0.030, 0.020, np.hypot(((c.x / 0.17) % 1 - 0.5) * 0.17, c.y - 0.085)), layers=lambda c, h: [(smooth(0.030, 0.020, np.hypot(((c.x / 0.17) % 1 - 0.5) * 0.17, c.y - 0.085)), m.deep)]), yoke(cloth, relief=lambda c: 0.4 * CU.seams(c))]


def iron_mystic_arm(m):
    """A narrow sleeve; one nailed iron band high on the arm."""
    return [Y.sleeve(LC.TWILL, relief=lambda c: 0.6 * CU.seams(c)), cap(m.cloth, lambda c: 0.012 * smooth(0.04, 0.03, c.eb), lambda c, h: [(smooth(0.034, 0.026, c.eb), m.deep)], 0.42, 0.0), CU.plate(m, "ArmBand", [(-0.06, 0.560, 0.560), (0.16, 0.562, 0.562)], 0, 180, "block", n=12, us=13, belly=0.0, thick=0.04)]


def iron_mystic_forearm(m):
    """The sleeve runs close to the wrist and ends in a tall nailed cuff."""
    return [*Y.under(LC.TWILL), Y.drum(A.ELBOW, LC.TWILL), CU.plate(m, "Cuff", [(-0.50, 0.560, 0.560), (-0.22, 0.572, 0.572)], 0, 180, "block", n=12, us=13, belly=0.0, thick=0.04), lower_sleeve(m.cloth, [(-0.26, 0.548, 0.548), (0.10, 0.552, 0.552)], lambda c: 0.012 * np.abs(np.sin(c.y * 30)), name="Wrap", n=14)]


# ===================================================================================== Cold Iron
PALE = replace(LC.WOOLEN, base="#BDB29C", light="#F2EDE0", dark="#5E5646")  # undyed wool


def locks(c):
    """Long thin locks hanging side by side, every one ending at its own height."""
    x = c.x / 0.085 + 0.45 * noise(c.x, c.y, 2.2, 7) + 0.10 * np.sin(c.P[..., 2] * 13)
    col = np.floor(x)
    t = 1 - (c.P[..., 2] / 0.25 + (np.sin(col * 12.9898) * 43758.5453) % 1) % 1  # 0 at a lock's root, 1 at its tip
    c.side = np.abs(x % 1 - 0.5) * 2
    c.tip = smooth(0.80, 1.0, t + 0.16 * c.side)
    return 0.017 * (1 - c.side ** 2) + 0.024 * t


def fur(name, rows, n, span=FULL, us=17, **kw):
    return limb(name, rows, span, n, us=us, vs=len(rows), tone=LC.FUR, rims=kw.pop("rims", ""), relief=flat_top(locks), layers=flat_top(lambda c, h: [(np.maximum(0.16 * smooth(0.80, 1.0, c.side), 0.24 * c.tip), shade(LC.FUR, 0.66))]), **kw)


def cold_light_torso(m):
    """A sheepskin jacket wrapped to her left, fur showing along the wrap, two belts crossed over it."""
    wool, hide = LC.WOOLEN, dark(m, 0.95)
    line = lambda z: -0.46 + 0.98 * np.clip((0.78 - z) / 1.35, 0, 1)
    parts = [Y.bodice(wool), L.fitted("Jacket", wool, 0.062, -0.58, 0.82, relief=lambda c: 0.020 * (c.P[..., 1] < 0) * smooth(0.01, -0.01, c.P[..., 0] - line(c.P[..., 2])) + 0.6 * CU.seams(c) + 0.018 * (noise(c.x, c.y, 3, 5) - 0.5))]
    parts.append(roll("WrapFur", [L.chest(line(z), z, 0.10) for z in np.linspace(0.76, -0.56, 9)], 0.095, LC.FUR, us=15, sides=7, relief=LC.SOFT["relief"], layers=LC.SOFT["layers"]))
    parts.append(fur("HemFur", hemmed_round(((-0.74, 0.07), (-0.63, 0.16), (-0.52, 0.07)), 0), 6, us=Y.TORSO_US))
    parts.append(fur("CollarFur", [(0.70, 0.86, 0.680), (0.82, 0.86, 0.700), (0.94, 0.72, 0.600)], 2.6, us=19))
    trim = lambda c: groove(np.abs(np.minimum(c.u, 1 - c.u) * 0.15 - 0.026), 0.008, 0.007) + 0.012 * smooth(0.02, 0.012, np.abs(((c.y / 0.16) % 1 - 0.5) * 0.16))
    parts += [strap_over("BeltA", 0.62, 0.56, -0.66, -0.36, 0.15, hide, 0.135, relief=trim), strap_over("BeltB", -0.62, 0.40, 0.66, -0.42, 0.15, hide, 0.155, relief=trim)]
    parts += [strap_over("BackA", 0.62, 0.56, -0.66, -0.40, 0.15, hide, 0.085, True), strap_over("BackB", -0.62, 0.56, 0.66, -0.40, 0.15, hide, 0.105, True)]
    p = L.chest(-0.02, 0.05, 0.19)
    return parts + [disc("Clasp", p, (0, -1, 0), 0.175, [(1, -0.03), (0.92, 0.030), (0.70, 0.030), (0.62, 0.012), (0, 0.02)], m.main, 6), disc("Ice", tuple(np.array(p) - (0, 0.02, 0)), (0, -1, 0), 0.095, [(1, 0.0), (0.6, 0.050), (0, 0.070)], A.GEM, 6), yoke(wool, relief=lambda c: 0.4 * CU.seams(c))]


def cold_light_arm(m):
    """A woollen sleeve under a heavy tuft of fur."""
    return [Y.sleeve(LC.WOOLEN), sleeve_of(LC.WOOLEN, [(-0.60, 0.578, 0.572), (-0.10, 0.585, 0.580), (0.46, 0.590, 0.590)], lambda c: 0.016 * np.abs(np.sin(c.x * 22)) + 0.012 * (noise(c.x, c.y, 3, 5) - 0.5)), fur("Tuft", [(0.24, 0.625, 0.620), (0.34, 0.690, 0.680), (0.56, 0.670, 0.665), (0.70, 0.53, 0.53), (0.790, 0.004, 0.004)], 5, us=BOX, low=lambda th: 0.24 * A.window(th, -90, 50, 24))]


def cold_light_forearm(m):
    """Two wedges of cold iron strapped on the outside of the arm, a band of fur at the elbow end."""
    return [*Y.under(LC.WOOLEN), Y.drum(A.ELBOW, LC.WOOLEN), lower_sleeve(dark(m, 0.95), [(-0.48, 0.548, 0.548), (0.10, 0.565, 0.565)], wound(0.16), name="Wrap", n=14), fur("ArmFur", [(0.04, 0.570, 0.570), (0.13, 0.640, 0.640), (0.23, 0.570, 0.570)], 8, us=BOX), guard(m, "GuardLow", -0.54, 0.02, 40), guard(m, "GuardHigh", -0.26, 0.30, 44, 0.030)]


def cold_mystic_torso(m):
    """A long pale coat closed to the throat with bone toggles; a deep collar of fur, a girdle of iron wedges."""
    coat = PALE

    def cut(c):
        x, front = c.P[..., 0], c.P[..., 1] < 0
        c.pipe = front * smooth(0.016, 0.010, np.abs(np.abs(x) - 0.17))
        dart = np.where(front, np.abs(np.abs(x) - 0.58), np.minimum(np.abs(x), np.abs(np.abs(x) - 0.52)))
        return 0.022 * front * smooth(0.18, 0.165, np.abs(x)) + 0.010 * c.pipe + groove(dart, 0.014, 0.012) + 0.018 * (noise(c.x, c.y, 3, 5) - 0.5)
    parts = [Y.bodice(coat), L.fitted("Coat", coat, 0.048, -0.62, 0.82, relief=cut, layers=lambda c, h: [(c.pipe, LC.WOOLEN)])]
    for i, z in enumerate((0.34, 0.14, -0.06)):
        parts += [roll(f"Loop{i}", [L.chest(-0.26, z, 0.085), L.chest(0, z, 0.115), L.chest(0.26, z, 0.085)], 0.020, LC.WOOLEN, us=5, sides=4), roll(f"Toggle{i}", [L.chest(0, z - 0.085, 0.125), L.chest(0, z + 0.085, 0.125)], lambda u: 0.040 * np.sin(np.pi * np.clip(0.18 + 0.64 * u, 0, 1)), LC.FUR, us=4, sides=6)]
    parts.append(fur("Mantle", [(0.42, 1.02, 0.740), (0.52, 1.07, 0.800), (0.68, 0.97, 0.770), (0.84, 0.78, 0.660), (0.92, 0.68, 0.580)], 4.2, us=19))
    for i in range(9):
        t = -160 + 40 * i
        parts.append(CU.plate(m, f"Wedge{i}", hemmed_round(((-0.66, 0.100), (-0.40, 0.088)), 0), t, 18.5, "lancet", n=6, us=3, belly=0.03, thick=0.04))
    parts.append(Y.ring("Belt", -0.52, 0.13, 0.064, LC.WOOLEN, lip=0.0, rims="bt", back=True))
    return parts + [yoke(coat, relief=lambda c: 0.4 * CU.seams(c)), *CU.stone(m, L.chest(0, 0.56, 0.25), (0, -1, 0.1), 0.085, 0.9)]


def cold_mystic_arm(m):
    """A wide woollen sleeve with a woven band, one small plate of pale iron on the shoulder."""
    band = lambda c: smooth(0.075, 0.068, np.abs(c.P[..., 2] + 0.18))
    teeth = lambda c: band(c) * smooth(0.02, -0.01, np.abs((c.x / 0.14) % 1 - 0.5) * 0.14 - 0.05 * np.clip((c.P[..., 2] + 0.25) / 0.14, 0, 1))
    return [Y.sleeve(PALE), sleeve_of(PALE, relief=lambda c: 0.012 * band(c) + 0.020 * (noise(c.x, c.y, 2, 5) - 0.5), layers=lambda c, h: [(band(c), LC.WOOLEN), (teeth(c), LC.FUR)]), shoulder_plate(m, "IcePlate", 0.20, 56, 0.0, "lancet", tone=LC.ICE)]


def cold_mystic_forearm(m):
    """The big cuff: a whole pelt turned back from the wrist to the elbow."""
    return [*Y.under(LC.WOOLEN), Y.drum(A.ELBOW, PALE), lower_sleeve(PALE, [(-0.20, 0.590, 0.590), (0.26, 0.575, 0.575)], name="Sleeve2"), fur("Cuff", [(-0.52, 0.600, 0.600), (-0.44, 0.735, 0.730), (-0.20, 0.785, 0.775), (0.00, 0.740, 0.735), (0.08, 0.590, 0.590)], 5, us=BOX)]


# ===================================================================================== Silver
def silver_light_torso(m):
    """The night watch in a slim jacket: a row of moons from full to new down the closing, the half cape hung from her left shoulder by a silver chain."""
    cloth = Q.NIGHT
    trim = lambda c: smooth(0.034, 0.026, np.minimum(c.eb, c.et))

    def cut(c):
        x, front = np.abs(c.P[..., 0]), c.P[..., 1] < 0
        c.line = np.maximum(trim(c), front * smooth(0.014, 0.008, np.abs(x - 0.42 - 0.14 * smooth(-0.35, 0.6, c.P[..., 2]))))
        return 0.010 * c.line + groove(np.where(front, x, np.minimum(x, np.abs(x - 0.50))), 0.014, 0.014)
    parts = [Y.bodice(cloth), L.fitted("Jacket", cloth, 0.052, -0.56, 0.83, relief=cut, layers=lambda c, h: [(c.line, m.main)])]
    for i, z in enumerate((0.56, 0.34, 0.12, -0.10, -0.32)):  # waning moons
        p, r = np.array(L.chest(0, z, 0.075)), 0.090
        parts.append(disc(f"Moon{i}", tuple(p), (0, -1, 0), r, [(1, -0.02), (0.88, 0.022), (0, 0.030)], m.main, 12, layers=lambda c, h, i=i: [(smooth(0.010, 0.0, np.hypot(c.P[..., 0] - 0.09 * (4 - i) / 2.0 + 0.0, c.P[..., 2] - c.P[..., 2].mean()) - 0.085) * (i > 0), N.NIELLO)]))
    parts.append(limb("Collar", [(0.74, 0.76, 0.600), (0.86, 0.700, 0.570), (0.96, 0.705, 0.580)], (14, 346), 2.8, us=19, vs=3, tone=cloth, rims="tlr", back=True, thick=0.035, relief=lambda c: 0.010 * smooth(0.034, 0.026, np.minimum(c.et, c.es)), layers=lambda c, h: [(smooth(0.032, 0.024, np.minimum(c.et, c.es)), m.main)]))
    parts.append(roll("Chain", [L.chest(-0.66, 0.66, 0.10), L.chest(-0.30, 0.44, 0.115), L.chest(0.20, 0.38, 0.115), L.chest(0.66, 0.62, 0.11)], 0.026, m.main, us=17, sides=5, relief=lambda c: 0.010 * np.abs(np.sin(c.y * 34))))
    parts.append(disc("Pin", L.chest(-0.66, 0.66, 0.105), (-0.3, -1, 0.1), 0.085, [(1, -0.02), (0.9, 0.024), (0, 0.034)], m.main, 10))
    return parts + [Y.ring("Belt", -0.62, 0.15, 0.078, dark(m), lip=0.0, rims="bt", back=True), CU.plate(m, "BeltMoon", hemmed_round(((-0.72, 0.115), (-0.42, 0.108)), 0), 0, 13, "round", n=6, us=5, belly=0.02, thick=0.04), yoke(cloth, relief=lambda c: 0.4 * CU.seams(c))]


def silver_light_arm(m, left=False):
    """Bare cloth on her right; on her left the cape lies over the arm, night blue with stars, under a silver moon."""
    close_ = [Y.sleeve(Q.NIGHT, relief=lambda c: 0.5 * CU.seams(c))]
    if not left:
        return close_ + [cap(Q.NIGHT, lambda c: 0.4 * CU.seams(c), None, 0.36, 0.0), limb("ArmRing", [(-0.12, 0.555, 0.555), (0.00, 0.572, 0.572), (0.12, 0.555, 0.555)], FULL, 12, us=BOX, vs=3, tone=m.main, rims="bt", back=True, thick=0.03, relief=CU.mooned, layers=N.INK)]
    star = lambda c: starmap(c, m.main)
    edge = lambda c: smooth(0.050, 0.042, np.minimum(c.eb, c.es))
    drape = limb("HalfCape", [(-0.64, 0.800, 0.860), (-0.30, 0.745, 0.790), (0.10, 0.700, 0.715), (0.50, 0.655, 0.655), (0.70, 0.54, 0.54), (0.805, 0.20, 0.20)], (-6, 186), 4.5, us=15, vs=6, tone=Q.NIGHT, rims="blr", back=True, thick=0.03, relief=lambda c: 0.040 * np.abs(np.sin(c.u * math.pi * 5)) * smooth(0.95, 0.3, c.v) + 0.010 * edge(c), layers=lambda c, h: [(star(c), m.main), (edge(c), m.main)])
    return close_ + [drape, shoulder_plate(m, "Moonplate", 0.40, 44, 0.035, "round")]


def silver_light_forearm(m):
    """A long glove with a crescent laid round its edge."""
    glove = lower_sleeve(dark(m), [(-0.48, 0.548, 0.548), (0.04, 0.566, 0.566)], lambda c: 0.6 * CU.seams(c), name="LongGlove", n=13, high=lambda th: 0.16 * np.clip(1 - near(th, 90) / 60, 0, 1))
    moon = limb("Crescent", [(-0.06, 0.572, 0.572), (0.06, 0.590, 0.590), (0.18, 0.576, 0.576)], (0, 180), 12, us=13, vs=3, tone=m.main, rims="bt", back=True, thick=0.03, low=lambda th: 0.10 * np.clip(1 - near(th, 90) / 90, 0, 1) - 0.0, high=lambda th: -0.11 * np.clip(near(th, 90) / 90, 0, 1) + 0.10 * np.clip(1 - near(th, 90) / 90, 0, 1))
    return [*Y.under(Q.NIGHT), Y.drum(A.ELBOW, Q.NIGHT), glove, moon]


def heavens(c, m):
    """The star map: rings round one still point, stars between them."""
    x, z = c.P[..., 0], c.P[..., 2]
    r = np.hypot(c.P[..., 0], z - 1.1)
    c.arcs = np.maximum(smooth(0.010, 0.004, np.abs((r / 0.21) % 1 - 0.5) * 0.21), 0.0)
    return np.maximum(starmap(c, m.main, size=0.21), 0.55 * c.arcs)


def silver_mystic_torso(m):
    """The round cape of the star readers: the whole night sky to the elbow, closed by one great moon; under it a plain straight gown."""
    cloth, gown = Q.NIGHT, shade(Q.NIGHT, 1.45)
    parts = [Y.bodice(gown), Y.neck(gown, 0.86), L.fitted("Gown", gown, 0.040, -0.62, 0.82, relief=lambda c: ruffled(15, 0.014)(c))]
    edge = lambda c: smooth(0.055, 0.047, c.eb)
    parts.append(limb("Cape", [(-0.12, 1.10, 0.900), (0.16, 1.07, 0.850), (0.46, 1.01, 0.780), (0.68, 0.90, 0.700), (0.84, 0.70, 0.590)], FULL, 4.6, us=23, vs=5, tone=cloth, rims="b", back=True, thick=0.03, low=lambda th: -0.12 * np.clip(1 - np.minimum(near(th, 0), near(th, 180)) / 70, 0, 1), relief=lambda c: 0.024 * np.abs(np.sin(c.u * math.pi * 11)) * smooth(0.8, 0.2, c.v) + 0.010 * edge(c), layers=lambda c, h: [(heavens(c, m), m.main), (edge(c), m.main)]))
    p = L.chest(0, 0.50, 0.20)
    parts += [disc("MoonBed", p, (0, -1, 0.1), 0.235, [(1, -0.03), (0.94, 0.030), (0.80, 0.034), (0.74, 0.014), (0, 0.02)], m.main, 18), disc("NewMoon", tuple(np.array(p) + (0.035, -0.020, 0.015)), (0, -1, 0.1), 0.135, [(1, 0.0), (0.7, 0.020), (0, 0.030)], N.NIELLO, 14)]
    parts += [disc(f"Phase{s}{k}", L.chest(s * (0.34 + 0.20 * k), 0.53 + 0.05 * k, 0.19), (s * 0.3, -1, 0.1), 0.082 - 0.016 * k, [(1, -0.03), (0.85, 0.022), (0, 0.032)], m.main, 10) for s in (-1, 1) for k in range(2)]
    parts.append(limb("Collar", [(0.80, 0.72, 0.600), (0.90, 0.700, 0.580), (1.00, 0.735, 0.620)], (22, 338), 2.8, us=17, vs=3, tone=cloth, rims="tlr", back=True, thick=0.03, layers=lambda c, h: [(smooth(0.036, 0.028, np.minimum(c.et, c.es)), m.main)]))
    return parts + [Y.ring("Belt", -0.56, 0.15, 0.066, m.main, lip=0.0, rims="bt", back=True, relief=CU.mooned, layers=N.INK), yoke(gown, relief=ruffled(20, 0.012))]


def silver_mystic_arm(m):
    """The cape goes on over the arm, its hem ringed in silver."""
    edge = lambda c: smooth(0.055, 0.047, c.eb)
    drape = limb("CapeArm", [(-0.30, 0.760, 0.800), (0.00, 0.715, 0.735), (0.40, 0.655, 0.660), (0.64, 0.590, 0.590), (0.755, 0.45, 0.45), (0.800, 0.004, 0.004)], FULL, 5.5, us=19, vs=6, tone=Q.NIGHT, rims="b", back=True, thick=0.03, low=lambda th: 0.26 * A.window(th, -90, 50, 24), relief=lambda c: 0.028 * np.abs(np.sin(c.u * math.pi * 8)) * smooth(0.6, 0.1, c.v) + 0.010 * edge(c), layers=lambda c, h: [(starmap(c, m.main, size=0.21), m.main), (edge(c), m.main)])
    return [Y.sleeve(shade(Q.NIGHT, 1.45), relief=ruffled(9, 0.014)), drape]


def silver_mystic_forearm(m):
    gown = shade(Q.NIGHT, 1.45)
    trim, paint = edged(m.main, 0.050)
    return [*Y.under(gown), Y.drum(A.ELBOW, gown), lower_sleeve(gown, [(-0.46, 0.625, 0.625), (-0.10, 0.590, 0.590), (0.26, 0.560, 0.560)], lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 9)) + trim(c), paint, us=19)]


# ===================================================================================== Gold
IVORY = Q.LINEN
LAPIS = replace(N.NIGHT, base="#2F4F86", light="#7FA0D0", dark="#101C36")


def pleat(count, deep=0.024):
    """Sharp ironed pleats."""
    return lambda c: deep * ((c.u * count) % 1)


def gold_light_torso(m):
    """The temple runner: a linen tunic and one broad pleated sash from the left shoulder to the right hip, pinned with a gold sun."""
    line = lambda z: 0.60 - 1.10 * np.clip((0.80 - z) / 1.35, 0, 1)

    def cut(c):
        d = (c.P[..., 0] - line(c.P[..., 2])) * 0.80
        c.sash = smooth(0.230, 0.222, np.abs(d))
        c.edge = smooth(0.018, 0.012, np.abs(np.abs(d) - 0.205))
        return 0.044 * c.sash + 0.020 * c.sash * ((d / 0.066) % 1) + 0.012 * c.edge + (1 - c.sash) * 0.016 * np.abs(np.sin(c.u * math.pi * 17))
    parts = [Y.bodice(IVORY), Y.neck(IVORY, 0.84), L.fitted("Tunic", IVORY, 0.048, -0.62, 0.82, relief=cut, layers=lambda c, h: [(c.sash, LAPIS), (c.edge, N.GO)])]
    p = np.array(L.chest(0.56, 0.62, 0.15))
    parts += [shard(f"Ray{i}", tuple(p + 0.10 * np.array((math.sin(rad(t)), 0, math.cos(rad(t))))), tuple(p + (0.27 if i % 2 == 0 else 0.20) * np.array((math.sin(rad(t)), 0, math.cos(rad(t))))), 0.095, N.GO, (0.25, -1, 0), thick=0.03, us=3, vs=(0, 1), rims="lr", back=True) for i, t in enumerate(range(0, 360, 36))]
    parts += [disc("Sun", tuple(p - (0, 0.012, 0)), (0.25, -1, 0), 0.140, [(1, -0.02), (0.9, 0.030), (0.62, 0.024), (0, 0.045)], N.GO, 14)]
    hip = np.array(L.chest(-0.50, -0.54, 0.16))
    parts += [disc("HipKnot", tuple(hip), (-0.4, -1, 0), 0.150, [(1, -0.06), (0.78, 0.04), (0.3, 0.075), (0, 0.06)], LAPIS, 12, relief=lambda c: 0.014 * np.sin(c.u * 25 + c.v * 5)), Y.ring("Belt", -0.68, 0.16, 0.080, N.GO, lip=0.0, rims="bt", back=True, relief=lambda c: 0.012 * np.abs(np.sin(c.x * 24)))]
    return parts + [yoke(IVORY, relief=pleat(30, 0.016))]


def gold_light_arm(m):
    """A short pleated sleeve and a gold ring high on the arm."""
    trim, paint = edged(N.GO, 0.036)
    short = sleeve_of(IVORY, [(-0.06, 0.690, 0.680), (0.24, 0.650, 0.645), (0.62, 0.590, 0.590), (0.745, 0.47, 0.47), (0.785, 0.004, 0.004)], lambda c: pleat(22, 0.028)(c) * smooth(0.7, 0.5, c.v) + trim(c), paint, us=19, n=6, low=lambda th: 0.22 * A.window(th, -90, 50, 24))
    return [Y.sleeve(IVORY), short, limb("ArmRing", [(-0.34, 0.560, 0.560), (-0.25, 0.590, 0.590), (-0.16, 0.560, 0.560)], FULL, 12, us=BOX, vs=3, tone=N.GO, rims="bt", back=True, thick=0.03, relief=lambda c: 0.012 * np.abs(np.sin(c.x * 26)))]


def gold_light_forearm(m):
    """One long bracer of black metal and gold rays, linen wound beneath."""
    return [*Y.under(IVORY, relief=wound(0.14)), Y.drum(A.ELBOW, IVORY), lower_sleeve(IVORY, [(-0.48, 0.545, 0.545), (0.24, 0.560, 0.560)], wound(0.13), name="Wound", n=14), guard(m, foot=-0.52, top=0.30, half=52, out=-0.015)]


def gold_mystic_torso(m):
    """The high priestess: pleated linen from throat to foot under a broad collar of gold and blue rows."""
    parts = [Y.bodice(IVORY), Y.neck(IVORY, 0.84), L.fitted("Gown", IVORY, 0.042, -0.62, 0.82, relief=pleat(38, 0.022))]
    zs = lambda c: c.v * 5.0

    def rows(c):
        k = c.v * 5
        c.bead = np.clip(1 - np.abs((c.x / 0.085) % 1 - 0.5) * 2, 0, 1) ** 0.5
        return 0.020 * np.sqrt(np.clip(1 - (np.abs(k % 1 - 0.5) * 2) ** 2, 0, 1)) * (0.5 + 0.5 * c.bead)
    blue = lambda c, h: [(smooth(0.06, 0.12, 0.5 - np.abs(c.v * 5 % 1 - 0.5)) * (np.floor(c.v * 5) % 2 == 1), LAPIS)]
    collar = limb("BroadCollar", [(0.30, 1.05, 0.800), (0.50, 1.02, 0.775), (0.68, 0.93, 0.715), (0.80, 0.78, 0.640), (0.88, 0.66, 0.560)], FULL, 4.6, us=25, vs=[0, 0.2, 0.4, 0.6, 0.8, 1], tone=N.GO, rims="bt", back=True, thick=0.045, low=lambda th: -0.14 * np.clip(1 - near(th, 0) / 60, 0, 1), relief=rows, layers=blue)
    parts.append(collar)
    for i in range(9):  # drops along its foot
        t = -40 + 10 * i
        z = 0.24 - 0.14 * max(0, 1 - abs(t) / 60)
        p = np.array(L.chest(0.98 * math.sin(rad(t * 1.35)), z, 0.135))
        parts.append(disc(f"Drop{i}", tuple(p), (math.sin(rad(t)), -1, 0), 0.052, [(1, -0.02), (0.7, 0.024), (0, 0.036)], N.GO if i % 2 == 0 else LAPIS, 8))
    parts.append(Y.ring("Girdle", -0.50, 0.17, 0.076, N.GO, lip=0.0, rims="bt", back=True, relief=lambda c: 0.014 * np.abs(np.sin(c.x * 22))))
    return parts + [yoke(IVORY, relief=pleat(30, 0.016))]


def gold_mystic_arm(m):
    """A wide pleated half sleeve, gold at its edge."""
    trim, paint = edged(N.GO, 0.050)
    fan = sleeve_of(IVORY, [(-0.50, 0.770, 0.760), (-0.10, 0.700, 0.692), (0.34, 0.630, 0.625), (0.63, 0.590, 0.590), (0.745, 0.47, 0.47), (0.785, 0.004, 0.004)], lambda c: pleat(28, 0.032)(c) * smooth(0.8, 0.6, c.v) + trim(c), paint, us=21, n=6, name="Fan", low=lambda th: 0.22 * A.window(th, -90, 50, 24))
    return [Y.sleeve(IVORY), fan]


def gold_mystic_forearm(m):
    """Three rows of gold and blue closing the wrist, a snake of gold wound above them."""
    rows = [limb(f"Row{i}", [(z, 0.556, 0.556), (z + 0.045, 0.578, 0.578), (z + 0.09, 0.556, 0.556)], FULL, 12, us=BOX, vs=3, tone=N.GO if i % 2 == 0 else LAPIS, rims="", relief=lambda c: 0.012 * np.abs(np.sin(c.x * 34))) for i, z in enumerate((-0.48, -0.39, -0.30))]
    turn = lambda t: (0.575 * math.sin(t) * (abs(math.sin(t)) ** 10 + abs(math.cos(t)) ** 10) ** -0.1, -0.575 * math.cos(t) * (abs(math.sin(t)) ** 10 + abs(math.cos(t)) ** 10) ** -0.1)
    snake = roll("Snake", [(*turn(t), -0.10 + 0.034 * t) for t in np.linspace(0.6, 11.6, 27)], lambda u: 0.040 * np.clip(np.minimum(u, 1 - u) * 9 + 0.25, 0, 1), N.GO, us=30, sides=5, relief=lambda c: 0.006 * np.sin(c.y * 50 + c.x * 20))
    return [*Y.under(IVORY), Y.drum(A.ELBOW, IVORY), *rows, snake]


# ===================================================================================== Adamantine
def key_edge(c, e, tone, wide=0.13):
    """A border of square steps along an edge."""
    k = (c.y / 0.20) % 1
    step = np.where(k < 0.5, 0.30, 0.70) * wide
    line = np.maximum(smooth(0.012, 0.007, np.abs(e - step)), smooth(0.012, 0.007, np.minimum(np.abs(k - 0.5), np.minimum(k, 1 - k)) * 0.20) * (e > 0.28 * wide) * (e < 0.72 * wide))
    return np.maximum(line, smooth(0.010, 0.005, np.abs(e - wide))) * (e < wide * 1.1)


def adamant_light_torso(m):
    """The miner off shift: a thick sleeveless vest quilted in squares, and a belt as broad as two hands with blocks of adamantine on it."""
    vest, shirt = dark(m, 1.0), CREAM
    square = lambda c: groove(np.minimum(np.abs((c.x / 0.27) % 1 - 0.5), np.abs((c.y / 0.27) % 1 - 0.5)) * 0.27, 0.030, 0.026)
    middle = lambda c: (c.P[..., 1] < 0) * smooth(0.040, 0.030, np.abs(c.P[..., 0]))
    trim = lambda c: smooth(0.050, 0.042, c.et)
    parts = [Y.bodice(LC.TWILL), Y.neck(shirt, 0.86), limb("Vest", [(z, Y.girth(z, 1, 0.085), Y.girth(z, 2, 0.085)) for z in (-0.62, -0.40, -0.18, 0.02, 0.20, 0.40, 0.62, 0.80)], FULL, 7, us=Y.TORSO_US, vs=8, tone=m.cloth, bulge=L.swell, rims="bt", back=True, thick=0.05, relief=lambda c: 0.030 + square(c) * (1 - trim(c)) - 0.034 * middle(c) + 0.010 * (noise(c.x, c.y, 2, 4) - 0.5), layers=lambda c, h: [(trim(c), vest), (0.9 * middle(c), vest)])]
    for i, z in enumerate((0.52, 0.26, 0.0)):
        parts += [CU.plate(m, f"Clasp{i}", hemmed_round(((z - 0.075, 0.130), (z + 0.075, 0.130)), 0), 0, 13, "block", n=7, us=5, belly=0.0, thick=0.04)]
    parts.append(Y.ring("BroadBelt", -0.70, 0.36, 0.120, vest, lip=0.0, rims="bt", back=True, relief=lambda c: 0.6 * CU.seams(c) + groove(np.abs(c.y - 0.045), 0.010, 0.009)))
    for i, t in enumerate((-126, -84, -42, 0, 42, 84, 126)):
        parts.append(CU.plate(m, f"Block{i}", hemmed_round(((-0.68 if t else -0.74, 0.155), (-0.36 if t else -0.30, 0.150)), 0), t, 15 if t else 17, "block", n=6, us=5, belly=0.0, thick=0.05))
    q = L.chest(0, -0.52, 0.19)
    return parts + [disc("Gem", tuple(np.array(q) - (0, 0.008, 0)), (0, -1, 0), 0.100, [(1, 0.0), (0.72, 0.034), (0, 0.050)], A.GEM, 4), yoke(LC.TWILL, relief=lambda c: 0.4 * CU.seams(c))]


def adamant_light_arm(m):
    """The vest ends at the shoulder in a padded square edge; a linen sleeve comes out of it."""
    pad = limb("Pad", [(0.44, 0.625, 0.620), (0.52, 0.660, 0.655), (0.64, 0.620, 0.620), (0.745, 0.47, 0.47), (0.790, 0.004, 0.004)], FULL, 7, us=BOX, vs=5, tone=m.cloth, rims="b", back=True, thick=0.05, relief=lambda c: 0.014 * smooth(0.05, 0.04, c.eb), layers=lambda c, h: [(smooth(0.050, 0.042, c.eb), dark(m, 1.0))])
    return [Y.sleeve(CREAM), sleeve_of(CREAM, [(-0.62, 0.590, 0.585), (-0.30, 0.625, 0.618), (0.30, 0.600, 0.595), (0.60, 0.560, 0.560)], ruffled(10, 0.030), us=21, n=6, name="Linen"), pad]


def adamant_light_forearm(m):
    """The linen is bound close with straps; one square plate lies on the back of the arm."""
    return [*Y.under(CREAM), Y.drum(A.ELBOW, CREAM), lower_sleeve(dark(m, 1.0), [(-0.48, 0.548, 0.548), (0.12, 0.570, 0.570)], wound(0.15, 0.024), name="Straps", n=14), guard(m, foot=-0.44, top=0.10, half=34, shape="block")]


def adamant_mystic_torso(m):
    """A stiff stole hangs square from both shoulders over a plain earth robe; its steps are sewn in green."""
    robe = m.cloth
    stole = shade(m.leather, 0.9)

    def cut(c):
        x, front = np.abs(c.P[..., 0]), c.P[..., 1] < 0
        # two bands in front; behind they meet in the middle, over the strip that hangs from the belt
        mid, half = np.where(front, 0.42, 0.0), np.where(front, 0.20, 0.27)
        off = np.abs(np.abs(x - mid) - half)
        c.st = smooth(0.006, -0.006, np.abs(x - mid) - half)
        c.key = c.st * np.maximum(np.where(front, key_edge(c, x - 0.22, m.rim, 0.11), 0), smooth(0.012, 0.007, np.abs(off - 0.020)))
        return 0.045 * c.st + 0.012 * c.key + (1 - c.st) * 0.012 * np.abs(np.sin(x * 14))
    parts = [Y.bodice(robe), Y.neck(robe, 0.86), L.fitted("Robe", robe, 0.050, -0.62, 0.82, relief=cut, layers=lambda c, h: [(c.st, stole), (c.key, m.main)])]
    parts.append(CU.plate(m, "Yoke", hemmed_round(((0.40, 0.130), (0.56, 0.125)), 0), 0, 38, "block", n=7, us=7, belly=0.0, thick=0.05))
    parts += [disc("Gem", tuple(np.array(L.chest(0, 0.48, 0.165))), (0, -1, 0), 0.110, [(1, 0.0), (0.72, 0.036), (0, 0.052)], A.GEM, 4)]
    parts += [Y.ring("Belt", -0.56, 0.17, 0.105, dark(m, 0.8), lip=0.0, rims="bt", back=True), CU.plate(m, "Clasp", hemmed_round(((-0.62, 0.135), (-0.34, 0.130)), 0), 0, 12, "block", n=6, us=5, belly=0.0, thick=0.045)]
    return parts + [yoke(robe, relief=ruffled(20, 0.012))]


def adamant_mystic_arm(m):
    """A square shoulder like a cut step, and a straight sleeve."""
    steps = [CU.plate(m, f"Step{i}", [(z, 0.690 - 0.035 * i, 0.680 - 0.035 * i), (z + 0.20, 0.690 - 0.035 * i, 0.680 - 0.035 * i), (z + 0.215, 0.40, 0.40)], 90, 62, "block", n=9, us=9, belly=0.0, thick=0.05, back=True) for i, z in enumerate((0.36, 0.58))]
    return [Y.sleeve(m.cloth), sleeve_of(m.cloth, [(-0.60, 0.640, 0.630), (-0.10, 0.610, 0.604), (0.62, 0.592, 0.592), (0.745, 0.47, 0.47), (0.785, 0.004, 0.004)], ruffled(8, 0.018), us=19), *steps]


def adamant_mystic_forearm(m):
    """A straight wide sleeve cut off square, a stepped border at its mouth."""
    stole = shade(m.leather, 0.9)
    at = lambda c: smooth(0.206, 0.198, c.eb)

    def key(c):
        k, e = (c.x / 0.20) % 1, c.eb
        step = np.where(k < 0.5, 0.075, 0.145)
        return np.maximum.reduce([smooth(0.012, 0.007, np.abs(e - step)), smooth(0.012, 0.007, np.minimum(np.abs(k - 0.5), np.minimum(k, 1 - k)) * 0.20) * (e > 0.07) * (e < 0.15), smooth(0.012, 0.006, np.abs(e - 0.03)), smooth(0.012, 0.006, np.abs(e - 0.188))]) * at(c)
    wide = lower_sleeve(m.cloth, [(-0.52, 0.760, 0.750), (-0.10, 0.690, 0.685), (0.28, 0.600, 0.600)], lambda c: 0.012 * at(c) + 0.012 * key(c), lambda c, h: [(at(c), stole), (key(c), m.main)], n=9)
    return [*Y.under(CREAM, relief=wound(0.15)), Y.drum(A.ELBOW, m.cloth), wide]


# ===================================================================================== Obsidian
VIOLET = replace(Q.WRAP, base="#6A5A92", light="#B0A0D8", dark="#2A2240")


def strapped(c, pitch=0.24, slope=0.34, tone=None):
    """Broad straps wound over one another, slanting."""
    k = ((c.y + slope * c.P[..., 0]) / pitch) % 1
    c.lap = smooth(0.10, 0.0, k) + smooth(0.93, 1.0, k)
    n = np.floor((c.y + slope * c.P[..., 0]) / pitch)
    c.odd = (n % 3 == 1)
    return 0.036 * k + 0.012 * (noise(c.x, c.y, 2, 5) - 0.5)


def obsidian_light_torso(m):
    """Bound for the glass desert: long straps wound round the body from the ribs to the hips, one thrown over the right shoulder, glass caught in the wrapping on the left."""
    parts = [Y.bodice(Q.WRAP), Y.neck(Q.SAND, 0.88), L.fitted("Shirt", Q.SAND, 0.036, 0.10, 0.83, relief=ruffled(19, 0.020))]
    parts.append(L.fitted("Straps", Q.WRAP, 0.066, -0.64, 0.42, rims="bt", back=True, relief=strapped, layers=lambda c, h: [(0.9 * c.odd, VIOLET), (0.5 * c.lap, A.SOOT)], high=lambda th: 0.10 * np.sin(np.radians(np.asarray(th)))))
    parts += [strap_over("Sling", -0.62, 0.80, 0.70, 0.02, 0.26, VIOLET, 0.12), strap_over("SlingBack", -0.62, 0.80, 0.70, 0.02, 0.26, VIOLET, 0.085, True)]
    for i, (x, z, a, long) in enumerate(((0.62, 0.02, 62, 0.42), (0.52, -0.08, 34, 0.34), (0.66, -0.12, 80, 0.30), (0.40, -0.02, 14, 0.26))):  # splinters pushed through the sling's end
        p = np.array(L.chest(x, z, 0.13))
        parts.append(shard(f"Splinter{i}", tuple(p), tuple(p + long * np.array((math.sin(rad(a)) * 0.6, -0.24, math.cos(rad(a))))), 0.15, m.main, (0.3, -1, 0), thick=0.05, us=3, vs=(0, 0.45, 1), rims="btlr", back=True, **m.skin))
    parts += [Y.ring("Belt", -0.72, 0.13, 0.100, dark(m, 0.9), lip=0.0, rims="bt", back=True), disc("Ring", L.chest(0.10, -0.655, 0.125), (0, -1, 0), 0.115, [(1, -0.01), (0.88, 0.030), (0.68, 0.026), (0.62, 0.0)], m.rim, 10), yoke(Q.WRAP, relief=lambda c: 0.4 * CU.seams(c))]
    return parts


def obsidian_light_arm(m, left=False):
    """Straps up the whole arm. On the left three great splinters of glass stand in the wrapping."""
    wrap = [Y.sleeve(Q.WRAP), sleeve_of(Q.WRAP, relief=strapped, layers=lambda c, h: [(0.9 * c.odd, VIOLET), (0.5 * c.lap, A.SOOT)])]
    if left:
        for i, (y, z, w, h) in enumerate(((-0.24, 0.50, 0.30, 0.50), (0.08, 0.46, 0.36, 0.66), (0.34, 0.46, 0.26, 0.40))):
            wrap.append(shard(f"Glass{i}", (0.560, y, z - 0.30), (0.700, y * 1.25, z + h), w, m.main, (1, 0, 0), thick=0.07, us=3, vs=(0, 0.35, 0.7, 1), rims="btlr", back=True, **m.skin))
    return wrap


def obsidian_light_forearm(m):
    """The strapping goes on to the wrist, one flaked plate tied along the outside, the strap's loose end hanging."""
    wrap = lower_sleeve(Q.WRAP, [(-0.48, 0.550, 0.550), (0.24, 0.575, 0.575)], strapped, lambda c, h: [(0.9 * c.odd, VIOLET), (0.5 * c.lap, A.SOOT)], name="Wound", n=13)
    tail = shard("TailEnd", (0.50, 0.50, -0.18), (0.58, 0.66, -0.66), 0.17, VIOLET, (0.5, 1, 0), thick=0.02, us=3, vs=(0, 0.5, 1), rims="lr", back=True)
    return [*Y.under(Q.WRAP), Y.drum(A.ELBOW, Q.WRAP), wrap, tail, guard(m, foot=-0.50, top=0.22, half=30)]


def frayed(c, h):
    """Two thin woven stripes and a worn dark edge along a torn hem."""
    line = np.maximum(smooth(0.014, 0.008, np.abs(c.eb - 0.085)), smooth(0.010, 0.005, np.abs(c.eb - 0.125)))
    return [(0.9 * line, VIOLET), (0.8 * smooth(0.030, 0.0, c.eb), A.SOOT)]


def obsidian_mystic_torso(m):
    """Three ragged shawls one over the other, each a different grey, splinters of glass sewn into the lowest hem."""
    parts = [Y.bodice(Q.WRAP), Y.neck(VIOLET, 0.90), L.fitted("Gown", Q.WRAP, 0.040, -0.62, 0.60, relief=ruffled(17, 0.018))]
    for i, (z, a, b, tone, deep) in enumerate(((-0.12, 1.10, 0.860, A.CHAR, 0.34), (0.18, 1.07, 0.830, Q.SAND, 0.30), (0.46, 1.01, 0.790, VIOLET, 0.26))):
        o = 0.012 * i
        rows = [(z, a, b), (z + 0.18, a - 0.035 + o, b - 0.03 + o), (0.72 + 0.03 * i, 0.86 + o, 0.68 + o), (0.84 + 0.02 * i, 0.68 + o, 0.575 + o)]
        parts.append(tier(f"Shawl{i}", rows, 11 - i, deep, tone, 4.6, wild=0.65, first=3.1 * i, bulge=L.swell, layers=frayed, relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 9 + c.v * 2)) + 0.012 * (noise(c.x, c.y, 2, 5) - 0.5)))
    for i in range(10):  # the glass in the hem
        t = -150 + 33.3 * i
        k = (abs(math.sin(rad(t)) / 1.09) ** 4.6 + abs(math.cos(rad(t)) / 0.87) ** 4.6) ** (-1 / 4.6)
        p = np.array((k * math.sin(rad(t)), -k * math.cos(rad(t)), -0.12))
        o = np.array((math.sin(rad(t)), -math.cos(rad(t)), 0))
        parts.append(shard(f"Splinter{i}", tuple(p + o * 0.015 + (0, 0, 0.12)), tuple(p + o * 0.05 - (0, 0, 0.30 + 0.10 * (i % 3))), 0.13, m.main, tuple(o), thick=0.05, us=3, vs=(0, 0.45, 1), rims="btlr", back=True, **m.skin))
    p = L.chest(-0.14, 0.52, 0.22)
    parts.append(shard("Pin", tuple(np.array(p) + (-0.20, 0, 0.22)), tuple(np.array(p) + (0.22, -0.03, -0.24)), 0.14, m.main, (0, -1, 0), thick=0.05, us=3, vs=(0, 0.3, 1), rims="btlr", back=True, **m.skin))
    return parts + [Y.ring("Belt", -0.58, 0.14, 0.070, VIOLET, lip=0.0, rims="bt", back=True, relief=wound(0.10)), yoke(Q.WRAP, relief=ruffled(18, 0.014))]


def obsidian_mystic_arm(m):
    """The shawls go on over the arm, two of them, torn as the wind left them."""
    parts = [Y.sleeve(Q.WRAP, relief=ruffled(9, 0.018))]
    for i, (z, tone) in enumerate(((-0.22, A.CHAR), (0.12, Q.SAND))):
        o = 0.022 * i
        parts.append(tier(f"Rag{i}", [(z, 0.690 + o, 0.700 + o), (0.40, 0.630 + o, 0.635 + o), (0.63, 0.594 + o, 0.594 + o), (0.710 + o, 0.580 + o, 0.580 + o), (0.780 + o, 0.46, 0.46), (0.808 + o, 0.004, 0.004)], 8, 0.34, tone, 9, wild=0.6, first=2.0 + i, layers=frayed, relief=lambda c: (0.026 * np.abs(np.sin(c.u * math.pi * 7 + c.v * 2)) + 0.012 * (noise(c.x, c.y, 2, 5) - 0.5)) * smooth(0.8, 0.6, c.v)))
    return parts


def obsidian_mystic_forearm(m):
    """A torn sleeve over close wrapping, two splinters on its edge."""
    parts = [*Y.under(VIOLET, relief=wound(0.13)), Y.drum(A.ELBOW, Q.WRAP), tier("Torn", [(-0.20, 0.720, 0.715), (0.06, 0.660, 0.655), (0.28, 0.580, 0.580)], 9, 0.36, Q.WRAP, 6, wild=0.6, first=1.3, layers=frayed, relief=ruffled(9, 0.028))]
    return parts + [shard(f"Splinter{i}", (0.700, y, -0.16), (0.755, y * 1.1, -0.56 + 0.1 * i), 0.13, m.main, (1, 0, 0), thick=0.05, us=3, vs=(0, 0.45, 1), rims="btlr", back=True, **m.skin) for i, y in enumerate((-0.16, 0.18))]


# ===================================================================================== Mithral
MOSS = replace(LC.SCARF, base="#6E8A68", light="#B4C8A4", dark="#2A3826")
LICHEN = replace(LC.SCARF, base="#A9BC9A", light="#DDE8D0", dark="#4A5A42")  # pale moss: undyed linen here reads as bare skin


def leafy(name, rows, count, deep, tone, first=0.0, n=6, vein=None, **kw):
    """A row of leaves cut from one cloth, each with its rib and side veins."""
    span = kw.pop("span", FULL)

    def relief(c):
        q = (c.u * count) % 1 - 0.5
        w = c.width / count
        rib = smooth(0.012, 0.005, np.abs(q) * w)
        side = np.abs(((c.y + np.abs(q) * w * 1.3) / 0.12) % 1 - 0.5) * 0.12
        c.vein = np.maximum(rib, 0.7 * smooth(0.009, 0.004, side)) * smooth(0.95, 0.7, c.v)
        c.hem = smooth(0.026, 0.018, c.eb)
        return 0.040 * np.sqrt(np.clip(1 - (np.abs(q) * 2) ** 2.2, 0, 1)) - 0.012 * c.vein + 0.010 * c.hem
    return tier(name, rows, count, deep, tone, n, span, first, relief=relief, layers=lambda c, h: [(0.7 * c.vein, vein or shade(tone, 0.55)), (0.8 * c.hem, vein or shade(tone, 0.55))], **kw)


def mithral_light_torso(m):
    """A tunic of leaves in three greens, layer over layer, a spray of mithral leaves growing up from the belt to the left shoulder."""
    greens = (shade(MOSS, 0.78), m.cloth, MOSS)
    parts = [Y.bodice(greens[0]), Y.neck(LICHEN, 0.88)]
    for i, (z, top) in enumerate(((-0.50, -0.02), (-0.18, 0.32), (0.16, 0.82))):
        zs = [z, *[q for q in (-0.10, 0.10, 0.30, 0.52) if z + 0.12 < q < top - 0.12], top]
        o = 0.052 + 0.016 * i
        parts.append(leafy(f"Leaves{i}", [(q, Y.girth(q, 1, o + 0.03 * (q == z)), Y.girth(q, 2, o + 0.03 * (q == z))) for q in zs], 14, 0.30, greens[i], n=7, bulge=L.swell, vein=None if i != 1 else shade(MOSS, 0.5)))
    stem = [L.chest(-0.44 + 0.95 * k ** 1.2, -0.46 + 1.16 * k, 0.150) for k in np.linspace(0, 1, 7)]
    parts.append(roll("Stem", stem, 0.024, m.rim, us=13, sides=5))
    for i, k in enumerate((0.14, 0.28, 0.42, 0.56, 0.70, 0.84)):
        a, b = np.array(L.chest(-0.44 + 0.95 * k ** 1.2, -0.46 + 1.16 * k, 0.155)), i % 2 * 2 - 1
        d = np.array((0.30 * b + 0.10, -0.02, 0.22 - 0.05 * b))
        parts.append(shard(f"Leaf{i}", tuple(a), tuple(a + d * (1.15 - 0.4 * k)), 0.17, m.main, (0, -1, 0), thick=0.035, belly=0.3, us=3, vs=(0, 0.4, 0.75, 1), rims="btlr", back=True))
    return parts + [Y.ring("Belt", -0.66, 0.13, 0.085, dark(m), lip=0.0, rims="bt", back=True, relief=lambda c: 0.012 * np.abs(np.sin(c.x * 20 + 3 * np.sin(c.y * 40)))), yoke(greens[0], relief=lambda c: 0.4 * CU.seams(c))]


def mithral_light_arm(m):
    """A linen sleeve under two layers of leaves that lie over the shoulder."""
    parts = [Y.sleeve(LICHEN), sleeve_of(LICHEN, [(-0.62, 0.575, 0.570), (0.10, 0.590, 0.585), (0.45, 0.580, 0.580)], ruffled(9, 0.022), us=19, n=7, name="Linen")]
    for i, (z, tone) in enumerate(((0.10, m.cloth), (0.34, MOSS))):
        o = 0.024 * i
        parts.append(leafy(f"Leaves{i}", [(z, 0.660 + o, 0.655 + o), (0.52, 0.620 + o, 0.620 + o), (0.655, 0.575 + o, 0.575 + o), (0.755 + o, 0.44, 0.44), (0.795 + o, 0.004, 0.004)], 9, 0.26, tone, vein=shade(MOSS, 0.5)))
    return parts


def mithral_light_forearm(m):
    """A vine of mithral climbs the forearm."""
    lace = lower_sleeve(dark(m), [(-0.48, 0.548, 0.548), (0.16, 0.566, 0.566)], lambda c: 0.6 * CU.seams(c), name="Bracer", n=13, high=lambda th: 0.14 * np.clip(1 - near(th, 90) / 55, 0, 1))
    vine = [(0.600, 0.16 * math.sin(k * 5.0), -0.46 + 0.72 * k) for k in np.linspace(0, 1, 9)]
    parts = [*Y.under(LICHEN), Y.drum(A.ELBOW, LICHEN), lace, roll("Vine", vine, 0.022, m.rim, us=15, sides=5)]
    for i, k in enumerate((0.16, 0.36, 0.56, 0.76, 0.96)):
        a, s = np.array((0.606, 0.16 * math.sin(k * 5.0), -0.46 + 0.72 * k)), i % 2 * 2 - 1
        parts.append(shard(f"Leaf{i}", tuple(a), tuple(a + (0.02, 0.22 * s, 0.16)), 0.13, m.main, (1, 0, 0), thick=0.03, belly=0.3, us=3, vs=(0, 0.45, 1), rims="btlr", back=True))
    return parts


def mithral_mystic_torso(m):
    """A pale close gown; long mithral leaves lie down from the neck over breast and shoulders like a folded flower."""
    gown = m.cloth

    def vines(c):
        x, z = np.abs(c.P[..., 0]), c.P[..., 2]
        c.vine = smooth(0.012, 0.006, np.abs(x - 0.10 - 0.09 * np.sin(z * 9))) * (c.P[..., 1] < 0) * (z < 0.30)
        c.bud = smooth(0.034, 0.026, np.hypot(x - 0.10 - 0.09 * np.sin(z * 9) - 0.05 * np.sign(np.sin(z * 18)), ((z / 0.175) % 1 - 0.5) * 0.175)) * (c.P[..., 1] < 0) * (z < 0.30)
        return 0.010 * np.maximum(c.vine, c.bud) + groove(np.where(c.P[..., 1] < 0, np.abs(x - 0.60), np.minimum(x, np.abs(x - 0.5))), 0.014, 0.012)
    parts = [Y.bodice(gown), Y.neck(gown, 0.86), L.fitted("Gown", gown, 0.042, -0.62, 0.82, relief=vines, layers=lambda c, h: [(np.maximum(c.vine, c.bud), m.main)])]
    for i, (count, foot, top, o, shift) in enumerate(((10, 0.10, 0.76, 0.0, 18), (10, 0.34, 0.86, 0.030, 0))):
        for k in range(count):
            t = -180 + 36 * k + shift
            front = 0.5 + 0.5 * math.cos(rad(t))
            f = foot - 0.16 * front * (i == 0)
            rows = [(f, 1.03 + o, 0.735 + o), (f + 0.22, 1.01 + o, 0.735 + o), (0.66, 0.90 + o, 0.690 + o), (top, 0.71 + o, 0.590 + o)]
            parts.append(CU.plate(m, f"Leaf{i}{k}", rows, t, 17, "leaf", n=4.6, us=3, belly=0.04, thick=0.035))
    return parts + [Y.ring("Girdle", -0.50, 0.12, 0.066, m.rim, lip=0.0, rims="bt", back=True, relief=lambda c: 0.014 * np.sin(c.x * 16 + 6 * c.y)), yoke(gown, relief=ruffled(18, 0.012)), *CU.stone(m, L.chest(0, 0.66, 0.15), (0, -1, 0.1), 0.075, 0.9)]


def mithral_mystic_arm(m):
    """The sleeve is all leaves, row over row."""
    parts = [Y.sleeve(m.cloth)]
    for i, (z, top, tone) in enumerate(((-0.46, -0.02, shade(MOSS, 0.85)), (-0.16, 0.30, m.cloth), (0.14, 0.62, MOSS))):
        o = 0.018 * i
        rows = [(z, 0.655 + o, 0.650 + o), (top, 0.590 + o, 0.590 + o)] + ([(0.755, 0.46, 0.46), (0.800, 0.004, 0.004)] if i == 2 else [])
        parts.append(leafy(f"Row{i}", rows, 9, 0.24, tone, vein=shade(MOSS, 0.5)))
    return parts


def mithral_mystic_forearm(m):
    """The leaves open wide over the hand."""
    parts = [*Y.under(LICHEN), Y.drum(A.ELBOW, m.cloth)]
    for i, (z, top, a, tone) in enumerate(((-0.42, 0.00, 0.800, shade(MOSS, 0.85)), (-0.16, 0.18, 0.735, m.cloth), (0.06, 0.32, 0.665, MOSS))):
        parts.append(leafy(f"Row{i}", [(z, a, a - 0.01), ((z + top) / 2, a - 0.05, a - 0.055), (top, 0.590 + 0.01 * i, 0.590 + 0.01 * i)], 9, 0.22, tone, vein=shade(MOSS, 0.5)))
    return parts


# ===================================================================================== the suits
def boots(tone, top=0.10, fold=None, hose=None, relief=None, layers=None):
    """legs() with a plain dye for the hose."""
    return legs(hose, tone, top, relief, layers, fold)


def adamant_shins(m):
    return [*_miner_shins(m), CU.plate(m, "Knee", [(0.12, 0.655, 0.690), (0.44, 0.650, 0.685)], 0, 34, "block", n=8, us=5, belly=0.0, thick=0.05)]


_miner_legs, _miner_shins = full_trousers(lambda m: LC.TWILL)
_left = lambda build: lambda m: build(m, True)
SUITS_TWO = {
    ("Steel", "Dex"): dict(Torso=steel_light_torso, Pauldron=steel_light_arm, Bracer=steel_light_forearm, **boots(lambda m: dark(m), 0.18, lambda m: shade(m.leather, 1.15), lambda m: CREAM)),
    ("Iron", "Dex"): dict(Torso=iron_light_torso, Pauldron=iron_light_arm, Bracer=iron_light_forearm, **boots(lambda m: dark(m, 0.8), -0.06, None, lambda m: LC.TWILL)),
    ("Iron", "Arcane"): dict(Torso=iron_mystic_torso, Pauldron=iron_mystic_arm, Bracer=iron_mystic_forearm, **boots(lambda m: dark(m, 0.7), -0.10, None, lambda m: LC.TWILL)),
    ("ColdIron", "Dex"): dict(Torso=cold_light_torso, Pauldron=cold_light_arm, Bracer=cold_light_forearm, Cuisse=lambda m: [Y.hose(shade(LC.WOOLEN, 0.75))], Greave=lambda m: [Y.hose(shade(LC.WOOLEN, 0.75), True), Y.drum(A.KNEE, shade(LC.WOOLEN, 0.75)), *L.boot(dark(m, 0.95), 0.02, relief=wound(0.17, 0.016)), fur("BootFur", [(-0.04, 0.575, 0.590), (0.06, 0.640, 0.655), (0.16, 0.565, 0.580)], 9, us=BOX)]),
    ("ColdIron", "Arcane"): dict(Torso=cold_mystic_torso, Pauldron=cold_mystic_arm, Bracer=cold_mystic_forearm, **boots(lambda m: dark(m, 0.9), -0.10, None, lambda m: shade(LC.WOOLEN, 0.8))),
    ("Silver", "Dex"): dict(Torso=silver_light_torso, Pauldron=silver_light_arm, PauldronL=_left(silver_light_arm), Bracer=silver_light_forearm, **boots(lambda m: dark(m, 0.8), 0.24, None, lambda m: shade(Q.NIGHT, 1.45))),
    ("Silver", "Arcane"): dict(Torso=silver_mystic_torso, Pauldron=silver_mystic_arm, Bracer=silver_mystic_forearm, **boots(lambda m: dark(m, 0.7), -0.10, None, lambda m: shade(Q.NIGHT, 1.45))),
    ("Gold", "Dex"): dict(Torso=gold_light_torso, Pauldron=gold_light_arm, Bracer=gold_light_forearm, **boots(lambda m: dark(m, 1.0), -0.12, None, lambda m: IVORY, wound(0.16, 0.018))),
    ("Gold", "Arcane"): dict(Torso=gold_mystic_torso, Pauldron=gold_mystic_arm, Bracer=gold_mystic_forearm, **boots(lambda m: dark(m, 0.9), -0.20, None, lambda m: IVORY)),
    ("Adamantine", "Dex"): dict(Torso=adamant_light_torso, Pauldron=adamant_light_arm, Bracer=adamant_light_forearm, Cuisse=_miner_legs, Greave=adamant_shins),
    ("Adamantine", "Arcane"): dict(Torso=adamant_mystic_torso, Pauldron=adamant_mystic_arm, Bracer=adamant_mystic_forearm, **boots(lambda m: dark(m, 0.8), -0.10, None, lambda m: m.cloth)),
    ("Obsidian", "Dex"): dict(Torso=obsidian_light_torso, Pauldron=obsidian_light_arm, PauldronL=_left(obsidian_light_arm), Bracer=obsidian_light_forearm, **boots(lambda m: dark(m, 0.9), -0.16, None, lambda m: Q.WRAP, wound(0.17, 0.026))),
    ("Obsidian", "Arcane"): dict(Torso=obsidian_mystic_torso, Pauldron=obsidian_mystic_arm, Bracer=obsidian_mystic_forearm, **boots(lambda m: dark(m, 0.8), -0.16, None, lambda m: Q.WRAP, wound(0.17, 0.020))),
    ("Mithral", "Dex"): dict(Torso=mithral_light_torso, Pauldron=mithral_light_arm, Bracer=mithral_light_forearm, **boots(lambda m: dark(m), 0.16, lambda m: shade(MOSS, 0.8), lambda m: LICHEN)),
    ("Mithral", "Arcane"): dict(Torso=mithral_mystic_torso, Pauldron=mithral_mystic_arm, Bracer=mithral_mystic_forearm, **boots(lambda m: dark(m), -0.10, None, lambda m: m.cloth)),
}
