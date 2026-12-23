"""Shows the painted far land and sky bodies the way a player sees them: one perspective view."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from paint_skies import SKIES, paint  # noqa: E402

PANELS, STACKS, GAP = 16, 2, 2
HIGH, SPLIT, LOW = (np.tan(np.radians(a)) for a in (20, -4, -35))


def camera(w, h, fov, yaw, pitch):
    f = 1 / np.tan(np.radians(fov) / 2)
    u, v = np.meshgrid(((np.arange(w) + 0.5) / w * 2 - 1) * w / h, 1 - (np.arange(h) + 0.5) / h * 2)
    a, p = np.radians(yaw), np.radians(pitch)
    fwd = np.array([np.sin(a) * np.cos(p), np.sin(p), -np.cos(a) * np.cos(p)])
    right = np.array([np.cos(a), 0, np.sin(a)])
    up = np.cross(right, fwd)
    d = fwd * f + u[..., None] * right + v[..., None] * up
    return d / np.linalg.norm(d, axis=-1, keepdims=True), (fwd, right, up, f)


def sky(dirs, name):
    return np.clip(paint(dirs, SKIES[name]).astype(np.float32) / 255, 0, 1), np.array(
        [int(SKIES[name]["Haze"].lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def bilinear(img, x, y):
    h, w = img.shape[:2]
    x, y = np.clip(x - 0.5, 0, w - 1.001), np.clip(y - 0.5, 0, h - 1.001)
    ix, iy = x.astype(int), y.astype(int)
    fx, fy = (x - ix)[..., None], (y - iy)[..., None]
    return (img[iy, ix] * (1 - fx) + img[iy, ix + 1] * fx) * (1 - fy) + (img[iy + 1, ix] * (1 - fx) + img[iy + 1, ix + 1] * fx) * fy


def add_ring(img, dirs, ring, tint, haze, opacity):
    flat = np.hypot(dirs[..., 0], dirs[..., 2])
    az = (np.arctan2(dirs[..., 0], -dirs[..., 2]) + np.pi) % (2 * np.pi)
    per = 2 * np.pi / PANELS
    panel = np.floor(az / per).astype(int) % PANELS
    within = az - panel * per - per / 2
    across = (np.tan(within) / np.tan(per / 2) + 1) / 2
    u = dirs[..., 1] / flat / np.cos(within)
    col, rows, low = ring["col"], ring["rows"], ring["low"]
    row = np.where(u >= SPLIT, (HIGH - u) / (HIGH - SPLIT) * rows, rows + (SPLIT - u) / (SPLIT - LOW) * low)
    ok = (row > 0) & (row < rows + low)
    width = ring["land"].shape[1]
    stacks = PANELS * col // width
    x = (panel * col) % width + across * col
    y = (panel * col) // width * (rows + low + (GAP if stacks > 1 else 0)) + np.clip(row, 0.5, rows + low - 0.5)
    for layer, colour, k in ((ring["land"], tint, 1.0), (ring["haze"], haze, opacity)):
        s = bilinear(layer, x, y)
        a = (s[..., 3] * ok * k)[..., None]
        img = img * (1 - a) + s[..., :3] * np.asarray(colour) * a
    return img
