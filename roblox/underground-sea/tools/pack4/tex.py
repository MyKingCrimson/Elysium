"""three large, quiet pictures: broken rock, old hide, laid stone. All tile; none has a mark that the eye can count"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, map_coordinates
from scipy.spatial import cKDTree
N=1024; Y,X=np.mgrid[0:N,0:N].astype(float)
def fbm(seed,lo=2,p=2.0,ax=(1,1)):
    r=np.random.default_rng(seed); f=np.fft.fft2(r.standard_normal((N,N))); k=np.fft.fftfreq(N)*N; K=np.hypot(k[:,None]*ax[0],k[None]*ax[1]); a=np.where(K<lo,0,K+1e-9)**(-p/1.); a[K<lo]=0; n=np.fft.ifft2(f*a).real; return n/n.std()
def vor(seed,n,warp=0,wn=None,st=(1,1)):
    r=np.random.default_rng(seed); g=int(n**.5); P=(np.stack(np.meshgrid(np.arange(g),np.arange(g),indexing='ij'),-1).reshape(-1,2)+r.random((g*g,2)))*N/g; A=np.concatenate([P+(i*N,j*N) for i in(-1,0,1) for j in(-1,0,1)]); idx=np.tile(np.arange(g*g),9); Q=np.stack([Y+(wn[0]*warp if warp else 0),X+(wn[1]*warp if warp else 0)],-1); d,i=cKDTree(A).query(Q.reshape(-1,2),k=2); return (d[:,1]-d[:,0]).reshape(N,N),idx[i[:,0]].reshape(N,N),r
nz=lambda a:(a-a.min())/np.ptp(a)
def normal(h,s): gy=np.roll(h,-1,0)-np.roll(h,1,0); gx=np.roll(h,-1,1)-np.roll(h,1,1); n=np.stack([-gx*s,gy*s,np.ones_like(h)],-1); n/=np.linalg.norm(n,axis=-1)[...,None]; return n*.5+.5
def save(k,c,h,s):
    l=c.mean(-1); c=c*(1-.8*(1-l.mean()/np.maximum(gf(l,70,mode='wrap'),.03)))[...,None]   # no cloud that comes back with every tile
    Image.fromarray((np.clip(c,0,1)*255).astype('uint8')).save(k+'.png'); Image.fromarray((normal(h,s)*255).astype('uint8')).save(k+'_n.png')
col=lambda t,xs,cs:np.stack([np.interp(t,xs,[c[i] for c in cs]) for i in range(3)],-1)
# rock: plates at two sizes, every plate leaning its own way, thin cracks, damp and dry in slow clouds
w=(fbm(1,2,2.2),fbm(2,2,2.2)); h=np.zeros((N,N)); crack=np.ones((N,N)); tone=np.zeros((N,N))
for n,a,cw,s in((36,1.,7,5),(196,.45,4,6),(900,.16,2.2,7)):
    e,i,r=vor(s,n,26 if n<100 else 12,w); m=i.max()+1; g=r.standard_normal((m,3)); cy=r.random(m); q=np.sin(2*np.pi*Y/N+g[i,0]*3)*g[i,1]+np.sin(2*np.pi*X/N+g[i,1]*5)*g[i,2]; h+=a*(q*.9+g[i,0]*.55); crack*=1-(.55 if n<900 else .22)*np.exp(-(e/cw)**2); tone+=a*g[i,2]*.10
f=fbm(4,6,1.5); h=h*9+f*2.2+gf(crack,1.2,mode='wrap')*9; slow=fbm(9,2,2.6); ao=np.clip(.5+(h-gf(h,14,mode='wrap'))*.055,0,1)
t=.46+.13*slow+tone+.045*f; c=col(t,(0,.3,.5,.75,1),((.13,.15,.17),(.25,.28,.30),(.37,.40,.41),(.50,.50,.47),(.62,.60,.54)))*(.45+.75*ao)[...,None]*(.35+.65*crack)[...,None]; save('cliff_big',c,gf(h,.8,mode='wrap'),.22)
# hide: folds that run into each other, creases, a few old scars, no scales
u=fbm(21,2,2.4); v=fbm(22,2,2.4); R=np.zeros((N,N))
for k,(s,a) in enumerate(((5,1.),(12,.6),(30,.18))): q=map_coordinates(fbm(30+k,s*.6,2.2,(1,.45)),[Y+u*30,X+v*30],order=1,mode='wrap'); R+=a*(1-np.abs(q)/1.2).clip(-1,1)
f=fbm(41,20,1.3); H=R*10+f*.9; H=gf(H,1.6,mode='wrap'); crease=np.clip((gf(H,16,mode='wrap')-H)*.075,0,1)**1.4; slow=fbm(43,2,2.6); t=.45+.12*slow+.04*f+.10*nz(R); c=col(t,(0,.35,.55,.8,1),((.10,.075,.06),(.20,.155,.125),(.30,.24,.19),(.40,.33,.26),(.50,.43,.34)))*(1-.60*crease)[...,None]; save('hide_big',c,gf(H,1.,mode='wrap'),.30)
# laid stone: eleven courses of uneven height, stones of uneven length, salt below, soot in streaks
r=np.random.default_rng(7); hs=r.uniform(.7,1.35,11); ys=np.r_[0,np.cumsum(hs)]/hs.sum()*N; jy=Y+fbm(50,3,2.)*2.5; jx=X+fbm(51,3,2.)*3; row=np.clip(np.searchsorted(ys,jy%N,side='right')-1,0,10); d=np.minimum(jy%N-ys[row],ys[row+1]-jy%N); T=np.zeros((N,N)); D=d.copy(); tl=np.zeros((N,N))
for k in range(11):
    m=r.integers(5,9); ws=r.uniform(.6,1.6,m); xs=np.r_[0,np.cumsum(ws)]/ws.sum()*N; o=r.uniform(0,N); q=(jx+o)%N; j=np.clip(np.searchsorted(xs,q,side='right')-1,0,m-1); M_=row==k; D[M_]=np.minimum(d,np.minimum(q-xs[j],xs[j+1]-q))[M_]; g=r.standard_normal((m,2)); T[M_]=g[j,0][M_]; tl[M_]=g[j,1][M_]
D=np.clip(D,0,None); f=fbm(60,8,1.4); joint=1-np.exp(-(D/5.)**2); h=np.minimum(D,16)*.55+tl*1.5+f*1.1; slow=fbm(61,2,2.5); st=nz(fbm(62,3,1.7,(.12,1.3))); t=.5+.085*T+.05*f+.10*slow; c=col(t,(0,.3,.5,.75,1),((.20,.21,.21),(.33,.34,.33),(.45,.45,.42),(.56,.55,.50),(.66,.64,.58)))*(.30+.70*joint)[...,None]*(1-.45*np.clip(st-.5,0,1)*2)[...,None]; save('tower_big',c,gf(h,.8,mode='wrap'),.30)
o=Image.new('RGB',(1800,1200))
for i,k in enumerate(('cliff_big','hide_big','tower_big')): a=Image.open(k+'.png').resize((300,300)); [o.paste(a,(600*i+300*x,300*y)) for x in(0,1) for y in(0,1)]; o.paste(Image.open(k+'_n.png').resize((600,600)),(600*i,600))
o.save('see.png')
