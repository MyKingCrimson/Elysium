"""What shines on a game mesh, cut out along the edge of its light mask and lifted off the skin: python3 glowmesh.py body.npz out.npz triangles [level lift cuts]
Light masks show nothing in our place, so the light is a thin mesh of its own that the game can brighten and dim."""
import sys,numpy as np,fast_simplification as fs
from PIL import Image
from scipy.spatial import cKDTree
src,out,count=sys.argv[1],sys.argv[2],int(sys.argv[3]);LV,LIFT,K=[float(x) for x in (sys.argv[4:7] or (75,.35,3))];K=int(K)
z=np.load(src,allow_pickle=True);m=np.array(Image.open(src[:-4]+'_g.png').convert('L').transpose(Image.FLIP_TOP_BOTTOM)).astype(float);S=len(m);nb=len(z['bones'])
def lit(uv):
    x=np.clip(uv*S-.5,0,S-1.001);a=x.astype(int);f=x-a;g=lambda i,k:m[a[:,1]+k,a[:,0]+i];return (g(0,0)*(1-f[:,0])+g(1,0)*f[:,0])*(1-f[:,1])+(g(0,1)*(1-f[:,0])+g(1,1)*f[:,0])*f[:,1]
sm=[((i,j),(i+1,j),(i,j+1)) for i in range(K) for j in range(K-i)]+[((i+1,j),(i+1,j+1),(i,j+1)) for i in range(K) for j in range(K-i-1)];B=np.array([[(1-(a+b)/K,a/K,b/K) for a,b in s] for s in sm])
F=z['f'];T=[]
for t,f in enumerate(F):
    L=lit(B.reshape(-1,3)@z['uv'][f]).reshape(-1,3)-LV
    for s,l in zip(B,L):
        if (l<=0).all(): continue
        r=[]
        for a in range(3):
            b=(a+1)%3
            if l[a]>0:r.append(s[a])
            if (l[a]>0)!=(l[b]>0):r.append(s[a]+(s[b]-s[a])*l[a]/(l[a]-l[b]))
        T+=[(t,r[0],r[i],r[i+1]) for i in range(1,len(r)-1)]
t=np.array([q[0] for q in T]);s=np.array([q[1:] for q in T]);at=lambda A:np.einsum('tcs,tsd->tcd',s,A[F[t]]).reshape(-1,A.shape[-1])
n=at(z['n']);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9);p=at(z['v'])+n*LIFT;W=np.zeros((len(z['v']),nb));[np.add.at(W,(np.arange(len(W)),z['j'][:,c]),z['w'][:,c]) for c in range(4)]
q,inv=np.unique(np.round(p,2),axis=0,return_inverse=True);f=inv.reshape(-1,3);f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])]
v,f=fs.simplify(q.astype('f4'),f.astype('i4'),target_reduction=max(0,1-count/len(f)),agg=6);k=cKDTree(z['v']).query(v,k=3);w=1/(k[0]+.05);w/=w.sum(1,keepdims=True);A=(W[k[1]]*w[...,None]).sum(1);j=np.argsort(-A,1)[:,:4];ww=np.take_along_axis(A,j,1);ww/=ww.sum(1,keepdims=True)
nn=z['n'][k[1][:,0]];print(out,len(T),'->',len(f),'triangles')
np.savez(out,v=v.astype(float),f=f,n=nn,uv=np.zeros((len(v),2)),j=j,w=ww,bones=z['bones'],parent=z['parent'],names=z['names'],glow=np.full(len(v),230.))
