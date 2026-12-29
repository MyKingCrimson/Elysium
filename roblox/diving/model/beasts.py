"""The great animals of the deep, held to the look of the game's monsters: heavy, strange, built for how each one lives, pale bone and ink, painted hard edges, real eyes under lids.
Needs kit, sculpt. Snout to -Z, studs. Public: BEASTS = {name: maker(cell)}, tris(name). `cell` = size of the painted patches of a picture; 0 gives the light mesh itself."""
import math
import numpy as np
from kit import Mesh, _ico, fan, join, noise, outward, quads, rot
from sculpt import Clay, curve

unit = lambda v: np.asarray(v, float) / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
step = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1)
BONE, ASH, INK, NIGHT = np.array((.86, .82, .71)), np.array((.55, .55, .50)), np.array((.185, .205, .225)), np.array((.075, .08, .09))
COUNT = {}


def lay(c, k, over):
    """`over` painted on `c` where k is 1."""
    k = np.asarray(k, float)[..., None]; return c * (1 - k) + np.asarray(over) * k


class Beast:
    def __init__(self, name, cell): self.parts, self.cell, self.name = [], cell, name; COUNT[name] = 0

    def add(self, m, paint, hard=.62):
        """paint(P, N, U) -> colours, asked at every corner of the small patches, so an edge of colour is as crisp as a brush leaves it."""
        COUNT[self.name] += m.tris; T = np.concatenate([m.P, m.N, m.U], 1).reshape(-1, 3, 8); f = unit(np.cross(T[:, 1, :3] - T[:, 0, :3], T[:, 2, :3] - T[:, 0, :3])); T[:, :, 3:6] = unit(f[:, None] * hard + T[:, :, 3:6] * (1 - hard))
        if self.cell:
            for _ in range(6):
                e = np.linalg.norm(T[:, :, :3] - np.roll(T[:, :, :3], 1, 1), axis=2); big = e.max(1) > self.cell
                if not big.any(): break
                D = T[big]; k = e[big].argmax(1); r = np.arange(len(D)); a, b, c = D[r, (k + 2) % 3], D[r, k], D[r, (k + 1) % 3]; h = (a + b) / 2  # cut the longest side
                T = np.concatenate([T[~big], np.stack([a, h, c], 1), np.stack([h, b, c], 1)])
            pass
        q = T.reshape(-1, 8); C = np.asarray(paint(q[:, :3], q[:, 3:6], q[:, 6:]))
        q = T.reshape(-1, 8); self.parts.append(Mesh(q[:, :3], q[:, 3:6], q[:, 6:], C, m.mat))

    def both(self, m, paint, hard=.62):
        self.add(m, paint, hard); P = (m.P * (-1, 1, 1)).reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); N = (m.N * (-1, 1, 1)).reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); self.add(Mesh(P, N, m.U.reshape(-1, 3, 2)[:, ::-1].reshape(-1, 2), None, m.mat), paint, hard)

    def out(self): return join(self.parts)


def round_(rows, n=8, sides=7, flat=1.0, up=(0, 1, 0), mat="fish"):
    """A bent, tapering limb; U = (along, round: 0 above, .5 below)."""
    q = curve(rows, n); p = q[:, :3]; t = unit(np.gradient(p, axis=0)); a = np.arange(sides + 1) / sides * 2 * math.pi; R = []; u = unit(np.asarray(up, float) - t[0] * (np.asarray(up, float) @ t[0]))
    for i in range(n): u = unit(u - t[i] * (u @ t[i])); w = np.cross(u, t[i]); R.append(p[i] + max(q[i, 3], .01) * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w * flat))
    R = np.array(R); R[:, -1] = R[:, 0]; return outward(quads(R, n - 1, sides, np.stack(np.meshgrid(np.linspace(0, 1, n), a / 6.2832, indexing="ij"), -1), mat))


def blade(base, way, side, L, W, bend=0.0, shape=(.4, 1, .8, .4, 0), fold=.16, mat="fish"):
    """A flat feather or fin with a raised rib; U = (along, across -1..1)."""
    way = unit(way); side = np.asarray(side, float); side = unit(side - way * (side @ way)); n = np.cross(way, side); u = np.linspace(0, 1, len(shape)); c = np.asarray(base) + way * (u * L)[:, None] + n * (bend * L * u ** 2)[:, None]; w = np.array(shape)[:, None] * W / 2
    return quads(np.stack([c - side * w - n * w * fold, c, c + side * w - n * w * fold], 1), len(shape) - 1, 2, np.stack(np.meshgrid(u, [-1, 0, 1], indexing="ij"), -1), mat)


def bands(along, P, N, back=None, dark=None, wide=2.6):
    """Tapering stripes that run down from a dark back and end in points, each with a pale edge."""
    w = along + noise(P * .9 + 3, 2.2, 2) * 1.1; t = np.abs((w / wide) % 1 - .5) * 2; h = .16 + .74 * step(-.35, .95, N[:, 1]); C = np.tile(ASH if back is None else back, (len(P), 1)); C = lay(C, t < h, BONE * .80); return lay(C, t < h - .16, INK * 1.15 if dark is None else dark)


def mosaic(P, size, seed, edge):
    """0 in the seams, 1 on the plates: cells of uneven size, and a number for each cell."""
    g = np.random.default_rng(seed); q = P.reshape(-1, 3); i0 = np.floor(q / size); best = np.full((len(q), 2), 1e9); who = np.zeros(len(q))
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i0 + (dx, dy, dz); h = np.stack([np.modf(np.abs(np.sin(c @ np.array(k) + seed) * 43758.5))[0] for k in ((127.1, 311.7, 74.7), (269.5, 183.3, 246.1), (113.5, 271.9, 124.6))], 1); d = np.linalg.norm(q - (c + .1 + .8 * h) * size, axis=1)
                near = d < best[:, 0]; best[:, 1] = np.where(near, best[:, 0], np.minimum(best[:, 1], d)); best[:, 0] = np.where(near, d, best[:, 0]); who = np.where(near, h[:, 0], who)
    return step(0, edge, (best[:, 1] - best[:, 0]) / size), who


def horn(tone=(.40, .37, .32), tip=BONE, rings=9):
    return lambda P, N, U: lay(np.asarray(tone) * (.62 + .38 * ((U[:, :1] * rings) % 1 > .28)), U[:, 0] > .72, np.asarray(tip) * 1.02) * (.72 + .28 * step(-.4, .6, N[:, 1:2]))


def tooth(P, N, U): return lay(np.tile((.44, .40, .32), (len(U), 1)), U[:, 0] > .22, BONE * 1.08)


def eye(b, clay, at, way, r, iris=(.86, .56, .16), glow=.0, tilt=0.0, skin=INK):
    """A real eye: ball, iris, upright slit, a heavy lid above and a thin one below."""
    p, n = clay.hit(at, way); p = p - n * r * .50; x = unit(np.cross((0, 1, 0), n)); y = np.cross(n, x); c, s = math.cos(tilt), math.sin(tilt); x, y = x * c + y * s, y * c - x * s; R = np.stack([x, y, n], 1)
    ball = Mesh(_ico(3) @ R.T * r + p, None, None, None, "fish", True)
    def col(P, N, U):
        q = (P - p) @ R / r; d = np.hypot(q[:, 0], q[:, 1]); C = np.tile((.62, .58, .46), (len(P), 1)) * 1.0; C = lay(C, d < .78, np.asarray(iris) * .62); C = lay(C, d < .62, iris); C = lay(C, np.abs(q[:, 0]) < .17 * np.sqrt(np.clip(1 - (q[:, 1] / .66) ** 2, 0, 1)), (.02, .02, .03)); return lay(C, np.hypot(q[:, 0] + .26, q[:, 1] - .30) < .12, (1.3, 1.3, 1.25))
    b.add(ball, col, .1)
    for lo, hi, k in ((.42, 1.75, 1.20), (-1.6, -.62, 1.14)):  # lids: bands of a slightly larger ball
        a, e = np.meshgrid(np.linspace(-1.45, 1.45, 9), np.linspace(lo, hi, 4), indexing="ij"); e = e - .20 * np.cos(a) * (lo > 0) + .10 * a * (lo > 0); q = np.stack([np.sin(a) * np.cos(e * .9), np.sin(e * .9), np.cos(a) * np.cos(e * .9)], 2) * r * k; q[:, 0 if lo > 0 else -1] *= 1.10
        b.add(quads(q @ R.T + p, 8, 3, np.stack(np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 1, 4), indexing="ij"), -1), "fish"), lambda P, N, U: lay(np.tile(np.asarray(skin) * .9, (len(P), 1)), (U[:, 1] < .22) if lo > 0 else (U[:, 1] > .78), np.asarray(skin) * .35), .4)


def hide(clay, P, N, floor=.34):  # light and dark of the folds, and a softer belly
    return (floor + (1 - floor) * clay.open(P, N, (.4, 1.1, 2.4)) ** .85)[:, None]


def scales(P, N):
    """Broad leathery scales, pale seams, a few of them bleached: no stripe anywhere."""
    k, w = mosaic(P * (1, 1, .8), 1.45, 5, .11); base = np.array((.235, .285, .275)); C = base * (.78 + .5 * w)[:, None]; C = lay(C, w > .86, np.array((.44, .46, .38))); return lay(C, step(.25, .6, 1 - k), np.array((.36, .40, .36)))


# ------------------------------------------------------------------------------------------------ the Pilgrim
def pilgrim(cell=.2):
    """An old turtle that still carries the shrine somebody built on its back when it slept on a beach. It swims the same round for ever. It harms nobody; whoever rests in the shrine travels with it."""
    b = Beast("Pilgrim", cell); g = np.random.default_rng(4); c = Clay((-8.5, -5, -19), (8.5, 6.5, 13), .2)
    c.ball((0, .2, 0), (6.4, 2.7, 8.4), 1); c.chain([(0, .2, -6.5, 2.7), (0, .8, -9.2, 2.25), (0, 1.5, -11.6, 2.0)], 1.4)
    c.ball((0, 1.9, -12.6), (1.95, 1.45, 2.3), .9); c.chain([(0, 2.35, -13.2, 1.05), (0, 2.1, -15.2, .82), (0, 1.55, -17.0, .62), (0, .55, -18.3, .30), (0, -.15, -18.5, .10)], .8, False, (.92, 1, 1))  # skull running out into a long hooked beak
    for s in (1, -1):
        c.chain([(s * .55, 3.0, -15.0, .22), (s * 1.35, 3.25, -13.6, .46), (s * 1.75, 2.9, -11.8, .52)], .4); c.chain([(s * .5, 1.35, -16.2, .30), (s * 1.65, 1.35, -13.8, .48), (s * 2.05, 1.5, -11.9, .55)], .45); c.ball((s * 1.55, 2.2, -13.7), (.62, .55, .8), .3, None, True)  # brow, cheekbone, eye hollow between them
        c.chain([(s * 1.75, .45, -11.4, .72), (s * 1.15, .25, -13.6, .50), (s * .2, .1, -16.6, .30)], .5); c.chain([(s * 2.0, .85, -12.6, .13), (s * 1.2, .82, -14.6, .12), (s * .2, .95, -17.4, .10)], .16, True)
        c.cone((s * 1.2, .2, -8.2), (s * 1.5, .1, -11), .7, .4, .8)
        c.chain([(s * 4.6, .0, -4.6, 2.3), (s * 7.2, -.4, -5.4, 1.7)], 1.2); c.chain([(s * 3.6, -.4, 5.6, 1.8), (s * 5.6, -.8, 7.8, 1.3)], 1.1)
    c.chain([(0, -.1, 7.4, 2.0), (0, -.3, 10.4, 1.3), (0, -.2, 13.4, .9)], 1.2)
    def skin(P, N, U):
        C = scales(P, N)
        C = lay(C, (N[:, 1] < -.25) & (P[:, 2] > -11.5), BONE * .92); head = P[:, 2] < -11.6; m = noise(P + 40, 1.5, 2); C = lay(C, head, BONE * 1.02); C = lay(C, head & (np.abs(P[:, 0]) < .30 + .10 * m) & (P[:, 1] > 1.4), INK * 1.3); C = lay(C, head & (np.abs(P[:, 2] + 13.5 - (P[:, 1] - 2) * .8) < .22) & (P[:, 1] < 2.6) & (P[:, 1] > .9), INK * 1.2)
        C = lay(C, (P[:, 2] < -16.2 + .5 * noise(P, .8, 1)), (.36, .33, .29)); return C * hide(c, P, N)
    b.add(c.skin(5200, "fish"), skin)
    # the shell: a dark bowl, and on it plates like broken roofs
    dome = lambda x, z: 4.6 * np.sqrt(np.clip(1 - (x / 7.3) ** 2 - (z / 9.2) ** 2, 0, 1)) + .3
    u, a = np.meshgrid(np.linspace(0, 1, 7), np.arange(25) / 24 * 6.2832, indexing="ij"); X, Z = np.sin(a) * 7.25 * np.sin(u * 1.57), np.cos(a) * 9.15 * np.sin(u * 1.57)
    b.add(outward(quads(np.stack([X, np.maximum(dome(X, Z), .3), Z], 2), 6, 24, np.stack([u, a], 2), "fish"), True), lambda P, N, U: np.tile(np.array((.20, .235, .22)), (len(P), 1)) * (.8 + .5 * noise(P, 1.2, 2)[:, None]))
    slope = lambda x, z, e=.05: unit(np.array((-(dome(x + e, z) - dome(x - e, z)) / (2 * e), 1, -(dome(x, z + e) - dome(x, z - e)) / (2 * e))))
    def scute(x, z, r, seed):  # low, worn, ringed like a cut tree
        q = np.random.default_rng(seed); n = 7; p = np.array((x, float(dome(x, z)), z)); up = slope(x, z); s = unit(np.cross(up, (0, 0, 1))); f = np.cross(s, up); a = np.arange(n + 1) / n * 6.2832 + q.uniform(0, 1); w = q.uniform(.86, 1.12, n + 1); w[-1] = w[0]
        ring = lambda k, y: p + (s * np.sin(a)[:, None] + f * np.cos(a)[:, None]) * (r * k * w)[:, None] + up * y
        R = np.array([ring(1.06, -.5), ring(1.04, .28), ring(.82, .62), ring(.46, .88), ring(.05, 1.0)]); tone = q.uniform(.85, 1.12)
        def col(P, N, U):
            y = U[:, 0]; C = np.tile(np.array((.33, .335, .28)) * tone, (len(P), 1)); C = lay(C, ((y * 7 + noise(P, 1.1, 1) * .5) % 1 < .22) & (y > .2), np.array((.20, .22, .20))); C = lay(C, y > .80, np.array((.50, .48, .37)) * tone)
            return lay(C, (noise(P + 9, 1.9, 2) > .16) & (N[:, 1] > .25), np.array((.26, .38, .31)) * tone) * (.45 + .55 * step(.0, .3, y))[:, None]
        b.add(outward(quads(R, 4, n, np.stack(np.meshgrid(np.linspace(0, 1, 5), np.linspace(0, 1, n + 1), indexing="ij"), -1), "fish")), col, 1.0)
    for i, (z, r) in enumerate([(-7.0, 1.5), (6.9, 1.6)]): scute(0, z, r, i)
    for s in (1, -1):
        for i, (x, z, r) in enumerate([(2.9, -6.0, 1.6), (4.6, -3.4, 1.7), (5.2, -.4, 1.75), (4.9, 2.6, 1.7), (3.3, 5.4, 1.7), (6.3, -2.0, 1.1), (6.5, 1.2, 1.1), (5.6, 4.6, 1.1)]): scute(s * x, z, r, 10 + i + 20 * (s > 0))
    # the shrine: a round floor in steps, pillars that lost their roof, one arch still up
    block = lambda P, N, U: lay(lay(np.array((.80, .80, .72)) * (.82 + .30 * noise(P, 1.3, 2))[:, None], (noise(P + 30, 1.6, 2) > .18) & (N[:, 1] > .1), np.array((.30, .42, .35))), np.abs(noise(P + 5, 1.9, 1)) < .035, np.array((.22, .24, .24))) * (.62 + .38 * step(-.6, .5, N[:, 1:2]))
    from kit import box, lathe
    def stone(m, hard=.9): b.add(Mesh(m.P, m.N, m.U, None, "fish"), block, hard)
    TOP = 4.75
    for r, y0, y1 in ((4.35, 2.6, 4.35), (3.7, 4.2, TOP)): stone(lathe([(r * 1.02, y0), (r, y1), (r * .96, y1 + .06), (0, y1 + .06)], 11, "fish", None, .03).move((0, 0, -.4)))
    for k, h in enumerate((4.9, 5.3, 2.2, 3.6, 5.0, 1.3, 4.1, 2.9)):
        a = k / 8 * 6.2832 + .39; x, z = math.sin(a) * 3.1, math.cos(a) * 3.1 - .4; R = rot(g.uniform(0, 360), g.uniform(-3, 3), g.uniform(-3, 3)); stone(box(1.15, .4, 1.15, "fish", .05).move((x, TOP + .2, z), R)); m = lathe([(.46, .3), (.44, h * .5), (.40, h), (0, h + .1)], 8, "fish", None, .05); m = m if h > 4.8 else m.bend(lambda P: P + np.c_[P[:, 0] * 0, (P[:, 0] * .9 + noise(P, .4, 1) * .4) * (P[:, 1] > h * .9), P[:, 0] * 0]); stone(m.move((x, TOP, z), R), .7)
        if h > 4.8: stone(box(1.2, .42, 1.2, "fish", .05).move((x, TOP + h + .15, z), R))
    p = lambda k: np.array((math.sin(k / 8 * 6.2832 + .39) * 3.1, 0, math.cos(k / 8 * 6.2832 + .39) * 3.1 - .4)); d = p(1) - p(0); stone(box(.95, .72, 3.6, "fish", .08).move((p(0) + p(1)) / 2 + (0, TOP + 5.75, 0), rot(math.degrees(math.atan2(d[0], d[2])), 3.5, 0)))
    stone(box(1.5, 1.2, 1.1, "fish", .07).move((0, TOP + .6, -.4), rot(12))); stone(lathe([(.42, 0), (.40, 3.2), (0, 3.2)], 8, "fish").move((-1.2, TOP + .5, 1.6), rot(64, 86, 0)), .7)  # the altar, a fallen drum
    b.parts.append(Mesh(_ico(2) * .42 + (0, TOP + 1.55, -.4), None, None, np.tile((.95, 1.12, 1.2), (len(_ico(2)), 1)), "glow", True)); COUNT[b.name] += 320
    for k in range(9): a = k * .7; b.parts.append(Mesh(_ico(1) * g.uniform(.10, .17) + (math.sin(a) * 1.7, TOP + .2, math.cos(a) * 1.7 - .4), None, None, np.tile((.7, .85, .92), (240, 1)), "glow", True)); COUNT[b.name] += 80
    for k in range(22):  # a rim of worn points
        a = (k + .5) / 22 * 6.2832; d = np.array((math.sin(a), -.12, math.cos(a))); p = np.array((d[0] * 6.9, .2, d[2] * 8.7)); w = 1.5 + .5 * abs(d[2]); b.add(round_([(*(p - d * .4), .95), (*(p + d * w * .55), .66), (*(p + d * w + (0, -.12, .5)), .08)], 4, 5, .55), lambda P, N, U: lay(np.tile((.34, .36, .35), (len(P), 1)), U[:, 0] > .5, BONE * .8) * (.6 + .4 * step(-.3, .5, N[:, 1:2])))
    reef = lambda col: (lambda P, N, U: np.tile(col, (len(P), 1)) * (.7 + .4 * step(-.3, .7, N[:, 1:2])))
    for x, z, s, col, i in [(4.6, -.9, 2.2, (.80, .60, .34), 1), (-4.5, 2.6, 2.4, (.40, .66, .64), 2), (-4.6, -1.2, 1.9, (.82, .72, .50), 3), (4.8, 3.3, 2.2, (.50, .56, .66), 4), (1.7, 6.0, 1.8, (.80, .60, .34), 5), (-2.0, -5.8, 1.7, (.50, .56, .66), 6), (5.1, -2.2, 1.5, (.40, .66, .64), 7)]:
        m = fan(s * 1.75, (1, 1, 1), i, 3, "fish", .55).move((x, float(dome(x, z)) + .4, z), rot(i * 50, 0, -x * 4)); b.add(m, reef(col))
    for i in range(46): a = g.uniform(0, 6.283); x, z = math.sin(a) * g.uniform(4.2, 6.3), math.cos(a) * g.uniform(4.6, 7.6); p = np.array((x, float(dome(x, z)) + .4, z)); L = g.uniform(1.6, 3.4); b.add(blade(p, (g.normal(0, .3), .9, .8), (1, 0, .3), L, .5, .25, (.5, 1, .9, .7, .1)), lambda P, N, U: np.array((.40, .52, .30)) * (.6 + .6 * U[:, :1]))
    for i in range(26):  # small cold lights that live in the seams of the shell
        x, z = g.uniform(-5.6, 5.6), g.uniform(-7, 7); q = np.array((x, float(dome(x, z)) + .35, z)); r = g.uniform(.10, .24); b.parts.append(Mesh(_ico(1) * r + q, None, None, np.tile(np.array((.45, .95, .90)) * g.uniform(.6, 1.1), (len(_ico(1)), 1)), "glow", True)); COUNT[b.name] += 80
    # flippers: arm, then a blade with torn feathers behind and hooks before
    for rows, W, n in (([(6.6, -.3, -5.3), (9.4, -.5, -6.3), (12.2, -1.0, -5.2), (14.8, -1.7, -2.2), (16.6, -2.3, 1.8)], (1.75, 1.75, 1.45, .95, .08), 11), ([(5.2, -.8, 7.4), (6.8, -1.1, 9.0), (8.0, -1.4, 11.2), (8.5, -1.6, 13.2)], (1.35, 1.45, 1.0, .15), 5)):
        q = [(*p, w) for p, w in zip(rows, W)]; m = round_(q, 11, 10, 1.75, (0, 1, 0)); m = Mesh(m.P, m.N, m.U, None, "fish")
        line = curve(np.array(rows), 40)
        flat = lambda P: np.stack([P[:, 0], line[np.abs(P[:, None, 0] - line[None, :, 0]).argmin(1), 1] + (P[:, 1] - line[np.abs(P[:, None, 0] - line[None, :, 0]).argmin(1), 1]) * .42, P[:, 2]], 1); m = Mesh(flat(m.P), None, m.U, None, "fish", True)
        def arm(P, N, U):
            C = scales(P, N); C = lay(C, N[:, 1] < -.35, BONE * .85); return lay(C, U[:, 0] > .84, INK) * (.6 + .4 * step(-.6, .5, N[:, 1:2]))
        b.both(outward(m), arm)
        for i in range(n):
            t = (i + .8) / n; k = int(t * 39); p = line[k]; d = unit(line[min(k + 1, 39)] - line[max(k - 1, 0)]); w = np.interp(t, np.linspace(0, 1, len(W)), W) * 1.4; back = unit(np.cross(d, (0, 1, 0))); back = back if back[2] > 0 or t > .8 else -back
            b.both(blade(p + back * w * .45 - (0, .12, 0), back + d * (.35 + .8 * t), d, (3.9 - 1.3 * t) * (1 if i % 3 else .70), 1.9, -.10, (.8, 1, .85, .5, .05)), lambda P, N, U: lay(lay(np.tile(INK * 1.5, (len(P), 1)), U[:, 0] > .55, ASH * .85), (np.abs(U[:, 1]) < .16) | (U[:, 0] > .9), BONE * .8))
        for t in ((.42, .62) if n > 5 else (.6,)): k = int(t * 39); p = line[k]; d = unit(line[k + 1] - line[k - 1]); f = -unit(np.cross(d, (0, 1, 0))); f = f if f[2] < 0 else -f; w = np.interp(t, np.linspace(0, 1, len(W)), W) * 1.55; b.both(round_([(*(p + f * w), .5), (*(p + f * (w + .8) + d * .3), .36), (*(p + f * (w + 1.3) + d * 1.1), .04)], 5, 6), horn())
    for s in (1, -1):
        for rows in ([(1.2, 3.2, -12.6, .62), (1.8, 4.3, -11.3, .52), (2.9, 4.9, -9.7, .34), (4.4, 4.7, -8.3, .05)], [(1.9, 2.3, -12.0, .5), (3.1, 2.6, -11.0, .38), (4.4, 2.3, -10.4, .04)], [(1.7, .8, -11.6, .42), (2.8, .5, -10.9, .28), (3.7, -.1, -10.7, .03)]): b.add(round_([(s * r[0], *r[1:]) for r in rows], 8, 7), horn())
        eye(b, c, (s * .3, 2.15, -13.7), (s, .04, -.18), .56, (.95, .66, .22), 0, 0, (.55, .53, .46))
    for i, t in enumerate(np.linspace(0, 1, 7)): z = 7.5 + t * 8.0; b.add(round_([(0, 1.5 - t * 1.6, z, .55 - .3 * t), (0, 2.5 - t * 1.8, z + .8, .3 - .14 * t), (0, 2.8 - t * 1.9, z + 1.6, .03)], 5, 5, .5), horn())
    b.add(round_([(0, -.2, 12.6, .98), (.2, -.3, 15.2, .70), (.7, .0, 17.6, .48), (1.5, .5, 19.6, .30)], 9, 7), lambda P, N, U: scales(P, N) * (.6 + .4 * step(-.6, .4, N[:, 1:2])))
    for i in range(7): t = (i - 3) / 3; b.add(blade((1.4, .45, 19.3), (.45 + .12 * t, .9 * t, 1), (0, 1, 0), 4.6 - 1.2 * abs(t), 1.25, .12, (.35, .9, 1, .7, .05)), lambda P, N, U: lay(lay(np.tile(INK * 1.4, (len(P), 1)), U[:, 0] > .5, np.array((.46, .40, .30))), U[:, 0] > .84, BONE * .85))
    return b.out()


# ------------------------------------------------------------------------------------------------ the Shroud
def shroud(cell=.2):
    """A ray as wide as a house front. It comes from above and folds over what it takes, so all of it is wing: an arm, four long fingers, and cloth torn by everything that fought back."""
    b = Beast("Shroud", cell); c = Clay((-9, -3.4, -9.5), (9, 4, 9), .17)
    c.ball((0, .1, -.6), (2.9, 1.45, 5.6), 1); c.cone((0, .5, -4.0), (0, .3, -6.2), 1.7, 1.15, .9, False, (1.35, 1, 1)); c.cone((0, .5, 2), (0, .3, 8.6), 1.5, .72, 1.0)
    for s in (1, -1):
        c.chain([(s * 1.6, .7, -3.2, 1.75), (s * 4.4, 1.5, -4.3, 1.62), (s * 8.6, 2.9, -4.7, 1.05)], 1.0); c.chain([(s * 1.0, 1.1, 1.6, .9), (s * 3.2, 1.35, -.9, 1.15), (s * 6.6, 2.1, -3.4, .75)], .8); c.chain([(s * .9, .8, 3.8, .7), (s * 3.4, 1.0, 1.6, .75), (s * 5.8, 1.7, -1.4, .45)], .6); c.chain([(s * 1.2, -.3, 1.4, .8), (s * 3.6, .3, -1.4, 1.1), (s * 7.0, 1.7, -3.9, .7)], .8); c.cone((s * 1.1, 1.35, 2.6), (s * 1.6, 1.4, -2.4), .5, .7, .8)
        c.cone((s * .7, 1.5, -6.2), (s * 2.5, 1.45, -4.2), .30, .50, .45); c.ball((s * 2.15, .85, -5.0), .56, .4, None, True)
        for k in range(5): c.cone((s * 1.0, -1.25 + .03 * k, -2.6 + k * .95), (s * 2.4, -.95, -2.9 + k * .95), .13, .11, .15, True)
    c.ball((0, -.45, -6.6), (1.7, .42, 1.1), .3, None, True)  # the mouth, low
    def skin(P, N, U):
        top = N[:, 1] > -.12; k = noise(P * (1, 1, .55) + 5, 2.2, 2); C = lay(np.tile(BONE * .86, (len(P), 1)), top, INK * 1.15); C = lay(C, top & (k > .20), INK * 1.9); x, z = np.abs(P[:, 0]), P[:, 2]
        C = lay(C, top & (x < .55 - .03 * np.abs(z)) & (z > -3), NIGHT * 1.4); mask = (z < -3.5 - .25 * x) & (P[:, 1] > -.2) & (x < 3.2); C = lay(C, mask, BONE * 1.04); C = lay(C, mask & (np.hypot(x - 1.55, (z + 4.9) * .7) < .62 + .15 * k), INK * .9); C = lay(C, mask & (x < .16 + .10 * (z + 6.4)) & (z > -6.0), INK)
        slit = ~top & (np.abs(((z + 2.6 + .2 * (x - 1)) / .95 + .5) % 1 - .5) < .13) & (x > .9) & (x < 2.5) & (z > -3.2) & (z < 1.8); C = C * hide(c, P, N); return lay(C, slit, (.42, .78, .86))
    b.add(c.skin(3600, "fish"), skin)
    # wing: rows from the leading edge back to a torn hem hung between the fingers
    lead = curve([(1.6, .6, -4.6), (5.2, 1.5, -5.3), (9.0, 3.0, -5.2), (13.2, 3.6, -2.8), (17.0, 2.6, 1.4), (20.0, .4, 6.4)], 25); hem = curve([(1.0, .1, 7.2), (4.2, .5, 7.6), (7.8, 1.3, 8.8), (11.4, 1.5, 10.0), (15.4, 1.0, 11.0), (20.1, .3, 6.9)], 25)
    F = [(.18, 1.10), (.42, 1.14), (.66, 1.20), (.88, 1.30)]; s_ = np.linspace(0, 1, 25); g = np.random.default_rng(6)
    pull = np.min([np.abs(s_ - f) for f, _ in F] + [s_ * 1.4, (1 - s_) * 1.5], 0); hem = lead + (hem - lead) * (1.06 - 2.3 * pull ** .8 * .62 + g.normal(0, .035, 25))[:, None]
    v = np.linspace(0, 1, 9); W = lead[:, None] * (1 - v[None, :, None]) + hem[:, None] * v[None, :, None]; W[..., 1] += .75 * np.sin(v * 3.14)[None] * np.sin(s_ * 3.0)[:, None] - .45 * np.cos(s_ * 6.2832 * 4)[:, None] * v[None] * .5
    UV = np.stack(np.meshgrid(s_, v, indexing="ij"), -1)
    def cloth(under):
        def f(P, N, U):
            s, t = U[:, 0], U[:, 1]; n = noise(P + 11, 2.4, 2); near = np.min([np.abs(s - q) for q, _ in F], 0); C = np.tile(BONE * .80 if under else INK * 1.05, (len(P), 1))
            if under: C = lay(C, t + n * .25 > .62, INK * 1.6); C = lay(C, (np.abs(t + n * .2 - .52) < .05), INK * 1.1); C = lay(C, near < .012, (.40, .72, .80))  # light runs in the fingers
            else:
                C = lay(C, (t + n * .22 > .55), INK * 1.65); C = lay(C, np.abs(t + n * .22 - .55) < .035, ASH * .95); C = lay(C, (t + n * .16 > .84), np.array((.30, .30, .31)))
                mid = np.min([np.abs(s - q) for q in (.09, .30, .54, .77, .94)], 0); C = lay(C, (mid < .034 * np.sin(np.clip((t - .10) / .38, 0, 1) * 3.14) + .004 * n) & (t > .10) & (t < .48), BONE * .84); C = lay(C, (mid < .012) & (t > .54) & (t < .74), ASH)  # one long pale stroke in every fold
            return C * (.72 + .28 * step(0, .035, near))[:, None]
        return f
    m = quads(W, 24, 8, UV, "fish"); up = m.N[:, 1].sum() > 0; low = Mesh(m.P - (0, 1, 0) * np.array(1 if up else -1) * (.05 + 1.15 * np.clip(1 - m.U[:, :1] * 2.6, 0, 1) * np.sin(np.clip(m.U[:, 1:], 0, 1) ** .6 * 3.14)), -m.N, m.U, None, "fish"); low = Mesh(low.P.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3), low.N.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3), low.U.reshape(-1, 3, 2)[:, ::-1].reshape(-1, 2), None, "fish")
    a, d = (m, low) if up else (low, m); holes = lambda q: q.clip(np.min([np.hypot((q.U[:, 0] - x) * 19, (q.U[:, 1] - y) * 8) for x, y in ((.30, .74), (.545, .80), (.77, .66), (.79, .82))], 0) - .42 - .12 * noise(q.P, .5, 1))
    b.both(holes(a), cloth(False), .5); b.both(holes(d), cloth(True), .5)
    arm = [(*(p + (0, .05, .25)), r) for p, r in zip(lead[6:], np.linspace(.98, .16, 19))]; b.both(round_(arm, 14, 7, 1.15), lambda P, N, U: lay(lay(np.tile(INK * 1.35, (len(P), 1)), (np.hypot(((U[:, 0] * 16) % 1 - .5) * 1.0, (np.abs(U[:, 1] - .5) - .32) * 5) < .30), BONE * .80), N[:, 1] < -.3, BONE * .72) * (.6 + .4 * step(-.6, .5, N[:, 1:2])))
    for f, over in F:
        i = f * 24; p = lambda t: np.array([np.interp(i, range(25), lead[:, k] * (1 - t) + hem[:, k] * t) for k in range(3)]) + (0, .75 * math.sin(t * 3.14) * math.sin(f * 3) + .02, 0); e, d = p(1), unit(p(1) - p(.8))
        b.both(round_([(*p(.03), .42), (*p(.35), .30), (*p(.7), .24), (*e, .26), (*(e + d * 1.3 + (0, .1, 0)), .17), (*(e + d * 2.6 + (0, -.5, 0)), .02)], 11, 5), lambda P, N, U: lay(np.tile(INK * .8, (len(P), 1)), U[:, 0] > .74, BONE * .9))
        b.both(round_([(*(p(0) + (0, .3, -.2)), .34), (*(p(0) + (.1, .8, -.9)), .22), (*(p(0) + (.4, .6, -1.7)), .02)], 5, 5), horn())
    for s in (1, -1):  # two scythes that steer the water, and prey, under it
        b.add(round_([(s * 1.7, -.15, -5.7, .60), (s * 3.3, -.1, -7.7, .66), (s * 3.6, -.2, -10.2, .50), (s * 2.6, -.7, -12.6, .28), (s * 1.2, -1.0, -13.8, .03)], 12, 7, .42, (1, 0, 0)), lambda P, N, U: lay(lay(np.tile(BONE * .95, (len(P), 1)), (U[:, 0] > .42 + .10 * np.sin(U[:, 1] * 12.6)), INK * 1.2), U[:, 0] > .74, INK * .9))
        eye(b, c, (s * .8, .72, -5.0), (s, .06, -.24), .54, (.95, .72, .30), 0, .25, (.58, .56, .50)); eye(b, c, (s * 1.2, .9, -3.6), (s, .55, 0), .24, (.80, .84, .70), 0, .1, INK)
        b.add(blade((s * .9, .5, 6.6), (s * .75, .1, 1), (1, 0, 0), 3.6, 1.8, -.1, (.6, 1, .8, .4, .02)), lambda P, N, U: lay(np.tile(INK * 1.2, (len(P), 1)), U[:, 0] > .6, ASH * .8))
    tail = curve([(0, .3, 8, .74), (0, .2, 13, .52), (.5, .3, 18, .38), (1.6, .8, 23, .26), (3.4, 1.7, 27.5, .18)], 20); b.add(round_(tail, 20, 6), lambda P, N, U: lay(np.tile(INK * 1.1, (len(P), 1)), np.abs(U[:, 1] - .5) < .17, BONE * .74) * (.6 + .4 * step(-.6, .5, N[:, 1:2])))
    for i, t in enumerate(np.linspace(0, .9, 15)):
        k = t * 19; p = np.array([np.interp(k, range(20), tail[:, j]) for j in range(4)]); h = 1.5 * (1 - .55 * t) * (1 if i % 2 else .7); b.add(blade(p[:3], (0, .9, .75), (0, 0, 1), h + .4, .8 * (1 - .4 * t), 0, (.9, 1, .6, .02), .3), lambda P, N, U: lay(np.tile((.36, .35, .32), (len(P), 1)), U[:, 0] > .45, BONE * .92))
    e = tail[-1][:3]
    for w, L in (((.45, .75, 1), 5.2), ((.9, -.35, .8), 3.8), ((.3, .1, 1.1), 3.0)): b.add(blade(e - unit(w) * .3, w, (0, 1, -.4), L, 1.3, .16, (.4, 1, .85, .5, .02), .2), lambda P, N, U: lay(lay(np.tile(INK * 1.2, (len(P), 1)), U[:, 0] > .35, BONE * .9), (np.abs(U[:, 1]) < .14) & (U[:, 0] < .8), INK * .8))
    return b.out()


def mud(P):
    """Umber blotches that fade into each other, pale flecks strewn over them: a floor that nobody looks at twice."""
    k = noise(P + 21, 2.6, 2); C = np.tile((.40, .34, .27), (len(P), 1)); C = lay(C, step(.04, .14, k), (.24, .205, .18)); C = lay(C, step(.10, .22, -k), (.50, .45, .36)); d, w = mosaic(P, .85, 9, .16); f = 1 - d; e, v = mosaic(P + 3, 1.1, 2, 1.0); return lay(C, (e > .55) & (v > .62), (.66, .61, .48))


# ------------------------------------------------------------------------------------------------ the Lampwarden
def lampwarden(cell=.17):
    """It lies among the offerings and holds up a light of its own. A diver who counts the lamps finds one too many. All jaw, two arms to hold on with, and a body only as long as one lunge needs."""
    b = Beast("Lampwarden", cell); g = np.random.default_rng(12); c = Clay((-6.4, -4.6, -10.5), (6.4, 6.2, 12), .17)
    c.ball((0, 1.5, -2.6), (3.5, 3.1, 4.2), 1); c.ball((0, 1.5, 1.6), (3.0, 2.9, 4.0), 1.2); c.chain([(0, 1.5, 3.6, 2.4), (0, 1.5, 7.4, 1.45), (0, 1.7, 10.6, .8)], 1.4, False, (.8, 1, 1)); c.cone((0, 1.9, -4.6), (0, 1.75, -7.0), 1.75, .95, .9, False, (2.0, 1, 1)); c.chain([(-2.5, 1.75, -6.5, .62), (0, 1.95, -7.7, .66), (2.5, 1.75, -6.5, .62)], .7)
    for s in (1, -1):
        c.chain([(s * 3.4, .3, -1.6, 1.15), (s * 4.0, -1.3, -4.4, .95), (s * 3.2, -1.7, -7.3, .80), (0, -1.6, -9.1, .74)], .9)  # the under jaw, thrust out
        c.ball((s * 3.2, 1.0, -1.4), (1.1, 2.0, 1.9), .9); c.chain([(s * 1.0, 3.0, -6.5, .22), (s * 2.7, 3.55, -4.9, .40), (s * 3.5, 3.6, -2.8, .50)], .5); c.chain([(s * 1.4, 2.1, -6.9, .3), (s * 3.3, 1.9, -5.2, .5), (s * 3.9, 1.7, -3.0, .6)], .5); c.cone((s * .55, 2.9, -7.8), (s * .75, 2.6, -8.6), .16, .16, .2, True)  # its muscle, the brow
        c.chain([(s * 2.6, -.4, 1.4, 1.75), (s * 4.7, -.9, .6, 1.35), (s * 5.0, -1.6, -.2, 1.15)], 1.0)
    c.ball((0, -.2, -6.6), (3.3, 1.75, 3.6), .5, None, True); c.ball((0, .2, -3.6), (1.7, 1.2, 2.2), .5, None, True)  # the mouth
    for s in (1, -1):
        c.ball((s * 2.9, 2.85, -5.3), (.95, .55, .95), .35, None, True); c.chain([(s * 1.1, 5.0, -3.0, .10), (s * 2.8, 3.6, -.6, .12), (s * 3.5, .9, .4, .12), (s * 3.0, -1.0, .1, .1)], .2, True); c.chain([(0, 5.0, -4.4, .10), (s * 1.6, 4.6, -3.6, .1), (s * 2.9, 3.2, -3.2, .1)], .2, True)
        for k in range(3): c.chain([(s * 2.9, 2.6 - .1 * k, .9 + .75 * k, .13), (s * 3.2, 1.0, 1.4 + .75 * k, .20), (s * 2.7, -.4, 1.2 + .75 * k, .1)], .2, True)
    def skin(P, N, U):
        x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; k = noise(P * (1, .8, .6) + 21, 2.4, 2); C = mud(P)
        C = lay(C, (y < -.2 + .5 * k) & (N[:, 1] < .4), BONE * .70); plate = z < .3 - .10 * np.abs(y - 2) * 2; C = lay(C, plate & (y > .6), BONE * .92); m, w = mosaic(P, 1.9, 7, .07); C = lay(C, plate & (y > .6), BONE * .88 * (.72 + .4 * w)[:, None]); C = lay(C, plate & (y > .6) & (m < .6), np.array((.20, .18, .165))); C = lay(C, plate & (np.hypot((y - 2.85) * 1.2, (z + 5.2) * .8) < .95) & (x > 1.7), NIGHT * 1.3)
        inside = (x < 2.9 - .22 * np.maximum(-z - 5, 0)) & (y > -1.6) & (y < 1.7) & (z < -2) & (z > -9.2) & (c.at(P + N * .9) < .75) & ((np.abs(N[:, 1]) > .25) | (z > -5)); C = lay(C, inside, NIGHT * (1.3, 1.1, 1.5))
        C = C * hide(c, P, N, .26); gill = (x > 2.2) & (z > .5) & (z < 3.4) & (y > -.5) & (y < 2.7) & (c.open(P, N, (.15, .3, .5)) < .70); return lay(C, gill, (.95, .50, .16))
    b.add(c.skin(5200, "fish"), skin)
    jaw = lambda s, t: np.array([np.interp(t, (0, .35, .7, 1), v) for v in ((s * 3.7, s * 3.7, s * 2.5, 0), (-.6, -.75, -1.05, -1.0), (-3.6, -5.2, -7.6, -9.1))]); lip = lambda s, t: np.array([np.interp(t, (0, .4, .75, 1), v) for v in ((s * 3.4, s * 3.3, s * 2.2, 0), (1.05, 1.12, 1.2, 1.25), (-3.8, -5.6, -7.3, -8.2))])
    gum = lambda P, N, U: np.array((.30, .285, .29)) * (.7 + .5 * noise(P * 3, 1.0, 1))[:, None] * (.6 + .4 * step(-.5, .5, N[:, 1:2]))
    for way, y in ((jaw, -.10), (lip, .12)):  # dark gums, swollen between the teeth
        T = np.r_[[(1, t) for t in np.linspace(.03, 1, 12)], [(-1, t) for t in np.linspace(.95, .03, 11)]]; b.add(round_([(*(way(s, t) + (0, y, .05)), .46 + .09 * (i % 2)) for i, (s, t) in enumerate(T)], 45, 6, .8), gum)
    for s in (1, -1):
        for i, t in enumerate(np.linspace(.08, .98, 11)):
            L = (1.0, 1.9, 1.2, 2.6, 1.0, 3.1, 1.6, 2.2, .9, 2.7, 1.4)[(i + (s > 0) * 4) % 11]; p = jaw(s, t); o = np.array((s * .32 * (1 - t), 0, -.32)); b.add(round_([(*(p - (0, .25, 0)), .20 + .085 * L), (*(p + o * L * .5 + (0, L * .55, 0)), .10 + .055 * L), (*(p + o * L * .35 + (0, L, 0)), .02)], 5, 5, .8), tooth)
            if i % 4 != 2: L *= .62; p = lip(s, t); b.add(round_([(*(p + (0, .2, 0)), .18 + .08 * L), (*(p + o * .4 - (0, L * .6, 0)), .09 + .05 * L), (*(p + o * .1 - (0, L * 1.1, 0)), .02)], 5, 5, .8), tooth)
        eye(b, c, (s * 1.2, 2.75, -4.9), (s, .02, -.42), .46, (.86, .90, .62), 0, -.42 * s, (.26, .25, .24)); eye(b, c, (s * 1.6, 2.75, -3.6), (s, .10, -.1), .26, (.86, .90, .62), 0, -.3 * s, (.26, .25, .24))
        b.add(round_([(s * 2.6, 3.7, -3.4, .55), (s * 3.9, 4.9, -2.0, .42), (s * 4.7, 5.4, -.1, .24), (s * 4.8, 5.1, 1.8, .03)], 8, 6), horn()); b.add(round_([(s * 3.2, 2.9, -1.9, .5), (s * 4.5, 3.4, -.9, .34), (s * 5.3, 3.2, .5, .03)], 7, 6), horn()); b.add(round_([(s * 3.4, -1.2, -3.8, .46), (s * 4.5, -1.7, -3.2, .3), (s * 5.2, -1.6, -2.2, .03)], 6, 6), horn())
    # arms: it walks on them
    paw = lambda P, N, U: lay(mud(P), N[:, 1] < -.35, BONE * .62) * (.55 + .45 * step(-.6, .5, N[:, 1:2]))
    b.both(round_([(4.6, -.9, .7, 1.45), (6.4, -1.0, -.9, 1.28), (7.4, -2.0, -2.6, 1.05), (7.7, -3.3, -3.6, .98)], 9, 9), paw)
    for i, (a, L) in enumerate(((-.75, 2.7), (-.25, 3.3), (.30, 3.2), (.85, 2.5))):
        d = np.array((math.sin(a), 0, -math.cos(a))); p = np.array((7.7, -3.4, -3.7)); b.both(round_([(*p, .62), (*(p + d * L * .45 + (0, .35, 0)), .50), (*(p + d * L * .9 + (0, -.35, 0)), .36)], 6, 6), paw); q = p + d * L * .85 + (0, -.3, 0); b.both(round_([(*q, .36), (*(q + d * .9 + (0, .25, 0)), .25), (*(q + d * 1.8 + (0, -.45, 0)), .02)], 5, 5), horn())
        if i < 3: a2 = a + .27; b.both(blade(p, (math.sin(a2), 0, -math.cos(a2)), (math.cos(a2), 0, math.sin(a2)), L * .78, 1.9, 0, (.3, .8, 1.0, .75), .1), lambda P, N, U: lay(np.tile((.40, .33, .26), (len(P), 1)), U[:, 0] > .75, BONE * .6))
    for t in (.28, .55): p = curve([(4.6, -.9, .7), (6.4, -1.0, -.9), (7.4, -2.0, -2.6)], 20)[int(t * 19)]; b.both(round_([(*(p + (.5, .9, .5)), .42), (*(p + (1.0, 1.9, 1.3)), .28), (*(p + (1.2, 2.3, 2.6)), .02)], 6, 5), horn())
    # torn sail on long spines, tail fan
    S = []; back = curve([(0, 4.5, -2.2), (0, 4.3, .8), (0, 3.7, 4), (0, 2.8, 7), (0, 2.3, 10)], 9)
    for i, h in enumerate((2.2, 4.6, 5.8, 5.4, 4.9, 3.8, 2.8, 1.8, 1.0)): p = back[i] - (0, .5, 0); d = unit((.10 * (-1) ** i, 1, .62 + .05 * i)); S.append((p, p + d * h)); b.add(round_([(*p, .30), (*(p + d * h * .6 + (0, 0, -.1)), .18), (*(p + d * h + (0, 0, .4)), .02)], 6, 5), horn((.30, .27, .24)))
    web = lambda P, N, U: lay(lay(lay(np.tile((.36, .28, .22), (len(P), 1)), U[:, 1] + .3 * noise(P, 1.3, 2) > .45, INK * 1.4), np.abs(U[:, 1] + .3 * noise(P, 1.3, 2) - .45) < .05, (.60, .50, .36)), U[:, 1] > .9, BONE * .6)
    for i in range(8):
        a0, a1 = S[i]; b0, b1 = S[i + 1]; u, w = np.meshgrid(np.linspace(0, 1, 6), np.linspace(0, 1, 5), indexing="ij"); sag = (1 - (.52 if i not in (2, 5) else .85) * np.sin(u * 3.14) ** .7 + g.normal(0, .05, u.shape) * w) * .93; lo = a0 + (b0 - a0) * u[..., None]; hi = a1 + (b1 - a1) * u[..., None]; b.add(quads(lo + (hi - lo) * (w * sag)[..., None], 5, 4, np.stack([u, w], 2), "fish"), web, .3)
    for i in range(9): t = (i - 4) / 4; b.add(blade((0, 1.7 + .5 * t, 10.0), (.06 * (-1) ** i, 1.15 * t, 1), (0, 1, 0), 5.0 - 1.5 * abs(abs(t) - .6), 1.25, .06 * (-1) ** i, (.4, .9, 1, .6, .02)), lambda P, N, U: lay(lay(np.tile((.36, .28, .22), (len(P), 1)), U[:, 0] > .42, INK * 1.4), (U[:, 0] > .82) | (np.abs(U[:, 1]) < .1), BONE * .66))
    for k, (x, z, L) in enumerate(((1.1, -8.4, 2.0), (2.2, -6.9, 1.5), (.3, -9.0, 2.6))): b.both(blade((x, -2.2, z), (.15, -.35, -.10 + .5), (1, 0, .3), L, .34, .3, (.8, 1, .7, .3, .02)), lambda P, N, U: np.array((.44, .40, .30)) * (1.1 - .6 * U[:, :1]))
    # the light it holds up: a rod, a cage of bone, a cold flame like the ones on the steps
    b.add(round_([(0, 3.0, -5.0, .62), (0, 5.6, -5.9, .34), (0, 7.6, -9.0, .22), (0, 7.3, -11.2, .16), (0, 6.5, -11.9, .10)], 13, 6), lambda P, N, U: lay(np.tile((.33, .29, .25), (len(P), 1)), (U[:, 0] * 9) % 1 < .3, BONE * .7))
    L = np.array((0, 5.3, -11.9))
    for k in range(5): a = k / 5 * 6.2832; d = np.array((math.sin(a), 0, math.cos(a))); b.add(round_([(*(L + (0, 1.25, 0)), .13), (*(L + d * .62 + (0, .5, 0)), .10), (*(L + d * .52 + (0, -.45, 0)), .07), (*(L + d * .12 + (0, -.85, 0)), .02)], 6, 4), horn())
    b.parts.append(Mesh(_ico(2) * (.30, .55, .30) + L + (0, .1, 0), None, None, np.tile((1.0, 1.2, 1.3), (len(_ico(2)), 1)), "glow", True)); COUNT[b.name] += 320
    return b.out()


BEASTS = {"Pilgrim": pilgrim, "Shroud": shroud, "Lampwarden": lampwarden}
if __name__ == "__main__":
    import sys, time
    from kit import save
    for n in sys.argv[2:] or BEASTS: t = time.time(); m = BEASTS[n](); save(f"{sys.argv[1]}/{n}.glb", {n: m}); print(n, COUNT[n], "triangles in the game,", sum(q.tris for q in m), "in the picture", round(time.time() - t), "s")
