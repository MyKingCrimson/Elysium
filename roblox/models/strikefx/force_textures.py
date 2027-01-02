"""Pictures of the heavy force strike (StrikeForce.lua): weight without a light of its own. Pale lines where air is pressed together, broken earth.
out/heavy: force_cap (the front of the weight from the side, its belly at the foot), force_ring (the shock
over the ground), force_crater (ground that was shoved away, towards the top of the picture), force_band (the cut, its path on the right, tiles).
python3 force_textures.py [cap ring crater band]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines, disc, around

AIR, SHADE = (np.array(c, float) / 255 for c in ((244, 243, 238), (96, 108, 124)))


def air(k):
    k = np.clip(k, 0, 1)[..., None]; return SHADE * (1 - k) + AIR * k


def cap():
    h, w = 512, 512; y, x = np.mgrid[0:h, 0:w].astype(float); X = x / (w - 1) * 2 - 1; Y = y / (h - 1)
    dome = 0.34 + 0.60 * np.sqrt(np.clip(1 - (X / 0.97) ** 2, 0, 1)); d = Y - dome
    n = noise((h, w), (6, 34), 3); f = np.exp(-(d / 0.016) ** 2) + smooth(-0.34, 0, d) * (d < 0) * (0.30 + 0.10 * n) + 0.45 * np.exp(-((d + 0.055) / 0.010) ** 2) * (n > -0.2)
    S = lines(h, w, 13, 90, 3); f = f + 0.5 * smooth(1.2, 2, S) * smooth(-0.42, -0.02, d) * (d < 0)
    save('force_cap.png', air(0.4 + 0.7 * f), np.clip(f, 0, 1) * smooth(1, 0.93, np.abs(X)) * smooth(0, 0.1, Y) * smooth(1, 0.985, Y))


def ring():
    n = 1024; r, a, e, dx, dy = disc(n, 41); q = r / (0.90 + 0.25 * (e - 0.86))
    s = around(noise((512, 1600), (8, 40), 43, True), r, a); t = around(noise((512, 1600), (60, 5), 44, True), r, a); weak = 0.75 + 0.25 * around(noise((512, 1600), (400, 120), 45, True), r, a)
    # pushed air and dust in torn flakes: never a closed line, since outlines on the ground are the signs of abilities (where to get out of)
    tears = smooth(-0.7, 1.0, around(noise((512, 1600), (200, 16), 46, True), r, a))
    f = tears * (smooth(0.50, 0.90, q) * smooth(1.03, 0.90, q) * (0.45 + 0.2 * s + 0.5 * smooth(0.4, 1.8, t)))
    save('force_ring.png', air(0.45 + 0.6 * f), np.clip(f * weak, 0, 1) * smooth(1, 0.98, r))


def crater():
    """Pressed earth, darker to the middle, cracked in plates; the longest cracks run out into the grass."""
    n = 1024; r, a, e, dx, dy = disc(n, 51); g = np.random.default_rng(8); yy, xx = np.mgrid[0:n, 0:n].astype(float)
    crack = np.zeros((n, n)); s = np.linspace(0, 1, 60)
    def road(p, wd):
        for (x0, y0), (x1, y1), w0 in zip(p[:-1], p[1:], wd):
            x_, y_ = min(x0, x1) - 14, min(y0, y1) - 14; X_, Y_ = max(x0, x1) + 14, max(y0, y1) + 14
            sl = (slice(max(0, int(y_)), min(n, int(Y_) + 1)), slice(max(0, int(x_)), min(n, int(X_) + 1)))
            if sl[0].stop <= sl[0].start or sl[1].stop <= sl[1].start: continue
            u = np.clip(((xx[sl] - x0) * (x1 - x0) + (yy[sl] - y0) * (y1 - y0)) / max((x1 - x0) ** 2 + (y1 - y0) ** 2, 1e-6), 0, 1)
            crack[sl] = np.maximum(crack[sl], smooth(w0 + 1.2, w0 - 0.6, np.hypot(xx[sl] - x0 - u * (x1 - x0), yy[sl] - y0 - u * (y1 - y0))))
    arms = []
    for i in range(11):
        A = 2 * np.pi * i / 11 + g.normal(0, 0.14); ahead = 0.5 - 0.5 * np.sin(A); R = g.uniform(0.85, 1.0) * (170 + 325 * ahead ** 1.2); jag = np.cumsum(g.normal(0, 1, 14)); jag -= np.linspace(0, jag[-1], 14); t = np.linspace(0.05, 1, 14)
        p = [(512 + R * k * np.cos(A) - 13 * j * np.sin(A), 512 + R * k * np.sin(A) + 13 * j * np.cos(A)) for k, j in zip(t, jag)]; arms.append(p); road(p, np.linspace(9, 0.6, 13))
        for k in (5, 8, 10):
            if g.random() < 0.75:
                B = A + g.choice([-1, 1]) * g.uniform(0.6, 1.1); l = g.uniform(60, 130) * (1.2 - k / 14); q = [p[k]]
                for m in range(4): B += g.normal(0, 0.35); q.append((q[-1][0] + l / 4 * np.cos(B), q[-1][1] + l / 4 * np.sin(B)))
                road(q, np.linspace(4.5, 0.4, 4))
    for ring_ in (3, 6): # plates break across
        for p, q in zip(arms, arms[1:] + arms[:1]):
            if g.random() < 0.85:
                a0, b0 = np.array(p[ring_]), np.array(q[min(13, ring_ + g.integers(-1, 2))]); m = (a0 + b0) / 2 + (np.array([512, 512]) - (a0 + b0) / 2) * g.uniform(-0.25, 0.1); road([tuple(a0), tuple(m), tuple(b0)], [5, 5])
    earth = noise((n, n), (26, 26), 53); fine = noise((n, n), (5, 5), 54); bowl = smooth(0.62, 0.05, r)
    E0, E1, E2 = (np.array(c, float) / 255 for c in ((23, 17, 12), (84, 66, 48), (150, 126, 96)))
    k = np.clip(0.52 + 0.13 * earth + 0.10 * fine - 0.22 * bowl, 0, 1)[..., None]; rgb = np.where(k < 0.5, E0 + (E1 - E0) * k * 2, E1 + (E2 - E1) * (k - 0.5) * 2)
    lip = np.clip(np.roll(nd.gaussian_filter(crack, 1.2), (3, 3), (0, 1)) - crack, 0, 1)[..., None]; rgb = rgb * (1 - 0.7 * lip) + E2 * 1.15 * 0.7 * lip; rgb = rgb * (1 - crack[..., None]) + E0 * 0.6 * crack[..., None]
    up = np.clip(-(yy - 512) / 512, -1, 1); al = smooth(0.10, 0.42, 0.72 + 0.11 * earth + 0.05 * fine - np.hypot((xx - 512) / 512 * (1.25 - 0.25 * up), (yy - 512) / 512 * np.where(up > 0, 0.95, 1.9))) # a torn edge
    save('force_crater.png', np.clip(rgb, 0, 1), np.clip(np.maximum(al * 0.96, crack), 0, 1) * smooth(1, 0.97, r))


def band():
    h, w = 1024, 256; x = np.mgrid[0:h, 0:w][1] / w; q = 1 - x
    S = lines(h, w, 61, 150, 3, True); a = np.exp(-((q - 0.05) / 0.018) ** 2) * 0.85
    for c, s_, k in ((0.17, 0.020, 0.7), (0.34, 0.024, 0.5), (0.55, 0.030, 0.34), (0.78, 0.034, 0.2)): a = np.maximum(a, k * np.exp(-((q - c - 0.016 * noise((h, 1), (90, 0), int(c * 100), True)) / s_) ** 2))
    a = np.maximum(a, 0.34 * smooth(1, 0, q) * (1 + 0.35 * lines(h, w, 62, 220, 9, True))) + 0.30 * smooth(0.9, 2, S) * smooth(1, 0.1, q)
    save('force_band.png', air(0.4 + 0.9 * a), np.clip(a, 0, 1) * smooth(0, 0.02, q) * smooth(1, 0.95, q))


if __name__ == '__main__':
    for w in sys.argv[1:] or ['cap', 'ring', 'crater', 'band']:
        globals()[w]()
