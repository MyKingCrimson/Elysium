"""Builds the resting form of the Elder Mind: a low hill of skin with the curled bodies of its kin pressing out, six jointed feelers against the ceiling, its shell folded round it.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: bpy (Blender as a module), numpy, creature_kit.py, tiled_body.py, elder_walker.py (colours of the shell: it is the same creature).
Public API: parts(), skeleton(), shelling(t), command line.
Usage: python elder_rest.py <out-dir>   writes ElderRest_<Mesh>.fbx (HillLeft, HillRight, ShellLeft, ShellRight, Limbs), ElderRest.json and the texture sheets, with ElderRest_Limbs_Emissive.png: the glow in the skin of the feelers
Rest pose: open and listening. shelling(0 .. 1) = where every bone goes while it closes; the JSON holds it in eleven steps.
Building axes: X left, Y back, Z up, the floor at Z = 0. The JSON uses Roblox axes, measured from ROOT: building (x, y, z) is (-x, z, y) there.
Left and Right are the creature's own. The shell is a dome of rings round the Y axis. Every plate is a piece of one ring and only turns about that axis,
so plates pass each other at the same distance in every position: they cannot cut through one another.
"""
from __future__ import annotations

import functools
import math
import sys
from pathlib import Path

import numpy as np

from creature_kit import ARM, FLESH, ROUGH, Limb, Mesh, build_skinned, chain, clouds, draw_all, mix, pick, smooth_path, smooth_step, tube
from elder_walker import BONE, PEARL, RIDGE, _tone, broken
from far_eye import Cluster, glow_mask as eye_light
from tiled_body import TiledBody

NAME = "ElderRest"
MAP_SIZE = {"HillLeft": 1024, "HillRight": 1024, "ShellLeft": 1024, "ShellRight": 1024, "Limbs": 1024, "Eyes": 1024}
LIGHTER = {"Mid": .4, "Far": .12}  # shares of the triangles for further away
ROOT = np.array((0, 0, 14.0))
CAGE, CAGE_REST = {"Hill": .8, "Plate": .40, "Ridge": .25, "Feeler": .3, "Pad": .2, "Eye": .15, "Around": .6}, .2
SHARP, SHARP_REST = {"Hill": 180, "Ridge": 180, "Feeler": 88, "Pad": 88}, 70
CEILING = 52.0  # the hall it lies in must be this high where the pads touch

# ---- the hill of skin
HALF_WIDE, HALF_LONG, HIGH, SQUARE = 34.0, 28.6, 17.0, 2.4
# the bodies that melded into it: middle x y, turned by (degrees), long, half wide, how far it presses out
BODIES = ((-13, -19, 200, 17, 2.7, .9), (9, -20, -20, 15, 2.3, .8), (-2, -9.5, 75, 15, 2.5, 1.0), (-23, -6, 115, 15, 2.4, .85), (21, -9, 60, 17, 2.8, 1.0), (12, 1, 150, 14, 2.3, .8), (-11, 2, 30, 16, 2.7, .9),
          (26, 3, 100, 11, 1.9, .7), (-26, 7, 80, 11, 2.0, .7), (4, 12, 10, 16, 2.6, .8), (-19, -14.5, 150, 8, 1.3, .55), (17, -17, 130, 7, 1.2, .5), (-5, -17, 165, 12, 2.0, .75), (27, -10, 70, 9, 1.6, .7),
          (-29, -1, 95, 9, 1.6, .6), (14, -9, 5, 11, 1.7, .7), (-15, -2, 40, 12, 2.0, .8), (-14, 14, 160, 15, 2.5, .85), (17, 14, 35, 15, 2.5, .85))
FEELERS = ((-7, -9, -13, -13, 1.35), (6, -6, 11, -10, 1.2), (-15, 0, -27, -1, 1.25), (16, 0, 28, 2, 1.35), (-2, 5, -3, 8, 1.15), (-10, -16, -1, -21, 1.05))  # foot x y, pad x y, half thick
RIMS = 12
# how far apart the lines of the light mesh lie: closer towards the steep rim
HILL_RINGS = np.concatenate([np.linspace(.025, .84, 36), np.linspace(.865, 1, 14)])


def ridge_x(y):
    """The ridge winds a little over the hill."""
    y = np.asarray(y, float)
    return 1.1 * np.sin(y * .11 + .6) * np.clip((HALF_LONG - np.abs(y)) / 10, 0, 1)


@functools.lru_cache(None)
def _bodies():
    """Points along every curled back and its folded legs: x, y, half wide, how many segments along, how far it presses out, 1 = leg."""
    out = []
    for k, (x, y, a, long, w, h) in enumerate(BODIES):
        n, s = 70, 1 if k % 2 else -1
        t = np.linspace(0, 1, n)
        an = np.radians(a) + np.linspace(-1.15, 1.15, n) * s
        way = np.stack([np.cos(an), np.sin(an)], 1)
        line = np.cumsum(way, 0) * long / n
        line += np.array((x, y)) - line.mean(0)
        wide = w * np.sin(np.pi * np.clip(.10 + .86 * t, 0, 1)) ** .55 * (1 + .25 * np.exp(-((t - .12) / .08) ** 2))
        out.append(np.c_[line, wide, t * long / (w * .62), np.full(n, h), np.zeros(n)])
        for j in range(5):
            i = int(n * (.24 + .12 * j))
            side = np.array((-way[i, 1], way[i, 0])) * s
            q = np.linspace(0, 1, 26)[:, None]
            hip = line[i] + side * wide[i] * .8
            knee = hip + side * w + way[i] * w * .5
            foot = knee - way[i] * w * 1.25 + side * w * .35
            out.append(np.c_[np.where(q < .5, hip + (knee - hip) * q * 2, knee + (foot - knee) * (q * 2 - 1)), np.full(26, w * .17), np.zeros(26), np.full(26, h * .62), np.ones(26)])
    return np.concatenate(out)


def _pressed(points):
    """How far the bodies under the skin push it out at (n, 2) places, and how pale that makes it."""
    lines = _bodies()
    out, pale = np.zeros(len(points)), np.zeros(len(points))
    for i in range(0, len(points), 3000):
        p = points[i:i + 3000]
        near = np.hypot(p[:, 0:1] - lines[None, :, 0], p[:, 1:2] - lines[None, :, 1]) / lines[None, :, 2]
        high, light = np.zeros(len(p)), np.zeros(len(p))
        for leg in (0, 1):
            own = lines[:, 5] == leg
            j = near[:, own].argmin(1)
            b, c = near[:, own][np.arange(len(j)), j], lines[own][j]
            swell = np.exp(-(b ** 2) ** (1.1 if leg else 1.5) * .75)
            seg = 1.0 if leg else np.abs(np.sin(np.pi * (c[:, 3] + .22 * b * b))) ** .5
            high = np.maximum(high, c[:, 4] * (swell * 1.05 if leg else swell * 1.9 * (.74 + .26 * seg) + .75 * np.exp(-(b / 2.1) ** 2)))
            light = np.maximum(light, swell * (.30 + .30 * seg) * c[:, 4])
            if not leg:
                moat = np.exp(-((b - 1.55) / .3) ** 2) * .35 * c[:, 4]
                high -= moat * (high < .3)
                light -= moat * .6
        out[i:i + 3000], pale[i:i + 3000] = high, light
    return out, pale


def _bare_hill(ring, turn):
    """The hill without the bodies: ring 0 = the top, 1 = the floor; turn in radians, 0 = left, half pi = behind."""
    ring, turn = np.broadcast_arrays(np.asarray(ring, float), np.asarray(turn, float))
    co, si = np.cos(turn), np.sin(turn)
    reach = ((np.abs(co) / HALF_WIDE) ** SQUARE + (np.abs(si) / HALF_LONG) ** SQUARE) ** (-1 / SQUARE) * (1 + .018 * np.sin(2 * turn + .7) + .014 * np.sin(5 * turn + 2))
    x, y = ring * reach * co, ring * reach * si
    lump = lambda a, b, w: np.exp(-((x / HALF_WIDE - a) ** 2 + (y / HALF_LONG - b) ** 2) / w ** 2)  # noqa: E731
    high = HIGH * np.maximum(0, 1 - ring ** 3.2) ** .52 * (1 + .22 * lump(-.35, -.1, .36) - .16 * lump(.05, -.55, .22) + .16 * lump(.55, -.1, .28) - .12 * lump(.25, .2, .25))
    x = x + ridge_x(y) * np.exp(-(x / 9) ** 2)
    ph = turn * 13 + 2.2 * np.sin(turn * 2 + 1) + 1.2 * np.sin(ring * 5)
    sag = (np.sqrt(np.sin(ph * .5) ** 2 + .02) ** .8 - .6) * smooth_step(.70, .9, ring)  # it hangs in heavy folds round the foot
    out = 1 + .040 * sag * smooth_step(0, .2, 1 - ring)
    for k, (fx, fy, *_) in enumerate(FEELERS):  # drawn up softly round every feeler
        d = np.hypot(x - fx, y - fy)
        high = high + 5.0 * np.exp(-(d / 2.9) ** 1.5)
    return np.stack([x * out, y * out, high + .9 * sag * smooth_step(0, .25, 1 - ring) * smooth_step(1, .8, ring)], -1), sag


# thin old plates over the bodies, in bands across the back. The middle band is free on both sides, the others look forward or backward from it, so each lies on the start of the next.
# one row a band: along the back, half long, then the places across it where the band is broken; a piece in every gap but those left out
BANDS = ((-1.0, 5.6, (-29, -17, -6.5, 8.5, 20.5, 31), ()), (-9.4, 5.2, (-32, -21, -10.5, 5.0, 15.5, 27, 33), (4,)), (-17.4, 5.0, (-28, -14.5, -4.5, 10.5, 22, 30), ()), (-25.0, 4.6, (-21, -9, 6.5, 18.5), (0,)),
         (7.6, 5.3, (-33, -23.5, -11, 4.5, 16, 28), (0,)), (15.4, 5.0, (-28, -15.5, -5.5, 9, 21, 30), (3,)), (23.0, 4.7, (-22, -10, 5.5, 17.5), ()),
         (-30.4, 3.5, (-19, -6), ()), (-29.6, 3.3, (12, 22), ()), (-13, 5.6, (33.5, 42.5), ()), (-4.5, 6.0, (-43, -33), ()), (9.5, 5.4, (32.5, 42), ()), (29.6, 3.4, (-17, -4), ()))  # the last six are strays, slipped down the flanks
STRAYS = len(BANDS) - 6
PLATE_LOW, PLATE_HIGH = .30, .95  # studs a plate stands over the skin where it begins and at its free edge


def _worn(t, seed):
    """An edge worn down by age, 0 to 1: slow waves and a notch here and there, not a row of chips."""
    notch = np.maximum(np.exp(-((t - .6 * np.sin(2.7 * seed)) / .07) ** 2), .7 * np.exp(-((t - .8 * np.sin(1.9 * seed + 2)) / .045) ** 2))
    return np.clip(.62 + .24 * np.sin(3.3 * t + 1.7 * seed) + .12 * np.sin(8.1 * t + seed) - .6 * notch, 0, 1)


def _old_plates(p):
    """The plates at points of the bare hill: how high they stand, how much of the skin is under them (0 to 1), and their shade."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    along, across = y + np.sign(y) * np.maximum(0, 13 - z) * .55, x + np.sign(x) * np.maximum(0, 14 - z) * .75  # rolled out a little where it is steep
    along = along + .9 * np.sin(.13 * across + 1) + .5 * np.sin(.31 * across)  # no band runs straight
    skin = np.min([np.hypot(x - fx, y - fy) - 3.3 - .5 * np.sin(3 * np.arctan2(y - fy, x - fx) + k) for k, (fx, fy, *_) in enumerate(FEELERS)], 0)  # they leave the drawn-up skin of the feelers free
    skin = np.minimum(skin, z - 3.6)
    high, under, shade = np.zeros(x.shape), np.zeros(x.shape), np.zeros(x.shape)
    for b, (middle, half, cuts, gone) in enumerate(BANDS):
        way = -1 if middle < 0 else 1
        for k, (a0, a1) in enumerate(zip(cuts[:-1], cuts[1:])):
            if k in gone:
                continue
            seed = 5 * b + 3 * k
            v = (across - (a0 + a1) / 2) / ((a1 - a0) / 2)
            t = (way * (along - middle) + half) / (2 * half) + .05 * np.sin(seed)
            chip = _worn(v, seed)
            end = 1 - .16 * np.abs(v) ** 3 - .13 * (1 - chip)
            sides = ((1 - np.abs(v)) * (a1 - a0) / 2 + .45 - 1.1 * (1 - _worn(2 * t - 1, seed + 1 + 2 * np.sign(v))))
            start = (t + .02) * 2 * half if b else (t - .16 * np.abs(v) ** 3 - .13 * (1 - _worn(v, seed + 2))) * 2 * half
            inside = np.minimum(np.minimum((end - t) * 2 * half, sides), np.minimum(start, skin))
            if b >= STRAYS:  # broken loose on all sides: an uneven, roundish piece that hangs a little askew
                t = t + .22 * v * np.sin(seed + 1)
                turn = np.arctan2(2 * t - 1, v)
                out = (np.abs(v) ** 2.3 + np.abs(2 * t - 1) ** 2.3) ** (1 / 2.3)
                inside = np.minimum((1 - .34 * (1 - _worn(turn / 2, seed)) - .10 * np.sin(2 * turn + seed) - out) * half, skin)
            far = np.hypot(v * .55, t + .25)  # it grew from the middle of where it begins
            groove = np.abs(np.sin(np.pi * (far * 4.5 + .06 * np.sin(4 * v + seed)))) ** .6
            rise = PLATE_LOW + (PLATE_HIGH - PLATE_LOW) * (np.clip(t, 0, 1) if b else np.clip(.55 + 1.2 * np.abs(t - .5) ** 1.5, 0, 1)) + .07 * (groove - .6)
            if b >= STRAYS:  # thin, with a soft edge: a steep one tears into dark drips on the coarser mesh of the game
                mine = .62 * rise * smooth_step(0, .8, inside)
            else:
                mine = rise * smooth_step(0, .34, inside) ** .6
            top = mine > high
            high = np.where(top, mine, high)
            pale = smooth_step(.75, .15, inside) * .45
            shade = np.where(top, .26 + .20 * groove + .16 * t + pale, shade)
            under = np.maximum(under, smooth_step(-.5, .5, inside))
    return high, under, shade


def hill(ring, turn):
    """(points, shade of the skin, share of plate, shade of the plate)"""
    e = 1e-3
    p, sag = _bare_hill(ring, turn)
    ring, turn = np.broadcast_arrays(np.asarray(ring, float), np.asarray(turn, float))
    r = np.clip(ring, .01, .985)
    way = np.cross(_bare_hill(r + e, turn)[0] - _bare_hill(r - e, turn)[0], _bare_hill(r, turn + e)[0] - _bare_hill(r, turn - e)[0])
    way /= np.linalg.norm(way, axis=-1, keepdims=True)
    out, pale = (q.reshape(ring.shape) for q in _pressed(p[..., :2].reshape(-1, 2)))
    calm = np.ones(ring.shape)
    for fx, fy, *_ in FEELERS:
        calm *= smooth_step(1.5, 4.5, np.hypot(p[..., 0] - fx, p[..., 1] - fy))
    calm = calm * smooth_step(0, .10, 1 - ring) * smooth_step(1.0, 3.2, np.abs(p[..., 0] - ridge_x(p[..., 1])))
    x, y = p[..., 0], p[..., 1]
    crease = np.sin(38 * turn + 7 * np.sin(ring * 6) + 5 * np.sin(.2 * x)) * smooth_step(.35, .6, ring) + np.sin(.47 * x + 3 * np.sin(.45 * y)) * np.sin(.52 * y + 2 * np.sin(.26 * x))
    high, under, worn = _old_plates(p)
    beside = smooth_step(.6, 2.4, np.abs(p[..., 0] - ridge_x(p[..., 1])))  # they run on under the ridge, but lie low there
    out = out * (1 - .82 * under) + .5 * under
    p = p + way * (out * calm + high * (.45 + .55 * beside) + .10 * crease * (1 - under) * smooth_step(0, .1, 1 - ring))[..., None]
    p[..., 2] = np.where(ring >= 1, -.4, p[..., 2])
    return p, .33 + .24 * sag + .07 * crease + 1.25 * pale * calm * (1 - .6 * under) + .10 * clouds(p, .5, 4) - .25 * under, smooth_step(.05, .22, high), worn


CLUSTERS = (dict(begin=(14, -80, 12), towards=(13.5, -25, 9.5), out=(.12, -1, .40), size=3.0, sizes=(1, .85, .72, .62, .52, .45, .38, .32, .27, .22), seed=6, shape=(1.35, .85), shut=(4, 8), skin=FLESH),
            dict(begin=(-15, -80, 12), towards=(-16, -24, 9), out=(-.2, -1, .35), size=1.5, sizes=(1, .70, .52, .40), seed=9, shape=(1.2, .9), shut=(3,), skin=FLESH, first=11),
            dict(begin=(24, -60, 24), towards=(20.5, -10.5, 18), out=(.2, -1, .55), size=1.1, sizes=(1, .75, .50), seed=11, skin=FLESH, first=15))


@functools.lru_cache(None)
def clusters() -> list:
    """Three groups of eyes between the bodies in front. Each hangs on a bone of its own, Around1 to Around3, that is drawn in with the skin round it."""
    m, (nu, nv) = Mesh(), (300, 700)
    v = hill(np.linspace(.01, 1, nu)[:, None], 2 * np.pi * np.arange(nv)[None] / nv)[0]
    m.grid(nu, nv, lambda i, j: (v[i, j], (0, 0, 0), 0), (0, 0, 1, 1), closed=True, flip=True)
    return [Cluster.on(m, weigh=weigh_hill, home=f"Around{k + 1}", bright=1.4, **c) for k, c in enumerate(CLUSTERS)]


def weigh_skin(v):
    weigh = weigh_hill
    for cluster in clusters():
        weigh = cluster.still(weigh)
    return weigh(v)


def draw_hill(m, fine, side):
    """One half; the cut runs under the ridge and both halves share its points."""
    rings = np.linspace(.004, 1, 420) if fine else np.array([.004, *HILL_RINGS])
    turns = (0 if side > 0 else np.pi) + np.linspace(-np.pi / 2, np.pi / 2, 620 if fine else 109)
    p, g, old, worn = hill(rings[:, None], turns[None])
    p[0] = hill(np.array(.004), np.array(np.pi / 2))[0]  # the top is one point
    where = _flat(p)
    shell = _tone(.75)(p.reshape(-1, 3), worn.ravel()).reshape(p.shape)  # the oldest, palest shade of the shell
    colour = mix(FLESH, g) * (1 - old[..., None]) + shell * old[..., None]
    base = m.grid(len(rings), len(turns), lambda i, j: (p[i, j], colour[i, j], ROUGH["flesh"] - .08 * old[i, j]), (0, 0, 1, 1), flip=True)
    k = 0
    for i in range(len(rings) - 1):
        for j in range(len(turns) - 1):
            m.uv[k] = [tuple(where[a, b]) for a, b in ((i + 1, j), (i + 1, j + 1), (i, j + 1), (i, j))]
            k += 1
    first = [(f, u) for f, u in zip(m.f[:len(turns) - 1], m.uv)]
    for k, (f, u) in enumerate(first):  # no quads that shrink to a line at the top
        m.f[k], m.uv[k] = (f[0], f[1], base(0, 0)), [u[0], u[1], u[3]]
    keep = sorted({v for f in m.f for v in f})
    new = {v: i for i, v in enumerate(keep)}
    m.f = [tuple(new[v] for v in f) for f in m.f]
    m.v, m.c, m.r = ([q[v] for v in keep] for q in (m.v, m.c, m.r))
    for cluster in clusters():
        if cluster.centre[0] * side > 0:
            cluster.cut(m, fine)


def _flat(p):
    """Rolled out from the top, so the steep rim gets its real size on the sheet."""
    run = np.concatenate([np.zeros((1, p.shape[1])), np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=2), 0)])
    run = run.mean(1, keepdims=True) * .35 + run * .65
    way = p[len(p) // 2, :, :2] / np.linalg.norm(p[len(p) // 2, :, :2], axis=1)[:, None]
    return run[..., None] * way[None]


def rim_place(k):
    a = 2 * math.pi * k / RIMS
    return _bare_hill(.93, a)[0]


def weigh_hill(v):
    """The rim follows twelve bones round it, the rest the hill; bodies and feet of the feelers move the skin over them. Never more than four at a time: two of the rim, one body or foot, and the hill."""
    ring_turn = np.arctan2(v[:, 1], v[:, 0])
    ring = (np.abs(v[:, 0] / HALF_WIDE) ** SQUARE + np.abs(v[:, 1] / HALF_LONG) ** SQUARE) ** (1 / SQUARE)
    outer = np.clip(ring / .93, 0, 1)  # evenly from the middle, so the whole hill can draw itself together
    w = {}
    for k in range(RIMS):
        gap = np.abs((ring_turn * RIMS / (2 * math.pi) - k + RIMS / 2) % RIMS - RIMS / 2)
        w[f"Rim{k + 1}"] = np.clip(1 - gap, 0, 1) ** 2 * (3 - 2 * np.clip(1 - gap, 0, 1)) * outer
    top = smooth_step(1.0, .8, ring)
    for k, (x, y, _, long, wide, _) in enumerate(BODIES):
        w[f"Body{k + 1}"] = .4 * np.exp(-(((v[:, 0] - x) ** 2 + (v[:, 1] - y) ** 2) / (.36 * long + .6 * wide) ** 2) ** 1.5) * top
    for k, (x, y, *_) in enumerate(FEELERS):
        w[f"Foot{k + 1}"] = .95 * np.exp(-(((v[:, 0] - x) ** 2 + (v[:, 1] - y) ** 2) / 3.0 ** 2) ** 1.5)
    names = list(w)
    every = np.stack([w[n] for n in names], 1)
    own = every[:, RIMS:]
    first, second = np.sort(own, 1)[:, [-1, -2]].T[..., None]
    own = np.where(own == first, first - second * np.clip(second / np.maximum(first, 1e-9), 0, 1) ** 2, 0)  # one body at a time; between two of them neither
    every = np.concatenate([every[:, :RIMS] * (1 - own.sum(1, keepdims=True)), own], 1)
    out = {n: every[:, i] for i, n in enumerate(names) if every[:, i].max() > .004}
    return out | {"Hill": 1 - sum(out.values())}


# ---- the shell: nine rings, each side of a ring in four plates that slide out from under one another
RINGS, PLATES, DOME_WIDE, DOME_LONG = 6, 3, 27.0, 28.4
OVER = 1.36  # a ring is this much longer than its share, so it covers the start of the next
ARC, STEP, FIRST = 33.0, 29.0, -2.5  # degrees: length of a plate, from one to the next when shut, where the lowest begins
FOLDED, FOLD_STEP = -23.5, 3.4  # degrees: where the plates begin when folded away, partly in the ground; each looks out over the one before it
APART = 9.0  # studs each half stands aside when open
UNDER, THICK, STAND = .95, .80, 3.4  # studs: a plate lies this far under the one below it; its thickness; how high a ring stands over the next


def dome(y):
    """Radius of the shell at y."""
    return DOME_WIDE * np.sqrt(np.maximum(0, 1 - np.abs(np.asarray(y, float) / DOME_LONG) ** 2.2))


def _ring_line(j, u):
    """y and radius along ring j, u = 0 in front (under the ring before it) to 1 (its free edge). The same for all its plates: only so can they slide."""
    u = np.asarray(u, float)
    a = -1 + 2 * j / RINGS
    b = min(1.0, a + 2 / RINGS * OVER)
    y = DOME_LONG * (a + (b - a) * u)
    small = np.clip(dome(y) / 9, 0, 1)
    stand = STAND * smooth_step(.26, .70, u) * (j < RINGS - 1)
    groove = np.abs(np.sin(np.pi * (u * 4 + .15 * np.sin(5 * u + j)))) ** .6
    return y, dome(y) + (stand + .30 * groove * smooth_step(0, .08, u) * smooth_step(.86, .78, u)) * small, small, groove


def folded(k, j=0, side=1):
    """Uneven steps: no two plates end at the same height."""
    return FOLDED + FOLD_STEP * k + 1.1 * math.sin(2.3 * j + 1.7 * k + side)


def shut(k):
    return FIRST + STEP * k


PLATE_US = np.array((0, .045, .13, .26, .40, .55, .70, .78, .86, .955, 1))  # the game mesh; the sculpted one breaks off along the same lines, so its rim is painted where the game's rim is
PLATE_TS = np.array((0, .05, .18, .31, .44, .57, .70, .82, .90, .945, .98, 1))


def _chipped(x, at, scale, shift, seed):
    return np.interp(x, at, np.clip(broken(at * scale + shift, seed), 0, 1))


def plate(side, j, k, u, t, inner):
    """u = along the creature, t = 0 (low edge) to 1 (high edge). Points as they lie when folded away, and shade."""
    u, t = np.broadcast_arrays(np.asarray(u, float), np.asarray(t, float))
    u = u - (.11 * (1 - _chipped(t, PLATE_TS, .8, .23 * k, 3 * j + side)) * smooth_step(.85, 1, u) if j < RINGS - 2 else 0)  # its free edge is broken off unevenly; what is left still lies on the same ring
    y, r, small, groove = _ring_line(j, u)
    rag = 3.0 * (1 - _chipped(u, PLATE_US, .9, 0, 2 * j + 1))  # degrees its high edge is uneven
    rag = rag * (.35 if k == PLATES - 1 else 1)  # the highest ones meet under the ridge
    an = np.radians(folded(k, j, side) + ARC * t - np.maximum(0, rag) * t ** 3 - 2.2 * (1 - (4 * u * (1 - u)) ** .25) * t ** 6)
    round_ = np.where(t < .5, np.clip(np.sin(np.pi * np.minimum(t, .5)) * 3, 0, 1) ** .6, np.sqrt(np.maximum(0, 1 - (np.maximum(0, t - .92) / .08) ** 2)))  # the high edge is as thick as the plate and rounded
    r = r - (UNDER * k + THICK * (.5 + .5 * round_ if inner else .5 - .5 * round_)) * small
    p = np.stack([side * (r * np.cos(an) + APART), y, r * np.sin(an)], -1)
    return p, (.30 + .35 * groove + .1 * np.sin(6 * t + j) if inner else .08 + .56 * groove * (.45 + .55 * u) + .10 * t)


def plate_name(side, j, k):
    return f"Plate{'Left' if side > 0 else 'Right'}{j + 1}{'ABCD'[k]}"


def draw_plate(m, fine, side, j, k):
    """One closed skin: along the outside, round the free edge and back inside; it runs out to nothing at its low and high edge."""
    us = np.linspace(0, 1, 120) if fine else PLATE_US
    ts = np.linspace(0, 1, 160) if fine else PLATE_TS
    top, g1 = plate(side, j, k, us[None], ts[:, None], False)
    low, g2 = plate(side, j, k, us[::-1][None], ts[:, None], True)
    lips = []
    for a, b, d in ((top[:, -1], low[:, 0], 1), (low[:, -1], top[:, 0], -1)):
        way = np.array((0, d, 0)) * (np.linalg.norm(a - b, axis=1) / 2)[:, None]
        lips.append(np.stack([(a + b) / 2 + (a - b) / 2 * math.cos(w) + way * math.sin(w) for w in (np.linspace(0, np.pi, 9)[1:-1] if fine else (np.pi / 2,))], 1))
    tone = _tone(.25 + .4 * abs(j - 2) / 4)
    outside = tone(top.reshape(-1, 3), g1.ravel()).reshape(top.shape)
    edge = smooth_step(.955, .99, us)[None, :, None] * .7 + smooth_step(.95, .99, ts)[:, None, None] * .45  # the pale rim of a growing shell
    outside = outside * (1 - np.clip(edge, 0, .8)) + mix(PEARL, .5) * np.clip(edge, 0, .8)
    points = np.concatenate([top, lips[0], low, lips[1]], 1)
    colours = np.concatenate([outside, np.broadcast_to(mix(PEARL, .55), lips[0].shape), mix(PEARL, g2) * .8, np.broadcast_to(mix(PEARL, .4), lips[1].shape)], 1)
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=2).mean(1))])
    step = np.linalg.norm(np.diff(np.concatenate([points, points[:, :1]], 1), axis=1), axis=2).mean(0)
    step[len(us):] *= .35  # hardly anyone sees the inside
    m.surface(points, colours, np.full(points.shape[:2], ROUGH["shell"]), along, np.concatenate([[0], np.cumsum(step)]), flip=side < 0)


# ---- the pale ridge, from the floor in front over the hill to the floor behind
RIDGE_ROWS, RIDGE_BONES, RIDGE_WIDE = 30, 14, 1.55
RIDGE_SUNK = 1.15  # studs it lies in the seam of the closed shell


def _ridge_points(ys):
    """On the hill at these y, a little sunk into it."""
    out = []
    for y in ys:
        ring = np.linspace(.004, 1, 300)
        line = _bare_hill(ring, math.copysign(math.pi / 2, y))[0]
        k = np.argmin(np.abs(line[:, 1] - y))
        out.append(line[k] + np.array((0, 0, .25)))
    return out


_side = [np.array((0, -HALF_LONG - 1.3, -.2)), np.array((0, -HALF_LONG - .7, 3.4)), *_ridge_points((-26.5, -23, -18, -12, -6, -.5, .5, 6, 12, 18, 23, 26.5)), np.array((0, HALF_LONG + .7, 3.4)), np.array((0, HALF_LONG + 1.3, -.2))]
_line = smooth_path(_side, 30)
_run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(_line, axis=0), axis=1))])
_even = np.linspace(0, _run[-1], 500)
RIDGE_LINE = np.stack([np.interp(_even, _run, _line[:, k]) for k in range(3)], 1)
for _k in range(3):  # its bends are as wide as it is
    RIDGE_LINE[8:-8, _k] = np.convolve(np.pad(RIDGE_LINE[:, _k], 8, "edge"), np.hanning(19) / np.hanning(19).sum(), "same")[16:-16]
RIDGE_LONG = float(_run[-1])


def _ridge_wide(u):
    return RIDGE_WIDE * (.45 + .55 * np.sin(np.pi * np.clip(.04 + .92 * np.asarray(u, float), 0, 1)) ** .5)


def _keel_skin(u, an):
    p, n, _, si = RIDGE_SKIN.frame(u)
    return p + si * (_ridge_wide(u) * .9 * np.cos(an))[..., None] + n * (.45 * np.sin(an))[..., None], mix(FLESH, .3 + 0 * u)


RIDGE_SKIN = TiledBody(RIDGE_LINE, _ridge_wide, lambda u: .95 * _ridge_wide(u), _keel_skin, RIDGE_ROWS, lambda i: [(-1, 1)], spread=.05, round_tip=True, brim=lambda u, x: 1.0 + 0 * x, swell=lambda u: 1 + 0 * u,
                       bulk=2.1, wear=2.2, calm=.2, rise=lambda i: 1.5, ragged=.06, ridge=.03, seed=17, small=True, seam=(), right=(-1, 0, 0),
                       shell=lambda row, p, g: mix(RIDGE, .05 + .55 * g + .1 * clouds(p, .9, 3)) * (.80, .83, .86), pearl=PEARL, flesh=FLESH)


# ---- the feelers
FEELER_BONES, LETTERS = 10, "ABCDEFGHIJ"  # evenly spaced, so it bends softly


@functools.lru_cache(None)
def feeler(k):
    """(joints, limb): from inside the hill to under its pad."""
    x, y, tx, ty, r = FEELERS[k]
    rs = np.random.RandomState(k + 2)
    ring = np.linspace(.01, .99, 400)
    line = _bare_hill(ring, math.atan2(y, x))[0]
    foot = line[np.argmin(np.hypot(line[:, 0] - x, line[:, 1] - y))]
    end = np.array((tx, ty, CEILING))
    up = np.array((0, 0, 1.0))
    sway = [foot + (end - foot) * q + np.array((rs.uniform(-1.9, 1.9), rs.uniform(-1.3, 1.3), 0)) for q in (.36, .70)]
    path = smooth_path([foot - 4.4 * up, foot + 2.2 * up, *sway, end - 4.6 * up, end - .9 * up], 40)  # straight up out of the skin and straight up to the ceiling, one soft curve between
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    path = np.stack([np.interp(np.linspace(0, run[-1], 13), run, path[:, c]) for c in range(3)], 1)
    limb = Limb(path, [r * (1.1 - .5 * i / 12) for i in range(13)], .9, "nail")
    s = np.linspace(0, 1, len(limb.q))
    limb.q[:, 3] *= 1 + 1.5 * (1 - smooth_step(0, .18, s)) ** 1.5  # the skin is drawn up along it
    limb.q[:, 3] *= 1 + .13 * np.exp(-((np.mod(s * 5 + .5, 1) - .5) / .17) ** 2) * smooth_step(.12, .25, s) * smooth_step(1, .9, s)  # a soft swelling at every second joint
    even = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(limb.q[:, :3], axis=0), axis=1))])
    joints = [np.array([np.interp(q * even[-1], even, limb.q[:, c]) for c in range(3)]) for q in np.linspace(0, 1, FEELER_BONES + 1)]
    return joints, limb


PAD_HIGH, PAD_THICK = 1.3, 1.05


def draw_pad(m, fine, k):
    """A thick, slightly domed plate that is one with the end of its feeler. Its ribs grow from its back (+Y) to a broken edge in front, like a plate of the shell: it holds on to the ceiling, and lies as a lid on the folded body."""
    end = feeler(k)[0][-1]
    seed = np.random.RandomState(k + 40).rand(3) * 6.28
    wide = 5.6
    # (share of the way out, studs under its own top): up the neck, along the underside, round the rim, back over the top
    line = [(.15, 3.3), (.17, 2.6), (.24, 1.9), (.45, PAD_THICK + .1), (.75, PAD_THICK), (.93, PAD_THICK * .92), (.99, PAD_THICK * .6), (1.0, PAD_THICK * .3), (.965, .05), (.88, 0), (.72, 0), (.55, 0), (.38, 0), (.20, 0)]
    line = smooth_path(line, 12 if fine else 1)
    rows, cols = len(line), 170 if fine else 26
    tone = _tone(.30)

    def top_of(x, y):
        """Studs under the ceiling, and how deep in a groove, at shares x, y of the way out."""
        far = np.hypot(x * .85, y - 1.05) / 2.05  # 0 at its back edge to 1 at the front edge
        rib = abs(math.sin(math.pi * (far * 5 + .10 * math.sin(4 * x + seed[2])))) ** .6
        return PAD_HIGH * min(1.0, x * x + y * y) ** 1.2 - .16 * rib, rib

    def at(i, j):
        a, h = line[i]
        an = 2 * math.pi * round(j) / cols
        front = float(smooth_step(.2, -.6, math.sin(an)))  # 1 at the free edge
        chip = float(np.interp(an, _PAD_TURNS, np.clip(broken(_PAD_TURNS * .35, 3), 0, 1), period=2 * math.pi))
        size = a * (1 - (.05 + .13 * front) * (1 - chip) * float(smooth_step(.45, 1, a)))
        x, y = size * math.cos(an), size * math.sin(an) * 1.12
        sunk, rib = top_of(x, y)
        under = i < rows * .45
        pressed = float(smooth_step(.52, .90, a)) * (.65 + .35 * math.sin(2 * an + seed[0])) if fine else 0  # its rim is puckered where it was pressed on, more on one side than on the other
        pucker = abs(math.sin(9 * an + 1.6 * math.sin(3 * an + seed[1]) + 1.2 * math.sin(9 * a))) ** .7
        x, y = x * (1 - .022 * pressed * (1 - pucker)), y * (1 - .022 * pressed * (1 - pucker))
        p = np.array((end[0] + wide * x, end[1] + wide * y, CEILING - max(0.0, sunk + h + (.34 * (.4 + .6 * float(smooth_step(1, .93, a))) if under else -.16) * pressed * (pucker - .6))))
        if under:
            ring = abs(math.sin(a * 13 + .5 * math.sin(3 * an + seed[2])))
            return p, mix(ARM, .28 + .42 * ring * (1 - .6 * pressed) + .55 * pressed * (pucker - .5) + .1 * clouds(p, 1.2, 6)), ROUGH["flesh"]
        shade = tone(p[None] * 1.0, np.array([.10 + .60 * rib + .25 * pressed * (pucker - .6)]))[0]
        pale = float(smooth_step(.93, 1.0, a)) * .55
        return p, np.asarray(shade) * (1 - pale) + np.asarray(mix(PEARL, .5)) * pale, ROUGH["shell"]
    f = m.grid(rows, cols, at, (0, 0, wide * 1.6, wide * 2.6), closed=True)
    m.fan([f(rows - 1, j) for j in range(cols)], np.array((end[0], end[1], CEILING - max(0.0, top_of(0, 0)[0]))), tone(end[None], np.array([.4]))[0], ROUGH["shell"], (60, 0, .3))
    m.fan([f(0, j) for j in range(cols)][::-1], np.array((end[0], end[1], CEILING - 3.4)), mix(ARM, .4), ROUGH["flesh"], (120, 0, .3))


FLAP_WAYS = {"A": (0, -1, 0), "B": (1, 0, 0), "C": (0, 1, 0), "D": (-1, 0, 0)}  # front, left, back, right: out from the middle of the pad
FLAP_AT, FLAP_OPEN = 2.8, 22  # studs from the middle where the edge of a pad bends; degrees that lay it flat against the rock


def weigh_pad(v, k):
    """The middle follows the pad, the edge four flaps that run softly into one another."""
    end = feeler(k)[0][-1]
    x, y = (v[:, 0] - end[0]) / 5.6, (v[:, 1] - end[1]) / 5.6
    edge = smooth_step(.36, .66, np.hypot(x, y / 1.12))
    turn = np.arctan2(y, x)
    out = {}
    for name, way in FLAP_WAYS.items():
        gap = np.abs((turn - math.atan2(way[1], way[0]) + math.pi) % (2 * math.pi) - math.pi) / (math.pi / 2)
        out[f"Pad{k + 1}Rim{name}"] = edge * smooth_step(1, 0, gap)
    return {f"Pad{k + 1}": 1 - sum(out.values())} | out


_PAD_TURNS = np.linspace(0, 2 * math.pi, 26, endpoint=False)  # the corners of the game mesh: the sculpted pad breaks off between the same ones


FEELER_LINES = [0, .035, .07, .105, *np.linspace(.14, 1, 33)]
GLOW_AT, GLOW_LONG = .42, .17  # share of a feeler: where its skin glows brightest, and how far it takes to fade


# ---- the skeleton
def ridge_place(k):
    return RIDGE_LINE[int(round((k + .5) / RIDGE_BONES * (len(RIDGE_LINE) - 1)))]


def skeleton() -> dict:
    """{bone: (point, parent)} in building axes."""
    bones = {"Root": (ROOT, None), "Hill": (np.array((0, 0, 8.0)), "Root")}
    for k in range(RIMS):
        bones[f"Rim{k + 1}"] = rim_place(k), "Root"
    for k, (x, y, *_) in enumerate(BODIES):
        ring = np.linspace(.01, .99, 300)
        line = _bare_hill(ring, math.atan2(y, x))[0]
        bones[f"Body{k + 1}"] = line[np.argmin(np.hypot(line[:, 0] - x, line[:, 1] - y))] - np.array((0, 0, 2.0)), "Hill"
    for k in range(len(FEELERS)):
        joints, limb = feeler(k)
        bones[f"Foot{k + 1}"] = joints[0], "Hill"
        for i in range(FEELER_BONES):
            bones[f"Feeler{k + 1}{LETTERS[i]}"] = joints[i], f"Feeler{k + 1}{LETTERS[i - 1]}" if i else f"Foot{k + 1}"
        bones[f"Pad{k + 1}"] = joints[-1], f"Feeler{k + 1}{LETTERS[FEELER_BONES - 1]}"
        for name, way in FLAP_WAYS.items():
            bones[f"Pad{k + 1}Rim{name}"] = joints[-1] + FLAP_AT * np.array(way), f"Pad{k + 1}"
    for k in range(RIDGE_BONES):
        bones[f"Ridge{k + 1}"] = ridge_place(k), "Root"
    for s, side in ((1, "Left"), (-1, "Right")):
        bones[f"Shell{side}"] = np.array((s * APART, 0, 0)), "Root"
        for j in range(RINGS):
            for k in range(PLATES):
                bones[plate_name(s, j, k)] = np.array((s * APART, float(_ring_line(j, .5)[0]), 0)), f"Shell{side}"  # on the axis it turns about
    for k, cluster in enumerate(clusters()):
        bones[f"Around{k + 1}"] = cluster.centre, "Hill"
        bones |= cluster.joints(f"Around{k + 1}")
    return bones


# ---- shelling up
SHELL_TIMES = {"feelers": (0, .5), "draw_in": (.12, .62), "together": (.12, .55), "slide": (.38, .92), "ridge": (.10, .48), "ridge_up": (.46, .84)}  # the ridge first lies down on the lids; the closing shell then lifts it into its seam


def _turn(axis, a):
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    k = np.array(((0, -axis[2], axis[1]), (axis[2], 0, -axis[0]), (-axis[1], axis[0], 0)))
    return np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * k @ k


def _turn_between(a, b):
    a, b = (np.asarray(q, float) / np.linalg.norm(q) for q in (a, b))
    axis = np.cross(a, b)
    if np.linalg.norm(axis) < 1e-9:
        return np.eye(3)
    return _turn(axis, math.atan2(np.linalg.norm(axis), a @ b))


DRAWN_WIDE, DRAWN_LONG, DRAWN_UP = .56, .62, -5.2
AROUND_OUT = 1.7, .5, .4  # studs a group of eyes comes forward while the hill draws in
FEET_SINK = 1.6  # studs: the skin that was drawn up round a feeler goes down when it is gone
LID_PLACES = {5: (-1, 0), 1: (1, 0), 0: (-1, 1), 3: (1, 1), 2: (-1, 2), 4: (1, 2)}  # feeler: (side, row from the front)
LID_ACROSS, LID_ROWS = 5.9, ((-9.4, 17.6, 11, 0), (-.8, 20.3, 0, 0), (7.8, 17.6, 11, 180))  # studs from the middle; for each row (y, height, slope outward, turn: the row behind looks back)


def _lid(k):
    """(place, turn): the middle pair lies on top; the pairs before and behind it slip under its edges and slope down with the body, free edges outward."""
    side, row = LID_PLACES[k]
    y, high, slope, turn = LID_ROWS[row]
    return np.array((side * LID_ACROSS, y, high)), math.radians(slope), math.radians(15 * side), math.radians(turn)



def _drawn_in(p, q):
    """Where a point of the hill goes when it draws itself together by q = 0 to 1."""
    p = np.asarray(p, float)
    return p * np.array((1 - (1 - DRAWN_WIDE) * q, 1 - (1 - DRAWN_LONG) * q, 1)) + np.array((0, 0, DRAWN_UP * q * min(1, p[2] / 12)))


@functools.lru_cache(None)
def _way_in(k):
    """The line a feeler is pulled back along: from its pad down to its foot and on, coiled up inside the hill. Points every half stud, and where the foot is."""
    joints, _ = feeler(k)
    foot, r = joints[0], 7.5
    a0 = math.atan2(foot[1], foot[0]) if np.hypot(*foot[:2]) > 1 else 0
    coil = [np.array((r * math.cos(a0 + a), r * math.sin(a0 + a), max(3.0, foot[2] - 8 - .5 * a))) for a in np.linspace(.9, 7.5, 24)]
    line = smooth_path([*joints[::-1], foot - np.array((0, 0, 4.0)), *coil], 20)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    even = np.arange(0, run[-1], .5)
    return np.stack([np.interp(even, run, line[:, c]) for c in range(3)], 1), float(run[(len(joints) - 1) * 20])


def shelling(t) -> dict:
    """{bone: (3x3 turn, point)} in building axes at t = 0 (open) to 1 (shut): where each bone lies then."""
    q = {name: float(smooth_step(a, b, t)) for name, (a, b) in SHELL_TIMES.items()}
    rest = {name: np.asarray(p, float) for name, (p, _) in skeleton().items()}
    out = {"Root": (np.eye(3), rest["Root"]), "Hill": (np.eye(3), rest["Hill"] + np.array((0, 0, DRAWN_UP * q["draw_in"])))}
    for name, p in rest.items():
        if name.startswith(("Rim", "Body", "Foot")):
            out[name] = np.eye(3), _drawn_in(p, q["draw_in"]) - np.array((0, 0, FEET_SINK * q["feelers"] * name.startswith("Foot")))
    for k, cluster in enumerate(clusters()):
        way = _drawn_in(cluster.centre, q["draw_in"]) - cluster.centre + cluster.axes[2] * AROUND_OUT[k] * q["draw_in"]  # the skin gathers under its edge, not over it
        for name in (f"Around{k + 1}", *cluster.joints("")):
            out[name] = np.eye(3), rest[name] + way
    for k in range(len(FEELERS)):
        joints, _ = feeler(k)
        line, foot_at = _way_in(k)
        move = out[f"Foot{k + 1}"][1] - rest[f"Foot{k + 1}"]
        pulled = q["feelers"] * (foot_at + 1.0)
        at = lambda s: np.array([np.interp(s * 2, np.arange(len(line)), line[:, c]) for c in range(3)]) + move * np.clip(s / foot_at, 0, 1)  # noqa: E731
        run = [0.0]
        for a, b in zip(joints[::-1][:-1], joints[::-1][1:]):
            run.append(run[-1] + float(np.linalg.norm(a - b)))
        run = [s * foot_at / run[-1] for s in run][::-1]  # from the foot up: how far each joint is from the pad
        now = [at(s + pulled) for s in run]
        for i in range(FEELER_BONES):
            out[f"Feeler{k + 1}{LETTERS[i]}"] = _turn_between(joints[i + 1] - joints[i], now[i + 1] - now[i]), now[i]
        lid, slope, roll, turn = _lid(k)
        share = float(smooth_step(.55, 1, q["feelers"]))
        about = _turn((0, 0, 1), turn * share)
        out[f"Pad{k + 1}"] = _turn((0, 1, 0), roll * share) @ about @ _turn((1, 0, 0), slope * share), now[-1] * (1 - share) + lid * share  # it ends as one of six lids
        for name, way in FLAP_WAYS.items():
            flat, at_ = out[f"Pad{k + 1}"]
            out[f"Pad{k + 1}Rim{name}"] = flat, at_ + flat @ (FLAP_AT * np.array(way))
    for s, side in ((1, "Left"), (-1, "Right")):
        middle = np.array((s * APART * (1 - q["together"]), 0, 0))
        out[f"Shell{side}"] = np.eye(3), middle
        for j in range(RINGS):
            for k in range(PLATES):
                name = plate_name(s, j, k)
                late = float(smooth_step(0, 1, np.clip(q["slide"] * 1.25 - .25 * abs(j - 2.5) / 2.5, 0, 1)))  # the middle rings lead
                up = math.radians((shut(k) - folded(k, j, s)) * late)
                out[name] = _turn((0, -s, 0), up), middle + np.array((0, rest[name][1], 0))
    lines = RIDGE_LINE, _ridge_on_lids(), _ridge_when_shut()
    for k in range(RIDGE_BONES):
        at = [int(round((k + .5) / RIDGE_BONES * (len(line) - 1))) for line in lines]
        ways = [line[min(i + 9, len(line) - 1)] - line[max(i - 9, 0)] for line, i in zip(lines, at)]
        ways = [w / np.linalg.norm(w) for w in ways]
        down, up = q["ridge"], q["ridge_up"]
        place, way = ((x[0] * (1 - down) + x[1] * down) * (1 - up) + x[2] * up for x in ([line[i] for line, i in zip(lines, at)], ways))
        out[f"Ridge{k + 1}"] = _turn_between(ways[0], way), place
    return out


@functools.lru_cache(None)
def _ridge_on_lids():
    """Over the lids, between their pairs, and down the drawn-in body to the floor."""
    line = smooth_path([np.array((0, y, z)) for y, z in ((-21.2, -.2), (-20.8, 4), (-19.2, 9.0), (-15.6, 14.0), (-10, 18.4), (-4, 20.8), (0, 21.3), (4, 20.8), (10, 18.4), (15.6, 14.0), (19.2, 9.0), (20.8, 4), (21.2, -.2))], 12)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    even = np.linspace(0, run[-1], 500)
    return np.stack([np.interp(even, run, line[:, c]) for c in range(3)], 1)


@functools.lru_cache(None)
def _ridge_when_shut():
    """In the seam on top of the closed shell: it lies on the rings' high edges, evened out."""
    y = np.linspace(-DOME_LONG, DOME_LONG, 600)
    u = np.linspace(0, 1, 200)
    high = np.max([np.interp(y, *_ring_line(j, u)[:2], left=0, right=0) for j in range(RINGS)], 0)
    wide = np.hanning(241) / np.hanning(241).sum()  # wider than a ring, so the steps leave no dip
    even = np.convolve(np.pad(high, 120, "edge"), wide, "valid") - RIDGE_SUNK
    keep = slice(40, -40, 8)
    ends = np.array((0, -DOME_LONG - 1.1, -.2)), np.array((0, -DOME_LONG - .9, 3.2)), np.array((0, DOME_LONG + .9, 3.2)), np.array((0, DOME_LONG + 1.1, -.2))
    line = smooth_path([*ends[:2], *np.stack([0 * y, y, np.minimum(even, high + .3)], 1)[keep], *ends[2:]], 8)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    even = np.linspace(0, run[-1], 500)
    return np.stack([np.interp(even, run, line[:, c]) for c in range(3)], 1)


def posed(points, weights: dict, pose: dict) -> np.ndarray:
    """The points of a part after its bones have moved: for checks and pictures."""
    rest, v = skeleton(), np.asarray(points, float)
    out = np.zeros_like(v)
    for name, w in weights.items():
        turn, at = pose[name]
        out += np.broadcast_to(w, len(v))[:, None] * ((v - rest[name][0]) @ turn.T + at)
    return out


# ---- the parts
def _nearest(limb, count=300):
    line = np.array([limb.axis(k / count)[0] for k in range(count + 1)])
    return lambda v: np.array([np.argmin(((line - q) ** 2).sum(1)) for q in np.atleast_2d(v)]) / count


def parts() -> list[dict]:
    """[{name, mesh, low, high, share, weights: {bone: array}}]"""
    jobs = []

    def add(name, mesh, draw, weigh, share=None, straight=None):
        jobs.append((name, mesh, draw, weigh, share, straight))

    for s, side in ((1, "Left"), (-1, "Right")):
        add(f"Hill{side}", f"Hill{side}", functools.partial(draw_hill, side=s), weigh_skin)
        for j in range(RINGS):
            for k in range(PLATES):
                name = plate_name(s, j, k)
                add(name, "ShellLeft" if s > 0 else "ShellRight", functools.partial(draw_plate, side=s, j=j, k=k), lambda v, name=name: name, None if k == 0 else plate_name(s, j, 0))
    stops = [k / RIDGE_BONES for k in range(RIDGE_BONES)]
    add("Ridge", "Limbs", RIDGE_SKIN.draw, lambda v: RIDGE_SKIN.weigh(lambda share, *_: chain(share, stops, [f"Ridge{k + 1}" for k in range(RIDGE_BONES)], .03)))
    for k in range(len(FEELERS)):
        joints, limb = feeler(k)

        def point_of(shape):
            def point(s, t):
                v = shape.point(s, t)[0]
                middle, step = shape.axis(s)[0], (s * shape.length * .8) % 1
                skin = 1 - float(smooth_step(.05, .15, s))
                return middle + (v - middle) * (.98 + .035 * step * (1 - skin)), mix(BONE, .30 + .52 * step ** .7 + .17 * clouds(v, 1.0, 7)) * (1 - skin) + mix(FLESH, .55 + .1 * clouds(v, 1.0, 5)) * skin, .55
            return point

        def draw(m, fine, shape=limb):
            tube(m, point_of(shape), shape.radius, shape.axis, 0, 1, 620, 60 if fine else 10, limb.length, 7.4, False, False, stops=None if fine else FEELER_LINES)
        near = _nearest(limb)
        names = [f"Feeler{k + 1}{q}" for q in LETTERS]
        add(f"Feeler{k + 1}", "Limbs", draw, lambda v, near=near, joints=joints, names=names: chain(near(v), [i / FEELER_BONES for i in range(FEELER_BONES)], names, 1 / FEELER_BONES), None if k == 0 else "Feeler1", functools.partial(draw, shape=limb.straight()))
        add(f"Pad{k + 1}", "Limbs", functools.partial(draw_pad, k=k), functools.partial(weigh_pad, k=k), None if k == 0 else "Pad1")
    for cluster in clusters():
        jobs.extend(cluster.jobs("", "Eyes"))
    return draw_all(jobs)


# ---- Blender: bake and export
def _as_cframe(turn, at) -> list:
    """The twelve numbers of a Roblox CFrame, measured from ROOT."""
    m = np.array(((-1, 0, 0), (0, 0, 1), (0, 1, 0)), float)
    r = m @ turn @ m.T
    return [round(float(q), 4) for q in (*(m @ (at - ROOT)), *r.ravel())]


def build(folder: Path) -> dict:
    steps = [shelling(k / 10) for k in range(11)]
    more = {"rootAboveGround": float(ROOT[2]), "eyes": {n: v for c in clusters() for n, v in c.told().items()}, "ceilingAboveGround": CEILING,
            "aboutShelling": "eleven even steps from open to shut: each bone's CFrame measured from the root, not from its parent. Between two steps turn the plates about their own joint, never in a straight line.",
            "shelling": {name: [_as_cframe(*step[name]) for step in steps] for name in steps[0] if name != "Root"},
            "flaps": {f"Pad{k + 1}Rim{n}": {"hinge": [round(float(c), 4) for c in np.array(((-1, 0, 0), (0, 0, 1), (0, 1, 0))) @ np.cross(w, (0, 0, 1))], "degrees": FLAP_OPEN} for k in range(len(FEELERS)) for n, w in FLAP_WAYS.items()},
            "aboutFlaps": "the edge of each pad: turned about hinge (right-handed, in the pad's own axes) by 0 it is as built, by `degrees` it lies flat against the rock. All steps of the shelling have it at 0.",
            "glowAt": [np.round(np.array((-1, 1, 1)) * (feeler(k)[1].axis(GLOW_AT)[0] - ROOT)[[0, 2, 1]], 3).tolist() for k in range(len(FEELERS))],
            "aboutGlow": "the skin of the feelers glows by itself: ElderRest_Limbs_Emissive.png is the EmissiveMaskContent of the Limbs' SurfaceAppearance; let EmissiveStrength breathe slowly, and to 0 before the shell closes. glowAt = where each feeler is brightest, for a small light without shadows"}
    made = build_skinned(folder, NAME, parts(), skeleton(), ROOT, MAP_SIZE, lambda n: pick(CAGE, CAGE_REST, n), lambda n: pick(SHARP, SHARP_REST, n), more, None, LIGHTER, ("HillLeft", "HillRight"))
    glow_mask(folder)
    eye_light(folder, f"{NAME}_Eyes", [s for c in clusters() for k in range(len(c.eyes)) for s in c.sheets(k)], ROOT, MAP_SIZE["Eyes"])
    return made


def glow_mask(folder: Path):
    """The glow of the feelers on the sheet of the Limbs: brightest in the middle, gone at both ends without an edge, a little darker in the creases, as if the light lay under the skin."""
    import bpy

    size = MAP_SIZE["Limbs"]
    ob = bpy.data.objects[f"{NAME}_Limbs"]
    names = {g.index: g.name for g in ob.vertex_groups}
    points = np.array([v.co for v in ob.data.vertices]) + ROOT
    of = [max(v.groups, key=lambda g: g.weight).group for v in ob.data.vertices]
    share = np.full(len(points), np.nan)
    for k in range(len(FEELERS)):
        own = [i for i, g in enumerate(of) if names[g].startswith(f"Feeler{k + 1}")]
        share[own] = _nearest(feeler(k)[1], 900)(points[own])
    uv = ob.data.uv_layers[0].data
    glow = np.zeros((size, size))
    ob.data.calc_loop_triangles()
    for tri in ob.data.loop_triangles:
        q = share[list(tri.vertices)]
        if np.isnan(q).any() or abs(q - GLOW_AT).min() > 2 * GLOW_LONG:
            continue
        a, b, c = (np.array(uv[i].uv) * size - .5 for i in tri.loops)
        lo, hi = np.floor(np.min((a, b, c), 0)).astype(int) - 2, np.ceil(np.max((a, b, c), 0)).astype(int) + 3
        x, y = np.meshgrid(np.arange(max(lo[0], 0), min(hi[0], size)), np.arange(max(lo[1], 0), min(hi[1], size)))
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9 or not x.size:
            continue
        wb = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / area
        wc = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / area
        reach = 2.0 / math.sqrt(abs(area))  # two pixels over the edge, so no seam shows
        inside = (wb > -reach) & (wc > -reach) & (wb + wc < 1 + reach)
        along = (q[0] + wb * (q[1] - q[0]) + wc * (q[2] - q[0]) - GLOW_AT) / GLOW_LONG
        light = np.where(np.abs(along) < 1, np.cos(np.clip(along, -1, 1) * np.pi / 2) ** 2, 0)
        cell = glow[y, x]
        glow[y, x] = np.where(inside, np.maximum(cell, light), cell)
    colour = bpy.data.images.load(str(folder / f"{NAME}_Limbs_Color.png"))
    skin = np.array(colour.pixels[:]).reshape(size, size, -1)[..., :3].mean(-1)
    lit = skin[glow > .3]
    glow *= np.clip((skin - np.percentile(lit, 2)) / (np.percentile(lit, 90) - np.percentile(lit, 2)), 0, 1) * .55 + .45
    image = bpy.data.images.new("glow", size, size)
    image.colorspace_settings.name = "Non-Color"
    image.pixels = np.dstack([glow, glow, glow, np.ones_like(glow)]).ravel().tolist()
    image.filepath_raw, image.file_format = str(folder / f"{NAME}_Limbs_Emissive.png"), "PNG"
    image.save()


if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
