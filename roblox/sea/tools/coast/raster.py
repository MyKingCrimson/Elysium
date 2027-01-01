"""Heights and colours of the playtest file's land and buildings on a grid of 8 studs."""
import sys; sys.path.insert(0,'/root/w')
from rbx import Place
import numpy as np
p=Place('/root/w/pt/p.rbxl')
ws=[r for r,c in p.cls.items() if c=='Workspace'][0]
m=[k for k in p.kids[ws] if p.name[k]=='ElysiumMap'][0]
import re
TREE=re.compile('wood|forest|pine|grove|plume|vine|grass|tree|locations|safezone|greatfive|water|orchard',re.I)
def desc(r):
    st=[r];o=[]
    while st:
        x=st.pop();o.append(x);st+=p.kids.get(x,[])
    return o
kind={}
for k in p.kids[m]:
    n=p.name[k]
    g=1 if n in('Ground','TimberCampGround') else 2
    if g==2 and TREE.search(n) : print('left out',n,len(desc(k))); continue
    for r in desc(k): kind[r]=g
for k in p.kids[ws]:
    if p.name[k] in('HearthholmStables',): 
        for r in desc(k): kind[r]=2
LAND=re.compile('^(rib[123]|vert|hall|titan|skull)__')
C=8; X0,Z0=-18400,-15000; NX,NZ=int(37000/C),int(40000/C)
H={g:np.full(NX*NZ,-999.,np.float32) for g in(1,2)}; K={g:np.zeros((NX*NZ,3),np.uint8) for g in(1,2)}
def put(g,P,col):
    ix=((P[:,0]-X0)/C).astype(int); iz=((P[:,2]-Z0)/C).astype(int)
    ok=(ix>=0)&(iz>=0)&(ix<NX)&(iz<NZ); i=(iz*NX+ix)[ok]; y=P[ok,1]; c=col[ok]
    o=np.argsort(y,kind='stable'); i,y,c=i[o],y[o],c[o]
    u=np.full(0,0); last=np.r_[i[1:]!=i[:-1],True] if False else None
    rev=i[::-1]; uu,first=np.unique(rev,return_index=True); j=len(i)-1-first
    b=y[j]>H[g][uu]; H[g][uu[b]]=y[j][b]; K[g][uu[b]]=c[j][b]
STEP=6
for cn in('Part','WedgePart','MeshPart'):
    refs=p.refs[cn].tolist(); R,P=p.arr(cn,'CFrame'); S=np.array(p.arr(cn,'size') if p.arr(cn,'size') is not None else p.arr(cn,'Size')); T=np.array(p.arr(cn,'Transparency')); col=(np.array(p.arr(cn,'Color3uint8'))*255).round().astype(np.uint8)
    R=np.array(R);P=np.array(P); print(cn,R.shape,P.shape,S.shape,col.shape,col[:1])
    for g in(1,2):
        sel=np.array([i for i,r in enumerate(refs) if kind.get(r)==g],int)
        if not len(sel): continue
        sel=sel[(T[sel]<.6)&(P[sel,1]<2500)]
        if g==2: sel=sel[S[sel].max(1)>=5]
        if cn=='MeshPart' and g==2: sel=np.array([i for i in sel if not LAND.search(p.name[refs[i]]) and np.sort(S[i])[1]<=60],int) # a merged mesh's box says nothing about its shape; the landmarks are kept as themselves
        half=S[sel]/2
        acc=[];cc=[];tot=0
        for n,i in enumerate(sel):
            h=S[i]/2; r=R[i]
            ax=[np.linspace(-a,a,max(2,int(np.ceil(2*a/STEP))+1)) for a in h]
            pts=[]
            if cn=='WedgePart':
                y,z=np.meshgrid(ax[1],ax[2]); ok=y/h[1]<=z/h[2]+1e-3; y,z=y[ok],z[ok]
                s=1 if r[1,0]>0 else -1
                pts.append(np.stack([np.full(y.shape,h[0]*s),y,z],1))
                if abs(r[1,0])<.9:
                    x,z=np.meshgrid(ax[0],ax[2]); x,z=x.ravel(),z.ravel(); pts.append(np.stack([x,z/h[2]*h[1],z],1))
            else:
                for a in range(3):
                    if abs(r[1,a])<.3: continue
                    b,c=[q for q in range(3) if q!=a]; u,v=np.meshgrid(ax[b],ax[c]); q=np.zeros((u.size,3)); q[:,b]=u.ravel(); q[:,c]=v.ravel(); q[:,a]=h[a]*np.sign(r[1,a]); pts.append(q)
            if not pts: continue
            q=np.concatenate(pts)@r.T+P[i]; acc.append(q); cc.append(np.repeat(col[i][None],len(q),0)); tot+=len(q)
            if tot>3e6: put(g,np.concatenate(acc),np.concatenate(cc)); acc=[];cc=[];tot=0
        if acc: put(g,np.concatenate(acc),np.concatenate(cc))
        print(cn,g,len(sel),flush=True)
np.savez('/root/w/coast/grid.npz',h1=H[1].reshape(NZ,NX),h2=H[2].reshape(NZ,NX),k1=K[1].reshape(NZ,NX,3),k2=K[2].reshape(NZ,NX,3))
