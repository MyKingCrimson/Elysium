import sys,numpy as np,math; sys.argv=['x','none']; sys.path[:0]=['/tmp/rp','/tmp/pk2','/tmp/k']
from pack import *; import mesh as M; from mathutils import Vector
sys.path.insert(0,'/tmp/k')
clean(); S=bpy.context.scene
def m(n,c,rough=.85,em=0,img=None,a=1):
    x=bpy.data.materials.new(n); x.use_nodes=True; nt=x.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=rough; b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=em; b.inputs['Alpha'].default_value=a
    if img: t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(img); nt.links.new(t.outputs[0],b.inputs['Base Color'])
    return x
from pack import load
P='/mnt/project-files/underground-sea/models/pieces/'
def put(f,at,mats):
    me=load(f)
    for i,q in enumerate(me.materials): n=q.name.split('.')[0]; me.materials[i]=mats.get(n) or m(n,(.3,.3,.3))
    o=bpy.data.objects.new('x',me); o.location=at; bpy.context.collection.objects.link(o)
hide=m('hide',(1,1,1),.6,0,'/tmp/rp/hide_big.png'); mats=dict(holder=hide,oldeye=m('oe',(.16,.12,.07),.15),dark=m('dk',(.004,.003,.002),.3),eyeglint=m('eg',(1,.4,.1),.3,6))
for k in range(3):
    at=(0,k*1100,0); put(P+f'Eye{k}.glb',at,mats); put(P+f'Brow{k}.glb',at,mats) if k==0 else None
    v,F,uv,N=M.lid(k); o=obj(f'l{k}',v,F,uv,N,hide); o.location=at
for k,(R,D) in enumerate(((22,17),(27,19))):
    pass
def light(p,e,c,s=200): l=bpy.data.lights.new('l','AREA'); l.energy=e; l.color=c; l.size=s; o=bpy.data.objects.new('l',l); o.location=p; o.rotation_euler=(Vector((0,1100,0))-Vector(p)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o)
light((1500,-600,-500),6e7,(1,.5,.2)); light((1300,2800,900),2e7,(.8,.7,.6))
c=bpy.data.cameras.new('c'); c.clip_end=99999; c.lens=38; o=bpy.data.objects.new('c',c); o.location=(2900,900,150); o.rotation_euler=(Vector((0,1000,0))-o.location).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o); S.camera=o
S.render.engine='CYCLES'; S.cycles.samples=24; S.cycles.use_denoising=True; S.render.resolution_x=1400; S.render.resolution_y=600; S.world=bpy.data.worlds.new('w'); S.view_settings.view_transform='Standard'; S.render.filepath='/tmp/rp/eye.png'; bpy.ops.render.render(write_still=True)
