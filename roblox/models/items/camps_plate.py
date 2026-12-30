"""The harness every paladin of Lumengard's war camp wears: forged plate over mail over a padded coat. The camp shows only in how its own smith finished it.

Purpose: one build for all seven camps, so a paladin of Lumengard is known before the faith is (owner, Dec 30: "too bricky, make it make sense").
Dependencies: plate.py, armour_smith.py, armour_regalia.py, armour_road.py (mail), camps_kit.py (wedge writing, the stone).
Public API: Camp, torso, pauldron, bracer, glove, cuisse, greave, boot, skull_and_visor; BLUED, SCALED, MAIL, SILVER_LINE, rolled, names_band, temper, hammered, name_plate, chain, slot.
How each piece is held: breast and back buckle at the sides; the plackart is riveted to the breast; fauld and shoulder lames slide on rivets over leather; tassets
hang on two straps; couter and poleyn are strapped round the joint, mail closes what the plates leave open; helm = skull with a visor on two side pivots.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field, replace
from typing import Callable

import numpy as np

import armour_regalia as G
import armour_road as R
import armour_shapes as S
import armour_smith as A
import camps_kit as C
import plate as K
from armour_cuts import shade
from armour_smith import FULL, border, near
from plate import Tone, blows, disc, groove, limb, noise, panel, ribbon, ridge, roll, smooth

BLUED = Tone("#464A60", "#A4ACC8", "#15161F", rough=0.36, metal=0.90, streak=0.0, mottle=0.10, shine=0.16)  # blued in the fire, then waxed
BLUED_DEEP = Tone("#33354A", "#8088A8", "#0F1018", rough=0.42, metal=0.90, streak=0.0, mottle=0.12, shine=0.14)
SCALED = Tone("#4A4440", "#A39A90", "#181412", rough=0.58, metal=0.80, streak=0.0, mottle=0.26, shine=0.12)  # left as it came from the forge, fire scale and all
SCALED_DEEP = Tone("#35302D", "#80766C", "#110E0C", rough=0.64, metal=0.80, streak=0.0, mottle=0.28, shine=0.10)
MAIL = Tone("#6A6E76", "#B4B9C2", "#1E2025", rough=0.48, metal=0.85, streak=0.0, mottle=0.12, shine=0.14)
SILVER_LINE = Tone("#B9BCCB", "#DADDE8", "#80839A", rough=0.42, metal=0.80, streak=0.0, mottle=0.06, edge=0)  # silver hammered into a cut line
STRAW, PURPLE, BLUE_HEAT = (Tone(a, b, d, rough=0.40, metal=0.85, streak=0.0, mottle=0.16, edge=0.5) for a, b, d in (("#A07C3E", "#D0AC68", "#5A421C"), ("#6E3E54", "#9A647C", "#381C2A"), ("#3C5474", "#6E8AAE", "#1A2638")))


def rolled(sides="btlr", wide=0.044):
    """relief: an edge turned over a wire, and one line beside it, as every loose plate needs so it neither cuts nor splits."""
    return lambda c: border(c, wide, 0.026, 0.017, sides)[0]


def hammered(seed=3, depth=0.010):
    """relief: planished by hand, the last blows still to be felt."""
    return lambda c: depth * (noise(c.x, c.y, 5.5, seed) - 0.5) + 0.6 * depth * (noise(c.x, c.y, 11.0, seed + 1) - 0.5)


def names_band(high=0.150, margin=0.075, seed=1, level=None, rows=1, empty=0, where=None):
    """(relief, layers): rows of names engraved along the foot of a plate and filled with silver. level = height of the lowest row, for a plate with a pointed foot."""
    def cut(c):
        d = C._written(c, high, empty, seed, margin if level is None else 0.0, 0.04, level, rows)[0]
        return d if where is None else np.where(where(c), d, 9.0)
    return lambda c: -0.007 * smooth(0.004, -0.004, cut(c)), lambda c, h: [(0.95 * smooth(0.007, -0.002, cut(c)), SILVER_LINE)]


def temper(sides="btlr", reach=1.0, seed=2):
    """layers: the colours steel takes when an edge has been in the fire longest: straw, then purple, then blue, then the bare plate."""
    def layers(c, h):
        d = np.full_like(c.x, 9.0)
        for k, v in (("b", c.eb), ("t", c.et), ("l", c.es)):
            if k in sides:
                d = np.minimum(d, v)
        d = d / reach + 0.050 * (noise(c.x, c.y, 2.6, seed) - 0.5) + 0.016 * (noise(c.x, c.y, 9.0, seed + 1) - 0.5)
        return [(0.75 * smooth(0.215, 0.140, d), BLUE_HEAT), (0.80 * smooth(0.135, 0.090, d), PURPLE), (0.80 * smooth(0.080, 0.045, d), STRAW)]
    return layers


@dataclass(frozen=True)
class Camp:
    """One camp's way with the shared harness."""
    plate: Tone
    deep: Tone
    cloth: Tone
    leather: Tone
    rim: Tone
    dress: Callable  # dress(where, sides) -> (relief, layers) for one plate
    crest: Callable = lambda th: 0.30 * np.clip(1 - near(th, 0) / 46, 0, 1) ** 1.4  # the upper edge of the plackart
    comb: float = 0.05  # how sharply the shoulder is keeled
    lames: int = 3
    extra: dict = field(default_factory=dict)

    def on(self, where, sides="btlr"):
        relief, layers = self.dress(where, sides)
        return dict(relief=relief, layers=layers)

    @property
    def look(self):
        return G.look(self.plate, self.deep, self.rim, self.cloth, self.leather, "lancet", rolled(), 4)


def mail(name, rows, span=FULL, n=6, us=None, w=0.105, **kw):
    return limb(name, rows, span, n, us=us or A.BOX, vs=len(rows), tone=MAIL, rims="b", back=True, thick=0.03, relief=lambda c: R.linked(c, w), layers=lambda c, h: [(0.85 * smooth(0.35, 0.05, c.link), A.BLACK)], **kw)


def buckle(name, at, out, r=0.055, tone=MAIL):
    return disc(name, at, out, r, [(1, -0.01), (0.9, 0.022), (0.62, 0.022), (0.55, 0.004), (0, 0.004)], tone, 8)


def torso(m: Camp):
    parts = G.robe(m.look)
    parts.append(mail("MailSkirt", [(-1.42, 1.012, 0.535), (-1.0, 1.012, 0.535), (-0.56, 1.0, 0.53)], n=16, us=G.TORSO_US))
    parts.append(G.shell(m.deep, **m.on("back", "bt")))
    keel = lambda deep: (lambda th, z: deep * np.clip(1 - near(th, 0) / 40, 0, 1) * smooth(-0.70, 0.0, z) * (1 - 0.8 * smooth(0.45, 0.75, z)))
    parts.append(limb("Breast", [(-0.50, 0.985, 0.60), (-0.2, 1.0, 0.695), (0.12, 1.0, 0.760), (0.38, 0.99, 0.740), (0.60, 0.97, 0.655), (0.75, 0.94, 0.580)], (-62, 62), 3.8, us=[-62, -50, -36, -20, -7, 0, 7, 20, 36, 50, 62], vs=6, tone=m.plate, rims="tlr", thick=0.06, weight=1.5,
                      sides=K.PchipInterpolator([0, 0.45, 0.7, 0.88, 1], [0, 0, 5, 13, 22]), high=lambda th: -0.08 * (1 - smooth(0, 34, near(th, 0))), bulge=keel(0.075), **m.on("breast", "tl")))
    parts.append(limb("Plackart", [(-0.62, 0.995, 0.630), (-0.36, 1.0, 0.725), (-0.10, 1.005, 0.815)], (-62, 62), 3.8, us=[-62, -50, -38, -29, -20, -12, -5, 0, 5, 12, 20, 29, 38, 50, 62], vs=4, tone=m.deep, rims="btlr", thick=0.05, high=m.crest, bulge=keel(0.085), **m.on("plackart", "t")))
    parts.append(limb("BackPlackart", [(-0.62, 1.0, 0.600), (-0.36, 1.01, 0.620), (-0.12, 1.015, 0.635)], (112, 248), 5, us=[112, 126, 140, 154, 167, 180, 193, 206, 220, 234, 248], vs=3, tone=m.deep, rims="btlr", thick=0.04, high=lambda th: 0.7 * m.crest(np.asarray(th) - 180), **m.on("plackart", "t")))
    for s in (-1, 1):  # what holds breast to back: two side straps each
        for i, z in enumerate((-0.34, 0.02)):
            parts.append(limb(f"SideStrap{s}{i}", [(z, 1.045, 0.80), (z + 0.09, 1.045, 0.80)], (58, 118) if s > 0 else (-118, -58), 7, us=5, vs=2, tone=m.leather, rims="", back=True, thick=0.03))
    for i, (z0, z1, a) in enumerate(((0.60, 0.80, 0.90), (0.74, 0.98, 0.735))):  # the gorget turns inside itself
        parts.append(limb(f"Gorget{i}", [(z0, a, a * 0.76), (z1, a - 0.11 if i == 0 else a - 0.02, (a - 0.11) * 0.84 if i == 0 else 0.62)], FULL, 3.4, us=17, vs=3, tone=m.plate if i else m.deep, rims="bt", back=True, thick=0.05, low=lambda th: -0.12 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=rolled("bt", 0.036)))
    parts.append(limb("Belt", [(-0.685, 1.0, 0.675), (-0.61, 1.0, 0.705), (-0.535, 1.0, 0.69)], FULL, 5, us=13, vs=3, tone=m.leather, rims="", bulge=lambda th, z: -0.10 * A.window(th, 180, 40, 20), relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.045, 0.008, 0.006)))
    parts.append(disc("Buckle", (0, -0.725, -0.61), (0, -1, 0), 0.115, [(1, -0.03), (0.95, 0.035), (0.66, 0.035), (0.58, 0.0), (0, 0.0)], m.rim, 4))
    for i in range(3):
        z, b = -0.64 - 0.150 * i, (0.61, 0.69, 0.735)[i]
        parts.append(limb(f"Fauld{i}", [(z - 0.205, 1.0 + 0.012 * i, b + 0.075), (z - 0.06, 1.0, b + 0.035), (z, 0.985, b)], FULL, 5, us=[-180, -150, -120, -90, -60, -34, -14, 0, 14, 34, 60, 90, 120, 150, 180], vs=3, tone=(m.plate, m.deep)[i % 2], rims="b", thick=0.04, bulge=lambda th, z: -(0.03 + 0.10 * smooth(-0.62, -1.1, z)) * A.window(th, 180, 45, 20), low=lambda th: -0.075 * np.clip(1 - near(th, 0) / 34, 0, 1), **m.on("fauld", "b")))
    for s in (-1, 1):
        parts.append(panel(f"Tasset{s}", (s * 0.54, -0.850, 0), [(-1.68, 0.10, -0.080), (-1.52, 0.25, -0.075), (-1.26, 0.33, -0.050), (-1.02, 0.315, 0.0)], m.plate, us=5, vs=5, bow=0.05, keel=0.06, high=lambda t: -0.03 * np.abs(t), back=True, thick=0.045, **m.on("tasset")))
        for k in (-1, 1):
            parts.append(ribbon(f"Hanger{s}{k}", [(s * 0.54 + k * 0.16, -0.925, -1.13), (s * 0.54 + k * 0.16, -0.880, -0.94), (s * 0.54 + k * 0.16, -0.790, -0.76)], 0.075, m.leather, across=(1, 0, 0), us=3, vs=2, thick=0.025, flip=True))
    y = -0.845
    parts += [disc("Seat", (0, y + 0.03, 0.43), (0, -1, 0.25), 0.125, [(1, -0.05), (1, 0.03), (0.80, 0.045), (0.70, 0.02), (0, 0.02)], m.rim, 14)] + C.wall_stone((0, y, 0.44), (0, -1, 0.25), r=0.090, seat=m.rim)
    return parts


def pauldron(m: Camp):
    """A cap forged in one piece with a keel along the shoulder, and lames that close down the arm like a lobster's tail."""
    parts = [G.arm(m.cloth), mail("MailSleeve", [(-0.60, 0.605, 0.605), (-0.40, 0.612, 0.612), (-0.05, 0.605, 0.605)])]
    wide = (0.665, 0.700, 0.730, 0.750)
    for i in range(m.lames):
        r, z = wide[4 - m.lames + i], 0.06 - 0.165 * (m.lames - 1 - i)
        parts.append(limb(f"Lame{i}", [(z - 0.06, r, r), (z + 0.08, r - 0.008, r - 0.008), (z + 0.20, r - 0.05, r - 0.05)], (-26, 206), 4.4, us=[-26, 0, 25, 45, 65, 90, 115, 135, 155, 180, 206], vs=3, tone=(m.deep, m.plate)[i % 2], rims="blr", back=True, thick=0.045, low=lambda th: -0.060 * np.clip(1 - near(th, 90) / 34, 0, 1), **m.on("lame", "b")))
    comb = lambda th, z: m.comb * np.clip(1 - near(th, 90) / 24, 0, 1) * smooth(0.86, 0.55, z)
    parts.append(limb("Cap", [(0.10, 0.775, 0.765), (0.30, 0.785, 0.775), (0.50, 0.745, 0.735), (0.69, 0.60, 0.59), (0.83, 0.32, 0.31), (0.880, 0.004, 0.004)], FULL, 3.0, us=[-180, -158, -136, -112, -90, -68, -44, -22, 0, 22, 45, 66, 79, 90, 101, 114, 135, 158, 180], vs=7, tone=m.plate, rims="b", back=True, thick=0.05, weight=1.5, bulge=comb,
                      low=lambda th: 0.36 * A.window(th, -90, 38, 24) - 0.10 * np.clip(1 - near(th, 90) / 40, 0, 1), **m.on("cap", "b")))
    for t in (28, 152):  # the strap that pulls it to the arm
        parts.append(limb(f"ArmStrap{t}", [(-0.36, 0.640, 0.640), (-0.27, 0.640, 0.640)], (t - 22, t + 22), 5.5, us=5, vs=2, tone=m.leather, rims="", back=True, thick=0.03))
    return parts


def bracer(m: Camp):
    """Vambrace of two halves, hinged outside and buckled inside; the couter guards the elbow with a wing, mail inside the bend."""
    parts = G.low_sleeve(m.cloth) + [mail("MailElbow", [(0.10, 0.575, 0.575), (0.30, 0.580, 0.580), (0.47, 0.565, 0.565)])]
    parts.append(G.vambrace(m.plate, rows=((-0.46, 0.585, 0.585), (-0.10, 0.605, 0.605), (0.16, 0.640, 0.640)), high=lambda th: 0.07 * A.window(th, 90, 10, 50), **m.on("vambrace", "bt")))
    parts.append(limb("Couter", [(0.10, 0.650, 0.650), (0.29, 0.700, 0.700), (0.47, 0.640, 0.640)], (28, 212), 4.2, us=[28, 46, 66, 90, 112, 135, 158, 180, 212], vs=5, tone=m.deep, rims="btlr", back=True, thick=0.045, relief=lambda c: rolled("bt", 0.036)(c) + ridge(c.y - c.height / 2, 0.034, 0.018)))
    wing = lambda a: 0.80 + 0.20 * np.abs(np.cos(np.radians(a * 2.5))) ** 0.7
    parts.append(disc("Wing", (0.690, -0.06, 0.27), (1, -0.15, 0), 0.235, [(1, 0.0), (0.82, 0.050), (0.42, 0.055), (0.36, 0.085), (0, 0.100)], m.plate, 14, edge=wing, rims="b", thick=0.035, relief=lambda c: A.flutes(c.u, 0.2, 0.016) * smooth(0.02, 0.06, c.eb)))
    return parts


def glove(m: Camp):
    return G.gauntlet(m.look)


def cuisse(m: Camp):
    """Mail breeches; one plate over the front and outside of the thigh, on two straps."""
    parts = [mail("MailLeg", [(-0.60, 0.540, 0.540), (0.0, 0.550, 0.550), (0.60, 0.530, 0.530)])]
    parts.append(limb("Cuisse", [(-0.44, 0.580, 0.590), (-0.08, 0.600, 0.625), (0.28, 0.595, 0.615)], (-70, 112), 5, us=[-70, -45, -28, 0, 28, 45, 66, 90, 112], vs=4, tone=m.deep, rims="btlr", back=True, thick=0.04, bulge=lambda th, z: 0.035 * np.clip(1 - near(th, 8) / 26, 0, 1), high=lambda th: -0.10 * smooth(0, 60, near(th, 100)) * 0 + 0.08 * A.window(th, 90, 10, 40), **m.on("cuisse", "bt")))
    return parts


def greave(m: Camp):
    """Front and back shell, hinged; the poleyn over the knee is keeled so a blow slides off it, its wing guards the tendons."""
    parts = G.greave(m.plate, joint=m.cloth, rows=((-0.60, 0.575, 0.585), (-0.35, 0.570, 0.590), (-0.02, 0.600, 0.640), (0.36, 0.580, 0.600)), **m.on("greave", "bt"))
    parts.append(G.knee_guard(m.deep, "spire", foot=0.14, top=0.86, half=40, edge=lambda c: border(c, 0.034, 0.022, 0.014)[0]))
    parts.append(disc("KneeWing", (0.640, -0.10, 0.44), (1, -0.15, 0), 0.215, [(1, 0.0), (0.82, 0.045), (0.42, 0.050), (0.36, 0.080), (0, 0.095)], m.plate, 14, edge=lambda a: 0.80 + 0.20 * np.abs(np.cos(np.radians(a * 2.5))) ** 0.7, rims="b", thick=0.035, relief=lambda c: A.flutes(c.u, 0.2, 0.015) * smooth(0.02, 0.06, c.eb)))
    return parts


def boot(m: Camp):
    return G.shoe(m.leather, plates=m.plate)


def slot(d, lip=0.014):
    """relief: a sight cut through a plate, its edge turned outward so a point slides past."""
    return ridge(d - 0.022, 0.020, lip) - 0.045 * smooth(0.006, -0.006, d)


def skull_and_visor(rows, split_at, tone, visor_tone, half, n, prow, skull, visor, extra=(), us=19):
    """A helm in two pieces: the skull with its neck, and a visor on side pivots, drawn forward by prow(theta, z). skull, visor = (relief, layers)."""
    at = lambda z: tuple(float(np.interp(z, [r[0] for r in rows], [r[k] for r in rows])) for k in (1, 2))
    lower = [r for r in rows if r[0] < split_at - 0.02] + [(split_at, *at(split_at))]
    upper = [(split_at - 0.02, *at(split_at - 0.02))] + [r for r in rows if r[0] > split_at]
    back = limb("Back", lower, (half - 6, 366 - half), n, us=13, vs=len(lower) + 1, tone=tone, rims="b", back=True, thick=0.05, relief=skull[0], layers=skull[1])
    crown = limb("Crown", upper, FULL, n, us=us, vs=len(upper) + 1, tone=tone, rims="b", thick=0.04, relief=skull[0], layers=skull[1])
    grown = [(z, a + 0.030, b + 0.030) for z, a, b in lower]
    face = limb("Mask", grown, (-half, half), n, us=[-half, -half * 0.75, -half * 0.5, -half * 0.28, -8, 0, 8, half * 0.28, half * 0.5, half * 0.75, half], vs=len(lower) + 2, tone=visor_tone, rims="btlr", thick=0.055, weight=1.8, bulge=prow, relief=visor[0], layers=visor[1])
    pivots = []
    for s in (-1, 1):
        t, z = math.radians(half - 4), split_at - 0.10
        a, b = at(z)
        k = (abs(math.sin(t) / (a + 0.03)) ** n + abs(math.cos(t) / (b + 0.03)) ** n) ** (-1 / n)
        pivots.append(disc(f"Pivot{s}", (s * k * math.sin(t), -k * math.cos(t), z), (s * math.sin(t), -math.cos(t), 0), 0.085, [(1, -0.02), (0.92, 0.030), (0.55, 0.040), (0, 0.052)], MAIL, 10))
    return [back, crown] + pivots + A.visor(face, *extra)


def chain(name, path, r=0.017, us=9):
    links = lambda c: np.abs(np.sin(math.pi * c.y / 0.050))
    return roll(name, path, r, MAIL, us=us, sides=4, relief=lambda c: 0.010 * links(c), layers=lambda c, h: [(0.7 * smooth(0.45, 0.10, links(c)), A.BLACK)])


def name_plate(name, at, wide=0.075, high=0.21, seed=1, tone=SILVER_LINE, out=0.0):
    """A small tag of silvered steel with one name on it, hung by a ring: at = its hole."""
    x, y, z = at
    sign = lambda c: C._written(c, 0.105, 0, seed, 0.035, 0.03, None, 1)[0]
    tag = replace(tone, edge=0.6)
    return panel(name, (x, y, z), [(-high, wide * 0.55, out), (-high * 0.80, wide, out), (0.02, wide, 0.0)], tag, us=3, vs=3, bow=0.0, back=True, thick=0.022, relief=lambda c: -0.006 * smooth(0.004, -0.004, sign(c)), layers=lambda c, h: [(0.9 * smooth(0.006, -0.002, sign(c)), A.BLACK)])
