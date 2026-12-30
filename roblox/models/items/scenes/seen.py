import bpy,sys,glob,os,math; from mathutils import Vector,Matrix
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; sc.render.engine='CYCLES'
yaw=float(sys.argv[2]); out=sys.argv[1]; F=[f for d in sys.argv[3:] for f in sorted(glob.glob(d+'/*.fbx'))]
x=0;y=0;rows=0
def tex(p,srgb):
    i=bpy.data.images.load(p); i.colorspace_settings.name='sRGB' if srgb else 'Non-Color'; return i
for k,f in enumerate(F):
    b=f[:-4]; bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.fbx(filepath=f); obs=[o for o in bpy.context.selected_objects if o.type=='MESH']
    m=bpy.data.materials.new('m'); m.use_nodes=True; n=m.node_tree; p=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED')
    def add(s): t=n.nodes.new('ShaderNodeTexImage'); t.image=tex(b+s+'.png',s=='_Color'); return t.outputs[0]
    n.links.new(add('_Color'),p.inputs['Base Color']); n.links.new(add('_Roughness'),p.inputs['Roughness']); n.links.new(add('_Metalness'),p.inputs['Metallic']); nm=n.nodes.new('ShaderNodeNormalMap'); n.links.new(add('_Normal'),nm.inputs[1]); n.links.new(nm.outputs[0],p.inputs['Normal'])
    g=bpy.data.materials.new('g'); g.use_nodes=True; q=g.node_tree; q.nodes.clear(); e=q.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(1,.5,.08,1); e.inputs[1].default_value=1.5; oo=q.nodes.new('ShaderNodeOutputMaterial'); q.links.new(e.outputs[0],oo.inputs[0])
    for o in obs: o.data.materials.clear(); o.data.materials.append(g if '_Glow' in o.name else m)
    bpy.context.view_layer.update(); c=[o.matrix_world@Vector(v.co) for o in obs for v in o.data.vertices]; h=max(v.z for v in c)-min(v.z for v in c); w=max(max(v.x for v in c)-min(v.x for v in c),max(v.y for v in c)-min(v.y for v in c)); mid=(max(v.x for v in c)+min(v.x for v in c))/2; my=(max(v.y for v in c)+min(v.y for v in c))/2; s=5/max(h,w)
    print(os.path.basename(b),[o.name for o in obs],'size',[round(max(v[i] for v in c)-min(v[i] for v in c),3) for i in range(3)],'low',round(min(v.z for v in c),3))
    col,row=k%5,k//5
    for o in obs: o.matrix_world=Matrix.Translation((col*6.3,0,-row*6.6))@Matrix.Rotation(math.radians(yaw),4,'Z')@Matrix.Scale(s,4)@Matrix.Translation((-mid,-my,-min(v.z for v in c)))@o.matrix_world
R=(len(F)+4)//5; cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=33; a=math.radians(80); aim=Vector((12.6,0,-(R-1)*3.3+2.4)); cam.location=aim+Vector((0,-60*math.sin(a),60*math.cos(a))); cam.rotation_euler=(a,0,0)
l=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); l.data.energy=3; l.rotation_euler=(math.radians(48),0,math.radians(-38)); sc.collection.objects.link(l)
w=bpy.data.worlds.new('w'); w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.3,.34,.42,1); w.node_tree.nodes['Background'].inputs[1].default_value=.8; sc.world=w
sc.render.resolution_x=1800; sc.render.resolution_y=int(1800*(R*6.6+.4)/33); sc.cycles.samples=16; sc.cycles.use_denoising=True; sc.view_settings.view_transform='Standard'; sc.render.filepath=out; bpy.ops.render.render(write_still=True)
