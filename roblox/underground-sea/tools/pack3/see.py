"""the hall as the script lays it, from the import files: python3 see.py ; not Roblox's light, only: is everything in its place, turned right, with the right picture"""
import bpy,json,glob,numpy as np,math,io,contextlib,sys
from mathutils import Matrix,Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
L=[l.split() for l in open('/tmp/pk/mock.out') if l.startswith('P Below_CoreHall')]; need={w[2] for w in L}; T={}
for f in ('/tmp/pk/res_files_0','/tmp/pk/res_files_1','/tmp/pk2/res_files_0','/tmp/pk2/res_files_1','/tmp/pk3/res'): T.update(json.load(open(f+'.json')))
files={T[n]['file'] for n in need if n in T}; M={}
for f in glob.glob('/tmp/pk*/import/*.glb'):
    if f.split('/')[-1][:-4] not in files: continue
    old=set(bpy.data.objects)
    with contextlib.redirect_stdout(io.StringIO()): bpy.ops.import_scene.gltf(filepath=f)
    for o in [o for o in bpy.data.objects if o not in old]:
        if o.name in need and o.type=='MESH': me=o.data.copy(); me.transform(o.matrix_world); M[o.name]=me
        bpy.data.objects.remove(o)
def mat(s):
    m=bpy.data.materials.new(s); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.8; P={'core_fire':'/tmp/pk3/core_fire.png','holder_hot':'/tmp/pk3/holder_hot.png','oldeye':'/tmp/pk3/oldeye.png','palette2':'/tmp/pk2/palette.png','palette':'/tmp/pk/palette.png'}.get(s,f'/tmp/k/tex/{s}.png')
    if s=='eyeglint': b.inputs['Emission Color'].default_value=(1,.13,.012,1); b.inputs['Emission Strength'].default_value=3; return m
    try: t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(P); nt.links.new(t.outputs[0],b.inputs['Base Color'])
    except Exception as e: print('no picture',s); return m
    if s in('core_fire','holder_hot'): nt.links.new(t.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=1.6 if s=='core_fire' else .25
    return m
MT={}; C=Vector((9770,-2260,-6400))
for w in L:
    n=w[2]
    if n not in M: continue
    a=np.array(list(map(float,w[4:]))); t=T[n]; k=a[3:6].max()/max(t['size']); s=t['surface']; MT.setdefault(s,mat(s) if s not in MT else MT[s]); me=M[n]
    if not me.materials: me.materials.append(MT[s])
    Rr=a[6:15].reshape(3,3); Q=np.array([[1,0,0],[0,0,-1],[0,1,0]],float) # roblox->blender
    G=Q@Rr@Q.T; c=Q@np.array(t['centre']); X=Matrix(G.tolist()).to_4x4()@Matrix.Scale(k,4); X.translation=Vector(Q@a[:3])-C-Vector(G@c*k); o=bpy.data.objects.new(n,me); o.matrix_world=X; bpy.context.collection.objects.link(o)
bpy.ops.mesh.primitive_plane_add(size=12000); p=bpy.context.object; m=bpy.data.materials.new('w'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.01,.006,.004,1); b.inputs['Roughness'].default_value=.12; p.data.materials.append(m)
W=bpy.data.worlds.new('w'); bpy.context.scene.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.10,.05,.028,1); W.node_tree.nodes['Background'].inputs[1].default_value=.5
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=24; sc.cycles.use_denoising=False; sc.cycles.max_bounces=3; sc.render.resolution_x,sc.render.resolution_y=960,540; sc.view_settings.view_transform='Standard'
for i,(e,t) in enumerate((((-2320,-1200,12),(-600,1400,700)),((-600,-4200,130),(60,0,620)))):
    cam=bpy.data.cameras.new('c'); cam.lens=20; cam.clip_end=20000; o=bpy.data.objects.new('c',cam); o.location=e; o.rotation_euler=(Vector(t)-Vector(e)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o); sc.camera=o; sc.render.filepath=f'/tmp/pk3/see{i}.png'; bpy.ops.render.render(write_still=True)
