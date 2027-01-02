"""All that a body collides with, as convex pieces: world.pkl = list of (kind, ref, corners (n,3)); parts and wedges too."""
import sys;sys.path.insert(0,'/tmp/w')
import rbx,hull,numpy as np,pickle
p=rbx.Place('/tmp/w/p1.rbxl')
def under(r,tops):
    while r in p.name:
        if p.name[r] in tops: return p.name[r]
        r=p.parent.get(r,-1)
WS=[r for r,c in p.cls.items() if c=='Workspace'][0]
inws={}
def isin(r):
    st=[]
    while r not in inws:
        st.append(r)
        if r==WS: inws[r]=True;break
        r=p.parent.get(r,-1)
        if r<0: inws[r]=False;break
    v=inws[r]
    for x in st: inws[x]=v
    return v
CUBE=np.array([[x,y,z] for x in(-.5,.5) for y in(-.5,.5) for z in(-.5,.5)])
WEDGE=np.array([[-.5,-.5,-.5],[.5,-.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[-.5,.5,.5],[.5,.5,.5]])
c=np.cos(np.arange(12)*np.pi/6)*.5;s=np.sin(np.arange(12)*np.pi/6)*.5
CYL=np.concatenate([np.stack([np.full(12,x),c,s],1) for x in(-.5,.5)])
out=[];cache={};fail=0
for cn in ('Part','WedgePart','MeshPart','SpawnLocation'):
    R,P=p.arr(cn,'CFrame');S=p.arr(cn,'size');cc=p.arr(cn,'CanCollide');refs=p.refs[cn].tolist();T=p.arr(cn,'Transparency')
    sh=p.arr(cn,'shape') ;sh=sh if sh is not None else p.arr(cn,'Shape')
    if cn=='MeshPart': I=p.arr(cn,'InitialSize');D=p.arr(cn,'PhysicalConfigData')
    for i,r in enumerate(refs):
        if not cc[i] or not isin(r): continue
        pcs=None
        if cn=='MeshPart':
            x=D[i]
            if x not in cache:
                try: cache[x]=hull.hulls(x)
                except Exception as e: cache[x]='bad'
            h=cache[x]
            if isinstance(h,str): fail+=1;h=None
            if h is not None: pcs=[v*(S[i]/I[i]) for v in h]
        if pcs is None:
            if cn=='WedgePart': b=WEDGE*S[i]
            elif cn=='Part' and sh is not None and sh[i]==2: m=min(S[i][1],S[i][2]);b=CYL*np.array([S[i][0],m,m])
            else: b=CUBE*S[i]
            pcs=[b]
        for v in pcs: out.append((cn,r,T[i],(v@R[i].T+P[i]).astype('f4')))
print(len(out),'pieces, undecoded',fail)
pickle.dump((out,{r:p.path(r) for r in {o[1] for o in out}}),open('/tmp/w/world.pkl','wb'))
