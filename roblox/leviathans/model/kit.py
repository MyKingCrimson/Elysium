"""Leviathan kit. Purpose: sculpt big sea creatures as signed distance fields, turn them into light faceted meshes, paint and bind them.
Needs: numpy, numba, scikit-image, fast_simplification. API: Clay (sculpt), Body (mesh parts + bones), curve/tube/blade/slab helpers, Body.save.
Units are studs; x right, y up, z forward (head); water level y = 0."""
import numpy as np, numba as nb, json, math
from skimage.measure import marching_cubes
import fast_simplification as fs
V=lambda *a: np.array(a,float)
def unit(v): v=np.asarray(v,float); return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
def hx(h): c=np.array([int(h[i:i+2],16) for i in (1,3,5)])/255.; return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def lerp(a,b,t): return a+(b-a)*t
def sm(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def curve(P,n):
    P=np.asarray(P,float); k=len(P)-1; Q=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); u=np.linspace(0,k,n); i=np.minimum(u.astype(int),k-1); f=(u-i)[:,None]; a,b,c,d=Q[i],Q[i+1],Q[i+2],Q[i+3]
    return .5*((2*b)+(c-a)*f+(2*a-5*b+4*c-d)*f*f+(3*b-a-3*c+d)*f**3)
# ---- noise (value noise, hashed) -----------------------------------------------------------------------------------------------
@nb.njit(cache=True)
def _h(i,j,k):
    n=(i*374761393+j*668265263+k*2147483647)&0xffffffff; n=((n^(n>>13))*1274126177)&0xffffffff; return ((n^(n>>16))&0xffff)/65535.
@nb.njit(parallel=True,cache=True)
def _noise(P):
    o=np.empty(len(P))
    for q in nb.prange(len(P)):
        x,y,z=P[q]; i=int(math.floor(x)); j=int(math.floor(y)); k=int(math.floor(z)); u=x-i;v=y-j;w=z-k; u=u*u*(3-2*u);v=v*v*(3-2*v);w=w*w*(3-2*w); s=0.
        for a in range(2):
            for b in range(2):
                for c in range(2): s+=_h(i+a,j+b,k+c)*(u if a else 1-u)*(v if b else 1-v)*(w if c else 1-w)
        o[q]=s*2-1
    return o
def noise(p,s=1.,oct=1,seed=0.):
    p=np.asarray(p,float); q=p.reshape(-1,3)*s+seed*17.3; r=np.zeros(len(q)); a=1.;t=0
    for _ in range(oct): r+=_noise(q)*a; t+=a; a*=.5; q=q*2.03+5.1
    return (r/t).reshape(p.shape[:-1])
@nb.njit(parallel=True,cache=True)
def _cells(P):
    o=np.empty((len(P),3))
    for q in nb.prange(len(P)):
        x,y,z=P[q]; i=int(math.floor(x)); j=int(math.floor(y)); k=int(math.floor(z)); d1=9.;d2=9.;r=0.
        for a in range(-1,2):
            for b in range(-1,2):
                for c in range(-1,2):
                    A=i+a;B=j+b;C=k+c; d=math.sqrt((A+_h(A,B,C)-x)**2+(B+_h(A+91,B,C)-y)**2+(C+_h(A,B+57,C)-z)**2)
                    if d<d1: d2=d1; d1=d; r=_h(A,B,C+33)
                    elif d<d2: d2=d
        o[q,0]=d1;o[q,1]=d2;o[q,2]=r
    return o
def cells(p,s=1.): p=np.asarray(p,float); return _cells(p.reshape(-1,3)*s).reshape(p.shape)     # nearest, second, id
# ---- clay ----------------------------------------------------------------------------------------------------------------------
@nb.njit(parallel=True,fastmath=True,cache=True)
def _field(lo,h,n,pr,F):
    for i in nb.prange(n[0]):
        for q in range(len(pr)):
            ax,ay,az,bx,by,bz,ra,rb,k,cut,sx,sy,sz=pr[q]; dx=(bx-ax)/sx;dy=(by-ay)/sy;dz=(bz-az)/sz; dd=dx*dx+dy*dy+dz*dz+1e-9; ms=min(sx,min(sy,sz)); R=max(ra,rb); x0=lo[0]+i*h; m=R*sx+k*3+h*4
            if x0<min(ax,bx)-m or x0>max(ax,bx)+m: continue
            j0=max(0,int((min(ay,by)-R*sy-k*3-h*4-lo[1])/h)); j1=min(n[1],int((max(ay,by)+R*sy+k*3+h*4-lo[1])/h)+1); k0=max(0,int((min(az,bz)-R*sz-k*3-h*4-lo[2])/h)); k1=min(n[2],int((max(az,bz)+R*sz+k*3+h*4-lo[2])/h)+1)
            for j in range(j0,j1):
                for l in range(k0,k1):
                    px=(x0-ax)/sx;py=(lo[1]+j*h-ay)/sy;pz=(lo[2]+l*h-az)/sz; t=(px*dx+py*dy+pz*dz)/dd; t=0. if t<0 else (1. if t>1 else t); ex=px-dx*t;ey=py-dy*t;ez=pz-dz*t; d=(math.sqrt(ex*ex+ey*ey+ez*ez)-(ra+(rb-ra)*t))*ms; f=F[i,j,l]
                    if cut>0: d=-d; g=max(k-abs(f-d),0.)/k; F[i,j,l]=max(f,d)+g*g*k*.25
                    else: g=max(k-abs(f-d),0.)/k; F[i,j,l]=min(f,d)-g*g*k*.25
class Clay:
    def __init__(s,lo,hi,h): s.lo=np.array(lo,float); s.h=h; s.n=np.array([int((b-a)/h)+1 for a,b in zip(lo,hi)]); s.pr=[]; s.F=None; s.mods=[]
    def cone(s,a,b,ra,rb,k=6.,cut=False,sq=(1,1,1)): s.pr.append([*a,*b,ra,rb,k,1. if cut else 0.,*sq])
    def ball(s,c,r,k=6.,cut=False): r=np.broadcast_to(np.array(r,float),3); m=r.max(); s.pr.append([*c,*c,m,m,k,1. if cut else 0.,*(r/m)])
    def chain(s,rows,k=6.,n=None,sq=(1,1,1),cut=False):
        rows=np.asarray(rows,float); rows=curve(rows,n) if n else rows
        for p,q in zip(rows[:-1],rows[1:]): s.cone(p[:3],q[:3],max(p[3],.05),max(q[3],.05),k,cut,sq)
    def both(s,f): f(1); f(-1)
    def bake(s):
        s.F=np.full(tuple(s.n),99.,'f8'); _field(s.lo,s.h,s.n,np.array(s.pr,float),s.F); return s
    def push(s,fn,band=12.):
        """move the skin by fn(points) studs outward, only near it"""
        i=np.argwhere(np.abs(s.F)<band); s.F[tuple(i.T)]-=fn(i*s.h+s.lo)
    def at(s,p):
        from scipy.ndimage import map_coordinates as mc
        return mc(s.F,((np.asarray(p)-s.lo)/s.h).reshape(-1,3).T,order=1,mode='nearest').reshape(np.shape(p)[:-1])
    def grad(s,p,e=None): e=e or s.h; E=np.eye(3)*e; return unit(np.stack([s.at(p+q)-s.at(p-q) for q in E],-1))
    def snap(s,p,it=6):
        p=np.array(p,float)
        for _ in range(it): p=p-s.grad(p)*np.clip(s.at(p),-6,6)[...,None]*.9
        return p
    def hit(s,o,d,far=400):
        t=np.arange(0,far,s.h*.5); f=s.at(np.asarray(o)+np.asarray(d)*t[:,None]); i=np.argmax(f>0); return np.asarray(o)+np.asarray(d)*t[i]
    def shade(s,p,n): return np.clip(sum(np.clip((d-s.at(p+n*d))/d,0,1.4)*w for d,w in ((s.h*2.2,.34),(s.h*5,.36),(s.h*11,.30))),0,1)
    def mesh(s,faces):
        v,f,_,_=marching_cubes(s.F,0.); v=v*s.h+s.lo; v,f=fs.simplify(v.astype('f'),f.astype('i'),target_count=int(faces)) if len(f)>faces else (v,f); v=v.astype(float)
        if np.einsum('ij,ij->i',v[f[:,0]],np.cross(v[f[:,1]],v[f[:,2]])).sum()<0: f=f[:,::-1]
        return v,f
# ---- body: painted, bound parts ----------------------------------------------------------------------------------------------------
class Body:
    def __init__(s,cell=1.6): s.P=[];s.N=[];s.C=[];s.G=[];s.J=[];s.W=[]; s.tris=0; s.cell=cell; s.bones=[]; s.parent=[]; s.names=[]; s.chains={}; s.R=[]
    def chain(s,name,P,r,parent=None):
        """a row of joints; r = body radius there (for binding)"""
        P=np.asarray(P,float); r=np.broadcast_to(np.asarray(r,float),len(P)); i0=len(s.bones)
        for i,p in enumerate(P): s.bones.append(p); s.R.append(r[i]); s.names.append(f'{name}{i}'); s.parent.append(i0+i-1 if i else (-1 if parent is None else parent))
        s.chains[name]=(i0,len(P)); return i0
    def bind(s,p,names=None,k=6.):
        """4 joints per point: soft choice between chains, blend along each chain"""
        B=np.array(s.bones); R=np.array(s.R); sh=p.shape[:-1]; p=p.reshape(-1,3); E=np.full((len(p),len(B)),0.); D=[]
        for nm in (names or s.chains):
            i0,n=s.chains[nm]; best=np.full(len(p),1e9); w=np.zeros((len(p),n))
            if n==1: best=np.linalg.norm(p-B[i0],axis=1)-R[i0]; w[:,0]=1
            for i in range(n-1):
                a,b=B[i0+i],B[i0+i+1]; d=b-a; t=np.clip((p-a)@d/(d@d),0,1); q=np.linalg.norm(p-a-t[:,None]*d,axis=1)-(R[i0+i]+(R[i0+i+1]-R[i0+i])*t); m=q<best; best[m]=q[m]; f=np.zeros((m.sum(),n)); f[:,i]=1-t[m]; f[:,i+1]=t[m]; w[m]=f
            D.append((i0,n,best,w))
        lo=np.min([d[2] for d in D],0); tot=0
        for i0,n,b,w in D: g=np.exp(-(b-lo)/k)[:,None]*w; E[:,i0:i0+n]+=g
        j=np.argsort(-E,1)[:,:4]; w=np.take_along_axis(E,j,1); w/=w.sum(1,keepdims=True); return j.reshape(*sh,4),w.reshape(*sh,4)
    def add(s,T,paint,X=None,soft=None,hard=.7,bones=None,k=6.,both=False,cell=None,joint=None,smooth=False):
        T=np.asarray(T,float); n=len(T); s.tris+=n; X=np.zeros((n,3,1)) if X is None else np.asarray(X,float); fn=unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); N=np.repeat(fn[:,None],3,1); N=N if soft is None else unit(N*hard+soft*(1-hard))
        e=np.linalg.norm(T-np.roll(T,1,1),axis=2).max(1); lv=np.clip(np.round(np.log2(np.maximum(e/(cell or s.cell),1))),0,5).astype(int)
        for L in np.unique(lv):
            m=lv==L; D=np.concatenate([T[m],X[m],N[m]],2)
            for _ in range(L):
                a,b,c=D[:,0],D[:,1],D[:,2]; ab,bc,ca=(a+b)/2,(b+c)/2,(c+a)/2; D=np.concatenate([np.stack(q,1) for q in ((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca))])
            p=D[:,:,:3]; x=D[:,:,3:-3]; nn=unit(D[:,:,-3:]); col,gl=paint(p.mean(1),x.mean(1),unit(nn.mean(1))); col=np.broadcast_to(col,(len(p),3)); gl=np.broadcast_to(gl,(len(p),)); kp=gl>=0; col,gl=np.repeat(col[:,None],3,1),np.repeat(gl[:,None],3,1); p,nn,col,gl,x=p[kp],nn[kp],col[kp],gl[kp],x[kp]
            if smooth: q=paint(p.reshape(-1,3),x.reshape(-1,x.shape[2]),nn.reshape(-1,3)); col=np.broadcast_to(q[0],(len(p)*3,3)).reshape(-1,3,3); gl=np.maximum(np.broadcast_to(q[1],(len(p)*3,)),0).reshape(-1,3)
            j,w=s.bind(p,bones,k) if joint is None else (np.tile([joint,0,0,0],(*p.shape[:2],1)),np.tile([1.,0,0,0],(*p.shape[:2],1)))
            for fl in ((0,1) if both else (0,)):
                q=slice(None,None,-1) if fl else slice(None); s.P.append(p[:,q]); s.N.append(nn[:,q]*(-1 if fl else 1)); s.C.append(col[:,q]); s.G.append(gl[:,q]); s.J.append(j[:,q]); s.W.append(w[:,q])
    def clay(s,c,faces,paint,**k):
        v,f=c.mesh(faces); g=c.grad(v,c.h*1.6); s.add(v[f],lambda p,x,n:paint(p,n,c.shade(p,n)),soft=g[f],**k); return v,f
    def grid(s,Q,UV,paint,close=False,flip=False,**k):
        r,c=Q.shape[:2]; j=np.arange(c if close else c-1); i=np.arange(r-1); I,J=[a.ravel() for a in np.meshgrid(i,j,indexing='ij')]; K=(J+1)%c; du=np.gradient(Q,axis=0); dv=(np.roll(Q,-1,1)-np.roll(Q,1,1)) if close else np.gradient(Q,axis=1); SN=unit(np.cross(dv,du))
        uv=lambda a,b,w: np.concatenate([UV[a,b][:,:1],(UV[a,b][:,1:2]+(w if close else 0)),UV[a,b][:,2:]],1); wr=((K==0)&close)[:,None]*1.
        A,B,C,D=Q[I,J],Q[I+1,J],Q[I+1,K],Q[I,K]; a,b,cc,d=uv(I,J,0),uv(I+1,J,0),uv(I+1,K,wr),uv(I,K,wr); na,nb_,nc,nd=SN[I,J],SN[I+1,J],SN[I+1,K],SN[I,K]
        T=np.concatenate([np.stack([A,C,B],1),np.stack([A,D,C],1)]); X=np.concatenate([np.stack([a,cc,b],1),np.stack([a,d,cc],1)]); S=np.concatenate([np.stack([na,nc,nb_],1),np.stack([na,nd,nc],1)])
        if flip: T,X,S=T[:,::-1],X[:,::-1],-S[:,::-1]
        ok=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)>1e-6; s.add(T[ok],paint,X[ok],S[ok],**k)
    def save(s,path):
        P=np.concatenate(s.P).reshape(-1,3).astype('<f4'); N=np.concatenate(s.N).reshape(-1,3); C=np.concatenate(s.C).reshape(-1,3); G=np.concatenate(s.G).reshape(-1); J=np.concatenate(s.J).reshape(-1,4); W=np.concatenate(s.W).reshape(-1,4)
        N8=np.c_[np.round(np.clip(N,-1,1)*127),np.zeros(len(N))].astype('i1'); C8=np.c_[np.clip(np.clip(C,0,1)**(1/2.2)*255,0,255),np.clip(G,0,1)*255].astype('u1'); W8=np.round(W*255); W8[:,0]+=255-W8.sum(1)
        with open(path+'.bin','wb') as f: [f.write(a.tobytes()) for a in (P,N8,C8,J.astype('u1') if len(s.bones)<256 else J.astype('u1'),W8.astype('u1'))]
        assert len(s.bones)<256
        json.dump(dict(n=len(P),tris=s.tris,bones=np.round(s.bones,3).tolist(),parent=s.parent,names=s.names,chains=s.chains,lo=P.min(0).tolist(),hi=P.max(0).tolist()),open(path+'.json','w')); print(path,'game triangles',s.tris,'points',len(P),'bones',len(s.bones),'size',np.round(P.max(0)-P.min(0)))
def carry(P,up=V(0,1,0)):
    t=unit(np.gradient(P,axis=0)); N=np.zeros_like(P); u=up if abs(t[0]@up)<.95 else V(0,0,1); N[0]=unit(u-t[0]*(t[0]@u))
    for i in range(1,len(P)): N[i]=unit(N[i-1]-t[i]*(t[i]@N[i-1]))
    return t,N,np.cross(N,t)
def tube(B,ctl,paint,n=10,sides=8,sq=1.,up=V(0,1,0),rf=None,**k):
    """ctl rows x,y,z,r; paint gets u along, v round (0 top); rf(u,v)->radius factor"""
    q=curve(ctl,n); P=q[:,:3]; t,N,S=carry(P,up); a=np.linspace(0,2*np.pi,sides,endpoint=False); UV=np.stack(np.meshgrid(np.linspace(0,1,n),a/(2*np.pi),indexing='ij'),-1); r=np.maximum(q[:,3],.02)[:,None]*np.ones(sides); r=r*rf(UV[...,0],UV[...,1]) if rf else r
    Q=P[:,None]+(N[:,None]*np.cos(a)[None,:,None]+S[:,None]*np.sin(a)[None,:,None]*sq)*r[...,None]; B.grid(Q,UV,lambda p,x,n_:paint(x[:,0],x[:,1]%1,p,n_),close=True,flip=True,**k); return P,t,N,S
def blade(B,base,d,side,L,W,paint,bend=0.,shape=(.35,1.,.85,.45,.02),fold=.15,**k):
    d=unit(d); side=unit(side-d*(side@d)); nr=np.cross(d,side); m=len(shape); u=np.linspace(0,1,m); c=base+d*(u*L)[:,None]+nr*(bend*L*u**2)[:,None]; w=np.array(shape)*W/2
    Q=np.stack([c-side*w[:,None]-nr*(w*fold)[:,None],c,c+side*w[:,None]-nr*(w*fold)[:,None]],1); UV=np.stack(np.meshgrid(u,[-1.,0,1],indexing='ij'),-1); B.grid(Q,UV,lambda p,x,n:paint(x[:,0],x[:,1],p),both=True,**k)
def slab(B,c,size,paint,R=np.eye(3),taper=1.,jit=0.,rng=None,**k):
    """a rough block: ruins, rock, plates"""
    h=np.array(size)/2; q=np.array([[a*(taper if b>0 else 1),b,d*(taper if b>0 else 1)] for a in (-1,1) for b in (-1,1) for d in (-1,1)])*h; q=q+(rng.uniform(-jit,jit,q.shape)*h if jit else 0); q=c+q@np.asarray(R).T; T=[]
    for f in ((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)): T+=[q[[f[0],f[1],f[2]]],q[[f[0],f[2],f[3]]]]
    B.add(T,paint,**k)
def rot(ax,a):
    ax=unit(ax); K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+math.sin(a)*K+(1-math.cos(a))*K@K
