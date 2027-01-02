"""CSGPHS v8 (Roblox's stored collision shape) -> list of convex hull vertex arrays, in the mesh's own (InitialSize) space.
Head: 9 u32 = hulls, vertices, faces, most vertices, most faces, bytes of an extra table, connectivity bits, bytes of those, bytes of vertices; then box (6 f32), extra table, bits, vertices.
Connectivity = edgebreaker, words back to front, each from its lowest bit: C=0 (one new vertex), S=100, L=110, R=101, E=111; a hull with V vertices holds V-3 C's."""
import struct, numpy as np, zstandard
def raw(d):
    nh,V,F,mv,mf,ex,nb,bb,vb=struct.unpack_from('<9I',d)
    w=[format(x,'032b')[::-1] for x in struct.unpack_from('<%dI'%(bb//4),d,60+ex)]
    if nb%32: w[-1]=w[-1][:nb%32]
    bits=''.join(reversed(w))
    t=[];i=0
    while i<nb:
        if bits[i]=='0': t.append('C'); i+=1
        else: t.append({'100':'S','110':'L','101':'R','111':'E'}.get(bits[i:i+3],'?')); i+=3
    out=[];c=0;depth=1
    for o in reversed(t):
        if o=='C': c+=1
        elif o=='S': depth+=1
        elif o=='E':
            depth-=1
            if depth==0: out.append(c+3); c=0; depth=1

    v=np.frombuffer(d,'<f4',vb//4,60+ex+bb).reshape(-1,3)
    return nh,V,F,mv,out,v,ex
def payload(a):
    if len(a)<20: return None
    i=a.find(b'\x28\xb5\x2f\xfd'); return zstandard.ZstdDecompressor().decompressobj().decompress(a[i:])
def read(a):
    """-> ([corners of each hull], triangles (n, 3, 3) or None)"""
    d=payload(a)
    if d is None: return [],None
    nh,V,F,mv,n,v,ex=raw(d); out=[];o=0
    for q in n: out.append(v[o:o+q].astype(float)); o+=q
    tri=None
    if ex:
        u=np.frombuffer(d,'<u4',ex//4,60); k=int(u[0]); off=u[1:1+k]; i=1+k; idx=u[i:i+int(off[-1])]; i+=int(off[-1])
        k2=int(u[i]); vo=u[i+1:i+1+k2]; i+=1+k2; f=np.frombuffer(d,'<f4',int(vo[-1]),60+4*i).reshape(-1,3).astype(float)
        T=[]
        for a_ in range(k-1): T.append(f[idx[off[a_]:off[a_+1]].astype(int)+int(vo[a_])//3].reshape(-1,3,3))
        tri=np.concatenate(T) if T else None
    return out,tri
