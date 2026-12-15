"""Hide armour: one set per hunted pelt, sewn by leatherworkers.

Purpose: the hunting pelts (SkillConfig: hare, deer, boar, wolf, bear and the
rare alpha wolf and moonmarked pelts) each make a set that shows the animal it
came from: ears, antler tines, tusks, a wolf's or bear's head worn as a hood.
Pieces are strapped over the drawn underarmour like every other set.
Dependencies: forge.py, armour_forged.py, armour_fantasy.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, LEFT_ONLY, MIRRORED, SETS.
"""
from __future__ import annotations

import math

import fitting
import forge
from armour_fantasy import ARCH, tatters, tufts, wall
from armour_forged import R, band, boot, dome, glove, lame, neck, shell, spike
from armour_gothic import H

BONE, SINEW = "Bone", "Leather#3A2C22"
# Each pelt: fur (dyed cloth tufts), hide (dyed leather), trim (darker leather).
PELT = {  # hides are dyed Vellum (a pale skin): the Leather swatch is already dark brown and every dye only darkened it
    "Hare": ("Cloth#D8CCB4", "Vellum#C8B494", "Leather"),
    "Deer": ("Cloth#B07A4E", "Vellum#B88A60", "Leather"),
    "Boar": ("Cloth#5A4A3E", "Vellum#7A5C46", "Leather#8A7060"),
    "Wolf": ("Cloth#8E8A84", "Vellum#8A7866", "Leather"),
    "Bear": ("Cloth#5E4434", "Vellum#6E5240", "Leather#8A7060"),
    "AlphaWolf": ("Cloth#4E4A46", "Vellum#5A4E44", "Leather#6A5A50"),
    "Moonmarked": ("Cloth#E4E8F0", "Vellum#C8CCD8", "Leather#9A9EAE"),
}


def fringe(prefix, family, front, z, width=0.9, n=9, length=0.22):
    """A row of cut leather fringes hanging from a seam."""
    parts = []
    for i in range(n):
        x = (i + 0.5) / n * width - width / 2
        parts.append(forge.sweep(f"{prefix}{i}", family, [(-0.018, -0.006), (0.018, -0.006), (0.018, 0.006), (-0.018, 0.006)],
                                 [(x, front, z), (x + 0.01 * math.sin(i), front - 0.01, z - length)], [(1, 1), (0.4, 1)], side=(1, 0, 0)))
    return parts


def ear(name, family, at, lean, length=0.3, width=0.12):
    sec = [(-width, -0.02), (width, -0.02), (width * 0.8, 0.02), (-width * 0.8, 0.02)]
    x, y, z = at
    return forge.sweep(name, family, sec, [(x, y, z), (x + lean[0] * length * 0.5, y + lean[1] * length * 0.5, z + length * 0.5), (x + lean[0] * length, y + lean[1] * length, z + length)],
                       [(1, 1), (0.7, 1), (0, 1)], side=(0, 1, 0))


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


# Each beast's head, read from the pelt hoods it imitates (Elden Ring's Raging Wolf and
# Pelt of Ralva, Dark Souls' Fang Boar helm, Norse wolf-skin hoods): the upper skull sits
# on the crown, the snout juts forward over the brow, and the face shows under the upper teeth.
# snout = length, base/tip = (half width, half height) of the snout where it leaves the skull and at the nose.
BEAST = {
    "Wolf": dict(snout=0.66, drop=0.1, base=(0.42, 0.18), tip=(0.14, 0.1), ears="point", ear=0.34, teeth=4, fang=0.13, ruff=0.24, nose="pad", skull=1.0),
    "Bear": dict(snout=0.48, drop=0.05, base=(0.5, 0.21), tip=(0.27, 0.16), ears="round", ear=0.2, teeth=3, fang=0.1, ruff=0.26, nose="pad", skull=1.08),
    "Deer": dict(snout=0.5, drop=0.12, base=(0.34, 0.16), tip=(0.14, 0.12), ears="point", ear=0.24, lean=(0.9, 0.1), teeth=0, fang=0.0, ruff=0.0, nose="pad", skull=0.98),
    "Hare": dict(snout=0.26, drop=0.06, base=(0.36, 0.17), tip=(0.19, 0.13), ears="point", ear=0.62, lean=(0.15, 0.45), teeth=0, fang=0.0, ruff=0.14, nose="pad", skull=0.98, incisors=True),
    "Boar": dict(snout=0.6, drop=0.14, base=(0.46, 0.21), tip=(0.24, 0.2), ears="flop", ear=0.34, teeth=0, fang=0.0, ruff=0.0, nose="disc", skull=1.02, tusks=True),
}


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


def hood_back(family, s0):
    """The hood's pelt hanging behind and at the sides, flat slabs open in front for the face."""
    parts = [block("Pelt", family, (0, s0 - 0.05, 0.55), (0, s0 + 0.06, -0.5), (s0 * 0.95, 0.05), (s0 * 1.05, 0.05), side=(1, 0, 0), c=0.15)]
    for s in (-1, 1):
        parts.append(block(f"Flap{s}", family, (s * (s0 - 0.02), 0.12, 0.5), (s * (s0 + 0.06), 0.18, -0.48), (0.3, 0.05), (0.36, 0.05), side=(0, 1, 0), c=0.2))
    return parts


def animal_hood(fur, hide, kind="Wolf", alpha=False):
    """A beast's head worn over the crown, cut in flat facets like the horses: a boxy
    skull on the head, a tapering block of snout over the brow with the upper teeth
    framing the face, eyes and brows as inset slabs, the pelt hanging behind."""
    b = BEAST[kind]
    k = b["skull"]
    inner = "Vellum#C89488"  # the skin inside the ears and on the nose of a boar
    ink = "Leather#2A2224"
    s0 = R * k + 0.02  # the skull's half width
    top = 0.84
    parts = [forge.lathe("Scalp", fur, [(R + 0.03, 0.1), (s0 + 0.03, 0.4), (s0 - 0.02, 0.62), (s0 - 0.17, top), (0, top)], 8, square=10),
             ] + hood_back(fur, s0)
    (bw, bh), (tw, th) = b["base"], b["tip"]
    under = 0.5  # the snout's underside meets the face here, at the top of the head
    y0, y1 = -(s0 - 0.25), -(s0 + b["snout"])
    path = [(0, y0, under + bh), (0, -s0 - 0.03, under + bh - 0.01), (0, y1, under + th - b["drop"])]
    sizes = [(bw, bh), (bw * 0.96, bh * 0.98), (tw, th)]
    parts.append(forge.sweep("Snout", fur, chamf(0.3), path, sizes, side=(1, 0, 0)))
    parts.append(block("Bridge", fur, (0, y0, under + bh * 2 - 0.02), (0, y1 * 0.7, under + bh * 2 - 0.06 - b["drop"] * 0.6), (bw * 0.55, 0.04), (tw * 0.8, 0.03), side=(1, 0, 0)))
    tip = path[-1]
    if b["nose"] == "disc":  # a boar's flat snout end with two nostrils
        parts.append(block("Nose", inner, (0, tip[1] + 0.02, tip[2]), (0, tip[1] - 0.05, tip[2]), (tw * 1.05, th * 1.0), side=(1, 0, 0), c=0.35))
        parts += [block(f"Nostril{s}", ink, (s * tw * 0.4, tip[1] - 0.04, tip[2]), (s * tw * 0.4, tip[1] - 0.07, tip[2]), (tw * 0.18, th * 0.3), side=(1, 0, 0), c=0.3) for s in (-1, 1)]
    else:  # a dark nose block on the end, a little wider than the snout's tip
        parts.append(block("Nose", ink, (0, tip[1] + 0.06, tip[2] + th * 0.45), (0, tip[1] - 0.04, tip[2] + th * 0.35), (tw * 0.9, th * 0.55), (tw * 0.95, th * 0.6), side=(1, 0, 0)))
    for s in (-1, 1):
        ey, ez = -s0 - 0.01, under + bh * 1.25
        ex = s * (bw * 0.96 + 0.005)
        # the eye: a dark slab on the side of the head where the snout leaves the skull, a brow block over it
        parts.append(block(f"Eye{s}", "Obsidian", (ex - s * 0.02, ey + 0.05, ez), (ex + s * 0.012, ey - 0.07, ez - 0.01), (0.05, 0.02), (0.042, 0.02), side=(0, 0, 1), c=0.25))
        parts.append(block(f"Glint{s}", "Bone", (ex + s * 0.012, ey - 0.045, ez + 0.02), (ex + s * 0.02, ey - 0.065, ez + 0.02), (0.012, 0.012), side=(0, 0, 1), c=0.2))
        parts.append(block(f"Brow{s}", fur, (s * (bw - 0.02), ey + 0.07, ez + 0.075), (s * (bw - 0.01), ey - 0.1, ez + 0.065), (0.03, 0.06), side=(0, 0, 1), c=0.25))
        parts += beast_ear(f"Ear{s}", fur, inner, (s * s0 * 0.6, 0.02, top - 0.04), b["ears"], b["ear"] * (1.15 if alpha else 1.0), b.get("lean", (0.12, 0.1)), s)
        # the dark mouth line along each side of the upper jaw
        parts.append(block(f"Lip{s}", ink, (s * (bw * 0.96 + 0.004), -s0 - 0.04, under + 0.03), (s * (tw + 0.004), y1 + 0.06, under + 0.03 - b["drop"] * 0.8), (0.012, 0.016), side=(0, 0, 1), c=0.2))
        for t in range(b["teeth"]):  # the upper teeth, a row along each side of the jaw, fangs at the front corners
            f = (t + 1) / (b["teeth"] + 1)
            ty = -s0 - 0.04 + (y1 + 0.08 + s0 + 0.04) * f
            tx = s * (bw + (tw - bw) * f) * 0.82
            tz = under + 0.01 - b["drop"] * f
            big = t == b["teeth"] - 1
            parts.append(tooth(f"Tooth{s}{t}", (tx, ty, tz), b["fang"] * (1.0 if big else 0.4), 0.028 if big else 0.018))
        if b.get("tusks"):  # tusks curl up out of the jaw
            qy, qz = y1 + 0.16, under + 0.02 - b["drop"] * 0.75
            q = [(s * (tw + 0.04), qy, qz - 0.02), (s * (tw + 0.1), qy - 0.05, qz + 0.06), (s * (tw + 0.08), qy - 0.09, qz + 0.2)]
            parts.append(forge.sweep(f"Tusk{s}", BONE, chamf(0.3), q, [(0.035, 0.035), (0.028, 0.028), (0.006, 0.006)], side=(0, 1, 0)))
    if b.get("incisors"):  # a hare's two front teeth under the nose
        parts += [block(f"Incisor{s}", BONE, (s * 0.035, tip[1] + 0.03, under + 0.03 - b["drop"]), (s * 0.035, tip[1] + 0.03, under - 0.07 - b["drop"]), (0.03, 0.012), side=(1, 0, 0), c=0.2) for s in (-1, 1)]
    if b["ruff"]:  # cheek fur sweeping back from the jaw, cut in slabs
        r = b["ruff"] * (1.3 if alpha else 1.0)
        parts += locks("RuffL", fur, 0.36, s0, 5, r * 1.6, 40, 120, 0.5, blocky=True) + locks("RuffR", fur, 0.36, s0, 5, r * 1.6, 240, 320, 0.5, 1, blocky=True)
    parts.append(neck("Collar", hide, R + 0.04))
    return parts


def jerkin(hide, trim, z_low=-0.5):
    return [shell("Jerkin", hide, [(0.5, z_low), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]), band("Belt", trim, -0.38, H + 0.012, 0.1)]


def laces(prefix, family, front, zs):
    return [forge.sweep(f"{prefix}{i}", family, [(-0.008, -0.006), (0.008, -0.006), (0.008, 0.006), (-0.008, 0.006)], [(-0.06, front - 0.006, z), (0.06, front - 0.006, z + 0.07)], side=(0, 0, 1)) for i, z in enumerate(zs)]


def wraps(fam, zs, r=H - 0.01):
    return [band(f"Wrap{i}", fam, z, r, 0.08) for i, z in enumerate(zs)]


# --- Hare: light and quick; a pale fur hood with long ears laid back ---
def hare_helm():
    fur, hide, trim = PELT["Hare"]
    return animal_hood(fur, hide, "Hare")


def hare_torso():
    fur, hide, trim = PELT["Hare"]
    return jerkin(hide, trim) + locks("Trim", fur, 0.54, 0.4, 14, 0.18) + laces("Lace", trim, -(H + 0.01), (-0.2, 0.0, 0.2))


def hare_pauldron():
    fur, hide, trim = PELT["Hare"]
    return [lame("Pad", hide, 0.56, 0.3, 0.42, H + 0.02)] + tufts("Fur", fur, 0.36, 0.56, 6, 0.08, 220, 320)


def hare_bracer():
    return wraps(PELT["Hare"][1], (-0.3, -0.1, 0.1, 0.25))


def hare_glove():
    return [shell("Mitt", PELT["Hare"][1], [(H * 0.6, -0.3), (H - 0.03, -0.2), (H, 0.1), (H - 0.02, 0.5)]), band("Cuff", PELT["Hare"][0], 0.55, H + 0.02, 0.12)]


def hare_greave():
    return wraps(PELT["Hare"][1], (-0.35, -0.15, 0.05, 0.25), H - 0.02)


def hare_boot():
    fur, hide, trim = PELT["Hare"]
    return boot(hide, trim) + tufts("Fur", fur, H, 0.55, 10, 0.08)


# --- Deer: the stalker's buckskin; a hood crowned with antler tines, fringed seams ---
def deer_helm():
    fur, hide, trim = PELT["Deer"]
    parts = animal_hood(fur, hide, "Deer")
    ring = [(x * 0.04, y * 0.04) for x, y in chamf(0.3)]
    for s in (-1, 1):  # antlers: a beam with two tines, growing from the brow behind the ears
        beam = [(s * 0.24, -0.08, 0.8), (s * 0.42, -0.02, 1.02), (s * 0.56, 0.06, 1.28), (s * 0.56, 0.16, 1.52)]
        parts.append(forge.sweep(f"Beam{s}", BONE, ring, beam, [(1.2, 1.2), (1, 1), (0.8, 0.8), (0.2, 0.2)], side=(0, 1, 0)))
        for t, (i, lean) in enumerate(((1, -0.2), (2, -0.25))):
            bx, by, bz = beam[i]
            parts.append(forge.sweep(f"Tine{s}{t}", BONE, ring, [(bx, by, bz), (bx + s * 0.05, by + lean, bz + 0.2)], [(0.7, 0.7), (0.1, 0.1)], side=(0, 1, 0)))
    return parts


def deer_torso():
    fur, hide, trim = PELT["Deer"]
    front = -(H + 0.012)
    return jerkin(hide, trim) + fringe("Fringe", hide, front - 0.005, 0.22) + laces("Lace", trim, front, (-0.25, -0.08, 0.09)) + \
        [forge.sweep("Strap", trim, [(-0.04, -0.01), (0.04, -0.01), (0.04, 0.01), (-0.04, 0.01)], [(-0.42, front - 0.012, 0.42), (0.0, front - 0.02, 0.0), (0.42, front - 0.012, -0.44)], side=(0.7, 0, 0.7))]


def deer_pauldron():
    fur, hide, trim = PELT["Deer"]
    return [lame("Cape", hide, 0.6, 0.2, 0.42, H + 0.05)] + fringe("Fringe", hide, -(H + 0.05), 0.2, 0.8, 7, 0.16)


def deer_bracer():
    fur, hide, trim = PELT["Deer"]
    return [shell("Sleeve", hide, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)])] + laces("Lace", trim, -(H), (-0.3, -0.1, 0.1))


def deer_glove():
    return glove(PELT["Deer"][1], 0.9) + fringe("Fringe", PELT["Deer"][1], -(H + 0.03), 0.85, 0.8, 6, 0.14)


def deer_greave():
    fur, hide, trim = PELT["Deer"]
    return [shell("Legging", hide, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)])] + fringe("Fringe", hide, H + 0.0, 0.3, 0.6, 5, 0.6)


def deer_boot():
    fur, hide, trim = PELT["Deer"]
    return boot(hide, trim) + [band("Wrap", trim, 0.35, H + 0.005, 0.1)]


# --- Boar: the brigand's bristled hide; a boar mask with tusks, a bristle crest ---
def boar_helm():
    fur, hide, trim = PELT["Boar"]
    parts = animal_hood(fur, hide, "Boar")
    parts += [spike(f"Bristle{i}", fur, (0, -0.3 + i * 0.12, 0.7 - abs(i - 3) * 0.03), (-20 + i * 8, 0, 0), length=0.22, base=0.04) for i in range(7)]
    return parts


def boar_torso():
    fur, hide, trim = PELT["Boar"]
    front = -(H + 0.02)
    parts = jerkin(hide, trim) + [shell("Plate", hide, [(H + 0.005, -0.2), (H + 0.03, 0.0), (H + 0.035, 0.3), (0.5, 0.42), (H + 0.01, 0.4)])]
    parts += [spike(f"Ridge{i}", fur, (0, H + 0.03, 0.4 - i * 0.12), (-110, 0, 0), length=0.16, base=0.035) for i in range(7)]
    parts += [forge.sweep(f"Toggle{i}", BONE, [(-0.015, -0.015), (0.015, -0.015), (0.015, 0.015), (-0.015, 0.015)], [(-0.07, front - 0.02, 0.3 - i * 0.18), (0.07, front - 0.02, 0.3 - i * 0.18)], [(0.5, 0.5), (1, 1)], side=(0, 0, 1)) for i in range(3)]
    return parts


def boar_pauldron():
    fur, hide, trim = PELT["Boar"]
    return [lame("Cap", hide, 0.62, 0.3, 0.42, H + 0.06), lame("Lame", hide, 0.32, 0.08, H + 0.04, H + 0.05)] + \
        [spike(f"Bristle{i}", fur, (0.25, -0.25 + i * 0.1, 0.58), (0, 40, 0), length=0.16, base=0.03) for i in range(6)]


def boar_bracer():
    fur, hide, trim = PELT["Boar"]
    return [shell("Bracer", hide, [(H - 0.02, -0.42), (H + 0.01, -0.2), (H + 0.02, 0.2), (H, 0.3)])] + [spike(f"Tusk{i}", BONE, (H + 0.02, 0, -0.25 + i * 0.2), (0, 80, 0), length=0.12, base=0.03) for i in range(3)]


def boar_glove():
    return glove(PELT["Boar"][1], 0.85)


def boar_greave():
    fur, hide, trim = PELT["Boar"]
    return [shell("Greave", hide, [(H - 0.04, -0.46), (H - 0.01, -0.2), (H + 0.02, 0.2), (H, 0.4)])] + tufts("Fur", fur, H, 0.42, 8, 0.1)


def boar_boot():
    fur, hide, trim = PELT["Boar"]
    return boot(hide, trim) + [band("Wrap", trim, 0.3, H + 0.005, 0.12)]


# --- Wolf, Alpha Wolf, Moonmarked: the wolf's head hood and a pelt mantle ---
def wolf_set(kind):
    fur, hide, trim = PELT[kind]
    alpha, moon = kind == "AlphaWolf", kind == "Moonmarked"

    def helm():
        parts = animal_hood(fur, hide, "Wolf", alpha)
        if moon:  # Aranyi's crescent on the brow
            parts.append(forge.place(forge.arc("Crescent", "Silver", 0.1, -120, 120, [(-0.012, 0.0), (0.012, 0.0), (0.012, 0.025), (-0.012, 0.025)], 10), at=(0, -(R + 0.02), 0.86), rot=(90, 0, 0)))
        return parts

    def torso():
        front = -(H + 0.02)
        parts = jerkin(hide, trim) + locks("Mantle", fur, 0.54, 0.4, 18, 0.34 if alpha else 0.28)
        parts += tatters("Pelt", fur, H + 0.06, 0.44, [2.4, 2.9, 3.1, 2.9, 2.4], width=0.96)
        if alpha:  # a necklace of fangs
            parts += [spike(f"Fang{i}", BONE, (-0.3 + i * 0.1, front - 0.03, 0.36 - 0.12 * math.sin(math.pi * i / 6)), (180, 0, 0), length=0.12, base=0.025) for i in range(7)]
        if moon:
            parts.append(forge.place(forge.arc("Moon", "Silver", 0.16, -130, 130, [(-0.02, 0.0), (0.02, 0.0), (0.02, 0.03), (-0.02, 0.03)], 12), at=(0, front - 0.02, 0.12), rot=(90, 0, 0)))
        return parts

    def pauldron():
        return [lame("Pad", hide, 0.58, 0.28, 0.42, H + 0.04)] + locks("Fur", fur, 0.58, 0.42, 9, 0.3 if alpha else 0.24, 190, 350)

    def bracer():
        return [shell("Bracer", hide, [(H - 0.02, -0.42), (H, 0.0), (H + 0.01, 0.3)])] + wraps(trim, (-0.32, 0.22), H + 0.01)

    def glove_():
        parts = glove(hide, 0.85)
        return parts + [spike(f"Claw{i}", BONE, (0, -0.3 + i * 0.2, -0.56), (180, 0, 0), length=0.12, base=0.03) for i in range(4)] if (alpha or moon) else parts

    def greave():
        return [shell("Greave", hide, [(H - 0.04, -0.46), (H - 0.01, 0.0), (H, 0.4)])] + wraps(trim, (-0.3, 0.1), H)

    def boot_():
        return boot(hide, trim) + tufts("Fur", fur, H, 0.55, 10, 0.1)

    return {"Helm": helm, "Torso": torso, "Pauldron": pauldron, "Bracer": bracer, "Glove": glove_, "Greave": greave, "Boot": boot_}


# --- Bear: the berserker; a bear's skull and scalp as a helm, a heavy pelt, claws ---
def bear_helm():
    fur, hide, trim = PELT["Bear"]
    parts = animal_hood(fur, hide, "Bear")
    return parts


def bear_torso():
    fur, hide, trim = PELT["Bear"]
    front = -(H + 0.02)
    parts = jerkin(hide, trim) + locks("Mantle", fur, 0.54, 0.42, 20, 0.38) + locks("Mantle2", fur, 0.4, 0.5, 12, 0.3, 100, 260, seed=2)
    parts += tatters("Pelt", fur, H + 0.07, 0.44, [2.8, 3.2, 3.4, 3.2, 2.8], width=1.0)
    parts += [spike(f"Claw{i}", BONE, (-0.24 + i * 0.12, front - 0.03, 0.3 - 0.08 * math.sin(math.pi * i / 4)), (180, 0, 0), length=0.16, base=0.035) for i in range(5)]
    return parts


def bear_pauldron():
    fur, hide, trim = PELT["Bear"]
    return [lame("Pad", hide, 0.62, 0.2, 0.42, H + 0.08)] + locks("Fur", fur, 0.6, 0.44, 11, 0.34, 170, 370)


def bear_bracer():
    return wolf_set("Bear")["Bracer"]()


def bear_glove():
    parts = glove(PELT["Bear"][1], 0.9)
    return parts + [spike(f"Claw{i}", BONE, (0, -0.3 + i * 0.2, -0.56), (190, 0, 0), length=0.2, base=0.04) for i in range(4)]


def bear_greave():
    fur, hide, trim = PELT["Bear"]
    return [shell("Greave", hide, [(H - 0.03, -0.46), (H, 0.0), (H + 0.02, 0.4)])] + tufts("Fur", fur, H + 0.02, 0.42, 10, 0.12)


def bear_boot():
    fur, hide, trim = PELT["Bear"]
    return boot(hide, trim, toe=1.05) + tufts("Fur", fur, H + 0.02, 0.5, 12, 0.13)


SETS = list(PELT)
PART_OF = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "Bracer": "LowerArm", "Glove": "Hand", "Greave": "LowerLeg", "Boot": "Foot"}
ITEMS, UNIT_OF = {}, {}
for _style in SETS:
    _wolf = wolf_set(_style) if _style in ("Wolf", "AlphaWolf", "Moonmarked") else None
    for _piece, _part in PART_OF.items():
        _builder = _wolf[_piece] if _wolf else globals().get(f"{_style.lower()}_{_piece.lower()}")
        if _builder:
            ITEMS[_style + _piece], UNIT_OF[_style + _piece] = _builder, _part
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
HINGES: dict = {}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY: list[str] = []
MIRRORED = [name for name in ITEMS if name.endswith(("Pauldron", "Bracer", "Glove", "Greave"))]
