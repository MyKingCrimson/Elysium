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


def helm_skull(name, family, top=0.76, segments=20, low=-0.05):
    """A domed skull that follows the Roblox head (helms must not read as cones, nor as pots: the
    crown is a full dome). armour_kit.squared() then eases it towards the head's rounded square."""
    return forge.lathe(name, family, [(R, low), (R, 0.24), (R * 0.97, 0.38), (R * 0.88, 0.51), (R * 0.72, 0.63 + (top - 0.76)), (R * 0.45, top - 0.035), (R * 0.2, top - 0.006), (0, top)], segments)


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


F = R + 0.03  # how far a face plate stands off the head
# Each metal's shell (design thread, Dec 16): crown = the dome's share of the helm's height, top =
# the helm's top, bulge = the dome's shape, square = footprint exponent, taper = chin width as a
# share of the brow's, width = footprint scale. The brow band sits where the dome starts.
SHELLS = {
    "Copper": dict(crown=0.45, top=0.72, bulge=2.8, taper=0.85),
    "Steel": dict(crown=0.42, top=0.70, bulge=2.8, taper=0.80),
    "ColdIron": dict(crown=0.40, top=0.70, bulge=2.6, taper=0.90),
    "CrimsonSteel": dict(crown=0.38, top=0.68, bulge=3.0, taper=0.90),
    "Mithral": dict(crown=0.50, top=0.80, bulge=2.3, taper=0.85, lean=0.03),
    "Adamantine": dict(crown=0.28, top=0.66, bulge=5.0, taper=1.0, square=4.5, width=1.035),
    "Silver": dict(crown=0.48, top=0.74, bulge=2.8, taper=0.88),
    "Gold": dict(crown=0.42, top=0.70, bulge=2.8, taper=0.92),
    "Obsidian": dict(crown=0.45, top=0.74, bulge=2.5, taper=0.90, segments=8),
    "Platinum": dict(crown=0.50, top=0.80, bulge=2.3, taper=0.85, width=0.985),
}


def brow_of(metal):
    """Where the metal's dome starts (and its brow band sits)."""
    spec = SHELLS[metal]
    return spec["top"] - spec["crown"] * (spec["top"] + 0.5)


def flat(b, reach=F):
    return [(-0.5, reach, reach), (b, reach, reach)]


def great_shell(metal, family, trim, a=62, base=True, band=True):
    """What every forged helm shares: the metal's dome on a straight band, the back and sides down
    to a flush lower edge at z -0.5 (no lip, no collar), a brow band, a base band round the back."""
    spec, b = SHELLS[metal], brow_of(metal)
    segments = spec.get("segments", 32)
    parts = [kit.helm_dome("Skull", family, b, spec["top"], spec["bulge"], segments=segments, lean=spec.get("lean", 0.0)),
             wall("Back", family, a, 360 - a, -0.5, b - 0.04, R, 24 if segments > 8 else 6)]
    if band:
        parts.append(kit.hband("Brow", trim, b, R + 0.036, 0.045))
    if base:
        parts.append(wall("Base", trim, a, 360 - a, -0.5, -0.44, R + 0.014, 24))
    return parts


def comb(family, metal, rise=0.0):
    """A low ridge over the crown, following the metal's dome."""
    spec, b = SHELLS[metal], brow_of(metal)
    pts = []
    for y in (-0.52, -0.44, -0.32, -0.16, 0.0, 0.16, 0.32, 0.44, 0.52):
        t = max(0.0, 1 - (abs(y) / R) ** spec["bulge"]) ** (1 / spec["bulge"])
        pts.append((0, y + spec.get("lean", 0.0) * t * t, b + (spec["top"] - b) * t - 0.012 + rise * 0.3 * t))
    return rib("Comb", family, pts, out=(0, 0, 1))


def breaths(a0, step, count, z0, z1, half=1.6, sides=(-1, 1)):
    """Cuts for upright breath slots either side of the face."""
    return [(z0, z1, s * (a0 + step * i) - half, s * (a0 + step * i) + half) for s in sides for i in range(count)]


# ---------- COPPER: Wayfarer's Bronze. The caravan guards of the Gilded Path.
# Elden Ring kin: the Exile and the Vagabond. An open bronze helm with a horsehair crest and cheek
# guards, a boiled-leather cuirass with a great bronze disc, pteruges of leather straps, shoulder
# discs, a round bronze-rimmed buckler on the back; a short sand cape and wine tabard.
CU = "Copper"


def copper_helm():
    """A Corinthian helm: one bronze shell closed over the face and cut with a deep T: an eye each
    side of the nose guard, a slot from the nose to the chin between cheek pieces that reach the
    jaw; a neck guard flaring at the back, a low ridge over the crown."""
    b = brow_of("Copper")
    face = [(-0.5, F, F), (-0.1, F + 0.03, F), (b, F, F)]
    cuts = [(-0.02, 0.09, 6, 38), (-0.02, 0.09, -38, -6), (-0.5, -0.13, -7.5, 7.5)]
    parts = great_shell("Copper", CU, "Brass", base=False) + kit.face("Face", CU, 62, face, 1.2, cuts, notches=kit.cheek_line(30, rise=0.2))
    parts.append(kit.visor("Nasal", "Brass", 62, face, 1.2, 0.012, zs=[-0.13, b - 0.02], span=(-4.5, 4.5), thick=0.03, n=2))
    for s in (-1, 1):  # a brass edge down each cheek piece
        parts.append(kit.visor(f"CheekEdge{s}", "Brass", 62, face, 1.2, 0.008, zs=[-0.5, -0.3, -0.13], span=(min(s * 7.5, s * 11), max(s * 7.5, s * 11)), thick=0.03, n=2))
    parts += [wall("NeckGuard", CU, 105, 255, -0.5, -0.4, R + 0.07, 12), wall("NeckGuardEdge", "Brass", 105, 255, -0.5, -0.47, R + 0.085, 12),
              wall("NeckGuardStep", CU, 100, 260, -0.42, -0.34, R + 0.035, 12)]
    return parts + [comb("Brass", "Copper", 0.07)] + socket("Gem", "Brass", (0, -(R + 0.045), b), 0.022)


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
    """A kettle hat: a low crown, a broad brim sloping down all round, a mail coif tapering in to the neck."""
    parts = [helm_skull("Skull", FE, top=0.62), forge.lathe("Brim", FE, [(R - 0.02, 0.17), (R + 0.3, 0.08), (R + 0.32, 0.1), (R + 0.28, 0.13), (R - 0.02, 0.23)], 24),
             kit.hband("BrimRoll", FE, 0.09, R + 0.305, 0.03), forge.lathe("Coif", "Mail", [(R + 0.01, 0.17), (R + 0.012, -0.1), (R - 0.01, -0.5), (R - 0.04, -0.5)], 16),
             wall("Face", "Mail@Visor", -40, 40, -0.5, -0.1, R + 0.018, 8)]
    parts += kit.rivets("Rivet", FE, [(math.sin(math.radians(a)) * (R * 0.99), -math.cos(math.radians(a)) * (R * 0.99), 0.31) for a in range(0, 360, 45)], 0.03)
    return parts + socket("Gem", FE, (0, -(R + 0.02), 0.31), 0.022)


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
    """An armet: the visor drawn forward to a true point at mid face with a sharp centre crease,
    the sight cut just above it, breaths on its right, a brass brow, a low comb, a rondel at the nape."""
    b = brow_of("Steel")
    beak = [(-0.5, F + 0.02, F), (-0.12, R + 0.35, F), (0.05, R + 0.14, F), (b, F, F)]
    cuts = [(0.075, 0.12, -44, 44)] + breaths(18, 6, 4, -0.2, -0.09, 1.4, sides=(1,))
    parts = great_shell("Steel", ST, STG) + kit.face("Visor", ST + "@Visor", 62, beak, -1.6, cuts, notches=kit.cheek_line(16, rise=0.22))
    parts += [comb(ST, "Steel", 0.04), dome("Rondel", ST, (0, R + 0.03, -0.24), 0.12, "back", 0.03, 12), dome("RondelBoss", STG, (0, R + 0.06, -0.24), 0.04, "back", 0.02, 8)]
    return parts + socket("Gem", STG, (0, -(R + 0.05), b), 0.022)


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
    """A keeled mask under a gabled crown: two flat planes meet in a pale silver ridge down the face,
    an eye slit cut in each; the ridge runs on over the crown."""
    b = brow_of("ColdIron")
    mask = [(-0.5, R + 0.09, F), (-0.15, R + 0.17, F), (b, R + 0.07, F)]
    cuts = [(0.05, 0.1, 8, 44), (0.05, 0.1, -44, -8)]
    parts = great_shell("ColdIron", CI, "Silver") + kit.face("Mask", CI + "@Visor", 62, mask, -1.0, cuts, notches=kit.cheek_line(44, rise=0.12, steps=4))
    parts.append(kit.visor("Keel", "Silver@Visor", 62, mask, -1.0, 0.012, zs=[-0.5, -0.15, b - 0.02], span=(-3, 3), thick=0.03, n=2))
    return parts + [comb("Silver", "ColdIron", 0.06)] + socket("Gem", "Silver", (0, -(R + 0.09), b), 0.022)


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


CR_TEETH = [0.14, 0.24, 0.12, 0.27, 0.17, 0.27, 0.12, 0.24, 0.14]


def crimsonsteel_helm():
    """A hound's muzzle that stops at the mouth: teeth of uneven length hang from its lower edge
    over a dark sunk plate; a narrow sight cut above, black iron trim."""
    b = brow_of("CrimsonSteel")
    face = [(-0.22, R + 0.25, F), (0.0, R + 0.12, F), (b, F, F)]
    parts = great_shell("CrimsonSteel", CR, CRD) + kit.face("Visor", CR + "@Visor", 62, face, 1.8, [(0.06, 0.105, -42, 42)])
    parts.append(kit.visor("Maw", CRD, 62, [(-0.5, F - 0.012, F - 0.02), (-0.2, F + 0.04, F - 0.02)], 1.8))
    for i, length in enumerate(CR_TEETH):
        ang = -44 + 11 * i
        x, y, z = kit.visor_point(62, face, ang, -0.22, 1.8, -0.012)
        t = math.radians(ang)
        parts.append(kit.block(f"Tooth{i}", CR + "@Visor", (x, y, z + 0.01), (x * 0.9, y * 0.9, z - length), (0.034, 0.02), (0.002, 0.004), side=(math.cos(t), math.sin(t), 0), c=0.3))
    return parts + [comb(CRD, "CrimsonSteel", 0.04)] + socket("Gem", CRD, (0, -(R + 0.045), b), 0.022)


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
    """An open elven helm: a tall almond crown peaking a little to the rear, the face open between
    swept cheek guards and a leaf nasal, a pair of leaf wings swept back past the rear."""
    b = brow_of("Mithral")
    parts = great_shell("Mithral", MI, "Gold") + [
        wall("CheekL", MI, 24, 62, -0.47, 0.02, R + 0.012, 5, flare=[0.3, 0.62, 0.9, 1, 1, 1]),
        wall("CheekR", MI, 298, 336, -0.47, 0.02, R + 0.012, 5, flare=[1, 1, 1, 0.9, 0.62, 0.3]),
        kit.block("Nasal", MI, (0, -(R + 0.04), b), (0, -(R + 0.05), -0.22), (0.05, 0.012), (0.008, 0.008), side=(1, 0, 0), c=0.3), comb("Gold", "Mithral", 0.06)]
    for s in (-1, 1):
        parts.append(kit.block(f"RigidWing{s}", MI, (s * (R + 0.04), -0.08, 0.2), (s * (R + 0.045), R + 0.25, 0.36), (0.012, 0.13), (0.004, 0.012), side=(1, 0, 0), c=0.3))
        parts.append(kit.block(f"RigidWingLow{s}", "Gold", (s * (R + 0.052), -0.02, 0.1), (s * (R + 0.055), R + 0.14, 0.18), (0.01, 0.075), (0.004, 0.01), side=(1, 0, 0), c=0.3))
    return parts + socket("Gem", "Gold", (0, -(R + 0.05), b), 0.022)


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
    """A gate of a helm, the one flat-topped box: a plain riveted face with one sight, and two
    dark horns that leave the temples and curve low and forward."""
    b = brow_of("Adamantine")
    parts = great_shell("Adamantine", AD, ADT) + kit.face("Face", AD + "@Visor", 62, flat(b, F + 0.02), 1.5, [(0.04, 0.09, -38, 38)])
    for s in (-1, 1):
        horn = [(s * (R - 0.02), 0.08, 0.2), (s * (R + 0.24), 0.06, 0.28), (s * (R + 0.37), -0.22, 0.24), (s * (R + 0.3), -0.56, 0.12)]
        parts.append(forge.sweep(f"RigidHorn{s}", "Bone#4A4038", kit.chamf(0.4), horn, [(0.14, 0.14), (0.12, 0.12), (0.08, 0.08), (0.008, 0.008)], side=(0, 1, 0)))
    parts += kit.rivets("Rivet", ADT, [(math.sin(math.radians(a)) * (F + 0.025), -math.cos(math.radians(a)) * (F + 0.025), -0.3) for a in (-40, -20, 0, 20, 40)], 0.034)
    return parts + socket("Gem", ADT, (0, -(R + 0.05), b), 0.022)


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
    """A fluted dome under the moon: flutes up the shell and over the crown, a gold crescent half
    the head wide centred on the brow, horns up."""
    spec, b = SHELLS["Silver"], brow_of("Silver")
    parts = great_shell("Silver", AG, "Gold") + kit.face("Mask", AG + "@Visor", 62, flat(b), 1.5, [(0.04, 0.085, -40, 40)] + breaths(14, 8, 3, -0.32, -0.14))
    for ang in range(72, 289, 18):  # the fluting, up the band and over the dome
        t = math.radians(ang)
        pts = [(math.sin(t) * (R + 0.004), -math.cos(t) * (R + 0.004), -0.43), (math.sin(t) * (R + 0.004), -math.cos(t) * (R + 0.004), b - 0.05)]
        parts.append(kit.block(f"Flute{ang}", AG, pts[0], pts[1], (0.014, 0.012), side=(math.cos(t), math.sin(t), 0), c=0.4))
    for ang in range(0, 360, 30):
        t = math.radians(ang)
        pts = []
        for u in (0.12, 0.4, 0.62, 0.8, 0.92):
            r = (R + 0.004) * (1 - u ** spec["bulge"]) ** (1 / spec["bulge"])
            pts.append((math.sin(t) * r, -math.cos(t) * r, b + (spec["top"] - b) * u + 0.004))
        parts.append(rib(f"DomeFlute{ang}", AG, pts, out=(math.sin(t), -math.cos(t), 0.6)))
    parts.append(kit.crescent("RigidCrescent", "Gold", (0, -(R + 0.075), b + 0.2), radius=0.25, width=0.11, depth=0.04, span=112))
    return parts + socket("Gem", "Gold", (0, -(R + 0.055), b), 0.024)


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
    """A king's helm: the brow band is a circlet, its points flaring a little outward, tallest at the front."""
    b = brow_of("Gold")
    parts = great_shell("Gold", AU, AUD) + kit.face("Face", AU + "@Visor", 62, flat(b), 1.5, [(0.05, 0.095, -40, 40)] + breaths(12, 9, 3, -0.36, -0.14, 1.8))
    for i in range(12):  # the circlet's points
        ang = 30 * i
        t = math.radians(ang)
        x, y = math.sin(t) * (R + 0.04), -math.cos(t) * (R + 0.04)
        tall = 0.11 if ang in (90, 270) else 0.17
        parts.append(kit.block(f"Point{i}", AUD, (x, y, b + 0.015), (x * 1.05, y * 1.05, b + tall), (0.085, 0.018), (0.004, 0.008), side=(math.cos(t), math.sin(t), 0), c=0.2))
    return parts + socket("Gem", AU, (0, -(R + 0.062), b), 0.026)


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
    """The only faceted helm: flat glassy planes and sharp edges, a peaked crown, a prow down the
    face, one slit of light. No trim: the glass is the ornament."""
    b = brow_of("Obsidian")
    mask = [(-0.5, R + 0.1, F - 0.01), (-0.05, R + 0.3, F), (b, R + 0.08, F - 0.01)]
    parts = great_shell("Obsidian", OB, OB, base=False, band=False)
    parts += kit.face("Mask", OB + "@Visor", 62, mask, -1.0, [(0.05, 0.095, -46, 46)], back=GEM, n=2)
    parts.append(forge.sweep("RigidBlade", OB, kit.chamf(0.6), [(0, -0.36, 0.66), (0, 0.06, 0.84), (0, 0.5, 0.62)], [(0.012, 0.03), (0.012, 0.06), (0.004, 0.01)], side=(1, 0, 0)))
    return parts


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
    """A pierced visor under a pointed arch: nine lozenges of openwork cut right through the face,
    a low brass comb."""
    b = brow_of("Platinum")
    cuts = []
    for zc in (0.045, -0.15, -0.345):  # nine lozenges, three by three, each from stacked slots
        for c in (-25, 0, 25):
            cuts += [(zc - dz, zc + dz, c - da, c + da) for dz, da in ((0.085, 1.6), (0.06, 3.6), (0.035, 5.6), (0.012, 7.6))]
    parts = great_shell("Platinum", PT, PTB) + kit.face("Face", PT + "@Visor", 62, flat(b), 1.5, cuts)
    return parts + [comb(PTB, "Platinum", 0.07)] + socket("Gem", PTB, (0, -(R + 0.05), b), 0.022)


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
        if _builder and _piece == "Helm":
            _spec = SHELLS.get(_style, {})  # deferred call: armour_kit may still be loading
            _builder = (lambda b=_builder, sp=_spec: kit.squared(b, sp.get("square", 3.0), sp.get("taper", 1.0), sp.get("width", 1.0))())
        if _builder:
            ITEMS[_style + _piece], UNIT_OF[_style + _piece] = _builder, _part
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
_VISORS = {"Iron": (-0.1, 24)}
_VISORS.update({_metal: (brow_of(_metal), -78) for _metal in ("Steel", "ColdIron", "CrimsonSteel", "Adamantine", "Silver", "Gold", "Obsidian", "Platinum")})
HINGES = {}
for _style, (_pivot, _open) in _VISORS.items():
    for _helm in (_style + "Helm",):
        HINGES[_helm] = {"piece": "Visor", "pivot": (0, 0, _pivot), "axis": "X", "open": _open}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY: list[str] = []
MIRRORED = [name for name in ITEMS if name.endswith(("Pauldron", "Bracer", "Glove", "Greave"))]
