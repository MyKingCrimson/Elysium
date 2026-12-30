"""Pictures of the heavy ash strike (StrikeAsh.lua): dead grey ash in heavy round billows, light from above, no light of its own.
out/heavy: ash_billow (four billows, one above the other: a beam shows a quarter of it), ash_ground (ash that lies), ash_band (the cut, its path on the right, tiles).
python3 ash_textures.py [billow ground band]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines, disc

DARK, MID, PALE, SKY = (np.array(c, float) / 255 for c in ((52, 48, 47), (120, 115, 109), (190, 184, 174), (228, 223, 213)))


def ramp(k):
    xs = (0, 0.4, 0.75, 1); cs = np.array((DARK, MID, PALE, SKY)); return np.stack([np.interp(np.clip(k, 0, 1), xs, cs[:, c]) for c in range(3)], -1)


def one(seed, n=512):
    """A heap of balls inside balls: height of the front, then lit from above left."""
    g = np.random.default_rng(seed); y, x = np.mgrid[0:n, 0:n].astype(float); X = (x + 0.5) / n * 2 - 1; Y = (y + 0.5) / n * 2 - 1
    wx, wy = noise((n, n), (40, 40), seed + 50) * 0.018, noise((n, n), (40, 40), seed + 51) * 0.018; X = X + wx; Y = Y + wy; z = np.full((n, n), -9.0)
    big = [(0, 0.05, 0.56)] + [(0.46 * np.cos(t + g.normal(0, 0.25)), 0.05 + 0.42 * np.sin(t + g.normal(0, 0.25)), g.uniform(0.28, 0.42)) for t in np.linspace(0, 6.28, 8)[:-1]]
    for cx, cy, R in big:
        z = np.maximum(z, np.where((X - cx) ** 2 + (Y - cy) ** 2 < R * R, np.sqrt(np.clip(R * R - (X - cx) ** 2 - (Y - cy) ** 2, 0, None)) * 0.9, -9))
    base = z.copy()
    for i in range(95): # cauliflower: small ones sit on the big ones
        cx, cy = g.uniform(-0.82, 0.82, 2); R = g.uniform(0.09, 0.25); iy, ix = int((cy + 1) / 2 * n), int((cx + 1) / 2 * n); z0 = base[np.clip(iy, 0, n - 1), np.clip(ix, 0, n - 1)]
        if z0 < 0: continue
        z = np.maximum(z, np.where((X - cx) ** 2 + (Y - cy) ** 2 < R * R, z0 - R * 0.45 + np.sqrt(np.clip(R * R - (X - cx) ** 2 - (Y - cy) ** 2, 0, None)), -9))
    inside = z > -5; zz = np.where(inside, z, 0) + 0.010 * noise((n, n), (7, 7), seed + 60); zz = nd.gaussian_filter(zz, 5) + 0.012 * noise((n, n), (14, 14), seed + 62); gy, gx = np.gradient(zz, 2 / n); L = np.sqrt(1 + gx ** 2 + gy ** 2)
    l = (0.38 * gx + 0.72 * gy + 0.58) / L; hollow = np.clip((nd.gaussian_filter(zz, 16) - zz) * 5, 0, 1)
    k = 0.33 + 0.50 * np.clip(l, -0.35, 1) - 0.55 * hollow - 0.16 * smooth(-0.1, 0.8, Y) + 0.03 * noise((n, n), (4, 4), seed + 61)
    r = np.hypot(X, Y); al = nd.gaussian_filter(inside.astype(float), 2.2); al = nd.gaussian_filter(al, 9); al = smooth(0.38, 0.85, al + 0.13 * noise((n, n), (16, 16), seed + 63) + 0.06 * noise((n, n), (5, 5), seed + 64)) * smooth(0.99, 0.90, r); return ramp(k), al


def billow():
    p = [one(s) for s in (3, 11, 23, 37)]; rgb, a = np.concatenate([q[0] for q in p]), np.concatenate([q[1] for q in p])
    from PIL import Image
    im = Image.fromarray((np.dstack([rgb, a]).clip(0, 1) * 255).astype(np.uint8)).resize((256, 1024), Image.LANCZOS); v = np.asarray(im, float) / 255; save('ash_billow.png', v[..., :3], v[..., 3])


def ground():
    n = 1024; r, a, e, dx, dy = disc(n, 71); m = noise((n, n), (70, 70), 72); f = noise((n, n), (6, 6), 73); drift = noise((n, n), (12, 60), 74)
    k = 0.62 + 0.10 * m + 0.05 * f + 0.09 * drift; al = smooth(0.0, 0.45, 0.80 + 0.15 * m + 0.07 * f - r) * (0.82 + 0.10 * drift) * smooth(1, 0.95, r)
    save('ash_ground.png', ramp(k), np.clip(al, 0, 0.95))


def band():
    h, w = 1024, 256; x = np.mgrid[0:h, 0:w][1] / w; q = 1 - x
    m = noise((h, w), (34, 26), 81, True); f = noise((h, w), (9, 8), 82, True); S = lines(h, w, 83, 80, 5, True)
    p = q / (0.72 + 0.12 * noise((h, 1), (60, 0), 84, True)); al = smooth(0.05, 0.55, 1 - p + 0.22 * m + 0.12 * f) * smooth(0, 0.03, q); lip = np.exp(-((q - 0.04) / 0.022) ** 2)
    save('ash_band.png', ramp(0.5 + 0.13 * m + 0.10 * f + 0.05 * S + 0.6 * lip - 0.15 * p), np.clip(np.maximum(al * (0.9 - 0.25 * p), lip), 0, 1) * smooth(1, 0.95, q))


if __name__ == '__main__':
    for w in sys.argv[1:] or ['billow', 'ground', 'band']:
        globals()[w]()
