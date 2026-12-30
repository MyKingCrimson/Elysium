"""The believers of Lumengard's six camps, who supply the Wall together because the council makes them.

Purpose: every camp has a trade of its own and clothes cut for that trade, never one coat in six colours: bells and beds (Asthopholes, white),
fire (Agni, brick red), wagons and kitchens (the Warden of the Way, blue), herbs, horses and roots (Aranyi, green), names (Thanatos, violet-black),
nets and salt fish (Thalasys, teal). One thing all of them share: the council's undyed ration band with seven strokes, one for each seat.
Rules: nothing here is gold, a weapon or a lamp; nobody names what the Inquisition fears, nobody says a paladin feels watched.
Dependencies: sculpt.py, npc_gear.py, npc_road.py, npc_villagers.py, npc_waystations.py, npc_vessina.py, npc_lumengard.py. Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP, PROPS, MARKS.
"""
from __future__ import annotations

import numpy as np

import sculpt as S
from npc_gear import _drop, _hug, _on, _round, _skirt, shoe
from npc_lumengard import _flame
from npc_road import _belt, _head, _pouch
from npc_villagers import WAIST, WAISTBAND, _arm_ring, _fish, _float, _sash, _waist
from npc_waystations import _box, _buckle, _cape, _edge, _kerchief, _moved, _prop, _rod, _strap, _vest

WORKSHOP = S
LINEN, LINEN_DARK, INK = "Cloth#D9CDB0~s1.5", "Cloth#A5977A~s1.5", "Cloth#3A3430~s1.5"
WHITE, WHITE_DARK, BONE = "Cloth#FBF9F3~s1.3", "Cloth#D3CEC4~s1.3", "Bone#E4DCC8~r0.9~h0.2"
RED, RED_DARK, CHAR = "Cloth#9C3E2C~s1.6", "Cloth#612419~s1.6", "Cloth#38302D~s1.7"
BLUE, BLUE_DARK, BLUE_PALE = "Cloth#44648A~s1.6", "Cloth#2C425F~s1.6", "Cloth#9DB1C4~s1.6"
GREEN, GREEN_DARK, GREEN_PALE = "Cloth#5F7F45~s1.6", "Cloth#3C552D~s1.6", "Cloth#9DAE6E~s1.6"
DUSK, DUSK_DARK, DUSK_PALE = "Cloth#443A50~s1.6", "Cloth#2A2433~s1.6", "Cloth#A79DB4~s1.6"
TEAL, TEAL_DARK, FOAM = "Cloth#2F7C7E~s1.6", "Cloth#1D5257~s1.6", "Cloth#C6DAD2~s1.5"
HIDE, HIDE_DARK, HIDE_PALE = "Leather#7E5638~s3~h0.6", "Leather#4A3222~s4~h0.5", "Leather#A98258~s3~h0.6"
IRON, IRON_DARK, SILVER = "Bone#76757A~r0.7~h0.3", "Bone#46464B~r0.9~h0.4", "Bone#B4B8BB~r0.5~h0.2"
WOOD, WOOD_DARK, ROPE = "Cloth#A67C4E~s0.9", "Cloth#74512F~s0.9", "Cloth#B9A078~s1.4"
SLATE, SLATE_DARK, SLATE_CUT = "Bone#565A66~r1.4~h0.5", "Bone#3E414C~r1.4~h0.5", "Bone#C9C8C4~r1.4~h0.2"
STRAW, SALT, COAL = "Cloth#CDB06A~s1.2", "Bone#EDEBE4~r1.4~h0.5", "Bone#23201F~r1.5~h1"


# --------------------------------------------------------------------------
# Each faith's mark, drawn in a square from -1 to 1
# --------------------------------------------------------------------------
def _m_noon(x, z):
    """A bell under a full sun's arc."""
    body = (z < 0.42) & (z > -0.5) & (np.abs(x) < 0.26 + 0.3 * np.clip((0.1 - z) / 0.6, 0, 1) ** 1.6)
    return body | ((np.abs(z + 0.6) < 0.09) & (np.abs(x) < 0.72)) | (np.hypot(x, z + 0.78) < 0.13) | ((np.abs(np.hypot(x, z - 0.12) - 0.74) < 0.07) & (z > 0.32))


def _m_wheel(x, z):
    far, turn = np.hypot(x, z), np.arctan2(z, x) / (np.pi / 3)
    return (np.abs(far - 0.76) < 0.12) | (far < 0.2) | ((far < 0.76) & (np.abs(turn - np.round(turn)) * (np.pi / 3) * far < 0.06))


def _m_leaf(x, z):
    half = 0.56 * np.clip(1 - z, 0, 1) ** 0.75 * np.clip(z + 0.72, 0, 1) ** 0.6
    vein = (np.abs(x) < 0.045) | (np.abs((z - 0.75 * np.abs(x)) * 3.2 % 1 - 0.5) < 0.08)
    return ((np.abs(x) < half) & ~(vein & (z > -0.6))) | ((np.abs(x) < 0.05) & (z < -0.5) & (z > -1))


def _m_door(x, z):
    """An open door: he is not the dark, he is the door in it."""
    frame = lambda k: (np.abs(x) < k) & (z > -0.9) & ((z < 0.25) | (np.hypot(x, z - 0.25) < k))
    return (frame(0.66) & ~frame(0.5)) | ((x > -0.42) & (x < -0.02) & (z > -0.9) & (z < 0.25 + 0.3 * (x + 0.42)))


def _m_wave(x, z):
    curl = lambda z0: np.abs(z - z0 - 0.17 * np.sin(x * 6.6)) < 0.085
    return (curl(0.5) | curl(0) | curl(-0.5)) & (np.abs(x) < 0.86)


MARKS = {"noon": _m_noon, "flame": _flame, "wheel": _m_wheel, "leaf": _m_leaf, "door": _m_door, "wave": _m_wave}


def _patch(name: str, at, r: float, ground: str, thread: str, mark, lean: float = 0.0) -> list:
    """A mark sewn on a square of cloth, on the chest."""
    border = lambda u, v: (np.maximum(np.abs(u - 0.5), np.abs(v - 0.5)) > 0.44)
    drawn = lambda u, v: mark((v - 0.5) * 2.5, (0.5 - u) * 2.5)
    return S.skin(name, "Cloth", lambda u, v: (at[0] + (v - 0.5) * 2 * r, at[1] + lean * (u - 0.5), at[2] + (0.5 - u) * 2 * r), (0, 1), (0, 1), 0.018, lambda u, v: 0.01 * (drawn(u, v) | border(u, v)), [ground, thread],
                  lambda u, v: (drawn(u, v) | border(u, v)).astype(int), fine=(120, 120))


def _stole(families, half: float, low: float, paint, out: float = 0.0) -> list:
    """Two strips from the back over the shoulders down the front; paint(u, w): u along it, w -1..1 across."""
    def strip(side):
        def surf(u, v):
            w = (v - 0.5) * 2
            y = np.interp(u, (0, 0.2, 0.32, 0.46, 0.6, 1), (0.6, 0.6, 0.47, -0.38, -0.6 - out, -0.65 - out))
            z = np.interp(u, (0, 0.2, 0.32, 0.46, 0.6, 1), (0.1, 0.62, 0.9, 0.9, 0.6, low))
            return side * (0.47 + 0.03 * np.clip(u - 0.6, 0, 1)) + w * half, y, z
        return S.skin(f"Stole{side}", "Cloth", surf, (0, 0.2, 0.32, 0.46, 0.6, 1), np.linspace(0, 1, 3), 0.035, lambda u, v: 0.008 * (paint(u, (v - 0.5) * 2) > 0), families, lambda u, v: paint(u, (v - 0.5) * 2), fine=(320, 80))
    return [strip(-1), strip(1)]


MUD, MUD_WET, SOOT, LIME_DUST = "Cloth#6B5A45~s2~h0.6", "Cloth#43372B~s2~h0.4", "Cloth#241F1E~s2~h0.3", "Cloth#DDD8CB~s2.2~h1"


def _soiled(make, first=MUD, second=MUD_WET, reach: float = 0.62, seed: int = 3, spots: float = 0.0):
    """The same thing after a month in the camp: splashed from its lowest edge up to `reach` studs, and with `spots` (0..1) all over."""
    def worn():
        plain = S.skin

        def skin(name, family, surf, us, vs, thick=0.0, relief=None, families=None, region=None, **more):
            families = list(families or [family])
            gu, gv = np.meshgrid(np.linspace(us[0], us[-1], 9), np.linspace(vs[0], vs[-1], 33), indexing="ij")
            low = np.broadcast_to(surf(gu, gv)[2], gu.shape).min()

            def dirty(u, v):
                old = np.broadcast_to(region(u, v) if region else 0, np.broadcast(u, v).shape)
                rise = (np.broadcast_to(surf(u, v)[2], old.shape) - low) / max(reach, 1e-3)
                rough = 0.62 * S.noise(v * 26, u * 7, 1.0, seed) + 0.38 * S.noise(v * 60, u * 22, 1.0, seed + 1)
                hem = rise < 0.25 + 1.0 * rough if reach else np.zeros(old.shape, bool)
                wet = rise < 0.02 + 0.6 * rough if reach else hem
                if spots:
                    hem = hem | (S.noise(v * 13, u * 9, 1.0, seed + 5) * 0.7 + S.noise(v * 40, u * 30, 1.0, seed + 6) * 0.3 > 1 - 0.5 * spots)
                return np.where(wet, len(families) + 1, np.where(hem, len(families), old)).astype(int)
            return plain(name, family, surf, us, vs, thick, relief, families + [first, second], dirty, **more)
        S.skin = skin
        try:
            return make()
        finally:
            S.skin = plain
    worn.__doc__ = make.__doc__
    return worn


def _sleeve(ground, dark, patch):
    """A heavy wool sleeve drawn over the shirt, the elbow patched, the edge let out twice. The same mesh serves both arms."""
    def make():
        def surf(u, v):
            x, y, _ = _arm_ring(0, np.interp(u, (0, 0.1, 0.8, 1), (0.6, 0.575, 0.56, 0.545)))(-v)
            return x, y, np.interp(u, (0, 1), (0.42, -0.47))
        rib = lambda u, v: (u > 0.8) & (np.abs((v * 34) % 1 - 0.5) > 0.3)
        at = lambda u, v: np.maximum(np.abs(((v + 0.5) % 1 - 0.5) / 0.105), np.abs((u - 0.3) / 0.25))  # the back of the elbow
        stitch = lambda u, v: (np.abs(at(u, v) - 0.88) < 0.05) & (np.abs(((u * 26 + v * 60)) % 1 - 0.5) < 0.28)
        weave = lambda u, v: np.abs((u * 24 + 0.3 * np.sin(v * 40)) % 1 - 0.5) > 0.43
        return _on("LowerArm", [S.skin("Sleeve", "Cloth", surf, (0, 0.1, 0.5, 0.8, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: 0.016 * (at(u, v) < 1) - 0.014 * rib(u, v) + 0.012 * ((u > 0.77) & (u < 0.8)), [ground, dark, patch, LINEN],
                                       lambda u, v: np.where(stitch(u, v), 3, np.where(at(u, v) < 1, 2, (rib(u, v) | weave(u, v)).astype(int))), fine=(150, 340))])
    return make


def wrap_cuff():
    """Strips of linen wound round the forearm against the cold, the end tucked in."""
    def surf(u, v):
        x, y, _ = _arm_ring(0, np.interp(u, (0, 0.06, 1), (0.555, 0.57, 0.54)))(-v)
        return x, y, np.interp(u, (0, 1), (0.34, -0.47))
    turn = lambda u, v: (u * 6 + v) % 1
    return _on("LowerArm", [S.skin("Wrap", "Cloth", surf, (0, 0.06, 0.5, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: 0.035 * turn(u, v), [LINEN, LINEN_DARK, "Cloth#9C8D72~s1.6"],
                                   lambda u, v: np.where(turn(u, v) < 0.1, 1, np.where(S.noise(v * 14, u * 12, 1.0, 8) > 0.86, 2, 0)), fine=(170, 260))])


def mitten():
    """A knitted mitten, darned across the knuckles. The same mesh serves both hands."""
    def surf(u, v):
        a = 2 * np.pi * v
        out = np.interp(u, (0, 0.2, 0.28, 0.72, 0.8, 1), (0.02, 0.5, 0.555, 0.56, 0.545, 0.585))
        return out * _round(np.sin(a), 0.26), out * _round(np.cos(a), 0.26), np.interp(u, (0, 0.2, 0.28, 0.72, 0.8, 1), (-0.2, -0.2, -0.14, 0.22, 0.27, 0.46))
    rib = lambda u, v: (np.abs((v * 44) % 1 - 0.5) > 0.32) & (u > 0.74)
    row = lambda u, v: np.where(u < 0.26, np.abs((surf(u, v)[0] * 11) % 1 - 0.5) > 0.4, np.abs((u * 16) % 1 - 0.5) > 0.38) & (u < 0.74)
    darn = lambda u, v: (np.abs(v - 0.5) < 0.09) & (u > 0.34) & (u < 0.52)
    return _on("Hand", [S.skin("Mitten", "Cloth", surf, (0, 0.2, 0.28, 0.72, 0.8, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: -0.014 * rib(u, v) - 0.006 * row(u, v), ["Cloth#6A6258~s1.7", "Cloth#4F4942~s1.7", "Cloth#8C6A4C~s1.8"], lambda u, v: np.where(darn(u, v), 2, (rib(u, v) | row(u, v)).astype(int)), fine=(140, 320))])


def shin_wrap():
    """Sacking and straw wound round the shin over whatever is underneath, held by a cord. The same mesh serves both legs."""
    def surf(u, v):
        x, y, _ = _arm_ring(0, np.interp(u, (0, 0.05, 0.5, 1), (0.545, 0.58, 0.57, 0.6)))(-v)
        return x, y, np.interp(u, (0, 1), (0.46, -0.62))
    turn = lambda u, v: (u * 7 + v) % 1
    cord = lambda u, v: np.abs((u * 3.5 - v + 0.3) % 1 - 0.5) < 0.035
    return _on("LowerLeg", [S.skin("Wrap", "Cloth", surf, (0, 0.05, 0.5, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: 0.03 * turn(u, v) + 0.02 * cord(u, v), ["Cloth#A08C68~s2~h0.8", "Cloth#7A6848~s2~h0.8", ROPE],
                                   lambda u, v: np.where(cord(u, v), 2, (turn(u, v) < 0.12).astype(int)), fine=(190, 260))])


def gaiter():
    """Felt gaiters over the trousers, laced at the side, stiff with last week's mud."""
    def surf(u, v):
        x, y, _ = _arm_ring(0, np.interp(u, (0, 0.06, 0.6, 1), (0.55, 0.565, 0.56, 0.585)))(-v)
        return x, y, np.interp(u, (0, 1), (0.34, -0.62))
    lace = lambda u, v: (np.abs(np.abs(v - 0.5) - 0.25) < 0.02) & (np.abs((u * 11) % 1 - 0.5) < 0.2)
    hem = lambda u, v: (u < 0.06) | (np.abs(np.abs(v - 0.5) - 0.25) < 0.004)
    return _on("LowerLeg", [S.skin("Gaiter", "Cloth", surf, (0, 0.06, 0.6, 1), np.linspace(0, 1, 17), 0.03, lambda u, v: 0.012 * hem(u, v) + 0.014 * lace(u, v), ["Cloth#4E4B49~s1.8~h0.7", "Cloth#35322F~s1.8", LINEN_DARK], lambda u, v: np.where(lace(u, v), 2, hem(u, v).astype(int)), fine=(150, 280))])


def _short_cloak(ground, dark, lining):
    """A short cloak of felted wool, pinned with a wooden peg; one corner is a different piece of cloth."""
    def make():
        edge = lambda u, v: _edge(u, v) < 0.035
        piece = lambda u, v: (v > 0.6) & (v < 0.78) & (u > 0.62)
        seam = lambda u, v: piece(u, v) & ((np.abs(v - 0.6) < 0.008) | (np.abs(v - 0.78) < 0.008) | (np.abs(u - 0.62) < 0.012))
        cape = _cape("Cloak", [ground, dark, lining], -0.3, -0.78, 0.09, lambda u, v: np.where(edge(u, v) | seam(u, v), 1, np.where(piece(u, v), 2, 0)), lambda u, v: 0.014 * edge(u, v) + 0.012 * piece(u, v), 1.24, 5)
        ring = lambda u: (0.7 * np.sin(2 * np.pi * u), 0.07 - 0.66 * np.cos(2 * np.pi * u), 0.9 - 0.18 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
        return _on("UpperTorso", [cape, S.loop("Neck", "Cloth", ring, (0.12, 0.1), 14, 5, side=(0, 0, 1), families=[dark]), _rod("Peg", (-0.24, -0.72, 0.62), (0.24, -0.74, 0.56), 0.05, WOOD, segs=6)])
    return make


def ration_band():
    """Undyed linen round the upper arm, stamped with seven strokes: who wears it eats from the common kitchens, whatever they pray to."""
    stroke = lambda u: (np.abs((u * 32) % 1 - 0.5) < 0.24) & (((u + 0.109375) % 0.25) < 0.21875)
    weave = lambda u, v: 0.004 * np.sin(2 * np.pi * 90 * u)
    band = S.loop("Band", "Cloth", _arm_ring(0.06, 0.55), (0.16, 0.026), 16, 6, side=(0, 0, 1), square=5, relief=weave, families=[LINEN, INK, LINEN_DARK],
                  region=lambda u, v: np.where(stroke(u), 1, 0))
    knot = [S.turned("Knot", "Cloth", [(0, 0.06), (0.06, 0.02), (0.06, -0.03), (0, -0.06)], 6, at=(0.36, 0.6, 0.06), fine_family=LINEN_DARK), S.bar("Ends", "Cloth", [(0.36, 0.61, 0.04), (0.33, 0.64, -0.2)], [(0.05, 0.012)] * 2, side=(1, 0, 0), square=6, fine_family=LINEN)]
    return _on("UpperArm", [band, knot])


# --------------------------------------------------------------------------
# Asthopholes: seven to a prayer, four hours to a shift, white cloth that is washed every day
# --------------------------------------------------------------------------
def noon_cleric():
    """A mantle in knife pleats, closed in front, on it a cord with seven knots: one for each voice in her team."""
    pleat = lambda v: np.abs((v * 34) % 1 - 0.5) * 2
    mantle = _cape("Mantle", [WHITE, WHITE_DARK], -0.42, -0.62, 0.02, lambda u, v: np.where((pleat(v) < 0.16) & (u > 0.2) | (np.abs(u - 0.93) < 0.012), 1, 0), lambda u, v: 0.05 * (pleat(v) - 0.5) * np.clip((u - 0.15) * 4, 0, 1), 1.26, 3)
    neck = lambda u: (0.68 * np.sin(2 * np.pi * u), 0.07 - 0.66 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    collar = S.loop("Neck", "Cloth", neck, (0.1, 0.07), 14, 5, side=(0, 0, 1), families=[WHITE_DARK])
    line = [(0.0, -0.74, 0.62), (-0.04, -0.82, 0.3), (0.03, -0.86, -0.05), (0.0, -0.88, -0.5)]
    cord = S.bar("Cord", "Cloth", line, [(0.026, 0.026)] * 4, segs=5, square=2, twist=9, fine_family=ROPE)
    at = lambda t: tuple(np.interp(t, (0, 0.33, 0.66, 1), [p[k] for p in line]) for k in range(3))
    knots = [S.turned(f"Knot{k}", "Cloth", [(0, 0.055), (0.062, 0.02), (0.062, -0.02), (0, -0.055)], 6, at=at(t), fine_family=ROPE) for k, t in enumerate(np.linspace(0.06, 1, 7))]
    return _on("UpperTorso", [mantle, collar, cord, knots])


def noon_robe():
    """Straight pleats to the ground and a woven row of bells above the hem."""
    pleat = lambda v: np.abs((v * 44) % 1 - 0.5) * 2
    row = lambda u, v: _m_noon(((v * 26) % 1 - 0.5) * 2.8, (0.865 - u) / 0.06)
    line = lambda u: (np.abs(u - 0.8) < 0.006) | (np.abs(u - 0.93) < 0.006)
    robe = _skirt("Robe", WAIST, (1.24, 1.06), 2.72, 5, [WHITE, WHITE_DARK, SLATE_DARK, "Cloth#9A917F~s1.7"], lambda u, v: np.where(u > 0.972 + 0.014 * np.sin(v * 47), 3, np.where(row(u, v) | line(u), 2, np.where(pleat(v) < 0.14, 1, 0))),
                  lambda u, v: 0.03 * (pleat(v) - 0.5) * np.clip(u * 5, 0, 1), train=0.08)
    return _on("LowerTorso", [_waist(WHITE), robe, _sash(ROPE, 0.12, 0.07, WAISTBAND)])


def _coif(ground: str, dark: str, veil: float) -> list:
    """A close linen cap that covers the ears, with a short veil behind."""
    def surf(u, v):
        az = (v - 0.5) * 360
        behind = np.clip(-np.cos(np.radians(az)), 0, 1)
        return _head(az, np.maximum(u, 0) * (52 + 62 * np.clip(np.abs(az) / 75, 0, 1) ** 2), 0.18 + 0.05 * behind)
    rim = lambda u, v: u > 0.94
    cap = S.skin("Coif", "Cloth", surf, (0, 0.14, 0.3, 0.48, 0.66, 0.84, 1), np.linspace(0, 1, 29), 0.045, lambda u, v: 0.014 * rim(u, v), [ground, dark], lambda u, v: rim(u, v).astype(int), fine=(160, 420))
    drop = S.skin("Veil", "Cloth", lambda u, v: ((v - 0.5) * -(1.42 + 0.3 * u), 0.84 + 0.12 * u + 0.05 * np.cos((v - 0.5) * 6 * np.pi) * u - 0.9 * np.abs(v - 0.5) ** 2 * (1 - 0.4 * u), 0.44 - veil * u), (0, 0.4, 1), np.linspace(0, 1, 9), 0.035, None, [ground, dark], lambda u, v: ((u > 0.95) | (np.abs(v - 0.5) > 0.47)).astype(int), fine=(160, 160))
    return [cap, drop]


def noon_coif():
    return _on("Head", _coif(WHITE, WHITE_DARK, 1.1))


def ringer():
    """A sleeveless white coat with the bell on it; the shoulder the rope runs over is patched with hide."""
    seam = lambda u, v: (u < 0.05) | (u > 0.95)
    coat = _vest([WHITE, WHITE_DARK], relief=lambda u, v: 0.012 * seam(u, v), region=lambda u, v: seam(u, v).astype(int))
    over = [S.bar(f"Yoke{s}", "Cloth", [(0.72 * s, -0.56, 0.68), (0.72 * s, -0.5, 0.83), (0.72 * s, 0, 0.85), (0.72 * s, 0.5, 0.83), (0.72 * s, 0.56, 0.68)], [(0.28, 0.02)] * 5, side=(1, 0, 0), fine_family=WHITE, follow=True) for s in (-1, 1)]
    patch = S.bar("Patch", "Leather", [(-0.76, -0.6, 0.42), (-0.76, -0.54, 0.86), (-0.76, 0, 0.89), (-0.76, 0.54, 0.86), (-0.76, 0.6, 0.42)], [(0.2, 0.022)] * 5, side=(1, 0, 0), fine_family=HIDE_PALE, follow=True)
    return _on("UpperTorso", [coat, over, patch, _patch("Bell", (0.12, -0.585, 0.12), 0.34, WHITE, SLATE_DARK, _m_noon)])


def ringer_skirt():
    """The coat's long front and back, split for the stride, and a broad belt a man can hang his weight in."""
    slit = lambda u, v: (np.abs(np.abs(v - 0.5) - 0.25) < 0.008) & (u > 0.12)
    hem = lambda u: np.abs(u - 0.9) < 0.02
    tail = _skirt("Tail", (1.05, 0.575), (1.17, 0.8), 1.75, 4, [WHITE, WHITE_DARK, CHAR], lambda u, v: np.where(slit(u, v), 2, np.where(hem(u) | (u > 0.97), 1, 0)), lambda u, v: -0.02 * slit(u, v))
    return _on("LowerTorso", [_waist(WHITE), tail, _belt("Belt", 0.1, HIDE, HIDE_DARK, 0.17, 0.62), _buckle(0, 0.1, IRON, -0.68)])


def ringer_ears():
    """Felt folded over the ears and tied on with a long strip of cloth, the knot behind. He hears the shift change with his feet."""
    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, (0, 0.12, 0.88, 1), (0.665, 0.71, 0.73, 0.69))
        ear = np.exp(-((np.abs(np.sin(a)) - 1) / 0.09) ** 2)
        return -r * np.sin(a) * (1 + 0.05 * ear), 0.02 + r * np.cos(a), np.interp(u, (0, 1), (0.46, 0.2)) + 0.05 * np.cos(a) - 0.46 * ear * np.clip(u - 0.35, 0, 1)
    fold = lambda u, v: np.abs((u * 3.2 + 0.25 * np.sin(v * 12)) % 1 - 0.5) > 0.42
    band = S.skin("Band", "Cloth", surf, (0, 0.12, 0.5, 0.88, 1), np.linspace(0, 1, 33), 0.04, lambda u, v: -0.02 * fold(u, v), [WHITE, WHITE_DARK], lambda u, v: fold(u, v).astype(int), fine=(100, 420))
    pads = [_box(f"Felt{s}", "Cloth", (0.09, 0.42, 0.5), (0.7 * s, 0.03, -0.04), "Cloth#8F8776~s1.8~h0.8", (0, 4 * s, 0)) for s in (-1, 1)]
    knot = [S.turned("Knot", "Cloth", [(0, 0.1), (0.1, 0.05), (0.1, -0.05), (0, -0.1)], 8, at=(0, 0.8, 0.28), fine_family=WHITE)] + [S.bar(f"End{s}", "Cloth", [(0.04 * s, 0.82, 0.24), (0.13 * s, 0.9, -0.02), (0.17 * s, 0.88, -0.36)], [(0.07, 0.02)] * 3, side=(1, 0, 0), square=5, fine_family=WHITE) for s in (-1, 1)]
    return _on("Head", [band, pads, knot])


def beds_apron():
    """A linen dress and a wrapped apron with straw caught in it; the needle for the mattresses, a tag for each bed that is empty."""
    fleck = lambda u, v: (np.abs((v * 60 + 3 * np.sin(u * 40)) % 1 - 0.5) < 0.06) & (S.noise(v * 40, u * 12, 1.0, 4) > 0.86)
    front = lambda v: np.abs(v - 0.5) < 0.2
    line = lambda u, v: (np.abs(np.abs(v - 0.5) - 0.2) < 0.006) | (np.abs((u * 9) % 1 - 0.5) > 0.47) & ~front(v)
    skirt = _skirt("Skirt", WAIST, (1.27, 1.08), 2.62, 7, [WHITE_DARK, WHITE, LINEN_DARK, STRAW], lambda u, v: np.where(fleck(u, v) & front(v), 3, np.where(line(u, v) | (u > 0.965), 2, front(v).astype(int))), lambda u, v: 0.016 * front(v), train=0.08)
    tags = [S.loop("Ring", "Bone", lambda u: (0.62 + 0.12 * np.sin(2 * np.pi * u), -0.76 + 0 * u, 0.0 + 0.12 * np.cos(2 * np.pi * u)), (0.018, 0.018), 9, 4, families=[IRON])]
    tags += [_box(f"Tag{k}", "Timber", (0.15, 0.03, 0.27), (0.62 + 0.09 * (k - 1), -0.8 - 0.03 * k, -0.24 - 0.03 * (k % 2)), WOOD, (0, 14 * (k - 1), 0)) for k in range(3)]
    needle = _rod("Needle", (-0.62, -0.72, 0.22), (-0.56, -0.8, -0.36), 0.022, SILVER, "Iron", 5)
    return _on("LowerTorso", [_waist(WHITE_DARK), skirt, _sash(LINEN, 0.12, 0.1, WAISTBAND), tags, needle])


# --------------------------------------------------------------------------
# Agni: whoever keeps the fire burns their clothes on it
# --------------------------------------------------------------------------
def beds_blanket():
    """The blanket of the last bed, folded over the shoulder that is free, and a kerchief at the neck."""
    stripe = lambda u, v: (np.abs(np.abs(u - 0.5) - 0.4) < 0.02) | (np.abs(np.abs(u - 0.5) - 0.44) < 0.008)
    fold = lambda v: np.abs(v - 0.5) < 0.03
    across = lambda u, v: (0.3 + 0.62 * v, np.interp(u, (0, 0.3, 0.5, 0.7, 1), (-0.76, -0.64, 0, 0.64, 0.74)), np.interp(u, (0, 0.3, 0.5, 0.7, 1), (-0.42, 0.84, 1.0, 0.84, -0.2)) - 0.05 * v ** 2)
    blanket = S.skin("Blanket", "Cloth", across, np.linspace(0, 1, 11), (0, 0.33, 0.66, 1), 0.11, lambda u, v: -0.03 * fold(v), [WHITE, SLATE_DARK, WHITE_DARK], lambda u, v: np.where(stripe(u, v), 1, np.where(fold(v) | (np.minimum(v, 1 - v) < 0.03), 2, 0)), fine=(300, 130))
    ring = lambda u: (0.68 * np.sin(2 * np.pi * u), 0.07 - 0.65 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    return _on("UpperTorso", [blanket, S.loop("Neck", "Cloth", ring, (0.09, 0.07), 14, 5, side=(0, 0, 1), families=[SLATE])])


def flame_coat():
    """A mantle that has stood before the First Flame for years: scorched black from the hem up, dull red only where the collar kept the heat off."""
    burnt = lambda v: 0.36 + 0.09 * np.sin(v * 23) + 0.06 * np.sin(v * 57)
    mantle = _cape("Mantle", ["Cloth#7A4438~s1.6", "Cloth#3B3330~s1.8", "Cloth#8C5A44~s1.6", "Cloth#5B5551~s2~h0.8"], -0.62, -0.72, 0.1, lambda u, v: np.where(np.abs(u - burnt(v)) < 0.014, 2, np.where(u > burnt(v), np.where(S.noise(v * 22, u * 12, 1.0, 6) > 0.78, 3, 1), 0)), lambda u, v: 0.012 * (u > burnt(v)) * S.noise(v * 40, u * 30, 1.0, 2), 1.18, 4)
    ring = lambda u: (0.8 * np.sin(2 * np.pi * u), 0.05 - 0.74 * np.cos(2 * np.pi * u), 0.86 - 0.16 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    collar = S.loop("Collar", "Cloth", ring, (0.13, 0.09), 18, 5, side=(0, 0, 1), square=3, families=["Cloth#8A7F70~s1.6"])
    return _on("UpperTorso", [mantle, collar, _patch("Flame", (0, -0.57, 0.12), 0.24, CHAR, "Cloth#C07A4A~s1.6", _flame)])


def flame_skirt():
    """The skirts of the coat, burnt away along the hem in tongues and stitched so they stop fraying; tongs in the belt."""
    burnt = lambda v: 0.86 - 0.12 * np.abs(np.sin(v * 41)) * (0.6 + 0.4 * np.sin(v * 17)) - 0.05 * np.sin(v * 23)
    open_ = lambda u, v: np.abs(v - 0.5) < 0.05 + 0.05 * u
    char = lambda u, v: u > burnt(v)
    glow = lambda u, v: np.abs(u - burnt(v)) < 0.014
    skirt = _skirt("Coat", (1.07, 0.59), (1.26, 0.98), 2.25, 6, ["Cloth#6B3E34~s1.6", "Cloth#3B3330~s1.8", "Cloth#A8623E~s1.6", "Leather#3E3430~s3~h0.6"], lambda u, v: np.where(open_(u, v), 3, np.where(glow(u, v), 2, char(u, v).astype(int))), lambda u, v: -0.02 * open_(u, v) + 0.012 * glow(u, v))
    tongs = [_rod(f"Tong{s}", (0.78 + 0.03 * s, -0.68, 0.36), (0.8 - 0.09 * s, -0.86, -0.75), 0.03, IRON, "Iron", 5) for s in (-1, 1)]
    bow = S.loop("Bow", "Iron", lambda u: (0.79 + 0.09 * np.sin(2 * np.pi * u), -0.74 + 0 * u, 0.08 + 0.05 * np.cos(2 * np.pi * u)), (0.022, 0.022), 9, 4, families=[IRON_DARK])
    return _on("LowerTorso", [_waist(CHAR), skirt, _belt("Belt", 0.1, HIDE_DARK, CHAR, 0.13, 0.62), _buckle(0, 0.1, IRON, -0.67), tongs, bow])


def nail_apron():
    """A split hide apron with a row of nails along the top, every length the Wall asks for; sparks have been at it."""
    hole = lambda u, v: np.any([np.hypot((v - x) * 1.7, (u - y) * 1.9) < r for x, y, r in ((0.2, 0.4, 0.04), (0.34, 0.62, 0.03), (0.66, 0.5, 0.045), (0.78, 0.72, 0.03), (0.58, 0.8, 0.035), (0.28, 0.84, 0.03))], axis=0)
    edge = lambda u, v: np.minimum((1 - u) * 1.8, (0.5 - np.abs(v - 0.5)) * 1.8) < 0.05
    slit = lambda u, v: (np.abs(v - 0.5) < 0.008) & (u > 0.35)
    apron = S.skin("Apron", "Leather", _drop(0.12, 2.05, lambda u: 0.94 + 0.08 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: 0.013 * edge(u, v) - 0.02 * (hole(u, v) | slit(u, v)), [HIDE, HIDE_DARK, CHAR], lambda u, v: np.where(hole(u, v), 2, np.where(edge(u, v) | slit(u, v), 1, 0)), fine=(240, 240))
    nails = []
    for k in range(9):
        x, long_ = -0.72 + 0.18 * k, 0.22 + 0.05 * k
        nails += [_rod(f"Nail{k}", (x, -0.75, 0.16), (x, -0.78, 0.12 - long_), 0.026, SILVER, "Iron", 4), S.turned(f"Head{k}", "Iron", [(0, 0.03), (0.06, 0.015), (0.06, -0.015), (0, -0.03)], 6, at=(x, -0.75, 0.18), fine_family=IRON)]
    return _on("LowerTorso", [_waist(CHAR), apron, _belt("Belt", 0.1, HIDE_DARK, CHAR, 0.12, 0.68), nails])


def nail_scarf():
    """Red, bound over the hair and tied behind, so that no spark finds it."""
    return _on("Head", _kerchief([RED, RED_DARK, "Cloth#C98A5E~s1.6"], lambda u, v: np.where(u > 0.93, 1, np.where((np.hypot((v * 26) % 1 - 0.5, (u * 9) % 1 - 0.5) < 0.15), 2, 0))))


def coal_hood():
    """A coal sack with one corner pushed into the other: hood and cape in one, black where the load lies."""
    def surf(u, v):
        az = (v - 0.5) * 360
        side = np.clip(np.abs(az) / 80, 0, 1) ** 2
        peak = 0.3 * np.exp(-((u - 0.0) / 0.22) ** 2)
        x, y, z = _head(az, np.maximum(u, 0) * (50 + 66 * side), 0.17 + 0.03 * np.sin(np.radians(az) * 5) * u)
        return x, y + 0.35 * peak, z + peak
    dust = lambda u, v: S.noise(v * 14, u * 5, 1.0, 8) + 0.5 * np.clip(-np.cos((v - 0.5) * 2 * np.pi), 0, 1) > 1.0
    weft = lambda u, v: np.abs((u * 40) % 1 - 0.5) > 0.42
    hood = S.skin("Hood", "Cloth", surf, (0, 0.15, 0.4, 0.7, 1), np.linspace(0, 1, 21), 0.05, lambda u, v: 0.016 * (u > 0.94), ["Cloth#8F7A5A~s2~h0.9", "Cloth#6B5A42~s2~h0.9", "Cloth#3B3430~s2~h0.9"], lambda u, v: np.where(dust(u, v), 2, (weft(u, v) | (u > 0.94)).astype(int)), fine=(200, 420))
    return _on("Head", [hood])


def coal_sack():
    """The sack's long end down the back, a red strap over the chest and the flat basket it holds, heaped with charcoal."""
    r = lambda k: ((k * 37) % 17) / 17
    drape = _cape("Sack", ["Cloth#8F7A5A~s2~h0.9", "Cloth#6B5A42~s2~h0.9", "Cloth#3B3430~s2~h0.9"], -0.1, -0.7, 0.17, lambda u, v: np.where(S.noise(v * 13, u * 5, 1.0, 5) > 0.95 - 0.35 * np.sin(np.pi * v), 2, (np.abs((u * 34) % 1 - 0.5) > 0.42).astype(int)), None, 1.18, 4)
    weave = lambda u, v: 0.02 * np.sign(np.sin(2 * np.pi * 9 * u) * np.sin(2 * np.pi * 22 * v))
    def crate(u, v):
        a = 2 * np.pi * v
        k = 1 + 0.16 * (1 - u)
        return -0.86 * k * _round(np.sin(a), 0.4), 1.12 + 0.42 * k * _round(np.cos(a), 0.4), 0.72 - 1.5 * u
    basket = S.skin("Basket", "Bone", crate, (0, 0.5, 1), np.linspace(0, 1, 17), 0.05, weave, ["Cloth#8B6A42~s1", "Cloth#5E4529~s1"], lambda u, v: (weave(u, v) < 0).astype(int), fine=(130, 420))
    floor_ = _box("Floor", "Timber", (1.6, 0.8, 0.08), (0, 1.12, -0.74), "Cloth#5E4529~s1")
    fill = _box("Fill", "Bone", (1.7, 0.86, 0.2), (0, 1.12, 0.6), COAL)
    lumps = [_box(f"Coal{k}", "Bone", (0.36 + 0.14 * r(k), 0.26 + 0.1 * r(k + 3), 0.24), (-0.66 + 0.33 * (k % 5) + 0.06 * r(k), 0.92 + 0.38 * (k // 5) * (1 if k < 10 else 0.5), 0.74 + 0.16 * (k > 9) + 0.05 * r(k + 5)), (COAL, "Bone#34302F~r1.2~h1")[k % 2], (40 * r(k), 50 * r(k + 1), 90 * r(k + 2))) for k in range(13)]
    straps = [S.bar(f"Strap{s}", "Leather", [(0.6 * s, 0.86, 0.66), (0.62 * s, 0.6, 0.92), (0.62 * s, 0, 0.95), (0.62 * s, -0.56, 0.9), (0.62 * s, -0.66, 0.6), (0.66 * s, -0.63, -0.3), (0.86 * s, -0.42, -0.62)], [(0.1, 0.02)] * 7, side=(1, 0, 0), fine_family=RED, follow=True) for s in (-1, 1)]
    return _on("UpperTorso", [drape, basket, floor_, fill, lumps, straps])


# --------------------------------------------------------------------------
# The Warden of the Way: whatever arrives, arrives on their wheels
# --------------------------------------------------------------------------
def tally():
    """The stole of an administrator: the wheel at both ends, and between them a stroke for every wagon that came in whole."""
    def paint(u, w):
        end = _m_wheel(w * 1.15, (0.86 - u) / 0.085)
        strokes = (u > 0.5) & (u < 0.74) & (np.abs((u * 46) % 1 - 0.5) < 0.16) & (np.abs(w) < 0.5)
        return np.where((end & (np.abs(u - 0.86) < 0.09)) | (np.abs(w) > 0.88) | (u > 0.975), 1, np.where(strokes, 2, 0))
    return _on("UpperTorso", [_stole([BLUE, BLUE_PALE, LINEN], 0.27, -1.75, paint, 0.1), _strap("Satchel", 0.62, -0.95, -0.62, HIDE_DARK, 0.06, 0.02), _pouch_flat((-1.16, -0.1, -1.0))])


def _pouch_flat(at) -> list:
    bag = _box("Bag", "Leather", (0.24, 0.95, 0.8), at, HIDE)
    flap = _box("Flap", "Leather", (0.27, 0.98, 0.42), (at[0] - 0.012, at[1], at[2] + 0.22), HIDE_DARK)
    rolls = [_rod(f"Paper{k}", (at[0], at[1] - 0.25 + 0.24 * k, at[2] + 0.3), (at[0] + 0.02, at[1] - 0.25 + 0.25 * k, at[2] + 0.66 - 0.06 * k), 0.07, LINEN, "Cloth", 7) for k in range(3)]
    return [bag, flap, rolls]


def tally_skirt():
    """A dark walking skirt, dust to the knee: she meets the wagons outside the gate."""
    dust = lambda u, v: u > 0.72 + 0.09 * np.sin(v * 19) + 0.05 * np.sin(v * 53) + 0.1 * S.noise(v * 60, u * 20, 1.0, 3)
    pleat = lambda v: np.abs((v * 22) % 1 - 0.5) > 0.47
    skirt = _skirt("Skirt", WAIST, (1.24, 1.04), 2.5, 6, [BLUE_DARK, BLUE, "Cloth#6E6A62~s1.8"], lambda u, v: np.where(dust(u, v), 2, (pleat(v) | (np.abs(u - 0.66) < 0.01)).astype(int)), train=0.06)
    coins = [S.turned(f"Weight{k}", "Iron", [(0, 0.07), (0.09, 0.05), (0.09, -0.05), (0, -0.07)], 8, at=(0.5 + 0.17 * k, -0.76, -0.14 - 0.05 * k), fine_family=IRON) for k in range(3)]
    return _on("LowerTorso", [_waist(BLUE_DARK), skirt, _sash(HIDE_DARK, 0.12, 0.09, WAISTBAND), coins])


def wheelwright():
    """A blue canvas bib over the shirt, crossed straps, a pocket with chalk line and compass."""
    def surf(u, v):
        x, y = _hug(v, 1.0, 0.62, 0.55)
        return -x, y, np.where(np.abs(((v + 0.5) % 1) - 0.5) < 2, 0.0, 0) + np.interp(np.abs(v - 0.5), (0, 0.13, 0.2, 0.5), (0.46, 0.46, -0.32, -0.4)) * (1 - u) + -0.82 * u
    seam = lambda u, v: (u < 0.06) | (np.abs(np.abs(v - 0.5) - 0.13) < 0.006)
    bib = S.skin("Bib", "Cloth", surf, (0, 0.5, 1), np.linspace(0, 1, 33), 0.03, lambda u, v: 0.012 * seam(u, v), [BLUE, BLUE_PALE], lambda u, v: seam(u, v).astype(int), fine=(180, 640))
    straps = [S.bar(f"Strap{s}", "Cloth", [(0.42 * s, -0.64, 0.4), (0.5 * s, -0.55, 0.78), (0.5 * s, -0.4, 0.88), (0.46 * s, 0.1, 0.89), (0.3 * s, 0.5, 0.86), (0.05 * s, 0.6, 0.4), (-0.4 * s, 0.6, -0.4)], [(0.09, 0.02)] * 7, side=(1, 0, 0), fine_family=BLUE_DARK, follow=True) for s in (-1, 1)]
    studs = [S.stud((0.42 * s, -0.68, 0.36), 0.05, IRON, 0) for s in (-1, 1)]
    pocket = _box("Pocket", "Cloth", (0.62, 0.06, 0.4), (0, -0.66, -0.08), BLUE_DARK)
    tools = [_rod("LegA", (0.1, -0.68, 0.42), (0.02, -0.68, 0.0), 0.022, IRON, "Iron", 5), _rod("LegB", (0.1, -0.68, 0.42), (0.2, -0.68, 0.0), 0.022, IRON, "Iron", 5), S.turned("Hinge", "Iron", [(0, 0.05), (0.05, 0), (0, -0.05)], 7, at=(0.1, -0.69, 0.43), fine_family=IRON), _rod("Chalk", (-0.18, -0.68, 0.24), (-0.17, -0.68, 0), 0.045, LINEN, "Cloth", 6)]
    return _on("UpperTorso", [bib, straps, studs, pocket, tools])


def wheel_belt():
    """Knee-long canvas with grease on it, three wooden spokes through the belt."""
    grease = lambda u, v: S.noise(v * 8, u * 6, 1.0, 12) > 1.05
    edge = lambda u, v: np.minimum((1 - u) * 1.8, (0.5 - np.abs(v - 0.5)) * 1.8) < 0.045
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.7, lambda u: 0.9 + 0.06 * u, folds=0.02), (0, 0.4, 1), np.linspace(0, 1, 9), 0.04, lambda u, v: 0.012 * edge(u, v), [BLUE, BLUE_PALE, "Cloth#2E3742~s1.8"], lambda u, v: np.where(grease(u, v), 2, edge(u, v).astype(int)), fine=(220, 220))
    spokes = [S.bar(f"Spoke{k}", "Timber", [(-0.86 + 0.13 * k, -0.66, 0.66 - 0.06 * k), (-0.8 + 0.13 * k, -0.78, 0.0), (-0.74 + 0.13 * k, -0.86, -0.86)], [(0.05, 0.04), (0.065, 0.05), (0.04, 0.03)], side=(1, 0, 0), square=3, fine_family=(WOOD, "Cloth#C49A66~s0.9", WOOD)[k]) for k in range(3)]
    return _on("LowerTorso", [_waist(BLUE), apron, _belt("Belt", 0.1, HIDE, HIDE_DARK, 0.13, 0.66), _buckle(0.1, 0.1, IRON, -0.72), spokes])


def kitchen_apron():
    """A long apron in the road's blue checks, washed pale; seven spoons on a cord, all different, because seven kitchens lent them."""
    check = lambda u, v: ((np.floor(u * 15) + np.floor(v * 12)) % 2).astype(int)
    edge = lambda u, v: np.minimum((1 - u) * 1.8, (0.5 - np.abs(v - 0.5)) * 1.8) < 0.04
    stain = lambda u, v: (S.noise(v * 7, u * 5, 1.0, 14) > 1.12) & (u < 0.75)
    apron = S.skin("Apron", "Cloth", _drop(0.12, 2.25, lambda u: 0.95 + 0.08 * u, folds=0.03), (0, 0.35, 1), np.linspace(0, 1, 9), 0.045, lambda u, v: 0.012 * edge(u, v), [BLUE, BLUE_PALE, BLUE_DARK, "Cloth#A08A66~s1.8"], lambda u, v: np.where(stain(u, v), 3, np.where(edge(u, v), 2, check(u, v))), fine=(260, 240))
    spoons = []
    for k in range(7):
        x, z = -0.72 + 0.24 * k, 0.02 - 0.1 * np.sin(np.pi * k / 6)
        fam = (WOOD, IRON, SILVER, WOOD_DARK, BONE, "Bone#8E5A3C~r0.6~h0.2", IRON_DARK)[k]
        spoons += [_rod(f"Stem{k}", (x, -0.8, z), (x, -0.83, z - 0.34 - 0.04 * (k % 3)), 0.022, fam, "Bone", 5), S.turned(f"Bowl{k}", "Bone", [(0, 0.1), (0.07, 0.05), (0.075, -0.05), (0, -0.11)], 8, squash=0.45, at=(x, -0.835, z - 0.42 - 0.04 * (k % 3)), fine_family=fam)]
    cord = S.bar("SpoonCord", "Cloth", [(-0.86, -0.7, 0.1), (-0.4, -0.79, -0.02), (0, -0.81, -0.07), (0.4, -0.79, -0.02), (0.86, -0.7, 0.1)], [(0.02, 0.02)] * 5, segs=5, square=2, fine_family=ROPE)
    return _on("LowerTorso", [_waist(BLUE_PALE), apron, _sash(BLUE_DARK, 0.12, 0.09), cord, spoons])


def kitchen():
    """A towel over one shoulder and the wheel on the breast of a sleeveless jacket."""
    seam = lambda u, v: (u < 0.05) | (np.abs(v - 0.5) < 0.008)
    vest = _vest([BLUE, BLUE_DARK], relief=lambda u, v: 0.012 * seam(u, v), region=lambda u, v: seam(u, v).astype(int))
    towel = S.bar("Towel", "Cloth", [(0.62, -0.66, 0.02), (0.6, -0.62, 0.6), (0.6, -0.48, 0.88), (0.6, 0, 0.91), (0.6, 0.48, 0.88), (0.62, 0.62, 0.3)], [(0.2, 0.025)] * 6, side=(1, 0, 0), fine_family=LINEN, follow=True)
    return _on("UpperTorso", [vest, towel, _patch("Wheel", (-0.42, -0.6, 0.3), 0.25, BLUE_DARK, BLUE_PALE, _m_wheel)])


# --------------------------------------------------------------------------
# Aranyi: what is taken is asked for
# --------------------------------------------------------------------------
def _leaves(name: str, rows, top, hem, families) -> list:
    """A short cape of overlapping felt leaves, open in front; rows = how many leaves in each row, from the top."""
    def cut(u, v):
        r = np.clip(np.floor(u * len(rows)), 0, len(rows) - 1).astype(int)
        n = np.asarray(rows)[r]
        across = (v * n + 0.5 * (r % 2)) % 1 - 0.5
        down = (u * len(rows)) % 1
        return across, down, r, np.floor(v * n + 0.5 * (r % 2))
    def paint(u, v):
        a, d, r, k = cut(u, v)
        inside = np.abs(a) < 0.47 * np.clip(1.25 * (1 - d), 0, 1) ** 0.5
        rib = (np.abs(a) < 0.03) & inside
        return np.where(rib, 2, np.where(~inside, 1, np.where((k * 7 + r * 3) % 5 == 0, 3, 0)))
    def lift(u, v):
        a, d, r, k = cut(u, v)
        return 0.07 * (d - 0.4) * (np.abs(a) < 0.47 * np.clip(1.25 * (1 - d), 0, 1) ** 0.5)
    return _cape(name, families, top, hem, 0.05, paint, lift, 1.24, 4)


def healer():
    """Leaves of felt, sewn row on row; the oldest row is winter-brown. A pin of thorn holds it shut."""
    cape = _leaves("Leaves", (17, 20, 24, 26), -0.3, -0.75, [GREEN, GREEN_DARK, GREEN_PALE, "Cloth#8A7A44~s1.6"])
    neck = lambda u: (0.68 * np.sin(2 * np.pi * u), 0.07 - 0.64 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    roll = S.loop("Neck", "Cloth", neck, (0.1, 0.08), 14, 5, side=(0, 0, 1), relief=lambda u, v: 0.02 * np.sin(2 * np.pi * (2 * v + 12 * u)), families=[GREEN_DARK, GREEN_PALE], region=lambda u, v: (np.sin(2 * np.pi * (2 * v + 12 * u)) > 0.7).astype(int))
    thorn = _rod("Thorn", (-0.34, -0.74, 0.62), (0.36, -0.76, 0.5), 0.032, WOOD_DARK, "Bone", 5)
    return _on("UpperTorso", [cape, roll, thorn])


def _bunch(name: str, x: float, y: float, z: float, long_: float, leaf: str, flower: str | None, k0: int = 0) -> list:
    """A bunch of herbs hung head down."""
    parts = [S.turned(name + "Tie", "Cloth", [(0.05, 0.05), (0.07, 0), (0.05, -0.05)], 6, at=(x, y, z), fine_family=ROPE)]
    for k in range(6):
        a = 2.4 * k + k0
        q = 0.15 if k else 0
        parts += S.turned(f"{name}{k}", "Cloth", [(0, long_ * 0.5), (0.05, long_ * 0.2), (0.075, -long_ * 0.25), (0, -long_ * 0.5)], 5, at=(x + q * np.cos(a), y + 0.7 * q * np.sin(a), z - long_ * 0.55 - 0.04 * (k % 3)), rot=(9 * np.sin(a), -9 * np.cos(a), 0), fine_family=leaf if (k % 2 or not flower) else flower)
    return parts


def healer_skirt():
    """Moss-green wool, and a willow hoop at the hip with the week's herbs drying on it."""
    vine = lambda u, v: (np.abs(u - 0.86 - 0.025 * np.sin(v * 2 * np.pi * 15)) < 0.006) | _m_leaf(((v * 30) % 1 - 0.5) * 3.2, (0.86 + 0.03 * np.where(np.floor(v * 30) % 2, 1, -1) - u) / 0.032)
    skirt = _skirt("Skirt", WAIST, (1.27, 1.08), 2.6, 7, ["Cloth#6A7850~s1.7", GREEN_PALE, "Cloth#5A4B34~s1.8"], lambda u, v: np.where(u > 0.965 + 0.016 * np.sin(v * 41), 2, vine(u, v).astype(int)), train=0.08)
    hoop = S.loop("Hoop", "Bone", lambda u: (1.16 + 0.06 * np.cos(2 * np.pi * u), -0.34 + 0.44 * np.cos(2 * np.pi * u), -0.1 + 0.07 * np.sin(2 * np.pi * u)), (0.035, 0.035), 14, 5, families=[WOOD])
    hang = [_bunch("Sage", 1.2, -0.7, -0.16, 0.62, "Cloth#8C9C7A~s1.8", None), _bunch("Yarrow", 1.24, -0.36, -0.16, 0.7, "Cloth#6F8048~s1.8", "Cloth#E6DDB8~s1.8", 1), _bunch("Heather", 1.2, 0.02, -0.16, 0.56, "Cloth#5F7040~s1.8", "Cloth#9A6A94~s1.8", 2)]
    return _on("LowerTorso", [_waist("Cloth#6A7850~s1.7"), skirt, _sash(ROPE, 0.12, 0.08, WAISTBAND), hoop, hang])


def groom():
    """A collar plaited from straw, worn over the shoulder until a tired horse needs it; a hoof brush on a thong."""
    ring = lambda u: (0.14 - 0.98 * np.cos(2 * np.pi * u) * 0.86, -0.02 - 0.7 * np.sin(2 * np.pi * u) * 1.0, 0.18 + 0.86 * np.cos(2 * np.pi * u) * -1 * 0.86)
    braid = lambda u, v: np.sin(2 * np.pi * (v * 2 + 26 * u)) * np.sin(2 * np.pi * (v * 2 - 26 * u))
    collar = S.loop("Collar", "Cloth", ring, (0.17, 0.13), 26, 7, side=(0.7, 0, 0.7), relief=lambda u, v: 0.05 * braid(u, v), families=[STRAW, "Cloth#9C8040~s1.2", GREEN], region=lambda u, v: np.where(np.abs((u * 6) % 1 - 0.5) > 0.45, 2, (braid(u, v) < -0.25).astype(int)))
    return _on("UpperTorso", [collar])


def groom_belt():
    """A sack folded into an apron, oats in the pocket, a curry comb and a halter rope."""
    weft = lambda u, v: np.abs((u * 40) % 1 - 0.5) > 0.4
    stamp = lambda u, v: _m_leaf((v - 0.5) * 5, (0.52 - u) * 5.4)
    apron = S.skin("Apron", "Cloth", _drop(0.12, 1.75, lambda u: 0.9 + 0.05 * u, folds=0.02), (0, 0.4, 1), np.linspace(0, 1, 9), 0.045, None, ["Cloth#B79F74~s1.7", "Cloth#94805A~s1.7", GREEN_DARK], lambda u, v: np.where(stamp(u, v), 2, weft(u, v).astype(int)), fine=(240, 240))
    coil = [S.loop(f"Coil{k}", "Cloth", lambda u, k=k: (0.94 + 0.05 * k + 0.03 * np.sin(2 * np.pi * u), -0.42 + (0.3 - 0.03 * k) * np.sin(2 * np.pi * u), -0.36 + (0.42 - 0.03 * k) * np.cos(2 * np.pi * u)), (0.04, 0.04), 14, 5, relief=lambda u, v: 0.012 * np.sin(2 * np.pi * (2 * v + 30 * u)), families=[(ROPE, GREEN_PALE, ROPE)[k]]) for k in range(3)]
    comb = [_box("Comb", "Iron", (0.34, 0.07, 0.2), (-0.62, -0.78, -0.12), IRON), S.bar("CombStrap", "Leather", [(-0.62, -0.76, 0.12), (-0.62, -0.79, -0.04)], [(0.03, 0.012)] * 2, side=(1, 0, 0), fine_family=HIDE_DARK)]
    return _on("LowerTorso", [_waist("Cloth#7D6A48~s1.6"), apron, _belt("Belt", 0.1, HIDE, HIDE_DARK, 0.11, 0.66), coil, comb])


def root_hat():
    """Rushes from his own water, woven wide; a living shoot has taken root in the band and he lets it."""
    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, (0, 0.2, 0.42, 0.5, 1), (0.01, 0.42, 0.72, 0.78, 1.42)) * (1 + 0.02 * np.sin(5 * a) * u)
        z = np.interp(u, (0, 0.2, 0.42, 0.5, 1), (1.0, 0.94, 0.66, 0.56, 0.36)) + 0.05 * np.sin(2 * a + 0.6) * u ** 3
        return r * np.sin(a), r * np.cos(a) + 0.03, z
    ring = lambda u, v: np.abs((u * 24 + 0.0 * v) % 1 - 0.5) > 0.36
    ray = lambda u, v: np.abs((v * 90) % 1 - 0.5) > 0.36
    hat = S.skin("Hat", "Cloth", surf, (0, 0.2, 0.42, 0.5, 0.75, 1), np.linspace(0, 1, 25), 0.05, lambda u, v: 0.014 * (ring(u, v) ^ ray(u, v)), ["Cloth#A9A060~s1.2", "Cloth#7F7A42~s1.2"], lambda u, v: (ring(u, v) ^ ray(u, v)).astype(int), fine=(220, 620))
    band = S.loop("Band", "Cloth", lambda u: (0.8 * np.sin(2 * np.pi * u), 0.03 + 0.8 * np.cos(2 * np.pi * u), 0.6 + 0 * u), (0.07, 0.03), 18, 4, side=(0, 0, 1), square=4, families=[GREEN_DARK])
    shoot = [_rod("Shoot", (0.74, -0.24, 0.6), (0.86, -0.3, 1.16), 0.022, GREEN_DARK, "Cloth", 5)]
    shoot += [S.bar(f"Leaf{k}", "Cloth", [(0.77 + 0.03 * k, -0.25, 0.74 + 0.14 * k), (0.77 + 0.03 * k + 0.16 * s, -0.3, 0.86 + 0.14 * k), (0.77 + 0.03 * k + 0.26 * s, -0.33, 0.86 + 0.14 * k)], [(0.02, 0.012), (0.075, 0.014), (0.01, 0.01)], side=(0, 0.6, 0.8), square=3, fine_family=GREEN_PALE) for k, s in enumerate((-1, 1, -1, 1))]
    return _on("Head", [hat, band, shoot])


def root():
    """A moss-stitched shawl knotted on the chest; wooden tags on it, each one a root that was asked and said nothing."""
    moss = lambda u, v: S.noise(v * 40, u * 16, 1.0, 6)
    cape = _cape("Moss", ["Cloth#6F7B42~s2.4~h1.2", "Cloth#515C2E~s2.4~h1.2", "Cloth#93995A~s2.4~h1.2"], 0.0, -0.5, 0.1, lambda u, v: np.where(moss(u, v) > 0.95, 2, (moss(u, v) < 0.35).astype(int)), lambda u, v: 0.04 * moss(u, v), 1.2, 4)
    knot = [S.turned("Knot", "Cloth", [(0, 0.12), (0.13, 0.05), (0.13, -0.05), (0, -0.12)], 9, at=(0, -0.74, 0.46), rot=(0, 90, 0), fine_family="Cloth#515C2E~s2.4~h1.2")] + [S.bar(f"End{s}", "Cloth", [(0.03 * s, -0.75, 0.42), (0.16 * s, -0.76, 0.1), (0.2 * s, -0.72, -0.16)], [(0.09, 0.03), (0.13, 0.03), (0.05, 0.02)], side=(1, 0, 0), square=5, fine_family="Cloth#6F7B42~s2.4~h1.2") for s in (-1, 1)]
    tags = [[_rod(f"String{k}", (x, -0.72, z + 0.2), (x, -0.74, z), 0.012, ROPE, "Cloth", 4), _box(f"Tag{k}", "Timber", (0.13, 0.03, 0.26), (x, -0.75, z - 0.12), WOOD, (0, (-7, 6, -4, 8)[k], 0))] for k, (x, z) in enumerate(((-0.62, 0.12), (-0.4, 0.04), (0.44, 0.06), (0.66, 0.14)))]
    return _on("UpperTorso", [cape, knot, tags])


# --------------------------------------------------------------------------
# Thanatos: the names of the Wall, cut by hand
# --------------------------------------------------------------------------
def cutter_apron():
    """Hide grey with slate dust, chisels in a row, the narrowest for the letter that is hardest to get right."""
    dust = lambda u, v: S.noise(v * 16, u * 9, 1.0, 9) + 0.8 * (1 - u) > 1.05
    edge = lambda u, v: np.minimum((1 - u) * 1.8, (0.5 - np.abs(v - 0.5)) * 1.8) < 0.05
    apron = S.skin("Apron", "Leather", _drop(0.12, 2.1, lambda u: 0.92 + 0.06 * u, folds=0.02), (0, 0.35, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: 0.013 * edge(u, v), ["Leather#4C4450~s3~h0.6", "Leather#2E2934~s4~h0.5", "Leather#8A8790~s3~h0.8"], lambda u, v: np.where(edge(u, v), 1, np.where(dust(u, v), 2, 0)), fine=(240, 240))
    roll = _box("Roll", "Leather", (1.1, 0.07, 0.34), (0.0, -0.76, -0.16), HIDE_DARK)
    chisels = [[_rod(f"Handle{k}", (x, -0.8, 0.26), (x, -0.8, 0.0), 0.05, WOOD, segs=6), S.bar(f"Blade{k}", "Iron", [(x, -0.81, 0.0), (x, -0.82, -0.46)], [(0.03, 0.02), (0.02 + 0.014 * k, 0.012)], side=(1, 0, 0), square=8, fine_family=SILVER)] for k, x in enumerate((-0.44, -0.22, 0, 0.22, 0.44))]
    return _on("LowerTorso", [_waist(DUSK_DARK), apron, _belt("Belt", 0.1, HIDE_DARK, CHAR, 0.11, 0.68), roll, chisels])


def cutter():
    """A short dark cape with the door on its back, and the string with today's names on small slates."""
    door = lambda u, v: _m_door((v - 0.5) * -7.5, (0.62 - u) * 3.4) & (np.abs(v - 0.5) < 0.12)
    cape = _cape("Cape", [DUSK, DUSK_DARK, DUSK_PALE], 0.1, -0.62, 0.13, lambda u, v: np.where(door(u, v), 2, (_edge(u, v) < 0.05).astype(int)), lambda u, v: 0.012 * door(u, v), 1.2, 4)
    neck = lambda u: (0.68 * np.sin(2 * np.pi * u), 0.07 - 0.64 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    roll = S.loop("Neck", "Cloth", neck, (0.1, 0.07), 14, 5, side=(0, 0, 1), families=[DUSK_DARK])
    cord = S.bar("Cord", "Cloth", [(-0.5, -0.66, 0.56), (-0.26, -0.68, 0.24), (0, -0.7, 0.12), (0.26, -0.68, 0.24), (0.5, -0.66, 0.56)], [(0.02, 0.02)] * 5, segs=5, square=2, fine_family=ROPE)
    score = lambda u, v: (np.abs((u * 4) % 1 - 0.5) < 0.12) & (np.abs(v - 0.5) < 0.34) & (S.noise(v * 16, np.floor(u * 4) * 9, 1.0, 2) > 0.3) & (u > 0.12) & (u < 0.9)
    slates = [S.skin(f"Slate{k}", "Bone", lambda u, v, x=x, z=z: (x + (v - 0.5) * 0.26, -0.735 + 0 * u, z - 0.36 * u), (0, 1), (0, 1), 0.04, None, [SLATE, SLATE_CUT], lambda u, v: score(u, v).astype(int), fine=(90, 70)) for k, (x, z) in enumerate(((-0.34, 0.32), (0.0, 0.1), (0.34, 0.32)))]
    return _on("UpperTorso", [cape, roll, cord, slates])


def widow():
    """His coat, not hers: the shoulders hang over, one button has been moved to make it close."""
    edge = lambda u, v: _edge(u, v) < 0.04
    coat = _cape("Coat", ["Cloth#5A5046~s1.8", "Cloth#3C352E~s1.8", DUSK], -0.8, -0.8, 0.025, lambda u, v: np.where(edge(u, v), 1, np.where((np.abs((v * 2) % 1 - 0.5) > 0.492) & (u > 0.28), 1, 0)), lambda u, v: 0.014 * edge(u, v), 1.27, 3)
    lapel = [S.bar(f"Lapel{s}", "Cloth", [(0.62 * s, -0.46, 0.93), (0.42 * s, -0.68, 0.72), (0.12 * s, -0.8, 0.2)], [(0.13, 0.03), (0.16, 0.03), (0.04, 0.02)], side=(1, 0, 0.3), square=5, fine_family="Cloth#3C352E~s1.8") for s in (-1, 1)]
    nape = S.loop("Nape", "Cloth", lambda u: (0.68 * np.sin(2 * np.pi * u), 0.09 - 0.6 * np.cos(2 * np.pi * u), 0.9 - 0.22 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2), (0.11, 0.06), 14, 5, side=(0, 0, 1), families=["Cloth#3C352E~s1.8"])
    buttons = [S.turned(f"Button{k}", "Bone", [(0, 0.02), (0.065, 0.01), (0.065, -0.01), (0, -0.02)], 8, at=(x, -0.8, z), rot=(90, 0, 0), fine_family=("Bone#C9C2B2~r0.8~h0.2", "Bone#C9C2B2~r0.8~h0.2", "Bone#7A5A8A~r0.8~h0.2")[k]) for k, (x, z) in enumerate(((0.1, 0.06), (0.1, -0.22), (0.2, -0.5)))]
    return _on("UpperTorso", [coat, nape, lapel, buttons])


def widow_cuff():
    """The sleeve turned back twice, the lining showing."""
    turn = S.loop("Cuff", "Cloth", _arm_ring(-0.12, 0.58), (0.26, 0.04), 16, 6, side=(0, 0, 1), square=5, families=[DUSK, "Cloth#5A5046~s1.8"], region=lambda u, v: (np.abs((u * 40) % 1 - 0.5) > 0.42).astype(int))
    return _on("LowerArm", [turn])


def widow_veil():
    """A violet cloth over the hair, both ends behind."""
    line = lambda u, v: (u > 0.9) & (u < 0.95)
    return _on("Head", _coif(DUSK, DUSK_PALE, 1.35))


def widow_skirt():
    """Black, a violet band for each year; pale paint on it, because she fills in the letters."""
    drop = lambda u, v: np.any([np.hypot((v - x) * 6, (u - y) * 2.6) < r for x, y, r in ((0.47, 0.3, 0.05), (0.53, 0.42, 0.04), (0.44, 0.55, 0.045), (0.56, 0.62, 0.035), (0.5, 0.74, 0.05))], axis=0)
    band = lambda u: np.any([np.abs(u - k) < 0.012 for k in (0.8, 0.85, 0.9)], axis=0)
    skirt = _skirt("Skirt", WAIST, (1.27, 1.08), 2.62, 7, [DUSK_DARK, "Cloth#6A5480~s1.6", SLATE_CUT], lambda u, v: np.where(drop(u, v), 2, band(u).astype(int)), train=0.1)
    return _on("LowerTorso", [_waist(DUSK_DARK), skirt, _sash(DUSK, 0.12, 0.08, WAISTBAND)])


def line_keeper():
    """A narrow black stole ruled like a page: every line has its stroke through it but the last."""
    def paint(u, w):
        rule = (u > 0.42) & (np.abs((u * 34) % 1 - 0.5) < 0.09)
        done = rule & (u < 0.93)
        words = (u > 0.42) & (np.abs((u * 34) % 1 - 0.5) < 0.3) & (S.noise(w * 9, np.floor(u * 34) * 5, 1.0, 7) > 0.55) & (np.abs(w) < 0.66)
        return np.where(done & (np.abs(w) < 0.8), 1, np.where(words, 2, np.where(np.abs(w) > 0.9, 3, 0)))
    stand = S.loop("Collar", "Cloth", lambda u: (0.7 * np.sin(2 * np.pi * u), 0.05 - 0.64 * np.cos(2 * np.pi * u), 0.97 - 0.12 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2), (0.17, 0.03), 16, 4, side=(0, 0, 1), square=4, families=[DUSK_DARK])
    return _on("UpperTorso", [stand, _stole([DUSK_DARK, "Cloth#B9B2C2~s1.5", "Cloth#8A7F98~s1.5", DUSK], 0.24, -2.0, paint, 0.1)])


def line_robe():
    """A straight dark robe with a pen case and an ink horn at the belt."""
    fold = lambda v: np.abs((v * 14) % 1 - 0.5) > 0.475
    robe = _skirt("Robe", (1.06, 0.58), (1.2, 0.98), 2.68, 5, [DUSK, DUSK_DARK, DUSK_PALE], lambda u, v: np.where(np.abs(u - 0.93) < 0.007, 2, (fold(v) | (u > 0.965)).astype(int)), train=0.08)
    case = [_rod("Case", (0.72, -0.74, 0.12), (0.78, -0.82, -0.6), 0.09, HIDE_DARK, "Leather", 8), _rod("Quill", (0.71, -0.73, 0.12), (0.64, -0.68, 0.52), 0.03, BONE, "Bone", 4)]
    horn = S.bar("Horn", "Bone", [(-0.66, -0.76, 0.02), (-0.72, -0.82, -0.22), (-0.62, -0.84, -0.42)], [(0.11, 0.11), (0.08, 0.08), (0.02, 0.02)], segs=7, square=2, fine_family="Bone#5C5048~r0.5~h0.2")
    return _on("LowerTorso", [_waist(DUSK), robe, _belt("Belt", 0.1, HIDE_DARK, CHAR, 0.08, 0.62), case, horn])


# --------------------------------------------------------------------------
# Thalasys: a harbour people, two days from the water
# --------------------------------------------------------------------------
def netter():
    """An old seine folded into a shawl, cork along the edge; it caught for forty years, now it keeps her warm."""
    mesh = lambda u, v: np.minimum(np.abs((u * 11 + v * 24) % 1 - 0.5), np.abs((u * 11 - v * 24) % 1 - 0.5)) < 0.1
    cape = _cape("Net", [TEAL_DARK, ROPE], -0.25, -0.75, 0.06, lambda u, v: (mesh(u, v) | (_edge(u, v) < 0.03)).astype(int), lambda u, v: 0.028 * mesh(u, v) + 0.02 * (_edge(u, v) < 0.03), 1.22, 5)
    neck = lambda u: (0.7 * np.sin(2 * np.pi * u), 0.07 - 0.66 * np.cos(2 * np.pi * u), 0.9 - 0.24 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    roll = S.loop("Neck", "Cloth", neck, (0.12, 0.09), 14, 5, side=(0, 0, 1), relief=lambda u, v: 0.02 * np.sin(2 * np.pi * (2 * v + 14 * u)), families=[ROPE])
    floats = []
    for k in range(9):
        a = 2 * np.pi * (0.1 + 0.1 * k)
        behind = max(0.0, -np.cos(a)) ** 0.8
        floats += _float(f"Float{k}", (-1.24 * float(_round(np.sin(a), 0.5)), -0.86 * float(_round(np.cos(a), 0.5)), -0.3 - 0.5 * behind), k, 0.12, (0, 90, 90 + np.degrees(a)))
    return _on("UpperTorso", [cape, roll, floats])


def netter_skirt():
    """Teal wool with foam along the hem, a netting needle and a ball of twine at the belt."""
    foam = lambda u, v: np.any([np.abs(u - k - 0.018 * np.sin(v * 2 * np.pi * 16 + 4 * k)) < 0.008 for k in (0.8, 0.85, 0.9)], axis=0)
    skirt = _skirt("Skirt", WAIST, (1.27, 1.08), 2.6, 7, [TEAL, FOAM, TEAL_DARK], lambda u, v: np.where(foam(u, v), 1, np.where(u > 0.92 + 0.018 * np.sin(v * 2 * np.pi * 16 + 3.6), 2, 0)), train=0.08)
    needle = S.bar("Needle", "Timber", [(0.62, -0.74, 0.3), (0.64, -0.8, -0.1), (0.66, -0.84, -0.46)], [(0.03, 0.02), (0.07, 0.022), (0.015, 0.012)], side=(1, 0, 0), square=4, fine_family=BONE)
    ball = S.turned("Ball", "Cloth", [(0, 0.17), (0.12, 0.12), (0.17, 0), (0.12, -0.12), (0, -0.17)], 9, at=(-0.62, -0.82, -0.16), fine_family=ROPE)
    return _on("LowerTorso", [_waist(TEAL), skirt, _sash(ROPE, 0.12, 0.08, WAISTBAND), needle, ball])


def cradle():
    """A mantle that falls in three waves, and a string of shells, one from each child the house has washed."""
    crest = lambda u, v: (u * 3 + 0.16 * np.sin(v * 2 * np.pi * 9)) % 1
    mantle = _cape("Mantle", [TEAL, FOAM, TEAL_DARK], -0.35, -0.9, 0.05, lambda u, v: np.where((crest(u, v) > 0.86) & (u > 0.18), 1, np.where((crest(u, v) > 0.6) & (u > 0.18), 2, 0)), lambda u, v: 0.05 * crest(u, v) * (u > 0.16), 1.25, 4)
    neck = lambda u: (0.68 * np.sin(2 * np.pi * u), 0.07 - 0.66 * np.cos(2 * np.pi * u), 0.9 - 0.2 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2)
    roll = S.loop("Neck", "Cloth", neck, (0.09, 0.07), 14, 5, side=(0, 0, 1), families=[FOAM])
    shells = []
    for k in range(9):
        t = -1 + 2 * k / 8
        x, z = 0.62 * t, 0.62 - 0.52 * (1 - t * t)
        shells += S.turned(f"Shell{k}", "Bone", [(0, 0.1), (0.05, 0.06), (0.1, -0.04), (0.08, -0.09), (0, -0.09)], 8, squash=0.45, at=(x, -0.84 + 0.1 * t * t, z), rot=(0, -30 * t, 0), fine_family=("Bone#EADFCB~r0.6~h0.3", "Bone#D9A892~r0.6~h0.3", "Bone#C5D2C8~r0.6~h0.3")[k % 3])
    string = S.bar("String", "Cloth", [(0.62 * t, -0.8 + 0.12 * t * t, 0.68 - 0.52 * (1 - t * t)) for t in np.linspace(-1, 1, 7)], [(0.02, 0.02)] * 7, segs=4, square=2, fine_family=ROPE)
    return _on("UpperTorso", [mantle, roll, string, shells])


def cradle_robe():
    """Water-coloured linen, darker the lower it hangs, as if she had just walked out of the harbour."""
    wet = lambda v, k: k + 0.03 * np.sin(v * 2 * np.pi * 7 + 9 * k) + 0.012 * np.sin(v * 2 * np.pi * 23)
    robe = _skirt("Robe", (1.06, 0.58), (1.24, 1.04), 2.7, 6, ["Cloth#7FB4AE~s1.5", "Cloth#4F9294~s1.5", TEAL, TEAL_DARK, FOAM], lambda u, v: np.where(np.abs(u - wet(v, 0.88)) < 0.007, 4, (u > wet(v, 0.4)).astype(int) + (u > wet(v, 0.64)) + (u > wet(v, 0.88))), train=0.1)
    return _on("LowerTorso", [_waist("Cloth#7FB4AE~s1.5"), robe, _sash(ROPE, 0.12, 0.09)])


def salter_apron():
    """Oiled sailcloth to the shins, white with salt from the barrel rim down; a scaling knife without a point."""
    line = lambda v: 0.3 + 0.06 * np.sin(v * 13) + 0.05 * S.noise(v * 14, 0 * v, 1.0, 5)
    crust = lambda u, v: S.noise(v * 90, u * 60, 1.0, 9) > 0.35 + 1.3 * np.clip((u - line(v)) / 0.6, 0, 1) + 3 * (u < line(v))
    edge = lambda u, v: np.minimum((1 - u) * 1.8, (0.5 - np.abs(v - 0.5)) * 1.8) < 0.04
    apron = S.skin("Apron", "Cloth", _drop(0.12, 2.35, lambda u: 0.98 + 0.08 * u, folds=0.03), (0, 0.35, 1), np.linspace(0, 1, 9), 0.05, lambda u, v: 0.012 * edge(u, v) + 0.012 * crust(u, v), ["Cloth#2E6A70~s1.2~h0.6", TEAL_DARK, "Cloth#DCE2DC~s2~h0.8"], lambda u, v: np.where(crust(u, v), 2, edge(u, v).astype(int)), fine=(280, 260))
    scraper = [_rod("Grip", (0.72, -0.76, 0.24), (0.73, -0.79, -0.04), 0.05, WOOD, segs=6), _box("Plate", "Iron", (0.2, 0.025, 0.24), (0.735, -0.8, -0.16), SILVER)]
    return _on("LowerTorso", [_waist(TEAL_DARK), apron, _sash(ROPE, 0.12, 0.1), scraper])


def salter():
    """A sailor's knitted kerchief, squared at the back, and a wave stitched on a canvas bib."""
    bib = S.skin("Bib", "Cloth", lambda u, v: ((v - 0.5) * (1.1 + 0.5 * u), -0.6 - 0.03 * np.sin(np.pi * v), 0.42 - 1.24 * u), (0, 0.5, 1), np.linspace(0, 1, 5), 0.035, lambda u, v: 0.012 * _m_wave((v - 0.5) * 3, (0.4 - u) * 3.2), ["Cloth#2E6A70~s1.2~h0.6", FOAM, TEAL_DARK], lambda u, v: np.where(_m_wave((v - 0.5) * 3, (0.4 - u) * 3.2), 1, np.where((u < 0.05) | (np.abs(v - 0.5) > 0.46), 2, 0)), fine=(180, 180))
    straps = [S.bar(f"Strap{s}", "Cloth", [(0.5 * s, -0.62, 0.38), (0.54 * s, -0.55, 0.78), (0.54 * s, 0, 0.88), (0.5 * s, 0.55, 0.78), (0.2 * s, 0.6, -0.2), (0.0, 0.6, -0.78)], [(0.06, 0.02)] * 6, side=(1, 0, 0), fine_family=ROPE, follow=True) for s in (-1, 1)]
    return _on("UpperTorso", [bib, straps])


ITEMS = {"NpcLuBand": ration_band, "NpcLuNoon": noon_cleric, "NpcLuNoonSkirt": noon_robe, "NpcLuNoonCap": noon_coif, "NpcLuBell": ringer, "NpcLuBellSkirt": ringer_skirt, "NpcLuBellCap": ringer_ears, "NpcLuBeds": beds_blanket, "NpcLuBedsApron": beds_apron,
         "NpcLuFlame": flame_coat, "NpcLuFlameSkirt": flame_skirt, "NpcLuNailApron": nail_apron, "NpcLuNailScarf": nail_scarf, "NpcLuCoal": coal_sack, "NpcLuCoalCap": coal_hood,
         "NpcLuTally": tally, "NpcLuTallySkirt": tally_skirt, "NpcLuWheel": wheelwright, "NpcLuWheelBelt": wheel_belt, "NpcLuKitchen": kitchen, "NpcLuKitchenApron": kitchen_apron,
         "NpcLuHeal": healer, "NpcLuHealSkirt": healer_skirt, "NpcLuGroom": groom, "NpcLuGroomBelt": groom_belt, "NpcLuRoot": root, "NpcLuRootHat": root_hat,
         "NpcLuCut": cutter, "NpcLuCutApron": cutter_apron, "NpcLuWidow": widow, "NpcLuWidowCuff": widow_cuff, "NpcLuWidowCap": widow_veil, "NpcLuWidowSkirt": widow_skirt, "NpcLuLine": line_keeper, "NpcLuLineSkirt": line_robe,
         "NpcLuNet": netter, "NpcLuNetSkirt": netter_skirt, "NpcLuCradle": cradle, "NpcLuCradleSkirt": cradle_robe, "NpcLuSalt": salter, "NpcLuSaltApron": salter_apron}


ITEMS |= {"NpcLuShoe": _soiled(shoe, reach=0.42), "NpcLuWoolCuff": _soiled(_sleeve("Cloth#7B6E5E~s1.8", "Cloth#5C5146~s1.8", BLUE_DARK), reach=0.2), "NpcLuPaleCuff": _soiled(_sleeve("Cloth#C9C0AE~s1.8", "Cloth#A2988A~s1.8", "Cloth#6E7276~s1.8"), reach=0.24), "NpcLuGreenCuff": _soiled(_sleeve("Cloth#6C7548~s1.8", "Cloth#4C5434~s1.8", "Cloth#8C7A40~s1.6"), reach=0.24),
          "NpcLuWrapCuff": _soiled(wrap_cuff, reach=0.2), "NpcLuMitten": mitten, "NpcLuShin": _soiled(shin_wrap, reach=0.5), "NpcLuGaiterShin": _soiled(gaiter, reach=0.6, seed=12), "NpcLuRoadCloak": _soiled(_short_cloak("Cloth#66707A~s1.8", "Cloth#454D56~s1.8", "Cloth#7B6E5E~s1.8"), reach=0.3), "NpcLuSeaCloak": _soiled(_short_cloak("Cloth#4E6A6A~s1.8", "Cloth#33494B~s1.8", "Cloth#8A8166~s1.8"), LIME_DUST, "Cloth#8A8166~s1.8", 0.2)}
for _name in ("NpcLuFlameSkirt", "NpcLuNailApron", "NpcLuNailScarf"):  # the forges
    ITEMS[_name] = _soiled(ITEMS[_name], SOOT, SOOT, 0.3, 5, 0.42)
for _name in ("NpcLuNoonSkirt", "NpcLuBellSkirt", "NpcLuBedsApron", "NpcLuTallySkirt", "NpcLuHealSkirt", "NpcLuGroomBelt", "NpcLuCutApron", "NpcLuWidowSkirt", "NpcLuLineSkirt", "NpcLuNetSkirt", "NpcLuCradleSkirt", "NpcLuKitchenApron"):
    ITEMS[_name] = _soiled(ITEMS[_name], seed=len(_name), reach=0.62)
ITEMS["NpcLuBell"] = _soiled(ITEMS["NpcLuBell"], MUD, "Cloth#8E8371~s1.6", 0.3, 9, 0.2)


# --------------------------------------------------------------------------
# What they hold and work on
# --------------------------------------------------------------------------
def reservoir():
    """A vessel the clerics pray into: iron straps over dull glass, shut and unlit until the shift is done. (0, 0, 0) = where the hands lie, on its shoulders."""
    body = S.turned("Vessel", "Bone", [(0, 0.3), (0.2, 0.28), (0.24, 0.16), (0.5, 0.02), (0.6, -0.3), (0.58, -0.8), (0.42, -1.1), (0, -1.12)], 14, fine_family="Bone#5F6468~r0.9~h0.4")
    straps = [S.bar(f"Strap{k}", "Iron", [(0.24 * c, 0.24 * s, 0.17), (0.53 * c, 0.53 * s, 0.02), (0.63 * c, 0.63 * s, -0.3), (0.61 * c, 0.61 * s, -0.8), (0.44 * c, 0.44 * s, -1.12)], [(0.05, 0.02)] * 5, side=(-s, c, 0), square=5, fine_family="Bone#A3A7AA~r0.6~h0.2") for k in range(6) for c, s in [(np.cos(k * np.pi / 3), np.sin(k * np.pi / 3))]]
    rings = [S.loop(f"Hoop{k}", "Iron", lambda u, z=z, r=r: (r * np.sin(2 * np.pi * u), r * np.cos(2 * np.pi * u), z + 0 * u), (0.06, 0.025), 18, 4, side=(0, 0, 1), square=4, families=[IRON]) for k, (z, r) in enumerate(((-0.34, 0.635), (-0.78, 0.62)))]
    stand = [S.turned("Foot", "Bone", [(0, 0.3), (0.62, 0.3), (0.66, 0.2), (0.5, 0), (0.5, -0.9), (0.74, -1.02), (0.74, -1.2), (0, -1.2)], 10, at=(0, 0, -1.4), fine_family="Bone#C9C4B8~r1.4~h0.4")]
    return _prop([body, straps, rings, stand])


def bell_rope():
    """The end of the rope that hangs down the tower, with its woollen sally. (0, 0, 0) = between the hands."""
    rope = _rod("Rope", (0, 0, 4.2), (0, 0, -1.4), 0.055, ROPE, "Cloth", 6)
    stripe = lambda u, v: (np.sin(2 * np.pi * (v * 2 + 5 * u)) > 0).astype(int)
    sally = S.skin("Sally", "Cloth", lambda u, v: (np.interp(u, (0, 0.1, 0.9, 1), (0.06, 0.15, 0.15, 0.06)) * np.sin(2 * np.pi * v) * -1, np.interp(u, (0, 0.1, 0.9, 1), (0.06, 0.15, 0.15, 0.06)) * np.cos(2 * np.pi * v), 0.95 - 1.9 * u), (0, 0.1, 0.9, 1), np.linspace(0, 1, 9), 0.0, lambda u, v: 0.02 * S.noise(v * 60, u * 60, 1.0, 3), [WHITE, "Cloth#8C94A0~s2"], stripe, fine=(200, 90))
    tail = S.loop("Tail", "Cloth", lambda u: (0.16 * np.sin(2 * np.pi * u), 0 * u, -1.55 + 0.22 * np.cos(2 * np.pi * u)), (0.045, 0.045), 12, 5, families=[ROPE])
    return _prop([rope, sally, tail])


def blankets():
    """Four blankets, folded while they were still warm, a pillow on top."""
    fold = lambda k: S.bar(f"Fold{k}", "Cloth", [(-0.86, 0, -0.3 + 0.22 * k), (0.86, 0.0, -0.3 + 0.22 * k)], [(0.52, 0.1)] * 2, side=(0, 1, 0), segs=8, square=5, fine_family=(WHITE_DARK, "Cloth#9AA0A6~s2", WHITE, "Cloth#B5A88E~s2")[k])
    stripe = [S.bar(f"Stripe{k}{s}", "Cloth", [(0.62 * s, -0.53, -0.3 + 0.22 * k), (0.62 * s, 0.53, -0.3 + 0.22 * k)], [(0.05, 0.105)] * 2, side=(1, 0, 0), square=8, fine_family=SLATE_DARK) for k in (0, 2) for s in (-1, 1)]
    pillow = S.turned("Pillow", "Cloth", [(0, 0.15), (0.4, 0.13), (0.62, 0), (0.4, -0.13), (0, -0.15)], 12, squash=0.7, at=(0, 0, 0.6), fine_family=WHITE)
    return _prop([[fold(k) for k in range(4)], stripe, pillow])


def ember_pot():
    """The pot that takes a coal from the First Flame to every forge in the morning: lidded, sooty, carried by its bail."""
    pot = S.turned("Pot", "Iron", [(0, -0.35), (0.3, -0.35), (0.34, -0.28), (0.47, -0.02), (0.44, 0.24), (0.5, 0.3), (0.42, 0.34), (0.2, 0.46), (0.07, 0.49), (0.08, 0.6), (0, 0.62)], 14, at=(0, 0, -1.25), fine_family=IRON_DARK)
    bail = S.bar("Bail", "Iron", [(0.48, 0, -1.0), (0.46, 0, -0.45), (0.2, 0, -0.06), (0, 0, 0), (-0.2, 0, -0.06), (-0.46, 0, -0.45), (-0.48, 0, -1.0)], [(0.03, 0.03)] * 7, segs=5, square=2, fine_family=IRON)
    grip = _rod("Grip", (-0.2, 0, 0.0), (0.2, 0, 0.0), 0.07, WOOD_DARK, segs=7)
    legs = [_rod(f"Leg{k}", (0.26 * np.cos(a), 0.26 * np.sin(a), -1.55), (0.36 * np.cos(a), 0.36 * np.sin(a), -1.78), 0.04, IRON_DARK, "Iron", 5) for k, a in enumerate((0.5, 2.6, 4.7))]
    return _prop([pot, bail, grip, legs])


def anvil():
    """A small anvil on a block, a nail half made. Its face = (0, 0, 0)."""
    top = S.bar("Anvil", "Iron", [(-1.0, 0, -0.1), (-0.5, 0, -0.12), (0.62, 0, -0.14)], [(0.03, 0.05), (0.24, 0.12), (0.26, 0.14)], side=(0, 1, 0), square=5, fine_family=IRON)
    neck = S.bar("Neck", "Iron", [(0.1, 0, -0.2), (0.1, 0, -0.42), (0.1, 0, -0.62)], [(0.34, 0.2), (0.2, 0.15), (0.42, 0.28)], side=(1, 0, 0), square=5, fine_family=IRON_DARK)
    block = S.turned("Block", "Timber", [(0, 0), (0.62, 0), (0.64, -0.08), (0.66, -1.9), (0, -1.9)], 12, at=(0.1, 0, -0.62), fine_family="Cloth#7A5A3A~s0.9")
    hoop = S.loop("Hoop", "Iron", lambda u: (0.1 + 0.67 * np.sin(2 * np.pi * u), 0.67 * np.cos(2 * np.pi * u), -0.84 + 0 * u), (0.07, 0.03), 16, 4, side=(0, 0, 1), square=4, families=[IRON])
    nail = _rod("Nail", (-0.1, -0.05, 0.03), (0.5, 0.1, 0.03), 0.035, "Bone#C0673A~r0.7~h0.2", "Iron", 4)
    return _prop([top, neck, block, hoop, nail])


def wheel_parts(r: float = 1.45) -> list:
    """A wagon wheel standing in front of whoever trues it: its hub (0, 0, 0), its face to -y."""
    rim = S.loop("Rim", "Timber", lambda u: (r * np.sin(2 * np.pi * u), 0 * u, r * np.cos(2 * np.pi * u)), (0.13, 0.12), 26, 4, square=6, families=[WOOD, WOOD_DARK], region=lambda u, v: (np.abs((u * 6) % 1 - 0.5) > 0.485).astype(int))
    tyre = S.loop("Tyre", "Iron", lambda u: ((r + 0.14) * np.sin(2 * np.pi * u), 0 * u, (r + 0.14) * np.cos(2 * np.pi * u)), (0.15, 0.035), 26, 4, square=6, families=[IRON])
    spokes = [S.bar(f"Spoke{k}", "Timber", [(0.2 * s, 0, 0.2 * c), (0.8 * s, 0, 0.8 * c), ((r - 0.08) * s, 0, (r - 0.08) * c)], [(0.08, 0.07), (0.06, 0.055), (0.075, 0.06)], side=(0, 1, 0), square=3, fine_family="Cloth#C49A66~s0.9" if k == 7 else WOOD) for k in range(12) for s, c in [(np.sin(k * np.pi / 6), np.cos(k * np.pi / 6))]]
    hub = S.turned("Hub", "Timber", [(0, 0.34), (0.16, 0.34), (0.2, 0.2), (0.3, 0.12), (0.3, -0.12), (0.2, -0.2), (0.16, -0.34), (0, -0.34)], 12, rot=(90, 0, 0), fine_family=WOOD_DARK)
    return [rim, tyre, spokes, hub]


def wheel():
    return _prop(wheel_parts())


def halter_hay():
    """An armful of hay, tied once."""
    parts = [S.bar(f"Hay{k}", "Cloth", [(-0.95 + 0.06 * (k % 3), 0.26 * np.cos(2.4 * k), 0.24 * np.sin(2.4 * k) - 0.08), (0, 0.19 * np.cos(2.4 * k), 0.17 * np.sin(2.4 * k)), (0.98 - 0.05 * (k % 4), 0.3 * np.cos(2.4 * k + 0.4), 0.26 * np.sin(2.4 * k + 0.4) - 0.1)], [(0.1, 0.09), (0.13, 0.12), (0.07, 0.06)], segs=5, square=2, fine_family=(STRAW, "Cloth#A9A458~s1.4", "Cloth#C0AC62~s1.3")[k % 3]) for k in range(12)]
    return _prop([parts, S.loop("Tie", "Cloth", lambda u: (0 * u, 0.35 * np.sin(2 * np.pi * u), 0.33 * np.cos(2 * np.pi * u)), (0.05, 0.03), 12, 4, side=(1, 0, 0), families=[GREEN_DARK])])


def mortar():
    """A stone mortar with its pestle in it. (0, 0, 0) = the bowl's middle."""
    bowl = S.turned("Bowl", "Bone", [(0, -0.3), (0.26, -0.3), (0.28, -0.22), (0.42, 0.02), (0.46, 0.24), (0.38, 0.25), (0.3, 0.02), (0, -0.08)], 12, fine_family="Bone#A8A698~r1.4~h0.5")
    return _prop([bowl, S.turned("Leaf", "Cloth", [(0, 0.05), (0.3, 0.03), (0.32, 0)], 9, at=(0, 0, 0.08), fine_family=GREEN_PALE)])


def pestle():
    return _prop([S.bar("Pestle", "Bone", [(0, 0, 0.3), (0, 0, 0), (0, 0, -0.52)], [(0.06, 0.06), (0.055, 0.055), (0.1, 0.1)], segs=7, square=2, fine_family="Bone#BDBBAE~r1.4~h0.4")])


def name_slab():
    """One slab of the wall of names on its easel, the last line not begun. (0, 0, 0) = where the chisel stands, on its face; the face looks to +y, towards the cutter."""
    def cut(u, v):
        row, x = np.floor(u * 9), v * 20
        long_ = 0.42 + 0.4 * S.noise(row * 3.1 + 0.5, 0 * v + 2, 1.0, 4)
        wedge = np.abs(((x + 0.31 * row) % 1) - 0.5) < 0.1 + 0.26 * np.abs(((u * 9) % 1) - 0.3) * ((np.floor(x + 0.31 * row) * 7 + row) % 3 == 0)
        return wedge & (np.abs((u * 9) % 1 - 0.5) < 0.27) & (row > 0) & (row < 6) & (v > 0.1) & (v < 0.1 + long_) & (np.floor(x + 0.31 * row) % 6 != 4)
    def face(s):
        return S.skin(f"Face{s}", "Bone", lambda u, v: (s * -(v - 0.5) * 2.0, s * 0.09 + 0 * u, 0.95 - 1.75 * u), (0, 1), (0, 1), 0.0, lambda u, v: -0.02 * cut(u, v), [SLATE, SLATE_CUT, SLATE_DARK], lambda u, v: np.where(cut(u, v), 1, (S.noise(v * 7, u * 14, 1.0, 3) > 0.95).astype(int) * 2), fine=(260, 300))
    slab = _box("Slab", "Bone", (1.98, 0.08, 1.73), (0, 0, 0.075), SLATE_DARK)
    legs = [_rod(f"Leg{k}", (x, y0, z0), (x * 1.12, y1, -2.5), 0.075, WOOD_DARK, segs=6) for k, (x, y0, z0, y1) in enumerate(((-0.8, 0.0, 0.2, 0.25), (0.8, 0.0, 0.2, 0.25), (0.0, -0.1, 0.7, -1.0)))]
    return _prop([_moved([slab, face(1), face(-1), _box("Ledge", "Timber", (2.3, 0.34, 0.12), (0, 0.06, -0.85), WOOD_DARK)], (0, -0.12, 0), (0, 0, 0)), legs])


def chisel():
    return _prop([_rod("Handle", (0, 0, 0.3), (0, 0, -0.1), 0.06, WOOD, segs=6), S.bar("Blade", "Iron", [(0, 0, -0.1), (0, 0, -0.62)], [(0.035, 0.03), (0.05, 0.01)], side=(1, 0, 0), square=8, fine_family=SILVER)])


def long_chisel():
    """A letter-cutter's chisel, iron from end to end with a leather grip. It points along -z and shows on both sides of the fist."""
    return _prop([_rod("Head", (0, 0, 1.02), (0, 0, 0.86), 0.1, IRON, "Iron", 7), _rod("Shank", (0, 0, 0.9), (0, 0, -0.95), 0.062, IRON, "Iron", 6), _rod("Grip", (0, 0, 0.42), (0, 0, -0.42), 0.085, HIDE, "Leather", 7), S.bar("Blade", "Iron", [(0, 0, -0.9), (0, 0, -1.15), (0, 0, -1.42)], [(0.06, 0.05), (0.13, 0.035), (0.15, 0.008)], side=(1, 0, 0), square=8, fine_family=SILVER)])


def stone_mallet():
    """A stone-cutter's round mallet, dented all the way round. The head is at +z, the hand at (0, 0, 0)."""
    return _prop([_rod("Handle", (0, 0, -0.78), (0, 0, 0.8), 0.075, WOOD, segs=7), S.turned("Mallet", "Timber", [(0, 1.5), (0.27, 1.48), (0.34, 1.36), (0.27, 0.84), (0.2, 0.74), (0, 0.74)], 12, fine_family="Cloth#8A6A46~s1"), S.loop("Hoop", "Iron", lambda u: (0.3 * np.sin(2 * np.pi * u), 0.3 * np.cos(2 * np.pi * u), 0.93 + 0 * u), (0.035, 0.02), 12, 4, side=(0, 0, 1), families=[IRON_DARK])])


def long_brush():
    """A sign-painter's brush with a long handle, pale at the tip."""
    return _prop([_rod("Stick", (0, 0, 1.15), (0, 0, -0.75), 0.05, WOOD, segs=6), S.turned("Ferrule", "Iron", [(0.055, 0.12), (0.085, 0.08), (0.085, -0.1), (0.07, -0.12)], 8, at=(0, 0, -0.76), fine_family=SILVER), S.turned("Hair", "Cloth", [(0.08, 0.16), (0.12, 0), (0.07, -0.2), (0, -0.36)], 8, at=(0, 0, -1.0), fine_family=SLATE_CUT)])


def paint_cup():
    """A small cup of pale paint."""
    return _prop([S.turned("Cup", "Bone", [(0, -0.2), (0.18, -0.2), (0.24, 0.14), (0.2, 0.15), (0.17, 0.06), (0, 0.06)], 10, fine_family="Bone#8A6A54~r1~h0.3"), S.turned("Paint", "Bone", [(0, 0.09), (0.19, 0.08), (0.19, 0.05)], 9, fine_family=SLATE_CUT)])


def brush():
    return _prop([_rod("Stick", (0, 0, 0.45), (0, 0, -0.25), 0.03, WOOD, segs=5), S.turned("Hair", "Cloth", [(0.03, 0.08), (0.05, 0), (0, -0.16)], 6, at=(0, 0, -0.32), fine_family=SLATE_CUT)])


def petition():
    """A big shell with seawater in it: this coin and this fish; the name is said, not written."""
    rib = lambda v: np.sin(v * 2 * np.pi * 14)
    shell = S.skin("Shell", "Bone", lambda u, v: (0.78 * u * np.sin(2 * np.pi * v) * -(1 + 0.03 * rib(v) * u), 0.6 * u * np.cos(2 * np.pi * v) * (1 + 0.03 * rib(v) * u), -0.24 + 0.36 * np.maximum(u, 0) ** 2.2), (0, 0.4, 0.75, 1), np.linspace(0, 1, 25), 0.05, lambda u, v: 0.02 * rib(v) * u, ["Bone#E6D9C6~r0.6~h0.3", "Bone#CFA595~r0.6~h0.3"], lambda u, v: (rib(v) < -0.5).astype(int), fine=(120, 420))
    water = S.turned("Water", "Bone", [(0, 0.012), (0.6, 0.01), (0.62, 0)], 14, squash=0.77, at=(0, 0, -0.02), fine_family="Bone#6FA6A4~r0.2~h0.1")
    coin = S.turned("Coin", "Bone", [(0, 0.02), (0.12, 0.02), (0.12, -0.02), (0, -0.02)], 10, at=(0.32, -0.16, 0.04), rot=(8, 6, 0), fine_family="Bone#A86A48~r0.6~h0.2")
    return _prop([shell, water, coin, _fish(1, (-0.08, 0.06, 0.08), 24, 0, 90, 0.8)])


def fish_pole():
    """Five split fish drying on a pole, tails up. (0, 0, 0) = the pole's middle; it lies along x."""
    pole = _rod("Pole", (-2.1, 0, 0), (2.1, 0, 0), 0.07, WOOD, segs=6)
    dry = []
    for k in range(5):
        x = -0.72 + 0.36 * k
        dry += [S.bar(f"Body{k}", "Bone", [(x, 0, -0.12), (x, 0, -0.34), (x, 0.02, -0.8), (x, 0.02, -1.22 - 0.06 * (k % 2))], [(0.05, 0.03), (0.09, 0.04), (0.17, 0.05), (0.08, 0.04)], side=(1, 0, 0), segs=6, square=3, fine_family=("Bone#D8CBB0~r0.8~h0.5", "Bone#C7B797~r0.8~h0.5", "Bone#DDD5C2~r0.8~h0.5")[k % 3]),
                S.bar(f"Rib{k}", "Bone", [(x, -0.05, -0.36), (x, -0.045, -1.1)], [(0.05, 0.012), (0.03, 0.012)], side=(1, 0, 0), square=4, fine_family="Bone#A88768~r1~h0.5"),
                [S.bar(f"Fin{k}{s}", "Bone", [(x, 0, -0.16), (x + 0.12 * s, 0, 0.1)], [(0.04, 0.02), (0.08, 0.012)], side=(1, 0, 0), square=4, fine_family="Bone#9A917E~r0.8~h0.4") for s in (-1, 1)],
                S.loop(f"Loop{k}", "Cloth", lambda u, x=x: (x + 0 * u, 0.1 * np.sin(2 * np.pi * u), -0.03 + 0.12 * np.cos(2 * np.pi * u)), (0.03, 0.02), 9, 4, side=(1, 0, 0), families=[ROPE])]
    return _prop([pole, dry])


PROPS = {"PropReservoir": reservoir, "PropBellRope": bell_rope, "PropBlankets": blankets, "PropEmberPot": ember_pot, "PropAnvil": anvil, "PropWheel": wheel, "PropHay": halter_hay, "PropMortar": mortar, "PropPestle": pestle,
         "PropNameSlab": name_slab, "PropChisel": chisel, "PropLongChisel": long_chisel, "PropStoneMallet": stone_mallet, "PropLongBrush": long_brush, "PropPaintCup": paint_cup, "PropPaintBrush": brush, "PropPetition": petition, "PropFishPole": fish_pole}
UNIT_OF = {n: "Head" if n.endswith(("Cap", "Scarf", "Hat")) else "LowerTorso" if n.endswith(("Apron", "Belt", "Skirt")) else "LowerArm" if n.endswith("Cuff") else "Hand" if n.endswith("Mitten") else "LowerLeg" if n.endswith("Shin") else "Foot" if n.endswith("Shoe") else "UpperArm" if n.endswith("Band") else "UpperTorso" for n in ITEMS}
ITEMS |= PROPS
MAP_SIZE = {name: 256 if name in PROPS or name.endswith(("Band", "Cuff", "Mitten", "Shin", "Shoe")) else 512 for name in ITEMS}
S.CAGE_OF.update({n: 0.09 if u == "LowerTorso" else 0.05 for n, u in UNIT_OF.items()})
