"""Curls, afros, locs, rows and warrior crests. Dependencies: curls.py, panels.py, strands.py, short_styles.py, tied_styles.py, kit.py."""
from __future__ import annotations

import math

import numpy as np

import kit
from kit import at, bend, direction, normal, on, top
from panels import CURTAIN, _mix, around, drape, ends, fringe, gather_guides, gathered, tail, upper, v
from short_styles import clipped, crest, spikes
from curls import curl_shell, plait, ringlet, sphere
from strands import between, braid, flow, mirror, tubes
from tied_styles import half_gather

LOOKS: dict = {}


def look(name):
    def wrap(fn):
        LOOKS[name] = fn
        return fn
    return wrap


# ---- tight curls ---------------------------------------------------------------------------------
def curly(h, n, height, line="soft", bump=.05, **kw):
    """Tight curls all over the scalp down to the hairline. height = number or f(point) of the body under them."""
    room = lambda d: h.line_pol(math.degrees(math.atan2(d[0], -d[1])), line) - math.degrees(math.acos(min(1, d[2])))

    def place(d, up):
        p = kit.surface(d)
        k = float(kit.smooth(-1, 13, room(d)))
        n = normal(p)
        return kit.raised(p + n * (up * (.35 + .65 * k) - .014 * (1 - k)), (height(p) if callable(height) else height) * k)

    curl_shell(h, [d for d in sphere(n, -.8) if room(d) > 5], place, bump, keep=lambda d: room(d) > -1.5,
               flat=[direction(a, h.line_pol(a, line)) for a in range(0, 360, 9)], **kw)


@look("Afro")
def _(h):
    h.cap("soft", .05, segs=36, rings=7, shade=(.5, .5))
    size, c = v(.95, .92, .86), v(0, .08, .30)
    window = lambda p: (abs(p[0]) / .60) ** 4 + (abs(p[2] + .22) / .60) ** 4 if p[1] < -.2 else 9  # the face, under 1 inside

    def edge(a, k):  # direction of a point on the edge of the face
        x, z = math.sin(a), math.cos(a)
        f = k * (abs(x) ** 4 + abs(z) ** 4) ** -.25
        d = v(x * f * .60, 0, z * f * .60 - .22 - c[2]) / size
        d[1] = -math.sqrt(max(.02, 1 - d[0] ** 2 - d[2] ** 2))
        return d

    def place(d, up):
        p = c + d * size
        if window(p) < .97:
            return v(p[0], -.30, p[2])
        return p + d / size * up * min(1, .3 + (window(p) - 1) * .8)

    ring = [edge(math.radians(a), k) for k in (.97, 1.03) for a in range(-130, 131, 10)]
    curl_shell(h, [d for d in sphere(160) if window(c + d * size) > 1.5], place, .085, flat=ring)


@look("ShortAfro")
def _(h):
    curly(h, 230, .06, bump=.055)


@look("AfroPuffs")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    for s in (1, -1):
        T = half_gather(h, s, 112, 48, lift=.09)
        n = normal(on(s * 112, 44)) + v(0, 0, .45)
        n /= np.linalg.norm(n)
        h.ring(T + n * .03, n, .15, .08, sides=12)
        c = T + n * .33
        curl_shell(h, sphere(62), lambda d, up: c + d * (.29 + up), .055)


# Hairline of curls that tumble over the forehead.
TUMBLE = [(0, .27), (14, .22), (27, .29), (40, .23), (52, .25), (62, .14), (72, .0), (84, .0), (100, -.06), (120, -.3), (150, -.44), (180, -.46)]


@look("CurlyTop")
def _(h):
    clipped(h)
    line = [(0, .29), (14, .24), (27, .31), (40, .27), (52, .37), (62, .43)] + kit.LINE["top"][4:]
    curly(h, 230, lambda p: .05 + .17 * max(0, 1 - (p[0] ** 2 + p[1] ** 2) / .40), line, .085)


@look("CurlyCrop")
def _(h):
    curly(h, 170, .085, TUMBLE, .075)


@look("FroHawk")
def _(h):
    clipped(h)
    line = [(0, .41), (12, .43), (24, .505), (45, .56), (90, .575), (135, .55), (155, .4), (168, .0), (180, -.10)]
    H = lambda p: .25 * max(0, 1 - (p[0] / .38) ** 2) * float(kit.smooth(-.30, .20, p[2])) + .02
    curly(h, 400, H, line, .06)


@look("BantuKnots")
def _(h):
    h.cap("soft", .03, segs=44, rings=9, shade=(.60, .58))
    for a, p in ((0, 34), (-52, 40), (52, 40), (-100, 44), (100, 44), (180, 12), (-146, 46), (146, 46), (180, 62), (-118, 84), (118, 84), (-158, 98), (158, 98)):
        q, n = on(a, p, .02), normal(on(a, p, 0))
        ringlet(h, [q - n * .04, q + n * .07, q + n * .16, q + n * .25], (.17, .16, .115, .06), 3, segs=9, body=.80, root=.66)


# ---- ringlets ------------------------------------------------------------------------------------
@look("CurlyBob")
def _(h):
    drape(h, .10, .06, full=.12, clumps=(2, 7), taper=.75, tip=.2, curl=0, tuck=.05, rings=10, depth=.05, lengths=(1, .93), first=62)
    for i, a in enumerate(range(-168, 181, 24)):  # two loose rows of round curls
        if abs(a) > 60:
            z = -.40 - .10 * (i % 2)
            ringlet(h, [on(a, 46, .04), at(a, .24, .13), at(a, (z + .2) / 2, .18), at(a, z, .13)], (.05, .14, .16, .15, .08), 2.7, segs=9, hand=1 if a > 0 else -1, body=.68)
    for a, z in ((-52, .02), (-28, .16), (-4, .20), (20, .17), (46, .06)):
        ringlet(h, [on(a * .6, 34, .06), on(a * .85, 52, .10), at(a, z, .07)], (.05, .125, .13, .11, .06), 2.4, segs=8, hand=1 if a > 0 else -1, body=.68)


@look("LongCurls")
def _(h):
    drape(h, -1.20, -1.55, full=.15, clumps=(3, 7), taper=.74, gather=.55, groups=4, wave=(.075, 3.4, .1), drift=.27, rings=25, depth=.075, curl=.2,
          lengths=(1, .90, .97, .86), fade=.2)


@look("Ringlets")
def _(h):
    drape(h, -.30, -.34, full=.13, clumps=(2, 7), taper=.80, tip=.2, tuck=.05, rings=13, curl=0, depth=.05, lengths=(1, .93))
    fall = lambda s, a, z: [at(s * a, .12, .02), at(s * a, -.08, .09)] + ends(s * a, z, .11, a > 90)
    for s in (1, -1):
        for a, z in ((62, -1.05), (84, -1.25), (108, -1.10), (134, -1.35), (160, -1.45)):
            ringlet(h, fall(s, a, z), (.05, .11, .12, .115, .11, .07), 6.5, segs=7, hand=s, body=.66)


@look("DrillCurls")
def _(h):
    h.cap("soft", .03, segs=32, rings=7, shade=(.56, .56), inset=3)
    for s in (1, -1):
        T = half_gather(h, s, 112, 62, lift=.09, clumps=7)
        n = v(s, .08, .25)
        h.ring(T + n * .05, n, .13, .09, sides=12)
        for line, R, t in (([T + n * .05, T + v(s * .17, -.04, .03), v(s * .90, -.42, -.10), v(s * .80, -.74, -.56), v(s * .74, -.74, -1.30)], (.03, .16, .165, .15, .12, .06), 7),
                           ([T + n * .05, T + v(s * .16, .08, .03), v(s * .96, .32, -.02), v(s * .98, .36, -.50)], (.03, .14, .13, .11, .06), 4.5)):
            ringlet(h, line, R, t, segs=9, hand=s, body=.66)
    fringe(h, .20, 44, 4, taper=.6, tip=0)


@look("CurlyTail")
def _(h):
    T = gathered(h, 180, 40, lift=.11)
    h.pivot = T
    n = v(0, .75, .62)
    h.ring(T + n * .05, n, .14, .10, sides=12)
    for i in range(7):  # round curls spilling from the band, the inner ones longer
        a, r = i * 2.4, .06 + .10 * math.sqrt(i)
        o = v(math.cos(a) * r, 0, math.sin(a) * r)
        end = v(0, .96, -.86 + .20 * (i % 3)) + o * v(1.5, .9, .3)
        end[1] = max(end[1], .80)
        ringlet(h, [T + n * .07 + o * .3, v(0, .86, .66) + o * v(1, .7, .9), v(0, 1.0, .22) + o * v(1.4, 1, .9), end], (.03, .14, .16, .14, .06), 4.2, segs=8,
                hand=1 if i % 2 else -1, body=.68, channel="Swing")


# ---- locs ----------------------------------------------------------------------------------------
def cropped_strands(h, tiers, r, twist=0, **kw):
    """Even strands hanging all round from the crown. tiers: (polar angle of the roots, height, end at the back, at the temple, count).
    twist = turns of two strands wound round each other."""
    for pol, full, zb, zs, n in tiers:
        side = []
        for a in (0, 34, 64, 90, 116, 148):
            z = float(np.interp(a, [0, 40, 66, 95, 130, 180], [max(zs, .26), max(zs, .24), zs, zs - .03, (zs + zb) / 2, zb]))
            side.append([on(a, pol, .02), on(a, (pol + 46) / 2, full * .9), on(a, 50, full), at(a, max(z + .10, (z + .36) / 2), full), at(a, z, full * .55)])
        g = side + [[on(180, pol, .02), on(180, (pol + 46) / 2, full * .9), on(180, 50, full), at(180, (zb + .36) / 2, full), at(180, zb, full * .55)]] + mirror(side[1:])[::-1]
        g.append(g[0])
        if twist:
            for i, line in enumerate(between(g, n + 1, .0, (1, .88, .96, .84))[:-1]):
                ringlet(h, line, (r * .7, r, r, r * .85), twist, starts=2, segs=6, body=.66, open_=.5, phase=i, root=.56)
            continue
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
        [top(-.02, -.47, .01), on(24, 49, .075), at(47, .16, .085), at(57, -.18, .08), v(.40, -.75, -.72), v(.28, -.78, -1.42)],
        [top(-.02, -.30, .05), on(62, 46, .09), at(80, .12, .11), at(84, -.22, .15), v(.70, -.78, -.72), v(.62, -.78, -1.42)],
        [top(-.02, -.10, .08), on(100, 45, .10), at(108, .10, .13), at(104, -.24, .18), v(.98, -.70, -.72), v(.95, -.76, -1.42)],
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
    cropped_strands(h, ((22, .10, -.36, -.06, 17), (4, .19, .0, .08, 12)), .09, twist=2.4)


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
    h.cap(CURTAIN, lambda x, y, z: .085 - .045 * float(kit.smooth(.35, .55, z)), segs=30, rings=6, shade=(.42, .42))
    long = z < -.62
    side = [upper(a, .11) + ends(a, z + (.1 if a < 100 else 0), .11, True) for a in (93, 134)]
    lines = between(around(side, upper(180, .11) + ends(180, z, .11, True)), back_count, lengths=(1, .94, .98, .91))
    for s in (1, -1):
        lines += between([upper(s * a, .11) + ends(s * a, z + (.1 if long else 0), .11, False) for a in (57, 78, 98)], front_count, lengths=(1, .94, .98, .91))
    for i, line in enumerate(lines):
        c = plait(h, line, .21 if long else .205, 16 if long else 10, root=.56)
        if bead and i % 2 == 0:
            h.ring(c[76], c[80] - c[72], .075, .07, sides=8)


@look("BraidBob")
def _(h):
    plaits(h, -.52, 11, 4, bead=True)


def rows(h, xs, width, links, end=(58, -.38), tail=None):
    """Plaits lying flat on the head from the forehead to the nape; xs = -1 (left ear) .. 1 (right ear)."""
    for x in xs:
        a0 = x * 74
        d0, d1 = direction(a0, h.line_pol(a0) + 2), direction(180 - x * end[0], math.degrees(math.atan2(kit.rho_at(end[1] + .06 * abs(x)), end[1] + .06 * abs(x))))
        line = [bend(d0, d1, q, .022) for q in (0, .06, .2, .35, .5, .65, .8, 1)]
        if tail:
            line += [v(x * .46, .70, -.62), v(x * .44, .72, tail)]
        c = plait(h, line, width, links, flat=.27, taper=.85, root=.62, tuft=.04)
        if tail:
            h.ring(c[80], c[83] - c[77], width * .42, .08, sides=8)


@look("Cornrows")
def _(h):
    clipped(h)
    rows(h, np.linspace(-1, 1, 11), .20, 25)


@look("CornrowTails")
def _(h):
    clipped(h)
    rows(h, np.linspace(-1, 1, 9), .235, 30, tail=-1.15)


@look("RowsLoose")
def _(h):
    clipped(h)
    rows(h, (.58, .77, .96), .19, 18, end=(40, -.10))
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
    tail(h, [T, T + v(0, .03, .13), T + v(0, -.10, .23), T + v(0, -.38, .19), T + v(0, -.62, .17)], (.07, .085, .10, .105, .075), clumps=5, tie=0, rings=10, tip=.15, taper=.6, lengths=(1, .94), channel="Hair")


@look("WarBraids")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    T, g = gather_guides(h, 180, 60, "soft", lift=.09, high=.07)
    flow(h, g[::-1], 11, depth=.03, rings=9, taper=.75, tip=.5, curl=0, root=.6, sheen=.4, lengths=(1,), fade=.35, over=.5, widths=_mix(11))
    for x, a, w in ((0, 0, .32), (1.3, 46, .30), (-1.3, -46, .30)):
        s, m = (1 if x > 0 else -1), abs(x)
        p = [on(a, h.line_pol(a) - 3, -.02), on(a * 1.1, h.line_pol(a) - 12, .035), on(s * (abs(a) + 26) if x else 0, 40 + m * 5 if x else 20, .05), on(s * (118 + m * 6) if x else 180, 44 + m * 9 if x else 18, .06), at(s * (164 - m * 8) if x else 180, .14 - m * .06, .11), at(s * (168 - m * 9) if x else 180, -.24, .15),
             v(x * .19, .80, -.66), v(x * .20, .76, -1.25 + .1 * m)]
        c = plait(h, p, w * 1.35, 21, flat=.27, taper=.62, root=.66, tuft=.07)
        h.ring(c[82], c[85] - c[79], w * .33, .08, sides=10)


@look("BeadedElder")
def _(h):
    drape(h, -1.05, -1.45, full=.115, clumps=(2, 7), taper=.72, gather=.25)
    for s in (1, -1):  # one long plait of the elders on each side, hung with bronze
        line = [top(-s * .02, -.42, .03), on(s * 42, 46, .11), at(s * 54, .12, .13), at(s * 56, -.24, .13), v(s * .50, -.74, -.72), v(s * .47, -.78, -1.45)]
        braid(h, line, .24, turns=6, taper=.75, end=.14, sides=5)
        p = kit.spline(line, 40)
        for i in (17, 25, 32):
            h.ring(p[i], p[i + 1] - p[i - 1], .10, .075, sides=10)
