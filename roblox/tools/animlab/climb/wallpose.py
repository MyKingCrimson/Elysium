"""wallpose.py OUT.json WEAPON : up 2.5 s, rest 1.5, right 1.5, left up 1.5, down 1.5 on a plain wall with bulges"""
import sys,subprocess,json,numpy as np
from scipy.spatial import ConvexHull
L='/home/user/Elysium/roblox/tools/animlab/'
rng=np.random.default_rng(4);H=[]
def box(a,b):return np.array([[x,y,z] for x in(a[0],b[0]) for y in(a[1],b[1]) for z in(a[2],b[2])],float)
H.append(box((-14,-2,0),(14,60,4)));H.append(box((-30,-2,-30),(30,0,0)))
if len(sys.argv)>3 and sys.argv[3]=='bulges':
  for k in range(46):
    c=np.array([rng.uniform(-10,10),rng.uniform(0,40),0.05]);s=np.array([rng.uniform(1,2.4),rng.uniform(.5,1.1),rng.uniform(.15,.4)])
    p=rng.normal(size=(12,3));p/=np.linalg.norm(p,axis=1)[:,None];H.append(c+p*s)
else: # an old wall: courses of stones, some standing out
  y=0.
  while y<44:
    h=rng.uniform(.75,1.15);x=-12+rng.uniform(-1,0)
    while x<12:
      l=rng.uniform(1.2,2.5);out=rng.choice([.04,.08,.2,.3,.38])
      H.append(box((x+.04,y+.04,-out),(x+l-.04,y+h-.04,.1)));x+=l
    y+=h
W=[];R=[]
for i,v in enumerate(H):
    h=ConvexHull(v);q=np.unique(h.equations.round(4),axis=0);q[:,3]*=-1;lo,hi=v.min(0),v.max(0)
    W.append('{n="W",never=false,see=true,b={%s},p={%s}}'%(','.join('%.3f'%t for t in [*lo,*hi]),','.join('%.4f'%t for t in q.ravel())))
    c=v.mean(0);t=[]
    for s in h.simplices:
        a=v[s]
        if np.dot(np.cross(a[1]-a[0],a[2]-a[0]),a[0]-c)<0:a=a[::-1]
        t+=(a-[0,3,-1.55]).ravel().round(3).tolist()
    R.append({'t':t,'c':'#%02x%02x%02x'%tuple(int(j+(i*37%17)-8) for j in(140,134,122))})
T=[];x,y=0.,6.
for vx,vy,s in((0,7,2.5),(0,0,1.5),(-5.5,0,1.5),(3.9,4.9,1.5),(0,-8,1.5),(0,0,.5)):
    for f in range(int(s*60)):x+=vx/60;y+=vy/60;T.append((x,y))
tr=['{%.3f,%.3f,%.3f,%.4f,%.4f,"scale",false},'%(x,y,-1.55,0,1) for x,y in T]
sim=open('/tmp/w/climb/sim.luau').read();ray=sim[sim.index('local GRID'):sim.index('-- push a ball')]
mod=lambda p:open(p).read().replace('--!strict','')
src='BOX='+__import__('box').box(sys.argv[2])+'\nlocal WORLD={'+',\n'.join(W)+'}\ndo local V3=Vector3.new\n'+ray+'\nRAY=raycast end\nTRACK={\n'+'\n'.join(tr)+'\n}\nMODS.ScalePose=function()\n'+mod('/home/user/Elysium/roblox/src/shared/ScalePose.lua').replace('return ScalePose','ScalePose.probe=function(c) return bodies[c] and bodies[c].limbs end return ScalePose')+'\nend\n'+open(L+'climb/pose.luau').read()
open('/tmp/w/climb/wp.luau','w').write(src)
p=subprocess.run(['python3',L+'run.py','/tmp/w/luau/luau','/home/user/Elysium/roblox','/tmp/w/climb/wp.luau',sys.argv[2]],capture_output=True,text=True);o=p.stdout
print('\n'.join(l for l in o.splitlines() if l.startswith('W ')),p.stderr[-800:], '' if 'J[' in o else o[-900:])
k=o.index('J[');fr=json.loads(o[k+1:])
P0=np.array([T[0][0],T[0][1]-3,-1.55])
d=P0-[0,3,-1.55]
for r in R:r['t']=(np.array(r['t']).reshape(-1,3)-d).ravel().round(3).tolist()
json.dump({'weapon':'' if sys.argv[2]=='none' else sys.argv[2],'frames':fr,'rock':R,'looks':[[0,1]]*len(fr)},open(sys.argv[1],'w'))
