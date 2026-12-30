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
        h,e,w,k=column(j[:2],j[2],st); s=np.sign(j[1]); C.chain([(*h,6.4),(*((h+e)/2+V(0,s*1.2,1.0)),6.0),(*e,4.9)],2.0); C.chain([(*e,4.8),(*((e*.6+w*.4)+V(-.8,s*.4,0)),4.7),(*w,3.6),(*k,4.3)],1.2); C.ball(e+V(1.0,s*1.2,.8),(2.6,2.3,3.0),.7); K_=e*.46+w*.54+V(1.9 if j[2] else 1.5,s*.9,0); C.ball(K_,(3.0,3.0,2.7),.8); C.cone(K_+V(-3.4,0,3.2),K_+V(-3.0,0,-3.6),2.0,1.3,.9)
        for q,r in ((V(1.6,s*2.4,0),1.3),(V(-1.9,s*2.0,.5),1.2)): C.cone(h+q*1.6+V(0,0,-1),e*.45+w*.55+q*1.1,r*1.2,r*.8,.8)      # cords of the leg
        for a in (-48,-16,16,48): d=V(math.cos(math.radians(a)),math.sin(math.radians(a)),0); C.chain([(*(k+V(0,0,-.6)),3.0),(*(k+d*4.4+V(0,0,-1.6)),2.0),(*(k+d*6.6+V(0,0,-3.0)),1.5)],.7)
    Z_=C.X[...,2]; lg=ss(-7,-4,Z_)*ss(20,15,Z_); C.F=(C.F+lg*.62*ss(.50,.95,tri((Z_+.55*C.X[...,0]*.5+.9*np.sin(C.X[...,1]*.45+C.X[...,0]*.3))/3.1))).astype('f')      # hide hangs in folds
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
        r_=np.random.default_rng(int(abs(h[0]*7+h[1]*3))); K_=e*.46+w*.54+V(3.2,s*2.9,0)
        for (dx,dz,l,wd) in ((.2,6.6,5.6,5.4),(1.6,3.6,4.4,3.6),(-2.2,3.9,3.6,3.2),(.2,.6,4.6,5.0),(2.0,-2.6,3.2,2.8),(-1.6,-2.9,3.8,3.3)):              # plates of every size over shoulder, knee and shin
            o=unit(V(.35+dx*.22,s,.15)); p,nn=hitc(C,V(0,0,0)+(w+(e-w)*(K_[2]+dz-w[2])/(e[2]-w[2]))+V(dx,0,0),unit(V(o[0],o[1],0))); q=r_.uniform(.82,1.2); plate(M,p-nn*.35+V(0,0,l*.3),V(r_.uniform(-.28,.28),s*.28,-1),nn+V(0,0,.25),l*q,wd*r_.uniform(.85,1.2),.95,rock,shape=((.7,1.,.95,.7,.22),(.85,1.,.80,.72,.40),(.6,.9,1.,.62,.30))[r_.integers(0,3)],cell=.2)
    return C
def rock(u,v,p): w=wob(p,.7); e=u>.74+.16*np.abs(v)+.05*w; return tone(ST,np.where(e,.82,.34+.18*u+.06*w)),np.zeros(len(u))
NORIM=False
def shell(M,C):
    """rim of great overlapping plates, a stepped back above with what is left of the village and its orchard"""
    rng=np.random.default_rng(8); dome=lambda a,r:V(25*r*math.cos(a),17.5*r*math.sin(a),27.5+9.2*math.sqrt(max(0,1-r*r)))
    for ring,(r,n,L,W,dn) in enumerate(() if NORIM else ((.82,15,9.0,9.0,1.0),(.965,21,9.6,8.0,1.9))):
        for i in range(n):
            a=2*math.pi*(i+.5*(ring%2)+rng.uniform(-.22,.22))/n; b=dome(a,r); o=unit(V(math.cos(a)/25,math.sin(a)/17.5,0)); d=unit(o-V(0,0,.55*dn)); k=rng.uniform(.68,1.30)
            if ring==0 and rng.random()<.22: continue
            def pa(u,v,p,a=a): w=wob(p,.4); w2=wob(p,1.1,2); gr=np.abs(((u*4.2+.5*np.abs(v)+.15*w)%1)-.5)>.42; e=u>.82+.12*np.abs(v)+.05*w2; m=(u<.42+.22*w+.10*w2); c=tone(ST,.52+.10*w-.18*gr); c[e]=tone(ST,.86)[e] if np.ndim(tone(ST,np.full(1,.86)))==1 else tone(ST,np.full(len(u),.86))[e]; c[m]=tone(MOSS,.40+.25*w+.15*w2)[m]; lit=(np.abs(v-.22*np.sin(u*9+a*7)-.10*np.sin(u*23))<.030)&(u>.30)&(u<.86); c[lit]=LIT; return c,np.where(lit,.8,0)
            plate(M,b-d*2.4,d,o+V(0,0,.8),L*k,W*k,1.5,pa,shape=((.75,1.,.92,.80,.16),(.8,1.,1.,.55,.30),(.7,.95,1.,.9,.45))[i%3],bend=.02,cell=.2)
    zs=np.arange(27,48,.1); ground=lambda x,y:float(zs[max(0,int(np.sum(C.at(np.c_[np.full(210,x),np.full(210,y),zs])<0))-1)])
    W1,RF,DK=hx('#a89c80'),hx('#5f3a30'),hx('#2a201a')
    def house(x,y,w,d,h,yaw,ruin=False):
        w,d,h=w*.5,d*.5,h*.5
        z=ground(x,y)-.5; R=rot(yaw,0); at=V(x,y,z)
        if z>38.2: return
        box(M,at+V(0,0,h/2),(w,d,h),W1*(.8 if ruin else 1),R); box(M,at+R@V(w/2+.02,0,h*.32),(.06,d*.28,h*.6),DK,R)
        for q in (-.3,.3): box(M,at+R@V(q*w,-d/2-.02,h*.62),(w*.16,.06,h*.26),DK,R)
        if not ruin:
            q=[at+R@V(a*w*.6,b*d*.62,h+c) for a,b,c in ((-1,-1,-.1),(1,-1,-.1),(1,0,w*.62),(-1,0,w*.62),(1,1,-.1),(-1,1,-.1))]; T=[(q[0],q[1],q[2]),(q[0],q[2],q[3]),(q[3],q[2],q[4]),(q[3],q[4],q[5]),(q[1],q[4],q[2]),(q[0],q[3],q[5])]; M.add(T,lambda p,x_,n:(RF*(1-.25*(tri(p[:,2]*2.6)>.7))[:,None]*(.9+.15*wob(p,2.))[:,None],np.zeros(len(p))),cell=.1,both=True)
    for h in ((3,-4,2.4,2.,1.7,20),(6.5,-1.5,2.2,1.8,1.6,-30),(1,1.2,2.6,2.,1.9,70),(-3.5,-3.2,2.2,1.9,1.5,-10),(9.5,-5.2,2.0,1.7,1.4,40),(-1.5,-7.2,2.0,1.7,1.4,5),(5.2,-8.0,2.,1.7,1.4,-15),(-7.5,-6.0,2.2,1.8,1.5,30,True)): house(*h)
    at=V(-.5,-1.2,ground(-.5,-1.2)-.5); box(M,at+V(0,0,3.6),(1.9,1.9,7.2),W1*.62,rot(12,0,4)); box(M,at+V(0,0,7.3),(2.4,2.4,.5),W1*.5,rot(12,0,4)); box(M,at+V(-.4,-.96,5.6),(.6,.1,1.2),DK,rot(12,0,4))
    n=0
    while n<210:
        a=rng.uniform(0,2*math.pi); r=rng.uniform(.25,.88)**.7*.9; x,y=25*r*math.cos(a),17.5*r*math.sin(a)
        if abs(x-1.5)<9 and abs(y+3.5)<4.6: continue
        n+=1; z=ground(x,y); h=rng.uniform(.9,2.1); up=unit(V(x/90,y/60,1)); tube(M,[(x,y,z-.4,.15),(*(V(x,y,z)+up*h*.6+V(.12*math.sin(n),.1,0)),.10),(*(V(x,y,z)+up*h),.02)],lambda p,x_,n_:(np.tile(ST[1],(len(p),1)),np.zeros(len(p))),4,5)
        for q in range(3): a_=rng.uniform(0,6.28); b_=V(x,y,z)+up*h*(.45+.2*q); tube(M,[(*b_,.07),(*(b_+V(math.cos(a_),math.sin(a_),.7)*h*.35),.045),(*(b_+V(math.cos(a_)*1.4,math.sin(a_)*1.4,.6)*h*.5),.01)],lambda p,x_,n_:(np.tile(ST[0],(len(p),1)),np.zeros(len(p))),4,4)
    for i in range(26):                                                                # weed hanging from the rim, still dripping
        a=2*math.pi*(i+rng.uniform(-.3,.3))/26; b=dome(a,.985)+V(0,0,-3.4); L=rng.uniform(2.5,7.5); sd=V(-math.sin(a),math.cos(a),0); plate(M,b,V(math.cos(a)*.12,math.sin(a)*.12,-1),V(math.cos(a),math.sin(a),0),L,.9,.12,lambda u,v,p:(tone(MOSS,.42-.35*u+.2*(np.abs(v)<.2)),np.zeros(len(u))),shape=(.8,1.,.8,.5,.05),cell=.16)
def spade(M,b,s,k,turn=0.):
    """a mole's hand: short heavy arm, a palm as flat and broad as a shovel, five chipped nails"""
    b=np.asarray(b,float); el=b+V(1.6,s*3.4,-1.6)*k; w=el+V(3.0,s*.5,-2.6)*k; limb(M,[(*b,2.2*k),(*((b+el)/2+V(0,0,.4)*k),2.1*k),(*el,1.9*k),(*((el+w)/2+V(0,s*.3,.2)*k),1.75*k),(*w,1.45*k)],lambda p,u,h,n:(tone(ST,.42+.12*wob(p,.4)-.18*(tri(u*3.3+.3*wob(p,.5))>.80)+.12*(h<.3)),np.zeros(len(p))),14,9,.2,1.25)
    d=unit(V(.95,s*(.25+turn),-1.)); o=unit(V(.8,s*.55,.7)); sd=np.cross(o,d); plate(M,w-d*1.3*k,d,o,5.4*k,6.4*k,1.3*k,lambda u,v,p:(tone(ST,.40+.10*wob(p,.6)-.18*(tri(u*3.2)>.82)+.1*(np.abs(v)<.3)),np.zeros(len(u))),shape=(.38,.80,1.,.98,.80),cell=.2)
    for i in range(5): v=(i-2)/2; L=(3.4,4.4,4.0,4.8,3.0)[i]*k; plate(M,w+d*3.4*k+sd*v*2.55*k-d*abs(v)*.8*k,unit(d+sd*v*.38),o,L,1.62*k,.62*k,lambda u,v_,p,i=i:(tone(HORN,.22+.66*ss(.30,.85,u+.10*np.sin(v_*5+i))-.14*(tri(u*4)>.85)),np.zeros(len(u))),shape=(1.,1.,.96,.86,(.30,.62,.22,.55,.34)[i]),cell=.16)
def head(M,X,gape,gaze):
    """a snapping turtle's: wedge of a skull, jaw muscle bulging behind, one hooked beak with a cutting edge, eyes high and forward"""
    C=Clay((-3.2,-3.4,-2.6),(5.6,3.4,2.8),.11); C.ball((-.9,0,.25),(2.1,2.15,1.45),.6); C.cone((0,0,.42),(3.0,0,.16),1.52,1.02,.5,sq=(1,1.22,.88)); C.cone((2.8,0,.10),(4.25,0,-.14),1.02,.62,.35,sq=(1,1.02,.95)); C.cone((-.6,0,1.45),(3.9,0,.62),.34,.18,.25)
    C.cone((4.1,0,-.15),(4.62,0,-1.0),.55,.30,.25); C.cone((4.62,0,-1.0),(4.42,0,-1.95),.30,.03,.12)                               # the hook
    for s in (1,-1):
        C.ball((-1.0,s*1.95,-.30),(1.25,.85,1.05),.30); C.cone((-1.0,s*1.95,1.25),(2.35,s*1.18,1.00),.46,.22,.22); C.cone((.6,s*1.62,-.42),(4.2,s*.44,-.62),.34,.26,.18); C.ball((1.45,s*1.62,.48),(.92,.50,.52),.12,cut=True); C.ball((4.30,s*.27,.38),(.17,.13,.12),.05,cut=True)
        C.cone((2.2,s*1.02,-.45),(2.35,s*.98,-1.10),.34,.05,.15); C.cone((2.4,s*1.12,.30),(3.9,s*.60,.12),.09,.05,.12,cut=True)                 # one shearing cusp a side
    X_=C.X[...,0]; Y_=C.X[...,1]; C.F=np.maximum(C.F,-(C.X[...,2]+.74+.55*np.exp(-((X_-2.3)/.42)**2)+2.*ss(3.9,4.25,X_))-np.where(X_>-.5,0,9)).astype('f')
    def rk(lip):
        def f(q,n,sh):
            x,y,z=q.T; a=np.abs(y); w=wob(q,1.0); w2=wob(q,2.6,2); t=.50+.08*w+.16*n[:,2]; fo=(tri((x-.35*z)*1.25+.3*w)>.80)&(x<.6); t[fo]-=.17; ck=np.abs(np.sin(1.7*x+1.3*y+2.1*w))<.045; t[ck]-=.18; c=tone(ST,t)
            m=(n[:,2]>.30)&(w+.6*n[:,2]-.55*ss(.4,2.6,x)>.36); c[m]=tone(MOSS,.40+.10*n[:,2]+.09*w-.16*(tri(x*1.3+y*.9+.6*w)>.80))[m]
            so=np.hypot((x-1.45)/1.35,(z-.45)/.78)<1; c[so&(a>1.0)&lip]=tone(ST,np.full(len(q),.10))[so&(a>1.0)&lip]
            bx=(1.55 if lip else 1.25)+.55*np.clip(z+.2,-.9,1.4)+.12*np.sin(z*9)+.08*w2; bk=x>bx+ (.35 if lip else .0); e=np.clip((-.38-z if lip else z+.62)/.3,0,1); bt=.10+.10*n[:,2]+.13*(tri((x*.35+z)*2.6+.2*w)>.84)
            c[bk]=tone(HORN,np.clip(bt,0,1))[bk]; ed_=bk&(((z<-.44-.05*w2) if lip else (z>-.42+.05*w2))); c[ed_]=tone(HORN,.74+.12*w2-.12*(tri(x*3.1)>.86))[ed_]; bd=np.abs(x-bx-(.35 if lip else 0))<.05; c[bd]=INK
            un=n[:,2]*(1 if lip else -1)<-.65; c[un&(np.abs(z+.70)<.35)&(x<3.6)]=hx('#5b3040'); return c*(1-.72*sh**1.1)[:,None],np.zeros(len(q))
        return f
    put(M,C,3800,X,rk(True),.14); J=X.then((-.9,0,-.62),rot(0,-gape),1.); D=Clay((-1.4,-2.7,-1.8),(5.4,2.7,1.1),.11)
    for s in (1,-1): D.cone((0,s*1.62,-.12),(3.2,s*.78,-.42),.58,.44,.3); D.cone((3.2,s*.78,-.42),(4.55,0,-.30),.44,.34,.25)
    D.cone((4.45,0,-.35),(4.75,0,.42),.36,.05,.2); D.ball((1.9,0,-.70),(2.5,1.35,.34),.4); D.cone((3.6,0,-.7),(2.9,0,-1.3),.30,.06,.25); put(M,D,2000,J,rk(False),.14)
    for s in (1,-1):
        eye(M,X((1.42,s*1.52,.50)),X.d((.42,s,.10)),X.d((1,-s*.42,-.10)),.60*X.k,hx('#d8d2b0'),np.asarray(gaze,float),ST[2],ST[0]*.6,.56,1.5)
        for i in range(26):                                                                 # the throat of a leatherback: spines, all pointing in
            x=2.9-.17*i; q=abs(math.sin(i*2.4)); tooth(M,X((x,s*np.interp(x,[-1.5,0,3.0],[1.25,1.15,.55])*(.35+.65*q),-.66)),X.d((-.75,-s*.10,-.75)),(.55+.65*abs(math.sin(i*1.7)))*X.k,.10*X.k,HORN[4],HORN[2],X.d((-.3,0,0)),.1); tooth(M,J((x-.1,s*np.interp(x,[-1.5,0,3.2],[1.3,1.2,.5])*(.3+.7*q),-.42)),J.d((-.75,-s*.10,.85)),(.55+.65*abs(math.sin(i*1.3+1)))*X.k,.10*X.k,HORN[4],HORN[2],J.d((-.3,0,0)),.1)
        for i,(x,y,z,l,up) in enumerate(((1.7,1.15,1.18,1.25,.30),(.75,1.55,1.40,2.3,.36),(-.4,1.85,1.45,3.0,.40))): plate(M,X((x,s*y,z-.15)),X.d((-.75,s*.50,up)),X.d((-.2,s*.3,1)),l*X.k,.62*l*X.k,.30*X.k,rock,shape=(.8,1.,.80,.50,.10),cell=.17)
        rg=np.random.default_rng(50+s)
        for i in range(46):                                                                 # barnacles and mussels settled on brow, cheek and beak
            p_,n_=hitc(C,V(rg.uniform(-1.4,3.6),0,rg.uniform(.0,.7)),unit(V(rg.uniform(-.25,.25),s,rg.uniform(.0,1.1)))); l=rg.uniform(.10,.27)
            limb(M,[(*X(p_-n_*.06),l*X.k),(*X(p_+n_*l*.6),l*.72*X.k),(*X(p_+n_*l*1.05),l*.34*X.k)],lambda p,u,h,n:(tone(HORN,np.where(u>.9,.02,.55+.3*u-.2*(tri(h*3)>.7))),np.zeros(len(p))),4,6,.08)
        strands(M,np.array([X((x,s*np.interp(x,[0,3.0,4.2],[1.4,.75,.35]),-.75)) for x in (.4,1.4,2.4,3.6)]),np.array([J((x,s*np.interp(x,[0,3.0,4.4],[1.4,.8,.3]),-.1)) for x in (.3,1.3,2.3,3.4)]),8,.05*X.k,.10,61+s,lambda p,u,h,n:(tone(HORN,.6+0*u),np.zeros(len(p))))
        for i in range(15):                                                                 # a beard of weed
            x=3.5-.33*i; y=np.interp(x,[-1,3.2,4.6],[1.75,.75,.1]); L=(1.5+1.3*abs(math.sin(i*1.9)))*(1.25 if i>4 else .95); plate(M,J((x,s*y,-.62)),V(-.10,.05*s,-1),X.d((0,s,0)),L*X.k,.42*X.k,.05*X.k,lambda u,v,p:(tone(MOSS,.30+.45*u+.2*(np.abs(v)<.2)-.15*(tri(u*5)>.8)),np.zeros(len(u))),shape=(.6,1.,.8,.5,.05),bend=.12*s*math.sin(i*2.2),cell=.16)
    for i,(x,L,W) in enumerate(((-.9,3.8,3.0),(-1.7,4.4,3.6),(-2.5,4.6,3.8))):               # her crest: three slabs swept back over the neck like a landslide
        for s in (1,-1): plate(M,X((x,s*(.75+.15*i),1.25-.12*i)),X.d((-1,s*(.42+.1*i),.55-.12*i)),X.d((.3,s*.45,1)),L*X.k*(.95-.12*i),W*X.k*.36,.42*X.k,rock,shape=(.75,1.,.78,.46,.10),cell=.18)
from lotan import ray
def build(M,gaze,N=((24,0,22.5),(30,-1.2,20.5),(36,-3.2,17.2),(41,-5.4,14.5)),gape=34):
    C_=torso(M); shell(M,C_); rw=np.random.default_rng(21)
    for i in range(150):                                                               # curtains of dead weed under the rim and the belly
        a=rw.uniform(0,6.283); r=1.0 if i%3 else rw.uniform(.2,.9); b=V(24.5*r*math.cos(a),17*r*math.sin(a),24.5 if r>.95 else 20.); L=rw.uniform(4,15)*(1 if r>.95 else .8); w=rw.uniform(.10,.30); limb(M,[(*b,w),(*(b+V(rw.normal()*.4,rw.normal()*.4,-L*.5)),w*.8),(*(b+V(rw.normal()*.7,rw.normal()*.7,-L)),.02)],lambda p,u,h,n:(tone(MOSS,.12+.2*u),np.zeros(len(p))),6,4,.25)
    N=list(N); T=Trunk(N,40,22,lambda s:np.interp(s,[0,7,15,22],[5.6,4.7,4.1,3.7]),lambda a,s:(np.sin(a)*(1.08),np.cos(a)*(1+.05*np.cos(3*a))*(1-.05*((s/2.4)%1))))
    def nk(p,x,n): s,v=x.T; h=np.cos(v*2*np.pi); w=wob(p,.45); fo=((s/2.4+.12*w)%1); t=.40+.12*w-.16*(h<-.3)*0+.18*(h<-.35)-.24*(fo<.14)-.1*(fo>.8); c=tone(ST,t); m=(h>.35+.3*w); c[m]=tone(MOSS,.42+.3*w-.25*(fo<.14))[m]; return c,np.zeros(len(p))
    T.draw(M,nk,.2)
    for i,s in enumerate(np.arange(1,21,3.0)):
        P,t,N_,S,r=T.at(s)
        for a in ((0,) if i%2 else (.6,-.6)): o=N_*math.cos(a)+S*math.sin(a); plate(M,T.skin(s,a)-o*.3,-t+o*.32,o,4.4,3.8,.8,rock,cell=.2)
    P,t,N_,S,r=T.at(T.L); f=unit(t+V(.1,-.05,-.05)); up=unit(V(0,0,1)-f*f[2]); X=Xf(P+f*2.6,np.stack([f,np.cross(up,f),up],1),3.05); head(M,X,gape,gaze)
    for sd in (1,-1): spade(M,T.at(4.)[0]+V(0,sd*3.6,-2.8),sd,1.5,.15)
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
