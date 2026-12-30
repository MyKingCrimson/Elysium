"""Pictures of the plain strike (StrikePlain.lua): white, one line, nothing else. No light, no colour.
out/heavy: plain_band (the cut: a hard white edge on its path, on the right, dry brush behind it, tiles), plain_line (half of the line that snaps: whole
at the foot, a hair at the top), plain_grass (one torn blade), plain_arc (the cut that flies on).
python3 plain_textures.py [band line grass arc]"""
import sys
import numpy as np
from fire_textures import save, smooth, noise
from sea_textures import lines


def band():
    """A hard white edge; behind it the stroke thins out in long clean hairs, like a brush lifted off."""
    h, w = 1024, 256; q = 1 - np.mgrid[0:h, 0:w][1] / w; S, F = lines(h, w, 91, 420, 6, True), lines(h, w, 92, 300, 2.6, True)
    body = smooth(0.30, 0.10, q); hairs = smooth(2.3 * q - 0.75, 2.3 * q + 0.15, 0.40 * S + 0.22 * F + 0.55) * smooth(1, 0.55, q); a = np.maximum(body, hairs * (0.92 - 0.45 * q))
    k = np.clip(1 - 0.10 * smooth(0.15, 0.9, q), 0, 1)[..., None]; save('plain_band.png', np.array([0.985, 0.995, 1.0]) * k, a * smooth(0, 0.025, q))


def arc():
    """The cut that flies on: thin at both ends, a clean front, hairs drawn out behind it."""
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); v = y / (h - 1); q = 1 - x / w; lens = np.sin(np.pi * np.clip(v, 0, 1)) ** 0.8 + 1e-3; p = q / lens
    S, F = lines(h, w, 95, 420, 6), lines(h, w, 96, 300, 2.6); body = smooth(0.24, 0.12, p); hairs = smooth(2.3 * p - 0.75, 2.3 * p + 0.15, 0.40 * S + 0.22 * F + 0.5) * smooth(1, 0.5, p)
    save('plain_arc.png', np.ones((h, w, 3)) * np.array([0.985, 0.995, 1.0]), np.maximum(body, hairs * 0.7) * smooth(0, 0.02, q) * smooth(0, 0.03, v) * smooth(1, 0.97, v))


def line():
    h, w = 512, 128; y, x = np.mgrid[0:h, 0:w].astype(float); v = y / (h - 1); X = (x + 0.5) / w * 2 - 1
    wide = 0.62 * v ** 1.3 + 0.02; tooth = 0.05 * noise((1, w), (0, 7), 95)
    a = smooth(1.0, 0.72, np.abs(X) / wide) * smooth(0, 0.04, v) * smooth(0.985, 0.95, v + tooth)
    save('plain_line.png', np.ones((h, w, 3)), a)


def grass():
    h, w = 256, 64; y, x = np.mgrid[0:h, 0:w].astype(float); v = y / (h - 1); X = (x + 0.5) / w * 2 - 1 - 0.45 * (v - 0.5) ** 2 * 4 + 0.2
    wide = 0.42 * np.sin(np.pi * np.clip(v * 0.82 + 0.1, 0, 1)) + 0.01; a = smooth(1, 0.8, np.abs(X) / wide) * smooth(0, 0.03, v) * smooth(1, 0.97, v)
    k = 0.72 + 0.28 * (X > 0) - 0.15 * v; save('plain_grass.png', np.repeat(k[..., None], 3, 2), a)


if __name__ == '__main__':
    for f in sys.argv[1:] or ['band', 'line', 'grass', 'arc']:
        globals()[f]()
