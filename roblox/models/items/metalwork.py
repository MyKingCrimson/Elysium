"""How each metal is worked on a weapon: its surface and its small set of shared fittings.

Purpose: one weapon shape, many smiths. The outline, reach and grip never
change; a metal brings its own surface (beaten, plated, knapped) and swaps the
pommel, guard centre, pole collar and shield boss. Baked in, so a metal version
needs no tint mesh and no extra parts. The crafts follow the owner's document
"Forged armour: smithing identity per metal".
Dependencies: sculpt.py, weapon_kit.py, numpy.
Public API: CRAFTS, work(builder, metal), current(), surface(), pommel(), guard_centre(), collar(), boss(), trim().
"""
from __future__ import annotations

import json
import math

import numpy as np

import sculpt as S

_metal: str | None = None

# Each craft names what replaces the neutral families of weapon_kit.py.
CRAFTS = {
    # beaten cold from sheet: round dimples, rolled edges, verdigris in the recesses only
    "Copper": dict(body="Steel#E09468~r0.85~h0.1", edge="Steel#FFC8A2~r0.55~w0~h0", sunk="Steel#6E9C88~r1.5~h0.1", ink="Steel#5C8C7A~r1.6~w0~h0",
                   temper="Steel#E8A47C~r0.7~w0~h0", fitting="Steel#C07E56~r0.9~h0.1", light="Copper", bind="Leather#7A5F50"),
    # plated, tempered, polished: a crisp keel, straight scratches, bright and clean
    "Steel": dict(body="Steel#AAB2BC~r0.6~h0", edge="Steel#FFFFFF~r0.5~w0~h0", sunk="Steel#B4BAC4~r0.7~h0", ink="Steel#4A4E58~r1~w0~h0",
                  temper="Steel#C4CCD8~r0.75~w0~h0", fitting="Steel#C8CED8~r0.6~h0", light="Steel", bind="Leather#4A4240"),
    # glass, never forged: flakes struck off both edges, held by cord in dark iron
    "Obsidian": dict(body="Obsidian#D8D0F0~r0.45~h0~s0.2", edge="Obsidian#FFFFFF~r1.6~h0~s0.2", sunk="Obsidian#C8C0E0~r0.7~h0~s0.2", ink="Leather#8A7860~r1",
                     temper="Obsidian#C8C0E0~r0.7~h0~s0.2", fitting="Steel#76706A~r1.1~h0.2", light="Obsidian", bind="Cloth#8A7658"),
}
RIPPLE = "Vellum#3A3744~r0.45~w0~h0"  # the pale edge of a struck flake


def current() -> str | None:
    return _metal


def _swap(text: str, craft: dict) -> str:
    import weapon_kit as K
    exact = {K.BODY: "body", K.EDGE: "edge", K.SUNK: "sunk", K.INK: "ink", K.TEMPER: "temper", K.IRON: "fitting"}
    if text in exact:
        return craft[exact[text]]
    return craft["body"] if text.startswith("Metal") else text


def work(builder, metal: str):
    """The same weapon as one metal's smith would make it."""
    def built():
        global _metal
        _metal = metal
        try:
            parts = S._flat(builder())
        finally:
            _metal = None
        craft = CRAFTS[metal]
        for obj in parts:
            was = json.loads(obj["families"])
            now = [_swap(f, craft) for f in was]
            if obj["layer"] == "lo":  # one untinted mesh: the metal is in the maps
                now = [craft["light"] if f.startswith("Metal") else f for f in was]
            elif metal == "Copper" and was != now and not obj.get("worked"):
                _dent(obj)
            obj["families"] = json.dumps(now)
        return parts
    built.__doc__ = builder.__doc__
    return built


def _cells(x, z, size: float, seed: int = 3):
    """Distance to the nearest hammer blow, over the blow's radius (0 centre .. 1 rim)."""
    grid = np.random.default_rng(seed).random((64, 64, 2)) * 0.55 + 0.22
    x, z = np.asarray(x) / size + 40, np.asarray(z) / size + 40
    i, j = np.floor(x).astype(int), np.floor(z).astype(int)
    best = np.full(np.broadcast(x, z).shape, 9.0)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            g = grid[(i + a) % 64, (j + b) % 64]
            best = np.minimum(best, np.hypot(x - i - a - g[..., 0], z - j - b - g[..., 1]))
    return np.clip(best / 0.62, 0, 1)


def _dent(obj, size: float = 0.1, depth: float = 0.008) -> None:
    """Hammer dimples on a fine mesh that has no surface function of its own."""
    mesh = obj.data
    co, no = np.empty(len(mesh.vertices) * 3), np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", co)
    mesh.vertices.foreach_get("normal", no)
    co, no = co.reshape(-1, 3), no.reshape(-1, 3)
    away = _cells(co[:, 0] + 0.7 * co[:, 1], co[:, 2] + 0.7 * co[:, 1], size)
    mesh.vertices.foreach_set("co", (co - no * (depth * (1 - away ** 2))[:, None]).ravel())
    mesh.update()


def _blows(x, z):
    """0..1 depth of overlapping hammer blows of two sizes, in no rows."""
    x, z = np.asarray(x), np.asarray(z)
    wx, wz = x + 0.09 * (S.noise(x, z, 5, 21) - 0.5), z + 0.13 * (S.noise(x, z, 4, 22) - 0.5)
    turn = 0.87 * wx + 0.5 * wz, 0.87 * wz - 0.5 * wx
    large, small = 1 - _cells(*turn, 0.19, 5) ** 2, 1 - _cells(wx + 0.4 * wz, wz - 0.4 * wx, 0.085, 6) ** 2
    here = S.noise(x, z, 6, 23)
    return np.maximum(large * np.clip(0.4 + here, 0, 1), 0.55 * small * (here < 0.5))


def surface(x, z, along, near, half, full, thick: float, pitch: float = 0.21):
    """(height change, extra region) of a blade's face. x, z in studs; along =
    distance up the edge, near = distance in from it, half = the reach of a
    flake; full = the plain half thickness there; pitch = length of one obsidian chip. Region: 0 none, 5 = ripple."""
    none = np.zeros(np.shape(x), int)
    if _metal == "Copper":
        return -np.minimum(0.0045, 0.2 * full) * _blows(x, z) * np.clip(near / 0.05 - 0.6, 0, 1), none
    if _metal == "Steel":
        return 0.0012 * (S.noise(np.asarray(x) * 14, np.asarray(z) * 0.5, 5, 9) - 0.5), none
    if _metal == "Obsidian":
        large = pitch > 0.35  # a sword is struck in a few big calm chips, an axe bit in many
        k = (along - (1.3 if large else 0.7) * near) / pitch + (0.16 * np.sin(along * 2.3 + 1) if large else 0.25 * np.sin(along * 5.1) + 0.12 * np.sin(along * 13.7))
        cell = np.floor(k)
        off = (k - cell - 0.5) * 2  # -1..1 across one flake
        reach = half * (0.8 + 0.35 * np.modf(np.abs(np.sin(cell * 12.9898) * 43758.5))[0])
        deep = np.clip(near / np.maximum(reach, 1e-4), 0, 1)
        if large:  # deepest near the edge where the blow fell, a crisp ridge between chips
            scoop = 1.5 * (1 - np.abs(off) ** 2.6) * np.sin(math.pi * (0.22 + 0.78 * deep))
        else:
            scoop = (1 - off ** 2) * np.sin(math.pi * deep ** 0.6)
        ring = np.hypot(off * pitch / 2, near)  # rings spread from where the blow fell
        wave = np.sin(ring * 95 + cell * 2)
        height = -0.42 * full * scoop + 0.0016 * wave * (deep < 0.95) * (0.0 if large else 1.0)
        pale = (wave > 0.9) & (deep < 0.75) & (off ** 2 < 0.7) & (not large)
        return height, np.where(pale, 5, 0)
    return 0.0, none


# --------------------------------------------------------------------------
# Fittings. Each returns light and fine parts, or `plain` when no metal is set.
# --------------------------------------------------------------------------
def _iron():
    import weapon_kit as K
    return K.IRON, K.BODY


def _facet(name: str, family: str, profile, segs: int, squash: float = 1.0, at=(0, 0, 0), rot=(0, 0, 0)) -> list:
    """Cut or knapped: as flat-sided in the fine mesh as in the light one."""
    return [S.forge.place(S._tag(S.lathe(name, family, profile, segs, squash), layer), at, rot) for layer in ("lo", "hi")]


def _wrap(name: str, z0: float, z1: float, radius: float, squash: float = 1.0, turns: float = 0.035) -> list:
    """Cord lashed round a joint."""
    cord = CRAFTS["Obsidian"]["bind"]
    shape = lambda a, z: radius * (1 + 0.12 * np.sin(math.pi * np.clip((z - z0) / (z1 - z0), 0, 1)))
    return S.tube(name, "Cloth", shape, (z0, (z0 + z1) / 2, z1), 7, squash, lambda a, z: shape(a, z) - 0.004 + 0.011 * np.abs(np.sin(math.pi * (z / turns + a / 6.283))), [cord, "Cloth#5A4A36"],
                  lambda a, z: (np.abs(np.sin(math.pi * (z / turns + a / 6.283))) < 0.3).astype(int), fine=(80, 48))


def pommel(top: float, size: float, plain):
    """Hangs from z = top. Copper: a beaten disc; Steel: an eight-sided plummet; Obsidian: a caged shard."""
    iron, body = _iron()
    if _metal == "Copper":
        r = size * 1.3
        half = [(0, 0.025), (0.55 * r, 0.035), (0.8 * r, 0.05), (0.86 * r, 0.075), (0.95 * r, 0.075), (r, 0.045)]
        return S.turned("Pommel", "Metal", [(0, -0.05), (0.88 * r, -0.07), (r, -0.03), (r, 0.03), (0.88 * r, 0.07), (0, 0.05)], 14, at=(0, 0, top - r * 0.95), rot=(90, 0, 0), fine_family=body,
                        fine_profile=[(a, -b) for a, b in half] + [(a, b) for a, b in reversed(half)])
    if _metal == "Steel":
        cut = [(0, -2.15), (0.4, -2.1), (1.05, -1.25), (1.05, -1.05), (0.55, -0.3), (0.62, -0.2), (0.62, 0.0), (0, 0.1)]
        return _facet("Pommel", body, [(a * size, top + b * size) for a, b in cut], 8)
    if _metal == "Obsidian":
        shard = _facet("Pommel", "Obsidian", [(0, top - 2.5 * size), (0.62 * size, top - 1.75 * size), (0.98 * size, top - 1.0 * size), (0.6 * size, top - 0.2 * size), (0, top)], 6, 0.8)
        return [shard, _wrap("Lashing", top - 0.62 * size, top + 0.12 * size, 0.82 * size, 0.85)]
    return plain


def guard_centre(z: float, size: float) -> list:
    """What sits where blade and guard cross, seen from both faces."""
    iron, body = _iron()
    turn = dict(at=(0, 0, z), rot=(90, 0, 0))
    if _metal == "Copper":
        r = size
        return S.turned("Centre", "Metal", [(0, -0.12), (0.8 * r, -0.1), (r, -0.07), (r, 0.07), (0.8 * r, 0.1), (0, 0.12)], 12, fine_family=body,
                        fine_profile=[(0, -0.13), (0.3 * r, -0.12), (0.7 * r, -0.085), (0.78 * r, -0.105), (0.92 * r, -0.105), (r, -0.07), (r, 0.07), (0.92 * r, 0.105), (0.78 * r, 0.105), (0.7 * r, 0.085), (0.3 * r, 0.12), (0, 0.13)], **turn)
    if _metal == "Steel":  # a keeled lozenge
        return _facet("Centre", body, [(0, -0.15), (1.25 * size, -0.06), (1.25 * size, 0.06), (0, 0.15)], 4, at=(0, 0, z), rot=(90, 45, 0))
    if _metal == "Obsidian":
        tile = _facet("Centre", "Obsidian", [(0, -0.14), (0.55 * size, -0.125), (size, -0.07), (size, 0.07), (0.55 * size, 0.125), (0, 0.14)], 7, 1.15, **turn)
        lace = [S.detail(S.forge.sweep(f"Lace{i}", CRAFTS["Obsidian"]["bind"], [(math.cos(a) * 0.016, math.sin(a) * 0.016) for a in np.linspace(0, 6.28, 8, endpoint=False)],
                                       [(-w * size, y * 0.085, z - size), (0, y * 0.145, z), (w * size, y * 0.085, z + size)], side=(0, 1, 0))) for i, (w, y) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1)))]
        return [tile, lace]
    return []


def collar(z0: float, z1: float, radius: float, squash: float = 1.0) -> list:
    """The band that joins a head to its pole."""
    iron, body = _iron()
    mid, r = (z0 + z1) / 2, radius
    if _metal == "Copper":  # two rolled rings
        ring = lambda z: [(r, z - 0.05), (r * 1.3, z - 0.025), (r * 1.3, z + 0.025), (r, z + 0.05)]
        return [S.turned(f"Collar{i}", "Metal", ring(z), 8, squash, fine_family=body) for i, z in enumerate((z0 + 0.05, z1 - 0.05))]
    if _metal == "Steel":  # an eight-sided sleeve of three sliding lames
        step = (z1 - z0) / 3
        cut = [p for i in range(3) for p in ((r * (1.12 + 0.1 * i), z0 + step * i), (r * (1.22 + 0.1 * i), z0 + step * (i + 0.92)))]
        return _facet("Collar", body, cut, 8, squash)
    if _metal == "Obsidian":
        return _wrap("Collar", z0 - 0.08, z1, r * 1.2, squash)
    return []


def boss(plain):
    """A shield's centre, in front of a hand's space at y < -0.09."""
    iron, body = _iron()
    turn = dict(at=(0, -0.09, 0), rot=(90, 0, 0))
    if _metal == "Copper":  # one wide raised bowl, two rolled rings
        return S.turned("Boss", "Metal", [(0, 0.2), (0.16, 0.175), (0.3, 0.09), (0.42, 0.035), (0.42, 0.0)], 16, fine_family=body,
                        fine_profile=[(0, 0.215), (0.06, 0.205), (0.075, 0.18), (0.16, 0.17), (0.175, 0.19), (0.2, 0.18), (0.205, 0.15), (0.3, 0.085), (0.37, 0.03), (0.38, 0.055), (0.415, 0.05), (0.425, 0.0)], **turn)
    if _metal == "Steel":  # eight plates meeting on keels, drawn to a point
        return _facet("Boss", body, [(0, 0.42), (0.03, 0.38), (0.1, 0.27), (0.26, 0.1), (0.27, 0.025), (0.38, 0.02), (0.38, 0.0)], 8, **turn)
    if _metal == "Obsidian":  # a single great flake in an iron hoop
        glass = _facet("Boss", "Obsidian", [(0, 0.23), (0.09, 0.215), (0.2, 0.13), (0.27, 0.02), (0.27, 0.0)], 7, at=(0, -0.09, 0), rot=(90, 14, 0))
        hoop = S.turned("Hoop", "Iron", [(0.2, 0.0), (0.245, 0.055), (0.35, 0.045), (0.38, 0.0)], 12, fine_family=iron, **turn)
        return [glass, hoop]
    return plain


def trim(radius: float) -> list:
    """Small work laid on a round shield's board; seen in the maps, never drawn."""
    iron, body = _iron()
    out = []
    ring = lambda count, r, start=0.0: [(r * math.sin(a), r * math.cos(a), a) for a in np.linspace(0, 2 * math.pi, count, endpoint=False) + start]
    y = lambda r: -0.05 - 0.05 * (1 - (r / radius) ** 2)
    if _metal == "Copper":  # beaten discs at the quarters
        for x, z, a in ring(6, 0.8, 0.5):
            disc = S.lathe("Disc", body, [(0, 0.028), (0.09, 0.018), (0.115, 0.02), (0.14, 0.016), (0.145, -0.02), (0, -0.02)], 28)
            out.append(S.detail(S.forge.place(disc, at=(x, y(0.8), z), rot=(90, 0, 0))))
    if _metal == "Steel":  # clamps riveted over the rim
        for x, z, a in ring(8, radius * 0.93):
            clamp = S.forge.sweep("Clamp", body, [(-0.075, -0.02), (0, -0.026), (0.075, -0.02), (0.075, 0.02), (-0.075, 0.02)], [(x * k, y(radius * 0.93) - 0.004, z * k) for k in (0.84, 1.06)], side=(math.cos(a), 0, -math.sin(a)))
            out += [S.detail(clamp), S.stud((x * 0.9, y(radius * 0.86) - 0.022, z * 0.9), 0.024, iron)]
    if _metal == "Obsidian":  # a collar of laced tiles about the boss
        for i, (x, z, a) in enumerate(ring(13, 0.455)):
            tile = S.lathe("Tile", body, [(0, 0.02), (0.06, 0.016), (0.125, 0.004), (0.125, -0.02), (0, -0.02)], 5, squash=0.8)
            out.append(S.detail(S.forge.place(tile, at=(x, y(0.455) - 0.002, z), rot=(90, math.degrees(a), 0))))
    return out
