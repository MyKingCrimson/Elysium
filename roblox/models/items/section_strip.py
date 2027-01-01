"""Draws what a weapon is like inside: cuts through its solid at a few heights, seen from the point. Shows thickness and bevels.

Dependencies: carve.py, the weapon modules. Public API: cuts(parts, heights, scale) -> PIL image (transparent).
"""
from __future__ import annotations

import numpy as np
from PIL import Image


def cuts(parts, heights, scale: float = 170, pad: int = 16, colour=(196, 186, 168)):
    rows = []
    for z in heights:
        xs, ys = np.arange(-1.15, 1.3, 1 / scale / 2), np.arange(-0.35, 1.0, 1 / scale / 2)
        x, y = np.meshgrid(xs, ys)
        p = np.stack([x.ravel(), y.ravel(), np.full(x.size, z)], -1).astype(np.float32)
        d = np.min([q.base(p) for q in parts if q.lo[2] <= z <= q.hi[2]], axis=0).reshape(x.shape)
        inside = np.clip(0.5 - d * scale * 2, 0, 1)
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
