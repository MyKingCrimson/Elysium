"""The one picture all cracks share: four strips that repeat along their length and two crushed spots.

Purpose: colour with soft edges (pale crushed lip, shade, black gap), relief, and a grey picture of where light comes out.
Dependencies: PIL, numpy. The cells must match STRIPS and PITS in cracks.py.
Usage: python crack_picture.py <out folder>
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE, BIG = 512, 4
N = SIZE * BIG
LIP, FRESH, GAP = (196, 192, 186), (232, 229, 224), (58, 56, 58)
rng = np.random.default_rng(11)
color = Image.new("RGB", (N, N), (92, 90, 90))
lip, gap, hair = (Image.new("L", (N, N), 0) for _ in range(3))
dc, dl, dg, dh = (ImageDraw.Draw(i) for i in (color, lip, gap, hair))


def edge(points, spread, corners):
    """A broken line down the strip: long flat faces, sudden corners; ends where it began."""
    v = np.sort(np.concatenate([[0], rng.uniform(0.03, 0.97, corners), [1]]))
    x = rng.uniform(-1, 1, corners + 2) * spread
    x[-1] = x[0]
    return v, x


for k, (gap_w, lip_w) in enumerate(((0.17, 0.26), (0.15, 0.28), (0.13, 0.20), (0.13, 0.12))):
    w, x0 = N / 8, k * N / 8
    mid = edge(None, 0.09, 5)
    side = {s: (edge(None, gap_w * 0.40, 9), edge(None, lip_w * 0.75, 14)) for s in (-1, 1)}
    v = np.linspace(0, 1, 700)
    at = np.interp(v, *mid)
    lines = {}
    for s in (-1, 1):
        inner = at + s * np.maximum(0.03, gap_w / 2 + np.interp(v, *side[s][0]))
        lines[s] = (inner, inner + s * np.maximum(0.015, lip_w * 0.5 + np.interp(v, *side[s][1])))
    px = lambda xs: [(x0 + w * (0.5 + x), y * N) for x, y in zip(xs, v)]
    outer = px(lines[-1][1]) + px(lines[1][1])[::-1]
    inner = px(lines[-1][0]) + px(lines[1][0])[::-1]
    dl.polygon(outer, 255)
    dc.polygon(outer, LIP)
    for s in (-1, 1):  # the lip is broken into small faces, some fresh and bright, some in shade
        cuts = np.sort(rng.integers(0, 699, 34))
        for a, b in zip(cuts, cuts[1:]):
            if b - a > 3:
                tone = rng.choice([0.62, 0.78, 0.92, 1.08, 1.2]) * (0.86 if s > 0 else 1.0)
                face = [px(lines[s][0])[a], px(lines[s][1])[a], px(lines[s][1])[b], px(lines[s][0])[b]]
                dc.polygon(face, tuple(int(min(255, c * tone)) for c in LIP))
    dc.polygon(inner, GAP)
    dg.polygon(inner, 255)
    for _ in range(4):  # hairs that leave the crack
        i, s = int(rng.integers(20, 620)), rng.choice((-1, 1))
        x, y = lines[s][1][i], v[i]
        path = [(x0 + w * (0.5 + x), y * N)]
        for _ in range(3):
            x, y = np.clip(x + s * rng.uniform(0.03, 0.10), -0.46, 0.46), y + rng.uniform(-0.012, 0.03)
            path.append((x0 + w * (0.5 + x), y * N))
        dh.line(path, 255, int(rng.uniform(5, 9)))
        dc.line(path, GAP, 9)

for k, oy in enumerate((1, 0)):  # v runs upward: the first spot is the lower one
    half = N / 4
    cx, cy = N * 0.75, N * (0.25 + 0.5 * oy)
    n = 17 + 4 * k
    turn = np.sort(rng.uniform(0, 2 * np.pi, n))
    star = lambda r0, r1: np.where(np.arange(n) % 2 == 0, rng.uniform(r1 * 0.72, r1, n), rng.uniform(r0 * 0.8, r0 * 1.2, n)) * half
    ro, ri = star(0.46, 0.74), None
    ri = ro * rng.uniform(0.5, 0.72, n)
    P = lambda r: [(cx + a * np.cos(t), cy + a * np.sin(t)) for a, t in zip(r, turn)]
    dl.polygon(P(ro), 255)
    for i in range(n):  # crushed faces round the hole
        j = (i + 1) % n
        tone = rng.choice([0.55, 0.7, 0.85, 1.0, 1.18])
        dc.polygon([P(ri * 0.2)[i], P(ro)[i], P(ro)[j], P(ri * 0.2)[j]], tuple(int(min(255, c * tone)) for c in LIP))
    dc.polygon(P(ri), GAP)
    dg.polygon(P(ri), 255)
    for i in range(0, n, 2):
        a = turn[i] + rng.uniform(-0.1, 0.1)
        path = [(cx + r * half * np.cos(a + q), cy + r * half * np.sin(a + q)) for r, q in ((ro[i] / half * 0.8, 0), (0.86, rng.uniform(-0.08, 0.08)), (0.97, rng.uniform(-0.12, 0.12)))]
        dh.line(path, 255, 9)
        dc.line(path, GAP, 11)


def small(image):
    return image.resize((SIZE, SIZE), Image.BOX)


def soft(image, r):
    """Blurred so that top and bottom still meet."""
    a = np.asarray(image, float)
    t = Image.fromarray(np.concatenate([a, a, a]).astype("uint8")).filter(ImageFilter.GaussianBlur(r))
    return np.asarray(t, float)[SIZE:2 * SIZE] / 255


color, lip, gap, hair = map(small, (color, lip, gap, hair))
L, G, H = (np.asarray(i, float) / 255 for i in (lip, gap, hair))
u = (np.arange(SIZE) + 0.5) / SIZE
strip = np.where(u < 0.5, 1 - np.abs((u * 8) % 1 - 0.5) * 2, 1)
yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE
spot = 1 - np.maximum(np.abs((xx * 2) % 1 - 0.5), np.abs((yy * 2) % 1 - 0.5)) * 2
rim = np.clip(np.where(u[None, :] < 0.5, strip[None, :], spot) * 5, 0, 1)  # nothing reaches the edge of a cell
shade = soft(gap, 9) * 0.75
alpha = np.maximum.reduce([L, G, H * 0.9, shade]) * rim
C = np.asarray(color, float)
C = C * (1 - 0.35 * (np.clip(soft(gap, 6) * 1.6, 0, 1) * (1 - G))[..., None])
under = (1 - np.clip(L + G + H, 0, 1))[..., None]
C = C * (1 - under) + np.array([40, 39, 42]) * under
core = np.clip((soft(gap, 3.5) - 0.42) / 0.5, 0, 1) ** 1.6 * G  # white-hot only in the middle of the gap
light = np.clip(0.05 * G + core + 0.05 * soft(gap, 7) * (1 - G) + 0.25 * H * soft(gap, 14), 0, 1)
high = np.clip(L * 0.6 + soft(lip, 3) * 0.4 - G, 0, 1)
high = soft(Image.fromarray((high * 255).astype("uint8")), 1.2)
gx, gy = (np.roll(high, -1, 1) - np.roll(high, 1, 1)) * 2.2, (np.roll(high, -1, 0) - np.roll(high, 1, 0)) * 2.2
nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
normal = np.stack([-gx * nz, gy * nz, nz], -1) * 0.5 + 0.5
out = sys.argv[1]
Image.fromarray(np.dstack([C, alpha * 255]).clip(0, 255).astype("uint8"), "RGBA").save(f"{out}/VeinCrack_Color.png")
Image.fromarray((normal * 255).astype("uint8")).save(f"{out}/VeinCrack_Normal.png")
Image.fromarray((light * 255).astype("uint8")).save(f"{out}/VeinCrack_Emissive.png")
