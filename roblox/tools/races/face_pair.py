"""Does a face painted into one picture (FaceBake) look the same as its layers? Both are composited from the real pictures at the size a head has on screen
and measured against each other. LAYERS as the game draws them: every picture minified on its own, mixed in linear light over the skin. ONE as FaceBake paints it:
512 pixels, dyed and mixed in the pictures' own values, 8 bits, then drawn once. Run: python3 tools/races/face_pair.py OUT.jpg [size in pixels, 512]"""
import math, pathlib, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
ROOT = pathlib.Path(__file__).resolve().parents[2]; PICS = ROOT / "assets/races/faces"; LOOK = (ROOT / "src/shared/RaceLookData.lua").read_text()
SIZE = int(sys.argv[2]) if len(sys.argv) > 2 else 512
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255
lin = lambda c: np.where(c <= .04045, c / 12.92, ((np.maximum(c, 0) + .055) / 1.055) ** 2.4)
enc = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - .055)
def lab(c):
    xyz = c @ np.array([[.4124, .2126, .0193], [.3576, .7152, .1192], [.1805, .0722, .9505]]) / np.array([.9505, 1, 1.089]); f = np.where(xyz > .008856, np.cbrt(np.maximum(xyz, 1e-9)), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)
def fit(a, n):                                                             # premultiplied, so see-through pixels do not bleed
    p = np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1); m = lambda c: np.asarray(Image.fromarray(c.astype("f4")).resize((n, n), Image.BOX if n < len(a) else Image.BILINEAR))
    p = np.stack([m(p[..., i]) for i in range(4)], -1); return np.concatenate([p[..., :3] / np.maximum(p[..., 3:], 1e-6), p[..., 3:]], -1)
pic = lambda n: np.asarray(Image.open(PICS / f"{n}.png").convert("RGBA")) / 255.
def linear(a): return np.concatenate([lin(a[..., :3]), a[..., 3:]], -1)
def layers(skin, stack, n):
    img = np.broadcast_to(lin(skin), (n, n, 3)).copy()
    for p, dye in stack: q = fit(linear(p), n); img = img * (1 - q[..., 3:]) + q[..., :3] * lin(dye) * q[..., 3:]
    return img
def one(skin, stack, n):
    C = np.zeros((SIZE, SIZE, 4))
    for p, dye in stack:
        q = fit(p, SIZE); q = np.round(np.concatenate([q[..., :3] * dye, q[..., 3:]], -1) * 255) / 255; a = q[..., 3:] + C[..., 3:] * (1 - q[..., 3:])
        C = np.round(np.concatenate([(q[..., :3] * q[..., 3:] + C[..., :3] * C[..., 3:] * (1 - q[..., 3:])) / np.maximum(a, 1e-6), a], -1) * 255) / 255
    q = fit(linear(C), n); return lin(skin) * (1 - q[..., 3:]) + q[..., :3] * q[..., 3:]
def people(name):
    i = LOOK.index(f"\t\t{name} = {{\n\t\t\tbuild"); b = LOOK[i:LOOK.index("\n\t\t},", i)]; col = lambda k: [rgb(h) for h in re.findall(r'fromHex\("(#\w+)"\)', (re.search(r"\n\t\t\t%s = \{(.*?)\n\t\t\t\}" % k, b, re.S) or [0, ""])[1])]
    return {k: col(k) for k in ("skins", "eyes", "brows", "marks")}, re.findall(r'\{ layer = "(\w+)", name = "(\w+)"(.*?) \}', b), re.search(r'face = "(\w+)"', b)[1]
STYLES = {m[1]: m[0] for m in re.findall(r'(\{ id = "(\w+)", name = "[^"]*", grade[^\n]*)', LOOK)}
def stack(name, sid, skin, eye, brow, mark):
    c, faces, _ = people(name); o = []; dye = dict(eye=c["eyes"][eye % len(c["eyes"])], brow=c["brows"][brow % len(c["brows"])], mark=(c["marks"] or [np.ones(3)])[mark % max(1, len(c["marks"]))])
    for layer, n, rest in faces:
        own = re.search(r'own = "(\w+)"', rest); f = f"Face2_{sid}_{own[1] if own and 'ownEyes' in STYLES[sid] else n}" if "style = true" in rest else n; t = re.search(r'tint = "(\w+)"', rest)
        if (PICS / f"{f}.png").exists() and not (layer == "Iris" and "noIris" in STYLES[sid]): o.append((pic(f), dye[t[1]] if t else np.ones(3)))
    return c["skins"][skin % len(c["skins"])], o
at = lambda studs: max(1, round(1.2 * 1440 / 2 / math.tan(math.radians(35)) / studs))
worst = {}
for who in ("Aesir", "WoodElf"):
    for k, sid in enumerate(list(STYLES)[:: max(1, len(STYLES) // 8)][:8]):
        skin, st = stack(who, sid, k, k, k, k)
        for d in (3, 6, 12, 25): worst.setdefault((who, d), []).append(np.linalg.norm(lab(layers(skin, st, at(d))) - lab(one(skin, st, at(d))), axis=-1))
for (who, d), v in worst.items(): print(f"{who:8} {d:3} studs, head {at(d):4} px: colour steps, mean {np.mean([x.mean() for x in v]):.2f}, 99.9% {np.mean([np.percentile(x, 99.9) for x in v]):.1f}, pixels over 6: {np.mean([(x > 6).mean() for x in v]):.2%}")
g = 560; font = lambda s: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf", s); O = Image.new("RGB", (4 * g + 100, 2 * (g + 60) + 150), "#1b2530"); d = ImageDraw.Draw(O); d.text((20, 16), "Faces in layers and as one picture, very close (head as large as at three studs)", font=font(36), fill="#f3e9d2")
for row, (who, title) in enumerate((("Aesir", "Aesir"), ("WoodElf", "Swampborn"))):
    for c, (skin, mark) in enumerate(((0, 0), (6, 1))):
        s, st = stack(who, people(who)[2], skin, c, c, mark)
        for k, (f, t) in enumerate(((layers, "layers, as now"), (one, "one picture"))):
            n = at(3); im = Image.fromarray((np.clip(enc(f(s, st, n)), 0, 1) * 255).round().astype("u1")).resize((g, g), Image.LANCZOS); x, y = 20 + (2 * c + k) * (g + 20), 80 + row * (g + 60); O.paste(im, (x, y)); d.text((x + 4, y + g + 8), f"{title}, {t}", font=font(26), fill="#f3e9d2")
O.crop((0, 0, O.width, 80 + 2 * (g + 60))).save(sys.argv[1], quality=92)
