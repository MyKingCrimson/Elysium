"""A saved place as arrays (PLACE = what readplace.py wrote): paths, boxes, and rays straight down through parts and wedges."""
import os
import pickle,numpy as np
P,ids,par,T=pickle.load(open(os.environ.get('PLACE', '/tmp/place.pkl'),'rb'))
par_=dict(zip(ids.tolist(),par.tolist())); NM={}; CL={}
for c,D in P.items():
    for i,n in zip(D['id'].tolist(),D.get('Name',['?']*len(D['id']))): NM[i]=n; CL[i]=c
def path(i):
    o=[]
    while i in NM: o.append(NM[i]); i=par_.get(i,-1)
    return '/'.join(o[::-1])
_c={}
def top(i,d=3):
    k=[]; j=i
    while j in NM: k.append(j); j=par_.get(j,-1)
    k=k[::-1][1:]                       # without the service
    return '/'.join(NM[q] for q in k[:d]) if k else ''
def svc(i):
    while par_.get(i,-1) in NM: i=par_[i]
    return NM[i]
C=('Part','WedgePart','MeshPart'); I=np.concatenate([P[c]['id'] for c in C]); POS=np.concatenate([P[c]['pos'] for c in C]); ROT=np.concatenate([P[c]['rot'] for c in C]).reshape(-1,3,3); SZ=np.concatenate([P[c]['size'] for c in C]); K=np.concatenate([np.full(len(P[c]['id']),j) for j,c in enumerate(C)])
COL=np.concatenate([P[c]['CanCollide'] for c in C]); TR=np.concatenate([P[c]['Transparency'] for c in C]); RGB=np.concatenate([P[c]['Color3uint8'] for c in C])
# down rays through boxes and wedges (meshes left out): returns every (top, bottom, index) over a point
def near(x,z,r,sv='Workspace'):
    m=np.where(np.hypot(POS[:,0]-x,POS[:,2]-z)<r+np.minimum(np.linalg.norm(SZ,axis=1)/2,400))[0]
    return np.array([j for j in m if svc(I[j])==sv and 'OldElysium' not in top(I[j],1)])
def hits(S,x,z):
    R=ROT[S]; o=np.stack([x-POS[S,0],-POS[S,1],z-POS[S,2]],1); lo=np.einsum('nji,nj->ni',R,o); d=R[:,1,:]; h=SZ[S]/2
    with np.errstate(divide='ignore',invalid='ignore'): a=(-h-lo)/d; b=(h-lo)/d
    t0=np.nanmax(np.minimum(a,b),1); t1=np.nanmin(np.maximum(a,b),1)
    # wedge: slope from bottom front (-z) to top back (+z): inside where y/h_y <= z/h_z
    w=K[S]==1; n=np.stack([np.zeros(len(S)),1/h[:,1],-1/h[:,2]],1); f0=(n*lo).sum(1); f1=(n*d).sum(1); 
    with np.errstate(divide='ignore',invalid='ignore'): tt=-f0/f1
    t1=np.where(w&(f1>1e-9),np.minimum(t1,tt),t1); t0=np.where(w&(f1<-1e-9),np.maximum(t0,tt),t0)
    ok=t1>t0; return [(t1[k]+0,t0[k],S[k]) for k in np.where(ok)[0]], POS
def column(S,x,z):
    H,_=hits(S,x,z); return sorted([(a,b,j) for a,b,j in H],key=lambda q:-q[0])
def rotq(x, z, q):                              # mine +x -> into the hill; q counts quarter turns of CFrame.Angles(0, q * 90, 0)
    for _ in range(q % 4): x, z = z, -x
    return x, z
