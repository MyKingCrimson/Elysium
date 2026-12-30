"""Nuru, the Drowning Lantern. A hunter who lets the prey come: the great chambered shell floats her, the wrecks on it hide her, two long arms
hold false harbour lights over the mist, and eight thick arms wait below to close. The eye is the only thing about her that moves early."""
from lk import *
from lotan import ray
SH=ramp('#1f1418 #4a2628 #7a4337 #a87a58 #cfb48c #e8d9b8 #f8f0dc'); FL=ramp('#17131f #2d2438 #4b3b56 #73607a #a08e9a #cdbdb8 #ece0d2'); UN=ramp('#5a4650 #92767a #c4a99f #e4d3bf #f6ecda'); INK=hx('#0f0c14'); LIT=hx('#86f0cf'); HORN=ramp('#1d1720 #453842 #857478 #c4b3a4 #efe4cf')
def shell(M,X):
    """a coil in the X-Z plane, mouth forward and down; ribs, growth steps, and what the sea has hung on it"""
    n,m=150,26; th=np.linspace(0,2*np.pi*1.62,n); g=1.0*np.exp(.150*th); g=g/g[-1]; a0=-1.30; an=a0-(th[-1]-th); Rm=21.; cen=np.stack([np.cos(an)*g*Rm*.60,np.zeros(n),np.sin(an)*g*Rm*.60],1); rad=np.stack([np.cos(an),np.zeros(n),np.sin(an)],1)
    ph=np.linspace(0,2*np.pi,m,endpoint=False); s=th/th[-1]; step=(s*34)%1; rr=g*Rm*.47*(1+.055*step*(s>.25)); Q=cen[:,None]+rad[:,None]*(np.cos(ph)*rr[:,None])[...,None]*1.06+V(0,1,0)*(np.sin(ph)*rr[:,None]*(1.02+.10*np.cos(ph)))[...,None]; UV=np.stack(np.meshgrid(s,ph/(2*np.pi),indexing='ij'),-1)
    keel=np.exp(-(np.minimum(ph,2*np.pi-ph)/.30)**2); Q=Q+rad[:,None]*(keel*rr[:,None]*(.10+.10*step[:,None]))[...,None]
    def f(p,x,nn):
        s_,v=x.T; ab=np.minimum(v,1-v)*2; w=wob(p,.35); w2=wob(p,.9,2); k=s_*34; st=k%1; t=.74+.025*w+.02*w2-.13*(1-st)+.10*ab; z=((s_*21+1.1*ab**2+.10*w+.05*w2)%1); fl=(z<.50*np.clip(1.25-.9*ab-1.2*ss(.80,1.,s_),0,1)); c=tone(SH,t); c[fl]=tone(SH,.31+.03*w2+.12*st)[fl]; ed=fl&(z>.50*np.clip(1.25-.9*ab-1.2*ss(.80,1.,s_),0,1)-.06); c[ed]=SH[0]; c[st<.07]*=.55
        gr=(nn@X.R)[:,2]*.6+.5*w+.3*w2>.78; c[gr]=mixc(hx('#4a4f3e')*np.ones((len(p),1)),hx('#77785a')*np.ones((len(p),1)),.5+.5*w2)[gr]; c[(np.abs(np.sin(1.4*p[:,0]+1.1*p[:,2]+2*w2))<.03)]*=.62; return c*(.80+.20*np.clip(ab*1.6,0,1))[:,None],np.zeros(len(p))
    M.grid(X(Q),UV,f,close=True,soft=True,cell=.19); C=Clay((-4,-6,-4),(4,6,4),.35); C.ball((0,0,0),(3.2,4.6,3.2),.5); put(M,C,300,X,lambda q,n_,sh:(tone(SH,.12+.1*wob(q,.8)),np.zeros(len(q))),.2); rng=np.random.default_rng(9)
    for i_ in range(150):                                                                 # barnacles and mussels in patches
        i=int(rng.integers(40,146)); j=int(rng.integers(0,m)); w_=wob(X(Q)[i,j][None],.35)[0]
        if w_<.05: continue
        b=X(Q)[i,j]; o=unit(b-X(cen)[i]); l=rng.uniform(.3,.85); limb(M,[(*(b-o*.25),l*.72),(*(b+o*l*.5),l*.55),(*(b+o*l*.95),l*.26)],lambda p_,u,h_,n_:(tone(SH,np.where(u>.93,.05,.50+.4*u-.2*(tri(h_*3)>.7))),np.zeros(len(p_))),4,6,.12)
    return X(Q),X(cen),X.d(rad),rr
def lantern(M,p,r,down=V(0,0,-1)):
    """a caged lamp grown from the arm: glass skin in a claw of five horns"""
    C=Clay((-1.4,)*3,(1.4,)*3,.13); C.ball((0,0,0),(1.0,1.0,1.18),.2); T,S=C.light(260); M.add(T*r+p,lambda q,x,n:(mixc(np.tile(hx('#e8fff2'),(len(q),1)),np.tile(LIT,(len(q),1)),ss(-.2,.7,(q[:,2]-p[2])/r+.3*wob(q,1.3))),np.ones(len(q))),None,S,cell=.15)
    for i in range(5): a=2*math.pi*i/5+.3; o=V(math.cos(a),math.sin(a),0); limb(M,[(*(p-down*r*1.7+o*r*.25),r*.34),(*(p-down*r*.8+o*r*1.10),r*.24),(*(p+o*r*1.38),r*.20),(*(p+down*r*.9+o*r*1.05),r*.13),(*(p+down*r*1.7+o*r*.45),.02)],lambda q,u,h,n:(tone(HORN,.15+.7*ss(.55,1,u)),np.zeros(len(q))),13,6,.13)
def tentacle(M,ctl,r0,k,club=False):
    """thick, muscled, suckered below; an even grid, so it coils without a tear"""
    c=np.asarray(ctl,float); L=np.linalg.norm(np.diff(c,axis=0),axis=1).sum(); rf=lambda s:r0*np.interp(s/L,[0,.12,.35,.65,.86,1.0],[1.25,1.05,.86,.58,.32,.05])
    T=Trunk(ctl,int(L*2.6),16,rf,lambda a,s:(np.sin(a)*(1+.03*np.sin(s*2.6)),np.where(np.cos(a)<-.7,-.7+(np.cos(a)+.7)*.3,np.cos(a))*(1+.05*np.cos(3*a)+.03*np.sin(s*2.6))),up=V(0,0,1) if abs(unit(c[1]-c[0])[2])<.9 else V(-1,0,0))
    def f(p,x,n):
        s,v=x.T; ab=np.minimum(v,1-v)*2; w=wob(p,.4,k); w2=wob(p,1.1,2+k); t=.20+.34*ab+.09*w+.05*w2; b=tri(s/3.8+.25*w+.12*np.cos(ab*6)); m=(b>.62)&(ab<.62); t[m]-=.15; e=(b>.55)&(b<.62)&(ab<.60); t[e]+=.22; c=tone(FL,t); u=ab>.70; c[u]=tone(UN,.62+.10*w-.15*(tri(s*.8)>.9))[u]; c[np.abs(ab-.70)<.02]=FL[0]
        kk=np.floor(s/4.3)+31*k; rnd=np.abs(np.sin(kk*12.9898)*43.758)%1; r2=np.abs(np.sin(kk*7.233)*91.7)%1; q=np.hypot((s/4.3%1-.35-.3*r2)*4.3,(ab-.18-.36*rnd)*rf(s)*3.1)/(.45+1.05*r2**2); g=np.zeros(len(p)); on=(rnd<.46)&(s>3); o=(q<.66)&on; i=(q<.42)&on; c[o]=FL[0]; c[i]=LIT*.8; g[i]=.45; return c,g
    T.draw(M,f,.17)
    for s in np.arange(2.5,T.L*.95,1.15):
        P,t,N,S,r=T.at(s)
        for sd in (1,-1):
            b=P-N*r*.72+S*sd*r*.40; q=.36*r+.10; an=np.linspace(0,2*np.pi,9,endpoint=False); pr=[(0,1.),(.32,.95),(.38,.70),(.10,.45),(.06,.01)]; Q=np.array([b-N*(h*q)+(S*math.cos(1)*0+0) + np.outer(np.cos(an),S)*q*w_+np.outer(np.sin(an),t)*q*w_ for h,w_ in pr]); M.grid(Q[:,::-1],np.stack(np.meshgrid(np.linspace(0,1,5),an/6.283,indexing='ij'),-1),lambda p,x,n:(tone(UN,np.where(x[:,0]>.60,.10,.92)),np.zeros(len(p))),close=True,soft=True,cell=.12)
    if club: pass
    for s in np.arange(3,T.L*.6,3.4): P,t,N,S,r=T.at(s); plate(M,T.skin(s,0)-N*.15,t+N*.22,N,1.5*r+.6,1.3*r+.5,.3,lambda u,v,p:(tone(FL,np.where(u>.6+.2*np.abs(v),.92,.10+.2*u)),np.zeros(len(u))),cell=.16)
    return T
def head(M,X,gaze):
    """hood, two huge eyes and a parrot's beak"""
    C=Clay((-5.6,-4.6,-4.8),(5.2,4.6,5.4),.17); C.ball((-1.2,0,0),(4.0,3.5,3.7),.8); C.cone((-2.5,0,2.6),(2.9,0,1.9),2.1,1.05,1.,sq=(1,1.25,.7)); C.cone((2.7,0,2.0),(4.2,0,1.2),.95,.3,.5)
    for s in (1,-1): C.ball((.5,s*2.75,.3),(1.75,1.0,1.5),.6); C.cone((-2.0,s*3.1,2.35),(2.9,s*2.75,1.05),.95,.62,.35); C.ball((1.0,s*3.35,.35),(1.4,.55,1.1),.2,cut=True)
    C.ball((2.2,0,-1.2),(1.7,2.0,1.7),.6); C.ball((4.0,0,-1.2),(.95,1.05,1.0),.3,cut=True)
    def f(q,n,sh):
        x,y,z=q.T; w=wob(q,.8); w2=wob(q,2.,2); a=np.abs(y); hood=(z>1.45+.18*w-.55*ss(1.8,2.8,a)*ss(-1.5,2.2,x))&(x>-3.6); t=.40+.12*w+.05*w2; st=tri(np.hypot(x-.9,(z-.35)*1.2)/1.15+.12*w)>.72; t[st&~hood]-=.17; c=tone(FL,t); c[(wob(q,3.2,6)>.55)&(z<1.2)]=tone(FL,t+.17)[(wob(q,3.2,6)>.55)&(z<1.2)]; hc=tone(SH,.72+.10*w+.05*w2-.38*((tri(x/1.5+.35*a)>.66)&(z>1.7))-.25*ss(2.6,3.9,x)); c[hood]=hc[hood]; c[np.abs(z-1.45-.18*w+.55*ss(1.8,2.8,a)*ss(-1.5,2.2,x))<.07]=INK; m=(np.hypot(y/1.0,(z+1.2)/1.0)<1)&(x>2.4); c[m]=hx('#33202c'); return c*(1-.72*sh**1.05)[:,None],np.zeros(len(q))
    put(M,C,3000,X,f,.17)
    for s in (1,-1):
        eye(M,X((.80,s*2.86,.10)),X.d((.42,s,-.02)),X.d((1,-s*.42,0)),1.06*X.k,hx('#94805a'),gaze,FL[1],INK,.30,1.6,'slit')
        for i,(x,z,l) in enumerate(((2.6,1.75,1.3),(1.5,2.15,1.7),(.2,2.5,2.0),(-1.2,2.7,2.3),(-2.6,2.6,2.6))): plate(M,X((x,s*np.interp(x,[-2.6,2.6],[2.5,2.2]),z-.1)),X.d((-1,s*.18,.30)),X.d((0,s*.55,1)),l*X.k,.8*l*X.k,.26*X.k,lambda u,v,p:(tone(SH,np.where(u>.6+.2*np.abs(v),.96,.30+.25*u)),np.zeros(len(u))),cell=.17)
        for i,(y,z,L,sp_) in enumerate(((2.7,1.9,4.2,1.3),(3.1,.9,5.0,1.5),(2.9,-.3,3.8,1.7))): limb(M,ray(X((-1.0-.5*i,s*y,z)),X.d(V(-.75,s*.8,.25-.25*i)),X.d(V(0,s*sp_,1)),L*X.k,.42*X.k),lambda p,u,h,n:(tone(HORN,.14+.8*ss(.45,1,u)-.1*(tri(u*8)>.8)),np.zeros(len(p))),14,8,.17)
    def beak(ridge,edge,wid,sg):
        """half a squid's beak: a short wedge of horn, round on the back, running down to a chipped cutting edge"""
        n,m=34,23; t=np.linspace(0,1,n); sp=lambda c:curve([(x,0,z,1.) for x,z in c],n)[:,:3]; A,B=sp(ridge),sp(edge); w=np.interp(t,np.linspace(0,1,len(wid)),wid); a=np.linspace(-1,1,m); aa=np.abs(a); chip=.30*np.clip(np.sin(t*27+1)+.8*np.sin(t*61),.55,1.8)-.16
        Q=A[:,None]*(1-aa[None,:,None]**1.5)+B[:,None]*(aa[None,:,None]**1.5); Q=Q+V(0,1,0)*(w[:,None]*np.sign(a)*np.minimum(aa*1.55,1)**.85*(1-.34*np.clip((aa-.6)/.4,0,1)))[...,None]; Q=Q+V(0,0,sg)*((np.clip((aa-.86)/.14,0,1)[None]*chip[:,None])*np.clip(6*(1-t),0,1)[:,None])[...,None]
        def f(p,x,nn):
            u,a_=x.T; q=np.abs(a_); w1=wob(p,.9); w2=wob(p,2.6,2); t_=.62-.60*ss(.12,.62,u)+.07*w1-.14*(tri(u*7+.9*q*q+.15*w1)>.80)+.03*w2; t_=t_-.22*(np.abs(wob(p*V(1,1,.5),1.5,5))<.035); t_=np.where(q>.90+.03*w1,.98-.2*u+.1*w2,t_); t_=np.where((u<.10+.03*w1),.05,t_); sh_=np.exp(-((q-.30-.06*w1)/.075)**2)*ss(.02,.25,u)*ss(1.,.8,u); t_=t_+.62*sh_*(w2>-.8)+.5*np.exp(-(q/.035)**2)*ss(.1,.3,u); return tone(HORN,np.clip(t_,0,1)),np.zeros(len(p))
        M.grid(X(Q),np.stack(np.meshgrid(t,a,indexing='ij'),-1),f,both=True,cell=.10,soft=True)
    beak([(.8,.75),(2.5,1.0),(4.1,.75),(5.35,-.15),(5.95,-1.7),(5.85,-3.35)],[(1.2,-2.0),(2.5,-1.6),(3.6,-1.05),(4.45,-1.15),(5.20,-2.0),(5.83,-3.38)],[1.75,1.62,1.25,.80,.38,.02],1)
    beak([(.8,-5.6),(2.3,-6.0),(3.5,-5.75),(4.35,-5.0),(4.75,-4.2),(4.85,-3.45)],[(1.2,-3.5),(2.4,-3.95),(3.3,-4.25),(4.0,-4.25),(4.5,-3.95),(4.84,-3.44)],[1.75,1.60,1.15,.70,.34,.02],-1)
    C=Clay((-.4,-2.6,-5.2),(4.6,2.6,.2),.14); C.ball((1.9,0,-2.5),(1.5,1.75,1.9),.3); put(M,C,420,X,lambda q,n,sh:(np.tile(hx('#07060a'),(len(q),1)),np.zeros(len(q))),.16)                     # the gullet, black
    for r_,(xx,rr_,L,m) in enumerate(((3.15,1.45,1.25,18),(2.75,1.20,1.0,14))):                                    # rings of hooks round it, all pointing in
        for i in range(m): a=2*math.pi*(i+.5*r_)/m+.1*math.sin(i*3); o=V(0,math.sin(a),math.cos(a)*1.12); tooth(M,X(V(xx-.1*abs(o[2]),0,-2.5)+o*rr_),X.d(unit(-o*.75+V(.75,0,0))),L*(.7+.5*abs(math.sin(i*2.3)))*X.k,.13*X.k,HORN[4],HORN[2],X.d(V(-.35,0,0)),.09)
    for s in (1,-1): C=Clay((-.6,-2.8,-4.6),(4.2,2.8,.2),.14); C.cone((.6,s*1.5,-.7),(3.3,s*1.05,-.75),.46,.26,.25); C.cone((.6,s*1.55,-1.),(1.1,s*1.6,-3.0),.55,.40,.3); C.cone((1.1,s*1.55,-3.0),(3.0,s*.95,-4.2),.44,.24,.25); put(M,C,420,X,lambda q,n,sh:(tone(FL,.30-.22*(tri(np.hypot(q[:,0],q[:,2])*2.2)>.75))*(1-.7*sh)[:,None],np.zeros(len(q))),.14)       # lips drawn back
    sinews(M,[X((x,y,-1.35)) for x,y in ((2.2,1.5),(3.5,1.05),(4.4,.6),(4.4,-.6),(3.5,-1.05),(2.2,-1.5))],[X((x,y,-4.1)) for x,y in ((2.0,1.4),(3.2,.95),(4.1,.5),(4.1,-.5),(3.2,-.95),(2.0,-1.4))],[(u,v,r*X.k,sg,k) for u,v,r,sg,k in ((.03,.10,.035,.10,0),(.12,.05,.016,.20,0),(.20,.30,.028,.13,2),(.33,.28,.014,.2,1),(.58,.66,.02,.14,0),(.70,.62,.036,.10,1),(.80,.90,.026,.16,0),(.95,.86,.016,.24,0))],lambda p,u,h,n:(tone(UN,.60+.25*np.abs(u-.5)),np.zeros(len(p))),X.d(V(.9,0,-.35)),.08)      # slime
def wrecks(M,Q,cen,rad,rr):
    """what followed her lights: ribs, masts, a stern, all grown into the shell"""
    W1,W2=hx('#33272a'),hx('#5d4a42'); rng=np.random.default_rng(4); wood=lambda p,x,n:(np.where((tri(x[:,0]*7)>.88)[:,None],W1*.7,W2*(.85+.2*wob(p,1.))[:,None]),np.zeros(len(p)))
    for i,v,h,ln in ((128,1,9,.3),(118,24,11,-.35),(104,2,7.5,.2),(90,25,6,-.2)):
        b=Q[i,v]; o=unit(Q[i,v]-cen[i]); up=unit(o+V(0,0,.55)+V(0,ln,0)); limb(M,[(*(b-up*1.5),.50),(*(b+up*h*.6),.36),(*(b+up*h),.20)],lambda p,u,h_,n:(np.where((tri(u*8)>.9)[:,None],W1,W2),np.zeros(len(p))),7,7,.15); c=b+up*h*.66; d=unit(np.cross(up,V(.3,1,0)))
        limb(M,[(*(c-d*2.6-V(0,0,.5)),.16),(*(c+d*2.4+V(0,0,.3)),.13)],lambda p,u,h_,n:(np.tile(W1,(len(p),1)),np.zeros(len(p))),4,6,.15); L=h*.40; U,Vv=np.meshgrid(np.linspace(0,1,6),np.linspace(-1,1,6),indexing='ij'); Qs=c+d*(Vv*2.1*(1-.25*U))[...,None]-V(0,0,1)*(U*L+.25*np.abs(Vv))[...,None]+np.cross(d,V(0,0,1))*(.5*np.sin(U*3))[...,None]
        M.grid(Qs,np.stack([U,Vv],-1),lambda p,x,n:(np.where((tri(x[:,1]*2.5)>.85)[:,None],hx('#4a3438'),hx('#7d5c57')*(1-.35*x[:,0])[:,None]),np.where(x[:,0]>.72+.24*np.sin(x[:,1]*9),-1.,0.)),both=True,cell=.13,soft=True)
    i0=88                                                                                  # one hull half swallowed, its ribs standing out
    for k in range(8):
        i=i0+k*3; b=Q[i,-5]; o=unit(b-cen[i]); up=unit(V(0,0,1)-o*o[2]); limb(M,[(*(b-o*.6-up*3.0),.46),(*(b+o*2.9-up*2.0),.42),(*(b+o*4.4+up*.9),.34),(*(b+o*3.8+up*(3.8+.8*math.sin(k*2))),.16)],lambda p,u,h_,n:(np.where((tri(u*6)>.85)[:,None],W1,W2),np.zeros(len(p))),10,6,.14)
    for lv in (-1.6,.2,1.7): limb(M,[(*(Q[i,-5]+unit(Q[i,-5]-cen[i])*(2.2+.9*(lv>-1))+V(0,0,lv)),.24) for i in (i0,i0+7,i0+14,i0+(21 if lv<1 else 17))],lambda p,u,h_,n:(np.tile(W2*.8,(len(p),1)),np.zeros(len(p))),12,5,.14)
def build(M,at,yaw,pitch,arms,lamps,gaze):
    X=Xf(at,rot(yaw,pitch),1.); Q,c,rad,rr=shell(M,X); wrecks(M,Q,c,rad,rr); hd=Xf(X((9.5,0,-10.2)),X.R@rot(0,8),2.2); head(M,hd,gaze)
    for i,(a,r) in enumerate(arms): tentacle(M,[hd((-.4+.0*i,(1 if a[0][1]*0+i%2 else -1)*(1.0+.5*(i//2)),-1.6-.5*(i//3)))]+[V(*q) for q in a],r,i)
    for i,(a,r) in enumerate(lamps):
        q=[hd((-1.5,(-1 if i==0 else 1)*1.6,2.4))]+[V(*z) for z in a]; L=len(q); rs=np.interp(np.linspace(0,1,L),[0,.3,1],[1.75,.92,.34]); limb(M,[(*p,z) for p,z in zip(q,rs)],lambda p,u,h,n:(tone(FL,np.where(tri(u*11+.12*wob(p,.6))>.72,.12,.40+.25*(h>.6))),np.where(False,1,np.zeros(len(p)))),46,10,.16); lantern(M,q[-1]+V(0,0,-r*1.75),r)
    return X
ARMS=[([(27,-11,2),(33,-17,9),(33,-23,18),(27,-26,23),(23,-23,20)],2.4),([(30,10,4),(38,15,13),(43,12,23),(41,5,30),(36,4,28)],2.4),([(20,-17,-3),(17,-27,1.5),(9,-33,6),(0,-34,11),(-3,-31,15)],2.3),([(31,14,-2),(45,18,1),(56,13,8),(60,5,16),(56,1,20)],2.3),([(34,-8,-2),(45,-9,-1),(55,-12,4),(61,-17,12),(58,-21,17)],2.3),([(20,18,-2),(16,28,3),(6,33,10),(0,31,18),(4,27,22)],2.),([(34,3,-3),(48,3,-3),(62,-2,2),(70,-10,8),(68,-17,12)],2.1)]
LAMPS=[([(15,-8,27),(20,-20,38),(30,-31,39),(37,-37,34)],1.9),([(19,8,25),(30,14,26),(38,17,36),(46,14,43),(54,8,41),(57,6,36)],1.35)]
SA=[([(23,-7,-10),(33,-11,-15),(44,-13,-14),(53,-11,-8),(56,-9,-3)],2.2),([(24,7,-9),(35,10,-12),(47,10,-9),(57,7,-10),(63,5,-6)],2.2),([(20,-10,-13),(28,-16,-21),(38,-19,-25),(48,-19,-23),(52,-17,-18)],2.1),([(21,9,-13),(30,14,-20),(42,15,-22),(54,12,-18),(58,10,-13)],2.),([(18,-6,-16),(23,-10,-27),(31,-13,-35),(41,-13,-38),(47,-11,-34)],2.1),([(17,6,-16),(20,9,-27),(27,11,-36),(24,10,-43),(18,9,-42)],1.9),([(25,-2,-9),(37,-5,-7),(48,-6,-3),(57,-6,-3),(64,-5,2)],1.9)]
SLA=[([(17,-9,12),(26,-16,21),(39,-20,22),(50,-20,16)],2.0),([(18,8,9),(30,13,9),(39,15,17),(49,14,20),(57,12,15)],1.6)]
if __name__=='__main__':
    import time; t0=time.time(); what=sys.argv[1]; k=float(sys.argv[2]); lo='#c79aa6'; M=Mesh()
    if what in('hero','face'):
        heaven(lo,'#4d4470',(52,24),3.3,(1,.86,.80),.80,'#9a7496'); build(M,(-3,2,17),-31,0,ARMS,LAMPS,(46,-40,4)); print('triangles',M.tris,M.build('nuru')); E,T_=((52,-104,9),(16,-2,19)) if what=='hero' else ((38,-44,17),(6,-6,12.5))
        if what=='hero': sea('#1f1c36 #2f2a4b #453c62 #655680 #f0e0de',lo,E,T_,.6,foam=[(0,1,15,9),(18,-22,4,4),(50,-10,4.4,3.4),(47,-36,11,3.2),(20,-6,9,8)]); ship((47,-36,.2),200)
        view(f'/tmp/m/nuru_{what}.png',E,T_,35 if what=='hero' else 40,(1500*k,1000*k),24)
    else:
        heaven('#e3e4e6','#c4c9d6',(42,30),3.4,amb=1.0); build(M,(-4,0,6),0,0,SA,SLA,(80,-90,0)); print('triangles',M.tris,M.build('nuru')); ship((-40,-30,-30.),0); view('/tmp/m/nuru_side.png',(8,-160,10),(8,0,-8),38,(1500*k,760*k),24)
    print(round(time.time()-t0))
