"""Paints the weather x time-of-day sky set (rich, layered, purple-keyed skies).

Every sky is built from the same depth layers, back to front: sky gradient with
a violet haze, high wisps and volumetric clouds (skylab/clouds.c: real 3D cloud
marched ray by ray, so near towers, far banks and the gaps between them follow
from one cloud field). No sun, moon, glare, ground or water is painted: the
suns, the moon and the stars are drawn in game by SkySystem. Light comes from
above and all round (tops lit, bases in violet shadow) so it never fights a
moving sun. The clouds of a weather are marched once and coloured per hour.

  python paint_skies.py --sheet out.jpg [names...]     contact sheet of views
  python paint_skies.py --faces outdir [names...]      cube faces per sky

The skies of the mist and awe look (Dec 24) are named Mist<Sky>: they stand in for <Sky> while
that look is on (Theme.Sky.MistSkies). A sky without one keeps its picture; the clear nights only gain star dust.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path[:0] = [str(Path(__file__).resolve().parent), str(Path(__file__).resolve().parent / "skylab")]
from clouds import ceiling, layer, march  # noqa: E402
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


def mix(a, b, t):
    return a + (b - a) * t[..., None]


# Cloud structure per weather, far layers first; see Layer in skylab/clouds.c (km). The same
# shapes serve every time of day, so a change of hour is a pure change of colour and never
# moves a cloud. Haze: km over which a cloud fades into the horizon's haze (one number, or one per layer).
# Carve: 0..1 per layer, light from one side on it. Foot: height (radians) under which a carved cloud melts into the haze.
def giant(az, km, size, broad=1.0):
    """A lone tower with a high and a low shoulder and a trailing end: heaps for a layer, az in degrees; `broad` thickens it."""
    parts = ((0, 0, 8, 1.0), (13, 3, 8, 0.68), (-12, 2, 7, 0.55), (27, 5, 7, 0.36))
    turn = [np.radians(az + a * size) for a, *_ in parts]
    return [(float((km + far) * np.sin(t)), float(-(km + far) * np.cos(t)), r * size * broad, tall) for t, (_, far, r, tall) in zip(turn, parts)]


def bar(az, *parts):
    """A long low cloud: heaps for a layer, each part (degrees from az, km, radius, height)."""
    return [(float(km * np.sin(np.radians(az + a))), float(-km * np.cos(np.radians(az + a))), r, tall) for a, km, r, tall in parts]


WEATHER = {
    "Clear": dict(Seed=1, Clouds=[layer(1.3, 2.3, 0.5, 3.0, 1.1, seed=2, clear=9), layer(1.0, 5.6, 0.5, 8.0, 2.2, seed=5, clear=9)], Haze=30, Wisp=0.5),
    "Cloudy": dict(Seed=2, Clouds=[layer(1.0, 8.0, 0.72, 11, 2.8, seed=2, clear=8), layer(1.3, 2.3, 0.5, 3.4, 1.2, seed=12, clear=6)], Haze=32, Wisp=0.45),
    "Overcast": dict(Seed=3, Clouds=[layer(0.7, 2.6, 0.7, 4.0, 1.4, seed=13, clear=16, slope=1)], Haze=30, Sheet=dict(seed=0.31, size=0.62, relief=0.62)),
    "Rain": dict(Seed=4, Clouds=[layer(0.6, 1.8, 0.75, 4.0, 1.3, seed=6, clear=13, slope=1)], Haze=20,
                 Sheet=dict(seed=0.57, size=0.42, relief=0.75, rag=0.8, mass=0.25), Veils=1.0),
    # the storm's one thunderhead stands to the south-east, the rest of its bank stays low
    "Storm": dict(Seed=5, Clouds=[layer(0.9, 5.5, 0.75, 9, 2.6, seed=16, clear=17, slope=1),
                                  layer(0.9, 14, 1, 1, 5, detail=0.4, density=5, seed=4, anvil=1, heaps=[
                                      (19, 20, 6.5, 1.25), (14, 24, 5, 0.85), (24, 15, 5, 0.72), (9, 27, 5.5, 0.5), (28, 9, 6, 0.45), (1, 30, 7, 0.36)])],
                  Haze=45, Sheet=dict(seed=0.83, size=0.5, relief=1.0, rag=0.3, mass=1.0), Glow=0.45, Veils=0.5),
    "Fog": dict(Seed=6, Clouds=[layer(0.6, 3.6, 0.92, 3.2, 1.8, seed=17, clear=4, slope=1)], Haze=7, Wisp=0.35, Murk=0.5),
    # mist and awe: a few great soft masses high up, violet underneath, over a far bank
    # its evening: the same masses with less than half the cover, so open sky shows, and one lone giant left of the suns, which
    # sink behind a low cloud (before "MistClear": the first name that fits is used)
    "MistClearDusk": dict(Seed=1, Clouds=[layer(4.5, 8.5, 0.73, 9, 5, detail=0.25, density=1.6, seed=20, slope=0.6, clear=0, reach=60),
                                          layer(1.1, 7.5, 0.76, 13, 3.8, detail=0.4, density=6, seed=23, clear=11, slope=0.5),
                                          layer(0.9, 19, 1, 1, 6, detail=0.42, density=3, seed=4, heaps=giant(199, 42, 1.25, broad=1.2))],
                          Haze=(30, 30, 80), Carve=(0, 0, 0.6), Foot=0.125, Rim=0.85,
                          Lower=((44, 24, 1.6),), Gone=((80, 7.5, 7, 4.5),)),  # of two equal clouds the left one lower, and no round ball between them
    # its dawn: open sky and three lone giants a third of the sky apart, so a view holds one, the third far taller; small flat clouds between them
    "MistClearDawn": dict(Seed=1, Clouds=[layer(4.8, 7.5, 0.64, 8, 2.6, detail=0.7, density=5, seed=20, slope=0.5, clear=12, reach=60),
                                      layer(1.1, 4.0, 0.56, 9, 2.0, detail=0.5, density=8, seed=23, clear=24, slope=0.5),
                                      layer(0.9, 19, 1, 1, 6, detail=0.42, density=3, seed=4, heaps=giant(20, 42, 1.25) + giant(138, 48, 1.1)),
                                      layer(0.9, 29, 1, 1, 6, detail=0.42, density=3, seed=9, heaps=giant(262, 46, 1.4, broad=1.3)),
                                      layer(3.2, 5.4, 1, 1, 3.6, detail=0.45, density=4, seed=11,  # the suns rise out of this one
                                            heaps=bar(46, (0, 33, 8, 0.5), (13, 31, 7, 0.6), (27, 35, 6, 0.3), (-9, 37, 5, 0.2)))],
                      Haze=(40, 22, 80, 80, 40), Carve=(0, 0, 0.6, 0.6, 0), Foot=0.125, Wisp=0.3),
    # the clear day, as the owner approved it (Dec 24: "Beautiful")
    "MistClear": dict(Seed=1, Clouds=[layer(4.5, 8.5, 0.88, 9, 5, detail=0.25, density=1.6, seed=20, slope=0.6, clear=0, reach=60),
                                      layer(1.1, 7.5, 0.76, 13, 3.8, detail=0.4, density=6, seed=23, clear=11, slope=0.5)], Haze=30),
    # its storm: a low torn ceiling, one lone giant that looms in the dark, and a pale strip of open sky along the horizon
    "MistStorm": dict(Seed=5, Clouds=[layer(0.9, 5.5, 0.75, 9, 2.6, seed=16, clear=17, slope=1),
                                      layer(0.9, 25, 1, 1, 6, detail=0.42, density=3, seed=9, heaps=giant(110, 46, 1.7, broad=1.35))],
                      Haze=(45, 170), Carve=(0, 0.6), Foot=0.16, Brood=0.8, Sheet=dict(seed=0.83, size=0.5, relief=1.0, rag=0.3, mass=1.0), Glow=0.45),
    "MistCloudy": dict(Seed=2, Clouds=[layer(3.5, 6.5, 0.95, 8, 3.6, detail=0.35, density=2.0, seed=4, slope=0.4, clear=0, reach=60),
                                       layer(1.1, 8.0, 0.78, 13, 3.6, detail=0.30, density=8, seed=31, clear=10, slope=0.35)], Haze=30),
}
SAMPLES = 2  # rays per pixel along each side
FINE = 2.5  # march steps against the C code's plain step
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
    "StormDawn": "16122A 2A2244 A08648 0E0C1E 2C2648 5E5880 3A3848 A88C48",
    "StormDay": "141026 241C40 3A3058 0C0A1C 2A2248 5A5080 2E2648",
    "StormDusk": "2E1E40 4E264E 982C40 2A1A36 4A2850 9A4256 5A2E48 B23844",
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
# The mist and awe look: muted blue high up, violet undersides, cream only where the light falls.
# No painted colour near white: the sun must stay the brightest thing in the sky.
MIST_COLOURS = {
    "MistClearDawn": "6F75A8 AC9AC0 F4D2B8 75689C C6A4BC FBDCC0 DDBEC6",
    "MistClearDay": "7288AE A8AAC8 EADCD4 7A6FA4 C2B4CC FAEBD8 DACEDA",
    "MistClearDusk": "3A688D 9B96B1 FAC486 4D7396 88A3BF FADD9F FAB689",
    "MistCloudyDawn": "7072A0 A294BA EACBBC 685C90 B296B8 F6D6C0 D2B6C4",
    "MistCloudyDay": "7488AA A0A0C0 E0D4D2 6C6298 B2A5C4 F4E5D4 CCC0D2",
    "MistCloudyDusk": "356384 8B8FB3 FAB984 456C89 7F9CB8 FAD296 E7AB86",
    # the storm in cold slate, for the sea above all (Dec 24): no lilac in a gale
    "MistStormDawn": "3A3F4A 5A5E68 8E8A88 2D323C 4C525E 8A8A90 74767E",
    "MistStormDay": "353B46 4E5661 737B85 2A303A 454D58 767F8A 626B76",
    "MistStormDusk": "31353F 4C4F5B 86797A 272B35 434754 807A82 635F69",
}
# An evening has a sun side: the colours above are painted round the suns, these on the side away from them.
# Az: degrees of the painting (from its own north, turning right) where the suns go down; SkySystem turns the
# painting so that this point stays under the red sun (Theme.Sky.MistSkies.<Sky>.SunAt). Wide: degrees over which
# the warm side runs out.
SUNSET = {
    "MistClearDusk": dict(Az=264, Wide=70, Away="3A688D 8A99B6 C3C6D5 486E96 7F9EBC A7C3DA C9B3C4"),
    "MistCloudyDusk": dict(Az=222, Wide=70, Away="356384 7D8FB1 B2BBCE 426A89 7595B3 9EBAD3 88A6C3"),
}
# Where the suns come up in a dawn painting, kept there the same way: beside the first giant, or the tall one hid them for minutes.
SUNRISE = {"MistClearDawn": 51}
# A gale carries one slanting veil of rain; SkySystem keeps it on one side of the wind (Theme.Sky.MistSkies.<Sky>.RainAt).
SHAFT = dict(Az=290, Wide=100, Lean=0.6, Top=30, Share=0.95)
# The pale strip of sky under a mist storm's ceiling, on the rain's side and round the rest of the horizon: the rain, the
# mountains and the towers stand dark against it.
STRIP = {"MistStormDawn": ("#B4ACA4", "#94969C"), "MistStormDay": ("#A2ABB2", "#868F98"), "MistStormDusk": ("#957782", "#7C7682")}
# Opposite the suns: a pale pink band low over the horizon (At, Width: radians up; Tops: its share on the cloud tops there).
PINK = dict(Colour="#F2D0DA", At=0.17, Width=0.085, Share=0.75, Tops=0.35)
# A giant beside the sunset: the rose where its lit side turns into the shadow, and the peach at its rim.
RIM = ("#D79AA6", "#F6BE98")
# the clear nights keep their colours and their clouds; star dust is all that is new in them
MIST_COLOURS.update(MistClearNight=COLOURS["ClearNight"], MistFullMoon=COLOURS["FullMoon"])
COLOURS.update(MIST_COLOURS)
EVENT_WEATHER = {"BlueHour": "Clear", "FullMoon": "Clear", "Lightning": "Storm", "MistClearNight": "Clear", "MistFullMoon": "Clear",
                 "MistStormDawn": "MistStorm", "MistStormDay": "MistStorm", "MistStormDusk": "MistStorm"}
TIMES = ("Dawn", "Day", "Dusk", "Night")
# Star dust in the pale band: grains far too fine for StarSky's own stars, painted behind the clouds.
# Tries: directions thrown over the whole ball; how pale the band is there decides which stay.
DUST = {"MistClearNight": dict(Tries=1_500_000, Light=135.0), "MistFullMoon": dict(Tries=800_000, Light=115.0)}
PAD = 64  # pixels a sunset's faces are painted past their edges
DUST_SIZE = 0.055  # degrees: the soft radius of a grain
DUST_COLOURS = ("#FFF4E6", "#E4E6FF", "#CFC4FF", "#FFDCC8")


def build_skies():
    skies = {}
    for name, cols in COLOURS.items():
        c = cols.split()
        weather = EVENT_WEATHER.get(name) or next(w for w in WEATHER if name.startswith(w))
        look = dict(WEATHER[weather], Weather=weather, Haze_km=WEATHER[weather]["Haze"], Sky=c[0:3], Cloud=c[3:6], Haze=c[6])
        if len(c) > 7:
            look["Band"] = c[7]
        if name.removeprefix("Mist") in ("ClearNight", "FullMoon", "FogNight"):
            look["Nebula"] = 0.5 if name != "FogNight" else 0.0
            look["Wisp"] = 0.3
        if name in SUNSET:
            look["Sunset"] = SUNSET[name]
        if name.startswith("MistStorm"):
            look["Shaft"] = SHAFT
            look["Strip"] = STRIP[name]
        if name in DUST:
            look["Dust"] = DUST[name]
        skies[name] = look
    return skies


SKIES = build_skies()


def colours(look, az):
    """The seven colours of a sky, each one colour or, with a sunset, one per pixel."""
    near = [rgb(c) for c in (*look["Sky"], *look["Cloud"], look["Haze"])]
    if not look.get("Sunset"):
        return near, None
    s = look["Sunset"]
    turn = (np.degrees(az) - s["Az"] + 180) % 360 - 180
    # warm round the suns, with a floor and a slope of zero opposite them, so no line shows there
    warm = np.exp(-(1 - np.cos(np.radians(turn))) / (1 - np.cos(np.radians(s["Wide"]))))
    return [mix(rgb(a), n, warm) for a, n in zip(s["Away"].split(), near)], warm


def filled(m, pixel):
    """The maps with the distance carried a little past the cloud's edge: open sky counts as 0 km and turned every rim to the dark."""
    a, km = m[..., 0], m[..., 3]
    top = max(float(km.max()), 1e-3)
    k = max(1, round(float(np.radians(0.5) / pixel)))  # half a degree, in pixels

    def soft(x):
        for axis in (0, 1):
            run = np.cumsum(np.pad(x.astype(np.float64), [(k + 1, k) if i == axis else (0, 0) for i in (0, 1)], mode="edge"), axis)
            n = x.shape[axis]
            x = (np.take(run, np.arange(n) + 2 * k + 1, axis) - np.take(run, np.arange(n), axis)) / (2 * k + 1)
        return x

    out = m.copy()
    near = soft(km * a) / np.maximum(soft(a), 1e-4)
    out[..., 3] = np.where(a > 0.6, km, np.where(near > 1, near, top))
    return out


def blurred(x, k):
    """A soft blur of k pixels: three runs of a plain mean along each axis."""
    n = max(1, round(k))
    for axis in (0, 1) * 3:
        size = x.shape[axis]
        run = np.cumsum(np.pad(x.astype(np.float64), [(n + 1, n) if i == axis else (0, 0) for i in (0, 1)], mode="edge"), axis)
        x = (np.take(run, np.arange(size) + 2 * n + 1, axis) - np.take(run, np.arange(size), axis)) / (2 * n + 1)
    return x.astype(np.float32)


def billows(m, pixel):
    """0..1, half on an even face: what bulges towards us is light, folds are dark. Gives a face that the light meets squarely its round shapes back."""
    km, a = m[..., 3], np.clip(m[..., 0], 0, 1)
    out = 0
    for size, share in ((1.1, 0.6), (0.4, 0.4)):  # degrees
        k = float(np.radians(size) / pixel)
        blur = lambda x: blurred(x, k)
        behind = blur(km * a) / np.maximum(blur(a), 0.05) - km
        spread = np.sqrt(blur(behind ** 2 * a) / np.maximum(blur(a), 0.05)) + 0.12  # by what the cloud does there: far folds count as much as near ones
        out = out + share * np.clip(behind / spread, -1.6, 1.6) / 3.2
    return 0.5 + out


def sunlit(d, m, sun, full=0.7):
    """How far the cloud's face is turned to a low sun, 0..1, from the marched distances."""
    at = d * m[..., 3:4]
    across, down = np.gradient(at, axis=1), np.gradient(at, axis=0)
    face = np.cross(across, down)
    face *= np.where((face * d).sum(-1, keepdims=True) > 0, -1, 1)  # towards the camera
    face /= np.linalg.norm(face, axis=-1, keepdims=True) + 1e-9
    k = float(0.6 / np.degrees(np.linalg.norm(d[0, 1] - d[0, 0])))  # 0.6 degrees, in pixels
    soft = Image.fromarray(np.round((face + 1) * 127.5).astype(np.uint8)).filter(ImageFilter.GaussianBlur(k))
    face = np.asarray(soft, np.float32) / 127.5 - 1
    return smooth(0.0, full, (face * sun).sum(-1))


def sky_gradient(el, d, tones, grid):
    z, m, h = tones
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


_marched = {}


def lowered(d, spots):
    """Directions through which the clouds round an azimuth look lower: (degrees, half width, times) each; no cloud is cut."""
    az = np.degrees(np.arctan2(d[..., 0], -d[..., 2]))
    el = np.arcsin(np.clip(d[..., 1], -1, 1))
    times = np.ones_like(el)
    for middle, half, k in spots:
        times += (k - 1) * np.exp(-(((az - middle + 180) % 360 - 180) / half) ** 2)
    up = np.maximum(el - HORIZON, 0)
    up = HORIZON + up * (1 + (times - 1) * smooth(0.55, 0.2, up)) + np.minimum(el - HORIZON, 0)
    flat = np.cos(up) / np.maximum(np.cos(el), 1e-4)
    return np.stack((d[..., 0] * flat, np.sin(up), d[..., 2] * flat), -1).astype(np.float32)


def cloud_maps(d, weather):
    """The weather's layers as (alpha, light, height, km) maps for these directions; kept for the other hours."""
    key = (weather, d.shape, float(d[0, 0, 0]), float(d[0, 0, 1]), float(d[-1, -1, 2]))
    if key not in _marched:
        h, w = d.shape[:2]
        k = SAMPLES
        if WEATHER[weather].get("Lower"):
            d = lowered(d, WEATHER[weather]["Lower"])
        dx, dy = np.gradient(d, axis=1), np.gradient(d, axis=0)
        gone = None
        for az, el, wide, high in WEATHER[weather].get("Gone", ()):  # a cloud taken out: degrees, and half its size
            off = (np.degrees(np.arctan2(d[..., 0], -d[..., 2])) - az + 180) % 360 - 180
            hole = np.exp(-((off / wide) ** 2 + ((np.degrees(np.arcsin(np.clip(d[..., 1], -1, 1))) - el) / high) ** 2) ** 2)
            gone = (1 if gone is None else gone) * (1 - hole).astype(np.float32)
        maps = []
        for spec in WEATHER[weather]["Clouds"]:
            total = np.zeros((h, w, 4), np.float32)
            for i in range(k):
                for j in range(k):
                    m = march(d + dx * ((i + 0.5) / k - 0.5) + dy * ((j + 0.5) / k - 0.5), spec, quality=FINE)
                    if gone is not None:
                        m[..., 0] *= gone
                    total[..., 0] += m[..., 0]
                    total[..., 1:] += m[..., 1:] * m[..., :1]
            a = total[..., :1]
            maps.append(np.concatenate((a / k ** 2, total[..., 1:] / np.maximum(a, 1e-4)), -1))
        _marched[key] = maps
    return _marched[key]


def cloud_colour(m, shadow, body, lit, air, reach):
    """Light on the cloud as three painted tones, violet below and warm on top, fading into the haze with distance."""
    light = m[..., 1] * (0.55 + 0.45 * smooth(0.0, 0.5, m[..., 2]))
    col = mix(shadow, body, smooth(0.10, 0.58, light))
    col = mix(col, lit, smooth(0.52, 0.90, light))
    return mix(col, air, 1 - np.exp(-(m[..., 3] / reach) ** 1.3))


def rain_shaft(az, el, look, grids):
    """One slanting veil of rain (Az, Wide in degrees; Lean: how far it leans per degree of height): it starts unevenly inside the
    cloud, frays at its sides into single strands and fades at the foot into the haze."""
    s = look["Shaft"]
    height = np.degrees(el)
    # the drops fall straight out of the cloud and are blown further aside the lower they get
    across = (np.degrees(az) - s["Az"] + 180) % 360 - 180 - s["Lean"] * s["Top"] * (1 - np.exp(-np.clip(height, -5, 60) / s["Top"] * 1.6))

    def strands(freq, k, tall):  # noise drawn out along the fall of the rain
        return fbm(np.stack((across, height * tall, np.zeros_like(el)), -1).astype(np.float32), freq, grids[k], 3)

    half = s["Wide"] / 2
    veil = np.exp(-np.abs(across / half) ** 2)
    fine = smooth(0.28, 0.72, strands(0.4, 2, 0.03)) * 0.55 + smooth(0.25, 0.75, strands(0.16, 3, 0.04)) * 0.45
    fine = fine * (0.12 + 0.88 * smooth(0.36, 0.64, strands(0.075, 5, 0.012)))  # heavy showers with thin gaps between them
    fine = fine * (0.45 + 0.75 * smooth(0.3, 0.7, strands(0.025, 1, 0.01)))  # and one side of the veil heavier than the other: even strokes looked combed
    falling = veil * (0.35 + 0.65 * fine) * (0.4 + 0.6 * smooth(0.1, 0.55, veil * (0.5 + fine)))  # thinner and in single strands at its sides
    start = s["Top"] * (0.62 + 0.45 * strands(0.09, 4, 0.05)) + (strands(0.15, 1, 1.0) - 0.5) * 14  # every strand begins at its own height
    return falling * smooth(start * 1.25, start * 0.45, height) * smooth(-1, 1.5, height) * s["Share"]


def nebula(d, look, grids):
    """How pale the band of the night is here, 0..1."""
    across = d[..., 0] * 0.5 + d[..., 1] * 0.8 - d[..., 2] * 0.33 + (fbm(d, 1.6, grids[1], 4) - 0.5) * 0.22
    band = np.exp(-(across ** 2) / 0.022)
    cloudy = fbm(d, 3.4, grids[1], 6)
    lane = smooth(0.44, 0.62, fbm(d + 3.7, 4.2, grids[2], 6)) * np.exp(-(across ** 2) / 0.006)  # dark dust down the middle
    return smooth(0.25, 0.8, cloudy) * band * (1 - 0.75 * lane) * look["Nebula"]


_grains = {}


def grains(look, grids):
    """The dust as (direction, light rgb): the same grains for every face, so none is cut at an edge."""
    key = (look["Seed"], look["Dust"]["Tries"])
    if key not in _grains:
        rng = np.random.default_rng(29)
        v = rng.normal(size=(look["Dust"]["Tries"], 3)).astype(np.float32)
        v[:, 1] = np.abs(v[:, 1])
        v /= np.linalg.norm(v, axis=1, keepdims=True)
        pale = nebula(v, look, grids) / look["Nebula"]
        stay = rng.random(len(v)) < 0.0025 + 0.34 * np.clip(pale, 0, 1) ** 2.2
        v = v[stay]
        light = (0.13 + 0.87 * rng.random(len(v)) ** 8)[:, None]  # very many faint ones, few bright
        tint = np.stack([rgb(c) for c in DUST_COLOURS])[rng.integers(0, len(DUST_COLOURS), len(v))] / 255
        _grains[key] = v, (light * tint * look["Dust"]["Light"]).astype(np.float32)
    return _grains[key]


def dust(d, look, grids):
    """The grains drawn as soft points into this flat picture (a cube face or a camera view)."""
    h, w = d.shape[:2]
    v, light = grains(look, grids)
    # the picture's own axes from its corners: a pixel's direction is mid + x right + y down
    mid = d[0, 0] + d[0, -1] + d[-1, 0] + d[-1, -1]
    mid /= np.linalg.norm(mid)
    flat = d / (d @ mid)[..., None]
    right, down = (flat[0, -1] - flat[0, 0]) / (w - 1), (flat[-1, 0] - flat[0, 0]) / (h - 1)
    z = v @ mid
    ahead = z > 0.2
    v, light = v[ahead] / z[ahead, None] - flat[0, 0], light[ahead]
    x, y = v @ right / (right @ right), v @ down / (down @ down)
    sigma = max(np.radians(DUST_SIZE) / np.linalg.norm(right), 0.5)
    out = np.zeros((h + 8, w + 8, 3), np.float32)
    inside = (x > -3) & (x < w + 2) & (y > -3) & (y < h + 2)
    x, y, light = x[inside] + 4, y[inside] + 4, light[inside]
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    for ox in range(-1, 3):
        for oy in range(-1, 3):
            g = np.exp(-((ix + ox - x) ** 2 + (iy + oy - y) ** 2) / (2 * sigma * sigma))
            px, py = np.clip(ix + ox, 0, w + 7), np.clip(iy + oy, 0, h + 7)
            np.add.at(out, (py, px), light * g[:, None])
    return out[4:-4, 4:-4]


def paint(d, look):
    d = d.astype(np.float32)
    grids = [lattice(look["Seed"] * 7 + k) for k in range(6)]
    az = np.arctan2(d[..., 0], -d[..., 2])
    el = np.arcsin(np.clip(d[..., 1], -1, 1)) - HORIZON
    tones, warm = colours(look, az)
    shadow, body, lit, haze = tones[3:]
    img = sky_gradient(el, d, tones[:3], grids[0])

    if look.get("Nebula"):
        neb = nebula(d, look, grids)
        img = img + neb[..., None] * rgb("#5A48A8") * 0.62 + (neb ** 2)[..., None] * rgb("#B088C8") * 0.75

    if look.get("Sheet"):
        c = ceiling(d, **look["Sheet"])
        ceil = mix(mix(shadow, body, smooth(0.12, 0.55, c[..., 0])), lit, smooth(0.5, 0.95, c[..., 0]) * look.get("Glow", 0.8))
        img = mix(ceil, haze, 1 - np.exp(-(c[..., 1] / 13) ** 1.4))

    if look.get("Band"):
        img = mix(img, rgb(look["Band"]), np.exp(-np.maximum(el, 0) / 0.05) * 0.9)

    if look.get("Wisp"):
        w = wisps(d, grids[3]) * look["Wisp"]
        img = mix(img, mix(body, lit, smooth(0.2, 0.9, w)), w)

    if look.get("Dust"):
        img = img + dust(d, look, grids) * smooth(0.03, 0.22, el)[..., None]

    strip = None
    if look.get("Strip"):
        side = smooth(-0.5, 0.9, np.cos(az - np.radians(look["Shaft"]["Az"])))
        strip = mix(rgb(look["Strip"][1]), rgb(look["Strip"][0]), side)
        ragged = el + (fbm(d, 3.0, grids[4], 4) - 0.5) * 0.09  # its upper edge is the torn rim of the ceiling
        img = mix(img, strip, smooth(0.24 + 0.08 * side, 0.04, ragged) * (0.7 + 0.25 * side))

    # violet haze on the horizon, behind the clouds
    img = mix(img, haze, np.exp(-np.maximum(el, 0) / 0.09) * (0.2 if look.get("Band") or strip is not None else 0.75))

    if warm is not None:
        pink = np.exp(-(((el - PINK["At"]) / PINK["Width"]) ** 2)) * PINK["Share"] * (1 - warm)
        img = mix(img, rgb(PINK["Colour"]), pink)

    air = (img + haze) / 2  # what distance fades to: half haze, half the sky just there, so the far bank melts away
    foot = look.get("Foot", 0)
    for i, m in enumerate(cloud_maps(d, look["Weather"])):
        if warm is None:
            tops = lit
        else:  # only what faces the suns is warm, the other tops keep the body's tone, a little lighter
            a = np.radians(look["Sunset"]["Az"])
            facing = np.maximum(sunlit(d, m, np.array((np.sin(a), 0.12, -np.cos(a)), np.float32)), 0.8 * smooth(0.75, 0.1, m[..., 0]) * warm)
            # far from the suns only a breath of it, and none on the flat clouds overhead, where it lay in yellow spots
            facing = facing * (0.35 + 0.65 * warm) * smooth(0.55, 0.15, el)
            glow = lit * 0.3 + rgb(look["Cloud"][2]) * 0.7  # an edge that sees the suns is warm all round the sky
            cool = mix(body * 0.75 + lit * 0.25, rgb(PINK["Colour"]), PINK["Tops"] * (1 - warm))
            tops = mix(cool, glow, facing)
        carve = look["Carve"][i] if look.get("Carve") else 0
        if carve:  # a giant so far off is lit flat by the march: light from above and one side gives it round billows
            side = np.stack((d[..., 2], np.zeros_like(el), -d[..., 0]), -1)
            side /= np.linalg.norm(side, axis=-1, keepdims=True) + 1e-6
            key = side * 0.62 + np.array((0, 0.80, 0), np.float32) - d * 0.40
            m = m.copy()
            pixel = float(np.linalg.norm(d[0, 1] - d[0, 0]))
            brood = bool(look.get("Brood"))
            lit_side = sunlit(d, filled(m, pixel), key, 1.15 if brood else 0.7)
            if brood:  # in the dark its whole flank had one flat grey (critic, Dec 24)
                lit_side = np.clip(lit_side * 0.55 + 0.9 * (billows(filled(m, pixel), pixel) - 0.5) + 0.22, 0, 1)
            lit_side = np.maximum(lit_side, 0.85 * smooth(0.45, 0.95, m[..., 2]))  # the crown stands above all shade
            m[..., 1] *= 1 - carve + carve * 1.15 * lit_side
        if carve and look.get("Brood"):  # no sun is out: the giant is a dark mass, only its crown catches the light
            crown = smooth(0.6, 0.98, m[..., 2])
            dark = tops + (shadow * 0.7 + body * 0.3 - tops) * look["Brood"]
            tops = mix(dark, lit, crown)
        reach = look["Haze_km"]
        col = cloud_colour(m, shadow, body, tops, air, reach[i] if isinstance(reach, tuple) else reach)
        there = m[..., 0]
        if carve and warm is not None:  # the low sun beside a giant sets its flank and crown aglow, peach at the rim and rose before the shadow
            turn = (np.degrees(az) - look["Sunset"]["Az"] + 180) % 360 - 180
            aside = np.stack((-d[..., 2], np.zeros_like(el), d[..., 0]), -1)
            aside /= np.linalg.norm(aside, axis=-1, keepdims=True) + 1e-6
            towards = aside * np.where(turn < 0, 1, -1)[..., None] * 0.80 + np.array((0, 0.55, 0), np.float32) - d * 0.32
            glowing = sunlit(d, filled(m, float(np.linalg.norm(d[0, 1] - d[0, 0]))), towards) ** 0.8 * (0.35 + 0.65 * smooth(0.1, 0.65, m[..., 2]))
            glowing = glowing * smooth(110, 30, np.abs(turn))
            edge = mix(rgb(RIM[0]), rgb(RIM[1]), smooth(0.35, 0.85, glowing))
            col = mix(col, edge, glowing * look.get("Rim", 0))
        if foot and carve:  # the foot of a giant melts away into the haze, or it floats over the land like a raft
            there = there * smooth(0.012, foot, el)
            col = mix(col, air, 0.6 * smooth(foot * 1.7, foot * 0.4, el))
        img = mix(img, col, there)

    if look.get("Veils"):
        lean = az + el * 0.5  # rain hangs in slanted curtains under the ceiling
        ring = np.stack((np.cos(lean), np.zeros_like(el), np.sin(lean)), -1)
        v = smooth(0.40, 0.92, fbm(ring, 5.0, grids[4], 3)) * smooth(0.0, 0.03, el) * smooth(0.34, 0.06, el)
        img = mix(img, shadow * 0.7 + haze * 0.3, v * look["Veils"] * 0.75)

    if look.get("Shaft"):
        img = mix(img, mix(shadow, haze, 0.35 + 0.4 * smooth(0.12, 0.0, el)), rain_shaft(az, el, look, grids))

    if look.get("Murk"):
        m = look["Murk"] * (0.55 + 0.45 * smooth(0.6, 0.0, el))
        img = mix(img, haze, m * np.ones_like(el))

    # below the horizon: the cloud sea sinks into haze (the land hides it anyway)
    img = mix(img, haze * 0.92, smooth(0.0, -0.12, el))
    return np.clip(img, 0, 255)


def to_image(a):
    grain = np.random.default_rng(1).random(a.shape[:2], np.float32)[..., None]  # dithered, or the long gradients show bands
    return Image.fromarray(np.clip(a + grain, 0, 255).astype(np.uint8))


def main():
    args = sys.argv[1:]
    mode, target = args[0], args[1]
    names = args[2:] or list(SKIES)
    if mode == "--sheet":
        w, h, cols = 480, 270, 4
        rows = (len(names) + cols - 1) // cols
        sheet_img = Image.new("RGB", (cols * w, rows * h))
        for i, name in enumerate(names):
            tile = to_image(paint(view_dirs(w, h, 20, 20, fov=80), SKIES[name]))
            ImageDraw.Draw(tile).text((8, 6), name, fill=(255, 255, 255))
            sheet_img.paste(tile, ((i % cols) * w, (i // cols) * h))
        sheet_img.save(target, quality=90)
    else:
        out = Path(target)
        out.mkdir(parents=True, exist_ok=True)
        for name in names:
            for face in ("lf", "bk", "rt", "ft", "up"):
                look = SKIES[name]
                if look.get("Sunset") or look.get("Carve"):  # its light is smoothed over neighbours: paint past the edges, or the faces part there
                    picture = paint(face_dirs(face, pad=PAD), look)[PAD:-PAD, PAD:-PAD]
                else:
                    picture = paint(face_dirs(face), look)
                to_image(picture).save(out / f"{name}-{face}.png")


if __name__ == "__main__":
    main()
