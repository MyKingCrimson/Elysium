"""Draws what a weapon is like inside: cuts through its solid at a few heights, seen from the point. Shows thickness and bevels.

Dependencies: carve.py, the weapon modules. Public API: cuts(parts, heights, scale) -> PIL image (transparent).
"""
from __future__ import annotations

import numpy as np
from PIL import Image, ImageDraw


def _ring(part, z, x, scale):
    """A lofted blade has no inside to ask for, so its ring of points at that height is filled instead."""
    v = part.ring_source
    at = v[np.argmin(np.abs(v[:, 2] - z)), 2]
    ring = v[np.abs(v[:, 2] - at) < 1e-6]
    im = Image.new("L", x.shape[::-1], 0)
    ImageDraw.Draw(im).polygon([((a - x[0, 0]) * scale * 2, (b + 0.35) * scale * 2) for a, b, _ in ring], fill=255)
    return np.asarray(im) / 255.0


def cuts(parts, heights, scale: float = 170, pad: int = 16, colour=(196, 186, 168), lying: bool = False):
    rows = []
    lofts = [q for q in parts if q.mesh]
    for q in lofts:
        q.ring_source = q.mesh()[0]
    for z in heights:
        xs, ys = np.arange(-1.15, 1.3, 1 / scale / 2), np.arange(-0.35, 1.0, 1 / scale / 2)
        x, y = np.meshgrid(xs, ys)
        place = [np.full(x.size, z), y.ravel(), 4.2 - x.ravel()] if lying else [x.ravel(), y.ravel(), np.full(x.size, z)]  # lying: the blade runs along X, as a scythe's
        p = np.stack(place, -1).astype(np.float32)
        solids = [q.base(p) for q in parts if not q.mesh and q.lo[0 if lying else 2] <= z <= q.hi[0 if lying else 2]]
        inside = np.clip(0.5 - np.min(solids, axis=0).reshape(x.shape) * scale * 2, 0, 1) if solids else 0 * x
        for q in lofts:
            inside = np.maximum(inside, _ring(q, z, x, scale))
        r, c = np.where(inside > 0.5)
        crop = inside[max(r.min() - 2, 0):r.max() + 3, max(c.min() - 2, 0):c.max() + 3]
        rows.append(Image.fromarray((crop * 255).astype(np.uint8)))
    w, h = max(i.width for i in rows), sum(i.height for i in rows) + pad * (len(rows) - 1)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    y = 0
    for i in rows:
        out.paste(Image.new("RGBA", i.size, (*colour, 255)), ((w - i.width) // 2, y), i)
        y += i.height + pad
    return out.resize((w // 2, h // 2), Image.LANCZOS)
