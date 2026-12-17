"""Preview of the sky bodies' look (two suns and the moon) over painted skies.

The game draws these as layered screen images painted at run time (EditableImage),
blended normally (a screen label cannot add light). This script paints the same
layers with the same formulas and blends them the same way, so the picture is what
the game will show. Usage:
  python sky_bodies_preview.py <background dir with bg-<Sky>.png> <out.jpg>
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


INK, WINE, GOLD, TIDE = hexc("E9E3D9"), hexc("C4605A"), hexc("C2A059"), hexc("8FB0D6")
RED_CORE, RED_GLOW, RED_HGLOW = hexc("E2AA80"), hexc("D68468"), hexc("D6786E")
BLUE_CORE = hexc("ECF6FF")


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def grid(n):
    c = (np.arange(n) + 0.5) / n * 2 - 1
    x, y = np.meshgrid(c, c)
    return x, y, np.sqrt(x * x + y * y)


def vnoise(x, y, seed):
    """Value noise like math.noise, in -0.5..0.5 (cheap stand-in for the preview)."""
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - xi, y - yi
    def h(i, j):
        v = np.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453
        return v - np.floor(v) - 0.5
    u, v = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    return (h(xi, yi) * (1 - u) + h(xi + 1, yi) * u) * (1 - v) + (h(xi, yi + 1) * (1 - u) + h(xi + 1, yi + 1) * u) * v


def fbm(x, y, seed, octaves=4):
    t, a, n = 0, 1.0, 0
    for k in range(octaves):
        t = t + vnoise(x * 2 ** k, y * 2 ** k, seed + k) * a
        n += a
        a *= 0.5
    return t / n


# ---- layers (RGBA float, straight alpha) -----------------------------------------
def bloom(n, colour, power, alpha):
    """Soft radial light: no hard edge anywhere (replaces the flat UICorner circles)."""
    _, _, r = grid(n)
    a = np.clip(1 - r, 0, 1) ** power * alpha
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = colour
    rgba[..., 3] = a
    return rgba


def corona(n, colour, rays, alpha, seed, inner=0.3, reach=(0.55, 1.0)):
    """Thin soft streaks out from the disc; the game turns two copies slowly, opposite ways."""
    x, y, r = grid(n)
    ang = np.arctan2(y, x)
    k = np.arange(rays)
    rng = np.random.default_rng(seed)
    at, width, reach, strength = rng.uniform(0, 2 * np.pi, rays), rng.uniform(0.006, 0.02, rays), rng.uniform(reach[0], reach[1], rays), rng.uniform(0.4, 1, rays)
    a = np.zeros((n, n), np.float32)
    for i in k:
        d = np.abs((ang - at[i] + np.pi) % (2 * np.pi) - np.pi)
        streak = np.exp(-(d / (width[i] * (1 + r))) ** 2) * strength[i]
        fall = smooth(inner * 0.8, inner, r) * (1 - smooth(inner, reach[i], r))
        a = np.maximum(a, streak * fall)
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = colour
    rgba[..., 3] = a * alpha
    return rgba


def giant_disc(n, centre, rim, seed):
    """The red giant: limb-darkened, slowly boiling surface, a few dark spots, soft edge."""
    x, y, r = grid(n)
    z = np.sqrt(np.clip(1 - r * r, 0, 1))
    limb = 0.5 + 0.5 * z ** 0.55
    gran = fbm(x * 7, y * 7, seed) * 0.16 + fbm(x * 18, y * 18, seed + 9, 2) * 0.06
    spots = smooth(0.12, 0.32, fbm(x * 2.2 + 4, y * 2.2 - 2, seed + 3, 3)) * 0.08
    v = np.clip(limb * 1.1 + gran - spots, 0, 1.2)
    col = rim[None, None, :] + (centre - rim)[None, None, :] * np.clip(z ** 1.1, 0, 1)[..., None]
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = np.clip(col * v[..., None], 0, 1)
    rgba[..., 3] = 1 - smooth(0.965, 1.0, r)
    return rgba


def ring(n, colour, at, width, alpha):
    _, _, r = grid(n)
    a = np.exp(-((r - at) / width) ** 2) * alpha
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = colour
    rgba[..., 3] = a
    return rgba


def spikes(n, colour, count, alpha, width=0.012):
    """Diffraction star of the blue dwarf: thin, tapering, brightest near the core."""
    x, y, r = grid(n)
    ang = np.arctan2(y, x)
    a = np.zeros((n, n), np.float32)
    for i in range(count):
        d = np.abs((ang - i * np.pi * 2 / count + np.pi / 2 + np.pi) % (2 * np.pi) - np.pi) * r
        a = np.maximum(a, np.exp(-(d / width) ** 2) * (1 - smooth(0.05, 1.0, r)) ** 1.6)
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = colour
    rgba[..., 3] = a * alpha
    return rgba


def star_core(n, centre, edge):
    _, _, r = grid(n)
    col = edge[None, None, :] + (centre - edge)[None, None, :] * (1 - smooth(0.2, 1, r))[..., None]
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = col
    rgba[..., 3] = 1 - smooth(0.7, 1.0, r)
    return rgba


def moon_disc(n, phase_lit, seed=5, mark=False):
    """The new moon: ink-silver, painted seas, craters lit from the sun's side, rays from one
    young crater, earthshine on the dark side; three long parallel seas read as the claw mark
    the moon leaves on Vargos' line (lore: the moon that marks him)."""
    x, y, r = grid(n)
    z = np.sqrt(np.clip(1 - r * r, 0, 1))
    a = np.arccos(np.clip(1 - 2 * phase_lit, -1, 1))
    lx, lz = np.sin(a), -np.cos(a)
    lit = smooth(-0.05, 0.12, x * lx + z * lz)
    seas = smooth(0.0, 0.25, fbm(x * 2.0 + 1.3, y * 2.0 - 0.7, seed, 5)) * 0.28
    if mark:
        # three claw seas, slanted, tapering at both ends
        u = (x * 0.8 + y * 0.6)
        v = (-x * 0.6 + y * 0.8)
        for off in (-0.2, 0.0, 0.2):
            band = np.exp(-((u - off - 0.1 * v * v) / 0.075) ** 2) * (1 - smooth(0.15, 0.6, np.abs(v + 0.05)))
            band *= 0.75 + 0.5 * fbm(x * 6, y * 6, seed + 11, 3)
            seas = np.maximum(seas, band * 0.2)
    albedo = 0.9 - seas
    rng = np.random.default_rng(seed)
    shade = np.zeros_like(r)
    for _ in range(14):
        cx, cy, cr = rng.uniform(-0.85, 0.85), rng.uniform(-0.85, 0.85), rng.uniform(0.03, 0.1)
        d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2) / cr
        floor = (1 - smooth(0.6, 1.0, d)) * 0.05
        # rim lit on the side towards the light, shadowed opposite
        side = ((x - cx) * lx) / (cr + 1e-6)
        rimv = np.exp(-((d - 1) / 0.25) ** 2) * (0.03 + 0.05 * np.clip(side, -1, 1))
        shade += -floor + rimv
    # one young crater with bright rays
    cx, cy = -0.35, 0.42
    dx, dy = x - cx, y - cy
    d = np.sqrt(dx * dx + dy * dy)
    ray = np.zeros_like(r)
    for k in range(6):
        t = k / 11 * 2 * np.pi + 0.3
        dd = np.abs(-np.sin(t) * dx + np.cos(t) * dy)
        along = np.cos(t) * dx + np.sin(t) * dy
        ray = np.maximum(ray, np.exp(-(dd / 0.012) ** 2) * (along > 0) * (1 - smooth(0.05, 0.75, d)))
    albedo = np.clip(albedo + shade + ray * 0.06 + fbm(x * 14, y * 14, seed + 4, 3) * 0.08, 0, 1)
    limb = 0.8 + 0.2 * z
    v = albedo * limb
    earth = TIDE * 0.16  # earthshine: the dark side faintly blue
    col = INK[None, None, :] * (lit * v)[..., None] + earth[None, None, :] * ((1 - lit) * (0.6 + 0.4 * albedo))[..., None]
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    rgba[..., 3] = (1 - smooth(0.975, 1.0, r)) * (0.55 + 0.45 * lit)
    return rgba


# ---- the old look (what the game shows now), for the "before" row ----------------
def flat_disc(n, frac, colour, transparency):
    _, _, r = grid(n)
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = colour
    rgba[..., 3] = (r <= frac) * (1 - transparency)
    return rgba


def old_moon(n, phase_lit):
    x, y, r = grid(n)
    z = np.sqrt(np.clip(1 - r * r, 0, 1))
    a = np.arccos(np.clip(1 - 2 * phase_lit, -1, 1))
    lx, lz = np.sin(a), -np.cos(a)
    lit = smooth(-0.06, 0.08, x * lx + z * lz)
    mar = np.maximum(0, fbm(x * 1.6 + 3.1, y * 1.6 - 1.7, 1, 3) * 2)
    cr = fbm(x * 7.5, y * 7.5, 2, 2) * 2
    alb = 0.86 - mar * 0.42 - np.maximum(0, cr - 0.25) * 0.5
    v = alb * (0.78 + 0.22 * z)
    bright = lit * v + (1 - lit) * 0.05
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = np.clip(INK[None, None, :] * bright[..., None], 0, 1)
    rgba[..., 3] = (r < 1) * (0.55 + 0.45 * lit)
    return rgba


# ---- compositing --------------------------------------------------------------------
def over(base, layer, cx, cy, size, squash=1.0, angle=0.0):
    """Normal alpha blend of a square layer, centred at (cx, cy), size pixels wide."""
    img = Image.fromarray((np.clip(layer, 0, 1) * 255).astype(np.uint8), "RGBA")
    if angle:
        img = img.rotate(angle, resample=Image.BICUBIC)
    w, h = max(1, int(size)), max(1, int(size * squash))
    img = img.resize((w, h), Image.LANCZOS)
    base.alpha_composite(img, (int(cx - w / 2), int(cy - h / 2)))


def land(base, colour, seed, height=0.72, tower=None):
    """A dark hill line with a tower, to show the skyline cut."""
    w, h = base.size
    rng = np.random.default_rng(seed)
    xs = np.arange(w)
    ys = h * height + np.cumsum(rng.normal(0, 1.6, w)) * 0.8 + 30 * np.sin(xs / 140 + seed)
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    d.polygon([(0, h)] + [(int(x), int(y)) for x, y in zip(xs, ys)] + [(w, h)], fill=255)
    if tower:
        tx, tw, th = tower
        top = int(ys[tx] - th)
        d.rectangle((tx - tw // 2, top, tx + tw // 2, int(ys[tx]) + 5), fill=255)
        d.polygon([(tx - tw // 2 - 6, top), (tx, top - tw), (tx + tw // 2 + 6, top)], fill=255)
    layer = Image.new("RGBA", (w, h), tuple(int(c * 255) for c in colour) + (255,))
    base.paste(layer, (0, 0), mask)
    return mask


def scene(bg, kind, new, fov=70):
    base = Image.open(bg).convert("RGBA")
    w, h = base.size
    px = lambda deg: h * deg / fov
    sky = base.copy()
    if kind == "dusk":
        # red giant half behind the hill, blue dwarf just above and left
        size = px(11)
        cx = w * 0.42
        probe = base.copy()
        m = np.array(land(probe, (0, 0, 0), 2, 0.7))
        ridge = int(np.argmax(m[:, int(cx)] > 0))
        cy = ridge - size * 0.12
        if new:
            over(sky, bloom(256, hexc("F88A68"), 1.8, 0.75), cx, cy, size * 4.4)
            over(sky, corona(512, hexc("FF9A78"), 45, 0.32, 3, reach=(0.42, 0.62)), cx, cy, size * 3.0, angle=8)
            over(sky, corona(512, hexc("FFB090"), 30, 0.22, 4, reach=(0.42, 0.6)), cx, cy, size * 2.4, angle=-5)
            # the wine hour: a low sun is flattened by the air and lies in a wide band of red haze
            over(sky, bloom(256, hexc("E8605A"), 1.3, 0.55), cx, cy, size * 8, squash=0.13)
            over(sky, ring(256, hexc("FFC4A8"), 0.92, 0.05, 0.85), cx, cy, size * 1.07, squash=0.86)
            over(sky, giant_disc(256, hexc("FFA07A"), hexc("C4483C"), 7), cx, cy, size, squash=0.86)
        else:
            over(sky, flat_disc(256, 1, RED_HGLOW, 0.93), cx, cy, size * 3.2)
            over(sky, flat_disc(256, 1, RED_HGLOW, 0.8), cx, cy, size * 3.2 * 0.6)
            over(sky, flat_disc(256, 1, RED_HGLOW, 0.55), cx, cy, size * 3.2 * 0.42)
            over(sky, flat_disc(256, 1, hexc("E88078"), 0), cx, cy, size)
        bx, by, bs = cx - px(6), cy - px(5.5), px(1.3)
        if new:
            over(sky, bloom(128, TIDE, 2.6, 0.55), bx, by, bs * 8)
            over(sky, spikes(512, hexc("C8DCF2"), 6, 0.75), bx, by, bs * 6, angle=12)
            over(sky, bloom(64, hexc("D8E6F6"), 1.2, 0.8), bx, by, bs * 2.2)
            over(sky, star_core(64, hexc("E4EEF8"), TIDE), bx, by, bs)
        else:
            for frac, t in ((1, 0.9), (0.45, 0.7), (0.24, 0.35)):
                over(sky, flat_disc(128, 1, TIDE, t), bx, by, bs * 8 * frac)
            over(sky, flat_disc(64, 1, BLUE_CORE, 0), bx, by, bs)
        mask = land(base, (0.16, 0.08, 0.14), 2, 0.7, tower=(int(cx + size * 0.25), 26, 120))
    elif kind == "day":
        cx, cy = w * 0.55, h * 0.3
        size = px(11)
        if new:
            over(sky, bloom(256, hexc("F6D2A8"), 1.8, 0.6), cx, cy, size * 4.8)
            over(sky, corona(512, hexc("FBE2C0"), 55, 0.28, 5, inner=0.28, reach=(0.42, 0.62)), cx, cy, size * 3.2, angle=20)
            over(sky, corona(512, RED_CORE, 35, 0.18, 6, reach=(0.42, 0.6)), cx, cy, size * 2.5, angle=-9)
            over(sky, ring(256, hexc("FBE6C8"), 0.92, 0.04, 0.5), cx, cy, size * 1.06)
            over(sky, giant_disc(256, hexc("F8DEB4"), hexc("D2703E"), 8), cx, cy, size)
        else:
            over(sky, flat_disc(256, 1, RED_GLOW, 0.93), cx, cy, size * 3.2)
            over(sky, flat_disc(256, 1, RED_GLOW, 0.8), cx, cy, size * 3.2 * 0.6)
            over(sky, flat_disc(256, 1, RED_GLOW, 0.55), cx, cy, size * 3.2 * 0.42)
            over(sky, flat_disc(256, 1, RED_CORE, 0), cx, cy, size)
        bx, by, bs = cx + px(9), cy + px(4), px(1.3)
        if new:
            over(sky, bloom(128, TIDE, 2.6, 0.45), bx, by, bs * 8)
            over(sky, spikes(512, hexc("C8DCF2"), 6, 0.7), bx, by, bs * 6, angle=12)
            over(sky, star_core(64, hexc("E4EEF8"), TIDE), bx, by, bs)
        else:
            for frac, t in ((1, 0.9), (0.45, 0.7), (0.24, 0.35)):
                over(sky, flat_disc(128, 1, TIDE, t), bx, by, bs * 8 * frac)
            over(sky, flat_disc(64, 1, BLUE_CORE, 0), bx, by, bs)
        mask = land(base, (0.32, 0.36, 0.3), 5, 0.8)
    else:
        cx, cy = w * 0.6, h * 0.38
        size = px(7)
        if new:
            over(sky, bloom(256, hexc("CFC8F0"), 2.4, 0.4), cx, cy, size * 4.5)
            over(sky, ring(256, GOLD, 0.93, 0.04, 0.9), cx, cy, size * 1.12)  # gilt rim, full moon only
            over(sky, moon_disc(512, 1.0), cx, cy, size)
        else:
            over(sky, flat_disc(256, 1, INK, 0.94), cx, cy, size * 2.2)
            over(sky, flat_disc(256, 1, GOLD, 0), cx, cy, size * 1.06)
            over(sky, old_moon(256, 1.0), cx, cy, size)
        mask = land(base, (0.05, 0.04, 0.1), 9, 0.76)
    # the world in front: the land drawn over the sky bodies (what the skyline cut does)
    out = sky.copy()
    out.paste(base, (0, 0), mask)
    return out.convert("RGB")


def moon_row(new):
    tiles = []
    for lit in ((0.22, 0.5, 0.78, 1.0, "claw") if new else (0.22, 0.5, 0.78, 1.0)):
        claw = lit == "claw"
        lit = 1.0 if claw else lit
        t = Image.new("RGBA", (220, 220), (20, 16, 52, 255))
        if new:
            over(t, bloom(128, hexc("CFC8F0"), 2.4, 0.25 + 0.2 * lit), 110, 110, 200)
            if lit == 1.0:
                over(t, ring(256, GOLD, 0.93, 0.04, 0.9), 110, 110, 130)
            over(t, moon_disc(512, lit, mark=claw), 110, 110, 116)
        else:
            over(t, flat_disc(128, 1, INK, 0.94), 110, 110, 200)
            if lit == 1.0:
                over(t, flat_disc(128, 1, GOLD, 0), 110, 110, 123)
            over(t, old_moon(256, lit), 110, 110, 116)
        tiles.append(t.convert("RGB"))
    row = Image.new("RGB", (220 * len(tiles), 220))
    for i, t in enumerate(tiles):
        row.paste(t, (i * 220, 0))
    return row


def main():
    bgdir, out = Path(sys.argv[1]), sys.argv[2]
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
    except OSError:
        font = ImageFont.load_default()
    rows = []
    for kind, name in (("dusk", "ClearDusk"), ("day", "ClearDay"), ("night", "ClearNight")):
        pair = [scene(bgdir / f"bg-{name}.png", kind, new).resize((960, 540)) for new in (False, True)]
        rows.append(pair)
    W, H = 960, 540
    sheet = Image.new("RGB", (2 * W + 30, 3 * (H + 40) + 300), (30, 27, 24))
    d = ImageDraw.Draw(sheet)
    for c, label in enumerate(("Now", "Proposed")):
        for r, (pair, what) in enumerate(zip(rows, ("Dusk: red sun setting behind a hill, blue sun above", "Day: both suns high", "Night: full moon"))):
            x, y = 10 + c * (W + 10), 10 + r * (H + 40)
            sheet.paste(pair[c], (x, y + 32))
            d.text((x, y + 4), f"{label}: {what}", fill=(233, 227, 217), font=font)
    y = 10 + 3 * (H + 40)
    d.text((10, y), "Moon phases, now (left) and proposed (right; last: optional claw-mark seas)", fill=(233, 227, 217), font=font)
    sheet.paste(moon_row(False), (10, y + 34))
    sheet.paste(moon_row(True).resize((880, 176)), (W + 20, y + 34))
    sheet.save(out, quality=88)


if __name__ == "__main__":
    main()
