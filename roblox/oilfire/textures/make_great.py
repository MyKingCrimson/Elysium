"""The great fire: a field of burning oil 24 pictures long, built from about forty pieces of the gas simulation, three sheets of 1024.
Usage: python3 make_great.py <folder with fire_*.bin>"""
import sys,re,numpy as np
from PIL import Image
import os
HERE=os.path.dirname(os.path.abspath(__file__))
src=open(os.path.join(HERE,'make_flames.py')).read()
exec(src[:src.index("# --- the flare")])   # its helpers: film, frame, noise, lay, save
WALL,WALL1,TOWER,TOWER2=film('wall2'),film('wall'),film('tower'),film('tower2')
SIM=[WALL,TOWER,TOWER2,WALL1]
RAMP=[(0,(0,0,0)),(.22,(.20,.008,.004)),(.45,(.72,.045,.014)),(.65,(1,.17,.03)),(.85,(1,.42,.085)),(1,(1,.74,.30))]
def piece(k,f,w,h,foot,seed,hot_gain,lit,thick=1.):
    a=frame(SIM[k],int(f)); H,W=a.shape[:2]
    a=small(a,w,h); H,W=h,w; y=np.linspace(1,0,H)[:,None]; x=np.linspace(0,1,W)[None]
    q=max(10,w//7); na=noise(H,W,seed,q,q)*.5+noise(H,W,seed+1,max(5,q//2),max(5,q//2))*.3
    j=.05*na
    edge=ss(.02,.24,x+j)*ss(.98,.76,x+j)*ss(1.,.66,y+j*1.4)
    edge=edge*ss(0,foot+.02,y-foot*(abs(x-.5)*2)**2.4*.9+j)
    heat,smoke,cover=a[...,0],a[...,1],a[...,3]
    m=edge
    hot=(heat**.86)*(1.-(.28*y if k in(0,3) else .62*ss(.30,.95,y)))*hot_gain
    ht=np.exp(-((y-.17)/.17)**2)*np.clip(1-(abs(x-.5)*2)**2,0,1); hot=np.clip(hot*.80+ht*.20*ss(.45,.95,hot),0,.97)
    hot=hot*(.30+.70*ss(0,.75,m))                       # where a flame ends it cools to red, it never turns into brown glass
    c=np.stack([np.interp(hot,[q[0] for q in RAMP],[q[1][i] for q in RAMP]) for i in range(3)],-1)
    al=np.clip(np.maximum(cover*.98*thick,ss(.12,.42,hot)),0,1)*ss(0,.55,m)
    under=np.exp(-y*1.5)
    sm=(smoke*(1-ss(.1,.5,hot)))[...,None]*np.array([.85,.060,.016])*lit*under[...,None]+np.array([.012,.006,.006])
    return np.concatenate([(c+sm)*al[...,None],al[...,None]],-1)
def over(to,p,x,y): lay(to,p,x,y)
def great(f,W=1024,H=512,seed=7):
    """A field of burning oil seen from a ship: five rows deep, towers of smoke behind, tongues in front."""
    r=np.random.default_rng(seed); to=np.zeros((H,W,4),np.float32)
    env=lambda x:np.clip(np.sin(np.pi*np.clip(x,0,1))**.8,0,1)
    L=[]
    # big smoke rolling behind and over everything, its bellies red
    for i,(x,w,h,y) in enumerate([(.30,.42,.80,.18),(.66,.40,.74,.17),(.48,.50,.80,.20),(.17,.30,.56,.13),(.83,.30,.54,.12)]): L.append((0,1+i%2,x,y,w,h,.62,1.5))
    for i,(x,w,h) in enumerate([(.34,.36,.92),(.62,.34,.86),(.17,.26,.62),(.83,.25,.58),(.48,.30,.70)]): L.append((1,2-i%2,x,.09,w,h,1.05,1.2))
    for row,(n,y0,w0,h0,g) in enumerate([(6,.11,.32,.56,1.04),(8,.08,.27,.42,1.06),(9,.05,.21,.27,1.06),(12,.02,.15,.17,1.08)]):
        for i in range(n):
            x=(i+.5+(r.random()-.5)*.8)/n; e=env(x); s=.45+1.05*r.random()**1.5; L.append((row+2,0 if r.random()<.6 else 3,.07+.86*x,y0*e+.012*r.random(),w0*(.7+.6*r.random()),h0*s*(.35+.65*e),g*(.86+.18*r.random()),1.))
    for i,(row,k,x,y,w,h,g,l) in enumerate(L):
        ph=int(np.random.default_rng(seed*100+i).integers(0,48)); p=piece(k,f+ph,max(24,int(w*W)),max(24,int(h*H)),.10,i*3+1,g*1.13,l,1. if row<2 else .16)
        if i%2: p=p[:,::-1]
        over(to,p,x*W,y*H)
    # pale fire seen through smoke must not turn olive: no colour holds more yellow than the ramp gives a flame of that red
    al=np.maximum(to[...,3:],1e-3); c=to[...,:3]/al; R=c[...,0]
    G=np.interp(R,[0,.2,.72,.97,1.],[0,.009,.05,.17,.80]); B=np.interp(R,[0,.2,.72,.97,1.],[0,.004,.015,.03,.32])
    hot=ss(.90,1.,R); c[...,1]=np.minimum(c[...,1],np.maximum(G,hot*c[...,1])); c[...,2]=np.minimum(c[...,2],np.maximum(B,hot*c[...,2]))
    to[...,:3]=c*to[...,3:]
    return to

if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor as Q
    N=24
    with Q(4) as q: fr=list(q.map(great,[i*2 for i in range(N)]))
    from scipy.ndimage import zoom as Z
    NZ=noise(512,1024,77,40,40)
    for s0 in range(3):
        sheet=np.zeros((1024,1024,4),np.float32)
        for j in range(8):
            g=fr[s0*8+j]; H,W=g.shape[:2]
            y=np.linspace(1,0,H)[:,None]; x=(np.arange(W)+.5)[None]/W
            win=(ss(0,.10,x+.05*NZ)*ss(1,.90,x+.05*NZ)*ss(1.,.93,y)*ss(0,.012,y))[...,None]; g=g*win
            g=g.reshape(256,2,512,2,4).mean((1,3)); sheet[j//2*256:j//2*256+256,j%2*512:j%2*512+512]=g
        save(sheet,'great%d'%(s0+1))
