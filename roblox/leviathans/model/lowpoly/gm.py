"""Game models from the painted concept models: the same code draws the shape, this class keeps it light. Every surface becomes a chart of one 1024 picture and is painted there
by the very function that painted the concept, so the look stays; shape, bones and weights go out as an npz and FBX. 1 unit = 30 studs in the drawing, studs in the file."""
import os,sys,math,json,numpy as np
os.environ.setdefault('DET','1.25'); sys.path[:0]=['/tmp/g','/tmp/m']
import lk; from lk import *; import dread, numba as nb, xatlas, bpy
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt
from skimage.measure import find_contours, approximate_polygon
from scipy.ndimage import gaussian_filter, distance_transform_edt as edt
SC=30.
def rs(A,r,c):
    """a grid read again at r x c even places"""
    R,C=A.shape[:2]; y=np.linspace(0,R-1,r); x=np.linspace(0,C-1,c); i=np.minimum(y.astype(int),R-2); j=np.minimum(x.astype(int),C-2); f=(y-i)[:,None,None]; g=(x-j)[None,:,None]
    return (A[i][:,j]*(1-g)+A[i][:,j+1]*g)*(1-f)+(A[i+1][:,j]*(1-g)+A[i+1][:,j+1]*g)*f
@nb.njit(cache=True)
def raster(uv,S,ti,bc):
    for t in range(len(uv)):
        a,b,c=uv[t]; d=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(d)<1e-9: continue
        for y in range(max(int(min(a[1],b[1],c[1])-1),0),min(int(max(a[1],b[1],c[1])+2),S)):
            for x in range(max(int(min(a[0],b[0],c[0])-1),0),min(int(max(a[0],b[0],c[0])+2),S)):
                px,py=x+.5,y+.5; v=((px-a[0])*(c[1]-a[1])-(c[0]-a[0])*(py-a[1]))/d; w=((b[0]-a[0])*(py-a[1])-(px-a[0])*(b[1]-a[1]))/d; u=1-v-w
                if min(u,v,w)>-1e-6: ti[y,x]=t; bc[y,x,0]=u; bc[y,x,1]=v; bc[y,x,2]=w
class Game(dread.Dark):
    """set .piece (which mesh), .rc (rows, columns kept), .w (points,(u,v)) -> {bone: weight}, .share (charts with the same key use one picture), .den (sharpness) before each part is drawn"""
    def __init__(s,*a,**k): super().__init__(*a,**k); s.R=[]; s.piece='body'; s.rc=None; s.w=None; s.share=None; s.den=1.; s.half=False; s.torn=None; s.on=True; s.faces=1.; s.cols=None
    def add(s,T,paint,X=None,soft=None,cell=.13,both=False):
        """loose triangles (walls, roofs): hard edges kept, unwrapped on their own"""
        if not s.on: return
        T=np.asarray(T,float); T=T[np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)>1e-5]; n=unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); k=np.c_[T.reshape(-1,3),np.repeat(n,3,0)]; q,inv=np.unique(np.round(k,3),axis=0,return_inverse=True); s.wrap(q[:,:3],q[:,3:],inv.reshape(-1,3),s.w,paint,both,64)
    def wrap(s,P,N,F,w,paint,both=False,res=512):
        A=xatlas.Atlas(); A.add_mesh(P.astype('f4'),F.astype('u4')); co=xatlas.ChartOptions(); co.max_cost=8.; po=xatlas.PackOptions(); po.resolution=res; po.padding=2; po.bilinear=True; A.generate(co,po); vm,ind,uv=A[0]
        s.rec(P=P[vm],N=N[vm],F=np.asarray(ind).reshape(-1,3).astype(int),G=uv[:,::-1].copy(),W=w(P[vm],P[vm]),src=None,size=(A.height,A.width),paint=s.graded(lambda p,x,n:paint(p,x,n)),both=both)
    def graded(s,paint):
        """the concept's own greying, asked for one point at a time"""
        box=[]; sup=super(); real=Mesh.add
        def grab(self,T,f,*a,**k): box.append(f)
        Mesh.add=grab
        try: dread.Dark.add(s,np.zeros((1,3,3)),paint)
        finally: Mesh.add=real
        return box[0]
    def rec(s,**k):
        k.update(piece=s.piece,share=s.share,den=s.den); s.R.append(k); s.tris+=len(k['F'])
    def grid(s,Q,UV,paint,both=False,cell=.13,close=False,soft=False):
        if not s.on: return
        Q=np.asarray(Q,float); UV=np.broadcast_to(np.asarray(UV,float),Q.shape[:2]+(np.shape(UV)[-1],)).copy(); du=np.gradient(Q,axis=0); dv=(np.roll(Q,-1,1)-np.roll(Q,1,1)) if close else np.gradient(Q,axis=1); N=np.cross(du,dv); L=np.linalg.norm(N,axis=-1,keepdims=True); N=N/np.maximum(L,1e-9)
        if close:
            last=UV[:,:1].copy(); last[...,1]+=1; Q=np.concatenate([Q,Q[:,:1]],1); N=np.concatenate([N,N[:,:1]],1); UV=np.concatenate([UV,last],1)
        r,c=s.rc or Q.shape[:2]; r=min(r,Q.shape[0]); c=min(c+1 if close else c,Q.shape[1]); q=rs(Q,r,c); n=unit(rs(N,r,c)); x=rs(UV,r,c); k=np.arange(r*c).reshape(r,c); F=np.concatenate([np.stack([k[:-1,:-1],k[1:,:-1],k[1:,1:]],-1).reshape(-1,3),np.stack([k[:-1,:-1],k[1:,1:],k[:-1,1:]],-1).reshape(-1,3)])
        P=q.reshape(-1,3); a=np.linalg.norm(np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]),axis=1); F=F[a>1e-5]; g=np.stack(np.meshgrid(np.linspace(0,1,r),np.linspace(0,1,c),indexing='ij'),-1).reshape(-1,2)
        if s.half: g[:,1]=1-np.abs(1-2*g[:,1])
        s.rec(P=P,N=n.reshape(-1,3),F=F,G=g,W=s.w(P,x.reshape(-1,x.shape[-1])),src=(Q[:,:(Q.shape[1]+1)//2] if s.half else Q,N[:,:(Q.shape[1]+1)//2] if s.half else N,UV[:,:(Q.shape[1]+1)//2] if s.half else UV),paint=s.graded(paint),both=both)
    def skin(s,A,B,paint,lim,belly,torn,inner=(5,4),tol=.012,fine=(150,90)):
        """torn skin between two rays: the tears are cut into the shape, so it needs no see-through picture"""
        U,W=np.meshgrid(np.linspace(0,1,fine[0]),np.linspace(0,1,fine[1]),indexing='ij'); uu=U*(1-lim*np.sin(np.pi*W)**.8); ev=lambda C:np.stack([np.interp(uu*(len(C)-1),np.arange(len(C)),C[:,i]) for i in range(3)],-1); n=unit(np.cross(A[-1]-A[0],B[-1]-A[0])); Q=ev(A)*(1-W)[...,None]+ev(B)*W[...,None]+n*(belly*np.sin(np.pi*W)*U)[...,None]
        s.skin2(Q,U,W,uu,paint,torn,inner,tol,fine)
    def skin_(s,Q,paint,torn,inner=(5,4),tol=.012,fine=(150,90)): U,W=np.meshgrid(np.linspace(0,1,fine[0]),np.linspace(0,1,fine[1]),indexing='ij'); s.skin2(rs(np.asarray(Q,float),*fine),U,W,U,paint,torn,inner,tol,fine)
    def skin2(s,Q,U,W,uu,paint,torn,inner,tol,fine):
        t=np.zeros(U.shape) if torn is None else torn(Q.reshape(-1,3),U.ravel(),W.ravel()).reshape(U.shape).astype(float); t=gaussian_filter(t,1.3); m=np.pad(t,1,constant_values=1.); pts=[]; ed=[]
        for cn in find_contours(m,.5):
            cn=np.clip((cn-1)/(np.array(fine)-1),0,1); ar=abs(np.sum(cn[:-1,0]*cn[1:,1]-cn[1:,0]*cn[:-1,1]))/2
            if ar<.004: continue
            p=approximate_polygon(cn,tol)[:-1]; k=len(pts); pts+=[Vector(a) for a in p]; ed+=[(k+i,k+(i+1)%len(p)) for i in range(len(p))]
        g=lambda P,A_:np.stack([_map(A_[...,i],P) for i in range(3)],1)
        def _map(a,P): from scipy.ndimage import map_coordinates as mc; return mc(a,(P*(np.array(fine)-1)).T,order=1,mode='nearest')
        dist=edt(t<.5)
        for a in np.linspace(.0,1,inner[0]+1)[:-1]:
            for b in (np.linspace(0,1,inner[1]+1)):
                if _map(dist,np.array([[a,b]]))[0]>6: pts.append(Vector((a,b)))
        v,_,f,*_ =delaunay_2d_cdt(pts,ed,[],0,1e-4); v=np.array([tuple(a) for a in v]); F=np.array([a for a in f if len(a)==3]); ce=v[F].mean(1); F=F[_map(t,ce)<.5]
        N=np.cross(np.gradient(Q,axis=0),np.gradient(Q,axis=1)); N=N/np.maximum(np.linalg.norm(N,axis=-1,keepdims=True),1e-9); P=g(v,Q); F=F if len(F) else np.zeros((0,3),int); fn=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]); fl=(fn*g(ce[_map(t,ce)<.5],N)).sum(1)<0; F[fl]=F[fl][:,::-1]
        s.rec(P=P,N=unit(g(v,N)),F=F,G=v.copy(),W=s.w(P,v),src=(Q,N,np.stack([U,W,uu],-1)),paint=s.graded(lambda p,x,n_:paint(p,x[:,0],x[:,1],x[:,2])),both=True)
    def clay(s,C,faces,X,paint):
        T,S=C.light(faces); q,inv=np.unique(np.round(T.reshape(-1,3),4),axis=0,return_inverse=True); F=inv.reshape(-1,3); nn=np.zeros_like(q); np.add.at(nn,inv.ravel(),S.reshape(-1,3)); ok=(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2]); F=F[ok]
        if callable(s.piece):                                                  # a big sculpt spread over several meshes: piece(points) -> name for each face
            pc=s.piece; nm=np.array(pc(X(q)[F].mean(1)))
            for m in dict.fromkeys(nm): s.piece=str(m); s.clay_(C,q,nn,F[nm==m],X,paint)
            s.piece=pc; return
        s.clay_(C,q,nn,F,X,paint)
    def clay_(s,C,q,nn,F,X,paint):
        k,F=np.unique(F,return_inverse=True); F=F.reshape(-1,3); q=q[k]; nn=nn[k]
        if np.linalg.det(X.R)<0: F=F[:,::-1]                                  # a mirrored frame turns every face inside out
        A=xatlas.Atlas(); A.add_mesh((q*X.k).astype('f4'),F.astype('u4')); co=xatlas.ChartOptions(); co.max_cost=8.; po=xatlas.PackOptions(); po.resolution=512; po.padding=2; po.bilinear=True; A.generate(co,po); vm,ind,uv=A[0]; asp=A.width/A.height; P=X(q[vm]); N=unit(X.d(nn[vm]))
        f=lambda p,x,n:paint(X.inv(p),n@X.R,C.shade(X.inv(p),n@X.R))
        F=np.asarray(ind).reshape(-1,3).astype(int); G=uv[:,::-1].copy(); L=q[vm]
        if getattr(s,'facet',False): i=F.ravel(); P,G,L=P[i],G[i],L[i]; F=np.arange(len(i)).reshape(-1,3); n=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]); N=unit(unit(np.repeat(n+1e-9,3,0))*.75+N[i]*.25)
        s.rec(P=P,N=N,F=F,G=G,W=s.w(P,L),src=None,size=(A.height,A.width),paint=s.graded(f),both=False)
    # ------- pictures and meshes
    def finish(s,out,S=1024,SS=2):
        os.makedirs(out,exist_ok=True); info={}
        for pc in dict.fromkeys(r['piece'] for r in s.R):
            R=[r for r in s.R if r['piece']==pc]; ch={}
            for i,r in enumerate(R):
                k=r['share'] if r['share'] is not None else i
                if k in ch: r['c']=k; continue
                if r['src'] is not None:
                    Q=r['src'][0]; h=np.linalg.norm(np.diff(Q,axis=0),axis=-1).sum(0).mean(); w=np.linalg.norm(np.diff(Q,axis=1),axis=-1).sum(1).max()
                else: P,F,G=r['P'],r['F'],r['G']; a3=np.linalg.norm(np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]),axis=1).sum()/2; e1,e2=G[F[:,1]]-G[F[:,0]],G[F[:,2]]-G[F[:,0]]; a2=np.abs(e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0]).sum()/2; k_=math.sqrt(a3/a2/(r['size'][0]*r['size'][1])); h,w=r['size'][0]*k_,r['size'][1]*k_
                ch[k]=dict(r=r,h=h*r['den'],w=w*r['den'],flip=False); r['c']=k
            lo,hi=.01,400.
            def pack(d):
                L=[]
                for k,c in ch.items():
                    h,w=max(int(c['h']*d),6),max(int(c['w']*d),6); f=h>w; L.append((min(h,w),max(h,w),k,f))
                L.sort(key=lambda a:(-a[0],-a[1])); y=x=row=0; pos={}
                for h,w,k,f in L:
                    if w+6>S: return None
                    if x+w+6>S: y+=row; x=row=0
                    if y+h+6>S: return None
                    pos[k]=(y+3,x+3,h,w,f); x+=w+6; row=max(row,h+6)
                return pos
            for _ in range(40):
                m=math.sqrt(lo*hi)
                if pack(m): lo=m
                else: hi=m
            pos=pack(lo); Z=S*SS; col=np.zeros((Z,Z,3),'f4'); gl=np.zeros((Z,Z),'f4'); mask=np.zeros((Z,Z),bool)
            for k,(y,x,h,w,f) in pos.items():
                r=ch[k]['r']; h_,w_=h*SS,w*SS
                if r['src'] is not None:
                    a,b=(w_,h_) if f else (h_,w_); q,n,uv=[rs(A,a+0,b+0) for A in r['src']]; c,g=r['paint'](q.reshape(-1,3),uv.reshape(-1,uv.shape[-1]),unit(n.reshape(-1,3))); c=np.broadcast_to(c,(a*b,3)).reshape(a,b,3); g=np.maximum(np.broadcast_to(g,(a*b,)),0).reshape(a,b)
                    if f: c,g=c.transpose(1,0,2),g.T
                    col[y*SS:y*SS+h_,x*SS:x*SS+w_]=c; gl[y*SS:y*SS+h_,x*SS:x*SS+w_]=g; mask[y*SS:y*SS+h_,x*SS:x*SS+w_]=True
                else:
                    G=r['G'][:,::-1] if not f else r['G']; uv=np.c_[G[:,0]*w_+x*SS,G[:,1]*h_+y*SS] if not f else np.c_[G[:,0]*w_+x*SS,G[:,1]*h_+y*SS]; F=r['F']; ti=np.full((Z,Z),-1,'i4'); bc=np.zeros((Z,Z,3),'f4'); raster(uv[F].astype('f8'),Z,ti,bc); hit=ti>=0; t=ti[hit]; b=bc[hit].astype(float); p=np.einsum('ni,nij->nj',b,r['P'][F[t]]); n=unit(np.einsum('ni,nij->nj',b,r['N'][F[t]])); c,g=r['paint'](p,np.zeros((len(p),1)),n); col[hit]=c; gl[hit]=np.maximum(g,0); mask|=hit
            idx=edt(~mask,return_distances=False,return_indices=True); col=col[tuple(idx)]; gl=gl[tuple(idx)]; dn=lambda A:A.reshape(S,SS,S,SS,-1).mean((1,3)); col,gl=dn(col),dn(gl)[...,0]
            V_,N_,U_,F_,Wt=[],[],[],[],[]; o=0
            for r in R:
                y,x,h,w,f=pos[r['c']]; G=r['G'] if not f else r['G'][:,::-1]; m=.5; uv=np.c_[(x+m+G[:,1]*(w-2*m))/S,(y+m+G[:,0]*(h-2*m))/S]
                if r['src'] is None: uv=np.c_[(x+G[:,1]*w)/S,(y+G[:,0]*h)/S]
                V_.append(r['P']); N_.append(r['N']); U_.append(uv); F_.append(r['F']+o); Wt+=r['W']; o+=len(r['P'])
            names=sorted({b for d in Wt for b in d}); j=np.zeros((o,4),int); w=np.zeros((o,4)); ix={n:i for i,n in enumerate(names)}
            for i,d in enumerate(Wt):
                e=sorted(d.items(),key=lambda a:-a[1])[:4]; e=[(b,v) for b,v in e if v>.01]; t=sum(v for _,v in e)
                for q,(b,v) in enumerate(e): j[i,q]=ix[b]; w[i,q]=v/t
            np.savez(f'{out}/{pc}.npz',P=np.concatenate(V_)*SC,N=np.concatenate(N_),UV=np.concatenate(U_),F=np.concatenate(F_),j=j,w=w,bones=np.array(names))
            from PIL import Image
            sr=lambda a:np.where(a<=.0031308,a*12.92,1.055*np.clip(a,0,None)**(1/2.4)-.055); Image.fromarray((np.clip(sr(col),0,1)*255+.5).astype('u1')).save(f'{out}/{pc}.png'); Image.fromarray((np.clip(gl,0,1)*255+.5).astype('u1')).save(f'{out}/{pc}_glow.png'); np.save(f'{out}/{pc}_lin.npy',np.dstack([col,gl]).astype('f4'))
            P=np.concatenate(V_)*SC; info[pc]=dict(triangles=int(sum(len(r['F']) for r in R)),points=o,bones=len(names),pixels_per_stud=round(lo/SC,2),size=(P.max(0)-P.min(0)).round().tolist()); print(pc,info[pc],flush=True)
        return info
