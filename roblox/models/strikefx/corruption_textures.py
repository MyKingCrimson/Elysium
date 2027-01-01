"""Pictures of Amaria's corruption strike (StrikeCorruption.lua): pale cloth-white and straight wine lines, no light, no blood, nothing wavy.
out/heavy: wish_sheet (the swing that stays, its path on the right, eight lines to a tile), wish_line (one line in the middle of its tile, laid over a body),
wish_pluck (the same line while it swings like a string), wish_ground (torn pieces of lines round one who was struck: never a closed ring).
python3 corruption_textures.py [sheet line pluck ground]"""
import sys
import numpy as np
from fire_textures import save, smooth, noise
from sea_textures import lines

PALE, WARM, WINE = (np.array(c, float) / 255 for c in ((243, 235, 223), (205, 190, 174), (58, 8, 22)))


def sheet():
    """Pulled linen, a little darker towards its inner edge; the lines cross it dead straight."""
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); q = 1 - (x + 0.5) / w; weave = lines(h, w, 5, 190, 4, True); soft = noise((h, w), (60, 30), 7, True)
    k = np.clip(0.10 + 0.62 * q ** 1.7 + 0.10 * weave + 0.05 * soft - 0.22 * smooth(0.05, 0.0, q), 0, 1); rgb = PALE + (WARM - PALE) * k[..., None]
    t = (y + 0.5) / h * 8; f = np.abs(t % 1 - 0.5) * 128; l = smooth(7.2, 5.0, f) * smooth(0, 0.02, q) * smooth(1, 0.97, q); rgb = rgb + (WINE - rgb) * l[..., None] * 0.96
    save('wish_sheet.png', rgb, smooth(0, 0.012, q) * smooth(1, 0.975, q))


def line(name='wish_line.png', spread=0.0):
    """Wine with a hair of linen on both sides, so that it reads on dark cloth as well as on pale."""
    h, w = 128, 64; f = np.abs((np.mgrid[0:h, 0:w][0] + 0.5) / h - 0.5); bar = lambda c, wd: smooth(wd, wd * 0.72, np.abs(f - c))
    wine = bar(0, 0.068) if not spread else np.maximum(np.maximum(bar(spread, 0.034) * 0.6, bar(0, 0.05) * 0.85), 0.22 * smooth(spread, spread - 0.05, f)); edge = bar(0, 0.105) * 0.42 if not spread else 0.12 * smooth(spread + 0.05, spread, f)
    a = 1 - (1 - wine) * (1 - edge); save(name, PALE + (WINE - PALE) * (wine / np.maximum(a, 1e-3)).clip(0, 1)[..., None], a * 0.97)


def ground():
    """Straight-edged pieces of arcs, each broken off at another place, more of them gone towards the rim."""
    n = 1024; y, x = np.mgrid[0:n, 0:n].astype(float); X, Y = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1; r, a = np.hypot(X, Y), np.arctan2(Y, X); g = np.random.default_rng(12); A = np.zeros((n, n))
    for i in range(9):
        R = 0.17 + i * 0.092
        for _ in range(3):
            if g.random() < 0.05 + 0.05 * i: continue
            c, half = g.uniform(-np.pi, np.pi), g.uniform(0.20, 0.62) * (1 - 0.03 * i); d = np.abs((a - c + np.pi) % (2 * np.pi) - np.pi); A = np.maximum(A, smooth(0.0085, 0.0052, np.abs(r - R)) * smooth(half, half - 0.02 / R, d) * (0.95 - 0.35 * R))
    save('wish_ground.png', np.zeros((n, n, 3)) + WINE, A)


if __name__ == '__main__':
    for w in sys.argv[1:] or ['sheet', 'line', 'pluck', 'ground']:
        line('wish_pluck.png', 0.17) if w == 'pluck' else globals()[w]()
