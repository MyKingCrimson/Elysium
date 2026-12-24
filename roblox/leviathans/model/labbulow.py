"""Labbu asleep at low tide, for pictures: thirteen worn stones in the wet sand of the reef, a round pool in their middle, nothing else to see."""
from seakin import *
rng=np.random.default_rng(12); B=Body(cell=2.2); B.chain('all',[[0,0,0]],50)
SAND,WET,ROCK,CORAL,LIME,WEED=[hx(c) for c in ('#8d7f6a','#4f483e','#57595a','#8c7466','#b6ae97','#3c4629')]
ST=[]
for k in range(13):
    a=k/13*2*np.pi+.12+rng.uniform(-.05,.05); q=118+rng.uniform(-7,7); ST.append((math.sin(a)*q,math.cos(a)*q,rng.uniform(62,112)*(.42 if k in (3,9) else 1.18 if k%4==0 else 1),rng.uniform(13,18),a))
def ground(p):
    x,z=p[...,0],p[...,2]; r=np.hypot(x,z); q=np.stack([x,0*x,z],-1); h=1.1+6.5*noise(q,.013,3,5)+1.3*noise(q,.05,2,6)+.35*np.sin(x*.42+z*.2+noise(q,.03,2,7)*5)
    h=h-24*np.exp(-(r/62)**4)+3.2*np.exp(-((r-118)/34)**2)
    for sx,sz,H,w,a in ST: d=np.hypot(x-sx,z-sz); h=h+7.5*np.exp(-(d/(w*1.7))**2)
    return h-sm(900,2300,r)*7
R=np.r_[np.linspace(2,330,84),np.geomspace(336,2600,70)]; A=np.linspace(0,2*np.pi,220,endpoint=False); RR,AA=np.meshgrid(R,A,indexing='ij'); Q=np.stack([np.sin(AA)*RR,0*RR,np.cos(AA)*RR],-1); Q[...,1]=ground(Q)
def sand(p,x,n):
    c=lerp(WET*.8,SAND*.8,(sm(2,12,p[:,1]+noise(p,.06,2,8)*3)*.75)[:,None]); c=c*(.86+.2*noise(p,.5,2,9))[:,None]; w=sm(-.02,.22,noise(p,.045,3,14))*sm(-3,0,p[:,1]); c=lerp(c,WEED*(1.0+.6*noise(p,.3,2,3))[:,None],(w*.85)[:,None]); s=cells(p*V(1,0,1),.16)[:,0]; return lerp(c,LIME*.8,((s<.16)&(noise(p,.03,2,2)>.1))[:,None]*.7),0.
B.grid(Q,np.stack([RR,AA],-1),sand,close=True,flip=True,hard=.25,smooth=True,cell=9,joint=0)
def stone(sx,sz,H,w,a,k,lean=0):
    o=V(math.sin(a),0,math.cos(a)); s=V(math.cos(a),0,-math.sin(a)); g=float(ground(V(sx,0,sz))); b=V(sx,g-16,sz); up=unit(V(0,1,0)+o*rng.uniform(-.13,.09)+s*rng.uniform(-.13,.13)); f=np.array([0,.2,.45,.68,.84,.94,.985,1.,1.]); rr=np.array([1.12,1.08,1.0,.94,.90,.82,.66,.34,.01])*w; P=b+up*((H+16)*f)[:,None]; sl=rng.uniform(-.5,.5); ks=1+rng.uniform(-.14,.14,(9,8))
    N=8; ph=np.linspace(0,2*np.pi,N,endpoint=False)+rng.uniform(0,1); sq=np.maximum(np.abs(np.cos(ph)),np.abs(np.sin(ph)))**-.55; G=P[:,None]+(o[None,None]*np.cos(ph)[None,:,None]*.62+s[None,None]*np.sin(ph)[None,:,None]*1.12)*(rr[:,None]*ks*sq)[...,None]
    G=G+up*((G-P[:,None])@s*sl*sm(.55,1,f)[:,None]+noise(G,.12,2,k)*3*sm(.6,1,f)[:,None])[...,None]
    def paint(p,x,n):
        h=p[:,1]-g; c=lerp(ROCK*.62,ROCK*1.15,sm(-.4,.5,noise(p*V(1,.35,1),.08,3,3+k))[:,None]); c=lerp(c,CORAL*.8,(sm(.1,.45,noise(p,.05,3,20+k))*.6)[:,None]); ln=1-sm(.42,.62,h/H+noise(p,.06,2,4)*.12); c=lerp(c,WEED,(ln*sm(-.35,.2,noise(p*V(1,.3,1),.12,2,40+k))*.85)[:,None]); s_=cells(p,.34)[:,0]; c=lerp(c,LIME*.8,((s_<.24)&(noise(p,.05,2,30+k)>0)&(h<H*.75))[:,None]*.6); return c*(.55+.45*sm(-2,14,h))[:,None],0.
    B.grid(G,np.stack(np.meshgrid(f,ph,indexing='ij'),-1),paint,close=True,flip=True,hard=.9,cell=1.5,joint=0)
for k,s in enumerate(ST): stone(*s,k)
for k in range(46):                                                                       # loose reef rock and fallen pieces round about
    a=rng.uniform(0,6.28); q=rng.choice([rng.uniform(150,420),rng.uniform(300,1300)]); w=rng.uniform(4,13)*(1+q/900); stone(math.sin(a)*q,math.cos(a)*q,w*rng.uniform(.3,.8),w,rng.uniform(0,6),60+k)
B.save('/tmp/L/out/labbulow')
for x in range(-160,-40,20): print(x,[round(float(ground(V(x,0,z))),1) for z in range(-200,-120,10)])
