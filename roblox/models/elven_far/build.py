"""Middle and far versions of the Elven Wood's shapes: python3 build.py . In: elven-shapes-v1.glb, out: dict name -> mesh (same axes as the glb, Y up)."""
import bpy
import numpy as np,pickle,zlib
from rd import load,comps
from mathutils import Vector
from mathutils.bvhtree import BVHTree
SRC=load('/tmp/ef/elven-shapes-v1.glb')
unit=lambda v:np.asarray(v,float)/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
def area(V,F):return .5*np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1)
class B:
    def __init__(s):s.V,s.N,s.U,s.F=[],[],[],[];s.n=0
    def add(s,V,N,U,F):
        V=np.asarray(V,float);s.V.append(V);s.N.append(unit(np.broadcast_to(np.asarray(N,float),V.shape)));s.U.append(np.broadcast_to(np.asarray(U,float),(len(V),2)));N_=np.broadcast_to(np.asarray(N,float),V.shape);F=np.asarray(F,int);g=np.einsum('ij,ij->i',np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),N_[F].sum(1))<0;F=np.where(g[:,None],F[:,[0,2,1]],F);s.F.append(F+s.n);s.n+=len(V)
    def out(s):return None if not s.V else dict(V=np.concatenate(s.V),N=np.concatenate(s.N),U=np.concatenate(s.U),F=np.concatenate(s.F))
# ---- reading a part back into petals, hearts, blades, stems, cards, lathes
def petal(c):
    F=c['F'];deg=np.bincount(F.ravel(),minlength=6);ends=np.flatnonzero(deg==1);return ends
def read(m):
    R=dict(petals=[],hearts=[],blades=[],tubes=[],cards=[],grids=[])
    for c in comps(m):
        k=(len(c['F']),len(c['V']))
        R[{(4,6):'petals',(20,12):'hearts',(5,7):'blades',(2,4):'cards',(324,190):'grids',(576,325):'grids'}.get(k,'tubes')].append(c)
    return R
def flowers(P):                                    # petals that share a foot are one flower
    from collections import Counter
    key=lambda q:tuple(np.round(q,4));cnt=Counter(key(c['V'][i]) for c in P for i in petal(c));G={}
    for c in P:
        e=petal(c);i=max(e,key=lambda i:cnt[key(c['V'][i])]);t=[j for j in e if j!=i][0];c['p'],c['e']=c['V'][i],c['V'][t];c['ui'],c['ue']=c['U'][i],c['U'][t];c['A']=area(c['V'],c['F']).sum();G.setdefault(key(c['V'][i]),[]).append(c)
    L=[]
    for g in G.values():
        p=g[0]['p'];E=np.array([c['e']-p for c in g]);n=unit(np.mean([c['N'].mean(0) for c in g],0));L.append(dict(p=p,E=E,n=n,A=sum(c['A'] for c in g),P=g,u=np.mean([c['U'].mean(0) for c in g],0),r=np.linalg.norm(E,axis=1).mean()))
    return L
def pick(L,k,pos,w=None):                          # k of them, spread out evenly; the largest first
    if k>=len(L):return list(range(len(L)))
    X=np.array([pos(q) for q in L]);w=np.ones(len(L)) if w is None else np.asarray(w);s=[int(np.argmax(w))];d=np.linalg.norm(X-X[s[0]],axis=1)
    while len(s)<k:i=int(np.argmax(d*w**.5));s.append(i);d=np.minimum(d,np.linalg.norm(X-X[i],axis=1));d[s]=-1
    return s
def star(b,f,gain=1.):                             # one triangle a petal
    for c in f['P']:
        a=c['e']-c['p'];l=np.linalg.norm(a);n=unit(c['N'].mean(0));s=unit(np.cross(n,a));W=c['A']/(.425*l)*gain*.86;q=c['p']+a*.86;uq=c['ui']+(c['ue']-c['ui'])*.8;b.add([c['p'],q-s*W/2,q+s*W/2],[n]*3,[c['ui'],uq,uq],[[0,1,2]])
def ring(E,n):                                     # the petals in turn round the flower
    a=unit(E[0]-n*(E[0]@n));t=np.cross(n,a);return np.argsort(np.arctan2(E@t,E@a))
def quad(b,f,gain=1.):                             # four petals as one leaning square
    E=f['E'][ring(f['E'],f['n'])][:4];V=f['p']+E;F=np.array([[0,1,2],[0,2,3]]);c=V.mean(0);V=c+(V-c)*(f['A']*gain*.8/area(V,F).sum())**.5;b.add(V,f['n'],f['u'],F)
def tri(b,f,A,k=0):
    c=f['p']+f['E'].mean(0)*.6;n=f['n'];a=unit(np.cross(n,[.3,1,.2]));t=np.cross(n,a);R=(A/1.299)**.5;q=np.arange(3)*2.0944+k*1.7;b.add(c+R*(np.cos(q)[:,None]*a+np.sin(q)[:,None]*t),n,f['u'],[[0,1,2]])
def heart(b,h,near):
    c=h['V'].mean(0);r=np.linalg.norm(h['V']-c,axis=1).mean();f=min(near,key=lambda f:np.linalg.norm(f['p']-c));n=f['n'];a=unit(np.cross(n,[.3,1,.2]));t=np.cross(n,a);q=np.arange(3)*2.0944;R=r*1.5;b.add(c+n*r*.7+R*(np.cos(q)[:,None]*a+np.sin(q)[:,None]*t),n,h['U'].mean(0),[[0,1,2]])
def bladeq(c):                                     # a leaf's foot, widest place and tip
    V=c['V'];F=c['F'];deg=np.bincount(F.ravel(),minlength=7);y=V[:,1];o=np.argsort(y);foot=V[o[:2]].mean(0);d=np.linalg.norm(V-foot,axis=1);tip=int(np.argmax(d));rest=[i for i in range(7) if i!=tip and i not in o[:2]];rest.sort(key=lambda i:np.linalg.norm(V[i]-foot));return foot,rest[:2],tip,o[:2]
def leaf(b,c,far=None,gain=1.):
    V,U=c['V'],c['U'];foot,m,t,f=bladeq(c);A=area(V,c['F']).sum();s=V[m[1]]-V[m[0]];mid=V[m].mean(0);n=c['N'].mean(0)
    if far:
        l=np.linalg.norm(V[t]-foot);w=unit(s)*A*gain/l;b.add([foot-w,foot+w,V[t]],n,[U[f].mean(0)*.5+U[t]*.5]*3,[[0,1,2]]);return
    s=s*A/area(np.array([foot,mid-s/2,mid+s/2,V[t]]),np.array([[0,1,2],[1,3,2]])).sum();b.add([foot,mid-s/2,mid+s/2,V[t]],n,[U[f].mean(0),U[m[0]],U[m[1]],U[t]],[[0,1,2],[1,3,2]])
def centre(c,sides):
    """rings by the order in the mesh's own picture coordinates; falls back to clustering along the length"""
    V=np.unique(np.round(c['V'],5),axis=0);k=len(c['V'])//(sides+1);X=V-V.mean(0)
    if k<=4:ax=np.linalg.svd(X,full_matrices=False)[2][0];o=np.argsort(X@ax)
    else:return None
    R=np.array_split(V[o],k);C=np.array([r.mean(0) for r in R]);r=np.array([np.linalg.norm(q-q_.mean(0),axis=1).mean() for q,q_ in zip(R,R)]);return C,r
def longtube(c,sides=6):                            # a long runner: flood from one end, a ring at a time
    V,F=c['V'],c['F'];W=np.unique(np.round(V,4),axis=0,return_inverse=True);P,ix=W[0],W[1].ravel();G=ix[F];n=len(P);nb=[set() for _ in range(n)];E={}
    for t in G:
        for a,b_ in((0,1),(1,2),(2,0)):x,y=sorted((t[a],t[b_]));E[(x,y)]=E.get((x,y),0)+1;nb[x].add(y);nb[y].add(x)
    br=[e for e,k in E.items() if k==1];adj={}
    for x,y in br:adj.setdefault(x,[]).append(y);adj.setdefault(y,[]).append(x)
    s=br[0][0];cur={s};st=[s]
    while st:
        for y in adj[st.pop()]:
            if y not in cur:cur.add(y);st.append(y)
    R=[];seen=set()
    while cur:R.append(sorted(cur));seen|=cur;cur={y for x in cur for y in nb[x]}-seen
    return np.array([P[r].mean(0) for r in R]),np.array([np.linalg.norm(P[r]-P[r].mean(0),axis=1).mean() for r in R])
def along(C,r,tol,most):                            # the fewest places that still follow the line
    keep=[0,len(C)-1]
    while len(keep)<most:
        best=(tol,None)
        for a,b_ in zip(keep,keep[1:]):
            for i in range(a+1,b_):
                d=C[b_]-C[a];t=np.clip((C[i]-C[a])@d/(d@d),0,1);e=np.linalg.norm(C[i]-C[a]-d*t)
                if e>best[0]:best=(e,i)
        if best[1] is None:break
        keep=sorted(keep+[best[1]])
    return C[keep],r[keep]
def tube(b,C,r,u,sides=3,grow=1.25):
    V=[];N=[];T=unit(np.gradient(C,axis=0));a=unit(np.cross(T[0],[.3,.2,1]))
    for i,c in enumerate(C):
        a=unit(a-T[i]*(a@T[i]));t=np.cross(T[i],a)
        for j in range(sides):q=j/sides*6.2832;d=a*np.cos(q)+t*np.sin(q);V.append(c+d*r[i]*grow);N.append(d)
    b.add(V,N,u,[f for i in range(len(C)-1) for j in range(sides) for f in([i*sides+j,i*sides+(j+1)%sides,(i+1)*sides+j],[i*sides+(j+1)%sides,(i+1)*sides+(j+1)%sides,(i+1)*sides+j])])
def sliver(b,C,r,u,ph,cross=False,one=False):       # a thin flat stem; cross = two of them
    a=C[-1]-C[0]
    for k in range(2 if cross else 1):
        s=unit(np.cross(a,[np.cos(ph+k*1.57),.1,np.sin(ph+k*1.57)]));n=np.cross(unit(a),s)
        if cross:b.add([C[0]-s*r[0],C[0]+s*r[0],C[-1]+s*r[-1]*1.1,C[-1]-s*r[-1]*1.1],n,u,[[0,1,2],[0,2,3]])
        elif one:w=r.mean()*2.6;b.add([C[0]-s*w,C[0]+s*w,C[-1]],n,u,[[0,1,2]])
        else:w=r.mean()*1.25;b.add([C[0]-s*w,C[0]+s*w,C[-1]+s*w*.8,C[-1]-s*w*.8],n,u,[[0,1,2],[0,2,3]])
# ---- mushrooms and lanterns: fewer turns of the same lathe
def cap(b,c,rows,sides):
    V,U,N=c['V'],c['U'],c['N'];lo,hi=U.min(0),U.max(0);j=np.round((U[:,0]-lo[0])/(hi[0]-lo[0])*18).astype(int);vs=np.unique(np.round(U[:,1],5));assert len(vs)==10,len(vs);i=np.argmin(abs(U[:,1:2]-vs[None]),1);G=np.full((10,19),-1);G[i,j]=np.arange(190);assert (G>=0).all()
    top=V[G[0]].mean(0);
    if top[1]<V[G[9]].mean(0)[1]:G=G[::-1];
    q=np.linspace(0,18,sides+1);C=np.array([V[G[r]][:18].mean(0) for r in range(10)]);grow=(np.sin(2*np.pi/18)*18/(np.sin(2*np.pi/sides)*sides))**.5
    def at(r,A):
        W=V[G[r]];x=np.array([W[int(t)]*(1-t%1)+W[min(int(t)+1,18)]*(t%1) for t in q]);return C[r]+(x-C[r])*grow
    def un(A,r):return np.array([A[G[r]][int(t)]*(1-t%1)+A[G[r]][min(int(t)+1,18)]*(t%1) for t in q])
    Vs,Ns,Us,F=[],[],[],[];m=sides+1
    for r in rows:Vs.append(at(r,V));Ns.append(un(N,r));Us.append(un(U,r))
    for k in range(len(rows)-1):
        for j in range(sides):
            if rows[k]!=0:F.append([k*m+j,k*m+j+1,(k+1)*m+j+1])
            if not(k==len(rows)-2 and rows[-1]==9 and False):F.append([k*m+j,(k+1)*m+j+1,(k+1)*m+j])
    Vs,Ns,Us=map(np.concatenate,(Vs,Ns,Us));b.add(Vs,Ns,Us,F)
from PIL import Image
AT=np.asarray(Image.open('/tmp/ef/elven-atlas.png').convert('RGB'),float)
def lant(b,c,rows,sides):
    px=lambda u:AT[(u[:,1]*1024).astype(int).clip(0,1023),(u[:,0]*1024).astype(int).clip(0,1023)];uu=c['U'];vg=np.linspace(uu[:,1].min(),uu[:,1].max(),60);g_=np.c_[vg*0+uu[:,0].mean(),vg];flat=g_[np.argmin(np.linalg.norm(px(g_)-px(c['U'][c['F']].mean(1)).mean(0)-[0,12,0],axis=1))]
    V=c['V'];Y=np.unique(np.round(V[:,1],4))[::-1];assert len(Y)==13,len(Y);m=sides;Vs,Ns,Us,F=[],[],[],[]
    for r in rows:
        k=np.flatnonzero(abs(V[:,1]-Y[r])<1e-3);a=np.arctan2(V[k,2],V[k,0])%6.28318;R=np.hypot(V[k,0],V[k,2])
        for j in range(sides):
            t=(j+.0)/sides*6.28318;d=np.abs((a-t+3.14159)%6.28318-3.14159);i=k[int(np.argmin(d))];mean=sides<12
            rr=(R**2).mean()**.5*(np.pi/(sides*np.sin(2*np.pi/sides)/2))**.5 if mean else np.hypot(V[i,0],V[i,2])*1.03
            Vs.append([np.cos(t)*rr,Y[r],np.sin(t)*rr]);Ns.append(c['N'][i]);Us.append(flat if mean else c['U'][i])
    for k in range(len(rows)-1):
        for j in range(sides):
            n_=(j+1)%sides
            if rows[k]!=0:F.append([k*m+j,k*m+n_,(k+1)*m+n_])
            if rows[k+1]!=12:F.append([k*m+j,(k+1)*m+n_,(k+1)*m+j])
            elif rows[k]==0:F.append([k*m+j,(k+1)*m+n_,(k+1)*m+j])
    b.add(Vs,Ns,Us,F)
# ---- moss and stones: the same lump with fewer faces
def ico(n):
    import bmesh;bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=n+1,radius=1);V=np.array([v.co[:] for v in bm.verts]);F=np.array([[v.index for v in f.verts] for f in bm.faces]);bm.free();return V[:,[0,2,1]]*[1,1,-1],F
ICO=[ico(0),ico(1)]
def vol(V,F):return abs(np.einsum('ij,ij->i',V[F[:,0]],np.cross(V[F[:,1]],V[F[:,2]])).sum()/6)
def lump(b,V,F,n):
    c=(V.max(0)+V.min(0))/2;D=(V.max(0)-V.min(0))/2;t=BVHTree.FromPolygons([Vector(q) for q in (V-c)/D],F.tolist());U,G=ICO[n];W=[]
    for u in U:h=t.ray_cast(Vector(u*6),Vector(-u));W.append(np.array(h[0]) if h[0] is not None else u*.95)
    W=np.array(W)*D;s=(vol((V-c),F)/vol(W,G))**(1/3);W=W*s;N=unit(W/D**2);W+=c
    for f in G:                                     # picture laid on from the side a face looks at, as on the near one
        q=np.c_[W[f][:,0],-W[f][:,2],W[f][:,1]];nn=np.cross(q[1]-q[0],q[2]-q[0]);ax=int(np.argmax(abs(nn)));uv=q[:,[i for i in range(3) if i!=ax]]*.08;b.add(W[f],N[f],np.c_[uv[:,0],1-uv[:,1]],[[0,1,2]])
def lumps(m,n,k=None):
    P,ix=np.unique(np.round(m['V'],3),axis=0,return_inverse=True);w=dict(V=P,N=P,U=P[:,:2],F=ix.ravel()[m['F']]);b=B();L=sorted(comps(w),key=lambda c:-len(c['F']))
    for c in L:lump(b,c['V'],c['F'],n)
    return b.out(),len(L)
def thin(m,n):                                     # the moss on the pond's stones: an open skin, so the same skin with fewer faces
    P,ix=np.unique(np.round(m['V'],4),axis=0,return_inverse=True);me=bpy.data.meshes.new('t');me.from_pydata(P.tolist(),[],ix.ravel()[m['F']].tolist());o=bpy.data.objects.new('t',me);bpy.context.scene.collection.objects.link(o);d=o.modifiers.new('d','DECIMATE');d.ratio=n/len(m['F']);d.use_collapse_triangulate=True
    e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data;V=np.array([v.co[:] for v in e.vertices]);F=np.array([p.vertices[:] for p in e.polygons]);N=np.array([v.normal[:] for v in e.vertices]);b=B();bpy.data.objects.remove(o)
    for f in F:
        q=np.c_[V[f][:,0],-V[f][:,2],V[f][:,1]];nn=np.cross(q[1]-q[0],q[2]-q[0]);ax=int(np.argmax(abs(nn)));uv=q[:,[i for i in range(3) if i!=ax]]*.08;b.add(V[f],N[f],np.c_[uv[:,0],1-uv[:,1]],[[0,1,2]])
    return b.out()
# ---- one shape
def colour(c):return c['U'].mean(0)
def make(shape,parts):
    M={k:B() for k in parts};Fa={k:B() for k in parts};R={k:read(m) for k,m in parts.items()};seed=zlib.crc32(shape.encode())%97
    FL={k:flowers(r['petals']) for k,r in R.items()};allf=[f for L in FL.values() for f in L];vine='Vine' in shape;tail=shape.startswith('Tail');lily='Lily' in shape
    for k,r in R.items():
        L=FL[k];big=[f for f in L if len(f['P'])>4];small=[f for f in L if len(f['P'])<=4]
        if vine:
            f5=pick(big,max(6,round(len(big)*.6)),lambda f:f['p'],[f['A'] for f in big]) if big else [];f4=pick(small,round(len(small)*.5),lambda f:f['p'],[f['A'] for f in small]) if small else []
            g=sum(f['A'] for f in big)/max(1e-9,sum(big[i]['A'] for i in f5));[tri(M[k],big[i],big[i]['A']*.42*g,j) or tri(M[k],big[i],big[i]['A']*.42*g,j+.62) for j,i in enumerate(f5)]
            g=sum(f['A'] for f in small)/max(1e-9,sum(small[i]['A'] for i in f4));[tri(M[k],small[i],small[i]['A']*.8*g,j) for j,i in enumerate(f4)]
            n=max(4,round(len(L)*.27));s=pick(L,n,lambda f:f['p'],[f['A']**.5 for f in L]) if L else [];g=sum(f['A'] for f in L)/max(1e-9,sum(L[i]['A'] for i in s));[tri(Fa[k],L[i],L[i]['A']*.75*min(g,1.8),j) for j,i in enumerate(s)]
        elif tail:
            [quad(M[k],f) for f in L if len(f['P'])>3]
            n=20;s=pick(L,n,lambda f:f['p'],[f['A']**.5 for f in L]) if L else [];g=sum(f['A'] for f in L)/max(1e-9,sum(L[i]['A'] for i in s));[tri(Fa[k],L[i],L[i]['A']*.75*min(g,1.7),j) for j,i in enumerate(s)]
        else:
            [star(M[k],f) for f in L]
            if lily:[star(Fa[k],f,1.1) for f in L]
            elif shape.startswith(('Blossom','Lilac')):[quad(Fa[k],dict(f,E=f['E'][ring(f['E'],f['n'])][np.linspace(0,len(f['E']),4,endpoint=False).round().astype(int)]),.95) for f in L]
            else:[tri(Fa[k],f,f['A']*.82,j) for j,f in enumerate(L)]
        if not vine:
            H=r['hearts'];H=[H[i] for i in pick(H,20,lambda h:h['V'].mean(0))] if tail else H;[heart(M[k],h,allf) for h in H]
        if r['hearts'] and not L and not vine and not tail and lily:heart(Fa[k],r['hearts'][0],allf)
        bl=r['blades'];lan=shape=='LanternFruit';[leaf(M[k],c) for c in bl]
        if bl:
            n=3 if lan else 5 if shape.startswith('Lilac') else 7;s=pick(bl,n,lambda c:c['V'][bladeq(c)[2]],[area(c['V'],c['F']).sum() for c in bl]);g=min(1.6,len(bl)/n);[leaf(Fa[k],bl[i],True,g) for i in s]
        st=[c for c in r['tubes'] if len(c['F'])==16];stem=set(id(st[i]) for i in pick(st,3 if shape.startswith('Lilac') else 4,lambda c:c['V'].mean(0))) if bl and not lan else set()
        for c in r['tubes']:
            nf,nv=len(c['F']),len(c['V'])
            if (nf,nv)==(16,15):C,q=centre(c,4);id(c) in stem and sliver(Fa[k],C[::-1] if C[0][1]<C[-1][1] else C,q*1.3,colour(c),seed+C[0][0]*40,one=True);lan and c is r['tubes'][0] and sliver(Fa[k],C if C[0][1]>C[-1][1] else C[::-1],q*2.4,colour(c),seed,one=True);sliver(M[k],C if C[0][1]<C[-1][1] or not(tail or vine or lan) else C[::-1],q,colour(c),seed+C[0][0]*40);tail and sliver(Fa[k],C,q*.8,colour(c),seed)
            elif (nf,nv)==(54,40):C,q=longtube(c);big_=shape.startswith('Big');tube(M[k],C[[0,1,3]] if not big_ else C,(q[[0,1,3]] if not big_ else q),colour(c),4 if not big_ else 5,1.12);sliver(Fa[k],C,q,colour(c),seed,True)
            elif nf==12:pass
            elif nf==19:b=M[k];a=c['V'];cen=a.mean(0);o=np.argsort(np.arctan2(a[:,2]-cen[2],a[:,0]-cen[0]));[bb.add((lambda P:cen+(P-cen)*g)(a[o[np.linspace(0,len(o),z,endpoint=False).astype(int)]]),[0,1,0],colour(c),[[0,i+1,i] for i in range(1,z-1)]) for bb,z,g in((M[k],10,1.03),(Fa[k],6,1.1))]
            elif nf in(132,540):C,q=longtube(c);C1,q1=along(C,q,.12,24);tube(M[k],C1,q1,colour(c),3);C2,q2=along(C,q,.4,10);tube(Fa[k],C2,q2,colour(c),3) if nf==132 else ribbon(Fa[k],C2,q2,colour(c))
            else:raise SystemExit((shape,nf,nv))
        for c in r['grids']:
            if len(c['F'])==324:
                if shape.startswith('Big'):cap(M[k],c,[0,2,4,5,9],11);cap(Fa[k],c,[0,3,5,9],4 if False else 5)
                else:cap(M[k],c,[0,3,5,9],9);cap(Fa[k],c,[0,3,5],5)
            else:lant(M[k],c,[0,2,5,9,12],12);lant(Fa[k],c,[0,3,8,12],5)
        K=r['cards']
        for b,share in((M[k],.75),(Fa[k],.3)):
            n=max(2,round(len(K)*share)) if K else 0;s=pick(K,n,lambda c:c['V'].mean(0),[area(c['V'],c['F']).sum() for c in K]) if K else []
            for i in s:c=K[i];o=c['V'].mean(0);b.add(o+(c['V']-o)*min(1.6,(len(K)/n)**.5),c['N'],c['U'],c['F'])
    return {k:b.out() for k,b in M.items()},{k:b.out() for k,b in Fa.items()}
def ribbon(b,C,r,u):                                # lies on the trunk, looks outwards
    T=unit(np.gradient(C,axis=0));d=unit(C*[1,0,1]);s=unit(np.cross(T,d));V=np.stack([C-s*r[:,None]*1.1+d*r[:,None]*.5,C+s*r[:,None]*1.1+d*r[:,None]*.5],1).reshape(-1,3);b.add(V,np.repeat(d,2,0),u,[f for i in range(len(C)-1) for f in([2*i,2*i+1,2*i+3],[2*i,2*i+3,2*i+2])])
SH={}
for k,m in SRC.items():s=k.split('_')[0];SH.setdefault(s,{})[k[len(s)+1:]]=m
OUT={}
if __name__=='__main__':
    for s,P in SH.items():
        if s in('Bastion','RingTreeVines'):continue
        if s.startswith('Moss') or s=='PondRim':
            mid,far={},{}
            for k,m in P.items():
                if s=='PondRim' and k!='stone':mid[k],far[k]=thin(m,420),thin(m,150);continue
                mid[k],n=lumps(m,1);far[k],_=lumps(m,0);print(s,k,'lumps',n)
        else:mid,far=make(s,P)
        OUT[s]=dict(near=P,mid={k:v for k,v in mid.items() if v},far={k:v for k,v in far.items() if v})
        sz=lambda q:np.ptp(np.concatenate([m['V'] for m in q.values()]),0).round(2);t=lambda q:{k:len(m['F']) for k,m in q.items()}
        print(s,sum(t(P).values()),t(OUT[s]['mid']),t(OUT[s]['far']),sz(P),sz(OUT[s]['mid']),sz(OUT[s]['far']))
    pickle.dump(OUT,open('out.pkl','wb'))
