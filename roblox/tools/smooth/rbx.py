"""Reads a binary .rbxl/.rbxm outside Studio.
Needs: numpy, lz4, zstandard.
API: Place(path) -> .cls (class per ref), .name, .parent, .kids, .prop(class, name) -> {ref: value}, .path(ref), .isa_part"""
import struct
import numpy as np, lz4.block, zstandard

PARTS = ('Part', 'MeshPart', 'WedgePart', 'CornerWedgePart', 'UnionOperation', 'TrussPart', 'SpawnLocation', 'Seat', 'VehicleSeat')

def _chunks(buf):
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

def _u32(d, off, n):
    a = np.frombuffer(d, np.uint8, 4*n, off).reshape(4, n).astype(np.uint32)
    return (a[0] << 24) | (a[1] << 16) | (a[2] << 8) | a[3]

def _i32(d, off, n):
    v = _u32(d, off, n)
    return ((v >> 1).astype(np.int64)) ^ -((v & 1).astype(np.int64))

def _f32(d, off, n):
    v = _u32(d, off, n)
    return ((v >> 1) | ((v & 1) << 31)).view(np.float32).astype(np.float64)

def _str(d, off):
    n, = struct.unpack_from('<I', d, off)
    return d[off+4:off+4+n], off+4+n

def _basic(i):
    i -= 1
    nx, ny = i // 6, i % 6
    def ax(k):
        v = np.zeros(3); v[k % 3] = 1 if k < 3 else -1; return v
    x, y = ax(nx), ax(ny)
    return np.stack([x, y, np.cross(x, y)], axis=1)   # columns = right, up, back

class Place:
    def __init__(self, path):
        buf = open(path, 'rb').read()
        assert buf[:8] == b'<roblox!', 'not a binary Roblox file'
        self.classes = {}; self.cls = {}; self._raw = {}; self.parent = {}; self.shared = []
        for name, d in _chunks(buf):
            if name == b'INST':
                cid, = struct.unpack_from('<I', d, 0); cn, off = _str(d, 4)
                off += 1; n, = struct.unpack_from('<I', d, off); off += 4
                refs = np.cumsum(_i32(d, off, n))
                self.classes[cid] = (cn.decode(), refs)
                for r in refs.tolist(): self.cls[r] = cn.decode()
            elif name == b'PROP':
                cid, = struct.unpack_from('<I', d, 0); pn, off = _str(d, 4)
                self._raw[(self.classes[cid][0], pn.decode())] = (cid, d, off)
            elif name == b'SSTR':
                n, = struct.unpack_from('<I', d, 4); off = 8; self.shared = []
                for _ in range(n):
                    v, off = _str(d, off + 16); self.shared.append(v)
            elif name == b'PRNT':
                n, = struct.unpack_from('<I', d, 1)
                ch = np.cumsum(_i32(d, 5, n)); pa = np.cumsum(_i32(d, 5+4*n, n))
                self.parent = dict(zip(ch.tolist(), pa.tolist()))
        self.kids = {}
        for c, p in self.parent.items(): self.kids.setdefault(p, []).append(c)
        self.refs = {cn: r for cn, r in self.classes.values()}
        self.name = {}
        for cn, refs in self.classes.values():
            v = self.arr(cn, 'Name')
            if v is not None: self.name.update(zip(refs.tolist(), v))

    def props(self, cn): return sorted(p for c, p in self._raw if c == cn)

    def arr(self, cn, pn):
        """Values of one property, in the order of refs[cn]; None if the file does not hold it."""
        got = self._raw.get((cn, pn))
        if not got: return None
        cid, d, off = got; n = len(self.classes[cid][1]); t = d[off]; off += 1
        if t == 0x01:
            out = []
            for _ in range(n):
                s, off = _str(d, off); out.append(s.decode('utf-8', 'replace') if pn != 'Tags' and pn != 'AttributesSerialize' else s)
            return out
        if t == 0x02: return np.frombuffer(d, np.uint8, n, off).astype(bool)
        if t == 0x03: return _i32(d, off, n)
        if t == 0x04: return _f32(d, off, n)
        if t == 0x05: return np.frombuffer(d, '<f8', n, off)
        if t in (0x0C, 0x0E): return np.stack([_f32(d, off+4*n*k, n) for k in range(3)], 1)
        if t == 0x1A: return np.frombuffer(d, np.uint8, 3*n, off).reshape(3, n).T / 255.0
        if t == 0x12: return _u32(d, off, n).astype(np.int64)
        if t == 0x13: return np.cumsum(_i32(d, off, n))
        if t == 0x10:
            R = np.zeros((n, 3, 3))
            for i in range(n):
                b = d[off]; off += 1
                if b == 0: R[i] = np.frombuffer(d, '<f4', 9, off).reshape(3, 3); off += 36
                else: R[i] = _basic(b)
            P = np.stack([_f32(d, off+4*n*k, n) for k in range(3)], 1)
            return R, P
        if t == 0x1C: return [self.shared[i] for i in _u32(d, off, n).tolist()]
        if t == 0x15:
            out = []
            for _ in range(n):
                k, = struct.unpack_from('<I', d, off); off += 4
                out.append(np.frombuffer(d, '<f4', 3*k, off).reshape(k, 3)); off += 12*k
            return out
        if t == 0x22: # Content: where each comes from (0 nothing, 1 an address, 2 an object), then the addresses of those that have one
            kind = _i32(d, off, n); off += 4*n; k, = struct.unpack_from('<I', d, off); off += 4; uri = []
            for _ in range(k):
                s, off = _str(d, off); uri.append(s.decode('utf-8', 'replace'))
            it = iter(uri); return [next(it) if v == 1 else '' for v in kind]
        if t == 0x17: return np.frombuffer(d, '<f4', 2*n, off).reshape(n, 2)
        return None

    def prop(self, cn, pn):
        v = self.arr(cn, pn)
        return {} if v is None else dict(zip(self.refs[cn].tolist(), v))

    def path(self, r, depth=99):
        out = []
        while r in self.name: out.append(self.name[r]); r = self.parent.get(r, -1)
        out.reverse()
        return '.'.join(out[:depth])
