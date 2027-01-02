"""Carried goods: consumables, bags, jewellery, worn accessories and a saddle.

Purpose: the remaining item kinds of ItemData and EquipmentData. Bands, stones
and glass are pale and tinted in game, so every ring shares one mesh.
Dependencies: sculpt.py, forge.py, weapon_kit.py. Public API: ITEMS, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import math

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from weapon_kit import curve, line

WORKSHOP = S  # build.py and pack.py bake these through sculpt.py

LINEN, WOOL = "Cloth#D8CFBC", "Cloth#6E6A5A~s1.5"
HIDE, HIDE_DARK, THREAD = "Leather#D8B48E~s4~h0.5", "Leather#9A7A60~s4~h0.5", "Cloth#D9C9A0~s3"  # s4: the swatch's veins become fine grain
GLASS = "Gem#F0F0F0~s0.12~h0~a0.3"  # one calm tone: the game gives the liquid its colour
EMPTY = "Vellum#C4D2CE~r0.35~w0~h0"  # clear glass with nothing behind it


def _stitch(run, off, width: float = 0.005, pitch: float = 0.045):
    """True on the dashes of a seam; run = along it, off = distance to its line."""
    return (np.abs(off) < width) & ((np.asarray(run) / pitch) % 1 < 0.62)


def _flat_bar(name: str, family: str, path, half: float, lift: float, side=(1, 0, 0)):
    return S.detail(forge.sweep(name, family, [(-half, -lift), (half, -lift), (half, lift), (-half, lift)], path, side=side))


def _circle(radius: float, centre=(0.0, 0.0, 0.0), high: float | None = None):
    """A ring in the XZ plane, walked so that a loop's outside looks outward."""
    return lambda u: (centre[0] + radius * np.sin(2 * np.pi * u), centre[1] + 0 * u, centre[2] + (high or radius) * np.cos(2 * np.pi * u))


def _thong(name: str, centre, radius: float = 0.013, turns: int = 14, family: str = "Leather", tones=("Leather#8A6A54~s4", "Leather#5E463A~s4")) -> list:
    """A twisted cord closed in a loop."""
    twist = lambda u, v: np.abs(np.sin(np.pi * (u * 46 + v)))
    return S.loop(name, family, centre, (radius, radius), turns, 3, relief=lambda u, v: 0.005 * twist(u, v) - 0.002, families=list(tones), region=lambda u, v: (twist(u, v) < 0.3).astype(int), weight=0.7)


# Consumables -------------------------------------------------------------------
def bandage():
    """A tight linen roll: the wound layers show at the ends, a loose tail runs out."""
    R = 0.31
    side = S.tube("Roll", "Cloth", lambda a, z: R + 0 * z, (-0.29, 0.29), 14, 1.0,
                  lambda a, z: R - 0.004 + 0.007 * (((z + 0.05 * np.sin(a)) / 0.145) % 1 > 0.93), [LINEN + "~s2", "Cloth#7E93A0"],
                  lambda a, z: (np.abs(np.abs(z) - 0.235) < 0.012).astype(int), fine=(120, 64))
    ends = []
    for way in (-1, 1):
        turn = lambda x, z: (np.hypot(x, z) / 0.034 - np.arctan2(z, x) / (2 * math.pi)) % 1
        face = lambda x, z: 0.0 - 0.012 * (turn(x, z) < 0.72)
        disc = S.dish("End", "Cloth", R, face, lambda x, z: 0.03 + 0 * x, (0.0, 1), 14, None, None, [LINEN, "Cloth#8E8370"],
                      lambda x, z, s: np.where((turn(x, z) > 0.72) & (s == 0), 1, 0), fine=(90, 220))
        ends.append(forge.place(disc[1], at=(0, 0, 0.291 * way), rot=(90 if way < 0 else -90, 0, 0)))
        forge.bpy.data.objects.remove(disc[0])
    roll = forge.place(side[0], rot=(90, 0, 0)), forge.place(side[1], rot=(90, 0, 0))
    for end in ends:  # the discs were laid on the tube's own ends; turn them with it
        end.matrix_basis = forge.Matrix.Rotation(math.radians(90), 4, "X") @ end.matrix_basis
    path = S._spline(np.array([(0.29, 0, -0.1), (0.32, 0, -0.24), (0.42, 0, -0.302), (0.62, 0, -0.29), (0.84, 0, -0.305)], float), 8)
    tail = lambda u, v: (np.interp(u, np.linspace(0, 1, len(path)), path[:, 0]), (0.5 - v) * 0.57, np.interp(u, np.linspace(0, 1, len(path)), path[:, 2]) + 0.012 * np.sin(v * 7) * u)
    cloth = S.skin("Tail", "Cloth", tail, (0, 0.18, 0.38, 0.68, 1), (0, 0.5, 1), 0.014, lambda u, v: 0.002 * np.sin(v * 300), [LINEN + "~s2", "Cloth#7E93A0"],
                   lambda u, v: (np.abs(np.abs(v - 0.5) - 0.41) < 0.022).astype(int), fine=(120, 100))
    return [list(roll), ends, cloth]


def ration():
    """A road meal: a scored loaf, a wedge of cheese, an apple."""
    def lump(x):  # half width of the loaf along its length
        return 0.27 * np.clip(1 - (x / 0.42) ** 2, 0, 1) ** 0.42

    def loaf(a, x):  # flat underneath
        r = np.maximum(lump(x), 0.01)
        return np.minimum(r, 0.13 / np.maximum(-np.sin(a), 1e-3)) if np.ndim(a) else r

    cuts = lambda a, x: np.abs((x + 0.16 * (a - math.pi / 2) + 0.085) % 0.17 - 0.085)
    top = lambda a, x: (np.abs(a - math.pi / 2) < 0.95) & (np.abs(x) < 0.31)
    score = lambda a, x: np.clip(1 - cuts(a, x) / 0.024, 0, 1) * top(a, x)
    bread = S.tube("Loaf", "Food", loaf, (-0.42, -0.36, -0.2, 0.05, 0.27, 0.39, 0.42), 10, 1.0,
                   lambda a, x: loaf(a, x) - 0.024 * score(a, x) + 0.012 * np.exp(-((cuts(a, x) - 0.036) / 0.012) ** 2) * top(a, x) + 0.008 * (S.noise(a, x, 5, 2) - 0.5),
                   ["Food#C08A4A~s2", "Food#F6E4BC~s3", "Food#B27C40~s2"], lambda a, x: np.where(score(a, x) > 0.25, 1, np.where(np.abs(cuts(a, x) - 0.036) < 0.01, 2 * top(a, x), 0)), fine=(150, 110))
    bread = [forge.place(o, at=(-0.02, 0.02, -0.07), rot=(0, 90, 0)) for o in bread]
    for o in bread:  # the tube runs along z: lay it along x with its flat side down
        o.rotation_euler = forge.Matrix(((0, 0, 1), (1, 0, 0), (0, 1, 0))).to_euler()
    apple = S.turned("Apple", "Food", [(0, -0.11), (0.07, -0.135), (0.14, -0.06), (0.155, 0.02), (0.1, 0.1), (0, 0.07)], 9, at=(0.46, -0.2, -0.065),
                     fine_family="Food#A8483C~r0.6", fine_profile=[(0, -0.1), (0.03, -0.12), (0.08, -0.135), (0.13, -0.08), (0.155, 0.0), (0.145, 0.06), (0.1, 0.105), (0.05, 0.1), (0.02, 0.075), (0, 0.07)])
    stem = S.bar("Stem", "Timber", [(0.46, -0.2, 0.0), (0.475, -0.2, 0.1)], [(0.009, 0.009), (0.012, 0.012)], segs=3, fine_family="Timber#6A4E36")
    outline = [(0, 0), (0.34, -0.1), (0.36, 0.0), (0.34, 0.1)]
    wedge = [S._tag(forge.place(forge.sweep(n, f, outline, [(0, 0, -0.2), (0, 0, 0.0)], side=(1, 0, 0)), at=(0.18, -0.38, 0), rot=(0, 0, 14)), layer) for n, f, layer in (("Cheese", "Food", "lo"), ("CheeseHi", "Food#F0CE78~r0.8", "hi"))]
    rind = S.detail(forge.place(forge.sweep("Rind", "Food#B8763A", [(0.335, -0.104), (0.366, 0.0), (0.335, 0.104), (0.33, 0.1), (0.355, 0.0), (0.33, -0.1)], [(0, 0, -0.203), (0, 0, 0.004)], side=(1, 0, 0)), at=(0.18, -0.38, 0), rot=(0, 0, 14)))
    holes = [S.detail(forge.place(S.lathe(f"Hole{i}", "Food#B8923E", [(0, 0.004), (r, 0.003), (r, -0.01), (0, -0.01)], 14), at=(0.18 + x, -0.38 + y, 0.0))) for i, (x, y, r) in enumerate(((0.2, 0.06, 0.022), (0.27, 0.02, 0.016), (0.14, 0.03, 0.013)))]
    turn = math.radians(14)
    for i, (t, z, r) in enumerate(((0.3, -0.06, 0.024), (0.55, -0.13, 0.03), (0.8, -0.05, 0.018), (0.78, -0.16, 0.014))):  # and in its cut side
        x, y = 0.34 * t, -0.1 * t
        spot = (0.18 + x * math.cos(turn) - y * math.sin(turn), -0.38 + x * math.sin(turn) + y * math.cos(turn), z)
        holes.append(S.detail(forge.place(S.lathe(f"SideHole{i}", "Food#B8923E", [(0, 0.004), (r, 0.003), (r, -0.01), (0, -0.01)], 14), at=spot, rot=(90, 0, -2.4))))
    return [bread, apple, stem, wedge, rind, holes]


def flask():
    """A round glass bottle in a laced leather cradle, waxed cork, cord round the neck."""
    outline = [(0, -0.34), (0.17, -0.335), (0.285, -0.2), (0.305, -0.06), (0.25, 0.09), (0.12, 0.2), (0.088, 0.27), (0.088, 0.38), (0.115, 0.4), (0.115, 0.43), (0.08, 0.435)]
    radius = lambda z: np.interp(z, [p[1] for p in outline], [p[0] for p in outline])
    # only the liquid takes the potion's colour: above its level the bottle is empty, pale glass
    level = 0.05
    brim = (float(radius(level)), level)
    drink = S.turned("Drink", "Gem", outline[:4] + [brim], 12, fine_family=GLASS)
    line = S.detail(S.lathe("Level", "Gem#FFFFFF~s0.12~h0~r0.6", [(brim[0] - 0.01, level - 0.02), (radius(level - 0.02) + 0.003, level - 0.02), (brim[0] + 0.003, level), (brim[0] - 0.01, level)], 48))
    glass = S.turned("Glass", "Silver", [brim] + outline[4:], 12, fine_family=EMPTY)

    def streak(z0, tall, turn, wide):  # a window's light on the bottle
        shine = lambda u, v: ((radius(z0 + tall * u) + 0.003) * np.sin(turn + wide * v), -(radius(z0 + tall * u) + 0.003) * np.cos(turn + wide * v), z0 + tall * u)
        both = S.skin(f"Glint{z0}", "Silver", shine, (0, 1), (0, 1), 0.002, None, ["Vellum#FFFFFF~r0.3~w0~h0"], fine=(8, 8))
        forge.bpy.data.objects.remove(both[0])
        return both[1]
    glints = [streak(0.075, 0.11, -0.75, 0.3), streak(-0.05, 0.075, -0.7, 0.26)]
    # leather straps hold the belly: a foot ring, a belt, four uprights
    hold = [S.detail(S.lathe("Belt", HIDE, [(0.29, -0.13), (0.318, -0.128), (0.324, -0.065), (0.31, -0.062)], 40)), S.detail(S.lathe("Foot", HIDE, [(0, -0.352), (0.18, -0.352), (0.232, -0.29), (0.22, -0.28)], 40))]
    for i in range(6):
        a = i * math.pi / 3 + 0.52
        run = [(1.03 * radius(z) * math.sin(a) + 0.008 * math.sin(a), -1.03 * radius(z) * math.cos(a) - 0.008 * math.cos(a), z) for z in np.linspace(-0.31, -0.1, 8)]
        hold.append(_flat_bar(f"Rib{i}", HIDE_DARK, run, 0.024, 0.008, side=(math.cos(a), math.sin(a), 0)))
        hold.append(S.detail(forge.place(S.lathe("Nail", "Brass", [(0, 0.012), (0.012, 0.009), (0.018, 0), (0, -0.004)], 10), at=(0.327 * math.sin(a), -0.327 * math.cos(a), -0.096), rot=(90, 0, math.degrees(a)))))
    cork = S.turned("Cork", "Timber", [(0.085, 0.42), (0.082, 0.46), (0.1, 0.54), (0, 0.55)], 8, fine_family="Timber#C8A070~s3")
    wax = S.detail(S.lathe("Wax", "Food#8A4A3E~r0.5", [(0, 0.556), (0.09, 0.55), (0.106, 0.535), (0.102, 0.5), (0, 0.5)], 24))
    cord = S.turned("Cord", "Leather", [(0.085, 0.25), (0.112, 0.262), (0.112, 0.312), (0.085, 0.325)], 8, fine_family="Leather#8A6A54~s4",
                    fine_profile=[(0.085, 0.25)] + [(0.104 + 0.01 * math.sin(math.pi * k / 4) ** 2, 0.25 + 0.075 * k / 16) for k in range(17)] + [(0.085, 0.325)])
    return [drink, line, glass, glints, hold, cork, wax, cord]


# Bags --------------------------------------------------------------------------
def _flap_line(u):
    """The side view of a satchel flap: up the back, over the top, down the front."""
    pts = np.array([(0.236, 0.16), (0.243, 0.3), (0.18, 0.372), (0, 0.395), (-0.19, 0.378), (-0.262, 0.3), (-0.279, 0.1), (-0.272, -0.13)])
    fine = S._spline(pts, 8)
    at = np.linspace(0, 1, len(fine))
    return np.interp(u, at, fine[:, 0]), np.interp(u, at, fine[:, 1])


def satchel():
    """A traveller's satchel: a buckled flap over a full leather body, a rolled blanket strapped beneath."""
    shape = curve((-0.42, 0.42), (-0.32, 0.485), (-0.08, 0.505), (0.18, 0.47), (0.35, 0.42))
    corner = lambda a: np.abs(np.sin(2 * a)) ** 6  # the four upright seams
    body = S.tube("Sack", "Leather", lambda a, z: shape(z), (-0.42, -0.32, -0.08, 0.18, 0.35), 12, 0.52,
                  lambda a, z: shape(z) - 0.006 + 0.012 * corner(a) - 0.01 * np.clip(np.sin(z * 26 + 3 * np.sin(2 * a)), 0, 1) * np.clip((-0.05 - z) / 0.2, 0, 1) + 0.012 * (np.abs(z + 0.33) < 0.012),
                  [HIDE, HIDE_DARK, THREAD], lambda a, z: np.where(np.abs(z + 0.33) < 0.012, 1, np.where(_stitch(a * 0.4, z + 0.295, 0.007, 0.06), 2, 0)), square=4, fine=(220, 160))

    def flap(u, v):
        y, z = _flap_line(u)
        low = np.clip((u - 0.72) / 0.28, 0, 1)
        x = (v - 0.5) * 2 * (0.475 - 0.06 * low ** 2)
        return x, y, z + 0.09 * low * np.abs(2 * v - 1) ** 3
    edge = lambda u, v: np.minimum((1 - u) * 1.25, (0.5 - np.abs(v - 0.5)) * 0.93)
    cover = S.skin("Flap", "Leather", flap, (0, 0.17, 0.33, 0.55, 0.7, 0.85, 1), (0, 0.16, 0.5, 0.84, 1), 0.022, lambda u, v: 0.009 * (edge(u, v) < 0.03),
                   [HIDE, HIDE_DARK, THREAD], lambda u, v: np.where(edge(u, v) < 0.03, 1, np.where(_stitch(np.where(edge(u, v) > (1 - u) * 1.24, v * 0.93, u * 1.25), edge(u, v) - 0.055, 0.007, 0.06), 2, 0)), fine=(300, 200))
    fittings = []
    for x in (-0.24, 0.24):
        run = [(x, y - 0.012, z) for y, z in zip(*_flap_line(np.linspace(0.62, 1, 14)))] + [(x, -0.27, -0.17), (x, -0.268, -0.26)]
        fittings.append(_flat_bar("Strap", HIDE_DARK, run, 0.045, 0.011))
        frame = [(x + 0.066 * a, -0.3, -0.045 + 0.05 * b) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]
        fittings.append(S.detail(forge.sweep("Buckle", "Brass", [(-0.012, -0.012), (0.012, -0.012), (0.012, 0.012), (-0.012, 0.012)], frame, side=(0, 1, 0))))
        fittings.append(_flat_bar("Tongue", "Brass", [(x, -0.301, -0.09), (x, -0.306, 0.0)], 0.008, 0.007))
        fittings.append(S.stud((x, -0.294, 0.09), 0.02, "Brass"))
    wool = "Cloth#8A6F58~s1.5"
    turn = lambda x, z: (np.hypot(x, z) / 0.03 - np.arctan2(z, x) / (2 * math.pi)) % 1
    roll = S.tube("Blanket", "Cloth", lambda a, z: 0.115 + 0 * z, (-0.41, 0.41), 9, 1.0, lambda a, z: 0.108 + 0.007 * S.noise(a * 2, z, 9, 3), [wool, "Cloth#4E6474~s1.5", HIDE_DARK],
                  lambda a, z: np.where(np.abs(np.abs(z) - 0.24) < 0.034, 2, np.where(np.abs(np.abs(z) - 0.35) < 0.02, 1, 0)), fine=(160, 48))
    roll = [forge.place(o, at=(0, 0, -0.52), rot=(0, 90, 0)) for o in roll]
    ends = []
    for way in (-1, 1):
        disc = S.dish("RollEnd", "Cloth", 0.112, lambda x, z: -0.004 * (turn(x, z) < 0.7), lambda x, z: 0.02 + 0 * x, (0, 1), 12, None, None, [wool, "Cloth#4A3A2E"], lambda x, z, s: ((turn(x, z) > 0.7) & (s == 0)).astype(int), fine=(40, 90))
        forge.bpy.data.objects.remove(disc[0])
        ends.append(forge.place(disc[1], at=(0.411 * way, 0, -0.52), rot=(0, 0, 90 * way)))
    strap = S.bar("Strap", "Leather", [(-0.47, 0, 0.16), (-0.485, 0, 0.42), (-0.3, 0, 0.72), (0, 0, 0.82), (0.3, 0, 0.72), (0.485, 0, 0.42), (0.47, 0, 0.16)], [(0.048, 0.013)] * 7, smooth=2, fine_family=HIDE_DARK, weight=0.8)
    rings = [S.detail(forge.place(S.lathe("Rivet", "Brass", [(0, 0.03), (0.02, 0.026), (0.03, 0.012), (0.03, -0.01), (0, -0.01)], 14), at=(0.485 * w, 0, 0.22), rot=(0, 90 * w, 0))) for w in (-1, 1)]
    return [body, cover, fittings, roll, ends, strap, rings]


def bag_of_holding():
    """A fey pouch: gathered violet cloth, a star sewn in silver, a mouth with the night inside."""
    outline = curve((-0.42, 0.2), (-0.34, 0.4), (-0.12, 0.5), (0.1, 0.4), (0.25, 0.2), (0.33, 0.22), (0.44, 0.33))
    gather = lambda z: np.exp(-((z - 0.25) / 0.17) ** 2)
    pleat = lambda a, z: 0.5 + 0.5 * np.cos(a * 15 + 1.4 * np.sin(z * 5))
    m = S.Mask(1000, 600)  # u = round the bag, v = up it
    aspect = 1000 / 600
    for i in range(8):
        a = i * 45
        long = 0.1 if i % 2 == 0 else 0.066
        m.wedge(0.75 + long * math.sin(math.radians(a)), 0.33 + long * math.cos(math.radians(a)) * aspect * 1.55, long * 0.86, 0.034, -a, 1, aspect * 1.55)
    m.disc((0.75, 0.33), 0.012, 1, aspect * 1.55)
    rng = np.random.default_rng(4)
    for u, v in rng.random((14, 2)):  # loose stars, away from the great one
        if abs(u - 0.75) > 0.13 and 0.12 < v < 0.66:
            m.disc((u, v), 0.005, 1, aspect * 1.55)
    sewn = lambda a, z: m.at((a / (2 * math.pi)) % 1, np.clip((z + 0.42) / 0.86, 0, 1))
    violet, dusk, silver = "Cloth#6A5486~s2", "Cloth#463660~s2", "Silver#E8E4F4~h0.2"
    hem = lambda z: z > 0.405
    sack = S.tube("Sack", "Cloth", lambda a, z: outline(z), (-0.42, -0.34, -0.12, 0.1, 0.25, 0.33, 0.44), 13, 0.88,
                  lambda a, z: outline(z) * (1 - 0.1 * gather(z) * (1 - pleat(a, z))) - 0.004 + 0.006 * sewn(a, z) + 0.008 * hem(z),
                  [violet, silver, dusk], lambda a, z: np.where(hem(z) | (sewn(a, z) > 0), 1, np.where((pleat(a, z) < 0.2) & (gather(z) > 0.25), 2, 0)), fine=(620, 520))
    night = S.detail(S.lathe("Night", "Obsidian#4A3E78~r1.2~s0.2", [(0, 0.446), (0.3, 0.446), (0.3, 0.42), (0, 0.42)], 40, squash=0.88))
    stars = [S.detail(forge.place(S.lathe("Star", "Vellum#F4F0FF~w0", [(0, 0.004), (r, 0.0), (0, -0.003)], 8), at=(x, y, 0.448))) for x, y, r in ((0.05, -0.1, 0.017), (-0.13, 0.05, 0.012), (0.17, 0.08, 0.014), (-0.05, 0.16, 0.01), (-0.17, -0.1, 0.01), (0.0, 0.03, 0.009), (0.1, 0.2, 0.01))]
    cord = S.loop("Cord", "Silver", lambda u: (0.215 * np.cos(2 * np.pi * u), 0.19 * np.sin(2 * np.pi * u), 0.25 + 0 * u), (0.026, 0.02), 12, 4, side=(0, 0, 1), relief=lambda u, v: 0.007 * np.abs(np.sin(np.pi * (u * 34 + v))) - 0.003, families=["Silver~h0.2", "Steel#5A5668"],
                  region=lambda u, v: (np.abs(np.sin(np.pi * (u * 34 + v))) < 0.28).astype(int))
    ends = []
    for way, long in ((-1, 0.3), (1, 0.22)):
        path = [(0.02 * way, -0.2, 0.25), (0.07 * way, -0.3, 0.17), (0.1 * way, -0.43, 0.25 - long * 0.75), (0.11 * way, -0.47, 0.25 - long)]
        ends.append(S.bar(f"End{way}", "Silver", path, [(0.016, 0.016)] * 4, side=(1, 0, 0), segs=3, fine_family="Silver~h0.2", weight=0.7))
        ends.append(S.turned(f"Drop{way}", "Silver", [(0, -0.08), (0.032, -0.045), (0.012, 0.0), (0, 0.005)], 6, at=(0.11 * way, -0.47, 0.25 - long), fine_family="Silver~h0.2"))
    return [sack, night, stars, cord, ends]


# Jewellery ---------------------------------------------------------------------
STONE = "Gem#FFFFFF~s0.15~h0~a0.4"
JEWEL = "Metal#FFFFFF~r1.5~w0.4~h0"  # satin: a mirror this small only shows the dark ground


def _brilliant(name: str, r: float, tall: float, at, rot=(0, 0, 0), segs: int = 8) -> list:
    """A cut stone: table, crown, girdle, point; as flat-sided in the fine mesh."""
    cut = [(0, -0.8 * tall), (r, 0), (r, 0.1 * tall), (0.6 * r, 0.6 * tall), (0, 0.6 * tall)]
    return [forge.place(S._tag(S.lathe(name, family, cut, segs), layer), at, rot) for layer, family in (("lo", "Gem"), ("hi", STONE))]


def ring():
    """A band that swells into shoulders, wedge strokes cut round it, a stone held in four claws."""
    R = 0.2
    lift = lambda u: np.clip(np.cos(2 * np.pi * u), 0, 1) ** 3  # 1 under the stone

    def surf(u, v):
        a, b = 2 * np.pi * u, 2 * np.pi * v
        r = R + 0.012 * lift(u) + (0.03 + 0.012 * lift(u)) * np.cos(b)
        return r * np.sin(a), -(0.055 + 0.028 * lift(u)) * np.sin(b), r * np.cos(a)
    k = lambda u: np.abs((u * 26) % 1 - 0.5) * 2
    face = lambda v: np.minimum(v, 1 - v)  # 0 = the outside of the band
    cut = lambda u, v: (k(u) < 0.62 - 3.4 * face(v)) & (np.abs(u - 0.5) < 0.36)
    rim = lambda v: np.abs(face(v) - 0.21) < 0.018
    band = S.skin("Band", "Metal", surf, np.linspace(0, 1, 17), np.linspace(0, 1, 6), 0.0, lambda u, v: -0.007 * cut(u, v) + 0.005 * rim(v),
                  [JEWEL, "Metal#D8D8D8~r1.7~w0~h0"], lambda u, v: cut(u, v).astype(int), fine=(420, 60))  # no ink: on a finger it reads as dirt
    seat = S.turned("Seat", "Metal", [(0.03, 0.225), (0.075, 0.25), (0.088, 0.285), (0, 0.285)], 8, fine_family=JEWEL)
    claws = [_flat_bar("Claw", K.EDGE, [(0.09 * math.cos(a), 0.09 * math.sin(a), 0.265), (0.086 * math.cos(a), 0.086 * math.sin(a), 0.305), (0.062 * math.cos(a), 0.062 * math.sin(a), 0.326)], 0.011, 0.009, side=(-math.sin(a), math.cos(a), 0)) for a in np.linspace(0, 2 * math.pi, 4, endpoint=False) + math.pi / 4]
    return [band, seat, _brilliant("Stone", 0.08, 0.06, (0, 0, 0.292)), claws]


def pendant():
    """A sun disc of wedge strokes round a stone, on a twisted cord."""
    drop = lambda u: (0.31 * np.sin(2 * np.pi * u) * (1 - 0.35 * (0.5 - 0.5 * np.cos(2 * np.pi * u)) ** 3), 0 * u, 0.5 + 0.4 * np.cos(2 * np.pi * u))
    R, at = 0.175, -0.08
    m = S.Mask(600, 600)
    for i in range(12):
        a = i * 30
        m.wedge(0.5 + 0.4 * math.sin(math.radians(a)), 0.5 + 0.4 * math.cos(math.radians(a)), 0.17 if i % 2 == 0 else 0.11, 0.085 if i % 2 == 0 else 0.06, -a, 1)
    drawn = lambda x, z: m.at(x / R / 2 + 0.5, z / R / 2 + 0.5)
    depth = lambda x, z: m.soft(x / R / 2 + 0.5, z / R / 2 + 0.5)
    r = lambda x, z: np.hypot(x, z)
    front = lambda x, z: -0.026 + 0 * x
    fine = lambda x, z: -0.024 + 0.01 * depth(x, z) - 0.008 * (r(x, z) > 0.9 * R)
    disc = S.dish("Disc", "Metal", R, front, lambda x, z: 0.026 + 0 * x, (0, 1), 14, fine, lambda x, z: 0.024 - 0.01 * depth(x, z) + 0.008 * (r(x, z) > 0.9 * R), [JEWEL, K.INK],
                  lambda x, z, s: (drawn(x, z) > 0).astype(int), fine=(110, 260))
    disc = [forge.place(o, at=(0, 0, at)) for o in disc]
    beads = [S.stud((R * 0.95 * math.sin(a), -0.03, at + R * 0.95 * math.cos(a)), 0.011, K.EDGE) for a in np.linspace(0, 2 * math.pi, 24, endpoint=False)]
    collet = S.turned("Collet", "Metal", [(0.078, 0.02), (0.082, 0.036), (0.05, 0.036)], 8, at=(0, 0, at), rot=(90, 0, 0), fine_family=K.EDGE)
    bail = S.turned("Bail", "Metal", [(0.02, -0.03), (0.034, -0.03), (0.034, 0.03), (0.02, 0.03)], 7, at=(0, 0, 0.115), rot=(0, 90, 0), fine_family=JEWEL)
    return [_thong("Cord", drop), disc, beads, collet, _brilliant("Stone", 0.062, 0.05, (0, -0.036, at), (90, 0, 0)), bail]


def charm():
    """A hunter's fang, capped in brass and bound with wire, two bone beads on the cord."""
    tooth = S.bar("Tooth", "Bone", [(0.0, 0, 0.17), (0.0, 0, 0.05), (-0.015, 0, -0.1), (-0.055, 0, -0.26), (-0.13, 0, -0.4)], [(0.066, 0.074), (0.074, 0.085), (0.062, 0.07), (0.036, 0.042), (0.004, 0.004)], segs=7, smooth=2, fine_family="Bone#E8DCC0~g~r0.7")
    stain = S.detail(S.lathe("Stain", "Bone#8E7450", [(0.078, 0.06), (0.09, 0.075), (0.09, 0.1)], 24))
    cap = S.turned("Cap", "Brass", [(0.082, 0.09), (0.096, 0.1), (0.092, 0.185), (0.045, 0.235), (0, 0.24)], 8, fine_family=K.BRASS,
                   fine_profile=[(0.082, 0.085), (0.1, 0.09), (0.1, 0.112), (0.09, 0.118)] + [(0.09 + 0.006 * abs(math.sin(math.pi * k / 4)), 0.12 + 0.05 * k / 16) for k in range(17)] + [(0.098, 0.175), (0.092, 0.192), (0.05, 0.235), (0, 0.24)])
    eye = S.loop("Eye", "Brass", _circle(0.034, (0, 0, 0.262)), (0.012, 0.011), 8, 4, families=[K.BRASS])
    cord = _thong("Cord", lambda u: (0.2 * np.sin(2 * np.pi * u) * (1 - 0.4 * (0.5 - 0.5 * np.cos(2 * np.pi * u)) ** 3), 0 * u, 0.475 + 0.2 * np.cos(2 * np.pi * u)), 0.013, 12)
    beads = [S.turned(f"Bead{w}", "Bone", [(0.012, -0.032), (0.036, -0.02), (0.036, 0.02), (0.012, 0.032)], 7, at=(0.093 * w, 0, 0.325), rot=(0, 48 * w, 0), fine_family="Bone#C0A880") for w in (-1, 1)]
    return [tooth, stain, cap, eye, cord, beads]


# Worn --------------------------------------------------------------------------
def _small(parts) -> list:
    """Built in studs, stored at half size: these two are only shown as items (thumbnail, ground), never worn."""
    parts = S._flat(parts)
    S._select(parts)
    S.bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return S.warp(parts, lambda co: co / 2)


def cloak():
    """Heavy wool from the shoulders to the knees: a rolled hood behind the neck, deep folds, a brooch on a strap."""
    wool, inside, trim = WOOL, "Cloth#4C483C~s1.5", "Cloth#8E8260~s2"
    fold = lambda v: np.sin(v * 6 * np.pi + np.pi / 2)

    def fall(u, v):  # u down, v from its right edge to its left
        x = (0.5 - v) * 2
        wide = 1.06 + 0.24 * u
        deep = 0.02 + 0.13 * np.maximum(u, 0) ** 0.8
        y = 0.62 + 0.2 * u - 0.42 * np.abs(x) ** 2.6 * (1 - 0.25 * u) + deep * fold(v)  # its sides come round the arms
        return x * wide, y, 0.86 - 3.35 * u - 0.12 * np.abs(x) ** 2.5 * (1 - u) + 0.05 * np.cos(x * 2) * u
    hem = lambda u, v: np.minimum((1 - u) * 3.35, (0.5 - np.abs(v - 0.5)) * 2.3)
    back = S.skin("Fall", "Cloth", fall, (0, 0.12, 0.45, 1), np.linspace(0, 1, 13), 0.045, lambda u, v: 0.008 * (hem(u, v) < 0.09) + 0.012 * np.maximum(u, 0) ** 0.5 * np.sin(v * 41 + 2 * np.sin(u * 4)),
                  [wool, trim, THREAD], lambda u, v: np.where(hem(u, v) < 0.09, 1, np.where(_stitch(np.where(hem(u, v) > (1 - u) * 3.34, v * 2.3, u * 3.35), hem(u, v) - 0.12, 0.009, 0.09), 2, 0)), fine=(260, 280))

    def mantle(u, v):  # u from the neck out and down, v round from the front opening over the back
        a = 2 * np.pi * (0.014 + 0.972 * v)
        c, s = np.sin(a), -np.cos(a)  # starts at the front (-Y), turns to +X
        sq = lambda k: np.sign(k) * np.abs(k) ** 0.5
        out, down = np.interp(u, (0, 0.35, 0.72, 1), (0.42, 0.92, 1.16, 1.2)), np.interp(u, (0, 0.35, 0.72, 1), (0.98, 0.93, 0.74, 0.42))
        return sq(c) * out, sq(s) * out * np.interp(u, (0, 0.35, 1), (0.85, 0.62, 0.6)), down + 0.02 * np.sin(7 * a) * u
    cape = S.skin("Mantle", "Cloth", mantle, (0, 0.35, 0.72, 1), np.linspace(0, 1, 15), 0.045, lambda u, v: 0.008 * (u > 0.9) + 0.014 * u * np.sin(v * 44), [wool, trim], lambda u, v: (u > 0.9).astype(int), fine=(90, 300))
    round_neck = lambda u: np.pi * (u - 0.5) * 1.5
    full = lambda u: np.sqrt(np.clip(np.sin(np.pi * np.clip(u, 0, 1)), 0, 1))  # tucked shut at both ends
    fat = lambda u, v: full(u) * (0.15 + 0.13 * full(u) ** 4 * np.clip(-np.sin(2 * np.pi * v), 0, 1))  # the peak hangs down the back
    hood = lambda u, v: ((0.5 + 0.8 * fat(u, v) * np.cos(2 * np.pi * v)) * np.sin(round_neck(u)), 0.1 + (0.42 + fat(u, v) * np.cos(2 * np.pi * v)) * np.cos(round_neck(u)), 1.0 + fat(u, v) * np.sin(2 * np.pi * v))
    crease = lambda u, v: np.sin(2 * np.pi * v * 3 + 5 * np.sin(u * 5))
    roll = S.skin("Hood", "Cloth", hood, np.linspace(0, 1, 10), np.linspace(0, 1, 8), 0.0, lambda u, v: 0.022 * crease(u, v) * full(u), [wool, inside], lambda u, v: (crease(u, v) < -0.8).astype(int), fine=(160, 110))
    brooch = S.turned("Brooch", "Brass", [(0, 0.05), (0.11, 0.04), (0.14, 0.0)], 10, at=(0.27, -0.765, 0.68), rot=(90, 0, 0), fine_family=K.BRASS,
                      fine_profile=[(0, 0.06), (0.04, 0.05), (0.055, 0.03), (0.09, 0.028), (0.1, 0.045), (0.125, 0.042), (0.14, 0.0)])
    strap = S.bar("Clasp", "Leather", [(-0.42, -0.74, 0.7), (0, -0.775, 0.655), (0.27, -0.755, 0.68)], [(0.045, 0.014)] * 3, side=(0, 0, 1), fine_family=HIDE_DARK)
    return _small([back, cape, roll, brooch, strap])


def belt():
    """A hip belt: a stitched strap, a square brass buckle, the loose end tucked through a keeper."""
    H = 0.105
    corner = (0, 0.46, 0.5, 0.96, 1)  # round the strap: up its face, over, down its back, under (where the seam is hidden)

    def strap(u, v):
        s, c = -np.sin(2 * np.pi * u), np.cos(2 * np.pi * u)
        out = np.interp(v, corner, (0.02, 0.02, -0.02, -0.02, 0.02))
        square = lambda k: np.sign(k) * np.abs(k) ** 0.42
        return (1.07 + out) * square(s), (0.55 + out) * square(c), np.interp(v, corner, (-H, H, H, -H, -H))
    from_rim = lambda v: H - np.abs(np.interp(v, corner, (H, -H, -H, H, H)))
    wrap = S.skin("Strap", "Leather", strap, np.linspace(0, 1, 21), corner, 0.0, lambda u, v: 0.004 * (from_rim(v) < 0.018), [HIDE, HIDE_DARK, THREAD],
                  lambda u, v: np.where(from_rim(v) < 0.018, 1, np.where((np.abs(from_rim(v) - 0.034) < 0.005) & (v < 0.46), 2, 0)), fine=(240, 90))
    y = -0.585
    frame = lambda u: (0.17 * np.sign(np.sin(2 * np.pi * u)) * np.abs(np.sin(2 * np.pi * u)) ** 0.4, y + 0 * u, 0.128 * np.sign(np.cos(2 * np.pi * u)) * np.abs(np.cos(2 * np.pi * u)) ** 0.4)
    buckle = S.loop("Buckle", "Brass", frame, (0.026, 0.022), 12, 4, families=[K.BRASS], square=3)
    tongue = S.bar("Tongue", "Brass", [(-0.16, y - 0.012, 0), (0.0, y - 0.032, 0), (0.17, y - 0.018, 0)], [(0.018, 0.013), (0.018, 0.013), (0.013, 0.01)], side=(0, 0, 1), fine_family=K.BRASS)
    end = S.bar("End", "Leather", [(0.0, y + 0.006, 0), (0.3, y + 0.003, 0), (0.6, y + 0.006, -0.012), (0.7, y + 0.008, -0.016)], [(H * 0.86, 0.014), (H * 0.86, 0.014), (H * 0.84, 0.014), (0.012, 0.012)], side=(0, 0, 1), fine_family=HIDE)
    holes = [S.detail(forge.place(S.lathe("Hole", "Leather#2E2420", [(0, 0.004), (0.014, 0.003), (0.014, -0.006), (0, -0.006)], 12), at=(x, y - 0.012, 0), rot=(90, 0, 0))) for x in (0.27, 0.36, 0.45)]
    keeper = _flat_bar("Keeper", HIDE_DARK, [(0.52, y - 0.012, -0.1), (0.52, y - 0.012, 0.1)], 0.035, 0.012)
    return _small([wrap, buckle, tongue, end, holes, keeper])


def saddle():
    seat = forge.sweep("Seat", "Leather", [(-0.5, -0.06), (-0.3, 0.05), (0.3, 0.05), (0.5, -0.06), (0.42, -0.14), (-0.42, -0.14)],
                       [(0, -0.9, 0.2), (0, -0.6, 0.02), (0, 0, -0.04), (0, 0.6, 0.06), (0, 0.9, 0.3)],
                       [(0.55, 1.2), (0.9, 1), (1, 1), (0.95, 1), (0.7, 1.3)], side=(1, 0, 0))
    flaps = [forge.place(forge.sweep(f"Flap{i}", "Leather", [(-0.42, -0.02), (0.42, -0.02), (0.42, 0.02), (-0.42, 0.02)],
                                     [(0, 0, -0.1), (0, 0, -0.5), (0, 0, -0.95)], [(1, 1), (1, 1), (0.8, 1)], side=(0, 1, 0)), at=(x, 0, 0), rot=(0, x * -22, 0)) for i, x in enumerate((-0.5, 0.5))]
    blanket = forge.sweep("Blanket", WOOL, [(-0.62, -0.02), (0, 0.04), (0.62, -0.02), (0.62, -0.06), (0, 0.0), (-0.62, -0.06)],
                          [(0, -1.0, -0.12), (0, 1.0, -0.12)], side=(1, 0, 0))
    horn = forge.place(forge.lathe("Pommel", "Brass", [(0.05, 0), (0.07, 0.1), (0.1, 0.14), (0, 0.17)], 8), at=(0, -0.86, 0.3))
    stirrups = [forge.place(forge.sweep(f"Stirrup{i}", "Iron", [(-0.02, -0.02), (0.02, -0.02), (0.02, 0.02), (-0.02, 0.02)],
                                        [(0.14 * math.cos(a), 0, 0.16 * math.sin(a)) for a in (math.radians(d) for d in range(0, 361, 45))], side=(0, 1, 0), cap=False),
                            at=(x * 0.86, -0.1, -1.25), rot=(0, 0, 90)) for i, x in enumerate((-1, 1))]
    return [S.solid(part) for part in [seat, blanket, horn] + flaps + stirrups]


ITEMS = {"Bandage": bandage, "Ration": ration, "Flask": flask, "Satchel": satchel, "BagOfHolding": bag_of_holding,
         "Ring": ring, "Pendant": pendant, "Charm": charm, "Cloak": cloak, "Belt": belt, "Saddle": saddle}
MAP_SIZE = {name: 256 for name in ITEMS if name not in ("Cloak", "Saddle", "Satchel", "BagOfHolding", "Belt")}  # small props
S.CAGE_OF.update({"Satchel": 0.075, "BagOfHolding": 0.075, "Cloak": 0.05, "Flask": 0.045, "Ration": 0.045, "Belt": 0.03})
