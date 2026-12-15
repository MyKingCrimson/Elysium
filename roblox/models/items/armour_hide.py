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


# How each beast's head is shaped: muzzle length and drop, its width and height where it leaves
# the skull and at the nose, the ears (shape, size, lean), brow ridge, fangs or tusks, cheek ruff.
BEAST = {
    "Wolf": dict(snout=0.62, drop=0.14, base=(0.46, 0.34), tip=(0.13, 0.11), ears="point", ear=0.36, lean=(0.12, 0.1), brow=0.07, fangs=2, ruff=0.2, nose="pad", skull=0.98),
    "Bear": dict(snout=0.44, drop=0.08, base=(0.54, 0.4), tip=(0.22, 0.16), ears="round", ear=0.15, lean=(0.2, 0.0), brow=0.09, fangs=2, ruff=0.22, nose="pad", skull=1.06),
    "Boar": dict(snout=0.58, drop=0.2, base=(0.5, 0.38), tip=(0.2, 0.18), ears="flop", ear=0.26, lean=(0.5, -0.4), brow=0.07, fangs=0, ruff=0.0, nose="disc", skull=1.0, tusks=True),
}


def locks(prefix, fur, centre_z, radius, count, length, a0=0, a1=360, droop=0.6, seed=0):
    """Fur as tapered locks that lie back and down, not lumps: a ruff, a mane, a mantle."""
    parts = []
    for i in range(count):
        a = math.radians(a0 + (a1 - a0) * (i + 0.5) / count)
        jitter = 0.85 + 0.3 * abs(math.sin(i * 2.7 + seed))
        ox, oy = math.sin(a), -math.cos(a)
        start = (ox * radius, oy * radius, centre_z + 0.03 * math.sin(i * 1.3 + seed))
        mid = (ox * (radius + length * 0.45 * jitter), oy * (radius + length * 0.45 * jitter) + length * 0.15, start[2] - length * droop * 0.4 * jitter)
        end = (ox * (radius + length * 0.7 * jitter), oy * (radius + length * 0.7 * jitter) + length * 0.3, start[2] - length * droop * jitter)
        w = length * 0.28
        parts.append(forge.sweep(f"{prefix}{i}", fur, [(x * w, y * w * 0.45) for x, y in oval(6, 0.0)], [start, mid, end], [(1, 1), (0.75, 0.9), (0.0, 0.0)], side=(-oy, ox, 0)))
    return parts


def beast_ear(name, fur, inner, at, kind, size, lean, side):
    """An ear with a cupped front (inner skin) and a furred back."""
    x, y, z = at
    if kind == "round":
        outer = forge.lathe(name, fur, [(0, 0.03), (size * 0.8, 0.025), (size, 0.0), (size * 0.8, -0.02), (0, -0.025)], 10)
        cup = forge.lathe(name + "In", inner, [(0, 0.0), (size * 0.6, -0.005), (size * 0.7, -0.02), (0, -0.03)], 10)
        return [forge.place(o, at=(x, y - 0.02 * i, z + size * 0.4), rot=(80, 0, side * 15), scale=(1, 1, 1)) for i, o in enumerate((outer, cup))]
    cupped = [(-1, 0.0), (-0.6, -0.35), (0, -0.45), (0.6, -0.35), (1, 0.0), (0.6, 0.25), (0, 0.32), (-0.6, 0.25)]
    w = size * 0.42
    if kind == "flop":  # boar: ears that lean out and droop forward
        path = [(x, y, z), (x + side * size * 0.45, y - size * 0.2, z + size * 0.25), (x + side * size * 0.8, y - size * 0.55, z + size * 0.05)]
    else:  # wolf: tall pointed ears, a little apart and leaning back
        path = [(x, y, z), (x + side * lean[0] * size * 0.5, y + lean[1] * size * 0.5, z + size * 0.55), (x + side * lean[0] * size, y + lean[1] * size, z + size)]
    outer = forge.sweep(name, fur, [(cx * w, cy * 0.09) for cx, cy in cupped], path, [(1, 1), (0.75, 1), (0.0, 0.0)], side=(1, 0, 0))
    inner_path = [(px, py - 0.035, pz) for px, py, pz in path]
    cup = forge.sweep(name + "In", inner, [(cx * w * 0.6, cy * 0.04) for cx, cy in cupped], inner_path[:2] + [inner_path[2]], [(0.9, 1), (0.6, 1), (0.0, 0.0)], side=(1, 0, 0))
    return [outer, cup]


def animal_hood(fur, hide, kind="Wolf", alpha=False):
    """A beast's head worn over the crown: the skull sits on the head, the muzzle
    juts out over the brow and shades the eyes, the pelt falls down the back."""
    b = BEAST[kind]
    k = b["skull"]
    inner = "Vellum#C89488"  # the skin inside the ears and on the lips
    top = 0.96
    parts = [forge.lathe("Scalp", fur, [(R + 0.04, 0.12), (R * k + 0.07, 0.42), (R * k, 0.68), (R * 0.74 * k, 0.86), (R * 0.36 * k, top - 0.02), (0, top)], 18),
             wall("Mane", fur, 70, 290, -0.5, 0.3, R + 0.05, 16)]
    bz = 0.56  # the muzzle's underside line meets the face here, over the brow
    y0, y1 = -(R * k - 0.32), -(R * k + b["snout"])  # it grows out of the skull, so the forehead slopes into it
    (bw, bh), (tw, th) = b["base"], b["tip"]
    stations = 7
    path, scales = [], []
    for i in range(stations):
        t = i / (stations - 1)
        ease = t * t * (3 - 2 * t)
        path.append((0, y0 + (y1 - y0) * t, bz + 0.14 - b["drop"] * ease + 0.12 * (1 - t) ** 2))
        bulge = 1 + 0.1 * math.sin(math.pi * min(1.0, t * 1.4))  # full over the cheeks, narrow at the nose
        scales.append(((bw + (tw - bw) * ease) * bulge, (bh + (th - bh) * ease) * (1 + 0.15 * (1 - t))))
    parts.append(forge.sweep("Muzzle", fur, oval(16), path, scales, side=(1, 0, 0)))
    tip = path[-1]
    for s in (-1, 1):  # the dark line of the mouth along the lower jaw
        parts.append(forge.sweep(f"Lip{s}", "Leather#2A2224", [(-0.014, -0.014), (0.014, -0.014), (0.014, 0.014), (-0.014, 0.014)],
                                 [(s * sx * 0.86, py, pz - sy * 0.5) for (px, py, pz), (sx, sy) in zip(path[2:-1], scales[2:-1])], side=(0, 0, 1)))
    if b["nose"] == "disc":  # a boar's flat round snout end with two nostrils
        disc = forge.lathe("Nose", inner, [(0, 0.03), (tw * 0.95, 0.025), (tw, 0.0), (0, -0.01)], 14)
        parts.append(forge.place(disc, at=(0, tip[1] - 0.005, tip[2]), rot=(90, 0, 0), scale=(1, 0.85, 1)))
        parts += [dome(f"Nostril{s}", "Leather#2A2020", (s * tw * 0.35, tip[1] - 0.04, tip[2]), tw * 0.2, "front", 0.01, 6) for s in (-1, 1)]
    else:
        nose = forge.lathe("Nose", "Leather#2A2224", [(0, 0.07), (tw * 0.6, 0.06), (tw * 0.85, 0.0), (tw * 0.55, -0.06), (0, -0.07)], 12)
        parts.append(forge.place(nose, at=(0, tip[1] + 0.02, tip[2] + th * 0.5), rot=(90, 0, 0), scale=(1, 0.75, 1)))
    eye_t = 2
    (ex0, ey, ez0), (esx, esy) = path[eye_t], scales[eye_t]
    for s in (-1, 1):
        ex, ez = s * esx * 0.8, ez0 + esy * 0.42  # on the side of the head where the muzzle leaves it, under a brow
        rim = forge.lathe(f"Socket{s}", "Leather#2A2224", [(0, 0.02), (0.075, 0.015), (0.09, 0.0), (0, -0.01)], 10)
        parts.append(forge.place(rim, at=(ex, ey - 0.01, ez), rot=(90, 0, -s * 50)))
        eye = forge.lathe(f"Eye{s}", "Obsidian", [(0, 0.045), (0.045, 0.035), (0.06, 0.0), (0, -0.01)], 8)
        parts.append(forge.place(eye, at=(ex - s * 0.012, ey - 0.03, ez), rot=(90, 0, -s * 50)))
        parts += beast_ear(f"Ear{s}", fur, inner, (s * R * 0.55 * k, 0.0, 0.8), b["ears"], b["ear"] * (1.15 if alpha else 1.0), b["lean"], s)
        for t in range(b["fangs"]):  # fangs hang from the upper jaw at the corners of the mouth
            (fx, fy, fz), (fsx, fsy) = path[3 + t], scales[3 + t]
            parts.append(spike(f"Fang{s}{t}", BONE, (s * fsx * 0.55, fy, fz - fsy * 0.6), (180, 0, 0), length=0.14 - t * 0.04, base=0.035))
        if b.get("tusks"):
            (qx, qy, qz), (qsx, qsy) = path[4], scales[4]
            tusk = [(s * qsx * 0.85, qy, qz - qsy * 0.4), (s * (qsx + 0.07), qy - 0.05, qz + 0.02), (s * (qsx + 0.05), qy - 0.08, qz + 0.16)]
            parts.append(forge.sweep(f"Tusk{s}", BONE, oval(8, 0.0), tusk, [(0.04, 0.04), (0.032, 0.032), (0.0, 0.0)], side=(0, 1, 0)))
    if b["ruff"]:  # cheek fur sweeping back from the jaw
        r = b["ruff"] * (1.3 if alpha else 1.0)
        parts += locks("RuffL", fur, 0.32, R * k + 0.02, 6, r * 1.6, 35, 120, 0.5) + locks("RuffR", fur, 0.32, R * k + 0.02, 6, r * 1.6, 240, 325, 0.5, 1)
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
    parts = [forge.lathe("Hood", fur, [(R + 0.01, 0.1), (R, 0.3), (R * 0.82, 0.52), (R * 0.5, 0.66), (0, 0.72)], 16), wall("Back", fur, 48, 312, -0.5, 0.12, R + 0.01, 16),
             neck("Cowl", hide, R + 0.04)]
    for s in (-1, 1):  # long upright ears, leaning back, skin inside
        parts += beast_ear(f"Ear{s}", fur, "Vellum#C89488", (s * 0.2, 0.05, 0.62), "point", 0.62, (0.15, 0.45), s)
    return parts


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
    parts = [forge.lathe("Hood", hide, [(R + 0.01, 0.1), (R, 0.3), (R * 0.82, 0.52), (R * 0.5, 0.66), (0, 0.74)], 16), wall("Back", hide, 46, 314, -0.5, 0.12, R + 0.01, 16),
             wall("Peak", hide, -46, 46, 0.1, 0.24, R + 0.05, 8), neck("Cowl", fur, R + 0.05)]
    ring = [(math.cos(a) * 0.04, math.sin(a) * 0.04) for a in (math.radians(60 * i) for i in range(6))]
    for s in (-1, 1):  # antlers: a beam with three tines
        beam = [(s * 0.28, 0.0, 0.6), (s * 0.48, 0.05, 0.85), (s * 0.6, 0.12, 1.15), (s * 0.58, 0.22, 1.4)]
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
