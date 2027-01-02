"""Paints the tiling pictures the dive sites need beside the ships' own: python3 textures.py OUT_DIR"""
import sys
import numpy as np
from PIL import Image
S = 512
g = np.random.default_rng(5)


def wave(size, seed, octaves=4):
    """Tiling smooth noise 0..1."""
    r = np.random.default_rng(seed); out = np.zeros((S, S)); a = 1; t = 0
    for _ in range(octaves):
        n = max(2, int(S / size)); q = r.random((n, n)); x = np.arange(S) / S * n; i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f); j = (i + 1) % n
        A = q[i][:, i] * (1 - f) + q[i][:, j] * f; B = q[j][:, i] * (1 - f) + q[j][:, j] * f
        out += a * (A * (1 - f[:, None]) + B * f[:, None]); t += a; a *= .55; size /= 2
    return np.clip((out / t - .5) * 1.7 + .5, 0, 1)


def spots(n, r0, r1, seed):
    """Tiling round marks: 0 outside, 1 in the middle."""
    r = np.random.default_rng(seed); y, x = np.mgrid[:S, :S]; o = np.zeros((S, S))
    for _ in range(n):
        cx, cy, R = r.uniform(0, S), r.uniform(0, S), r.uniform(r0, r1)
        dx = np.abs(x - cx); dx = np.minimum(dx, S - dx); dy = np.abs(y - cy); dy = np.minimum(dy, S - dy); o = np.maximum(o, 1 - np.hypot(dx, dy) / R)
    return np.clip(o, 0, 1)


def paint(a, b, k):
    return np.asarray(a, float) * (1 - k[..., None]) + np.asarray(b, float) * k[..., None]


def save(name, img, lines=None):
    if lines is not None:
        img = img * (1 - .55 * lines[..., None])
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(f"{sys.argv[1]}/{name}.png")


band = lambda n, w: np.exp(-((n - .5) / w) ** 2)  # thin dark strokes where noise crosses its middle
save("stone", paint((104, 106, 98), (172, 168, 150), wave(150, 1)) * (.86 + .28 * wave(18, 2)[..., None]), (.55 * band(wave(110, 3), .010) + .35 * spots(60, 5, 16, 4) ** 2))
save("silt", paint((128, 124, 104), (168, 160, 134), wave(200, 5)) * (.93 + .14 * wave(10, 6)[..., None]), .5 * spots(110, 3, 7, 7))
turned = np.sin(np.arange(S) / S * 2 * np.pi * 20)[:, None].clip(.45, 1) - .45  # the potter's lines; cracks thin and brown: plainly pottery, never skin
clay = paint((122, 88, 46), (160, 120, 66), wave(120, 8)) * (.9 + .2 * wave(14, 9)[..., None]); crack = .5 * band(wave(140, 10), .006)[..., None]
save("clay", clay * (1 - crack) + np.array((84, 54, 26)) * crack, np.broadcast_to(turned * 1.15, (S, S)))
ring = np.abs(wave(34, 11, 2) * 5 % 1 - .5) * 2  # winding ridges, as on brain coral
save("coral", paint((186, 178, 170), (246, 242, 236), ring), .35 * spots(200, 5, 11, 12))
save("weed", paint((150, 156, 120), (214, 214, 170), wave(90, 13)), np.repeat(band(wave(30, 14), .05).mean(0)[None], S, 0))
save("silver", paint((116, 120, 122), (196, 198, 194), wave(50, 15)), .7 * band(wave(40, 16), .04))
save("shell", paint((168, 158, 140), (216, 208, 190), wave(80, 17)), .6 * np.repeat((np.sin(np.arange(S) / S * 2 * np.pi * 16) > .75)[:, None] * 1., S, 1))
save("lapis", paint((40, 66, 120), (70, 104, 170), wave(70, 18)), band(wave(90, 19), .02))
save("copper", paint((92, 132, 116), (142, 176, 150), wave(70, 20)) * (.88 + .24 * wave(16, 21)[..., None]), .6 * band(wave(60, 22), .03))
save("glass", paint((120, 160, 184), (206, 228, 236), wave(60, 23)))
