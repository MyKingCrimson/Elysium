"""python3 look.py out.jpg level height px yaw name,name : plants in a row, one light, both sides drawn (DoubleSided in the game)"""
import bpy,sys,pickle,math,numpy as np,json
from mathutils import Vector as Ve
D=json.load(open('colours.json'))
def mat(k,col=None,glow=0,c={}):
    key=(k,col,glow)
    if key in c:return c[key]
    m=bpy.data.materials.new(str(key));m.use_nodes=True;n=m.node_tree;n.nodes.clear();N=n.nodes.new;L=n.links.new;o=N('ShaderNodeOutputMaterial');d=N('ShaderNodeBsdfDiffuse')
    if k=='tex':i=N('ShaderNodeTexImage');i.image=bpy.data.images.load('/tmp/al/w/alchemy-atlas.png',check_existing=True);src=i.outputs[0]
    elif k=='pts':
        i=N('ShaderNodeVertexColor');i.layer_name='C';src=i.outputs[0]
        if col:x=N('ShaderNodeMix');x.data_type='RGBA';x.blend_type='MULTIPLY';x.inputs[0].default_value=1;L(src,x.inputs[6]);x.inputs[7].default_value=(*col,1);src=x.outputs[2]
    else:i=N('ShaderNodeRGB');i.outputs[0].default_value=(*col,1);src=i.outputs[0]
    if glow:
        e=N('ShaderNodeEmission');L(src,e.inputs[0]);e.inputs[1].default_value=glow;L(src,d.inputs[0]);a=N('ShaderNodeAddShader');L(e.outputs[0],a.inputs[0]);L(d.outputs[0],a.inputs[1]);L(e.outputs[0],o.inputs[0])
    else:L(src,d.inputs[0]);L(d.outputs[0],o.inputs[0])
    c[key]=m;return m
lin=lambda c:np.where(np.asarray(c)<=.04045,np.asarray(c)/12.92,((np.asarray(c)+.055)/1.055)**2.4)
def mesh(n,m,mt,smooth=True):
    me=bpy.data.meshes.new(n);me.from_pydata(np.c_[m['V'][:,0],-m['V'][:,2],m['V'][:,1]].tolist(),[],m['F'].tolist())
    if 'U' in m:u=me.uv_layers.new(name='UV');q=m['U'][m['F'].ravel()];u.data.foreach_set('uv',np.c_[q[:,0],1-q[:,1]].ravel())
    if 'C' in m:a=me.color_attributes.new('C','FLOAT_COLOR','POINT');a.data.foreach_set('color',np.c_[lin(m['C']),np.ones(len(m['V']))].ravel())
    me.polygons.foreach_set('use_smooth',[smooth]*len(m['F']))
    if 'N' in m:q=m['N'];me.normals_split_custom_set_from_vertices(np.c_[q[:,0],-q[:,2],q[:,1]].tolist())
    me.materials.append(mt);return me
def start(w,h,spl=24,sky=(.62,.70,.72),e=.8):
    for o in list(bpy.data.objects):bpy.data.objects.remove(o)
    s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.samples=spl;s.cycles.use_denoising=False;s.cycles.max_bounces=3;s.render.resolution_x,s.render.resolution_y=w,h;s.view_settings.view_transform='Standard'
    wd=bpy.data.worlds.get('w') or bpy.data.worlds.new('w');s.world=wd;wd.use_nodes=True;b=wd.node_tree.nodes['Background'];b.inputs[0].default_value=(*sky,1);b.inputs[1].default_value=e;l=bpy.data.lights.new('s','SUN');l.energy=2.1;l.angle=.06;o=bpy.data.objects.new('s',l);s.collection.objects.link(o);o.rotation_euler=(.85,.30,.35);return s
def cam(eye,to,fv):
    c=bpy.data.cameras.new('c');o=bpy.data.objects.new('c',c);bpy.context.scene.collection.objects.link(o);g=lambda p:Ve((p[0],-p[2],p[1]));o.location=g(eye);o.rotation_euler=(g(to)-g(eye)).to_track_quat('-Z','Y').to_euler();c.sensor_fit='VERTICAL';c.angle=fv;bpy.context.scene.camera=o
def put(me,p,s=1,a=0):
    o=bpy.data.objects.new('o',me);bpy.context.scene.collection.objects.link(o);o.location=(p[0],-p[2],p[1]);o.scale=(s,)*3;o.rotation_euler=(0,0,a);return o
def ground(col=(.10,.13,.055),y=0,q=200):
    me=bpy.data.meshes.new('g');me.from_pydata([(-q,-q,y),(q,-q,y),(q,q,y),(-q,q,y)],[],[(0,1,2,3)]);me.materials.append(mat('col',tuple(col)));put(me,(0,0,0))
def hexl(h):return tuple(float(x) for x in lin([int(h[i:i+2],16)/255 for i in(1,3,5)]))
FX={('HorsemansStep','Heart'):'#c9a24a',('SaltlightAnemone','Heart'):'#cfe0ee',('AgnisWick','Heart'):'#ffb04a'}      # as the game's effects colour them
def plant(O,n,lv,p,s=1,a=0,c={}):
    for k,m in O[n][lv].items():
        key=(n,lv,k)
        if key not in c:
            g=D[n].get(k,dict(glow=0,color='#ffffff'));gl=0 if D[n]['rare'] else (.95 if g['glow']>.2 else 0)
            if lv=='far':mt=mat('pts')
            elif 'C' in m:mt=mat('pts',hexl(FX.get((n,k),g['color'])),gl)
            elif gl:mt=mat('col',hexl(g['color']),gl)
            else:mt=mat('tex')
            c[key]=mesh(str(key),m,mt)
        put(c[key],p,s,a)
def shot(f):s=bpy.context.scene;s.render.image_settings.file_format='JPEG' if f.endswith('jpg') else 'PNG';s.render.image_settings.quality=92;s.render.filepath=f;bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    O=pickle.load(open('out.pkl','rb'));f,lv,ht,px,yaw=sys.argv[1],sys.argv[2],float(sys.argv[3]),int(sys.argv[4]),float(sys.argv[5]);NM=sys.argv[6].split(',');sp=ht*.9;W=sp*len(NM);start(px,int(px*ht/W));ground()
    for i,n in enumerate(NM):plant(O,n,lv,((i-(len(NM)-1)/2)*sp,0,0),1,yaw)
    d=ht*5;cam((0,ht*.45+d*.30,d*.954),(0,float(__import__("os").environ.get("AT",ht*.43)),0),2*math.atan(ht/2/d));shot(f)
