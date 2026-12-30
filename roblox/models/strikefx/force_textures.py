"""Pictures of the heavy force strike (StrikeForce.lua): weight without a light of its own. Pale lines where air is pressed together, broken earth.
out/heavy: force_fall (air pressed down, tiles), force_cap (the front of the weight from the side, its belly at the foot), force_ring (the shock
over the ground), force_crater (ground that has given way), force_band (the cut, its path on the right, tiles).
python3 force_textures.py [fall cap ring crater band]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines, disc, around

AIR, SHADE = (np.array(c, float) / 255 for c in ((244, 243, 238), (96, 108, 124)))


def air(k):
    k = np.clip(k, 0, 1)[..., None]; return SHADE * (1 - k) + AIR * k


def fall():
    """Streaks of pressed air, dense and short at the sides, a few in the middle; the sides themselves are only a torn line here and there."""
    h, w = 1024, 512; X = np.mgrid[0:h, 0:w][1] / (w - 1) * 2 - 1; q = np.abs(X)
    S, F, L = lines(h, w, 5, 120, 2.2, True), lines(h, w, 6, 60, 1.5, True), lines(h, w, 7, 200, 12, True); broken = noise((h, 4), (46, 1), 9, True)[:, [0]] * (X < 0) + noise((h, 4), (46, 1), 10, True)[:, [0]] * (X >= 0)
    edge = 0.86 + 0.035 * noise((h, 1), (90, 0), 11, True); wall = np.exp(-((q - edge) / 0.022) ** 2) * smooth(-0.1, 1.1, broken)
    dens = 0.18 + 0.82 * smooth(0.2, 0.85, q); st = np.maximum(smooth(2.1 - 1.1 * dens, 3 - 1.0 * dens, S), 0.7 * smooth(2.3 - 1.0 * dens, 3.1 - 1.0 * dens, F)) * (0.45 + 0.55 * dens)
    veil = (0.10 + 0.13 * smooth(0.3, 0.9, q)) * (1 + 0.45 * L); a = np.clip(np.maximum(np.maximum(st * 0.8, wall * 0.6), veil), 0, 1) * smooth(1, 0.84, q)
    save('force_fall.png', air(0.42 + 0.8 * np.maximum(st, wall)), a)


def cap():
    h, w = 512, 512; y, x = np.mgrid[0:h, 0:w].astype(float); X = x / (w - 1) * 2 - 1; Y = y / (h - 1)
    dome = 0.34 + 0.60 * np.sqrt(np.clip(1 - (X / 0.97) ** 2, 0, 1)); d = Y - dome
    n = noise((h, w), (6, 34), 3); f = np.exp(-(d / 0.016) ** 2) + smooth(-0.34, 0, d) * (d < 0) * (0.30 + 0.10 * n) + 0.45 * np.exp(-((d + 0.055) / 0.010) ** 2) * (n > -0.2)
    S = lines(h, w, 13, 90, 3); f = f + 0.5 * smooth(1.2, 2, S) * smooth(-0.42, -0.02, d) * (d < 0)
    save('force_cap.png', air(0.4 + 0.7 * f), np.clip(f, 0, 1) * smooth(1, 0.93, np.abs(X)) * smooth(0, 0.1, Y) * smooth(1, 0.985, Y))


def ring():
    n = 1024; r, a, e, dx, dy = disc(n, 41); q = r / (0.90 + 0.25 * (e - 0.86))
    s = around(noise((512, 1600), (8, 40), 43, True), r, a); t = around(noise((512, 1600), (60, 5), 44, True), r, a); weak = 0.75 + 0.25 * around(noise((512, 1600), (400, 120), 45, True), r, a)
    f = np.exp(-((q - 0.96) / 0.012) ** 2) + 0.55 * np.exp(-((q - 0.90) / 0.008) ** 2) * (s > -0.3) + smooth(0.62, 0.96, q) * (q < 0.96) * (0.20 + 0.10 * t + 0.35 * smooth(1.0, 1.8, t))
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
        A = 2 * np.pi * i / 11 + g.normal(0, 0.14); R = g.uniform(300, 495); jag = np.cumsum(g.normal(0, 1, 14)); jag -= np.linspace(0, jag[-1], 14); t = np.linspace(0.05, 1, 14)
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
    al = smooth(0.10, 0.42, 0.72 + 0.11 * earth + 0.05 * fine - r) # a torn edge
    save('force_crater.png', np.clip(rgb, 0, 1), np.clip(np.maximum(al * 0.96, crack), 0, 1) * smooth(1, 0.97, r))


def band():
    h, w = 1024, 256; x = np.mgrid[0:h, 0:w][1] / w; q = 1 - x
    S = lines(h, w, 61, 150, 3, True); a = np.exp(-((q - 0.05) / 0.018) ** 2) * 0.85
    for c, s_, k in ((0.20, 0.016, 0.5), (0.42, 0.020, 0.32), (0.70, 0.026, 0.18)): a = np.maximum(a, k * np.exp(-((q - c - 0.012 * noise((h, 1), (90, 0), int(c * 100), True)) / s_) ** 2))
    a = np.maximum(a, 0.10 * smooth(1, 0, q)) + 0.18 * smooth(1.2, 2, S) * smooth(1, 0.1, q)
    save('force_band.png', air(0.4 + 0.9 * a), np.clip(a, 0, 1) * smooth(0, 0.02, q) * smooth(1, 0.95, q))


if __name__ == '__main__':
    for w in sys.argv[1:] or ['fall', 'cap', 'ring', 'crater', 'band']:
        globals()[w]()
