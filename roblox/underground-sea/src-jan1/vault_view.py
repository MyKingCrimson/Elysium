"""vault_view.py OUT RAWNPZ PICTURE OX OZ T1,T2 W : the roof as the game draws it, laid behind the finished picture of a place by its true depth"""
import sys,os,pickle,math,numpy as np; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from vault_dump import dump
import bpy; from mathutils import Vector,Matrix; from PIL import Image,ImageFilter
OUT,NPZ,PIC,ox,oz,ts,W=sys.argv[1],sys.argv[2],sys.argv[3],float(sys.argv[4]),float(sys.argv[5]),[float(t) for t in sys.argv[6].split(',')],int(sys.argv[7])
d=np.load(NPZ); R=d['R'].astype(float); lens=float(d['lens']); p=d['pos']; im=Image.open(PIC); H=round(W*im.size[1]/im.size[0]); eye=(ox+p[0]*10,-3000+p[2]*10,oz-p[1]*10)
A=pickle.load(open('/tmp/f/vault.pkl','rb')); F,T=dump(eye[0],eye[2],ts); MIST=np.array([9,15,19])/255; FOG=3000; FULL=int(os.environ.get('FULL',3))
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def lin(c): c=np.clip(c,0,1); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def draw(dd): return dd if dd<700 else 700+(dd-700)*.08
mat=bpy.data.materials.new('e'); mat.use_nodes=True; t=mat.node_tree; t.nodes.clear(); o=t.nodes.new('ShaderNodeOutputMaterial'); e=t.nodes.new('ShaderNodeEmission'); v=t.nodes.new('ShaderNodeVertexColor'); v.layer_name='Col'; t.links.new(v.outputs[0],e.inputs[0]); t.links.new(e.outputs[0],o.inputs[0])
def add(name,at,yaw,br,dist,scale=(1,1,1),tip=(0,0),pivot=None,roll=0):
    V,Fc,C=A[name]; f=1-min(draw(dist)/FOG,1); col=lin(MIST+(C*min(br,1)-MIST)*f); me=bpy.data.meshes.new(name); V=V*np.array(scale)
    if pivot is not None: q=V-pivot; M=np.array(Matrix.Rotation(tip[0],3,'X')@Matrix.Rotation(tip[1],3,'Y')); V=q@M.T+pivot
    me.from_pydata(V.tolist(),[],[tuple(int(i) for i in x) for x in Fc]); a=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); a.data.foreach_set('color',np.c_[col,np.ones(len(col))].astype('f').ravel()); me.materials.append(mat); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    ob=bpy.data.objects.new(name,me); ob.matrix_world=Matrix.Translation((at[0],-at[2],at[1]))@Matrix.Rotation(yaw,4,'Z')@Matrix.Rotation(roll,4,'X'); bpy.context.collection.objects.link(ob)
S=bpy.context.scene; S.render.engine='CYCLES'; S.cycles.samples=24; S.cycles.max_bounces=0; S.render.resolution_x=W; S.render.resolution_y=H; S.view_settings.view_transform='Standard'; w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(*lin(MIST),1); S.render.film_transparent=True
c=bpy.data.cameras.new('c'); c.clip_end=30000; c.lens=lens; co=bpy.data.objects.new('c',c); M=Matrix([list(R[i])+[0] for i in range(3)]+[[0,0,0,1]]); co.matrix_world=Matrix.Translation((eye[0],-eye[2],eye[1]))@M; S.camera=co
fw=-R[:,2]; yaw=math.atan2(fw[0],fw[1]); pitch=math.asin(fw[2]); f=W*lens/36; hz=H/2+f*math.tan(pitch); yy,xx=np.mgrid[:H,:W]
D=np.asarray(Image.fromarray(d['D'].astype('f')).resize((W,H),0)); rgba=im.mode=='RGBA'
if rgba: al=np.asarray(im.split()[3].resize((W,H),Image.LANCZOS)).astype(float)/255; base=np.asarray(im.convert('RGB').resize((W,H),Image.LANCZOS)).astype(float)/255
else:
    base=np.asarray(im.convert('RGB').resize((W,H),Image.LANCZOS)).astype(float)/255; m=((D<=1e-3)|(D>300))&(yy<hz-1); al=1-np.asarray(Image.fromarray((m*255).astype('uint8')).filter(ImageFilter.GaussianBlur(.8))).astype(float)/255
zc=-R[:,2]; RY=np.stack([(xx-W/2)/f,-(yy-H/2)/f,-np.ones_like(xx,float)],-1)@R.T; hgt=p[2]+RY[...,2]/np.linalg.norm(RY,axis=-1)*D; water=((yy>=hz)&((D<=1e-3)|(abs(hgt)<.10+.006*D))).astype('f')
if rgba: water*=(1-al)
water=np.asarray(Image.fromarray((water*255).astype('uint8')).filter(ImageFilter.GaussianBlur(1))).astype(float)/255
def mirrored(o_,seed):
    """the same roof seen from under the water, then broken up by a calm swell: long across, thin towards the eye, rougher near by. Stands for the sea thread's mirror (SeaMirror), which draws it in the game"""
    E=bpy.data.objects.new('mir',None); E.scale=(1,1,-1); E.location=(0,0,-6000); bpy.context.collection.objects.link(E)
    for o in bpy.data.objects:
        if o.type=='MESH': o.parent=E
    S.render.filepath=OUT+'_mir.png'; bpy.ops.render.render(write_still=True); m=np.asarray(Image.open(S.render.filepath).convert('RGBA')).astype(float)/255; m=np.maximum(m[...,:3]-MIST,0)*m[...,3:]; m=np.asarray(Image.fromarray((m*255).clip(0,255).astype('uint8')).filter(ImageFilter.GaussianBlur(W/700))).astype(float)/255
    r=np.random.default_rng(seed); below=np.clip((yy-hz)/H,0,1); out=np.zeros((H,W,3)); rip=0
    for j in range(10):
        n=np.zeros((H,W)); 
        for a,b in((26,2.2),(60,5)): nh,nw=max(int(H/b/(W/1000)),4),max(int(W/a/(W/1000)),4); n+=np.asarray(Image.fromarray(r.normal(0,1,(nh,nw)).astype('f')).resize((W,H),Image.BICUBIC))
        dy=(n*(.004+.055*below)*H).astype(int); dx=(n*(.0008+.006*below)*W*r.choice([-1,1])).astype(int); out+=m[np.clip(yy+dy,0,H-1),np.clip(xx+dx,0,W-1)]; rip=rip+np.clip(n,0,3)*(j<3)
    low=np.clip(1-below*1.5,.25,1)**1.5; return out/10*low[...,None]*(.45+.75*np.clip(rip/1.6,0,1.6))[...,None]
for k,q in enumerate(T):
    for o in [o for o in bpy.data.objects if o.type in('MESH','EMPTY')]: bpy.data.objects.remove(o)
    for n,(fid,kind,fx,fz,fy,fd) in enumerate(F,1):
        K='Vault'+'ABC'[int(kind)-1]+'_'; at=(fx,-1560,fz)
        if n>FULL:                                                   # far ones: four light shapes
            for (a,i),v_ in q['Q'].items():
                if a==n: add(f'{K}F{i:02d}',at,fy,v_[0],fd)
            continue
        for (a,i),v_ in q['P'].items():
            if a==n: add(f'{K}P{i:02d}',at,fy,v_[0],fd)
        for (a,i),v_ in q['G'].items():
            if a==n: add(f'{K}G{i:02d}',at,fy,v_[0],fd)
        for (a,i),v_ in q['C'].items():
            if a==n and f'{K}C{i:02d}' in A: pv=A[f'{K}C{i:02d}'][0]; add(f'{K}C{i:02d}',at,fy,v_[0]*1.1,fd,tip=(v_[1],v_[2]),pivot=np.array([pv[:,0].mean(),pv[:,1].mean(),pv[:,2].max()]))
    for s in q['S']: add('Vault_'+s[0],s[1:4],s[4],1,math.dist(s[1:4],eye)*.6,(s[6],s[7],s[8]),roll=s[5])
    S.render.filepath=OUT+f'_{k}_sky.png'; bpy.ops.render.render(write_still=True); sky=np.asarray(Image.open(S.render.filepath).convert('RGBA')).astype(float)/255
    a=sky[...,3:]; rgb=sky[...,:3]
    if rgba: back=np.broadcast_to(MIST,(H,W,3))
    else: back=np.asarray(im.convert('RGB').resize((W//3,H//3)).filter(ImageFilter.MedianFilter(9)).filter(ImageFilter.GaussianBlur(3)).resize((W,H),Image.BICUBIC)).astype(float)/255; back=back*(.25+.75*np.clip(1-(hz-yy)/(H*.10),0,1)**2)[...,None]
    low=np.clip((hz-yy)/(H*.05),0,1)[...,None]; b2=np.maximum(back,MIST); s_=b2*(1-a)+np.maximum(rgb,0)*a+(b2-MIST)*a*.8            # the mist over the water lies in front of it
    bl=Image.fromarray((np.clip(rgb*a,0,1)*255).astype('uint8')); g1=np.asarray(bl.filter(ImageFilter.GaussianBlur(W/320))).astype(float)/255; g2=np.asarray(bl.filter(ImageFilter.GaussianBlur(W/60))).astype(float)/255; s_=s_+np.clip(g1-.12,0,1)*.55+np.clip(g2-.07,0,1)*.45
    REF=mirrored(None,k); S.render.film_transparent=True
    o_=s_*(1-al[...,None])+base*al[...,None]+REF*water[...,None]*1.3*(1-a*(eye[1]>-2500)); np.savez_compressed(OUT+f'_{k}.npz',sky=(np.clip(s_,0,1)*255).astype('uint8'),al=(al*255).astype('uint8'),hz=hz)
    Image.fromarray((np.clip(o_,0,1)*255).astype('uint8')).save(OUT+f'_{k}.png')
print('yaw',math.degrees(yaw),'fields',[(round(x[5]),int(x[1])) for x in F],'body',[len(q['S']) for q in T])
