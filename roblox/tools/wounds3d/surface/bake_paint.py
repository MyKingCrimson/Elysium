"""Step 2b: writes src/shared/ArmourPaintData.lua: colour and kind (metal or soft) of the front of every worn armour model, cell by cell, so that damage is made of what it lies on.
python3 bake_paint.py LOADED.pkl PAINTDIR    after read_paint.py; run it whenever bake.py is run."""
import glob, os, pickle, re, sys
import numpy as np
import bake
GRID, SOFT, METAL, FIRST = (8, 6), 44, 44, 35   # signs: 0 dyed soft, 1 dyed metal, then the soft colours, then the metal ones
OUT = os.path.join(bake.HERE, '..', '..', '..', 'src', 'shared', 'ArmourPaintData.lua')
models, good = pickle.load(open(sys.argv[1], 'rb')); paint = {}
for f in glob.glob(os.path.join(sys.argv[2], 'paint*.pkl')): paint.update(pickle.load(open(f, 'rb')))
nx, ny = GRID; found = {}
for name, (meshes, unit, hinge) in sorted(models.items()):
    if unit not in bake.GRID or any(m not in good for m in meshes): continue
    for key, skip in [(name, None)] + ([(name + '^', hinge)] if hinge else []):
        use = [m for m in meshes if m in paint and not (skip and '_' + skip in m)]
        if not use: continue
        p = np.concatenate([paint[m][0] for m in use]); rgb = np.concatenate([paint[m][1] for m in use]).astype(float); met = np.concatenate([paint[m][2] for m in use]).astype(float); dyed = np.concatenate([np.full(len(paint[m][0]), m.endswith('_Tint')) for m in use])
        i, j, z = ((p[:, 1] + .5) * ny).astype(int), ((p[:, 0] + .5) * nx).astype(int), -p[:, 2]; ok = (i >= 0) & (i < ny) & (j >= 0) & (j < nx) & (z > 0); grid = {}
        fi, fj = np.clip(((p[:, 1] + .5) * 64).astype(int), 0, 63), np.clip(((p[:, 0] + .5) * 64).astype(int), 0, 63); top = np.full((64, 64), -1.); np.maximum.at(top, (fi[ok], fj[ok]), z[ok]); ok &= z > top[fi, fj] - .001   # only the outermost layer is seen
        for c in np.unique(i[ok] * nx + j[ok]):
            q = ok & (i * nx + j == c)
            if q.sum() < 4: continue
            metal = met[q].mean() > .45; tint = dyed[q].mean() > .5; same = q & ((met > .45) == metal) & (dyed == tint); r = rgb[same if same.any() else q]; lum = r @ [.3, .59, .11]; r = r[lum >= np.quantile(lum, .35)]   # not the painted lines
            grid[c] = (metal, tint, np.median(r, 0))
        if grid: found[key] = grid
rng = np.random.default_rng(3)
HUE = np.array([[.3, .59, .11], [2.6, -2.6, 0], [1.3, 1.3, -2.6]])   # colours are told apart by hue first, or green cloth comes out brown
def palette(metal, k):
    a = np.array([g[2] for grid in found.values() for g in grid.values() if g[0] == metal and not g[1]]); c = a[rng.choice(len(a), k, replace=False)]
    for _ in range(40):
        near = (((a[:, None] - c[None]) @ HUE.T) ** 2).sum(2).argmin(1); c = np.array([a[near == n].mean(0) if (near == n).any() else a[rng.integers(len(a))] for n in range(k)])
    print('metal' if metal else 'soft', len(a), 'cells, worst colour', round(float(np.sqrt(((a - c[near]) ** 2).sum(1)).max()), 3)); return c
P = {False: palette(False, SOFT), True: palette(True, METAL)}; seen, shapes, table, texts = {}, [], [], {}
for key, grid in found.items():
    s = ''
    for c in range(nx * ny):
        if c not in grid: s += ' '; continue
        metal, tint, r = grid[c]; n = (1 if metal else 0) if tint else 2 + (SOFT if metal else 0) + int((((P[metal] - r) @ HUE.T) ** 2).sum(1).argmin()); n += FIRST; s += chr(n + 1 if n >= 92 else n)
    if s not in seen: seen[s] = len(shapes) + 1; shapes.append(s)
    table.append(('["%s"] = %d' if '^' in key else '%s = %d') % (key, seen[s]))
cols = ['%02x%02x%02x' % tuple(int(np.clip(v, 0, 1) * 255 + .5) for v in c) for c in np.concatenate([P[False], P[True]])]
lua = ['--!strict', '-- Purpose: what the front of every worn armour model is made of and its colour there (written by tools/wounds3d/surface/bake_paint.py; do not edit).', '-- Dependencies: none. Read by ArmourSurface.',
    '-- Public API: Columns, Rows; Models[name] = place in Cells ("^" = visor up; a missing left piece is its twin, mirrored); a sign per cell, rows from the bottom up, columns along the part\'s X: space = none,',
    '-- First = dyed cloth or leather, First + 1 = dyed metal, then Colours (the first Soft of them are cloth or leather, the others metal).', 'return {', '\tColumns = %d, Rows = %d, First = %d, Soft = %d,' % (nx, ny, FIRST, SOFT),
    '\tColours = {'] + ['\t\t' + ', '.join('"%s"' % c for c in cols[i:i + 11]) + ',' for i in range(0, len(cols), 11)] + ['\t} :: { string },', '\tModels = {'] + ['\t\t' + ', '.join(table[i:i + 8]) + ',' for i in range(0, len(table), 8)] + ['\t} :: { [string]: number },', '\tCells = {'] + ['\t\t"%s",' % s.replace('"', '\\"') for s in shapes] + ['\t} :: { string },', '}', '']
open(OUT, 'w').write('\n'.join(lua)); print(len(table), 'models,', len(shapes), 'patterns,', os.path.getsize(OUT), 'bytes')
for n in ('SteelTorso', 'IronMedTorso', 'MithralArcaneTorso', 'WayfarerTorso'): print(n, {k: ('metal' if g[0] else 'soft', 'dyed' if g[1] else '', (g[2] * 255).round().tolist()) for k, g in list(found[n].items())[20:23]})
