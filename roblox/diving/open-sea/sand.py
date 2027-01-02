"""The sea ground's own pictures, in the hand of the land's painted surfaces: python3 sand.py OUTDIR -> sand, silt, grit: _Color (near white: the part gives the colour), _Normal, 1024, tile 20 studs, no seam, no direction (wedges lie turned every way)."""
import sys,numpy as np
from PIL import Image
N=1024
def field(seed,lo,hi):                                                                # soft noise between two wave lengths (pixels), repeats
    r=np.random.default_rng(seed); f=np.fft.fftfreq(N); k=np.hypot(*np.meshgrid(f,f))+1e-9; w=1/k; a=np.exp(-((np.log(w)-np.log((lo*hi)**.5))/np.log(hi/lo)*2)**2); q=np.fft.ifft2(np.fft.fft2(r.normal(size=(N,N)))*a).real; return q/q.std()
def spread(seed,n,rmin,rmax,flat=.6):                                                 # small things lying about: -> height 0..1, tone, shade beside it
    r=np.random.default_rng(seed); h=np.zeros((N,N)); t=np.zeros((N,N)); s=np.zeros((N,N)); y,x=np.mgrid[0:N,0:N]
    for _ in range(n):
        cx,cy,a,R=r.uniform(0,N),r.uniform(0,N),r.uniform(0,6.28),rmin*(rmax/rmin)**(r.uniform()**2.2); m=int(R*2.2)+3; ix=(np.arange(int(cx)-m,int(cx)+m)); iy=(np.arange(int(cy)-m,int(cy)+m)); X,Y=np.meshgrid(ix-cx,iy-cy); u=(X*np.cos(a)+Y*np.sin(a))/R; v=(-X*np.sin(a)+Y*np.cos(a))/(R*flat*r.uniform(.7,1.2)); ang=np.arctan2(v,u); q=np.hypot(u,v)*(1+.13*np.sin(3*ang+a*3)+.08*np.sin(5*ang+a)); d=np.clip((1-q)*R/1.4,0,1); g=np.ix_(iy%N,ix%N); top=d*np.clip(1.2-q,0,1)**.5
        sh=np.clip(1.5-np.hypot((X-R*.25)/R,(Y-R*.35)/(R*flat*1.1)),0,1); s[g]=np.maximum(s[g],sh*(1-d)); k=r.uniform(-1,1); b=top>h[g]; h[g]=np.where(b,top,h[g]); t[g]=np.where(d>0,k-.5*(v>.25),t[g])
    return h,t,s
def ss_(v,a,b): q=np.clip((v-a)/(b-a),0,1); return q*q*(3-2*q)
def save(out,n,H,C,deep=3.):
    gx=(np.roll(H,-1,1)-np.roll(H,1,1))*deep; gy=(np.roll(H,-1,0)-np.roll(H,1,0))*deep; q=np.stack([-gx,gy,np.ones_like(H)],-1); q/=np.linalg.norm(q,axis=-1,keepdims=True); Image.fromarray(((q*.5+.5)*255).astype('uint8')).save(f'{out}/{n}_Normal.png'); Image.fromarray((np.clip(C,0,1)*255).astype('uint8')).save(f'{out}/{n}_Color.png')
if __name__=='__main__':
    out=sys.argv[1]; br=np.floor(np.clip(field(1,60,260)*.5+.5,0,1)*5+field(2,6,16)*.16)/5                 # broad strokes in steps, with a ragged edge, as on the land's rock
    fine=field(3,2,5); mid=field(4,14,40); low=field(5,200,700)
    warm=np.array([1.,.97,.915]); cool=np.array([.94,.97,1.])
    def lips(seed,lo,hi,n,wide):                                                          # where one sheet of sand ends on the next: a dark line, and the lit edge above it
        q=field(seed,lo,hi)*n/2+field(seed+1,14,40)*.05; f=q%1; g=np.hypot(np.roll(q,-1,1)-q,np.roll(q,-1,0)-q); g=np.where(g>.5,.02,g)+1e-4; d=np.minimum(f,1)/g; k=np.clip(field(seed+2,90,300)*.6+.45,0,1); return np.clip(1-d/wide,0,1)*k,np.clip(1-np.abs(d-wide*2.2)/(wide*1.5),0,1)*k,(np.floor(q)*.37)%1
    def tone(v,t,a=.5): w=np.clip(a+t,0,1)[...,None]; return v[...,None]*(warm*w+cool*(1-w))
    if len(sys.argv)>2:                                                                   # the second sand and silt: no lines, nothing the eye can find again; only a breath of soft hollows, because a large patch in a tile is what repeats in rows (the large patches are the game's own, DiveFloor.shade, and never repeat), grains, here and there a crumb of shell. Tile 34 studs, pattern Organic
        dune=field(41,170,520); rag=field(42,5,13)*.10+field(45,22,50)*.16; grain=field(43,2,3.4); pit=np.clip(field(46,7,16)-1.15,0,1)
        q=np.clip(dune*.42+rag+.5,0,1)*3; st=(np.floor(q)+ss_(q%1,.30,.70))/3-.5                     # three flat washes of the brush, one running into the next
        def sand(seed,n,base,a,w1,w2,name): h,t_,s=spread(seed,n,1.1,4.6,.75); v=base+.016*st+.030*grain-.07*pit; c=tone(v,.09*st,a); k=h>.05; pale=(t_*3.3)%1>.4; c[k]=(np.where(pale[...,None],w1,w2)*(.90+.10*t_[...,None]))[k]; c*=(1-.20*s*(h<.05))[...,None]; save(out,name,.5*dune+.13*grain-.5*pit+.8*h,c,2.0)
        sand(47,620,.84,.6,np.array([1.,.97,.92]),np.array([.60,.55,.49]),'sand'); sand(52,260,.77,.35,np.array([.90,.88,.84]),np.array([.45,.45,.47]),'silt'); sys.exit()
    h,t,s=spread(7,760,1.6,12); dk,lt,st=lips(21,110,330,1.9,3.6); v=.80+.075*(st-.5)+.020*fine+.012*mid-.12*dk+.06*lt; c=tone(v,.25*low); k=h>.05; c[k]=(np.array([.93,.88,.80])*(.80+.16*t[...,None])*(.72+.34*h[...,None]))[k]; c*=(1-.28*s)[...,None]; save(out,'sand',.15*mid+.10*fine+1.6*h+.3*lt-.4*dk,c)
    bur=spread(11,46,7,17,.95); h,t,s=spread(12,240,1.4,7); dk,lt,st=lips(31,90,300,1.7,2.6); v=.74+.08*(st-.5)+.012*fine+.015*mid-.11*dk+.05*lt; c=tone(v,.3*low,.35); ring=np.clip(bur[0]*3,0,1)*np.clip(1.6-bur[0]*2.6,0,1); c*=(1-.5*np.clip(bur[0]*1.6-.75,0,1)+.12*ring)[...,None]; k=h>.05; c[k]=(np.array([.95,.90,.84])*(.7+.2*t[...,None]))[k]; c*=(1-.25*s)[...,None]; save(out,'silt',.3*mid+1.3*ring-1.2*bur[0]+h,c)
    h,t,s=spread(13,3400,3,24,.74); cover=np.clip(field(15,80,260)*.9+.55,0,1); h*=np.where(h>0,np.clip(cover*1.6-.25+.5*(t>0),0,1),0); v=.60+.045*(br-.5)*2+.025*fine; c=tone(v,.2*low); k=h>.08; cc=(.66+.10*t)[...,None]*np.where(((t*7)%1>.5)[...,None],warm,cool)*(.74+.30*h[...,None]); c[k]=cc[k]; c*=(1-.34*s*(h<.08))[...,None]; gr=(np.clip(field(14,90,300)-.5,0,1)*(1-.7*np.clip(h*1.6,0,1)))[...,None]; c=c*(1-gr)+c*np.array([.66,.80,.52])*gr; save(out,'grit',1.7*h+.06*fine,c)
