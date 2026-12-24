"""One leviathan as a posed picture model for other threads. python3 export_glb.py lotan bones.json out.glb triangles : skins the body into the pose bones.js wrote, thins it, writes a GLB with colours per point."""
import sys,json,struct,numpy as np, fast_simplification as fs
from scipy.spatial import cKDTree
name,pose,out,tris=sys.argv[1],sys.argv[2],sys.argv[3],int(sys.argv[4]); j=json.load(open(f'/tmp/L/out/{name}.json')); n=j['n']; b=open(f'/tmp/L/out/{name}.bin','rb').read(); o=0
def get(t,s):
    global o; a=np.frombuffer(b,t,n*s,o).reshape(n,s); o+=a.nbytes; return a
P=get('<f4',3).astype(float); get('i1',4); C=get('u1',4); J=get('u1',4); W=get('u1',4)/255.
if pose!='-':
    B=[x for x in json.load(open(pose)) if x['name']==name][0]; M=np.array(B['D']).reshape(-1,4,4)@np.array(B['obj']).reshape(4,4); H=np.c_[P,np.ones(n)]; Q=np.zeros((n,3))
    for k in range(4): Q+=W[:,k:k+1]*np.einsum('ni,nij->nj',H,M[J[:,k]])[:,:3]
    P=Q; P[:,[0,2]]-=(P.max(0)+P.min(0))[[0,2]]/2
key,inv=np.unique(np.round(P*20).astype(np.int64),axis=0,return_inverse=True); V=key/20.; F=inv.reshape(-1,3); F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
col=np.zeros((len(V),4)); np.add.at(col,inv.ravel(),C.astype(float)); col/=np.bincount(inv.ravel())[:,None]
v,f=fs.simplify(V.astype('f4'),F.astype('i4'),target_reduction=max(0,1-tris/len(F))); c=col[cKDTree(V).query(v)[1]]
lin=np.c_[(c[:,:3]/255)**2.2,np.ones(len(c))]; g=c[:,3]/255; nrm=np.zeros_like(v); fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); [np.add.at(nrm,f[:,i],fn) for i in range(3)]; nrm/=np.maximum(np.linalg.norm(nrm,axis=1,keepdims=True),1e-9)
parts=[v.astype('<f4').tobytes(),nrm.astype('<f4').tobytes(),lin.astype('<f4').tobytes(),g.astype('<f4').tobytes(),f.astype('<u4').tobytes()]; off=np.cumsum([0]+[len(x) for x in parts]); tgt=[34962]*4+[34963]
G=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name=name)],materials=[dict(pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=.75))],meshes=[dict(primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,COLOR_0=2,_GLOW=3),indices=4,material=0)])],buffers=[dict(byteLength=int(off[-1]))],bufferViews=[dict(buffer=0,byteOffset=int(off[i]),byteLength=len(parts[i]),target=tgt[i]) for i in range(5)],
 accessors=[dict(bufferView=0,componentType=5126,count=len(v),type='VEC3',min=v.min(0).tolist(),max=v.max(0).tolist()),dict(bufferView=1,componentType=5126,count=len(v),type='VEC3'),dict(bufferView=2,componentType=5126,count=len(v),type='VEC4'),dict(bufferView=3,componentType=5126,count=len(v),type='SCALAR'),dict(bufferView=4,componentType=5125,count=f.size,type='SCALAR')])
q=json.dumps(G).encode(); q+=b' '*(-len(q)%4); d=b''.join(parts); open(out,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(q)+len(d))+struct.pack('<I4s',len(q),b'JSON')+q+struct.pack('<I4s',len(d),b'BIN\0')+d); print(out,len(f),'triangles',np.round(v.max(0)-v.min(0)))
