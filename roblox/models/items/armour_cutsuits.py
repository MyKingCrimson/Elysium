"""The suits of his Light and Mystic versions: every metal has a cut of its own, so no two are the same garment in another colour.

Purpose: one group of builders per metal and version (critic, Dec 23: "the same jacket and robe eleven times"). Only cloth and leather are new:
helmets, masks, dyes and every piece of metal come from armour_cuts.py unchanged. First Copper, Crimson Steel and Platinum.
Dependencies: armour_cuts.py (the approved sets and their metal), armour_ladies_cutsuits.py (borders, cords, wound cloth), lady_kit.py (limbs), plate.py.
Public API: SUITS, ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. His torso is the plain block, one stud to each side and half a stud deep.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as CU
import armour_ladies_cutsuits as LS
import armour_ladies_hunt as L
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_cuts import plate, shade, sign, stone
from armour_ladies_cutsuits import COURT, LILAC, RED, SASH, corded, dark, edged, ruffled, woven_edge, wound
from armour_smith import BOX, FULL, near
from plate import disc, groove, limb, noise, panel, ribbon, roll, smooth

WORKSHOP = CU.WORKSHOP
OUTER_LEFT = True
N = 7.0  # how square his chest is
ROUND = [-180, -149, -118, -90, -62, -45, -31, -15, 0, 15, 31, 45, 62, 90, 118, 149, 180]


# ===================================================================================== his body
def girth(z, out=0.0):
    """Half width and half depth of a coat lying `out` studs off his body at a height."""
    return tuple(float(np.interp(z, (-1.24, -0.60, 0.0, 0.40, 0.66, 0.80), row)) + out for row in ((0.975, 0.985, 0.995, 0.995, 0.985, 0.955), (0.520, 0.525, 0.545, 0.550, 0.535, 0.500)))


def at(x, z, out=0.05, back=False):
    """A point on the front (or back) of that coat."""
    a, b = girth(z, out)
    return (x, (1 if back else -1) * b * (1 - min(abs(x / a), 0.98) ** N) ** (1 / N), z)


def heights(foot, top, out):
    """Rows of a garment; one that reaches the shoulders lies over them up to the neck."""
    zs = [foot, *[z for z in (-0.90, -0.60, -0.25, 0.10, 0.40, 0.66) if foot + 0.08 < z < top - 0.06], min(top, 0.80)]
    rows = [(z, *girth(z, out)) for z in zs]
    return rows + ([(0.835 + out * 0.6, 0.82 + out * 0.5, 0.43 + out * 0.6), (0.845 + out * 0.6, 0.46, 0.28)] if top > 0.80 else [])


def coat(name, tone, out=0.04, foot=-0.62, top=0.85, relief=None, layers=None, span=FULL, **kw):
    """A garment round his chest, in one piece from the shoulders down."""
    rows = heights(foot, top, out)
    kw.setdefault("us", [k for k in ROUND if span[0] <= k <= span[1]] if span[0] < 0 else [span[0], *[k for k in (45, 62, 90, 118, 149, 180, 211, 242, 270, 298, 315) if span[0] + 6 < k < span[1] - 6], span[1]])
    return limb(name, rows, span, N, vs=len(rows), tone=tone, relief=relief or CU.seams, layers=layers, rims=kw.pop("rims", "b"), back=kw.pop("back", span != FULL), thick=kw.pop("thick", 0.045), **kw)


def girdle(name, foot, tall, out, tone, lip=0.0, span=FULL, **kw):
    """A band round his waist."""
    rows = [(z, *girth(z, out + more)) for z, more in ((foot, lip), (foot + tall / 2, 0.012), (foot + tall, -0.01))]
    kw.setdefault("us", ROUND)
    return limb(name, rows, span, 6, vs=3, tone=tone, rims=kw.pop("rims", "bt"), back=True, thick=kw.pop("thick", 0.04), **kw)


def folded_band(turns=4, deep=0.028):
    """A long cloth wound round and round."""
    return lambda c: deep * np.abs(np.sin(c.v * math.pi * turns + 1.3 * np.sin(c.u * 6.28) + 0.5 * noise(c.x, c.y, 1.0, 3)))


def plain(k=1.0, seed=4):
    return lambda c: 0.5 * k * CU.seams(c) + 0.010 * (noise(c.x, c.y, 1.5, seed) - 0.5)


def standing(tone, trim, high=1.02, gap=30, wide=0.0, points=0.0):
    """A collar standing open in front, its edge bound."""
    line = lambda c: smooth(0.040, 0.032, np.minimum(c.et, c.es))
    peak = (lambda th: points * np.clip(1 - near(np.abs(np.where(np.asarray(th) > 180, np.asarray(th) - 360, th)), gap + 6) / 26, 0, 1)) if points else None
    return limb("Collar", [(0.72, 0.80, 0.600), (0.84, 0.735 + wide / 2, 0.585 + wide / 2), (high, 0.750 + wide, 0.615 + wide)], (gap, 360 - gap), 2.8, us=21, vs=3, tone=tone, rims="tlr", back=True, thick=0.035, high=peak,
                relief=lambda c: 0.012 * line(c), layers=lambda c, h: [(line(c), trim)])


def metal(m, build, *names):
    """The approved metal of a piece, untouched."""
    return CU.keep(build(m), names)


def back_plate(m, push=0.0):
    """The approved plate between the shoulders, moved out over a thicker coat."""
    parts = metal(m, CU.dex_torso, "BackPlate")
    for part in parts:
        part.moves.append(lambda p: p + np.array([0, push, 0]))
    return parts


def knee_plate(m):
    """The approved knee plate, drawn in to the leg so it does not stand off when the knee bends."""
    parts = metal(m, CU.dex_greave, "Knee")
    for part in parts:
        part.moves.append(lambda p: p + np.stack([0 * p[..., 0], 0.03 + 0.05 * smooth(0.55, 0.90, p[..., 2]), 0 * p[..., 2]], -1))
    return parts


def smoothed(tone):
    """A dye without the grain that reads as wood on wide folds."""
    return replace(tone, streak=0.0, mottle=0.08)


def heart(m, turn=0):
    """The plate over the heart with its stone; turned a little outward where the coat stands open."""
    if not turn:
        return metal(m, CU.dex_torso, "HeartPlate", "Gem")
    x = 0.42 + turn / 100
    return [plate(m, "HeartPlate", [(-0.06, 1.0, 0.62), (0.24, 1.0, 0.635), (0.58, 0.98, 0.615)], 33 + turn, 28 - turn / 2, n=5, belly=0.05, thick=0.05), *stone(m, (x, -0.70, 0.28), (0.1, -1, 0.05), 0.075)]


def breast_sign(m):
    """The metal's sign on a Mystic chest, the great stone in its middle."""
    return sign(m, (0, -0.70, 0.18), 0.0, 1.15) + stone(m, (0, -0.775, 0.18), (0, -1, 0), 0.105, 1.1)


def hip_belt(m, tone, z=-0.61):
    """The belt with the metal's buckle and the two pouches."""
    parts = CU.belt(tone, m.rim, z)
    for i, (x, turn) in enumerate(((-0.62, -8), (-0.96, -62))):
        parts += CU.pouch((x, -0.70 + 0.30 * i, z - 0.11), shade(m.leather, 0.85), m.rim, 0.15, turn)
    return parts


def shoulder_metal(m, left):
    """What the approved shoulders carry: a stud on the right, the great plate with the metal's sign on the left."""
    parts = metal(m, lambda q: CU.dex_pauldron(q, left), "Shoulder", "Stud")
    if left:
        parts += sign(m, (0.80, 0, 0.22), 90, 0.85)
    return parts


def straps(tone, spots, r=0.575):
    """Straps that hold a plate on a bare or sleeved limb."""
    return [limb(f"Strap{i}", [(z - 0.045, r, r), (z + 0.045, r + 0.004, r + 0.004)], FULL, 9, us=BOX, vs=2, tone=tone, rims="bt", back=True, thick=0.028, relief=lambda c: 0.005 * smooth(0.020, 0.014, np.minimum(c.eb, c.et))) for i, z in enumerate(spots)]


# ===================================================================================== Copper
def copper_light_torso(m):
    """The caravan guard with his coat off: a loose ochre shirt open at the neck, a waistcoat hanging open over it, a green sash wound twice round the waist."""
    slit = lambda c: (c.P[..., 1] < 0) * smooth(0.012, 0.0, np.abs(c.P[..., 0]) - 0.075 * smooth(0.22, 0.80, c.P[..., 2])) * (c.P[..., 2] > 0.20)
    trim, paint = woven_edge(SASH, m.rim, 0.105, "s")
    tail = limb("ShirtTail", [(-1.20, 1.050, 0.700), (-1.02, 1.045, 0.680), (-0.80, 1.010, 0.600)], (62, 298), 6, us=25, vs=3, tone=smoothed(m.cloth), rims="blr", back=True, thick=0.03, low=lambda th: -0.10 * np.clip(1 - near(th, 180) / 70, 0, 1), relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 12)) * smooth(0.05, 0.10, c.eb))
    parts = [tail, coat("Jack", smoothed(m.cloth), 0.034, -1.22, relief=lambda c: ruffled(23, 0.030)(c) * (1 - slit(c)) - 0.03 * slit(c), layers=lambda c, h: [(0.85 * slit(c), shade(m.cloth, 0.42))], rims=""),
             limb("ShirtCollar", [(0.74, 0.70, 0.545), (0.84, 0.71, 0.565), (0.93, 0.75, 0.600)], (16, 344), 2.7, us=21, vs=3, tone=m.cloth, rims="tlr", back=True, thick=0.03, relief=lambda c: 0.012 * np.abs(np.sin(c.u * 40)))]
    for s in (-1, 1):  # the cord of the shirt, untied
        parts.append(roll(f"Cord{s}", [at(s * 0.06, 0.52, 0.075), at(s * 0.10, 0.36, 0.085), at(s * 0.075, 0.18, 0.085)], 0.016, SASH, us=6, sides=4))
    parts.append(coat("Waistcoat", m.leather, 0.078, -0.80, 0.85, relief=lambda c: 0.6 * CU.seams(c) + trim(c), layers=paint, span=(20, 340), sides=lambda v: 9 * v ** 1.3, rims="blr"))
    parts += [girdle("Sash", -0.74, 0.40, 0.100, SASH, relief=folded_band(4)), disc("SashKnot", at(0.50, -0.56, 0.17), (0.2, -1, 0), 0.165, [(1, -0.06), (0.78, 0.05), (0.35, 0.09), (0, 0.075)], SASH, 12, relief=lambda c: 0.016 * np.sin(c.u * 19 + c.v * 9))]
    parts += [disc("BaldricRing", at(0.50, -0.56, 0.225), (0.2, -1, 0), 0.095, [(1, 0), (0.9, 0.04), (0.6, 0.04), (0.5, 0.0), (0, 0)], m.rim, max(m.segs, 6))]
    return parts + hip_belt(m, shade(m.leather, 0.72), -0.84) + heart(m, 9) + back_plate(m, 0.055)


def copper_light_arm(m, left=False):
    """A full shirt sleeve rolled up over the elbow, thick, twice; only the narrow shoulder of the waistcoat lies over it."""
    shirt = smoothed(m.cloth)
    puff = limb("Puff", [(-0.26, 0.600, 0.600), (-0.12, 0.690, 0.680), (0.10, 0.680, 0.670), (0.38, 0.615, 0.610), (0.60, 0.565, 0.565), (0.735, 0.40, 0.40), (0.760, 0.004, 0.004)], FULL, 4, us=25, vs=9, tone=shirt, rims="b", back=True, thick=0.03, relief=ruffled(12, 0.040))
    rolls = [limb(f"Rolled{i}", [(z - 0.095, r - 0.090, r - 0.090), (z - 0.055, r - 0.012, r - 0.012), (z + 0.01, r + 0.012, r + 0.012), (z + 0.08, r - 0.020, r - 0.020), (z + 0.11, 0.570, 0.570)], FULL, 5, us=BOX, vs=5, tone=shade(shirt, 1.12 - 0.10 * i), rims="b", back=True, thick=0.05,
                  relief=lambda c: 0.022 * np.abs(np.sin(c.x * 6.5 + 1.2 * np.sin(c.y * 14)))) for i, (z, r) in enumerate(((-0.36, 0.650), (-0.21, 0.675)))]
    trim, paint = woven_edge(SASH, m.rim, 0.080, "b")
    return [puff, *rolls, L.shoulder("Cap", m.leather, 0.46, 0.0, relief=lambda c: 0.5 * CU.seams(c) + trim(c), layers=paint)] + shoulder_metal(m, left)


def copper_light_forearm(m):
    """The sleeves are rolled up over the elbow; below them the arm is bare but for the copper guard on its straps."""
    return straps(shade(m.leather, 0.8), (-0.26, 0.10), 0.545) + metal(m, CU.dex_bracer, "Guard")


def copper_mystic_torso(m):
    """One long cloth wrapped across the body from the right shoulder to the left hip; the left shoulder is free. The green border runs along the fold."""
    robe, deep = smoothed(shade(m.cloth, 0.95)), shade(m.leather, 0.75)

    def edge(c):  # studs from the upper edge of the wrap; below it is cloth
        x, z = c.P[..., 0], c.P[..., 2]
        return 0.86 - 1.02 * smooth(-0.62, 0.98, x) - z

    def cut(c):
        d = edge(c)
        c.lap = smooth(-0.006, 0.006, d)
        c.band = c.lap * smooth(0.180, 0.172, d)
        q = np.abs((c.P[..., 0] / 0.15) % 1 - 0.5) * 0.15
        c.thread = c.lap * np.maximum.reduce([smooth(0.011, 0.005, np.abs(d - 0.020)), smooth(0.011, 0.005, np.abs(d - 0.155)), smooth(0.008, 0.0, q + np.abs(d - 0.088) - 0.030)])
        fall = np.abs(np.sin(d * 11 + 0.6 * noise(c.x, c.y, 1.0, 3))) ** 0.8  # folds along the drape
        return 0.045 * c.lap + 0.012 * c.band + 0.006 * c.thread + 0.034 * c.lap * (1 - c.band) * fall + 0.012 * (1 - c.lap) * np.abs(np.sin(c.P[..., 0] * 20))
    parts = [coat("Jack", deep, 0.040, -1.22, relief=cut, layers=lambda c, h: [(c.lap, robe), (c.band, SASH), (c.thread, m.rim)], rims="", us=[-180, -164, -149, -133, -118, -90, -62, -46, -31, -15, 0, 15, 31, 46, 62, 90, 118, 133, 149, 164, 180])]
    parts.append(limb("NeckBand", [(0.72, 0.76, 0.570), (0.82, 0.715, 0.575), (0.90, 0.66, 0.540)], FULL, 2.7, us=17, vs=3, tone=deep, rims="t", back=True, thick=0.03, relief=lambda c: 0.012 * np.abs(np.sin(c.u * 50))))
    # the cloth thrown over the right shoulder and down the back
    drape = [at(-0.60, 0.08, 0.10), at(-0.66, 0.50, 0.12), (-0.68, -0.38, 0.925), (-0.68, 0.10, 0.965), (-0.68, 0.46, 0.900), at(-0.64, 0.40, 0.14, True), at(-0.60, -0.10, 0.14, True)]
    parts.append(ribbon("Drape", drape, 0.52, robe, across=(1, 0, 0.10), us=19, vs=7, thick=0.04, rims="btlr", back=True, relief=lambda c: 0.040 * np.abs(np.sin(c.v * math.pi * 4 + 0.3 * np.sin(c.u * 9))) + 0.012 * smooth(0.10, 0.09, c.et), layers=lambda c, h: [(smooth(0.085, 0.078, c.et), SASH), (smooth(0.010, 0.005, np.abs(c.et - 0.095)), m.rim)]))
    parts += [girdle("Obi", -0.78, 0.36, 0.075, SASH, relief=folded_band(3))]
    parts += metal(m, CU.arcane_torso, "GirdlePlate", "Clasp-1") + breast_sign(m)
    for i in range(6):  # the six seals, on a chain round the hips
        t = (-74, -50, -26, 26, 50, 74)[i]
        a, b = girth(-0.95, 0.11)
        r = (abs(math.sin(math.radians(t)) / a) ** 6 + abs(math.cos(math.radians(t)) / b) ** 6) ** (-1 / 6)
        p = (r * math.sin(math.radians(t)), -r * math.cos(math.radians(t)), -0.93 - 0.035 * math.cos(math.radians(t * 2)))
        parts.append(disc(f"Seal{i}", p, (p[0] * 0.6, p[1] * 1.5, 0), 0.105, [(1, -0.01), (0.94, 0.03), (0.6, 0.035), (0, 0.05)], CU.bright(m), max(m.segs, 5), relief=lambda c: groove(np.abs(c.y - c.height * 0.45), 0.012, 0.009)))
    chain = []
    for t in np.linspace(-180, 180, 33):
        a, b = girth(-0.82, 0.115)
        r = (abs(math.sin(math.radians(t)) / a) ** 6 + abs(math.cos(math.radians(t)) / b) ** 6) ** (-1 / 6)
        chain.append((r * math.sin(math.radians(t)), -r * math.cos(math.radians(t)), -0.82))
    return parts + [roll("HipChain", chain, 0.024, m.rim, us=29, sides=4, relief=lambda c: 0.008 * np.abs(np.sin(c.y * 40)))]


def coil(name, tone, foot, top, turns, r, thick, half=0.0, n=7.0, steps=11):
    """A rod of drawn metal wound up a square limb."""
    path = []
    for q in np.linspace(0, 1, int(turns * steps) + 1):
        t = 2 * math.pi * turns * q + half
        s, c = math.sin(t), math.cos(t)
        k = (r + 0.018 * math.sin(math.pi * q)) * (abs(s) ** n + abs(c) ** n) ** (-1 / n)
        path.append((k * s, -k * c, foot + (top - foot) * q))
    return roll(name, path, lambda u: thick * np.clip(np.minimum(u, 1 - u) / 0.03, 0.25, 1), tone, us=len(path), sides=5, relief=lambda c: 0.006 * np.abs(np.sin(c.y * 30)))


def copper_mystic_arm(m, left=False):
    """Right: the robe falls from the shoulder in soft folds. Left: no cloth at all, a rod of copper wound from the shoulder down."""
    keep = metal(m, CU.arcane_pauldron, "Shoulder", "Gem")
    if left:
        hide = shade(m.leather, 0.55)
        cap = L.shoulder("Bed", hide, 0.52, -0.020, relief=plain())
        return [Y.sleeve(hide), cap, coil("Coil", m.main, -0.58, 0.56, 6.6, 0.590, 0.072)] + keep
    robe = smoothed(shade(m.cloth, 0.95))
    trim, paint = woven_edge(SASH, m.rim, 0.12, "b")
    fall = limb("Fall", [(-0.62, 0.730, 0.715), (-0.25, 0.680, 0.670), (0.20, 0.645, 0.640), (0.60, 0.60, 0.60), (0.74, 0.46, 0.46), (0.800, 0.004, 0.004)], FULL, 5, us=25, vs=7, tone=robe, rims="b", back=True, thick=0.035, low=lambda th: 0.20 * A.window(th, -90, 50, 24), relief=lambda c: 0.040 * np.abs(np.sin(c.u * math.pi * 7 + 0.4)) * smooth(0.80, 0.30, c.v) * smooth(0.10, 0.16, c.eb) + trim(c), layers=paint)
    return [Y.sleeve(shade(m.cloth, 0.62)), fall] + keep


def copper_mystic_forearm(m, left=False):
    """Right: a wide sleeve with a green mouth. Left: the coil goes on to the wrist."""
    cuff = metal(m, CU.arcane_bracer, "Cuff")
    if left:
        hide = shade(m.leather, 0.55)
        return [limb("Under", [(-0.52, 0.515, 0.515), (0.53, 0.520, 0.520)], FULL, 14, us=BOX, vs=2, tone=hide, rims="", relief=plain()), Y.drum(A.ELBOW, hide), coil("Coil", m.main, -0.26, 0.52, 4.4, 0.580, 0.070)] + cuff
    robe = smoothed(shade(m.cloth, 0.95))
    trim, paint = woven_edge(SASH, m.rim, 0.13, "b")
    bell = limb("Bell", [(-0.46, 0.860, 0.845), (-0.20, 0.770, 0.760), (0.10, 0.665, 0.660), (0.34, 0.600, 0.600), (0.46, 0.570, 0.570)], FULL, 5, us=25, vs=6, tone=robe, rims="b", back=True, thick=0.035, low=lambda th: -0.12 * np.clip(1 - near(th, 180) / 80, 0, 1), relief=lambda c: 0.036 * np.abs(np.sin(c.u * math.pi * 7)) * smooth(1.0, 0.2, c.v) * smooth(0.10, 0.18, c.eb) + trim(c), layers=paint)
    return [*Y.under(shade(m.cloth, 0.62), relief=wound(0.15)), Y.drum(A.ELBOW, robe), bell] + cuff


# ===================================================================================== Crimson Steel
def crimson_light_torso(m):
    """A fencing jacket shut far to the side: one plain quilted front, red loops down the left edge, a collar that closes under the jaw."""
    line = lambda z: 0.50 + 0.14 * smooth(-0.40, 0.70, z)

    def lap(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        d = x - line(z)
        c.pipe = front * smooth(0.022, 0.015, np.abs(d))
        rib = np.abs(((z + 0.50 * np.abs(x + 0.10)) / 0.17) % 1 - 0.5) * 0.17  # stitched in long downward arrows
        c.rib = front * (d < -0.05) * smooth(0.010, 0.005, rib)
        back = np.minimum(np.abs(x), np.abs(np.abs(x) - 0.52))
        return 0.036 * front * smooth(0.006, -0.006, d) + 0.014 * c.pipe + front * (d < -0.04) * (0.026 * smooth(0.0, 0.055, rib)) + groove(np.where(front, 9.0, back), 0.014, 0.014) + 0.012 * (noise(c.x, c.y, 1.5, 4) - 0.5)
    parts = [coat("Jack", m.cloth, 0.050, -1.22, relief=lap, layers=lambda c, h: [(0.7 * c.rib, shade(m.cloth, 0.55)), (c.pipe, RED)], rims="")]
    for i, z in enumerate((0.56, 0.34, 0.12, -0.10, -0.32)):
        a, b = line(z) - 0.20, line(z) + 0.14
        for s in (-1, 1):
            parts.append(roll(f"Loop{i}{s}", [at(a, z, 0.105), at((a + b) / 2, z + s * 0.042, 0.115), at(b, z, 0.110)], 0.018, RED, us=7, sides=4))
        parts.append(disc(f"Toggle{i}", at(b, z, 0.115), (0.25, -1, 0), 0.048, [(1, -0.02), (0.8, 0.022), (0, 0.040)], RED, 8))
    parts.append(limb("Collar", [(0.72, 0.80, 0.600), (0.84, 0.735, 0.590), (0.99, 0.720, 0.585)], (30, 389), 2.8, us=23, vs=3, tone=m.cloth, rims="tlr", back=True, thick=0.04, relief=lambda c: 0.012 * smooth(0.040, 0.032, np.minimum(c.et, c.es)), layers=lambda c, h: [(smooth(0.036, 0.028, np.minimum(c.et, c.es)), RED)]))
    cords = []
    for i, k in enumerate((0.07, -0.07)):  # two cords wound round the waist, tied on the right
        path = []
        for t in np.linspace(-180, 180, 29):
            z = -0.62 + k * math.sin(math.radians(t))
            a, b = girth(z, 0.090)
            r = (abs(math.sin(math.radians(t)) / a) ** 6 + abs(math.cos(math.radians(t)) / b) ** 6) ** (-1 / 6)
            path.append((r * math.sin(math.radians(t)), -r * math.cos(math.radians(t)), z))
        cords.append(roll(f"Cord{i}", path, 0.036, RED, us=25, sides=5, relief=lambda c: 0.010 * np.sin(c.y * 34 + c.x * 14)))
    parts += cords + hip_belt(m, dark(m, 0.8), -0.80)
    # the approved heart plate lies on the wide front, clear of the loops
    turned = [plate(m, "HeartPlate", [(-0.06, 1.0, 0.62), (0.24, 1.0, 0.635), (0.58, 0.98, 0.615)], 2, 28, n=5, belly=0.05, thick=0.05), *stone(m, (0.03, -0.72, 0.28), (0, -1, 0.05), 0.075)]
    return parts + turned + metal(m, CU.dex_torso, "BackPlate")


def crimson_light_arm(m, left=False):
    """A close sleeve with red cords wound crosswise from the shoulder to the wrist."""
    relief, layers = corded(RED, 0.38, 0.028)
    sleeve = limb("CoatSleeve", [(-0.61, 0.560, 0.560), (-0.20, 0.572, 0.572), (0.40, 0.565, 0.565)], FULL, 10, us=BOX, vs=4, tone=m.cloth, rims="b", back=True, thick=0.03, relief=relief, layers=layers)
    trim, paint = edged(RED, 0.032)
    pad = L.shoulder("Pad", m.cloth, 0.22, 0.022, relief=lambda c: 0.034 * np.abs(np.sin(c.v * math.pi * 4.5)) * smooth(0.66, 0.56, c.v) + trim(c), layers=paint)
    return [Y.sleeve(m.cloth), sleeve, pad] + shoulder_metal(m, left)


def crimson_light_forearm(m):
    relief, layers = corded(RED, 0.38, 0.028)
    sleeve = limb("CoatSleeve", [(-0.50, 0.550, 0.550), (0.0, 0.564, 0.564), (0.42, 0.566, 0.566)], FULL, 10, us=BOX, vs=4, tone=m.cloth, rims="b", back=True, thick=0.03, relief=relief, layers=layers)
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), sleeve] + metal(m, CU.dex_bracer, "Guard")


def crimson_mystic_torso(m):
    """A long narrow coat drawn to points: pointed lapels crossing the breast, a red breast cloth in the opening, a high collar with two peaks."""
    body, deep = m.cloth, shade(m.cloth, 0.68)
    half = lambda z: 0.50 * np.clip((z + 0.46) / 1.26, 0, 1)

    def cut(c):
        x, z, front = np.abs(c.P[..., 0]), c.P[..., 2], c.P[..., 1] < 0
        c.vee = front * smooth(0.006, -0.006, x - half(z)) * (z > -0.46)
        c.pipe = np.maximum(front * smooth(0.020, 0.013, np.abs(x - half(z))) * (z > -0.46), front * smooth(0.016, 0.010, x) * (z <= -0.46))
        dart = np.where(front, np.abs(x - 0.70), np.minimum(x, np.abs(x - 0.50)))
        return groove(dart, 0.014, 0.014) * (1 - c.vee) - 0.030 * c.vee + 0.016 * c.pipe + 0.012 * (noise(c.x, c.y, 1.5, 4) - 0.5) + 0.018 * c.vee * np.abs(np.sin((z - x) * 18))
    parts = [coat("Jack", body, 0.046, -1.22, relief=cut, layers=lambda c, h: [(c.vee, RED), (c.pipe, RED)], rims="")]
    for s in (-1, 1):  # each lapel starts at the waist and runs out over the shoulder's edge in a point
        path = [at(s * 0.08, -0.40, 0.085), at(s * 0.34, 0.06, 0.110), at(s * 0.62, 0.48, 0.125), (s * 0.94, -0.56, 0.86)]
        parts.append(ribbon(f"Lapel{s}", path, lambda u: 0.03 + 0.46 * np.sin(np.pi * np.clip(u, 0, 1) ** 1.3) ** 0.9 * (1 - 0.35 * u), body, across=(s * 0.80, 0, -0.60), us=11, vs=5, bow=0.02 * s, thick=0.04, rims="btlr", back=True, flip=s > 0, relief=lambda c: 0.012 * smooth(0.044, 0.036, c.e), layers=lambda c, h: [(smooth(0.038, 0.030, c.e), RED)]))
    parts += [standing(body, RED, 1.10, 30, 0.12, 0.16), girdle("Belt", -0.70, 0.17, 0.075, dark(m, 0.75), relief=lambda c: 0.010 * smooth(0.030, 0.022, np.minimum(c.eb, c.et)))]
    for i, z in enumerate((-0.90, -1.06)):
        parts.append(disc(f"LowSeal{i}", at(0, z, 0.075), (0, -1, 0), 0.075, [(1, -0.02), (0.92, 0.024), (0, 0.040)], CU.bright(m), 5))
    seals = []
    for s in (-1, 1):  # the seals sit down the two edges of the coat, over the waist
        for i, x in enumerate((0.36, 0.60, 0.84)):
            seals.append(disc(f"Seal{s}{i}", at(s * x, -0.30, 0.075), (s * 0.05 * i, -1, 0), 0.090, [(1, -0.01), (0.94, 0.03), (0.6, 0.035), (0, 0.05)], CU.bright(m), max(m.segs, 5)))
    return parts + seals + metal(m, CU.arcane_torso, "GirdlePlate", "Clasp") + breast_sign(m)


def crimson_mystic_arm(m):
    """A close sleeve under a short cape of the coat's cloth, cut to three points."""
    trim, paint = edged(RED, 0.040)
    points = lambda th: -0.30 * np.abs(((np.asarray(th, float) % 360) / 60) % 1 - 0.5) * 2 + 0.30 * A.window(th, -90, 50, 24)
    cape = limb("PointCape", [(0.02, 0.700, 0.690), (0.30, 0.690, 0.680), (0.60, 0.615, 0.615), (0.76, 0.42, 0.42), (0.820, 0.004, 0.004)], FULL, 4.4, us=[30 * k - 180 for k in range(13)], vs=6, tone=m.cloth, rims="b", back=True, thick=0.04, low=points, relief=lambda c: plain()(c) + trim(c), layers=paint)
    return [Y.sleeve(shade(m.cloth, 0.8)), limb("CoatSleeve", [(-0.61, 0.552, 0.552), (0.30, 0.560, 0.560)], FULL, 12, us=BOX, vs=3, tone=m.cloth, rims="b", back=True, thick=0.03, relief=lambda c: groove(np.abs(np.abs(c.P[..., 1]) - 0.22), 0.014, 0.013) + 0.012 * (noise(c.x, c.y, 1.6, 4) - 0.5)), cape] + metal(m, CU.arcane_pauldron, "Shoulder", "Gem")


def crimson_mystic_forearm(m):
    """The sleeve opens at the wrist into one long point behind the hand, lined in red."""
    trim, paint = edged(RED, 0.044)
    point = lambda th: -0.42 * np.clip(1 - near(th, 180) / 75, 0, 1)
    rows = [(-0.42, 0.730, 0.725), (-0.18, 0.665, 0.660), (0.12, 0.600, 0.600), (0.42, 0.565, 0.565)]
    sleeve = limb("Pointed", rows, FULL, 7, us=[-180, -160, -139, -118, -90, -45, 0, 45, 90, 118, 139, 160, 180], vs=5, tone=m.cloth, rims="b", back=True, thick=0.035, low=point, relief=lambda c: trim(c) + groove(np.abs(np.abs(c.P[..., 1]) - 0.22), 0.014, 0.012) * (np.abs(c.P[..., 0]) > 0.4), layers=paint)
    lining = limb("RedLining", [(z, a - 0.040, b - 0.040) for z, a, b in rows[:3]], FULL, 7, us=[-180, -139, -90, -45, 0, 45, 90, 139, 180], vs=3, tone=RED, rims="", flip=True, low=point)
    return [*Y.under(shade(m.cloth, 0.68)), Y.drum(A.ELBOW, m.cloth), sleeve, lining] + metal(m, CU.arcane_bracer, "Cuff")


# ===================================================================================== Platinum
PALE = replace(LILAC, streak=0.0, base="#A895B2", light="#E6DCEA", dark="#4E3E58")


def platinum_light_torso(m):
    """The duellist at court: a tailcoat cut away to the hips over a pale waistcoat with a silver net, two rows of buttons, a plain white neckcloth."""
    net = LS.lattice
    waistcoat = coat("Jack", PALE, 0.030, -1.22, relief=lambda c: 0.010 * net(c) + groove(np.abs(c.P[..., 0]), 0.012, 0.014) * (c.P[..., 1] < 0), layers=lambda c, h: [(0.8 * net(c), m.rim)], rims="")
    trim, paint = edged(m.rim, 0.036, "bs")
    away = lambda th: -0.46 * smooth(46, 120, near(th, 0))  # short in front, running down to the tails behind
    tailcoat = coat("Tailcoat", m.cloth, 0.084, -0.42, 0.85, relief=lambda c: 0.6 * CU.seams(c) + trim(c), layers=paint, span=(16, 344), sides=lambda v: 24 * (1 - v) ** 1.4, low=away, rims="blr")
    parts = [waistcoat, tailcoat]
    for s in (-1, 1):
        parts.append(ribbon(f"Lapel{s}", [at(s * 0.52, -0.16, 0.115), at(s * 0.40, 0.28, 0.130), at(s * 0.36, 0.72, 0.115)], lambda u: 0.05 + 0.24 * np.sin(np.pi * np.clip(0.10 + 0.80 * u, 0, 1)), shade(m.cloth, 0.62), across=(s, 0, 0.1), us=7, vs=4, bow=0.02 * s, thick=0.03, rims="btlr", back=True, flip=s < 0, relief=lambda c: 0.010 * smooth(0.030, 0.022, c.e), layers=lambda c, h: [(smooth(0.026, 0.020, c.e), m.rim)]))
    for z in (0.18, 0.00, -0.18, -0.36):
        for s in (-1, 1):
            parts.append(disc(f"Button{z}{s}", at(s * 0.13, z, 0.036), (0, -1, 0), 0.040, [(1, -0.02), (0.8, 0.020), (0, 0.036)], m.rim, 8))
    linen = LS.LACE
    parts.append(limb("Neckcloth", [(0.72, 0.74, 0.560), (0.83, 0.685, 0.565), (0.95, 0.680, 0.560)], FULL, 2.7, us=17, vs=3, tone=linen, rims="t", back=True, thick=0.03, relief=lambda c: 0.018 * np.abs(np.sin(c.v * math.pi * 3 + 0.5 * np.sin(c.u * 12)))))
    for i, (w, foot) in enumerate(((0.17, 0.30), (0.13, 0.44))):  # its two ends, one over the other
        parts.append(panel(f"Fall{i}", (0.03 * (1 - 2 * i), -0.640 - 0.03 * i, 0), [(foot, w, 0.0), ((foot + 0.74) / 2, w * 0.92, -0.015), (0.76, w * 0.60, 0.03)], linen, us=7, bow=0.03, thick=0.03, rims="btlr", back=True, relief=lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 3))))
    parts.append(standing(m.cloth, m.rim, 1.02, 50, 0.05))
    parts += hip_belt(m, shade(m.leather, 0.72), -0.72)
    return parts + heart(m, 9) + back_plate(m, 0.060)


def platinum_light_arm(m, left=False):
    """A tailored sleeve, a little full at its head."""
    head = lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 9)) * smooth(0.40, 0.72, c.v) * smooth(1.0, 0.86, c.v) + plain(0.8)(c)
    sleeve = limb("CoatSleeve", [(-0.61, 0.565, 0.565), (-0.20, 0.570, 0.570), (0.22, 0.600, 0.595), (0.52, 0.612, 0.608), (0.70, 0.50, 0.50), (0.780, 0.004, 0.004)], FULL, 6, us=21, vs=8, tone=m.cloth, rims="b", back=True, thick=0.03, low=lambda th: 0.02 * A.window(th, -90, 50, 24), relief=head)
    return [Y.sleeve(m.cloth), sleeve] + shoulder_metal(m, left)


def platinum_light_forearm(m):
    """A deep turned-back cuff with silver buttons, a hand's breadth of white linen under it."""
    trim, paint = edged(m.rim, 0.034, "bt")
    cuff = limb("Turned", [(-0.30, 0.615, 0.615), (-0.02, 0.640, 0.640), (0.16, 0.652, 0.652)], FULL, 9, us=BOX, vs=3, tone=shade(m.cloth, 0.62), rims="bt", back=True, thick=0.04, relief=trim, layers=paint)
    linen = limb("Linen", [(-0.52, 0.635, 0.635), (-0.40, 0.612, 0.612), (-0.24, 0.570, 0.570)], FULL, 8, us=21, vs=3, tone=LS.LACE, rims="b", back=True, thick=0.025, relief=lambda c: 0.024 * np.abs(np.sin(c.u * math.pi * 14)))
    guard = plate(m, "Guard", [(-0.36, 0.655, 0.655), (0.0, 0.680, 0.680), (0.30, 0.670, 0.670)], 90, 32, n=5, us=5, belly=0.03)  # a little wider than the approved one, to lie on the cuff
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), linen, cuff, guard]


def platinum_boots(m, piece):
    """Riding boots to above the knee, their tops turned down in lilac; pale breeches."""
    hide = shade(m.leather, 0.80)
    if piece == "Cuisse":
        trim, paint = edged(m.rim, 0.030, "b")
        return [limb("Quilt", [(-0.60, 0.532, 0.532), (0.58, 0.522, 0.522)], FULL, 14, us=BOX, vs=2, tone=PALE, rims="", relief=plain(0.7)),
                limb("BootTop", [(-0.60, 0.575, 0.575), (-0.36, 0.590, 0.590), (-0.12, 0.610, 0.612)], FULL, 8, us=BOX, vs=3, tone=hide, rims="t", back=True, thick=0.04, relief=plain()),
                limb("Fold", [(-0.38, 0.655, 0.660), (-0.16, 0.640, 0.645), (-0.08, 0.605, 0.608)], FULL, 8, us=BOX, vs=3, tone=PALE, rims="b", back=True, thick=0.035, relief=trim, layers=paint)]
    shaft = limb("Shaft", [(-0.60, 0.548, 0.556), (-0.10, 0.560, 0.575), (0.46, 0.560, 0.566)], FULL, 9, us=BOX, vs=4, tone=hide, rims="", relief=lambda c: plain()(c) + 0.020 * np.abs(np.sin(c.P[..., 2] * 17 + 1.4 * np.sin(c.x * 3))) * smooth(0.24, 0.06, np.abs(c.P[..., 2] + 0.44)))
    return [Y.hose(hide, True), shaft, Y.drum(A.KNEE, hide), *straps(shade(hide, 0.7), (-0.36,), 0.585)] + knee_plate(m)


def chapel(c, tall, foot=0.10, half=None):
    """One pointed chapel window along a hanging band: (distance inside the glass, the stone round it)."""
    half = half or c.width / 2 - 0.075
    up = c.y - foot
    x = np.abs(c.x)
    cut = half * np.clip(1 - np.clip((up / tall - 0.66) / 0.34, 0, 1) ** 1.8, 0, 1)
    d = np.minimum(cut - x, up) * (up < tall)
    glass = smooth(0.0, 0.010, d) * (up > 0) * (up < tall)
    frame = smooth(0.030, 0.020, np.abs(cut + 0.012 - x)) * (up > -0.02) * (up < tall + 0.03)
    frame = np.maximum(frame, smooth(0.024, 0.016, np.abs(up)) * (x < half + 0.03))
    bars = np.maximum(smooth(0.011, 0.006, x), smooth(0.011, 0.006, np.abs((up / tall * 5) % 1 - 0.5) * tall / 5)) * glass
    return glass, np.maximum(frame, bars)


GLASS = K.Tone("#4C3E86", "#9C8AD8", "#1C1438", rough=0.25, metal=0.0, streak=0.0, mottle=0.22, shine=0.1, edge=0.3)


def platinum_mystic_torso(m):
    """A priest's plain robe under a broad pale stole; each end of the stole is a row of chapel windows in violet glass."""
    robe, deep = smoothed(shade(m.cloth, 0.95)), shade(m.cloth, 0.66)
    parts = [coat("Jack", robe, 0.036, -1.22, relief=lambda c: ruffled(17, 0.026)(c), rims=""), limb("NeckBand", [(0.72, 0.78, 0.580), (0.83, 0.715, 0.575), (0.93, 0.68, 0.550)], FULL, 2.7, us=17, vs=3, tone=deep, rims="t", back=True, thick=0.03, relief=plain())]
    for s in (-1, 1):
        def work(c):
            glass, frame = chapel(c, 0.98, 0.16)
            c.glass, c.stone = glass, np.maximum(frame, smooth(0.030, 0.022, c.es))
            return 0.018 * c.stone - 0.016 * glass
        rows = [(-1.20, 0.250, -0.030), (-0.60, 0.250, -0.030), (0.10, 0.245, -0.035), (0.52, 0.235, -0.015), (0.76, 0.215, 0.055)]
        parts.append(panel(f"Stole{s}", (s * 0.47, -0.605, 0), rows, PALE, us=7, bow=0.015, vs=6, thick=0.035, rims="btlr", back=True, lean=(-s * 0.02, 0), relief=work, layers=lambda c, h: [(c.glass, GLASS), (c.stone, m.rim)]))
    # the stole lies round the neck and falls to a point behind
    yoke = limb("StoleYoke", [(0.44, 1.01, 0.640), (0.64, 1.00, 0.625), (0.80, 0.95, 0.575), (0.90, 0.70, 0.480)], (52, 308), 5, us=[52, 72, 90, 118, 149, 165, 180, 195, 211, 242, 270, 288, 308], vs=5, tone=PALE, rims="btlr", back=True, thick=0.04, low=lambda th: -0.46 * np.clip(1 - near(th, 180) / 44, 0, 1), relief=lambda c: 0.014 * smooth(0.040, 0.032, c.e), layers=lambda c, h: [(smooth(0.036, 0.028, c.e), m.rim)])
    parts += [yoke, girdle("Girdle", -0.72, 0.20, 0.055, deep, relief=folded_band(3, 0.020))]
    for s in (-1, 1):
        for i, z in enumerate((0.30, 0.04, -0.22)):
            parts.append(disc(f"Seal{s}{i}", at(s * 0.84, z, 0.055), (s * 0.1, -1, 0), 0.090, [(1, -0.01), (0.94, 0.03), (0.6, 0.035), (0, 0.05)], CU.bright(m), max(m.segs, 5)))
    return parts + metal(m, CU.arcane_torso, "GirdlePlate", "Clasp") + breast_sign(m)


def platinum_mystic_arm(m):
    """The robe's sleeve is slit from the shoulder down; the pale undersleeve shows, held together by two silver bands."""
    silk = limb("CoatSleeve", [(-0.62, 0.565, 0.565), (-0.30, 0.600, 0.595), (0.30, 0.600, 0.595), (0.58, 0.575, 0.575), (0.72, 0.44, 0.44), (0.765, 0.004, 0.004)], FULL, 6, us=21, vs=7, tone=PALE, rims="", relief=ruffled(13, 0.030))
    outer = LS.split_sleeve([(-0.60, 0.730, 0.720), (-0.20, 0.705, 0.695), (0.26, 0.670, 0.665), (0.62, 0.612, 0.612), (0.75, 0.47, 0.47), (0.810, 0.03, 0.03)], 20, m.cloth, m.rim, n=5, vs=8, sides=lambda v: 24 * (1 - v) ** 0.8, low=lambda th: 0.16 * A.window(th, -90, 50, 24))
    ties = [roll(f"Tie{i}", [(-0.36, -0.625, z), (0.0, -0.700, z - 0.02), (0.36, -0.625, z)], 0.030, m.rim, us=7, sides=5) for i, z in enumerate((-0.12, 0.26))]
    return [Y.sleeve(PALE), silk, outer, *ties] + metal(m, CU.arcane_pauldron, "Shoulder", "Gem")


def platinum_mystic_forearm(m):
    """From the elbow the slit sleeve hangs loose behind the arm; under it the pale sleeve closes in the silver cuff."""
    drop = lambda th: -0.30 * np.clip(1 - near(th, 180) / 90, 0, 1)
    rows = [(-0.44, 0.840, 0.860), (-0.16, 0.770, 0.785), (0.12, 0.690, 0.695), (0.34, 0.620, 0.625)]
    outer = LS.split_sleeve(rows, 72, m.cloth, m.rim, name="Hanging", vs=5, low=drop)
    lining = limb("PaleLining", [(z, a - 0.038, b - 0.038) for z, a, b in rows], (74, 286), 5, us=19, vs=4, tone=shade(PALE, 0.8), rims="", flip=True, low=drop)
    silk = Y.full("Silk", [(-0.36, 0.530, 0.530), (-0.16, 0.585, 0.580), (0.16, 0.590, 0.585), (0.42, 0.545, 0.545)], PALE, 0.0, 11, 0.034)
    return [*Y.under(PALE), Y.drum(A.ELBOW, PALE), silk, outer, lining] + metal(m, CU.arcane_bracer, "Cuff")


# =====================================================================================
_trouser, _shin = LS.full_trousers(lambda m: shade(m.leather, 0.80))


def _copper_shin(m):
    return _shin(m) + knee_plate(m)


def _crimson_legs():
    made = LS.legs(lambda m: m.cloth, lambda m: dark(m, 0.8), 0.16, lambda c: 0.5 * CU.seams(c))
    return dict(Cuisse=made["Cuisse"], Greave=lambda m: made["Greave"](m) + knee_plate(m))


def both(build):
    """A piece whose left side is another one."""
    return build, lambda m: build(m, True)


_dress = lambda build: dict(zip(("Pauldron", "PauldronL"), both(build)))
SUITS = {
    ("Copper", "Dex"): dict(Torso=copper_light_torso, **_dress(copper_light_arm), Bracer=copper_light_forearm, Glove=lambda m: [S.glove(shade(m.leather, 0.8))], Cuisse=_trouser, Greave=_copper_shin),
    ("Copper", "Arcane"): dict(Torso=copper_mystic_torso, **_dress(copper_mystic_arm), **dict(zip(("Bracer", "BracerL"), both(copper_mystic_forearm)))),
    ("CrimsonSteel", "Dex"): dict(Torso=crimson_light_torso, **_dress(crimson_light_arm), Bracer=crimson_light_forearm, **_crimson_legs()),
    ("CrimsonSteel", "Arcane"): dict(Torso=crimson_mystic_torso, Pauldron=crimson_mystic_arm, Bracer=crimson_mystic_forearm),
    ("Platinum", "Dex"): dict(Torso=platinum_light_torso, **_dress(platinum_light_arm), Bracer=platinum_light_forearm, Glove=lambda m: [S.glove(shade(m.leather, 0.8))], Cuisse=lambda m: platinum_boots(m, "Cuisse"), Greave=lambda m: platinum_boots(m, "Greave")),
    ("Platinum", "Arcane"): dict(Torso=platinum_mystic_torso, Pauldron=platinum_mystic_arm, Bracer=platinum_mystic_forearm),
}


def suit(name, cut):
    smith = CU.SMITHS[name]
    m = replace(smith, leather=CU.hide_of(name)) if cut == "Dex" else smith
    fresh = replace(m, cloth=smoothed(m.cloth), leather=smoothed(m.leather))  # the kept pieces keep their own grain
    new = SUITS[name, cut]
    old = {piece: build for piece, build in CU.PATTERNS[cut].items() if piece.removesuffix("L") not in new}
    return {piece: (lambda b=build, q=smith: b(q)) for smith, pieces in ((m, old), (fresh, new)) for piece, build in pieces.items()}


BUILDERS = {name + cut: suit(name, cut) for name, cut in SUITS}
DRAPES = {name: [(name + "Skirt", "#FFFFFF")] for name in BUILDERS}
HINGES = {name + "Helm": CU.HINGES[name + "Helm"] for name in BUILDERS if name + "Helm" in CU.HINGES}
_T = S.tables(BUILDERS, DRAPES)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
