"""pieces whose solid shape closes holes that are seen: their seen floor as thin wedges -> wedges.json {site:{piece:[[sx,sy,sz, 12 numbers of a CFrame]]}} in mine studs"""
import bpy,bmesh,sys,pickle,json,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc','/tmp']
from glb import load
d=pickle.load(open('/tmp/sc/mines.pkl','rb')); ref=np.array(d['ref']); O=load('/mnt/project-files/mines/studio-turn-joins/MineOpenings.glb'); out={}; TR={}
T_=.5
def tri(a,b,c):
    "two right wedges, top face = the triangle, T_ thick below it"
    e=[(b,c,a),(c,a,b),(a,b,c)]; p,q,r=max(e,key=lambda t:np.linalg.norm(t[1]-t[0])); L=np.linalg.norm(q-p); u=(q-p)/L; s=(r-p)@u; f=p+u*s; h=np.linalg.norm(r-f)
    if h<.15: return []
    v=(r-f)/h; n=np.cross(u,v); n=n if n[1]>0 else -n; W=[]
    # a WedgePart: full height at +z, falls to nothing at -z; its slope looks up and back.  X is the thickness here, so the triangle lies in the y-z plane
    for base,l,dr in((f,s,-u),(f,L-s,u)):
        if l<.1: continue
        y=v; z=-dr; x=np.cross(y,z); cen=base+dr*l/2+v*h/2-n*(T_/2); W.append([T_,h,l,*cen,*x,*y,*z])
    return W
for s,nm in [a.split(':') for a in sys.argv[1:]]:
    i=[i for i in np.nonzero(ref>=10**8)[0] if d['name'][int(ref[i])]==nm and d['name'][d['parent'][int(ref[i])]]=='MINE '+s][0]
    G=load(f'/mnt/project-files/mines/studio-turn-31dec/{s}.glb'); P,F=O.get(f'{s}__{nm}',G.get(nm)); f=d['size'][i]/np.maximum(d['isz'][i],1e-6); o=np.linalg.inv(d['extra']['origins'][s]); M=np.eye(4); M[:3,:3]=d['R'][i]; M[:3,3]=d['P'][i]; M=o@M
    c=(P.min(0)+P.max(0))/2; A=(P-c).copy(); A[:,[0,2]]*=-1; A=(A*f)@M[:3,:3].T+M[:3,3]
    bm=bmesh.new(); vs=[bm.verts.new(p) for p in A]
    for t in F:
        try: bm.faces.new([vs[k] for k in t])
        except ValueError: pass
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.02); n0=len(bm.faces)
    bm.normal_update(); drop=[q for q in bm.faces if abs(q.normal.y)<.25]; bmesh.ops.delete(bm,geom=drop,context='FACES_ONLY')
    me=bpy.data.meshes.new('m'); bm.to_mesh(me); ob=bpy.data.objects.new('m',me); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active=ob
    want=dict(Turf_93=420,Floor_34=90,Floor_35=90,Floor_04=170,Floor_03=190).get(nm,1e9)
    if want<1e9: k2=ob.modifiers.new('e','DECIMATE'); k2.ratio=want/len(bm.faces); k2.use_collapse_triangulate=True
    else: k=ob.modifiers.new('d','DECIMATE'); k.decimate_type='DISSOLVE'; k.angle_limit=np.radians(2)
    ob.modifiers.new('t','TRIANGULATE'); ev=ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); m=ev.to_mesh(); V=np.array([v.co[:] for v in m.vertices]); Q=[tuple(p.vertices) for p in m.polygons]
    from scipy.spatial import cKDTree
    C=V[np.array(Q)]; b=np.random.default_rng(0).dirichlet((1,1,1),(len(C),12)); far=cKDTree(np.concatenate([(A[F][None]*x[:,None,None,None]).sum(2) if 0 else np.einsum('j,ijk->ik',x,A[F]) for x in np.random.default_rng(1).dirichlet((1,1,1),60)])).query(np.einsum('ikj,ijl->ikl',b,C).reshape(-1,3))[0]; print('   off the seen floor: mean %.2f, worst %.2f'%(far.mean(),far.max()))
    TR.setdefault(s,{})[nm]=[[round(float(x),2) for k in t for x in V[k]] for t in Q]
    W=[w for t in Q for w in tri(*V[list(t)])]; out.setdefault(s,{})[nm]=[[round(float(x),4) for x in w] for w in W]; print(s,nm,'faces',n0,'floor faces',len(bm.faces),'after',len(Q),'wedges',len(W))
json.dump(out,open('/tmp/sc/wedges.json','w'))
json.dump(TR,open('/tmp/sc/tris.json','w'))
