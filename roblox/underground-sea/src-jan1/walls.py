"""lights that live on the harbour's cliff: high up thick, lower down fewer, in colonies. -> BelowWalls rows x,y,z (studs from the harbour's origin), size*10"""
import bpy,json,numpy as np,math
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath='/tmp/r2/import/Below_Winch1.glb'); T=[];N=[]
for o in bpy.data.objects:
    if o.type!='MESH' or not o.name.startswith('NewBasalt') or 'Back' in o.name: continue
    m=o.data; m.calc_loop_triangles(); v=np.array([o.matrix_world@x.co for x in m.vertices]); t=v[np.array([x.vertices[:] for x in m.loop_triangles])]; T.append(t)
T=np.concatenate(T); n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=np.linalg.norm(n,axis=1)/2; n/=np.maximum(a*2,1e-9)[:,None]; r=np.random.default_rng(7)
c=T.mean(1); eye=np.array([0,-330,60.]); to=eye-c; face=(n*to).sum(1)/np.linalg.norm(to,axis=1)
k=r.choice(len(T),60000,p=a/a.sum()); u=r.random((len(k),2)); f=u.sum(1)>1; u[f]=1-u[f]; P=T[k,0]+(T[k,1]-T[k,0])*u[:,:1]+(T[k,2]-T[k,0])*u[:,1:]+n[k]*.5
s=np.sin; x,y,z=P.T; col=s(x/31+2*s(z/47))*s(z/29+1.3*s(x/53)); band=1-np.clip(abs(s(z/95+.9*s(x/88)+x/210))/.55,0,1)
w=np.clip((z-90)/230,0,1)**1.2*(.05+1.2*np.clip(col-.25,0,1)+.9*band); ok=(face[k]>.1)&(r.random(len(k))<w*.8)
import mathutils; from mathutils.bvhtree import BVHTree
V=T.reshape(-1,3); B=BVHTree.FromPolygons([tuple(q) for q in V],[(3*i,3*i+1,3*i+2) for i in range(len(T))]); out=[]
for i in np.where(ok)[0]:                                        # seen from the bay, from at least one of three places
    p=mathutils.Vector(P[i]); 
    if any(B.ray_cast(p,(mathutils.Vector(e)-p).normalized(),(mathutils.Vector(e)-p).length)[0] is None for e in((0,-330,10),(-120,-120,8),(150,-180,8))): out.append([round(float(q)) for q in P[i]]+[round(10*(1.2+2.3*r.random()**4))])
r.shuffle(out); out=out[:1300]; print(len(out)); json.dump(out,open('/tmp/r2/walls.json','w'))
import os; W=os.path.dirname(os.path.abspath(__file__))+'/../BelowWalls.lua'; head=open(W).read().split('return {')[0]   # the head stays, the rows are new
rows=[', '.join(f'{x}, {z}, {-y}, {s}' for x,y,z,s in out[i:i+12]) for i in range(0,len(out),12)]
open(W,'w').write(head+'return {\n\t{ name = "RopeHarbour", x = -12400, y = -3000, z = -2400, reach = 2600, rows = {\n\t\t'+',\n\t\t'.join(rows)+',\n\t} },\n}\n')
