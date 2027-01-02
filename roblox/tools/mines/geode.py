"""The Amethyst Cave's new mouth, a broken geode, as pieces for Roblox.   python3 geode.py <dump.npz> <out folder>

dump.npz comes from the drawing (project folder mines/cave-looks-2jan/src/amethyst_mouth.py with DUMP=<file>).
Writes AmethystMouth.glb (shapes), crystal.png + crystal-light.png + rind.png (pictures) and mouth.json (places, for build_geode.py).
Drawing: x out of the hill, y north, z up, 0 = world (-5150, 207, 4752). The glb is Y up with the same middle.
Kinds: Rock / In / Turf / Earth wear the game's own surfaces (no picture), Rind and Crystal wear a painted one, Root wears bark.
"""
import sys, json, os, math, numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import binary_dilation
import game
from game import cores, Out, decimate, split, vnorm, occlusion, noise
from mathutils.bvhtree import BVHTree
src, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True); D = np.load(src); g = np.random.default_rng(3); O = Out()
JOIN = -31.5                                     # the mine's own corridor begins at -30
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
flat = lambda v, f: np.repeat(vnorm(v, f)[1], 3, 0)


def soft(v, f, turn=.55):
    """broken planes stay sharp, small bends are rounded"""
    n, fn = vnorm(v, f); a = n[f].reshape(-1, 3); b = np.repeat(fn, 3, 0); k = (a * b).sum(1)[:, None]; m = np.where(k > turn, a * .5 + b * .5, b); return m / np.linalg.norm(m, axis=1)[:, None]


# ---- stone: the outside is the hill's rock, the broken edge shows the layers, the hollow is dark violet
v0, f0 = D['v'], D['f']; v, f = decimate(v0, f0, 13500 / len(f0)); b = D['band'][cKDTree(v0).query(v)[1]]
c = v[f].mean(1); f = f[c[:, 0] > JOIN - 3]
lv, lf = decimate(D['lv'], D['lf'], 11000 / len(D['lf']))
tr = BVHTree.FromPolygons(np.r_[v, lv].tolist(), np.r_[f, lf + len(v)].tolist())
def shade(v, f, lo, n=None): n = vnorm(v, f)[0] if n is None else n; o = occlusion(tr, v, n, 14., 18); return (lo + (1 - lo) * np.clip(o * 1.5, 0, 1)) * (.90 + .16 * noise(v, 7.))
av = shade(v, f, .45); m = b[f].mean(1); kind = np.where(m < .31, 0, np.where(m < .93, 1, 2)); N = soft(v, f)
def part(name, v, f, N3, mat, col=None, uv=None, size=44, **k):
    c = v[f].mean(1)
    for i, idx in enumerate(split(c, np.arange(len(f)), size)):
        q = (idx[:, None] * 3 + np.arange(3)).ravel(); O.add(f'{name}_{i+1:02d}', v[f[idx]].reshape(-1, 3), N3[q], None if col is None else col[q], None if uv is None else uv[q], mat, **k)
grey = lambda a, f, t=(1, 1, 1): np.repeat(a[f].reshape(-1)[:, None], 3, 1) * np.array(t)
K = lambda k: np.flatnonzero(kind == k); S3 = lambda i: (i[:, None] * 3 + np.arange(3)).ravel()
i = K(0); part('Rock_shell', v, f[i], N[S3(i)], 'Rock', grey(av, f[i]))
i = K(2); part('In_hollow', v, f[i], N[S3(i)], 'In', grey(av, f[i]))
i = K(1); th = np.arctan2(v[:, 2] - 7.5, v[:, 1]); u = np.clip((b - .25) / .75, .01, .99); w = th * 26 / 24.; uf, wf = u[f[i]], w[f[i]]; wf = wf - np.round(wf - wf[:, :1]); part('Rind', v, f[i], N[S3(i)], 'Rind', None, np.c_[uf.ravel(), wf.ravel() + v[f[i]].reshape(-1, 3)[:, 0] * .02], solid=True)
# ---- ledges in the slope, grass on their flat tops
n = vnorm(lv, lf)[1]; top = n[:, 2] > .8; N = soft(lv, lf); al = shade(lv, lf, .5); i = np.flatnonzero(~top); part('Rock_ledge', lv, lf[i], N[S3(i)], 'Rock', grey(al, lf[i]), size=60); i = np.flatnonzero(top); part('Turf_ledge', lv, lf[i], N[S3(i)], 'Turf', grey(al, lf[i], (.98, 1., .94)), size=90)
# ---- the ground: one sheet over the hole the old rocks left, a little under the old land at its rim
gx, gy, gz, gd, gin, gfl, gh, gp, gst = [D[k] for k in ('gx', 'gy', 'gz', 'gd', 'gin', 'gfl', 'gh', 'gpath', 'gst')]
t = ss(5., 9.5, gx); z = gfl * (1 - t) + gz * t; inn = (gin < 1.4) & (gx < 9.5); z = np.where(inn, z, np.where(gx < 9.5, np.maximum(gz, gfl * (gin < 6) - 9 * (gin >= 6)), gz))
near = (gd == 0); z = np.where(near & ~inn, gh - .35, z); use = ((gd > 0) | inn); use = binary_dilation(use, np.ones((3, 3)), 2)  # the old land's net is coarser (2 studs)
use &= (gx > JOIN - 1) | ((gd > 0) & (gst > -3)); use &= (gx > -48); deep = (gst < -2.2) & (gin > 2.5); use &= ~deep
I = np.arange(gx.size).reshape(gx.shape); q = np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 4); q = q[use.ravel()[q].all(1)]; q = q[np.ptp(z.ravel()[q], axis=1) < 5.5];  # never a curtain from the hill's top down to the floor
gf = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]; gv = np.c_[gx.ravel(), gy.ravel(), z.ravel()]
k = np.unique(gf); r = np.full(len(gv), -1); r[k] = np.arange(len(k)); gv, gf = gv[k], r[gf]; gv, gf = decimate(gv, gf, .42); fn = vnorm(gv, gf)[1]; gf[fn[:, 2] < 0] = gf[fn[:, 2] < 0][:, ::-1]
c = gv[gf].mean(1); P_ = -4 * ss(6, -32, c[:, 0]) + 1.2 * np.sin(c[:, 0] * .11) * ss(-4, 20, c[:, 0]); earth = (np.abs(c[:, 1] - P_) + .9 * np.sin(c[:, 0] * .5) < 5.4) | (c[:, 0] < 8) & (np.abs(c[:, 1]) < 26); gn = vnorm(gv, gf)[0]; ag = shade(gv, gf, .5, gn); GN = gn[gf].reshape(-1, 3)
i = np.flatnonzero(earth); part('Earth_way', gv, gf[i], GN[S3(i)], 'Earth', grey(ag, gf[i]), size=70); i = np.flatnonzero(~earth); part('Turf_ground', gv, gf[i], GN[S3(i)], 'Turf', grey(ag, gf[i], (.98, 1., .94)), size=90)
# ---- loose stones and roots
P = D['RP']; part('Rock_loose', P, np.arange(len(P)).reshape(-1, 3), np.repeat(np.cross(P[1::3] - P[::3], P[2::3] - P[::3]) / (np.linalg.norm(np.cross(P[1::3] - P[::3], P[2::3] - P[::3]), axis=1)[:, None] + 1e-9), 3, 0), 'Rock', np.full((len(P), 3), .92), size=90)
if 'rv' in D:
    a = e = 0; RV, RF = [], []
    for nv, nf in zip(D['rn'], D['rfn']): q = D['rf'][e:e + nf] + a; RF += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]; a += nv; e += nf
    RV, RF = decimate(D['rv'], np.concatenate(RF), .4); part('Root', RV, RF, vnorm(RV, RF)[0][RF].reshape(-1, 3), 'Root', size=90)
# ---- crystals: one of eight painted columns each; cut into groups so the light can walk with whoever comes in
P, t, tone, el, er = D['P'], D['t'], D['tone'], D['el'], D['er']; n = D['n']; at = np.r_[0, np.cumsum(n)]; C = [[], [], []]; cen = []
for j in range(len(n)):
    q = P[at[j]:at[j + 1]]; L = np.linalg.norm(np.ptp(q, axis=0)); m = q.mean(0)
    if m[0] < JOIN - 1 or L < 1.5 and g.random() < .6: continue
    col = int(tone[at[j]] * 7.99); s = slice(at[j], at[j + 1]); w = el[s] / (el[s] + er[s] + 1e-6); U = np.c_[(col + .03 + .94 * w) / 8, .012 + .976 * np.clip(t[s], 0, 1)]
    k = 2 if L > 5.5 and q[:, 2].min() < 6 else 0 if m[0] < 9 and abs(m[1]) < 27 and D['nin'] > j else 1; C[k].append((q, U, m))
for k, (name, size) in enumerate((('Glow_in', 24), ('Glow_out', 70), ('Glow_big', 34))):
    M = np.array([q[2] for q in C[k]]); w = np.array([len(q[0]) // 3 for q in C[k]])
    def cut(idx):
        if w[idx].sum() <= 3900 and np.ptp(M[idx], axis=0).max() <= size: return [idx]
        a = np.ptp(M[idx], axis=0).argmax(); l = M[idx, a] <= np.median(M[idx, a]); return [idx] if l.all() else cut(idx[l]) + cut(idx[~l])
    for i, idx in enumerate(cut(np.arange(len(M)))):
        p = np.concatenate([C[k][j][0] for j in idx]); U = np.concatenate([C[k][j][1] for j in idx]); fn = np.cross(p[1::3] - p[::3], p[2::3] - p[::3]); fn /= np.linalg.norm(fn, axis=1)[:, None] + 1e-9; O.add(f'{name}_{i+1:02d}', p, np.repeat(fn, 3, 0), None, U, 'Crystal', solid=k == 2)
        p = cores([C[k][j][0] for j in idx]); fn = np.cross(p[1::3] - p[::3], p[2::3] - p[::3]); fn /= np.linalg.norm(fn, axis=1)[:, None] + 1e-9; O.add(f'Core_{name[5:]}_{i+1:02d}', p, np.repeat(fn, 3, 0), None, None, 'Core', solid=False)
O.write(os.path.join(out, 'AmethystMouth.glb')); json.dump(O.parts, open(os.path.join(out, 'mouth.json'), 'w'))
by = {}
for q in O.parts: a = by.setdefault(q['mat'], [0, 0]); a[0] += 1; a[1] += q['tris']
print(by, 'parts', len(O.parts), 'triangles', sum(q['tris'] for q in O.parts), 'largest', max(q['tris'] for q in O.parts)); np.savez(os.path.join(out, 'solid.npz'), **{n_: r[0] for n_, r in O.raw.items() if not n_.startswith('Core')})
