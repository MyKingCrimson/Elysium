"""Policy-safe version of the wound drawings (Dec 17: Roblox moderation flagged the realistic sheets as gore).
Reds become dark house ink: saturation is cut hard and the wine hue is pulled toward a cold sepia, so cuts read as
ink strokes, not open flesh. Usage: python3 tone_down.py <in folder> <out folder> [saturation share, default 0.18]"""
import os, sys
import numpy as np
from PIL import Image

INK = np.array([0x14, 0x11, 0x0F], np.float32) / 255.0

BLOOD_KINDS = ("Drip", "Seep", "Soak")  # running blood: all ink, and the lower half fades out (critic note 1)

def tone(img, keep, name=""):
    a = np.asarray(img.convert("RGBA"), np.float32) / 255.0
    rgb, alpha = a[..., :3], a[..., 3:]
    grey = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    grey = grey[..., None]
    sat = rgb - grey
    # any warm-red pixel counts (inflamed rims and flecks too: critic note 2), not only strong reds
    redness = np.clip((rgb[..., 0] - np.maximum(rgb[..., 1], rgb[..., 2])) * 6.0, 0, 1)[..., None]
    if name.startswith(BLOOD_KINDS):
        keep, redness = 0.0, np.ones_like(redness)
        h = alpha.shape[0]
        fade = np.clip(1.6 - np.arange(h, dtype=np.float32) / (h * 0.5), 0, 1)
        alpha = alpha * fade[:, None, None]
    out = grey + sat * (keep * (1 - redness) + (1 - redness) * (1 - keep) * 0.6)  # reds lose all their colour
    out = out * (1 - 0.35 * redness) + INK * 0.35 * redness       # and sink toward ink
    return Image.fromarray((np.concatenate([np.clip(out, 0, 1), alpha], -1) * 255).astype(np.uint8), "RGBA")

def main():
    src, dst = sys.argv[1], sys.argv[2]
    keep = float(sys.argv[3]) if len(sys.argv) > 3 else 0.18
    os.makedirs(dst, exist_ok=True)
    for name in sorted(os.listdir(src)):
        if name.endswith(".png") and not name.startswith("InjurySheet") and not name.endswith(("_n.png", "_r.png")):
            tone(Image.open(os.path.join(src, name)), keep, name).save(os.path.join(dst, name))

if __name__ == "__main__":
    main()
