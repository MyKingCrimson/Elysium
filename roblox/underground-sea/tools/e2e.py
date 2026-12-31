import bpy,json,glob,math,re,numpy as np,io,contextlib,sys
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
MESH={}
for f in glob.glob('import/Below_*.glb')+glob.glob('/tmp/pk2/import/Below_*.glb')+glob.glob('/tmp/pk3/import/Below_*.glb'):
    if 'Surfaces' in f: continue
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    with contextlib.redirect_stdout(io.StringIO()): bpy.ops.import_scene.gltf(filepath=f)
    for o in bpy.data.objects:
        if o.type!='MESH' or re.match('Mark[OXY]__',o.name): continue
        me=o.data; me.calc_loop_triangles(); P=np.array([(o.matrix_world@v.co)[:] for v in me.vertices]); MESH[o.name]=(np.stack([P[:,0],P[:,2],-P[:,1]],1),np.array([t.vertices[:] for t in me.loop_triangles]))
T={}
for f in ('res_files_0','res_files_1','res_props'): T.update(json.load(open(f+'.json')))
[T.update(json.load(open(f'/tmp/pk2/res_files_{i}.json'))) for i in(0,1)]
T.update(json.load(open('/tmp/pk3/res.json')))
bad=[(n,len(MESH[n][1]),t['tris'],np.abs(np.ptp(MESH[n][0],axis=0)-t['size']).max()) for n,t in T.items() if len(MESH[n][1])!=t['tris'] or np.abs(np.ptp(MESH[n][0],axis=0)-t['size']).max()>.01]; print('files against table: wrong',len(bad),bad[:5])
S={}
for l in open('mock.out'):
    if l.startswith('P '):
        w=l.split(); S.setdefault(w[1],[]).append((w[2],int(w[3]),np.array(list(map(float,w[4:])))))
W=json.load(open('ways.json')); info={'Below_'+w[0]:w for w in W}
for isle,L in S.items():
    V=[];F=[];n=0;tr=0;names=[]
    allV=0
    for nm,hit,a in L:
        if nm in('SeaFloor','FarWater','Fire','Root'): continue
        P,t=MESH[nm]; c=np.array(T[nm]['centre']); k=a[3:6].max()/max(T[nm]['size']); q=((P-c)*k)@a[6:15].reshape(3,3).T+a[:3]; tr+=len(t)
        allV+=len(P)
        if hit: V.append(q);F.append(t+n);n+=len(q);names+= [nm]*len(t)
    V=np.concatenate(V);F=np.concatenate(F); bv=BVHTree.FromPolygons(V.tolist(),F.tolist())
    print(isle,len(L),'parts',tr,'triangles; solid',len(F),'low',V.min(0).round(),'high',V.max(0).round())
    np.savez(f'/tmp/pk/solid_{isle}.npz',V=V,F=F)
    for way,pts in info[isle][5].items():
        st=hol=off=shut=0;worst=0;tx=[]; pts=[np.array(p) for p in pts]
        for A,B in zip(pts,pts[1:]):
            m=max(1,math.ceil(np.linalg.norm(B-A)/4)); d=(B-A); fl=np.array([d[0],0,d[2]]); fl/=max(np.linalg.norm(fl),1e-6); side=np.array([-fl[2],0,fl[0]])
            for i in range(m):
                a=A+d*i/m; b=A+d*(i+1)/m; st+=1
                h=bv.ray_cast(Vector(b+[0,4,0]),Vector((0,-1,0)),14)
                if h[0] is None: hol+=1; tx.append(('hole',*b.round()))
                else:
                    dy=h[0][1]-b[1]
                    if abs(dy)>abs(worst): worst=dy
                    if abs(dy)>2.5: off+=1; tx.append((names[h[2]],round(dy,1),*b.round()))
                for hgt in(3.2,5.2):
                    for s in(-1,0,1):
                        r=bv.ray_cast(Vector(a+[0,hgt,0]+side*s),Vector((b-a)/np.linalg.norm(b-a)),float(np.linalg.norm(b-a)))
                        if r[0] is not None: shut+=1; tx.append(('shut',names[r[2]],*a.round())); break
                    else: continue
                    break
        print('  ',way,st,'steps; holes',hol,'off',off,'worst',round(worst,1),'shut',shut,tx[:4])
