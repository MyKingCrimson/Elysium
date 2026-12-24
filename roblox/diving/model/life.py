"""What lives in the water: a piece of a school (eight slim fish in one mesh) and a jellyfish in four pieces that move by themselves.
DiveLife gives every piece its size, so the shapes only have to be right among themselves. Snout and fore side look to -Z; the bell's top to +Y."""
import math
import numpy as np
from kit import Mesh, join, quads, ribbon


def one_fish(size, at, seed):
    """Slim, with a forked tail and a fin on its back; 28 triangles."""
    z = np.array([-1.0, -.72, -.2, .45, .78]); h = np.array([.02, .15, .21, .11, .045]); w = np.array([.01, .07, .095, .05, .015]); a = np.arange(5) / 4 * 2 * math.pi
    P = np.stack([np.cos(a)[None] * w[:, None], np.sin(a)[None] * h[:, None], np.repeat(z[:, None], 5, 1)], 2); c = np.where(P[..., 1:2] < -.02, 1.25, .8) * np.ones(3)
    out = [quads(P, 4, 4, None, "fish", True, c)]
    for t in ([(0, 0, .72), (0, .30, 1.12), (0, .03, .95)], [(0, 0, .72), (0, -.03, .95), (0, -.28, 1.10)], [(0, .19, -.25), (0, .36, .12), (0, .12, .36)]): out.append(Mesh(np.array(t, float), None, None, np.full((3, 3), .85), "fish", False))
    return [m.move(at, None, size) for m in out]


def fish():
    return join([m for i, (x, y, z, s) in enumerate([(0, .05, -1.3, 1.0), (.62, -.32, -.2, .86), (-.58, .34, .35, .92), (.12, -.05, 1.45, .8), (1.15, .42, -1.0, .84), (-1.2, -.38, -.75, .88), (1.05, .1, 1.0, .9), (-.95, .62, 1.7, .78)]) for m in one_fish(s, (x, y, z), i)])


def bell():
    """A ribbed bowl that glows from inside: brightest in the middle, a faint scalloped rim."""
    n, k = 16, 6; u, a = np.meshgrid(np.linspace(0, 1, k + 1), np.arange(n + 1) / n * 2 * math.pi, indexing="ij"); rib = (np.arange(n + 1) % 2)[None]
    th = u * (1.66 + .10 * rib * u ** 3); r = np.sin(th) * (1 + .05 * rib * u); P = np.stack([np.cos(a) * r, np.cos(th), np.sin(a) * r], 2)
    l = .30 + .95 * np.exp(-(u / .42) ** 2) + .10 * rib * u + .20 * np.clip((u - .82) / .18, 0, 1); return [quads(P, k, n, None, "glow", True, l[..., None] * np.ones(3))]


def arms(k):
    """One of three pieces: four broad frilled arms in the middle, eight threads at the rim; each piece paler and thinner than the one above."""
    out = []; y = np.linspace(.5, -.5, 5); fall = 1 - .26 * k
    for i in range(4): b = i * 1.571 + k * .3; out.append(ribbon(np.c_[np.cos(b) * .2 + .05 * np.sin(y * 9 + i), y, np.sin(b) * .2 + .05 * np.cos(y * 8 + i)], .26 * fall, "glow", np.full(3, (1.1, .75, .5)[k]), .8))
    for i in range(8): b = i * .785 + .2; q = .5 - .05 * k; out.append(ribbon(np.c_[np.cos(b) * q + .03 * np.sin(y * 7 + i * 2), y, np.sin(b) * q + .03 * np.cos(y * 6 + i)], .035, "glow", np.full(3, .6 * fall), 1.0))
    return join(out)


LIFE = {"Fish": fish, "JellyBell": bell, "JellyArms1": lambda: arms(0), "JellyArms2": lambda: arms(1), "JellyArms3": lambda: arms(2)}
