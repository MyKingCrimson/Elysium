"""python3 scene.py out.jpg cx,cy,cz lx,ly,lz fov radius [dark watts] [mine:site ...]  world studs, y up. Draws the backup's parts round the camera"""
import os, sys; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.dirname(HERE)]
from ray import *
import bpy,math
from mathutils import Vector as Q
out,c,l,fov,rad=sys.argv[1:6]; c,l=[[float(q) for q in k.split(',')] for k in(c,l)]; W=float(sys.argv[6]) if len(sys.argv)>6 else 0
S=near(l[0],l[2],float(rad)); cv=np.array([NM[I[j]].endswith('Walk') or '_Walk' in NM[I[j]] and 'CV_' in NM[I[j]] for j in S]); S=S[(K[S]<2)&((TR[S]<.9)|cv)]; S=np.array([j for j in S if 'NoGrass' not in top(I[j],2)])
gone=[]; new=[]
for q in open(os.environ.get('FIT', '/tmp/fit.txt')):
    k=q.split()
    if k[0]=='@-': gone.append([float(u) for u in k[1:]])
    else: new.append([float(u) for u in k[2:]])
import os
if not os.environ.get('OLD'):
    from scipy.spatial import cKDTree
    d,_=cKDTree(np.array(gone)).query(np.c_[POS[S],ROT[S].reshape(-1,9)]); S=S[(d>.02)&np.array(['EmeraldCave' not in top(I[j],3) for j in S])]
O=np.array([l[0],0,l[2]])
bx=np.array([[a,b,d] for a in(-1,1) for b in(-1,1) for d in(-1,1)],float)/2; bf=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
wv=np.array([[-1,-1,-1],[1,-1,-1],[-1,-1,1],[1,-1,1],[-1,1,1],[1,1,1]],float)/2; wf=[(0,1,3,2),(2,3,5,4),(0,4,5,1),(0,2,4),(1,5,3)]
V=[];F=[];CC=[];n=0
for j in S:
    v,f=(bx,bf) if K[j]==0 else (wv,wf); p=(v*SZ[j])@ROT[j].T+POS[j]-O; V.append(np.stack([p[:,0],-p[:,2],p[:,1]],1)); F+=[tuple(q+n for q in k) for k in f]; CC+=[RGB[j]]*len(f); n+=len(v)
if not os.environ.get('OLD'):
    for k in new:
        k=np.array(k)
        if np.hypot(k[0]-l[0],k[2]-l[2])>float(rad): continue
        p=(wv*k[3:6])@k[6:15].reshape(3,3).T+k[:3]-O; V.append(np.stack([p[:,0],-p[:,2],p[:,1]],1)); F+=[tuple(q+n for q in g) for g in wf]; CC+=[np.array(k[15:18])*(.92 if os.environ.get('MARK') else 1)]*5; n+=6
bpy.ops.wm.read_factory_settings(use_empty=True)
me=bpy.data.meshes.new('g'); me.from_pydata(np.concatenate(V).tolist(),[],F); a=me.color_attributes.new('Color','BYTE_COLOR','CORNER'); k=0
arr=[]
for f,cc in zip(F,CC): arr+=[[(cc[0]/255),(cc[1]/255),(cc[2]/255),1]]*len(f)
a.data.foreach_set('color_srgb',np.array(arr,np.float32).ravel()); o=bpy.data.objects.new('g',me); bpy.context.collection.objects.link(o)
def mat(n): m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.9; v=m.node_tree.nodes.new('ShaderNodeVertexColor'); v.layer_name='Color'; m.node_tree.links.new(v.outputs[0],b.inputs['Base Color']); return m
me.materials.append(mat('g'))
TINT=dict(Turf=(.25,.35,.12),Rock=(.45,.4,.38),Land=(.5,.4,.45))
for a in sys.argv[7:]: # mine:site:x,y,z:turns = a glb with its origin there, +x of the mine turned
    f,at,q=a.split(':'); at=[float(k) for k in at.split(',')]; old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath='/mnt/project-files/mines/game/'+f+'.glb'); e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e)
    e.location=(at[0]-O[0],-(at[2]-O[2]),at[1]); e.rotation_euler=(0,0,math.radians(90*float(q)))
    for ob in set(bpy.data.objects)-old-{e}:
        if ob.parent is None: ob.parent=e
        if ob.name.startswith('Move') : ob.hide_render=True
        if ob.type=='MESH':
            m=ob.data.materials[0]; m.use_nodes=True; nt=m.node_tree; b=next(q for q in nt.nodes if q.type=='BSDF_PRINCIPLED'); v=nt.nodes.new('ShaderNodeVertexColor'); v.layer_name='Color'; mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; mx.inputs[7].default_value=dict(Turf=(.17,.25,.10,1),Rock=(.22,.18,.15,1),Land=(.22,.18,.15,1),Floor=(.18,.15,.12,1),Root=(.22,.13,.07,1),Timber=(.25,.15,.08,1),Bark=(.5,.48,.44,1),Foliage=(.12,.2,.06,1)).get(ob.name.split('_')[0].split('.')[0],(.3,.3,.3,1)); nt.links.new(v.outputs[0],mx.inputs[6]); nt.links.new(mx.outputs[2],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.9; b.inputs['Metallic'].default_value=0
cam=bpy.data.cameras.new('c'); cam.angle=math.radians(float(fov)*1.33); cam.clip_end=6000; o=bpy.data.objects.new('c',cam); bpy.context.collection.objects.link(o)
z=lambda p:Q((p[0]-O[0],-(p[2]-O[2]),p[1])); o.location=z(c); o.rotation_euler=(z(l)-z(c)).to_track_quat('-Z','Y').to_euler()
if W: d=bpy.data.lights.new('l','POINT'); d.energy=W; d.shadow_soft_size=1; q=bpy.data.objects.new('l',d); q.location=z(c)+Q((0,0,3)); bpy.context.collection.objects.link(q)
d=bpy.data.lights.new('s','SUN'); d.energy=3; q=bpy.data.objects.new('s',d); q.rotation_euler=(.7,.3,.8); bpy.context.collection.objects.link(q)
w=bpy.data.worlds.new('w'); w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.6,.75,1); w.node_tree.nodes['Background'].inputs[1].default_value=.7; s=bpy.context.scene; s.world=w; s.camera=o
s.render.engine='CYCLES'; s.cycles.samples=int(os.environ.get("SPP",8)); s.cycles.use_denoising=True; s.cycles.max_bounces=2; s.render.resolution_x,s.render.resolution_y=[int(q) for q in os.environ.get("RES","640,400").split(",")]; s.view_settings.view_transform='Standard'; s.render.image_settings.file_format='JPEG'; s.render.filepath=out; bpy.ops.render.render(write_still=True)
