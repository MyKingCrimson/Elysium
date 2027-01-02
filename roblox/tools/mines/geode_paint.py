"""The geode's three pictures: crystal.png (eight crystals side by side, root below, point above), crystal-light.png (how much each place glows) and rind.png (the layers from the hill's rock to the crystal).   python3 geode_paint.py <out folder> [sapphire: the same crystals in deep blue, as sapphire.png and sapphire-light.png]"""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, map_coordinates
out = sys.argv[1]; BLUE = len(sys.argv) > 2; NAME = '/sapphire' if BLUE else '/crystal'; K = ([(0, (176, 208, 226)), (.2, (96, 156, 212)), (.52, (34, 84, 178)), (1, (10, 26, 92))], (190, 222, 244), (4, 10, 44), (170, 208, 238)) if BLUE else ([(0, (226, 212, 236)), (.24, (194, 158, 224)), (.56, (124, 62, 190)), (1, (56, 15, 108))], (232, 214, 244), (26, 8, 52), (224, 206, 240)); N = 1024; g = np.random.default_rng(5)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def nz(sx, sy, wrap=True):
    a = G(g.normal(size=(N, N)), (sy, sx), mode='wrap'); return a / a.std()
def ramp(t, st): x = [q[0] for q in st]; return np.stack([np.interp(t, x, [q[1][i] for q in st]) for i in range(3)], -1)
def cracks(n, wob): # thin broken lines: the edges between random cells
    from scipy.spatial import cKDTree
    p = g.random((n, 2)) * N; q = np.concatenate([p + np.array(o) * N for o in ((0, 0), (N, 0), (-N, 0), (0, N), (0, -N))]); y, x = np.mgrid[:N, :N]; w = nz(26, 26) * wob, nz(26, 26) * wob
    d = cKDTree(q).query(np.stack([x + w[0], y + w[1]], -1).reshape(-1, 2), 2)[0]; return (d[:, 1] - d[:, 0]).reshape(N, N)
y, x = np.mgrid[:N, :N]; v = 1 - (y + .5) / N; col = x // (N // 8); u = (x % (N // 8) + .5) / (N // 8); tone = (col + .5) / 8
t = v + .07 * nz(40, 60) + .05 * nz(9, 14)
c = ramp(t, K[0]) * ramp(tone, [(0, (.66, .63, .74)), (.5, (.87, .85, .91)), (1, (1., .98, 1.))])
c *= (1 + .05 * nz(3, 30) + .035 * nz(2, 2))[..., None]                       # growth lines along the crystal
vein = ss(3.2, .6, cracks(260, 7)) * ss(.2, .9, nz(30, 30)); c += (np.array(K[1]) - c) * (vein * .34)[..., None]
deep = ss(4., .6, cracks(70, 12)) * ss(.3, 1., nz(44, 44)); c += (np.array(K[2]) - c) * (deep * .5)[..., None]
e = np.minimum(u, 1 - u); worn = ss(1., .25, e / (.022 + .09 * ss(.3, 1.6, nz(7, 12)))); c += (np.array(K[3]) - c) * (worn * .42)[..., None]
Image.fromarray(np.clip(c, 0, 255).astype('u1')).save(out + NAME + '.png', optimize=True)
l = np.interp(t, [0, .3, .65, 1], [1., .78, .46, .22]) * np.interp(tone, [0, .5, 1], [.45, .68, 1.]) * (1 + .10 * nz(14, 30)) + vein * .22 + worn * .12 - deep * .3
Image.fromarray(np.clip(l * 235, 6, 255).astype('u1')).convert('RGB').save(out + NAME + '-light.png', optimize=True)
if BLUE: sys.exit()
M = 512; z = lambda a: a[::2, ::2]; u = (np.arange(M) + .5) / M; u = np.tile(u, (M, 1)); u = u * .75 + .25 + .022 * z(nz(10, 34)) + .010 * z(nz(3, 7))
r = ramp(u, [(.25, (96, 96, 100)), (.31, (100, 100, 106)), (.34, (214, 214, 218)), (.42, (126, 136, 158)), (.48, (224, 222, 228)), (.58, (150, 140, 186)), (.64, (206, 196, 226)), (.74, (116, 74, 176)), (.90, (58, 26, 112)), (1, (44, 20, 88))]) * (1 + .07 * z(nz(3, 3)) + .06 * z(nz(2, 22)))[..., None]
Image.fromarray(np.clip(r, 0, 255).astype('u1')).save(out + '/rind.png', optimize=True)
