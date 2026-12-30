"""Lotan, the Thunder's Coil. She hunts by rearing over a ship, striking down and winding round it: a moray's head that is only the end of the body, loose folded belly, crooked limbs to brace her, a lightning sail
that charges before she strikes, and a long torn ribbon for a tail."""
from lk import *
SK=ramp('#0f0e1c #1f1d38 #353457 #55587e #8288a3 #b9bcc6 #e6e3dd'); MASK=ramp('#1a1626 #3f3a4c #847d80 #b9b0a4 #ddd3bf #f0e8d6 #fdfaf0'); INK=hx('#0d0b18'); FIN=ramp('#17142b #332b57 #5b4a86 #8f7aa8 #cdb9c6'); BOLT=hx('#c9d4ff'); BRASS=hx('#a98452'); HORN=ramp('#14121f #2a2636 #57505c #a0958c #e4d8c2')
LEN=160
def R(s): return np.interp(s,[0,3,8,15,22,32,50,80,110,135,150,160],[4.0,4.15,4.45,4.75,4.6,4.15,4.2,4.0,3.3,2.4,1.5,.85])
def sec(a,s):
    c,n=np.cos(a),np.sin(a); w=1+.22*np.exp(-((s-15)/6)**2)-.10*ss(110,150,s); ab=np.abs(np.where(a>np.pi,2*np.pi-a,a))
    m=1+.15*np.exp(-(ab/.24)**2)+.055*np.exp(-((ab-.85)/.28)**2)+.05*np.exp(-((ab-1.75)/.22)**2)-.06*np.exp(-((ab-1.35)/.13)**2)-.05*np.exp(-((ab-.45)/.12)**2)
    m*=1+.018*np.sin(s*2.1+ab*2.2)                                   # muscle blocks under the hide
    be=ss(2.12,2.32,ab); saw=(s/2.0)%1; m=m*(1+be*(.022*np.sin(s*1.25+2.6*np.sin(s*.31)+ab*2.4)+.016*np.sin(s*2.9+1.7*np.sin(s*.7)-ab*3.1)))+be*.03
    y,z=n*m*w,c*m; z=np.where(z<-.86,-.86+(z+.86)*.35,z); return y,z
def bolt(s,ab):
    """the lightning line: one jagged seam from cheek to tail with forks"""
    y0=1.36+(.20+.12*np.sin(s*.83))*(tri(s/3.7+.22*np.sin(s*.71))*2-1)+.09*np.sin(s*1.9+1.3*np.sin(s*.4)); d=np.abs(ab-y0); k=.075*(1-.5*ss(80,155,s)); f1=(np.abs(ab-(y0-.10-.16*((s/6.8)%1*6.8)))<.035)&(((s/6.8)%1)<.42)&(ab<y0); return d,k,f1
def hide(T,charge=1.):
    def f(p,x,n):
        s=x[:,0]; v=x[:,1]; ab=np.minimum(v,1-v)*2*np.pi; w=wob(p,.5); w2=wob(p,1.4,2); R_=R(s)
        belly=ab>2.2; t=.10+.44*ss(.5,2.1,ab+.16*w)+.05*w2
        ch=(s/3.1+.42*np.abs(ab-1.2)+.05*w)%1; on=ss(.30,.36,np.abs(ch-.5)*2); t=np.where((on<.5)&(ab>.35)&(ab<2.0),t-.13,t); t=np.where((np.abs(ch-.5)*2>.30)&(np.abs(ch-.5)*2<.36)&(ab>.5)&(ab<2.),t+.17,t)
        fb=((s*2.2)%1-.5); row=np.floor(ab*R_*1.9); sc=np.hypot(((s*1.25+.5*(row%2))%1-.5)*1.8,(ab*R_*1.9-row)-1.0)>1.0; t-=.035*sc*(ab<2.0); col=tone(SK,t)
        # the belly: loose wet skin, paler, blotched, with slack folds that run together; no plates
        bk=ss(1.95,2.55,ab+.22*w); bc=tone(MASK,.44+.10*w+.07*w2); f1_=np.abs(np.sin(s*.62+1.3*np.sin(s*.31)+ab*1.2+.9*w)); f2_=np.abs(np.sin(s*1.45+.85*np.sin(s*.7)-ab*1.6+.7*w)); bc*=(1-.55*np.exp(-(f1_/.10)**2)-.34*np.exp(-(f2_/.09)**2)*(w2>-.2))[:,None]; bl=(wob(p,.9,6)+.4*w2>.48); bc[bl]*=.62; col=mixc(col,bc,bk)
        d,k,fk=bolt(s,ab); g=np.zeros(len(p)); rim=(d<k*2.3)&(s>3); core=(d<k)&(s>3); col[rim]=INK; col[core]=BOLT*(.55+.45*charge); g[core]=.85*charge; col[fk&(s>3)]=BOLT*.8; g[fk&(s>3)]=.6*charge
        dots=(np.hypot((s/3.1+.42*.0+.5)%1*3.1-1.55,(ab-.92)*R_)<.30); col[dots]=tone(FIN,np.full(len(p),.72))[dots]
        sh=ss(2.12,2.2,ab)*ss(2.3,2.2,ab)*.35+np.exp(-((ab-1.35)/.10)**2)*.12+np.exp(-((ab-.45)/.10)**2)*.12
        return col*(1-sh)[:,None]*(1-.0*g)[:,None],g
    return f
def finpaint(k=0):
    def f(p,u,v,uu):
        w=wob(p,.9,k); t=.78-.62*ss(.0,.75,uu+.05*w); c=tone(FIN,t); rib=tri(v*3+.0)>.90; c[rib&(uu<.9)]=tone(FIN,t*.55)[rib&(uu<.9)]; vein=(np.abs(v-.5-.10*(tri(uu*5)*2-1))<.028)&(uu>.12)&(uu<.86); c[vein]=BOLT; edge=u>.93; c[edge]=tone(MASK,np.full(len(p),.75))[edge]; return c,np.where(vein,.75,0)
    return f
def rodpaint(p,u,h,n):
    t=.12+.85*ss(.45,1.,u)-.10*(tri(u*9)>.8); c=tone(HORN,t); g=np.zeros(len(p)); m=(h<.12)&(u>.2)&(u<.93); c[m]=BOLT; g[m]=.7; return c,g
def ray(b,d,out,L,r,hook=.5,n=24):
    """one conductor limb: thick root, a knuckle, a second bone, a hooked point"""
    d,out=unit(d),unit(out); u=np.array([0,.22,.42,.50,.72,.90,1.]); rr=r*np.array([1.15,.95,.72,.90,.55,.28,.02]); off=np.array([0,.10,.17,.17,.10,-.02,-.12])*hook*L; return np.c_[b+d*(u*L)[:,None]+out*off[:,None],rr]
def head(M,X,gape=26,gaze=(0,0,0),legs=1.):
    """a moray's: no horn, no plate, no neck. The body simply opens. One hide runs from the back over the skull to a blunt wet snout;
    the hinge sits far behind the eye, the throat hangs in a bag, one round gill hole on each side"""
    skin=hide(None)
    def paint(mouth):
        def f(q,n,sh):
            x,y,z=q.T; a=np.abs(y); w=wob(q,1.1); w2=wob(q,2.8,2); ab=np.arctan2(a*1.05,z+.35); s_=10.5-1.75*x; v=np.clip(ab/(2*np.pi),0,.5); c,g=skin(q*1.75,np.stack([s_,v],1),n); c=c.copy(); g=np.zeros(len(q))
            pl=ss(.2,3.6,x+.5*w)*ss(2.0,.9,ab)*.62; c=mixc(c,tone(SK,.52+.10*w+.05*w2),pl)                                      # the face pales toward the snout, like a drowned thing
            sp_=(wob(q,2.1,5)+.5*w2>.62)&(ab<1.9); c[sp_]=tone(SK,.20+.1*w2)[sp_]; fo=(tri(np.hypot(x+1.6,(z+.2)*.8)*1.35+.25*w)>.80)&(x<1.3)&(ab>.7); c[fo]*=.55                       # folds round the hinge
            lip=(np.abs(z+.62)<.24+.05*w2) if mouth>0 else (np.abs(z-.05)<.22+.05*w2); lip&=(x>-1.2)&(np.abs(n[:,2])<.8); c[lip]=tone(MASK,.40+.1*w-.18*(tri(x*3.1+.4*w)>.75))[lip]
            un=(n[:,2]*mouth<-.45)&(np.abs(z+(.62 if mouth>0 else -.05))<.55)&(x>-1.5); c[un]=hx('#33222c')*(.8+.25*w[un])[:,None]
            if mouth>0: gh=np.min([np.hypot((x+3.05+1.05*g_)/(.50-.05*g_),(z+.55-.22*g_)/(.70-.10*g_)) for g_ in range(3)],0); c[gh<1.]=INK*.6; rg=(gh>1.)&(gh<1.38); c[rg]=tone(SK,.44+.1*w2)[rg]; ey=np.hypot((x-2.75)/.62,(z-.62)/.44)<1; c[ey&(a>.5)]*=.45
            sc=(np.abs(np.sin(1.15*x-2.3*z+1.4*w))<.028)&(w2>.1)&(ab<1.8); c[sc]=tone(MASK,.52+0*w)[sc]; return c*(1-.74*sh**1.08)[:,None],g
        return f
    C=Clay((-5.4,-3.2,-3.4),(6.2,3.2,3.4),.12); C.cone((-4.6,0,-.05),(-1.5,0,.12),2.42,2.42,.6,sq=(1,.98,1.02)); C.cone((-1.5,0,.12),(1.6,0,.42),2.36,1.72,.9,sq=(1,.95,1.)); C.cone((1.6,0,.40),(4.5,0,.02),1.55,.90,.8,sq=(1,.95,.92)); C.ball((4.75,0,.02),(.95,.86,.70),.5)
    C.ball((-1.5,0,1.35),(2.9,1.75,1.95),1.0)                                                 # muscle over the skull
    for s in (1,-1):
        C.ball((-1.0,s*1.72,-.25),(1.9,.95,1.5),.7); C.cone((1.5,s*1.05,1.10),(3.6,s*.62,.86),.40,.22,.35); C.cone((.6,s*1.55,-.40),(4.9,s*.62,-.42),.34,.24,.30)                          # jaw muscle, brow, lip
        C.ball((2.75,s*1.22,.62),(.52,.34,.32),.15,cut=True); [C.ball((-3.05-1.05*g_,s*2.45,-.55+.22*g_),(.42-.05*g_,.60,.62-.10*g_),.22,cut=True) for g_ in range(3)]; C.cone((5.05,s*.42,.30),(5.62,s*.56,.44),.15,.11,.10); C.ball((5.70,s*.57,.46),(.13,.08,.08),.04,cut=True)
    X_=C.X[...,0]; C.F=np.maximum(C.F,-(C.X[...,2]+.66+.10*np.sin(X_*1.9)-.16*ss(3.6,5.4,X_)-3.2*ss(-1.2,-2.1,X_)*0)-np.where(X_>-1.7,0,9)).astype('f'); put(M,C,4200,X,paint(1),.10)
    J=X.then((-1.5,0,-.75),rot(0,-gape),1.); D=Clay((-2.6,-3.0,-3.6),(7.2,3.0,1.5),.12)
    for s in (1,-1): D.cone((-.4,s*1.55,-.35),(3.4,s*1.12,-.50),.80,.60,.5); D.cone((3.4,s*1.12,-.50),(6.15,s*.34,-.30),.60,.46,.45)
    D.ball((2.9,0,-.95),(3.5,1.25,.46),.6); D.cone((-1.0,0,-1.2),(2.4,0,-1.25),1.75,1.0,.9,sq=(1,1.05,.80)); D.ball((6.2,0,-.32),(.52,.55,.46),.3); put(M,D,2300,J,paint(-1),.10)
    # the bag of the throat and the skin of the cheeks: tie the jaw to the body, so nothing hangs on a hinge
    A_=lambda s,m:np.array([X((x,s*y,z)) for x,y,z in m]); up=[(-2.0,2.15,-.9),(-.6,2.20,-.72),(.7,1.72,-.66),(1.9,1.38,-.62)]; lo=[(-1.2,1.75,-.5),(.2,1.95,-.12),(1.5,1.62,-.05),(2.7,1.36,-.02)]
    for s in (1,-1):
        U,Lw=A_(s,up),np.array([J((x,s*y,z)) for x,y,z in lo]); web(M,np.array([U[0]*(1-t)+Lw[0]*t for t in np.linspace(0,1,8)]),np.array([U[3]*(1-t)+Lw[3]*t for t in np.linspace(0,1,8)]),lambda p,u,v,uu:(tone(FIN,.16+.10*wob(p,.9)+.16*(tri(u*3+.3*wob(p,.7))>.74)-.06*v),np.zeros(len(p))),12,14,0.,-s*.42*X.k,.10,torn=lambda p,u,v:(v>.70+.10*np.sin(u*13)+.05*np.sin(u*31))&(np.abs(u-.5)<.40))
    th=hx('#e2dac6'); rt=hx('#6e5c4c')
    for s in (1,-1):
        for i in range(25):                                                                 # needles of glass, no two alike, the longest in front
            x=5.35-.235*i; big=(1.9 if i in (1,4,8) else 1.)*(1.25 if i<9 else .8); l=(.55+.75*abs(math.sin(i*2.7+s)))*big; y=s*float(np.interp(x,[-.4,1.6,4.9,5.5],[1.80,1.36,.62,.34])); tooth(M,X((x,y,-.56)),X.d((-.22+.2*math.sin(i*1.9),s*(.16+.2*math.sin(i)),-1)),l*X.k,(.10+.035*(big>1.5))*X.k,th,rt,X.d((-.34,0,0)),.08)
            x=6.3-.25*i; l=(.5+.7*abs(math.sin(i*2.1+s*2)))*(1.8 if i in (0,3,7) else 1.)*(1.15 if i<9 else .75); y=s*float(np.interp(x,[0,3.4,6.0,6.5],[1.62,1.18,.52,.25])); tooth(M,J((x,y,-.02)),J.d((-.12+.2*math.sin(i*2.3),s*(.18+.2*math.sin(i*1.3)),1)),l*X.k,(.10+.03*(i in (0,3,7)))*X.k,th,rt,J.d((-.34,0,0)),.08)
        for i in range(7): x=4.2-.62*i; tooth(M,X((x,s*.28,-.50)),X.d((-.45,0,-1)),(.75+.35*(i%2))*X.k,.10*X.k,th,rt,X.d((-.2,0,0)),.09)      # a third row on the palate
        eye(M,X((2.75,s*1.16,.62)),X.d((.36,s*1,.10)),X.d((1,-s*.22,-.06)),.40*X.k,hx('#b9a8ff'),gaze,SK[2],INK,.80,1.25,'round')
    slime=lambda p,u,h,n:(np.tile(hx('#a9b0b8'),(len(p),1)),np.zeros(len(p)))
    for s in (1,-1): sinews(M,[X((x,s*float(np.interp(x,[-.4,1.6,4.9],[1.7,1.3,.6])),-.70)) for x in (0.,1.2,2.4,3.6,4.8)],[J((x,s*float(np.interp(x,[0,3.4,6.0],[1.55,1.12,.5])),.05)) for x in (1.0,2.2,3.4,4.6,5.8)],[(u,v,r_*X.k,sg,k_) for u,v,r_,sg,k_ in ((.06,.10,.045,.10,0),(.17,.14,.02,.2,2),(.30,.36,.035,.12,1),(.44,.40,.016,.2,0),(.58,.66,.03,.13,0),(.74,.70,.04,.1,1),(.90,.92,.02,.16,0))],slime,bury=.05)
    # a second pair of jaws, deep in the throat, thrown forward when the first have closed (a moray's)
    T2=Xf(X((.75,0,-1.05)),X.R@rot(0,-gape*.42),X.k); limb(M,[(*T2((-1.,0,0)),.62*X.k),(*T2((.2,0,.02)),.55*X.k),(*T2((1.2,0,0)),.50*X.k),(*T2((1.9,0,0)),.40*X.k)],lambda p,u,h,n:(tone(FIN,.62-.22*(tri(u*7)>.7)),np.zeros(len(p))),12,9,.09)
    for q in (1,-1):
        limb(M,[(*T2((1.5,0,q*.20)),.42*X.k),(*T2((2.3,0,q*.46)),.36*X.k),(*T2((3.05,0,q*.50)),.24*X.k),(*T2((3.4,0,q*.22)),.03)],lambda p,u,h,n:(tone(MASK,.55+.35*u),np.zeros(len(p))),9,8,.08)
        for s in (1,-1):
            for x,l in ((2.1,.40),(2.55,.55),(2.98,.42)): tooth(M,T2((x,s*.20,q*.30)),T2.d(V(-.15,s*.12,-q)),l*X.k,.10*X.k,th,rt,cell=.07)
    for s in (1,-1):                                                                          # feelers from the corners of the jaw, soft and long
        fl=[X((-1.0,s*1.95,-1.25)),X((-.4,s*3.0,-2.6)),X((-1.0,s*3.6,-5.2)),X((-2.4,s*3.5,-7.8)),X((-2.0,s*3.0,-10.2)),X((-.6,s*3.2,-12.0))]; limb(M,[(*q,r_*X.k) for q,r_ in zip(fl,(.24,.15,.12,.09,.06,.01))],lambda p,u,h,n:(tone(SK,.10+.35*(u>.9)+.18*(tri(u*14)>.86)),np.zeros(len(p))),26,6,.12)
def crook(M,b,d,o,L,r,lean=0.):
    """a long crooked limb: up from the back, bent at a knuckle, three claws hanging"""
    d,o=unit(d),unit(o); sd=np.cross(d,o); e=b+d*L*.40+o*L*.10; w=e+unit(d*.62-o*.55+sd*lean)*L*.38; m=lambda a,c,k:a*(1-k)+c*k; P_=lambda p,u,h,n:(tone(HORN,.10+.25*u+.10*(h<.3)),np.zeros(len(p)))
    limb(M,[(*(b-d*1.),r*1.35),(*m(b,e,.45),r*.88),(*m(b,e,.88),r*.70),(*e,r*1.02),(*m(e,w,.2),r*.62),(*m(e,w,.8),r*.46),(*w,r*.66)],P_,22,8,.15); tooth(M,e,unit(o+d*.2),L*.10,r*.42,HORN[3],HORN[1],cell=.12)
    for k in (-1,0,1): f=unit(d*.45-o*.75+sd*(lean+k*.42)); q=w+f*L*(.17+.03*k); limb(M,[(*w,r*.50),(*m(w,q,.5),r*.36),(*q,r*.44),(*(q+unit(f*.4-o*.9)*L*.10),r*.24),(*(q+unit(-o-d*.25)*L*.21),.02)],P_,13,6,.12)
    A_=np.array([b,m(b,e,.45),m(b,e,.88),e,m(e,w,.35),m(e,w,.90)]); u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(A_,axis=0),axis=1))]; return np.stack([np.interp(np.linspace(0,u[-1],20),u,A_[:,k]) for k in range(3)],1)
def paddle(M,T,s0,side,spread=1.,L=15.):
    """a bracing fin: shoulder of muscle, three thick fingers, skin between"""
    P,t,N,S,r=T.at(s0); S=S*side; b=P+S*r*.95-N*r*.25; dirs=[unit(S*1.0+N*.45*spread-t*.42),unit(S*.95-N*.10+t*.28),unit(S*.72-N*.55*spread+t*.85)]; fs=[]
    for k,(d,l,q) in enumerate(zip(dirs,(1.0,.92,.70),(1.25,1.0,.85))): c=ray(b+t*(k-1)*1.1,d,-t if k<2 else t,L*l,q,.35); limb(M,c,lambda p,u,h,n:(tone(SK,.12+.30*(h>.5)+.12*(tri(u*7)>.75)+.55*ss(.80,.97,u)),np.zeros(len(p))),16,9,.13); fs.append(curve(c,24)[:,:3])
    for k in range(2): web(M,fs[k][:22],fs[k+1][:22],finpaint(k),20,14,.26,side*1.0,.13,torn=lambda p,u,v,k=k:(u>.58+.26*np.sin(v*8+k*2+side)*np.sin(v*19+k)+.09*np.sin(v*43))|((wob(p,.8,k*2.1)>.74)&(u>.22)&(np.abs(v-.5)<.40)))
    C=Clay((-3.6,-2.6,-2.6),(3.6,3.4,2.6),.18); C.ball((0,-.2,0),(2.6,1.5,1.7),.5); C.cone((-1.6,.2,.6),(.4,2.0,.1),.85,.7,.4); C.cone((1.5,.2,-.2),(.4,2.0,0),.85,.6,.4); B=np.stack([t,S,N],1); put(M,C,520,Xf(b-S*.5,B,1.),lambda q,n,sh:(tone(SK,.40-.18*(tri(q[:,0]*.7+.4*q[:,1])>.72)-.1*n[:,2])*(1-.7*sh)[:,None],np.zeros(len(q))),.13)
def ribbon(M,T,L=38.):
    """tail: no fluke. The body runs out into one long torn ribbon, an oarfish's, trailing where she has been"""
    P,t,N,S,r=T.at(T.L-1.); n=22; u=np.linspace(0,1,n); c=np.array([P+t*L*k+S*(2.6*math.sin(k*7.))*k+N*(2.2*math.sin(k*5.2+.6))*k for k in u]); limb(M,[(*q,max(.02,r*(1-k)**1.3)) for q,k in zip(c,u)],lambda p,u,h,n:(tone(SK,.12+.30*u),np.zeros(len(p))),30,7,.13)
    for sd,H in ((1,7.0),(-1,4.6)):
        ry=[]
        for i,k in enumerate(np.linspace(0,.97,13)): q=c[0]*0+np.array([np.interp(k,u,c[:,a]) for a in range(3)]); h=H*(1-k)**.55*(1+.25*math.sin(i*2.3))*(.6 if i%6==4 else 1); e=ray(q,N*sd*.8+t*.95,t,h,.11,.30); limb(M,e,lambda p,u,h,n:(tone(FIN,.10+.30*u),np.zeros(len(p))),7,5,.14); ry.append(curve(e,14)[:,:3])
        for i in range(12): web(M,ry[i][:13],ry[i+1][:13],finpaint(i),11,7,.14,.2*(-1)**i,.13,torn=lambda p,u,v,i=i:(u>.86+.22*math.sin(i*1.9)+.12*np.sin(v*9+i*2)+.06*np.sin(v*31))|((wob(p,1.1,i*1.1)>.80)&(u>.25)))
def build(M,ctl,gaze,head_dir=None,gape=26,HS=1.75,pads=1.,rows=241):
    T=Trunk(ctl,rows,28,R,sec); T.draw(M,hide(T),.13); P,t,N,S,r=T.at(0); f=unit(-t if head_dir is None else V(*head_dir)); up=unit(N-f*(N@f)); X=Xf(P+f*4.2-up*.1,np.stack([f,np.cross(up,f),up],1),HS,(.94,1.04,1.08)); head(M,X,gape,gaze)
    # one long low fin from the nape to the ragged sail, as on a moray: it ripples, it is torn, it has no thorns
    ry=[]
    for i,s in enumerate(np.arange(-1.5,90,1.9)):
        q=max(s,0); P,t,N,S,r=T.at(q); P=P-t*(q-s) if s<0 else P; L=np.interp(s,[-1.5,4,14,40,88],[.9,2.6,4.2,3.6,4.0])*(1+.16*math.sin(i*1.7))*(.55 if i%9==6 else 1.); d=unit(N+t*.62+S*.20*math.sin(i*.62)); c=ray(P+N*r*.92,d,t,L,.13,.35); limb(M,c,lambda p,u,h,n:(tone(FIN,.10+.30*u),np.zeros(len(p))),8,5,.14); ry.append(curve(c,16)[:,:3])
    for i in range(len(ry)-1): web(M,ry[i][:15],ry[i+1][:15],lambda p,u,v,uu:(tone(FIN,.10+.42*uu+.08*wob(p,.6)-.10*(tri(v*2)>.86)),np.zeros(len(p))),9,5,.14,.15*(-1)**i,.13,torn=lambda p,u,v,i=i:(u>.80+.22*math.sin(i*1.3)+.10*np.sin(v*9+i*2)+.05*np.sin(v*27))|((wob(p,1.2,i*1.1)>.86)&(u>.3)))
    arm={1:[],-1:[]}
    for i,s in enumerate((7.5,11.5,16,21,26.5,33,40,49,60,72,86,100)):
        P,t,N,S,r=T.at(s); L=(25,22,28,24,21,24,18,17,15,13,10,8)[i]
        for sd in (1,-1): L_=L*(1+.18*math.sin(i*3.1+sd)); o=unit(N+S*sd*(.85+.3*math.sin(i*2.2+sd))); arm[sd]+=[crook(M,T.skin(s,sd*.62)-o*.5,o*.86+t*(.42+.25*math.sin(i*1.7+sd*2)),-t*.55+N*.75,L_,.85*(L_/22)**.6,.35*math.sin(i*2.7+sd))]
    def sail(k):                                                                            # between the arms: skin like a storm sail, dark, ribbed, with the light behind it
        def f(p,u,v,uu):                                                                     # thin skin with the storm behind it: it lets the light through, the veins and the roots do not
            w=wob(p,.45,k); w2=wob(p,1.3,2); t=.30+.70*ss(.05,.85,uu)+.14*w+.08*w2; vb=np.abs(np.sin((v-.5)*(9-4*uu)*2.2+.5*w)); t*=1-.62*np.exp(-(vb/.12)**2); t*=1-.40*np.exp(-(np.abs(np.sin(uu*7+1.3*w+v*2))/.07)**2)*(w2>-.3); t*=1-.55*np.exp(-((np.minimum(v,1-v))/.035)**2); t=np.where(u>.975,.25,t); return V(.074,.080,.112)*np.clip(t,.12,1.3)[:,None],np.full(len(p),.3)
        return f
    for sd in (1,-1):
        for i in range(len(arm[sd])-1): web(M,arm[sd][i],arm[sd][i+1],sail(i),26,15,.40,sd*1.3,.15,torn=lambda p,u,v,i=i:(u>.93+.13*math.sin(i*2.1+sd)+.10*np.sin(v*11+i*2)*np.sin(v*27)+.05*np.sin(v*53))|((wob(p,.42,i*1.3+sd)>1.02)&(u>.30))|((np.abs(v-.5-.2*np.sin(i*1.9)-.03*np.sin(u*17))<.018+.09*np.maximum(u-.55,0))&(u>.50)&(i%3!=1)))
    fr=[]                                                                                 # a ragged sail along the hind body, half of it torn off
    for i,s in enumerate(np.arange(84,152,3.4)):
        P,t,N,S,r=T.at(s); L=(8.5+2.5*math.sin(i*1.9))*(.45 if i%5==3 else 1)*np.interp(s,[84,98,152],[.5,1,.45]); U=V(0,0,1)-t*t[2]; U=unit(U+N*1e-3) if np.linalg.norm(U)>.25 else N; c=ray(P+U*r*.85,U*.9+t*.55+np.cross(t,U)*.12*math.sin(i*2.7),t,L,.42,.45); limb(M,c,rodpaint,12,7,.14); fr.append(curve(c,20)[:,:3])
    for i in range(len(fr)-1): web(M,fr[i][:18],fr[i+1][:18],finpaint(i),16,8,.30,.2*(-1)**i,.13,torn=lambda p,u,v,i=i:(u>.62+.30*math.sin(i*1.7)+.16*np.sin(v*9+i*2)*np.sin(v*23)+.06*np.sin(v*41))|((wob(p,1.1,i*1.1)>.72)&(u>.2)))
    rw=np.random.default_rng(12)
    for i in range(70):                                                                     # weed and old rope hanging from the arch
        s=rw.uniform(60,140); P,t,N,S,r=T.at(s); U=V(0,0,1)-t*t[2]; U=unit(U+N*1e-3); Sd=np.cross(t,U); a=rw.uniform(1.3,2.6)*rw.choice([-1,1]); b=P+(U*math.cos(a)+Sd*math.sin(a))*r*.95; L=rw.uniform(2,7); w=rw.uniform(.06,.16); limb(M,[(*b,w),(*(b+V(rw.normal()*.3,rw.normal()*.3,-L*.5)),w*.8),(*(b+V(rw.normal()*.5,rw.normal()*.5,-L)),.02)],lambda p,u,h,n:(tone(SK,.05+.12*u),np.zeros(len(p))),6,4,.2)
    ribbon(M,T); return T,X
HUNT=[(16,-1,33),(11,-.6,36.6),(4,0,37.5),(-4,.4,33.5),(-9.5,1,25.5),(-10.5,1.5,16),(-6.5,2,7),(-3.5,3,-3),(3,14,-9),(13,26,-7),(22,33,2),(30,35,6.6),(38,33,3),(44,28,-5),(51,22,-9),(58,17,-4),(61,15,6),(60,15,15)]
GRIP=[(4,-9,22),(-1,-8.5,26),(-8,-6,27),(-14,-3.5,22.5),(-14.5,-1.2,15.5)]+[(-9.5+12*a/6.283,-7.3*math.sin(a),1.2+7.9*math.cos(a)) for a in np.linspace(0,9.1,15)]+[(13,4,-8),(21,9,-7),(29,9,-1),(34,7,8),(35,5,17)]
SWIM=[(70,0,4),(60,-1,4.4),(46,2,1.6),(28,10,-3),(8,11,-5),(-11,2,-1),(-28,-9,4),(-45,-10,5),(-61,0,1),(-74,9,-.5),(-84,11,1)]
if __name__=='__main__':
    import time; t0=time.time(); what=sys.argv[1]; k=float(sys.argv[2]); out=sys.argv[3] if len(sys.argv)>3 else what
    lo,hi='#cfd0dc','#5f6a93'
    if what in('hero','face'):
        E,T_=((66,-92,8),(18.5,4,18.5)) if what=='hero' else ((38,-35,27),(20.3,-1.5,31.5)); ln=30.5 if what=='hero' else 45
        heaven(lo,hi,(48,38),3.6,(1,.95,.9),.95,'#a9aecb'); M=Mesh(); T,X=build(M,HUNT,(30,-14,6),(1,-.18,-.42),33); print('triangles',M.tris,T.L,M.build('lotan'))
        if what=='hero': sea('#151b34 #232d4e #35456a #51688a #e6ebef',lo,E,T_,.9,foam=[(-4.5,2.5,5.6,4.8),(20.6,32,4.6,4.4),(40.4,31.4,4.6,4.4),(59.5,16,3.0,2.8),(27,-18,11,3.2)]); ship((27,-18,.2),196)
        view(f'/tmp/m/lotan_{out}.png',E,T_,ln,(1500*k,1000*k),24)
    elif what=='grip':
        E,T_=(30,-82,17),(6.5,-1,13); heaven(lo,hi,(48,38),3.6,(1,.95,.9),.95,'#a9aecb'); M=Mesh(); T,X=build(M,GRIP,(3,-5,3),(.72,-.38,-.58),30,pads=.9); print('triangles',M.tris,T.L,M.build('lotan')); sea('#151b34 #232d4e #35456a #51688a #e6ebef',lo,E,T_,.9,foam=[(1,-1,15,10.5),(30.5,8.5,4,4)]); ship((1,0,1.2),180,heel=-9,masts=(0,)); view(f'/tmp/m/lotan_{out}.png',E,T_,38,(1500*k,1000*k),24)
    else:
        E,T_=((0,-190,50),(-1,0,1)); heaven('#e3e4e6','#c4c9d6',(42,30),3.4,amb=1.0); M=Mesh(); T,X=build(M,SWIM,(80,-60,0),(1,-.05,.05),14,pads=1.); print('triangles',M.tris,M.build('lotan')); ship((52,-34,-4),180); view(f'/tmp/m/lotan_{out}.png',E,T_,38,(1500*k,760*k),24)
    print(round(time.time()-t0))
