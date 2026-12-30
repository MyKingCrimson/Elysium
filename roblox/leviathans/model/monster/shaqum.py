"""Shaqum, the White Silence. Blind: skin has grown over the eyes. She stands upright under the ice and listens, so her whole face has become
an ear, a dish of folds that opens toward a sound; the tusk feels the tremble of a hull through the ice, and five pairs of heavy arms close
round what she has heard."""
from lk import *
from lotan import ray
WH=ramp('#1f2a35 #475766 #7f909c #aebbc1 #d3dadb #eaebe6 #faf8f1'); EAR=ramp('#231c2c #4a3c50 #7d6876 #b29a9d #ddcbc3 #f3e9df'); INK=hx('#141a22'); LIT=hx('#a9ecf5'); HORN=ramp('#3a3f47 #747a7e #aeb0ab #d8d4c6 #f1ecdd'); BONE=ramp('#5f5a55 #98907f #c7bea6 #e6dfca #f8f4e6')
def R(s): return np.interp(s,[0,5,12,20,30,42,54,64,72],[5.0,6.2,8.4,9.3,8.3,6.6,4.8,3.0,2.0])
def sec(a,s):
    c,n=np.cos(a),np.sin(a); ab=np.minimum(a,2*np.pi-a); f=1+.05*np.exp(-(ab/.35)**2)-.05*np.exp(-((ab-1.05)/.15)**2)+.05*np.exp(-((ab-1.6)/.3)**2)
    be=ss(1.95,2.15,ab); f*=1-be*.09*((s/3.0)%1)+be*.03; fold=ss(9,2,s); f*=1-fold*.07*((s/1.8)%1); return n*f*1.06,c*f*.98
def hide(p,x,n):
    s,v=x.T; ab=np.minimum(v,1-v)*2*np.pi; w=wob(p,.28); w2=wob(p,.8,2); w3=wob(p,1.9,1); h=np.cos(ab); R_=R(s)
    t=.80-.30*ss(.35,.95,h+.22*w)-.12*ss(30,66,s)+.04*w2; pat=(w2+.6*wob(p,.55,5)>.55)&(h>-.45); t[pat]-=.13; c=tone(WH,t)
    ch=tri(s/4.4+.30*ab+.16*w+.05*w2); m=(ch>.80+.12*w2)&(ab>.35)&(ab<1.45+.35*w); c[m]=tone(WH,t-.24)[m]
    be=ab>2.05; saw=(s/3.0)%1; c[be]=tone(WH,.86-.16*saw)[be]; c[be&(saw<.07)]=WH[1]; c[np.abs(ab-2.05)<.03]=WH[1]
    g=np.zeros(len(p)); sp_=s/6.0; k=np.floor(sp_); q=np.hypot(((sp_-k)-.5)*6.0,(ab-1.42-.07*np.sin(k*2.4))*R_)/(.72+.38*np.abs(np.sin(k*1.7+.6))); vis=(s>10)&(s<62); ring=vis&(q<1.02); core=vis&(q<.62); c[ring]=WH[0]; c[core]=LIT*(1-.35*(q[core]/.62))[:,None]; g[core]=.7
    for a0,s0,l,sl in ((.9,17,9,.05),(1.05,18,8,.05),(1.2,19.5,7,.05),(-.8,30,10,-.04),(-1.0,31,8,-.04)):
        aa=np.where(v>.5,(v-1)*2*np.pi,v*2*np.pi); d=np.abs(aa-a0-sl*(s-s0))*R_; m=(d<.20*np.sqrt(np.clip(1-((s-s0)/(l/2))**2,0,1))); c[m]=EAR[2]
    return c*(1-.25*np.exp(-((ab-1.05)/.10)**2))[:,None],g
def head(M,X):
    """X: forward = where she listens"""
    C=Clay((-3.2,-3.2,-3.4),(3.6,3.2,3.4),.12); C.ball((-.8,0,0),(2.1,2.5,2.6),.6); C.ball((.6,0,1.35),(1.55,1.35,1.2),.6); C.cone((.6,0,.4),(2.0,0,-.35),1.45,.85,.5); C.cone((1.3,0,-.7),(1.25,0,-1.95),1.25,.95,.5)
    for s in (1,-1): C.ball((1.0,s*1.45,.55),(.95,.62,.62),.35); C.cone((1.55,s*1.05,.62),(1.30,s*1.95,.50),.07,.05,.10,cut=True); C.cone((.2,s*1.7,-.5),(1.7,s*.75,-1.0),.6,.35,.4)
    for s in (1,-1):
        for i,(x,y,z,l) in enumerate(((1.75,.35,1.35,.9),(1.55,.95,1.55,1.2),(1.15,1.6,1.45,1.3),(.7,2.1,1.05,1.3))): C.cone((x,s*y,z-.15),(x-.35*l,s*(y+.12*l),z+.62*l),.30,.05,.16)      # ice-worn brow
        for i in range(4): C.cone((1.9-.35*i,s*(.95+.28*i),-.30-.10*i),(1.55-.35*i,s*(1.35+.30*i),-1.55-.05*i),.20,.10,.12)                                                               # cheek ribs that hold the lips open
    C.ball((2.3,0,-1.05),(1.05,.74,.62),.10,cut=True)
    def f(q,n,sh):
        x,y,z=q.T; w=wob(q,1.2); w2=wob(q,3.,2); a=np.abs(y); t=.80+.07*w+.04*w2-.30*(x<-.2); pl=np.sin(2.3*x+3*z+1.7*w); t[(np.abs(pl)<.06)]-=.20; so=np.hypot((x-1.4)/1.0,(z-.58)/.42)<1; t[so&(a>.8)]-=.20; t-=.16*(so&(tri(np.hypot((x-1.4)/1.0,(z-.58)/.42)*2.6+.2*w)>.72)&(a>.8)); li=(np.abs(z-.60+.16*(a-1.5)**2+.03*np.sin(a*9))<.055*np.clip(1.5-np.abs(a-1.5)*2.2,0,1))&(x>.7); c=tone(WH,t); c[li]=INK
        rm=np.hypot(y/.74,(z+1.05)/.62); c[(rm<1.30)&(x>1.2)]=EAR[1]; c[(rm<1.05)&(x>-1.6)&(x<2.15)]=EAR[0]*.8; c[(rm<1.05)&(x>-1.6)&(x<1.1)]=EAR[0]*.4; return c*(1-.72*sh**1.05)[:,None],np.zeros(len(q))
    put(M,C,2600,X,f,.16)
    G=Clay((.4,-1.2,-2.1),(2.2,1.2,0.),.09); G.ball((1.38,0,-1.05),(.30,.80,.67),.1); put(M,G,160,X,lambda q,n,sh:(np.tile(EAR[0]*.35,(len(q),1)),np.zeros(len(q))),.16)     # the dark of the throat
    # the ear: two layered dishes of stiff rays with folded skin between, open toward the sound
    for lay,(n,L,tilt,rr,r0) in enumerate(((17,7.4,.42,.30,2.15),(13,4.7,.95,.24,1.75))):
        rs=[]
        for i in range(n):
            a=2*math.pi*(i+.5*lay)/n; o=V(0,math.sin(a),math.cos(a)); l=L*(1+.20*math.cos(a))*(1+.10*math.sin(i*2.7)); d=unit(o+V(tilt,0,0)); b=V(-.45+.75*lay,0,0)+o*r0; c=ray(X(b),X.d(d),X.d(V(1,0,0)),l*X.k,rr*X.k,.42 if lay==0 else .3); rs.append((a,curve(c,24)[:,:3]))
            limb(M,c,lambda p,u,h,n_:(tone(WH,.72-.25*(tri(u*7)>.82)+.2*ss(.8,1,u)),np.zeros(len(p))),14,7,.17)
        def sk(p,u,v,uu,lay=lay):
            w=wob(p,.8); fo=np.abs(v-.5)*2; t=.10+.62*uu+.12*w-.18*(fo<.16)+.10*(tri(uu*6+.3*w)>.75); c=tone(EAR,t); m=(np.abs(fo-.42-.10*np.sin(uu*16))<.05)&(uu>.18)&(uu<.74); c[m]=LIT; e=u>.90; c[e]=WH[5]; return c,np.where(m,.75,0)
        for i in range(n): A,B=rs[i][1],rs[(i+1)%n][1]; web(M,A[:22],B[:22],sk,10,6,.20,-.7*(1 if lay==0 else .6),.16)
    # the tusk: twisted, chipped, long as a mast
    b,d=V(1.0,0,1.9),unit(V(.70,0,1.)); L=12.5; tw=lambda p,x,n:(tone(BONE,np.where(((x[:,0]*13+x[:,1])%1)<.16,.18,.72+.2*x[:,0])),np.zeros(len(p))); tube(M,[(*X(b-d*.8),.72*X.k),(*X(b+d*.8),.60*X.k),(*X(b+d*L*.3+V(-.15,0,0)),.44*X.k),(*X(b+d*L*.6+V(-.1,0,0)),.27*X.k),(*X(b+d*L*.66),.03)],tw,40,9,cell=.12)
    limb(M,ray(X((1.5,1.15,1.35)),X.d(V(.8,.35,.8)),X.d(V(1,0,0)),2.6*X.k,.34*X.k,-.2),lambda p,u,h,n:(tone(BONE,np.where(u>.9,.15,.7-.3*(tri(u*5)>.8))),np.zeros(len(p))),9,7,.12)                       # a second, broken off
    for q,(R,x,L,m) in enumerate(((1.0,2.02,.62,11),)):                    # two rings of teeth like icicles, all pointing down the throat
        for i in range(m): a=2*math.pi*(i+.5*q)/m; o=V(0,math.cos(a),math.sin(a)); tooth(M,X((x-.25*abs(o[1])**2,1.02*R*o[1]*.74,-1.05+.62*R*o[2])),X.d(unit(-o*.8+V(.25 if q else .75,0,0))),L*(.55+.75*abs(math.sin(i*2.3+.6)))*X.k*.80,.10*X.k,HORN[4],HORN[2],cell=.09)
    for s in (1,-1):
        fl=[X((1.9,s*1.3,-.5)),X((4.2,s*2.4,-.9)),X((6.4,s*4.0,-3.2)),X((7.2,s*5.0,-6.8)),X((6.4,s*5.6,-9.8)),X((6.9,s*5.7,-12.))]; limb(M,[(*q,r*X.k) for q,r in zip(fl,(.24,.15,.12,.09,.06,.01))],lambda p,u,h,n:(tone(WH,.55-.35*(tri(u*15)>.84)+.3*(u>.9)),np.zeros(len(p))),28,6,.14)
def arm(M,T,s0,side,L,reach,i):
    P,t,N,S,r=T.at(s0); S=S*side; b=P+S*r*.80-N*r*.50; f=-N; h=-t                          # f belly side, h toward the head
    el=b+(S*.95+f*.50+h*.30)*L*.34; wr=el+(f*1.0-S*.16*1+h*(.55*reach-.35))*L*.42; tp=wr+(f*.55-S*.62-h*.55)*L*.40; mid=lambda a,b_,k:a*(1-k)+b_*k
    limb(M,[(*b,1.9),(*mid(b,el,.5),1.65),(*el,1.70),(*mid(el,wr,.35),1.35),(*mid(el,wr,.8),.92),(*wr,1.18),(*(mid(wr,tp,.35)+f*.9),.86),(*(mid(wr,tp,.75)+f*.9),.48),(*(tp-S*.6),.02)],lambda p,u,h_,n:(tone(WH,.74-.12*(h_<.45)-.30*(tri(u*3.5+.05*i)>.84)-.48*ss(.70,.80,u)+.10*wob(p,.7)),np.zeros(len(p))),24,10,.17)
    for k in (.30,.52,.70): q=mid(el,wr,k); tooth(M,q+f*.4,unit(f*.5-S*.7-h*.4),2.2,.42,HORN[4],HORN[1],cell=.12)
    plate(M,mid(b,el,.35)+S*1.1,unit(el-b),S+h*.4,4.2,3.2,.7,lambda u,v,p:(tone(WH,np.where(u>.62+.2*np.abs(v),.98,.42+.3*u)),np.zeros(len(u))),cell=.18)
def build(M,ctl,look_):
    T=Trunk(ctl,170,30,R,sec,up=V(-1,0,0) if abs(unit(V(*ctl[1])-V(*ctl[0]))[2])>.75 else V(0,0,1)); T.draw(M,hide,.19); P,t,N,S,r=T.at(0); f=unit(V(*look_)); up=unit(N*.6-t-f*((N*.6-t)@f)); X=Xf(P-t*2.4+f*1.2,np.stack([f,np.cross(up,f),up],1),2.35); head(M,X)
    for i,s0 in enumerate((8,15.5,23,31,39,46.5,53)):
        for sd in (1,-1): arm(M,T,s0,sd,(15.5,18.,18.,16,13.,10.6,8.)[i],(1.5,1.0,.6,.4,.3,.2,.2)[i]+.18*sd,i)
    w_=lambda u,v,p:(tone(WH,np.where(u>.62+.2*np.abs(v),1.,.34+.35*u-.2*(np.abs(v)<.12))),np.zeros(len(u)))
    for i,s in enumerate(np.arange(5,66,2.6)):                                             # ridge of ice-worn blades
        P,t,N,S,r=T.at(s); k=np.interp(s,[4,18,66],[.8,1.25,.45])
        for a in ((0,) if i%2 else (.34,-.34)): o=N*math.cos(a)+S*math.sin(a); plate(M,T.skin(s,a)-o*.4,t*1.0+o*.62,o,6.2*k,2.7*k,.7*k,w_,shape=(.7,1.,.8,.42,.03),bend=-.03,cell=.17)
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
        heaven(lo,'#8fa9bb',(54,34),3.3,(1,.96,.92),.80,'#c3d0d7'); X=build(M,UP,(.72,-.52,-.30)); E,T_=((60,-96,7),(8,2,27.5)) if what=='hero' else ((46,-32,31),(5.5,-1,40.5)); print('triangles',M.tris,M.build('shaqum'))
        if what=='hero': sea('#24404e #335767 #4a7482 #6b95a0 #f3f7f5',lo,E,T_,.35,foam=[(-1.6,0,8.6,8.2),(26,-19,11,3.2)]); ship((26,-19,.1),200); floes(E,[(-16,-8,5.5),(-13,9,6),(9,14,5),(12,-7,3.2),(-24,-24,7),(3,-40,4.5),(20,-44,3),(44,-5,6),(40,24,9),(-30,14,8),(-44,-2,9),(8,40,10),(60,10,8),(-6,-20,2.4),(12,-30,2.),(-20,45,12),(70,60,14)])
        view(f'/tmp/m/shaqum_{what}.png',E,T_,36 if what=='hero' else 46,(1500*k,1000*k),24)
    else:
        heaven('#cfd6dc','#a9b6c4',(42,30),3.2,amb=.85); build(M,SW,(1,-.06,-.02)); print('triangles',M.tris,M.build('shaqum')); ship((30,-32,-16.),180); view('/tmp/m/shaqum_side.png',(3,-150,26),(3,0,1),42,(1500*k,760*k),24)
    print(round(time.time()-t0))
