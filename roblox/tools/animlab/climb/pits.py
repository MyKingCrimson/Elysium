"""pits.py x0,x1,z0,z1 : holes in Lumengard's paving (235) big enough to fall into, from the pieces world.py wrote"""
import pickle,sys,numpy as np
from scipy.spatial import ConvexHull
from scipy import ndimage as N
W,p=pickle.load(open('/tmp/w/world3.pkl','rb'));x0,x1,z0,z1=map(float,sys.argv[1].split(','));G=.25
nx,nz=int((x1-x0)/G),int((z1-z0)/G);T=np.full((nx,nz),-999.)
for w in W:
    v=w[3].astype(float);lo,hi=v.min(0),v.max(0)
    if hi[0]<x0 or lo[0]>x1 or hi[2]<z0 or lo[2]>z1 or hi[1]<200 or lo[1]>420:continue
    i0,i1=max(0,int((lo[0]-x0)/G)),min(nx,int((hi[0]-x0)/G)+2);j0,j1=max(0,int((lo[2]-z0)/G)),min(nz,int((hi[2]-z0)/G)+2)
    if i1<=i0 or j1<=j0:continue
    try:q=ConvexHull(v,qhull_options='QJ').equations
    except Exception:continue
    X=x0+.113+np.arange(i0,i1)[:,None]*G;Z=z0+.113+np.arange(j0,j1)[None]*G;t=np.full((i1-i0,j1-j0),1e9);b=-t;ok=t>0
    for e in q:
        r=-(e[0]*X+e[2]*Z+e[3])
        if e[1]>1e-4:t=np.minimum(t,r/e[1])
        elif e[1]<-1e-4:b=np.maximum(b,r/e[1])
        else:ok=ok&(r>=0)
    ok&=t>=b;s=T[i0:i1,j0:j1];s[ok]=np.maximum(s[ok],t[ok])
low=T<225;D=N.distance_transform_edt(low)*G;L,n=N.label(low)
for k in range(1,n+1):
    m=L==k;A=m.sum()*G*G;r=D[m].max()
    if r<.6 or A>600:continue
    i,j=np.unravel_index(np.where(m,D,0).argmax(),D.shape);ring=N.binary_dilation(m,iterations=3)&~m
    print('pit %.0f studs2, widest %.1f, centre (%.1f, %.1f), floor %.1f, edge %.1f..%.1f'%(A,2*r,x0+i*G,z0+j*G,np.median(T[m]),T[ring].min(),T[ring].max()))
print('done',sys.argv[1],'large low areas',[round((L==k).sum()*G*G) for k in range(1,n+1) if (L==k).sum()*G*G>600])
