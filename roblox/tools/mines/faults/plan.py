"""seen against solid of one piece from above.  plan.py Site Piece ylow yhigh [step]"""
import sys,pickle,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc','/tmp']
import shapes; from glb import load; from scipy.spatial import ConvexHull
s,nm,lo,hi=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4]); st=float(sys.argv[5]) if len(sys.argv)>5 else 2
d=pickle.load(open('/tmp/sc/mines.pkl','rb')); ref=np.array(d['ref']); o=np.linalg.inv(d['extra']['origins'][s])
i=[i for i in np.nonzero(ref>=10**8)[0] if d['name'][int(ref[i])]==nm and d['name'][d['parent'][int(ref[i])]]=='MINE '+s][0]
hs,tr=shapes.read(d['plist'][d['pcd'][i]]); O=load('/mnt/project-files/mines/studio-turn-joins/MineOpenings.glb'); G=load(f'/mnt/project-files/mines/studio-turn-31dec/{s}.glb'); P,F=O.get(f'{s}__{nm}',G.get(nm)); f=d['size'][i]/np.maximum(d['isz'][i],1e-6)
M=np.eye(4); M[:3,:3]=d['R'][i]; M[:3,3]=d['P'][i]; M=o@M; T=lambda v:v@M[:3,:3].T+M[:3,3]
c=(P.min(0)+P.max(0))/2; A=(P-c).copy(); A[:,[0,2]]*=-1; A=T(A*f)[F]; B=T(np.asarray(tr).reshape(-1,3)*f).reshape(-1,3,3) if tr is not None and len(tr) else np.zeros((0,3,3)); H=[T(h*f) for h in hs]
def cover(T_,X,Z,out,bit):
    for t in T_:
        if t[:,1].max()<lo or t[:,1].min()>hi: continue
        a,b,e=t; den=(b[2]-e[2])*(a[0]-e[0])+(e[0]-b[0])*(a[2]-e[2])
        if abs(den)<1e-6: continue
        u=((b[2]-e[2])*(X-e[0])+(e[0]-b[0])*(Z-e[2]))/den; v=((e[2]-a[2])*(X-e[0])+(a[0]-e[0])*(Z-e[2]))/den; g=(u>=0)&(v>=0)&(u+v<=1); y=u*a[1]+v*b[1]+(1-u-v)*e[1]; out[g&(y>=lo)&(y<=hi)]|=bit
mn=A.reshape(-1,3).min(0); mx=A.reshape(-1,3).max(0); xs=np.arange(mn[0],mx[0]+st,st); zs=np.arange(mn[2],mx[2]+st*2,st*2); X,Z=np.meshgrid(xs,zs); R=np.zeros(X.shape,int); cover(A,X,Z,R,1); cover(B,X,Z,R,2)
for h in H:
    try: q=ConvexHull(h)
    except Exception:
        try: q=ConvexHull(h+np.random.default_rng(0).normal(0,1e-3,h.shape))
        except Exception: continue
    cover(h[q.simplices],X,Z,R,4)
print(s,nm,'x from',round(mn[0]),'z rows step',st*2,'; . nothing, s seen only, H solid only, # both')
for z,r in zip(zs,R): print('%5d '%z+''.join('.' if v==0 else 's' if v==1 else '#' if v&1 else 'H' if v&4 else 't' for v in r))
