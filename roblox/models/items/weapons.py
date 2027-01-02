"""Every weapon model of the game, by its model name in ReplicatedStorage.Weapons.

Purpose: one builder per weapon. Each type has its own outline, hilt and craft;
fine work (wraps, engraving, paint, rivets) lives in the baked maps only.
Dependencies: sculpt.py, weapon_kit.py. Hand position, reach and edge side
follow WeaponData (Reach, Butt, Edge = +X), so poses, trails and hits stay as they are.
Public API: ITEMS (name -> builder), WORKSHOP, MAP_SIZE.
"""
from __future__ import annotations

import math

import numpy as np

import metalwork as M
import sculpt as S
import weapon_kit as K
from metal_faces import FACES as PATTERNED, Spot
from weapon_kit import curve, line

WORKSHOP = S  # build.py and pack.py bake these through sculpt.py

# Dyes are plant and mineral (2-textures.md, Cloth): madder, woad, walnut.
MADDER, WOAD, WALNUT, LINEN = "Cloth#8A3A3A", "Cloth#3F5F8A", "Cloth#4A3A2C", "Cloth#D8CFBC"
BLACK = "Leather#4A4240~r0.7"


def dagger():
    """A quillon dagger: leaf blade with a stiff ridge, down-turned quillons, wire grip."""
    return [
        K.blade("Blade", 0.22, 1.17, curve((0, 0.1), (0.12, 0.085), (0.5, 0.115), (0.8, 0.075), (1, 0)), thick=0.045,
                stations=(0, 0.14, 0.35, 0.55, 0.75, 0.9, 1)),
        S.bar("Guard", K.IRON, [(-0.36, 0, 0.1), (-0.27, 0, 0.17), (-0.1, 0, 0.215), (0, 0, 0.225), (0.1, 0, 0.215), (0.27, 0, 0.17), (0.36, 0, 0.1)],
              [(0.06, 0.06), (0.036, 0.034), (0.045, 0.04), (0.07, 0.055), (0.045, 0.04), (0.036, 0.034), (0.06, 0.06)]),
        K.grip("Grip", -0.42, 0.2, curve((-0.42, 0.06), (-0.1, 0.085), (0.2, 0.062)), "wire", [K.WIRE, "Brass#8E7648"], pitch=0.03, depth=0.01, rings=(-0.1,), ring_family=K.IRON),
        M.guard_centre(0.225, 0.085), M.pommel(-0.4, 0.1, K.knob("Pommel", -0.5, 0.115, "acorn", squash=0.8))]


def karambit():
    """A tiger-claw knife: broad at the root, hooked at the point, a ring for the finger."""
    ring = [(0.14 * math.cos(a), 0, -0.5 + 0.14 * math.sin(a)) for a in np.linspace(math.radians(90), math.radians(450), 11)]
    hoop = S.bar("Ring", K.IRON, ring, [(0.045, 0.032)] * 11, square=3)
    claw = K.blade("Blade", 0.16, 0.99, curve((0, 0.09), (0.25, 0.15), (0.6, 0.12), (0.85, 0.055), (1, 0)), curve((0, 0.09), (0.12, 0.08), (0.6, 0.075), (1, 0)),
                   centre=lambda u: 0.05 * np.sin(u * math.pi) - 0.45 * u ** 2.2, thick=0.04, kind="single", temper=0.07,
                   stations=(0, 0.14, 0.3, 0.48, 0.64, 0.78, 0.9, 1))
    grip = K.grip("Grip", -0.37, 0.2, curve((-0.37, 0.07), (-0.2, 0.1), (-0.05, 0.08), (0.08, 0.1), (0.2, 0.085)), "plain", ["Bone#8E7C66~g"], squash=0.62, stations=5, family="Bone")
    rivets = [S.stud((0, y * 0.057, z), 0.03, "Brass", 0 if y < 0 else 180) for y in (-1, 1) for z in (-0.2, 0.07)]
    return [claw, hoop, grip, rivets]


def sword():
    """The knightly arming sword: a long fuller, flared guard, wheel pommel."""
    return [
        K.blade("Blade", 0.3, 3.1, curve((0, 0.185), (0.45, 0.16), (0.8, 0.125), (0.93, 0.078), (1, 0)), kind="flat",
                fuller=(-0.05, 0.68, 0.055, 0), stations=(0, 0.45, 0.8, 0.93, 1)),
        S.bar("Guard", K.IRON, [(-0.64, 0, 0.36), (-0.5, 0, 0.3), (-0.14, 0, 0.27), (0, 0, 0.28), (0.14, 0, 0.27), (0.5, 0, 0.3), (0.64, 0, 0.36)],
              [(0.07, 0.1), (0.055, 0.05), (0.055, 0.055), (0.085, 0.09), (0.055, 0.055), (0.055, 0.05), (0.07, 0.1)]),
        K.grip("Grip", -0.7, 0.25, curve((-0.7, 0.07), (-0.2, 0.1), (0.25, 0.078)), "strap", pitch=0.12, rings=(-0.42, 0.02), ring_family="Leather#5C463A"),
        M.guard_centre(0.28, 0.12), M.pommel(-0.68, 0.14, K.knob("Pommel", -0.85, 0.185, "wheel")),
        [] if M.current() else [S.detail(S.forge.place(S.lathe("Inset", "Brass", [(0, 0.03), (0.068, 0.018), (0.076, -0.03), (0, -0.03)], 20), at=(0, y * 0.068, -0.85), rot=(90, 0, 0 if y < 0 else 180))) for y in (-1, 1)]]


def rapier():
    """A swept hilt: pierced cup, ring, knuckle bow, and a blade like a needle."""
    cup_line = [(0.05, -0.02), (0.17, 0.0), (0.28, 0.09), (0.31, 0.2), (0.285, 0.2), (0.16, 0.05), (0.05, 0.03)]
    cup = S.turned("Cup", "Brass", cup_line, 12, at=(0, 0, 0.12), fine_family=K.BRASS)
    petals = [S.detail(S.forge.place(S.lathe("Petal", "Brass#3A3026~r1.4~w0", [(0, -0.008), (0.032, -0.006), (0.036, 0.0), (0, 0.004)], 14, squash=0.45),
                                     at=(0.27 * math.sin(a), -0.27 * math.cos(a), 0.225), rot=(66, 0, math.degrees(a)))) for a in np.linspace(0, 2 * math.pi, 14, endpoint=False)]
    knuckle = S.bar("Knuckle", "Brass", [(0.29, 0, 0.26), (0.35, 0, 0.06), (0.33, 0, -0.18), (0.2, 0, -0.38), (0.03, 0, -0.45)], [(0.03, 0.026)] * 2 + [(0.045, 0.026)] + [(0.028, 0.024)] * 2, square=2.6, smooth=3)
    quillon = S.bar("Quillon", "Brass", [(-0.52, 0, 0.27), (-0.44, 0, 0.17), (-0.2, 0, 0.12), (0.15, 0, 0.13)], [(0.05, 0.055), (0.026, 0.026), (0.028, 0.028), (0.03, 0.03)], square=2.6, smooth=2)
    return [K.blade("Blade", 0.24, 3.76, curve((0, 0.062), (0.1, 0.058), (0.85, 0.032), (0.97, 0.018), (1, 0)), thick=0.036, edge=0.012, fuller=(0, 0.2, 0.02, 0), stations=(0, 0.5, 0.97, 1), taper=0.25),
            cup, petals, knuckle, quillon,
            K.grip("Grip", -0.41, 0.14, curve((-0.41, 0.056), (-0.1, 0.08), (0.14, 0.06)), "wire", [K.WIRE, K.IRON], pitch=0.028, depth=0.012),
            M.pommel(-0.4, 0.085, K.knob("Pommel", -0.44, 0.1, "acorn", "Brass"))]


def longsword():
    """Two hands, one line: hollow-ground from guard to a stabbing point, a waisted grip half leather, half cord."""
    lower = K.grip("GripLow", -0.88, -0.28, curve((-0.88, 0.06), (-0.5, 0.078), (-0.28, 0.094)), "cord", ["Cloth#4E4034", K.STRAP], pitch=0.035, depth=0.01, stations=3)
    upper = K.grip("GripHigh", -0.28, 0.31, curve((-0.28, 0.1), (0.05, 0.092), (0.31, 0.076)), "strap", pitch=0.13, stations=3, rings=(-0.26,), ring_family=K.STRAP)
    guard = S.bar("Guard", K.IRON, [(-0.64, 0, 0.34), (-0.56, 0, 0.34), (-0.12, 0, 0.33), (0, 0, 0.335), (0.12, 0, 0.33), (0.56, 0, 0.34), (0.64, 0, 0.34)],
                  [(0.075, 0.075), (0.045, 0.045), (0.05, 0.05), (0.075, 0.075), (0.05, 0.05), (0.045, 0.045), (0.075, 0.075)], twist=2.5)
    return [K.blade("Blade", 0.36, 3.94, curve((0, 0.17), (0.3, 0.145), (0.75, 0.095), (0.94, 0.045), (1, 0)), thick=0.055, edge=0.042, ridge=0.014, stations=(0, 0.35, 0.75, 0.94, 1)),
            guard, M.guard_centre(0.335, 0.125), lower, upper, M.pommel(-0.84, 0.125, K.knob("Pommel", -0.96, 0.125, "scent") if not M.current() else [])]


def katana():
    """Clay-tempered edge, crossed silk over ray skin, a pierced iron tsuba."""
    bend = lambda u: -0.26 * u ** 2
    tsuba = M.tsuba(S.turned("Tsuba", K.IRON, [(0, -0.026), (0.22, -0.026), (0.24, 0), (0.22, 0.026), (0, 0.026)], 24 if M.current() else 12, 0.86, at=(0, 0, 0.29),
                             fine_profile=[(0, -0.018), (0.2, -0.018), (0.215, -0.032), (0.24, -0.026), (0.24, 0.026), (0.215, 0.032), (0.2, 0.018), (0, 0.018)]))
    pierced = [S.detail(S.forge.place(S.lathe("Pierced", "Brass", [(0, 0.024), (0.03, 0.022), (0.034, 0.0), (0.034, -0.0), (0.03, -0.022), (0, -0.024)], 16, squash=0.6),
                                      at=(0.145 * math.cos(a), 0.125 * math.sin(a), 0.29), rot=(0, 0, math.degrees(a)))) for a in (0, math.pi / 2, math.pi, 3 * math.pi / 2)]
    habaki = S.turned("Habaki", "Brass", [(0.105, 0.31), (0.105, 0.47), (0, 0.475)], 6, 0.5, fine_profile=[(0.105, 0.31), (0.108, 0.42), (0.1, 0.43), (0.104, 0.47), (0, 0.475)])
    return [K.blade("Blade", 0.32, 3.3, curve((0, 0.09), (0.7, 0.077), (0.93, 0.066), (0.97, 0.045), (1, -0.05)), curve((0, 0.09), (0.7, 0.078), (0.93, 0.067), (1, 0.05)), centre=bend, thick=0.036, kind="single",
                    temper=0.062, edge=0.012, fuller=(0.0, 0.62, 0.016, -0.045), stations=(0, 0.2, 0.4, 0.6, 0.8, 0.93, 1), taper=0.25),
            tsuba, pierced, habaki,
            K.grip("Grip", -0.72, 0.265, curve((-0.72, 0.084), (-0.25, 0.076), (0.265, 0.086)), "ito", ["Cloth#2C3446~s2", K.STRAP, "Bone#C8BCA4~s3"], pitch=0.16, depth=0.022, squash=0.68, stations=3),
            S.turned("Kashira", K.IRON, [(0, -0.8), (0.07, -0.785), (0.094, -0.7), (0.084, -0.69)], 8, 0.68)]


def saya():
    """The katana's lacquered scabbard: cord, horn mouth, iron chape."""
    bend = lambda z: -0.26 * (np.clip(z, 0, 9) / 3.35) ** 2
    body = S.tube("Scabbard", "Obsidian", lambda a, z: np.interp(z, (0, 3.1, 3.35), (0.118, 0.105, 0.075)), (0, 0.7, 1.4, 2.1, 2.8, 3.1, 3.35), 8, 0.6,
                  families=["Obsidian#7A5A5A~r1.6", "Obsidian#C07060~r1.4"], region=lambda a, z: ((z > 2.55) & (S.noise(a, z, 7, 5) > 0.72)).astype(int), centre=bend, square=2.6)
    mouth = S.tube("Koiguchi", "Brass", lambda a, z: 0.13 + 0 * z, (-0.03, 0.11), 8, 0.62, square=2.6)
    chape = S.tube("Kojiri", K.IRON, lambda a, z: np.interp(z, (3.05, 3.38, 3.42), (0.118, 0.09, 0.05)), (3.05, 3.38, 3.42), 8, 0.62, centre=bend, square=2.6)
    cord = S.tube("Sageo", "Cloth", lambda a, z: 0.135 + 0 * z, (0.55, 0.92), 8, 0.7, lambda a, z: 0.13 + 0.014 * np.abs(np.sin(math.pi * (z / 0.05 + a / 6.283))), [WALNUT.replace("4A3A2C", "6E3230")], centre=bend, square=2.6)
    knot = S.bar("Knot", "Cloth", [(0.12, 0, 0.86), (0.2, 0.0, 0.76), (0.18, 0, 0.5), (0.23, 0, 0.22)], [(0.035, 0.03), (0.04, 0.035), (0.026, 0.024), (0.034, 0.03)], fine_family="Cloth#6E3230", square=2)
    return [body, mouth, chape, cord, knot]


def sabre():
    """Cavalry: a deep back fuller, a blade that widens before the point, a stirrup hilt."""
    bow = S.bar("Knuckle", "Brass", [(0.02, 0, 0.27), (0.27, 0, 0.27), (0.36, 0, 0.12), (0.34, 0, -0.16), (0.2, 0, -0.38), (0.0, 0, -0.42)],
                [(0.085, 0.034), (0.085, 0.034), (0.07, 0.03), (0.05, 0.028), (0.045, 0.028), (0.045, 0.028)], square=3, smooth=3)
    quillon = S.bar("Quillon", "Brass", [(0.05, 0, 0.27), (-0.22, 0, 0.26), (-0.36, 0, 0.17)], [(0.08, 0.034), (0.05, 0.034), (0.06, 0.055)], square=3, smooth=2)
    back = S.bar("Backstrap", "Brass", [(-0.075, 0, 0.24), (-0.1, 0, -0.1), (-0.08, 0, -0.42), (0.0, 0, -0.46)], [(0.05, 0.02), (0.055, 0.022), (0.07, 0.035), (0.06, 0.03)], square=3)
    return [K.blade("Blade", 0.3, 3.1, curve((0, 0.105), (0.55, 0.09), (0.78, 0.115), (0.9, 0.09), (1, -0.02)), curve((0, 0.105), (0.55, 0.09), (0.8, 0.075), (1, 0.02)), centre=lambda u: -0.5 * u ** 2,
                    thick=0.042, kind="single", fuller=(-0.05, 0.7, 0.04, -0.03), edge=0.024, stations=(0, 0.16, 0.32, 0.48, 0.63, 0.78, 0.9, 1)),
            bow, quillon, back, M.guard_centre(0.27, 0.085), M.pommel(-0.42, 0.07, []), K.grip("Grip", -0.4, 0.24, curve((-0.4, 0.07), (-0.1, 0.09), (0.24, 0.074)), "wire", [BLACK, K.WIRE], pitch=0.055, depth=0.016)]


def gladius():
    """The legionary's short sword: wasp waist, long point, wood and bone hilt."""
    return [K.blade("Blade", 0.34, 1.96, curve((0, 0.2), (0.35, 0.155), (0.62, 0.185), (0.74, 0.165), (1, 0)), thick=0.05, stations=(0, 0.18, 0.36, 0.52, 0.66, 0.76, 1)),
            S.turned("Guard", "Timber", [(0.1, 0.15), (0.25, 0.2), (0.27, 0.28), (0.24, 0.335), (0, 0.34)], 10, 0.55, fine_family="Timber#B07C50~s1.5"),
            S.detail(S.lathe("Plate", "Brass", [(0.23, 0.318), (0.255, 0.322), (0.24, 0.348), (0, 0.35)], 32, squash=0.55)),
            S.tube("Grip", "Bone", lambda a, z: 0.088 + 0 * z, (-0.32, 0.17), 8, 0.85, lambda a, z: 0.078 + 0.018 * np.abs(np.cos((z + 0.32) / 0.49 * 4 * math.pi)), ["Bone#C4B496"]),
            S.turned("Pommel", "Timber", [(0, -0.6), (0.1, -0.575), (0.185, -0.45), (0.15, -0.335), (0.06, -0.3)], 10, 0.8, fine_family="Timber#B07C50~s1.5"),
            S.turned("Peen", "Brass", [(0, -0.645), (0.045, -0.63), (0.05, -0.585)], 6)]


def _planks(x, count: float, width: float, depth: float):
    """Sunk joints between boards standing side by side."""
    k = np.abs((x / width * count + 0.5) % 1 - 0.5) * width / count
    return depth * np.clip(1 - k / 0.014, 0, 1)


def scutum():
    """The tall curved shield: the twin suns over a madder field, every ray a wedge stroke, brass binding."""
    W, H = 1.04, 1.65
    m = S.Mask(1320, 2080)
    ratio = (2 * W) / (2 * H)
    m.polygon([(0.05, 0.035), (0.95, 0.035), (0.95, 0.965), (0.05, 0.965)], 2)
    m.polygon([(0.068, 0.047), (0.932, 0.047), (0.932, 0.953), (0.068, 0.953)], 0)
    for i in range(16):  # the first sun is the boss itself: long and short wedges stand round it, heads outward
        a, long = 360 / 16 * i, i % 2 == 0
        r = 0.4 if long else 0.33
        m.wedge(0.5 + r * math.sin(math.radians(a)) * 0.95, 0.5 + r * math.cos(math.radians(a)) * ratio * 0.97, 0.2 if long else 0.13, 0.062 if long else 0.05, -a, 2 if long else 3, ratio)
    m.disc((0.5, 0.86), 0.06, 3, ratio)  # the second sun follows above, a ring of short strokes about it
    for i in range(10):
        a = 36 * i
        m.wedge(0.5 + 0.12 * math.sin(math.radians(a)), 0.86 + 0.12 * math.cos(math.radians(a)) * ratio, 0.05, 0.034, -a, 2, ratio)
    for i in range(7):  # seven strokes at the foot, one for each hour the suns share
        m.wedge(0.26 + 0.08 * i, 0.165, 0.085, 0.05, 0, 2, ratio)
    for cx in (0.115, 0.885):
        for cy in (0.075, 0.925):
            for turn in (0, 90, 180, 270):
                m.wedge(cx, cy, 0.05, 0.03, turn, 3, ratio)

    def front(x, z):
        return -0.045 + 0 * x

    def paint(s, t):
        x, z = (t - 0.5) * 2 * W, (s - 0.5) * 2 * H
        drawn = m.at(t, s)
        worn = np.maximum(np.clip((np.maximum(np.abs(x) - W, np.abs(z) - H) + 0.13) / 0.13, 0, 1), np.clip(1 - (np.hypot(x, z) - 0.5) / 0.2, 0, 1))  # rims and centre only
        chipped = (S.noise(x, z, 9, 2) * 0.6 + S.noise(x, z, 27, 3) * 0.4) > 1.05 - 0.4 * worn
        return np.where(chipped, 1, drawn)

    field = "Vellum#8A3530~r0.9~h0.4"
    board = S.slab("Board", "Timber", lambda s, t: ((t - 0.5) * 2 * W, (s - 0.5) * 2 * H), lambda s, t: 0.045 + 0 * s, (0, 1), (0, 0.17, 0.33, 0.5, 0.67, 0.83, 1),
                   lambda s, t: 0.045 + 0 * s, [field, "Timber#A08058~g", "Vellum#CFC4AC~h0.4", "Vellum#B98F45~h0.4"], paint, fine=(1000, 640), back=0.5)
    # the back is bare board: the fine mesh's back faces are repainted
    hi = board[1]
    normals = np.empty(len(hi.data.polygons) * 3)
    hi.data.polygons.foreach_get("normal", normals)
    index = np.empty(len(hi.data.polygons), np.int32)
    hi.data.polygons.foreach_get("material_index", index)
    index[normals.reshape(-1, 3)[:, 1] > 0.5] = 1
    hi.data.polygons.foreach_set("material_index", index)
    parts = [board]
    for i, z in enumerate((-H, H)):
        parts.append(S.bar(f"Rim{i}", "Brass", [(x, 0, z) for x in np.linspace(-W, W, 7)], [(0.056, 0.05)] * 7, side=(0, 1, 0)))
    for i, x in enumerate((-W, W)):
        parts.append(S.detail(S.forge.sweep(f"Edge{i}", "Brass", [(-0.028, -0.062), (0.022, -0.062), (0.022, 0.062), (-0.028, 0.062)], [(x, 0, -H), (x, 0, H)], side=(1, 0, 0))))
    for z in (-1.05, 1.05):
        parts.append(S.detail(S.forge.sweep("Batten", "Timber#8A6A48", [(-0.02, -0.07), (0.02, -0.07), (0.02, 0.07), (-0.02, 0.07)], [(x, 0.044, z) for x in np.linspace(-W * 0.92, W * 0.92, 40)], side=(0, 1, 0))))
    plate = S.slab("BossPlate", "Brass", lambda s, t: ((t - 0.5) * 0.74, (s - 0.5) * 0.9), lambda s, t: 0.02 + 0 * s, (0, 1), (0, 0.5, 1),
                   lambda s, t: 0.02 - 0.008 * ((np.minimum(np.minimum(s, 1 - s), np.minimum(t, 1 - t)) > 0.05) & (np.minimum(np.minimum(s, 1 - s), np.minimum(t, 1 - t)) < 0.08)), fine=(120, 100))
    for obj in plate:
        obj.location.y = -0.06
    parts += [plate, [S.stud((x, -0.085, z), 0.032, "Brass#D8C08A") for x in (-0.3, 0.3) for z in (-0.38, 0.38)]]
    parts.append(S.turned("Boss", "Brass", [(0, 0.24), (0.12, 0.215), (0.21, 0.13), (0.25, 0.0)], 12, at=(0, -0.07, 0), rot=(90, 0, 0),
                          fine_profile=[(0, 0.26), (0.03, 0.25), (0.045, 0.22), (0.13, 0.21), (0.21, 0.13), (0.245, 0.03), (0.27, 0.0)]))
    parts = S._flat(parts)
    S._select(parts)
    S.bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    R = 1.35

    def bend(co):
        a, depth = co[:, 0] / R, R - co[:, 1]
        return np.stack([depth * np.sin(a), R - depth * np.cos(a) - 0.12, co[:, 2]], -1)
    grip = S.bar("Hold", "Timber", [(-0.56, 0.0, 0.55), (-0.5, 0.14, 0.55), (0.5, 0.14, 0.55), (0.56, 0.0, 0.55)], [(0.075, 0.04), (0.05, 0.05), (0.05, 0.05), (0.075, 0.04)], smooth=3, fine_family="Leather#8A6A54", segs=6, side=(0, 0, 1))
    strap = S.bar("ArmStrap", "Leather", [(-0.6, 0.05, -0.1), (-0.57, 0.5, -0.12), (0, 0.8, -0.14), (0.57, 0.5, -0.12), (0.6, 0.05, -0.1)], [(0.11, 0.02)] * 5, smooth=2, fine_family=K.LEATHER, side=(0, 0, 1))
    return [S.warp(parts, bend), grip, strap]


def greatsword():
    """The two-hander of the doubled-pay men: leathered ricasso, parrying hooks, one broad fuller, ringed guard."""
    def shape(u):
        return curve((0, 0.15), (0.14, 0.15), (0.2, 0.225), (0.3, 0.226), (0.6, 0.21), (0.87, 0.165), (0.95, 0.1), (1, 0))(u)

    z0, length = 0.4, 4.72
    hooks = [S.bar(f"Lug{i}", "Metal", [(w * 0.1, 0, 1.0), (w * 0.3, 0, 1.1), (w * 0.44, 0, 1.27)], [(0.045, 0.1), (0.035, 0.07), (0.008, 0.012)], fine_family=K.BODY) for i, w in enumerate((-1, 1))]
    wrap = S.tube("Ricasso", "Leather", lambda a, z: 0.172 + 0 * z, (0.38, 0.95), 6, 0.52, lambda a, z: 0.165 + 0.012 * ((z / 0.13 + a / 6.283) % 1), [K.LEATHER, K.STRAP], lambda a, z: (((z / 0.13 + a / 6.283) % 1) < 0.14).astype(int), square=2.6)
    guard = S.bar("Guard", K.IRON, [(-0.72, 0, 0.42), (-0.84, 0, 0.5), (-0.9, 0, 0.38), (-0.78, 0, 0.31), (-0.42, 0, 0.35), (0, 0, 0.36), (0.42, 0, 0.35), (0.78, 0, 0.31), (0.9, 0, 0.38), (0.84, 0, 0.5), (0.72, 0, 0.42)],
                  [(0.045, 0.03), (0.05, 0.034), (0.052, 0.038), (0.055, 0.046), (0.06, 0.055), (0.095, 0.085), (0.06, 0.055), (0.055, 0.046), (0.052, 0.038), (0.05, 0.034), (0.045, 0.03)])
    ring = [S.bar(f"Ring{i}", K.IRON, [(-0.2, w * 0.07, 0.36), (-0.14, w * 0.24, 0.35), (0, w * 0.3, 0.345), (0.14, w * 0.24, 0.35), (0.2, w * 0.07, 0.36)], [(0.035, 0.035)] * 5, side=(0, 0, 1)) for i, w in enumerate((-1, 1))]
    return [K.blade("Blade", z0, length, shape, thick=0.062, kind="flat", fuller=(0.21, 0.6, 0.105, 0), scooped=True, stations=(0, 0.14, 0.2, 0.6, 0.87, 0.95, 1), edge=0.045), hooks, wrap, guard, ring, M.guard_centre(0.36, 0.13),
            K.grip("Grip", -1.27, 0.31, curve((-1.27, 0.066), (-0.75, 0.092), (-0.45, 0.106), (-0.1, 0.092), (0.31, 0.08)), "strap", [BLACK, "Leather#2E2826"], pitch=0.13, stations=5, rings=(-0.45, -0.4), ring_family=K.WIRE),
            M.pommel(-1.25, 0.15, K.knob("Pommel", -1.35, 0.165, "pear"))]


def _spearhead(z: float, length: float, right, thick: float = 0.055, **more):
    return K.blade("Head", z, length, right, thick=thick, **more)


def spear():
    """Line infantry: a winged head that stops a body on the shaft, iron straps, a leather hold."""
    wings = [S.bar(f"Wing{i}", "Metal", [(w * 0.07, 0, 4.0), (w * 0.2, 0, 4.03), (w * 0.31, 0, 4.12)], [(0.035, 0.07), (0.03, 0.05), (0.01, 0.02)], fine_family=K.BODY) for i, w in enumerate((-1, 1))]
    return [K.haft("Shaft", -3.2, 3.95, curve((-3.2, 0.07), (-1, 0.082), (3.95, 0.074)), wraps=((-0.35, 0.55),)), K.langets(3.0, 3.75, 0.078),
            K.collar("Socket", 3.72, 4.3, 0.1, 0.06), M.collar(3.56, 3.74, 0.086), wings,
            _spearhead(4.2, 0.92, curve((0, 0.05), (0.12, 0.09), (0.35, 0.175), (0.7, 0.1), (1, 0)), stations=(0, 0.14, 0.35, 0.68, 1)),
            S.turned("Butt", K.IRON, [(0, -3.5), (0.035, -3.42), (0.088, -3.12), (0.094, -2.98), (0.075, -2.96)], 7)]


def _tassel(z: float, drop: float, radius: float, family: str = MADDER, segs: int = 9, at=(0, 0)):
    """A thick fall of dyed horsehair, its strands cut unevenly at the hem."""
    shape = K.curve((z - drop, radius * 0.5), (z - drop * 0.6, radius), (z - drop * 0.2, radius * 0.8), (z, radius * 0.36))

    def strands(a, h):
        low = np.clip((z - h) / drop, 0, 1)
        return shape(h) * (1 - 0.16 * low * np.abs(np.sin(a * 11 + 2 * np.sin(h * 9)))) - 0.02 * radius
    return S.tube("Tassel", "Cloth", lambda a, h: shape(h), (z - drop, z - drop * 0.55, z - drop * 0.15, z), segs, 1, strands,
                  [family, family.split("#")[0] + "#5A2222"], lambda a, h: (np.abs(np.sin(a * 11 + 2 * np.sin(h * 9))) > 0.86).astype(int), fine=(60, 160), weight=0.8)


def _locks(z: float, drop: float, radius: float, count: int = 7, family: str = MADDER) -> list:
    """Horsehair in separate locks of uneven length round a short inner fall."""
    parts = [_tassel(z, drop * 0.62, radius * 0.8, family, 7)]
    for i in range(count):
        a = 2 * math.pi * (i + 0.5 * (i % 2)) / count
        long = drop * (1.0 if i % 2 else 0.84 + 0.04 * (i % 3))
        path = [(radius * k * math.cos(a), radius * k * math.sin(a), z - long * h) for k, h in ((0.3, 0.0), (0.85, 0.38), (1.0, 0.72), (0.8, 1.0))]
        lock = S.bar(f"Lock{i}", "Cloth", path, [(0.04, 0.03), (0.075, 0.05), (0.06, 0.04), (0.008, 0.008)], side=(-math.sin(a), math.cos(a), 0),
                     fine_family=family if i % 2 else family.split("#")[0] + "#74302F", segs=3, weight=0.7)
        parts.append(lock)
    return parts


def qiang():
    """Pale waxwood that whips, a red tassel to blind the eye, a slim ridged head."""
    return [K.haft("Shaft", -3.0, 4.95, curve((-3.0, 0.092), (0, 0.078), (4.95, 0.056)), "Bone", "Bone#BFA57C~g~s0.8", wraps=()),
            _locks(5.02, 0.9, 0.2), S.turned("Ring", "Brass", [(0.06, 4.97), (0.1, 4.99), (0.1, 5.07), (0.06, 5.09)], 8),
            K.collar("Socket", 5.04, 5.3, 0.075, 0.045),
            _spearhead(5.22, 0.6, curve((0, 0.04), (0.28, 0.125), (0.6, 0.085), (1, 0)), 0.05, stations=(0, 0.28, 0.62, 1)),
            S.turned("Butt", K.IRON, [(0, -3.05), (0.08, -3.04), (0.1, -3.0), (0.1, -2.86), (0.085, -2.84)], 7)]


def dory():
    """The hoplite's long spear: broad leaf blade, corded hold, bronze lizard-killer at the butt."""
    spike = S.bar("Sauroter", "Brass", [(0, 0, -3.2), (0, 0, -2.78), (0, 0, -2.68), (0, 0, -2.6)], [(0.005, 0.005), (0.075, 0.075), (0.08, 0.08), (0.092, 0.092)], side=(1, 0, 0), square=8)
    return [K.haft("Shaft", -2.65, 3.75, curve((-2.65, 0.08), (0, 0.082), (3.75, 0.066)), wraps=((-0.4, 0.5),), wrap_families=(MADDER, "Cloth#4E2424")),
            K.collar("Socket", 3.5, 4.0, 0.09, 0.055),
            _spearhead(3.88, 0.77, curve((0, 0.05), (0.15, 0.13), (0.38, 0.19), (0.72, 0.11), (1, 0)), stations=(0, 0.15, 0.38, 0.7, 1)), spike,
            S.turned("Band", "Brass", [(0.08, -2.62), (0.11, -2.6), (0.11, -2.5), (0.08, -2.48)], 7)]


def _sun_rays(x, z, cx, cz, r0, r1, count, spread=0.55):
    """1 inside tapering rays round (cx, cz)."""
    dx, dz = x - cx, z - cz
    r, a = np.hypot(dx, dz), np.arctan2(dx, dz)
    k = np.abs((a / (2 * math.pi) * count) % 1 - 0.5) * 2  # 1 on a ray's axis... 0 between
    return (r > r0) & (r < r1) & (1 - k < spread * (1 - (r - r0) / (r1 - r0)))


def aspis():
    """The bowl shield: a flat bronze rim, a dark field, and both suns of Elysium beaten into it."""
    R = 1.56
    bowl = lambda x, z: -0.4 * np.clip(1 - (np.hypot(x, z) / 1.32) ** 2, 0, 1) ** 0.8

    def drawn(x, z):
        r = np.hypot(x, z)
        out = np.where(r < 1.2, 1, 0)
        out = np.where(_sun_rays(x, z, -0.12, 0.12, 0.44, 0.98, 16), 2, out)
        out = np.where(np.hypot(x + 0.12, z - 0.12) < 0.44, 2, out)
        near = np.hypot(x - 0.42, z + 0.42)
        out = np.where((near < 0.4) & (r < 1.2), 1, out)
        out = np.where(near < 0.3, 3, out)
        out = np.where((r > 1.2) & (r < 1.225), 4, out)
        band = (np.arctan2(x, z) / (2 * math.pi) * 40) % 1
        out = np.where((r > 1.36) & (r < 1.36 + 0.13 * (1 - np.abs(band - 0.5) * 2)), 4, out)  # wedges round the rim
        worn = S.noise(x, z, 8, 7) * 0.6 + S.noise(x, z, 25, 8) * 0.4 > 1.05 - 0.38 * np.clip((r - 1.06) / 0.14, 0, 1)  # at the rim only
        return np.where((out == 1) & worn, 0, out)

    def fine(x, z):
        d = drawn(x, z)
        r = np.hypot(x, z)
        dents = 0.012 * (S.noise(x, z, 3.2, 4) - 0.5)
        return bowl(x, z) - 0.05 - 0.014 * np.isin(d, (2, 3)) + 0.01 * (d == 4) + dents - 0.02 * np.clip(1 - np.abs(r - R * 0.985) / 0.05, 0, 1)

    def back(x, z):
        return bowl(x, z) + 0.05

    # the forearm crosses the bowl from low at the elbow to high at the hand (SHIELD_C0 in CombatServer)
    arm = S.bar("ArmBand", "Brass", [(-0.62, -0.26, -0.1), (-0.58, 0.45, -0.12), (0, 0.8, -0.14), (0.58, 0.45, -0.12), (0.62, -0.26, -0.1)], [(0.14, 0.02)] * 5, smooth=2, side=(0, 0, 1), fine_family=K.BRASS)
    cord = S.bar("HandCord", "Leather", [(-0.62, -0.22, 0.55), (-0.5, 0.12, 0.55), (0.5, 0.12, 0.55), (0.62, -0.22, 0.55)], [(0.045, 0.045)] * 4, smooth=3, side=(0, 0, 1), fine_family=K.LEATHER)
    return [S.dish("Face", "Brass", R, lambda x, z: bowl(x, z) - 0.05, back, (0, 0.3, 0.6, 0.86, 1), 30, fine, lambda x, z: back(x, z) - _planks(x, 9, 2 * R, 0.012),
                   [K.BRASS, "Leather#3A3230~s0.7", "Brass#FFF0C8~r0.55", "Steel#C87850~r0.7~h0.2", "Brass#5A4A30"], lambda x, z, side: np.where(side == 1, 1, drawn(x, z))), arm, cord]


def bo():
    """An eight-sided oak staff, iron-shod, bound where the hands work."""
    caps = [S.turned(f"Cap{i}", K.IRON, [(0, w * 3.23), (0.075, w * 3.21), (0.094, w * 3.14), (0.094, w * 2.8), (0.076, w * 2.78)][::w], 8,
                     fine_profile=[(0, w * 3.23), (0.08, w * 3.21), (0.094, w * 3.16), (0.094, w * 3.06), (0.084, w * 3.05), (0.084, w * 2.9), (0.096, w * 2.89), (0.096, w * 2.8), (0.076, w * 2.78)][::w]) for i, w in enumerate((-1, 1))]
    nails = [S.stud((0, y * 0.084, w * 2.97), 0.02, K.IRON, 0 if y < 0 else 180) for y in (-1, 1) for w in (-1, 1)]
    return [K.haft("Staff", -3.0, 3.0, curve((-3.0, 0.074), (0, 0.092), (3.0, 0.074)), segs=8, wraps=((-1.15, -0.6), (0.3, 0.85)), wrap_families=("Cloth#5A3A34", "Cloth#33211E")), caps, nails]


def _bit(z: float, back_height: float, reach: float, low: float, high: float, bulge: float, thick: float, sag_top: float, sag_low: float,
         ss, ts, mask: S.Mask | None = None, x0: float = 0.05, beard: float = 0.0, temper: float = 0.09, name: str = "Bit", weight: float = 1.4):
    """An axe blade. back_height = height at the eye; low/high = z of the edge's
    corners from z; bulge = how far the edge bows out; sag = how deep the top and
    underside curve in; beard squares the drop behind the lower corner."""
    lower = lambda t: (x0 + reach * t, z - back_height / 2 + (low + back_height / 2) * t ** (2.2 + beard) + sag_low * np.sin(math.pi * t) * (1 - t))
    upper = lambda t: (x0 + reach * t, z + back_height / 2 + (high - back_height / 2) * t ** 2.2 - sag_top * np.sin(math.pi * t) * (1 - t))
    root = lambda s: (x0 + 0 * s, z - back_height / 2 + back_height * s)
    edge = lambda s: (x0 + reach + bulge * np.sin(math.pi * s), z + low + (high - low) * s)
    point = S.coons(lower, upper, root, edge)
    body = lambda s, t: thick * np.interp(t, (0, 0.55, 0.86, 1), (1, 0.62, 0.4, 0))

    def spot(s, t):
        top, foot = upper(t)[1], lower(t)[1]
        return Spot(reach * t, t, point(s, t)[1] - (top + foot) / 2, (top - foot) / 2, (1 - t) * reach, body(s, t), thick)

    def wave(s):
        return temper / reach * (1 + 0.35 * np.sin(s * 34) + 0.3 * np.sin(s * 13 + 1))

    def fine(s, t):
        h = np.where(t > 0.9, thick * 0.4 * np.interp(t, (0.9, 0.955, 1), (1, 0.62, 0)), body(s, t))
        if M.current():
            x, up = point(s, t)
            h = np.maximum(h + M.surface(x, up, s * (high - low), (1 - t) * reach, reach * 0.8, h, thick, spot=spot(s, t))[0], 0)
        cut = 0.007 * mask.soft(t, s) if mask is not None and M.engraved() else 0
        return h + (cut if M.current() == "Copper" else 0 if M.current() == "Obsidian" else -cut)  # copper is raised from behind; glass takes no graver

    def region(s, t):
        out = np.where(1 - t < wave(s) + 0.05, 4, 0)
        out = np.where(1 - t < 0.045, 1, out)
        if mask is not None and M.engraved():
            d = mask.at(t, s)
            if M.current() == "Copper":
                out = np.where(d > 0, 1, out)
            elif M.current() != "Obsidian":
                out = np.where(d > 0, d, out)
        if M.current():
            x, up = point(s, t)
            flake = M.surface(x, up, s * (high - low), (1 - t) * reach, reach * 0.8, body(s, t), thick, spot=spot(s, t))[1]
            out = np.where(flake > 0, flake, out)
        return out
    parts = S.slab(name, "Metal", point, body, ss, ts, fine, K.STEEL_FAMILIES, region, fine=(420, 280), weight=weight)
    parts[1]["worked"] = True
    return parts


def _knotwork(rows: int = 3):
    """Two plaited strands with wedges between them, for an axe cheek."""
    m = S.Mask(1200, 1200)
    t = np.linspace(0, 1, 400)
    for flip in (1, -1):
        for lane in (0.36, 0.64):
            m.line([(0.1 + 0.62 * u, lane + 0.09 * flip * math.sin(u * math.pi * rows)) for u in t], 0.022, 3)
    for u in (0.24, 0.41, 0.58):
        m.wedge(u, 0.545, 0.09, 0.055, 90, 3)
    m.line([(0.08, 0.2), (0.08, 0.8)], 0.02, 3)
    m.line([(0.76, 0.12), (0.76, 0.88)], 0.02, 3)
    return m


def _eye(z0: float, z1: float, depth: float = 0.15, wide: float = 0.105):
    """The block round the haft, drawn back into a square poll."""
    path = [(-depth - 0.05, 0, (z0 + z1) / 2), (-depth, 0, (z0 + z1) / 2), (0, 0, (z0 + z1) / 2), (depth * 0.9, 0, (z0 + z1) / 2)]
    half = (z1 - z0) / 2
    return S.bar("Eye", "Metal", path, [(wide * 0.75, half * 0.7), (wide * 0.9, half * 0.82), (wide * 1.05, half), (wide * 0.6, half * 1.02)], fine_family=K.BODY, square=6)


def greataxe():
    """The Dane axe: a thin sweeping crescent on a small eye, knotwork on the cheek, a long bound haft."""
    return [K.haft("Haft", -2.0, 3.06, curve((-2.0, 0.112), (-1.7, 0.09), (0.5, 0.085), (3.06, 0.08)), squash=0.82, stations=(-2.0, -1.7, 0.5, 3.06), wraps=((-1.72, -0.85), (0.1, 0.7))),
            _eye(2.5, 2.92), M.collar(2.28, 2.5, 0.09, 0.9), _bit(2.72, 0.42, 0.78, -0.82, 0.86, 0.15, 0.075, 0.08, 0.12, (0, 0.12, 0.3, 0.5, 0.7, 0.88, 1), (0, 0.3, 0.55, 0.78, 0.92, 1), _knotwork()),
            K.langets(1.75, 2.5, 0.066) if M.current() in (None, "Steel") else [], S.turned("Butt", K.IRON, [(0, -2.12), (0.1, -2.1), (0.125, -2.04), (0.12, -1.92), (0.1, -1.9)], 7, 0.82)]


def bearded_axe():
    """One hand and a hook: the long beard drags a shield down."""
    m = S.Mask(500, 500)
    for v in (0.4, 0.55, 0.7):
        m.wedge(0.22, v, 0.2, 0.08, 90, 3)
    m.line([(0.62, 0.3), (0.62, 0.9)], 0.02, 3)
    return [K.haft("Haft", -0.55, 1.98, curve((-0.55, 0.105), (-0.35, 0.08), (0.6, 0.084), (1.98, 0.075)), squash=0.8, stations=(-0.55, -0.35, 0.6, 1.98), wraps=((-0.32, 0.35),)),
            _eye(1.52, 1.93, 0.13, 0.1), _bit(1.72, 0.4, 0.74, -0.8, 0.32, 0.12, 0.07, 0.03, 0.1, (0, 0.15, 0.35, 0.6, 0.82, 1), (0, 0.3, 0.55, 0.78, 0.92, 1), m, beard=1.6)]


def round_shield():
    """Lime planks, a painted wheel of woad and linen, a stitched hide rim, an iron boss."""
    R = 1.34

    def drawn(x, z):
        r, a = np.hypot(x, z), np.arctan2(x, z)
        swirl = ((a + 0.75 * r) / (2 * math.pi) * 6) % 2 < 1
        out = np.where(swirl, 1, 2)
        out = np.where(np.abs(((a + 0.75 * r) / (2 * math.pi) * 6) % 1 - 0.0) < 0.02 / np.maximum(r, 0.2), 4, out)
        if M.current() in (None, "Copper"):
            out = np.where((r > 0.42) & (r < 0.46), 4, out)
        near = np.maximum(np.clip((r - 1.02) / 0.18, 0, 1), np.clip(1 - (r - 0.4) / 0.16, 0, 1))  # rim and centre only
        worn = S.noise(x, z, 6, 11) * 0.6 + S.noise(x * 3, z, 9, 12) * 0.4 > 1.05 - 0.4 * near
        out = np.where(worn, 0, out)
        return np.where(r > 1.2 + 0.015 * np.sin(a * 9), 3, out)

    def fine(x, z):
        d, r, a = drawn(x, z), np.hypot(x, z), np.arctan2(x, z)
        y = -0.05 - 0.05 * (1 - (r / R) ** 2) + _planks(x, 7, 2 * R, 0.02) * (d != 3) + 0.006 * (d == 0)
        hem = np.where(d == 3, -0.02 + 0.012 * (np.abs((a / (2 * math.pi) * 56) % 1 - 0.5) < 0.12) * (r < 1.28), 0)
        return y + hem

    back = lambda x, z: 0.05 - 0.05 * (1 - (np.hypot(x, z) / R) ** 2)
    face = S.dish("Board", "Timber", R, lambda x, z: -0.055 - 0.05 * (1 - (np.hypot(x, z) / R) ** 2), back, (0, 0.55, 1), 28, fine, lambda x, z: back(x, z) - _planks(x, 7, 2 * R, 0.02),
                  ["Timber#C8A070~g", "Vellum#43597E~h0.4", "Vellum#CFC4AC~h0.4", "Leather#8A6248", "Cloth#2C2622"], lambda x, z, side: np.where(side == 1, np.where(np.hypot(x, z) > 1.22, 3, 0), drawn(x, z)))
    boss = None if M.current() else S.turned("Boss", K.IRON, [(0, 0.27), (0.13, 0.24), (0.22, 0.14), (0.25, 0.02), (0.36, 0.0)], 12, at=(0, -0.09, 0), rot=(90, 0, 0),
                    fine_profile=[(0, 0.29), (0.04, 0.275), (0.13, 0.24), (0.215, 0.14), (0.24, 0.03), (0.26, 0.02), (0.35, 0.018), (0.365, 0.0)])
    nails = [] if M.current() else [S.stud((0.31 * math.cos(a), -0.105, 0.31 * math.sin(a)), 0.026, K.IRON) for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
    # the forearm crosses the back: a strap at the elbow, a lath to grip above the boss
    hold = S.bar("Hold", "Timber", [(-0.98, 0.07, 0.55), (-0.56, 0.09, 0.55), (0, 0.16, 0.55), (0.56, 0.09, 0.55), (0.98, 0.07, 0.55)], [(0.05, 0.035), (0.07, 0.04), (0.05, 0.05), (0.07, 0.04), (0.05, 0.035)], side=(0, 0, 1), fine_family="Timber#8A6440")
    strap = S.bar("ArmStrap", "Leather", [(-0.6, 0.02, -0.1), (-0.57, 0.45, -0.12), (0, 0.75, -0.14), (0.57, 0.45, -0.12), (0.6, 0.02, -0.1)], [(0.11, 0.02)] * 5, smooth=2, fine_family=K.LEATHER, side=(0, 0, 1))
    return [face, M.boss(boss) if M.current() else boss, M.trim(R), nails if M.current() is None else [], hold, strap]


def mace():
    """Seven ribbed flanges round a core, on a steel haft: made to break what swords cannot cut."""
    fins = []
    marked = M.current() in ("Silver", "Gold", "Platinum")  # their ornament is too fine for a flange: one wedge stroke instead
    wedge = lambda s, t: (np.abs(t - 0.44) * 0.3 < 0.05 * np.clip((s - 0.22) / 0.5, 0, 1)) & (s < 0.74)
    for i in range(7):
        lower = lambda t: (0.1 + 0.3 * t, 1.7 + 0.16 * t ** 0.6)
        upper = lambda t: (0.1 + 0.3 * t, 2.42 - 0.22 * t ** 0.8)
        root = lambda s: (0.1 + 0 * s, 1.7 + 0.72 * s)
        edge = lambda s: (0.4 - 0.1 * np.sin(math.pi * s) ** 2 + 0.05 * np.sin(math.pi * s) ** 12, 1.86 + 0.34 * s)

        def fine(s, t):  # a rib down the middle of each flange, a ground lip
            rib = 0.012 * np.clip(1 - np.abs(s - 0.5) / 0.07, 0, 1) * (t < 0.8)
            full = 0.03 * np.interp(t, (0, 0.8, 1), (1, 0.75, 0.15))
            if marked:
                return full - 0.006 * wedge(s, t)
            if M.current() in PATTERNED:
                return np.maximum(full + 0.6 * M.surface(0, 0, 0, 0, 0, full, 0.03, spot=spot(s, t, full))[0], 0.35 * full)
            return full + rib

        def spot(s, t, full=0.03):  # the pattern climbs the flange from its foot
            return Spot(0.72 * s, s, 0.3 * (t - 0.4), 0.17 + 0 * s, 0.3 * (1 - t), full + 0 * s, 0.03)

        def paint(s, t):
            if marked:
                return np.where(t > 0.82, 1, 3 * wedge(s, t))
            mark = M.surface(0, 0, 0, 0, 0, 0.03, 0.03, spot=spot(s, t))[1] if M.current() in PATTERNED else 0
            return np.where(t > 0.82, 1, mark)
        fin = S.slab(f"Flange{i}", "Metal", S.coons(lower, upper, root, edge), lambda s, t: 0.032 * np.interp(t, (0, 0.8, 1), (1, 0.75, 0.15)), (0, 0.5, 1), (0, 1), fine, (K.STEEL_FAMILIES if M.current() in PATTERNED or M.current() == "Obsidian" else ["Metal#F0F0F0~r1.7~h0.1~a0.15", "Metal#FFFFFF~r1~w0~h0"]), paint, fine=(90, 60), weight=0.8)
        fin[1]["head"] = True  # knapped when it is glass, see metalwork.py
        fin[1]["worked"] = M.current() in PATTERNED
        for obj in fin:
            S.forge.place(obj, rot=(0, 0, 360 / 7 * i))
        fins.append(fin)
    core = S.turned("Core", "Metal", [(0.085, 1.62), (0.15, 1.72), (0.15, 2.38), (0.1, 2.46), (0.06, 2.52), (0, 2.68)], 7, fine_family=K.BODY)
    core[1]["head"] = M.current() == "Obsidian"
    haft = S.tube("Haft", K.IRON, lambda a, z: 0.072 + 0 * z, (0.28, 1.66), 7, 1, lambda a, z: 0.07 + 0.009 * np.abs(np.sin(a * 3 + z * 5)), [K.IRON, "Steel#5E5A56"],
                  lambda a, z: (np.abs(np.sin(a * 3 + z * 5)) < 0.2).astype(int), weight=0.8)
    ring = S.turned("Ring", "Brass", [(0.07, 0.25), (0.12, 0.27), (0.12, 0.33), (0.07, 0.35)], 8)
    if M.current():
        ring = [ring, M.collar(1.42, 1.62, 0.08)]
    return [fins, core, haft, ring, K.grip("Grip", -0.44, 0.28, curve((-0.44, 0.082), (-0.1, 0.094), (0.28, 0.08)), "strap", [BLACK, "Leather#2E2826"], squash=0.9), M.pommel(-0.42, 0.1, K.knob("Pommel", -0.48, 0.115, "ball"))]


def kali_stick():
    """Fire-hardened rattan, scorched at the joints, corded at the hand."""
    nodes = (0.55, 0.98, 1.42, 1.8)
    stick = K.haft("Stick", -0.4, 2.02, curve((-0.4, 0.078), (0.3, 0.07), (2.02, 0.074)), "Bone", "Bone#B08F62~g~s0.8", nodes=nodes, stations=(-0.4, 0.8, 2.02), segs=8, weight=1, knots=False)
    wrap = K.grip("Wrap", -0.32, 0.26, lambda z: 0.088 + 0 * z, "ito", ["Cloth#6E3230~s2", K.STRAP, "Leather#4A3A30"], pitch=0.145, depth=0.014, squash=1, stations=2)
    ends = [S.turned(f"End{i}", "Leather", [(0.07, a), (0.086, a + 0.02), (0.086, b - 0.02), (0, b)] if i else [(0, a), (0.09, a + 0.015), (0.09, b - 0.02), (0.07, b)], 8, fine_family=K.LEATHER) for i, (a, b) in enumerate(((-0.44, -0.33), (1.86, 2.05)))]
    return [stick, wrap, ends]


def willow_blade():
    """One of a pair: a willow-leaf blade, a cloud guard, a silk tail that follows the cut."""
    guard = S.slab("Guard", "Brass", S.coons(lambda t: (-0.3 + 0.6 * t, 0.2 - 0.05 * np.sin(math.pi * t)), lambda t: (-0.3 + 0.6 * t, 0.27 + 0.05 * np.abs(np.sin(2 * math.pi * t))), lambda s: (-0.3 - 0.05 * np.sin(math.pi * s), 0.2 + 0.07 * s), lambda s: (0.3 + 0.05 * np.sin(math.pi * s), 0.2 + 0.07 * s)),
                   lambda s, t: 0.075 + 0 * s, (0, 1), (0, 0.25, 0.5, 0.75, 1), fine=(40, 120))
    return [K.blade("Blade", 0.26, 2.44, curve((0, 0.075), (0.35, 0.085), (0.72, 0.115), (0.9, 0.08), (1, -0.01)), curve((0, 0.075), (0.5, 0.075), (0.85, 0.06), (1, 0.01)), centre=lambda u: -0.22 * u ** 2, thick=0.036, kind="single",
                    temper=0.045, edge=0.016, fuller=(0.02, 0.55, 0.018, -0.03), stations=(0, 0.2, 0.4, 0.58, 0.74, 0.9, 1)), guard,
            K.grip("Grip", -0.36, 0.2, curve((-0.36, 0.068), (-0.1, 0.086), (0.2, 0.07)), "ito", ["Cloth#7E2E34~s2", K.STRAP, "Cloth#3A2024"], pitch=0.14, depth=0.016),
            K.knob("Pommel", -0.43, 0.095, "ball", "Brass"), _tassel(-0.5, 0.5, 0.085, "Cloth#8E3438", 7)]


def twinsun():
    """Iconic. A cleaver of worked gold with two suns set in it: the gold one risen, the copper one following.
    One accent only: worn gilt. The rays are cut, not lit."""
    L = 5.0
    right = curve((0, 0.2), (0.08, 0.27), (0.5, 0.33), (0.8, 0.43), (0.9, 0.36), (0.97, 0.08), (1, -0.2))
    spine = curve((0, 0.2), (0.1, 0.27), (0.6, 0.29), (1, 0.27))
    left = lambda u: spine(u) - 0.15 * np.clip(1 - ((u - 0.85) / 0.065) ** 2, 0, 1) ** 0.8  # the bite one sun takes from the other
    suns = ((0.17, 0.135, 1), (0.36, 0.1, 2))
    MID = 0.015  # the suns sit between the back and the ground edge

    def rim(u, t):  # distance to each sun's centre, in studs
        wide = left(u) + right(u)
        x = -left(u) + wide * t
        return x, u * L

    def paint(u, t):
        x, z = rim(u, t)
        out = np.zeros(u.shape, int)
        out[(1 - t) * (left(u) + right(u)) < 0.05] = 1
        for (at, r, kind) in suns:
            tall = at * L + (z - at * L) * 0.6  # rays reach further up and down the blade than across it
            rays = _sun_rays(x, tall, MID, at * L, r * 0.8, 0.225 if kind == 1 else 0.19, 16 if kind == 1 else 12, 0.62)
            d = np.hypot(x - MID, z - at * L)
            out[rays & (d > r + 0.035)] = 3
            out[(d > r) & (d < r + 0.016)] = 3
            out[d < r] = 3 + kind
            if kind == 1:
                out[(d < r * 0.62) & (d > r * 0.54)] = 3
        # a day told in wedges up the back: one stroke for each hour the suns share
        for i in range(7):
            z0 = 2.42 + i * 0.23
            half = 0.052 * np.interp(z - z0, (0, 0.13, 0.17), (0.0, 0.42, 1))
            out[(z > z0) & (z < z0 + 0.17) & (np.abs(x + 0.13) < half)] = 6
        out[(np.abs(x + 0.215) < 0.012) & (z > 2.3) & (z < 4.0)] = 6
        return out

    def relief(u, t):
        d = paint(u, t)
        return 0.014 * np.isin(d, (4, 5)) - 0.012 * np.isin(d, (3, 6))
    families = ["Steel#F2C566~r0.95~h0", "Steel#FFE9B0~r0.3~w0~h0", "Steel#C49A48~h0.1", "Steel#8A6428~r1.1~w0~h0", "Steel#FFDC80~r0.35~h0", "Steel#D8855A~r0.6~h0.1", "Steel#8A6428~r1~w0~h0"]
    blade = K.blade("Blade", 0.4, L, right, left, thick=0.075, kind="cleaver", family="Gold", families=families, both_edges=False, edge=0.05,
                    stations=(0, 0.09, 0.3, 0.55, 0.78, 0.8, 0.83, 0.87, 0.9, 0.92, 0.97, 1), taper=0.3, extra=relief, across=220)
    # repaint the fine blade with the suns
    hi = blade[1]
    co = np.array([p.center for p in hi.data.polygons])
    u = np.clip((co[:, 2] - 0.4) / L, 0, 1)
    t = (co[:, 0] + left(u)) / np.maximum(left(u) + right(u), 1e-5)
    hi.data.polygons.foreach_set("material_index", paint(u, t).astype(np.int32))
    guard = S.bar("Guard", "Brass", [(-0.5, 0, 0.62), (-0.62, 0, 0.44), (-0.42, 0, 0.31), (0, 0, 0.34), (0.42, 0, 0.31), (0.62, 0, 0.44), (0.5, 0, 0.62)],
                  [(0.02, 0.02), (0.055, 0.06), (0.065, 0.075), (0.115, 0.1), (0.065, 0.075), (0.055, 0.06), (0.02, 0.02)])
    pommel = S.turned("Pommel", "Brass", [(0, -0.08), (0.12, -0.075), (0.19, -0.03), (0.19, 0.03), (0.12, 0.075), (0, 0.08)], 12, at=(0, 0, -1.36), rot=(90, 0, 0),
                      fine_profile=[(0, -0.1), (0.07, -0.09), (0.1, -0.06), (0.17, -0.055), (0.19, -0.03), (0.19, 0.03), (0.17, 0.055), (0.1, 0.06), (0.07, 0.09), (0, 0.1)])
    return [blade, guard, pommel, K.grip("Grip", -1.22, 0.3, curve((-1.22, 0.076), (-0.6, 0.1), (0.3, 0.092)), "ito", ["Leather#8A3E34~s2", K.STRAP, "Bone#9C8E78~s3"], pitch=0.2, depth=0.02, stations=4, rings=(0.26, -1.18), ring_family="Brass")]


def moonglaive():
    """Iconic. A silver crescent on a night-dark haft, the moon's phases inlaid up the blade's root."""
    centre, outer = (-0.36, 4.8), 1.0
    a0, a1 = math.radians(-62), math.radians(88)

    def edge(s):
        a = a0 + (a1 - a0) * s
        return centre[0] + outer * np.cos(a), centre[1] + outer * np.sin(a)

    def back(s):  # a second circle, set off centre, leaves the crescent's horns
        x, z = edge(s)
        wide = 0.56 * np.sin(math.pi * np.clip(s, 0, 1) ** 0.85) ** 0.8
        a = a0 + (a1 - a0) * s
        return x - wide * np.cos(a), z - wide * np.sin(a) * 0.75

    def point(s, t):
        (x0, z0), (x1, z1) = back(s), edge(s)
        return x0 + (x1 - x0) * t, z0 + (z1 - z0) * t

    def body(s, t):
        return 0.06 * np.interp(t, (0, 0.35, 1), (0.35, 1, 0)) * np.clip(np.sin(math.pi * s) * 4, 0, 1)

    phases = [(0.2, 0.055), (0.33, 0.075), (0.48, 0.095), (0.63, 0.075), (0.77, 0.055)]

    def paint(s, t):
        out = np.where(1 - t < 0.1, 1, 0)
        out = np.where((np.abs(t - 0.16) < 0.022) & (s > 0.1) & (s < 0.9), 3, out)
        x, z = point(s, t)
        for i, (at, r) in enumerate(phases):
            cx, cz = point(np.array(at), np.array(0.5))
            d = np.hypot(x - cx, z - cz)
            shift = (i - 2) * r * 0.75
            lit = (d < r) & ((i == 2) | (np.hypot(x - cx - shift, z - cz) > r))
            out = np.where(d < r + 0.012, 3, out)
            out = np.where(lit, 2, out)
        return out
    fine = lambda s, t: body(s, t) - 0.008 * (paint(s, t) == 3)
    blade = S.slab("Crescent", "Silver", point, body, (0, 0.07, 0.16, 0.26, 0.36, 0.46, 0.56, 0.66, 0.76, 0.86, 0.94, 1), (0, 0.35, 1), fine,
                   ["Silver~r0.8~h0.15", "Silver#FFFFFF~r0.4~w0~h0", "Silver#FFFFFF~r0.5~w0~h0", "Silver#4A5064~r1.2~w0~h0"], paint, fine=(760, 220), weight=1.5)
    hook = S.bar("Hook", "Silver", [(0.02, 0, 4.58), (-0.2, 0, 4.58), (-0.4, 0, 4.7), (-0.5, 0, 4.92), (-0.44, 0, 5.16)],
                 [(0.07, 0.1), (0.05, 0.08), (0.04, 0.06), (0.03, 0.042), (0.004, 0.006)], fine_family="Silver~r0.8~h0.15")
    neck = S.bar("Neck", "Silver", [(0, 0, 4.3), (0.0, 0, 4.52), (0.02, 0, 4.65), (0.08, 0, 4.75), (0.2, 0, 4.8)],
                 [(0.105, 0.11), (0.1, 0.115), (0.085, 0.13), (0.07, 0.13), (0.03, 0.08)], fine_family="Silver~r0.8~h0.15", square=3, smooth=2)
    bands = [S.turned(f"Band{i}", "Silver", [(0.075, z), (0.105, z + 0.02), (0.105, z + 0.1), (0.075, z + 0.12)], 7) for i, z in enumerate((0.75, -1.0))]
    return [K.haft("Shaft", -2.6, 4.35, curve((-2.6, 0.078), (0, 0.086), (4.35, 0.076)), "Obsidian", "Obsidian#9A90B0~r2.2", wraps=((-0.95, 0.72),), wrap_families=("Leather#3C4058", "Leather#22243A"), knots=False),
            S.turned("Socket", "Brass", [(0.08, 4.0), (0.12, 4.04), (0.115, 4.3), (0.135, 4.38), (0.12, 4.5), (0, 4.52)], 8, fine_profile=[(0.08, 4.0), (0.125, 4.02), (0.125, 4.07), (0.1, 4.1), (0.1, 4.28), (0.14, 4.34), (0.14, 4.42), (0.11, 4.5), (0, 4.52)]),
            blade, hook, neck, bands, S.turned("Butt", "Brass", [(0, -2.86), (0.05, -2.8), (0.11, -2.66), (0.1, -2.5), (0.075, -2.48)], 7)]


ITEMS = {
    "Dagger": dagger, "Karambit": karambit, "Sword": sword, "Rapier": rapier, "Longsword": longsword,
    "Katana": katana, "Saya": saya, "Sabre": sabre, "Gladius": gladius, "Scutum": scutum, "Greatsword": greatsword,
    "Spear": spear, "Qiang": qiang, "Dory": dory, "Aspis": aspis, "Bo": bo, "Greataxe": greataxe,
    "BeardedAxe": bearded_axe, "RoundShield": round_shield, "Mace": mace, "KaliStick": kali_stick,
    "WillowBlade": willow_blade, "Twinsun": twinsun, "Moonglaive": moonglaive,
}
BRASS_HILTS = ("Rapier", "Katana", "Sabre", "Greatsword")
METAL_ITEMS = {f"{name}{metal}": M.work(ITEMS[name], metal, name in BRASS_HILTS) for metal in M.CRAFTS
               for name in ("Dagger", "Sword", "Mace", "Spear", "Greataxe", "Longsword", "RoundShield", "Rapier", "Katana", "Sabre", "Greatsword")}  # see weapon_metals.py
MAP_SIZE: dict[str, int] = {}  # all at forge.MAP_SIZE (512), as before
