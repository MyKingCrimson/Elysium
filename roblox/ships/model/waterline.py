"""Half breadths of every hull at her waterline and above it, for the water she throws (ShipConfig.Lines). python3 waterline.py <folder of game models>"""
import sys, os, json, struct, re, numpy as np
FILES = dict(Skiff='skiff', Coaster='coaster', BellTender='bellboat', StormCutter='cutter', Lifter='lifter', Cog='cog', Longship='longship', WhiteOak='whiteoak', Ironside='ironside', Jaeger='jaeger', Bulwark='bulwark', Drakewing='drakewing')
cfg = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'ShipConfig.lua')).read()
def tris(p):
    b = open(p, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; g = json.loads(b[20:20 + n]); B = b[28 + n:]; out = []
    for nd in g['nodes']:
        m = g['meshes'][nd['mesh']] if 'mesh' in nd else None
        if not m or not m['name'].startswith(('HullPaint', 'Copper')): continue
        for q in m['primitives']:
            def read(a, t, w): v = g['bufferViews'][a['bufferView']]; return np.frombuffer(B, t, a['count'] * w, v.get('byteOffset', 0) + a.get('byteOffset', 0))
            P = read(g['accessors'][q['attributes']['POSITION']], np.float32, 3).reshape(-1, 3) + np.array(nd.get('translation', [0, 0, 0])); i = g['accessors'][q['indices']]
            out.append(P[read(i, {5123: np.uint16, 5125: np.uint32}[i['componentType']], 1).reshape(-1, 3)])
    return np.concatenate(out)
def cut(T, y, x0):
    pts = []
    for a, b in ((0, 1), (1, 2), (2, 0)):
        A, B = T[:, a], T[:, b]; k = (A[:, 1] - y) * (B[:, 1] - y) < 0; f = ((y - A[k, 1]) / (B[k, 1] - A[k, 1]))[:, None]; pts.append(A[k] + (B[k] - A[k]) * f)
    P = np.concatenate(pts); P = P[P[:, 0] > x0 - .5]; return P[:, 0] - x0, P[:, 2]
for name, f in FILES.items():
    if not os.path.exists(f'{sys.argv[1]}/{f}.glb'): continue
    h = cfg[cfg.index('\n\t%s = {' % name):][:2600]; num = lambda k: float(re.search(r'\b%s = (-?[\d.]+)' % k, h).group(1)); T = tris(f'{sys.argv[1]}/{f}.glb')
    x0 = 16.2 if name == 'Lifter' else 0; y0 = (num('sit') if ' sit = ' in h.split('\n\t}')[0] else .43) * num('draft'); up = max(num('deck') * .5, num('beam') * .12)
    def row(y, ends=None):
        x, z = cut(T, y, x0); ends = ends or (z.min(), z.max()); S = np.linspace(*ends, 9); w = (ends[1] - ends[0]) / 14
        return ends, [max([float(q) for q in x[abs(z - s) < w]] or [0]) for s in S]
    ends, low = row(y0); high = row(y0 + up, ends)[1]
    while min(high) == 0 and up > 2: up -= .4; high = row(y0 + up, ends)[1]  # above her painted planks there is nothing to measure
    print('\t%s = { x = %g, y = %.2f, up = %.2f, bow = %.1f, stern = %.1f, low = { %s }, high = { %s } },' % (name, x0, y0, up, *ends, ', '.join('%.1f' % v for v in low), ', '.join('%.1f' % v for v in high)))
