# takes a posed figure apart into its 15 limbs in the rest pose: python3 unpose.py Who... -> <Who>.bin/.json/.jpg (front -Z, feet at 0)
import sys,re,json,math,io,ast
import numpy as np, trimesh
from scipy.spatial.transform import Rotation as Rt
sys.path.insert(0,'/home/user/Elysium/roblox/models/items')
src=open('/home/user/Elysium/roblox/models/items/mannequin.py').read()
ns={}; i=src.index('BODY = {'); exec(src[i:src.index('SIDED = ')],ns); BODY=ns['BODY']
SIDED={"UpperArm","LowerArm","Hand","UpperLeg","LowerLeg","Foot"}
SIT=dict(RL=(-86,0,3),LL=(-86,0,3),RK=86,LK=86); KN=dict(R=(-84,10,8),RE=-60,L=(-52,4,0),LE=-24,HD=(-4,0,-6),UT=(4,0,0))
H=(1.,1.,1.,1.);DW=(.8,1.25,1.2,1.1);AE=(1.06,1.05,1.,1.)
P={'SeWright':(DW,KN),'SeCaller':(H,dict(R=(-46,24,0),RE=-104,L=(-46,24,0),LE=-104,HD=(-10,0,0),UT=(-3,0,0))),
'SeMender':(H,dict(**SIT,R=(-44,2,0),RE=-52,L=(-44,2,0),LE=-52,HD=(16,0,0),UT=(5,0,0))),
'BoatAesir':(AE,dict(L=(-60,16,0),LE=-24,R=(-44,16,0),RE=-44,HD=(4,0,0),UT=(6,0,0))),
'BoatWoman':((.98,1.02,1.,1.),dict(L=(-34,8,0),LE=-54,R=(-34,8,0),RE=-54,HD=(0,0,12))),
'BoatCaptain':((1.05,1.,1.02,1.),dict(R=(-88,-52,0),RE=-4,L=(-6,30,12),LE=-62,HD=(-2,7,-14),UT=(0,0,-6))),
'BayMender':((1.,1.02,1.02,1.),dict(**SIT,R=(-44,2,0),RE=-52,L=(-44,2,0),LE=-52,HD=(16,0,0),UT=(5,0,0))),
'Fisher':(H,dict(L=(-34,8,0),LE=-54,R=(-34,8,0),RE=-54,HD=(4,0,-8),RL=(-18,0,2),RK=14,LL=(12,0,2),LK=8))}
def T(a): m=np.eye(4); m[:3,3]=a; return m
def R4(r): m=np.eye(4); m[:3,:3]=r; return m
def ax(d,a): return Rt.from_euler(a,d,degrees=True).as_matrix()
def rot(at,r): return T(at)@R4(r)@T([-v for v in at])
def eul(e): e=e if isinstance(e,tuple) else (e,0,0); return ax(e[2],'z')@ax(e[1],'y')@ax(e[0],'x')
def limb(a,s): p,y,q=a; return ax(-s*y,'z')@ax(-s*q,'y')@ax(p,'x')
def bones(q,h,w):
    q=q.get;M={};M['LowerTorso']=np.eye(4);M['UpperTorso']=ut=rot((0,0,3*h),eul(q('UT',(0,0,0))));M['Head']=ut@rot((0,0,4.75*h),eul(q('HD',(0,0,0))))
    for s,k in((1,'L'),(-1,'R')):
        a=ut@rot((s*1.45*w,0,4.35*h),limb(q(k,(0,0,0)),s));f=a@rot((s*1.5*w,0,3.5*h),eul(q(k+'E',0)));M['UpperArm'+k]=a;M['LowerArm'+k]=f;M['Hand'+k]=f
        v=q(k+'L',(0,0,0));l=rot((s*.5*w,0,2.6*h),limb((v[0],-v[1],v[2]),s));kn=l@rot((s*.5*w,0,1.5*h),eul(q(k+'K',0)));M['UpperLeg'+k]=l;M['LowerLeg'+k]=M['Foot'+k]=kn
    return M
for who in sys.argv[1:]:
    (h,w,d,hd),q=P[who]; M=bones(q,h,w)
    sc=trimesh.load(f'/mnt/project-files/town-people/figures/{who}.glb',process=False); g=list(sc.geometry.values())[0]; g=g if len(sc.geometry)==1 else sc.dump(concatenate=True)
    X=np.asarray(g.vertices); X=np.c_[X[:,0],-X[:,2],X[:,1]]; N=np.asarray(g.vertex_normals); N=np.c_[N[:,0],-N[:,2],N[:,1]]; UV=np.asarray(g.visual.uv); F=np.asarray(g.faces)
    boxes={}
    for n,(s,(bx,bz)) in BODY.items():
        for k,sd in (('L',1),('R',-1)) if n in SIDED else (('',1),):
            c=np.array([sd*bx*w,0,bz*h]); e=np.array([s[0]*w,s[1]*d,s[2]*h])/2
            if n=='Head': c=np.array([0,0,4.75*h+.6*hd]); e=np.array([.75,.75,.8])*hd
            boxes[n+k]=(c,e)
    low=min((np.c_[[(b[0]+b[1]*np.array(sg)) for sg in np.ndindex(2,2,2) for sg in [tuple(2*v-1 for v in sg)]],np.ones(8)]@M[n].T)[:,2].min() for n,b in boxes.items() if n[:4] in('Foot','Lowe','Uppe'))
    X=X+[0,0,low]
    # pieces: triangles joined by position
    key=np.round(X,3); _,inv=np.unique(key,axis=0,return_inverse=True); inv=inv.ravel()
    lab=trimesh.graph.connected_component_labels(inv[F][:,[[0,1],[1,2],[2,0]]].reshape(-1,2),node_count=inv.max()+1)[inv]
    out=[];log=[]
    hm=sum((M['Hand'+k]@np.array([sd*1.5*w,0,2.3*h,1]))[:3] for k,sd in(('L',1),('R',-1)))/2+[0,-.3,0] if who in('SeMender','BayMender','BoatWoman','Fisher') else None
    for c in np.unique(lab):
        vi=np.where(lab==c)[0]; V=np.c_[X[vi],np.ones(len(vi))]; best=None
        for n,(bc,be) in boxes.items():
            r=(V@np.linalg.inv(M[n]).T)[:,:3]; o=np.maximum(np.abs(r-bc)-be,0); cost=np.sqrt((o**2).sum(1)).mean()+.02*np.linalg.norm((r.mean(0)-bc)/be)
            if n=='LowerTorso': 
                o2=np.maximum(np.abs(r-[0,0,1.9*h])-[1.05*w,.62*d,1.35*h],0); cost=min(cost,np.sqrt((o2**2).sum(1)).mean()+.12)
            if n=='Head': o2=np.maximum(np.abs(r-bc)-[1.4,1.3,1.5],0); cost=min(cost,np.sqrt((o2**2).sum(1)).mean()+.16)
            if best is None or cost<best[0]: best=(cost,n)
        fi=np.where(lab[F[:,0]]==c)[0]
        if hm is not None and best[0]>.12 and np.linalg.norm(((X[vi].max(0)+X[vi].min(0))/2-hm)*[.7,1,1])<1.15: continue # the net or the bowl held between the hands
        log.append((round(best[0],2),best[1],len(fi)))
        if best[0]<.42 or best[1]=='Head' or (best[1][:4]=='Foot' and best[0]<1.2) or (who=='BoatCaptain' and best[1][:4]=='Hand'): out.append((best[1],fi))
    J=sorted(boxes); D=[];rng=[];st=0
    for n in J:
        fi=np.concatenate([f for m,f in out if m==n] or [np.zeros(0,int)]); I=F[fi].ravel(); inv4=np.linalg.inv(M[n])
        p=(np.c_[X[I],np.ones(len(I))]@inv4.T)[:,:3]; nn=N[I]@inv4[:3,:3].T
        D.append((np.c_[-p[:,0],p[:,2],p[:,1]],np.c_[-nn[:,0],nn[:,2],nn[:,1]],UV[I])); rng.append([n,st,len(I)]); st+=len(I)
    np.concatenate([np.concatenate([x[k] for x in D]).ravel() for k in range(3)]).astype(np.float32).tofile(f'{who}.bin')
    json.dump(dict(n=st,h=h,w=w,d=d,hd=hd,parts=rng),open(f'{who}.json','w'))
    im=g.visual.material.baseColorTexture; im.convert('RGB').save(f'{who}.jpg',quality=92)
    print(who,'low',round(low,2),st//3,'of',len(F),'dropped',[l for l in log if l[0]>=.42 and l[1]!='Head'][:12],'uncertain',[l for l in log if .25<l[0]<.42][:10])
