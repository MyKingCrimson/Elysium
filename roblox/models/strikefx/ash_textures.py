"""Pictures of the heavy ash strike (StrikeAsh.lua): colour that is drawn out of a body and dies on the way. No light of its own.
out/heavy: ash_ink (upright, a strand of colour like ink in water, white so it can take any colour; the body at the foot, torn to crumbs at the top), ash_flake (4x4: a burnt flake that curls as it falls),
ash_ground (grass that has lost its colour), ash_band (the cut, its path on the right, tiles).
python3 ash_textures.py [ink flake ground band]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines, disc

DARK, MID, PALE, SKY = (np.array(c, float) / 255 for c in ((52, 48, 47), (120, 115, 109), (190, 184, 174), (228, 223, 213)))


def ramp(k):
    xs = (0, 0.4, 0.75, 1); cs = np.array((DARK, MID, PALE, SKY)); return np.stack([np.interp(np.clip(k, 0, 1), xs, cs[:, c]) for c in range(3)], -1)


def ink():
    """Fine sheets folded into each other, dense at their edges, clear between them; the top end breaks up into crumbs."""
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); t = 1 - y / (h - 1); X = (x + 0.5) / w * 2 - 1; A = np.zeros((h, w)); K = np.zeros((h, w)); g = np.random.default_rng(6)
    for i in range(9):
        a, b = g.uniform(1.6, 4.2, 2); f0, f1 = g.uniform(0, 6.28, 2); amp = g.uniform(0.10, 0.42)
        c = amp * np.sin(t * a * 3.1 + f0) * (0.25 + t) + 0.05 * noise((h, 1), (70, 0), 20 + i); wd = (0.07 + 0.20 * np.abs(np.sin(t * b * 3.1 + f1))) * (1 - 0.35 * t); q = (X - c) / wd
        side = 1 if i % 2 else -1; sheet = (np.abs(q) < 1) * (0.16 + 0.75 * np.clip((q * side + 1) / 2, 0, 1) ** 5) * smooth(1, 0.92, np.abs(q)); A = 1 - (1 - A) * (1 - sheet * 0.8); K = np.maximum(K, sheet)
    fine = lines(h, w, 41, 130, 3); A = A * (0.86 + 0.14 * fine); eat = noise((h, w), (16, 13), 42) + 0.55 * noise((h, w), (6, 5), 43); left = smooth(-0.15, 0.10, eat - 3.0 * (t - 0.62))
    A = nd.gaussian_filter(A, 0.6) * left * smooth(0, 0.05, t) * smooth(1, 0.97, t) * smooth(1, 0.9, np.abs(X)); k = np.clip(0.72 + 0.28 * K + 0.05 * fine, 0, 1); save('ash_ink.png', np.repeat(k[..., None], 3, 2), np.clip(A * 1.7, 0, 0.97))


def flake():
    c = 128; big = np.zeros((512, 512, 4)); Y, X = np.mgrid[0:c, 0:c].astype(float); X = (X + 0.5) / c * 2 - 1; Y = (Y + 0.5) / c * 2 - 1; n0 = noise((c, c), (16, 16), 5); n1 = noise((c, c), (5, 5), 6)
    for i in range(16):
        t = i / 16 * 2 * np.pi; u = X * np.cos(0.6 * np.sin(t)) + Y * np.sin(0.6 * np.sin(t)); v = -X * np.sin(0.6 * np.sin(t)) + Y * np.cos(0.6 * np.sin(t)); sq = 0.30 + 0.62 * abs(np.cos(t)); vv = (v + 0.22 * np.sin(t) * u * u) / sq
        d = np.hypot(u * 1.05, vv) + 0.20 * n0 + 0.08 * n1; al = smooth(0.80, 0.72, d) * smooth(-0.75, -0.55, n1 + 1.1 * (0.78 - d)); k = 0.34 + 0.16 * np.sin(t) * u + 0.10 * n0 + 0.30 * smooth(0.55, 0.74, d) + 0.12 * (np.cos(t) > 0)
        j, q = divmod(i, 4); big[j * c:(j + 1) * c, q * c:(q + 1) * c] = np.dstack([ramp(k), al])
    save('ash_flake.png', big[..., :3], big[..., 3])


def ground():
    """Grass with no colour left in it: dead blades in every direction over dull soil, thinning out into the living ones."""
    n = 1024; r, a, e, dx, dy = disc(n, 71); g = np.random.default_rng(9); m = noise((n, n), (60, 60), 72); f = noise((n, n), (6, 6), 73); rgb = np.zeros((n, n, 3)) + (DARK * 0.55 + MID * 0.45); al = 0.88 * smooth(0.05, 0.6, 0.90 + 0.18 * m - r)
    rgb = rgb * (1 + 0.10 * f + 0.08 * m)[..., None]
    for i in range(5200):
        R = 0.97 * np.sqrt(g.random()); t = g.uniform(0, 6.283)
        if g.random() < smooth(0.62, 1.0, R): continue
        cx, cy = 512 + 512 * R * np.cos(t), 512 + 512 * R * np.sin(t); L = g.uniform(9, 26); w = g.uniform(1.4, 3.0); b = g.uniform(0, 6.283); x0, x1, y0, y1 = [int(np.clip(v, 0, n)) for v in (cx - L, cx + L, cy - L, cy + L)]
        if x1 - x0 < 3 or y1 - y0 < 3: continue
        Y, X = np.mgrid[y0:y1, x0:x1]; u = ((X - cx) * np.cos(b) + (Y - cy) * np.sin(b)) / L; v = (-(X - cx) * np.sin(b) + (Y - cy) * np.cos(b)) / (w * np.clip(1 - np.abs(u), 0.02, 1)); q = smooth(1.2, 0.7, np.abs(v)) * (np.abs(u) < 1)
        c = DARK + (PALE - DARK) * g.uniform(0.15, 0.85); rgb[y0:y1, x0:x1] = rgb[y0:y1, x0:x1] * (1 - q[..., None]) + c * q[..., None]; al[y0:y1, x0:x1] = np.maximum(al[y0:y1, x0:x1], q * 0.95)
    save('ash_ground.png', np.clip(rgb, 0, 1), al * smooth(1, 0.96, r))


def band():
    """A dry brush of charcoal: dark fibres, one pale lip on the blade's way."""
    h, w = 1024, 256; x = np.mgrid[0:h, 0:w][1] / w; q = 1 - x; S, F = lines(h, w, 83, 150, 5, True), lines(h, w, 84, 70, 2.4, True); m = noise((h, w), (50, 14), 81, True)
    p = q / (0.80 + 0.10 * noise((h, 1), (60, 0), 85, True)); al = smooth(1.5 * p - 0.6, 1.5 * p + 0.5, 0.45 * S + 0.25 * F + 0.2 * m + 0.35) * smooth(1, 0.8, p); lip = np.exp(-((q - 0.03) / 0.014) ** 2)
    save('ash_band.png', ramp(0.24 + 0.10 * S + 0.06 * F + 0.7 * lip), np.clip(np.maximum(al * 0.85, lip * 0.9), 0, 1) * smooth(0, 0.012, q) * smooth(1, 0.95, q))


if __name__ == '__main__':
    for w in sys.argv[1:] or ['ink', 'flake', 'ground', 'band']:
        globals()[w]()
