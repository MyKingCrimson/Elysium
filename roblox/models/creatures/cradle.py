"""Builds the Cradle: a huge curled body that hangs in its hall, holds an unborn larva in its hollow and carries its brood in pockets.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: bpy (Blender as a module), numpy, creature_kit.py, tiled_body.py, stooper.py (the folded head, worn here more than twice as big), clinger.py.
Public API: parts(), skeleton(), feelers(), crawlers(), command line.
Usage: python cradle.py <out-dir>   writes Cradle_<Mesh>.fbx (Tail, Front, Head, Brood, Larva, Veil), CradleFeeler_Body.fbx, their JSON and texture sheets
Rest pose: at rest over the unborn. Tail and Front are the two halves of one skin.
Building axes: X left, Y back, Z up, the floor at Z = 0, the curl seen from the front (-Y). The JSON uses Roblox axes, measured from the
middle of the curl (ROOT): building (x, y, z) is (-x, z, y) there. Everything that moves is a bone. The feelers to the sleepers are one mesh used many
times; Cradle.json says for each where its sleeper stands and which way it runs.
"""
from __future__ import annotations

import functools
import math
import sys
from pathlib import Path
from types import SimpleNamespace

import numpy as np

import clinger
import stooper
from creature_kit import FLESH, GAP, ROUGH, Course, Limb, Mesh, Pleats, build_skinned, chain, clouds, crooked, draw_all, mix, pick, rgb, ringed, roblox_axes, simplify, smooth_path, smooth_step, tube
from far_eye import Cluster, glow_mask
from tiled_body import TiledBody

NAME = "Cradle"
MAP_SIZE = {"Tail": 1024, "Front": 1024, "Head": 1024, "Brood": 1024, "Larva": 1024}
LIGHTER = {"Mid": .4, "Far": .12}  # shares of the triangles for further away
ROOT = np.array((0, 0, 20.5))  # the middle of the curl
CAGE = {"Tail": .5, "Front": .5, "Neck": .35, "Brow": .25, "Mantle": .5, "Pocket": .25, "Ball": .12, "Lash": .06, "Curl": .18, "Crown": .3, "Bud": .12, "Nail": .06, "Band": .25, "Lid": .1, "Gaze": .08, "Eye": .05, "Around": .18}
CAGE_REST = .2
SHARP = {"Tail": 180, "Front": 180, "Curl": 180, "Brow": 180, "Lash": 88, "Nail": 88, "Ball": 50}
SHARP_REST = 80

# ---- the great curl: from the tail (right) under the hollow, up on the left and over the top
RADIUS = 12.6
ANGLES = (-62, 176)
SPINE = tuple((RADIUS * (1 + .26 * (1 - q) ** 3) * 1.12 * math.cos(math.radians(-a - 60)), 1.56 * math.sin(q * 5) - 1.6 * max(0, (q - .75) / .25) ** 2,
               ROOT[2] + RADIUS * (1 + .26 * (1 - q) ** 3) * math.sin(math.radians(-a - 60))) for q, a in zip(np.linspace(0, 1, 15), np.linspace(*ANGLES, 15)))
WIDTH = ((0, .03, .08, .2, .4, .6, .78, .9, 1), (.35, 1.0, 1.7, 3.0, 4.4, 4.8, 4.4, 3.5, 2.7))
DEPTH = ((0, .03, .15, .35, .6, .8, .93, 1), (.22, .6, 1.2, 2.3, 3.0, 2.8, 2.2, 1.9))
ROWS = 24
CUT = 12  # plates from this row on belong to the Front mesh
FULL_ROWS = 7  # so many single plates on the tail
STIFF_ROWS = 6  # the plates of the tail move with the tail
SEGMENTS = tuple((f"Coil{k + 1}", start) for k, start in enumerate((0, .11, .23, .35, .48, .62, .76, .90)))
ANCHOR = 3  # the coil at the bottom of the curl: the others hang on it on both sides
BENDS = {f"Coil{k}": (-b, b) for k, b in ((1, 8), (2, 7), (3, 6), (5, 3), (6, 3), (7, 3), (8, 4))}
BEND_AXIS = (0, 1, 0)

PALE_LO, PALE_HI = ("#1d272d", "#7e8e91"), ("#66787c", "#e2e5dd")  # the shell of all castes, from the darkest to the palest
PEARL = ("#a3a9a9", "#eceae2")
SKIN_TONE = FLESH
LARVA = ("#4d565a", "#d8cdbd")
MILK = ("#8f9895", "#e9e2d6")


def _shell(t):
    """t = 0 to 1: how pale. Returns (points, shade) -> colour."""
    pale = .74 + .26 * t
    lo, hi = (rgb(d) * (1 - pale) + rgb(p) * pale for d, p in (PALE_LO, PALE_HI))
    return lambda points, shade: lo + (hi - lo) * np.clip(shade + .1 * clouds(points, .5, 3), 0, 1)[:, None]


def flesh(u, an):
    return SKIN.soft_belly(u, an, (.02, .12, .97, .90))


def plate_columns(i):
    if i < FULL_ROWS:
        return [(-1, 1)]
    return [(-1, -.62), (-.62, -.15), (-.15, .3), (.3, .7), (.7, 1)] if i % 2 else [(-1, -.4), (-.4, .06), (.06, .5), (.5, 1)]


SPINE_PATH = smooth_path(SPINE)
SKIN = TiledBody(SPINE_PATH, lambda u: np.interp(u, *WIDTH), lambda u: np.interp(u, *DEPTH), flesh, ROWS, plate_columns, spread=.2, right=(0, 1, 0),
                 brim=lambda u, x: 1.03 + 0 * x, swell=lambda u: .96 + .1 * smooth_step(.6, .9, u), flare=lambda u: .5 * smooth_step(.28, .52, u),
                 bulk=2.46, wear=2, calm=.4, seed=61, seam=(-.05, 0, .05), shell=lambda row, p, g: _shell(math.sin(math.pi * row / ROWS))(p, g), pearl=PEARL, flesh=SKIN_TONE, pillow=.05, ragged=.05, ridge=.02, front_cap=False, round_tip=True)


def plate_name(i, a, b):
    return f"Plate{i + 1}" + ("" if b - a > 1.9 else "ABCDE"[[c[0] for c in plate_columns(i)].index(a)])


def _segment(u):
    return [name for name, start in SEGMENTS if u >= start][-1]


def plate_parent(i, a, b):
    """The coil its free edge lies on, not the one its root is in."""
    return _segment(SKIN.share(SKIN.base(SKIN.edges[i], (a + b) / 2)))


def swell_spots():
    return {}


def skin_weights(share, lift, plate, base) -> dict:
    """{bone: weights} of the back and belly, at most four for each point."""
    return SKIN.weights(share, lift, plate, base, list(SEGMENTS), .035, plate_name, plate_parent, STIFF_ROWS, {}, 1.0)


def coil_weights(share) -> dict:
    """The same for something that sits on the bare skin at these shares of the spine."""
    return chain(share, [u for _, u in SEGMENTS], [n for n, _ in SEGMENTS], .035)


_SMOOTH_U, _SMOOTH_A = np.linspace(.02, .98, 193), np.linspace(-.3, math.pi + .3, 61)


@functools.cache
def _smooth_skin():
    """The bare skin without its folds, as a table."""
    at = np.zeros((len(_SMOOTH_U), len(_SMOOTH_A), 3))
    for e in np.linspace(-.014, .014, 5):
        for f in (-.12, 0, .12):
            at += np.stack([flesh(np.full(len(_SMOOTH_A), u + e), _SMOOTH_A + f)[0] for u in _SMOOTH_U]) / 15
    return at


def smooth_flesh(u, an):
    """One point of it."""
    table = _smooth_skin()
    i, j = (np.clip((q - s[0]) / (s[1] - s[0]), 0, len(s) - 1.001) for q, s in ((u, _SMOOTH_U), (an, _SMOOTH_A)))
    a, b = int(i), int(j)
    f, g = i - a, j - b
    return (table[a, b] * (1 - g) + table[a, b + 1] * g) * (1 - f) + (table[a + 1, b] * (1 - g) + table[a + 1, b + 1] * g) * f


def on_the_skin(u, an):
    """The bare skin without its folds: point, way out, along the body, round it, and how many studs one step of u and of the angle is."""
    p = smooth_flesh(u, an)
    along, round_ = (smooth_flesh(u + .02, an) - smooth_flesh(u - .02, an)) / .04, (smooth_flesh(u, an + .15) - smooth_flesh(u, an - .15)) / .3
    long, wide = np.linalg.norm(along), np.linalg.norm(round_)
    along = along / long
    round_ = round_ - along * (round_ @ along)
    round_ /= np.linalg.norm(round_)
    out = np.cross(along, round_)
    middle = SKIN.frame(np.array(u))[0]
    return p, out if out @ (p - middle) > 0 else -out, along, round_, long, wide


def moved(u, an, seat, x, y, h):
    """A point x studs along the skin and y round it from a seat, h studs above it: far from the seat it follows the skin, so nothing floats."""
    _, n, _, _, long, wide = seat
    q = smooth_flesh(u + x / long, min(an + y / wide, math.pi + .12))
    near = n * .7 + .3 * (q - np.asarray(SKIN.frame(np.array(np.clip(u + x / long, 0, 1)))[0])) / 3
    return q + near / np.linalg.norm(near) * h


# ---- the unborn in the hollow
LARVA_AT, LARVA_SIZE = np.array((.9, -1.2, 17.3)), 1.36
K = LARVA_SIZE
_turns = [(i / 12, math.radians(a)) for i, a in enumerate(np.linspace(118, 410, 13))]
CURL_SPINE = tuple((LARVA_AT[0] + K * (1.15 + 2 * f ** .8) * math.cos(t), LARVA_AT[1] - .5 * K * f + .5 * K * math.sin(f * 4), LARVA_AT[2] - .55 * K + K * (1.15 + 2 * f ** .8) * math.sin(t)) for f, t in _turns[:-2]) + tuple(
    tuple(LARVA_AT + K * np.array(q)) for q in ((2.5, -1.1, .70), (1.5, -1.25, 1.35), (.4, -1.2, 1.7)))  # and on into the head, so it grows out from under the folds
CURL_WIDTH = ((0, .15, .4, .7, 1), tuple(K * q for q in (.14, .42, .85, 1.15, .7)))
CURL_DEPTH = ((0, .15, .4, .7, 1), tuple(K * q for q in (.12, .32, .62, .95, .8)))
CURL_ROWS = 13
CURL_JOINTS = (("Curl1", 0), ("Curl2", .28), ("Curl3", .52), ("Curl4", .76))  # tail end first; Curl4 hangs on the larva's own bone
CROWN_AT, CROWN_SIZE, CROWN_TILT = LARVA_AT + K * np.array((.35, -1.1, 2.0)), K * np.array((2.45, 2.75, 2.3)), math.radians(24)
BUDS = ((-70, 2.3, .5), (-38, 3.1, -.6), (-14, 1.7, .4), (22, 2.8, .7), (58, 2.1, -.5))
CURL_NAILS = (.5, .62, .74)
VEIL_SIZE = K * np.array((5.0, 4.0, 4.75))
BANDS = (150, 192, 270, 318, 20)  # degrees round the veil where a soft band holds it


def curl_flesh(u, an):
    return CURL.soft_belly(u, an, (.05, .2, .95, .85), MILK)


CURL = TiledBody(smooth_path(CURL_SPINE), lambda u: np.interp(u, *CURL_WIDTH), lambda u: np.interp(u, *CURL_DEPTH), curl_flesh, CURL_ROWS, lambda i: [(-1, 1)], spread=.2, round_tip=True, right=(0, -1, 0),
                 brim=lambda u, x: 1.03 + 0 * x, swell=lambda u: .98 + 0 * u, bulk=.84, wear=1.5, calm=.2, seed=71, seam=(), shell=lambda row, p, g: _shell(.7 + .3 * row / CURL_ROWS)(p, g), pearl=PEARL, flesh=MILK)


def curl_name(i, a, b):
    return f"Scale{i + 1}"


def curl_parent(i, a, b):
    return [n for n, start in CURL_JOINTS if CURL.share(CURL.base(CURL.edges[i], 0)) >= start][-1]


def curl_weights(share, lift, plate, base) -> dict:
    return CURL.weights(share, lift, plate, base, list(CURL_JOINTS), .06, curl_name, curl_parent, 3, {}, 1.0)


# for test_plates.py: the plates of the larva on their own
CURL_PLATES = SimpleNamespace(SKIN=CURL, skin_weights=curl_weights, skeleton=lambda: skeleton(), BENDS={"Curl1": (-6, 6), "Curl2": (-6, 6), "Curl3": (-6, 6), "Curl4": (-4, 4)}, BEND_AXIS=BEND_AXIS, STIFF_ROWS=3,
                              plate_name=curl_name, swell_spots=lambda: {})


OVER_THE_BODY = np.array((.90, .14, -.56)) / np.linalg.norm((.90, .14, -.56))


def crown(u, t):
    """The larva's head, far too big for it: a long blunt hood in heavy folds that sag one over the next, with no face. Arrays in, points and shade out."""
    ph, th = np.pi * np.asarray(u, float), 2 * np.pi * np.asarray(t, float)
    d = np.stack(np.broadcast_arrays(np.sin(ph) * np.cos(th), np.sin(ph) * np.sin(th), np.cos(ph)), -1)
    x, y, z = d[..., 0], d[..., 1], d[..., 2]
    phase = 2.6 * z + .55 * np.sin(2.1 * x + 1) + .35 * np.sin(3.3 * x - 1.7 * y) + .3
    f = 0
    for shift in np.linspace(-.05, .05, 5):
        q = np.mod(phase + shift, 1.0)
        f = f + np.where(q < .7, (q / .7) ** .8, ((1 - q) / .3) ** .5) / 5
    low = np.clip(.75 - z, 0, 1) * np.clip(1.3 - .9 * np.clip(y, 0, 1), .3, 1)
    h = 1 + .17 * low * (f - .4) + .12 * np.clip(-y, 0, 1) * np.clip(-z, -1, 1)
    over = np.exp(-(np.arccos(np.clip(d @ OVER_THE_BODY, -1, 1)) / .62) ** 2.6)  # its lowest fold hangs over the first plate, so the body grows out from under it
    h = h + .47 * over
    v = d * h[..., None] * CROWN_SIZE
    v[..., 0] *= 1 - .20 * np.clip(z, 0, 1)
    c, s = math.cos(CROWN_TILT), math.sin(CROWN_TILT)
    v = np.stack([v[..., 0], v[..., 1] * c - v[..., 2] * s, v[..., 1] * s + v[..., 2] * c], -1) + CROWN_AT
    return v, .20 + .7 * f * low + .55 * np.clip(z, 0, 1) + .06 * clouds(v, 1.2, 4)


def bud(i):
    a, long, curve = BUDS[i]
    a = math.radians(a)
    out, side, long = np.array((math.sin(a), -math.cos(a) * .8, 0)), np.array((math.cos(a), math.sin(a), 0)), long * K
    b = CROWN_AT + K * np.array((2.0 * math.sin(a), -1.45 * math.cos(a) - .1, -1.0))
    way = ((0, 0, 0), (.3, 0, -.30), (.35, .35, -.62), (.1, .95, -.86), (-.1, 1.45, -.72), (-.05, 1.25, -.50))
    return Limb([b + out * o * K + side * curve * s * K + np.array((0, 0, z * long)) for o, s, z in way], [K * r for r in (.42, .33, .27, .22, .17, .11)], .7, "arm")


def curl_nail(k, s):
    p, n, _, si = CURL.frame(np.array(CURL_NAILS[k]))
    w, dp = CURL.width(CURL_NAILS[k]), CURL.depth(CURL_NAILS[k])
    path = [p + si * s * w * .7 + n * dp * .5, p + si * s * w * .8 + n * (dp * .6 + .7 * K), p + si * s * .3 * K + n * (dp * .6 + 1.0 * K)]
    return path, crooked(path, .08 * K)


def veil(u, t):
    """The thin cloudy skin round the larva: points and how far it hides what lies behind."""
    ph, th = np.pi * np.asarray(u, float), 2 * np.pi * np.asarray(t, float)
    x, y, z = np.broadcast_arrays(np.sin(ph) * np.cos(th), np.sin(ph) * np.sin(th), np.cos(ph))
    w = 1 + .05 * np.sin(1.5 * x + 1.1 * z + .7) + .03 * np.sin(2.2 * z - 1.6 * y)  # long soft waves: short ones would make flat sides
    sag = 1 - .07 * z  # a drop, heavier below
    v = np.stack([x * sag, y * sag, z], -1) * w[..., None] * VEIL_SIZE + LARVA_AT + np.array((0, -.5 * K, -.1 * K))
    drift = clouds(np.stack([x + .5 * np.sin(2 * z + y), y, z + .4 * np.sin(3 * x)], -1), 2.4, 8)
    return v, .13 + .20 * smooth_step(.0, 1.1, drift) + .14 * (np.abs(y) < .35) * (1 - np.abs(y) / .35)


@functools.cache
def _veil_table():
    """Points of the veil and the ways out of it."""
    e = .002
    u, t = np.linspace(.05, .95, 120)[:, None], np.linspace(0, 1, 240, False)[None]
    n = np.cross(veil(u + e, t)[0] - veil(u - e, t)[0], veil(u, t + e)[0] - veil(u, t - e)[0]).reshape(-1, 3)
    p = veil(u, t)[0].reshape(-1, 3)
    n /= np.linalg.norm(n, axis=1)[:, None]
    return p, n * np.sign(((p - LARVA_AT) * n).sum(1))[:, None]


BAND_FEET = ((.785, -4), (.492, -28), (.342, -28), (.199, 20), (.121, 4))  # (share, degrees from the middle of the belly to the front): between the hollows


@functools.cache
def band_end(i):
    """Where the cup of a band lies on the veil, and the way out of it."""
    t = math.radians(BANDS[i])
    lean = np.array((math.cos(t), -.35, math.sin(t)))
    p, ways = _veil_table()
    k = np.argmax((p - LARVA_AT) @ lean / np.linalg.norm(p - LARVA_AT, axis=1))
    return p[k], ways[k]


def band_path(foot, out, rim, off):
    """One easy bow, straight out of the skin and straight onto the veil."""
    pull = .9 * np.linalg.norm(foot - rim)
    t = np.linspace(0, 1, 7)[:, None]
    a, b = foot + out * .1, rim + off * .7
    bow = (2 * t ** 3 - 3 * t ** 2 + 1) * a + (t ** 3 - 2 * t ** 2 + t) * out * pull + (3 * t ** 2 - 2 * t ** 3) * b - (t ** 3 - t ** 2) * off * pull
    return [foot - out * .6, *bow, rim + off * .3, rim + off * .02]


def band(i):
    """A soft band from the belly to the veil; its round cup lies flat against it."""
    u, turn = BAND_FEET[i]
    foot, out, *_ = on_the_skin(u, math.pi / 2 + math.radians(turn))
    return u, Limb(band_path(foot, out, *band_end(i)), [1.3, .98, .66, .50, .44, .42, .48, .70, 1.0, 1.12], .75, "arm")


BAND_BONES = 4


# ---- the folded head, bent over the unborn: the head of the smaller kind, worn bigger and turned
HEAD_SCALE = 2.25
_tip = LARVA_AT + np.array((-.2, -.7, 4.65 * K))
HEAD_AT = _tip - HEAD_SCALE * np.array((6.6, .2, 3.98))


def head_place(v):
    v = np.asarray(v, float)
    return HEAD_AT + HEAD_SCALE * np.stack([-v[..., 1], v[..., 0], v[..., 2]], -1)


BROW = stooper.worn_brow(head_place, HEAD_SCALE, (0, -1, 0), lambda row, p, g: _shell(.05 + .07 * (stooper.KEEL_ROWS - row))(p, g))
_p, _, _d, _ = (np.asarray(q) for q in SKIN.frame(np.array(1.0)))


def _neck_line(steps=9, start=(-3.4, 10.0), end=5.0):
    """One even arc from inside the body to under the plates of the head, so the pleats never crowd each other. start = (studs along, pull), end = pull."""
    a, b = _p + _d * start[0], head_place((.12, -4.4, 7.62))
    way = b - head_place((.12, -3.9, 7.87))
    t = np.linspace(0, 1, steps)[:, None]
    return (2 * t ** 3 - 3 * t ** 2 + 1) * a + (t ** 3 - 2 * t ** 2 + t) * _d * start[1] + (3 * t ** 2 - 2 * t ** 3) * b + (t ** 3 - t ** 2) * way / np.linalg.norm(way) * end


NECK = tuple(_neck_line())
NECK_RADIUS, NECK_RINGS, NECK_BONES = (1.2, 1.7, 2.4, 2.85, 2.9, 2.75, 2.3, 1.6, .9), 9, 3
NECK_PATH = Course(NECK, 60, (0, 1.0, 0))
PLEATS = Pleats(NECK_PATH, NECK_RADIUS, NECK_RINGS, stooper.FOLD, (.45, .10, .14))
NECK_STOPS = np.linspace(.12, .8, NECK_BONES)

# ---- brood, legs and eyes on the inside of the curl; the front (-Y) is where the angle passes half pi
POCKET_ROWS, POCKETS = (.45, 1.12), 15
LASHES = np.linspace(.12, .9, 34)


def pockets():
    """[(share, angle, size, seed, a clinger looks out)]"""
    out = []
    for row, ph in enumerate(POCKET_ROWS):
        for i in range(POCKETS):
            u = .24 + .72 * (i + .5 * row + .18 * math.sin(i * 2.1 + row)) / POCKETS
            if u <= .93:
                out.append((u, math.pi / 2 + ph, (.60 + .42 * math.sin(math.pi * u)) * (1 + .30 * math.sin(i * 1.7 + row * 2.2)), len(out) + 1, (i * 7 + row * 3) % 5 != 0))
    return out


POCKETS_ALL = pockets()
CLUSTERS = (dict(begin=(1.6, -30, 28), towards=(1.7, -4.4, 27.4), out=(.1, -1, .05), size=.62, sizes=(1, .80, .66, .55, .42, .34), seed=5, shape=(1.5, .8), shut=(4,), skin=stooper.FOLD),
            dict(begin=(-1.6, -30, 31), towards=(-1.2, -4, 29.6), out=(-.1, -1, .1), size=.42, sizes=(1, .70, .50, .40), seed=8, shape=(1.3, .8), shut=(2,), skin=stooper.FOLD, first=7))
FIRST_EYE = dict(begin=(1.6, -30, 20.9), towards=(1.6, -5.7, 20.9), out=(.05, -1, .35), size=.62, sizes=(1,), seed=4, shut=(0,), skin=LARVA, raised=.02, first=11, plain=True)  # the unborn begins to see
EYES = [k for k, q in enumerate(POCKETS_ALL) if not q[4]][::2]  # an eye lies there instead of an empty pocket
OPEN_EYES = EYES[1:2]


@functools.cache
def _seat(k):
    return on_the_skin(*POCKETS_ALL[k][:2])


POCKET_AT = ((1.95, -.55), (1.72, -.16), (1.45, .17), (1.20, .50), (1.05, .72), (.95, .78), (.86, .70), (.79, .45), (.76, .10), (.60, -.05))  # how far from its middle, how high, both in sizes


def pocket(k):
    """A soft fold of skin with a hollow in it. s = 0 (deep in the body) to 1 (the floor of the hollow)."""
    u, angle, r, seed, _ = POCKETS_ALL[k]
    seat = _seat(k)
    q = np.random.RandomState(seed).rand(4) * 6.28
    line = smooth_path([(a, b, 0) for a, b in POCKET_AT], 12)

    def point(s, t):
        a, h = (np.interp(s, np.linspace(0, 1, len(line)), line[:, c]) for c in (0, 1))
        an = 2 * math.pi * t
        e = 1 + .10 * math.sin(2 * an + q[0]) + .02 * math.sin(5 * an + q[1])
        lip = 1 + .35 * max(0, math.cos(an - math.pi / 2)) if h > 0 else 1
        pleat = .05 * math.sin(9 * an + q[2]) * float(smooth_step(.05, .2, s) * smooth_step(.42, .25, s))
        v = moved(u, angle, seat, r * (a * e * 1.12 + pleat) * math.cos(an), r * (a * e + pleat) * math.sin(an), r * h * lip)
        deep = float(smooth_step(.62, .95, s))
        return v, mix(SKIN_TONE, .70 + .10 * clouds(v, 1.1) + 2 * pleat - .15 * float(smooth_step(.25, 0, s))) * (1 - .72 * deep), ROUGH["flesh"]
    return point


def ball_at(k):
    """(middle, axis, size) of the rolled clinger in a pocket."""
    u, _, r, seed, _ = POCKETS_ALL[k]
    p, n, along, round_, *_ = _seat(k)
    rs = np.random.RandomState(seed + 40)
    return p + n * r * (.36 + .22 * rs.rand()), along + round_ * rs.uniform(-.5, .5), r * .74


def lash(k):
    """One of the thin legs that stroke the hollow, all in one moving strip on the far side."""
    u = float(LASHES[k])
    p, n, d, *_ = on_the_skin(u, math.acos(.45))
    long = 2.4 + 1.4 * math.sin(math.pi * u)
    inwards = np.asarray(SKIN.frame(np.array(u))[1])
    sway = d * .55 * math.sin(u * 26)
    path = [p - inwards * .5, p + inwards * long * .35 + sway * .2, p + inwards * long * .62 + sway * 1.2, p + inwards * long + sway * .4, p + inwards * long * 1.2 + sway * 1.5]
    return path, Limb(path, [.19, .14, .16, .10, .05], .8, "nail")


def lid(k):
    """An eye low on her side: shut under one heavy lid, or a little open. s = 0 (deep in the skin) to 1 (the middle)."""
    u, angle, r, _, _ = POCKETS_ALL[k]
    seat = _seat(k)
    is_open = k in OPEN_EYES

    def point(s, t):
        an = 2 * math.pi * t
        a = 1.7 * (1 - s) if not is_open else 1.7 - s * .92
        x, y = a * math.cos(an), a * math.sin(an)
        h = 1.05 * math.exp(-(a / .95) ** 2.6) - .45 * float(smooth_step(1.1, 1.7, a))
        shade = .62
        if is_open:  # the two lids: thick rims round an almond
            almond = .46 * (1 - min(1, abs(x) / 1.0) ** 2)
            if s > .55:
                k_ = (s - .55) / .45
                y = y * (1 - k_) + math.copysign(almond, y) * k_
                x = x * (1 - .05 * k_)
                h = .95 * math.sqrt(max(.05, 1 - (x * x + y * y) / 2.6)) + .10 * math.sin(math.pi * k_) - .20 * k_ ** 3
                shade = .62 - .4 * k_
        else:
            slit = y + .22 * (1 - x * x)
            line = math.exp(-(slit / .07) ** 2) * float(smooth_step(1.0, .8, abs(x)))
            h += .10 * math.exp(-((slit - .16) / .13) ** 2) * float(smooth_step(1.0, .7, abs(x))) - .10 * line
            shade -= .5 * line
        v = moved(u, angle, seat, r * x * 1.25, r * y * .95, r * h * .62)
        return v, mix(SKIN_TONE, shade + .08 * clouds(v, 1.4)), ROUGH["flesh"]
    return point


def gaze(k):
    """(middle, way out, radius) of the ball in an open eye."""
    r = POCKETS_ALL[k][2]
    p, n, *_ = _seat(k)
    return p - n * r * .70, n, r * 1.26  # wide enough to fill the slit from side to side


# ---- the skeleton
def skeleton() -> dict:
    """{bone: (point, parent)} in building axes."""
    bones = {"Root": (ROOT, None)}
    ends = [u for _, u in SEGMENTS] + [1]
    bones[SEGMENTS[ANCHOR][0]] = np.asarray(SKIN.frame(np.array((ends[ANCHOR] + ends[ANCHOR + 1]) / 2))[0]), "Root"
    for k in range(ANCHOR - 1, -1, -1):
        bones[SEGMENTS[k][0]] = np.asarray(SKIN.frame(np.array(ends[k + 1]))[0]), SEGMENTS[k + 1][0]
    for k in range(ANCHOR + 1, len(SEGMENTS)):
        bones[SEGMENTS[k][0]] = np.asarray(SKIN.frame(np.array(ends[k]))[0]), SEGMENTS[k - 1][0]
    for i, a, b in SKIN.plates:
        if i >= STIFF_ROWS:
            bones[plate_name(i, a, b)] = SKIN.root(i, (a + b) / 2), plate_parent(i, a, b)
    # the head
    for k, u in enumerate(NECK_STOPS):
        bones[f"Neck{k + 1}"] = NECK_PATH.frame(float(u))[0], f"Neck{k}" if k else SEGMENTS[-1][0]
    bones["Head"] = head_place(stooper.NECK[-1]), f"Neck{NECK_BONES}"
    bones |= stooper.worn_bones(BROW, head_place)
    # the brood
    for k, (u, _, _, _, full) in enumerate(POCKETS_ALL):
        if full:
            bones[f"Ball{k + 1}"] = ball_at(k)[0], _segment(u)
    for k, u in enumerate(LASHES):
        bones[f"Lash{k + 1}"] = lash(k)[0][0], _segment(u)
    for k in OPEN_EYES:
        bones[f"Gaze{k + 1}"] = gaze(k)[0], _segment(POCKETS_ALL[k][0])
    # the unborn
    bones["Larva"] = LARVA_AT, "Root"
    for k in range(len(CURL_JOINTS) - 1, -1, -1):
        last = k == len(CURL_JOINTS) - 1
        bones[CURL_JOINTS[k][0]] = np.asarray(CURL.frame(np.array(.97 if last else CURL_JOINTS[k + 1][1]))[0]), "Larva" if last else CURL_JOINTS[k + 1][0]
    for i, a, b in CURL.plates:
        if i >= 3:
            bones[curl_name(i, a, b)] = CURL.root(i, 0), curl_parent(i, a, b)
    bones["Crown"] = CROWN_AT + K * np.array((0, .9, .2)), "Larva"
    for i in range(len(BUDS)):
        bones[f"Bud{i + 1}"], bones[f"Bud{i + 1}Tip"] = (bud(i).axis(0)[0], "Crown"), (bud(i).axis(.5)[0], f"Bud{i + 1}")
    for i in range(len(BANDS)):
        u, limb = band(i)
        for j in range(BAND_BONES):
            bones[f"Band{i + 1}{'ABCD'[j]}"] = limb.axis(j / BAND_BONES)[0], f"Band{i + 1}{'ABCD'[j - 1]}" if j else _segment(u)
    bones["Veil"] = LARVA_AT, "Root"
    for name, way in VEIL_WAYS.items():
        bones[name] = LARVA_AT + np.array(way) * VEIL_SIZE * .7, "Veil"
    for cluster, parent in [(c, "Head") for c in head_eyes()] + [(first_eye(), "Crown")]:
        bones |= cluster.joints(parent)
    return bones


@functools.lru_cache(None)
def head_eyes() -> list:
    return [stooper.in_the_folds(head_place, **c) for c in CLUSTERS]


@functools.lru_cache(None)
def first_eye() -> Cluster:
    m, (nu, nv) = Mesh(), (160, 240)
    v, g = crown(np.linspace(.0005, .9995, nu)[:, None], np.arange(nv)[None] / nv)
    m.grid(nu, nv, lambda i, j: (v[i, j], (0, 0, 0), 0), (0, 0, 9, 15), closed=True, flip=True)
    return Cluster.on(m, weigh=lambda v: "Crown", home="Crown", **FIRST_EYE)


VEIL_WAYS = {"VeilLeft": (1, 0, 0), "VeilRight": (-1, 0, 0), "VeilTop": (0, 0, 1), "VeilUnder": (0, 0, -1), "VeilFront": (0, -1, 0), "VeilBack": (0, 1, 0)}


def _nearest(line, v):
    return np.array([np.argmin(((line - q) ** 2).sum(1)) for q in v]) / (len(line) - 1)


# ---- the parts
def parts() -> list[dict]:
    """[{name, mesh, low, high, share, weights: {bone: array}}]"""
    jobs = []

    def add(name, mesh, draw, weigh, share=None, straight=None):
        jobs.append((name, mesh, draw, weigh, share, straight))

    def bony(name, mesh, limb, weigh, share, rows, segs, girth, colours=stooper.BONE):
        def point_of(shape):
            def point(s, t):
                v, _, _ = shape.point(s, t)
                middle = shape.axis(s)[0]
                step = (s * shape.length * 1.5) % 1
                return middle + (v - middle) * (.98 + .035 * step), mix(colours, .32 + .52 * step ** .7 + .17 * clouds(v, 1.3, 7)), .5
            return point

        def draw(m, fine, shape=limb):
            tube(m, point_of(shape), shape.radius, shape.axis, 0, 1, rows[0], segs[0] if fine else segs[1], limb.length, girth, False, True, stops=None if fine else limb.rows(rows[1]))
        add(name, mesh, draw, weigh, share, functools.partial(draw, shape=limb.straight()))

    # ---- the curl, in two halves
    add("Tail", "Tail", functools.partial(SKIN.draw, low=0, high=CUT), lambda v: SKIN.weigh(skin_weights, 0, CUT))
    add("Front", "Front", functools.partial(SKIN.draw, low=CUT, high=ROWS), lambda v: SKIN.weigh(skin_weights, CUT, ROWS))

    # ---- the head
    def draw_neck(m, fine):
        rows = np.linspace(.4, NECK_RINGS, 330) if fine else [k + q for k in range(NECK_RINGS) for q in (.1, .35, .65, .9)] + [NECK_RINGS]
        cols = 200 if fine else 20
        m.grid(len(rows), cols, lambda i, j: PLEATS.point(rows[i], j / cols), (0, 0, 14, 15), closed=True, flip=True)
        m.fan(list(range(cols)), np.mean(m.v[:cols], 0), mix(stooper.FOLD, .3), ROUGH["flesh"], (GAP, 0, .4))

    def weigh_neck(v):
        w = chain(NECK_PATH.share(v), [0, *NECK_STOPS, .9], [SEGMENTS[-1][0], *(f"Neck{k + 1}" for k in range(NECK_BONES)), "Head"], .08)
        return w
    add("Neck", "Head", draw_neck, weigh_neck)
    stooper.add_worn_head(add, "Head", BROW, head_place, HEAD_SCALE, head_eyes())
    for cluster in head_eyes():
        jobs.extend(cluster.jobs("", "Head"))

    # ---- the brood
    for k, (u, _, r, _, full) in enumerate(POCKETS_ALL):
        if k in EYES:
            continue

        def draw_pocket(m, fine, point=pocket(k), r=r):
            rows, cols = (70, 110) if fine else (9, 14)
            stops = np.linspace(0, 1, rows) if fine else (0, .13, .27, .40, .52, .62, .73, .86, 1)
            m.grid(rows, cols, lambda i, j: point(stops[i], j / cols), (0, 0, 2.6 * r, 7 * r), closed=True, flip=False)
            ring = [len(m.v) - cols + j for j in range(cols)]
            v, c, q = point(1, 0)
            m.fan(ring, np.mean([m.v[i] for i in ring], 0), c * .8, q, (GAP, 0, .55 * r))
        add(f"Pocket{k + 1}", "Brood", draw_pocket, lambda v, u=u: {n: np.full(len(v), float(w[0])) for n, w in coil_weights(np.array([u])).items() if w[0] > 0})
        if full:
            first = next(j for j, q in enumerate(POCKETS_ALL) if q[4])
            add(f"Ball{k + 1}", "Brood", lambda m, fine, k=k: clinger.draw_ball(m, fine, *ball_at(k)), lambda v, k=k: f"Ball{k + 1}", None if k == first else f"Ball{first + 1}")
    for k in range(len(LASHES)):
        bony(f"Lash{k + 1}", "Brood", lash(k)[1], lambda v, k=k: f"Lash{k + 1}", None if k == 0 else "Lash1", (120, 9), (12, 4), .9)
    for k in EYES:
        def draw_lid(m, fine, point=lid(k), r=POCKETS_ALL[k][2], shut=k not in OPEN_EYES):
            rows, cols = (80, 100) if fine else (8, 16)
            m.grid(rows, cols, lambda i, j: point(i / (rows - 1) * (.985 if shut else 1), j / cols), (0, 0, 1.7 * r, 7 * r), closed=True)
        add(f"Lid{k + 1}", "Brood", draw_lid, lambda v, u=POCKETS_ALL[k][0]: {n: np.full(len(v), float(w[0])) for n, w in coil_weights(np.array([u])).items() if w[0] > 0})
        if k in OPEN_EYES:
            add(f"Gaze{k + 1}", "Brood", functools.partial(_draw_gaze, k=k), lambda v, k=k: f"Gaze{k + 1}", None if k == OPEN_EYES[0] else f"Gaze{OPEN_EYES[0] + 1}")

    # ---- the unborn
    add("Curl", "Larva", CURL.draw, lambda v: CURL.weigh(curl_weights))

    def draw_crown(m, fine):
        nu, nv = (220, 320) if fine else (70, 96)
        v, g = crown(np.linspace(.0005, .9995, nu)[:, None], np.arange(nv)[None] / nv)
        m.grid(nu, nv, lambda i, j: (v[i, j], mix(LARVA, g[i, j]), ROUGH["flesh"]), (0, 0, 9, 15), closed=True, flip=True)
        if not fine:
            simplify(m, 1900)
        first_eye().cut(m, fine)
    add("Crown", "Larva", draw_crown, lambda v: "Crown")
    jobs.extend(first_eye().jobs("", "Larva"))
    for i in range(len(BUDS)):
        limb = bud(i)
        line = np.array([limb.axis(k / 100)[0] for k in range(101)])
        add(f"Bud{i + 1}", "Larva", lambda m, fine, limb=limb: tube(m, ringed(limb, LARVA, 1.6, .97), limb.radius, limb.axis, 0, 1, 200 if fine else 13, 40 if fine else 7, limb.length, 2.2, False, True),
            lambda v, line=line, i=i: chain(_nearest(line, v), [0, .5], [f"Bud{i + 1}", f"Bud{i + 1}Tip"], .2))
    for k in range(len(CURL_NAILS)):
        for s, side in ((1, "Right"), (-1, "Left")):
            bony(f"Nail{k + 1}{side}", "Larva", curl_nail(k, s)[1], lambda v, k=k: [n for n, start in CURL_JOINTS if CURL_NAILS[k] >= start][-1], None if (k, s) == (0, 1) else "Nail1Right", (80, 7), (10, 4), .5)
    for i in range(len(BANDS)):
        _, limb = band(i)
        line = np.array([limb.axis(k / 200)[0] for k in range(201)])

        def draw_band(m, fine, limb=limb):
            point = ringed(limb, stooper.ARM, .55, .7)
            rows, cols = (300, 90) if fine else (24, 18)
            tube(m, point, limb.radius, limb.axis, 0, 1, rows, cols, limb.length, 3.4, False, ((.93, .06), (.70, -.02), (.35, -.06)))
        add(f"Band{i + 1}", "Larva", draw_band, lambda v, line=line, i=i: chain(_nearest(line, v), np.arange(BAND_BONES) / BAND_BONES, [f"Band{i + 1}{q}" for q in "ABCD"], .09))
    return draw_all(jobs)


def _draw_gaze(m, fine, k):
    """A dull dark ball with a pale slit."""
    p, n, r = gaze(k)
    a = np.cross(n, (0, 0, 1.0))
    a /= np.linalg.norm(a)
    b = np.cross(n, a)
    rows, cols = (60, 90) if fine else (6, 14)

    def point(i, j):
        w, an = 1.25 * (1 - i / rows), 2 * math.pi * j / cols
        x, y = math.sin(w) * math.cos(an), math.sin(w) * math.sin(an)
        slit = math.exp(-(x / (.13 * max(.05, 1 - (y / .62) ** 2)) if abs(y) < .6 else 9) ** 2)
        ring = .5 + .5 * math.sin(an * 24)
        iris = float(smooth_step(.62, .5, math.hypot(x, y)))
        c = mix(("#20292e", "#46565c"), .4 + .3 * clouds(np.array((x, y, 0)), 3)) * (1 - iris) + mix(("#8d9a97", "#d5d9cf"), .4 + .4 * ring) * iris
        return p + r * (a * x + b * y + n * math.cos(w)), c * (1 - slit) + rgb("#14191c") * slit, .35
    m.grid(rows, cols, point, (0, 0, r * 1.3, r * 5), closed=True)
    m.fan([len(m.v) - cols + j for j in range(cols)], p + n * r, rgb("#14191c"), .35, (GAP, 0, .1))


# ---- the feelers to the sleepers
SEAT_RINGS = ((17, 13, 0), (24, 17, .5))  # radius, how many would stand all round, and how far the ring is turned
FEELER_BONES, FEELER_LONG, FEELER_RADIUS = 16, 26.0, .17


def sleepers():
    """[(x, y, turn, bow)]: two rings that face the middle, open towards the front."""
    out = []
    for radius, count, half in SEAT_RINGS:
        for i in range(count):
            a = 2 * math.pi * (i + half) / count + .05 * math.sin(i * 5.1 + radius)
            if abs((a + math.pi) % (2 * math.pi) - math.pi) >= .42:
                out.append((radius * math.sin(a), -radius * math.cos(a), math.degrees(a) + 180, 27, a, radius))
    return out


def feelers():
    """[(x, y, turn, bow, path)]: each comes out from under a free plate edge, hangs down to the floor and lies there up to its sleeper."""
    rows = [(i, x) for i in range(3, 17) for x in ((-.72, -.38, .38, .72) if i >= FULL_ROWS else (-.6, .6))]
    under = {q: (SKIN.base(SKIN.edges[q[0]] + .004, q[1]), SKIN.base(SKIN.edges[q[0]] - .012, q[1])) for q in rows}
    free = dict(under)
    out = []
    for n, (x, y, turn, bow, a, radius) in enumerate(sleepers()):
        spot = np.array(((12.5 if radius > 20 else 9.0) * math.sin(a), -3.0 * math.cos(a)))
        q = min(free, key=lambda q: np.linalg.norm(free[q][0][:2] - spot) + .5 * free[q][0][2])
        root, edge = free.pop(q)
        _, normal, d, _ = (np.asarray(v) for v in SKIN.frame(np.array(SKIN.edges[q[0]])))
        off = -normal
        start = root + off * .25
        out_ = np.array((math.sin(a), -math.cos(a), 0))
        ground = np.array((x, y, 0))
        head, crown_, _ = stooper.brow_at(x, y, turn, bow)
        top = head + crown_ * .86
        low = start[2]
        path = [start, edge + off * .30 - d * .5, edge + off * 1.1 - d * 1.1 + out_ * .3 + np.array((0, 0, -.6)), edge + out_ * 2.2 - d * .8 + np.array((0, 0, -(low - .9) * .6)),
                edge * np.array((.62, .62, 0)) + ground * .38 + np.array((.8 * math.sin(n * 2.1), 0, .35)), ground - out_ * 5.0 + np.array((.6 * math.sin(n * 1.7), 0, .28)),
                ground - out_ * 3.1 + np.array((.4 * math.sin(n), 0, .3)), ground - out_ * 2.3 + np.array((0, 0, 1.5)), ground - out_ * 1.75 + np.array((0, 0, 3.4)), top - out_ * .9 + np.array((0, 0, .55)), top + crown_ * .75, top + crown_ * .1]
        line = smooth_path(path, 30)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        even = np.linspace(run[-1], 0, FEELER_BONES + 1)  # from the sleeper on
        out.append((x, y, turn, bow, np.stack([np.interp(even, run, line[:, c]) for c in range(3)], 1)))
    return out


FEELER_SEAT = (0.0, 0.0, 0.0, 27.0)


def feeler_skeleton() -> dict:
    head, crown_, _ = stooper.brow_at(*FEELER_SEAT)
    bones = {"Root": (np.zeros(3), None), "Pad": (head + crown_ * .75, "Root")}
    for k in range(FEELER_BONES):
        bones[f"Feeler{k + 1}"] = head + crown_ * (.96 + FEELER_LONG * k / FEELER_BONES), "Root"
    return bones


def feeler_parts() -> list[dict]:
    """One feeler, straight up from the brow of a sleeper in the middle."""
    head, crown_, _ = stooper.brow_at(*FEELER_SEAT)
    r = FEELER_RADIUS
    limb = Limb([head + crown_ * (.80 + (FEELER_LONG + .1) * q) for q in np.linspace(0, 1, 9)], [r * 1.0, r, r, r * 1.05, r * 1.1, r * 1.15, r * 1.25, r * 1.45, r * 1.7], .7, "arm")
    skin = stooper.pad_at(*FEELER_SEAT, 4)

    def draw(m, fine):
        tube(m, ringed(limb, stooper.ARM, 1.45, 1.01), limb.radius, limb.axis, 0, 1, 900 if fine else 66, 24 if fine else 6, limb.length, 1.1, False, True)

    def weigh(v):
        share = ((v - head) @ crown_ - .96) / FEELER_LONG
        return chain(share, [0, *(np.arange(1, FEELER_BONES) / FEELER_BONES)], [f"Feeler{k + 1}" for k in range(FEELER_BONES)], .02)

    def draw_pad(m, fine):
        na, nb = (80, 160) if fine else (8, 22)
        m.grid(na, nb, lambda i, j: skin(i / (na - 1), j / nb), (0, 0, 1.5, 3.6), closed=True, flip=True)
    return draw_all([("Feeler", "Body", draw, weigh, None, None), ("Pad", "Body", draw_pad, lambda v: "Pad", None, None)])


def crawlers():
    """[(point, way up, way ahead)] of the unrolled brood on her side."""
    out = []
    for u, x, t in ((.30, -.80, 20), (.42, -.62, -30), (.50, -.88, 60), (.61, -.55, 10), (.72, -.8, -40), (.36, -.3, 0), (.55, -.25, 30)):
        e = .02
        p = SKIN.base(u, x)
        along, across = SKIN.base(u + e, x) - SKIN.base(u - e, x), SKIN.base(u, x + e) - SKIN.base(u, x - e)
        up = np.cross(along, across)
        up /= np.linalg.norm(up)
        up = up if up @ (p - np.asarray(SKIN.frame(np.array(u))[0])) > 0 else -up
        along = along / np.linalg.norm(along)
        ahead = along * math.cos(math.radians(t)) + np.cross(up, along) * math.sin(math.radians(t))
        out.append((p + up * .24 * SKIN.bulk, up, ahead))
    return out


# ---- Blender: bake and export
def paint_veil(folder: Path, size=512):
    """The veil needs no bake: its colour and how far it hides are drawn straight onto its sheet."""
    from PIL import Image
    u, t = (np.arange(size) + .5)[:, None] / size, (np.arange(size) + .5)[None] / size
    _, a = veil(u, t)
    v = np.stack(np.broadcast_arrays(np.sin(np.pi * u) * np.cos(2 * np.pi * t), np.sin(np.pi * u) * np.sin(2 * np.pi * t), np.cos(np.pi * u)), -1)
    c = mix(("#b9c4c0", "#f2f4ee"), .6 + .4 * clouds(v, 2.2, 5))
    Image.fromarray((np.dstack([np.clip(c, 0, 1), np.clip(a, 0, 1)]) * 255 + .5).astype(np.uint8)).save(folder / f"{NAME}_Veil_Color.png")


def veil_mesh() -> tuple:
    """(Mesh, weights)"""
    rows, cols = 25, 36
    m = Mesh()
    m.grid(rows, cols, lambda i, j: (veil(max(.002, min(.998, i / (rows - 1))), j / cols)[0], (1, 1, 1), .3), (0, 0, 1, 1), closed=True)
    d = (np.array(m.v) - LARVA_AT) / VEIL_SIZE
    d /= np.linalg.norm(d, axis=1)[:, None]
    pull = {n: np.clip(d @ np.array(w), 0, 1) ** 2 for n, w in VEIL_WAYS.items()}
    return m, {n: w / sum(pull.values()) for n, w in pull.items()}


def build(folder: Path) -> dict:
    turn = roblox_axes
    seats = [{"root": turn(np.array((x, y, 3.0)) - ROOT), "turn": t, "bow": b, "path": [turn(p - ROOT) for p in path]} for x, y, t, b, path in feelers()]
    walk = [{"at": turn(p - ROOT), "up": turn(up), "ahead": turn(ahead)} for p, up, ahead in crawlers()]
    more = {"rootAboveGround": float(ROOT[2]), "feelers": seats, "crawlers": walk, "eyes": {k: v for c in (*head_eyes(), first_eye()) for k, v in c.told().items()},
            "aboutFeelers": "one CradleFeeler_Body each: `root` = the sleeper's HumanoidRootPart, `turn` about +Y and `bow` in degrees, `path` = where Feeler1, Feeler2, ... lie, from the brow to the plate it comes out of"}
    made = build_skinned(folder, NAME, parts(), skeleton(), ROOT, MAP_SIZE, lambda n: pick(CAGE, CAGE_REST, n), lambda n: pick(SHARP, SHARP_REST, n), more, None, LIGHTER, ("Tail", "Front"), {"Veil": veil_mesh()})
    for mesh, clusters in (("Head", head_eyes()), ("Larva", [first_eye()])):
        glow_mask(folder, f"{NAME}_{mesh}", [s for c in clusters for k in range(len(c.eyes)) for s in c.sheets(k)], ROOT, MAP_SIZE[mesh])
    paint_veil(folder)
    return made


def build_feeler(folder: Path) -> dict:
    return build_skinned(folder, "CradleFeeler", feeler_parts(), feeler_skeleton(), np.zeros(3), {"Body": 512}, lambda n: .06, lambda n: 80, {}, None, LIGHTER)


if __name__ == "__main__":
    made = (build_feeler if "feeler" in sys.argv[2:] else build)(Path(sys.argv[1]))
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
