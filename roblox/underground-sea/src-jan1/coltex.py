"""basalt: eight pillar faces side by side (128 px = one face, 1024 px = 64 studs up), 7 faces from damp to dry, the 8th a broken pillar top. Tiles upwards only."""
import numpy as np; from PIL import Image; from scipy.ndimage import gaussian_filter as gf
H=1024; W=128; r=np.random.default_rng(5)
def noise(seed,ay,ax,p=1.6,lo=1):
    q=np.random.default_rng(seed); f=np.fft.fft2(q.standard_normal((H,W))); ky=np.fft.fftfreq(H)[:,None]*H; kx=np.fft.fftfreq(W)[None]*W; K=np.hypot(ky*ay,kx*ax); a=np.where(K<lo,0,(K+1e-9)**-p); n=np.fft.ifft2(f*a).real; return n/n.std()
Y,X=np.mgrid[0:H,0:W].astype(float); CO=[];HT=[]
TONE=[.20,.25,.29,.33,.37,.42,.48]
for s in range(7):
    grain=noise(10+s,.35,1.2,1.5,2); fine=noise(30+s,1,2.,.9,6); big=noise(50+s,1.,3.,2.2,1)
    h=grain*1.1+fine*.5+big*2.2
    # cross joints at uneven heights, slightly bowed, some only half way
    y=0; J=np.zeros((H,W)); step=np.zeros((H,W)); k=0
    while y<H-40:
        y+=r.integers(46,190); 
        if y>H-24: break
        bow=r.uniform(-10,10); tilt=r.uniform(-7,7); u=(X/W-.5)*2; yy=y+bow*(1-u*u)+tilt*u+noise(100+s*9+k,1,1,1.8,2)[:1].repeat(H,0)*2.2; d=np.abs((Y-yy+H/2)%H-H/2); reach=1 if r.random()<.6 else np.clip((r.choice([-1,1])*u+.25)*4,0,1); a=r.uniform(.45,1.)*reach; J=np.maximum(J,a*np.exp(-(d/r.uniform(1.6,3.2))**2)); step+=r.uniform(-1.6,1.6)*((Y>yy)); k+=1
    # the fine ribs basalt breaks with
    ribs=np.sin(Y/5.3+noise(200+s,.5,.5,2.2,1)*2.4)*np.clip(noise(220+s,1,1,2.,1),0,1.4)*.55
    edge=np.minimum(X,W-1-X); chip=np.clip(1-(edge+noise(240+s,1.5,1,1.2,3)*2.6)/7,0,1)
    h=h+ribs+step-J*9-chip*5; ao=np.clip((h-gf(h,9,mode='wrap'))*.06,-.35,.3)
    t=TONE[s]+.035*grain+.03*fine+.055*big+ao*.35; wet=np.clip(noise(260+s,.12,1.6,2.,1)*.5,0,1); t=t*(1-.28*wet)
    lich=np.clip(noise(280+s,1,1,1.5,4)-1.55,0,1)*(1 if s>2 else .3)
    c=np.stack([np.interp(t,(0,.2,.4,.6,1),q) for q in((.04,.13,.265,.42,.68),(.05,.145,.285,.44,.68),(.06,.165,.305,.445,.64))],-1); c*=(1-.62*J)[...,None]; c=c*(1+.28*chip*(edge>1))[...,None]; c=c*(1-lich[...,None]*.5)+lich[...,None]*.5*np.array([.42,.44,.36]); CO.append(c); HT.append(h)
n=noise(400,.125,1,1.4,1.5); n2=noise(401,.125,1,1.,8); cr=np.abs(noise(402,.125,1,1.9,1.5)); cr=np.exp(-(cr/.05)**2); t=.40+.07*n+.04*n2; c=np.stack([np.interp(t,(0,.2,.4,.6,1),q) for q in((.04,.13,.275,.43,.68),(.05,.145,.295,.45,.68),(.06,.165,.305,.445,.64))],-1)*(1-.45*cr)[...,None]; CO.append(c); HT.append(n*3+n2-cr*5)
C=np.concatenate(CO,1); N=[]
for h in HT: gy=np.roll(h,-1,0)-np.roll(h,1,0); gx=np.gradient(h,axis=1)*2; v=np.stack([-gx*.20,gy*.20,np.ones_like(h)],-1); N.append(v/np.linalg.norm(v,axis=-1)[...,None])
Image.fromarray((np.clip(C,0,1)*255).astype('uint8')).save('/tmp/r2/basalt_col.png'); Image.fromarray((np.concatenate(N,1)*127.5+127.5).astype('uint8')).save('/tmp/r2/basalt_col_n.png')
