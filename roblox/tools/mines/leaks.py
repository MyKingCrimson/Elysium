import sys,contextlib,io,math,os,json,pickle
sys.path.insert(0,'/home/user/Elysium/roblox/tools/mines')
import numpy as np,bpy
from mathutils import Vector as Q; from mathutils.bvhtree import BVHTree
import cuts; from cuts import DOORS,DIR,MINES,OUT
n=sys.argv[1]; site=MINES[n]['site']
def load(f):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with contextlib.redirect_stdout(io.StringIO()): bpy.ops.import_scene.gltf(filepath=f)
    P={}
    for o in bpy.data.objects:
        if o.type!='MESH': continue
        me=o.data; me.calc_loop_triangles(); W=np.array(o.matrix_world); co=np.array([v.co for v in me.vertices]); vi=np.array([t.vertices for t in me.loop_triangles]).ravel(); P[o.name]=co[vi]@W[:3,:3].T+W[:3,3]
    return P
base=load(f'{OUT}/{n}/{site}.glb'); cutp={k.split('__')[1]:v for k,v in load(f'{OUT}/join_cuts/MineOpenings.glb').items() if k.startswith(site+'__')}
SK=lambda k:k.split('_')[0] in('Rock','Floor','CoalFace','Land','OldStone','Stone','Turf','Brick')
new={**base,**cutp}
ways={}; doors=[]
for w,e in DOORS.items():
    for s,q in e.items():
        if q[0]!=n: continue
        doors.append((w,s,*q[1:])); g=load(f'{OUT}/way_{w}/'+[f for f in os.listdir(f'{OUT}/way_{w}') if f.endswith('.glb')][0]); ways[w+s]=g
json_={}
def tree(ps):
    A=np.concatenate(ps).reshape(-1,3,3); return BVHTree.FromPolygons(A.reshape(-1,3).tolist(),np.arange(len(A)*3).reshape(-1,3).tolist())
placed=[]
for w,s,x,y,z,q in doors:
    V={k:v for k,v in ways[w+s].items() if SK(k)}; d=np.array([*DIR[q],0.]); sd=np.array([-d[1],d[0],0.]); o=np.array([x,y,z],float)
    R=np.stack([d,sd,[0,0,1]],1)
    if s=='B':
        import re; t=open('/home/user/Elysium/roblox/mines/Data/'+dict(shield='ShieldPool',cistern='RedCistern',root='RootWater',needle='NeedleLake',hoist='BucketWell')[w]+'.lua').read(); P=re.findall(r'\{ ([^{}]*) \}',re.search(r'path = \{(.*?)\},?\n',t)[1]); l=[float(a) for a in P[-1].split(',')]; l=np.array([l[0],-l[2],l[1]])
        for k in V: V[k]=(V[k]-l)*[-1,-1,1]
    placed.append({k:v@R.T+o for k,v in V.items()})
T0=tree([v for k,v in base.items() if SK(k)]); T1=tree([v for k,v in new.items() if SK(k)]+[v for p in placed for v in p.values()])
def first(t,f,r):
    f=np.array(f); far=0
    while far<160:
        k=t.ray_cast(Q(f),Q(r),160-far)
        if k[0] is None: return None
        if k[1].dot(Q(r))<0: return far+k[3],k[2]
        far+=k[3]+.02; f=f+np.array(r)*(k[3]+.02)
    return None

g=np.random.default_rng(1); D=g.normal(size=(1400,3)); D/=np.linalg.norm(D,axis=1)[:,None]; out=[]
for (w,s,x,y,z,q) in doors:
    d=np.array([*DIR[q],0.]); sd=np.array([-d[1],d[0],0.]); o=np.array([x,y,z],float); M=np.stack([d,sd,[0,0,1]])
    E=[];R=[];H=[];L=[]
    for t in (6,2,-3,-6,-9,-12,-16,-22):
      for a in (0,-3,3) if t>-9 else (0,-7,7):
       for h in (3,5.5) if t>-9 else (5.5,):
        e=o+d*t+sd*a+[0,0,h]; k=T1.ray_cast(Q(e),Q((0,0,-1)),14)
        if k[0] is None or k[1].z<=0: continue
        hs=[first(T1,e,r) for r in D]; lk=np.array([v is None for v in hs])
        if lk.mean()>.15 and t<-8: continue
        # leaks that were there before do not count
        if t<=-9:
            for i in np.flatnonzero(lk):
                if first(T0,e,D[i]) is None: lk[i]=False; hs[i]=(1e9,0)
        else:
            for i in np.flatnonzero(lk):
                r=D[i]; c=r@d
                if c<-.05:
                    k=(t+9.5)/-c
                    if first(T0,e+r*k,r) is None and T0.ray_cast(Q(e+r*k),Q(-r),.01)[0] is None:
                        f=e+r*k; u=T0.ray_cast(Q(f),Q((0,0,-1)),60); v=T0.ray_cast(Q(f),Q((0,0,1)),60)
                        if u[0] is not None and u[1].z>0 and (v[0] is None or v[1].z<0): lk[i]=False; hs[i]=(1e9,0)
        # a hole only if seen past 1.0
        E.append(np.repeat(((e-o)@M.T)[None],len(D),0)); R.append(D@M.T); H.append([1e9 if v is None else v[0] for v in hs]); L.append(lk)
    E=np.concatenate(E);R=np.concatenate(R);H=np.concatenate(H);L=np.concatenate(L)
    print(f'{w}{s}: {L.sum()} new leaks of {len(L)}')
    def enter(lo,hi):
        with np.errstate(divide='ignore',invalid='ignore'): a=(lo-E)/R; b=(hi-E)/R
        n_=np.nanmax(np.minimum(a,b),1); f=np.nanmin(np.maximum(a,b),1); inside=((E>lo)&(E<hi)).all(1)
        return np.where((f>n_)&(f>0),np.maximum(n_,0),np.inf),inside.any()
    C=[]
    for a in range(-20,2,2):
        for ln in (2,5,10):
            for r in (5.6,6.2,7,8.5): 
                for sg in(-1,1):
                    for zl,zh in((-4,12),(-4,4),(4,14),(-4,1.5),(8,14)): C.append(((a,min(sg*r,sg*(r+5)),zl),(min(a+ln,3),max(sg*r,sg*(r+5)),zh)))
            for h in (-.5,-.9,-1.4,-2.2,-3.5):
                for l,rr in((-12,12),(-12,-4),(4,12),(-5,5)): C.append(((a,l,h-3),(min(a+ln,3),rr,h)))
            for h in (10.2,10.8,11.6,13,15):
                for l,rr in((-12,12),(-12,-2),(2,12),(-4,4),(-6.5,-2.5),(2.5,6.5)): C.append(((a,l,h),(min(a+ln,3),rr,h+3)))
    open_=L.copy(); pick=[]; ent=[]
    for lo,hi in C:
        e_,ins=enter(np.array(lo,float),np.array(hi,float)); bad=((e_<H-.05)&~L&(H<1e8)).sum(); ent.append(None if ins or bad>3 else (e_<1e8))
    for _ in range(10):
        sc=[0 if v is None else (v&open_).sum() for v in ent]; b=int(np.argmax(sc))
        if sc[b]<3: break
        open_&=~ent[b]; pick.append(C[b]); print('   ',C[b],sc[b])
    print('   left',open_.sum()); 
    for i in np.flatnonzero(open_)[:6]: print('      eye',E[i].round(1),'dir',R[i].round(2))
    out.append((w,s,pick))
json.dump([(w,s,[[list(map(float,a)) for a in b] for b in p]) for w,s,p in out],open(f'/tmp/back_{n}.json','w'))
