"""sea rock: thin beds, broken across here and there; one quiet tone, no blotches. Tiles both ways; 1024 px = 28 studs"""
import numpy as np; from PIL import Image; from scipy.ndimage import gaussian_filter as gf, map_coordinates; from scipy.spatial import cKDTree
N=1024; Y,X=np.mgrid[0:N,0:N].astype(float)
def noise(seed,p=1.6,ay=1,ax=1,lo=1):
    q=np.random.default_rng(seed); f=np.fft.fft2(q.standard_normal((N,N))); k=np.fft.fftfreq(N)*N; K=np.hypot(k[:,None]*ay,k[None]*ax); n=np.fft.ifft2(f*np.where(K<lo,0,(K+1e-9)**-p)).real; return n/n.std()
def cells(seed,gy,gx,wy,wx):
    r=np.random.default_rng(seed); P=(np.stack(np.meshgrid(np.arange(gy),np.arange(gx),indexing='ij'),-1).reshape(-1,2)+r.uniform(.05,.95,(gy*gx,2)))*(N/gy,N/gx); S=np.array([1.,gx/gy]); A=np.concatenate([P+(i*N,j*N) for i in(-1,0,1) for j in(-1,0,1)])*S; Q=np.stack([Y+wy,X+wx],-1).reshape(-1,2)*S; d,i=cKDTree(A).query(Q,2); return (d[:,1]-d[:,0]).reshape(N,N),(i[:,0]%(gy*gx)).reshape(N,N),r
w1,w2=noise(1,2.1),noise(2,2.1); h=np.zeros((N,N)); cr=np.zeros((N,N)); tone=np.zeros((N,N))
for s,(gy,gx,a,wd,st) in enumerate(((7,2,6.,7,.55),(19,5,3.0,4,.5),(40,16,1.1,3,.28))):
    e,i,r=cells(20+s,gy,gx,w1*(16,8,4)[s],w2*(40,18,7)[s]); m=i.max()+1; g=r.standard_normal((m,3)); fade=np.clip(.35+.6*noise(60+s,1.8),.0,1); c=np.exp(-(e/wd)**2)*fade; cr=np.maximum(cr,c*st); h+=a*(g[i,0]*.55+np.sin(2*np.pi*X/N+g[i,1]*6)*.35*g[i,2])-c*a*.9; tone+=(.022,.016,.010)[s]*g[i,1]
bed=noise(70,1.5,.35,2.6,2); fine=noise(71,.95,1,1,8); big=noise(72,2.3); h=gf(h,1.3,mode='wrap')+bed*1.0+fine*.45+noise(73,1.5)*1.6
ao=np.clip((h-gf(h,12,mode='wrap'))*.045,-.3,.22); t=.36+tone+.020*bed+.022*fine+.018*big+ao*.55
c=np.stack([np.interp(t,(0,.2,.4,.6,1),q) for q in((.05,.145,.28,.44,.68),(.06,.16,.30,.455,.68),(.065,.172,.312,.455,.65))],-1)*(1-.55*cr)[...,None]
li=np.clip(noise(80,1.35,lo=6)-1.9,0,1)[...,None]*.5; c=c*(1-li)+li*np.array([.36,.39,.30])
l=c.mean(-1); c=c*(1-.7*(1-l.mean()/gf(l,90,mode='wrap')))[...,None]
gy=np.roll(h,-1,0)-np.roll(h,1,0); gx=np.roll(h,-1,1)-np.roll(h,1,1); v=np.stack([-gx*.20,gy*.20,np.ones_like(h)],-1); v/=np.linalg.norm(v,axis=-1)[...,None]
Image.fromarray((np.clip(c,0,1)*255).astype('uint8')).save('/tmp/r2/rock_beds.png'); Image.fromarray((v*127.5+127.5).astype('uint8')).save('/tmp/r2/rock_beds_n.png')
