"""Purpose: ships as they are read on the horizon: side views in one colour at one scale. Dependencies: fleet.py, Pillow. Public: outline(ship, scale) -> (mask image, x0, y0)."""
import sys
import numpy as np
from PIL import Image, ImageDraw

def outline(ship, k, ss=3, skip=()):
    """Side view, bow to the left, k pixels per stud. Returns the mask, the z of its left edge and the y of its top."""
    P = np.array([p for n, m in ship.meshes.items() if n not in skip for p in m.v]); z0, z1, y0, y1 = P[:, 2].min() - 1, P[:, 2].max() + 1, P[:, 1].min() - 1, P[:, 1].max() + 1
    im = Image.new("L", (int((z1 - z0) * k * ss) + 1, int((y1 - y0) * k * ss) + 1)); d = ImageDraw.Draw(im)
    for n, m in ship.meshes.items():
        if n in skip: continue
        v = np.array(m.v)
        if not len(v): continue
        q = np.stack([(v[:, 2] - z0) * k * ss, (y1 - v[:, 1]) * k * ss], 1)
        for f in m.f: d.polygon([tuple(q[i]) for i in f], fill=255, outline=255 if n not in ("Rope",) else None)
        if n == "Rope":
            for f in m.f: d.line([tuple(q[i]) for i in f], fill=170)
    return im.resize((max(1, im.width // ss), max(1, im.height // ss)), Image.LANCZOS), z0, y1

if __name__ == "__main__":
    import fleet
    H = float(sys.argv[2]) if len(sys.argv) > 2 else 420
    for n in sys.argv[1].split(","):
        s = fleet.build(n); P = np.array([p for m in s.meshes.values() for p in m.v]); im, z0, y1 = outline(s, H / (P[:, 1].max() - P[:, 1].min()))
        out = Image.new("L", im.size, 235); out.paste(20, mask=im); k = H / (P[:, 1].max() - P[:, 1].min()); ImageDraw.Draw(out).line((0, y1 * k, im.width, y1 * k), fill=130); out.save(f"/tmp/l_{n}.png"); print(n, s.total(), P.min(0).round(), P.max(0).round())
