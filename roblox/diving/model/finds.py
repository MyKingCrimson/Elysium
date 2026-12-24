"""What a diver can take, one small model each. Sizes in studs; the foot of every model stands on the floor at (0, 0, 0)."""
import math
import numpy as np
from kit import Mesh, box, fan, join, lathe, noise, ribbon, rng, rock, rot, tube


def amphora(s=1.0, C=(1, 1, 1)):
    p = [(0, 0), (.16, .04), (.2, .2), (.5, .8), (.74, 1.5), (.78, 2.0), (.62, 2.5), (.26, 2.75), (.2, 3.2), (.34, 3.32), (.34, 3.46), (.22, 3.46), (.16, 3.1)]
    parts = [lathe(p, 11, "clay", C)]
    for a in (1, -1):
        parts.append(tube([(a * .22, 3.15, 0), (a * .62, 3.2, 0), (a * .82, 2.85, 0), (a * .66, 2.35, 0)], .09, .09, 4, "clay", C, cap=False))
    return join(parts)[0].move(scale=s)


def cask(s=1.0):
    p = [(0, -1.5), (.8, -1.5), (.86, -1.42), (1.02, -.7), (1.08, 0), (1.02, .7), (.86, 1.42), (.8, 1.5), (0, 1.5)]
    out = [lathe(p, 12, "wood_hull", (.8, .72, .62))]
    for y, r in ((-1.2, .95), (-.45, 1.08), (.45, 1.08), (1.2, .95)):
        out.append(lathe([(r - .06, y - .11), (r, y - .11), (r, y + .11), (r - .06, y + .11)], 12, "iron", (.9, .75, .62)))
    return [m.move(scale=s) for m in out]


def chest(open_=26):
    W, H, D = 3.0, 1.35, 1.8; dark = (.72, .62, .54); out = []
    for i in range(3):
        out += [box(W, H / 3 - .04, .16, "wood_hull", .02, dark).move((0, H * (i + .5) / 3, s * D / 2)) for s in (1, -1)]
        out += [box(.16, H / 3 - .04, D, "wood_hull", .02, dark).move((s * W / 2, H * (i + .5) / 3, 0)) for s in (1, -1)]
    out.append(box(W, .14, D, "wood_hull", 0, dark).move((0, .07, 0)))
    a = np.linspace(0, math.pi, 8); lid = []
    for i in range(7):
        m = (a[i] + a[i + 1]) / 2; lid.append(box(W + .12, .13, .46, "wood_hull", .015, dark).move((0, math.sin(m) * .72, math.cos(m) * .92), rot(0, math.degrees(m) - 90, 0)))
    for x in (-1.15, 0, 1.15):
        lid.append(tube([(x, math.sin(t) * .8, math.cos(t) * 1.0) for t in a], .1, .1, 4, "iron", (1, .85, .7)))
        out.append(box(.2, H, .06, "iron", 0, (1, .85, .7)).move((x, H / 2, -D / 2 - .1)))
    R = rot(0, open_, 0); hinge = np.array([0, H, D / 2]); out += [m.move((0, 0, -D / 2)).move(hinge, R) for m in lid]
    P = rng.uniform(-1, 1, (26, 2)) * [W * .42, D * .38]
    out += [lathe([(0, 0), (.17, 0), (.17, .05), (0, .05)], 7, "silver", (1.25, 1.02, .55)).move((x, H - .42 + .16 * (1 - x * x / 2) + rng.uniform(0, .1), z), rot(rng.uniform(0, 360), rng.uniform(-30, 30), rng.uniform(-30, 30))) for x, z in P]
    out.append(rock((W * .43, .3, D * .4), 1, .15, "silver", (1.15, .95, .55)).move((0, H - .55, 0)))
    return out


def bell():
    p = [(.62, .0), (.95, .05), (.9, .22), (.7, .55), (.6, 1.1), (.52, 1.5), (.3, 1.72), (0, 1.76)]
    return [lathe(p, 14, "copper", (1.05, .98, .7)), lathe([(.86, .02), (.6, .4), (.5, 1.2), (0, 1.5)], 14, "copper", (.35, .35, .3)),
            tube([(-.25, 1.7, 0), (-.2, 2.1, 0), (.2, 2.1, 0), (.25, 1.7, 0)], .1, .1, 5, "iron"), tube([(0, 1.4, 0), (.05, .3, 0)], .05, .05, 4, "iron"), rock(.17, 1, .1, "iron").move((.05, .18, 0))]


def iron():
    """Two ship's knees, a grapple and a run of chain, rusted into one."""
    C = (1, .8, .64); out = [box(2.6, .34, .5, "iron", .05, C).move((-.4, .2, .3), rot(24, 0, 4)), box(.4, 1.7, .5, "iron", .05, C).move((-1.4, .9, .75), rot(24, 0, 12)), box(2.2, .3, .44, "iron", .05, C).move((.6, .42, -.5), rot(-40, 0, -8))]
    for i in range(8):
        a = i * .55; c = np.array([.9 + math.cos(a) * 1.0, .16 + .05 * i, .3 + math.sin(a) * .9]); t = np.linspace(0, 2 * math.pi, 8)
        out.append(tube(np.c_[np.cos(t) * .3, np.sin(t) * .17, t * 0], .06, .06, 4, "iron", C, cap=False).move(c, rot(-math.degrees(a), 90 * (i % 2), 12)))
    return out


def copper():
    out = []
    for i, (x, z, y, a, b) in enumerate([(0, 0, .12, 12, 5), (.3, .4, .24, 50, -7), (-.5, -.2, .38, -20, 9), (1.3, -.9, .5, 80, 58)]):
        n = 5; g = np.linspace(-1, 1, n); P = np.array([[u * 1.3, .12 * u * u + .1 * v * v * (1 if i % 2 else -1) + .07 * noise(np.array([[u * 2 + i, v * 2, 0]]), 1, 1)[0], v * .85] for u in g for v in g])
        from kit import quads
        out.append(quads(P, n - 1, n - 1, None, "copper").move((x, y, z), rot(a, b, b)))
    return out


def oak():
    C = (.52, .46, .42); return [box(5.2, .8, .9, "wood_hull", .08, C).move((0, .4, 0), rot(8, 0, 1)), box(4.4, .7, .8, "wood_hull", .08, C).move((.4, .36, 1.1), rot(-6, 0, 0)), box(3.8, .7, .8, "wood_hull", .1, C).move((-.2, 1.1, .5), rot(21, 0, 3))]


def silver(C=(1, 1, 1), n=16):
    out = [rock((.9, .3, .7), 1, .3, "silver", C)]
    for i in range(n):
        a, r = rng.uniform(0, 6.28), rng.uniform(.2, 1.1); at = (math.cos(a) * r, .28 * (1 - r / 1.6) + .06, math.sin(a) * r * .8); R = rot(rng.uniform(0, 360), rng.uniform(-35, 35), rng.uniform(-30, 30))
        out.append((box(rng.uniform(.3, .7), .1, .2, "silver", .03, C) if i % 3 else tube([(math.cos(t) * .26, 0, math.sin(t) * .26) for t in np.linspace(0, 4.9, 7)], .05, .05, 4, "silver", C, cap=False)).move(at, R))
    return out


def toll():
    out = silver((1.0, .86, .6), 6)
    for i in range(34):
        a, r = rng.uniform(0, 6.28), rng.uniform(0, 1.3); out.append(lathe([(0, 0), (.2, 0), (.2, .06), (0, .06)], 7, "silver", (.95, .82, .56)).move((math.cos(a) * r, .3 * (1 - r / 1.5) + .05, math.sin(a) * r), rot(rng.uniform(0, 360), rng.uniform(-28, 28), rng.uniform(-28, 28))))
    return out


def red():
    return [fan(3.4, (.95, .30, .27), 3, 4, "coral", .5), fan(2.7, (.86, .26, .25), 8, 4, "coral", .55).move((.7, 0, .5), rot(70)), rock((.8, .3, .7), 1, .3, "stone", (.7, .66, .62))]


def clam(C=(1, 1, 1), pearl=(1.5, 1.48, 1.42), gape=34):
    from kit import quads
    out = []
    for s in (0, 1):
        n, k = 28, 6; P = []
        for j in range(k + 1):
            v = j / k
            for i in range(n + 1):
                a = math.pi * (i / n); r = 1.5 * v * (1 + .10 * math.cos(a * 11) * v); P.append([-math.cos(a) * r * 1.15, .62 * (1 - (1 - v) ** 2) * math.sin(min(1, v * 1.3) * math.pi * .78) + .06 * v * math.cos(a * 11), -math.sin(a) * r])
        m = quads(np.array(P), k, n, None, "shell").tint(C)
        out.append(m.move((0, .5, .9), rot(0, 12, 0)).move() if s else Mesh(m.P * [1, -1, 1], None, m.U, m.C, "shell", True).move((0, .55, .9), rot(0, 0, 0)))
    up = out[1]; out[1] = up.move((0, -.5, -.9)).move((0, .55, .9), rot(0, gape, 0))
    out.append(rock((1.0, .22, .7), 2, .2, "coral", (.62, .5, .55)).move((0, .42, .05))); out.append(rock(.24, 2, 0, "shell", pearl).move((0, .74, -.1)))
    return out


def glass():
    """Lightning that struck the sea and went cold: hollow branching glass."""
    return [fan(2.8, (1.05, 1.15, 1.2), 21, 3, "glass", .42), fan(2.0, (.95, 1.1, 1.2), 4, 3, "glass", .5).move((.6, 0, .3), rot(60, 14, 0)), rock((.7, .25, .6), 1, .4, "stone", (.6, .62, .64))]


def idol():
    """A praying figure in lapis: wide eyes, folded hands, a skirt of tufts, on a step."""
    L = (1, 1, 1); out = [box(1.5, .5, 1.3, "stone", .03).move((0, .25, 0)), lathe([(.52, .5), (.56, .9), (.46, 1.5), (.36, 1.9), (.44, 2.3), (.3, 2.62), (.14, 2.7)], 10, "lapis", L), rock((.29, .36, .3), 2, .04, "lapis", L).move((0, 3.0, 0)), lathe([(.34, 2.98), (.37, 3.1), (.33, 3.3), (.16, 3.5), (0, 3.52)], 10, "lapis", (.75, .75, .8))]
    for y in (.8, 1.05, 1.3): out.append(lathe([(.5, y), (.6, y - .12), (.5, y - .14)], 10, "lapis", (.9, .9, .95)))
    for s in (1, -1): out += [tube([(s * .42, 2.35, 0), (s * .56, 1.95, -.1), (s * .1, 1.95, -.44)], .12, .1, 5, "lapis", L), rock(.075, 1, 0, "shell", (1.5, 1.45, 1.35)).move((s * .12, 3.05, -.26))]
    out.append(lathe([(.33, 2.5), (.38, 2.46), (.33, 2.42)], 10, "silver", (1.1, .95, .6))); return out


def hoard():
    out = [m.move((0, .5, 0), rot(12, 0, 5)) for m in chest(58)] + [m.move((0, 0, 0), None, 1.7) for m in silver((1.05, .95, .72), 20)]
    out += [m.move((1.9, .2, .8), rot(-30, 0, 8), .7) for m in idol()] + [amphora(.8).move((-2.1, .5, .7), rot(40, 78, 0)), amphora(.7, (1.1, 1, .9)).move((-1.6, .5, -1.3), rot(-70, 82, 0))]
    out += [tube([(2.1, .2, -1.2), (.4, 1.5, -1.45)], .07, .05, 5, "silver"), box(.12, 1.0, .1, "silver").move((.62, 1.36, -1.42), rot(0, 0, 55))]
    return out


def name():
    """A tag of leviathan bone with a scratched name, on a cord about a driven peg."""
    out = [tube([(0, -.3, 0), (.08, 1.5, .03)], .13, .1, 6, "wood_hull", (.7, .62, .55)), tube([(.08, 1.38, .03), (.3, 1.25, -.12), (.32, .98, -.16)], .03, .03, 4, "rope", cap=False)]
    t = box(.5, .74, .09, "bone", .03, (1.25, 1.22, 1.12)).move((.33, .62, -.17), rot(-12, 0, 6)); out.append(t)
    out += [box(.3 - .05 * (i % 2), .03, .02, "iron", 0, (.4, .36, .34)).move((.33 - .02 * i, .8 - .12 * i, -.23), rot(-12, 0, 6)) for i in range(4)]
    return out


FINDS = {"amphorae": lambda: [amphora(1).move((0, .15, 0), rot(20, 0, 8)), amphora(.92, (1.12, 1.05, .95)).move((1.3, .55, .5), rot(60, 80, 0)), amphora(1.05, (.86, .84, .84)).move((-1.0, .5, 1.0), rot(-35, 74, 0)), amphora(.85, (1, .9, .8)).move((-.9, -.5, -.8), rot(0, -12, -14))],
         "iron": iron, "oak": oak, "copper": copper, "cask": lambda: [m.move((0, 1.0, 0), rot(25, 90, 0)) for m in cask()], "bell": bell, "chest": chest, "silver": silver, "red": red, "clam": clam,
         "dark_clam": lambda: clam((.34, .36, .42), (.34, .34, .42), 24), "glass": glass, "toll": toll, "idol": idol, "hoard": hoard, "name": name}
