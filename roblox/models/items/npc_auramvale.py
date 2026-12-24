"""The people of Auramvale, dressed like Hearthholm and the Gilded Path: full clothes, a role piece, a story detail.

Purpose: Marisol Vey (Guild Mistress), Nonna Bettine (laundress), Lucan Dray (fence), Sister Ottilie (copyist).
Quest rule: nobody wears what the quest steals, hides or hands over; Bettine, Lucan and Ottilie share no colour or object.
Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_gear.py (body frame, belts, skirt), npc_road.py (head frame, belt, pouch).
Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from npc_brewham import OAK, _box
from npc_gear import _band, _hug, _on, _round, _skirt
from npc_road import _belt, _head

WORKSHOP = S

BRASS = K.BRASS
TEAL, TEAL_DARK, IVORY = "Cloth#2C6E72~s1.2", "Cloth#1D4348~s1.2", "Cloth#E6DCC4~s1.2"


def _ring(z: float, dip: float, wide: float = 0.62, deep: float = 0.58):
    """A line round the neck, lower in front."""
    return lambda u: (wide * np.sin(2 * np.pi * u), 0.05 - deep * np.cos(2 * np.pi * u), z - dip * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)


def _sleeve(low: float, families, region=None, puff: float = 0.0, part: str = "UpperArm", top: float = 0.64) -> list:
    """A sleeve over the whole upper or lower arm. Serves both arms."""
    def surf(u, v):
        out = np.interp(u, (0, 0.1, 0.18, 1), (0.01, 0.52, 0.56, 0.56)) if part == "UpperArm" else 0.545 + 0 * u
        out = out + puff * np.sin(np.pi * np.clip(u, 0, 1)) + 0.012 * np.cos(2 * np.pi * v * 9) * np.clip(u * 3 - 0.6, 0, 1)
        return out * _round(np.sin(2 * np.pi * v), 0.25), out * _round(np.cos(2 * np.pi * v), 0.25), np.interp(u, (0, 0.1, 0.18, 1), (top + 0.02, top, top - 0.1, low)) if part == "UpperArm" else top - (top - low) * u
    return S.skin("Sleeve", "Cloth", surf, (0, 0.1, 0.18, 1) if part == "UpperArm" else (0, 0.5, 1), np.linspace(0, 1, 13), 0.0, None, families, region, fine=(120, 260))


# --------------------------------------------------------------------------
# Marisol Vey: a merchant robed like a bishop, for she takes her office as a calling
# --------------------------------------------------------------------------
def marisol():
    """The Guild's teal cope under a standing collar, and the chain of office with its scales."""
    def surf(u, v):  # u from the neck down, v from her right front edge round the back to the left
        a = 2 * np.pi * (0.11 + 0.78 * v)
        s, c = np.sin(a), -np.cos(a)
        back = np.clip(c, 0, 1)
        out = np.interp(u, (0, 0.12, 0.28, 1), (0.52, 0.95, 1.16, 1.3 + 0.0))
        low = -0.75 - 1.5 * back ** 0.7
        z = np.where(u < 0.28, np.interp(u, (0, 0.12, 0.28), (0.95, 0.9, 0.7)), 0.7 + (low - 0.7) * (u - 0.28) / 0.72)
        deep = np.interp(u, (0, 0.12, 0.28, 1), (0.92, 0.68, 0.58, 0.72))
        fold = 1 + 0.035 * np.clip((u - 0.25) / 0.75, 0, 1) * np.cos(v * 14 * np.pi)
        return -out * fold * _round(s, 0.5), out * deep * fold * _round(c, 0.5), z
    line = lambda u, v: np.minimum((1 - u) * 2.4, np.minimum(v, 1 - v) * 5.2)
    band = lambda u, v: line(u, v) < 0.17
    stitch = lambda u, v: (np.abs(line(u, v) - 0.17) < 0.012) | (line(u, v) < 0.02)
    along = lambda u, v: np.where((1 - u) * 2.4 < np.minimum(v, 1 - v) * 5.2, v * 5.2, u * 2.4)
    coin = lambda u, v: band(u, v) & (np.hypot((along(u, v) / 0.26) % 1 - 0.5, (line(u, v) - 0.09) / 0.26) < 0.26) & ~(np.hypot((along(u, v) / 0.26) % 1 - 0.5, (line(u, v) - 0.09) / 0.26) < 0.1)
    cope = S.skin("Cope", "Cloth", surf, (0, 0.12, 0.28, 0.6, 1), np.linspace(0, 1, 22), 0.045, lambda u, v: 0.01 * band(u, v) + 0.006 * (coin(u, v) | stitch(u, v)), [TEAL, TEAL_DARK, "Cloth#C9A254~s3"],
                    lambda u, v: np.where(coin(u, v) | stitch(u, v), 2, np.where(band(u, v), 1, 0)), fine=(260, 700))

    def stand(u, v):  # the collar: high behind the head, open at the throat
        a = 2 * np.pi * (0.12 + 0.76 * v)
        high = 0.16 + 0.46 * np.clip(-np.cos(a), 0, 1) ** 0.8
        r = 0.6 + 0.24 * np.maximum(u, 0) ** 1.4
        return -r * np.sin(a), 0.05 - r * 0.95 * np.cos(a), 0.76 + (high + 0.1) * u  # its foot sits inside the cope
    collar = S.skin("Collar", "Cloth", stand, (0, 0.5, 1), np.linspace(0, 1, 13), 0.04, lambda u, v: 0.012 * (u > 0.86), [TEAL_DARK, "Cloth#C9A254~s3"], lambda u, v: (u > 0.86).astype(int), fine=(120, 360))
    trim = lambda u, v: (np.abs(np.abs(v - 0.5) - 0.44) < 0.02) | (np.abs(u - 0.93) < 0.012)
    bib = S.skin("Bib", "Cloth", lambda u, v: ((v - 0.5) * 1.08, -0.535 - 0.02 * np.sin(np.pi * np.clip(v, 0, 1)), 0.74 - 1.16 * u), (0, 1), np.linspace(0, 1, 4), 0.02, None, [IVORY, "Cloth#C9A254~s3"], lambda u, v: trim(u, v).astype(int), fine=(130, 120))
    # the chain of office
    drop = lambda t: (0.66 * np.sin(t), -0.62 - 0.05 * np.cos(t), 0.72 - 0.6 * np.cos(t) ** 2)
    chain = S.bar("Chain", "Brass", [(-0.5, 0.1, 0.94), (-0.62, -0.3, 0.92)] + [drop(t) for t in np.linspace(-1.35, 1.35, 9)] + [(0.62, -0.3, 0.92), (0.5, 0.1, 0.94)], [(0.03, 0.022)] * 13, segs=4, square=2, fine_family=BRASS)
    links = [S.detail(forge.place(forge.lathe(f"Link{i}", BRASS, [(0.028, 0.012), (0.05, 0.012), (0.05, -0.012), (0.028, -0.012)], 12), at=(drop(t)[0], drop(t)[1] - 0.022, drop(t)[2]), rot=(90, 0, 0))) for i, t in enumerate(np.linspace(-1.35, 1.35, 15))]
    y = -0.72
    beam = [_box("Beam", "Brass", BRASS, (0, y, 0.0), (0.24, 0.02, 0.022)), _box("Post", "Brass", BRASS, (0, y, -0.06), (0.026, 0.022, 0.14))]
    pans = [S.turned(f"Pan{d}", "Brass", [(0, -0.05), (0.09, -0.02), (0.1, 0.012), (0, 0.004)], 7, at=(d, y, -0.24), fine_family=BRASS) for d in (-0.2, 0.2)]
    cords = [S.bar(f"PanCord{d}{e}", "Brass", [(d, y, 0.0), (d + e, y, -0.22)], [(0.01, 0.01)] * 2, segs=3, square=2, fine_family=BRASS) for d in (-0.2, 0.2) for e in (-0.08, 0.08)]
    return _on("UpperTorso", [cope, collar, bib, chain, links, beam, pans, cords])


def marisol_gown():
    """An ivory gown, the Guild's great seal at her belt."""
    hem = lambda u: u > 0.9
    key = lambda u, v: hem(u) & (np.abs((v * 34 + (u > 0.95) * 0.5) % 1 - 0.5) < 0.2) & (u < 0.985)
    panel = lambda v: np.abs(v - 0.5) < 0.09
    rim = lambda v: np.abs(np.abs(v - 0.5) - 0.09) < 0.007
    gown = _skirt("Gown", (1.05, 0.565), (1.34, 1.18), 2.92, 7, [IVORY, TEAL, "Cloth#C9A254~s3"], lambda u, v: np.where(key(u, v) | rim(v), 2, np.where(hem(u) | panel(v), 1, 0)), lambda u, v: 0.008 * (key(u, v) | rim(v)), train=0.12)
    # wound broad, over the belt line of the drawn livery
    sash = S.loop("Sash", "Cloth", lambda u: (*_hug(u, 1.06, 0.6, 0.6), 0.33 + 0 * u), (0.4, 0.045), 24, 4, side=(0, 0, 1), square=6, families=[TEAL_DARK, "Cloth#C9A254~s3"], relief=lambda u, v: 0.01 * np.sin(2 * np.pi * 5 * v), region=lambda u, v: (np.abs(np.abs(((v * 2 + 0.5) % 1) - 0.5) - 0.43) < 0.025).astype(int))
    x = 0.6
    seal = [S.turned("Seal", "Brass", [(0, 0.03), (0.19, 0.03), (0.21, 0.0), (0.19, -0.06), (0, -0.06)], 12, at=(x, -0.86, -0.42), rot=(90, 0, 0), fine_family=BRASS, fine_profile=[(0, 0.025), (0.145, 0.025), (0.155, 0.045), (0.19, 0.04), (0.21, 0.0), (0.19, -0.06)]),
            S.loop("SealRing", "Brass", lambda u: (x + 0.07 * np.sin(2 * np.pi * u), -0.84, -0.16 + 0.07 * np.cos(2 * np.pi * u)), (0.018, 0.018), 8, 4, families=[BRASS])]
    def scales_(u, v):  # the Guild's scales, brass on teal enamel
        px, pz = u * np.sin(2 * np.pi * v), u * np.cos(2 * np.pi * v)
        post = (np.abs(px) < 0.07) & (np.abs(pz) < 0.62)
        beam = (np.abs(pz - 0.45) < 0.07) & (np.abs(px) < 0.6)
        foot = (np.abs(pz + 0.6) < 0.07) & (np.abs(px) < 0.28)
        wire = (np.abs(np.abs(np.abs(px) - 0.5) - 0.2 * np.clip((0.45 - pz) / 0.45, 0, 1)) < 0.035) & (pz < 0.45) & (pz > 0.0)
        pan = (np.hypot((np.abs(px) - 0.5) / 0.26, pz / 0.2) < 1) & (pz < 0.0)
        return post | beam | foot | wire | pan
    scales = S.skin("Scales", "Brass", lambda u, v: (x - 0.15 * u * np.sin(2 * np.pi * v), -0.9 - 0.012 * (1 - u ** 2), -0.42 + 0.15 * u * np.cos(2 * np.pi * v)), (0, 1), np.linspace(0, 1, 11), 0.02, lambda u, v: 0.01 * scales_(u, v), ["Cloth#1D4348~s0.6", "Brass#E8C878~r0.6~h0.1"], lambda u, v: scales_(u, v).astype(int), fine=(110, 220))
    ribbon = [S.bar(f"Ribbon{d}", "Cloth", [(x + d * 0.4, -0.62, 0.14), (x + d * 0.7, -0.8, 0.0), (x + d, -0.83, -0.16)], [(0.045, 0.014)] * 3, side=(1, 0, 0), fine_family=TEAL) for d in (-0.05, 0.05)]
    return _on("LowerTorso", [gown, sash, seal, scales, ribbon])


# --------------------------------------------------------------------------
# Nonna Bettine: copper and clean linen, a line of washing round her neck and bread in her pocket
# --------------------------------------------------------------------------
COPPER, COPPER_DARK, LINEN = "Cloth#C06A48~s1.3", "Cloth#7E3E2A~s1.3", "Cloth#ECE6D6~s1.2"


def bettine_scarf():
    """A kerchief tied on top, the way one wears it over steam."""
    limit = lambda az: 60 + 66 * np.clip((np.abs(az) - 40) / 70, 0, 1) ** 0.8

    def surf(u, v):
        az = (v - 0.5) * 360
        u = np.maximum(u, 0)
        return _head(az, u * limit(az), 0.16 + 0.03 * np.clip(-np.cos(np.radians(az)), 0, 1) * u ** 2 + 0.01 * np.cos(np.radians(az) * 9) * u)
    spots = lambda u, v: np.hypot((u * 7 + 0.5 * (np.floor(v * 20) % 2)) % 1 - 0.5, (v * 20) % 1 - 0.5) < 0.17
    cloth = S.skin("Scarf", "Cloth", surf, (0, 0.23, 0.42, 0.6, 0.8, 1), np.linspace(0, 1, 19), 0.03, lambda u, v: 0.012 * (u > 0.92), [COPPER, LINEN, COPPER_DARK], lambda u, v: np.where(u > 0.92, 2, np.where(spots(u, v), 1, 0)), fine=(160, 420))
    knot = S.turned("Knot", "Cloth", [(0, 0.09), (0.09, 0.05), (0.1, 0), (0.08, -0.06), (0, -0.08)], 7, at=(0, -0.52, 0.72), rot=(40, 0, 0), fine_family=COPPER)
    ears = [S.bar(f"Bow{x}", "Cloth", [(0, -0.54, 0.74), (x * 0.16, -0.58, 0.88), (x * 0.32, -0.54, 0.94)], [(0.04, 0.02), (0.1, 0.026), (0.02, 0.012)], side=(0, 0.5, 0.85), square=2.5, fine_family=COPPER, smooth=2) for x in (-1, 1)]
    return _on("Head", [cloth, knot, ears])


def bettine():
    """Linen fresh from the river over both shoulders; folded once, still soft."""
    top = lambda v: 0.3 - 0.12 * np.exp(-((v - 0.5) / 0.09) ** 2)

    def body(u, v):
        x, y = _hug(v, 1.0, 0.512, 0.505)
        return x, y, top(v) + (-0.84 - top(v)) * u
    bodice = S.skin("Bodice", "Cloth", body, (0, 0.5, 1), np.linspace(0, 1, 25), 0.03, lambda u, v: 0.006 * (u < 0.08), [COPPER, COPPER_DARK], lambda u, v: ((u < 0.08) | (np.abs(v - 0.5) < 0.006)).astype(int), fine=(120, 700))
    parts = [bodice]
    for k, (x0, wide, front, back) in enumerate(((-0.62, 0.3, -0.52, -0.34), (0.6, 0.32, -0.3, -0.62))):  # two sheets, folded over her shoulders
        def sheet(u, v, x0=x0, wide=wide, front=front, back=back, k=k):
            w, fall = (v - 0.5) * 2, np.clip(np.abs(u - 0.5) * 3 - 0.4, 0, 1)
            path_y = np.interp(u, (0, 0.3, 0.42, 0.5, 0.58, 0.7, 1), (-0.66, -0.62, -0.5, 0, 0.5, 0.62, 0.67))
            path_z = np.interp(u, (0, 0.3, 0.42, 0.5, 0.58, 0.7, 1), (front, 0.45, 0.86, 0.91, 0.86, 0.45, back))
            soft = 0.055 * np.cos(w * 1.5 * np.pi + k) * fall + 0.03 * w ** 2 * (1 - fall)  # deep folds where it hangs, a sag over the shoulder
            hang = 0.1 * (w * (1 if k else -1) * 0.5 + 0.5) * fall + 0.05 * np.abs(w) ** 6 * -fall
            return x0 + w * wide * (1 - 0.1 * np.abs(u - 0.5) * 2) + 0.02 * np.sin(u * 9 + k), path_y + np.sign(u - 0.5) * soft, path_z - 0.05 * w ** 2 * (1 - fall) + hang
        stripe = lambda u, v, k=k: (np.abs(np.abs(u - 0.5) - 0.44) < 0.008) | (np.abs(np.abs(u - 0.5) - 0.465) < 0.004)
        half = lambda u, v, k=k: np.abs(v - (0.34 if k else 0.66)) < 0.012  # where the folded half ends
        parts.append(S.skin(f"Sheet{k}", "Cloth", sheet, (0, 0.17, 0.3, 0.42, 0.58, 0.7, 0.83, 1), np.linspace(0, 1, 6), 0.05, lambda u, v, h=half: 0.012 * np.sin(v * 9 + 4 * u) - 0.022 * h(u, v) - 0.03 * np.clip(np.abs(v - 0.5) * 2 - 0.86, 0, 1) / 0.14,
                            [LINEN, "Cloth#5C84A0~s2" if k else "Cloth#C06A48~s2", "Cloth#C9C2B0~s1.2"], lambda u, v, st=stripe, h=half: np.where(st(u, v), 1, np.where(h(u, v), 2, 0)), fine=(260, 130)))
    parts.append([S.stud((0, -0.545, 0.04 - 0.2 * i), 0.045, COPPER_DARK, 0) for i in range(4)])
    return _on("UpperTorso", parts)


def bettine_sleeve():
    """Linen, rolled above the elbow for the washtub."""
    roll = lambda u, v: u > 0.76
    turn = lambda u, v: roll(u, v) & (np.abs((u - 0.76) * 12.5 % 1 - 0.5) > 0.42)
    return _on("UpperArm", [_sleeve(-0.3, [LINEN, "Cloth#BDB49E~s1.2"], lambda u, v: turn(u, v).astype(int)),
                            S.loop("Roll", "Cloth", lambda u: (0.575 * _round(np.sin(2 * np.pi * u), 0.3), 0.575 * _round(np.cos(2 * np.pi * u), 0.3), -0.27 + 0.02 * np.sin(4 * np.pi * u)), (0.17, 0.055), 12, 5, side=(0, 0, 1), square=2.6,
                                   relief=lambda u, v: -0.012 * (np.abs((3 * v + 0.05 * np.sin(6 * np.pi * u)) % 1 - 0.5) > 0.44), families=[LINEN])])


def bettine_skirt():
    """A skirt pinned up out of the wet, the petticoat under it, and a loaf in the apron for whoever looks thin."""
    lift = lambda v: 0.7 - 0.14 * np.exp(-((v - 0.68) / 0.08) ** 2) + 0.03 * np.cos(2 * np.pi * v * 3)
    under = lambda u, v: u > lift(v)
    edge = lambda u, v: np.abs(u - lift(v)) < 0.016
    wet = lambda u, v: u > 0.94 + 0.02 * np.sin(v * 40)
    apron = lambda u, v: (np.abs(v - 0.5) < 0.135 + 0.02 * u) & (u < 0.52)
    arim = lambda u, v: apron(u, v) & ((np.abs(np.abs(v - 0.5) - 0.135 - 0.02 * u) < 0.007) | (u > 0.5))
    skirt = _skirt("Skirt", (1.05, 0.565), (1.32, 1.17), 2.8, 7, [COPPER, LINEN, COPPER_DARK, "Cloth#B8B4A4~s1.3", "Cloth#D8CDB2~s1.4"],
                   lambda u, v: np.where(arim(u, v) | edge(u, v), 2, np.where(apron(u, v), 4, np.where(wet(u, v), 3, np.where(under(u, v), 1, 0)))),
                   lambda u, v: 0.02 * ~under(u, v) + 0.012 * apron(u, v) - 0.01 * edge(u, v), train=0.12)
    sash = _band("Sash", 0.13, 0.08, COPPER_DARK, side=1.075, front=0.62, back=0.61)
    cloth = "Cloth#5C84A0~s1.4"
    pocket = S.tube("Bundle", "Cloth", lambda a, z: np.interp(z, (-0.3, -0.2, 0.05, 0.2), (0.12, 0.26, 0.29, 0.25)), (-0.3, -0.2, 0.05, 0.2), 9, squash=0.62, fine_radius=lambda a, z: np.interp(z, (-0.3, -0.2, 0.05, 0.2), (0.12, 0.26, 0.29, 0.25)) * (1 + 0.05 * np.cos(7 * a + 4 * z)), families=[cloth, LINEN],
                    region=lambda a, z: ((np.abs((a * 9 / np.pi) % 1 - 0.5) < 0.1) | (np.abs((z * 10) % 1 - 0.5) < 0.1)).astype(int), fine=(60, 90))
    crust = "Bone#C08A4E~r1.5~h0.4"
    loaf = S.turned("Loaf", "Bone", [(0, 0.2), (0.12, 0.17), (0.19, 0.05), (0.19, -0.12), (0, -0.14)], 8, squash=0.7, fine_family=crust, fine_profile=[(0, 0.2), (0.05, 0.195), (0.06, 0.175), (0.12, 0.165), (0.13, 0.15), (0.19, 0.05), (0.19, -0.12), (0, -0.14)])
    at = (0.58, -0.9, -0.42)
    for o in S._flat(pocket):
        forge.place(o, at=at)
    for o in S._flat(loaf):
        forge.place(o, at=(at[0], at[1], at[2] + 0.2), rot=(0, 14, 0))
    sling = [S.bar(f"Sling{d}", "Cloth", [(0.58 + d, -0.6, 0.12), (0.58 + d, -0.78, 0.05), (0.58 + d * 1.2, -0.92, -0.22)], [(0.03, 0.02)] * 3, side=(1, 0, 0), fine_family=cloth) for d in (-0.18, 0.18)]
    return _on("LowerTorso", [skirt, sash, pocket, loaf, sling])


# --------------------------------------------------------------------------
# Lucan Dray: a long slate coat, a coil of rope, a cargo hook: to look at, one more hand on the wharves
# --------------------------------------------------------------------------
SLATE, SLATE_DARK, MUSTARD = "Cloth#5A6B7A~s1.4", "Cloth#38434E~s1.4", "Cloth#C49A3A~s1.3"


def lucan_cap():
    at = (0, 0.35, 0.7, 0.85, 1)

    def surf(u, v):  # a flat cap: v round from the back, the peak in front
        a = 2 * np.pi * v
        front = np.clip(-np.cos(a), 0, 1)
        r = np.interp(u, at, (0.01, 0.55, 0.86, 0.82, 0.7)) + 0.3 * front ** 6 * np.clip((u - 0.7) / 0.3, 0, 1)
        z = np.interp(u, at, (0.86, 0.85, 0.68, 0.56, 0.44)) - 0.14 * front * np.clip(u / 0.7, 0, 1) - 0.02 * front ** 6 * u
        return r * np.sin(a), r * np.cos(a) - 0.06 * front, z
    band = lambda u: u > 0.88
    cap = S.skin("Cap", "Cloth", surf, at, np.linspace(0, 1, 19), 0.04, lambda u, v: 0.01 * band(u), [SLATE_DARK, "Cloth#28303A~s1.4"], lambda u, v: band(u).astype(int), fine=(160, 420))
    button = S.stud((0, 0, 0.88), 0.05, SLATE_DARK, 0)
    return _on("Head", [cap, button])


def lucan():
    """The coat's upper half: collar up, mustard where it falls open, a mooring rope over the shoulder."""
    def surf(u, v):  # u down, v from his right front edge round the back to the left
        a = 2 * np.pi * (0.055 + 0.86 * v)
        s, c = np.sin(a), -np.cos(a)
        out = np.interp(u, (0, 0.14, 0.32, 1), (0.54, 0.94, 1.07, 1.09))
        z = np.interp(u, (0, 0.14, 0.32, 1), (0.93, 0.88, 0.7, -0.88))
        deep = np.interp(u, (0, 0.14, 0.32, 1), (0.92, 0.64, 0.54, 0.55))
        return -out * _round(s, 0.42), out * deep * _round(c, 0.42), z
    edge = lambda u, v: np.minimum(v, 1 - v) < 0.012
    seam = lambda u, v: np.abs(np.abs(v - 0.52) - 0.15) < 0.003
    patch = lambda u, v: (np.abs(v - 0.62) < 0.045) & (np.abs(u - 0.6) < 0.1)
    coat = S.skin("Coat", "Cloth", surf, (0, 0.14, 0.32, 0.65, 1), np.linspace(0, 1, 23), 0.04, lambda u, v: 0.008 * edge(u, v) + 0.01 * patch(u, v) - 0.006 * seam(u, v), [SLATE, SLATE_DARK, "Cloth#7A6A52~s1.6"],
                  lambda u, v: np.where(edge(u, v) | seam(u, v), 1, np.where(patch(u, v), 2, 0)), fine=(220, 640))

    def turn_up(u, v):
        a = 2 * np.pi * (0.09 + 0.82 * v)
        r = 0.6 + 0.17 * np.maximum(u, 0)
        return -r * np.sin(a), 0.05 - r * 0.95 * np.cos(a), 0.84 + (0.24 + 0.1 * np.clip(-np.cos(a), 0, 1)) * u
    collar = S.skin("Collar", "Cloth", turn_up, (0, 1), np.linspace(0, 1, 13), 0.045, lambda u, v: 0.01 * (u > 0.88), [SLATE, SLATE_DARK], lambda u, v: (u > 0.88).astype(int), fine=(70, 320))

    def lapel(u, v):  # both fronts turned back at the breast, rolling out of the coat's edge
        u, v = np.maximum(u, 0), np.clip(v, 0, 1)
        wide = 0.34 * np.clip(1 - u, 0, 1) ** 0.7 * np.interp(u, (0, 0.12, 1), (0.75, 1, 1))
        return 0.74 + (v - 0.35) * wide, -0.6 - 0.06 * np.sin(np.pi * v), 0.7 - 0.9 * u + 0.06 * v
    rim = lambda u, v: (v < 0.13) | (v > 0.87) | (u < 0.06)
    lapels = [S.skin(f"Lapel{x}", "Cloth", lambda u, v, x=x: (x * lapel(u, v)[0], *lapel(u, v)[1:]), (0, 0.12, 0.5, 1), np.linspace(0, 1, 4), 0.03, lambda u, v: 0.008 * rim(u, v), [SLATE_DARK, MUSTARD], lambda u, v: rim(u, v).astype(int), fine=(120, 90)) for x in (-1, 1)]
    scarf = [S.loop("Neckerchief", "Cloth", _ring(0.88, 0.2, 0.6, 0.57), (0.14, 0.1), 14, 5, side=(0, 0.3, 1), square=2.4, relief=lambda u, v: 0.012 * np.sin(2 * np.pi * (2 * v + 3 * u)), families=[MUSTARD]),
             S.bar("NeckTie", "Cloth", [(0.02, -0.6, 0.7), (0.05, -0.64, 0.56), (0.0, -0.6, 0.38)], [(0.07, 0.05), (0.09, 0.03), (0.03, 0.014)], side=(1, 0, 0), square=2.5, fine_family=MUSTARD, smooth=1)]
    hemp = "Cloth#B99C68~s3"
    # one flat coil over his right shoulder and across to the left hip; the three turns and their twist are in the pictures
    lay = lambda u, v: np.abs((v * 2 * 3 + 0.5) % 1 - 0.5)  # 0 between two turns
    twist = lambda u, v: np.abs((36 * u + 1.5 * ((v * 6) % 1)) % 1 - 0.5)
    coil = S.loop("Coil", "Cloth", lambda u: (0.06 + 0.9 * np.sin(2 * np.pi * u), 0.7 * -_round(np.cos(2 * np.pi * u), 0.6), 0.13 - 0.95 * np.sin(2 * np.pi * u)), (0.24, 0.06), 20, 4, side=(0.7, 0, 0.7), square=5,
                  relief=lambda u, v: -0.05 * np.clip(0.16 - lay(u, v), 0, 1) / 0.16 + 0.012 * np.clip(1 - 2.4 * twist(u, v), 0, 1), families=[hemp, "Cloth#7E6840~s3", "Cloth#9E8354~s3"],
                  region=lambda u, v: np.where(lay(u, v) < 0.06, 1, np.where(twist(u, v) > 0.4, 2, 0)))
    spoon = S.bar("Spoon", "Iron", [(0.72, -0.67, 0.36), (0.72, -0.68, 0.5), (0.72, -0.68, 0.62)], [(0.013, 0.01), (0.012, 0.01), (0.045, 0.016)], side=(1, 0, 0), square=2, fine_family="Iron#C8C4BC~r0.8~w0.3~h0.1", smooth=2)
    return _on("UpperTorso", [coat, collar, scarf, lapels, coil, spoon])


def lucan_tails():
    """The coat's long tails, open in front."""
    from npc_gear import EVEN_HEM

    def surf(u, v):
        w = 0.1 + 0.8 * v  # leaves the front open; v = 0 at his right front edge
        a, u = np.interp((w + 0.5) % 1.0, *EVEN_HEM), np.maximum(u, 0)
        grow = u ** 0.75
        x = (1.08 + 0.2 * grow) * _round(np.sin(a), 0.24 + 0.16 * u)
        y = (0.59 + 0.5 * grow) * _round(np.cos(a), 0.24 + 0.16 * u)
        return x, y * (1 + 0.03 * u * np.cos(v * 10 * np.pi)), 0.18 - 2.1 * u
    edge = lambda u, v: (np.minimum(v, 1 - v) < 0.014) | (u > 0.965)
    pocket = lambda u, v: (np.abs(np.abs(v - 0.5) - 0.3) < 0.075) & (np.abs(u - 0.3) < 0.035)
    vent = lambda u, v: (np.abs(v - 0.5) < 0.0015) & (u > 0.3)
    tails = S.skin("Tails", "Cloth", surf, (0, 0.15, 0.5, 1), np.linspace(0, 1, 23), 0.04, lambda u, v: 0.014 * pocket(u, v) + 0.006 * edge(u, v) - 0.012 * vent(u, v), [SLATE, SLATE_DARK], lambda u, v: (edge(u, v) | vent(u, v) | pocket(u, v)).astype(int), fine=(220, 620))
    hide, rim = "Leather#6A4A30~s3~h0.6", "Leather#40302A~s4~h0.5"
    steel = "Iron#A8A49C~r1~w0.6~h0.2"
    hook = [S.bar("Hook", "Iron", [(-0.5, -0.74, 0.02), (-0.52, -0.76, -0.38), (-0.44, -0.78, -0.56), (-0.28, -0.79, -0.54), (-0.25, -0.79, -0.38)], [(0.036, 0.036), (0.036, 0.036), (0.034, 0.034), (0.03, 0.03), (0.006, 0.006)], side=(0, 1, 0), segs=6, square=2, fine_family=steel, smooth=2),
            S.turned("Handle", "Timber", [(0, 0.24), (0.055, 0.23), (0.065, 0), (0.055, -0.23), (0, -0.24)], 7, at=(-0.5, -0.76, 0.06), rot=(0, 90, 0), fine_family=OAK)]
    tags, cord = [], []
    for i in range(3):  # cargo tags, each on its own string from the belt
        x, z = 0.5 + 0.13 * i, -0.24 - 0.09 * ((i * 2) % 3)
        cord.append(S.bar(f"TagCord{i}", "Cloth", [(0.55 + 0.05 * i, -0.6, 0.1), (x, -0.68, 0.02), (x, -0.72, z + 0.06)], [(0.014, 0.014)] * 3, segs=3, square=2, fine_family="Cloth#DDD3BC~s2"))
        tags.append(_box(f"Tag{i}", "Bone", "Bone#CFA874~s2~r1.4", (x, -0.725, z - 0.04), (0.055, 0.014, 0.1)))
    return _on("LowerTorso", [_belt("Belt", 0.06, hide, rim, 0.09), tails, hook, tags, cord])


# --------------------------------------------------------------------------
# Sister Ottilie: a winged linen coif, a writing board, ink to the elbows
# --------------------------------------------------------------------------
CHALK, CHALK_DARK, INK, CORD_ = "Cloth#E4DFD2~s1.2", "Cloth#A8A294~s1.3", "Cloth#2E4470~s1.3", "Cloth#F2EEE4~s2"


def ottilie_coif():
    limit = lambda az: 50 + 86 * np.clip((np.abs(az) - 32) / 60, 0, 1) ** 0.7

    def surf(u, v):
        az = (v - 0.5) * 360
        u = np.maximum(u, 0)
        return _head(az, u * limit(az), 0.17 + 0.03 * np.clip(-np.cos(np.radians(az)), 0, 1))
    cap = S.skin("Coif", "Cloth", surf, (0, 0.23, 0.42, 0.6, 0.8, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: 0.012 * (u > 0.93), [CHALK, INK], lambda u, v: (u > 0.93).astype(int), fine=(150, 380))

    def sheet(u, v):  # u from her right to her left over the ridge, v from front to back: one sheet of linen, folded like an open book
        w = np.clip(np.abs(2 * u - 1), 0, 1)
        return 1.12 * (2 * u - 1), -0.86 + 1.5 * v + 0.1 * w, 0.9 + 0.09 * np.sin(np.pi * np.clip(w * 1.1, 0, 1)) - 0.36 * w ** 2 - 0.1 * v
    fold = lambda u, v: (np.abs(v - 0.5) < 0.01) | (np.abs(u - 0.5) < 0.004) | (np.minimum(np.minimum(v, 1 - v), np.minimum(u, 1 - u) * 1.6) < 0.035)
    wings = S.skin("Wings", "Cloth", sheet, (0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1), np.linspace(0, 1, 4), 0.035, lambda u, v: 0.008 * fold(u, v), [CHALK, CHALK_DARK], lambda u, v: fold(u, v).astype(int), fine=(320, 120))
    return _on("Head", [cap, wings])


def ottilie():
    """An ink-blue scapular and the board she writes on, standing or walking."""
    def habit_(u, v):  # the habit under it all, up to the neck
        a = 2 * np.pi * v
        out = np.interp(u, (0, 0.14, 0.24, 1), (0.6, 0.95, 1.02, 1.02))
        deep = np.interp(u, (0, 0.14, 0.24, 1), (0.85, 0.6, 0.522, 0.522))
        return -out * _round(np.sin(a), 0.35), out * deep * _round(np.cos(a), 0.35), np.interp(u, (0, 0.14, 0.24, 1), (0.86, 0.84, 0.72, -0.84))
    habit = S.skin("Habit", "Cloth", habit_, (0, 0.14, 0.24, 1), np.linspace(0, 1, 17), 0.02, None, [CHALK], fine=(160, 420))

    def wimple(u, v):  # a plain closed collar
        a = 2 * np.pi * v
        front = np.clip(-np.cos(a), 0, 1)
        return -np.interp(u, (0, 0.45, 1), (0.56, 0.72, 0.86)) * np.sin(a), 0.03 + np.interp(u, (0, 0.45, 1), (0.54, 0.66, 0.72)) * _round(np.cos(a), 0.8), np.interp(u, (0, 0.45, 1), (0.99, 0.92, 0.84)) - 0.34 * front ** 2 * np.clip(u, 0, 1) ** 1.5
    mantle = S.skin("Wimple", "Cloth", wimple, (0, 0.45, 1), np.linspace(0, 1, 15), 0.04, lambda u, v: 0.008 * (u > 0.93), [CHALK, CHALK_DARK], lambda u, v: (u > 0.93).astype(int), fine=(90, 320))

    def drop(side):
        def surf_(u, v):
            x = (v - 0.5) * 2
            return x * (0.52 + 0.06 * u), side * (0.565 + 0.02 * (1 - x ** 2)), 0.66 - 1.54 * u
        edge = lambda u, v: np.abs(v - 0.5) > 0.45
        return S.skin(f"Scapular{side}", "Cloth", surf_, (0, 1), np.linspace(0, 1, 4), 0.03, lambda u, v: 0.008 * edge(u, v), [INK, CHALK], lambda u, v: edge(u, v).astype(int), fine=(160, 120))
    # the board hangs from her neck with the page outward, its foot leaning away from her
    slope = 74
    c, s_ = np.cos(np.radians(slope)), np.sin(np.radians(slope))
    on = lambda x, y, lift=0.0: (x, -0.72 + y * c - lift * s_, -0.34 + y * s_ + lift * c)
    board = [forge.place(o, at=on(0, 0), rot=(slope, 0, 0)) for o in S._flat(_box("Board", "Timber", OAK, (0, 0, 0), (0.62, 0.42, 0.03)))]
    page = [forge.place(o, at=on(-0.08, 0, 0.038), rot=(slope, 0, 0)) for o in S.skin("Page", "Bone", lambda u, v: ((v - 0.5) * 0.84, 0.36 - 0.72 * u, 0 * u), (0, 1), (0, 1), 0.0, None, ["Bone#F0E6CC~r1.3~h0.1", "Bone#3A3A44~r1~h0"],
                                                                                                  lambda u, v: np.where((np.abs((u * 9) % 1 - 0.5) < 0.13) & (v > 0.12) & (v < 0.42 + 0.4 * np.abs(np.sin(np.floor(u * 9) * 2.3))) & (S.noise(v * 40, np.floor(u * 9) * 3.0, 1.0, 3) > -0.35) & (u < 0.89) & (u > 0.02), 1, 0), fine=(150, 150))]
    well = S.turned("Well", "Iron", [(0, 0.09), (0.05, 0.09), (0.085, 0.04), (0.085, -0.05), (0, -0.05)], 7, at=on(0.5, 0.3, 0.12), fine_family="Iron#3C4658~r0.5~w0.2~h0.1")
    x0, y0, z0 = on(0.5, 0.3, 0.12)
    quill = S.bar("Quill", "Bone", [(x0, y0, z0 + 0.02), (x0 + 0.05, y0 - 0.02, z0 + 0.2), (x0 + 0.16, y0 - 0.02, z0 + 0.52)], [(0.012, 0.012), (0.06, 0.012), (0.01, 0.008)], side=(1, 0, -0.3), square=2.5, fine_family="Cloth#A9C2D8~s1.6", smooth=2)
    cords = [S.bar(f"Cord{x}", "Cloth", [(x * 0.56, *on(0, 0.4)[1:]), (x * 0.68, -0.68, 0.5), (x * 0.78, -0.6, 0.84), (x * 0.8, 0, 0.95), (x * 0.74, 0.6, 0.84), (x * 0.5, 0.64, 0.4)], [(0.045, 0.018)] * 6, side=(1, 0, 0), fine_family="Cloth#86A2BE~s1.6", follow=True) for x in (-1, 1)]
    return _on("UpperTorso", [habit, mantle, drop(-1), drop(1), board, page, well, quill, cords])


def ottilie_skirt():
    """A chalk-white habit with an ink-blue panel, spattered where she shakes the pen."""
    panel = lambda u, v: np.minimum(np.abs(v - 0.5), 1 - np.maximum(v, 1 - v)) < 0.085
    rim = lambda u, v: np.abs(np.minimum(np.abs(v - 0.5), 1 - np.maximum(v, 1 - v)) - 0.085) < 0.008
    rng = np.random.default_rng(4)
    drops = [(rng.uniform(0.2, 0.75), rng.uniform(0.56, 0.76), rng.uniform(0.008, 0.022)) for _ in range(16)]
    ink = lambda u, v: np.any([np.hypot((u - a) * 1.1, (v - b) * 2.2) < r for a, b, r in drops], axis=0)
    hem = lambda u: u > 0.95
    habit = _skirt("Skirt", (1.05, 0.565), (1.3, 1.16), 2.9, 7, [CHALK, INK, CHALK_DARK], lambda u, v: np.where(rim(u, v), 0, np.where(panel(u, v) | ink(u, v), 1, np.where(hem(u), 2, 0))), lambda u, v: 0.012 * panel(u, v), train=0.12)
    cord = _band("Girdle", 0.12, 0.03, CORD_, side=1.075, front=0.62, back=0.61, thick=0.03)
    ends = [S.bar(f"End{i}", "Cloth", [(-0.6 + 0.05 * i, -0.66, 0.1), (-0.62 + 0.1 * i, -0.78, -0.3), (-0.62 + 0.12 * i, -0.88, -0.72 - 0.16 * i)], [(0.028, 0.026)] * 3, segs=5, square=2, twist=16, fine_family=CORD_) for i in (0, 1)]
    knots = [S.turned(f"Knot{i}{k}", "Cloth", [(0, 0.05), (0.05, 0), (0, -0.05)], 6, at=(-0.62 + 0.11 * i, -0.83 - 0.03 * k, -0.5 - 0.16 * i - 0.15 * k), fine_family=CORD_) for i in (0, 1) for k in (0, 1)]
    return _on("LowerTorso", [habit, cord, ends, knots])


def ottilie_arm():
    return _on("UpperArm", [_sleeve(-0.64, [CHALK])])


def ottilie_sleeve():
    """Ink to the wrist."""
    rng = np.random.default_rng(9)
    drops = [(rng.uniform(0.45, 0.86), rng.uniform(0, 1), rng.uniform(0.012, 0.03)) for _ in range(14)]
    ink = lambda u, v: np.any([np.hypot(u - a, (v - b) * 3) < r for a, b, r in drops], axis=0) | (u > 0.955 + 0.02 * np.sin(v * 19))
    return _on("LowerArm", [_sleeve(-0.5, [CHALK, INK], lambda u, v: ink(u, v).astype(int), part="LowerArm", top=0.58)])


ITEMS = {"NpcMarisol": marisol, "NpcMarisolGown": marisol_gown,
         "NpcBettineScarf": bettine_scarf, "NpcBettine": bettine, "NpcBettineSkirt": bettine_skirt,
         "NpcLucanCap": lucan_cap, "NpcLucan": lucan, "NpcLucanTails": lucan_tails,
         "NpcOttilieCoif": ottilie_coif, "NpcOttilie": ottilie, "NpcOttilieSkirt": ottilie_skirt,
         "NpcBettineSleeve": bettine_sleeve, "NpcOttilieArm": ottilie_arm, "NpcOttilieSleeve": ottilie_sleeve}
UNIT_OF = {"NpcMarisol": "UpperTorso", "NpcMarisolGown": "LowerTorso",
           "NpcBettineScarf": "Head", "NpcBettine": "UpperTorso", "NpcBettineSkirt": "LowerTorso",
           "NpcLucanCap": "Head", "NpcLucan": "UpperTorso", "NpcLucanTails": "LowerTorso",
           "NpcOttilieCoif": "Head", "NpcOttilie": "UpperTorso", "NpcOttilieSkirt": "LowerTorso",
           "NpcBettineSleeve": "UpperArm", "NpcOttilieArm": "UpperArm", "NpcOttilieSleeve": "LowerArm"}
MAP_SIZE = {name: 256 if name in ("NpcBettineScarf", "NpcLucanCap", "NpcBettineSleeve", "NpcOttilieArm", "NpcOttilieSleeve") else 512 for name in ITEMS}
S.CAGE_OF.update({name: {"Head": 0.05, "UpperTorso": 0.05, "LowerTorso": 0.09, "UpperArm": 0.05, "LowerArm": 0.05}[part] for name, part in UNIT_OF.items()})  # in shares of the body part
S.CAGE_OF["NpcMarisolGown"] = 0.14  # the sash is wound high above the hips
S.CAGE_OF["NpcOttilieCoif"] = 0.08  # the hem curls in under the jaw
