"""Builds the pieces of a broken limb mending (LimbMend): bone, cord, gold band, wedge, toothed skin edge, and the dark far
walls of the see-through limb. All grey: the game tints them. Clean and dry: no flesh, no muscle, nothing red.

Frame: x across, y along the limb, z out of the surface, in studs. Bone and cord are one stud long and wide, to be scaled.

python3 pieces.py        writes out/pieces.json (preview) and ../../src/shared/MendPieceData.lua
python3 pieces.py --fbx  also writes out/fbx/<Name>.fbx, one file per piece (needs bpy)"""
import json, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, 'out')
sys.path.insert(0, os.path.join(HERE, '..', 'wounds'))
import importlib.util
_spec = importlib.util.spec_from_file_location('wound_pieces', os.path.join(HERE, '..', 'wounds', 'pieces.py')); W = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(W)
Piece, normals, centred, TAU = W.Piece, W.normals, W.centred, math.tau

def lathe(name, rows, around, at):
    """at(v, a) -> (radius, height, shade); round the y axis."""
    p = Piece(name); grid = []
    for i in range(rows + 1):
        row = []
        for j in range(around + 1):
            a = j / around * TAU; r, y, s = at(i / rows, a); row.append(p.point((math.cos(a) * r, y, math.sin(a) * r), s))
        grid.append(row)
    p.grid(grid); return p # rows run upward, faces look out

def bone_shaft(v, a):
    u = abs(v - .5) * 2; ridge = .05 * math.cos(3 * a + 1.2 + v * 2); return .5 * (.82 + .18 * u ** 2 + ridge), v - .5, .86 + 2 * ridge
def bone_end(v, a):
    # from the shaft's width out to two soft knuckles, rounded over at the end; one stud wide at its widest
    lobe = .72 + .28 * abs(math.cos(a)) ** 1.4 - .1 * abs(math.sin(a)) ** 3; swell = W.ramp(v, 0, .6); swell = swell * swell * (3 - 2 * swell)
    r = .5 * (.52 + (lobe - .52) * swell); close = math.sqrt(max(0, 1 - max(0, (v - .62) / .38) ** 2.2)); dip = .07 * abs(math.sin(a)) ** 4 * W.ramp(v, .6, .95)
    return r * close, v - .5 - dip, .7 + .3 * swell - .3 * abs(math.sin(a)) ** 6 * swell
def cord(name, rows=26, around=8):
    """Two strands laid round each other. The mesh turns with them, so light and dark follow the twist and nothing else."""
    p = Piece(name); grid = []
    for i in range(rows + 1):
        v, row = i / rows, []
        for j in range(around + 1):
            a = j / around * TAU; ply = abs(math.cos(a)); q = .5 * (.72 + .28 * ply); row.append(p.point((math.cos(a + v * math.pi * 3) * q, v - .5, math.sin(a + v * math.pi * 3) * q), .5 + .5 * ply))
        grid.append(row)
    p.grid(grid); return p

PROFILE = [(-1, 0, .3), (-.84, 1, .96), (-.6, .38, .45), (0, .95, 1), (.6, .38, .45), (.84, 1, .96), (1, 0, .3)] # across the band: rim, groove, raised middle
def band(name, wide=.048, high=.03):
    """One side of a band round a limb one stud thick: its ends are cut slanting, so four of them close at the corners."""
    p = Piece(name); p.grid([[p.point((s * (.5 + h * high), u * wide, h * high), c) for u, h, c in PROFILE] for s in (-1, 0, 1)], flip=False); return p

def wedge(name):
    """One wedge of the seal's script: a broad head that runs out into a tail."""
    half = [(0, .36), (.24, .42), (.42, .5), (.26, .27), (.13, .02), (.05, -.7), (.0, -1.7)]
    p = Piece(name); p.hard = True; k = .15
    def tri(q, s): p.f.append(tuple(p.point(tuple(c * k for c in v), s) for v in q))
    ridge = [(0, .22, .2), (0, .22, .2), (0, .22, .2), (0, .16, .2), (0, 0, .17), (0, -.7, .1), (0, -1.7, .0)]
    for sign in (1, -1):
        for a, b, c, d in zip(half, half[1:], ridge, ridge[1:]):
            a, b = (a[0] * sign, a[1], 0), (b[0] * sign, b[1], 0)
            for q in ((a, c, b), (b, c, d)):
                if len(set(q)) == 3 and np.linalg.norm(np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0]))) > 1e-6:
                    n = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0])); q = q if n[2] > 0 else q[::-1]; tri(q, 1 if sign < 0 else .82)
    return p

def skin_edge(name):
    """The gold hem skin grows behind: one zigzag of small wedges, four to a side, one stud wide."""
    p = Piece(name); p.hard = True
    def tri(q, s):
        n = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0])); q = q if n[2] > 0 else q[::-1]; p.f.append(tuple(p.point(k, s) for k in q))
    top = .012
    for l in (-.5, -.25, 0, .25):
        r = l + .25; m = l + .125; tip, peak = (m, -.1, .002), (m, -.008, .024)
        for q, s in ((((l, top, 0), (r, top, 0), peak), .9), (((l, top, 0), peak, (l, -top, 0)), 1), (((r, top, 0), (r, -top, 0), peak), .85), (((l, -top, 0), peak, tip), 1), (((r, -top, 0), tip, peak), .8)): tri(q, s)
    return p

def walls(name):
    """The far sides of a see-through limb: four walls that look inward, open above and below."""
    p = Piece(name); p.hard = True; c = [(-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)]
    for i in range(4):
        (x0, z0), (x1, z1) = c[i], c[(i + 1) % 4]; mid = np.array([(x0 + x1) / 2, 0, (z0 + z1) / 2])
        for q in (((x0, -.5, z0), (x1, -.5, z1), (x1, .5, z1)), ((x0, -.5, z0), (x1, .5, z1), (x0, .5, z0))):
            n = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0])); q = q if np.dot(n, mid) < 0 else q[::-1]; p.f.append(tuple(p.point(k, 1) for k in q))
    return p

def pieces():
    return [lathe('MendBoneShaft', 6, 18, bone_shaft), lathe('MendBoneEnd', 14, 22, bone_end), cord('MendCord'),
        band('MendBand'), wedge('MendWedge'), skin_edge('MendSkinEdge'), walls('MendLimbWalls')]

def outward(p):
    """Lathes and bands must look away from their middle; the walls toward it."""
    v = np.array(p.v, float); good = 0
    for q in p.f: n = np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]]); m = v[list(q)].mean(0); good += np.dot(n, (0, 0, 1) if p.name in ('MendBand', 'MendWedge', 'MendSkinEdge') else (m[0], 0, m[2]))
    if (good < 0) != (p.name == 'MendLimbWalls'): p.f = [q[::-1] for q in p.f]
    return p

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); data = {}; r = lambda x: ('%.4f' % x).rstrip('0').rstrip('.') if abs(x) > 5e-5 else '0'
    lua = ['--!strict', '-- Purpose: sizes of the pieces of a mending limb (made by roblox/models/mend/pieces.py, do not edit).', '-- Dependencies: none.',
        '-- Public: MendPieceData[piece] = { Size, Middle }: studs as modelled, and where the middle of its box lies from its own origin. x across, y along the limb, z out.', '', 'return {']
    for p in map(outward, pieces()):
        n = normals(p); mid, size = centred(p); tris = len(p.f)
        data[p.name] = {'v': np.round(p.v, 4).tolist(), 'n': np.round(n, 3).tolist(), 'c': [round(max(0, min(1, c)), 3) for c in p.c], 'f': [list(map(int, t)) for t in p.f], 'w': None, 'b': []}
        lua.append('\t%s = { Size = Vector3.new(%s), Middle = Vector3.new(%s) },' % (p.name, ', '.join(map(r, size)), ', '.join(map(r, mid)))); print('%-14s %4d triangles' % (p.name, tris), np.round(size, 3), np.round(mid, 3))
    json.dump(data, open(os.path.join(OUT, 'pieces.json'), 'w'), separators=(',', ':'))
    open(os.path.join(HERE, '..', '..', 'src', 'shared', 'MendPieceData.lua'), 'w').write('\n'.join(lua + ['}', '']))
    if '--fbx' in sys.argv:
        W.OUT = OUT; W.fbx(data, solo=list(data))
