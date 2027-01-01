"""Small things: a fighter with an own skeleton, a rope, a harpoon, a gull, a rowing boat, the goddess's seal picture."""
from kit import *
from PIL import Image, ImageDraw
def flat(c): return lambda p,x,n: (np.tile(c,(len(p),1))*(.85+.25*noise(p,.8,2))[:,None],0.)
B=Body(cell=.5); B.chain('root',[[0,3,0]],[1]); B.chain('head',[[0,4.1,0]],[.6],0)
for s,n in ((1,'L'),(-1,'R')): B.chain('arm'+n,[[s*1.1,3.8,0],[s*1.5,2.9,0]],[.5,.5],0); B.chain('leg'+n,[[s*.5,2,0],[s*.5,1,0]],[.5,.5],0)
j=B.chains; CL,LE,ST,SK,HA=[hx(c) for c in ('#6a1b26','#3a2c22','#8b8f94','#b08f74','#2a1d16')]
slab(B,V(0,3,0),(2,2,1),flat(CL),joint=0); slab(B,V(0,3.2,0),(2.12,1.3,1.14),flat(ST),joint=0); slab(B,V(0,2.05,0),(2.1,.35,1.1),flat(LE),joint=0); slab(B,V(0,4.6,0),(1.15,1.15,1.15),flat(SK),joint=j['head'][0]); slab(B,V(0,4.85,-.08),(1.28,.9,1.28),flat(HA),joint=j['head'][0]); slab(B,V(0,2.6,-.72),(2.0,3.4,.12),flat(CL*.8),joint=0,taper=.8)
for s,n in ((1,'L'),(-1,'R')):
    a=j['arm'+n][0]; l=j['leg'+n][0]; slab(B,V(s*1.5,3.5,0),(.95,1.05,.95),flat(ST),joint=a); slab(B,V(s*1.5,2.5,0),(.88,1.1,.88),flat(SK),joint=a+1); slab(B,V(s*.5,1.5,0),(.95,1.05,.95),flat(LE),joint=l); slab(B,V(s*.5,.5,0),(.95,1.,1.05),flat(LE*.7),joint=l+1)
B.save('/tmp/L/out/man')
B=Body(cell=6); P=np.stack([np.zeros(16),np.zeros(16),np.linspace(0,150,16)],-1); B.chain('rope',P,.4); tube(B,np.c_[P,np.full(16,.42)],lambda u,v,p,n:(np.tile(hx('#8d7a58'),(len(p),1)),0.),n=46,sides=5,bones=['rope']); B.save('/tmp/L/out/rope')
B=Body(cell=1); B.chain('h',[[0,0,0]],[1]); tube(B,[[0,0,-9,.16],[0,0,6,.16]],lambda u,v,p,n:(np.tile(hx('#4a3626'),(len(p),1)),0.),n=3,sides=6,joint=0); tube(B,[[0,0,6,.2],[0,0,6.6,.62],[0,0,9.4,.02]],lambda u,v,p,n:(np.tile(hx('#b9ad92'),(len(p),1)),0.),n=5,sides=4,sq=.35,joint=0); B.save('/tmp/L/out/harpoon')
B=Body(cell=2); B.chain('b',[[0,0,0]],[1]); B.chain('wL',[[.3,0,0],[2,0,0]],[.3,.3],0); B.chain('wR',[[-.3,0,0],[-2,0,0]],[.3,.3],0); g=flat(hx('#d9d6cc')); tube(B,[[0,0,-1.6,.12],[0,0,0,.42],[0,.1,1.2,.26],[0,0,1.9,.04]],lambda u,v,p,n:g(p,0,n),n=8,sides=6,joint=0)
for s,n in ((1,'wL'),(-1,'wR')): blade(B,V(s*.2,.1,.2),V(s,.05,-.1),V(0,0,1),4.6,1.5,lambda u,v,p:(lerp(hx('#d9d6cc'),hx('#3a3d42'),sm(.6,.9,u)[:,None]),0.),bones=[n],shape=(.9,1,.8,.45,.02))
B.save('/tmp/L/out/gull')
B=Body(cell=1); B.chain('hull',[[0,0,0]],[3]); zs=np.linspace(-12,12,11); w=3.6*np.sqrt(np.maximum(1-(zs/12.4)**2,0)); Q=np.array([[V(-a,2.2+.0*z,z),V(-a*.8,.2,z),V(0,-1.0+abs(z)*.10,z),V(a*.8,.2,z),V(a,2.2,z)] for a,z in zip(w,zs)]); W=flat(hx('#4a3324')); B.grid(Q,np.zeros((11,5,2)),lambda p,x,n:W(p,x,n),both=True,joint=0,hard=.5)
for z in (-6,0,6): slab(B,V(0,1.2,z),(5.8,.3,1.2),W,joint=0)
slab(B,V(0,2.7,10.4),(.7,1.1,.7),lambda p,x,n:(np.tile(V(1.,.62,.25),(len(p),1)),1.),joint=0); B.save('/tmp/L/out/boat')
# ---- the seal: cuneiform wedges, an eye of the sea in the middle -----------------------------------------------------------------------------------------
N=2048; im=Image.new('L',(N,N),0); d=ImageDraw.Draw(im); c=N/2
def wedge(x,y,a,L,w=1.,v=255):
    u=V(math.cos(a),math.sin(a)); q=V(-u[1],u[0]); o=V(x,y); d.polygon([tuple(o+q*w),tuple(o-q*w),tuple(o+u*w*1.15+0*q),],fill=v); d.polygon([tuple(o+u*w*.35+q*w*.30),tuple(o+u*w*.35-q*w*.30),tuple(o+u*L)],fill=v)
def polar(r,a): return c+r*math.cos(a),c+r*math.sin(a)
for r,w in ((985,5),(962,2),(770,3),(560,5),(540,2)): d.ellipse([c-r,c-r,c+r,c+r],outline=255,width=w)
rg=np.random.default_rng(99)
for k in range(30):                                                                 # ring of signs
    a=k/30*2*math.pi; 
    for _ in range(rg.integers(3,6)):
        r=rg.uniform(800,925); b=a+rg.uniform(-.075,.075); x,y=polar(r,b); wedge(x,y,b+[math.pi,math.pi/2,math.pi*.75][rg.integers(0,3)],rg.uniform(50,105),13)
for k in range(48): a=k/48*2*math.pi; x,y=polar(758 if k%4 else 764,a); wedge(x,y,a+math.pi,60 if k%4 else 170,9 if k%4 else 17)
for k in range(8):                                                                  # eight streams turning inward
    for j_ in range(9): a=k/8*2*math.pi+j_*.085; r=735-j_*17; x,y=polar(r,a); wedge(x,y,a+math.pi*.62,58,11-j_*.6)
for s in (-1,1):                                                                    # the eye: two lids of wedges
    for k in range(15): t=(k-7)/7.; x=c+t*400; y=c+s*(1-t*t)*205; wedge(x,y,math.atan2(-s*2*t*205,400)+(0 if s<0 else math.pi),86,17)
for k in range(24): a=k/24*2*math.pi; x,y=polar(165,a); wedge(x,y,a+math.pi,70,12)
for k in range(4): a=k*math.pi/2; x,y=polar(70,a); wedge(x,y,a+math.pi,66,20)
for s in (-1,1): 
    for j_ in range(3): wedge(c+s*(425+j_*36),c,0 if s>0 else math.pi,60,15-j_*2)
im=im.resize((1024,1024),Image.LANCZOS); im.save('/tmp/L/out/seal.png')
