"""The one picture all cracks share: four strips that repeat along their length and two chipped hollows.

Purpose: colour with soft edges (dark rim, two walls going down, black bottom), relief that goes INTO the stone, and a grey picture of the light at the bottom of the gap.
Dependencies: PIL, numpy. The cells must match STRIPS and PITS in cracks.py.
Usage: python crack_picture.py <out folder>
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE, BIG = 512, 4
N = SIZE * BIG
RIM, FAR, NEAR, FLOOR = (26, 25, 27), (128, 125, 121), (64, 62, 62), (34, 33, 35)  # near wall lies in shade, far wall catches light
rng = np.random.default_rng(11)
color = Image.new("RGB", (N, N), RIM)
rim, wall, gap, chip = (Image.new("L", (N, N), 0) for _ in range(4))
dc, dr, dw, dg, dp = (ImageDraw.Draw(i) for i in (color, rim, wall, gap, chip))
deep = Image.new("L", (N, N), 255)  # height: white = the surface, black = the bottom
dd = ImageDraw.Draw(deep)


def edge(spread, corners):
    """A broken line down the strip: long straight faces, sudden corners; ends where it began."""
    v = np.sort(np.concatenate([[0], rng.uniform(0.03, 0.97, corners), [1]]))
    x = rng.uniform(-1, 1, corners + 2) * spread
    x[-1] = x[0]
    return v, x


tint = lambda c, t: tuple(int(max(0, min(255, q * t))) for q in c)
for k, (mouth, floor) in enumerate(((0.44, 0.13), (0.40, 0.12), (0.34, 0.10), (0.28, 0.09))):  # shares of the strip
    w, x0 = N / 8, k * N / 8
    v = np.linspace(0, 1, 700)
    at, sag = np.interp(v, *edge(0.05, 4)), np.interp(v, *edge(0.035, 6))
    out = {s: at + s * (mouth / 2 + np.interp(v, *edge(mouth * 0.13, 9))) for s in (-1, 1)}
    low = {s: at + sag + s * np.maximum(0.02, floor / 2 + np.interp(v, *edge(floor * 0.25, 7))) for s in (-1, 1)}
    px = lambda xs: [(x0 + w * (0.5 + x), y * N) for x, y in zip(xs, v)]
    for draw, grow in ((dr, 0.035),):
        draw.polygon(px(out[-1] - grow) + px(out[1] + grow)[::-1], 255)
    dw.polygon(px(out[-1]) + px(out[1])[::-1], 255)
    for s, tone in ((-1, NEAR), (1, FAR)):
        o, l = px(out[s]), px(low[s])
        dc.polygon(o + l[::-1], tone)
        cuts = np.unique(np.concatenate([[0], np.sort(rng.integers(1, 698, 16)), [699]]))
        for a, b in zip(cuts, cuts[1:]):  # the wall is broken into flat faces
            dc.polygon([o[a], o[b], l[b], l[a]], tint(tone, rng.uniform(0.7, 1.25)))
        for i in range(6):  # height falls from rim to floor
            f0, f1 = i / 6, (i + 1) / 6
            a, b = out[s] + (low[s] - out[s]) * f0, out[s] + (low[s] - out[s]) * f1
            dd.polygon(px(a) + px(b)[::-1], int(255 * (1 - (f0 + f1) / 2)))
    inner = px(low[-1]) + px(low[1])[::-1]
    dc.polygon(inner, FLOOR)
    dd.polygon(inner, 0)
    dg.polygon(inner, 255)
    for _ in range(3):  # small chips off the rim: fresh faces
        i, s = int(rng.integers(30, 600)), rng.choice((-1, 1))
        n = int(rng.integers(25, 60))
        a, b, c = px(out[s])[i], px(out[s])[min(i + n, 699)], px(out[s] + s * rng.uniform(0.05, 0.10))[min(i + n // 2, 699)]
        for d in (dp, dr):
            d.polygon([a, b, c], 255)
        dc.polygon([a, b, c], (176, 172, 166))

for k, oy in enumerate((1, 0)):  # v runs upward: the first hollow is the lower one
    half, cx, cy = N / 4, N * 0.75, N * (0.25 + 0.5 * oy)
    # a crooked chip of a few flat faces that meet in a slanting valley; never a ring round a dark middle, that reads as an eye
    way = (0.6, -0.75)[k]
    reach = ((0.92, 0.50, 0.66, 0.88, 0.44, 0.70), (0.86, 0.46, 0.74, 0.80, 0.52, 0.58, 0.42))[k]
    turn = way + np.arange(len(reach)) * 2 * np.pi / len(reach) + rng.uniform(-0.2, 0.2, len(reach))
    at = lambda r, t: np.array((cx + half * r * np.cos(t), cy + half * r * np.sin(t)))
    rim_ = [at(r * 0.86, t) for r, t in zip(reach, turn)]
    ends = [at(0.42, way + 0.2), at(0.30, way + np.pi + 0.25)]
    near_ = [int(np.linalg.norm(p - ends[1]) < np.linalg.norm(p - ends[0])) for p in rim_]
    out_ = [tuple(np.array((cx, cy)) + (p - (cx, cy)) * 1.025) for p in rim_]
    dr.polygon(out_, 255)
    dc.polygon(out_, (92, 88, 85))
    for i in range(len(rim_)):
        j = (i + 1) % len(rim_)
        a, b, p, q = rim_[i], rim_[j], ends[near_[i]], ends[near_[j]]
        face = [a, b, q] if near_[i] == near_[j] else [a, b, q, p]
        m = np.mean(face, 0) - (cx, cy)
        lit = 0.5 + 0.5 * np.dot(m / np.linalg.norm(m), (0.55, 0.83))  # the lower right side looks at a light from the upper left
        dc.polygon([tuple(v) for v in face], tint((196, 191, 184), (0.5 + 0.5 * lit) * rng.uniform(0.92, 1.06)))
        dd.polygon([tuple(v) for v in face], 170)


def small(image):
    return np.asarray(image.resize((SIZE, SIZE), Image.BOX), float)


def soft(a, r):
    """Blurred so that top and bottom still meet."""
    t = Image.fromarray(np.concatenate([a, a, a]).clip(0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r))
    return np.asarray(t, float)[SIZE:2 * SIZE]


C = small(color)
R, W_, G, D = small(rim) / 255, small(wall) / 255, small(gap) / 255, small(deep)
cell = np.arange(SIZE) < SIZE // 2
near = soft(R * 255, 3) / 255
alpha = np.maximum(R, near * 0.55)  # a breath of shade beside the dark rim, nothing else
yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE
u = xx[0]
strip = 1 - np.abs((u * 8) % 1 - 0.5) * 2
spot = 1 - np.maximum(np.abs((xx * 2) % 1 - 0.5), np.abs((yy * 2) % 1 - 0.5)) * 2
alpha *= np.clip(np.where(cell[None, :], strip[None, :], spot) * 5, 0, 1)
C = C * R[..., None] + np.array(RIM) * (1 - R[..., None])
# light: only at the bottom, hottest in the middle, a little on the foot of the walls
core = np.clip((soft(G * 255, 1.6) / 255 - 0.35) / 0.55, 0, 1) ** 1.4 * G
light = np.clip(core + 0.05 * soft(G * 255, 4) / 255 * W_ * (1 - G), 0, 1)
light = np.where(cell[None, :], light, 0)
H = soft(D, 1.0) / 255
gx, gy = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * 2.4, (np.roll(H, -1, 0) - np.roll(H, 1, 0)) * 2.4
nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
normal = np.stack([-gx * nz, gy * nz, nz], -1) * 0.5 + 0.5
out = sys.argv[1]
Image.fromarray(np.dstack([C, alpha * 255]).clip(0, 255).astype("uint8"), "RGBA").save(f"{out}/VeinCrack_Color.png")
Image.fromarray((normal * 255).astype("uint8")).save(f"{out}/VeinCrack_Normal.png")
Image.fromarray((light * 255).astype("uint8")).save(f"{out}/VeinCrack_Emissive.png")
