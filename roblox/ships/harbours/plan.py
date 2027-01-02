import json
exec(open('/tmp/rw/solid.py').read())
from scipy import ndimage as nd
HULL={'S':(105,45,4.8),'M':(156,45,11.2),'G':(273,84,21.7)} # length, beam, draft of the largest in each class
CLEAR={'S':3.5,'M':4,'G':3.4}; SWELL={'dalbry':9,'stormwall':9} # open coasts: the trough of a wave leaves that much less water
COUNT={'S':5,'M':4,'G':2}
G={}
for l in open('/tmp/rw/seagrid.txt'):
    if not l.startswith('G '): continue
    f=l.split(); G.setdefault(f[1],[float(f[2]),float(f[3]),[]])[2].append([list(map(float,c.split(','))) for c in f[4:]])
S=10
def grid(name):
    x0,z0,a=G[name]; a=np.array(a); # z,x,3 at 20
    b=nd.zoom(a,(2,2,1),order=1,grid_mode=True,mode='nearest'); return x0,z0,b
def rectcells(x,z,yaw,L,B):
    fx,fz=-np.sin(yaw),-np.cos(yaw); n=int(L/S)+1; m=int(B/S)+1
    a=np.linspace(-L/2,L/2,n+1); c=np.linspace(-B/2,B/2,m+1); A,C=np.meshgrid(a,c)
    return x+fx*A-fz*C, z+fz*A+fx*C
def plan(name,x0,z0,ok,openm,desk,way=None):
    """ok[cls] bool free-and-deep map"""
    nz,nx=ok['S'].shape; out={}; taken=np.zeros((nz,nx),bool); note=[]
    X=x0+(np.arange(nx)+.5)*S; Z=z0+(np.arange(nz)+.5)*S; XX,ZZ=np.meshgrid(X,Z); D=np.hypot(XX-desk[0],ZZ-desk[1])
    for c in 'SMG':
        L,B,dr=HULL[c]; free=ok[c]
        edt=nd.distance_transform_edt(np.pad(free,1,constant_values=True))[1:-1,1:-1]*S
        lane=edt>B/2+4; lab,_=nd.label(lane); good=set(np.unique(lab[openm&lane]))-{0}
        if way and c in way: # the way out may need more water than the berth
            e2=nd.distance_transform_edt(np.pad(way[c],1,constant_values=True))[1:-1,1:-1]*S; l2=e2>B/2+4; lab,_=nd.label(l2); good=set(np.unique(lab[openm&l2]))-{0}
        sea=np.isin(lab,list(good))
        res=[]; order=np.argsort(D,axis=None); last=None
        for o in order:
            j,i=np.unravel_index(o,D.shape)
            if D[j,i]>1500 or len(res)>=COUNT[c]: break
            if not sea[j,i]: continue
            best=None
            for k in range(16):
                yaw=-np.pi+k*np.pi/8
                def clear(extra,wide,f):
                    px,pz=rectcells(X[i]+(-np.sin(yaw))*extra,Z[j]+(-np.cos(yaw))*extra,yaw,L+10,B+wide)
                    ii=((px-x0)/S).astype(int); jj=((pz-z0)/S).astype(int)
                    if (ii<0).any() or (jj<0).any() or (ii>=nx).any() or (jj>=nz).any(): return False
                    return f[jj,ii].all()
                if not clear(0,10,free) or not clear(0,24,~taken): continue
                run=0
                while run<400 and clear(run+20,6,free): run+=20
                if run>=60 and (best is None or run>best[0]): best=(run,yaw)
            if best:
                run,yaw=best; res.append((round(float(X[i])),round(float(Z[j])),round(float(yaw),2),run,round(float(D[j,i]))))
                px,pz=rectcells(X[i],Z[j],yaw,L+16,B+16); taken[((pz-z0)/S).astype(int).clip(0,nz-1),((px-x0)/S).astype(int).clip(0,nx-1)]=True
        out[c]=res
        print('  ',c,res)
    return out
DESK={'hearthholm':(-6657,5244),'sirens_end':(4672,-3457),'dalbry':(-13515,-5945),'stormwall':(-18175,-4955),'fishing_bay':(346,-2552),'ferry_isle':(15645,-4265),'ashenfell':(3085,-13425)}
RES={}
if __name__=='__main__':
  for n,desk in DESK.items():
    x0,z0,a=grid(n); nz,nx=a.shape[:2]; bed,low,sh=a[...,0].copy(),a[...,1],a[...,2]
    if n=='sirens_end':
        XX,ZZ=np.meshgrid(x0+(np.arange(nx)+.5)*S,z0+(np.arange(nz)+.5)*S); m=(XX>4700)&(XX<5300)&(ZZ>-3940)&(ZZ<-2900); bed[m]=np.minimum(bed[m],-30); 
    l0=float(np.median(low)); print(n,'low',low.min(),low.max())
    near=float(low[int((desk[1]-z0)/S),int((desk[0]-x0)/S)])
    bands=[(near-HULL[c][2]-1.5,10) for c in 'SMG']
    X,Z,B,who=solid(x0,x0+nx*S,z0,z0+nz*S,bands,S)
    ok={c:(low-bed>HULL[c][2]+CLEAR[c]+SWELL.get(n,0))&~B[k] for k,c in enumerate('SMG')}
    way=None
    if n=='sirens_end':
        for up in (2,4,6,8,10,12):
            way={'G':(low+up-bed>HULL['G'][2]+3.4)&~B[2]}; print('exit with',up,'studs more'); RES[n]=plan(n,x0,z0,ok,sh>600,desk,way)
            if RES[n]['G'][0][4]<600: break
    else: RES[n]=plan(n,x0,z0,ok,sh>min(600,np.percentile(sh,90)),desk)
  json.dump(RES,open('/tmp/rw/upper.json','w'))
