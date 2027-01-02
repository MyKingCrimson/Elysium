import json,os;from pic import *;import bpy
D='/mnt/project-files/world-surfaces/woods-v2/elven-shapes/far/';os.makedirs(D,exist_ok=True)
O=pickle.load(open('out.pkl','rb'))
for o in list(bpy.data.objects):bpy.data.objects.remove(o)
L=[];plain={}
def emit(n,k,m,shape,level):
    me=mesh(n,k,m);me.materials.clear();plain.setdefault(k,bpy.data.materials.new('P_'+k));me.materials.append(plain[k]);o=bpy.data.objects.new(n,me);bpy.context.scene.collection.objects.link(o);L.append(dict(name=n,shape=shape,surface=k,level=level,triangles=len(m['F']),size=[round(float(q),2) for q in np.ptp(m['V'],0)],middle=[round(float(q),3) for q in (m['V'].max(0)+m['V'].min(0))/2]))
far=('FlowerVine','PondRim','BigCap')
sh={}
for s,q in O.items():
    for l,t in(('mid','Mid'),('far','Far')):
        for k,m in q[l].items():emit(f'{s}_{k}_{t}',k,m,s,t)
    T=lambda l:sum(len(m['F']) for m in q[l].values());d=[60,120] if s.startswith(far) else [40,85];sh[s]=dict(near=T('near'),mid=T('mid'),far=T('far'),change=d)
bpy.ops.object.select_all(action='DESELECT');[o.select_set(True) for o in bpy.data.objects]
bpy.ops.export_scene.fbx(filepath=D+'elven-shapes-far-v1.fbx',use_selection=True,path_mode='STRIP',embed_textures=False,axis_forward='-Z',axis_up='Y',apply_scale_options='FBX_SCALE_ALL',mesh_smooth_type='OFF',add_leaf_bones=False,bake_anim=False)
bpy.ops.export_scene.gltf(filepath=D+'elven-shapes-far-v1.glb',use_selection=True,export_format='GLB')
json.dump(dict(shapes=sh,parts=L),open(D+'list.json','w'),indent=0);print('parts',len(L),'tris',sum(q['triangles'] for q in L))
# come back: both files read in again, mine against the near file
R={}
for f in('/tmp/ef/elven-shapes-v1.fbx',D+'elven-shapes-far-v1.fbx'):
    for o in list(bpy.data.objects):bpy.data.objects.remove(o)
    n0=len(bpy.data.images);bpy.ops.import_scene.fbx(filepath=f);print(f[-24:],'images',len(bpy.data.images)-n0)
    for o in bpy.data.objects:V=np.array([(o.matrix_world@v.co)[:] for v in o.data.vertices]);R[o.name]=(V.min(0),V.max(0),o.scale[:],o.rotation_euler[:],o.data.uv_layers[0].data[0].uv[:])
for n in('StarFlower1_Paint','PaleCap2_Glow','Tail1_Paint','MossCushion1_f_moss_sv','PondRim_stone'):
    for t in('','_Mid','_Far'):r=R[n+t];print(n+t,np.round(r[0],2),np.round(r[1],2),np.round(r[2],3),np.round(r[3],2))
d=json.load(open(D+'list.json'));d['near_middle']={k:[round(float(q),3) for q in (m['V'].max(0)+m['V'].min(0))/2] for k,m in load('/tmp/ef/elven-shapes-v1.glb').items()};json.dump(d,open(D+'list.json','w'),indent=0)
