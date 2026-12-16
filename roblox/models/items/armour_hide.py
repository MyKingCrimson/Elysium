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


def locks(prefix, fur, centre_z, radius, count, length, a0=0, a1=360, droop=0.6, seed=0, blocky=False):
    """Fur as tapered locks that lie back and down, not lumps: a ruff, a mane, a mantle.
    blocky=True cuts them as faceted slabs, like the horses' manes."""
    sec = chamf(0.3) if blocky else oval(6, 0.0)
    parts = []
    for i in range(count):
        a = math.radians(a0 + (a1 - a0) * (i + 0.5) / count)
        jitter = 0.85 + 0.3 * abs(math.sin(i * 2.7 + seed))
        ox, oy = math.sin(a), -math.cos(a)
        start = (ox * radius, oy * radius, centre_z + 0.03 * math.sin(i * 1.3 + seed))
        mid = (ox * (radius + length * 0.45 * jitter), oy * (radius + length * 0.45 * jitter) + length * 0.15, start[2] - length * droop * 0.4 * jitter)
        end = (ox * (radius + length * 0.7 * jitter), oy * (radius + length * 0.7 * jitter) + length * 0.3, start[2] - length * droop * jitter)
        w = length * 0.28
        tip = (0.15, 0.15) if blocky else (0.0, 0.0)
        parts.append(forge.sweep(f"{prefix}{i}", fur, [(x * w, y * w * 0.45) for x, y in sec], [start, mid, end], [(1, 1), (0.75, 0.9), tip], side=(-oy, ox, 0)))
    return parts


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
# one shoulder piece and the clasps. Coat length shows the tier through the split skirt (cloth). No hoods,
# no glow, no gold: tin and blackened iron fittings.
# =====================================================================================
TIN, BLACK_IRON = "Iron#9A9890", "Iron#3A3634"
# pelt: coat leather, lining, trim leather, fur, fittings, skirt cloth kind (None = hip length) and its colour
COAT = {
    "Hare": dict(coat="Vellum#B89470", lining="Cloth#6A5444", trim="Leather#7A6050", fur="Cloth#D8CCB4", fit=TIN),
    "Deer": dict(coat="Vellum#A07850", lining="Cloth#5A4636", trim="Leather#6A5040", fur="Cloth#C8A888", fit=TIN),
    "Boar": dict(coat="Vellum#5E1F1F", lining="Cloth#3A2622", trim="Leather#5A3A30", fur="Cloth#3A3230", fit=BLACK_IRON),
    "Wolf": dict(coat="Vellum#6A6866", lining="Cloth#3E3C3C", trim="Leather#5A5654", fur="Cloth#8E8A84", fit=TIN),
    "Bear": dict(coat="Vellum#4A3628", lining="Cloth#2E241E", trim="Leather#6A5040", fur="Cloth#5E4434", fit=BLACK_IRON),
    "AlphaWolf": dict(coat="Vellum#2A2628", lining="Cloth#5A1A26", trim="Leather#4A4246", fur="Cloth#E8E6E0", fit=BLACK_IRON),
    "Moonmarked": dict(coat="Vellum#6A7686", lining="Cloth#3A4250", trim="Leather#7A8494", fur="Cloth#A8B4C8", fit=TIN),
}
NECK = (0.34, 0.66)  # the head's footprint on the torso's top, in torso units (x, y): a collar stands just outside it


def collar(name, family, top, a0=34, a1=326, flare=0.05):
    """A collar standing up round the head from the coat's shoulders, open at the front between a0 and a1."""
    ring = forge.arc(name, family, 1.0, a0, a1, [(0.46, -0.04), (top, -0.04 + flare), (top, flare), (0.46, 0.0)], 16)
    return forge.place(ring, scale=(NECK[0] + 0.02, NECK[1] + 0.02, 1.0))


def coat_body(c, front_close="single"):
    """The coat over the chest: body, lining facings, belt and the peplum below the belt."""
    parts = [shell("Coat", c["coat"], [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.44), (0.34, 0.5)]),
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
    """A short rigid cape over the shoulders and chest, in `layers` tiers, each edged in trim."""
    parts = []
    for i in range(layers):
        z0 = 0.5 - i * 0.02
        z1 = low - i * step
        r1 = H + 0.07 + 0.025 * (layers - i)
        parts += [shell(f"{prefix}{i}", family, [(0.36, z0 + 0.02), (H + 0.03, z0 - 0.04), (r1, z1 + 0.04), (r1 - 0.01, z1), (H + 0.02, z1)]),
                  band(f"{prefix}Hem{i}", trim, z1 + 0.02, r1 + 0.004, 0.03)]
    return parts


def fur_ruff(prefix, fur, count=18, length=0.26, z=0.52):
    return locks(prefix, fur, z, 0.42, count, length, blocky=True)


def fur_tier(prefix, fur, z, length, seed=0):
    """A tier of clumped fur hanging round the shoulders and chest: a ring of matte slabs."""
    return locks(prefix, fur, z, H + 0.04, 16, length, droop=0.9, seed=seed, blocky=True)


def ragged(prefix, family, low, r):
    """Tabs of different lengths hanging from a capelet's hem: a ragged, patched edge."""
    parts = []
    for i, deg in enumerate(range(-150, 180, 30)):
        a = math.radians(deg)
        drop = 0.08 + 0.06 * ((i * 7) % 3)
        x, y = math.sin(a) * r, -math.cos(a) * r
        parts.append(block(f"{prefix}{i}", family, (x, y, low + 0.02), (x * 1.03, y * 1.03, low - drop), (0.06, 0.012), (0.045, 0.01), side=(math.cos(a), math.sin(a), 0), c=0.15))
    return parts


def rising_ruff(prefix, fur):
    """A ruff that rises behind the head to ear height, white locks standing up and back."""
    parts = []
    for i, deg in enumerate(range(96, 268, 12)):
        a = math.radians(deg)
        ox, oy = math.sin(a), -math.cos(a)
        rise = 0.38 - 0.14 * abs(deg - 180) / 84
        base = (ox * (NECK[0] + 0.04), oy * (NECK[1] + 0.02), 0.48)
        tip = (ox * (NECK[0] + 0.16), oy * (NECK[1] + 0.2), 0.5 + rise)
        mid = tuple(b + (t - b) * 0.5 for b, t in zip(base, tip))
        parts.append(forge.sweep(f"{prefix}{i}", fur, chamf(0.3), [base, mid, tip], [(0.07, 0.03), (0.06, 0.028), (0.012, 0.01)], side=(-oy, ox, 0)))
    return parts + locks(prefix + "Low", fur, 0.5, 0.42, 14, 0.24, -80, 80, blocky=True)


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
    clasps = {"Hare": (0.3, 0.12, -0.06), "Deer": (0.32, 0.12, -0.08), "Wolf": (0.16, -0.06), "Bear": (0.34,), "AlphaWolf": (0.0,), "Moonmarked": (0.06, -0.14)}[pelt]
    for z in clasps:
        parts += clasp(kind, (0.0, FRONT - 0.03, z), c["fit"])
    if pelt == "Hare":  # patched fur capelet
        parts += capelet("Capelet", c["coat"], c["trim"], 0.22) + ragged("Rag", c["coat"], 0.22, H + 0.1) + strap_row("Strap", c["trim"], c["fit"], (-0.26,))
        parts += [block(f"Patch{i}", c["fur"], (x, FRONT - 0.075, z + 0.06), (x, FRONT - 0.075, z - 0.06), (0.07, 0.008), side=(1, 0, 0), c=0.2) for i, (x, z) in enumerate(((-0.3, 0.36), (0.26, 0.3), (0.1, 0.4)))]
        parts += fur_ruff("Ruff", c["fur"], 14, 0.16)
    elif pelt == "Deer":
        parts += [collar("Collar", c["coat"], 0.66)] + strap_row("Strap", c["trim"], c["fit"], (-0.28,))
    elif pelt == "Wolf":  # turned-up collar, two-tier fur capelet
        parts += [collar("Collar", c["coat"], 0.74, flare=0.08)] + fur_tier("TierA", c["fur"], 0.5, 0.3) + fur_tier("TierB", c["fur"], 0.28, 0.26, 1)
        parts += strap_row("Strap", c["trim"], c["fit"], (-0.3,))
    elif pelt == "Bear":  # the bear mantle, claw clasps at the throat
        parts += capelet("Mantle", c["fur"], c["trim"], 0.06, 1) + fur_ruff("Ruff", c["fur"], 22, 0.36) + fur_tier("MantleFur", c["fur"], 0.36, 0.34)
        parts += strap_row("Strap", c["trim"], c["fit"], (-0.2, -0.3))
    elif pelt == "AlphaWolf":  # white ruff, a fang on a chest chain, wine lining
        parts += rising_ruff("Ruff", c["fur"])
        parts.append(kit.conduit("FangChain", [(-0.28, FRONT - 0.02, 0.44), (0.0, FRONT - 0.05, 0.1), (0.28, FRONT - 0.02, 0.44)], radius=0.012, family=c["fit"]))
        parts.append(tooth("ChainFang", (0.0, FRONT - 0.06, 0.12), 0.24, 0.045))
        parts += strap_row("Strap", c["trim"], c["fit"], (-0.22, -0.32))
    else:  # Moonmarked: collar over the mouth, silver-blue capelet with a phase disc, moon-phase stitching
        parts += [collar("Collar", c["coat"], 0.92, 2, 358, 0.03)] + capelet("Capelet", c["fur"], c["trim"], 0.1, 1) + strap_row("Strap", c["trim"], c["fit"], (-0.3,))
        parts += [dome(f"CollarPhase{i}", "Cloth#C8D0DC", (0.0, -(NECK[1] + 0.06), z), 0.03, "front", 0.01, 8) for i, z in enumerate((0.56, 0.66, 0.76, 0.86))]
        parts += clasp("moon", (0.0, FRONT - 0.1, 0.28), TIN)
        parts += [dome(f"Phase{i}", "Cloth#C8D0DC", (x, FRONT - 0.008, -0.14), 0.035, "front", 0.01, 8) for i, x in enumerate((-0.36, -0.24, 0.24, 0.36))]  # phase stitching
    return parts


def sleeve(c, cuff=False):
    """The coat sleeve on the upper arm."""
    return [shell("Sleeve", c["coat"], [(H - 0.02, -0.5), (H + 0.005, -0.3), (H + 0.01, 0.3), (H - 0.04, 0.5)]), band("Seam", c["trim"], 0.38, H + 0.012, 0.02)]


def hunt_pauldron(pelt, left=False):
    c = COAT[pelt]
    parts = sleeve(c)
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
    if pelt == "Wolf":  # two tiers of grey fur
        return parts + locks("FurTop", c["fur"], 0.64, 0.42, 10, 0.3, 180, 360, droop=0.8, blocky=True) + locks("FurLow", c["fur"], 0.36, H + 0.06, 10, 0.28, 180, 360, droop=0.9, seed=2, blocky=True)
    if pelt == "Bear":  # the bear mantle: a heavy pelt that adds about 0.3 studs of shoulder width
        parts += [shell("Mantle", c["fur"], [(0.2, 0.72), (0.5, 0.68), (H + 0.3, 0.46), (H + 0.32, 0.12), (H + 0.26, 0.1)])]
        return parts + locks("Fur", c["fur"], 0.66, 0.5, 11, 0.42, 180, 360, droop=0.8, blocky=True) + locks("FurLow", c["fur"], 0.3, H + 0.26, 11, 0.28, 180, 360, droop=0.9, seed=3, blocky=True)
    if pelt == "AlphaWolf":
        return parts + kit.pauldron("Cape", c["coat"], c["trim"], layers=1, top=0.64, drop=0.18, reach=0.12) + locks("Fur", c["coat"], 0.62, 0.44, 9, 0.32, 190, 350, blocky=True)
    return parts + kit.pauldron("Cape", c["fur"], c["trim"], layers=1, top=0.64, drop=0.18, reach=0.12)  # Moonmarked


def hunt_bracer(pelt):
    c = COAT[pelt]
    return [shell("Sleeve", c["coat"], [(H - 0.02, -0.44), (H, 0.0), (H + 0.005, 0.5)]),
            shell("Cuff", c["lining"], [(H, -0.46), (H + 0.05, -0.42), (H + 0.06, -0.12), (H + 0.02, -0.1)]),
            band("CuffStrap", c["trim"], -0.26, H + 0.065, 0.05)] + kit.rivets("CuffBuckle", c["fit"], [(0.0, -(H + 0.08), -0.26)], 0.03) + \
        [block(f"ElbowCrease{i}", c["trim"], (-0.2, -(H + 0.008), 0.4 - 0.06 * i), (0.2, -(H + 0.008), 0.38 - 0.06 * i), (0.008, 0.006), side=(0, 0, 1), c=0.1) for i in range(2)]


def hunt_glove(pelt):
    c = COAT[pelt]
    dark = "Leather#2E2824"
    return [shell("Hand", dark, [(H * 0.6, -0.56), (H - 0.03, -0.4), (H, 0.1), (H - 0.02, 0.5)]),
            shell("Gauntlet", dark, [(H - 0.03, 0.4), (H + 0.03, 0.6), (H + 0.12, 1.5), (H + 0.1, 1.52), (H - 0.03, 0.6)]),
            band("Strap", c["trim"], 0.8, H + 0.06, 0.06), band("CuffEdge", c["trim"], 1.48, H + 0.125, 0.04)]


def hunt_greave(pelt):
    """A tall riding boot's shaft to the knee, folded over at the top, buckled twice."""
    c = COAT[pelt]
    dark = "Leather#2E2824"
    parts = [shell("Shaft", dark, [(H - 0.03, -0.5), (H - 0.01, 0.0), (H + 0.01, 0.36), (H - 0.02, 0.4)]),
             shell("Fold", c["trim"], [(H + 0.0, 0.34), (H + 0.05, 0.38), (H + 0.06, 0.56), (H + 0.02, 0.58)])]
    for i, z in enumerate((-0.2, 0.12)):
        parts += [band(f"Strap{i}", c["trim"], z, H + 0.012, 0.045)] + kit.rivets(f"Buckle{i}", c["fit"], [(H + 0.03, 0.0, z)], 0.028, "out")
    return parts


def hunt_boot(pelt):
    c = COAT[pelt]
    return boot("Leather#2E2824", c["trim"]) + [band("Buckle", c["fit"], 0.3, H + 0.01, 0.03)]


# --- headwear: the animal shows here ---
def crown(name, family, top=0.72, low=0.1, r=R + 0.02):
    return forge.lathe(name, family, [(r, low), (r + 0.01, 0.36), (r * 0.86, top - 0.08), (r * 0.5, top), (0, top + 0.01)], 16)


def soft_brim(name, family, z, reach, droop=0.06):
    return forge.lathe("Soft" + name, family, [(R - 0.02, z + 0.01), (R + reach * 0.5, z - droop * 0.3), (R + reach, z - droop), (R + reach, z - droop - 0.024), (R - 0.02, z - 0.022)], 24)


def muzzle_mask(name, family, trim, white=False):
    """A faceted wolf's muzzle worn over the mouth and nose, strapped round the head."""
    parts = [wall(name, family, -66, 66, -0.46, -0.06, R + 0.02, 12),
             block(name + "Snout", family, (0, -(R + 0.03), -0.12), (0, -(R + 0.32), -0.22), (0.2, 0.13), (0.1, 0.08), side=(1, 0, 0), c=0.3),
             block(name + "Nose", "Leather#1E1A1A", (0, -(R + 0.3), -0.16), (0, -(R + 0.35), -0.17), (0.08, 0.05), side=(1, 0, 0), c=0.3),
             band(name + "Strap", trim, -0.1, R - 0.01, 0.05)]
    for s in (-1, 1):
        parts.append(block(f"{name}Lip{s}", "Leather#1E1A1A", (s * 0.19, -(R + 0.06), -0.24), (s * 0.1, -(R + 0.3), -0.29), (0.012, 0.014), side=(0, 0, 1), c=0.2))
        parts.append(tooth(f"{name}Fang{s}", (s * 0.12, -(R + 0.25), -0.28), 0.09, 0.022))
    return parts


def hunt_helm(pelt):
    c = COAT[pelt]
    if pelt == "Hare":  # a cap with long hare-ear flaps, the peak short
        parts = [crown("Cap", c["coat"], 0.7), forge.arc("Peak", c["trim"], R + 0.02, -55, 55, [(0.16, 0.0), (0.12, 0.2), (0.1, 0.2), (0.14, 0.0)], 8)]
        for s in (-1, 1):
            parts.append(block(f"EarFlap{s}", c["fur"], (s * (R + 0.04), 0.04, 0.3), (s * (R + 0.08), 0.12, -0.62), (0.14, 0.03), (0.06, 0.02), side=(0, 1, 0), c=0.3))
            parts.append(block(f"EarFlapIn{s}", "Vellum#C89488", (s * (R + 0.0), 0.04, 0.24), (s * (R + 0.04), 0.1, -0.5), (0.08, 0.012), (0.03, 0.01), side=(0, 1, 0), c=0.3))
        return parts
    if pelt == "Deer":  # a soft brim hat, a band set with stag tines
        parts = [crown("Crown", c["coat"], 0.82, 0.1), soft_brim("Brim", c["coat"], 0.16, 0.34, 0.08), band("Band", c["trim"], 0.24, R + 0.02, 0.07)]
        for s in (-1, 1):
            for i, (lean, up) in enumerate(((0.06, 0.24), (0.12, 0.2))):  # tines about a quarter stud
                base = (s * (R + 0.02), 0.08 + i * 0.12, 0.26)
                parts.append(forge.sweep(f"Tine{s}{i}", BONE, chamf(0.3), [base, (base[0] + s * lean, base[1] + 0.05, base[2] + up * 0.6), (base[0] + s * lean * 1.5, base[1] + 0.1, base[2] + up)], [(0.036, 0.034), (0.026, 0.024), (0.006, 0.006)], side=(0, 1, 0)))
        return parts
    if pelt == "Boar":  # a close cap of oxblood leather crested with bristles, cheek guards
        parts = [forge.lathe("Cap", c["coat"], [(R + 0.02, 0.04), (R + 0.04, 0.3), (R + 0.02, 0.5), (R * 0.7, 0.58), (0, 0.6)], 16), band("CapEdge", c["trim"], 0.06, R + 0.045, 0.06),
                 forge.arc("Peak", c["trim"], R + 0.03, -50, 50, [(0.1, 0.0), (0.07, 0.16), (0.05, 0.16), (0.08, 0.0)], 8)]  # a low flat cap with a short peak
        parts += [block(f"Crest{i}", c["fur"], (0.0, y, 0.56), (0.0, y * 1.05, 0.84 - 0.2 * abs(y)), (0.024, 0.045), (0.004, 0.012), side=(1, 0, 0), c=0.2)
                  for i, y in enumerate((-0.36, -0.24, -0.12, 0.0, 0.12, 0.24, 0.36))]
        return parts + [wall(f"Cheek{s}", c["coat"], s * 62 - 14, s * 62 + 14, -0.4, 0.0, R + 0.02, 4) for s in (-1, 1)]
    if pelt == "Wolf":
        return muzzle_mask("Mask", c["coat"], c["trim"])
    if pelt == "Bear":  # a fur cap with ear guards, the bear's round ears on top
        parts = [crown("Cap", c["fur"], 0.78, 0.0, R + 0.05), band("CapRim", c["trim"], 0.04, R + 0.07, 0.08)]
        parts += [wall(f"Guard{s}", c["fur"], s * 90 - 34, s * 90 + 34, -0.5, 0.06, R + 0.05, 6) for s in (-1, 1)]
        return parts + beast_ear("EarL", c["fur"], "Vellum#8A6450", (-0.34, 0.06, 0.66), "round", 0.2, (0, 0), -1) + beast_ear("EarR", c["fur"], "Vellum#8A6450", (0.34, 0.06, 0.66), "round", 0.2, (0, 0), 1)
    if pelt == "AlphaWolf":  # the white-browed wolf mask: the white brow carries the wolf, no ears
        parts = muzzle_mask("Mask", c["coat"], c["trim"])
        parts += [wall("Brow", c["coat"], -70, 70, 0.04, 0.3, R + 0.02, 12), band("BrowStrap", c["trim"], 0.18, R + 0.005, 0.05)]
        parts += [block(f"WhiteBrow{s}", c["fur"], (s * 0.05, -(R + 0.06), 0.14), (s * 0.4, -(R - 0.02), 0.3), (0.07, 0.03), (0.04, 0.02), side=(0, 0, 1), c=0.3) for s in (-1, 1)]
        return parts
    # Moonmarked: a soft hat (the collar covers the mouth), a phase band
    parts = [crown("Crown", c["lining"], 0.78, 0.1), soft_brim("Brim", c["lining"], 0.16, 0.4, 0.12), band("Band", c["fur"], 0.24, R + 0.02, 0.06)]
    parts.append(forge.place(forge.arc("SoftBrimMoon", c["fur"], 0.13, -125, 125, [(-0.006, 0.0), (0.006, 0.0), (0.006, 0.05), (-0.006, 0.05)], 12), at=(R + 0.22, 0.0, 0.135), rot=(0, 0, 90)))  # the crescent cut in the brim
    return parts + [dome(f"BandPhase{i}", "Cloth#C8D0DC", (math.sin(math.radians(a)) * (R + 0.04), -math.cos(math.radians(a)) * (R + 0.04), 0.24), 0.035, a, 0.01, 8) for i, a in enumerate((-40, -20, 0, 20, 40))]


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
