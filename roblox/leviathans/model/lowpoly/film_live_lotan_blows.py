"""python3 film_live_lotan_blows.py tail|sweep|coil|grip|bolt|deck k [pictures]   painted stills of Lotan's three other blows, moved by LeviathanLiving itself. The ship lies at (27,-13), seen from the side or from its deck."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import os,math,numpy as np; from PIL import Image
SC_,K=sys.argv[1],float(sys.argv[2]); ONLY=eval(sys.argv[3]) if len(sys.argv)>3 else None
import move_lotan as real; from live import run,joint; V=lambda *a:np.array(a,float)
SHIP=V(27,-13); ROOT=V(-3.5,3,0); X,Z=-(SHIP[1]-3)*30,-(SHIP[0]+3.5)*30; YAW=math.radians(205); WIND=dict(tail=5.2,coil=5.4,bolt=3.2)
H_=YAW                                                                       # drawn ahead is -Z, so the heading is the same number in the game
SIDE=((40,-78,8.),(9,-3,16.),30); aw=V(math.cos(-.49),math.sin(-.49)); DECK=((SHIP[0]+5.2,SHIP[1]-2.9,2.3),(SHIP[0]-9,SHIP[1]+6.5,8.),17)
DECK=((SHIP[0]+5.2,SHIP[1]-2.9,2.3),(SHIP[0]-9,SHIP[1]+6.5,11.6),14)
SC=dict(tail=dict(e=[-2.5,-1.,-.25,.03,.45,1.5],cam=((52,-58,10.),(13,-7,14.),28)),coil=dict(e=[-2.3,-.7,.03,.75,2.9,3.75],cam=((49,-3.5,9.5),(21,-13.,10.),19)),grip=dict(e=[-.1,.8,2.9],cam=((38.5,-9.,7.6),(25.5,-13.3,1.6),23)),sweep=dict(e=[-.2,-.05,.32],cam=((43,-27,6.),(24,-11,7.),24)),bolt=dict(e=[-2.,-.95,-.45,.04,.35,1.5],cam=((46,-62,6.),(11,-3,17.),27)),deck=dict(e=[-1.,-.6,-.35],cam=DECK))
def spot(E,A,L,p):
    f=V(*A)-V(*E); f/=np.linalg.norm(f); r=np.cross(f,V(0,0,1)); r/=np.linalg.norm(r); u=np.cross(r,f); d=V(*p)-V(*E); k=L/36/(d@f); return .5+k*(d@r),.5-k*(d@u)*16/9
def strike(p,x,y):
    """the bolt out of the cloud down onto the mast, drawn over the picture, with the light it throws on the water round the ship"""
    from PIL import ImageDraw,ImageFilter; im=Image.open(p).convert('RGB'); W,H=im.size; S=3; L=Image.new('L',(W*S,H*S)); d=ImageDraw.Draw(L); r=np.random.default_rng(7)
    def arc(a,b,n,w,br):
        c=b-a; m=V(-c[1],c[0]); off=np.cumsum(r.normal(0,.045,n+1)); f=np.linspace(0,1,n+1); off-=off[0]+(off[-1]-off[0])*f; q=a+c*f[:,None]+m*off[:,None]
        for k,(u,v) in enumerate(zip(q[:-1],q[1:])):
            d.line([tuple(u),tuple(v)],fill=255,width=max(1,int(w*S*H/1080*(1-.35*k/n))))
            if br and k%4==2: g=c/np.linalg.norm(c)*H*S*r.uniform(.10,.24); t=r.choice([-1,1])*r.uniform(.5,1.); arc(v,v+V(g[0]*math.cos(t)-g[1]*math.sin(t),g[0]*math.sin(t)+g[1]*math.cos(t)),8,w*.4,0)
    arc(V(x+.035,-.02)*(W*S,H*S),V(x,y-.012)*(W*S,H*S),30,5.,1); B=L.resize((W,H),Image.LANCZOS); g=lambda s:np.asarray(B.filter(ImageFilter.GaussianBlur(H*s)),'f')/255
    yy,xx=np.mgrid[:H,:W]; pool=np.exp(-((xx/W-x)/.10)**2-((yy/H-y)/.03)**2)*(yy/H>y-.03); a=np.asarray(im,'f')/255; k=g(.0005)*1.1+g(.006)*1.6+g(.03)*2.6; Image.fromarray((np.clip(a*(1+1.3*pool[...,None])+k[...,None]*V(.80,.86,1.),0,1)*255).astype('uint8')).save(p)
s=SC[SC_]; ids=['tail','coil','bolt'] if SC_=='deck' else [dict(grip='coil',sweep='tail').get(SC_,SC_)]*len(s['e']); R=[]
for id in (ids if SC_=='deck' else ids[:1]):
    w=WIND[id]; es=[s['e'][ids.index(id)]] if SC_=='deck' else s['e']
    R+=run([14+w+e for e in es],f'if f==0 then a:stage("measure",t) end if f==60*14 then a:windup("{id}",{X},{Z},{w},t,{H_}) end',look=f'return vector.create({X},0,{Z})',seed=11)
M0=np.eye(4); M0[:3,3]=ROOT*30
WHO='/tmp/g/out2'; import pose,json,bpy
sys.argv=['x','lotan','pre']; os.chdir('/tmp/g/o2'); import film,dread
from mathutils import Matrix
J=json.load(open(f'{WHO}/lotan/bones.json')); SP=[b['n'] for b in J['bones'] if b['n'][0]=='S' and b['n'][1].isdigit()]; HH={b['n']:np.array(b['h'],float) for b in J['bones']}
film.mv=real; st=real.stage(K); E,A,LENS=s['cam']; sea=film.Sea(st['pal'],E,A,st['h']); sea.P=np.array(sea.P,float); sea.P[-1]=sea.P[-1]*.35+sea.P[-2]*.3; film.SPR=(.62,.68,.76); sp=film.Spray(); im=[]; SM=bpy.data.materials.new('spark'); SM.use_fake_user=True; SM.use_nodes=True; SM.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(.60,.70,1.,1); SM.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=2.2; spark=bpy.data.objects.new('spark',bpy.data.meshes.new('spark')); bpy.context.collection.objects.link(spark); hull=bpy.data.objects['hull']; ob=[(o,{k:z[k] for k in z.files}) for o in pose.show('lotan',None,1/30) for z in [np.load(f'{WHO}/lotan/{o.name.split(".")[0]}.npz')]]
for i,(t,mode,D) in enumerate(R):
    if ONLY is not None and i not in ONLY: continue
    D={n:M0@m for n,m in D.items()}; e=s['e'][i]; id=ids[i]; bpy.data.orphans_purge(do_recursive=True)
    for o,z in ob:
        P,N=pose.bend(z,D); me=o.data; me.vertices.foreach_set('co',(P/30).astype('f').ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update(); o.hide_render=bool(P[:,2].max()<-120)
    q=np.array([(D[n]@np.r_[HH[n],1])[:3]/30 for n in SP]); S=[]
    for k,(a,b) in enumerate(zip(q[:-1],q[1:])):
        if (a[2]<0)!=(b[2]<0): f=a[2]/(a[2]-b[2]); S.append((*(a+(b-a)*f)[:2],*((3.8,3.4,7.) if k<24 else (2.5,2.3,6.))))
    wave=[(x,y,2.2,.12) for x,y,*_ in S[:4]]; hit=V(*SHIP); rg=np.random.default_rng(3+i); PP,SZ,VV=[],[],[]
    def add(P,z,v): PP.append(P); SZ.append(np.broadcast_to(z,(len(P),)).astype(float)); VV.append(np.broadcast_to(v,(len(P),3)).astype(float))
    if 0<e<2.4 and id!='bolt':                                                     # one heavy column, one ring, rain that comes late
        big=1.15 if id=='tail' else .2; xy=lambda u:hit; wave.append((*hit,4+12*e,(.24 if id=='tail' else .06)*math.exp(-e*.5)))
        P,z,v=film.Drops([(0,.30,int(15000*big),xy,1.1*big,21.*big**.4,2.4,.15),(.01,.32,int(17000*big),xy,2.6*big,15.*big**.4,3.4,.14),(.02,.25,int(13000*big),xy,4.2*big,11.,4.6,.11),(.05,.35,int(8000*big),xy,6.*big,5.5,11.,.08)],seed=5).at(.10+e); add(P,np.minimum(z*rg.lognormal(0,.55,len(P)),.11 if SC_ in('sweep','grip') else .2),v)
    if id in('tail','coil') and e<(.35 if id=='tail' else 3.3):                    # it runs off her backs in sheets that tear
        for a,b in zip(q[28:-1],q[29:]):
            if min(a[2],b[2])<-1 and max(a[2],b[2])<1.5: continue
            for _ in range(3 if id=='tail' else 5):
                u=rg.random(); o=a+(b-a)*u; o[:2]+=rg.normal(0,.55,2); w=rg.uniform(.07,.3); d=(b-a)[:2]; d=d/max(np.linalg.norm(d),.3); n=int(420*w/.3*min(1,max(o[2],0)/3)); 
                if n<8: continue
                f=rg.random(n)**1.25; x=rg.normal(0,1,n)*w*(1+.8*f); add(np.c_[o[0]+d[0]*x,o[1]+d[1]*x,o[2]*(1-f)],.021*rg.lognormal(0,.5,n)*(1.3-f*.7),V(0,0,-170))
    if PP: sp.set(np.concatenate(PP),np.concatenate(SZ),np.concatenate(VV))
    elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    if spark.data.polygons: old=spark.data; spark.data=bpy.data.meshes.new('spark'); spark.data.materials.append(SM); bpy.data.meshes.remove(old)
    if id=='bolt' and -1.35<e<.6:                                                  # the same lines as LeviathanLiving.sparks
        last=next((k for k in range(2,30) if q[k][2]<0),30); ss=lambda a,b,x:float(np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1))); hs=lambda n:(math.sin(n*127.1+311.7)*43758.5453)%1; front=last-(last-3)*ss(-1.35,-.55,e)**.8; pts=[]
        for k in range(3,last+1):
            M=D[SP[k-1]][:3,:3]
            for s_ in (1,2):
                h_=hs(k*3.1+s_*7.7); p0=q[k-1]+(q[k]-q[k-1])*(0 if s_==1 else .5); pts.append((p0-M@V(0,0,1)*(148-k)/30-M@V(0,1,0)*((11 if (k+s_)%2==0 else -11)+92*(h_-.5))/30,float(np.clip(k+.5*s_-front,0,1))*(1-ss(.12,.7,e))))
        vs,fs=[],[]; cam=V(*E)
        for (a,_),(b,k_) in zip(pts[:-1],pts[1:]):
            if k_<.05: continue
            d=b-a; w=np.cross(d,cam-a); w/=np.linalg.norm(w); w*=.075*(.4+.6*k_); n=len(vs); vs+=[a-w,a+w,b+w,b-w]; fs.append((n,n+1,n+2,n+3))
        me=bpy.data.meshes.new('spark'); me.from_pydata([tuple(v) for v in vs],[],fs); me.materials.append(SM); spark.data=me
    c=dict(st['c']); c['surf']=[(x,y,a*.8,b*.8,h) for x,y,a,b,h in S[:1]]; c['mist']=0.; c['fw']=.55; c['run']=.35; c['fog']=(100,330,11,1.5); c['t']=t; c['rs']=1000+i; c['exp']=2.5 if SC_=='grip' else 1.35; sea.set(t,wave)
    lift=float(film.seaz(np.array(SHIP[0]),np.array(SHIP[1]),t,1.35))*float(film.calm(math.hypot(SHIP[0]-E[0],SHIP[1]-E[1])))
    roll=4 if e<0 else 9
    if id=='coil': lift+=.62*max(0,min(1,(e+1.)/1.1))*(1 if e<3.4 else 0)-(.25 if 3.4<e<4.4 else 0); roll=4 if e<-.1 else 15 if e<.95 else -12 if e<3.4 else 7
    if id=='tail' and e>.2: roll=24; lift-=.2
    hull.matrix_world=Matrix.Translation((SHIP[0],SHIP[1],lift+.05))@Matrix.Rotation(YAW,4,'Z')@Matrix.Rotation(math.radians(roll),4,'X')@Matrix.Scale(.42,4)
    for cm in [o for o in bpy.data.objects if o.type=='CAMERA']: bpy.data.objects.remove(cm)
    bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=st['amb']; bpy.context.view_layer.material_override=None
    if id=='bolt' and -.01<e<.2:
        x0,y1=spot(E,A,LENS,(*SHIP,0.)); c['exp']*=1.3; bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=st['amb']*3.5
    p=f'/tmp/g/fb_{SC_}_{i}.png'; dread.cine(p,E,A,LENS,(int(1920*K),int(1080*K)),c,8); strike(p,x0,y1) if id=='bolt' and -.01<e<.2 else None; im.append(Image.open(p).convert('RGB')); print(SC_,e,mode,flush=True)
n=min(3,len(im)); w,h=im[0].size; sh=Image.new('RGB',(w*n,h*-(-len(im)//n))); [sh.paste(a,(i%n*w,i//n*h)) for i,a in enumerate(im)]; sh.save(f'/tmp/g/fb_{SC_}.jpg',quality=90)
