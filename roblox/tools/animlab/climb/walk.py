"""walk.py NAME PKL filter(x0,x1,y0,y1,z0,z1 | sub=Model) [step] : floors on a grid, where walking stops, where one cannot get back"""
import sys,pickle,re,numpy as np
from scipy.spatial import ConvexHull
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
HR=float(__import__("os").environ.get("HR","5"))
name,pkl,flt=sys.argv[1:4];G=float(sys.argv[4]) if len(sys.argv)>4 else 1.
W,paths=pickle.load(open(pkl,'rb'))
if flt.startswith('sub='): W=[w for w in W if paths[w[1]].split('.')[2]==flt[4:]]
else:
    a=list(map(float,flt.split(',')));W=[w for w in W if w[3][:,0].max()>a[0] and w[3][:,0].min()<a[1] and w[3][:,1].max()>a[2] and w[3][:,1].min()<a[3] and w[3][:,2].max()>a[4] and w[3][:,2].min()<a[5]]
L=np.min([w[3].min(0) for w in W],0);H=np.max([w[3].max(0) for w in W],0)
if not flt.startswith('sub='): L=np.maximum(L,[a[0],a[2],a[4]]);H=np.minimum(H,[a[1],a[3],a[5]])
nx,nz=int((H[0]-L[0])/G)+1,int((H[2]-L[2])/G)+1
rows=[]
for k,w in enumerate(W):
    v=w[3].astype(float);lo,hi=v.min(0),v.max(0)
    i0,i1=max(0,int(np.ceil((lo[0]-L[0])/G))),min(nx-1,int((hi[0]-L[0])/G));j0,j1=max(0,int(np.ceil((lo[2]-L[2])/G))),min(nz-1,int((hi[2]-L[2])/G))
    if i1<i0 or j1<j0: continue
    try:q=ConvexHull(v,qhull_options='QJ').equations
    except Exception: continue
    I,J=np.meshgrid(np.arange(i0,i1+1),np.arange(j0,j1+1),indexing='ij');I=I.ravel();J=J.ravel();X=L[0]+I*G;Z=L[2]+J*G
    t=np.full(len(X),1e9);b=np.full(len(X),-1e9);ny=np.zeros(len(X));ok=np.ones(len(X),bool)
    for e in q:
        r=-(e[0]*X+e[2]*Z+e[3])
        if e[1]>1e-4: y=r/e[1];m=y<t;t[m]=y[m];ny[m]=e[1]
        elif e[1]<-1e-4: b=np.maximum(b,r/e[1])
        else: ok&=r>=0
    ok&=t>=b
    rows.append(np.column_stack([I[ok]*nz+J[ok],b[ok],t[ok],ny[ok],np.full(ok.sum(),k)]))
R=np.concatenate(rows);R=R[np.lexsort((R[:,1],R[:,0]))]
F=[] # col, floor, piece, headroom, ny
c=-1;top=None
for r in R.tolist():
    if r[0]!=c:
        if c>=0:F.append((c,top,tk,99,tn))
        c,top,tn,tk=r[0],r[2],r[3],r[4]
    elif r[1]-top<=0.3:
        if r[2]>top: top,tn,tk=r[2],r[3],r[4]
    else: F.append((c,top,tk,r[1]-top,tn));top,tn,tk=r[2],r[3],r[4]
F.append((c,top,tk,99,tn));F=np.array(F);F=F[F[:,3]>=HR]
at={}
for n,(c,y,_,_,_) in enumerate(F): at.setdefault(int(c),[]).append(n)
E=[] ;Y=F[:,1];S=F[:,4]>=.5
for c,ns in at.items():
    i,j=divmod(c,nz)
    for di,dj in((1,0),(0,1),(-1,0),(0,-1)):
        if not(0<=i+di<nx and 0<=j+dj<nz):continue
        o=at.get((i+di)*nz+j+dj,())
        for n in ns:
            low=[m for m in o if Y[m]<=Y[n]+1.2+.0]
            for m in o:
                d=Y[m]-Y[n]
                if 0<=d<=6.4 or d<0 and m==max(low,key=lambda q:Y[q],default=-1):
                    if Y[n]+F[n,3]>=Y[m]+HR and Y[m]+F[m,3]>=Y[n]+HR: E.append((n,m,d))
E=np.array(E);n=len(F);a,b,d=E[:,0].astype(int),E[:,1].astype(int),E[:,2]
slope=1.2+G*.9
walk=(np.abs(d)<=slope)&S[a]&S[b]
def comp(m,kind='weak'): return connected_components(coo_matrix((np.ones(m.sum()),(a[m],b[m])),shape=(n,n)),True,kind)[1]
wl=comp(walk);sl=comp((d<=6.4),'strong')
pos=lambda k:(round(L[0]+(F[k,0]//nz)*G,1),round(Y[k],1),round(L[2]+(F[k,0]%nz)*G,1))
sz=np.bincount(sl);main=sz.argmax()
print(name,'pieces',len(W),'floors',n,'| largest two-way area',sz[main],'| walk areas >40:',sorted(np.bincount(wl)[np.bincount(wl)>40].tolist())[::-1][:8])
inmain=sl==main
# traps: fall in from the main area, no way back
fr=inmain.copy()
g=coo_matrix((np.ones(len(a)),(a,b)),shape=(n,n)).tocsr()
for _ in range(400):
    x=(g.T@fr.astype(float)>0)|fr
    if (x==fr).all():break
    fr=x
T=fr&~inmain
ts=np.bincount(sl[T],minlength=sz.size)
for t in np.argsort(-ts)[:12]:
    if ts[t]*G*G<4:break
    k=np.where((sl==t)&T)[0];print('  no way back:',int(ts[t]),'studs2 about',pos(k[len(k)//2]),paths[W[int(F[k[len(k)//2],2])][1]][-60:])
# ledges between two large walking areas: 1.2 to 6.4 high only way between
st=(d>1.2)&(d<=6.4)&(wl[a]!=wl[b])&(np.bincount(wl)[wl[a]]*G*G>40)&(np.bincount(wl)[wl[b]]*G*G>40)
pairs={}
for x in np.where(st)[0]: pairs.setdefault(tuple(sorted((wl[a[x]],wl[b[x]]))),[]).append(x)
for p,xs in sorted(pairs.items(),key=lambda t:-len(t[1]))[:10]:
    x=min(xs,key=lambda q:d[q]);print('  only by a pull-up:',len(xs),'edges, lowest %.1f at'%d[x],pos(a[x]),'areas',np.bincount(wl)[list(p)].tolist())
if len(sys.argv)>5: # any word behind the step: how the six largest areas hang together
    bg=np.argsort(-np.bincount(wl))[:6]
    for q in bg:
        k=np.where(wl==q)[0];print('   area',len(k),'x',pos(k[0])[0],pos(k[-1])[0],'y %.1f..%.1f'%(Y[k].min(),Y[k].max()))
    for i in range(3):
        for j in range(i):
            m=((wl[a]==bg[i])&(wl[b]==bg[j]))|((wl[a]==bg[j])&(wl[b]==bg[i]))
            if m.any():
                o=np.where(m)[0];o=o[np.argsort(np.abs(d[o]))][:5];print('   link',i,j,int(m.sum()),[(float(round(d[x],2)),tuple(map(float,pos(a[x]))),bool(S[a[x]]),bool(S[b[x]])) for x in o])
