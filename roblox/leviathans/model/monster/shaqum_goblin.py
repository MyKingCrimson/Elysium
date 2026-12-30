"""Shaqum, the White Silence. A bobbit worm of the northern ice: a hundred and more glassy rings, a fan of bristles on each side of every one, coming up
through the floe without a sound. Blind; five soft banded feelers grope ahead of her. The jaw is a goblin
shark's, thrown out of the skull on sinew, between two sickles that shut sideways like a trap."""
from lk import *
from lotan import ray
WH=ramp('#1f2a35 #475766 #7f909c #aebbc1 #d3dadb #eaebe6 #faf8f1'); EAR=ramp('#231c2c #4a3c50 #7d6876 #b29a9d #ddcbc3 #f3e9df'); INK=hx('#141a22'); LIT=hx('#a9ecf5'); HORN=ramp('#3a3f47 #747a7e #aeb0ab #d8d4c6 #f1ecdd'); BONE=ramp('#5f5a55 #98907f #c7bea6 #e6dfca #f8f4e6')
def R(s): return np.interp(s,[0,4,10,24,60,100,132,150],[6.35,6.5,6.6,6.5,6.0,5.0,3.0,.25])
RING=1.95
def sec(a,s):
    c,n=np.cos(a),np.sin(a); ab=np.minimum(a,2*np.pi-a); u=(s/RING)%1; puff=np.sin(np.pi*u)**.6; f=.93+.095*puff-.03*np.exp(-(ab/.16)**2)+.05*np.exp(-((ab-1.62)/.22)**2)*puff; return n*f*1.10,np.where(c<-.72,-.72+(c+.72)*.45,c)*f
def hide(p,x,n):
    """ice-pale, glassy, a seam between every two rings; bruise-dark along the back, one broken line of cold light low on the flank"""
    s,v=x.T; ab=np.minimum(v,1-v)*2*np.pi; w=wob(p,.28); w2=wob(p,.8,2); w3=wob(p,1.9,1); u=(s/RING)%1; k=np.floor(s/RING); R_=R(s); rk=np.abs(np.sin(k*12.9898)*43.758)%1
    t=.60+.10*ss(.3,1.5,ab)+.05*w2-.42*ss(1.15,.25,ab+.22*w)-.10*(rk>.62)*(ab<1.5); t+=.24*np.exp(-((u-.38)/.10)**2)*ss(1.4,.7,np.abs(ab-1.0)); t-=.12*(w2+.6*w3>.70); c=tone(WH,t)
    be=ab>2.15; c[be]=tone(EAR,.50+.12*w+.16*np.sin(np.pi*u[be])[...] if False else .50+.12*w)[be]; c[np.abs(ab-2.15)<.03]=WH[1]; sm=(u<.10)|(u>.93); c[sm]=tone(WH,.13+0*u)[sm]
    sc=(np.abs(ab-.95-.10*np.sin(s*.8)-.05*w)<.022)&(rk>.45); c[sc]=WH[5]; g=np.zeros(len(p)); d=np.abs(ab-1.98+.05*w); lit=(d<.055)&(u>.22)&(u<.80)&(rk>.58)&(s>9)&(np.sin(s*.21)+.4*w>-.25); c[lit]=LIT*.7; g[lit]=.45; return c,g
def bristles(M,T,s0=3.,s1=138.):
    """a foot on both sides of every ring: a fleshy stub, a gill like a torn feather, a fan of stiff bristles"""
    for i,s in enumerate(np.arange(s0,s1,RING)):
        s=s+RING*.02; P,t,N,S,r=T.at(s); k=np.interp(s,[0,14,100,138],[.55,1.,.85,.35])
        for sd in (1,-1):
            ph=math.sin(i*.55+(0 if sd>0 else 2.6)); a=1.66; o=unit(N*math.cos(a)+S*sd*math.sin(a)); b=P+o*r*.98; d=unit(o+t*.42*ph-N*.16); q=b+d*2.1*k
            limb(M,[(*(b-o*.9),1.05*k),(*(b+d*.9*k),.86*k),(*q,.52*k),(*(q+d*.7*k),.05)],lambda p,u,h,n:(tone(EAR,.34+.40*u-.12*(h<.4)),np.zeros(len(p))),7,7,.16)
            for j in range(5):
                f=unit(d*1.+N*(.42*(j-2)*.55-.10)+t*(.30*ph+.10*math.sin(j*2.1+i))); L=(3.4,5.2,6.6,5.6,3.7)[j]*k*(1+.25*math.sin(i*1.7+j*2.3)); e=q-d*.3*k; limb(M,[(*e,.125*k),(*(e+f*L*.6-N*.10*L*.2),.085*k),(*(e+f*L-N*.10*L),.012)],lambda p,u,h,n:(tone(HORN,.16+.55*u),np.zeros(len(p))),4,4,.2)
            if 8<s<100:
                g_=P+unit(N*.45+S*sd)*r*1.0; m=unit(N*.55+S*sd*.8-t*.5); limb(M,[(*g_,.34*k),(*(g_+m*1.8*k),.24*k),(*(g_+m*3.2*k-t*.8),.03)],lambda p,u,h,n:(tone(EAR,.16+.25*u),np.zeros(len(p))),6,5,.16)
def head(M,X):
    """a goblin shark's face behind a blade of a snout: sunken, all bone, skin drawn tight over eye pits that have closed; X = where she listens"""
    E_=X; X=X.then((.9,0,-.1),np.eye(3),1.5)
    C=Clay((-3.2,-3.0,-3.0),(7.3,3.0,3.4),.115); C.ball((-1.0,0,.35),(2.0,1.75,2.05),.5); C.cone((0,0,.95),(3.1,0,.80),1.40,.92,.6,sq=(1,.95,1.0)); C.cone((2.3,0,.88),(4.1,0,.62),1.05,.62,.7,sq=(1,1.25,.46)); C.cone((3.9,0,.64),(5.55,.10,.34),.60,.13,.35,sq=(1,1.25,.42)); C.ball((4.5,.78,.60),(.42,.20,.4),.12,cut=True); C.ball((3.6,-.98,.62),(.30,.16,.4),.10,cut=True); C.cone((-.8,0,2.15),(3.2,0,1.50),.26,.12,.22)
    C.cone((-.6,0,-.35),(2.6,0,-.05),1.45,.62,.7,sq=(1,.98,1.0))
    for s in (1,-1):
        C.cone((-.9,s*1.55,1.45),(2.2,s*.72,1.30),.30,.14,.45); C.cone((-.9,s*1.50,.10),(2.6,s*.86,.0),.34,.16,.55)                  # brow and cheekbone stand out
        C.ball((.75,s*1.42,.78),(1.0,.52,.50),.30,cut=True); C.ball((-.35,s*1.70,-.70),(.75,.30,.45),.40,cut=True); C.cone((2.6,s*.92,.45),(4.2,s*.60,.50),.11,.05,.2,cut=True)
        for i in range(4): C.cone((.35+.62*i,s*(1.22-.13*i),-.05),(.55+.62*i,s*(1.02-.12*i),-1.10),.10,.06,.10)                              # sinews to the jaw
    C.F=np.maximum(C.F,-(C.X[...,2]+1.02+.08*np.sin(C.X[...,0]*5))-np.where(C.X[...,0]>.2,0,9)).astype('f')
    def f(q,n,sh):
        x,y,z=q.T; w=wob(q,1.2); w2=wob(q,3.,2); a=np.abs(y); t=.80+.06*w+.03*w2+.08*n[:,2]-.34*(x<-.9); pit=np.hypot((x-.75)/1.12,(z-.78)/.56); so=(pit<1)&(a>.45); t[so]-=.34; ra=np.arctan2((z-.78)*2,x-.75); fo=so&(tri(ra*2.2+.25*w)>.70)&(pit>.25); t[fo]-=.17; li=so&(np.abs(z-.78-.10*np.sin((x-.75)*2.2))<.085*np.clip(1.35-np.abs(x-.75)*1.7,0,1)); ck=np.abs(np.sin(1.9*x+2.7*z+2.*w))<.045; t[ck]-=.18; c=tone(WH,t); c[li]=INK
        cr=(n[:,2]>.35)&(w+.5*w2>.12)&(x<3.4); c[cr]=tone(WH,.46+.10*w2)[cr]; lp=(z<-.42+.10*w2)&(x>.1); c[lp]=tone(EAR,.36+.10*w-.18*(tri(x*2.4+.3*w)>.72))[lp]; un=(n[:,2]<-.6)&(z<-.8); c[un]=EAR[0]*.55; return c*(1-.72*sh**1.05)[:,None],np.zeros(len(q))
    put(M,C,3600,X,f,.14); sf=lambda p,u,v,uu=0:(tone(EAR,.52-.25*(tri(u*3.5+.3*wob(p,1.))>.72)-.12*np.abs(v-.5)),np.zeros(len(p)))
    # the jaws: thrown forward out of the face on their own arch of gristle
    up_=X.then((2.25,0,-1.80),rot(0,-10),1.); lo_=X.then((1.55,0,-2.25),rot(0,-50),1.)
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
    # and the worm's own: two dark sickles that stand open to both sides of the thrown jaws, and shut like a trap
    for s in (1,-1):
        sk=[X(q) for q in ((.2,s*1.45,-1.0),(1.5,s*2.35,-1.25),(3.0,s*3.25,-1.55),(4.8,s*3.35,-1.95),(6.2,s*2.55,-2.25),(7.0,s*1.35,-2.45))]; c=[(*q,r_*X.k) for q,r_ in zip(sk,(.52,.44,.50,.40,.26,.02))]
        limb(M,c,lambda p,u,h,n:(tone(HORN,.05+.16*u+.07*wob(p,1.2)+.22*(np.abs(h-.35)<.05)-.06*(tri(u*9+.3*wob(p,.9))>.80)),np.zeros(len(p))),34,11,.11); cv=curve(c,60)
        for i in range(11):
            k=16+4*i; P=cv[k,:3]; tg=unit(cv[k+1,:3]-cv[k-1,:3]); inn=X.d(V(0,-s,0)); inn=unit(inn-tg*(inn@tg)); tooth(M,P+inn*cv[k,3]*.55,unit(inn+tg*.25-X.d(V(0,0,1))*.12),(.95 if i%3==0 else .55)*(1-.03*i)*X.k,.13*X.k,HORN[4],HORN[1],tg,.09)
        sinews(M,[X((.9-.3*i,s*(1.45-.02*i),-.35-.25*i)) for i in range(4)],[V(*cv[9+5*i,:3]) for i in range(4)],[(.0,.05,.05*X.k,.10,0),(.25,.35,.10*X.k,.08,0),(.5,.55,.035*X.k,.2,1),(.7,.8,.08*X.k,.10,2),(1.,.95,.045*X.k,.15,0)],sn,bury=.2)
    G=Clay((-.6,-1.2,-2.4),(1.4,1.2,-.4),.1); G.ball((.35,0,-1.4),(.45,.95,.75),.1); put(M,G,160,X,lambda q,n,sh:(np.tile(EAR[0]*.32,(len(q),1)),np.zeros(len(q))),.16)     # the dark of the throat
    # the collar: her first three rings, rolled up round the skull like a sleeve, so bone and worm are one animal
    for q,(x,r_,w_) in enumerate(((-.50,1.86,.60),(-1.20,1.97,.60),(-1.90,2.02,.60))):
        an=np.linspace(0,2*np.pi,40,endpoint=False); pf=[(-.95,.80),(-.62,1.0),(0,1.07),(.60,1.0),(.92,.72),(.80,.42)]; Q=np.array([[X(V(x+dx*w_+.10*math.sin(3*a+q),math.sin(a)*r_*k_*1.02,.28*(1-.0*q)-.25+math.cos(a)*r_*k_*(.98 if math.cos(a)>0 else 1.08))) for a in an] for dx,k_ in pf]); UV=np.stack(np.meshgrid(np.linspace(0,1,6),an/(2*np.pi),indexing='ij'),-1)
        def cp(p,x_,n,q=q): v=x_[:,1]; ab=np.minimum(v,1-v)*2*np.pi; w=wob(p,.5,q); w2=wob(p,1.4,2); t=.62+.06*w2-.40*ss(1.15,.25,ab+.22*w)-.20*ss(.72,1.,x_[:,0])-.12*(np.abs(np.sin(ab*13+2*w))<.10); return tone(WH,t),np.zeros(len(p))
        M.grid(Q,UV,cp,close=True,both=True,cell=.13,soft=True)
    # five banded feelers of the worm, low round the mouth, soft: they reach ahead and grope for the ship
    for i,m in enumerate(([(1.0,1.45,-.10),(1.6,2.9,.35),(2.9,4.3,.1),(4.6,5.0,-1.1),(6.2,4.8,-1.9),(7.4,4.2,-1.6)],[(1.0,-1.45,-.10),(1.4,-3.0,.25),(2.5,-4.5,-.3),(4.0,-5.3,-1.7),(5.6,-5.2,-2.9),(6.9,-4.5,-3.0)],[(.4,1.40,-1.5),(.9,2.3,-2.9),(1.5,2.6,-4.9),(2.9,2.3,-6.5),(4.4,2.4,-7.0),(5.6,2.7,-6.4)],[(.4,-1.40,-1.5),(.6,-2.4,-3.1),(.9,-2.7,-5.3),(2.0,-2.5,-7.3),(3.5,-2.1,-8.2),(4.8,-2.0,-7.9)],[(.9,0,-2.2),(1.6,-.2,-3.8),(1.9,-.3,-5.7),(2.9,.1,-7.4),(4.1,.4,-7.9),(5.0,.4,-7.4)])):
        limb(M,[(*X(q),k*X.k) for q,k in zip(m,(.27,.19,.165,.13,.085,.02))],lambda p,u,h,n:(tone(WH,np.where(tri(u*11+.25*wob(p,.6))>.52,.74,.15)-.08*u),np.zeros(len(p))),34,9,.12)
def build(M,ctl,look_):
    T=Trunk(ctl,int(150/RING*5)+1,30,R,sec,up=V(-1,0,0) if abs(unit(V(*ctl[1])-V(*ctl[0]))[2])>.75 else V(0,0,1)); T.draw(M,hide,.17); P,t,N,S,r=T.at(0); f=unit(V(*look_)); up=unit(N*.6-t-f*((N*.6-t)@f)) if abs(t[2])>.6 else unit(N-f*(N@f)); X=Xf(P+f*4.2,np.stack([f,np.cross(up,f),up],1),2.35); head(M,X); bristles(M,T); return X
UP=[(7,-2,33.5),(2.5,-1,32.8),(-3,.3,30),(-8,1.6,24.5),(-11.5,2.4,17),(-13.5,3,8),(-14.5,3.2,-2),(-13,6,-11),(-4,14,-16),(8,22,-12),(19,31,0),(25,37,10.5),(33,41,14.5),(41,42,10),(47,41,0),(53,40,-10),(62,40,-13)]
SW=[(42,0,2),(32,0,3.2),(20,1,1.5),(8,2,-1.5),(-6,1.5,-2),(-20,-1,1),(-34,-3,3),(-48,-3,1),(-62,0,-1.5),(-76,3,0),(-90,4,3),(-104,2,3)]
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
