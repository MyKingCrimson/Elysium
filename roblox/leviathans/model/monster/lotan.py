"""Lotan, the Thunder's Coil. She hunts by rearing over a ship, striking down and winding round it: a python's thick neck behind a
hammer of a skull, deep chest and two paddles to brace her when she stands, a lightning sail that charges before she strikes."""
from lk import *
SK=ramp('#0f0e1c #1f1d38 #353457 #55587e #8288a3 #b9bcc6 #e6e3dd'); MASK=ramp('#1a1626 #3f3a4c #847d80 #b9b0a4 #ddd3bf #f0e8d6 #fdfaf0'); INK=hx('#0d0b18'); FIN=ramp('#17142b #332b57 #5b4a86 #8f7aa8 #cdb9c6'); BOLT=hx('#c9d4ff'); BRASS=hx('#a98452'); HORN=ramp('#14121f #2a2636 #57505c #a0958c #e4d8c2')
LEN=160
def R(s): return np.interp(s,[0,3,8,15,22,32,50,80,110,135,150,160],[2.1,2.35,3.1,4.6,4.3,3.6,4.1,4.0,3.3,2.5,1.75,1.25])
def sec(a,s):
    c,n=np.cos(a),np.sin(a); w=1+.22*np.exp(-((s-15)/6)**2)-.10*ss(110,150,s); ab=np.abs(np.where(a>np.pi,2*np.pi-a,a))
    m=1+.15*np.exp(-(ab/.24)**2)+.055*np.exp(-((ab-.85)/.28)**2)+.05*np.exp(-((ab-1.75)/.22)**2)-.06*np.exp(-((ab-1.35)/.13)**2)-.05*np.exp(-((ab-.45)/.12)**2)
    m*=1+.018*np.sin(s*2.1+ab*2.2)                                   # muscle blocks under the hide
    be=ss(2.12,2.32,ab); saw=(s/2.0)%1; m=m*(1-be*.10*(saw))+be*.04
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
        saw=(s/2.0)%1; bt=.86-.34*saw-.10*ss(2.2,2.45,ab)*0-.22*ss(2.5,2.2,ab)+.04*w2; bc=tone(MASK,bt*.80); bc[saw<.09]=INK*1.4; col=np.where(belly[:,None],bc,col); col[(np.abs(ab-2.2)<.035)]=INK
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
    """skull in its own space: X forward, about 7 long"""
    C=Clay((-2.6,-2.3,-1.7),(6.6,2.3,2.4),.10); C.ball((-.2,0,.15),(1.9,1.55,1.25),.5); C.cone((.6,0,.30),(4.9,0,-.02),1.22,.62,.4,sq=(1,.95,.86)); C.cone((4.7,0,.05),(5.7,0,-.10),.58,.40,.3); C.cone((5.5,0,-.05),(5.95,0,-1.15),.40,.05,.2)
    C.cone((1.0,0,1.25),(4.9,0,.58),.30,.16,.25)                                              # keel of the nose
    for s in (1,-1):
        C.cone((-1.2,s*1.42,1.02),(2.9,s*.80,.88),.42,.20,.18); C.ball((-.5,s*1.38,-.35),(1.35,.62,.95),.35); C.cone((.3,s*1.45,-.25),(4.6,s*.62,-.38),.36,.20,.22); C.ball((1.75,s*1.28,.42),(.80,.42,.36),.15,cut=True); C.ball((4.95,s*.50,.30),(.26,.12,.12),.08,cut=True); C.cone((2.6,s*.98,.30),(4.3,s*.62,.16),.10,.05,.15,cut=True)
        for i in range(4): C.cone((-1.6+.5*i,s*1.9,-.9),(-1.35+.5*i,s*1.62,.30),.05,.02,.08,cut=True)
    C.F=np.maximum(C.F,-(C.X[...,2]+.62+.10*np.sin(C.X[...,0]*2.4)+.7*ss(5.0,5.4,C.X[...,0]))*np.where(C.X[...,0]>-.6,1,.0)-np.where(C.X[...,0]>-.6,0,9)).astype('f')
    def skull(q,n,sh):
        x,y,z=q.T; a=np.abs(y); w=wob(q,1.5); w2=wob(q,3.6,2); t=.80+.07*w+.05*w2-.12*(z<-.05)-.16*(np.abs(z-.02-.12*np.sin(x*2))<.05)*(x>2)*(x<5); t[(np.hypot(x-5.0,(z-.28)*1.6)<.22)&(a>.3)]=.05; t-=.5*ss(-.5,-1.5,x+.4*w); crown=(a<.20+.20*tri(x/1.3))&(z>.4)&(x<4.3); t[crown]-=.42
        st=(np.abs(z-.42-.30*(1.6-x))<.17*np.clip((x+1.6)/2.6,0,1)+.04)&(x<1.5)&(a>.7); t[st]=.12; tear=(np.abs(z-.18+.10*(x-2))<.10*np.clip(1-(x-2)/2.4,0,1))&(x>2)&(a>.5); t[tear]=.12; soc=np.hypot((x-1.75)/1.05,(z-.42)/.55)<1; t[soc&(a>.7)]=.05
        cr=(np.abs(np.sin(x*2.7+3*z+2.2*w))<.045)&(x<4.6); t[cr]-=.16; c=tone(MASK,t); un=n[:,2]<-.6; c[un&(z<-.4)]=hx('#4a2f3a'); return c*(1-.72*sh**1.1)[:,None],np.zeros(len(q))
    put(M,C,3200,X,skull,.10)
    J=X.then((-.5,0,-.55),rot(0,-gape),1.)                                                    # jaw turns on its hinge
    D=Clay((-1.4,-2.0,-1.5),(6.4,2.0,1.1),.10)
    for s in (1,-1): D.cone((0,s*1.18,-.10),(2.6,s*1.02,-.42),.52,.46,.3); D.cone((2.6,s*1.02,-.42),(5.3,s*.32,-.30),.46,.36,.3); D.cone((-.3,s*1.2,.1),(-1.0,s*1.1,-.15),.42,.18,.2)
    D.ball((2.4,0,-.62),(2.7,.95,.30),.35); D.cone((5.3,0,-.38),(5.75,0,-.02),.36,.12,.2); D.cone((4.9,0,-.6),(4.3,0,-1.35),.34,.05,.25); D.cone((3.4,0,-.7),(2.8,0,-1.2),.28,.05,.25)
    def jaw(q,n,sh):
        x,y,z=q.T; w=wob(q,1.5); inn=(n[:,2]>.45)&(np.abs(y)<np.interp(x,[0,2.6,5.3],[1.0,.85,.25])); t=.62+.07*w-.40*ss(.8,-.8,x)-.22*(z<-.55); st=(tri(x/.95+.8*z)>.72)&(z<-.25)&(x<4.6); t[st]-=.22; c=tone(MASK,t); c[inn]=hx('#4a2f3a')*(.8+.2*w[inn])[:,None]; return c*(1-.72*sh**1.1)[:,None],np.zeros(len(q))
    put(M,D,1900,J,jaw,.10); th=hx('#efe6cf'); rt=hx('#8a7258')
    for s in (1,-1):
        for x,L,r in ((5.0,1.25,.20),(4.35,.75,.16),(3.75,1.75,.27),(3.1,.65,.15),(2.55,1.0,.19),(2.0,.55,.14),(1.45,.8,.16),(.95,.5,.13)): y=s*np.interp(x,[.5,2.6,5.0],[1.38,.98,.42]); tooth(M,X((x,y,-.55)),X.d((-.14,s*.10,-1)),L*X.k,r*X.k,th,rt,X.d((-.22,0,0)),.08)
        for x,L,r in ((5.05,1.15,.19),(4.4,.6,.14),(3.85,.9,.17),(3.2,1.35,.23),(2.6,.55,.14),(2.0,.8,.16),(1.4,.5,.13)): y=s*np.interp(x,[0,2.6,5.3],[1.18,.98,.36]); tooth(M,J((x,y,-.15)),J.d((-.10,s*.16,1)),L*X.k,r*X.k,th,rt,J.d((-.2,0,0)),.08)
        for i in range(22):
            x=.4+.235*i; k_=.55+1.1*abs(math.sin(i*2.7+s)); y=s*(np.interp(x,[.5,2.6,5.0,5.7],[1.50,1.10,.52,.30])); tooth(M,X((x,y,-.50)),X.d((-.10+.25*math.sin(i*1.9),s*(.35+.3*math.sin(i)),-1)),1.25*k_*X.k,.11*X.k,th,rt,X.d((-.30,0,0)),.08)
            if x<5.3: y=s*np.interp(x,[0,2.6,5.3],[1.30,1.10,.44]); tooth(M,J((x,y,-.12)),J.d((.05+.25*math.sin(i*2.3),s*(.40+.3*math.sin(i*1.3)),1)),1.25*k_*X.k,.11*X.k,th,rt,J.d((-.30,0,0)),.08)
        eye(M,X((1.62,s*1.13,.42)),X.d((.30,s*1,.12)),X.d((1,-s*.25,-.10)),.50*X.k,hx('#b9a8ff'),gaze,MASK[1],INK,.62,1.6)
        scl=lambda u,v,p:(tone(MASK,np.where(u>.55+.2*np.abs(v),.95,.42+.2*u)),np.zeros(len(u)))
        for i,(x,y,z,l) in enumerate(((2.5,.80,1.04,.95),(1.75,.92,1.20,1.15),(.9,1.08,1.34,1.3),(0,1.25,1.42,1.45),(-.9,1.40,1.40,1.6))): plate(M,X((x,s*y,z-.12)),X.d((-1,s*.14,.20+.05*i)),X.d((.1,s*.45,1)),l*X.k,.62*l*X.k,.20*X.k,scl,cell=.09)
        for i,(x,z,l) in enumerate(((1.5,-.30,.8),(.7,-.34,1.0),(-.2,-.35,1.25),(-1.1,-.2,1.5))): plate(M,X((x,s*np.interp(x,[-1,1.5],[1.82,1.42]),z)),X.d((-1,s*.34,-.18)),X.d((.1,s,.1)),l*X.k,.55*l*X.k,.18*X.k,scl,cell=.09)
        # loose gill skin behind the skull, as on a frilled eel
        gs=[]
        for i,(z,dz,L) in enumerate(((.95,.30,3.0),(.35,.02,3.7),(-.35,-.30,3.9),(-1.0,-.62,3.5),(-1.45,-1.05,2.7))): c=ray(X((-.9-.12*i,s*(1.25+.42*math.sin(math.pi*(i+.6)/5.2)),z)),X.d(unit(V(-.75,s*.95,dz))),X.d(V(0,s,0)),L*1.12*X.k,.15*X.k,.45); limb(M,c,lambda p,u,h,n:(tone(FIN,.15+.4*u),np.zeros(len(p))),12,6,.12); gs.append(curve(c,22)[:,:3])
        for i in range(4): web(M,gs[i][:21],gs[i+1][:21],lambda p,u,v,uu,i=i:(tone(FIN,.20+.50*uu-.22*(tri(v*4+.4*wob(p,.9))>.78)+.30*(u>.9)),np.zeros(len(p))),10,7,.30,s*.75*X.k,.12,torn=lambda p,u,v,i=i:(u>.66+.22*np.sin(v*9+i*2.3)*np.sin(v*21+i)+.10*np.sin(v*47))|((wob(p,1.1,i*1.7)>.72)&(u>.25)&(np.abs(v-.5)<.42)))
    slime=lambda p,u,h,n:(np.tile(hx('#a9b0b8'),(len(p),1)),np.zeros(len(p)))
    for s in (1,-1): strands(M,np.array([X((x,s*np.interp(x,[.5,2.6,5.0],[1.30,.98,.45]),-.75)) for x in (.6,1.6,2.6,3.6,4.6)]),np.array([J((x,s*np.interp(x,[0,2.6,5.3],[1.1,.95,.36]),.05)) for x in (.4,1.4,2.4,3.4,4.4)]),9,.045*X.k,.10,7+s,slime)
    # a second pair of jaws, deep in the throat, thrown forward when the first have closed (a moray's)
    T2=Xf(X((.75,0,-1.05)),X.R@rot(0,-gape*.42),X.k); limb(M,[(*T2((-1.,0,0)),.62*X.k),(*T2((.2,0,.02)),.55*X.k),(*T2((1.2,0,0)),.50*X.k),(*T2((1.9,0,0)),.40*X.k)],lambda p,u,h,n:(tone(FIN,.62-.22*(tri(u*7)>.7)),np.zeros(len(p))),12,9,.09)
    for q in (1,-1):
        limb(M,[(*T2((1.5,0,q*.20)),.42*X.k),(*T2((2.3,0,q*.46)),.36*X.k),(*T2((3.05,0,q*.50)),.24*X.k),(*T2((3.4,0,q*.22)),.03)],lambda p,u,h,n:(tone(MASK,.55+.35*u),np.zeros(len(p))),9,8,.08)
        for s in (1,-1):
            for x,l in ((2.1,.40),(2.55,.55),(2.98,.42)): tooth(M,T2((x,s*.20,q*.30)),T2.d(V(-.15,s*.12,-q)),l*X.k,.10*X.k,th,rt,cell=.07)
    # crest: one webbed fin swept back into hooked points, as the goddess wears it
    pts=[]
    for a,L,rr in ((0,8.6,.52),(34,7.6,.46),(-34,7.6,.46),(66,6.3,.42),(-66,6.3,.42),(98,4.6,.36),(-98,4.6,.36)):
        A=math.radians(a); o=V(0,math.sin(A),math.cos(A)); b=V(-1.2+.4*abs(math.sin(A)),1.25*math.sin(A),.35+.85*math.cos(A)); d=unit(V(-1,0,0)*.86+o*(.62 if abs(a)<90 else .5)); r_=ray(X(b),X.d(d),X.d(o),L*X.k,rr*X.k,.55); limb(M,r_,rodpaint,15,8,.14); pts.append((a,curve(r_,24)[:,:3]))
    pts.sort(key=lambda q:q[0])
    for (a,A),(b,B) in zip(pts[:-1],pts[1:]): web(M,A[:20],B[:20],finpaint(a),14,9,.38,-.5,.14,torn=lambda p,u,v,a=a:(u>.62+.30*np.sin(v*9+a)*np.sin(v*23+a*2))|((wob(p,1.6,a*.1)>.80)&(u>.3)))
    for s in (1,-1):
        fl=[X((4.7,s*.42,-.05)),X((6.6,s*1.6,.2)),X((8.6,s*3.2,-1.6)),X((9.0,s*4.6,-4.6)),X((7.4,s*5.4,-7.6)),X((6.6,s*5.0,-10.2))]; limb(M,[(*q,r*X.k) for q,r in zip(fl,(.24,.13,.11,.09,.06,.01))],lambda p,u,h,n:(tone(HORN,.12+.7*(u>.9)+.25*(tri(u*14)>.86)),np.zeros(len(p))),26,6,.12)
def crook(M,b,d,o,L,r,lean=0.):
    """a long crooked limb: up from the back, bent at a knuckle, three claws hanging"""
    d,o=unit(d),unit(o); sd=np.cross(d,o); e=b+d*L*.40+o*L*.10; w=e+unit(d*.62-o*.55+sd*lean)*L*.38; m=lambda a,c,k:a*(1-k)+c*k; P_=lambda p,u,h,n:(tone(HORN,.10+.25*u+.10*(h<.3)),np.zeros(len(p)))
    limb(M,[(*(b-d*1.),r*1.35),(*m(b,e,.45),r*.88),(*m(b,e,.88),r*.70),(*e,r*1.02),(*m(e,w,.2),r*.62),(*m(e,w,.8),r*.46),(*w,r*.66)],P_,22,8,.15); tooth(M,e,unit(o+d*.2),L*.10,r*.42,HORN[3],HORN[1],cell=.12)
    for k in (-1,0,1): f=unit(d*.45-o*.75+sd*(lean+k*.42)); q=w+f*L*(.17+.03*k); limb(M,[(*w,r*.50),(*m(w,q,.5),r*.36),(*q,r*.44),(*(q+unit(f*.4-o*.9)*L*.10),r*.24),(*(q+unit(-o-d*.25)*L*.21),.02)],P_,13,6,.12)
def paddle(M,T,s0,side,spread=1.,L=15.):
    """a bracing fin: shoulder of muscle, three thick fingers, skin between"""
    P,t,N,S,r=T.at(s0); S=S*side; b=P+S*r*.95-N*r*.25; dirs=[unit(S*1.0+N*.45*spread-t*.42),unit(S*.95-N*.10+t*.28),unit(S*.72-N*.55*spread+t*.85)]; fs=[]
    for k,(d,l,q) in enumerate(zip(dirs,(1.0,.92,.70),(1.25,1.0,.85))): c=ray(b+t*(k-1)*1.1,d,-t if k<2 else t,L*l,q,.35); limb(M,c,lambda p,u,h,n:(tone(SK,.12+.30*(h>.5)+.12*(tri(u*7)>.75)+.55*ss(.80,.97,u)),np.zeros(len(p))),16,9,.13); fs.append(curve(c,24)[:,:3])
    for k in range(2): web(M,fs[k][:22],fs[k+1][:22],finpaint(k),20,14,.26,side*1.0,.13,torn=lambda p,u,v,k=k:(u>.58+.26*np.sin(v*8+k*2+side)*np.sin(v*19+k)+.09*np.sin(v*43))|((wob(p,.8,k*2.1)>.74)&(u>.22)&(np.abs(v-.5)<.40)))
    C=Clay((-3.6,-2.6,-2.6),(3.6,3.4,2.6),.18); C.ball((0,-.2,0),(2.6,1.5,1.7),.5); C.cone((-1.6,.2,.6),(.4,2.0,.1),.85,.7,.4); C.cone((1.5,.2,-.2),(.4,2.0,0),.85,.6,.4); B=np.stack([t,S,N],1); put(M,C,520,Xf(b-S*.5,B,1.),lambda q,n,sh:(tone(SK,.40-.18*(tri(q[:,0]*.7+.4*q[:,1])>.72)-.1*n[:,2])*(1-.7*sh)[:,None],np.zeros(len(q))),.13)
def fluke(M,T):
    """tail: two swept blades that take and give the lightning"""
    P,t,N,S,r=T.at(T.L-3.5); rs=[]
    for a,l in ((78,8),(50,13),(26,9),(-26,9),(-50,13),(-78,8)):
        A=math.radians(a); d=t*math.cos(A)+N*math.sin(A); c=ray(P+t*.4,d,t,l,.55,.45); limb(M,c,rodpaint,13,7,.14); rs.append(curve(c,20)[:,:3])
    for i in range(5): web(M,rs[i][:18],rs[i+1][:18],finpaint(i),10,6,.42 if i==2 else .22,.0,.14)
def build(M,ctl,gaze,head_dir=None,gape=26,HS=1.75,pads=1.,rows=241):
    T=Trunk(ctl,rows,28,R,sec); T.draw(M,hide(T),.13); P,t,N,S,r=T.at(0); f=unit(-t if head_dir is None else V(*head_dir)); up=unit(N-f*(N@f)); X=Xf(P+f*1.6,np.stack([f,np.cross(up,f),up],1),HS,(1.28,.95,.90)); head(M,X,gape,gaze)
    for side in (1,-1): paddle(M,T,17,side,pads)
    # overlapping back plates, two-toned
    edge=lambda u,v,p:(tone(SK,np.where(u>.60+.22*np.abs(v),.80,.10+.10*u)),np.zeros(len(u)))
    for i,s in enumerate(np.arange(4,142,2.1)):
        P,t,N,S,r=T.at(s); k=(1.25 if s<40 else 1.)*np.interp(s,[0,15,80,142],[1,1.2,1.,.45])
        for a in ((0,) if i%2 else (.52,-.52)): o=N*math.cos(a)+S*math.sin(a); plate(M,T.skin(s,a)-o*.10,t*1.0+o*.34,o,3.1*k,2.5*k,.36*k,edge,cell=.14)
    for i,s in enumerate((7.5,11.5,16,21,26.5,33,40,49,60,72,86,100)):
        P,t,N,S,r=T.at(s); L=(25,22,28,24,21,24,18,17,15,13,10,8)[i]
        for sd in (1,-1): L_=L*(1+.18*math.sin(i*3.1+sd)); o=unit(N+S*sd*(.85+.3*math.sin(i*2.2+sd))); crook(M,T.skin(s,sd*.62)-o*.5,o*.86+t*(.42+.25*math.sin(i*1.7+sd*2)),-t*.55+N*.75,L_,.85*(L_/22)**.6,.35*math.sin(i*2.7+sd))
    fr=[]                                                                                 # a ragged sail along the hind body, half of it torn off
    for i,s in enumerate(np.arange(84,152,3.4)):
        P,t,N,S,r=T.at(s); L=(8.5+2.5*math.sin(i*1.9))*(.45 if i%5==3 else 1)*np.interp(s,[84,98,152],[.5,1,.45]); U=V(0,0,1)-t*t[2]; U=unit(U+N*1e-3) if np.linalg.norm(U)>.25 else N; c=ray(P+U*r*.85,U*.9+t*.55+np.cross(t,U)*.12*math.sin(i*2.7),t,L,.42,.45); limb(M,c,rodpaint,12,7,.14); fr.append(curve(c,20)[:,:3])
    for i in range(len(fr)-1): web(M,fr[i][:18],fr[i+1][:18],finpaint(i),16,8,.30,.2*(-1)**i,.13,torn=lambda p,u,v,i=i:(u>.62+.30*math.sin(i*1.7)+.16*np.sin(v*9+i*2)*np.sin(v*23)+.06*np.sin(v*41))|((wob(p,1.1,i*1.1)>.72)&(u>.2)))
    rw=np.random.default_rng(12)
    for i in range(70):                                                                     # weed and old rope hanging from the arch
        s=rw.uniform(60,140); P,t,N,S,r=T.at(s); U=V(0,0,1)-t*t[2]; U=unit(U+N*1e-3); Sd=np.cross(t,U); a=rw.uniform(1.3,2.6)*rw.choice([-1,1]); b=P+(U*math.cos(a)+Sd*math.sin(a))*r*.95; L=rw.uniform(2,7); w=rw.uniform(.06,.16); limb(M,[(*b,w),(*(b+V(rw.normal()*.3,rw.normal()*.3,-L*.5)),w*.8),(*(b+V(rw.normal()*.5,rw.normal()*.5,-L)),.02)],lambda p,u,h,n:(tone(SK,.05+.12*u),np.zeros(len(p))),6,4,.2)
    fluke(M,T); return T,X
HUNT=[(16,-1,33),(11,-.6,36.6),(4,0,37.5),(-4,.4,33.5),(-9.5,1,25.5),(-10.5,1.5,16),(-6.5,2,7),(-3.5,3,-3),(3,14,-9),(13,26,-7),(22,33,2),(30,35,6.6),(38,33,3),(44,28,-5),(51,22,-9),(58,17,-4),(61,15,6),(60,15,15)]
GRIP=[(4,-9,22),(-1,-8.5,26),(-8,-6,27),(-14,-3.5,22.5),(-14.5,-1.2,15.5)]+[(-9.5+12*a/6.283,-7.3*math.sin(a),1.2+7.9*math.cos(a)) for a in np.linspace(0,9.1,15)]+[(13,4,-8),(21,9,-7),(29,9,-1),(34,7,8),(35,5,17)]
SWIM=[(70,0,4),(60,-1,4.4),(46,2,1.6),(28,10,-3),(8,11,-5),(-11,2,-1),(-28,-9,4),(-45,-10,5),(-61,0,1),(-74,9,1),(-84,11,8)]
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
