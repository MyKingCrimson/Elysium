# 2D burning-gas simulation -> 8x8 flipbook (1024 px, the size a Roblox ParticleEmitter takes). R = heat, G = soot.
# usage: flamesim.py <seed> <lick|loop> <out.png> [steps between pictures: 4, the game's licks use 2 so that all 64 pictures burn]
import sys,numpy as np
from scipy.fft import dctn,idctn
from scipy.ndimage import map_coordinates,gaussian_filter,zoom
from PIL import Image
seed,kind,out=int(sys.argv[1]),sys.argv[2],sys.argv[3]
g=np.random.default_rng(seed);W,H=192,192;Y,X=np.mgrid[0:H,0:W].astype(float)
u=np.zeros((H,W));v=u.copy();T=u.copy();S=u.copy();dt=1.
k=2*np.cos(np.pi*np.arange(W)/W)[None]+2*np.cos(np.pi*np.arange(H)/H)[:,None]-4;k[0,0]=1
adv=lambda f,bx,by:map_coordinates(f,[by,bx],order=1,mode='constant')
frames=[];N=64;SUB=4;KEEP=int(sys.argv[4]) if len(sys.argv)>4 else SUB;pre=130 if kind=='lick' else 160;tot=pre+N*SUB
ph=g.uniform(0,6.3,8);lean=g.uniform(-.35,.35)
for i in range(tot+(64 if kind=='loop' else 0)):
    p=max(0,i-pre)/(N*SUB)
    on=1. if kind=='loop' else np.clip(1.15-p*2.6,0,1)
    # source: 2-3 wandering hot spots near the bottom
    src=np.zeros((H,W))
    for j in range(3):
        cx=W/2+(j-1)*19+9*np.sin(i*.045+ph[j])+5*np.sin(i*.13+ph[j+3]);w=[8,14,9][j]*(1+.3*np.sin(i*.07+ph[j+2]))
        src+=np.exp(-((X-cx)/w)**2-((Y-20)/8)**2)
    T=np.maximum(T,np.clip(src,0,1)*on);S=np.maximum(S,.5*np.clip(src,0,1)*on)
    v+=dt*(.15*T);u+=dt*.012*lean*T
    # swirl kept alive (vorticity confinement) + a little turbulence
    w=np.gradient(v,axis=1)-np.gradient(u,axis=0);a=np.abs(w);gy,gx=np.gradient(gaussian_filter(a,1));m=np.hypot(gx,gy)+1e-5
    u+=dt*.10*gy/m*w;v-=dt*.10*gx/m*w
    if i%6==0:
        n=gaussian_filter(g.normal(size=(H,W)),7)*22;u+=.13*n*(T>.05);
    div=(np.gradient(u,axis=1)+np.gradient(v,axis=0));pr=idctn(dctn(div)/k);u-=np.gradient(pr,axis=1);v-=np.gradient(pr,axis=0)
    u*=.994;v*=.994
    bx,by=X-dt*(u+.05*(X-W/2)*-.16),Y-dt*(v+1.5+.5*Y/H);u,v,T,S=adv(u,bx,by),adv(v,bx,by),adv(T,bx,by),adv(S,bx,by)
    cool=.0040+.0085*(Y/H)+(0 if kind=='loop' else .010*np.clip(p*1.6-.45,0,1));T=np.clip(T-cool-.004*T**3,0,1);S=np.clip(S*.985+.004*(T>.05)*(T<.35),0,1)
    if i>=pre and (i-pre)%KEEP==KEEP-1:frames.append((T.copy(),S.copy()))
if kind=='loop':
    F=frames[:N]
    for q in range(16):
        w=(q+1)/17;F[N-16+q]=tuple(F[N-16+q][c]*(1-w)+(frames[0][c] if False else F[q][c])*w for c in(0,1)) if False else F[N-16+q]
    frames=[tuple(F[q][c] if q>=16 else F[q][c]*(q/16)+frames[N+q][c]*(1-q/16) if N+q<len(frames) else F[q][c] for c in(0,1)) for q in range(N)]
A=np.zeros((1024,1024,3),np.uint8)
edge=np.clip(np.minimum(np.minimum(np.arange(128),np.arange(128)[::-1])/8.,1),0,1);E=edge[None]*np.minimum(1,np.arange(128)[::-1]/8.)[:,None]
for q,(t,s) in enumerate(frames[:64]):
    for c,f in((0,t),(1,s)):
        f=zoom(f,128/192,order=1)*E;A[(q//8)*128:(q//8)*128+128,(q%8)*128:(q%8)*128+128,c]=np.uint8(255*np.clip(f[::-1],0,1))
Image.fromarray(A).save(out)
