"""Purpose: the small works a captain earns by deeds (CompanyData.Works): ten little things on deck, rail and hull, three steps each, for every ship:
one or two of a thing, then more and larger, then a third step that is seen from another ship and carries something of the deed itself.
Dependencies: game.py, yard.py, meshkit.py, finish.py (bpy), trimesh; the finished ships, their fits and parts as glb; the list from ShipCrew.places, mounts and floors (see clear_places.py).
Public: python3 works.py <out> <folder of ships' glb> <folder of parts' glb> <list> <ship,ship...> -> <ship>-works.glb with meshes Fit_Work_<id><step>, lamps also ...Light. Each step adds to the one before. Sizes in studs: a bucket is a bucket on any ship.
"""
import math
import os
import sys
import zlib
import numpy as np
import trimesh
import fleet
from game import lines
from meshkit import V, rotx, roty, rotz
from parts import dab, water
from waterline import FILES
from yard import PI, Ship, ring

flag = lambda T: np.array([T[:, 0], T[:, 1], T[:, 2] * np.sign(T[2, 2])]).T  # the last axis always runs aft
OAK, PITCH, IRON, ROPE = (1.02, .88, .72), (.20, .18, .17), (.80, .78, .78), (1.02, .92, .74)
LACK = ((.42, .54, .66), (.80, .62, .40), (.44, .60, .44), (.72, .38, .30), (.98, .94, .86), (.40, .38, .38))  # what other ships were painted with, long bleached


def cloud(path, skip=(), only=None, grain=10):
    """Points all over the skin of a model, so that empty room can be told from timber."""
    if not os.path.exists(path): return np.zeros((0, 3))
    P = []
    for n, g in trimesh.load(path).geometry.items():
        if n.startswith(skip) or (only and not any(o in n for o in only)): continue
        t, a = g.triangles, g.area_faces; i = np.repeat(np.arange(len(t)), np.maximum(1, np.ceil(a * grain)).astype(int)); r = np.random.default_rng(1).random((len(i), 2)); m = r.sum(1) > 1; r[m] = 1 - r[m]
        P.append(t[i, 0] + r[:, :1] * (t[i, 1] - t[i, 0]) + r[:, 1:] * (t[i, 2] - t[i, 0]))
    return np.concatenate(P) if P else np.zeros((0, 3))


class Room:
    """What is free on her: everything in studs."""
    def __init__(self, id, ships, parts, listing):
        name = next(n for n, f in FILES.items() if f == id); self.id = id
        self.P = np.concatenate([cloud(f"{ships}/{id}.glb", ("Sail", "Furled", "Stump", "Glow", "Oar")), cloud(f"{parts}/{id}-parts.glb", (), ("BoardingBridge", "WaveBoard", "OilKettle", "DrownedBell")), cloud(f"{ships}/{id}-fits.glb", ("Fit_Plat",))])
        self.P = self.P[np.argsort(self.P[:, 2])]; self.Z = self.P[:, 2].copy()
        rows = [l.rstrip("\n").split("\t") for l in open(listing)]; rows = [r for r in rows if len(r) > 2 and r[1] == name]
        self.folk = np.array([[float(q) for q in r[5:8]] for r in rows if r[0] == "P"] + [[float(r[4]), float(r[5]) - 3.8, float(r[6])] for r in rows if r[0] == "M"] or [[0, -99, 0]])
        self.floors = [[float(q) for q in r[2:7]] for r in rows if r[0] == "F"]; self.taken = []

    def full(self, lo, hi): q = self.P[np.searchsorted(self.Z, lo[2]):np.searchsorted(self.Z, hi[2])]; return int(((q > lo) & (q < hi)).all(1).sum())
    def take(self, lo, hi): self.taken.append((np.array(lo), np.array(hi)))
    def clash(self, lo, hi): return any((lo < b).all() and (hi > a).all() for a, b in self.taken)

    def deck(self, w, d, h, want=0.0, slack=0):
        """A free place on a floor for something w (across) x d (along) x h, out of everyone's way and close to her side; want: where along her (-1 bow, 1 stern). -> (point, side)."""
        best, reach = None, max(f[3] for f in self.floors)
        for x0, x1, z0, z1, y in self.floors:
            for x in np.arange(x0 + w / 2, x1 - w / 2 + .01, .5):
                for z in np.arange(z0 + d / 2, z1 - d / 2 + .01, .75):
                    lo, hi = np.array((x - w / 2, y + .45, z - d / 2)), np.array((x + w / 2, y + h, z + d / 2)); f = self.folk; near = f[abs(f[:, 1] - y) < 3]
                    if self.clash(lo, hi) or (len(near) and np.hypot(near[:, 0] - x, near[:, 2] - z).min() < (1.5 - .8 * slack) + max(w, d) / 2): continue
                    if abs(x) < 1.5 + w / 2 and x1 - x0 > 8 and not slack: continue  # the way fore and aft stays open
                    edge = min(x - w / 2 - x0, x1 - x - w / 2); cost = edge * .5 + abs(z / reach - want) * 3
                    if best is not None and cost >= best[0]: continue
                    n = self.full(lo, hi); under = self.full((x - w / 2, y - .7, z - d / 2), (x + w / 2, y + .44, z + d / 2))
                    if n > 2 or under < w * d * 2: continue
                    best = (cost, x, y, z)
        if not best: return None
        _, x, y, z = best; self.take((x - w / 2, y, z - d / 2), (x + w / 2, y + h, z + d / 2)); return V(x, y, z), (1 if x > 0 else -1)



WINE, UNDYED, SLATE, LINE, STEEL = (.60, .20, .18), (1.0, .93, .78), (.42, .52, .58), (1.0, .90, .70), (.36, .35, .37)

DARK = ("jaeger", "deepmaw")  # hulls so dark that only pale wood shows on them


def ribbon(m, p, l, w, hue, Q, seed, rows=6):
    """A strip of old cloth that the wind carries aft; it hangs where it hangs, the ship does the moving."""
    q = np.random.default_rng(seed); ph = q.random() * 6; out = q.uniform(-.25, .25); E = np.linspace(0, 1, rows); g = [[p + V(l * t * out + .10 * l * t * math.sin(ph + 5 * t), -l * .34 * t ** 1.4 + .07 * l * math.sin(ph + 7 * t) * t - y * w * (1 - .35 * t), l * .86 * t) for t in E] for y in (0, 1)]
    for f in (1, -1): n0, v0 = len(m.f), len(m.v); m.quadgrid([[Q(x + V(f * .02, 0, 0)) for x in r] for r in g], lambda i, j: (.3 + j * .004, .3 + i * .004)); m.facing(n0, lambda _q, f=f: (f, 0, 0)); dab(m, v0, lambda i, _q: [c * (1.05 - .25 * (i % rows) / (rows - 1)) for c in hue])


def mast(id):
    """Where her main mast stands: x, z, foot, top, in studs (ShipConfig)."""
    import re
    name = next(n for n, f in FILES.items() if f == id); cfg = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ShipConfig.lua")).read(); h = cfg[cfg.index("\n\t%s = {" % name):].split("\n\t}")[0]; h = h[h.index("mast = {"):]; h = h[:h.index("}")]
    return [float(m.group(1)) if (m := re.search(r"\b%s = (-?[\d.]+)" % k, h)) else 0.0 for k in ("x", "z", "foot", "top")]

def works(id, ships, parts, listing):
    s, G = lines(id), fleet.FLEET[id][6]; o = Ship(id); o.L = s.L; rnd = np.random.default_rng(zlib.crc32(id.encode())); R = Room(id, ships, parts, listing); twin = getattr(s, "twin", 0) * G
    size = float(np.clip((s.L * G / 45) ** .30 * 1.12, .78, 1.55)); Q = lambda v: V(*v) / G; told = {}
    fit = lambda w, n, tex, tint=(1, 1, 1), smooth=30, tail="": o.m(f"Fit_Work_{w}{n}{tail}", tex, smooth, tint)
    def box(m, c, sz, hue, T=None): n0 = len(m.v); m.box(Q(c), Q(sz), T); dab(m, n0, lambda i, q: hue)
    def tube(m, P, r, hue, sides=4, **k): n0 = len(m.v); r = [q / G for q in r] if hasattr(r, "__len__") else r / G; m.tube([Q(p) for p in P], r, sides, **k); dab(m, n0, lambda i, q: hue)
    def loft(m, rings, hue, **k): n0 = len(m.v); m.loft([[Q(p) for p in g] for g in rings], **k); dab(m, n0, lambda i, q: hue)
    def side(a, u, sd, out=0.0): p, T = s.at(a, u, sd, out / G); return p * G + V(twin * sd, 0, 0), flag(T)
    def coil(m, c, r, n=3, t=.13, T=np.eye(3), hue=[f * 2.1 for f in ROPE]):
        for i in range(n): tube(m, [c + T @ V(math.cos(q) * r * (1 - .05 * i), t + i * t * 1.7, math.sin(q) * r * (1 - .05 * i)) for q in np.linspace(0, 2 * PI, 9)], t, [f * (.8 + .25 * (i % 2)) for f in hue], 3, up=tuple(T @ V(0, 1, 0)), cap=False)
    rim = lambda a, sd: V(sd * (s.hp(a, 1)[0] * G + twin), s.rail(a) * G, s.hp(a, 1)[2] * G)
    def rail(w, h, sides=(1, -1), want=0.0, inboard=1.1, down=1.0, lo_=-.86, hi_=.90):
        """A free stretch of rail, w along her, h up, the same on both sides. -> where along her."""
        best = None
        for a in np.linspace(lo_, hi_, 89):
            n = 0
            for sd in sides:
                p = rim(a, sd); x = sorted((p[0] + sd * .3, p[0] - sd * inboard)); lo, hi = np.array((x[0], p[1] + .25, p[2] - w / 2)), np.array((x[1], p[1] + h, p[2] + w / 2)); n += 99 * R.clash(lo - (0, down, 0), hi) + R.full(lo, hi)
                if down > 1: n += R.full((min(p[0] - sd * .55, p[0] - sd * inboard), p[1] - down, p[2] - w / 2), (max(p[0] - sd * .55, p[0] - sd * inboard), p[1] - .2, p[2] + w / 2)) * .5
            cost = n + abs(a - want) * 3
            if best is None or cost < best[0]: best = (cost, a, n)
        for sd in sides: p = rim(best[1], sd); x = sorted((p[0] + sd * .3, p[0] - sd * inboard)); R.take((x[0], p[1] - down, p[2] - w / 2), (x[1], p[1] + h, p[2] + w / 2))
        told.setdefault("rail", []).append((round(best[1], 2), best[2])); return best[1]
    def spot(w, d, h, want, what):
        for f, slack in ((1, 0), (.85, 0), (.85, 1), (.68, 1), (.55, 1)):  # a small deck gets a small thing
            got = R.deck(w * f, d * f, h * f, want, slack)
            if got: return (*got, f)
        told.setdefault("no room", []).append(what); return None

    sea = water(id); level = lambda a: float(np.clip((sea - s.keel(a)) / (s.rail(a) - s.keel(a)), 0, 1)); hooks = [(a, 1.6 * q / s.L) for a, q, sd in getattr(s, "catted", [])]
    def wall(a, y, sd, out=.25): p, T = side(a, float(np.clip(1 + y / ((s.rail(a) - s.keel(a)) * G), 0, 1)), sd, out * size); return V(p[0], s.rail(a) * G + y, p[2])
    def hang(w, drop, want=0.0):
        """Free room on the outside of her rail for something w long that reaches drop below the cap, the same on both sides."""
        best = None
        for a in np.linspace(-.80, .84, 83):
            n = 0
            for sd in (1, -1):
                p = wall(a, -.2, sd, .35); lo, hi = np.array((min(p[0], p[0] + sd * 1.2 * size), p[1] - drop, p[2] - w / 2)), np.array((max(p[0], p[0] + sd * 1.2 * size), p[1] + .3, p[2] + w / 2)); n += R.full(lo, hi) + 400 * R.clash(lo, hi)
            n += 400 * any(abs(a - b) < k + w / (2 * s.L * G) for b, k in hooks); cost = n / (w * drop) + abs(a - want) * 6
            if best is None or cost < best[0]: best = (cost, a, n)
        for sd in (1, -1): p = wall(best[1], -.2, sd, .1); R.take((min(p[0], p[0] + sd * 1.3 * size), p[1] - drop, p[2] - w / 2), (max(p[0], p[0] + sd * 1.3 * size), p[1] + .3, p[2] + w / 2))
        told.setdefault("hung", []).append((round(float(best[1]), 2), best[2])); return best[1]
    def wedges(m, place, x0, x1, h, hue, seed=0, tally=False):
        """A line of script pressed with a reed, a small head and a long thin tail; as a tally only strokes in threes. place(x, y) -> (point, axes)."""
        q = np.random.default_rng(seed + 5); x = x0; DOWN, ALONG, SLANT = V(0, -1, 0), V(0, 0, 1), V(0, -.6, .8)
        def one(cx, cy, d, l):
            p, T = place(cx, cy); e = np.cross(d, V(1, 0, 0)); w = .13 * h; n0, v0 = len(m.f), len(m.v); m.v += [Q(p + T @ z) for z in (e * w, -e * w, d * .24 * h - e * .035 * h, d * l, d * .24 * h + e * .035 * h)]; m.f += [[v0, v0 + 1, v0 + 2, v0 + 4], [v0 + 2, v0 + 3, v0 + 4]]; m.uv += [[(.1, .1), (.12, .1), (.12, .12), (.1, .12)], [(.1, .1), (.12, .1), (.11, .12)]]; m.facing(n0, lambda _q: T @ V(1, 0, 0)); dab(m, v0, lambda i, _q: hue)
        while x < x1:
            if tally:
                n = int(q.integers(2, 10)); wide = min(n, 3)
                for i in range(n): one(x + (i % 3) * .30 * h, (.44 - .32 * (i // 3)) * h, DOWN, .30 * h)
                x += wide * .30 * h + .55 * h; continue
            kind = int(q.integers(0, 4))
            if kind != 1: [one(x + .12 * h + i * .26 * h, .46 * h, DOWN, .9 * h) for i in range(1 + (kind == 2))]
            if kind != 0: [one(x, (.22 - i * .34) * h, ALONG, .72 * h) for i in range(2 + (kind == 1))]
            if kind == 3: one(x + .55 * h, .40 * h, SLANT, .42 * h)
            x += h * (1.02 if kind else .55)

    grand = float(np.clip((s.L * G / 55) ** .8, 1, 2.0))  # the third steps must still read on the largest
    proud = float(np.clip(s.L * G / 62, .30, 1.0)); busy = float(np.clip(s.L * G / 60, .45, 1.6))  # how far a plank must stand off to clear her strakes; how many she has room for
    # ---- caulking: fresh oak let into her sides, tar round every piece
    used = []
    big_ = 1 + (grand - 1) * .5
    for n, many in ((1, 3), (2, 8)):
        m = fit("Caulking", n, "wood_deck")
        for sd in (1, -1):
            for _ in range(max(1, round(many * busy))):
                for _try in range(60):
                    a = rnd.uniform(-.80, .84); wl = level(a); u = wl + (1 - wl) * rnd.uniform(.10, .74); l = (1, 1.3)[n - 1] * big_ * rnd.uniform(2.6, 5.6) * size * (.6 + .4 * proud) / (s.L * G) / 2; h = (1, 1.35)[n - 1] * big_ * rnd.uniform(.50, .74) * size * (.6 + .4 * proud)
                    if all(abs(a - b) > l + k + .02 or abs(u - v) * (s.rail(a) - s.keel(a)) * G > 1.6 * size * big_ or sd != e for b, v, k, e in used) and all(abs(a - b) > l + k for b, k in hooks): break
                used.append((a, u, l, sd)); tone = .62 + .46 * rnd.random()
                for grow, out, hue in ((.13 * size, .34 * proud, PITCH), (0, .42 * proud, [c * tone for c in OAK])):  # the tar squeezes out round the plank
                    for f in (1,):
                        E = np.linspace(a - l - grow / (s.L * G), a + l + grow / (s.L * G), 6); n0, v0 = len(m.f), len(m.v); g = []
                        for w, lift in ((-1.0, -.2), (-1, out), (1, out), (1, -.2)): g.append([Q(p + T @ V(0, w * (h / 2 + grow), 0)) for p, T in (side(e, u, sd, lift) for e in E)])
                        m.quadgrid(g, lambda i, j: (j * .16, i * .12)); m.facing(n0, lambda q, sd=sd: (sd, 0, 0)); dab(m, v0, lambda i, q, hue=hue: hue)
                for e in (-.85, .85):
                    for y in (-.25, .25): p, T = side(a + l * e, u, sd, .42 * proud + .02); box(m, p + T @ V(0, y * h, 0), (.10, .12, .12), IRON, T)
    # ---- stem bands: hot iron bent round the stem
    for n, u in ((1, .86), (2, .68), (2, .50)):
        m = fit("StemBands", n, "iron"); w = (.50, .62)[n - 1] * size
        for hull in ((1, -1) if twin else (0,)):
            C = V(hull * twin, 0, 0); far = -.76 if s.L * G < 60 else -.84; half = lambda sd: [s.at(a, u, sd, (.14 + .36 * proud) / G)[0] * G + C for a in np.linspace(-.975, far, 7)]
            stem = V(0, *s.hp(-1, u)[1:]) * G + C + V(0, 0, -.22 * size - .2 * proud); A, B = half(1), half(-1); tube(m, A[::-1] + [stem] + B, [w * .6] + [w] * 13 + [w * .6], (1, .97, .95), 4, flat=.34, up=(0, 1, 0), twist=PI / 4)
            box(m, stem + V(0, 0, -.1 * size), (.5 * size, 1.35 * w, .55 * size), (1.1, 1.06, 1.02))
            for L_ in (A, B):
                for p in L_[1::2]: box(m, p + V(np.sign(p[0] - C[0]) * .16, 0, 0), (.26, .26, .26), (1.3, 1.26, 1.2))
    # ---- what hangs on or stands over her rail
    small = s.L * G < 25
    for n, at, grow in ((1, (.95,), 1.25), (2, (.10,) if small else (.50, .05), 1.4), (3, (-.62,), 2.7 * grand if not small else 1.9)):  # deck lamps, in pairs: two aft, a row of them, then two great ones at the bow under an iron moon
        m, g = fit("DeckLamps", n, "iron"), fit("DeckLamps", n, "glow", (1.0, .56, .24), 20, "Light")
        for want in at:
            a = rail(1.0 * min(grow, 2), 3.2 * size * grow, want=want * .9, inboard=.5, lo_=-.35 if n == 2 else -.86, hi_=-.3 if n == 3 else .9)
            for sd in (1, -1):
                p = rim(a, sd) + V(-sd * .15, -.3, 0); k = .70 * size * grow; h = 1.7 * size * (1 if grow < 1.3 else min(1.1 * grow, 3.8)); hue = (.9, .86, .84); t_ = min(2.2, grow)
                tube(m, [p, p + V(0, h, 0)], [.15 * size * t_, .11 * size * t_], hue, 5, up=(1, 0, 0)); c = p + V(0, h, 0); hex_ = lambda y, r: [c + V(math.cos(t) * r * k, y * k, math.sin(t) * r * k) for t in np.arange(6) * PI / 3]
                loft(m, [hex_(0, .2), hex_(.06, .62), hex_(.22, .62)], hue); loft(m, [hex_(1.55, .74), hex_(1.68, .72), hex_(2.1, .12)], hue); loft(g, [hex_(.22, .42), hex_(.9, .52), hex_(1.55, .42)], (1, 1, 1))
                for t in np.arange(3) * PI * 2 / 3: d = V(math.cos(t), 0, math.sin(t)) * .60 * k; tube(m, [c + d + V(0, .1 * k, 0), c + d + V(0, 1.6 * k, 0)], .07 * k, hue, 3, up=(0, 0, 1) if abs(d[2]) < .4 * k else (1, 0, 0))
                if n == 3: [tube(m, [c + V(0, 2.75 * k, 0) + V(0, math.sin(t) * .62 * k, math.cos(t) * .62 * k) for t in np.linspace(-PI * 1.22, PI * .22, 9)], [.01, .08 * k, .13 * k, .17 * k, .19 * k, .17 * k, .13 * k, .08 * k, .01], (1.5, 1.45, 1.35), 4, up=(1, 0, 0))]
    def hook(m, top, k, sd):
        """A boarding hook with four flukes, hanging from an iron peg by its own rope."""
        peg = top + V(sd * .62 * k, 0, 0); tube(m, [top - V(sd * .25 * k, 0, 0), peg, peg + V(0, .22 * k, 0)], .09 * k, STEEL, 4, up=(0, 0, 1)); eye = peg - V(0, .55 * k, 0); foot = eye - V(0, 1.45 * k, 0)
        tube(m, [peg, eye], .07 * k, LINE, 4, up=(0, 0, 1)); tube(m, [eye, foot], [.10 * k, .14 * k], STEEL, 5, up=(0, 0, 1))
        for t in np.arange(4) * PI / 2 + PI / 4: d = V(math.cos(t), 0, math.sin(t)); tube(m, [foot, foot + d * .42 * k - V(0, .16 * k, 0), foot + d * .74 * k + V(0, .14 * k, 0), foot + d * .70 * k + V(0, .62 * k, 0)], [.14 * k, .12 * k, .09 * k, .01], STEEL, 4, up=(0, 1, 0))
        coil(m, peg - V(0, .66 * k, .95 * k), .50 * k, 4, .10 * k, np.array([(0, 1, 0), (1, 0, 0), (0, 0, 1)]).T.astype(float), LINE); tube(m, [peg - V(0, .05 * k, .1 * k), peg - V(0, .1 * k, .95 * k)], .08 * k, LINE, 4, up=(1, 0, 0))
    for n, want, grow in ((1, -.18, 1), (2, .30, 1.25), (2, -.52, 1.25)):  # grapnels: on a peg under the cap, the line coiled beside each
        m = fit("Grapnels", n, "wood_deck"); k = size * grow; a = hang(2.3 * k, 2.2 * k, want)
        for sd in (1, -1): hook(m, wall(a, -.25 * k, sd), k * .92, sd)
    # ---- taken boards: a plank from every ship she has beaten, one over the other by the stern
    told_boards = []; big = 1 + (grand - 1) * .8
    for n, many in ((1, 2), (2, 4)):
        m = fit("TakenBoards", n, "wood_deck")
        for sd in (1, -1):
            for j in range(many):
                i = len([q for q in told_boards if q == sd]); told_boards.append(sd); l = big * rnd.uniform(4.2, 6.8) * size * (.55 + .45 * proud); h = big * rnd.uniform(.75, 1.0) * size * (.7 + .3 * proud); col = LACK[(i * 5 + (sd < 0) * 2) % 6]; col_, row = i % 2, i // 2
                a = .80 - col_ * 6.4 * big * size / (s.L * G) + rnd.uniform(-.02, .02); H = (s.rail(a) - s.keel(a)) * G; u = .93 - (1.18 * big * size * row + .15 + .5 * (big - 1) * size) / H; lean = rnd.uniform(-.09, .09); X = np.linspace(-l / 2, l / 2, 6); ends = rnd.uniform(-.35, .35, (2, 2))
                def on(x, y, out): p, T = side(a + x / (s.L * G), u, sd, out); return Q(p + T @ V(0, y + x * lean, 0))
                n0, v0 = len(m.f), len(m.v); g = [[on(x + (ends[0][int(y > 0)] if x == X[0] else ends[1][int(y > 0)] if x == X[-1] else 0), y * h / 2, out) for x in X] for y, out in ((-1, -.1), (-1, (.50 + .12 * col_) * proud), (-.33, (.54 + .12 * col_) * proud), (.33, (.54 + .12 * col_) * proud), (1, (.50 + .12 * col_) * proud), (1, -.1))]
                m.quadgrid(g, lambda i, j: (j * .18, i * .11)); m.facing(n0, lambda q, sd=sd: (sd, 0, 0)); worn = rnd.uniform(.55, 1.25, 40); dab(m, v0, lambda i, q, col=col, worn=worn: [c * (.35 if i // 6 in (0, 5) else worn[i % 40]) * (1.0 if id in DARK else .8) + .12 for c in col])
                for x in (-.36, .36): p, T = side(a + l * x / (s.L * G), u, sd, (.60 + .12 * col_) * proud); box(m, p + T @ V(0, l * x * lean, 0), (.16, .22, .22), (.36, .34, .34), T)
    # ---- what stands on her deck
    for n, wants in ((1, (-.15,)), (2, (.25, -.45))):  # bolt racks
        m = fit("BoltRacks", n, "wood_deck")
        for want in wants:
            k = size * (1, 1.3)[n - 1]; got = spot(1.1 * k, 3.0 * k, 3.2 * k, want, f"rack {n}")
            if not got: continue
            c, sd, f = got; k = size * f; In = -sd
            for z in (-1.3, 1.3): box(m, c + V(0, 1.0 * k, z * k), (.24 * k, 2.0 * k, .24 * k), (.72, .62, .54)); box(m, c + V(0, .1 * k, z * k), (1.0 * k, .2 * k, .3 * k), (.72, .62, .54))
            for y, x in ((.55, .0), (1.75, .0)): box(m, c + V(x, y * k, 0), (.5 * k, .16 * k, 2.9 * k), (.86, .76, .66))
            for j in range(6):
                z = (-1.05 + j * .42) * k; t = rnd.uniform(-.05, .05); p, q = c + V(In * .18 * k, .12, z), c + V(-In * .05 * k, 2.75 * k, z + t); d = (q - p) / np.linalg.norm(q - p); tube(m, [p, q], .060 * k, (.86, .72, .58), 5, up=(0, 0, 1)); tube(m, [p + d * .32 * k, p + d * .12 * k, p], [.07 * k, .13 * k, .01], (.42, .41, .42), 4, up=(0, 0, 1), flat=.5)
                for w in (0, 1):  # two crossed vanes, grey as a gull
                    f = V(1, 0, 0) if w else V(0, 0, 1); g_ = V(0, 0, 1) if w else V(1, 0, 0); loft(m, [[q - d * y * k + f * e * o_ * k + g_ * h_ * .018 for e, h_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y, o_ in ((.02, .13), (.14, .19), (.55, .17), (.72, .05))], (1.20, 1.16, 1.08) if j % 3 else (.60, .56, .54))
    for n, want in ((1, .15), (2, .60), (2, -.40)):  # sand buckets: three under a board on two legs
        m = fit("SandBuckets", n, "wood_hull"); k = (.95, 1.25)[n - 1] * size; got = spot(1.15 * k, 3.2 * k, 2.1 * k, want, f"buckets {n}")
        if not got: continue
        p, sd, f = got; k *= f; top = p + V(0, 1.72 * k, 0); box(m, top + V(0, .08 * k, 0), (.55 * k, .16 * k, 3.1 * k), (1.25, 1.12, .98))
        for e in (-1.42, 1.42): box(m, p + V(0, .86 * k, e * k), (.24 * k, 1.72 * k, .20 * k), (1.05, .92, .80)); box(m, p + V(0, .08 * k, e * k), (1.05 * k, .16 * k, .24 * k), (1.05, .92, .80))
        for j in (-1, 0, 1):
            c = top + V(0, -1.38 * k, j * .88 * k); q = lambda y, r: [c + V(math.cos(t) * r * k, y * k, math.sin(t) * r * k) for t in np.arange(8) * PI / 4]
            loft(m, [q(0, .27), q(.72, .38)], (1.55, 1.15, .92)); [loft(m, [q(y, r + .03), q(y + .1, r + .045)], (.50, .48, .48), capends=False) for y, r in ((.10, .28), (.52, .355))]; loft(m, [q(.72, .33), q(.84, .05)], (3.0, 2.6, 2.0))
            tube(m, [c + V(0, .70 * k, -.36 * k), c + V(0, 1.16 * k, -.16 * k), c + V(0, 1.34 * k, 0), c + V(0, 1.16 * k, .16 * k), c + V(0, .70 * k, .36 * k)], .045 * k, (2.0, 1.8, 1.5), 3, up=(1, 0, 0))
    def barrel(m, c, r, h, hue):
        q = lambda y, w: [c + V(math.cos(t) * r * w, y * h, math.sin(t) * r * w) for t in np.arange(10) * PI / 5]
        loft(m, [q(0, .80), q(.25, .97), q(.5, 1.03), q(.75, .97), q(1, .80)], hue); loft(m, [q(.97, .70), q(1.0, .70)], [f * .7 for f in hue]); [loft(m, [q(y, w + .025), q(y + .07, w + .03)], (.38, .36, .36), capends=False) for y, w in ((.10, .88), (.80, .93))]
    for n, want, pile in ((1, .35, 1), (2, -.30, 2), (2, .10, 3)):  # lashed barrels, then a crate with them and a stack
        m = fit("LashedBarrels", n, "wood_hull"); k = (1, 1.25)[n - 1] * size; d = (2.3, 3.9, 4.2)[pile - 1] * k; got = spot(1.9 * k, d, 2.4 * k if pile < 3 else 3.6 * k, want, f"barrels {n}")
        if not got: continue
        c, sd, f = got; k *= f; d *= f; r, h = .56 * k, 1.75 * k; brown = lambda: [f * (1.15 + .4 * rnd.random()) for f in (1.0, .86, .70)]
        for z in (-.58, .58): barrel(m, c + V(0, 0, z * k - (d - 2.3 * k) / 2), r, h * (1 if z < 0 else .92), brown())
        top = [c + V(sd * .75 * k, .1, -.58 * k - (d - 2.3 * k) / 2)]
        if d > 2.4 * k:
            x = c + V(0, 0, 1.15 * k); T = roty(rnd.uniform(-.12, .12)); box(m, x + V(0, .7 * k, 0), (1.35 * k, 1.4 * k, 1.35 * k), (1.15, .98, .80), T)
            for y in (.12, 1.28): box(m, x + V(0, y * k, 0), (1.46 * k, .18 * k, 1.46 * k), (.80, .66, .54), T)
            if pile == 3: barrel(m, x + T @ V(0, 1.4 * k, 0), .45 * k, 1.25 * k, brown())
        for e in (-1, 1):  # a rope over them, made fast on the deck
            Z = c[2] - (d - 2.3 * k) / 2 + e * .58 * k; tube(m, [V(c[0] - .78 * k, c[1] + .05, Z), V(c[0] - .63 * k, c[1] + h * .5, Z), V(c[0] - .52 * k, c[1] + h * .97, Z), V(c[0] - .30 * k, c[1] + h + .04, Z), V(c[0] + .30 * k, c[1] + h + .04, Z), V(c[0] + .52 * k, c[1] + h * .97, Z), V(c[0] + .63 * k, c[1] + h * .5, Z), V(c[0] + .78 * k, c[1] + .05, Z)], .055 * k, (1.9, 1.7, 1.4), 4, up=(0, 0, 1))
    for n, wants in ((1, (.10, -.35)), (2, (.45, -.10, -.55, .65))):  # running gear: new rope in neat coils, a good block on each
        m = fit("RunningGear", n, "rope")
        for want in wants:
            k = size * (1, 1.3)[n - 1]; got = spot(1.7 * k, 1.7 * k, 1.0, want, f"coil {n}")
            if not got: continue
            c, sd, f = got; k *= f
            for y, R_ in ((.11, (.80, .60, .40)), (.30, (.76, .56, .37)), (.48, (.70, .50))):  # laid down flat, ring in ring, one layer on the other
                for i, q_ in enumerate(R_): tube(m, [c + V(math.cos(t) * q_ * k, y * k, math.sin(t) * q_ * k * (1 + .06 * i)) for t in np.linspace(0, 2 * PI, 11)], .115 * k, [v * (.72 + .22 * ((i + int(y * 10)) % 2)) for v in ROPE], 4, up=(0, 1, 0), cap=False)
            T = roty(rnd.uniform(-.7, .7)) @ rotz(.25); b = c + V(0, .80 * k, 0)
            loft(m, [[b + T @ V(x * .17 * k, math.cos(t) * .34 * k * w, math.sin(t) * .24 * k * w) for t in np.arange(8) * PI / 4] for x, w in ((-1, .8), (-.8, 1), (.8, 1), (1, .8))], (.74, .54, .40)); tube(m, [b + T @ V(-.24 * k, 0, 0), b + T @ V(.24 * k, 0, 0)], .09 * k, (.4, .38, .38), 5)
            tube(m, [b + T @ V(0, .3 * k, 0), b + V(.3 * k, .1, .5 * k), c + V(.3 * k, .1, .95 * k)], .07 * k, ROPE, 4, cap=False)
    reach = max(abs(q) for f in R.floors for q in f[2:4])
    for n, (a0, a1) in zip((1, 2, 2), ((-.18, .26), (-.66, -.22), (.30, .74))):  # storm lines: iron pins on the deck and a double rope through them, a step in from her side
        m = fit("StormLines", n, "rope"); best = None; h2 = 2.7 * size
        for x0, x1, z0, z1, y in R.floors:
            lo, hi = max(z0 + .4, a0 * reach), min(z1 - .4, a1 * reach)
            if hi - lo < 5 or x1 <= 1.5: continue
            num = max(2, round((hi - lo) / (8 * size)) + 1)
            for inn in np.arange(.5, max(.6, min(x1 * .6, 6)), .4):
                for shift in (-1.2, 0, 1.2):
                    Z = np.linspace(lo, hi, num) + shift; X = x1 - inn; ok = [all(R.full((X * e - .25, y + .45, z - .25), (X * e + .25, y + h2, z + .25)) < 3 and not R.clash(np.array((X * e - .2, y, z - .2)), np.array((X * e + .2, y + h2, z + .2))) and np.hypot(R.folk[:, 0] - X * e, R.folk[:, 2] - z).min() > .9 for e in (1, -1)) and z0 < z < z1 for z in Z]
                    link = [p and q and all(R.full((X * e - .15, y + 1.2 * size, u), (X * e + .15, y + h2, v)) < 6 for e in (1, -1)) for p, q, u, v in zip(ok, ok[1:], Z, Z[1:])]; score = sum(link) * (hi - lo) / num - inn * .6
                    if sum(link) and (best is None or score > best[0]): best = (score, X, y, Z, link)
        told.setdefault("lines", []).append(sum(best[4]) if best else 0)
        if not best:  # no room on a small deck: along the rail instead
            A = np.linspace(a0, a1, max(4, round((a1 - a0) * s.L * G / (4.5 * size)) + 1)); h3 = 1.7 * size; free = [all(R.full(rim(a, e) + (-.15, .35, -.15), rim(a, e) + (.15, h3, .15)) < 14 and not R.clash(rim(a, e) + (-.05, .4, -.05), rim(a, e) + (.05, h3, .05)) for e in (1, -1)) for a in A]; told["lines"][-1] = "rail %d" % sum(free)
            for e in (1, -1):
                P = [rim(a, e) + V(-e * .1, -.2, 0) for a in A]
                for i, p in enumerate(P):
                    if not free[i]: continue
                    tube(m, [p, p + V(0, h3, 0)], [.12 * size, .09 * size], (.50, .48, .47), 5, up=(1, 0, 0)); [loft(m, [[p + V(math.cos(t) * .2 * size, v * size + d, math.sin(t) * .2 * size) for t in np.arange(6) * PI / 3] for d in (-.07, .07)], ROPE) for v in (.9, 1.6)]
                    if i + 1 < len(P) and free[i + 1]: q = P[i + 1]; c_ = rim((A[i] + A[i + 1]) / 2, e) + V(-e * .1, -.2, 0); [tube(m, [p + V(0, v * size, 0), c_ + V(0, (v - .15) * size, 0), q + V(0, v * size, 0)], .07 * size, ROPE, 4, cap=False) for v in (.9, 1.6)]
            continue
        _, X, y, Z, link = best
        for e in (1, -1):
            for i, z in enumerate(Z):
                if not (link[i] if i < len(link) else 0) and not (i and link[i - 1]): continue
                p = V(X * e, y, z); tube(m, [p, p + V(0, h2, 0)], [.15 * size, .11 * size], (.50, .48, .47), 5, up=(1, 0, 0)); box(m, p + V(0, .1, 0), (.6 * size, .2, .6 * size), (.50, .48, .47)); [loft(m, [[p + V(math.cos(t) * .22 * size, v * size + d, math.sin(t) * .22 * size) for t in np.arange(6) * PI / 3] for d in (-.09, .09)], ROPE) for v in (1.5, 2.55)]; R.take((X * e - .3, y, z - .3), (X * e + .3, y + h2, z + .3))
                if i < len(link) and link[i]: [tube(m, [p + V(0, v * size, 0), V(X * e, y + (v - .28) * size, (z + Z[i + 1]) / 2), V(X * e, y + v * size, Z[i + 1])], .085 * size, ROPE, 4, cap=False) for v in (1.5, 2.55)]
    # ---- the third steps: larger, seen from another ship, each with a mark of its deed
    B = size * 1.25 * grand; CLAY = (.80, .56, .44)
    m = fit("Caulking", 3, "wood_deck")  # one long new strake from bow to stern, and what was mended pressed into it
    tall = 1.35 if grand > 1.3 else 1  # on a great side it must still be a line one sees
    for sd in (1, -1):
        run = lambda a: (lambda w: w + (1 - w) * .40)(level(a)); cuts = [-.74] + sorted(rnd.uniform(-.45, .40, 2)) + [.66]
        for a0, a1 in zip(cuts, cuts[1:]):
            tone = rnd.uniform(.66, .84) * (1.5 if id in DARK else 1)
            for hh, out, hue in ((.78 * B * tall, .58 * proud + .04, PITCH), (.58 * B * tall, .70 * proud + .04, [c * tone for c in OAK])):
                E = np.linspace(a0 + .004, a1 - .004, 12); n0, v0 = len(m.f), len(m.v); m.quadgrid([[Q(p + T @ V(0, w * hh, 0)) for p, T in (side(e, run(e), sd, lift) for e in E)] for w, lift in ((-1, -.2), (-1, out), (1, out), (1, -.2))], lambda i, j: (j * .5, i * .12)); m.facing(n0, lambda q, sd=sd: (sd, 0, 0)); dab(m, v0, lambda i, q, hue=hue: hue)
        half_ = s.L * G; wedges(m, lambda x, y, sd=sd: (lambda p, T: (p + T @ V(0, y, 0), T))(*side(x / half_, run(x / half_), sd, .72 * proud + .07)), -.60 * half_, .56 * half_, .78 * B * tall, PITCH, 1, True)
    m = fit("StemBands", 3, "iron")  # the whole stem in iron, a notch for every ship she has run down, and a ram that shows it
    for hull in ((1, -1) if twin else (0,)):
        C = V(hull * twin, 0, 0); low = float(np.clip(level(-.9) - .05, .05, .6)); rows = 15; back = .10 if s.L * G > 60 else .16; g = []
        for j, u in enumerate(np.linspace(low, .97, rows)):
            reach_ = back * (1.0 if j % 2 else .72) * (1.15 - .35 * abs(j / (rows - 1) - .5)); A, Z_ = [[s.at(a, u, sd, (.20 * size + .34 * proud) / G)[0] * G + C for a in np.linspace(-.985, -.985 + reach_, 4)] for sd in (1, -1)]; g.append(A[::-1] + [V(0, *s.hp(-1, u)[1:]) * G + C - V(0, 0, .30 * size + .34 * proud)] + Z_)
        n0, v0 = len(m.f), len(m.v); m.quadgrid([[Q(p) for p in q] for q in g], lambda i, j: (i * .15, j * .2)); m.facing(n0, lambda q, C=C: (np.sign(q[0] - C[0] / G) * .8, 0, -.6)); dab(m, v0, lambda i, q: [c * (1.5 if i % 9 in (0, 8) else .62 if (i // 9) % 2 else .74) for c in (1, .97, .95)])
        for q in g[1::2]: [box(m, q[i] + V(np.sign(q[i][0] - C[0]) * .08, 0, -.05), (.30 * size,) * 3, (1.5, 1.45, 1.4)) for i in (1, 7)]
        u = float(np.clip(level(-.97) + .12, .1, .8)); p = V(0, *s.hp(-1, u)[1:]) * G + C; n0 = len(m.v); P = [p + V(x * B, y * B, -z * B) for x, y, z in ((0, 0, -.6), (0, 0, .5), (.05, .03, 1.5), (.16, .10, 2.3), (.30, .05, 2.75))]
        tube(m, P, [1.05 * B, 1.0 * B, .84 * B, .70 * B, .42 * B], (.72, .69, .68), 7, flat=.72, up=(0, 1, 0)); [tube(m, [P[1] * (1 - t) + P[3] * t, P[1] * (1 - t) + P[3] * t - V(0, 0, .28 * B)], v * B, (1.15, 1.1, 1.06), 7, flat=.74, up=(0, 1, 0)) for t, v in ((.05, 1.10), (.62, .92))]
    m = fit("TakenBoards", 3, "wood_deck")  # the name board of the greatest of them, in the old script
    for sd in (1, -1):
        l = 9.5 * size * grand * (.55 + .45 * proud); h = 1.7 * size * grand * (.7 + .3 * proud); a = .80 - 3.0 * size * grand / (s.L * G); H = (s.rail(a) - s.keel(a)) * G; u = .97 - .62 * h / H; X = np.linspace(-l / 2, l / 2, 11); lift = .86 * proud + .06; on = lambda x, y, out: (lambda p, T: p + T @ V(0, y, 0))(*side(a + x / (s.L * G), u, sd, out))
        p0, p1 = on(-l / 2, 0, 0), on(l / 2, 0, 0); R.take((min(p0[0], p1[0]) - .5, min(p0[1], p1[1]) - h / 2, p0[2]), (max(p0[0], p1[0]) + .5, max(p0[1], p1[1]) + h / 2, p1[2]))
        for grow, out, hue in ((.16 * size, lift, (.66, .50, .36)), (0, lift + .14, (.34, .40, .42))):
            arch = lambda x: (h / 2) * (.62 + .38 * math.cos(x / l * PI * .92)) + grow; n0, v0 = len(m.f), len(m.v); m.quadgrid([[Q(on(x * (1 + 2 * grow / l), y * arch(x), o_)) for x in X] for y, o_ in ((-1, -.1), (-1, out), (1, out), (1, -.1))], lambda i, j: (j * .16, i * .14)); m.facing(n0, lambda q, sd=sd: (sd, 0, 0)); dab(m, v0, lambda i, q, hue=hue: hue)
        wedges(m, lambda x, y, sd=sd: (on(x, y, lift + .18), side(a + x / (s.L * G), u, sd)[1]), -.40 * l, .36 * l, .92 * h, (1.9, 1.55, 1.0), 2)
    m = fit("BoltRacks", 3, "wood_deck"); k = B; a = hang(4.6 * k, 1.5 * k, -.10)  # heavy bolts along the outside of her rail, drawn out of the ships they struck, a clay tag on each
    for sd in (1, -1):
        c = wall(a, 0, sd); [box(m, c + V(sd * .22 * k, y * k, 0), (.20 * k, .20 * k, 4.7 * k), (.66, .56, .48)) for y in (-.25, -1.05)]
        for j in range(8):
            z = (-1.96 + j * .56) * k; tip = (2.1 + .5 * ((j * 5) % 3) / 2) * k; p, q = c + V(sd * .36 * k, -1.35 * k, z), c + V(sd * .36 * k + rnd.uniform(-.1, .1) * k, tip, z + rnd.uniform(-.12, .12) * k); d = (q - p) / np.linalg.norm(q - p); tube(m, [p, q], .10 * k, [v * rnd.uniform(.75, 1.05) for v in (.72, .64, .54)], 5, up=(0, 0, 1)); tube(m, [q - d * .1 * k, q + d * .14 * k, q + d * .85 * k], [.12 * k, .24 * k, .01], (.44, .44, .46), 4, up=(1, 0, 0), flat=.5)
            tube(m, [p + d * 2.1 * k, p + d * 2.4 * k], .135 * k, ((.46, .22, .20), (1.1, 1.02, .88))[j % 2], 5, up=(0, 0, 1)); box(m, p + d * 1.75 * k + V(sd * .16 * k, 0, 0), (.10 * k, .46 * k, .30 * k), CLAY)
    m = fit("RunningGear", 3, "canvas"); M = mast(id)  # two more stays from her mast to each rail, a great block in every one, and threads that show the wind
    for sd in (1, -1):
        for dz, f in ((.20, .62), (.34, .76)):
            top = V(M[0] * (sd if twin else 1), M[2] + (M[3] - M[2]) * f, M[1]); a = float(np.clip((M[1] + dz * s.L * G) / (s.L * G), -.8, .86)); foot = rim(a, sd) + V(-sd * .2, .05, 0)
            if twin: foot = rim(a, sd) + V(-sd * .2, .05, 0); top = V(sd * M[0], top[1], M[1])
            d = (foot - top) / np.linalg.norm(foot - top); tube(m, [top, foot], .10 * size, [v * .48 for v in ROPE], 4, up=(0, 0, 1)); b = foot - d * 3.2 * B; e = np.cross(d, V(1, 0, 0)); e /= np.linalg.norm(e); x = np.cross(d, e)
            loft(m, [[b + x * v * .30 * B + d * math.cos(t) * .72 * B * w + e * math.sin(t) * .46 * B * w for t in np.arange(8) * PI / 4] for v, w in ((-1, .8), (-.7, 1), (.7, 1), (1, .8))], (.36, .26, .19)); tube(m, [b - x * .42 * B, b + x * .42 * B], .15 * B, (.20, .19, .19), 5); tube(m, [b + e * .3 * B, foot + e * .35 * B], .08 * size, [v * .48 for v in ROPE], 4)
            for j, t in enumerate((.35, .55, .75)): ribbon(m, top * (1 - t) + foot * t, 4.6 * B, .78 * B, (WINE, UNDYED, SLATE)[j], Q, j + 3 * (sd > 0))
    top = V(M[0], M[3] - .6, M[1]); ribbon(m, top, .62 * s.L * G * (1 if s.L * G < 60 else .8), 1.5 * B, WINE, Q, 1, 11); ribbon(m, top - V(0, 1.7 * B, 0), .44 * s.L * G * (1 if s.L * G < 60 else .8), 1.0 * B, UNDYED, Q, 2, 11)  # a long plain streamer from her mast: she has been under way for a while
    m = fit("LashedBarrels", 3, "wood_deck"); k = B; a = hang(4.6 * k, 2.4 * k, .40)  # clay seals from the harbour house at Siren's End, one cord for every ten voyages
    for sd in (1, -1):
        c = wall(a, -.05, sd); box(m, c + V(sd * .12 * k, 0, 0), (.3 * k, .26 * k, 4.6 * k), (.58, .46, .36))
        for j, (z, dr) in enumerate(((-1.75, 1.15), (-.60, 1.65), (.60, 1.2), (1.75, 1.7))):
            p = wall(a + z * k / (s.L * G), -dr * k, sd, .28); p[2] = c[2] + z * k; p[0] = (max if sd > 0 else min)(p[0], c[0] - sd * .1) + sd * .30 * k; r_ = (.56, .66)[j % 2] * k; tube(m, [V(p[0], c[1], p[2]), p + V(0, r_ * .8, 0)], .07 * k, LINE, 4, up=(0, 0, 1))
            loft(m, [[p + V(sd * x * k, math.cos(t) * r_ * w, math.sin(t) * r_ * w * .92) for t in np.arange(11) * PI * 2 / 11] for x, w in ((-.14, .9), (-.05, 1), (.10, 1), (.17, .86))], [v * (.90, 1.08, .82, 1.0)[j] for v in CLAY]); ax = np.array([(sd, 0, 0), (0, 1, 0), (0, 0, 1)]).T.astype(float); wedges(m, lambda x, y, p=p: (p + V(sd * .185 * k, y, x), ax), -.42 * r_, .30 * r_, .62 * r_, (.34, .22, .18), j); wedges(m, lambda x, y, p=p: (p + V(sd * .185 * k, y + .42 * r_, x), ax), -.30 * r_, .1 * r_, .42 * r_, (.34, .22, .18), j + 9)
    m = fit("Grapnels", 3, "wood_deck"); k = 1.75 * size * grand; a = hang(2.6 * k, 2.5 * k, -.34)  # the great boarding hook, still holding a piece of somebody's rail
    for sd in (1, -1):
        t_ = wall(a, -.05 * k, sd); hook(m, t_, k, sd); c = t_ + V(sd * .66 * k, -2.05 * k, .05 * k); box(m, c, (.34 * k, .30 * k, 1.9 * k), LACK[2 if sd > 0 else 0], rotx(.22)); [box(m, c + V(0, e * .28 * k, e * .72 * k), (.20 * k, .7 * k, .18 * k), (.50, .42, .34), rotx(.1)) for e in (-1, 1)]
    m = fit("SandBuckets", 3, "wood_deck"); k = 1.15 * size * grand; a = hang(4.8 * k, 2.3 * k, .12)  # buckets along the outside, each over a board that came through the fire
    for sd in (1, -1):
        c = wall(a, 0, sd); box(m, c + V(sd * .45 * k, .05 * k, 0), (.24 * k, .22 * k, 4.9 * k), (.58, .46, .36)); [box(m, c + V(sd * .15 * k, .05 * k, e * k), (.8 * k, .2 * k, .2 * k), (.58, .46, .36)) for e in (-2.2, 0, 2.2)]
        for j in range(5):
            z = (-1.84 + j * .92) * k; c_ = c + V(sd * .62 * k, -1.42 * k, z); q = lambda y, r: [c_ + V(math.cos(t) * r * k, y * k, math.sin(t) * r * k) for t in np.arange(8) * PI / 4]
            loft(m, [q(0, .28), q(.76, .40)], (.80, .56, .40)); [loft(m, [q(y, r + .03), q(y + .12, r + .05)], STEEL, capends=False) for y, r in ((.10, .29), (.56, .37))]; loft(m, [q(.76, .34), q(.90, .05)], (1.1, 1.0, .82)); tube(m, [c_ + V(0, .74 * k, -.38 * k), c_ + V(0, 1.44 * k, 0), c_ + V(0, .74 * k, .38 * k)], .05 * k, LINE, 3, up=(1, 0, 0))
            p, T = side(a + z / (s.L * G), 1 - 1.25 * k / ((s.rail(a) - s.keel(a)) * G), sd, .36 * proud + .05); box(m, p, (.16 * k, rnd.uniform(1.7, 2.3) * k, .62 * k), (.16, .14, .14) if j % 2 else (.26, .20, .18), T)
    m = fit("StormLines", 3, "canvas")  # a ribbon for every storm, and a charm carved like a breaking wave on each bow
    for a in np.linspace(-.52, .70, int(np.clip(s.L * G / 5.5, 4, 13))):
        if R.full(np.minimum(rim(a, 1) + (-.2, .5, -.2), rim(a, 1) + (.2, .5, -.2)), rim(a, 1) + (.2, 1.8 * size, .2)) > 6: continue
        for sd in (1, -1): p = rim(a, sd) + V(-sd * .1, -.1, 0); j = int(abs(a * 977)) + (sd > 0); tube(m, [p, p + V(sd * .15, 1.9 * size, .1)], [.10 * size, .07 * size], (.34, .28, .23), 4, up=(1, 0, 0)); [ribbon(m, p + V(sd * .14, (1.85 - .3 * i) * size, .1), (4.4 - 1.1 * i) * B, .72 * B, (UNDYED, SLATE, WINE, UNDYED, SLATE)[(j + i) % 5], Q, j + i) for i in range(2)]
    for sd in (1, -1):
        a = next((a for a in (-.70, -.66, -.74, -.62, -.78, -.58) if all(abs(a - b) > k_ + .03 for b, k_ in hooks)), -.66); p, T = side(a, .80, sd, .40 * proud + .10); k = .95 * B; n0 = len(m.v)
        tube(m, [p + T @ V(.04, math.sin(t) * (.20 + .125 * t) * k, math.cos(t) * (.20 + .125 * t) * k) for t in np.linspace(0, PI * 2.6, 22)], [(.10 + .011 * i) * k for i in range(20)] + [.20 * k, .03], (.86, .95, .92), 5, up=tuple(T @ V(1, 0, 0))); [tube(m, [p + T @ V(.02, (-1.25 - .28 * e) * k, x * k) for x in np.linspace(-1.1, 1.1, 5)], [.02, .11 * k, .13 * k, .11 * k, .02], (.72, .82, .80), 4, up=tuple(T @ V(1, 0, 0))) for e in (0, 1)]
    print(id, "size", round(size, 2), told); return o.grow(G)


if __name__ == "__main__":
    import finish
    out, ships, parts, listing = sys.argv[1:5]; tex = finish.pictures(out)
    for id in sys.argv[5].split(","):
        o = works(id, ships, parts, listing); o.name = id + "-works"; print(id, finish.write(o, out, tex))
