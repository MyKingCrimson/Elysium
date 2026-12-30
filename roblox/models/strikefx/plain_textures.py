"""Pictures of the plain strike (StrikePlain.lua): white, one line, nothing else. No light, no colour.
out/heavy: plain_band (the cut: a hard white edge on its path, on the right, dry brush behind it, tiles), plain_line (half of the line that snaps: whole
at the foot, a hair at the top), plain_grass (one torn blade).
python3 plain_textures.py [band line grass]"""
import sys
import numpy as np
from fire_textures import save, smooth, noise
from sea_textures import lines


def band():
    h, w = 1024, 256; q = 1 - np.mgrid[0:h, 0:w][1] / w
    S = lines(h, w, 91, 260, 4, True); m = noise((h, w), (120, 9), 92, True); p = q / (0.50 + 0.05 * noise((h, 1), (110, 0), 93, True))
    a = smooth(1, 0.72, p + 0.10 * m + 0.05 * S); dry = smooth(0.25, 1, p) * smooth(-0.2, 0.9, S * 0.6 + m * 0.6); a = a * (1 - 0.9 * dry)
    k = np.clip(1 - 0.16 * smooth(0.1, 0.9, p), 0, 1)[..., None]; save('plain_band.png', np.array([1.0, 1.0, 1.0]) * k, a * smooth(0, 0.03, q))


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
    for f in sys.argv[1:] or ['band', 'line', 'grass']:
        globals()[f]()
