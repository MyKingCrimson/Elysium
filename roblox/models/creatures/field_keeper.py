"""Builds the FieldKeeper: light mesh pieces, one shared 1024 texture set and the joint list for the animations.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: bpy (Blender as a module), numpy, Pillow, ../items/game_light.py (lift). Public API: pieces(), command line.
Usage: python field_keeper.py <out-dir>   writes FieldKeeper.fbx (stiff pieces), FieldKeeper_<Soft piece>.fbx (each with its
Swell bones), FieldKeeper.json and FieldKeeper_<Map>.png
Rest pose: feeding. Its head is closed over the head of a sleeper who stands on the floor.
Building axes: X right, Y back, Z up, the floor at Z = 0. The JSON uses Roblox axes, measured from the sleeper's
HumanoidRootPart (forward = -Z), so building right (+X) is -X there; piece names follow building axes, bone names Roblox axes.
"""
from __future__ import annotations

import functools
import json
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent.parent / "items"))

NAME = "FieldKeeper"
MAP_SIZE = 1024
SUPER = 2  # baked larger, then shrunk
ROOT = np.array((0, 0, 3.0))  # the sleeper's HumanoidRootPart
CAGE = 0.22  # studs the bake rays start outside the light mesh
THIN = ("Grip", "Spare", "Arm")  # at their bends a wide cage would reach the other side of the limb
CAGE_THIN = 0.07
STUDIO_SCALE = 0.01  # Studio reads one FBX unit as 100 studs

# the spine from the tail end up, over and down onto the sleeper's head, and the body's half width and half depth along it
SPINE = ((-.35, 3.6, .12), (-.2, 2.6, .42), (0, 1.5, 1.3), (.05, 1.25, 2.65), (.05, 1.6, 4.15), (.12, 2.15, 5.65), (.2, 2.05, 7.05),
         (.24, 1.2, 7.8), (.2, .15, 7.35), (.1, -.2, 6.35), (.05, -.3, 5.55))
WIDTH = ((0, .1, .25, .4, .52, .62, .7, .76, .8, .84, .88, .92, .96, 1), (.3, .6, .85, .95, 1.15, 1.45, 1.5, 1.25, 1.05, 1.18, .92, 1.05, .8, .75))
DEPTH = ((0, .15, .35, .5, .65, .75, .8, .84, .88, .92, .96, 1), (.1, .26, .36, .46, .72, .8, .62, .76, .58, .7, .55, .5))
SEGMENTS = (("TailEnd", 0, .15), ("Tail", .15, .33), ("Trunk", .33, .54), ("Neck", .54, .75), ("Crown", .75, 1))
SEGMENT_PARENT = {"Trunk": None, "Tail": "Trunk", "TailEnd": "Tail", "Neck": "Trunk", "Crown": "Neck"}
ROWS = 9
FIXED_ROWS = 2  # the lowest rows belong to the tail and never float
EYES = ((.54, .405, .15), (.45, .665, .085), (.60, .585, .18), (.38, .335, .06), (.63, .487, .07), (.46, .47, .045))
OPEN_EYE = 2  # this one is awake: a ball of its own, bulging through the skin, with two lids
EYE_RADIUS, LID_RADIUS, SOCKET_RADIUS = .275, .305, .34
LID_REST = {"LidUpper": (42, 125), "LidLower": (-125, -36)}  # degrees round the eye's sideways axis: edge and hidden end
HEAD_SCALE = 1.34
HEAD_WAY = np.array((.03, -.93, -.36))  # where the head points
LEG_DROP = .55  # the drawing's leg heights were measured on a sleeper held off the floor
ARMS = {  # base first, blunt tip last
    "ArmRight": ((.9, 1.1, 6.6), (1.9, .3, 6.7), (2.35, -.5, 5.7), (2.2, -.85, 4.3), (2.1, -.8, 3.0), (1.75, -.75, 2.2), (1.35, -.8, 2.0)),
    "ArmLeft": ((-.8, 1.1, 6.5), (-1.8, .2, 6.5), (-2.3, -.5, 5.4), (-2.15, -.9, 4.0), (-2.15, -.8, 2.8), (-1.8, -.75, 2.0), (-1.3, -.8, 1.9)),
}
ARM_RADIUS, ARM_PIECES = .19, 7
GRIPS = ((3.75, .22, -.25), (3.25, .34, -.12), (2.75, .2, -.05))  # height, how far the tip is from the middle, how much it drops
SPARES = {"Spare1Right": (5.1, 1, 1.1), "Spare1Left": (5.0, -1, 1.0), "Spare2Right": (6.2, 1, 1.25), "Spare2Left": (6.1, -1, 1.15)}
FOLDS = 9  # each carries two pleats, one beside the other
PLEAT_ROUND = .84  # from here down a pleat closes in a half circle
PLEAT_ROWS = (0, .3, .58, .84, .95, 1)
SOFT = ("Trunk", "Tail", "Neck", "Crown")  # skinned: what is swallowed shows as a swelling that travels under the skin
SWELL_ROWS = range(7, 1, -1)  # rows of plates; 7 lies next to the head

SHELL = ("#26343b", "#5f7479")
PEARL = ("#8f9ba0", "#e9ebe4")
FLESH = ("#8d8c89", "#d9d2c4")
ARM = ("#8f999c", "#d3d8d4")
NAIL = ("#98a3a4", "#dfe3dc")
HEAD = ("#19232a", "#455860")
SHEEN = ("#e8cfd2", "#c6e0dc", "#c8cbe4")  # the slow colour play of the pearl
ROUGH = {"shell": .42, "pearl": .34, "flesh": .8, "arm": .74, "nail": .5, "head": .4, "eye": .72}

X = np.array((1.0, 0, 0))


def _rgb(code: str) -> np.ndarray:
    return np.array([int(code[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def _mix(pair, g):
    return _rgb(pair[0]) + (_rgb(pair[1]) - _rgb(pair[0])) * np.clip(g, 0, 1)


def _clouds(p, scale: float, seed: int = 0) -> float:
    """Soft mottling, about -1 to 1."""
    rs = np.random.RandomState(seed)
    ways = rs.normal(size=(6, 3)) * scale
    return float(np.sin(ways @ np.asarray(p) + rs.rand(6) * 6.28).mean() * 1.8)


def _spline(points, per: int = 40) -> np.ndarray:
    pts = [np.array(p, float) for p in points]
    pts = [2 * pts[0] - pts[1], *pts, 2 * pts[-1] - pts[-2]]
    out = []
    for i in range(1, len(pts) - 2):
        a, b, c, d = pts[i - 1:i + 3]
        for t in np.linspace(0, 1, per, endpoint=False):
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [pts[-2]])


_S = _spline(SPINE)
_T = np.gradient(_S, axis=0)
_T /= np.linalg.norm(_T, axis=1)[:, None]


def width(u):
    return float(np.interp(u, *WIDTH))


def depth(u):
    return float(np.interp(u, *DEPTH))


def frame(u):
    """Point on the spine, towards the sleeper, along the spine, sideways."""
    i = min(max(u, 0), 1) * (len(_S) - 1)
    k = min(int(i), len(_S) - 2)
    d = _T[k] + (_T[k + 1] - _T[k]) * (i - k)
    d = d / np.linalg.norm(d)
    side = X - d * X.dot(d)
    side /= np.linalg.norm(side)
    return _S[k] + (_S[k + 1] - _S[k]) * (i - k), -np.cross(d, side), d, side


def nearest_segment(p) -> str:
    u = int(np.argmin(np.linalg.norm(_S - np.asarray(p), axis=1))) / (len(_S) - 1)
    return next(n for n, a, b in SEGMENTS if a <= u <= b)


# ---- surfaces: each returns (point, colour, roughness)
def flesh(u, t):
    p, n, d, si = frame(u)
    an = 2 * math.pi * t
    co, s = math.cos(an), math.sin(an)
    ring = abs(math.cos(math.pi * ROWS * (u - .02) / .945 - .25))
    b = .9 + .12 * ring ** .5
    end = math.sqrt(max(0, 1 - max(0, (u - .93) / .07) ** 2)) * math.sqrt(max(0, 1 - max(0, (.05 - u) / .05) ** 2))
    w, dp = width(u) * b * max(end, .02), depth(u) * b * 1.1 * max(end, .02)
    front = max(0, s)
    mid = math.exp(-(co / .34) ** 2) * front
    fold = .05 * front * math.sin(u * 19 * ROWS + 3 * math.sin(co * 3)) * (.4 + .6 * abs(co))
    lobe = .1 * front * math.sin(co * 7 + u * 9)
    out = dp * s * (1 - .42 * mid) + (fold + lobe) * dp
    q = p + si * w * co * (1 + .04 * math.sin(u * 47 + co * 3)) + n * (out + .42 * width(u) * .33 * (co * co) * (.35 + .65 * (s > -.2)) + .1)
    g = .3 + .55 * ring ** .45 - .3 * mid + 3 * fold + .16 * _clouds(q, 2.2)
    return q, _mix(FLESH, g), ROUGH["flesh"]


def _plate_columns(i: int):
    if i / ROWS < .36:
        return [(-1, 1)]
    return [(-1, .08), (.08, 1)] if i % 2 else [(-1, -.36), (-.36, .4), (.4, 1)]


def plate(i: int, c0: float, c1: float, q):
    """One plate of the hood as a surface over (a, b); also where it hinges."""
    edges = np.linspace(.02, .965, ROWS + 1)
    u0, u1 = edges[i], edges[i + 1]
    um, cx = (u0 + u1) / 2, (c0 + c1) / 2
    big = min(1, max(0, (u0 - .4) / .25))
    flare = min(1, max(0, (u0 - .3) / .2))
    whole = c1 - c0 > 1.9

    def at(u, x, a=.5):
        ax = abs(x)
        p, n, d, si = frame(min(max(u, 0), 1))
        h = depth(u) * (.96 + .2 * big) + .09 + .10 * (1 - a)
        ring = (a * 3.4 + .5 * x * x + .12 * math.sin(5 * x + q[1])) % 1
        lop = (1.34 if x > 0 else .97) if u0 > .4 else (1.07 if x > 0 else .95)
        return (p + si * width(um * .5 + u * .5) * (1.03 + .27 * big) * lop * x - n * h * (1 - ax ** 2.6) - n * .2 * flare * ax ** 1.5 * (1 - ax ** 6)
                + n * (.315 * width(u0) * ax ** 3) - n * .035 * ring), ring

    def surface(a, b):
        if whole:
            x, along = 2 * b - 1, a
        else:
            s, r = 2 * a - 1, 2 * b - 1
            k = max(abs(s), abs(r), 1e-6)
            length = max((abs(s / k) ** 5 + abs(r / k) ** 5) ** .2, 1e-6)
            an = math.atan2(r, s)
            wob = (1 + .03 * math.sin(3 * an + q[0]) + .02 * math.sin(8 * an + q[1])) / length
            along, x = (s * wob + 1) / 2, cx + r * wob * (c1 - c0) / 2 * 1.13
        u = u0 + (u1 - u0) * (along * 1.06 - .2 * (1 - along)) - (.028 * abs(x) ** 3 * (1.2 - along) + .012 * math.sin(9 * x + q[0]) * (1 - along))
        v, ring = at(u, x, along)
        return v, (.1 + .75 * ring * (.45 + .55 * abs(x))) * (1 - .3 * max(0, (abs(x) - .86) / .14))

    p, n, d, si = frame(u0)
    hinge = at(u0, cx, 0)[0]
    return surface, hinge, -n


def _shell(v, g):
    return _mix(SHELL, g + .1 * _clouds(v, 1.6, 3)), ROUGH["shell"]


def _pearl(v, g):
    play = [max(0, _clouds(v, 1.0, 10 + i)) for i in range(3)]
    tint = sum((_rgb(c) * w for c, w in zip(SHEEN, play)), np.ones(3) * .6) / (.6 + sum(play))
    return _mix(PEARL, .35 + .6 * g) * tint ** .8, ROUGH["pearl"]


def _head_frame():
    fw = HEAD_WAY / np.linalg.norm(HEAD_WAY)
    si = X.dot(fw) * fw - X  # so the open eye is on the side it has in the approved drawing
    si /= np.linalg.norm(si)
    up = np.cross(si, fw)
    up = up if up[2] > 0 else -up
    return np.array(SPINE[-1]) + up * .1 + fw * .5, up, fw, si


def eye_centre() -> np.ndarray:
    """The middle of the open eye, a little below the skin of the head."""
    a, b, _ = EYES[OPEN_EYE]
    spot, normal = _head_spot(a, b)
    return spot - normal * .13


def _head_cap(a, b):
    """The blunt blind brow before its eyes are pressed in."""
    p, up, fw, si = _head_frame()
    ph, th = math.pi * .62 * a, 2 * math.pi * (b - .25)
    se = lambda v, e: math.copysign(abs(v) ** e, v)  # noqa: E731
    cx, cy = se(math.cos(th), .8), se(math.sin(th), .72)
    lump = 1 + .045 * math.sin(3 * th + 1) + .03 * math.sin(5 * th)
    s = math.sin(ph) ** .8
    ring = .5 + .5 * math.sin(2 * math.pi * (a * 3.6 + .16 * math.sin(th * 2) + .1 * cy))
    droop = max(0, cy) * s
    out = si * 1.02 * (1.2 if cx > 0 else .95) * cx * s * lump + fw * (.92 * cy * s * lump * (1 - .12 * a) - .22) + up * (.46 * (math.cos(ph) - .1) - .62 * droop ** 1.5 + .022 * ring * min(1, a * 4) + .14)
    return p + out * HEAD_SCALE, .1 + .5 * ring * (.5 + .5 * a)


@functools.lru_cache(None)
def _head_spot(a, b):
    """A point of the brow and the direction away from it."""
    p, up, fw, _ = _head_frame()
    c = _head_cap(a, b)[0]
    n = np.cross(_head_cap(a + .012, b)[0] - _head_cap(a - .012, b)[0], _head_cap(a, b + .012)[0] - _head_cap(a, b - .012)[0])
    n /= np.linalg.norm(n)
    return c, n if n.dot(c - (p - (fw * .2 + up * .3))) > 0 else -n


def head(a, b):
    v, g = _head_cap(a, b)
    colour, rough = _mix(HEAD, g), ROUGH["head"]
    for k, (ea, eb, er) in enumerate(EYES):
        c, n = _head_spot(ea, eb)
        if k == OPEN_EYE:  # a shallow pit the eye and its lids bulge out of, with a pale wet rim
            t = np.linalg.norm(v - c) / SOCKET_RADIUS
            if t < 1.9:
                v = v - n * SOCKET_RADIUS * (.45 / (1 + math.exp((t - .90) * 12)) - .16 * math.exp(-((t - 1.18) / .22) ** 2))
                wet = math.exp(-((t - 1.04) / .15) ** 2)
                colour, rough = colour * (1 - wet) + _mix(FLESH, .72) * wet, rough + (ROUGH["pearl"] - rough) * wet
                if t < .9:
                    colour = _rgb(HEAD[0]) * .7
            continue
        er *= HEAD_SCALE
        away = v - c
        turn = math.atan2(away[2], away[0])
        t = np.linalg.norm(away) / er * (1 + .10 * math.sin(2 * turn + 1.9 * k) + .06 * math.sin(3 * turn + 2.3 * k))  # no two alike, none round
        if t < 2.4:
            ball = math.sqrt(max(0, 1 - min(t, 1) ** 2)) * .5  # the dull eye sits in the pit
            v = v - n * er * (.72 / (1 + math.exp((t - 1.02) * 9)) - .13 * math.exp(-((t - 1.45) / .4) ** 2) - ball * 1.15)
            if t < .92:
                colour, rough = _mix(("#3c4a50", "#7d8c8d"), .55 + .5 * _clouds(v, 6, 5) - .5 * t ** 4), ROUGH["eye"]
            else:
                colour = colour * (1 - .5 / (1 + math.exp((t - 1.15) * 8)))
    return v, colour, rough


def _fold_centre() -> np.ndarray:
    return np.array(SPINE[-1]) + np.array((0, .04, -.96))  # the middle of the sleeper's head


@functools.lru_cache(None)
def _rim() -> np.ndarray:
    return np.array([head(1, j / 72)[0] for j in range(72)]) - _fold_centre()


def _rim_height(way: float) -> float:
    """How high the rim of the head is on the side a fold faces."""
    rim = _rim()
    flat = rim[:, :2] / np.maximum(np.linalg.norm(rim[:, :2], axis=1), 1e-6)[:, None]
    return float(rim[np.argmax(flat @ np.array((math.sin(way), -math.cos(way)))), 2] + _fold_centre()[2])


def fold_layers(k: int):
    """The two petals of soft skin of fold k + 1 as surfaces over (u down, t across), and the way it faces."""
    rs = np.random.RandomState(3)
    all_ = [[(2 * math.pi * (i + .5 * lay) / FOLDS + rs.uniform(-.03, .03), rs.uniform(.94, 1.06), rs.rand() * 6.28, rs.rand()) for i in range(FOLDS)] for lay in range(2)]
    centre, sector = _fold_centre(), 2 * math.pi / FOLDS

    def layer(lay):
        a0, long, ph, _ = all_[lay][k]

        top = min(.72, _rim_height(a0) - centre[2] + .16)  # begins just inside the rim, so nothing swings up over the face
        skip = (.72 - top) / (1.72 * long)

        def surface(u, t):
            u, x = skip + (1 - skip) * u, 2 * t - 1
            tip = max(0, (u - PLEAT_ROUND) / (1 - PLEAT_ROUND))
            half = sector * (.56 - .06 * lay) * (1 - .06 * u * u) * math.sqrt(max(0, 1 - tip * tip))  # soft tongues with round ends, side by side
            a = a0 + half * x + .12 * math.sin(u * 2.6 + ph) * u
            soft = math.sqrt(max(0, 1 - x * x))
            wrinkle = math.sin(u * 21 + ph + 1.5 * x) * u * (1 - u)
            r = .845 + .12 * math.sin(math.pi * min(1, u * .9 + .08)) - .33 * u ** 2.6 - .035 * lay + (.12 - .02 * lay) * soft * (1 - .3 * tip) + .012 * wrinkle
            square = 1 / max(abs(math.sin(a)) ** 6 + abs(math.cos(a)) ** 6, 1e-6) ** (1 / 6)  # hugs the block head
            r *= .55 + .45 * square * .97
            z = .72 - (1.72 + .06 * math.sin(ph)) * u * long
            return centre + np.array((math.sin(a) * r, -math.cos(a) * r, z)), .30 + .55 * soft + .3 * wrinkle - .25 * (1 - u) ** 3
        return surface, np.array((math.sin(a0), -math.cos(a0), 0))
    return layer(0), layer(1)


def _fold_hinge(layer) -> np.ndarray:
    """Where a fold comes out from under the rim of the head: hinged here it lifts without rising over the face."""
    surface, outward = layer
    height = _rim_height(math.atan2(outward[0], -outward[1]))
    return min((surface(u, .5)[0] for u in np.linspace(.03, .6, 58)), key=lambda p: abs(p[2] - height))


# ---- meshes: verts, faces, uvs per corner, colour and roughness per vert
class Mesh:
    def __init__(self):
        self.v, self.f, self.uv, self.c, self.r = [], [], [], [], []

    def grid(self, rows, cols, point, rect, closed=False, flip=False, split=False):
        """point(i, j) -> (xyz, colour, rough); rect = (u0, v0, u1, v1) in studs. Returns the index of vert (i, j).
        split: triangles with one fixed diagonal, so the two sides of a thin sheet never cross."""
        base, wide = len(self.v), cols if closed else cols
        for i in range(rows):
            for j in range(wide):
                p, c, r = point(i, j)
                self.v.append(tuple(p)), self.c.append(tuple(c)), self.r.append(r)
        n = cols if closed else cols - 1
        uv = lambda i, j: (rect[0] + (rect[2] - rect[0]) * i / (rows - 1), rect[1] + (rect[3] - rect[1]) * j / n)  # noqa: E731
        for i in range(rows - 1):
            for j in range(n):
                quad = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
                for face in ((quad[:3], [quad[0], *quad[2:]]) if split else (quad,)):
                    face = face[::-1] if flip else face
                    self.f.append(tuple(base + a * wide + b % wide for a, b in face))
                    self.uv.append([uv(a, b) for a, b in face])
        return lambda i, j: base + i * wide + j % wide

    def fan(self, ring, tip, colour, rough, rect):
        k = len(self.v)
        self.v.append(tuple(tip)), self.c.append(tuple(colour)), self.r.append(rough)
        m = len(ring)
        spot = lambda j: (rect[0] + rect[2] * (1 + math.cos(6.283 * j / m)), rect[1] + rect[2] * (1 + math.sin(6.283 * j / m)))  # noqa: E731
        for j in range(m):
            self.f.append((ring[j], ring[(j + 1) % m], k))
            self.uv.append([spot(j), spot(j + 1), (rect[0] + rect[2], rect[1] + rect[2])])


SHARP = lambda name: 52 if name.startswith("Plate") else 45 if name.startswith(("Grip", "Spare")) else 78  # noqa: E731  degrees: rims of plates and the tight elbows stay crisp
GAP = 60.0  # studs between the UV islands of one piece; the packer closes it


def slab(m: Mesh, surface, na, nb, thick, size, at=0.0, outward=None):
    """A plate: shell outside, pearl inside and on the rim."""
    e = 1e-3
    cache = {}

    def pn(i, j):
        if (i, j) not in cache:
            a, b = i / (na - 1), j / (nb - 1)
            a_, b_ = min(max(a, .02), .98), min(max(b, .02), .98)
            n = np.cross(surface(a_ + e, b_)[0] - surface(a_ - e, b_)[0], surface(a_, b_ + e)[0] - surface(a_, b_ - e)[0])
            n /= max(np.linalg.norm(n), 1e-9)
            cache[i, j] = (*surface(a, b), n)
        return cache[i, j]

    mid = pn(na // 2, nb // 2)
    sign = 1 if mid[2].dot(outward) > 0 else -1
    la, lb = size

    def front(i, j):
        v, g, n = pn(i, j)
        return (v + sign * n * thick / 2, *_shell(v, g))

    def back(i, j):
        v, g, n = pn(i, j)
        return (v - sign * n * thick / 2, *_pearl(v, g))

    f = m.grid(na, nb, front, (at, 0, at + la, lb), flip=sign > 0)
    k = m.grid(na, nb, back, (at + GAP, 0, at + GAP + la, lb), flip=sign < 0)
    edge = [(i, 0) for i in range(na)] + [(na - 1, j) for j in range(1, nb)] + [(i, nb - 1) for i in range(na - 2, -1, -1)] + [(0, j) for j in range(nb - 2, 0, -1)]
    around = 2 * (la + lb)
    for s, (p, q) in enumerate(zip(edge, edge[1:] + edge[:1])):
        quad = [f(*p), k(*p), k(*q), f(*q)]
        u, w = around * s / len(edge), around * (s + 1) / len(edge)
        uv = [(at + GAP * 2 + u, 0), (at + GAP * 2 + u, thick), (at + GAP * 2 + w, thick), (at + GAP * 2 + w, 0)]
        m.f.append(tuple(quad if sign > 0 else quad[::-1])), m.uv.append(uv if sign > 0 else uv[::-1])


def tube(m: Mesh, point, radius, axis, s0, s1, rows, segs, length, girth, dome0=True, dome1=True, at=0.0, flip=False):
    """A limb piece from s0 to s1 with rounded ends that sit inside its neighbours, so a bent joint shows no gap."""
    stops = [(s, 1.0, 0.0) for s in np.linspace(s0, s1, rows)]
    if dome0:
        stops.insert(0, (s0, .72, -.45))
    if dome1:
        stops.append((s1, .72, .45))

    def at_(i, j):
        s, k, push = stops[i]
        p, c, r = point(s, j / segs)
        mid = axis(s)
        return mid[0] + (np.asarray(p) - mid[0]) * k + mid[1] * push * radius(s), c, r

    g = m.grid(len(stops), segs, at_, (at, 0, at + length, girth), closed=True, flip=flip)
    for i, push in ((0, -.7 if dome0 else 0), (len(stops) - 1, .7 if dome1 else 0)):
        s = stops[i][0]
        ring = [g(i, j) for j in range(segs)]
        ring = ring[::-1] if (i == 0) != flip else ring
        _, c, r = point(s, .25)
        spread = min(.18, girth / 8)
        m.fan(ring, axis(s)[0] + axis(s)[1] * push * radius(s), c, r, (at + GAP * (3 if i == 0 else 4), 0, spread))


class Limb:
    """A tapering tube along a curve, with a frame that never twists."""

    def __init__(self, path, radii, flat=1.0, kind="arm"):
        self.q = _spline([tuple(p) + (r,) for p, r in zip(path, radii)], 30)
        # bends as wide as the limb is thick: tighter ones fold the skin through itself
        run = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(self.q[:, :3], axis=0), axis=1))))
        near = np.exp(-((run[:, None] - run[None]) / (self.q[:, 3:] * 1.1)) ** 2 / 2)
        near *= np.minimum(run, run[-1] - run)[:, None] >= np.abs(run[:, None] - run[None]) - 1e-9  # even on both sides, so the ends stay put
        self.q[:, :3] = near @ self.q[:, :3] / near.sum(1)[:, None]
        t = np.gradient(self.q[:, :3], axis=0)
        self.t = t / np.linalg.norm(t, axis=1)[:, None]
        a = np.array((.45, 1.0, 0))
        self.a = []
        for d in self.t:
            a = a - d * a.dot(d)
            a = a / np.linalg.norm(a)
            self.a.append(a)
        self.flat, self.kind = flat, kind
        self.length = float(np.linalg.norm(np.diff(self.q[:, :3], axis=0), axis=1).sum())

    def _at(self, s):
        """Middle, radius, direction and side at a share s of the length, blended between the samples: steps would show as rings."""
        f = min(max(s, 0), 1) * (len(self.q) - 1)
        i = min(int(f), len(self.q) - 2)
        q, t, a = ((1 - f + i) * v[i] + (f - i) * v[i + 1] for v in (self.q, self.t, self.a))
        t = t / np.linalg.norm(t)
        a = a - t * a.dot(t)
        return q[:3], float(q[3]), t, a / np.linalg.norm(a)

    def axis(self, s):
        middle, _, t, _ = self._at(s)
        return middle, t

    def radius(self, s):
        return self._at(s)[1]

    def point(self, s, t):
        middle, r, d, a = self._at(s)
        an = 2 * math.pi * t
        out = a * math.cos(an) + np.cross(d, a) * math.sin(an) * self.flat
        if self.kind == "arm":
            c = _mix(ARM, .66 - .16 * math.sin(an + .6))
            soft = max(0, 1 - s / .16)  # the first part is still body
            c = c * (1 - soft) + _mix(FLESH, .75) * soft
            return middle + out * r, c, ROUGH["arm"]
        step = (s * 13) % 1
        return middle + out * r * (.95 + .13 * step), _mix(NAIL, .3 + .7 * step), ROUGH["nail"]


def crooked(path, radius) -> Limb:
    """A long thin leg with one bend too many: thick at the joints, thin between them."""
    path = [np.array(q, float) - np.array((0, 0, LEG_DROP)) for q in path]
    pts = []
    for a, b in zip(path[:-1], path[1:]):
        pts += [a, a + (b - a) * .12, a + (b - a) * .5, a + (b - a) * .88]
    pts.append(path[-1])
    n = len(pts)
    return Limb(pts, [radius * (1.25 if i % 4 == 0 else .8 if i % 4 == 2 else .95) * (1 - .55 * i / (n - 1)) for i in range(n)], .8, "nail")


# ---- the pieces
def pieces() -> list[dict]:
    """[{name, parent, pivot, low: Mesh, high: Mesh, share: name | None}] in building axes."""
    out: list[dict] = []

    def add(name, parent, pivot, draw, share=None, extra=None):
        low, high = Mesh(), Mesh()
        draw(low, False)
        if share is None:
            draw(high, True)
        out.append({"name": name, "parent": parent, "pivot": np.asarray(pivot, float), "low": low, "high": high, "share": share, "along": extra})

    rs = np.random.RandomState(21)
    plates = {}
    for i in range(ROWS):
        for c0, c1 in _plate_columns(i):
            q = rs.rand(4) * 6.28
            for _ in range(5):
                rs.rand()  # keeps the seeds of the approved drawing
            plates[i, c0, c1] = plate(i, c0, c1, q)

    def body(name, u0, u1):
        over = .02
        a, b = max(0, u0 - (over if u0 else 0)), min(1, u1 + (over if u1 < 1 else 0))

        def draw(m, fine):
            mid = (u0 + u1) / 2
            axis = lambda u: (frame(u)[0] + frame(u)[1] * .1, frame(u)[2])  # noqa: E731
            girth = 2 * math.pi * math.sqrt((width(mid) ** 2 + depth(mid) ** 2) / 2)
            tube(m, flesh, lambda u: depth(u) * .6, axis, a, b, 100 if fine else (7 if name in SOFT else 4), 110 if fine else 11, (u1 - u0) * 11.6, girth, u0 > 0, u1 < 1, flip=True)
            at = GAP * 6
            if name == "TailEnd":
                p, n, d, si = frame(.03)
                for s_, an, ln in ((0, 0, .62), (1, .55, .6), (-1, -.55, .6), (1, 1.0, .42), (-1, -1.0, .42)):
                    way = -d * math.cos(an) + si * math.sin(an)
                    fan_plate(m, fine, p + way * ln * .6 - n * (.05 + .02 * abs(an)), -n + np.array((0, 0, .1)), way, ln, ln * .42, at)
                    at += GAP * 4
            for (i, c0, c1), (surface, hinge, outward) in plates.items():
                if i < FIXED_ROWS and (name == "TailEnd") == (i == 0) and name in ("TailEnd", "Tail"):
                    w = width(.1 * (i + 1)) * 2
                    slab(m, surface, 40 if fine else 3, 60 if fine else 6, .07, (1.4, w), at, outward)
                    at += GAP * 4
            if name == "Neck":  # a soft collar, so no gap shows behind the folds
                centre = _fold_centre()
                for h, (z, r, thick) in enumerate(((.60, .80, .23), (.90, .72, .28), (1.2, .6, .3))):
                    path = [centre + np.array((r * math.sin(w), -r * math.cos(w) * (1 if math.cos(w) < 0 else .55) + .1 * h, z + .05 * math.sin(3 * w + h))) for w in np.linspace(math.pi * .3, math.pi * 1.7, 9)]
                    roll = Limb(path, [thick] * 9, 1, "roll")
                    skin = lambda s, t, roll=roll: (_roll_point(roll, s, t), _mix(FLESH, .62 + .2 * _clouds(roll.axis(s)[0], 3)), ROUGH["flesh"])  # noqa: E731
                    tube(m, skin, roll.radius, roll.axis, 0, 1, 60 if fine else 6, 24 if fine else 4, 3.4, 1.4, at=at)
                    at += GAP * 6

        joint = u0 if name in ("Neck", "Crown") else u1 if name in ("Tail", "TailEnd") else (u0 + u1) / 2
        add(name, SEGMENT_PARENT[name], frame(joint)[0], draw)

    for seg in ("Trunk", "Tail", "TailEnd", "Neck", "Crown"):
        body(*next(s for s in SEGMENTS if s[0] == seg))

    for (i, c0, c1), (surface, hinge, outward) in plates.items():
        if i >= FIXED_ROWS:
            um = np.linspace(.02, .965, ROWS + 1)[i]
            size = (1.55, width(um + .06) * 1.3 * (c1 - c0))
            side = "" if c1 - c0 > 1.9 else "Mid" if c0 < 0 < c1 and i % 2 == 0 else "Left" if (c0 + c1) < 0 else "Right"
            add(f"Plate{i - 1}{side}", next(n for n, a, b in SEGMENTS if a <= um <= b), hinge,
                lambda m, fine, surface=surface, size=size, outward=outward, wide=(c1 - c0): slab(m, surface, 80 if fine else 4, 110 if fine else 8, .075, size, 0, outward))

    hp, up, fw, si = _head_frame()

    def draw_head(m, fine):
        na, nb = (150, 230) if fine else (9, 20)
        spread = lambda i: max((i / (na - 1)), .004)  # noqa: E731
        m.grid(na, nb, lambda i, j: head(spread(i), j / nb), (0, 0, 2.0, 4.6), closed=True, flip=True)
        # the closed underside
        rim = [head(1, j / nb)[0] for j in range(nb)]
        ring = list(range(len(m.v) - nb, len(m.v)))
        m.fan(ring[::-1], np.mean(rim, axis=0) + up * .12, _rgb(FLESH[0]), ROUGH["flesh"], (GAP * 3, 0, .5))

    add("Head", "Crown", hp - fw * .35, draw_head)

    # the soft folds, each hinged at the rim of the head; the inner layer goes with the outer one
    def draw_fold(m, fine, layers):
        for lay, (surface, outward) in enumerate(layers):
            na, nb = (72, 40) if fine else (len(PLEAT_ROWS), 4 if lay else 5)

            def normal(u, t, surface=surface, outward=outward, turn=[0.0]):  # noqa: B006, the true one: the tips curl, so a fixed direction would turn them inside out
                def raw(u, t):
                    u, t = min(max(u, .02), .98), min(max(t, .02), .98)
                    q = np.cross(surface(u + .02, t)[0] - surface(u - .02, t)[0], surface(u, t + .02)[0] - surface(u, t - .02)[0])
                    return q / max(float(np.linalg.norm(q)), 1e-9)
                if not turn[0]:
                    turn[0] = 1.0 if raw(.4, .5).dot(outward) > 0 else -1.0
                return raw(u, t) * turn[0]

            for face, sign in enumerate((1, -1)):
                def point(i, j, surface=surface, outward=outward, sign=sign):
                    u, t = i / (na - 1) if fine else PLEAT_ROWS[i], j / (nb - 1)
                    v, g = surface(u, t)
                    return v + normal(u, t) * sign * .05 * (1 - (2 * t - 1) ** 2) * (1 - u ** 8), _mix(FLESH, g if sign > 0 else g * .55), ROUGH["flesh"]
                m.grid(na, nb, point, (GAP * (lay * 2 + face), 0, GAP * (lay * 2 + face) + (1.8 if sign > 0 else 1.0), .75 if sign > 0 else .42), flip=sign > 0, split=True)

    for k in range(FOLDS):
        layers = fold_layers(k)
        add(f"Fold{k + 1}", "Head", _fold_hinge(layers[0]), lambda m, fine, layers=layers: draw_fold(m, fine, layers))

    # the open eye and its lids
    middle = eye_centre()

    def draw_eye(m, fine):
        rows, cols = (60, 90) if fine else (7, 12)

        def point(i, j):
            th, a = math.pi * i / (rows - 1), 2 * math.pi * j / cols
            v = np.array((math.sin(th) * math.cos(a), -math.cos(th), math.sin(th) * math.sin(a)))
            slit = v[1] < 0 and abs(v[2]) < .62 and abs(v[0]) < .17 * math.sqrt(1 - (v[2] / .62) ** 2)
            iris = np.clip((-v[1] - .74) / .06, 0, 1)
            streak = .5 + .5 * math.sin(a * 23 + 3 * math.sin(a * 5))
            colour = np.array((.86, .84, .76)) * (1 - iris) + np.array((.66, .70, .64)) * (.8 + .35 * streak) * iris
            return middle + v * EYE_RADIUS, np.array((.03, .04, .05)) if slit else colour, ROUGH["pearl"]
        m.grid(rows, cols, point, (0, 0, .9, 1.6), closed=True, flip=True)

    def draw_lid(m, fine, edge, hidden):
        rows, cols = (50, 50) if fine else (7, 6)

        def point(i, j):
            th, t = math.pi * i / (rows - 1), j / (cols - 1)
            b = math.radians(edge + (hidden - edge) * max(0, (t - .1) / .9))  # the first strip is the thick rim, turned in to the eye
            r = LID_RADIUS if t >= .1 else EYE_RADIUS + .008 + (LID_RADIUS - EYE_RADIUS - .008) * t / .1
            v = np.array((math.cos(th), -math.sin(th) * math.cos(b), math.sin(th) * math.sin(b)))
            crease = .5 + .5 * math.sin(t * 16 + .5 * math.cos(th * 3))
            return middle + v * r, _mix(HEAD, .25 + .5 * crease * (1 - t)), ROUGH["head"]
        m.grid(rows, cols, point, (0, 0, .8, .55), flip=edge > hidden)

    add("Eye", "Head", middle, draw_eye)
    for name, (edge, hidden) in LID_REST.items():
        edge, hidden = (edge, hidden) if name == "LidUpper" else (hidden, edge)
        add(name, "Head", middle, lambda m, fine, edge=edge, hidden=hidden: draw_lid(m, fine, edge, hidden))

    # the legs that hold the sleeper up, bent at the outer elbow, and the spare ones above
    def leg(name, path, radius, like, split):
        limb = crooked(path, radius)
        foot = np.array(path[0]) - np.array((0, 0, LEG_DROP))
        elbow = np.array(path[2]) - np.array((0, 0, LEG_DROP))
        share = None if name == like else like
        parent = nearest_segment(foot)
        if not split:
            add(name, parent, foot, lambda m, fine: tube(m, limb.point, limb.radius, limb.axis, 0, 1, 120 if fine else 13, 14 if fine else 4, 4.2, .9, False, True), share)
            return
        bend = min(range(1, 100), key=lambda i: np.linalg.norm(limb.axis(i / 100)[0] - elbow)) / 100
        add(name, parent, foot, lambda m, fine: tube(m, limb.point, limb.radius, limb.axis, 0, bend, 80 if fine else 7, 14 if fine else 4, 2.2, .9, False, True), share)
        add(name + "Tip", name, elbow, lambda m, fine: tube(m, limb.point, limb.radius, limb.axis, bend, 1, 80 if fine else 7, 14 if fine else 4, 3.0, .8, True, True), share and share + "Tip")

    for s, side in ((1, "Right"), (-1, "Left")):
        for row, (z, reach, drop) in enumerate(GRIPS, 1):
            leg(f"Grip{row}{side}", ((s * .55, 1.0, z + .25), (s * 1.45, 1.15, z + .75), (s * 2.2, .35, z + .35), (s * 2.12, -.62, z + .1), (s * 1.25, -.82, z + .05), (s * reach, -.66, z + drop)), .135, "Grip1Right", True)
        leg("Grip4" + side, ((s * .5, 1.2, 1.7), (s * 1.5, 1.5, 2.2), (s * 2.0, .5, 1.5), (s * 1.35, -.6, 1.55), (s * .55, -.68, 1.35)), .13, "Grip4Right", True)
    for name, (z, s, out_) in SPARES.items():
        leg(name, ((s * .8, 1.7, z), (s * 2.0 * out_, 1.9, z + 1.1), (s * 2.7 * out_, 1.0, z + .5), (s * 2.45 * out_, .2, z - .5), (s * 1.75 * out_, 0, z - .9)), .15, "Spare1Right", False)

    for name, path in ARMS.items():
        path = [np.array(q) - np.array((0, 0, LEG_DROP)) for q in path]
        n, r, count = len(path), ARM_RADIUS, ARM_PIECES
        first, second = path[0], path[1]
        root = first - (second - first) * .35  # sunk into the body, wide at the foot, so it grows out of the flesh
        limb = Limb((root, *path), [r * 2.0, r * 1.35, *(r * (1 - .62 * (i / (n - 1)) ** .9) for i in range(1, n))], 1, "arm")
        stops = np.linspace(0, 1, count + 1)
        for k in range(count):
            a, b = stops[k], stops[k + 1]
            pivot = limb.axis(a)[0]
            add(f"{name}{k + 1}", f"{name}{k}" if k else nearest_segment(first), pivot,
                lambda m, fine, limb=limb, a=a, b=b, k=k: tube(m, limb.point, limb.radius, limb.axis, a, b, 50 if fine else (7 if k == 0 else 4 if k == 1 else 3), 28 if fine else 6, limb.length / count,
                                                               2 * math.pi * max(limb.radius((a + b) / 2), .12), k > 0, True),
                None if name == "ArmRight" or k < 2 else f"ArmRight{k + 1}", limb.axis(b)[0] - pivot)
    return out


def swells(parts: list[dict]) -> tuple[dict, dict]:
    """The bones that push the skin out: three per row of plates, just under the surface of the soft pieces.
    Returns {bone: (point, parent)} and {piece: {bone: weight per light vertex}}, all in building axes."""
    skin = {p["name"]: np.array(p["low"].v) for p in parts if p["name"] in SOFT}
    everything = np.concatenate(list(skin.values()))
    rows = {}
    for row in SWELL_ROWS:
        on = [p for p in parts if p["name"].startswith(f"Plate{row}")]
        middle = np.mean([(np.min(p["low"].v, 0) + np.max(p["low"].v, 0)) / 2 for p in on], 0)
        near = everything[np.linalg.norm((everything - middle)[:, 1:], axis=1) < 1.5]
        rows[row] = (on[0]["parent"], near.mean(0), middle)
    order = sorted(rows, reverse=True)
    bones, weights = {}, {name: {} for name in skin}
    for k, row in enumerate(order):
        parent, centre, plate_middle = rows[row]
        along = rows[order[min(len(order) - 1, k + 1)]][1] - rows[order[max(0, k - 1)]][1]
        along /= np.linalg.norm(along)
        under = (centre - plate_middle) * (0, 1, 1)
        under -= along * under.dot(along)
        under /= np.linalg.norm(under)
        for side, way in (("Right", -X), ("Left", X), ("Under", under)):  # the root's own right, see the head of this file
            name = f"Swell{row}{side}"
            bones[name] = (centre + way, parent)
            for piece, v in skin.items():
                v = v - centre
                out = v - np.outer(v @ along, along)
                far = np.linalg.norm(out, axis=1) + 1e-6
                w = np.exp(-((v @ along) / .5) ** 2) * np.exp(-np.maximum(0, far - 1.3) ** 2 / .1) * np.clip(out @ way / far, 0, 1) ** .8
                if w.max() > .02:
                    weights[piece][name] = w
    for piece, groups in weights.items():  # Roblox reads four bones per vertex: the three strongest swells and the piece's own bone
        spread = np.array(list(groups.values()))
        spread = np.where(np.argsort(np.argsort(-spread, axis=0), axis=0) < 3, spread, 0)
        weights[piece] = {name: w for name, w in zip(groups, spread) if w.max() > .02}
    return bones, weights


def _roll_point(roll: Limb, s, t):
    middle, r, d, a = roll._at(s)
    an = 2 * math.pi * t
    return middle + (a * math.cos(an) + np.cross(d, a) * math.sin(an)) * r


def fan_plate(m: Mesh, fine, centre, up, along, length, wide, at):
    up, along = np.asarray(up, float) / np.linalg.norm(up), np.asarray(along, float)
    along = along - up * along.dot(up)
    along /= np.linalg.norm(along)
    side = np.cross(up, along)

    def surface(a, b):
        x, y = 2 * b - 1, a
        w = wide * (.35 + .65 * math.sin(math.pi * min(.5, .1 + y * .55))) * (1 - .45 * max(0, y - .7) / .3)
        ring = (y * 3 + .3 * x * x) % 1
        return centre + along * length * (y - .4) * (1 - .12 * x * x) + side * w * x + up * (.12 * length * (1 - x * x) + .015 * ring), .1 + .7 * ring

    slab(m, surface, 24 if fine else 3, 24 if fine else 3, .05, (length, wide * 2), at, up)


# ---- Blender: bake and export
def _object(bpy, name, mesh: Mesh, shift, uv=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(np.asarray(v) + shift) for v in mesh.v], [], mesh.f)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if uv:
        layer = me.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", np.array([c for face in mesh.uv for c in face], np.float32).ravel())
    col = me.attributes.new("tone", "FLOAT_COLOR", "POINT")
    rgb = np.array(mesh.c)
    col.data.foreach_set("color", np.c_[np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4), np.ones(len(rgb))].astype(np.float32).ravel())
    rough = me.attributes.new("rough", "FLOAT", "POINT")
    rough.data.foreach_set("value", np.array(mesh.r, np.float32))
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return ob


def _paint_material(bpy, image):
    mat = bpy.data.materials.new("fine")
    mat.use_nodes = True
    n, k = mat.node_tree.nodes, mat.node_tree.links
    n.clear()
    out, emit, tone, rough = (n.new(t) for t in ("ShaderNodeOutputMaterial", "ShaderNodeEmission", "ShaderNodeAttribute", "ShaderNodeAttribute"))
    tone.attribute_name, rough.attribute_name = "tone", "rough"
    diffuse, noise, bump, where = (n.new(t) for t in ("ShaderNodeBsdfDiffuse", "ShaderNodeTexNoise", "ShaderNodeBump", "ShaderNodeTexCoord"))
    noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = 9, 5
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = .5, .03
    k.new(where.outputs["Object"], noise.inputs["Vector"]), k.new(noise.outputs["Fac"], bump.inputs["Height"]), k.new(bump.outputs[0], diffuse.inputs["Normal"])
    return mat, {"Color": lambda: (k.new(tone.outputs["Color"], emit.inputs[0]), k.new(emit.outputs[0], out.inputs[0])),
                 "Roughness": lambda: (k.new(rough.outputs["Fac"], emit.inputs[0]), k.new(emit.outputs[0], out.inputs[0])),
                 "Normal": lambda: k.new(diffuse.outputs[0], out.inputs[0])}


def _skin(bpy, ob, pivot, groups):
    """Gives a soft piece its Swell bones; whatever they leave over stays with the bone named after the piece."""
    piece = ob.name.removeprefix(f"{NAME}_")
    armature = bpy.data.armatures.new(f"{piece}Rig")
    rig = bpy.data.objects.new(f"{piece}Rig", armature)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    base = armature.edit_bones.new(piece)
    base.head, base.tail = tuple(pivot), tuple(pivot + np.array((0, 0, .5)))
    for name, (spot, _) in groups.items():
        bone = armature.edit_bones.new(name)
        bone.head, bone.tail, bone.parent = tuple(spot), tuple(spot + np.array((0, 0, .3))), base
    bpy.ops.object.mode_set(mode="OBJECT")
    names = [*groups, piece]
    spread = np.array([w for _, w in groups.values()] or np.zeros((0, len(ob.data.vertices))))
    spread = spread / np.maximum(1, spread.sum(axis=0))
    spread[spread < .01] = 0
    for name, w in zip(names, [*spread, 1 - spread.sum(axis=0)]):
        group = ob.vertex_groups.new(name=name)
        for i in np.flatnonzero(w > 1e-6):
            group.add([int(i)], float(w[i]), "REPLACE")
    ob.parent = rig
    ob.modifiers.new("Skin", "ARMATURE").object = rig
    return rig


def build(folder: Path) -> dict:
    import bpy
    from PIL import Image

    from game_light import lift

    folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 4
    parts = pieces()
    own = [p for p in parts if p["share"] is None]
    shift = {p["name"]: np.array((i % 8 * 14.0, i // 8 * 14.0, 0)) for i, p in enumerate(own)}  # apart, so no ray meets a neighbour

    lows, highs = [], []
    for p in own:
        low = _object(bpy, p["name"], p["low"], shift[p["name"]])
        p["count"] = len(low.data.loops)
        lows.append(low), highs.append(_object(bpy, p["name"] + "_fine", p["high"], shift[p["name"]], uv=False))

    # one texture sheet: every island keeps its real size, the packer places them
    bpy.ops.object.select_all(action="DESELECT")
    for ob in lows:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = lows[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin_method="FRACTION", margin=.0035, shape_method="AABB")
    bpy.ops.object.mode_set(mode="OBJECT")
    sheet = {}
    for ob in lows:
        flat = np.empty(len(ob.data.loops) * 2, np.float32)
        ob.data.uv_layers[0].data.foreach_get("uv", flat)
        sheet[ob.name] = flat
        ob.data.set_sharp_from_angle(angle=math.radians(SHARP(ob.name)))

    image = bpy.data.images.new("bake", MAP_SIZE * SUPER, MAP_SIZE * SUPER, float_buffer=False)
    plain = bpy.data.materials.new("light")
    plain.use_nodes = True
    node = plain.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    plain.node_tree.nodes.active = node
    for ob in lows:
        ob.data.materials.append(plain)
    fine, wire = _paint_material(bpy, image)
    for ob in highs:
        ob.data.materials.append(fine)
    thin = [ob.name.removeprefix(f"{NAME}_").startswith(THIN) for ob in lows]
    joined = []
    for group in ([ob for ob, t in zip(obs, thin) if t == limbs] for limbs in (False, True) for obs in (highs, lows)):
        copies = []
        for ob in group:
            c = ob.copy()
            c.data = ob.data.copy()
            scene.collection.objects.link(c)
            copies.append(c)
        bpy.ops.object.select_all(action="DESELECT")
        for c in copies:
            c.select_set(True)
        bpy.context.view_layer.objects.active = copies[0]
        bpy.ops.object.join()
        joined.append(copies[0])
    for ob in lows + highs:
        ob.hide_render = True
    for channel, kind in (("Color", "EMIT"), ("Roughness", "EMIT"), ("Normal", "NORMAL")):
        wire[channel]()
        image.colorspace_settings.name = "sRGB" if channel == "Color" else "Non-Color"
        for fine_one, light_one, cage in ((joined[0], joined[1], CAGE), (joined[2], joined[3], CAGE_THIN)):
            bpy.ops.object.select_all(action="DESELECT")
            fine_one.select_set(True), light_one.select_set(True)
            bpy.context.view_layer.objects.active = light_one
            bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=cage, max_ray_distance=cage * 2.6, margin=10, use_clear=cage == CAGE)
        px = np.empty(image.size[0] * image.size[1] * 4, np.float32)
        image.pixels.foreach_get(px)
        px = (np.clip(px.reshape(image.size[1], image.size[0], 4)[::-1, :, :3], 0, 1) * 255 + .5).astype(np.uint8)
        small = Image.fromarray(px).resize((MAP_SIZE, MAP_SIZE), Image.LANCZOS)
        if channel == "Color":
            small.save(folder / f"{NAME}_ColorStudio.png")
            small = Image.fromarray(lift(np.asarray(small), np.zeros((MAP_SIZE, MAP_SIZE), np.uint8), .55))
        small.convert("L" if channel == "Roughness" else "RGB").save(folder / f"{NAME}_{channel}.png")

    # the light pieces in place, sharing the sheet
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    mat = bpy.data.materials.new(NAME)
    mat.use_nodes = True
    n, k = mat.node_tree.nodes, mat.node_tree.links
    shader = n["Principled BSDF"]
    for channel, socket in (("Color", "Base Color"), ("Roughness", "Roughness"), ("Normal", None)):
        tex = n.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(folder / f"{NAME}_{channel}.png"))
        if channel != "Color":
            tex.image.colorspace_settings.name = "Non-Color"
        if socket:
            k.new(tex.outputs[0], shader.inputs[socket])
        else:
            bend = n.new("ShaderNodeNormalMap")
            k.new(tex.outputs[0], bend.inputs["Color"]), k.new(bend.outputs[0], shader.inputs["Normal"])
    listing, total = {}, 0
    turn = lambda v: [round(float(-v[0]), 4), round(float(v[2]), 4), round(float(v[1]), 4)]  # noqa: E731  building axes -> the root's own axes
    for p in parts:
        ob = _object(bpy, f"{NAME}_{p['name']}", p["low"], np.zeros(3))
        ob.data.uv_layers[0].data.foreach_set("uv", sheet[p["share"] or p["name"]])
        ob.data.set_sharp_from_angle(angle=math.radians(SHARP(p['name'])))
        for extra in ("tone", "rough"):
            ob.data.attributes.remove(ob.data.attributes[extra])
        ob.data.materials.append(mat)
        v = np.array(p["low"].v)
        tris = sum(len(f) - 2 for f in p["low"].f)
        total += tris
        centre = (v.min(0) + v.max(0)) / 2
        size = v.max(0) - v.min(0)
        listing[p["name"]] = {"mesh": ob.name, "parent": p["parent"], "size": [round(float(size[i]), 4) for i in (0, 2, 1)], "pivot": turn(p["pivot"] - ROOT),
                              "centre": turn(centre - ROOT), "triangles": tris, **({"along": turn(p["along"])} if p["along"] is not None else {})}
    bones, weights = swells(parts)
    data = {"about": "Studs, Roblox axes, measured from the sleeper's HumanoidRootPart (forward = -Z, unrotated at rest). pivot = joint, centre = middle of the MeshPart, "
                     "along = joint to the next joint. A MeshPart sits at rest at CFrame.new(centre) * CFrame.Angles(0, math.pi, 0). bones = skin bones inside the soft pieces, "
                     "each present in every piece listed under `in`.",
            "rootAboveGround": float(ROOT[2]), "triangles": total, "pieces": len(parts), "parts": listing,
            "bones": {name: {"parent": parent, "pivot": turn(spot - ROOT), "in": [piece for piece in weights if name in weights[piece]]} for name, (spot, parent) in bones.items()}}
    (folder / f"{NAME}.json").write_text(json.dumps(data, indent=1))

    def export(objects, file):
        bpy.ops.object.select_all(action="DESELECT")
        for ob in objects:
            ob.select_set(True)
        bpy.ops.export_scene.fbx(filepath=str(folder / file), use_selection=True, object_types={"MESH", "ARMATURE"}, mesh_smooth_type="FACE", bake_space_transform=True,
                                 add_leaf_bones=False, path_mode="COPY", embed_textures=True, global_scale=STUDIO_SCALE)

    export([ob for ob in bpy.data.objects if ob.name.removeprefix(f"{NAME}_") not in SOFT], f"{NAME}.fbx")
    for piece, groups in weights.items():
        ob = bpy.data.objects[f"{NAME}_{piece}"]
        rig = _skin(bpy, ob, next(p["pivot"] for p in parts if p["name"] == piece), {name: (bones[name][0], w) for name, w in groups.items()})
        export([ob, rig], f"{NAME}_{piece}.fbx")
    bpy.ops.wm.save_as_mainfile(filepath=str(folder / f"{NAME}.blend"))
    return data


if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["pieces"], "pieces", made["triangles"], "triangles")
