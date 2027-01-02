import bpy,numpy as np,pickle,sys,math
from rd import load
TEX={'Glow':'elven-atlas','Paint':'elven-atlas'}
def mat(k,cache={}):
    if k in cache:return cache[k]
    m=bpy.data.materials.new(k);m.use_nodes=True;n=m.node_tree;n.nodes.clear();N=n.nodes.new;L=n.links.new;i=N('ShaderNodeTexImage');i.image=bpy.data.images.load(f'/tmp/ef/{TEX.get(k,k)}.png',check_existing=True);d=N('ShaderNodeBsdfDiffuse');L(i.outputs[0],d.inputs[0]);o=N('ShaderNodeOutputMaterial');s=d.outputs[0]
    if k=='Glow':e=N('ShaderNodeEmission');L(i.outputs[0],e.inputs[0]);e.inputs[1].default_value=.55;a=N('ShaderNodeAddShader');L(s,a.inputs[0]);L(e.outputs[0],a.inputs[1]);s=a.outputs[0]
    if k=='leaves_silver':t=N('ShaderNodeBsdfTransparent');x=N('ShaderNodeMixShader');g=N('ShaderNodeMath');g.operation='GREATER_THAN';g.inputs[1].default_value=.5;L(i.outputs[1],g.inputs[0]);L(g.outputs[0],x.inputs[0]);L(t.outputs[0],x.inputs[1]);L(s,x.inputs[2]);s=x.outputs[0]
    L(s,o.inputs[0]);cache[k]=m;return m
def mesh(name,k,m):
    me=bpy.data.meshes.new(name);me.from_pydata(np.c_[m['V'][:,0],-m['V'][:,2],m['V'][:,1]].tolist(),[],m['F'].tolist());uv=me.uv_layers.new(name='UV');u=m['U'][m['F'].ravel()];uv.data.foreach_set('uv',np.c_[u[:,0],1-u[:,1]].ravel());me.polygons.foreach_set('use_smooth',[True]*len(m['F']));n=m['N'];me.normals_split_custom_set_from_vertices(np.c_[n[:,0],-n[:,2],n[:,1]].tolist());me.materials.append(mat(k));return me
def start(w,h,spl=32):
    for o in list(bpy.data.objects):bpy.data.objects.remove(o)
    s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.samples=spl;s.cycles.use_denoising=False;s.cycles.max_bounces=3;s.cycles.pixel_filter_type='BOX';s.cycles.filter_width=1;s.render.resolution_x,s.render.resolution_y=w,h;s.view_settings.view_transform='Standard'
    wd=bpy.data.worlds.new('w');s.world=wd;wd.use_nodes=True;wd.node_tree.nodes['Background'].inputs[0].default_value=(.45,.55,.6,1);wd.node_tree.nodes['Background'].inputs[1].default_value=.55
    l=bpy.data.lights.new('s','SUN');l.energy=2.2;l.angle=.05;o=bpy.data.objects.new('s',l);s.collection.objects.link(o);o.rotation_euler=(.7,.3,.5);return s
def cam(eye,to,fov_v):
    from mathutils import Vector as Ve
    c=bpy.data.cameras.new('c');o=bpy.data.objects.new('c',c);bpy.context.scene.collection.objects.link(o);g=lambda p:Ve((p[0],-p[2],p[1]));o.location=g(eye);o.rotation_euler=(g(to)-g(eye)).to_track_quat('-Z','Y').to_euler();c.sensor_fit='VERTICAL';c.angle=fov_v;c.clip_end=3000;bpy.context.scene.camera=o
def put(me,p,s=1,a=0):
    o=bpy.data.objects.new('o',me);bpy.context.scene.collection.objects.link(o);o.location=(p[0],-p[2],p[1]);o.scale=(s,)*3;o.rotation_euler=(0,0,a);return o
def ground(col=(.035,.06,.035),y=0,size=900):
    me=bpy.data.meshes.new('g');q=size;me.from_pydata([(-q,-q,y),(q,-q,y),(q,q,y),(-q,q,y)],[],[(0,1,2,3)]);m=bpy.data.materials.new('g');m.use_nodes=True;m.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(*col,1);m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=1;me.materials.append(m);o=bpy.data.objects.new('g',me);bpy.context.scene.collection.objects.link(o)
def shot(f):bpy.context.scene.render.filepath=f;bpy.ops.render.render(write_still=True)
