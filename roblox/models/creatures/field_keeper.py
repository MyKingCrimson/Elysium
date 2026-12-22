"""Builds the FieldKeeper: two light skinned meshes (Body, and Eye with its lids) on one skeleton.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: bpy (Blender as a module), numpy, creature_kit.py, tiled_body.py. Public API: parts(), skeleton(), command line.
Usage: python field_keeper.py <out-dir>   writes FieldKeeper_Body.fbx, FieldKeeper_Eye.fbx, FieldKeeper.json and the texture sheets
Rest pose: feeding. Its head is closed over the head of a sleeper who stands on the floor.
Building axes: X right, Y back, Z up, the floor at Z = 0. The JSON uses Roblox axes, measured from the sleeper's
HumanoidRootPart (forward = -Z), so building right (+X) is -X there; Swell bones are named after Roblox axes, the others after building axes.
Everything that moves is a bone. The plates are part of the skin (see tiled_body.py): a Plate bone may only lift its free edge.
"""
from __future__ import annotations

import functools
import math
import sys
from pathlib import Path

import numpy as np

from creature_kit import (FLESH, GAP, ROUGH, Course, Limb, X, build_skinned, chain, clouds, crooked, draw_all, mix, rgb, roll_point,
                          smooth_step, tube)
from tiled_body import TiledBody

NAME = "FieldKeeper"
MAP_SIZE = {"Body": 1024, "Eye": 256}
LIGHTER = {"Mid": .4, "Far": .13}  # shares of the triangles for further away
ROOT = np.array((0, 0, 3.0))  # the sleeper's HumanoidRootPart
CAGE = {"Skin": .16, "Eye": .05, "Lid": .05}  # studs the bake rays start outside the light mesh; under a plate the next skin is near
CAGE_LIMB = .15
CAGE_REST = .16

# the spine from the tail end up, over and down onto the sleeper's head, and the body's half width and half depth along it
SPINE = ((-.35, 3.6, .12), (-.2, 2.6, .42), (0, 1.5, 1.3), (.05, 1.25, 2.65), (.05, 1.6, 4.15), (.12, 2.15, 5.65), (.2, 2.05, 7.05),
         (.24, 1.2, 7.8), (.2, .15, 7.35), (.1, -.2, 6.35), (.05, -.3, 5.55))
WIDTH = ((0, .1, .25, .4, .52, .62, .7, .76, .8, .84, .88, .92, .96, 1), (.3, .6, .85, .95, 1.15, 1.45, 1.5, 1.25, 1.05, 1.18, .92, 1.05, .8, .75))
DEPTH = ((0, .15, .35, .5, .65, .75, .8, .84, .88, .92, .96, 1), (.1, .26, .36, .46, .72, .8, .62, .76, .58, .7, .55, .5))
SEGMENTS = (("TailEnd", 0, .15), ("Tail", .15, .33), ("Trunk", .33, .54), ("Neck", .54, .75), ("Crown", .75, 1))
SEGMENT_PARENT = {"Trunk": None, "Tail": "Trunk", "TailEnd": "Tail", "Neck": "Trunk", "Crown": "Neck"}
ROWS = 9
STIFF_ROWS = 2  # the lowest rows belong to the tail and never open
EYES = ((.54, .405, .15), (.45, .665, .085), (.60, .585, .18), (.38, .335, .06), (.63, .487, .07), (.46, .47, .045))
OPEN_EYE = 2  # this one is awake: a ball of its own, bulging through the skin, with two lids
EYE_RADIUS, LID_RADIUS, SOCKET_RADIUS = .275, .305, .34
LID_REST = {"LidUpper": (42, 125), "LidLower": (-125, -36)}  # degrees round the eye's sideways axis: edge and hidden end
HEAD_SCALE = 1.34
HEAD_WAY = np.array((.03, -.93, -.36))  # where the head points
LEG_ANGLE = .75  # where on the bare skin a leg begins: 0 = the side, half pi = the belly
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
PLEAT_ROWS = (0, .12, .26, .42, .58, .72, .84, .91, .96, .99, 1)
SWELL_ROWS = range(7, 1, -1)  # rows of plates; 7 lies next to the head

HEAD = ("#19232a", "#455860")


COURSE = Course(SPINE)


def width(u):
    return np.interp(u, *WIDTH)


def depth(u):
    return np.interp(u, *DEPTH)


def nearest_segment(p) -> str:
    u = COURSE.share([p])[0]
    return next(n for n, a, b in SEGMENTS if a <= u <= b)


def flesh(u, an):
    """The bare skin at shares u of the spine and angles an: 0 and pi are the sides, half pi is the belly. Arrays."""
    p, n, _, si = SKIN.frame(u)
    co, s = np.cos(an), np.sin(an)
    ring = np.abs(np.cos(math.pi * ROWS * (u - .02) / .945 - .25))
    b = .9 + .12 * ring ** .5
    end = np.sqrt(np.maximum(0, 1 - np.maximum(0, (u - .93) / .07) ** 2)) * np.sqrt(np.maximum(0, 1 - np.maximum(0, (.05 - u) / .05) ** 2))
    w, dp = width(u) * b * np.maximum(end, .02), depth(u) * b * 1.1 * np.maximum(end, .02)
    front = np.maximum(0, s)
    mid = np.exp(-(co / .34) ** 2) * front
    calm = 1 - .85 * np.exp(-((u - .42) / .09) ** 2)  # where the body bends most the belly is smooth, or its folds would meet
    fold = .03 * calm * front * np.sin(u * 19 * ROWS + 3 * np.sin(co * 3)) * (.4 + .6 * np.abs(co))
    lobe = .1 * calm * front * np.sin(co * 7 + u * 9)
    out = dp * s * (1 - .42 * mid) + (fold + lobe) * dp + .14 * width(u) * co * co * (.35 + .65 * smooth_step(-.5, .1, s)) + .1
    room = .55 / np.maximum(SKIN.bend(u), 1e-3)  # where the back curls over, the belly must not fold into itself
    out = np.where(out > 0, room * np.tanh(out / room), out)
    q = p + si * (w * co * (1 + .04 * np.sin(u * 47 + co * 3)))[..., None] + n * out[..., None]
    return q, mix(FLESH, .3 + .55 * ring ** .45 - .3 * mid + 5 * fold + .16 * clouds(q, 2.2))


def _big(u):
    return smooth_step(.34, .66, u)


def _plate_columns(i: int):
    if i / ROWS < .36:
        return [(-1, 1)]
    return [(-1, .08), (.08, 1)] if i % 2 else [(-1, -.36), (-.36, .4), (.4, 1)]


SKIN = TiledBody(COURSE.p, width, depth, flesh, ROWS, _plate_columns, spread=.315,
                 brim=lambda u, x: (1.03 + .27 * _big(u)) * np.where(x > 0, 1.07 + .27 * _big(u), .95 + .02 * _big(u)),
                 swell=lambda u: .96 + .2 * _big(u), flare=lambda u: .2 * smooth_step(.28, .52, u))


def plate_name(i, a, b) -> str:
    side = "" if b - a > 1.9 else "Mid" if a < 0 < b and i % 2 == 0 else "Left" if a + b < 0 else "Right"
    return f"Plate{i - 1}{side}"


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
    colour, rough = mix(HEAD, g), ROUGH["head"]
    for k, (ea, eb, er) in enumerate(EYES):
        c, n = _head_spot(ea, eb)
        if k == OPEN_EYE:  # a shallow pit the eye and its lids bulge out of, with a pale wet rim
            t = np.linalg.norm(v - c) / SOCKET_RADIUS
            if t < 1.9:
                v = v - n * SOCKET_RADIUS * (.45 / (1 + math.exp((t - .90) * 12)) - .16 * math.exp(-((t - 1.18) / .22) ** 2))
                wet = math.exp(-((t - 1.04) / .15) ** 2)
                colour, rough = colour * (1 - wet) + mix(FLESH, .72) * wet, rough + (ROUGH["pearl"] - rough) * wet
                if t < .9:
                    colour = rgb(HEAD[0]) * .7
            continue
        er *= HEAD_SCALE
        away = v - c
        turn = math.atan2(away[2], away[0])
        t = np.linalg.norm(away) / er * (1 + .10 * math.sin(2 * turn + 1.9 * k) + .06 * math.sin(3 * turn + 2.3 * k))  # no two alike, none round
        if t < 2.4:
            ball = math.sqrt(max(0, 1 - min(t, 1) ** 2)) * .5  # the dull eye sits in the pit
            v = v - n * er * (.72 / (1 + math.exp((t - 1.02) * 9)) - .13 * math.exp(-((t - 1.45) / .4) ** 2) - ball * 1.15)
            if t < .92:
                colour, rough = mix(("#3c4a50", "#7d8c8d"), .55 + .5 * clouds(v, 6, 5) - .5 * t ** 4), ROUGH["eye"]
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


SHARP = lambda name: 52 if name.startswith("Plate") else 45 if name.startswith(("Grip", "Spare")) else 78  # noqa: E731  degrees: rims of plates and the tight elbows stay crisp


# ---- the pieces
def parts() -> list[dict]:
    jobs = []

    def add(name, draw, weigh, share=None, mesh="Body", straight=None):
        jobs.append((name, mesh, draw, weigh, share, straight))

    # ---- the skin with its plates
    def skin_sheet(skin):
        run = np.linalg.norm(np.diff(skin.points, axis=0), axis=2).mean(1)
        round_ = np.linalg.norm(np.diff(np.concatenate([skin.points, skin.points[:, :1]], 1), axis=1), axis=2)
        return np.concatenate([[0], np.cumsum(run)]), np.concatenate([[0], np.cumsum(round_.mean(0))])

    kept = {}

    def draw_skin(m, fine):
        skin = SKIN.grid(fine)
        along, around = skin_sheet(skin)
        m.surface(skin.points, skin.colours, skin.rough, along, around, patch=skin.patch)
        if fine:
            return
        rows, cols = skin.share.shape
        for row, u, ring in ((0, 1.0, range(cols)), (rows - 1, .004, range(cols - 1, -1, -1))):
            m.fan([row * cols + j for j in ring], COURSE.frame(u)[0] if row == 0 else skin.points[-1].mean(0), rgb(FLESH[0]), ROUGH["flesh"], (GAP * (1 + (row > 0)), 0, .1))
        kept["skin"] = skin

    def weigh_skin(v):
        skin = kept["skin"]
        rows, cols = skin.share.shape
        ends = np.array((0, (rows - 1) * cols))  # the tips of the two caps follow the ring they close
        pick = lambda q: np.concatenate([q.reshape(rows * cols, *q.shape[2:]), q.reshape(rows * cols, *q.shape[2:])[ends]])  # noqa: E731
        return skin_weights(pick(skin.share), pick(skin.lift), pick(skin.plate), pick(skin.base))
    add("Skin", draw_skin, weigh_skin)


    def draw_collar(m, fine):  # soft rolls, so no gap shows behind the folds
        centre = _fold_centre()
        for h, (z, r, thick) in enumerate(((.60, .80, .23), (.90, .72, .28), (1.2, .6, .3))):
            path = [centre + np.array((r * math.sin(w), -r * math.cos(w) * (1 if math.cos(w) < 0 else .55) + .1 * h, z + .05 * math.sin(3 * w + h))) for w in np.linspace(math.pi * .3, math.pi * 1.7, 9)]
            roll = Limb(path, [thick] * 9, 1, "roll")
            skin = lambda s, t, roll=roll: (roll_point(roll, s, t), mix(FLESH, .62 + .2 * clouds(roll.axis(s)[0], 3)), ROUGH["flesh"])  # noqa: E731
            tube(m, skin, roll.radius, roll.axis, 0, 1, 60 if fine else 9, 24 if fine else 6, 3.4, 1.4, at=GAP * 6 * h)
    add("Collar", draw_collar, lambda v: "Crown")

    hp, up, fw, si = _head_frame()

    def draw_head(m, fine):
        na, nb = (150, 230) if fine else (17, 34)
        spread = lambda i: max((i / (na - 1)), .004)  # noqa: E731
        m.grid(na, nb, lambda i, j: head(spread(i), j / nb), (0, 0, 2.0, 4.6), closed=True, flip=True)
        # the closed underside
        rim = [head(1, j / nb)[0] for j in range(nb)]
        ring = list(range(len(m.v) - nb, len(m.v)))
        m.fan(ring[::-1], np.mean(rim, axis=0) + up * .12, rgb(FLESH[0]), ROUGH["flesh"], (GAP * 3, 0, .5))

    add("Head", draw_head, lambda v: "Head")

    # the soft folds, each hinged at the rim of the head; the inner layer goes with the outer one
    def draw_fold(m, fine, layers):
        for lay, (surface, outward) in enumerate(layers):
            na, nb = (72, 40) if fine else (len(PLEAT_ROWS), 4 if lay else 7)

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
                    return v + normal(u, t) * sign * .05 * (1 - (2 * t - 1) ** 2) * (1 - u ** 8), mix(FLESH, g if sign > 0 else g * .55), ROUGH["flesh"]
                m.grid(na, nb, point, (GAP * (lay * 2 + face), 0, GAP * (lay * 2 + face) + (1.8 if sign > 0 else 1.0), .75 if sign > 0 else .42), flip=sign > 0, split=True)

    for k in range(FOLDS):
        layers = fold_layers(k)
        name = f"Fold{k + 1}"

        def weigh_fold(v, name=name):  # soft at its root, so it bends like cloth
            down = np.concatenate([np.repeat(PLEAT_ROWS, cols) for cols in (7, 7, 4, 4)])
            follow = smooth_step(-.05, .34, down)
            return {name: follow, "Head": 1 - follow}
        add(name, lambda m, fine, layers=layers: draw_fold(m, fine, layers), weigh_fold)

    # the open eye and its lids
    middle = eye_centre()

    def draw_eye(m, fine):
        rows, cols = (60, 90) if fine else (12, 20)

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
        rows, cols = (50, 50) if fine else (13, 10)

        def point(i, j):
            th, t = math.pi * i / (rows - 1), j / (cols - 1)
            b = math.radians(edge + (hidden - edge) * max(0, (t - .1) / .9))  # the first strip is the thick rim, turned in to the eye
            r = LID_RADIUS if t >= .1 else EYE_RADIUS + .008 + (LID_RADIUS - EYE_RADIUS - .008) * t / .1
            v = np.array((math.cos(th), -math.sin(th) * math.cos(b), math.sin(th) * math.sin(b)))
            crease = .5 + .5 * math.sin(t * 16 + .5 * math.cos(th * 3))
            return middle + v * r, mix(HEAD, .25 + .5 * crease * (1 - t)), ROUGH["head"]
        m.grid(rows, cols, point, (0, 0, .8, .55), flip=edge > hidden)

    add("Eye", draw_eye, lambda v: "Eye", mesh="Eye")
    for name, (edge, hidden) in LID_REST.items():
        edge, hidden = (edge, hidden) if name == "LidUpper" else (hidden, edge)
        add(name, lambda m, fine, edge=edge, hidden=hidden: draw_lid(m, fine, edge, hidden), lambda v, name=name: name, mesh="Eye")

    for name, (path, radius, like, split) in legs().items():
        limb = crooked(path, radius)
        limb.q[:, 3] *= 1 + .9 * (1 - smooth_step(0, .15, np.linspace(0, 1, len(limb.q))))  # a soft foot of skin
        near = _near(limb, 100)
        long = 3.6 if split else 4.2
        weigh = (lambda v, near=near, name=name, elbow=path[3], body=nearest_segment(path[0]): chain(near(v), [0, .05, near([elbow])[0]], [body, name, name + "Tip"], .045)) if split else (
            lambda v, near=near, name=name, body=nearest_segment(path[0]): chain(near(v), [0, .05], [body, name], .045))
        def draw_leg(m, fine, shape=limb, limb=limb, long=long):
            tube(m, _soft_foot(shape), shape.radius, shape.axis, 0, 1, 170 if fine else 26, 18 if fine else 6, long, .85, False, True, stops=None if fine else limb.rows(26))
        add(name, draw_leg, weigh, None if name == like else like, straight=functools.partial(draw_leg, shape=limb.straight()))

    for name in ARMS:
        limb = arm(name)
        near = _near(limb, 300)
        names = [f"{name}{k + 1}" for k in range(ARM_PIECES)]
        add(name, lambda m, fine, limb=limb: tube(m, limb.point, limb.radius, limb.axis, 0, 1, 320 if fine else 40, 30 if fine else 10, limb.length, 1.05, False, True),
            lambda v, near=near, names=names: chain(near(v), np.linspace(0, 1, ARM_PIECES + 1)[:-1], names, .055))
    return draw_all(jobs)


def _soft_foot(limb):
    """The leg as it is, but its first part is still skin."""
    def point(s, t):
        v, colour, rough = limb.point(s, t)
        skin = 1 - float(smooth_step(.04, .17, s))
        middle = limb.axis(s)[0]
        v = v + (v - middle) * .05 * skin * math.sin(s * 260)
        return v, colour * (1 - skin) + mix(FLESH, .45 + .2 * math.sin(s * 260)) * skin, rough + (ROUGH["flesh"] - rough) * skin
    return point


def _near(limb, steps):
    """How far along a limb each point is."""
    line = np.array([limb.axis(k / steps)[0] for k in range(steps + 1)])
    return lambda points: np.array([np.argmin(((line - q) ** 2).sum(1)) for q in points]) / steps


def legs() -> dict:
    """{name: (path, radius, name of the leg it shares its texture with, has a Tip bone at the outer elbow)}: some hold the sleeper up, the spare ones hang free."""
    out = {}
    for s, side in ((1, "Right"), (-1, "Left")):
        for row, (z, reach, drop) in enumerate(GRIPS, 1):
            out[f"Grip{row}{side}"] = (((s * .55, 1.0, z + .25), (s * 1.45, 1.15, z + .75), (s * 2.2, .35, z + .35), (s * 2.12, -.62, z + .1), (s * 1.25, -.82, z + .05), (s * reach, -.66, z + drop)), .135, "Grip1Right", True)
        out["Grip4" + side] = (((s * .5, 1.2, 1.7), (s * 1.5, 1.5, 2.2), (s * 2.0, .5, 1.5), (s * 1.35, -.6, 1.55), (s * .55, -.68, 1.35)), .13, "Grip4Right", True)
    for name, (z, s, wide) in SPARES.items():
        out[name] = (((s * .8, 1.5, z), (s * 2.0 * wide, 1.9, z + 1.1), (s * 2.7 * wide, 1.0, z + .5), (s * 2.45 * wide, .2, z - .5), (s * 1.75 * wide, 0, z - .9)), .15, "Spare1Right", False)
    return {name: (_from_under_the_edge([np.array(q) - np.array((0, 0, LEG_DROP)) for q in path]), *rest) for name, (path, *rest) in out.items()}


def _from_under_the_edge(path) -> list:
    """A leg grows out of the bare skin beside the belly and passes below the edge of the plates, never through them."""
    s = np.sign(path[0][0])
    u = float(COURSE.share([path[0]])[0])
    _, n, _, si = SKIN.frame(np.array(u))
    out = si * s * np.sign(si[0])
    root = flesh(np.array([u]), np.array([LEG_ANGLE if (si[0] > 0) == (s > 0) else math.pi - LEG_ANGLE]))[0][0]
    hip = SKIN.base(u, s) + n * .34 + out * .16
    knee = path[1]
    edge = SKIN.base(float(COURSE.share([knee])[0]), s)
    knee = knee + n * max(0, .38 - float((knee - edge) @ n))
    return [root - (hip - root) * .3, hip, knee, *path[2:]]


@functools.lru_cache(None)
def arm(name) -> Limb:
    path = [np.array(q) - np.array((0, 0, LEG_DROP)) for q in ARMS[name]]
    n, r = len(path), ARM_RADIUS
    foot = path[0] - (path[1] - path[0]) * .35  # sunk into the body, wide at the foot, so it grows out of the flesh
    return Limb((foot, *path), [r * 2.0, r * 1.35, *(r * (1 - .62 * (i / (n - 1)) ** .9) for i in range(1, n))], 1, "arm")


# ---- the skeleton
def _swell_spots() -> dict:
    """{bone: (point, way out, middle, direction of the spine)}: three round each row of plates, just under the surface."""
    out = {}
    for row in SWELL_ROWS:
        u = float((SKIN.edges[row + 1] + SKIN.edges[row + 2]) / 2)
        p, n, d, si = COURSE.frame(u)
        for side, way, far in (("Right", -si, width(u)), ("Left", si, width(u)), ("Under", n, depth(u))):  # the root's own right, see the head of this file
            out[f"Swell{row}{side}"] = p + way * far * .8, way, p, d
    return out


def skin_weights(share, lift, plate, base) -> dict:
    """{bone: weights} of the skin. A swelling moves plate and skin alike, by about half, so they never meet; what is left opens the plates; the rest follows the spine."""
    joints = [("TailEnd", 0), ("Tail", .15), ("Trunk", .33), ("Neck", .54), ("Crown", .75)]
    body = chain(share, [u for _, u in joints], [n for n, _ in joints], .085)
    swell = {}
    for name, (_, way, middle, d) in _swell_spots().items():
        v = base - middle
        out = v - np.outer(v @ d, d)
        far = np.linalg.norm(out, axis=1) + 1e-6
        swell[name] = .5 * np.exp(-(v @ d / .55) ** 2) * np.clip(out @ way / far, 0, 1) ** .8
    total = sum(swell.values())
    swell = {k: w * np.minimum(1, .5 / np.maximum(total, 1e-9)) for k, w in swell.items()}
    left = 1 - sum(swell.values())
    weights = dict(swell)
    for n, (i, a, b) in enumerate(SKIN.plates):
        if i >= STIFF_ROWS:
            own = _plate_parent(i, a, b)  # a plate takes over only what its own segment holds, so bending carries it exactly like the skin below
            taken = np.where(plate == n, lift, 0) * body[own]
            weights[plate_name(i, a, b)] = taken * left
            body[own] = body[own] - taken
    weights |= {k: w * left for k, w in body.items()}
    stack = np.array(list(weights.values()))
    stack = np.where(np.argsort(np.argsort(-stack, axis=0), axis=0) < 4, stack, 0)  # Roblox reads four bones per vertex
    stack[stack < .01] = 0
    stack /= stack.sum(0)
    return {k: w for k, w in zip(weights, stack) if w.any()}


def _plate_parent(i, a, b) -> str:
    """The segment its free edge lies on, not the one its root is in."""
    return nearest_segment(SKIN.base(SKIN.edges[i], (a + b) / 2))


def skeleton() -> dict:
    """{bone: (point, parent)} in building axes."""
    bones = {"Root": (ROOT, None)}
    for name, u0, u1 in sorted(SEGMENTS, key=lambda s: ("Trunk", "Tail", "TailEnd", "Neck", "Crown").index(s[0])):
        joint = u0 if name in ("Neck", "Crown") else u1 if name in ("Tail", "TailEnd") else (u0 + u1) / 2
        bones[name] = COURSE.frame(joint)[0], SEGMENT_PARENT[name] or "Root"
    hp, _, fw, _ = _head_frame()
    bones["Head"] = hp - fw * .35, "Crown"
    for k in range(FOLDS):
        bones[f"Fold{k + 1}"] = _fold_hinge(fold_layers(k)[0]), "Head"
    for name in ("Eye", *LID_REST):
        bones[name] = eye_centre(), "Head"
    for i, a, b in SKIN.plates:
        if i >= STIFF_ROWS:
            spot = SKIN.root(i, (a + b) / 2)
            bones[plate_name(i, a, b)] = spot, _plate_parent(i, a, b)
    for name, (path, _, _, split) in legs().items():
        bones[name] = path[0], nearest_segment(path[0])
        if split:
            bones[name + "Tip"] = path[3], name
    for name in ARMS:
        limb = arm(name)
        for k in range(ARM_PIECES):
            bones[f"{name}{k + 1}"] = limb.axis(k / ARM_PIECES)[0], f"{name}{k}" if k else nearest_segment(np.array(ARMS[name][0]) - np.array((0, 0, LEG_DROP)))
    for name, (spot, _, middle, _) in _swell_spots().items():
        bones[name] = spot, nearest_segment(middle)
    return bones


def _cage(name):
    return next((c for k, c in CAGE.items() if name.startswith(k)), CAGE_LIMB if name.startswith(("Grip", "Spare", "Arm")) else CAGE_REST)


def _arm_reach() -> dict:
    joints = {name: [arm(name).axis(k / ARM_PIECES)[0] for k in range(ARM_PIECES + 1)] for name in ARMS}
    return {f"{name}{k + 1}": p[k + 1] - p[k] for name, p in joints.items() for k in range(ARM_PIECES)}


def build(folder: Path) -> dict:
    return build_skinned(folder, NAME, parts(), skeleton(), ROOT, MAP_SIZE, _cage, lambda name: 180 if name == "Skin" else 88, {"rootAboveGround": float(ROOT[2])}, _arm_reach(), LIGHTER)


if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
