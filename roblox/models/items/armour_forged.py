"""Forged armour: one set per smithing metal, each with its own silhouette.

Purpose: copper to adamantine no longer share one recoloured harness. Every
metal gets a set that reads as its own culture and weight class, slimmed to be
strapped on over the drawn underarmour (helm, torso, pauldrons, bracers,
gloves, greaves, boots). Each set carries gem sockets ("Gem" family = the
"_Tint" mesh), coloured in the game by the gem set into the piece.
Dependencies: forge.py, armour_gothic.py, armour_fantasy.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, LEFT_ONLY, MIRRORED, SETS.
"""
from __future__ import annotations

import math

import forge
from armour_fantasy import ARCH, spike, tatters, tufts, wall
from armour_gothic import BOXY, COVER, H, RIDGE

R = 0.57  # helm radius around a unit head
LEATHER, DARK, STRAPS = "Leather#7A5A40", "Leather#4A3A2E", "Leather#5E4632"
FUR_GREY, FUR_DARK = "Cloth#6A645C", "Cloth#3A2E24"
WINE, BLACK, LINEN, VELVET = "Cloth#6E2626", "Cloth#22201E", "Cloth#C8BCA4", "Cloth#3A1A22"
GEM = "Gem"  # pale and tinted in the game by the socketed gem (dark when the socket is empty)
GEM_SCALE = 1.5  # sockets read from across a fight
SQUARE = [(-0.5, -0.012), (0.5, -0.012), (0.5, 0.012), (-0.5, 0.012)]


# --- shared shapes, with the family passed in ---
def shell(name, family, profile, segments=16):
    covered = [(max(r, COVER) if r > 0.4 and -0.5 <= z <= 0.5 else r, z) for r, z in profile]
    return forge.lathe(name, family, covered, segments, square=BOXY)


def lame(name, family, z_top, z_bottom, r_top, r_bottom):
    return shell(name, family, [(r_top - 0.03, z_top), (r_top, z_top - 0.02), (r_bottom, z_bottom + 0.02), (r_bottom - 0.015, z_bottom), (r_bottom - 0.04, z_bottom)])


def band(name, family, z, r, height=0.05):
    return shell(name, family, [(r - 0.02, z - height / 2 - 0.01), (r + 0.012, z - height / 2), (r + 0.012, z + height / 2), (r - 0.02, z + height / 2 + 0.01)])


def rib(name, family, points, out=(0, -1, 0), scales=None):
    first, last = points[0], points[-1]
    along = (last[0] - first[0], last[1] - first[1], last[2] - first[2])
    ox, oy, oz = out
    side = (along[1] * oz - along[2] * oy, along[2] * ox - along[0] * oz, along[0] * oy - along[1] * ox)
    return forge.sweep(name, family, RIDGE, points, scales or [(0.6, 0.5)] + [(1, 1)] * (len(points) - 2) + [(0.6, 0.5)], side=side)


def dome(name, family, at, radius, facing, height=0.08, segments=10):
    """A domed disc (boss, cop, chest disc) facing -Y ("front"), +Y ("back") or +X ("out")."""
    d = forge.lathe(name, family, [(0, height), (radius * 0.5, height * 0.85), (radius * 0.9, height * 0.35), (radius, 0.0), (radius * 0.9, -0.02), (0, -0.02)], segments)
    rot = {"front": (90, 0, 0), "back": (-90, 0, 0), "out": (0, 90, 0), "in": (0, -90, 0), "up": (0, 0, 0)}[facing]
    return forge.place(d, at=at, rot=rot)


def socket(name, rim, at, radius, facing="front"):
    """A gem set in a raised bezel. The stone is the tinted mesh."""
    radius *= GEM_SCALE
    return [dome(name + "Bezel", rim, at, radius * 1.35, facing, 0.03, 10),
            dome(name, GEM, tuple(a + b for a, b in zip(at, {"front": (0, -0.02, 0), "back": (0, 0.02, 0), "out": (0.02, 0, 0), "in": (-0.02, 0, 0), "up": (0, 0, 0.02)}[facing])),
                 radius, facing, radius * 0.7, 8)]


def strap_x(name, family, front, z_top, z_bottom, width=0.08):
    """Two straps crossing on the chest (or back)."""
    sec = [(-width / 2, -0.012), (width / 2, -0.012), (width / 2, 0.012), (-width / 2, 0.012)]
    return [forge.sweep(f"{name}{s}", family, sec, [(-s * 0.42, front, z_top), (0, front - 0.012, (z_top + z_bottom) / 2), (s * 0.42, front, z_bottom)], side=(0.7, 0, s * 0.7))
            for s in (-1, 1)]


def vambrace(family, top=0.3, bottom=-0.42):
    return [shell("Vambrace", family, [(H - 0.03, bottom), (H - 0.02, bottom + 0.17), (H + 0.005, top - 0.12), (H - 0.01, top)])]


def gauntlet(family, cuff_top=1.0, flare=0.03, knuckles=2):
    parts = [shell("Hand", family, [(H * 0.6, -0.56), (H - 0.03, -0.4), (H, 0.1), (H - 0.02, 0.5)]),
             shell("Cuff", family, [(H - 0.03, 0.4), (H + 0.01, 0.6), (H + 0.01 + flare, cuff_top), (H - 0.01 + flare, cuff_top), (H - 0.04, 0.6)])]
    for i in range(knuckles):
        parts.append(lame(f"Knuckle{i}", family, -0.05 + i * 0.25, -0.3 + i * 0.22, H + 0.01, H + 0.02))
    return parts


def glove(family, cuff=0.85):
    return [shell("Hand", family, [(H * 0.6, -0.56), (H - 0.03, -0.4), (H, 0.1), (H - 0.02, 0.5)]),
            shell("Cuff", family, [(H - 0.03, 0.4), (H + 0.01, 0.55), (H + 0.03, cuff), (H + 0.01, cuff), (H - 0.04, 0.55)])]


def shin(family, top=0.36):
    return [shell("Greave", family, [(H - 0.05, -0.46), (H - 0.03, -0.25), (H + 0.01, top - 0.16), (H - 0.02, top)])]


def boot(family, sole=DARK, toe=1.0, point=0.0):
    """Round boot; `toe` stretches the foot, `point` draws the toe out to a tip."""
    stations = [(0.58, 1, 1), (0.0, 1, 1), (-0.5 * toe, 0.95, 0.8), (-0.85 * toe, 0.8, 0.55), (-0.97 * toe, 0.5, 0.3), (-1.0 * toe - point, 0, 0)]
    upper = forge.sweep("Upper", family, ARCH, [(0, y, -0.5 * (1 - sz)) for y, _, sz in stations], [(sx, sz) for _, sx, sz in stations], side=(1, 0, 0))
    tread = forge.sweep("Sole", sole, [(-H, -0.58), (H, -0.58), (H, -0.5), (-H, -0.5)], [(0, 0.6, 0), (0, -0.5, 0), (0, -0.98 * toe, 0)], [(1.02, 1), (1, 1), (0.6, 1)], side=(1, 0, 0))
    return [upper, tread]


def cuff_top(name, family, z0, z1, flare=0.06):
    return shell(name, family, [(H - 0.01, z0), (H + 0.02, z0 + 0.02), (H + 0.02 + flare, z1), (H + flare, z1)])


def scales_rows(prefix, family, rows, front, width=0.9, z_top=0.4, step=0.12, size=0.075, out=(0, -1, 0)):
    """Rows of overlapping scales on the front of a plate, each a small rounded tile."""
    parts = []
    for r in range(rows):
        n = int(width / (size * 1.6))
        for i in range(n):
            x = (i + 0.5 + (r % 2) * 0.5) / n * width - width / 2
            if abs(x) > width / 2:
                continue
            z = z_top - r * step
            tile = forge.lathe(f"{prefix}{r}_{i}", family, [(0, 0.02), (size * 0.8, 0.015), (size, 0.0), (0, -0.004)], 6)
            parts.append(forge.place(tile, at=(x, front - 0.004 * r, z), rot=(80, 0, 0), scale=(0.8, 1.3, 1)))
    return parts


def helm_skull(name, family, top=0.72, segments=16, low=-0.05):
    return forge.lathe(name, family, [(R, low), (R, 0.25), (R * 0.92, 0.47), (R * 0.68, 0.63), (R * 0.3, top - 0.01), (0, top)], segments)


# ==========================================================================
# COPPER: the wayfarer's bronze. Open crested helm, leather harness with a
# round chest disc, disc shoulders. Light, sun-browned, patched.
# ==========================================================================
CU = "Copper"


def copper_helm():
    parts = [helm_skull("Skull", CU, 0.7), wall("Back", CU, 60, 300, -0.55, 0.02, R, 14),
             wall("CheekL", CU, 14, 58, -0.6, 0.0, R + 0.006, 4, flare=[1, 1.04, 1.08, 1.04, 1]),
             wall("CheekR", CU, 302, 346, -0.6, 0.0, R + 0.006, 4, flare=[1, 1.04, 1.08, 1.04, 1]),
             band("Brow", CU, 0.04, R + 0.012, 0.07)]
    crest = [(-0.06, -0.09), (0.06, -0.09), (0.06, 0.09), (-0.06, 0.09)]
    parts.append(forge.sweep("Crest", WINE, crest, [(0, -0.4, 0.62), (0, -0.1, 0.92), (0, 0.3, 0.9), (0, 0.62, 0.45), (0, 0.66, 0.05)],
                             [(0.6, 1.2), (1, 2.2), (1, 2.2), (0.9, 1.5), (0.4, 0.5)], side=(1, 0, 0)))
    parts.append(forge.sweep("CrestHolder", CU, [(-0.03, -0.02), (0.03, -0.02), (0.03, 0.02), (-0.03, 0.02)], [(0, -0.42, 0.6), (0, 0, 0.72), (0, 0.45, 0.6)], side=(1, 0, 0)))
    return parts + socket("Gem", CU, (0, -(R + 0.025), 0.04), 0.045)


def copper_torso():
    front = -(H + 0.025)
    parts = [shell("Harness", LEATHER, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             dome("Disc", CU, (0, front - 0.01, 0.1), 0.24, "front", 0.05, 16), dome("BackDisc", CU, (0, -front + 0.01, 0.1), 0.24, "back", 0.05, 16),
             band("Belt", STRAPS, -0.4, H + 0.01, 0.12)]
    parts += strap_x("Strap", STRAPS, front + 0.005, 0.46, -0.3)
    for i in range(6):  # tooled rings round the disc
        a = math.radians(60 * i)
        parts.append(dome(f"Rivet{i}", CU, (math.sin(a) * 0.2, front - 0.05, 0.1 + math.cos(a) * 0.2), 0.025, "front", 0.02, 6))
    return parts + socket("Gem", CU, (0, front - 0.06, 0.1), 0.05)


def copper_pauldron():
    disc = forge.lathe("Disc", CU, [(0, 0.1), (0.2, 0.09), (0.4, 0.04), (0.46, 0.0), (0.42, -0.02), (0, -0.02)], 16)
    return [forge.place(disc, at=(0.36, 0, 0.56), rot=(0, 40, 0)), band("Strap", STRAPS, 0.05, H, 0.08)]


def copper_bracer():
    return vambrace(CU) + [band("Wrap", LEATHER, -0.35, H - 0.015, 0.14), band("Wrap2", LEATHER, 0.24, H + 0.0, 0.1)]


def copper_glove():
    return glove(LEATHER) + [dome("Knuckle", CU, (0, -0.0, -0.15), 0.3, "out", 0.05, 10)]


def copper_greave():
    return [shell("Greave", CU, [(H - 0.05, -0.46), (H - 0.02, -0.3), (H + 0.02, 0.0), (H + 0.005, 0.3), (H - 0.03, 0.44)])] + \
           [rib("Calf", CU, [(0, -H - 0.02, -0.38), (0, -H - 0.035, 0.0), (0, -H - 0.02, 0.36)])]


def copper_boot():
    return boot(LEATHER) + [forge.sweep(f"Lace{i}", STRAPS, ARCH, [(0, 0.2 - i * 0.18, 0.0), (0, 0.13 - i * 0.18, 0.0)], [(1.04, 1.04)] * 2, side=(1, 0, 0)) for i in range(3)]


# ==========================================================================
# IRON: the footman. Wide kettle hat over a mail hood, a plain breastplate
# with a fauld, one broad spaulder per arm. Blacksmith-plain and dented.
# ==========================================================================
FE = "Iron"


def iron_helm():
    hat = forge.lathe("Kettle", FE, [(R - 0.02, 0.05), (R, 0.2), (R * 0.95, 0.45), (R * 0.7, 0.66), (R * 0.3, 0.75), (0, 0.76)], 16)
    brim = forge.lathe("Brim", FE, [(R - 0.02, 0.06), (R + 0.32, -0.08), (R + 0.36, -0.1), (R + 0.36, -0.06), (R + 0.3, -0.05), (R - 0.02, 0.1)], 20)
    return [hat, brim, band("Rim", FE, 0.08, R + 0.005, 0.05), wall("Coif", "Mail", 40, 320, -0.6, 0.06, R + 0.008, 14),
            forge.lathe("Collar", "Mail", [(R - 0.03, -0.5), (R + 0.03, -0.55), (R + 0.2, -0.82), (R + 0.24, -0.95), (R + 0.19, -0.95)], 16)] + \
        socket("Gem", FE, (0, -(R + 0.02), 0.28), 0.04)


def iron_torso():
    front = -(H + 0.03)
    return [shell("Breast", FE, [(0.5, -0.5), (0.51, -0.3), (H + 0.015, 0.0), (H + 0.015, 0.28), (0.49, 0.42), (0.34, 0.5)]),
            lame("Fauld1", FE, -0.28, -0.42, H + 0.02, H + 0.03), lame("Fauld2", FE, -0.4, -0.56, H + 0.03, H + 0.04),
            band("Belt", STRAPS, -0.22, H + 0.03, 0.08), rib("Keel", FE, [(0, front, -0.25), (0, front - 0.02, 0.1), (0, front + 0.02, 0.4)])] + \
        [dome(f"Rivet{i}{s}", FE, (s * 0.35, front + 0.01, 0.38 - i * 0.3), 0.025, "front", 0.02, 6) for i in range(3) for s in (-1, 1)] + \
        socket("Gem", FE, (0, front - 0.03, 0.18), 0.045)


def iron_pauldron():
    return [shell("Spaulder", FE, [(0.25, 0.6), (0.45, 0.56), (H + 0.08, 0.4), (H + 0.1, 0.12), (H + 0.07, 0.1)]),
            lame("Lame", FE, 0.14, -0.08, H + 0.05, H + 0.06), band("Strap", STRAPS, 0.0, H - 0.005, 0.07)]


def iron_bracer():
    return vambrace(FE) + [dome("Couter", FE, (0, H + 0.02, 0.45), 0.18, "back")]


def iron_glove():
    return gauntlet(FE, cuff_top=0.95, flare=0.02, knuckles=2)


def iron_greave():
    return shin(FE) + [dome("Poleyn", FE, (0, -H - 0.01, 0.5), 0.2, "front")]


def iron_boot():
    return boot(DARK) + [forge.sweep("ToeCap", FE, ARCH, [(0, -0.6, -0.14), (0, -0.75, -0.18)], [(0.95, 0.72), (0.9, 0.64)], side=(1, 0, 0))]


# ==========================================================================
# STEEL: the knight. A pointed great bascinet with a slit visor, a ridged
# breastplate, layered pauldrons with an upright guard, fluted limbs.
# ==========================================================================
ST = "Steel"


def steel_helm():
    skull = forge.lathe("Skull", ST, [(R, -0.1), (R, 0.2), (R * 0.9, 0.48), (R * 0.6, 0.72), (R * 0.22, 0.88), (0, 0.92)], 20)
    visor = wall("Visor", ST + "@Visor", -62, 62, -0.6, 0.18, R + 0.03, 10, flare=[0.9, 1, 1.06, 1.12, 1.16, 1.2, 1.16, 1.12, 1.06, 1, 0.9])
    snout = rib("Snout", ST + "@Visor", [(0, -(R + 0.05), -0.56), (0, -(R + 0.12), -0.15), (0, -(R + 0.05), 0.16)])
    slit = wall("Slit", BLACK + "@Visor", -40, 40, -0.02, 0.03, R + 0.075, 8)
    return [skull, visor, snout, slit, wall("Back", ST, 62, 298, -0.62, -0.05, R, 14),
            lame("Gorget1", ST, -0.5, -0.66, R - 0.02, R + 0.08), lame("Gorget2", ST, -0.64, -0.8, R + 0.06, R + 0.14),
            rib("Comb", ST, [(0, -(R * 0.9), 0.4), (0, -0.2, 0.86), (0, 0.3, 0.8), (0, R * 0.95, 0.3)], out=(0, 0, 1))] + \
        socket("Gem", ST, (0, -(R + 0.06), 0.4), 0.04)


def steel_torso():
    front = -(H + 0.03)
    parts = [shell("Breast", ST, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.26), (0.49, 0.42), (0.34, 0.5)]),
             lame("Plackart", ST, 0.0, -0.52, H + 0.005, H + 0.03), lame("GorgetLow", ST, 0.56, 0.44, 0.3, 0.4), lame("GorgetHigh", ST, 0.68, 0.54, 0.27, 0.33),
             rib("Keel", ST, [(0, front - 0.02, -0.5), (0, front - 0.04, 0.0), (0, front + 0.01, 0.42)])]
    parts += [rib(f"Stop{s}", ST, [(s * 0.12, front - 0.01, 0.38), (s * 0.42, front + 0.01, 0.3)]) for s in (-1, 1)]
    return parts + socket("Gem", ST, (0, front - 0.06, 0.02), 0.045)


def steel_pauldron():
    return [shell("Cap", ST, [(0.2, 0.62), (0.44, 0.58), (H + 0.05, 0.46), (H + 0.07, 0.34), (H + 0.04, 0.32)]),
            lame("Lame1", ST, 0.36, 0.16, H + 0.05, H + 0.06), lame("Lame2", ST, 0.2, 0.0, H + 0.04, H + 0.05), lame("Lame3", ST, 0.04, -0.16, H + 0.03, H + 0.04),
            forge.sweep("Haute", ST, SQUARE, [(0.3, -0.35, 0.55), (0.36, -0.36, 0.8)], [(0.5, 1), (0.42, 1)], side=(0, 1, 0)),
            rib("Comb", ST, [(0.2, -H - 0.03, 0.42), (0.36, -0.2, 0.6), (0.36, 0.2, 0.6), (0.2, H + 0.03, 0.42)], out=(0, 0, 1))]


def steel_bracer():
    return vambrace(ST, top=0.35) + [rib("Ridge", ST, [(0, H - 0.02, -0.38), (0, H + 0.015, 0.0), (0, H + 0.012, 0.3)], out=(0, 1, 0)),
                                     dome("Couter", ST, (0, H + 0.02, 0.5), 0.2, "back"),
                                     forge.place(forge.lathe("Wing", ST, [(0, 0.03), (0.1, 0.05), (0.16, 0.0), (0.1, -0.015), (0, -0.015)], 8), at=(H + 0.02, 0.15, 0.5), rot=(0, 90, 0))]


def steel_glove():
    return gauntlet(ST, cuff_top=1.25, flare=0.07, knuckles=3) + [rib("CuffRidge", ST, [(0, H + 0.02, 0.62), (0, H + 0.08, 1.2)], out=(0, 1, 0))]


def steel_greave():
    return shin(ST, 0.4) + [rib("Ridge", ST, [(0, -H + 0.04, -0.44), (0, -H - 0.02, 0.1), (0, -H - 0.005, 0.38)]),
                            dome("Poleyn", ST, (0, -H - 0.01, 0.5), 0.22, "front"),
                            forge.place(forge.lathe("Wing", ST, [(0, 0.03), (0.1, 0.05), (0.17, 0.0), (0.1, -0.015), (0, -0.015)], 8), at=(H + 0.02, -0.2, 0.5), rot=(0, 90, 0))]


def steel_boot():
    parts = [forge.sweep("Heel", ST, ARCH, [(0, 0.58, 0), (0, 0.1, 0)], side=(1, 0, 0))]
    for i, (y, s, drop) in enumerate([(0.14, 1.03, 0.0), (-0.16, 0.98, -0.04), (-0.44, 0.9, -0.1), (-0.72, 0.76, -0.17)]):
        parts.append(forge.sweep(f"Lame{i}", ST, ARCH, [(0, y, drop), (0, y - 0.34, drop - 0.04)], [(s, s), (s * 0.94, s * 0.9)], side=(1, 0, 0)))
    parts.append(forge.sweep("Toe", ST, ARCH, [(0, -1.0, -0.2), (0, -1.15, -0.26), (0, -1.28, -0.33)], [(0.7, 0.62), (0.42, 0.4), (0, 0)], side=(1, 0, 0)))
    parts.append(forge.sweep("Sole", DARK, [(-H, -0.58), (H, -0.58), (H, -0.5), (-H, -0.5)], [(0, 0.58, 0), (0, -0.9, 0)], [(1, 1), (0.75, 1)], side=(1, 0, 0)))
    return parts


# ==========================================================================
# COLD IRON: the rimeguard, fey-breakers of the north. Spectacle helm over a
# mail aventail, lamellar of laced strips, a fur mantle. Blue-black.
# ==========================================================================
CI = "ColdIron"


def lamellar(prefix, family, front, z_top, z_bottom, width=1.0, n=10, depth=1):
    parts, w = [], width / n
    for i in range(n):
        x = (i + 0.5) / n * width - width / 2
        parts.append(forge.sweep(f"{prefix}{i}", family, [(-w * 0.46, -0.012), (w * 0.46, -0.012), (w * 0.46, 0.012), (-w * 0.46, 0.012)],
                                 [(x, front * depth, z_top), (x, front * depth - 0.005, z_bottom)], [(1, 1), (0.92, 1)], side=(1, 0, 0)))
    return parts


def coldiron_helm():
    parts = [helm_skull("Skull", CI, 0.82, low=0.0), band("Brow", CI, 0.04, R + 0.01, 0.08),
             forge.lathe("Aventail", "Mail", [(R - 0.02, 0.05), (R + 0.005, 0.0), (R + 0.02, -0.5), (R + 0.2, -0.82), (R + 0.26, -0.98), (R + 0.2, -0.98)], 16),
             forge.lathe("Spike", CI, [(0.05, 0.8), (0.03, 0.95), (0, 1.02)], 6)]
    for s in (-1, 1):  # the spectacle: two rings round the eyes and a nasal between
        ring = forge.lathe(f"Eye{s}", CI + "@Visor", [(0.1, -0.012), (0.14, -0.012), (0.14, 0.012), (0.1, 0.012)], 12)
        parts.append(forge.place(ring, at=(s * 0.19, -(R + 0.03), 0.0), rot=(90, 0, 0), scale=(1, 1, 0.8)))
    parts.append(forge.sweep("Nasal", CI + "@Visor", [(-0.03, -0.012), (0.03, -0.012), (0.03, 0.012), (-0.03, 0.012)], [(0, -(R + 0.03), 0.06), (0, -(R + 0.05), -0.3)], side=(1, 0, 0)))
    parts += [rib(f"Band{a}", CI, [(math.sin(math.radians(a)) * R * 0.98, -math.cos(math.radians(a)) * R * 0.98, 0.05), (0, 0, 0.82)], out=(math.sin(math.radians(a)), -math.cos(math.radians(a)), 0.3)) for a in (0, 90, 180, 270)]
    return parts + socket("Gem", CI, (0, -(R + 0.04), 0.5), 0.04)


def coldiron_torso():
    front = -(H + 0.03)
    parts = [shell("Coat", DARK, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)])]
    for row, (zt, zb) in enumerate(((0.42, 0.18), (0.2, -0.04), (-0.02, -0.26), (-0.24, -0.5))):
        parts += lamellar(f"Lam{row}_", CI, front - 0.004 * row, zt, zb, 0.98, 11)
        parts.append(band(f"Lace{row}", LEATHER, zb + 0.02, H + 0.03 + 0.004 * row, 0.025))
    parts += tufts("Mantle", FUR_GREY, 0.44, 0.48, 14, 0.13)
    return parts + socket("Gem", CI, (0, front - 0.03, 0.08), 0.045)


def coldiron_pauldron():
    parts = [shell("Cap", "Leather#4A3A2E", [(0.25, 0.6), (0.44, 0.56), (H + 0.04, 0.44), (H + 0.05, 0.3), (H + 0.03, 0.28)])]
    for row in range(3):
        z = 0.42 - row * 0.16
        parts.append(lame(f"Row{row}", CI, z, z - 0.18, H + 0.05 + row * 0.01, H + 0.06 + row * 0.01))
    return parts + tufts("Fur", FUR_GREY, 0.3, 0.58, 6, 0.12, 200, 340)


def coldiron_bracer():
    return [shell("Sleeve", DARK, [(H - 0.03, -0.42), (H - 0.02, 0.0), (H - 0.01, 0.3)])] + \
        [forge.place(forge.sweep(f"Splint{i}", CI, SQUARE, [(0, 0, -0.38), (0, 0, 0.26)], [(0.12, 1.4), (0.12, 1.4)], side=(1, 0, 0)), at=(math.cos(a) * (H + 0.01), math.sin(a) * (H + 0.01), 0), rot=(0, 0, math.degrees(a) + 90))
         for i, a in enumerate(math.radians(d) for d in (-30, 0, 30, 60))]


def coldiron_glove():
    return glove("Mail", 0.8) + [lame("Back", CI, 0.3, -0.3, H + 0.012, H + 0.02), band("Cuff", LEATHER, 0.7, H + 0.02, 0.12)]


def coldiron_greave():
    parts = [shell("Wrap", DARK, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.01, 0.4)])]
    for i, a in enumerate(math.radians(d) for d in (-50, -25, 0, 25, 50)):
        parts.append(forge.place(forge.sweep(f"Splint{i}", CI, SQUARE, [(0, 0, -0.4), (0, 0, 0.34)], [(0.12, 1.4), (0.12, 1.4)], side=(1, 0, 0)), at=(math.sin(a) * (H + 0.01), -math.cos(a) * (H + 0.01), 0), rot=(0, 0, math.degrees(a))))
    return parts + [band("Lace", LEATHER, 0.1, H + 0.02, 0.03)]


def coldiron_boot():
    return boot(DARK) + tufts("Fur", FUR_GREY, H, 0.55, 10, 0.1)


# ==========================================================================
# CRIMSON STEEL: the sanguine knights of the vampire houses. A tall fluted
# helm drawn into a spire, a flared collar, swept bat-wing pauldrons, claws.
# ==========================================================================
CR = "CrimsonSteel#C8484C"  # the shared swatch is a grey red; armour wants the deep house red


def crimsonsteel_helm():
    skull = forge.lathe("Skull", CR, [(R, -0.1), (R, 0.2), (R * 0.88, 0.5), (R * 0.55, 0.8), (R * 0.2, 1.05), (0.03, 1.25), (0, 1.27)], 16)
    parts = [skull, wall("Face", CR + "@Visor", -55, 55, -0.62, 0.15, R + 0.025, 10, flare=[0.94, 1, 1.05, 1.1, 1.14, 1.16, 1.14, 1.1, 1.05, 1, 0.94]),
             wall("Slit", BLACK + "@Visor", -36, 36, 0.0, 0.035, R + 0.07, 8), wall("Back", CR, 55, 305, -0.62, -0.02, R, 14),
             forge.lathe("Collar", CR, [(R - 0.02, -0.5), (R + 0.06, -0.58), (R + 0.24, -0.72), (R + 0.3, -0.62), (R + 0.26, -0.6)], 16)]
    for a in range(0, 360, 45):  # flutes run up into the spire
        s, c = math.sin(math.radians(a)), -math.cos(math.radians(a))
        parts.append(rib(f"Flute{a}", CR, [(s * R * 1.01, c * R * 1.01, 0.1), (s * R * 0.75, c * R * 0.75, 0.62), (s * 0.08, c * 0.08, 1.1)], out=(s, c, 0.3)))
    return parts + socket("Gem", CR, (0, -(R + 0.03), 0.32), 0.045)


def crimsonsteel_torso():
    front = -(H + 0.03)
    parts = [shell("Breast", CR, [(0.48, -0.5), (0.5, -0.36), (H + 0.03, -0.05), (H + 0.03, 0.26), (0.49, 0.42), (0.34, 0.5)]),
             shell("HighCollar", CR, [(0.28, 0.46), (0.34, 0.5), (0.46, 0.86), (0.5, 0.92), (0.46, 0.9), (0.31, 0.52)]),
             band("Waist", VELVET, -0.42, 0.51, 0.12)]
    for i, x in enumerate((-0.36, -0.22, -0.08, 0.08, 0.22, 0.36)):
        parts.append(rib(f"Flute{i}", CR, [(x * 0.3, front + 0.005, -0.4), (x * 0.8, front, 0.12), (x, front + 0.03, 0.42)]))
    parts += tatters("Mantle", VELVET, H + 0.06, 0.44, [2.2, 2.6, 2.8, 2.6, 2.2], width=0.96)
    return parts + socket("Gem", CR, (0, front - 0.05, 0.32), 0.05)


def crimsonsteel_pauldron():
    parts = [shell("Cap", CR, [(0.2, 0.62), (0.44, 0.58), (H + 0.05, 0.44), (H + 0.07, 0.3), (H + 0.04, 0.28)]),
             lame("Lame1", CR, 0.3, 0.08, H + 0.04, H + 0.055)]
    wing = [(-0.12, -0.012), (0.12, -0.012), (0.12, 0.012), (-0.12, 0.012)]
    for i, (y, lift) in enumerate(((-0.25, 0.75), (0.0, 0.95), (0.25, 0.75))):  # three blades swept up like a folded wing
        parts.append(forge.sweep(f"Wing{i}", CR, wing, [(0.3, y, 0.5), (0.5, y * 1.2, 0.5 + lift * 0.4), (0.55, y * 1.35, 0.5 + lift)], [(1, 1), (0.7, 1), (0.0, 1)], side=(0, 1, 0)))
    return parts


def crimsonsteel_bracer():
    return vambrace(CR, top=0.34) + [spike("Spur", CR, (0, H + 0.02, 0.45), (-80, 0, 0), length=0.3, base=0.07),
                                     rib("Ridge", CR, [(0, H - 0.02, -0.38), (0, H + 0.02, 0.0), (0, H + 0.012, 0.3)], out=(0, 1, 0))]


def crimsonsteel_glove():
    parts = gauntlet(CR, cuff_top=1.2, flare=0.08, knuckles=2)
    for i, y in enumerate((-0.3, -0.1, 0.1, 0.3)):  # claw tips over the fingers
        parts.append(spike(f"Claw{i}", CR, (0, y, -0.56), (180, 0, 0), length=0.22, base=0.05))
    return parts


def crimsonsteel_greave():
    return shin(CR, 0.4) + [spike("Poleyn", CR, (0, -H - 0.03, 0.5), (90, 0, 0), length=0.32, base=0.16),
                            rib("Ridge", CR, [(0, -H + 0.04, -0.44), (0, -H - 0.02, 0.1), (0, -H - 0.005, 0.36)])]


def crimsonsteel_boot():
    return boot(CR, BLACK, toe=1.0, point=0.35)


# ==========================================================================
# MITHRAL: the leafguard of the old elven courts. Open helm of long leaves,
# scale of leaf-shaped tiles, layered leaf pauldrons. Slim and pale.
# ==========================================================================
MI = "Silver#E0F0FF"  # the Mithral swatch is dark; pale blue-silver reads as the ore
LEAF = [(-0.5, 0.0), (-0.3, 0.012), (0.0, 0.016), (0.3, 0.012), (0.5, 0.0), (0.3, -0.008), (0.0, -0.012), (-0.3, -0.008)]


def leaf(name, family, base, tip, width=0.16):
    mid = tuple((b + t) / 2 for b, t in zip(base, tip))
    side = (tip[1] - base[1], -(tip[0] - base[0]), 0) if abs(tip[2] - base[2]) > abs(tip[0] - base[0]) and abs(tip[1] - base[1]) < 0.01 else (1, 0, 0)
    return forge.sweep(name, family, [(x * width * 2, y * 2) for x, y in LEAF], [base, mid, tip], [(0.5, 1), (1, 1), (0.0, 1)], side=side)


def mithral_helm():
    parts = [forge.lathe("Circlet", MI, [(R - 0.01, 0.08), (R + 0.015, 0.1), (R + 0.015, 0.2), (R - 0.01, 0.22)], 20),
             forge.lathe("Cap", MI, [(R - 0.005, 0.2), (R * 0.9, 0.45), (R * 0.6, 0.62), (0, 0.68)], 16),
             wall("Back", MI, 70, 290, -0.4, 0.2, R, 14)]
    for s in (-1, 1):  # long cheek leaves and swept temple leaves
        parts.append(forge.sweep(f"Cheek{s}", MI, [(x * 0.3, y * 2) for x, y in LEAF], [(s * (R + 0.01), -0.25, 0.12), (s * (R + 0.02), -0.3, -0.25), (s * (R - 0.04), -0.34, -0.6)],
                                 [(0.8, 1), (1, 1), (0.0, 1)], side=(0, 1, 0)))
        for i, lift in enumerate((0.35, 0.55)):
            parts.append(forge.sweep(f"Temple{s}{i}", MI, [(x * 0.24, y * 2) for x, y in LEAF], [(s * (R + 0.01), 0.0 + i * 0.12, 0.2), (s * (R + 0.12), 0.25 + i * 0.12, 0.2 + lift * 0.5), (s * (R + 0.12), 0.5 + i * 0.12, 0.2 + lift)],
                                     [(0.8, 1), (1, 1), (0.0, 1)], side=(0, -0.6, 1)))
    parts.append(forge.sweep("Brow", MI, [(x * 0.2, y * 2) for x, y in LEAF], [(0, -(R + 0.015), 0.2), (0, -(R + 0.03), 0.4), (0, -(R - 0.05), 0.62)], [(1, 1), (0.8, 1), (0, 1)], side=(1, 0, 0)))
    return parts + socket("Gem", MI, (0, -(R + 0.025), 0.15), 0.04)


def mithral_torso():
    front = -(H + 0.02)
    parts = [shell("Under", MI, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             band("Belt", "Cloth#3E5A48", -0.42, H + 0.012, 0.1)]
    for r in range(6):  # leaf scales, point down
        n = 7
        for i in range(n):
            x = (i + 0.5 + (r % 2) * 0.5) / n * 0.92 - 0.46
            if abs(x) > 0.46:
                continue
            z = 0.4 - r * 0.13
            parts.append(forge.sweep(f"Scale{r}_{i}", MI, [(px * 0.14, py * 1.4) for px, py in LEAF], [(x, front - 0.005, z + 0.06), (x, front - 0.016, z - 0.02), (x, front - 0.01, z - 0.1)],
                                     [(0.7, 1), (1, 1), (0, 1)], side=(1, 0, 0)))
    parts += tatters("Cape", "Cloth#4E6A58", H + 0.05, 0.42, [2.8, 3.0, 3.1, 3.0, 2.8], width=0.9)
    return parts + socket("Gem", MI, (0, front - 0.04, 0.46), 0.04)


def mithral_pauldron():
    parts = [shell("Cap", MI, [(0.25, 0.6), (0.44, 0.56), (H + 0.03, 0.44), (H + 0.04, 0.32), (H + 0.02, 0.3)])]
    for i, (y, z) in enumerate(((-0.2, 0.5), (0.0, 0.45), (0.2, 0.5))):
        parts.append(forge.sweep(f"Leaf{i}", MI, [(px * 0.3, py * 2) for px, py in LEAF], [(0.45, y, z + 0.1), (H + 0.07, y * 1.2, z - 0.15), (H + 0.04, y * 1.3, z - 0.45)], [(0.7, 1), (1, 1), (0, 1)], side=(0, 1, 0)))
    return parts


def mithral_bracer():
    return [forge.sweep("Leaf", MI, [(px * 0.6, py * 2) for px, py in LEAF], [(H + 0.005, 0, -0.42), (H + 0.03, 0, 0.0), (H + 0.01, 0, 0.36)], [(0.6, 1), (1, 1), (0.1, 1)], side=(0, 1, 0)),
            band("Bind1", "Cloth#3E5A48", -0.3, H - 0.01, 0.05), band("Bind2", "Cloth#3E5A48", 0.18, H - 0.0, 0.05)]


def mithral_glove():
    return glove("Leather#5A6A5A", 0.75) + [band("Cuff", MI, 0.7, H + 0.03, 0.06)]


def mithral_greave():
    return [shell("Shin", MI, [(H - 0.05, -0.44), (H - 0.02, -0.2), (H + 0.01, 0.2), (H - 0.02, 0.36)]),
            forge.sweep("Leaf", MI, [(px * 0.6, py * 2) for px, py in LEAF], [(0, -H - 0.01, -0.2), (0, -H - 0.04, 0.35), (0, -H - 0.02, 0.72)], [(0.5, 1), (1, 1), (0, 1)], side=(1, 0, 0))]


def mithral_boot():
    return boot("Leather#5A6A5A", DARK, toe=1.0, point=0.15) + [band("Cuff", MI, 0.5, H + 0.01, 0.06)]


# ==========================================================================
# ADAMANTINE: the bastion. Slab plate a hand thick: a bucket helm with a
# cross slit, a squared breastplate, huge stepped pauldrons. Green-black.
# ==========================================================================
AD = "Steel#3E5C4A"  # green-black plate; the Adamantine swatch's veins read as wood grain at armour size


def adamantine_helm():
    bucket = forge.lathe("Bucket", AD, [(R + 0.06, -0.66), (R + 0.06, 0.4), (R + 0.02, 0.6), (R * 0.7, 0.72), (0, 0.74)], 16, square=6)
    parts = [bucket, wall("SlitH", BLACK, -36, 36, 0.06, 0.12, R + 0.075, 8), wall("SlitV", BLACK, -4, 4, -0.36, 0.12, R + 0.076, 2),
             band("Rim", AD, -0.62, R + 0.075, 0.08), lame("Gorget", AD, -0.6, -0.84, R + 0.08, R + 0.18)]
    for s in (-1, 1):
        parts.append(dome(f"Boss{s}", AD, (s * (R + 0.07), 0, 0.0), 0.12, "out" if s > 0 else "in", 0.05, 8))
    return parts + socket("Gem", AD, (0, -(R + 0.08), 0.42), 0.05)


def adamantine_torso():
    front = -(H + 0.08)
    parts = [shell("Slab", AD, [(0.5, -0.5), (0.53, -0.3), (H + 0.07, -0.05), (H + 0.08, 0.3), (0.55, 0.44), (0.36, 0.52)]),
             shell("Collar", AD, [(0.3, 0.48), (0.4, 0.52), (0.5, 0.76), (0.48, 0.78), (0.33, 0.56)]),
             lame("Fauld", AD, -0.34, -0.56, H + 0.08, H + 0.1), band("Belt", STRAPS, -0.3, H + 0.08, 0.1)]
    for s in (-1, 1):
        parts.append(forge.sweep(f"Plate{s}", AD, SQUARE, [(s * 0.25, front - 0.012, -0.2), (s * 0.25, front - 0.012, 0.36)], [(0.36, 2.4), (0.36, 2.4)], side=(1, 0, 0)))
    parts += [dome(f"Rivet{i}{s}", AD, (s * 0.25, front - 0.04, 0.3 - i * 0.24), 0.035, "front", 0.025, 6) for i in range(3) for s in (-1, 1)]
    return parts + socket("Gem", AD, (0, front - 0.03, 0.12), 0.06)


def adamantine_pauldron():
    return [shell("Cap", AD, [(0.2, 0.7), (0.5, 0.66), (H + 0.16, 0.5), (H + 0.2, 0.2), (H + 0.16, 0.18)], segments=12),
            lame("Step1", AD, 0.22, -0.02, H + 0.17, H + 0.2), lame("Step2", AD, 0.0, -0.22, H + 0.14, H + 0.17),
            band("Edge", AD, 0.68, 0.48, 0.06)] + socket("Gem", AD, (H + 0.2, 0, 0.38), 0.045, "out")


def adamantine_bracer():
    return [shell("Vambrace", AD, [(H + 0.0, -0.46), (H + 0.04, -0.3), (H + 0.05, 0.25), (H + 0.02, 0.4)]), dome("Couter", AD, (0, H + 0.05, 0.48), 0.24, "back", 0.1)]


def adamantine_glove():
    return gauntlet(AD, cuff_top=1.1, flare=0.1, knuckles=2) + [band("CuffEdge", AD, 1.05, H + 0.11, 0.1)]


def adamantine_greave():
    return [shell("Greave", AD, [(H, -0.48), (H + 0.04, -0.3), (H + 0.06, 0.2), (H + 0.03, 0.42)]), dome("Poleyn", AD, (0, -H - 0.05, 0.5), 0.28, "front", 0.1)]


def adamantine_boot():
    return boot(AD, DARK, toe=1.05) + [forge.sweep("Cuff", AD, ARCH, [(0, 0.2, 0.0), (0, -0.1, 0.0)], [(1.1, 1.1), (1.1, 1.1)], side=(1, 0, 0))]


# ==========================================================================
# SILVER: the nightwarden, hunters of the vampire houses. Wide-brimmed hat
# with a silver band, a long leather coat over a chased silver breastplate.
# ==========================================================================
AG = "Silver"


def silver_helm():
    crown = forge.lathe("Crown", BLACK, [(R - 0.02, 0.06), (R + 0.005, 0.1), (R * 0.95, 0.5), (R * 0.8, 0.64), (0, 0.66)], 16)
    brim = forge.lathe("Brim", BLACK, [(R - 0.02, 0.06), (R + 0.42, 0.0), (R + 0.46, 0.04), (R + 0.42, 0.03), (R - 0.02, 0.1)], 20)
    mask = wall("Scarf", "Cloth#3A3634@Visor", -50, 50, -0.56, -0.14, R - 0.01, 8)
    return [crown, brim, mask, band("Band", AG, 0.16, R + 0.01, 0.07), forge.lathe("Collar", "Cloth#3A3634", [(R - 0.03, -0.45), (R + 0.04, -0.5), (R + 0.16, -0.82), (R + 0.12, -0.82)], 16)] + \
        socket("Gem", AG, (-0.0, -(R + 0.02), 0.16), 0.04)


def silver_torso():
    front = -(H + 0.03)
    parts = [shell("Coat", "Leather#3A302A", [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Plate", AG, [(H + 0.008, -0.1), (H + 0.018, 0.0), (H + 0.022, 0.3), (0.5, 0.42), (H + 0.008, 0.4)]),
             band("Belt", STRAPS, -0.36, H + 0.012, 0.1)]
    parts += [rib(f"Chase{i}", AG, [(-0.3 + i * 0.2, front - 0.005, 0.0), (-0.2 + i * 0.2, front - 0.008, 0.18), (-0.3 + i * 0.2, front - 0.005, 0.36)]) for i in range(4)]
    parts += tatters("Coattail", "Leather#3A302A", H + 0.04, -0.3, [2.6, 2.8, 2.6], width=0.96)
    return parts + socket("Gem", AG, (0, front - 0.03, 0.2), 0.045)


def silver_pauldron():
    return [shell("Cape", "Leather#3A302A", [(0.25, 0.62), (0.45, 0.58), (H + 0.06, 0.42), (H + 0.09, 0.12), (H + 0.07, 0.1)]),
            lame("Cap", AG, 0.6, 0.36, 0.42, H + 0.04)]


def silver_bracer():
    return vambrace("Leather#3A302A") + [band(f"Stud{i}", AG, -0.3 + i * 0.22, H + 0.0, 0.03) for i in range(4)]


def silver_glove():
    return glove("Leather#2E2622", 0.9) + [band("Cuff", AG, 0.86, H + 0.035, 0.05)]


def silver_greave():
    return [shell("Boot", "Leather#2E2622", [(H - 0.03, -0.5), (H - 0.01, 0.0), (H + 0.03, 0.42), (H + 0.01, 0.44)]), band("Buckle", AG, 0.0, H, 0.04)]


def silver_boot():
    return boot("Leather#2E2622", DARK, point=0.1) + [forge.sweep("Spur", AG, [(-0.02, -0.02), (0.02, -0.02), (0.02, 0.02), (-0.02, 0.02)], [(0, 0.58, -0.1), (0, 0.8, -0.12)], side=(1, 0, 0))]


# ==========================================================================
# GOLD: the sunwarden, ceremonial guard of the Gilded Path. A sun crown of
# rays, a sun disc on the breast, ray fans at the shoulders. White linen.
# ==========================================================================
AU = "Gold"


def gold_helm():
    parts = [helm_skull("Skull", AU, 0.7), wall("Back", AU, 55, 305, -0.56, 0.0, R, 14), wall("Mask", AU + "@Visor", -55, 55, -0.56, 0.1, R + 0.02, 10)]
    parts += [wall("Eye", BLACK + "@Visor", -34, 34, -0.02, 0.04, R + 0.06, 8)]
    for i in range(11):  # the sun crown
        a = math.radians(-75 + 15 * i)
        base = (math.sin(a) * R, -math.cos(a) * R, 0.36)
        tip = (math.sin(a) * (R + 0.08), -math.cos(a) * (R + 0.08), 0.36 + (0.5 if i % 2 == 0 else 0.32))
        parts.append(forge.sweep(f"Ray{i}", AU, [(-0.04, -0.01), (0.04, -0.01), (0.04, 0.01), (-0.04, 0.01)], [base, tip], [(1, 1), (0, 1)], side=(math.cos(a), math.sin(a), 0)))
    return parts + socket("Gem", AU, (0, -(R + 0.03), 0.38), 0.05)


def gold_torso():
    front = -(H + 0.03)
    parts = [shell("Vestment", LINEN, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Breast", AU, [(H + 0.008, -0.05), (H + 0.018, 0.05), (H + 0.022, 0.32), (0.5, 0.44), (H + 0.008, 0.42)]),
             dome("Sun", AU, (0, front - 0.01, 0.16), 0.16, "front", 0.04, 16), band("Sash", WINE, -0.38, H + 0.01, 0.1)]
    for i in range(12):
        a = math.radians(30 * i)
        parts.append(rib(f"Ray{i}", AU, [(math.sin(a) * 0.18, front - 0.01, 0.16 + math.cos(a) * 0.18), (math.sin(a) * 0.3, front - 0.008, 0.16 + math.cos(a) * 0.3)]))
    return parts + socket("Gem", AU, (0, front - 0.06, 0.16), 0.06)


def gold_pauldron():
    parts = [shell("Cap", AU, [(0.25, 0.62), (0.44, 0.58), (H + 0.05, 0.44), (H + 0.06, 0.3), (H + 0.04, 0.28)])]
    for i in range(5):
        a = math.radians(-60 + 30 * i)
        parts.append(forge.sweep(f"Ray{i}", AU, [(-0.05, -0.01), (0.05, -0.01), (0.05, 0.01), (-0.05, 0.01)], [(H + 0.03, math.sin(a) * 0.3, 0.45), (H + 0.12, math.sin(a) * 0.55, 0.45 + math.cos(a) * 0.35)], [(1, 1), (0, 1)], side=(0, math.cos(a), -math.sin(a))))
    return parts


def gold_bracer():
    return vambrace(AU) + [band("Wrist", LINEN, -0.42, H - 0.02, 0.06)]


def gold_glove():
    return glove(LINEN, 0.7) + [band("Ring", AU, 0.6, H + 0.02, 0.06), dome("Back", AU, (H + 0.01, 0, -0.1), 0.18, "out", 0.04)]


def gold_greave():
    return shin(AU) + [dome("Sun", AU, (0, -H - 0.02, 0.45), 0.16, "front", 0.05)]


def gold_boot():
    return boot(LINEN, DARK) + [forge.sweep("Band", AU, ARCH, [(0, 0.12, 0.0), (0, 0.0, 0.0)], [(1.04, 1.04)] * 2, side=(1, 0, 0))]


# ==========================================================================
# OBSIDIAN: the glasswrought of the Desert of Glass. Knapped volcanic glass
# shards stitched onto dark leather; a hooded crown of shards.
# ==========================================================================
OB = "Obsidian"


def shard(name, at, rot, size=(0.07, 0.035, 0.18), seed=1):
    return forge.place(forge.rock(name, OB, size, seed=seed, rough=0.25, detail=1), at=at, rot=rot)


def obsidian_helm():
    parts = [forge.lathe("Hood", "Leather#2E2420", [(R, 0.12), (R * 0.97, 0.3), (R * 0.8, 0.5), (R * 0.5, 0.64), (R * 0.2, 0.74), (0, 0.78)], 16),
             wall("Back", "Leather#2E2420", 46, 314, -0.55, 0.14, R, 16), wall("Wrap", "Cloth#5A4A3A@Visor", -50, 50, -0.55, -0.12, R - 0.01, 8)]
    for i in range(9):
        a = math.radians(-80 + 20 * i)
        parts.append(shard(f"Crown{i}", (math.sin(a) * (R + 0.02), -math.cos(a) * (R + 0.02), 0.48 + 0.08 * (1 - abs(i - 4) / 4)), (0, 0, -math.degrees(a)), (0.05, 0.03, 0.18 + 0.1 * (1 - abs(i - 4) / 4)), i + 3))
    return parts + socket("Gem", "Leather#2E2420", (0, -(R + 0.015), 0.22), 0.04)


def obsidian_torso():
    front = -(H + 0.03)
    parts = [shell("Jack", "Leather#2E2420", [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]), band("Sash", "Cloth#7A6248", -0.4, H + 0.012, 0.12)]
    k = 0
    for r, z in enumerate((0.36, 0.18, 0.0, -0.18)):
        for i in range(5 + r % 2):
            x = (i + 0.5) / (5 + r % 2) * 0.86 - 0.43
            parts.append(shard(f"S{k}", (x, front - 0.02, z), (90, 0, 10 * math.sin(k)), (0.075, 0.03, 0.1), k + 1))
            k += 1
    return parts + socket("Gem", "Leather#2E2420", (0, front - 0.03, -0.3), 0.04)


def obsidian_pauldron():
    parts = [shell("Cap", "Leather#2E2420", [(0.25, 0.6), (0.44, 0.56), (H + 0.03, 0.44), (H + 0.04, 0.3), (H + 0.02, 0.28)])]
    for i, (y, z) in enumerate(((-0.25, 0.5), (0.0, 0.55), (0.25, 0.5), (-0.12, 0.3), (0.12, 0.3))):
        parts.append(shard(f"S{i}", (H + 0.05, y, z), (0, 70, 0), (0.08, 0.035, 0.14), i + 11))
    return parts


def obsidian_bracer():
    return vambrace("Leather#2E2420") + [shard(f"S{i}", (H + 0.03, 0, -0.3 + i * 0.2), (0, 80, 0), (0.06, 0.03, 0.1), i + 21) for i in range(4)]


def obsidian_glove():
    return glove("Leather#2E2420", 0.75) + [shard("Knuckle", (H + 0.03, 0, -0.15), (0, 80, 0), (0.06, 0.03, 0.12), 31)]


def obsidian_greave():
    return [shell("Wrap", "Leather#2E2420", [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.01, 0.4)])] + [shard(f"S{i}", (0, -H - 0.03, -0.3 + i * 0.22), (90, 0, 0), (0.08, 0.03, 0.12), i + 41) for i in range(4)]


def obsidian_boot():
    return boot("Leather#2E2420", DARK) + [band("Wrap", "Cloth#7A6248", 0.3, H + 0.005, 0.12)]


# ==========================================================================
# PLATINUM: the hallowed, temple guard. Smooth polished plate, a tall mitre
# helm, a long white tabard with a woven border. Calm and clean lines.
# ==========================================================================
PT = "Platinum"


def platinum_helm():
    mitre = forge.lathe("Mitre", PT, [(R, -0.05), (R, 0.3), (R * 0.85, 0.6), (R * 0.55, 0.92), (R * 0.2, 1.08), (0, 1.1)], 16, squash=0.8)
    return [mitre, wall("Face", PT + "@Visor", -50, 50, -0.6, 0.15, R + 0.02, 10), wall("Eye", BLACK + "@Visor", -32, 32, 0.0, 0.04, R + 0.06, 8),
            wall("Back", PT, 50, 310, -0.6, 0.0, R, 14), rib("Seam", "Brass", [(0, -(R + 0.005), 0.16), (0, -(R * 0.6), 0.9), (0, -0.05, 1.08)], out=(0, -1, 0.4))] + \
        socket("Gem", PT, (0, -(R * 0.86), 0.62), 0.05)


def platinum_torso():
    front = -(H + 0.03)
    parts = [shell("Breast", PT, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)]),
             lame("Gorget", PT, 0.62, 0.46, 0.3, 0.4)]
    cloth = [(-0.26, -0.01), (0.26, -0.01), (0.26, 0.01), (-0.26, 0.01)]
    for y in (-1, 1):
        parts.append(forge.sweep(f"Tabard{y}", LINEN, cloth, [(0, y * (H + 0.05), 0.3), (0, y * (H + 0.06), -1.4), (0, y * (H + 0.07), -2.9)], side=(1, 0, 0)))
        parts.append(forge.sweep(f"Hem{y}", "Brass", cloth, [(0, y * (H + 0.075), -2.8), (0, y * (H + 0.075), -2.95)], [(1.03, 1.3), (1.03, 1.3)], side=(1, 0, 0)))
    return parts + socket("Gem", PT, (0, front - 0.06, 0.18), 0.055)


def platinum_pauldron():
    return [shell("Cap", PT, [(0.2, 0.62), (0.44, 0.58), (H + 0.06, 0.44), (H + 0.09, 0.26), (H + 0.06, 0.24)]),
            lame("Lame", PT, 0.26, 0.04, H + 0.05, H + 0.065), band("Edge", "Brass", 0.26, H + 0.085, 0.03)]


def platinum_bracer():
    return vambrace(PT) + [band("Edge", "Brass", 0.28, H - 0.0, 0.03)]


def platinum_glove():
    return gauntlet(PT, cuff_top=1.05, flare=0.05, knuckles=1)


def platinum_greave():
    return shin(PT) + [dome("Poleyn", PT, (0, -H - 0.01, 0.5), 0.2, "front")]


def platinum_boot():
    return boot(PT, DARK, point=0.12)


SETS = ["Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine", "Silver", "Gold", "Obsidian", "Platinum"]  # = smithing metal names
PART_OF = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "Bracer": "LowerArm", "Glove": "Hand", "Greave": "LowerLeg", "Boot": "Foot"}
ITEMS, UNIT_OF = {}, {}
for _style in SETS:
    for _piece, _part in PART_OF.items():
        _builder = globals().get(f"{_style.lower()}_{_piece.lower()}")
        if _builder:
            ITEMS[_style + _piece], UNIT_OF[_style + _piece] = _builder, _part
HINGES = {"SteelHelm": {"piece": "Visor", "pivot": (0, 0, 0.12), "axis": "X", "open": -80},
          "CrimsonSteelHelm": {"piece": "Visor", "pivot": (0, 0, 0.12), "axis": "X", "open": -75},
          "ColdIronHelm": {"piece": "Visor", "pivot": (0, 0, 0.06), "axis": "X", "open": -60},
          "GoldHelm": {"piece": "Visor", "pivot": (0, 0, 0.1), "axis": "X", "open": -78},
          "PlatinumHelm": {"piece": "Visor", "pivot": (0, 0, 0.12), "axis": "X", "open": -78},
          "SilverHelm": {"piece": "Visor", "pivot": (0, 0, 0.0), "axis": "X", "open": 24},
          "ObsidianHelm": {"piece": "Visor", "pivot": (0, 0, 0.0), "axis": "X", "open": 24}}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY: list[str] = []
MIRRORED = [name for name in ITEMS if name.endswith(("Pauldron", "Bracer", "Glove", "Greave"))]
