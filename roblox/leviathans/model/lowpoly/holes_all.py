"""every leviathan as she stands, looked at from 26 sides: which pieces show only their inside (nothing behind them) = a hole or a missing side in the game"""
import bpy,sys; sys.path[:0]=['/tmp/g','/tmp/m']; import json,numpy as np,importlib
from mathutils.bvhtree import BVHTree; from mathutils import Vector; from pose import bend
T0=dict(lotan=[8.,9.6,10.1],kishar=[8.8,11.2],shaqum=[4.2,7.,9.4],nuru=[9.4,12.6],labbu=[9.5,13.]); N=70
for who in sys.argv[1:] or T0:
    mv=importlib.import_module('move_'+who); J=json.load(open(f'out/{who}/bones.json')); tot={}
    for t in T0[who]:
        D=mv.at(t)[0]; L=getattr(mv,'PIECES',None) or [(p,None) for p in J['pieces']]; P=[];F=[];own=[];o=0
        for p,i in L:
            if i and i>1: continue
            z=np.load(f'out/{who}/{p}.npz'); q,_=bend(z,D if i is None else D[i]); P.append(q/30); F.append(z['F']+o); own+=[p]*len(z['F']); o+=len(q)
        P=np.concatenate(P);F=np.concatenate(F); T=BVHTree.FromPolygons(P.tolist(),F.tolist()); hd=[i for i,p in enumerate(own) if p in('Head','Gullet','Jaw','Mouth')]; c=P[np.unique(F[hd])].mean(0) if hd else P.mean(0); R=26
        for a in range(0,360,30):
            for b in (-25,0,30):
                f=-np.array([np.cos(np.radians(a))*np.cos(np.radians(b)),np.sin(np.radians(a))*np.cos(np.radians(b)),np.sin(np.radians(b))]); u=np.cross(f,(0,0,1)); u/=np.linalg.norm(u); v=np.cross(u,f)
                for i in np.linspace(-R,R,N):
                    for j in np.linspace(-R,R,N):
                        q=Vector(c+u*i+v*j-f*80); d=Vector(f); s=None; k=0
                        while k<14:
                            h=T.ray_cast(q,d,300)
                            if h[0] is None: break
                            k+=1
                            if h[1].dot(d)<0: s=0; break
                            s=s or own[h[2]]; q=h[0]+d*.01
                        if s: w=tot.setdefault(s,{}); w[(t,a,b)]=w.get((t,a,b),0)+1
    print(who,{p:(sum(w.values()),sorted(((n,k) for k,n in w.items()),reverse=True)[:3]) for p,w in tot.items()},flush=True)
