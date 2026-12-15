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


def animal_hood(fur, hide, snout=0.35, ear_len=0.28, ear_lean=(0.15, 0.05), brow=0.32, teeth=0):
    """A beast's head worn on top of the head: its skull sits over the crown, its
    muzzle juts out over the brow and shades the eyes, the pelt falls down the back."""
    top = 0.94
    parts = [forge.lathe("Scalp", fur, [(R + 0.04, 0.12), (R + 0.06, 0.4), (R * 0.95, 0.66), (R * 0.72, 0.84), (R * 0.36, top - 0.02), (0, top)], 16),
             wall("Mane", fur, 50, 310, -0.5, 0.2, R + 0.04, 16)]
    base_z = 0.62  # the muzzle springs from the brow of the worn skull
    muzzle = [(-0.24, -0.13), (0.24, -0.13), (0.2, 0.12), (-0.2, 0.12)]
    parts.append(forge.sweep("Muzzle", fur, muzzle, [(0, -(R - 0.12), base_z + 0.06), (0, -(R + snout * 0.5), base_z - 0.02), (0, -(R + snout), base_z - 0.1)],
                             [(1, 1.15), (0.78, 0.85), (0.46, 0.5)], side=(1, 0, 0)))
    parts.append(dome("Nose", "Leather#3A3030", (0, -(R + snout + 0.02), base_z - 0.08), 0.07, "front", 0.04, 8))
    for s in (-1, 1):
        parts.append(ear(f"Ear{s}", fur, (s * 0.3, -0.02, 0.8), (s * ear_lean[0], ear_lean[1]), ear_len, 0.13))
        parts.append(dome(f"Eye{s}", "Obsidian", (s * 0.2, -(R + 0.02), base_z + 0.04), 0.04, "front", 0.025, 6))
        for t in range(teeth):
            parts.append(spike(f"Fang{s}{t}", BONE, (s * (0.1 - t * 0.04), -(R + snout - 0.04 - t * 0.1), base_z - 0.2), (180, 0, 0), length=0.12 - t * 0.03, base=0.03))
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
    for s in (-1, 1):  # long ears, laid back along the head
        parts.append(forge.sweep(f"Ear{s}", fur, [(-0.08, -0.02), (0.08, -0.02), (0.06, 0.02), (-0.06, 0.02)], [(s * 0.2, 0.0, 0.62), (s * 0.26, 0.35, 0.7), (s * 0.28, 0.7, 0.55)], [(1, 1), (1.1, 1), (0, 1)], side=(1, 0, 0)))
    return parts


def hare_torso():
    fur, hide, trim = PELT["Hare"]
    return jerkin(hide, trim) + tufts("Trim", fur, 0.44, 0.56, 12, 0.12) + laces("Lace", trim, -(H + 0.01), (-0.2, 0.0, 0.2))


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
    parts = animal_hood(fur, hide, snout=0.28, ear_len=0.2, ear_lean=(0.35, 0.1), brow=0.3)
    for s in (-1, 1):
        parts.append(forge.sweep(f"Tusk{s}", BONE, [(-0.03, -0.03), (0.03, -0.03), (0.03, 0.03), (-0.03, 0.03)], [(s * 0.12, -(R + 0.18), 0.2), (s * 0.2, -(R + 0.24), 0.32), (s * 0.18, -(R + 0.22), 0.44)], [(1, 1), (0.7, 0.7), (0, 0)], side=(1, 0, 0)))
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
        parts = animal_hood(fur, hide, snout=0.42, ear_len=0.3, ear_lean=(0.12, 0.08), brow=0.34, teeth=2)
        if alpha:
            parts += tufts("Ruff", fur, R + 0.08, 0.2, 10, 0.12, 60, 300)
        if moon:  # Aranyi's crescent on the brow
            parts.append(forge.place(forge.arc("Crescent", "Silver", 0.1, -120, 120, [(-0.012, 0.0), (0.012, 0.0), (0.012, 0.025), (-0.012, 0.025)], 10), at=(0, -(R + 0.08), 0.62), rot=(90, 0, 0)))
        return parts

    def torso():
        front = -(H + 0.02)
        parts = jerkin(hide, trim) + tufts("Mantle", fur, 0.46, 0.56, 16, 0.2 if alpha else 0.17)
        parts += tatters("Pelt", fur, H + 0.06, 0.44, [2.4, 2.9, 3.1, 2.9, 2.4], width=0.96)
        if alpha:  # a necklace of fangs
            parts += [spike(f"Fang{i}", BONE, (-0.3 + i * 0.1, front - 0.03, 0.36 - 0.12 * math.sin(math.pi * i / 6)), (180, 0, 0), length=0.12, base=0.025) for i in range(7)]
        if moon:
            parts.append(forge.place(forge.arc("Moon", "Silver", 0.16, -130, 130, [(-0.02, 0.0), (0.02, 0.0), (0.02, 0.03), (-0.02, 0.03)], 12), at=(0, front - 0.02, 0.12), rot=(90, 0, 0)))
        return parts

    def pauldron():
        return [lame("Pad", hide, 0.58, 0.28, 0.42, H + 0.04)] + tufts("Fur", fur, 0.44, 0.58, 8, 0.17 if alpha else 0.14, 190, 350)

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
    parts = animal_hood(fur, hide, snout=0.4, ear_len=0.14, ear_lean=(0.3, 0.0), brow=0.36, teeth=2)
    parts.append(forge.lathe("Skull", BONE, [(0.22, 0.66), (0.2, 0.74), (0.1, 0.8), (0, 0.81)], 10))
    return parts


def bear_torso():
    fur, hide, trim = PELT["Bear"]
    front = -(H + 0.02)
    parts = jerkin(hide, trim) + tufts("Mantle", fur, 0.48, 0.56, 18, 0.22) + tufts("Mantle2", fur, 0.52, 0.4, 12, 0.18, 100, 260)
    parts += tatters("Pelt", fur, H + 0.07, 0.44, [2.8, 3.2, 3.4, 3.2, 2.8], width=1.0)
    parts += [spike(f"Claw{i}", BONE, (-0.24 + i * 0.12, front - 0.03, 0.3 - 0.08 * math.sin(math.pi * i / 4)), (180, 0, 0), length=0.16, base=0.035) for i in range(5)]
    return parts


def bear_pauldron():
    fur, hide, trim = PELT["Bear"]
    return [lame("Pad", hide, 0.62, 0.2, 0.42, H + 0.08)] + tufts("Fur", fur, 0.46, 0.6, 10, 0.22, 170, 370)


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
