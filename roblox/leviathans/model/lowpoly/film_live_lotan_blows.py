"""python3 film_live_lotan_blows.py tail|coil|bolt|deck k [pictures]   painted stills of Lotan's three other blows, moved by LeviathanLiving itself. The ship lies at (27,-13), seen from the side or from its deck."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import os,math,numpy as np; from PIL import Image
SC_,K=sys.argv[1],float(sys.argv[2]); ONLY=eval(sys.argv[3]) if len(sys.argv)>3 else None
import move_lotan as real; from live import run,joint; V=lambda *a:np.array(a,float)
SHIP=V(27,-13); ROOT=V(-3.5,3,0); X,Z=-(SHIP[1]-3)*30,-(SHIP[0]+3.5)*30; YAW=math.radians(205); WIND=dict(tail=5.2,coil=5.4,bolt=3.2)
H_=YAW                                                                       # drawn ahead is -Z, so the heading is the same number in the game
SIDE=((40,-78,8.),(9,-3,16.),30); aw=V(math.cos(-.49),math.sin(-.49)); DECK=((SHIP[0]+5.2,SHIP[1]-2.9,2.3),(SHIP[0]-9,SHIP[1]+6.5,8.),17)
SC=dict(tail=dict(e=[-2.4,-1.,-.25,.02,.45,1.5],cam=((52,-66,12.),(14,-5,14.),30)),coil=dict(e=[-2.3,-.7,.05,.75,1.1,4.1],cam=((45.5,-4.5,15.),(23,-14.5,6.),21)),bolt=dict(e=[-2.,-.3,.04,.3,.7,1.8],cam=SIDE),deck=dict(e=[-.9,-.6,-.3],cam=DECK))
def spot(E,A,L,p):
    f=V(*A)-V(*E); f/=np.linalg.norm(f); r=np.cross(f,V(0,0,1)); r/=np.linalg.norm(r); u=np.cross(r,f); d=V(*p)-V(*E); k=L/36/(d@f); return .5+k*(d@r),.5-k*(d@u)*16/9
s=SC[SC_]; ids=['tail','coil','bolt'] if SC_=='deck' else [SC_]*len(s['e']); R=[]
for id in (ids if SC_=='deck' else ids[:1]):
    w=WIND[id]; es=[s['e'][ids.index(id)]] if SC_=='deck' else s['e']
    R+=run([14+w+e for e in es],f'if f==0 then a:stage("measure",t) end if f==60*14 then a:windup("{id}",{X},{Z},{w},t,{H_}) end',look=f'return vector.create({X},0,{Z})',seed=11)
M0=np.eye(4); M0[:3,3]=ROOT*30
WHO='/tmp/g/out2'; import pose,json,bpy
sys.argv=['x','lotan','pre']; os.chdir('/tmp/g/o2'); import film,dread
from mathutils import Matrix
J=json.load(open(f'{WHO}/lotan/bones.json')); SP=[b['n'] for b in J['bones'] if b['n'][0]=='S' and b['n'][1].isdigit()]; HH={b['n']:np.array(b['h'],float) for b in J['bones']}
film.mv=real; st=real.stage(K); E,A,LENS=s['cam']; sea=film.Sea(st['pal'],E,A,st['h']); film.SPR=(.62,.68,.76); sp=film.Spray(); im=[]; hull=bpy.data.objects['hull']; ob=[(o,{k:z[k] for k in z.files}) for o in pose.show('lotan',None,1/30) for z in [np.load(f'{WHO}/lotan/{o.name.split(".")[0]}.npz')]]
for i,(t,mode,D) in enumerate(R):
    if ONLY is not None and i not in ONLY: continue
    D={n:M0@m for n,m in D.items()}; e=s['e'][i]; id=ids[i]; bpy.data.orphans_purge(do_recursive=True)
    for o,z in ob:
        P,N=pose.bend(z,D); me=o.data; me.vertices.foreach_set('co',(P/30).astype('f').ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update(); o.hide_render=bool(P[:,2].max()<-120)
    q=np.array([(D[n]@np.r_[HH[n],1])[:3]/30 for n in SP]); S=[]
    for k,(a,b) in enumerate(zip(q[:-1],q[1:])):
        if (a[2]<0)!=(b[2]<0): f=a[2]/(a[2]-b[2]); S.append((*(a+(b-a)*f)[:2],*((3.8,3.4,7.) if k<24 else (2.5,2.3,6.))))
    wave=[(x,y,2.6,.5) for x,y,*_ in S[:4]]; dr=[]
    hit=V(*SHIP)
    if e>0 and id!='bolt': wave.append((*hit,5+13*e,1.1*math.exp(-e*.5)))
    near=[k for k in range(44,53) if abs(q[k][2])<2.2]
    if id=='tail' and e>-.1 and e<1.2:
        for k in near: dr.append((0,.3,2600,lambda u,p=q[k]:(p[0],p[1]),2.3,11.,6.,.07))
        sp.set(*film.Drops(dr).at(min(.95,max(.18,e+.2))))
    elif id in('tail','coil') and e<.9:                                             # what runs off the limbs that stand up
        rg=np.random.default_rng(3); P_=[]
        for a,b in zip(q[28:-1],q[29:]):
            if min(a[2],b[2])>-1: m=1500; u=rg.random((m,1)); z=rg.random((m,1))**1.5; p=a+(b-a)*u; P_.append(np.c_[p[:,:2]+rg.normal(0,.9,(m,2)),p[:,2:]*(1-z)])
        if P_: P_=np.concatenate(P_); sp.set(P_,np.full(len(P_),.05),np.tile([0,0,-10.],(len(P_),1)))
        elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    c=dict(st['c']); c['surf']=S[:6]; c['mist']=.4; c['fog']=(100,330,11,1.5); c['t']=t; c['rs']=1000+i; c['exp']=1.35; sea.set(t,wave)
    lift=float(film.seaz(np.array(SHIP[0]),np.array(SHIP[1]),t,1.35))*float(film.calm(math.hypot(SHIP[0]-E[0],SHIP[1]-E[1])))
    hull.matrix_world=Matrix.Translation((SHIP[0],SHIP[1],lift+.05))@Matrix.Rotation(YAW,4,'Z')@Matrix.Rotation(math.radians(4 if e<0 else 9),4,'X')@Matrix.Scale(.42,4)
    for cm in [o for o in bpy.data.objects if o.type=='CAMERA']: bpy.data.objects.remove(cm)
    bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=st['amb']; bpy.context.view_layer.material_override=None
    if id=='bolt' and -.01<e<.2: c['exp']*=1.35; c['bolt']=([(*spot(E,A,LENS,(*SHIP,26.)),.02,22)],7)
    if c.get('bolt') is None: c.pop('bolt',None)
    p=f'/tmp/g/fb_{SC_}_{i}.png'; dread.cine(p,E,A,LENS,(int(1920*K),int(1080*K)),c,8); im.append(Image.open(p).convert('RGB')); print(SC_,e,mode,flush=True)
n=min(3,len(im)); w,h=im[0].size; sh=Image.new('RGB',(w*n,h*-(-len(im)//n))); [sh.paste(a,(i%n*w,i//n*h)) for i,a in enumerate(im)]; sh.save(f'/tmp/g/fb_{SC_}.jpg',quality=90)
