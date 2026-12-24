"""Builds the walking form of the Elder Mind: a long armoured body that rears up on two heavy forelegs, its shell split like a ship's bow.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: bpy (Blender as a module), numpy, creature_kit.py, tiled_body.py, stooper.py (the colours of its feeding folds).
Public API: parts(), skeleton(), command line.
Usage: python elder_walker.py <out-dir>   writes ElderWalker_<Mesh>.fbx (Body, Front, Limbs, Glow), ElderWalker.json and the texture sheets
Rest pose: standing on all its legs, the lances half drawn back.
Building axes: X left, Y back, Z up, the floor at Z = 0. The JSON uses Roblox axes, measured from ROOT: building (x, y, z) is (-x, z, y) there.
Left and Right are the creature's own. Everything that moves is a bone. Hood and forelegs are plated skins (see tiled_body.py); the ridge
rides on the plates in the middle of the back, which never open.
"""
from __future__ import annotations

import functools
import math
import sys
from pathlib import Path
from types import SimpleNamespace

import numpy as np

import stooper
from creature_kit import FLESH, ROUGH, Course, Limb, Mesh, build_skinned, chain, clouds, crooked, draw_all, mix, pick, rgb, ringed, simplify, smooth_step, tube
from far_eye import Cluster, glow_mask
from tiled_body import TiledBody

NAME = "ElderWalker"
MAP_SIZE = {"Body": 1024, "Front": 1024, "Limbs": 1024}
LIGHTER = {"Mid": .4, "Far": .12}  # shares of the triangles for further away
ROOT = np.array((0, 0, 14.0))
CAGE = {"Skin": .4, "Ridge": .25, "Mantle": .45, "Bow": .3, "Foreleg": .3, "Crook": .18, "Lance": .15, "Claw": .12, "Mane": .12, "Eye": .07, "Around": .28}
CAGE_REST = .2
SHARP = {"Skin": 180, "Ridge": 180, "Foreleg": 180, "Bow": 180, "Crook": 88, "Mane": 88}
SHARP_REST = 80

# ---- the body: from the tail end over the trunk, up through the chest and forward into the hood
SPINE = ((3, 37, 2.2), (6, 31, 4.4), (6.5, 24, 8.0), (3, 17, 11.0), (-2.5, 10.5, 12.0), (-4.8, 3.5, 13.8), (-3.4, -2, 17.4), (-1.0, -5, 21.3), (.1, -9, 24.2), (.3, -13.5, 24.9), (.28, -17.8, 23.9), (.25, -21.4, 22.2))
_at = tuple(k / (len(SPINE) - 1) for k in range(len(SPINE)))
WIDTH = (_at, (.4, 1.8, 3.0, 3.9, 4.2, 4.2, 3.9, 3.5, 3.1, 2.9, 2.4, 1.0))
DEPTH = (_at, (.3, 1.3, 2.5, 3.3, 3.5, 3.4, 3.1, 2.7, 2.3, 2.0, 1.6, .7))
ROWS = 19
STIFF_ROWS = 3
MIDDLE = .19  # half the width of the plates in the middle, which carry the ridge
SEGMENTS = (("TailEnd", 0), ("Tail3", .09), ("Tail2", .18), ("Tail1", .28), ("Trunk", .38), ("Waist", .47), ("Chest", .56), ("Neck", .67), ("Hood", .79))
ANCHOR = 4
BENDS = {"TailEnd": (-9, 9), "Tail3": (-8, 8), "Tail2": (-8, 8), "Tail1": (-6, 6), "Waist": (-5, 5), "Chest": (-5, 5), "Neck": (-6, 6), "Hood": (-7, 7)}

SHELL_DARK, SHELL_PALE = ("#22282d", "#70797f"), ("#4d5558", "#a7aca9")  # hood to tail
PEARL = ("#8b9296", "#dcdad2")
RIDGE = ("#8f8d85", "#efe9dc")
BONE = ("#8f8d87", "#e4dfd3")
ARM = ("#7c7a75", "#d9d1c4")
CLAW = ("#1c2125", "#7d868a")


def _tone(t):
    """t = 0 (hood) to 1 (tail). Returns (points, shade) -> colour."""
    lo, hi = (rgb(d) * (1 - t) + rgb(p) * t for d, p in zip(SHELL_DARK, SHELL_PALE))
    return lambda points, shade: lo + (hi - lo) * np.clip(shade + .1 * clouds(points, .7, 3), 0, 1)[:, None]


def flesh(u, an):
    return SKIN.soft_belly(u, an, (.03, .14, .97, .90))


def plate_columns(i):
    if i < STIFF_ROWS:
        return [(-1, 1)]
    return [(-1, -.56), (-.56, -MIDDLE), (-MIDDLE, MIDDLE), (MIDDLE, .56), (.56, 1)] if i % 2 else [(-1, -MIDDLE), (-MIDDLE, MIDDLE), (MIDDLE, 1)]


SPINE_PATH = Course(SPINE, 60)
SKIN = TiledBody(SPINE_PATH.p, lambda u: np.interp(u, *WIDTH), lambda u: np.interp(u, *DEPTH), flesh, ROWS, plate_columns, spread=.25, round_tip=True,
                 brim=lambda u, x: 1.05 + 0 * x, swell=lambda u: .98 + 0 * u, flare=lambda u: .4 * smooth_step(.25, .5, u), bulk=2.2, wear=2.4, calm=.35,
                 pillow=.06, ragged=.07, ridge=.03, seed=83, seam=(-.05, 0, .05), shell=lambda row, p, g: _tone(.9 * (1 - row / (ROWS - 1)) ** 1.3)(p, g), pearl=PEARL, flesh=FLESH)


def plate_name(i, a, b):
    return f"Plate{i + 1}" + ("" if b - a > 1.9 else "ABCDE"[[c[0] for c in plate_columns(i)].index(a)])


def _segment(u):
    return [name for name, start in SEGMENTS if u >= start][-1]


def plate_parent(i, a, b):
    """The segment its free edge lies on, not the one its root is in."""
    return _segment(SKIN.share(SKIN.base(SKIN.edges[i], (a + b) / 2)))


def is_stiff(i, a, b):
    return i < STIFF_ROWS or (a, b) == (-MIDDLE, MIDDLE)


def skin_weights(share, lift, plate, base) -> dict:
    return SKIN.weights(share, lift, plate, base, list(SEGMENTS), .05, plate_name, plate_parent, is_stiff, {}, 1.0)


def swell_spots():
    return {}


# ---- the long pale ridge: a narrow strip of plates down the middle of the back
RIDGE_FROM, RIDGE_TO, RIDGE_ROWS = .10, .955, 21
_line = np.linspace(RIDGE_FROM, RIDGE_TO, 400)
RIDGE_LINE = SKIN.base(_line, 0.0) - SKIN.frame(_line)[1] * .25


def _ridge_wide(u):
    return .42 + .55 * np.sin(np.pi * np.clip(.06 + .86 * u, 0, 1)) ** .7


def _keel_skin(u, an):
    """Its underside lies inside the back."""
    p, n, _, si = RIDGE_SKIN.frame(u)
    return p + si * (_ridge_wide(u) * .9 * np.cos(an))[..., None] + n * (.35 * np.sin(an))[..., None], mix(FLESH, .3 + 0 * u)


RIDGE_SKIN = TiledBody(RIDGE_LINE, _ridge_wide, lambda u: 1.15 * _ridge_wide(u), _keel_skin, RIDGE_ROWS, lambda i: [(-1, 1)], spread=.05, round_tip=True, brim=lambda u, x: 1.0 + 0 * x, swell=lambda u: 1 + 0 * u,
                       bulk=1.7, wear=2.2, calm=.2, rise=lambda i: 1.5, ragged=.06, ridge=.03, seed=11, small=True, seam=(), shell=lambda row, p, g: mix(RIDGE, .25 + .75 * g + .1 * clouds(p, 1.1, 3)), pearl=PEARL, flesh=FLESH)


# ---- the feeding folds under the hood: six heavy rims, each hanging over the next, drawn shut at the bottom because nobody is under them
FOLDS_TOP, FOLDS_END = np.array((0, -15.9, 23.2)), np.array((.1, -18.6, 12.9))
FOLDS_REACH = ((0, .12, .35, .58, .78, .92, .985, 1), (2.0, 2.3, 2.75, 2.95, 2.55, 1.75, .85, .12))  # studs from the middle
RIMS, RIM_OUT, RIM_DOWN = 5.4, 1.05, .75
FOLDS_GRID, FOLDS_TRIANGLES = (140, 150), 3400
KNEAD_ROWS, KNEAD_COLUMNS = (.25, .52, .80), 6


def folds(u, turn):
    """u = 0 (under the plates of the hood) to 1 (the slit), turn = 0 to 1 round it, 0 in front. Arrays in, points and shade out."""
    u, turn = np.broadcast_arrays(np.asarray(u, float), np.asarray(turn, float))
    th = 2 * np.pi * turn
    phase = u * RIMS + .42 * np.sin(th + .7 + 1.1 * u) + .26 * np.sin(2 * th + 2.1 + 3 * u) + .10 * np.sin(5 * th + 4 * u)
    f = 0  # each rim swells slowly, rolls over and draws back under itself; averaged a little, so its lip is thick and round
    for shift in np.linspace(-.05, .05, 7):
        q = np.mod(phase + shift, 1.0)
        f = f + np.where(q < .70, .5 - .5 * np.cos(np.pi * (q / .70) ** 1.15), .5 + .5 * np.cos(np.pi * (q - .70) / .30)) / 7
    lip = f ** 3
    ruffle = np.sin(4 * th + 9 * u + 1.6 * np.sin(2 * th + 4 * u)) + .55 * np.sin(9 * th - 14 * u)
    size = smooth_step(0, .08, u) * smooth_step(1.0, .86, u) * (1 + .38 * np.sin(th + 11 * u) * np.sin(2 * th + 7 * u))
    out = np.interp(u, *FOLDS_REACH) + size * (RIM_OUT * (f - .45) + .27 * ruffle * lip)
    way = FOLDS_END - FOLDS_TOP
    x = 1.10 * out * np.sin(th) * (1 + .9 * smooth_step(.93, 1, u))  # it shuts to a slit from side to side
    y = -.92 * out * np.cos(th)
    p = FOLDS_TOP + way * u[..., None] + np.stack([x, y, -size * lip * (RIM_DOWN + .30 * ruffle)], -1)
    return p, .14 + .80 * f * (.8 + .2 * np.sin(2 * th + 5 * u)) + .05 * np.sin(9 * th + 9 * u)


EYES = dict(begin=(-.95, -60, 19.6), towards=(-.95, -18, 19.6), out=(0, -1, .15), size=.85, sizes=(1, .85, .72, .60, .50, .42, .36, .30), seed=6, shape=(1, 1), shut=(6,), skin=stooper.FOLD)  # clear of the lances, which come out beside and above it


@functools.lru_cache(None)
def eyes() -> Cluster:
    """Behind the split of the shell, in the upper folds."""
    m, (nu, nv) = Mesh(), (300, 330)
    v, _ = folds(np.linspace(0, 1, nu)[:, None], np.arange(nv)[None] / nv)
    m.grid(nu, nv, lambda i, j: (v[i, j], (0, 0, 0), 0), (0, 0, 17, 17), closed=True, flip=True)
    return Cluster.on(m, weigh=weigh_folds, home="Head", **EYES)


def draw_folds(m, fine):
    nu, nv = (420, 460) if fine else FOLDS_GRID
    v, g = folds(np.linspace(0, 1, nu)[:, None], np.arange(nv)[None] / nv)
    k = m.grid(nu, nv, lambda i, j: (v[i, j], mix(stooper.FOLD, g[i, j]), ROUGH["flesh"]), (0, 0, 17, 17), closed=True, flip=True)
    m.fan([k(nu - 1, j) for j in range(nv)][::-1], FOLDS_END, mix(stooper.FOLD, 0), ROUGH["flesh"], (60, 0, .2))
    if not fine:
        simplify(m, FOLDS_TRIANGLES)
    eyes().cut(m, fine)
    # a dark core behind them, up into the hood: nothing can be seen through between two rims
    th = 2 * np.pi * np.arange(20) / 20

    def core(i, j):
        u = -.16 + 1.02 * i / 11
        out = np.interp(max(u, 0), *FOLDS_REACH) - .62 + .5 * max(0, -u) / .16
        p = FOLDS_TOP + (FOLDS_END - FOLDS_TOP) * u + (1.10 * out * np.sin(th[j]), -.92 * out * np.cos(th[j]), 0)
        p = p - eyes().axes[2] * 2.0 * eyes().size * smooth_step(1.6, .6, eyes().past(p))  # the eyes reach in this deep
        return p, mix(stooper.FOLD, .10), ROUGH["flesh"]
    m.grid(12, 20, core, (100, 0, 8, 8), closed=True, flip=True)


def weigh_folds(v):
    nu, nv = FOLDS_GRID
    dense = folds(np.linspace(0, 1, nu)[:, None], np.arange(nv)[None] / nv)[0].reshape(-1, 3)
    near = np.array([np.argmin(((dense - q) ** 2).sum(1)) for q in v])
    u, turn = near // nv / (nu - 1), near % nv / nv
    levels = (0, *KNEAD_ROWS)
    w = {"Head": np.interp(u, levels, (1, 0, 0, 0))}
    for r in range(len(KNEAD_ROWS)):
        high = np.interp(u, levels, [float(k == r + 1) for k in range(len(levels))])
        for c in range(KNEAD_COLUMNS):
            gap = np.abs((turn * KNEAD_COLUMNS - c + KNEAD_COLUMNS / 2) % KNEAD_COLUMNS - KNEAD_COLUMNS / 2)
            w[f"Knead{r + 1}{'ABCDEF'[c]}"] = high * np.clip(1 - gap, 0, 1)
    return w


# ---- the split shell round the chest: two halves, each in four steps that lie over one another
BOW_STEPS, BOW_LONG, BOW_THICK = 5, 19.6, .95


def broken(t, seed):
    """An uneven broken edge, 0 to 1: slow waves with chips knocked out of them."""
    chips = np.abs(np.mod(t * 7.3 + .37 * seed + .3 * np.sin(5 * t + seed), 1.0) - .45) * 2
    return .5 + .28 * np.sin(6 * t + 2.1 * seed) + .22 * np.sin(17 * t + seed) - .55 * smooth_step(.45, .05, chips) * (np.sin(9 * t + 3 * seed) > -.2)


def bow(side, along, round_, inner):
    """A half at along (0 = the rim in front, 1 = at the body) and round_ (0 = the split above, 1 = the split below). Arrays in, points and shade out."""
    a, t = np.broadcast_arrays(np.asarray(along, float), np.asarray(round_, float))
    split = np.minimum(t, 1 - t) + .035 * np.sin(31 * a + 4 * t + side)
    edge = np.clip(np.sin(np.pi * np.clip(t, 0, 1)) * 7, 0, 1) ** .6 * (.10 + .90 * smooth_step(-.01, .30, split))  # as thick as a crab's shell; it runs out thinner towards the splits
    front = (1 - a) ** 3
    a = a + (.42 * np.maximum(0, 1 - t / .26) ** 1.4 + .24 * np.maximum(0, (t - .80) / .20) ** 1.4) * (.80 + .20 * np.sin(45 * t + side)) * front  # its two front corners are broken away
    a = a + .115 * (1 - np.clip(broken(t, 2 + side), 0, 1)) * (1 - a) ** 3  # the rim in front and both splits are broken off unevenly
    t = .055 * (1 - broken(a, 5 + side)) * (1 - t) ** 6 + t - .05 * (1 - broken(a, 8 + side)) * t ** 6
    wave = .035 * np.sin(4 * t + 1 + side) + .02 * np.sin(11 * t + 2 * side)
    q = a * BOW_STEPS + wave * np.sin(np.pi * np.clip(a, 0, 1)) * 2
    f = np.clip(q - np.floor(np.minimum(q, BOW_STEPS - 1e-6)), 0, 1)
    lip = f ** 1.6 * smooth_step(1.0, .93, f)  # each step rises towards its free edge at the back and falls onto the next
    ring = np.abs(np.sin(np.pi * (f * 3 + .25 * np.sin(4 * t + side)))) ** .6
    taper = np.clip(np.sin(np.pi * np.clip(t, 0, 1)), 0, 1) ** .35 * edge
    rib = (.5 - .5 * np.cos(2 * np.pi * f)) ** 1.4  # inside: one soft rib under every step, with finer ones between
    fine = .5 + .5 * np.sin(2 * np.pi * (q * 3 + .3 * np.sin(6 * t)))
    back = smooth_step(.1, .85, a)
    an = (.10 + .90 * back) * (1 - t) + 2.45 * t  # behind, it leaves room for the neck and the forelegs
    wide, tall = 7.1 - 1.6 * back, 6.3 - 1.0 * back
    y = -20.4 + 3.2 * (2 * t - .75) ** 2 * (1 - .8 * back) + BOW_LONG * a * (1 - .30 * a * np.abs(2 * t - 1) ** 2.2) + .5 * a * np.sin(7 * t + 2 * side)
    out_x, out_z = np.sin(an), np.cos(an)
    lift = (.80 * lip * (1 + .25 * np.sin(5 * t + 3 * np.floor(q))) + .07 * ring * (1 - lip)) * taper if not inner else -(BOW_THICK * (1 + .5 * smooth_step(.16, .03, a)) * (1 + .20 * np.sin(13 * t + 2 * side) + .10 * np.sin(29 * t)) + .55 * rib + .09 * fine) * edge
    points = np.stack([side * out_x * (wide + lift) - 4.3 * back, y, 14.4 + .8 * back + out_z * (tall + lift)], -1)
    return points, (.12 + .55 * rib + .16 * fine + .10 * np.sin(9 * t + 3 * a) if inner else .10 + .62 * ring * (.4 + .6 * f))


def draw_bow(m, fine, side):
    """One closed skin: outside from the rim to the back, round and back along the inside; it runs out to nothing at both splits."""
    na, nt = (300, 420) if fine else (0, 27)
    outer = np.linspace(0, 1, na) if fine else np.array(sorted({min(1, (k + q) / BOW_STEPS) for k in range(BOW_STEPS) for q in (.0, .5, .9, .985)} | {1.0}))
    inside = outer[::-1]  # the same places, so both sides meet exactly at the splits
    ts = np.linspace(0, 1, nt) if fine else (1 - np.cos(np.linspace(0, np.pi, nt))) / 2 * .5 + np.linspace(0, 1, nt) * .5
    top, g1 = bow(side, outer[None], ts[:, None], False)
    low, g2 = bow(side, inside[None], ts[:, None], True)
    lips = []
    for a, b in ((top[:, -1], low[:, 0]), (low[:, -1], top[:, 0])):  # round edges in front and at the back
        way = np.array((0, 1.0 if len(lips) == 0 else -1.0, 0)) * (np.linalg.norm(a - b, axis=1) / 2)[:, None]
        lips.append(np.stack([(a + b) / 2 + (a - b) / 2 * math.cos(w) + way * math.sin(w) for w in (np.linspace(0, np.pi, 11)[1:-1] if fine else (np.pi / 2,))], 1))
    points = np.concatenate([top, lips[0], low, lips[1]], 1)
    tone = _tone(.30)
    colours = np.concatenate([tone(top.reshape(-1, 3), g1.ravel()).reshape(top.shape), np.broadcast_to(mix(PEARL, .5), lips[0].shape),
                              mix(PEARL, g2) * (.55 + .45 * (1 - inside))[None, :, None], np.broadcast_to(mix(PEARL, .7), lips[1].shape)], 1)
    rough = np.full(points.shape[:2], ROUGH["shell"])
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=2).mean(1))])
    ring = np.concatenate([points, points[:, :1]], 1)
    around = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ring, axis=1), axis=2).mean(0))])
    m.surface(points, colours, rough, along, around, flip=side > 0)


def weigh_bow(v, side):
    name = "BowLeft" if side > 0 else "BowRight"
    rim = smooth_step(-10.5, -17.5, v[:, 1])
    return {name: 1 - rim, name + "Rim": rim}


# ---- the forelegs: plated outside, soft inside, each ending in a hooked claw
FORELEG = ((2.4, -1.0, 18.0), (6.0, -4.2, 23.4), (9.4, -8.0, 25.2), (11.6, -13.5, 21.4), (12.6, -18.5, 15.2), (12.2, -22.2, 9.6), (11.2, -25.2, 3.4))
FORE_RADIUS = ((0, .12, .3, .42, .55, .70, .80, .92, 1), (2.0, 2.7, 2.2, 1.75, 1.95, 1.35, 1.25, 1.05, .95))
FORE_ROWS = 12
FORE_FROM = .58  # share of the spine where they leave the chest
FORE_JOINTS = (("", 0), ("Elbow", .40), ("Wrist", .74))
FORE_BENDS = {"": (-8, 8), "Elbow": (-14, 14), "Wrist": (-12, 12)}


@functools.lru_cache(None)
def foreleg(side) -> TiledBody:
    p, _, _, si = (np.asarray(q) for q in SKIN.frame(np.array(FORE_FROM)))
    path = [p + si * side * np.sign(si[0]) * 1.5, *(np.array((side * x, y, z)) for x, y, z in FORELEG[1:])]  # rooted deep in the chest, which sways to one side
    limb = Limb(path, [1.6] * len(FORELEG), 1.0, "arm")
    line = limb.q[:, :3][::-1]  # from the claw up, so its plates point down
    first, last = line[0], line[-1]
    plane = np.cross(np.array((side * 9.4, -8.0, 25.2)) - last, first - last)
    plane = plane / np.linalg.norm(plane)
    radius = lambda u: np.interp(1 - np.asarray(u, float), *FORE_RADIUS)  # noqa: E731

    def skin(u, an):
        return body.soft_belly(u, an, (.05, .15, .95, .85), ARM)
    body = TiledBody(line, radius, radius, skin, FORE_ROWS, lambda i: [(-1, 1)], spread=.2, brim=lambda u, x: 1.02 + 0 * x, swell=lambda u: 1 + 0 * u, bulk=1.55, wear=2.2, calm=0, rise=lambda i: 1.3,
                     ragged=.06, ridge=.035, front_cap=False, right=tuple(plane), seed=31 + (side > 0), small=True, seam=(),
                     shell=lambda row, p, g: _tone(.15 + .25 * (row % 3) / 2)(p, g), pearl=PEARL, flesh=ARM)
    p, n, _, _ = body.frame(np.array(.35))
    if (n @ np.array((side * .6, -.5, 0))) > 0:  # the plates belong outside
        body.right = tuple(-plane)
    return body


def foreleg_weights(share, lift, plate, base, side) -> dict:
    name = "Foreleg" + ("Left" if side > 0 else "Right")
    joints = [(name + part, 1 - end) for part, end in zip([p for p, _ in FORE_JOINTS][::-1], [1, *(s for _, s in FORE_JOINTS[:0:-1])])]
    return foreleg(side).weights(share, lift, plate, base, joints, .055, lambda *q: "", lambda *q: "", FORE_ROWS, {}, 1.0)


# for test_plates.py: the plates of one foreleg on their own
FORELEG_PLATES = SimpleNamespace(SKIN=None, BENDS={f"ForelegLeft{k}": v for k, v in FORE_BENDS.items()}, STIFF_ROWS=FORE_ROWS, plate_name=lambda i, a, b: f"Scale{i + 1}", swell_spots=lambda: {},
                                 skeleton=lambda: skeleton(), skin_weights=lambda *q: foreleg_weights(*q, 1))


def claw_limb(at, way, up, long, r, bend=1.5) -> Limb:
    """A hooked claw, flat and sharp, that starts inside the limb it belongs to."""
    way = np.asarray(way, float) / np.linalg.norm(way)
    up = np.asarray(up, float) - way * np.dot(up, way)
    up /= np.linalg.norm(up)
    path = [at + way * long * math.sin(bend * q) / bend * 1.2 + up * long * (math.cos(bend * q) - 1) * .5 for q in (0, .2, .4, .6, .8, 1)]
    return Limb(path, [r * .62, r * 1.05, r * .97, r * .68, r * .36, r * .04], .55, "arm")


def draw_claw(m, fine, limb):
    def point(s, t):
        middle, r, d, a = limb._at(s)
        an = 2 * math.pi * t
        keel = 1 + .28 * max(0, math.cos(an)) ** 6  # a sharp back
        v = middle + a * r * math.cos(an) * keel + np.cross(d, a) * r * math.sin(an) * limb.flat
        ring = (s * 5) % 1
        return v, mix(CLAW, .15 + .5 * ring * (1 - s) + .35 * s + .08 * clouds(v, 1.5, 4)), .4
    tube(m, point, limb.radius, limb.axis, 0, 1, 110 if fine else 7, 40 if fine else 8, limb.length, 2.6, False, True)


# ---- the long thin legs
CROOKS = ((.52, 3.0, 12.0, 4.0, 20.5, 16.5, 1.0), (.37, 12.0, 12.5, 14.0, 18.0, 17.0, 15.0), (.24, 22.0, 12.5, 25.0, 14.5, 15.5, 30.0))  # share of the spine, y of the hip, knee x y z, foot x y
CROOK_RADIUS = .80


@functools.lru_cache(None)
def crook(k, s):
    u, _, x1, y1, z1, x2, y2 = CROOKS[k]
    p, _, _, si = (np.asarray(q) for q in SKIN.frame(np.array(u)))
    knee = np.array((s * x1, y1, z1 - 3))
    path = [p + np.array((s * 1.8, 0, 0)), (p + knee) / 2 + np.array((0, 0, 2.2)), knee, (s * (x2 - 1.8), (y1 + y2) / 2, 7.5), (s * (x2 + .6), y2, 3.2), (s * x2, y2 - .3, .15)]
    path = SKIN.from_under_the_edge([np.array(q, float) for q in path], .45, 1.3)
    limb = crooked(path, CROOK_RADIUS)
    s_ = np.linspace(0, 1, len(limb.q))
    limb.q[:, 3] *= (1 + .5 * (1 - smooth_step(0, .12, s_))) * (1 + .36 * (1 - smooth_step(.34, .62, s_)))  # a soft foot of skin, a heavy upper half, a thin foot
    return path, limb.knuckles(path[2:5], (.42, .42, .42))


# ---- the lances: four soft arms that strike from under the hood
LANCES = {"UpperLeft": ((.9, -15.0, 21.2), (6.0, -27, 20), (7.4, -38.0, 11.0), .74), "UpperRight": ((-.8, -15.0, 21.2), (-6.8, -24, 23), (-9.0, -33.0, 21.4), .64),
          "LowerLeft": ((1.0, -15.6, 20.2), (5.0, -24, 12.6), (3.4, -31.0, 5.0), .64), "LowerRight": ((-.8, -15.6, 20.2), (-5.4, -21.5, 11.0), (-4.4, -27.4, 7.4), .58)}
LANCE_BONES = 6


@functools.lru_cache(None)
def lance(name):
    b, m, e, r = LANCES[name]
    b, m, e = (np.array(q, float) for q in (b, m, e))
    limb = Limb([b, b * .5 + m * .5 + np.array((0, 0, .9)), m, m * .5 + e * .5 + np.array((0, 0, .7)), e], [r * 1.5, r * 1.3, r * 1.1, r * .95, r * .8], .72, "arm")
    d = limb.axis(1)[1]
    return limb, claw_limb(e - d * r * .7, d, (0, .2, 1), r * 5.4, r * .95)


# ---- the mane: feelers laid back along the ridge
MANE = 10


@functools.lru_cache(None)
def mane(k):
    u = .93 - .042 * k
    s = 1 if k % 2 else -1
    p, n, d, si = (np.asarray(q) for q in SKIN.frame(np.array(u)))
    long = np.linalg.norm(np.diff(SKIN.spine, axis=0), axis=1).sum()
    free = max(0, 1 - k / 5)  # those on the hood stand up, the rest lie along the back
    path = []
    for back, high, wide in ((-.6, -.9, .10), (1.6, 1.0 + .4 * free, .16), (5.2, 1.7 + 1.6 * free, .30), (8.6, 1.9 + 2.6 * free, .42)):  # each point stands over the back below it
        w = np.array(u - back / long)
        path.append(np.asarray(SKIN.base(w, np.array(s * wide))) - np.asarray(SKIN.frame(w)[1]) * high)
    limb = crooked(path, .50)
    limb.q[:, 3] *= 1 - .80 * np.linspace(0, 1, len(limb.q)) ** 1.7  # runs out to a point
    return path, limb.knuckles(path[1:3], (.35, .35))


# ---- light in the seams beside the ridge
def glow_mesh() -> tuple:
    """(Mesh, weights): two thin lines of light that lie in the grooves; the game draws them as light, so they need no texture."""
    m, us = Mesh(), np.linspace(.30, .955, 46)
    rows = []
    for s in (1, -1):
        for u in us:
            taper = float(np.sin(np.pi * np.clip((u - .30) / .655, .02, .98)) ** .5)
            a, b = (np.asarray(SKIN.base(np.array(u), np.array(s * (MIDDLE + w)))) for w in (-.022 * taper, .022 * taper))
            rows.append((a, b, u))
    for k, (a, b, u) in enumerate(rows):
        n = np.asarray(SKIN.frame(np.array(u))[1])
        for q in (a, b):
            m.v.append(tuple(q - n * .10)), m.c.append((.8, .9, .84)), m.r.append(.4)
    for half in range(2):
        for k in range(len(us) - 1):
            i = (half * len(us) + k) * 2
            m.f.append((i, i + 1, i + 3, i + 2)[::1 if half else -1])
            m.uv.append([(0, k), (1, k), (1, k + 1), (0, k + 1)])
    share = np.array([u for _, _, u in rows for _ in range(2)])
    return m, chain(share, [u for _, u in SEGMENTS], [n for n, _ in SEGMENTS], .05)


# ---- the skeleton
def _bone_line(limb, count):
    return [limb.axis(k / count)[0] for k in range(count)]


def skeleton() -> dict:
    """{bone: (point, parent)} in building axes."""
    bones = {"Root": (ROOT, None)}
    ends = [u for _, u in SEGMENTS] + [1]
    at = lambda u: np.asarray(SKIN.frame(np.array(u))[0])  # noqa: E731
    bones[SEGMENTS[ANCHOR][0]] = at((ends[ANCHOR] + ends[ANCHOR + 1]) / 2), "Root"
    for k in range(ANCHOR - 1, -1, -1):
        bones[SEGMENTS[k][0]] = at(ends[k + 1]), SEGMENTS[k + 1][0]
    for k in range(ANCHOR + 1, len(SEGMENTS)):
        bones[SEGMENTS[k][0]] = at(ends[k]), SEGMENTS[k - 1][0]
    for i, a, b in SKIN.plates:
        if not is_stiff(i, a, b):
            bones[plate_name(i, a, b)] = SKIN.root(i, (a + b) / 2), plate_parent(i, a, b)
    bones["Head"] = FOLDS_TOP, "Hood"
    for r, u in enumerate(KNEAD_ROWS):
        for c in range(KNEAD_COLUMNS):
            bones[f"Knead{r + 1}{'ABCDEF'[c]}"] = folds(u, c / KNEAD_COLUMNS)[0], "Head"
    for s, side in ((1, "Left"), (-1, "Right")):
        top, _ = bow(s, .98, .18, False)
        rim, _ = bow(s, .45, .3, False)
        bones[f"Bow{side}"], bones[f"Bow{side}Rim"] = (top, "Chest"), (rim, f"Bow{side}")
        leg = foreleg(s)
        for k, (part, share) in enumerate(FORE_JOINTS):
            bones[f"Foreleg{side}{part}"] = np.asarray(leg.frame(np.array(1 - share))[0]), f"Foreleg{side}{FORE_JOINTS[k - 1][0]}" if k else "Chest"
        bones[f"Foreleg{side}Claw"] = np.asarray(leg.frame(np.array(.03))[0]), f"Foreleg{side}Wrist"
        for k in range(len(CROOKS)):
            path, _ = crook(k, s)
            for part, joint, parent in (("", 0, _segment(CROOKS[k][0])), ("Knee", 2, f"Leg{k + 1}{side}"), ("Shin", 3, f"Leg{k + 1}{side}Knee"), ("Foot", 4, f"Leg{k + 1}{side}Shin")):
                bones[f"Leg{k + 1}{side}{part}"] = np.array(path[joint], float), parent
    for name in LANCES:
        limb, _ = lance(name)
        for k, p in enumerate(_bone_line(limb, LANCE_BONES)):
            bones[f"Lance{name}{k + 1}"] = p, f"Lance{name}{k}" if k else "Neck"
        bones[f"Lance{name}Claw"] = limb.axis(1)[0], f"Lance{name}{LANCE_BONES}"
    for k in range(MANE):
        path, _ = mane(k)
        bones[f"Mane{k + 1}"], bones[f"Mane{k + 1}Tip"] = (path[0], _segment(.93 - .042 * k)), (path[1], f"Mane{k + 1}")
    return bones | eyes().joints("Head")


def _nearest(limb, count=300):
    line = np.array([limb.axis(k / count)[0] for k in range(count + 1)])
    return lambda v: np.array([np.argmin(((line - q) ** 2).sum(1)) for q in np.atleast_2d(v)]) / count


# ---- the parts
def parts() -> list[dict]:
    """[{name, mesh, low, high, share, weights: {bone: array}}]"""
    jobs = []

    def add(name, mesh, draw, weigh, share=None, straight=None):
        jobs.append((name, mesh, draw, weigh, share, straight))

    def bony(name, limb, stops, bones, share, rows, segs, girth, soft):
        def point_of(shape):
            def point(s, t):
                v = shape.point(s, t)[0]
                middle, step = shape.axis(s)[0], (s * shape.length * .9) % 1
                skin = 1 - float(smooth_step(soft * .3, soft, s)) if soft else 0
                return middle + (v - middle) * (.98 + .035 * step), mix(BONE, .30 + .52 * step ** .7 + .17 * clouds(v, 1.0, 7)) * (1 - skin) + mix(FLESH, .5) * skin, .5
            return point

        def draw(m, fine, shape=limb):
            tube(m, point_of(shape), shape.radius, shape.axis, 0, 1, rows[0], segs[0] if fine else segs[1], limb.length, girth, False, True, stops=None if fine else limb.rows(rows[1]))
        near = _nearest(limb)
        add(name, "Limbs", draw, lambda v: chain(near(v), [0, *near(np.array(stops))], bones, .03), share, functools.partial(draw, shape=limb.straight()))

    add("Skin", "Body", SKIN.draw, lambda v: SKIN.weigh(skin_weights))
    back = lambda share: RIDGE_FROM + (RIDGE_TO - RIDGE_FROM) * share  # noqa: E731
    add("Ridge", "Limbs", RIDGE_SKIN.draw, lambda v: RIDGE_SKIN.weigh(lambda share, *_: chain(back(share), [u for _, u in SEGMENTS], [n for n, _ in SEGMENTS], .05)))

    add("Mantle", "Front", draw_folds, eyes().still(weigh_folds))
    jobs.extend(eyes().jobs("", "Front"))
    for s, side in ((1, "Left"), (-1, "Right")):
        add(f"Bow{side}", "Front", functools.partial(draw_bow, side=s), functools.partial(weigh_bow, side=s))
        leg = foreleg(s)
        add(f"Foreleg{side}", "Front", leg.draw, lambda v, leg=leg, s=s: leg.weigh(functools.partial(foreleg_weights, side=s)))
        p, n, d, _ = (np.asarray(q) for q in leg.frame(np.array(.05)))
        claw = claw_limb(p, -d, -n, 5.0, 1.0, 1.25)
        add(f"Claw{side}", "Front", functools.partial(draw_claw, limb=claw), lambda v, side=side: f"Foreleg{side}Claw", None if s > 0 else "ClawLeft")

    for k in range(len(CROOKS)):
        for s, side in ((1, "Left"), (-1, "Right")):
            path, limb = crook(k, s)
            name = f"Leg{k + 1}{side}"
            bony(f"Crook{k + 1}{side}", limb, [path[2], path[3], path[4]], [name, name + "Knee", name + "Shin", name + "Foot"], None if (k, s) == (0, 1) else "Crook1Left", (460, 12), (26, 7), 3.4, .1)
    for name in LANCES:
        limb, claw = lance(name)
        near = _nearest(limb)
        add(f"Lance{name}", "Limbs", functools.partial(lambda m, fine, limb: tube(m, ringed(limb, ARM, .8, 1.01), limb.radius, limb.axis, 0, 1, 420 if fine else 30, 40 if fine else 9, limb.length, 4.0, False, True), limb=limb),
            lambda v, near=near, name=name: chain(near(v), [k / LANCE_BONES for k in range(LANCE_BONES)], [f"Lance{name}{k + 1}" for k in range(LANCE_BONES)], .05))
        add(f"Claw{name}", "Limbs", functools.partial(draw_claw, limb=claw), lambda v, name=name: f"Lance{name}Claw", None if name == "UpperLeft" else "ClawUpperLeft")
    for k in range(MANE):
        path, limb = mane(k)
        bony(f"Mane{k + 1}", limb, [path[1]], [f"Mane{k + 1}", f"Mane{k + 1}Tip"], None if k == 0 else "Mane1", (260, 5), (20, 5), 1.8, 0)
    return draw_all(jobs)


# ---- Blender: bake and export
def build(folder: Path) -> dict:
    more = {"rootAboveGround": float(ROOT[2]), "eyes": eyes().told(), "limits": {k: list(v) for k, v in {**BENDS, **{f"Foreleg*{k}": v for k, v in FORE_BENDS.items()}}.items()},
            "aboutLimits": "degrees about the X axis that were tested without one plate cutting through another; plates open 0 to 14",
            "aboutGlow": "the mesh Glow is light in the seams (Neon); it pulses twice, slowly"}
    made = build_skinned(folder, NAME, parts(), skeleton(), ROOT, MAP_SIZE, lambda n: pick(CAGE, CAGE_REST, n), lambda n: pick(SHARP, SHARP_REST, n), more, None, LIGHTER, (), {"Glow": glow_mesh()})
    glow_mask(folder, f"{NAME}_Front", [s for k in range(len(eyes().eyes)) for s in eyes().sheets(k)], ROOT, MAP_SIZE["Front"])
    return made


FORELEG_PLATES.SKIN = foreleg(1)

if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
