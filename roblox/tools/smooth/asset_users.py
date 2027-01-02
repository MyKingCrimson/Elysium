"""Which objects and scripts of a saved place use these asset ids (the ones Studio says it cannot load)?
Usage: python3 asset_users.py <place.rbxl> <id> [id ...]
A "TexturePackContent" id is a pack Studio made itself out of the object's own pictures: those are fine, the pack must be made again (repack.lua)."""
import collections, re, struct, sys
import rbx

def contents(d, off, n):
    kinds = rbx._i32(d, off, n).tolist(); off += 4 * n
    count, = struct.unpack_from('<I', d, off); off += 4
    uris = []
    for _ in range(count):
        s, off = rbx._str(d, off); uris.append(s.decode('utf-8', 'replace'))
    left = iter(uris)
    return [next(left) if k == 1 else '' for k in kinds]

def main(path, ids):
    place = rbx.Place(path)
    found = collections.defaultdict(list); pictures = collections.defaultdict(dict)
    for name, d in rbx._chunks(open(path, 'rb').read()):
        if name != b'PROP': continue
        cid, = struct.unpack_from('<I', d, 0); prop, off = rbx._str(d, 4); prop = prop.decode()
        cls, refs = place.classes[cid]; refs = refs.tolist(); kind = d[off]; off += 1
        if prop.endswith('Content'):
            for r, v in zip(refs, contents(d, off, len(refs))):
                num = re.search(r'\d{5,}', v)
                if not num: continue
                if cls in ('MaterialVariant', 'SurfaceAppearance'): pictures[r][prop] = num[0]
                if num[0] in ids: found[num[0]].append((r, prop))
        elif kind == 1:
            for r in refs:
                s, off = rbx._str(d, off)
                for i in ids:
                    if i.encode() in s: found[i].append((r, prop))
    for i in ids:
        print(i, '' if found[i] else 'nobody uses it in the file (made or loaded while playing)')
        for r, prop in found[i][:12]:
            print('   ', place.cls[r], place.path(r), prop, {k: v for k, v in pictures[r].items() if k != prop})
        if len(found[i]) > 12: print('    and', len(found[i]) - 12, 'more')

if __name__ == '__main__': main(sys.argv[1], sys.argv[2:])
