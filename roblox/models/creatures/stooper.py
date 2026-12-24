"""Builds the Stooper: two light skinned meshes (Body, Front) that hang on one skeleton, each with its own 1024 texture set.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: bpy (Blender as a module), numpy, creature_kit.py, tiled_body.py. Public API: parts(), skeleton(), command line.
Usage: python stooper.py <out-dir>   writes Stooper_Body.fbx, Stooper_Front.fbx, Stooper.json and the Stooper_<Mesh>_<Map>.png files
Rest pose: bent over three sleepers, its head closed over the middle one, a flat feeler on the brow of each of the others.
Building axes: X left, Y back, Z up, the floor at Z = 0. The JSON uses Roblox axes, measured from the middle sleeper's
HumanoidRootPart (forward = -Z): building (x, y, z) is (-x, z, y) there. Left and Right are the creature's own.
Everything that moves is a bone. The plates are part of the skin (see tiled_body.py): a Plate bone may only lift its free edge. Bones that both meshes need (Hump, Chest) are in both skeletons under the same name.
"""
from __future__ import annotations

import functools
import math
import sys
from dataclasses import replace
from pathlib import Path
from types import SimpleNamespace

import numpy as np

from creature_kit import GAP, Course, Limb, Mesh, Pleats, X, build_skinned, chain, clouds, crooked, draw_all, mix, pick, rgb, ringed, roblox_axes, simplify, smooth_step, tube
from far_eye import Cluster, glow_mask
from tiled_body import TiledBody
import stooper_arms as fight

NAME = "Stooper"
MAP_SIZE = 1024
LIGHTER = {"Mid": .4, "Far": .13}  # shares of the triangles for further away
ROOT = np.array((.2, -6.6, 3.0))  # the middle sleeper's HumanoidRootPart
CAGE = {"Leg": .17, "Palp": .05, "Arm": .14, "Keel": .10, "Pad": .14, "Skin": .24, "Brow": .12, "Blade": .05, "Spine": .04, "Thorn": .04, "Barb": .04, "Tip": .05, "Sheath": .06, "Lining": .03, "Eye": .02, "Around": .07}  # studs the bake rays start outside a piece
CAGE_REST = .30
SHARP = {"Skin": 180, "Brow": 180, "Leg": 88, "Palp": 100, "Blade": 60, "Tip": 60}  # degrees from where an edge stays crisp
SHARP_REST = 80

# the spine from the tail end up, over and down to the chest, and the half width and half depth along it
SPINE = ((.3, 14.2, .3), (.2, 12.4, .8), (.1, 10.2, 2.6), (0, 9.0, 5.8), (0, 8.2, 9.2), (0, 6.6, 12.4), (0, 3.6, 14.6), (0, .6, 14.6), (0, -1.4, 13.6), (0, -2.6, 12.2))
WIDTH = ((0, .1, .28, .42, .55, .67, .8, .9, 1), (.3, .6, .95, .95, 1.5, 2.7, 3.0, 2.1, .95))
DEPTH = ((0, .12, .3, .44, .55, .67, .8, .9, 1), (.2, .45, .65, .6, 1.1, 2.2, 2.4, 1.6, .75))
SPREAD = .3
BULK = 3.0 / 1.95  # how much bigger than the Keeper its plates are
ROWS = 15
STIFF_ROWS = 6  # the plates of the tail move with the tail
SEGMENTS = (("TailEnd", 0), ("Tail3", .08), ("Tail2", .18), ("Tail1", .30), ("Trunk", .42), ("Hump", .57), ("Chest", .82))  # and where each begins
SEGMENT_JOINT = {"TailEnd": .08, "Tail3": .18, "Tail2": .30, "Tail1": .42, "Trunk": .57, "Hump": .69, "Chest": .82}
BENDS = {"Hump": (-6, 6), "Chest": (-8, 8), "Trunk": (-7, 7), "Tail1": (-10, 10), "Tail2": (-10, 10), "Tail3": (-10, 10), "TailEnd": (-12, 12)}  # degrees about the X axis
SEGMENT_PARENT = {"Hump": "Root", "Chest": "Hump", "Trunk": "Hump", "Tail1": "Trunk", "Tail2": "Tail1", "Tail3": "Tail2", "TailEnd": "Tail3"}

NECK = ((0, -1.6, 13.0), (0, -2.6, 12.0), (.05, -3.5, 10.9), (.05, -3.75, 9.8), (.1, -3.42, 8.95), (.12, -3.15, 8.35), (.12, -3.1, 7.85))
NECK_RADIUS = (1.0, .86, .62, .55, .56, .62, .34)
NECK_RINGS, NECK_BONES = 17, 6
HEAD_MIDDLE, HEAD_TILT, HEAD_SIZE = np.array((.12, -5.75, 7.25)), math.radians(24), np.array((.90, 3.45, .78))
KEEL_ROWS = 5  # pairs of narrow plates down the head, counted from the neck to the nose
FOLDS = 4.3  # heavy folds between the head and the sleeper's neck
KNEAD_ROWS, KNEAD_COLUMNS = (.30, .57, .84), 6  # the bones that knead them
HEM = 4.02
MANTLE_GRID, MANTLE_TRIANGLES = (130, 150), 2000  # drawn dense, then thinned out where it is flat, so every fold keeps a clean edge
MANTLE_SHEET = (0, 0, 5.4, 9.5)
EYES = dict(begin=(.15, -18.6, 6.6), towards=(.15, -7.6, 5.5), out=(-.05, -1, .05), size=.235, sizes=(1, .82, .70, .58, .46, .38, .30), seed=2, shape=(1.1, .9), shut=(5,), skin=("#4b4c4d", "#dccfbd"))
MANTLE_FROM = -.14  # the folds begin this far up, under the plates of the head
NOSE_IN = .5  # and are this much narrower there at the nose
LEGS = ((3.8, 13.0, 4.0, 1.0, 5.4, -2.6, .36), (5.8, 12.0, 5.2, 4.4, 7.2, 3.6, .38), (7.8, 9.2, 4.4, 9.0, 6.4, 11.6, .34))
SLEEPERS = {"Right": (-3.9, -3.6, 60, 24), "Left": (4.0, -3.2, -62, 28)}  # where the outer two stand: x, y, turn, bow of the head
ARMS = {"Right": ((-1.6, 1.4, 13.2), (-3.9, -.6, 12.6), (-5.0, -3.0, 9.8), (-4.4, -3.9, 7.6)), "Left": ((1.6, 1.6, 13.2), (4.3, -.2, 12.4), (5.4, -2.6, 9.4), (4.5, -3.5, 7.6))}
ARM_RADIUS, ARM_BONES = .36, 7
SWELLS_NECK = (.90, .72, .54, .36, .18)  # along the neck, from the head on; what is swallowed travels through these
SWELL_SHARE = .70  # how much of a bulge bone's way the skin of the neck follows
SWELLS_BODY = (.93, .84, .73)  # and on along the spine into the hump

SHELL_DARK, SHELL_PALE = ("#1f2327", "#6a7076"), ("#85837d", "#dcd6c8")  # head to tail
PEARL = ("#8b9296", "#e2dfd6")
FLESH = ("#777876", "#ddd4c5")
FOLD = ("#4b4c4d", "#dccfbd")
HOLLOW = ("#0f1213", "#8d867b")  # inside the hood, darker the deeper
ARM = ("#6d7174", "#cfc8bc")
PAD = ("#8f8c86", "#cdc6ba")
BONE = ("#8f8d87", "#e4dfd3")
FOOT, FOOT_FROM = ("#1b1f22", "#4c5358"), .925  # the points of the legs, and the share of the leg where they begin
ROUGH = {"shell": .45, "pearl": .4, "flesh": .8, "leg": .5, "arm": .76}


def shell_tone(pale):
    """pale = 0 (slate) to 1 (bone). Returns (points, shade) -> colour."""
    lo, hi = (rgb(d) * (1 - pale) + rgb(p) * pale for d, p in zip(SHELL_DARK, SHELL_PALE))
    return lambda points, shade: lo + (hi - lo) * np.clip(shade + .1 * clouds(points, .9, 3), 0, 1)[:, None]


def _back_shell(row, points, shade):
    """Pale at the tail, darker towards the head."""
    return shell_tone(.95 - .8 * row / ROWS)(points, shade)


SPINE_PATH, NECK_PATH = Course(SPINE), Course(NECK, 60)


def width(u):
    return np.interp(u, *WIDTH)


def depth(u):
    return np.interp(u, *DEPTH)


# ---- body
def flesh(u, an):
    """The bare skin, a little darker towards the tail."""
    q, c = SKIN.soft_belly(u, an, colours=FLESH)
    return q, c * (.80 + .20 * smooth_step(.3, .6, u))[..., None]


def plate_columns(i):
    if i / ROWS < .36:
        return [(-1, 1)]
    return [(-1, .08), (.08, 1)] if i % 2 else [(-1, -.36), (-.36, .4), (.4, 1)]


def _big(u):
    return smooth_step(.72, 1, u)


SKIN = TiledBody(SPINE_PATH.p, width, depth, flesh, ROWS, plate_columns, spread=SPREAD,
                 brim=lambda u, x: (1.03 + .05 * _big(u)) * np.where(x > 0, 1.07, .95 + .03 * _big(u)),
                 swell=lambda u: .96 + .2 * _big(u), flare=lambda u: .2 * BULK * smooth_step(.28, .52, u),
                 bulk=BULK, wear=2.6, calm=.12, rise=lambda i: 1 + .55 * float(smooth_step(6, 9, i)), pillow=.07, ragged=.08, ridge=.03, front_cap=False, round_tip=True, seed=37, shell=_back_shell, pearl=PEARL, flesh=FLESH)


def plate_name(i, a, b):
    side = "" if b - a > 1.9 else "Mid" if a < 0 < b and i % 2 == 0 else "Right" if a + b < 0 else "Left"
    return f"Plate{i + 1}{side}"


def plate_parent(i, a, b):
    """The segment its free edge lies on, not the one its root is in."""
    return _segment(SPINE_PATH.share([SKIN.base(SKIN.edges[i], (a + b) / 2)])[0])


def skin_weights(share, lift, plate, base) -> dict:
    """{bone: weights} of the back and belly, at most four for each point."""
    return SKIN.weights(share, lift, plate, base, list(SEGMENTS), .05, plate_name, plate_parent, STIFF_ROWS, swell_spots(), 1.0)


def leg_limb(row, s):
    y0, z0, x1, y1, x2, y2, r = LEGS[row]
    j = .35 * math.sin(y0 * 2 + s * 2)
    path = [(s * 1.3, y0, z0), (s * x1 * .8, (y0 + y1) / 2, z0 + 2.4 + j), (s * (x1 + 1.0), y1, z0 - 1.6), (s * (x2 - .9), (y1 + y2) / 2, 5.0 + j), (s * (x2 + .35), y2, 2.4), (s * x2, y2 - .2, .1)]
    path = SKIN.from_under_the_edge([np.array(p, float) for p in path], .4, .55)
    limb = crooked(path, r)
    limb.q[:, 3] *= 1 + .45 * (1 - smooth_step(0, .12, np.linspace(0, 1, len(limb.q))))  # a soft foot of skin
    return path, limb.knuckles(path[2:5], (.42 if row else .05, .42, .42))  # an arm passes close in front of the first pair


def palp_limb(i, s):
    z, y = 12.4 - 1.25 * i, -2.3 - .42 * i
    path = [(s * .5, y, z), (s * 1.6, y - .2, z + .5), (s * 2.0, y - 1.0, z - .4), (s * 1.3, y - 1.7, z - 1.0)]
    return path, crooked(path, .11)


def _bony(limb, soft=0):
    """Dry pale bone with fine growth rings, a little thicker at the joints; up to the share `soft` it is still skin."""
    def point(s, t):
        v, _, _ = limb.point(s, t)
        middle = limb.axis(s)[0]
        step = (s * limb.length * 1.5) % 1
        g = .32 + .52 * step ** .7 + .17 * clouds(v, 1.3, 7)
        foot = float(smooth_step(FOOT_FROM, 1, s)) if soft else 0  # legs end in a blunt, dark point
        skin = 1 - float(smooth_step(soft * .3, soft, s)) if soft else 0
        return middle + (v - middle) * (.98 + .035 * step) * (1 - .78 * foot), (mix(BONE, g) * (1 - foot) + mix(FOOT, .25 + .5 * step) * foot) * (1 - skin) + mix(FLESH, .45 + .2 * math.sin(s * 260)) * skin, ROUGH["leg"] * (1 - skin) + ROUGH["flesh"] * skin
    return point


# ---- neck
PLEATS = Pleats(NECK_PATH, NECK_RADIUS, NECK_RINGS, FOLD, (.80, .25, .05))


# ---- head
def _tilted(v):
    c, s = math.cos(HEAD_TILT), math.sin(HEAD_TILT)
    return np.array((v[0], v[1] * c - v[2] * s, v[1] * s + v[2] * c))


def _nose(y):
    """Half the width and the height of the head at y = -1 (nose) to 1 (neck)."""
    round_ = np.sqrt(np.maximum(1 - y * y, .02))
    return HEAD_SIZE[0] * round_ * (1 + .28 * y * np.abs(y)), HEAD_SIZE[2] * round_ * (1 + .22 * y)


def _brow_skin(u, an):
    """What lies under the plates of the head; the folds cover all of it."""
    p, n, _, si = BROW.frame(u)
    wide, high = _nose(2 * u - 1)
    return p + si * (wide * (.86 - .34 * smooth_step(.45, .12, u)) * np.cos(an))[..., None] + n * (high * .25 * np.sin(an) + .02)[..., None], mix(FLESH, .4 + 0 * u)


BROW = TiledBody(np.array([HEAD_MIDDLE + _tilted(np.array((0, y * HEAD_SIZE[1] * .985, 0))) for y in np.linspace(-1, 1, 200)]), lambda u: _nose(2 * u - 1)[0], lambda u: _nose(2 * u - 1)[1] * 1.03 + .05, _brow_skin,
                 KEEL_ROWS, lambda i: [(-1, .02), (.02, 1)] if i else [(-1, 1)], round_tip=True, spread=.05, brim=lambda u, x: 1.02 + 0 * x, swell=lambda u: 1 + 0 * u, bulk=.62, wear=1.5, calm=.2, seed=5, right=(-1, 0, 0),
                 shell=lambda row, points, shade: _back_shell(ROWS - .5 * (KEEL_ROWS - row), points, shade), pearl=PEARL, flesh=FLESH)


def worn_brow(place, size, right, shell) -> TiledBody:
    """The plates of this head for a bigger creature that wears it. place = moves points there, size = how much bigger, shell = (row, points, shade) -> colour."""
    def skin(u, an):
        q, c = BROW.belly(u, an)
        return place(q), c
    return replace(BROW, spine=place(BROW.spine), width=lambda u: size * BROW.width(u), depth=lambda u: size * BROW.depth(u), belly=skin, bulk=BROW.bulk * size, right=right, shell=shell, plates=[])


def worn_bones(brow, place) -> dict:
    """{bone: (point, parent)} below "Head" for such a head."""
    bones = {keel_name(i, a, b): (brow.root(i, (a + b) / 2), "Head") for i, a, b in brow.plates if i}
    return bones | {f"Knead{r + 1}{'ABCDEF'[c]}": (place(mantle(u, 2 * math.pi * c / KNEAD_COLUMNS)[0]), "Head") for r, u in enumerate(KNEAD_ROWS) for c in range(KNEAD_COLUMNS)}


def add_worn_head(add, mesh, brow, place, size, clusters=()):
    """Its two parts, for a parts() with add(name, mesh, draw, weigh). clusters = eyes in the folds."""
    add("Brow", mesh, brow.draw, lambda v: brow.weigh(lambda *q: brow.weights(*q, [("Head", 0)], .05, keel_name, lambda *_: "Head", 1, {}, 1.0)))
    weigh = functools.partial(weigh_mantle, place=place)
    for cluster in clusters:
        weigh = cluster.still(weigh)
    add("Mantle", mesh, functools.partial(draw_mantle, place=place, size=size, triangles=2600, clusters=clusters), weigh)


def keel_name(i, a, b):
    return f"Keel{KEEL_ROWS - i}{'Right' if a + b > 0 else 'Left'}"  # its sideways axis is turned round


def brow_weights(share, lift, plate, base) -> dict:
    return BROW.weights(share, lift, plate, base, [("Head", 0)], .05, keel_name, lambda *_: "Head", 1, {}, 1.0)


# for test_plates.py: the plates of the head on their own
BROW_PLATES = SimpleNamespace(SKIN=BROW, skin_weights=brow_weights, skeleton=lambda: skeleton(), BENDS={}, STIFF_ROWS=1, plate_name=keel_name, swell_spots=lambda: {})


def mantle(u, th):
    """The lower half of the head: one heavy skin in uneven folds, shut round the whole head of the sleeper. Arrays in, arrays out."""
    u, th = np.broadcast_arrays(np.asarray(u, float), np.asarray(th, float))
    up = np.minimum(u, 0) / MANTLE_FROM  # above 0 it follows the round top of the head to under its plates
    u = np.maximum(u, 0)
    s, c = np.sin(th), np.cos(th)
    square = lambda q: np.sign(q) * np.abs(q) ** .72  # noqa: E731
    rx, ry = HEAD_SIZE[0], HEAD_SIZE[1]
    round_ = np.cos(up * .6) * (1 - .16 * up) * (1 - NOSE_IN * up * np.maximum(0, c) ** 2)  # more so at the nose, where the plates are short
    way, high = -ry * .965 * c * round_, .10 + HEAD_SIZE[2] * .72 * np.sin(up * .6) * (1 - .22 * c)
    tx = HEAD_MIDDLE[0] + rx * (.98 - .08 * (1 - smooth_step(0, .10, u))) * s * round_ * (1 - .24 * c * np.abs(c))
    ty = HEAD_MIDDLE[1] + way * math.cos(HEAD_TILT) - high * math.sin(HEAD_TILT)
    tz = HEAD_MIDDLE[2] + way * math.sin(HEAD_TILT) + high * math.cos(HEAD_TILT)
    k, low = smooth_step(0, .62, u), smooth_step(.74, 1, u)
    r = 1.02 - .11 * low
    x, y = tx * (1 - k) + (ROOT[0] + r * square(s)) * k, ty * (1 - k) + (ROOT[1] - r * square(c)) * k
    z = tz * (1 - u ** .92) + HEM * u ** .92
    w1 = .55 * np.sin(th + .7) + .34 * np.sin(2 * th + 3.8 * u + 2.1)
    w2 = .30 * np.sin(3 * th - .6 + 3 * u) + .16 * np.sin(5 * th + 4 * u + 1)
    phase = (u + .045 * np.sin(7 * u + 2 * th) + .035 * np.sin(11 * u - 3 * th + 1)) * FOLDS + w1 + w2
    saw = np.mod(phase, 1.0)
    f = 0  # each fold hangs over the next; averaged a little, so its lip is thick and round
    for shift in np.linspace(-.10, .10, 9):
        q = np.mod(phase + shift, 1.0)
        f = f + np.where(q < .70, (q / .70) ** .75, ((1 - q) / .30) ** .5) / 9
    big = .62 + .55 * np.sin(th + 4.2 * u) ** 2 + .35 * np.sin(2.3 * np.floor(phase) + 1.7 * np.sin(th)) * np.sin(math.pi * saw) ** .5
    h = (.30 * big * smooth_step(0, .10, u) * (1 - .45 * low) + .04) * (f - .30) * 1.35
    pull = sum(a * np.exp(-(np.sin((th - b - e * u) / 2) / q) ** 2) for a, b, e, q in ((1, .9, .8, .10), (.8, 4.0, -.6, .08), (.6, 2.6, .3, .07)))
    h = h * (1 - .55 * pull) - .10 * pull * smooth_step(.05, .35, u) * (1 - low) + .10 * np.exp(-((u - .95) / .04) ** 2)
    h = (h + .040 * np.sin(13 * th + 2.5 * np.sin(3 * th) + u * 7) * smooth_step(.05, .4, u) * (1 - .6 * f)) * (1 - .8 * smooth_step(.97, 1, u))
    g = .05 + .78 * f * (.7 + .3 * np.sin(2 * th + u * 5) ** 2) + .08 * np.sin(5 * th + u * 9) - .12 * pull - .2 * np.exp(-((u - .99) / .02) ** 2)
    return np.stack([x + s * h, y - c * h * 1.05, z - .10 * f * smooth_step(.05, .3, u) * (1 - low)], -1), np.clip(g, 0, 1)


LINING = ((.03, 1.01, .0), (.25, .86, .40), (.6, .84, 1.0), (.85, .74, 1.45), (1, .40, 1.7))  # shade, share of the hem's width, height above it


def draw_mantle(m, fine, place=lambda v: v, size=1.0, triangles=MANTLE_TRIANGLES, deep=1.0, clusters=()):
    """clusters = eyes that sit in the folds. place = moves points to where another creature wears the same folds, size = how much bigger they are there, deep = how wide the inside is."""
    nu, nv = (300, 420) if fine else MANTLE_GRID
    v, g = mantle(np.linspace(MANTLE_FROM, 1, nu)[:, None], 2 * math.pi * np.arange(nv)[None] / nv)
    v = place(v)
    m.grid(nu, nv, lambda i, j: (v[i, j], mix(FOLD, g[i, j]), ROUGH["flesh"]), tuple(q * size for q in MANTLE_SHEET), closed=True, flip=True)
    if not fine:
        simplify(m, triangles)
    for cluster in clusters:
        cluster.cut(m, fine)
    # inside: a smooth bag that stays clear of the sleeper's head
    nv = 40 if fine else 16
    hem = mantle(1, 2 * math.pi * np.arange(nv) / nv)[0]
    middle = np.array((*ROOT[:2], HEM))
    inner = lambda i, j: (place(middle + (hem[j] - middle) * np.array((1, 1, 0)) * LINING[i][1] * (deep if i else 1) + np.array((0, 0, LINING[i][2]))), mix(HOLLOW, (1 - LINING[i][0]) ** 1.6 * (.75 + .25 * math.sin(16 * math.pi * j / nv))), ROUGH["flesh"])  # noqa: E731
    k = m.grid(len(LINING), nv, inner, (GAP, 0, GAP + 1.2 * size, 4 * size), closed=True, flip=True)
    m.fan([k(len(LINING) - 1, j) for j in range(nv)][::-1], place(middle + np.array((0, 0, 1.75))), mix(HOLLOW, 0), ROUGH["flesh"], (GAP * 2, 0, .2))


def weigh_mantle(v, place=lambda v: v):
    nu, nv = MANTLE_GRID
    dense = place(mantle(np.linspace(MANTLE_FROM, 1, nu)[:, None], 2 * math.pi * np.arange(nv)[None] / nv)[0]).reshape(-1, 3)
    inside = len(LINING) * 16 + 1
    near = np.array([np.argmin(((dense - q) ** 2).sum(1)) for q in v[:-inside]])
    down = np.linspace(0, 1, 200)
    folds = mantle(down[:, None], 2 * math.pi * np.arange(16)[None] / 16)[0][..., 2]
    lining = [down[np.argmin(np.abs(folds - HEM - high), axis=0)] for _, _, high in LINING]  # each piece moves with the fold in front of it
    u = np.concatenate([MANTLE_FROM + (1 - MANTLE_FROM) * (near // nv) / (nu - 1), *lining, [lining[-1].mean()]])
    t = np.concatenate([near % nv / nv, np.tile(np.arange(16) / 16, len(LINING)), [0]])
    levels = (0, *KNEAD_ROWS)
    w = {"Head": np.interp(u, levels, (1, 0, 0, 0))}
    for r in range(len(KNEAD_ROWS)):
        high = np.interp(u, levels, [float(k == r + 1) for k in range(len(levels))])
        for c in range(KNEAD_COLUMNS):
            gap = np.abs((t * KNEAD_COLUMNS - c + KNEAD_COLUMNS / 2) % KNEAD_COLUMNS - KNEAD_COLUMNS / 2)
            w[f"Knead{r + 1}{'ABCDEF'[c]}"] = high * np.clip(1 - gap, 0, 1)
    return w


def in_the_folds(place=lambda v: v, **eyes) -> Cluster:
    """A cluster on these folds, wherever place moves them."""
    m = Mesh()
    nu, nv = 300, 420
    v, g = mantle(np.linspace(MANTLE_FROM, 1, nu)[:, None], 2 * math.pi * np.arange(nv)[None] / nv)
    v = place(v)
    m.grid(nu, nv, lambda i, j: (v[i, j], (g[i, j],) * 3, 0), MANTLE_SHEET, closed=True, flip=True)
    found = Cluster.on(m, home="Head", weigh=None, **eyes)
    inside = len(LINING) * 16 + 1
    found.weigh = lambda v: {b: q[:len(v)] for b, q in weigh_mantle(np.concatenate([v, np.zeros((inside, 3))]), place).items()}
    return found


@functools.lru_cache(None)
def eyes() -> Cluster:
    """Under the tip of the hood."""
    return in_the_folds(**EYES)


# ---- the flat feelers
def brow_at(x, y, turn, bow):
    """Middle of a sleeper's bowed head, the way up out of the crown, and the head's own axes."""
    a, b = math.radians(turn), math.radians(bow)
    fwd = np.array((math.sin(a), -math.cos(a), 0))
    up = np.array((0, 0, 1.0)) * math.cos(b) + fwd * math.sin(b)
    right = np.array((math.cos(a), math.sin(a), 0))
    tilt = math.radians(20)
    crown = np.array((0, 0, 1.0)) * math.cos(tilt) + fwd * math.sin(tilt)
    return np.array((x, y, 4.48)) + fwd * .3 * math.sin(b), crown, (right, np.cross(up, right), up)


def _brow(side):
    return brow_at(*SLEEPERS[side])


def pad(side):
    return pad_at(*SLEEPERS[side], 4 if side == "Right" else 5)


def pad_at(x, y, turn, bow, seed):
    """A thin broad skin stretched over the crown and the brow; in the middle it rises into the feeler, so there is no seam."""
    centre, crown, box = brow_at(x, y, turn, bow)
    ph = np.random.RandomState(seed).rand(4) * 6.28
    s_ = np.cross(crown, X)
    s_ /= np.linalg.norm(s_)
    t_ = np.cross(crown, s_)

    def point(u, t):
        an = 2 * math.pi * t
        way = s_ * math.cos(an) + t_ * math.sin(an)
        lobe = .5 + .5 * math.cos(7 * an + ph[0] + .5 * math.sin(2 * an))
        th = u * (1.50 + .12 * lobe + .12 * math.sin(2 * an + ph[1]))
        d = crown * math.cos(th) + way * math.sin(th)
        q = max(abs(d @ e) for e in box)
        r = min(.6 / q, .6 + .36 * (1 / q - 1) / .73) + .055 + .015 * math.sin(math.pi * min(1, u * 1.2)) - .03 * float(smooth_step(.9, 1, u))
        v = centre + d * r
        rise = float(1 - smooth_step(.12, .42, u))
        neck_ = centre + crown * (1.02 - .25 * u) + way * (.27 + .25 * u)
        v = v * (1 - rise) + neck_ * rise
        strand = .5 + .5 * math.sin(an * 9 + 2 * math.sin(an * 2 + ph[2]))
        return v, mix(PAD, .55 + .22 * strand * float(smooth_step(.1, .5, u)) - .3 * max(0, (u - .85) / .15) ** 2 + .1 * clouds(v, 3)), ROUGH["arm"]
    return point


def arm(side):
    centre, crown, _ = _brow(side)
    end = centre + crown * .86
    path = [np.array(q, float) for q in ARMS[side]] + [end + crown * 1.6, end + crown * .75, end + crown * .12]
    n, r = len(path), ARM_RADIUS
    foot = path[0] - (path[1] - path[0]) * .25
    limb = Limb([foot, *path], [r * 2.0, r * 1.5, *(r * (1.05 - .25 * i / n) for i in range(1, n - 2)), r * .85, r * .82], .62, "arm")
    return limb, ringed(limb, ARM)


@functools.lru_cache
def weapon_arm(side):
    """What stooper_arms.py needs to know of an arm."""
    skin = pad(side)
    centre, crown, _ = _brow(side)
    skin.middle = centre
    return SimpleNamespace(side=side, limb=arm(side)[0], stops=[*_arm_stops(), .965], centre=centre, crown=crown, pad=skin)


# ---- the skeleton
def skeleton() -> dict:
    """{bone: (point, parent)} in building axes."""
    bones = {"Root": (ROOT, None)}
    for name in ("Hump", "Chest", "Trunk", "Tail1", "Tail2", "Tail3", "TailEnd"):
        bones[name] = SPINE_PATH.frame(SEGMENT_JOINT[name])[0], SEGMENT_PARENT[name]
    for i, a, b in SKIN.plates:
        if i >= STIFF_ROWS:
            bones[plate_name(i, a, b)] = SKIN.root(i, (a + b) / 2), plate_parent(i, a, b)
    for row in range(len(LEGS)):
        for s, side in ((1, "Left"), (-1, "Right")):
            path, _ = leg_limb(row, s)
            for part, joint, parent in (("", 0, _segment(SPINE_PATH.share([path[0]])[0])), ("Knee", 2, f"Leg{row + 1}{side}"), ("Shin", 4, f"Leg{row + 1}{side}Knee"), ("Foot", 5, f"Leg{row + 1}{side}Shin")):
                bones[f"Leg{row + 1}{side}{part}"] = np.array(path[joint], float), parent
    stops = np.linspace(.08, 1, NECK_BONES + 1)
    for k in range(NECK_BONES):
        bones[f"Neck{k + 1}"] = NECK_PATH.frame(stops[k])[0], f"Neck{k}" if k else "Chest"
    bones["Head"] = np.array(NECK[-1], float), f"Neck{NECK_BONES}"
    for i, a, b in BROW.plates[1:]:
        if i:
            bones[keel_name(i, a, b)] = BROW.root(i, (a + b) / 2), "Head"
    for r, u in enumerate(KNEAD_ROWS):
        for c in range(KNEAD_COLUMNS):
            bones[f"Knead{r + 1}{'ABCDEF'[c]}"] = mantle(u, 2 * math.pi * c / KNEAD_COLUMNS)[0], "Head"
    for i in range(3):
        for s, side in ((1, "Left"), (-1, "Right")):
            path, _ = palp_limb(i, s)
            near = NECK_PATH.share([path[0]])[0]
            bones[f"Palp{i + 1}{side}"] = np.array(path[0], float), f"Neck{int(np.clip(np.searchsorted(stops, near), 1, NECK_BONES))}"
            bones[f"Palp{i + 1}{side}Tip"] = np.array(path[1], float), f"Palp{i + 1}{side}"
    for side in ARMS:
        limb, _ = arm(side)
        for k, stop in enumerate(_arm_stops()):
            bones[f"Arm{side}{k + 1}"] = limb.axis(stop)[0], f"Arm{side}{k}" if k else "Hump"
        bones[f"Pad{side}"] = _brow(side)[0] + _brow(side)[1] * .75, f"Arm{side}{ARM_BONES}"
        bones |= fight.bones(weapon_arm(side))
    for name, spot, _, parent, _ in _swells():
        bones[name] = spot, parent
    return bones | eyes().joints("Head")


def _arm_stops():
    return np.linspace(.07, .97, ARM_BONES + 1)[:-1]


def _segment(u):
    return [name for name, start in SEGMENTS if u >= start][-1]


def _swells():
    """(bone, point, way out, parent, middle) of every place that can bulge, numbered from the head to the hump."""
    out = []
    stops = np.linspace(.08, 1, NECK_BONES + 1)
    for k, u in enumerate(SWELLS_NECK):
        p, n, d, si = NECK_PATH.frame(u)
        for side, way in (("Left", si), ("Right", -si), ("Under", n), ("Upper", -n)):
            out.append((f"Swell{k + 1}{side}", p + way * .5, way, f"Neck{int(np.clip(np.searchsorted(stops, u), 1, NECK_BONES))}", (p, d, .75, .5)))
    for name, (spot, way, middle, d) in swell_spots().items():
        out.append((name, spot, way, _segment(SPINE_PATH.share([middle])[0]), (middle, d, 1.0, 1.0)))
    return out


def swell_spots():
    """{bone: (point, way out, middle, along)} of the bulges in the back, which follow those of the neck."""
    out = {}
    for k, u in enumerate(SWELLS_BODY):
        p, n, d, si = SPINE_PATH.frame(u)
        p = p + n * .3 * depth(u)
        for side, way, far in (("Left", si, width(u)), ("Right", -si, width(u)), ("Under", n, depth(u) * .6)):
            out[f"Swell{len(SWELLS_NECK) + k + 1}{side}"] = p + way * far * .8, way, p, d
    return out


def _bulging(weights, points):
    """Adds the bulges of the neck. Two ways and two places of them share each point, each by its part, so the lump is round from all sides;
    a point on the slant between two ways then hangs on them entirely, which is why no way may take more than SWELL_SHARE."""
    share = NECK_PATH.share(points)
    p, _, d, _ = (np.array(q) for q in zip(*(NECK_PATH.frame(u) for u in share)))
    out = points - p
    out -= d * (out * d).sum(1)[:, None]
    out /= np.linalg.norm(out, axis=1)[:, None] + 1e-6
    gap = SWELLS_NECK[0] - SWELLS_NECK[1]
    pushes = {}
    for name, _, way, _, _ in _swells()[:4 * len(SWELLS_NECK)]:
        place = smooth_step(0, 1, 1 - np.abs(share - SWELLS_NECK[int(name[5]) - 1]) / gap)
        pushes[name] = SWELL_SHARE * place * np.clip(out @ way, 0, 1) * smooth_step(.97, .80, share)  # the last pleats stay on the head
    spread = np.array(list(pushes.values()))
    rest = np.maximum(0, 1 - spread.sum(0))
    names, stack = [*weights, *pushes], np.concatenate([np.array(list(weights.values())) * rest, spread])
    stack = np.maximum(0, stack - np.sort(stack, axis=0)[-5])  # four bones for each point; the fifth fades out evenly, so no point jumps beside its neighbour
    return dict(zip(names, stack / stack.sum(0)))


# ---- the parts
def parts() -> list[dict]:
    """[{name, mesh: Body | Front, low, high, share, weights: {bone: array}}]"""
    jobs = []

    def add(name, mesh, draw, weigh, share=None, straight=None):
        jobs.append((name, mesh, draw, weigh, share, straight))

    def bony(name, mesh, limb, weigh, share, rows, segs, girth, soft=0):
        fine_rows, fine_segs = rows[0], segs[0]

        def draw(m, fine, shape=limb):
            tube(m, _bony(shape, soft), shape.radius, shape.axis, 0, 1, fine_rows, fine_segs if fine else segs[1], limb.length, girth, False, True, stops=None if fine else sorted([*limb.rows(rows[1]), *((.945, .968, .986) if soft else ())]))
        add(name, mesh, draw, weigh, share, functools.partial(draw, shape=limb.straight()))  # baked straight, so no ray meets the next bend

    add("Skin", "Body", SKIN.draw, lambda v: SKIN.weigh(skin_weights))

    for row in range(len(LEGS)):
        for s, side in ((1, "Left"), (-1, "Right")):
            path, limb = leg_limb(row, s)
            name = f"Leg{row + 1}{side}"
            line = np.array([limb.axis(k / 200)[0] for k in range(201)])
            near = lambda v, line=line: np.array([np.argmin(((line - q) ** 2).sum(1)) for q in v]) / 200  # noqa: E731
            stops = [0, *near(np.array(path, float)[[2, 4, 5]])]
            bony(name, "Body", limb, lambda v, near=near, stops=stops, name=name: chain(near(v), stops, [name, name + "Knee", name + "Shin", name + "Foot"], .04),
                 None if name == "Leg1Left" else "Leg1Left", (420, 12), (24, 7), 1.6, .1)

    # ---- the front half
    necks = [f"Neck{k + 1}" for k in range(NECK_BONES)]
    neck_stops = np.linspace(.08, 1, NECK_BONES + 1)[:-1]

    def draw_neck(m, fine):
        rows = np.linspace(.6, NECK_RINGS, 330) if fine else [k + q for k in range(1, NECK_RINGS) for q in (0, .24, .76)] + [NECK_RINGS]
        cols = 130 if fine else 14
        m.grid(len(rows), cols, lambda i, j: PLEATS.point(rows[i], j / cols), (0, 0, 7.6, 4.4), closed=True, flip=True)
        p, _, d, _ = NECK_PATH.frame(0)
        m.fan([len(m.v) - cols * len(rows) + j for j in range(cols)], p - d * .5, mix(FOLD, .3), ROUGH["flesh"], (GAP * 2, 0, .4))  # closed inside the body too
        end = [len(m.v) - 1 - cols + j for j in range(cols)]
        m.fan(end[::-1], HEAD_MIDDLE + _tilted(np.array((0, 1.6, .1))), mix(FOLD, .3), ROUGH["flesh"], (GAP, 0, .4))

    def weigh_neck(v):
        share = NECK_PATH.share(v)
        w = chain(share, [0, *neck_stops], ["Chest", *necks], .06)
        tail = smooth_step(.95, 1.0, share)  # the last pleat sits on the head
        w = {k: q * (1 - tail) for k, q in w.items()} | {"Head": tail}
        keep = np.argsort(np.argsort(-np.array(list(w.values())), axis=0), axis=0) < 2
        w = {k: q * m for (k, q), m in zip(w.items(), keep)}
        total = sum(w.values())
        return _bulging({k: q / total for k, q in w.items()}, v)
    add("Neck", "Front", draw_neck, weigh_neck)

    add("Brow", "Front", BROW.draw, lambda v: BROW.weigh(brow_weights))

    add("Mantle", "Front", functools.partial(draw_mantle, clusters=[eyes()]), lambda v: eyes().still(weigh_mantle)(v))
    jobs.extend(eyes().jobs("", "Front"))

    for i in range(3):
        for s, side in ((1, "Left"), (-1, "Right")):
            path, limb = palp_limb(i, s)
            line = np.array([limb.axis(k / 100)[0] for k in range(101)])
            near = lambda v, line=line: np.array([np.argmin(((line - q) ** 2).sum(1)) for q in v]) / 100  # noqa: E731
            name = f"Palp{i + 1}{side}"
            bony(name, "Front", limb, lambda v, near=near, name=name, elbow=np.array(path[1], float): chain(near(v), [0, near([elbow])[0]], [name, name + "Tip"], .05),
                 None if name == "Palp1Left" else "Palp1Left", (120, 12), (14, 4), .6)

    for side in ARMS:
        limb, point = arm(side)
        line = np.array([limb.axis(k / 300)[0] for k in range(301)])
        near = lambda v, line=line: np.array([np.argmin(((line - q) ** 2).sum(1)) for q in v]) / 300  # noqa: E731
        chain_names = [f"Arm{side}{k + 1}" for k in range(ARM_BONES)]
        add(f"Arm{side}", "Front", lambda m, fine, limb=limb, point=point: tube(m, point, limb.radius, limb.axis, 0, 1, 420 if fine else 44, 40 if fine else 9, limb.length, 2.0, False, False),
            lambda v, near=near, names=chain_names, side=side: fight.rises(weapon_arm(side), near(v)) if side == fight.LASH else chain(near(v), [0, *_arm_stops()[1:], .965], [*names, f"Pad{side}"], .035))

        def draw_pad(m, fine, side=side):
            skin = pad(side)
            na, nb = (80, 160) if fine else (10, 28)
            m.grid(na, nb, lambda i, j: skin(i / (na - 1), j / nb), (0, 0, 1.5, 3.6), closed=True, flip=True, split=True)
        u, t = np.repeat(np.linspace(0, 1, 10), 28), np.tile(np.arange(28) / 28, 10)
        add(f"Pad{side}", "Front", draw_pad, lambda v, side=side, u=u, t=t: fight.pad_weights(weapon_arm(side), u, t))
        fight.add_parts(add, "Front", weapon_arm(side))
    return draw_all(jobs)


# ---- Blender: bake and export
def build(folder: Path) -> dict:
    turn = roblox_axes
    seats = {side: {"root": turn(np.array((x, y, ROOT[2])) - ROOT), "turn": t, "bow": b} for side, (x, y, t, b) in SLEEPERS.items()}
    reach = {f"Arm{side}{k + 1}": np.diff([arm(side)[0].axis(q)[0] for q in (*_arm_stops(), .965)], axis=0)[k] for side in ARMS for k in range(ARM_BONES)}
    tuck, ways = {}, {}
    for side in ARMS:
        tuck |= fight.tuck(weapon_arm(side))
        ways[side] = {bone: {k: [turn(p) for p in q] if k == "slide" else {"axis": turn(q["axis"]), "degrees": [round(d, 2) for d in q["degrees"]]} for k, q in way.items()} for bone, way in fight.moves(weapon_arm(side)).items()}
    made = build_skinned(folder, NAME, parts(), skeleton(), ROOT, {"Body": MAP_SIZE, "Front": MAP_SIZE}, lambda n: pick(CAGE, CAGE_REST, n), lambda n: pick(SHARP, SHARP_REST, n),
                         {"rootAboveGround": float(ROOT[2]), "eyes": eyes().told(), "seats": seats, "aboutSeats": "where the outer sleepers stand: root position, turn about +Y and how far the head bows, in degrees",
                          "fight": {"about": "How a gripping arm becomes a weapon, each arm by itself: at the shares of the change in `at`, how far every bone has slid (studs) and turned (degrees about axis, right-handed) from rest, "
                                             "straight in between. At 0 the arm is the gripping one. The pad stays unturned from its arm while the change is above 0.", "at": list(fight.KEYS), "kinds": {fight.SICKLE: "Sickle", fight.LASH: "Lash"}, "arms": ways}},
                         reach, LIGHTER, tuck=tuck)
    glow_mask(folder, f"{NAME}_Front", [s for k in range(len(eyes().eyes)) for s in eyes().sheets(k)], ROOT, MAP_SIZE)
    return made


if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
