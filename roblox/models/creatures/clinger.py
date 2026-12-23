"""Builds the Clinger: a flat little creature of two studs, walking (Body) and rolled up like a woodlouse (Rolled); and the same one after feeding.

Purpose: every surface is one function drawn twice, fine for the bake and coarse for the game, so both always match.
Dependencies: numpy, creature_kit.py. Public API: parts(fed), skeleton(), draw_ball(m, fine, middle, axis, size, fed), command line.
Usage: python clinger.py <out-dir> [fed]   writes Clinger_Body.fbx, Clinger_Rolled.fbx, Clinger.json and the texture sheets, or the same as ClingerFed: both have the same bones and joints
Building axes: X left, Y back, Z up; it faces -Y and stands on Z = 0. The JSON uses Roblox axes, measured from the floor under its middle.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

from creature_kit import GAP, ROUGH, Limb, build_skinned, chain, clouds, draw_all, mix, pick, ringed, smooth_step, tube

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

# after feeding: the plates are pushed apart and dry, pale skin swells up between them
SKIN = ("#66665f", "#bdb9ab")
PLATE_SHARE = .46  # of a band; the rest is skin
FED_LONG = ((0, .06, .16, .30, .46, .60, .74, .87, 1), (.30, .52, .78, .95, .98, .88, .73, .57, .38))
FED_HIGH = ((0, .06, .16, .30, .46, .60, .74, .87, 1), (.10, .36, .66, .86, .88, .76, .52, .32, .19))
FED_BALL = .60  # its radius rolled up; the thin one has .48


def _bands(x, soft=.06):
    """0 at the start of a band rising to 1 at its end, where it steps down onto the next."""
    q = x % 1
    return q ** .8 * float(smooth_step(1, 1 - soft, q))


def _swollen(q, x, band=0, fine=True):
    """(lift, skin, crease): a band after feeding. q = 0 to 1 along it, x = -1 to 1 across the back. The plate is an uneven island on the front half; the skin behind it rises in a soft roll higher than the plate. The game mesh (fine=False) follows the roll only; creases, rims and wrinkles are painted."""
    way = min(1, max(0, (q - PLATE_SHARE) / (1 - PLATE_SHARE)))
    roll = math.sin(math.pi * way) ** .75 * (1 + .12 * math.sin(3 * x + 3 * band))
    if not fine:
        return roll, 0, 1
    ax = abs(x)
    wide = .74 + .05 * math.sin(2.3 * band + (1 if x > 0 else 2.6))
    size = PLATE_SHARE * math.sqrt(max(0, 1 - (ax / wide) ** 5)) * (1 + .10 * math.sin(9 * x + 2 * band) + .07 * math.sin(23 * x + band)) if ax < wide else 0
    out = abs(q - PLATE_SHARE / 2 - .02) - size / 2  # behind 0 lies the plate
    skin = float(smooth_step(-.010, .010, out))
    crease = abs(math.sin(math.pi * (3 * way + .35 * math.sin(4 * x + band)))) ** .5 if way else 1  # it folds where it was thin before
    sunk = float(smooth_step(.07, 0, out)) * skin  # the skin is drawn in under the plate's rim
    edge = float(smooth_step(-.10, -.02, out)) * (1 - skin)
    return (roll - .16 * (1 - crease) * float(roll > 0)) * skin + .30 * edge + .12 * (1 - skin) - .30 * sunk, skin, crease * (1 - .75 * sunk)


def _pale(v, q, crease):
    """The stretched skin: dry and dull, darker in its creases and close to the plates."""
    fine = .5 + .5 * math.sin(q * 61 + 5 * clouds(v, 3, 9))
    return mix(SKIN, .22 + .44 * crease + .26 * clouds(v, 5, 5) + .05 * fine)


def _plate_tone(v, q, x):
    lines = .5 + .5 * math.sin(q * 47 + 3 * x * x)
    return mix(SLATE, .10 + .42 * lines * min(1, q / PLATE_SHARE) + .14 * clouds(v, 6, 2))


def ball(a, b, fed=False, fine=True):
    """The rolled body as a ball of size 1 round the z axis: a = turn, b = -1 to 1 from pole to pole, both as shares."""
    an, ph = 2 * math.pi * a, 1.5 * b
    if fed:
        at = a * BANDS + .10 * math.cos(ph)
        q, band = at % 1, math.floor(at) % BANDS
        lift, skin, crease = _swollen(q, b * .92, band, fine)
        r = 1 + .10 * lift * math.cos(ph) ** .5
        v = np.array((r * math.cos(an) * math.cos(ph), r * math.sin(an) * math.cos(ph), .96 * r * math.sin(ph)))
        return v, _plate_tone(v, q, b) * (1 - skin) + _pale(v, q, crease) * skin, .82 + .06 * skin
    band = _bands(a * BANDS + .10 * math.cos(ph))
    r = 1 + .075 * band
    v = np.array((r * math.cos(an) * math.cos(ph), r * math.sin(an) * math.cos(ph), .88 * r * math.sin(ph)))
    lines = .5 + .5 * math.sin(band * 19 + 2 * ph)
    rim = float(smooth_step(.80, .97, band))
    return v, mix(SLATE, .12 + .30 * lines * band + .12 * clouds(v, 5, 2)) * (1 - rim) + mix(EDGE, .4 + .2 * lines) * rim, .82


def draw_ball(m, fine, middle, axis, size, fed=False):
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    a = np.cross(axis, (.3, .2, 1))
    a /= np.linalg.norm(a)
    b = np.cross(axis, a)
    turn = np.stack([a, b, axis], 1)
    turns = np.arange(240) / 240 if fine else np.array([(k + q) / BANDS for k in range(BANDS) for q in ((.0, .46, .59, .73, .87) if fed else (.0, .52, .92))])
    rows, cols = 60 if fine else 7, len(turns)

    def point(i, j):
        v, c, r = ball(turns[j % cols], 2 * i / (rows - 1) - 1, fed, fine)
        return middle + turn @ v * size, c, r
    at = m.grid(rows, cols, point, (0, 0, 3 * size, 6.3 * size), closed=True)
    for i, s in ((0, -1), (rows - 1, 1)):
        m.fan([at(i, j) for j in range(cols)][::s], middle + axis * size * (.97 if fed else .88) * s, mix(SKIN, .5) if fed else mix(SLATE, .1), .82, (GAP * (1 + (i > 0)), 0, .06))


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
        for side in (1, -1):  # two dull eyes, low on the brow
            c = c + (mix(("#7d8a8c", "#aab4b2"), .5) - c) * float(smooth_step(.075, .05, math.hypot((x * w - side * .15), (y + .80) * .9)))
        return v, c, .82
    v = np.array((x * w * scallop * 1.05, y, .12 - .035 * (1 - ax ** 4)))
    return v, mix(UNDER, .4 + .4 * math.sin(s * PLATES * 6.283)), ROUGH["flesh"]


def fed_shell(s, t, fine=True):
    """The same skin after feeding; s and t as in shell()."""
    top = t < .7
    x = 2 * t / .7 - 1 if top else 1 - 2 * (t - .7) / .3
    ax = abs(x)
    full = float(smooth_step(0, .16, s) * smooth_step(1, .84, s))  # brow and tail hardly change
    w = float(np.interp(s, *FED_LONG)) * math.sqrt(max(0, min(1, (s + .015) / .10))) ** .6 * math.sqrt(max(.0, min(1, (1.004 - s) / .13))) ** .75  # the brow closes to a blunt tip between the feelers
    y = ENDS[0] + .10 * (1 - s) ** 4 + (ENDS[1] - ENDS[0]) * s
    at = (1 - s) * PLATES + .10 * ax ** 2
    q, band = at % 1, math.floor(at)
    lift, skin, crease = _swollen(q, x, band, fine)
    lift *= float(smooth_step(.93, .85, s))  # the brow stays smooth
    full *= 1 + .06 * math.sin(2.1 * band + 2 * x)  # not one plate rides as high as the next
    if s < .12:
        y += .10 * abs(math.cos(math.pi * 2.5 * x)) * (1 - s / .12) * (1 - .5 * ax)
    side = 1 + .07 * lift * full * ax ** 2
    if not top:
        v = np.array((x * w * side, y, .12 - .045 * full * (1 - ax ** 4)))
        return v, _pale(v, q, .5 + .4 * math.sin(s * PLATES * 6.283)) * .8, .88
    h = float(np.interp(s, *FED_HIGH)) * math.sqrt(max(.03, min(1, (1.004 - s) / .10))) ** .6
    round_ = (1 - ax ** (2.4 + .5 * full)) ** max(.6, 1 - .30 * full)  # it stands up like a filled bag
    v = np.array((x * w * side, y, .12 + h * round_ + .085 * lift * full * max(0, round_) ** .5 + .03 * lift * (1 - full) * round_))
    c = _plate_tone(v, q, x) * (1 - skin) + _pale(v, q, crease) * skin
    if s > .86:  # the brow stays shell, with the same two dull eyes
        k = float(smooth_step(.86, .90, s))
        c = c * (1 - k) + mix(SLATE, .16 + .30 * (.5 + .5 * math.sin(q * 25 + 3 * x * x)) + .12 * clouds(v, 5, 2)) * k
    for a in (1, -1):
        c = c + (mix(("#7d8a8c", "#aab4b2"), .5) - c) * float(smooth_step(.075, .05, math.hypot((x * w - a * .15), (y + .82) * 1.25)))
    return v, c, .82 + .06 * skin


def leg(i, s, fed=False):
    y = LEGS[i]
    if fed:  # the same joint; bent out further, because the body is wider
        wide = (.10, .24, .27, .18, .03)[i]
        return Limb([(s * .30, y, .13), (s * (.62 + wide), y + .03 * (i - 2), .22), (s * (.78 + wide), y + .06 * (i - 2), .15), (s * (.88 + wide), y + .08 * (i - 2), .0)], [.045, .044, .036, .016], .9, "nail")
    return Limb([(s * .30, y, .13), (s * .60, y + .03 * (i - 2), .20), (s * .74, y + .06 * (i - 2), .13), (s * .84, y + .08 * (i - 2), .0)], [.045, .042, .034, .016], .9, "nail")


def feeler(s):
    return Limb([(s * .13, -.80, .17), (s * .20, -1.05, .15), (s * .33, -1.26, .10), (s * .46, -1.32, .06)], [.055, .05, .042, .03], .8, "arm")


def skeleton() -> dict:
    """{bone: (point, parent)} in building axes."""
    bones = {"Root": (np.zeros(3), None), "Middle": (np.array((0, .1, .2)), "Root"), "Tail": (np.array((0, .45, .2)), "Middle"), "Front": (np.array((0, -.35, .2)), "Middle"), "Rolled": (np.array((0, 0, .5)), "Root")}
    for s, side in ((1, "Left"), (-1, "Right")):
        for i in range(len(LEGS)):
            bones[f"Leg{i + 1}{side}"] = np.array((s * .32, LEGS[i], .13)), "Tail" if i == 0 else "Front" if i == 4 else "Middle"
        bones[f"Feeler{side}"] = np.array((s * .13, -.80, .17)), "Front"
    return bones


def parts(fed=False) -> list[dict]:
    jobs = []

    def draw_body(m, fine):
        if fine:
            rows, turns = np.linspace(0, 1, 260), np.arange(200) / 200
        else:
            rows = sorted({0, .04, *(round(1 - (k + q) / PLATES, 4) for k in range(PLATES) for q in ((.0, .23, .46, .59, .73, .87) if fed else (.03, .55, .93))), .97, *((.99,) if fed else ()), 1})
            turns = np.array([(q + 1) / 2 * .7 for q in ((-1, -.96, -.84, -.64, -.40, -.13, .13, .40, .64, .84, .96, 1) if fed else (-1, -.93, -.72, -.36, 0, .36, .72, .93, 1))] + [.79, .91])
        cols = len(turns)
        m.grid(len(rows), cols, lambda i, j: fed_shell(rows[i], turns[j], fine) if fed else shell(rows[i], turns[j]), (0, 0, 2.0, 2.6), closed=True, flip=True)
        for i in (0, len(rows) - 1):
            ring = [i * cols + j for j in range(cols)]
            m.fan(ring[::-1] if i else ring, np.mean([m.v[k] for k in ring], 0), mix(SLATE, .2), .82, (GAP * (1 + (i > 0)), 0, .05))
    jobs.append(("Shell", "Body", draw_body, lambda v: chain((v[:, 1] - ENDS[0]) / (ENDS[1] - ENDS[0]), [0, .30, .68], ["Tail", "Middle", "Front"], .12), None, None))
    for s, side in ((1, "Left"), (-1, "Right")):
        for i in range(len(LEGS)):
            limb = leg(i, s, fed)

            def draw_leg(m, fine, limb=limb):
                tube(m, lambda q, t: (limb.point(q, t)[0], mix(NAIL, .45 + .3 * math.sin(q * 25)), .5), limb.radius, limb.axis, 0, 1, 60 if fine else 4, 10 if fine else 4, limb.length, .25, False, False)
            jobs.append((f"Leg{i + 1}{side}", "Body", draw_leg, lambda v, n=f"Leg{i + 1}{side}": n, None if (i, s) == (0, 1) else "Leg1Left", None))
        limb = feeler(s)
        jobs.append((f"Feeler{side}", "Body", lambda m, fine, limb=limb: tube(m, ringed(limb, FEEL, 9, .97), limb.radius, limb.axis, 0, 1, 80 if fine else 6, 16 if fine else 5, limb.length, .35, False, False), lambda v, n=f"Feeler{side}": n, None if s == 1 else "FeelerLeft", None))
    jobs.append(("Ball", "Rolled", lambda m, fine: draw_ball(m, fine, np.array((0, 0, .5)), (1, 0, 0), FED_BALL if fed else .48, fed), lambda v: "Rolled", None, None))
    return draw_all(jobs)


def build(folder: Path, fed=False) -> dict:
    return build_skinned(folder, NAME + ("Fed" if fed else ""), parts(fed), skeleton(), np.zeros(3), {"Body": 512, "Rolled": 512} if fed else {"Body": 256, "Rolled": 256}, lambda n: pick({"Shell": .05, "Ball": .05}, .02, n), lambda n: pick({"Shell": 50, "Ball": 50}, 80, n), {"rootAboveGround": 0, "rolledRadius": FED_BALL if fed else .48,
                          "aboutRolled": "the ball turns round its joint, Rolled. The fed ball is larger than the joint is high: lift it by rolledRadius - 0.48 while it lies on the floor"})


if __name__ == "__main__":
    made = build(Path(sys.argv[1]), "fed" in sys.argv[2:])
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
