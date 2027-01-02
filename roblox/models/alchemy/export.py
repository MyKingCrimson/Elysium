import bpy,pickle,json,numpy as np,os,shutil
from plants import ORDER,TINT,GLOW,SCALE
O=pickle.load(open('out.pkl','rb'));D=json.load(open('colours.json'));OUT='/mnt/project-files/alchemy/models-v3/';os.makedirs(OUT,exist_ok=True)
for o in list(bpy.data.objects):bpy.data.objects.remove(o)
L={};lin=lambda c:np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4);M=bpy.data.materials.new('alchemy')
for n in ORDER:
    L[n]=dict(name=D[n]['name'],parts={});V=np.concatenate([m['V'] for m in O[n]['near'].values()]);L[n]['height']=round(float(V[:,1].max()),3);L[n]['reach']=round(float(np.hypot(V[:,0],V[:,2]).max()),3)
    for k,m in {**O[n]['near'],**O[n]['far']}.items():
        nm=f'{n}_{k}';me=bpy.data.meshes.new(nm);me.from_pydata(np.c_[m['V'][:,0],-m['V'][:,2],m['V'][:,1]].tolist(),[],m['F'].tolist());li=m['F'].ravel()
        if 'U' in m:u=me.uv_layers.new(name='UV');q=m['U'][li];u.data.foreach_set('uv',np.c_[q[:,0],1-q[:,1]].ravel())
        look='picture'
        if 'C' in m:a=me.color_attributes.new('Col','BYTE_COLOR','CORNER');a.data.foreach_set('color',np.c_[lin(m['C'][li]),np.ones(len(li))].ravel());look='colours in the points, part colour white' if k=='Far' else 'shades in the points, times the part colour'
        elif k=='Heart' and n in GLOW:look='part colour, Neon'
        me.polygons.foreach_set('use_smooth',[True]*len(m['F']));q=m['N'];me.normals_split_custom_set_from_vertices(np.c_[q[:,0],-q[:,2],q[:,1]].tolist());me.materials.append(M);o=bpy.data.objects.new(nm,me);bpy.context.scene.collection.objects.link(o)
        lo,hi=m['V'][np.unique(li)].min(0),m['V'][np.unique(li)].max(0);L[n]['parts'][k]=dict(size=(hi-lo).round(4).tolist(),offset=((hi+lo)/2).round(4).tolist(),triangles=len(m['F']),look=look)
f=OUT+'alchemy_plants_v3.fbx'
bpy.ops.export_scene.fbx(filepath=f,path_mode='STRIP',embed_textures=False,axis_forward='-Z',axis_up='Y',apply_scale_options='FBX_SCALE_ALL',mesh_smooth_type='OFF',add_leaf_bones=False,bake_anim=False)
json.dump(L,open(OUT+'sizes.json','w'),indent=1);shutil.copy('alchemy-atlas.png',OUT)
# read back
for o in list(bpy.data.objects):bpy.data.objects.remove(o)
bpy.ops.import_scene.fbx(filepath=f);bad=0;c=0
for o in bpy.data.objects:
    n,k=o.name.rsplit('_',1);p=L[n]['parts'][k];W=np.array([o.matrix_world@v.co for v in o.data.vertices]);W=np.c_[W[:,0],W[:,2],-W[:,1]];u=np.unique([v for q in o.data.polygons for v in q.vertices]);W=W[u];c+=1
    ok=np.allclose(np.ptp(W,0),p['size'],atol=2e-3) and np.allclose((W.max(0)+W.min(0))/2,p['offset'],atol=2e-3) and len(o.data.polygons)==p['triangles'] and bool(o.data.color_attributes)==('points' in p['look']);N=np.array([x.vector[:] for x in o.data.corner_normals]).reshape(-1,3,3).sum(1);g=np.array([q.normal[:] for q in o.data.polygons]);w=(np.einsum('ij,ij->i',N,g)<0).sum();bad+=(not ok) or w>0
    if not ok or w:print('CHECK',o.name,ok,w)
print(c,'parts read back,',bad,'wrong;',sum(p['triangles'] for n in L for k,p in L[n]['parts'].items() if k!='Far'),'near,',sum(L[n]['parts']['Far']['triangles'] for n in L),'far')
