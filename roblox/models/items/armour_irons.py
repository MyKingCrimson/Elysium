"""Iron and Cold Iron, worked in the plate kit (after the pilot three in armour_smith.py).

Purpose: Iron = drawn out under long flat hammer strokes, crossed bands and square rivets over a madder coat;
Cold Iron = never heated, cut in flat facets and filed straight, wedges and staples over a pale fleece-lined coat.
Dependencies: plate.py, armour_smith.py (cloth, joints, shoes, helpers).
Public API: ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math

import numpy as np

import armour_smith as A
import plate as K
from armour_smith import BLACK, BOX, ELBOW, FULL, GEM, HIPS, KNEE, WORKSHOP, border, heading, near, quilt, roped, stitches  # noqa: F401
from plate import Tone, disc, groove, limb, line, noise, panel, ribbon, ridge, roll, shard, smooth

IR = Tone("#66615E", "#EDE8E0", "#1C1917", rough=0.46, streak=0.0, mottle=0.14, edge=0.95)
IR_BAND = Tone("#393533", "#BDB7AE", "#0E0C0B", rough=0.46, streak=0.0, mottle=0.12, edge=0.9)
MADDER = Tone("#7C3A2C", "#B87A66", "#2C120D", rough=0.92, metal=0.0, streak=0.08, mottle=0.12, shine=0, edge=0.4)
BOARD = Tone("#6E5236", "#C9A878", "#3A2614", rough=0.8, metal=0.0, streak=0.14, mottle=0.14, shine=0.04, edge=0.6)
CI = Tone("#B2BBC2", "#F2F8FC", "#4C5862", rough=0.72, streak=0.0, mottle=0.05, shine=0.10)
CI_DEEP = Tone("#8D98A3", "#DDE9F4", "#38424C", rough=0.74, streak=0.0, mottle=0.06, shine=0.10)
BONE = Tone("#A9A08C", "#DAD2C0", "#4A4436", rough=0.94, metal=0.0, streak=0.08, mottle=0.10, shine=0, edge=0.4)
FLEECE = Tone("#CFC6B2", "#F2ECDE", "#6E6654", rough=0.97, metal=0.0, streak=0.0, mottle=0.12, shine=0, edge=0.5)
STRAP = A.HIDE


# ===================================================================================== shared
def rivet4(x, y, spots, r=0.032, height=0.024):
    """Square-headed rivets, hammered to a low point."""
    out = np.zeros_like(x)
    for cx, cy in spots:
        d = np.maximum(np.abs(x - cx), np.abs(y - cy)) / r
        out = np.maximum(out, height * np.clip((1 - d) * 2.2, 0, 1) * (1 - 0.25 * d))
    return out


def strap(d, width, height=0.020):
    """A flat iron band: square shoulders, d = distance from its middle line."""
    return height * smooth(width, width - 0.014, d) + groove(np.abs(d - width - 0.008), 0.012, 0.008)


def coat(tone, collar=True):
    """The arming coat's body, quilted."""
    core = [(-0.62, 1.0, 0.535), (-0.2, 1.01, 0.55), (0.3, 1.01, 0.56), (0.62, 1.005, 0.545), (0.80, 0.985, 0.52), (0.845, 0.82, 0.42), (0.85, 0.45, 0.25)]
    parts = [limb("Jack", core, FULL, 7, us=[-180, -149, -118, -90, -62, -31, 0, 31, 62, 90, 118, 149, 180], vs=6, tone=tone, relief=quilt, layers=stitches(tone), rims="")]
    if collar:
        parts.append(limb("CoatCollar", [(0.74, 0.70, 0.575), (0.82, 0.735, 0.60), (0.89, 0.66, 0.54), (0.88, 0.52, 0.42)], FULL, 3, us=17, vs=4, tone=tone, rims="", relief=lambda c: 0.012 * np.sqrt(np.abs(np.sin(c.u * math.pi * 22)))))
    return parts


def quilted_thigh(tone):
    return limb("Quilt", [(-0.58, 0.525, 0.525), (-0.40, 0.55, 0.55), (0.10, 0.55, 0.55), (0.50, 0.53, 0.53)], FULL, 6, us=BOX, vs=4, tone=tone, relief=quilt, layers=stitches(tone), rims="")


def drawn(c, seed=3, size=0.15, lay=0.0):
    """Long flat strokes of the hammer, all one way: level bands that rise and fall softly into each other, many
    times longer than wide, with no lines between them; lay = degrees they lean from upright."""
    q = math.radians(lay)
    x, y = c.x * math.cos(q) + c.y * math.sin(q), c.y * math.cos(q) - c.x * math.sin(q)
    n = noise(x / size, y / size / 7, 1.15, seed)
    return 0.013 * smooth(0.22, 0.78, n) + 0.004 * noise(x / size, y / size / 7, 2.6, seed + 1)


def iron_helm():
    """A banded pot under a broad brim, a barred iron face below it."""
    rows = [(0.08, 0.69, 0.705), (0.32, 0.70, 0.715), (0.54, 0.655, 0.675), (0.70, 0.53, 0.55), (0.80, 0.30, 0.31), (0.84, 0.003, 0.003)]

    def pot(c):
        x, y = c.P[..., 0], c.P[..., 1]
        d = np.minimum(np.abs(x), np.abs(y))
        c.band = smooth(0.094, 0.082, d)
        run = np.where(np.abs(x) < np.abs(y), x, y)
        nails = rivet4(run, c.y, [(0, k) for k in (0.18, 0.42, 0.66)], 0.036, 0.026)
        return drawn(c, 11) * (1 - c.band) + strap(d, 0.088, 0.024) + nails
    parts = [limb("Pot", rows, FULL, 2.7, us=[-180, -172, -135, -98, -90, -82, -45, -8, 0, 8, 45, 82, 90, 98, 135, 172, 180], vs=6, tone=IR, relief=pot, rims="", layers=lambda c, h: [(c.band, IR_BAND)])]
    parts.append(limb("Brim", [(-0.035, 0.835, 0.875), (0.02, 0.80, 0.83), (0.11, 0.725, 0.74), (0.175, 0.695, 0.71)], FULL, 2.7, us=21, vs=4, tone=IR, thick=0.04, rims="b", back=True,
                      relief=lambda c: 0.7 * drawn(c, 13, 0.16, 90) + border(c, 0.04, 0.024, 0.014, "b")[0]))
    sight = [(0.075, -0.185), (0.53, -0.155), (0.53, -0.085), (0.075, -0.110)]

    def face(c):
        a, z = np.abs(c.x), c.P[..., 2]
        c.sight = K.sdf(a, z, sight)
        cross = np.minimum(line(a, z, [(0.12, -0.53), (0.56, -0.25)]), line(a, z, [(0.12, -0.25), (0.56, -0.53)]))
        c.band = np.maximum(smooth(0.046, 0.036, cross), smooth(0.062, 0.052, a))
        nails = rivet4(a, z, [(0.34, -0.39), (0.0, -0.05), (0.0, -0.26), (0.0, -0.48)], 0.030, 0.024)
        return drawn(c, 17, 0.17) * (1 - c.band) + strap(cross, 0.041, 0.020) * smooth(0.03, 0.05, c.sight) + strap(a, 0.057, 0.030) + nails + border(c, sides="b")[0] - 0.03 * smooth(0.0, -0.01, c.sight) + ridge(c.sight - 0.014, 0.013, 0.010)
    fz = [(-0.60, 0.70, 0.70), (-0.36, 0.715, 0.745), (-0.12, 0.715, 0.755), (0.12, 0.70, 0.715)]
    parts += A.visor(limb("Face", fz, (-82, 82), 2.6, us=[-82, -62, -40, -18, 0, 18, 40, 62, 82], vs=5, tone=IR, relief=face, thick=0.05, rims="blr", low=lambda th: 0.10 * smooth(20, 80, near(th, 0)),
                      bulge=lambda th, z: 0.10 * np.clip(1 - near(th, 0) / 42, 0, 1), layers=lambda c, h: [(c.band, IR_BAND), (smooth(0.0, -0.01, c.sight), BLACK)]))
    parts.append(limb("Nape", [(-0.58, 0.745, 0.775), (-0.3, 0.71, 0.725), (0.10, 0.69, 0.705)], (74, 286), 2.7, us=9, vs=3, tone=IR, rims="b",
                      relief=lambda c: 0.8 * drawn(c, 19) + 0.020 * (1 - (c.y % 0.22) / 0.22) + rivet4(c.es, c.y, [(0.07, 0.10), (0.07, 0.32), (0.07, 0.54)])))
    parts.append(disc("GemRim", (0, -0.735, 0.24), (0, -1, 0.12), 0.095, [(1, -0.03), (1, 0.035), (0.70, 0.045), (0, 0.02)], IR_BAND, 4))
    parts.append(disc("Gem", (0, -0.745, 0.24), (0, -1, 0.12), 0.066, [(1, 0.03), (0.6, 0.055), (0, 0.06)], GEM, 4))
    return parts


def iron_torso():
    """Three hammered lames strapped over the chest with a saltire of iron, two rows of iron tabs below."""
    parts = coat(MADDER)
    lames = [((-0.42, 0.985, 0.60), (-0.22, 0.995, 0.645), (0.00, 0.99, 0.645)), ((-0.06, 1.0, 0.655), (0.12, 1.0, 0.685), (0.34, 0.99, 0.665)), ((0.28, 0.985, 0.675), (0.48, 0.975, 0.665), (0.72, 0.94, 0.575))]
    for i, rows in enumerate(lames):
        parts.append(limb(f"Lame{i}", list(rows), (-66, 66), 4.6, us=[-66, -52, -36, -18, 0, 18, 36, 52, 66], vs=3, tone=IR, thick=0.05, rims="btlr",
                          relief=lambda c, i=i: drawn(c, 23 + i, 0.24, 90) + border(c, 0.036, 0.022, 0.014, "b")[0] + rivet4(c.es, c.y, [(0.085, c.height * 0.5)], 0.036, 0.026)))
    for s in (-1, 1):
        path = [(s * 0.80, -0.575, 0.74), (s * 0.60, -0.685, 0.58), (s * 0.30, -0.735, 0.36), (0, -0.755 - 0.012 * (s > 0), 0.14), (-s * 0.32, -0.725, -0.10), (-s * 0.62, -0.680, -0.30), (-s * 0.76, -0.635, -0.41)]
        parts.append(ribbon(f"Saltire{s}", path[::s], 0.165, IR_BAND, across=(0.61, 0, -0.79 * s), us=9, bow=0.012, vs=3, thick=0.035, rims="btlr", flip=s < 0,
                            relief=lambda c: border(c, 0.022, 0.014, 0.008, "bt")[0] + rivet4((c.x + 0.14) % 0.28 - 0.14, c.y - c.height / 2, [(0, 0)], 0.034, 0.026)))
    parts.append(disc("GemRim", (0, -0.785, 0.14), (0, -1, 0), 0.20, [(1, -0.02), (1, 0.035), (0.78, 0.07), (0.56, 0.075), (0, 0.04)], IR_BAND, 4))
    parts.append(disc("Gem", (0, -0.825, 0.14), (0, -1, 0), 0.105, [(1, 0.02), (0.6, 0.055), (0, 0.06)], GEM, 4))

    def back(c):
        cross = np.minimum(line(c.x, c.y, [(-0.75, 0.05), (0.75, c.height - 0.05)]), line(c.x, c.y, [(0.75, 0.05), (-0.75, c.height - 0.05)]))
        c.band = smooth(0.078, 0.066, cross)
        return drawn(c, 31, 0.24, 90) * (1 - c.band) + strap(cross, 0.072, 0.018) + rivet4(c.x, c.y - c.height / 2, [(0, 0)], 0.06, 0.03) + border(c, 0.036, 0.022, 0.014)[0]
    parts.append(limb("Back", [(-0.40, 0.99, 0.575), (0.1, 1.0, 0.595), (0.62, 0.985, 0.575)], (114, 246), 6, us=[114, 135, 152, 180, 208, 225, 246], vs=4, tone=IR, relief=back, thick=0.035, layers=lambda c, h: [(c.band, IR_BAND)]))
    for s in (-1, 1):  # shoulder straps
        path = [(s * 0.62, -0.60, 0.62), (s * 0.63, -0.50, 0.83), (s * 0.63, 0.0, 0.885), (s * 0.62, 0.50, 0.845), (s * 0.60, 0.59, 0.56)]
        parts.append(ribbon(f"Strap{s}", path, 0.22, STRAP, across=(1, 0, 0), us=7, vs=2, thick=0.03, rims="bt", flip=True, relief=lambda c: groove(c.eb - 0.02, 0.008, 0.006) + groove(c.et - 0.02, 0.008, 0.006)))
    parts.append(tabs("TabsLow", -0.98, -1.42, 1.0, 1.0, 0.63, 0.71, 12, 41))
    parts.append(tabs("Tabs", -0.70, -1.10, 0.985, 1.0, 0.625, 0.705, 12, 43, 0.5))
    parts.append(limb("Belt", [(-0.80, 1.0, 0.66), (-0.70, 1.0, 0.685), (-0.58, 1.0, 0.64)], FULL, 5, us=HIPS, vs=3, tone=STRAP, rims="bt", thick=0.05,
                      relief=lambda c: border(c, 0.024, 0.014, 0.008, "bt")[0] + rivet4((c.x + 0.13) % 0.26 - 0.13, c.y - c.height / 2, [(0, 0)], 0.036, 0.024),
                      layers=lambda c, h: [(smooth(0.042, 0.036, np.maximum(np.abs((c.x + 0.13) % 0.26 - 0.13), np.abs(c.y - c.height / 2))), IR)]))
    parts.append(disc("Buckle", (0, -0.70, -0.69), (0, -1, 0), 0.20, [(1, -0.02), (1, 0.03), (0.74, 0.035), (0.70, 0.0), (0, 0.0)], IR, 4, layers=lambda c, h: [(smooth(0.055, 0.06, c.y), STRAP)]))
    # the watchman's tally, notched for every night stood: tied at the small of the back

    def notches(c):
        k = (c.x + 0.30) / 0.055
        stroke = np.abs(k % 1 - 0.5) * 0.055
        five = np.floor(k) % 6
        rows = np.abs((c.y - 0.035) % 0.115 - 0.05) < 0.034
        return -0.014 * smooth(0.012, 0.006, stroke) * (five < 5) * rows * smooth(0.03, 0.045, c.e)
    board = panel("Tally", (0, 0, 0), [(-0.14, 0.33, 0.0), (0.14, 0.33, 0.0)], BOARD, us=2, bow=0.0, relief=notches, thick=0.05, rims="btlr")
    parts.append(A.K.shifted(A.K.turned([board], 180), (0, 0.735, -0.69)))
    for s in (-1, 1):
        parts.append(ribbon(f"TallyTie{s}", [(s * 0.22, 0.69, -0.52), (s * 0.22, 0.765, -0.60), (s * 0.22, 0.765, -0.78), (s * 0.22, 0.70, -0.86)][::1], 0.05, A.CORD, across=(1, 0, 0), us=4, vs=2, rims="", flip=True, relief=lambda c: roped(c.y - c.height / 2, c.x, 0.03, 0.01, 0.05)))
    return parts


def tabs(name, z_top, z_low, a_top, a_low, b_top, b_low, count, seed, shift=0.0):
    """A row of square-cornered iron tabs riveted to a belt."""
    def cut(c):
        k = c.u * count + shift
        w = c.width / count
        c.gap = (0.5 - np.abs(k % 1 - 0.5)) * w
        c.k = ((k % 1) - 0.5) * w
        return np.where(c.gap > 0.014, drawn(c, seed, 0.18) + 0.008 * (np.floor(k) % 2), -0.045) + 0.010 * smooth(0.05, 0.03, np.abs(c.gap - 0.03)) + rivet4(c.k, c.y, [(0, c.height * 0.30)], 0.036, 0.026)
    return limb(name, [(z_low, a_low, b_low), ((z_top + z_low) / 2, (a_top + a_low) / 2, (b_top + b_low) / 2), (z_top, a_top, b_top)], FULL, 5, us=HIPS, vs=2, tone=IR, relief=cut, rims="b", thick=0.035,
                layers=lambda c, h: [(smooth(0.016, 0.010, c.gap), BLACK)])


def iron_pauldron():
    rows = [(0.10, 0.69, 0.69), (0.32, 0.725, 0.72), (0.52, 0.705, 0.70), (0.69, 0.58, 0.575), (0.80, 0.36, 0.36), (0.85, 0.003, 0.003)]

    def cap(c):
        x, y = c.P[..., 0], c.P[..., 1]
        d = np.minimum(np.abs(x - 0.02), np.abs(y))
        c.band = smooth(0.094, 0.082, d)
        run = np.where(np.abs(x - 0.02) < np.abs(y), x - 0.02, y)
        return drawn(c, 51, 0.22) * (1 - c.band) + strap(d, 0.088, 0.024) + rivet4(run, c.y, [(0, k) for k in (0.16, 0.42, 0.70)], 0.038, 0.028) + border(c, 0.045, 0.026, 0.016, "b")[0]
    parts = [limb("Cap", rows, FULL, 3.6, us=[-180, -170, -135, -100, -90, -60, -30, -8, 0, 8, 45, 82, 90, 98, 135, 172, 180], vs=6, tone=IR, relief=cap, rims="b", thick=0.05, low=lambda th: 0.53 * A.window(th, -90, 38, 24), layers=lambda c, h: [(c.band, IR_BAND)])]
    parts.append(A.coat_sleeve(MADDER, 0.575))
    for i in range(2):
        z, r = 0.20 - 0.19 * i, 0.655 - 0.022 * i
        parts.append(limb(f"Lame{i}", [(z - 0.25, r + 0.03, r + 0.03), (z - 0.05, r + 0.005, r), (z + 0.02, r - 0.03, r - 0.035)], (-40, 220), 4.4, us=[-40, -20, 8, 40, 66, 90, 114, 140, 172, 200, 220], vs=3, tone=IR, rims="blr", thick=0.035,
                          relief=lambda c, i=i: drawn(c, 55 + i, 0.18, 90) + border(c, 0.034, 0.02, 0.012, "b")[0] + rivet4((c.x + 0.21) % 0.42 - 0.21, c.y, [(0, 0.12)], 0.034, 0.024)))
    return parts


def splints(name, rows, span, us, count, seed, tone=MADDER, **kw):
    """Flat iron bars laid along the limb, the coat showing between them."""
    def bars(c):
        k = c.u * count
        w = c.width / count
        c.off = np.abs(k % 1 - 0.5) * w
        c.bar = smooth(w * 0.36 + 0.004, w * 0.36 - 0.004, c.off)
        return c.bar * (0.034 + drawn(c, seed, 0.16) - 0.012 * smooth(w * 0.24, w * 0.36, c.off)) + (1 - c.bar) * 0.0 + rivet4(((k % 1) - 0.5) * w, c.y, [(0, 0.10), (0, c.height - 0.10)], 0.030, 0.022)
    seam = Tone(tone.dark, tone.base, tone.dark, rough=0.95, metal=0, streak=0.06, mottle=0.1, shine=0, edge=0.2)
    return limb(name, rows, span, 6, us=us, vs=4, tone=IR, relief=bars, layers=lambda c, h: [(1 - c.bar, seam)], **kw)


def bandage(name, z, r, d, half=0.055, span=FULL, us=BOX):
    """A riveted iron hoop round a limb."""
    return limb(name, [(z - half, r, d), (z, r + 0.012, d + 0.012), (z + half, r, d)], span, 6, us=us, vs=2, tone=IR_BAND, rims="bt", thick=0.04,
                relief=lambda c: border(c, 0.018, 0.012, 0.007, "bt")[0] + rivet4((c.x + 0.17) % 0.34 - 0.17, c.y - c.height / 2, [(0, 0)], 0.030, 0.024))


def iron_bracer():
    parts = [splints("Splints", [(-0.50, 0.565, 0.565), (-0.10, 0.585, 0.585), (0.30, 0.605, 0.605), (0.42, 0.60, 0.60)], FULL, BOX, 16, 61, rims="t")]
    parts += [bandage("HoopLow", -0.36, 0.625, 0.625), bandage("HoopTop", 0.27, 0.655, 0.655)]
    parts.append(A.joint(MADDER, ELBOW))
    # a square elbow plate
    parts.append(limb("Cop", [(0.26, 0.66, 0.60), (0.40, 0.72, 0.62), (0.56, 0.66, 0.60)], (52, 128), 5, us=[52, 62, 90, 118, 128], vs=3, tone=IR, rims="btlr", thick=0.04, relief=lambda c: drawn(c, 65, 0.16) + border(c)[0] + rivet4(c.x, c.y - c.height / 2, [(0, 0)], 0.055, 0.035)))
    return parts


def iron_glove():
    parts = [limb("Glove", [(-0.205, 0.003, 0.003), (-0.195, 0.52, 0.52), (-0.12, 0.575, 0.575), (0.10, 0.57, 0.57)], FULL, 6, us=BOX, vs=4, tone=STRAP, rims="", relief=lambda c: A.fingers(c) + groove(c.P[..., 2] - 0.05, 0.010, 0.007))]
    parts.append(limb("Cuff", [(0.02, 0.60, 0.60), (0.16, 0.63, 0.63), (0.30, 0.69, 0.69)], FULL, 5, us=BOX, vs=3, tone=IR, rims="tb", back=True, thick=0.035, relief=lambda c: drawn(c, 71, 0.16) + border(c, 0.036, 0.02, 0.012, "t")[0] + rivet4((c.x + 0.2) % 0.4 - 0.2, c.y, [(0, 0.12)])))
    parts.append(limb("Back", [(-0.15, 0.585, 0.585), (0.02, 0.60, 0.60)], (56, 124), 6, us=[56, 62, 90, 118, 124], vs=2, tone=IR, rims="btlr", thick=0.035, relief=lambda c: drawn(c, 73, 0.14) + rivet4((c.x + 0.13) % 0.26 - 0.13, c.y - c.height / 2, [(0, 0)])))
    return parts


def iron_cuisse():
    plate = limb("Thigh", [(-0.34, 0.575, 0.585), (0.0, 0.59, 0.62), (0.26, 0.58, 0.60)], (-52, 66), 6, us=[-52, -45, -31, 0, 31, 45, 66], vs=3, tone=IR, rims="btlr", thick=0.045, relief=lambda c: drawn(c, 75, 0.22) + border(c, 0.036, 0.022, 0.013)[0] + rivet4(c.es, c.y, [(0.085, 0.10), (0.085, c.height - 0.10)]))
    return [quilted_thigh(MADDER), plate, limb("Strap", [(-0.10, 0.565, 0.565), (0.02, 0.565, 0.565)], (62, 310), 7, us=7, vs=2, tone=STRAP, rims="", relief=lambda c: groove(c.eb - 0.014, 0.008, 0.005) + groove(c.et - 0.014, 0.008, 0.005))]


def iron_greave():
    parts = [splints("Splints", [(-0.60, 0.58, 0.585), (-0.2, 0.595, 0.605), (0.20, 0.60, 0.62), (0.44, 0.58, 0.59)], FULL, BOX, 16, 81, rims="")]
    parts += [bandage("HoopLow", -0.42, 0.635, 0.645), bandage("HoopTop", 0.20, 0.655, 0.67)]

    def cop(c):
        x, y = c.x, c.y - c.height / 2
        cross = np.minimum(line(x, y, [(-0.40, -0.26), (0.40, 0.26)]), line(x, y, [(-0.40, 0.26), (0.40, -0.26)]))
        c.band = smooth(0.058, 0.048, cross)
        return drawn(c, 85, 0.18) * (1 - c.band) + strap(cross, 0.052, 0.018) + rivet4(x, y, [(0, 0)], 0.075, 0.045) + rivet4(np.abs(x), np.abs(y), [(0.30, 0.195)], 0.030, 0.022) + border(c, 0.034, 0.02, 0.013)[0]
    parts.append(limb("Knee", [(0.32, 0.605, 0.66), (0.56, 0.62, 0.745), (0.84, 0.60, 0.665)], (-58, 58), 6, us=[-58, -45, -31, 0, 31, 45, 58], vs=4, tone=IR, rims="btlr", thick=0.05, relief=cop, layers=lambda c, h: [(c.band, IR_BAND)]))
    parts.append(A.joint(MADDER, KNEE))
    return parts


def iron_boot():
    parts = [A.shoe("Boot", STRAP, A.BOOT, lambda c: groove(c.P[..., 2] + 0.075, 0.016, 0.012) + groove(np.abs((c.P[..., 1] + 0.1) % 0.30 - 0.15), 0.012, 0.008), us=A.ARCH, closed=True)]
    toe = [(-0.02, 0.605, 0.46), (-0.36, 0.61, 0.43), (-0.68, 0.565, 0.345), (-0.88, 0.42, 0.24), (-0.965, 0.27, 0.10)]
    parts += A.shoe("Toe", IR, toe, lambda c: drawn(c, 91, 0.18, 90) + border(c, 0.036, 0.022, 0.014, "b")[0] + rivet4((c.x + 0.16) % 0.32 - 0.16, c.y, [(0, 0.10)]), us=[0.06, 0.2, 0.36, 0.5, 0.64, 0.8, 0.94])
    parts[-1].rims, parts[-1].thick = "lrbt", 0.04
    return parts


# ===================================================================================== Cold Iron
def cut(surf):
    """Turns a curved plate into flat faces: straight between its stations, both ways."""
    us, vs, grid = surf.us, surf.vs, surf.base(*np.meshgrid(surf.us, surf.vs, indexing="ij"))

    def base(u, v):
        i, j = np.clip(np.searchsorted(us, u, "right") - 1, 0, len(us) - 2), np.clip(np.searchsorted(vs, v, "right") - 1, 0, len(vs) - 2)
        s, t = ((u - us[i]) / (us[i + 1] - us[i]))[..., None], ((v - vs[j]) / (vs[j + 1] - vs[j]))[..., None]
        return (grid[i, j] * (1 - s) + grid[i + 1, j] * s) * (1 - t) + (grid[i, j + 1] * (1 - s) + grid[i + 1, j + 1] * s) * t
    surf.base = base
    return surf


def filed(c, seed=1, lay=20):
    """Short straight touches of the file, faint, all one way."""
    q = math.radians(lay)
    t, along = c.y * math.cos(q) + c.x * math.sin(q), c.x * math.cos(q) - c.y * math.sin(q)
    touch = np.random.default_rng(seed).random((64, 64))
    row = np.floor(t / 0.030).astype(int)
    a = along / 0.15 + touch[row % 64, 0]
    cut_here = touch[row % 64, np.floor(a).astype(int) % 64] > 0.80
    return -0.0005 * cut_here * smooth(0.0, 0.10, np.minimum(a % 1, 1 - a % 1)) * smooth(0.5, 0.25, np.abs(t / 0.030 % 1 - 0.5))


def chevrons(x, y, pitch=0.22, rise=0.55, width=0.013, depth=0.016):
    """V cuts stepping up the plate, each with a sharp lit lip; x = 0 is the point."""
    k = (y - np.abs(x) * rise) % pitch
    d = np.minimum(k, pitch - k)
    return groove(d, width, depth) + 0.010 * smooth(0.05, 0.0, k) * smooth(0.0, width, k)


def bevel(c, width=0.05, height=0.014, sides="btlr"):
    """A flat filed edge in place of a rolled one."""
    d = np.full_like(c.x, 9.0)
    for key, value in (("b", c.eb), ("t", c.et), ("l", c.es), ("r", c.es)):
        if key in sides:
            d = np.minimum(d, value)
    return -height * np.clip(1 - d / width, 0, 1) + groove(d - width, 0.010, 0.006)


def staple(name, at, out, tone=CI_DEEP, wide=0.13, up=(0, 0, 1)):
    """A square staple driven over a joint."""
    o, w = np.array(out, float) / np.linalg.norm(out), np.array(up, float)
    s = np.cross(o, w)
    p = np.array(at, float)
    return ribbon(name, [tuple(p - s * wide - o * 0.03), tuple(p - s * wide + o * 0.045), tuple(p + s * wide + o * 0.045), tuple(p + s * wide - o * 0.03)], 0.055, tone, across=tuple(w), us=[0, 0.22, 0.78, 1], vs=2, thick=0.03, rims="bt", relief=lambda c: bevel(c, 0.016, 0.006, "bt"), flip=True)


def fleece(name, rows, span=FULL, n=3.0, us=17, **kw):
    curl = lambda c: 0.030 * K.cells(c.x, c.y, 0.085, 5)[0] * -1 + 0.03 + 0.012 * noise(c.x, c.y, 14, 9)
    return limb(name, rows, span, n, us=us, vs=len(rows), tone=FLEECE, relief=curl, rims="", **kw)


SIDES8 = [-180, -146, -112, -78, -45, -22, 0, 22, 45, 78, 112, 146, 180]


def coldiron_helm():
    """Cut like a wedge: a flat-faced skull, a brow of two chevrons, a prow for a face and a narrow V for sight."""
    rows = [(0.06, 0.70, 0.715), (0.36, 0.71, 0.73), (0.62, 0.60, 0.63), (0.80, 0.34, 0.38), (0.86, 0.004, 0.004)]

    def skull(c):
        th = heading(c)
        x = near(th, 0) / 57 * 0.72 * np.sign(np.sin(np.radians(th)))
        brow = groove(np.minimum(np.abs(c.y - 0.16 - np.abs(x) * 0.34), np.abs(c.y - 0.30 - np.abs(x) * 0.34)), 0.014, 0.018) * smooth(100, 90, near(th, 0))
        return filed(c, 3, 90) + brow + bevel(c, 0.05, 0.012, "b")
    parts = [cut(limb("Skull", rows, FULL, 2.6, us=SIDES8, vs=len(rows), tone=CI, relief=skull, rims="", bulge=lambda th, z: 0.06 * np.clip(1 - np.minimum(near(th, 0), near(th, 180)) / 22, 0, 1)))]
    slit = [(0.045, -0.105), (0.54, 0.030), (0.555, 0.085), (0.045, -0.035)]

    def prow(c):
        a, z = np.abs(c.x), c.P[..., 2]
        c.slit = K.sdf(a, z, slit)
        cheek = groove(np.minimum(line(a, z, [(0.06, -0.52), (0.50, -0.16)]), line(a, z, [(0.06, -0.40), (0.36, -0.155)])), 0.013, 0.016)
        return filed(c, 5, 60) + cheek + 0.010 * smooth(0.036, 0.0, c.slit) - 0.035 * smooth(0.0, -0.01, c.slit) + bevel(c, 0.04, 0.012, "b")
    face = [(-0.62, 0.69, 0.70), (-0.34, 0.72, 0.745), (-0.05, 0.72, 0.755), (0.16, 0.715, 0.73)]
    deep = K.PchipInterpolator([-0.62, -0.34, -0.05, 0.16], [0.10, 0.24, 0.25, 0.10])
    parts += A.visor(cut(limb("Prow", face, (-82, 82), 2.6, us=[-82, -45, 0, 45, 82], vs=4, tone=CI, relief=prow, thick=0.055, rims="btlr", bulge=lambda th, z: deep(z) * np.clip(1 - near(th, 0) / 45, 0, 1),
                          low=lambda th: 0.16 * smooth(0, 82, near(th, 0)), layers=lambda c, h: [(smooth(0.0, -0.01, c.slit), BLACK)])))
    parts.append(cut(limb("Tail", [(-0.52, 0.80, 0.86), (-0.24, 0.735, 0.765), (0.14, 0.70, 0.715)], (76, 284), 2.6, us=[76, 112, 146, 180, 214, 248, 284], vs=3, tone=CI, rims="blr", thick=0.045,
                          relief=lambda c: filed(c, 7, 0) + groove(np.abs(c.y - 0.24 - np.abs(c.x) * 0.16), 0.014, 0.016) + bevel(c, 0.05, 0.012, "b"), low=lambda th: 0.13 * smooth(0, 100, near(th, 180)))))
    for s in (-1, 1):
        parts.append(staple(f"Staple{s}", (s * 0.715, -0.10, 0.10), (s, -0.1, 0), up=(0, 0, 1)))
    parts.append(disc("GemRim", (0, -0.80, 0.27), (0, -1, 0.2), 0.085, [(1, -0.03), (0.98, 0.03), (0.70, 0.04), (0, 0.02)], CI_DEEP, 4, edge=lambda a: 1 + 0.35 * (np.abs(np.cos(np.radians(a))) > 0.9)))
    parts.append(disc("Gem", (0, -0.81, 0.27), (0, -1, 0.2), 0.058, [(1, 0.03), (0, 0.06)], GEM, 4, edge=lambda a: 1 + 0.35 * (np.abs(np.cos(np.radians(a))) > 0.9)))
    return parts


def coldiron_torso():
    """A keeled breastplate cut with chevrons, pointed lames below it, fleece at the neck."""
    parts = coat(BONE, collar=False)
    # a thick roll of fleece round the neck, thin under the chin where a long beard hangs
    parts.append(fleece("Fleece", [(0.64, 0.90, 0.60), (0.72, 1.03, 0.74), (0.84, 1.04, 0.76), (0.94, 0.90, 0.64), (0.92, 0.55, 0.42)], n=3.6, us=21, bulge=lambda th, z: -0.17 * np.clip(1.7 - near(th, 0) / 40, 0, 1)))

    def breast(c):
        a = np.abs(c.x)
        field = smooth(0.50, 0.47, a) * smooth(0.10, 0.14, c.eb) * smooth(0.09, 0.12, c.et)
        return filed(c, 9, 15) + chevrons(c.x, c.y, 0.235, 0.62) * field + groove(a - 0.52, 0.014, 0.014) + bevel(c, 0.055, 0.016)
    keel = lambda th, z: 0.10 * np.clip(1 - near(th, 0) / 34, 0, 1) * smooth(0.80, 0.45, z)
    parts.append(cut(limb("Breast", [(-0.40, 0.98, 0.60), (-0.05, 1.0, 0.655), (0.34, 0.995, 0.665), (0.74, 0.93, 0.565)], (-66, 66), 4.6, us=[-66, -50, -34, 0, 34, 50, 66], vs=4, tone=CI, relief=breast, thick=0.055, rims="btlr", bulge=keel,
                          low=lambda th: -0.16 * np.clip(1 - near(th, 0) / 40, 0, 1), high=lambda th: -0.10 * np.clip(1 - near(th, 0) / 34, 0, 1))))
    parts.append(cut(limb("Back", [(-0.40, 0.99, 0.575), (0.1, 1.0, 0.60), (0.62, 0.985, 0.575)], (114, 246), 6, us=[114, 135, 152, 180, 208, 225, 246], vs=3, tone=CI, thick=0.035,
                          relief=lambda c: filed(c, 11, 15) + chevrons(c.x, c.y, 0.30, 0.5) * smooth(0.10, 0.14, c.e) + bevel(c, 0.05, 0.014))))
    for i, (z, d) in enumerate(((-0.92, 0.70), (-0.70, 0.665))):  # the lower lame first
        parts.append(cut(limb(f"Fauld{i}", [(z - 0.24, 1.0, d + 0.045), (z, 1.0, d + 0.01), (z + 0.10, 0.99, d - 0.05)], FULL, 5, us=HIPS, vs=3, tone=CI if i else CI_DEEP, rims="b", thick=0.04,
                              relief=lambda c: filed(c, 13, 0) + bevel(c, 0.045, 0.014, "b"), low=lambda th: -0.20 * np.clip(1 - near(th, 0) / 40, 0, 1) - 0.12 * np.clip(1 - near(th, 180) / 30, 0, 1))))
    # one great wedge from hip to hip, its point between the knees
    parts.append(panel("Wedge", (0, -0.82, -1.70), [(0.0, 0.06, -0.06), (0.46, 0.52, -0.04), (0.74, 0.80, 0.0), (0.92, 0.84, 0.05)], CI, us=[0, 0.25, 0.5, 0.75, 1], bow=0.0, keel=0.12, thick=0.055, rims="btlr",
                       relief=lambda c: filed(c, 15, 15) + chevrons(c.x, c.y, 0.20, 0.62) * smooth(0.07, 0.10, c.e) + bevel(c, 0.045, 0.014)))
    for s in (-1, 1):
        parts.append(staple(f"HipStaple{s}", (s * 0.50, -0.845, -0.86), (0, -1, 0), wide=0.11))
        parts.append(staple(f"SideStaple{s}", (s * 0.93, -0.50, 0.20), (s * 0.8, -0.6, 0), wide=0.12))
        path = [(s * 0.62, -0.585, 0.64), (s * 0.63, -0.50, 0.83), (s * 0.63, 0.0, 0.885), (s * 0.62, 0.50, 0.845), (s * 0.60, 0.59, 0.56)]
        parts.append(ribbon(f"Strap{s}", path, 0.20, CI_DEEP, across=(1, 0, 0), us=7, vs=2, thick=0.035, rims="bt", flip=True, relief=lambda c: filed(c, 17, 90) + bevel(c, 0.03, 0.010, "bt")))
    parts.append(disc("GemRim", (0, -0.743, 0.36), (0, -1, 0.12), 0.135, [(1, -0.04), (0.98, 0.035), (0.70, 0.05), (0, 0.02)], CI_DEEP, 4, edge=lambda a: 1 + 0.4 * (np.abs(np.cos(np.radians(a))) > 0.9)))
    parts.append(disc("Gem", (0, -0.753, 0.36), (0, -1, 0.12), 0.092, [(1, 0.03), (0, 0.075)], GEM, 4, edge=lambda a: 1 + 0.4 * (np.abs(np.cos(np.radians(a))) > 0.9)))
    # three ward nails on a cord at the hip: cold iron keeps the unquiet off the road
    parts.append(roll("NailCord", [(-0.62, -0.68, -0.50), (-0.80, -0.84, -0.60), (-0.98, -0.70, -0.50)], 0.022, A.CORD, sides=5))
    for k in range(3):
        x = -0.68 - 0.115 * k
        parts.append(shard(f"Nail{k}", (x, -0.87, -0.565), (x - 0.03 * (k - 1), -0.93, -1.20 + 0.07 * abs(k - 1)), 0.092, CI, thick=0.07, belly=0.15, vs=(0, 0.12, 0.6, 1), blunt=0.12))
    return parts


CAP8 = [-180, -135, -112, -90, -68, -45, 0, 45, 90, 135, 180]


def coldiron_pauldron():
    rows = [(0.10, 0.70, 0.70), (0.42, 0.745, 0.72), (0.70, 0.56, 0.56), (0.84, 0.10, 0.22), (0.845, 0.004, 0.004)]

    def cap(c):
        out = np.where(np.abs(heading(c)) < 180, c.P[..., 1], 0)
        face = smooth(75, 60, near(heading(c), 90))
        return filed(c, 21, 20) + chevrons(out, -c.y, 0.20, 0.6) * face * smooth(0.08, 0.12, c.eb) * smooth(0.10, 0.2, c.et) + bevel(c, 0.05, 0.015, "b")
    parts = [cut(limb("Cap", rows, FULL, 3.0, us=CAP8, vs=[0, 0.30, 0.60, 0.97, 1], tone=CI, relief=cap, rims="b", thick=0.05, low=lambda th: 0.53 * A.window(th, -90, 38, 24), bulge=lambda th, z: 0.06 * np.clip(1 - near(th, 90) / 45, 0, 1)))]
    parts.append(A.coat_sleeve(BONE, 0.575))
    for i in range(2):
        z, r = 0.20 - 0.17 * i, 0.665 - 0.02 * i
        parts.append(cut(limb(f"Lame{i}", [(z - 0.22, r + 0.035, r + 0.03), (z, r - 0.02, r - 0.025)], (-40, 220), 3.6, us=[-40, 0, 45, 90, 135, 180, 220], vs=2, tone=CI_DEEP if i == 0 else CI, rims="blr", thick=0.035,
                              relief=lambda c, i=i: filed(c, 23 + i, 0) + bevel(c, 0.04, 0.012, "b"), low=lambda th: -0.13 * np.clip(1 - near(th, 90) / 45, 0, 1), bulge=lambda th, z: 0.03 * np.clip(1 - near(th, 90) / 45, 0, 1))))
    return parts


ARM8 = [-180, -135, -90, -45, 0, 45, 90, 135, 180]


def coldiron_bracer():
    def arm(c):
        side = c.P[..., 1]
        return filed(c, 25, 10) + chevrons(side, -c.y, 0.20, 0.7) * smooth(66, 54, near(heading(c), 90)) * smooth(0.08, 0.11, c.eb) * smooth(0.2, 0.24, c.et) + groove(near(heading(c), -90) / 57 * 0.58, 0.012, 0.010) + bevel(c, 0.045, 0.013, "b")
    ridge_out = lambda th, z: 0.05 * np.clip(1 - near(th, 90) / 45, 0, 1)
    parts = [cut(limb("Vambrace", [(-0.50, 0.565, 0.565), (0.0, 0.60, 0.60), (0.40, 0.605, 0.605)], FULL, 5, us=ARM8, vs=3, tone=CI, relief=arm, rims="t", bulge=ridge_out))]
    parts.append(cut(limb("Cop", [(0.20, 0.65, 0.62), (0.42, 0.74, 0.66), (0.64, 0.62, 0.60)], (30, 150), 4, us=[30, 45, 90, 135, 150], vs=3, tone=CI_DEEP, rims="btlr", thick=0.045, bulge=lambda th, z: 0.09 * np.clip(1 - near(th, 90) / 45, 0, 1),
                          relief=lambda c: filed(c, 27, 0) + bevel(c, 0.036, 0.012) + groove(np.abs(c.x) - 0.19, 0.012, 0.010))))
    parts.append(A.joint(BONE, ELBOW))
    return parts


def coldiron_glove():
    parts = [cut(limb("Cuff", [(0.0, 0.61, 0.61), (0.28, 0.66, 0.66), (0.44, 0.73, 0.73)], FULL, 4.4, us=ARM8, vs=3, tone=CI, relief=lambda c: filed(c, 29, 90) + bevel(c, 0.045, 0.013, "tb"), rims="tb", back=True, thick=0.035, high=lambda th: 0.13 * np.clip(1 - near(th, 90) / 45, 0, 1)))]
    parts.append(limb("Glove", [(-0.205, 0.003, 0.003), (-0.195, 0.52, 0.52), (-0.12, 0.575, 0.575), (0.10, 0.57, 0.57)], FULL, 6, us=BOX, vs=4, tone=A.PITCH, rims="", relief=A.fingers))
    parts.append(cut(limb("Back", [(-0.16, 0.585, 0.585), (0.03, 0.60, 0.60)], (52, 128), 6, us=[52, 62, 90, 118, 128], vs=2, tone=CI_DEEP, rims="btlr", thick=0.035, relief=lambda c: filed(c, 31, 0) + bevel(c, 0.03, 0.010), bulge=lambda th, z: 0.03 * np.clip(1 - near(th, 90) / 28, 0, 1))))
    return parts


KEEL = lambda k: (lambda th, z: k * np.clip(1 - near(th, 0) / 45, 0, 1))


def coldiron_cuisse():
    plate = cut(limb("Thigh", [(-0.40, 0.575, 0.585), (0.0, 0.59, 0.60), (0.30, 0.575, 0.585)], (-52, 80), 6, us=[-52, -45, 0, 45, 80], vs=3, tone=CI, rims="btlr", thick=0.045, bulge=KEEL(0.07), relief=lambda c: filed(c, 33, 15) + bevel(c, 0.045, 0.013),
                     high=lambda th: 0.10 * np.clip(1 - near(th, 0) / 45, 0, 1)))
    return [quilted_thigh(BONE), plate, limb("Strap", [(-0.10, 0.565, 0.565), (0.02, 0.565, 0.565)], (76, 310), 7, us=7, vs=2, tone=A.PITCH, rims="", relief=lambda c: groove(c.eb - 0.014, 0.008, 0.005) + groove(c.et - 0.014, 0.008, 0.005))]


def coldiron_greave():
    def shin(c):
        field = smooth(0.36, 0.33, np.abs(c.x)) * smooth(0.10, 0.13, c.eb) * smooth(0.12, 0.15, c.et)
        rear = near(heading(c), 180) / 57 * 0.6
        return filed(c, 35, 15) + chevrons(c.x, -c.y, 0.21, 0.6) * field + groove(np.abs(c.x) - 0.40, 0.013, 0.013) * smooth(100, 95, near(heading(c), 0)) + groove(rear, 0.013, 0.012) + groove(rear - 0.26, 0.012, 0.010) + bevel(c, 0.05, 0.014, "bt")
    parts = [cut(limb("Greave", [(-0.60, 0.60, 0.61), (-0.10, 0.60, 0.61), (0.42, 0.585, 0.595)], FULL, 6, us=[-180, -145, -121, -90, -45, 0, 45, 90, 121, 145, 180], vs=3, tone=CI, relief=shin, rims="", bulge=KEEL(0.10)))]
    parts.append(cut(limb("Knee", [(0.32, 0.605, 0.63), (0.58, 0.63, 0.68), (0.86, 0.60, 0.62)], (-74, 74), 5, us=[-74, -45, 0, 45, 74], vs=3, tone=CI_DEEP, rims="btlr", thick=0.05, bulge=KEEL(0.16), relief=lambda c: filed(c, 37, 0) + bevel(c, 0.04, 0.013) + groove(np.abs(c.y - c.height / 2 + np.abs(c.x) * 0.3) - 0.07, 0.012, 0.012),
                          low=lambda th: -0.08 * np.clip(1 - near(th, 0) / 45, 0, 1), high=lambda th: 0.08 * np.clip(1 - near(th, 0) / 45, 0, 1))))
    parts.append(A.joint(BONE, KNEE))
    return parts


def coldiron_boot():
    parts = [cut(s) for s in A.shoe("Boot", CI, A.BOOT, lambda c: filed(c, 39, 90) + groove(np.abs((c.P[..., 1] + 0.12 - 0.25 * np.abs(c.P[..., 0])) % 0.24 - 0.12), 0.012, 0.014), lambda c, h: [(smooth(-0.078, -0.084, c.P[..., 2]), A.PITCH)], us=[0, 0.12, 0.34, 0.5, 0.66, 0.88, 1], square=2.6, closed=True)]
    return parts


# =====================================================================================
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
BUILDERS = {
    "Iron": dict(Helm=iron_helm, Torso=iron_torso, Pauldron=iron_pauldron, Bracer=iron_bracer, Glove=iron_glove, Cuisse=iron_cuisse, Greave=iron_greave, Boot=iron_boot),
    "ColdIron": dict(Helm=coldiron_helm, Torso=coldiron_torso, Pauldron=coldiron_pauldron, Bracer=coldiron_bracer, Glove=coldiron_glove, Cuisse=coldiron_cuisse, Greave=coldiron_greave, Boot=coldiron_boot),
}
DRAPES = {"Iron": [("ArmingSkirt", "#96483A")], "ColdIron": [("ArmingSkirt", "#C4BAA6")]}
ITEMS = {metal + piece: build for metal, pieces in BUILDERS.items() for piece, build in pieces.items()}
UNIT_OF = {metal + piece: A.PART_OF[piece] for metal, pieces in BUILDERS.items() for piece in pieces}
HINGES = {"IronHelm": A.hinge(0.17), "ColdIronHelm": A.hinge(0.14)}
MAP_SIZE = {name: 1024 if name.endswith("Torso") else 512 for name in ITEMS}
LEFT_ONLY = [name for name in ITEMS if name.endswith("L") and name[:-1] in ITEMS]
MIRRORED = [name for name in ITEMS if not name.endswith(("Helm", "Torso")) and name not in LEFT_ONLY and name + "L" not in ITEMS]
A.UNIT_OF.update(UNIT_OF)  # the shared workshop looks sizes up there
