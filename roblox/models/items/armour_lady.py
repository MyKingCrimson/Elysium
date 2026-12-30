"""The second cut of Steel, on the standard-size female body: a tourney lady with a fluted breast, high girdle and embroidered gown (owner, Dec 22).

Purpose: close sleeves and thin vambraces, a drawn-in waist, hair and face free; same metal and cover of the body as the first cut.
Dependencies: plate.py, armour_smith.py (tones, masks), armour_regalia.py (stone, rims), armour_cuts.py (smiths), armour_shapes.py (tables).
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as Q
import armour_regalia as G
import armour_shapes as S
import armour_smith as A
from armour_cuts import stone
from armour_regalia import rim_of
from armour_smith import FULL, border, near, window
from plate import disc, groove, limb, noise, ridge, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
STEEL = Q.SMITHS["Steel"]
SILVER, BREAST = A.ST_DEEP, A.ST  # the very steel of the first cut
SATIN = replace(STEEL.cloth, base="#31467C", light="#5B74B4", dark="#1B2747", rough=0.62)
rad = math.radians


def damask(c, scale=1.0):
    """Woven scrolls, a shade lighter than the satin they lie in."""
    x, y = c.x * 5.2 * scale, c.y * 4.0 * scale
    row = np.floor(y)
    a, b = (x + 0.5 * (row % 2)) % 1 - 0.5, y % 1 - 0.5
    leaf = np.abs(np.hypot(a * 1.25, b) - 0.27 - 0.07 * np.cos(4 * np.arctan2(b, a)))
    return np.maximum(smooth(0.055, 0.025, leaf), smooth(0.09, 0.05, np.hypot(a, b)))


def silk(c, h):
    return [(0.42 * damask(c), replace(SATIN, base="#8FA6D8", light="#B9CAEE", dark="#54699C"))]


# ===================================================================================== head
def helm():
    """A light open helmet, fluted from the brow, under a diadem with slim wings. The face is free and the hair falls out behind."""
    at = (0.0, 0.075)  # the head is round and the hair lies behind and beside it: snug on the brow, room for the hair at the back
    shell = [(0.24, 0.785, 0.690), (0.42, 0.765, 0.678), (0.57, 0.685, 0.620), (0.69, 0.515, 0.490), (0.765, 0.290, 0.295), (0.79, 0.004, 0.004)]
    front = lambda th: 0.30 * np.exp(-(near(th, 0) / 17) ** 2) + 0.07 * np.exp(-((near(th, 0) - 38) / 13) ** 2)
    band = limb("Diadem", [(z, a + 0.026, b + 0.004) for z, a, b in [(0.20, 0.785, 0.690)] + shell[:4]], (-71, 71), 2.15, us=[-71, -62, -51, -38, -24, -11, 0, 11, 24, 38, 51, 62, 71], vs=6, at=at, tone=SILVER, rims="btlr", back=True, thick=0.040, bulge=lambda th, z: 0.014 * smooth(28, 45, near(th, 0)),  # its ends lie under the wing bosses
                
                 high=lambda th: front(th) - 0.32, low=lambda th: -0.075 * np.exp(-(near(th, 0) / 15) ** 2), relief=lambda c: border(c, 0.026, 0.016, 0.012)[0] + 0.012 * np.abs(np.sin(c.x * 26)) * smooth(0.03, 0.06, c.e), layers=lambda c, h: [(rim_of(c, 0.026), A.GILT)])  # it leans back with the brow
    comb = lambda c: 0.055 * np.exp(-(c.P[..., 0] / 0.055) ** 2) * smooth(0.02, 0.10, c.eb)  # one keel over the crown, two pairs of flutes swept back beside it
    swept = lambda c: sum(0.020 * np.exp(-((np.abs(c.P[..., 0]) - x) / 0.030) ** 2) for x in (0.25, 0.47)) * smooth(0.04, 0.14, c.eb)
    skull = limb("Skull", shell, FULL, 2.15, us=17, vs=6, at=at, tone=BREAST, rims="b", back=True, thick=0.04, low=lambda th: -0.30 * np.clip(1 - near(th, 180) / 80, 0, 1),
                 relief=lambda c: comb(c) + swept(c) + border(c, 0.034, 0.020, 0.013, "b")[0], layers=lambda c, h: [(0.7 * smooth(0.012, 0.005, np.abs(np.abs(c.P[..., 0]) - 0.085)) * smooth(0.04, 0.10, c.eb), A.ST_DEEP), (rim_of(c, 0.034, "b"), A.GILT)])
    line = lambda u, vs: [tuple(np.ravel(skull.base(np.array([[u]]), np.array([[v]])))) for v in vs]
    keel = line(0.5, (0.2, 0.4, 0.6, 0.8)) + line(0.5, (1.0,)) + line(0.0, (0.8, 0.6, 0.4, 0.2, 0.0))  # on the helmet's own middle line, so it never stands off
    parts = [skull, band, roll("Keel", keel, lambda u: 0.020 + 0.026 * np.sin(np.pi * np.clip(u, 0, 1)) ** 0.8, A.GILT, us=15, sides=6, thick=0)]
    for s in (-1, 1):
        for i, (z0, tip, w) in enumerate(((0.33, (0.86, 0.76, 0.86), 0.25), (0.25, (0.93, 0.82, 0.55), 0.22), (0.18, (0.92, 0.74, 0.27), 0.18))):  # a wing of three feathers
            parts.append(shard(f"Wing{s}{i}", (s * 0.765, -0.20 + 0.03 * i, z0), (s * tip[0], tip[1], tip[2]), w, SILVER, (s, 0, 0.12), thick=0.045, belly=0.34, curl=0.03, us=3, vs=(0, 0.3, 0.65, 1), rims="lr", back=True,
                               relief=lambda c: 0.014 * np.abs(np.sin(c.v * 30 + np.abs(c.u - 0.5) * 9)) * smooth(0.02, 0.05, c.e) + ridge(np.abs(c.u - 0.5) * c.width, 0.012, 0.014), layers=lambda c, h: [(rim_of(c, 0.020), A.GILT)]))
        parts.append(disc(f"WingBoss{s}", (s * 0.800, -0.20, 0.265), (s, -0.15, 0), 0.085, [(1, -0.03), (0.85, 0.028), (0.5, 0.020), (0, 0.05)], A.GILT, 10))
        parts += [roll(f"Drop{s}", [(s * 0.815, -0.23, 0.17), (s * 0.835, -0.235, 0.06), (s * 0.835, -0.23, -0.06)], lambda u: 0.012 + 0.034 * np.exp(-((u - 0.82) / 0.14) ** 2) + 0.018 * np.exp(-((u - 0.35) / 0.08) ** 2), A.GILT, us=9, sides=5, thick=0)]
    gem = stone(STEEL, (0, -0.606, 0.335), (0, -1, 0.10), 0.070)
    return parts + gem + [disc("Pearl", (0, -0.608, 0.175), (0, -1, 0), 0.034, [(1, 0), (0.7, 0.03), (0, 0.042)], replace(A.GEM, base="#E6E4EC", light="#FFFFFF", dark="#9A98A8"), 7)]


# ===================================================================================== body
WAIST = -0.40  # studs above the middle of the chest part: the girdle sits high, the line below it runs long
# half width and depth by height, a finger outside the female torso (races thread's body_shape.RINGS)
BODICE = [(-1.16, 1.015, 0.525), (-0.98, 1.005, 0.518), (-0.80, 0.895, 0.470), (-0.46, 0.805, 0.420), (-0.10, 0.915, 0.480), (0.15, 1.005, 0.518), (0.64, 1.015, 0.515), (0.80, 0.965, 0.480), (0.845, 0.80, 0.41), (0.85, 0.45, 0.25)]


def girth(z, column, out=0.0):
    """Half width (1) or half depth (2) of the bodice at a height."""
    return float(np.interp(z, [row[0] for row in BODICE], [row[column] for row in BODICE])) + out


def cuirass(name, centre, out):
    """One side of the chest plate: broad under the collarbones, one smooth curve, ending in a point above the waist plates."""
    def relief(c):
        k = 1 if centre == 0 else -1
        fan = np.degrees(np.arctan2(c.P[..., 0] * k, c.P[..., 2] + 0.95))  # flutes rising from the belt like an opened fan
        c.gilt = A.crests(fan, 9, 0.7) * smooth(0.06, 0.12, c.e) * smooth(0.42, 0.10, c.P[..., 2]) * (np.abs(fan) > 7)
        c.vine = A.tendrils(c.et - 0.115, c.x, 0.024, 0.26, 0.010) * smooth(0.06, 0.10, c.es)
        return A.flutes(fan, 9, 0.018) * smooth(0.06, 0.13, c.e) * smooth(0.55, 0.20, c.P[..., 2]) + border(c, 0.036, 0.020, 0.014)[0] - 0.010 * c.vine
    return limb(name, [(-0.10, 0.990 + out, 0.572 + out), (0.08, 1.010 + out, 0.590 + out), (0.24, 1.025 + out, 0.600 + out), (0.46, 1.015 + out, 0.570 + out), (0.74, 0.985 + out, 0.515 + out)], (centre - 74, centre + 74), 5, us=13 if centre == 0 else 9, vs=7 if centre == 0 else 5, tone=BREAST, rims="btlr", thick=0.045,
                sides=lambda v: 14 * (1 - min(v / 0.35, 1)) ** 1.5 + 22 * max(0, (v - 0.70) / 0.30) ** 1.6, low=lambda th: 0.17 - 0.16 * np.clip(1 - near(th, centre) / 60, 0, 1), high=lambda th: (-0.17 if centre == 0 else -0.06) * np.clip(1 - near(th, centre) / 40, 0, 1),
                bulge=lambda th, z: (0.085 * np.exp(-((z - 0.20) / 0.24) ** 2) if centre == 0 else 0.0) * smooth(70, 25, near(th, centre)), relief=relief, layers=lambda c, h: [(c.gilt, A.GILT), (0.85 * c.vine, A.GILT), (rim_of(c, 0.036), A.GILT)])


def waist_plate(i):
    """One of five plates that go right round her, each sliding under the one above and narrower than it, down to the belt at the waist's narrowest point."""
    foot, out = 0.13 - 0.118 * i, 0.064 - 0.009 * i
    dip = lambda th: np.clip(1 - near(th, 0) / 78, 0, 1) ** 1.15 * (0.21 - 0.005 * i) + np.clip(1 - near(th, 180) / 78, 0, 1) ** 1.15 * 0.13  # long points before and behind, high over the hips
    return limb(f"Waist{i}", [(z, girth(z, 1, out + 0.010 * lip), girth(z, 2, out + 0.018 * lip)) for z, lip in ((foot - 0.055, 1), (foot + 0.03, 0.3), (foot + 0.15, -1))], FULL, 5, us=[-180, -150, -120, -100, -80, -58, -36, -16, 0, 16, 36, 58, 80, 100, 120, 150, 180], vs=3, tone=SILVER if i % 2 == 0 else BREAST, rims="b", thick=0.03,
                low=lambda th: -dip(th), high=lambda th: -dip(th), relief=lambda c: A.flutes(near(A.heading(c), 0), 12, 0.015) * smooth(0.03, 0.06, c.eb) + border(c, 0.022, 0.014, 0.010, "b")[0], layers=lambda c, h: [(rim_of(c, 0.022 if i % 2 == 0 else 0.010, "b"), A.GILT)])  # fine gold on every second plate, so five lines do not flicker from afar


def hip_plate(i):
    """The plates widen again below the belt, open in front, a shallow point over each hip."""
    top = WAIST - 0.13 - 0.13 * i
    rows = [(top - 0.21, girth(top - 0.21, 1, 0.105 + 0.012 * i), girth(top - 0.21, 2, 0.100 + 0.014 * i)), (top - 0.08, girth(top - 0.08, 1, 0.082 + 0.012 * i), girth(top - 0.08, 2, 0.078 + 0.012 * i)), (top, girth(top, 1, 0.045 + 0.02 * i), girth(top, 2, 0.045 + 0.02 * i))]
    open_at = 34 + 7 * i
    return limb(f"Hip{i}", rows, (open_at, 360 - open_at), 5, us=17, vs=3, tone=SILVER if i % 2 == 0 else BREAST, rims="bs", back=False, thick=0.035, low=lambda th: -0.07 * np.clip(1 - near(th, 90) / 40, 0, 1) - 0.07 * np.clip(1 - near(th, 270) / 40, 0, 1) - 0.07 * np.clip(1 - near(th, 180) / 40, 0, 1), sides=lambda v: 6 * (1 - v),
                relief=lambda c: A.flutes(near(A.heading(c), 0), 15, 0.014) * smooth(0.04, 0.09, c.eb) + border(c, 0.028, 0.018, 0.012, "blr")[0], layers=lambda c, h: [(rim_of(c, 0.028, "blr"), A.GILT)])


def petal(name, centre, half, foot, out, tone, flare=0.16, top=-0.56):
    """A long narrow tasset, pointed like a petal, lying out over the gown."""
    return limb(name, [(foot, 1.02 + out + flare, 0.545 + out + flare * 1.1), ((foot + top) / 2, girth((foot + top) / 2, 1, out + flare * 0.45), girth((foot + top) / 2, 2, out + flare * 0.5)), (top, girth(top, 1, out), girth(top, 2, out))], (centre - half, centre + half), 5, us=5, vs=4, tone=tone, rims="blr", back=True, thick=0.04,
                sides=lambda v: half * (0.96 * (1 - min(v / 0.52, 1)) ** 1.7 + 0.18 * v), relief=lambda c: 0.018 * np.abs(np.sin((c.u - 0.5) * math.pi * 3)) * smooth(0.02, 0.07, c.e) + border(c, 0.028, 0.017, 0.012, "blr")[0], layers=lambda c, h: [(rim_of(c, 0.028, "blr"), A.GILT)])


def torso():
    """Blue damask, a chest plate before and behind, waist plates narrowing to a jewelled girdle, hip plates and petals widening below it."""
    lace = lambda c: smooth(0.018, 0.009, np.abs(((c.P[..., 2] * 7 + np.abs(c.P[..., 1]) * 6) % 1) - 0.5) / 7) * (np.abs(c.P[..., 1]) < 0.17) * smooth(0.50, 0.40, c.P[..., 2]) * (c.P[..., 2] > WAIST)
    parts = [limb("Bodice", BODICE, FULL, 7, us=G.TORSO_US, vs=8, tone=SATIN, rims="", relief=lambda c: 0.012 * (noise(c.x, c.y, 1.5, 4) - 0.5) + 0.012 * lace(c), layers=lambda c, h: silk(c, h) + [(0.85 * smooth(0.50, 0.78, np.abs(c.P[..., 0])) * smooth(0.30, 0.0, c.P[..., 2]) * smooth(-0.95, -0.70, c.P[..., 2]), replace(SATIN, base="#141C38", light="#22305A", dark="#0A0E1E")), (0.9 * lace(c), SILVER)])]  # dark flanks draw the waist, the arms hide its outline
    parts += [cuirass("Breast", 0, 0.0), cuirass("Backplate", 180, -0.01)] + [waist_plate(i) for i in range(5)] + [hip_plate(i) for i in range(2)]
    # a collar plate round the back and sides of the neck, open before the throat: the whole jaw stays free (the head begins at 0.80)
    parts.append(limb("Collar", [(0.70, 0.94, 0.565), (0.80, 0.84, 0.62), (0.90, 0.745, 0.665), (0.99, 0.735, 0.68)], (66, 294), 2.8, us=13, vs=4, tone=BREAST, rims="tlr", back=True, thick=0.035, high=lambda th: -0.20 * np.clip((near(th, 180) - 60) / 54, 0, 1), relief=lambda c: 0.016 * np.abs(np.sin(c.u * math.pi * 12)) * smooth(0.02, 0.06, c.e), layers=lambda c, h: [(rim_of(c, 0.026, "tlr"), A.GILT)]))
    parts.append(limb("Neck", [(0.66, 0.74, 0.50), (0.755, 0.56, 0.47), (0.775, 0.50, 0.43)], FULL, 2.6, us=13, vs=3, tone=SATIN, rims="t", thick=0.03, layers=silk))
    for i, (sag, w) in enumerate(((0.10, 0.44), (0.22, 0.56))):  # two fine chains and a drop at the throat
        parts.append(roll(f"Chain{i}", [(-w, -0.60, 0.74), (-w * 0.55, -0.655, 0.72 - sag * 0.7), (0, -0.68, 0.70 - sag), (w * 0.55, -0.655, 0.72 - sag * 0.7), (w, -0.60, 0.74)], lambda u: 0.014 + 0.012 * np.abs(np.sin(u * math.pi * 17)), A.GILT, us=9, sides=4, thick=0))
    parts += [petal(f"Petal{t}", t, 18, -1.32, 0.040, SILVER, 0.16, -0.72) for t in (-80, -46, 46, 80)]  # none behind: the gown falls there
    girdle = limb("Girdle", [(WAIST - 0.18, 0.865, 0.482), (WAIST - 0.08, 0.850, 0.476), (WAIST + 0.02, 0.858, 0.480)], FULL, 5, us=G.TORSO_US, vs=4, tone=A.GILT, rims="tb", thick=0.045, low=lambda th: -0.22 * np.clip(1 - near(th, 0) / 34, 0, 1), high=lambda th: -0.10 * np.clip(1 - near(th, 0) / 34, 0, 1),
                  relief=lambda c: border(c, 0.024, 0.014, 0.010, "tb")[0] + 0.022 * smooth(0.055, 0.02, np.hypot((c.x % 0.17) - 0.085, c.y - c.height / 2)), layers=lambda c, h: [(smooth(0.050, 0.035, np.hypot((c.x % 0.34) - 0.17, c.y - c.height / 2)), replace(SATIN, rough=0.2, shine=0.9))])
    parts.append(girdle)
    parts += stone(STEEL, (0, -0.550, WAIST - 0.19), (0, -1, 0), 0.085)
    drop = [(0, -0.60, WAIST - 0.33), (0, -0.68, -1.05), (0, -0.76, -1.42)]
    return parts + [roll("GirdleChain", drop, lambda u: 0.018 + 0.022 * np.abs(np.sin(u * math.pi * 6)) ** 2, A.GILT, us=13, sides=5, thick=0), disc("GirdleDrop", (0, -0.785, -1.50), (0, -1, 0), 0.085, [(1, -0.02), (0.85, 0.03), (0.5, 0.02), (0, 0.045)], A.GILT, 8)]


# ===================================================================================== arms
def fluted(half, rims="btlr", height=0.018):
    """Flutes fanned from the outer middle line, a rolled rim on the named sides."""
    return dict(relief=lambda c: A.flutes(near(A.heading(c), 90), half, height) * smooth(0.05, 0.13, c.eb) * smooth(0.05, 0.13, c.et) + border(c, 0.036, 0.020, 0.013, rims)[0], layers=lambda c, h: [(rim_of(c, 0.036, rims), A.GILT)])


def pauldron():
    """One closed fluted cap over the shoulder, one pointed plate below it, the damask sleeve inside."""
    point = lambda deep: lambda th: -deep * np.clip(1 - near(th, 90) / 62, 0, 1)
    clear = lambda th: 0.30 * window(th, -90, 44, 24)  # the armpit stays open
    parts = [limb("Sleeve", [(-0.62, 0.478, 0.478), (0.0, 0.482, 0.482), (0.28, 0.482, 0.482)], FULL, 16, us=A.BOX, vs=4, tone=SATIN, rims="", layers=silk),
             limb("Lame", [(-0.17, 0.545, 0.542), (0.02, 0.538, 0.535), (0.16, 0.528, 0.524)], FULL, 9, us=A.BOX, vs=3, tone=SILVER, rims="b", back=True, thick=0.035, low=lambda th: point(0.15)(th) + 0.10 * window(th, -90, 44, 24), **fluted(18, "b")),
             limb("Cap", [(0.04, 0.566, 0.562), (0.22, 0.566, 0.562), (0.43, 0.558, 0.554), (0.575, 0.525, 0.522), (0.655, 0.370, 0.370), (0.705, 0.003, 0.003)], FULL, 9.0, us=[-180, -155, -135, -115, -90, -65, -45, -25, 0, 25, 45, 65, 90, 115, 135, 155, 180], vs=6, tone=BREAST, rims="b", back=True, thick=0.04, low=lambda th: point(0.12)(th) + clear(th), **fluted(15, "b", 0.022))]
    return parts + stone(STEEL, (0.576, 0, 0.33), (1, 0, 0.08), 0.060)


def bracer():
    """One closed fluted forearm plate, pointed over the hand and the elbow, and a small winged elbow."""
    point = lambda th: np.clip(1 - near(th, 90) / 62, 0, 1)
    parts = [limb("Under", [(0.10, 0.482, 0.482), (0.53, 0.482, 0.482)], FULL, 16, us=A.BOX, vs=2, tone=SATIN, rims="", layers=silk),
             limb("Vambrace", [(-0.42, 0.545, 0.545), (-0.10, 0.530, 0.530), (0.26, 0.555, 0.555)], FULL, 10, us=A.BOX, vs=5, tone=BREAST, rims="bt", back=True, thick=0.035, low=lambda th: -0.10 * point(th), high=lambda th: 0.12 * point(th), **fluted(18, "bt")),
             A.joint(SATIN, A.ELBOW, 0.44)]
    parts += [shard(f"Elbow{i}", (0.54, y0, 0.42), (0.64, y1, z1), 0.24, SILVER, (1, 0, 0), thick=0.04, belly=0.4, curl=0.02, us=5, vs=(0, 0.3, 0.6, 1), rims="btlr", back=True, layers=lambda c, h: [(rim_of(c, 0.020), A.GILT)]) for i, (y0, y1, z1) in enumerate(((0.10, -0.42, 0.60), (0.02, 0.50, 0.62)))]
    return parts + [disc("Cop", (0.570, 0.04, 0.41), (1, 0, 0), 0.115, [(1, -0.03), (0.86, 0.03), (0.5, 0.035), (0, 0.065)], SILVER, 10)]


def glove():
    kid = replace(STEEL.leather, base="#2A3454", light="#4C5C88", dark="#161C30")
    return [limb("Glove", [(-0.186, 0.003, 0.003), (-0.182, 0.512, 0.512), (-0.12, 0.512, 0.512), (0.10, 0.505, 0.505), (0.16, 0.50, 0.50)], FULL, 20, us=A.BOX, vs=5, tone=kid, rims=""), A.wrist(kid)]


# ===================================================================================== legs
def cuisse():
    """Blue hose under a fluted thigh plate that ends in a point above the knee."""
    ribs = lambda c: 0.018 * np.abs(np.sin((c.u - 0.5) * math.pi * 11)) * smooth(0.03, 0.09, c.e) + border(c, 0.030, 0.018, 0.012)[0]
    plate = limb("Thigh", [(-0.52, 0.500, 0.510), (-0.10, 0.512, 0.530), (0.36, 0.512, 0.530)], (-58, 148), 6, us=15, vs=5, tone=BREAST, rims="btlr", back=True, thick=0.035, low=lambda th: 0.14 - 0.16 * np.clip(1 - near(th, 10) / 60, 0, 1), high=lambda th: 0.10 * window(th, 80, 40, 30), relief=ribs, layers=lambda c, h: [(rim_of(c, 0.030), A.GILT)])
    return [plate, limb("Hose", [(-0.60, 0.478, 0.478), (0.0, 0.484, 0.484), (0.58, 0.478, 0.478)], FULL, 6, us=A.BOX, vs=3, tone=SATIN, rims="", layers=silk)]


def greave():
    """A slim greave with a pointed knee, and the first cut's raised scrolls down the shin."""
    def shin(c):
        a = np.abs(c.x)
        c.scroll = np.minimum(A.line(a, c.y, A.arched([(0.0, 0.10), (0.10, 0.30), (0.17, 0.60), (0.36, 0.84)])), A.line(a, c.y, A.arched([(0.34, 0.10), (0.41, 0.42), (0.62, 0.80)])))
        return ridge(a, 0.035, 0.018) + ridge(c.scroll, 0.022, 0.016) + groove(c.scroll - 0.034, 0.014, 0.009) + border(c, 0.030, 0.018, 0.012, "tb")[0]
    return [limb("Hose", [(-0.60, 0.482, 0.482), (0.55, 0.482, 0.482)], FULL, 6, us=A.BOX, vs=2, tone=SATIN, rims=""), A.joint(SATIN, 0.60, 0.44),
            limb("Greave", [(-0.60, 0.520, 0.525), (-0.1, 0.530, 0.545), (0.40, 0.520, 0.540)], FULL, 5.5, us=A.BOX, vs=4, tone=BREAST, rims="tb", back=True, thick=0.035, high=lambda th: 0.20 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=shin, layers=lambda c, h: [(smooth(0.016, 0.010, c.scroll), A.GILT), (rim_of(c, 0.030, "tb"), A.GILT)])]


BUILDERS = {"SteelLady": {"Helm": helm, "Torso": torso, "Pauldron": pauldron, "Bracer": bracer, "Glove": glove, "Cuisse": cuisse, "Greave": greave, "Boot": STEEL.heavy["Boot"]}}
DRAPES = {"SteelLady": [("LadyGown", "#FFFFFF")]}
HINGES = {}
_T = S.tables(BUILDERS)
_T.size.update(SteelLadyHelm=1024)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
