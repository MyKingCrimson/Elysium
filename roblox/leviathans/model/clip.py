"""Which limb goes into which, and how deep, while a scene plays. python3 clip.py scene [body]: reads the bone pictures of bones.js, skins the body's points, and compares every limb with every other one.
A pair counts when points of one limb lie under the skin of the other by more than they do in the sculpted rest pose (joints and roots always touch)."""
import sys,json,glob,numpy as np
from scipy.spatial import cKDTree
sc,name=sys.argv[1],sys.argv[2]; j=json.load(open(f'/tmp/L/out/{name}.json')); n=j['n']; b=open(f'/tmp/L/out/{name}.bin','rb').read(); o=0
def get(t,s):
    global o; a=np.frombuffer(b,t,n*s,o).reshape(n,s); o+=a.nbytes; return a
P=get('<f4',3); N=get('i1',4)[:,:3]/127.; get('u1',4); J=get('u1',4); W=get('u1',4)/255.
rng=np.random.default_rng(1); pick=rng.permutation(n)[:min(n,260000)]; P,N,J,W=P[pick].astype(float),N[pick],J[pick],W[pick]
ch=j['chains']; names=list(ch); own=np.full(len(j['bones']),-1)
for k,(i0,m) in enumerate(ch.values()): own[i0:i0+m]=k
L=own[J[np.arange(len(J)),W.argmax(1)]]; idx=[np.flatnonzero(L==k) for k in range(len(names))]
def pose(D):
    M=np.array(D).reshape(-1,4,4); A=np.einsum('nk,nkij->nij',W,M[J]); return np.einsum('ni,nij->nj',np.c_[P,np.ones(len(P))],A)[:,:3],np.einsum('ni,nij->nj',N,A[:,:3,:3])
def deep(Q,Nn):
    T=[cKDTree(Q[i]) if len(i)>30 else None for i in idx]; out={}; lo=[Q[i].min(0) if len(i) else None for i in idx]; hi=[Q[i].max(0) if len(i) else None for i in idx]
    for a in range(len(names)):
        for c in range(len(names)):
            if a==c or T[a] is None or T[c] is None or (lo[a]>hi[c]).any() or (lo[c]>hi[a]).any(): continue
            q=idx[a]; q=q[((Q[q]>lo[c])&(Q[q]<hi[c])).all(1)]
            if not len(q): continue
            d,k=T[c].query(Q[q],4); w=idx[c][k]; h=((Q[q][:,None]-Q[w])*Nn[w]).sum(2); ins=(h<0).all(1); 
            v=np.where(ins&(-h.mean(1)>.6*d[:,0]),d[:,0],0); out[a,c]=(np.sort(v)[-5:].mean() if len(v)>5 else 0,q[v.argmax()])
    return out
R=deep(P,N); worst={}
for f in sorted(glob.glob(f'/tmp/L/t1/al/{sc}_*.json'),key=lambda f:float(f[:-5].split('_')[-1])):
    t=float(f[:-5].split('_')[-1])
    for B in json.load(open(f)):
        if B['name']!=name: continue
        Q,Nn=pose(B['D'])
        for k,(v,i) in deep(Q,Nn).items():
            e=v-R.get(k,(0,0))[0]
            if e>worst.get(k,(0,))[0]: worst[k]=(e,t,np.round(Q[i]).tolist())
        break
for k,v in sorted(worst.items(),key=lambda x:-x[1][0])[:14]:
    if v[0]>1.5: print(f'{sc:9}{names[k[0]]:9} into {names[k[1]]:9} {v[0]:6.1f} studs deeper than built, at {v[1]:.2f} s',v[2])
