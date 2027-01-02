"""Builds the FieldKeeper: two light skinned meshes (Body, and Head: its split shell and its eye) on one skeleton.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: bpy (Blender as a module), numpy, creature_kit.py, tiled_body.py, keeper_head.py. Public API: parts(), skeleton(), command line.
Usage: python field_keeper.py <out-dir>   writes FieldKeeper_Body.fbx, FieldKeeper_Head.fbx, FieldKeeper.json and the texture sheets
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

import keeper_head
from creature_kit import (FLESH, GAP, ROUGH, Course, Limb, build_skinned, chain, clouds, crooked, draw_all, mix, roll_point,
                          smooth_step, tube)
from far_eye import draw, glow_mask, weights
from keeper_head import SPINE_END, fold_centre, head_frame
from tiled_body import TiledBody

NAME = "FieldKeeper"
MAP_SIZE = {"Body": 1024, "Head": 1024}
LIGHTER = {"Mid": .4, "Far": .13}  # shares of the triangles for further away
ROOT = np.array((0, 0, 3.0))  # the sleeper's HumanoidRootPart
CAGE = {"Skin": .16, "Eye": .03, "Around": .08, "Shell": .10}  # studs the bake rays start outside the light mesh; under a plate the next skin is near
CAGE_LIMB = .15
CAGE_REST = .16

# the spine from the tail end up, over and down onto the sleeper's head, and the body's half width and half depth along it
SPINE = ((-.35, 3.6, .12), (-.2, 2.6, .42), (0, 1.5, 1.3), (.05, 1.25, 2.65), (.05, 1.6, 4.15), (.12, 2.15, 5.65), (.2, 2.05, 7.05),
         (.24, 1.2, 7.8), (.2, .15, 7.35), (.1, -.2, 6.35), tuple(SPINE_END))
WIDTH = ((0, .1, .25, .4, .52, .62, .7, .76, .8, .84, .88, .92, .96, 1), (.3, .6, .85, .95, 1.15, 1.45, 1.5, 1.25, 1.08, 1.08, 1.02, 1.0, .85, .75))
DEPTH = ((0, .15, .35, .5, .65, .75, .8, .84, .88, .92, .96, 1), (.1, .26, .36, .46, .72, .8, .68, .68, .65, .63, .56, .5))
SEGMENTS = (("TailEnd", 0, .15), ("Tail", .15, .33), ("Trunk", .33, .54), ("Neck", .54, .75), ("Crown", .75, 1))
BENDS = {"Neck": (-12, 31), "Crown": (-14, 3), "Trunk": (-6, 6), "Tail": (-10, 10)}  # degrees about the root's own X, agreed with the movements
SEGMENT_PARENT = {"Trunk": None, "Tail": "Trunk", "TailEnd": "Tail", "Neck": "Trunk", "Crown": "Neck"}
ROWS = 9
STIFF_ROWS = 2  # the lowest rows belong to the tail and never open
LEG_DROP = .55  # the drawing's leg heights were measured on a sleeper held off the floor
ARMS = {  # base first, blunt tip last
    "ArmRight": ((.9, 1.1, 6.6), (1.9, .3, 6.7), (2.35, -.5, 5.7), (2.2, -.85, 4.3), (2.1, -.8, 3.0), (1.75, -.75, 2.2), (1.35, -.8, 2.0)),
    "ArmLeft": ((-.8, 1.1, 6.5), (-1.8, .2, 6.5), (-2.3, -.5, 5.4), (-2.15, -.9, 4.0), (-2.15, -.8, 2.8), (-1.8, -.75, 2.0), (-1.3, -.8, 1.9)),
}
ARM_RADIUS, ARM_PIECES = .19, 7
GRIPS = ((3.75, .22, -.25), (3.25, .34, -.12), (2.75, .2, -.05))  # height, how far the tip is from the middle, how much it drops
SPARES = {"Spare1Right": (5.1, 1, 1.1), "Spare1Left": (5.0, -1, 1.0), "Spare2Right": (6.2, 1, 1.25), "Spare2Left": (6.1, -1, 1.15)}
SWELL_ROWS = range(7, 1, -1)  # rows of plates; 7 lies next to the head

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


SKIN = TiledBody(COURSE.p, width, depth, flesh, ROWS, _plate_columns, spread=.315, back=.32,
                 brim=lambda u, x: (1.03 + .27 * _big(u)) * np.where(x > 0, 1.07 + .27 * _big(u), .95 + .02 * _big(u)),
                 swell=lambda u: .96 + .2 * _big(u), flare=lambda u: .2 * smooth_step(.28, .52, u))


def plate_name(i, a, b) -> str:
    side = "" if b - a > 1.9 else "Mid" if a < 0 < b and i % 2 == 0 else "Left" if a + b < 0 else "Right"
    return f"Plate{i - 1}{side}"


# ---- meshes: verts, faces, uvs per corner, colour and roughness per vert


SHARP = lambda name: 52 if name.startswith("Plate") else 45 if name.startswith(("Grip", "Spare")) else 78  # noqa: E731  degrees: rims of plates and the tight elbows stay crisp


# ---- the pieces
def parts() -> list[dict]:
    jobs = []

    def add(name, draw, weigh, share=None, mesh="Body", straight=None):
        jobs.append((name, mesh, draw, weigh, share, straight))

    # ---- the skin with its plates
    add("Skin", SKIN.draw, lambda v: SKIN.weigh(skin_weights))


    def draw_collar(m, fine):  # soft rolls, so no gap shows behind the folds
        centre = fold_centre()
        for h, (z, r, thick) in enumerate(((.60, .80, .23), (.90, .72, .28), (1.2, .6, .3))):
            path = [centre + np.array((r * math.sin(w), -r * math.cos(w) * (1 if math.cos(w) < 0 else .55) + .1 * h, z + .05 * math.sin(3 * w + h))) for w in np.linspace(math.pi * .3, math.pi * 1.7, 9)]
            roll = Limb(path, [thick] * 9, 1, "roll")
            skin = lambda s, t, roll=roll: (roll_point(roll, s, t), mix(FLESH, .62 + .2 * clouds(roll.axis(s)[0], 3)), ROUGH["flesh"])  # noqa: E731
            tube(m, skin, roll.radius, roll.axis, 0, 1, 60 if fine else 9, 24 if fine else 6, 3.4, 1.4, at=GAP * 6 * h)
    add("Collar", draw_collar, lambda v: "Crown")

    for name, sheets in keeper_head.pieces().items():
        add(name, lambda m, fine, sheets=sheets: draw(m, sheets, fine), lambda v, sheets=sheets: weights(sheets, v), mesh="Body" if name == "Folds" else "Head")  # the Body stays under the 20,000 triangles Studio takes

    eyes = keeper_head.eyes()
    add("Around", eyes.draw, lambda v: eyes.weights(), mesh="Head")

    for name, (path, radius, like, split) in legs().items():
        limb = crooked(path, radius)
        limb.q[:, 3] *= 1 + .9 * (1 - smooth_step(0, .15, np.linspace(0, 1, len(limb.q))))  # a soft foot of skin
        near = _near(limb, 100)
        long = 3.6 if split else 4.2
        weigh = (lambda v, near=near, name=name, elbow=path[3], body=nearest_segment(path[0]): chain(near(v), [0, .05, near([elbow])[0]], [body, name, name + "Tip"], .06)) if split else (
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
    return {name: (SKIN.from_under_the_edge([np.array(q) - np.array((0, 0, LEG_DROP)) for q in path]), *rest) for name, (path, *rest) in out.items()}


@functools.lru_cache(None)
def arm(name) -> Limb:
    path = [np.array(q) - np.array((0, 0, LEG_DROP)) for q in ARMS[name]]
    n, r = len(path), ARM_RADIUS
    foot = path[0] - (path[1] - path[0]) * .35  # sunk into the body, wide at the foot, so it grows out of the flesh
    return Limb((foot, *path), [r * 2.0, r * 1.35, *(r * (1 - .62 * (i / (n - 1)) ** .9) for i in range(1, n))], 1, "arm")


# ---- the skeleton
def swell_spots() -> dict:
    """{bone: (point, way out, middle, direction of the spine)}: three round each row of plates, just under the surface."""
    out = {}
    for row in SWELL_ROWS:
        u = float((SKIN.edges[row + 1] + SKIN.edges[row + 2]) / 2)
        p, n, d, si = COURSE.frame(u)
        for side, way, far in (("Right", -si, width(u)), ("Left", si, width(u)), ("Under", n, depth(u))):  # the root's own right, see the head of this file
            out[f"Swell{row}{side}"] = p + way * far * .8, way, p, d
    return out


def skin_weights(share, lift, plate, base) -> dict:
    """{bone: weights} of the skin, at most four for each point."""
    joints = [("TailEnd", 0), ("Tail", .15), ("Trunk", .33), ("Neck", .54), ("Crown", .75)]
    return SKIN.weights(share, lift, plate, base, joints, .085, plate_name, plate_parent, STIFF_ROWS, swell_spots(), .55)


def plate_parent(i, a, b) -> str:
    """The segment its free edge lies on, not the one its root is in."""
    return nearest_segment(SKIN.base(SKIN.edges[i], (a + b) / 2))


def skeleton() -> dict:
    """{bone: (point, parent)} in building axes."""
    bones = {"Root": (ROOT, None)}
    for name, u0, u1 in sorted(SEGMENTS, key=lambda s: ("Trunk", "Tail", "TailEnd", "Neck", "Crown").index(s[0])):
        joint = u0 if name in ("Neck", "Crown") else u1 if name in ("Tail", "TailEnd") else (u0 + u1) / 2
        bones[name] = COURSE.frame(joint)[0], SEGMENT_PARENT[name] or "Root"
    middle, _, front, _ = head_frame()
    bones["Head"] = middle - front * .35, "Crown"
    bones |= keeper_head.joints(ROOT)
    for i, a, b in SKIN.plates:
        if i >= STIFF_ROWS:
            spot = SKIN.root(i, (a + b) / 2)
            bones[plate_name(i, a, b)] = spot, plate_parent(i, a, b)
    for name, (path, _, _, split) in legs().items():
        bones[name] = path[0], nearest_segment(path[0])
        if split:
            bones[name + "Tip"] = path[3], name
    for name in ARMS:
        limb = arm(name)
        for k in range(ARM_PIECES):
            bones[f"{name}{k + 1}"] = limb.axis(k / ARM_PIECES)[0], f"{name}{k}" if k else nearest_segment(np.array(ARMS[name][0]) - np.array((0, 0, LEG_DROP)))
    for name, (spot, _, middle, _) in swell_spots().items():
        bones[name] = spot, nearest_segment(middle)
    return bones


def _cage(name):
    return next((c for k, c in CAGE.items() if name.startswith(k)), CAGE_LIMB if name.startswith(("Grip", "Spare", "Arm")) else CAGE_REST)


def _arm_reach() -> dict:
    joints = {name: [arm(name).axis(k / ARM_PIECES)[0] for k in range(ARM_PIECES + 1)] for name in ARMS}
    return {f"{name}{k + 1}": p[k + 1] - p[k] for name, p in joints.items() for k in range(ARM_PIECES)}


def build(folder: Path) -> dict:
    made = build_skinned(folder, NAME, parts(), skeleton(), ROOT, MAP_SIZE, _cage, lambda name: 180 if name == "Skin" else 88, {"rootAboveGround": float(ROOT[2]), **keeper_head.told(ROOT)}, _arm_reach(), LIGHTER)
    glow_mask(folder, f"{NAME}_Head", [s for name, sheets in keeper_head.pieces().items() if name.startswith("Eye") for s in sheets], ROOT, MAP_SIZE["Head"])
    return made


if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
