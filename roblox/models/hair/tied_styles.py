"""Tied hairstyles: tails, buns and plaits. Dependencies: panels.py, strands.py, kit.py."""
from __future__ import annotations

import math

import numpy as np

from kit import at, bend, direction, normal, on, top
from panels import HALF, SPLIT, both, bun, drape, ends, fringe, gathered, slick, strip, tail, upper, v
from strands import braid, flow, mirror

LOOKS: dict = {}


def look(name):
    def wrap(fn):
        LOOKS[name] = fn
        return fn
    return wrap


def cheek_locks(h, z=-.47, wide=2):
    """A lock in front of each ear, lying along the cheek."""
    both(h, [[at(50, .30, .0), at(55, .14, .03), at(60, -.08, .035), at(61, (z - .08) / 2, .035), at(53, z, .04)],
             [at(68, .10, .0), at(71, .02, .03), at(76, -.12, .035), at(75, (z - .12) / 2, .035), at(63, z - .03, .04)]],
         wide, depth=.04, taper=.45, curl=-.3, rings=9, root=.6, root_width=.7, widths=(1.3, .7), sheen=.3)


def knot(h, T, r=.12):
    h.blob(T, (r, r, r * .85), bumps=0, rows=4, segs=10)


# ---- tails ---------------------------------------------------------------------------------------
@look("HighTail")
def _(h):
    T = gathered(h)
    cheek_locks(h)
    h.pivot = T
    tail(h, [T, T + v(0, .15, .11), v(0, .76, .57), v(0, 1.0, .20), v(0, .97, -.35), v(0, .86, -.90), v(0, .92, -1.42)],
         (.10, .125, .25, .32, .30, .20, .015))
    knot(h, T)


@look("LowTail")
def _(h):
    T = gathered(h, 180, 92, lift=.09, high=.08)
    h.pivot = T
    tail(h, [T, T + v(0, .13, -.06), v(0, .84, -.36), v(0, .88, -.85), v(0, .82, -1.30), v(0, .84, -1.72)], (.10, .12, .20, .22, .16, .015), rings=14)


@look("SideTail")
def _(h):
    T = gathered(h, 112, 62, lift=.11, high=.13, clumps=12)
    fringe(h, .20, 44, 4, sweep=10, taper=.6, tip=0)
    h.pivot = T
    tail(h, [T, T + v(.14, .02, .05), v(1.00, .10, .22), v(1.12, -.16, -.20), v(1.02, -.62, -.58), v(.92, -.80, -1.0), v(.84, -.76, -1.45)],
         (.10, .125, .23, .26, .20, .14, .015))
    knot(h, T, .11)


@look("TwinTails")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    for s in (1, -1):
        T = half_gather(h, s, 100, 54)
        tail(h, [T, T + v(s * .13, .03, .07), v(s * .98, .38, .44), v(s * 1.10, .66, .02), v(s * 1.04, .80, -.60), v(s * .92, .76, -1.25)],
             (.09, .115, .20, .24, .18, .015), clumps=6, tie=.112, rings=12, channel="Hair")
        knot(h, T, .10)
    fringe(h, .19, 44, 4, taper=.6, tip=0)


def half_gather(h, s, az, pol, lift=.10, high=.085, clumps=11, line="soft"):
    """One half of the hair, from the parting down the middle of the head, combed to a tie on side s."""
    d = direction(s * az, pol)
    g = []
    for q in np.linspace(0, 1, 17):
        if q < .5:  # up the parting from the nape, over the crown to the forehead
            p = 2 * q * (h.line_pol(180, line) + h.line_pol(0, line)) - h.line_pol(180, line)
            d0 = direction(180 if p < 0 else 0, abs(p) + .01) + (s * .015, 0, 0)
        else:  # back round the hairline to the nape
            f = 360 * (q - .5)
            d0 = direction(s * max(f, 1), h.line_pol(s * f, line) + 1)
        g.append([bend(d0, d, u, t) for u, t in ((0, .02), (.12, .05), (.32, .75 * high), (.6, high), (.8, (high + lift) / 2), (.97, lift - .015))])
    g.append(g[1])
    flow(h, g[::s], clumps, depth=.035, rings=10, taper=.7, tip=.45, curl=0, root=.6, sheen=.4, lengths=(1,), fade=.35, over=.5,
         widths=(1.1, .7, 1.3, .8, 1.2, .7))
    return on(s * az, pol, lift)


@look("LowTwins")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    for s in (1, -1):
        T = half_gather(h, s, 124, 100, lift=.08)
        tail(h, [T, T + v(s * .09, .02, -.10), v(s * .84, .20, -.50), v(s * .90, -.40, -.52), v(s * .74, -.68, -.80), v(s * .66, -.70, -1.25)],
             (.08, .10, .14, .16, .16, .015), clumps=6, tie=.10, rings=13, channel="Hair")
        knot(h, T, .09)


@look("NapeTail")
def _(h):
    drape(h, -.02, -.30, full=.11, clumps=(2, 5), taper=.55, tip=0, curl=.25, lean=8, lengths=(1, .88, .95))
    T = at(180, -.36, .08)
    h.pivot = T
    tail(h, [T, T + v(0, .08, -.09), v(0, .74, -.72), v(0, .72, -1.15), v(0, .74, -1.5)], (.07, .08, .11, .09, .012), clumps=5, tie=.08, rings=11)


@look("HalfUp")
def _(h):
    drape(h, -.60, -1.55, full=.105, clumps=(2, 7), open_front=False, first=47, taper=.72, gather=.25)
    T = gathered(h, 180, 44, HALF, lift=.21, high=.17, cap=False, low=3, peak=1, clumps=11)
    h.pivot = T
    tail(h, [T, T + v(0, .13, .02), v(0, .86, .12), v(0, .94, -.35), v(0, .86, -.90)], (.09, .11, .17, .17, .015), clumps=6, rings=12, tie=.11)


@look("LowTied")
def _(h):
    T = gathered(h, 180, 100, lift=.08, high=.08)
    h.pivot = T
    C = [T, T + v(0, .10, -.10), v(0, .78, -.60), v(0, .80, -1.1), v(0, .78, -1.7), v(0, .78, -2.2)]
    tail(h, C, (.09, .10, .15, .15, .12, .012), clumps=6, rings=15)
    for q in (3, 4):
        h.ring(C[q], C[q] - C[q - 1], .16 if q == 3 else .13, .07, sides=10)


@look("BubbleTail")
def _(h):
    T = gathered(h, 180, 30)
    h.pivot = T
    P = [T, T + v(0, .15, .06), v(0, .88, .16), v(0, .94, -.28), v(0, .88, -.74), v(0, .84, -1.18)]
    for i in range(1, 5):  # one round puff between each pair of bands
        a, b = P[i], P[i + 1]
        m = (a + b) / 2
        tail(h, [a, a * .75 + b * .25, m, a * .2 + b * .8, b], (.08, .19, .21, .16, .08), clumps=5, tie=.115 if i == 1 else .10, rings=8, taper=.9, tip=.6, lengths=(1,), depth=.05)
    a = P[5]
    tail(h, [a, a + v(0, .0, -.12), a + v(0, .02, -.32)], (.07, .11, .012), clumps=4, tie=.095, rings=6)
    knot(h, T, .11)


@look("HighBraid")
def _(h):
    T = gathered(h, 180, 22)
    h.pivot = T
    braid(h, [T + v(0, .02, .02), T + v(0, .20, .12), v(0, .84, .34), v(0, .98, -.15), v(0, .90, -.80), v(0, .84, -1.45)], .36, turns=4.5, channel="Swing", face=v(0, 1, .4), taper=.6)
    h.ring(T + v(0, .07, .05), v(0, .15, .11), .135, .11, sides=12)
    knot(h, T)


# ---- buns ----------------------------------------------------------------------------------------
@look("Topknot")
def _(h):
    T = gathered(h, 180, 10, lift=.13)
    bun(h, T + v(0, .01, .15), v(0, .15, 1), .21, tie=.135)


@look("HalfKnot")
def _(h):
    drape(h, -.60, -.98, full=.105, clumps=(2, 7), open_front=False, first=47, taper=.7)
    T = gathered(h, 180, 16, HALF, lift=.20, high=.17, cap=False, low=3, peak=1, clumps=11)
    bun(h, T + v(0, .02, .14), v(0, .2, 1), .19, tie=.125)


@look("LowBun")
def _(h):
    T = gathered(h, 180, 92, lift=.08, high=.08)
    bun(h, T + v(0, .12, -.02), v(0, 1, .05), .25, clumps=7)


@look("MessyBun")
def _(h):
    T = gathered(h, 180, 18, lift=.13, high=.11)
    c = T + v(0, .03, .17)
    bun(h, c, v(0, .25, 1), .25, clumps=7, twist=230, tie=.14)
    for a, z in ((20, .10), (150, .16), (265, .12)):  # three loose ends
        d = v(math.cos(math.radians(a)), math.sin(math.radians(a)), 0)
        strip(h, [c + d * .15 + v(0, 0, .12), c + d * .28 + v(0, 0, .20), c + d * .40 + v(0, 0, z)], .10, face=v(0, 0, 1) + d, rings=6)
    cheek_locks(h)


@look("SpaceBuns")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    for s in (1, -1):
        T = half_gather(h, s, 108, 42, lift=.10)
        n = normal(on(s * 108, 34))
        bun(h, T + n * .15, n + v(0, 0, .4), .21, tie=.13)
    fringe(h, .20, 44, 4, taper=.6, tip=0)


@look("Chignon")
def _(h):
    h.part = -10
    T = gathered(h, 180, 96, SPLIT, lift=.09, high=.10, peak=0, sheen=.36)
    c = T + v(0, .11, -.02)
    bun(h, c, v(0, 1, 0), .27, clumps=6, flat=.7)
    for a in range(0, 180, 30):  # the net
        d = v(math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        q = [c + d * .315 * math.cos(t) + v(0, .235, 0) * math.sin(t) for t in np.linspace(0, math.pi, 9)]
        h.rope(q, .012, .012, n=9, sides=3, knobs=0, channel="Tie", push=False)
    h.ring(c + v(0, .02, 0), v(0, 1, 0), .32, .045, sides=14)


@look("SideBun")
def _(h):
    T = gathered(h, 128, 88, SPLIT, lift=.09, high=.13, peak=0)
    n = v(math.sin(math.radians(128)), -math.cos(math.radians(128)), 0)
    bun(h, T + n * .12, n, .23, clumps=6)
    fringe(h, .27, 40, 3, sweep=16, taper=.7, tip=.1, part=-.12)


@look("BunUndercut")
def _(h):
    h.cap("soft", .022, channel="Stubble", segs=40, rings=9, shade=(.8, .95))
    T = gathered(h, 180, 16, "top", lift=.13, peak=1.5)
    bun(h, T + v(0, .01, .15), v(0, .2, 1), .20, tie=.13)


# ---- plaits --------------------------------------------------------------------------------------
@look("SingleBraid")
def _(h):
    T = gathered(h, 180, 92, lift=.09, high=.08)
    h.pivot = T
    braid(h, [T, T + v(0, .10, -.16), v(0, .78, -.62), v(0, .80, -1.15), v(0, .78, -1.75)], .36, turns=5, channel="Swing", face=v(0, 1, 0), taper=.6)


@look("TwinBraids")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    for s in (1, -1):
        T = half_gather(h, s, 112, 96, lift=.08)
        braid(h, [T, T + v(s * .06, -.02, -.16), v(s * .78, -.40, -.52), v(s * .66, -.68, -.80), v(s * .58, -.68, -1.42)], .27, turns=4.5, face=v(s * .3, -1, .25), taper=.65)


@look("SideBraid")
def _(h):
    T = gathered(h, 112, 98, SPLIT, lift=.09, high=.13, peak=0)
    fringe(h, .26, 42, 3, sweep=14, taper=.7, tip=.1, part=-.14)
    braid(h, [T, T + v(.06, -.02, -.16), v(.80, -.40, -.52), v(.66, -.70, -.82), v(.56, -.70, -1.55)], .34, turns=5, face=v(.3, -1, .25), taper=.6)


@look("CrownBraid")
def _(h):
    gathered(h, 180, 20, lift=.06, high=.07, clumps=11)
    loop = [on(a, 45 - 5 * math.cos(math.radians(a)), .07) for a in range(0, 361, 24)]
    braid(h, loop, .28, turns=8, taper=1, end=0, tie=False)


@look("Raider")
def _(h):
    h.cap("soft", .022, channel="Stubble", segs=40, rings=9, shade=(.8, .95))
    h.cap("band", .03, segs=40, rings=8, shade=(.55, .5))
    braid(h, [top(0, -.52, .04), top(0, -.36, .10), top(0, .0, .12), top(0, .34, .10), on(180, 66, .10), at(180, -.05, .12), v(0, .74, -.50), v(0, .76, -1.05)], .46, turns=5.5, taper=.55, face=None)


@look("Shieldmaiden")
def _(h):
    slick(h, lambda a: [at(a, .10, .115)] + ends((a + 180) % 360 - 180, -1.55, .115, True), "soft", 9, rings=17, gather=.25, groups=3)
    k = dict(turns=4.5, taper=.75, end=.12, sides=5)
    for s in (1, -1):  # a plait over each ear and one down the middle, laid back over the hair
        braid(h, [on(s * 40, h.line_pol(40) - 1, .03), on(s * 64, 54, .10), on(s * 100, 56, .125), on(s * 136, 68, .15), at(s * 152, -.10, .185), v(s * .44, .80, -.55)], .22, **k)
    braid(h, [on(0, h.line_pol(0) - 1, .03), top(0, -.34, .11), top(0, .0, .125), top(0, .34, .12), on(180, 60, .15), at(180, -.05, .185), v(0, .82, -.70)], .25, **k)


@look("ElvenHalf")
def _(h):
    drape(h, -1.30, -1.85, full=.105, open_front=False, first=47, taper=.74, gather=.25)
    T = gathered(h, 180, 52, HALF, lift=.17, high=.13, cap=False, low=3, peak=0, clumps=9)
    for s in (1, -1):
        braid(h, [on(s * 12, 47, .02), on(s * 46, 48, .10), on(s * 92, 50, .14), on(s * 138, 54, .16), T + v(s * .02, .02, 0)], .17, turns=4.5, taper=.85, end=0, tie=False, sides=5)
    braid(h, [T, T + v(0, .08, -.15), v(0, .86, -.35), v(0, .90, -.95)], .22, turns=3.5, face=v(0, 1, 0), sides=5)
