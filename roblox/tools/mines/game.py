"""Turns a finished mine (project folder mines/<name>/src) into pieces for Roblox.

    python3 game.py <mine> [<mine> ...]      writes OUT/<mine>/<Site>.glb and <Site>.json

Reads the mine's working folder WORK/<dir>/out (rock.npz, static.npz, scene.json) and its WAYS.
 - rock: far fewer triangles, broken planes kept, cut into parts of at most 4,000; floor and wall apart
 - things: joined by material and place, so a mine is about forty parts and not thousands
 - every rock vertex carries its own shade (hollows darker, each block a little different): vertex colours
   show on Roblox materials, not on SurfaceAppearance
 - lamps, vein places, moving things and the player's ways as data
Studs, x east, y north, z up here; the glTF file and the json are Y up, as Roblox wants them (x, z, -y).
"""
import numpy as np, json, math, os, sys, importlib, time
import bpy, bmesh
from mathutils import Vector as Q
from mathutils.bvhtree import BVHTree
from mines import MINES, WORK, OUT
from sites import SITES_, Fit

MAXT = 4000
up = lambda p: [round(float(p[0]), 3), round(float(p[2]), 3), round(-float(p[1]), 3)]


def noise(p, s, seed=0):
    """smooth value noise 0..1"""
    q = p / s + seed * 17.31; b = np.floor(q); f = q - b; f = f * f * (3 - 2 * f); out = 0
    for i in range(8):
        o = np.array([i & 1, i >> 1 & 1, i >> 2 & 1]); c = b + o
        h = np.modf(np.abs(np.sin(c @ np.array([12.9898, 78.233, 37.719])) * 43758.5453))[0]
        out = out + h * np.prod(np.where(o, f, 1 - f), 1)
    return out


def weld(P, tol=1e-3):
    k, iv = np.unique(np.round(P / tol).astype('i8'), axis=0, return_inverse=True); iv = iv.ravel()
    v = np.zeros((len(k), 3)); n = np.bincount(iv)
    for c in range(3): v[:, c] = np.bincount(iv, P[:, c]) / n
    return v, iv.reshape(-1, 3)


def decimate(v, f, ratio):
    if ratio >= 1: return np.asarray(v, float), np.asarray(f)
    f = np.asarray(f); f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; f = f[np.unique(np.sort(f, 1), axis=0, return_index=True)[1]]
    me = bpy.data.meshes.new('m'); me.from_pydata(np.asarray(v).tolist(), [], np.asarray(f).tolist()); me.update()
    ob = bpy.data.objects.new('m', me); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
    m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = ratio; m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier='d'); me = ob.data
    v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', v); me.calc_loop_triangles()
    f = np.empty(len(me.loop_triangles) * 3, 'i4'); me.loop_triangles.foreach_get('vertices', f)
    bpy.data.objects.remove(ob); return v.reshape(-1, 3), f.reshape(-1, 3)


def planar(P, uv, t):
    """hewn and built things: flat faces made of many triangles become as few as possible, picture and colour kept"""
    k = np.round(np.c_[P * 500, np.repeat(t.reshape(-1, 3, 3).mean(1), 3, 0) * 400]).astype('i8')
    _, first, iv = np.unique(k, axis=0, return_index=True, return_inverse=True); f = iv.reshape(-1, 3); v = P[first]
    ok = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2]); ok[np.setdiff1d(np.arange(len(f)), np.unique(np.sort(f, 1), axis=0, return_index=True)[1])] = False
    q = np.repeat(ok, 3); me = bpy.data.meshes.new('p'); me.from_pydata(v.tolist(), [], f[ok].tolist()); me.update()
    me.uv_layers.new(name='UVMap').data.foreach_set('uv', uv[q].astype('f4').ravel()); a = me.color_attributes.new(name='c', type='FLOAT_COLOR', domain='CORNER')
    a.data.foreach_set('color', np.c_[t[q], np.ones(q.sum())].astype('f4').ravel()); ob = bpy.data.objects.new('p', me); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
    m = ob.modifiers.new('d', 'DECIMATE'); m.decimate_type = 'DISSOLVE'; m.angle_limit = math.radians(2.5); m.delimit = {'UV'}; bpy.ops.object.modifier_apply(modifier='d'); me = ob.data; me.calc_loop_triangles()
    n = len(me.loop_triangles); l = np.empty(n * 3, 'i4'); me.loop_triangles.foreach_get('loops', l); vi = np.empty(n * 3, 'i4'); me.loop_triangles.foreach_get('vertices', vi)
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); u = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get('uv', u); c = np.empty(len(me.loops) * 4); me.color_attributes[0].data.foreach_get('color', c)
    bpy.data.objects.remove(ob); p = co.reshape(-1, 3)[vi]; T = p.reshape(-1, 3, 3); fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); L = np.linalg.norm(fn, axis=1); g = np.repeat(L > 1e-7, 3)
    return p[g], np.repeat(fn / (L[:, None] + 1e-12), 3, 0)[g], u.reshape(-1, 2)[l][g], c.reshape(-1, 4)[l][g][:, :3]


def boards(P, N):
    """every beam and board gets one of the four boards of the picture, cut to its own width, and end grain on its ends"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    v, f = weld(P, 2e-3); n = len(v); lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (n, n)))[1][f[:, 0]]; U = np.zeros((len(P), 2)); T = P.reshape(-1, 3, 3); fn = N.reshape(-1, 3, 3)[:, 0]
    order = np.argsort(lab, kind='stable'); cuts = np.flatnonzero(np.diff(lab[order])) + 1
    for i, idx in enumerate(np.split(order, cuts)):
        q = T[idx].reshape(-1, 3); m = (q.min(0) + q.max(0)) / 2; w, e = np.linalg.eigh(np.cov((q - m).T) + 1e-9 * np.eye(3)); d = e[:, 2]; r = np.random.default_rng(i); band, off, k = r.integers(4), r.random(), r.integers(5)
        for j in idx:
            t = T[j] - m; c = np.cross(fn[j], d); l = np.linalg.norm(c)
            if l < .55: a, b = e[:, 0], e[:, 1]; hx, hy = np.abs((q - m) @ a).max() + 1e-6, np.abs((q - m) @ b).max() + 1e-6; x, y = (k + .5 + .44 * (t @ a) / hx) * .1885, .895 + .08 * (t @ b) / hy
            else: c /= l; h = np.abs((q - m) @ c).max() + 1e-6; x, y = (t @ d) / 11. + off, band * .2 + .1 + .086 * (t @ c) / h
            U[j * 3:j * 3 + 3] = np.c_[x, 1 - y]
    return U


def split(c, idx, size, maxt=MAXT):
    """cut a list of triangles (middles c) in halves until every part is small enough"""
    e = np.ptp(c[idx], axis=0)
    if len(idx) <= maxt and e.max() <= size: return [idx]
    a = int(e.argmax()); m = np.median(c[idx, a]); l = c[idx, a] <= m
    if l.all() or not l.any(): return [idx]
    return split(c, idx[l], size, maxt) + split(c, idx[~l], size, maxt)


def occlusion(tr, v, n, reach=16., rays=26):
    g = np.random.default_rng(1); d = g.normal(size=(rays, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; out = np.empty(len(v))
    for i in range(len(v)):
        s = 0.; o = Q(v[i] + n[i] * .25)
        for k in d:
            q = k + n[i]*1.02; h = tr.ray_cast(o, Q(q / (np.linalg.norm(q)+1e-9)), reach); s += 1 if h[0] is None else (h[3] / reach) ** .7
        out[i] = s / rays
    return out


def cores(gems, lift=.05, inset=.78):
    """the second way to glow: on each crystal its largest lit facet once more, a little smaller and just above the stone, for a Neon piece. gems: corner lists (3 for each triangle)"""
    o = []
    for q in gems:
        t = np.asarray(q, float).reshape(-1, 3, 3); n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); a = np.linalg.norm(n, axis=1); n /= a[:, None] + 1e-9; left = a > 1e-5; best = (0, None)
        while left.any(): i = np.flatnonzero(left)[a[left].argmax()]; m = left & (n @ n[i] > .97) & (np.abs((t.mean(1) - t[i].mean(0)) @ n[i]) < .2); left &= ~m; w = a[m].sum() * (1.25 + n[i][2]); best = (w, m) if w > best[0] else best
        if best[1] is None: continue
        k = t[best[1]]; w = a[best[1]]; c = (k.mean(1) * w[:, None]).sum(0) / w.sum(); o.append(c + (k - c) * inset + n[best[1]][0] * lift)
    return np.concatenate(o).reshape(-1, 3) if o else np.zeros((0, 3))


class Out:
    def __init__(s): bpy.ops.wm.read_factory_settings(use_empty=True); s.parts = []; s.raw = {}

    def add(s, name, P, N, col=None, uv=None, mat='Rock', **k):
        """P, N per corner (3 for each triangle)"""
        if mat == 'Timber': uv = boards(np.asarray(P, float), np.asarray(N, float))
        P = np.asarray(P, float); v, f = weld(P); ok = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2]); ok[np.setdiff1d(np.arange(len(f)), np.unique(np.sort(f, 1), axis=0, return_index=True)[1])] = False
        f = f[ok]; keep = np.repeat(ok, 3); N = np.asarray(N, float)[keep]
        me = bpy.data.meshes.new(name); me.from_pydata(v.tolist(), [], f.tolist()); me.update()
        if len(me.polygons) != len(f): raise SystemExit(name + ' lost faces')
        if uv is not None: me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.asarray(uv, 'f4')[keep].ravel())
        if col is not None:
            a = me.color_attributes.new(name='Color', type='BYTE_COLOR', domain='CORNER')
            c = np.c_[np.clip(np.asarray(col)[keep], 0, 1), np.ones(len(N))]; a.data.foreach_set('color_srgb', c.astype('f4').ravel())
        me.polygons.foreach_set('use_smooth', np.ones(len(f), bool)); me.normals_split_custom_set(N.tolist())
        m = bpy.data.materials.get(mat) or bpy.data.materials.new(mat); me.materials.append(m)
        mid = (v.min(0) + v.max(0)) / 2; me.transform(__import__('mathutils').Matrix.Translation(Q(-mid)))
        o = bpy.data.objects.new(name, me); o.location = Q(mid); bpy.context.collection.objects.link(o)
        size = np.ptp(v, axis=0); s.raw[name] = (P[keep], N, None if col is None else np.asarray(col)[keep], None if uv is None else np.asarray(uv)[keep])
        s.parts.append(dict(name=name, mat=mat, at=up(mid), size=[round(float(q), 2) for q in (size[0], size[2], size[1])], tris=len(f), **k))

    def drop(s, name):                          # take a part out again, and give back what it was made of
        s.parts = [q for q in s.parts if q['name'] != name]; bpy.data.objects.remove(bpy.data.objects[name]); return s.raw.pop(name)

    def write(s, path):
        for o in bpy.data.objects: o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_yup=True, export_materials='EXPORT', export_image_format='NONE', export_vertex_color='ACTIVE', export_all_vertex_colors=False)


def vnorm(v, f):
    t = v[f]; fn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); n = np.zeros_like(v)
    for j in range(3): np.add.at(n, f[:, j], fn)
    return n / (np.linalg.norm(n, axis=1)[:, None] + 1e-9), fn / (np.linalg.norm(fn, axis=1)[:, None] + 1e-9)


def run(name):
    t0 = time.time(); K = MINES[name]; W = f'{WORK}/{K["dir"]}'; os.chdir(W); sys.path[:0] = [W]
    M = importlib.import_module(K['module'])
    if K.get('now'): M.NOW = K['now']; M.WAYS = {K['now']: M.PATHS[K['now']]}
    WAYS = {k: np.asarray(v, float) for k, v in {**M.WAYS, **(K['more_ways']() if K.get('more_ways') else {})}.items()}; WAYS = {k: WAYS[k] for k in sorted(WAYS, key=lambda k: k != 'approach')}      # the way in comes first: its start is the doorway
    for k, m in K.get('trim', {}).items(): WAYS[k] = WAYS[k][m(WAYS[k])]
    r = dict(np.load(K.get('rockfile', 'out/rock.npz')))
    for x in K.get('also', []): q = np.load(x); r = dict(v=np.r_[r['v'], q['v']], f=np.r_[r['f'], q['f'] + len(r['v'])])
    S = dict(np.load('out/static.npz')); S.update(np.load(K['more']) if K.get('more') else {}); J = json.load(open('out/scene.json')); O = Out(); say = []
    way = np.concatenate(list(WAYS.values())); from scipy.spatial import cKDTree; tw = cKDTree(way)
    # ---- rock
    v, f = r['v'].astype(float), r['f']; full = BVHTree.FromPolygons(v.tolist(), f.tolist())
    if K.get('cut'):
        c = v[f].mean(1); f = f[K['cut'](c)]
    v, f = decimate(v, f, K['rock']); vn, fn = vnorm(v, f); tr = BVHTree.FromPolygons(v.tolist(), f.tolist())
    if K.get('flip'): vn, fn, f = -vn, -fn, f[:, ::-1]
    ao = occlusion(tr, v, vn); c = v[f].mean(1)
    floor = (fn[:, 2] > .74) & (tw.query(c)[0] < K.get('floor', 60)); 
    if K.get('shelf'):                                                                  # small shelves in a wall are rock, only a real floor is floor
        from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components; i_ = np.where(floor)[0]; k_ = np.repeat(np.arange(len(i_)), 3); lab = connected_components(coo_matrix((np.ones(len(k_)), (k_, len(i_) + f[i_].ravel())), (len(i_) + len(v),) * 2), directed=False)[1][:len(i_)]
        ar = np.linalg.norm(np.cross(v[f[i_, 1]] - v[f[i_, 0]], v[f[i_, 2]] - v[f[i_, 0]]), axis=1) / 2; a_ = np.bincount(lab, ar)[lab]; near_ = np.zeros(lab.max() + 1, bool); np.logical_or.at(near_, lab, np.abs(tw.query(c[i_])[0]) < 2.5); floor[i_] = (a_ > K['shelf']) & near_[lab]
    tone = .90 + .20 * noise(v * [1, 1, 1.7], 11.) - .05 + .06 * noise(v, 3.1, 2)
    shade = (.42 + .58 * np.clip((ao - .12) / .62, 0, 1) ** .8) * tone
    col = np.repeat(shade[:, None], 3, 1)
    if K.get('paint'): col = K['paint'](M, v, vn, col, noise)
    if K.get('turf'): # small triangles along the edge between the mine's floor and the region's ground
        p, rad, where = K['turf']
        for _ in range(3):
            c = v[f].mean(1); e = np.linalg.norm(v[f] - np.roll(v[f], 1, 1), axis=2).max(1); m = where(c) & (fn[:, 2] > .55) & (e > 2.2) & (np.abs(np.linalg.norm(c - p, axis=1) - rad) < 4 + e / 2)
            if not m.any(): break
            a, b, d = f[m].T; n0 = len(v); k = m.sum(); mid = [(v[x] + v[y]) / 2 for x, y in ((a, b), (b, d), (d, a))]; v = np.r_[v, *mid]; vn = np.r_[vn, *[(vn[x] + vn[y]) / 2 for x, y in ((a, b), (b, d), (d, a))]]; col = np.r_[col, *[(col[x] + col[y]) / 2 for x, y in ((a, b), (b, d), (d, a))]]
            ab, bd, da = [n0 + q * k + np.arange(k) for q in range(3)]; new = np.r_[np.c_[a, ab, da], np.c_[ab, b, bd], np.c_[da, bd, d], np.c_[ab, bd, da]]; f = np.r_[f[~m], new]; fn = np.r_[fn[~m], np.tile(fn[m], (4, 1))]
            floor = np.r_[floor[~m], np.tile(floor[m], 4)]
        c = v[f].mean(1)
    # the corner normal leans to the flat face, so planes stay planes
    fl = K.get('flat', .55); cn = vn[f].reshape(-1, 3) * (1 - fl) + np.repeat(fn, 3, 0) * fl; cn /= np.linalg.norm(cn, axis=1)[:, None] + 1e-9
    P = v[f].reshape(-1, 3); C = col[f].reshape(-1, 3); land = K['land'](c, fn) if K.get('land') else np.array([fn[i, 2] > -.2 and tw.query(c[i])[0] > K.get('far', 24) and full.ray_cast(Q(c[i] + fn[i] * .5), Q((0, 0, 1)), 400)[0] is None for i in range(len(f))])
    kinds = [('Floor', floor & ~land), ('Rock', ~floor & ~land), ('Land', land)]
    if K.get('own'): own = K['own'][1](M, c, fn) & ~land; kinds = [(a, b & ~own) for a, b in kinds] + [(K['own'][0], own)]
    if K.get('turf'): # the region's own ground begins some studs outside the door; the mine's floor creeps out to it with a ragged edge
        p, rad, where = K['turf']; near_ = np.linalg.norm(c - p, axis=1) + 7 * (noise(c, 8.) - .5); t_ = where(c) & (fn[:, 2] > .55) & (near_ > rad); i_ = np.where(t_)[0]
        t_[i_] = [full.ray_cast(Q(c[i] + fn[i] * .5), Q((0, 0, 1)), 400)[0] is None for i in i_]; kinds = [(a, b & ~t_) for a, b in kinds] + [('Turf', t_)]
    fit = Fit(name, full) if 'outline' in SITES_.get(name, {}) else None
    if fit: # the outside lies on the game's ground
        w_ = fit.wants(c); kinds = [(a, b & w_ if a in ('Turf', 'Land') else b) for a, b in kinds]; v = fit.verts(v); vn, fn = vnorm(v, f); cn = vn[f].reshape(-1, 3) * (1 - fl) + np.repeat(fn, 3, 0) * fl; cn /= np.linalg.norm(cn, axis=1)[:, None] + 1e-9; P = v[f].reshape(-1, 3)
        steep = dict(kinds)['Floor'] & (fn[:, 2] < .5); kinds = [(a, b & ~steep if a == 'Floor' else b | steep if a == 'Rock' else b) for a, b in kinds]; say.append(f'{steep.sum()} floor faces became wall')
    for kind, m in kinds:
        for i, idx in enumerate(split(c, np.where(m)[0], K.get('size', 72.)) if m.any() else []):
            q = (idx[:, None] * 3 + np.arange(3)).ravel(); O.add(f'{kind}_{i+1:02d}', P[q], cn[q], C[q], mat=kind, kind=kind)
    if fit:
        if 'crag' in fit.S and 'ring' not in fit.S:
            sv, sf, kinds_ = fit.quarry(); sn = vnorm(sv, sf)[0]
            for k_, m_ in kinds_.items():
                q = sv[sf[m_]].reshape(-1, 3); n_ = sn[sf[m_]].reshape(-1, 3); O.add(k_ + '_90', q, n_, np.repeat((.92 * (.9 + .2 * noise(q, 7.)))[:, None], 3, 1), mat=k_, kind=k_)
        sv, sf = fit.skirt() if 'crag' not in fit.S else fit.foot()[:2]
        if len(sf): sn = vnorm(sv, sf)[0]; q = sv[sf].reshape(-1, 3); O.add('Turf_93', q, sn[sf].reshape(-1, 3), np.repeat((.97 * (.95 + .1 * noise(q, 11.)))[:, None], 3, 1), mat='Turf', kind='Turf'); say.append(f'{len(sf)} triangles of ground added')
        for k_, q in (fit.cap() if 'cap' in fit.S else fit.lid() if 'lid' in fit.S else {}).items():
            n_ = np.repeat(np.cross(q[1::3] - q[::3], q[2::3] - q[::3]), 3, 0); n_ /= np.linalg.norm(n_, axis=1)[:, None] + 1e-9; O.add(k_ + '_92', q, n_, np.tile({'Land': [.7] * 3, 'Rock': [.55] * 3, 'Root': [.55, .5, .42], 'FoliageGlow': [.45, .85, .35]}[k_], (len(q), 1)), mat=k_, kind=k_)
        if 'crag' in fit.S: fv, _, ff = fit.foot(); fn_ = np.repeat(np.cross(fv[ff[:, 1]] - fv[ff[:, 0]], fv[ff[:, 2]] - fv[ff[:, 0]]), 3, 0); fn_ /= np.linalg.norm(fn_, axis=1)[:, None] + 1e-9; O.add('Land_94', fv[ff].reshape(-1, 3), fn_, np.full((len(ff) * 3, 3), .85), mat='Land', kind='Land')
        hv, hf = fit.hem(); hn = np.repeat(np.cross(hv[hf[:, 1]] - hv[hf[:, 0]], hv[hf[:, 2]] - hv[hf[:, 0]]), 3, 0); hn /= np.linalg.norm(hn, axis=1)[:, None] + 1e-9; O.add('Land_91', hv[hf].reshape(-1, 3), hn, np.full((len(hf) * 3, 3), .8), mat='Land', kind='Land')
    # ---- how far the lighter floor lies from the walk
    off = []; pts = []
    for k, w in WAYS.items():
        for p in w:
            a = full.ray_cast(Q(p + [0, 0, 2.5]), Q((0, 0, -1)), 12); b = tr.ray_cast(Q(p + [0, 0, 2.5]), Q((0, 0, -1)), 12)
            if a[0] is not None: pts.append([round(float(z), 1) for z in p]); off.append(99. if b[0] is None else abs(a[0].z - b[0].z))
    off = np.array(off); k = int(off.argmax()); say.append(f'floor off by {off.max():.2f} at most, {np.mean(off):.2f} on average ({len(off)} points), worst at {pts[k]}')
    # ---- things people and nature put there
    names = sorted({k.split('|')[0] for k in S})
    for n in names:
        spec = next((q for a, q in K['things'].items() if n == a or (a.endswith('*') and n.startswith(a[:-1]))), None)
        if spec is None: say.append(f'left out: {n} ({len(S[n+"|0"])//3} triangles)'); continue
        p, nn, uv, t = [S[f'{n}|{i}'].astype(float) for i in range(4)]
        for mat, sel, ratio, tint, *nm in spec:
            q = p.reshape(-1, 3, 3); m = sel(q.mean(1), t.reshape(-1, 3, 3)[:, 0], uv.reshape(-1, 3, 2).mean(1)) if sel else np.ones(len(q), bool)
            if not m.any(): continue
            kk = np.repeat(m, 3); a, b, d, e = p[kk], nn[kk], uv[kk], t[kk]
            if fit:
                a, w_ = fit.things(a, n); w_ = np.repeat(w_.reshape(-1, 3).all(1), 3); a, b, d, e = a[w_], b[w_], d[w_], e[w_]
                if not len(a): continue
            if ratio == 'flat': a, b, d, e = planar(a, d, e)
            elif ratio < 1:                                     # only for grown shapes, their picture comes from the vertex colour
                vv, ff = weld(a, 2e-3); vv, ff = decimate(vv, ff, ratio); vm, fm = vnorm(vv, ff); a = vv[ff].reshape(-1, 3); b = vm[ff].reshape(-1, 3); d = np.zeros((len(a), 2)); e = None
            l = np.linalg.norm(b, axis=1); b[l < .5] = np.repeat(vnorm(*weld(a))[1], 3, 0)[l < .5] if len(weld(a)[1])*3 == len(a) else [0, 0, 1]
            co = tint(a, b, d, e, noise) if tint else (np.clip(e, 0, 1) if e is not None else np.ones((len(a), 3)))
            ce = a.reshape(-1, 3, 3).mean(1)
            for i, idx in enumerate(split(ce, np.arange(len(ce)), K.get('size', 72.) * 1.3)):
                j = (idx[:, None] * 3 + np.arange(3)).ravel(); O.add(f'{nm[0] if nm else mat + "_" + n}_{i+1:02d}', a[j], b[j], co[j], d[j], mat=mat, kind='Thing')
    # ---- moving things: each about its own origin, exactly as the walk moved it
    dyn = {}
    for d in K.get('moving', {}):
        for k, cnt in J['dyn'][d].items():
            a = np.fromfile(f'web/m/{d}_{k}.bin', 'f4').astype(float); q = [a[:cnt*3].reshape(-1, 3), a[cnt*3:cnt*6].reshape(-1, 3), a[cnt*6:cnt*8].reshape(-1, 2), a[cnt*8:cnt*11].reshape(-1, 3)]
            O.add(f'Move_{d}_{k}', q[0], q[1], np.clip(q[3], 0, 1), q[2], mat=K['moving'][d].get(k, dict(wood='Timber', iron='Iron', rope='Rope').get(k, k)), kind='Move', move=d); dyn.setdefault(d, []).append(O.parts[-1]['name'])
    # ---- moving pieces that only the game has (a skip under the crane), and one grown thing cut into links
    for d, mats in (K['make'](M) if K.get('make') else {}).items():
        for k, q in mats.items(): O.add(f'Move_{d}_{k}', *[np.asarray(z, float) for z in (q[0], q[1], np.clip(q[3], 0, 1), q[2])], mat=dict(wood='Timber', iron='Iron', rope='Rope', rock='Rock', bronze='Bronze')[k], kind='Move', move=d)
    for d, (key, n) in K.get('links', {}).items():
        P_, N_, C_, U_ = O.drop(next(r_['name'] for r_ in O.parts if r_.get('move') == d)); line = np.asarray(J[key], float); mid = P_.reshape(-1, 3, 3).mean(1); who = np.minimum(cKDTree(line).query(mid)[1] * n // len(line), n - 1)
        for i in range(n):
            j = (np.where(who == i)[0][:, None] * 3 + np.arange(3)).ravel()
            if len(j): O.add(f'Move_{d}{i+1:02d}', P_[j], N_[j], C_[j], U_[j], mat='Root', kind='Move', move=f'{d}{i+1:02d}')
    poses = {k: [[t] + cf(p, R) for t, p, R in q] for k, q in (K['poses'](M, J) if K.get('poses') else {}).items()}
    for r_ in O.parts:
        if r_['kind'] == 'Move' and r_['move'] not in poses: poses[r_['move']] = [[0] + cf((0, 0, 0), np.eye(3))]; say.append('no place given for ' + r_['move'])
    # ---- lamps, veins, ways
    air, waters = hollow(K, full, tw)
    marks = {k: (up(q) if np.ndim(q) == 1 else [up(x) for x in q]) for k, q in K['marks'](M, J).items()} if K.get('marks') else {}
    lamps = [dict(at=up(l['p']), e=round(l.get('e', 1.), 2)) for l in J.get('lamps', []) if not K.get('nolamp') or not K['nolamp'](l['p'])] + [dict(at=up(p), e=e) for p, e in K.get('lamps', [])] + [dict(at=[float(q) for q in p], e=e, colour=c, **({'when': w} if w else {})) for p, e, c, w in (K['glow'](marks) if K.get('glow') else [])]
    veins = spots(K, WAYS, tr, tw)
    data = dict(site=K['site'], units='studs, Y up, mouth of the mine at 0', parts=O.parts, lamps=lamps, veins=veins, marks=marks, day=[dict(at=up(a), to=up(b), angle=w, e=e) for a, b, w, e in K.get('day', [])], extra=K['extra'](J) if K.get('extra') else {}, look=K['look'], poses=poses, rides=K['rides'](M, J) if K.get('rides') else {}, air=air, water=waters, climb=[[*up(a), round(float(h), 1)] for a, h in (K['climb'](M, lambda p, d: tr.ray_cast(Q([float(c) for c in p]), Q(d), 30)[0]) if K.get('climb') else [])],
                ways={k: [up(p) for p in w[np.unique(np.linspace(0, len(w) - 1, max(2, int(np.linalg.norm(np.diff(w, axis=0), axis=1).sum() / 5))).astype(int))]] for k, w in WAYS.items()})
    os.makedirs(f'{OUT}/{name}', exist_ok=True); O.write(f'{OUT}/{name}/{K["site"]}.glb'); json.dump(data, open(f'{OUT}/{name}/{K["site"]}.json', 'w'))
    tot = {}
    for p in O.parts: a = tot.setdefault(p['mat'], [0, 0]); a[0] += 1; a[1] += p['tris']
    print(f'== {name}: {len(O.parts)} parts, {sum(p["tris"] for p in O.parts)} triangles, biggest {max(p["tris"] for p in O.parts)}, lamps {len(lamps)}, veins {len(veins)}, {time.time()-t0:.0f} s\n   {tot}\n   ' + '\n   '.join(say), flush=True)


def cf(p, R):
    """place + turning of the mine (z up) as the twelve numbers of a CFrame (y up)"""
    B = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float); r = B @ np.asarray(R, float) @ B.T
    return [round(float(q), 4) for q in [*(B @ np.asarray(p, float)), *r.ravel()]]


def boxes(m):
    """few boxes that fill the true cells of m exactly"""
    m = m.copy(); out = []
    for i, j, k in np.argwhere(m):
        if not m[i, j, k]: continue
        a = i + 1
        while a < m.shape[0] and m[a, j, k]: a += 1
        b = j + 1
        while b < m.shape[1] and m[i:a, b, k].all(): b += 1
        c = k + 1
        while c < m.shape[2] and m[i:a, j:b, c].all(): c += 1
        m[i:a, j:b, k:c] = False; out.append([i, j, k, a, b, c])
    return out


def hollow(K, tr, tw, st=4.):
    """where the mine is hollow, in cubes of 4 studs: the ground is dug away there, water stands there, and people there are inside"""
    lo, hi = K.get('inside') or (tw.data.min(0) - 60, tw.data.max(0) + [60, 60, 130])
    ax = [np.arange(math.floor(a / st) * st + st / 2, b, st) for a, b in zip(lo, hi)]; sh = [len(a) for a in ax]; air = np.zeros(sh, bool); near = np.zeros(sh, bool)
    H = [Q((math.cos(a), math.sin(a), 0)) for a in np.arange(8) * math.pi / 4]
    for i, x in enumerate(ax[0]):
        for j, y in enumerate(ax[1]):
            for k, z in enumerate(ax[2]):
                p = Q((x, y, z)); h = tr.find_nearest(p, 40.)
                if h[0] is None: continue
                if (p - h[0]).dot(h[1]) * (-1 if K.get('flip') else 1) > 0:
                    if tr.ray_cast(p, Q((0, 0, 1)), 400)[0] is not None or sum(tr.ray_cast(p, d, 75)[0] is not None for d in H) >= 6: air[i, j, k] = True
                elif h[3] < 3.4: near[i, j, k] = True
    from scipy.ndimage import label, binary_dilation
    l, n = label(air); keep = {l[tuple(np.clip([int((c - a[0] + st / 2) // st) for c, a in zip(p + [0, 0, 3], ax)], 0, np.array(sh) - 1))] for p in tw.data} - {0}
    air = np.isin(l, list(keep)); dug = air | (near & binary_dilation(air, np.ones((3, 3, 3))))
    def out(m): return [[round(float(ax[0][a] - st / 2)), round(float(ax[2][c] - st / 2)), round(float(-ax[1][e - 1] - st / 2)), round((d - a) * st), round((f - c) * st), round((e - b) * st)] for a, b, c, d, e, f in boxes(m)]
    W = []
    X, Y, Z = np.meshgrid(*ax, indexing='ij')
    for w in K.get('water', []):
        m = dug & (Z - st / 2 < w['level'])
        if 'x' in w: m &= (X > w['x'][0]) & (X < w['x'][1])
        W.append(dict(level=w['level'], dry=w.get('dry'), boxes=out(m)))
    print('   hollow', int(air.sum() * st ** 3), 'cubic studs in', len(out(dug)), 'boxes; water boxes', [len(w['boxes']) for w in W])
    return out(dug), W


# the ore shapes of Dec 31 (item-textures/ores/*.sizes.json, PR 54): how high they stand and how far they come out from their middle
VEIN = dict(Coal=(6.6, 3.4), Copper=(6., 2.7), Iron=(4.7, 3.2), Lead=(6.1, 3.1), Silver=(7., 3.2), ColdIron=(5.2, 3.9), Amethyst=(9.9, 4.2), Sapphire=(9.2, 3.5), Emerald=(9.1, 3.5), Ruby=(7.7, 3.6))


def spots(K, WAYS, tr, tw):
    """places for the game's own ore veins: at the foot of a wall beside the way, never in it, at least 9 studs apart"""
    out = []; g = np.random.default_rng(7)
    for w in K.get('veins', []):
        P = WAYS[w['way']]; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; a, b = w.get('part', (0, 1)); got = 0
        for u in np.linspace(a, b, 160)[g.permutation(160)]:
            if got >= w['n']: break
            p = np.array([np.interp(u * L[-1], L, P[:, c]) for c in range(3)]); an = g.uniform(0, 2 * math.pi); d = np.array([math.cos(an), math.sin(an), 0])
            h = tr.ray_cast(Q(p + [0, 0, 2.2]), Q(d), w.get('reach', 40))
            if h[0] is None or h[3] < w.get('clear', 5.5) or h[1].normalized().z > .5: continue
            if w.get('hang'):                                   # no room on the floor: the vein sits in the wall at the height of a chest
                q = np.array(h[0]) + d * .5
                if any(np.linalg.norm(np.array(o['_']) - q) < w.get('gap', 9.) for o in out): continue
                out.append(dict(ore=w['ore'], zone=w.get('zone', 1), hang=1, at=up(q), face=[round(-d[0], 3), 0, round(d[1], 3)], _=q.tolist())); got += 1; continue
            q = np.array(h[0]) - d * 1.6; s = tr.ray_cast(Q(q + [0, 0, 1.]), Q((0, 0, -1)), 8); r_ = tr.ray_cast(Q(q), Q((0, 0, 1)), 40)
            if s[0] is None or abs(s[0].z - p[2]) > w.get('step', 3.) or s[1].z < .8 or (r_[0] is not None and r_[3] < 3.5): continue
            q[2] = s[0].z
            top, half = VEIN[w['ore']]                          # it must stand free under the roof and leave the way open in front of it
            if any((u_ := tr.ray_cast(Q(q - d * k + [0, 0, 1.5]), Q((0, 0, 1)), 40))[0] is not None and u_[3] + 1.5 < top - .4 for k in (0., 1.5)): continue
            q[:2] += d[:2] * w.get('back', 0)                   # in a narrow place it stands deeper in the wall
            if tw.query(q)[0] < half + 1.6: continue
            if tw.query(q)[0] < w.get('clear', 5.5) - 1.2 or any(np.linalg.norm(np.array(o['_']) - q) < w.get('gap', 9.) for o in out): continue
            out.append(dict(ore=w['ore'], zone=w.get('zone', 1), at=up(q), face=[round(-d[0], 3), 0, round(d[1], 3)], _=q.tolist())); got += 1
        if got < w['n']: print('   only', got, 'of', w['n'], w['ore'], 'on', w['way'], list(WAYS))
    for o in out: o.pop('_')
    return out


if __name__ == '__main__':
    for n in sys.argv[1:]: run(n)
