"""Purpose: the sheet of the fleet: every ship from the side as a black shape, first all at one scale over a leviathan, then class by class with name, trade, crew and cost.
Dependencies: fleet.py, lineup.py, Pillow, fonttools, brotli, bpy (reads the leviathan's model). Public: python3 sheet.py <out.png> <leviathan.glb> [leviathan's length in studs]"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import fleet
from lineup import outline

F = "/mnt/project-files/design-system/Elysium Game/fonts/"
BG, INK, SOFT, RULE, SEA, DEEP = (27, 25, 27), (233, 227, 217), (168, 160, 150), (74, 66, 64), (52, 74, 82), (38, 54, 62)
W, PAD = 3600, 90
CLASS = {1: ("I", "Boats", "one or two pairs of hands, run up any beach"), 2: ("II", "Small ships", "one visible job each"), 3: ("III", "Ships", "a harbour, a crew, a name"),
         4: ("IV", "Great ships", "deep channels only"), 5: ("V", "Leviathan class", "a deck you can live on")}

def font(name, size):
    import io
    from fontTools.ttLib import TTFont
    f = TTFont(F + name); f.flavor = None; b = io.BytesIO(); f.save(b); b.seek(0); return ImageFont.truetype(b, size)

def person(k):
    """five and a half studs, as players are"""
    im = Image.new("L", (max(3, int(4 * k * 4)), max(6, int(5.5 * k * 4)))); d = ImageDraw.Draw(im); w, h = im.size; q = lambda x0, y0, x1, y1: d.rectangle((x0 * w, y0 * h, x1 * w, y1 * h), fill=255)
    q(.36, 0, .64, .2); q(.25, .2, .75, .6); q(0, .2, .22, .6); q(.78, .2, 1, .6); q(.25, .6, .48, 1); q(.52, .6, .75, 1)
    return im.resize((max(1, w // 4), max(1, h // 4)), Image.LANCZOS)

def beast(path, length, k):
    """the leviathan from the side"""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path); tri = []
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.data.calc_loop_triangles(); v = np.array([o.matrix_world @ p.co for p in o.data.vertices]); tri += [v[list(t.vertices)] for t in o.data.loop_triangles]
    T = np.array(tri); lo, hi = T.reshape(-1, 3).min(0), T.reshape(-1, 3).max(0); ax = int(np.argmax(hi - lo)); up = 2 if ax != 2 else 1; s = length * k * 2 / (hi - lo)[ax]
    print("leviathan", (hi - lo).round(1), "long axis", ax)
    im = Image.new("L", (int((hi - lo)[ax] * s) + 2, int((hi - lo)[up] * s) + 2)); d = ImageDraw.Draw(im)
    for t in T: d.polygon([((p[ax] - lo[ax]) * s, (hi[up] - p[up]) * s) for p in t], fill=255)
    return im.resize((im.width // 2, im.height // 2), Image.LANCZOS)

def main(out, glb, length=1200.0):
    ships = {n: fleet.build(n) for n in fleet.FLEET}; size = {}
    for n, s in ships.items():
        P = np.array([p for m in s.meshes.values() for p in m.v]); size[n] = P.max(0) - P.min(0)
    head, name, body, small = font("Cinzel-Variable.woff2", 92), font("Cinzel-Variable.woff2", 40), font("Gelasio-Regular.woff2", 32), font("Gelasio-Italic.woff2", 32)
    gap = 26; k = (W - 2 * PAD) / (sum(size[n][2] + 2 for n in ships) + gap * len(ships)); high = int(max(s[1] for s in size.values()) * k) + 40
    lev = beast(glb, length, k); sea0 = 260 + high; y = sea0 + 60 + lev.height + 150; rows = []
    for c in CLASS:
        L = [n for n in ships if fleet.FLEET[n][0] == c]; kk = min((W - 2 * PAD - 140 * (len(L) - 1)) / sum(max(size[n][2], 0) for n in L), 620 / max(size[n][1] for n in L)); h = int(max(size[n][1] for n in L) * kk); rows.append((c, L, kk, y, h)); y += h + 420
    im = Image.new("RGB", (W, y), BG); d = ImageDraw.Draw(im)
    def stamp(mask, x, yy, col): im.paste(col, (int(x), int(yy)), mask)
    d.text((PAD, 60), "The fleet, from a skiff to a Titan", font=head, fill=INK); d.text((PAD, 178), "First all at one scale, with a person at the far left and Lotan (%d studs) below. Then class by class, each class at its own scale." % length, font=body, fill=SOFT)
    d.rectangle((0, sea0, W, sea0 + 60 + lev.height + 60), fill=DEEP)
    x = PAD; p = person(k); stamp(p, x - 34, sea0 - p.height, INK)
    for n, s in ships.items():
        m, z0, y1 = outline(s, k); stamp(m, x, sea0 - y1 * k, INK); x += m.width + gap * k
    stamp(lev, W - PAD - lev.width, sea0 + 60, (14, 20, 24)); d.line((0, sea0, W, sea0), fill=SEA, width=3)
    for c, L, kk, y0, h in rows:
        num, title, line = CLASS[c]; d.line((PAD, y0 - 40, W - PAD, y0 - 40), fill=RULE, width=2); d.text((PAD, y0 - 26), f"{num}  {title}", font=name, fill=INK); d.text((PAD + d.textlength(f"{num}  {title}", font=name) + 30, y0 - 18), line, font=small, fill=SOFT)
        tot = sum(size[n][2] for n in L) * kk; g = (W - 2 * PAD - tot) / max(1, len(L)); x = PAD + g / 2; base = y0 + 60 + h
        for n in L:
            m, z0, y1 = outline(ships[n], kk); wl = base - 40; stamp(m, x, wl - y1 * kk, INK); d.line((x - 30, wl, x + m.width + 30, wl), fill=SEA, width=3)
            q = person(kk); stamp(q, x - q.width - 12, wl - q.height, SOFT); t = fleet.FLEET[n]; ty = base + max(20, 8 - int((y1 - size[n][1]) * kk * 0))
            cx = x + m.width / 2; wide = min(tot / len(L) + g - 40, 1100)
            def mid(yy, text, f, col): d.text((cx - d.textlength(text, font=f) / 2, yy), text, font=f, fill=col)
            low = int(max(0, size[n][1] - y1) * kk); ty = base - 40 + low + 24
            mid(ty, t[1], name, INK); mid(ty + 56, "%d studs   %s   crew %d to %d" % (size[n][2], t[2], *t[5]), body, SOFT)
            def wrap(yy, text, f, col):
                out_, cur = [], ""
                for w in text.split():
                    if d.textlength(cur + " " + w, font=f) > wide: out_.append(cur); cur = w
                    else: cur = (cur + " " + w).strip()
                for l in out_ + [cur]: mid(yy, l, f, col); yy += 40
                return yy
            wrap(wrap(ty + 100, t[3], body, INK), t[4], small, SOFT); x += size[n][2] * kk + g
    im.save(out); print(out, im.size, {n: s.round().tolist() for n, s in size.items()})

if __name__ == "__main__": main(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 1200.0)
