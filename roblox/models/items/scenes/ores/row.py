# one row of baked veins in a dark hall: row.py out samples width names
import sys; ARGS=sys.argv[:]; from sv import *; import random,os; A=ARGS
def rock(col,rough=.95,wall=False):
    m=bpy.data.materials.new('r'); m.use_nodes=True; t=m.node_tree; p=t.nodes['Principled BSDF']; p.inputs['Roughness'].default_value=rough; c=t.nodes.new('ShaderNodeTexCoord'); n=t.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=.22; n.inputs['Detail'].default_value=7; t.links.new(c.outputs['Object'],n.inputs['Vector']); r=t.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.35; r.color_ramp.elements[1].position=.68; q=lin(col); r.color_ramp.elements[0].color=(*[v*.45 for v in q],1); r.color_ramp.elements[1].color=(*q,1); t.links.new(n.outputs[0],r.inputs[0]); t.links.new(r.outputs[0],p.inputs['Base Color']); return m
def rough(w,d,seed,amp,flat):
    import bmesh; bm=bmesh.new(); bmesh.ops.create_grid(bm,x_segments=int(w/3),y_segments=int(d/3),size=.5); R=random.Random(seed)
    for v in bm.verts: v.co=Vector((v.co.x*w+R.uniform(-1,1),v.co.y*d+R.uniform(-1,1),R.uniform(-amp,amp)))
    bmesh.ops.triangulate(bm,faces=bm.faces); me=bpy.data.meshes.new('g'); bm.to_mesh(me); o=bpy.data.objects.new('g',me); sc.collection.objects.link(o); return o
def cube(at,half,col,rot=(0,0,0),rr=.8):
    bpy.ops.mesh.primitive_cube_add(size=2,location=at,rotation=[math.radians(r) for r in rot]); o=bpy.context.object; o.scale=half; b=o.modifiers.new('b','BEVEL'); b.width=.05; m=bpy.data.materials.new('c'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(*lin(col),1); m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=rr; o.data.materials.append(m); return o
def man(x,y,yaw=0,k=1.0,tool=True):  # a player, 5.2 studs tall
    M_=Matrix.Translation((x,y,0))@Matrix.Rotation(math.radians(yaw),4,'Z'); P_=[((-.45,0,1.0),(.42,.42,1.0),'3b3430',(0,0,0)),((.45,0,1.0),(.42,.42,1.0),'3b3430',(0,0,0)),((0,0,2.95),(.95,.48,.98),'6d4a35',(0,0,0)),((0,0,4.45),(.52,.5,.52),'c89a78',(0,0,0)),((0,.05,4.85),(.56,.54,.24),'2e221c',(0,0,0)),((-1.33,0,2.9),(.36,.4,.98),'7d5a42',(0,0,0)),((1.33,-.35,3.0),(.36,.4,.95),'7d5a42',(35,0,0))]
    if tool: P_+=[((1.35,-1.1,2.9),(.09,.09,1.5),'8a6a48',(12,0,0)),((1.35,-1.42,4.3),(.12,.95,.14),'9aa0aa',(-4,0,0))]
    for at,h,c,r in P_: o=cube(at,h,c,r); bpy.context.view_layer.update(); o.matrix_world=M_@o.matrix_world
def lamp(at,c,e,r=.4,spot=None):
    l=bpy.data.lights.new('l','POINT'); l.color=lin(c); l.energy=e; l.shadow_soft_size=r; o=bpy.data.objects.new('l',l); o.location=at; o.visible_glossy=False; o.visible_camera=False; sc.collection.objects.link(o)
def area(at,aim,c,e,s):
    l=bpy.data.lights.new('a','AREA'); l.color=lin(c); l.energy=e; l.size=s; o=bpy.data.objects.new('a',l); o.location=at; o.rotation_euler=(Vector(aim)-Vector(at)).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(o); o.visible_camera=False
def hall(x0,x1,back,col='6a645f'):
    g=rough(x1-x0+90,60,3,.22,1); g.location=((x0+x1)/2,2,-.1); g.data.materials.append(rock(col)); w=rough(x1-x0+90,60,5,.55,0); w.rotation_euler=(math.radians(90),0,0); w.location=((x0+x1)/2,back,20); w.data.materials.append(rock('3c3c48'))
def finish(out,res,samples,world=(.16,.2,.34),k=.35):
    W=bpy.data.worlds.new('w'); W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(*world,1); W.node_tree.nodes['Background'].inputs[1].default_value=k; sc.world=W
    sc.render.resolution_x,sc.render.resolution_y=res; sc.cycles.samples=samples; sc.cycles.use_denoising=True; sc.cycles.max_bounces=5; sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'; sc.view_settings.exposure=.35; sc.render.filepath=out; bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    import v1; v1.EM[0]=1.3
    out,sm,W_=A[1],int(A[2]),float(A[3]); x=0; spots={}
    man(2.2,-1.0,20); x=5.2; H=6
    for n in A[4].split(','):
        ob=put(n,(0,0,0),14,os.environ.get('MODE','whole'),1,3); bpy.context.view_layer.update(); c=[o.matrix_world@v.co for o in ob for v in o.data.vertices]; lo=min(v.x for v in c); hi=max(v.x for v in c); top=max(v.z for v in c); H=max(H,top)
        for o in ob: o.matrix_world=Matrix.Translation((x-lo,0,0))@o.matrix_world
        m=x+(hi-lo)/2; spots[n]=(m,top); lamp((m-.2,-1.2,.7),'#'[1:]+GC[n],(30 if n.rstrip('B') in('Coal','Iron','Lead') else 45+22*(hi-lo)),.5) if n.rstrip('B') not in('Coal','Iron','Lead') and not(n in('CopperB','SilverB','ColdIronB','GoldB','ObsidianB')) else None; x+=hi-lo+1.6
    wide=x-.6; hall(0,wide,10)
    area((wide*.2,-16,H+13),(wide*.5,0,H*.35),'ffd9ae',wide*190,9); area((wide*.9,-6,H+9),(wide*.5,2,H*.4),'86a4ff',wide*110,8); area((wide*.5,8,H+8),(wide*.5,-2,2),'9fb6ff',wide*70,wide*.5)
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; W_=wide+1.6; cam.data.ortho_scale=W_; aim=Vector((wide/2,0,H*.5-.1)); cam.location=aim+Vector((0,-70,11)); cam.rotation_euler=(aim-cam.location).to_track_quat('-Z','Y').to_euler()
    print('SPOTS',wide,H,spots)
    finish(out,(1800,int(1800*(H+3.4)/W_)),sm)
    from bpy_extras.object_utils import world_to_camera_view as wv
    import json; json.dump({n:[wv(sc,cam,Vector((m,-2.5,0))).x] for n,(m,t) in spots.items()},open(out+'.json','w'))
