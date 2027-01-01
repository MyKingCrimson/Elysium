"""Columns of 4 studs over the whole land with nothing solid above y -35, closed in by land.  python3 ground_raster.py scene.pkl holes.json"""
import sys,pickle,numpy as np,json
from scipy import ndimage as N
d=pickle.load(open(sys.argv[1],'rb')); P,Z,R=d['P'],d['size'],d['R']
up=np.einsum('nij,nj->ni',np.abs(R),Z/2)
m=d['col']&(P[:,1]+up[:,1]>-35)&(P[:,1]>-500)&(P[:,1]<1500)&(Z.max(1)<30000)
S=4; X0,Z0,X1,Z1=-21000,-16000,20000,18000; w,h=(X1-X0)//S,(Z1-Z0)//S; G=np.zeros((w,h),bool); top=np.full((w,h),-999,np.float32)
W=d['cls']=='WedgePart'; idx=np.nonzero(m)[0]; print(len(idx))
for i in idx:
    a,b=int((P[i,0]-up[i,0]-X0)/S),int((P[i,0]+up[i,0]-X0)/S)+1; c,e=int((P[i,2]-up[i,2]-Z0)/S),int((P[i,2]+up[i,2]-Z0)/S)+1
    a,c=max(a,0),max(c,0)
    if a>=w or c>=h or b<=0 or e<=0: continue
    b,e=min(b,w),min(e,h)
    x=X0+(np.arange(a,b)+.5)*S-P[i,0]; z=Z0+(np.arange(c,e)+.5)*S-P[i,2]; r=R[i]; hx=Z[i]/2
    xx,zz=np.meshgrid(x,z,indexing='ij'); lo=np.full(xx.shape,-1e9); hi=np.full(xx.shape,1e9)
    pl=[(np.eye(3)[j]*sg,hx[j]+.05) for j in range(3) for sg in (1,-1)]
    if W[i]: pl[2]=(np.array([0,Z[i,2],-Z[i,1]])/np.hypot(Z[i,1],Z[i,2]),.05)
    for n_,o_ in pl:
        g=r@n_; v=o_-g[0]*xx-g[2]*zz
        if g[1]>1e-6: hi=np.minimum(hi,v/g[1])
        elif g[1]<-1e-6: lo=np.maximum(lo,v/g[1])
        else: hi=np.where(v<0,-1e9,hi)
    k=lo<=hi; G[a:b,c:e]|=k; t=top[a:b,c:e]; t[k]=np.maximum(t[k],(P[i,1]+hi)[k])
L,n=N.label(~G); sz=np.bincount(L.ravel()); ob=N.find_objects(L); out=[]
for j in range(1,n+1):
    if sz[j]<2 or sz[j]>200000: continue
    s=ob[j-1]; e=tuple(slice(max(q.start-2,0),q.stop+2) for q in s); mk=L[e]==j; ring=N.binary_dilation(mk,iterations=2)&~mk&G[e]; t=top[e][ring]
    cx,cz=N.center_of_mass(mk); out.append(((e[0].start+cx)*S+X0,(e[1].start+cz)*S+Z0,(s[0].stop-s[0].start)*S,(s[1].stop-s[1].start)*S,int(sz[j])*S*S,float(np.median(t)) if len(t) else None))
out.sort(key=lambda o:-o[4]); print(n,len(out)); json.dump([[round(v,1) if v is not None else None for v in o] for o in out],open(sys.argv[2],'w'))
for o in out[:45]: print([round(v) if v is not None else None for v in o])
