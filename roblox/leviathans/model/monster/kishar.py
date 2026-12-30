"""Kishar, the Drowned Shore. A tortoise the size of an island: she wades, so everything about her is weight. Four pillars under the corners,
a drawn-up belly a ship can pass below, a low wide neck to graze the sea floor, a clubbed tail that anchors her while she sleeps."""
from lk import *
ST=ramp('#2a1b16 #4f3226 #82553b #ad7c50 #cba06c #e0c494 #f2e3c2'); MOSS=ramp('#1c241d #303f2b #4a563a #6d7445 #99965f'); MASK=ramp('#231c18 #51443a #8d7d68 #baa98b #dccdaf #efe4cb #fbf6e6'); INK=hx('#130f0d'); LIT=hx('#c4ec8c'); BLOS=ramp('#7a3d48 #b0636a #d99a94 #f2d2c2'); HORN=ramp('#1f1814 #44372b #7b6a52 #b8a585 #e6dabd')
LEGS=[(15.5,-12.5,1),(15.5,12.5,1),(-14.5,-12.5,0),(-14.5,12.5,0)]
def column(j,f,step):
    s=np.sign(j[1]); hip=V(j[0]*.80,j[1]*.70,25.5); el=V(j[0]+(3.2 if f else -2.4)+step*.5,j[1]+s*4.6,18.5); w=V(j[0]+(1.2 if f else -.6)+step*.8,j[1]+s*4.0,3.5); k=V(j[0]+(1.6 if f else -.2)+step,j[1]+s*4.2,-7.2); return hip,el,w,k
STEPS=(3.0,-1.5,-2.0,2.0)
def hitc(C,o,d):
    t=np.arange(0,16,.1); f=C.at(o+d*t[:,None]); i=int(np.argmax(f>0)); p=o+d*t[i]; e=np.eye(3)*.5; return p,unit(np.array([C.at(p+q)-C.at(p-q) for q in e]))
def torso(M):
    C=Clay((-33,-25,-12),(37,25,49),.43)
    C.ball((0,0,27.5),(25,17.5,9.2),1.); C.ball((-1,0,24),(22,14.5,6.4),1.5); C.ball((10,0,23.5),(11,11,6.5),2.); C.cone((14,0,25),(27,0,21.5),7.2,5.0,2.5); C.cone((-20,0,24),(-28,0,20),5.2,3.4,2.5)
    for j,st in zip(LEGS,STEPS):
        h,e,w,k=column(j[:2],j[2],st); s=np.sign(j[1]); C.chain([(*h,6.4),(*((h+e)/2+V(0,s*1.2,1.0)),6.0),(*e,4.9)],2.0); C.chain([(*e,4.8),(*((e*.6+w*.4)+V(-.8,s*.4,0)),4.7),(*w,3.6),(*k,4.3)],1.2); C.ball(e+V(1.0,s*1.2,.8),(2.6,2.3,3.0),.7)
        for q,r in ((V(1.6,s*2.4,0),1.3),(V(-1.9,s*2.0,.5),1.2)): C.cone(h+q*1.6+V(0,0,-1),e*.45+w*.55+q*1.1,r*1.2,r*.8,.8)      # cords of the leg
        for a in (-48,-16,16,48): d=V(math.cos(math.radians(a)),math.sin(math.radians(a)),0); C.chain([(*(k+V(0,0,-.6)),3.0),(*(k+d*4.4+V(0,0,-1.6)),2.0),(*(k+d*6.6+V(0,0,-3.0)),1.5)],.7)
    rg=np.random.default_rng(12); F=C.F.copy()
    for i in range(34):
        x=-17+34*((i*.618)%1); y=rg.uniform(-9,9)*math.sqrt(1-(x/21)**2); hh=(11.0-.42*abs(x+3)-.55*abs(y-3))*rg.uniform(.55,1.25)
        if abs(x-2)<7 and -9<y<1: hh=min(hh*.22,1.6)
        if hh<.8: continue
        z=27.5+9.2*math.sqrt(max(0,1-(x/25)**2-(y/17.5)**2)); r=rg.uniform(2.0,3.4); D_=np.abs((C.X[...,:2]-np.array([x,y],'f'))@np.array([[math.cos(i),-math.sin(i)],[math.sin(i),math.cos(i)]],'f')); up_=np.clip((C.X[...,2]-z)/max(hh,1),0,1); d=np.maximum(np.maximum(D_[...,0]-r*(1-.55*up_),D_[...,1]-r*.72*(1-.50*up_)),np.abs(C.X[...,2]-z)-hh+.55*((C.X[...,0]-x)*math.cos(i*2.4)+(C.X[...,1]-y)*math.sin(i*2.4))+.5*np.sin(C.X[...,0]*1.9+i)*np.cos(C.X[...,1]*1.7)); d=np.maximum(d,(D_.sum(-1)-r*1.35*(1-.3*up_))*.707); C.mix(d.astype('f'),.35)
    C.F=np.maximum(C.F,-(C.X[...,2]+11.6)).astype('f')
    rail=[column(j[:2],j[2],st) for j,st in zip(LEGS,STEPS)]
    def f(q,n,sh):
        x,y,z=q.T; w=wob(q,.16); w2=wob(q,.45,2); w3=wob(q,1.1,1); leg=(z<19+1.5*w)
        t=.46+.12*w+.06*w2+.04*w3; c=tone(ST,t); st_=(tri(z/2.7+.35*w+.12*w2)>.82)&leg; c[st_]=tone(ST,t-.18)[st_]
        ck=(np.abs(np.sin(.62*x+.9*y+1.3*w2+.35*z))<.06)&(n[:,2]<.5); c[ck]=tone(ST,t-.30)[ck]
        top=(n[:,2]+.30*w+.15*w2>.62)&(z>15); c[top]=tone(MOSS,.45+.28*w+.2*w2)[top]; dr=(z>13)&(tri(.31*(x+y)+.5*w+.2*w2)>.80)&(n[:,2]>-.3)&(n[:,2]<.5); c[dr]=tone(MOSS,.35+.2*w2)[dr]
        tide=2.6+.7*w2+.5*w3; wet=z<tide; c[wet]=tone(ST,.17+.08*w2)[wet]; bn=(z>tide-1.0)&(z<tide+1.7+.6*w); br=bn&(wob(q,4.6,3)+.4*w3>.18); c[bn]=tone(ST,.30+.08*w2)[bn]; c[br]=tone(MASK,.62+.12*w3)[br]
        be=(n[:,2]<-.55)&(z>14)&(z<24); c[be]=tone(ST,.66+.1*w2-.25*(tri(x/3.4+.2*w)>.80))[be]
        gl=(z>17)&(z<23)&(np.abs(np.abs(y)-13.2-1.0*w)<9)&False; return c*(1-.70*sh**1.1)[:,None],np.zeros(len(q))
    C.shade_=C.shade; C.shade=lambda p,n:np.clip(sum(np.clip((d-C.at(p+n*d))/d,0,1.4)*w for d,w in ((1.0,.30),(2.6,.36),(5.5,.34))),0,1)
    put(M,C,12500,Xf(),f,.22)
    rng=np.random.default_rng(3)
    for h,e,w,k in rail:                                                               
        s=np.sign(k[1])
        for a in (-48,-16,16,48): d=V(math.cos(math.radians(a)),math.sin(math.radians(a)),0); b=k+d*7.2+V(0,0,-2.9); limb(M,[(*b,1.5),(*(b+d*1.8+V(0,0,.3)),1.25),(*(b+d*3.6+V(0,0,-1.0)),.1)],lambda p,u,h_,n:(tone(HORN,.25+.7*u-.12*(tri(u*5)>.8)),np.zeros(len(p))),7,7,.2)
        for i in range(46):                                                            # real barnacles, where the tide stops
            a=rng.uniform(0,2*math.pi); z=2.9+rng.normal()*1.25; o=V(math.cos(a),math.sin(a),0); c0=w+(e-w)*(z-w[2])/(e[2]-w[2]); p,nn=hitc(C,c0,o); l=rng.uniform(.35,.95); limb(M,[(*(p-nn*.25),l*.72),(*(p+nn*l*.5),l*.55),(*(p+nn*l*.95),l*.26)],lambda p_,u,h_,n:(tone(MASK,np.where(u>.93,.05,.46+.4*u-.2*(tri(h_*3)>.7))),np.zeros(len(p_))),4,6,.12)
        for i,(dz,l) in enumerate(((3.4,6.0),(.6,5.6),(-2.6,5.0),(-5.6,4.4))): b=e+V(1.8 if dz>0 else 1.4,s*(3.6 if dz>0 else 3.3),dz+1.2); plate(M,b,V(.10,s*.42,-1),V(.35,s,.2),l,l*.86,.9,rock,cell=.2)
    return C
def rock(u,v,p): w=wob(p,.7); e=u>.74+.16*np.abs(v)+.05*w; return tone(ST,np.where(e,.82,.34+.18*u+.06*w)),np.zeros(len(u))
def shell(M,C):
    """rim of great overlapping plates, a stepped back above with what is left of the village and its orchard"""
    rng=np.random.default_rng(8); dome=lambda a,r:V(25*r*math.cos(a),17.5*r*math.sin(a),27.5+9.2*math.sqrt(max(0,1-r*r)))
    for ring,(r,n,L,W,dn) in enumerate(((.82,15,9.0,9.0,1.0),(.965,21,9.6,8.0,1.9))):
        for i in range(n):
            a=2*math.pi*(i+.5*(ring%2)+rng.uniform(-.22,.22))/n; b=dome(a,r); o=unit(V(math.cos(a)/25,math.sin(a)/17.5,0)); d=unit(o-V(0,0,.55*dn)); k=rng.uniform(.68,1.30)
            if ring==0 and rng.random()<.22: continue
            def pa(u,v,p,a=a): w=wob(p,.4); w2=wob(p,1.1,2); gr=np.abs(((u*4.2+.5*np.abs(v)+.15*w)%1)-.5)>.42; e=u>.82+.12*np.abs(v)+.05*w2; m=(u<.42+.22*w+.10*w2); c=tone(ST,.52+.10*w-.18*gr); c[e]=tone(ST,.86)[e] if np.ndim(tone(ST,np.full(1,.86)))==1 else tone(ST,np.full(len(u),.86))[e]; c[m]=tone(MOSS,.40+.25*w+.15*w2)[m]; lit=(np.abs(v-.22*np.sin(u*9+a*7)-.10*np.sin(u*23))<.030)&(u>.30)&(u<.86); c[lit]=LIT; return c,np.where(lit,.8,0)
            plate(M,b-d*2.4,d,o+V(0,0,.8),L*k,W*k,1.5,pa,shape=((.75,1.,.92,.80,.16),(.8,1.,1.,.55,.30),(.7,.95,1.,.9,.45))[i%3],bend=.02,cell=.2)
    zs=np.arange(27,48,.1); ground=lambda x,y:float(zs[max(0,int(np.sum(C.at(np.c_[np.full(210,x),np.full(210,y),zs])<0))-1)])
    W1,RF,DK=hx('#a89c80'),hx('#5f3a30'),hx('#2a201a')
    def house(x,y,w,d,h,yaw,ruin=False):
        z=ground(x,y)-.5; R=rot(yaw,0); at=V(x,y,z)
        if z>38.2: return
        box(M,at+V(0,0,h/2),(w,d,h),W1*(.8 if ruin else 1),R); box(M,at+R@V(w/2+.02,0,h*.32),(.06,d*.28,h*.6),DK,R)
        for q in (-.3,.3): box(M,at+R@V(q*w,-d/2-.02,h*.62),(w*.16,.06,h*.26),DK,R)
        if not ruin:
            q=[at+R@V(a*w*.6,b*d*.62,h+c) for a,b,c in ((-1,-1,-.1),(1,-1,-.1),(1,0,w*.62),(-1,0,w*.62),(1,1,-.1),(-1,1,-.1))]; T=[(q[0],q[1],q[2]),(q[0],q[2],q[3]),(q[3],q[2],q[4]),(q[3],q[4],q[5]),(q[1],q[4],q[2]),(q[0],q[3],q[5])]; M.add(T,lambda p,x_,n:(RF*(1-.25*(tri(p[:,2]*2.6)>.7))[:,None]*(.9+.15*wob(p,2.))[:,None],np.zeros(len(p))),cell=.1,both=True)
    for h in ((3,-4,2.4,2.,1.7,20),(6.5,-1.5,2.2,1.8,1.6,-30),(1,1.2,2.6,2.,1.9,70),(-3.5,-3.2,2.2,1.9,1.5,-10),(9.5,-5.2,2.0,1.7,1.4,40),(-1.5,-7.2,2.0,1.7,1.4,5),(5.2,-8.0,2.,1.7,1.4,-15),(-7.5,-6.0,2.2,1.8,1.5,30,True)): house(*h)
    at=V(-.5,-1.2,ground(-.5,-1.2)-.5); box(M,at+V(0,0,3.6),(1.9,1.9,7.2),W1*.62,rot(12,0,4)); box(M,at+V(0,0,7.3),(2.4,2.4,.5),W1*.5,rot(12,0,4)); box(M,at+V(-.4,-.96,5.6),(.6,.1,1.2),DK,rot(12,0,4))
    n=0
    while n<120:
        a=rng.uniform(0,2*math.pi); r=rng.uniform(.25,.88)**.7*.9; x,y=25*r*math.cos(a),17.5*r*math.sin(a)
        if abs(x-1.5)<9 and abs(y+3.5)<4.6: continue
        n+=1; z=ground(x,y); h=rng.uniform(.9,2.1); up=unit(V(x/90,y/60,1)); tube(M,[(x,y,z-.4,.24),(*(V(x,y,z)+up*h*.6+V(.15,.1,0)),.16),(*(V(x,y,z)+up*h),.10)],lambda p,x_,n_:(np.tile(ST[1],(len(p),1)),np.zeros(len(p))),4,5)
        K_=Clay((-1.9,)*3,(1.9,)*3,.24)
        for _ in range(4): K_.ball(rng.normal(size=3)*(.5,.5,.28),V(1.,1.,.72)*rng.uniform(.75,1.05),.3)
        k=h*.50; T,S=K_.light(64); bl=rng.random()<.42; M.add(T*k+V(x,y,z)+up*(h+.2),lambda p,x_,n_,bl=bl:(tone(BLOS if bl else MOSS,np.clip(.45+.42*n_[:,2]+.25*wob(p,2.2),0,1)),np.zeros(len(p))),None,S,cell=.13)
    for i in range(26):                                                                # weed hanging from the rim, still dripping
        a=2*math.pi*(i+rng.uniform(-.3,.3))/26; b=dome(a,.985)+V(0,0,-3.4); L=rng.uniform(2.5,7.5); sd=V(-math.sin(a),math.cos(a),0); plate(M,b,V(math.cos(a)*.12,math.sin(a)*.12,-1),V(math.cos(a),math.sin(a),0),L,.9,.12,lambda u,v,p:(tone(MOSS,.42-.35*u+.2*(np.abs(v)<.2)),np.zeros(len(u))),shape=(.8,1.,.8,.5,.05),cell=.16)
def head(M,X,gape,gaze):
    """a grazer's head: a broad shovel of living rock with a toothless shearing beak, eyes small and far to the sides under stone eaves"""
    C=Clay((-3.0,-4.2,-1.7),(5.4,4.2,2.6),.12); C.ball((-.4,0,.25),(2.3,2.2,1.35),.7); C.cone((.4,0,.35),(3.3,0,.0),1.45,1.10,.6,sq=(1,1.7,.80)); C.cone((3.2,-1.0,-.05),(3.2,1.0,-.05),1.0,1.0,.6,sq=(1.25,1,.78)); C.cone((3.9,-1.0,-.25),(3.9,1.0,-.25),.62,.62,.35)
    for s in (1,-1): C.cone((.1,s*1.6,.62),(.9,s*3.05,.42),.95,.62,.6); C.ball((1.05,s*3.1,.30),(.85,.62,.62),.35); C.ball((1.75,s*3.25,.18),(.42,.42,.34),.12,cut=True); C.ball((4.42,s*.62,.22),(.30,.24,.17),.12,cut=True); C.cone((-.8,s*1.9,-.4),(2.6,s*1.7,-.62),.62,.40,.35)
    rg=np.random.default_rng(6)
    for i in range(15): x=-1.9+.30*i; y=1.7*math.sin(i*2.4); C.cone((x,y,1.0-.10*max(x,0)),(x-.25,y*1.05,1.75-.22*max(x,0)+.25*math.sin(i*5)),.46,.22,.22)      # crags on the brow
    X_=C.X[...,0]; Y_=C.X[...,1]; C.F=np.maximum(C.F,-(C.X[...,2]+.66+.10*np.sin(Y_*3.1)*ss(2.6,3.6,X_)+.55*ss(3.8,4.5,X_))-np.where(X_>-.9,0,9)).astype('f')
    def rk(lip):
        def f(q,n,sh):
            x,y,z=q.T; a=np.abs(y); w=wob(q,1.0); w2=wob(q,2.6,2); t=.50+.10*w+.02*w2+.16*n[:,2]; ly=(tri(z*2.1+.35*w)>.80)&(n[:,2]<.6); t[ly]-=.17; ck=np.abs(np.sin(1.7*x+1.3*y+2.1*w))<.05; t[ck]-=.2; c=tone(ST,t); m=(n[:,2]>.35)&(w+.5*w2+.5*n[:,2]-.55*ss(1.2,3.6,x)>.40); c[m]=tone(MOSS,.40+.10*n[:,2]+.09*w-.16*(tri(x*1.3+y*.9+.6*w)>.80))[m]
            bk=(x>3.35+.16*np.sin(y*5)+.1*w2); c[bk]=tone(ST,.15+.03*w2+.10*n[:,2]+.17*(tri(y*1.1+.25*w)>.86))[bk]; no=np.hypot(a-.62,z-.22)<.21; c[no&(x>3.9)]=INK; g=np.zeros(len(q)); li=(np.abs(z-.05-.20*np.sin(x*1.6)-.08*np.sin(x*6))<.045)&(x<2.6)&(a>1.4)&lip; c[li]=LIT; g[li]=.8; un=n[:,2]*(1 if lip else -1)<-.65; c[un&(np.abs(z+.66)<.4)]=hx('#5b3040'); return c*(1-.72*sh**1.1)[:,None],g
        return f
    put(M,C,3400,X,rk(True),.16); J=X.then((-.8,0,-.62),rot(0,-gape),1.); D=Clay((-1.4,-3.0,-1.7),(5.2,3.0,.9),.12)
    for s in (1,-1): D.cone((0,s*1.75,-.10),(3.2,s*1.55,-.40),.60,.62,.35)
    D.cone((3.5,-1.1,-.36),(3.5,1.1,-.36),.66,.66,.4); D.cone((4.15,-.9,-.10),(4.15,.9,-.10),.30,.30,.25); D.ball((1.9,0,-.72),(2.4,1.8,.36),.4); put(M,D,1700,J,rk(False),.16)
    for s in (1,-1):
        eye(M,X((1.42,s*3.36,.20)),X.d((.62,s*.9,-.05)),X.d((.9,-s*.6,-.05)),.40*X.k,hx('#cfe06a'),np.asarray(gaze,float),ST[2],ST[0]*.6,.50,1.5)
        for i,(x,y,z,l,up) in enumerate(((1.6,2.9,.85,1.7,.35),(.5,2.5,1.10,2.2,.45),(-.7,2.1,1.25,2.7,.55))): plate(M,X((x,s*y,z-.15)),X.d((-.55,s*.62,up)),X.d((-.2,s*.3,1)),l*X.k,.95*l*X.k,.34*X.k,rock,shape=(.8,1.,.95,.70,.30),cell=.17)                 # stone eaves
        for i in range(11):                                                                 # a beard of weed where other beasts have teeth
            x=3.3-.42*i; y=np.interp(x,[-1,3.3],[2.05,1.75]); L=(1.6+1.1*abs(math.sin(i*1.9)))*(1.15 if i>3 else .8); plate(M,J((x,s*y,-.55)),V(-.10,.05*s,-1),X.d((0,s,0)),L*X.k,.42*X.k,.05*X.k,lambda u,v,p:(tone(MOSS,.30+.45*u+.2*(np.abs(v)<.2)-.15*(tri(u*5)>.8)),np.zeros(len(u))),shape=(.6,1.,.8,.5,.05),bend=.12*s*math.sin(i*2.2),cell=.16)
        for i,(x0,L,fw) in enumerate(((2.4,2.7,1.),(.9,3.2,.35))):                          # two short spade legs that turn the sea floor
            b=np.array((x0,s*1.8,-.95)); el=b+np.array((.25,s*.85,-.35))*L*.40; kn=el+np.array((fw*.6,s*.05,-1.))*L*.42; limb(M,[(*X(b),.62*X.k),(*X((b+el)/2),.50*X.k),(*X(el),.60*X.k),(*X((el+kn)/2),.42*X.k),(*X(kn),.50*X.k)],lambda p,u,h,n:(tone(ST,.36+.12*wob(p,.6)-.2*(tri(u*3)>.8)),np.zeros(len(p))),12,9,.18); plate(M,X(kn+np.array((0,0,.15))),X.d((fw*.7,-s*.35,-.8)),X.d((1,s*.4,.3)),1.5*X.k,1.05*X.k,.22*X.k,lambda u,v,p:(tone(ST,.10+.75*ss(.45,.95,u)),np.zeros(len(u))),shape=(.45,.85,1.,.95,.6),cell=.16)
        fl=[X((4.0,s*1.5,-.25)),X((5.3,s*2.6,-.5)),X((6.0,s*3.6,-2.0)),X((5.7,s*4.0,-4.2)),X((5.0,s*4.1,-6.0))]; limb(M,[(*q,r*X.k) for q,r in zip(fl,(.22,.15,.12,.09,.01))],lambda p,u,h,n:(tone(MOSS,.12+.35*u+.22*(tri(u*12)>.86)),np.zeros(len(p))),22,6,.16)
    for i,(x,L,W) in enumerate(((-.9,3.8,3.0),(-1.7,4.4,3.6),(-2.5,4.6,3.8))):               # her crest: three slabs swept back over the neck like a landslide
        for s in (1,-1): plate(M,X((x,s*(.75+.15*i),1.25-.12*i)),X.d((-1,s*(.42+.1*i),.55-.12*i)),X.d((.3,s*.45,1)),L*X.k*.62,W*X.k*.55,.42*X.k,rock,shape=(.7,1.,1.,.82,.42),cell=.18)
from lotan import ray
def build(M,gaze):
    shell(M,torso(M))
    N=[(24,0,22.5),(30,-1.2,20.5),(36,-3.2,17.2),(41,-5.4,14.5)]; T=Trunk(N,40,22,lambda s:np.interp(s,[0,7,15,22],[5.6,4.7,4.1,3.7]),lambda a,s:(np.sin(a)*(1.08),np.cos(a)*(1+.05*np.cos(3*a))*(1-.05*((s/2.4)%1))))
    def nk(p,x,n): s,v=x.T; h=np.cos(v*2*np.pi); w=wob(p,.45); fo=((s/2.4+.12*w)%1); t=.40+.12*w-.16*(h<-.3)*0+.18*(h<-.35)-.24*(fo<.14)-.1*(fo>.8); c=tone(ST,t); m=(h>.35+.3*w); c[m]=tone(MOSS,.42+.3*w-.25*(fo<.14))[m]; return c,np.zeros(len(p))
    T.draw(M,nk,.2)
    for i,s in enumerate(np.arange(1,21,3.0)):
        P,t,N_,S,r=T.at(s)
        for a in ((0,) if i%2 else (.6,-.6)): o=N_*math.cos(a)+S*math.sin(a); plate(M,T.skin(s,a)-o*.3,-t+o*.32,o,4.4,3.8,.8,rock,cell=.2)
    P,t,N_,S,r=T.at(T.L); f=unit(t+V(.1,-.05,-.05)); up=unit(V(0,0,1)-f*f[2]); X=Xf(P+f*2.6,np.stack([f,np.cross(up,f),up],1),2.9); head(M,X,17,gaze)
    TL=[(-26,0,21),(-33,1,17.5),(-39,3.5,11.5),(-44,7,4.5),(-50,10,-1),(-57,11,-3)]; K=Trunk(TL,46,16,lambda s:np.interp(s,[0,12,26,38,42],[4.6,3.8,3.2,2.9,2.6]),lambda a,s:(np.sin(a)*1.05,np.cos(a)*(1-.07*((s/2.6)%1)))); K.draw(M,nk,.2)
    for s in np.arange(1,38,3.2):
        P,t,N_,S,r=K.at(s); plate(M,K.skin(s,0)-N_*.3,t+N_*.42,N_,4.6,3.6,.9,rock,cell=.2)
    P,t,N_,S,r=K.at(K.L); C=Clay((-6,-6,-6),(7,6,6),.36); C.ball((0,0,0),(5,3.9,3.6),.8)
    for a in range(7): A=a*2*math.pi/7; C.cone((0,2.8*math.cos(A),2.6*math.sin(A)),(1.2,5.2*math.cos(A),4.9*math.sin(A)),1.4,.3,.6)
    put(M,C,700,Xf(P+t*2,np.stack([t,S,N_],1)),lambda q,n,sh:(tone(ST,.35+.2*wob(q,.7)+.45*ss(4.0,5.4,np.hypot(q[:,1],q[:,2])))*(1-.7*sh)[:,None],np.zeros(len(q))),.2); return X
if __name__=='__main__':
    import time; t0=time.time(); what=sys.argv[1]; k=float(sys.argv[2]); lo='#ecdccb'; M=Mesh()
    if what in('hero','face'):
        heaven(lo,'#8aa6b8',(56,28),3.7,(1,.90,.78),.92,'#d9c6bd'); S=(17,-31,.2); X=build(M,(30,-36,2)); E,T_=((70,-100,7),(5,0,19.5)) if what=='hero' else ((70,-58,12.5),(45.5,-9,14.6)); print('triangles',M.tris,M.build('kishar')); 
        if what=='hero': sea('#1c3b3d #28514f #386b63 #578b7c #eef0e2',lo,E,T_,.8,foam=[(19.7,-16.7,5.4,5.0),(16.6,16.7,5.4,5),(-16.9,-16.7,5.4,5),(-13.5,16.7,5.4,5),(-48,9,4.6,3.4),(17,-31,11,3.2)]); ship(S,8)
        view(f'/tmp/m/kishar_{what}.png',E,T_,34 if what=='hero' else 46,(1500*k,1000*k),24)
    else:
        heaven('#e3e4e6','#c4c9d6',(42,30),3.4,amb=1.0); build(M,(60,-60,0)); print('triangles',M.tris,M.build('kishar')); ship((36,-34,-9.),180); view('/tmp/m/kishar_side.png',(4,-170,36),(0,0,13.5),41,(1500*k,760*k),24)
    print(round(time.time()-t0))
