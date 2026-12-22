"""Builds the FieldKeeper: light mesh pieces, one shared 1024 texture set and the joint list for the animations.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: bpy (Blender as a module), numpy, Pillow, ../items/game_light.py (lift). Public API: pieces(), command line.
Usage: python field_keeper.py <out-dir>   writes FieldKeeper.fbx, FieldKeeper.json and FieldKeeper_<Map>.png
Building axes: X right, Y back, Z up, feet of the sleeper at Z = SLEEPER_LIFT. The JSON uses Roblox axes, measured from
the sleeper's HumanoidRootPart (forward = -Z).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent.parent / "items"))

NAME = "FieldKeeper"
MAP_SIZE = 1024
SUPER = 2  # baked larger, then shrunk
SLEEPER_LIFT = 0.32  # the creature holds its sleeper a little off the ground
ROOT = np.array((0, 0, 3 + SLEEPER_LIFT))  # the sleeper's HumanoidRootPart
CAGE = 0.22  # studs the bake rays start outside the light mesh
STUDIO_SCALE = 0.01  # Studio reads one FBX unit as 100 studs

# the spine from the tail end up over the sleeper, and the body's half width and half depth along it
SPINE = ((-.25, 3.0, .1), (-.12, 2.1, .45), (0, 1.35, 1.5), (.02, 1.12, 3.0), (.05, 1.25, 4.4), (.16, 1.55, 5.7), (.36, 1.45, 6.95),
         (.52, .6, 7.85), (.6, -.6, 8.0), (.58, -1.5, 7.45))
WIDTH = ((0, .12, .3, .45, .6, .72, .85, .94, 1), (.35, .7, 1.0, 1.25, 1.7, 1.95, 1.75, 1.25, .8))
DEPTH = ((0, .15, .35, .5, .65, .8, .93, 1), (.12, .3, .42, .5, .72, .78, .6, .35))
SEGMENTS = (("TailEnd", 0, .15), ("Tail", .15, .33), ("Trunk", .33, .54), ("Neck", .54, .75), ("Crown", .75, 1))
SEGMENT_PARENT = {"Trunk": None, "Tail": "Trunk", "TailEnd": "Tail", "Neck": "Trunk", "Crown": "Neck"}
ROWS = 8
FIXED_ROWS = 2  # the lowest rows belong to the tail and never float
EYES = ((.52, .455, .2), (.47, .60, .12), (.60, .665, .16), (.37, .35, .1), (.60, .545, .11), (.40, .50, .075))
ARMS = {  # base first, blunt tip last; radius at the base
    "ArmRight": (((.95, .55, 6.2), (1.5, -.2, 5.75), (1.55, -.62, 4.95), (1.62, -.66, 4.1), (1.7, -.68, 3.3), (1.45, -.7, 2.65)), .27, 5),
    "ArmLeft": (((-.65, .6, 6.1), (-1.25, -.25, 5.8), (-1.3, -.75, 5.0), (-.95, -.85, 4.15), (-.66, -.76, 3.35), (-.5, -.76, 2.3)), .27, 5),
    "ReachRight": (((1.5, .35, 6.8), (2.1, -.7, 6.5), (2.35, -1.4, 5.7), (2.7, -1.7, 5.05), (3.1, -1.5, 5.1), (3.15, -1.25, 5.5)), .22, 5),
    "ReachLeft": (((-1.05, .3, 6.7), (-1.75, -.5, 6.4), (-2.05, -.6, 5.5), (-1.75, -.45, 4.6), (-1.6, -.6, 3.9), (-1.65, -.7, 3.3)), .22, 5),
    "Hush": (((.4, .3, 7.0), (.8, -.2, 6.4), (.83, .0, 5.7), (.75, -.1, 5.2), (.74, -.35, 4.85), (.73, -.55, 4.5)), .16, 3),  # lies along the sleeper's head
}
GRIP_ROWS = ((3.62, .3, -.28), (3.02, .42, -.1), (2.45, .34, .05))
SPARE_LEGS = ((4.55, 1, 1.0), (4.5, -1, .92), (5.35, 1, 1.12), (5.3, -1, 1.0), (1.75, 1, .8), (1.7, -1, .75))
LEG_RADII = (.15, .19, .12, .17, .10, .13, .055)

SHELL = ("#26343b", "#5f7479")
PEARL = ("#8f9ba0", "#e9ebe4")
FLESH = ("#8d8c89", "#d9d2c4")
ARM = ("#8f999c", "#d3d8d4")
NAIL = ("#98a3a4", "#dfe3dc")
HEAD = ("#222e34", "#566a6f")
SHEEN = ("#e8cfd2", "#c6e0dc", "#c8cbe4")  # the slow colour play of the pearl
ROUGH = {"shell": .6, "pearl": .34, "flesh": .8, "arm": .74, "nail": .5, "head": .8, "eye": .72}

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
            along, x = (s * wob + 1) / 2, cx + r * wob * (c1 - c0) / 2 * 1.03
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
    p, n, d, si = frame(1)
    return p, -n, d, si


def head(a, b):
    p, up, fw, si = _head_frame()

    def cap(a, b):
        ph, th = math.pi * .62 * a, 2 * math.pi * (b - .25)
        se = lambda v, e: math.copysign(abs(v) ** e, v)  # noqa: E731
        cx, cy = se(math.cos(th), .8), se(math.sin(th), .72)
        lump = 1 + .045 * math.sin(3 * th + 1) + .03 * math.sin(5 * th)
        s = math.sin(ph) ** .8
        ring = .5 + .5 * math.sin(2 * math.pi * (a * 3.6 + .16 * math.sin(th * 2) + .1 * cy))
        droop = max(0, cy) * s
        return (p + si * 1.02 * (1.2 if cx > 0 else .95) * cx * s * lump + fw * (.92 * cy * s * lump * (1 - .12 * a) - .22)
                + up * (.46 * (math.cos(ph) - .1) - .62 * droop ** 1.5 + .022 * ring * min(1, a * 4) + .14)), .1 + .5 * ring * (.5 + .5 * a)

    v, g = cap(a, b)
    colour, rough = _mix(HEAD, g), ROUGH["head"]
    for ea, eb, er in EYES:
        c = cap(ea, eb)[0]
        n = np.cross(cap(ea + .012, eb)[0] - cap(ea - .012, eb)[0], cap(ea, eb + .012)[0] - cap(ea, eb - .012)[0])
        n /= np.linalg.norm(n)
        n = n if n.dot(c - (p - (fw * .2 + up * .3))) > 0 else -n
        t = np.linalg.norm(v - c) / er
        if t < 2.4:
            ball = math.sqrt(max(0, 1 - min(t, 1) ** 2)) * .5  # the dull eye sits in the pit
            v = v - n * er * (.72 / (1 + math.exp((t - 1.02) * 9)) - .13 * math.exp(-((t - 1.45) / .4) ** 2) - ball * 1.15)
            if t < .92:
                colour, rough = _mix(("#52636a", "#8f9e9e"), .6 + .5 * _clouds(v, 6, 5) - .5 * t ** 4), ROUGH["eye"]
            else:
                colour = colour * (1 - .5 / (1 + math.exp((t - 1.15) * 8)))
    return v, colour, rough


# ---- meshes: verts, faces, uvs per corner, colour and roughness per vert
class Mesh:
    def __init__(self):
        self.v, self.f, self.uv, self.c, self.r = [], [], [], [], []

    def grid(self, rows, cols, point, rect, closed=False, flip=False):
        """point(i, j) -> (xyz, colour, rough); rect = (u0, v0, u1, v1) in studs. Returns the index of vert (i, j)."""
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
                quad = quad[::-1] if flip else quad
                self.f.append(tuple(base + a * wide + b % wide for a, b in quad))
                self.uv.append([uv(a, b) for a, b in quad])
        return lambda i, j: base + i * wide + j % wide

    def fan(self, ring, tip, colour, rough, rect):
        k = len(self.v)
        self.v.append(tuple(tip)), self.c.append(tuple(colour)), self.r.append(rough)
        m = len(ring)
        spot = lambda j: (rect[0] + rect[2] * (1 + math.cos(6.283 * j / m)), rect[1] + rect[2] * (1 + math.sin(6.283 * j / m)))  # noqa: E731
        for j in range(m):
            self.f.append((ring[j], ring[(j + 1) % m], k))
            self.uv.append([spot(j), spot(j + 1), (rect[0] + rect[2], rect[1] + rect[2])])


SHARP = lambda name: 52 if name.startswith("Plate") else 78  # noqa: E731  degrees: only the rims of plates stay crisp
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

    def _i(self, s):
        return min(max(int(round(s * (len(self.q) - 1))), 0), len(self.q) - 1)

    def axis(self, s):
        i = self._i(s)
        return self.q[i, :3], self.t[i]

    def radius(self, s):
        return float(self.q[self._i(s), 3])

    def point(self, s, t):
        i = self._i(s)
        a, d, r = self.a[i], self.t[i], self.q[i, 3]
        an = 2 * math.pi * t
        out = a * math.cos(an) + np.cross(d, a) * math.sin(an) * self.flat
        if self.kind == "arm":
            r *= 1 + .035 * math.sin(s * 75)
            c = _mix(ARM, .62 - .3 * math.sin(an + .6) + .16 * math.sin(s * 14 + t * 11) * math.sin(s * 37))
            soft = max(0, 1 - s / .16)  # the first part is still body
            c = c * (1 - soft) + _mix(FLESH, .75) * soft
            return self.q[i, :3] + out * r, c, ROUGH["arm"]
        step = (s * 13) % 1
        return self.q[i, :3] + out * r * (.95 + .13 * step), _mix(NAIL, .3 + .7 * step), ROUGH["nail"]


def leg_limb(path, scale):
    pts = []
    path = [np.array(q, float) for q in path]
    for a, b in zip(path[:-1], path[1:]):
        pts += [a, (a + b) / 2]
    pts.append(path[-1])
    radii = np.interp(np.linspace(0, 1, len(pts)), np.linspace(0, 1, 7), LEG_RADII) * scale * 1.35
    radii[-1] = max(radii[-1], .07)
    return Limb(pts, radii, .62, "nail")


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
            tube(m, flesh, lambda u: depth(u) * .6, axis, a, b, 100 if fine else 5, 110 if fine else 11, (u1 - u0) * 11.6, girth, u0 > 0, u1 < 1, flip=True)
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
            if name == "Trunk":  # the soft fold behind the sleeper's head
                for h in range(5):
                    z, r = 4.02 + .27 * h, .2 - .012 * h
                    path = ((-.8, -.12, z - .05), (-.86, .38, z + .03), (-.45, .72, z + .12), (.45, .74, z + .12), (.88, .4, z + .03), (.8, -.08, z - .05))
                    roll = Limb(path, (r * .7, r, r * 1.15, r * 1.15, r, r * .7), 1, "roll")
                    skin = lambda s, t, roll=roll: (_roll_point(roll, s, t), _mix(FLESH, .78 + .2 * _clouds(roll.q[roll._i(s), :3], 3)), ROUGH["flesh"])  # noqa: E731
                    tube(m, skin, roll.radius, roll.axis, 0, 1, 40 if fine else 6, 16 if fine else 4, 2.6, 1.0, at=at)
                    at += GAP * 6
            for z, s, o in SPARE_LEGS:
                if nearest_segment((s * .7, 1.0, z)) == name:
                    limb = leg_limb(((s * .7, 1.0, z), (s * 1.55 * o, .62, z + .42), (s * 1.62 * o, -.12, z + .02), (s * 1.12 * o, .12, z - .42)), .95)
                    tube(m, limb.point, limb.radius, limb.axis, 0, 1, 60 if fine else 6, 14 if fine else 4, 2.4, .9, False, True, at)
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
                lambda m, fine, surface=surface, size=size, outward=outward, wide=(c1 - c0): slab(m, surface, 80 if fine else 4, 110 if fine else (8 if wide > 1.9 else 6), .075, size, 0, outward))

    hp, up, fw, si = _head_frame()

    def draw_head(m, fine):
        na, nb = (150, 230) if fine else (7, 16)
        spread = lambda i: max((i / (na - 1)), .004)  # noqa: E731
        m.grid(na, nb, lambda i, j: head(spread(i), j / nb), (0, 0, 2.0, 4.6), closed=True, flip=False)
        # the closed underside
        rim = [head(1, j / nb)[0] for j in range(nb)]
        ring = list(range(len(m.v) - nb, len(m.v)))
        m.fan(ring, np.mean(rim, axis=0) + up * .12, _rgb(FLESH[0]), ROUGH["flesh"], (GAP * 3, 0, .5))

    add("Head", "Crown", hp - fw * .35, draw_head)

    def folds(s):
        def draw(m, fine):
            at = 0.0
            for lay in range(2):
                for h in range(3):
                    x = (.17 + .29 * h + .13 * lay) * (1.05 if s > 0 else .9)
                    long = (.86 - .12 * h - .1 * lay) * (1 + .07 * math.sin(h * 2.3 + s + lay))
                    f = (.27 - .05 * h * h) - .24 * lay
                    r = .175 - .012 * h
                    path = [hp + si * s * a + fw * b - up * c for a, b, c in ((x * .8, f - .18, .24), (x, f, .2 + long * .42), (x * .92, f - .03, .12 + long * .85), (x * .8, f - .12, .14 + long))]
                    petal = Limb(path, [r * k for k in (.9, 1.2, 1.15, .8)], 1, "roll")
                    skin = lambda a, t, petal=petal: (_roll_point(petal, a, t), _mix(FLESH, .7 + .2 * a), ROUGH["flesh"])  # noqa: E731
                    tube(m, skin, petal.radius, petal.axis, 0, 1, 40 if fine else 3, 18 if fine else 5, .9, 1.0, False, True, at)
                    at += GAP * 6
        return draw

    for s, side in ((1, "Right"), (-1, "Left")):
        add(f"Folds{side}", "Head", hp + si * s * .4 - up * .2, folds(s))

    for row, (z, reach, drop) in enumerate(GRIP_ROWS, 1):
        for s, side in ((1, "Right"), (-1, "Left")):
            z0 = z + .05
            path = ((s * .6, .85, z0), (s * 1.08, .5, z0 + .15), (s * 1.06, -.45, z0 + .03), (s * reach, -.62, z0 + drop))
            limb = leg_limb(path, .85)
            add(f"Grip{row}{side}", nearest_segment((s * .6, .85, z0)), path[0],
                lambda m, fine, limb=limb: tube(m, limb.point, limb.radius, limb.axis, 0, 1, 70 if fine else 7, 14 if fine else 4, 3.0, .9, False, True),
                None if (row, s) == (1, 1) else "Grip1Right")

    for name, (path, r, count) in ARMS.items():
        n = len(path)
        first, second = np.array(path[0]), np.array(path[1])
        root = first - (second - first) * .35  # sunk into the body, wide at the foot, so it grows out of the flesh
        limb = Limb((root, *path), [r * 2.0, r * 1.35, *(r * (1 - .62 * (i / (n - 1)) ** .9) for i in range(1, n))], 1, "arm")
        stops = np.linspace(0, 1, count + 1)
        for k in range(count):
            a, b = stops[k], stops[k + 1]
            pivot = limb.axis(a)[0]
            model = "ArmRight" if count == 5 else name
            add(f"{name}{k + 1}", f"{name}{k}" if k else nearest_segment(path[0]), pivot,
                lambda m, fine, limb=limb, a=a, b=b, k=k, count=count: tube(m, limb.point, limb.radius, limb.axis, a, b, 50 if fine else (5 if k == 0 else 3), 28 if fine else 6, limb.length / count,
                                                               2 * math.pi * max(limb.radius((a + b) / 2), .12), k > 0, True),
                None if name == model else f"{model}{k + 1}", limb.axis(b)[0] - pivot)
    return out


def _roll_point(roll: Limb, s, t):
    i = roll._i(s)
    an = 2 * math.pi * t
    return roll.q[i, :3] + (roll.a[i] * math.cos(an) + np.cross(roll.t[i], roll.a[i]) * math.sin(an)) * roll.q[i, 3]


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
    joined = []
    for group in (highs, lows):  # one bake for everything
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
    bpy.ops.object.select_all(action="DESELECT")
    joined[0].select_set(True), joined[1].select_set(True)
    bpy.context.view_layer.objects.active = joined[1]
    for channel, kind in (("Color", "EMIT"), ("Roughness", "EMIT"), ("Normal", "NORMAL")):
        wire[channel]()
        image.colorspace_settings.name = "sRGB" if channel == "Color" else "Non-Color"
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=CAGE, max_ray_distance=CAGE * 2.6, margin=10, use_clear=True)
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
    data = {"about": "Studs, Roblox axes, measured from the sleeper's HumanoidRootPart (forward = -Z, unrotated at rest). pivot = joint, centre = middle of the MeshPart, "
                     "along = joint to the next joint. A MeshPart sits at rest at CFrame.new(centre) * CFrame.Angles(0, math.pi, 0).",
            "rootAboveGround": float(ROOT[2]), "triangles": total, "pieces": len(parts), "parts": listing}
    (folder / f"{NAME}.json").write_text(json.dumps(data, indent=1))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.fbx(filepath=str(folder / f"{NAME}.fbx"), use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE", bake_space_transform=True,
                             add_leaf_bones=False, path_mode="COPY", embed_textures=True, global_scale=STUDIO_SCALE)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder / f"{NAME}.blend"))
    return data


if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["pieces"], "pieces", made["triangles"], "triangles")
