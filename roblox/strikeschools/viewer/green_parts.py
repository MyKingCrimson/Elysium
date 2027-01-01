"""The green as the pieces it is made of (houses, trees, benches, path stones), for duel.py --houses: the strike that bends the place copies
these, as it copies the real parts in the game. Returns [centre, size, colour, triangles (relative to the centre), their numbers in green_p.bin]."""
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components


def pieces(folder, far=98, biggest=44):
    p = np.fromfile(folder + '/green_p.bin', '<f4').reshape(-1, 3); c = np.fromfile(folder + '/green_c.bin', 'u1').reshape(-1, 3, 3); P = p.reshape(-1, 3, 3); n = len(P)
    _, t = np.unique(np.round(p * 50).astype(int), axis=0, return_inverse=True); t = t.reshape(-1, 3)
    m, l = connected_components(coo_matrix((np.ones(2 * n), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), shape=(t.max() + 1,) * 2), False); L = l[t[:, 0]]
    lo = np.full((m, 3), 1e9); hi = -lo; np.minimum.at(lo, L, P.min(1)); np.maximum.at(hi, L, P.max(1)); mid = (lo + hi) / 2
    ok = np.where((np.hypot(mid[:, 0], mid[:, 2] + 6) < far) & ((hi - lo).max(1) < biggest) & (hi[:, 1] > .4))[0]
    group = list(range(len(ok))); root = lambda i: i if group[i] == i else root(group[i]); box = [(lo[i].copy(), hi[i].copy()) for i in ok]
    flat = [hi[i][1] < 1.6 for i in ok]
    for i in range(len(ok)): # what touches belongs to one house, as long as that stays a house; stones of a path stay stones
        for j in range(i):
            a, b = root(i), root(j)
            if a == b or flat[i] != flat[j] or flat[i]: continue
            if (box[a][0] - .2 < box[b][1]).all() and (box[b][0] - .2 < box[a][1]).all():
                l0, h0 = np.minimum(box[a][0], box[b][0]), np.maximum(box[a][1], box[b][1])
                if max((h0 - l0)[[0, 2]]) < 34: group[b] = a; box[a] = (l0, h0)
    out = []
    for r in sorted({root(i) for i in range(len(ok))}):
        ids = [ok[i] for i in range(len(ok)) if root(i) == r]; tri = np.where(np.isin(L, ids))[0]; a, b = box[r]; centre = (a + b) / 2
        out.append((centre, b - a, c[tri].reshape(-1, 3).mean(0) / 255, P[tri] - centre, tri))
    return out


def no_benches(folder):
    """Elysium's greens have no benches: flattens them in green_p.bin (run once on a fresh cut: python3 green_parts.py <folder>)."""
    gone = [tri for centre, size, colour, _, tri in pieces(folder) if colour[0] < .18 and size[1] < 3.2 and len(tri) < 50]
    f = folder + '/green_p.bin'; p = np.fromfile(f, '<f4').reshape(-1, 9)
    for tri in gone: p[tri] = 0
    p.tofile(f); return len(gone)


if __name__ == '__main__':
    import sys
    print(no_benches(sys.argv[1]), 'pieces of benches gone')
