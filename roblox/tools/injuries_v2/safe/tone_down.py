"""Policy-safe version of the wound drawings (Dec 17: Roblox moderation flagged the realistic sheets as gore).
Reds become dark house ink: saturation is cut hard and the wine hue is pulled toward a cold sepia, so cuts read as
ink strokes, not open flesh. Usage: python3 tone_down.py <in folder> <out folder> [saturation share, default 0.18]"""
import os, sys
import numpy as np
from PIL import Image

INK = np.array([0x14, 0x11, 0x0F], np.float32) / 255.0

def tone(img, keep):
    a = np.asarray(img.convert("RGBA"), np.float32) / 255.0
    rgb, alpha = a[..., :3], a[..., 3:]
    grey = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    grey = grey[..., None]
    sat = rgb - grey
    redness = np.clip((rgb[..., 0] - np.maximum(rgb[..., 1], rgb[..., 2])) * 3.0, 0, 1)[..., None]
    out = grey + sat * (keep + (1 - redness) * (1 - keep) * 0.6)  # reds lose the most colour
    out = out * (1 - 0.35 * redness) + INK * 0.35 * redness       # and sink toward ink
    return Image.fromarray((np.concatenate([np.clip(out, 0, 1), alpha], -1) * 255).astype(np.uint8), "RGBA")

def main():
    src, dst = sys.argv[1], sys.argv[2]
    keep = float(sys.argv[3]) if len(sys.argv) > 3 else 0.18
    os.makedirs(dst, exist_ok=True)
    for name in sorted(os.listdir(src)):
        if name.endswith(".png") and not name.endswith(("_n.png", "_r.png")):
            tone(Image.open(os.path.join(src, name)), keep).save(os.path.join(dst, name))

if __name__ == "__main__":
    main()
