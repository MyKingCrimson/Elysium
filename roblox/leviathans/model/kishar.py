"""Kishar, the Drowned Shore: the Orchard's Sea. An armoured crawler so old that a coast has settled on her back; she walks the seabed on eight
towers of legs, so when the tide draws away the island stands up."""
from seakin import *
rng=np.random.default_rng(12); B=Body(cell=2.2); K=Kin(B,seed=3,olive=hx('#3d4230'),tan=hx('#86765a')); H0=0.                       # y=0: rim of the shell
B.chain('hull',[[0,20,-190],[0,30,-60],[0,30,60],[0,18,170]],[60,95,95,60])
ROCK,WET,WEED,SAND,STONE=[hx(c) for c in ('#4b4f4e','#23292a','#4a5230','#7f745c','#8d8878')]
# ---- shell and shore: one clay --------------------------------------------------------------------------------------------------------------
C=Clay((-190,-52,-262),(190,176,232),2.3)
C.ball((0,4,-10),(156,62,206),30); C.ball((0,2,-120),(118,50,112),30); C.ball((0,10,92),(120,52,92),30); C.ball((0,-50,-10),(170,46,220),18,cut=True)
for i,(x,z,r,h) in enumerate(((-36,-70,44,58),(20,-104,36,44),(-70,-18,30,30),(52,30,34,26),(-10,74,40,20),(74,-50,28,34))): C.cone((x,34,z),(x+rng.uniform(-9,9),50+h,z+rng.uniform(-9,9)),r,r*.42,20)
C.cone((-44,60,-78),(-58,142,-92),22,9,12); C.cone((-26,70,-64),(-20,118,-56),15,7,9); C.cone((24,60,-108),(34,112,-120),17,8,10)              # the crag
C.cone((92,36,-44),(100,82,-52),13,6,8)
C.bake()
def terr(p):
    up=sm(26,46,p[:,1]); st=np.abs(((p[:,1]+noise(p,.03,2,4)*7)/9.)%1-.5)*2; d=noise(p,.032,3,1)*7+noise(p,.12,2,2)*2.2; pl=cells(p*V(1,.35,1),.021); rim=(1-up)*(3.6*sm(.02,.18,pl[:,1]-pl[:,0])-2.2+1.6*np.sin(p[:,2]*.0)); return up*(d+(st-.5)*1.7*sm(-.4,.4,noise(p,.02,2,14))+noise(p,.06,2,15)*2.5)+rim
C.push(terr,16)
def shore(p,n,sh):
    y=p[:,1]; up=n[:,1]; ns=noise(p,.05,3,6); c=lerp(ROCK*.55,ROCK*1.15,sm(-.4,.7,ns+noise(p*V(.3,3,.3),.09,2)*.6)[:,None]); flat=sm(.60,.84,up); c=lerp(c,WEED*lerp(.6,1.25,sm(-.5,.6,noise(p,.18,2,8)))[:,None],(flat*sm(-.55,.1,ns)*sm(30,56,y))[:,None]); c=lerp(c,SAND*.30,(flat*(1-sm(48,64,y+ns*12))*sm(20,38,y)*.9)[:,None])
    pl=cells(p*V(1,.35,1),.021); e=pl[:,1]-pl[:,0]; sh_=K.skin(p,sh*0,np.full(len(p),.35),2.); gr=np.abs(((pl[:,0]*9+ns*.5)%1)-.5)*2; sh_=lerp(sh_,K.seam*.62,(sm(.75,.98,gr)*.12)[:,None]); sh_=lerp(DARK,sh_,sm(.0,.10,e)[:,None]); sh_=lerp(sh_,K.bone*.8,(sm(.30,.55,noise(p,.16,2,11))*sm(.2,.6,ns)*.7)[:,None])
    k=sm(20,40,y+ns*10); c=lerp(sh_,c,k[:,None]); c=lerp(c,WET,(sm(.35,.8,sh)*.8)[:,None]); return c*(1-.55*sh)[:,None],0.
B.clay(C,15000,shore,bones=['hull'],hard=.72,cell=2.6)
top=lambda x,z,lo=-4: C.hit((x,20,z),(0,1,0),200)[1]+lo
# ---- what the tide has left her: a drowned village, its arch and tower, a wreck, anchors --------------------------------------------------------
def st(p,x,n):
    y=p[:,1]; c=lerp(STONE*.55,STONE*1.08,sm(-.5,.6,noise(p,.22,3,3))[:,None]); cr=np.abs(((y/3.1)%1)-.5)*2; c=c*(1-.35*sm(.84,.97,cr))[:,None]; c=lerp(c,WEED*.7,(sm(.05,.5,noise(p*V(1,.4,1),.12,2,5)+ (n[:,1]>.5)*.5)*.75)[:,None]); return c,0.
def block(x,y,z,w,h,d,ry=0,rx=0,rz=0,tp=.96): slab(B,V(x,y+h/2,z),(w,h,d),st,rot((0,1,0),ry)@rot((1,0,0),rx)@rot((0,0,1),rz),taper=tp,jit=.05,rng=rng,joint=1 if z<0 else 2,cell=1.6)
def arch(x,z,w,h,ry,broken=0,th=6.):
    y=top(x,z); R=rot((0,1,0),ry)
    for a in range(11):
        if broken and a in (6,7): continue
        t=a/10*math.pi; c=V(-math.cos(t)*w/2,h*.55+math.sin(t)*h*.45,0); q=V(x,y,z)+R@c; slab(B,q,(th*1.05,h*.17,th*1.2),st,R@rot((0,0,1),-(t-math.pi/2)+0)@rot((0,0,1),math.pi/2),taper=.98,jit=.06,rng=rng,joint=1 if z<0 else 2,cell=1.6)
    for s in (-1,1):
        q=V(x,y,z)+R@V(s*w/2,0,0)
        for k in range(4): slab(B,q+V(0,h*.55*(k+.45)/4,0),(th*1.25,h*.15,th*1.4),st,R@rot((0,1,0),rng.uniform(-.05,.05)),taper=.97,jit=.05,rng=rng,joint=1 if z<0 else 2,cell=1.6)
arch(-6,34,30,44,.5); arch(26,-22,24,34,-.35,1); arch(-40,8,20,27,1.1)
x,z=48,-34; y=top(x,z)                                                                                                       # the leaning bell tower, top open to the sky
for k in range(7): block(x+k*1.0,y+k*10,z-k*.7,17-k*.7,10.6,17-k*.7,.3,0,-.10)
for s in ((-1,-1),(-1,1),(1,-1),(1,1)): block(x+7.6+s[0]*4.6,y+70,z-5+s[1]*4.6,3,11,3,.3,0,-.10)
block(x+8.8,y+81,z-5,14,3.4,14,.3,0,-.10); 
for i in range(17):                                                                                                             # broken house walls and steps
    a=rng.uniform(0,6.28); r=rng.uniform(20,96); x,z=r*math.cos(a)*.95,10+r*math.sin(a)*1.15; 
    if math.hypot(x+40,z+76)<44: continue
    y=top(x,z,-3); w=rng.uniform(10,19); ry=rng.uniform(0,3); block(x,y,z,w,rng.uniform(6,15),3,ry,0,rng.uniform(-.06,.06)); q=rot((0,1,0),ry)@V(w/2,0,5); block(x+q[0],y,z+q[2],3,rng.uniform(5,17),rng.uniform(8,13),ry)
for i in range(9): x,z=-24+i*7.5,62+i*3.5; block(x,top(x,z,-2),z,3.6,rng.uniform(9,22),3.6,.4,0,rng.uniform(-.09,.09),.85)                # a row of columns
def wood(u,v,p,n): c=lerp(hx('#2d241c'),hx('#5d5040'),sm(-.4,.6,noise(p*V(1,.3,1),.3,2,2))[:,None]); return lerp(c,WEED*.6,(sm(.1,.5,noise(p,.1,2,4))*.6)[:,None]),0.
wx,wz=-86,58; wy=top(wx,wz,0); R=rot((0,1,0),.9)@rot((0,0,1),.38)                                                          # a wreck on its side
for i in range(11):
    t=i/10; L=36*(t-.5)*2; w=13*math.sin(math.pi*min(1,t*.85+.12))**.6
    for s in (-1,1): P=[V(0,-3,L),V(s*w*.8,1,L),V(s*w,10,L),V(s*w*.8,19-(i*7%5)*1.7,L)]; tube(B,[[*(V(wx,wy+3,wz)+R@q),1.3-.2*k] for k,q in enumerate(P)],wood,n=7,sides=5,joint=2,cell=1.2)
tube(B,[[*(V(wx,wy+3,wz)+R@V(0,-3,q)),1.9] for q in (-40,0,41)],wood,n=5,sides=5,joint=2); tube(B,[[*(V(wx,wy+3,wz)+R@q),r] for q,r in ((V(0,-2,6),1.9),(V(1,30,5),1.4),(V(2,56,2),.6))],wood,n=6,sides=6,joint=2)
def kelp(u,v,p): return lerp(WEED*.75,hx('#6a6433')*.8,sm(.2,1,u)[:,None])*(.7+.4*noise(p,.3,2))[:,None],np.where(np.abs(v)>.86-.25*np.abs(np.sin(u*22)),-1.,0.)
for i in range(120):                                                                                                            # kelp hanging from the rim
    a=i/120*2*np.pi+rng.uniform(-.02,.02); d=V(math.cos(a),0,math.sin(a)); b=C.hit((0,7,-10),d,260)-d*2; L=rng.uniform(26,74); blade(B,b+V(0,rng.uniform(-2,9),0),V(d[0]*.18,-1,d[2]*.18),np.cross(d,V(0,1,0)),L,rng.uniform(5,11),kelp,bend=-.06,shape=(.6,1,.95,.8,.6,.2),bones=['hull'],cell=1.8)
# ---- rim plates and light rows, the family mark ---------------------------------------------------------------------------------------------
for i in range(46):
    a=i/46*2*np.pi; d=V(math.cos(a),0,math.sin(a)); 
    if d[2]>.88: continue
    b=C.hit((0,-1,-10),d,260); K.plates([b-d*1.0],[unit(d+V(0,-.25,0))],[np.cross(V(0,1,0),d)],17,9.5,['hull'],1.2,glow=.55)
# belly: dark, segmented
D=Clay((-150,-52,-230),(150,20,200),2.6); D.ball((0,-6,-12),(138,28,196),14)
for i in range(9): D.cone((-104,-24,-150+i*36),(104,-24,-150+i*36),9,9,9)
D.bake(); B.clay(D,3600,lambda p,n,sh:(lerp(K.skin(p,sh,np.full(len(p),.7),2),K.seam*.5,(sm(.6,.95,np.abs(((p[:,2]+150+18)/36%1)-.5)*2)*.5)[:,None]),0.),bones=['hull'],cell=2.6)
# ---- eight walking towers -----------------------------------------------------------------------------------------------------------------
for i,(z,fz,L) in enumerate(((104,.62,1.0),(34,.18,1.06),(-44,-.22,1.06),(-122,-.66,.98))):
    for s,nm in ((1,'L'),(-1,'R')):
        b=V(s*102,-10,z); P=[b,b+V(s*66,30,fz*46)*L,b+V(s*124,-44,fz*104)*L,b+V(s*118,-168,fz*116)*L,b+V(s*112,-262,fz*112)*L]; K.limb(f'leg{i}{nm}',P,np.array([24,19,14.5,10.5,2.2])*L,1 if z<0 else 2,2.2,spur=True,sides=9)
        for j in range(4):                                                                                                       # armour: each joint wears an overlapping cuff, old and chipped
            for g,(t0,t1,w0,w1) in enumerate(((.02,.30,1.42,1.20),(.26,.52,1.34,1.12))):
                if j==3 and g: continue
                q0,q1=lerp(P[j],P[j+1],t0),lerp(P[j],P[j+1],t1); R0=(np.array([24,19,14.5,10.5,2.2])*L); ra,rb=lerp(R0[j],R0[j+1],t0)*w0,lerp(R0[j],R0[j+1],t1)*w1; jg=rng.uniform(-.09,.09,16)
                def cuff(u,v,p,n): c=lerp(K.hide*.9,K.olive*.95,sm(-.4,.4,noise(p,.06,3,21))[:,None]); c=lerp(c,K.bone*.55,(sm(.72,1,1-u)*.0+sm(.80,1,u)*.55*sm(-.3,.4,noise(p,.15,2,22)))[:,None]); ba=cells(p,.14)[:,0]; c=lerp(c,K.bone*.8,((ba<.27)&(noise(p,.035,2,23)>.24))[:,None]*.5); gr=np.abs(((u*5+noise(p,.05,2,7)*.6)%1)-.5)*2; return c*(1-.35*sm(.7,1,gr))[:,None],0.
                tube(B,[[*q0,ra*.80],[*lerp(q0,q1,.25),ra],[*lerp(q0,q1,.7),(ra+rb)/2*1.05],[*q1,rb*1.10],[*lerp(q0,q1,.985),rb*.72]],cuff,n=13,sides=14,bones=[f'leg{i}{nm}'],hard=.5,cell=3.6,rf=lambda u,v,jg=jg:1+jg[(np.round(v*16).astype(int))%16]*sm(.5,1,u)+.06*np.cos(v*2*np.pi*4))
        for k in range(3): q=lerp(P[2],P[3],.2+.28*k); K.claw(q+V(s*9,0,0),(0,-1,0),(s,0,0),20,4.5,[f'leg{i}{nm}'],1.6)
# ---- neck and head: she hangs it low and combs the sand; great shovelling arms --------------------------------------------------------------
P=np.array([[0,-6,150],[0,-6,186],[0,-14,220],[0,-26,252]],float); B.chain('neck',P,[34,29,25,22],3)
tube(B,np.c_[P,[40,33,27,21]],lambda u,v,p,n:(lerp(K.skin(p,np.zeros(len(p)),np.minimum(v,1-v)*2,1.6),K.seam*.6,(sm(.6,.95,np.abs(((u*7)%1)-.5)*2)*.55)[:,None]),0.),n=16,sides=14,bones=['neck','hull'],hard=.5,rf=lambda u,v:1+.08*np.cos(u*7*2*np.pi)); 
K.head((0,-26,264),1.12,B.chains['neck'][0]+3,legs=6,leglen=1.5,crest=.55,whips=2,whiplen=260)
B.save('/tmp/L/out/kishar')
