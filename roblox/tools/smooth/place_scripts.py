"""Extract every script's Source from a binary .rbxl into a folder, with a path index."""
import sys, struct, json, os, re
import lz4.block, zstandard

def chunks(buf):
    pos = 32
    while pos < len(buf):
        name = buf[pos:pos+4]; clen, ulen = struct.unpack_from('<II', buf, pos+4); pos += 16
        if clen == 0:
            data = buf[pos:pos+ulen]; pos += ulen
        else:
            raw = buf[pos:pos+clen]; pos += clen
            if raw[:4] == b'\x28\xb5\x2f\xfd':
                data = zstandard.ZstdDecompressor().decompress(raw, max_output_size=ulen)
            else:
                data = lz4.block.decompress(raw, uncompressed_size=ulen)
        yield name, data
        if name == b'END\0': break

def interleaved_i32(data, off, n):
    out = []
    for i in range(n):
        v = (data[off+i] << 24) | (data[off+n+i] << 16) | (data[off+2*n+i] << 8) | data[off+3*n+i]
        out.append((v >> 1) ^ -(v & 1))
    return out, off + 4*n

def cum(a):
    t = 0; out = []
    for x in a: t += x; out.append(t)
    return out

def rstr(data, off):
    n, = struct.unpack_from('<I', data, off); return data[off+4:off+4+n], off+4+n

buf = open(sys.argv[1], 'rb').read(); outdir = sys.argv[2]
assert buf[:8] == b'<roblox!'
classes = {}; names = {}; sources = {}; parent = {}; cls_of = {}
for name, data in chunks(buf):
    if name == b'INST':
        cid, = struct.unpack_from('<I', data, 0); cname, off = rstr(data, 4)
        off += 1; n, = struct.unpack_from('<I', data, off); off += 4
        refs, off = interleaved_i32(data, off, n); refs = cum(refs)
        classes[cid] = (cname.decode(), refs)
        for r in refs: cls_of[r] = cname.decode()
    elif name == b'PROP':
        cid, = struct.unpack_from('<I', data, 0); pname, off = rstr(data, 4); t = data[off]; off += 1
        cname, refs = classes[cid]
        if t == 0x01 and pname in (b'Name', b'Source'):
            for r in refs:
                s, off = rstr(data, off)
                (names if pname == b'Name' else sources)[r] = s
    elif name == b'PRNT':
        n, = struct.unpack_from('<I', data, 1)
        ch, off = interleaved_i32(data, 5, n); pa, off = interleaved_i32(data, off, n)
        for c, p in zip(cum(ch), cum(pa)): parent[c] = p

def path(r):
    parts = []
    while r in names and r != -1:
        parts.append(names[r].decode('utf-8', 'replace')); r = parent.get(r, -1)
    return '.'.join(reversed(parts))

index = []
os.makedirs(outdir, exist_ok=True)
for r, src in sources.items():
    if cls_of[r] not in ('Script', 'LocalScript', 'ModuleScript'): continue
    p = path(r); fn = re.sub(r'[^A-Za-z0-9_.-]', '_', p) + '.lua'
    k = 1
    while os.path.exists(os.path.join(outdir, fn)): k += 1; fn = fn[:-4] + f'~{k}.lua'
    open(os.path.join(outdir, fn), 'wb').write(src)
    index.append({'path': p, 'class': cls_of[r], 'file': fn, 'bytes': len(src)})
json.dump(index, open(os.path.join(outdir, '_index.json'), 'w'), indent=1)
print(len(index), 'scripts')
