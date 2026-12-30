"""Builds the damage pieces the game shows on hurt bodies and closes when they heal: torn cloth and leather (lips, the
skin or underlayer seen through the hole, a hanging flap), split plate, a plate puncture, the flat ink line and ink dot
on skin, one stitch and one ring. All grey: the game tints them. Nothing here is flesh: skin is flat, with an ink line.

Frame: x along the tear, y up the body, z out of it, in studs for a tear one stud long. Tears carry bones: "Rest", then
"U<i>" and "L<i>" on the upper and lower edge at each station; moving a bone onto the centre line shuts the tear there.

python3 pieces.py        writes out/pieces.json (preview, installer) and ../../src/shared/WoundPieceData.lua
python3 pieces.py --fbx  also writes out/<Name>.fbx for the 3D importer (needs bpy)"""
import json, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'out')

def frac(x): return x - math.floor(x)
def chance(n): return frac(math.sin(n * 127.1) * 43758.5453)
def noise(x, seed):
    i = math.floor(x); f = x - i; f = f * f * (3 - 2 * f)
    return (chance(i + seed * 57) * (1 - f) + chance(i + 1 + seed * 57) * f) * 2 - 1
def ragged(x, seed): return noise(x * 3, seed) * .5 + noise(x * 7, seed + 3) * .32 + noise(x * 15, seed + 7) * .34
def ramp(u, a, b): return min(1, max(0, (u - a) / (b - a)))

class Piece:
    def __init__(self, name): self.name, self.v, self.c, self.f, self.w, self.bones = name, [], [], [], [], []
    def point(self, p, shade, weights=None): self.v.append(p); self.c.append(shade); self.w.append(weights or []); return len(self.v) - 1
    def grid(self, rows, flip=False):
        for a, b in zip(rows, rows[1:]):
            for j in range(len(a) - 1):
                quad = [(a[j], b[j], a[j + 1]), (b[j], b[j + 1], a[j + 1])]
                for t in quad: self.f.append(t[::-1] if flip else t)

class Tear:
    """The outline of a tear and where its bones sit."""
    def __init__(self, seed, low, high, peak, rag, bow, slices=60):
        self.seed, self.low, self.high, self.peak, self.rag, self.bow = seed, low, high, peak, rag, bow
        self.us = sorted(set([i / slices * 2 - 1 for i in range(slices + 1)] + list(peak)))
        self.stations = sorted({-.82, -.58, peak[0], (peak[0] + peak[1]) / 2, peak[1], (peak[1] + peak[2]) / 2, peak[2], .8})
    def centre(self, u): return self.bow * (1 - u * u) + .012 * noise(u * 2.2, self.seed + 11)
    def taper(self, u): return max(0, 1 - abs(u) ** 2.2) ** .8
    def rise(self, u):
        a, b, c = self.peak
        return 0 if u <= a or u >= c else ((u - a) / (b - a) if u < b else (c - u) / (c - b))
    def half(self, u, lower):
        base = self.low if lower else self.low * 1.1 + self.high * self.rise(u) ** .8
        return base * self.taper(u) * (1 + self.rag * (.8 if lower else .6) * ragged(u * 4 + 9, self.seed + 5 * lower))
    def weights(self, u, side):
        s = self.stations
        if u <= s[0]: k = ramp(u, -1, s[0]); return [('Rest', 1 - k), (side + '1', k)]
        if u >= s[-1]: k = ramp(u, s[-1], 1); return [(side + str(len(s)), 1 - k), ('Rest', k)]
        for i in range(len(s) - 1):
            if u <= s[i + 1]: k = ramp(u, s[i], s[i + 1]); return [(side + str(i + 1), 1 - k), (side + str(i + 2), k)]
    def bones(self, lip=0, corner=0):
        out = [('Rest', (0, 0, 0), 0, 0)]
        for side, sign in (('U', 1), ('L', -1)):
            for i, u in enumerate(self.stations):
                w = self.half(u, side == 'L')
                out.append((side + str(i + 1), (u / 2, self.centre(u) + sign * w, 0), -sign * w, lip * self.taper(u) ** .6 + (corner * self.rise(u) ** 2.2 if side == 'U' else 0))) # last: how high the edge stands here
        return out
clean = lambda ws: [(b, k) for b, k in ws if k > 1e-4]

def lips(name, t, lip, roll, rag, floor=False, corner=0):
    """Both raised edges. Section: bitten inner edge, crest, then down to nothing on the surface. floor: dark inside, for plate."""
    p = Piece(name); p.bones = t.bones(lip, corner)
    for lower in (0, 1):
        sign, side, rows = (-1 if lower else 1), 'UL'[lower], []
        for u in t.us:
            thin = t.taper(u); w, y0 = t.half(u, lower), t.centre(u)
            h = lip * thin ** .6 * (1 + rag * ragged(u * 4, t.seed + 20 + 3 * lower)) + (0 if lower else corner * t.rise(u) ** 2.2)
            r = roll * thin ** .7 * (1 + (0 if lower else 1.4 * corner / max(lip, 1e-6) * .25 * t.rise(u)))
            row = [(w - .004 * thin, .002, .12), (w + .003 * thin, h * .72, .34), (w + .014 * thin, h, 1), (w + .03 * thin, h * .86, .97), (w + .03 * thin + r * .4, h * .42, .86), (w + .03 * thin + r, .001, .92)]
            ws = clean(t.weights(u, side))
            rows.append([p.point((u / 2, y0 + sign * y, z), s, ws) for y, z, s in row])
        p.grid(rows, flip=bool(lower))
    if floor: hole(None, t, p, lambda u, v: .05 + .06 * abs(2 * v - 1), .003)
    return p

def hole(name, t, into=None, shade=None, z=.004):
    """What is seen through a tear: flat, darker under the upper edge."""
    p = into or Piece(name); p.bones = p.bones or t.bones(); rows = []
    for u in t.us:
        lo, hi, y0 = t.half(u, 1), t.half(u, 0), t.centre(u); row = []
        for j in range(9):
            v = j / 8; ws = {}
            for side, k in (('L', 1 - v), ('U', v)):
                for b, q in t.weights(u, side): ws[b] = ws.get(b, 0) + q * k
            ws = sorted(((b, k) for b, k in ws.items() if k > 1e-4), key=lambda x: -x[1])[:4]; total = sum(k for _, k in ws)
            dark = shade(u, v) if shade else 1 - .72 * ramp(v * (hi + lo), hi + lo - .11, hi + lo) - .4 * ramp(-v * (hi + lo), -.03, 0)
            row.append(p.point((u / 2, y0 - lo + (hi + lo) * v, z + .006 * math.sin(math.pi * v) * t.taper(u)), dark, [(b, k / total) for b, k in ws]))
        rows.append(row)
    p.grid(rows); return p

def flap(name, t):
    """The cloth that was pulled out of the hole, hanging over the lower edge. Its own frame: hinge along x at y 0."""
    p = Piece(name); a, b, c = t.peak; rows = []
    for i in range(15):
        u = a + (c - a) * i / 14; long = t.high * 1.2 * t.rise(u) ** .8 * (1 + .34 * ragged(u * 5, t.seed + 41)); y, z, row = 0, .012, []
        for j in range(9):
            v = j / 8; turn = 2.95 * min(1, v * 3 + .12)
            row.append(p.point(((u - b) / 2 + .03 * v, y, z + .012 * v * math.sin(v * 5 + u * 9)), .72 + .22 * v - .1 * (j == 8)))
            y += math.cos(turn) * long / 8; z += math.sin(turn) * long / 8
        rows.append(row)
    p.grid(rows); n = len(p.v); p.v += p.v[:]; p.c += p.c[:]; p.w += p.w[:]; p.f += [tuple(i + n for i in q[::-1]) for q in p.f]; return p # both faces, with their own normals: it is seen from either side as it folds

def puncture(name):
    """A blade went through plate: a narrow slot, three uneven lips of metal pushed inward. One stud long, hard facets, no rim round it."""
    p = Piece(name); p.hard = True
    def tri(a, b, c, shade): p.f.append(tuple(p.point(q, shade) for q in (a, b, c)))
    # the slot's outline, tip to tip; the lips start on it, slope down to the dark middle and end in torn edges
    top, low = [(-.5, .0), (-.26, .1), (.04, .15), (.28, .105), (.5, .03)], [(-.5, .0), (-.2, -.1), (.08, -.13), (.3, -.075), (.5, .03)]
    for a, b, c, d in zip(top, top[1:], low, low[1:]):
        for q in (((*c, .003), (*d, .003), (*b, .003)), ((*c, .003), (*b, .003), (*a, .003))): tri(*q, .04)
    lip = lambda a, b, tip, s: (tri((*a, .012), (*tip, .005), (*b, .012), s), tri((*b, .012), (*tip, .005), (*a, .012), s))
    [lip(top[i], top[i + 1], tip, k) for i, tip, k in ((0, (-.17, .02), .5), (1, (-.17, .02), .36), (2, (.25, .055), .3), (3, (.25, .055), .44))] # upper lips lie in shadow
    [lip(low[i], low[i + 1], (.12, -.012), k) for i, k in ((1, .7), (2, .95), (3, .6))] # lower ones catch the light
    # the plate round the slot is pulled in: a thin bright bent edge, broad on one side only
    for line, sign, wide in ((top, 1, (.004, .02, .012, .026, .004)), (low, -1, (.004, .03, .05, .018, .004))):
        for i in range(4):
            a, b = line[i], line[i + 1]; c, d = (a[0], a[1] + sign * wide[i]), (b[0], b[1] + sign * wide[i + 1])
            for q in ((( *a, .012), (*b, .012), (*d, .002)), ((*a, .012), (*d, .002), (*c, .002))): tri(*(q if sign < 0 else q[::-1])[::-1], 1 if sign < 0 else .8)
    return p

def ink_line(name, seed=3, n=40):
    """A cut on skin: one flat, crooked, tapering line. One stud long."""
    p = Piece(name); rows = []
    for i in range(n + 1):
        u = i / n * 2 - 1; w = .013 * max(0, 1 - abs(u - .15 * (1 - u * u)) ** 1.7) ** .9 * (1 + .45 * ragged(u * 4, seed)); y = .05 * (1 - u * u) + .02 * noise(u * 3, seed + 2) + .006 * noise(u * 11, seed + 4)
        rows.append([p.point((u / 2, y + s * w, .004 * (s == 0)), 1) for s in (-1, 0, 1)]) # the raised middle gives the box a depth
    p.grid(rows); return p

def ink_dot(name, seed=2, n=28):
    """A stab on skin: a small flat mark, longer one way."""
    p = Piece(name); hub = p.point((0, 0, .004), 1); ring = []
    for i in range(n):
        a = i / n * math.tau; r = .24 + .26 * max(0, math.cos(a)) ** 6 + .2 * max(0, math.cos(a - 2.6)) ** 8 + .1 * max(0, math.cos(a - 4.2)) ** 8 + .04 * noise(i * .9, seed)
        ring.append(p.point((math.cos(a) * r, math.sin(a) * r, 0), 1))
    p.f = [(hub, ring[i], ring[(i + 1) % n]) for i in range(n)]; return p

def tube(p, path, radius, closed=False, sides=6):
    path = [np.array(q, float) for q in path]; n = len(path); rows = []
    for i, q in enumerate(path):
        d = path[(i + 1) % n] - path[i - 1] if closed else path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
        d /= np.linalg.norm(d); x = np.cross(d, (0, 0, 1) if closed else (1, 0, 0)); x /= np.linalg.norm(x); y = np.cross(d, x)
        r = radius if closed else radius * (.45 + .55 * math.sin(math.pi * i / (n - 1)) ** .5)
        rows.append([p.point(tuple(q + (x * math.cos(k / sides * math.tau) + y * math.sin(k / sides * math.tau)) * r), 1) for k in range(sides + 1)])
    p.grid(rows + (rows[:1] if closed else []), flip=True); return p

def strands(p, t):
    """The last threads of the weave, still holding across the tear. They shorten with it as it closes."""
    for k, (u, v, sag) in enumerate(((-.2, -.27, .02), (.27, .2, -.025), (.36, .42, .015))):
        a, b = np.array((u / 2, t.centre(u) + t.half(u, 0), .02)), np.array((v / 2, t.centre(v) - t.half(v, 1), .02)); q = Piece('')
        tube(q, [tuple(a + (b - a) * i / 10 + np.array((sag * math.sin(math.pi * i / 10), 0, .012 * math.sin(math.pi * i / 10)))) for i in range(11)], .0045, sides=4)
        n = len(p.v); p.v += q.v; p.c += [.95] * len(q.v); p.f += [tuple(i + n for i in f) for f in q.f]
        for i in range(11):
            ws = {}
            for side, x, share in (('U', u, 1 - i / 10), ('L', v, i / 10)):
                for bone, w in t.weights(x, side): ws[bone] = ws.get(bone, 0) + w * share
            ws = clean(ws.items()); p.w += [ws] * 5
    return p

def facets(p):
    """Every face on its own, flat and in one shade: torn metal, not a soft rim."""
    v, c, w, f = p.v, p.c, p.w, p.f; p.v, p.c, p.w, p.f, p.hard = [], [], [], [], True
    for q in f:
        shade = sum(c[i] for i in q) / 3; p.f.append(tuple(p.point(v[i], shade, w[i]) for i in q))
    return p

class Rake(Tear):
    """One claw's tear: it bites in deep, then runs out thin."""
    def __init__(self, seed, low, rag, bow, slices=26):
        super().__init__(seed, low, low * .5, (-.75, -.5, .3), rag, bow, slices); self.stations = [-.72, -.25, .4]
    def taper(self, u): return min(1, max(0, (u + 1) / .22)) ** .7 * max(0, (1 - u) / 1.78) ** .62 if u > -1 else 0

# where the four claws went: middle x, y, length, seed. The outer ones caught later and let go sooner, so no two are alike.
RAKES = ((-.03, .245, .74, 4), (.0, .075, 1.0, 9), (.02, -.1, .9, 15), (-.1, -.262, .52, 23))

def join(name, parts, hard=False):
    """Several damages in one mesh. parts: piece, bone prefix, place(x, y) -> (x, y), x scale."""
    p = Piece(name); p.hard = hard; p.bones = [('Rest', (0, 0, 0), 0, 0)]
    for q, prefix, place in parts:
        n = len(p.v); call = lambda b: b if b == 'Rest' else prefix + b
        p.v += [(*place(x, y), z) for x, y, z in q.v]; p.c += q.c; p.f += [tuple(i + n for i in f) for f in q.f]
        p.w += [[(call(b), k) for b, k in w] for w in q.w]; p.bones += [(call(b), (*place(at[0], at[1]), 0), shut, high) for b, at, shut, high in q.bones if b != 'Rest']
    if len(p.bones) == 1: p.bones, p.w = [], [[] for _ in p.v]
    return p

def raked(name, make):
    """make(seed) -> one claw's damage; laid out as the four claws ran, a little fanned."""
    return join(name, [(make(seed), 'ABCD'[k], lambda x, y, x0=x0, y0=y0, long=long: (x0 + x * long, y0 + y + .1 * (y0 * x * long))) for k, (x0, y0, long, seed) in enumerate(RAKES)], getattr(make(4), 'hard', False))

def claw_line(seed, n=30, wide=1):
    """One claw on skin: a flat ink line, broad where it caught, a hair where it left."""
    p = Piece(''); rows = []
    for i in range(n + 1):
        u = i / n * 2 - 1; w = .0165 * wide * (min(1, (u + 1) / .16) ** .6 * max(0, (1 - u) / 1.84) ** .75) * (1 + .5 * ragged(u * 4, seed)); y = .035 * (1 - u * u) + .014 * noise(u * 3, seed + 2) + .005 * noise(u * 11, seed + 4)
        k = min(1.999, max(0, u + 1)); b = int(k); ws = clean([('K%d' % (b + 1), 1 - k + b), ('K%d' % (b + 2), k - b)]) # three bones, only to follow a round head or chest
        rows.append([p.point((u / 2, y + s_ * w, .004 * (s_ == 0)), 1, ws) for s_ in (-1, 0, 1)])
    p.bones = [('Rest', (0, 0, 0), 0, 0)] + [('K%d' % (i + 1), ((i - 1) / 2, 0, 0), 0, 0) for i in range(3)]
    p.grid(rows); return p

def teeth():
    """Two jaws: (x, y, half width, half length, degrees, jaw). The corner teeth went deepest; one of the upper row is missing."""
    out = []
    for jaw, (first, last, count, tall) in enumerate(((24, 156, 8, .37), (-150, -30, 7, .33))):
        for i in range(count):
            if (jaw, i) == (0, 5): continue
            a = first + (last - first) * i / (count - 1) + 3.5 * noise(i * 1.7, 31 + jaw); fang = 1.55 if i in (1, count - 2) else 1.1 if i in (0, count - 1) else .85
            k = fang * (1 + .22 * noise(i * 2.3, 40 + jaw)); r = math.radians(a)
            out.append((math.cos(r) * .47, math.sin(r) * tall, .021 * k, .036 * k, a - 90 + 9 * noise(i * 3.1, 50 + jaw), jaw))
    return out

def bite_ink(name):
    """A bite on skin: a flat ink mark for each tooth, drawn out towards the middle where it dragged."""
    p = Piece(name); p.bones = [('Rest', (0, 0, 0), 0, 0)]
    for k, (x, y, w, h, turn, _) in enumerate(teeth()):
        bone = 'T%d' % (k + 1); p.bones.append((bone, (x, y, 0), 0, 0)); ws = [(bone, 1)]
        c, s_ = math.cos(math.radians(turn)), math.sin(math.radians(turn)); hub = p.point((x, y, .004), 1, ws); ring = []
        for i in range(14):
            a = i / 14 * math.tau; drag = 1.75 if math.sin(a) < 0 else 1; r = 1 + .2 * noise(i * 1.3, k * 7)
            u, v = math.cos(a) * w * r * (1 if math.sin(a) > 0 else max(.12, 1 + .75 * math.sin(a))), math.sin(a) * h * r * drag
            ring.append(p.point((x + u * c - v * s_, y + u * s_ + v * c, 0), 1, ws))
        p.f += [(hub, ring[i], ring[(i + 1) % 14]) for i in range(14)]
    return p

def bitten(name, lip, roll, rag, part, size=1.5, n=14, floor=None):
    """What the teeth did to something worn. part: 'edge' the raised borders, 'hole' what is seen through them. Each hole has a bone above and one below."""
    p = Piece(name); p.bones = [('Rest', (0, 0, 0), 0, 0)]
    for k, (x, y, w, h, turn, _) in enumerate(teeth()):
        w, h = w * size, h * size; c, s_ = math.cos(math.radians(turn)), math.sin(math.radians(turn)); names = 'T%dU' % (k + 1), 'T%dL' % (k + 1)
        def at(i, out, z, shade):
            a = i / n * math.tau; r = 1 + rag * (.7 * noise(i * 1.31 % 9, k * 5 + 1) + .5 * noise(i * 2.9, k * 5 + 2)); drag = 1.35 if math.sin(a) < 0 else 1
            u, v = math.cos(a) * (w * r + out), math.sin(a) * (h * r * drag + out); X, Y = u * c - v * s_, u * s_ + v * c; up = min(1, max(0, .5 + Y / (h * 1.2)))
            return p.point((x + X, y + Y, z), shade, clean([(names[0], up), (names[1], 1 - up)]))
        p.bones += [(names[0], (x, y + h * .8, 0), -h * .8, lip), (names[1], (x, y - h * .8, 0), h * .8, lip)]
        if part == 'edge' or floor:
            if floor: hub = p.point((x, y, .003), .04, [(names[0], .5), (names[1], .5)]); ring = [at(i, 0, .003, .04) for i in range(n)]; p.f += [(hub, ring[i], ring[(i + 1) % n]) for i in range(n)]
            rows = []
            for i in range(n + 1):
                j = i % n; tall = lip * (1 + .5 * noise(j * 1.9, k + 60)) * (1.25 if math.sin(j / n * math.tau) < 0 else .8) # pulled up on the side the jaw dragged to
                rows.append([at(j, o, z, q) for o, z, q in ((-.002, .002, .12), (.002, tall * .75, .36), (.005, tall, 1), (.01, tall * .8, .97), (.01 + roll * .45, tall * .35, .88), (.01 + roll, .001, .94))])
            p.grid(rows, flip=True)
        else:
            hub = p.point((x, y, .005), .96, [(names[0], .5), (names[1], .5)]); ring = [at(i, .001, .004, .55 if math.sin(i / n * math.tau) > .2 else .9) for i in range(n)]
            p.f += [(hub, ring[i], ring[(i + 1) % n]) for i in range(n)]
    return p

def burst_rings(name, places):
    """Mail that burst: rings standing open along the damage, each twisted its own way. places: (x, y, degrees, weights)"""
    p = Piece(name)
    for k, (x, y, turn, ws) in enumerate(places):
        a0, gap, R = math.radians(turn + 50 * noise(k * 1.7, 3)), 1.1 + .9 * chance(k + 5), .021 * (1 + .18 * noise(k * 2.1, 9)); tilt = .55 * noise(k * 3.3, 14); rows = []
        for i in range(9):
            a = a0 + gap / 2 + (math.tau - gap) * i / 8; c, s_ = math.cos(a), math.sin(a); mid = np.array((x + c * R, y + s_ * R, .011 + R * .6 * tilt * s_ + .01 * abs(i - 4) / 4)); out = np.array((c, s_, 0))
            rows.append([p.point(tuple(mid + (out * math.cos(q) + np.array((0, 0, 1)) * math.sin(q)) * .0052), .62 + .38 * max(0, math.sin(q)), ws) for q in (0, math.tau / 3, math.tau * 2 / 3, math.tau)])
        p.grid(rows)
    return p

def rows_of(kind):
    """Where the thread runs: one row per claw, or one per jaw. { x, y, up, down }"""
    if kind == 'claw':
        out = []
        for x0, y0, long, seed in RAKES:
            t = Rake(seed, .03, .5, .035); out.append([(x0 + u / 2 * long, y0 + t.centre(u) + .1 * y0 * u / 2 * long, t.half(u, 0), t.half(u, 1)) for u in np.linspace(-.85, .7, 9)])
        return out
    return [sorted((x, y, h * 1.2, h * 1.2) for x, y, w, h, _, j in teeth() if j == jaw) for jaw in (0, 1)]

def shallow(t):
    """The skin right behind torn cloth: lit, with the edge's thin shadow along the top. Never a dark trench."""
    return lambda u, v: .97 - .5 * ramp(v, .72, 1) - .16 * ramp(-v, -.12, 0)

def strands_loose(p, t):
    """Short broken threads at the edges of a claw's tear."""
    for k in range(7):
        u = -.8 + 1.45 * k / 6 + .06 * noise(k * 1.9, t.seed); lower = k % 2; sign = -1 if lower else 1; w = t.half(u, lower)
        a = np.array((u / 2, t.centre(u) + sign * (w + .006), .014)); b = a + np.array((.028 * noise(k * 2.7, t.seed + 1), -sign * w * (.7 + .7 * chance(k + t.seed)), -.004)); q = Piece('')
        tube(q, [tuple(a + (b - a) * i / 4 + np.array((.008 * math.sin(i * 1.4), 0, .008 * math.sin(math.pi * i / 4)))) for i in range(5)], .0042, sides=3)
        n = len(p.v); p.v += q.v; p.c += [1] * len(q.v); p.f += [tuple(i + n for i in f) for f in q.f]; p.w += [clean(t.weights(u, 'UL'[lower]))] * len(q.v)
    return p

def mail(seed):
    t = Rake(seed, .03, .45, .035); places = []
    for k in range(18):
        lower = k % 2; u = -.93 + 1.7 * (k // 2) / 8 + .05 * noise(k * 1.3, seed); w = t.half(u, lower); sign = -1 if lower else 1
        places.append((u / 2, t.centre(u) + sign * (w + .012), 90 * -sign, clean(t.weights(u, 'UL'[lower]))))
    p = burst_rings('', places); p.bones = t.bones(.01); return p

def bitten_mail(name):
    places, bones = [], [('Rest', (0, 0, 0), 0, 0)]
    for k, (x, y, w, h, turn, _) in enumerate(teeth()):
        w, h = w * 1.35, h * 1.35; names = 'T%dU' % (k + 1), 'T%dL' % (k + 1); bones += [(names[0], (x, y + h * .8, 0), -h * .8, .01), (names[1], (x, y - h * .8, 0), h * .8, .01)]
        for i in range(4):
            a = i / 4 * math.tau + .5 + k; places.append((x + math.cos(a) * (w + .012), y + math.sin(a) * (h + .01), math.degrees(a) + 180, [(names[0 if math.sin(a) > 0 else 1], 1)]))
    p = burst_rings(name, places); p.bones = bones; return p

def creature_pieces():
    """Claws and teeth. Their own set: the game shows cuts and stabs in their place until these are in the place too."""
    cloth, hide = (lambda k: Rake(k, .034, .75, .035)), (lambda k: Rake(k, .027, .4, .035)); steel = lambda k: Rake(k, .021, .3, .02, slices=12)
    ps = [raked('InjuryClawInk', claw_line), raked('InjuryClawHairline', lambda k: claw_line(k, 20, .42)), bite_ink('InjuryBiteInk'),
        raked('ClawedClothEdge', lambda k: strands_loose(lips('', cloth(k), .02, .03, .9), cloth(k))), raked('ClawedClothHole', lambda k: hole('', cloth(k), shade=shallow(cloth(k)))),
        raked('ClawedLeatherEdge', lambda k: lips('', hide(k), .021, .026, .4)), raked('ClawedLeatherHole', lambda k: hole('', hide(k), shade=shallow(hide(k)))),
        raked('ClawedPlateEdge', lambda k: facets(lips('', steel(k), .017, .018, .5, floor=True))),
        bitten('BittenClothEdge', .015, .02, .6, 'edge', 1.5), bitten('BittenClothHole', .015, .02, .6, 'hole', 1.5),
        bitten('BittenLeatherEdge', .014, .016, .45, 'edge', 1.35), bitten('BittenLeatherHole', .014, .016, .45, 'hole', 1.35),
        raked('ClawedMailEdge', mail), bitten_mail('BittenMailEdge'),
        facets(bitten('BittenPlateEdge', .022, .03, .22, 'edge', 1.3, n=8, floor=True))]
    for p in ps: p.set = 'Creature'; p.rows = rows_of('bite' if 'Bit' in p.name else 'claw') if p.name.endswith(('Edge', 'Ink')) else None
    return ps

def pieces():
    cloth = Tear(6, .042, .2, (-.34, .1, .5), .8, .04)
    hide = Tear(21, .036, .125, (-.42, -.08, .3), .42, .035)
    plate = Tear(8, .05, .085, (-.05, .24, .36), .34, .02, slices=16) # few, long facets: metal
    # a loop of thread seen from above: hooked at both ends, so a row of them reads as sewing and not as bars
    stitch = [(-.05 * math.sin(math.tau * (i / 20 - .5)) + .05 * math.cos(math.pi * (i / 20 - .5)), -.5 + i / 20, .02 + .11 * math.sin(math.pi * i / 20) ** .7) for i in range(21)]
    return [strands(lips('TornClothEdge', cloth, .042, .05, .5), cloth), hole('TornClothHole', cloth), flap('TornClothFlap', cloth),
        lips('TornLeatherEdge', hide, .036, .035, .3), hole('TornLeatherHole', hide), flap('TornLeatherFlap', hide),
        facets(lips('SplitPlateEdge', plate, .04, .035, .4, floor=True, corner=.13)), puncture('StabbedPlate'), ink_line('InjuryInkLine'), ink_dot('InjuryInkDot'),
        tube(Piece('GoldStitch'), stitch, .018), tube(Piece('GoldRing'), [(math.cos(a) * .5, math.sin(a) * .5, 0) for a in np.linspace(0, math.tau, 48, endpoint=False)], .02, closed=True)], \
        {'TornClothEdge': cloth, 'TornLeatherEdge': hide, 'SplitPlateEdge': plate}

def normals(p):
    v = np.array(p.v, float); n = np.zeros_like(v)
    if getattr(p, 'hard', False):
        for q in p.f:
            k = np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]]); n[list(q)] = k / max(np.linalg.norm(k), 1e-9)
        return n
    half = len(v) // 2 if 'Flap' in p.name else len(v)
    key = {}; same = [key.setdefault((i >= half,) + tuple(np.round(q, 5)), i) for i, q in enumerate(v)]
    for a, b, c in p.f:
        k = np.cross(v[b] - v[a], v[c] - v[a])
        for i in (a, b, c): n[same[i]] += k
    n = n[same]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)

def centred(p):
    """A MeshPart's origin is the middle of its box, so the piece says where its own origin is from there."""
    v = np.array(p.v, float); lo, hi = v.min(0), v.max(0); return (lo + hi) / 2, hi - lo

def lua(ps, tears):
    r = lambda x: ('%.4f' % x).rstrip('0').rstrip('.').replace('-0.', '-0.') if abs(x) > 5e-5 else '0'
    out = ['--!strict', '-- Purpose: shapes of the damage pieces (made by roblox/models/wounds/pieces.py, do not edit): size, middle, bones, where stitches cross.',
        '-- Dependencies: none.', '-- Public: WoundPieceData[piece] = { Size, Middle, Bones = { { name, x, y, shut, high } }, Seam = { { x, y, up, down } }, Flap = { x, y, shut }, Set = the pieces that came in together (none = the first), Rows = several seams: one per claw or jaw }.',
        '-- Studs for a tear one stud long; x along it, y up, z out. shut = how far a bone moves along y to close the tear there, high = how far the edge stands up.', '', 'return {']
    for p in ps:
        mid, size = centred(p); out.append('\t%s = {' % p.name)
        out.append('\t\tSize = Vector3.new(%s), Middle = Vector3.new(%s),' % (', '.join(map(r, size)), ', '.join(map(r, mid))))
        if getattr(p, 'set', None): out.append('\t\tSet = "%s",' % p.set)
        if getattr(p, 'rows', None): out.append('\t\tRows = {'); out += ['\t\t\t{ %s },' % ', '.join('{ %s }' % ', '.join(map(r, q)) for q in row) for row in p.rows]; out.append('\t\t},')
        if p.bones:
            out.append('\t\tBones = {'); out += ['\t\t\t{ "%s", %s, %s, %s, %s },' % (n, r(q[0]), r(q[1]), r(s), r(h)) for n, q, s, h in p.bones]; out.append('\t\t},')
        t = tears.get(p.name)
        if t:
            out.append('\t\tSeam = {'); out += ['\t\t\t{ %s },' % ', '.join(map(r, (u / 2, t.centre(u), t.half(u, 0), t.half(u, 1)))) for u in np.linspace(-.88, .88, 23)]; out.append('\t\t},')
            b = t.peak[1]; out.append('\t\tFlap = { %s },' % ', '.join(map(r, (b / 2, t.centre(b) - t.half(b, 1), t.half(b, 1)))))
        out.append('\t},')
    return '\n'.join(out + ['}', ''])

# The importer turns Blender's (x, y, z) into (-x, z, y), and reads a Blender metre as 100 studs without this scale.
STUDIO_SCALE = 0.01
SOLO = ('TornClothEdge', 'TornClothHole', 'TornLeatherEdge', 'TornLeatherHole', 'SplitPlateEdge', 'StabbedPlate', 'ClawedClothEdge', 'ClawedClothHole', 'ClawedLeatherEdge', 'ClawedLeatherHole', 'ClawedPlateEdge', 'BittenClothEdge', 'BittenClothHole', 'BittenLeatherEdge', 'BittenLeatherHole', 'BittenPlateEdge', 'ClawedMailEdge', 'BittenMailEdge', 'InjuryClawInk', 'InjuryClawHairline', 'InjuryBiteInk') # each has its own bones, so its own file

def fbx(data, solo=SOLO):
    """One file per piece with bones, one for the rest. Vertex colours carry the grey shading, so there is no image to upload."""
    import bpy
    out = os.path.join(OUT, 'fbx'); os.makedirs(out, exist_ok=True)
    turn = lambda q: (-q[0], q[2], q[1])
    for name, names in [(n, [n]) for n in solo] + [('SmallPieces', [n for n in data if n not in solo])]:
        if not names: continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for i, n in enumerate(names):
            d = data[n]; me = bpy.data.meshes.new(n); me.from_pydata([turn(v) for v in d['v']], [], d['f'])
            for poly in me.polygons: poly.use_smooth = True
            me.normals_split_custom_set_from_vertices([turn(v) for v in d['n']])
            shade = me.color_attributes.new('Shade', 'BYTE_COLOR', 'POINT')
            for k, c in enumerate(d['c']): shade.data[k].color_srgb = (c, c, c, 1)
            uv = me.uv_layers.new(name='UVMap')
            for loop in me.loops: uv.data[loop.index].uv = (d['v'][loop.vertex_index][0] + .5, d['v'][loop.vertex_index][1] + .5)
            ob = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(ob)
            if not d['w']: ob.location.x = i * 1.5; continue
            rig = bpy.data.objects.new(n + 'Bones', bpy.data.armatures.new(n + 'Bones')); bpy.context.collection.objects.link(rig)
            bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
            for bone, q, _ in d['b']:
                e = rig.data.edit_bones.new(bone); e.head = turn(q); e.tail = turn((q[0], q[1] + .05, q[2]))
            bpy.ops.object.mode_set(mode='OBJECT')
            for bone, _, _ in d['b']: ob.vertex_groups.new(name=bone)
            for k, w in enumerate(d['w']):
                for bone, share in w: ob.vertex_groups[bone].add([k], share, 'REPLACE')
            ob.parent = rig; ob.modifiers.new('Bones', 'ARMATURE').object = rig
        bpy.ops.object.select_all(action='SELECT')
        bpy.ops.export_scene.fbx(filepath=os.path.join(out, name + '.fbx'), use_selection=True, add_leaf_bones=False, bake_anim=False, global_scale=STUDIO_SCALE, mesh_smooth_type='FACE', colors_type='SRGB')

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); ps, tears = pieces(); ps += creature_pieces(); data = {}
    for p in ps:
        n = normals(p); data[p.name] = {'v': np.round(p.v, 4).tolist(), 'n': np.round(n, 3).tolist(), 'c': [round(max(0, min(1, c)), 3) for c in p.c], 'f': [list(map(int, t)) for t in p.f],
            'w': [[[b, round(k, 3)] for b, k in w] for w in p.w] if p.bones else None, 'b': [[n_, list(q), s] for n_, q, s, _ in p.bones]}
        print('%-16s %5d vertices %5d triangles %2d bones' % (p.name, len(p.v), len(p.f), len(p.bones)), 'size', np.round(centred(p)[1], 3))
    json.dump(data, open(os.path.join(OUT, 'pieces.json'), 'w'), separators=(',', ':'))
    open(os.path.join(HERE, '..', '..', 'src', 'shared', 'WoundPieceData.lua'), 'w').write(lua(ps, tears))
    if '--fbx' in sys.argv: fbx(data)
