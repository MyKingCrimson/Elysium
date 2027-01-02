"""A diver's eye view of any spot of the open sea, built from what the game's own code puts there (spot.py): python3 view.py OUT.jpg X Z YAW DEPTH [scale] [beast:name:ahead:side:up:yaw] ...
Player's camera: 13 studs behind the diver, 70 degrees. Water = the region's own (the tones of the places J to P; Q's far down). Game axes: x, z ground, y up; the drawing has y = -z."""
import sys,math,re,os
import kit; from kit import *
from spot import spot
import places
out,X,Z,YAW,DEPTH=sys.argv[1],*map(float,sys.argv[2:6]); SCA=float(sys.argv[6]) if len(sys.argv)>6 else .5; EXTRA=sys.argv[7:]
places.SC=SCA
ROADS=dict(orchard=(['#dfe0b4','#a6bf98','#648f7a','#3a6358'],125,'#fff6c4',2.9),storm=(['#8a91ac','#585f80','#323852','#181d33'],118,'#c8c6ec',2.2),north=(['#d9e6e4','#9db8bd','#5b808a','#2d4f5b'],125,'#ffffff',2.4),reefs=(['#c6e6da','#78b7b2','#3c7f89','#1a4858'],135,'#ffffff',2.5),south=(['#5f9c8f','#2f6660','#173f3e','#0a2222'],118,'#a8d8c0',2.2),cradle=(['#cfc09a','#968a68','#585a48','#2c352f'],120,'#fff0c8',2.7),bay=(['#d8e2c2','#a5bf9f','#6b8f7b','#456a5d'],118,'#fffbd8',2.7))
NIGHT_=['#1c3346','#102132','#081320','#030810']; LAND=dict(orchard=ramp('#6b6a3c','#8f9058','#b5b078','#d8d09c'),storm=ramp('#2c2f42','#484d64','#6b7088','#9a9fb2'),north=ramp('#5a6b70','#82979a','#abbcb8','#dbe4dc'),reefs=ramp('#83795e','#aca07e','#cfc4a0','#ebe2c0'),south=ramp('#4a4a34','#77704a','#a89a66','#d6c68e'),cradle=ramp('#5a4a34','#84704f','#ad9872','#d2c19a'),bay=ramp('#55583a','#7f8258','#a9a87e','#cfcaa4'))
s=spot(X,Z); s['region']={'sunless':'storm'}.get(s['region'],s['region']); print(s['region'],'ground',s['h'][s['n'],s['n']],len(s['things']),'things',flush=True)
M=places.new(); sys.argv=['x','1','bare']
n,C=s['n'],s['cell']; k=np.arange(-n,n+1)*C; gx,gz=np.meshgrid(s['x0']+k-X,s['z0']+k-Z); P_=np.stack([gx,-gz,s['h']],-1); a,b,c,d=P_[:-1,:-1],P_[:-1,1:],P_[1:,1:],P_[1:,:-1]
T=np.concatenate([np.stack([a,d,b],2).reshape(-1,3,3),np.stack([b,d,c],2).reshape(-1,3,3)]); m=np.linalg.norm(T.mean(1)[:,:2],axis=1)<190; T=T[m]
NL=ramp('#22303a','#364650','#566870','#7f9294'); R=NL if DEPTH>115 else LAND[s['region']]; r_=np.random.default_rng(5); fn=unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]));
if fn[:,2].mean()<0: T=T[:,::-1]; fn=-fn
steep=np.clip((.93-fn[:,2])*4,0,1); tone=.50+.022*r_.normal(size=len(T))+.15*wob(T.mean(1),.022)-.38*steep   # one even tone a facet, as a wedge in Roblox has
col=pal(np.clip(tone,0,1),R); key={tuple(np.round(t.mean(0),3)):c_ for t,c_ in zip(T,col)}
M.add(T,lambda p,x,n_:(pal(np.clip(x[:,0],0,1),R),np.zeros(len(p))),X=np.repeat(tone[:,None,None],3,1),cell=14)
M.build('m')
from mathutils import Matrix
src={}; tris=len(T)
for (kd,x,y,z,yaw,size) in s['things']:
    if kd not in src: src[kd]=make(kd); 
    o,t=src[kd]; tris+=t; q=bpy.data.objects.new('t',o.data); bpy.context.collection.objects.link(q); q.matrix_world=Matrix.Translation((x-X,-(z-Z),y))@Matrix.Rotation(yaw,4,'Z')@Matrix.Scale(size,4)
for o,_ in src.values(): bpy.data.objects.remove(o)
print('triangles round the diver',tris,'kinds',len(src),flush=True)
kit.R_=places.R_=np.random.default_rng(3)
y_=math.radians(YAW); F=V(math.sin(y_),-math.cos(y_)*-1,0); F=V(math.cos(y_),math.sin(y_),0); S_=V(-F[1],F[0],0); at=V(0,0,-DEPTH); M=Mesh()
fish=dict(orchard=('#e9d9a0','#8d9568'),storm=('#b9c0d8','#5a6080'),north=('#eef2ea','#8fa6a8'),reefs=('#f3c983','#c77a48'),south=('#e6c478','#7a6a3a'),cradle=('#ecd9a6','#a08a5a'),bay=('#eef0dc','#94a694'))[s['region']]
for f,sd,up,cnt,sp in ((52,20,4,70,(9,9,3)),(80,-30,14,60,(10,10,4)),(34,-15,-4,26,(5,5,2))): shoal(M,at+F*f+S_*sd+V(0,0,up),cnt,sp,*fish,1.5,y_+1.2)
M.build('f')
for e in EXTRA:
    if e.startswith('ship:'):   # a moored hull overhead: only shows where the water ends
        _,f,sd,yw=e.split(':'); M=Mesh(); q=places.hull(M,turn(YAW+float(yw)),tuple(at+F*float(f)+S_*float(sd)+V(0,0,DEPTH-1.5)),74,22,15,ramp('#2e211b','#5b4030','#8a6446','#b98f66'),8); M.build('ship'); continue
    _,nm,f,sd,up,yw=e.split(':'); sys.argv=['x','1','bare']; beast(nm,tuple(at+F*float(f)+S_*float(sd)+V(0,0,float(up))),YAW+float(yw),0,0,1.)
sys.argv=['x','1','bare']; swim(tuple(at),YAW,-8)
cols,far,beam,sun=ROADS[s['region']]; dark=float(np.clip((DEPTH-70)/100,0,1)); mixh=lambda a,b,t:'#%02x%02x%02x'%tuple(int(int(a[i:i+2],16)*(1-t)+int(b[i:i+2],16)*t) for i in (1,3,5)); cols=[mixh(a,b,dark) for a,b in zip(cols,NIGHT_)]
waterize(cols,far,55); cam=at-F*11+S_*5+V(0,0,3.6); look=at+F*10+V(0,0,.6)
places.picture('Z',cols,tuple(cam),tuple(look),18,None if dark>.5 else (beam,9,.22),('#fff7cf',80,2.0),('#0c2226',.45),.85-.25*dark,sun*(1-.5*dark),'#fff3d8',(36,0,24+YAW))
from PIL import Image
im=Image.open('/tmp/sa/place_Z.jpg'); im.save(out,quality=93); print(out,im.size)
