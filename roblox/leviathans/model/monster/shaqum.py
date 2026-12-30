"""Shaqum, the White Silence. Blind: skin has grown over the eyes. She stands upright under the ice and listens, so her whole face has become
an ear, a dish of folds that opens toward a sound; the tusk feels the tremble of a hull through the ice, and five pairs of heavy arms close
round what she has heard."""
from lk import *
from lotan import ray
WH=ramp('#1f2a35 #475766 #7f909c #aebbc1 #d3dadb #eaebe6 #faf8f1'); EAR=ramp('#231c2c #4a3c50 #7d6876 #b29a9d #ddcbc3 #f3e9df'); INK=hx('#141a22'); LIT=hx('#a9ecf5'); HORN=ramp('#3a3f47 #747a7e #aeb0ab #d8d4c6 #f1ecdd'); BONE=ramp('#5f5a55 #98907f #c7bea6 #e6dfca #f8f4e6')
def R(s): return np.interp(s,[0,5,12,20,30,42,54,64,72],[5.0,6.2,8.4,9.3,8.3,6.6,4.8,3.0,2.0])
def sec(a,s):
    c,n=np.cos(a),np.sin(a); ab=np.minimum(a,2*np.pi-a); f=1+.05*np.exp(-(ab/.35)**2)-.05*np.exp(-((ab-1.05)/.15)**2)+.05*np.exp(-((ab-1.6)/.3)**2)
    be=ss(1.95,2.15,ab); f*=1-be*.09*((s/3.0)%1)+be*.03; bk=1-be; f*=1+bk*(.075*((s/4.4)%1)-.02)+bk*.05*np.exp(-((ab-.62)/.22)**2); fold=ss(9,2,s); f*=1-fold*.07*((s/1.8)%1); return n*f*1.06,c*f*.98
def hide(p,x,n):
    s,v=x.T; ab=np.minimum(v,1-v)*2*np.pi; w=wob(p,.28); w2=wob(p,.8,2); w3=wob(p,1.9,1); h=np.cos(ab); R_=R(s)
    t=.80-.30*ss(.35,.95,h+.22*w)-.12*ss(30,66,s)+.04*w2; pat=(w2+.6*wob(p,.55,5)>.55)&(h>-.45); t[pat]-=.13; c=tone(WH,t)
    ch=tri(s/4.4+.30*ab+.16*w+.05*w2); m=(ch>.80+.12*w2)&(ab>.35)&(ab<1.45+.35*w); c[m]=tone(WH,t-.24)[m]
    be=ab>2.05; saw=(s/3.0)%1; c[be]=tone(WH,.86-.16*saw)[be]; c[be&(saw<.07)]=WH[1]; c[np.abs(ab-2.05)<.03]=WH[1]
    seg=(s/4.4)%1; bk=(ab<1.98)&(s>2); c[bk&(seg<.055)]=WH[1]; c[bk&(seg>.90)&(ab<1.6)]=tone(WH,np.full(len(p),.97))[bk&(seg>.90)&(ab<1.6)]
    ice=(ab<1.15+.35*w)&(w+.55*w2+.25*w3>.05)&(s>4); c[ice]=tone(WH,.44+.09*w2-.10*(np.abs(np.sin(1.3*p[:,0]+1.7*p[:,2]+1.5*w2))<.07))[ice]; rim=(ab<1.15+.35*w)&(np.abs(w+.55*w2+.25*w3-.05)<.045)&(s>4); c[rim]=WH[6]
    g=np.zeros(len(p)); k=np.floor(s/6.0); rn=np.abs(np.sin(k*12.9898)*43.758)%1; r2=np.abs(np.sin(k*4.1414)*97.31)%1; ds=(s/6.0-k-.35-.3*rn)*6.0; dh=(ab-1.42-.16*(r2-.5))*R_-(.5*(rn-.5))*ds; q=np.hypot(ds/(1.1+1.5*r2),dh/(.20+.26*rn))+.18*w3; vis=(s>9)&(s<62)&(rn>.12); halo=vis&(q<2.1); c[halo]=mixc(c,np.tile(EAR[3]*.55+LIT*.35,(len(p),1)),.75*ss(2.1,.9,q))[halo]; core=vis&(q<1.); c[core]=LIT*(.95-.35*q[core])[:,None]; g[core]=.45
    for a0,s0,l,sl,wd in ((.9,17,11,.05,.24),(1.05,18,10,.05,.2),(1.2,19.5,8,.05,.2),(.6,15,7,.09,.16),(-.8,30,12,-.04,.24),(-1.0,31,10,-.04,.2),(-1.25,12,7,.12,.2),(1.5,33,8,-.07,.2),(1.7,44,6,.1,.17),(-1.5,42,9,.05,.2)):
        aa=np.where(v>.5,(v-1)*2*np.pi,v*2*np.pi); d=np.abs(aa-a0-sl*(s-s0)-.03*np.sin(s*1.9))*R_; e_=np.sqrt(np.clip(1-((s-s0)/(l/2))**2,0,1)); m=(d<wd*2.1*e_); c[m]=WH[5]; m=(d<wd*e_); c[m]=EAR[2]
    return c*(1-.25*np.exp(-((ab-1.05)/.10)**2))[:,None],g
def head(M,X):
    """a goblin shark's face behind a blade of a snout: sunken, all bone, skin drawn tight over eye pits that have closed; X = where she listens"""
    E_=X; X=X.then((.9,0,-.1),np.eye(3),1.5)
    C=Clay((-3.2,-3.0,-3.0),(7.3,3.0,3.4),.115); C.ball((-1.0,0,.35),(2.0,1.75,2.05),.5); C.cone((0,0,.95),(3.1,0,.80),1.40,.92,.6,sq=(1,.95,1.0)); C.cone((2.6,0,.85),(6.9,0,.60),.95,.10,.7,sq=(1,.95,.62)); C.cone((-.8,0,2.15),(3.2,0,1.50),.26,.12,.22)
    C.cone((-.6,0,-.35),(2.6,0,-.05),1.45,.62,.7,sq=(1,.98,1.0))
    for s in (1,-1):
        C.cone((-.9,s*1.55,1.45),(2.2,s*.72,1.30),.30,.14,.45); C.cone((-.9,s*1.50,.10),(2.6,s*.86,.0),.34,.16,.55)                  # brow and cheekbone stand out
        C.ball((.75,s*1.42,.78),(1.0,.52,.50),.30,cut=True); C.ball((-.35,s*1.70,-.70),(.75,.30,.45),.40,cut=True); C.cone((2.6,s*.92,.45),(4.2,s*.60,.50),.11,.05,.2,cut=True)
        for i in range(4): C.cone((.35+.62*i,s*(1.22-.13*i),-.05),(.55+.62*i,s*(1.02-.12*i),-1.10),.10,.06,.10)                              # sinews to the jaw
    C.F=np.maximum(C.F,-(C.X[...,2]+1.02+.08*np.sin(C.X[...,0]*5))-np.where(C.X[...,0]>.2,0,9)).astype('f')
    def f(q,n,sh):
        x,y,z=q.T; w=wob(q,1.2); w2=wob(q,3.,2); a=np.abs(y); t=.80+.06*w+.03*w2+.08*n[:,2]-.34*(x<-.9); pit=np.hypot((x-.75)/1.12,(z-.78)/.56); so=(pit<1)&(a>.45); t[so]-=.34; ra=np.arctan2((z-.78)*2,x-.75); fo=so&(tri(ra*2.2+.25*w)>.70)&(pit>.25); t[fo]-=.17; li=so&(np.abs(z-.78-.10*np.sin((x-.75)*2.2))<.085*np.clip(1.35-np.abs(x-.75)*1.7,0,1)); ck=np.abs(np.sin(1.9*x+2.7*z+2.*w))<.045; t[ck]-=.18; c=tone(WH,t); c[li]=INK
        cr=(n[:,2]>.35)&(w+.5*w2>.12)&(x<4.6); c[cr]=tone(WH,.46+.10*w2)[cr]; lp=(z<-.42+.10*w2)&(x>.1); c[lp]=tone(EAR,.36+.10*w-.18*(tri(x*2.4+.3*w)>.72))[lp]; un=(n[:,2]<-.6)&(z<-.8); c[un]=EAR[0]*.55; return c*(1-.72*sh**1.05)[:,None],np.zeros(len(q))
    put(M,C,3600,X,f,.14); sf=lambda p,u,v,uu=0:(tone(EAR,.52-.25*(tri(u*3.5+.3*wob(p,1.))>.72)-.12*np.abs(v-.5)),np.zeros(len(p)))
    # the jaws: thrown forward out of the face on their own arch of gristle
    up_=X.then((1.25,0,-1.62),rot(0,-9),1.); lo_=X.then((.75,0,-2.0),rot(0,-52),1.)
    for G,q,LX in ((up_,1,3.5),(lo_,-1,3.3)):
        D=Clay((-1.4,-1.7,-1.0),(4.6,1.7,1.0),.10)
        for s in (1,-1): D.cone((-.8,s*1.10,0),(1.6,s*.92,0),.24,.26,.2,sq=(1,1,1.1)); D.cone((1.6,s*.92,0),(LX,s*.20,q*.08),.27,.22,.25)
        D.ball((1.2,0,q*.30),(2.2,.95,.24),.3)
        if q>0: D.cone((-.9,0,.10),(2.7,0,.05),.95,.40,.35,sq=(1,1,.35))                                  # the palate grows out of the skull
        for s in (1,-1):
            for i in range(9): x=LX+.10-.40*i; y=s*float(np.interp(x,[0,1.6,LX+.12],[1.10,1.0,.24])); D.cone((x,y,-q*.10),(x-.10,y*.90,q*.34),.15,.05,.09)          # roots of the teeth show through the gum
        def jf(q_,n,sh,q=q): x,y,z=q_.T; w=wob(q_,1.4); t=.70+.07*w-.18*(tri(x*1.5+.3*w)>.80); c=tone(WH,t); g=(z*q<-.02+.05*np.sin(x*9)); c[g]=tone(EAR,.30+.10*w)[g]; r=(np.abs(y)<.55)&(z*q<.12)&(n[:,2]*q<0); c[r]=EAR[0]*.6; return c*(1-.7*sh)[:,None],np.zeros(len(q_))
        put(M,D,1500,G,jf,.12)
        for s in (1,-1):
            for i in range(9): x=LX+.12-.40*i; y=s*float(np.interp(x,[0,1.6,LX+.12],[1.02,.92,.12])); L=(1.7,1.05,1.9,1.2,1.5,.9,1.15,.7,.6)[i]*(1. if q>0 else .92); tooth(M,G((x,y,-q*.10)),G.d(V(.34 if i<3 else .10,s*(.10 if i%2 else .22),-q)),L*X.k,.095*X.k,HORN[4],HORN[2],G.d(V(-.22,0,0)),.08)
    for s in (1,-1):                                                                      # torn folds from the cheek to the thrown jaws
        a=np.array([X((.1+.35*i,s*(1.50-.05*i),-.55-.10*i)) for i in range(5)]); b=np.array([up_((-.6+.55*i,s*1.16,-.05)) for i in range(5)]); d_=np.array([lo_((-.7+.52*i,s*1.12,.10)) for i in range(5)])
        ai=np.array([X((-.2+.75*i,s*(1.12-.13*i),-.45)) for i in range(5)]); bi=np.array([up_((-.5+.75*i,s*float(np.interp(-.5+.75*i,[0,1.6,3.5],[.92,.74,.16])),.05)) for i in range(5)]); web(M,np.array([ai[0]*(1-t)+bi[0]*t for t in np.linspace(0,1,8)]),np.array([ai[4]*(1-t)+bi[4]*t for t in np.linspace(0,1,8)]),lambda p,u,v,uu:(tone(EAR,.34+.10*wob(p,1.1)-.20*(tri(v*9+.5*wob(p,.8))>.70)),np.zeros(len(p))),9,18,0.,-s*.12*X.k,.10,torn=lambda p,u,v:(np.abs(u-.55)<.30)&(wob(p,.95,7)>.62)); web(M,b,d_,sf,9,7,.30,s*.22*X.k,.11,torn=lambda p,u,v:(u>.42+.20*np.sin(v*13)+.14*np.sin(v*29))&(np.abs(v-.5)<.36))
    sn=lambda p,u,h,n:(mixc(tone(EAR,.50+.12*wob(p,1.3)-.16*(tri(h*2.2+u*1.5)>.72)),tone(WH,.86+0*u),.55*np.exp(-((u-.5)/.22)**2)+.5*np.exp(-((h-.35)/.08)**2)),np.zeros(len(p)))       # flesh at the roots, stretched pale and wet between
    SI=[(.02,.10,.17,.10,0),(.13,.17,.05,.24,0),(.19,.33,.10,.12,2),(.30,.34,.035,.34,1),(.37,.46,.20,.07,0),(.48,.52,.045,.22,0),(.55,.70,.085,.15,2),(.64,.66,.03,.30,0),(.72,.80,.14,.10,1),(.80,.86,.055,.20,0),(.92,.95,.10,.12,0),(.60,.60,.09,.0,3)]
    for s in (1,-1):
        sinews(M,[X((x,s*(1.30-.17*x),-.62)) for x in (-.1,.7,1.5,2.3,2.9)],[up_((x,s*float(np.interp(x,[0,1.6,3.5],[1.12,.95,.24])),.16)) for x in (-.4,.6,1.5,2.3,3.0)],[(u+.015*s,v,r*.50*X.k,sg*1.25,k) for u,v,r,sg,k in SI],sn,unit(V(0,0,-1)+X.d(V(-.3,s*.6,0))),.30,.07)          # sinew that throws the jaw forward
        strands(M,np.array([up_((x,s*np.interp(x,[0,1.6,3.5],[1.0,.88,.3]),-.15)) for x in (-.4,.6,1.6,2.6)]),np.array([lo_((x,s*np.interp(x,[0,1.6,3.5],[1.0,.88,.3]),.15)) for x in (-.4,.6,1.6,2.6)]),10,.045*X.k,.08,41+s,lambda p,u,h,n:(tone(WH,.8+.0*u),np.zeros(len(p))))
    G=Clay((-.6,-1.2,-2.4),(1.4,1.2,-.4),.1); G.ball((.35,0,-1.4),(.45,.95,.75),.1); put(M,G,160,X,lambda q,n,sh:(np.tile(EAR[0]*.32,(len(q),1)),np.zeros(len(q))),.16)     # the dark of the throat
    F_=X; X=E_
    # the ear: two layered dishes of stiff rays with folded skin between, open toward the sound
    for lay,(n,L,tilt,rr,r0) in enumerate(((11,8.6,.02,.34,2.0),(9,5.4,.50,.26,1.9))):
        rs=[]
        for i in range(n):
            a=2*math.pi*(i+.5*lay)/n; o=V(0,math.sin(a),math.cos(a)); l=L*(1+.22*math.cos(a-.35))*(1+.22*math.sin(i*2.7+lay))*(.55 if (i,lay) in ((2,0),(7,0),(4,1)) else 1.); d=unit(o+V(tilt-.22*abs(math.sin(i*1.9)),0,-.12)); b=V(-1.0+.65*lay,0,0)+o*r0; c=ray(X(b),X.d(d),X.d(V(1,0,0)),l*X.k,rr*X.k,(.42 if lay==0 else .3)+.16*math.sin(i*3.1)); rs.append((a,curve(c,24)[:,:3]))
            limb(M,c,lambda p,u,h,n_:(tone(WH,.40-.18*(tri(u*7)>.82)+.45*ss(.7,1,u)),np.zeros(len(p))),14,7,.17)
        def sk(p,u,v,uu,lay=lay):
            w=wob(p,.8); fo=np.abs(v-.5)*2; t=.06+.34*uu+.12*w-.18*(fo<.16)+.10*(tri(uu*6+.3*w)>.75); c=tone(EAR,t); m=(np.abs(fo-.42-.10*np.sin(uu*16))<.05)&(uu>.18)&(uu<.74); c[m]=LIT; e=u>.93; c[e]=EAR[3]; return c,np.where(m,.75,0)
        for i in range(n): A,B=rs[i][1],rs[(i+1)%n][1]; web(M,A[:22],B[:22],sk,14,9,.30,-.7*(1 if lay==0 else .6),.16,torn=lambda p,u,v,i=i:(u>.74+.20*math.sin(i*2.1)-.34*np.sin(v*math.pi)*(i%3==0)+.07*np.sin(v*9+i)+.05*np.sin(v*23+i*2))|((wob(p,.55,i*1.3)>.78)&(u>.35)&(u<.72)))
    X=F_
    # the tusk: twisted, chipped, long as a mast
    b,d=V(2.55,-.12,1.12),unit(V(1.,-.10,.22)); L=8.6; tw=lambda p,x,n:(tone(BONE,np.where(((x[:,0]*15+x[:,1])%1)<.16,.18,.70+.25*x[:,0])),np.zeros(len(p))); tube(M,[(*X(b-d*1.0),.44*X.k),(*X(b+d*.8),.42*X.k),(*X(b+d*L*.3+V(0,0,-.25)),.34*X.k),(*X(b+d*L*.62+V(0,0,-.15)),.20*X.k),(*X(b+d*L*.80+V(0,0,.25)),.03)],tw,44,9,cell=.12)
    limb(M,ray(X((2.3,.52,1.10)),X.d(V(1.,.35,.62)),X.d(V(0,0,1)),2.1*X.k,.28*X.k,-.15),lambda p,u,h,n:(tone(BONE,np.where(u>.9,.15,.7-.3*(tri(u*5)>.8))),np.zeros(len(p))),9,7,.12)                       # a second, broken off
def arm(M,T,s0,side,L,reach,i):
    P,t,N,S,r=T.at(s0); S=S*side; b=P+S*r*.80-N*r*.50; f=-N; h=-t                          # f belly side, h toward the head
    el=b+(S*.95+f*.50+h*.30)*L*.34; wr=el+(f*1.0-S*.16*1+h*(.55*reach-.35))*L*.42; tp=wr+(f*.55-S*.62-h*.55)*L*.40; mid=lambda a,b_,k:a*(1-k)+b_*k
    limb(M,[(*b,2.1),(*(mid(b,el,.5)+h*.35),1.55),(*mid(b,el,.86),.85),(*el,1.45),(*(mid(el,wr,.28)-f*.35),1.25),(*mid(el,wr,.8),.55),(*wr,1.0),(*(mid(wr,tp,.35)+f*.9),.62),(*(mid(wr,tp,.75)+f*.9),.36),(*(tp-S*.6+f*2.2),.02)],lambda p,u,h_,n:(tone(WH,.74-.12*(h_<.45)-.26*(tri(u*3.5+.05*i)>.84)-.13*(tri(h_*1.5+u*2.2)>.72)-.48*ss(.70,.80,u)+.10*wob(p,.7)),np.zeros(len(p))),24,10,.17)
    for k in (.30,.52,.70): q=mid(el,wr,k); tooth(M,q+f*.4,unit(f*.5-S*.7-h*.4),2.2,.42,HORN[4],HORN[1],cell=.12)
    plate(M,mid(b,el,.35)+S*1.1,unit(el-b),S+h*.4,4.2,3.2,.7,lambda u,v,p:(tone(WH,np.where(u>.62+.2*np.abs(v),.98,.42+.3*u)),np.zeros(len(u))),cell=.18)
def build(M,ctl,look_):
    T=Trunk(ctl,170,30,R,sec,up=V(-1,0,0) if abs(unit(V(*ctl[1])-V(*ctl[0]))[2])>.75 else V(0,0,1)); T.draw(M,hide,.19); P,t,N,S,r=T.at(0); f=unit(V(*look_)); up=unit(N*.6-t-f*((N*.6-t)@f)); X=Xf(P-t*2.4+f*1.2,np.stack([f,np.cross(up,f),up],1),2.35); head(M,X)
    for i,s0 in enumerate((8,15.5,23,31,39,46.5,53)):
        for sd in (1,-1): arm(M,T,s0,sd,(13.,25.,26.,23,18.,13.,9.)[i],(.2,.35,.6,.4,.3,.2,.2)[i]+.18*sd,i)
    w_=lambda u,v,p:(tone(WH,np.where(u>.62+.2*np.abs(v),1.,.34+.35*u-.2*(np.abs(v)<.12))),np.zeros(len(u)))
    for i,s in enumerate(np.arange(5,66,2.6)):                                             # ridge of ice-worn blades
        P,t,N,S,r=T.at(s); k=np.interp(s,[4,18,66],[.8,1.25,.45])
        for a in ((0,) if i%2 else (.34,-.34)): o=N*math.cos(a)+S*math.sin(a); plate(M,T.skin(s,a)-o*.4,t*1.0+o*.62,o,6.2*k,2.7*k,.7*k,w_,shape=(.7,1.,.8,.42,.03),bend=-.03,cell=.17)
    for i,s in enumerate(np.arange(6.4,60,4.4)):                                           # side points of the shells, like a sea louse's
        P,t,N,S,r=T.at(s); k=np.interp(s,[4,18,60],[.8,1.15,.5])
        for sd in (1,-1): a=sd*1.86; o=N*math.cos(a)+S*math.sin(a); plate(M,T.skin(s,a)-o*.7,t*.62+o*.55-N*.45,o+N*.3,5.4*k,3.8*k,.75*k,lambda u,v,p:(tone(WH,np.where(u>.70+.2*np.abs(v),1.,.52+.25*u-.14*(tri(u*3)>.82))),np.zeros(len(u))),shape=(.9,1.,.86,.5,.05),cell=.18)
    P,t,N,S,r=T.at(T.L-1); rs=[]                                                            # tail: broad beating fluke, lies flat like a whale's
    for a,l in ((-82,9),(-60,15),(-34,12),(0,6),(34,12),(60,15),(82,9)): A=math.radians(a); c=ray(P,t*math.cos(A)+S*math.sin(A),t,l,.8,.3); limb(M,c,lambda p,u,h,n:(tone(WH,.62-.2*(tri(u*6)>.8)+.3*ss(.7,1,u)),np.zeros(len(p))),12,7,.18); rs.append(curve(c,20)[:,:3])
    for i in range(6): web(M,rs[i][:19],rs[i+1][:19],lambda p,u,v,uu:(tone(WH,.30+.5*uu-.15*(tri(v*3)>.85)+.2*(u>.9)),np.zeros(len(p))),9,6,.18,0,.18)
    return X
UP=[(2.5,0,37),(1.2,0,31),(-1.2,0,23),(-2.6,0,14),(-2.2,0,5),(0,0,-4),(4,2,-13),(10,5,-22)]
SW=[(34,0,3),(26,0,2.5),(15,1,1.5),(4,2,.5),(-8,1,0),(-19,-2,.5),(-29,-4,2),(-37,-3,4)]
def floes(E,mm):
    G=Mesh(); rng=np.random.default_rng(5)
    for (x,y,r) in mm:
        n=rng.integers(5,8); a=np.sort(rng.uniform(0,2*np.pi,n)+0); a=np.linspace(0,2*np.pi,n,endpoint=False)+rng.uniform(-.3,.3,n); q=np.stack([x+r*np.cos(a)*rng.uniform(.75,1.2,n),y+r*np.sin(a)*rng.uniform(.6,1.1,n)],1); h=rng.uniform(.35,.95); top=np.c_[q,np.full(n,h)]; lo=np.c_[q*1.0+(q-[x,y])*.04,np.full(n,-1.2)]; c=V(x,y,h+.05); T=[]
        for i in range(n): j=(i+1)%n; T+=[(c,top[i],top[j]),(top[i],lo[i],lo[j]),(top[i],lo[j],top[j])]
        G.add(np.array(T),lambda p,x_,nn:(np.where((nn[:,2]>.5)[:,None],tone(WH,.90+.10*wob(p,.5)-.12*(np.abs(np.sin(.9*p[:,0]+.7*p[:,1]+wob(p,.7)))<.03)),tone(WH,.44+.1*wob(p,1.)-.14*(p[:,2]<.15))),np.zeros(len(p))),cell=.12)
    G.build('ice')
if __name__=='__main__':
    import time; t0=time.time(); what=sys.argv[1]; k=float(sys.argv[2]); lo='#e2e8ea'; M=Mesh()
    if what in('hero','face'):
        heaven(lo,'#8fa9bb',(54,34),3.3,(1,.96,.92),.80,'#c3d0d7'); X=build(M,UP,(.93,-.36,-.20) if what=='hero' else (.93,-.36,-.20)); E,T_=((60,-96,7),(8,2,27.5)) if what=='hero' else ((36,-50,43),(13,-5,38.5)); print('triangles',M.tris,M.build('shaqum'))
        if what=='hero': sea('#24404e #335767 #4a7482 #6b95a0 #f3f7f5',lo,E,T_,.35,foam=[(-1.6,0,8.6,8.2),(26,-19,11,3.2)]); ship((26,-19,.1),200); floes(E,[(-16,-8,5.5),(-13,9,6),(9,14,5),(12,-7,3.2),(-24,-24,7),(3,-40,4.5),(20,-44,3),(44,-5,6),(40,24,9),(-30,14,8),(-44,-2,9),(8,40,10),(60,10,8),(-6,-20,2.4),(12,-30,2.),(-20,45,12),(70,60,14)])
        view(f'/tmp/m/shaqum_{what}.png',E,T_,36 if what=='hero' else 46,(1500*k,1000*k),24)
    else:
        heaven('#cfd6dc','#a9b6c4',(42,30),3.2,amb=.85); build(M,SW,(1,-.06,-.02)); print('triangles',M.tris,M.build('shaqum')); ship((30,-32,-16.),180); view('/tmp/m/shaqum_side.png',(16,-150,26),(16,0,3),38,(1500*k,760*k),24)
    print(round(time.time()-t0))
