"""Step 2: writes src/shared/ArmourSurfaceData.lua, the height of every worn armour model's front over its body part.
python3 bake.py PLACE.rbxl GEODIR RBX.PY    Needs numpy, lz4, zstandard; RBX.PY = tools/smooth/rbx.py (reads a saved place).
Which mesh belongs to which model, its size and its seat come from the place itself, so a pack that was never imported is left out.
Or: python3 bake.py LOADED.pkl    with what dress.py saved of them.
Run it again whenever armour comes in: a model that is not in the table falls back to the rougher fit in SpellFX.coverAt."""
import glob, importlib.util, itertools, os, pickle, re, sys, warnings
import numpy as np
warnings.simplefilter('ignore')
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', '..', 'src', 'shared', 'ArmourSurfaceData.lua')
GRID = {'UpperTorso': (24, 18), 'Head': (20, 18), 'UpperArm': (16, 18), 'LowerArm': (12, 12), 'UpperLeg': (14, 18), 'LowerLeg': (12, 12)}
PROUD = .35  # how much of a small raised detail lifts what is laid over it; the rest pokes into it instead of holding it off
PARTS = 3  # scripts the maps are spread over
FIRST, LEVELS, LOW, STEP = 35, 90, .25, .0125  # characters # to |, without the backslash; heights in shares of the body part's depth from its middle

def triangles(models, good, name, skip=None):
    out = []
    for m in models[name][0]:
        if skip and '_' + skip in m: continue
        if m not in good: return None
        v, t, seat = good[m]
        w = np.stack([-v[:, 0], v[:, 2], v[:, 1]], 1) * 100.
        out.append((w - (w.max(0) + w.min(0)) / 2 + seat)[t])
    return np.concatenate(out).astype(np.float32) if out else None

def front(T, nx, ny, ext=.5):
    """How far the outermost layer stands out at the points of a grid (rows from the bottom up, columns along +X); nan = nothing there."""
    X, Y = np.meshgrid((np.arange(nx) + .5) / nx * 2 * ext - ext, (np.arange(ny) + .5) / ny * 2 * ext - ext); X, Y = X.ravel(), Y.ravel()
    x, y, z = T[:, :, 0], T[:, :, 1], -T[:, :, 2]
    d = (y[:, 1] - y[:, 2]) * (x[:, 0] - x[:, 2]) + (x[:, 2] - x[:, 1]) * (y[:, 0] - y[:, 2])
    keep = (z.max(1) > 0) & (x.min(1) < ext) & (x.max(1) > -ext) & (y.min(1) < ext) & (y.max(1) > -ext) & (np.abs(d) > 1e-9)
    x, y, z, d = x[keep], y[keep], z[keep], d[keep][:, None]
    if not len(x): return np.full((ny, nx), np.nan)
    a = ((y[:, 1] - y[:, 2])[:, None] * (X - x[:, 2:3]) + (x[:, 2] - x[:, 1])[:, None] * (Y - y[:, 2:3])) / d
    b = ((y[:, 2] - y[:, 0])[:, None] * (X - x[:, 2:3]) + (x[:, 0] - x[:, 2])[:, None] * (Y - y[:, 2:3])) / d
    c = 1 - a - b; e = -1e-5
    h = np.where((a >= e) & (b >= e) & (c >= e), a * z[:, 0:1] + b * z[:, 1:2] + c * z[:, 2:3], -np.inf).max(0)
    h[(h == -np.inf) | (h <= 0)] = np.nan
    return h.reshape(ny, nx)

def cells(T, unit, q=4):
    """The height in the middle of each cell, raised by whatever stands proud of the cell's own slope, so that what is laid on it is neither buried
    nor held off a slanted plate by the highest corner of each cell; a cell counts as covered when half of it is."""
    nx, ny = GRID[unit]
    B = front(T, nx * q, ny * q).reshape(ny, q, nx, q).transpose(0, 2, 1, 3).reshape(ny, nx, q * q)
    g = (np.arange(q) + .5) / q - .5; A = np.stack([np.ones(q * q), np.tile(g, q), np.repeat(g, q)], 1); full = np.where(np.isfinite(B), B, np.nanmean(B, 2)[..., None])
    fit = np.nan_to_num(full) @ np.linalg.pinv(A).T; proud = np.nanmax(B - fit @ A.T, 2); G = np.minimum(np.nanmax(B, 2), fit[..., 0] + proud * PROUD); G[np.isfinite(B).mean(2) < .5] = np.nan
    return G

def pack(G):
    def one(h):
        if not np.isfinite(h): return ' '
        c = FIRST + int(np.clip(round((h - LOW) / STEP), 0, LEVELS - 1))
        return chr(c + 1 if c >= 92 else c)
    return ''.join(one(h) for h in G.ravel())

def load(place, geo_dir, rbx):
    spec = importlib.util.spec_from_file_location('rbx', rbx); R = importlib.util.module_from_spec(spec); spec.loader.exec_module(R)
    P = R.Place(place)
    src = P.prop('ModuleScript', 'Source'); text = '\n'.join(s if isinstance(s, str) else s.decode('utf-8', 'replace') for r, s in src.items() if 'ItemModelData' in P.path(r))
    models = {m[0]: (re.findall(r'"([^"]+)"', m[1]), m[2], (re.search(r'piece = "(\w+)"', m[3]) or [None, None])[1]) for m in
        re.findall(r'^\t(\w+) = \{ meshes = \{([^}]*)\}, triangles = \d+, unit = "(\w+)"(.*)$', text, re.M)}
    size, attrs, worn = P.prop('MeshPart', 'size'), P.prop('MeshPart', 'AttributesSerialize'), {}
    for r in P.refs['MeshPart'].tolist():
        b = attrs[r]; i = b.find(b'\x03\x00\x00\x00Rel\x14')
        if P.name.get(P.parent.get(r)) == 'ItemMeshes' and i >= 0 and b[i + 20] == 2: worn[P.name[r]] = (np.array(size[r]), np.frombuffer(b, '<f4', 3, i + 8).astype(float))
    geo = {}
    for f in glob.glob(os.path.join(geo_dir, 'geo*.pkl')):
        for k, v in pickle.load(open(f, 'rb')).items(): geo.setdefault(k, []).extend(v)
    good = {}
    for name, (meshes, unit, _) in models.items():
        for m in meshes:
            if m not in worn or m not in geo: continue
            s, seat = worn[m]
            fits = [(np.abs((v.max(0) - v.min(0))[[0, 2, 1]] * 100 - s).max(), i) for i, (_, v, _) in enumerate(geo[m])]  # the version that is in the place, told by its size
            e, i = min(fits)
            if e < .004 * max(1, s.max()): good[m] = (geo[m][i][1], geo[m][i][2], seat)
    return models, good

if __name__ == '__main__':
    models, good = pickle.load(open(sys.argv[1], 'rb')) if sys.argv[1].endswith('.pkl') else load(*sys.argv[1:4])
    rows, missing, texts = [], [], {}
    for name in sorted(models):
        unit, hinge = models[name][1], models[name][2]
        if unit not in GRID: continue
        T = triangles(models, good, name)
        if T is None: missing.append(name); continue
        for key, tri in ((name, T), (name + '^', triangles(models, good, name, hinge) if hinge else None)):
            if tri is None: continue
            s = pack(cells(tri, unit)); other = name[:-1]
            if key.endswith('L') and other in texts and texts[other] == ''.join(r[::-1] for r in re.findall('.{%d}' % GRID[unit][0], s)): continue
            texts[key] = s
            rows.append((key, unit, s))
    seen, shapes, table = {}, [], []
    for key, unit, s in rows:
        if (unit, s) not in seen: seen[(unit, s)] = len(shapes) + 1; shapes.append(s)
        table.append('["%s"] = %d' % (key, seen[(unit, s)]) if '^' in key else '%s = %d' % (key, seen[(unit, s)]))
    lua = ['--!strict', '-- Purpose: how far the front of every worn armour model stands out over its body part (written by tools/wounds3d/surface/bake.py; do not edit).', '-- Dependencies: none. Read by ArmourSurface.',
        '-- Public API: Grid[body part] = { columns, rows }; Low, Step = height in shares of the part\'s depth; Models[name] = place in Shapes ("^" = visor up; a left piece that is missing is its twin, mirrored);', '-- a shape holds one sign per cell, rows from the bottom up, columns along the part\'s X; a space = no armour there.',
        'return {', '\tLow = %g, Step = %g, First = %d, Parts = %d,' % (LOW, STEP, FIRST, PARTS), '\tGrid = { %s } :: { [string]: { number } },' % ', '.join('%s = { %d, %d }' % (k, *v) for k, v in GRID.items()), '\tModels = {']
    lua += ['\t\t' + ', '.join(table[i:i + 8]) + ',' for i in range(0, len(table), 8)] + ['\t} :: { [string]: number },', '}', '']
    open(OUT, 'w', encoding='utf-8').write('\n'.join(lua))
    for n in range(PARTS):
        own = shapes[n::PARTS]; f = OUT.replace('Data.lua', 'Data%d.lua' % (n + 1))
        open(f, 'w', encoding='utf-8').write('\n'.join(['--!strict', '-- Purpose: part %d of the height maps of ArmourSurfaceData: shape s is entry (s - 1) // Parts + 1 of part (s - 1) %% Parts + 1 (written by bake.py; do not edit).' % (n + 1), 'return {'] + ['\t"%s",' % s.replace('"', '\\"') for s in own] + ['} :: { string }', '']))
        if os.path.getsize(f) > 195000: print('TOO LONG for one script (200,000 characters): raise PARTS', f)
    print(len(table), 'models,', len(shapes), 'shapes,', os.path.getsize(OUT), 'bytes; no geometry for', len(missing), missing[:12])
