"""Skirts of separate petals: leaf-shaped cloths hung round the hips, each with its own point, sewn into one simulated cloth.

Purpose: the cloths of the second armour cuts that are no round gown. A petal is three bone columns (edge, middle, edge); neighbours start
at the same pinned point, which ClothSolver reads as a split, so each petal swings on its own but the whole is one mesh and one simulation.
Dependencies: numpy, Pillow, cloth_meshes.py (adds its kinds to KINDS and wraps sheet() and paint_map()).
Public API: PETALS, register().
In the game: LeafPetals hangs from LowerTorso, Outward "Ring", with the legs as Blocks. With PR 53's BlockMargin of 0.15 a raised knee stays
behind the front petals; with the older 0.07 its plates cut through them.
"""
from __future__ import annotations

import math
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import cloth_meshes as cm

ACROSS, DOWN = 6, 10  # quads of one petal
MAP = (1024, 512)
HIPS = (1.00, 0.56, 5.0)  # half width, half depth and squareness of the ring the petals hang from


@dataclass(frozen=True)
class Petal:
    centre: float  # degrees round the hips, 0 = front, 90 = the wearer's left
    width: float  # studs at its widest
    length: float
    flare: float  # studs it stands off the body at its point
    out: float  # studs it lies above the ones below it
    dye: str
    thread: str


@dataclass(frozen=True)
class Skirt:
    rows: int
    petals: tuple[Petal, ...]


MOSS, SAGE = "#5C7359", "#A9BC9C"
PETALS = {
    # a glade-warden's skirt: the two front petals frame the legs, the points fall lower toward the back and lowest on the left
    "LeafPetals": Skirt(5, (
        Petal(56, 1.14, 1.66, 0.46, 0.00, MOSS, "#C9DBBE"),
        Petal(118, 1.30, 2.24, 0.54, 0.06, SAGE, "#F1F6E8"),
        Petal(180, 1.30, 2.30, 0.42, 0.00, MOSS, "#C9DBBE"),
        Petal(-118, 1.30, 2.02, 0.54, 0.06, SAGE, "#F1F6E8"),
        Petal(-56, 1.14, 1.40, 0.46, 0.00, MOSS, "#C9DBBE"),
    )),
}


def share(t):
    """A leaf's width at share t of its length: full at the hips, a long point below."""
    return np.interp(t, [0, 0.20, 0.45, 0.70, 0.88, 1], [0.86, 1.0, 0.96, 0.66, 0.30, 0.05])


class Ring:
    """The outline of the hips by length, so a petal is as wide at a corner as on a flat side."""

    def __init__(self):
        a, b, n = HIPS
        th = np.radians(np.linspace(-360, 360, 2881))
        r = (np.abs(np.sin(th) / a) ** n + np.abs(np.cos(th) / b) ** n) ** (-1 / n)
        self.th, self.xy = np.degrees(th), np.stack([r * np.sin(th), -r * np.cos(th)], -1)
        self.s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(self.xy, axis=0), axis=1))])
        way = np.gradient(self.xy, self.s, axis=0)
        k = 130  # the outward direction turns slowly past a corner, or a petal would crease there
        out = np.stack([way[:, 1], -way[:, 0]], -1)
        out = np.stack([np.convolve(np.pad(out[:, j], k, "edge"), np.ones(2 * k + 1) / (2 * k + 1), "valid") for j in (0, 1)], -1)
        self.out = out / np.linalg.norm(out, axis=1, keepdims=True)

    def at(self, s, off):
        p = np.array([np.interp(s, self.s, self.xy[:, j]) for j in (0, 1)])
        o = np.array([np.interp(s, self.s, self.out[:, j]) for j in (0, 1)])
        return p + o * off

    def length_at(self, degrees):
        return float(np.interp(degrees, self.th, self.s))


def point(ring: Ring, petal: Petal, a: float, t: float, seams: tuple[float, float]) -> tuple[float, float, float]:
    """a = -1..1 across the petal, t = 0..1 down it. The top edge runs from seam to seam; below it the petal takes its own shape."""
    c = ring.length_at(petal.centre)
    lo, hi = seams
    top = (lo + hi) / 2 + a * (hi - lo) / 2
    own = c + a * petal.width / 2 * float(share(t))
    blend = min(1.0, t / 0.16)
    s = top + (own - top) * blend
    fold = 0.075 * (1 - abs(a) ** 1.5) * math.sin(math.pi * min(t * 1.05, 1)) ** 0.7  # each leaf is cupped along its middle rib
    x, y = ring.at(s, petal.out * blend + petal.flare * t ** 1.15 + fold)
    return float(x), float(y), 0.06 - petal.length * t


def sheet(kind: str) -> dict:
    skirt = PETALS[kind]
    ring = Ring()
    mids = [ring.length_at(p.centre) for p in skirt.petals]
    order = sorted(range(len(mids)), key=lambda k: skirt.petals[k].centre % 360)
    petals = [skirt.petals[k] if skirt.petals[k].centre >= 0 else Petal(skirt.petals[k].centre + 360, *list(skirt.petals[k].__dict__.values())[1:]) for k in order]
    mids = [ring.length_at(p.centre) for p in petals]
    seams = [mids[0] - petals[0].width / 2] + [(a + b) / 2 for a, b in zip(mids, mids[1:])] + [mids[-1] + petals[-1].width / 2]
    rows = skirt.rows
    grid = [[point(ring, p, a, r / (rows - 1), (seams[k], seams[k + 1])) for k, p in enumerate(petals) for a in (-1, 0, 1)] for r in range(rows)]
    verts, uvs, weights, faces = [], [], [], []
    for k, p in enumerate(petals):
        first = len(verts)
        for i in range(DOWN + 1):
            t = i / DOWN
            r = min(int(t * (rows - 1)), rows - 2)
            tr = t * (rows - 1) - r
            for j in range(ACROSS + 1):
                a = 2 * j / ACROSS - 1
                c = 0 if a < 0 else 1
                tc = a + 1 if a < 0 else a
                verts.append(point(ring, p, a, t, (seams[k], seams[k + 1])))
                uvs.append(((k + 0.5 + 0.48 * a) / len(petals), 1 - t))
                weights.append({(3 * k + c, r): (1 - tc) * (1 - tr), (3 * k + c + 1, r): tc * (1 - tr), (3 * k + c, r + 1): (1 - tc) * tr, (3 * k + c + 1, r + 1): tc * tr})
        w = ACROSS + 1
        faces += [(first + i * w + j, first + i * w + j + 1, first + (i + 1) * w + j + 1, first + (i + 1) * w + j) for i in range(DOWN) for j in range(ACROSS)]
    return {"grid": grid, "verts": verts, "uvs": uvs, "faces": faces, "weights": weights}


def rgb(text: str) -> np.ndarray:
    return np.array([int(text[k:k + 2], 16) for k in (1, 3, 5)], float)


def paint(path: Path, kind: str) -> None:
    """Each petal in its own dye: an embroidered rib with side veins, a double line of thread along the edge, darker toward the hips."""
    petals = sorted(PETALS[kind].petals, key=lambda p: p.centre % 360)
    w, h = MAP
    out = np.zeros((h, w, 3))
    rng = np.random.default_rng(7)
    for k, p in enumerate(petals):
        x0, x1 = k * w // len(petals), (k + 1) * w // len(petals)
        wide = x1 - x0
        im = Image.new("L", (wide * 2, h * 2), 0)
        d = ImageDraw.Draw(im)
        # studs per pixel differ by height (the map is a rectangle, the leaf is not), so lines keep their width in studs
        mid = wide
        for y in range(0, h * 2, 2):
            t = y / (h * 2)
            half = max(float(share(t)) * p.width / 2, 0.02)
            px = wide * 0.96 / half  # pixels per stud here
            for at, line, tone in ((0.030, 0.026, 255), (0.088, 0.010, 200)):  # the edge, and a fine line inside it
                for s in (-1, 1):
                    c = mid + s * max(half - at, 0) * px
                    d.line([c - line * px / 2, y, c + line * px / 2, y], fill=tone, width=2)
            rib = 0.012 + 0.012 * (1 - t)
            d.line([mid - rib * px, y, mid + rib * px, y], fill=235, width=2)
        for i in range(1, 11):  # side veins rise from the rib and stop short of the edge
            y0 = i / 11
            for s in (-1, 1):
                pts = []
                for q in np.linspace(0, 1, 14):
                    t = y0 + 0.10 * q - 0.05 * q * q
                    if t > 0.97:
                        break
                    half = float(share(t)) * p.width / 2
                    x = min(q * p.width * 0.44, half - 0.12)
                    if x < 0 or (pts and x <= pts[-1][2]):
                        break
                    pts.append((mid + s * x * wide * 0.96 / half, t * h * 2, x))
                if len(pts) > 1:
                    d.line([(a, b) for a, b, _ in pts], fill=165, width=5)
        thread = np.asarray(im.resize((wide, h), Image.LANCZOS)).astype(float)[..., None] / 255
        t = np.linspace(0, 1, h)[:, None, None]
        a = np.linspace(-1, 1, wide)[None, :, None]
        field = rgb(p.dye) * (0.80 + 0.26 * t) * (1.05 - 0.16 * a ** 2)  # deep at the hips, cupped
        cell = out[:, x0:x1]
        cell[:] = field + (rgb(p.thread) - field) * thread * 0.92
    weave = 1 + 0.03 * rng.standard_normal((h, w, 1)) + 0.03 * (np.asarray(Image.fromarray((rng.random((9, 40)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(float)[..., None] / 127.5 - 1)
    Image.fromarray(np.clip(out * weave, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.5)).save(path)


def register() -> None:
    """Lets cloth_meshes build, show and export these kinds like its own."""
    if getattr(cm, "_petals", False):
        return
    cm._petals = True
    own_sheet, own_paint = cm.sheet, cm.paint_map
    for kind in PETALS:
        cm.KINDS[kind] = lambda kind=kind: sheet(kind)["grid"]
    cm.sheet = lambda kind: sheet(kind) if kind in PETALS else own_sheet(kind)
    cm.paint_map = lambda path, hem=True, coat=False, kind="": paint(path, kind) if kind in PETALS else own_paint(path, hem, coat, kind)


register()
