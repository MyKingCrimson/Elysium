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
    s.places["lamp"] = (0, 3.7, 8.3)
    s.lantern(0, 2.9, 8.3, .32, (0, 2.3, 8.2))
    return s


def coaster():
    """Orchard fishing boat: one tan lug sail, the net hung from its boom to dry."""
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
        s.sheet("SailLug", [(.5, 20.6, -8.2), (.5, 27.8, 5.8), (.8, 6.6, 9.4), (.5, 5.6, -7.6)], (2.4, 0, 0), tex="orchardsail", bow=(0, .6, .6, 0), opens=(.1, .95))
        s.shrouds(a, 20, -3.4, 2, 1.8, r=.08, steps=0)
        s.line(a(27), (0, 6.6, -15.2), .08)
        s.line((.7, 6.4, 9.3), (2.2, 3.4, 12.4), .07)  # the sheet that holds the sail
    s.mast(10.4, 1.4, 16, .3, .05, bands=2, mesh=s.m("MastMizzen", "wood_hull", 40))
    miz = s.m("MastMizzen", "wood_hull", 40)
    s.sheet("SailMizzen", [(0, 16.4, 11.4), (0, 14.4, 15.2), (0, 6.2, 18.4), (0, 5.6, 11.2)], (1.1, 0, 0), (1, .94, .80), tex="canvas", opens=(0, .34))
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
    for p, q in (((-3.0, 1.4, 4.4), .95), ((-3.2, 1.4, 6.4), .85), ((1.0, 2.9, -10.9), .7)):  # baskets of apples and fish
        s.m("Baskets", "rope", 40, (1, .90, .66)).loft([ring(V(*p) + V(0, h * q, 0), q * r, 10) for h, r in ((0, .72), (.5, .96), (1.1, 1.0), (1.2, 1.08), (1.2, .9), (.9, .86))], capends=False)
        s.m("Apples", "paintpale", 40, (.80, .50, .22)).loft([ring(V(*p) + V(0, h * q, 0), q * r, 7) for h, r in ((.9, .86), (1.15, .6), (1.32, .2))])
    for p in ((3.3, 1.4, 4.6), (3.0, 1.4, 7.0)): s.crate(p, 1.6, .3)
    s.barrel((3.1, 2.4, 9.4), .8, 1.9)
    s.bow((0, 6.2, -12.7), 0, .36, s.m("RibBow", "wood_deck", 40)); s.wood.tube([(0, 2.9, -12.4), (0, 6.1, -12.5)], [.26, .18], 6, up=(0, 0, 1))
    s.rudder(1.7, .35)
    post = s.hp(1, 1)
    with s.turning("Tiller", (0, 4.6, post[2])): s.wood.tube([(0, 4.6, post[2] + .2), (0, 4.7, 14.8), (0, 5.0, 12.6)], [.2, .17, .11], 6, up=(1, 0, 0))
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
    s.places["tiller"] = (0, 3.7, post[2]); s.places["lamp"] = (5.8, 6.9, 14)
    s.lantern(5.8, 5.6, 14, .7, (5.8, 3.4, 14))
    return s


# ==================================================================== Class II: small ships, each with one trade.
def cutter():
    """StormWall's pilot cutter: scouting. Low, narrow, one enormous sail, a copper rod that takes the lightning."""
    s = Ship("cutter", L=25, B=6.6, D=3.6, R=4.2, sf=2.6, sa=1.6, ea=1.9, eb=.95, rb=.36, stem=((0, -3), (.35, 0), (1, 1.0)), stern=((0, 0), (1, 5.5)), kup=(3.5, 3.5), fine=(1.6, 2.2))
    s.hull(8, .15, ((.74, .26), (.985, .3)), 21, paint="paintpale")
    s.m("Copper", "copper", 25, VERDIGRIS)
    for side in (1, -1):  # copper on her bottom, green with age
        g = [[(side * (s.hp(q, u)[0] + .22), *s.hp(q, u)[1:]) for q in np.linspace(-.97, .97, 20)] for u in np.linspace(.04, .52, 5)]
        n0 = len(s.meshes["Copper"].f); s.meshes["Copper"].quadgrid(g, lambda i, j: (j * .3, i * .3)); s.meshes["Copper"].facing(n0, lambda p: (side, 0, 0))
    s.deck(-22, 27, 2.6, 10, .4)
    s.house(0, 4, 4.4, 9, 2.6, 2.8, .3, "copper", eave=.4, lit=(1, 1, 0, 0))
    a = s.mast(-5, 2.6, 60, .85, .045, bands=5)
    rod = s.m("CopperRod", "copper", 40, (.62, .72, .62)); rod.tube([a(61), a(68), a(74)], [.22, .16, .03], 5, up=(1, 0, 0))
    for y in (64, 67): rod.loft([ring(a(y), .75, 8), ring(a(y + .5), .9, 8), ring(a(y + 1), .1, 8)])
    s.line(a(61) + V(0, 0, .6), (.9, 3, -3.4), .09, mesh=rod)
    bs = [(0, 6, -21), (0, 9.4, -36), (0, 12.4, -50)]
    s.m("Masts", "wood_hull").tube(bs, [.55, .5, .22], 7, up=(1, 0, 0))
    s.spar((0, 7.6, -4.6), (0, 10.2, 33), .42); s.spar(a(43) + V(0, 0, 1), (0, 60, 18), .36)
    s.sheet("SailMain", [a(43) + V(0, .4, 1.0), (0, 60, 17.6), (0, 10.8, 32.4), (0, 8.4, -3.6)], (4.6, 0, 0), CREAM, 10, 10, bow=(0, .8, 1.2, 0))
    s.sheet("SailTop", [a(61), a(61) + V(0, -.4, .6), (0, 60.6, 17.2), a(44.4) + V(0, 0, 1)], (1.8, 0, 0), CREAM)
    s.sheet("SailStay", [a(44), a(44) + V(0, -.3, .3), (0, 8.4, -7.6), (0, 7.4, -23)], (2.4, 0, 0), CREAM)
    s.sheet("SailJib", [a(50) + V(0, 0, -.5), a(50) + V(0, -.3, 0), (0, 12.6, -14), (0, 11.4, -46)], (3.0, 0, 0), CREAM)
    s.shrouds(a, 43, -4.4, 3, 1.7, r=.1)
    for q, y in ((-49.5, 60), (-36, 50), (-24, 44)): s.line((0, float(np.interp(-q, [21, 36, 50], [6, 9.4, 12.4])), q), a(y), .09)
    s.line((0, 60, 17.6), a(60), .07)
    s.wheel(20, 2.6, .8); s.rudder(2.6, .4); s.lantern(0, 8.4, 29, .8, (0, 6, 27.4))
    s.bow((0, 6.8, -15), 0, .75)
    return s


def lifter():
    """Salvage: two slim hulls and the space between them, a gantry with a great drum, and what the sea gave back."""
    s = Ship("lifter", L=31, B=4.6, D=2.8, R=5.2, sf=2.0, sa=1.2, ea=2.6, eb=.75, double=True, ra=2.8, rb=.75, stem=((0, 0), (1, 2.2)), stern=((0, 0), (1, 1.6)), kup=(3, 2.6), fine=(1.2, 1.2))
    s.hull(7, .16, ((.72, .28), (.98, .34)), 17, paint="paintpale")
    s.deck(-27, 27, 4.2, 8, .35)
    for m in s.meshes.values():  # one hull, twice
        n = len(m.v)
        if not n: continue
        v, f, uv = list(m.v), list(m.f), list(m.uv)
        m.v = [p + V(-12, 0, 0) for p in v] + [p + V(12, 0, 0) for p in v]; m.f = f + [[i + n for i in q] for q in f]; m.uv = uv + uv
    w, d = s.wood, s.planks
    for z in (-19, -17, 15, 17, 24): w.box((0, 6.0, z), (30, 1.2, 1.5))
    d.box((0, 6.9, -18), (27, .5, 10)); d.box((0, 6.9, 19.5), (27, .5, 13))
    s.balusters([(-13.4, 7, -23), (13.4, 7, -23)], 2.6)
    # the gantry: two A-frames and the beam between, blocks and a lifting drum
    for z in (-12.5, 12.5):
        for sd in (1, -1): s.spar((sd * 15.4, 6, z), (sd * 2.6, 35, z * .55), .85)
        w.tube([(-9.2, 20.4, z * .78), (9.2, 20.4, z * .78)], .5, 6)
    w.box((0, 35.2, 0), (4.6, 1.8, 19)); w.box((0, 37, 0), (2.4, 1.6, 12))
    for z in (-3, 3):
        s.iron.tube([(-1.2, 32.8, z), (1.2, 32.8, z)], 1.7, 10)
        for x in (-.7, .7): s.line((x, 32, z), (x * 2.6, 14.6, z * 1.3), .16)
    w.tube([(-6, 10, 19), (6, 10, 19)], 1.7, 10); s.rope.tube([(-4.4, 10, 19), (4.4, 10, 19)], 2.3, 10)
    for sd in (1, -1):
        w.box((sd * 6.4, 9, 19), (.8, 4.8, 3)); s.line((sd * 1.2, 11.5, 18), (sd * .8, 34, 3), .14)
        for a in np.arange(0, 6, PI / 3): s.iron.tube([V(sd * 7.2, 10, 19), V(sd * 7.2, 10 + 3.2 * math.sin(a), 19 + 3.2 * math.cos(a))], .16, 4)
    # the catch: the broken bow of an old wreck, slung between the hulls
    q = [(-6, 0, 8.6), (-2, 2.4, 8.0), (3, 4.4, 6), (7, 2.6, 3)]
    g = []
    for z, r, h in q: g.append([V(r * math.sin(a), 9.4 - h * .55 - (1 + math.cos(a)) * h * .55 + 1.5, z) for a in np.linspace(-1.9, 1.9, 9)])
    wreck = s.m("Wreck", "wood_hull", 25, (.55, .66, .62)); wreck.quadgrid(g, lambda i, j: (i * .4, j * .25)); wreck.quadgrid(g[::-1], lambda i, j: (i * .4, j * .25))
    wreck.tube([(0, 0, -6.6), (0, 6, -7.6), (0, 14, -10)], [.7, .7, .3], 5, up=(1, 0, 0))
    for z in (-2.6, 3.4): s.iron.tube([V(5.0 * math.sin(a), 6.6 - 6.4 * math.cos(a), z) for a in np.linspace(-2.1, 2.1, 11)], .16, 4, up=(0, 0, 1))
    # she sails with two leaning masts, one in each hull
    for sd, z in ((-1, -14), (1, -14)):
        a = s.mast(z - 6, 5, 43, .6, .02, x=sd * 14, bands=4, xrake=-sd * .02)
        c = a(45)
        s.spar(c + V(0, -14, -9), c + V(0, 3, 10), .34)
        s.sheet("Sail" + ("Port" if sd < 0 else "Starboard"), [c + V(0, -14, -8.6), c + V(0, 2.6, 9.6), c + V(0, -27, 16), c + V(0, -30, -6)], (2.6, 0, 0), OCHRE, bow=(0, 1, 1, 0))
        s.line(a(47), (sd * 12, 7, -33), .1)
        for k in (0, 1): s.line(a(40), (sd * (16.4 if k else 8), 6, z - 3 + 3 * k), .1)
    s.house(-10.4, 22.6, 5.6, 6, 7.1, 5, .5, lit=(1, 1, 1, 0), chimney=True)
    s.wheel(27.4, 7.1, .8); s.lantern(12, 11, 26, .8, (12, 7, 26)); s.lantern(-12, 11, -26, .8, (-12, 7, -26))
    return s


def cog():
    """Orchard cog: cargo. Round as a barrel, straight stem, one broad sail, a wooden fort at each end."""
    s = Ship("cog", L=29, B=12.4, D=5.4, R=9.2, sf=4.6, sa=4.0, ea=2.7, eb=.62, double=True, ra=2.9, rb=.62, stem=((0, 0), (1, 9)), stern=((0, 0), (1, 4)), kup=(4, 4), ub=.62, bq=.55, fine=(.9, .9))
    s.hull(9, .3, ((.62, .55), (.985, .55)), 21, paint="paintpale", band=(6,))
    s.deck(-27, 28, 6.4, 10, .7)
    for z in (-14, -4, 6, 16): s.wood.tube([(-s.inside(z, 8) - 1.4, 8, z), (s.inside(z, 8) + 1.4, 8, z)], .62, 4, twist=PI / 4)  # beam ends through the planking
    for z0, z1, y, w in ((-40, -25, 17.4, 5.4), (15, 34, 18.4, 8.0)):  # the two forts, standing on posts
        s.planks.box((0, y, (z0 + z1) / 2), (2 * w, .6, z1 - z0))
        for x in (-w, w):
            for z in np.linspace(z0, z1, 4): s.wood.box((x, y + 1.8, z), (.7, 4.4, .7)); s.wood.box((x * .86, y - 3.4, z * .97), (.6, 7, .6))
            s.wood.box((x, y + 2.2, (z0 + z1) / 2), (.4, 2.4, z1 - z0)); s.wood.box((x, y + 4.0, (z0 + z1) / 2), (.7, .5, z1 - z0 + .8))
        for z in (z0, z1): s.wood.box((0, y + 2.2, z), (2 * w, 2.4, .4)); s.wood.box((0, y + 4.0, z), (2 * w + .8, .5, .7))
    s.house(0, 24, 9, 9, 6.6, 7.6, .1, ridge="x", lit=(0, 0, 0, 1), eave=0)
    a = s.mast(-1, 6.4, 56, 1.35, .01, bands=7)
    s.square("SailMain", a, 56, 17.5, 19, 33, 7.5, CREAM); s.m("Stripe", "canvas", 60, (.36, .52, .34))
    nest = [ring(a(60) + V(0, dy, 0), r, 10) for dy, r in ((-.4, 2.0), (.2, 2.5), (3.0, 3.0), (3.0, 2.7), (.4, 2.2))]; s.wood.loft(nest)
    s.shrouds(a, 55, -1, 5, 2.2, r=.13); s.line(a(60), (0, 15, -36), .13); s.line(a(60), (0, 22, 33), .13)
    s.hatch(9, 6.4, 8, 6)
    for i, p in enumerate(((-8, 6.4, -8), (-5.4, 6.4, -9), (-7.4, 8.8, -8.4), (8, 6.4, 4), (7.6, 6.4, 7), (5, 6.4, -11), (7.8, 6.4, -10))): s.crate(p, 2.4, i * .7)
    for p in ((-8.6, 7.6, 12), (-8.6, 7.6, 14.4), (-6.4, 7.6, 13), (-8, 9.6, 13)): s.barrel(p, 1.0, 2.4)
    s.spar((0, 14, -4), (13, 27, 8), .4); s.line((13, 27, 8), (13, 16, 8), .12); s.crate((13, 13.2, 8), 3)  # the cargo boom at work
    s.spar((0, 14, -35), (0, 25, -50), .55); s.rudder(4, .8)
    s.wheel(31, 18.7, .85); s.lantern(7, 24, 35.6, 1.0, (7, 20.4, 34.4))
    return s


def longship():
    """Dalbry longship: shallow and quick, thirty oars, up any river and any beach."""
    s = Ship("longship", L=39, B=8.0, D=1.9, R=4.4, sf=4.2, sa=3.8, pf=3.4, pa=3.4, ea=2.3, eb=.95, double=True, ra=2.3, rb=.95, stem=((0, 0), (1, 3)), stern=((0, 0), (1, 3)), kup=(3.0, 3.0), ub=.66, bq=.8, fine=(.8, .8), kb=(.6, .6))
    s.hull(7, .2, ((.985, .3),), 25, paint="paintpale")
    s.deck(-34, 34, 1.6, 10, .4)
    for sg in (-1, 1):  # both ends rise; the bow carries a wolf's head, the stern curls
        P = bez([(0, -.4, sg * 33), (0, 6, sg * 40.5), (0, 13, sg * 43.4), (0, 20.5, sg * 43.2), (0, 23.4, sg * 40.4), (0, 21.8, sg * 38.2) if sg > 0 else (0, 24.6, sg * 43.4)], 17)
        s.wood.tube(P, list(np.interp(np.linspace(0, 1, 17), [0, .5, .85, 1], [1.1, 1.0, .75, .3 if sg > 0 else .9])), 6, 1.1, up=(1, 0, 0))
    h = V(0, 24.4, -43.6)
    s.wood.loft([[h + V(x * w, dy + y * t, -dz) for x, y in ((-1, -1), (-1, .5), (-.5, 1), (.5, 1), (1, .5), (1, -1))] for dz, dy, w, t in ((-2.2, -.4, 1.0, 1.3), (0, .2, 1.3, 1.6), (2.2, .1, 1.0, 1.2), (4.6, -.4, .6, .7), (6.2, -.5, .35, .4))])
    s.wood.loft([[h + V(x * w, dy + y * .35, -dz) for x, y in ((-1, -1), (-1, 1), (1, 1), (1, -1))] for dz, dy, w in ((.4, -1.7, .9), (3, -2.1, .6), (5.4, -2.0, .3))])
    for sd in (1, -1): s.wood.tube([h + V(sd * .9, 1.4, 1.2), h + V(sd * 1.1, 3.4, 2.4)], [.55, .05], 4, up=(1, 0, 0))
    zs = np.linspace(-25, 25, 15)
    s.oars(zs, 3.6, 13, .16, -.5, -2.4)
    sh = s.m("Shields", "wood_deck", 30, (.60, .62, .60)); sr = s.m("ShieldsB", "wood_deck", 30, (.36, .50, .52))
    for i, z in enumerate(zs[:-1] + 1.8):
        for sd in (1, -1):
            c = V(sd * (s.inside(z, 4.2) + .55), 4.6, z)
            (sh if i % 2 else sr).loft([ring(c + V(sd * d, 0, 0), r, 12, "x") for d, r in ((0, 1.6), (.2, 1.6), (.45, .5), (.75, .1))])
            s.planks.box((sd * 2.8, 2.4, z), (3.6, .25, 1.1))
    a = s.mast(1, 1.6, 45, .95, 0, bands=4)
    s.square("SailMain", a, 44, 15.5, 17, 28, 6, CREAM)
    s.shrouds(a, 43, 2, 3, 2.0, r=.11, steps=0); s.line(a(46), (0, 19, -43), .12); s.line(a(46), (0, 19, 43), .12)
    s.wood.tube([(4.4, 7, 33), (6.4, 1, 34.5), (6.6, -3, 35)], [.3, .3, .3], 5); s.wood.box((6.7, -2.4, 35.6), (.35, 4.6, 2.4)); s.wood.tube([(4.4, 6.8, 33), (1, 6.4, 32)], .16, 5)
    for p in ((-1.4, 2.7, -10), (1.2, 2.7, 10)): s.barrel(p)
    s.lantern(0, 19, 38.4, .8, (0, 23, 41.4))
    return s


# ==================================================================== Class III: ships. Decks above decks, a crew with ranks.
def whiteoak():
    """Onsrun: the ship for the volcanic coast. Frames outside her planking, a stem that curls like a fern, two masts."""
    s = Ship("whiteoak", L=50, B=15.5, D=7.6, R=13.5, sf=8.5, sa=5.5, ea=2.4, eb=.75, double=True, ra=2.6, rb=.66, stem=((0, 0), (1, 9)), stern=((0, 0), (1, 8)), kup=(9, 7), fine=(1.1, 1.0), ub=.6)
    s.m("Hull", "wood_hull", 25, (1.55, 1.50, 1.38))
    s.hull(11, .34, ((.52, .6), (.985, .7)), 25)
    s.deck(-24, 26, 9, 10, .9); s.deck(-46, -24, 15.4, 6, .9); s.deck(26, 46, 17, 6, 1.0)
    s.bulkhead(-24, 9, 15.4, 1); s.bulkhead(26, 9, 17, -1)
    for sd in (1, -1):
        for z in np.arange(-36, 41, 6):
            q = z / 50
            s.wood.tube([(sd * (s.hp(q, u)[0] + .5), s.hp(q, u)[1], s.hp(q, u)[2]) for u in np.linspace(.36, 1, 7)] + [(sd * (s.hp(q, 1)[0] + .3), s.rail(q) + 2.2, s.hp(q, 1)[2])], .62, 4, 1, up=(sd, 0, 0))
        s.stairs(sd * 8, 9, 17, 19, 7); s.stairs(sd * 7, 9, 15.4, -17.6, -6)
    for sg, k in ((-1, 1.0), (1, .8)):
        P = bez([(0, 4, sg * 51), (0, 20, sg * 60.5), (0, 35 * k + 3, sg * 65), (0, 46 * k + 2, sg * 62), (0, 48 * k, sg * 56), (0, 43 * k, sg * 53.6), (0, 40.4 * k, sg * 56.4), (0, 42.6 * k, sg * 58.4)], 30)
        s.wood.tube(P, list(np.interp(np.linspace(0, 1, 30), [0, .45, .8, 1], [2.3, 2.0, 1.2, .5])), 7, 1.2, up=(1, 0, 0))
        for i in range(3, 16, 2): s.wood.tube([P[i], P[i] + V(0, .6, sg * 2.4)], [.6, .1], 4, up=(1, 0, 0))
    s.house(0, 41, 13, 8, 17, 6.4, .6, ridge="z", lit=(1, 1, 1, 1), chimney=True)
    a, b = s.mast(-13, 9, 82, 2.0, .01), s.mast(18, 9, 68, 1.7, .03)
    ST = CREAM
    s.square("SailForeCourse", a, 58, 20, 22, 31, 8, ST); s.square("SailForeTop", a, 82, 14.5, 18.5, 21, 5.4, ST)
    s.square("SailMainCourse", b, 53, 17, 19, 24, 7, ST); s.square("SailMainTop", b, 71, 12, 16, 15, 4.4, ST)
    for at, z, y in ((a, -13, 60), (b, 18, 54)):
        s.shrouds(at, y, z + 1, 5, 2.2, r=.15, steps=16); s.wood.loft([ring(at(y) + V(0, dy, 0), r, 10) for dy, r in ((-.4, 2.4), (.2, 3.2), (3, 3.5), (3, 3.1), (.4, 2.6))])
    s.line(a(84), (0, 44, -62), .16); s.line(a(60), (0, 30, -62), .16); s.line(b(70), a(60), .14); s.line(b(72), (0, 36, 60), .15)
    s.hatch(1, 9, 8, 8); s.wheel(29, 17, 1.0)
    for i, z in enumerate(np.linspace(-16, 18, 5)):
        for sd in (1, -1): s.bow((sd * 12.6, 12.2, z), -sd * PI / 2, .85)
    s.bow((0, 19, -39), 0, 1.15); s.rudder(5.6, 1.1); s.lantern(0, 36, 63, 1.4, (0, 34, 58.6))
    return s


def ironside():
    """AshenFell: hardwood under volcano-tempered iron, a roof of plates against falling ash, a ram, sails like folded fans."""
    s = Ship("ironside", L=56, B=17, D=8.4, R=12, sf=1.5, sa=1.5, ea=2.8, eb=.66, double=True, ra=3.0, rb=.6, stem=((0, 14), (.4, 7), (1, -5)), stern=((0, 0), (1, -2)), kup=(3, 5), ub=.45, flare=-.34, fine=(.9, .9))
    s.hull(11, .26, ((.44, .8),), 25)
    ir = s.m("Plates", "iron", 18, (1.25, 1.12, 1.05))
    for sd in (1, -1):  # plates laid like slates along the side
        for row in range(4):
            u0 = .46 + row * .135
            for j in range(17):
                q0 = -.95 + (j + (row % 2) * .5) * .11
                if q0 > .9: continue
                g = [[(sd * (s.hp(q, u)[0] + o), *s.hp(q, u)[1:]) for q in np.linspace(q0, min(.97, q0 + .112), 3)] for u, o in ((u0, .75), (u0 + .15, .25))]
                n0 = len(ir.f); ir.quadgrid(g, lambda i, k: (k * .3, i * .3)); ir.facing(n0, lambda p: (sd, 0, 0))
                g = [[p for p in g[0]], [(p[0] - sd * .5, p[1], p[2]) for p in g[0]]]; n0 = len(ir.f); ir.quadgrid(g, lambda i, k: (k * .3, i * .1)); ir.facing(n0, lambda p: (0, -1, 0))
    # the ash roof: a long turtle back with ridge spikes and lit slits under its eaves
    Z = np.linspace(-46, 44, 13)
    wid = lambda z: max(1.0, s.inside(z, 11.8) - .4)
    hgt = lambda z: 9.5 * (1 - (abs(z + 1) / 50) ** 3.2)
    for k in range(5):
        for sd in (1, -1):
            f = lambda t: (math.cos(t * PI / 2), math.sin(t * PI / 2))
            g = [[(sd * wid(z) * f(t)[0], 12.4 + hgt(z) * f(t)[1] + o, z) for z in Z] for t, o in ((k / 5, .55), ((k + 1) / 5, 0))]
            n0 = len(ir.f); ir.quadgrid(g, lambda i, j: (j * .8, i * .5 + k * .2)); ir.facing(n0, lambda p: (sd, 1, 0))
    for z in np.linspace(-40, 38, 14): ir.tube([(0, 11.6 + hgt(z), z), (0, 16.4 + hgt(z), z + .8)], [.7, .05], 4, up=(1, 0, 0))
    for sd in (1, -1):
        for z in np.linspace(-32, 32, 9): s.glow.box((sd * (wid(z) * 1.0 + .25), 11.4, z), (.3, 1.2, 3.4)); s.bow((sd * (wid(z) + 1.6), 8.6, z + 3.4), -sd * PI / 2, .62)
    # ram: one forged beak
    ir.loft([[V(x * w, y0 + y * h, -z) for x, y in ((-1, 0), (-.6, .8), (0, 1), (.6, .8), (1, 0), (0, -1))] for z, y0, w, h in ((50, 1, 5.5, 8.5), (60, 0, 3.8, 6.0), (70, -.6, 2.0, 3.2), (82, -.4, .15, .2))])
    s.planks.box((0, 19.6, 40), (15, .8, 17)); s.balusters([(-7, 20, 32), (-7, 20, 48), (7, 20, 48), (7, 20, 32)], 3.2, 1.8); s.house(0, 39, 9, 9, 20, 7, .55, "iron", lit=(1, 1, 1, 1))
    RUST = (.60, .30, .20)
    for n, (z, h, k) in enumerate(((-24, 84, 1.0), (8, 96, 1.14), (30, 62, .7))):
        a = s.mast(z, 14, h - 14, 1.9 * k, -.02 if n < 2 else .05)
        A = [V(0, h - 18 * k, z - 8 * k), V(0, h - 1, z + 15 * k), V(0, 27, z + 21 * k), V(0, 25, z - 9 * k)]
        s.sheet("SailFan" + str(n), A, (4.4 * k, 0, 0), RUST, 9, 7, 8, .32 * k, bow=(0, 5 * k, 0, 1.2 * k))
        s.line(a(h), (0, 15, z + 30 if n == 2 else z + 26), .13)
        for y in np.linspace(30, h - 14, 5): s.line((0, y, z + 19 * k), (0, 22, z + 27 * k), .07)
    s.wheel(46, 20, .9); s.rudder(6, 1.3); s.lantern(0, 27, 55, 1.5, (0, 20, 50))
    return s


BONE = lambda s: s.m("Bone", "bone", 50)

def rib(s, z, sd, tall, r=1.0, lean=2.0, curl=1.0, u0=.12):
    """One rib of the beast: out of the keel, round the hull, free above the rail and bent inwards."""
    q = z / s.L
    P = [(sd * (s.hp(q, u)[0] + r * .5), *s.hp(q, u)[1:]) for u in np.linspace(u0, 1, 6)]
    x, y, zz = s.hp(q, 1)
    P += [(sd * (x + dx * r * 1.4), y + tall * k, zz + lean * k * k) for dx, k in ((1.3, .25), (1.4, .5), (.2, .76), (-2.6 * curl, 1.0))]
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
        s.iron.loft([[T((sd * (5.05 + dx), 15 + 1.55 * math.sin(a), -47.6 + 1.9 * math.cos(a))) for a in np.linspace(0, 2 * PI, 9)[:-1]] for dx in (-.2, .62)])
        s.glow.loft([[T((sd * (5.6 + dx), 15 + .5 * math.sin(a), -47.6 + .5 * math.cos(a))) for a in np.linspace(0, 2 * PI, 7)[:-1]] for dx in (0, .14)])
        J = bez([T(p) for p in ((sd * 7.2, 12.6, -38), (sd * 6.8, 8.2 - open_, -43.5), (sd * 4.8, 6.2 - 2 * open_, -51), (sd * 2.7, 6.4 - 2.4 * open_, -59.5), (sd * .7, 8.4 - 2.2 * open_, -67.5))], 15)
        b.tube(J, [k * q for q in np.interp(np.linspace(0, 1, 15), [0, .15, .5, 1], [1.5, 1.4, .95, .35])], 7, .8)
        for i in range(4, 15): b.tube([J[i], J[i] + V(sd * .1, 1.0, -.15) * k, J[i] + V(0, 1.9 - .06 * abs(i - 9) ** 1.4, -.5) * k], [.34 * k, .24 * k, .03], 5)
        for zz in np.linspace(-53, -71, 13):
            w, yy = np.interp(-zz, [51.5, 55, 59.5, 64, 69, 73], [3.9, 2.7, 1.95, 1.45, 1, .3]), np.interp(-zz, [51.5, 55, 59.5, 64, 69, 73], [12.0, 11.7, 11.2, 11.2, 12, 13.2])
            b.tube([T((sd * w * .8, yy + .3, zz)), T((sd * w * .84, yy - .7, zz - .1)), T((sd * w * .7, yy - 1.4, zz - .45))], [.3 * k, .2 * k, .03], 5)
        if horns: b.tube(bez([T(p) for p in ((sd * 3.4, 19, -42), (sd * 6.4, 23, -39), (sd * 7.8, 28, -33), (sd * 6.8, 33, -28))], 11), [k * q for q in np.linspace(1.3, .08, 11)], 7)


def jaeger():
    """Siren's End: the working hunter, three masts, carried in a dwarf whale's ribs."""
    s = Ship("jaeger", L=60, B=16.4, D=8.6, R=15.6, sf=9, sa=4, ea=2.4, eb=.8, rb=.26, stem=((0, 0), (1, 11)), stern=((0, 0), (1, 8)), kup=(12, 5), fine=(1.2, 1.7))
    s.hull(12, .36, ((.60, .75), (.985, .8)), 27)
    s.deck(-36, 30, 10.4, 12, .9); s.deck(-62, -36, 16, 7, .9); s.deck(30, 64, 20, 6, 1.4, wall=False)
    s.castle(.5, 9, n=7, rows=4, thick=.7); s.bulkhead(-36, 10.4, 16, 1); s.bulkhead(30, 10.4, 20, -1, inset=1.2)
    s.house(0, 56, 17, 13, 20, 7.5, .55, ridge="x", lit=(1, 1, 0, 1), eave=1.0)
    for sd in (1, -1):
        s.stairs(sd * 9, 10.4, 20, 21, 9); s.stairs(sd * 8, 10.4, 16, -30, -6)
        for n, z in enumerate(np.linspace(-40, 40, 11)): rib(s, z, sd, 13.5 * (1 - .3 * abs(z / 60) ** 2) * (1 if z < 24 else .62), 1.35, 3.0, 1.0 if z < 24 else .4)
    s.balusters([(-7, 20, 30.6), (7, 20, 30.6)], 3.2, 1.4, BONE(s), .22)
    beak(s, -58, 21.4, 1.36, .5)
    M = [s.mast(-31, 10.4, 86, 1.9, .03), s.mast(6, 10.4, 108, 2.3, .045), s.mast(44, 20, 68, 1.6, .07)]
    y = BONE(s)
    for n, (at, rows) in enumerate(((M[0], ((57, 19, 21, 30, 8), (80, 13.5, 17.6, 21, 5.4), (92, 8.4, 12, 11, 3))), (M[1], ((62, 22, 24, 33, 9.4), (89, 16, 20.4, 25, 6.4), (108, 9.6, 14.6, 17, 3.6))), (M[2], ((58, 13, 15, 18, 5), (77, 9, 12.2, 17, 3.6))))):
        for i, (h, wt, wb, d, b) in enumerate(rows): s.square("Sail%s%d" % ("ABC"[n], i), at, h, wt, wb, d, b, WINE, yard=y, r=.045 * wt)
    s.shrouds(M[0], 60, -30, 5, 2.2, r=.17, steps=18); s.shrouds(M[1], 66, 8, 6, 2.2, r=.17, steps=20); s.shrouds(M[2], 62, 46, 4, 2.0, y=26, r=.15, steps=14)
    for a, b in ((M[0](94), (0, 22, -98)), (M[0](62), (0, 28, -70)), (M[1](112), M[0](92)), (M[1](66), (0, 18, -30)), (M[2](84), M[1](66))): s.line(a, b, .18)
    s.sheet("SailJib", [M[0](88) + V(0, 0, -2), M[0](87), (0, 34, -40), (0, 27, -88)], (4, 0, 0), WINE); s.sheet("SailJib2", [M[0](62) + V(0, 0, -2), M[0](61), (0, 28, -37), (0, 31, -64)], (3, 0, 0), WINE)
    for sd in (1, -1):
        P = bez([(sd * 3, 34, 73), (sd * 9, 36, 76), (sd * 17, 42, 78), (sd * 22, 51, 76)], 8); y.tube(P, [2.2, 2.6, 2.8, 2.6, 2.1, 1.5, .8, .1], 7, .4, up=(0, 0, 1))  # the fluke over the stern
        for z in np.linspace(-26, 24, 7): s.bow((sd * 14.4, 13.4, z), -sd * PI / 2, .8, y)
        s.lantern(sd * 11, 32, 74, 1.4, (sd * 10, 31, 69))
    s.windows(17, 5, 3.6, 5.0); s.windows(25, 4, 2.8, 3.6, tilt=.25)
    s.hatch(-14, 10.4, 9, 10); s.hatch(20, 10.4, 7, 6); s.wheel(35, 20, 1.15, y); s.rudder(6.4, 1.2); s.bow((0, 19.6, -50), 0, 1.4, y); s.lantern(0, 40, 77, 2.0, (0, 32, 72))
    s.lantern(0, 30, -106, 2.2, (0, 24, -92))
    return s


# ==================================================================== Class IV: great ships. Halls, towers, a market's worth of people.
def bulwark():
    """StormWall: a town wall that sails. Straight, high and blunt, battlements from end to end, bastions along her sides and one great keep over the stern."""
    s = Ship("bulwark", L=88, B=27, D=14, R=31, sf=.6, sa=.6, ea=5.0, eb=.5, rb=.10, stem=((0, 3), (.3, 0), (1, -1)), stern=((0, 0), (1, 3)), kup=(6, 6), ub=.46, flare=.02, fine=(1, 1))
    s.m("Hull", "wood_hull", 25, (1.0, 1.10, 1.20))
    s.hull(17, .42, ((.36, 1.2), (.56, 1.2), (.985, 1.4)), 31)
    D0, D1, cu = 20, 32, "copper"
    s.deck(-66, 38, D0, 14, 1.4); s.deck(-88, -66, D1 - 2, 5, 1.6, wall=False); s.bulkhead(-66, D0, D1 - 2, 1, inset=1.6)
    s.deck(38, 92, D1, 8, 1.6, wall=False); s.bulkhead(38, D0, D1, -1, inset=1.6)
    w, ir, stone = s.wood, s.iron, s.m("Keep", "ashdeck", 25, (.62, .66, .70))
    top = lambda q: s.rail(q)
    # the wall: merlons as broad as a man is long, a plate of copper on each
    cap = s.m("Caps", cu, 20, VERDIGRIS)
    for sd in (1, -1):
        for z in np.arange(-80, 88, 8.4):
            q = float(np.clip(z / s.L, -1, 1)); x = s.hp(q, 1)[0]
            w.box((sd * (x - .9), top(q) + 2.7, z), (2.0, 5.4, 5.0)); cap.box((sd * (x - .9), top(q) + 5.7, z), (2.7, .6, 5.7))
        # bastions: half round, from the waterline to over the wall
        for z in (-62, -28, 6):
            q = z / s.L; x = s.hp(q, .9)[0]; c = V(sd * (x - 1.2), 0, z)
            w.loft([ring(c + V(0, y, 0), r, 12) for y, r in ((3, .8), (9, 5.2), (31, 5.4), (33, 6.6), (37.5, 6.6))]); cap.loft([ring(c + V(0, y, 0), r, 12) for y, r in ((37.4, 7.1), (38.2, 7.1), (38.2, 5.6), (37.6, .2))])
            for k in range(8):
                if k % 2: a_ = k * PI / 4; w.box(c + V(5.8 * math.cos(a_), 40, 5.8 * math.sin(a_)), (2.2, 3.6, 2.2))
            for y in (15, 26): s.glow.box(c + V(sd * 5.35, y, 0), (.5, 3.2, 1.2)); ir.box(c + V(sd * 5.4, y, 0), (.7, .4, 2.0))
        for z in (-45, -11, 21): s.bow((sd * 26, D0 + 3.6, z), -sd * PI / 2, 1.3); ir.box((sd * (s.inside(z, 23) + .3), 23, z), (.8, 5, 7)); s.glow.box((sd * (s.inside(z, 23) + .6), 23, z), (.4, 1.8, 3.6))
        s.stairs(sd * 17, D0, D1, 22, 16, 7); s.stairs(sd * 14, D0, D1 - 2, -52, -13, 6)
    # the blunt bow: a gate that falls as a bridge, shod with iron, a bastion on either side of it
    bz = s.hp(-1, .8)[2]; fz = lambda x: next(z for z in np.arange(-93, -60, .5) if s.inside(z, 24) > abs(x))
    zg = fz(9) - 1.0
    w.box((0, 21, zg + 1), (22, 27, 5)); ir.box((0, 20, zg - 1.7), (17, 22, .5))
    for x in np.linspace(-7, 7, 5): ir.box((x, 20, zg - 2.1), (.8, 22, .5))
    for y in (12, 20, 28): ir.box((0, y, zg - 2.1), (17, 1.0, .6))
    for x in (-8.4, 8.4): s.line((x, 30, zg - 2), (x * 1.1, 36, zg + 6), .35, mesh=ir)
    for sd in (1, -1):
        c = V(sd * 16, 0, fz(16) + 1.5)
        w.loft([ring(c + V(0, y, 0), r, 12) for y, r in ((1, 1), (7, 5.6), (36, 5.8), (38, 7.2), (43, 7.2))]); s.m("Roof", cu, 20, VERDIGRIS).loft([ring(c + V(0, y, 0), r, 12) for y, r in ((42.6, 8.0), (50, 4.0), (60, .3))])
        for y in (18, 30): s.glow.box(c + V(0, y, -5.7), (1.4, 3.6, .5))
        for a_ in (0, PI / 2, PI, -PI / 2): s.glow.box(c + V(6.9 * math.cos(a_), 40.5, 6.9 * math.sin(a_)), (1.2, 2.4, 1.2))
    w.box((0, 36, zg + 2), (22, 3.2, 5)); [w.box((x, 39.4, zg + 1), (4, 3.8, 2)) for x in (-8, 0, 8)]
    # the keep: one square tower, every storey a little wider, crowned like the wall, with the beacon of StormWall on it
    kz, sizes = 67, ((19.5, 32, 56), (18.2, 56, 75), (17.2, 75, 94))
    for h, y0, y1 in sizes:
        stone.loft([[V(x * k, y, kz + z * k) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k, y in ((h, y0), (h - .8, y1))])
        for x in (-1, 1):
            for z in (-1, 1): w.box((x * (h - .3), (y0 + y1) / 2, kz + z * (h - .3)), (2.4, y1 - y0, 2.4))
        w.box((0, y1, kz), (2 * h + 1.6, 1.6, 2 * h + 1.6))
        for f in range(4):
            T = roty(f * PI / 2)
            for x in (-9, 0, 9):
                p = V(0, 0, kz) + T @ V(x, 0, -(h - .2)); s.glow.box(p + V(0, y0 + 14, 0), (2.6, 6, .5), T); w.box(p + V(0, y0 + 10.4, 0), (4, .8, 1.4), T); w.box(p + V(0, y0 + 17.6, 0), (4, .8, 1.4), T)
    H = 21.5  # the crown stands out on corbels
    stone.loft([[V(x * k, y, kz + z * k) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k, y in ((16.4, 92), (H, 98), (H, 104))])
    for f in range(4):
        T = roty(f * PI / 2)
        for x in np.linspace(-H + 2.6, H - 2.6, 5): p = V(0, 0, kz) + T @ V(x, -14, -(H - 1)); stone.box(p + V(0, 121, 0), (5, 6.4, 2.2), T); cap.box(p + V(0, 124.6, 0), (5.8, .7, 3), T)
    s.m("Roof", cu, 20, VERDIGRIS).loft([[V(x * k, y, kz + z * k) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k, y in ((14.5, 105), (13.4, 108), (4.5, 128))])
    c = V(0, -14, kz); w.loft([ring(c + V(0, y, 0), 5, 8) for y in (141, 143)])
    for k in range(6): a_ = k * PI / 3; ir.tube([c + V(3.8 * math.cos(a_), 143, 3.8 * math.sin(a_)), c + V(3.8 * math.cos(a_), 151, 3.8 * math.sin(a_))], .4, 5, up=(1, 0, 0))
    s.lamp.box(c + V(0, 147, 0), (4, 6, 4)); s.meshes["Roof"].loft([ring(c + V(0, y, 0), r, 8) for y, r in ((151, 5.4), (156, 2.6), (161, .3))])
    rod = s.m("CopperRod", cu, 40, (.62, .74, .64)); rod.tube([c + V(0, 160, 0), c + V(0, 170, 0), c + V(0, 182, 0)], [.7, .5, .05], 5, up=(1, 0, 0))
    for d in (164, 169): rod.loft([ring(c + V(0, d, 0), 1.7, 8), ring(c + V(0, d + .9, 0), 2.1, 8), ring(c + V(0, d + 2, 0), .3, 8)])
    for sd in (1, -1): s.line(c + V(0, 160, 0), (sd * 22, D1 + 2, 90), .22, mesh=rod)
    # the captain's gallery on the face of the keep: from there one steers and sees over the wall
    GY = 56
    s.planks.box((0, GY, 38.5), (30, 1.4, 19)); s.wheel(33.5, GY + .7, 1.3)
    for x in (-13.5, 13.5): w.box((x, (GY + D1) / 2, 30.5), (1.8, GY - D1, 1.8)); w.tube([(x, GY - 11, 31), (x * .5, GY - 1, 31)], .7, 5, up=(0, 0, 1)); s.stairs(x * 1.42, D1, GY, 62, -24, 5)
    s.balusters([(-15, GY + .7, 47), (-15, GY + .7, 29.4), (15, GY + .7, 29.4), (15, GY + .7, 47)], 3, 2, r=.22)
    # two masts and no more, each with one sail as broad as a barn door is tall, and a small one over it
    G = (.80, .84, .86)
    for n, (z, h, k) in enumerate(((-46, 112, 1.0), (2, 124, 1.12))):
        a = s.mast(z, D0, h, 3.8 * k, .0, bands=9); t = D0 + h
        rod.tube([a(t - 1), a(t + 8), a(t + 17)], [.5, .4, .05], 5, up=(1, 0, 0)); rod.loft([ring(a(t + 4), 1.5, 8), ring(a(t + 4.8), 1.9, 8), ring(a(t + 5.8), .3, 8)])
        s.square("Sail%d0" % n, a, t - 8, 27 * k, 33 * k, 25 * k, 6 * k, G); s.square("Sail%d1" % n, a, t - 38 * k, 36 * k, 37 * k, 30 * k, 7 * k, G)
        N = a(t - 38 * k + 6); w.loft([ring(N + V(0, d, 0), r, 10) for d, r in ((-1.4, 4), (0, 5.4), (4.6, 6), (4.6, 5.2), (.6, 4.6))])
        s.shrouds(a, D0 + h * .62, z + 3, 6, 3.0, r=.22, steps=22)
    s.line((0, 128, -46), (0, 44, zg + 2), .3); s.line((0, 138, 2), (0, 122, -46), .24); s.line((0, 138, 2), (0, 98, kz - 20), .24)
    # what stands in a yard behind walls
    for x, z in ((-13, -30), (13, -30), (-13, 12)): s.house(x, z, 9, 11, D0, 7, .8, cu, eave=1.0)
    for i, p in enumerate(((10, D0, 10), (13, D0, 13), (11.6, D0 + 2.6, 11.4), (-9, D0, -52), (9, D0, -52))): s.crate(p, 2.6, i * .7)
    s.hatch(-22, D0, 11, 11); s.hatch(20, D0, 11, 9); s.rudder(10, 2)
    s.windows(26, 7, 4.2, 6); s.balusters([(-23, D1, 39), (-7, D1, 39)], 3, 2, r=.22); s.balusters([(7, D1, 39), (23, D1, 39)], 3, 2, r=.22)
    for sd in (1, -1): s.lantern(sd * 21, D1 + 17, 93, 2.4, (sd * 21, D1 + 8, 90))
    return s


def drakewing():
    """Siren's End: the great hunter. A salt-drake's wings stand over her deck and carry her sails."""
    s = Ship("drakewing", L=98, B=22, D=13, R=22, sf=16, sa=12, pf=2.6, ea=2.2, eb=.85, rb=.4, stem=((0, 0), (1, 20)), stern=((0, 0), (1, 14)), kup=(16, 9), fine=(1.4, 2.0))
    s.hull(14, .42, ((.60, 1.0), (.985, 1.0)), 31)
    s.deck(-60, 40, 15, 13, 1.1); s.deck(-100, -60, 25, 7, 1.1); s.deck(40, 104, 28, 7, 1.5, wall=False); s.castle(.42, 9, n=8, rows=4, thick=.9); s.bulkhead(-60, 15, 25, 1); s.bulkhead(40, 15, 28, -1, inset=1.6)
    b = BONE(s)
    for sd in (1, -1):
        for z in np.linspace(-68, 66, 14): rib(s, z, sd, 13 * (1 - .35 * abs(z / 98) ** 2) * (1 if z < 34 else .8), 1.7, 3.4, .8)
        s.stairs(sd * 13, 15, 28, 28, 12, 5); s.stairs(sd * 11, 15, 25, -50, -10, 5)
        # each wing: shoulder at the waist, arm up, four long fingers with sail between them
        for w, (z0, k, y0) in enumerate(((2, 1.42, 25),)):
            sh = V(sd * 15, y0, z0); el = sh + V(sd * 17, 34, 14) * k; wr = sh + V(sd * 24, 76, -10) * k
            b.tube(bez([sh - V(sd * 6, 12, 0), sh, el, wr], 14), [k * q for q in np.interp(np.linspace(0, 1, 14), [0, .3, .62, 1], [3.6, 3.2, 3.0, 2.0])], 8, up=(0, 0, 1))
            for q, r in ((el, 4.0), (wr, 3.0)): b.loft([ring(q + V(0, d * k, 0), r * f * k, 8) for d, f in ((-3, .5), (-1, 1), (1, 1), (3, .5))])
            b.tube(bez([wr, wr + V(-sd * 1, 8, -8) * k, wr + V(-sd * 3, 9, -17) * k], 6), [2.0 * k, 1.8 * k, 1.4 * k, 1.0 * k, .5 * k, .05], 6)  # the thumb claw
            tips = [wr + V(sd * x, y, z) * k for x, y, z in ((-4, 58, 0), (4, 48, 38), (6, 20, 66), (0, -14, 78), (-6, -44, 66))]
            prev = None
            for i, t in enumerate(tips):
                F = bez([wr, wr + (t - wr) * .5 + V(sd * 7, 7, -4) * k, t], 9)
                b.tube(F, [k * q for q in np.linspace(1.7 - .1 * i, .15, 9)], 6, up=(1, 0, 0) if i else (0, 0, 1))
                if prev is not None:
                    g = [[P * (1 - u) + Q * u - (P - wr) * .22 * math.sin(PI * u) * (n / 8) + V(sd * 5 * math.sin(PI * u) * math.sin(PI * n / 9), 0, 0) * k for u in np.linspace(0, 1, 7)] for n, (P, Q) in enumerate(zip(prev, F))]
                    s.cloth("SailWing%s%d" % ("SP"[sd < 0], w), WINE).quadgrid(g, lambda a_, c_: (a_ / 8 * .94 + .03, c_ / 6 * .94 + .03))
                prev = F
            for z in (-10, 6): s.line(wr, (sd * s.inside(z0 + z, 21), 23, z0 + z), .2)
            s.line(el, (sd * 14, 28, z0 + 26), .2)
    beak(s, -92, 33, 1.9, 1.4)
    M = s.mast(-46, 15, 122, 3.0, .02, bands=8)
    for i, (h, wt, wb, d) in enumerate(((64, 24, 27, 30), (94, 19, 24, 27), (122, 12, 18, 24))): s.square("SailFore%d" % i, M, h, wt, wb, d, 8, WINE, yard=b, r=.05 * wt)
    s.shrouds(M, 78, -44, 6, 2.6, r=.2, steps=22)
    s.line(M(134), (0, 46, -120), .22); s.line(M(134), (0, 40, 112), .22); s.line(M(80), (0, 28, -70), .2)
    s.sheet("SailJib", [M(118) + V(0, 0, -6), M(117), (0, 34, -66), (0, 46, -122)], (7, 0, 0), WINE)
    # harpoon tower: the tall seat over the stern hall
    s.house(0, 84, 24, 26, 28, 10, .5, ridge="x", eave=1.4); s.house(0, 90, 13, 13, 41, 9, .8, ridge="x", eave=1.2)
    T = bez([(0, 26, 112), (0, 44, 122), (0, 66, 126), (0, 84, 118), (0, 92, 104)], 17)  # the tail over her stern
    b.tube(T, list(np.linspace(2.0, .7, 17)), 7, up=(1, 0, 0))
    for i, p in enumerate(T): b.loft([ring(p + V(0, d, 0), 2.6 * (1 - i / 21) * f, 7) for d, f in ((-1.6, .7), (0, 1.1), (1.6, .7))]); b.tube([p, p + V(0, 2, 5 - i * .15) * (1 if i < 12 else .6)], [1.2 * (1 - i / 21), .05], 5, up=(1, 0, 0))
    s.lantern(0, 78, 100, 3.0); s.line((0, 91.5, 104), (0, 88, 100), .3, mesh=s.iron)
    for sd in (1, -1):
        for z in np.linspace(-50, 34, 9): s.bow((sd * 20.6, 18.4, z), -sd * PI / 2, .95, b)
        s.bow((sd * 7, 30, -76), 0, 1.7, b); s.lantern(sd * 15, 44, 110, 2, (sd * 14, 40, 104))
    s.hatch(-34, 15, 12, 12); s.hatch(-6, 15, 10, 8); s.wheel(46, 28, 1.4, b); s.rudder(9, 1.8); s.windows(22, 6, 4, 6); s.windows(34, 5, 3.6, 5, tilt=.25)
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
    "drakewing": (4, "Drakewing", "Siren's End", "The great hunter, a salt-drake's wings for sails", "Fast, but the wings tear", (14, 30), 1.3),
    "ghostwood": (5, "Ghostwood ship", "AshenFell", "Crosses the deep unseen: she never touches the sea", "No keel to hold her: she slides in every turn", (18, 40), 1.25),
    "titan": (5, "Titan", "Siren's End", "Raised from the leviathan you killed yourself", "A town to feed, and few harbours deep enough", (24, 60), 1.25),
}


def build(id):
    import titans
    return globals().get(id, getattr(titans, id, None))().grow(FLEET[id][6])
