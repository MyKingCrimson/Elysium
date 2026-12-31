# step.py out samples px ore moment(0 whole,1,2,3,4 burst) : one panel, the effects frozen the numbers of VeinLook.lua say, best quality
import sys; ARGS2=sys.argv[:]; sys.argv=['st.py']; sys.path.insert(0,'/tmp/ck2'); from st import *; import numpy as np
from PIL import Image,ImageFilter
out,sm,px,n,mo=ARGS2[1],int(ARGS2[2]),int(ARGS2[3]),ARGS2[4],int(ARGS2[5]); T=.13 if mo<4 else .2; O=ORE[n]; R=np.random.default_rng(7+mo)
if not os.path.exists('/tmp/ck2/smoke.png'):
    N=256; y,x=np.mgrid[-1:1:N*1j,-1:1:N*1j]; r=np.hypot(x,y); q=np.random.default_rng(3); f=sum(np.asarray(Image.fromarray((q.random((k,k))*255).astype('uint8')).resize((N,N),Image.BICUBIC),float)/255/2**i for i,k in enumerate((5,10,20,40)))/1.9
    a=np.clip(1-r,0,1)**.9*np.clip(f*1.9-.35,0,1); Image.fromarray((a*255).clip(0,255).astype('uint8')).save('/tmp/ck2/smoke.png')
    s=np.clip(.018/(np.abs(x)+.012)*np.clip(1-np.abs(y),0,1)**3+.018/(np.abs(y)+.012)*np.clip(1-np.abs(x),0,1)**3,0,1)*np.clip(1-r,0,1)+np.exp(-r*r*28); Image.fromarray((np.clip(s,0,1)*255).astype('uint8')).save('/tmp/ck2/star.png')
ob=vein(n,mo,yaw=14,flash=O['heat']*90*(1-T/.35)**2 if 0<mo<4 else 0); lo,hi=box(ob); ref=vein(n,0); L0,H0=box(ref)
if mo: [bpy.data.objects.remove(o) for o in ref]
view=(Vector((0,-70,14))).normalized(); face=view.to_track_quat('Z','Y')
def card(at,w,h,img,col,a=1,emit=0,turn=0,along=None):
    me=bpy.data.meshes.new('c'); me.from_pydata([(-w/2,-h/2,0),(w/2,-h/2,0),(w/2,h/2,0),(-w/2,h/2,0)],[],[(0,1,2,3)]); u=me.uv_layers.new(); [setattr(u.data[i],'uv',c) for i,c in enumerate(((0,0),(1,0),(1,1),(0,1)))]
    o=bpy.data.objects.new('c',me); sc.collection.objects.link(o); m=bpy.data.materials.new('c'); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; Lk=t.links.new; i=N('ShaderNodeTexImage'); i.image=bpy.data.images.load(f'/tmp/ck2/{img}.png',check_existing=True); i.image.colorspace_settings.name='Non-Color'; k=N('ShaderNodeMath'); k.operation='MULTIPLY'; k.inputs[1].default_value=a; Lk(i.outputs[0],k.inputs[0]); O_=N('ShaderNodeOutputMaterial'); tr=N('ShaderNodeBsdfTransparent')
    if emit:
        e=N('ShaderNodeEmission'); e.inputs[0].default_value=(*col,1); g=N('ShaderNodeMath'); g.operation='MULTIPLY'; g.inputs[1].default_value=emit; Lk(k.outputs[0],g.inputs[0]); Lk(g.outputs[0],e.inputs[1]); x=N('ShaderNodeAddShader'); Lk(tr.outputs[0],x.inputs[0]); Lk(e.outputs[0],x.inputs[1])
    else:
        d=N('ShaderNodeBsdfDiffuse'); d.inputs[0].default_value=(*col,1); x=N('ShaderNodeMixShader'); Lk(k.outputs[0],x.inputs[0]); Lk(tr.outputs[0],x.inputs[1]); Lk(d.outputs[0],x.inputs[2])
    Lk(x.outputs[0],O_.inputs[0]); me.materials.append(m); o.visible_shadow=False; o.visible_glossy=False
    q=face
    if along is not None: inv=face.inverted()@along; turn=math.atan2(-inv.x,inv.y)
    o.matrix_world=Matrix.Translation(at)@face.to_matrix().to_4x4()@Matrix.Rotation(turn,4,'Z'); return o
SHAPE=dict(Slab=(0,(.6,.18,.48)),Cube=(0,(.36,.34,.36)),Needle=(1,(.15,.17,.8)),Shard=(1,(.13,.4,.56)))
def chips(at,out_,count,power,ground=0):
    w,sz=SHAPE[O['chip']]; side=Vector((out_.y,-out_.x,0))
    for i in range(1,count+1):
        big=(1.7 if i%5==1 else 1 if i%5<4 else .5)*R.uniform(.85,1.15)*(.8+.2*power); s=[c*big/2 for c in sz]; age=T+R.uniform(0,.2); v=(out_*R.uniform(.35,1)+side*R.uniform(-.8,.8))*13*power; vz=11*R.uniform(.3,1)*power
        p=at+side*R.uniform(-.4,.4)+v*age+Vector((0,0,vz*age-23*age*age)); p.z=max(p.z,s[1]); me=bpy.data.meshes.new('k'); x,y,z=s
        V=[(-x,-z,-y),(x,-z,-y),(x,z,-y),(-x,z,-y),(-x,-z,y),(x,-z,y),(x,z,y),(-x,z,y)]; F=[(0,1,2,3),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
        if w: V=V[:4]+[(-x,z,y),(x,z,y)]; F=[(0,1,2,3),(0,1,5,4),(2,3,4,5),(0,3,4),(1,2,5)]
        me.from_pydata(V,[],F); me.validate(); o=bpy.data.objects.new('k',me); sc.collection.objects.link(o); m=bpy.data.materials.new('k'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs[0].default_value=(*lin(O['lip'] if i%3==0 else O['color']),1); b.inputs['Roughness'].default_value=.12 if O['spark']=='Glass' else .55; me.materials.append(m)
        import bmesh; bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me)
        from mathutils import Euler; o.matrix_world=Matrix.Translation(p)@Euler(R.uniform(0,6,3)).to_matrix().to_4x4()
def dirs(out_,deg):
    a,b=np.radians(R.uniform(-deg,deg,2)); up=Vector((0,0,1)); s=out_.cross(up) if abs(out_.z)<.9 else Vector((1,0,0)); return (Matrix.Rotation(a,3,s.normalized())@Matrix.Rotation(b,3,up if abs(out_.z)<.9 else Vector((0,1,0)))@out_).normalized()
def dust(at,out_,count,t):
    for _ in range(int(count)):
        life=R.uniform(.6,1.2); k=t/life; d=dirs(out_,70)*R.uniform(3,9)*(1-math.exp(-4*t))/4; size=.7+2.5*k; tr=np.interp(k,(0,.3,1),(.25,.55,1)); card(at+d+view*.4,size,size,'smoke',lin(O['dust']),(1-tr)*1.5,0,R.uniform(0,6))
def sparks(at,out_,count,t):
    metal=O['spark']=='Metal'
    for _ in range(int(count)):
        life=R.uniform(.2,.55) if metal else R.uniform(.35,.9); a=min(t*R.uniform(.5,1),life*.8); k=a/life
        if metal:
            v=dirs(out_,62)*R.uniform(14,34); p=at+v*(1-math.exp(-1.5*a))/1.5+Vector((0,0,-25*a*a)); v=v*math.exp(-1.5*a)+Vector((0,0,-50*a)); s=.3*(1-k); c=[x*(1-k)+y*k for x,y in zip(lin('fff3dc'),lin('d98a4a'))]; card(p+view*.6,s*.55,s*4.2,'star',c,1,7,0,v)
        else:
            v=dirs(out_,80)*R.uniform(4,15); p=at+v*(1-math.exp(-3*a))/3; s=np.interp(k,(0,.12,1),(0,.42,0)); c=[x*.45+.55 for x in lin(GC[n])]; card(p+view*.6,s*1.6,s*1.6,'star',c,1,6,R.uniform(0,3))
mid=Vector(((L0[0]+H0[0])/2,(L0[1]+H0[1])/2,0)); tall=H0[2]
if 0<mo<4:
    cr=[o for o in ob if o['k'] in('Crack','Reach')]; c=[o.matrix_world@v.co for o in cr for v in o.data.vertices]
    fr=[q for q in c if q.y<mid.y-.2*(H0[1]-L0[1]) and 1<q.z<4.2] or c; at=min(fr,key=lambda q:q.y+.25*abs(q.x-mid.x)); at=Vector(at); o_=Vector((at.x-mid.x,at.y-mid.y,0)).normalized(); pw=.75+.15*mo
    chips(at,o_,10+mo,pw); dust(at,o_,7,T)
    if O['spark']: sparks(at,o_,18,T); lamp(at+o_*.5,GC[n] if O['heat'] else 'ffe9cf',(420 if O['heat'] else 200)*(1-T/.4)**2,.3)
    if O['heat'] and mo>1:
        lamp(at+o_*1.2,GC[n],110*O['heat']*(mo-1),.6)
        if mo==3: [card(Vector((R.uniform(lo[0],hi[0]),lo[1]-.3,R.uniform(1,tall*.7))),.35,.35,'star',[x*.6+.4 for x in lin(GC[n])],1,4) for _ in range(9)]
    if O['heat']:  # the light that runs along the cracks: how far it is after T seconds
        st=[o for o in ob if o['k']=='']; import json; bpy.context.view_layer.update(); me=st[0]; TURN=Matrix.Rotation(math.radians(14),4,'Z'); c=[TURN.inverted()@me.matrix_world@v.co for v in me.data.vertices]; lo_,hi_=(Vector([f(q[i] for q in c) for i in range(3)]) for f in(min,max)); m0,h0=(lo_+hi_)/2,(hi_-lo_)/2
        blows=[[[TURN@(m0+Vector([p[i]*h0[i]/1000 for i in range(3)])) for p in l] for l in b] for b in json.load(open(f'{D3}/Vein{n}.runs.json'))[n]]
        near=[]
        for l in [l for b in blows for l in b]:
            k=min(range(len(l)),key=lambda i:(l[i]-at).length); near.append(((l[k]-at).length,l[k:] if len(l)-1-k>=k else l[k::-1]))
        near.sort(key=lambda q:q[0])
        for l in [l for i,(d,l) in enumerate(near) if i<6 and(i==0 or d<3.5)]:
            left=sum((b-a).length for a,b in zip(l,l[1:]))*min(T/.16,1); pts=[l[0]]
            for a,b in zip(l,l[1:]):
                d=(b-a).length; k=min(1,left/d) if d else 1; pts.append(a.lerp(b,k)); left-=d
                if left<=0: break
            cu=bpy.data.curves.new('run','CURVE'); cu.dimensions='3D'; cu.bevel_depth=.035; sp=cu.splines.new('POLY'); sp.points.add(len(pts)-1)
            for i,q in enumerate(pts): sp.points[i].co=(*q,1); sp.points[i].radius=.35+.65*i/(len(pts)-1)
            o=bpy.data.objects.new('run',cu); sc.collection.objects.link(o); cu.materials.append(glow(tuple(x*.7+.3 for x in lin(GC[n])) if not isinstance(GC[n],str) else ''.join(f'{int(int(GC[n][i:i+2],16)*.7+255*.3):02x}' for i in(0,2,4)),2.5))
    if mo==3:  # the first piece on its way down: 0.3 s after the blow
        bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.fbx(filepath=f'{D3}/Vein{n}.fbx'); keep={}
        for o in [o for o in bpy.context.selected_objects if o.type=='MESH']:
            k=o.name.split('.')[0].partition('_')[2]
            if k not in('A','Loose'): bpy.data.objects.remove(o); continue
            o.data.materials.clear(); o.data.materials.append(v1.mat('Vein'+n,D3) if k=='A' else crackmat(n,HOT.get(n,0)*60)); o.matrix_world=Matrix.Rotation(math.radians(14),4,'Z')@o.matrix_world; keep[k]=o
        bpy.context.view_layer.update(); l,h=box([keep['A']]); c=Vector([(a+b)/2 for a,b in zip(l,h)]); d=Vector((c.x-mid.x,c.y-mid.y,0)); d=d.normalized() if d.length>.05 else Vector((0,-1,0)); sz=[b-a for a,b in zip(l,h)]; foot=Vector((mid.x,mid.y,0)); g=c+d*((c-foot).length*.55+sz[0]/2); g.z=min(sz[0],sz[1])/2; f=(.33/.45)**2
        q=Matrix.Translation(c.lerp(g,f))@Matrix.Rotation(math.radians(95*f),4,Vector((0,0,1)).cross(d))@Matrix.Translation(-c)
        for o in keep.values(): o.matrix_world=q@o.matrix_world
if mo==4:
    heart=Vector((mid.x,mid.y,min(3,tall*.4))); e=1-(1-T/.5)**2
    bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.fbx(filepath=f'{D3}/Vein{n}.fbx'); M=v1.mat('Vein'+n,D3)
    for o in [o for o in bpy.context.selected_objects if o.type=='MESH']:
        k=o.name.split('.')[0].partition('_')[2]
        if k not in('B','C'): bpy.data.objects.remove(o); continue
        o.data.materials.clear(); m=M.copy(); m.node_tree.nodes['Principled BSDF'].inputs['Alpha'].default_value=1; o.data.materials.append(m); o.matrix_world=Matrix.Rotation(math.radians(14),4,'Z')@o.matrix_world; bpy.context.view_layer.update(); l,h=box([o]); c=Vector([(a+b)/2 for a,b in zip(l,h)]); d=Vector((c.x-mid.x,c.y-mid.y,0)); d=d.normalized() if d.length>.05 else Vector((0,-1,0))
        t=T/.9; e=1-(1-t)**2; f=min(t/.6,1); fl=min(b-a for a,b in zip(l,h))/2; o.matrix_world=Matrix.Translation(c+d*3.4*e+Vector((0,0,1.6*2*f*(1-f)+(fl-c.z)*f*f)))@Matrix.Rotation(math.radians(150*e),4,Vector((0,0,1)).cross(d))@Matrix.Translation(-c)@o.matrix_world
    for i in range(3): a=i*2*math.pi/3; chips(heart,Vector((math.sin(a),-math.cos(a),0)),10,1.25)
    dust(heart,Vector((0,0,1)),21,T)
    if O['spark']: sparks(heart,Vector((0,0,1)),43,T); lamp(heart+view*2,GC[n] if O['heat'] else 'ffe9cf',(2600 if O['heat'] else 500)*(1-T/.4)**2,.6)
    if O['heat']: s=(H0[0]-L0[0])*.75*(1-.13/.22); [card(heart+view*3,s*1.6,s*1.6,'star',[x*.35+.65 for x in lin(GC[n])],1,5,t) for t in(0,.5)]
wide=max(H0[0]-L0[0],H0[2]*1.0)+3.2; cx=(L0[0]+H0[0])/2; H=H0[2]; hall(cx-wide/2,cx+wide/2,10)
area((cx-wide*.4,-16,H+13),(cx,0,H*.35),'ffd9ae',wide*230,8); area((cx+wide*.6,-6,H+9),(cx,2,H*.4),'86a4ff',wide*140,7); area((cx,8,H+8),(cx,-2,2),'9fb6ff',wide*60,wide*.5)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=wide; aim=Vector((cx,0,wide*.42-.6)); cam.location=aim+view*72; cam.rotation_euler=(aim-cam.location).to_track_quat('-Z','Y').to_euler()
sc.cycles.transparent_max_bounces=24; finish(out,(px,int(px*.9)),sm)
