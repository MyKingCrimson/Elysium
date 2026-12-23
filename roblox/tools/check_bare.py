"""How much of the bare arm or leg an armour piece leaves open, in percent of each side of the limb's block.
Rays along each side's normal, 0.6 stud deep; a sheet that faces inward does not count, because Roblox does not draw it.
Usage: PYTHONPATH=models/items:models/cloth python3 tools/check_bare.py armour_raised armour_smith (exit 1 when a side is over the limit)"""
import importlib,sys,numpy as np,plate as K
BLOCK={"Pauldron":(.5,.5,.60),"Bracer":(.5,.5,.525),"Cuisse":(.5,.5,.60),"Greave":(.5,.5,.60),"Torso":(1.,.5,.8),"Boot":(.5,.5,.15)}
FACES={"in":(0,-1),"out":(0,1),"front":(1,-1),"back":(1,1),"top":(2,1),"sole":(2,-1)}
LIMIT=12  # percent; the rim at the elbow and the knee stays open under the joint
worst=0
def tris(parts):
    out=[]
    for q in parts:
        U,V=np.meshgrid(q.us,q.vs,indexing="ij"); p=q.at(U,V); a,b,c,d=p[:-1,:-1],p[1:,:-1],p[1:,1:],p[:-1,1:]
        if q.flip: b,d=d,b
        t=np.concatenate([np.stack([a,b,c],-2).reshape(-1,3,3),np.stack([a,c,d],-2).reshape(-1,3,3)]); out.append(t)
        if q.back: out.append(t[:,::-1])
    return np.concatenate(out)
for m in sys.argv[1:]:
    M=importlib.import_module(m); rows={}
    for n,b in M.ITEMS.items():
        if n.endswith("LadyTorso"): continue  # they follow the female body, not the block
        kind=next((k for k in BLOCK if n.removesuffix("L").endswith(k)),None)
        if not kind: continue
        T=tris(K._list([b()])); h=np.array(BLOCK[kind]); res=[]
        for f,(ax,s) in FACES.items():
            if f=='sole' and kind!='Boot': continue
            o=[i for i in range(3) if i!=ax]; g=np.r_[-.985,np.linspace(-.93,.93,9),.985]; A,B=[k.ravel() for k in np.meshgrid(g*h[o[0]],g*h[o[1]])]
            P=T[:,:,o]; e1,e2=P[:,1]-P[:,0],P[:,2]-P[:,0]; det=e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0]; ok=np.abs(det)>1e-9
            q=np.stack([A,B],-1)[:,None]-P[None,:,0]; dd=np.where(ok,det,1); u=(q[...,0]*e2[:,1]-q[...,1]*e2[:,0])/dd; v=(e1[:,0]*q[...,1]-e1[:,1]*q[...,0])/dd
            dep=T[None,:,0,ax]+u*(T[:,1,ax]-T[:,0,ax])+v*(T[:,2,ax]-T[:,0,ax])
            nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])[:,ax]*s>0
            hit=(ok&nn&(u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6)&(dep*s>h[ax]+(.003 if f=='sole' else -.03))&(dep*s<h[ax]+.7)).any(1); res.append(round(100*(1-hit.mean())))
        rows.setdefault((kind,tuple(res)),[]).append(n)
    for (k,r),ns in sorted(rows.items(),key=lambda x:(x[0][0],-sum(x[0][1]))):
        if max(r) > LIMIT:
            worst += 1
            print(m, k, dict(zip(FACES, r)), len(ns), ns[0])
print("open limbs:", worst)
sys.exit(1 if worst else 0)
