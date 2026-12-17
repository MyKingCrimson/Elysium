"""Hide armour: one set per hunted pelt, sewn by leatherworkers.

Purpose: the hunting pelts (SkillConfig: hare, deer, boar, wolf, bear and the
rare alpha wolf and moonmarked pelts) each make a hunter's leather coat outfit:
a plain coat whose length shows the tier (a split cloth skirt), the animal shown
only in the headwear, one shoulder piece and the clasps. Worn over the drawn underarmour.
Dependencies: forge.py, armour_forged.py, armour_fantasy.py, armour_kit.py, fitting.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, LEFT_ONLY, MIRRORED, SETS.
"""
from __future__ import annotations

import math

import fitting
import forge
from armour_fantasy import wall
from armour_forged import R, band, boot, dome, shell
from armour_gothic import H

import armour_kit as kit  # noqa: E402  (imports armour_forged, which this module needs loaded first)

BONE = "Bone"


def oval(n=12, flat=0.35):
    """A rounded section, a little flattened underneath like a muzzle."""
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        x, y = math.cos(a), math.sin(a)
        pts.append((x, y * (1 - flat) if y < 0 else y))
    return pts


def chamf(c=0.28):
    """A rectangle with cut corners: the faceted section the horses are built from."""
    return [(-1, -1 + c), (-1 + c, -1), (1 - c, -1), (1, -1 + c), (1, 1 - c), (1 - c, 1), (-1 + c, 1), (-1, 1 - c)]


def block(name, family, a, b, size_a, size_b=None, side=(1, 0, 0), c=0.28):
    """A faceted block from point a to point b; size = (half width, half depth) at each end."""
    return forge.sweep(name, family, chamf(c), [a, b], [size_a, size_b or size_a], side=side)


def tooth(name, at, length, base, family=None):
    x, y, z = at
    return forge.sweep(name, family or BONE, chamf(0.2), [(x, y, z + 0.02), (x, y, z - length)], [(base, base * 0.8), (base * 0.25, base * 0.25)], side=(1, 0, 0))


def beast_ear(name, fur, inner, at, kind, size, lean, side):
    """A faceted ear: a tapering block with a skin-coloured inner face, like the horses' ears."""
    x, y, z = at
    if kind == "round":  # bear: short, blunt and wide
        path = [(x, y, z), (x + side * size * 0.15, y + 0.01, z + size)]
        return [forge.sweep(name, fur, chamf(0.4), path, [(size * 0.75, size * 0.35), (size * 0.55, size * 0.25)], side=(1, 0, 0)),
                forge.sweep(name + "In", inner, chamf(0.4), [(px, py - size * 0.3, pz) for px, py, pz in path], [(size * 0.45, 0.02), (size * 0.32, 0.02)], side=(1, 0, 0))]
    w = size * 0.36
    if kind == "flop":  # boar: ears that lean out and droop forward
        path = [(x, y, z), (x + side * size * 0.45, y - size * 0.2, z + size * 0.25), (x + side * size * 0.8, y - size * 0.55, z + size * 0.05)]
    else:  # wolf, hare: tall pointed ears, a little apart and leaning back
        path = [(x, y, z), (x + side * lean[0] * size * 0.5, y + lean[1] * size * 0.5, z + size * 0.55), (x + side * lean[0] * size, y + lean[1] * size, z + size)]
    outer = forge.sweep(name, fur, chamf(0.25), path, [(w, 0.06), (w * 0.8, 0.05), (w * 0.08, 0.02)], side=(1, 0, 0))
    cup = forge.sweep(name + "In", inner, chamf(0.25), [(px, py - 0.045, pz) for px, py, pz in path], [(w * 0.6, 0.015), (w * 0.48, 0.015), (w * 0.05, 0.01)], side=(1, 0, 0))
    return [outer, cup]


FRONT, BACK = -(H + 0.03), H + 0.03


# =====================================================================================
# HUNTERS' LEATHERS (owner, Dec 16: "leathery outfits like trenchcoats, gothic hunter apparel"; design brief
# "Hide sets: hunters' leathers"). Every pelt is a plain leather coat; the animal shows only in the headwear,
# one shoulder piece and the clasps. Coat length shows the tier through the split skirt (cloth). No hoods
# (except the AlphaWolf's, owner Dec 16 22:30), no glow, no gold: tin and blackened iron fittings.
# =====================================================================================
TIN, BLACK_IRON = "Iron#9A9890", "Iron#3A3634"
# pelt: coat leather, lining, trim leather, fur, fittings, skirt cloth kind (None = hip length) and its colour
COAT = {
    "Hare": dict(coat="Vellum#B89470", lining="Cloth#6A5444", trim="Leather#7A6050", fur="Cloth#D8CCB4", fit=TIN),
    "Deer": dict(coat="Vellum#A07850", lining="Cloth#5A4636", trim="Leather#6A5040", fur="Cloth#C8A888", fit=TIN),
    "Boar": dict(coat="Vellum#5E1F1F", lining="Cloth#3A2622", trim="Leather#5A3A30", fur="Cloth#3A3230", fit=BLACK_IRON),
    "Wolf": dict(coat="Vellum#6A6866", lining="Cloth#3E3C3C", trim="Leather#5A5654", fur="Cloth#3A3838", fit=TIN),
    "Bear": dict(coat="Vellum#4A3628", lining="Cloth#2E241E", trim="Leather#6A5040", fur="Cloth#5E4434", fit=BLACK_IRON),
    "AlphaWolf": dict(coat="Vellum#2A2628", lining="Cloth#5A1A26", trim="Leather#4A4246", fur="Cloth#E8E6E0", fit=BLACK_IRON),
    "Moonmarked": dict(coat="Vellum#6A7686", lining="Cloth#3A4250", trim="Leather#7A8494", fur="Cloth#A8B4C8", fit=TIN),
}
ALPHA_FUR = "Cloth#4A4448"  # the alpha's grey fur; its tips are the white of COAT["AlphaWolf"]["fur"]
NECK = (0.34, 0.66)  # the head's footprint on the torso's top, in torso units (x, y): a collar stands just outside it


def collar(name, family, top, a0=34, a1=326, flare=0.05):
    """A collar standing up round the head from the coat's shoulders, open at the front between a0 and a1."""
    ring = forge.arc(name, family, 1.0, a0, a1, [(0.46, -0.04), (top, -0.04 + flare), (top, flare), (0.46, 0.0)], 16)
    return forge.place(ring, scale=(NECK[0] + 0.02, NECK[1] + 0.02, 1.0))


def coat_body(c, front_close="single"):
    """The coat over the chest: body, lining facings, belt and the peplum below the belt."""
    # the top stays above the torso's top face all the way in (it used to dip to 0.44 at the edge and the
    # body's shoulder corners showed through: playtest Dec 17)
    parts = [shell("Coat", c["coat"], [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (H, 0.46), (0.5, 0.52), (0.34, 0.53)]),
             shell("Peplum", c["coat"], [(H + 0.004, -0.46), (H + 0.02, -0.62), (H + 0.06, -0.74), (H + 0.03, -0.75), (H - 0.01, -0.62)])]
    parts += kit.buckle_belt("Belt", c["trim"], c["fit"], z=-0.44, height=0.1)
    for s in (-1, 1):  # the lapels turned back over the chest, showing the lining
        parts.append(block(f"Lapel{s}", c["lining"], (s * 0.3, FRONT + 0.012, 0.47), (s * (0.12 if front_close == "double" else 0.04), FRONT + 0.004, -0.06), (0.07, 0.012), (0.03, 0.01), side=(1, 0, 0), c=0.15))
    parts.append(block("Placket", c["trim"], (0.0, FRONT + 0.004, 0.0), (0.0, FRONT + 0.004, -0.42), (0.03, 0.008), side=(1, 0, 0), c=0.1))
    return parts + leather_detail(c)


def leather_detail(c):
    """What makes it read as worn leather at game distance: stitched seams, creases at the waist, a dark hem edge."""
    seam = c["trim"]
    parts = [band("PeplumHem", seam, -0.73, H + 0.062, 0.025)]
    for s in (-1, 1):  # side seams down the coat, top-stitched
        parts.append(block(f"SideSeam{s}", seam, (s * (H + 0.008), 0.0, 0.42), (s * (H + 0.008), 0.0, -0.4), (0.012, 0.012), side=(0, 1, 0), c=0.1))
        parts += [block(f"Stitch{s}{i}", seam, (s * (H + 0.012), 0.05, z), (s * (H + 0.012), 0.05, z - 0.03), (0.006, 0.006), side=(0, 1, 0), c=0.1) for i, z in enumerate((0.3, 0.18, 0.06, -0.06, -0.18, -0.3))]
        parts += [block(f"Crease{s}{i}", seam, (s * (0.18 + 0.08 * i), FRONT - 0.002, -0.3 + 0.03 * i), (s * (0.3 + 0.08 * i), FRONT - 0.002, -0.33 + 0.02 * i), (0.008, 0.006), side=(0, 0, 1), c=0.1) for i in range(2)]
    parts += [block(f"BackSeam{i}", seam, (x, BACK - 0.024, 0.42), (x, BACK - 0.024, -0.4), (0.01, 0.008), side=(1, 0, 0), c=0.1) for i, x in enumerate((-0.24, 0.24))]
    return parts


def strap_row(prefix, family, fit, zs, front=FRONT - 0.006, half=0.5):
    """Buckled straps across the coat front."""
    parts = []
    for i, z in enumerate(zs):
        parts.append(block(f"{prefix}{i}", family, (-half, front, z), (half, front, z), (0.035, 0.008), side=(0, 0, 1), c=0.1))
        parts.append(forge.place(forge.lathe(f"{prefix}Buckle{i}", fit, [(0.03, -0.028), (0.048, -0.028), (0.048, 0.028), (0.03, 0.028)], 4, square=12), at=(0.22, front - 0.01, z), rot=(90, 0, 0)))
    return parts


def capelet(prefix, family, trim, low, layers=1, step=0.16):
    """A short soft cape over the shoulders and chest, in `layers` tiers: rounded (not the torso's box)
    and falling about 0.1 studs past the shoulder before it drops, each hem edged in trim."""
    parts = []
    for i in range(layers):
        z0 = 0.5 - i * 0.02
        z1 = low - i * step
        r1 = H + 0.15 + 0.025 * (layers - i)
        prof = [(0.34, z0 + 0.03), (H - 0.02, z0 + 0.01), (H + 0.08, z0 - 0.04), (r1, z0 - 0.14), (r1 + 0.01, z1 + 0.05), (r1 - 0.01, z1), (r1 - 0.04, z1 - 0.004), (H + 0.04, z1 + 0.02)]
        parts += [forge.lathe(f"{prefix}{i}", family, prof, 20, square=3.2),
                  forge.lathe(f"{prefix}Hem{i}", trim, [(r1 - 0.012, z1 + 0.03), (r1 + 0.016, z1 + 0.026), (r1 + 0.016, z1 - 0.004), (r1 - 0.012, z1 - 0.008)], 20, square=3.2)]
    return parts


def _hash(i, seed):
    return (math.sin(i * 12.9898 + seed * 78.233) * 43758.5453) % 1.0


def lock(name, fur, start, length, out, width, tip=None):
    """One lock of fur: leaves the body at `start`, falls mostly down and a little out along `out`,
    with a soft rounded tip. tip = a second colour laid over its last third (white-tipped fur)."""
    ox, oy = out
    x, y, z = start
    mid = (x + ox * length * 0.22, y + oy * length * 0.22, z - length * 0.5)
    end = (x + ox * length * 0.3, y + oy * length * 0.3, z - length)
    sec = [(px * width, py * width * 0.5) for px, py in oval(8, 0.0)]
    side = (-oy, ox, 0) if abs(ox) + abs(oy) > 1e-6 else (1, 0, 0)
    parts = [forge.sweep(name, fur, sec, [start, mid, end], [(1, 1), (0.85, 0.9), (0.5, 0.55)], side=side)]
    if tip:
        t0 = tuple(m + (e - m) * 0.35 for m, e in zip(mid, end))
        lift = (ox * 0.008, oy * 0.008, 0)
        parts.append(forge.sweep(name + "Tip", tip, sec, [tuple(p + d for p, d in zip(t0, lift)), tuple(p + d for p, d in zip(end, lift))], [(0.72, 0.76), (0.48, 0.52)], side=side))
    return parts


def clumps(prefix, fur, z, radius, count, length, a0=0, a1=360, seed=0, tip=None, out=0.35, deep=1.0):
    """A ring of fur in soft clumps: two or three overlapping locks each, of mixed length, falling down
    with a little outward lean. Never a row of equal spikes. deep stretches the ring front to back: a ring
    round the neck must clear the head, which is deeper than the torso (torso units are 2 x 1 studs)."""
    parts = []
    step = (a1 - a0) / count
    for i in range(count):
        for k in range(2 + (i + seed) % 2):
            h = _hash(i * 3 + k, seed)
            a = math.radians(a0 + step * (i + 0.5) + step * (k - 1) * 0.45)
            ox, oy = math.sin(a), -math.cos(a)
            ln = length * (0.6 + 0.6 * h)
            start = (ox * radius, oy * radius * deep, z + 0.08 * (_hash(i + 7 * k, seed + 1) - 0.5) - 0.03 * k)
            parts += lock(f"{prefix}{i}_{k}", fur, start, ln, (ox * out, oy * out), 0.06 + 0.22 * length * (0.8 + 0.4 * h), tip)
    return parts


def fur_strip(prefix, fur, points, length, out, seed=0, tip=None):
    """Fur along an edge (a lapel, a coat's front edge): one clump of two locks at each point."""
    parts = []
    for i, p in enumerate(points):
        for k in range(2):
            h = _hash(i * 2 + k, seed)
            start = (p[0] + out[0] * 0.01 * k, p[1] + out[1] * 0.01 * k, p[2] - 0.03 * k)
            parts += lock(f"{prefix}{i}_{k}", fur, start, length * (0.6 + 0.6 * h), (out[0] * 0.5, out[1] * 0.5), 0.05 + 0.14 * length, tip)
    return parts


def fur_ruff(prefix, fur, count=18, length=0.26, z=0.52, tip=None):
    """Fur round the neck, standing clear of the head (NECK: its footprint on the torso's top)."""
    return clumps(prefix, fur, z, NECK[0] + 0.08, count, length, tip=tip, deep=(NECK[1] + 0.08) / (NECK[0] + 0.08))


def fur_tier(prefix, fur, z, length, seed=0, a0=0, a1=360, count=16, tip=None):
    """A tier of clumped fur hanging round the shoulders and chest."""
    return clumps(prefix, fur, z, H + 0.04, count, length, a0, a1, seed, tip)


def ragged(prefix, family, low, r):
    """Tabs of different lengths hanging from a capelet's hem: a ragged, patched edge."""
    parts = []
    for i, deg in enumerate(range(-150, 180, 30)):
        a = math.radians(deg)
        drop = 0.08 + 0.06 * ((i * 7) % 3)
        x, y = math.sin(a) * r, -math.cos(a) * r
        parts.append(block(f"{prefix}{i}", family, (x, y, low + 0.02), (x * 1.03, y * 1.03, low - drop), (0.06, 0.012), (0.045, 0.01), side=(math.cos(a), math.sin(a), 0), c=0.15))
    return parts


def clasp(kind, at, family):
    """The pelt's clasp: the animal in the fittings (brief: headwear, one shoulder piece and the clasps)."""
    x, y, z = at
    if kind == "toggle":  # hare: bone toggles
        return [block("Clasp", BONE, (x - 0.07, y, z), (x + 0.07, y, z), (0.022, 0.022), (0.014, 0.014), side=(0, 0, 1), c=0.4)]
    if kind == "tine":  # deer: a short antler tine as a toggle
        return [forge.sweep("Clasp", BONE, chamf(0.3), [(x - 0.08, y, z - 0.01), (x, y - 0.012, z + 0.01), (x + 0.09, y, z + 0.04)], [(0.022, 0.02), (0.018, 0.016), (0.004, 0.004)], side=(0, 0, 1))]
    if kind == "tusks":  # boar: two tusks crossed
        return [forge.sweep(f"Clasp{s}", BONE, chamf(0.3), [(x - s * 0.1, y, z - 0.08), (x, y - 0.02, z), (x + s * 0.1, y - 0.01, z + 0.1)], [(0.03, 0.028), (0.026, 0.024), (0.006, 0.006)], side=(0, 1, 0)) for s in (-1, 1)]
    if kind == "fang":  # wolf: a fang toggle
        return [tooth("Clasp", (x, y, z + 0.06), 0.16, 0.03)]
    if kind == "claws":  # bear: a pair of claws hooked through a ring
        return [forge.place(forge.lathe("ClaspRing", family, [(0.03, -0.012), (0.05, -0.012), (0.05, 0.012), (0.03, 0.012)], 10), at=(x, y, z), rot=(90, 0, 0))] + \
            [forge.sweep(f"Claw{s}", "Obsidian#2A2420", chamf(0.3), [(x + s * 0.03, y - 0.01, z + 0.02), (x + s * 0.12, y - 0.03, z - 0.02), (x + s * 0.16, y - 0.02, z - 0.12)], [(0.028, 0.02), (0.022, 0.016), (0.004, 0.004)], side=(0, 1, 0)) for s in (-1, 1)]
    # moon: a phase disc, dark half and pale half
    return [dome("ClaspDisc", family, (x, y, z), 0.07, "front", 0.03, 12), dome("ClaspShade", "Cloth#2A3040", (x + 0.025, y - 0.02, z), 0.05, "front", 0.02, 10)]


def keepsake(pelt, c):
    """The trophy the brief gives each pelt, worn at the belt or on the chest."""
    hip = FRONT - 0.04
    if pelt == "Hare":  # snare loops of wire, hung at the hip
        return [forge.place(forge.arc(f"Snare{i}", TIN, 0.09 - 0.02 * i, 0, 360, [(-0.008, 0.0), (0.008, 0.0), (0.008, 0.012), (-0.008, 0.012)], 10), at=(0.34 + 0.03 * i, hip, -0.62 - 0.03 * i), rot=(90, 0, 0)) for i in range(2)]
    if pelt == "Wolf":  # a string of teeth
        parts = [kit.conduit("TeethCord", [(-0.42, hip, -0.5), (-0.34, hip - 0.01, -0.62), (-0.24, hip, -0.5)], radius=0.009, family=c["trim"])]
        return parts + [tooth(f"StrungTooth{i}", (-0.4 + 0.05 * i, hip - 0.01, -0.53 - 0.06 * (1 - abs(i - 1.5) / 1.5)), 0.08, 0.018) for i in range(4)]
    if pelt == "Moonmarked":  # wax seals with their prayer strips
        return kit.seal("MoonSeal", (-0.34, hip + 0.02, -0.56), strips=2, press=TIN)
    if pelt == "Deer":  # tine buttons on a belt tab
        return [forge.sweep(f"TineButton{i}", BONE, chamf(0.3), [(-0.36 + 0.1 * i, hip, -0.5), (-0.36 + 0.1 * i, hip - 0.01, -0.6)], [(0.02, 0.02), (0.004, 0.004)], side=(1, 0, 0)) for i in range(3)]
    return []


CLASP = {"Hare": "toggle", "Deer": "tine", "Boar": "tusks", "Wolf": "fang", "Bear": "claws", "AlphaWolf": "fang", "Moonmarked": "moon"}


def hunt_torso(pelt):
    c = COAT[pelt]
    kind = CLASP[pelt]
    if pelt == "Boar":  # double-breasted, two rows of blackened buttons
        parts = coat_body(c, "double")
        for s in (-1, 1):
            parts += kit.rivets(f"Button{s}", c["fit"], [(s * 0.13, FRONT - 0.006, 0.12 - i * 0.14) for i in range(4)], 0.032)
        parts += clasp(kind, (0.0, FRONT - 0.03, 0.3), c["fit"])
        return parts + strap_row("Strap", c["trim"], c["fit"], (-0.3,))
    parts = coat_body(c) + keepsake(pelt, c)
    clasps = {"Hare": (0.3, 0.12, -0.06), "Deer": (0.32, 0.12, -0.08), "Wolf": (0.16, -0.06), "Bear": (0.2,), "AlphaWolf": (0.0,), "Moonmarked": (0.06, -0.14)}[pelt]
    for z in clasps:
        parts += clasp(kind, (0.0, FRONT - 0.03, z), c["fit"])
    if pelt == "Hare":  # patched fur capelet
        parts += capelet("Capelet", c["coat"], c["trim"], 0.22) + ragged("Rag", c["coat"], 0.22, H + 0.1) + strap_row("Strap", c["trim"], c["fit"], (-0.26,))
        parts += [block(f"Patch{i}", c["fur"], (x, FRONT - 0.075, z + 0.06), (x, FRONT - 0.075, z - 0.06), (0.07, 0.008), side=(1, 0, 0), c=0.2) for i, (x, z) in enumerate(((-0.3, 0.36), (0.26, 0.3), (0.1, 0.4)))]
        parts += fur_ruff("Ruff", c["fur"], 12, 0.16)
    elif pelt == "Deer":
        parts += [collar("Collar", c["coat"], 0.66)] + strap_row("Strap", c["trim"], c["fit"], (-0.28,))
    elif pelt == "Wolf":  # a full fur mantle over a fur collar, fur down the front edges
        parts += [collar("Collar", c["coat"], 0.74, flare=0.08)] + fur_ruff("CollarFur", c["fur"], 16, 0.22, 0.7, tip=WOLF_TIP)
        parts += fur_tier("TierA", c["fur"], 0.52, 0.34, count=20, tip=WOLF_TIP) + fur_tier("TierB", c["fur"], 0.34, 0.3, 1, count=20, tip=WOLF_TIP) + fur_tier("TierC", c["fur"], 0.16, 0.26, 2, 100, 260, 10, tip=WOLF_TIP)
        parts += fur_strip("EdgeFur", c["fur"], [(s_ * 0.07, FRONT - 0.02, z) for s_ in (-1, 1) for z in (0.0, -0.14, -0.28)], 0.18, (0, -1), tip=WOLF_TIP)
        parts += strap_row("Strap", c["trim"], c["fit"], (-0.3,))
    elif pelt == "Bear":  # shaggy fur cape to the waist at the back, a fur collar up to the jaw, fur lapels
        parts += capelet("Mantle", c["fur"], c["trim"], 0.06, 1)
        parts += clumps("Collar", c["fur"], 0.86, NECK[0] + 0.1, 18, 0.34, seed=1, deep=(NECK[1] + 0.1) / (NECK[0] + 0.1)) + fur_ruff("Ruff", c["fur"], 22, 0.4, 0.62)
        parts += fur_tier("MantleFur", c["fur"], 0.42, 0.4, count=22)
        parts += [p for i, z in enumerate((0.22, 0.0, -0.22)) for p in fur_tier(f"Cape{i}", c["fur"], z, 0.42, i + 2, 95, 265, 12)]  # the cape, to the waist at the back
        parts += fur_strip("Lapel", c["fur"], [(s_ * (0.3 - 0.06 * i), FRONT - 0.03, 0.42 - 0.12 * i) for s_ in (-1, 1) for i in range(4)], 0.24, (0, -1), 4)
        parts += strap_row("Strap", c["trim"], c["fit"], (-0.3,))
    elif pelt == "AlphaWolf":  # the wolf's mantle, white-tipped, under the hood's cape; fur down the front edges to the hem
        parts += fur_ruff("Ruff", ALPHA_FUR, 20, 0.3, 0.62, tip=c["fur"]) + fur_tier("TierA", ALPHA_FUR, 0.4, 0.34, count=20) + fur_tier("TierB", ALPHA_FUR, 0.2, 0.3, 1, 100, 260, 10)
        parts += fur_strip("EdgeFur", ALPHA_FUR, [(s_ * 0.07, FRONT - 0.02, z) for s_ in (-1, 1) for z in (0.06, -0.1, -0.26, -0.42, -0.58)], 0.2, (0, -1))
        parts.append(kit.conduit("FangChain", [(-0.28, FRONT - 0.02, 0.44), (0.0, FRONT - 0.05, 0.1), (0.28, FRONT - 0.02, 0.44)], radius=0.012, family=c["fit"]))
        parts.append(tooth("ChainFang", (0.0, FRONT - 0.06, 0.12), 0.24, 0.045))
        parts += strap_row("Strap", c["trim"], c["fit"], (-0.22, -0.32))
    else:  # Moonmarked: collar over the mouth (an eye slot left under the brim), silver-blue capelet with a phase disc, moon-phase stitching
        parts += [collar("Collar", c["coat"], 0.78, 2, 358, 0.03)] + capelet("Capelet", c["fur"], c["trim"], 0.1, 1) + strap_row("Strap", c["trim"], c["fit"], (-0.3,))
        parts += [dome(f"CollarPhase{i}", "Cloth#C8D0DC", (0.0, -(NECK[1] + 0.06), z), 0.03, "front", 0.01, 8) for i, z in enumerate((0.54, 0.62, 0.7))]
        parts += clasp("moon", (0.0, FRONT - 0.1, 0.28), TIN)
        parts += [dome(f"Phase{i}", "Cloth#C8D0DC", (x, FRONT - 0.008, -0.14), 0.035, "front", 0.01, 8) for i, x in enumerate((-0.36, -0.24, 0.24, 0.36))]  # phase stitching
    return parts


def sleeve(c, cuff=False):
    """The coat sleeve on the upper arm."""
    return [shell("Sleeve", c["coat"], [(H - 0.02, -0.5), (H + 0.005, -0.3), (H + 0.01, 0.3), (H - 0.04, 0.5)]), band("Seam", c["trim"], 0.38, H + 0.012, 0.02)]


def shoulder_top(c, fur=None, tip=None, seed=0):
    """The sleeve's closed top (playtest Dec 17: the arm's top showed bare, and nothing sat on the shoulder):
    a leather yoke with a seam across it, and for fur pelts a filled pad of fur laid over it, short clumps
    from the middle out so the top reads as fur from above, not as a box with a few strands."""
    parts = [shell("Yoke", c["coat"], [(0.02, 0.53), (0.3, 0.53), (H - 0.01, 0.5), (H - 0.02, 0.46)]),
             block("YokeSeam", c["trim"], (0.0, -0.42, 0.535), (0.0, 0.42, 0.535), (0.016, 0.008), side=(1, 0, 0), c=0.1)]
    if not fur:
        return parts
    parts.append(forge.lathe("FurPad", fur, [(0.02, 0.62), (0.26, 0.61), (0.44, 0.57), (H + 0.05, 0.47), (H + 0.04, 0.4), (H - 0.01, 0.4)], 16, square=3.0))
    # scattered clumps over the whole top, each falling away from the middle with its own lean and
    # length: from above it reads as a pelt, never as rings or rows (critic: no spike rows)
    for i in range(26):
        u, v = _hash(i, seed + 11) * 2 - 1, _hash(i, seed + 23) * 2 - 1
        x, y = u * 0.44, v * 0.44
        dist = max(math.hypot(x, y), 0.05)
        a = math.atan2(y, x) + (_hash(i, seed + 31) - 0.5) * 0.9
        ln = 0.14 + 0.16 * _hash(i, seed + 37) + 0.12 * dist
        parts += lock(f"PadFur{i}", fur, (x, y, 0.63 - 0.06 * dist), ln, (math.cos(a) * 0.9, math.sin(a) * 0.9), 0.1 + 0.05 * _hash(i, seed + 41), tip)
    return parts


def hunt_pauldron(pelt, left=False):
    c = COAT[pelt]
    parts = sleeve(c)
    fur, tip = fur_of(pelt)
    parts += shoulder_top(c, fur if pelt in ("Wolf", "Bear", "AlphaWolf") else None, tip)
    if pelt == "Deer":  # the dappled one-shoulder capelet, cut uneven (long at the back), on the left only
        if not left:
            return parts
        parts += [shell("Capelet", c["fur"], [(0.2, 0.68), (0.46, 0.64), (H + 0.14, 0.44), (H + 0.17, -0.06), (H + 0.14, -0.08)]), band("CapeletHem", c["trim"], -0.05, H + 0.17, 0.03)]
        for i, a in enumerate((110, 145, 175)):
            ox, oy = math.sin(math.radians(a)), -math.cos(math.radians(a))
            parts.append(block(f"CapeletTail{i}", c["fur"], (ox * (H + 0.16), oy * (H + 0.16), -0.02), (ox * (H + 0.19), oy * (H + 0.19), -0.2 - 0.1 * i), (0.14, 0.014), (0.1, 0.012), side=(-oy, ox, 0), c=0.15))
        return parts + [dome(f"Dapple{i}", "Cloth#E8DCC8", (math.sin(math.radians(a)) * (H + 0.18), -math.cos(math.radians(a)) * (H + 0.18), z), 0.05, a, 0.01, 8)
                        for i, (a, z) in enumerate(((60, 0.3), (100, 0.1), (130, 0.32), (80, 0.0), (160, 0.14), (150, -0.2)))]
    if pelt == "Boar":  # hardened hide guard on the right shoulder, crested with bristles
        if left:
            return parts
        parts += kit.pauldron("Guard", c["coat"], c["trim"], layers=2, top=0.62, drop=0.16, reach=0.12)
        return parts + [block(f"Bristle{i}", c["fur"], (0.06, y, 0.62), (0.1, y * 1.1, 0.92 - 0.05 * abs(i - 3)), (0.035, 0.014), (0.004, 0.004), side=(0, 1, 0), c=0.2) for i, y in enumerate((-0.3, -0.2, -0.1, 0.0, 0.1, 0.2, 0.3))]
    if pelt == "Hare":  # the ragged patched capelet, down to the middle of the upper arm
        parts += [shell("Capelet", c["coat"], [(0.2, 0.66), (0.46, 0.62), (H + 0.1, 0.44), (H + 0.12, 0.02), (H + 0.09, 0.0)])] + ragged("Rag", c["coat"], 0.02, H + 0.11)
        return parts + [block(f"Patch{i}", c["fur"], (H + 0.13, y, z), (H + 0.135, y, z - 0.14), (0.09, 0.008), side=(0, 1, 0), c=0.2) for i, (y, z) in enumerate(((-0.12, 0.36), (0.14, 0.2)))]
    if pelt == "Wolf":  # the fur mantle carried over the shoulder in three tiers
        return parts + clumps("FurTop", c["fur"], 0.66, 0.42, 11, 0.32, 180, 360, tip=WOLF_TIP) + clumps("FurMid", c["fur"], 0.46, H + 0.04, 11, 0.3, 180, 360, 2, tip=WOLF_TIP) + clumps("FurLow", c["fur"], 0.26, H + 0.06, 11, 0.26, 180, 360, 3, tip=WOLF_TIP)
    if pelt == "Bear":  # the bear mantle: a heavy shaggy pelt that adds about 0.3 studs of shoulder width
        parts += [forge.lathe("Mantle", c["fur"], [(0.2, 0.72), (0.5, 0.7), (H + 0.26, 0.5), (H + 0.3, 0.16), (H + 0.24, 0.12)], 16, square=3.0)]
        return parts + clumps("Fur", c["fur"], 0.7, 0.5, 12, 0.44, 180, 360) + clumps("FurMid", c["fur"], 0.46, H + 0.26, 12, 0.36, 180, 360, 2) + clumps("FurLow", c["fur"], 0.22, H + 0.24, 12, 0.3, 180, 360, 3)
    if pelt == "AlphaWolf":  # the hood's short shoulder cape to mid upper arm, its hem in white-tipped fur
        parts += [forge.lathe("Cape", c["coat"], [(0.2, 0.7), (0.5, 0.68), (H + 0.12, 0.5), (H + 0.15, 0.02), (H + 0.12, 0.0)], 16, square=3.0),
                  forge.lathe("CapeLining", c["lining"], [(H + 0.1, 0.0), (H + 0.13, 0.0), (H + 0.11, 0.04), (H + 0.09, 0.04)], 16, square=3.0)]
        return parts + clumps("Fur", ALPHA_FUR, 0.06, H + 0.14, 12, 0.24, 180, 360, tip=c["fur"]) + clumps("FurTop", ALPHA_FUR, 0.66, 0.46, 9, 0.3, 190, 350, 1, tip=c["fur"])
    return parts + kit.pauldron("Cape", c["fur"], c["trim"], layers=1, top=0.64, drop=0.18, reach=0.12)  # Moonmarked


def hunt_bracer(pelt):
    c = COAT[pelt]
    return [shell("Sleeve", c["coat"], [(H - 0.02, -0.44), (H, 0.0), (H + 0.005, 0.5)]),
            shell("Cuff", c["lining"], [(H, -0.46), (H + 0.05, -0.42), (H + 0.06, -0.12), (H + 0.02, -0.1)]),
            band("CuffStrap", c["trim"], -0.26, H + 0.065, 0.05)] + kit.rivets("CuffBuckle", c["fit"], [(0.0, -(H + 0.08), -0.26)], 0.03) + \
        [block(f"ElbowCrease{i}", c["trim"], (-0.2, -(H + 0.008), 0.4 - 0.06 * i), (0.2, -(H + 0.008), 0.38 - 0.06 * i), (0.008, 0.006), side=(0, 0, 1), c=0.1) for i in range(2)]


WOLF_TIP = "Cloth#B8B4AE"  # Greycoat's fur: charcoal clumps with pale tips (critic v3)
FUR_CUFF = {"Wolf": 0.22, "AlphaWolf": 0.24, "Bear": 0.34}  # fur at the cuffs: lock length
FUR_BOOT = {"AlphaWolf": 0.22, "Bear": 0.32}  # fur at the boot tops


def fur_of(pelt):
    """The fur and its tip colour a pelt's trims use."""
    if pelt == "AlphaWolf":
        return ALPHA_FUR, COAT[pelt]["fur"]
    return COAT[pelt]["fur"], (WOLF_TIP if pelt == "Wolf" else None)


def hunt_glove(pelt):
    c = COAT[pelt]
    dark = "Leather#2E2824"
    parts = [shell("Hand", dark, [(H * 0.6, -0.56), (H - 0.03, -0.4), (H, 0.1), (H - 0.02, 0.5)]),
             shell("Gauntlet", dark, [(H - 0.03, 0.4), (H + 0.03, 0.6), (H + 0.12, 1.5), (H + 0.1, 1.52), (H - 0.03, 0.6)]),
             band("Strap", c["trim"], 0.8, H + 0.06, 0.06), band("CuffEdge", c["trim"], 1.48, H + 0.125, 0.04)]
    if pelt in FUR_CUFF:  # a thick fur cuff turned over the gauntlet's top
        fur, tip = fur_of(pelt)
        parts += clumps("CuffFur", fur, 1.56, H + 0.12, 10, FUR_CUFF[pelt], seed=5, tip=tip)
    return parts


def hunt_greave(pelt):
    """A tall riding boot's shaft to the knee, folded over at the top, buckled twice."""
    c = COAT[pelt]
    dark = "Leather#2E2824"
    parts = [shell("Shaft", dark, [(H - 0.03, -0.5), (H - 0.01, 0.0), (H + 0.01, 0.36), (H - 0.02, 0.4)]),
             shell("Fold", c["trim"], [(H + 0.0, 0.34), (H + 0.05, 0.38), (H + 0.06, 0.56), (H + 0.02, 0.58)])]
    for i, z in enumerate((-0.2, 0.12)):
        parts += [band(f"Strap{i}", c["trim"], z, H + 0.012, 0.045)] + kit.rivets(f"Buckle{i}", c["fit"], [(H + 0.03, 0.0, z)], 0.028, "out")
    if pelt in FUR_BOOT:  # fur turned over the boot top
        fur, tip = fur_of(pelt)
        parts += clumps("BootFur", fur, 0.62, H + 0.06, 10, FUR_BOOT[pelt], seed=6, tip=tip)
    return parts


def hunt_boot(pelt):
    c = COAT[pelt]
    return boot("Leather#2E2824", c["trim"]) + [band("Buckle", c["fit"], 0.3, H + 0.01, 0.03)]


# --- headwear: the animal shows here ---
def crown(name, family, top=0.72, low=0.1, r=R + 0.02):
    return forge.lathe(name, family, [(r, low), (r + 0.01, 0.36), (r * 0.86, top - 0.08), (r * 0.5, top), (0, top + 0.01)], 16)


def hat_band(name, family, z, r, height=0.05):
    """A band round a hat or cap. (band() is a body shell: on a head it stands off like a second brim.)"""
    return forge.lathe(name, family, [(r - 0.02, z - height / 2 - 0.01), (r + 0.012, z - height / 2), (r + 0.012, z + height / 2), (r - 0.02, z + height / 2 + 0.01)], 16)


def soft_brim(name, family, z, reach, droop=0.06):
    return forge.lathe("Soft" + name, family, [(R - 0.02, z + 0.01), (R + reach * 0.5, z - droop * 0.3), (R + reach, z - droop), (R + reach, z - droop - 0.024), (R - 0.02, z - 0.022)], 24)


def muzzle_mask(name, family, trim, alpha=False):
    """A moulded leather wolf's muzzle over mouth and nose, about 0.3 studs forward: blunt dark nose, one closed
    row of small interlocking teeth, a stitched centre seam, breathing slits, buckled straps behind the head.
    The eyes stay clear. alpha: scarred, white cheek fur, one longer fang on the left."""
    dark = "Leather#1E1A1A"
    snout = [(0, -(R + 0.0), -0.2), (0, -(R + 0.13), -0.21), (0, -(R + 0.25), -0.23)]
    parts = [wall(name, family, -66, 66, -0.46, -0.06, R + 0.02, 12),
             forge.sweep(name + "Snout", family, chamf(0.38), snout, [(0.22, 0.17), (0.17, 0.125), (0.1, 0.085)], side=(1, 0, 0)),
             block(name + "Nose", dark, (0, -(R + 0.24), -0.17), (0, -(R + 0.3), -0.18), (0.075, 0.05), (0.06, 0.04), side=(1, 0, 0), c=0.4),
             forge.sweep(name + "Seam", trim, chamf(0.3), [(0, -(R + 0.02), -0.03), (0, -(R + 0.14), -0.085), (0, -(R + 0.24), -0.14)], [(0.01, 0.008), (0.01, 0.008), (0.008, 0.006)], side=(1, 0, 0)),
             wall(name + "Strap", trim, 60, 300, -0.145, -0.095, R + 0.015, 12), wall(name + "StrapLow", trim, 60, 300, -0.38, -0.34, R + 0.015, 12)]
    parts += kit.rivets(name + "Buckle", TIN, [(0.0, R + 0.02, -0.12), (0.0, R + 0.02, -0.36)], 0.03, "back")
    for s_ in (-1, 1):
        for i in range(4):  # one closed row: upper teeth point down, lower teeth up, set between them
            t = (i + 0.5) / 4
            x, y, z = s_ * (0.19 - 0.1 * t), -(R + 0.03 + 0.2 * t), -0.36 + 0.06 * t
            parts.append(forge.sweep(f"{name}Up{s_}{i}", BONE, chamf(0.2), [(x, y, z + 0.035), (x, y, z - 0.012)], [(0.016, 0.012), (0.004, 0.004)], side=(0, 1, 0)))
            x2, y2 = s_ * (0.19 - 0.1 * (t + 0.12)), -(R + 0.03 + 0.2 * (t + 0.12))
            parts.append(forge.sweep(f"{name}Low{s_}{i}", BONE, chamf(0.2), [(x2, y2, z - 0.04), (x2, y2, z + 0.008)], [(0.016, 0.012), (0.004, 0.004)], side=(0, 1, 0)))
        parts += [block(f"{name}Slit{s_}{i}", dark, (s_ * 0.165, -(R + 0.09), -0.17 - 0.05 * i), (s_ * 0.15, -(R + 0.17), -0.18 - 0.05 * i), (0.006, 0.01), side=(0, 0, 1), c=0.1) for i in range(2)]
    fang_x = -0.11
    parts.append(tooth(name + "Fang", (fang_x, -(R + 0.22), -0.3), 0.14 if alpha else 0.08, 0.022))
    if alpha:
        parts.append(block(name + "Scar", "Vellum#8A7A72", (-0.14, -(R + 0.04), -0.06), (0.05, -(R + 0.2), -0.2), (0.012, 0.006), side=(0, 0, 1), c=0.2))
        for s_ in (-1, 1):  # white cheek fur
            parts += clumps(f"{name}Cheek{s_}", "Cloth#E8E6E0", -0.08, R + 0.04, 4, 0.2, s_ * 72 - 22, s_ * 72 + 22, 3 + s_)
    return parts


def alpha_hood(c):
    """A wide cowl that frames the face in shadow: near-black outside, wine lining at the opening, the crown's peak
    leaning back no more than about 0.3 studs over the head and ending in a white-tipped tuft; it opens over the
    shoulders, where the pauldrons carry its short cape."""
    outer = [(-0.6, 0.14), (-0.42, 0.06), (-0.1, 0.0), (0.3, -0.02), (0.6, -0.16), (0.8, -0.45), (0.84, -0.71),
             (0.8, -0.71), (0.76, -0.47), (0.56, -0.19), (0.28, -0.06), (-0.1, -0.035), (-0.42, 0.025), (-0.58, 0.11)]
    hood = forge.place(forge.arc("Hood", c["coat"], R + 0.14, 46, 314, outer, 22), scale=(1, 0.82, 1))
    lining = [forge.place(forge.arc(f"HoodLining{i}", c["lining"], R + 0.14, a0, a1, [(-0.5, -0.04), (0.5, -0.07), (0.5, -0.055), (-0.5, -0.025)], 4), scale=(1, 0.82, 1))
              for i, (a0, a1) in enumerate(((46, 64), (296, 314)))]
    peak = forge.sweep("HoodPeak", c["coat"], chamf(0.4), [(0, 0.02, 0.74), (0, 0.2, 0.84), (0, 0.36, 0.86)], [(0.16, 0.12), (0.09, 0.07), (0.03, 0.03)], side=(1, 0, 0))
    tuft = lock("HoodTuft", ALPHA_FUR, (0, 0.36, 0.88), 0.2, (0, 0.6), 0.06, c["fur"])
    return [hood, peak] + lining + tuft + clumps("HoodEdge", ALPHA_FUR, -0.5, R + 0.3, 14, 0.2, 50, 310, 8, c["fur"])


def hunt_helm(pelt):
    c = COAT[pelt]
    if pelt == "Hare":  # a cap with long hare-ear flaps, the peak short
        parts = [crown("Cap", c["coat"], 0.7), forge.arc("Peak", c["trim"], R + 0.02, -55, 55, [(0.16, 0.0), (0.12, 0.2), (0.1, 0.2), (0.14, 0.0)], 8)]
        for s in (-1, 1):
            parts.append(block(f"EarFlap{s}", c["fur"], (s * (R + 0.04), 0.04, 0.3), (s * (R + 0.08), 0.12, -0.62), (0.14, 0.03), (0.06, 0.02), side=(0, 1, 0), c=0.3))
            parts.append(block(f"EarFlapIn{s}", "Vellum#C89488", (s * (R + 0.0), 0.04, 0.24), (s * (R + 0.04), 0.1, -0.5), (0.08, 0.012), (0.03, 0.01), side=(0, 1, 0), c=0.3))
        return parts
    if pelt == "Deer":  # a soft brim hat, a band set with stag tines
        parts = [crown("Crown", c["coat"], 0.82, 0.1), soft_brim("Brim", c["coat"], 0.16, 0.34, 0.08), hat_band("Band", c["trim"], 0.24, R + 0.02, 0.07)]
        for s in (-1, 1):
            for i, (lean, up) in enumerate(((0.06, 0.24), (0.12, 0.2))):  # tines about a quarter stud
                base = (s * (R + 0.02), 0.08 + i * 0.12, 0.26)
                parts.append(forge.sweep(f"Tine{s}{i}", BONE, chamf(0.3), [base, (base[0] + s * lean, base[1] + 0.05, base[2] + up * 0.6), (base[0] + s * lean * 1.5, base[1] + 0.1, base[2] + up)], [(0.036, 0.034), (0.026, 0.024), (0.006, 0.006)], side=(0, 1, 0)))
        return parts
    if pelt == "Boar":  # a low flat cap of oxblood leather, no brim, crested with bristles, cheek guards
        parts = [forge.lathe("Cap", c["coat"], [(R + 0.02, 0.2), (R + 0.04, 0.3), (R + 0.04, 0.5), (R * 0.84, 0.56), (0, 0.57)], 16), hat_band("CapEdge", c["trim"], 0.21, R + 0.03, 0.03)]  # low and flat (critic v3)
        parts += [block(f"Crest{i}", c["fur"], (0.0, y, 0.54), (0.0, y * 1.05, 0.8 - 0.2 * abs(y)), (0.024, 0.045), (0.004, 0.012), side=(1, 0, 0), c=0.2)
                  for i, y in enumerate((-0.36, -0.24, -0.12, 0.0, 0.12, 0.24, 0.36))]
        return parts + [wall(f"Cheek{s}", c["coat"], s * 62 - 14, s * 62 + 14, -0.4, 0.24, R + 0.02, 4) for s in (-1, 1)]
    if pelt == "Wolf":
        return muzzle_mask("Mask", c["coat"], c["trim"])
    if pelt == "Bear":  # a deep flat-topped fur cap with ear guards, no brim, small round ears
        parts = [forge.lathe("Cap", c["fur"], [(R + 0.03, 0.16), (R + 0.07, 0.24), (R + 0.07, 0.42), (R + 0.04, 0.6), (R * 0.8, 0.68), (0, 0.69)], 16)]
        parts += [wall(f"Guard{s}", c["fur"], s * 90 - 38, s * 90 + 38, -0.5, 0.22, R + 0.06, 6) for s in (-1, 1)]
        parts += clumps("CapShag", c["fur"], 0.38, R + 0.08, 16, 0.16, 40, 320, 2, out=0.15)
        parts += [p for s in (-1, 1) for p in clumps(f"GuardFur{s}", c["fur"], 0.1, R + 0.08, 4, 0.22, s * 90 - 34, s * 90 + 34, 4 + s)]
        return parts + beast_ear("EarL", c["fur"], "Vellum#8A6450", (-0.34, 0.06, 0.66), "round", 0.16, (0, 0), -1) + beast_ear("EarR", c["fur"], "Vellum#8A6450", (0.34, 0.06, 0.66), "round", 0.16, (0, 0), 1)
    if pelt == "AlphaWolf":  # the hood (owner, Dec 16 22:30) over the scarred alpha muzzle
        return alpha_hood(c) + muzzle_mask("Mask", c["coat"], c["trim"], alpha=True)
    # Moonmarked: a soft hat (the collar covers the mouth), a phase band
    parts = [crown("Crown", c["lining"], 0.78, 0.1), soft_brim("Brim", c["lining"], 0.16, 0.5, 0.14), hat_band("Band", c["fur"], 0.24, R + 0.02, 0.06)]  # wide, soft, drooping; the eye slot sits between it and the collar
    ts = [-130 + 260 * k / 16 for k in range(17)]  # a crescent badge standing on the crown above the band, horns up and tilted, thick in the middle and pointed at the horns, so it reads from the front (critic v3; flat on the brim it vanished in Studio)
    parts.append(forge.sweep("SoftBrimMoon", c["fur"], chamf(0.3), [(0.08 + 0.12 * math.sin(math.radians(t + 25)), -(R + 0.05), 0.46 - 0.12 * math.cos(math.radians(t + 25))) for t in ts],
                             [(0.01, max(0.005, 0.036 * math.cos(math.radians(t * 90 / 130)))) for t in ts], side=(0, 1, 0)))
    for v in parts[1].data.vertices:  # the brim dips at the front and back, like a felt hat (critic touch)
        reach = max(0.0, math.hypot(v.co.x, v.co.y) - R) / 0.5
        v.co.z -= 0.07 * reach * (v.co.y / max(math.hypot(v.co.x, v.co.y), 1e-6)) ** 2
    return parts + band_phases()


def band_phases():
    """Five studs round the hat band running new moon to full moon (critic touch): a dark disc each, with a pale
    disc growing on it from its edge, nothing on the new moon, the whole face on the full moon."""
    out = []
    for k, a in enumerate((-40, -20, 0, 20, 40)):
        s, cos = math.sin(math.radians(a)), math.cos(math.radians(a))
        at = lambda r, d=0.0: (s * r + cos * d, -cos * r + s * d, 0.24)  # noqa: E731  (d slides along the band)
        out.append(dome(f"BandPhase{k}", "Cloth#2A3040", at(R + 0.04), 0.036, a, 0.01, 10))
        lit = (0, 0.014, 0.022, 0.03, 0.036)[k]
        if lit:
            out.append(dome(f"BandLit{k}", "Cloth#C8D0DC", at(R + 0.046, 0.036 - lit), lit, a, 0.008, 10))
    return out


# the coat's skirt is real cloth, split at the back and sides (ClothData SplitSkirt*), tinted like the coat; a literal so make_armour_items.py reads it as data
DRAPES = {
    "Hare": [],
    "Deer": [("SplitSkirtKnee", "#A07850")],
    "Boar": [("SplitSkirt", "#5E1F1F")],
    "Wolf": [("SplitSkirt", "#5E5C5A")],
    "Bear": [("SplitSkirt", "#3E2E22")],
    "AlphaWolf": [("SplitSkirtLong", "#221E20")],
    "Moonmarked": [("SplitSkirtLong", "#5E6A7A")],
}
GLOW: dict = {}
SETS = list(COAT)
PART_OF = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "Bracer": "LowerArm", "Glove": "Hand", "Greave": "LowerLeg", "Boot": "Foot"}
ITEMS, UNIT_OF = {}, {}
for _pelt in SETS:
    ITEMS[_pelt + "Helm"] = kit.squared(lambda p=_pelt: hunt_helm(p), 3.0)
    ITEMS[_pelt + "Torso"] = lambda p=_pelt: hunt_torso(p)
    ITEMS[_pelt + "Pauldron"] = lambda p=_pelt: hunt_pauldron(p)
    ITEMS[_pelt + "Bracer"] = lambda p=_pelt: hunt_bracer(p)
    ITEMS[_pelt + "Glove"] = lambda p=_pelt: hunt_glove(p)
    ITEMS[_pelt + "Greave"] = lambda p=_pelt: hunt_greave(p)
    ITEMS[_pelt + "Boot"] = lambda p=_pelt: hunt_boot(p)
    if _pelt in ("Deer", "Boar"):  # the one-shoulder pieces: the other arm wears the plain sleeve
        ITEMS[_pelt + "PauldronL"] = lambda p=_pelt: hunt_pauldron(p, left=True)
    for _piece, _part in PART_OF.items():
        UNIT_OF[_pelt + _piece] = _part
    if _pelt + "PauldronL" in ITEMS:
        UNIT_OF[_pelt + "PauldronL"] = "UpperArm"
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
HINGES: dict = {}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY = [name for name in ITEMS if name.endswith("PauldronL")]
MIRRORED = [name for name in ITEMS if name.endswith(("Pauldron", "Bracer", "Glove", "Greave")) and name + "L" not in ITEMS]
