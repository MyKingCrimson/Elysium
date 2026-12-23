"""Builds the Clinger: a flat little creature of two studs, walking (Body) and rolled up like a woodlouse (Rolled).

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: numpy, creature_kit.py. Public API: parts(), skeleton(), draw_ball(m, fine, middle, axis, size), command line.
Usage: python clinger.py <out-dir>   writes Clinger_Body.fbx, Clinger_Rolled.fbx, Clinger.json and the texture sheets
Building axes: X left, Y back, Z up; it faces -Y and stands on Z = 0. The JSON uses Roblox axes, measured from the floor under its middle.
"""
from __future__ import annotations

import functools
import math
import sys
from pathlib import Path

import numpy as np

from creature_kit import GAP, ROUGH, Limb, Mesh, build_skinned, chain, clouds, draw_all, mix, pick, ringed, smooth_step, tube
from far_eye import Cluster, glow_mask

NAME = "Clinger"
SLATE = ("#1c2226", "#4a5357")
EDGE = ("#454f53", "#6f787a")
UNDER = ("#2b3134", "#575e60")
NAIL = ("#8f8d87", "#e4dfd3")
FEEL = ("#6d7174", "#cfc8bc")
BANDS = 8  # of the rolled body
PLATES = 7
LONG = ((0, .12, .35, .62, .85, 1), (.30, .50, .68, .70, .58, .34))  # half width from the tail to the brow
HIGH = ((0, .15, .45, .8, 1), (.10, .24, .36, .30, .17))
ENDS = (1.0, -.98)  # y of the tail end and of the brow
LEGS = (.55, .28, .0, -.28, -.52)
EYES = dict(begin=(.02, -2.2, 1.5), towards=(0, -.84, .33), out=(0, -.72, .70), size=.092, sizes=(1, .8, .62, .42), seed=12, shape=(1.25, 1.0), shut=(3,), skin=("#20292e", "#58676c"), plain=True)


def _bands(x, soft=.06):
    """0 at the start of a band rising to 1 at its end, where it steps down onto the next."""
    q = x % 1
    return q ** .8 * float(smooth_step(1, 1 - soft, q))


def ball(a, b):
    """The rolled body as a ball of size 1 round the z axis: a = turn, b = -1 to 1 from pole to pole, both as shares."""
    an, ph = 2 * math.pi * a, 1.5 * b
    band = _bands(a * BANDS + .10 * math.cos(ph))
    r = 1 + .075 * band
    v = np.array((r * math.cos(an) * math.cos(ph), r * math.sin(an) * math.cos(ph), .88 * r * math.sin(ph)))
    lines = .5 + .5 * math.sin(band * 19 + 2 * ph)
    rim = float(smooth_step(.80, .97, band))
    return v, mix(SLATE, .12 + .30 * lines * band + .12 * clouds(v, 5, 2)) * (1 - rim) + mix(EDGE, .4 + .2 * lines) * rim, .82


def draw_ball(m, fine, middle, axis, size):
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    a = np.cross(axis, (.3, .2, 1))
    a /= np.linalg.norm(a)
    b = np.cross(axis, a)
    turn = np.stack([a, b, axis], 1)
    turns = np.arange(240) / 240 if fine else np.array([(k + q) / BANDS for k in range(BANDS) for q in (.0, .52, .92)])
    rows, cols = 60 if fine else 7, len(turns)

    def point(i, j):
        v, c, r = ball(turns[j % cols], 2 * i / (rows - 1) - 1)
        return middle + turn @ v * size, c, r
    at = m.grid(rows, cols, point, (0, 0, 3 * size, 6.3 * size), closed=True)
    for i, s in ((0, -1), (rows - 1, 1)):
        m.fan([at(i, j) for j in range(cols)][::s], middle + axis * size * .88 * s, mix(SLATE, .1), .82, (GAP * (1 + (i > 0)), 0, .06))


def shell(s, t):
    """The body, closed round: s = 0 (tail) to 1 (brow), t round it from the right edge over the back to the left edge and back underneath."""
    if t < .7:
        x = 2 * t / .7 - 1
        top = True
    else:
        x = 1 - 2 * (t - .7) / .3
        top = False
    ax = abs(x)
    u = s - .035 * ax ** 2 * (1 - s)
    u = min(1, max(0, u))
    w = float(np.interp(s, *LONG)) * math.sqrt(max(0, min(1, (s + .015) / .10))) ** .6 * math.sqrt(max(.0, min(1, (1.015 - s) / .12))) ** .7
    y = ENDS[0] + (ENDS[1] - ENDS[0]) * s
    band = _bands((1 - u) * PLATES + .12 * ax ** 2, .05)
    scallop = 1 + .05 * band * ax ** 3
    if s < .12:  # the tail: a fan of blunt lobes
        y += .10 * abs(math.cos(math.pi * 2.5 * x)) * (1 - s / .12) * (1 - .5 * ax)
    if top:
        h = float(np.interp(s, *HIGH))
        z = .12 + h * (1 - ax ** 2.4) + .05 * band * (1 - .4 * ax) * min(1, h / .2)
        v = np.array((x * w * scallop * 1.05, y, z))
        lines = .5 + .5 * math.sin(band * 17 + 3 * x * x)
        rim = float(smooth_step(.80, .97, band))
        c = mix(SLATE, .12 + .32 * lines * band + .12 * clouds(v, 5, 2)) * (1 - rim) + mix(EDGE, .35 + .3 * lines) * rim
        return v, c, .82
    v = np.array((x * w * scallop * 1.05, y, .12 - .035 * (1 - ax ** 4)))
    return v, mix(UNDER, .4 + .4 * math.sin(s * PLATES * 6.283)), ROUGH["flesh"]


def leg(i, s):
    y = LEGS[i]
    return Limb([(s * .30, y, .13), (s * .60, y + .03 * (i - 2), .20), (s * .74, y + .06 * (i - 2), .13), (s * .84, y + .08 * (i - 2), .0)], [.045, .042, .034, .016], .9, "nail")


def feeler(s):
    return Limb([(s * .13, -.80, .17), (s * .20, -1.05, .15), (s * .33, -1.26, .10), (s * .46, -1.32, .06)], [.055, .05, .042, .03], .8, "arm")


def skeleton(cluster=None) -> dict:
    """{bone: (point, parent)} in building axes. cluster = the eyes of another body on the same joints."""
    bones = {"Root": (np.zeros(3), None), "Middle": (np.array((0, .1, .2)), "Root"), "Tail": (np.array((0, .45, .2)), "Middle"), "Front": (np.array((0, -.35, .2)), "Middle"), "Rolled": (np.array((0, 0, .5)), "Root")}
    for s, side in ((1, "Left"), (-1, "Right")):
        for i in range(len(LEGS)):
            bones[f"Leg{i + 1}{side}"] = np.array((s * .32, LEGS[i], .13)), "Tail" if i == 0 else "Front" if i == 4 else "Middle"
        bones[f"Feeler{side}"] = np.array((s * .13, -.80, .17)), "Front"
    return bones | (cluster or eyes()).joints("Front")


def _skin(m, fine):
    if fine:
        rows, turns = np.linspace(0, 1, 260), np.arange(200) / 200
    else:
        rows = sorted({0, .04, *(round(1 - (k + q) / PLATES, 4) for k in range(PLATES) for q in (.03, .55, .93)), .97, 1})
        turns = np.array([(q + 1) / 2 * .7 for q in (-1, -.93, -.72, -.36, 0, .36, .72, .93, 1)] + [.79, .91])
    cols = len(turns)
    m.grid(len(rows), cols, lambda i, j: shell(rows[i], turns[j]), (0, 0, 2.0, 2.6), closed=True, flip=True)
    for i in (0, len(rows) - 1):
        ring = [i * cols + j for j in range(cols)]
        m.fan(ring[::-1] if i else ring, np.mean([m.v[k] for k in ring], 0), mix(SLATE, .2), .82, (GAP * (1 + (i > 0)), 0, .05))


def _carried(v):
    return chain((v[:, 1] - ENDS[0]) / (ENDS[1] - ENDS[0]), [0, .30, .68], ["Tail", "Middle", "Front"], .12)


@functools.lru_cache(None)
def eyes() -> Cluster:
    m = Mesh()
    _skin(m, True)
    return Cluster.on(m, weigh=_carried, home="Front", **EYES)


def parts() -> list[dict]:
    jobs = eyes().jobs("", "Body")

    def draw_body(m, fine):
        _skin(m, fine)
        eyes().cut(m, fine)
    jobs.append(("Shell", "Body", draw_body, eyes().still(_carried), None, None))
    for s, side in ((1, "Left"), (-1, "Right")):
        for i in range(len(LEGS)):
            limb = leg(i, s)

            def draw_leg(m, fine, limb=limb):
                tube(m, lambda q, t: (limb.point(q, t)[0], mix(NAIL, .45 + .3 * math.sin(q * 25)), .5), limb.radius, limb.axis, 0, 1, 60 if fine else 4, 10 if fine else 4, limb.length, .25, False, False)
            jobs.append((f"Leg{i + 1}{side}", "Body", draw_leg, lambda v, n=f"Leg{i + 1}{side}": n, None if (i, s) == (0, 1) else "Leg1Left", None))
        limb = feeler(s)
        jobs.append((f"Feeler{side}", "Body", lambda m, fine, limb=limb: tube(m, ringed(limb, FEEL, 9, .97), limb.radius, limb.axis, 0, 1, 80 if fine else 6, 16 if fine else 5, limb.length, .35, False, False), lambda v, n=f"Feeler{side}": n, None if s == 1 else "FeelerLeft", None))
    jobs.append(("Ball", "Rolled", lambda m, fine: draw_ball(m, fine, np.array((0, 0, .5)), (1, 0, 0), .48), lambda v: "Rolled", None, None))
    return draw_all(jobs)


def build(folder: Path) -> dict:
    made = build_skinned(folder, NAME, parts(), skeleton(), np.zeros(3), {"Body": 512, "Rolled": 256}, lambda n: pick({"Shell": .05, "Ball": .05, "Around": .02}, .006 if "Eye" in n else .02, n), lambda n: pick({"Shell": 50, "Ball": 50}, 80, n), {"rootAboveGround": 0, "eyes": eyes().told()})
    glow_mask(folder, f"{NAME}_Body", [s for k in range(len(eyes().eyes)) for s in eyes().sheets(k)], np.zeros(3), 512)
    return made


if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
