"""Every hairstyle, built from kit.py.

Purpose: one function per style. STYLES[name] = { label, group, fn, dye and skin (preview only) }.
Dependencies: kit.py. API: STYLES, GROUPS, build(name) -> kit.Hair.
"""
from __future__ import annotations

import math

import numpy as np

from kit import LINE, Hair, at, bend, direction, normal, on, raised, smooth, spline, surface, top

STYLES: dict = {}
GROUPS = ["Cropped", "Short", "Medium", "Long", "Tails", "Buns", "Braids", "Curls", "Locs", "Warrior"]
BOTH = (-1, 1)


def style(name, label, group, **opts):
    def wrap(fn):
        STYLES[name] = {"label": label, "group": group, "fn": fn, **opts}
        return fn
    return wrap


MAX_TRIS = 4000


def build(name: str) -> Hair:
    """The style at full detail, or with fewer rings along its locks until it fits the triangle budget."""
    detail = 1.0
    while True:
        hair = Hair(name, detail)
        STYLES[name]["fn"](hair)
        if hair.tris() <= MAX_TRIS or detail < .4:
            return hair
        detail -= .06


def v(x, y, z):
    return np.array([x, y, z], float)


def ring(n, a=0.0, b=360.0, off=0.0):
    """n azimuths evenly over a..b (a full turn closes)."""
    if b - a >= 360:
        return [a + off + 360 * i / n for i in range(n)]
    return [a + (b - a) * i / (n - 1) + off for i in range(n)]


def around(n, a, b):
    """Azimuths a..b on both sides of the head."""
    return [s * x for s in BOTH for x in ring(n, a, b)]


# ---- shared builds --------------------------------------------------------------------------
def short_sides(h, a=64, width=.25, height=.03, twist=8):
    """Short hair combed back and down round the sides and the nape."""
    for sd in BOTH:
        h.tier([sd * x for x in ring(7, a, 178)], 88, 140, width, (.015, .02), twist=sd * twist * .5, over=5)
        h.tier([sd * x for x in ring(6, a + 6, 172)], 52, 104, width * 1.05, (.02, height), twist=sd * twist, over=5)


def fade_sides(h, line="top", stubble=.02):
    h.cap("soft", stubble, channel="Stubble", rings=9, shade=(.8, .95))
    h.cap(line, .05)


def mound(h, height, line="top", rings=7):
    """A shaped body of hair under the top locks; height(x, y) in studs off the scalp."""
    h.cap(line, lambda x, y, z: height(x, y), rings=rings, shade=(.5, .7))


def rise(az, height):
    """The front of a mound: from under the hairline up its face."""
    pts = [at(az, .39, -.02)]
    for pol, k in ((54, .55), (45, .95), (38, 1.0)):
        q = on(az, pol)
        pts.append(raised(q, height(q[0], q[1]) * k + .025))
    return pts


def curly(h, points, width, amp=.05, turns=2.0, n=12, **kw):
    """A spiralling lock: a clump whose path winds round points."""
    P = spline(points, 24)
    ph, hand = h.r(0, 6.28), 1 if h.rng.random() < .5 else -1
    out = []
    for i, p in enumerate(P):
        q = i / 23
        nr = normal(p)
        t = P[min(i + 1, 23)] - P[max(i - 1, 0)]
        sd = np.cross(t, nr)
        sd /= np.linalg.norm(sd) + 1e-9
        a = ph + hand * 2 * math.pi * turns * q
        k = amp * min(1, q * 3)
        out.append(p + sd * math.cos(a) * k + nr * math.sin(a) * k * .7)
    h.lock(out, width, width * .4, n=n, section="blade", root=.6, belly=.5, tip=.15, h=.02, **kw)


def strip(h, xs, ys, height, width, thick, start=None, end=(), n=8, extra=.02, **kw):
    """One lock running over a mound through (xs[i], ys[i])."""
    pts = [] if start is None else list(start) if isinstance(start, list) else [start]
    pts += [top(x, y, height(x, y) + extra) for x, y in zip(xs, ys)]
    h.lock(pts + list(end), width, thick, n=n, h=.0, **kw)


def nubs(h, height, rows, width=.22, length=.34, stand=.05, ylim=.42, thick=.07, lean=-1):
    """Rows of short overlapping tufts over the top of the head, from the back forwards."""
    for r in range(rows):
        y = ylim - r * 2 * ylim / (rows - 1)
        half = math.sqrt(max(.02, .55 ** 2 - y * y))
        cols = max(3, round(half * 2 / (width * .72)))
        for i in range(cols):
            x = (i / (cols - 1) * 2 - 1) * half + h.r(-.02, .02)
            e = y + lean * length * h.r(.85, 1.15)
            h.lock([top(x, y, height(x, y) - .04), top(x * 1.02, (y + e) / 2, height(x, (y + e) / 2) + stand), top(x * 1.04, max(e, -.52), height(x, max(e, -.52)) + stand * .4)],
                   width * h.r(.88, 1.12), thick, n=4, section="blade", root=.8, tip=.1, h=.0)


def long_back(h, z1, wave=(0, 1, 0), width=.36, flare=.0, a=108, inner=True, x=.0, stagger=.05, tip=0.0, height=.06, outer=4):
    """Hair falling over the back, two overlapping layers from a middle part."""
    for sd in BOTH:
        for i, az in enumerate(ring(outer, a, 171)[::-1]):
            ph = h.r(0, 1)
            h.drape(sd * az, z1 + stagger * i, width, root=v(x - sd * .02, .28 - i * .09, .61), h=height, flare=flare, wave=(wave[0], wave[1], ph), n=9, tip=tip)
        if inner:
            for i, az in enumerate(ring(3, a + 14, 180)[::-1]):
                ph = h.r(0, 1)
                h.drape(sd * az, z1 + .14 + .1 * i, width * .85, root=v(x - sd * .02, .24 - i * .1, .64), h=height + .045, flare=flare, wave=(wave[0], wave[1], ph), n=9, tip=tip)


def side_fall(h, z=(-.56, -.5), wave=(0, 1, 0), width=.32, flare=.0, azs=(98, 80), x=0.0, height=.065):
    """Hair over the temples, resting on the shoulders."""
    for sd in BOTH:
        for i, az in enumerate(azs):
            h.drape(sd * az, z[i % len(z)], width, root=v(x - sd * .02, -.04 - i * .14, .62), h=height, flare=flare, wave=(wave[0], wave[1], h.r(0, 1)), n=8)


def chest_locks(h, z=-1.15, azs=(63, 54), wave=(0, 1, 0), width=.28, x=0.0, height=.075):
    for sd in BOTH:
        for i, az in enumerate(azs):
            h.drape(sd * az, z + .16 * i, width * (1 - .2 * i), root=v(x - sd * .02, -.30 - i * .1, .61), h=height + .03 * i, wave=(wave[0], wave[1], h.r(0, 1)), n=9)


def bob(h, z1, curl_in=.0, flare=.0, width=.32, a=62, height=.045, n=9, back_z=None, wave=(0, 1, 0)):
    """Hair cut to one length all round."""
    back_z = z1 if back_z is None else back_z
    for sd in BOTH:
        for i, az in enumerate(ring(n, a, 176)):
            z = z1 + (back_z - z1) * i / (n - 1)
            r = v(-sd * .02, -.34 + .62 * i / (n - 1), .615)
            pts = [r, on(sd * az, 55, height), at(sd * az, .18, height + .02)]
            aa = sd * az
            pts += [at(aa, -.1, height + .02 + flare * .3), at(aa, max(z + .08, -.5), height + flare * .8) if z > -.6 else v(math.sin(math.radians(aa)) * (.66 + flare), -math.cos(math.radians(aa)) * (.66 + flare), z + .1)]
            pts.append(at(aa, max(z, -.56), height - curl_in + flare))
            h.lock(pts, width * h.r(.92, 1.08), n=8, tip=.25, belly=.5)
        for az in ring(max(3, n - 4), a + 12, 166):
            h.drape(sd * az, max(z1, -.5) + .12, width * .8, root=v(0, -.2 + .4 * (az - a) / 110, .63), h=height + .03 + flare * .2, n=7)


def parting(h, cap=.05, x=0.0, height=.05, count=5, end=-.02, tuck=0):
    """The front of parted hair: the scalp shell opens in an upside-down V at azimuth x, and locks fall from the
    parting down and outwards along its edges, each next one starting further back.
    tuck carries the ends that many degrees further round, under the hair combed over the ears."""
    h.part = x
    h.cap("parted", cap)
    for sd in BOTH:
        for k in range(count):
            pts = [on(x + sd * 1.5, h.line_pol(x, "parted") + 3 - k * 9, height * .3 + .004 * k)]
            for a, lift in ((16, .7), (34, 1.0), (50, 1.0)):
                az = x * (1 - a / 70) + sd * (a + 4 * k)
                pts.append(on(az, h.line_pol(x * (1 - a / 70) + sd * a, "parted") + 2 - k * 4, height * lift + .006 * k))
            pts.append(at(sd * (64 + tuck + 5 * k), end - .05 * k, height * (.4 if tuck else 1)))
            h.lock(pts, .23, .065, n=8, root=.55, tip=.1, belly=.55, h=.0)


def crown_rows(h, r, count=8, knobs=.2, sides=4, twist=0.0, reach=False):
    """Braids or locs growing from a middle parting out over the crown, covering the bare dome.
    reach runs the ends of those behind the ears down into the longer ones below."""
    for sd in BOTH:
        for i in range(count):
            y = -.40 + .80 * i / (count - 1)
            az = 18 + 150 * i / (count - 1)
            end = [at(sd * az, -.12, .05)] if reach and az > 75 else []
            h.rope([top(sd * .03, y, .02), top(sd * .16, y * 1.02, .09), on(sd * az, 46, .11), on(sd * az, 66, .09)] + end, r, r * .9, n=6, sides=sides, knobs=knobs, twist=twist)


def bangs(h, z=.17, n=7, spread=46, width=.24, sweep=0, height=.05, pol=20, uneven=.02, tip=.35, **kw):
    h.fringe(ring(n, -spread, spread), z, width, root_pol=pol, h=height, sweep=sweep, uneven=uneven, tip=tip, belly=.45, thick=width * .24, **kw)


MIDLINE = [(0, 36), (0, 14), (180, 14), (180, 38), (180, 64), (180, 92)]  # roots of hair parted down the middle


def parted(sd):
    return [(sd * 4 if a == 0 else sd * 176, p) for a, p in MIDLINE]


def slick(h, target, n=20, width=.29, line="soft", height=.05, azs=None):
    h.cap(line, .03)
    low = target[2] < .1  # combed all the way down: fill the crown between the long locks
    h.gather(target, azs or ring(n), line=line, width=width, h=height, roots=[(a, 26) for a in (0, 60, 120, 180, 240, 300)] if low else ())


def crown_curls(h, count, size, height, line="soft", inset=2):
    pts = [on(a, p, height) for a, p in h.scalp(count, line, inset=inset, jitter=.5)]
    h.curls(pts, size)
    return pts


def spike(h, az, pol, length, width, lean=(0, .2, .25), base=.0, droop=0.0, n=5):
    p = on(az, pol, base)
    d = normal(p)
    e = d + v(*lean)
    e /= np.linalg.norm(e)
    h.lock([p - d * .06, p + d * length * .4, p + d * length * .35 + e * length * .65 + v(0, 0, -droop)], width, width * .5, n=n, root=.9, belly=.18, push=False)


def tress(h, start, points, count, width, spread=.1, **kw):
    h.tail(start, points, count, width, spread, **kw)


# ==== Cropped =================================================================================
@style("Buzz", "Buzz cut", "Cropped", dye="brown")
def _(h):
    h.cap("soft", .026, channel="Stubble", rings=10, segs=48, shade=(.72, .9))


@style("BuzzPeak", "Widow's crop", "Cropped", dye="black")
def _(h):
    h.cap("peak", .045, rings=8, segs=48)
    h.tier(ring(18), 26, 62, .24, (.028, .034), line="peak", thick=.03, twist=12)
    h.tier(ring(11), 2, 40, .24, (.034, .04), thick=.03, twist=12)
    short_sides(h, 60, height=.03)


@style("Crew", "Crew cut", "Cropped", dye="brown")
def _(h):
    H = lambda x, y: .075 - .09 * (x * x + y * y) / .36
    h.cap("soft", .026, rings=9, segs=48, shade=(.62, .72))  # clipped close all round, longer only on top
    for sd in BOTH:
        h.tier([sd * x for x in ring(6, 72, 174)], 92, 138, .28, (.016, .012), over=2, thick=.02, tip=.3)
        h.tier([sd * x for x in ring(6, 70, 174)], 58, 100, .29, (.02, .016), over=2, thick=.02, tip=.3)
    mound(h, H)
    nubs(h, H, 5, width=.21, length=.28, stand=.035)
    bangs(h, .33, n=8, spread=46, width=.19, height=.035, tip=.4)


@style("Caesar", "Caesar", "Cropped", dye="chestnut")
def _(h):
    h.cap("soft", .05)
    short_sides(h)
    h.tier(ring(8, 80, 280), 4, 62, .3, (.05, .04), thick=.06)
    h.tier(around(3, 10, 56), 2, 40, .3, (.05, .06), thick=.06, n=4)
    bangs(h, .27, n=9, spread=52, width=.2, uneven=.015, pol=24, height=.055)


@style("FrenchCrop", "Textured crop", "Cropped", dye="black", skin="#a87650")
def _(h):
    H = lambda x, y: .11 - .12 * (x * x + y * y) / .36
    h.cap("soft", .02, channel="Stubble", rings=9, shade=(.8, .95))
    mound(h, H)
    nubs(h, H, 6, width=.21, length=.36, stand=.075, thick=.08)
    bangs(h, .27, n=7, spread=44, width=.2, uneven=.045, pol=34, height=.06, tip=.1)


@style("Tonsure", "Monk's tonsure", "Cropped", dye="ash", skin="#c79a6e")
def _(h):
    h.cap("tonsure", .02, hole=36, rings=6)
    h.tier(ring(22), 33, 74, .22, (-.025, .05), line="tonsure", thick=.05, over=8, root=.3, belly=.55)
    for sd in BOTH:
        h.tier([sd * x for x in ring(9, 60, 178)], 60, 140, .25, (.045, .025), line="tonsure", over=6)


@style("Balding", "Old soldier's fringe", "Cropped", dye="silver")
def _(h):
    for sd in BOTH:
        h.tier([sd * x for x in ring(9, 72, 178)], 88, 142, .27, (.0, .025), twist=sd * 8, over=7, thick=.07)
        h.tier([sd * x for x in ring(9, 70, 176)], 60, 116, .25, (-.025, .045), twist=sd * 12, over=5, thick=.05, root=.3, belly=.55)


# ==== Short ===================================================================================
@style("SidePart", "Side part", "Short", dye="brown")
def _(h):
    H = lambda x, y: .05 + .11 * float(smooth(.34, .05, x)) * float(smooth(-.62, -.2, x)) * float(smooth(.55, .1, y))
    h.cap("soft", .03)
    mound(h, H)
    short_sides(h)
    for k in range(3):  # the front, combed along the hairline away from the part
        h.lock([on(40 - k * 6, 34 - k * 4, .08), on(8, 47 - k * 5, .10 + k * .02), on(-26, 52 - k * 5, .09 + k * .02), on(-64, 60 - k * 4, .05)], .24, .08, n=8, root=.5, tip=.2)
    for i in range(7):
        y = -.46 + i * .15
        w = math.sqrt(max(.03, .57 ** 2 - y * y))
        a = -math.degrees(math.atan2(.9, -(y + .12)))
        strip(h, (.33, .16, -.1, -.34 if w > .4 else -.25, -w), (y * .9, y - .02, y + .02, y + .06, y + .12), H, .29, .08, n=8, root=.45, end=(at(a, .3, .045), at(a, .1, .02)))
    h.tier([52, 68, 84, 102, 122], 36, 84, .27, (.03, .045), twist=8)


@style("SlickBack", "Slicked back", "Short", dye="black")
def _(h):
    H = lambda x, y: .07 - .05 * (abs(x) / .6) ** 2
    h.cap("soft", .03)
    mound(h, H, line=[(0, .41), (45, .40), (60, .36), (90, .30), (140, .1), (180, -.1)])
    short_sides(h, twist=20)
    for i in range(9):
        x = (i - 4) / 4
        a = 180 - x * 52
        strip(h, (x * .44, x * .46, x * .47, x * .44), (-.40 + .14 * abs(x), -.15, .15, .40), H, .2, .07, n=10, root=.65, start=at(x * 48, .40, -.02), end=(at(a, .22, .055), at(a, -.08, .045), at(a, -.34, .02)))


@style("Quiff", "Quiff", "Short", dye="chestnut")
def _(h):
    H = lambda x, y: .06 + .34 * float(smooth(.40, -.42, y)) * (1 - .4 * (abs(x) / .6) ** 2)
    h.cap("soft", .02, channel="Stubble", rings=9, shade=(.8, .95))
    mound(h, H, rings=9)
    for i in range(9):
        x = (i - 4) / 4
        strip(h, (x * .50 + .02, x * .47 + .05), (-.20 + .1 * abs(x), .12), H, .22, .09, n=8, extra=.05, root=.8, start=rise(x * 56, H), end=(top(x * .44 + .06, .36, H(0, .36) + .12),))
    for i in range(7):
        x = (i - 3) / 3
        strip(h, (x * .46, x * .46, x * .44), (-.14, .06, .24), H, .25, .09, n=5, extra=.03, root=.8, start=top(x * .46, -.2, .05), end=(top(x * .42, .46, .13),))
    h.tier(ring(9, 100, 260), 22, 66, .28, (.05, .03), thick=.07)


@style("Pompadour", "Pompadour", "Short", dye="black")
def _(h):
    H = lambda x, y: .06 + .38 * float(smooth(.62, -.34, y)) * (1 - .45 * (abs(x) / .6) ** 2.5)
    h.cap("soft", .03)
    mound(h, H, line=[(0, .42), (45, .42), (60, .38), (90, .30), (140, .1), (180, -.1)], rings=9)
    short_sides(h, twist=20, height=.045)
    for i in range(11):
        x = (i - 5) / 5
        a = 180 - x * 54
        strip(h, (x * .50, x * .49, x * .44), (-.18 + .08 * abs(x), .12, .40), H, .2, .06, n=12, root=.75, start=rise(x * 58, H), end=(at(a, .15, .06), at(a, -.12, .045), at(a, -.36, .02)), belly=.4)


@style("SweptUndercut", "Swept undercut", "Short", dye="blond")
def _(h):
    H = lambda x, y: .06 + .14 * float(smooth(-.5, .1, x)) * float(smooth(.6, .2, y))
    h.cap("soft", .02, channel="Stubble", rings=9, shade=(.8, .95))
    mound(h, H, rings=9)
    for k in range(3):  # the front, combed along the hairline with the sweep
        h.lock([on(-46 + k * 6, 38 - k * 4, .03), on(-14, 47 - k * 5, .11 + k * .02), on(22, 50 - k * 5, .12 + k * .02), on(62, 58 - k * 4, .09)], .24, .08, n=8, root=.4, tip=0)
    for r in range(2):
        for i in range(7 - r):
            y = -.46 + i * .15 + r * .07
            w = math.sqrt(max(.03, .575 ** 2 - y * y))
            a = math.degrees(math.atan2(.9, -(y + .05)))
            z = (.02 if r == 0 else .16) + (.16 if i > 3 else 0)
            strip(h, (-w * .95, -w * .5, 0, w * .6), (y + .04, y, y - .02, y), H, .29, .09, n=9, extra=.02 + .045 * r, root=.3, belly=.5, tip=0, start=at(-a, .40, -.02), end=(at(a, .40, .13 + .03 * r), at(a + 4, z + .1, .07 + .03 * r), at(a + 8, z - .06, .025 + .02 * r)))


@style("Spiky", "Short spikes", "Short", dye="brown")
def _(h):
    h.cap("soft", .05)
    short_sides(h)
    for az, pol in h.scalp(26, "top", inset=2):
        spike(h, az, pol, h.r(.26, .36), .26, (0, -.1, .5))
    h.tier(ring(12, 60, 300), 34, 74, .27, (.03, .07), thick=.08)


@style("Tousled", "Tousled", "Short", dye="chestnut")
def _(h):
    h.cap("soft", .06)
    short_sides(h, height=.06, width=.28)
    h.tier(ring(11, 50, 310), 26, 78, .32, (.05, .07), thick=.1, twist=16, lift=.03)
    for az, pol in h.scalp(16, "top", inset=6):
        a = math.radians(az + h.r(-60, 60))
        o = v(math.sin(a), -math.cos(a), 0)
        x, y, _ = on(az, pol)
        h.lock([top(x, y, .02), top(x + o[0] * .13, y + o[1] * .13, .16), top(x + o[0] * .28, y + o[1] * .28, .15), top(x + o[0] * .42, y + o[1] * .42, .04)], .27, .11, n=6, root=.7, h=.03)
    h.fringe((-38, -18, 4, 24, 42), lambda a: .24 + .05 * math.sin(a), .26, h=.07, sweep=12, uneven=.05)


@style("Bedhead", "Bedhead", "Short", dye="red")
def _(h):
    h.cap("soft", .06)
    for az, pol in h.scalp(38, "soft", inset=10):
        if pol < 78:
            spike(h, az, pol, h.r(.24, .42), .3, (h.r(-.9, .9), h.r(-.7, .7), .1), droop=.06, n=5)
    short_sides(h, height=.07, width=.3, twist=-10)
    h.fringe((-36, -14, 10, 34), .24, .28, h=.07, sweep=-14, uneven=.06)


@style("BowlCut", "Bowl cut", "Short", dye="brown", skin="#f1d3b8")
def _(h):
    h.cap("soft", .05)
    h.tier(ring(11, 100, 260), 92, 142, .27, (.03, .02))
    for az in ring(24):
        f = min(az, 360 - az)
        z = .18 - .22 * float(smooth(46, 100, f))
        h.lock([on(az, 2, .05), on(az, 38, .07), at(az, .34, .075), at(az, z, .055)], .22, .06, n=6, root=.3, belly=.7, tip=.8, h=.03)


@style("EmoFringe", "Heavy side fringe", "Short", dye="raven")
def _(h):
    h.cap("soft", .06)
    short_sides(h, height=.05, width=.28)
    h.tier(ring(9, 70, 290), 4, 72, .32, (.05, .06), thick=.09)
    for i in range(6):
        h.lock([on(70 - i * 6, 26 + i * 2, .04), on(30 - i * 14, 40, .10), at(-8 - i * 13, .33, .10), at(-24 - i * 13, .05 - .03 * i, .06)], .3, .09, n=7)
    h.lock([on(72, 34, .04), at(58, .3, .08), at(66, -.02, .04)], .26, n=5)


@style("Fauxhawk", "Fauxhawk", "Short", dye="black", skin="#c79a6e")
def _(h):
    H = lambda x, y: .05 + .20 * max(0, 1 - (abs(x) / .42) ** 1.6) * float(smooth(.62, -.1, y))
    h.cap("soft", .03)
    mound(h, H, rings=9)
    short_sides(h, width=.27, height=.03)
    for x in (-.42, -.25, -.08, .08, .25, .42):
        h.lock(rise(x * 100, H)[:3] + [top(x * .5, -.36, H(x * .5, -.36) + .12)], .2, .08, n=5, root=.8, h=0)
    for r in range(8):
        y = -.40 + r * .12
        for x in (-.44, -.27, -.1, .1, .27, .44):
            if x * x + y * y > .33:
                continue
            h.lock([top(x, y, 0), top(x * .8, y + .03, H(x * .8, y) + .03), top(x * .35, y + .10, H(x * .35, y + .1) + (.13 if abs(x) < .2 else .07))], .22, .09, n=4, root=.95, belly=.25, h=0)


@style("FlatTop", "Flat top", "Short", dye="black", skin="#4e321f")
def _(h):
    h.cap("soft", .02, channel="Stubble", rings=9, shade=(.8, .95))
    box = lambda p: v(p[0], p[1], min(p[2], .95))
    h.blob((0, 0, .60), (.60, .60, .52), .0, 9, 18, 3, cut=box)
    pts = [v(.60 * math.sin(a) * k, .60 * math.cos(a) * k, .95) for n, k in ((1, 0), (7, .33), (13, .64), (20, .92)) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    pts += [v(math.sin(a) * r, -math.cos(a) * r, z) for z, r in ((.52, .58), (.66, .60), (.80, .61)) for a in np.linspace(z, z + 2 * math.pi, 22, endpoint=False)]
    h.curls(pts, .095, flat=True)


@style("Pixie", "Pixie cut", "Short", dye="auburn", skin="#f1d3b8")
def _(h):
    h.cap("soft", .06)
    for sd in BOTH:
        h.tier([sd * x for x in ring(7, 66, 178)], 84, 146, .24, (.02, .02), over=9, twist=-sd * 8)
        h.tier([sd * x for x in ring(6, 62, 172)], 44, 100, .28, (.04, .05), over=8, twist=-sd * 8, lift=.03)
    h.tier(ring(8, 70, 290), 4, 62, .32, (.06, .06), thick=.09, lift=.04)
    for i in range(6):
        h.lock([on(-60 + i * 8, 24, .05), on(-24 + i * 12, 36, .12), at(6 + i * 11, .34, .11), at(24 + i * 10, .16 - .015 * i, .06)], .27, .08, n=6)


# ==== Medium ==================================================================================
@style("Curtains", "Curtains", "Medium", dye="chestnut")
def _(h):
    h.cap("soft", .06)
    for sd in BOTH:
        for az, z in ((174, -.5), (152, -.48), (130, -.42), (108, -.3), (86, -.2)):
            h.drape(sd * az, z, .36, root=v(-sd * .02, .3 - (174 - az) * .005, .615), h=.035)
        for az, z in ((162, -.4), (140, -.34), (114, -.2), (92, -.12)):
            h.drape(sd * az, z, .3, root=v(-sd * .02, .26 - (174 - az) * .005, .63), h=.06)
        for k, (az, z) in enumerate(((66, -.12), (52, .0), (38, .12))):
            r = v(-sd * .03, -.40 + k * .1, .60)
            h.lock([r, on(sd * az * .6, 40, .15), at(sd * az, .3, .11), at(sd * (az + 12), z, .04)], .3, n=7)


@style("Shag", "Shag", "Medium", dye="ash")
def _(h):
    h.cap("soft", .06)
    for sd in BOTH:
        for j, (hh, dz, w) in enumerate(((.03, 0, .34), (.065, .18, .3), (.095, .36, .28))):
            for az in ring(6 - j, 66 + 6 * j, 172 - 5 * j):
                z = -.36 - .16 * (az > 120) + dz + h.r(-.05, .05)
                h.lock([v(-sd * .02, .26 - (172 - az) * .005, .61 + .03 * j), on(sd * az, 50, hh + .02), at(sd * az, max(.2, z + .25), hh + .03), at(sd * (az + h.r(-5, 5)), z, hh + .03)], w, n=6)
    bangs(h, .15, n=6, spread=42, uneven=.05, tip=0, width=.27, height=.07)


@style("WolfCut", "Wolf cut", "Medium", dye="raven")
def _(h):
    h.cap("soft", .06)
    long_back(h, -.95, a=120, inner=False, outer=4, stagger=.08, width=.3)
    for sd in BOTH:
        for az, z, w in ((170, -.38, .34), (148, -.34, .34), (126, -.3, .34), (104, -.22, .34), (84, -.22, .3), (66, -.14, .28)):
            h.lock([v(-sd * .02, .22 - (170 - az) * .005, .62), on(sd * az, 46, .13), at(sd * az, .16, .17), at(sd * (az + 4), z, .13)], w, n=7)
    bangs(h, .12, n=6, spread=40, uneven=.06, tip=0, width=.27, height=.08)


@style("Mullet", "Mullet", "Medium", dye="blond")
def _(h):
    h.cap("soft", .05)
    short_sides(h, height=.03)
    h.tier(ring(9, 80, 280), 4, 72, .32, (.06, .05), thick=.09)
    for sd in BOTH:
        for az, z in ((172, -1.0), (156, -.95), (140, -.84), (124, -.7)):
            h.lock([on(sd * az, 58, .02), at(sd * az, .06, .06)] + h.hang(sd * az, -.3, z, .06, flare=.06, steps=3), .34, n=8, root=.4)
    bangs(h, .22, n=6, spread=42, uneven=.05, tip=0, width=.27, height=.07)


@style("ChinBob", "Chin-length bob", "Medium", dye="black")
def _(h):
    parting(h, .04)
    bob(h, -.44, curl_in=.03)


@style("BobBangs", "Bob with bangs", "Medium", dye="crimson")
def _(h):
    h.cap("soft", .04)
    bob(h, -.44, curl_in=.03)
    bangs(h, .19, n=9, spread=52, width=.22, height=.07, tip=.6)


@style("AsymBob", "Slanted bob", "Medium", dye="silver")
def _(h):
    parting(h, x=16)
    for i, az in enumerate(ring(18, 62, 298)):
        z = -.16 - .42 * i / 17
        r = v(.16, -.36 + .62 * math.sin(math.pi * i / 17), .605)
        h.lock([r, on(az, 52, .06), at(az, .18, .06), at(az, z * .5, .055), at(az, z, .03)], .32, n=7, tip=.2, belly=.5)


@style("Lob", "Shoulder-length", "Medium", dye="brown")
def _(h):
    parting(h)
    long_back(h, -.8, width=.36, stagger=.02, tip=.15)
    side_fall(h, (-.6, -.58), width=.34, flare=.05)
    for sd in BOTH:
        h.drape(sd * 62, -.7, .28, root=v(-sd * .02, -.32, .61), h=.08, n=8)


@style("Waves", "Shoulder waves", "Medium", dye="auburn")
def _(h):
    parting(h, height=.07)
    long_back(h, -.95, wave=(.09, 1.3, 0), width=.38, height=.09)
    side_fall(h, (-.6, -.58), wave=(.06, 1.1, 0), width=.36, flare=.06, height=.09)
    chest_locks(h, -.85, azs=(62,), wave=(.08, 1.3, 0), width=.32, height=.09)


@style("HimeShort", "Court cut", "Medium", dye="black", skin="#f1d3b8")
def _(h):
    h.cap("soft", .06)
    long_back(h, -.9, width=.36, stagger=.0, tip=.6)
    for sd in BOTH:
        for az in (92, 76, 62):
            h.lock([v(-sd * .02, -.1 - (92 - az) * .007, .61), on(sd * az, 52, .08), at(sd * az, .15, .09), at(sd * az, -.2, .08), at(sd * az, -.36, .06)], .27, .07, n=7, tip=.8, belly=.6)
    bangs(h, .20, n=9, spread=52, width=.22, height=.07, tip=.75)


@style("Tucked", "Tucked behind the ears", "Medium", dye="red")
def _(h):
    h.cap("soft", .05)
    long_back(h, -.72, a=122, width=.36, stagger=.03)
    for sd in BOTH:
        for i, az in enumerate((26, 44, 60, 76)):
            h.lock([v(-sd * .02, -.44 + i * .11, .58), on(sd * az, 50, .07), at(sd * (az + 34 - i * 5), .16, .075), at(sd * 122, -.02 - i * .03, .06), at(sd * 136, -.34, .05)], .27, .08, n=8)


# ==== Long ====================================================================================
@style("LongStraight", "Long and straight", "Long", dye="black")
def _(h):
    parting(h)
    long_back(h, -1.75)
    side_fall(h)
    chest_locks(h)


@style("LongBangs", "Long with bangs", "Long", dye="blond")
def _(h):
    h.cap("soft", .06)
    long_back(h, -1.7)
    side_fall(h)
    chest_locks(h, -1.0, azs=(62,))
    bangs(h, .18, n=8, spread=48, width=.24, height=.07, tip=.45)


@style("Hime", "Princess cut", "Long", dye="raven", skin="#f1d3b8")
def _(h):
    h.cap("soft", .06)
    long_back(h, -1.9, stagger=.0, tip=.6)
    for sd in BOTH:
        h.drape(sd * 100, -.62, .32, root=v(-sd * .02, 0, .61), h=.05)
        for az in (84, 70, 58):
            h.lock([v(-sd * .02, -.1 - (92 - az) * .008, .61), on(sd * az, 52, .09), at(sd * az, .15, .11), at(sd * az, -.2, .10), at(sd * az, -.42, .08)], .27, .07, n=7, tip=.8, belly=.6)
    bangs(h, .20, n=9, spread=52, width=.22, height=.08, tip=.75)


@style("LongWaves", "Long waves", "Long", dye="chestnut")
def _(h):
    parting(h, .06, height=.08)
    long_back(h, -1.6, wave=(.1, 1.8, 0), width=.38, height=.09)
    side_fall(h, (-.6, -.58), wave=(.05, 1, 0), width=.36, height=.1)
    chest_locks(h, -1.25, wave=(.09, 1.8, 0), width=.3, height=.1)


@style("SideSwept", "Swept over one shoulder", "Long", dye="crimson")
def _(h):
    parting(h, x=-20)
    for j in range(2):  # every lock from the parting round the back to the ear, two layers
        for i, az in enumerate(ring(9, 84, 262)):
            y = -.12 + .42 * math.sin(math.pi * i / 8)
            q = max(0, i - 3) / 5
            h.lock([top(-.2, y, .02), on(az * .92, 40 + 6 * j, .08 + .03 * j), at(az * .62 + 34, -.02 - .22 * q, .09 + .03 * j), at(80 + i * 3, -.34, .06)], .33, n=7, root=.3, tip=.3)
    for j in range(2):  # the tail: one curve from behind the ear over the shoulder and down the chest
        for i in range(6 - j):
            x = .70 - .075 * (i + .5 * j)
            h.lock([at(104 - i * 7, .16, .04 + .03 * j), at(94 - i * 7, -.16, .12 + .03 * j), v(x + .10, -.36 - .03 * j, -.46), v(x + .06, -.60 - .04 * j, -.68), v(x, -.66 - .04 * j, -.95), v(x - .05, -.63, -1.22 - .07 * ((i * 2 + j) % 4))],
                   .25, .09, n=9, root=.3, tip=0, belly=.5, face=v(.35, -1, .25), h=.03, shade=(.85, 1.0, .9))
    for i in range(5):  # the short side, combed under the back
        h.lock([top(-.2, -.40 + i * .15, .02), on(-(58 + i * 20), 58, .06), at(-(82 + i * 20), .02, .07), at(-(118 + i * 14), -.24, .07), at(-(165 + i * 6), -.36, .07), at(130, -.40, .08)], .32, .08, n=9, root=.3, tip=0)


@style("Layered", "Long layers", "Long", dye="ash")
def _(h):
    parting(h)
    long_back(h, -1.55, inner=False, outer=5, a=112)
    for sd in BOTH:
        for az, z, hh in ((172, -.95, .11), (150, -.9, .11), (128, -.85, .11), (165, -.45, .15), (140, -.4, .15), (112, -.3, .14)):
            h.drape(sd * az, z, .32, root=v(-sd * .02, .24 - (172 - az) * .005, .63), h=hh, flare=.04, n=8)
    side_fall(h)
    chest_locks(h, -1.0, width=.26)


@style("WaistLength", "Waist-length", "Long", dye="silver")
def _(h):
    parting(h)
    long_back(h, -2.3, stagger=.08, width=.38, wave=(.04, 1.2, 0))
    side_fall(h, azs=(100, 84))
    chest_locks(h, -1.7, width=.26, wave=(.04, 1.2, 0))


@style("SlickLong", "Swept back and long", "Long", dye="white", skin="#f1d3b8")
def _(h):
    H = lambda x, y: .06 - .03 * (abs(x) / .6) ** 2
    h.cap("peak", .05)
    for i in range(9):
        x = (i - 4) / 4
        az = 180 - x * 62
        strip(h, (x * .46, x * .48, x * .48, x * .46), (-.38 + .14 * abs(x), -.12, .16, .40), H, .24, .08, n=12, root=.65, start=at(x * 50, .37 + .06 * (abs(x) > .2), -.02), end=[at(az, .1, .07)] + h.hang(az, -.2, -1.5 + .24 * abs(x), .05, steps=4))
    for sd in BOTH:
        for i, az in enumerate((62, 70, 84)):
            h.lock([at(sd * az, .30 - i * .14, -.02), at(sd * (az + 24), .24 - i * .13, .06), at(sd * (az + 46), .06 - i * .1, .07)] + h.hang(sd * (122 + i * 7), -.28, -1.3 + .05 * i, .05, steps=3), .28, .08, n=9, root=.6)


@style("LooseMane", "Wild mane", "Long", dye="red")
def _(h):
    h.cap("soft", .08)
    for sd in BOTH:
        for i, az in enumerate((176, 158, 140, 122, 104, 86, 70)):
            z = -.62 if 74 < az < 112 else -1.35 + h.r(-.12, .12)
            h.drape(sd * az, z, .4, root=v(-sd * .02, .3 - i * .1, .62), h=.12, flare=.10, wave=(.09, 1.4, h.r(0, 1)), n=9, lift=.05)
        for i, az in enumerate((168, 146, 124, 100, 78)):
            h.drape(sd * az, -.5 + h.r(-.1, .1), .36, root=v(-sd * .02, .26 - i * .12, .66), h=.2, flare=.14, wave=(.07, 1.1, h.r(0, 1)), n=7, lift=.05)
    h.fringe((-40, -20, 2, 22, 42), .14, .3, h=.1, uneven=.07)


# ==== Tails ===================================================================================
TAIL_LOW = [(0, .80, -.45), (0, .78, -.9), (0, .74, -1.35)]


@style("LowTail", "Low ponytail", "Tails", dye="chestnut")
def _(h):
    t = at(180, -.2, .07)
    slick(h, t, 20)
    ax = v(0, .8, -.6)
    h.ring(t + ax * .05, ax, .13, .1)
    tress(h, t + ax * .09, [v(0, .84, -.38), v(0, .84, -.75), v(0, .78, -1.45)], 7, .27, .11)


@style("HighTail", "High ponytail", "Tails", dye="red")
def _(h):
    t = surface(direction(180, 42), .09)
    slick(h, t, 20)
    ax = v(0, .75, .62)
    h.ring(t + ax * .05, ax, .14, .1)
    tress(h, t + ax * .09, [v(0, .78, .74), v(0, 1.04, .42), v(0, 1.02, -.3), v(0, .88, -.95), v(0, .82, -1.35)], 8, .3, .15, n=8)


@style("SideTail", "Side ponytail", "Tails", dye="blond")
def _(h):
    t = at(112, .1, .08)
    slick(h, t, 20)
    ax = v(.9, -.1, .1)
    h.ring(t + ax * .05, ax, .13, .1)
    tress(h, t + ax * .09, [v(.88, .0, .04), v(.90, -.36, -.24), v(.80, -.70, -.60), v(.66, -.74, -1.2)], 7, .26, .1)
    bangs(h, .2, n=5, spread=38, uneven=.05, tip=0, sweep=-12, width=.26)


@style("TwinTails", "Twin tails", "Tails", dye="black")
def _(h):
    h.cap("soft", .035)
    for sd in BOTH:
        t = surface(direction(sd * 118, 52), .08)
        h.gather(t, [sd * a for a in (6, 24, 42, 58, 76, 94, 112, 130, 150, 171)], width=.29, roots=parted(sd))
        ax = v(sd * .8, .3, .4)
        h.ring(t + ax * .06, ax, .12, .09)
        for i in range(6):
            a = 2 * math.pi * i / 6
            o = v(0, math.cos(a), math.sin(a))
            s = t + ax * .1
            h.lock([s + o * .03, s + v(sd * .22, .04, .12) + o * .09, s + v(sd * .42, .06, -.25) + o * .12, s + v(sd * .40, .08, -.9) + o * .08, s + v(sd * .30, .1, -1.35 + h.r(-.1, .1))], .26, n=8, root=.5, channel="Swing", push=False, face=v(sd, 0, .2) + o * .7)
    h.pivot = v(0, .2, .35)
    bangs(h, .15, n=7, spread=44, uneven=.03, tip=.2, width=.24)


@style("LowTwins", "Low twin tails", "Tails", dye="ash", skin="#a87650")
def _(h):
    h.cap("soft", .035)
    for sd in BOTH:
        t = at(sd * 118, -.3, .06)
        h.gather(t, [sd * a for a in (5, 22, 40, 58, 76, 94, 135, 152, 172)], width=.29, roots=parted(sd))
        ax = v(sd * .6, .1, -.7)
        h.ring(t + ax * .06, ax, .11, .09)
        for i in range(5):
            a = 2 * math.pi * i / 5
            o = v(math.cos(a), math.sin(a), 0)
            h.lock([t + ax * .1 + o * .03, v(sd * .74, -.1, -.52) + o * .06, v(sd * .72, -.62, -.72) + o * .06, v(sd * .62, -.66, -1.3 + h.r(-.08, .08)) + o * .04], .23, n=8, root=.5, push=False, face=v(sd * .3, -1, .2) + o * .5)


@style("NapeTail", "Nape tail", "Tails", dye="silver")
def _(h):
    t = at(180, -.36, .05)
    slick(h, t, 20, line="peak")
    h.ring(t + v(0, .03, -.04), v(0, .4, -1), .085, .1)
    tress(h, t + v(0, .05, -.08), [v(0, .74, -.6), v(0, .72, -.95)], 4, .17, .05, n=6)
    for sd in BOTH:
        h.lock([on(sd * 20, 42, .03), at(sd * 44, .34, .09), at(sd * 54, .04, .05)], .17, .06, n=6)


@style("HalfUp", "Half-up", "Tails", dye="brown", skin="#f1d3b8")
def _(h):
    h.cap("soft", .05)
    long_back(h, -1.45, inner=False, outer=5, a=108)
    side_fall(h, (-.6,), azs=(94,))
    t = surface(direction(180, 58), .13)
    h.gather(t, around(6, 6, 84), width=.28, h=.075)
    h.ring(t + v(0, .06, -.02), v(0, 1, -.3), .11, .09)
    tress(h, t + v(0, .1, -.03), [v(0, .92, .1), v(0, .90, -.4), v(0, .84, -1.0)], 5, .24, .09)


# ==== Buns ====================================================================================
@style("Topknot", "Topknot", "Buns", dye="black")
def _(h):
    t = surface(direction(180, 15), .06)
    slick(h, t, 20)
    h.ring(t + v(0, 0, .03), v(0, .2, 1), .16, .1)
    h.bun(t + v(0, .03, .22), v(0, .2, 1), .22, wraps=8)


@style("HalfKnot", "Half topknot", "Buns", dye="chestnut")
def _(h):
    h.cap("soft", .05)
    long_back(h, -.85, a=112, width=.34, inner=False, outer=5)
    side_fall(h, (-.56,), azs=(96,))
    t = surface(direction(180, 28), .1)
    h.gather(t, around(6, 6, 86), width=.28, h=.075)
    h.ring(t + v(0, .02, .02), v(0, .4, 1), .13, .09)
    h.bun(t + v(0, .07, .18), v(0, .4, 1), .18, wraps=7)


@style("LowBun", "Low bun", "Buns", dye="brown")
def _(h):
    t = at(180, -.18, .06)
    slick(h, t, 20)
    h.bun(t + v(0, .15, -.02), v(0, 1, -.1), .25, wraps=9, flat=.7)


@style("MessyBun", "Messy bun", "Buns", dye="blond")
def _(h):
    t = surface(direction(180, 32), .07)
    slick(h, t, 18, height=.06, width=.32)
    c = t + v(0, .12, .2)
    h.bun(c, v(0, .6, 1), .25, wraps=9)
    for i in range(7):
        a = i * .9 + .4
        o = v(math.cos(a), .4 * math.sin(a) + .3, math.sin(a))
        o /= np.linalg.norm(o)
        h.lock([c + o * .17, c + o * .3 + v(0, 0, .05), c + o * .4 + v(o[2] * .12, 0, -.08)], .13, n=5, section="blade", push=False, face=v(0, .5, 1))
    for sd in BOTH:
        h.lock([on(sd * 24, 44, .03), at(sd * 48, .32, .1), at(sd * 58, .0, .07), at(sd * 56, -.28, .06)], .17, .06, n=7)
        h.lock([at(sd * 140, -.3, .02), at(sd * 142, -.5, .06), v(sd * .42, .64, -.72)], .13, .04, n=5)


@style("SpaceBuns", "Twin buns", "Buns", dye="crimson")
def _(h):
    h.cap("soft", .035)
    for sd in BOTH:
        t = surface(direction(sd * 100, 38), .05)
        h.gather(t, [sd * a for a in (5, 22, 40, 58, 78, 98, 118, 138, 156, 173)], width=.3, roots=parted(sd)[2:])
        ax = v(sd * .6, .1, 1)
        h.ring(t + ax * .02, ax, .14, .08)
        h.bun(t + ax * .16, ax, .21, wraps=8)
    bangs(h, .16, n=6, spread=38, uneven=.04, tip=.1, width=.24)


@style("Chignon", "Netted chignon", "Buns", dye="auburn")
def _(h):
    t = at(180, -.26, .05)
    h.cap("soft", .06)
    for sd in BOTH:
        for i, az in enumerate((10, 30, 48, 66, 86, 108, 134, 160)):
            y = -.42 + i * .1
            h.lock([v(-sd * .02, y, .585 if i < 1 else .61), on(sd * (az + 8), 46, .06), at(sd * (az + 34 - i * 4), .16, .05), at(sd * max(az + 24, 128), -.14, .045), t], .3, .09, n=8, tip=.4)
    c = t + v(0, .15, 0)
    h.bun(c, v(0, 1, 0), .29, wraps=10, flat=.6)
    for i in range(6):
        a = math.pi * 2 * i / 6 + .3
        h.ring(c + v(math.cos(a) * .2, .13, math.sin(a) * .2), v(math.cos(a), 1.2, math.sin(a)), .028, .04, sides=6)


# ==== Braids ==================================================================================
@style("SingleBraid", "Single braid", "Braids", dye="brown")
def _(h):
    t = at(180, -.24, .07)
    slick(h, t, 20)
    h.pivot = t
    h.braid([t + v(0, .02, .06), v(0, .80, -.5), v(0, .77, -1.0), v(0, .74, -1.6)], .36, links=9, channel="Swing")


@style("TwinBraids", "Twin braids", "Braids", dye="red", skin="#f1d3b8")
def _(h):
    h.cap("soft", .035)
    for sd in BOTH:
        t = at(sd * 112, -.28, .07)
        h.gather(t, [sd * a for a in (4, 22, 40, 58, 76, 94, 132, 152, 172)], width=.29, roots=parted(sd))
        h.braid([t, v(sd * .76, -.12, -.52), v(sd * .72, -.62, -.70), v(sd * .62, -.64, -1.15), v(sd * .56, -.64, -1.5)], .28, links=8, face=None)


@style("SideBraid", "Braid over the shoulder", "Braids", dye="blond")
def _(h):
    h.cap("soft", .04)
    t = at(122, -.2, .09)
    h.gather(t, [-152, -130, -108, -86, -66, 150, 172, 194, 96, 78, 62], width=.3, h=.06, roots=[(-60, 24), (-100, 28), (-140, 34), (180, 40)])
    for i in range(5):
        h.lock([top(-.24, -.42 + i * .1, .02), on(6 + i * 14, 42, .11), at(40 + i * 12, .24, .12), at(86 + i * 6, .0, .11), t], .28, .09, n=8, tip=.4, root=.35)
    h.braid([t, v(.80, .0, -.5), v(.72, -.60, -.70), v(.56, -.68, -1.2), v(.5, -.66, -1.55)], .36, links=9)


@style("CrownBraid", "Crown braid", "Braids", dye="chestnut")
def _(h):
    h.cap("soft", .03)
    t = at(180, .1, .04)
    h.gather(t, ring(18), width=.29, roots=[(180, 6)])
    pts = [on(a, 40, .07) for a in ring(13, 180, 539)]
    h.braid(pts, .24, links=15, taper=.0, tie=False, end=0)


@style("Raider", "Raider's braid", "Braids", dye="blond")
def _(h):
    h.cap("soft", .02, channel="Stubble", rings=10, segs=48, shade=(.8, .95))
    h.cap("band", .05)
    for x in (-.16, 0, .16):
        h.lock([at(x * 90, .40, -.02), top(x, -.40, .06), top(x * .4, -.14, .08)], .2, .07, n=5, root=.7, tip=.3)
    h.braid([top(0, -.42, .05), top(0, -.1, .09), top(0, .35, .09), on(180, 60, .1), at(180, .05, .12), v(0, .78, -.35), v(0, .74, -1.0), v(0, .7, -1.4)], .42, links=13, taper=.45)


@style("Shieldmaiden", "Shieldmaiden", "Braids", dye="ash", skin="#f1d3b8")
def _(h):
    h.cap("soft", .05)
    long_back(h, -1.5, inner=False, outer=5, a=112, wave=(.05, 1.4, 0))
    h.braid([on(0, 50, .03), on(0, 22, .08), on(180, 20, .1), on(180, 56, .12), v(0, .8, -.15), v(0, .82, -.7)], .32, links=9, taper=.4)
    for sd in BOTH:
        for a0, w in ((26, .2), (52, .2)):
            h.braid([on(sd * a0, 52, .02), on(sd * (a0 + 34), 48, .07), on(sd * 130, 62, .09), at(sd * 156, -.02, .12), v(sd * .22, .82, -.6)], w, links=7, taper=.3)
        h.drape(sd * 96, -.6, .3, root=v(0, 0, .6), h=.05)


@style("ElvenHalf", "Elven half braid", "Braids", dye="white", skin="#f1d3b8")
def _(h):
    h.cap("soft", .055)
    long_back(h, -1.9, width=.36)
    side_fall(h)
    chest_locks(h, -1.1, azs=(66,), width=.26)
    t = at(180, .22, .16)
    for sd in BOTH:
        h.braid([v(sd * .03, -.42, .60), on(sd * 44, 46, .09), on(sd * 90, 58, .11), on(sd * 135, 66, .13), t], .19, links=9, taper=.1, tie=False, end=0)
    h.ring(t + v(0, .03, 0), v(0, 1, -.2), .09, .08)
    h.braid([t + v(0, .06, -.03), v(0, .88, -.2), v(0, .86, -.9)], .22, links=6)


@style("BoxBraids", "Box braids", "Braids", dye="black", skin="#7c5233")
def _(h):
    h.cap("soft", .06)
    crown_rows(h, .05)
    box_braids(h, 40, -1.35)


def box_braids(h, count, z1, r=.056, beads=False):
    for az, pol in h.scalp(count, "soft"):
        f = min(az % 360, 360 - az % 360)
        side = 1 if math.sin(math.radians(az)) >= 0 else -1
        taz = side * max(f, 60)
        end = max(z1, -.57) if 72 < abs(taz) < 112 else z1 + h.r(-.06, .06)
        pts = [on(az, max(pol - 3, 0), .06), on(taz * .5 + side * f * .5, 62, .1), at(taz, .12, .09)] + h.hang(taz, -.12, end, h.r(.05, .12), steps=3)
        h.rope(pts, r, r * .8, n=12, sides=4, knobs=.24, twist=1.2, shade=(.7, 1, .9))
        if beads and h.rng.random() < .5:
            h.ring(pts[-1] + v(0, 0, .08), v(0, 0, 1), r * .95, .09, sides=6)


@style("BraidBob", "Braided bob", "Braids", dye="black", skin="#4e321f")
def _(h):
    h.cap("soft", .06)
    crown_rows(h, .05)
    box_braids(h, 40, -.5, beads=True)


def cornrows(h, rows, z_end, tails, r=.055):
    """Rows plaited flat to the scalp from the hairline to the nape."""
    h.cap("soft", .022, channel="Stubble", rings=9, segs=40, shade=(.62, .75))
    for i in range(rows):
        x = (i / (rows - 1) - .5) * 2
        a0 = x * 74
        z0 = float(np.interp(abs(a0), [k[0] for k in LINE["soft"]], [k[1] for k in LINE["soft"]]))
        d0, d1 = at(a0, z0 + .02), at(180 - x * 58, -.38 + .06 * abs(x))
        d0, d1 = d0 / np.linalg.norm(d0), d1 / np.linalg.norm(d1)
        path = [bend(d0, d1, q, .0 if q == 0 else .035) for q in (0, .06, .2, .35, .5, .65, .8, 1)]
        if tails:
            path += [v(x * .46, .68, -.62), v(x * .46, .70, z_end)]
        h.rope(path, r, r * .8, n=24 if tails else 19, sides=5, knobs=.26, push=False, shade=(.85, 1, .9))
        if tails:
            h.ring(path[-1] + v(0, 0, .1), v(0, 0, 1), r * .95, .08, sides=6)


@style("Cornrows", "Cornrows", "Braids", dye="black", skin="#7c5233")
def _(h):
    cornrows(h, 11, 0, False, .062)


@style("CornrowTails", "Cornrows with tails", "Braids", dye="black", skin="#4e321f")
def _(h):
    cornrows(h, 11, -1.15, True)


# ==== Curls ===================================================================================
def afro(h, size, centre, count, knot, face_z=.36):
    pts = []
    for i in range(count):
        z = 1 - (i + .5) / count * 1.72
        a = i * 2.39996
        r = math.sqrt(max(0, 1 - z * z))
        p = v(math.cos(a) * r * size[0], math.sin(a) * r * size[1], z * size[2]) + v(*centre)
        if p[1] < -.18 and p[2] < face_z and abs(p[0]) < .62:
            continue
        pts.append(p)
    def cut(p):
        if p[1] < -.25 and p[2] < face_z + .08 and abs(p[0]) < .68:
            return v(p[0], -.25, p[2])
        return p
    h.blob(centre, [s * .97 for s in size], .02, 8, 14, 3, cut=cut)
    h.curls(pts, knot, shade=(.5, 1.0))


@style("Afro", "Afro", "Curls", dye="black", skin="#4e321f")
def _(h):
    h.cap("soft", .06)
    afro(h, (.95, .92, .86), (0, .08, .30), 210, .125)


@style("ShortAfro", "Short natural", "Curls", dye="black", skin="#7c5233")
def _(h):
    h.cap("soft", .07)
    crown_curls(h, 150, .088, .085, inset=1)


@style("AfroPuffs", "Afro puffs", "Curls", dye="black", skin="#7c5233")
def _(h):
    h.cap("soft", .035)
    for sd in BOTH:
        t = surface(direction(sd * 110, 46), .05)
        h.gather(t, [sd * a for a in (5, 22, 40, 58, 78, 98, 118, 138, 156, 173)], width=.28, roots=parted(sd)[2:])
        n = normal(t) + v(0, 0, .5)
        n /= np.linalg.norm(n)
        h.ring(t + n * .03, n, .15, .09)
        c = t + n * .34
        h.blob(c, .29, .02, 6, 10, 3)
        for i in range(50):
            z = 1 - (i + .5) / 50 * 1.85
            a = i * 2.39996
            r = math.sqrt(max(0, 1 - z * z))
            h.curls([c + v(math.cos(a) * r, math.sin(a) * r, z) * .30], .09)


@style("CurlyTop", "Curly top fade", "Curls", dye="chestnut", skin="#a87650")
def _(h):
    h.cap("soft", .02, channel="Stubble", rings=9, shade=(.8, .95))
    pts = []
    for i in range(80):
        r = .60 * math.sqrt((i + .5) / 80)
        a = i * 2.39996
        x, y = math.cos(a) * r, math.sin(a) * r - .05
        pts.append(v(x, y, .755 - .62 * r * r + h.r(-.03, .05)))
    h.blob((0, -.03, .47), (.57, .57, .25), .03, 6, 12, 3)
    h.curls(pts, .10)
    for i in range(9):
        a = math.radians(-52 + i * 13)
        h.coil([v(math.sin(a) * .55, -math.cos(a) * .55, .60), v(math.sin(a) * .70, -math.cos(a) * .70, .56), v(math.sin(a) * .70, -math.cos(a) * .70, .30 + h.r(-.04, .04))], .05, .034, turns=1.5, n=9)


@style("CurlyCrop", "Curly crop", "Curls", dye="auburn", skin="#e2b48f")
def _(h):
    h.cap("soft", .08)
    crown_curls(h, 130, .10, .11, inset=2)
    for i in range(7):
        az = -45 + i * 15
        h.coil([on(az, 44, .1), at(az, .36, .13), at(az, .2 + h.r(-.04, .04), .08)], .05, .036, turns=1.4, n=9)


@style("CurlyBob", "Curly bob", "Curls", dye="brown", skin="#7c5233")
def _(h):
    h.cap("soft", .06)
    for sd in BOTH:
        for j, (hh, z, az0) in enumerate(((.03, -.48, 62), (.075, -.38, 70), (.12, -.18, 66))):
            for az in ring(7 - j, az0, 174):
                curly(h, [on(sd * az, 14 + 10 * j, .07 + .05 * j), on(sd * az, 52, hh + .05), at(sd * az, .15, hh + .07), at(sd * az, z + h.r(-.06, .06), hh + .04)], .24, .06, 2.2, n=10)
    h.tier(ring(8), 2, 40, .3, (.08, .12), thick=.1, twist=30)
    for az in ring(7, -46, 46):
        curly(h, [on(az, 24, .1), on(az, 48, .15), at(az, .22 + h.r(-.04, .04), .08)], .2, .04, 1.4, n=8)


@style("Ringlets", "Ringlets", "Curls", dye="auburn", skin="#f1d3b8")
def _(h):
    parting(h)
    for sd in BOTH:
        for i, az in enumerate((174, 154, 134, 114, 95, 77, 61)):
            z0 = (.16, .30, .08, .24, .12, .28, .10)[i]  # where the straight hair turns to curl: never one line
            h.lock([v(-sd * .02, .3 - i * .1, .615), on(sd * az, 52, .07), at(sd * az, z0 + .08, .09), at(sd * az, z0 - .20, .08)], .32, n=6, tip=.15)
            z1 = -.58 if 70 < az < 112 else -1.2 - .1 * (i % 2)
            h.coil(h.hang(sd * az, z0, z1, .1), .09, .068, turns=3.8 if z1 < -.7 else 2.2, n=26 if z1 < -.7 else 15, shrink=.4)
        for az in (164, 124, 86):
            h.lock([v(-sd * .02, .2 - (164 - az) * .005, .63), on(sd * az, 50, .10), at(sd * az, .22, .12), at(sd * (az + 4), .02, .11)], .26, n=6)


@style("LongCurls", "Long curls", "Curls", dye="black", skin="#a87650")
def _(h):
    h.cap("soft", .10)
    for sd in BOTH:
        for j in range(2):
            for i, az in enumerate(((174, 154, 134, 114, 94, 76, 60), (164, 144, 124, 102, 80))[j]):
                z1 = -.54 if 70 < az < 112 else -1.4 + .28 * j
                pts = [v(-sd * .02, .28 - i * .11, .61 + .04 * j), on(sd * az, 50, .10 + .07 * j), at(sd * az, .15, .12 + .07 * j)] + h.hang(sd * az, -.15, z1, .09 + .08 * j, flare=.05, steps=3)
                curly(h, pts, .27, .07, 3.4 if z1 < -.7 else 2.0, n=15 if z1 < -.7 else 10)
    for az in ring(5, -40, 40):
        curly(h, [on(az, 18, .08), on(az * 1.3, 48, .15), at(az * 1.7, .25, .12), at(az * 1.9, .05, .08)], .2, .04, 1.6, n=9)


@style("BantuKnots", "Bantu knots", "Curls", dye="black", skin="#4e321f")
def _(h):
    h.cap("soft", .035)
    for az, pol in h.scalp(15, "soft", inset=12):
        p = on(az, pol, .02)
        n = normal(p)
        u = np.cross(n, [.3, .2, 1])
        u /= np.linalg.norm(u)
        w = np.cross(n, u)
        path = []
        for k in range(15):
            q = k / 14
            a, rr = q * 2 * math.pi * 2.4, .115 * (1 - .8 * q)
            path.append(p + (u * math.cos(a) + w * math.sin(a)) * rr + n * (.02 + .17 * q))
        h.rope(path, .055, .04, n=14, sides=4, knobs=.06, push=False, shade=(.7, .95, 1))
        for k in range(4):
            a = math.radians(k * 90 + 20)
            q = p + (u * math.cos(a) + w * math.sin(a)) * .2
            h.lock([surface(q / np.linalg.norm(q), .02), p + n * .05], .23, .05, n=3, section="blade", root=.8, tip=.4, h=-.02)


# ==== Locs ====================================================================================
@style("ShortLocs", "Short locs", "Locs", dye="black", skin="#7c5233")
def _(h):
    h.cap("soft", .06)
    for az, pol in h.scalp(76, "soft", inset=3):
        p = on(az, pol, .02)
        n = normal(p)
        o = n + v(h.r(-.3, .3), h.r(-.3, .2), .1)
        q = p + o * .18
        e = q + v(n[0] * .16, n[1] * .16, -.18)
        h.rope([p, q, e], .062, .05, n=5, sides=5, knobs=.14)


@style("LongLocs", "Long locs", "Locs", dye="brown", skin="#4e321f")
def _(h):
    h.cap("soft", .06)
    crown_rows(h, .07, 7, knobs=.12, sides=5, reach=True)
    locs(h, 40, -1.45)


def locs(h, count, z1, r=.075):
    for az, pol in h.scalp(count, "soft"):
        f = min(az % 360, 360 - az % 360)
        side = 1 if math.sin(math.radians(az)) >= 0 else -1
        taz = side * max(f, 60)
        end = max(z1, -.56) if 72 < abs(taz) < 112 else z1 + h.r(-.12, .16)
        pts = [on(az, max(pol - 3, 0), .06), on(taz * .5 + side * f * .5, 60, .12), at(taz, .12, .1)] + h.hang(taz, -.12, end, h.r(.05, .15), wave=(.02, 1.5, h.r(0, 1)), steps=3)
        h.rope(pts, r, r * .72, n=10, sides=5, knobs=.12)
        if h.rng.random() < .3:
            k = pts[-2] * .5 + pts[-1] * .5
            h.ring(k, pts[-1] - pts[-2], r * 1.02, .08, sides=7)


@style("LocTail", "Tied locs", "Locs", dye="black", skin="#7c5233")
def _(h):
    h.cap("soft", .035)
    t = surface(direction(180, 44), .1)
    for az in ring(17):
        z = float(np.interp(min(az, 360 - az), [0, 46, 72, 100, 120, 180], [.40, .34, .0, -.06, -.3, -.46]))
        p0 = at(az, z, .0)
        d0, td = p0 / np.linalg.norm(p0), t / np.linalg.norm(t)
        h.rope([p0] + [surface((d0 * (1 - s) + td * s) / np.linalg.norm(d0 * (1 - s) + td * s), .05 + .04 * s) for s in (.35, .7, 1)], .075, .06, n=7, sides=5)
    ax = v(0, .75, .62)
    h.ring(t + ax * .05, ax, .17, .11)
    h.pivot = t
    for i in range(11):
        a = i * 2.4
        o = v(math.cos(a), 0, math.sin(a)) * .09 * math.sqrt(i / 5)
        h.rope([t + ax * .06 + o * .5, v(0, .84, .72) + o, v(0, 1.0, .25) + o * 1.5, v(0, .96, -.4) + o * v(1.7, 1, 0), v(0, .86, -1.05 + h.r(-.15, .15)) + o * v(1.8, 1, 0)], .065, .045, n=9, sides=5, channel="Swing", push=False)


@style("LocFade", "Locs over a fade", "Locs", dye="chestnut", skin="#a87650")
def _(h):
    fade_sides(h)
    for az, pol in h.scalp(34, "top", inset=2):
        p = on(az, pol, .03)
        side = 1 if p[0] >= -.12 else -1
        a = h.r(18, 88) * side if p[1] < .15 else h.r(90, 170) * side
        h.rope([p, p * 1.12 + v(0, 0, .12), on(a, 58, .19), at(a, .06 + h.r(-.12, .1), .12)], .065, .05, n=8, sides=5, knobs=.14)


# ==== Warrior =================================================================================
@style("Mohawk", "Mohawk", "Warrior", dye="crimson")
def _(h):
    h.cap("soft", .02, channel="Stubble", rings=10, segs=48, shade=(.8, .95))
    for i in range(13):
        t = i / 12
        pol = 50 - t * 150
        p = on(0 if pol >= 0 else 180, abs(pol), .0)
        n = normal(p)
        L = .24 + .36 * math.sin(math.pi * min(1, t * .95 + .12))
        for x in (-.05, .05):
            q = p + v(x, 0, 0)
            h.lock([q - n * .06, q + n * L * .5 + v(x * .5, .03, 0), q + n * L + v(-x * .8, .12, .03 - .1 * t)], .26, .13, n=5, root=.95, belly=.25, push=False, face=v(1 if x > 0 else -1, 0, 0))


@style("LibertySpikes", "Spiked crest", "Warrior", dye="moss")
def _(h):
    h.cap("soft", .02, channel="Stubble", rings=10, segs=48, shade=(.8, .95))
    for i in range(9):  # overlapping from the forehead to the nape
        pol = 45 - i * 19.5
        p = on(0 if pol >= 0 else 180, abs(pol), -.05)
        n = normal(p)
        L = (.46, .60, .72, .80, .80, .74, .64, .52, .40)[i]
        h.rope([p, p + n * L * .5, p + n * L], .20, .010, n=5, sides=6, knobs=.0, push=False, shade=(.6, .95, 1))
        for sd in BOTH:
            q = p + v(sd * .13, 0, 0)
            h.lock([q, q + n * L * .3 + v(-sd * .02, 0, 0), q + n * L * .62 + v(-sd * .07, 0, 0)], .16, .08, n=4, root=.9, push=False, face=v(sd, 0, 0))


@style("WarHawk", "Long warhawk", "Warrior", dye="black", skin="#a87650")
def _(h):
    H = lambda x, y: .04 + .18 * max(0, 1 - (abs(x) / .3) ** 2) * float(smooth(-.62, -.3, y))
    h.cap("soft", .02, channel="Stubble", rings=10, segs=48, shade=(.8, .95))
    h.cap("band", lambda x, y, z: H(x, y) * float(smooth(-.2, .3, z)) + .03, rings=9)
    for i in range(6):
        y = -.44 + i * .15
        for x in (-.18, 0, .18):
            strip(h, (x, x * .8, x * .7), (y, y + .16, y + .38), H, .2, .09, n=6, extra=.05, root=.7, start=top(x, y - .08, .02), tip=.1)
    for j in range(2):
        for x in ((-.28, -.1, .1, .28), (-.19, 0, .19))[j]:
            strip(h, (x * .7, x * .9), (.10 + .1 * j, .40), H, .25, .09, n=9, extra=.03 + .04 * j, root=.6, end=(at(180 - x * 60, .1, .10 + .04 * j), v(x * 1.2, .78 + .03 * j, -.4), v(x * 1.3, .74 + .05 * j, -1.25 + .2 * abs(x) + .15 * j)))


@style("HalfShaved", "Half shaved", "Warrior", dye="silver", skin="#c79a6e")
def _(h):
    h.cap("soft", .02, channel="Stubble", rings=10, segs=48, shade=(.8, .95))
    for i in range(9):
        y = -.38 + i * .1
        az = -(48 + i * 14.5)
        z = -.58 if 74 < -az < 112 else (-1.30, -.82, -1.12, -.95, -1.42, -.86, -1.2, -.98, -1.34)[i]
        w, a = (.22, .40, .28)[i % 3], h.r(0, 1)
        h.lock([top(.26, y, .0), top(.08, y, .06 + .02 * (i % 2)), on(az, 46, .10 + .05 * (i % 2)), at(az, .12, .09 + .05 * (i % 2))] + h.hang(az, -.12, z, .06 + .05 * (i % 2), wave=(.045, 1.2, a), steps=3), w + .08, n=10, root=.6)
    for i in range(8):
        y = -.38 + i * .11
        az = -(56 + i * 16)
        h.lock([top(.24, y, .0), top(.0, y, .05), on(az, 50, .07), at(az, .0, .05), at(az, -.40, .04)], .36, n=8, root=.6)
    h.lock([top(.24, -.40, .0), on(-12, 40, .10), on(-34, 48, .13), at(-52, .24, .12), at(-60, -.05, .08)], .24, .08, n=7, root=.6)


@style("Chonmage", "Shaven-crown topknot", "Warrior", dye="black", skin="#e2b48f")
def _(h):
    line = [(0, .8), (60, .8), (66, .3), (74, .0), (86, .02), (100, .0), (118, -.28), (150, -.44), (180, -.46)]
    h.cap([(0, .42), (62, .30), (68, .1), (74, .0), (86, .0), (100, -.02), (118, -.28), (150, -.44), (180, -.46)], .012, channel="Stubble", rings=10, segs=48, shade=(.95, 1.0))
    t = surface(direction(180, 40), .08)
    h.gather(t, [66, 78, 92, 106, 122, 138, 154, 172, 190, 206, 222, 238, 254, 268, 282, 294], width=.27, h=.05)
    h.ring(t + v(0, .0, .03), v(0, .5, 1), .1, .1)
    for i in range(5):
        x = (i - 2) * .045
        h.lock([t + v(x * .6, .02, .06), t + v(x, .10, .20), t + v(x, -.08, .26), t + v(x * 1.2, -.42, .24 - abs(x))], .13, .07, n=7, push=False, face=v(0, 0, 1), tip=.3)


@style("WarBraids", "War braids", "Warrior", dye="red", skin="#e2b48f")
def _(h):
    h.cap("soft", .05)
    t = at(180, .0, .1)
    for sd in BOTH:
        for i, (az, z) in enumerate(((10, .41), (38, .37), (62, .12))):
            h.braid([at(sd * az, z, .0), on(sd * (az + 30), 48 + i * 16, .06), on(sd * (125 + i * 8), 58 + i * 14, .08), at(sd * (158 + i * 4), -.1 - i * .08, .1), v(sd * (.12 + i * .13), .80, -.62), v(sd * (.12 + i * .13), .76, -1.15 + i * .08)], .25, links=10, taper=.35, sides=5)
        for az in (100, 124, 150):
            h.tier([sd * az], 84, 140, .3, (.03, .03), over=5)
    h.tier(ring(10, 90, 270), 4, 60, .3, (.04, .04), thick=.05)


@style("DreadHawk", "Loc crest", "Warrior", dye="black", skin="#4e321f")
def _(h):
    h.cap("soft", .02, channel="Stubble", rings=10, segs=48, shade=(.8, .95))
    h.cap("band", .05)
    for i in range(24):
        t = i / 23
        pol = 46 - t * 105
        az = 0 if pol >= 0 else 180
        x = h.r(-.16, .16)
        p = on(az, abs(pol), .02) + v(x, 0, -abs(x) * .3)
        n = normal(p)
        if t < .75:
            pts = [p, p + n * .13 + v(x * .3, .03, .02), v(x * 1.6, .55 + .2 * h.r(0, 1), .62 + h.r(-.05, .1)), v(x * 2.2, .86, .1), v(x * 2.4, .80, -.75 + h.r(-.2, .2))]
        else:
            pts = [p, p + n * .16, v(x * 2, .84, -.2), v(x * 2.2, .80, -.95)]
        h.rope(pts, .062, .045, n=9, sides=5)


@style("BeadedElder", "Elder's beaded locks", "Warrior", dye="white", skin="#7c5233")
def _(h):
    h.cap("high", .05)
    long_back(h, -1.35, a=112, inner=False, outer=5, width=.32)
    side_fall(h, (-.58,), azs=(94,))
    for sd in BOTH:
        for i, (az, x) in enumerate(((62, .62), (52, .48))):
            pts = [v(-sd * .02, -.34 - i * .06, .59), on(sd * az, 54, .08), at(sd * az, .1, .1)] + h.hang(sd * az, -.12, -1.2 + i * .15, .1 + .02 * i, steps=3)
            h.braid(pts, .18, links=8, taper=.2, sides=5)
            for z in (-.35, -.8):
                q = min(pts, key=lambda p: abs(p[2] - z))
                h.ring(q, v(0, 0, 1), .08, .08, sides=7)


# ==== More of everything ======================================================================
@style("Shaggy", "Over the eyes", "Short", dye="ash", skin="#a87650")
def _(h):
    h.cap("soft", .06)
    short_sides(h, height=.06, width=.3)
    h.tier(ring(12, 0, 330), 4, 70, .32, (.05, .09), thick=.1, twist=22, lift=.03)
    h.fringe(ring(7, -50, 50), .04, .29, h=.08, uneven=.05, sweep=6)
    h.fringe((-30, -6, 20), .14, .26, h=.12, uneven=.04, sweep=-10)


@style("Feathered", "Feathered wings", "Medium", dye="blond", skin="#e2b48f")
def _(h):
    h.cap("soft", .06)
    long_back(h, -.8, a=126, inner=False, outer=4, width=.36)
    for sd in BOTH:
        for i, (az, z) in enumerate(((44, .16), (60, -.02), (78, -.2), (98, -.36))):
            h.lock([v(-sd * .02, -.42 + i * .13, .59), on(sd * az * .7, 42, .13), at(sd * az, .3, .19), at(sd * (az + 10), z, .13), at(sd * (az + 26), z - .1, .24)], .33, .1, n=9)


@style("SpikyLong", "Long wild spikes", "Long", dye="black", skin="#e2b48f")
def _(h):
    h.cap("soft", .07)
    for az, pol in h.scalp(30, "soft", inset=16):
        f = min(az % 360, 360 - az % 360)
        if f < 46 and pol > 30:
            continue
        p = on(az, pol, .0)
        n = normal(p)
        L = .55 if pol < 50 else .5
        h.lock([p, p + n * L * .4 + v(0, .06, .02), p + n * L * .72 + v(0, .16, -.06), p + n * L * .9 + v(0, .26, -.24)], .36, .16, n=6, root=.9, belly=.25, push=False)
    for sd in BOTH:
        for az, z in ((172, -1.35), (150, -1.2), (128, -.95)):
            h.lock([on(sd * az, 70, .05), at(sd * az, -.1, .12)] + h.hang(sd * az, -.4, z, .12, flare=.12, steps=2), .38, .14, n=7)
        h.lock([on(sd * 56, 46, .03), at(sd * 64, .2, .1), at(sd * 66, -.3, .1), at(sd * 60, -.52, .05)], .26, n=7)
    h.fringe((-34, -12, 10, 34), .15, .27, h=.07, uneven=.07)


@style("LowTied", "Tied low and long", "Tails", dye="black", skin="#f1d3b8")
def _(h):
    h.cap("soft", .05)
    t = v(0, .74, -.55)
    for sd in BOTH:
        for i, az in enumerate((172, 150, 128, 106, 84, 66)):
            h.lock([v(-sd * .02, .28 - i * .13, .60), on(sd * az, 54, .06), at(sd * (az + (180 - az) * .15), .1, .07), at(sd * (az + (180 - az) * .45), -.28, .08), t + v(sd * .03, 0, .02)], .33, .09, n=8, tip=.4)
    h.ring(t, v(0, -.1, 1), .13, .1)
    tress(h, t + v(0, 0, -.05), [v(0, .76, -.85), v(0, .75, -1.3), v(0, .72, -1.95)], 7, .27, .11)


@style("BubbleTail", "Banded ponytail", "Tails", dye="raven", skin="#e2b48f")
def _(h):
    t = surface(direction(180, 48), .09)
    slick(h, t, 20)
    pts = [t + v(0, .06, .04), v(0, .92, .50), v(0, 1.0, .1), v(0, .96, -.35), v(0, .88, -.8), v(0, .82, -1.2)]
    h.pivot = t
    h.ring(pts[0], v(0, .9, .4), .13, .09)
    for i in range(5):
        a, b = pts[i], pts[i + 1]
        r = .17 - .018 * i
        d = (b - a) / np.linalg.norm(b - a)
        u = v(1, 0, 0)
        w = np.cross(d, u)
        for k in range(6):
            an = k * math.pi / 3
            o = u * math.cos(an) + w * math.sin(an)
            h.lock([a + o * .05, (a + b) / 2 + o * r, b + o * .05], r * 1.35, r * .4, n=5, root=.45, tip=.45, belly=.5, channel="Swing", push=False, face=o)
        h.ring(b, d, .09, .07)
    tress(h, pts[-1], [v(0, .81, -1.32), v(0, .80, -1.5)], 4, .15, .05, n=4)


@style("HighBraid", "High braided tail", "Tails", dye="crimson", skin="#7c5233")
def _(h):
    t = surface(direction(180, 34), .08)
    slick(h, t, 20)
    ax = v(0, .5, .86)
    h.ring(t + ax * .06, ax, .15, .12)
    h.pivot = t
    h.braid([t + ax * .12, v(0, .60, .92), v(0, .98, .62), v(0, 1.02, 0), v(0, .9, -.7), v(0, .82, -1.6)], .36, links=12, channel="Swing", taper=.5)


@style("CurlyTail", "Curly ponytail", "Tails", dye="chestnut", skin="#7c5233")
def _(h):
    t = surface(direction(180, 44), .09)
    slick(h, t, 20)
    ax = v(0, .75, .62)
    h.ring(t + ax * .05, ax, .14, .1)
    h.pivot = t
    for i in range(13):
        a = i * 2.4
        r = .03 + .075 * math.sqrt(i)
        o = v(math.cos(a) * r, 0, math.sin(a) * r)
        curly(h, [t + ax * .08 + o * .2, v(0, .84, .72) + o, v(0, 1.02, .25) + o * v(1.4, 1.3, 1), v(0, .94, -.40 - .07 * (i % 4)) + o * v(1.5, 1, .4)], .2, .06, 2.4, channel="Swing", push=False)


@style("SideBun", "Side bun", "Buns", dye="chestnut", skin="#4e321f")
def _(h):
    parting(h, x=-24, end=.0, tuck=34)
    t = at(132, -.12, .06)
    h.gather(t, [-152, -130, -108, -86, -66, 158, 180, 200, 100, 80, 62], width=.3, h=.05, roots=[(-60, 24), (-100, 28), (-140, 34), (180, 40)])
    for i in range(5):
        h.lock([top(-.22, -.42 + i * .1, .02), on(24 + i * 14, 42, .09), at(56 + i * 11, .24, .10), at(92 + i * 6, .04, .10), t], .28, .09, n=8, tip=.4, root=.35)
    ax = v(math.sin(math.radians(132)), -math.cos(math.radians(132)), -.1)
    h.bun(t + ax * .15, ax, .24, wraps=8, flat=.8)


@style("BunUndercut", "Undercut with a knot", "Buns", dye="blond", skin="#c79a6e")
def _(h):
    h.cap("soft", .02, channel="Stubble", rings=9, shade=(.8, .95))
    h.cap("top", .03)
    t = surface(direction(180, 34), .07)
    h.gather(t, ring(16), line="top", width=.29, h=.05)
    ax = v(0, .55, 1)
    h.ring(t + ax * .03, ax, .13, .09)
    h.bun(t + ax * .17, ax, .18, wraps=7)


@style("DutchBraids", "Boxer braids", "Braids", dye="blond", skin="#e2b48f")
def _(h):
    h.cap("soft", .035)
    for sd in BOTH:
        path = [at(sd * 20, .40, -.01), top(sd * .26, -.34, .05), top(sd * .33, .0, .06), top(sd * .30, .40, .06), at(sd * 152, .1, .08), at(sd * 156, -.25, .1), v(sd * .24, .76, -.62), v(sd * .24, .72, -1.25)]
        for i, y in enumerate((-.34, -.14, .06, .26, .44)):
            q = top(sd * .32, y, .035)
            h.lock([top(sd * .01, y - .08, .0), q], .24, .06, n=4, root=.7, tip=.5, h=0)
            az = 56 + i * 24
            h.lock([at(sd * az, .22 - .1 * i, .0), on(sd * (az + 4), 58, .045), q], .28, .07, n=5, root=.7, tip=.5, h=0)
        h.lock([at(sd * 168, -.44, .0), at(sd * 158, -.2, .06)], .3, .06, n=4, root=.8, tip=.5)
        h.lock([at(sd * 130, -.34, .0), at(sd * 150, .0, .07)], .3, .06, n=4, root=.8, tip=.5)
        h.braid(path, .26, links=13, taper=.35, sides=5)


@style("RowsLoose", "Side rows, loose top", "Braids", dye="red", skin="#a87650")
def _(h):
    h.cap("soft", .022, channel="Stubble", rings=9, segs=40, shade=(.62, .75))
    for i in range(4):
        z0, a0 = (.36, .20, .05, -.08)[i], (52, 62, 70, 80)[i]
        d0, d1 = at(a0, z0), at(180 - i * 3, .16 - i * .15)
        h.rope([bend(d0 / np.linalg.norm(d0), d1 / np.linalg.norm(d1), q, .035 if q else 0) for q in (0, .1, .3, .5, .7, .9, 1)], .058, .05, n=16, sides=5, knobs=.26, push=False, shade=(.85, 1, .9))
    for j in range(2):
        for i in range(8 - j):
            y = -.40 + i * .12 + j * .06
            az = -(54 + i * 16.5 + j * 7)  # clear of the eye
            z = -.54 if 70 < -az < 114 else (-.80, -1.2, -.92, -1.05, -.78, -1.25, -.9, -1.1)[(i + 3 * j) % 8]
            h.lock([top(.30, y, .0), top(.08, y, .08 + .04 * j), on(az, 46, .11 + .05 * j), at(az, .12, .10 + .05 * j)] + h.hang(az, -.12, z + .14 * j, .08 + .04 * j, wave=(.05, 1.2, h.r(0, 1)), steps=3), .26 + .1 * (i % 2), n=9, root=.5)


@style("FroHawk", "Coiled crest", "Curls", dye="black", skin="#a87650")
def _(h):
    h.cap("soft", .02, channel="Stubble", rings=10, segs=48, shade=(.8, .95))
    core, pts = [], []
    for i in range(12):
        t = i / 11
        pol = 44 - t * 142
        p = on(0 if pol >= 0 else 180, abs(pol), .0)
        n = normal(p)
        L = .20 + .16 * math.sin(math.pi * min(1, t + .1))
        for x in (-.27, -.14, 0, .14, .27):
            pts.append(p + n * (L * (1 - (abs(x) / .40) ** 2)) + v(x, 0, 0))
            pts.append(p + n * (L * .55 * (1 - (abs(x) / .40) ** 2)) + v(x * 1.15, .05, 0))
    h.cap([(0, .41), (12, .43), (24, .505), (45, .56), (90, .575), (135, .55), (155, .4), (168, .0), (180, -.08)], lambda x, y, z: .22 * max(0, 1 - (abs(x) / .36) ** 2), rings=9)
    h.curls(pts, .105)


@style("DrillCurls", "Noble ringlets", "Curls", dye="blond", skin="#f1d3b8")
def _(h):
    h.cap("soft", .035)
    for sd in BOTH:
        t = surface(direction(sd * 112, 62), .08)
        h.gather(t, [sd * a for a in (6, 24, 42, 58, 76, 94, 112, 130, 150, 171)], width=.29, roots=parted(sd))
        ax = v(sd * .8, .1, .2)
        h.ring(t + ax * .04, ax, .12, .08)
        for k, (dx, dy, z, r) in enumerate(((.24, -.04, -.95, .12), (.14, .20, -.70, .10), (.16, -.26, -.62, .09))):
            a = t + ax * .08
            path = [a, v(sd * .74, dy + .1, .16), v(sd * (.60 + dx), dy + .08, -.15), v(sd * (.58 + dx), dy + .06, z)]
            h.coil(path, r, r * .72, turns=3.4 if k == 0 else 2.6, n=28 if k == 0 else 21, shrink=.6, hand=sd)
    bangs(h, .19, n=7, spread=42, uneven=.03, tip=.15, width=.24)


@style("Twists", "Two-strand twists", "Locs", dye="chestnut", skin="#4e321f")
def _(h):
    h.cap("soft", .06)
    crown_rows(h, .06, 7, twist=4)
    for az, pol in h.scalp(44, "soft", inset=3):
        f = min(az % 360, 360 - az % 360)
        side = 1 if math.sin(math.radians(az)) >= 0 else -1
        taz = side * max(f, 26)
        z = .24 if f < 50 else -.12 if f < 100 else -.34
        h.rope([on(az, max(0, pol - 4), .05), on(taz * .4 + side * f * .6, min(pol + 26, 74), .13), at(taz, max(z + .15, .1), .12), at(taz, z + h.r(-.05, .05), .08)], .06, .045, n=8, sides=4, knobs=.2, twist=4)


@style("RatTail", "Prentice's lock", "Cropped", dye="brown", skin="#e2b48f")
def _(h):
    h.cap("soft", .035, rings=8, segs=44)
    h.tier(ring(16), 22, 66, .25, (.02, .03), thick=.035, twist=10)
    h.tier(ring(9), 2, 40, .26, (.03, .035), thick=.035, twist=10)
    short_sides(h, height=.02)
    t = at(150, -.3, .04)
    h.braid([t, v(.36, .70, -.52), v(.38, .68, -1.0)], .13, links=7, taper=.25, end=.1)


@style("Halo", "Seer's drape", "Long", dye="silver", skin="#4e321f")
def _(h):
    parting(h)
    long_back(h, -2.1, width=.36, wave=(.03, 1, 0))
    side_fall(h)
    loop = [on(a, 58 - 4 * math.cos(math.radians(a)), .125 + .055 * (1 - math.cos(math.radians(a))) / 2) for a in ring(24)]
    h.rope(loop + loop[:2], .026, .026, n=26, sides=4, knobs=0, channel="Tie", push=False)  # the circlet, one unbroken band
    for sd in BOTH:
        for az in (30, 62, 96):
            q = on(sd * az, 58 - 4 * math.cos(math.radians(az)), .14)
            h.ring(q, normal(q), .035, .05, sides=6)
        chest = v(sd * .55, -.62, -1.2)
        h.braid([v(-sd * .02, -.36, .60), on(sd * 58, 52, .08), at(sd * 60, .05, .1), at(sd * 58, -.4, .1), v(sd * .54, -.66, -.75), chest], .16, links=10, taper=.2, sides=5)


@style("DruidMane", "Hedge-witch's tangle", "Warrior", dye="moss", skin="#c79a6e")
def _(h):
    h.cap("soft", .08)
    for sd in BOTH:
        for i, az in enumerate((174, 152, 130, 108, 86, 68)):
            z = -.54 if 74 < az < 112 else -1.3 + h.r(-.2, .15)
            pts = [v(-sd * .02, .3 - i * .12, .62), on(sd * az, 50, .13), at(sd * az, .12, .16)] + h.hang(sd * az, -.12, z, .12, flare=.06, wave=(.07, 1.5, h.r(0, 1)), steps=4)
            if i % 2:
                h.rope(pts, .085, .06, n=11, sides=5, knobs=.16)
                if z < -.7:
                    h.ring(pts[-2], v(0, 0, 1), .085, .09, sides=6)
            else:
                h.lock(pts, .38, n=9)
        for az in (162, 140, 118, 96, 76):
            h.lock([v(0, .1, .64), on(sd * az, 46, .18), at(sd * az, .1, .2), at(sd * (az + h.r(-8, 8)), h.r(-.45, -.25), .2)], .34, n=7)
    h.fringe((-38, -16, 8, 32), .16, .28, h=.09, uneven=.06, sweep=8)
