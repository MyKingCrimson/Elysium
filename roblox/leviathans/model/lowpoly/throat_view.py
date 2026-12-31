"""the game's own way of drawing (insides left out unless told): his mouth before and after the repair, open and shut, from four sides"""
import bpy,sys,math; sys.path[:0]=['/tmp/g','/tmp/m']; import numpy as np; from pose import *; import move_shaqum as m
from PIL import Image
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=8; sc.cycles.transparent_max_bounces=24; sc.world=sc.world or bpy.data.worlds.new('w'); sc.world.use_nodes=True; sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.75,.6,.85,1); C=[]; sc.render.resolution_x,sc.render.resolution_y=480,330
def mat(m,c,cull):
    m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=c; b.inputs['Roughness'].default_value=1; b.inputs['Specular IOR Level'].default_value=0
    if cull: g=nt.nodes.new('ShaderNodeNewGeometry'); t=nt.nodes.new('ShaderNodeBsdfTransparent'); x=nt.nodes.new('ShaderNodeMixShader'); nt.links.new(g.outputs['Backfacing'],x.inputs[0]); nt.links.new(b.outputs[0],x.inputs[1]); nt.links.new(t.outputs[0],x.inputs[2]); nt.links.new(x.outputs[0],nt.nodes['Material Output'].inputs['Surface'])
H={b['n']:np.array(b['h'],float) for b in m.J['bones']}; T=[]
for fix in (0,1):
    for t,az,el in ((4.6,0,0),(4.6,30,-12),(7.,-25,8),(9.6,10,-20)):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        Ds=m.at(t)[0]
        for i,p in enumerate(('Head','Front','Middle')):
            z=np.load(f'/tmp/g/out/shaqum/{p}.npz'); P,_=bend(z,Ds[0] if i<2 else Ds[1]); me=bpy.data.meshes.new(p); me.from_pydata((P/30).tolist(),[],z['F'].tolist()); ma=bpy.data.materials.new(p); mat(ma,(.10,.12,.15,1),not fix); me.materials.append(ma); bpy.context.collection.objects.link(bpy.data.objects.new(p,me))
        M=Ds[0]['Head']
        if fix:
            bpy.ops.mesh.primitive_uv_sphere_add(radius=1,segments=32,ring_count=16); o=bpy.context.object; L=np.eye(4); L[:3,:3]=M[:3,:3]@np.diag([1.8,2.7,2.5]); L[:3,3]=(M@np.r_[H['Head']+(-189,0,0),1])[:3]/30; from mathutils import Matrix; o.matrix_world=Matrix(L.tolist()); ma=bpy.data.materials.new('k'); mat(ma,(0,0,0,1),0); o.data.materials.append(ma)
        
        a,e=math.radians(az),math.radians(el); d=M[:3,:3]@V(math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)); c=(M@np.r_[H['Head'],1])[:3]/30; q=Vector(c+d*26); cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); bpy.context.collection.objects.link(cam); cam.location=q; cam.rotation_euler=(Vector(c)-q).to_track_quat('-Z','Y').to_euler(); cam.data.lens=40; sc.camera=cam; f=f'/tmp/g/tv{len(T)}.png'; sc.render.filepath=f; bpy.ops.render.render(write_still=True); T.append(f)
s=Image.new('RGB',(1920,660)); [s.paste(Image.open(f).convert('RGB'),(i%4*480,i//4*330)) for i,f in enumerate(T)]; s.save('/tmp/g/throat.jpg',quality=90)
