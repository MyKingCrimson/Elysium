import sys; sys.path.insert(0, __import__('os').path.dirname(__file__))
from red_sun_variants_preview import *

def soften(layer, radius):
    """Blur a layer (owner: the shining streaks softer). The game paints these images blurred too."""
    from PIL import ImageFilter
    img = Image.fromarray((np.clip(layer, 0, 1) * 255).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(radius))
    return np.asarray(img).astype(np.float32) / 255


BLUE_DEG = 2.2  # blue dwarf angular size (was 1.3; owner: a bit bigger)


def disc_swirl(n, centre, edge, seed):
    """Nicer face: soft swirling plasma (warped noise, low contrast), gentle limb fade into a glowing edge."""
    x, y, r = grid(n)
    z = np.sqrt(np.clip(1 - r * r, 0, 1))
    wx = fbm(x * 2.5 + 7, y * 2.5, seed, 3) * 0.6
    wy = fbm(x * 2.5, y * 2.5 - 5, seed + 1, 3) * 0.6
    swirl = fbm((x + wx) * 4, (y + wy) * 4, seed + 2, 4)
    fine = fbm(x * 24, y * 24, seed + 3, 2)
    v = 0.86 + 0.18 * z ** 0.8 + swirl * 0.1 + fine * 0.03
    t = np.clip(z ** 0.9 + swirl * 0.25, 0, 1)
    col = edge[None, None, :] + (centre - edge)[None, None, :] * t[..., None]
    col = col * v[..., None]
    # the edge glows instead of darkening to a line
    col = col + (np.exp(-((r - 0.97) / 0.05) ** 2) * 0.12)[..., None]
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    rgba[..., 3] = 1 - smooth(0.93, 1.0, r)
    return rgba

WINE_LIMB = "C4483C"  # wine hour: below ~8 degrees the lower limb runs to this (critic, v4 note 1)
DWARF_BLOOM = 0.5     # the dwarf's bloom is capped at half the giant's, so the giant stays the key light


def wine_limb(disc, amount):
    """Lower limb toward wine at low sun: a top-to-bottom ramp (one UIGradient in game)."""
    n = disc.shape[0]
    t = np.clip((np.linspace(-1, 1, n) + 0.15) / 1.0, 0, 1) ** 1.3 * amount
    out = disc.copy()
    out[..., :3] = out[..., :3] + (hexc(WINE_LIMB)[None, None, :] - out[..., :3]) * t[:, None, None]
    return out


def sunB(sky, cx, cy, size, dusk, face):
    sq = 0.86 if dusk else 1.0
    if dusk:
        centre, rim, glow, haze, hot, flare = hexc("FFB48E"), hexc("C4605A"), hexc("F88A68"), hexc("D8544E"), hexc("FFD8BE"), hexc("FF9670")
        over(sky, bloom(256, haze, 1.3, 0.6), cx, cy + size * 0.2, size * 8, squash=0.13)
    else:
        centre, rim, glow, haze, hot, flare = hexc("FCE8C4"), hexc("EFA46C"), hexc("F6D2A8"), None, hexc("FFF4E2"), hexc("FFC08C")
    over(sky, bloom(256, glow, 1.8, 0.6), cx, cy, size * 4.4)
    over(sky, soften(godrays(512, hot, 0.16, 5, count=10, wide=1.7), 6), cx, cy, size * 3.4, angle=10)  # subtler, shorter shafts
    over(sky, prominences(512, flare, 0.4, 11, count=4), cx, cy, size * 1.4, squash=sq)  # fainter, fewer flares
    if face == "swirl":
        disc = disc_swirl(512, centre, rim, 7)
        if dusk:
            disc = wine_limb(disc, 0.75)
        over(sky, disc, cx, cy, size, squash=sq)
        over(sky, hot_core(256, hot, 0.35 if not dusk else 0.25, 1.8), cx, cy - (size * 0.12 if dusk else 0), size * 0.85, squash=sq)
    else:
        over(sky, giant_disc(256, centre, rim, 7), cx, cy, size, squash=sq)
        over(sky, hot_core(256, hot, 0.5, 1.6), cx, cy, size * 0.9, squash=sq)
    over(sky, ring(256, glow, 0.9, 0.09, 0.45), cx, cy, size * 1.1, squash=sq)
    # the blue dwarf: a small sun of its own (owner: it read as a star), a white-blue face with
    # the same swirling surface and glowing edge, a cool bloom and soft short shafts, no star points
    bx, by, bs = cx + size * (-0.55 if dusk else 0.6), cy - size * (0.42 if dusk else -0.3), size * BLUE_DEG / 11  # about 7 degrees apart, as Lead 20 / Tilt 7 puts it in game
    over(sky, bloom(128, TIDE, 2.2, 0.6 * DWARF_BLOOM), bx, by, bs * 6)
    over(sky, soften(godrays(512, hexc("DCEAFA"), 0.11, 9, count=8, wide=1.7), 5), bx, by, bs * 4.5, angle=-15)
    over(sky, ring(256, hexc("8FB0D6"), 0.9, 0.1, 0.7), bx, by, bs * 1.15)
    over(sky, disc_swirl(256, hexc("D6E8FF"), hexc("5F8CCB"), 21), bx, by, bs)
    over(sky, hot_core(128, hexc("EEF6FF"), 0.3, 1.8), bx, by, bs * 0.8)

def tileB(name, dusk, face, zoom):
    base = Image.open(f'/tmp/sunvfx/bg-{name}.png').convert('RGBA')
    w, h = base.size
    size = h * 11 / 70
    cx, cy = w * 0.5, h * (0.58 if dusk else 0.4)
    sunB(base, cx, cy, size, dusk, face)
    if dusk:
        land(base, (0.16, 0.08, 0.14), 4, 0.66)
    if zoom:
        return base.convert('RGB').crop((int(cx - size * 1.6), int(cy - size * 1.1), int(cx + size * 1.6), int(cy + size * 1.1)))
    return base.convert('RGB').crop((int(w*0.2), int(h*0.12), int(w*0.8), int(h*0.88)))

font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
rows = [("v5  wine-hour dusk, dwarf bloom halved", "swirl")]
sheet = Image.new('RGB', (4 * 470 + 10, len(rows) * 360 + 10), (30, 27, 24)); dr = ImageDraw.Draw(sheet)
for r, (label, face) in enumerate(rows):
    tiles = [tileB("ClearDay", False, face, False), tileB("ClearDay", False, face, True), tileB("ClearDusk", True, face, False), tileB("ClearDusk", True, face, True)]
    for c, t in enumerate(tiles):
        t = t.resize((460, int(460 * t.height / t.width)))
        x, y = 10 + c * 470, 10 + r * 360
        sheet.paste(t, (x, y + 32))
    dr.text((10, 10 + r * 360 + 4), label + "   (day, close-up, dusk, close-up)", fill=(233, 227, 217), font=font)
sheet.save(sys.argv[1] if len(sys.argv) > 1 else 'red-sun-b-preview.jpg', quality=88)
