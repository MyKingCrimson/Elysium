"""The drake that ate four rivals in one winter. Ivory and ink is its own body; each rival kept a tail, a horn, a throat slit and a part of the wing, in its own colour."""
import sys; sys.path.insert(0,'/tmp/o1')
from kit3 import *
INK,INK2,IV,IV2,SAND=[hx(c) for c in ('#191c22','#2b3038','#f1e7d3','#d9c9ab','#a98d68')]
EYE=hx('#ffab1f'); RIV=[hx(c) for c in ('#b23a26','#3c6c96','#4c8671','#c98a2e')]; RIVD=[hx(c) for c in ('#641d18','#1f3f5e','#28503f','#7d4c17')]; RIVG=[hx(c) for c in ('#ff7448','#6cc4ff','#7cf0ad','#ffc95a')]
def sel(base,*layers):
    """paint layers: (mask, colour, glow)"""
    n=len(layers[0][0]); c=np.array(np.broadcast_to(base,(n,3))); g=np.zeros(n)
    for m,col,gl in layers: c[m]=col if np.ndim(col)==1 else col[m]; g[m]=gl
    return c,g
def rot(yaw,pitch,roll=0):
    y,p,r=[math.radians(a) for a in (yaw,pitch,roll)]; cy,sy,cp,sp,cr,sr=math.cos(y),math.sin(y),math.cos(p),math.sin(p),math.cos(r),math.sin(r)
    return np.array([[cy,-sy,0],[sy,cy,0],[0,0,1]])@np.array([[cp,0,-sp],[0,1,0],[sp,0,cp]])@np.array([[1,0,0],[0,cr,-sr],[0,sr,cr]])
SPINE=[(-9.2,0,9.9,1.0),(-7.2,0,10.0,1.75),(-4.2,0,10.5,1.45),(-1.0,0,10.7,1.75),(2.4,0,10.7,2.4),(5.2,0,11.2,2.6),(7.4,0,12.9,2.05),(9.0,-.1,15.4,1.5),(10.9,-.4,17.4,1.2),(13.3,-1.0,18.1,1.05),(15.5,-1.7,17.0,1.0),(16.9,-2.2,15.3,.95)]
HP=V(17.3,-2.4,14.7); HR=rot(-20,-34)
LEGS=[ # shoulder, elbow, wrist, ankle ; radii
 dict(j=[(5.4,1.7,11.2),(3.4,2.9,7.3),(6.6,3.0,3.6),(6.9,3.0,1.1)],r=(1.9,1.05,.6,.5),f=1),
 dict(j=[(5.2,-1.7,11.2),(2.0,-2.9,7.5),(3.2,-3.0,3.6),(2.6,-3.0,1.1)],r=(1.9,1.05,.6,.5),f=1),
 dict(j=[(-6.8,1.4,10.0),(-5.2,2.7,6.3),(-10.4,2.8,4.2),(-10.0,2.8,1.1)],r=(2.05,1.2,.58,.5),f=0),
 dict(j=[(-6.6,-1.4,10.0),(-3.4,-2.7,6.4),(-7.8,-2.8,3.9),(-6.6,-2.8,1.1)],r=(2.05,1.2,.58,.5),f=0)]
def paths(p,rows):
    """nearest place on a path: (length share, distance in radii)"""
    R=np.asarray(rows,float); best=np.full(len(p),9e9); U=np.zeros(len(p)); k=len(R)-1
    for i in range(k):
        a,b=R[i],R[i+1]; d=b[:3]-a[:3]; t=np.clip((p-a[:3])@d/(d@d),0,1); q=np.linalg.norm(p-a[:3]-t[:,None]*d,axis=1)/(a[3]+(b[3]-a[3])*t); m=q<best; best[m]=q[m]; U[m]=(i+t[m])/k
    return U,best
def glide(p,R):
    """like paths, but the place slides evenly along the curve, so painted edges stay clean"""
    u=np.linspace(0,1,len(R)); U=np.zeros(len(p)); B=np.zeros(len(p))
    for i in range(0,len(p),40000):
        q=np.linalg.norm(p[i:i+40000,None]-R[None,:,:3],axis=2)/R[None,:,3]; b=q.min(1); w=np.exp(-(q-b[:,None])/.012); U[i:i+40000]=(w*u).sum(1)/w.sum(1); B[i:i+40000]=b
    return U,B
def build(M):
    # ---- one skin for body, neck and legs
    c=Clay((-12.5,-5.5,-.3),(18.6,5.5,20.6),.17); sp=curve(SPINE,26); c.chain(sp,.5)
    c.ball((4.6,0,9.7),(2.9,1.75,2.5),1.2); c.ball((8.0,0,12.2),(1.3,1.0,1.6),1.); c.ball((1.4,0,9.9),(2.6,1.9,2.1),1.)
    for l in LEGS:
        j=[V(*a) for a in l['j']]; r=l['r']; sy=np.sign(j[0][1]); mid=(j[0]+j[1])/2+(V(.5,0,0) if l['f'] else V(-.5,0,0))
        c.ball(j[0]+V(0,sy*.35,-.3),(1.75,1.0,2.4) if l['f'] else (2.2,1.05,2.3),.7)
        c.chain([(*j[0],r[0]*.72),(*mid,r[0]*.74),(*j[1],r[1]*.78)],.6); m2=(j[1]*.62+j[2]*.38)+(V(-.15,0,0) if l['f'] else V(.1,0,-.25)); c.chain([(*j[1],r[1]*.78),(*m2,r[1]*.8),(*j[2],r[2])],.45)
        c.ball(j[2],(r[2]*1.2,)*3,.3); c.chain([(*j[2],r[2]*.92),(*j[3],r[3])],.3); f=j[3]*V(1,1,0)
        for a in (-26,0,26): d=V(math.cos(math.radians(a)),math.sin(math.radians(a)),0); c.chain([(*(f+V(0,0,.75)),.5),(*(f+d*1.0+V(0,0,.62)),.4),(*(f+d*1.75+V(0,0,.36)),.34)],.25)
        c.chain([(*(f+V(0,0,.8)),.42),(*(f+V(-.95,0,.42)),.26)],.25)
    c.mix(-(c.X[...,2]-.02),.05,True) if False else None
    T,S=c.light(4200); Lrows=[[(*a,b) for a,b in zip(l['j'],l['r'])] for l in LEGS]; sf=curve(SPINE,120)
    def skin(p,x,n):
        u,ds=glide(p,sf); w=wob(p,.55); rr=np.interp(u*119,np.arange(120),sf[:,3])
        T0=unit(np.gradient(sf[:,:3],axis=0)); T_=unit(np.stack([np.interp(u*119,np.arange(120),T0[:,i]) for i in range(3)],1)); up=unit(V(0,0,1)-T_*T_[:,2:3]); C_=np.stack([np.interp(u*119,np.arange(120),sf[:,i]) for i in range(3)],1); rel=p-C_; h=(rel*up).sum(1)/rr; sd=np.abs(rel[:,1])/rr
        L=u*52.; back=h>.42+.16*w; tri=np.abs(((L+1.3*h)/2.5)%1-.5)*2                                              # saddle of ink, its edge runs down in teeth
        teeth=(h>.42-1.15*np.clip(1-tri*1.55,0,1)**1.3*(1+.25*w))&(h>-.65); belly=h<-.62
        lay=[(belly,IV2,0),(teeth,INK,0),(back,INK,0),((h>.50+.16*w)&(h<.585+.16*w),SAND,0)]
        dots=(np.hypot((((L+1.3*h)/2.5+.5)%1-.5)*2.5,(h+.02)*rr*.8)<.27)&(sd>.4); lay.append((dots,INK2,0))
        # throat: four slits, one voice each
        for k in range(4):
            uc=.735+.036*k; m=(np.abs(u-uc+.018*(h+.2))<.0105*np.clip(1.25-np.abs(h+.12)*1.5,0,1))&(sd>.3); rim=(np.abs(u-uc+.018*(h+.2))<.0175*np.clip(1.3-np.abs(h+.12)*1.35,0,1))&(sd>.3); lay+=[(rim,INK,0),(m,RIVG[k],1)]
        ld=np.full(len(p),9.); lu=np.zeros(len(p)); li=np.zeros(len(p),int)
        for i,rws in enumerate(Lrows): a,b=paths(p,rws); m=b<ld; ld[m]=b[m]; lu[m]=a[m]; li[m]=i
        leg=(lu>.10)&(p[:,2]<9.4+.6*w)&((ld<ds*1.25)|(p[:,2]<7.2)); edge=p[:,2]+1.0*np.abs(((p[:,0]*1.1+p[:,1]*.4)%1.3)/1.3-.5)*2
        low=leg&(edge<6.9); ctr=np.array([l['j'][0] for l in LEGS])+V(-.1,0,-.5); q=p-ctr[li]; tx=q[:,0]*.90+q[:,2]*.42; tz=q[:,2]*.90-q[:,0]*.42; ring=lambda r,wd,cx,cz,g0,gw:(np.abs(np.hypot((tx-cx)*1.18,(tz-cz)*.80)+.10*wob(p,1.1)-r)<wd*(.55+.45*np.sin(np.arctan2(tz,tx)-g0)**2))&(np.abs((np.arctan2(tz,tx)-g0+np.pi)%(2*np.pi)-np.pi)>gw); rg=np.hypot(tx*1.18,(tz+.35)*.80); core=np.hypot((tx-.25)*1.5,(tz-.75)*.62)<.30; band=(sd>.45)&(ring(.78,.17,.18,.5,-1.2,.45)|ring(1.40,.22,.05,.1,2.4,.6)|ring(2.05,.26,-.1,-.3,.5,.75)); core=core&(sd>.45)&(p[:,0]<7.6)&(u<.62)
        lay+=[((leg&(p[:,2]<9.4))|((sd>.45)&(rg<2.55)&(p[:,0]<7.6)&(u<.62)),IV,0),(band&(p[:,0]<7.6)&(u<.62),INK,0),(core,RIVG[3],1),(low,INK,0),(low&(np.abs(edge-6.55)<.13),SAND,0)]
        for i in range(4): lay.append((leg&(li==i)&(np.abs(p[:,2]-3.0-.25*np.abs(wob(p,1.4)))<.2),RIV[i],0))    # an anklet per rival: that limb is theirs
        return sel(IV,*lay)
    M.add(T,skin,None,S)
    def claw(b,d,L,r): tube(M,[(*b,r),(*(b+d*L*.55+V(0,0,.1)),r*.75),(*(b+d*L+V(0,0,-.32)),.02)],lambda p,x,n:sel(IV,(x[:,0]<.3,INK2,0)),4,5)
    for l in LEGS:
        f=V(*l['j'][3])*V(1,1,0)
        for a in (-26,0,26): d=V(math.cos(math.radians(a)),math.sin(math.radians(a)),0); claw(f+d*1.8+V(0,0,.42),d,1.25,.27)
        claw(f+V(-1.0,0,.42),V(-1,0,0),.8,.2)
    # ---- head: short deep mask with a hooked nose, four horns swept back as one crest
    W=lambda q: HP+np.asarray(q,float)@HR.T
    h=Clay((-1.6,-2.0,-2.2),(6.2,2.0,2.2),.085)
    h.ball((.3,0,.05),(1.45,1.12,1.25),.4); h.cone((.6,0,.2),(4.2,0,-.1),1.05,.5,.35,sq=(1,.82,1)); h.cone((3.9,0,.05),(4.9,0,-.28),.5,.26,.25); h.cone((4.8,0,-.25),(5.05,0,-.85),.24,.07,.15)
    for sy in (1,-1):
        h.cone((.4,sy*.86,.78),(2.35,sy*.58,.62),.30,.17,.16); h.ball((.35,sy*.84,-.35),(.95,.36,.62),.3); h.ball((1.65,sy*.86,.22),(.55,.2,.3),.12,cut=True); h.cone((2.4,sy*.42,.36),(4.2,sy*.24,.22),.2,.14,.2)
    h.cone((.2,0,-.75),(3.0,0,-.86),.62,.42,.3,sq=(1,.95,1)); h.cone((3.0,0,-.86),(4.35,0,-.72),.42,.24,.25); h.cone((3.3,0,-1.0),(3.0,0,-1.75),.3,.06,.2)
    T2,S2=h.light(1500); Tw=W(T2); Sw=S2@HR.T
    def face(p,x,n):
        q=(p-HP)@HR; X,Y,Z=q.T; a=np.abs(Y); lip=-.47-.05*np.sin(X*2.1)-.10*np.clip(X-3.6,0,2); w=wob(q,2.2)
        jaw=Z<lip; ex=(X-1.72)*.97+(Z-.27)*.2; ez=(Z-.27)*.97-(X-1.72)*.2; side=a>.35; al=np.abs(ex)/.52; eye=side&(np.abs(ez)<.235*np.clip(1-al**2,0,1)); soc=side&(np.abs(ez+.02)<.40*np.clip(1-(np.abs(ex-.02)/.86)**2,0,1)); pup=eye&(np.abs(ez)<.06)&(np.abs(ex)<.30)
        streak=side&(X<1.4)&(np.abs(Z-.27-.32*(1.4-X))<.20*np.clip((X+1.2)/2.2,0,1)+.03); tear=side&(X>1.9)&(np.abs(Z-.10+.13*(X-1.9))<.13*np.clip(1-(X-1.9)/1.9,0,1))
        crown=(a<.17+.13*np.sin(X*3.2)**2)&(Z>.1)&(X<3.6); nose=(X>4.25+.25*w)&~jaw; nos=side*0+((np.hypot((X-4.25)*.8,(Z-.12)*1.3)<.12)&(a>.12)).astype(int)
        lay=[(X<-.55+.2*w,INK,0),(jaw,INK,0),(jaw&(np.abs(((X+.6*(Z+1))/.62)%1-.5)<.16)&(Z<-.72)&(X<3.4),SAND,0),(crown,INK,0),(nose,INK,0),(streak,INK,0),(tear,INK,0),(np.abs(Z-lip)<.045,INK*.35,0),(nos==1,INK*.2,0),(soc,INK*.6,0),(eye,EYE,1),(pup,INK*.25,0)]
        return sel(IV,*lay)
    M.add(Tw,face,None,Sw,cell=.045)
    HN=[((.75,.42,.55),(-.3,.62,1.05),(-2.4,1.05,2.1),(-5.0,1.35,2.5),(-7.6,1.25,3.7)),((.75,-.42,.55),(-.3,-.62,1.05),(-2.4,-1.05,2.1),(-5.0,-1.35,2.5),(-7.6,-1.25,3.7)),((.5,.55,.15),(-.55,.98,.4),(-2.3,1.85,.75),(-4.2,2.3,.7),(-6.0,2.3,1.4)),((.5,-.55,.15),(-.55,-.98,.4),(-2.3,-1.85,.75),(-4.2,-2.3,.7),(-6.0,-2.3,1.4))]
    for k,hn in enumerate(HN):
        tube(M,[(*W(p_),r_) for p_,r_ in zip(hn,(.34,.40,.34,.22,.02))],lambda p,x,n,k=k:sel(INK,(x[:,0]>.46,IV,0),(np.abs(x[:,0]-.47)<.035,RIV[k],0),(np.abs(x[:,0]-.40)<.012,RIV[k],0),((x[:,0]>.55)&(np.abs((x[:,0]*13)%1-.5)<.1)&(x[:,0]<.85),IV2*.75,0)),11,7,cell=.09)
    for sy in (1,-1):
        for X0,L in ((4.45,.5),(3.75,.85),(3.2,.45),(2.7,.55)): b=V(X0,sy*np.interp(X0,[2.4,4.6],[.62,.27]),-.5); tube(M,[(*W(b),.14),(*W(b+V(-.05,sy*.03,-L)),.01)],lambda p,x,n:sel(IV,(x[:,0]<-1,IV,0)),3,5)
        for m,(dz,L) in enumerate(((-.05,2.3),(-.5,2.0),(-.95,1.6))): leaf(M,W((-.35,sy*.85,dz)),HR@V(-1,sy*.62,-.18-.28*m),HR@V(.25,0,1),L,.75,lambda u,v,p:sel(INK,(u>.52+.2*np.abs(v),IV,0),((np.abs(v)<.1)&(u>.3),SAND,0)),bend=.05*sy)
    # ---- mane: overlapping blades from crown to withers, a pale ruff under the chest
    t_=unit(np.gradient(sp[:,:3],axis=0)); fine=curve(SPINE,60)
    tf=unit(np.gradient(fine[:,:3],axis=0)); edge=lambda u,v:np.abs(v)*.16
    for i in range(6,58,2):
        c0,r0,tt=fine[i,:3],fine[i,3],tf[i]; up=unit(V(0,0,1)-tt*tt[2]); s0=np.cross(tt,up); neck=np.clip((i-27)/10,0,1)*np.clip((62-i)/9,0,1); L=1.3+2.2*neck
        for ang in ((-26,26) if neck>.15 else (0,)):
            a=math.radians(ang); o=up*math.cos(a)+s0*math.sin(a); leaf(M,c0+o*r0*.86,o*.62-tt*(1.0),(tt+o*.62) if ang==0 else np.cross(o*.62-tt,o),L*(1.12 if i%4 else .85),.95+.55*neck,lambda u,v,p:sel(INK,((u>.6+.18*np.abs(v)),IV,0),(np.abs(u-.6-.18*np.abs(v))<.045,SAND,0)),bend=-.10)
    for i in range(33,50,1):
        c0,r0,tt=fine[i,:3],fine[i,3],tf[i]; dn=-unit(V(0,0,1)-tt*tt[2]); s0=np.cross(tt,dn); a=math.radians((-34,0,34,-14,16)[i%5]); o=dn*math.cos(a)+s0*math.sin(a)
        if i<45: leaf(M,c0+o*r0*.86,o*.5-tt*.8+V(0,0,-.75),s0,2.3*(1-.022*(i-33)),.95,lambda u,v,p:sel(IV,(u>.72+.15*np.abs(v),SAND,0),((np.abs(v)<.09)&(u>.15)&(u<.7),IV2*.8,0)),bend=.10)
    # ---- four tails, four memories
    TL=[[(-8.6,.7,10.2,.95),(-13,2.6,10.4,.8),(-18.5,6.2,12.6,.62),(-23,8.4,17.0,.45),(-24.5,7.6,22.0,.24)],
        [(-8.8,-.2,10.6,.95),(-13.5,-.3,12.6,.8),(-18.8,.4,16.8,.6),(-24.5,.6,19.8,.42),(-30.5,-.4,19.4,.22)],
        [(-8.8,.2,9.8,.95),(-14,.8,8.8,.8),(-20.5,2.0,8.4,.62),(-27,2.4,10.6,.44),(-32.5,1.0,14.0,.22)],
        [(-8.6,-.7,10.0,.95),(-13,-2.9,8.6,.8),(-19,-6.0,6.0,.62),(-25.5,-7.2,5.0,.44),(-31.5,-5.6,7.0,.22)]]
    def tailp(k):
        def f(p,x,n):
            u,v=x.T; d=np.minimum(v,1-v)*2; L=u*24
            if k==0: pat=(np.abs(((L+2.2*d)/1.5)%1-.5)<.2)                       # flame chevrons
            elif k==1: pat=np.hypot(((L/1.35)%1-.5)*1.35,(d-.5)*1.9)<.36          # moons
            elif k==2: pat=np.abs((L/1.0)%1-.5)<.20                               # rings
            else: pat=np.abs(((L-1.6*np.abs(d-.5)*2)/1.7)%1-.5)<.16               # teeth
            start=.30+.10*np.sin(v*6*np.pi)**2; own=u<start; bod=RIV[k]
            return sel(bod,(d>.72,RIVD[k],0),(pat,RIVD[k],0),(own,INK,0),(own&(d>.62),IV,0),(np.abs(u-start)<.016,IV,0),(np.zeros(len(u),bool),IV,0))
        return f
    def tip(k,P,t,N,S):
        b,d=P[-1]-t[-1]*.4,t[-1]; n_,s_=N[-1],S[-1]; two=lambda u,v,p:sel(RIVD[k],(u>.30+.25*np.abs(v),RIV[k],0),(u>.74+.12*np.abs(v),IV,0),((np.abs(v)<.10)&(u>.1)&(u<.8),RIVG[k],1))
        if k==0:                                                                  # a flame: three long tongues
            for a,L in ((0,6.2),(.55,4.6),(-.55,4.4),(1.0,2.9),(-1.0,2.7)): leaf(M,b,d+n_*a,n_-d*a,L,1.25,two,bend=.07)
        elif k==1:                                                                # a broad fan
            for a in np.linspace(-1.15,1.15,7): leaf(M,b,d*math.cos(a)+n_*math.sin(a),n_*math.cos(a)-d*math.sin(a),4.9-1.1*abs(a),1.5,two,shape=(.18,.55,1.,.8,0))
        elif k==2:                                                                # a saw blade
            leaf(M,b,d,n_,6.6,1.7,two,shape=(.5,1.,.9,.6,0))
            for i in range(4): leaf(M,b+d*(.9+1.15*i),d*.6+n_,d,1.7-.2*i,.95,two); leaf(M,b+d*(.9+1.15*i),d*.6-n_,d,1.7-.2*i,.95,two)
        else:                                                                     # a hooked grapnel
            for s2 in (n_,-n_,s_,-s_): tube(M,[(*b,.3),(*(b+d*1.5+s2*1.2),.34),(*(b+d*2.9+s2*1.5),.24),(*(b+d*3.7+s2*.6),.02)],lambda p,x,n:sel(RIV[3],(x[:,0]>.62,IV,0),(x[:,0]<.2,RIVD[3],0)),6,5)
    for k,tl in enumerate(TL):
        P,t,N,S=tube(M,tl,tailp(k),17,8,cell=.11); tip(k,P,t,N,S)
        for i in range(2,15): leaf(M,P[i]+N[i]*np.interp(i,[0,16],[.8,.2]),N[i]*.8+t[i]*1.0,t[i],1.75-.05*i,.8,(lambda u,v,p,i=i,k=k:sel(INK if i<6 else RIVD[k],(u>.55+.15*np.abs(v),IV,0))))
    # ---- wings: each finger belongs to one rival, and looks at you
    for sy in (1,-1):
        A=lambda *p: V(p[0],sy*p[1],p[2]); sh,el,wr=A(3.8,1.7,12.6),A(-1.2,5.2,17.4),A(4.6,8.0,23.0); tips=[A(1.5,13.5,37.5),A(-10.5,16.5,34.5),A(-18.5,15.5,27.0),A(-19.5,11.0,18.5)]; att=A(-4.6,1.2,11.4)
        armp=lambda p,x,n: sel(INK,((np.abs(x[:,1]-.5)<.17+.05*np.sin(x[:,0]*30)),IV,0),(np.abs(np.abs(x[:,1]-.5)-.17-.05*np.sin(x[:,0]*30))<.018,SAND,0))
        tube(M,[(*(sh-A(-1.4,1.0,1.2)),1.35),(*sh,1.25),(*((sh+el)/2+A(.2,.1,.5)),.95),(*el,.66)],armp,7,7); tube(M,[(*el,.68),(*((el+wr)/2+A(-.3,.2,.3)),.62),(*wr,.5)],armp,6,7)
        for d_,L in ((A(.9,.1,.8),2.0),(A(1.,-.3,.1),1.5)): claw(wr,unit(d_),L,.3)
        fing=[]
        for k,tp in enumerate(tips):
            bow=A(1.2,.6,1.6); ctl=[(*wr,.36),(*(wr+(tp-wr)*.36+bow),.27),(*(wr+(tp-wr)*.72+bow*.7),.17),(*tp,.02)]; tube(M,ctl,lambda p,x,n,k=k:sel(INK,(x[:,0]>.55,RIVD[k],0),(x[:,0]>.9,IV,0)),10,5); fing.append(lambda u,c=curve(ctl,60)[:,:3]:np.stack([np.interp(u*59,np.arange(60),c[:,i]) for i in range(3)],-1))
        inner=lambda u: el+(att-el)*u[...,None]
        for k in range(4):
            a,b=fing[k],(fing[k+1] if k<3 else inner); ru,rv=9,5; U,Vv=np.meshgrid(np.linspace(0,1,ru),np.linspace(0,1,rv),indexing='ij'); lim=1-(.30 if k<3 else .16)*np.sin(np.pi*Vv)**.8; uu=U*lim*.97
            Q=a(uu)*(1-Vv)[...,None]+b(uu)*Vv[...,None]; nrm=unit(np.cross(tips[k]-wr,(tips[k+1] if k<3 else att)-wr)); Q=Q+nrm*(.9*np.sin(np.pi*Vv)*U)[...,None]*sy
            def mem(p,x,n,k=k):
                u,v,z=x.T; w=wob(p,.7,k); m=np.abs(v-.5)*2; hem=u>.80+.05*m; hem2=u>.93
                roots=u<.30+.16*m+.03*w; ribs=(np.abs(((v*5)+.25*np.sin(u*7))%1-.5)<.055)&(u>.3)&(u<.80); cx,cy=(z-.47)*13,(v-.5)*(8.5 if k<3 else 6); al=np.clip(1-(cy/1.95)**2,0,1); rim=np.abs(cx)<1.75*al; iris=np.abs(cx)<1.15*al; pup=(np.abs(cx)<.30)&(np.abs(cy)<1.05)
                return sel(IV,(ribs,IV2*.85,0),(roots,INK,0),(np.abs(u-(.30+.16*m+.03*w))<.012,SAND,0),(hem,RIV[k],0),(hem2,RIVD[k],0),((np.abs(((v*9))%1-.5)<.12)&hem&~hem2,RIVD[k],0),(rim,INK,0),(iris,RIV[k],0),(pup,INK*.4,0))
            M.grid(Q,np.stack([U,Vv,uu],-1),mem,both=True,cell=.09,soft=True)
def scene():
    G=Mesh(); g=70; xs=np.linspace(-400,400,5); 
    def grass(p,x,n): w=wob(p,.045); return sel(hx('#6f9a4a'),(w>.18,hx('#7aa651'),0),(w<-.35,hx('#648f45'),0))
    G.grid(np.stack(np.meshgrid(xs,xs,[0],indexing='ij'),-1)[:,:,0],np.zeros((5,5,2)),grass,cell=8); rng=np.random.default_rng(4)
    for (x,y,r) in ((-46,40,9),(-66,58,14),(30,62,11),(58,48,7),(-20,80,12),(-90,20,10),(-38,-46,5)):
        c=Clay((-r*1.3,)*3,(r*1.3,)*3,r/9); c.ball((0,0,0),(r,r*.8,r*.75),.5)
        for _ in range(7): d=unit(rng.normal(size=3)); c.F=np.maximum(c.F,c.X@d.astype('f')-r*rng.uniform(.45,.7))
        T,S=c.light(90); G.add(T+V(x,y,r*.1),lambda p,x_,n:sel(hx('#7f8890'),(n[:,2]>.6,hx('#9aa3a6'),0)),cell=3)
    G.build('ground')
def player(at,yaw):
    G=Mesh(); R=rot(yaw,0); B=lambda c,s,col: box(G,at+R@V(*c),s,hx(col),R)
    for y in (-.5,.5): B((0,y,1),(.98,.98,2),'#31405a')
    B((0,0,3),(1,2,2),'#8c3f33'); B((0,0,4.6),(1.2,1.2,1.2),'#d9ab84'); B((-.06,0,5.05),(1.35,1.35,.5),'#4a3222')
    for y in (-1.5,1.5): B((0,y,3),(.98,.98,2),'#d9ab84')
    for y in (-.25,.25): B((.61,y,4.65),(.03,.14,.24),'#1c1c1c')
    G.build('player')
VIEWS=[((46,-54,10),(-5,0,17.0),36.5,(1500,1000)),((-4,-104,12),(-7,0,18.5),58,(1500,1000)),((29,-15,12.5),(16.6,-2.2,15.2),50,(1000,1000)),((-58,-46,24),(-8,0,17.2),38,(1500,1000)),((72,3,10),(0,0,18.5),42,(1000,1000))]
if __name__=='__main__':
    import time; t0=time.time(); stage(); M=Mesh(); build(M); print('creature triangles',M.tris,'pieces',M.build('drake'),round(time.time()-t0)); scene(); player(V(23.5,-6.5,0),160)
    sc=float(sys.argv[1]); 
    for k in map(int,sys.argv[2:]): p,l,f,r=VIEWS[k]; shoot(f'/tmp/o1/v{k}.png',p,l,f,(int(r[0]*sc),int(r[1]*sc)),28); print('view',k,round(time.time()-t0))
