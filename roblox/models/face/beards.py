"""Modelled beards and moustaches, built from the same broad ribbons as the hair.

Purpose: the register of facial hair and its shapes. Dependencies: the hair kit (../hair: kit, strands), numpy.
API: BEARDS[name] = { label, group, fn, hangs }, build(name, plate, part = all | beard | lip) -> kit.Hair (channels Hair, Tie, Stubble), MAX_TRIS.

Space: the hair's (studs round the centre of a 1.2-stud head, -y the face). The mouth is at z -.30, the torso's top at z -.6;
a long beard hangs at y -.72 to -.78, close to a shirt. A beard that hangs past the collar has a second shape for over a breastplate (build(name, plate=True)).
Few, broad ribbons with firm edges: a beard reads as cut planes, not as a bundle of tubes.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hair"))
from kit import Hair, at, smooth, spline  # noqa: E402
from strands import braid, flow, mirror  # noqa: E402

MAX_TRIS = 3200
SHIRT = -.53  # y a hanging beard lies against over a shirt
# the same over a breastplate: (z, y), just outside the Steel and Copper torsos
PLATE = [(-1.80, -1.00), (-1.60, -1.02), (-1.20, -1.07), (-1.05, -1.05), (-.90, -.95), (-.75, -.86), (-.62, -.72), (-.50, -.58)]
PLATE_DEPTH = .72  # a beard over plate is pressed this much flatter
SHARP = 34  # degrees: beards keep firmer edges than hair

# Where a beard starts on the skin, by azimuth: under the mouth, up to its corner, along the cheek to the ear.
FULL = [(0, -.415), (15, -.41), (24, -.33), (34, -.27), (50, -.24), (68, -.13), (84, .02), (92, .06)]
TRIM = [(0, -.42), (15, -.415), (24, -.35), (34, -.345), (50, -.36), (68, -.26), (84, -.06), (92, .02)]


def v(x, y, z):
    return np.array([x, y, z], float)


def line(keys, az):
    return float(np.interp(abs(az), [k[0] for k in keys], [k[1] for k in keys]))


def jawline(az, low, ear=92.0):
    """The lower edge of a beard on the skin: level under the chin, rising along the jaw to the ear."""
    t = min(1, max(0, (abs(az) - 40) / (ear - 40)))
    return low + (.02 - low) * t ** 1.5


def base(h, keys, reach=92.0, inner=0.0, low=-.60, thick=.035, channel="Hair", shade=(.60, .50), segs=22):
    """The ground of a beard: a closed skin over the jaw, so no slit between the ribbons ever shows the chin."""
    rows = 5
    sides = [(-reach, reach)] if not inner else [(-reach, -inner), (inner, reach)]
    for a0, a1 in sides:
        verts, shades, faces = [], [], []
        for i in range(segs + 1):
            az = a0 + (a1 - a0) * i / segs
            for j in range(rows + 1):
                t = j / rows
                z = line(keys, az)
                z += (min(z - .02, jawline(az, low)) - z) * t
                rim = i in (0, segs) or j == 0
                p = at(az, max(z, -.585), -.012 if rim else thick)
                if z < -.55:
                    p[2] = z
                verts.append(p)
                shades.append(shade[0] + (shade[1] - shade[0]) * t)
        for i in range(segs):
            for j in range(rows):
                k = i * (rows + 1) + j
                faces.append((k, k + 1, k + rows + 2, k + rows + 1))
        h.add(verts, faces, shades, channel)


def jaw(h, keys, hem, clumps, reach=88.0, out=.085, depth=.07, belly=.06, **kw):
    """Ribbons from the cheek line down over the jaw. hem(s) -> (x, y, z) of the tip, s from -1 (one ear) to 1 (the other).
    belly = how far the beard swells forward between the chin and its end."""
    guides = []
    for s in np.linspace(-1, 1, 9):
        az = s * reach
        z = line(keys, az)
        chin = at(az, max(-.52, z - .10), out)
        tip = np.asarray(hem(s), float)
        swell = v(chin[0] * 1.04 + (tip[0] - chin[0]) * .22, chin[1] + (tip[1] - chin[1]) * .3 - belly, chin[2] + (tip[2] - chin[2]) * .42)
        guides.append([at(az, z, -.005), at(az, (z + max(-.52, z - .10)) / 2, out * .75), chin, swell, tip])
    flow(h, guides, clumps, depth=depth, over=.5, sheen=kw.pop("sheen", .34), root=.58, fade=.35, **kw)


def ear_locks(h, keys, out=.07, depth=.055, n=3):
    """Short locks from the cheek line along the jaw, each a little higher than the last, so the beard ends at the ear in hair."""
    guides = []
    for k in range(5):
        t = k / 4
        az = 93 - 34 * t
        z = line(keys, az) + .01
        low = jawline(az - 6, -.60) - .05
        guides.append([at(az, z, -.006), at(az - 1, z + (low - z) * .35, out * .8), at(az - 5, z + (low - z) * .7, out), at(az - 11, max(low, -.57), out * .75)])
    for g in (guides, mirror(guides)):
        flow(h, g, n, depth=depth, rings=6, taper=.7, over=.5, curl=0, sheen=.32, root=.58, fade=.4, tip=.4)


def core(h, sections, ridges=9):
    """The body of a hanging beard: a closed, deeply cut form behind the front locks. sections = (z, half width, front y, back y), top first."""
    m = ridges * 2
    verts, shades, faces = [], [], []
    for i, (z, w, front, back) in enumerate(sections):
        c, d = (front + back) / 2, (back - front) / 2
        for k in range(m):
            a = 2 * np.pi * k / m
            q = 1.0 if k % 2 else .84
            x, y = np.sign(np.cos(a)) * abs(np.cos(a)) ** .75, np.sign(np.sin(a)) * abs(np.sin(a)) ** .75
            verts.append(v(x * w * q, c + y * d * q, z))
            shades.append((.80 if k % 2 else .52) - .06 * (i == 0))
    n = len(sections)
    for i in range(n - 1):
        for k in range(m):
            a, b = i * m + k, i * m + (k + 1) % m
            faces.append((a, a + m, b + m, b))
    faces += [tuple(range(m)), tuple(reversed(range((n - 1) * m, n * m)))]
    h.add(verts, faces, shades, "Hair")


def moustache(h, tips, clumps=3, full=.075, drop=0.0, width=.115, top=-.185, rings=8, blunt=.0, hold=.0, taper=.5, turned=False):
    """Two wings from under the nose over the corners of the mouth. tips = the control points past the corner, on the character's left."""
    first = len(h.v["Hair"])
    a = [at(0, top, -.004), at(9, top - .012, full), at(20, top - .035 - drop * .4, full), at(30, top - .10 - drop, full * .9)]
    b = [at(0, top - .06, -.004), at(8, top - width * .72, full * .8), at(17, top - width - .012 - drop * .3, full * .8), at(25, top - width - .075 - drop, full * .75)]
    tips = [np.asarray(t, float) for t in tips]
    mid = [(p + q) / 2 + v(0, -.022, 0) for p, q in zip(a, b)]
    # the wing keeps some body to its end: the last points spread a little round the line of the tips
    keep = [width * max(hold, (.34 if blunt else .22) * (1 - i / max(1, len(tips) - (0 if blunt else 1)))) for i in range(len(tips))]
    # across the line of the tips: up and down for a wing, sideways for a bar that hangs, square to the line where it turns up
    side = [v(1, 0, 0) if hold else v(0, 0, 1)] * len(tips)
    if turned:
        path = [mid[-1], *tips]
        keep = [width * (.40 - .33 * i / (len(tips) - 1)) for i in range(len(tips))]
        for i, t in enumerate(tips):
            way = path[min(i + 2, len(tips))] - path[i]
            across = np.cross(way, v(t[0], t[1], 0))
            side[i] = across / -np.linalg.norm(across)
    up = [t + s * k for t, s, k in zip(tips, side, keep)]
    down = [t - s * k for t, s, k in zip(tips, side, keep)]
    guides = [a + up, mid + tips, b + down]
    for g in (guides, mirror(guides)):
        flow(h, g, clumps, depth=.05, rings=rings, taper=taper, over=.42, curl=0, sheen=.22, root=.62, fade=.6, widths=(1, 1.3, .9), tip=blunt)
    # the groove under the nose stays closed
    h.blob(at(0, top - .035, .012), (.055, .035, .038), bumps=.0, rows=4, segs=8, shade=(.62, .72))
    h.lip = (first, len(h.v["Hair"]))


def into_beard(drop=.0, h=.10):
    """Moustache tips that run down into the beard under them."""
    return [at(35, -.36 - drop, h), at(33, -.47 - drop, h * .8)]


def ringed(h, centre, axis, r, height):
    """A worked ring: a broad band between two raised lips."""
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    h.ring(centre, axis, r, height, sides=12, bulge=.02)
    for k in (-.5, .5):
        h.ring(centre + axis * height * k, axis, r * 1.09, height * .26, sides=12, bulge=.04)


def tuft(h, top_, r, length):
    """The loose end under a ring."""
    g = []
    for k in range(9):
        a = 2 * np.pi * k / 8
        d = v(np.cos(a), np.sin(a), 0)
        g.append([top_ + d * r * .8, top_ + d * r * 1.15 + v(0, 0, -length * .4), top_ + v(0, 0, -length) + d * r * .08])
    flow(h, g, 6, depth=r * .3, rings=5, taper=.5, axis=[top_, top_ + v(0, 0, -length)], curl=0, sheen=2, root=.66, fade=.7)


# --------------------------------------------------------------------------------------------- the styles
def boxed(h):
    """Short and square, trimmed along the cheek."""
    base(h, TRIM)
    ear_locks(h, TRIM, out=.05)
    core(h, [(-.50, .42, -.57, -.30), (-.60, .40, -.60, -.40), (-.69, .38, -.61, -.53)])
    jaw(h, TRIM, lambda s: (.47 * np.sign(s) * abs(s) ** .62, -.655 + .50 * abs(s) ** 3.4, -.735 + .16 * abs(s) ** 5), 9, reach=80, belly=.03, out=.055, depth=.055, rings=7, taper=.85, curl=0, tip=.8,
        widths=(1, 1.2, .9, 1.3, 1.5, 1.3, .9, 1.2, 1))
    moustache(h, into_beard(-.02, .075), full=.06, width=.10)


def smith(h):
    """A smith's beard: broad at the jaw, heavy on the chest, held by one ring."""
    base(h, FULL)
    ear_locks(h, FULL)
    core(h, [(-.50, .48, -.55, -.28), (-.62, .45, -.67, -.53), (-.80, .34, -.75, -.53), (-.98, .22, -.78, -.53), (-1.13, .15, -.80, -.55)])
    jaw(h, FULL, lambda s: (.14 * s, -.79 + .07 * abs(s), -1.16 + .04 * abs(s)), 9, reach=80, belly=.15, out=.11, depth=.10, rings=10, taper=.7, curl=0, tip=.55,
        widths=(1.1, 1, 1.35, .8, 1.7, .8, 1.35, 1, 1.1))
    moustache(h, [at(36, -.37, .12), v(.33, -.80, -.60), v(.25, -.90, -.80)], full=.095, width=.125, clumps=3, rings=9)
    ringed(h, v(0, -.70, -1.14), v(0, .0, -1), .185, .13)
    tuft(h, v(0, -.70, -1.17), .125, .26)


def twin(h):
    """Two plaits under a full beard, a gold ring above and below each."""
    base(h, FULL)
    ear_locks(h, FULL)
    # one closed beard, square at its end, with the plaits hanging out of it
    core(h, [(-.50, .48, -.55, -.28), (-.62, .47, -.72, -.53), (-.78, .43, -.82, -.53), (-.92, .38, -.80, -.55)])
    jaw(h, FULL, lambda s: (.44 * np.sign(s) * abs(s) ** .8, -.84 + .08 * abs(s) ** 2, -.94 + .06 * abs(s) ** 2), 9, reach=80, belly=.18, out=.105, depth=.095, rings=9, taper=.8, curl=0, tip=.6,
        widths=(1.2, 1, 1.3, 1.1, 1.5, 1.1, 1.3, 1, 1.2))
    for side in (-1, 1):
        braid(h, [v(.25 * side, -.69, -.82), v(.26 * side, -.69, -1.2), v(.24 * side, -.67, -1.6)], .29, turns=2.4, taper=.8, face=v(0, -1, 0), tie=False, end=0)
        ringed(h, v(.25 * side, -.70, -.98), v(0, 0, -1), .175, .11)
        ringed(h, v(.24 * side, -.67, -1.58), v(0, 0, -1), .12, .10)
        tuft(h, v(.24 * side, -.67, -1.6), .09, .20)
    moustache(h, [at(36, -.37, .12), v(.37, -.84, -.58), v(.32, -.99, -.76)], full=.09, width=.12, rings=9)


def court(h):
    """A pointed chin beard and a waxed moustache."""
    keys = [(0, -.405), (14, -.41), (24, -.47)]
    base(h, keys, reach=22, segs=10, thick=.04)
    core(h, [(-.50, .20, -.66, -.42), (-.60, .18, -.70, -.53), (-.74, .12, -.71, -.56), (-.86, .05, -.70, -.60)], ridges=5)
    jaw(h, keys, lambda s: (.045 * s, -.71, -.92 + .06 * abs(s)), 5, reach=21, belly=.05, out=.06, depth=.075, rings=8, taper=.8, curl=0, tip=.5, widths=(1, 1.2, 1.7, 1.2, 1))
    moustache(h, [at(36, -.275, .10), at(44, -.20, .13), at(47, -.12, .13)], full=.065, width=.085, clumps=2, drop=-.035, blunt=.35)


def handlebar(h):
    """A thick moustache turned up at both ends, the chin bare."""
    moustache(h, [at(39, -.355, .10), at(48, -.33, .10), at(54, -.25, .09), at(52, -.165, .085), at(46, -.135, .085)], full=.115, width=.155, clumps=3, rings=13, drop=-.005, blunt=.55, taper=.8, turned=True)


def chops(h):
    """A captain's side whiskers: narrow at the ear, close to the cheek, swept into the moustache in one line; the chin stays bare."""
    upper = [at(90, .13, -.004), at(82, .00, .045), at(66, -.14, .065), at(48, -.225, .075), at(26, -.262, .055)]
    middle = [at(93, .11, -.004), at(88, -.06, .06), at(74, -.26, .095), at(54, -.345, .10), at(27, -.30, .06)]
    lower = [at(96, .09, -.004), at(94, -.10, .045), at(82, -.37, .075), at(60, -.465, .09), at(29, -.345, .06)]
    side = [upper, middle, lower]
    for g in (side, mirror(side)):
        flow(h, g, 4, depth=.075, rings=10, taper=.8, over=.45, curl=0, sheen=.3, root=.6, fade=.45, widths=(1, 1.4, 1.5, 1.1), tip=.35, close=.6)
    moustache(h, [at(36, -.33, .115), at(44, -.35, .12)], full=.085, width=.12)


def stubble(h):
    """A few days without a blade: the skin itself, darker over the jaw and the lip, no locks. The mesh takes the colour of
    the skin, so its shade reaches 1 at every edge and the shadow runs out into the cheek and the neck."""
    keys = [(0, -.385), (12, -.38), (22, -.30), (34, -.24), (50, -.19), (68, -.10), (84, .05), (94, .13)]
    dark = .50
    segs, rows = 44, 8
    verts, shades, faces = [], [], []
    for i in range(segs + 1):
        az = -94 + 188 * i / segs
        top = line(keys, az)
        end = min(top - .03, jawline(az, -.60, 96) - .03)
        for j in range(rows + 1):
            t = j / rows
            z = top + (end - top) * t
            p = at(az, max(z, -.59), -.004 if j in (0, rows) or i in (0, segs) else .007)
            verts.append(p)
            ragged = .035 * np.sin(i * 2.3) + .03 * np.sin(i * 5.1)  # no ruled line
            edge = smooth(0, .42 if abs(az) > 24 else .22, t + ragged * (0 < t < 1)) * (1 - smooth(.72, 1, t))
            shades.append(1 - (1 - dark) * float(edge) * float(1 - smooth(66, 92, abs(az))))
    for i in range(segs):
        for j in range(rows):
            k = i * (rows + 1) + j
            faces.append((k, k + 1, k + rows + 2, k + rows + 1))
    h.add(verts, faces, shades, "Stubble")
    verts, shades, faces = [], [], []
    for i in range(15):
        az = -30 + 60 * i / 14
        k = abs(az) / 30
        for j, z in enumerate((-.160 - .07 * k ** 1.5, -.195 - .06 * k ** 1.5, -.235 - .05 * k ** 1.5, -.262 - .05 * k ** 1.5)):
            verts.append(at(az, z, -.004 if j in (0, 3) or i in (0, 14) else .007))
            shades.append(1 - (1 - dark) * (0 if j in (0, 3) else 1) * float(1 - smooth(.6, 1, k)))
    for i in range(14):
        for j in range(3):
            k = i * 4 + j
            faces.append((k, k + 1, k + 5, k + 4))
    h.add(verts, faces, shades, "Stubble")
    h.lip = (0, 0)


def walrus(h):
    """A heavy moustache that hangs over the mouth."""
    moustache(h, [at(35, -.41, .10), at(37, -.50, .09)], full=.12, width=.19, clumps=4, rings=9, drop=.01, blunt=.6)


def horseshoe(h):
    """A moustache that runs straight down both sides of the mouth to the jaw."""
    moustache(h, [at(29, -.40, .085), at(27, -.48, .085), at(26, -.555, .08)], full=.075, width=.125, clumps=3, rings=11, drop=.02, blunt=.85, hold=.52, taper=.85)


def pencil(h):
    """A thin line on the lip, as clerks and card players wear it."""
    moustache(h, [at(29, -.30, .03)], full=.035, width=.055, clumps=2, rings=6, top=-.205, blunt=.2)


def circle(h):
    """A round beard: the moustache runs down into a short chin."""
    keys = [(0, -.405), (14, -.40), (26, -.33), (34, -.36)]
    base(h, keys, reach=33, segs=12, thick=.04)
    core(h, [(-.50, .26, -.62, -.40), (-.60, .22, -.65, -.50), (-.67, .15, -.64, -.54)], ridges=6)
    jaw(h, keys, lambda s: (.24 * s, -.665 + .05 * abs(s) ** 2, -.72 + .10 * abs(s) ** 2.2), 5, reach=31, belly=.03, out=.055, depth=.06, rings=7, taper=.75, curl=0, tip=.5, widths=(1, 1.2, 1.5, 1.2, 1))
    moustache(h, [at(31, -.36, .075), at(30, -.45, .065)], full=.06, width=.095)


def strap(h):
    """A band of beard along the edge of the jaw, the lip bare."""
    keys = [(0, -.475), (20, -.47), (34, -.44), (50, -.40), (68, -.28), (84, -.06), (92, .03)]
    base(h, keys, thick=.03)
    ear_locks(h, keys, out=.045, depth=.045)
    core(h, [(-.50, .36, -.56, -.30), (-.60, .34, -.60, -.42), (-.66, .32, -.59, -.52)])
    jaw(h, keys, lambda s: (.44 * np.sign(s) * abs(s) ** .7, -.63 + .40 * abs(s) ** 3, -.695 + .16 * abs(s) ** 4), 9, reach=78, belly=.02, out=.045, depth=.05, rings=6, taper=.8, curl=0, tip=.6,
        widths=(1, 1.2, .9, 1.3, 1.4, 1.3, .9, 1.2, 1))


def full_beard(h):
    """A round, well kept beard down to the collar."""
    base(h, FULL)
    ear_locks(h, FULL)
    core(h, [(-.50, .47, -.56, -.28), (-.62, .45, -.67, -.50), (-.76, .37, -.70, -.53), (-.86, .24, -.68, -.56)])
    jaw(h, FULL, lambda s: (.36 * s, -.70 + .10 * abs(s) ** 2, -.93 + .20 * abs(s) ** 2.2), 9, reach=80, belly=.12, out=.10, depth=.09, rings=9, taper=.72, curl=.15, tip=.35,
        widths=(1.1, 1, 1.35, .8, 1.6, .8, 1.35, 1, 1.1))
    moustache(h, [at(36, -.37, .115), v(.35, -.72, -.57)], full=.085, width=.12)


def wild(h):
    """A long beard that has not been cut or combed since the road began."""
    base(h, FULL)
    ear_locks(h, FULL, out=.09, depth=.075)
    core(h, [(-.50, .50, -.57, -.28), (-.64, .50, -.70, -.53), (-.84, .46, -.76, -.53), (-1.04, .36, -.75, -.54), (-1.20, .22, -.70, -.56)])
    ends = [-.10, .07, -.02, .10, -.09, .05, -.06, .09, -.04]
    jaw(h, FULL, lambda s: (.50 * np.sign(s) * abs(s) ** .85 + .05 * np.sin(s * 9), -.74 + .08 * abs(s), -1.27 + .30 * abs(s) ** 2 + ends[int(round((s + 1) * 4))]), 11, reach=80, belly=.15, out=.12, depth=.11, rings=11,
        taper=.6, curl=.5, tip=.1, widths=(1.2, .8, 1.4, .7, 1.2, 1.5, .8, 1.3, .7, 1.4, .9))
    moustache(h, [at(37, -.38, .13), v(.40, -.80, -.60), v(.40, -.88, -.78)], full=.10, width=.14, clumps=3, rings=9)


def one_plait(h):
    """A full beard gathered into one thick plait, tied with a bronze ring at the end."""
    base(h, FULL)
    ear_locks(h, FULL)
    core(h, [(-.50, .48, -.55, -.28), (-.62, .42, -.68, -.53), (-.76, .29, -.74, -.53), (-.88, .19, -.76, -.54)])
    jaw(h, FULL, lambda s: (.14 * s, -.80 + .08 * abs(s), -.92 + .05 * abs(s)), 9, reach=80, belly=.13, out=.105, depth=.095, rings=9, taper=.75, curl=0, tip=.6,
        widths=(1.1, 1, 1.35, .8, 1.7, .8, 1.35, 1, 1.1))
    ringed(h, v(0, -.69, -.92), v(0, 0, -1), .185, .10)
    braid(h, [v(0, -.69, -.86), v(0, -.69, -1.25), v(0, -.67, -1.66)], .33, turns=2.4, taper=.75, face=v(0, -1, 0), tie=False, end=0)
    ringed(h, v(0, -.67, -1.64), v(0, 0, -1), .125, .10)
    tuft(h, v(0, -.67, -1.66), .09, .20)
    moustache(h, [at(36, -.37, .12), v(.33, -.79, -.58), v(.22, -.92, -.74)], full=.09, width=.12, rings=9)


def forked(h):
    """Two points, combed apart."""
    base(h, FULL)
    ear_locks(h, FULL)
    core(h, [(-.50, .48, -.55, -.28), (-.62, .45, -.67, -.53), (-.76, .36, -.66, -.53), (-.90, .16, -.62, -.55)])
    for side in (-1, 1):
        g = []
        for k in range(7):
            s = side * k / 6
            az = s * 80 - side * 4 * (1 - k / 6)
            z = line(FULL, az)
            chin = at(az, max(-.52, z - .10), .10)
            tip = v(.34 * side + .10 * (k / 6 - .5) * side, -.67, -1.20 + .10 * abs(k / 6 - .5))
            mid = v(chin[0] * .75 + tip[0] * .3, chin[1] * .55 - .73 * .45 - .13 * (1 - abs(k / 6 - .4)), chin[2] + (tip[2] - chin[2]) * .45)
            g.append([at(az, z, -.005), at(az, (z + max(-.52, z - .10)) / 2, .075), chin, mid, tip])
        flow(h, g if side > 0 else g[::-1], 4, depth=.075, rings=10, taper=.8, over=.5, curl=0, sheen=.34, root=.58, fade=.35, tip=.35, widths=(1, 1.5, 1.5, 1))
        # the back of each point, so it is a body and not a leaf
        c = [(-.66, .05, .05), (-.88, .13, .16), (-1.12, .06, .08)]
        ring = []
        for z, w, d in c:
            for a in np.linspace(0, 2 * np.pi, 9)[:-1]:
                ring.append(v((.25 + .05 * (z < -1)) * side + np.cos(a) * w, -.66 + np.sin(a) * d * .75, z))
        h.add(ring, [(i * 8 + j, (i + 1) * 8 + j, (i + 1) * 8 + (j + 1) % 8, i * 8 + (j + 1) % 8) for i in range(2) for j in range(8)] + [tuple(range(8)), tuple(reversed(range(16, 24)))], [.6] * 24)
    moustache(h, [at(36, -.37, .12), v(.38, -.79, -.58), v(.36, -.88, -.74)], full=.09, width=.12, rings=9)


BEARDS = {
    "Boxed": dict(label="Trimmed square", group="Short", fn=boxed, hangs="short"),
    "Handlebar": dict(label="Handlebar", group="Moustaches", fn=handlebar),
    "Court": dict(label="Court point", group="Short", fn=court, hangs="short"),
    "Chops": dict(label="Captain's whiskers", group="Full", fn=chops),
    "Smith": dict(label="Smith's beard", group="Long", fn=smith, hangs=True),
    "Stubble": dict(label="Stubble", group="Short", fn=stubble),
    "Circle": dict(label="Round beard", group="Short", fn=circle, hangs="short"),
    "Strap": dict(label="Jaw band", group="Short", fn=strap, hangs="short"),
    "Pencil": dict(label="Clerk's line", group="Moustaches", fn=pencil),
    "Walrus": dict(label="Ferryman's moustache", group="Moustaches", fn=walrus),
    "Horseshoe": dict(label="Horseshoe", group="Moustaches", fn=horseshoe),
    "Full": dict(label="Full beard", group="Full", fn=full_beard, hangs="short"),
    "Forked": dict(label="Forked beard", group="Long", fn=forked, hangs=True),
    "Wild": dict(label="Road beard", group="Long", fn=wild, hangs=True),
    "OnePlait": dict(label="One ringed plait", group="Braided", fn=one_plait, hangs=True),
    "TwinPlaits": dict(label="Two ringed plaits", group="Braided", fn=twin, hangs=True),
}


def on_collar(h):
    """A short beard keeps its locks; its lower edge is lifted over the collar of a breastplate and lies in front of it."""
    for verts in h.v.values():
        for i, p in enumerate(verts):
            if p[2] < -.44:
                t = min(1, (-.44 - p[2]) / .2)
                verts[i] = (p[0], p[1] - .11 * t, -.44 + (p[2] + .44) * .38)


def over_plate(h):
    """Moves what hangs under the chin out in front of a breastplate."""
    for channel, verts in h.v.items():
        for i, p in enumerate(verts):
            t = min(1, max(0, (-.42 - p[2]) / .22))
            if t > 0:
                y = np.interp(p[2], *zip(*PLATE)) + (p[1] - SHIRT) * PLATE_DEPTH
                verts[i] = (p[0], p[1] + (min(y, p[1]) - p[1]) * t * t * (3 - 2 * t), p[2])


def shaved(h, lip):
    """Keeps only the moustache (lip) or everything else: masks and veils hide the moustache, so it is a mesh of its own."""
    a, b = h.lip
    keep = lambda i: (a <= i < b) == lip
    if lip:
        for c in h.v:
            if c != "Hair":
                h.v[c], h.f[c], h.c[c] = [], [], []
    new, kept = {}, []
    for i in range(len(h.v["Hair"])):
        if keep(i):
            new[i] = len(kept)
            kept.append(i)
    h.f["Hair"] = [tuple(new[i] for i in f) for f in h.f["Hair"] if f[0] in new]
    h.v["Hair"], h.c["Hair"] = [h.v["Hair"][i] for i in kept], [h.c["Hair"][i] for i in kept]


def build(name: str, plate: bool = False, part: str = "all") -> Hair:
    detail = 1.0
    while True:
        h = Hair("Beard" + name, detail)
        h.lip = (0, 0)  # a style without a moustache
        BEARDS[name]["fn"](h)
        if h.tris() <= MAX_TRIS or detail < .5:
            if plate and BEARDS[name].get("hangs"):
                (on_collar if BEARDS[name]["hangs"] == "short" else over_plate)(h)
            if part != "all":
                shaved(h, part == "lip")
            return h
        detail -= .06
