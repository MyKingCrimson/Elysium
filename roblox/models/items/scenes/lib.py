"""Scene helpers: painted pieces straight from the workshop, then haze, glow and dust in the last step."""
import sys,math,json,random; sys.path.insert(0,'/home/user/Elysium/roblox/models/items')
import bpy,forge,numpy as np
from mathutils import Vector,Matrix,Euler
forge.reset(); import mining as M, painted as P, sculpt as S
sc=bpy.context.scene; TRIS={}; GLOWS=[]
def lin(h): return [(int(h[i:i+2],16)/255)**2.2 for i in(1,3,5)]
def glowmat(hexc,e):
    k=f'N{hexc}{e}'
    if k in bpy.data.materials: return bpy.data.materials[k]
    m=bpy.data.materials.new(k); m.use_nodes=True; n=m.node_tree; n.nodes.clear(); a=n.nodes.new('ShaderNodeEmission'); o=n.nodes.new('ShaderNodeOutputMaterial'); a.inputs[0].default_value=(*lin(hexc),1); a.inputs[1].default_value=e; n.links.new(a.outputs[0],o.inputs[0]); return m
def show(parts,at=(0,0,0),yaw=0,tint=None,glow='#ffffff',power=3.0,scale=1.0,name=None,rot=None):
    mv=Matrix.Translation(at)@(Euler([math.radians(a) for a in rot]).to_matrix().to_4x4() if rot else Matrix.Rotation(math.radians(yaw),4,'Z'))@Matrix.Scale(scale,4)
    out=[]
    for o in S._flat(parts):
        if o['layer']=='lo':
            if name: TRIS[name]=TRIS.get(name,0)+sum(len(p.vertices)-2 for p in o.data.polygons)
            bpy.data.objects.remove(o); continue
        f=json.loads(o['families'])[0]
        o.data.materials.clear()
        if f.startswith('Glow'):
            c='#'+f.partition('#')[2][:6]; o.data.materials.append(glowmat(glow if c=='#FFFFFF' else c,power))
        else: o.data.materials.append(P.material(f.replace('PaintTint','PaintTint'+(tint or '')) if f.startswith('PaintTint') else f))
        o.matrix_world=mv@o.matrix_world; out.append(o)
    return out
def light(at,c,e,r=.3,shadow=True):
    l=bpy.data.lights.new('l','POINT'); l.color=lin(c); l.energy=e; l.shadow_soft_size=r; o=bpy.data.objects.new('l',l); o.location=at; o.visible_glossy=False; sc.collection.objects.link(o); return o
def halo(at,c,size,power): GLOWS.append((Vector(at),lin(c),size,power))
def camera(at,aim,lens):
    o=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(o); o.location=at; o.rotation_euler=(Vector(aim)-Vector(at)).to_track_quat('-Z','Y').to_euler(); o.data.lens=lens; sc.camera=o
def world(c,e):
    w=bpy.data.worlds.new('w'); w.use_nodes=True; b=w.node_tree.nodes['Background'].inputs; b[0].default_value=(*lin(c),1); b[1].default_value=e; sc.world=w
def person(at,yaw,shirt='#6a4636',arm=0,arm2=0,tool='pick',lean=0,scale=1.0,hand=1,wrist=0):
    """A stand-in player: 5.2 high."""
    b=lambda f,a,h,r=(0,0,0): P.block(f,a,h,r,(1,1),.03)
    C=f'Paint{shirt}~r0.9~e0.35'; L='Paint#33302f~r0.9~e0.3'; SK='Paint#c99a78~r0.8~e0.3'; H='Paint#2b201b~r0.9~e0.3'
    parts=[b(L,(-.5,0,1),(.46,.46,1)),b(L,(.5,0,1),(.46,.46,1)),b(C,(0,0,3),(1,.5,1)),b('Paint#4a3122~r0.7~e0.4',(0,0,2.12),(1.04,.54,.16)),b(SK,(0,0,4.55),(.55,.55,.55)),b(H,(0,.06,4.95),(.6,.6,.24)),b(H,(0,.42,4.6),(.58,.24,.5))]
    objs=show(parts); mv=Matrix.Translation(at)@Matrix.Rotation(math.radians(yaw),4,'Z')@Matrix.Rotation(math.radians(lean),4,'X')@Matrix.Scale(scale,4)
    for s,a in((-1,arm2),(1,arm)):
        ps=[b(C,(0,0,-.75),(.42,.42,.8)),b(SK,(0,0,-1.65),(.38,.38,.28))]
        if s==1 and tool=='pick': ps+=[P.block('Paint#8A5E3A~r0.8~e0.4~g',(0,-1.0,-1.7),(.1,1.9,.1),chip=.02),P.block('Paint#8B909C~r0.3~m0.5~e0.7',(0,-2.8,-1.2),(.13,.2,.75),(18,0,0),(.6,.4),.03),P.block('Paint#8B909C~r0.3~m0.5~e0.7',(0,-2.8,-2.2),(.13,.2,.75),(162,0,0),(.6,.4),.03)]
        if s==1 and tool=='hammer': ps+=[P.block('Paint#8A5E3A~r0.8~e0.4~g',(0,-.9,-1.7),(.1,1.2,.1),chip=.02),P.block('Paint#5a5d68~r0.35~m0.5~e0.7',(0,-2.0,-1.75),(.3,.3,.6),chip=.08)]
        if s==1 and tool=='tongs': pass
        o=show(ps[:2])
        if len(ps)>2:
            w=show(ps[2:]); mw=Matrix.Translation((0,0,-1.7))@Matrix.Rotation(math.radians(wrist),4,'X')@Matrix.Translation((0,0,1.7))
            for q in w: q.matrix_world=mw@q.matrix_world
            o+=w
        m2=Matrix.Translation((1.45*s*hand,0,3.8))@Matrix.Rotation(math.radians(-a),4,'X')
        for q in o: q.matrix_world=m2@q.matrix_world
        objs+=o
    for o in objs: o.matrix_world=mv@o.matrix_world
def lantern(at,e=500,c='#ffb45e',size=1.0):
    show([P.block('Paint#33333a~r0.4~m0.5~e0.6',(0,0,.55),(.36,.36,.1),taper=(.5,.5),chip=.02),P.block('Paint#33333a~r0.4~m0.5~e0.6',(0,0,-.5),(.34,.34,.08),chip=.02)]+[P.block('Paint#33333a~r0.4~m0.5~e0.6',(x,y,0),(.04,.04,.48),chip=.0) for x in(-.27,.27) for y in(-.27,.27)],at,20)
    show([P.block('Glow#FFC06A',(0,0,0),(.2,.2,.38),chip=.02)],at,20,power=9); light((at[0],at[1]-.1,at[2]-.9),c,e,.25); halo(at,c,2.6*size,.5)
def shell(r=75): bpy.ops.mesh.primitive_uv_sphere_add(radius=r); bpy.context.object.data.materials.append(P.material('Paint#30303a~e0'))
def render(path,w=1600,h=900,spp=56):
    sc.render.resolution_x,sc.render.resolution_y=w,h; sc.cycles.samples=spp; sc.cycles.use_denoising=True; sc.cycles.max_bounces=3; sc.cycles.diffuse_bounces=2; sc.view_settings.view_transform='Standard'
    sc.cycles.use_adaptive_sampling=True; sc.cycles.adaptive_threshold=.03
    sc.render.image_settings.file_format='OPEN_EXR'; sc.render.image_settings.color_depth='16'
    sc.render.filepath=path+'.exr'; bpy.ops.render.render(write_still=True)
    m=bpy.data.materials.new('D'); m.use_nodes=True; n=m.node_tree; n.nodes.clear(); cd=n.nodes.new('ShaderNodeCameraData'); e=n.nodes.new('ShaderNodeEmission'); o=n.nodes.new('ShaderNodeOutputMaterial'); n.links.new(cd.outputs['View Distance'],e.inputs[0]); n.links.new(e.outputs[0],o.inputs[0])
    sc.view_layers[0].material_override=m; sc.cycles.samples=4; sc.cycles.use_denoising=False; sc.world.node_tree.nodes['Background'].inputs[1].default_value=0; sc.render.filepath=path+'-d.exr'; bpy.ops.render.render(write_still=True)
    from bpy_extras.object_utils import world_to_camera_view as wv
    g=[]
    for at,c,size,p in GLOWS:
        q=wv(sc,sc.camera,at); dist=(at-sc.camera.location).length; px=size/dist*sc.camera.data.lens/36*w; g.append((q.x*w,(1-q.y)*h,dist,px,*c,p))
    a=lambda f: (lambda i: np.array(i.pixels[:],np.float32).reshape(h,w,4)[::-1,:,:3])(bpy.data.images.load(f))
    np.savez(path+'.npz',m=np.array(sc.camera.matrix_world),f=sc.camera.data.lens/36,c=a(path+'.exr'),d=a(path+'-d.exr')[...,0],g=np.array(g,np.float32).reshape(-1,8)); print('TRIS',TRIS,flush=True)
