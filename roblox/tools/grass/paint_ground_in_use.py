"""Painted ground for camps and woods (Dec 30), made to join the style thread's Lumengard grounds: the same colours,
the same 42 x 28 studs as six tiles of 14 (a1 b1 c1 / a2 b2 c2), everything in one opaque picture.
Own work: noise and shapes only. Run: python3 paint_ground_in_use.py OUTDIR   (numpy, scipy, pillow)"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as gf

OUT, N = sys.argv[1], 1024
W, H = 3 * N, 2 * N
gx, gy = np.meshgrid((np.arange(W) + .5) / N, (np.arange(H) + .5) / N)
MUD, EARTH, MOSS, SAND = (np.array(c) for c in ((.40, .295, .195), (.25, .19, .14), (.33, .38, .20), (.52, .42, .29)))
STRAW = ((.80, .66, .36), (.70, .55, .28), (.88, .77, .50))


def ss(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def big(s, seed):
    n = gf(np.random.default_rng(seed).standard_normal((H // 4, W // 4)).astype("f"), s / 4, mode="wrap"); n = (n - n.mean()) / n.std()
    return np.asarray(Image.fromarray(np.pad(n, 2, mode="wrap")).resize((W + 16, H + 16), Image.BICUBIC))[8:-8, 8:-8]
def fbm(s, seed): return big(s, seed) * .6 + big(s / 3, seed + 1) * .3 + big(max(s / 9, 4), seed + 2) * .2
def over(A, col, a): a = np.clip(a, 0, 1)[..., None]; return A * (1 - a) + np.asarray(col) * a


def strokes(A, n, seed, where, ln=(.03, .075), th=.0022, cols=STRAW, shadow=.8):
    r = np.random.default_rng(seed); im = Image.new("RGBA", (W + 400, H + 400)); sh = Image.new("L", im.size); q1, q2 = ImageDraw.Draw(im), ImageDraw.Draw(sh); k = 0
    while k < n:
        x, y = r.uniform(0, 3), r.uniform(0, 2)
        if r.uniform() > where[int(y * N), int(x * N)]: continue
        k += 1; a, l, b, m = r.uniform(0, 6.3), r.uniform(*ln), r.uniform(-.3, .3), r.uniform(.78, 1.08); cc = tuple(int(min(235, 255 * t * m)) for t in cols[r.integers(len(cols))])
        P = [(x + l * t * np.cos(a + b * t), y + l * t * np.sin(a + b * t)) for t in (0, .5, 1)]
        for ox in (-3, 0, 3):
            for oy in (-2, 0, 2):
                L = [((p[0] + ox) * N + 200, (p[1] + oy) * N + 200) for p in P]
                if -100 < L[0][0] < W + 500 and -100 < L[0][1] < H + 500: q2.line([(u + 3, t + 4) for u, t in L], fill=120, width=6); q1.line(L, fill=cc + (255,), width=max(2, int(th * 2 * N * r.uniform(.7, 1.3))))
    c = (200, 200, 200 + W, 200 + H); sh = np.asarray(sh.crop(c)).astype("f") / 255; im = np.asarray(im.crop(c)).astype("f") / 255
    return over(A * (1 - shadow * gf(sh, 1.5)[..., None]), im[..., :3], im[..., 3])


def spots(n, seed, where, size, paint):
    """Small things at n places: paint(slice, u, v, random) with u, v in shares of the size."""
    r = np.random.default_rng(seed); k = 0
    while k < n:
        x, y = r.uniform(0, 3), r.uniform(0, 2)
        if r.uniform() > where[int(y * N), int(x * N)]: continue
        k += 1; R = r.uniform(*size); s = int(2.2 * R * N); ix, iy = int(x * N), int(y * N); X, Y = np.arange(ix - s, ix + s + 1), np.arange(iy - s, iy + s + 1)
        u, v = np.meshgrid((X + .5) / N - x, (Y + .5) / N - y); a = r.uniform(0, 6.3)
        paint(np.ix_(Y % H, X % W), (u * np.cos(a) + v * np.sin(a)) / R, (v * np.cos(a) - u * np.sin(a)) / R, (u + v) / R, r)


def pebble(A, tints=((.60, .55, .49),), sunk=False):
    def f(at, u, v, light, r):
        e = np.hypot(u * r.uniform(.75, 1.1), v); g = np.array(tints[r.integers(len(tints))]) * r.uniform(.62, 1.12)
        if sunk:  # trodden in: only its worn top shows, uneven at the edge, mud on its lower side
            e = e + .16 * np.cos(3 * np.arctan2(v, u) + r.uniform(0, 6)) + .10 * np.cos(5 * np.arctan2(v, u)); low = ss(-.2, .9, light)
            A[at] = over(A[at] * (1 - .22 * (1 - ss(.8, 1.35, e)))[..., None], (g * (1 - .10 * light)[..., None]) * (1 - .35 * low[..., None]) + MUD * .35 * low[..., None], .92 * (1 - ss(.72, .98, e))); return
        A[at] = over(A[at] * (1 - .45 * (1 - ss(.7, 1.45, np.hypot(u, v))))[..., None], g * (1 - .24 * light)[..., None], 1 - ss(.85, 1.05, e))
    return f


def step(A):  # a boot or a hoof pressed into the mud: dark inside, a pale rim where the mud came up
    def f(at, u, v, light, r):
        hoof = r.uniform() < .35
        e = np.hypot(u / .95, v / .9) if hoof else np.minimum(np.hypot((u - .45) / .75, v / .48), np.hypot((u + .75) / .42, v / .40))
        inside = 1 - ss(.7, 1.0, e)
        if hoof: inside = inside * (1 - .6 * ((np.abs(v) < .28) & (u < .3)))
        A[at] = A[at] * (1 - .34 * inside + .16 * ss(.9, 1.1, e) * (1 - ss(1.1, 1.4, e)) * (light > -.2))[..., None]
    return f


def pools(A, lv, th):
    wet = ss(th - .7, th, lv); A = A * (1 - .36 * wet[..., None]); p = ss(th, th + .07, lv)
    return over(A, np.array([.20, .20, .25]) * (1 + .05 * fbm(120, 900))[..., None], p * .86), np.clip(.95 - .45 * wet - .42 * p, .08, 1)


def relief(A, h, k): return A * (1 + np.clip(((np.roll(h, 1, 1) - np.roll(h, -1, 1)) * .55 + (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * .85) * k, -.22, .2))[..., None]


def save(k, A, rough):
    A = np.clip(A, 0, 1); os.makedirs(OUT + "/wide", exist_ok=True); os.makedirs(OUT + "/color", exist_ok=True); os.makedirs(OUT + "/rough", exist_ok=True)
    im = Image.fromarray((A * 255 + .5).astype("uint8")); im.save(f"{OUT}/wide/{k}.png"); R = Image.fromarray((rough * 255).astype("uint8")); R.save(f"{OUT}/wide/{k}_rough.png")
    for j in (0, 1):
        for i in (0, 1, 2):
            b = (i * N, j * N, i * N + N, j * N + N); im.crop(b).save(f"{OUT}/color/{k}_{'abc'[i]}{j + 1}.png"); R.crop(b).resize((256, 256)).save(f"{OUT}/rough/{k}_{'abc'[i]}{j + 1}.png")


ALL = np.ones((H, W), "f")
STONES = [tuple(.4 * np.array(c) + .6 * np.array((.52, .45, .37))) for c in ((.62, .54, .45), (.52, .50, .49), (.60, .50, .38), (.45, .45, .49))]
# CAMP: trodden earth. Dry pale crests, dark wet hollows, boots and hooves, straw from the bedding, stones trodden in
h = fbm(150, 11) + .35 * fbm(40, 14)
A = np.ones((H, W, 3)) * MUD * (1 + .08 * fbm(60, 17) + .05 * fbm(14, 20))[..., None]
A = over(A, SAND * .96, ss(.2, 1.7, h) * .62); A = over(A, EARTH * 1.15, ss(.1, 1.6, -h) * .6)
A = over(A, (.47, .33, .24), ss(.7, 1.8, fbm(230, 23)) * .35); A = over(A, (.36, .30, .25), ss(.7, 1.8, fbm(210, 26)) * .4)  # the ground's own quiet colours
A = over(A, MOSS * .95, ss(.9, 1.9, fbm(190, 29)) * .55)
A = relief(A, h * 1.0 + .10 * fbm(12, 32), 2.4)
spots(420, 35, np.clip(.5 - .3 * h, .1, 1), (.030, .046), step(A))
A, rough = pools(A, -.95 * h + .30 * fbm(60, 38), 1.75)
spots(60, 41, ss(-.6, 1, h), (.016, .042), pebble(A, STONES, True)); spots(950, 44, ALL * .5, (.003, .011), pebble(A))
A = strokes(A, 620, 47, np.clip(ss(.2, 1.8, fbm(170, 50)) + .06, 0, 1))
A = strokes(A, 520, 53, ss(.8, 1.7, fbm(190, 29)), (.02, .05), .0026, ((.36, .42, .22), (.44, .48, .26), (.50, .48, .28)))  # grass trodden flat
save("camp", A, rough)
# WOOD: last year's leaves on dark earth, moss on the high places, twigs, acorns
h = fbm(170, 111) + .3 * fbm(40, 114); cushion = ss(.35, 1.15, fbm(210, 141) + .35 * fbm(45, 144)); bare = ss(.45, 1.3, fbm(230, 151) + .3 * fbm(50, 154)) * (1 - cushion)
A = np.ones((H, W, 3)) * EARTH * 1.2 * (1 + .10 * fbm(50, 117) + .06 * fbm(12, 120))[..., None]
A = over(A, (.36, .26, .17), ss(.2, 1.5, -h) * .5); A = over(A, EARTH * .92, bare * .7)  # dark open earth
tuft = fbm(9, 147) + .6 * fbm(26, 149)  # moss in cushions, lighter on their crowns
A = over(A, MOSS * (.80 + .13 * np.clip(tuft, -1.6, 1.6))[..., None], cushion * .92); A = relief(A, h + .1 * fbm(12, 123) + cushion * (.55 + .12 * tuft), 2.2)
LEAF = ((.50, .34, .18), (.42, .28, .16), (.56, .42, .24), (.36, .25, .17), (.46, .40, .22))
def leaf(at, u, v, light, r):
    e = np.hypot(u, v / (.42 + .14 * np.cos(u * 3))) + .10 * np.cos(u * 11); g = np.array(LEAF[r.integers(5)]) * r.uniform(.7, 1.1)
    A[at] = over(A[at] * (1 - .35 * (1 - ss(.8, 1.4, np.hypot(u, v))))[..., None], g * (1 - .16 * light - .22 * (np.abs(v) < .06))[..., None], 1 - ss(.88, 1.02, e))
spots(4600, 126, np.clip(.8 - .3 * h, .15, 1) * (1 - .86 * cushion) * (1 - .8 * bare), (.014, .030), leaf)
A = strokes(A, 260, 129, ALL * .5, (.05, .16), .0030, ((.30, .23, .17), (.38, .30, .22))); spots(150, 132, ALL * .5, (.004, .011), pebble(A, ((.36, .33, .29),)))
save("wood", A, ALL * .95)
