"""Boots become pieces of their own, so that soles lie flat on a leaning deck, and the shoulder end of a sleeve gets the sleeve's cloth (dark, it looked like a hole).
python3 split_boots.py old/sailors.glb new/sailors.glb   (also rewrites the pieces' places in ../../SailorData.lua). Run once on what export_sailors.py wrote."""
import io, json, pathlib, re, struct, sys
import numpy as np
from PIL import Image

raw = pathlib.Path(sys.argv[1]).read_bytes()
size = struct.unpack('<I', raw[12:16])[0]
doc, blob = json.loads(raw[20:20 + size]), raw[28 + size:]
if any(q['name'].endswith('_FootL') for q in doc['nodes']):
    sys.exit('this file has its boots already')


def read(i):
    a = doc['accessors'][i]; v = doc['bufferViews'][a['bufferView']]
    wide, kind = {'VEC3': 3, 'VEC2': 2, 'SCALAR': 1}[a['type']], {5126: 'f4', 5123: 'u2', 5125: 'u4'}[a['componentType']]
    return np.frombuffer(blob, kind, a['count'] * wide, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, wide)


def islands(P, I):
    _, w = np.unique(np.round(P, 3), axis=0, return_inverse=True); F = w.ravel()[I]; up = np.arange(F.max() + 1)
    def top(x):
        while up[x] != x: up[x] = up[up[x]]; x = up[x]
        return x
    for a, b, c in F: up[top(a)] = top(b); up[top(b)] = top(c)
    mine = np.array([top(a) for a in F[:, 0]])
    return [np.where(mine == k)[0] for k in np.unique(mine)]


views, accs, out = [], [], bytearray()
def put(data, kind, wide, target):
    while len(out) % 4: out.append(0)
    views.append(dict(buffer=0, byteOffset=len(out), byteLength=data.nbytes, target=target)); out.extend(data.tobytes())
    a = dict(bufferView=len(views) - 1, componentType=kind, count=len(data), type={3: 'VEC3', 2: 'VEC2', 1: 'SCALAR'}[wide])
    if wide == 3: a |= dict(min=data.min(0).tolist(), max=data.max(0).tolist())
    accs.append(a); return len(accs) - 1


pictures = []
for m in doc['images']:
    v = doc['bufferViews'][m['bufferView']]
    pictures.append(blob[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])
picture = [np.asarray(Image.open(io.BytesIO(p)).convert('RGB')).astype(float) for p in pictures]
meshes, nodes, places = [], [], {}


def write(name, P, N, U, I, mat):
    keep = np.unique(I); I = np.searchsorted(keep, I); P, N, U = P[keep], N[keep], U[keep]
    mid = (P.max(0) + P.min(0)) / 2; places[name] = mid
    meshes.append(dict(name=name, primitives=[dict(attributes=dict(POSITION=put((P - mid).astype('f4'), 5126, 3, 34962), NORMAL=put(N.astype('f4'), 5126, 3, 34962), TEXCOORD_0=put(U.astype('f4'), 5126, 2, 34962)), indices=put(I.astype('u2').reshape(-1, 1), 5123, 1, 34963), material=mat)]))
    nodes.append(dict(name=name, mesh=len(meshes) - 1, translation=[float(v) for v in mid]))


for q in doc['nodes']:
    p = doc['meshes'][q['mesh']]['primitives'][0]; at = p['attributes']
    P, N, U = read(at['POSITION']) + np.array(q['translation']), read(at['NORMAL']).copy(), read(at['TEXCOORD_0']).copy()
    I = read(p['indices']).reshape(-1, 3).astype(int); who, piece = q['name'].split('_'); mat = p['material']
    if piece.startswith('UpperArm'):  # the flat end at the shoulder: the cloth of the side next to it
        box = max((k for k in islands(P, I) if len(k) == 12), key=lambda k: P[I[k]][..., 1].max()); T = I[box]; y = P[T][..., 1]; high, low = y.max(), y.min()
        side = T[(np.ptp(y, axis=1) > .1) & (N[T][..., 2].mean(1) < -.7)]; v = np.unique(side)
        fit = np.linalg.lstsq(np.c_[P[v][:, :2], np.ones(len(v))], U[v], rcond=None)[0]
        ends = np.unique(T[(y > high - .02).all(1)]); z = P[ends][:, 2]; depth = (z - z.min()) / max(np.ptp(z), .01) * (high - low) * .8
        U[ends] = np.c_[P[ends][:, 0], high - .06 - depth * .9, np.ones(len(ends))] @ fit
    if not piece.startswith('LowerLeg'):
        write(q['name'], P, N, U, I, mat); continue
    parts = islands(P, I); shin = max((k for k in parts if len(k) == 12), key=lambda k: P[I[k]][..., 1].max())
    boot = np.setdiff1d(np.arange(len(I)), shin); sole = min((k for k in parts if len(k) == 12), key=lambda k: P[I[k]][..., 1].min())
    # the bare foot inside the boot takes the boot's leather, so that no skin shows at a torn edge
    im = picture[doc['textures'][doc['materials'][mat]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]; leather = np.setdiff1d(boot, sole)
    mids = U[I[leather]].mean(1); area = np.linalg.norm(np.cross(P[I[leather]][:, 1] - P[I[leather]][:, 0], P[I[leather]][:, 2] - P[I[leather]][:, 0]), axis=1)
    c = im[np.clip((mids[:, 1] % 1 * im.shape[0]).astype(int), 0, im.shape[0] - 1), np.clip((mids[:, 0] % 1 * im.shape[1]).astype(int), 0, im.shape[1] - 1)]
    want = np.median(np.repeat(c, np.maximum(1, (area * 40).astype(int)), 0), 0); U[np.unique(I[sole])] = mids[np.abs(c - want).sum(1).argmin()]
    write(f'{who}_{piece}', *[np.concatenate(x) for x in zip((P, N, U), (lambda v: (np.c_[(P[v][:, 0] - P[v][:, 0].mean()) * .72 + P[v][:, 0].mean(), np.where(P[v][:, 1] > P[v][:, 1].mean(), P[v].min(0)[1] + .1, P[v].min(0)[1] - .14), P[v][:, 2] * .72], N[v], U[v]))(np.unique(I[shin])))], np.concatenate([I[shin], np.searchsorted(np.unique(I[shin]), I[shin]) + len(P)]), mat)
    write(f'{who}_Foot{piece[-1]}', P, N, U, I[boot], mat)

images = []
for m, data in zip(doc['images'], pictures):
    while len(out) % 4: out.append(0)
    views.append(dict(buffer=0, byteOffset=len(out), byteLength=len(data))); out.extend(data); images.append(m | dict(bufferView=len(views) - 1))
while len(out) % 4: out.append(0)
doc |= dict(nodes=nodes, meshes=meshes, accessors=accs, bufferViews=views, images=images, buffers=[dict(byteLength=len(out))]); doc['scenes'] = [dict(nodes=list(range(len(nodes))))]
text = json.dumps(doc, separators=(',', ':')).encode(); text += b' ' * (-len(text) % 4)
pathlib.Path(sys.argv[2]).write_bytes(struct.pack('<4sIII4s', b'glTF', 2, 28 + len(text) + len(out), len(text), b'JSON') + text + struct.pack('<I4s', len(out), b'BIN\0') + bytes(out))

table = pathlib.Path(__file__).resolve().parents[2] / 'SailorData.lua'; lines, who = [], ''
for line in table.read_text().split('\n'):
    who = (re.match(r'\t(\w+) = \{ h', line) or [0, who])[1]; m = re.match(r'\t\t(\w+) = \{', line)
    if m and m[1].startswith('Foot'): continue
    if m: line = f'\t\t{m[1]} = {{ %.3f, %.3f, %.3f }},' % tuple(places[f'{who}_{m[1]}'])
    lines.append(line)
    if m and m[1].startswith('LowerLeg'): lines.append(f'\t\tFoot{m[1][-1]} = {{ %.3f, %.3f, %.3f }},' % tuple(places[f'{who}_Foot{m[1][-1]}']))
table.write_text('\n'.join(lines))
print(len(nodes), 'pieces')
