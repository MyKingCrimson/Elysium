"""Game model of a sea animal from the same script that drew the render: python3 bake.py NAME [SLIM] [TEX]
Every painted face knows its colour as a function of its place, so the light mesh gets one texture with exactly the picture's paint (and one picture for what glows).
Writes /tmp/ga/NAME.npz (corners, normals, uv, piece number of every triangle), NAME.png, NAME_glow.png. The mesh is the picture's own, with fewer steps along tubes and a lighter skin."""
import sys,os,time
NAME=sys.argv[1]; SLIM=float(sys.argv[2]) if len(sys.argv)>2 else .5; TEX=int(sys.argv[3]) if len(sys.argv)>3 else 1024
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../sea-animals')); sys.argv=['bake','1','bare']
import importlib,numpy as np,xatlas
from scipy import ndimage
from PIL import Image
import drake_kit as K, sea as S
K.stage(); REC=[]
def add(s,T,paint,X=None,soft=None,cell=.13,both=False):
    T=np.asarray(T,float); 
    if len(T)==0: return
    X=np.zeros((len(T),3,1)) if X is None else np.asarray(X,float); fn=K.unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); N=np.repeat(fn[:,None],3,1) if soft is None else K.unit(np.repeat(fn[:,None],3,1)*K.HARD+soft*(1-K.HARD))
    g=paint(T.mean(1),X.mean(1),K.unit(N.mean(1)))[1]; s.tris+=len(T)*(2 if both else 1)
    P,Nw=(T,N) if s.warp is None else s.warp(T.reshape(-1,3),N.reshape(-1,3),s.part); REC.append((T,X,N,paint,both,P.reshape(-1,3,3),K.unit(Nw).reshape(-1,3,3)))
K.Mesh.add=add
light=K.Clay.light; K.Clay.light=lambda s,f:light(s,int(f*(SLIM if f>700 else .55)))
q=lambda n,k,m:max(m,int(round(n*k)))
def wrap(mod):
    if hasattr(mod,'tube'): mod.tube=tube
    if hasattr(mod,'fin'): mod.fin=fin
    if hasattr(mod,'lamp'): mod.lamp=lamp
_t,_f,_l=K.tube,S.fin,S.lamp
def tube(M,ctl,paint,n=10,sides=8,*a,**k): return _t(M,ctl,paint,n if n<6 or NAME=='kraken' else q(n,SLIM**.5,5),sides if sides<5 else q(sides,SLIM**.5,4),*a,**k)
def fin(M,root,tip,paint,rays=9,scal=.12,bow=(0,0,0),nu=7,*a,**k): return _f(M,root,tip,paint,rays,scal,bow,q(nu,SLIM**.7,4),*a,**k)
def lamp(M,c,r,col='#ffc25a',core='#fff1c8',n=None):
    a,b=K.hx(col),K.hx(core); th=np.linspace(0,np.pi,5); ph=np.linspace(0,2*np.pi,6,endpoint=False); Q=K.V(*c)+r*np.stack([np.sin(th)[:,None]*np.cos(ph),np.sin(th)[:,None]*np.sin(ph),np.cos(th)[:,None]*np.ones(6)],-1); M.grid(Q,np.zeros((5,6,2)),lambda p,x,n:(np.where((n[:,2]>.35)[:,None],b,a),np.ones(len(p))),close=True,soft=True)
m=importlib.import_module(NAME)
HELD=[]                                                                              # the cask-breaker's cask goes with the club that holds it
if hasattr(m,'cask'):
    _c=m.cask
    def cask(*a): k=len(REC); _c(*a); HELD.extend(range(k,len(REC)))
    m.cask=cask
for mod in (S,m): wrap(mod)
WARP=[]; _p=S.prop
def prop(M,*a,**k): _p(M,*a,**k); WARP.append(M.warp)
S.prop=m.prop=prop
M=K.Mesh(); m.build(M); t0=time.time()
T=np.concatenate([r[5] for r in REC]); X=np.concatenate([np.pad(r[1],((0,0),(0,0),(0,2-r[1].shape[2])) ) if r[1].shape[2]<2 else r[1][:,:,:2] for r in REC]); part=np.repeat(np.arange(len(REC)),[len(r[0]) for r in REC]); n=len(T)
key=np.round(np.c_[T.reshape(-1,3)*2000,X.reshape(-1,2)*2000,np.repeat(part,3)*10]).astype(np.int64); _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1,3)
at=xatlas.Atlas(); at.add_mesh(T.reshape(-1,3)[first].astype('f'),inv.astype('uint32')); co=xatlas.ChartOptions(); co.max_iterations=2; po=xatlas.PackOptions(); po.resolution=TEX; po.padding=3; po.bilinear=True; po.bruteForce=False; at.generate(co,po)
vm,idx,uv=at[0]; assert len(idx)==n; UV=uv[idx]                                     # same triangles, same order
print(NAME,'triangles',M.tris,'baked',n,'pieces',len(REC),'charts',at.chart_count,'pages',at.atlas_count,'fill',round(float(at.utilization),2),at.width,at.height,flush=True)
R=TEX*2; img=np.zeros((R,R,3)); glo=np.zeros((R,R)); has=np.zeros((R,R),bool); px=UV*[R,R]; k0=0
for r in REC:
    k=len(r[0]); q_=px[k0:k0+k]; ys,xs,tt,bb=[],[],[],[]
    for j in range(k):
        a,b,c=q_[j]; lo=np.floor(np.min(q_[j],0)-1).astype(int); hi=np.ceil(np.max(q_[j],0)+1).astype(int); lo=np.clip(lo,0,R-1); hi=np.clip(hi,1,R); gx,gy=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1])); d=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(d)<1e-9: continue
        x,y=gx+.5-a[0],gy+.5-a[1]; v=(x*(c[1]-a[1])-y*(c[0]-a[0]))/d; w=(y*(b[0]-a[0])-x*(b[1]-a[1]))/d; e=1.2/max(1.,np.sqrt(abs(d))); ok=(v>-e)&(w>-e)&(v+w<1+e); ys.append(gy[ok]); xs.append(gx[ok]); v,w=np.clip(v[ok],0,1),np.clip(w[ok],0,1); tt.append(np.full(len(v),j)); bb.append(np.stack([1-v-w,v,w],1))
    k0+=k
    if not ys: continue
    y,x,t,b=map(np.concatenate,(ys,xs,tt,bb)); mixf=lambda A:np.einsum('ij,ijk->ik',b,A[t]); c,g=r[3](mixf(r[0]),mixf(r[1]),K.unit(mixf(r[2]))); img[y,x]=np.broadcast_to(c,(len(y),3)); glo[y,x]=np.clip(np.broadcast_to(g,(len(y),)),0,1); has[y,x]=True
i=ndimage.distance_transform_edt(~has,return_distances=False,return_indices=True); img=img[i[0],i[1]]; glo=glo[i[0],i[1]]
half=lambda A:A.reshape(TEX,2,TEX,2,-1).mean((1,3)); c=np.clip(half(img),0,1); c=np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055); Image.fromarray((c*255+.5).astype('uint8')).save(f'/tmp/ga/{NAME}.png'); Image.fromarray((half(glo)[...,0]*255).astype('uint8')).save(f'/tmp/ga/{NAME}_glow.png')
both=np.repeat([r[4] for r in REC],[len(r[0]) for r in REC]); N=np.concatenate([r[6] for r in REC]); np.savez(f'/tmp/ga/{NAME}.npz',P=T.astype('f'),N=N.astype('f'),UV=UV.astype('f'),part=part,both=both); import rig; rig.save(NAME,(lambda p:WARP[0](np.array(p,float),None,'body')[0] if WARP else np.array(p,float)),T,part)
if HELD:
    z=dict(np.load(f'/tmp/ga/{NAME}_rig.npz')); q_=np.isin(np.repeat(part,3),HELD); k_=[i for i,s in enumerate(z['names']) if str(s).startswith('clubR')][-1]; z['bone'][q_]=k_; z['weight'][q_]=[1,0,0,0]; np.savez(f'/tmp/ga/{NAME}_rig.npz',**z); print('held corners',int(q_.sum()),z['names'][k_])
print('done',round(time.time()-t0),'glow',round(float((glo>.05).mean()),4),flush=True)
