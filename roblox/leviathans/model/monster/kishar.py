"""Kishar, the Drowned Shore. A crab as old as the coast: a dead village stands on her back, her knees rise higher than its roofs, and the
claw comes down before anybody has understood that the island has legs. Own animal: spider crab for the stance, lobster for claws and tail."""
import kishar_turtle as old
from kishar_turtle import ST,MOSS,MASK,HORN,INK,rock,hitc,shell
from lk import *
YAW=-39.; AT=V(4,13,0)
def world(p): return rot(YAW,0)@V(*p)+AT
def local(p): return rot(YAW,0).T@(V(*p)-AT)
def chit(k=0,tip=None):
    """old horn: worn pale on the ridges, dark in the hollows, grown over where it stays wet"""
    def f(q,n,sh):
        w=wob(q,.22,k); w2=wob(q,.7,2+k); w3=wob(q,1.9,1); t=.40+.13*w+.07*w2+.05*n[:,2]; t[(w2+.6*w3>.75)]+=.18; t[np.abs(np.sin(1.1*q[:,0]+.8*q[:,2]+1.6*w))<.035]-=.22
        if tip is not None: t=t-.34*ss(tip[0],tip[1],q[:,0]+.8*w2)
        c=tone(ST,t); m=(n[:,2]+.4*w+.2*w2>.92); c[m]=tone(MOSS,.36+.2*w2)[m]; return c*(1-.74*sh**1.05)[:,None],np.zeros(len(q))
    return f
def barn(M,C,X,spots,rng,n=16,l0=(.35,1.0)):
    """barnacles in unequal colonies, from inside point o along direction d"""
    for (o,d,sp,m) in spots:
        for i in range(m):
            try: p,nn=hitc(C,V(*o)+rng.normal(size=3)*sp*.55,unit(V(*d)+rng.normal(size=3)*.16*sp/2))
            except Exception: continue
            l=rng.uniform(*l0)*(1.5 if rng.random()<.12 else 1.); limb(M,[(*X(p-nn*.25),l*.74),(*X(p+nn*l*.5),l*.56),(*X(p+nn*l*.95),l*.27)],lambda p_,u,h_,n_:(tone(MASK,np.where(u>.93,.04,.42+.4*u-.2*(tri(h_*3)>.7))),np.zeros(len(p_))),4,6,.12)
def torso(M):
    C=Clay((-34,-28,8),(37,28,50),.42); C.ball((0,0,27.),(25,19,8.8),1.); C.ball((9,0,25.5),(16,20,7.2),2.); C.ball((1,0,22.5),(21,13.5,6.),2.)
    C.cone((21,0,27.5),(33.5,0,31.5),3.4,.35,2.)                                           # the beak of the brow
    for s in (1,-1):
        C.cone((19,s*6.5,28.),(29.5,s*9.0,32.2),2.6,.3,1.4); C.cone((17,s*12,27.5),(25,s*17,30.),2.4,.3,1.2); C.ball((25.5,s*4.4,27.0),(3.4,2.5,2.1),.8,cut=True)
        for i,(a,l) in enumerate(((40,7.),(56,5.),(72,8.5),(90,5.5),(108,7.5),(126,4.5),(143,6.))): A=math.radians(a); o=V(math.cos(A),s*math.sin(A),.22); b=V(23.5*math.cos(A),s*19.5*math.sin(A),26.); C.cone(b-o*3,b+o*l,2.7,.25,1.)
        C.cone((13,s*2,35.5),(4,s*11,33.5),.8,.5,.5,cut=True); C.cone((4,s*11,33.5),(-10,s*7,34.5),.6,.4,.5,cut=True)      # the seams of the shield
        for i in range(4): x=(12,4,-5,-14)[i]; C.ball((x,s*13.5,21.5),(4.2,4.6,4.),1.2)                                # sockets of the legs
    C.ball((26,0,19.5),(6.5,5.6,5.2),1.,cut=True)
    rg=np.random.default_rng(12)
    for i in range(34):                                                                    # rock and walls that have grown together
        x=-17+34*((i*.618)%1); y=rg.uniform(-9,9)*math.sqrt(max(0,1-(x/21)**2)); hh=(11.0-.42*abs(x+3)-.55*abs(y-3))*rg.uniform(.55,1.25)
        if abs(x-2)<7 and -9<y<1: hh=min(hh*.22,1.6)
        if hh<.8: continue
        z=26.5+8.8*math.sqrt(max(0,1-(x/25)**2-(y/19)**2)); r=rg.uniform(2.0,3.4); D_=np.abs((C.X[...,:2]-np.array([x,y],'f'))@np.array([[math.cos(i),-math.sin(i)],[math.sin(i),math.cos(i)]],'f')); up_=np.clip((C.X[...,2]-z)/max(hh,1),0,1); d=np.maximum(np.maximum(D_[...,0]-r*(1-.55*up_),D_[...,1]-r*.72*(1-.50*up_)),np.abs(C.X[...,2]-z)-hh+.55*((C.X[...,0]-x)*math.cos(i*2.4)+(C.X[...,1]-y)*math.sin(i*2.4))+.5*np.sin(C.X[...,0]*1.9+i)*np.cos(C.X[...,1]*1.7)); C.mix(d.astype('f'),.35)
    C.shade=lambda p,n:np.clip(sum(np.clip((d-C.at(p+n*d))/d,0,1.4)*w for d,w in ((1.0,.30),(2.6,.36),(5.5,.34))),0,1); base=chit()
    def f(q,n,sh):
        c,g=base(q,n,sh*.9); x,y,z=q.T; w=wob(q,.3); m=(n[:,2]+.35*w>.66)&(z>27)&(x<17); c[m]=tone(MOSS,.42+.28*w)[m]*(1-.6*sh[m])[:,None]; dr=(n[:,2]<.4)&(n[:,2]>-.5)&(tri(.45*(x+y)+.5*w)>.84); c[dr]*=.55; mo=(np.hypot(y/5.6,(z-19.5)/5.2)<1.0)&(x>18)&(n[:,0]<.2); c[mo]=hx('#1c1210'); return c,g
    put(M,C,9500,Xf(),f,.22); return C
def seg(M,a,b,r0,r1,up,rows=13,wide=.74,spines=0,seed=0,bow=0.):
    """one joint of a leg: three-edged, thicker at both ends, thorns on the upper edge"""
    a,b=V(*a),V(*b); L=np.linalg.norm(b-a); d=(b-a)/L; up=unit(up-d*(up@d)); m=(a+b)/2+up*bow*L
    T=Trunk([tuple(a),tuple(a*.75+b*.25+up*bow*L*.72),tuple(m),tuple(a*.25+b*.75+up*bow*L*.72),tuple(b)],rows,14,lambda s:np.interp(s/L,[0,.07,.16,.5,.86,.95,1.1],[r0*.80,r0*1.12,r0,(r0+r1)*.52,r1*1.02,r1*1.22,r1*.9]),lambda A,s:(np.sin(A)*wide*(1+.10*np.cos(2*A)),np.cos(A)*(1+.16*np.exp(-(np.minimum(A,2*np.pi-A)/.35)**2)+.03*np.sin(s*1.7))),up=up)
    def f(p,x,n):
        s,v=x.T; ab=np.minimum(v,1-v)*2; w=wob(p,.35,seed); w2=wob(p,1.,2); t=.36+.13*w+.07*w2+.20*ss(.16,.0,ab)-.10*ss(.5,1.,ab); t[(w2>.62)]+=.17; t[(s/L<.045)|(s/L>.955)]-=.26; t[tri(s/2.9+.3*w)>.93]-=.13; c=tone(ST,t); wet=p[:,2]<3.2+.9*w2; c[wet]=tone(ST,.13+.07*w2)[wet]; mo=(ab<.30)&(w+.5*w2>.45); c[mo]=tone(MOSS,.34+.2*w2)[mo]; return c,np.zeros(len(p))
    T.draw(M,f,.2); rg=np.random.default_rng(abs(seed)+100*(seed<0))
    for i in range(spines):
        s=L*(.12+.78*(i+rg.uniform(-.2,.2))/max(spines-1,1)); P,t,N,S,r=T.at(s); aa=rg.uniform(-.45,.45); o=N*math.cos(aa)+S*math.sin(aa); l=rg.uniform(1.2,3.2)*(r/2.6); tooth(M,P+o*r*.8,unit(o+t*.45),l+r*.3,r*.30,HORN[3],ST[1],t*.12,.14)
    return T
def bead(M,c,r,k=0): C=Clay((-1.5,)*3,(1.5,)*3,.16); C.ball((0,0,0),(1.,1.,1.),.2); put(M,C,190,Xf(c,rot(k*37.,20),r),chit(k),.16)
LEG=[((12,14,21.5),(20,27.5,37.5),(28,41,-8)),((4,14.5,21.5),(6,31,40.5),(10,46,-8)),((-5,14.5,21.5),(-10,31,38.5),(-12,45,-8)),((-14,13,21.5),(-26,25,34.5),(-34,36,-8))]
def leg(M,i,s,step,low=0.):
    h,k,f=[V(p[0],p[1]*s,p[2]) for p in LEG[i]]; f=f+V(step,0,0); k=k+V(step*.35,0,abs(step)*.25+low); out=unit(V(k[0]-h[0],k[1]-h[1],0)); up=V(0,0,1); e=h+(k-h)*.90; w=k+unit(f-k)*3.6+out*1.6; sh=w+(f-w)*.60+out*1.2
    seg(M,h,e,3.5,3.0,up,15,.72,9,i*3+s,.05); bead(M,e,2.9,i); seg(M,e,w,2.9,2.7,out+up,8,.8,2,i+9*s,.06); bead(M,w,2.55,i+4); seg(M,w,sh,2.55,1.75,out,14,.72,4,i*5+s,.035); bead(M,sh,1.75,i+2)
    limb(M,[(*sh,1.7),(*(sh*.62+f*.38+out*.6),1.45),(*(sh*.2+f*.8+out*.3),.95),(*f,.2)],lambda p,u,h_,n:(tone(ST,np.where(p[:,2]<3.,.10,.30)+.10*wob(p,.6)+.1*(h_<.2)),np.zeros(len(p))),12,8,.18,.75); return f
STEP=((3.,-2.,2.,-3.),(-2.5,2.5,-2.,2.))
def feet(): return [world((LEG[i][2][0]+STEP[j][i],s*LEG[i][2][1]*.965,0)) for j,s in enumerate((-1,1)) for i in range(4)]
def claw(M,X,open_,crush,k):
    """hand and thumb; the crusher has blunt mill teeth, the cutter thorns"""
    C=Clay((-8,-7.5,-10.5),(29.5,7.5,9.5),.30); f=1. if crush else .74; C.ball((5.5,0,0),(9.,4.7*f+.4,6.6*f),1.); C.cone((-4,0,0),(3,0,0),2.7,4.6*f,2.); C.chain([(10,0,-3.0*f,4.2*f),(17,.2,-5.0*f,3.0*f),(23.5,.4,-3.6*f,1.8*f),(28,.3,-.4,.22)],1.)
    rg=np.random.default_rng(k+3)
    for i in range(9): x=12.2+1.65*i; z=float(np.interp(x,[10,17,23.5,28],[-3.0*f+3.9*f,-5*f+2.9*f,-3.6*f+1.7*f,-.4])); l=(1.5 if i%3==1 else .8)*(1.25 if crush else 1.7); C.cone((x,.1,z-.8),(x-.2,.1,z+l),.95 if crush else .62,.45 if crush else .05,.25)
    for i in range(16): a=rg.uniform(-1.5,1.5); x=rg.uniform(-1,11); o=V(rg.uniform(-.1,.5),math.sin(a),math.cos(a)); C.cone(V(x,0,0)+o*V(1,4.*f,5.8*f),V(x,0,0)+o*V(1,4.*f,5.8*f)+unit(o)*rg.uniform(1.,2.6),.95,.12,.4)
    put(M,C,2600,X,chit(k,(16,22)),.18); barn(M,C,X,[((5,0,0),(.1,-1,.35),2.6,16),((9,0,0),(.3,-1,-.5),1.8,9),((3,0,0),(0,1,.6),2.4,10)],rg)
    J=X.then((8.5,0,4.4*f),rot(0,open_),1.); D=Clay((-3.5,-5,-5.5),(22.5,5,7),.28); D.chain([(0,0,0,3.3*f),(7,.2,2.4,3.0*f),(14.,.4,1.9,2.0*f),(20.5,.3,-2.6,.2)],1.)
    for i in range(8): x=2.6+1.85*i; z=float(np.interp(x,[0,7,14,20.5],[-3.0*f,2.4-2.8*f,1.9-1.9*f,-2.7])); l=(1.5 if i%3==0 else .8)*(1.2 if crush else 1.6); D.cone((x,.1,z+.8),(x-.2,.1,z-l),.9 if crush else .6,.42 if crush else .05,.25)
    for i in range(6): x=1+2.2*i; D.cone((x,0,2.2),(x+.7,rg.uniform(-1,1),4.8+rg.uniform(0,1.6)),.8,.1,.4)
    put(M,D,1500,J,chit(k+5,(7,13)),.18)
def arm(M,s,sh,el,wr,d,up,open_,crush,k,K):
    sh,el,wr=V(*sh),V(*el),V(*wr); seg(M,sh,el,3.6,3.9,V(0,0,1),14,.85,8,40+k,.06); bead(M,el,3.7,k); seg(M,el,wr,3.9,3.6,V(0,0,1),10,.9,5,50+k,.05); bead(M,wr,3.3,k+1); f=unit(V(*d)); u=V(*up); u=unit(u-f*(u@f)); claw(M,Xf(wr+f*3.4*K,np.stack([f,np.cross(u,f),u],1),K),open_,crush,k)
def face(M,C,gaze):
    for s in (1,-1):
        a,b=V(22.5,s*4.0,26.6),V(28.0,s*5.9,28.4); limb(M,[(*a,1.5),(*(a*.5+b*.5),1.05),(*(b-V(.7,s*.2,.2)),1.25),(*b,1.0)],lambda p,u,h,n:(tone(ST,.34-.16*(tri(u*5)>.8)),np.zeros(len(p))),8,9,.14); eye(M,b+V(.3,s*.1,.15),V(.80,s*.42,-.05),V(-.4,1,0),3.6,hx('#d8d2b0'),gaze,ST[2],ST[0]*.6,.62,1.35)
        # the doors of the mouth, two leaves a side, parted
        b1=V(24.2,s*3.9,24.4); d1=unit(V(.24,s*.20,-1)); o1=unit(V(1,s*.45,.1)); plate(M,b1,d1,o1,9.4,3.9,1.3,lambda u,v,p:(tone(ST,.40+.12*wob(p,.6)+.22*(np.abs(v)>.8)-.18*(np.abs(u-.55)<.03)),np.zeros(len(u))),shape=(.6,1.,.95,.9,.55),cell=.15)
        b2=b1+d1*8.6; d2=unit(V(.30,-s*.62,-.72)); plate(M,b2,d2,o1,6.8,2.7,1.0,lambda u,v,p:(tone(ST,.30+.45*u+.1*wob(p,.8)),np.zeros(len(u))),shape=(.9,1.,.75,.45,.05),bend=.08,cell=.15)
        for i in range(9): p=b1+d1*(1.+1.0*i)-V(0,s*1.55,0); tooth(M,p+V(-.2,0,0),unit(V(.10,-s*1.,-.18-.05*i)),(1.5,2.4,1.7,2.9,1.9,3.0,1.6,2.3,1.4)[i],.30,HORN[4],ST[1],V(.1,0,-.25),.12)
        for i in range(5): p=b2+d2*(1.2+1.1*i); tooth(M,p,unit(V(.05,-s*.55,.75)),1.5+.6*(i%2),.24,HORN[4],ST[1],cell=.12)
        # inside: the mill, two black jaws that meet from the sides
        q=[V(20.5,s*4.4,21.5),V(23.6,s*3.6,21.8),V(25.0,s*1.9,21.0),V(25.2,s*.25,19.9)]; limb(M,[(*q[0],1.9),(*q[1],1.6),(*q[2],1.15),(*q[3],.08)],lambda p,u,h,n:(tone(HORN,.22+.55*ss(.6,1.,u)),np.zeros(len(p))),14,9,.12)
        q=[V(20.5,s*4.0,17.6),V(23.2,s*3.2,17.6),V(24.4,s*1.6,17.4),V(24.5,s*.2,18.2)]; limb(M,[(*q[0],1.5),(*q[1],1.25),(*q[2],.85),(*q[3],.06)],lambda p,u,h,n:(tone(HORN,.18+.5*ss(.6,1.,u)),np.zeros(len(p))),14,9,.12)
    sinews(M,[V(24.4,y,z) for y,z in ((3.2,23.4),(1.6,24.2),(0,24.4),(-1.6,24.2),(-3.2,23.4))],[V(24.8,y,z) for y,z in ((2.6,16.5),(1.2,15.8),(0,15.6),(-1.2,15.8),(-2.6,16.5))],[(.05,.12,.10,.05,0),(.22,.3,.05,.08,1),(.42,.35,.08,.06,0),(.6,.7,.04,.1,2),(.8,.76,.09,.05,1),(.95,.9,.05,.08,0)],lambda p,u,h,n:(tone(HORN,.55+0*u),np.zeros(len(p))),bury=.05)
    rg=np.random.default_rng(5)
    for i in range(46): y=rg.uniform(-10,10); b=V(24.5-.09*y*y*.55,y,22.2-abs(y)*.10+rg.uniform(-1,1)); L=rg.uniform(3,10)*(1. if abs(y)>3.4 else .35); w=rg.uniform(.12,.34); limb(M,[(*b,w),(*(b+V(rg.normal()*.4,rg.normal()*.4,-L*.5)),w*.8),(*(b+V(rg.normal()*.7,rg.normal()*.7,-L)),.02)],lambda p,u,h,n:(tone(MOSS,.10+.2*u),np.zeros(len(p))),6,4,.2)
def tail(M):
    """a lobster's: seven overlapping hoops and a fan, dragging through the water behind her"""
    T=Trunk([(-17,0,24),(-26,0,24.5),(-36,0,20),(-45,0,11.5),(-52,0,2),(-58,0,-6)],74,24,lambda s:np.interp(s,[0,12,30,46,56],[10.5,10.,8.,6.2,4.8]),lambda a,s:(np.sin(a)*1.28*(1-.10*((s/6.4)%1)+.05),np.where(np.cos(a)<0,np.cos(a)*.62,np.cos(a)*.86)*(1-.12*((s/6.4)%1)+.05)),up=V(0,0,1))
    def f(p,x,n): s,v=x.T; ab=np.minimum(v,1-v)*2; w=wob(p,.3); w2=wob(p,.9,2); u=(s/6.4)%1; t=.38+.12*w+.06*w2-.16*(u<.10)+.16*(u>.86); c=tone(ST,t); c[u<.03]=ST[0]; m=(ab<.4)&(w+.4*w2>.25); c[m]=tone(MOSS,.36+.2*w2)[m]; return c,np.zeros(len(p))
    T.draw(M,f,.22)
    for i in range(7):
        P,t,N,S,r=T.at(5.4+6.4*i if 5.4+6.4*i<T.L else T.L)
        for s in (1,-1): plate(M,P+S*s*r*1.12-N*r*.05,unit(S*s*.42+t*.55-N*.75),unit(S*s+N*.5),r*1.05,r*.95,.9,rock,shape=(.9,1.,.8,.45,.05),cell=.2)
    P,t,N,S,r=T.at(T.L-1)
    for a in (-62,-32,0,32,62): A=math.radians(a); d=t*math.cos(A)+S*math.sin(A); plate(M,P+d*1.5,d,N,15-abs(a)*.03,8.4,1.1,lambda u,v,p:(tone(ST,.30+.1*wob(p,.4)+.25*(u>.86)-.14*(np.abs(v)<.07)),np.zeros(len(u))),shape=(.35,.75,1.,.92,.55),cell=.22)
def ruins(M,C):
    """what stands of the town: a bell tower, a gable and a row of arches, all leaning the way she walks"""
    W1,W2=hx('#a89c80')*.55,hx('#a89c80')*.36; zs=np.arange(27,49,.1); gr=lambda x,y:float(zs[max(0,int(np.sum(C.at(np.c_[np.full(220,x),np.full(220,y),zs])<0))-1)])-.8; box=old.box
    def tower(x,y,w,H,R_,hs):
        z=min(gr(x,y),35.); q=w/2-.45*w/3.4; t=w*.30
        for (a,b),h in zip(((-q,-q),(q,-q),(q,q),(-q,q)),hs): box(M,V(x,y,z)+R_@V(a,b,H*h/2),(t,t,H*h),W1,R_)
        for zz,hh in ((.24,.52),(.72,.10)): box(M,V(x,y,z)+R_@V(0,0,zz*H),(w*.92,w*.92,hh*H),W2,R_)
        box(M,V(x,y,z)+R_@V(q,0,H*.90),(t*.9,w*.9,H*.07),W1,R_); box(M,V(x,y,z)+R_@V(0,-q,H*.90),(w*.9,t*.9,H*.07),W1,R_)
    tower(1,-3,4.6,17.,rot(14,3,-5),(.92,1.12,1.0,.66)); tower(-9.5,1,3.4,11.,rot(30,-4,3),(1.,.7,.55,.9))
    for i,h in enumerate((6.,9.5,12.5,9.8,4.4)): z=min(gr(7.5+1.5*i,-6),34.5); box(M,V(7.5+1.5*i,-6+.3*i,z+h/2),(1.55,1.1,h),W1 if i%2 else W2,rot(12,0,-3))      # a gable end, broken at one side
    for i,h in enumerate((8.8,9.2,8.6,4.2,8.9,8.2)):
        x=-20+3.2*i; y=-7+.3*i; z=min(gr(x,y),33.); box(M,V(x,y,z+h/2),(1.05,1.05,h),W1,rot(5,0,-6+3*(i%3)))
        if i in (0,1,4): box(M,V(x+1.6,y+.1,z+h-.1),(4.2,1.15,1.1),W2,rot(5,2*(i-2)))
def build(M,gaze,weed=True):
    old.NORIM=True; C=torso(M); shell(M,C); ruins(M,C); face(M,C,gaze); tail(M)
    for j,s in enumerate((-1,1)):
        for i in range(4): leg(M,i,s,STEP[j][i],-6.5 if (s,i)==(-1,0) else 0.)
    arm(M,1,(17,12,21),(28,22,33),(41,18,32.5),(.86,-.36,-.42),(.25,.1,1),36,True,1,1.12)                 # the crusher, held low over the ship
    arm(M,-1,(17,-12,21),(21,-26,18.5),(27.5,-31,8.),(.80,.30,-.52),(.45,.1,.85),26,False,2,.86)                            # the cutter, raised
    rg=np.random.default_rng(31); barn(M,C,Xf(),[((10,0,26),(.75,-1,.12),4.5,34),((14,0,26),(1,-.6,.3),2.6,18),((0,0,26),(-.1,-1,.1),3.6,22),((14,0,26),(1,.7,.25),3.,18),((-6,0,26),(-.3,1,.1),4,18)],rg,l0=(.35,1.25))
    for i in range(120 if weed else 0):
        a=rg.uniform(0,6.283); r=1.0 if i%3 else rg.uniform(.2,.8); b=V(23.5*r*math.cos(a),18.6*r*math.sin(a),24.0 if r>.95 else 19.); L=rg.uniform(3,13); w=rg.uniform(.10,.30); limb(M,[(*b,w),(*(b+V(rg.normal()*.4,rg.normal()*.4,-L*.5)),w*.8),(*(b+V(rg.normal()*.7,rg.normal()*.7,-L)),.02)],lambda p,u,h,n:(tone(MOSS,.12+.2*u),np.zeros(len(p))),6,4,.25)
