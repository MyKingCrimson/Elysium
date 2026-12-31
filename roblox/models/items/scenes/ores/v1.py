# baked veins: python3 v1.py out yaw mode names  (mode: whole, crack, split, broken)
import bpy,sys,math; from mathutils import Vector,Matrix
sys.path.insert(0,'/home/user/Elysium/roblox/models/items'); from pathlib import Path
import re,os; src=open('/home/user/Elysium/roblox/models/items/ores.py').read(); GC=dict(re.findall(r'"(\w+)": "([0-9A-F]{6})"',src[src.index('GLOW_COLOR = '):]))
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; sc.render.engine='CYCLES'
out,yaw,mode,names=sys.argv[1],float(sys.argv[2]),sys.argv[3],sys.argv[4].split(',')
GC.update({k+'B':v for k,v in list(GC.items())})
EM=[1.2]
lin=lambda h:[(int(h[i:i+2],16)/255)**2.2 for i in(0,2,4)]
def mat(n,D='/tmp/or2'):
    m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; p=next(q for q in t.nodes if q.type=='BSDF_PRINCIPLED')
    def im(c):
        i=bpy.data.images.load(f'{D}/{n}_{c}.png',check_existing=True); i.colorspace_settings.name='sRGB' if c=='Color' else 'Non-Color'; q=t.nodes.new('ShaderNodeTexImage'); q.image=i; return q.outputs[0]
    t.links.new(im('Color'),p.inputs['Base Color']); t.links.new(im('Roughness'),p.inputs['Roughness']); t.links.new(im('Metalness'),p.inputs['Metallic']); k=t.nodes.new('ShaderNodeNormalMap'); t.links.new(im('Normal'),k.inputs[1]); t.links.new(k.outputs[0],p.inputs['Normal'])
    if os.path.exists(f'{D}/{n}_Emissive.png'):
        e=t.nodes.new('ShaderNodeMath'); e.operation='MULTIPLY'; e.name='Fire'; e.inputs[1].default_value=EM[0]; t.links.new(im('Emissive'),e.inputs[0]); t.links.new(e.outputs[0],p.inputs['Emission Strength']); t.links.new(p.inputs['Base Color'].links[0].from_socket,p.inputs['Emission Color'])
    return m
def glow(c,e):
    m=bpy.data.materials.new('g'); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); a=t.nodes.new('ShaderNodeEmission'); a.inputs[0].default_value=(*lin(c),1); a.inputs[1].default_value=e; o=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(a.outputs[0],o.inputs[0]); return m
def put(n,at=(0,0,0),yaw=0,mode='whole',scale=1,power=None):
    bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.fbx(filepath=f'/tmp/or2/Vein{n}.fbx'); obs=[o for o in bpy.context.selected_objects if o.type=='MESH']; keep=[]; M=mat('Vein'+n)
    for o in obs:
        k=o.name.split('.')[0].partition('_')[2]
        if not {'whole':k not in('Broken','Crack'),'crack':k!='Broken','split':k not in('Broken','A'),'broken':k=='Broken'}[mode] or (k=='Glow' and mode=='whole' and n in('Coal','Iron','Lead','CoalB','IronB','LeadB','CopperWall','CopperWallShort','IronWall')): bpy.data.objects.remove(o); continue
        o.data.materials.clear(); o.data.materials.append(glow(GC[n],power or (1 if mode=='whole' else 3)) if k in('Glow','Crack') else M)
        o.matrix_world=Matrix.Translation(at)@Matrix.Rotation(math.radians(yaw),4,'Z')@Matrix.Scale(scale,4)@o.matrix_world; keep.append(o)
    return keep
if __name__=='__main__':
    x=0;H=5
    for n in names:
        ob=put(n,(0,0,0),yaw,mode); bpy.context.view_layer.update(); c=[o.matrix_world@Vector(v.co) for o in ob for v in o.data.vertices]; lo=min(v.x for v in c); hi=max(v.x for v in c); H=max(H,max(v.z for v in c)); dz=3 if 'Wall' in n else 0
        for o in ob: o.matrix_world=Matrix.Translation((x-lo,0,dz))@o.matrix_world
        x+=hi-lo+1
    bpy.ops.mesh.primitive_plane_add(size=600); m=bpy.data.materials.new('f'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(.05,.05,.07,1); bpy.context.object.data.materials.append(m)
    w=x+1; cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=w; a=Vector((x/2-.5,0,H*.47)); cam.location=a+Vector((0,-90,18)); cam.rotation_euler=(a-cam.location).to_track_quat('-Z','Y').to_euler()
    s=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); s.data.energy=3; s.rotation_euler=(math.radians(46),0,math.radians(-42)); sc.collection.objects.link(s)
    W=bpy.data.worlds.new('w'); W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.3,.36,.5,1); W.node_tree.nodes['Background'].inputs[1].default_value=.8; sc.world=W
    sc.render.resolution_x=1700; sc.render.resolution_y=int(1700*(H+3)/w); sc.cycles.samples=16; sc.cycles.use_denoising=True; sc.view_settings.view_transform='Standard'; sc.render.filepath=out; bpy.ops.render.render(write_still=True)
