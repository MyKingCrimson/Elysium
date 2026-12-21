"""Curls, afros, locs, rows and warrior crests. Dependencies: panels.py, strands.py, short_styles.py, tied_styles.py, kit.py."""
from __future__ import annotations

import math

import numpy as np

import kit
from kit import at, bend, direction, normal, on, top
from panels import CURTAIN, _mix, around, drape, ends, fringe, gather_guides, gathered, tail, upper, v
from short_styles import clipped, crest, spikes
from strands import braid, flow, mirror, pebbles, tubes
from tied_styles import half_gather

LOOKS: dict = {}


def look(name):
    def wrap(fn):
        LOOKS[name] = fn
        return fn
    return wrap


# ---- tight curls ---------------------------------------------------------------------------------
def ball(n, low=-1.0):
    """n even directions over a sphere, from the top down to the height low."""
    out = []
    for i in range(n):
        z = 1 - (i + .5) / n * (1 - low)
        r, a = math.sqrt(max(0, 1 - z * z)), i * 2.39996
        out.append(v(math.cos(a) * r, math.sin(a) * r, z))
    return out


def scalp(h, n, height, line="soft", inset=5):
    """Even points over the scalp inside the hairline, raised by height(p) or a number."""
    out = []
    for d in ball(n, -.75):
        az, pol = math.degrees(math.atan2(d[0], -d[1])), math.degrees(math.acos(d[2]))
        if pol < h.line_pol(az, line) - inset:
            p = on(az, pol, 0)
            out.append(p + normal(p) * (height(p) if callable(height) else height))
    return out


def shell(h, height, line="soft", shade=(.55, .62)):
    """A smooth raised cap: the body under tight curls. height(x, y, z) above the head."""
    h.cap(line, height, segs=30, rings=8, shade=shade)


@look("Afro")
def _(h):
    h.cap("soft", .05, segs=36, rings=7, shade=(.5, .5))
    size, c = v(.93, .90, .84), v(0, .08, .30)
    face = lambda p: p[1] < -.30 and p[2] < .40 and abs(p[0]) < .60
    cut = lambda p: v(p[0], max(p[1], -.30), p[2]) if face(p) else p
    h.blob(c, size * .985, 0, 12, 22, 3, cut=cut, shade=(.5, .62))
    P, N = [], []
    for d in ball(190, -.86):
        p = c + d * size
        if not face(p + d * .02):
            P.append(p - d * .01)
            N.append(d / size)
    pebbles(h, P, .125, N, height=.40, sides=5)


@look("ShortAfro")
def _(h):
    shell(h, .075)
    pebbles(h, scalp(h, 205, .07), .098, height=.42, sides=5)


@look("AfroPuffs")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    for s in (1, -1):
        T = half_gather(h, s, 112, 48, lift=.09)
        n = normal(on(s * 112, 44)) + v(0, 0, .45)
        n /= np.linalg.norm(n)
        h.ring(T + n * .03, n, .15, .08, sides=12)
        c = T + n * .33
        h.blob(c, .295, 0, 8, 14, 3, shade=(.5, .6))
        d = ball(46)
        pebbles(h, [c + q * .29 for q in d], .108, d, height=.42, sides=5)


def curly_front(h, out, z):
    """Curls tumbling over the forehead, in two loose rows."""
    P = [at(a + o, y + .03 * math.sin(a), k) for y, k, o in ((z + .14, out + .02, 0), (z + .03, out, 7)) for a in range(-49, 50, 14)]
    pebbles(h, P, .125, height=.55)


@look("CurlyTop")
def _(h):
    clipped(h)
    H = lambda x, y, z=0: .06 + .14 * max(0, 1 - (x * x + y * y) / .40)
    h.cap("top", H, segs=30, rings=7, shade=(.52, .6))
    pebbles(h, scalp(h, 150, lambda p: H(p[0], p[1]) - .005, "top", 2), .115, height=.5)
    curly_front(h, .11, .29)


@look("CurlyCrop")
def _(h):
    shell(h, .085)
    pebbles(h, scalp(h, 135, .085), .122, height=.52)
    curly_front(h, .10, .26)


@look("FroHawk")
def _(h):
    clipped(h)
    H = lambda x, y, z=.6: .25 * math.sqrt(max(0, 1 - (x / .34) ** 2)) * float(kit.smooth(-.30, .20, z)) + .02 if abs(x) < .34 else -.02
    line = [(0, .41), (12, .43), (24, .505), (45, .56), (90, .575), (135, .55), (155, .4), (168, .0), (180, -.10)]
    h.cap(line, H, segs=60, rings=9, shade=(.5, .58))
    P = [p for p in scalp(h, 260, lambda p: H(*p) - .01, line, 0) if abs(p[0]) < .36]
    pebbles(h, P, .115, height=.5)


@look("BantuKnots")
def _(h):
    h.cap("soft", .03, segs=44, rings=9, shade=(.60, .58))
    for a, p in ((0, 34), (-52, 40), (52, 40), (-100, 44), (100, 44), (180, 12), (-146, 46), (146, 46), (180, 62), (-118, 84), (118, 84), (-158, 98), (158, 98)):
        q = on(a, p, .02)
        n = normal(on(a, p, 0))
        line = [q - n * .03, q + n * .06, q + n * .15, q + n * .235]
        tubes(h, [line, [p_ + v(.001, 0, 0) for p_ in line]], 1, .165, rings=12, sides=10, coil=2.6, coil_from=.0, groove=True, shrink=.55, thin=1, lengths=(1,), sheen=2, root=.66)


# ---- ringlets ------------------------------------------------------------------------------------
@look("CurlyBob")
def _(h):
    h.cap(CURTAIN, .05, segs=36, rings=8, shade=(.45, .45))
    g = lambda full, z, first, root: around([[*upper(a, full, 0, False)[:3], at(a, .16, full), at(a, (z + .16) / 2, full * 1.15), at(a, z, full * .8)] for a in (first, 80, 104, 134)],
                                            [*upper(180, full)[:3], at(180, .16, full), at(180, (z + .16) / 2, full * 1.15), at(180, z, full * .8)])
    tubes(h, g(.12, -.50, 58, 0), 13, .115, rings=17, coil=2.6, coil_from=.35, shrink=.25, root=.5, lengths=(1, .95, .98))
    tubes(h, g(.21, -.14, 66, 0), 10, .115, rings=14, coil=2.0, coil_from=.30, shrink=.25, root=.55, lengths=(1, .90, .96))
    f = [[top(t * .14, -.16, .05), on(t * 40, 36, .10), on(t * 48, 50, .12), at(t * 52, .20 - .05 * abs(t), .05)] for t in (-1, -.5, 0, .5, 1)]
    tubes(h, f, 6, .085, rings=11, coil=1.4, coil_from=.3, shrink=.3, root=.55, lengths=(1, .9, .96))


def ringlets(h, z, count, R, turns, full=.12, start=.30, front=3, wide=(.40, .90), part=0.0, **kw):
    """Long hair hanging in corkscrews: over the back and in front of each shoulder."""
    side = lambda s: [upper(s * a, full, part) + ends(s * a, z + (.2 if a < 100 else .04), full, True) for a in (93, 132)]
    k = dict(rings=round(turns * 5.2) + 5, coil=turns, coil_from=start, shrink=.35, root=.5, lengths=(1, .90, .97, .86), sheen=.18)
    k.update(kw)
    tubes(h, side(1) + [upper(180, full, part) + ends(180, z, full, True)] + side(-1)[::-1], count, R, **k)
    for s in (1, -1):
        tubes(h, [upper(s * a, full, part, True) + ends(s * a, z + .30, full, False) for a in (58, 78, 98)], front, R * .95, **k)


@look("Ringlets")
def _(h):
    h.cap(CURTAIN, .03, segs=30, rings=6, shade=(.45, .45))
    drape(h, -.02, -.12, full=.15, clumps=(2, 5), taper=.7, tip=.2, tuck=.09, rings=13, inner=False)
    k = dict(rings=24, sides=6, coil=4.4, coil_from=.05, groove=True, shrink=.45, thin=.9, root=.62, sheen=2, lengths=(1, .93, .97))
    fall = lambda a, z: [at(a, .12, .06)] + ends(a, z, .10, True)
    tubes(h, [fall(100, -1.15), fall(135, -1.35), fall(180, -1.45), fall(-135, -1.35), fall(-100, -1.15)], 6, .165, **k)
    for s in (1, -1):
        g = [at(s * 68, .10, .05), at(s * 68, -.20, .08), v(s * .56, -.70, -.70), v(s * .54, -.74, -1.25)]
        tubes(h, [g, [p + v(.001, 0, 0) for p in g]], 1, .165, **k)


@look("LongCurls")
def _(h):
    h.cap(CURTAIN, .05, segs=36, rings=8, shade=(.42, .42))
    ringlets(h, -1.40, 9, .135, 3.4, full=.13, start=.22)
    f = [[top(t * .14, -.20, .06), on(t * 40, 34, .12), on(t * 50, 48, .14), at(t * 58, .18, .09), at(t * 62, .02, .05)] for t in (-1, -.6, .6, 1)]
    tubes(h, f, 4, .10, rings=12, coil=1.6, coil_from=.3, shrink=.3, root=.5)


@look("DrillCurls")
def _(h):
    h.cap("soft", .03, segs=32, rings=7, shade=(.56, .56), inset=3)
    for s in (1, -1):
        T = half_gather(h, s, 112, 62, lift=.09, clumps=7)
        n = v(s, .08, .25)
        h.ring(T + n * .05, n, .13, .09, sides=12)
        for line, R, t in (([T + n * .05, T + v(s * .17, -.04, .03), v(s * .92, -.42, -.10), v(s * .82, -.76, -.56), v(s * .78, -.76, -1.30)], .23, 5),
                           ([T + n * .05, T + v(s * .16, .08, .03), v(s * .98, .34, -.02), v(s * 1.0, .38, -.50)], .18, 3)):
            tubes(h, [line, [p + v(0, .001, 0) for p in line]], 1, R, rings=t * 6, sides=8, coil=t, coil_from=.06, groove=True, shrink=.66, thin=.5, lengths=(1,), sheen=2, root=.62)
    fringe(h, .20, 44, 4, taper=.6, tip=0)


@look("CurlyTail")
def _(h):
    T = gathered(h, 180, 40, lift=.11)
    h.pivot = T
    n = v(0, .75, .62)
    h.ring(T + n * .05, n, .14, .10, sides=12)
    for i in range(11):
        a, r = i * 2.4, .05 + .085 * math.sqrt(i)
        o = v(math.cos(a) * r, 0, math.sin(a) * r)
        line = [T + n * .06 + o * .2, v(0, .84, .66) + o * v(1, .6, .8), v(0, 1.0, .25) + o * v(1.3, 1, .9), v(0, .94, -.40 - .10 * (i % 4)) + o * v(1.3, 1, .3)]
        line[-1][1] = max(line[-1][1], .80)
        tubes(h, [line, [p + v(.001, 0, 0) for p in line]], 1, .125, rings=15, coil=2.6, coil_from=.18, shrink=.3, lengths=(1,), channel="Swing", root=.52, sides=5)


# ---- locs ----------------------------------------------------------------------------------------
def cropped_strands(h, tiers, r, **kw):
    """Even strands hanging all round from the crown. tiers: (polar angle of the roots, height, end at the back, at the temple, count)."""
    for pol, full, zb, zs, n in tiers:
        side = []
        for a in (0, 34, 64, 90, 116, 148):
            z = float(np.interp(a, [0, 40, 66, 95, 130, 180], [max(zs, .26), max(zs, .24), zs, zs - .03, (zs + zb) / 2, zb]))
            side.append([on(a, pol, .02), on(a, (pol + 46) / 2, full * .9), on(a, 50, full), at(a, max(z + .10, (z + .36) / 2), full), at(a, z, full * .55)])
        g = side + [[on(180, pol, .02), on(180, (pol + 46) / 2, full * .9), on(180, 50, full), at(180, (zb + .36) / 2, full), at(180, zb, full * .55)]] + mirror(side[1:])[::-1]
        g.append(g[0])
        k = dict(rings=9, root=.52, lengths=(1, .88, .96, .84), inset=.0, sides=5)
        k.update(kw)
        tubes(h, g, n + 1, r, **k)


def crown_side(x, az, drop, up=.13):
    """A guide of the back hair: it rises out of the hair beside the parting and rolls straight back over the crown,
    so the parting fades out under it instead of ending in a point. The outer guides slip under the side hair."""
    if abs((az + 180) % 360 - 180) < 115:
        return [top(x, -.20, .0), top(x * 1.12, -.08, up * .55), on(az, 54, up * .7)] + drop
    return [top(x, -.24, -.01), top(x * 1.1, -.02, up * .92), top(x * 1.35, .24, up), on(az, 54, up * .75)] + drop


@look("LongLocs")
def _(h):
    h.cap(CURTAIN, .05, segs=40, rings=9, shade=(.48, .48))
    front = [
        [top(-.02, -.47, .01), on(24, 49, .075), at(47, .16, .085), at(57, -.18, .08), v(.40, -.60, -.72), v(.28, -.62, -1.42)],
        [top(-.02, -.30, .05), on(62, 46, .09), at(80, .12, .11), at(84, -.22, .15), v(.70, -.60, -.72), v(.62, -.62, -1.42)],
        [top(-.02, -.10, .08), on(100, 45, .10), at(108, .10, .13), at(104, -.24, .18), v(.98, -.53, -.72), v(.95, -.62, -1.42)],
    ]
    side = [
        crown_side(.44, 92, [at(98, .10, .10), at(106, -.26, .15), v(.86, .60, -.78), v(.80, .60, -1.60)], .07),
        crown_side(.24, 138, [at(141, .10, .13), at(143, -.26, .17), v(.46, .64, -.80), v(.44, .62, -1.66)], .07),
    ]
    back = around(side, crown_side(.0, 180, [at(180, .10, .13), at(180, -.26, .17), v(0, .66, -.80), v(0, .62, -1.70)], .07))
    under = [[np.array(p) * (.95, .95, 1) for p in g] for g in back]
    flow(h, under, 3, depth=.03, rings=6, taper=.9, tip=.6, root=.40, curl=0, lengths=(.72,), sheen=2)
    lines = tubes(h, back, 13, .088, rings=13, gather=.2, groups=4, wave=(.015, 1.5), root=.5, lengths=(1, .82, .93, .74, .88))
    beads = [lines[1], lines[5], lines[11]]
    for m in (list, mirror):  # four thick locs hang apart over each shoulder
        lines = tubes(h, m(front), 4, .098, rings=13, wave=(.015, 1.5), root=.5, lengths=(1, .76, .90, .68))
        beads.append(lines[0])
    for line in beads:
        a, b = line[-4], line[-3]
        h.ring((a + b) / 2, b - a, .096, .10, sides=10)


@look("ShortLocs")
def _(h):
    h.cap("soft", .05, segs=36, rings=7, shade=(.45, .45))
    cropped_strands(h, ((22, .10, -.34, -.02, 21), (4, .19, .02, .10, 15)), .088)


@look("Twists")
def _(h):
    h.cap("soft", .05, segs=36, rings=7, shade=(.45, .45))
    cropped_strands(h, ((22, .10, -.36, -.06, 19), (4, .19, .0, .08, 13)), .092, coil=2.2, rings=13, shrink=.3)


@look("LocTail")
def _(h):
    h.cap("soft", .03, segs=40, rings=8, shade=(.45, .45), inset=2)
    T, g = gather_guides(h, 180, 42, "soft", lift=.13, high=.09, peak=0)
    tubes(h, g[:-1], 22, .078, rings=9, root=.52, lengths=(1,), sheen=.4, shrink=.25, inset=.0, sides=5, thin=.25)
    n = v(0, .75, .62)
    h.ring(T + n * .05, n, .17, .11, sides=12)
    h.pivot = T
    for i in range(10):
        a, r = i * 2.4, .10 * math.sqrt(i / 5)
        o = v(math.cos(a), 0, math.sin(a)) * r
        line = [T + o * .5, v(0, .84, .66) + o, v(0, 1.0, .22) + o * 1.5, v(0, .92, -.45) + o * v(1.7, .6, 0), v(0, .84, -1.15) + o * v(1.7, .3, 0)]
        tubes(h, [line, [p + v(.001, 0, 0) for p in line]], 1, .082, rings=12, root=.52, channel="Swing", lengths=((1, .84, .93, .78)[i % 4],), sides=5)


@look("LocFade")
def _(h):
    clipped(h)
    h.cap("top", .04, segs=32, rings=6, shade=(.45, .45))
    cropped_strands(h, ((24, .08, .12, .16, 17), (4, .15, .20, .22, 13)), .092)


@look("DreadHawk")
def _(h):
    clipped(h)
    h.cap("band", lambda x, y, z: .02 + .15 * max(0, 1 - (x / .30) ** 2) * float(kit.smooth(-.1, .3, z) * kit.smooth(-.50, -.15, y)), segs=44, rings=9, shade=(.45, .45))
    for j, (y0, dz, n, w) in enumerate(((.10, .0, 6, .30), (-.20, .11, 5, .24), (-.46, .21, 4, .18))):  # three rows laid over one another
        g = [[top(x * w, y0, .0), top(x * w * 1.05, y0 + .16, .09 + dz), top(x * w * 1.1, .34, .08 + dz), on(180 - x * 30, 50, .08 + dz), v(x * .30, .76 + dz * .7, -.05), v(x * .34, .74 + dz * .6, -.60), v(x * .32, .70 + dz * .6, -1.25 + dz)] for x in (-1, 0, 1)]
        tubes(h, g, n, .082, rings=14, root=.52, lengths=(1, .84, .94, .78), wave=(.012, 1.4))


# ---- plaits in rows --------------------------------------------------------------------------------
@look("BoxBraids")
def _(h):
    plaits(h, -1.35, 9, 3)


def plaits(h, z, back_count, front_count, bead=False):
    h.cap(CURTAIN, .05, segs=30, rings=6, shade=(.42, .42))
    long = z < -.62
    side = [upper(a, .11) + ends(a, z + (.1 if a < 100 else 0), .11, True) for a in (93, 134)]
    k = dict(knobs=13 if long else 8, root=.52, sides=4, shrink=.25, sheen=.2 if long else .35, lengths=(1, .94, .98, .91))
    lines = tubes(h, around(side, upper(180, .11) + ends(180, z, .11, True)), back_count, .098 if long else .088, **k)
    for s in (1, -1):
        lines += tubes(h, [upper(s * a, .11) + ends(s * a, z + (.1 if long else 0), .11, False) for a in (57, 78, 98)], front_count, .092 if long else .088, **k)
    if bead:
        for line in lines[::2]:
            h.ring(line[-3], line[-2] - line[-4], .075, .07, sides=8)


@look("BraidBob")
def _(h):
    plaits(h, -.52, 11, 4, bead=True)


def rows(h, xs, end=(58, -.38), r=.066, **kw):
    """Plaits lying flat on the head from the forehead to the nape; xs = -1 (left ear) .. 1 (right ear)."""
    for x in xs:
        a0 = x * 74
        d0, d1 = direction(a0, h.line_pol(a0) + 2), direction(180 - x * end[0], math.degrees(math.atan2(kit.rho_at(end[1] + .06 * abs(x)), end[1] + .06 * abs(x))))
        line = [bend(d0, d1, q, .0 if q in (0, 1) and "tail" not in kw else .034) for q in (0, .06, .2, .35, .5, .65, .8, 1)]
        extra = kw.get("tail")
        if extra:
            line += [v(x * .46, .70, -.62), v(x * .44, .72, extra)]
        p = tubes(h, [line, [q + v(.001, 0, 0) for q in line]], 1, r, knobs=17 if extra else 12, thin=.35, flat=.6, sides=5, root=.62, lengths=(1,), shrink=.15, sheen=.25)[0]
        if extra:
            h.ring(p[-3], p[-2] - p[-4], r * 1.05, .08, sides=8)


@look("Cornrows")
def _(h):
    clipped(h)
    rows(h, np.linspace(-1, 1, 10), r=.074)


@look("CornrowTails")
def _(h):
    clipped(h)
    rows(h, np.linspace(-1, 1, 7), r=.092, tail=-1.15)


@look("RowsLoose")
def _(h):
    clipped(h)
    rows(h, (.62, .80, .98), end=(40, -.10), r=.066)
    swept(h, .24, wave=(.05, 1.8, .1))


def swept(h, p, z=-1.25, **kw):
    """Long hair from a parting far to one side (x = p), all of it falling over the other shoulder and side."""
    h.cap([(0, .5), (180, .5)], .0, segs=8, rings=2, shade=(.4, .4))
    g = [[top(p, -.47, .0), on(-14, 44, .09), on(-40, 52, .10), at(-56, .16, .10), at(-62, -.16, .10), v(-.46, -.60, -.70), v(-.42, -.65, z + .25)],
         [top(p, -.32, .03), top(.02, -.34, .10), on(-62, 46, .14), at(-78, .12, .14), at(-84, -.2, .16), v(-.72, -.61, -.70), v(-.66, -.66, z + .1)],
         [top(p, .04, .03), top(.02, .02, .10), on(-92, 46, .14), at(-100, .10, .14), at(-98, -.22, .17), v(-.94, -.50, -.68), v(-.86, -.63, z + .3)]]
    b = [[top(p, -.10, .02), top(.02, -.10, .09), on(-94, 46, .13), at(-104, .10, .14), at(-108, -.22, .17), v(-.90, .60, -.72), v(-.74, .68, z + .05)],
         [top(p, .16, .02), top(.02, .18, .10), on(-134, 48, .13), at(-136, .10, .14), at(-138, -.24, .17), v(-.58, .72, -.72), v(-.50, .74, z - .1)],
         [top(p, .40, .0), top(-.02, .42, .08), on(-172, 52, .11), at(-170, .10, .13), at(-168, -.24, .15), v(-.18, .74, -.74), v(-.24, .74, z)]]
    k = dict(depth=.065, rings=17, taper=.66, gather=.35, groups=2, curl=.15, sheen=.24, fade=.12)
    k.update(kw)
    flow(h, b, 5, over=.0, widths=(1.1, .8, 1.3, .7, 1.2), **k)
    flow(h, g, 4, over=.0, widths=(1.5, .8, 1.2, .8), tuck=(0, .03), **k)


@look("HalfShaved")
def _(h):
    clipped(h)
    swept(h, .22, z=-1.35)


@look("DutchBraids")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    for s in (1, -1):
        def out(k, lift):  # a point under the plait, front to nape
            if k < .7:
                y = -.40 + .86 * k / .7
                return top(s * (.25 + .06 * math.sin(math.pi * k / .7)), y, lift)
            return at(s * (150 + 6 * (k - .7)), .22 - 1.5 * (k - .7), lift)
        inner = [[top(s * .005, -.47 + .92 * q, .02), top(s * .10, -.47 + .92 * q + .02, .06), top(s * .20, -.45 + .93 * q + .04, .07), out(.02 + .68 * q, .05)] for q in (0, .25, .5, .75, 1)]
        inner += [[at(s * 179, z, .03), at(s * 174, z - .10, .07), at(s * 165, z - .18, .075), out(k, .05)] for z, k in ((.36, .85), (.10, .97), (-.18, 1.0))]
        outer = [[direction_at(h, s * a), on(s * (a + 2), h.line_pol(a) - (h.line_pol(a) - p) * .35, .08), on(s * (a + 4), h.line_pol(a) - (h.line_pol(a) - p) * .7, .10), out(k, .0)]
                 for a, p, k in ((5, 46, .0), (24, 46, .06), (44, 44, .16), (62, 42, .30), (82, 42, .44), (104, 46, .58), (124, 58, .74), (146, 84, .95))]
        k = dict(depth=.03, rings=7, taper=.95, tip=.8, curl=0, fade=.35, root=.62, sheen=.5, lengths=(1,))
        flow(h, inner if s > 0 else inner[::-1], 7, widths=(1.1, .8), **k)
        flow(h, outer if s > 0 else outer[::-1], 7, widths=(1.1, .8), **k)
        braid(h, [out(.0, .02), out(.15, .07), out(.4, .08), out(.68, .08), out(.85, .09), out(1.0, .13), v(s * .26, .76, -.66), v(s * .25, .73, -1.25)], .24, turns=6, taper=.65, sides=5)


def direction_at(h, a):
    return on(a, h.line_pol(a) + 1, .012)


# ---- warrior ---------------------------------------------------------------------------------------
@look("Mohawk")
def _(h):
    clipped(h)
    crest(h, (.26, .46, .58, .62, .56, .42, .24), width=.15, start=48, end=-100, locks=9, n=46, lean=.16)


@look("LibertySpikes")
def _(h):
    clipped(h)
    r = []
    for i, L in enumerate((.50, .66, .78, .84, .80, .68, .52)):
        pol = 44 - i * 23
        a = 0 if pol >= 0 else 180
        r.append((a, abs(pol), normal(on(a, abs(pol), 0)) * L + v(0, .02, 0), .20))
    spikes(h, r, 1.0, rings=8)


@look("WarHawk")
def _(h):
    clipped(h)
    h.cap("band", lambda x, y, z: .02 + .15 * max(0, 1 - (x / .30) ** 2) * float(kit.smooth(-.1, .3, z) * kit.smooth(-.50, -.15, y)), segs=44, rings=9, shade=(.45, .45))  # the body under the arch
    H = (.02, .20, .26, .24, .18, .13)
    g = []
    for x in (-1, -.5, 0, .5, 1):
        k = 1 - .45 * x * x
        g.append([on(x * 28, h.line_pol(0) - 2, .01), top(x * .24, -.40, H[1] * k), top(x * .27, -.16, H[2] * k), top(x * .28, .14, H[3] * k), top(x * .28, .42, H[4] * k),
                  at(180 - x * 30, .22, .13), at(180 - x * 32, -.16, .13), v(x * .34, .74, -.60), v(x * .34, .76, -1.0), v(x * .22, .74, -1.45)])
    flow(h, g[::-1], 7, depth=.08, rings=22, taper=.72, tip=0, gather=.4, groups=2, over=.5, widths=_mix(7), fade=.4, sheen=.18, root=.56, lengths=(1, .88, .96, .84))


@look("Chonmage")
def _(h):
    line = [(0, .42), (62, .30), (68, .1), (74, .0), (86, .0), (100, -.02), (118, -.28), (150, -.44), (180, -.46)]
    h.cap(line, .012, channel="Stubble", rings=10, segs=48, shade=(.95, 1.0))
    T, d = on(180, 38, .10), direction(180, 38)
    g = []
    for a in range(66, 295, 19):
        d0 = direction(a, h.line_pol(a, line) + 1)
        g.append([bend(d0, d, q, t) for q, t in ((0, .012), (.12, .045), (.35, .07), (.65, .085), (.97, .085))])
    flow(h, g[::-1], 12, depth=.035, rings=10, taper=.75, tip=.5, curl=0, root=.6, sheen=.45, lengths=(1,), fade=.35, over=.5, widths=_mix(12))
    h.ring(T + v(0, .0, .03), v(0, .5, 1), .10, .10, sides=12)
    tail(h, [T, T + v(0, .03, .13), T + v(0, -.10, .23), T + v(0, -.38, .19), T + v(0, -.62, .17)], (.07, .085, .10, .105, .075), clumps=5, tie=0, rings=10, tip=.6, taper=.9, lengths=(1,), channel="Hair")


@look("WarBraids")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    T, g = gather_guides(h, 180, 60, "soft", lift=.09, high=.07)
    flow(h, g[::-1], 11, depth=.03, rings=9, taper=.75, tip=.5, curl=0, root=.6, sheen=.4, lengths=(1,), fade=.35, over=.5, widths=_mix(11))
    for x, a, w in ((0, 0, .32), (1.3, 46, .30), (-1.3, -46, .30)):
        s, m = (1 if x > 0 else -1), abs(x)
        p = [on(a, h.line_pol(a) - 1, .02), on(s * (abs(a) + 26) if x else 0, 40 + m * 5 if x else 20, .075), on(s * (118 + m * 6) if x else 180, 44 + m * 9 if x else 18, .085), at(s * (164 - m * 8) if x else 180, .14 - m * .06, .11), at(s * (168 - m * 9) if x else 180, -.24, .15),
             v(x * .19, .80, -.66), v(x * .20, .76, -1.25 + .1 * m)]
        braid(h, p, w, turns=4.5, taper=.6, sides=5, end=.12)


@look("BeadedElder")
def _(h):
    drape(h, -1.05, -1.45, full=.115, clumps=(2, 7), taper=.72, gather=.25)
    for s in (1, -1):  # one long plait of the elders on each side, hung with bronze
        line = [top(-s * .02, -.42, .03), on(s * 42, 46, .11), at(s * 54, .12, .13), at(s * 56, -.24, .13), v(s * .50, -.74, -.72), v(s * .47, -.78, -1.45)]
        braid(h, line, .24, turns=6, taper=.75, end=.14, sides=5)
        p = kit.spline(line, 40)
        for i in (17, 25, 32):
            h.ring(p[i], p[i + 1] - p[i - 1], .10, .075, sides=10)
