"""The four places of ground_scenes.py, with stand-in buildings. x to the right, y away from the viewer, z up, in studs."""
import math, random
import os
from ground_scenes import *

T = math.tau


def six(k):  # the style thread's six tiles as one picture of 42 x 28 studs
    from PIL import Image
    out = os.path.join(PAINT, k + "-42.png")
    if not os.path.exists(out):
        a = [[Image.open(f"{LOOK}color/{k}_{c}{r}.png").convert("RGB") for c in "abc"] for r in "12"]; n = a[0][0].width; im = Image.new("RGB", (3 * n, 2 * n))
        for j in (0, 1):
            for i in (0, 1, 2): im.paste(a[j][i], (i * n, j * n))
        im.save(out)
    return out


def painted(k, tint=(1, 1, 1), bump=.35): return material(f"{k}{tint}", tint, "ground", img=os.path.join(PAINT, "wide", k + ".png"), rimg=os.path.join(PAINT, "wide", k + "_rough.png"), bump=bump)
def walls(k, tint, tile=14): return material(f"wall-{k}{tint}", tint, "wall", img=f"{LOOK}color/{k}.png", tile=(tile, tile), bump=.5)
GOLD = os.path.join(PAINT, "golden_road2.png")
CANVAS, RED, BLUE = rgb(190, 172, 142), rgb(132, 58, 50), rgb(70, 82, 112)
STONE, PALE, TIMBER = rgb(150, 142, 134), rgb(196, 186, 170), rgb(78, 56, 42)


def tent(x, y, yaw, w, l, h, col, open_=True):
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(yaw, 4, "Z")
    cloth, pole, rope = material("cloth%d%d" % (col[0] * 99, col[2] * 99), col, "plain", .7, mix(col, (.2, .15, .12), .28), bump=0), material("beam", TIMBER, "wood"), material("rope", rgb(150, 128, 92))
    P = lambda a, b, c: tuple(M @ Vector((a, b, c)))
    for s in (-1, 1):
        def side(u, v):  # u along the ridge, v from ridge to hem; the cloth hangs through and ripples
            sag = .35 * math.sin(math.pi * v) * (1 + .4 * math.sin(u * 9 + s))
            return P(s * (w / 2 * v ** .92) - s * sag * .6, (u - .5) * l, h * (1 - v) + .12 - sag * .55 - .35 * math.sin(u * math.pi) * (1 - v))
        sheet(side, 18, 8, cloth)
    f = [P(-w / 2, l / 2, .1), P(w / 2, l / 2, .1), P(0, l / 2, h)]; solid(f, [(0, 1, 2)], cloth)
    k = .42 if open_ else .04
    for s in (-1, 1): solid([P(s * w / 2, -l / 2, .1), P(s * w * k / 2, -l / 2 - (.7 if open_ else 0), .1), P(0, -l / 2, h), P(s * w * k * .55, -l / 2 - .3, h * .45)], [(0, 1, 3), (0, 3, 2)], cloth)
    if open_: solid([P(-w / 2, -l / 2 + .3, .1), P(w / 2, -l / 2 + .3, .1), P(0, -l / 2 + .3, h)], [(0, 1, 2)], material("inside", rgb(44, 34, 32), bump=0))
    for e in (-1, 1):
        beam(P(0, e * l / 2, 0), P(0, e * l / 2, h + .9), .16, pole)
        beam(P(0, e * l / 2, h), P(0, e * (l / 2 + 3.4), .1), .05, rope, 4); beam(P(0, e * (l / 2 + 3.4), 0), P(0, e * (l / 2 + 3.6), .7), .1, pole, 5)
        for s in (-1, 1): beam(P(s * w * .36, e * l * .4, h * .3), P(s * (w / 2 + 1.7), e * l * .44, .1), .05, rope, 4); beam(P(s * (w / 2 + 1.65), e * l * .44, 0), P(s * (w / 2 + 1.85), e * l * .44, .6), .1, pole, 5)


def wheel(c, r, yaw, lean=0):
    M = Matrix.Translation(c) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(lean, 4, "Y"); w = material("beam", TIMBER, "wood"); n = 14
    P = lambda a, q, d=0: tuple(M @ Vector((d, math.cos(a) * q, math.sin(a) * q)))
    v = [P(i / n * T, q, d) for q, d in ((r, -.18), (r, .18), (r * .84, .18), (r * .84, -.18)) for i in range(n)]
    solid(v, [(j * n + i, j * n + (i + 1) % n, ((j + 1) % 4) * n + (i + 1) % n, ((j + 1) % 4) * n + i) for j in range(4) for i in range(n)], w)
    for i in range(8): beam(P(i / 8 * T, .2), P(i / 8 * T, r * .88), .1, w, 5)
    beam(P(0, 0, -.4), P(0, 0, .4), .34, w, 8)


def wagon(x, y, yaw):
    before = len(bpy.context.scene.objects)
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(yaw, 4, "Z"); P = lambda a, b, c: tuple(M @ Vector((a, b, c)))
    pl, bm = material("crate", rgb(142, 106, 70), "plank", 1.3, rgb(116, 84, 56)), material("beam", TIMBER, "wood")
    box(P(0, 0, 2.7), (4.4, 10, .3), pl, yaw)
    for s in (-1, 1):
        box(P(s * 2.3, 0, 3.6), (.2, 10, 1.6), pl, yaw, (0, s * .14))
        for b in (-3.2, 3.2): wheel(P(s * 2.75, b, 1.75), 1.75, yaw)
        for b in (-4.8, -1.6, 1.6, 4.8): box(P(s * 2.45, b, 3.5), (.26, .26, 2.1), bm, yaw, (0, s * .14))
    box(P(0, 5, 3.4), (4.4, .2, 1.3), pl, yaw); beam(P(0, -5, 2.4), P(0, -10.5, .4), .17, bm)
    for i, (a, b) in enumerate([(-1, 3), (1, 2.6), (-.9, .4), (1.1, -.2), (0, 1.8)]): blob(P(a, b, 3.5 + (.9 if i == 4 else 0)), 1.35, material("sack", rgb(164, 142, 104), "plain", 2), i, .62)
    for ob in list(bpy.context.scene.objects)[before:]: ob["soft"] = True  # it rolls on: no weed grows round it


def camp(mode):
    new = mode == "new"
    FOG.update(col=rgb(206, 180, 164), dist=230, start=55, power=.95)
    n = lambda x, y: .16 * math.sin(x / 3.1 + y / 7) + .12 * math.sin(y / 2.3 - x / 5) + .3 * math.sin(x / 17 + 1) * math.cos(y / 21)
    mid = lambda y: 16 + 9 * math.sin((y + 8) / 95)
    cut = lambda x, y: max(0, 1 - max(0, abs(x - mid(y)) - 21.2) / 1.0)
    rut = lambda x, y: .22 * sum(math.exp(-((x - mid(y) - o) / .7) ** 2) for o in (-28.5, -24.6))
    gh = lambda x, y: (n(x, y) + .3) * (1 - cut(x, y)) - 1.1 * cut(x, y) - rut(x, y)
    mud = painted("camp", (1.12, 1.08, 1.04)) if new else material("lawnsoil", rgb(98, 100, 60), "plain", 1, rgb(84, 80, 52))
    edge = lambda y: 58 + 4 * math.sin(y / 13)
    sheet(lambda u, v: ((lambda y: (lambda x: (x, y, gh(x, y)))(-52 + (edge(y) + 52) * u))(-14 + 150 * v)), 210, 330, mud, use=("Trodden", .6, 0))
    sheet(lambda u, v: ((lambda y: (lambda x: (x, y, gh(x, y) + .02))(edge(y) + 80 * u))(-14 + 150 * v)), 50, 90, material("meadowsoil", rgb(84, 88, 50), "plain"), use=("Grass", 0, 0))
    sheet(lambda u, v: (lambda y: (mid(y) + (u - .5) * 42, y, -.42 - .30 * (2 * u - 1) ** 2))(-14 + 150 * v), 40, 220, material("warroad", (1, 1, 1), "ground", img=six("war_road"), turn=lambda ma, X, Y: (ma("ADD", ma("SUBTRACT", X, ma("ADD", 16, ma("MULTIPLY", 9, ma("SINE", ma("DIVIDE", ma("ADD", Y, 8), 95), 0)))), 21), Y), bump=.6), use=("Paved", .7, 0))
    y = -13
    while y < 120:
        for s in (-1, 1):
            l = R.uniform(1.7, 2.6); box((mid(y) + s * 21.4 + R.uniform(-.1, .1), y + l / 2, -.12 + R.uniform(-.06, .08)), (.95, l * .95, .95), material("kerb", rgb(136, 128, 120), "plain", 2), R.uniform(-.05, .05) - .09 * math.cos((y + 8) / 95), (0, R.uniform(-.06, .06)), .94)
        y += 2.15
    tent(-21.5, 13, -.95, 11, 13, 7.6, CANVAS); tent(-24, 33, -1.2, 12, 15, 8.4, RED); tent(-19, 52, -1.35, 11, 14, 7.8, CANVAS); tent(-33, 24, -.6, 12, 14, 8, BLUE, False)
    tent(55, 40, 1.35, 12, 15, 8.4, CANVAS); tent(57, 62, 1.3, 12, 15, 8.2, RED); tent(-21, 72, -1.4, 12, 14, 8, CANVAS); tent(-36, 48, -1, 13, 16, 9, CANVAS)
    wagon(9, 30, -.08)
    for a in ((-17.6, 18.4), (-19.2, 20)): barrel(*a, 0, 1, R.random())
    crate(-13.6, 11.6, .1, 2.4, .3); crate(-15.8, 13.4, .1, 2.6, -.2); crate(-14.6, 12.4, 2.5, 2, .5)
    bm = material("beam", TIMBER, "wood")
    for i in range(7):  # a rail along the meadow
        yy = 4 + i * 8; beam((edge(yy) - 2, yy, 0), (edge(yy) - 2 + R.uniform(-.2, .2), yy, 3.6), .24, bm)
        for h in (1.6, 3): beam((edge(yy) - 2, yy, h), (edge(yy + 8) - 2, yy + 8, h + R.uniform(-.2, .2)), .15, bm)
    for i, (x, yy, c) in enumerate([(-13.5, 21, RED), (-9.2, 46, BLUE), (-8, 70, RED)]):
        beam((x, yy, 0), (x, yy, 15), .2, bm); beam((x - .2, yy, 14.2), (x + 3.3, yy, 14.2), .12, bm)
        sheet(lambda u, v: (x + .1 + 3 * u, yy + .4 * math.sin(v * 5 + u * 3) * v, 14 - 7.5 * v), 6, 14, material("flag%d" % i, c, bump=0))
    fire = (-10.6, 27); 
    for i in range(9): blob((fire[0] + 1.5 * math.cos(i / 9 * T), fire[1] + 1.5 * math.sin(i / 9 * T), .25), .5, material("kerb", rgb(136, 128, 120), "plain", 2), i)
    for i in range(5): beam((fire[0] + 1.1 * math.cos(i * 1.26), fire[1] + 1.1 * math.sin(i * 1.26), .2), (fire[0], fire[1], 1.3), .16, bm)
    for i in range(4): lathe([(0, .28), (.45, .4), (1.1 + .4 * i, .02)], glow("flame", rgb(255, 118, 38), 2.4), (fire[0] + .5 * math.cos(i * 2), fire[1] + .5 * math.sin(i * 2), .5), 6)
    l = bpy.data.lights.new("fire", "POINT"); l.energy, l.color, l.shadow_soft_size = 900, (1, .5, .2), .6; o = bpy.data.objects.new("fire", l); o.location = (*fire, 2.4); bpy.context.scene.collection.objects.link(o)
    person(-13.4, 25, 0, -2.2, rgb(92, 70, 58), cape=rgb(80, 50, 46)); person(-8.4, 36, 0, .6, rgb(84, 88, 96)); person(4.4, 33, -.5, 1, rgb(104, 84, 60)); person(16, 62, -.5, .1, rgb(90, 90, 100), cape=RED)
    # Lumengard's gate and hall, pale in the mist
    st, hall = walls("king_stone", (.95, .92, .92)), material("hall", rgb(206, 200, 190), "plain", .05, bump=0)
    gx = mid(128)
    for s in (-1, 1):
        lathe([(0, 11), (6, 10), (50, 9.2), (52, 10.6), (58, 10.6)], st, (gx + s * 22, 134, 0), 16); lathe([(58, 11), (80, .2)], material("roof", rgb(92, 98, 116), "plain", .4), (gx + s * 22, 134, 0), 16)
        box((gx + s * 82, 137, 17), (104, 9, 34), st)
        for i in range(17): box((gx + s * (34 + i * 6), 134, 35.6), (3.4, 3, 3.4), st)
    def gate(u, v):  # an arched passage in the wall between the towers
        a = math.pi * u; ix, iz = -7.5 * math.cos(a), 17 + 7.5 * math.sin(a); k = min(14 / max(1e-4, abs(math.cos(a))), 31 / max(1e-4, math.sin(a)))
        return (gx + ix + (-k * math.cos(a) - ix) * v, 131, iz + (17 + k * math.sin(a) - iz) * v)
    sheet(gate, 24, 1, st)
    for s in (-1, 1): box((gx + s * 10.8, 135, 8.5), (6.6, 8, 17), st)
    dark = material("soffit", rgb(120, 110, 106), bump=0)
    sheet(lambda u, v: (gx - 7.5 * math.cos(u * math.pi), 131 + 8 * v, 17 + 7.5 * math.sin(u * math.pi)), 20, 1, dark)
    for i in range(5): box((gx + (i - 2) * 6, 131, 49.4), (3.2, 3, 3), st)
    for k, (w, h) in enumerate([(90, 70), (62, 112), (38, 150), (22, 184)]): lathe([(0, w / 2), (h, w / 2 * .92), (h + 4, w / 2 * .98)], hall, (gx - 8, 330, 0), 10)
    stage((-7.4, -11, 5.4), (-4.6, 22, 1.2), 60, (-.78, .42, .34), sunc=(1, .76, .5), power=8, sky=(rgb(112, 104, 146), rgb(222, 194, 170)), amb=1.15, expo=.22)
    put, count = instances(); g = grids(-50, -8, 46, 88)
    meadow(put, g, (-7.4, -11), lambda x, y: .7 + .5 * min(1, max(0, (x - edge(y)) / 9)))
    grow(put, g) if new else lawn(put, g)
    return count


def house(s, x, y0, y1, h, wall, seed, jetty=.9, z=0):
    """A row house on side s (-1 left, 1 right); its front stands on x and looks at the street."""
    r = random.Random(seed); d = 14; ym, l = (y0 + y1) / 2, y1 - y0
    ston, plas = (walls("king_stone", (1.0, .86, .68)) if z == 0 else walls("king_stone", (.78, .66, .62))), material("plaster%d" % (wall[1] * 99), wall, "plain", .9, mix(wall, (.3, .24, .2), .35), bump=.15)
    bm, glass = material("beam", TIMBER, "wood"), material("glass", rgb(50, 48, 58), rough=.2, bump=0)
    base = 9.4; hole = y0 + l * r.uniform(.3, .68); dw = 4.2
    box((x + s * d / 2, (y0 + hole - dw / 2) / 2, z + base / 2), (d, hole - dw / 2 - y0, base), ston); box((x + s * d / 2, (y1 + hole + dw / 2) / 2, z + base / 2), (d, y1 - hole - dw / 2, base), ston)
    box((x + s * d / 2, hole, z + (base + 7.6) / 2), (d, dw, base - 7.6), ston); box((x + s * 1, hole, z + 3.8), (.4, dw, 7.6), material("door", rgb(94, 62, 46), "plank", 1.1, rgb(74, 48, 38)))
    box((x - s * .55, hole, z + .25), (1.9, dw + 1, .5), material("kerb", rgb(136, 128, 120), "plain", 2)); box((x - s * .05, hole, z + 7.8), (.5, dw + 1.6, .7), bm)
    for yy in ([hole + 5.4] if hole + 7.4 < y1 else []) + ([hole - 5.4] if hole - 7.4 > y0 else []):
        box((x - s * .03, yy, z + 5.9), (.2, 2.6, 3), glass)
        for e in (-1, 1): box((x - s * .16, yy + e * 1.4, z + 5.9), (.3, .3, 3.6), bm); box((x - s * .16, yy, z + 5.9 + e * 1.65), (.3, 3, .3), bm)
        box((x - s * .16, yy, z + 5.9), (.2, .2, 3), bm)
    fx = x - s * jetty; box((x + s * (d - jetty) / 2, ym, z + base + (h - base) / 2), (d + jetty, l, h - base), plas)
    for hh in (base + .25, base + (h - base) * .52, h - .3): box((fx - s * .08, ym, z + hh), (.42, l + .3, .6), bm)
    k = max(2, round(l / 4.6))
    for i in range(k + 1): box((fx - s * .08, y0 + .25 + (l - .5) * i / k, z + (base + h) / 2), (.36, .52, h - base), bm)
    for i in range(k):
        yy = y0 + .25 + (l - .5) * (i + .5) / k
        for j in (0, 1):
            zz = z + base + (h - base) * (.27 + .5 * j)
            if r.random() < .6: box((fx + s * .05, yy, zz), (.3, 2, 2.9), glass); [box((fx - s * .12, yy + e * 1.45, zz), (.2, .9, 3), material("shutter", rgb(84, 92, 88), "plank", 1.5)) for e in (-1, 1)]
            elif r.random() < .6: beam((fx - s * .1, yy - 1.9, zz - 2), (fx - s * .1, yy + 1.9, zz + 2), .22, bm, 4)
    for i in range(int(l / 2.4) + 1): beam((x + s * .3, y0 + .5 + i * 2.4, z + base - .15), (fx - s * .5, y0 + .5 + i * 2.4, z + base - .15), .2, bm, 4)
    rf = material("tiles", rgb(120, 72, 58), "plank", .8, rgb(98, 60, 52)) if z == 0 else material("slate", rgb(96, 78, 100), "plank", .8, rgb(78, 64, 86)); rh = 7 + 3 * r.random()
    solid([(fx - s * 1.4, y0 - .5, z + h - .5), (fx - s * 1.4, y1 + .5, z + h - .5), (x + s * d * .5, y1 + .5, z + h + rh), (x + s * d * .5, y0 - .5, z + h + rh), (x + s * d, y0, z + h - .5), (x + s * d, y1, z + h - .5)], [(0, 1, 2, 3), (3, 2, 5, 4), (0, 3, 4), (1, 5, 2)], rf)


def awning(s, x, y, w, col, z=7.4):
    sheet(lambda u, v: (x - s * 4.2 * v, y + (u - .5) * w, z - 1.5 * v - .35 * math.sin(math.pi * v) - .15 * abs(math.sin(u * 9)) * v), 18, 6, material("aw%d" % (col[0] * 99), col, "plain", 1.4, mix(col, (.2, .15, .12), .35), bump=0))
    for e in (-.5, .5): beam((x - s * 4.1, y + e * w, 0), (x - s * 4.1, y + e * w, z - 1.5), .14, material("beam", TIMBER, "wood"))


def street(mode):
    FOG.update(col=rgb(214, 186, 160), dist=170, start=36, power=.95)
    mid = lambda y: 1.5 * math.sin(y / 17) + 5 * math.sin(max(0, y - 20) / 52) ** 2
    gh = lambda x, y: .1 * math.sin(x / 2.2 + y / 5) + .07 * math.sin(y / 1.7 - x) - .34 * math.exp(-((x - mid(y)) / .8) ** 2) + .012 * abs(x - mid(y)) ** 1.5
    sheet(lambda u, v: (lambda y: (lambda x: (x, y, gh(x, y)))(-16 + 40 * u))(-14 + 130 * v), 160, 300, material("backstreet", (1.0, .9, .76), "ground", img=six("yard"), bump=.6), use=("Paved", .2, 0))
    walls = [rgb(206, 186, 152), rgb(186, 156, 118), rgb(196, 176, 150), rgb(176, 140, 110)]
    for s in (-1, 1):
        y, i = -26, 0
        while y < 104:
            l = R.uniform(13, 19); w = 7.2 + R.uniform(-.9, 1.1); house(s, mid(y + l / 2) + s * w, y, y + l - .05, R.uniform(21, 27), walls[(i + (s > 0)) % 4], i * 7 + s + 3); y += l; i += 1
    awning(1, 7.4, 26, 9, rgb(150, 78, 58)); awning(-1, -6.0, 44, 9, rgb(176, 148, 100)); awning(1, 11, 58, 9, rgb(110, 96, 110))
    for a in ((-5.2, 9.4), (-5.6, 12)): barrel(*a, .1, .95, R.random())
    crate(5.6, 13.5, .1, 2.5, .2); crate(6.1, 17, .1, 2.2, -.1); crate(5.9, 15.4, 2.5, 1.8, .5); barrel(5.3, 21.3, .1, .9)
    for i, (y, z) in enumerate([(33, 17.5), (52, 19)]):  # washing between the houses
        beam((mid(y) - 7, y, z), (mid(y) + 7, y, z - .4), .05, material("rope", rgb(150, 128, 92)), 4)
        for j in range(5): c = [CANVAS, rgb(150, 96, 82), rgb(120, 126, 136)][(i + j) % 3]; sheet(lambda u, v: (mid(y) - 5 + j * 2.2 + 1.6 * u, y + .3 * math.sin(v * 4 + j), z - .2 - 2.8 * v), 3, 6, material("wash%d" % (c[0] * 99), c, bump=0))
    person(mid(30) - 2, 31, 0, .3, rgb(98, 78, 60)); person(mid(62) + 2, 62, 0, 2.6, rgb(80, 84, 92))
    ar = material("arena", rgb(206, 178, 142), "plain", .2, bump=0)  # the Colosseum: open arches with the sky behind them
    for row in range(3):
        for i in range(-7, 8):
            a = i * .13; cx, cy, z0 = 90 * math.sin(a) + 6, 262 - 90 * math.cos(a), 6 + row * 22
            def arch(u, v, W=5.9, r=3.9, H=22): t = math.pi * u; ix, iz = -r * math.cos(t), 12 + r * math.sin(t); k = min(W / max(1e-4, abs(math.cos(t))), (H - 12) / max(1e-4, math.sin(t))); q, zz = ix + (-k * math.cos(t) - ix) * v, iz + (12 + k * math.sin(t) - iz) * v; return (cx + q * math.cos(a), cy + q * math.sin(a), z0 + zz)
            sheet(arch, 12, 1, ar)
            for e in (-1, 1): box((cx + e * 4.9 * math.cos(a), cy + e * 4.9 * math.sin(a), z0 + 6), (2, 2, 12), ar, a)
    stage((1.2, -8.5, 4.4), (-2.6, 12, 2.3), 62, (.3, .34, .8), sunc=(1, .82, .6), power=8, amb=2.0, expo=.3)
    put, count = instances(); g = grids(-10, -9, 16, 80)
    if mode == "new": grow(put, g, (1.2, -8.5))
    return count


def dome(x, y, z, r, mat, top):
    lathe([(0, r * 1.02), (r * .5, r * 1.02), (r * .5, r * 1.12), (r * .62, r * 1.12)], material("drum", rgb(190, 172, 160), "plain", .1, bump=0), (x, y, z), 20)
    lathe([(r * .62 + r * 1.15 * math.sin(a / 10 * math.pi / 2), r * max(.03, math.cos(a / 10 * math.pi / 2)) * 1.05) for a in range(11)], mat, (x, y, z), 20); lathe([(0, r * .16), (r * .35, r * .16), (r * .8, .1)], top, (x, y, z + r * 1.7), 8)


def canal(mode):
    FOG.update(col=rgb(206, 174, 172), dist=260, start=40, power=.95)
    shore = lambda y: -7 + 2.6 * math.sin(y / 11) + 1.3 * math.sin(y / 4.3 + 1)
    def bz(x, y):
        d = x - shore(y); up = min(3.2, max(0, -d) * .3) + .07 * math.sin(x * 1.3 + y) * (d < -1)
        return up if d < 0 else -min(3.4, d * .27)
    sheet(lambda u, v: (lambda y: (lambda x: (x, y, bz(x, y)))(-27 + 40 * u))(-14 + 134 * v), 130, 260, painted("camp", (.8, .82, .72)), use=("Bank", .3, 0))
    solid([(-60, -60, 0), (150, -60, 0), (150, 420, 0), (-60, 420, 0)], [(0, 1, 2, 3)], material("canal", rgb(56, 20, 38), "water", 1, rgb(42, 15, 32), .1, .035), soft=True)
    qu, cap = walls("king_stone", (.80, .68, .64)), material("cap", rgb(186, 170, 156), "plain", 2)
    box((-34, 60, 3), (16, 160, 9), qu); 
    for i in range(38): box((-26.4, -14 + i * 3.6, 7.9), (2.2, 3.5, .9), cap)
    box((60, 90, 2), (30, 260, 11), qu); box((44.8, 90, 7.9), (2, 260, .9), cap)
    bm = material("beam", TIMBER, "wood"); wl = [rgb(204, 178, 150), rgb(190, 150, 126), rgb(182, 160, 146)]
    y = -10
    for i in range(7): l = R.uniform(14, 19); house(-1, -34 - R.uniform(0, 1.5), y, y + l - .05, R.uniform(20, 26), wl[i % 3], i + 40, z=7.5); y += l
    y = 10
    for i in range(9): l = R.uniform(15, 21); house(1, 52 + R.uniform(0, 2), y, y + l - .05, R.uniform(22, 30), wl[(i + 1) % 3], i + 60, z=7.5); y += l
    red, gold = material("domes", rgb(134, 62, 62), "plain", .2, bump=0), material("gold", rgb(214, 172, 96), rough=.4, bump=0)
    box((22, 292, 28), (76, 40, 42), material("drum", rgb(190, 172, 160), "plain", .1, bump=0)); dome(22, 290, 48, 25, red, gold); dome(-14, 280, 34, 11, red, gold); dome(58, 280, 34, 11, red, gold)
    for s in (-1, 1): box((22 + s * 60, 270, 20), (44, 30, 34), material("far", rgb(186, 164, 152), "plain", .1, bump=0))
    # a low bridge closes the reach
    br = material("bridge", rgb(176, 156, 142), "brick", .5, rgb(150, 132, 122), bump=.4)
    def arc(u, v): t = math.pi * u; ix, iz = -13 * math.cos(t), 12 * math.sin(t); top = 15.5 - 3 * abs(2 * u - 1); k = 1 / max(1e-4, abs(math.cos(t))) * 24; ox, oz = max(-26, min(26, -k * math.cos(t) if abs(math.cos(t)) > .3 else ix * 1.8)), top; return (9 + ix + (ox - ix) * v, 150, iz + (oz - iz) * v)
    sheet(arc, 30, 1, br); sheet(lambda u, v: (9 - 13 * math.cos(u * math.pi), 150 + 9 * v, 12 * math.sin(u * math.pi)), 30, 1, material("soffit", rgb(120, 104, 100), bump=0))
    for s in (-1, 1): box((9 + s * 31, 154, 6), (18, 9, 13), br)
    for i in range(5): beam((2.2 + (i % 2) * .5, 14 + i * 24, -3), (2.2 + (i % 2) * .5, 14 + i * 24, 5.6 - .3 * (i % 2)), .42, bm, 8)
    pl = material("crate", rgb(142, 106, 70), "plank", 1.3, rgb(116, 84, 56))  # a low landing
    for i in range(15): box((-9.6 + i * .98, 27 + R.uniform(-.1, .1), 1.25 + R.uniform(-.04, .04)), (.9, 5, .26), pl, R.uniform(-.02, .02))
    for x in (-5, 0, 4.2):
        for e in (-2.2, 2.2): beam((x, 27 + e, -3), (x, 27 + e, 2.3), .26, bm, 7)
    def hull(u, v, k=1): a = (u - .5) * 2; w = 2.1 * (1 - abs(a) ** 2.4); t = (v - .5) * 2; return (6.8 + t * w * (.75 + .25 * abs(t)), 27 + a * 7.6, -.35 + 1.75 * abs(t) ** 2 + .9 * abs(a) ** 3)
    sheet(hull, 24, 10, material("skiff", rgb(96, 62, 50), "plank", .9, rgb(76, 50, 42)))
    for a in (-2.5, 1, 4): box((6.8, 27 + a, .75), (3.2, .8, .16), pl)
    beam((6.8, 19.8, 1.6), (2.4, 14.2, 4.2), .06, material("rope", rgb(150, 128, 92)), 4)
    person(-3.4, 27.4, 1.4, 1.9, rgb(98, 74, 64)); person(-26.3, 52, 8.3, 1.6, rgb(84, 80, 96))
    stage((-14.6, -4, 7.8), (-3, 22, .5), 62, (.34, -.6, .5), sunc=(1, .78, .56), power=7, sky=(rgb(128, 126, 166), rgb(232, 192, 170)), amb=1.15, expo=.25)
    PIERS[:] = [(-2.8, 27, 1, 0, 6.9, 2.5), (6.8, 27, 0, 1, 7.6, 2.1)] + [(2.4, 14 + i * 24, 1, 0, .2, .2) for i in range(5)]
    put, count = instances(); g = grids(-27, -9, 13, 82)
    if mode == "new": grow(put, g)
    else:
        g["kind"] = "".join("-" if h < .35 else k for k, h in zip(g["kind"], g["h"])); lawn(put, g, "B", hgt=.7)
    return count


def winebank(mode):
    """The River of Wine below the vineyards, with its towpath. Today nothing grows on its new ground."""
    WAYS.clear(); PIERS.clear(); FOG.update(col=rgb(206, 172, 166), dist=230, start=45, power=.95)
    shore = lambda y: 3 + 2.4 * math.sin(y / 15) + 1.1 * math.sin(y / 5.3 + 1) + 9 * math.sin(max(0, y - 30) / 75) ** 2
    way = lambda y: shore(y) * .55 - 15
    def bz(x, y):
        d = x - shore(y); w = abs(x - way(y))
        if d > 0: return -min(6, d * .24)
        up = min(3.4, -d * .33); up += .9 * min(1, max(0, way(y) - 6 - x) / 9)
        return up + .07 * math.sin(x * 1.3 + y) * (d < -1) * (w > 5) - .12 * max(0, 1 - w / 6)
    earth = painted("camp", (.86, .80, .70))
    lay = lambda u0, u1, use, mat: sheet(lambda u, v: (lambda y: (lambda x: (x, y, bz(x, y)))(u0(y) + (u1(y) - u0(y)) * u))(-14 + 190 * v), 60, 300, mat, use=use)
    lay(lambda y: way(y) + 5, lambda y: shore(y) + 30, ("Bank", .35, 0), earth)
    lay(lambda y: way(y) - 5, lambda y: way(y) + 5, None, painted("camp", (.98, .90, .78)))
    lay(lambda y: -64, lambda y: way(y) - 5, ("Grass", 0, 0), earth)
    solid([(-60, -60, 0), (230, -60, 0), (230, 620, 0), (-60, 620, 0)], [(0, 1, 2, 3)], material("canal", rgb(56, 20, 38), "water", 1, rgb(42, 15, 32), .1, .035), soft=True)
    st, cap = material("vwall", rgb(150, 134, 116), "brick", .5, rgb(122, 108, 96), bump=.5), material("cap", rgb(168, 152, 134), "plain", 2)
    soil, post = material("vsoil", rgb(104, 78, 58), "plain", 1, rgb(86, 62, 46)), material("beam", TIMBER, "wood")
    leaf = [rgb(96, 98, 48), rgb(138, 90, 46), rgb(116, 54, 42), rgb(118, 108, 54)]
    r = random.Random(4)
    from wood_places import crown, join, leafmat, obj, spray  # leaves, not balls
    cm, sm = leafmat("crownleaf"), leafmat("sprayleaf", .5)
    tall = [join(f"po{i}", crown(10 + i, 34), [cm], True) for i in range(2)]; airy = [join(f"pa{i}", spray(20 + i, 30000, (10 + i, 34, .8)), [sm], False) for i in range(2)]
    bush, loose = [join(f"vi{i}", crown(50 + i, 13), [cm], True) for i in range(3)], [join(f"vl{i}", spray(60 + i, 1600, (50 + i, 13, 2.2)), [sm], False) for i in range(3)]
    def vine(x, y, z, w, c):
        k = r.randrange(3); M = Matrix.Translation((x, y, z)) @ Matrix.Rotation(r.random() * T, 4, "Z") @ Matrix.Diagonal((w, w, w * .9, 1)); obj(bush[k], M, c, True); obj(loose[k], M, c, True)
    for k in range(3):  # terraces
        x = -38 - k * 16; z = 4 + k * 7
        box((x - 40, 90, z + 1.5), (80, 240, 8), soil); box((x, 90, z + 1.6), (1.6, 240, 8.2), st); box((x + .1, 90, z + 5.9), (2.1, 240, .5), cap)
        for row in range(2):
            for i in range(54):
                y = -12 + i * 3.1; vine(x - 4 - row * 6, y, z + 8.2, 4.4 + r.uniform(-.4, .6), leaf[r.randrange(4)])
                if i % 3 == 0: beam((x - 4 - row * 6, y, z + 5), (x - 4 - row * 6, y, z + 10.3), .16, post, 5)
    for k in range(6):  # the other bank
        x = 74 + k * 13; z = 1 + k * 6.5
        box((x + 50, 170, z), (100, 460, 7), soil); box((x, 170, z + .2), (1.6, 460, 7.2), st)
        for i in range(90): vine(x + 5, -20 + i * 4.6, z + 5, 6.4, leaf[r.randrange(4)])
    for i, (x, y) in enumerate([(-25, 40), (-24, 64), (-22, 92), (-20, 124), (-17, 160), (62, 60), (64, 128), (66, 200)]):
        h = 34 + (i * 7) % 9; z = 4; beam((x, y, z - 1), (x, y, z + 8), .8, material("bark", rgb(92, 76, 62), "wood", .5, rgb(58, 47, 40), bump=.8), 8)
        M = Matrix.Translation((x, y, z + 5 + h * .47)) @ Matrix.Rotation(i * 1.3, 4, "Z") @ Matrix.Diagonal((9.5, 9.5, h * 1.08, 1)); obj(tall[i % 2], M, rgb(70, 84, 46), True); obj(airy[i % 2], M, rgb(78, 92, 48), True)
    def hull(u, v): a = (u - .5) * 2; w = 4.2 * (1 - abs(a) ** 3); t = (v - .5) * 2; return (shore(70) + 20 + t * w * (.75 + .25 * abs(t)), 70 + a * 17, -.6 + 3.2 * abs(t) ** 2 + 1.6 * abs(a) ** 3)
    sheet(hull, 24, 10, material("barge", rgb(104, 68, 50), "plank", .9, rgb(80, 52, 40)))
    for i in range(4): barrel(shore(70) + 20 + (-1) ** i * 1.3, 62 + i * 4.2, 0, 1.15)
    for i, (x, y, q) in enumerate([(-1.5, 15, 1.1), (1.5, 17.5, .8), (3, 46, 1.6), (6, 52, 1.0)]): blob((x, y, bz(x, y) + .1), q, material("rock", rgb(112, 106, 102), "plain", .8, rgb(84, 80, 70)), i, .6)
    person(way(58) - 1, 58, bz(way(58), 58), 2.8, rgb(104, 76, 58)); person(way(62) + 2, 63, bz(way(62), 62), 3.3, rgb(80, 82, 92))
    far = material("far", rgb(186, 164, 152), "plain", .1, bump=0)  # Vessina's church
    for x in (-2, 30): lathe([(0, 6), (70, 5.4), (71, 6.4), (118, .2)], far, (x, 345, 0), 8)
    box((14, 352, 22), (26, 40, 44), far); sheet(lambda u, v: (14 + (u - .5) * 26, 332 + 40 * v, 44 + 16 * (1 - abs(2 * u - 1))), 2, 1, far)
    stage((-8, -9, 8.4), (0.5, 30, 1.9), 64, (-.55, .5, .36), sunc=(1, .78, .56), power=7, sky=(rgb(124, 122, 162), rgb(232, 190, 164)), amb=1.25, expo=.25, soft=1.2)
    FLOWS[:] = [1]; put, count = instances(); g = grids(-37, -9, 34, 110)
    # as in the game: the bank's own plants near the wine, the meadow from 2.8 studs above it
    if mode == "new":
        grow(put, g, (-8, -9)); FLOWS.clear()
        g["kind"] = "".join("G" if k == "G" or (k == "B" and h > 2.8) else "-" for k, h in zip(g["kind"], g["h"]))
        WAYS[:] = [(way(y), y, 0, 1, 6, 5, 5) for y in range(-6, 110, 10)]
        real_meadow(put, g, (-5770, 2640), False, None, (-8, -9)); WAYS.clear()
    return count


def oak(x, y, r, h, seed, mossy=False):
    q = random.Random(seed); bark, leaf = material("bark", rgb(92, 76, 62), "mossy" if mossy else "wood", .5, rgb(58, 47, 40), bump=.8), material("crown", rgb(74, 92, 46), "plain", .5, rgb(48, 64, 36), bump=.6)
    lean = q.uniform(-2, 2); z = gz(x, y)
    pts = [(x, y, z - .6), (x + lean * .15, y, z + 2), (x + lean * .4, y, z + h * .45), (x + lean, y, z + h)]
    for (a, b), (p, w) in zip(zip(pts, pts[1:]), ((r * 1.55, r * 1.05), (r * 1.05, r * .85), (r * .85, r * .45))): beam(a, b, p, bark, 11, w)
    for i in range(7): a = i / 7 * T + q.random() * .5; beam((x + math.cos(a) * r * .7, y + math.sin(a) * r * .7, z + 1.5), (x + math.cos(a) * r * 2.9, y + math.sin(a) * r * 2.9, gz(x + math.cos(a) * r * 2.9, y + math.sin(a) * r * 2.9) - .25), r * .42, bark, 7, r * .12)
    for i in range(6):
        a = i * 1.05 + q.random(); t = q.uniform(.62, .95); s = (x + lean * t, y, z + h * t); e = (s[0] + math.cos(a) * h * .34, s[1] + math.sin(a) * h * .34, s[2] + h * q.uniform(.1, .28)); beam(s, e, r * .34, bark, 7, r * .1); blob(e, h * q.uniform(.13, .19), leaf, seed * 9 + i, .55)
    blob((x + lean, y, z + h * 1.12), h * .2, leaf, seed * 9 + 8, .6)


def gz(x, y): return .9 * math.sin(x / 13 + 1) * math.cos(y / 17) + .35 * math.sin(x / 5 + y / 6)


def log(x, y, l, r, yaw):
    c, s = math.cos(yaw) * l / 2, math.sin(yaw) * l / 2; z = gz(x, y) + r * .6
    beam((x - c, y - s, z), (x + c, y + s, z + .2), r, material("bark", rgb(92, 76, 62), "mossy", .5, rgb(58, 47, 40), bump=.8), 11, r * .8)


def edge(mode):
    """Where the golden road passes a wood: road, pebbles, trodden earth, short grass, tall grass, ferns, trees."""
    new = mode == "new"
    FOG.update(col=rgb(150, 138, 136), dist=170, start=40, power=.95)
    X0, HALF = 22, 21
    h = lambda x, y: gz(x, y) * min(1, max(0, (abs(x - X0) - HALF - 1) / 16)) ** 1.4 * 1.3
    out = lambda ma, X, Y: ma("DIVIDE", ma("SUBTRACT", ma("SUBTRACT", ma("ABSOLUTE", ma("SUBTRACT", X, X0), 0), HALF), 3.5), 12)
    ground = painted("camp") if False else material("verge", (1.05, 1.0, .95), "ground", img=os.path.join(PAINT, "wide", "camp.png"), bump=.35, blend=(os.path.join(PAINT, "wide", "wood.png"), (1.7, 1.62, 1.5), out)) if new else material("woodsoil", rgb(74, 80, 46), "plain", 1, rgb(58, 62, 38))
    for s in (-1, 1): sheet(lambda u, v: (lambda x, y: (x, y, h(x, y)))(X0 + s * (HALF - .5 + (62 * u if s < 0 else 60 * u)), -14 + 170 * v), 100, 200, ground, use=("Grass", 0, 0))
    sheet(lambda u, v: (X0 + (u - .5) * 2 * HALF, -14 + 170 * v, .22 - .16 * (2 * u - 1) ** 2), 20, 60, material("goldroad", (.9, .88, .86), "ground", img=GOLD, bump=.5), use=("Paved", .7, 0))
    r = random.Random(3)
    for i in range(260):  # pebbles and small stones the wheels threw aside, half sunk
        s = r.choice((-1, 1)); d = r.random() ** 1.7 * 4.5; x, y = X0 + s * (HALF - .3 + d), r.uniform(-8, 90); q = r.uniform(.10, .30); blob((x, y, h(x, y) + q * .1), q, material("peb%d" % (i % 3), [rgb(120, 112, 104), rgb(104, 98, 94), rgb(132, 120, 104)][i % 3], "plain", 2), i, .6)
    for i, (x, y, rr, hh) in enumerate([(-27, 19, 2.1, 36), (-25, 40, 2.2, 36), (-38, 28, 2.4, 38), (-21, 62, 2, 36), (-36, 60, 2.2, 38), (-24, 88, 2.2, 38), (-44, 84, 2, 36), (-22, 116, 2.2, 40), (-46, 112, 2.2, 38), (66, 74, 2.1, 36), (60, 92, 2.3, 38), (72, 80, 2, 36), (61, 124, 2.2, 40), (-50, 46, 2.2, 38), (-30, 140, 2, 38), (-52, 150, 2.2, 38), (-60, 120, 2, 38), (-62, 80, 2, 36), (74, 110, 2, 38), (64, 146, 2, 38), (-24, 150, 2, 38)]): oak(x, y, rr, hh, i + 21, new)
    log(-17, 26, 13, 1.1, 1.1)
    person(8, 46, .2, 2.9, rgb(88, 68, 52), cape=rgb(86, 58, 44)); person(12, 49, .2, 3.3, rgb(74, 78, 88))
    stage((5, -10, 6.4), (-5.5, 28, 3.4), 64, (.6, .62, .42), sunc=(1, .80, .56), power=7.5, sky=(rgb(120, 112, 152), rgb(206, 174, 160)), amb=1.35, expo=.2, soft=1.2, top=.34)
    WAYS[:] = [(X0, 60, 0, 1, 90, HALF, 12)]
    put, count = instances(); g = grids(-46, -9, 70, 100)
    real_meadow(put, g, (-2989, 3002), True, None if new else "fd2bd04", (5, -10))
    return count


def wood(mode):
    WAYS.clear()
    FOG.update(col=rgb(146, 136, 134), dist=135, start=30, power=.95)
    sheet(lambda u, v: (lambda x, y: (x, y, gz(x, y)))(-60 + 120 * u, -14 + 170 * v), 150, 200, painted("wood", (1.7, 1.62, 1.5)) if mode == "new" else material("woodsoil", rgb(74, 80, 46), "plain", 1, rgb(58, 62, 38)), use=("Grass", 0, 0))
    for i, (x, y, r, h) in enumerate([(-13, 15, 2.1, 34), (11.5, 23, 2.5, 38), (-4, 42, 2, 36), (24, 40, 2, 34), (-27, 34, 2.3, 36), (8, 62, 2.2, 38), (-19, 66, 2, 36), (30, 72, 2.4, 40), (-40, 58, 2, 34), (-6, 90, 2.2, 38), (17, 96, 2, 36), (-34, 92, 2.2, 38), (42, 100, 2.2, 38), (-14, 120, 2.2, 40), (28, 124, 2.2, 40), (4, 134, 2, 36), (-48, 124, 2, 36), (54, 60, 2, 36), (-56, 84, 2, 34)]): oak(x, y, r, h, i + 3, mode == "new")
    for i, (x, y, r) in enumerate([(5, 13, 1.5), (6.8, 14.6, .9), (-19, 27, 1.9), (17, 33, 1.4), (-9, 55, 2)]): blob((x, y, gz(x, y) + r * .1), r, material("rock", rgb(118, 116, 108), "plain", .8, rgb(82, 92, 58)), i, .7)
    if mode == "new": log(9, 33, 17, 1.2, 2.7)
    person(1.5, 44, gz(1.5, 44), 2.9, rgb(88, 68, 52), cape=rgb(86, 58, 44))
    stage((-1, -9, gz(-1, -9) + 5.4), (0, 22, 3.4), 62, (.62, .60, .5), sunc=(1, .82, .58), power=6.5, sky=(rgb(120, 112, 152), rgb(200, 172, 160)), amb=1.5, expo=.2, soft=1, top=.3)
    put, count = instances(); g = grids(-46, -9, 46, 100)
    if mode == "new": real_meadow(put, g, (-2400, 3040), True, None, (-1, -9))
    else: real_meadow(put, g, (-2400, 3040), True, "fd2bd04", (-1, -9))
    return count


PATCHES = "/mnt/project-files/world-surfaces/meadow-brewham/src/MeadowMap.lua"


def patched(path, at):
    """The ground in the colours of the drawn patch map (art style thread), and the same map for the grass."""
    import subprocess, numpy as np, ground_scenes
    text = open(path).read().replace("--!native", "").replace("export type", "type")
    src = f"local M = (function()\n{text}\nend)()\n"
    ground_scenes.MAP = f"L.setMap((function()\n{text}\nend)())"
    p = os.path.join(OUT, "patches.lua"); W, H = 600, 700  # two dots a stud, from (0, 0) up and round again
    open(p, "w").write(src + f"for j = 0, {H - 1} do for i = 0, {W - 1} do local x, y = i / 2, j / 2 if x > 150 then x -= 300 end if y > 330 then y -= 350 end local r, g, b = M.colour({at[0]} - 14 + x, {at[1]} - 132 + y) print(string.format('%.3f %.3f %.3f', r, g, b)) end end")
    a = np.array(subprocess.check_output([ground_scenes.LUAU, p], text=True).split(), float).reshape(H, W, 3)
    img = bpy.data.images.new("patches", W, H); img.pixels = np.concatenate([a, np.ones((H, W, 1))], 2).ravel().tolist()
    img.filepath_raw = os.path.join(OUT, "patches.png"); img.file_format = "PNG"; img.save()
    return material("patchland", (.62, .62, .54), "ground", img=img.filepath_raw, tile=(300, 350), bump=.0)


def country(at, green, rock, sky, fog, patches=None, sunc=(1, .84, .62), power=6, amb=1.25):
    """Open country round a sleeping boulder crab, at the spot of the map where it lies. The ground is one flat green, as the map paints it."""
    def draw(mode):
        WAYS.clear(); FOG.update(col=fog, dist=330, start=60, power=1)
        g0 = tuple(v + (sum(green) / 3 - v) * (.45 if mode == "new" else 0) for v in green)  # the ground follows the same softer look
        soil = material("land", tuple(v * .8 for v in g0), "plain", .3, tuple(v * .66 for v in g0))
        if patches and mode == "new": soil = patched(patches, at)
        h = lambda x, y: gz(x * .5, y * .5) * 1.6
        sheet(lambda u, v: (lambda x, y: (x, y, h(x, y)))(-150 + 300 * u, -14 + 330 * v), 100, 110, soil, use=("Grass", 0, 0))
        blob((14, 132, h(14, 132) + 13), 34, material("crab", rock, "plain", .12, tuple(v * .6 for v in rock)), 4, .62)
        person(-9, 34, h(-9, 34), 2.9, rgb(88, 68, 52), cape=rgb(86, 58, 44)); person(-6, 37, h(-6, 37), 2.6, rgb(74, 78, 88))
        stage((0, -10, h(0, -10) + 9.5), (2, 60, 5.5), 64, (-.7, .35, .42), sunc=sunc, power=power, sky=sky, amb=amb, expo=.2, soft=1.2, top=.4)
        put, count = instances(); g = grids(-120, -9, 120, 230, .5)
        real_meadow(put, g, (at[0] - 134, at[1] - 141), False, None if mode == "new" else "fd2bd04", (0, -10))
        return count
    return draw


VIOLET = (rgb(120, 112, 152), rgb(206, 180, 166))
SCENES = dict(meadow=country((-7936, -3384), rgb(74, 92, 40), rgb(128, 122, 112), VIOLET, rgb(168, 158, 160), PATCHES),
              shore=country((-8608, 1976), rgb(92, 88, 48), rgb(150, 92, 68), VIOLET, rgb(176, 156, 150)),
              moor=country((-7808, -12680), rgb(84, 82, 50), rgb(82, 92, 104), VIOLET, rgb(150, 148, 160)),
              hills=country((2768, -9976), rgb(70, 66, 54), rgb(62, 66, 72), VIOLET, rgb(134, 130, 142)), edge=edge, camp=camp, street=street, canal=canal, winebank=winebank, wood=wood)
from wood_places import PLACES  # the Old War Wood's stretch
SCENES.update(PLACES)
