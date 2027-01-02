import sys; A=sys.argv[:]; sys.argv=['','x','0','whole','x']; from v1 import *
SG={'Glow':'FF7A1E','Heart':'FFC060'}
def prop(n,at=(0,0,0),yaw=0,scale=1,tint=None,D='/tmp/sm',power=2.5):
    bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.fbx(filepath=f'{D}/{n}.fbx'); obs=[o for o in bpy.context.selected_objects if o.type=='MESH']; M=mat(n,D)
    if tint:
        t=M.node_tree; p=next(q for q in t.nodes if q.type=='BSDF_PRINCIPLED'); l=p.inputs['Base Color'].links[0].from_socket; x=t.nodes.new('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; x.inputs[7].default_value=(*lin(tint),1); t.links.new(l,x.inputs[6]); t.links.new(x.outputs[2],p.inputs['Base Color'])
    for o in obs:
        k=o.name.split('.')[0].partition('_')[2]; o.data.materials.clear(); o.data.materials.append(glow({'Glow':'FF6A10','Heart':'FFA030'}[k],power*(.9 if k=='Heart' else .5)) if k in SG else M); o.matrix_world=Matrix.Translation(at)@Matrix.Rotation(math.radians(yaw),4,'Z')@Matrix.Scale(scale,4)@o.matrix_world
    return obs
if __name__=='__main__':
    x=0;H=5
    for n in A[3].split(','):
        k=3 if n in('MineLantern','MineTorch','LootBag') else 1; ob=prop(n,(0,0,0),float(A[2]),k,'c79e6a' if n=='LootBag' else None); bpy.context.view_layer.update(); c=[o.matrix_world@Vector(v.co) for o in ob for v in o.data.vertices]; lo=min(v.x for v in c); hi=max(v.x for v in c); dz=max(0,-min(v.z for v in c)-.6); H=max(H,max(v.z for v in c)+dz)
        for o in ob: o.matrix_world=Matrix.Translation((x-lo,0,dz))@o.matrix_world
        x+=hi-lo+1
    bpy.ops.mesh.primitive_plane_add(size=600); m=bpy.data.materials.new('f'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(.05,.05,.07,1); bpy.context.object.data.materials.append(m)
    w=x+1; cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=w; a=Vector((x/2-.5,0,H*.45)); cam.location=a+Vector((0,-90,26)); cam.rotation_euler=(a-cam.location).to_track_quat('-Z','Y').to_euler()
    s=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); s.data.energy=3; s.rotation_euler=(math.radians(46),0,math.radians(-42)); sc.collection.objects.link(s)
    W=bpy.data.worlds.new('w'); W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.3,.36,.5,1); W.node_tree.nodes['Background'].inputs[1].default_value=.8; sc.world=W
    sc.render.resolution_x=1700; sc.render.resolution_y=int(1700*(H+3)/w); sc.cycles.samples=16; sc.cycles.use_denoising=True; sc.view_settings.view_transform='Standard'; sc.render.filepath=A[1]; bpy.ops.render.render(write_still=True)
