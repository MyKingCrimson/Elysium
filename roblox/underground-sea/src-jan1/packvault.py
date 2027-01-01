"""python3 packvault.py : all shapes of the roof in one model file without pictures -> /tmp/f/import/Below_Vault1.fbx and tools/vault.json (run vault.py and cliffglow.py first)
Written a quarter of their size (a part may not be larger than 2048 studs), the swimming body a hundred times its unit. Colours as bytes the way they look (sRGB): the form Studio is known to read (models/races/export.py)"""
import bpy,json,os,pickle,sys,numpy as np
H=os.path.dirname(os.path.abspath(__file__))+'/../'; A=pickle.load(open('/tmp/f/vault.pkl','rb')); bpy.ops.wm.read_factory_settings(use_empty=True); rows=[]; tot=0
def obj(n,V,F,C):
    me=bpy.data.meshes.new(n); me.from_pydata(np.asarray(V,float).tolist(),[],[tuple(int(i) for i in f) for f in F]); c=np.empty(len(me.loops),np.int64); me.loops.foreach_get('vertex_index',c)
    a=me.color_attributes.new('Col','BYTE_COLOR','CORNER'); a.data.foreach_set('color_srgb',np.c_[np.clip(C,0,1)[c],np.ones(len(c))].astype('f').ravel()); me.uv_layers.new(name='UVMap'); me.shade_smooth(); o=bpy.data.objects.new(n,me); bpy.context.collection.objects.link(o)
for k,(V,F,C) in A.items():
    V,C=np.asarray(V,float),np.asarray(C,float); T=[(f[0],f[i],f[i+1]) for f in F for i in range(1,len(f)-1)]; T=np.array(T); n=np.linalg.norm(np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]),axis=1); T=T[n>(1e-7 if k.startswith('Vault_B') else 1e-3)]
    use,inv=np.unique(T,return_inverse=True); V,C,T=V[use],C[use],inv.reshape(T.shape); z=100. if k.startswith('Vault_B') else .25; assert len(T)<20000
    lo,hi=V.min(0),V.max(0); c=(lo+hi)/2; s=hi-lo; rows.append([k,z,*[round(float(x),5) for x in(c[0],c[2],-c[1],s[0],s[2],s[1])]]); tot+=len(T); obj(k,V*z,T,C)
q=np.array([(x,y,z) for x in(-1,1) for y in(-1,1) for z in(-1,1)],float); B=[(0,1,3),(0,3,2),(4,6,7),(4,7,5),(0,4,5),(0,5,1),(2,3,7),(2,7,6),(0,2,6),(0,6,4),(1,5,7),(1,7,3)]
for n,p in(('O',(0,0,0)),('X',(40,0,0)),('Y',(0,40,0))): obj(f'Mark{n}__Below_Vault1',q+p,B,np.ones((8,3)))
os.makedirs('/tmp/f/import',exist_ok=True); f='/tmp/f/import/Below_Vault1.fbx'; bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.fbx(filepath=f,use_selection=True,mesh_smooth_type='FACE',bake_space_transform=True,add_leaf_bones=False,colors_type='SRGB',global_scale=.01)
json.dump(rows,open(H+'tools/vault.json','w')); print(len(rows),'shapes',tot,'triangles',round(os.path.getsize(f)/1e6,2),'MB, largest',max(max(r[5:])*.25 for r in rows if r[1]<1),'full',max(max(r[5:]) for r in rows if r[1]<1))
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f); o=bpy.data.objects['VaultA_P01']; d=o.data.color_attributes[0]; print('read back',len(bpy.data.objects),[round(x,3) for x in o.dimensions],rows[0][5:],'colours',d.data_type,round(max(max(x.color_srgb[:3]) for x in d.data),3),round(float(A['VaultA_P01'][2].max()),3))
