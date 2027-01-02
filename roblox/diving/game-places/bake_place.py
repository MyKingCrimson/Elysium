"""One place as game pieces: python3 bake_place.py LETTER -> /tmp/gp/LETTER.npz (pieces), LETTER_k.png + LETTER_k_glow.png, LETTER.json (water, lamps, animals, camera).
Same way as the animals (../game-animals/bake.py): the light mesh wears one picture with the render's exact paint. A piece stays under 20,000 triangles and one 1024 picture; both sides show (DoubleSided), so nothing is modelled twice."""
import sys,json,time,numpy as np,xatlas; from scipy import ndimage; from PIL import Image
from record import record,K,S
MOST=19000; TEX=1024
def holes(r):
    """where the paint says torn away: cut the faces finer only along the edge of the hole"""
    g=lambda T,X,N:np.broadcast_to(r.paint(T.mean(1),X.mean(1),K.unit(N.mean(1)))[1],(len(T),))
    def split(D): a,b,c=D[:,0],D[:,1],D[:,2]; ab,bc,ca=(a+b)/2,(b+c)/2,(c+a)/2; return np.stack([np.stack(q,1) for q in ((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca))],1)
    n=r.X.shape[2]; D=np.concatenate([r.T,r.X,r.N],2); G=lambda D:g(D[...,:3],D[...,3:3+n],D[...,3+n:]); out=[]
    F=split(split(D).reshape(-1,3,6+n)).reshape(len(D),16,3,6+n); q=G(F.reshape(-1,3,6+n)).reshape(len(D),16)<0
    if not q.any(): return
    out.append(D[~q.any(1)]); m=q.any(1)&~q.all(1); f,h=F[m].reshape(-1,3,6+n),q[m].reshape(-1); e=split(split(f[h|True])[:, :].reshape(-1,3,6+n)).reshape(len(f),16,3,6+n) if len(f) and 0 else None; out.append(f[~h]); D=np.concatenate(out); r.T,r.X,r.N=D[...,:3],D[...,3:3+n],D[...,3+n:]
LIT={'E':1.,'B':1.}; LIGHTS=[]                                                          # places whose lamps throw their light on the walls in the picture itself, so that it shows at every quality level
def thrown(p,n,c,g):
    """what the lamps throw on this spot: the paint takes on their colour and shines by as much"""
    if not LIGHTS: return c,g
    E=np.zeros((len(p),3))
    for at,col,e in LIGHTS: d=at-p; r2=(d*d).sum(1)+1.5; nl=np.clip((n*d).sum(1)/np.sqrt(r2),0,1); E+=(e/(4*np.pi**2)*nl/r2)[:,None]*col*(np.clip(1-r2/32**2,0,1)**2)[:,None]
    h=E.max(1); a=np.clip(1-np.exp(-h*1.6),0,1); w=c*(.35+E/np.maximum(h,1e-6)[:,None]*(.9+.8*np.minimum(h,1.5))[:,None]); tone=E/np.maximum(h,1e-6)[:,None]; b=(h/(h+4))[:,None]; w=w+.30*b**.5*tone; lit=g>.2; k=np.where(lit,a*.8,a)[:,None]
    if LIT.get('L')=='B' and lit.any():                                                  # the barge's window: a lantern stands behind the coloured glass, hottest in the middle
        at,col,_=LIGHTS[0]; f=np.exp(-((at-p)**2).sum(1)/26)[:,None]; c=np.where(lit[:,None],np.clip(c*(.42+1.1*f)+.75*f**2*np.array([1.,.78,.42]),0,1),c); return np.where(lit[:,None],c,np.clip(c*(1-k)+w*k,0,1)),np.where(lit,np.clip(.5+.5*f[:,0],0,1),np.maximum(g,.85*a))
    return np.clip(np.where(lit[:,None],c*(.62+.95*b)+.7*b**2*tone,c*(1-k)+w*k),0,1),np.where(lit,np.minimum(1,g+.3*a),np.maximum(g,.85*a))
def bake(rec,idx,name,dens):
    """rec = pieces with their triangles; writes one picture"""
    T=np.concatenate([r.T for r in rec]); part=np.repeat(np.arange(len(rec)),[len(r.T) for r in rec]); d=np.repeat(dens,[len(r.T) for r in rec]); n=len(T); X=np.concatenate([(r.X if r.X.shape[2]>1 else np.concatenate([r.X,r.X*0],2))[:,:,:2] for r in rec])
    key=np.round(np.c_[T.reshape(-1,3)*500,X.reshape(-1,2)*500,np.repeat(part,3)*10]).astype(np.int64); _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1,3)
    P=(T*d[:,None,None]).reshape(-1,3)[first].astype('f'); at=xatlas.Atlas(); at.add_mesh(P,inv.astype('uint32')); co=xatlas.ChartOptions(); co.max_iterations=1; po=xatlas.PackOptions(); po.resolution=TEX; po.padding=2; po.bilinear=True; po.bruteForce=False; at.generate(co,po); vm,ix,uv=at[0]; assert len(ix)==n; UV=uv[ix]; R=TEX*2; px=UV*[R,R]; img=np.zeros((R,R,3)); glo=np.zeros((R,R)); has=np.zeros((R,R),bool)
    ys,xs,ts,bs=[],[],[],[]
    for j in range(n):
        a,b,c=px[j]; lo=np.floor(px[j].min(0)-1).astype(int).clip(0,R-1); hi=np.ceil(px[j].max(0)+1).astype(int).clip(1,R); D=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(D)<1e-9: continue
        x=np.arange(lo[0],hi[0])[None]+.5-a[0]; y=np.arange(lo[1],hi[1])[:,None]+.5-a[1]; v=(x*(c[1]-a[1])-y*(c[0]-a[0]))/D; w=(y*(b[0]-a[0])-x*(b[1]-a[1]))/D; e=1.2/max(1.,abs(D)**.5); ok=(v>-e)&(w>-e)&(v+w<1+e); q=np.nonzero(ok); ys.append(q[0]+lo[1]); xs.append(q[1]+lo[0]); v,w=np.clip(v[q],0,1),np.clip(w[q],0,1); ts.append(np.full(len(v),j)); bs.append(np.stack([1-v-w,v,w],1))
    y,x,t,b=map(np.concatenate,(ys,xs,ts,bs)); o=np.argsort(part[t],kind='stable'); y,x,t,b=y[o],x[o],t[o],b[o]; ed=np.searchsorted(part[t],np.arange(len(rec)+1)); k0=0
    for i,r in enumerate(rec):
        s=slice(ed[i],ed[i+1]); tt=t[s]-k0; k0+=len(r.T)
        if len(tt)==0: continue
        f=lambda A:np.einsum('ij,ijk->ik',b[s],A[tt]); c,g=r.paint(f(r.T),f(r.X),K.unit(f(r.N))); c=np.broadcast_to(c,(len(tt),3)); g=np.clip(np.broadcast_to(g,(len(tt),)),0,1)
        if r.k<1: m=(c@K.V(.25,.62,.13))[:,None]; c=np.where(g[:,None]>.2,c,np.maximum(m+(c-m)*r.k,0))
        c,g=thrown(f(r.T),K.unit(f(r.N)),np.asarray(c,float),g)
        img[y[s],x[s]]=c; glo[y[s],x[s]]=g; has[y[s],x[s]]=True
    i=ndimage.distance_transform_edt(~has,return_distances=False,return_indices=True); img=img[i[0],i[1]]; glo=glo[i[0],i[1]]; half=lambda A:A.reshape(TEX,2,TEX,2,-1).mean((1,3)); c=np.clip(half(img),0,1); c=np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055); Image.fromarray((c*255+.5).astype('uint8')).save(f'/tmp/gp/{name}.png'); G=half(glo)[...,0]; Image.fromarray((G*255).astype('uint8')).save(f'/tmp/gp/{name}_glow.png')
    return dict(P=T.astype('f'),N=np.concatenate([r.N for r in rec]).astype('f'),UV=UV.astype('f')),float(has.mean()),float(G.max())
def area(r): return np.linalg.norm(np.cross(r.T[:,1]-r.T[:,0],r.T[:,2]-r.T[:,0]),axis=1).sum()/2
def cut(items,big):
    """halve the place until every part is one mesh and one picture"""
    n=sum(len(r.T) for _,r in items); a=sum(area(r)*dn(r)**2 for _,r in items)
    if (n<=MOST and a<=TEX*TEX*.50) or len(items)==1: return [items]
    C=np.array([r.T.reshape(-1,3).mean(0) for _,r in items]); ax=int(np.argmax(np.ptp(C[:,:2],axis=0))); o=np.argsort(C[:,ax]); w=np.cumsum([len(items[i][1].T)/MOST+area(items[i][1])*dn(items[i][1])**2/(TEX*TEX*.5) for i in o]); k=int(np.clip(np.searchsorted(w,w[-1]/2),1,len(o)-1)); return cut([items[i] for i in o[:k]],big)+cut([items[i] for i in o[k:]],big)
def dn(r):
    """picture points a stud: broad ground coarse, small things fine, what stands far behind coarser"""
    a=area(r); y=r.T[...,1].mean(); return (1.6 if a>15000 else 2.4 if a>3000 else 4.)*(.6 if y>95 else .8 if y>60 else 1)
if __name__=='__main__':
    L=sys.argv[1]; t0=time.time(); s=record(L); LIGHTS[:]=[(p,c,e*LIT[L]) for p,c,e in s.lights] if L in LIT else []; LIT['L']=L; print('lights',len(LIGHTS))
    for r in s.rec: holes(r)
    for r in s.rec:                                                                   # the bolt over the Toll Fleet flashes: its own piece
        for c in getattr(r.paint,'__closure__',None) or ():
            v=c.cell_contents
            if isinstance(v,np.ndarray) and v.shape==(3,) and np.allclose(v,K.hx('#fffde6')): r.kind='flash'
    split=[]                                                                          # a single piece over the limit is cut across
    for i,r in enumerate(s.rec):
        k=int(np.ceil(max(len(r.T)/MOST,area(r)*dn(r)**2/(TEX*TEX*.55))))
        if k<=1: split.append((i,r)); continue
        o=np.argsort(r.T[...,int(np.argmax(np.ptp(r.T.reshape(-1,3)[:,:2],axis=0)))].mean(1))
        for q in np.array_split(o,k): from copy import copy; c=copy(r); c.T,c.X,c.N=r.T[q],r.X[q],r.N[q]; split.append((i,c))
    G=[(kind,g) for kind in ('solid','roof','flash') for it in [[x for x in split if x[1].kind==kind and len(x[1].T)]] if it for g in cut(it,0)]; out={}; info=[]
    for k,(kind,g) in enumerate(G):
        nm=f'{L}_{k+1}'; rec=[r for _,r in g]; A,fill,gl=bake(rec,0,nm,np.array([dn(r) for r in rec])); [out.__setitem__(f'{nm}_{q}',v) for q,v in A.items()]; info.append(dict(name=nm,kind=kind,tris=len(A['P']),fill=round(fill,2),glow=round(gl,2))); print(L,info[-1],flush=True)
    np.savez(f'/tmp/gp/{L}.npz',**out); li=lambda q:[float(v) for v in q]
    json.dump(dict(letter=L,pieces=info,beasts=s.beasts,shoals=s.shoals,swim=s.swim,water=dict(cols=s.water[0],dist=s.water[1],near=s.water[2],mist=s.water[3]),camera=s.camera,lamps=[[li(p),li(c),float(r),float(q)] for p,c,r,q in s.lamps],streams=[[[li(p) for p in a],*b] for a,*b in s.streams]),open(f'/tmp/gp/{L}.json','w'),default=float); print(L,'pieces',len(info),'triangles',sum(i['tris'] for i in info),round(time.time()-t0),'s',flush=True)
