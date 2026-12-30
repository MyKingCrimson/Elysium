"""The great fire: a field of burning oil 24 pictures long, built from seventeen pieces of the gas simulation, three sheets of 1024.
Usage: python3 make_great.py <folder with fire_*.bin>"""
import sys,re,numpy as np
from PIL import Image
import os
HERE=os.path.dirname(os.path.abspath(__file__))
src=open(os.path.join(HERE,'make_flames.py')).read()
exec(src[:src.index("# --- the flare")])   # its helpers: film, frame, noise, lay, save
WALL,WALL1,TOWER,TOWER2=film('wall2'),film('wall'),film('tower'),film('tower2')
SIM=[WALL,TOWER,TOWER2,WALL1]
RAMP=[(0,(0,0,0)),(.16,(.22,.012,.004)),(.32,(.80,.075,.014)),(.48,(1,.25,.035)),(.66,(1,.47,.085)),(.84,(1,.72,.24)),(1,(1,.92,.62))]
def piece(k,f,w,h,foot,seed,gain):
    """One flame of the simulation as heat, smoke light and cover, its sides and foot softened."""
    a=frame(SIM[k],int(f)); a=small(a,w,h); y=np.linspace(1,0,h)[:,None]; x=np.linspace(0,1,w)[None]
    q=max(10,w//7); j=.06*(noise(h,w,seed,q,q)*.5+noise(h,w,seed+1,max(5,q//2),max(5,q//2))*.3)
    m=ss(.0,.34,x+j)*ss(1.,.66,x+j)*ss(1.,.55,y+j*1.6)*ss(0,foot+.04,y-foot*(abs(x-.5)*2)**2.4*.9+j)
    return np.stack([np.clip(a[...,0],0,1)*gain*m,a[...,1]*m,np.clip(a[...,3],0,1)*m],-1)
def put(to,p,x,y,fn):
    H,W=to.shape[:2]; h,w=p.shape[:2]; x0=int(x-w/2); y1=int(H-y); y0=y1-h
    a,b,c,d=max(0,x0),min(W,x0+w),max(0,y0),min(H,y1)
    if b>a and d>c: to[c:d,a:b]=fn(to[c:d,a:b],p[c-y0:d-y0,a-x0:b-x0])
def calm(out,ao):
    """Pale fire seen through smoke or fading out must not turn olive: no colour holds more yellow than the ramp gives a flame as red as it, and thin fire is red."""
    c=out/np.maximum(ao,1e-3); R=c[...,0]; k=ss(.25,.85,ao[...,0])
    for i in (1,2):
        lim=np.interp(R,[0,.22,.80,.97,1.],[0,RAMP[1][1][i],RAMP[2][1][i],RAMP[3][1][i],1.]); c[...,i]=np.minimum(c[...,i],lim*k+np.interp(R,[0,.8,1.],[0,RAMP[2][1][i],RAMP[3][1][i]])*(1-k))
    return np.concatenate([c*ao,ao],-1).astype(np.float32)
def great(f,W=1024,H=512,seed=7):
    """A field of burning oil seen from a ship. The heat of all flames is joined first and coloured once, so they melt into one body of fire instead of lying over each other like cards."""
    # columns: heat, smoke light, smoke cover
    back=np.zeros((H,W,3),np.float32); fire=back.copy(); front=back.copy()
    def flame(to,p):                                      # a nearer flame hides a part of the farther one and adds its own heat
        q=to.copy(); hide=p[...,2]*.55; q[...,0]=to[...,0]*(1-hide)+p[...,0]*(1-.35*to[...,0]*(1-hide)); q[...,1]=np.maximum(to[...,1],p[...,1]); q[...,2]=1-(1-to[...,2])*(1-p[...,2]); return q
    def smoke(to,p):
        q=to.copy(); q[...,1]=to[...,1]*(1-p[...,2])+p[...,1]*p[...,2]; q[...,2]=1-(1-to[...,2])*(1-p[...,2]); return q
    n=[0]
    def add(to,k,x,y,w,h,g,fn):
        i=n[0]; n[0]+=1; ph=int(np.random.default_rng(seed*100+i).integers(0,48))
        p=piece(k,f+ph,int(w*W),int(h*H),.10,i*3+1,g); put(to,p[:,::-1] if i%2 else p,x*W,y*H,fn)
    for i,(x,w,h,y) in enumerate([(.34,.56,.80,.20),(.66,.50,.76,.20),(.18,.36,.52,.14),(.84,.32,.50,.14)]): add(back,1+i%2,x,y,w,h,1.,smoke)
    for k,x,w,h,y,g in ((1,.52,.60,.90,.05,1.),(2,.28,.50,.70,.04,1.),(1,.75,.46,.66,.04,1.),(0,.46,.80,.50,.02,.8),(3,.16,.40,.38,.02,.85),(0,.85,.36,.36,.02,.85),(3,.62,.62,.32,.01,.8),(0,.34,.60,.26,.0,.8),(3,.80,.38,.18,.0,.8),(0,.17,.34,.16,.0,.8)): add(fire,k,x,y,w,h,g,flame)
    for i,(x,w,h,y) in enumerate([(.40,.48,.56,.44),(.70,.40,.46,.40),(.22,.34,.36,.32)]): add(front,2-i%2,x,y,w,h,1.,smoke)
    y=np.linspace(1,0,H)[:,None]
    hot=fire[...,0]*(1.12-.95*ss(.05,.95,y)); hot=np.clip(.90*hot/(1+.10*hot),0,1); hot=ss(.06,1.05,hot)*.45+hot*.55
    c=np.stack([np.interp(hot,[q[0] for q in RAMP],[q[1][i] for q in RAMP]) for i in range(3)],-1)
    al=np.clip(np.maximum(ss(.05,.26,hot),fire[...,2]*.7*ss(.02,.16,hot)),0,1)[...,None]
    tint=np.array([1.0,.075,.018])
    def lit(s,g): return s[...,1:2]*tint*g*np.exp(-y*1.6)[...,None]+np.array([.030,.004,.003])
    ab=(ss(.30,.72,back[...,2]*(1-.35*ss(.5,.0,y)))*.94)[...,None]; out=lit(back,1.3)*ab
    out=c*al+out*(1-al); ao=1-(1-ab)*(1-al)
    af=(ss(.30,.70,front[...,2]*ss(.28,.62,y)*(1-.75*ss(.30,.60,hot)))*.80)[...,None]
    out=lit(front,1.5)*af+out*(1-af); ao=1-(1-ao)*(1-af)
    return calm(out,ao)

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
            win=(ss(0,.20,x+.09*NZ)*ss(1,.80,x+.09*NZ)*ss(1.,.93,y)*ss(0,.012,y))[...,None]; g=g*win; g=calm(g[...,:3],g[...,3:])
            g=g.reshape(256,2,512,2,4).mean((1,3)); sheet[j//2*256:j//2*256+256,j%2*512:j%2*512+512]=g
        save(sheet,'great%d'%(s0+1))

    # the low flame: one short life in sixteen moments, two pictures of it; its foot dissolves into the oil
    for name,kinds in (('lick',((3,.38,.60,.58,5),(0,.64,.54,.44,9),(3,.52,.80,.30,13))),('lick2',((1,.56,.44,.72,21),(3,.34,.50,.40,25),(0,.60,.76,.26,33)))):
        sheet=np.zeros((1024,1024,4),np.float32)
        for j in range(16):
            t=(j+.5)/16; e=np.sin(np.pi*t**.75); g=np.zeros((256,256,3),np.float32)
            for k,x,w,h,sd in kinds:
                p=piece(k,sd*3+j*1.5,int(w*256),max(12,int(h*256*(.15+.85*e))),.10,sd,1.05); put(g,p,x*256,14,lambda a,b:np.maximum(a,b))
            y=np.linspace(1,0,256)[:,None]; x=(np.arange(256)+.5)[None]/256; wob=noise(256,256,900,16,16)*.04
            hot=np.clip(g[...,0]*(1.15-1.*ss(.05,.60,y))*(.25+.85*e)*(.45+.55*ss(.04,.20,y+wob)),0,1)
            c=np.stack([np.interp(hot,[q[0] for q in RAMP],[q[1][i] for q in RAMP]) for i in range(3)],-1)
            al=(ss(.07,.30,hot)*ss(.04,.36,x+wob)*ss(.96,.64,x+wob)*ss(1,.9,y)*ss(.04,.22,y+wob))[...,None]
            foot=ss(.0,.9,al); c=c*foot+np.array([.8,.075,.014])*(1-foot)
            cell=calm(c*al,al); sheet[j//4*256:j//4*256+256,j%4*256:j%4*256+256]=cell[:,::-1] if name=='lick2' else cell
        save(sheet,name)
