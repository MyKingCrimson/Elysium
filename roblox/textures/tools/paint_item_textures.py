"""Paints the shared item materials of the Elysium Game design system.

Purpose: one tiling PBR set (Color, Normal, Roughness; metals share one Metalness map) per material
family in design-system/2-textures.md, used by every item model through the
ItemMaterials module. Dependencies: numpy, Pillow.
Usage: python paint_item_textures.py <out-dir> [family ...]
"""
from __future__ import annotations

import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 512  # "small props: 256 or 512" (2-textures.md, Technical standard)
NORMAL_STRENGTH = 4.0  # "normal maps are gentle"
RAMP_LOW = np.array([0x14, 0x11, 0x0F]) / 255  # token bg
RAMP_HIGH = np.array([0xE9, 0xE3, 0xD9]) / 255  # token ink


def hex_rgb(code: str) -> np.ndarray:
    code = code.lstrip("#")
    return np.array([int(code[i : i + 2], 16) for i in (0, 2, 4)]) / 255


ALARM_DULL = hex_rgb("#7A4A26")  # rust: towards alarm, dull
VERDIGRIS = hex_rgb("#7FB09A")
WINE = hex_rgb("#5E1F1F")
GOLD = hex_rgb("#C2A059")
TIDE = hex_rgb("#8FB0D6")


def unit(a: np.ndarray) -> np.ndarray:
    lo, hi = a.min(), a.max()
    return (a - lo) / (hi - lo + 1e-9)


def noise(rng: np.random.Generator, beta: float, stretch: tuple[float, float] = (1, 1), cut: float = 0) -> np.ndarray:
    """Tiling fractal noise in 0..1. stretch > 1 on an axis draws the grain out
    along it; cut removes the lowest frequencies so no blotch can be counted."""
    fy = np.fft.fftfreq(SIZE)[:, None] * SIZE * stretch[0]
    fx = np.fft.fftfreq(SIZE)[None, :] * SIZE * stretch[1]
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1
    spectrum = np.fft.fft2(rng.standard_normal((SIZE, SIZE))) / f**beta
    spectrum[f < cut] = 0
    spectrum[0, 0] = 0
    return unit(np.real(np.fft.ifft2(spectrum)))


def dimples(rng: np.random.Generator, count: int, radius: float) -> np.ndarray:
    """Tiling hammer marks: 1 at the centre of a mark, 0 on untouched metal."""
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    out = np.zeros((SIZE, SIZE))
    for cx, cy, r in zip(rng.random(count), rng.random(count), radius * (0.6 + 0.8 * rng.random(count))):
        dx = np.abs(xx - cx)
        dy = np.abs(yy - cy)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        out = np.maximum(out, np.clip(1 - d / r, 0, 1) ** 1.5)
    return out


def weave(threads: int) -> np.ndarray:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE * threads * 2 * np.pi
    over = (np.sin(xx / 2) * np.sin(yy / 2)) > 0
    return unit(np.where(over, np.abs(np.sin(xx)), np.abs(np.sin(yy))))


def planes(rng: np.random.Generator, cells: int) -> np.ndarray:
    """Tiling fracture faces: flat facets with a random level each."""
    pts = rng.random((cells, 2))
    level = rng.random(cells)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    best = np.full((SIZE, SIZE), 9.0)
    out = np.zeros((SIZE, SIZE))
    for (cx, cy), lv in zip(pts, level):
        dx = np.abs(xx - cx)
        dy = np.abs(yy - cy)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        out = np.where(d < best, lv, out)
        best = np.minimum(best, d)
    return out


@dataclass
class Painted:
    height: np.ndarray  # 0..1, drives the normal map and crease darkening
    value: np.ndarray  # 0..1 position on the neutral ramp
    tint: np.ndarray  # material colour (3,) or per pixel (H, W, 3)
    tint_amount: np.ndarray | float  # 0 = pure ramp
    roughness: np.ndarray
    metal: bool = False
    stains: list[tuple[np.ndarray, np.ndarray]] = field(default_factory=list)  # (mask 0..1, colour)


def forged(rng, value, tint, tint_amount, rough, tell=None, tell_color=None, hammer=0.5, brushed=0.3, tell_rough=0.9):
    """Worked metal: hammer marks (medium), drawn file lines (fine), slow
    variation in tone (broad). The tell sits in the hollows."""
    marks = dimples(rng, 260, 0.035)
    lines = noise(rng, 1.2, stretch=(14, 1), cut=3)
    broad = noise(rng, 2.2, cut=2)
    height = unit(1 - hammer * marks + brushed * 0.08 * lines + 0.15 * broad)
    v = value + 0.07 * (broad - 0.5) + 0.05 * (lines - 0.5) * brushed + 0.06 * (height - 0.5)
    r = rough + 0.12 * (0.5 - height) + 0.06 * (lines - 0.5)
    stains = []
    if tell is not None:
        # irregular patches that favour the hollows, soft-edged and never opaque
        patch = noise(rng, 2.0, cut=2) * 0.75 + 0.25 * noise(rng, 1.0, cut=12) + 0.25 * (0.5 - height)
        mask = np.clip((patch - (0.78 - 0.2 * tell)) * 5, 0, 1) * 0.7
        stains.append((mask, tell_color))
        r = r + (tell_rough - rough) * mask
    return Painted(height, v, tint, tint_amount, r, metal=True, stains=stains)


def paint_iron(rng):
    return forged(rng, 0.36, hex_rgb("#5F5C59"), 0.5, 0.6, tell=0.9, tell_color=ALARM_DULL, hammer=0.7)


def paint_steel(rng):
    return forged(rng, 0.62, hex_rgb("#9A9DA1"), 0.45, 0.35, hammer=0.08, brushed=0.6)


def paint_copper(rng):
    return forged(rng, 0.46, hex_rgb("#A8663C"), 0.8, 0.45, tell=1.0, tell_color=VERDIGRIS * 0.75, hammer=0.6)


def paint_silver(rng):
    return forged(rng, 0.8, hex_rgb("#C9CDD2"), 0.5, 0.3, tell=0.6, tell_color=RAMP_LOW * 2.2, hammer=0.3, brushed=0.6)


def paint_gold(rng):
    return forged(rng, 0.56, GOLD * 0.92, 0.9, 0.3, tell=0.5, tell_color=GOLD * 0.5, hammer=0.4, brushed=0.4)


def paint_crimson_steel(rng):
    p = forged(rng, 0.5, hex_rgb("#86888C"), 0.45, 0.35, hammer=0.2, brushed=1.0)
    depth = noise(rng, 2.2, cut=1.5) * 0.7 + 0.3 * noise(rng, 1.2, stretch=(14, 1), cut=3)
    p.stains.append((np.clip((depth - 0.4) * 1.4, 0, 0.5), WINE * 1.2))  # stained from within, not painted
    return p


def paint_timber(rng):
    grain = noise(rng, 1.6, stretch=(1, 22), cut=2)
    fine = noise(rng, 0.8, stretch=(1, 40), cut=6)
    broad = noise(rng, 2.4, cut=1.5)
    height = unit(0.7 * grain + 0.3 * fine)
    v = 0.40 + 0.16 * (grain - 0.5) + 0.06 * (broad - 0.5) + 0.05 * (fine - 0.5)
    return Painted(height, v, hex_rgb("#6E5C4A"), 0.6, 0.85 + 0.08 * (0.5 - height))


def paint_leather(rng):
    fold = np.abs(noise(rng, 1.9, cut=2) - 0.5) * 2  # 0 along the fold lines
    crease = np.exp(-fold * 40)  # thin, sparse creases
    pebble = noise(rng, 0.6, cut=24)
    broad = noise(rng, 2.3, cut=1.5)
    height = unit(1 - 0.35 * crease + 0.3 * pebble)
    v = 0.30 - 0.12 * crease + 0.05 * (pebble - 0.5) + 0.08 * (broad - 0.5)
    rough = 0.72 - 0.2 * np.clip(broad - 0.45, 0, 1) * 2 + 0.15 * crease  # polished where handled
    return Painted(height, v, hex_rgb("#5A3A28"), 0.75, rough)


def paint_cloth(rng):
    w = weave(64)
    slub = noise(rng, 1.4, stretch=(1, 10), cut=3)
    broad = noise(rng, 2.3, cut=1.5)
    height = unit(w + 0.35 * slub)
    # Pale and neutral: the dye comes from the part's colour (madder, woad, weld, walnut).
    v = 0.86 + 0.10 * (height - 0.6) + 0.06 * (broad - 0.5)
    return Painted(height, v, hex_rgb("#D9CFBD"), 0.4, 0.9 + 0.05 * (0.5 - height))


def paint_rock(rng):
    faces = planes(rng, 70)
    grit = noise(rng, 1.0, cut=10)
    broad = noise(rng, 2.2, cut=1.5)
    height = unit(faces + 0.25 * grit)
    v = 0.24 + 0.10 * (faces - 0.5) + 0.05 * (grit - 0.5) + 0.05 * (broad - 0.5)
    return Painted(height, v, hex_rgb("#4A423A"), 0.5, 0.9 + 0.05 * (0.5 - grit))


def paint_coal(rng):
    faces = planes(rng, 110)
    grit = noise(rng, 1.0, cut=12)
    height = unit(faces + 0.15 * grit)
    v = 0.10 + 0.06 * (faces - 0.5) + 0.03 * (grit - 0.5)
    sheen = np.clip(faces - 0.75, 0, 1) * 4  # soft sheen on fracture faces only
    return Painted(height, v, hex_rgb("#2A2019"), 0.7, 0.95 - 0.4 * sheen)


def paint_bone(rng):
    grain = noise(rng, 1.5, stretch=(1, 12), cut=2)
    pits = noise(rng, 0.7, cut=20)
    height = unit(0.6 * grain + 0.4 * pits)
    v = 0.84 + 0.08 * (height - 0.5)
    hollows = np.clip((0.45 - height) * 3, 0, 1)
    return Painted(height, v, hex_rgb("#E2D6BC"), 0.6, 0.55 + 0.1 * hollows, stains=[(hollows * 0.6, hex_rgb("#B89C62"))])


def paint_metal(rng):
    # Pale and neutral: forged items take their metal from a colour tint, so one
    # mesh and one map set serve every metal a smith can work.
    return forged(rng, 0.86, hex_rgb("#DEDCD8"), 0.3, 0.38, hammer=0.25, brushed=0.6)


def paint_lead(rng):
    # soft: dents and scratches stay bright
    p = forged(rng, 0.62, hex_rgb("#9AA3AD"), 0.55, 0.7, hammer=0.5, brushed=0.2)
    scratch = np.clip((noise(rng, 0.9, stretch=(1, 30), cut=8) - 0.72) * 6, 0, 1)
    p.stains.append((scratch * 0.6, RAMP_HIGH))
    p.roughness = p.roughness - 0.3 * scratch
    return p


def paint_cold_iron(rng):
    # never rusts; a frost-like bloom on the surface
    p = forged(rng, 0.30, hex_rgb("#4C5560"), 0.6, 0.5, hammer=0.6)
    bloom = np.clip((noise(rng, 1.6, cut=3) - 0.55) * 3, 0, 1) * noise(rng, 0.6, cut=25)
    p.stains.append((bloom * 0.5, hex_rgb("#C9D6E2")))
    return p


def paint_platinum(rng):
    return forged(rng, 0.76, hex_rgb("#CFCBC2"), 0.5, 0.25, hammer=0.1, brushed=0.5)


def paint_electrum(rng):
    # pale straw between silver and gold, greenish in the hollows
    return forged(rng, 0.68, hex_rgb("#CFC08A"), 0.8, 0.3, tell=0.5, tell_color=hex_rgb("#8C8F5A"), hammer=0.3, brushed=0.4)


def paint_brass(rng):
    # fittings and buckles: a dull copper alloy, so gold stays rare (brand rule 3)
    return forged(rng, 0.5, hex_rgb("#8F7647"), 0.75, 0.45, tell=0.5, tell_color=hex_rgb("#4F4230"), hammer=0.3, brushed=0.5)


def paint_mithral(rng):
    # dark metal, thin sections and fine detail; the tide sheen comes from the low roughness
    p = forged(rng, 0.22, hex_rgb("#3A4250"), 0.6, 0.25, hammer=0.05, brushed=0.8)
    sheen = np.clip((noise(rng, 2.2, cut=1.5) - 0.5) * 2, 0, 1)
    p.stains.append((sheen * 0.22, TIDE))
    return p


def paint_adamantine(rng):
    # sleek dark alloy, almost no wear, a pale straw line where electrum shows
    p = forged(rng, 0.16, hex_rgb("#2B2A2C"), 0.5, 0.2, hammer=0.0, brushed=0.3)
    vein = np.exp(-np.abs(noise(rng, 2.0, stretch=(6, 1), cut=2) - 0.5) * 90)
    p.stains.append((vein * 0.7, hex_rgb("#CFC08A")))
    return p


def paint_mail(rng):
    # riveted rings in rows, each row leaning the other way
    rows = 40
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE * rows
    row = np.floor(yy)
    fx = (xx + 0.5 * (row % 2)) % 1 - 0.5
    fy = yy % 1 - 0.5
    ring = np.exp(-((np.hypot(fx, fy * 1.25) - 0.36) ** 2) / 0.012)
    broad = noise(rng, 2.2, cut=2)
    height = unit(ring + 0.1 * noise(rng, 1.0, cut=10))
    v = 0.16 + 0.34 * ring + 0.06 * (broad - 0.5)
    rust = np.clip((noise(rng, 2.0, cut=2) - 0.62) * 4, 0, 1) * (1 - ring) * 0.5
    return Painted(height, v, hex_rgb("#5F5C59"), 0.5, 0.55 + 0.2 * (1 - ring), metal=True, stains=[(rust, ALARM_DULL)])


def glassy(rng, colour, rough, chips=60):
    """Smooth minerals: flat facets, conchoidal chips, no grain."""
    faces = planes(rng, chips)
    broad = noise(rng, 2.4, cut=1.5)
    height = unit(faces * 0.5 + 0.5 * broad)
    v = 0.5 + 0.22 * (faces - 0.5) + 0.1 * (broad - 0.5)
    return Painted(height, v, colour, 0.92, rough + 0.05 * (faces - 0.5))


def paint_obsidian(rng):
    p = glassy(rng, hex_rgb("#16110F"), 0.08)
    p.value = p.value * 0.3
    thin = np.clip((planes(rng, 40) - 0.8) * 5, 0, 1)  # brown-red where the glass is thin
    p.stains.append((thin * 0.5, hex_rgb("#4A1E16")))
    return p


def paint_glacial_obsidian(rng):
    p = glassy(rng, hex_rgb("#9CC3DE"), 0.05, chips=35)
    p.value = 0.55 + (p.value - 0.5) * 0.8
    return p


def paint_gem(rng):
    # near white: the part's colour gives amethyst, sapphire, emerald, ruby or diamond
    p = glassy(rng, hex_rgb("#F2F0EC"), 0.08, chips=90)
    p.value = 0.8 + (p.value - 0.5) * 0.5
    return p


def paint_vellum(rng):
    fibre = noise(rng, 1.2, stretch=(3, 1), cut=6)
    fox = np.clip((noise(rng, 2.0, cut=2) - 0.66) * 4, 0, 1)
    height = unit(fibre)
    v = 0.93 + 0.05 * (fibre - 0.5)
    return Painted(height, v, hex_rgb("#F8F6F2"), 0.5, 0.9 + 0.04 * (fibre - 0.5), stains=[(fox * 0.35, hex_rgb("#B89C62"))])


def paint_wax(rng):
    broad = noise(rng, 2.3, cut=1.5)
    drip = noise(rng, 1.6, stretch=(1, 5), cut=3)
    height = unit(0.6 * broad + 0.4 * drip)
    v = 0.36 + 0.10 * (height - 0.5)
    return Painted(height, v, hex_rgb("#8F3C3C"), 0.95, 0.4 + 0.08 * (0.5 - height),
                   stains=[(np.clip(0.4 - height, 0, 1) * 1.2, hex_rgb("#4A1616"))])


def paint_food(rng):
    # crust, dried fruit, cured meat: pale and matte, coloured by the part
    crumb = noise(rng, 0.9, cut=14)
    broad = noise(rng, 2.2, cut=2)
    height = unit(0.5 * crumb + 0.5 * broad)
    v = 0.78 + 0.14 * (height - 0.5)
    return Painted(height, v, hex_rgb("#D9CDB8"), 0.5, 0.85 + 0.08 * (0.5 - crumb))

FAMILIES = {
    "Iron": paint_iron, "Steel": paint_steel, "Copper": paint_copper, "Silver": paint_silver,
    "Gold": paint_gold, "CrimsonSteel": paint_crimson_steel, "Timber": paint_timber,
    "Leather": paint_leather, "Cloth": paint_cloth, "Rock": paint_rock, "Coal": paint_coal, "Bone": paint_bone,
    "Lead": paint_lead, "ColdIron": paint_cold_iron, "Platinum": paint_platinum, "Electrum": paint_electrum,
    "Brass": paint_brass, "Mithral": paint_mithral, "Adamantine": paint_adamantine, "Mail": paint_mail,
    "Obsidian": paint_obsidian, "GlacialObsidian": paint_glacial_obsidian, "Gem": paint_gem,
    "Vellum": paint_vellum, "Wax": paint_wax, "Food": paint_food, "Metal": paint_metal,
}


def normal_map(height: np.ndarray) -> np.ndarray:
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * NORMAL_STRENGTH
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * NORMAL_STRENGTH
    n = np.dstack([-dx, dy, np.ones_like(height)])  # OpenGL (Y up), as Roblox expects
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def color_map(p: Painted) -> np.ndarray:
    # creases only: darken the lowest part of the height, never a light direction
    v = np.clip(p.value - 0.10 * np.clip(0.35 - p.height, 0, 1) * 2, 0, 1)
    ramp = RAMP_LOW + (RAMP_HIGH - RAMP_LOW) * v[..., None]
    tinted = p.tint * (v[..., None] / max(float(np.mean(v)), 1e-6))
    amount = np.asarray(p.tint_amount)[..., None] if np.ndim(p.tint_amount) else p.tint_amount
    rgb = ramp * (1 - amount) + np.clip(tinted, 0, 1) * amount
    for mask, colour in p.stains:
        rgb = rgb * (1 - mask[..., None]) + colour * mask[..., None]
    return np.clip(rgb, 0, 1)


def save(arr: np.ndarray, path: Path) -> None:
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path)


def paint(name: str, out: Path) -> None:
    rng = np.random.default_rng(sum(map(ord, name)))  # same name, same texture
    p = FAMILIES[name](rng)
    save(color_map(p), out / f"{name}_Color.png")
    save(normal_map(p.height), out / f"{name}_Normal.png")
    save(p.roughness, out / f"{name}_Roughness.png")
    save(p.height, out / f"{name}_Height.png")  # source for bump when a mesh bakes its own maps


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or FAMILIES:
        paint(name, out)
    # Metalness is 0 or 1, never grey: every true metal shares this one white map.
    save(np.ones((64, 64, 3)), out / "Shared_Metalness.png")


if __name__ == "__main__":
    main()
