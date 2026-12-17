import sys; sys.path.insert(0, __import__('os').path.dirname(__file__))
from sky_bodies_preview import *
from PIL import Image, ImageDraw, ImageFont
import numpy as np

def hot_core(n, colour, alpha, power=1.5):
    # bright heart over the disc: the centre glows, so it reads as light, not paint
    return bloom(n, colour, power, alpha)

def prominences(n, colour, alpha, seed, count=7):
    # small arcs of light standing off the rim (the giant's flares)
    x, y, r = grid(n)
    ang = np.arctan2(y, x)
    rng = np.random.default_rng(seed)
    a = np.zeros((n, n), np.float32)
    for _ in range(count):
        t, span, h = rng.uniform(0, 2*np.pi), rng.uniform(0.12, 0.3), rng.uniform(0.04, 0.09)
        d = np.abs((ang - t + np.pi) % (2*np.pi) - np.pi)
        arch = 0.72 + h * np.sqrt(np.clip(1 - (d/span)**2, 0, 1))
        a = np.maximum(a, np.exp(-((r - arch)/0.022)**2) * (d < span) * smooth(0.68, 0.72, r))
    rgba = np.zeros((n, n, 4), np.float32); rgba[..., :3] = colour; rgba[..., 3] = a * alpha
    return rgba

def halos(n, colour, rings, alpha):
    # storybook rings of light round the sun, soft and widening
    x, y, r = grid(n)
    a = np.zeros((n, n), np.float32)
    for i, at in enumerate(rings):
        a = np.maximum(a, np.exp(-((r - at)/(0.03 + 0.02*i))**2) * (alpha / (1 + i*0.6)))
    rgba = np.zeros((n, n, 4), np.float32); rgba[..., :3] = colour; rgba[..., 3] = a
    return rgba

def godrays(n, colour, alpha, seed, count=14, wide=1.0):
    # few, broad, soft shafts (not lens spikes)
    x, y, r = grid(n)
    ang = np.arctan2(y, x)
    rng = np.random.default_rng(seed)
    a = np.zeros((n, n), np.float32)
    for i in range(count):
        t = i/count*2*np.pi + rng.uniform(-0.15, 0.15)
        w = rng.uniform(0.05, 0.11) * wide
        d = np.abs((ang - t + np.pi) % (2*np.pi) - np.pi)
        a = np.maximum(a, np.exp(-(d/w)**2) * rng.uniform(0.5, 1) * smooth(0.25, 0.35, r) * (1 - smooth(0.35, 1.0, r)))
    rgba = np.zeros((n, n, 4), np.float32); rgba[..., :3] = colour; rgba[..., 3] = a * alpha
    return rgba

def sun(sky, variant, cx, cy, size, dusk):
    sq = 0.86 if dusk else 1.0
    if dusk:
        centre, rim, glow, haze, hot = hexc("FFA884"), hexc("DC6450"), hexc("F88A68"), hexc("E8605A"), hexc("FFD2B4")
    else:
        centre, rim, glow, haze, hot = hexc("FAE2BC"), hexc("E6955C"), hexc("F6D2A8"), None, hexc("FFF4E2")
    if haze is not None:
        over(sky, bloom(256, haze, 1.3, 0.55), cx, cy, size * 8, squash=0.13)
    if variant == "A":   # luminous: a glowing heart and a broad soft bloom
        over(sky, bloom(256, glow, 1.6, 0.8), cx, cy, size * 5)
        over(sky, bloom(256, hot, 3.0, 0.55), cx, cy, size * 2.2)
        over(sky, corona(512, hot, 40, 0.2, 3, reach=(0.42, 0.62)), cx, cy, size * 3, angle=8)
        over(sky, giant_disc(256, centre, rim, 7), cx, cy, size, squash=sq)
        over(sky, hot_core(256, hot, 0.75, 1.3), cx, cy, size * 0.95, squash=sq)
        over(sky, ring(256, glow, 0.9, 0.09, 0.55), cx, cy, size * 1.1, squash=sq)
    elif variant == "B":  # living star: flares standing off the rim, broad soft shafts
        over(sky, bloom(256, glow, 1.8, 0.7), cx, cy, size * 4.6)
        over(sky, godrays(512, hot, 0.35, 5), cx, cy, size * 4.2, angle=10)
        over(sky, prominences(512, hexc("FF9A70"), 0.75, 11, count=5), cx, cy, size * 1.45, squash=sq)
        over(sky, giant_disc(256, centre, rim, 7), cx, cy, size, squash=sq)
        over(sky, hot_core(256, hot, 0.5, 1.6), cx, cy, size * 0.9, squash=sq)
        over(sky, ring(256, glow, 0.9, 0.09, 0.5), cx, cy, size * 1.1, squash=sq)
    else:  # storybook: rings of soft light, a clean glowing face
        over(sky, bloom(256, glow, 1.7, 0.7), cx, cy, size * 4.6)
        over(sky, halos(512, hot, (0.3, 0.45, 0.62, 0.8), 0.45), cx, cy, size * 4.0, squash=sq)
        over(sky, giant_disc(256, centre, rim, 7), cx, cy, size, squash=sq)
        over(sky, hot_core(256, hot, 0.85, 1.1), cx, cy, size * 0.97, squash=sq)
        over(sky, ring(256, glow, 0.9, 0.09, 0.6), cx, cy, size * 1.1, squash=sq)

def tile(name, variant, dusk):
    base = Image.open(f'/tmp/sunvfx/bg-{name}.png').convert('RGBA')
    w, h = base.size
    size = h * 11 / 70
    cx, cy = w * 0.5, h * (0.58 if dusk else 0.4)
    sun(base, variant, cx, cy, size, dusk)
    if dusk:
        land(base, (0.16, 0.08, 0.14), 4, 0.66)
    return base.convert('RGB').crop((int(w*0.2), int(h*0.12), int(w*0.8), int(h*0.88)))

font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
cols = [("A", "A  Luminous: a glowing heart"), ("B", "B  Living star: flares off the rim"), ("C", "C  Storybook: rings of soft light")]
T = [[tile(n, v, d).resize((620, 441)) for v, _ in cols] for n, d in (("ClearDay", False), ("ClearDusk", True))]
sheet = Image.new('RGB', (3*630+10, 2*483+10), (30, 27, 24)); dr = ImageDraw.Draw(sheet)
for r in range(2):
    for c in range(3):
        x, y = 10 + c*630, 10 + r*483
        sheet.paste(T[r][c], (x, y+32))
        dr.text((x, y+4), cols[c][1] + ("  (day)" if r == 0 else "  (dusk)"), fill=(233,227,217), font=font)
sheet.save('/tmp/sunvfx/red-variants.jpg', quality=88)
