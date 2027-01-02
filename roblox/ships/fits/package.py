"""The large parts and the small works as files for Studio's importer, and the script that puts them into ShipMeshes.
python3 package.py <folder of the ships' glb> <folder of *-parts.glb and *-works.glb> <out>
No picture goes up: every one lies on a ship that is in the place already (the ten, and the two great ships), and setup.lua takes it from there."""
import hashlib, json, os, struct, sys
import numpy as np
FLEET, FITS, OUT = sys.argv[1:4]; HERE = os.path.dirname(os.path.abspath(__file__)); os.makedirs(OUT, exist_ok=True)
HULLS = dict(Skiff='skiff', Coaster='coaster', BellTender='bellboat', StormCutter='cutter', Lifter='lifter', Cog='cog', Longship='longship', WhiteOak='whiteoak', Ironside='ironside', Jaeger='jaeger', Bulwark='bulwark', Deepmaw='deepmaw')
def load(f):
    b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; return json.loads(b[20:20 + n]), b[28 + n:]
def view(j, B, i): v = j['bufferViews'][i]; o = v.get('byteOffset', 0); return B[o:o + v['byteLength']]
def picture(j, B, mesh):
    t = j['materials'][mesh['primitives'][0]['material']]['pbrMetallicRoughness'].get('baseColorTexture')
    return t and hashlib.sha1(view(j, B, j['images'][j['textures'][t['index']]['source']]['bufferView'])).hexdigest()
num = lambda v: '%.4g' % v if abs(v) < 1 else '%.3f' % v
have = {}
for hull in ('Jaeger', *HULLS):  # the Jaeger first: she carries most of them
    for tail, what in (('', ''), ('-fits', 'Fits')):
        j, B = load(f'{FLEET}/{HULLS[hull]}{tail}.glb')
        for nd in j['nodes']:
            sha = picture(j, B, j['meshes'][nd['mesh']]) if 'mesh' in nd else None
            if sha: have.setdefault(sha, (hull + what, nd['name']))
rows, total = [], [0, 0, 0]
for hull, f in HULLS.items():
    for tail in ('parts', 'works'):
        j, B = load(f'{FITS}/{f}-{tail}.glb'); model = hull + tail.capitalize(); tris = 0; seen = set()
        for nd in j['nodes']:
            m = j['meshes'][nd['mesh']]; a = j['accessors'][m['primitives'][0]['attributes']['POSITION']]; lo, hi = np.array(a['min']), np.array(a['max']); c = (lo + hi) / 2 + np.array(nd.get('translation', (0, 0, 0)))
            assert 'matrix' not in nd and 'rotation' not in nd and nd.get('scale', [1, 1, 1]) == [1, 1, 1] and len(m['primitives']) == 1 and nd['name'] not in seen, (model, nd); seen.add(nd['name'])
            n = j['accessors'][m['primitives'][0]['indices']]['count'] // 3; tris += n; assert n <= 20000 and max(hi - lo) < 2048, (model, nd['name'], n)
            rows.append('\t{ "%s", "%s", { %s }, { %s }, { "%s", "%s" } },' % (model, nd['name'], ', '.join(map(num, c)), ', '.join(map(num, hi - lo)), *have[picture(j, B, m)]))
        gone = {i['bufferView'] for i in j.get('images', [])}; vs = [i for i in range(len(j['bufferViews'])) if i not in gone]; blob, views = b'', []
        for i in vs: d = view(j, B, i); blob += b'\0' * (-len(blob) % 4); views.append(dict(j['bufferViews'][i], byteOffset=len(blob))); blob += d
        for a in j['accessors']: a['bufferView'] = vs.index(a['bufferView'])
        for t in j['materials']: t['pbrMetallicRoughness'].pop('baseColorTexture', None)
        for k in ('textures', 'images', 'samplers'): j.pop(k, None)
        blob += b'\0' * (-len(blob) % 4); j['bufferViews'] = views; j['buffers'] = [dict(byteLength=len(blob))]; js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
        open(f'{OUT}/{model}.glb', 'wb').write(b'glTF' + struct.pack('<II', 2, 28 + len(js) + len(blob)) + struct.pack('<I', len(js)) + b'JSON' + js + struct.pack('<I', len(blob)) + b'BIN\0' + blob)
        print(model, len(j['nodes']), tris, os.path.getsize(f'{OUT}/{model}.glb')); total[0] += len(j['nodes']); total[1] += tris; total[2] += os.path.getsize(f'{OUT}/{model}.glb')
open(f'{OUT}/1_setup_ship_parts.lua', 'w').write(open(f'{HERE}/setup.lua').read().replace('\t--PIECES--', '\n'.join(rows)))
print('meshes', total[0], 'triangles', total[1], 'bytes', total[2], 'pictures taken from', sorted(set(have[k] for k in have if '"%s", "%s" }' % have[k] in '\n'.join(rows))))
