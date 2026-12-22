"""Builds the Stooper: two light skinned meshes (Body, Front) that hang on one skeleton, each with its own 1024 texture set.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: bpy (Blender as a module), numpy, creature_kit.py. Public API: parts(), skeleton(), command line.
Usage: python stooper.py <out-dir>   writes Stooper_Body.fbx, Stooper_Front.fbx, Stooper.json and the Stooper_<Mesh>_<Map>.png files
Rest pose: bent over three sleepers, its head closed over the middle one, a flat feeler on the brow of each of the others.
Building axes: X left, Y back, Z up, the floor at Z = 0. The JSON uses Roblox axes, measured from the middle sleeper's
HumanoidRootPart (forward = -Z): building (x, y, z) is (-x, z, y) there. Left and Right are the creature's own.
Everything that moves is a bone. Bones that both meshes need (Hump, Chest) are in both skeletons under the same name.
"""
from __future__ import annotations

import json
import math
import multiprocessing
import sys
from pathlib import Path

import numpy as np

from creature_kit import GAP, STUDIO_SCALE, Limb, Mesh, X, bake, clouds, crooked, fan_plate, make_object, mix, rgb, slab, smooth_path, tube

NAME = "Stooper"
MAP_SIZE = 1024
ROOT = np.array((.2, -6.6, 3.0))  # the middle sleeper's HumanoidRootPart
CAGE = {"Leg": .17, "Palp": .05, "Arm": .14, "Keel": .10, "Pad": .14, "Plate": .24}  # studs the bake rays start outside a piece
CAGE_REST = .30
SHARP = {"Plate": 52, "Keel": 50, "Leg": 75, "Palp": 100}  # degrees from where an edge stays crisp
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
SEGMENT_PARENT = {"Hump": "Root", "Chest": "Hump", "Trunk": "Hump", "Tail1": "Trunk", "Tail2": "Tail1", "Tail3": "Tail2", "TailEnd": "Tail3"}
RIBS = [.30 + .042 * i for i in range(9)]  # rolls of skin across the drawn-in belly

NECK = ((0, -1.6, 13.0), (0, -2.6, 12.0), (.05, -3.5, 10.9), (.05, -3.75, 9.8), (.1, -3.3, 8.9), (.12, -3.0, 8.35), (.12, -3.5, 8.0))
NECK_RADIUS = (1.0, .86, .62, .55, .56, .66, .7)
NECK_RINGS, NECK_BONES = 17, 6
HEAD_MIDDLE, HEAD_TILT, HEAD_SIZE = np.array((.12, -5.75, 7.25)), math.radians(24), np.array((.90, 3.45, .78))
KEEL = ((.93, .42), (.55, .02), (.14, -.42), (-.30, -.80), (-.66, -.985))  # pairs of narrow plates down the head, from the neck to the nose
FOLDS = 4.3  # heavy folds between the head and the sleeper's neck
KNEAD_ROWS, KNEAD_COLUMNS = (.30, .57, .84), 6  # the bones that knead them
HEM = 4.02
MANTLE_GRID, MANTLE_TRIANGLES = (130, 150), 2000  # drawn dense, then thinned out where it is flat, so every fold keeps a clean edge
MANTLE_SHEET = (0, 0, 5.4, 9.5)
LEGS = ((3.8, 13.0, 4.0, 1.0, 5.4, -2.6, .36), (5.8, 12.0, 5.2, 4.4, 7.2, 3.6, .38), (7.8, 9.2, 4.4, 9.0, 6.4, 11.6, .34))
SLEEPERS = {"Right": (-3.9, -3.6, 60, 24), "Left": (4.0, -3.2, -62, 28)}  # where the outer two stand: x, y, turn, bow of the head
ARMS = {"Right": ((-1.6, 1.4, 13.2), (-3.9, -.6, 12.6), (-5.0, -3.0, 9.8), (-4.4, -3.9, 7.6)), "Left": ((1.6, 1.6, 13.2), (4.3, -.2, 12.4), (5.4, -2.6, 9.4), (4.5, -3.5, 7.6))}
ARM_RADIUS, ARM_BONES = .36, 7
SWELLS_NECK = (.90, .72, .54, .36, .18)  # along the neck, from the head on; what is swallowed travels through these
SWELLS_BODY = (.93, .84, .73)  # and on along the spine into the hump

SHELL_DARK, SHELL_PALE = ("#1f2327", "#6a7076"), ("#85837d", "#dcd6c8")  # head to tail
PEARL = ("#8b9296", "#e2dfd6")
FLESH = ("#777876", "#ddd4c5")
FOLD = ("#4b4c4d", "#dccfbd")
ARM = ("#6d7174", "#cfc8bc")
PAD = ("#8f8c86", "#cdc6ba")
BONE = ("#8f8d87", "#e4dfd3")
ROUGH = {"shell": .45, "pearl": .4, "flesh": .8, "leg": .5, "arm": .76}


def _smooth(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def _shell(pale):
    pair = [tuple(rgb(d) * (1 - pale) + rgb(p) * pale) for d, p in zip(SHELL_DARK, SHELL_PALE)]
    lo, hi = np.array(pair[0]), np.array(pair[1])
    return lambda v, g: (lo + (hi - lo) * min(1, max(0, g + .1 * clouds(v, .9, 3))), ROUGH["shell"])


def _pearl(v, g):
    return mix(PEARL, .25 + .6 * g), ROUGH["pearl"]


class Course:
    """A smooth line with a frame that keeps one direction sideways."""

    def __init__(self, points, per=40):
        self.p = smooth_path(points, per)
        t = np.gradient(self.p, axis=0)
        self.t = t / np.linalg.norm(t, axis=1)[:, None]

    def frame(self, u):
        """Point, towards the belly, along, sideways."""
        i = min(max(u, 0), 1) * (len(self.p) - 1)
        k = min(int(i), len(self.p) - 2)
        d = self.t[k] + (self.t[k + 1] - self.t[k]) * (i - k)
        d = d / np.linalg.norm(d)
        side = X - d * X.dot(d)
        side /= np.linalg.norm(side)
        return self.p[k] + (self.p[k + 1] - self.p[k]) * (i - k), -np.cross(d, side), d, side

    def share(self, points):
        """How far along the line each point is."""
        points = np.asarray(points, float)
        return np.array([np.argmin(((self.p - q) ** 2).sum(1)) for q in points]) / (len(self.p) - 1)


SPINE_PATH, NECK_PATH = Course(SPINE), Course(NECK, 60)


def width(u):
    return float(np.interp(u, *WIDTH))


def depth(u):
    return float(np.interp(u, *DEPTH))


# ---- body
def flesh(u, t):
    p, n, d, si = SPINE_PATH.frame(u)
    an = 2 * math.pi * t
    co, s = math.cos(an), math.sin(an)
    ring = abs(math.cos(math.pi * ROWS * (u - .02) / .945 - .25))
    b = .9 + .12 * ring ** .5
    end = math.sqrt(max(0, 1 - max(0, (u - .93) / .07) ** 2)) * math.sqrt(max(0, 1 - max(0, (.05 - u) / .05) ** 2))
    w, dp = width(u) * b * max(end, .02), depth(u) * b * 1.1 * max(end, .02)
    front = max(0, s)
    mid = math.exp(-(co / .34) ** 2) * front
    crease = .05 * front * math.sin(u * 19 * ROWS + 3 * math.sin(co * 3)) * (.4 + .6 * abs(co))
    lobe = .1 * front * math.sin(co * 7 + u * 9)
    rib = max(math.exp(-((u + .006 * math.sin(3 * co) - r) * 27 / .30) ** 2) for r in RIBS) * float(_smooth(-.15, .35, s))
    out = dp * s * (1 - .42 * mid) + (crease + lobe) * dp + SPREAD * .33 * width(u) * co * co * (.35 + .65 * float(_smooth(-.5, .1, s))) + .1 * BULK + .24 * rib
    q = p + si * (w * co * (1 + .04 * math.sin(u * 47 + co * 3)) + .06 * rib * np.sign(co)) + n * out
    g = .34 + .42 * ring ** .45 - .26 * mid * (1 - rib) + 2.2 * crease + .22 * rib + .13 * clouds(q, 1.1)
    return q, mix(FLESH, g) * (.80 + .20 * float(_smooth(.3, .6, u))), ROUGH["flesh"]


def _turned(axis, angle):
    """A turn about one of the three axes."""
    c, s, (i, j) = math.cos(angle), math.sin(angle), ((1, 2), (2, 0), (0, 1))[axis]
    m = np.eye(3)
    m[i, i], m[i, j], m[j, i], m[j, j] = c, -s, s, c
    return m


def plate_columns(i):
    if i / ROWS < .36:
        return [(-1, 1)]
    return [(-1, .08), (.08, 1)] if i % 2 else [(-1, -.36), (-.36, .4), (.4, 1)]


def plates():
    """{(row, from, to): (surface, hinge, outward)}: broken slates over the back, drifted a little apart."""
    rs = np.random.RandomState(37)
    edges = np.linspace(.02, .965, ROWS + 1)
    out = {}
    for i in range(ROWS):
        for c0, c1 in plate_columns(i):
            u0, u1, q = edges[i], edges[i + 1], rs.rand(4) * 6.28
            um, cx, loose = (u0 + u1) / 2, (c0 + c1) / 2, .34 * min(1, max(0, (u0 - .2) / .4))
            big, whole = min(1, max(0, (u0 - .75) / .25)), c1 - c0 > 1.9
            _, n0, d0, s0 = SPINE_PATH.frame(um)

            def at(u, x, a=.5, u0=u0, um=um, big=big, q=q):
                ax, u = abs(x), min(max(u, 0), 1)
                p, n, d, si = SPINE_PATH.frame(u)
                h = depth(u) * (.96 + .2 * big) + (.09 + .10 * (1 - a)) * BULK
                ring = (a * 3.4 + .5 * x * x + .12 * math.sin(5 * x + q[1])) % 1
                lop = (1.06 if x > 0 else .98) if u0 > .75 else (1.07 if x > 0 else .95)
                return (p + si * width(um * .5 + u * .5) * (1.03 + .05 * big) * lop * x - n * h * (1 - ax ** 2.6) - n * .2 * BULK * min(1, max(0, (u0 - .3) / .2)) * ax ** 1.5 * (1 - ax ** 6)
                        + n * SPREAD * .75 * width(u0) * ax ** 3 - n * .04 * BULK * ring), ring

            middle = at(um, cx)[0]
            shrink = 1 - .17 * .34 * (i / ROWS > .3)
            drift = (-n0 * (.5 + .6 * rs.rand()) + s0 * cx * 1.15 + d0 * (.75 * (i - ROWS * .62) / (ROWS * .38))) * loose * BULK
            turn = _turned(1, loose * rs.uniform(-.38, .38)) @ _turned(0, loose * rs.uniform(-.34, .34)) @ _turned(2, loose * rs.uniform(-.2, .2))

            def surface(a, b, u0=u0, u1=u1, c0=c0, c1=c1, q=q, cx=cx, middle=middle, shrink=shrink, drift=drift, turn=turn, whole=whole, at=at):
                if whole:
                    x, along = 2 * b - 1, a
                else:
                    s, r = 2 * a - 1, 2 * b - 1
                    k = max(abs(s), abs(r), 1e-6)
                    length = max((abs(s / k) ** 5 + abs(r / k) ** 5) ** .2, 1e-6)
                    an = math.atan2(r, s)
                    wob = (1 + .03 * math.sin(3 * an + q[0]) + .02 * math.sin(8 * an + q[1])) / length
                    along, x = (s * wob * shrink + 1) / 2, cx + r * wob * shrink * (c1 - c0) / 2 * 1.03
                u = u0 + (u1 - u0) * (along * 1.06 - .2 * (1 - along)) - (.028 * abs(x) ** 3 * (1.2 - along) + .012 * math.sin(9 * x + q[0]) * (1 - along)) * 8 / ROWS
                v, ring = at(u, x, along)
                return turn @ (v - middle) + middle + drift, (.12 + .8 * ring * (.45 + .55 * abs(x))) * (1 - .3 * max(0, (abs(x) - .86) / .14))

            out[i, c0, c1] = surface, surface(.94, .5)[0], -n0
    return out


def plate_name(i, c0, c1):
    side = "" if c1 - c0 > 1.9 else "Mid" if c0 < 0 < c1 and i % 2 == 0 else "Right" if c0 + c1 < 0 else "Left"
    return f"Plate{i + 1}{side}"


def leg_limb(row, s):
    y0, z0, x1, y1, x2, y2, r = LEGS[row]
    j = .35 * math.sin(y0 * 2 + s * 2)
    path = [(s * 1.3, y0, z0), (s * x1 * .8, (y0 + y1) / 2, z0 + 2.4 + j), (s * (x1 + 1.0), y1, z0 - 1.6), (s * (x2 - .9), (y1 + y2) / 2, 5.0 + j), (s * (x2 + .35), y2, 2.4), (s * x2, y2 - .2, .1)]
    return path, crooked(path, r)


def palp_limb(i, s):
    z, y = 12.4 - 1.25 * i, -2.3 - .42 * i
    path = [(s * .5, y, z), (s * 1.6, y - .2, z + .5), (s * 2.0, y - 1.0, z - .4), (s * 1.3, y - 1.7, z - 1.0)]
    return path, crooked(path, .11)


def _bony(limb):
    """Dry pale bone with fine growth rings, a little thicker at the joints."""
    def point(s, t):
        v, _, _ = limb.point(s, t)
        middle = limb.axis(s)[0]
        step = (s * limb.length * 1.5) % 1
        g = .32 + .52 * step ** .7 + .17 * clouds(v, 1.3, 7)
        return middle + (v - middle) * (.98 + .035 * step), mix(BONE, g), ROUGH["leg"]
    return point


# ---- neck
def _neck_share(ring, an):
    """Where along the neck a ring lies at one side: the pleats run slanting."""
    u = ring / NECK_RINGS
    for _ in range(12):
        u = (ring - .35 * math.sin(an + u * 9) - .22 * math.sin(2 * an + 3)) / NECK_RINGS
    return min(1, max(0, u))


NECK_R = smooth_path([(r, 0, 0) for r in NECK_RADIUS], 60)[:, 0]


def neck(ring, t):
    """ring counts the pleats from the chest to the head; whole numbers are the valleys."""
    an = 2 * math.pi * t
    u = _neck_share(ring, an)
    p, n, d, si = NECK_PATH.frame(u)
    f = abs(math.sin(math.pi * ring)) ** .6
    r = float(np.interp(u, np.linspace(0, 1, len(NECK_R)), NECK_R))
    lump = .25 * math.exp(-abs((u - .80) / .05) ** 2.4)
    r *= 1 + .13 * (f - .6) + .05 * math.sin(3 * an + u * 14) + lump * (1 + .12 * math.sin(an + 1))
    v = p + (si * math.cos(an) + n * math.sin(an)) * r
    vein = clouds(v, 2.6, 6)
    return v + (v - p) * .012 * vein * f, mix(FOLD, .14 + .68 * f + .07 * math.sin(4 * an + u * 20) * f + .07 * vein), ROUGH["flesh"]


# ---- head
def head(a, b):
    """The long narrow blind head, as a share from the top down and a share round."""
    ph, th = math.pi * a, 2 * math.pi * b
    x, y, z = math.sin(ph) * math.cos(th), math.sin(ph) * math.sin(th), math.cos(ph)
    w1 = math.sin(2.1 * x + 1.3 * z + 4) + .8 * math.sin(2.7 * y - 1.9 * z + 8)
    w2 = math.sin(2.4 * z + 1.7 * x * y + 4) + .7 * math.sin(3.1 * x - 1.2 * y)
    f = abs(math.sin(5.2 * (z * 1.1 + .33 * w1 + .25 * w2) + 1.2 * math.sin(2.3 * x + 1.1 * w2))) ** .55
    v = np.array((x, y, z)) * (1 + .5 * (.045 * (f - .6) + .015 * w1)) * HEAD_SIZE
    nose = min(1, max(-1, -y))
    v[0] *= 1 - .28 * nose * abs(nose) - .05 * math.sin(9 * y)
    v[2] = v[2] * (1 - .22 * nose) + .10 * math.exp(-(x / .13) ** 2) * max(0, z)
    return HEAD_MIDDLE + _tilted(v), mix(FLESH, .46 + .24 * f + .04 * w2), ROUGH["flesh"]


def _tilted(v):
    c, s = math.cos(HEAD_TILT), math.sin(HEAD_TILT)
    return np.array((v[0], v[1] * c - v[2] * s, v[1] * s + v[2] * c))


def keel(k, sg):
    y0, y1 = KEEL[k]
    y0 += .05 if sg < 0 else 0
    lift = .10 - .015 * k

    def surface(u, t):
        y = y0 + (y1 - y0) * u
        w = (.06 + (1.18 - .22 * abs(u - .5)) * t) * (1 + (.10 * math.sin(7 * u + 3 * k) + .05 * math.sin(17 * u + k)) * t)
        r = math.sqrt(max(.02, 1 - y * y))
        q = np.array((sg * math.sin(w) * r * HEAD_SIZE[0] * (1 + .28 * y * abs(y)), y * HEAD_SIZE[1], math.cos(w) * r * HEAD_SIZE[2] * (1 + .22 * y))) * 1.04
        q[2] += lift * (.4 + .6 * u)
        return HEAD_MIDDLE + _tilted(q), .15 + .7 * ((u * 3.3 + .3 * t * t) % 1)
    return surface


def mantle(u, th):
    """The lower half of the head: one heavy skin in uneven folds, shut round the whole head of the sleeper. Arrays in, arrays out."""
    u, th = np.broadcast_arrays(np.asarray(u, float), np.asarray(th, float))
    s, c = np.sin(th), np.cos(th)
    square = lambda q: np.sign(q) * np.abs(q) ** .72  # noqa: E731
    rx, ry = HEAD_SIZE[0], HEAD_SIZE[1]
    way, high = -ry * .965 * c, .10
    tx = HEAD_MIDDLE[0] + rx * .98 * s * (1 - .24 * c * np.abs(c))
    ty = HEAD_MIDDLE[1] + way * math.cos(HEAD_TILT) - high * math.sin(HEAD_TILT)
    tz = HEAD_MIDDLE[2] + way * math.sin(HEAD_TILT) + high * math.cos(HEAD_TILT)
    k, low = _smooth(0, .62, u), _smooth(.74, 1, u)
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
    h = (.30 * big * _smooth(0, .10, u) * (1 - .45 * low) + .04) * (f - .30) * 1.35
    pull = sum(a * np.exp(-(np.sin((th - b - e * u) / 2) / q) ** 2) for a, b, e, q in ((1, .9, .8, .10), (.8, 4.0, -.6, .08), (.6, 2.6, .3, .07)))
    h = h * (1 - .55 * pull) - .10 * pull * _smooth(.05, .35, u) * (1 - low) + .10 * np.exp(-((u - .95) / .04) ** 2)
    h = (h + .040 * np.sin(13 * th + 2.5 * np.sin(3 * th) + u * 7) * _smooth(.05, .4, u) * (1 - .6 * f)) * (1 - .8 * _smooth(.97, 1, u))
    g = .05 + .78 * f * (.7 + .3 * np.sin(2 * th + u * 5) ** 2) + .08 * np.sin(5 * th + u * 9) - .12 * pull - .2 * np.exp(-((u - .99) / .02) ** 2)
    return np.stack([x + s * h, y - c * h * 1.05, z - .10 * f * _smooth(.05, .3, u) * (1 - low)], -1), np.clip(g, 0, 1)


LINING = ((.03, .93, .0), (.25, .90, .45), (.6, .92, 1.0), (.85, .80, 1.45), (1, .40, 1.7))  # shade, share of the hem's width, height above it


# ---- the flat feelers
def _brow(side):
    """Middle of an outer sleeper's bowed head, the way up out of the crown, and the head's own axes."""
    x, y, turn, bow = SLEEPERS[side]
    a, b = math.radians(turn), math.radians(bow)
    fwd = np.array((math.sin(a), -math.cos(a), 0))
    up = np.array((0, 0, 1.0)) * math.cos(b) + fwd * math.sin(b)
    right = np.array((math.cos(a), math.sin(a), 0))
    tilt = math.radians(20)
    crown = np.array((0, 0, 1.0)) * math.cos(tilt) + fwd * math.sin(tilt)
    return np.array((x, y, 4.48)) + fwd * .3 * math.sin(b), crown, (right, np.cross(up, right), up)


def pad(side):
    """A thin broad skin stretched over the crown and the brow; in the middle it rises into the feeler, so there is no seam."""
    centre, crown, box = _brow(side)
    ph = np.random.RandomState(4 if side == "Right" else 5).rand(4) * 6.28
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
        r = min(.6 / q, .6 + .36 * (1 / q - 1) / .73) + .055 + .015 * math.sin(math.pi * min(1, u * 1.2)) - .03 * float(_smooth(.9, 1, u))
        v = centre + d * r
        rise = float(1 - _smooth(.12, .42, u))
        neck_ = centre + crown * (1.02 - .25 * u) + way * (.27 + .25 * u)
        v = v * (1 - rise) + neck_ * rise
        strand = .5 + .5 * math.sin(an * 9 + 2 * math.sin(an * 2 + ph[2]))
        return v, mix(PAD, .55 + .22 * strand * float(_smooth(.1, .5, u)) - .3 * max(0, (u - .85) / .15) ** 2 + .1 * clouds(v, 3)), ROUGH["arm"]
    return point


def arm(side):
    centre, crown, _ = _brow(side)
    end = centre + crown * .86
    path = [np.array(q, float) for q in ARMS[side]] + [end + crown * 1.6, end + crown * .75, end + crown * .12]
    n, r = len(path), ARM_RADIUS
    foot = path[0] - (path[1] - path[0]) * .25
    limb = Limb([foot, *path], [r * 2.0, r * 1.5, *(r * (1.05 - .25 * i / n) for i in range(1, n - 2)), r * .85, r * .82], .62, "arm")

    def point(s, t):
        middle, rad, d, a = limb._at(s)
        an = 2 * math.pi * t
        ring = abs(math.sin(math.pi * s * limb.length * 1.45)) ** .5
        round_ = float(_smooth(.90, 1, s))
        thick = limb.flat * (1 - round_) + round_
        groove = 1 - .16 * math.exp(-(math.cos(an) / .25) ** 2) * (math.sin(an) > 0) * (1 - round_)
        rad *= .90 + .12 * ring
        v = middle + a * rad * math.cos(an) + np.cross(d, a) * rad * math.sin(an) * thick * groove
        return v, mix(ARM, .36 + .46 * ring + .10 * math.sin(3 * an) + .10 * clouds(v, 1.5, 9)), ROUGH["arm"]
    return limb, point


# ---- the skeleton
def skeleton() -> dict:
    """{bone: (point, parent)} in building axes."""
    bones = {"Root": (ROOT, None)}
    for name in ("Hump", "Chest", "Trunk", "Tail1", "Tail2", "Tail3", "TailEnd"):
        bones[name] = SPINE_PATH.frame(SEGMENT_JOINT[name])[0], SEGMENT_PARENT[name]
    for (i, c0, c1), (_, hinge, _) in plates().items():
        if i >= STIFF_ROWS:
            bones[plate_name(i, c0, c1)] = hinge, _segment(SPINE_PATH.share([hinge])[0])
    for row in range(len(LEGS)):
        for s, side in ((1, "Left"), (-1, "Right")):
            path, _ = leg_limb(row, s)
            for part, joint, parent in (("", 0, _segment(SPINE_PATH.share([path[0]])[0])), ("Knee", 1, f"Leg{row + 1}{side}"), ("Shin", 3, f"Leg{row + 1}{side}Knee"), ("Foot", 4, f"Leg{row + 1}{side}Shin")):
                bones[f"Leg{row + 1}{side}{part}"] = np.array(path[joint], float), parent
    stops = np.linspace(.08, 1, NECK_BONES + 1)
    for k in range(NECK_BONES):
        bones[f"Neck{k + 1}"] = NECK_PATH.frame(stops[k])[0], f"Neck{k}" if k else "Chest"
    bones["Head"] = np.array(NECK[-1], float), f"Neck{NECK_BONES}"
    for k in range(len(KEEL)):
        bones[f"Keel{k + 1}"] = (keel(k, 1)(0, 0)[0] + keel(k, -1)(0, 0)[0]) / 2, "Head"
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
    for name, spot, _, parent, _ in _swells():
        bones[name] = spot, parent
    return bones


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
            out.append((f"Swell{k + 1}{side}", p + way * .5, way, f"Neck{int(np.clip(np.searchsorted(stops, u), 1, NECK_BONES))}", (p, d, .55, .5)))
    for k, u in enumerate(SWELLS_BODY):
        p, n, d, si = SPINE_PATH.frame(u)
        p = p + n * .3 * depth(u)
        for side, way, far in (("Left", si, width(u)), ("Right", -si, width(u)), ("Under", n, depth(u) * .6)):
            out.append((f"Swell{len(SWELLS_NECK) + k + 1}{side}", p + way * far * .8, way, _segment(u), (p, d, 1.0, far)))
    return out


def chain(share, stops, names, soft):
    """{bone: weights}: each point follows the bone it lies on, blended round the joints between them."""
    share = np.asarray(share)
    rise = [np.ones(len(share)), *(_smooth(stop - soft, stop + soft, share) for stop in stops[1:]), np.zeros(len(share))]
    return {name: rise[k] - rise[k + 1] for k, name in enumerate(names)}


def _bulging(weights, points, names):
    """Adds the bulges that lie near: each vertex keeps its two strongest, so it never follows more than four bones."""
    pushes = {}
    for name, _, way, _, (middle, along, long, _) in _swells():
        if not name.startswith(names):
            continue
        v = points - middle
        out = v - np.outer(v @ along, along)
        far = np.linalg.norm(out, axis=1) + 1e-6
        pushes[name] = np.exp(-(v @ along / long) ** 2) * np.clip(out @ way / far, 0, 1) ** .8
    spread = np.array(list(pushes.values()))
    spread = np.where(np.argsort(np.argsort(-spread, axis=0), axis=0) < 2, spread, 0)
    spread[spread < .03] = 0
    spread /= np.maximum(1, spread.sum(0))
    rest = 1 - spread.sum(0)
    return {**{k: w * rest for k, w in weights.items()}, **dict(zip(pushes, spread))}


def simplify(m: Mesh, triangles: int):
    """Thins a closed grid out to so many triangles; ridges and valleys keep theirs."""
    import bmesh
    import bpy
    me = bpy.data.meshes.new("dense")
    me.from_pydata(m.v, [], m.f)
    layer = me.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", np.array([c for face in m.uv for c in face], np.float32).ravel())
    ob = bpy.data.objects.new("dense", me)
    bpy.context.scene.collection.objects.link(ob)
    thin = ob.modifiers.new("thin", "DECIMATE")
    thin.ratio = triangles / (2 * len(m.f))
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    b = bmesh.new()
    b.from_mesh(done)
    sheet = b.loops.layers.uv.active
    colour = {tuple(np.round(v, 3)): (c, k) for v, c, k in zip(m.v, m.c, m.r)}
    some = next(iter(colour.values()))
    m.v = [tuple(v.co) for v in b.verts]
    m.c, m.r = (list(q) for q in zip(*(colour.get(tuple(np.round(v, 3)), some) for v in m.v)))
    m.f = [tuple(v.index for v in f.verts) for f in b.faces]
    m.uv = [[tuple(loop[sheet].uv) for loop in f.loops] for f in b.faces]
    b.free()


# ---- the parts
def parts() -> list[dict]:
    """[{name, mesh: Body | Front, low, high, share, weights: {bone: array}}]"""
    jobs = []

    def add(*job):
        jobs.append(job)

    names, starts = [n for n, _ in SEGMENTS], [s for _, s in SEGMENTS]
    spine_axis = lambda u: (SPINE_PATH.frame(u)[0] + SPINE_PATH.frame(u)[1] * .3 * depth(u), SPINE_PATH.frame(u)[2])  # noqa: E731

    def draw_flesh(m, fine):
        tube(m, flesh, lambda u: .02, spine_axis, 0, 1, 520 if fine else 48, 150 if fine else 14, 27, 11, False, False, flip=True)

    add("Flesh", "Body", draw_flesh, lambda v: _bulging(chain(SPINE_PATH.share(v), starts, names, .035), v, tuple(f"Swell{len(SWELLS_NECK) + k + 1}" for k in range(len(SWELLS_BODY)))))

    def draw_fan(m, fine):
        p, n, d, si = SPINE_PATH.frame(.03)
        at, k = 0, width(.03) / .45
        for s, an, long in ((0, 0, .62), (1, .55, .6), (-1, -.55, .6), (1, 1.0, .42), (-1, -1.0, .42)):
            way = -d * math.cos(an) + si * math.sin(an)
            fan_plate(m, fine, p + (way * long * .75 - n * (.05 + .02 * abs(an))) * k, -n + np.array((0, 0, .1)), way, long * k * 1.5, long * .63 * k, at)
            at += GAP * 4
    add("Fan", "Body", draw_fan, lambda v: "TailEnd")

    for (i, c0, c1), (surface, hinge, outward) in plates().items():
        um = np.linspace(.02, .965, ROWS + 1)[i] + .03
        size = (1.95, max(width(um) * 1.35 * (c1 - c0), .8))
        paint = _shell(.95 - .8 * i / ROWS), _pearl

        def draw(m, fine, surface=surface, size=size, outward=outward, paint=paint, wide=c1 - c0):
            slab(m, surface, 60 if fine else 4, 100 if fine else 9 if wide > 1.9 else 7, .14, size, 0, outward, paint, inner=.35)
        name = plate_name(i, c0, c1)
        add(name, "Body", draw, (lambda v: chain(SPINE_PATH.share(v), starts, names, .035)) if i < STIFF_ROWS else lambda v, name=name: name)

    for row in range(len(LEGS)):
        for s, side in ((1, "Left"), (-1, "Right")):
            path, limb = leg_limb(row, s)
            name = f"Leg{row + 1}{side}"
            line = np.array([limb.axis(k / 200)[0] for k in range(201)])
            near = lambda v, line=line: np.array([np.argmin(((line - q) ** 2).sum(1)) for q in v]) / 200  # noqa: E731
            stops = [0, *near(np.array(path, float)[[1, 3, 4]])]
            add(name, "Body", lambda m, fine, limb=limb: tube(m, _bony(limb), limb.radius, limb.axis, 0, 1, 260 if fine else 21, 20 if fine else 6, limb.length, 1.6, False, True),
                lambda v, near=near, stops=stops, name=name: chain(near(v), stops, [name, name + "Knee", name + "Shin", name + "Foot"], .02), None if side == "Left" else f"Leg{row + 1}Left")

    # ---- the front half
    necks = [f"Neck{k + 1}" for k in range(NECK_BONES)]
    neck_stops = np.linspace(.08, 1, NECK_BONES + 1)[:-1]

    def draw_neck(m, fine):
        rows = np.linspace(.6, NECK_RINGS, 330) if fine else [k + q for k in range(1, NECK_RINGS) for q in (0, .24, .76)] + [NECK_RINGS]
        cols = 130 if fine else 14
        m.grid(len(rows), cols, lambda i, j: neck(rows[i], j / cols), (0, 0, 7.6, 4.4), closed=True, flip=True)
        end = [len(m.v) - cols + j for j in range(cols)]
        m.fan(end[::-1], HEAD_MIDDLE + _tilted(np.array((0, 1.6, .1))), mix(FOLD, .3), ROUGH["flesh"], (GAP, 0, .4))

    def weigh_neck(v):
        share = NECK_PATH.share(v)
        w = chain(share, [0, *neck_stops], ["Chest", *necks], .06)
        tail = _smooth(.95, 1.0, share)  # the last pleat sits on the head
        w = {k: q * (1 - tail) for k, q in w.items()} | {"Head": tail}
        keep = np.argsort(np.argsort(-np.array(list(w.values())), axis=0), axis=0) < 2
        w = {k: q * m for (k, q), m in zip(w.items(), keep)}
        total = sum(w.values())
        return _bulging({k: q / total for k, q in w.items()}, v, tuple(f"Swell{k + 1}" for k in range(len(SWELLS_NECK))))
    add("Neck", "Front", draw_neck, weigh_neck)

    def draw_head(m, fine):
        na, nb = (150, 260) if fine else (10, 22)
        m.grid(na, nb, lambda i, j: head(max(i / (na - 1), .004) * .62, j / nb), (0, 0, 2.2, 9), closed=True, flip=True)
    add("Head", "Front", draw_head, lambda v: "Head")

    for k in range(len(KEEL)):
        def draw_keel(m, fine, k=k):
            for n, sg in enumerate((1, -1)):
                slab(m, keel(k, sg), 50 if fine else 4, 50 if fine else 5, .07, (1.7, 1.0), GAP * 5 * n, np.array((sg * .5, -.4, 1.0)), (_shell(.04 + .08 * k), _pearl), inner=.4)
        add(f"Keel{k + 1}", "Front", draw_keel, lambda v, k=k: f"Keel{k + 1}")

    def draw_mantle(m, fine):
        nu, nv = (300, 420) if fine else MANTLE_GRID
        v, g = mantle(np.linspace(0, 1, nu)[:, None], 2 * math.pi * np.arange(nv)[None] / nv)
        m.grid(nu, nv, lambda i, j: (v[i, j], mix(FOLD, g[i, j]), ROUGH["flesh"]), MANTLE_SHEET, closed=True, flip=True)
        if not fine:
            simplify(m, MANTLE_TRIANGLES)
        # inside: a smooth bag that stays clear of the sleeper's head
        nv = 40 if fine else 16
        hem = mantle(1, 2 * math.pi * np.arange(nv) / nv)[0]
        middle = np.array((*ROOT[:2], HEM))
        inner = lambda i, j: (middle + (hem[j] - middle) * (LINING[i][1], LINING[i][1], 0) + np.array((0, 0, LINING[i][2])), mix(FOLD, .45 - .4 * LINING[i][0]), ROUGH["flesh"])  # noqa: E731
        k = m.grid(len(LINING), nv, inner, (GAP, 0, GAP + 1.2, 4), closed=True, flip=True)
        m.fan([k(len(LINING) - 1, j) for j in range(nv)][::-1], middle + np.array((0, 0, 1.75)), mix(FOLD, .05), ROUGH["flesh"], (GAP * 2, 0, .2))

    def weigh_mantle(v):
        nu, nv = MANTLE_GRID
        dense = mantle(np.linspace(0, 1, nu)[:, None], 2 * math.pi * np.arange(nv)[None] / nv)[0].reshape(-1, 3)
        inside = len(LINING) * 16 + 1
        near = np.array([np.argmin(((dense - q) ** 2).sum(1)) for q in v[:-inside]])
        u = np.concatenate([near // nv / (nu - 1), np.repeat([1, .95, .8, .6, .45], 16), [.4]])
        t = np.concatenate([near % nv / nv, np.tile(np.arange(16) / 16, len(LINING)), [0]])
        levels = (0, *KNEAD_ROWS)
        w = {"Head": np.interp(u, levels, (1, 0, 0, 0))}
        for r in range(len(KNEAD_ROWS)):
            high = np.interp(u, levels, [float(k == r + 1) for k in range(len(levels))])
            for c in range(KNEAD_COLUMNS):
                gap = np.abs((t * KNEAD_COLUMNS - c + KNEAD_COLUMNS / 2) % KNEAD_COLUMNS - KNEAD_COLUMNS / 2)
                w[f"Knead{r + 1}{'ABCDEF'[c]}"] = high * np.clip(1 - gap, 0, 1)
        return w
    add("Mantle", "Front", draw_mantle, weigh_mantle)

    for i in range(3):
        for s, side in ((1, "Left"), (-1, "Right")):
            path, limb = palp_limb(i, s)
            line = np.array([limb.axis(k / 100)[0] for k in range(101)])
            near = lambda v, line=line: np.array([np.argmin(((line - q) ** 2).sum(1)) for q in v]) / 100  # noqa: E731
            name = f"Palp{i + 1}{side}"
            add(name, "Front", lambda m, fine, limb=limb: tube(m, _bony(limb), limb.radius, limb.axis, 0, 1, 120 if fine else 11, 14 if fine else 4, limb.length, .6, False, True),
                lambda v, near=near, name=name, elbow=np.array(path[1], float): chain(near(v), [0, near([elbow])[0]], [name, name + "Tip"], .03), None if name == "Palp1Left" else "Palp1Left")

    for side in ARMS:
        limb, point = arm(side)
        line = np.array([limb.axis(k / 300)[0] for k in range(301)])
        near = lambda v, line=line: np.array([np.argmin(((line - q) ** 2).sum(1)) for q in v]) / 300  # noqa: E731
        chain_names = [f"Arm{side}{k + 1}" for k in range(ARM_BONES)]
        add(f"Arm{side}", "Front", lambda m, fine, limb=limb, point=point: tube(m, point, limb.radius, limb.axis, 0, 1, 420 if fine else 44, 40 if fine else 9, limb.length, 2.0, False, False),
            lambda v, near=near, names=chain_names, side=side: chain(near(v), [0, *_arm_stops()[1:], .965], [*names, f"Pad{side}"], .035))

        def draw_pad(m, fine, side=side):
            skin = pad(side)
            na, nb = (80, 160) if fine else (10, 28)
            m.grid(na, nb, lambda i, j: skin(i / (na - 1), j / nb), (0, 0, 1.5, 3.6), closed=True, flip=True)
        add(f"Pad{side}", "Front", draw_pad, lambda v, side=side: f"Pad{side}")
    _JOBS[:] = jobs
    with multiprocessing.get_context("fork").Pool() as pool:
        return pool.map(_draw, sorted(range(len(jobs)), key=lambda k: jobs[k][0] not in ("Flesh", "Neck", "Head")), 1)


_JOBS: list = []  # what the drawing processes work through


def _draw(k):
    name, mesh, draw, weigh, *share = _JOBS[k]
    share = share[0] if share else None
    low, high = Mesh(), Mesh()
    draw(low, False)
    if share is None:
        draw(high, True)
    weights = weigh(np.array(low.v))
    if isinstance(weights, str):
        weights = {weights: np.ones(len(low.v))}
    return {"name": name, "mesh": mesh, "low": low, "high": high, "share": share, "weights": weights}


# ---- Blender: bake and export
def _pick(table, rest, name):
    return next((v for k, v in table.items() if name.startswith(k)), rest)


def _material(bpy, folder, stem):
    mat = bpy.data.materials.new(stem)
    mat.use_nodes = True
    n, k = mat.node_tree.nodes, mat.node_tree.links
    shader = n["Principled BSDF"]
    for channel in ("Color", "Roughness", "Normal"):
        tex = n.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(folder / f"{stem}_{channel}.png"))
        if channel != "Color":
            tex.image.colorspace_settings.name = "Non-Color"
        if channel == "Normal":
            bend = n.new("ShaderNodeNormalMap")
            k.new(tex.outputs[0], bend.inputs["Color"]), k.new(bend.outputs[0], shader.inputs["Normal"])
        else:
            k.new(tex.outputs[0], shader.inputs["Base Color" if channel == "Color" else "Roughness"])
    return mat


def _rig(bpy, name, bones, needed):
    """An armature with the bones a mesh needs and all bones above them; the root bone lies at the origin and moves nothing itself."""
    keep = set()
    for bone in needed:
        while bone:
            keep.add(bone)
            bone = bones[bone][1]
    armature = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name, armature)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for bone, (spot, parent) in bones.items():
        if bone in keep:
            made[bone] = armature.edit_bones.new(bone)
            made[bone].head, made[bone].tail = tuple(spot - ROOT), tuple(spot - ROOT + np.array((0, 0, .4)))
    for bone in made:
        if bones[bone][1]:
            made[bone].parent = made[bones[bone][1]]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig, sorted(keep)


def build(folder: Path) -> dict:
    import bpy

    folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.engine = "CYCLES"
    bpy.context.scene.cycles.samples = 4
    pieces, bones = parts(), skeleton()
    order = list(bones)
    pieces.sort(key=lambda p: p["share"] is not None)
    sheets = {}
    for mesh in ("Body", "Front"):
        own = [p for p in pieces if p["mesh"] == mesh and p["share"] is None]
        lows, highs = [], []
        for i, p in enumerate(own):  # apart, so no ray meets a neighbour
            shift = np.array((i % 8 * 45.0, i // 8 * 45.0, 0))
            lows.append(make_object(bpy, p["name"], p["low"], shift)), highs.append(make_object(bpy, p["name"] + "_fine", p["high"], shift, uv=False))
        sheets |= bake(bpy, lows, highs, folder, f"{NAME}_{mesh}", MAP_SIZE, lambda n: _pick(CAGE, CAGE_REST, n), lambda n: _pick(SHARP, SHARP_REST, n))
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)

    turn = lambda v: [round(float(-v[0]), 4), round(float(v[2]), 4), round(float(v[1]), 4)]  # noqa: E731  building axes -> the root's own axes
    listing, home, finished = {}, {}, []
    for mesh in ("Body", "Front"):
        stem = f"{NAME}_{mesh}"
        mat = _material(bpy, folder, stem)
        objects = []
        for p in (p for p in pieces if p["mesh"] == mesh):
            ob = make_object(bpy, p["name"], p["low"], -ROOT)
            ob.data.uv_layers[0].data.foreach_set("uv", sheets[p["share"] or p["name"]])
            ob.data.set_sharp_from_angle(angle=math.radians(_pick(SHARP, SHARP_REST, p["name"])))
            for extra in ("tone", "rough"):
                ob.data.attributes.remove(ob.data.attributes[extra])
            ob.data.materials.append(mat)
            for bone, w in p["weights"].items():
                group = ob.vertex_groups.new(name=bone)
                for i in np.flatnonzero(w > .004):
                    group.add([int(i)], float(w[i]), "REPLACE")
                if (w > .004).any():
                    home.setdefault(bone, []).append(mesh) if mesh not in home.get(bone, []) else None
            count = sum(w > .004 for w in p["weights"].values())
            total = sum(p["weights"].values())
            assert count.max() <= 4 and count.min() >= 1 and abs(total - 1).max() < 1e-6, (p["name"], count.max(), total.min(), total.max())
            objects.append(ob)
        bpy.ops.object.select_all(action="DESELECT")
        for ob in objects:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        ob = objects[0]
        ob.name = ob.data.name = stem
        rig, kept = _rig(bpy, f"{stem}Rig", bones, [b for b, where in home.items() if mesh in where])
        for bone in kept:
            home.setdefault(bone, []).append(mesh) if mesh not in home.get(bone, []) else None
        ob.parent = rig
        ob.modifiers.new("Skin", "ARMATURE").object = rig
        v = np.array([w.co for w in ob.data.vertices])
        lo, hi = v.min(0), v.max(0)
        listing[mesh] = {"mesh": stem, "size": [round(float((hi - lo)[i]), 4) for i in (0, 2, 1)], "centre": turn((lo + hi) / 2), "triangles": sum(len(f.vertices) - 2 for f in ob.data.polygons), "bones": len(kept)}
        finished.append((stem, ob, rig))
    seats = {side: {"root": turn(np.array((x, y, ROOT[2])) - ROOT), "turn": -t, "bow": b} for side, (x, y, t, b) in SLEEPERS.items()}
    data = {"about": "Studs, Roblox axes, measured from the middle sleeper's HumanoidRootPart (forward = -Z, unrotated at rest). pivot = joint. Every bone rests unrotated; `in` = the meshes that have it. "
                     "Give a bone that is in both meshes the same Transform in both. seats = where the outer sleepers stand: root position, turn about +Y and how far the head bows, in degrees.",
            "rootAboveGround": float(ROOT[2]), "triangles": sum(m["triangles"] for m in listing.values()), "meshes": listing, "seats": seats,
            "bones": {name: {"parent": bones[name][1], "pivot": turn(bones[name][0] - ROOT), "in": home[name]} for name in order if name in home}}
    (folder / f"{NAME}.json").write_text(json.dumps(data, indent=1))
    for stem, ob, rig in finished:
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True), rig.select_set(True)
        bpy.ops.export_scene.fbx(filepath=str(folder / f"{stem}.fbx"), use_selection=True, object_types={"MESH", "ARMATURE"}, mesh_smooth_type="FACE", bake_space_transform=True,
                                 add_leaf_bones=False, path_mode="COPY", embed_textures=True, global_scale=STUDIO_SCALE)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder / f"{NAME}.blend"))
    return data


if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
