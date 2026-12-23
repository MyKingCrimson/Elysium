"""Silver, Gold and Platinum, worked in the plate kit.

Purpose: Silver = smooth sheet stepped in moon rings, black inlay, crescents; Gold = beaten sheet laid over dark steel, straight
sun rays and one row of beads; Platinum = white satin with a lattice drawn on it, over dark cloth, pointed arches.
Dependencies: plate.py, armour_smith.py, armour_irons.py, armour_shapes.py.
Public API: ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math

import numpy as np

import armour_irons as I
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_shapes import coat_arm, coat_leg, lobe, small
from armour_smith import BLACK, BOX, ELBOW, FULL, GEM, HIPS, KNEE, WORKSHOP, border, heading, near  # noqa: F401
from plate import Tone, disc, groove, limb, line, panel, ribbon, ridge, roll, smooth

SI = Tone("#CDD2DA", "#FFFFFF", "#23242A", rough=0.27, metal=0.72, streak=0.0, mottle=0.05, hollow=0.55)
SI_DEEP = Tone("#A2A8B4", "#F0F3F8", "#17181D", rough=0.32, metal=0.72, streak=0.0, mottle=0.06)
NIELLO = Tone("#15151A", "#3A3A44", "#08080A", rough=0.42, streak=0.0, mottle=0.05, shine=0.1, edge=0.3)
NIGHT = Tone("#2C2C34", "#74747E", "#0C0C10", rough=0.92, metal=0.0, streak=0.08, mottle=0.12, shine=0, edge=0.4)
GO = Tone("#D9A73E", "#FFF1B8", "#5A3510", rough=0.24, streak=0.0, mottle=0.07)
UNDER = Tone("#3A3C42", "#9A9EA8", "#0E0F12", rough=0.42, streak=0.0, mottle=0.10, edge=0.8)
IVORY = Tone("#CFC2A2", "#F4ECD8", "#5E5238", rough=0.93, metal=0.0, streak=0.08, mottle=0.10, shine=0, edge=0.4)
PL = Tone("#D8D6D2", "#FFFFFF", "#6E6A70", rough=0.48, streak=0.0, mottle=0.04, shine=0.10)
PL_LINE = Tone("#4A3A50", "#6E5A74", "#241A28", rough=0.6, metal=0.2, streak=0.0, mottle=0.05, shine=0, edge=0.2)
PL_RIM = Tone("#EDEBE6", "#FFFFFF", "#827C84", rough=0.30, streak=0.0, mottle=0.04)
PLUM = Tone("#4E3252", "#8E6E94", "#1C1020", rough=0.92, metal=0.0, streak=0.08, mottle=0.12, shine=0, edge=0.4)
BOOK = Tone("#5A3324", "#A87452", "#23110A", rough=0.62, metal=0.0, streak=0.04, mottle=0.14, shine=0.08, edge=0.6)


# ===================================================================================== Silver
def rings(c, x, y, radii, step=0.010):
    """Moon rings: the sheet steps down a little at each circle and black inlay fills the step. Sets c.ink."""
    r = np.hypot(x, y)
    c.ink = np.maximum.reduce([smooth(0.013, 0.007, np.abs(r - q)) for q in radii])
    return step * sum(smooth(q + 0.008, q - 0.008, r) for q in radii) - 0.006 * c.ink


def inlaid(c, x, y, r):
    """A crescent of black inlay, horns up, radius r. Sets c.ink."""
    c.ink = smooth(r + 0.004, r - 0.004, np.hypot(x, y)) * smooth(r * 0.86 - 0.004, r * 0.86 + 0.004, np.hypot(x, y - r * 0.34))
    return -0.008 * c.ink


def beams(c):
    """Rays cut into plain gold, spreading from the foot of the plate, black in the cuts. Sets c.ink."""
    r, turn = np.hypot(c.x, c.y + 0.10), np.arctan2(c.x, c.y + 0.10)
    d = np.abs((turn / 0.30 + 0.5) % 1 - 0.5) * 0.30 * r
    c.ink = smooth(0.016, 0.008, d) * smooth(0.24, 0.30, r) * smooth(0.05, 0.06, c.e)
    return -0.014 * c.ink


def moon_knee(c):
    """One small moon, horns up: whole circles on a pair of knees look back like eyes."""
    return inlaid(c, c.x, c.y - c.height * 0.62, 0.12) + border(c, 0.030, 0.018, 0.012)[0]


INK = lambda c, h: [(c.ink, NIELLO)]


def moon(name, z, a, b, centre, half, deep, rise, tone=SI, n=3.2, us=9, lean=(9, 0), **kw):
    """A crescent lying on the body, horns up: z = its lowest point, deep = its height in the middle, rise = how far the
    horns climb; lean = (height from which it bends in with the dome under it, how strongly)."""
    curve = lambda th: (near(th, centre) / half) ** 2
    kw.setdefault("relief", lambda c: border(c, 0.030, 0.02, 0.014, "bt")[0])
    kw.setdefault("thick", 0.045)
    kw.setdefault("rims", "btlr")
    return limb(name, [(z, a, b), (z + deep * 0.5, a + 0.02, b + 0.02), (z + deep, a - 0.01, b - 0.01)], (centre - half, centre + half), n, us=us, vs=3, tone=tone,
                low=lambda th: rise * curve(th), high=lambda th: (rise - deep * 0.90) * curve(th), bulge=lambda th, q: -lean[1] * np.clip(q - lean[0], 0, None), **kw)


def silver_helm():
    """A smooth pale skull like the full moon, a great crescent across the brow with its horns at the temples."""
    rows = [(-0.34, 0.69, 0.705), (0.34, 0.70, 0.72), (0.60, 0.61, 0.63), (0.77, 0.36, 0.38), (0.84, 0.004, 0.004)]
    parts = [limb("Skull", rows, FULL, 2.6, us=[-180, -156, -132, -108, -84, -83, -56, -28, 0, 28, 56, 83, 84, 108, 132, 156, 180], vs=6, tone=SI, rims="", relief=lambda c: 0.0 * c.x,
                  low=lambda th: np.where(near(th, 0) < 83.5, 0.46, 0.0))]  # open behind the face plate, which lifts
    sight = [(0.045, -0.115), (0.30, -0.095), (0.555, 0.0), (0.565, 0.030), (0.30, -0.045), (0.045, -0.062)]

    def face(c):
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        c.sight = K.sdf(a, z, sight)
        # breath holes down each cheek are the phases of the moon: full, half and thin
        c.hole = np.zeros_like(a)
        for x, q, bite in ((0.17, -0.235, 9.0), (0.235, -0.335, 0.034), (0.30, -0.435, 0.020)):
            c.hole = np.maximum(c.hole, smooth(0.040, 0.034, np.hypot(a - x, z - q)) * smooth(0.034, 0.040, np.hypot(a - x - bite, z - q)))
        return -0.035 * smooth(0.0, -0.01, c.sight) + ridge(c.sight - 0.018, 0.018, 0.014) - 0.02 * c.hole + border(c, 0.034, 0.02, 0.014, "bl")[0]
    parts += A.visor(limb("Face", [(-0.62, 0.66, 0.67), (-0.34, 0.71, 0.74), (-0.06, 0.725, 0.76), (0.20, 0.71, 0.735)], (-84, 84), 2.4, us=[-84, -60, -38, -18, 0, 18, 38, 60, 84], vs=5, tone=SI, relief=face, rims="btlr", thick=0.055,
                      bulge=lambda th, z: 0.09 * np.clip(1 - (near(th, 0) / 66) ** 2, 0, 1), low=lambda th: 0.26 * (near(th, 0) / 84) ** 2, layers=lambda c, h: [(np.maximum(smooth(0.0, -0.01, c.sight), c.hole), BLACK)]))
    parts.append(moon("BrowMoon", 0.09, 0.755, 0.825, 0, 84, 0.31, 0.44, n=2.6, us=13, thick=0.06, lean=(0.34, 0.36)))
    parts.append(moon("NapeMoon", -0.62, 0.75, 0.79, 180, 98, 0.46, 0.34, SI_DEEP, n=2.6, us=11))
    parts.append(disc("GemRim", (0, -0.835, 0.21), (0, -1, 0.0), 0.095, [(1, -0.03), (0.98, 0.03), (0.75, 0.04), (0, 0.0)], SI_DEEP, 12))
    parts.append(disc("Gem", (0, -0.845, 0.21), (0, -1, 0.0), 0.070, [(1, 0.0), (0.75, 0.04), (0, 0.058)], GEM, 10))
    return parts


def silver_torso():
    """A plain bright breast with one great crescent, moon rings behind it; crescents hung over each other below."""
    parts = I.coat(NIGHT)

    def breast(c):
        h = rings(c, c.x, c.y - 0.62, (0.66,), 0.014)
        rim, d = border(c, 0.034, 0.02, 0.014)
        c.ink = c.ink * smooth(0.05, 0.07, d)
        return h + rim
    parts.append(limb("Breast", [(-0.44, 0.98, 0.58), (-0.10, 1.0, 0.67), (0.34, 0.99, 0.69), (0.74, 0.93, 0.565)], (-68, 68), 4.6, us=[-68, -54, -38, -20, 0, 20, 38, 54, 68], vs=5, tone=SI, rims="btlr", thick=0.05,
                      low=lambda th: 0.20 * (near(th, 0) / 68) ** 2 - 0.12, high=lambda th: -0.10 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=breast, layers=INK))
    parts.append(moon("BreastMoon", -0.20, 0.99, 0.715, 0, 42, 0.36, 0.52, n=4.6, us=11, thick=0.06))
    parts.append(limb("Back", [(-0.44, 0.985, 0.575), (0.1, 1.0, 0.60), (0.64, 0.98, 0.575)], (112, 248), 5.5, us=[112, 134, 156, 180, 204, 226, 248], vs=3, tone=SI_DEEP, rims="btlr", thick=0.035, low=lambda th: 0.20 * (near(th, 180) / 68) ** 2 - 0.08,
                      relief=lambda c: inlaid(c, c.x, c.y - 0.58, 0.36) + border(c)[0], layers=INK))
    parts.append(disc("GemRim", (0, -0.735, 0.20), (0, -1, 0), 0.125, [(1, -0.04), (0.98, 0.03), (0.75, 0.04), (0, 0.0)], SI_DEEP, 12))
    parts.append(disc("Gem", (0, -0.745, 0.20), (0, -1, 0), 0.092, [(1, 0.0), (0.75, 0.045), (0, 0.065)], GEM, 12))
    for s in (-1, 1):
        path = [(s * 0.60, -0.585, 0.62), (s * 0.62, -0.50, 0.83), (s * 0.63, 0.0, 0.885), (s * 0.62, 0.50, 0.845), (s * 0.60, 0.585, 0.58)]
        parts.append(ribbon(f"Strap{s}", path, 0.20, SI_DEEP, across=(1, 0, 0), us=7, vs=2, thick=0.03, rims="bt", flip=True, relief=lambda c: border(c, 0.024, 0.014, 0.01, "bt")[0]))
    parts.append(limb("Belt", [(-0.82, 1.0, 0.63), (-0.70, 1.015, 0.655), (-0.56, 1.0, 0.60)], FULL, 5, us=HIPS, vs=3, tone=NIELLO, rims="bt", thick=0.05, relief=lambda c: border(c, 0.024, 0.016, 0.010, "bt")[0], layers=lambda c, h: [(smooth(0.03, 0.022, np.minimum(c.eb, c.et)), SI)]))
    # crescents hung from the belt by their horns: one on each hip, a broad one before and behind
    for name, centre, half, foot, out, tone in (("Hip1", 90, 46, -1.50, 0.03, SI_DEEP), ("Hip-1", -90, 46, -1.50, 0.03, SI_DEEP), ("Fore", 0, 56, -1.52, 0.07, SI), ("Hind", 180, 56, -1.46, 0.05, SI)):
        parts.append(moon(f"{name}Low", foot, 1.04 + out, 0.81 + out, centre, half, 0.44, 0.60, tone, n=5, us=9, thick=0.05))
        parts.append(moon(f"{name}High", foot + 0.42, 1.02 + out, 0.75 + out, centre, half * 0.9, 0.34, 0.34, tone, n=5, us=9, thick=0.05))
    # a moon dial: the phases still to come, on a chain
    parts.append(roll("DialCord", [(-0.62, -0.66, -0.64), (-0.64, -0.86, -0.72), (-0.64, -0.93, -0.86)], 0.016, SI_DEEP, sides=5))
    parts.append(disc("MoonDial", (-0.64, -0.945, -1.0), (0, -1, 0), 0.155, [(1, -0.03), (1, 0.025), (0.86, 0.035), (0.80, 0.015), (0, 0.015)], SI, 14,
                      layers=lambda c, h: [(smooth(0.80, 0.78, 1 - c.v) * (np.sin(c.u * 2 * math.pi) > 0), NIELLO)]))
    return parts


def silver_pauldron(left=False):
    """A smooth round moon over the shoulder, a crescent below it whose horns stand up before and behind."""
    rows = [(0.16, 0.665, 0.665), (0.40, 0.70, 0.695), (0.60, 0.62, 0.62), (0.75, 0.42, 0.42), (0.83, 0.18, 0.18), (0.845, 0.004, 0.004)]
    parts = [limb("Moon", rows, FULL, 2.8, us=17, vs=6, tone=SI, rims="b", thick=0.05, low=lambda th: 0.40 * A.window(th, -90, 38, 24), relief=lambda c: rings(c, c.P[..., 0] - 0.10, c.P[..., 1], (0.34,), 0.012) + border(c, sides="b")[0], layers=INK), coat_arm(NIGHT)]
    parts.append(moon("High", -0.08, 0.80, 0.785, 90, 96, 0.44, 0.56, SI, n=3.0, us=13, thick=0.055, lean=(0.34, 0.45)))
    if not left:
        parts.append(moon("Low", -0.32, 0.73, 0.72, 90, 96, 0.36, 0.34, SI_DEEP, n=3.4, us=11))
    return parts


def silver_bracer():
    def arm(c):
        x = near(heading(c), 90) / 57 * 0.6 * np.sign(c.P[..., 1])
        h = rings(c, x, c.y - 0.95, (0.46, 0.64), 0.010)
        rim, d = border(c, 0.034, 0.02, 0.014, "bt")
        c.ink = c.ink * smooth(0.05, 0.07, d)
        return h + rim
    parts = [limb("Arm", [(-0.50, 0.57, 0.57), (0.0, 0.60, 0.60), (0.40, 0.63, 0.63)], FULL, 5, us=BOX, vs=4, tone=SI, relief=arm, rims="t", thick=0.05, layers=INK)]
    parts.append(moon("Cop", 0.22, 0.70, 0.67, 90, 70, 0.30, 0.30, SI, n=4, us=9))
    return parts + [A.joint(NIGHT, ELBOW)]


def silver_glove():
    return [S.glove(NIGHT), limb("Cuff", [(0.02, 0.60, 0.60), (0.18, 0.64, 0.64), (0.32, 0.69, 0.69)], FULL, 5, us=BOX, vs=3, tone=SI, rims="tb", back=True, thick=0.035, relief=lambda c: border(c, 0.034, 0.02, 0.012, "tb")[0], layers=lambda c, h: [(smooth(0.012, 0.006, np.abs(c.et - 0.09)), NIELLO)]),
            moon("Back", -0.20, 0.60, 0.60, 90, 38, 0.17, 0.14, SI_DEEP, n=6, us=5, thick=0.035)]


def side_rings(c, z, radii, step, centre=90):
    """Moon rings round the outer side of a leg: they open outward, so the two legs never make one round shape."""
    return rings(c, near(heading(c), centre) / 57 * 0.6, c.P[..., 2] - z, radii, step)


def silver_cuisse():
    return [coat_leg(NIGHT), limb("Thigh", [(-0.42, 0.59, 0.605), (0.0, 0.59, 0.61), (0.30, 0.575, 0.585)], (-52, 76), 5.5, us=[-52, -45, -31, 0, 31, 45, 60, 76], vs=3, tone=SI, rims="btlr", thick=0.045,
                                  relief=lambda c: side_rings(c, 0.10, (0.50, 0.70), 0.012) + border(c)[0], layers=INK)]


def silver_greave():
    def shin(c):
        return side_rings(c, -0.62, (0.56, 0.78), 0.010, 116) + border(c, 0.034, 0.02, 0.014, "b")[0]
    parts = [limb("Greave", [(-0.60, 0.585, 0.59), (-0.15, 0.60, 0.62), (0.42, 0.58, 0.60)], FULL, 5.5, us=BOX, vs=4, tone=SI, relief=shin, rims="", layers=INK)]
    parts.append(S.poleyn("Knee", [(0.10, 0.60, 0.635), (0.50, 0.605, 0.655), (0.98, 0.59, 0.62)], "lancet", SI, n=4.5, edge=moon_knee, layers=INK))
    parts.append(moon("CalfMoon", -0.44, 0.625, 0.64, 116, 48, 0.36, 0.42, SI_DEEP, n=5.5, us=9))
    return parts + [A.joint(NIGHT, KNEE)]


def silver_boot():
    def steps(c):
        k = np.abs((c.P[..., 1] / 0.30) % 1 - 0.5) * 2
        c.ink = smooth(0.08, 0.04, 1 - k) * smooth(-0.05, -0.02, c.P[..., 2])
        return -0.010 * smooth(0.12, 0.0, 1 - k)
    return S.sole(SI, steps, lambda c, h: [(c.ink, NIELLO), (smooth(-0.078, -0.084, c.P[..., 2]), A.PITCH)], square=2.8)


# ===================================================================================== Gold
def rays(x, y, cx, cy, count=24, share=0.62, start=0.16):
    """Mask of straight rays round a point: gold sheet, the dark steel showing between."""
    r, a = np.hypot(x - cx, y - cy), np.arctan2(x - cx, y - cy)
    k = np.abs((a / (2 * math.pi) * count) % 1 - 0.5) * 2
    off = np.clip(share - k, -1, 1) * math.pi / count * r
    return smooth(-0.004, 0.006, off) * smooth(start - 0.006, start + 0.006, r), off, r


def sheet(c, mask, thick=0.022):
    c.gold = mask
    return thick * mask


def beads(along, d, pitch=0.062, r=0.024):
    """One row of beads; d = distance from the row's line."""
    k = (np.abs((along / pitch) % 1 - 0.5)) * pitch
    return 1.1 * np.sqrt(np.clip(r * r - k * k - d * d, 0, None))


def gilt(cx, cy, count=24, share=0.62, start=0.16, frame=0.075, sides="btlr"):
    """Gold rays from (cx, cy) inside a gold frame, on a dark steel plate."""
    def relief(c):
        m, off, r = rays(c.x, c.y, cx, cy * c.height, count, share, start)
        d = np.full_like(c.x, 9.0)
        for k, value in (("b", c.eb), ("t", c.et), ("l", c.es), ("r", c.es)):
            if k in sides:
                d = np.minimum(d, value)
        edge = smooth(frame + 0.004, frame - 0.004, d)
        c.gold = np.maximum(m * smooth(frame + 0.03, frame + 0.04, d), edge)
        return 0.024 * c.gold + 0.010 * m * np.clip(off / 0.05, 0, 1) - 0.010 * edge * smooth(0.02, 0.0, d)
    return dict(relief=relief, layers=lambda c, h: [(c.gold, GO)])


def gold_helm():
    """A calm gold mask on a dark steel helm, short straight rays standing round the brow."""
    rows = [(0.02, 0.695, 0.71), (0.36, 0.70, 0.72), (0.60, 0.61, 0.63), (0.76, 0.40, 0.42), (0.82, 0.004, 0.004)]

    def skull(c):
        p = c.P
        climb = np.hypot(p[..., 1] + 0.72, np.clip(p[..., 2] - 0.22, 0, 9))
        m, off, r = rays(p[..., 0], climb, 0, -0.05, 26, 0.60, 0.42)
        c.gold = m * smooth(0.02, 0.03, c.eb) * smooth(1.55, 1.50, r)
        return 0.022 * c.gold + 0.010 * m * np.clip(off / 0.05, 0, 1)
    parts = [limb("Skull", rows, FULL, 2.6, us=[-180, -156, -132, -108, -84, -60, -36, -14, 14, 36, 60, 84, 108, 132, 156, 180], vs=6, tone=UNDER, relief=skull, rims="", layers=lambda c, h: [(c.gold, GO)])]
    # the band of short rays: eleven straight blades laid flat, no taller than the skull
    for k in range(-5, 6):
        t = 17.0 * k
        tall = 0.30 if k % 2 == 0 else 0.19
        parts.append(lobe(f"Ray{k}", [(0.20, 0.735, 0.765), (0.20 + tall, 0.74, 0.765)], t, 8.4, "beam", GO, n=2.6, us=3, belly=0.02, thick=0.035, rims="tlr", relief=lambda c: 0.012 * np.clip(1 - np.abs(c.x) / 0.06, 0, 1)))
    parts.append(limb("Band", [(0.13, 0.735, 0.765), (0.185, 0.755, 0.785), (0.24, 0.735, 0.765)], FULL, 2.6, us=17, vs=3, tone=GO, rims="bt", thick=0.04, relief=lambda c: beads(c.x, c.y - c.height / 2)))
    sight = [(0.07, -0.055), (0.24, -0.095), (0.47, -0.05), (0.49, -0.02), (0.26, 0.0), (0.07, -0.02)]

    def mask(c):
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        c.eye = K.sdf(a, z, sight)
        nose = 0.05 * smooth(0.075, 0.02, a) * smooth(-0.34, -0.26, z)
        lips = np.minimum(line(a, z, [(0, -0.445), (0.17, -0.43)]), 9)
        brow = ridge(line(a, z, [(0.05, 0.02), (0.26, 0.055), (0.52, 0.0)]), 0.035, 0.022)
        return nose + brow + ridge(c.eye - 0.016, 0.014, 0.012) - 0.035 * smooth(0.0, -0.01, c.eye) - 0.016 * smooth(0.012, 0.0, lips) + ridge(lips - 0.028, 0.026, 0.007)
    parts += A.visor(limb("Mask", [(-0.61, 0.62, 0.66), (-0.36, 0.69, 0.735), (-0.06, 0.715, 0.755), (0.18, 0.705, 0.73)], (-64, 64), 2.5, us=[-64, -46, -28, -10, 0, 10, 28, 46, 64], vs=6, tone=GO, relief=mask, rims="btlr", thick=0.06,
                      bulge=lambda th, z: 0.07 * np.clip(1 - (near(th, 0) / 50) ** 2, 0, 1), low=lambda th: 0.14 * smooth(10, 64, near(th, 0)), layers=lambda c, h: [(smooth(0.0, -0.01, c.eye), BLACK)]))
    parts.append(limb("Nape", [(-0.60, 0.75, 0.78), (-0.3, 0.715, 0.735), (0.10, 0.69, 0.705)], (60, 300), 2.6, us=[60, 84, 108, 132, 156, 180, 204, 228, 252, 276, 300], vs=3, tone=UNDER, rims="blr", **gilt(0, 1.7, 44, 0.6, 0.3, 0.05, "b")))
    parts.append(disc("GemRim", (0, -0.815, 0.24), (0, -1, 0.05), 0.105, [(1, -0.03), (0.98, 0.03), (0.72, 0.04), (0, 0.0)], GO, 12))
    parts.append(disc("Gem", (0, -0.825, 0.24), (0, -1, 0.05), 0.075, [(1, 0.0), (0.75, 0.04), (0, 0.055)], GEM, 10))
    return parts


def gold_torso():
    """The sun on the breast: one disc, its rays running straight out to the edge of a dark steel plate."""
    parts = I.coat(IVORY)
    parts.append(limb("Breast", [(-0.46, 0.985, 0.60), (-0.10, 1.0, 0.665), (0.34, 0.99, 0.675), (0.74, 0.93, 0.565)], (-68, 68), 5, us=[-68, -54, -38, -20, 0, 20, 38, 54, 68], vs=5, tone=UNDER, rims="btlr", thick=0.05, high=lambda th: -0.09 * np.clip(1 - near(th, 0) / 40, 0, 1), **gilt(0, 0.52, 28, 0.60, 0.24)))
    parts.append(disc("Sun", (0, -0.70, 0.13), (0, -1, 0), 0.235, [(1, -0.04), (1, 0.03), (0.90, 0.045), (0.70, 0.035), (0.50, 0.055), (0, 0.02)], GO, 16, relief=lambda c: beads(c.u * 2 * math.pi * 0.19, (c.v - 0.36) * 0.20, 0.0597, 0.022)))
    parts.append(disc("Gem", (0, -0.735, 0.13), (0, -1, 0), 0.105, [(1, 0.0), (0.75, 0.045), (0, 0.06)], GEM, 12))
    parts.append(limb("Back", [(-0.46, 0.985, 0.575), (0.1, 1.0, 0.60), (0.64, 0.98, 0.575)], (112, 248), 5.5, us=[112, 134, 156, 180, 204, 226, 248], vs=3, tone=UNDER, rims="btlr", thick=0.035, **gilt(0, 0.5, 28, 0.60, 0.16)))
    for s in (-1, 1):
        path = [(s * 0.60, -0.585, 0.62), (s * 0.62, -0.50, 0.83), (s * 0.63, 0.0, 0.885), (s * 0.62, 0.50, 0.845), (s * 0.60, 0.585, 0.58)]
        parts.append(ribbon(f"Strap{s}", path, 0.20, GO, across=(1, 0, 0), us=7, vs=2, thick=0.03, rims="bt", flip=True, relief=lambda c: beads(c.x, c.y - c.height / 2)))
    parts.append(limb("Belt", [(-0.82, 1.0, 0.64), (-0.70, 1.02, 0.67), (-0.56, 1.0, 0.61)], FULL, 5, us=HIPS, vs=3, tone=GO, rims="bt", thick=0.05, relief=lambda c: beads(c.x, c.y - c.height / 2, 0.075, 0.029) + border(c, 0.024, 0.016, 0.010, "bt")[0]))
    # straight rays for a skirt, long and short in turn
    for k in range(18):
        centre = 20 * k
        long = k % 2 == 0
        foot = -1.52 if long else -1.32
        parts.append(lobe(f"Ray{k}", [(foot, 1.06, 0.82), (-1.1, 1.03, 0.75), (-0.72, 0.995, 0.64)] if long else [(foot, 1.03, 0.785), (-1.05, 1.01, 0.72), (-0.72, 0.985, 0.63)], centre, 9.6 if long else 10.5, "ray", GO if long else UNDER, us=2, thick=0.04, rims="blr",
                          relief=lambda c, long=long: border(c, 0.03, 0.018, 0.012, "blr")[0] + (0.014 * np.clip(1 - np.abs(c.x) / 0.10, 0, 1) if long else 0)))
    # a pocket sundial on its cord
    parts.append(roll("DialCord", [(-0.66, -0.66, -0.64), (-0.68, -0.84, -0.72), (-0.68, -0.90, -0.92)], 0.018, A.CORD, sides=5))
    parts.append(disc("Sundial", (-0.68, -0.915, -1.05), (0, -1, 0), 0.15, [(1, -0.03), (1, 0.025), (0.84, 0.03), (0.80, 0.015), (0, 0.015)], A.BRASS, 12, relief=lambda c: -0.008 * smooth(0.2, 0.1, np.abs((c.u * 12) % 1 - 0.5) * 2) * (c.v > 0.45) * (c.v < 0.85)))
    parts.append(shard_gnomon(-0.68, -0.93, -1.05))
    return parts


def shard_gnomon(x, y, z):
    return K.shard("Gnomon", (x, y, z - 0.07), (x, y - 0.015, z + 0.10), 0.035, A.BRASS, thick=0.05, vs=(0, 0.5, 1), blunt=0.3)


def gold_pauldron():
    """A small sun on the point of the shoulder and nine straight rays down from it."""
    parts = [limb("Cap", [(0.18, 0.70, 0.70), (0.46, 0.705, 0.70), (0.67, 0.58, 0.58), (0.79, 0.32, 0.32), (0.83, 0.004, 0.004)], FULL, 3.4, us=17, vs=5, tone=UNDER, rims="b", thick=0.045, low=lambda th: 0.36 * A.window(th, -90, 38, 24)), coat_arm(IVORY)]
    for k in range(9):
        t = -22 + 28 * k
        long = k % 2 == 0
        parts.append(lobe(f"Ray{k}", [(-0.16 if long else 0.02, 0.80, 0.79), (0.36, 0.755, 0.745), (0.64, 0.66, 0.655), (0.82, 0.30, 0.30)], t, 11.5, "ray", GO, n=3.4, us=3, belly=0.02, rims="btlr", thick=0.04, relief=lambda c: border(c, 0.03, 0.018, 0.012, "blr")[0] + 0.014 * np.clip(1 - np.abs(c.x) / 0.08, 0, 1)))
        parts[-1].vs = np.array([0, 0.45, 0.8, 1.0])
    parts.append(disc("Sun", (0.0, 0, 0.83), (0, 0, 1), 0.34, [(1, -0.05), (1, 0.03), (0.92, 0.05), (0.74, 0.055), (0.40, 0.085), (0, 0.10)], GO, 18, up=(0, 1, 0), relief=lambda c: beads(c.u * 2 * math.pi * 0.27, (c.v - 0.36) * 0.27, 0.0707, 0.027)))
    return parts


def gold_bracer():
    def arm(c):
        x = near(heading(c), 90) / 57 * 0.6 * np.sign(c.P[..., 1])
        m, off, r = rays(x, c.y, 0, -0.05, 34, 0.60 - 0.62 * smooth(48, 122, near(heading(c), 90)), 0.22)
        d = np.minimum(c.eb, c.et)
        edge = smooth(0.085, 0.077, d)
        c.gold = np.maximum(m * smooth(0.11, 0.12, d), edge)
        return 0.024 * c.gold + 0.010 * m * np.clip(off / 0.05, 0, 1) + beads(c.x, d - 0.045) * smooth(0.09, 0.08, d)
    parts = [limb("Arm", [(-0.50, 0.575, 0.575), (0.0, 0.605, 0.605), (0.42, 0.65, 0.65)], FULL, 5.5, us=BOX, vs=4, tone=UNDER, relief=arm, rims="t", thick=0.05, layers=lambda c, h: [(c.gold, GO)])]
    parts.append(disc("Cop", (0.66, 0, 0.44), (1, 0, 0), 0.25, [(1, -0.05), (1, 0.03), (0.86, 0.045), (0.6, 0.05), (0, 0.10)], GO, 14))
    return parts + [A.joint(IVORY, ELBOW)]


def gold_glove():
    return [S.glove(A.HIDE), limb("Cuff", [(0.02, 0.60, 0.60), (0.18, 0.64, 0.64), (0.32, 0.69, 0.69)], FULL, 5.5, us=BOX, vs=3, tone=GO, rims="tb", back=True, thick=0.035, relief=lambda c: beads(c.x, c.et - 0.06) + border(c, 0.024, 0.016, 0.010, "b")[0]),
            limb("Back", [(-0.16, 0.585, 0.585), (0.03, 0.60, 0.60)], (54, 126), 6, us=[54, 62, 90, 118, 126], vs=2, tone=UNDER, rims="btlr", thick=0.035, **gilt(0, 1.8, 60, 0.6, 0.1, 0.035))]


def gold_cuisse(count=44):
    return [coat_leg(IVORY), limb("Thigh", [(-0.42, 0.58, 0.60), (0.0, 0.59, 0.61), (0.30, 0.575, 0.585)], (-52, 76), 6, us=[-52, -45, -31, 0, 31, 45, 60, 76], vs=3, tone=UNDER, rims="btlr", thick=0.045, **gilt(0, -0.4, count, 0.6, 0.2, 0.06))]


def gold_greave(count=34):
    def shin(c):
        x = near(heading(c), 0) / 57 * 0.6 * np.sign(c.P[..., 0])
        m, off, r = rays(x, c.y, 0, 1.18, count, 0.60 - 0.62 * smooth(48, 125, near(heading(c), 0)), 0.3)
        rear = near(heading(c), 180) / 57 * 0.6
        edge = np.maximum(smooth(0.085, 0.077, c.eb), smooth(0.055, 0.047, np.abs(rear - 0.20)))
        c.gold = np.maximum(m * smooth(0.11, 0.12, c.eb), edge)
        return 0.024 * c.gold + 0.010 * m * np.clip(off / 0.05, 0, 1)
    parts = [limb("Greave", [(-0.60, 0.585, 0.59), (-0.15, 0.60, 0.62), (0.42, 0.58, 0.60)], FULL, 6, us=BOX, vs=4, tone=UNDER, relief=shin, rims="", layers=lambda c, h: [(c.gold, GO)])]
    parts.append(S.poleyn("Knee", [(0.06, 0.60, 0.635), (0.50, 0.605, 0.66), (1.0, 0.59, 0.62)], "lancet", GO, n=4.5, edge=lambda c: beams(c) + border(c, 0.034, 0.020, 0.014)[0], layers=lambda c, h: [(c.ink, UNDER)]))  # one ray per leg
    return parts + [A.joint(IVORY, KNEE)]


def gold_boot():
    toe = [(-0.02, 0.605, 0.46), (-0.36, 0.61, 0.43), (-0.68, 0.565, 0.345), (-0.88, 0.42, 0.24), (-0.965, 0.27, 0.10)]
    parts = S.sole(UNDER, lambda c: groove(np.abs((c.P[..., 1] + 0.1) % 0.30 - 0.15), 0.012, 0.010), lambda c, h: [(smooth(-0.078, -0.084, c.P[..., 2]), A.PITCH)])
    parts += A.shoe("Toe", GO, toe, lambda c: 0.012 * np.clip(1 - np.abs((c.u * 7) % 1 - 0.5) * 2.4, 0, 1) + border(c, 0.03, 0.018, 0.012, "b")[0], us=[0.06, 0.2, 0.36, 0.5, 0.64, 0.8, 0.94])
    parts[-1].rims, parts[-1].thick = "lrbt", 0.04
    return parts


# ===================================================================================== Platinum
def lattice(c, size=0.20, margin=0.08, sides="btlr"):
    """Diamond scales: low cushions with their lower point lifted, a fine dark line between them."""
    p, q = (c.x + c.y * 0.62) / size, (c.x - c.y * 0.62) / size
    a, b = np.abs(p - np.round(p)) * size * 0.85, np.abs(q - np.round(q)) * size * 0.85
    d = np.full_like(c.x, 9.0)
    for k, value in (("b", c.eb), ("t", c.et), ("l", c.es), ("r", c.es)):
        if k in sides:
            d = np.minimum(d, value)
    field = smooth(margin - 0.005, margin + 0.005, d)
    c.ink = np.maximum(smooth(0.011, 0.006, np.minimum(a, b)) * field, smooth(0.010, 0.005, np.abs(d - margin)))
    knot = np.hypot(a, b)
    pa, pb = np.abs(p - np.round(p)) * 2, np.abs(q - np.round(q)) * 2  # 0 on a line, 1 in the middle
    scale = 0.034 * np.sqrt(np.clip(pa * pb, 0, 1)) * (1.25 - 0.5 * ((p - np.floor(p)) - (q - np.floor(q)) + 1) / 2) * field
    return scale - 0.012 * c.ink + 0.010 * smooth(0.024, 0.008, knot) * field + 0.016 * smooth(margin * 0.55, margin * 0.35, d)


def laced(size=0.20, margin=0.08, sides="btlr"):
    return dict(relief=lambda c: lattice(c, size, margin, sides), layers=lambda c, h: [(c.ink, PL_LINE)])


def spine(c, height=0.02):
    return height * smooth(0.03, 0.0, np.abs(c.x))


def platinum_helm():
    """Tall and plain as a chapel: a satin skull, a pointed arch for a face, a lattice over the dark."""
    rows = [(-0.60, 0.70, 0.74), (-0.30, 0.71, 0.735), (0.14, 0.705, 0.725), (0.46, 0.65, 0.675), (0.70, 0.44, 0.46), (0.86, 0.10, 0.11), (0.875, 0.004, 0.004)]

    def skull(c):
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        front = near(heading(c), 0) < 85
        # a pointed arch: two circles struck from the far foot of each other
        c.arch = np.where(front, np.maximum(np.hypot(a + 0.42, np.clip(z + 0.12, 0, 9)) - 0.86, -0.50 - z), 9)
        p, q = (a + z * 0.62) / 0.17, (a - z * 0.62) / 0.17
        bars = np.minimum(np.abs(p - np.round(p)), np.abs(q - np.round(q))) * 0.17 * 0.85
        inside = smooth(0.0, -0.01, c.arch)
        c.bar = smooth(0.030, 0.024, bars) * inside
        c.dark = inside * (1 - c.bar)
        seam = np.minimum(np.abs(near(heading(c), 90) / 57 * 0.7), 9)
        c.ink = smooth(0.011, 0.006, np.abs(c.arch - 0.10)) * (z > -0.5)
        return -0.045 * c.dark + ridge(c.arch - 0.030, 0.036, 0.034) - 0.010 * c.ink - 0.010 * smooth(0.010, 0.0, seam) * (z < 0.5) + 0.016 * smooth(0.05, 0.03, c.eb)
    # the skull is cut open along the arch; the lattice in it is a plate of its own that lifts
    rise = lambda z: np.interp(z, [r[0] for r in rows], np.concatenate([[0], np.cumsum([math.dist((p[0], (p[1] + p[2]) / 2), (q[0], (q[1] + q[2]) / 2)) for p, q in zip(rows, rows[1:])])]))
    crown = lambda th: np.sqrt(np.clip(0.86 ** 2 - (0.74 * np.sin(np.radians(near(th, 0))) + 0.42) ** 2, 0, None)) - 0.12
    foot = lambda th: 0.10 * smooth(30, 90, near(th, 0)) - 0.08 * np.clip(1 - near(th, 180) / 60, 0, 1)
    swell = lambda th, z: 0.09 * np.clip(1 - near(th, 0) / 45, 0, 1) * smooth(0.65, 0.2, z)
    wall = lambda c: (skull(c), ridge(c.arch - 0.030, 0.036, 0.034) - 0.010 * c.ink + 0.016 * smooth(0.05, 0.03, c.eb) * (c.arch > 0.1))[1]
    parts = [limb("Skull", rows, FULL, 2.5, us=[-180, -150, -120, -92, -70, -50, -37, -36, -26, -14, 0, 14, 26, 36, 37, 50, 70, 92, 120, 150, 180], vs=8, tone=PL, relief=wall, rims="b", thick=0.055, layers=lambda c, h: [(c.ink, PL_LINE)],
                  bulge=swell, low=lambda th: np.where(near(th, 0) < 36.5, rise(crown(th)) - 0.01, foot(th)))]
    top = rise(rows[4][0])
    parts += A.visor(limb("Lattice", rows[:5], (-40, 40), 2.5, us=[-40, -36, -26, -14, 0, 14, 26, 36, 40], vs=6, tone=PL, relief=skull, rims="btlr", thick=0.05, layers=lambda c, h: [(c.dark, BLACK), (c.bar, PL_RIM), (c.ink, PL_LINE)],
                          bulge=lambda th, z: 0.022 + swell(th, z), low=foot, high=lambda th: rise(np.maximum(crown(th), -0.05) + 0.045) - top))
    parts.append(crest_band())
    # one stone held in four prongs at the point of the arch
    parts.append(disc("Gem", (0, -0.66, 0.60), (0, -1, 0.75), 0.078, [(1, 0.0), (0.72, 0.05), (0, 0.075)], GEM, 8))
    for a in (45, 135, 225, 315):
        r, lay = math.radians(a), math.atan(0.75)  # the prongs stand on the slope of the brow
        way = lambda k, out: (k * math.sin(r), -0.66 - out * math.cos(lay) + k * math.cos(r) * math.sin(lay), 0.60 + out * math.sin(lay) + k * math.cos(r) * math.cos(lay))
        parts.append(roll(f"Prong{a}", [way(0.105, -0.03), way(0.092, 0.045), way(0.045, 0.075)], 0.015, PL_RIM, sides=4))
    return parts


def crest_band():
    """A narrow raised band from the point of the arch over the crown to the nape."""
    def base(u, v):
        b = np.radians(46 + 128 * v)
        d = np.stack([0 * b, -np.cos(b), np.sin(b)], -1)
        k = (np.abs(d) ** 2.3).sum(-1) ** (-1 / 2.3)
        p = np.array([0, 0, 0.10]) + d * (k[..., None] * np.array([1, 0.76, 0.795]))
        p[..., 0] = (2 * u - 1) * np.interp(v, [0, 0.7, 1], [0.085, 0.085, 0.012])
        return p
    return K.surface("Crest", base, 3, 7, PL_RIM, relief=lambda c: 0.02 * smooth(0.05, 0.0, np.abs(c.x)), thick=0.05, rims="lrbt")


def platinum_torso():
    parts = I.coat(PLUM)
    parts.append(limb("Breast", [(-0.62, 0.99, 0.60), (-0.20, 1.0, 0.655), (0.32, 0.99, 0.66), (0.74, 0.93, 0.565)], (-68, 68), 5, us=[-68, -54, -38, -20, 0, 20, 38, 54, 68], vs=5, tone=PL, rims="btlr", thick=0.05,
                      low=lambda th: 0.62 * np.clip(near(th, 0) / 68, 0, 1) ** 1.5, high=lambda th: -0.08 * np.clip(1 - near(th, 0) / 40, 0, 1), bulge=lambda th, z: 0.05 * np.clip(1 - near(th, 0) / 30, 0, 1), **laced(0.215, 0.085)))
    parts.append(limb("Back", [(-0.50, 0.985, 0.575), (0.1, 1.0, 0.60), (0.64, 0.98, 0.575)], (112, 248), 5.5, us=[112, 134, 156, 180, 204, 226, 248], vs=3, tone=PL, rims="btlr", thick=0.035, low=lambda th: 0.40 * np.clip(near(th, 180) / 68, 0, 1) ** 1.5, **laced(0.215, 0.08)))
    parts.append(disc("GemRim", (0, -0.745, 0.30), (0, -1, 0.05), 0.125, [(1, -0.03), (0.98, 0.03), (0.74, 0.04), (0, 0.0)], PL_RIM, 4, edge=lambda a: 1 + 0.35 * (np.abs(np.cos(np.radians(a))) > 0.9)))
    parts.append(disc("Gem", (0, -0.76, 0.30), (0, -1, 0.05), 0.085, [(1, 0.0), (0.72, 0.045), (0, 0.06)], GEM, 4, edge=lambda a: 1 + 0.35 * (np.abs(np.cos(np.radians(a))) > 0.9)))
    for s in (-1, 1):
        path = [(s * 0.60, -0.585, 0.62), (s * 0.62, -0.50, 0.83), (s * 0.63, 0.0, 0.885), (s * 0.62, 0.50, 0.845), (s * 0.60, 0.585, 0.58)]
        parts.append(ribbon(f"Strap{s}", path, 0.20, PL_RIM, across=(1, 0, 0), us=7, vs=2, thick=0.03, rims="bt", flip=True, relief=lambda c: border(c, 0.024, 0.014, 0.01, "bt")[0]))
    parts.append(limb("Belt", [(-0.86, 1.0, 0.64), (-0.76, 1.015, 0.665), (-0.66, 1.0, 0.62)], FULL, 5, us=HIPS, vs=3, tone=PL_RIM, rims="bt", thick=0.05, relief=lambda c: border(c, 0.022, 0.014, 0.010, "bt")[0]))
    # long lancets hang between the folds: two before, one on each hip, two behind
    for centre, half, foot in ((25, 19, -1.72), (-25, 19, -1.72), (90, 24, -1.58), (-90, 24, -1.58), (155, 19, -1.66), (-155, 19, -1.66)):
        parts.append(lobe(f"Lancet{centre}", [(foot, 1.06, 0.83), (-1.2, 1.04, 0.775), (-0.76, 1.0, 0.65)], centre, half, "arch", PL, us=5, **laced(0.16, 0.06, "blr")))
    # a small book of hours, clasped, on two straps
    book = panel("Cover", (0, 0, 0), [(-0.20, 0.15, -0.055), (0.20, 0.15, -0.055)], BOOK, us=2, bow=0, thick=0.03, rims="btlr", relief=lambda c: border(c, 0.03, 0.014, 0.010)[0] + ridge(np.abs(c.x) + np.abs(c.y - c.height / 2) - 0.09, 0.014, 0.010))
    leaves = limb("Leaves", [(-0.18, 0.135, 0.05), (0.18, 0.135, 0.05)], FULL, 9, us=[-180, -112, -68, 68, 112, 180], vs=2, tone=IVORY, rims="bt", thick=0.05, relief=lambda c: 0.003 * np.sin(c.P[..., 1] * 260))
    parts += small([book, leaves], (0, 0.90, -0.98), 180)
    for s in (-1, 1):
        parts.append(ribbon(f"BookStrap{s}", [(s * 0.09, 0.665, -0.70), (s * 0.09, 0.83, -0.74), (s * 0.09, 0.975, -0.80), (s * 0.09, 0.985, -1.18)], 0.04, A.HIDE, across=(1, 0, 0), us=4, vs=2, rims="", flip=True))
    return parts


def platinum_pauldron(left=False):
    """Two steep pointed arches like roof slates, a sharp ridge over the shoulder."""
    def slate(name, rows, point, size):
        return limb(name, rows, (-46, 226), 3.6, us=[-46, -20, 8, 34, 62, 90, 118, 146, 172, 200, 226], vs=5, tone=PL, rims="btlr", thick=0.045,
                    low=lambda th: -point * np.clip(1 - near(th, 90) / 62, 0, 1) ** 1.2, bulge=lambda th, z: 0.06 * np.clip(1 - near(th, 90) / 40, 0, 1), **laced(size, 0.075, "blr"))
    parts = [coat_arm(PLUM)]
    if not left:
        parts.append(slate("Low", [(-0.02, 0.72, 0.72), (0.18, 0.70, 0.70), (0.36, 0.63, 0.63)], 0.34, 0.17))
    parts.append(slate("High", [(0.22, 0.76, 0.755), (0.48, 0.70, 0.70), (0.68, 0.50, 0.52), (0.80, 0.28, 0.34)], 0.36, 0.19))
    parts.append(limb("Crown", [(0.52, 0.62, 0.63), (0.70, 0.45, 0.47), (0.86, 0.10, 0.20), (0.875, 0.004, 0.004)], FULL, 3.0, us=17, vs=4, tone=PL_RIM, rims="b", thick=0.04, relief=lambda c: border(c, 0.03, 0.02, 0.014, "b")[0]))
    return parts


def platinum_bracer():
    def arm(c):
        c.x = near(heading(c), 90) / 57 * 0.6 * np.sign(c.P[..., 1])
        return lattice(c, 0.17, 0.085, "bt") + 0.016 * smooth(0.02, 0.0, np.abs(near(heading(c), -90) / 57 * 0.6))
    parts = [limb("Arm", [(-0.50, 0.57, 0.57), (0.0, 0.595, 0.595), (0.36, 0.62, 0.62)], FULL, 5.5, us=BOX, vs=4, tone=PL, relief=arm, rims="t", thick=0.05, high=lambda th: 0.36 * np.clip(1 - near(th, 90) / 48, 0, 1) ** 1.2, layers=lambda c, h: [(c.ink, PL_LINE)])]
    return parts + [A.joint(PLUM, ELBOW)]


def platinum_glove():
    return [S.glove(PLUM), limb("Cuff", [(0.02, 0.595, 0.595), (0.18, 0.625, 0.625), (0.30, 0.66, 0.66)], FULL, 5.5, us=BOX, vs=3, tone=PL_RIM, rims="tb", back=True, thick=0.035, relief=lambda c: border(c, 0.03, 0.018, 0.012, "tb")[0]),
            lobe("Back", [(-0.19, 0.59, 0.59), (0.05, 0.60, 0.60)], 90, 34, "arch", PL, us=5, thick=0.035, **laced(0.12, 0.035, "blr"))]


def platinum_cuisse():
    return [coat_leg(PLUM), lobe("Thigh", [(-0.46, 0.575, 0.60), (0.0, 0.585, 0.61), (0.32, 0.57, 0.585)], 6, 50, "arch", PL, n=5.5, us=[-44, -26, 6, 38, 56], belly=0.02, **laced(0.17, 0.06))]


def platinum_greave():
    def shin(c):
        c.x = near(heading(c), 0) / 57 * 0.6 * np.sign(c.P[..., 0])
        return lattice(c, 0.19, 0.08, "b") + 0.016 * smooth(0.02, 0.0, np.abs(near(heading(c), 180) / 57 * 0.6))
    parts = [limb("Greave", [(-0.60, 0.58, 0.585), (-0.15, 0.595, 0.615), (0.42, 0.575, 0.595)], FULL, 5.5, us=BOX, vs=4, tone=PL, relief=shin, rims="", layers=lambda c, h: [(c.ink, PL_LINE)])]
    parts.append(S.poleyn("Knee", [(1.0, 0.59, 0.62), (0.50, 0.605, 0.655), (0.10, 0.60, 0.635)], "lancet", PL, n=5, flip=True, edge=laced(0.15, 0.05)["relief"], layers=laced(0.15, 0.05)["layers"]))
    return parts + [A.joint(PLUM, KNEE)]


def platinum_boot():
    return S.sole(PL, lambda c: spine(c) * 0 + 0.018 * smooth(0.03, 0.0, np.abs(c.P[..., 0])) * smooth(0.1, 0.2, c.P[..., 2]) - 0.012 * smooth(0.012, 0.004, np.abs((c.P[..., 1] + 0.3 * np.abs(c.P[..., 0])) % 0.26 - 0.13)), lambda c, h: [(smooth(-0.078, -0.084, c.P[..., 2]), A.PITCH)], square=2.6)


# =====================================================================================
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
BUILDERS = {
    "Silver": dict(Helm=silver_helm, Torso=silver_torso, Pauldron=silver_pauldron, PauldronL=lambda: silver_pauldron(True), Bracer=silver_bracer, Glove=silver_glove, Cuisse=silver_cuisse, Greave=silver_greave, Boot=silver_boot),
    "Gold": dict(Helm=gold_helm, Torso=gold_torso, Pauldron=gold_pauldron, Bracer=gold_bracer, Glove=gold_glove, Cuisse=gold_cuisse, Greave=gold_greave, Boot=gold_boot),
    "Platinum": dict(Helm=platinum_helm, Torso=platinum_torso, Pauldron=platinum_pauldron, PauldronL=lambda: platinum_pauldron(True), Bracer=platinum_bracer, Glove=platinum_glove, Cuisse=platinum_cuisse, Greave=platinum_greave, Boot=platinum_boot),
}
DRAPES = {"Silver": [("ArmingSkirt", "#3A3A44"), ("ArmCloak", "#5A5C68")], "Gold": [("ArmingSkirt", "#E4D8BA")], "Platinum": [("ArmingSkirt", "#5E3E64"), ("ArmCloak", "#8A5E92")]}
HINGES = {"SilverHelm": A.hinge(0.12), "GoldHelm": A.hinge(0.12), "PlatinumHelm": A.hinge(0.15)}
_T = S.tables(BUILDERS)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
