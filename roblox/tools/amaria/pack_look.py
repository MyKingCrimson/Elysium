"""python3 pack_look.py PACK OUT DETAIL kind_stage:who,... : what Studio gets, imported back and seen from the front"""
import bpy,sys,json,math; from mathutils import Vector,Matrix
P,OUT,DT=sys.argv[1:4]; bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; x=0
for q in sys.argv[4].split(','):
    k,w=q.split(':'); J=json.load(open(f'{P}/{k}.json')); T=J['people'][w]; W=max(J['meshes'][m]['size'][0] for m in T['meshes']); x+=W/2
    for m in T['meshes']:
        r=J['meshes'][m]
        if r['shape']=='Two': continue
        if r['detail']!=DT and not(DT=='Mid' and m+'_Mid' not in J['meshes']): continue
        before=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f'{P}/{m}.fbx'); n=[o for o in bpy.data.objects if o not in before]
        mt=bpy.data.materials.new('x'); mt.use_nodes=True; N=mt.node_tree; b=N.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.9; t=N.nodes.new('ShaderNodeTexImage'); pic=T['picture']
        if r['shape']=='Skin': pic=[f'{m}.png'][0]; b.inputs['Alpha'].default_value=r.get('clear',1)
        t.image=bpy.data.images.load(f'{P}/{pic}',check_existing=True); N.links.new(t.outputs[0],b.inputs['Base Color'])
        for o in n:
            if o.type=='MESH': o.data.materials.clear(); o.data.materials.append(mt)
            if o.parent is None: o.matrix_world=Matrix.Translation((x,0,0))@Matrix.Scale(100,4)@o.matrix_world
        bpy.context.view_layer.update(); bb=[o.matrix_world@v.co for o in n if o.type=='MESH' for v in o.data.vertices]
        if m==T['meshes'][0]: print(m,'x %.1f..%.1f y %.1f..%.1f z %.1f..%.1f'%(min(v.x for v in bb)-x,max(v.x for v in bb)-x,min(v.y for v in bb),max(v.y for v in bb),min(v.z for v in bb),max(v.z for v in bb)))
    x+=W/2+1.5
H=max(20,x/3.2); c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=x+1; o=bpy.data.objects.new('c',c); sc.collection.objects.link(o); sc.camera=o; o.location=(x/2-.75+25,-80,8+12); o.rotation_euler=(Vector((x/2-.75,0,8))-o.location).to_track_quat('-Z','Y').to_euler()
for e,d in((4,(.5,-.8,1)),(1.5,(-.8,-.4,.5))): l=bpy.data.lights.new('s','SUN'); l.energy=e; o=bpy.data.objects.new('s',l); sc.collection.objects.link(o); o.rotation_euler=(-Vector(d)).to_track_quat('-Z','Y').to_euler()
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.6,.64,.68,1); w.node_tree.nodes['Background'].inputs[1].default_value=.8
sc.render.engine='CYCLES'; sc.cycles.samples=8; sc.cycles.use_denoising=True; sc.render.resolution_x=1500; sc.render.resolution_y=int(1500*19/(x+1)) if 19/(x+1)<1 else 1500; sc.view_settings.view_transform='Standard'; sc.render.filepath=OUT; bpy.ops.render.render(write_still=True)
