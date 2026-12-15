"""Forged armour: one set per smithing metal, each with its own silhouette.

Purpose: copper to adamantine no longer share one recoloured harness. Every
metal gets a set that reads as its own culture and weight class, slimmed to be
strapped on over the drawn underarmour (helm, torso, pauldrons, bracers,
gloves, greaves, boots). Each set carries gem sockets ("Gem" family = the
"_Tint" mesh), coloured in the game by the gem set into the piece. Cloth is
the real cloth system (DRAPES).
Dependencies: forge.py, armour_gothic.py, armour_fantasy.py, armour_kit.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, LEFT_ONLY, MIRRORED, SETS, DRAPES.
"""
from __future__ import annotations

import math

import fitting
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


def dome(name, family, at, radius, facing, height=0.05, segments=10):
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


def helm_skull(name, family, top=0.68, segments=20, low=-0.05):
    """A skull that hugs the Roblox head: straight sides, a low crown that turns over close to the
    head's top (helms must not read as cones or buckets). armour_kit.squared() then squares it."""
    return forge.lathe(name, family, [(R, low), (R, 0.3), (R * 0.98, 0.44), (R * 0.9, 0.55), (R * 0.72, top - 0.05), (R * 0.4, top - 0.01), (0, top)], segments)


def neck(name, family, r=R + 0.03):
    """The helm's lower edge: it stops on the shoulders, it never hangs into the torso."""
    return forge.lathe(name, family, [(r - 0.04, -0.3), (r, -0.33), (r + 0.03, -0.5), (r - 0.01, -0.5)], 16)




# =====================================================================================
# The metal sets. Each is a culture of Elysium and a weight class, finished to the Wall Paladin's
# standard: a silhouette of its own, a centrepiece with the gem socket, a back piece, layered and
# trimmed plates. Flowing cloth is the real cloth (DRAPES).
# Gem sockets ("Gem" = the _Tint mesh) take the colour of the socketed gem, dark when empty.
# =====================================================================================
import armour_kit as kit  # noqa: E402  (after the shared shapes above: armour_kit uses them)

FRONT, BACK = -(H + 0.03), H + 0.03


# ---------- COPPER: Wayfarer's Bronze. The caravan guards of the Gilded Path.
# Elden Ring kin: the Exile and the Vagabond. An open bronze helm with a horsehair crest and cheek
# guards, a boiled-leather cuirass with a great bronze disc, pteruges of leather straps, shoulder
# discs, a round bronze-rimmed buckler on the back; a short sand cape and wine tabard.
CU = "Copper"


def copper_helm():
    parts = [helm_skull("Skull", CU), wall("Back", CU, 60, 300, -0.5, 0.02, R, 14),
             wall("CheekL", CU, 14, 58, -0.5, 0.0, R + 0.006, 4, flare=[1, 1.04, 1.08, 1.04, 1]),
             wall("CheekR", CU, 302, 346, -0.5, 0.0, R + 0.006, 4, flare=[1, 1.04, 1.08, 1.04, 1]),
             kit.hband("Brow", CU, 0.06, R + 0.012, 0.08), neck("Neck", LEATHER, R + 0.03)]
    # a Phrygian cap: the crown drawn up and curled forward over the brow, a nasal down the nose
    parts.append(forge.sweep("Cap", CU, kit.chamf(0.4), [(0, 0.24, 0.52), (0, 0.0, 0.76), (0, -0.28, 0.80), (0, -0.46, 0.68), (0, -0.52, 0.54)],
                             [(0.36, 0.2), (0.28, 0.2), (0.18, 0.14), (0.1, 0.08), (0.04, 0.04)], side=(1, 0, 0)))
    parts.append(kit.block("Nasal", CU, (0, -(R + 0.02), 0.1), (0, -(R + 0.035), -0.24), (0.04, 0.012), (0.03, 0.012), side=(1, 0, 0), c=0.3))
    parts.append(forge.sweep("Tail", WINE, kit.chamf(0.3), [(0, R * 0.9, 0.3), (0, R + 0.08, 0.0), (0, R + 0.1, -0.36)], [(0.06, 0.03), (0.08, 0.03), (0.05, 0.02)], side=(1, 0, 0)))
    parts += kit.rivets("Rivet", CU, [(math.sin(math.radians(a)) * (R + 0.02), -math.cos(math.radians(a)) * (R + 0.02), 0.06) for a in (-50, -25, 25, 50)], 0.02)
    return parts + socket("Gem", CU, (0, -(R + 0.025), 0.06), 0.022)


def copper_torso():
    parts = [shell("Harness", LEATHER, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             dome("Disc", CU, (0, FRONT - 0.01, 0.12), 0.24, "front", 0.05, 16)]
    parts += strap_x("Strap", STRAPS, FRONT + 0.005, 0.46, -0.3)
    parts += kit.rivets("Ring", CU, [(math.sin(math.radians(60 * i)) * 0.2, FRONT - 0.05, 0.12 + math.cos(math.radians(60 * i)) * 0.2) for i in range(6)], 0.025)
    parts += kit.buckle_belt("Belt", STRAPS, CU) + kit.pouch("Pouch", LEATHER, (0.3, FRONT - 0.04, -0.3))
    parts += kit.tassets("Pteruges", STRAPS, CU, rows=2, back=True, step=0.11)
    parts.append(forge.place(forge.lathe("Buckler", "Timber#6A5038", [(0.0, -0.02), (0.3, -0.02), (0.32, 0.0), (0.3, 0.02), (0.0, 0.03)], 16), at=(0, BACK + 0.06, 0.08), rot=(-90, 0, 0)))
    parts.append(forge.place(forge.arc("BucklerRim", CU, 0.31, 0, 360, [(-0.02, -0.02), (0.02, -0.02), (0.02, 0.02), (-0.02, 0.02)], 20), at=(0, BACK + 0.08, 0.08), rot=(90, 0, 0)))
    parts.append(forge.place(dome("Boss", CU, (0, 0, 0), 0.09, "up", 0.05, 10), at=(0, BACK + 0.1, 0.08), rot=(-90, 0, 0)))
    return parts + socket("Gem", CU, (0, FRONT - 0.06, 0.12), 0.05)


def spaulder(prefix, family, trim, reach=0.13, bottom=0.0, top=0.66):
    """One broad plate over the shoulder and down the arm, its lower edge trimmed (no stacked lames)."""
    return [shell(prefix, family, [(0.2, top), (0.46, top - 0.04), (H + reach - 0.03, top - 0.2), (H + reach, top - 0.4), (H + reach + 0.01, bottom + 0.06), (H + reach - 0.02, bottom)]),
            band(prefix + "Edge", trim, bottom + 0.02, H + reach + 0.012, 0.035)]


def copper_pauldron():
    return [lame("Pad", LEATHER, 0.64, 0.2, 0.42, H + 0.03), dome("Disc", CU, (H + 0.05, 0, 0.3), 0.36, "out", 0.09, 16), band("Strap", STRAPS, 0.05, H, 0.08)] + \
        kit.rivets("Rivet", CU, [(H + 0.1, math.sin(math.radians(a)) * 0.28, 0.3 + math.cos(math.radians(a)) * 0.28) for a in range(0, 360, 45)], 0.02, "out") + \
        [dome("Boss", CU, (H + 0.14, 0, 0.3), 0.08, "out", 0.04, 10)]


def copper_bracer():
    return vambrace(CU) + [band("Wrap", LEATHER, -0.35, H - 0.015, 0.14), band("Ring", CU, 0.2, H + 0.01, 0.05)]


def copper_glove():
    return glove(LEATHER) + [dome("Knuckle", CU, (0, -(H + 0.01), -0.12), 0.2, "front", 0.04, 10)]


def copper_greave():
    return [shell("Greave", CU, [(H - 0.05, -0.46), (H - 0.02, -0.3), (H + 0.02, 0.0), (H + 0.005, 0.3), (H - 0.03, 0.44)]),
            rib("Calf", CU, [(0, -H - 0.02, -0.38), (0, -H - 0.035, 0.0), (0, -H - 0.02, 0.36)]), dome("Knee", CU, (0, -H - 0.02, 0.44), 0.12, "front", 0.04, 10)]


def copper_boot():
    return boot(LEATHER) + [forge.sweep(f"Lace{i}", STRAPS, ARCH, [(0, 0.2 - i * 0.18, 0.0), (0, 0.13 - i * 0.18, 0.0)], [(1.04, 1.04)] * 2, side=(1, 0, 0)) for i in range(3)]


# ---------- IRON: the Footman. The levies of every city, dented and mended.
# Elden Ring kin: Godrick's soldiers and the Banished Knights. A kettle hat over a mail coif,
# a riveted brigandine breast with a plackart, one broad layered spaulder per arm, a quiver
# of javelins on the back; a grey surcoat front and back as real cloth.
FE = "Iron"


def iron_helm():
    parts = [helm_skull("Skull", FE, top=0.7), forge.lathe("Brim", FE, [(R - 0.02, 0.14), (R + 0.24, 0.02), (R + 0.26, 0.05), (R + 0.22, 0.07), (R - 0.02, 0.2)], 20),
             kit.hband("BrimRoll", FE, 0.03, R + 0.25, 0.03), forge.lathe("Coif", "Mail", [(R + 0.01, 0.14), (R + 0.02, -0.1), (R + 0.04, -0.5), (R, -0.5)], 16),
             wall("Face", "Mail@Visor", -40, 40, -0.5, -0.1, R + 0.03, 8)]
    parts += kit.rivets("Rivet", FE, [(math.sin(math.radians(a)) * (R * 0.98), -math.cos(math.radians(a)) * (R * 0.98), 0.32) for a in range(0, 360, 30)], 0.022)
    parts.append(rib("Ridge", FE, [(0, -(R * 0.9), 0.3), (0, 0, 0.7), (0, R * 0.9, 0.3)], out=(0, 0, 1)))
    return parts + socket("Gem", FE, (0, -(R + 0.02), 0.26), 0.022)


def iron_torso():
    parts = [shell("Gambeson", "Cloth#5A5248", [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Breast", FE, [(H + 0.01, -0.36), (H + 0.03, -0.2), (H + 0.03, 0.3), (0.5, 0.44), (H + 0.01, 0.44)])]
    parts += kit.rivets("Brig", "Brass", [(x, FRONT - 0.01, z) for x in (-0.36, -0.18, 0.18, 0.36) for z in (0.3, 0.14, -0.02)], 0.018)
    parts += kit.plackart("Plackart", FE, "Iron#5A5A5E", FRONT, -0.02, -0.34, 0.3) + kit.buckle_belt("Belt", STRAPS, FE)
    parts += kit.tassets("Fauld", FE, "Iron#5A5A5E", rows=2)
    parts.append(kit.block("Quiver", LEATHER, (-0.28, BACK + 0.1, -0.4), (0.24, BACK + 0.12, 0.5), (0.09, 0.07), (0.1, 0.08), side=(0, 1, 0)))
    parts += [kit.conduit(f"Javelin{i}", [(-0.2 + i * 0.07, BACK + 0.12, 0.3), (0.3 + i * 0.07, BACK + 0.12, 0.9)], radius=0.016, family="Timber#6A5038") for i in range(3)]
    parts += [forge.sweep(f"Head{i}", FE, kit.chamf(0.2), [(0.3 + i * 0.07, BACK + 0.12, 0.9), (0.36 + i * 0.07, BACK + 0.12, 1.02)], [(0.03, 0.012), (0.0, 0.0)], side=(0, 1, 0)) for i in range(3)]
    return parts + socket("Gem", FE, (0, FRONT - 0.06, 0.2), 0.045)


def iron_pauldron():
    return spaulder("Spaulder", FE, "Iron#5A5A5E", reach=0.13, bottom=0.02) + [band("Mail", "Mail", -0.1, H + 0.005, 0.18)] + \
        kit.rivets("Rivet", "Brass", [(H + 0.15, y, 0.12) for y in (-0.3, -0.1, 0.1, 0.3)], 0.022, "out")


def iron_bracer():
    return vambrace(FE) + [dome("Couter", FE, (0, H + 0.02, 0.46), 0.16, "back")] + kit.rivets("Rivet", "Brass", [(H + 0.01, 0, z) for z in (-0.3, -0.1, 0.1)], 0.02, "out")


def iron_glove():
    return gauntlet(FE, cuff_top=0.95, flare=0.04)


def iron_greave():
    return shin(FE) + [dome("Poleyn", FE, (0, -H - 0.01, 0.48), 0.18, "front"), band("Strap", STRAPS, 0.0, H + 0.01, 0.05)]


def iron_boot():
    return boot(LEATHER, DARK) + [forge.sweep("ToeCap", FE, ARCH, [(0, -0.6, -0.14), (0, -0.75, -0.18)], [(0.95, 0.72), (0.9, 0.64)], side=(1, 0, 0))]


# ---------- STEEL: the Knight. The sworn knights of the great houses.
# Elden Ring kin: the Carian and Lordsworn knights. A visored armet with a gilt brow, full plate
# with a plackart and a bossed gem, layered gilt-edged pauldrons, a kite shield on the back;
# a heraldic blue tabard and cape as real cloth.
ST, STG = "Steel", "Brass"


def steel_helm():
    """An armet: a beaked visor over the face, a comb, rondels guarding the strap at the nape."""
    beak = [0.96, 0.99, 1.03, 1.08, 1.13, 1.17, 1.13, 1.08, 1.03, 0.99, 0.96]
    parts = [helm_skull("Skull", ST), wall("Back", ST, 58, 302, -0.5, -0.02, R, 14), neck("Gorget", ST, R + 0.04),
             wall("Visor", ST + "@Visor", -58, 58, -0.48, 0.18, R + 0.035, 10, flare=beak),
             wall("Sight", BLACK + "@Visor", -40, 40, 0.0, 0.05, R + 0.09, 8, flare=beak[1:-1]), kit.hband("Brow", STG, 0.2, R + 0.035, 0.03),
             rib("Comb", ST, [(0, -(R * 0.9), 0.36), (0, -0.2, 0.68), (0, 0.3, 0.64), (0, R * 0.95, 0.3)], out=(0, 0, 1)),
             dome("Rondel", ST, (0, R + 0.06, -0.3), 0.12, "back", 0.03, 12), dome("RondelBoss", STG, (0, R + 0.09, -0.3), 0.04, "back", 0.02, 8)]
    for i in range(4):  # breaths on the visor's right side
        parts.append(kit.block(f"Breath{i}", BLACK + "@Visor", (0.2, -(R + 0.1), -0.12 - i * 0.07), (0.32, -(R + 0.06), -0.12 - i * 0.07), (0.008, 0.008), side=(0, 0, 1)))
    return parts + socket("Gem", STG, (0, -(R + 0.06), 0.26), 0.022)


def steel_torso():
    parts = [shell("Breast", ST, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)]),
             rib("Keel", ST, [(0, FRONT - 0.01, 0.0), (0, FRONT - 0.03, 0.42)])]
    parts += kit.plackart("Plackart", ST, STG, FRONT, 0.02, -0.34, 0.34) + kit.buckle_belt("Belt", STRAPS, STG)
    parts.append(kit.block("Badge", "Cloth#2A3A5A", (-0.26, FRONT - 0.02, 0.4), (-0.26, FRONT - 0.03, 0.2), (0.08, 0.008), (0.05, 0.008), side=(1, 0, 0), c=0.2))  # the house's badge over the heart
    parts += kit.cross("BadgeCross", STG, (-0.26, FRONT - 0.04, 0.31), 0.05)
    parts += kit.tassets("Tasset", ST, STG, rows=2)
    kite = [(-0.3, 0.0), (0.3, 0.0), (0.28, -0.3), (0.0, -0.62), (-0.28, -0.3)]
    shield = forge.sweep("Kite", ST, [(x, z) for x, z in kite], [(0, BACK + 0.05, 0.5), (0, BACK + 0.09, 0.5)], side=(1, 0, 0))
    parts.append(forge.place(shield, rot=(0, 0, 0)))
    parts += kit.cross("KiteCross", STG, (0, BACK + 0.1, 0.24), 0.14)
    return parts + socket("Gem", STG, (0, FRONT - 0.04, 0.24), 0.05)


def steel_pauldron():
    besagew = [dome("Besagew", ST, (0.3, -(H + 0.1), 0.2), 0.13, "front", 0.04, 12), dome("BesagewBoss", STG, (0.3, -(H + 0.14), 0.2), 0.04, "front", 0.02, 8)]
    return besagew + kit.pauldron("P", ST, STG, layers=3, reach=0.11) + [kit.block("Haute", ST, (0.1, -0.28, 0.6), (0.1, -0.28, 0.76), (0.2, 0.012), side=(1, 0, 0), c=0.3)]


def steel_bracer():
    return vambrace(ST) + [dome("Couter", ST, (0, H + 0.02, 0.46), 0.17, "back"), band("Edge", STG, 0.28, H, 0.03)]


def steel_glove():
    return gauntlet(ST, cuff_top=1.0, flare=0.05) + [band("CuffEdge", STG, 0.95, H + 0.055, 0.03)]


def steel_greave():
    return shin(ST) + [dome("Poleyn", ST, (0, -H - 0.01, 0.5), 0.19, "front"), band("Knee", STG, 0.32, H, 0.03)]


def steel_boot():
    return boot(ST, DARK, point=0.08) + [band("Cuff", STG, 0.4, H + 0.01, 0.03)]


# ---------- COLD IRON: the Rimeguard of the northern passes.
# Elden Ring kin: the Zamor knights. Smooth frost-grey plate with a swept crescent crest, ice
# shards (the gem) growing from the breast and shoulders, a white fur mantle cut in slabs;
# a pale fur cape as real cloth.
CI = "ColdIron"
FROST = "Cloth#E4E8EC"


def coldiron_helm():
    """A sallet: a smooth skull swept into a long tail over the nape, a bevor over mouth and chin,
    the eyes shadowed in the gap between them, a low crescent crest."""
    tail = [1.0, 1.02, 1.06, 1.1, 1.14, 1.18, 1.2, 1.2, 1.2, 1.18, 1.14, 1.1, 1.06, 1.02, 1.0]
    parts = [helm_skull("Skull", CI), wall("Tail", CI, 50, 310, -0.5, 0.06, R + 0.005, 14, flare=tail),
             kit.hband("Brim", "Silver", 0.06, R + 0.02, 0.035), neck("Neck", CI, R + 0.04),
             wall("Bevor", CI + "@Visor", -66, 66, -0.5, -0.08, R + 0.05, 10, flare=[1.0, 1.02, 1.05, 1.08, 1.1, 1.11, 1.1, 1.08, 1.05, 1.02, 1.0]),
             wall("BevorEdge", "Silver@Visor", -66, 66, -0.1, -0.07, R + 0.07, 10, flare=[1.0, 1.02, 1.05, 1.08, 1.1, 1.11, 1.1, 1.08, 1.05, 1.02, 1.0])]
    crescent = [(0, -0.3, 0.50), (0, -0.05, 0.72), (0, 0.3, 0.74), (0, 0.6, 0.58), (0, 0.72, 0.42)]
    parts.append(forge.sweep("Crest", CI, kit.chamf(0.3), crescent, [(0.03, 0.04), (0.035, 0.09), (0.03, 0.09), (0.02, 0.06), (0.004, 0.01)], side=(1, 0, 0)))
    parts += [shard(f"Rime{s}", (s * (R - 0.02), 0.1, 0.36), 0.12, (s * 0.04, 0.06)) for s in (-1, 1)]
    return parts + socket("Gem", CI, (0, -(R + 0.03), 0.18), 0.022)


def shard(name, at, height, lean=(0, 0)):
    x, y, z = at
    return forge.sweep(name, GEM, kit.chamf(0.5), [(x, y, z), (x + lean[0], y + lean[1], z + height)], [(0.04, 0.03), (0.0, 0.0)], side=(1, 0, 0))


def coldiron_torso():
    parts = [shell("Breast", CI, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    parts += kit.plackart("Plackart", CI, "Silver", FRONT, 0.0, -0.34, 0.32) + kit.buckle_belt("Belt", DARK, "Silver")
    for s in (-1, 1):  # the fur mantle, cut in slabs, over both shoulders
        for k in range(4):
            x = s * (0.1 + k * 0.11)
            parts.append(kit.block(f"Fur{s}{k}", FROST, (x, 0.0, 0.58), (x * 1.04, FRONT - 0.07, 0.36 - 0.03 * (k % 2)), (0.065, 0.045), (0.05, 0.02), side=(1, 0, 0)))
            parts.append(kit.block(f"FurB{s}{k}", FROST, (x, 0.0, 0.58), (x * 1.04, BACK + 0.07, 0.3 - 0.04 * (k % 2)), (0.065, 0.045), (0.05, 0.02), side=(1, 0, 0)))
    parts += [shard(f"Shard{i}", (x, FRONT - 0.04, z), h, (lx, -0.02)) for i, (x, z, h, lx) in enumerate(((-0.12, 0.18, 0.16, -0.04), (0.0, 0.2, 0.22, 0.0), (0.12, 0.18, 0.14, 0.05)))]
    parts += kit.tassets("Tasset", CI, "Silver", rows=2)
    return parts + socket("Gem", "Silver", (0, FRONT - 0.04, 0.1), 0.05)


def coldiron_pauldron():
    return [lame("Under", CI, 0.64, 0.1, 0.46, H + 0.05), dome("Cop", CI, (H + 0.04, 0, 0.36), 0.42, "out", 0.16, 18), band("Rim", "Silver", 0.1, H + 0.06, 0.03)] + [shard(f"Shard{i}", (H + 0.14, -0.12 + i * 0.12, 0.5), 0.12 + 0.05 * (i % 2), (0.04, 0)) for i in range(3)] + \
        [kit.block(f"Fur{k}", FROST, (0.1 + k * 0.1, -0.25 + k * 0.12, 0.68), (0.18 + k * 0.12, -0.2 + k * 0.12, 0.46), (0.06, 0.05), (0.04, 0.03), side=(0, 1, 0)) for k in range(3)]


def coldiron_bracer():
    return vambrace(CI) + [band("Edge", "Silver", 0.28, H, 0.03), shard("Shard", (H + 0.01, 0, 0.1), 0.12, (0.03, 0))]


def coldiron_glove():
    return gauntlet(CI, cuff_top=1.0, flare=0.06) + [kit.block(f"Fur{i}", FROST, (math.sin(a) * (H + 0.03), -math.cos(a) * (H + 0.03), 1.0), (math.sin(a) * (H + 0.06), -math.cos(a) * (H + 0.06), 0.8), (0.05, 0.035), side=(0, 0, 1)) for i, a in enumerate(math.radians(d) for d in range(0, 360, 45))]


def coldiron_greave():
    return shin(CI) + [dome("Poleyn", CI, (0, -H - 0.01, 0.5), 0.18, "front"), band("Knee", "Silver", 0.32, H, 0.03)]


def coldiron_boot():
    return boot(CI, DARK) + [kit.block(f"Fur{i}", FROST, (math.sin(a) * H, -math.cos(a) * H, 0.52), (math.sin(a) * (H + 0.05), -math.cos(a) * (H + 0.05), 0.3), (0.06, 0.04), side=(0, 0, 1)) for i, a in enumerate(math.radians(d) for d in range(0, 360, 45))]


# ---------- CRIMSON STEEL: the Sanguine knights of the blood houses.
# Elden Ring kin: the Bloodhound knights and Mohg's cult. Deep red fluted plate edged with small
# thorns, blood channels that glow (the gem) down the breast, a fluted visor, thorned layered
# pauldrons; a black-red cape and tabard as real cloth.
CR = "CrimsonSteel#C8484C"
CRD = "Iron#3A2A2C"


def thorns(prefix, family, points, length=0.06, facing=(0, -1, 0)):
    return [forge.sweep(f"{prefix}{i}", family, kit.chamf(0.4), [p, (p[0] + facing[0] * length, p[1] + facing[1] * length, p[2] + facing[2] * length + 0.02)], [(0.02, 0.02), (0.0, 0.0)], side=(1, 0, 0) if facing[0] == 0 else (0, 1, 0)) for i, p in enumerate(points)]


def crimsonsteel_helm():
    """A hounskull: the visor drawn out into a blunt snout like a hound's muzzle, sights cut along its
    top, breaths pierced down its sides; a thorned ridge over the crown."""
    parts = [helm_skull("Skull", CR), wall("Back", CR, 58, 302, -0.5, -0.02, R, 14), neck("Gorget", CRD, R + 0.04),
             wall("Visor", CR + "@Visor", -60, 60, -0.48, 0.2, R + 0.03, 10)]
    snout = forge.lathe("Snout", CR + "@Visor", [(0.3, -0.02), (0.29, 0.04), (0.21, 0.16), (0.12, 0.3), (0.05, 0.4), (0, 0.42)], 8, squash=0.8)
    snout = forge.place(snout, at=(0, -(R + 0.0), -0.06), rot=(90, 0, 22.5))
    parts.append(snout)
    for s in (-1, 1):
        parts.append(kit.block(f"Sight{s}", BLACK + "@Visor", (s * 0.06, -(R + 0.1), 0.14), (s * 0.2, -(R + 0.04), 0.1), (0.014, 0.01), side=(0, 0, 1)))
        for i in range(3):
            parts.append(dome(f"Breath{s}{i}", BLACK + "@Visor", (s * (0.17 - i * 0.03), -(R + 0.1 + i * 0.05), -0.12 - i * 0.02), 0.016, "out" if s > 0 else "in", 0.006, 6))
    parts.append(rib("Ridge", CRD + "@Visor", [(0, -(R + 0.02), 0.2), (0, -(R + 0.18), 0.12), (0, -(R + 0.4), -0.05)], out=(0, -0.4, 1)))
    for k in range(5):  # a ridge of thorns over the crown
        parts += thorns(f"Thorn{k}", CRD, [(0, -0.3 + k * 0.16, 0.64 - abs(k - 2) * 0.03)], 0.05, (0, 0, 1))
    return parts + socket("Gem", CRD, (0, -(R + 0.035), 0.3), 0.022)


def crimsonsteel_torso():
    parts = [shell("Breast", CR, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    for i, x in enumerate((-0.24, -0.08, 0.08, 0.24)):  # fluting down the breast, blood glowing in the channels
        parts.append(rib(f"Flute{i}", CRD, [(x, FRONT - 0.01, 0.4), (x * 1.1, FRONT - 0.03, 0.0), (x * 0.9, FRONT - 0.01, -0.32)]))
        parts.append(forge.sweep(f"Channel{i}", GEM, [(-0.006, -0.004), (0.006, -0.004), (0.006, 0.004), (-0.006, 0.004)], [(x + 0.08, FRONT - 0.005, 0.36), (x * 1.1 + 0.08, FRONT - 0.02, 0.0), (x * 0.9 + 0.08, FRONT - 0.005, -0.28)], side=(1, 0, 0)))
    parts += kit.buckle_belt("Belt", "Leather#2A1E1E", CRD) + kit.tassets("Tasset", CR, CRD, rows=2, back=True)
    parts += thorns("Thorn", CRD, [(x, FRONT, 0.46) for x in (-0.36, -0.18, 0.18, 0.36)], 0.06, (0, -1, 0))
    return parts + socket("Gem", CRD, (0, FRONT - 0.05, 0.2), 0.05)


def crimsonsteel_pauldron():
    parts = kit.pauldron("P", CR, CRD, layers=2, reach=0.13, drop=0.2, top=0.68)
    parts.append(kit.block("Flange", CR, (0.24, -0.3, 0.68), (0.24, 0.3, 0.68), (0.012, 0.045), (0.012, 0.045), side=(1, 0, 0), c=0.35))
    return parts + thorns("Thorn", CRD, [(H + 0.1, -0.2 + i * 0.1, 0.56) for i in range(5)], 0.08, (1, 0, 0))


def crimsonsteel_bracer():
    return vambrace(CR) + [band("Edge", CRD, 0.28, H, 0.03)] + thorns("Thorn", CRD, [(H + 0.01, 0, z) for z in (-0.2, 0.0)], 0.06, (1, 0, 0))


def crimsonsteel_glove():
    return gauntlet(CR, cuff_top=1.0, flare=0.05) + thorns("Knuckle", CRD, [(-0.25 + i * 0.25, -(H + 0.02), -0.1) for i in range(3)], 0.05)


def crimsonsteel_greave():
    return shin(CR) + [dome("Poleyn", CR, (0, -H - 0.01, 0.5), 0.19, "front")] + thorns("Knee", CRD, [(0, -H - 0.12, 0.5)], 0.08)


def crimsonsteel_boot():
    return boot(CR, DARK, point=0.12)


# ---------- MITHRAL: the Leafguard of the elven ruins.
# Elden Ring kin: Malenia's and the Haligtree's slender plate. Pale blue-silver plate in swept
# leaves, a helm with leaves laid back from the temples and a leaf crest, leaf-scaled breast,
# swept leaf pauldrons; a pale sage cape and tabard as real cloth.
MI = "Silver#E0F0FF"
LEAF = [(-0.5, 0.0), (-0.3, 0.012), (0.0, 0.016), (0.3, 0.012), (0.5, 0.0), (0.3, -0.008), (0.0, -0.012), (-0.3, -0.008)]


def leaf(name, family, base, tip, width=0.16):
    """A long leaf blade from base to tip, widest a third of the way along."""
    mid = tuple(b + (t - b) * 0.35 for b, t in zip(base, tip))
    return forge.sweep(name, family, LEAF, [base, mid, tip], [(width * 0.6, 1), (width, 1.2), (0.0, 0.0)], side=(0, 0, 1) if abs(tip[2] - base[2]) < 0.6 * math.dist(base, tip) else (1, 0, 0))


def mithral_helm():
    """An open elven helm: the face shows, framed by a leaf nasal and leaf cheek guards; leaves laid back
    from the temples and a leaf crest."""
    parts = [helm_skull("Skull", MI), wall("Back", MI, 64, 296, -0.5, -0.02, R, 14), neck("Neck", MI, R + 0.03),
             kit.hband("Brow", "Gold", 0.12, R + 0.02, 0.03), leaf("Nasal", MI, (0, -(R + 0.03), 0.14), (0, -(R + 0.06), -0.24), 0.08)]
    for s in (-1, 1):
        for i in range(3):
            parts.append(leaf(f"Leaf{s}{i}", MI, (s * (R - 0.02), -0.25 + i * 0.12, 0.16 + i * 0.1), (s * (R + 0.08), 0.35 + i * 0.12, 0.3 + i * 0.12), 0.14 - i * 0.02))
        parts.append(leaf(f"Cheek{s}", MI, (s * (R - 0.04), -0.32, 0.1), (s * (R - 0.02), -0.4, -0.42), 0.16))
    parts.append(leaf("Crest", MI, (0, -0.4, 0.54), (0, 0.5, 0.66), 0.12))
    return parts + socket("Gem", "Gold", (0, -(R + 0.04), 0.2), 0.022)


def mithral_torso():
    parts = [shell("Breast", MI, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    for r in range(3):  # leaf scales down the stomach
        for i in range(5):
            x = -0.32 + i * 0.16 + (r % 2) * 0.08
            if abs(x) > 0.38:
                continue
            parts.append(leaf(f"Scale{r}{i}", MI, (x, FRONT - 0.01 - r * 0.005, 0.02 - r * 0.12), (x, FRONT - 0.03 - r * 0.005, -0.12 - r * 0.12), 0.1))
    parts += [leaf(f"Vine{s}", "Gold", (s * 0.06, FRONT - 0.02, 0.4), (s * 0.4, FRONT - 0.02, 0.1), 0.06) for s in (-1, 1)]
    parts += kit.buckle_belt("Belt", DARK, "Gold") + kit.tassets("Tasset", MI, "Gold", rows=2)
    return parts + socket("Gem", "Gold", (0, FRONT - 0.04, 0.24), 0.05)


def mithral_pauldron():
    parts = [shell("Cap", MI, [(0.2, 0.64), (0.46, 0.6), (H + 0.07, 0.44), (H + 0.09, 0.32), (H + 0.06, 0.28)]), band("CapEdge", "Gold", 0.3, H + 0.09, 0.025)]
    for row, z in enumerate((0.36, 0.2)):  # leaves laid down the arm, overlapping like feathers
        for i in range(3):
            y = (-0.26 + i * 0.26) * (1 - 0.1 * row)
            parts.append(leaf(f"Leaf{row}{i}", MI, (H + 0.09 + row * 0.02, y, z), (H + 0.12 + row * 0.02, y * 1.1, z - 0.42), 0.15))
    return parts


def mithral_bracer():
    return vambrace(MI) + [leaf("Leaf", MI, (H + 0.01, 0, -0.3), (H + 0.04, 0, 0.36), 0.14), band("Edge", "Gold", 0.28, H, 0.02)]


def mithral_glove():
    return gauntlet(MI, cuff_top=1.0, flare=0.04, knuckles=1) + [leaf("Leaf", MI, (0, -(H + 0.02), 0.9), (0, -(H + 0.04), 0.3), 0.12)]


def mithral_greave():
    return shin(MI) + [leaf("Leaf", MI, (0, -(H + 0.02), -0.3), (0, -(H + 0.05), 0.56), 0.18)]


def mithral_boot():
    return boot(MI, DARK, point=0.14)


# ---------- ADAMANTINE: the Bastion, siege plate of the deep forges.
# Elden Ring kin: the Bull-Goat and Tree Sentinel plate. Massive rounded green-black plate,
# a great helm with short curled horns, a breast like a gate with a bossed gem, huge stacked
# pauldrons, a tower-shield slab on the back; a dark tabard as real cloth.
AD = "Steel#3E5C4A"
ADT = "Brass#8A7A50"


def adamantine_helm():
    skull = forge.lathe("Skull", AD, [(R + 0.04, -0.05), (R + 0.05, 0.3), (R * 0.98, 0.5), (R * 0.84, 0.62), (R * 0.45, 0.7), (0, 0.72)], 16, square=3)
    parts = [skull, wall("Face", AD + "@Visor", -56, 56, -0.5, 0.1, R + 0.07, 10), wall("Back", AD, 56, 304, -0.5, -0.05, R + 0.03, 14), neck("Neck", AD, R + 0.06),
             wall("Sight", BLACK + "@Visor", -34, 34, -0.02, 0.04, R + 0.1, 8), kit.hband("Brow", ADT, 0.14, R + 0.06, 0.05)]
    for s in (-1, 1):  # short horns curling forward from the temples
        horn = [(s * (R + 0.02), 0.0, 0.44), (s * (R + 0.18), -0.04, 0.52), (s * (R + 0.26), -0.16, 0.48), (s * (R + 0.24), -0.26, 0.36)]
        parts.append(forge.sweep(f"Horn{s}", "Bone#B0A890", kit.chamf(0.4), horn, [(0.08, 0.08), (0.065, 0.065), (0.045, 0.045), (0.01, 0.01)], side=(0, 1, 0)))
    parts += kit.rivets("Rivet", ADT, [(math.sin(math.radians(a)) * (R + 0.08), -math.cos(math.radians(a)) * (R + 0.08), -0.3) for a in (-40, -20, 0, 20, 40)], 0.025)
    return parts + socket("Gem", ADT, (0, -(R + 0.09), 0.26), 0.022)


def adamantine_torso():
    front = -(H + 0.06)
    parts = [shell("Breast", AD, [(0.5, -0.5), (0.53, -0.3), (H + 0.06, -0.05), (H + 0.06, 0.3), (0.53, 0.44), (0.36, 0.5)])]
    for s in (-1, 1):  # the gate: two leaves of plate meeting at a bossed seam
        parts.append(kit.block(f"Leaf{s}", AD, (s * 0.2, front - 0.01, -0.36), (s * 0.2, front - 0.01, 0.4), (0.19, 0.025), side=(1, 0, 0), c=0.15))
        parts += kit.rivets(f"Stud{s}", ADT, [(s * 0.2, front - 0.04, z) for z in (0.3, 0.1, -0.1, -0.3)], 0.035)
    parts.append(kit.block("Seam", ADT, (0, front - 0.03, -0.38), (0, front - 0.03, 0.42), (0.03, 0.02), side=(1, 0, 0)))
    parts += kit.buckle_belt("Belt", DARK, ADT, r=H + 0.07) + kit.tassets("Tasset", AD, ADT, rows=2, back=True)
    parts.append(kit.block("Tower", AD, (0, BACK + 0.08, -0.45), (0, BACK + 0.08, 0.6), (0.38, 0.035), side=(1, 0, 0), c=0.1))
    parts.append(kit.block("TowerRim", ADT, (0, BACK + 0.12, 0.56), (0, BACK + 0.12, 0.6), (0.38, 0.02), side=(1, 0, 0), c=0.1))
    return parts + socket("Gem", ADT, (0, front - 0.06, 0.14), 0.06)


def adamantine_pauldron():
    return kit.pauldron("P", AD, ADT, layers=3, reach=0.16, drop=0.17, top=0.7) + kit.rivets("Rivet", ADT, [(H + 0.17, y, 0.4) for y in (-0.2, 0.0, 0.2)], 0.03, "out")


def adamantine_bracer():
    return [shell("Vambrace", AD, [(H - 0.01, -0.44), (H + 0.04, -0.3), (H + 0.05, 0.25), (H + 0.01, 0.38)]), band("Edge", ADT, 0.0, H + 0.055, 0.05), dome("Couter", AD, (0, H + 0.03, 0.46), 0.18, "back")]


def adamantine_glove():
    return gauntlet(AD, cuff_top=1.0, flare=0.09) + kit.rivets("Knuckle", ADT, [(-0.25 + i * 0.25, -(H + 0.03), -0.1) for i in range(3)], 0.04)


def adamantine_greave():
    return [shell("Greave", AD, [(H - 0.02, -0.48), (H + 0.04, -0.3), (H + 0.06, 0.2), (H + 0.02, 0.42)]), dome("Poleyn", AD, (0, -H - 0.04, 0.48), 0.21, "front"), band("Edge", ADT, 0.2, H + 0.065, 0.04)]


def adamantine_boot():
    return boot(AD, DARK, toe=1.08)


# ---------- SILVER: the Nightwardens who walk the Valley after dark.
# Elden Ring kin: the Night's Cavalry inverted and the Carian moon knights. Polished silver
# with moon crescents, a rounded close helm with a crescent brow and a narrow sight, a silver
# moon on the breast (the gem as its full moon), a lantern at the hip; a midnight blue cape.
AG = "Silver"
NIGHT = "Cloth#1E2A44"


def silver_helm():
    """A fluted close helm: ribs radiate from the crown like moonlight, the mask is cut with a T sight,
    a crescent sits on the brow."""
    parts = [helm_skull("Skull", AG), wall("Back", AG, 56, 304, -0.5, -0.02, R, 14), neck("Neck", AG, R + 0.04),
             wall("Mask", AG + "@Visor", -56, 56, -0.48, 0.14, R + 0.03, 10),
             kit.block("SightH", BLACK + "@Visor", (-0.28, -(R + 0.06), 0.04), (0.28, -(R + 0.06), 0.04), (0.02, 0.012), side=(0, 0, 1), c=0.3),
             kit.block("SightV", BLACK + "@Visor", (0, -(R + 0.065), 0.04), (0, -(R + 0.065), -0.3), (0.02, 0.012), side=(1, 0, 0), c=0.3)]
    for i in range(8):  # flutes from the crown down to the brim
        a = math.radians(22.5 + 45 * i)
        ca, sa = math.sin(a), -math.cos(a)
        parts.append(rib(f"Flute{i}", "Gold", [(ca * R * 0.32, sa * R * 0.32, 0.68), (ca * R * 0.86, sa * R * 0.86, 0.52), (ca * R * 1.03, sa * R * 1.03, 0.3)], out=(ca, sa, 0.5)))
    parts.append(forge.place(forge.arc("Crescent", "Gold", 0.13, -120, 120, [(-0.014, 0.0), (0.014, 0.0), (0.014, 0.03), (-0.014, 0.03)], 12), at=(0, -(R + 0.02), 0.3), rot=(90, 0, 0)))
    return parts + socket("Gem", "Gold", (0, -(R + 0.04), 0.3), 0.022)


def silver_torso():
    parts = [shell("Breast", AG, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    parts.append(forge.place(forge.arc("Moon", "Gold", 0.2, -140, 140, [(-0.025, 0.0), (0.025, 0.0), (0.025, 0.04), (-0.025, 0.04)], 16), at=(0, FRONT - 0.01, 0.16), rot=(90, 0, 0)))
    parts += [dome(f"Star{i}", "Gold", (x, FRONT - 0.01, z), 0.025, "front", 0.012, 6) for i, (x, z) in enumerate(((-0.34, 0.36), (0.3, 0.4), (0.38, 0.1), (-0.36, 0.0)))]
    parts += kit.plackart("Plackart", AG, "Gold", FRONT, -0.1, -0.34, 0.3) + kit.buckle_belt("Belt", NIGHT, AG) + kit.tassets("Tasset", AG, "Gold", rows=2)
    parts.append(kit.block("Lantern", AG, (-0.34, FRONT - 0.09, -0.56), (-0.34, FRONT - 0.09, -0.38), (0.07, 0.06), side=(1, 0, 0), c=0.35))
    parts += kit.cell("Moonlight", (-0.34, FRONT - 0.09, -0.47), 0.12, 0.045, cage=AG)
    return parts + socket("Gem", "Gold", (0, FRONT - 0.04, 0.16), 0.06)


def silver_pauldron():
    return kit.pauldron("P", AG, "Gold", layers=3, reach=0.1) + [forge.place(forge.arc("Crescent", "Gold", 0.1, -120, 120, [(-0.012, 0.0), (0.012, 0.0), (0.012, 0.02), (-0.012, 0.02)], 10), at=(H + 0.12, 0, 0.42), rot=(90, 0, 90))]


def silver_bracer():
    return vambrace(AG) + [band("Edge", "Gold", 0.28, H, 0.03), dome("Couter", AG, (0, H + 0.02, 0.46), 0.16, "back")]


def silver_glove():
    return gauntlet(AG, cuff_top=1.0, flare=0.05) + [band("CuffEdge", "Gold", 0.95, H + 0.055, 0.03)]


def silver_greave():
    return shin(AG) + [dome("Poleyn", AG, (0, -H - 0.01, 0.5), 0.18, "front"), band("Knee", "Gold", 0.32, H, 0.03)]


def silver_boot():
    return boot(AG, DARK, point=0.1)


# ---------- GOLD: the Sunwardens of the Gilded Path.
# Elden Ring kin: the Golden Order and Leyndell's knights. Ornate gold plate with sun rays,
# a lion-browed great helm with a sunburst on the crown, a sun disc on the breast, ray-edged
# pauldrons, a white tabard and gold-ochre cape as real cloth.
AU = "Gold"
AUD = "Brass#8A6A30"


def sunburst(prefix, family, at, r0, r1, count=12, facing="front"):
    x, y, z = at
    parts = []
    for i in range(count):
        a = 2 * math.pi * i / count
        length = r1 if i % 2 == 0 else (r0 + r1) / 2
        if facing == "front":
            p0, p1 = (x + math.cos(a) * r0, y, z + math.sin(a) * r0), (x + math.cos(a) * length, y, z + math.sin(a) * length)
            side = (0, 1, 0)
        else:
            p0, p1 = (x, y + math.cos(a) * r0, z + math.sin(a) * r0), (x, y + math.cos(a) * length, z + math.sin(a) * length)
            side = (1, 0, 0)
        parts.append(forge.sweep(f"{prefix}{i}", family, kit.chamf(0.3), [p0, p1], [(0.025, 0.01), (0.004, 0.006)], side=side))
    return parts


def gold_helm():
    """A flat-topped great helm with a low crown of points round its rim, a cross-cut sight, a lion's brow
    and the sun's halo behind."""
    great = forge.lathe("Great", AU, [(R + 0.04, -0.5), (R + 0.045, 0.42), (R * 0.98, 0.56), (R * 0.8, 0.6), (0, 0.61)], 16, square=3)
    parts = [great, wall("Face", AU + "@Visor", -52, 52, -0.48, 0.44, R + 0.075, 10), neck("Gorget", AU, R + 0.06),
             kit.hband("Crown", AUD, 0.47, R + 0.055, 0.05),
             kit.block("SightH", BLACK + "@Visor", (-0.3, -(R + 0.11), 0.06), (0.3, -(R + 0.11), 0.06), (0.024, 0.012), side=(0, 0, 1), c=0.3),
             kit.block("SightV", BLACK + "@Visor", (0, -(R + 0.115), 0.2), (0, -(R + 0.115), -0.36), (0.022, 0.012), side=(1, 0, 0), c=0.3)]
    for i in range(12):  # the crown's low points
        a = math.radians(15 + 30 * i)
        x, y = math.sin(a) * (R + 0.06), -math.cos(a) * (R + 0.06)
        parts.append(forge.sweep(f"CrownPoint{i}", AUD, kit.chamf(0.3), [(x, y, 0.48), (x, y, 0.6)], [(0.05, 0.022), (0.0, 0.0)], side=(math.cos(a), math.sin(a), 0)))
    for s in (-1, 1):  # a lion's brow over the sight
        parts.append(rib(f"Brow{s}", AUD + "@Visor", [(s * 0.02, -(R + 0.12), 0.16), (s * 0.2, -(R + 0.11), 0.14), (s * 0.34, -(R + 0.06), 0.1)]))
    parts.append(forge.place(forge.arc("CrestSun", AU, 0.5, 0, 360, [(-0.02, -0.02), (0.02, -0.02), (0.02, 0.02), (-0.02, 0.02)], 24), at=(0, R + 0.1, 0.3), rot=(90, 0, 0)))
    parts += sunburst("CrestRay", AU, (0, R + 0.1, 0.3), 0.5, 0.64, 16)
    return parts + socket("Gem", AUD, (0, -(R + 0.1), 0.32), 0.022)


def gold_torso():
    parts = [shell("Breast", AU, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    parts += [dome("Sun", AUD, (0, FRONT - 0.01, 0.16), 0.16, "front", 0.04, 12)] + sunburst("Ray", AU, (0, FRONT - 0.02, 0.16), 0.16, 0.3, 12)
    parts += kit.plackart("Plackart", AU, AUD, FRONT, -0.12, -0.34, 0.3) + kit.buckle_belt("Belt", WINE, AUD) + kit.tassets("Tasset", AU, AUD, rows=2)
    parts += kit.seal("Seal", (0.3, FRONT - 0.02, -0.06), wax="Cloth#C8A040", press=AUD)
    return parts + socket("Gem", AUD, (0, FRONT - 0.05, 0.16), 0.06)


def gold_pauldron():
    return kit.pauldron("P", AU, AUD, layers=3, reach=0.12) + sunburst("Ray", AU, (H + 0.15, 0, 0.36), 0.08, 0.2, 10, "side")


def gold_bracer():
    return vambrace(AU) + [band("Edge", AUD, 0.28, H, 0.03), dome("Couter", AU, (0, H + 0.02, 0.46), 0.17, "back")]


def gold_glove():
    return gauntlet(AU, cuff_top=1.05, flare=0.06) + [band("CuffEdge", AUD, 1.0, H + 0.065, 0.03)]


def gold_greave():
    return shin(AU) + [dome("Poleyn", AU, (0, -H - 0.01, 0.5), 0.19, "front"), band("Knee", AUD, 0.32, H, 0.03)]


def gold_boot():
    return boot(AU, DARK, point=0.1)


# ---------- OBSIDIAN: the Glasswrought of the Desert of Glass.
# Elden Ring kin: the Black Knife assassins. Sharp faceted black glass plates, a slit mask with
# a glass blade crest, shards on the shoulders, a glass dagger rack on the back; a dark cape.
OB = "Obsidian"
OBL = "Leather#2A2626"


def obsidian_helm():
    parts = [forge.lathe("Skull", OB, [(R, -0.05), (R + 0.01, 0.3), (R * 0.9, 0.54), (R * 0.6, 0.7), (0, 0.76)], 8), wall("Back", OBL, 60, 300, -0.5, 0.0, R, 14),
             neck("Wrap", OBL, R + 0.03), wall("Mask", OB + "@Visor", -60, 60, -0.5, -0.02, R + 0.03, 6), wall("Slit", "Gem@Visor", -38, 38, 0.05, 0.09, R + 0.05, 6)]
    parts.append(forge.sweep("Blade", OB, kit.chamf(0.6), [(0, -0.3, 0.6), (0, 0.1, 0.84), (0, 0.6, 0.6)], [(0.012, 0.03), (0.012, 0.08), (0.004, 0.01)], side=(1, 0, 0)))
    for s in (-1, 1):  # glass shards swept back over the temples, low to the head
        for i in range(2):
            parts.append(forge.sweep(f"CrestShard{s}{i}", OB, kit.chamf(0.6), [(s * (R - 0.04), -0.2 + i * 0.16, 0.34 + i * 0.1), (s * (R + 0.04), 0.4 + i * 0.12, 0.44 + i * 0.1)], [(0.035, 0.012), (0.0, 0.0)], side=(0, 0, 1)))
    return parts + socket("Gem", OB, (0, -(R + 0.02), 0.3), 0.022)


def obsidian_torso():
    parts = [shell("Wrap", OBL, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)])]
    for i, (x, z, w, h) in enumerate(((-0.2, 0.22, 0.17, 0.18), (0.2, 0.22, 0.17, 0.18), (0, -0.08, 0.3, 0.14))):  # faceted glass plates
        parts.append(kit.block(f"Plate{i}", OB, (x, FRONT - 0.005, z), (x, FRONT - 0.04, z), (w, h), (w * 0.85, h * 0.85), side=(1, 0, 0), c=0.45))
    parts += kit.buckle_belt("Belt", OBL, OB)
    parts += [forge.sweep(f"Collar{i}", OB, kit.chamf(0.6), [(x, FRONT - 0.01, 0.4), (x * 1.2, FRONT - 0.05, 0.52)], [(0.05, 0.015), (0.0, 0.0)], side=(1, 0, 0)) for i, x in enumerate((-0.3, -0.15, 0.15, 0.3))]
    parts.append(forge.sweep("Sash", "Cloth#3A2030", [(-0.05, -0.01), (0.05, -0.01), (0.05, 0.01), (-0.05, 0.01)], [(-0.42, FRONT - 0.005, 0.44), (0.0, FRONT - 0.015, 0.0), (0.42, FRONT - 0.005, -0.36)], side=(0.7, 0, 0.7)))
    for i in range(4):  # a rack of glass daggers on the back
        x = -0.24 + i * 0.16
        parts.append(forge.sweep(f"Dagger{i}", OB, kit.chamf(0.6), [(x, BACK + 0.06, -0.1), (x, BACK + 0.06, 0.5)], [(0.04, 0.012), (0.0, 0.0)], side=(1, 0, 0)))
        parts.append(kit.block(f"Hilt{i}", OBL, (x, BACK + 0.06, -0.24), (x, BACK + 0.06, -0.1), (0.02, 0.02), side=(1, 0, 0)))
    parts.append(kit.block("Rack", OBL, (-0.34, BACK + 0.05, -0.12), (0.34, BACK + 0.05, -0.12), (0.03, 0.02), side=(0, 0, 1)))
    return parts + kit.tassets("Tasset", OB, OBL, rows=1, back=True) + socket("Gem", OB, (0, FRONT - 0.05, -0.08), 0.05)


def obsidian_pauldron():
    parts = [lame("Wrap", OBL, 0.6, 0.0, 0.42, H + 0.02)]
    for row, z in enumerate((0.66, 0.44, 0.22)):  # glass lames, each overlapping the one below, cut with a facet ridge
        r = H + 0.07 - row * 0.012
        parts.append(lame(f"Plate{row}", OB, z, z - 0.24, r, r + 0.02))
        parts.append(rib(f"Facet{row}", OB, [(r + 0.02, -0.2, z - 0.06), (r + 0.035, 0.0, z - 0.12), (r + 0.02, 0.2, z - 0.06)], out=(1, 0, 0)))
    return parts


def obsidian_bracer():
    return [shell("Wrap", OBL, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)]), lame("Plate", OB, 0.28, -0.1, H + 0.02, H + 0.035), lame("Plate2", OB, -0.12, -0.4, H + 0.03, H + 0.02),
            rib("Facet", OB, [(H + 0.05, 0, -0.36), (H + 0.06, 0, 0.24)], out=(1, 0, 0))]


def obsidian_glove():
    return glove(OBL, 0.85) + [kit.block("Plate", OB, (0, -(H + 0.01), -0.3), (0, -(H + 0.04), 0.2), (0.3, 0.02), (0.24, 0.02), side=(1, 0, 0), c=0.45)]


def obsidian_greave():
    return [shell("Wrap", OBL, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), lame("Plate", OB, 0.42, 0.02, H + 0.01, H + 0.03), lame("Plate2", OB, 0.0, -0.4, H + 0.03, H + 0.01),
            rib("Facet", OB, [(0, -(H + 0.05), -0.36), (0, -(H + 0.06), 0.4)]), dome("Knee", OB, (0, -H - 0.02, 0.48), 0.14, "front", 0.04, 6)]


def obsidian_boot():
    return boot(OBL, DARK, point=0.16)


# ---------- PLATINUM: the Hallowed, keepers of the reliquary vaults.
# Elden Ring kin: the Cleanrot knights. A tall rounded helm pierced with a filigree of vertical
# slits, slim fluted pale plate laced with brass filigree, a reliquary locket, long tabard
# and a pale cape as real cloth.
PT = "Platinum"
PTB = "Brass"


def platinum_helm():
    skull = forge.lathe("Skull", PT, [(R, -0.05), (R, 0.32), (R * 0.97, 0.5), (R * 0.86, 0.64), (R * 0.6, 0.74), (R * 0.25, 0.8), (0, 0.81)], 16)
    parts = [skull, wall("Face", PT + "@Visor", -58, 58, -0.48, 0.3, R + 0.025, 10), wall("Back", PT, 58, 302, -0.5, -0.02, R, 14), neck("Gorget", PT, R + 0.04),
             kit.hband("Brow", PTB, 0.32, R + 0.02, 0.03)]
    for i in range(9):  # the pierced filigree: rows of vertical slits over the face
        a = math.radians(-40 + 10 * i)
        top = 0.22 - 0.03 * abs(i - 4)
        parts.append(kit.block(f"Pierce{i}", BLACK + "@Visor", (math.sin(a) * (R + 0.06), -math.cos(a) * (R + 0.06), -0.2 + 0.03 * abs(i - 4)), (math.sin(a) * (R + 0.06), -math.cos(a) * (R + 0.06), top), (0.008, 0.008), side=(math.cos(a), math.sin(a), 0)))
    parts.append(rib("Comb", PTB, [(0, -(R * 0.9), 0.46), (0, -0.15, 0.79), (0, 0.3, 0.74), (0, R * 0.95, 0.38)], out=(0, 0, 1)))
    return parts + socket("Gem", PTB, (0, -(R + 0.04), 0.4), 0.022)


def platinum_torso():
    parts = [shell("Breast", PT, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    for i, x in enumerate((-0.3, -0.15, 0.15, 0.3)):  # flutes
        parts.append(rib(f"Flute{i}", PT, [(x, FRONT - 0.01, 0.4), (x * 1.05, FRONT - 0.025, 0.0), (x * 0.9, FRONT - 0.01, -0.3)]))
    for s in (-1, 1):  # brass filigree scrolls
        parts.append(kit.conduit(f"Filigree{s}", [(s * 0.06, FRONT - 0.03, 0.4), (s * 0.22, FRONT - 0.03, 0.34), (s * 0.18, FRONT - 0.03, 0.2), (s * 0.06, FRONT - 0.03, 0.18)], radius=0.012, family=PTB))
    parts += [dome("Locket", PTB, (0, FRONT - 0.03, 0.02), 0.1, "front", 0.04, 10)]
    parts += kit.buckle_belt("Belt", "Leather#3A3430", PTB) + kit.tassets("Tasset", PT, PTB, rows=2, back=True)
    return parts + socket("Gem", PTB, (0, FRONT - 0.07, 0.02), 0.045)


def platinum_pauldron():
    flutes = [rib(f"Flute{i}", PT, [(H + 0.12, y, 0.4), (H + 0.135, y, 0.06)], out=(1, 0, 0)) for i, y in enumerate((-0.24, -0.08, 0.08, 0.24))]
    return spaulder("Spaulder", PT, PTB, reach=0.11, bottom=0.0, top=0.68) + flutes + [kit.conduit("Filigree", [(H + 0.12, -0.22, 0.5), (H + 0.13, 0.0, 0.56), (H + 0.12, 0.22, 0.5)], radius=0.012, family=PTB)]


def platinum_bracer():
    return vambrace(PT) + [band("Edge", PTB, 0.28, H, 0.03), band("Edge2", PTB, -0.36, H - 0.02, 0.03)]


def platinum_glove():
    return gauntlet(PT, cuff_top=1.05, flare=0.05, knuckles=1) + [band("CuffEdge", PTB, 1.0, H + 0.055, 0.03)]


def platinum_greave():
    return shin(PT) + [dome("Poleyn", PT, (0, -H - 0.01, 0.5), 0.2, "front"), band("Knee", PTB, 0.32, H, 0.03)]


def platinum_boot():
    return boot(PT, DARK, point=0.12)


# The real cloth each set's chest piece wears (ClothData kinds): (kind, colour).
DRAPES = {
    "Copper": [("Tabard", "#6E2626"), ("Cape", "#A8885C")],
    "Iron": [("Tabard", "#5A5248"), ("BackTabard", "#5A5248")],
    "Steel": [("Tabard", "#2A3A5A"), ("Cape", "#2A3A5A")],
    "ColdIron": [("Cape", "#D8DCE0"), ("Tabard", "#4A5A66")],
    "CrimsonSteel": [("Cape", "#3A0E12"), ("Tabard", "#5A1418")],
    "Mithral": [("Cape", "#5A7A6A"), ("Tabard", "#C8D8D0")],
    "Adamantine": [("Tabard", "#2E3A30")],
    "Silver": [("Cape", "#1E2A44"), ("Tabard", "#1E2A44")],
    "Gold": [("Tabard", "#E8E0C8"), ("Cape", "#A07820")],
    "Obsidian": [("Cape", "#1A1A20")],
    "Platinum": [("Tabard", "#D8D0C0"), ("Cape", "#C8C0B0")],
}
SETS = ["Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine", "Silver", "Gold", "Obsidian", "Platinum"]  # = smithing metal names
PART_OF = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "Bracer": "LowerArm", "Glove": "Hand", "Greave": "LowerLeg", "Boot": "Foot"}
ITEMS, UNIT_OF = {}, {}
for _style in SETS:
    for _piece, _part in PART_OF.items():
        _builder = globals().get(f"{_style.lower()}_{_piece.lower()}")
        if _builder and _piece == "Helm" and _style != "Gold":  # the Gold great helm is square already
            _builder = (lambda b=_builder: kit.squared(b)())  # deferred: armour_kit may still be loading
        if _builder:
            ITEMS[_style + _piece], UNIT_OF[_style + _piece] = _builder, _part
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
_VISORS = {"Iron": (-0.1, 24), "Steel": (0.18, -80), "ColdIron": (-0.08, 28), "CrimsonSteel": (0.2, -75), "Adamantine": (0.1, -75),
           "Silver": (0.14, -75), "Gold": (0.44, -82), "Obsidian": (-0.02, 24), "Platinum": (0.3, -80)}
HINGES = {}
for _style, (_pivot, _open) in _VISORS.items():
    for _helm in (_style + "Helm",):
        HINGES[_helm] = {"piece": "Visor", "pivot": (0, 0, _pivot), "axis": "X", "open": _open}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY: list[str] = []
MIRRORED = [name for name in ITEMS if name.endswith(("Pauldron", "Bracer", "Glove", "Greave"))]
