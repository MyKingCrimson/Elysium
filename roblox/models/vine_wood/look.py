"""python3 look.py out.jpg lod spacing height name,name,... [dist-factor] : pieces side by side, backs of faces not drawn (as in the game)"""
import warnings;warnings.filterwarnings("ignore")
import bpy,sys,pickle,math,numpy as np
O=pickle.load(open('out.pkl','rb'));from rd import load
if 'ORIG' in __import__('os').environ:
    for n_,m_ in load('vine-shapes-v1.glb').items():a_,b_=n_.split('_',1);O[a_].setdefault('orig',{})[b_]=m_
if 1:pass
OUTF,lv,sp,ht=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4]);NM=sys.argv[5].split(',');YAW=float(sys.argv[6]) if len(sys.argv)>6 else .5;PX=int(sys.argv[7]) if len(sys.argv)>7 else 1600
TEX=dict(leaves_plane3='../t6/tex/leaves_plane3.png',leaves_green3='../t6/tex/leaves_green3.png',bush='../t6/tex/leaves_plane3.png',Paint='vine-atlas.png',Glow='vine-atlas.png',Monstera='vine-monstera.png',boards='vine-wood.png',weave='weave.png',leaf_wine='leaf_wine.png',leaves_plane='leaves_plane.png',stone='stone.png',f_moss='f_moss.png');ONE=('Paint','Glow','boards','stone','f_moss')
def mat(k,c={}):
    if k in c:return c[k]
    m=bpy.data.materials.new(k);m.use_nodes=True;n=m.node_tree;n.nodes.clear();N=n.nodes.new;L=n.links.new;i=N('ShaderNodeTexImage');i.image=bpy.data.images.load('/tmp/vi/'+TEX[k],check_existing=True);d=N('ShaderNodeBsdfDiffuse');L(i.outputs[0],d.inputs[0]);o=N('ShaderNodeOutputMaterial');t=N('ShaderNodeBsdfTransparent');g=N('ShaderNodeNewGeometry');x=N('ShaderNodeMixShader');(L(g.outputs['Backfacing'],x.inputs[0]) if k in('Paint','boards','stone') else setattr(x.inputs[0],'default_value',0));L(d.outputs[0],x.inputs[1]);L(t.outputs[0],x.inputs[2]);s=x
    if k not in ONE:a=N('ShaderNodeMath');a.operation='GREATER_THAN';a.inputs[1].default_value=.5;L(i.outputs[1],a.inputs[0]);y=N('ShaderNodeMixShader');L(a.outputs[0],y.inputs[0]);L(t.outputs[0],y.inputs[1]);L(s.outputs[0],y.inputs[2]);s=y
    L(s.outputs[0],o.inputs[0]);c[k]=m;return m
def mesh(n,k,m):
    me=bpy.data.meshes.new(n);me.from_pydata(np.c_[m['V'][:,0],-m['V'][:,2],m['V'][:,1]].tolist(),[],m['F'].tolist());uv=me.uv_layers.new(name='UV');u=m['U'][m['F'].ravel()];uv.data.foreach_set('uv',np.c_[u[:,0],1-u[:,1]].ravel());me.polygons.foreach_set('use_smooth',[True]*len(m['F']));q=m['N'];me.normals_split_custom_set_from_vertices(np.c_[q[:,0],-q[:,2],q[:,1]].tolist());me.materials.append(mat(k));return me
def start(w,h,spl=24):
    for o in list(bpy.data.objects):bpy.data.objects.remove(o)
    s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.samples=spl;s.cycles.use_denoising=False;s.cycles.max_bounces=3;s.cycles.transparent_max_bounces=24;s.render.resolution_x,s.render.resolution_y=w,h;s.view_settings.view_transform='Standard';wd=bpy.data.worlds.new('w');s.world=wd;wd.use_nodes=True;b=wd.node_tree.nodes['Background'];b.inputs[0].default_value=(.62,.70,.68,1);b.inputs[1].default_value=.75;l=bpy.data.lights.new('s','SUN');l.energy=2.3;l.angle=.06;o=bpy.data.objects.new('s',l);s.collection.objects.link(o);o.rotation_euler=(.75,.35,.4);return s
def cam(eye,to,fv):
    from mathutils import Vector as Ve
    c=bpy.data.cameras.new('c');o=bpy.data.objects.new('c',c);bpy.context.scene.collection.objects.link(o);g=lambda p:Ve((p[0],-p[2],p[1]));o.location=g(eye);o.rotation_euler=(g(to)-g(eye)).to_track_quat('-Z','Y').to_euler();c.sensor_fit='VERTICAL';c.angle=fv;c.clip_end=3000;bpy.context.scene.camera=o
def put(me,p,s=1,a=0,R=None):
    o=bpy.data.objects.new('o',me);bpy.context.scene.collection.objects.link(o);o.location=(p[0],-p[2],p[1]);o.scale=(s,)*3
    if R is None:o.rotation_euler=(0,0,a)
    else:
        from mathutils import Matrix;C=np.array([[1,0,0],[0,0,-1],[0,1,0]]);o.rotation_mode='QUATERNION';o.rotation_quaternion=Matrix((C@R@C.T).tolist()).to_quaternion()
    return o
def ground(y=-.02,q=900,col=(.075,.11,.045)):
    me=bpy.data.meshes.new('g');me.from_pydata([(-q,-q,y),(q,-q,y),(q,q,y),(-q,q,y)],[],[(0,1,2,3)]);m=bpy.data.materials.new('g');m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF'];b.inputs[0].default_value=(*col,1);b.inputs['Roughness'].default_value=1;me.materials.append(m);o=bpy.data.objects.new('g',me);bpy.context.scene.collection.objects.link(o)
def shot(f):s=bpy.context.scene;s.render.image_settings.file_format='JPEG' if f.endswith('jpg') else 'PNG';s.render.image_settings.quality=90;s.render.filepath=f;bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    O['orig']=None
    W=sp*len(NM);start(PX,int(PX*ht/W*1.02));ground()
    for i,n in enumerate(NM):
        q=O[n][lv];lo=min(m['V'][:,1].min() for m in O[n]['near'].values());up=-lo+.3 if n.startswith(('BannerCaught','Blossom','Tail','VineHang','Grape','Berry','VineBow','TreeHouse','Ladder','VineBundle','VineWrap')) else 0;c=np.concatenate([m['V'] for m in q.values()]);mid=(c.min(0)+c.max(0))/2;co,si=math.cos(YAW),math.sin(YAW);X=mid[0]*co+mid[2]*si;Z=-mid[0]*si+mid[2]*co
        for k,m in q.items():put(mesh(n,k,m),((i-(len(NM)-1)/2)*sp-X,up,-Z),1,YAW)
    P_=float(__import__('os').environ.get('PITCH','.28'));d=ht*5;cam((0,ht*.47+d*P_,d*(1-P_*P_)**.5),(0,ht*.47,0),2*math.atan(ht/2/d)*1.02);shot(OUTF)
