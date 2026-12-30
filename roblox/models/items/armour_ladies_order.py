"""Lumengard's paladins, the female versions as real armour (owner, Dec 30: the first ones looked like brickwork).

Purpose: one order in one harness: arming coat, mail, forged plate. A camp's faith shows only in the metalwork, the cloth and one crest.
Every piece answers three questions: what is it, what holds it, how does she move in it. No bricks, slabs, baskets or carved stone.
Names (Thanatos) = dark blued steel over violet, the names of the dead etched along the edges, a few name plates on chains.
Furnace (Agni) = black iron from the fire, its edges in the colours of tempering, red hide and wool.
Dependencies: camps_plate.py (when his half has it), armour_ladies_camps.py (gorget, limb paths), armour_ladies_hunt.py, armour_ladies_legend.py, lady_kit.py, panel_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN, EARS_ONLY.
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py.
"""
from __future__ import annotations

import math
from dataclasses import dataclass
from typing import Callable

import numpy as np

import armour_head_fit
import armour_ladies_camps as P
import armour_ladies_hunt as L
import armour_lady_helms as W
import armour_mithral as M
import armour_shapes as S
import armour_smith as A
import camps_kit as C
import camps_weave as V
import lady_kit as Y
import plate as K
from armour_cuts import shade
from armour_ladies_legend import body, shin, shoes
from armour_ladies_myth import rim_of
from armour_smith import FULL, near
from plate import Tone, disc, limb, noise, roll, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
SNUG = Y.SNUG

# ===================================================================================== the harness every paladin wears
MAIL = Tone("#6C727B", "#B9C0C8", "#23262B", rough=0.50, metal=0.85, streak=0.0, mottle=0.06, shine=0.10, edge=0.3)
LEATHER = Tone("#3E2C22", "#6A4C38", "#1C120C", rough=0.75, metal=0.0, streak=0.0, mottle=0.12, shine=0.06, edge=0.4)
BUCKLE = Tone("#8D949C", "#D8DEE4", "#3A3F45", rough=0.40, metal=0.9, streak=0.0, mottle=0.06)


def mail(p=0.088):
    """dict(relief=, layers=): riveted rings in rows, each row half a ring over."""
    def link(c):
        row = np.floor(c.y / (p * 0.62))
        out = np.zeros_like(c.x)
        for k in (0, 1):  # a ring reaches into the row above
            r = row - k
            x = ((c.x / p + 0.5 * (r % 2)) % 1 - 0.5) * p
            y = c.y - (r + 0.8) * p * 0.62
            out = np.maximum(out, smooth(0.017, 0.007, np.abs(np.hypot(x, y) - p * 0.42)))
        return out
    return dict(relief=lambda c: 0.012 * link(c), layers=lambda c, h: [(0.85 * (1 - link(c)), V.flat("#16181C"))])


@dataclass(frozen=True)
class Look:
    steel: Tone
    cloth: Tone  # the arming coat
    leather: Tone
    trim: Callable  # trim(edges, seed) -> dict(relief=, layers=): the camp's work on a plate
    fine: Callable  # fine(edges, seed): the faith, kept to the brow, the shoulder caps, the cuffs and the plackart
    mail: Tone = MAIL


def add(*works):
    """Several reliefs and layers on one plate."""
    works = [w for w in works if w]
    return dict(relief=lambda c: sum(w["relief"](c) for w in works if w.get("relief")), layers=lambda c, h: [q for w in works if w.get("layers") for q in w["layers"](c, h)])


def keel(high=0.030, wide=0.050, centre=0):
    """A plate drawn out to a ridge down its middle, so a point glances off."""
    return dict(relief=lambda c: high * np.exp(-((near(np.degrees(np.arctan2(c.P[..., 0], -c.P[..., 1])), centre) * math.pi / 180 * 0.6) / wide) ** 2))


def gored(step=15.0, deep=0.020):
    """Flutes fanned up from the waist: they stiffen a thin plate and lead a point aside."""
    def hollow(c):
        t = np.degrees(np.arctan2(c.P[..., 0], -c.P[..., 1]))
        side = np.where(near(t, 0) < 90, near(t, 0), near(t, 180))
        return A.flutes(side, step, deep) * smooth(52, 44, side) * smooth(0.03, 0.10, c.et) * smooth(0.02, 0.08, c.eb)
    return dict(relief=hollow)


def quilt(c):
    """An arming coat, stitched in upright channels."""
    return 0.022 * np.abs(np.sin(c.x * math.pi / 0.125)) ** 0.6 + 0.006 * (noise(c.x, c.y, 2.2, 5) - 0.5)


def buckle(name, at, out=(0, -1, 0), r=0.045):
    return disc(name, at, out, r, [(1, -0.015), (0.95, 0.020), (0.62, 0.020), (0.55, 0.0), (0, 0.0)], BUCKLE, 8)


def tasset(k: Look, name, t, half=20, foot=-1.32, top=-0.80):
    """A thigh plate, hung by two straps from the fauld, so it lifts with the leg."""
    a, b = Y.girth(-0.90, 1, 0.115), Y.girth(-0.90, 2, 0.130)
    rows = [(foot, a + 0.085, b + 0.095), (foot + 0.18, a + 0.070, b + 0.080), (top, a + 0.015, b + 0.020)]
    return limb(name, rows, (t - half, t + half), 5, us=7, vs=[0, 0.22, 0.45, 1], tone=k.steel, rims="btlr", back=True, thick=0.04, low=lambda th: -0.10 * np.clip(1 - (near(th, t) / half) ** 2, 0, 1), sides=lambda v: 3.5 * (1 - v) ** 2, **add(keel(0.016, 0.05, t), k.fine("b", int(abs(t)))))


def harness_torso(k: Look, crest=None):
    """Arming coat, mail to the waist, a breast and a back plate buckled over the shoulders, a plackart over the belly, three lames and four thigh plates."""
    parts = [Y.bodice(k.cloth), Y.neck(k.cloth, 0.86), L.fitted("Mail", k.mail, 0.030, -0.70, 0.79, rims="", **mail())]
    parts.append(Y.breast("Breast", 0, k.steel, out=0.012, neckline=-0.12, us=15, **add(keel(), k.trim("ts", 3))))
    parts.append(Y.breast("Back", 180, k.steel, out=0.006, us=11, **add(keel(0.016, 0.06, 180), k.trim("ts", 4))))
    # the plackart: cut to the waist, rising to a point before and behind, riveted on the breast there so the waist can bend under it
    rise = lambda th: 0.30 * np.clip(1 - near(th, 0) / 58, 0, 1) ** 1.3 + 0.16 * np.clip(1 - near(th, 180) / 58, 0, 1) ** 1.3
    parts.append(L.fitted("Plackart", k.steel, 0.074, -0.46, 0.02, high=rise, rims="bt", back=True, thick=0.04, us=[-180, -165, -149, -118, -90, -62, -45, -30, -15, 0, 15, 30, 45, 62, 90, 118, 149, 165, 180], **add(keel(0.024), gored(), k.trim("t", 5))))
    for i, x in enumerate((0.0,)):
        parts.append(disc("Rivet", L.chest(x, 0.235, 0.100), (0, -1, 0.1), 0.036, [(1, -0.02), (0.82, 0.018), (0, 0.030)], BUCKLE, 8))
    arch = lambda th: 0.055 * np.clip(1 - near(th, 0) / 40, 0, 1) + 0.055 * np.clip(1 - near(th, 180) / 40, 0, 1)
    for i in range(3):  # each lame rides over the next one down on leathers inside
        parts.append(Y.ring(f"Fauld{i}", -0.585 - 0.125 * i, 0.175, 0.100 - 0.010 * i + 0.012 * i, k.steel, low=arch, lip=0.022, rims="b", back=True, **k.trim("b" if i == 2 else "", 6 + i)))
    parts += [tasset(k, f"Tasset{t}", t) for t in (-30, 30)]
    for t in (-30, 30):
        for d in (-9, 9):
            th = math.radians(t + d)
            a, b = Y.girth(-0.86, 1, 0.155), Y.girth(-0.86, 2, 0.165)
            q = (abs(math.sin(th)) / a) ** 5 + (abs(math.cos(th)) / b) ** 5
            q = q ** (-1 / 5)
            x, y = q * math.sin(th), -q * math.cos(th)
            parts.append(disc(f"Strap{t}{d}", (x, y, -0.845), (math.sin(th), -math.cos(th), 0.05), 0.042, [(1, -0.03), (0.85, 0.014), (0, 0.022)], BUCKLE, 7))
    for s in (-1, 1):  # the shoulder straps that carry breast and back
        path = [body(s * 0.60, 0.60, 0.075), (s * 0.60, -0.44, 0.83), (s * 0.60, 0.0, 0.865), (s * 0.60, 0.40, 0.83), body(s * 0.60, 0.60, 0.075, True)]
        parts.append(K.ribbon(f"Carry{s}", path[::s], 0.13, k.leather, across=(1, 0, 0), us=9, vs=2, thick=0.03, rims="bt", back=True))
        parts.append(buckle(f"Buckle{s}", tuple(np.array(L.chest(s * 0.60, 0.61, 0.105))), r=0.060))
    gorget = P.high_steel()[1]
    made = k.trim("t", 9)
    gorget.tone, gorget.relief, gorget.layers = k.steel, made["relief"], made["layers"]
    parts += [gorget, limb("Collar", [(0.64, 0.80, 0.600), (0.74, 0.74, 0.590), (0.81, 0.66, 0.560)], FULL, 2.8, us=21, vs=3, tone=k.steel, rims="b", back=True, thick=0.035, low=lambda th: -0.10 * np.clip(1 - near(th, 0) / 50, 0, 1) - 0.06 * np.clip(1 - near(th, 180) / 50, 0, 1), **k.trim("b", 10))]
    parts += C.wall_stone(L.chest(0, 0.34, 0.075), (0, -1, 0.05), 0.105, seat=k.steel)
    parts.append(Y.yoke(k.cloth))
    return parts + (crest or [])


INNER = lambda deep: lambda th: deep * A.window(th, -90, 50, 24)
AROUND = [-24, -8, 14, 36, 60, 90, 120, 144, 166, 188, 204]


def harness_pauldron(k: Look):
    """A shoulder cap and three lames, each sliding under the one above on leathers, over a mail sleeve."""
    parts = [Y.sleeve(k.cloth, quilt), limb("MailSleeve", [(-0.16, 0.585, 0.585), (0.10, 0.580, 0.580), (0.40, 0.575, 0.575)], FULL, 6, us=A.BOX, vs=3, tone=k.mail, rims="b", back=True, thick=0.03, low=INNER(0.16), **mail())]
    for i, (z, r) in enumerate(((0.00, 0.640), (0.13, 0.658), (0.26, 0.676))):
        dip = lambda th: -0.050 * np.clip(1 - near(th, 90) / 70, 0, 1)
        parts.append(limb(f"Lame{i}", [(z, r, r), (z + 0.10, r - 0.010, r - 0.010), (z + 0.20, r - 0.050, r - 0.050)], (-24, 204), 4.6, us=AROUND, vs=3, tone=k.steel, rims="blr", back=True, thick=0.04, low=dip, sides=lambda v: 10 * (1 - v) ** 2, **add(keel(0.014, 0.05, 90), k.trim("b" if i == 0 else "", 12 + i))))
    parts.append(limb("Cap", [(0.39, 0.706, 0.700), (0.52, 0.690, 0.684), (0.66, 0.610, 0.606), (0.765, 0.450, 0.450), (0.825, 0.200, 0.200), (0.835, 0.004, 0.004)], FULL, 4.2, us=17, vs=[0, 0.16, 0.36, 0.58, 0.82, 1], tone=k.steel, rims="b", back=True, thick=0.045, low=lambda th: 0.17 * A.window(th, -90, 56, 26) - 0.05 * np.clip(1 - near(th, 90) / 70, 0, 1), **add(keel(0.024, 0.05, 90), k.fine("b", 15))))
    return parts


def harness_bracer(k: Look):
    """A vambrace closed by two buckles inside, drawn out to a point over the elbow, mail in the crook."""
    guard = limb("Vambrace", [(-0.46, 0.598, 0.598), (-0.36, 0.572, 0.572), (-0.10, 0.590, 0.590), (0.14, 0.622, 0.622)], FULL, 5.2, us=A.BOX, vs=5, tone=k.steel, rims="bt", back=True, thick=0.04, high=lambda th: 0.15 * np.clip(1 - near(th, 90) / 60, 0, 1), **add(keel(0.024, 0.06, 90), k.trim("t", 21), k.fine("b", 22)))
    crook = Y.drum(A.ELBOW, k.mail, **mail())
    return [*Y.under(k.cloth), crook, guard]


def harness_glove(k: Look):
    def build():
        plates = [limb(f"Knuckle{i}", [(z, 0.560, 0.560), (z + 0.12, 0.572, 0.572)], (34, 146), 9, us=7, vs=2, tone=k.steel, rims="btlr", back=True, thick=0.035, relief=lambda c: 0.012 * rim_of(c, 0.022, "b")) for i, z in enumerate((-0.16, -0.04, 0.08))]
        return [*K._list(L.gloved(k.leather)()), *plates]
    return build


def harness_cuisse(k: Look):
    """A plate over the front of the thigh, strapped behind."""
    plate_ = limb("Thigh", [(-0.52, 0.590, 0.590), (-0.10, 0.592, 0.592), (0.28, 0.585, 0.585)], (-84, 84), 6, us=9, vs=3, tone=k.steel, rims="btlr", back=True, thick=0.04, **add(keel(0.022), k.trim("b", 31)))
    return [Y.hose(shade(k.cloth, 0.8)), plate_]


def harness_greave(k: Look):
    """Greaves closed round the calf, a knee cap riding over them."""
    knee = limb("Knee", [(0.12, 0.610, 0.618), (0.26, 0.625, 0.655), (0.40, 0.618, 0.640), (0.50, 0.600, 0.600)], (-78, 78), 4.6, us=9, vs=4, tone=k.steel, rims="btlr", back=True, thick=0.04, bulge=lambda th, z: 0.050 * np.exp(-(near(th, 0) / 30) ** 2 - ((z - 0.30) / 0.12) ** 2), low=lambda th: -0.08 * np.clip(1 - near(th, 0) / 40, 0, 1), **k.trim("b", 41))
    return [Y.hose(shade(k.cloth, 0.8), True), Y.drum(A.KNEE, shade(k.cloth, 0.8)), shin(k.steel, high=0.02, **add(k.trim("b", 42))), knee]


def nape_lames(k: Look, count=3):
    """The tail of the helm: lames that slide when she looks up."""
    return [limb(f"Nape{i}", [(-0.18 - 0.15 * i, 0.812 + 0.030 * i, 0.775 + 0.035 * i), (-0.02 - 0.15 * i, 0.790 + 0.020 * i, 0.745 + 0.022 * i)], (68, 292), 2.4, us=17, vs=2, tone=k.steel, at=SNUG, rims="blr", back=True, thick=0.04, low=lambda th: -0.05 * np.clip(1 - near(th, 180) / 60, 0, 1), **k.trim("b" if i == count - 1 else "", 50 + i)) for i in range(count)]


def skull(k: Look, work, deep=0.10, peak=0.0):
    """A forged skull close to the head, a ridge from brow to nape."""
    ridge = lambda c: 0.045 * np.exp(-(c.P[..., 0] / 0.045) ** 2) * smooth(0.02, 0.12, c.v)
    return limb("Skull", [(0.200, 0.790, 0.740), (0.30, 0.785, 0.735), (0.48, 0.755, 0.708), (0.66 + 0.25 * peak, 0.665, 0.630), (0.80 + 0.6 * peak, 0.500 - 0.4 * peak, 0.480 - 0.4 * peak), (0.885 + 0.9 * peak, 0.270 - 0.6 * peak, 0.265 - 0.6 * peak), (0.91 + peak, 0.004, 0.004)], FULL, 2.3, us=[-180, -168, -150, -130, -108, -86, -64, -42, -24, -10, 0, 10, 24, 42, 64, 86, 108, 130, 150, 168, 180], vs=[0, 0.12, 0.34, 0.56, 0.76, 0.90, 1], tone=k.steel, at=SNUG, rims="b", back=True, thick=0.05, low=Y.nape(deep), **add(dict(relief=ridge), work))


# ===================================================================================== The names, Thanatos
BLUED, VIOLET = Tone("#525974", "#A3ABCB", "#212433", rough=0.40, metal=0.92, streak=0.02, mottle=0.10, shine=0.16), C.VIOLET
ETCH, BRIGHT = V.flat("#1D1E2A", 0.3), V.flat("#C4C9DC", 0.7)


def plain(sides="b", seed=1):
    """A turned rim, filed bright, and nothing else."""
    edges = "".join(k for k in "bt" if k in sides) + ("lr" if "s" in sides else "")
    return dict(relief=lambda c: (0.018 * rim_of(c, 0.030, edges) if edges else 0) + 0.005 * (noise(c.x, c.y, 3, 7) - 0.5), layers=lambda c, h: [(0.55 * rim_of(c, 0.026, edges), BRIGHT)] if edges else [])


def etched(sides="b", seed=1, high=0.165):
    """A blackened band along the named edges with the names of the dead left bright in it, one row, between two fine lines. No b or t: only a turned rim."""
    def bands(c):
        on, ink, line = np.zeros_like(c.x), np.zeros_like(c.x), np.zeros_like(c.x)
        for k, d in (("b", c.eb), ("t", c.et)):
            if k in sides:
                y = d - 0.052
                band = smooth(-0.004, 0.004, y) * smooth(high + 0.004, high - 0.004, y)
                cell = np.floor(c.x / 0.135 + 0.5)
                py = (0.5 * high - y) if k == "b" else (y - 0.5 * high)
                cut = C.wedges((c.x / 0.135 + 0.5 - cell - 0.5) * 0.128, py * 0.86, np.floor(C._hash(1.0, cell, seed) * len(C.SIGNS)))
                gap = ((cell + 97) % 5) == 0
                on = np.maximum(on, band)
                ink = np.maximum(ink, smooth(0.004, -0.004, cut) * band * ~gap * (c.es > 0.06))
                line = np.maximum(line, smooth(0.008, 0.003, np.minimum(np.abs(y), np.abs(y - high))))
        return on, ink, line
    edges = "".join(k for k in "bt" if k in sides) + ("lr" if "s" in sides else "")
    return dict(relief=lambda c: 0.016 * rim_of(c, 0.030, edges or "b") - 0.006 * bands(c)[0] + 0.008 * bands(c)[1] + 0.005 * (noise(c.x, c.y, 3, 7) - 0.5), layers=lambda c, h: [(0.85 * bands(c)[0], ETCH), (bands(c)[1], BRIGHT), (0.9 * bands(c)[2], BRIGHT), (0.5 * rim_of(c, 0.026, edges or "b"), BRIGHT)])


NAMES = Look(BLUED, VIOLET, shade(LEATHER, 0.75), plain, etched)


def tags(at, count=3, seed=1):
    """Name plates of the dead she knew, on short chains from her belt."""
    out = []
    a = np.array(at, float)
    for i in range(count):
        x, long = (i - (count - 1) / 2) * 0.125, 0.16 + 0.07 * (i % 2)
        top = a + (x, 0, 0)
        out.append(roll(f"Chain{i}", [tuple(top), tuple(top + (0, -0.012, -long / 2)), tuple(top + (0, -0.02, -long))], lambda u: 0.010 + 0.010 * np.abs(np.sin(u * math.pi * 4)), BUCKLE, us=7, sides=4))
        q = tuple(top + (0, -0.030, -long - 0.080))
        out.append(K.panel(f"Tag{i}", q, [(-0.085, 0.030, 0.0), (-0.055, 0.050, 0.0), (0.060, 0.050, 0.0), (0.085, 0.022, 0.0)], BUCKLE, us=3, bow=0.0, vs=4, rims="btlr", back=True, thick=0.022, relief=lambda c, q=q: -0.008 * smooth(0.006, 0.002, np.abs(((c.P[..., 2] - q[2]) / 0.045) % 1 - 0.5) * 0.045) * (np.abs(c.P[..., 0] - q[0]) < 0.034), layers=lambda c, h, q=q: [(0.8 * smooth(0.008, 0.003, np.abs(((c.P[..., 2] - q[2]) / 0.045) % 1 - 0.5) * 0.045) * (np.abs(c.P[..., 0] - q[0]) < 0.034), ETCH)]))
    return out


def names_helm():
    """A slim open bascinet over a violet hood, mail at the throat. The crest: its brow plate, drawn up to a point and etched with the oldest names."""
    pleat = lambda c: 0.014 * np.abs(np.sin(c.u * math.pi * 14)) * smooth(0.06, 0.34, c.eb) + 0.008 * (noise(c.x, c.y, 2.2, 5) - 0.5)
    hood = limb("Hood", [(-0.80, 0.860, 0.850), (-0.56, 0.780, 0.760), (-0.40, 0.735, 0.695), (-0.10, 0.735, 0.690), (0.26, 0.755, 0.705)], (56, 304), 2.4, us=21, vs=6, tone=VIOLET, at=SNUG, rims="blr", back=True, thick=0.045, relief=pleat)
    throat = limb("Throat", [(-0.74, 0.730, 0.730), (-0.57, 0.690, 0.690), (-0.45, 0.665, 0.665)], (-70, 70), 2.2, us=13, vs=3, tone=MAIL, rims="btlr", back=True, thick=0.03, high=lambda th: 0.16 * smooth(30, 62, near(th, 0)), **mail())
    parts = [hood, throat, skull(NAMES, plain("b", 1), 0.16, 0.20)]
    point = lambda th: 0.34 * np.clip(1 - near(th, 0) / 46, 0, 1) ** 1.25
    parts.append(limb("BrowPlate", [(0.180, 0.815, 0.765), (0.300, 0.815, 0.765), (0.420, 0.785, 0.735)], (-104, 104), 2.3, us=[-104, -84, -64, -46, -30, -15, 0, 15, 30, 46, 64, 84, 104], vs=3, tone=BLUED, at=SNUG, rims="btlr", back=True, thick=0.045, high=point, **add(etched("b", 8), plain("ts", 8), dict(relief=lambda c: 0.030 * np.exp(-(c.P[..., 0] / 0.05) ** 2)))))
    return parts


def names_torso():
    return harness_torso(NAMES, tags(body(-0.44, -0.60, 0.190)))


# ===================================================================================== The furnace, Agni
SCALE, HIDE, WOOL = Tone("#413E42", "#96929A", "#1B191C", rough=0.52, metal=0.85, streak=0.0, mottle=0.12, shine=0.18), Tone("#6E2A1E", "#A6543F", "#371009", rough=0.76, metal=0.0, streak=0.0, mottle=0.16, shine=0.07, edge=0.5), Tone("#7C2F24", "#B45A48", "#3C130D", rough=0.90, metal=0.0, streak=0.0, mottle=0.08, edge=0.2)
STRAW, PLUM, BLUE = V.flat("#8A6A40", 0.85), V.flat("#5C3F57", 0.85), V.flat("#435A7C", 0.85)


def tempered(sides="b", seed=1):
    """Iron as it comes from the fire: black scale on the plate, and where the edge was drawn thin and hot the colours of tempering, straw, plum, blue."""
    edges = "".join(k for k in "bt" if k in sides) + ("lr" if "s" in sides else "")

    def off(c):
        d = np.min([q for k, q in (("b", c.eb), ("t", c.et), ("s", c.es)) if k in sides] or [np.full_like(c.x, 9.0)], axis=0)
        return d + 0.085 * (noise(c.x, c.y, 2.2, seed + 60) - 0.5)
    return dict(relief=lambda c: 0.018 * rim_of(c, 0.032, edges or "b") + 0.006 * (noise(c.x, c.y, 2.2, seed) - 0.5),
                layers=lambda c, h: [(0.75 * smooth(0.230, 0.110, off(c)), STRAW), (0.85 * smooth(0.150, 0.075, off(c)), PLUM), (0.90 * smooth(0.095, 0.040, off(c)), BLUE)])


def scaled(sides="b", seed=1):
    """The same iron with a plain filed edge."""
    made, edge = tempered("", seed), plain(sides, seed)
    return dict(relief=lambda c: made["relief"](c) - 0.018 * rim_of(c, 0.032, "b") + edge["relief"](c), layers=edge["layers"])


FIRE = Look(SCALE, WOOL, shade(HIDE, 0.55), scaled, tempered)


def furnace_helm():
    """A smith's own sallet: a black skull with a sliding tail, cheek plates on a hinge, a red padded hood inside. The crest: a comb of folded red hide, like a bellows."""
    hood = limb("Hood", [(-0.62, 0.770, 0.760), (-0.40, 0.735, 0.700), (-0.10, 0.735, 0.690), (0.26, 0.755, 0.705)], (58, 302), 2.4, us=21, vs=5, tone=WOOL, at=SNUG, rims="blr", back=True, thick=0.045, relief=quilt)
    parts = [hood, skull(FIRE, tempered("b", 1), 0.16), *nape_lames(FIRE)]
    for s in (-1, 1):
        parts.append(limb(f"Cheek{s}", [(-0.46, 0.765, 0.735), (-0.20, 0.800, 0.755), (0.20, 0.812, 0.765)], (s * 76 - 21, s * 76 + 21), 2.4, us=7, vs=5, tone=SCALE, at=SNUG, rims="btlr", back=True, thick=0.04, sides=lambda v: 9 * (1 - v) ** 1.5, **tempered("bs", 5 + s)))
        parts.append(disc(f"Hinge{s}", W.skin(np.array(s * 78.0), np.array(0.17), 0.10), (s, -0.1, 0), 0.055, [(1, -0.02), (0.82, 0.022), (0, 0.036)], BUCKLE, 9))
    fy = K.PchipInterpolator(np.linspace(0, 1, 7), [SNUG[1] + d for d in (-0.700, -0.600, -0.330, 0.03, 0.36, 0.610, 0.735)])
    fz = K.PchipInterpolator(np.linspace(0, 1, 7), [0.360, 0.620, 0.845, 0.905, 0.820, 0.600, 0.250])

    def comb(u, v):  # a fold of hide standing on the ridge: v runs up one side and down the other
        d = np.stack([fy.derivative()(v), fz.derivative()(v)], -1)
        d /= np.linalg.norm(d, axis=-1, keepdims=True)
        a = math.pi * u
        tall = 0.185 * np.sin(math.pi * np.clip(v, 0.0, 1.0)) ** 0.45 + 0.01
        up = np.sin(a) ** 0.7 * tall
        return np.stack([0.075 * np.cos(a) * (0.35 + 0.65 * np.minimum(tall / 0.15, 1)), fy(v) - d[..., 1] * up, fz(v) + d[..., 0] * up], -1)
    pleat = lambda c: np.abs(np.sin(c.v * math.pi * 13)) ** 0.7
    parts.append(K.surface("Comb", lambda u, v: comb(1 - u, v), 7, 27, WOOL, thick=0.0, rims="", relief=lambda c: 0.040 * pleat(c), layers=lambda c, h: [(0.70 * smooth(0.35, 0.08, pleat(c)), V.flat("#2A0C07"))]))
    return parts


def furnace_torso():
    return harness_torso(FIRE)


def make(k, helm, torso):
    return dict(Helm=helm, Torso=torso, Pauldron=lambda: harness_pauldron(k), Bracer=lambda: harness_bracer(k), Glove=harness_glove(k), Cuisse=lambda: harness_cuisse(k), Greave=lambda: harness_greave(k), Boot=shoes(shade(k.leather, 0.7)))


# =====================================================================================
BUILDERS = {"NamesOrderLady": make(NAMES, names_helm, names_torso), "FurnaceOrderLady": make(FIRE, furnace_helm, furnace_torso)}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"NamesOrderLady": [("NamesOrderSkirt", "#FFFFFF")], "FurnaceOrderLady": [("FurnaceOrderSkirt", "#FFFFFF")]}
HAIR = {"NamesOrderLady": "none", "FurnaceOrderLady": "none"}
EARS_HIDDEN = ("NamesOrderLady", "FurnaceOrderLady")
EARS_ONLY = ()
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
