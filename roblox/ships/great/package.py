"""The two great ships as files for Studio's importer, and the script that sets them up there.
python3 package.py <folder of the ships' glb and json> <out>   (the class three files must lie there too: their pictures are in the place already)
- Pictures which the ten ships brought are left out: the set-up script takes them from those ships. Only new ones are uploaded.
- Sails keep no turn of their own in the file, so the importer cannot bake it in: a sail opens along its own Y. The set-up script puts them where they belong."""
import glob, hashlib, json, os, re, struct, sys
import numpy as np
SRC, OUT = sys.argv[1:3]; HERE = os.path.dirname(os.path.abspath(__file__)); os.makedirs(OUT, exist_ok=True)
HULLS = dict(Bulwark='bulwark', Deepmaw='deepmaw')
THERE = dict(Jaeger='jaeger', JaegerFits='jaeger-fits', WhiteOak='whiteoak', Ironside='ironside', IronsideFits='ironside-fits', Cog='cog', BellTender='bellboat', StormCutter='cutter')
def load(f):
    b = open(f'{SRC}/{f}.glb', 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; return json.loads(b[20:20 + n]), b[28 + n:]
def view(j, B, i): v = j['bufferViews'][i]; o = v.get('byteOffset', 0); return B[o:o + v['byteLength']]
def picture(j, B, mesh):
    t = j['materials'][mesh['primitives'][0]['material']]['pbrMetallicRoughness'].get('baseColorTexture')
    if t is None: return None, None
    im = j['textures'][t['index']]['source']; return im, hashlib.sha1(view(j, B, j['images'][im]['bufferView'])).hexdigest()[:10]
def rot(nd):
    if 'matrix' in nd: M = np.array(nd['matrix']).reshape(4, 4).T; return M[:3, :3], M[:3, 3]
    x, y, z, w = nd.get('rotation', (0, 0, 0, 1)); R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    assert np.allclose(nd.get('scale', (1, 1, 1)), 1); return R, np.array(nd.get('translation', (0, 0, 0)), float)
have = {}
for h, f in THERE.items():
    j, B = load(f)
    for nd in j['nodes']:
        if 'mesh' in nd: have.setdefault(picture(j, B, j['meshes'][nd['mesh']])[1], (h, nd['name']))
have.pop(None, None); rows, new, listing = [], {}, []
num = lambda v: '%.4g' % v if abs(v) < 1 else '%.3f' % v
for hull, f in HULLS.items():
    info = json.load(open(f'{SRC}/{f}.json')); opens = {s['name']: s['opens'] for s in info['sails']}
    for tail, what in (('', ''), ('-fits', 'Fits'), ('-far', 'Far'), ('-wreck', 'Wreck')):
        j, B = load(f + tail); model = hull + what; drop = set(); tris = 0
        for nd in j['nodes']:
            m = j['meshes'][nd['mesh']]; im, sha = picture(j, B, m); a = j['accessors'][m['primitives'][0]['attributes']['POSITION']]; R, T = rot(nd); lo, hi = np.array(a['min']), np.array(a['max']); c = R @ ((lo + hi) / 2) + T; tris += sum(j['accessors'][q['indices']]['count'] // 3 for q in m['primitives'])
            if sha in have: drop.add(im); pic = '{ "%s", "%s" }' % have[sha]
            else: pic = '{ "%s", "%s" }' % new.setdefault(sha, (model, nd['name'], j['images'][im]['name']))[:2]
            turned = not np.allclose(R, np.eye(3)); o = opens.get(nd['name']) if not what else None
            rows.append('\t{ "%s", "%s", { %s }, { %s }, %s, %s, %s, %s },' % (model, nd['name'], ', '.join(map(num, c)), ', '.join(map(num, hi - lo)), '{ %s }' % ', '.join('%.6f' % v for v in R.ravel()) if turned else 'false', pic, '{ %g, %g }' % tuple(o) if o else 'false', 'true' if not what and nd['name'] in info['falls'] else 'false'))
            for k in ('matrix', 'rotation', 'translation'): nd.pop(k, None) if turned else None
        mats = {im: [k for k, t in enumerate(j['materials']) if t['pbrMetallicRoughness'].get('baseColorTexture') and j['textures'][t['pbrMetallicRoughness']['baseColorTexture']['index']]['source'] == im] for im in drop}
        for ks in mats.values():
            for k in ks: j['materials'][k]['pbrMetallicRoughness'].pop('baseColorTexture')
        # write the file again with only the pictures that stay
        keep = [i for i in range(len(j.get('images', []))) if i not in drop]; gone = {j['images'][i]['bufferView'] for i in drop}; vs = [i for i in range(len(j['bufferViews'])) if i not in gone]; blob = b''; views = []
        for i in vs:
            d = view(j, B, i); blob += b'\0' * (-len(blob) % 4); v = dict(j['bufferViews'][i], byteOffset=len(blob)); views.append(v); blob += d
        vm = {o: n for n, o in enumerate(vs)}; tx = [i for i, t in enumerate(j.get('textures', [])) if t['source'] in keep]
        for a in j['accessors']: a['bufferView'] = vm[a['bufferView']]
        for i in keep: j['images'][i]['bufferView'] = vm[j['images'][i]['bufferView']]
        for t in j['materials']:
            q = t['pbrMetallicRoughness'].get('baseColorTexture')
            if q: q['index'] = tx.index(q['index'])
        names = [j['images'][i]['name'] for i in keep]; j['textures'] = [dict(j['textures'][i], source=keep.index(j['textures'][i]['source'])) for i in tx]; j['images'] = [j['images'][i] for i in keep]
        for k in ('textures', 'images'):
            if not j[k]: del j[k]
        blob += b'\0' * (-len(blob) % 4); j['bufferViews'] = views; j['buffers'] = [dict(byteLength=len(blob))]; js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
        open(f'{OUT}/{model}.glb', 'wb').write(b'glTF' + struct.pack('<II', 2, 28 + len(js) + len(blob)) + struct.pack('<I', len(js)) + b'JSON' + js + struct.pack('<I', len(blob)) + b'BIN\0' + blob)
        listing.append((model, len(j['nodes']), tris, names, os.path.getsize(f'{OUT}/{model}.glb')))
lua = open(f'{HERE}/setup.lua').read().replace('\t--PIECES--', '\n'.join(rows)); open(f'{OUT}/2_setup_great_ships.lua', 'w').write(lua)
for l in listing: print(*l)
print('meshes', sum(l[1] for l in listing), 'pictures', sum(len(l[3]) for l in listing), {v[2] for v in new.values()}, 'pieces wanting a picture of the ten:', sum(r.count('{ "%s", "%s" }' % v) for v in set(have.values()) for r in rows))
