import bpy,json,sys,math,numpy as np,mathutils as M,os
rec,x0,z0=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); cam=json.loads(sys.argv[4]); tgt=json.loads(sys.argv[5]); out=sys.argv[6]
W='/mnt/project-files/world-surfaces/'; D=W+'woods-v2/'+{'OldWar':'old-war','Vine':'vine'}[rec]+'-shapes/'; js={'OldWar':'ow','Vine':'vi'}[rec]+'.json'
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene
C=M.Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
import glob
parts={}
for f in glob.glob(D+'game/*.fbx')+[W+'trees-v3/upload/trunks-v3.fbx']:
    b=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f)
    for o in set(bpy.data.objects)-b:
        if o.type=='MESH':
            me=o.data.copy(); me.transform(o.matrix_world); v=[x.co for x in me.vertices]; lo=M.Vector([min(c[i] for c in v) for i in range(3)]); hi=M.Vector([max(c[i] for c in v) for i in range(3)])
            me.transform(M.Matrix.Translation(-(lo+hi)/2)); me['size']=[(hi-lo)[0],(hi-lo)[2],(hi-lo)[1]]; parts[o.name.split('.')[0]]=me
        bpy.data.objects.remove(o)
def mat(n,col=None,img=None):
    m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; b=t.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=1; b.inputs['Specular IOR Level'].default_value=0
    if img:
        i=t.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(img); t.links.new(i.outputs[0],b.inputs[0]); t.links.new(i.outputs[1],b.inputs['Alpha'])
    else: b.inputs['Base Color'].default_value=(*col,1)
    return m
L=json.load(open(D+'game/list.json'))['shapes']; mats={}
def pic(p):
    n=p.get('picture') or {'Paint':'war-atlas','Cloth':'war-cloth'}.get(p['surface'],p['surface'])
    for q in(D+'game/'+n+'.png',D+n+'.png'):
        if os.path.exists(q): return q
for s in L.values():
    for p in s['parts']:
        k=pic(p)
        if k not in mats: mats[k]=mat('x',(.3,.3,.3)) if k is None else mat('x',img=k)
        me=parts.get(p['name'])
        if me: me.materials.clear(); me.materials.append(mats[k])
def put(shape,level,X,k):
    for p in L[shape]['parts']:
        if p['level']==level and p['name'] in parts:
            o=bpy.data.objects.new('p',parts[p['name']]); S.collection.objects.link(o); o.matrix_world=C@X@M.Matrix.Translation(M.Vector(p['middle'])*k)@M.Matrix.Scale(k,4)@C.inverted()
for s,l,x,y,z,ax,ay,az,ux,uy,uz,k in json.load(open(js)):
    a=M.Vector((ax,ay,az)); u=M.Vector((ux,uy,uz)); c=a.cross(u); put(s,l,M.Matrix(((a.x,u.x,c.x,x),(a.y,u.y,c.y,y),(a.z,u.z,c.z,z),(0,0,0,1))),k)
G=np.load(js+'.ground.npy')
def gy(x,z):
    i,j=(x+300)/12.5,(z+300)/12.5; a,b=min(max(int(i),0),47),min(max(int(j),0),47); u,v=min(max(i-a,0),1),min(max(j-b,0),1)
    return (G[a,b]*(1-u)+G[a+1,b]*u)*(1-v)+(G[a,b+1]*(1-u)+G[a+1,b+1]*u)*v
bark=mat('bark',(.13,.105,.08)); leaf=mat('leaf',(.07,.10,.035) if rec=='OldWar' else (.16,.06,.05))
import random; random.seed(4)
fol=bpy.data.meshes.new('f'); vv=[];ff=[]
for i in range(1500):
    q=M.Vector((random.gauss(0,1),random.gauss(0,1),random.gauss(0,1))).normalized()*(.5*random.random()**.33); e=M.Euler([random.random()*6 for _ in range(3)]).to_matrix()
    n=len(vv); vv+=[q+e@M.Vector(t)*.022 for t in((-1,-1,0),(1,-1,0),(1,1,0),(-1,1,0))]; ff.append((n,n+1,n+2,n+3))
fol.from_pydata(vv,[],ff); fol.materials.append(leaf)
ways=[]
for p in json.load(open(js+'.parts')):
    n=p[0].split('.')[-2]; x,y,z=p[2]-x0,p[3],p[4]-z0; r=p[5:14]; sz=p[14:]
    X=M.Matrix(((r[0],r[1],r[2],x),(r[3],r[4],r[5],y),(r[6],r[7],r[8],z),(0,0,0,1)))
    yaw=math.atan2(r[2],r[8])
    if p[1]=='Trunk':
        me=parts.get('N3_'+n.replace('Red','')+'_L0_Trunk')
        if not me: print('no trunk',n); continue
        me.materials.clear(); me.materials.append(bark); o=bpy.data.objects.new('t',me); S.collection.objects.link(o); s=[sz[i]/me['size'][i] for i in range(3)]
        X=M.Matrix.Translation((x,y,z))@M.Matrix.Rotation(yaw,4,'Y'); o.matrix_world=C@X@M.Matrix.Diagonal((*s,1))@C.inverted()
        o=bpy.data.objects.new('l',fol); S.collection.objects.link(o); o.matrix_world=C@M.Matrix.Translation((x,y+sz[1]*.33,z))@M.Matrix.Diagonal((sz[0]*1.15,sz[1]*.62,sz[2]*1.15,1))@C.inverted()
    else: ways.append((x,z,math.cos(yaw),math.sin(yaw),sz[0]/2,sz[2]/2))
if rec=='OldWar':
    d=json.load(open(D+'fallen-pieces.json')); 
    for q in (d['pieces'] if isinstance(d,dict) and 'pieces' in d else d):
        try: n,x,z,t=q['shape'],q['x'],q['z'],q.get('turn',0)
        except Exception: n,x,z,t=q[0],q[1],q[2],q[4]
        if n in L and abs(x-x0)<200 and abs(z-z0)<200: put(n,'near',M.Matrix.Translation((x-x0,gy(x-x0,z-z0),z-z0))@M.Matrix.Rotation(math.radians(t),4,'Y'),1)
N=300; R=280; v=[];f=[];mi=[]
for i in range(N+1):
    for j in range(N+1): x,z=(i/N-.5)*2*R,(j/N-.5)*2*R; v.append(C@M.Vector((x,gy(x,z),z)))
def onway(x,z):
    for a,b,c,s,hx,hz in ways:
        dx,dz=x-a,z-b
        if abs(dx)+abs(dz)<60 and abs(c*dx-s*dz)<hx+.3 and abs(s*dx+c*dz)<hz+.3: return 1
    return 0
for i in range(N):
    for j in range(N): a=i*(N+1)+j; f.append((a,a+1,a+N+2,a+N+1)); mi.append(onway(((i+.5)/N-.5)*2*R,((j+.5)/N-.5)*2*R))
me=bpy.data.meshes.new('g'); me.from_pydata(v,[],f); me.materials.append(mat('soil',(.075,.085,.035) if rec=='OldWar' else (.10,.085,.04))); me.materials.append(mat('way',(.17,.135,.095))); me.polygons.foreach_set('material_index',mi); me.polygons.foreach_set('use_smooth',[True]*len(mi)); S.collection.objects.link(bpy.data.objects.new('g',me))
# short grass so the sizes can be read
g=bpy.data.meshes.new('b'); vv=[];ff=[]
for i in range(26000):
    r=75*random.random()**.6; a=random.random()*6.283; x,z=cam[0]+r*math.cos(a),cam[2]+r*math.sin(a)
    if onway(x,z): continue
    y=gy(x,z); h=.5+random.random()*.9; t=random.random()*6.28; n=len(vv); dx,dz=.07*math.cos(t),.07*math.sin(t); lx,lz=.3*random.gauss(0,1),.3*random.gauss(0,1)
    vv+=[C@M.Vector(q) for q in((x-dx,y,z-dz),(x+dx,y,z+dz),(x+lx,y+h,z+lz))]; ff.append((n,n+1,n+2))
g.from_pydata(vv,[],ff); g.materials.append(mat('bl',(.13,.17,.06) if rec=='OldWar' else (.22,.19,.075))); S.collection.objects.link(bpy.data.objects.new('b',g))
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.62,.62,1); w.node_tree.nodes['Background'].inputs[1].default_value=.9
l=bpy.data.lights.new('s','SUN'); l.energy=3; l.angle=.05; lo=bpy.data.objects.new('s',l); lo.rotation_euler=(.75,.2,.9); S.collection.objects.link(lo)
c=bpy.data.cameras.new('c'); c.angle=1.25; c.clip_end=2000; co=bpy.data.objects.new('c',c); S.collection.objects.link(co); S.camera=co
S.render.engine='CYCLES'; S.cycles.samples=int(os.environ.get('SPP','20')); S.cycles.device='CPU'; S.cycles.use_denoising=False; S.cycles.max_bounces=4; S.cycles.transparent_max_bounces=12; S.render.resolution_x,S.render.resolution_y=1280,720; S.view_settings.view_transform='Standard'; S.render.image_settings.file_format='JPEG'
E=C@M.Vector((cam[0],gy(cam[0],cam[2])+cam[1],cam[2])); T=C@M.Vector((tgt[0],gy(tgt[0],tgt[2])+tgt[1],tgt[2])); co.location=E; co.rotation_euler=(T-E).to_track_quat('-Z','Y').to_euler(); S.render.filepath=out; bpy.ops.render.render(write_still=True)
