"""The real collision hulls of a MeshPart, out of its PhysicalConfigData (Roblox CSGPHS, version 8).
hulls(blob) -> list of (n,3) arrays in the mesh's own units (scale by size / InitialSize); None = a plain box;
[] = nothing to collide with. Every hull is an edgebreaker code written from its last triangle to its first: 1 bit for a
triangle with a new corner, 3 for the others."""
import struct, sys, numpy as np, zstandard
from scipy.spatial import ConvexHull
sys.setrecursionlimit(20000)
def raw(x):
    j = x.find(b'\x28\xb5\x2f\xfd')
    return None if j < 0 else zstandard.ZstdDecompressor().decompress(x[j:], max_output_size=10**8)
def ends(s, i):
    """(next position, corners) for every place where a hull that starts at i can end"""
    n, out, tot, k, C = len(s), [], 0, 0, 0
    while i < n:
        if s[i] == 0: tot -= 1; C += 1; i += 1
        else:
            if i + 3 > n: break
            t = 2*s[i+1] + s[i+2]; i += 3
            if t == 3: k += 1; tot += 3      # a new loop
            elif t == 0: k -= 1; tot -= 1    # two loops joined
            else: tot += 1
        if k < 1 or tot < 2*k: break
        if k == 1 and tot == 3: out.append((i, C + 3))
    return out
def spoiled(p):
    """how many corners lie inside their own hull"""
    if len(p) < 5: return 0
    try: return len(p) - len(ConvexHull(p).vertices)
    except Exception: return 0
def split(s, H, V, v):
    s = s.tolist(); n = len(s); memo = {}
    bad = set(); best = []
    def go(i, h, e, d):                      # d: 1 corners stored in the order of reading, -1 from the back
        if h == 0: return [] if i == n and e == (V if d > 0 else 0) else None
        if (i, h, d) in bad: return None
        for j, c in sorted(ends(s, i), key=lambda t: t[1] == 3):
            lo = e if d > 0 else e - c
            if lo < 0 or lo + c > V: continue
            if check and spoiled(v[lo:lo+c]) > 0.1*c: continue
            r = go(j, h-1, e + d*c, d)
            if r is not None: return r + [(lo, lo+c)]
        bad.add((i, h, d)); return None
    for check in (True, False):
        bad.clear()
        r = go(0, H, 0, 1) or go(0, H, V, -1)
        if r: split.how = (check,); return r
    return None
def hulls(x):
    r = raw(x)
    if r is None: return None
    H, V, T, a, b, c, bits, nb, vb = struct.unpack_from('<9I', r, 0)
    if H == 0: return []
    v = np.frombuffer(r, '<f4', V*3, 60+c+nb).reshape(V, 3).astype(float)
    w = np.unpackbits(np.frombuffer(r, np.uint8, nb, 60+c), bitorder='little').reshape(-1, 32)
    k = (bits+31)//32; top = bits - 32*(k-1)  # the last word comes first, and holds what is left over
    s = np.concatenate([w[k-1][:top]] + [w[i] for i in range(k-2, -1, -1)])
    q = split(s, H, V, v)
    if q is None: raise ValueError('hulls not found')
    return [v[i:j] for i, j in q]
