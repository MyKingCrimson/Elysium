"""Paints the weather x time-of-day sky set (rich, layered, purple-keyed skies).

Every sky is built from the same depth layers, back to front: sky gradient with
a violet haze, high wisps, a far sea of cloud on the horizon, mid cumulus and
near towers. No sun, moon, glare, ground or water is painted: the suns, the
moon and the stars are drawn in game by SkySystem. Light comes from above and
all round (tops lit, bases in violet shadow) so it never fights a moving sun.

  python paint_skies.py --sheet out.jpg [names...]     contact sheet of views
  python paint_skies.py --faces outdir [names...]      cube faces per sky
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_sky_textures import face_dirs, lattice, noise, smooth, view_dirs  # noqa: E402

HORIZON = 0.0  # elevation of the horizon line, the same for every sky


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def fbm(p, freq, grid, octaves=5, billow=False):
    total, amp, norm = 0, 1.0, 0.0
    for k in range(octaves):
        n = noise(p + 17.0 * k, freq * 2 ** k, grid)
        if billow:
            n = 1 - np.abs(2 * n - 1)
        total = total + n * amp
        norm += amp
        amp *= 0.5
    return (total / norm).astype(np.float32)


def cells(az, el, n, seed):
    """Round bumps (1 at a centre, 0 between) from n cells round the horizon."""
    u, v = az / (2 * np.pi) * n, el / (2 * np.pi) * n
    iu, iv = np.floor(u).astype(int), np.floor(v).astype(int)
    rng = np.random.default_rng(seed)
    jit = rng.random((n, 64, 2)).astype(np.float32)
    best = np.full(u.shape, 9.0, np.float32)
    for du in (-1, 0, 1):
        for dv in (-1, 0, 1):
            j = jit[(iu + du) % n, (iv + dv) % 64]
            best = np.minimum(best, (iu + du + j[..., 0] - u) ** 2 + (iv + dv + j[..., 1] - v) ** 2)
    return np.clip(1 - np.sqrt(best), 0, 1)


def billows(az, el, n, seed):
    """Cauliflower surface: big round heaps carrying smaller ones."""
    total, amp, norm = 0, 1.0, 0.0
    for k in range(4):
        total = total + cells(az, el, n * 2 ** k, seed * 13 + k) * amp
        norm += amp
        amp *= 0.5
    return total / norm


def mix(a, b, t):
    return a + (b - a) * t[..., None]


# A cloud layer: Base/Height in radians of elevation, Cover 0..1 share of the
# horizon it fills, Width = how many towers fit round the horizon, Anvil
# flattens and spreads the tops, Far 0..1 fades it into the haze.
def L(base, height, cover, width, far, anvil=0.0, bump=0.35, alpha=1.0, seed=0):
    return dict(Base=base, Height=height, Cover=cover, Width=width, Far=far, Anvil=anvil, Bump=bump, Alpha=alpha, Seed=seed)


SEA = L(-0.06, 0.13, 0.97, 9, 0.6, bump=0.45, seed=1)
# Cloud structure per weather. The same shapes serve every time of day, so a
# change of hour is a pure change of colour and never moves a cloud.
WEATHER = {
    "Clear": dict(Seed=1, Layers=[SEA, L(0.0, 0.28, 0.42, 6, 0.4, seed=4), L(-0.03, 0.6, 0.32, 3, 0.08, seed=5)], Wisp=0.5),
    "Cloudy": dict(Seed=2, Layers=[SEA, L(0.0, 0.32, 0.7, 5, 0.4, seed=9), L(-0.03, 0.75, 0.5, 2.0, 0.06, seed=10)], Wisp=0.5),
    "Overcast": dict(Seed=3, Layers=[SEA, L(0.0, 0.25, 0.9, 6, 0.45, seed=13)], Sheet=0.95),
    "Rain": dict(Seed=4, Layers=[SEA, L(0.0, 0.3, 0.95, 5, 0.4, seed=14)], Sheet=1.0, Veils=0.8),
    "Storm": dict(Seed=5, Layers=[SEA, L(0.0, 0.4, 0.9, 4, 0.3, anvil=0.5, seed=15), L(-0.03, 0.9, 0.6, 1.8, 0.05, anvil=0.9, seed=16)],
                  Sheet=1.0, Veils=0.5),
    "Fog": dict(Seed=6, Layers=[L(-0.05, 0.3, 0.8, 4, 0.72, seed=17), L(-0.05, 0.55, 0.5, 2.5, 0.6, seed=18)], Wisp=0.35, Murk=0.5),
}
# Colours per weather and time: sky zenith, mid, horizon; cloud shadow, body,
# lit; haze; then an optional glow band on the horizon under a closed sky.
# The game's grade shows a painted level of about 40 (0x28) or less as pure
# black at night (measured Dec 14: paint 43 -> 9, 59 -> 18, 118 -> 73), so a
# dark sky keeps every colour above 0x26 and its darkness is set from there.
COLOURS = {
    "ClearDawn": "5B4A9E B98AC8 FFC9A8 6A4F96 E79AA6 FFD9B8 E7B4C4",
    "ClearDay": "2F6F9E 5FB3C4 C9B8E6 8A7FC0 E8DCF2 FFF6EA C9BDE8",
    "ClearDusk": "3B2A78 A2408E FF8A66 4A2E78 D8527A FFA070 C7578C",
    "ClearNight": "0B0A26 1D1650 3A2A70 141036 3A3078 8478C8 33276A",
    "CloudyDawn": "6658A8 A890CC F0C0B0 6E5A9E B8A0D8 FFD0B0 C8A8D0",
    "CloudyDay": "3A78A8 78B8D0 CFC2EA 7C74B8 DCD2F0 FFFAF2 C4BAE4",
    "CloudyDusk": "35266E 8A3C8C F08060 3A245E 8E4A90 FF9A58 A04C8A",
    "CloudyNight": "0C0B28 1A1648 2E2660 0E0C2A 2C2860 B8B4E8 2A2258",
    "OvercastDawn": "9A8CB8 B8A6C8 E0C0C8 7A6C9C B09CC0 E6D0DC C8B0C8 F4D4C4",
    "OvercastDay": "6E6690 8A82A8 A9A0C0 4E4870 8C84AC C6BEDC 9C94B8",
    "OvercastDusk": "3A2848 5A3860 C0603C 2E2040 5E4068 9A6078 7A4860 D0683C",
    "OvercastNight": "2C2840 3A3152 4E3E68 2A2638 46385E 584A7A 3C3050",
    "RainDawn": "5A5478 77708F 9A90A8 3C3660 6C6690 A098B8 857E9E",
    "RainDay": "4A4470 5E5884 7A7498 2E2A50 5A5482 8E88B0 6E6890",
    "RainDusk": "2C1E44 4A2C58 7A3840 22183A 4C3060 8A3C48 5A3050 8A3C40",
    "RainNight": "28284A 30305E 3E3C74 262644 383868 54528C 34346A",
    "StormDawn": "16122A 2A2244 A8A848 0E0C1E 2C2648 5E5880 3A3848 B0B048",
    "StormDay": "141026 241C40 3A3058 0C0A1C 2A2248 5A5080 2E2648",
    "StormDusk": "120A1E 2A1230 D0481C 0A0614 2A1430 7A3028 4A2030 D8501C",
    "StormNight": "2A2836 302C42 3A3454 28262E 342E48 4C4470 2E2A40",
    "FogDawn": "D0C4E4 DCD0E8 E8DCEC C0B4DC DCD2EA F2ECF6 E4DAEC",
    "FogDay": "B8AED4 C8BEDC D6CCE2 A89EC8 CEC4E0 E8E0F0 D2C8E0",
    "FogDusk": "B88CA0 D8A090 F0B890 A07898 D8A098 F4C8A0 E0A898",
    "FogNight": "1C1C48 26265A 303068 181840 2C2C60 44447C 2A2A5C",
    # events: name = structure it borrows, colours
    "BlueHour": "14204E 2A4A8C 5A78C0 1A2050 3A4A90 A8D0FF 4A60A8",
    "FullMoon": "10103A 2A2668 4A4490 1A1848 5450A0 C8C4F0 443E88",
    "Lightning": "2A2448 4A4070 6A6090 1A1630 6A64A0 E8E4FF 4A4470",
}
EVENT_WEATHER = {"BlueHour": "Clear", "FullMoon": "Clear", "Lightning": "Storm"}
TIMES = ("Dawn", "Day", "Dusk", "Night")


def build_skies():
    skies = {}
    for name, cols in COLOURS.items():
        c = cols.split()
        weather = EVENT_WEATHER.get(name) or next(w for w in WEATHER if name.startswith(w))
        look = dict(WEATHER[weather], Sky=c[0:3], Cloud=c[3:6], Haze=c[6])
        if len(c) > 7:
            look["Band"] = c[7]
        if name in ("ClearNight", "FullMoon", "FogNight"):
            look["Nebula"] = 0.5 if name != "FogNight" else 0.0
            look["Wisp"] = 0.3
        skies[name] = look
    return skies


SKIES = build_skies()


def sky_gradient(el, d, look, grid):
    z, m, h = (rgb(c) for c in look["Sky"])
    t = np.clip(el / (np.pi / 2), 0, 1)
    wob = fbm(d, 1.3, grid, 3) - 0.5  # large slow drift of colour so no flat gradient
    t = np.clip(t + wob * 0.18, 0, 1)
    low = smooth(0.0, 0.33, t)
    high = smooth(0.25, 0.95, t)
    return mix(mix(h, m, low), z, high)


def wisps(d, grid):
    """High cirrus on a ceiling plane, combed along one direction."""
    y = np.maximum(d[..., 1], 0) + 0.12
    p = np.stack((d[..., 0] / y * 0.8, np.zeros_like(y), d[..., 2] / y * 1.5), -1)
    warp = fbm(p, 0.6, grid, 3)
    p = p + (warp[..., None] - 0.5) * 1.4
    n = fbm(p, 1.1, grid, 6)
    return smooth(0.5, 0.78, n) * smooth(0.02, 0.3, d[..., 1])


def sheet(d, grid):
    """Textured ceiling seen from below: 0 dark hollow .. 1 pale swell."""
    y = np.maximum(d[..., 1], 0) + 0.1
    p = np.stack((d[..., 0] / y, np.zeros_like(y), d[..., 2] / y), -1)
    p = p + (fbm(p, 0.5, grid, 3)[..., None] - 0.5) * 1.2
    return fbm(p, 0.9, grid, 6, billow=True)


def cumulus(d, az, el, layer, grids):
    """Returns (alpha, light 0..1, edge 0..1) of one cumulus layer."""
    g1, g2 = grids[layer["Seed"] % len(grids)], grids[(layer["Seed"] + 3) % len(grids)]
    ring = np.stack((np.cos(az), np.zeros_like(az), np.sin(az)), -1) + layer["Seed"] * 3.1
    prof = fbm(ring, layer["Width"] / 2.2, g1, 4)
    prof = smooth(1 - layer["Cover"] - 0.12, 1 - layer["Cover"] + 0.45, 0.5 + (prof - 0.5) * 2.2)
    top = layer["Base"] + layer["Height"] * (0.12 + 0.88 * prof ** 1.6)
    rel = np.clip((el - layer["Base"]) / np.maximum(top - layer["Base"], 1e-3), 0, 1.5)
    f = 14.0 / max(layer["Height"], 0.08) * 0.09 + 3.0

    def puff(e):
        return billows(az, e, max(8, round(6.283 / (max(layer["Height"], 0.1) * 0.42))), layer["Seed"])

    b = puff(el)
    b_up = puff(el + 0.03 * max(layer["Height"], 0.12) / 0.3)
    swell = 1 + layer["Anvil"] * smooth(0.55, 1.0, rel) * 1.5  # anvils spread at the top
    field = (top - el) / (layer["Height"] * 0.5) * swell + (b - 0.42) * layer["Bump"] * 5.0
    alpha = smooth(-0.03, 0.06, field)
    alpha = alpha * prof ** 0.3 * smooth(-0.02, 0.02, prof - 0.02 + (b - 0.5) * 0.2)
    emboss = np.clip((b - b_up) * 4.5 + 0.45, 0, 1)  # surfaces that face up catch light
    light = (0.08 + 0.27 * smooth(0.0, 0.9, rel) + 0.65 * emboss) * (0.55 + 0.45 * smooth(0.18, 0.5, b))
    light = light * (1 - layer["Anvil"] * 0.35 * smooth(0.0, 0.6, 1 - rel))
    edge = smooth(0.0, 0.35, 1 - np.abs(field - 0.1) * 3) * smooth(0.2, 0.9, rel)
    return alpha * layer["Alpha"], np.clip(light, 0, 1), edge


def paint(d, look):
    d = d.astype(np.float32)
    grids = [lattice(look["Seed"] * 7 + k) for k in range(6)]
    az = np.arctan2(d[..., 0], -d[..., 2])
    el = np.arcsin(np.clip(d[..., 1], -1, 1)) - HORIZON
    shadow, body, lit = (rgb(c) for c in look["Cloud"])
    haze = rgb(look["Haze"])
    img = sky_gradient(el, d, look, grids[0])

    if look.get("Nebula"):
        band = np.exp(-((d[..., 0] * 0.5 + d[..., 1] * 0.8 - d[..., 2] * 0.33) ** 2) / 0.03)
        neb = fbm(d, 3.0, grids[1], 6) * band * look["Nebula"]
        img = img + neb[..., None] * rgb("#6A4AB0") * 0.9 + (neb ** 3)[..., None] * rgb("#C080C0") * 1.5

    if look.get("Sheet"):
        s = sheet(d, grids[2])
        ceil = mix(mix(shadow, body, smooth(0.25, 0.6, s)), lit, smooth(0.62, 0.9, s) * 0.7)
        up = smooth(-0.02, 0.2, el)
        img = mix(img, mix(haze, ceil, smooth(0.0, 0.5, el)), up * look["Sheet"])

    if look.get("Band"):
        img = mix(img, rgb(look["Band"]), np.exp(-np.maximum(el, 0) / 0.05) * 0.9)

    if look.get("Wisp"):
        w = wisps(d, grids[3]) * look["Wisp"]
        img = mix(img, mix(body, lit, smooth(0.2, 0.9, w)), w)

    # violet haze on the horizon, behind the clouds
    img = mix(img, haze, np.exp(-np.maximum(el, 0) / 0.09) * (0.2 if look.get("Band") else 0.75))

    for layer in look["Layers"]:
        a, light, edge = cumulus(d, az, el, layer, grids)
        col = mix(shadow, body, smooth(0.1, 0.6, light))
        col = mix(col, lit, smooth(0.55, 1.0, light))
        col = mix(col, lit, edge * 0.5)
        col = mix(col, haze, np.full_like(a, layer["Far"]))
        img = mix(img, col, a)

    if look.get("Veils"):
        ring = np.stack((np.cos(az) * 1.0, el * 0.25 + 0 * az, np.sin(az) * 1.0), -1)
        v = smooth(0.5, 0.8, fbm(ring + az[..., None] * 0, 5.0, grids[4], 4)) * smooth(0.45, 0.02, el)
        img = mix(img, shadow * 0.9 + haze * 0.1, v * look["Veils"] * 0.7)

    if look.get("Murk"):
        m = look["Murk"] * (0.55 + 0.45 * smooth(0.6, 0.0, el))
        img = mix(img, haze, m * np.ones_like(el))

    # below the horizon: the cloud sea sinks into haze (the land hides it anyway)
    img = mix(img, haze * 0.92, smooth(0.0, -0.12, el))
    return np.clip(img, 0, 255)


def to_image(a):
    return Image.fromarray((a + 0.5).astype(np.uint8))


def main():
    args = sys.argv[1:]
    mode, target = args[0], args[1]
    names = args[2:] or list(SKIES)
    if mode == "--sheet":
        w, h, cols = 480, 270, 4
        rows = (len(names) + cols - 1) // cols
        sheet_img = Image.new("RGB", (cols * w, rows * h))
        for i, name in enumerate(names):
            tile = to_image(paint(view_dirs(w, h, 20, 22, fov=80), SKIES[name]))
            ImageDraw.Draw(tile).text((8, 6), name, fill=(255, 255, 255))
            sheet_img.paste(tile, ((i % cols) * w, (i // cols) * h))
        sheet_img.save(target, quality=90)
    else:
        out = Path(target)
        out.mkdir(parents=True, exist_ok=True)
        for name in names:
            for face in ("lf", "bk", "rt", "ft", "up"):
                to_image(paint(face_dirs(face), SKIES[name])).save(out / f"{name}-{face}.png")


if __name__ == "__main__":
    main()
