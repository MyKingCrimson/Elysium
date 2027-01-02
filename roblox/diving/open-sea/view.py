"""A diver's eye view of any spot of the open sea, built from what the game's own code puts there (spot.py): python3 view.py OUT.jpg X Z YAW DEPTH [scale] [beast:name:ahead:side:up:yaw] ...
Player's camera: 13 studs behind the diver, 70 degrees. Water = the region's own (the tones of the places J to P; Q's far down). Game axes: x, z ground, y up; the drawing has y = -z."""
import sys,math,re,os
import kit; from kit import *
kit.LIES={'drift','ripples','mounds','gravel','pebbles','shells','tuft','stars','crab','flatfish','clam'}
from spot import spot
import places,surf
out,X,Z,YAW,DEPTH=sys.argv[1],*map(float,sys.argv[2:6]); SCA=float(sys.argv[6]) if len(sys.argv)>6 else .5; EXTRA=sys.argv[7:]
places.SC=SCA
ROADS=dict(orchard=(['#dfe0b4','#a6bf98','#648f7a','#3a6358'],125,'#fff6c4',2.9),storm=(['#8a91ac','#585f80','#323852','#181d33'],118,'#c8c6ec',2.2),north=(['#d9e6e4','#9db8bd','#5b808a','#2d4f5b'],125,'#ffffff',2.4),reefs=(['#c6e6da','#78b7b2','#3c7f89','#1a4858'],135,'#ffffff',2.5),south=(['#5f9c8f','#2f6660','#173f3e','#0a2222'],118,'#a8d8c0',2.2),cradle=(['#cfc09a','#968a68','#585a48','#2c352f'],120,'#fff0c8',2.7),sunless=(['#39505a','#22363f','#12222a','#080f14'],112,'#9fb4bc',1.5),bay=(['#d8e2c2','#a5bf9f','#6b8f7b','#456a5d'],118,'#fffbd8',2.7))
NIGHT_=['#1c3346','#102132','#081320','#030810']; LAND=dict(sunless=ramp('#2b3236','#454d50','#666d6c','#8e9289'),orchard=ramp('#6f6c4c','#918d65','#b4ae86','#d6cda6'),storm=ramp('#2c2f42','#484d64','#6b7088','#9a9fb2'),north=ramp('#5a6b70','#82979a','#abbcb8','#dbe4dc'),reefs=ramp('#83795e','#aca07e','#cfc4a0','#ebe2c0'),south=ramp('#4a4a34','#77704a','#a89a66','#d6c68e'),cradle=ramp('#5c5244','#837459','#aa9a79','#cfc1a1'),bay=ramp('#55583a','#7f8258','#a9a87e','#cfcaa4'))
s=spot(X,Z); surf.COAST[0]=s['region']; DEPTH=DEPTH if DEPTH>=30 else -s['h'][s['n']-1:s['n']+2,s['n']-1:s['n']+2].max()-DEPTH
print(s['region'],'ground',s['h'][s['n'],s['n']],len(s['things']),'things',flush=True)
places.new(); M=Mesh(); sys.argv=['x','1','bare']
n,C=s['n'],s['cell']; k=np.arange(-n,n+1)*C; gx,gz=np.meshgrid(s['x0']+k-X,s['z0']+k-Z); P_=np.stack([gx,-gz,s['h']],-1); a,b,c,d=P_[:-1,:-1],P_[:-1,1:],P_[1:,1:],P_[1:,:-1]
T=np.concatenate([np.stack([a,d,b],2).reshape(-1,3,3),np.stack([b,d,c],2).reshape(-1,3,3)]); m=np.linalg.norm(T.mean(1)[:,:2],axis=1)<190; T=T[m]
NL=ramp('#22303a','#364650','#566870','#7f9294'); R=NL if DEPTH>115 else LAND[s['region']]; r_=np.random.default_rng(5); fn=unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]));
if fn[:,2].mean()<0: T=T[:,::-1]; fn=-fn
steep=np.clip((.93-fn[:,2])*4,0,1); NL=ramp('#22303a','#364650','#566870','#7f9294'); dusk=lambda z:np.clip((-z-95)/40,0,1)
def tone_(P,st=0.): return np.clip(.5+.13*wob(P,.022)-.38*st,0,1)
def earth(P,t): k=dusk(P[:,2])[:,None]; return pal(t,R)*(1-k)+pal(t,NL)*k
R=LAND[s['region']]; tone=tone_(T.mean(1)*V(1,1,0),steep)+.012*r_.normal(size=len(T)); flat=earth(T.mean(1),np.clip(tone,0,1))      # one even tone a facet, as a wedge in Roblox has
GROUND={'storm':'grit','north':'grit'}.get(s['region'],'sand'); paint_=lambda p,x,n_:(np.clip(x[:,:3]*1.55,0,1.3),np.zeros(len(p))); nigh=(dusk(T.mean(1)[:,2])>.5)|(s['region']=='sunless'); M.pick=True
for w_ in (False,True):
    if (nigh==w_).any(): g_=lambda p,x,n_:paint_(p,x,n_); g_.surf='silt' if w_ else GROUND; M.add(T[nigh==w_],g_,X=np.repeat(flat[nigh==w_][:,None,:],3,1),cell=99)
M.build('m')
from mathutils import Matrix
src={}; tris=len(T); SKINS={k:f() for k,f in kit.SKIN.items()}; SOFT={k:kit.rounded(q) for k,q in SKINS.items() if k!='gravel'}; M=Mesh(); M.pick=True; parts=len(T)*2
def upon(gx,gz): n_=unit(V(-gx,gz,1)); x=unit(V(1,0,gx)); return np.stack([x,np.cross(n_,x),n_],1)                      # lies on the slope
for (kd,x,y,z,yaw,size,lean,gx,gz,col_,bx,by,bz) in s['things']:
    at_=V(x-X,-(z-Z),y); cy,sy=math.cos(yaw),math.sin(yaw); Ry=np.array([[cy,-sy,0],[sy,cy,0],[0,0,1]]); cl,sl=math.cos(lean),math.sin(lean); Rm=Ry@np.array([[1,0,0],[0,cl,sl],[0,-sl,cl]]); parts+=1
    if kd in kit.LIES: Rm=upon(gx,gz)@Ry
    if kd in SKINS:
        Q=SKINS[kd]*size@Rm.T+at_; t=Q.mean(1); g=earth(t,np.clip(tone_(np.repeat((at_*V(1,1,0))[None],len(t),0),0)+.035+(.03 if kd=='gravel' else .006)*r_.normal(size=len(t)),0,1)); g_=lambda p,x_,n_:paint_(p,x_,n_); g_.surf='silt' if dusk(np.array([at_[2]]))[0]>.5 or s['region']=='sunless' else 'grit' if kd=='gravel' else GROUND; M.add(Q,g_,X=np.repeat(g[:,None,:],3,1),soft=SOFT[kd]@Rm.T if kd in SOFT else None,cell=99); tris+=len(Q); continue
    ky=kd+col_
    if ky not in src:                                                                     # a plain one wears one colour and the sand's own grain
        was=kit.KIT[kd]
        if col_!='-': C4=(col_,)*4; kit.KIT[kd]=((kit.fans(C4) if kd.startswith('fan') else kit.corals(C4,C4)),was[1])
        src[ky]=make(kd); src[ky][0].name='src_'+ky; kit.KIT[kd]=was
    o,t=src[ky]; tris+=t; q=bpy.data.objects.new('t',o.data); bpy.context.collection.objects.link(q); q.matrix_world=Matrix([[*(Rm*size*np.array([bx,bz,by]))[i],at_[i]] for i in range(3)]+[[0,0,0,1]])
import re as _re                                                                       # the small lights of the deep, as DiveStrew puts them on
_g=_re.search(r'Glints = \{.*?\n(.*?)\n\t\},',open(os.path.dirname(os.path.abspath(kit.__file__))+'/../DiveConfig.lua').read(),_re.S)[1]; GL={k:[tuple(map(float,q.split(','))) for q in _re.findall(r'\{ ([-\d., ]+) \}',v)] for k,v in _re.findall(r'(\w+) = \{ (.*) \},',_g)}; GC=dict(_re.findall(r'(\w+) = hex\("(#\w+)"\)',_re.search(r'Glint = \{(.*?)\}',open(os.path.dirname(os.path.abspath(kit.__file__))+'/../theme_dive.lua.txt').read())[1]))
for (kd,x,y,z,yaw,size,lean,gx,gz,col_,bx,by,bz) in s['things']:
    for q in GL.get(kd,()):
        cy,sy=math.cos(yaw),math.sin(yaw); cl,sl=math.cos(lean),math.sin(lean); Rm=np.array([[cy,-sy,0],[sy,cy,0],[0,0,1]])@np.array([[1,0,0],[0,cl,sl],[0,-sl,cl]]); c=V(x-X,-(z-Z),y)+Rm@V(q[0],-q[2],q[1])*size; rr=q[3]*size/2; rgb=V(*hx(GC[kd]))
        rock(M,c,(rr,rr,rr),lambda p,x_,n_:(np.repeat(rgb[None],len(p),0),np.full(len(p),1.)),.3)
M.build('skin')
for o,_ in src.values(): bpy.data.objects.remove(o)
print('triangles round the diver',tris,'parts',parts,'kinds',len(src),flush=True)
kit.R_=places.R_=np.random.default_rng(3)
y_=math.radians(YAW); F=V(math.sin(y_),-math.cos(y_)*-1,0); F=V(math.cos(y_),math.sin(y_),0); S_=V(-F[1],F[0],0); at=V(0,0,-DEPTH); M=Mesh()
from spot import life                                                                # what swims here is what the game's own code has here
SH=np.load('/tmp/of/life2.npz'); SECOND=float(os.environ.get('SECOND',40)); A_=V(X,-DEPTH,Z); g2=lambda P:np.stack([P[...,0]-X,-(P[...,2]-Z),P[...,1]],-1); cnt=jel=0
def body(nm,Rm,p,sc,col,glow=0.):
    d=SH[nm]; P=d[:,0]*sc; Q=g2(P@Rm.T+p).reshape(-1,3,3); C=np.clip(d[:,1]*col,0,1).reshape(-1,3,3); M.add(Q,lambda a_,x,n_:(x[:,:3],np.full(len(a_),glow)),X=C,cell=9)
cam_=at-F*12+S_*-8+V(0,0,4.2)
for w in life(X,-DEPTH,Z,SECOND):
    if w[0]=='J':
        if jel<20:
            jel+=1; j=V(*map(float,w[1:4])); rr=float(w[4]); c=V(*hx(('#63F0DD','#A98CFF','#FF86A8')[int(float(w[5]))-1])); dp=V(*hx('#12303F')); I3=np.eye(3)
            for nm,k,up,mx,gl in (('JellyBell',1.,0,.58,.25),('JellyBell',.6,.3,.15,.6),('JellyArms1',.75,-.9,.25,.3),('JellyArms2',.65,-1.8,.4,.25),('JellyArms3',.5,-2.6,.55,.2)): body(nm,I3,j+V(0,up*rr,0),V(1,.62 if 'Bell' in nm else 1.,1)*2*rr*k/SH[nm+'_size'],c*(1-mx)+dp*mx,gl)
        continue
    v=np.array(w[1:13],float); Rm=v[:9].reshape(3,3).T; cnt+=1
    for h_ in (A_,V(cam_[0]+X,cam_[2],Z-cam_[1])):                                      # they part before a diver, as in the game
        aw=v[9:]-h_; fa=np.linalg.norm(aw)
        if w[0]=='F' and fa<15: v[9:]+=aw*((1-fa/15)**1.6*11/max(fa,.1))
    if w[0]=='F': z=np.array(w[13:16],float); c=hx('#%02x%02x%02x'%tuple(int(round(float(q)*255)) for q in w[16:19])); body('Fish',Rm,v[9:],z/SH['Fish_size'],c*.95,.35 if w[19]=='1' else 0.)
    else: body(w[13],Rm,v[9:],float(w[14]),np.ones(3))
print('fish meshes and animals',cnt,flush=True); M.build('f')
for e in EXTRA:
    if e.startswith('ship:'):   # a moored hull overhead: only shows where the water ends
        _,f,sd,yw=e.split(':'); M=Mesh(); q=places.hull(M,turn(YAW+float(yw)),tuple(at+F*float(f)+S_*float(sd)+V(0,0,DEPTH-1.5)),74,22,15,ramp('#2e211b','#5b4030','#8a6446','#b98f66'),8); M.build('ship'); continue
    _,nm,f,sd,up,yw=e.split(':'); sys.argv=['x','1','bare']; beast(nm,tuple(at+F*float(f)+S_*float(sd)+V(0,0,float(up))),YAW+float(yw),0,0,1.)
sys.argv=['x','1','bare']
if not os.environ.get('ALONE'): swim(tuple(at),YAW,-8)   # ALONE=1: the sea without the stand-in diver
cols,far,beam,sun=ROADS[s['region']]; dark=float(np.clip((DEPTH-70)/100,0,1)); mixh=lambda a,b,t:'#%02x%02x%02x'%tuple(int(int(a[i:i+2],16)*(1-t)+int(b[i:i+2],16)*t) for i in (1,3,5)); cols=[mixh(a,b,dark) for a,b in zip(cols,NIGHT_)]
surf.waterize_all(places,cols,far,55); cam=cam_; look=at+F*14+S_*3+V(0,0,-.2)
KEY=chr(0x4e00+os.getpid()%9000); places.picture(KEY,cols,tuple(cam),tuple(look),18,None if dark>.5 or s['region']=='sunless' else (beam,9,.22),('#fff7cf',80,2.0),('#0c2226',.45),.85-.25*dark,sun*(1-.5*dark),'#fff3d8',(36,0,24+YAW))
from PIL import Image
im=Image.open(f'/tmp/sa/place_{KEY}.jpg'); im.save(out,quality=93); print(out,im.size)
