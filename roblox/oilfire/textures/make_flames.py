"""The flame pictures for the game: 48 frames that run in a circle, colour and cover baked in, one PNG each.
Usage: python3 make_flames.py <folder with fire_<name>.bin>   (made by the gas simulation, project files skybox/sunless-fire/tool/sim.py + pack.py)"""
import sys, os, numpy as np
from PIL import Image
from scipy.ndimage import zoom, gaussian_filter
SRC = sys.argv[1]; OUT = os.path.dirname(os.path.abspath(__file__))
STOPS = [(0, (0, 0, 0)), (.22, (.20, .008, .004)), (.44, (.72, .045, .014)), (.63, (1, .17, .03)), (.84, (1, .42, .085)), (1, (1, .80, .40))]
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def noise(h, w, seed, sx, sy):
    r = np.random.default_rng(seed).random((h // sy + 3, w // sx + 3)); z = zoom(r, (sy, sx), order=3)[:h, :w]; return (z - z.mean()) / z.std()
def film(name):
    raw = np.fromfile(f'{SRC}/fire_{name}.bin', np.uint8); w, h, n = np.frombuffer(raw[:12].tobytes(), np.uint32)
    return raw[12:].reshape(n, h, w, 4)[:, ::-1]                          # first row = top
def frame(F, f):
    """Picture f of 48; the last sixteen of the 64 run into the first, so there is no jump."""
    f %= 48; a = F[f].astype(np.float32) / 255
    if f < 16:
        k = ss(0, 16, f + .5); a = a * k + F[f + 48].astype(np.float32) / 255 * (1 - k)
    return a
def paint(a, foot, seed):
    """Colour (premultiplied) and cover of one picture of the simulation."""
    H, W = a.shape[:2]; y = np.linspace(1, 0, H)[:, None]; x = np.linspace(0, 1, W)[None]
    na, nb = noise(H, W, seed, 40, 40), noise(H, W, seed + 2, 18, 18); heat, smoke, cover = a[..., 0], a[..., 1], a[..., 3]
    # no straight borders: sides and top thin out along a torn line, the foot melts into the water in an arch
    j = .035 * na + .02 * nb
    edge = ss(.0, .16, x + j) * ss(1., .84, x + j) * ss(1., .80, y + j * 1.6)
    edge = edge * ss(0, foot * .9 + .02, y - foot * (abs(x - .5) * 2) ** 2.2 * .9 + j * .8)
    hot = np.clip(heat ** .92 * (.93 + .07 * na * ss(.6, .9, heat)) * (1 - .30 * ss(.3, 1, y)) * (.50 + .50 * ss(.0, .20, y)), 0, 1)
    core = np.exp(-(((y - .2) / .22) ** 2)) * np.clip(1 - (abs(x - .5) * 2) ** 2, 0, 1)
    # inside the pale heart the boiling must stay visible: what differs there is spread wide
    hot = np.where(hot > .62, .62 + (hot - .62) * (.55 + .30 * core) + .10 * (gaussian_filter(smoke, 1.5) - .5) + .035 * nb * ss(.62, .8, hot), hot).clip(0, 1)
    c = np.stack([np.interp(hot, [q[0] for q in STOPS], [q[1][i] for q in STOPS]) for i in range(3)], -1)
    c += (smoke * (1 - hot))[..., None] * np.array([.30, .030, .012])
    al = np.clip(np.maximum(cover, ss(.15, .6, hot)), 0, 1) * edge
    return np.concatenate([c * al[..., None], al[..., None]], -1)
def small(p, w, h):
    return np.stack([np.asarray(Image.fromarray(p[..., i]).resize((w, h), Image.LANCZOS)) for i in range(4)], -1).clip(0, 1)
def lay(to, p, x, y):
    """Puts a picture over another, its foot at y pixels from below, its middle at x."""
    h, w = p.shape[:2]; H, W = to.shape[:2]; x0 = int(x - w / 2); y0 = H - int(y) - h
    a0, a1, b0, b1 = max(x0, 0), min(x0 + w, W), max(y0, 0), min(y0 + h, H); q = p[b0 - y0:b1 - y0, a0 - x0:a1 - x0]
    to[b0:b1, a0:a1] = q + to[b0:b1, a0:a1] * (1 - q[..., 3:])
def save(out, name):
    al = out[..., 3:]; rgb = np.where(al > 1e-3, out[..., :3] / np.maximum(al, 1e-3), 0).clip(0, 1)
    # the colour runs on under the clear parts: filtering must not pull in black
    b = np.concatenate([gaussian_filter(rgb * al, (5, 5, 0)), gaussian_filter(al, (5, 5, 0))], -1)
    fill = np.where(b[..., 3:] > 1e-4, b[..., :3] / np.maximum(b[..., 3:], 1e-4), np.array([.5, .04, .015])); rgb = np.where(al > .02, rgb, fill)
    full = np.zeros((1024, 1024, 4), np.float32); full[..., :3] = (.5, .04, .015); full[:out.shape[0], :out.shape[1]] = np.concatenate([rgb, al], -1)
    Image.fromarray((full * 255 + .5).astype(np.uint8)).save(f'{OUT}/oil_{name}.png', optimize=True); print(name, os.path.getsize(f'{OUT}/oil_{name}.png') // 1024, 'kB')
def window(w, h):
    """Nothing of a flame or its smoke may reach the border of its cell: it would show as a straight edge."""
    x = (np.arange(w) + .5) / w; y = (np.arange(h) + .5) / h
    return (ss(.0, .11, x) * ss(.0, .11, 1 - x) * ss(.0, .12, y)[:, None] * np.stack([ss(.01 + .05 * v, .10 + .16 * v, 1 - y) for v in .5 + .5 * np.sin(x * 23 + 2 * np.sin(x * 9))], 1))[..., None]
def sheet(name, cols, rows, cw, ch, cell):
    out = np.zeros((rows * ch, cols * cw, 4), np.float32); soft = window(cw - 4, ch - 4)
    for f in range(48):
        r, q = divmod(f, cols); out[r * ch + 2:(r + 1) * ch - 2, q * cw + 2:(q + 1) * cw - 2] = small(cell(f), cw - 4, ch - 4) * soft
    save(out, name)
WALL, TOWER, TOWER2 = film('wall2'), film('tower'), film('tower2')
def field(f):
    """A long burning wall: five flames of uneven height side by side, each at another moment, smoke of two pillars behind them, gaps between."""
    to = np.zeros((408, 816, 4), np.float32)
    lay(to, small(paint(frame(TOWER, f + 9), .10, 11), 230, 396), 300, 12)
    lay(to, small(paint(frame(TOWER2, f + 31), .10, 13), 210, 330)[:, ::-1], 590, 12)
    for at, w, h, turn, seed, y in ((130, 270, 175, 20, 3, 8), (300, 300, 262, 3, 5, 4), (455, 250, 170, 41, 7, 10), (585, 300, 232, 29, 9, 2), (705, 230, 140, 12, 15, 9)):
        p = small(paint(frame(WALL, f + turn), .10, seed), w, h); lay(to, p[:, ::-1] if seed % 4 == 1 else p, at, y)
    return to
sheet('field', 5, 10, 204, 102, field)
sheet('wall', 6, 8, 170, 128, lambda f: paint(frame(WALL, f), .10, 3))
n = 256; g = np.linspace(-1, 1, n); r = np.hypot(*np.meshgrid(g, g)); a = np.clip(1 - r, 0, 1); al = .75 * a ** 2.6 + .25 * np.exp(-(r / .10) ** 2) * (r < 1)
c = np.array([1, .13, .035]) + (np.array([1, .45, .12]) - np.array([1, .13, .035])) * (np.exp(-(r / .10) ** 2))[..., None]
Image.fromarray((np.concatenate([c, al[..., None]], -1).clip(0, 1) * 255 + .5).astype(np.uint8)).save(f'{OUT}/oil_glow.png', optimize=True)
