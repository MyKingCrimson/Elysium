"""Bakes the coast's rough shape (SeaCoastData.lua) from grid.npz: ground corners every 40 studs, buildings as blocks on 20."""
import numpy as np, sys
from scipy import ndimage as nd
from scipy.cluster.vq import kmeans2, vq
g=np.load('/root/w/coast/grid.npz'); h1,h2,k1,k2=[g[k] for k in('h1','h2','k1','k2')]
C=8;X0,Z0=-18400,-15000;NZ,NX=h1.shape
white=(k2.min(-1)>225); k2=k2.copy(); k2[white]=(98,93,88)     # meshes carry their colour in a picture
white=(k1.min(-1)>225); k1=k1.copy(); k1[white]=(98,93,88)
land=h1>2
lab,n=nd.label(~nd.binary_dilation(land,iterations=1)); sz=np.bincount(lab.ravel()); sz[0]=0; sea=np.isin(lab,np.nonzero(sz>20000)[0]); print('waters',(sz>20000).sum())
d=nd.distance_transform_edt(~sea)*C
V=40//C
h1f=np.where(h1<-900,-60,h1); low=nd.percentile_filter(h1f[::1,::1],30,size=5)[::V,::V]  # a corner lies a little under the land round it
nz,nx=low.shape
near=d[::V,::V]<=620
T=16
col=nd.uniform_filter(k1.astype(np.float32),size=(5,5,1)); cnt=nd.uniform_filter((h1>-900).astype(np.float32),5); col=(col/np.maximum(cnt,.04)[...,None]).clip(0,255)[::V,::V]
# blocks on 20
top=np.where(h2>np.where(h1<-900,-60,h1)+7,h2,-999); m=top>-900
def pool(a,f): # 20 studs: half a corner's step, from a grid of 4
    a=np.repeat(np.repeat(a.astype(np.float32),2,0),2,1); n,k=a.shape[0]//5,a.shape[1]//5
    return f(a[:n*5,:k*5].reshape(n,5,k,5),axis=(1,3))
share=pool(m.astype(float),np.mean); mean=pool(np.where(m,top,0),np.sum)/np.maximum(pool(m.astype(float),np.sum),1)
kc=np.stack([pool(np.where(m,k2[...,i],0).astype(float),np.sum) for i in range(3)],-1)/np.maximum(pool(m.astype(float),np.sum),1)[...,None]
B=(share>=.5)&(pool(d,np.min)<=620); print('block cells',B.sum())
tiles={}
need=near&(low>-20)
for tz in range(0,nz-1,T):
    for tx in range(0,nx-1,T):
        if (need[tz:tz+T+1,tx:tx+T+1]&(low[tz:tz+T+1,tx:tx+T+1]>2)).sum()>=3 or B[tz*2:tz*2+32,tx*2:tx*2+32].any(): tiles[(tx//T,tz//T)]=[]
rng=np.random.default_rng(1)
cs=np.concatenate([col[need],kc[B]]); pal,_=kmeans2(cs[rng.choice(len(cs),min(40000,len(cs)),False)],64,seed=3,minit='++',iter=25)
pal=np.nan_to_num(pal)
ci=vq(col.reshape(-1,3),pal)[0].reshape(nz,nx); bi=vq(kc.reshape(-1,3),pal)[0].reshape(B.shape)
A='0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_'
OFF=64
def two(v): v=int(np.clip(round((v+OFF)*2),0,4095)); return A[v>>6]+A[v&63]     # half studs, -64 to 1983
out=[];nb=0;nv=0
for (tx,tz) in sorted(tiles):
    s=[]
    for z in range(tz*T,tz*T+T+1):
        for x in range(tx*T,tx*T+T+1):
            ok=z<nz and x<nx and need[z,x]
            s.append((two(low[z,x]-2)+A[ci[z,x]]) if ok else ('00'+A[0] if not(z<nz and x<nx) or low[z,x]<=-20 else '__'+A[0]))
    b=[]; used=np.zeros((32,32),bool); M=B[tz*32:tz*32+32,tx*32:tx*32+32]; H=mean[tz*32:tz*32+32,tx*32:tx*32+32]; KI=bi[tz*32:tz*32+32,tx*32:tx*32+32]
    for z in range(M.shape[0]):
        for x in range(M.shape[1]):
            if not M[z,x] or used[z,x]: continue
            def ok(a,c): return M[a,c] and not used[a,c] and abs(H[a,c]-H[z,x])<9
            w=1
            while x+w<M.shape[1] and w<6 and ok(z,x+w): w+=1
            e=1
            while z+e<M.shape[0] and e<6 and all(ok(z+e,x+q) for q in range(w)): e+=1
            used[z:z+e,x:x+w]=True
            b.append(A[x]+A[z]+A[w]+A[e]+two(H[z:z+e,x:x+w].mean()-1)+A[KI[z,x]])
    nb+=len(b); nv+=len(s)
    out.append((tx,tz,''.join(s),''.join(b)))
size=sum(len(o[2])+len(o[3]) for o in out); print('tiles',len(out),'corners',nv,'blocks',nb,'chars',size)
np.savez('/root/w/coast/tiles.npz',t=np.array([(o[0],o[1]) for o in out]))
dst=sys.argv[1]
# run lengths: the same triple again and again (sea, inland) is written once with a count
def pack(s):
    o=[];i=0
    while i<len(s):
        t=s[i:i+3];n=1
        while i+3*n<len(s) and s[i+3*n:i+3*n+3]==t and n<64:n+=1
        if n>=3:o.append('!'+A[n-1]+t)
        else:o.append(t*n)
        i+=3*n
    return ''.join(o)
rows=[f'\t\t{{ {a}, {b}, "{pack(s)}", "{k}" }},\n' for a,b,s,k in out]
head=('--!strict\n-- Purpose: the coast\'s rough shape, part %d of 3, baked by tools/coast from the map: ground corners every 40 studs, buildings as blocks on 20. Only data.\n'
 '-- Dependencies: none. Public: X0, Z0, Cell, Side, Offset, Alphabet, Palette, Tiles { x, z, corners, blocks }; read by SeaCoast.\n\nreturn {\n'
 f'\tX0 = {X0}, Z0 = {Z0}, Cell = {C*V}, Side = {T}, Offset = {OFF}, Alphabet = "{A}",\n\tPalette = "{"".join("%02x%02x%02x"%tuple(int(v) for v in q.round()) for q in pal)}",\n\tTiles = {{\n')
full=sum(map(len,rows)); part=[[],[],[]]; run=0
for r in rows: part[min(2,run*3//full)].append(r); run+=len(r)
for i,q in enumerate(part): txt=head%(i+1)+''.join(q)+'\t},\n}\n'; open(f'{dst}{i+1}.lua','w').write(txt); print(i+1,len(txt))
