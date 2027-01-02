"""Builds the Clinger after feeding, walking (Body) and rolled up (Rolled): its plates lie as loose islands on swollen skin.

Purpose: same joints as clinger.py, so the two bodies can be swapped in the middle of a movement. Walking and rolled up share one layout of rolls and plates.
Dependencies: numpy, creature_kit.py, clinger.py. Public API: parts(), command line.
Usage: python clinger_fed.py <out-dir>   writes ClingerFed_Body.fbx, ClingerFed_Rolled.fbx, each also Mid and Far, ClingerFed.json and the texture sheets
Along the body everything is measured in bands: r = 0 at the tip of the brow to 7 at the tail (8 = once round, rolled up). x = -1 to 1 across the back.
"""
from __future__ import annotations

import functools
import math
import sys
from pathlib import Path

import numpy as np

import clinger
from clinger import BANDS, ENDS, EYES, FEEL, LEGS, NAIL, PLATES, SLATE
from creature_kit import GAP, Limb, Mesh, build_skinned, chain, clouds, draw_all, mix, pick, ringed, smooth_step, tube
from far_eye import Cluster, glow_mask

NAME = "ClingerFed"
SKIN = ("#33363c", "#a8a8ae")  # dry and grey with a touch of violet, palest on top of a roll
PLAIN = mix(SKIN, .4)
RIM = ("#59646a", "#87918f")
BROW = .92  # its shell ends here
TUCKED = .02  # rolled up, the tail lies over the tip of the brow
ROUND = BANDS - TUCKED
# where a plate lies: (middle, half its length, how far it slants from side to side). The fourth gap is pressed almost shut by the rolls beside it.
GAPS = ((1.42, .23, .05), (2.44, .24, .13), (3.44, .26, -.05), (4.24, .055, -.05), (5.02, .23, .07), (5.98, .20, -.05), (6.98, .18, .04))
ROLLS = (.90, 1.0, 1.0, 1.12, 1.15, 1.0, .85, .85)  # how high the skin rises before each gap and after the last
# (gap, from x, to x, half length, slant, height): the second lies crooked, the third is cracked in two
PIECES = ((0, -.76, .72, .23, .02, .0), (1, -.72, .78, .23, .30, .06), (2, -.76, .00, .25, -.20, .04), (2, .20, .76, .23, .10, .10), (3, -.56, .50, .05, -.05, -.1), (4, -.74, .76, .23, .09, .0), (5, -.68, .70, .20, -.10, .03), (6, -.60, .62, .16, .04, .0))
CRACK = .10  # x where the third one broke
LIFT = .105  # studs a full roll rises
LONG = ((0, .06, .16, .30, .46, .60, .74, .87, 1), (.30, .52, .78, .95, .98, .88, .73, .57, .38))  # half width and height from tail to brow
HIGH = ((0, .06, .16, .30, .46, .60, .74, .87, 1), (.10, .36, .66, .86, .88, .76, .52, .32, .19))
BALL = .60  # its radius rolled up; the thin one has .48
LIGHTER = {"Mid": .45, "Far": .16}


def _slant(r):
    return float(np.interp(r, (0, BROW, *(g[0] for g in GAPS[:6]), PLATES), (0, 0, *(g[2] for g in GAPS[:6]), 0)))


def _roll(r, x, end):
    """(lift, which roll, how far over it) of the skin; end = where the last roll ends."""
    if r < BROW + .05:
        rim = float(smooth_step(BROW - .22, BROW - .07, r))
        return (.40 + .22 * rim) * float(smooth_step(BROW + .05, BROW, r)), -1, 0
    start = BROW + .05
    for k, (middle, half, _) in enumerate(GAPS):
        if middle > end:
            break
        if r < middle - half:
            return _over(r, x, start, middle - half, k)
        if r <= middle + half:
            bulge = .8 * math.exp(-((x - CRACK - .05 * math.sin(14 * r)) / .10) ** 2) if k == 2 else 0
            return bulge, k, .5
        start = middle + half
    else:
        k += 1
    return _over(r, x, start, end, k)


def _over(r, x, start, end, k):
    way = min(1, max(0, (r - start) / (end - start)))
    return ROLLS[k] * math.sin(math.pi * way) ** .6 * (1 + .10 * math.sin(2.3 * x + 2.6 * k)), k, way


def _body(r, x):
    """The back of the walking body without its rolls."""
    ax = abs(x)
    calm = min(1, r / .8, (PLATES - r) / .8)  # both ends stay straight
    s = min(1, max(0, 1 - (r + calm * (_slant(r) * x - .10 * ax ** 2)) / PLATES))
    full = float(smooth_step(0, .16, s) * smooth_step(1, .84, s))
    w = float(np.interp(s, *LONG)) * math.sqrt(max(0, min(1, (s + .015) / .10))) ** .6 * math.sqrt(max(0, min(1, (1.004 - s) / .13))) ** .75
    y = ENDS[0] + .10 * (1 - s) ** 4 + (ENDS[1] - ENDS[0]) * s
    if s < .12:  # the tail: a fan of blunt lobes
        y += .10 * abs(math.cos(math.pi * 2.5 * x)) * (1 - s / .12) * (1 - .5 * ax)
    h = float(np.interp(s, *HIGH)) * math.sqrt(max(.03, min(1, (1.004 - s) / .10))) ** .6
    return np.array((x * w, y, .12 + h * (1 - ax ** (2.4 + .5 * full)) ** max(.6, 1 - .30 * full))), s, full


def _on_body(r, x, lift):
    """The same with something raised on it."""
    v, s, full = _body(r, x)
    a, b, e = min(PLATES - .3, max(.3, r)), min(.96, max(-.96, x)), .02
    out = np.cross(_body(a, b + e)[0] - _body(a, b - e)[0], _body(a + e, b)[0] - _body(a - e, b)[0])
    return v + out / np.linalg.norm(out) * LIFT * lift * (.25 + .75 * full) * float(smooth_step(0, .5, min(r, PLATES - r)))


def _on_ball(r, x, lift):
    an, ph = 2 * math.pi * r / BANDS + .06 * _slant(min(r, PLATES)) * x, 1.63 * x
    v = np.array((math.cos(an) * math.cos(ph), math.sin(an) * math.cos(ph), .98 * math.sin(ph)))
    return v * (1 + LIFT / BALL * .9 * lift * max(0, math.cos(ph)) ** .5)


def _in_piece(piece, r, x):
    """0 in the middle of a plate, 1 on its outline, more outside."""
    gap, x0, x1, half, slant, _ = piece
    across = (x - (x0 + x1) / 2) / ((x1 - x0) / 2)
    along = (r - GAPS[gap][0] - (slant - GAPS[gap][2]) * x) / half
    return (abs(across) ** 3.2 + abs(along) ** 2.6) ** (1 / 2.8)


def _creases(r, x, v, rolled):
    """0 to 1: a few curved folds, gathering round the feet of the legs and at the tail (rolled up: at both sides)."""
    ax, deep = abs(x), 0.0
    if rolled:
        lines = abs(math.sin(r * 2.4 + 1.2 * math.sin(3 * x + r)))
        return (1 - lines) ** 5 * float(smooth_step(.45, .85, ax))
    for i, y in enumerate(LEGS):
        far = math.hypot(v[1] - y, v[2] - .10)
        if ax > .5 and far < .46:
            turn = math.atan2(v[2] - .10, v[1] - y)
            lines = abs(math.sin(2.5 * turn + .9 * math.sin(6 * far + 2 * i) + 1.3 * i))
            deep = max(deep, (1 - lines) ** 5 * float(smooth_step(.46, .16, far)))
    lines = abs(math.sin(4.5 * x + .5 * math.sin(3 * r) + .4))
    return max(deep, (1 - lines) ** 4 * float(smooth_step(6.0, 6.7, r)))


def _skin(place, r, x, fine, rolled):
    """(point, colour, roughness) of the swollen skin. The game mesh carries the rolls; folds and shadows are painted."""
    lift, k, way = _roll(r, x, ROUND if rolled else PLATES + .15)
    if not fine:
        return place(r, x, lift), PLAIN, .88
    v = place(r, x, lift)
    if k < 0:  # the brow stays shell
        q = min(1, r / BROW)
        c = mix(SLATE, .16 + .24 * (.5 + .5 * math.sin(q * 15 + 2 * x * x)) + .14 * clouds(v, 5, 2))
        rim = float(smooth_step(BROW - .20, BROW - .08, r) * smooth_step(BROW + .03, BROW - .01, r))
        c = c * (1 - .6 * rim) + mix(RIM, .3 + .3 * clouds(v, 9, 4)) * .6 * rim
        c = c * (1 - .75 * float(smooth_step(BROW - .01, BROW + .03, r)))
        return v, c, .82
    fold = _creases(r, x, v, rolled)
    line = .32 + .16 * math.sin(2.2 * x + 1.7 * k)  # one long fold on every roll, for part of its width
    fold = max(fold, .8 * math.exp(-((way - line) / .045) ** 2) * float(smooth_step(.1, .5, math.sin(1.9 * x + 2.1 * k))) if way != .5 else 0)
    under = max(float(smooth_step(1.55, 1.02, _in_piece(p, r, x))) for p in PIECES)
    v = place(r, x, lift - .36 * fold - .15 * under)
    tone = .09 + .78 * min(1.1, lift) ** 2.4 * (1 - .30 * abs(x) ** 3) + .22 * clouds(v, 3.5, 5) + .06 * clouds(v, 11, 6)
    return v, mix(SKIN, min(1, max(0, tone * (1 - .72 * fold)))) * (1 - .62 * under), .88


def _draw_piece(m, piece, place, fine, seed, flip):
    """One loose plate: thick, with a raised rim, its sides standing in the skin."""
    gap, x0, x1, half, slant, high = piece
    small = half < .1
    cols = 200 if fine else 10 if small else 14
    steps = [*np.linspace(.06, 1, 34), 1.0, 1.0, 1.0] if fine else [.52, .88, 1, 1]
    drop = [0] * 34 + [.35, .7, 1] if fine else [0, 0, 0, 1]

    def point(i, j):
        turn = 2 * math.pi * j / cols
        rho = steps[i]
        # ragged edge: chipped here and there, the same line for the fine and the game mesh
        chip = 1 - .05 * (1 + math.sin(5 * turn + 2 * seed)) - .035 * math.sin(11 * turn + seed) * bool(fine)
        c, s = math.cos(turn), math.sin(turn)
        x = (x0 + x1) / 2 + (x1 - x0) / 2 * rho * chip * math.copysign(abs(c) ** .62, c)
        r = GAPS[gap][0] + (slant - GAPS[gap][2]) * x + half * rho * chip * math.copysign(abs(s) ** .77, s)
        rim = float(smooth_step(.70, .86, rho))
        top = .40 + high + .24 * rim - .14 * float(smooth_step(.93, 1, rho))
        v = place(r, x, top + (-.35 - top) * drop[i])
        grow = .5 + .5 * math.sin(rho * 11 + .8 * math.sin(3 * turn + seed))
        c = mix(SLATE, .14 + .26 * grow + .16 * clouds(v, 6, 2)) * (1 - .65 * rim) + mix(RIM, .35 + .35 * clouds(v, 9, 4)) * .65 * rim
        return v, c * (1 - .6 * min(1, 1.5 * drop[i])), .80
    at = m.grid(len(steps), cols, point, (0, 0, .35 + half / 4, 2.0), closed=True, flip=flip)
    x = (x0 + x1) / 2
    m.fan([at(0, j) for j in range(cols)][::1 if flip else -1], place(GAPS[gap][0] + (slant - GAPS[gap][2]) * x, x, .40 + high), mix(SLATE, .3), .80, (GAP, 0, .06))


def _rows(end, rolled):
    """Where the game mesh is cut along the body."""
    rows = [-TUCKED, .30, .62, BROW - .04, BROW + .05] if rolled else [0, .07, .21, .50, BROW - .04, BROW + .05]
    for middle, half, _ in GAPS[:7 if rolled else 6]:
        start = rows[-1]
        rows += [start + (middle - half - start) * q for q in (.16, .5, .84)] + [middle - half, middle + half]
    start = rows[-1]
    return rows + [start + (end - start) * q for q in ((.2, .5, .8) if rolled else (.2, .5, .8, .93, 1))]


def _draw_shell(m, fine):
    rows = np.linspace(0, PLATES, 300) if fine else _rows(PLATES, False)
    turns = np.arange(220) / 220 if fine else np.array([(q + 1) / 2 * .7 for q in (-1, -.96, -.84, -.64, -.40, -.13, .13, .40, .64, .84, .96, 1)] + [.79, .91])
    cols = len(turns)

    def point(i, j):
        r, t = rows[i], turns[j]
        if t <= .7:
            return _skin(_on_body, r, 2 * t / .7 - 1, fine, False)
        x = 1 - 2 * (t - .7) / .3
        side = math.copysign(1, x)  # the belly hangs between the two edges
        v = _on_body(r, side, _roll(r, side, PLATES + .15)[0])
        _, s, full = _body(r, x)
        v = np.array((v[0] * abs(x), v[1] * abs(x) + _body(r, 0)[0][1] * (1 - abs(x)), v[2] - .045 * full * (1 - abs(x) ** 4)))
        return v, mix(SKIN, .16 + .14 * math.sin(r * 6.283) + .1 * clouds(v, 4, 5)), .88
    m.grid(len(rows), cols, point, (0, 0, 2.0, 2.6), closed=True)
    for i in (0, len(rows) - 1):
        ring = [i * cols + j for j in range(cols)]
        m.fan(ring if i else ring[::-1], np.mean([m.v[k] for k in ring], 0), mix(SLATE, .2) if i == 0 else mix(SKIN, .15), .82, (GAP * (1 + (i > 0)), 0, .05))


def _in_ball():
    """The rolled body turned like the thin one: axis from side to side, round its joint."""
    turn = np.array(((0, 0, 1), (0, -1, 0), (1, 0, 0)), float)
    return lambda r, x, lift: np.array((0, 0, .5)) + turn @ _on_ball(r, x, lift) * BALL


def _draw_ball(m, fine):
    place = _in_ball()
    rows = np.arange(280) / 280 * BANDS - TUCKED if fine else _rows(ROUND, True)
    xs = np.linspace(-.93, .93, 90) if fine else (-.93, -.76, -.50, -.18, .18, .50, .76, .93)
    n = len(rows)
    at = m.grid(len(xs), n, lambda i, j: _skin(place, rows[j], xs[i], fine, True), (0, 0, 3 * BALL, 6.3 * BALL), closed=True)
    for i, s in ((0, -1), (len(xs) - 1, 1)):
        m.fan([at(i, j) for j in range(n)][::s], place(0, .96 * s, 0) * (1, 0, 0) + (0, 0, .5), mix(SKIN, .1), .88, (GAP * (1 + (i > 0)), 0, .06))


def _leg(i, s):
    """The thin one's joint; the leg stays under the skin up to the edge of the body and comes out there."""
    y = LEGS[i]
    edge = float(np.interp((ENDS[0] - y) / (ENDS[0] - ENDS[1]), *LONG))
    return Limb([(s * .30, y, .13), (s * (edge - .22), y + .03 * (i - 2), .15), (s * (edge + .10), y + .05 * (i - 2), .15), (s * (edge + .19), y + .08 * (i - 2), .0)], [.045, .044, .036, .016], .9, "nail")


def _along_back(v):
    return chain((v[:, 1] - ENDS[0]) / (ENDS[1] - ENDS[0]), [0, .30, .68], ["Tail", "Middle", "Front"], .12)


@functools.lru_cache(None)
def eyes() -> Cluster:
    m = Mesh()
    _draw_shell(m, True)
    return Cluster.on(m, weigh=_along_back, home="Front", **EYES)


def parts() -> list[dict]:
    def body(m, fine):
        _draw_shell(m, fine)
        eyes().cut(m, fine)
    ball = _in_ball()
    jobs = [*eyes().jobs("", "Body"), ("Shell", "Body", body, eyes().still(_along_back), None, None), ("Ball", "Rolled", _draw_ball, lambda v: "Rolled", None, None)]
    for k, piece in enumerate(PIECES):
        if piece[0] < 6:  # the last gap only opens rolled up
            jobs.append((f"Plate{k + 1}", "Body", lambda m, fine, p=piece, k=k: _draw_piece(m, p, _on_body, fine, k, True), _along_back, None, None))
        jobs.append((f"BallPlate{k + 1}", "Rolled", lambda m, fine, p=piece, k=k: _draw_piece(m, p, ball, fine, k, False), lambda v: "Rolled", None, None))
    for s, side in ((1, "Left"), (-1, "Right")):
        for i in range(len(LEGS)):
            limb = _leg(i, s)

            def draw_leg(m, fine, limb=limb):
                tube(m, lambda q, t: (limb.point(q, t)[0], mix(NAIL, .45 + .3 * math.sin(q * 25)), .5), limb.radius, limb.axis, 0, 1, 60 if fine else 4, 10 if fine else 4, limb.length, .25, False, False)
            jobs.append((f"Leg{i + 1}{side}", "Body", draw_leg, lambda v, n=f"Leg{i + 1}{side}": n, None if (i, s) == (0, 1) else "Leg1Left", None))
        limb = clinger.feeler(s)
        jobs.append((f"Feeler{side}", "Body", lambda m, fine, limb=limb: tube(m, ringed(limb, FEEL, 9, .97), limb.radius, limb.axis, 0, 1, 80 if fine else 6, 16 if fine else 5, limb.length, .35, False, False), lambda v, n=f"Feeler{side}": n, None if s == 1 else "FeelerLeft", None))
    return draw_all(jobs)


def build(folder: Path) -> dict:
    made = build_skinned(folder, NAME, parts(), clinger.skeleton(eyes()), np.zeros(3), {"Body": 512, "Rolled": 512}, lambda n: pick({"Shell": .05, "Ball": .05, "Plate": .02, "BallPlate": .02}, .006 if "Eye" in n else .02, n), lambda n: pick({"Shell": 60, "Ball": 60}, 80, n),
                         {"rootAboveGround": 0, "eyes": eyes().told(), "rolledRadius": BALL, "aboutRolled": "the ball turns round its joint, Rolled. It is larger than the joint is high: lift it by rolledRadius - 0.48 while it lies on the floor"}, None, LIGHTER)
    glow_mask(folder, f"{NAME}_Body", [s for k in range(len(eyes().eyes)) for s in eyes().sheets(k)], np.zeros(3), 512)
    return made


if __name__ == "__main__":
    made = build(Path(sys.argv[1]))
    print(NAME, made["triangles"], "triangles", {k: (v["triangles"], v["bones"]) for k, v in made["meshes"].items()})
