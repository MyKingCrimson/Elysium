"""The Ruby Cave's rock: dry red sandstone in flat beds with sharp broken edges. Tiles in both directions, 20 studs.
    python3 redrock.py            writes mines/upload/MineRockRed_Color.png and _Normal.png in the project folder"""
import numpy as np, sys
from PIL import Image
from scipy.ndimage import gaussian_filter, uniform_filter
N = 1024; g = np.random.default_rng(23); X, Y = np.meshgrid(np.arange(N), np.arange(N)); TO = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/mines/upload/'
wrap = lambda a, s: gaussian_filter(a, s, mode='wrap')


def noise(sx, sy, seed): a = wrap(np.random.default_rng(seed).normal(size=(N, N)), (sy, sx)); return (a - a.mean()) / a.std()


def edge(step, amp):                             # a broken line across the tile: straight pieces, sharp corners, small steps
    k = [0]
    while k[-1] < N: k.append(k[-1] + int(g.uniform(.4, 1.6) * step) + 3)
    k = np.array(k[:-1]); v = g.uniform(-amp, amp, len(k)); jump = np.repeat(g.uniform(-amp, amp, len(k) // 2 + 1), 2)[:len(k)] * .7; return np.interp(np.arange(N), np.r_[k, N], np.r_[v + jump, (v + jump)[0]])


top = [0.]
while top[-1] < N - 40: top.append(top[-1] + g.choice([16, 24, 38, 58, 84], p=[.14, .2, .26, .24, .16]) * g.uniform(.85, 1.2))
top = np.array(top[:-1]); B = len(top); slow = edge(190, 9.); lines = [t + edge(30, 3.) + edge(120, 9.) + slow for t in top]; lines = list(np.maximum.accumulate(np.array(lines) + 0., 0)); lines = [np.minimum(l, lines[0] + N - 3) for l in lines]; bed = np.zeros((N, N), int) + B - 1
for i, l in enumerate(lines): bed[Y >= l[None, :]] = i
bed[Y < lines[0][None, :]] = B - 1
start = np.array(lines + [lines[0] + N]); yy = np.where(Y < lines[0][None, :], Y + N, Y); deep = yy - start[bed, X]; thick = start[bed + 1, X] - start[bed, X]; low = thick - deep
# upright breaks cut every bed into blocks, each a little further out or in
block = np.zeros((N, N)); joint = np.full((N, N), 99.); tone = np.zeros((N, N)); hue = np.zeros((N, N)); lean = np.zeros((N, N))
for i in range(B):
    t = float(np.median(thick[bed == i])); c = [g.uniform(0, 120)]
    while c[-1] < N - 60: c.append(c[-1] + max(46, t * g.uniform(1.4, 4.6)))
    c = np.array(c); m = bed == i; way = np.interp(deep[m], np.arange(0, 140, 9), g.uniform(-2.4, 2.4, 16)) + deep[m] * g.uniform(-.22, .22); x = X[m] - way
    k = np.searchsorted(c, x % N) % len(c) ; d = np.min([np.abs((x[:, None] - c + N / 2) % N - N / 2)], axis=0).min(1); o = g.uniform(-1, 1, len(c)); base = g.uniform(-1.3, 1.3)
    block[m] = base + .55 * o[k]; joint[m] = d; tone[m] = g.uniform(-.13, .10) + (.05 * g.uniform(-1, 1, len(c)))[k]; hue[m] = g.uniform(0, 1); lean[m] = g.uniform(-1, 1, len(c))[k] * ((deep[m] / np.maximum(thick[m], 1)) - .5)
# broken faces: flat facets, wider than high, each tilted its own way, with a sharp edge where two meet
from scipy.spatial import cKDTree
n = 420; pt = np.c_[g.uniform(0, N, n), g.uniform(0, N, n)]; al = np.concatenate([pt + [a * N, b * N] for a in (-1, 0, 1) for b in (-1, 0, 1)]) * [1, 2.1]; wx, wy = X + 5 * noise(9, 9, 11), Y + 3 * noise(9, 9, 12)
_, near = cKDTree(al).query(np.c_[(wx + 40 * (bed % 3)).ravel() % N, wy.ravel() % N * 2.1], workers=4); near = near.reshape(N, N); tilt = g.uniform(-1, 1, (n, 2)); o_ = g.uniform(-1, 1, n); id_ = near % n
dx = ((wx + 40 * (bed % 3)) % N) - al[near][..., 0]; dy = (wy % N) - al[near][..., 1] / 2.1; facet = tilt[id_][..., 0] * dx * .055 + tilt[id_][..., 1] * dy * .10 + o_[id_] * 1.7
split = g.uniform(size=(B, 64))[bed, (np.clip(joint, 0, 0) + (X // 90)).astype(int) % 64] > .5     # only some of the upright breaks stand open
open_ = np.random.default_rng(4).uniform(size=B)[bed]                       # some seams are deep shadow, some only a line
lam = np.sin(yy * .62 + 2.2 * noise(60, 5, 3)) * .03 + noise(9, 2.2, 5) * .09      # the thin sheets sand was laid in
grain = np.random.default_rng(6).normal(size=(N, N)); chips = noise(5, 3.2, 7); chips = np.where(chips > 1.35, -.55, 0) + np.where(noise(9, 4, 8) > 1.5, .4, 0)
h = facet + block * 1.7 + lean * 1.6 + lam + chips + .05 * grain
h -= (1.2 + 4.8 * open_) * np.clip(1 - np.minimum(deep, low) / (1.5 + 2.6 * open_), 0, 1) + (.5 + 2.8 * split) * np.clip(1 - joint / 2.2, 0, 1); h -= .9 * np.clip(1 - deep / 5, 0, 1) * (open_ > .4)
hs = wrap(h, .55); ao = np.clip((hs - wrap(hs, 9)) * .055, -.24, .10) + np.clip((hs - wrap(hs, 2.5)) * .06, -.26, .10)
P = np.array([(98, 47, 28), (116, 56, 31), (130, 67, 36), (138, 80, 44), (148, 96, 57)], float); q = np.clip(hue * 2.2 + 1.4 + .95 * noise(80, 44, 13), 0, 4.999); i = np.minimum(q.astype(int), 3); f_ = (q - i)[..., None]; C = P[i] * (1 - f_) + P[i + 1] * f_
C = C * (1 + tone * .7 + .05 * tilt[id_][..., 1] + ao * 1.35 + .035 * grain * .6 + .05 * lam)[..., None]; stain = np.clip(noise(7, 46, 9) - .9, 0, 1.4)[..., None]; C = C * (1 - .07 * stain) ; dust = (np.clip(1 - deep / 4, 0, 1) * (block > .4))[..., None]; C = C * (1 - .22 * dust) + np.array([166, 118, 74]) * .22 * dust
Image.fromarray(np.clip(C, 0, 255).astype('u1')).save(TO + 'MineRockRed_Color.png')
gx = (np.roll(hs, -1, 1) - np.roll(hs, 1, 1)) / 2; gy = (np.roll(hs, -1, 0) - np.roll(hs, 1, 0)) / 2; n = np.stack([-gx * .55, gy * .55, np.ones_like(gx)], -1); n /= np.linalg.norm(n, axis=-1)[..., None]
Image.fromarray(((n * .5 + .5) * 255).astype('u1')).save(TO + 'MineRockRed_Normal.png')
