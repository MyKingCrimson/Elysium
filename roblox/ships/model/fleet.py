"""Purpose: the fleet of Elysium, class by class, from a harbour skiff to the ships that can stand against a leviathan.
Dependencies: yard.py, meshkit.py, numpy.
Public: FLEET {id: class, name, home, trade, cost, crew, growth}, build(id) -> Ship.

Each class changes the shape, not only the size, and each ship shows her work and her people. Bone means Siren's End, on every ship.
"""
import math
import numpy as np
from meshkit import V, bez, rng, rotx, roty, rotz
from yard import PI, Ship, ring

TAN, CREAM, WINE = (.72, .60, .49), (1.0, .97, .90), (.33, .085, .14)
VERDIGRIS, SLATE, FROST, OCHRE = (.42, .60, .54), (.42, .46, .50), (.97, .98, .97), (.74, .61, .43)
SALT = (.93, .97, .98)
YELLOW, PATCHED, GREEN, FJORD = (.87, .81, .67), (.66, .59, .52), (.50, .55, .41), (.42, .52, .60)  # plain sails: no sign and no picture on any (the user, Dec 30)
EEL = (.98, .95, .97)  # the hide of a beast of the deep: its colour is in its picture (eelskin)
FIN = (1.0, .98, 1.0)  # its torn fins (finskin)
STORM = (.57, .61, .75)  # the line of light along its sides, gone pale since it died
q_ = lambda w: w * .125


def basket(s, p, k):
    """A basket of the Orchard's apples."""
    s.m("Baskets", "rope", 40, (1, .90, .66)).loft([ring(V(*p) + V(0, h * k, 0), k * r, 10) for h, r in ((0, .72), (.5, .96), (1.1, 1.0), (1.2, 1.08), (1.2, .9), (.9, .86))], capends=False)
    s.m("Apples", "paintpale", 40, (.80, .50, .22)).loft([ring(V(*p) + V(0, h * k, 0), k * r, 7) for h, r in ((.9, .86), (1.15, .6), (1.32, .2))])


# ==================================================================== Class I: boats. You reach the water with your hand.
def skiff():
    """A harbour boat: one rower on the middle thwart, one passenger in the stern, pots for lobster."""
    s = Ship("skiff", L=8.4, B=2.9, D=.95, R=2.0, sf=1.0, sa=.45, ea=2.2, eb=.8, rb=.35, stem=((0, 0), (1, 1.6)), stern=((0, 0), (1, .6)), kup=(.15, .4))
    s.hull(5, .1, ((.97, .19), (.62, .09)), 15, paint="paintblue", trim=(.96, .94, .86))
    s.deck(-7.2, 7.8, .75, 6, .25)
    for z in np.linspace(-6.0, 6.6, 8):  # ribs inside, up to the rail
        for sd in (1, -1): s.wood.tube([(sd * (s.inside(z, y) - .32), y, z) for y in (.78, 1.2, 1.8)], .1, 4, up=(0, 0, 1), cap=False)
    for z, w in ((-3.6, 1.0), (-.6, 1.1), (4.9, 1.5)): s.planks.box((0, 1.47, z), (2 * s.inside(z, 1.5) - .3, .18, w))
    for z in (1.35,): s.wood.box((0, .92, z), (2 * s.inside(z, .9) - .5, .34, .3))  # the bar the feet push against
    zo = .55  # she is rowed with the face to the stern: the locks stand aft of the thwart
    for sd, n in ((1, "OarStarboard"), (-1, "OarPort")):
        b, y = s.inside(zo, 1.9), 2.18
        for d in (-.24, .24): s.iron.tube([(sd * (b - .05), 1.8, zo + d), (sd * (b - .05), 2.32, zo + d)], .06, 5, up=(1, 0, 0))
        with s.turning(n, (sd * b, y, zo)):  # level and square to her; the game swings it
            s.wood.tube([(sd * .42, y, zo), (sd * .95, y, zo), (sd * b, y, zo), (sd * (b + 4.6), y, zo)], [.075, .10, .12, .085], 6, up=(0, 0, 1))
            s.wood.loft([[V(sd * (b + x), y + dy * .045, zo + dz * w) for dy, dz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for x, w in ((4.4, .08), (5.0, .3), (6.6, .36), (6.7, .3))])
            s.iron.loft([[V(sd * (b + x), y, zo) + V(0, .125 * math.cos(a), .125 * math.sin(a)) for a in np.linspace(0, 2 * PI, 7)[:-1]] for x in (-.22, .22)])
    s.places["oarlock"] = (s.inside(zo, 1.9), 2.18, zo)
    cane = s.m("RopePots", "paintpale", 60, (.86, .66, .40))  # lobster pots, piled over the rail in the bow where everybody sees them
    for x, y, z, t in ((-.85, .98, -4.7, .05), (.85, .98, -4.9, -.08), (0, .98, -6.6, .1), (-.42, 2.02, -5.0, -.12), (.5, 2.06, -5.9, .16), (.02, 3.08, -5.3, -.3)):
        T = roty(t); put = lambda a, b, c: V(x, y, z) + T @ V(a, b, c)
        for k in range(4): cane.tube([put(math.cos(a) * .74, max(0, math.sin(a)) * 1.0, -.95 + k * .62) for a in np.linspace(0, PI, 7)], .075, 4, cap=False)
        for a in (.5, PI / 2, PI - .5): cane.tube([put(math.cos(a) * .74, math.sin(a) * 1.0, d) for d in (-.95, .91)], .055, 4, up=(0, 1, 0), cap=False)
        s.planks.box(put(0, .03, 0), (1.5, .1, 1.95), T)
    buoy = s.m("Floats", "paintpale", 40, (.98, .70, .30))  # their floats
    for x, y, z in ((1.05, 1.9, -3.55), (-1.15, 1.75, -3.5), (.55, 1.35, -3.3)): buoy.loft([ring((x, y + h, z), r, 8) for h, r in ((-.42, .12), (-.22, .36), (.12, .36), (.42, .12))])
    for i in range(3): s.rope.tube([V(.2, .9 + i * .16, 6.9) + V(math.cos(q) * .55, 0, math.sin(q) * .55) for q in np.linspace(0, 6.3, 10)], .1, 4, up=(0, 1, 0), cap=False)
    s.barrel((-1.15, 1.42, 3.4), .42, 1.2)  # the bailer's tub
    s.line((0, 2.9, -9.4), (.4, 1.0, -6), .07, .4, 5)
    s.moulding(.90, .13, s0=-.96, s1=.96, out=.06); s.swags(.80, 7, .16, .05); s.mended([(-.42, .52, 2.4, 1), (.30, .44, 2.8, 1), (.02, .60, 2.2, -1), (.58, .5, 1.8, -1)]); s.fan(1.25, .82, s.m("HullTrim", "paintpale"), 7, .16)
    s.scroll(.42, .22, 1.2, s.m("HullTrim", "paintpale"), s.wood); s.iron.tube([V(0, 1.5 + .28 * math.sin(t), -9.75 + .28 * math.cos(t)) for t in np.linspace(0, 2 * PI, 9)], .05, 4, up=(1, 0, 0), cap=False)
    s.wood.tube([(1.9, 1.95, -2.6), (2.15, 1.95, 4.4)], .06, 5); s.iron.tube([(2.15, 1.95, 4.4), (2.17, 1.95, 4.9), (2.1, 2.2, 5.0), (2.05, 2.25, 4.8)], .05, 4)  # a boathook under the rail
    s.fender(.42, .3, .7, 1); s.fender(.42, .3, .7, -1)
    s.places["lamp"] = (0, 3.7, 8.3)
    s.lantern(0, 2.9, 8.3, .32, (0, 2.3, 8.2))
    return s


def coaster():
    """Orchard fishing boat: one plain cream lug sail, the net hung from its boom to dry; carved and mended by the people who sail her."""
    s = Ship("coaster", L=14.5, B=5.2, D=2.1, R=3.1, sf=2.9, sa=1.2, ea=2.2, eb=.72, rb=.32, stem=((0, 0), (1, 1.2)), stern=((0, 0), (1, 2.0)), kup=(.5, 1.0))
    s.hull(7, .14, ((.72, .24), (.98, .30)), 17, paint="paintgreen", trim=(1, .93, .78), band=(5,))
    s.deck(-12.5, 13.6, 1.4, 8, .35)
    s.house(0, -6.75, 4.4, 4.9, 1.4, 3.4, .5, ridge="x", eave=.4, lit=(0, 0, 1, 0), chimney=False)
    s.deck(-12.9, -9.4, 2.9, 5, .3, wall=False)  # the foredeck: from here the rail bow looks over the stem
    s.wood.box((0, 2.1, -9.42), (2 * s.inside(-9.4, 2.4) - .8, 1.5, .16)); s.wood.box((1.5, 1.85, -9.0), (1.5, .9, .7))
    s.hatch(1.6, 1.3, 3.4, 3.4)
    with s.falling():
        a = s.mast(-3.6, 1.4, 27, .48, .03, bands=3, breaks=3.6)
        s.spar((.5, 21, -8.4), (.5, 28.4, 6.0), .3)
        s.sheet("SailLug", [(.5, 20.6, -8.2), (.5, 27.8, 5.8), (.8, 6.6, 9.4), (.5, 5.6, -7.6)], (2.4, 0, 0), (.92, .88, .79), bow=(0, .6, .6, 0), opens=(.1, .95))
        s.shrouds(a, 20, -3.4, 2, 1.8, r=.08, steps=0)
        s.line(a(27), (0, 6.6, -15.2), .08)
        s.line((.7, 6.4, 9.3), (2.2, 3.4, 12.4), .07)  # the sheet that holds the sail
    s.mast(10.4, 1.4, 16, .3, .05, bands=2, mesh=s.m("MastMizzen", "wood_hull", 40))
    miz = s.m("MastMizzen", "wood_hull", 40)
    s.sheet("SailMizzen", [(0, 16.4, 11.4), (0, 14.4, 15.2), (0, 6.2, 18.4), (0, 5.6, 11.2)], (1.1, 0, 0), (.92, .88, .79), tex="canvas", opens=(0, .34))
    s.spar((0, 5.4, 10.6), (0, 6.0, 19.6), .2, miz); s.spar((0, 16.8, 10.8), (0, 14.2, 15.8), .14, miz)
    # the net boom over the side, on a post of its own so that it stays when the mast goes; net and cork floats
    s.wood.tube([(3.5, 1.4, -2.2), (3.5, 9.4, -2.2)], .24, 6, up=(0, 0, 1))
    s.spar((3.5, 9, -2.2), (9.4, 14.6, 3.2), .2, s.wood)
    g = [[V(9.4 - 5.2 * i / 5, 14.4 - 3.0 * i / 5 - 9.5 * j / 6 * (1 - .32 * math.sin(i / 5 * PI)), 3.2 - 3.4 * i / 5 + .5 * math.sin(j + i)) for i in range(6)] for j in range(7)]
    net = s.m("RopeNet", "rope", 60)
    for i in range(6): net.tube([r[i] for r in g], .05, 3, cap=False)
    for r in g: net.tube(r, .05, 3, cap=False)
    fl = s.m("RopeFloats", "paintpale", 40, (1, .52, .18))  # painted floats, so that the net is found again
    for i in range(6):
        for r in ((g[6][i],) if i % 2 else (g[6][i], g[3][i])): fl.loft([ring(r + V(0, h, 0), q, 7) for h, q in ((-.4, .14), (-.2, .4), (.2, .4), (.4, .14))])
    for p, q in (((-3.0, 1.4, 4.4), .95), ((-3.2, 1.4, 6.4), .85), ((1.0, 2.9, -10.9), .7)): basket(s, p, q)
    for p in ((3.3, 1.4, 4.6), (3.0, 1.4, 7.0)): s.crate(p, 1.6, .3)
    s.barrel((3.1, 2.4, 9.4), .8, 1.9)
    s.bow((0, 6.2, -12.7), 0, .36, s.m("RibBow", "wood_deck", 40)); s.wood.tube([(0, 2.9, -12.4), (0, 6.1, -12.5)], [.26, .18], 6, up=(0, 0, 1))
    s.rudder(1.7, .35)
    post = s.hp(1, 1)
    with s.turning("Tiller", (0, 4.6, post[2])): s.wood.tube([(0, 4.6, post[2] + .2), (0, 4.7, 14.8), (0, 5.0, 12.6)], [.2, .17, .11], 6, up=(1, 0, 0))
    oak = s.m("Carving", "wood_deck", 35, (1.0, .84, .60)); s.scales(.915, 26, .46, oak, -.90, .92, .16); s.scroll(1.05, .42, 1.3, oak); s.fan(3.1, 1.5, oak, 9, .22)
    s.anchor(-.70, .72, 1, .72); s.anchor(-.70, .72, -1, .72); s.mended([(-.30, .52, 3.6, 1), (.38, .44, 3.2, 1), (.10, .56, 3.4, -1), (.60, .5, 2.6, -1)]); s.moulding(.66, .12, out=.1)
    for sd in (1, -1):
        for a in (-.12, .28, .62): s.fender(a, .48, 1.5, sd)
    s.iron.tube([(1.3, 4.6, -7.4), (1.3, 7.6, -7.4)], .26, 6, up=(0, 0, 1)); s.iron.loft([ring((1.3, y, -7.4), q, 7) for y, q in ((7.5, .5), (7.7, .52), (8.2, .06))]); s.coil((-1.6, 2.95, -10.6), .6)  # the stove's pipe
    s.places["tiller"] = (0, 4.6, post[2]); s.places["lamp"] = (1.9, 6.6, 14.8)
    s.lantern(1.9, 5.6, 14.8, .55, (1.9, 4.4, 14.8))
    return s


def bellboat():
    """Diving tender of Siren's End: tarred black, edged with salt, bone at bow and rail; three tall legs over the stern, the bell lashed low on deck under them."""
    s = Ship("bellboat", L=17, B=7.4, D=2.2, R=3.0, sf=1.6, sa=.2, ea=3.2, eb=.7, rb=.10, ra=3, stem=((0, 0), (1, .8)), stern=((0, 0), (1, .5)), kup=(.5, .8), ub=.42)
    s.hull(7, .16, ((.74, .3), (.98, .42)), 17, paint="painttar", trim=(.95, .97, .96))
    s.deck(-15, 16.4, 1.6, 8, .4)
    top = V(0, 25, 21)
    for f in ((-6.4, 1.6, 13.5), (6.4, 1.6, 13.5), (0, 1.6, -1.0)): s.spar(f, top + V(f[0] * .06, .6, 0), .55, s.m("MastLegs", "wood_hull", 40))
    s.wood.tube([(-4.4, 9.6, 15.9), (4.4, 9.6, 15.9)], .28, 5)
    # the bell, a mesh of its own: one casting, a thick lip, rivets round its bands
    c = V(0, 4.95, 8.4); b = s.m("Bell", "bronze", 50); b.pivot = c + V(0, 3.6, 0)
    b.loft([ring(c + V(0, y, 0), r, 18) for y, r in ((3.75, .3), (3.62, 1.2), (3.1, 2.1), (2.2, 2.62), (.6, 2.9), (-1.0, 3.12), (-2.0, 3.45), (-2.5, 3.85), (-2.75, 4.0), (-3.05, 4.0), (-3.2, 3.8), (-3.2, 3.2))])
    b.loft([ring(c + V(0, y, 0), r, 18) for y, r in ((-2.0, 3.45), (-1.86, 3.66), (-1.6, 3.62), (-1.5, 3.2))], capends=False)
    for y, r in ((2.25, 2.68), (-1.72, 3.66)):
        for a in np.arange(0, 2 * PI - .01, PI / 9): e = V(math.cos(a), 0, math.sin(a)); b.loft([ring(c + V(0, y, 0) + e * r * h, q, 4, axis="z" if abs(e[2]) > .7 else "x") for h, q in ((.98, .17), (1.03, .12))])
    b.tube([c + V(math.cos(a) * .62, 3.6 + math.sin(a) * .8, 0) for a in np.linspace(0, PI, 8)], .2, 6, up=(0, 0, 1), cap=False)
    b.uv = [[(math.atan2(b.v[i][2] - c[2], b.v[i][0]) / PI, (b.v[i][1] - c[1]) * .14) for i in f] for f in b.f]
    b.uv = [[(u + 2 if max(q[0] for q in t) - u > 1 else u, v) for u, v in t] for t in b.uv]  # the seam behind her
    bl = s.m("BellGlow", "glow", 20)
    for a in np.arange(PI / 6, 6.2, PI / 3):  # round panes, each in a thick bronze collar
        n, w = V(math.cos(a), .14, math.sin(a)), V(-math.sin(a), 0, math.cos(a)); u = np.cross(w, n); p = c + V(math.cos(a) * 2.75, .75, math.sin(a) * 2.75)
        disc = lambda r, o: [p + n * o + w * r * math.cos(t) + u * r * math.sin(t) for t in np.linspace(0, 2 * PI, 11)[:-1]]
        k0 = len(b.f); b.loft([disc(.80, -.3), disc(.80, .20), disc(.54, .28), disc(.54, .1)], capends=False); bl.loft([disc(.55, .1), disc(.50, .2)])
        b.uv[k0:] = [[(q[0] * .3, q[1] * .3) for q in t] for t in b.uv[k0:]]
    for a in np.arange(PI / 4, 6.2, PI / 2):  # chocks under the lip, lashings from the crown to the deck
        e = V(math.cos(a), 0, math.sin(a)); s.wood.box(c * V(1, 0, 1) + e * 3.6 + V(0, 1.75, 0), (1.3, .55, 1.3), roty(-a))
        g = [c + e * .5 + V(0, 4.0, 0), c + e * 2.35 + V(0, 3.0, 0), c + e * 3.2 + V(0, .3, 0), c + e * 4.15 + V(0, -2.7, 0), c * V(1, 0, 1) + e * 4.7 + V(0, 1.7, 0)]; s.rope.tube(bez(g, 10), .13, 5, cap=False); s.iron.box(g[-1], (.5, .25, .5))
    s.line(top + V(0, -.4, 0), c + V(0, 4.6, 0), .13, .9, 6); s.iron.box(c + V(0, 4.55, 0), (.5, .7, .3)); s.line(top, (.5, 4.6, -3.4), .13)
    s.wood.tube([(-2.6, 4.4, -3.4), (2.6, 4.4, -3.4)], 1.0, 9); s.rope.tube([(-1.8, 4.4, -3.4), (1.8, 4.4, -3.4)], 1.35, 9)  # the windlass
    for sd in (1, -1):
        s.wood.box((sd * 2.9, 3.2, -3.4), (.5, 3.6, 1.8))
        s.iron.tube([(sd * 3.1, 4.4, -3.4), (sd * 3.9, 4.4, -3.4), (sd * 3.9, 6.3, -3.4), (sd * 4.8, 6.3, -3.4)], .16, 5, up=(0, 0, 1))
    with s.falling():
        a = s.mast(-9, 1.6, 21, .42, -.03, bands=3, breaks=3.6)
        s.spar((0, 7.4, -9), (0, 9, 1.8), .24)
        s.sheet("SailGaff", [(0, 18.6, -9.4), (0, 21.4, -2.6), (0, 9.4, 1.6), (0, 7.8, -8.6)], (1.7, 0, 0), SALT, opens=(0, .95)); s.spar((0, 18.4, -9.6), (0, 21.8, -2), .2)
        s.line(a(22), (0, 5, -17.4), .08); s.shrouds(a, 18, -8.4, 2, 2.0, r=.08, steps=0)
    s.hatch(-6.0, 1.5, 3.0, 2.0)
    for z in (-3, .6): s.barrel((5.6, 2.7, z), .85, 2.1)
    for i in range(3): s.rope.tube([V(-5, 1.9 + i * .3, 1) + V(math.cos(q) * 1.1, 0, math.sin(q) * 1.1) for q in np.linspace(0, 6.3, 12)], .17, 4, up=(0, 1, 0), cap=False)
    # her bone: a rib on each side of the stem, pins along the rail
    bone = s.m("Bone", "bone", 40, (1, .98, .90))
    for sd in (1, -1):
        for a, h in ((-.985, 4.3), (-.90, 3.4), (-.79, 2.5)):
            x, y, z = s.hp(a, .82); bone.tube(bez([(sd * x, y, z), (sd * (x + .55), y + h * .45, z - .5), (sd * (x * .8 + .15), y + h * .8, z - 1.1), (sd * x * .42, y + h, z - 1.5)], 7), [.36, .36, .33, .28, .22, .15, .06], 6, up=(1, 0, 0))
        for a in np.linspace(-.62, .9, 9): x, y, z = s.hp(a, 1); bone.tube([(sd * (x - .1), y, z), (sd * (x - .05), y + .75, z), (sd * (x + .05), y + 1.0, z)], [.17, .13, .20], 5, up=(0, 0, 1))
    s.bow((0, 5.3, -14.7), 0, .4, s.m("RibBow", "bone", 40)); s.wood.tube([(0, 1.6, -14.5), (0, 5.2, -14.6)], [.3, .2], 6, up=(0, 0, 1))
    s.rudder(1.9, .4)
    post = s.hp(1, 1)
    with s.turning("Tiller", (0, 3.7, post[2])): s.wood.tube([(0, 3.7, post[2] + .2), (0, 3.9, 15.6), (0, 4.6, 13.2)], [.24, .2, .12], 6, up=(1, 0, 0))
    s.dentils(.86, 22, (.22, .34, .34), bone, -.80, .92, .14); s.moulding(.62, .16, out=.12); s.fan(2.3, 1.5, bone, 9, .22)
    s.anchor(-.66, .95, 1, .74); s.anchor(-.66, .95, -1, .74); s.plates([(.16, .46, 3.2, 1.3, 1), (-.34, .5, 2.6, 1.2, -1)], .8); s.mended([(-.28, .5, 3.4, 1), (.55, .5, 3.6, 1), (.2, .5, 3.6, -1), (.6, .56, 2.8, -1)])
    for sd in (1, -1):
        for a in (-.1, .3, .66): s.fender(a, .62, 1.7, sd)
    hel = s.m("Helmets", "bronze", 45); hel.loft([ring((-5.4, 1.8 + y, -2.6), r, 10) for y, r in ((0, 1.0), (.3, .9), (.5, .62), (.9, .8), (1.4, .78), (1.8, .45), (1.95, .1))]); s.iron.loft([ring((-5.4, 2.95, -3.3 - q), r, 7, "z") for q, r in ((0, .34), (.14, .3))])  # a diver's helmet
    s.places["tiller"] = (0, 3.7, post[2]); s.places["lamp"] = (5.8, 6.9, 14)
    s.lantern(5.8, 5.6, 14, .7, (5.8, 3.4, 14))
    return s


# ==================================================================== Class II: small ships, each with one trade.
def cutter():
    """StormWall's pilot cutter: scouting. Low, narrow, one enormous sail, a copper rod that takes the lightning, a storm bird under the bowsprit."""
    s = Ship("cutter", L=25, B=6.6, D=3.6, R=4.2, sf=2.6, sa=1.6, ea=1.9, eb=.95, rb=.36, stem=((0, -3), (.35, 0), (1, 1.0)), stern=((0, 0), (1, 5.5)), kup=(1.6, 3.0), fine=(1.6, 2.2))
    s.hull(8, .15, ((.74, .26), (.985, .3)), 21, paint="paintpale", tone=(.60, .65, .69), trim=(.71, .65, .51))
    cu = s.m("Copper", "copper", 25, VERDIGRIS)
    for side in (1, -1):  # copper on her bottom, green with age, and a shoe of it up the stem
        g = [[(side * (s.hp(q, u)[0] + .22), *s.hp(q, u)[1:]) for q in np.linspace(-.97, .97, 20)] for u in np.linspace(.04, .52, 5)]
        n0 = len(cu.f); cu.quadgrid(g, lambda i, j: (j * .3, i * .3)); cu.facing(n0, lambda p: (side, 0, 0))
    cu.tube([V(0, *s.hp(-1, u)[1:]) for u in (.1, .35, .6, .86)], .42, 4, 1, up=(1, 0, 0), twist=PI / 4)
    s.dentils(.865, 44, (.3, .5, .34), s.m("HullTrim", "paintpale"), -.88, .92)
    s.deck(-22, 27, 2.6, 10, .4)
    s.house(0, 5.2, 4.4, 8, 2.6, 2.6, .3, "copper", eave=.4, lit=(1, 1, 0, 0))
    for z in np.linspace(-19, 25, 14):  # her frames stand through the rail, a lifeline between them
        for sd in (1, -1): x = s.inside(z, 4.6); y = s.rail(z / s.L); s.wood.tube([(sd * (x - .25), y - .6, z), (sd * (x - .3), y + 1.0, z)], [.2, .14], 4, up=(0, 0, 1))
    for sd in (1, -1): s.rope.tube([(sd * (s.inside(z, 4.6) - .3), s.rail(z / s.L) + .85 - .18 * (i % 2), z) for i, z in enumerate(np.linspace(-19, 25, 27))], .07, 4, cap=False)
    bs = [(0, 6, -21), (0, 8.7, -32), (0, 10.9, -42)]
    s.m("Bowsprit", "wood_hull").tube(bs, [.55, .5, .22], 7, up=(1, 0, 0)); s.iron.tube([bs[1], (0, 1.6, -25.6)], .11, 4, up=(1, 0, 0))
    # a net under the bowsprit, for whoever takes in the jib
    e = [[V(sd * w, y, z) for sd, w in ((-1, 1.9 * k), (-.5, 1.0 * k), (.5, 1.0 * k), (1, 1.9 * k))] for y, z, k in ((5.6, -23.6, 1), (6.2, -26.4, .9), (6.9, -29.4, .65), (7.7, -32, .2))]
    for r in e: s.rope.tube([r[0], r[1] - V(0, .5, 0), r[2] - V(0, .5, 0), r[3]], .05, 3, cap=False)
    for i in range(4): s.rope.tube([r[i] - V(0, .5 if i in (1, 2) else 0, 0) for r in e], .05, 3, cap=False)
    # the storm bird: carved head, wings laid back along both bows
    bird = s.m("Carving", "wood_deck", 35, (1.0, .93, .78)); h = V(0, 6.0, -26.8)
    bird.loft([ring(h + V(0, dy, dz), r, 8, "z", 1.1) for dz, dy, r in ((3.2, -1.5, .75), (1.6, -.7, .85), (.2, .1, .9), (-.9, .3, .78), (-1.6, .15, .42), (-2.7, -.35, .17), (-3.1, -.9, .05))])
    for sd in (1, -1):
        s.iron.loft([ring(h + V(sd * q, .45, -.55), r, 6, "x") for q, r in ((.6, .2), (.86, .16))])
        for f in range(5): bird.loft([[p + R @ V(o, k * w, 0) for k, o in ((-1, .02), (0, .2), (1, .02))] for a, w in ((-.95 + .012 * f, .30), (-.80 + .03 * f, .34), (-.62 + .05 * f, .22), (-.56 + .055 * f, .03)) for p, R in (s.at(a, .97 - .055 * f, sd, .1 + .03 * f),)])
    with s.falling():
        a = s.mast(-5, 2.6, 60, .85, .045, bands=5, breaks=4.4); M = s.m("Masts", "wood_hull", 40)
        rod = s.m("MastRod", "copper", 40, (.62, .72, .62)); rod.tube([a(61), a(68), a(74)], [.22, .16, .03], 5, up=(1, 0, 0))
        for y in (64, 67): rod.loft([ring(a(y), .75, 8), ring(a(y + .5), .9, 8), ring(a(y + 1), .1, 8)])
        s.spar((0, 7.6, -4.6), (0, 10.2, 33), .42); s.spar(a(43) + V(0, 0, 1), (0, 60, 18), .36)
        s.sheet("SailMain", [a(43) + V(0, .4, 1.0), (0, 60, 17.6), (0, 10.8, 32.4), (0, 8.4, -3.6)], (4.6, 0, 0), YELLOW, bow=(0, .8, 1.2, 0), opens=(.05, .75))
        s.sheet("SailTop", [a(61), a(61) + V(0, -.4, .6), (0, 60.6, 17.2), a(44.4) + V(0, 0, 1)], (1.8, 0, 0), YELLOW, opens=(.75, 1))
        # the two headsails roll up along their stays
        s.sheet("SailStay", [(0, 7.4, -23), a(43.6) + V(0, 0, -.4), (0, 8.4, -7.8), (0, 8.2, -8.2)], (2.4, 0, 0), YELLOW, opens=(0, .35))
        s.sheet("SailJib", [(0, 10.4, -39), a(50) + V(0, 0, -.5), (0, 12.8, -14), (0, 12.6, -14.4)], (3.0, 0, 0), YELLOW, opens=(.4, .9))
        s.shrouds(a, 43, -4.4, 3, 1.7, r=.1)
        for q, y in ((-41.5, 60), (-32, 50), (-24, 44)): s.line((0, float(np.interp(-q, [21, 32, 42], [6, 8.7, 10.9])), q), a(y), .09)
        s.line((0, 60, 17.6), a(60), .07); s.line((0, 10.0, 31), (0, 6.6, 28), .1)
    s.hatch(-10.5, 2.6, 3, 3); s.coil((-3.4, 2.6, -7), .9); s.coil((2.8, 2.6, 13), 1.0, 4)
    for sd in (1, -1): s.anchor(-.74, .85, sd, .86); s.fender(.1, .55, 1.6, sd); s.fender(.5, .5, 1.6, sd)
    s.spar((3.9, 3.2, -7), (3.4, 3.3, 16), .2, s.wood); s.spar((4.2, 3.6, -5), (3.7, 3.6, 13), .15, s.wood)  # spare spars, lashed
    s.mended([(-.35, .66, 4.4, 1), (.28, .56, 3.6, 1), (.05, .70, 4.0, -1), (.55, .62, 3.2, -1)])
    s.fan(3.4, 1.5, s.m("HullTrim", "paintpale")); s.wheel(20, 2.6, .8); s.rudder(2.6, .4); s.lantern(0, 8.4, 29, .8, (0, 6, 27.4)); s.places["lamp"] = (0, 9.8, 29)
    s.wood.tube([(0, 2.6, -14.6), (0, 6.6, -14.9)], [.4, .3], 6, up=(0, 0, 1)); s.bow((0, 6.8, -15), 0, .6, s.m("RibBow", "wood_deck", 40))
    s.solids = [((0, 4.6, 5.2), (4.8, 4, 8.6))]
    return s


def lifter():
    """Salvage: two slim hulls and the space between them, a gantry with a great drum, patched with whatever the sea gave back."""
    s = Ship("lifter", L=31, B=4.6, D=2.8, R=5.2, sf=2.0, sa=1.2, ea=2.6, eb=.75, double=True, ra=2.8, rb=.75, stem=((0, 0), (1, 2.2)), stern=((0, 0), (1, 1.6)), kup=(1.0, 1.4), fine=(1.2, 1.2))
    s.hull(7, .16, ((.72, .28), (.98, .34)), 17, paint="paintpale", tone=(.57, .475, .42), trim=(.30, .29, .29))
    s.deck(-27, 27, 4.2, 8, .35)
    s.plates([(-.62, .55, 3.4, 1.7, 1), (.12, .40, 4.2, 2.0, 1), (.52, .62, 3.0, 1.5, 1), (-.30, .45, 3.8, 1.8, -1), (.36, .60, 3.2, 1.6, -1)]); s.mended([(-.25, .74, 4.0, 1), (.32, .78, 3.4, 1), (-.62, .7, 3.4, -1), (.05, .76, 4.2, -1)])
    s.iron.tube([V(0, *s.hp(-1, u)[1:]) for u in (.12, .4, .7, 1.0)], .55, 4, 1, up=(1, 0, 0), twist=PI / 4)
    s.iron.loft([[V(x * w, y, -30.6 - d) for x in (-1, 1)] + [V(x * w, y + h, -30.6 - d) for x in (1, -1)] for d, w, y, h in ((0, .7, 4.6, 2.2), (1.4, .5, 4.9, 1.6), (3.2, .08, 5.6, .5))])  # an iron prow for pushing
    for a in (-.5, -.1, .3, .7):
        for sd in (1, -1): s.fender(a, .55, 1.8, sd)
    for m in s.meshes.values():  # one hull, twice
        n = len(m.v)
        if not n: continue
        v, f, uv = list(m.v), list(m.f), list(m.uv)
        m.v = [p + V(-12, 0, 0) for p in v] + [p + V(12, 0, 0) for p in v]; m.f = f + [[i + n for i in q] for q in f]; m.uv = uv + uv
    s.twin = 12
    w, d = s.wood, s.planks
    for z in (-19, -17, 13, 17, 24): w.box((0, 6.0, z), (30, 1.2, 1.5))
    for z in (-19, 24):  # iron straps where the beams sit on the hulls
        for x in (-12, 12): s.iron.box((x, 6.0, z), (1.1, 1.5, 1.9)); s.iron.box((x + 3, 6.0, z), (.5, 1.4, 1.8)); s.iron.box((x - 3, 6.0, z), (.5, 1.4, 1.8))
    d.box((0, 6.9, -18), (27, .5, 10)); d.box((0, 6.9, 19.6), (27, .5, 14.6))
    s.balusters([(-13.4, 7, -23), (13.4, 7, -23)], 2.6); s.balusters([(-13.4, 7, 26.7), (13.4, 7, 26.7)], 2.6)
    # the gantry: two A-frames and the beam between, blocks and a lifting drum
    g = s.m("Gantry", "wood_hull", 40)
    for z in (-12.5, 12.5):
        for sd in (1, -1): s.spar((sd * 14.6, 5.4, z), (sd * 2.6, 35, z * .55), .85, g); s.iron.box((sd * 14.6, 6, z), (2.3, 1.1, 2.3))
        for y, x in ((20.4, 9.0), (28, 5.9)): g.tube([(-x, y, z * (1 - .45 * (y - 5.4) / 29.6)), (x, y, z * (1 - .45 * (y - 5.4) / 29.6))], .5, 6)
    g.box((0, 35.2, 0), (4.6, 1.8, 19)); g.box((0, 37, 0), (2.4, 1.6, 12))
    for z in (-3, 3):
        s.iron.tube([(-1.2, 32.8, z), (1.2, 32.8, z)], 1.7, 10)
    w.tube([(-6, 10, 19), (6, 10, 19)], 1.7, 10); s.rope.tube([(-4.4, 10, 19), (4.4, 10, 19)], 2.3, 10)
    for sd in (1, -1):
        w.box((sd * 6.4, 9, 19), (.8, 4.8, 3)); s.line((sd * 1.2, 11.5, 18), (sd * .8, 34, 3), .14)
        for a in np.arange(0, 6, PI / 3): s.iron.tube([V(sd * 7.2, 10, 19), V(sd * 7.2, 10 + 3.2 * math.sin(a), 19 + 3.2 * math.cos(a))], .16, 4)
    # the catch: the broken bow of an old wreck, slung between the hulls
    # A fishing boat's bow, planks sprung and ribs bare where she broke, hung high enough to see daylight under her keel.
    wreck, ribs, weed, rnd = s.m("Wreck", "paintpale", 25, (.62, .66, .66)), s.m("WreckRibs", "wood_deck", 30, (.62, .60, .54)), s.m("WreckWeed", "canvas", 40, (.30, .38, .24)), np.random.default_rng(5)
    def at(e, u, sd, out=0.0): c = 1.45 * u; b = 5.7 * e ** .62 + .12 + out; return V(sd * b * math.sin(c), 7.0 + .8 * (1 - e) ** 2 + (6.4 + 2.2 * (1 - e)) * (1 - math.cos(c)) / .88, -8.5 + 15 * e)
    for sd in (1, -1):
        for row in range(6):
            end = .70 + .30 * rnd.random(); cut = .35 + .2 * rnd.random() if row in (2, 4) and sd > 0 else None
            for e0, e1 in (((0, end),) if cut is None else ((0, cut), (cut + .14, end))):
                E = np.linspace(e0, e1, 7)
                for o, f in ((.0, 1), (-.22, -1)):
                    n0 = len(wreck.f); wreck.quadgrid([[at(e, (row + k) / 6, sd, o + (.1 if k == .04 else 0)) for e in E] for k in (.04, .96)], lambda a, b_: (E[b_] * 1.4 + row * .3, row * .25 + a * .24)); wreck.facing(n0, lambda p, f=f, sd=sd: (sd * f, 0, 0))
        for e in (.16, .30, .44, .58, .72, .86, 1.0): ribs.tube([at(e, u, sd, -.5) for u in np.linspace(.02, 1.0 + .16 * rnd.random() - (.35 if e == 1.0 and sd > 0 else 0), 7)], [.34, .32, .3, .28, .26, .22, .12], 4, up=(0, 0, 1))
        for e, u, l in ((.25, .55, 3.0), (.52, .3, 3.6), (.66, .8, 4.2), (.9, .45, 3.2)):  # weed that came up with her
            p = at(e, u, sd, .12); weed.poly([p + V(0, .3, -.7), p + V(0, .3, .7), p + V(sd * .1, -l * .7, .5), p + V(0, -l, -.1), p + V(sd * .1, -l * .6, -.5)], [(0, 0), (1, 0), (1, .7), (.5, 1), (0, .6)]); weed.poly([p + V(0, .3, .7), p + V(0, .3, -.7), p + V(sd * .1, -l * .6, -.5), p + V(0, -l, -.1), p + V(sd * .1, -l * .7, .5)], [(0, 0), (1, 0), (1, .7), (.5, 1), (0, .6)])
    ribs.tube([at(1.04, 0, 1), at(.5, 0, 1), at(0, 0, 1), V(0, 11.5, -9.4), V(0, 17.4, -10.4)], [.4, .42, .45, .42, .3], 5, up=(1, 0, 0))
    for e, z in ((.30, -3.4), (.76, 3.4)):  # two slings under her, up to the blocks
        L = [at(e, u, -1, .22) for u in np.linspace(1, .1, 6)] + [at(e, u, 1, .22) for u in np.linspace(.1, 1, 6)]; s.rope.tube([V(-.9, 32, z), *L, V(.9, 32, z)], .24, 5, up=(0, 0, 1), cap=False)
    # what else came up: an old figurehead on the port side, a wheel, an anchor too large for her, chain
    f = s.m("Carving", "wood_deck", 35, (.66, .74, .66)); c = V(-9.0, 7.1, -20)
    f.loft([ring(c + V(0, y, z), r, 7, "y") for y, z, r in ((0, 0, .8), (1.2, -.2, .95), (2.4, -.6, .62), (3.0, -.7, .85), (3.9, -.9, .7), (4.4, -.9, .3), (4.9, -.8, .44), (5.6, -.8, .5), (6.2, -.7, .2))]); s.line(c + V(0, 3, 0), (-9, 7, -15.6), .1); s.line(c + V(0, 3, 0), (-11.6, 7, -21.6), .1)
    c = V(9.6, 9.2, -21.6); T = rotx(-.25); w.tube([c + T @ V(math.cos(t) * 1.9, math.sin(t) * 1.9, 0) for t in np.linspace(0, 2 * PI, 15)], .22, 5, up=(0, 0, 1), cap=False)
    for t in np.arange(0, PI, PI / 4): e = T @ V(math.cos(t), math.sin(t), 0) * 2.5; w.tube([c - e, c + e], .12, 4, up=(0, 0, 1))
    k = V(4.6, 7.4, -19); s.iron.tube([k, k + V(0, .2, 5.2)], .3, 5, up=(1, 0, 0)); s.iron.tube([k + V(x, .1, z) for x, z in ((-2.2, 1.6), (-1.4, .4), (0, 0), (1.4, .4), (2.2, 1.6))], [.1, .3, .36, .3, .1], 5)
    for i in range(9): s.iron.box((2.6 + math.sin(i * 1.3) * .8, 7.3 + .05 * (i % 3), -21 + i * .55), (.5, .25, .75), roty(i * .9))
    for p in ((-4.4, 7.1, -20.6), (-2.0, 7.1, -21.2), (-3.6, 9.2, -20.8)): s.crate(p, 2.0, p[0])
    s.coil((10.4, 7.1, 15), 1.3, 4, .22)
    # she sails with two leaning masts, one in each hull; the starboard one can be shot away
    def rig(sd, name, opens):
        a = s.mast(-19.4, 5, 43, .6, .02, x=sd * 14, bands=4, xrake=-sd * .02, breaks=3.6 if sd > 0 else None); c = a(45)
        s.spar(c + V(0, -14, -9), c + V(0, 3, 10), .34); s.sheet(name, [c + V(0, -14, -8.6), c + V(0, 2.6, 9.6), c + V(0, -27, 16), c + V(0, -30, -6)], (2.6, 0, 0), PATCHED, bow=(0, 1, 1, 0), opens=opens)
        s.line(a(47), (sd * 12, 7, -33), .1)
        for k in (0, 1): s.line(a(40), (sd * (16.4 if k else 8), 6, -17 + 3 * k), .1)
    with s.falling(): rig(1, "SailStarboard", (.3, 1))
    was, s._over = s._over, {"Masts": "MastPort"}; post = s.post; rig(-1, "SailPort", (0, .7)); s.post = post; s._over = was
    s.house(-10.4, 22.2, 5.6, 6, 7.1, 5, .5, lit=(1, 1, 1, 0), chimney=True)
    for sd in (1, -1): s.stairs(sd * 10.4, 4.3, 7.1, 9.2, 3.2, 2.2); s.stairs(sd * 10.4, 4.3, 7.1, -9.8, -3.2, 2.2)  # from the hulls up to the platforms
    s.wheel(23.4, 7.1, .8); s.lantern(12, 11, 26, .8, (12, 7, 26)); s.places["lamp"] = (12, 12.4, 26); s.lantern(-12, 11, -26, .8, (-12, 7, -26))
    s.wood.tube([(0, 7.1, -22), (0, 10.4, -22.2)], [.45, .34], 6, up=(0, 0, 1)); s.bow((0, 10.6, -22.4), 0, .62, s.m("RibBow", "wood_deck", 40))
    s.solids = [((0, 6.9, -18), (27, .6, 10)), ((0, 6.9, 19.6), (27, .6, 14.6)), ((-10.4, 10.4, 22.2), (6, 7, 6.4)), ((0, 35.8, 0), (4, 2.6, 18)), ((0, 11, 0), (8, 7, 13))]
    s.beams = [((sd * 14.6, 5.4, z), (sd * 2.6, 35, z * .55), .85) for z in (-12.5, 12.5) for sd in (1, -1)]
    return s


def cog():
    """Orchard cog: cargo. Round as a barrel, straight stem, one broad sail, a carved wooden fort at each end."""
    s = Ship("cog", L=29, B=12.4, D=5.4, R=9.2, sf=4.6, sa=4.0, ea=2.7, eb=.62, double=True, ra=2.9, rb=.62, stem=((0, 0), (1, 9)), stern=((0, 0), (1, 4)), kup=(2.4, 2.6), ub=.62, bq=.55, fine=(.9, .9))
    green = (.39, .45, .30)
    s.hull(9, .3, ((.62, .55), (.985, .55)), 21, paint="paintpale", tone=(.90, .87, .79), trim=green, band=(6,))
    s.deck(-27, 28, 6.4, 10, .7); trim, oak = s.m("HullTrim", "paintpale", 25), s.m("Carving", "wood_deck", 35, (.98, .80, .58))
    s.dentils(.84, 34, (.4, .9, .55), oak, -.88, .90, .2)
    for z in (-14, -4, 6, 16): s.wood.tube([(-s.inside(z, 8) - 1.4, 8, z), (s.inside(z, 8) + 1.4, 8, z)], .62, 4, twist=PI / 4)  # beam ends through the planking
    for a in np.linspace(-.72, .76, 9):  # frames outside the planks, as thick as a man
        for sd in (1, -1): s.wood.tube([s.at(a, u, sd, .22)[0] for u in np.linspace(.42, .99, 6)], .36, 4, .8, up=(sd, 0, 0), twist=PI / 4)
    for z0, z1, y, w in ((-37.4, -22, 17.0, 6.6), (14, 33.5, 18.4, 9.0)):  # the two forts: they grow out of the hull on carved knees
        Z = np.linspace(z0, z1, 6); b = [min(w, max(2.6, s.inside(z, s.rail(float(np.clip(z / s.L, -1, 1))) - .3) + 1.3)) for z in Z]
        for yy, up in ((y + .3, 1), (y - .3, -1)): n0 = len(s.planks.f); s.planks.quadgrid([[(k * q, yy, z) for k in (-1, 0, 1)] for z, q in zip(Z, b)], lambda i, j: (j * q_(w), i * .4)); s.planks.facing(n0, lambda p, up=up: (0, up, 0))
        low = lambda p: z0 > 0 and p[2] > z1 - .1
        edge = [V(-q, y, z) for z, q in zip(Z, b)][::-1] + [V(q, y, z) for z, q in zip(Z, b)]; edge.append(edge[0])
        for h, r in ((.0, .5), (3.7, .4)): s.wood.tube([p + V(0, 1.5 if h and low(p) else h, 0) for p in edge], r, 4, 1, twist=PI / 4)
        n0 = len(s.wood.f)
        for f in (1, -1): s.wood.quadgrid([[p + V(0, 1.4 if h and low(p) else h, 0) for p in edge] for h in ((0, 3.6) if f > 0 else (3.6, 0))], lambda i, j: (j * .9, i * .5))
        for p, q in zip(edge[:-1], edge[1:]):  # painted boards between the posts, a merlon on each
            m, e = (p + q) / 2, q - p; L = float(np.linalg.norm(e)); R = roty(math.atan2(e[0], e[2])); o = m - V(0, 0, (z0 + z1) / 2); o[1] = 0; o /= np.linalg.norm(o) + 1e-9
            s.wood.box(p + V(0, .8 if low(p) else 1.9, 0), (.8, 2.0 if low(p) else 4.2, .8))
            if low(p) or low(q): continue
            trim.box(m + V(0, 1.95, 0) + o * .12, (.34, 2.1, L * .72), R); trim.box(m + V(0, 4.6, 0), (.5, 1.5, L * .5), R)
        for z, q in zip(Z, b):
            rr = s.rail(float(np.clip(z / s.L, -1, 1))); i = max(.4, s.inside(z, rr - .2))
            for sd in (1, -1): s.wood.tube([(sd * i, min(rr - 1.4, y - 1), z), (sd * (i + .25), (rr + y) / 2, z), (sd * q * .96, y - .2, z)], [.5, .42, .5], 4, up=(0, 0, 1), twist=PI / 4)
    s.scroll(1.7, .8, 1.2, oak, back=-.2)
    s.house(0, 24, 9, 9, 6.6, 7.6, .1, ridge="x", lit=(0, 0, 0, 1), eave=0)
    with s.falling():
        a = s.mast(-1, 6.4, 56, 1.35, .01, bands=7, breaks=6)
        s.square("SailMain", a, 56, 17.5, 19, 33, 7.5, GREEN, opens=(.05, .95))
        nest = [ring(a(60) + V(0, dy, 0), r, 10) for dy, r in ((-.4, 2.0), (.2, 2.5), (3.0, 3.0), (3.0, 2.7), (.4, 2.2))]; s.m("Masts", "wood_hull", 40).loft(nest)
        s.shrouds(a, 55, -1, 5, 2.2, r=.13); s.line(a(60), (0, 17, -36), .13); s.line(a(60), (0, 22, 33), .13)
    s.hatch(9, 6.4, 8, 6); s.stairs(-5.6, 6.6, 18.6, 7.5, 6.6, 2.6); s.stairs(5.2, 6.6, 17.2, -14.5, -7.4, 2.4)
    for i, p in enumerate(((-8, 6.4, -8), (-5.4, 6.4, -9), (-7.4, 8.8, -8.4), (8, 6.4, 4), (7.6, 6.4, 7), (7.8, 6.4, -10))): s.crate(p, 2.4, i * .7)
    for p in ((-9.4, 7.6, 2), (-9.4, 7.6, 4.4), (-9, 9.6, 3.2)): s.barrel(p, 1.0, 2.4)
    for i, p in enumerate(((3.4, 6.5, 13), (-3.6, 6.5, -13), (9.2, 6.5, 0), (-8.8, 6.5, -4))): basket(s, p, 1.25)
    s.spar((0, 14, -4), (13, 27, 8), .4, s.wood); s.line((0, 14, -4), (0, 6.6, -4), .5, mesh=s.wood); s.line((13, 27, 8), (13, 16, 8), .12); s.crate((13, 13.2, 8), 3)  # the cargo boom at work
    for q in ((-1.5, 0), (1.5, 0)): s.line((13 + q[0], 13.2, 8), (13, 18, 8), .1)
    s.spar((0, 14.4, -35), (0, 25, -50), .55, s.wood); s.rudder(4, .8)
    for sd in (1, -1):
        s.anchor(-.66, 1.45, sd, .80)
        for a_ in (-.35, 0, .35): s.fender(a_, .95, 3.2, sd, .97)
    s.mended([(-.42, .60, 5.6, 1), (.20, .55, 6, 1), (.5, .66, 4.6, -1), (-.12, .58, 5.4, -1)])
    s.wheel(29.6, 18.7, .85); s.lantern(2.2, 24, 34.2, 1.0, (2.2, 20.4, 33.2)); s.places["lamp"] = (2.2, 25.8, 34.2)
    s.wood.tube([(0, 17.3, -33), (0, 21.6, -33.3)], [.5, .4], 6, up=(0, 0, 1)); s.bow((0, 21.8, -33.6), 0, .75, s.m("RibBow", "wood_deck", 40))
    s.solids = [((0, 18.6, -29.7), (11, 4.4, 15)), ((0, 20.2, 23.8), (17, 4.4, 19)), ((0, 10.4, 24), (9, 7.6, 9)), ((13, 14.7, 8), (3, 3, 3))]
    return s


def longship():
    """Dalbry longship: shallow and quick, thirty oars, up any river and any beach."""
    s = Ship("longship", L=39, B=8.0, D=1.9, R=4.4, sf=4.2, sa=3.8, pf=3.4, pa=3.4, ea=2.3, eb=.95, double=True, ra=2.3, rb=.95, stem=((0, 0), (1, 3)), stern=((0, 0), (1, 3)), kup=(1.6, 1.6), ub=.66, bq=.8, fine=(.8, .8), kb=(.6, .6))
    s.hull(7, .2, ((.985, .3),), 25, paint="paintpale", tone=(.71, .65, .56), trim=(.34, .45, .53))
    s.deck(-34, 34, 1.6, 10, .4); oak = s.m("Carving", "wood_deck", 35, (1.0, .78, .50))
    ends = {}
    for sg in (-1, 1):  # both ends rise; the bow carries a wolf's head, the stern curls
        P = bez([(0, -.4, sg * 33), (0, 5.6, sg * 40.2), (0, 10.4, sg * 42.6), (0, 15.6, sg * 42.4), (0, 17.8, sg * 40.0), (0, 16.4, sg * 38.0) if sg > 0 else (0, 18.6, sg * 41.6)], 17); W = np.interp(np.linspace(0, 1, 17), [0, .5, .85, 1], [1.1, 1.0, .75, .3 if sg > 0 else .9]); ends[sg] = P
        s.wood.tube(P, list(W), 6, 1.1, up=(1, 0, 0))
        for o in (0, PI):  # two carved ribbons that wind about each other up the neck, over and under
            T = []
            for q in np.linspace(.22, .84, 40):
                i = q * 16; k = int(i); c = P[k] + (P[min(k + 1, 16)] - P[k]) * (i - k); t = P[min(k + 1, 16)] - P[max(k - 1, 0)]; t = t / np.linalg.norm(t); n = np.cross(t, V(1, 0, 0)); r = float(np.interp(i, range(17), W)) * 1.06; ph = q * 34 + o; T.append(c + V(1, 0, 0) * math.cos(ph) * r + n * math.sin(ph) * r)
            oak.tube(T, .17, 4, up=(1, 0, 0))
    h, g = V(0, 19.4, -42.4), 1.22; H = lambda x, y, z: h + V(x, y, -z) * g  # x aside, y up, z towards the nose
    six = lambda z, y, w, t, top=.62: [H(x * w, y + e * t, z) for x, e in ((-.62, -1), (-1, -.25), (-top, 1), (top, 1), (1, -.25), (.62, -1))]
    s.wood.loft([six(*q) for q in ((-2.6, -.5, 1.15, 1.3), (-1.4, .05, 1.65, 1.65), (.2, .2, 1.72, 1.7), (1.25, .15, 1.45, 1.45, .7), (1.75, -.35, 1.0, .95, .7), (3.0, -.55, .82, .74, .7), (4.0, -.62, .70, .62, .7), (4.25, -.66, .45, .42, .7))])  # broad skull, a clear step at the brow, short muzzle
    s.wood.loft([six(*q) for q in ((.2, -1.55, 1.15, .5), (1.6, -1.95, .82, .36), (3.0, -2.2, .62, .28), (3.6, -2.2, .4, .2))])  # the jaw hangs open
    s.iron.loft([[H(x * w, -.18 + e * w * .8, z) for x, e in ((-1, -.6), (-1, .5), (1, .5), (1, -.6))] for z, w in ((3.7, .42), (4.45, .34))])  # nose
    bone = s.m("Teeth", "wood_deck", 30, (.96, .93, .86))
    for sd in (1, -1):
        ear = [H(sd * .35, 1.55, -.9), H(sd * 1.45, 1.2, -.9), H(sd * 1.35, 1.2, -.1), H(sd * .5, 1.55, .1)]; tip = H(sd * 1.25, 4.3, -.8); s.wood.loft([ear, [p + (tip - p) * .55 + V(sd * .1, 0, 0) for p in ear], [p + (tip - p) * .97 for p in ear]])
        oak.loft([[H(sd * x, y, z) for x, y, z in ((.62, 1.75, .13), (1.22, 1.5, -.02), (1.2, 1.55, .1))], [tip + V(0, -.5, -.1)] * 3])  # inside of the ear
        oak.tube([H(sd * .25, .75, 2.0), H(sd * .85, 1.35, 1.5), H(sd * 1.6, 1.0, .5)], [.2, .34, .12], 5, up=(0, 1, 0))  # brow
        s.iron.loft([ring(H(sd * q, .55, 1.25), r, 7, "x") for q, r in ((.75, .40), (1.32, .26))]); bone.loft([ring(H(sd * q, .55, 1.34), r, 6, "x") for q, r in ((1.2, .20), (1.44, .11))])
        for i in range(4): bone.tube([H(sd * (.72 - .05 * i), -1.1, 3.7 - i * .62), H(sd * (.70 - .05 * i), -1.1 - (1.0 if i == 0 else .5), 3.65 - i * .62)], [.17, .02], 4, up=(0, 0, 1))
        bone.tube([H(sd * .5, -2.0, 3.2), H(sd * .5, -1.2, 3.25)], [.15, .02], 4, up=(0, 0, 1))
        for i, (y, z, l) in enumerate(((.5, -1.0, 1.7), (-.4, -.7, 2.0), (-1.2, -.6, 1.9))): oak.loft([[H(sd * (1.5 + a), y + b, z + c) for a, b, c in ((0, .5, .2), (.28, 0, .1), (0, -.5, .2), (-.3, 0, -.1))], [H(sd * 2.25, y - .45 * l, z - l)] * 4])  # cheeks
    P = ends[-1]  # a thick ruff, lock over lock, down the first third of the neck
    for row, q in enumerate((14.4, 13.2, 12.0, 10.8, 9.6)):
        k = int(q); c = P[k] + (P[k + 1] - P[k]) * (q - k); t = P[k + 1] - P[k - 1]; t = t / np.linalg.norm(t); n = np.cross(t, V(1, 0, 0)); w = 2.15 - .13 * row
        for e in range(9):
            a = (e + .5 * (row % 2)) * 2 * PI / 9; o = V(1, 0, 0) * math.cos(a) + n * math.sin(a); u = np.cross(t, o); l = 2.7 - .15 * row
            (oak if (e + row) % 3 else s.wood).loft([[c + o * w * .45 + u * .5, c + o * w * .8, c + o * w * .45 - u * .5], [c + o * w * 1.05 + u * .55 - t * l * .45, c + o * w * 1.32 - t * l * .4, c + o * w * 1.05 - u * .55 - t * l * .45], [c + o * w * 1.22 - t * l] * 3])
    s.scales(.86, 34, .62, oak, -.86, .86, .16)
    s.bank = [(s.inside(z, 2.9) + .1, 2.9, z) for z in np.linspace(-24.5, 11.5, 10)]  # where each oar turns; one mesh a side, the game sets out the rest
    for sd, n in ((1, "OarStarboard"), (-1, "OarPort")):
        x, y, _ = s.bank[6]
        with s.turning(n, (sd * x, y, 0)):
            o = s.m(n, "wood_deck"); h_, e = V(sd * (x - 4.7), y + .8, 0), V(sd * (x + 13), y - 2.2, 0); way = (e - h_) / np.linalg.norm(e - h_)
            o.tube([h_, h_ + way * 1.6, h_ + way * 2.0, V(sd * x, y, 0), e - way * 3, e - way * .4], [.11, .11, .18, .19, .15, .1], 6, up=(0, 0, 1)); o.box(e - way * 1.5, (3.2, .12, 1.0), rotz(math.atan2(way[1], way[0])))
            o.tube([V(sd * x, y, 0) - way * .3, V(sd * x, y, 0) + way * .3], .27, 6, up=(0, 0, 1))
    for x, y, z in s.bank:
        for sd in (1, -1): s.iron.box((sd * (x + .02), y, z), (.3, .85, .95)); s.planks.box((sd * 2.9, 2.35, z - 1.15), (3.8, .25, 1.0)); (s.wood if int(z) % 3 else s.planks).box((sd * 5.4, 2.05, z + .9), (1.3, .9, 1.0))  # port, bench, the rower's own chest
    zs = np.linspace(-25, 25, 15)
    sh = s.m("Shields", "paintpale", 30, (1, .96, .86)); sr = s.m("ShieldsB", "paintpale", 30, (.36, .48, .58))
    for i, z in enumerate(zs[:-1] + 1.8):
        for sd in (1, -1):
            c = V(sd * (s.inside(z, 4.2) + .55), 4.6, z)
            (sh if i % 2 else sr).loft([ring(c + V(sd * d, 0, 0), r, 12, "x") for d, r in ((0, 1.6), (.2, 1.6), (.3, .5))]); s.iron.loft([ring(c + V(sd * d, 0, 0), r, 7, "x") for d, r in ((.2, .55), (.5, .42), (.75, .1))])
    with s.falling():
        a = s.mast(1, 1.6, 45, .95, 0, bands=4, breaks=4)
        s.square("SailMain", a, 44, 15.5, 17, 28, 6, FJORD, opens=(.05, .95))
        s.shrouds(a, 43, 2, 3, 2.0, r=.11, steps=0); s.line(a(46), (0, 14.6, -42.6), .12); s.line(a(46), (0, 14.6, 42.6), .12)
    # a tent of hides over the stern benches, a cauldron, a sledge to pull her over land
    t = s.m("Hides", "canvas", 50, (.62, .50, .38)); g = [[V(sd * w, y + .25 * math.sin(z * 1.4), z) for sd, w, y in ((-1, 5.0, 3.6), (-1, 2.6, 6.0), (0, 0, 7.6), (1, 2.6, 6.0), (1, 5.0, 3.6))] for z in np.linspace(15, 24, 6)]; t.quadgrid(g, lambda i, j: (i * .2, j * .25)); t.quadgrid(g[::-1], lambda i, j: (i * .2, j * .25))
    for z in (15, 24): s.wood.tube([(-5.2, 2, z), (.3, 8.4, z)], .16, 4, up=(0, 0, 1)); s.wood.tube([(5.2, 2, z), (-.3, 8.4, z)], .16, 4, up=(0, 0, 1))
    s.wood.tube([(0, 7.6, 14.4), (0, 7.6, 24.6)], .14, 4); s.iron.loft([ring((0, 1.7 + y, -14), r, 9) for y, r in ((0, .5), (.4, 1.0), (1.2, 1.1), (1.5, .95), (1.5, .8), (.6, .85))])
    with s.turning("Tiller", (6.2, 4.4, 30.6)):  # the steering oar on her starboard quarter
        s.wood.tube([(6.2, 6.4, 30.2), (6.5, 2.4, 31.2), (6.9, -2.6, 32.4)], [.26, .3, .22], 5, up=(1, 0, 0)); s.wood.box((6.8, -2.2, 32.6), (.3, 4.6, 2.2)); s.wood.tube([(6.2, 4.4, 30.4), (3.6, 4.4, 29.2), (3.0, 4.5, 26.6)], [.2, .17, .11], 5, up=(0, 1, 0))
    s.places["tiller"] = (3.6, 4.4, 30.4)
    for p in ((-1.4, 2.7, -10), (1.2, 2.7, 10)): s.barrel(p)
    s.coil((1.8, 1.7, -27), 1.0); s.mended([(-.30, .52, 5, 1), (.36, .5, 4.4, -1), (.12, .56, 4.6, 1)])
    s.lantern(0, 13.6, 38.2, .8, (0, 17.4, 41.0)); s.places["lamp"] = (0, 15, 38.2)
    s.wood.tube([(0, 1.6, -30), (0, 7.4, -30.2)], [.4, .3], 6, up=(0, 0, 1)); s.bow((0, 7.6, -30.4), 0, .62, s.m("RibBow", "wood_deck", 40))
    s.beams = [(ends[-1][k], ends[-1][k + 4], .9) for k in (4, 8, 12)] + [(ends[1][k], ends[1][k + 4], .8) for k in (4, 8, 12)] + [((0, 19.4, -41), (0, 18.8, -47.4), 1.4)]
    return s

# ==================================================================== Class III: ships. Decks above decks, a crew with ranks.
def whiteoak():
    """Onsrun: the ship for the volcanic coast. White oak under limewash, double frames outside her planks, ends that curl like ferns, a longboat for beaches she can't reach."""
    s = Ship("whiteoak", L=50, B=15.5, D=7.6, R=13.5, sf=8.5, sa=5.5, ea=2.4, eb=.75, double=True, ra=2.6, rb=.66, stem=((0, 0), (1, 9)), stern=((0, 0), (1, 8)), kup=(9, 7), fine=(1.1, 1.0), ub=.6)
    basalt = (.36, .39, .43)
    s.hull(11, .34, ((.52, .6), (.985, .7)), 27, paint="paintpale", tone=(.60, .58, .53), trim=basalt, band=(9, 10))
    trim, oak, fr = s.m("HullTrim", "paintpale", 25), s.m("Carving", "wood_deck", 35, (1.0, .86, .64)), s.m("Frames", "wood_deck", 25, (.66, .57, .45))
    s.deck(-24, 26, 9, 10, .9); s.deck(-46, -24, 15.4, 6, .9); s.deck(26, 46, 17, 6, 1.0)
    s.bulkhead(-24, 9, 15.4, 1); s.bulkhead(26, 9, 17, -1)
    for z in np.arange(-37, 42, 5.2):  # frames in pairs outside the planks, pegged through; the heads stand over her rail as bitts
        for d in (-.75, .75):
            q = (z + d) / 50
            for sd in (1, -1):
                fr.tube([s.at(q, u, sd, .42)[0] for u in np.linspace(.34, .985, 7)] + [V(sd * (s.hp(q, 1)[0] + .1), s.rail(q) + (2.0 if d < 0 else 1.2), s.hp(q, 1)[2])], .52, 4, 1, up=(sd, 0, 0), twist=PI / 4)
        for sd in (1, -1):
            for u in (.46, .64, .82): p, R = s.at(z / 50, u, sd, .85); fr.box(p, (.5, .8, 2.7), R)
    for u, r in ((.40, .42), (.72, .5)):  # iron-bound wales over the frames: what a berg or a reef meets first
        for sd in (1, -1):
            fr.tube([s.at(a, u, sd, .95 - .75 * max(0, abs(a) - .74) / .2)[0] for a in np.linspace(-.93, .94, 24)], r * 1.35, 4, .7, up=(0, 1, 0), twist=PI / 4)
            for a in np.linspace(-.84, .86, 15): p, R = s.at(a, u, sd, 1.15 - .75 * max(0, abs(a) - .74) / .2); s.iron.box(p, (1.5 * r, 2.7 * r, .5), R)
    s.scales(.915, 40, .82, oak, -.86, .86, .2)
    for sg, k in ((-1, 1.0), (1, .55)):  # the ferns; the one aft stays low, the captain looks over it
        leaf = s.m("Fern", "paintpale", 35, (.70, .67, .60))
        P = bez([(0, -5.2, 41), (0, 1.5, 50), (0, 11, 57.4), (0, 17.5, 61.6), (0, 21.4, 65.6), (0, 20.6, 69.4), (0, 17.2, 69.6), (0, 15.9, 67.0), (0, 17.6, 65.6)], 34) if sg > 0 else bez([(0, -5.2, sg * 41), (0, 1.5, sg * 50), (0, 20, sg * 60.5), (0, 35 * k + 3, sg * 65), (0, 46 * k + 2, sg * 62), (0, 48 * k, sg * 56), (0, 43 * k, sg * 53.6), (0, 40.4 * k, sg * 56.4), (0, 42.6 * k, sg * 58.4)], 34)
        W = np.interp(np.linspace(0, 1, 34), [0, .12, .45, .8, 1], [.9, 1.6, 2.0, 1.25, .6]) * (1 if sg < 0 else .62); fr.tube(P, list(W), 8, 1.2, up=(1, 0, 0))
        leaf.loft([ring(P[-1] + V(x, 0, 0), r * (1 if sg < 0 else .7), 9, "x") for x, r in ((-1.5, .3), (-1.2, 1.15), (1.2, 1.15), (1.5, .3))])
        L = [0.0]
        for p, q in zip(P[:-1], P[1:]): L.append(L[-1] + float(np.linalg.norm(q - p)))
        at, d = lambda x, P=P, L=L: np.array([np.interp(x, L, [p[c] for p in P]) for c in range(3)]), L[-1] * .33
        while d < L[-1] - 2.4:  # leaflets in pairs from a rib, smaller towards the curl
            w = float(np.interp(d, L, W)); c, t = at(d), at(d + .4) - at(d - .4); t /= np.linalg.norm(t); n = np.cross(V(1, 0, 0), t)
            for sd in (1, -1):
                for e in (1, -1):
                    u = t * .80 + n * .60 * e; v = np.cross(V(1, 0, 0), u); o = c + V(sd * w * .98, 0, 0) + n * e * w * .12
                    leaf.loft([[o + V(sd * h, 0, 0) + u * w * a * f + v * w * b * f for a, b in ((0, -.06), (.55, -.30), (1.0, -.20), (1.42, .02), (1.0, .22), (.55, .28), (0, .06))] for h, f in ((-.15, 1), (.16 * w, .9), (.26 * w, .35))])
            d += .74 * w
        X = np.linspace(L[-1] * .30, L[-1] - 1.5, 40)
        for sd in (1, -1): leaf.tube([at(x) + V(sd * float(np.interp(x, L, W)) * 1.08, 0, 0) for x in X], [.17 * float(np.interp(x, L, W)) for x in X], 4, up=(1, 0, 0))
        for i in (7, 9, 11, 13): t = P[i + 1] - P[i - 1]; s.iron.tube([P[i] - t * .16, P[i] + t * .16], W[i] * 1.12, 8, 1.2, up=(1, 0, 0), cap=False)
    # a breakwater on the foredeck: green water splits on it
    for sd in (1, -1):
        for y0, h in ((15.5, 1.1), (16.8, 1.1), (18.1, 1.0)): s.wood.tube([(sd * .1, y0 + .5, -37.5), (sd * 6.4, y0 + .5, -30.6)], h * .62, 4, .4, up=(0, 1, 0), twist=PI / 4)
        for q in (.2, .6, .95): s.wood.tube([(sd * 6.4 * q, 15.4, -37.5 + 6.9 * q), (sd * 6.4 * q, 19.4, -37.5 + 6.9 * q)], .34, 4, up=(0, 0, 1))
        s.stairs(sd * 8, 9, 17, 19, 7); s.stairs(sd * 7.4, 9, 15.4, -17.6, -6, 3.4)
        s.balusters([(sd * 5.6, 17, 26.4), (sd * 1.0, 17, 26.4)], 3.2, 1.5); s.balusters([(sd * 5.2, 15.4, -24.4), (sd * .8, 15.4, -24.4)], 3.0, 1.5)
    # the captain's hall: low, shingled, warm; hides drying on its wall
    s.house(0, 41, 12, 8, 17, 6.0, .6, ridge="z", lit=(1, 1, 1, 1), chimney=True)
    for sg in (-1, 1):
        for sd in (1, -1): s.wood.tube([(sd * 1.6, 25.8, 41 + sg * 4.9), (-sd * 1.7, 29.0, 41 + sg * 4.9)], .28, 4, up=(0, 0, 1)); oak.loft([ring((-sd * 1.8, 29.1, 41 + sg * 4.9), .5, 6, "z"), ring((-sd * 1.8, 29.1, 41 + sg * 5.3), .3, 6, "z")])
    fur, bark = s.m("Hides", "canvas", 50, (.60, .49, .38)), s.m("Logs", "paintpale", 40, (.60, .57, .52))
    a = None
    with s.falling():
        a = s.mast(-13, 9, 82, 2.0, .01, bands=8, breaks=8); s.square("SailForeCourse", a, 58, 20, 22, 31, 8, CREAM, opens=(.05, .6)); s.square("SailForeTop", a, 82, 14.5, 18.5, 21, 5.4, CREAM, opens=(.6, 1))
        s.shrouds(a, 60, -12, 5, 2.2, r=.15, steps=16); s.m("Masts", "wood_hull", 40).loft([ring(a(60) + V(0, dy, 0), r, 10) for dy, r in ((-.4, 2.4), (.2, 3.2), (3, 3.5), (3, 3.1), (.4, 2.6))])
        s.line(a(84), (0, 44, -62), .16); s.line(a(60), (0, 30, -63), .16)
    b = s.mast(18, 9, 68, 1.7, .03, bands=6)
    s.square("SailMainCourse", b, 53, 17, 19, 24, 7, CREAM, opens=(.2, .75)); s.square("SailMainTop", b, 71, 12, 16, 15, 4.4, CREAM, opens=(.75, 1))
    s.shrouds(b, 54, 19, 5, 2.2, r=.15, steps=16); s.wood.loft([ring(b(54) + V(0, dy, 0), r, 10) for dy, r in ((-.4, 2.4), (.2, 3.2), (3, 3.5), (3, 3.1), (.4, 2.6))])
    with s.falling(): s.line(b(70), (0, 60, -12), .14)
    s.line(b(72), (0, 21.2, 60.5), .15)
    # the longboat, keel up on her chocks amidships: she can't be beached, so the boat is
    n0 = V(0, 14.4, 3.4); g = [[n0 + V(math.sin(t) * 3.3 * max(.04, 1 - abs(q) ** 2.6), -4.0 * (1 - math.cos(t)) + 1.2 * abs(q) ** 3, q * 9.2) for t in np.linspace(-1.35, 1.35, 9)] for q in np.linspace(-1, 1, 15)]
    k0 = len(oak.f); oak.quadgrid(g, lambda i, j: (i * .5, j * .28)); oak.facing(k0, lambda p: (p[0] * .6, 1, 0)); s.wood.tube([n0 + V(0, .15 + 1.2 * abs(q) ** 3, q * 9.4) for q in np.linspace(-1, 1, 9)], .32, 4, 1, up=(1, 0, 0), twist=PI / 4)
    for z in (-2.2, 9): s.wood.box((0, 10.1, z), (8.4, 2.2, .9)); s.rope.tube([n0 + V(math.sin(t) * 3.4, -4.0 * (1 - math.cos(t)) + .12, z - 3.4) for t in np.linspace(-1.4, 1.4, 9)], .16, 4, up=(0, 0, 1), cap=False)
    for sd in (1, -1):  # her trade: logs of white oak along both sides, bales of fur
        for i, (x, y) in enumerate(((9.6, 9.9), (11.3, 9.9), (10.4, 11.4))): bark.tube([(sd * x, y, -12 + i), (sd * (x - .1), y, 7 + i * .5)], .86, 8, up=(1, 0, 0)); oak.loft([ring((sd * x, y, -12.02 + i), .8, 8, "z"), ring((sd * x, y, -12.1 + i), .7, 8, "z")])
        for z in (-8, 3): s.rope.tube([(sd * 8.6, 9.2, z), (sd * 9.4, 11.8, z), (sd * 10.5, 12.5, z), (sd * 12.1, 11.2, z), (sd * 12.4, 9.2, z)], .14, 4, up=(0, 0, 1), cap=False)
        s.anchor(-.70, 1.5, sd, .86); [s.bow((sd * 13.0, 12.4, z), -sd * PI / 2, .85) for z in (-17.5, -7, 3.5, 14)]; s.bow((sd * 13.0, 13.6, 21), -sd * PI / 2, .5)
        for a_ in (-.42, -.05, .32): s.fender(a_, 1.05, 3.6, sd, .97)
        fur.quadgrid([[V(sd * (6.25 + .12 * math.sin(i * 2 + j)), 22.6 - i * 1.15 + .2 * math.sin(j * 2.1), 39.4 + j * .85) for j in range(5)] for i in range(4)], lambda i, j: (j * .2, i * .2))
    for i, p in enumerate(((-7, 9, 21), (-4.6, 9, 22), (5.2, 9, 22.4), (-6, 11.2, 21.6), (6.4, 9, -21.6), (-6, 9, -21.6))): fur.box(V(*p) + V(0, 1.05, 0), (2.4, 2.1, 1.9), roty(i * .4)); s.rope.box(V(*p) + V(0, 1.05, 0), (2.5, 2.2, .2), roty(i * .4))
    s.hatch(-17.5, 9, 6, 4); s.coil((-3.6, 15.5, -28), 1.2); s.coil((9, 17.1, 30), 1.1)
    s.mended([(-.44, .58, 6.4, 1), (.26, .60, 7, 1), (.12, .30, 6, -1), (-.2, .57, 5.6, -1), (.55, .58, 5, -1)], (.62, .54, .44))
    s.wheel(29, 17, 1.0); s.wood.tube([(0, 15.4, -40.6), (0, 19.4, -41)], [.6, .45], 6, up=(0, 0, 1)); s.bow((0, 19.7, -41.2), 0, 1.1, s.m("RibBow", "wood_deck", 40))
    s.rudder(5.6, 1.1); s.lantern(-6.4, 23, 52, 1.4, (-5.6, 20, 47.6)); s.places["lamp"] = (-6.4, 25.4, 52)
    s.solids = [((0, 20.6, 41), (12, 7, 8)), ((0, 11.8, 3.4), (6, 5, 17))]; s.beams = [(V(0, 14, -56), V(0, 36, -64.4), 1.9), (V(0, 36, -64.4), V(0, 47, -59), 1.4), (V(0, 47, -59), V(0, 42, -54.6), 1.0), (V(0, 9, 55.6), V(0, 20.4, 64), 1.3), (V(0, 20.4, 64), V(0, 18.6, 69.6), 1.0)]
    return s


def ironside():
    """AshenFell: hardwood under volcano-tempered iron. A roof of plates keeps the falling ash off her fighting deck, a forged ram goes before her, a smithy smokes aft, her sails fold like fans."""
    s = Ship("ironside", L=56, B=17, D=8.4, R=12, sf=1.5, sa=1.5, ea=2.8, eb=.66, double=False, rb=.34, stem=((0, 14), (.4, 7), (1, -5)), stern=((0, 0), (1, 5)), kup=(3, 5), ub=.45, flare=-.34, fine=(.9, 1.6))
    ash, soot = (.66, .64, .62), (1.10, .92, .82)
    s.hull(11, .26, ((.44, .8), (.985, .6)), 27, paint="painttar", tone=soot, trim=ash)
    ir, mid, pale, wood = s.m("Plates", "plate", 18, (.36, .38, .43)), s.m("PlatesWorn", "plate", 18, (.50, .51, .55)), s.m("PlatesAsh", "plate", 18, (.90, .87, .82)), s.m("Frames", "wood_deck", 25, (.50, .42, .36))
    edge, rust = s.m("PlatesEdge", "plate", 18, (.94, .96, 1.0)), s.m("Rust", "plate", 18, (.50, .29, .18))
    def slate(m, P, n, rivets=True):
        """One plate: four corners (two above, two below), its lower edge standing off."""
        a, b, c, d = P; o = n * .30; k = len(m.f); u0, v0 = rng.random(2)
        m.quadgrid([[a, b], [d + o, c + o]], lambda i, j: (u0 + j * .5, v0 + i * .3)); m.facing(k, lambda p: n); k = len(m.f)
        m.quadgrid([[d + o, c + o], [d - n * .1, c - n * .1]], lambda i, j: (j * .8, i * .1)); m.facing(k, lambda p: (n[0] * .2, -1, 0))
        up = a - d; up = up / np.linalg.norm(up); k = len(edge.f); w = .10 + .22 * rng.random(); e0, e1 = d + (c - d) * .5 * rng.random(), c - (c - d) * .45 * rng.random()  # the lower edge rubbed bright, here more, there less
        edge.quadgrid([[e0 + o * 1.12 + up * w * .3, (e0 + e1) / 2 + o * 1.12 + up * w, e1 + o * 1.12 + up * w * .2], [e0 + o * 1.12, (e0 + e1) / 2 + o * 1.12, e1 + o * 1.12]], lambda i, j: (j * .8, i * .1)); edge.facing(k, lambda p: n)
        if rivets:
            for q in (.2, .8):
                e = d + (c - d) * q + (a - d) * .16 + o; s.iron.box(e, (.42, .42, .42), roty(.4))
                if rng.random() < .55:  # rust runs down from the bolt, over the plate below
                    t = (c - d) / np.linalg.norm(c - d); g = .16 + .12 * rng.random(); f = .7 + 1.5 * rng.random(); e = d + (c - d) * q + (a - d) * .16 + o * 1.2; k = len(rust.f)
                    rust.quadgrid([[e - t * g, e + t * g], [e - t * g * .3 - up * f * .55 + n * .03, e + t * g * .3 - up * f * .55 + n * .03]], lambda i, j: (j * .1, i * .4)); rust.facing(k, lambda p: n)
    for sd in (1, -1):  # laid like slates along her side
        for row in range(4):
            u0 = .46 + row * .125
            for j in range(18):
                q0 = -.955 + (j + (row % 2) * .5) * .105
                if q0 > .90: continue
                q1 = min(.985, q0 + .103); c = [s.at(q, u, sd, .30)[0] for q, u in ((q0, u0 + .135), (q1, u0 + .135), (q1, u0), (q0, u0))]; slate(mid if rng.random() < .22 + .5 * (row == 3) else ir, c, s.at((q0 + q1) / 2, u0 + .06, sd)[1] @ V(1, 0, 0))
    s.deck(-50, 30, 7.6, 12, .7); s.castle(.54, 9.2, n=7, rows=4, thick=.7); s.deck(30, 60, 20, 6, 1.4, wall=False); s.bulkhead(30, 7.6, 20, -1, inset=.8)
    # the ash roof: plates over arched ribs, standing on posts behind the rail; the crew fights through the gap under its eaves
    z0, z1, ey, eh = -47, 30.5, 14.6, 5.4
    half = lambda z: max(.9, s.inside(z, 11.6) + 1.5); high = lambda z: eh * (1 - .55 * max(0, (-z - 20) / 27) ** 2)
    R = lambda z, t: V(half(z) * math.cos(t * PI / 2) ** .9, ey + high(z) * math.sin(t * PI / 2), z)
    for sd in (1, -1):
        F = V(sd, 1, 1)
        for row in range(6):
            t0, t1 = row / 6 * .98, min(1, (row + 1) / 6 * .98 + .02); Z = np.linspace(z0, z1, 16) + (2.4 if row % 2 else 0); Z = np.clip(Z, z0, z1)
            for a, b in zip(Z[:-1], Z[1:]):
                if b - a < .5: continue
                P = [R(a + .06, t1) * F, R(b - .06, t1) * F, R(b - .06, t0) * F, R(a + .06, t0) * F]; n = np.cross(P[1] - P[0], P[3] - P[0]); n = n / np.linalg.norm(n); n = n if n[1] > 0 else -n
                g = rng.random() * .55 + row * .13; slate(pale if g > .34 else mid, P, n, row % 2 == 0)
        k = len(wood.f); wood.quadgrid([[R(z, t) * F - V(0, .25, 0) for z in np.linspace(z0, z1, 12)] for t in np.linspace(0, 1, 5)], lambda i, j: (i * .8, j * .8)); wood.facing(k, lambda p: (0, -1, 0))
        for z in np.linspace(z0 + 3, z1 - 1.5, 10):
            x = s.inside(z, 11.2) - .5; wood.tube([(sd * x, 7.6, z), (sd * x, ey + .7, z)], .48, 4, up=(0, 0, 1), twist=PI / 4); wood.tube([R(z, t) * F - V(0, .55, 0) for t in np.linspace(.04, 1, 6)], .38, 4, up=(0, 0, 1), twist=PI / 4)
            s.iron.box((sd * x, 12.4, z), (1.3, .5, 1.3))
        s.iron.tube([R(z, 0) * F + V(sd * .25, -.1, 0) for z in np.linspace(z0, z1, 14)], .42, 5, up=(0, 1, 0))
        for z in np.linspace(-32, 22, 5): s.lamp.box((sd * (s.inside(z + 3, 11) - 1.4), 12.9, z + 3), (.8, 1.2, .8)); s.iron.box((sd * (s.inside(z + 3, 11) - 1.4), 13.7, z + 3), (1.1, .3, 1.1))
        for z in np.linspace(-35, 23, 6): s.bow((sd * (s.inside(z, 11) - .3), 12.9, z), -sd * PI / 2, .72)
    ridge = lambda z: ey + high(z)
    s.iron.tube([(0, ridge(z) + .35, z) for z in np.linspace(z0, z1, 12)], .8, 6, .7, up=(0, 1, 0))
    for z in np.linspace(z0 + 3, z1 - 4, 12):
        if min(abs(z + 24), abs(z - 8)) > 2.8: ir.tube([(0, ridge(z), z), (0, ridge(z) + 3.0, z + .5), (0, ridge(z) + 4.4, z + 1.5)], [.75, .45, .04], 4, up=(1, 0, 0))
    # the ram: one forged beak in three collars, a blade above and below
    six = lambda z, y, w, h: [V(x * w, y + q * h, -z) for x, q in ((-1, -.1), (-.62, .8), (0, 1.05), (.62, .8), (1, -.1), (.5, -.8), (-.5, -.8))]
    ir.loft([six(*q) for q in ((44, 1.6, 8.6, 7.6), (53, .8, 5.4, 6.2), (62, .1, 3.5, 4.4), (71, -.4, 2.0, 2.7), (80, -.5, .9, 1.3), (85, -.5, .12, .2))])
    for z, y, w, h in ((50.5, 1.0, 6.5, 6.9), (59, .3, 4.4, 5.2), (67.5, -.2, 2.8, 3.5)):
        ir.loft([six(z - 1.0, y, w * 1.06, h * 1.05), six(z - .7, y, w * 1.16, h * 1.14), six(z + .7, y, w * 1.12, h * 1.10), six(z + 1.0, y, w * .98, h * .98)])
        for p in six(z, y, w * 1.16, h * 1.14): s.iron.box(p, (.8, .8, .8), rotz(.7))
    ir.loft([[V(sd * w, y, -z) for sd, z, y, w in ((-1, 49, 7.6, .8), (1, 49, 7.6, .8), (1, 76, 1.0, .12), (-1, 76, 1.0, .12))], [V(0, y, -z) for z, y in ((48, 11.6), (48, 11.6), (80, .6), (80, .6))]])
    # aft: the captain's deck, hall and smithy
    s.balusters([(-6.4, 20, 30.8), (6.4, 20, 30.8)], 3.0, 1.5); s.house(-1.6, 47, 11, 9, 20, 6, .5, "iron", lit=(1, 1, 1, 1), eave=1.2)
    s.windows(15.8, 5, 2.6, 3.4)
    for sd in (1, -1): s.stairs(sd * 8.6, 7.6, 20, 21.4, 8.4, 3)
    c = V(7.4, 20, 47); s.iron.loft([ring(c + V(0, y, 0), r, 8) for y, r in ((0, 2.1), (3.4, 2.0), (4.4, 1.2), (12, .95), (12.2, 1.4), (13, 1.4), (13, .9), (11, .8))]); s.glow.box(c + V(0, 1.7, -2.0), (1.7, 1.5, .3)); s.iron.box(c + V(-1.0, .9, -4.2), (1.0, 1.8, 1.0)); s.iron.loft([[c + V(-1.0 + x * .55, 1.8 + y * .7, -4.2 + z) for x, y in ((-1, 0), (1, 0), (1, 1), (-1, 1))] for z in (-1.3, .8)])
    EMBER = (.62, .45, .34)
    for n, (z, h, k) in enumerate(((-24, 84, 1.0), (8, 98, 1.14), (38, 66, .62))):
        foot = 7.6 if n < 2 else 20
        def rig():
            a = s.mast(z, foot, h - foot, 1.9 * k, -.02 if n < 2 else .05, bands=6, breaks=16 if n == 1 else None)
            y0 = 25 if n < 2 else 31
            s.sheet("SailFan" + str(n), [V(0, h - 18 * k, z - 8 * k), V(0, h - 1, z + 15 * k), V(0, y0 + 2, z + 21 * k), V(0, y0, z - 9 * k)], (4.4 * k, 0, 0), EMBER, 9, 7, 8, .32 * k, bow=(0, 5 * k, 0, 1.2 * k), opens=((.05, .5), (.25, .85), (.7, 1))[n])
            e = V(0, 23.4 if n == 0 else 24, min(z + 26, 57))
            s.line(a(h), e, .13)
            for y in np.linspace(y0 + 4, h - 14, 5): s.line((0, y, z + 19 * k), e, .07)
            if n < 2:
                for sd in (1, -1):
                    for q in (-3, 1.5, 6): s.line(a(h * .82), V(sd * (half(z + q) - .2), ey + .4, z + q), .13)
        if n == 1:
            with s.falling(): rig()
        else: rig()
        if n < 2: ir.loft([ring((0, ridge(z) + y, z), r, 9) for y, r in ((-.6, 3.6), (.5, 3.4), (1.3, 2.7), (1.6, 2.1))])
    for sd in (1, -1):
        s.anchor(-.60, 1.5, sd, .92)
        for a_ in (-.2, .2, .52): s.fender(a_, 1.0, 3.2, sd, .97)
    s.plates([(-.3, .36, 5, 2.6, 1), (.32, .34, 4.4, 2.4, 1), (.05, .36, 5, 2.6, -1)], 1.2)
    for i, p in enumerate(((-5.5, 7.6, -30), (5.6, 7.6, -14), (-6, 7.6, 14), (5.8, 7.6, 24))): s.crate(p, 2.4, i * .6); s.barrel((p[0] * .6, 8.8, p[2] + 2.6), 1.0, 2.4)
    s.planks.box((0, 9.0, -47.6), (5.4, 2.8, 5.4)); s.bow((0, 14.4, -51), 0, .6)  # a step at the stem: from here one sees over her bulwark
    s.hatch(-8, 7.6, 7, 7); s.wheel(35, 20, 1.0); s.rudder(6, 1.3); s.lantern(-7.4, 25, 60.5, 1.5, (-6.6, 21, 57)); s.places["lamp"] = (-7.4, 27.6, 60.5)
    s.solids = [((0, 16.2, -8), (22, 4.4, 74)), ((-1.6, 23.4, 47), (11, 7, 9)), ((7.4, 25, 47), (3, 11, 3))]; s.beams = [(V(0, 1, -46), V(0, -.4, -82), 3.4)]
    return s


BONE = lambda s: s.m("Bone", "bone", 50)

def rib(s, z, sd, tall, r=1.0, lean=2.0, curl=1.0, u0=.12, out=1.0):
    """One rib of the beast: out of the keel, round the hull, free above the rail and bent inwards."""
    q = z / s.L
    P = [(sd * (s.hp(q, u)[0] + r * .5), *s.hp(q, u)[1:]) for u in np.linspace(u0, 1, 6)]
    x, y, zz = s.hp(q, 1)
    P += [(sd * (x + dx * r * 1.4), y + tall * k, zz + lean * k * k) for dx, k in ((1.3 * out, .25), (1.4 * out, .5), (.2 * out, .76), (-2.6 * curl, 1.0))]
    C = bez(P, 19)
    BONE(s).tube(C, [r * v for v in np.interp(np.linspace(0, 1, 19), [0, .3, .6, .85, 1], [.55, .95, 1.15, .75, .12])], 7, 1.25, up=(sd, 0, 0), s=.07)
    for u in (.60, .985): p = s.hp(q, u); s.iron.box((sd * (p[0] + r * .9), p[1], p[2]), (r, r * .7, r * 3))
    return C


def beak(s, z, y, k=1.0, open_=1.0, horns=True):
    """The long-jawed skull at the prow. z, y: where it sits; k: its size against the dwarf whale's."""
    b = BONE(s)
    T = lambda p: V(p[0] * k, y + (p[1] - 13.6) * k, z + (p[2] + 40.5) * k)
    oval = lambda zz, yy, w, h, top: [T((w * math.copysign(abs(math.cos(a)) ** .83, math.cos(a)), yy + h * math.copysign(abs(math.sin(a)) ** .83, math.sin(a)) * (top if math.sin(a) > 0 else 1), zz)) for a in np.linspace(0, 2 * PI, 15)[:-1]]
    b.loft([oval(*q) for q in ((-38, 13.6, 4.2, 3.2, 1.2), (-41, 14.0, 5.4, 3.9, 1.35), (-44.0, 14.6, 6.0, 4.3, 1.5), (-48.0, 14.7, 5.5, 4.0, 1.4), (-51.5, 14.0, 4.0, 2.9, 1.1), (-55.0, 13.0, 2.7, 1.9, .8), (-59.5, 12.2, 1.95, 1.35, .75), (-64.0, 12.0, 1.45, 1.05, .8), (-69, 12.6, 1.0, .8, .9), (-73, 13.6, .3, .3, 1))])
    for sd in (1, -1):
        b.tube(bez([T(p) for p in ((sd * 3.2, 19.8, -41), (sd * 5.8, 19, -45.6), (sd * 5.7, 17.0, -49.4), (sd * 3.0, 15.6, -53.4), (sd * 1.4, 14.2, -58))], 10), [k * q for q in (.6, 1.3, 1.2, .75, .4, .35, .3, .22, .2, .1)], 7)
        # the socket: empty and black behind a thick, uneven brow of bone, small for so long a head
        eye = lambda a, r, dx: T((sd * (5.45 + dx), 14.9 + r * .84 * math.sin(a), -47.2 + r * 1.16 * math.cos(a)))
        s.m("Socket", "painttar", 40, (.10, .08, .08)).poly([eye(a, 1.32, .50) for a in (np.linspace(0, 2 * PI, 13)[:-1] * -sd)], [(.5 + .4 * math.cos(a), .5 + .4 * math.sin(a)) for a in np.linspace(0, 2 * PI, 13)[:-1]])
        s.meshes["Socket"].facing(len(s.meshes["Socket"].f) - 1, lambda p, sd=sd: (sd, 0, 0))
        E = [eye(a, 1.62, .62 + .38 * max(0, math.sin(a))) for a in np.linspace(0, 2 * PI, 15)]; b.tube(E, [k * (.42 + .34 * max(0, math.sin(a))) for a in np.linspace(0, 2 * PI, 15)], 6, up=(sd, 0, 0), cap=False)
        J = bez([T(p) for p in ((sd * 7.2, 12.6, -38), (sd * 6.8, 8.2 - open_, -43.5), (sd * 4.8, 6.2 - 2 * open_, -51), (sd * 2.7, 6.4 - 2.4 * open_, -59.5), (sd * .7, 8.4 - 2.2 * open_, -67.5))], 15)
        b.tube(J, [k * q for q in np.interp(np.linspace(0, 1, 15), [0, .15, .5, 1], [1.5, 1.4, .95, .35])], 7, .8)
        for i in range(4, 15): b.tube([J[i], J[i] + V(sd * .1, 1.0, -.15) * k, J[i] + V(0, 1.9 - .06 * abs(i - 9) ** 1.4, -.5) * k], [.34 * k, .24 * k, .03], 5)
        for zz in np.linspace(-53, -71, 13):
            w, yy = np.interp(-zz, [51.5, 55, 59.5, 64, 69, 73], [3.9, 2.7, 1.95, 1.45, 1, .3]), np.interp(-zz, [51.5, 55, 59.5, 64, 69, 73], [12.0, 11.7, 11.2, 11.2, 12, 13.2])
            b.tube([T((sd * w * .8, yy + .3, zz)), T((sd * w * .84, yy - .7, zz - .1)), T((sd * w * .7, yy - 1.4, zz - .45))], [.3 * k, .2 * k, .03], 5)
        if horns: b.tube(bez([T(p) for p in ((sd * 3.4, 19, -42), (sd * 6.4, 23, -39), (sd * 7.8, 28, -33), (sd * 6.8, 33, -28))], 11), [k * q for q in np.linspace(1.3, .08, 11)], 7)


def jaeger():
    """Siren's End: the working hunter, three masts, carried in a dwarf whale's ribs. Harpoon at the bow, a gate in her side where the catch comes in, try-pots amidships."""
    s = Ship("jaeger", L=60, B=16.4, D=8.6, R=15.6, sf=9, sa=4, ea=2.4, eb=.8, rb=.26, stem=((0, 0), (1, 11)), stern=((0, 0), (1, 8)), kup=(12, 5), fine=(1.2, 1.7))
    s.hull(12, .36, ((.60, .75), (.985, .8)), 27, paint="painttar", tone=(1.45, 1.02, 1.10), trim=(.44, .22, .26), band=(8,))
    b, oak = BONE(s), s.m("Carving", "wood_deck", 35, (.80, .62, .48))
    s.deck(-36, 30, 10.4, 12, .9); s.deck(-62, -36, 16, 7, .9); s.deck(30, 64, 20, 6, 1.4, wall=False)
    s.castle(.5, 9, n=7, rows=4, thick=.7); s.bulkhead(-36, 10.4, 16, 1); s.bulkhead(30, 10.4, 20, -1, inset=1.2)
    s.house(0, 56, 17, 13, 20, 7.5, .55, ridge="x", lit=(1, 1, 0, 1), eave=1.0)
    for sd in (1, -1):
        s.stairs(sd * 9, 10.4, 20, 21, 9); s.stairs(sd * 8, 10.4, 16, -30, -6)
        for n, z in enumerate(np.linspace(-40, 40, 11)):
            C = rib(s, z, sd, 13.5 * (1 - .3 * abs(z / 60) ** 2) * (1 if z < 24 else .62), 1.35, 3.0, 1.0 if z < 24 else .4, out=.35)
            for i in (9, 11):  # bound to the rail with whale-sinew, a cord of teeth on every second rib
                for d in (-.5, 0, .5): t = C[i + 1] - C[i]; t /= np.linalg.norm(t); s.rope.tube([C[i] + t * d + V(math.cos(a) * 1.72, 0, math.sin(a) * 1.72) for a in np.linspace(0, 2 * PI, 9)], .22, 4, up=(0, 1, 0), cap=False)
    # vertebrae laid along her rail between the ribs, the smallest at the ends
    for sd in (1, -1):
        for z in np.linspace(-46, 25, 27):
            if min(abs(z - q) for q in np.linspace(-40, 40, 11)) < 1.7 or (sd > 0 and -8 < z < 6): continue
            p, R = s.at(z / 60, .985, sd, -.1); k = 1.0 - .35 * abs(z / 50) ** 2; p = p + V(0, 1.1, 0)
            b.loft([[p + R @ V(k * 1.0 * math.cos(a), k * 1.0 * math.sin(a), h) for a in np.linspace(0, 2 * PI, 8)[:-1]] for h in (-.8 * k, .8 * k)]); b.tube([p + V(0, .6 * k, 0), p + V(0, 2.1 * k, .5 * k)], [.42 * k, .12 * k], 4, .6, up=(1, 0, 0))
        s.scales(.735, 44, .8, oak, -.88, .92, .34)
    s.balusters([(-7, 20, 30.6), (7, 20, 30.6)], 3.2, 1.4, b, .22)
    beak(s, -58, 21.4, 1.36, .5, horns=False)
    # the gate: a bone-shod ramp in her starboard side, a hoist over it; the catch comes in here
    for z in (-6.6, 4.6): s.wood.box((14.9, 16.4, z), (1.5, 6.5, 1.1)); s.iron.box((15.2, 14, z), (1.7, .8, 1.3))
    p = V(15.4, 15.2, -1); oak.box(p + V(1.5, -5.0, 0), (.6, 9.4, 9.6), rotz(.20))
    for z in (-4.4, -1, 2.4): s.iron.box(p + V(1.85, -5.0, z + 1), (.35, 9.6, .7), rotz(.20))
    for z in (-6.2, 4.2): s.line((15.2, 18.6, z), (18.2, 6.4, z * .8), .16)
    s.spar((4, 12, 1.5), (19, 33, -1), .62, s.wood); s.line((19, 33, -1), (18.6, 14, -1), .16); s.iron.tube([(18.6, 14, -1), (18.6, 12.4, -1), (19.6, 11.6, -1), (20.3, 12.8, -1)], [.3, .34, .3, .05], 5, up=(0, 0, 1)); s.line((19, 33, -1), (6.2, 34, 6), .13)
    # try-pots in a brick hearth: here the oil is boiled that lights the whole city
    s.m("Hearth", "paintpale", 25, (.50, .40, .36)).box((-4.4, 12.4, -4), (7.4, 4.0, 5.2)); s.glow.box((-4.4, 11.7, -6.65), (4.2, 1.3, .2))
    for x in (-6.1, -2.7): s.iron.loft([ring((x, 14 + y, -4), r, 11) for y, r in ((-.4, 1.0), (.6, 1.6), (1.6, 1.72), (1.6, 1.5), (.9, 1.35))]); s.m("Oil", "painttar", 40, (.7, .35, .3)).loft([ring((x, 15.1, -4), 1.36, 11), ring((x, 15.14, -4), 1.3, 11)])
    s.iron.tube([(-8.6, 10.4, -4), (-8.6, 18.6, -4)], .7, 7, up=(1, 0, 0))
    for i, p in enumerate(((-9.4, 11.6, 3), (-9.4, 11.6, 5.4), (-9.2, 13.9, 4.2), (-9.4, 11.6, 7.8), (-9.2, 13.9, 6.6), (9.8, 11.6, 13), (9.6, 11.6, 15.4), (-8.6, 17.2, -41), (-6.4, 17.2, -42))): s.barrel(p, 1.1, 2.6)
    for sd in (1, -1):  # harpoons racked under the forward stairs, spare ones lashed to the shrouds
        for i in range(4): h = V(sd * (4.6 + i * .8), 10.6, -34.4); s.wood.tube([h, h + V(0, 9.4, -.6)], .13, 4, up=(0, 0, 1)); b.loft([[h + V(x * w, y, -.6) for x in (-1, 1)] + [h + V(0, y, -.6 + w * .5)] for y, w in ((9.2, .14), (10.0, .5), (11.6, .03))])
        s.anchor(-.63, 1.7, sd, .88)
        for a_ in (-.32, .30, .56): s.fender(a_, 1.05, 3.8, sd, .97)
    y = b
    with s.falling():
        a = s.mast(6, 10.4, 108, 2.3, .045, bands=8, breaks=10)
        for i, (h, wt, wb, d, q) in enumerate(((62, 22, 24, 33, 9.4), (89, 16, 20.4, 25, 6.4), (108, 9.6, 14.6, 17, 3.6))): s.square("SailB%d" % i, a, h, wt, wb, d, q, WINE, yard=s.m("YardsMain", "bone", 50), r=.045 * wt, opens=((.05, .4), (.35, .75), (.75, 1))[i])
        s.shrouds(a, 66, 8, 6, 2.2, r=.17, steps=20); s.line(a(112), (0, 91, -33), .18); s.line(a(66), (0, 18, -30), .18)
        s.m("Masts", "wood_hull", 40).loft([ring(a(68) + V(0, dy, 0), r, 10) for dy, r in ((-.6, 2.4), (.2, 3.4), (3, 3.8), (3, 3.4), (.4, 2.8))])
    M = [s.mast(-31, 10.4, 86, 1.9, .03), s.mast(44, 20, 68, 1.6, .07)]
    for n, (at, rows) in enumerate(((M[0], ((57, 19, 21, 30, 8), (80, 13.5, 17.6, 21, 5.4), (92, 8.4, 12, 11, 3))), (M[1], ((58, 13, 15, 18, 5), (77, 9, 12.2, 17, 3.6))))):
        for i, (h, wt, wb, d, q) in enumerate(rows): s.square("Sail%s%d" % ("AC"[n], i), at, h, wt, wb, d, q, WINE, yard=y, r=.045 * wt, opens=((.15, .5), (.45, .8), (.8, 1))[i])
    s.shrouds(M[0], 60, -30, 5, 2.2, r=.17, steps=18); s.shrouds(M[1], 62, 46, 4, 2.0, y=26, r=.15, steps=14)
    for q, e in ((M[0](94), (0, 22, -98)), (M[0](62), (0, 28, -70))): s.line(q, e, .18)
    with s.falling(): s.line(M[1](84), (0, 66, 9), .18)
    s.sheet("SailJib", [M[0](88) + V(0, 0, -2), M[0](87), (0, 34, -40), (0, 27, -88)], (4, 0, 0), WINE, opens=(.5, .9)); s.sheet("SailJib2", [M[0](62) + V(0, 0, -2), M[0](61), (0, 28, -37), (0, 31, -64)], (3, 0, 0), WINE, opens=(0, .4))
    for sd in (1, -1):
        # the whale's tail, carved in bone: two flat flukes low under the stern rail, swept back, with a notch between them
        S = ((0, 71.5, 77.6, 1.5, 23.2), (2.6, 71.8, 79.4, 1.35, 23.3), (5.4, 73.4, 81.0, 1.05, 23.7), (8.4, 76.2, 82.2, .75, 24.3), (11.0, 79.2, 83.4, .48, 25.0), (13.2, 82.4, 84.4, .22, 25.7), (14.2, 84.4, 85.0, .06, 26.1))
        y.loft([[V(sd * x, yy + h * th, z0_ + (z1_ - z0_) * q) for q, h in ((0, 0), (.12, .7), (.38, 1), (.7, .6), (1, 0), (.7, -.5), (.38, -.8), (.12, -.6))] for x, z0_, z1_, th, yy in S])
        for z in np.linspace(-26, 24, 7):
            if sd < 0 or not -9 < z < 7: s.bow((sd * 14.4, 13.4, z), -sd * PI / 2, .8, y)
        s.lantern(sd * 10.6, 30.4, 66.5, 1.3, (sd * 9.4, 26, 61.5))
    s.windows(17, 5, 3.6, 5.0); s.windows(25, 4, 2.8, 3.6, tilt=.25); s.fan(11.2, 4.6, oak, 11, .7)
    s.hatch(-18, 10.4, 7, 7); s.hatch(20, 10.4, 7, 6); s.coil((5, 10.5, 12), 1.4); s.coil((-3, 16.1, -46), 1.6, 4)
    s.mended([(-.36, .50, 8, 1), (.22, .66, 7, 1), (.50, .50, 6.4, 1), (-.16, .52, 7, -1), (.40, .54, 7, -1)], (.52, .44, .42))
    for sd in (1, -1): s.bow((sd * 13.7, 23.4, 34), -sd * PI / 2, .5, y)
    s.wood.tube([(0, 10.4, 13), (0, 12.6, 13)], 1.3, 8, up=(0, 0, 1)); s.bow((0, 13.2, 13), 0, 1.0, y); s.iron.loft([ring((0, 14.2 + dy, 14.4), q, 9) for dy, q in ((-.3, .5), (.3, 1.0), (.9, 1.15), (.9, 1.0), (.4, .7))])  # the oil thrower
    s.wheel(35, 20, 1.15, y); s.rudder(6.4, 1.2); s.bow((0, 19.6, -50), 0, 1.4, y); s.lantern(0, 28.5, 80, 1.8, (0, 26, 73)); s.places["lamp"] = (0, 31.6, 80)
    s.lantern(0, 30, -106, 2.2, (0, 19.6, -92))
    s.solids = [((0, 23.7, 56), (17, 7.5, 13)), ((0, 22.4, -68), (13, 10, 20)), ((0, 21, -88), (6, 5, 24))]; s.beams = []
    return s


# ==================================================================== Class IV: great ships. Halls, towers, a market's worth of people.
def pane(s, p, T, w, h, lit=True, sill=True):
    """A window in a thick wall: a frame of timber, a pointed head, glass behind iron bars; or shuttered for the storm."""
    fr = s.m("Frames", "wood_deck", 25, (.50, .42, .36)); at = lambda x, y, z: p + T @ V(x, y, z)
    if lit:
        s.glow.poly([at(x * w / 2, y * h, -.12) for x, y in ((-1, -.5), (1, -.5), (1, .26), (0, .5), (-1, .26))], [(.2, 0), (.8, 0), (.8, .7), (.5, 1), (.2, .7)]); s.glow.facing(len(s.glow.f) - 1, lambda q: T @ V(0, 0, -1))
        s.iron.box(at(0, 0, -.22), (.14 * w, h * .96, .2), T); s.iron.box(at(0, -.04 * h, -.22), (w, .05 * h, .2), T)
    else:
        for x in (-.25, .25): fr.box(at(x * w, -.06 * h, -.2), (w * .46, h * .86, .3), T)
        for y in (-.3, .18): s.iron.box(at(0, y * h, -.42), (w * .98, .07 * h, .16), T)
    for x in (-1, 1): fr.tube([at(x * w * .6, -.52 * h, -.2), at(x * w * .6, .28 * h, -.2), at(0, .62 * h, -.3)], .13 * w, 4, up=tuple(T @ V(0, 0, 1)), twist=PI / 4)
    if sill: fr.box(at(0, -.56 * h, -.5), (w * 1.7, .09 * h, 1.1), T)


def boat(s, c, L=9.0, B=2.6, mesh=None, turn=0.0):
    """A ship's boat hanging the right way up, with thwarts and an oar or two."""
    m = mesh or s.m("Carving", "wood_deck", 35); R = roty(turn); c = V(*c)
    for o, f in ((0, 1), (-.16, -1)):
        g = [[c + R @ V(math.sin(t) * (B + o) * max(.03, 1 - abs(q) ** 2.4), 2.6 - (2.6 + o) * math.cos(t) * (1 - .25 * abs(q) ** 3) + 1.3 * abs(q) ** 3, q * (L + o)) for t in np.linspace(-1.5, 1.5, 8)] for q in np.linspace(-1, 1, 11)]
        n = len(m.f); m.quadgrid(g, lambda i, j: (i * .5, j * .28)); m.facing(n, lambda p, f=f: ((p - c)[0] * f, -f, (p - c)[2] * f * .2))
    for q in (-.5, 0, .5): m.box(c + R @ V(0, 1.9, q * L), (B * 1.75 * (1 - abs(q) ** 2.4), .2, .9), R)
    s.wood.tube([c + R @ V(0, -.1 + 1.3 * abs(q) ** 3 + .65 * abs(q) ** 3, q * (L + .15)) for q in np.linspace(-1, 1, 9)], .24, 4, 1, up=(1, 0, 0), twist=PI / 4)
    for x in (-.6, .7): s.planks.tube([c + R @ V(x, 2.3, -L * .8), c + R @ V(x, 2.4, L * .75)], .13, 4, up=(1, 0, 0))


def bulwark():
    """StormWall: a town wall that sails. Slate-blue planks under a limewashed battlement, green copper on every roof and on her bottom, bastions along her sides, a gate for a bow, one great keep over the stern. Rods of copper on everything that stands."""
    s = Ship("bulwark", L=88, B=27, D=14, R=31, sf=.6, sa=.6, ea=5.0, eb=.5, rb=.10, stem=((0, 0), (.3, -3), (1, -3.6)), stern=((0, 0), (1, 3)), kup=(6, 6), ub=.46, flare=.02, fine=(1, 1))
    s.weed = .55; lime, slate, cu = (.80, .82, .81), (.47, .55, .63), "copper"
    s.hull(17, .42, ((.36, 1.2), (.56, 1.2), (.985, 1.4)), 31, paint="paintpale", tone=slate, trim=lime, band=(14, 15, 16))
    D0, D1 = 20, 32
    s.deck(-66, 38, D0, 14, 1.4); s.deck(-88, -66, D1 - 2, 5, 1.6, wall=False); s.bulkhead(-66, D0, D1 - 2, 1, inset=1.6)
    s.deck(38, 92, D1, 8, 1.6, wall=False); s.bulkhead(38, D0, D1, -1, inset=1.6)
    w, ir, trim = s.wood, s.iron, s.m("HullTrim", "paintpale", 25)
    stone, fr, cap = s.m("Keep", "paintpale", 25, (.66, .70, .72)), s.m("Frames", "wood_deck", 25, (.50, .42, .36)), s.m("Copper", cu, 25, (.36, .45, .42))
    s.m("Roof", cu, 20, VERDIGRIS); rod = s.m("CopperRod", cu, 40, (.86, .62, .42))
    knob = lambda m, c, k=1.0: m.loft([ring(V(*c) + V(0, y * k, 0), r * k, 8) for y, r in ((0, .5), (.5, 1.5), (1.4, 1.7), (2.2, 1.0), (2.6, .2))])
    top = lambda q: s.rail(q)
    for sd in (1, -1):  # copper on her bottom, gone green; its upper edge nailed under a wale
        g = [[(sd * (s.hp(q, u)[0] + .5), *s.hp(q, u)[1:]) for q in np.linspace(-.998, .99, 27)] for u in np.linspace(.0, .345, 7)]
        n0 = len(cap.f); cap.quadgrid(g, lambda i, j: (j * .5, i * .5)); cap.facing(n0, lambda p, sd=sd: (sd, 0, 0))
    # the battlement: a jetty on carved corbels, merlons as broad as a man is long, each under its own copper
    s.dentils(.80, 74, (1.1, 1.7, 1.0), fr, -.93, .97, .5); s.moulding(.845, .5, trim, -.95, .985, .55); s.moulding(.47, .55, s.rope, -.95, .985, .4)
    for sd in (1, -1):
        for z in np.arange(-80, 88, 8.4):
            q = float(np.clip(z / s.L, -1, 1)); x = s.hp(q, 1)[0]
            trim.box((sd * (x - .9), top(q) + 2.7, z), (2.0, 5.4, 5.0)); s.m("Caps", cu, 20, VERDIGRIS).loft([[V(sd * (x - .9) + a * k, top(q) + y, z + b * k * 1.9) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y, k in ((5.3, 1.6), (5.9, 1.6), (7.0, .35))])
            if -60 < z < 36 and abs(((z + 62) % 34) - 17) < 14: ir.box((sd * (x + .22), top(q) + 2.9, z), (.3, 2.6, .5))  # a slit to look through
        # bastions: half round, from the waterline to over the wall, bound with iron; on each a bow that turns
        for i, z in enumerate((-62, -28, 6)):
            q = z / s.L; x = s.hp(q, .9)[0]; c = V(sd * (x - 1.2), 0, z)
            s.m("Bastion", "paintpale", 30, (.42, .49, .56)).loft([ring(c + V(0, y, 0), r, 14) for y, r in ((3, .8), (9, 5.2), (24.6, 5.4))]); fr.loft([ring(c + V(0, y, 0), r, 14) for y, r in ((24.4, 5.9), (25.6, 5.9))])
            trim.loft([ring(c + V(0, y, 0), r, 14) for y, r in ((25.4, 5.4), (31, 5.4), (33, 6.6), (36.6, 6.6))]); w.loft([ring(c + V(0, y, 0), r, 14) for y, r in ((36.4, 7.1), (37.4, 7.1), (37.4, 5.6), (37.0, .2))])
            for k in range(12):
                a_ = k * PI / 6
                if k % 2: trim.box(c + V(5.9 * math.cos(a_), 38.9, 5.9 * math.sin(a_)), (1.9, 3.2, 1.9), roty(-a_)); s.meshes["Caps"].box(c + V(5.9 * math.cos(a_), 40.7, 5.9 * math.sin(a_)), (2.4, .5, 2.4), roty(-a_))
                if math.cos(a_) * sd > .3: fr.tube([c + V(5.3 * math.cos(a_), 30.2, 5.3 * math.sin(a_)), c + V(6.9 * math.cos(a_), 33.2, 6.9 * math.sin(a_))], .55, 4, up=(0, 1, 0), twist=PI / 4)
            for y in (12, 19): ir.loft([ring(c + V(0, y + d, 0), 5.62, 14) for d in (-.45, .45)], capends=False)
            for y, l in ((15.4, i != 1), (28.4, True)): pane(s, c + V(sd * 5.4, y, 0), roty(-sd * PI / 2), 1.7, 3.8, l, False)
            w.tube([c + V(0, 37, 0), c + V(0, 39.4, 0)], .6, 6, up=(0, 0, 1)); s.bow(c + V(0, 39.9, 0), -sd * PI / 2, .9)
        for z in (-45, -11, 21):
            s.bow((sd * 26, D0 + 3.6, z), -sd * PI / 2, 1.3); x = s.inside(z, 23) + .3
            for d in (-3.9, 3.9): fr.box((sd * x, 23, z + d), (1.2, 6.4, 1.1))
            fr.box((sd * x, 26.4, z), (1.3, 1.1, 9)); fr.box((sd * x, 19.6, z), (1.3, 1.1, 9)); s.m("Port", "painttar", 30, (.3, .28, .28)).box((sd * (x + .1), 23, z), (.5, 5.8, 6.8))
            lid = V(sd * (x + 2.4), 27.6, z); s.m("HullPaint", "paintpale").box(lid, (5.0, .5, 7.0), rotz(sd * .32)); [ir.box(lid + V(0, .32, d), (5.0, .2, .5), rotz(sd * .32)) for d in (-2.3, 2.3)]
        s.stairs(sd * 13.4, D0, D1, 22, 16, 7); s.stairs(sd * 13, D0, D1 - 2, -52, -13, 6); s.balusters([(sd * 9.8, D1, 38.6), (sd * 9.8, D0, 22.4)], 3, 1.8, r=.18)
        # the walk along the inside of the wall: from here the bows look out between the merlons; people work under it
        WY = 28.4; Z = np.linspace(-60, 37.4, 13); k0 = len(s.planks.f); s.planks.quadgrid([[V(sd * (s.inside(z, WY) - .9), WY + o, z), V(sd * 17.4, WY + o, z)] for o in (0,) for z in Z], lambda i, j: (Z[i] * .05, j * .9)); s.planks.facing(k0, lambda p: (0, 1, 0))
        k0 = len(w.f); w.quadgrid([[V(sd * (s.inside(z, WY) - .9), WY - .5, z), V(sd * 17.4, WY - .5, z)] for z in Z], lambda i, j: (Z[i] * .05, j * .9)); w.facing(k0, lambda p: (0, -1, 0)); fr.box((sd * 17.4, WY - .3, -11.3), (.7, 1.0, 97.4))
        for z in np.arange(-58, 21, 9.6): fr.tube([(sd * 17.8, D0, z), (sd * 17.8, WY - .6, z)], .5, 4, up=(0, 0, 1), twist=PI / 4); fr.tube([(sd * 17.8, WY - 3.4, z), (sd * 21.4, WY - .6, z)], .4, 4, up=(0, 0, 1), twist=PI / 4)
        s.balusters([(sd * 17.6, WY, -60), (sd * 17.6, WY, 27.4)], 2.6, 2.4, r=.18); [s.wood.box((sd * 21, WY + 1.2 * i + .6, 34.6 + 1.0 * i), (6.4, 1.2, 1.1)) for i in range(3)]
        for z in (-50.6, -42.2, -17, -8.6, 16.6, 25): x = s.inside(z, 30); w.tube([(sd * (x - 2.4), WY, z), (sd * (x - 2.4), WY + 3.2, z)], .5, 6, up=(0, 0, 1)); s.bow((sd * (x - .6), WY + 3.9, z), -sd * PI / 2, .8)
        for z in (-46.4, -12.8, 20.8): s.lamp.box((sd * 18.3, WY - 2.2, z), (.9, 1.4, .9)); ir.box((sd * 18.3, WY - 1.2, z), (1.3, .4, 1.3))
        s.swags(.62, 16, .9, .16); s.anchor(-.80, 2.6, sd, .74, .2)
        for a_ in (-.52, -.13, .26, .62): s.fender(a_, 1.5, 4.6, sd, .66)
    s.mended([(-.44, .50, 9, 1), (-.10, .70, 8, 1), (.42, .60, 9, 1), (.66, .74, 7, 1), (-.5, .62, 8, -1), (.24, .52, 9, -1), (.55, .70, 7, -1)], (.52, .49, .45))
    s.plates([(-.22, .42, 7, 3.4, 1), (.52, .44, 6, 3.2, 1), (.14, .42, 7, 3.4, -1), (.74, .52, 5, 3, -1)], 1.6)
    # the blunt bow: a gate that falls as a bridge, shod with iron, a tower on either side of it
    fz = lambda x: next(z for z in np.arange(-93, -60, .5) if s.inside(z, 24) > abs(x))
    zg = fz(9) - 1.0; dark = s.m("Port", "painttar", 30, (.3, .28, .28))
    trim.box((0, 21, zg + 1), (22, 27, 5)); s.m("Gate", "wood_deck", 25, (.56, .44, .34)).box((0, 20, zg - 1.7), (17, 22, .5))
    for x in np.linspace(-7, 7, 8): s.meshes["Gate"].box((x, 20, zg - 2.0), (1.8, 21.6, .5))
    for y in (10.6, 15.3, 20, 24.7, 29.4):
        ir.box((0, y, zg - 2.4), (17.4, 1.1, .5)); [ir.box((x, y, zg - 2.8), (.7, .7, .6), rotz(PI / 4)) for x in np.linspace(-7, 7, 8)]
    fr.tube([(-9.6, 8, zg - 1.9), (-9.6, 28, zg - 1.9), (-6, 32.4, zg - 1.9), (0, 34.4, zg - 1.9), (6, 32.4, zg - 1.9), (9.6, 28, zg - 1.9), (9.6, 8, zg - 1.9)], 1.2, 4, up=(0, 0, 1), twist=PI / 4)
    for x in (-8.4, 8.4):
        P = [V(x, 27, zg - 2.8), V(x * 1.06, 32, zg - 3.4), V(x * 1.1, 36.4, zg - 1)]
        for i in range(12): a = P[0] + (P[2] - P[0]) * i / 11 + V(0, 0, -1.6 * math.sin(i / 11 * PI)); ir.tube([a + V((i % 2) * .5, .5, 0), a + V(-(i % 2) * .5 - .1, -.5, .3 * (i % 2 - .5))], .34, 4, up=(0, 0, 1))
    # over the gate the storm bird of her city, wings laid along both towers
    bird, h = s.m("Carving", "wood_deck", 35, (.92, .86, .74)), V(0, 34.6, zg - 3.0)
    bird.loft([ring(h + V(0, dy, dz), r, 9, "z", 1.1) for dz, dy, r in ((4.6, -3.4, 1.9), (2.4, -1.4, 2.2), (.2, .2, 2.4), (-1.9, .8, 2.0), (-3.4, .5, 1.1), (-5.6, -.7, .5), (-6.4, -2.2, .1))])
    for sd in (1, -1):
        ir.loft([ring(h + V(sd * q, 1.1, -1.2), r, 7, "x") for q, r in ((1.5, .6), (2.2, .46))])
        for f in range(6):
            a, b = h + V(sd * (1.6 + f * .2), -.9 * f + .6, 1.0), h + V(sd * (12.4 - f * 1.1), 2.6 - 1.75 * f, 1.4 + .12 * f); d = (b - a) / np.linalg.norm(b - a); n = V(-d[1], d[0], 0) * sd
            bird.loft([[a + (b - a) * t + n * k * wd + V(0, 0, -o - .12 * f) for k, o in ((-1, 0), (-.2, .8), (1, .1))] for t, wd in ((0, .8), (.35, 1.15), (.8, .95), (1, .1))])
        c = V(sd * 16, 0, fz(16) + 1.5)
        s.meshes["Bastion"].loft([ring(c + V(0, y, 0), r, 14) for y, r in ((1, 1), (7, 5.6), (24.6, 5.7))]); fr.loft([ring(c + V(0, y, 0), r, 14) for y, r in ((24.4, 6.2), (25.6, 6.2))])
        trim.loft([ring(c + V(0, y, 0), r, 14) for y, r in ((25.4, 5.7), (36, 5.8), (38, 7.2), (43, 7.2))]); s.meshes["Roof"].loft([ring(c + V(0, y, 0), r, 14) for y, r in ((42.4, 8.4), (43, 8.4), (47, 5.4), (52, 3.0), (60, .4))])
        for y in (11, 19): ir.loft([ring(c + V(0, y + d, 0), 5.95, 14) for d in (-.5, .5)], capends=False)
        for k in range(10): a_ = k * PI / 5; fr.tube([c + V(5.6 * math.cos(a_), 35, 5.6 * math.sin(a_)), c + V(7.4 * math.cos(a_), 38.4, 7.4 * math.sin(a_))], .5, 4, up=(0, 1, 0), twist=PI / 4)
        for y, l in ((15, True), (31, True)): pane(s, c + V(0, y, -5.7), np.eye(3), 1.8, 4.2, l, False)
        for a_ in (0, 1, 3): pane(s, c + roty(a_ * PI / 2) @ V(0, 40.4, -7.15), roty(a_ * PI / 2), 1.8, 3.0, a_ != 1, False)
        rod.tube([c + V(0, 59, 0), c + V(0, 66, 0), c + V(0, 73, 0)], [.42, .3, .05], 5, up=(1, 0, 0)); knob(rod, c + V(0, 61.4, 0), .7)
    trim.box((0, 36, zg + 2), (22, 3.2, 5)); [(trim.box((x, 39.4, zg + 1), (4, 3.8, 2)), s.meshes["Caps"].box((x, 41.5, zg + 1), (4.8, .6, 2.8))) for x in (-8, 8)]
    # the keep: granite-grey timber, every storey a little narrower, crowned like the wall, with the beacon of StormWall on it
    kz, sizes = 67, ((19.5, 32, 56), (18.2, 56, 75), (17.2, 75, 93))
    for n, (h, y0, y1) in enumerate(sizes):
        for f in range(4):  # each wall a grid: corners alone, hidden in their posts, would shade it black
            T, m = roty(f * PI / 2), stone if n else s.meshes["Bastion"]; k0 = len(m.f); m.quadgrid([[V(0, y, kz) + T @ V(x * (h - .8 * q), 0, -(h - .8 * q)) for x in np.linspace(-1, 1, 8)] for q in (0, .25, .5, .75, 1) for y in (y0 + (y1 - y0) * q,)], lambda i, j: (j * .62, i * .55)); m.facing(k0, lambda p, T=T: T @ V(0, 0, -1))
        for x in (-1, 1):
            for z in (-1, 1): fr.box((x * (h - .3), (y0 + y1) / 2, kz + z * (h - .3)), (2.6, y1 - y0, 2.6))
        fr.box((0, y1, kz), (2 * h + 1.8, 1.8, 2 * h + 1.8)); s.meshes["Caps"].loft([[V(x * k, y, kz + z * k) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k, y in ((h + 2.2, y1 + .6), (h - .6, y1 + 2.4))]) if n < 2 else None
        for f in range(4):
            T = roty(f * PI / 2); W = V(0, 0, kz); face = lambda x, y, o=0: W + T @ V(x, y, -(h - .8 * (y - y0) / (y1 - y0) + .25 + o))
            for x in (-6, 6): fr.tube([face(x, y0), face(x, y1)], .8, 4, .6, up=tuple(T @ V(1, 0, 0)), twist=PI / 4)
            if n:  # braced like a house in a city that never has a calm day
                fr.tube([face(-6, (y0 + y1) / 2), face(6, (y0 + y1) / 2)], .7, 4, .6, up=(0, 1, 0), twist=PI / 4)
                for sd in (1, -1): fr.tube([face(sd * 6.6, y0 + 1), face(sd * (h - 1.6), (y0 + y1) / 2 + 1)], .62, 4, .6, up=tuple(T @ V(1, 0, 0)), twist=PI / 4)
            if f == 0 and n == 1: continue  # the gallery's door is there
            for x in ((-11.6, 0, 11.6) if n < 2 else (-3, 3)):
                if n == 2 or not (n == 0 and x == 0 and f in (1, 3)): pane(s, face(x, y0 + (15 if n == 0 else 14 if n == 1 else 13.4)), T, 3.0 if n < 2 else 2.4, 6.4 if n < 2 else 5, (x, f, n) not in ((11.6, 1, 1), (-11.6, 3, 0), (0, 2, 1), (3, 1, 2), (11.6, 2, 0)))
    # the flat face over the wheel: the door the captain comes out of, a hood of copper over it, a lamp on either side
    p = V(0, 56.8, kz - 18.5); s.meshes["Gate"].box(p + V(0, 3, 0), (3.8, 6, .5)); fr.tube([p + V(-2.3, 0, -.3), p + V(-2.3, 5, -.3), p + V(0, 7.2, -.3), p + V(2.3, 5, -.3), p + V(2.3, 0, -.3)], .45, 4, up=(0, 0, 1), twist=PI / 4); [ir.box(p + V(0, y, -.4), (3.6, .45, .3)) for y in (1.6, 4.6)]
    s.meshes["Roof"].loft([[p + V(x, y, z) for x, y in ((-4, 7), (0, 9.4), (4, 7), (4, 6.6), (0, 9), (-4, 6.6))] for z in (.6, -2.4)])
    for x in (-11.6, 11.6): pane(s, V(x, 70, kz - 18.0), np.eye(3), 3.0, 6.4)
    H = 21.5; fr_ = [(16.6, 92), (H, 98), (H, 104)]  # the crown stands out on corbels
    trim.loft([[V(x * k, y, kz + z * k) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k, y in fr_])
    for f in range(4):
        T = roty(f * PI / 2); W = V(0, 0, kz)
        for x in np.linspace(-15, 15, 8): fr.tube([W + T @ V(x, 90.5, -16.9), W + T @ V(x, 97.4, -(H + .3)), W + T @ V(x, 99.4, -(H + .3))], .85, 4, up=tuple(T @ V(1, 0, 0)), twist=PI / 4)
        fr.box(W + T @ V(0, 99.8, -(H + .1)), (2 * H + 1, .9, .9), T)
        for x in np.linspace(-H + 2.6, H - 2.6, 5): q = W + T @ V(x, 0, -(H - 1)); trim.box(q + V(0, 107, 0), (5, 6.4, 2.2), T); s.meshes["Caps"].box(q + V(0, 110.6, 0), (5.8, .7, 3), T)
        for x in (-9.4, 9.4): ir.box(W + T @ V(x, 102, -(H + .1)), (.6, 3.4, .5), T)
        for sg in (1,):  # the rain runs down in copper to the cistern
            rod.tube([W + T @ V(17.6 * sg, 92, -17.6), W + T @ V(18.6 * sg, 76, -18.9), W + T @ V(19.2 * sg, 58, -20.4), W + T @ V(19.4 * sg, 33, -20.7)], .5, 6, up=(1, 0, 0))
    s.meshes["Roof"].loft([[V(x * k, y, kz + z * k) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k, y in ((14.9, 104), (14.9, 105), (13.4, 108), (8.2, 117), (4.7, 128))])
    for sd in (1, -1):
        for T in (roty(0) if sd > 0 else roty(PI),): q = V(0, 0, kz) + T @ V(0, 112, -11.6); stone.box(q, (5, 5.6, 5), T); pane(s, q + T @ V(0, 0, -2.6), T, 2.0, 3.6, True, False); s.meshes["Roof"].loft([[q + T @ V(x, 2.8 + y, z) for x, y in ((-3.2, 0), (0, 3.4), (3.2, 0))] for z in (-3.6, 4.6)])
    c = V(0, -14, kz); fr.loft([ring(c + V(0, y, 0), r, 8) for y, r in ((141, 5), (143, 5.8), (143.6, 5.8))])
    for k in range(8): a_ = k * PI / 4; ir.tube([c + V(4.0 * math.cos(a_), 143, 4.0 * math.sin(a_)), c + V(4.3 * math.cos(a_), 147, 4.3 * math.sin(a_)), c + V(3.8 * math.cos(a_), 151, 3.8 * math.sin(a_))], .32, 4, up=(1, 0, 0))
    ir.loft([ring(c + V(0, y, 0), 4.6, 8) for y in (146.7, 147.2)], capends=False)
    s.lamp.loft([ring(c + V(0, y, 0), r, 8) for y, r in ((143.6, 2.2), (147, 3.1), (150.6, 2.2))]); s.meshes["Roof"].loft([ring(c + V(0, y, 0), r, 8) for y, r in ((150.6, 5.8), (151.2, 5.8), (155, 2.8), (161, .4))])
    rod.tube([c + V(0, 160, 0), c + V(0, 170, 0), c + V(0, 182, 0)], [.7, .5, .05], 5, up=(1, 0, 0)); knob(rod, c + V(0, 163, 0), 1.1); knob(rod, c + V(0, 169, 0), .8)
    rod.loft([[c + V(x, 173 + y, z) for x, z in ((-.12, 0), (.12, 0))] + [c + V(0, 173 + y * .4, z + .01)] for y, z in ((.3, -6.4), (1.8, -3.6), (.5, 0), (.9, 3.4), (2.6, 5.6))])  # her weather vane
    for sd in (1, -1):
        s.line(c + V(0, 160, 0), (sd * 22, D1 + 2, 90), .22, mesh=rod)
        for z in (-1, 1): q = V(sd * 19.4, 111, kz + z * 19.4); rod.tube([q, q + V(0, 9, 0)], [.34, .05], 5, up=(1, 0, 0)); knob(rod, q + V(0, 2, 0), .55)
    # the captain's gallery on the face of the keep: from there one steers and sees over the wall
    GY = 56
    s.planks.box((0, GY, 38.5), (30, 1.4, 19)); s.wheel(33.5, GY + .7, 1.3)
    for x in np.linspace(-14, 14, 7): fr.box((x, GY - 1.1, 38.5), (.9, 1.2, 19.4))
    for x in (-13.5, 13.5):
        fr.box((x, (GY + D1) / 2, 30.5), (1.8, GY - D1, 1.8)); fr.box((x, D1 + .6, 30.5), (3, 1.2, 3)); fr.tube([(x, GY - 11, 31), (x * .5, GY - 1, 31)], .7, 5, up=(0, 0, 1)); fr.tube([(x, GY - 11, 31), (x, GY - 1, 42)], .7, 5, up=(1, 0, 0))
        s.stairs(x * 1.42, D1, GY, 62, -24, 5); s.balusters([(x * 1.60, D1, 62), (x * 1.60, GY, 38)], 3.2, 2.2, r=.2); s.spar((x * 1.42, D1 - .4, 63), (x * 1.42, GY - 1, 38), .9, fr)
    s.balusters([(-15, GY + .7, 38), (-15, GY + .7, 29.4), (15, GY + .7, 29.4), (15, GY + .7, 38)], 3, 1.6, r=.2)
    q = V(-14, GY + .7, 37.2); w.tube([q, q + V(0, 3, 0)], .6, 6, up=(0, 0, 1)); s.glow.loft([ring(q + V(0, 3.0 + y, 0), r, 9) for y, r in ((0, .9), (1.6, 1.0))]); rod.loft([ring(q + V(0, 3.0 + y, 0), r, 9) for y, r in ((1.6, 1.25), (2.0, 1.25), (2.8, .2))])  # the weather-reader's glass
    # two masts and no more, each with one sail as broad as a barn door is tall, and a small one over it
    G = (.80, .86, .88)
    for n, (z, h, k) in enumerate(((-46, 112, 1.0), (2, 124, 1.12))):
        def rig():
            was, s._over = s._over, {**s._over, "Iron": "MastIronMain" if n else "MastIron"}  # bands of their own: the captain looks through them too
            a = s.mast(z, D0, h, 3.8 * k, .0, bands=9, breaks=17 if n else None); s._over = was; t = D0 + h; M = s.m("Masts", "wood_hull", 40)
            rr = s.m("MastRodMain" if n else "MastRod", cu, 40, (.86, .62, .42)); rr.tube([a(t - 1), a(t + 8), a(t + 17)], [.5, .4, .05], 5, up=(1, 0, 0)); knob(rr, a(t + 3), .9)
            s.square("Sail%d0" % n, a, t - 8, 27 * k, 33 * k, 25 * k, 6 * k, G, opens=((.5, .85), (.7, 1))[n]); s.square("Sail%d1" % n, a, t - 38 * k, 36 * k, 37 * k, 30 * k, 7 * k, G, opens=((0, .5), (.15, .7))[n])
            N = a(t - 38 * k + 6); M.loft([ring(N + V(0, d, 0), r, 12) for d, r in ((-1.4, 4), (0, 5.4), (3.4, 6), (3.4, 5.2), (.6, 4.6))])
            for j in range(0, 12, 2): a_ = j * PI / 6; M.box(N + V(5.6 * math.cos(a_), 4.4, 5.6 * math.sin(a_)), (1.6, 2.2, 1.6), roty(-a_))
            s.shrouds(a, D0 + h * (.40 if n else .62), z + 3, 6, 3.0, r=.22, steps=15 if n else 22)  # hers end under the captain's eye: seen along its edge a ladder is a black bar
            for y in (D0 + 3.4, D0 + 4.4, D0 + 5.4) if not n else (): s.rope.tube([a(y) + V(4.1 * math.cos(q), 0, 4.1 * math.sin(q)) for q in np.linspace(0, 2 * PI, 12)], .4, 4, up=(0, 1, 0), cap=False)
        if n:
            with s.falling(): rig(); s.line((0, 138, 2), (0, 122, -46), .24); s.line((0, 138, 2), (0, 98, kz - 20), .24)
        else: rig()
    s.line((0, 128, -46), (0, 44, zg + 2), .3)
    # what stands in a yard behind walls: a smithy, a kitchen, the guild that keeps the rods; a cistern the rain runs into
    for x, z in ((-13, -30), (13, -30), (-13, 12)): s.house(x, z, 9, 11, D0, 7, .8, cu, eave=1.0, chimney=z < 0); rod.tube([(x, 30.4, z + 5), (x, 37, z + 5)], [.26, .04], 5, up=(1, 0, 0))
    c = V(13, D0, 10); s.m("Mended", "wood_deck").loft([ring(c + V(0, y, 0), r, 14) for y, r in ((0, 4.7), (6, 5.0), (6, 4.5), (5.2, 4.4))]); dark.loft([ring(c + V(0, y, 0), r, 14) for y, r in ((5.2, 4.4), (5.3, 4.3))]); [ir.loft([ring(c + V(0, y + d, 0), r, 14) for d in (-.3, .3)], capends=False) for y, r in ((1.4, 4.95), (4.4, 5.05))]
    rod.tube([(19.4, D1, 45), (18.2, 27.2, 37), (18.2, 26.8, 13), (15.4, 26.6, 11.4)], .5, 6, up=(0, 1, 0))
    for i, p in enumerate(((-9, D0, -52), (9, D0, -52), (-6.4, D0, -54), (-17, D0, 0), (-17, D0, 3), (-16.4, D0 + 2.6, 1.4), (17.6, D0, -14))): s.crate(p, 2.6, i * .7)
    for i, p in enumerate(((16.8, 1), (18.8, 2.4), (17.4, 4), (-18, 24), (-16, 25), (8, -57), (-19, -18))): s.barrel((p[0], D0 + 1.3, p[1]), 1.1, 2.6)
    s.hatch(-22, D0, 11, 11); s.hatch(20, D0, 11, 9); s.coil((6, D0 + .1, -40), 1.8, 4, .24); s.coil((-7, D0 + .1, 6), 1.7, 3, .24); s.rudder(10, 2)
    # two great bows by the gate, on the wall over it: they look ahead
    for sd in (1, -1): w.tube([(sd * 5, D1 - 2, -73), (sd * 5, D1 + 5.6, -73)], [1.3, .9], 7, up=(0, 0, 1)); s.bow((sd * 5, D1 + 6.4, -73.6), 0, 1.5)
    s.windows(25, 7, 3.4, 5.4); s.balusters([(-23, D1, 39), (-13, D1, 39)], 3, 2, r=.22); s.balusters([(-11, D1, 39), (11, D1, 39)], 3, 2, r=.22); s.balusters([(13, D1, 39), (23, D1, 39)], 3, 2, r=.22)
    s.fan(15.4, 5.4, trim, 11, .8)
    for sd in (1, -1): s.lantern(sd * 21, D1 + 13, 94.5, 2.2, (sd * 21, D1 + 5, 90))
    s.places["lamp"] = (0, 133, kz); wall, roof = ("Stone", "paintpale", (.70, .73, .74)), ("Roof", "copper", VERDIGRIS); s.solids = [((0, 63, kz), (37, 62, 37), wall), ((0, 101, kz), (43, 18, 43), wall), ((0, 116, kz), (26, 14, 26), roof, .4), ((0, 145, kz), (9, 10, 9), roof, .1)]
    for sd in (1, -1): s.solids += [((sd * 16, 23, -84), (11, 40, 11), wall), ((sd * 16, 51, -84), (15, 17, 15), roof, .06)] + [((sd * 25, 22, z), (9, 32, 11), wall) for z in (-62, -28, 6)]
    s.beams = []
    return s


def eelhead(s, at, k=1.0, tilt=.10, gape=.70):
    """A moray's head at the end of a body that simply opens: blunt, heavy behind the eyes, no horn and no brow; a mouth too full of needles to close."""
    from scipy.interpolate import PchipInterpolator
    h, dark, teeth, storm = s.m("Hide", "eelskin", 60, EEL), s.m("Socket", "painttar", 40, (.10, .08, .10)), s.m("Teeth", "bone", 50, (.74, .77, .84)), s.m("Storm", "paintpale", 40, STORM)
    q0 = np.random.default_rng(91); O, R, J = V(*at), rotx(-tilt), rotx(-gape); T = lambda p: O + R @ (V(*p) * k); hinge = V(0, -3.4, -1); low = lambda p: T(hinge + J @ (V(*p) - hinge))
    # z from the nape (8) to the snout (-37): half width, height over the middle line, and how far the roof of the mouth lies over it
    U = PchipInterpolator(*(lambda a: (a[::-1, 0], a[::-1, 1:]))(np.array(((9, 8.4, 9.6, -9), (3, 9.6, 11.0, -8.6), (-3, 10.3, 12.0, -4.0), (-8, 10.3, 12.1, .2), (-13, 9.6, 11.0, 1.0), (-18, 8.4, 9.0, 1.0), (-22.5, 7.2, 7.2, .4), (-26, 6.0, 5.8, -.4), (-28.6, 4.1, 4.2, -.9), (-30, 1.6, 1.9, -.4)))))
    L = PchipInterpolator(*(lambda a: (a[::-1, 0], a[::-1, 1:]))(np.array(((7, 6.6, 5.4), (0, 8.8, 7.4), (-6, 9.1, 7.2), (-12, 8.3, 6.2), (-18, 7.0, 5.6), (-23, 5.5, 4.9), (-26.6, 3.6, 3.4), (-28.2, 1.3, 1.4)))))
    def up(z, a, out=0.0):
        w, t, b = U(z); c, n = math.cos(a), math.sin(a); lump = 1 + .035 * math.sin(z * 1.3 + a * 5) + .03 * math.sin(a * 9 - z * .8)
        if n >= 0: p = V(w * lump * math.copysign(abs(c) ** .86, c), t * lump * n ** .92 - .9 * (abs(c) > .97), z); d = V(c / w, n / t, 0)
        else: p = V(w * .93 * c, (min(b, 0) * -n if z > -3 else b * min(1, -n * 2.2) - .9 * (1 + n)), z); d = V(0, -1, 0)
        return T(p + d / (np.linalg.norm(d) + 1e-9) * out)
    def jaw(z, a, out=0.0):
        w, d = L(z); c, n = math.cos(a), math.sin(a); p = V(w * c, -3.4 + (d * n if n < 0 else -1.3 * min(1, n * 2.4)), z); e = V(c / w, n / d, 0); return low(p + e / (np.linalg.norm(e) + 1e-9) * out)
    mouth = s.m("Mouth", "eelskin", 60, (.62, .44, .52)); N = 26; A = np.linspace(0, 2 * PI, N + 1)[:-1]; skin = lambda i, j: (i * .05, j / N * 2)
    h.shell([[up(z, a) for a in A] for z in np.linspace(9, -30, 28)], skin, lambda r: [(.5, .5)] * N)
    h.shell([[jaw(z, a) for a in A] for z in np.linspace(7, -28.2, 21)], skin, lambda r: [(.5, .5)] * N)
    # the lining of the mouth, and the hole at the end of it
    for f, a0 in ((up, PI), (jaw, 0)):
        for z0, z1, n in ((-3, -28, 14),) if f is up else ((0, -26, 14),):
            g = [[f(z, a0 + t, -.12 if f is jaw else -.0) + (R @ (V(0, -.14, 0) if f is up else J @ V(0, .2, 0))) * k for t in np.linspace(.12, PI - .12, 9)] for z in np.linspace(z0, z1, n)]; g = [[p + (R @ V(0, (-.5 if f is up else .55) * math.sin(j * PI / 8) ** .5 * (1 + math.sin(i * 1.7)) + (1.5 * math.exp(-((j - 4) / 1.1) ** 2) * min(1, i / 4) if f is jaw else 0), 0)) * k for j, p in enumerate(q)] for i, q in enumerate(g)]; n0 = len(mouth.f); mouth.quadgrid(g, lambda i, j: (i * .1, j * .1)); mouth.facing(n0, lambda p, f=f: R @ V(0, -1 if f is up else 1, 0))
    dark.loft([[T((7.4 * w * math.cos(a), -4 + 6.4 * w * math.sin(a), z)) for a in np.linspace(0, 2 * PI, 13)[:-1]] for z, w in ((-3.6, 1), (-3.2, .97))])
    def needle(root, want, l, r):  # a little crooked, bent back into the mouth
        side = R @ V(q0.normal() * .10, 0, .32) * l; h.tube([root - want * .5 * k, root + want * .5 * k], [r * 1.7 * k, r * 1.15 * k], 5, cap=False)
        teeth.tube([root + (want * l * t + side * t ** 1.7) * k for t in (0, .3, .65, 1)], [r * k * q for q in (1, .86, .55, .04)], 5)
    for sd in (1, -1):
        for f, z0, z1, a0, sg in ((up, -7, -29.3, PI, -1), (jaw, -8, -27.6, 0, 1)):
            z = z0
            while z > z1:
                l = (2.8 + 6.0 * q0.random() ** 1.4) * (1.3 if z < z1 + 8 else 1) * (.7 if z > z0 - 4 else 1); w = R @ V(sd * .16, sg, 0) if sg < 0 else R @ J @ V(sd * .20, 1, 0)
                a = a0 - sd * sg * .0; root = f(z, (PI - .0 if sd < 0 else 0) if sg < 0 else (PI if sd < 0 else 0), -.55); needle(root, w / np.linalg.norm(w), l, .22 + .045 * l); z -= .55 + .15 * l * (.5 + .8 * q0.random())
        for f, a, sg in ((up, .42, -1), (jaw, .42, 1)):  # the second row
            for z in np.arange(-9, -24, -1.9): w = (R @ V(sd * .1, -1, 0)) if sg < 0 else R @ J @ V(0, 1, 0); needle(f(z, (PI + a if sd < 0 else -a) if sg < 0 else (PI - a if sd < 0 else a), .1), w / np.linalg.norm(w), 2.2 + 2.6 * q0.random(), .3)
        # the cheek, a skin stretched between the jaws
        g = [[(up(z, 0 if sd > 0 else PI, -.3) * (1 - t) + jaw(z * .94 - .4, 0 if sd > 0 else PI, -.3) * t) - V(sd * 1.7 * math.sin(PI * t) * k, 0, 0) + R @ V(0, 0, 3.6 * math.sin(PI * t) * i / 5) * k for t in np.linspace(0, 1, 7)] for i, z in enumerate(np.linspace(-1, -9.5, 6))]
        for o, m in ((0, h), (-.25, dark)): n0 = len(m.f); m.quadgrid([[p + V(sd * o, 0, 0) for p in r] for r in g], lambda i, j: (i * .08, j * .08)); m.facing(n0, lambda p, o=o: (sd if o == 0 else -sd, 0, 0))
        # a small pale eye in a dark ring, far forward; the nose on two short tubes, as a moray has it
        e = (-17.5, .74); E = lambda z, a, o=0.0: up(z, a if sd > 0 else PI - a, o); c = E(*e, -.5); n = E(*e, 1) - E(*e); n /= np.linalg.norm(n); x = np.cross(n, V(0, 1, 0)); x /= np.linalg.norm(x); y = np.cross(x, n); disc = lambda r, o, q: [c + (n * o + x * r * math.cos(t) + y * r * math.sin(t)) * k for t in np.linspace(0, 2 * PI, q + 1)[:-1]]
        dark.loft([disc(r, o, 12) for r, o in ((1.5, .2), (1.35, .75), (.95, 1.15), (.5, 1.3))]); s.m("Eye", "paintpale", 60, (.62, .55, 1.0)).loft([disc(r, o, 10) for r, o in ((.52, 1.2), (.42, 1.42), (.2, 1.5))])
        h.tube([c + (n * .55 + x * 1.75 * math.cos(t) + y * 1.5 * math.sin(t)) * k for t in np.linspace(0, 2 * PI, 15)], [.5 * k * (1.15 + .35 * math.sin(t)) for t in np.linspace(0, 2 * PI, 15)], 6, up=tuple(n), cap=False)  # its lid
        h.tube([E(-25.6, .98, -.5), E(-26.1, .95, .5), E(-26.6, .92, 1.1)], [1.0 * k, .8 * k, .72 * k], 7); dark.tube([E(-26.6, .92, 1.0), E(-26.64, .92, 1.2)], .45 * k, 7)
        # feelers, long and heavy, from the corner of the mouth and the chin
        for p, far, r in ((jaw(-9, 0 if sd > 0 else PI), ((6, -9, 2), (9, -24, 7), (7, -42, 6), (10, -56, 11)), .9), (jaw(-23, -.9 if sd > 0 else PI + .9), ((2, -7, 2), (3, -17, 7), (1, -27, 9)), .55)): h.tube(bez([p + V(0, .6, .6)] + [p + V(sd * a, b, c) for a, b, c in far], 13), [k * q for q in np.linspace(r, .12, 13)], 6, up=(0, 0, 1))
        vein(storm, [E(z, a, .14) for z, a in zig(((1, .62), (-3.5, 1.2), (-5, .42), (-8.4, 1.0), (-9.6, .66), (-14.6, 1.22)))], lambda p: p - T((0, 0, ((R.T @ (p - O)) / k)[2])), .62 * k)
        vein(storm, [E(z, a, .14) for z, a in zig(((-13, .25), (-16.5, .46), (-18, .2), (-22.5, .5)))], lambda p: p - T((0, 0, ((R.T @ (p - O)) / k)[2])), .42 * k)


def zig(P, n=4):
    """The corners of a zigzag with points between them, so that the line follows the skin it lies on."""
    return [tuple(np.array(a) * (1 - t) + np.array(b) * t) for a, b in zip(P[:-1], P[1:]) for t in np.linspace(0, 1, n + 1)[:-1]] + [P[-1]]


def vein(m, P, normal, w):
    """A pale line on her skin, thick in the middle and torn off thin at both ends."""
    n = len(P)
    for c in range(0, n - 1, 4):  # stroke by stroke, each a long thin blade, so that no corner folds over
        Q = P[c:c + 5]; far = math.sin(PI * (c + 2) / n) ** .5; g = []; way = Q[-1] - Q[0]
        for i, p in enumerate(Q): x = np.cross(way, normal(p)); x /= np.linalg.norm(x) + 1e-9; r = w * (.35 + .65 * far) * (.52, .88, 1.0, .80, .46)[i] * (1 + .25 * math.sin(c * 2.1)); g.append([p - x * r, p + x * r])
        n0 = len(m.f); m.quadgrid(g, lambda i, j: (i * .1, j * .2)); m.facing(n0, normal)


def ragged(n, r, deep=.16):
    """The torn edge of a fin: how far each place falls short."""
    return np.array([deep * (r.random() ** 2 * 1.5 + (.5 if i % 3 == 1 else 0) * r.random()) for i in range(n)]) * np.r_[.1, np.ones(n - 2), .1]


def drakewing():
    """Siren's End: the great hunter. She was a beast of the deep before she was a ship: its hide is stitched over her frames, its body rises out of her bow and still gapes, its crooked arms stand along her rails with their torn fins for sails, its tail trails behind her."""
    s = Ship("drakewing", L=98, B=22, D=13, R=22, sf=16, sa=12, pf=2.6, ea=2.2, eb=.85, rb=.4, stem=((0, 0), (1, 20)), stern=((0, 0), (1, 14)), kup=(16, 9), fine=(1.4, 2.0))
    s.hull(14, .10, ((.60, .8), (.985, 1.0)), 31, paint="eelskin", tone=EEL, trim=(.34, .30, .31))
    s.weed = .4; r0 = np.random.default_rng(52); oak, fr, ir = s.m("Carving", "wood_deck", 35, (.62, .54, .50)), s.m("Frames", "wood_deck", 25, (.46, .41, .39)), s.iron
    h, dark, belly, storm, seam, bone = s.m("Hide", "eelskin", 60, EEL), s.m("Socket", "painttar", 40, (.10, .08, .10)), s.m("Belly", "bone", 60, (.40, .42, .52)), s.m("Storm", "paintpale", 40, STORM), s.m("Stitch", "rope", 40, (.62, .56, .50)), s.m("Teeth", "bone", 50, (.74, .77, .84))
    s.deck(-60, 40, 15, 13, 1.1); s.deck(-100, -60, 25, 7, 1.1); s.deck(40, 104, 28, 7, 1.5, wall=False); s.castle(.42, 9, n=8, rows=4, thick=.9); s.bulkhead(-60, 15, 25, 1); s.bulkhead(40, 15, 28, -1, inset=1.6)
    # the body comes up through her fore deck, over the stem, and lifts its head
    C = bez([(0, 6, -70), (0, 13, -86), (0, 25, -102), (0, 39, -114), (0, 47.5, -124), (0, 49.6, -135)], 23); K = np.interp(np.linspace(0, 1, 23), [0, .25, .5, .75, 1], [9.5, 11.6, 11.2, 9.9, 8.9])
    def body(i, a, out=0.0):  # a point of its skin: place along the neck (may lie between two), angle round it
        i = min(max(i, 0), 21.999); j = int(i); f = i - j; t = C[min(j + 1, 22)] - C[max(j - 1, 0)]; t2 = C[min(j + 2, 22)] - C[j]; t = t / np.linalg.norm(t) * (1 - f) + t2 / np.linalg.norm(t2) * f; t /= np.linalg.norm(t); n = np.cross(V(1, 0, 0), t); n = n if n[2] > 0 or n[1] > 0 else -n
        r = K[j] * (1 - f) + K[j + 1] * f; lump = 1 + .03 * math.sin(i * 1.9 + a * 4) + .035 * math.sin(a * 7 - i * 1.1); d = V(1, 0, 0) * math.cos(a) * .92 + n * math.sin(a) * 1.04; return C[j] * (1 - f) + C[j + 1] * f + d * (r * lump + out)
    A = np.linspace(0, 2 * PI, 23)[:-1]; h.shell([[body(i, a) for a in A] for i in range(23)], lambda i, j: (i * .18, j / 22 * 3))
    inward = lambda p: p - C[int(np.argmin([np.linalg.norm(p - c) for c in C]))]
    for a in np.linspace(-PI / 2 - .78, -PI / 2 + .78, 9): belly.tube([body(i, a, -.25) for i in np.linspace(5, 21.6, 15)], [1.35 * q for q in np.r_[.3, np.ones(13), .5]], 6, up=(1, 0, 0))  # the loose folds of its throat
    for sd in (1, -1):
        B_ = lambda i, a, o=.15: body(i, a if sd > 0 else PI - a, o); vein(storm, [B_(i, a) for i, a in zig(((21.5, .5), (19.6, .95), (18.6, .38), (16.2, .9), (15, .3), (12.4, .85), (11.2, .25), (8.6, .75)))], inward, 1.0)
        vein(storm, [B_(i, a) for i, a in zig(((17, -.1), (15.4, .18), (14.4, -.2), (12.4, .12)))], inward, .5)
    eelhead(s, (0, 49.8, -134.5), 1.06)
    fin = s.m("Fin", "finskin", 60, FIN)
    def crest(path, out, tall, seed, every=3):  # a low torn fin that stands on a line of her back, seen from both sides
        r = np.random.default_rng(seed); cut = np.convolve(ragged(len(path), r, .62), (.25, .5, .25), 'same'); g = [[p - o * .8, p + o * t * (1 - c) * .55, p + o * t * (1 - c)] for p, o, t, c in zip(path, out, tall, cut)]
        for sd in (1, -1): n0 = len(fin.f); fin.quadgrid([[p + V(sd * .12, 0, 0) for p in q] for q in g], lambda i, j: (i * .09, .15 + j * .4)); fin.facing(n0, lambda p, sd=sd: (sd, 0, 0))
        for p, o, t, c in list(zip(path, out, tall, cut))[::every]: h.tube([p - o * .6, p + o * t * .5, p + o * t * (1.06 - c * .3)], [.6, .38, .05], 5, up=(1, 0, 0))
    I = np.linspace(7.5, 21.5, 29); crest([body(i, PI / 2) for i in I], [(lambda d: d / np.linalg.norm(d))(body(i, PI / 2, 1) - body(i, PI / 2) + V(0, 0, .5)) for i in I], [5.6 * math.sin(PI * (i + 1) / 31) ** .6 + .6 for i in range(29)], 5)
    # her flanks: gills behind the neck, hides sewn edge to edge, folds of the belly at the waterline, the line of light
    for sd in (1, -1):
        P = lambda a, u, o=.0: s.at(a, u, sd, o)[0]; off = lambda p, sd=sd: (sd, 0, 0)
        for i, z in enumerate((-.86, -.805, -.75, -.695, -.64)):
            u = np.linspace(.50 + .012 * i, .86 - .015 * i, 9); w = [.0125 * math.sin(PI * (q + .03) / 1.06) ** .7 for q in np.linspace(0, 1, 9)]; lean = lambda q: z + .035 * (q - .68) ** 2 * 9
            g = [[P(lean(q) + e * v, q, .16 + .2 * (e == 0)) for e in (-1, 0, 1)] for q, v in zip(u, w)]; n0 = len(dark.f); dark.quadgrid(g, lambda i, j: (i * .1, j * .1)); dark.facing(n0, off)
            for e, r in ((1, .95), (-1, .6)): h.tube([P(lean(q) + e * v, q, .25) for q, v in zip(u, w)], [r * t for t in np.interp(np.linspace(0, 1, 9), [0, .5, 1], [.35, 1, .35])], 6, up=(0, 0, 1))
        for u, a0, a1, r in ((.455, -.80, .93, .95), (.49, -.72, .90, .85), (.522, -.60, .84, .75)): belly.tube([P(a, u + .006 * math.sin(a * 14), .1) for a in np.linspace(a0, a1, 24)], [r * q for q in np.r_[.2, .7, np.ones(20), .7, .2]], 5, .7, up=(0, 1, 0))
        for a in (-.47, -.20, .10, .30, .55, .79):  # sewn: a dark gap, and rope through both edges
            u = np.linspace(.44, .965, 15); way = [a + .010 * math.sin(q * 21 + a * 9) for q in u]; h.tube([P(b + .004, q, .1) for b, q in zip(way, u)], .5, 5, up=(0, 0, 1)); dark.tube([P(b, q, .12) for b, q in zip(way, u)], .26, 4, up=(0, 0, 1))
            for b, q in list(zip(way, u))[1:-1]: e = .018 + .006 * r0.random(); seam.tube([P(b - e, q - .008, -.1), P(b, q, .75), P(b + e, q + .012, -.1)], .20, 4, up=(0, 1, 0), cap=False)
        W = lambda Q, w=.8: vein(storm, [P(a, u, .30) for a, u in zig(Q)], lambda p: V(sd, .1, 0), w)
        W(((-.61, .86), (-.575, .70), (-.545, .79), (-.49, .62), (-.465, .84), (-.40, .71), (-.385, .77), (-.30, .60))); W(((-.49, .62), (-.44, .59), (-.425, .64), (-.38, .58)), .4)
        W(((-.27, .74), (-.215, .83), (-.20, .66), (-.13, .78), (-.115, .70), (-.02, .61), (.005, .81), (.05, .70))); W(((-.02, .61), (.03, .58), (.045, .64), (.10, .59)), .4)
        W(((.12, .80), (.15, .64), (.215, .73), (.225, .66), (.33, .60), (.35, .82), (.41, .72), (.47, .76))); W(((.58, .66), (.63, .82), (.66, .62), (.74, .74), (.75, .68), (.86, .62)))
        # shell on her where the sea has had her longest
        for _ in range(46):
            a, u = r0.uniform(-.9, .9), .40 + .13 * r0.random() ** 1.6; p, R = s.at(a, u, sd, 0); r = .35 + .55 * r0.random(); s.m("Shells", "oldbone", 30, (.60, .62, .58)).loft([[p + R @ V(o * r, r * f * math.cos(t), r * f * math.sin(t)) for t in np.linspace(0, 2 * PI, 7)[:-1]] for o, f in ((-.2, 1), (.75, .5))])
    # the arms: five to a side, root in the hull, elbow out, forearm up and back, the hand hanging over in long hooks
    for sd in (1, -1):
        arms = []
        for n, (z, el, wr, k) in enumerate(((-55.5, (31, 58, -56), (35, 88, -34), .86), (-23.7, (38, 72, -24), (42, 113, 4), 1.0), (2.6, (40, 76, 6), (44, 120, 38), 1.05), (40.5, (37, 68, 48), (40, 100, 82), .95), (80, (27, 54, 92), (29, 72, 118), .70))):
            x = s.inside(z, 20); el, wr = V(sd * el[0], *el[1:]), V(sd * wr[0], *wr[1:]); foot = V(sd * (x - 1.5), 13 if n < 4 else 24, z); F = bez([foot, V(sd * (x + 3.5), 27 if n < 4 else 36, z - 2), el, wr], 19)
            h.tube(F, [k * q for q in np.interp(np.linspace(0, 1, 19), [0, .1, .28, .55, .65, .74, .94, 1], [5.6, 5.0, 3.3, 2.7, 3.5, 2.5, 1.9, 2.5])], 9, up=(0, 0, 1), s=.05); arms.append((F, k))
            h.tube([el - V(0, 1, 2) * k, el + V(sd * 1.5, 1.5, -5) * k, el + V(sd * 2, 5, -9) * k], [1.7 * k, 1.1 * k, .05], 6, up=(1, 0, 0))  # the point of the elbow
            d = wr - F[-3]; d /= np.linalg.norm(d)
            for i, (a, l) in enumerate(((-.9, 15), (-.3, 21), (.35, 24), (1.0, 19))):  # the hand
                o = V(sd * (.25 + .30 * i), .10, .75 - .32 * i); o /= np.linalg.norm(o); knee = wr + (d * .55 + o * .7 + V(0, .15, 0)) * l * .50 * k; tip = knee + (o * .75 + V(0, -.72, 0)) * l * .62 * k; Q = bez([wr - d * k, knee, (knee + tip) / 2 + (o * .9 + V(0, .6, 0)) * 2 * k, tip], 10)
                h.tube(Q[:8], [k * q for q in (1.5, 1.2, 1.0, 1.25, .95, .8, .7, .62)], 6, up=(1, 0, .2)); bone.tube(Q[6:], [k * q for q in (.74, .6, .36, .04)], 5, up=(1, 0, .2))
            vein(storm, [F[int(i)] * (1 - i % 1) + F[min(int(i) + 1, 18)] * (i % 1) + V(sd * 3.3 * k * (1 - .035 * i), 0, -.9 * k * b) for i, b in zig(((3.5, 1), (5, -1), (6.2, 1), (7.8, -1), (9, .8)))], lambda p: V(sd, 0, 0), .42)
            # where it goes into her: lashed with rope and two straps of iron, like a mast in its partners
            for f in (2, 3): t = F[f + 1] - F[f]; ir.tube([F[f], F[f] + t * .22], k * (5.15 - .55 * (f - 2)), 9, up=(0, 0, 1), cap=False)
            for q in np.linspace(.05, .8, 5): t = F[4] - F[3]; seam.tube([F[3] + t * (.3 + q * .7), F[3] + t * (.36 + q * .7)], k * (4.3 - .75 * q), 9, up=(0, 0, 1), cap=False)
            if n in (1, 2, 3): s.line(F[12], (sd * (x - 1.5), 24, z + 17), .22); s.line(wr, (sd * (x - 1.5), 24, z + 21), .2)
        for n in range(4):
            (P0, k0), (P1, k1) = arms[n], arms[n + 1]; lo = np.linspace(.20, 1, 11); at = lambda P, t: P[int(min(t * 18, 17.999))] * (1 - min(t * 18, 17.999) % 1) + P[int(min(t * 18, 17.999)) + 1] * (min(t * 18, 17.999) % 1); r = np.random.default_rng(300 + n + 10 * (sd > 0)); M = 15; cut = ragged(M, r, .17)
            out = np.cross(P1[10] - P0[10], V(0, 1, 0)); out /= np.linalg.norm(out); out = out if out[0] * sd > 0 else -out; g = []
            for t in lo:
                row = []
                for j, u in enumerate(np.linspace(0, 1, M)):
                    v = .20 + (t - .20) * (1 - .17 * math.sin(PI * u) - 1.15 * cut[j] * ((t - .2) / .8) ** 5); a, b = at(P0, v), at(P1, v); row.append(a * (1 - u) + b * u + out * 5.0 * math.sin(PI * u) * math.sin(PI * min(1, (t - .1) * .95)) - V(0, 3.0 * math.sin(PI * u) * (1 - t), 0))
                g.append(row)
            m = s.cloth("SailWing%s%d" % ("SP"[sd < 0], n + 1), FIN, "finskin"); m.quadgrid(g, lambda x, y_: (y_ / (M - 1), x / 10 * .98 + .01)); side = g[5][-1] - g[5][0]
            s.sails.append(dict(name=m.name, head=(g[0][0], g[-1][0]), opens=((.45, .85), (.2, .65), (0, .45), (.70, 1))[n], falls=False, tint=FIN, tex="finskin", drop=float(np.linalg.norm(side)) * .9, belly=out * 8, grid=(11, M), path=[q[0] for q in g], side=side / np.linalg.norm(side)))
        s.anchor(-.60, 2.2, sd, .60, .3)
        for a_ in (-.34, .2, .55): s.fender(a_, 1.4, 5, sd, .62)
        s.stairs(sd * 13, 15, 28, 28, 12, 5); s.stairs(sd * 11, 15, 25, -50, -10, 5); s.balusters([(sd * 10.2, 28, 40.6), (sd * 10.2, 15, 28.4)], 3, 1.8, oak, .2)
    # one mast of timber on her middle line, and from it three spines laid back with the tall fin between them: edge on to whoever steers
    with s.falling():
        was, s._over = s._over, {**s._over, "Iron": "MastIronMain"}; M = s.mast(-46, 15, 122, 3.0, .02, bands=8, breaks=13); s._over = was; sp = s.m("SpinesMain", "eelskin", 60, EEL); S_ = []
        for y, l, r in ((56, 27, 1.5), (88, 40, 1.7), (118, 37, 1.4)):
            a = M(y); Q = bez([a, a + V(0, .42 * l, .45 * l), a + V(0, .72 * l, l), a + V(0, .74 * l, 1.26 * l)], 11); sp.tube(Q, list(np.linspace(r, .12, 11)), 7, up=(1, 0, 0)); S_.append(Q)
            for e in (-1.2, 0, 1.2): s.rope.loft([ring(a + V(0, e + q, 0), 3.0 * (1 - .62 * (y - 15) / 122) + .35, 8) for q in (-.35, .35)], capends=False)
        for n, (P0, P1) in enumerate(zip(S_[:-1], S_[1:])):
            cut = ragged(13, np.random.default_rng(70 + n), .2); g = [[(lambda v: (lambda a, b: a * (1 - u) + b * u + V(4.0 * math.sin(PI * u) * math.sin(PI * min(1, t + .1)), 0, 0))(P0[int(v)] * (1 - v % 1) + P0[min(int(v) + 1, 10)] * (v % 1), P1[int(v)] * (1 - v % 1) + P1[min(int(v) + 1, 10)] * (v % 1)))(max(0, t * 9.6 * (1 - .20 * math.sin(PI * u) - cut[j] * t ** 5))) for j, u in enumerate(np.linspace(0, 1, 13))] for t in np.linspace(.04, 1, 9)]
            m = s.cloth("SailFore%d" % n, FIN, "finskin"); m.quadgrid(g, lambda x, y_: (y_ / 12, x / 8 * .98 + .01)); side = g[4][-1] - g[4][0]
            s.sails.append(dict(name=m.name, head=(g[0][0], g[-1][0]), opens=((.1, .5), (.4, .8))[n], falls=True, tint=FIN, tex="finskin", drop=float(np.linalg.norm(side)) * .9, belly=V(7, 0, 0), grid=(9, 13), path=[q[0] for q in g], side=side / np.linalg.norm(side)))
        s.shrouds(M, 78, -44, 6, 2.6, r=.2, steps=22); s.line(M(134), (0, 58, -117), .22); [s.line(M(134), (sd * 17, 33, 22), .22) for sd in (1, -1)]; s.line(M(80), (0, 28, -68), .2)
        s.m("Masts", "wood_hull", 40).loft([ring(M(76) + V(0, dy, 0), r, 10) for dy, r in ((-.8, 3.2), (.2, 4.6), (3.8, 5), (3.8, 4.5), (.6, 3.8))])
        s.sheet("SailJib", [M(112) + V(0, 0, -6), M(110), (0, 42, -66), (0, 54, -108)], (7, 0, 0), FIN, tex="finskin", opens=(.3, .7), cols=12, bow=(0, -4, -5, -3))
    # aft: the hunters' hall, over it the lookout's house
    s.house(0, 84, 24, 26, 28, 9, .42, "wood_hull", ridge="x", eave=1.6); s.house(0, 90, 12, 12, 39, 7, .6, "wood_hull", ridge="x", eave=1.2)
    for sd in (1, -1): [s.wood.tube([(sd * x, 29, 70.6), (sd * x, 36.6, 70.4)], .5, 6, up=(0, 0, 1)) for x in (4.2, 11.6)]
    # the tail: out of her stern just over the sea, back behind her and up again, a torn ribbon all along it, her light at its end
    T = bez([(0, 17, 92), (0, 18, 112), (0, 17, 130), (0, 24, 152), (0, 46, 169), (0, 74, 173), (0, 96, 163), (0, 101, 150)], 31); TR = np.interp(np.linspace(0, 1, 31), [0, .2, .45, .7, .9, 1], [8.6, 7.4, 5.4, 3.3, 1.5, .25])
    h.shell([[T[i] + (V(1, 0, 0) * math.cos(a) * .8 + (lambda t: np.cross(V(1, 0, 0), t / np.linalg.norm(t)))(T[min(i + 1, 30)] - T[max(i - 1, 0)]) * math.sin(a) * 1.15) * TR[i] * (1 + .04 * math.sin(i * 2.3 + a * 3)) for a in np.linspace(0, 2 * PI, 15)[:-1]] for i in range(31)], lambda i, j: (i * .16, j / 14 * 2), lambda r: [(.5, .5)] * 14)
    nrm = [(lambda t: V(0, -t[2], t[1]) / np.linalg.norm(t))(T[min(i + 1, 30)] - T[max(i - 1, 0)]) for i in range(31)]  # away from the curl: aft and below
    half = lambda L_: [L_[i // 2] if i % 2 == 0 else (L_[i // 2] + L_[i // 2 + 1]) / 2 for i in range(2 * len(L_) - 1)]
    PT, NT, RT = half(T), half(nrm), half(list(TR))
    crest([p + n * r * .9 for p, n, r in zip(PT[16:], NT[16:], RT[16:])], NT[16:], [13 * math.sin(PI * min(1, (i + 2) / 44)) ** .5 for i in range(45)], 8, 6); crest([p - n * r * .9 for p, n, r in zip(PT[10:54], NT[10:54], RT[10:54])], [-n for n in NT[10:54]], [7.5 * math.sin(PI * (i + 1) / 45) ** .6 for i in range(44)], 9, 7)
    for sd in (1, -1): vein(storm, [T[int(i)] * (1 - i % 1) + T[min(int(i) + 1, 30)] * (i % 1) + V(sd * (TR[int(i)] * .8 + .25), b * TR[int(i)] * .45, 0) for i, b in zig(((7, 1), (8.6, -.6), (10, .9), (11.8, -.7), (13, .8), (15, -.6), (16.4, .7), (18.2, -.5), (19.6, .5)))], lambda p: V(sd, 0, 0), .8)
    s.lantern(0, 84, 152, 3.0); s.line((0, 100, 151), (0, 94, 152), .3, mesh=ir)
    for sd in (1, -1):
        for z in np.linspace(-50, 34, 9):
            if abs(z - 2) > 9: s.bow((sd * 20.6, 18.4, z), -sd * PI / 2, .95, oak)
        s.wood.tube([(sd * 9, 25, -72), (sd * 9, 29.4, -72)], [1.4, 1.0], 7, up=(0, 0, 1)); s.bow((sd * 9, 30.2, -73), 0, 1.6, oak); s.lantern(sd * 15, 41, 110, 1.9, (sd * 14, 39, 104))
        s.bow((sd * 17.4, 38.4, 52), -sd * PI / 2, .6, oak)
        # a hunting boat under its davits on either quarter
        c = V(sd * 25.4, 30, 66); boat(s, c, 10.5, 2.9, oak)
        for z in (59.6, 72.4): fr.tube(bez([(sd * 17.6, 33, z), (sd * 19, 41.6, z), (sd * 23, 43.4, z), (sd * 25.4, 41.4, z)], 8), [1.0, 1.0, .95, .9, .8, .7, .6, .4], 6, up=(0, 0, 1)); s.line((sd * 25.4, 41.4, z), c + V(0, 2.4, z - 66), .16); s.line((sd * 25.4, 41.4, z), c + V(sd * 1.6, 3.2, z - 66), .1)
    # the flensing deck: three pots in one hearth under a beam, casks, harpoons in their racks
    b, h_ = bone, V(0, 15, 18); s.m("Hearth", "paintpale", 25, (.50, .40, .36)).box(h_ + V(0, 2.4, 0), (15, 4.8, 6.4)); [s.glow.box(h_ + V(x, 1.7, -3.25), (2.6, 1.6, .2)) for x in (-4.8, 0, 4.8)]
    for x in (-4.8, 0, 4.8): ir.loft([ring(h_ + V(x, 4.8 + q, 0), r, 11) for q, r in ((-.6, 1.2), (.7, 1.95), (1.9, 2.1), (1.9, 1.8), (1.1, 1.6))]); s.m("Oil", "painttar", 40, (.7, .35, .3)).loft([ring(h_ + V(x, 6.1, 0), 1.66, 11), ring(h_ + V(x, 6.16, 0), 1.6, 11)])
    for x in (-7.6, 7.6): ir.tube([h_ + V(x, 0, 2.2), h_ + V(x, 12.4, 2.4)], .8, 7, up=(1, 0, 0)); ir.loft([ring(h_ + V(x, q, 2.4), r, 7) for q, r in ((12.2, 1.4), (13, 1.4), (13.8, .3))])
    for i, p in enumerate(((-12, 16.5, 12), (-14.4, 16.5, 13), (-13, 19.2, 12.6), (12, 16.5, 12), (14.2, 16.5, 13.4), (-15, 16.5, -20), (-15, 16.5, -17), (15, 16.5, -28), (12.6, 16.5, -54), (-12.6, 16.5, -54), (0, 29.5, 68))): s.barrel(p, 1.3, 3.0)
    for sd in (1, -1):
        for i in range(6): q = V(sd * (3.4 + i * 1.1), 15.2, -58.4); s.wood.tube([q, q + V(0, 12, -.8)], .18, 4, up=(0, 0, 1)); b.loft([[q + V(x * w, yy, -.8) for x in (-1, 1)] + [q + V(0, yy, -.8 + w * .5)] for yy, w in ((11.8, .2), (12.8, .75), (15.0, .03))])
        fr.box((sd * 6.2, 20, -58.9), (7.4, .7, .7))
    s.balusters([(-9, 28, 40.8), (9, 28, 40.8)], 3.2, 1.7, oak, .24); s.balusters([(-8, 25, -60.6), (8, 25, -60.6)], 3.0, 1.7, oak, .24)
    s.hatch(-34, 15, 12, 12); s.hatch(-6, 15, 10, 8); s.coil((6, 15.1, -24), 1.8, 4, .22); s.coil((-5, 25.1, -66), 1.8, 4, .22)
    s.wheel(46, 28, 1.4, oak); s.rudder(9, 1.8); s.windows(34, 5, 3.0, 4.4, tilt=.25); s.places["lamp"] = (0, 89, 152)
    own = ("Hide", "eelskin", EEL); cl = lambda p: V(*p); s.solids = [((0, 32.5, 84), (24, 9, 26)), ((0, 42.5, 90), (12, 7, 12)), ((0, 54, -147), (17, 11, 32), own), ((0, 52, -166), (10, 7, 14), own)]
    s.beams = [(C[6], C[12], 11, own), (C[12], C[17], 10, own), (C[17], C[22], 9, own), (V(0, 44, -138), V(0, 27, -158), 5.5, own), (T[5], T[12], 6, own), (T[12], T[19], 4, own), (T[19], T[28], 2.2, own)] + [(V(sd * x, 15, z), V(sd * e[0], *e[1:]), 3.4, own) for sd in (1, -1) for x, z, e in ((20, -55, (31, 58, -56)), (21, -23, (38, 72, -24)), (21, 3, (40, 76, 6)), (20, 40, (37, 68, 48)))] + [(V(sd * a[0], *a[1:]), V(sd * e[0], *e[1:]), 2.6, own) for sd in (1, -1) for a, e in (((31, 58, -56), (35, 88, -34)), ((38, 72, -24), (42, 113, 4)), ((40, 76, 6), (44, 120, 38)), ((37, 68, 48), (40, 100, 82)))]
    return s


# ==================================================================== the ladder
# id: class, name, home, trade, what she costs you, crew from-to, how much larger she is built than she was drawn
FLEET = {
    "skiff": (1, "Harbour skiff", "every harbour", "Lobster pots, going ashore", "Two oars and your own arms", (1, 2), 1.35),
    "coaster": (1, "Orchard coaster", "Orchard harbours", "Fishing with a net boom", "Only the shelf is safe for her", (1, 3), 1.35),
    "bellboat": (1, "Bell tender", "Siren's End road", "Diving, with a bell on three legs", "Slow, and she must lie still to work", (2, 4), 1.35),
    "cutter": (2, "Storm cutter", "StormWall", "Scouting, the fastest small ship", "Thin planks, one bow", (2, 5), 1.35),
    "lifter": (2, "Twin-hulled lifter", "Breaker's yards", "Salvage: lifts wrecks between her hulls", "Turns like a barn", (3, 7), 1.35),
    "cog": (2, "Orchard cog", "Orchard harbours", "Cargo, the largest hold for her size", "Slow, poor against the wind", (3, 7), 1.35),
    "longship": (2, "Dalbry longship", "Dalbry, Beleth", "Raids and rivers: thirty oars, any beach", "Low sides, wet in a storm", (4, 12), 1.35),
    "whiteoak": (3, "Onsrun white-oak", "Onsrun, Beleth", "Rough water that breaks other ships", "Needs a harbour, no more beaches", (6, 14), 1.3),
    "ironside": (3, "Ashen ironside", "AshenFell", "Ramming, under a roof of plates", "Heavy: she needs a long run", (8, 18), 1.3),
    "jaeger": (3, "Jaeger", "Siren's End", "Hunting whales, drakes and lesser kraken", "Bone must be hunted before it is built", (8, 20), 1.3),
    "bulwark": (4, "Sovereign's bulwark", "StormWall", "Holds the line: a town wall with a keep, under sail", "Wide turns, deep channels only", (14, 30), 1.55),
    "drakewing": (4, "Drakewing", "Siren's End", "The great hunter, grown over a beast of the deep", "Fast, but her fins tear", (14, 30), 1.3),
    "ghostwood": (5, "Ghostwood ship", "AshenFell", "Crosses the deep unseen: she never touches the sea", "No keel to hold her: she slides in every turn", (18, 40), 1.25),
    "titan": (5, "Titan", "Siren's End", "Raised from the leviathan you killed yourself", "A town to feed, and few harbours deep enough", (24, 60), 1.25),
}


def build(id):
    import titans
    return globals().get(id, getattr(titans, id, None))().grow(FLEET[id][6])
