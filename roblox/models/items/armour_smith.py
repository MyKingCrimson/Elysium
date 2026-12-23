"""Forged armour, third generation: each metal rebuilt with the plate kit.

Purpose: fluted, layered, rolled and etched plates whose fine work lives in the maps, so a full
harness is lighter than the old one. Every metal keeps its own smithing identity (owner's ruling,
Dec 16) and matches its weapons (metalwork.py): Copper is beaten, Steel is keeled and polished,
Obsidian is knapped and lashed.
Dependencies: plate.py, fitting.py (body sizes).
Public API: ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
Space: studs around the body part's centre, front -Y, up +Z, outward +X (the modelled limb is mirrored for the other side).
"""
from __future__ import annotations

import math
from dataclasses import replace
from functools import partial
from types import SimpleNamespace

import numpy as np
from scipy import ndimage
from scipy.interpolate import CubicSpline

import fitting
import plate as K
from plate import Tone, blows, bump, disc, groove, limb, line, noise, panel, ribbon, ridge, rivets, roll, sdf, shard, smooth, surface, whorl

FULL = (-180, 180)
BOX = [-180, -149, -135, -121, -90, -59, -45, -31, 0, 31, 45, 59, 90, 121, 135, 149, 180]  # stations that hold a boxy limb's corners
GEM = Tone("#E8E8EE", "#FFFFFF", "#8A8A98", rough=0.08, metal=0.0, streak=0, mottle=0.06, family="Gem")
GEM_DIM = Tone("#9A9AA4", "#B4B4C0", "#55555E", rough=0.16, metal=0.0, streak=0, mottle=0.06, family="Gem")  # a third darker, for a slit of light
BLACK = Tone("#0B0B0E", "#0B0B0E", "#050506", rough=0.9, metal=0.0, streak=0, mottle=0, edge=0)


def near(theta, centre):
    """Degrees between two headings."""
    return np.abs((np.asarray(theta) - centre + 180) % 360 - 180)


def window(theta, centre, half, soft=20):
    return 1 - smooth(half, half + soft, near(theta, centre))


def border(c, inset=0.034, width=0.02, height=0.012, sides="btlr"):
    """A rolled rim just inside the outline, with a sunk line beside it."""
    d = np.full_like(c.x, 9.0)
    if "b" in sides:
        d = np.minimum(d, c.eb)
    if "t" in sides:
        d = np.minimum(d, c.et)
    if "l" in sides or "r" in sides:
        d = np.minimum(d, c.es)
    return ridge(d - inset * 0.55, width, height) + groove(d - inset * 0.55 - width * 1.5, width * 0.5, height * 0.45), d


def arched(points, steps=14):
    """A smooth curve through a few points, for line()."""
    t = np.linspace(0, 1, len(points))
    f = CubicSpline(t, np.array(points, float))
    return [tuple(p) for p in f(np.linspace(0, 1, steps))]


def heading(c, centre=(0.0, 0.0)):
    """Degrees round Z of every painted point (0 front, 90 outward)."""
    return np.degrees(np.arctan2(c.P[..., 0] - centre[0], -(c.P[..., 1] - centre[1])))


def flutes(across, pitch, height):
    """Rounded hollows meeting in crisp ridges."""
    k = np.abs((across / pitch + 0.5) % 1 - 0.5) * 2
    return -height * (1 - k ** 2)


def crests(across, pitch, width=0.010):
    """1 on the ridges between flutes(): where a thin line of gilt is laid."""
    return smooth(width, width * 0.5, np.abs((across / pitch) % 1 - 0.5) * pitch)


def tendrils(d, along, wave=0.030, pitch=0.30, width=0.011):
    """An engraved vine running along distance d = 0, a leaf in every bend."""
    turn = along / pitch * 2 * math.pi
    stem = np.abs(d - wave * np.sin(turn)) / np.sqrt(1 + (wave * 2 * math.pi / pitch * np.cos(turn)) ** 2)
    half = along / (pitch / 2)
    n = np.floor(half)
    x, y = (half - n - 0.5) * pitch / 2, d + wave * 0.25 * (1 - 2 * (n % 2))
    leaf = np.hypot((x + y) / 0.034, (x - y) / 0.014)
    return np.maximum(smooth(width, width * 0.4, stem), smooth(1.1, 0.8, leaf))


def _diamonds(c, w):
    """0 in the middle of a diamond, 1 on its seams, for both seam directions; whole rounds, so no break at the back."""
    turns = max(round(c.width / w), 1)
    p, q = c.u * turns + c.y / w, c.u * turns - c.y / w
    return np.abs(p % 1 - 0.5) * 2, np.abs(q % 1 - 0.5) * 2


def quilt(c, w=0.34, height=0.034):
    """Padded quilting: a soft high middle that rolls down to the seams."""
    a, b = _diamonds(c, w)
    return height * (1 - a ** 2.4) * (1 - b ** 2.4)


def stitches(tone, w=0.34):
    """The dark stitch line in the seams, wide enough to read across a street."""
    seam = Tone(tone.dark, tone.dark, tone.dark, rough=0.95, metal=0.0, streak=0, mottle=0.05, shine=0, edge=0)

    def layers(c, h):
        a, b = _diamonds(c, w)
        return [(0.85 * smooth(0.90, 0.95, np.maximum(a, b)), seam)]
    return layers


def coat_sleeve(tone, r=0.585, quilted=True):
    """The arming coat's sleeve, showing between the shoulder plates and the bracer."""
    return limb("CoatSleeve", [(-0.60, r - 0.015, r - 0.015), (-0.42, r + 0.02, r + 0.02), (-0.10, r, r), (0.06, r - 0.02, r - 0.02)], FULL, 5.0, us=BOX, vs=4, tone=tone, rims="b", thick=0.05,
                relief=quilt if quilted else lambda c: 0.030 * (noise(c.x * 0.6, c.y * 2.0, 2.6, 5) - 0.5) + groove(c.eb - 0.06, 0.010, 0.007), layers=stitches(tone) if quilted else None)


def joint(tone, z, r=0.46):
    """The coat's cloth inside an elbow or knee: a drum round the hinge at height z, so a bent limb shows cloth and no gap.
    It stays inside the limb's block (half a stud, less the wear padding of ItemModels), so it never pokes through a drawn sleeve when the coat is off."""
    turn = [-24, 0, 22, 42, 60, 75, 86, 90]
    pulled = lambda c: 0.009 * np.sin(c.y * 21 + 1.4 * np.sin(c.x * 3.1)) * smooth(0.30, 0.46, c.y) * smooth(1.02, 0.86, c.v)  # a few soft pulls across the bend, none where the drum closes
    drum = limb("Joint", [(z + r * math.sin(math.radians(a)), 0.47, max(r * math.cos(math.radians(a)), 0.0006)) for a in turn], FULL, 14, us=[-180, -140, -118, -90, -62, -40, 0, 40, 62, 90, 118, 140, 180], vs=8, tone=tone, rims="", relief=pulled)
    return [drum, lining(tone)] if z == ELBOW else drum


def lining(tone, z=-0.527, wide=0.531):
    """Closes the end of a sleeve or a trouser leg with cloth, so a bent wrist shows the inside of the coat and no bare gap. Nearly
    square corners a little outside the limb's own block (half-width 0.5): a rounder cap leaves the block's rim in sight."""
    return limb("Lining", [(z + 0.11, wide - 0.003, wide - 0.003), (z, wide, wide), (z - 0.008, wide - 0.012, wide - 0.012), (z - 0.012, 0.004, 0.004)], FULL, 44, us=[-180, -135, -90, -45, 0, 45, 90, 135, 180], tone=tone, rims="", flip=True)  # one mesh row on every named height: vs=n would cut the corner off


WRIST = 0.135  # height of the hinge over the middle of the hand


def wrist(tone, r=0.54):
    """The same for a wrist, worn by the glove: its top closes over the hand and a drum round the hinge runs up into the sleeve,
    so a bent hand shows leather all the way, neither skin nor an open box. The forearm under it is a square block of half-width
    0.5 that turns about the hinge: the drum must be wider than its corners, or they come out in a hard bend (attacks: 60 degrees)."""
    seat = limb("WristSeat", [(0.085, 0.555, 0.555), (0.165, 0.555, 0.555), (0.172, 0.44, 0.44)], FULL, 7, us=[-180, -135, -90, -45, 0, 45, 90, 135, 180], tone=tone, rims="")
    turn = [6, 30, 52, 72, 90]
    pulled = lambda c: 0.012 * np.sin(c.y * 19 + 1.3 * np.sin(c.x * 3.0)) * smooth(0.04, 0.12, c.y) * smooth(1.02, 0.84, c.v)  # soft creases across the bend
    drum = limb("Wrist", [(WRIST + r * math.sin(math.radians(a)), 0.525, max(r * math.cos(math.radians(a)), 0.0006)) for a in turn], FULL, 14, us=[-180, -140, -118, -90, -62, -40, 0, 40, 62, 90, 118, 140, 180], vs=5, tone=tone, rims="", relief=pulled)
    return [seat, drum]


CUFF_RISE = 0.56  # how far a cuff climbs when it moves from the glove's space into the forearm's


COAT_PARTS = ("CoatCore", "Jack", "Coat", "CoatCollar", "CoatWaist", "Waist")  # the coat itself lies under the skirt and stays where it is


def _swung(p):
    down = np.clip(-0.93 - p[..., 2], 0.0, 0.55)
    behind, side = smooth(-0.35, 0.15, p[..., 1]), smooth(0.45, 0.95, np.abs(p[..., 0]))
    edge = side * smooth(-0.84, -0.97, p[..., 2])
    return p + np.stack([np.sign(p[..., 0]) * (0.62 * down * side + 0.09 * edge), ((0.46 + 0.14 * side) * down + 0.05 * edge) * behind, 0 * down], -1)


CLOTH_OF_LEGS = ("Quilt", "Hose", "Joint", "Bend", "Legging", "Under")


def clothed(builders):
    """The coat and the trousers run on under the plates and close over the ends of the limb: a raised arm, a kick or a roll shows
    cloth in the armpit and at the hip, not the bare block. tools/check_bare.py measures what is left open."""
    around = dict(us=[-180, -135, -90, -45, 0, 45, 90, 135, 180], rims="")

    def like(cloth):  # the same weave and seams as the cloth it carries on from; little paint, most of it is hidden
        return dict(tone=cloth.tone, relief=cloth.relief, layers=cloth.layers, weight=0.5)

    def cloth_of(names, *builds):
        for build in builds:
            parts = K._list([build()]) if build else []
            for name in names:
                for part in parts:
                    if part.name == name:
                        return part
        return None

    def pauldron(build):
        cloth = cloth_of(("CoatSleeve", "Sleeve"), build)
        top = [(-0.605, 0.500, 0.500), (-0.590, 0.509, 0.509), (0.590, 0.512, 0.512), (0.603, 0.500, 0.500), (0.607, 0.004, 0.004)]
        return K._list([build()]) + ([limb("InnerSleeve", top, FULL, 44, **like(cloth), **around)] if cloth else [])

    def cuisse(build, greave):
        cloth = cloth_of(CLOTH_OF_LEGS, build, greave)
        rows = [(-0.607, 0.004, 0.004), (-0.603, 0.498, 0.498), (-0.590, 0.509, 0.509), (0.590, 0.509, 0.509), (0.603, 0.498, 0.498), (0.607, 0.004, 0.004)]
        return K._list([build()]) + ([limb("Trouser", rows, FULL, 44, **like(cloth), **around)] if cloth else [])

    def lower(name, half, build, *others):
        cloth = cloth_of(CLOTH_OF_LEGS if name == "InnerShin" else ("Joint", "Bend", "CoatSleeve", "Sleeve"), build, *others)
        rows = [(-0.605 if name == "InnerShin" else -0.40, 0.505, 0.505), (half - 0.01, 0.507, 0.507), (half + 0.003, 0.496, 0.496), (half + 0.007, 0.004, 0.004)]
        return K._list([build()]) + ([limb(name, rows, FULL, 44, **like(cloth), **around)] if cloth else [])

    def torso(build):  # the corners of the coat are rounded, the body's are not; the ladies' bodice follows their own body
        names = {part.name for part in K._list([build()])}
        cloth = None if "Bodice" in names else cloth_of(("Jack", "Coat", "CoatCollar"), build)
        rows = [(-1.195, 1.004, 0.504), (0.795, 1.004, 0.504), (0.803, 0.99, 0.49), (0.807, 0.004, 0.004)]
        corners = dict(around, us=[-180, -116.565, -90, -63.435, 0, 63.435, 90, 116.565, 180])
        return K._list([build()]) + ([limb("CoatCore", rows, FULL, 44, **like(cloth), **corners)] if cloth else [])

    def boot(build):
        parts = K._list([build()])
        rows = [(-0.14, 0.507, 0.507), (0.147, 0.507, 0.507), (0.153, 0.496, 0.496), (0.157, 0.004, 0.004)]
        return parts + [limb("Ankle", rows, FULL, 44, tone=parts[0].tone, **around)]

    out = {}
    for metal, pieces in builders.items():
        out[metal] = dict(pieces)
        for name, build in pieces.items():
            if name in ("Pauldron", "PauldronL"):
                out[metal][name] = partial(pauldron, build)
            elif name == "Cuisse":
                out[metal][name] = partial(cuisse, build, pieces.get("Greave"))
            elif name == "Torso":
                out[metal][name] = partial(torso, build)
            elif name == "Boot":
                out[metal][name] = partial(boot, build)
            elif name == "Greave":
                out[metal][name] = partial(lower, "InnerShin", 0.60, build, pieces.get("Cuisse"))
            elif name in ("Bracer", "BracerL"):
                out[metal][name] = partial(lower, "InnerForearm", 0.525, build, pieces.get("Pauldron"))
    return out


def swinging(builders, drapes):
    """Over an arming skirt, whatever hangs from the belt swings out, most of all behind where the skirt opens: else the cloth
    cuts through the plates' lower edges."""
    def torso(build):
        parts = K._list([build()])
        for part in parts:
            if part.name not in COAT_PARTS:
                part.moves.append(_swung)
        return parts

    def skirted(metal):
        return any(kind.startswith("ArmingSkirt") for kind, _ in drapes.get(metal, ()))

    return {metal: {name: partial(torso, build) if name == "Torso" and skirted(metal) else build for name, build in pieces.items()} for metal, pieces in builders.items()}


def wristed(builders, names=("Cuff", "Bind")):
    """A cuff belongs to the forearm, not to the hand: a stiff cuff on a bent hand stands open like a box. The glove keeps the
    hand and a rounded end that runs up inside the sleeve; the cuff rings close round it on the bracer. Same meshes, same maps."""
    def cuffs_of(glove):
        return [part for part in K._list(glove()) if part.name.startswith(names)]

    def kept(glove):
        parts = [part for part in K._list(glove()) if not part.name.startswith(names)]
        if any(part.name == "Wrist" for part in parts):
            return parts
        return parts + wrist(next(part for part in parts if part.name in ("Glove", "Hand")).tone)

    def sleeved(bracer, glove):
        parts = K._list([bracer()])
        hand = next((part for part in K._list([glove()]) if part.name in ("Glove", "Hand")), None)
        for part in parts:
            if part.name == "Lining" and hand:  # in a hard bend the square end of the forearm comes out through the fist
                part.tone = hand.tone
        return parts + [_climbed(part, CUFF_RISE) for part in cuffs_of(glove)]

    def lower(name, half, build, *others):
        tone = tone_of(CLOTH_OF_LEGS if name == "InnerShin" else ("Joint", "Bend", "CoatSleeve", "Sleeve"), build, *others)
        rows = [(-0.605 if name == "InnerShin" else -0.40, 0.505, 0.505), (half - 0.01, 0.507, 0.507), (half + 0.003, 0.496, 0.496), (half + 0.007, 0.004, 0.004)]
        return K._list([build()]) + ([limb(name, rows, FULL, 44, tone=tone, **around)] if tone else [])

    out = {}
    for metal, pieces in builders.items():
        out[metal] = dict(pieces)
        for name in ("Glove", "GloveL"):
            if name in pieces and cuffs_of(pieces[name]):
                out[metal][name] = partial(kept, pieces[name])
        for name in ("Bracer", "BracerL"):
            glove = pieces.get(name.replace("Bracer", "Glove"), pieces.get("Glove"))
            if name in pieces and glove:
                out[metal][name] = partial(sleeved, pieces[name], glove)
    return out


def _climbed(part, rise):
    """Moves a cuff down into forearm space; its own ornament still reads the heights it was drawn with."""
    part.moves.append(lambda p: p - np.array([0, 0, rise]))
    part.name = "Glove" + part.name

    def at_old_height(paint):
        def run(c, *rest):
            here = c.P
            c.P = here + np.array([0, 0, rise])
            try:
                return paint(c, *rest)
            finally:
                c.P = here
        return run
    part.relief = part.relief and at_old_height(part.relief)
    part.layers = part.layers and at_old_height(part.layers)
    return part


ELBOW, KNEE = 0.26, 0.38  # height of the hinge over the middle of the lower arm and the lower leg (the R15 joint, where the two blocks overlap)


# =====================================================================================
# STEEL: the Knight of Auramvale. Plated, keeled, fluted and polished; gilt roping, blue cloth.
# =====================================================================================
ST = Tone("#98A1AC", "#F4F8FF", "#2E333C", rough=0.30, streak=0.0, mottle=0.05)
ST_DEEP = Tone("#7B8592", "#D8E2EE", "#1E2128", rough=0.36, streak=0.0, mottle=0.06)
GILT = Tone("#C79A45", "#FFE9AE", "#4A2F12", rough=0.30, mottle=0.08)
BRASS = Tone("#A8823E", "#F4D48C", "#3A260E", rough=0.38, streak=0.0, mottle=0.12)
BLUE = Tone("#2C4070", "#6079AC", "#0E152A", rough=0.88, metal=0.0, streak=0.10, mottle=0.10, shine=0, edge=0.5)
HIDE = Tone("#4A342A", "#8A6A52", "#1C120E", rough=0.68, metal=0.0, streak=0.04, mottle=0.16, shine=0.06, edge=0.6)


def gilded(sides="b", inset=0.04, more=None):
    """Layers: a gilt rolled rim on the named sides."""
    def layers(c, h):
        d = np.full_like(c.x, 9.0)
        for side, value in (("b", c.eb), ("t", c.et), ("s", c.es)):
            if side in sides:
                d = np.minimum(d, value)
        return [(1 - smooth(inset - 0.006, inset + 0.008, d), GILT)] + (more(c, h) if more else [])
    return layers


def roped(d, along, width=0.024, height=0.014, pitch=0.055):
    """A twisted rope raised along distance d = 0."""
    return ridge(d, width, height) * (0.62 + 0.38 * np.abs(np.sin(math.pi * (along / pitch + d / pitch * 0.9))))


def visor(*plates):
    """The face plates that lift together (the ^ key): a mesh of their own, with an inside, because it shows when raised."""
    for plate in plates:
        plate.tone, plate.back = replace(plate.tone, family=plate.tone.family + "@Visor"), plate.thick > 0  # solid little things, such as fangs, say thick = 0
    return list(plates)


def hinge(z, angle=-78, shift=None):
    """Where a visor turns: z = studs over the middle of the head (1.2 studs tall). ItemModels reads it in heads.
    shift = (back, up) in studs: the piece is also lifted off and laid on top of the helm."""
    move = {"shift": (0, round(shift[0] / 1.2, 3), round(shift[1] / 1.2, 3))} if shift else {}
    return {"piece": "Visor", "pivot": (0, 0, round(z / 1.2, 3)), "axis": "X", "open": angle, **move}


def steel_helm():
    skull_rows = [(0.10, 0.69, 0.705), (0.30, 0.70, 0.72), (0.50, 0.68, 0.70), (0.67, 0.59, 0.61), (0.79, 0.37, 0.39), (0.85, 0.02, 0.03)]
    angles = [-180, -170, -140, -110, -80, -50, -25, -9, 0, 9, 25, 50, 80, 110, 140, 170, 180]

    def skull_relief(c):
        th = heading(c)
        fan = flutes(near(th, 0) * (near(th, 0) < 90) + near(th, 180) * (near(th, 0) >= 90), 15, 0.016) * smooth(0.14, 0.3, c.y) * (1 - smooth(0.7, 0.95, c.y))
        keel = np.minimum(near(th, 0), near(th, 180)) / 57 * np.hypot(c.P[..., 0], c.P[..., 1])
        c.gilt = crests(np.minimum(near(th, 0), near(th, 180)), 15, 1.3) * smooth(0.15, 0.19, c.y) * (1 - smooth(0.62, 0.70, c.y)) * (keel > 0.10)
        return np.where(keel < 0.055, 0, fan) + ridge(keel, 0.05, 0.02) + groove(keel - 0.062, 0.014, 0.008) + groove(c.eb - 0.10, 0.012, 0.006)
    parts = [limb("Skull", skull_rows, FULL, 2.7, us=angles, vs=6, tone=ST, relief=skull_relief, rims="", layers=lambda c, h: [(c.gilt, GILT)],
                  bulge=lambda th, z: 0.055 * np.clip(1 - np.minimum(near(th, 0), near(th, 180)) / 13, 0, 1))]

    # the visor: drawn to a prow, sights cut under a heavy brow, breaths on both cheeks
    vz = [-0.62, -0.42, -0.13, 0.02, 0.075, 0.20]
    prow = K.PchipInterpolator(vz, [0.10, 0.20, 0.30, 0.20, 0.17, 0.05])
    rows = [(z, 0.70, 0.715) for z in vz]

    def visor_relief(c):
        z, side = c.P[..., 2], np.abs(c.x)
        sight = smooth(0.028, 0.020, np.abs(z - 0.045 - 0.05 * side)) * smooth(0.055, 0.075, side) * smooth(0.60, 0.57, side)
        lip = ridge(np.abs(z - 0.045 - 0.05 * side) - 0.045, 0.016, 0.012) * smooth(0.64, 0.6, side)
        breath = np.zeros_like(z)
        for k in range(5):
            cx = 0.17 + 0.075 * k
            breath = np.maximum(breath, smooth(0.015, 0.009, np.abs(side - cx)) * smooth(0.10 - 0.008 * k, 0.09 - 0.008 * k, np.abs(z + 0.27 + 0.02 * k)))
        c.sight, c.breath = sight, breath
        chin = line(side, z, [(0.05, -0.47), (0.55, -0.42)])
        below = z + 0.545 - 0.085 * side
        c.vine = tendrils(below, side, 0.022, 0.20, 0.010) * smooth(0.05, 0.08, side) * smooth(0.60, 0.55, side)  # engraved along the chin
        c.gold = np.maximum(smooth(0.013, 0.008, chin), smooth(0.013, 0.008, np.abs(np.abs(z - 0.045 - 0.05 * side) - 0.050)) * smooth(0.64, 0.61, side))  # the chin line and both lips of the sight
        return lip - 0.02 * sight - 0.016 * breath - 0.010 * c.vine + border(c, sides="b")[0] + ridge(side, 0.022, 0.012) + groove(chin, 0.014, 0.008)
    parts += visor(limb("Visor", rows, (-80, 80), 2.7, us=[-80, -62, -42, -22, -7, 0, 7, 22, 42, 62, 80], vs=[0, 0.24, 0.55, 0.66, 0.78, 1], tone=ST, relief=visor_relief, thick=0.05,
                      bulge=lambda th, z: prow(z) * np.clip(1 - near(th, 0) / 80, 0, 1) ** 1.25,
                      low=lambda th: 0.10 * smooth(20, 80, near(th, 0)),
                      layers=lambda c, h: [(np.maximum(0.85 * c.vine, c.gold), GILT)] + gilded("b")(c, h) + [(np.maximum(c.sight, c.breath), BLACK)]))

    def nape_relief(c):
        saw = (c.y - 0.02) % 0.155
        return np.where(c.y < 0.49, 0.022 * (1 - saw / 0.155) - 0.012 * (saw < 0.012), 0) + border(c, sides="b")[0] * 1.0
    parts.append(limb("Nape", [(-0.615, 0.755, 0.80), (-0.45, 0.715, 0.735), (-0.2, 0.69, 0.70), (0.16, 0.69, 0.705)], (72, 288), 2.7, us=9, vs=4, tone=ST, relief=nape_relief, layers=gilded("b")))
    parts.append(limb("Brow", [(0.13, 0.715, 0.735), (0.175, 0.735, 0.755), (0.225, 0.715, 0.735)], FULL, 2.7, us=17, vs=3, tone=GILT, rims="",
                      relief=lambda c: roped(c.y - c.height / 2, c.x, 0.05, 0.014, 0.085)))
    boss = [(1, 0), (0.98, 0.05), (0.62, 0.055), (0.5, 0.085), (0, 0.10)]
    for s in (-1, 1):
        parts.append(disc("Pivot", (s * 0.70, -0.09, 0.10), (s, -0.12, 0), 0.115, boss, ST, 10, relief=lambda c: flutes(c.u, 1 / 8, 0.012) * smooth(0.03, 0.05, c.y) * smooth(0.13, 0.11, c.y),
                          layers=lambda c, h: [(smooth(0.12, 0.125, c.y), GILT)]))
    parts.append(disc("GemRim", (0, -0.79, 0.30), (0, -1, 0.25), 0.062, [(1, -0.03), (1, 0.03), (0.7, 0.035), (0, 0.02)], GILT, 8))
    parts.append(disc("Gem", (0, -0.80, 0.30), (0, -1, 0.25), 0.042, [(1, 0.03), (0.7, 0.05), (0, 0.055)], GEM, 8))
    return parts


def steel_torso():
    core = [(-0.62, 1.0, 0.535), (-0.3, 1.01, 0.545), (0.3, 1.015, 0.585), (0.62, 1.01, 0.565), (0.80, 0.985, 0.525), (0.845, 0.82, 0.42), (0.85, 0.45, 0.25)]

    def back_relief(c):
        th, z = heading(c), c.P[..., 2]
        behind = near(th, 180) < 75
        x = c.P[..., 0]
        fan = flutes(x / (0.62 + 0.55 * np.clip(z + 0.6, 0, 1.4)), 0.17, 0.014) * smooth(-0.45, -0.3, z) * smooth(0.55, 0.4, z) * (np.abs(x) > 0.05)
        blade = line(np.abs(x), z, [(0.0, -0.05), (0.35, 0.15), (0.78, 0.55)])
        return behind * (fan * 0.9 + ridge(np.abs(x), 0.045, 0.02) + groove(blade, 0.02, 0.012)) + groove(z - 0.62, 0.014, 0.008)
    parts = [limb("Cuirass", core, FULL, 7, us=[-180, -160, -140, -118, -100, -80, -62, -40, 0, 40, 62, 80, 100, 118, 140, 160, 180], vs=7, tone=ST, relief=back_relief, rims="b", bulge=lambda th, z: -0.05 * window(th, 180, 42, 18))]  # flat where the cape and long hair lie

    rows = [(-0.50, 1.0, 0.60), (-0.2, 1.0, 0.70), (0.10, 1.0, 0.765), (0.36, 0.99, 0.745), (0.60, 0.97, 0.655), (0.75, 0.95, 0.575)]

    def breast_relief(c):
        x, z = c.P[..., 0], c.P[..., 2]
        a = np.abs(x)
        fan = flutes(a / (0.36 + 0.62 * np.clip(z + 0.35, 0, 1)), 0.2, 0.017) * smooth(-0.3, -0.05, z) * smooth(0.50, 0.38, z + 0.16 * a) * smooth(0.07, 0.11, a)
        rim, _ = border(c, 0.05, 0.028, 0.016, "tl")
        c.gilt = crests(a / (0.36 + 0.62 * np.clip(z + 0.35, 0, 1)), 0.2, 0.014) * smooth(0.02, 0.10, z) * smooth(0.50, 0.44, z + 0.16 * a) * smooth(0.09, 0.12, a)
        band = groove(c.et - 0.125, 0.012, 0.008) + 0.35 * roped(c.et - 0.088, c.x, 0.022, 0.012, 0.06)
        return fan + rim + band + ridge(a, 0.03, 0.016)
    ang = [-62, -50, -36, -20, -7, 0, 7, 20, 36, 50, 62]
    parts.append(limb("Breast", rows, (-62, 62), 4.0, us=ang, vs=6, tone=ST, relief=breast_relief, thick=0.06, layers=gilded("t", 0.055, lambda c, h: [(c.gilt, GILT)]),
                      sides=K.PchipInterpolator([0, 0.45, 0.7, 0.88, 1], [0, 0, 4, 12, 20]), high=lambda th: -0.09 * (1 - smooth(0, 34, near(th, 0))),
                      bulge=lambda th, z: 0.075 * np.clip(1 - near(th, 0) / 38, 0, 1) * smooth(-0.6, 0.0, z) * (1 - 0.8 * smooth(0.45, 0.75, z))))

    def plackart_relief(c):
        x, z = c.P[..., 0], c.P[..., 2]
        a = np.abs(x)
        fan = flutes(a / (0.30 + 0.75 * np.clip(z + 0.62, 0, 1)), 0.21, 0.016) * smooth(-0.56, -0.42, z) * smooth(0.075, 0.12, c.et) * smooth(0.05, 0.09, a)
        c.vine = tendrils(c.et - 0.105, c.x, 0.022, 0.24, 0.010) * smooth(0.05, 0.09, a)
        return fan * smooth(0.14, 0.18, c.et) - 0.010 * c.vine + border(c, 0.045, 0.024, 0.014, "t")[0] + ridge(a, 0.03, 0.018)
    crest = lambda th: 0.30 * np.clip(1 - near(th, 0) / 46, 0, 1) ** 1.5 - 0.10 * np.sin(math.pi * np.clip(near(th, 0) / 60, 0, 1)) ** 2
    parts.append(limb("Plackart", [(-0.64, 1.0, 0.64), (-0.35, 1.01, 0.75), (-0.08, 1.015, 0.835)], (-62, 62), 4.0, us=[-62, -50, -38, -26, -14, -6, 0, 6, 14, 26, 38, 50, 62], vs=4, tone=ST_DEEP,
                      relief=plackart_relief, high=crest, thick=0.05, layers=gilded("t", 0.045, lambda c, h: [(0.85 * c.vine, GILT)]),
                      bulge=lambda th, z: 0.085 * np.clip(1 - near(th, 0) / 38, 0, 1) * smooth(-0.75, 0.0, z)))

    parts.append(limb("Belt", [(-0.685, 1.0, 0.665), (-0.61, 1.0, 0.70), (-0.535, 1.0, 0.69)], FULL, 5, us=13, vs=3, tone=HIDE, rims="", bulge=lambda th, z: -0.11 * window(th, 180, 40, 20),
                      relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.045, 0.008, 0.006) + rivets(((c.x + 0.09) % 0.18) - 0.09, c.y, [(0, c.height / 2)], 0.022, 0.016),
                      layers=lambda c, h: [(smooth(0.024, 0.02, np.hypot(((c.x + 0.09) % 0.18) - 0.09, c.y - c.height / 2)), GILT)]))
    # the clasp: a gilt rose with the set's stone in it
    parts.append(disc("ClaspRim", (0, -0.735, -0.61), (0, -1, 0), 0.150, [(1, -0.05), (1, 0.03), (0.78, 0.05), (0.55, 0.035), (0, 0.03)], GILT, 14, edge=lambda a: 0.90 + 0.10 * np.abs(np.cos(np.radians(a * 4))), relief=lambda c: 0.35 * roped(c.y - 0.12, c.u * 0.9, 0.03, 0.02, 0.05)))
    parts.append(disc("ClaspStone", (0, -0.760, -0.61), (0, -1, 0), 0.080, [(1, 0.02), (0.7, 0.055), (0, 0.065)], GEM, 8))
    # the fauld: four lames sliding on rivets, drawn to a point in front
    for i in range(4):
        z, b = -0.63 - 0.155 * i, (0.60, 0.69, 0.73, 0.77)[i]  # room for the tabard hanging from under them
        last = i == 3

        def lame(c, last=last):
            a = np.abs(c.x)
            studs = rivets(np.abs(c.P[..., 0]), c.y, [(0.12, 0.13), (0.62, 0.13)], 0.02, 0.014)
            return border(c, 0.036, 0.02, 0.012, "b")[0] + studs + ridge(near(heading(c), 0) / 57 * 0.65, 0.03, 0.014)
        parts.append(limb(f"Fauld{i}", [(z - (0.27 if last else 0.215), 1.0, b + 0.07), (z - 0.06, 1.0, b + 0.035), (z, 0.99, b)], FULL, 5, us=[-180, -150, -120, -90, -60, -34, -14, 0, 14, 34, 60, 90, 120, 150, 180], vs=3,
                          tone=ST if i % 2 == 0 else ST_DEEP, relief=lame, rims="b", thick=0.035, layers=gilded("b", 0.036),
                          bulge=lambda th, z: -(0.04 + 0.18 * smooth(-0.62, -1.1, z)) * window(th, 180, 45, 20),
                          low=lambda th: -0.075 * np.clip(1 - near(th, 0) / 34, 0, 1) - 0.03 * np.clip(1 - near(th, 180) / 34, 0, 1)))
    # tassets: two keeled shields hung on straps over the thighs
    for s in (-1, 1):
        def tasset(c):
            a = np.abs(c.u - 0.5) * 2
            c.gilt = crests(a, 0.36, 0.03) * smooth(0.09, 0.14, c.e)
            return border(c, 0.05, 0.026, 0.015)[0] + flutes(a, 0.36, 0.014) * smooth(0.09, 0.14, c.e) + rivets(c.x, c.y, [(0, c.height - 0.09)], 0.025, 0.02)
        parts.append(panel(f"Tasset{s}", (s * 0.50, -0.845, 0), [(-1.62, 0.14, -0.075), (-1.44, 0.29, -0.07), (-1.22, 0.33, -0.045), (-1.04, 0.31, 0.0)], ST, us=5, bow=0.05, keel=0.07, relief=tasset,
                           low=lambda t: 0.09 * np.abs(t), high=lambda t: -0.03 * np.abs(t), layers=gilded("bts", 0.05, lambda c, h: [(c.gilt, GILT)]), back=True, thick=0.035))
        parts.append(ribbon(f"Hanger{s}", [(s * 0.50, -0.925, -1.12), (s * 0.50, -0.890, -0.92), (s * 0.50, -0.790, -0.74)], 0.09, HIDE, across=(1, 0, 0), vs=2, thick=0.02, flip=True))
    # the brass wreath is the cape's collar: two flat sprays of laurel from clasp to clasp
    for s in (-1, 1):
        stem = lambda k, s=s: np.array([s * (0.70 - 0.64 * k), 0.615 + 0.012 * math.sin(math.pi * k), 0.70 - 0.10 * math.sin(math.pi / 2 * k)])
        for i in range(7):
            k = (i + 0.2) / 7
            root, ahead = stem(k), stem(k + 0.14)
            lean = np.array([0, 0, 0.085 if i % 2 else -0.085])
            parts.append(shard(f"Leaf{s}{i}", root, ahead + (ahead - root) * 0.55 + lean, 0.125, BRASS, out=(0, 1, 0.15), thick=0.022, vs=(0, 0.5, 1), rims="", relief=lambda c: groove(c.x, 0.012, 0.006)))
        parts.append(disc(f"Clasp{s}", (s * 0.75, 0.60, 0.68), (s * 0.12, 1, 0.12), 0.135, [(1, -0.05), (1, 0.03), (0.72, 0.05), (0.42, 0.045), (0.36, 0.075), (0, 0.085)], BRASS, 10,
                          relief=lambda c: flutes(c.u, 1 / 8, 0.014) * smooth(0.09, 0.11, c.y) * smooth(0.18, 0.16, c.y)))
    parts.append(disc("GemRim", (0, -0.735, 0.50), (0, -1, 0.35), 0.085, [(1, -0.04), (1, 0.03), (0.72, 0.04), (0, 0.02)], GILT, 8, relief=lambda c: 0.35 * roped(c.y - 0.09, c.u * 0.5, 0.03, 0.02, 0.05)))
    parts.append(disc("Gem", (0, -0.75, 0.505), (0, -1, 0.35), 0.058, [(1, 0.02), (0.7, 0.055), (0, 0.06)], GEM, 8))
    parts.append(limb("CoatCollar", [(0.72, 0.72, 0.56), (0.82, 0.74, 0.60), (0.90, 0.67, 0.55), (0.89, 0.52, 0.42)], FULL, 3, us=17, vs=4, tone=BLUE, rims="", relief=lambda c: 0.012 * np.sqrt(np.abs(np.sin(c.u * math.pi * 22)))))
    return parts


def steel_pauldron(left=False):
    rows = [(0.10, 0.70, 0.70), (0.30, 0.735, 0.725), (0.50, 0.715, 0.70), (0.68, 0.59, 0.585), (0.80, 0.38, 0.38), (0.86, 0.003, 0.003)]
    inner = lambda th: 0.53 * window(th, -90, 38, 24)
    angles = [-180, -150, -128, -108, -90, -72, -52, -30, 0, 30, 52, 72, 90, 108, 128, 150, 180]

    def cap(c):
        th = heading(c)
        out = near(th, 90)
        fan = flutes(out, 18, 0.024) * smooth(0.10, 0.20, c.eb) * smooth(0.12, 0.34, c.et) * smooth(118, 100, out)
        keep = groove(np.abs(out - 117) / 57 * 0.7, 0.014, 0.010) * smooth(0.12, 0.3, c.et)
        c.gilt = crests(out, 18, 1.2) * smooth(0.14, 0.20, c.eb) * smooth(0.34, 0.40, c.et) * smooth(112, 104, out)
        return fan + keep + border(c, 0.045, 0.028, 0.018, "b")[0]
    parts = [limb("Cap", rows, FULL, 3.6, us=angles, vs=6, tone=ST, relief=cap, low=inner, rims="b", thick=0.05, layers=gilded("b", 0.05, lambda c, h: [(c.gilt, GILT)]),
                  bulge=lambda th, z: 0.03 * np.clip(1 - near(th, 90) / 9, 0, 1))]
    parts.append(coat_sleeve(BLUE, 0.53 if left else 0.575))
    for i in range(1 if left else 2):
        z, r = 0.20 - 0.165 * i, 0.655 - 0.022 * i

        def lame(c, i=i):
            out = near(heading(c), 90)
            return border(c, 0.036, 0.02, 0.012, "b")[0] + rivets(c.es, c.y, [(0.10, 0.13)], 0.022, 0.016) + ridge(out / 57 * r, 0.03, 0.014)
        parts.append(limb(f"Lame{i}", [(z - 0.235, r + 0.035, r + 0.03), (z - 0.05, r + 0.005, r), (z + 0.02, r - 0.03, r - 0.035)], (-38, 218), 4.0, us=[-38, -20, 8, 36, 62, 78, 90, 102, 118, 144, 172, 200, 218], vs=3, tone=ST_DEEP if i % 2 == 0 else ST,
                          relief=lame, rims="blr", thick=0.035, layers=gilded("b", 0.036),
                          low=lambda th: -0.06 * np.clip(1 - near(th, 90) / 34, 0, 1)))
    # the haute-piece: a guard raised toward the neck
    def guard(c):
        return border(c, 0.045, 0.026, 0.016, "tl")[0] + flutes(c.x, 0.16, 0.012) * smooth(0.09, 0.14, c.e)
    parts.append(limb("Guard", [(0.70, 0.52, 0.54), (0.86, 0.60, 0.60), (1.04, 0.66, 0.64)], (-150, -30), 2.6, us=9, vs=3, tone=ST, relief=guard, layers=gilded("ts", 0.045), back=True, thick=0.035,
                      high=lambda th: -0.22 * smooth(18, 60, near(th, -90)), bulge=None))
    return parts


def steel_bracer(left=False):
    def arm(c):
        out = near(heading(c), 90) / 57 * 0.58
        spear = line(out, c.y, [(0.0, 0.16), (0.13, 0.42), (0.0, 0.76)])
        inner = np.abs(near(heading(c), 90) - 90) / 57 * 0.58
        c.gilt = smooth(0.014, 0.008, spear)
        return ridge(out, 0.035, 0.016) + ridge(spear, 0.018, 0.010) + groove(spear - 0.028, 0.012, 0.008) + flutes(out - 0.24, 0.13, 0.014) * smooth(0.20, 0.24, out) * smooth(0.44, 0.40, out) * smooth(0.22, 0.30, c.eb) * smooth(0.12, 0.2, c.et) \
            + border(c, 0.04, 0.022, 0.013, "tb")[0] + groove(inner, 0.012, 0.010)
    parts = [limb("Vambrace", [(-0.50, 0.56, 0.56), (-0.15, 0.575, 0.575), (0.18, 0.61, 0.615), (0.36, 0.60, 0.60)], FULL, 6, us=BOX, vs=4, tone=ST, relief=arm, rims="t", layers=gilded("tb", 0.036, lambda c, h: [(c.gilt, GILT)]),
                  bulge=lambda th, z: 0.035 * np.clip(1 - near(th, 90) / 31, 0, 1))]
    swell = 0.55 if left else 1.0  # a flatter elbow under the arm cloak
    cop = [(z, 0.60 + (r - 0.60) * swell, 0.60 + (r - 0.60) * swell) for z, r in ((0.22, 0.645), (0.36, 0.71), (0.50, 0.70), (0.60, 0.60))]
    parts.append(limb("Cop", cop, (40, 230), 5, us=[40, 47, 60, 90, 120, 135, 150, 180, 205, 222, 230], vs=4, tone=ST_DEEP, relief=lambda c: border(c, 0.036, 0.02, 0.012)[0] + ridge(c.y - c.height * 0.5, 0.03, 0.012), rims="btlr", layers=gilded("tbs", 0.032)))
    fan_edge = lambda a: 0.80 + 0.20 * np.abs(np.cos(np.radians(a * 5))) ** 0.6 + 0.10 * np.cos(np.radians(a))
    if not left:
        parts.append(disc("Couter", (0.695, 0.05, 0.38), (1, 0.12, 0.0), 0.265, [(1, -0.01), (0.8, 0.055), (0.42, 0.06), (0.36, 0.105), (0, 0.13)], ST, 20, edge=fan_edge, thick=0.03, rims="b",
                      relief=lambda c: flutes(c.u, 0.1, 0.022) * smooth(0.02, 0.06, c.eb) * smooth(0.20, 0.13, c.y) + border(c, 0.03, 0.018, 0.012, "b")[0], layers=lambda c, h: [(1 - smooth(0.03, 0.036, c.eb), GILT), (smooth(0.215, 0.22, c.y), GILT)]))
    parts.append(joint(BLUE, ELBOW))
    return parts


def steel_glove():
    def cuff(c):
        out = near(heading(c), 90)
        return flutes(c.x, 0.21, 0.02) * smooth(0.10, 0.18, c.et) * smooth(0.02, 0.10, c.y) + border(c, 0.045, 0.026, 0.016, "t")[0]
    parts = [limb("Cuff", [(0.0, 0.615, 0.615), (0.14, 0.625, 0.625), (0.32, 0.675, 0.675), (0.50, 0.755, 0.755)], FULL, 5.0, us=BOX, vs=4, tone=ST, relief=cuff, rims="t", back=True, thick=0.035,
                  layers=gilded("t", 0.05), low=None, high=lambda th: 0.10 * np.clip(1 - near(th, 90) / 60, 0, 1) - 0.12 * window(th, -90, 30, 30))]

    def hand(c):
        z, th = c.P[..., 2], heading(c)
        side = np.where(near(th, 90) < 50, c.P[..., 1], 9.0)
        step = 0.012 * (1 - ((z + 0.18) % 0.085) / 0.085)
        fingers = groove(np.abs((side + 0.25) % 0.26 - 0.13), 0.02, 0.022) * smooth(-0.02, -0.05, z)
        knuckle = rivets((side + 0.38) % 0.26 - 0.13, z, [(0, -0.015)], 0.055, 0.035) * (np.abs(side) < 0.5)
        return step * smooth(0.03, 0.0, z) + fingers + knuckle
    parts.append(limb("Hand", [(-0.205, 0.003, 0.003), (-0.195, 0.52, 0.52), (-0.12, 0.575, 0.575), (0.08, 0.57, 0.57)], FULL, 6, us=BOX, vs=4, tone=ST_DEEP, relief=hand, rims="",
                      layers=lambda c, h: [(smooth(0.058, 0.05, np.hypot((np.where(near(heading(c), 90) < 50, c.P[..., 1], 9.0) + 0.38) % 0.26 - 0.13, c.P[..., 2] + 0.015)) * (near(heading(c), 90) < 42), GILT)]))
    return parts


def knee(tone, trim, rim, wing_edge, flute=0.02, z=0.60):
    """A knee cop with a fan on its outer side."""
    cop = limb("Knee", [(z - 0.24, 0.60, 0.665), (z - 0.10, 0.62, 0.745), (z + 0.04, 0.625, 0.785), (z + 0.16, 0.62, 0.73), (z + 0.24, 0.61, 0.665)], (-76, 84), 5, us=[-76, -56, -44, -26, 0, 26, 44, 56, 84], vs=5, tone=tone, rims="btlr", thick=0.04,
               bulge=lambda th, h: 0.05 * np.clip(1 - near(th, 0) / 26, 0, 1) * np.clip(1 - np.abs(h - z) / 0.24, 0, 1),
               relief=lambda c: border(c, 0.036, 0.02, 0.013)[0] + ridge(c.y - c.height / 2, 0.028, 0.013), layers=rim("bt", 0.036))
    fan = disc("KneeFan", (0.655, -0.12, z), (1, -0.15, 0), 0.22, [(1, 0.0), (0.8, 0.045), (0.4, 0.05), (0.34, 0.085), (0, 0.10)], tone, 16, edge=wing_edge, thick=0.03, rims="b",
               relief=lambda c: flutes(c.u, 0.125, flute) * smooth(0.02, 0.06, c.eb) * smooth(0.17, 0.11, c.y), layers=lambda c, h: [(1 - smooth(0.028, 0.034, c.eb), trim), (smooth(0.18, 0.185, c.y), trim)])
    return [cop, fan]


def steel_greave():
    def shin(c):
        a = np.abs(c.x)
        flare = line(a, c.y, arched([(0.0, 0.10), (0.10, 0.30), (0.17, 0.60), (0.36, 0.84)]))
        wing = line(a, c.y, arched([(0.34, 0.10), (0.41, 0.42), (0.62, 0.80)]))
        c.gilt = smooth(0.016, 0.009, np.minimum(flare, wing))
        side = near(heading(c), 90)
        rear = near(heading(c), 180) / 57 * 0.6
        calf = smooth(0.12, 0.24, c.eb) * smooth(0.22, 0.32, c.et)
        behind = groove(rear, 0.014, 0.012) + flutes(rear - 0.21, 0.17, 0.020) * smooth(0.17, 0.165, np.abs(rear - 0.21)) * calf
        return behind + ridge(a, 0.035, 0.018) + ridge(flare, 0.02, 0.012) + groove(flare - 0.032, 0.014, 0.009) + ridge(wing, 0.018, 0.010) + groove(wing - 0.03, 0.013, 0.008) \
            + border(c, 0.045, 0.024, 0.014, "bt")[0] + groove(c.et - 0.125, 0.012, 0.008) + 0.7 * roped(c.et - 0.09, c.x, 0.022, 0.012, 0.06) + groove(side / 57 * 0.6, 0.012, 0.010)
    parts = [limb("Greave", [(-0.60, 0.60, 0.61), (-0.45, 0.565, 0.565), (-0.10, 0.585, 0.605), (0.18, 0.60, 0.625), (0.42, 0.575, 0.59)], FULL, 6, us=BOX, vs=5, tone=ST, relief=shin, rims="", layers=gilded("bt", 0.040, lambda c, h: [(c.gilt, GILT)]),
                  bulge=lambda th, z: 0.085 * np.clip(1 - near(th, 0) / 45, 0, 1) * smooth(-0.62, -0.2, z) * (1 - 0.5 * smooth(0.2, 0.42, z)))]
    edge = lambda a: 0.80 + 0.20 * np.abs(np.cos(np.radians(a * 4))) ** 0.6 + 0.08 * np.cos(np.radians(a))
    parts += knee(ST_DEEP, GILT, gilded, edge)
    parts.append(joint(BLUE, KNEE))
    return parts


def steel_cuisse():
    def thigh(c):
        fan = flutes(c.x - 0.1, 0.17 + 0.05 * c.y, 0.018) * smooth(0.16, 0.26, c.eb) * smooth(0.16, 0.24, c.et) * smooth(0.12, 0.2, c.es)
        return fan + border(c, 0.045, 0.024, 0.014)[0] + 0.7 * roped(c.et - 0.10, c.x, 0.022, 0.012, 0.06)
    plate = limb("Cuisse", [(-0.50, 0.565, 0.575), (-0.1, 0.585, 0.61), (0.22, 0.585, 0.615), (0.34, 0.57, 0.585)], (-78, 118), 6, us=[-78, -59, -45, -31, 0, 31, 45, 59, 90, 118], vs=4, tone=ST, relief=thigh, rims="tlr", layers=gilded("t", 0.045),
                 bulge=lambda th, z: 0.03 * np.clip(1 - near(th, 15) / 20, 0, 1), high=lambda th: 0.07 * smooth(20, 90, near(th, -60) - 40))
    straps = [limb(f"Strap{i}", [(z, 0.555, 0.555), (z + 0.09, 0.555, 0.555)], (112, 285), 7, us=6, vs=2, tone=HIDE, rims="", relief=lambda c: groove(c.eb - 0.012, 0.007, 0.005) + groove(c.et - 0.012, 0.007, 0.005)) for i, z in enumerate((-0.32, 0.05))]
    return [plate] + straps


def shoe(name, tone, rows, relief=None, layers=None, us=9, square=3.2, vs=None, sole=-0.158, closed=False):
    """A foot cover: rows = [(y, half width, height)] heel to toe, an arch from sole to sole;
    closed adds the sole itself."""
    t = np.linspace(0, 1, len(rows))
    fy, fw, fh = (K.PchipInterpolator(t, [r[k] for r in rows]) for k in range(3))

    def base(u, v):
        a = math.pi * u
        c, s = np.cos(a), np.sin(a)
        e = 2 / square
        return np.stack([np.sign(c) * np.abs(c) ** e * fw(v), fy(v), sole + np.abs(s) ** e * fh(v)], -1)
    under = lambda u, v: np.stack([(1 - 2 * u) * fw(v), fy(v), np.full_like(u, sole)], -1)
    return [surface(name, base, us, vs or len(rows), tone, relief=relief, layers=layers, rims="", flip=False)] + ([surface(name + "Sole", under, 2, vs or len(rows), HIDE, rims="", flip=True)] if closed else [])


STEEL_SHOE = [(0.57, 0.40, 0.02), (0.565, 0.50, 0.30), (0.50, 0.555, 0.40), (0.05, 0.57, 0.43), (-0.42, 0.575, 0.385), (-0.72, 0.50, 0.29), (-0.93, 0.36, 0.17), (-0.99, 0.24, 0.002)]


def steel_boot():
    def lames(c):
        y = c.P[..., 1]
        step = np.where(y < 0.12, 0.018 * (((-y + 0.12) % 0.16) / 0.16), 0) * smooth(-0.86, -0.78, y)
        return step + ridge(c.P[..., 0], 0.035, 0.018) * smooth(0.1, 0.0, y) * smooth(-0.90, -0.80, y) + groove(c.P[..., 2] + 0.075, 0.016, 0.012) * smooth(-0.92, -0.84, y) + rivets(np.abs(c.P[..., 0]) - 0.36, (y + 0.42) % 0.32 - 0.16, [(0, 0)], 0.022, 0.012) * (y < 0.1)
    return [shoe("Sabaton", ST, STEEL_SHOE, lames, lambda c, h: [(smooth(-0.078, -0.084, c.P[..., 2]), HIDE)], us=ARCH, closed=True)]


# =====================================================================================
# COPPER: the Wayfarer's Bronze of the vineyard roads. Beaten cold from sheet into bowls and
# discs, scrolls raised from behind, brass wire rolled into every rim, green where hands never rub.
# =====================================================================================
CU = Tone("#AC6239", "#FFCFA0", "#43190D", rough=0.36, streak=0.0, mottle=0.14, patina="#5C9A84", patina_amount=0.85)
CU_DEEP = Tone("#8A4A2C", "#E8AA7C", "#32120A", rough=0.42, streak=0.0, mottle=0.16, patina="#5C9A84", patina_amount=1.0)
WIRE = Tone("#D0A650", "#FFF0BC", "#543812", rough=0.30, mottle=0.08)
TAN = Tone("#7A4A2C", "#B98658", "#2E1A0E", rough=0.70, metal=0.0, streak=0.04, mottle=0.18, shine=0.06, edge=0.6)
OCHRE = Tone("#A87A3C", "#DDB878", "#3E2910", rough=0.9, metal=0.0, streak=0.08, mottle=0.10, shine=0, edge=0.4)
WOOL = Tone("#6E4A3A", "#A88470", "#2A1812", rough=0.95, metal=0.0, streak=0.10, mottle=0.16, shine=0, edge=0.4)


def beaten(c, seed=3, depth=1.0):
    """Soft uneven hammer marks: shallow, mixed sizes, never in rows."""
    where = c.P if hasattr(c, "P") else np.stack([c.x, c.y, 0 * c.x], -1)
    patch = smooth(0.35, 0.65, K.noise3(where, 1.7, seed + 7))
    dish = lambda size, deep, n: -deep * np.clip(1 - (K.cells3(where, size, n) / 0.80) ** 2, 0, 1)  # in space: on a dome unrolled marks draw out into grain
    return depth * (dish(0.21, 0.0080, seed) * (0.4 + 0.6 * patch) + dish(0.12, 0.0040, seed + 1) * (1 - 0.7 * patch))


def wired(sides="b", inset=0.036, tone=None, more=None):
    """Layers: brass wire in the rolled rim."""
    def layers(c, h):
        d = np.full_like(c.x, 9.0)
        for side, value in (("b", c.eb), ("t", c.et), ("s", c.es)):
            if side in sides:
                d = np.minimum(d, value)
        return [(1 - smooth(inset - 0.006, inset + 0.008, d), tone or WIRE)] + (more(c, h) if more else [])
    return layers


def bowl(name, at, out, radius, height=0.13, rings=(0.62,), scroll=0, tone=CU, segs=16, seed=3, up=(0, 0, 1), boss=0.2):
    """A beaten bowl-disc: a domed centre, raised rings, a wired rim and, if asked, `scroll` whorls between rings."""
    def relief(c):
        q = 1 - c.y / c.height  # 1 at the rim, 0 in the middle
        r = q * radius
        a = c.u * 2 * math.pi
        h = beaten(SimpleNamespace(x=r * np.sin(a), y=r * np.cos(a)), seed) * smooth(boss * 0.9, boss * 1.3, q)
        for k in rings:
            h = h + ridge(r - k * radius, 0.022, 0.013) + groove(np.abs(r - k * radius) - 0.032, 0.012, 0.007)
        if scroll:
            mid = (rings[0] + 0.92) / 2 * radius if len(rings) == 1 else (rings[0] + rings[1]) / 2 * radius
            size = min((0.92 - rings[0]) * radius / 2, math.pi * mid / scroll) * 0.92
            arc = ((c.u * scroll) % 1 - 0.5) * 2 * math.pi * mid / scroll
            h = h + ridge(whorl(arc, r - mid, 0, 0, size, 2.0), 0.011, 0.009)
        return h + ridge(r - radius * 0.965, 0.026, 0.015) + ridge(np.maximum(r - boss * radius + 0.02, 0), 0.03, 0.012) * (q < boss)
    return disc(name, at, out, radius, [(1, 0), (0.93, 0.035), (0.70, height * 0.55), (0.42, height * 0.80), (boss + 0.02, height * 0.86), (boss, height * 1.12), (0, height * 1.28)], tone, segs, up=up, relief=relief,
                layers=lambda c, h: [(smooth(0.045, 0.035, c.y), WIRE), (smooth(boss * 1.06, boss, 1 - c.y / c.height), WIRE)], rims="b", thick=0.05)


def strips(name, z_top, z_low, r_top, r_low, tone, count=22, n=6, b_top=None, b_low=None, span=FULL, point=0.05, stud=WIRE):
    """A skirt of hanging leather strips, each stitched and studded; one sheet, cut by paint and hem."""
    us = np.linspace(span[0], span[1], count + 1)
    b_top, b_low = b_top or r_top, b_low or r_low

    def relief(c):
        k = c.u * count
        d = np.abs(k % 1 - 0.5) * 2
        w = c.width / count
        rise = 0.012 * (np.floor(k) % 2)
        return rise - 0.04 * smooth(0.86, 0.97, d) + groove((1 - d) * w / 2 - 0.035, 0.008, 0.005) + rivets(((k % 1) - 0.5) * w, c.y, [(0, 0.075), (0, c.height * 0.55)], 0.024, 0.018)

    def layers(c, h):
        k = c.u * count
        w = c.width / count
        spot = np.minimum(np.hypot(((k % 1) - 0.5) * w, c.y - 0.075), np.hypot(((k % 1) - 0.5) * w, c.y - c.height * 0.55))
        return [(smooth(0.94, 0.98, np.abs(k % 1 - 0.5) * 2), BLACK), (smooth(0.030, 0.022, spot), stud)]
    return limb(name, [(z_low, r_low, b_low), ((z_top + z_low) / 2, (r_top + r_low) / 2, (b_top + b_low) / 2), (z_top, r_top, b_top)], span, n, us=us, vs=2, tone=tone, relief=relief, layers=layers, rims="b", thick=0.03, back=False)


def copper_helm():
    """A Phrygian war helm: the crown beaten forward into a curled peak, almond sights under raised
    brows, a strong nose and full cheeks with a scroll on each."""
    rows = [(0.06, 0.69, 0.71), (0.28, 0.705, 0.735), (0.50, 0.685, 0.715), (0.68, 0.585, 0.61), (0.82, 0.38, 0.42), (0.92, 0.17, 0.22), (0.965, 0.02, 0.03)]

    def lean(p):
        k = np.clip(p[..., 2] - 0.40, 0, None)
        out = p.copy()
        out[..., 1] -= 1.15 * k ** 1.7
        out[..., 2] -= 0.35 * np.clip(-(p[..., 1] - 0.0), 0, None) * k ** 1.5
        return out

    def skull(c):
        th = near(heading(c, (0, 0)), 0)
        side = np.abs(c.x)
        curl = whorl(side, c.y, 0.72, 0.42, 0.21, 2.6)
        tail = line(side, c.y, arched([(0.72, 0.21), (0.98, 0.17), (1.35, 0.30), (1.9, 0.30)]))
        return beaten(c, 11) * smooth(0.0, 0.03, curl) + ridge(curl, 0.020, 0.013) + ridge(tail, 0.022, 0.013) + ridge(side, 0.05, 0.022) * smooth(0.12, 0.2, c.y) + 0 * th
    parts = [K.moved(limb("Skull", rows, FULL, 2.5, us=17, vs=7, tone=CU, relief=skull, rims="", layers=lambda c, h: [(smooth(0.055, 0.045, np.abs(c.x)) * smooth(0.10, 0.12, c.y), WIRE)]), lean)]

    eye = arched([(0.085, -0.022), (0.18, 0.035), (0.33, 0.085), (0.49, 0.085)], 9) + arched([(0.49, 0.085), (0.36, -0.005), (0.20, -0.048), (0.085, -0.022)], 9)[1:-1]
    mouth = [(0.0, -0.20), (0.045, -0.23), (0.075, -0.62), (0.0, -0.66)]

    def mask(c):
        a, z = np.abs(c.x), c.P[..., 2] + 0.02
        hole = np.minimum(sdf(a, z, eye), sdf(a, z, mouth))
        c.hole = hole
        brow = line(a, z, arched([(0.03, 0.075), (0.16, 0.112), (0.36, 0.150), (0.62, 0.150)]))
        curl = whorl(a, z, 0.47, -0.32, 0.155, 2.4, -1)
        lip = ridge(hole - 0.022, 0.020, 0.013)
        return beaten(c, 21, 0.8) * smooth(0.03, 0.07, hole) * smooth(0.0, 0.04, curl) + lip - 0.03 * smooth(0.004, -0.008, hole) + ridge(brow, 0.040, 0.030) + ridge(curl, 0.016, 0.012) + ridge(a, 0.045, 0.02) * smooth(-0.19, -0.15, z) + border(c, sides="b")[0]
    face = [(-0.62, 0.70, 0.72), (-0.40, 0.735, 0.76), (-0.15, 0.725, 0.75), (0.05, 0.71, 0.735), (0.20, 0.71, 0.735)]
    parts.append(limb("Mask", face, (-88, 88), 2.6, us=[-88, -66, -46, -28, -12, 0, 12, 28, 46, 66, 88], vs=5, tone=CU, relief=mask, thick=0.05, rims="btlr",
                      bulge=lambda th, z: 0.10 * np.clip(1 - near(th, 0) / 14, 0, 1) * smooth(-0.30, -0.12, z) + 0.05 * window(th, 42, 10, 18) * window(-z * 100, 35, 5, 25) + 0.05 * window(th, -42, 10, 18) * window(-z * 100, 35, 5, 25),
                      low=lambda th: 0.05 * smooth(10, 0, near(th, 0)) + 0.13 * smooth(50, 88, near(th, 0)),
                      layers=lambda c, h: wired("b")(c, h) + [(smooth(0.004, -0.008, c.hole), BLACK), (smooth(0.026, 0.018, np.abs(c.hole - 0.022)), WIRE)]))
    parts.append(limb("Nape", [(-0.60, 0.82, 0.90), (-0.46, 0.745, 0.79), (-0.15, 0.70, 0.72), (0.14, 0.70, 0.725)], (80, 280), 2.6, us=9, vs=4, tone=CU_DEEP,
                      relief=lambda c: beaten(c, 31) + border(c, sides="b")[0] + ridge(c.y - 0.22, 0.02, 0.012), layers=wired("b")))
    parts.append(disc("GemRim", (0, -0.80, 0.27), (0, -1, 0.2), 0.075, [(1, -0.03), (1, 0.03), (0.7, 0.04), (0, 0.02)], WIRE, 8))
    parts.append(disc("Gem", (0, -0.81, 0.27), (0, -1, 0.2), 0.052, [(1, 0.03), (0.7, 0.055), (0, 0.06)], GEM, 8))
    return parts


def copper_torso():
    """The three-disc breastplate of the road wardens over a quilted jack, a deep beaten belt and
    two tiers of studded strips; one great sun disc guards the back."""
    core = [(-0.62, 1.0, 0.535), (-0.2, 1.01, 0.55), (0.3, 1.01, 0.56), (0.62, 1.005, 0.545), (0.80, 0.985, 0.52), (0.845, 0.82, 0.42), (0.85, 0.45, 0.25)]
    parts = [limb("Jack", core, FULL, 7, us=[-180, -149, -118, -90, -62, -31, 0, 31, 62, 90, 118, 149, 180], vs=6, tone=OCHRE, relief=quilt, layers=stitches(OCHRE), rims="")]
    parts.append(limb("CoatCollar", [(0.74, 0.70, 0.575), (0.82, 0.735, 0.60), (0.89, 0.66, 0.54), (0.88, 0.52, 0.42)], FULL, 3, us=17, vs=4, tone=OCHRE, rims="", relief=lambda c: 0.010 * np.sqrt(np.abs(np.sin(c.u * math.pi * 26)))))

    def pectoral(c):
        a = np.abs(c.x)
        return beaten(c, 41) + border(c, 0.042, 0.026, 0.016)[0] + ridge(whorl(a, c.y, 0.80, c.height - 0.27, 0.13, 2.2), 0.014, 0.012) + ridge(line(a, c.y, arched([(0.80, c.height - 0.40), (0.62, 0.30), (0.40, 0.12)])), 0.02, 0.013)
    parts.append(limb("Pectoral", [(-0.34, 0.99, 0.60), (-0.05, 1.0, 0.665), (0.30, 1.0, 0.685), (0.60, 0.97, 0.625), (0.74, 0.94, 0.56)], (-62, 62), 4.4, us=[-62, -50, -36, -18, 0, 18, 36, 50, 62], vs=5, tone=CU_DEEP, relief=pectoral, thick=0.05, layers=wired("btlrs", 0.042),
                      sides=K.PchipInterpolator([0, 0.45, 0.7, 0.88, 1], [0, 0, 4, 12, 20]), low=lambda th: 0.30 * smooth(20, 62, near(th, 0)) - 0.02, high=lambda th: -0.08 * (1 - smooth(0, 34, near(th, 0)))))
    parts.append(bowl("GreatDisc", (0, -0.70, 0.10), (0, -1, 0.02), 0.56, 0.17, (0.46, 0.76), 13, segs=22, seed=45, boss=0.22))
    parts.append(bowl("Sun", (0, 0.555, 0.12), (0, 1, 0.0), 0.50, 0.085, (0.42, 0.74), 14, segs=20, seed=47))
    for s in (-1, 1):  # hinged shoulder plates from back disc to front discs
        path = [(s * 0.50, -0.60, 0.60), (s * 0.52, -0.50, 0.82), (s * 0.52, 0.0, 0.875), (s * 0.50, 0.50, 0.845), (s * 0.44, 0.590, 0.66), (s * 0.40, 0.600, 0.44)]
        parts.append(ribbon(f"Yoke{s}", path, 0.34, CU_DEEP, across=(1, 0, 0), us=8, bow=0.03, vs=3, thick=0.04, rims="btlr", seed=50 + s, relief=lambda c: beaten(c, 51) + border(c)[0], layers=wired("bt"), flip=True))

    def belt(c):
        k = (c.x / 0.26 + 0.5) % 1 - 0.5
        return beaten(c, 60, 0.6) + border(c, sides="bt")[0] + ridge(whorl(k * 0.26, c.y - c.height / 2, 0, 0, 0.082, 2.0), 0.011, 0.010)
    parts.append(limb("Belt", [(-0.80, 1.0, 0.62), (-0.68, 1.0, 0.665), (-0.54, 1.0, 0.62)], FULL, 5, us=[-180, -140, -110, -90, -65, -40, -18, 0, 18, 40, 65, 90, 110, 140, 180], vs=3, tone=CU, relief=belt, rims="bt", layers=wired("bt")))
    parts.append(strips("StripsLow", -0.74, -1.40, 0.95, 1.0, TAN, 26, 5.5, 0.55, 0.68))
    parts.append(strips("Strips", -0.74, -1.12, 0.96, 1.0, HIDE, 26, 5.5, 0.575, 0.73))
    # the wayfarer's bedroll, strapped over the belt at the small of the back
    spin = lambda c: groove(whorl(c.radius * (1 - c.v) * np.sin(2 * math.pi * c.u), c.radius * (1 - c.v) * np.cos(2 * math.pi * c.u), 0, 0, c.radius, 3.2), 0.020, 0.014)
    parts.append(roll("Bedroll", [(-0.72, 0.84, -0.66), (-0.45, 0.85, -0.66), (0.45, 0.85, -0.66), (0.72, 0.84, -0.66)], lambda u: 0.19 + 0.012 * np.sin(u * 9), WOOL, sides=10, relief=lambda c: 0.006 * noise(c.x, c.y, 7, 5) + groove(np.abs(c.u - 0.62) * 1.2, 0.02, 0.016)))
    for s in (-1, 1):
        def end(c):
            c.radius = 0.19
            return spin(c)
        parts.append(disc(f"RollEnd{s}", (s * 0.72, 0.84, -0.66), (s, 0, 0), 0.19, [(1, 0), (0.6, 0.012), (0, 0.016)], WOOL, 10, relief=end))
        ring = [(s * 0.42, 0.85 + 0.211 * math.cos(t), -0.66 + 0.211 * math.sin(t)) for t in np.linspace(math.pi * 1.02, -math.pi * 0.98, 11)]
        parts.append(ribbon(f"RollStrap{s}", ring, 0.085, HIDE, across=(1, 0, 0), us=11, vs=2, rims="", flip=True, relief=lambda c: groove(c.eb - 0.012, 0.007, 0.005) + groove(c.et - 0.012, 0.007, 0.005)))
    parts.append(disc("GemRim", (0, -0.885, 0.103), (0, -1, 0.02), 0.115, [(1, -0.02), (1, 0.03), (0.72, 0.045), (0, 0.02)], WIRE, 10))
    parts.append(disc("Gem", (0, -0.895, 0.103), (0, -1, 0.02), 0.082, [(1, 0.03), (0.7, 0.06), (0, 0.065)], GEM, 8))
    return parts


def copper_pauldron(left=False):
    """A round bowl cap wearing a great scrolled disc, with studded strips below."""
    rows = [(0.14, 0.655, 0.655), (0.34, 0.70, 0.70), (0.54, 0.665, 0.665), (0.70, 0.52, 0.52), (0.80, 0.28, 0.28), (0.83, 0.003, 0.003)]
    parts = [limb("Cap", rows, FULL, 3.0, us=[-180, -145, -112, -90, -68, -35, 0, 35, 68, 90, 112, 145, 180], vs=6, tone=CU_DEEP, relief=lambda c: beaten(c, 71) + border(c, 0.045, 0.028, 0.018, "b")[0], rims="b", thick=0.05, layers=wired("b", 0.045),
                  low=lambda th: 0.49 * window(th, -90, 38, 24))]
    parts.append(bowl("Roundel", (0.635, -0.02, 0.385), (1, -0.10, 0.62), 0.52, 0.19, (0.56,), 10, segs=20, seed=73, boss=0.22))
    parts.append(coat_sleeve(OCHRE, 0.53 if left else 0.575))
    if not left:  # the arm cloak hangs here on the left
        parts.append(strips("Strips", 0.20, -0.36, 0.60, 0.655, TAN, 13, 4.6, span=(-42, 222)))
    parts.append(strips("StripsTop", 0.24, -0.12, 0.63, 0.69, HIDE, 13, 4.6, span=(-42, 222)))
    return parts


def copper_bracer():
    """One long bar wound round the arm, ending in a scroll at each end."""
    def coil(c):
        k = (c.y + c.u * 0.115) / 0.115
        d = np.abs(k % 1 - 0.5) * 0.115
        turn = (k > 0.6) & (k < c.height / 0.115 - 0.1)
        return ridge(d, 0.050, 0.030) * turn + 0.4 * beaten(c, 81)
    parts = [limb("Coil", [(-0.48, 0.565, 0.565), (-0.1, 0.59, 0.59), (0.30, 0.615, 0.615), (0.40, 0.60, 0.60)], FULL, 6, us=BOX, vs=4, tone=CU, relief=coil, rims="t")]
    parts.append(bowl("Scroll", (0.62, 0.02, 0.24), (1, 0.05, 0.0), 0.25, 0.10, (0.62,), 0, segs=14, seed=83, boss=0.3))
    parts.append(limb("WrapLow", [(-0.50, 0.60, 0.60), (-0.44, 0.61, 0.61), (-0.38, 0.60, 0.60)], FULL, 6, us=BOX, vs=2, tone=WIRE, rims="", relief=lambda c: roped(c.y - c.height / 2, c.x, 0.05, 0.02, 0.09)))
    parts.append(limb("WrapTop", [(0.33, 0.635, 0.635), (0.385, 0.65, 0.65), (0.44, 0.60, 0.60)], FULL, 6, us=BOX, vs=3, tone=WIRE, rims="", relief=lambda c: roped(c.y - c.height / 2, c.x, 0.05, 0.02, 0.09)))
    parts.append(joint(OCHRE, ELBOW))
    return parts


def fingers(c, height=0.022):
    """Four fingers on the outward face, curled over the box of the hand."""
    side = np.where(near(heading(c), 90) < 50, c.P[..., 1], 9.0)
    return groove(np.abs((side + 0.25) % 0.26 - 0.13) , 0.022, height) * smooth(0.02, -0.03, c.P[..., 2])


def copper_glove():
    parts = [limb("Glove", [(-0.205, 0.003, 0.003), (-0.195, 0.52, 0.52), (-0.12, 0.575, 0.575), (0.10, 0.57, 0.57)], FULL, 6, us=BOX, vs=4, tone=TAN, rims="", relief=lambda c: fingers(c) + groove(c.P[..., 2] - 0.05, 0.010, 0.007))]
    parts.append(limb("Cuff", [(0.04, 0.60, 0.60), (0.16, 0.63, 0.63), (0.28, 0.69, 0.69)], FULL, 5, us=BOX, vs=3, tone=CU, relief=lambda c: beaten(c, 91) + border(c, 0.04, 0.024, 0.015, "tb")[0], rims="t", back=True, thick=0.035, layers=wired("tb", 0.04)))
    parts.append(bowl("Hand", (0.565, 0.0, 0.0), (1, 0, 0), 0.20, 0.09, (0.6,), 0, segs=12, seed=93, boss=0.3))
    return parts


def copper_cuisse():
    """The coat's quilting carried down the thigh, in the skirt's own pattern."""
    return [limb("Quilt", [(-0.58, 0.525, 0.525), (-0.40, 0.55, 0.55), (0.10, 0.55, 0.55), (0.50, 0.53, 0.53)], FULL, 6, us=BOX, vs=4, tone=OCHRE, relief=quilt, layers=stitches(OCHRE), rims="")]


def copper_greave(closed=False):
    """Shaped to the calf and swept up over the knee, a scroll on either side of it; closed = one plate right round the calf."""
    ends, sides = (180, "tb") if closed else (158, "tblr")
    def shin(c):
        a, side = np.abs(c.x), near(heading(c), 90)
        curl = whorl(a, c.y, 0.40, c.height * 0.72, 0.17, 2.4, 1)
        tail = line(a, c.y, arched([(0.40 + 0.17, c.height * 0.72), (0.50, 0.50), (0.30, 0.26), (0.10, 0.10)]))
        calf = line(a, c.y, arched([(0.0, 0.30), (0.13, 0.42), (0.17, 0.62), (0.08, 0.86), (0.0, 0.92)]))
        return beaten(c, 101) * smooth(0, 0.03, np.minimum(curl, np.minimum(tail, calf))) + ridge(curl, 0.017, 0.013) + ridge(tail, 0.022, 0.014) + ridge(calf, 0.024, 0.014) + border(c, 0.042, 0.026, 0.016, sides)[0] + 0 * side
    return [limb("Greave", [(-0.58, 0.605, 0.615), (-0.42, 0.575, 0.58), (-0.08, 0.60, 0.635), (0.22, 0.605, 0.635), (0.50, 0.60, 0.66), (0.62, 0.595, 0.64)], (-ends, ends), 5.4, us=[-ends, -135, -121, -90, -59, -45, -28, -12, 0, 12, 28, 45, 59, 90, 121, 135, ends], vs=6, tone=CU, relief=shin, thick=0.055, rims="t" if closed else "tlr",
                 layers=wired("tb" if closed else "tbs", 0.042), high=lambda th: 0.20 * np.clip(1 - near(th, 0) / 60, 0, 1) ** 0.8 - 0.28 * smooth(60, 110, near(th, 0)),
                 bulge=lambda th, z: 0.06 * np.clip(1 - near(th, 0) / 45, 0, 1) * smooth(-0.6, -0.2, z) + 0.05 * np.clip(1 - near(th, 0) / 45, 0, 1) * smooth(0.35, 0.6, z)),
            limb("Lining", [(-0.10, 0.54, 0.54), (0.35, 0.565, 0.58), (0.60, 0.575, 0.615)], (-150, 150), 5.6, us=[-150, -121, -90, -59, -45, -28, 0, 28, 45, 59, 90, 121, 150], vs=2, tone=TAN, rims="t", thick=0.07, high=lambda th: 0.19 * np.clip(1 - near(th, 0) / 60, 0, 1) ** 0.8 - 0.28 * smooth(60, 110, near(th, 0)),
                 bulge=lambda th, z: 0.09 * np.clip(1 - near(th, 0) / 45, 0, 1) * smooth(0.35, 0.6, z), relief=lambda c: groove(c.et - 0.03, 0.010, 0.008)),
            joint(OCHRE, KNEE)] + ([] if closed else [
            limb("Laces", [(-0.45, 0.57, 0.575), (0.30, 0.59, 0.60)], (150, 210), 6, us=3, vs=2, tone=TAN, rims="", relief=lambda c: ridge(np.minimum(line(np.abs((c.y % 0.2) - 0.1), c.x * 0 + np.abs(c.x) * 0.5, [(0, 0), (0.1, 0.12)]), 1), 0.02, 0.014))])


BOOT = [(0.57, 0.42, 0.02), (0.565, 0.51, 0.30), (0.50, 0.565, 0.41), (0.05, 0.575, 0.43), (-0.42, 0.575, 0.36), (-0.70, 0.52, 0.28), (-0.87, 0.38, 0.18), (-0.93, 0.26, 0.002)]
ARCH = [0, 0.06, 0.2, 0.36, 0.5, 0.64, 0.8, 0.94, 1]

def copper_boot():
    def leather(c):
        y, z = c.P[..., 1], c.P[..., 2]
        return groove(z + 0.075, 0.016, 0.012) + groove(np.abs(y - 0.1) - 0.07, 0.012, 0.008) + ridge(np.abs(y - 0.1) - 0.0, 0.055, 0.012) + groove(np.abs(y + 0.18) - 0.07, 0.012, 0.008) + ridge(y + 0.18, 0.055, 0.012)
    toe = [(-0.36, 0.60, 0.395), (-0.54, 0.595, 0.36), (-0.72, 0.545, 0.30), (-0.90, 0.40, 0.19), (-0.965, 0.27, 0.002)]
    return [shoe("Boot", TAN, BOOT, leather, lambda c, h: [(smooth(-0.078, -0.084, c.P[..., 2]), HIDE)], us=ARCH, closed=True),
            shoe("Toe", CU, toe, lambda c: beaten(c, 111) * smooth(-0.86, -0.78, c.P[..., 1]) + ridge(c.eb - 0.03, 0.026, 0.016), lambda c, h: [(smooth(0.055, 0.045, c.eb), WIRE)], us=ARCH)]


# =====================================================================================
# OBSIDIAN: the Glasswrought of the Shuddering Coast. Glass cannot be forged, so it is struck: a few
# great black slabs knapped to an edge, seated on dark leather and bound down with waxed cord.
# =====================================================================================
OB = Tone("#0E0D13", "#7A66B4", "#040306", rough=0.20, metal=0.0, streak=0.0, mottle=0.16, shine=0.05, edge=0.62, hollow=0.35)
LIP = Tone("#4A4460", "#6E6690", "#1A1824", rough=0.22, metal=0.0, streak=0, mottle=0.1, edge=0.3)
SOOT = Tone("#3A383D", "#8F8C94", "#121114", rough=0.50, streak=0.0, mottle=0.14)
PITCH = Tone("#2A2427", "#5C5054", "#0E0B0D", rough=0.74, metal=0.0, streak=0.04, mottle=0.16, shine=0.06, edge=0.5)
CORD = Tone("#75664C", "#B5A37C", "#2A2016", rough=0.88, metal=0.0, streak=0.03, mottle=0.12, shine=0, edge=0.6)
CHAR = Tone("#4F4E50", "#8E8D90", "#1E1E20", rough=0.94, metal=0.0, streak=0.08, mottle=0.14, shine=0, edge=0.4)
GOURD = Tone("#7E5A34", "#C79A62", "#2E1C0E", rough=0.55, metal=0.0, streak=0.0, mottle=0.22, shine=0.08, edge=0.5)
SLAB_V = (0, 0.24, 0.60, 0.86, 1)  # where a slab's outline turns
SLAB_U = (0, 0.17, 0.5, 0.83, 1)  # worked edge, face, worked edge


def chipped(seed, chips=3, size=0.62):
    """Clean hollow facets, each struck off from an edge by one blow; no rings, or glass reads as wood."""
    def relief(c):
        rng = np.random.default_rng(seed)
        h = np.zeros_like(c.x)
        for k in range(chips):
            side = 1 if k % 2 else -1
            cx, cy = side * c.width * rng.uniform(0.42, 0.54), c.height * (k + rng.uniform(0.25, 0.75)) / chips
            reach = size * rng.uniform(0.85, 1.1)
            r = np.hypot(c.x - cx, (c.y - cy) * rng.uniform(0.8, 1.1)) / reach
            h = np.minimum(h, np.where(r < 1, -0.060 * (1 - r * r), 0))
        return h
    return relief


CHIP = Tone("#8E84B4", "#D2CCEC", "#3C3654", rough=0.16, metal=0.0, streak=0, mottle=0.08, shine=0.3, edge=0.6)  # fresh breaks in black glass catch the light


def broken(c):
    """Where the edge of a flake has freshly chipped: bites of every size with whole edge between them, never a line."""
    x, y = c.x + 0.37 * c.P[..., 2], c.y + 0.23 * c.P[..., 0]  # neighbours chip in different places
    bite = np.clip((noise(x, y, 5.0, 17) - 0.50) * 3.2, 0, 1) * (0.55 + 0.9 * noise(x, y, 17.0, 23))
    return smooth(0.004, -0.004, c.e - 0.075 * bite)


def scarred(c, h):
    """The crisp lip where two scars meet catches the light, and the chipped edge brighter still."""
    lip = h - ndimage.gaussian_filter(h, 3)
    return [(0.75 * smooth(0.0006, 0.0022, lip) * smooth(0.02, 0.05, c.e), LIP), (broken(c), CHIP)]


def slab(name, rows, at, width, seed=1, n=5.0, thick=0.075, tone=None, lift=0.02, turn=0.0, point=1.0):
    """One great flake seated on a limb. rows = [(z, half width x, half depth y)] root to tip, the surface it
    lies on; at = heading of its middle, turn = degrees the tip swings away; width in studs at the widest."""
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, len(rows))
    fz, fa, fb = (K.PchipInterpolator(t, [r[k] for r in rows]) for k in range(3))
    a, b = max(r[1] for r in rows), max(r[2] for r in rows)
    arc, th = K._angles(a, b, n, at - 180, at + 180)
    around = float(np.interp(at, th, arc))
    q = np.radians(np.linspace(0, 360, 721))
    k = (np.abs(np.sin(q) / a) ** n + np.abs(np.cos(q) / b) ** n) ** (-1 / n)
    girth = float(np.hypot(np.diff(k * np.sin(q)), np.diff(k * np.cos(q))).sum())
    half = [np.array([rng.uniform(0.70, 0.86), rng.uniform(0.93, 1.0), rng.uniform(0.82, 0.96), rng.uniform(0.44, 0.58) * point, rng.uniform(0.05, 0.16) * point]) for _ in range(2)]

    def base(u, v):
        s = 2 * u - 1
        reach = np.where(s < 0, np.interp(v, SLAB_V, half[0]), np.interp(v, SLAB_V, half[1]))
        theta = np.interp(around + s * reach * width / 2 / girth, arc, th) + turn * v
        r = np.radians(theta)
        ha, hb = np.maximum(fa(v), 1e-3), np.maximum(fb(v), 1e-3)
        k = (np.abs(np.sin(r) / ha) ** n + np.abs(np.cos(r) / hb) ** n) ** (-1 / n)
        k = k + lift + thick * np.interp(u, SLAB_U, [0.30, 0.95, 1.12, 0.95, 0.30]) * np.interp(v, SLAB_V, [0.8, 1, 1, 0.8, 0.35])
        return np.stack([k * np.sin(r), -k * np.cos(r), fz(v)], -1)
    flip = rows[0][0] < rows[-1][0]
    return surface(name, base, list(SLAB_U), list(SLAB_V), tone or OB, relief=chipped(seed), layers=scarred, thick=thick, rims="lrbt", seed=seed, flip=not flip)


def slabs(name, rows, headings, width, seed, **kw):
    return [slab(f"{name}{i}", rows, th, width, seed + i, **kw) for i, th in enumerate(headings)]


def lashed(name, rows, span=FULL, n=6, us=None, tone=None, pitch=0.2, **kw):
    """An iron band crossed with cord."""
    def cords(c):
        k = c.x / pitch
        y = (c.y - c.height / 2) / c.height
        a, b = np.abs((k + y * 0.9) % 1 - 0.5) * pitch, np.abs((k - y * 0.9) % 1 - 0.5) * pitch
        c.cord = np.minimum(a, b)
        return ridge(a, 0.015, 0.013) * 0.9 + np.maximum(ridge(b, 0.015, 0.016) - 0.003, 0) + 0.3 * border(c, 0.03, 0.016, 0.012, "bt")[0]
    return limb(name, rows, span, n, us=us or BOX, vs=len(rows), tone=tone or SOOT, relief=cords, rims=kw.pop("rims", "bt"), thick=0.05, layers=lambda c, h: [(smooth(0.019, 0.011, c.cord), CORD)], **kw)


def crown_slab(name, back, side, wide, seed, lift=0.03, thick=0.07, rise=0.05):
    """A slab laid over the skull from brow to nape: back = (root, tip) degrees over the crown, side = degrees off the middle."""
    rng = np.random.default_rng(seed)
    half = [np.array([rng.uniform(0.72, 0.86), 1.0, rng.uniform(0.86, 0.96), rng.uniform(0.46, 0.6), rng.uniform(0.08, 0.18)]) for _ in range(2)]

    def base(u, v):
        s = 2 * u - 1
        reach = np.where(s < 0, np.interp(v, SLAB_V, half[0]), np.interp(v, SLAB_V, half[1]))
        b, f = np.radians(back[0] + (back[1] - back[0]) * v), np.radians(side + s * reach * wide / 2)
        d = np.stack([np.sin(f), -np.cos(f) * np.cos(b), np.cos(f) * np.sin(b)], -1)
        k = (np.abs(d) ** 2.6).sum(-1) ** (-1 / 2.6)  # the skull is a rounded box, not a ball
        out = lift + rise * v ** 1.4 + thick * np.interp(u, SLAB_U, [0.30, 0.95, 1.12, 0.95, 0.30]) * np.interp(v, SLAB_V, [0.8, 1, 1, 0.8, 0.35])
        return np.array([0, 0, 0.16]) + d * (k[..., None] * np.array([0.665, 0.69, 0.67]) + out[..., None])
    return surface(name, base, list(SLAB_U), list(SLAB_V), OB, relief=chipped(seed), layers=scarred, thick=thick, rims="lrbt", seed=seed, flip=False)


def obsidian_helm():
    """A mask struck from one great flake, a violet slit for sight, held in a corded iron frame; three
    great slabs sweep back over the crown."""
    rows = [(0.02, 0.665, 0.69), (0.30, 0.68, 0.70), (0.50, 0.655, 0.675), (0.67, 0.55, 0.57), (0.78, 0.32, 0.34), (0.83, 0.02, 0.03)]
    parts = [limb("Cap", rows, FULL, 2.7, us=13, vs=6, tone=PITCH, rims="", relief=lambda c: groove(np.abs(c.x % 0.36 - 0.18), 0.012, 0.009))]
    # three broad slabs swept back like scales from brow to nape: each tip stands clear of the root of the next
    # from the front the wider slabs behind show past the edges of the first
    for r, (span, wide, rise) in enumerate((((100, 188), 150, 0.26), ((44, 134), 142, 0.30), ((14, 84), 84, 0.13))):
        parts.append(crown_slab(f"Crown{r}", span, 0, wide, 200 + r * 9, lift=0.02 + 0.025 * r, thick=0.09, rise=rise))

    face = [(-0.62, 0.68, 0.68), (-0.36, 0.71, 0.74), (-0.08, 0.72, 0.755), (0.10, 0.715, 0.74), (0.26, 0.70, 0.715)]
    slit = [(0.05, -0.025), (0.50, 0.085), (0.535, 0.125), (0.05, 0.040)]

    def mask(c):
        a, z = np.abs(c.x), c.P[..., 2]
        c.slit = sdf(a, z, slit)
        scars = np.zeros_like(a)
        for cx, cz, reach in ((0.80, -0.22, 0.46), (0.42, -0.72, 0.40), (0.0, -0.60, 0.30), (0.62, 0.36, 0.30)):
            r = np.hypot(a - cx, z - cz) / reach
            scars = np.minimum(scars, np.where(r < 1, -0.034 * (1 - r * r), 0))
        return scars * smooth(0.01, 0.07, c.slit) + ridge(c.slit - 0.016, 0.014, 0.010) - 0.02 * smooth(0.0, -0.01, c.slit)
    parts += visor(limb("Mask", face, (-76, 76), 2.4, us=[-76, -52, -28, 0, 28, 52, 76], vs=5, tone=OB, relief=mask, thick=0.06, rims="btlr",
                      bulge=lambda th, z: 0.13 * np.clip(1 - near(th, 0) / 40, 0, 1) * smooth(-0.7, -0.1, z) * (1 - 0.6 * smooth(0.0, 0.25, z)),
                      low=lambda th: 0.16 * smooth(25, 76, near(th, 0)), layers=lambda c, h: [(smooth(0.0, -0.01, c.slit), BLACK)]))
    for s in (-1, 1):  # the slit is a sliver of the gem itself: tinted by it, dark while the socket is empty
        pts = [(s * 0.075, -0.885, 0.012), (s * 0.27, -0.795, 0.062), (s * 0.475, -0.635, 0.108)]
        parts += visor(ribbon(f"Slit{s}", pts[::s], lambda u: 0.030 + 0 * u, GEM_DIM, us=3, vs=2, rims=""))
    parts.append(lashed("Frame", [(0.13, 0.735, 0.77), (0.20, 0.745, 0.785), (0.27, 0.735, 0.765)], FULL, 2.6, us=17, bulge=lambda th, z: 0.055 * np.clip(1 - near(th, 0) / 50, 0, 1)))
    parts.append(limb("Nape", [(-0.60, 0.72, 0.745), (-0.3, 0.695, 0.715), (0.10, 0.69, 0.705)], (70, 290), 2.6, us=9, vs=3, tone=PITCH, relief=lambda c: border(c, sides="b")[0] + groove(np.abs(c.x % 0.3 - 0.15), 0.01, 0.007)))
    parts += slabs("Neck", [(0.16, 0.69, 0.71), (-0.2, 0.71, 0.73), (-0.57, 0.735, 0.76)], (106, 143, 180, 217, 254), 0.56, 230, n=2.6, thick=0.06)
    return parts


HIPS = [-180, -140, -110, -90, -65, -40, -18, 0, 18, 40, 65, 90, 110, 140, 180]


def obsidian_torso():
    """Five great slabs bound to the chest like a ribcage of glass, the longest down the middle, one
    ring of slabs for a skirt. The upper back stays flat, so long hair can lie on it."""
    core = [(-0.62, 1.0, 0.535), (-0.2, 1.01, 0.55), (0.3, 1.01, 0.56), (0.62, 1.005, 0.545), (0.80, 0.985, 0.52), (0.845, 0.82, 0.42), (0.85, 0.45, 0.25)]
    parts = [limb("Coat", core, FULL, 7, us=[-180, -149, -118, -90, -62, -31, 0, 31, 62, 90, 118, 149, 180], vs=6, tone=CHAR, rims="", relief=lambda c: groove(np.abs(c.x % 0.30 - 0.15), 0.012, 0.009) + 0.004 * noise(c.x, c.y, 9, 3))]
    seat = lambda top, low, d0=0.56, d1=0.60: [(top, 0.99, d0), ((top + low) / 2, 1.0, (d0 + d1) / 2), (low, 1.0, d1)]
    for s in (-1, 1):
        parts.append(slab(f"Rib{s}", seat(0.62, -0.42), s * 52, 0.78, 301 + s, n=6, thick=0.09, turn=s * 3))
        parts.append(slab(f"Blade{s}", seat(0.52, -0.50, 0.545, 0.565), 180 + s * 43, 0.80, 320 + s, n=6, thick=0.05, lift=0.005))
    parts.append(slab("Heart", seat(0.66, -0.66, 0.62, 0.62), 0, 0.86, 311, n=6, thick=0.12))
    parts.append(slab("Spine", seat(0.10, -0.68, 0.61, 0.62), 180, 0.66, 330, n=6, thick=0.06))
    flat = lambda th, z: -0.165 * window(th, 180, 45, 22)  # the collar lies flat behind the neck
    parts.append(lashed("Collar", [(0.50, 0.99, 0.76), (0.60, 0.985, 0.775), (0.70, 0.96, 0.71)], FULL, 5, us=HIPS, bulge=flat))
    hem = [(-0.60, 1.0, 0.63), (-0.95, 1.0, 0.685), (-1.34, 1.0, 0.76)]
    parts += slabs("Hem", hem, (-152, 152, -43, 43), 0.74, 340, n=5, thick=0.07)
    parts += slabs("HemSide", [(-0.60, 0.98, 0.63), (-0.95, 0.985, 0.685), (-1.34, 0.99, 0.76)], (92, -92), 0.70, 350, n=5, thick=0.035, lift=0.005)
    parts += slabs("HemMid", [(-0.60, 1.0, 0.68), (-1.0, 1.0, 0.745), (-1.46, 1.0, 0.81)], (0, 180), 0.72, 361, n=5, thick=0.085)
    parts.append(lashed("Belt", [(-0.77, 1.0, 0.79), (-0.68, 1.0, 0.815), (-0.59, 1.0, 0.785)], FULL, 5, us=HIPS))
    parts.append(disc("GemRim", (0, -0.765, 0.28), (0, -1, 0.0), 0.125, [(1, -0.05), (1, 0.04), (0.74, 0.055), (0, 0.02)], SOOT, 8, relief=lambda c: groove(c.y - 0.085, 0.012, 0.008)))
    parts.append(disc("Gem", (0, -0.775, 0.28), (0, -1, 0.0), 0.09, [(1, 0.03), (0.62, 0.085), (0, 0.095)], GEM, 6))
    # the traveller's gourd, corded to the belt over the left hip
    gx, gy = -0.60, -0.97
    parts.append(limb("Gourd", [(-1.42, 0.003, 0.003), (-1.40, 0.10, 0.10), (-1.27, 0.165, 0.165), (-1.13, 0.12, 0.12), (-1.06, 0.065, 0.065), (-0.98, 0.09, 0.09), (-0.91, 0.05, 0.05), (-0.85, 0.035, 0.035), (-0.845, 0.004, 0.004)], FULL, 2, at=(gx, gy), us=9, vs=9, tone=GOURD, rims=""))
    parts.append(limb("GourdCord", [(-1.085, 0.082, 0.082), (-1.06, 0.088, 0.088), (-1.035, 0.080, 0.080)], FULL, 2, at=(gx, gy), us=9, vs=3, tone=CORD, rims="", relief=lambda c: roped(c.y - c.height / 2, c.x, 0.03, 0.012, 0.05)))
    parts.append(roll("GourdLoop", [(gx + 0.07, gy, -1.05), (gx + 0.085, gy + 0.05, -0.86), (gx + 0.05, gy + 0.12, -0.70)], 0.018, CORD, sides=5))
    return parts


def obsidian_pauldron(left=False):
    """Five slabs over the shoulder and five below them, both rows seated on the arm."""
    rows = [(0.16, 0.62, 0.62), (0.40, 0.66, 0.66), (0.60, 0.60, 0.60), (0.74, 0.40, 0.40), (0.79, 0.003, 0.003)]
    parts = [limb("Cap", rows, FULL, 3.4, us=13, vs=5, tone=PITCH, rims="b", low=lambda th: 0.47 * window(th, -90, 38, 24), relief=lambda c: groove(np.abs(c.x % 0.3 - 0.15), 0.012, 0.009))]
    low = [(0.26, 0.60, 0.60), (-0.08, 0.60, 0.60), (-0.46, 0.615, 0.615)]
    parts.append(coat_sleeve(CHAR, 0.53 if left else 0.565, quilted=False))
    if not left:  # the arm cloak hangs here on the left
        parts += slabs("Low", low, (0, 45, 90, 135, 180), 0.72, 400, n=4.5, thick=0.075)
    top = [(0.84, 0.20, 0.20), (0.74, 0.50, 0.50), (0.44, 0.70, 0.70), (0.02, 0.74, 0.74)]
    parts += slabs("Top", top, (-14, 40, 90, 140, 194), 0.92, 440, n=3.4, thick=0.095)
    # one flat cord crosses the shoulder from back to front and is tied there, its ends hanging
    wind = lambda c: roped(c.y - c.height / 2, c.x, 0.11, 0.024, 0.10) + groove(c.y - c.height / 2, 0.012, 0.012)
    over = [(0.10, 0.85, 0.12), (0.09, 0.835, 0.42), (0.07, 0.74, 0.63), (0.05, 0.61, 0.77), (0.03, 0.30, 0.895), (0.0, 0.0, 0.92), (-0.02, -0.30, 0.895), (-0.04, -0.61, 0.77), (-0.05, -0.74, 0.63), (-0.05, -0.845, 0.42), (-0.05, -0.865, 0.30)]
    parts.append(ribbon("Tie", over, 0.12, CORD, across=(1, 0, 0), us=None, bow=0.02, vs=3, thick=0.03, rims="bt", relief=wind))
    parts.append(disc("Knot", (-0.05, -0.875, 0.28), (0, -1, 0.1), 0.095, [(1, -0.03), (0.85, 0.045), (0, 0.06)], CORD, 8, relief=lambda c: roped(c.x, c.y, 0.06, 0.012, 0.05)))
    for s, end in ((-1, (-0.17, -0.90, -0.02)), (1, (0.06, -0.90, -0.07))):
        parts.append(ribbon(f"TieEnd{s}", [(-0.05 + 0.02 * s, -0.885, 0.26), ((end[0] - 0.05) / 2 + 0.03 * s, -0.915, 0.10), end], 0.075, CORD, across=(1, 0, 0), us=3, vs=2, back=True, thick=0.02, rims="b", relief=lambda c: roped(c.y - c.height / 2, c.x, 0.06, 0.014, 0.08), flip=True))
    return parts


def obsidian_bracer():
    parts = [limb("Sleeve", [(-0.50, 0.555, 0.555), (0.0, 0.565, 0.565), (0.42, 0.575, 0.575)], FULL, 6, us=BOX, vs=3, tone=PITCH, rims="", relief=lambda c: groove(np.abs((c.y + 0.4 * c.x) % 0.22 - 0.11), 0.014, 0.010))]
    up = [(-0.44, 0.565, 0.565), (0.0, 0.575, 0.575), (0.36, 0.585, 0.585)]
    parts += slabs("Fin", up, (0, 180), 0.84, 460, n=6, thick=0.075)
    parts.append(slab("Elbow", [(-0.44, 0.57, 0.57), (0.0, 0.585, 0.585), (0.50, 0.605, 0.605)], 90, 1.0, 471, n=6, thick=0.10))
    parts.append(lashed("Bind", [(-0.36, 0.70, 0.675), (-0.28, 0.72, 0.69), (-0.20, 0.71, 0.68)], FULL, 6))
    parts.append(joint(CHAR, ELBOW))
    return parts


def obsidian_glove():
    parts = [limb("Glove", [(-0.205, 0.003, 0.003), (-0.195, 0.52, 0.52), (-0.12, 0.575, 0.575), (0.12, 0.57, 0.57)], FULL, 6, us=BOX, vs=4, tone=PITCH, rims="", relief=fingers)]
    parts.append(slab("Back", [(0.17, 0.57, 0.57), (0.0, 0.58, 0.58), (-0.17, 0.575, 0.575)], 90, 0.92, 481, n=6, thick=0.055, lift=0.01, point=1.4))
    parts.append(lashed("Bind", [(0.08, 0.61, 0.61), (0.14, 0.625, 0.625), (0.20, 0.61, 0.61)], FULL, 5))
    return parts


def obsidian_cuisse():
    """One great slab on the front of the thigh, corded round the leg."""
    parts = [limb("CoatThigh", [(-0.58, 0.525, 0.525), (-0.40, 0.55, 0.55), (0.10, 0.55, 0.55), (0.50, 0.53, 0.53)], FULL, 6, us=BOX, vs=4, tone=CHAR, rims="", relief=lambda c: 0.004 * noise(c.x, c.y, 9, 5))]
    parts.append(slab("Thigh", [(0.36, 0.565, 0.58), (0.0, 0.57, 0.595), (-0.46, 0.565, 0.585)], 6, 0.86, 531, n=6, thick=0.09))
    parts.append(lashed("Bind", [(0.10, 0.56, 0.57), (0.155, 0.575, 0.585), (0.21, 0.565, 0.575)], FULL, 6, us=BOX, bulge=lambda th, z: 0.115 * window(th, 6, 38, 16)))
    return parts


def obsidian_greave():
    """One great slab on the shin, a lesser one on either side, a single row behind."""
    parts = [limb("Legging", [(-0.60, 0.555, 0.555), (0.0, 0.565, 0.57), (0.50, 0.555, 0.56)], FULL, 6, us=BOX, vs=3, tone=PITCH, rims="", relief=lambda c: groove(np.abs((c.y + 0.4 * c.x) % 0.22 - 0.11), 0.014, 0.010))]
    seat = [(0.44, 0.565, 0.57), (0.0, 0.57, 0.575), (-0.55, 0.57, 0.575)]
    parts += slabs("Calf", seat, (142, 192), 0.70, 500, n=6, thick=0.06)
    parts += [slab("SideOut", seat, 84, 0.72, 511, n=6, thick=0.065), slab("SideIn", seat, -62, 0.44, 512, n=6, thick=0.05)]
    parts.append(slab("Shin", [(-0.56, 0.58, 0.60), (0.0, 0.585, 0.625), (0.70, 0.60, 0.67)], 0, 0.94, 513, n=6, thick=0.12, lift=0.025))
    parts.append(lashed("Bind", [(0.02, 0.655, 0.665), (0.09, 0.665, 0.675), (0.16, 0.66, 0.67)], FULL, 6, us=BOX, bulge=lambda th, z: 0.155 * window(th, 0, 34, 14)))
    parts.append(joint(CHAR, KNEE))
    return parts


def obsidian_boot():
    parts = [shoe("Boot", PITCH, BOOT, lambda c: groove(c.P[..., 2] + 0.075, 0.016, 0.012) + groove(np.abs((c.P[..., 1] + 0.1) % 0.24 - 0.12), 0.012, 0.008), lambda c, h: [(smooth(-0.078, -0.084, c.P[..., 2]), HIDE)], us=ARCH, closed=True)]
    # one slab over the toes, bent to the shoe
    toe = [(0.02, 0.60, 0.455), (-0.36, 0.605, 0.425), (-0.68, 0.565, 0.345), (-0.88, 0.42, 0.24), (-0.965, 0.27, 0.10)]
    parts += (shoe("Toe", OB, toe, lambda c: chipped(521, 5, 0.5)(c) * smooth(0.0, 0.06, c.y), us=[0.10, 0.22, 0.38, 0.5, 0.62, 0.78, 0.90]))
    parts[-1].rims, parts[-1].thick = "lrbt", 0.05
    return parts


# =====================================================================================
BUILDERS = {
    "Copper": dict(Helm=copper_helm, Torso=copper_torso, Pauldron=copper_pauldron, PauldronL=lambda: copper_pauldron(True), Bracer=copper_bracer, Glove=copper_glove, Cuisse=copper_cuisse, Greave=copper_greave, Boot=copper_boot),
    "Obsidian": dict(Helm=obsidian_helm, Torso=obsidian_torso, Pauldron=obsidian_pauldron, PauldronL=lambda: obsidian_pauldron(True), Bracer=obsidian_bracer, Glove=obsidian_glove, Cuisse=obsidian_cuisse, Greave=obsidian_greave, Boot=obsidian_boot),
    "Steel": dict(Helm=steel_helm, Torso=steel_torso, Pauldron=steel_pauldron, PauldronL=lambda: steel_pauldron(True), Bracer=steel_bracer, BracerL=lambda: steel_bracer(True), Glove=steel_glove, Cuisse=steel_cuisse, Greave=steel_greave, Boot=steel_boot),
}
PART_OF = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "PauldronL": "UpperArm", "Bracer": "LowerArm", "BracerL": "LowerArm", "Glove": "Hand", "Cuisse": "UpperLeg", "Greave": "LowerLeg", "Boot": "Foot"}
DRAPES = {"Copper": [("ArmingSkirt", "#C08E48"), ("ArmCloak", "#83C4AE")], "Obsidian": [("ArmingSkirtLong", "#6B696B"), ("ArmCloakTorn", "#6B696B")],
          "Steel": [("FoldedCape", "#2A3C66"), ("ArmingSkirtVine", "#4E6CB8"), ("FoldedTabard", "#2A3C66"), ("ArmCloakGilt", "#FFFFFF")]}

ITEMS = {metal + piece: build for metal, pieces in swinging(clothed(wristed(BUILDERS)), DRAPES).items()  # BUILDERS itself keeps the cuffs on the gloves: the second cuts pick from it
         for piece, build in pieces.items()}
UNIT_OF = {metal + piece: PART_OF[piece] for metal, pieces in BUILDERS.items() for piece in pieces}
HINGES = {"SteelHelm": hinge(0.10), "ObsidianHelm": hinge(0.18)}
MAP_SIZE = {name: 1024 if name.endswith("Torso") else 512 for name in ITEMS}
LEFT_ONLY = [name for name in ITEMS if name.endswith("L") and name[:-1] in ITEMS]
MIRRORED = [name for name in ITEMS if not name.endswith(("Helm", "Torso")) and name not in LEFT_ONLY and name + "L" not in ITEMS]


def _finish(name, parts):
    return K.finish(name, parts, fitting.BODY[UNIT_OF[name]][0])


WORKSHOP = SimpleNamespace(finish=_finish, bake=K.bake)
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
