"""Shaqum, the White Silence. A bobbit worm of the northern ice, 22,000 studs of him and no thicker than a lane. The real one buries itself in the sea floor
and leaves only the trap showing; he lies under the ice sheet and comes up through it. No skull and no throwing jaw: rings, bristles, five feelers, and two pairs of
sickles that stand open to the sides."""
from lk import *
from lotan import ray
from scipy.spatial import cKDTree
WH=ramp('#161a26 #343b50 #5b6478 #8790a0 #b3bac2 #d3d7d8 #f0f0ea'); FL=ramp('#1c1622 #3b2c42 #67506a #94798c #c0a7ae #e6d5d2'); HORN=ramp('#101014 #26252b #4a464a #857c74 #c4b9a4 #efe6d2'); ICE=ramp('#10181f #26333c #465660 #6f7f87 #93a0a5 #b0b9bb #c6ccce')
SEA_=[hx('#6a4f8e'),hx('#3f6f8c'),hx('#4f8f82')]
R0=3.9; RING=1.55
def Rof(L): return lambda s:R0*np.interp(s,[0,2,6,14,L*.55,L*.8,L*.95,L],[1.10,1.04,.96,1.,1.,.78,.42,.06])
def sec(a,s):
    c,n=np.cos(a),np.sin(a); ab=np.minimum(a,2*np.pi-a); u=(s/RING)%1; puff=np.sin(np.pi*u)**.5; f=.90+.13*puff+.06*np.exp(-((ab-1.62)/.24)**2)*puff; return n*f*1.12,np.where(c<-.70,-.70+(c+.70)*.40,c)*f*.96
def hide(R):
    """dark on the back, pale under it, every ring wet and glassy with a faint play of oil colours; the fourth ring is white, as on the real one"""
    def f(p,x,n):
        s,v=x.T; ab=np.minimum(v,1-v)*2*np.pi; w=wob(p,.28); w2=wob(p,.9,2); w3=wob(p,2.2,1); u=(s/RING)%1; k=np.floor(s/RING); rk=np.abs(np.sin(k*12.9898)*43.758)%1
        t=.30+.30*ss(.5,2.3,ab+.15*w)+.06*w2+.05*(rk-.5); t+=.22*np.exp(-((u-.42)/.11)**2)*ss(1.5,.4,np.abs(ab-.75)); t-=.12*(w2+.6*w3>.75); c=tone(WH,t)
        h=(s*.11+ab*.55+.35*w+.25*rk)%1*3; i=h.astype(int)%3; q=ss(0,1,h%1)[:,None]; S=np.array(SEA_); c=c*(1-.34)+(S[i]*(1-q)+S[(i+1)%3]*q)*(.55+.9*t)[:,None]*.34
        d=((np.sin(k*3.1+np.floor(ab*7)*5.7)*917.)%1>.62)&(np.hypot(u-.5,((ab*7)%1-.5)*.8)<.17)&(ab<1.35); c[d]=tone(WH,.80+0*u)[d]
        wh=(k==3); c[wh]=tone(WH,.84+.05*w2-.10*(ab<.3))[wh]; sm=(u<.09)|(u>.94); c[sm]=WH[0]*.8; fr=((u<.20+.10*w3)|(u>.84-.10*w3))&(w2+.4*w3>-.05)&(ab<2.0)&(s>5); c[fr]=tone(WH,.90+.06*w3)[fr]; ol=(wob(p,.42,7)+.35*w3>.95)&(ab<1.6)&(s>6); c[ol]=tone(WH,.80+.10*w3)[ol]; return c,np.zeros(len(p))
    return f
DRY=0
def bristles(M,T,s0,s1,see=None,step=1):
    """on both sides of every ring a fleshy foot, a gill like a torn feather and a fan of stiff bristles; the wave of a stride runs along them"""
    for i,s in enumerate(np.arange(s0,s1,RING*step)):
        s=s+RING*.5; P,t,N,S,r=T.at(s); far=1.
        if P[2]<-2.5 and not DRY: continue
        if see is not None:
            d=np.linalg.norm(P-see); far=ss(190,60,d)
            if d>230: continue
        k=r/R0*np.interp(s,[0,10],[.6,1.])
        for sd in (1,-1):
            ph=math.sin(i*.42+(0 if sd>0 else 2.6)); o=unit(-N*.10+S*sd); b=P+o*r*1.02; d=unit(o+t*.55*ph-N*.12); q=b+d*1.25*k
            limb(M,[(*(b-o*.6),.62*k),(*(b+d*.6*k),.50*k),(*q,.28*k),(*(q+d*.4*k),.04)],lambda p,u,h,n:(tone(FL,.30+.35*u-.12*(h<.4)),np.zeros(len(p))),6,6,.16)
            for j in range(5 if far>.5 else 3):
                f=unit(d+N*(.40*(j-2)*.6-.06)+t*(.35*ph+.12*math.sin(j*2.1+i))); L=(2.6,4.0,5.0,4.2,2.7)[j]*k*(1+.25*math.sin(i*1.7+j*2.3)); e=q-d*.2*k; limb(M,[(*e,.085*k),(*(e+f*L*.6-N*.08*L),.060*k),(*(e+f*L-N*.16*L),.010)],lambda p,u,h,n:(tone(HORN,.45+.45*u),np.zeros(len(p))),4,4,.2)
            if s>7 and far>.4: g_=P+unit(N*.55+S*sd)*r; m=unit(N*.6+S*sd*.8-t*.5); limb(M,[(*g_,.22*k),(*(g_+m*1.2*k),.17*k),(*(g_+m*2.3*k-t*.7),.02)],lambda p,u,h,n:(tone(FL,.18+.30*u),np.zeros(len(p))),6,5,.16)
def head(M,X,open_=1.):
    """there is no face: the last ring turns inside out into a lip, and the trap stands in it"""
    an=np.linspace(0,2*np.pi,56,endpoint=False); pf=[(-.35,1.06),(.05,1.20),(.42,1.30),(.72,1.24),(.86,1.06),(.74,.88),(.35,.74),(-.4,.62),(-1.3,.52)]
    Q=np.array([[X(V(x+.07*math.sin(5*a+1)*(i in(3,4)),math.sin(a)*r_*1.10*(1+.03*math.sin(9*a)*(i>1)),math.cos(a)*r_*(.98 if math.cos(a)>0 else .86))) for a in an] for i,(x,r_) in enumerate(pf)]); UV=np.stack(np.meshgrid(np.linspace(0,1,len(pf)),an/(2*np.pi),indexing='ij'),-1)
    def lip(p,x,n): u,v=x.T; w=wob(p,.7); w2=wob(p,2.,2); fo=tri(v*30+.35*w); c=tone(WH,.42+.12*w2-.18*(fo>.80)); i=u>.44; c[i]=tone(FL,.62-.75*(u-.44)/.56*1.2+.08*w2-.16*(fo>.72))[i]; e=np.abs(u-.44)<.035; c[e]=tone(FL,.72+.1*w)[e]; return c*(1-.96*ss(.58,.86,u))[:,None],np.zeros(len(p))
    M.grid(Q,UV,lip,close=True,both=True,cell=.10,soft=True)
    G=Clay((-.8,-1.3,.2),(1.5,1.3,1.9),.055)
    for s in (1,-1): G.ball((.42,s*.36,1.10),(.68,.40,.34),.22); G.ball((-.15,s*.62,1.05),(.40,.36,.26),.25)
    put(M,G,520,X,lambda q,n,sh:((tone(WH,.40+.10*wob(q,3.)+.12*n[:,2]-.16*(np.abs(q[:,1])<.05)))*(1-.7*sh)[:,None],np.zeros(len(q))),.10)          # the two lobes the feelers grow from
    def band(p,u,h,n):                                                                       # bone grey on dark, no two bands alike, rubbed away in places
        q=u*9+.9*np.sin(u*7.3+p[:,0]*.05)+.5*np.sin(u*17.)+.45*wob(p,1.1); w=wob(p,2.6,3); t=np.where(tri(q)>.52,.66-.10*u,.12)+.06*w; t=np.where((wob(p,1.7,5)>.75),.24+.05*w,t); t-=.16*(np.abs(np.sin(u*95))<.16); return tone(WH,np.clip(t,.03,1)),np.zeros(len(p))
    for i,m in enumerate(([(.45,0,1.35),(.75,.10,2.3),(1.7,.3,3.2),(3.0,.25,3.5),(4.3,-.1,3.1)],[(.65,.55,1.22),(1.1,1.25,2.1),(2.4,2.1,2.6),(3.9,2.4,2.2),(5.2,2.1,1.5)],[(.65,-.55,1.22),(1.0,-1.35,2.0),(2.1,-2.4,2.6),(3.7,-3.0,2.5),(5.0,-2.9,1.8)],[(.25,.95,.95),(.5,2.1,1.4),(1.4,3.4,1.2),(2.7,4.1,.3),(4.0,4.0,-.6)],[(.25,-.95,.95),(.4,-2.2,1.3),(1.1,-3.6,.9),(2.2,-4.3,-.2),(3.4,-4.2,-1.2)])):
        cut=(1.,1.,.80,1.,.86)[i]; c=curve([(*X(q),k*X.k) for q,k in zip(m,(.185,.135,.100,.060,.008))],60)[:int(60*cut)]; limb(M,c[np.linspace(0,len(c)-1,9).astype(int)],band,38,8,.09)
        for j in range(5): k_=int(len(c)*(.22+.15*j+.03*math.sin(i*3+j*5))); P=c[k_,:3]; tooth(M,P-V(0,0,c[k_,3]*.6),V(.05*math.sin(j+i),0,-1),(.10+.16*abs(math.sin(i*2.3+j*1.9)))*X.k,.026*X.k,WH[6],WH[4],X.d(V(1,0,0)),.07)          # a little ice hangs from them
        if cut<1: P=c[-1,:3]; tg=unit(c[-1,:3]-c[-4,:3]); [tooth(M,P,unit(tg+V(math.sin(j*2.1),math.cos(j*2.1),0)*.4),.10*X.k,.03*X.k,WH[4],WH[1],V(0,0,1),.06) for j in range(3)]
                                                  # five banded feelers, soft, feeling the air over the ice
    sl=lambda p,u,h,n:(tone(FL,.55+.2*u-.2*(tri(u*5)>.8)),np.zeros(len(p)))
    for s in (1,-1):
        o=open_
        for big,pts,rr,nt,tl in ((1,((-.3,s*.72,.02),(.75,s*1.15,.04),(1.55,s*(1.35+1.05*o),.06),(2.75,s*(1.40+1.55*o),.02),(3.95,s*(1.05+1.35*o),-.04),(4.85,s*(.45+.95*o),-.10),(5.30,s*(-.05+.55*o),-.14)),(.34,.36,.44,.42,.33,.20,.015),10,.62),(0,((-.3,s*.50,-.40),(.55,s*.72,-.44),(1.15,s*(.75+.50*o),-.50),(1.95,s*(.70+.72*o),-.56),(2.65,s*(.40+.50*o),-.60),(2.98,s*(.02+.25*o),-.62)),(.20,.22,.27,.24,.16,.012),9,.34)):
            c=[(*X(q),a*X.k) for q,a in zip(pts,rr)]; limb(M,c,lambda p,u,h,n,big=big:(tone(HORN,(.10 if big else .22)+.34*u**2+.09*wob(p,1.1)+.16*(np.abs(h-.32)<.045)-.08*(tri(u*13+.4*wob(p,.8))>.84)),np.zeros(len(p))),44,12,.09,flat=.72)
            cv=curve(c,90)
            for i in range(nt):
                k=int(30+(54 if big else 50)*i/(nt-1)); P=cv[k,:3]; tg=unit(cv[k+1,:3]-cv[k-1,:3]); inn=X.d(V(-.25,-s,0)); inn=unit(inn-tg*(inn@tg)); l=tl*(1. if i%3==1 else .62)*(1-.035*i); tooth(M,P+inn*cv[k,3]*.60,unit(inn+tg*.30-X.d(V(0,0,1))*.06),l*X.k,.105*X.k*(1 if big else .7),HORN[5],HORN[2],tg,.07)
            limb(M,[(*X((-.5,s*.55,(-.02 if big else -.42))),.36*X.k*(1 if big else .7)),(*X((.35,s*(.86 if big else .60),(.02 if big else -.44))),.40*X.k*(1 if big else .68)),(*cv[24,:3],cv[24,3]*1.10),(*cv[31,:3],cv[31,3]*.6)],lambda p,u,h,n:(tone(FL,.40-.14*(tri(h*3+.3*wob(p,1.))>.7)+.10*u),np.zeros(len(p))),12,10,.09)                  # the muscle that shuts it
        limb(M,[(*X((.55,s*.42,-.82)),.20*X.k),(*X((1.15,s*.62,-1.05)),.17*X.k),(*X((1.55,s*.70,-1.0)),.05*X.k)],sl,8,7,.10)                               # a blunt palp below
    wet=lambda p,u,h,n:(np.tile(hx('#aab2ba'),(len(p),1)),np.zeros(len(p))); strands(M,np.array([X((x,.75+.35*x,-.05)) for x in (.6,1.1,1.6)]),np.array([X((x,-.75-.35*x,-.05)) for x in (.6,1.1,1.6)]),3,.026*X.k,.55,8,wet)
def build(M,ctl,look_,see=None,s1=None,step=1,back=None):
    L=spine(ctl,50)[1][-1]; R=Rof(L); T=Trunk(ctl,int(L/RING*5)+1,26,R,sec,up=V(-1,0,0) if abs(unit(V(*ctl[1])-V(*ctl[0]))[2])>.75 else V(0,0,1)); f_=hide(R); up_=np.where(((T.P[:,2]>-7)|bool(DRY))&(T.s<=(s1 or 1e9)))[0]
    for g in np.split(up_,np.where(np.diff(up_)>1)[0]+1):
        for a in range(0,len(g)-1,60):                                                         # finer near the eye, coarser far off
            h=g[a:a+61]; d=20 if see is None else np.linalg.norm(T.P[h]-see,axis=1).min()
            if len(h)>2: M.grid(T.Q[h],T.UV[h],f_,close=True,soft=True,cell=float(np.clip(.0030*d,.12,.5)))
    P,t,N,S,r=T.at(0); f=unit(V(*look_)); u=unit(N-f*(N@f)); u=u if back is None else unit(V(*back)-f*(V(*back)@f)); X=Xf(P+f*.25,np.stack([f,np.cross(u,f),u],1),R0*1.03); head(M,X); bristles(M,T,1.5,min(s1 or 1e9,T.L-6),see,step); T.X=X; return T
# ---------- the ice he hides in
def crossings(T,z=1.):
    d=T.P[:,2]-z; i=np.where(d[:-1]*d[1:]<0)[0]; return [(T.P[k,0],T.P[k,1],float(T.R(np.array([T.s[k]]))[0])) for k in i]
FROM=None                                                                     # films: the eye; a slab far from it needs fewer points
def slab(G,c,r,nrm,th,rng,f):
    n=rng.integers(4,7); a=np.linspace(0,2*np.pi,n,endpoint=False)+rng.uniform(-.35,.35,n); w=unit(nrm); e1=unit(np.cross(w,V(.3,.9,.1))); e2=np.cross(w,e1); q=c+(e1*np.cos(a)[:,None]+e2*np.sin(a)[:,None])*(r*rng.uniform(.65,1.25,n))[:,None]; b=q-w*th; T=[]; m,mb=q.mean(0),b.mean(0)
    for i in range(n): j=(i+1)%n; T+=[(m,q[i],q[j]),(mb,b[j],b[i]),(q[i],b[i],b[j]),(q[i],b[j],q[j])]
    G.add(np.array(T),lambda p,x,nn:f(p,nn,w),cell=.14 if FROM is None else max(.14,.0030*float(np.linalg.norm(np.asarray(c)[:2]-FROM[:2]))))
PL=None; PLW=1.
def plates(p,b):
    """where one plate of ice meets the next: straight breaks, large plates with smaller ones in between"""
    global PL
    if PL is None:
        g=np.random.default_rng(4); gx,gy=np.meshgrid(np.arange(-760,780,34.),np.arange(-190,1100,34.)); A=np.stack([gx.ravel(),gy.ravel()],1)+g.uniform(-15,15,(gx.size,2)); gx,gy=np.meshgrid(np.arange(-760,780,11.),np.arange(-190,1100,11.)); B=np.stack([gx.ravel(),gy.ravel()],1)+g.uniform(-5,5,(gx.size,2)); PL=(cKDTree(A),cKDTree(B),g.random(len(A)))
    q=p[:,:2]+.55*b[:,None]*V(1.,.6); far=np.hypot(p[:,0]-12,p[:,1]+96); d,i=PL[0].query(q,k=2); e,_=PL[1].query(q,k=2); return ((d[:,1]-d[:,0])<(.42+.0035*far)*PLW)|(((e[:,1]-e[:,0])<(.16+.0016*far)*PLW)&(PL[2][i[:,0]]>.62))
def icepaint(holes,tree=None,Ts=None,edge=None):
    def f(p,nn=None,w=None):
        side=np.zeros(len(p),bool) if nn is None else np.abs(nn@w)<.5; a=wob(p*V(1,1,.2),.05); b=wob(p*V(1,1,.2),.21,2); c_=wob(p,.9,1); t=.80+.05*a+.05*b+.03*c_; dr=wob(p*V(.35,1.3,1),.16,4); t+=.07*(dr>.5)
        cr=plates(p,b); t=np.where(cr&(nn is None),.50,t); t[side]=(.40+.10*b+.08*c_-.12*(tri(p[:,2]*1.3+.3*b)>.7))[side]
        for (x,y,r) in holes:
            u,v=p[:,0]-x,p[:,1]-y; q=np.hypot(u,v)/r; th=np.arctan2(v,u); ry=np.abs(np.sin(th*5.5+.7*np.sin(q*1.3)+x))<.05*np.clip(2.2-q*.28,0,1)
            if r<2: continue
            if nn is None: t=np.where(ry&(q<8),.34,t); t-=.16*ss(2.8,1.3,q)
        c=tone(ICE,np.clip(t,0,1))
        if tree is not None and nn is None:                                                    # his shadow through the ice: rings, bristles, fading as he goes deeper
            d,i=tree.query(p[:,:2],distance_upper_bound=16.); ok=np.isfinite(d); i=np.where(ok,i,0); z,s,r=Ts[i].T; d=np.where(ok,d,99.); br=.75*np.abs(np.sin(s*np.pi/RING*.5)); k=ss(r*1.22+br*3.2*(d>r)+.9,r*.86,d+.35*b)*np.where(d<r*1.15,1.,.55); k*=.93-.13*(((s/RING)%1)<.16); k*=ss(-15.,-4.,z)*ss(1.2,-.4,z)*np.interp(s,[0,60,540],[1.,1.,.55]); dk=PLW<1; c=c*(1-(.90 if dk else .80)*k)[:,None]+hx('#1b2b38')*((.40 if dk else .55)*k)[:,None]
        return c,np.zeros(len(p))
    return f
def holecut(p,holes):
    cut=np.zeros(len(p),bool)
    for (x,y,r) in holes: u,v=p[:,0]-x,p[:,1]-y; th=np.arctan2(v,u); cut|=np.hypot(u,v)<r*(1.45+.16*np.sin(th*5+x)+.10*np.sin(th*11+y))
    return cut
def burst(G,holes,f,seed=3,big=1.,see=None,T=None):
    """he comes from below: the sheet is lifted, torn into plates of every size, and what lay on it slides off his back"""
    rng=np.random.default_rng(seed)
    for h,(x,y,r) in enumerate(holes):
        far=1. if see is None else ss(260,60,math.hypot(x-see[0],y-see[1]))
        for ring,(n,q0,q1,e0_,e1_,s0,s1) in enumerate(((9,1.25,1.7,58,88,.9,2.5),(12,1.7,2.7,28,66,.7,1.9),(13,2.6,4.2,6,30,.5,1.4))):
            for i in range(int(n*(.5+.5*far))):
                a=2*np.pi*(i+rng.uniform(-.45,.45))/n+ring*.4+h; q=r*rng.uniform(q0,q1); o=V(math.cos(a),math.sin(a),0); el=math.radians(rng.uniform(e0_,e1_)); sz=r*rng.uniform(s0,s1)*rng.choice([.55,1.,1.])*big; tw=rng.normal(size=3)*.16; slab(G,V(x,y,1.6+sz*math.sin(el)*.50)+o*(q+sz*math.cos(el)*.3),sz,unit(V(-o[0]*math.sin(el),-o[1]*math.sin(el),math.cos(el))+tw),rng.uniform(.45,1.0),rng,f)
        for i in range(int(46*far)): a=rng.uniform(0,2*np.pi); q=r*rng.uniform(1.8,6.5); slab(G,V(x+q*math.cos(a),y+q*math.sin(a),1.3+1.6*max(0,1-q/r/5)),r*rng.uniform(.06,.30),unit(rng.normal(size=3)*.5+V(0,0,1)),.35,rng,f)
        if T is None or far<.35: continue
        k=int(np.argmin(np.hypot(T.P[:,0]-x,T.P[:,1]-y)+np.abs(T.P[:,2]-1)*.5)); up=1 if T.P[max(k-20,0),2]>T.P[k,2] else -1
        for i in range(34 if h==0 else 20):                                                   # plates and lumps still riding on him, or just off
            s=float(T.s[k])-up*rng.uniform(1,(34 if h==0 else 20)); s=max(s,7.); P,t,N,S,rr=T.at(s)
            if P[2]<1.5: continue
            U=V(0,0,1)-t*t[2]; U=unit(U+N*1e-3) if np.linalg.norm(U)>.35 else unit(N*rng.choice([-1,1])+S*rng.normal()); a=rng.normal()*.8; o=unit(U*math.cos(a)+np.cross(t,U)*math.sin(a)); off=rng.random()<.45; sz=rng.uniform(.35,2.1)*(.6 if off else 1); slab(G,P+o*(rr*1.02+(rng.uniform(1,4) if off else .15))-V(0,0,rng.uniform(1,7) if off else 0),sz,unit(o+rng.normal(size=3)*(.7 if off else .22)),rng.uniform(.25,.6),rng,f)
        for i in range(420 if h==0 else 200):                                                  # snow and splinters pouring down beside him
            s=float(T.s[k])-up*rng.uniform(0,32); s=max(s,6.); P,t,N,S,rr=T.at(s)
            if P[2]<2: continue
            sd=rng.choice([-1,1]); H=V(0,0,1); sidev=np.cross(t,H); sidev=unit(sidev) if np.linalg.norm(sidev)>.2 else S; q=P+sidev*sd*rr*rng.uniform(.8,1.5)+rng.normal(size=3)*.7; q[2]=rng.uniform(1.2,max(P[2],1.4)); slab(G,q,rng.uniform(.05,.24),unit(rng.normal(size=3)),.12,rng,f)
def shore(E,look,e0,holes,tree=None,Ts=None,seed=1,T=None):
    """the edge of the ice sheet seen from a ship: everything beyond e0 is ice"""
    G=Mesh(); F=unit(V(look[0]-E[0],look[1]-E[1],0)); S=V(-F[1],F[0],0); O=V(E[0],E[1],0); W0=e0*.85+6; lat=np.linspace(-W0,W0,261); ed=e0+2.2*np.sin(lat*.11+1)+1.5*np.sin(lat*.31)+.8*np.sin(lat*.83+2)+.5*np.sin(lat*1.9); dp=np.r_[0,np.geomspace(.6,420,110)]; f=icepaint(holes,tree,Ts); A,D=np.meshgrid(np.arange(len(lat)),dp)
    x=O+S*(lat[A]*((e0+D)*.85+6)/W0)[...,None]+F*(ed[A]+D)[...,None]; z=1.05+.30*wob(x.reshape(-1,3),.10).reshape(A.shape)*ss(0,4,D)+.9*np.maximum(wob(x.reshape(-1,3)*V(.5,1.2,1),.13,6).reshape(A.shape)-.75,0)*ss(2,9,D); x[...,2]=z
    for hx_,hy_,r_ in holes: q=np.hypot(x[...,0]-hx_,x[...,1]-hy_)/r_; x[...,2]+=2.6*r_/4*ss(4.6,1.4,q)
    def g(p,x_,n): c,gl=f(p); return c,np.where(holecut(p,holes),-1.,0.)
    for i in range(0,110,10): r=slice(i,min(i+11,111)); G.grid(x[r].transpose(1,0,2)[::-1],np.zeros((len(lat),r.stop-r.start,2)),g,cell=float(max(np.clip(.0034*(e0+dp[i]),.20,1.6),(dp[min(i+10,110)]-dp[i])/10/(4 if dp[i]<40 else 2)/1.4)),soft=True)
    b=x[0].copy(); k=np.array([1.,.55,0.]); Q=np.stack([np.c_[b[:,:2]-F[:2]*(.25*math.sin(j*2.1)),b[:,2]*q_-1.2*(1-q_)] for j,q_ in enumerate(k)]); G.grid(Q[::-1],np.zeros(Q.shape[:2]+(2,)),lambda p,x_,n:(tone(ICE,.42+.16*(p[:,2]>.55)+.10*wob(p,.9)-.16*(tri(p[:,2]*1.7+.3*wob(p,.6))>.75)),np.zeros(len(p))),both=True,cell=.16)
    rng=np.random.default_rng(seed)
    for _ in range(26): l=rng.uniform(-60,60); q=O+S*l+F*(e0-rng.uniform(1,9)); slab(G,V(q[0],q[1],.35),rng.uniform(.4,1.6),unit(rng.normal(size=3)*.10+V(0,0,1)),.6,rng,f)
    burst(G,holes,f,see=E,T=T); G.build('ice')
def lead(x): return -37+5.5*np.sin(x*.055+.6)+2.2*np.sin(x*.17),(5.6+1.6*np.sin(x*.09+1)+.7*np.sin(x*.31))
def jag(x,s): return .5*np.sin(x*1.3+s)+.35*np.sin(x*2.9+2*s)+.22*np.sin(x*6.1+s)
def sheet_(holes,tree,Ts,E,fine=.25,T=None):
    """the ice sheet from above, with one open lane of water in it"""
    G=Mesh(); f=icepaint(holes,tree,Ts); ys=np.r_[np.arange(-110,60,2.2),np.geomspace(60,1000,80)]; xs=np.arange(-1,1.001,.0125)
    def g(p,x_,n): m,w=lead(p[:,0]); y=p[:,1]-m; cut=(y<w+jag(p[:,0],1.))&(y>-w+jag(p[:,0],2.)); c,gl=f(p); return c,np.where(cut|holecut(p,holes),-1.,0.)
    for i in range(0,len(ys)-1,8):
        yy=ys[i:i+9]; wd=np.maximum(52 if E[2]<30 else 168,(yy-E[1])*.80+12); Xx=E[0]+xs[None]*wd[:,None]; Y=np.repeat(yy[:,None],len(xs),1); q=np.stack([Xx,Y,Y*0],-1); z=1.05+.25*wob(q.reshape(-1,3),.10).reshape(Y.shape)+.9*np.maximum(wob(q.reshape(-1,3)*V(.5,1.2,1),.13,6).reshape(Y.shape)-.75,0); q[...,2]=z; G.grid(q.transpose(1,0,2),np.zeros((len(xs),len(yy),2)),g,cell=float(np.clip(.0034*math.hypot(yy[0]-E[1],E[2]),fine,5.)),soft=True)
    xx=np.arange(-160,190,.35)
    for s in (1,-1): m,w=lead(xx); y=m+s*w+jag(xx,1. if s>0 else 2.); Q=np.stack([np.stack([xx,y-s*d,0*xx+z],1) for z,d in ((1.2,-.1),(.4,.25),(-.6,.1))]); G.grid(Q,np.zeros(Q.shape[:2]+(2,)),lambda p,x_,n:(tone(ICE,.36+.16*(p[:,2]>.6)+.10*wob(p,.9)),np.zeros(len(p))),both=True,cell=.2)
    rng=np.random.default_rng(2)
    for _ in range(46): x=rng.uniform(-80,90); m,w=lead(x); slab(G,V(x,m+rng.uniform(-.85,.85)*w,.25),rng.uniform(.25,.9),unit(rng.normal(size=3)*.10+V(0,0,1)),.5,rng,f)
    burst(G,[h for h in holes if h[2]>2],f,see=E,T=T); G.build('ice')
def shade(T): st=slice(None,None,2); return cKDTree(T.P[st,:2]),np.stack([T.P[st,2],T.s[st],T.R(T.s[st])],1)
UP=[(18.5,-19,26.5),(17.6,-17.6,31),(14.5,-14,35),(9,-9,36),(3,-4,31.5),(-2,.5,23.5),(-5,3.5,14),(-6.5,5,5),(-7,6,-3),(-5,10,-9),(4,20,-11),(14,30,-6),(20,36,4),(27,43,13),(36,52,16),(45,61,12),(50,67,2),(52,72,-8),(48,84,-12),(36,98,-6),(28,106,4),(18,116,13),(6,128,15),(-6,139,9),(-12,146,-3),(-14,156,-10),(0,175,-10),(24,190,-3),(36,198,7),(52,208,12),(68,218,5),(76,224,-6),(92,232,-8),(112,246,3),(124,254,9),(138,262,3),(150,272,-6),(170,290,-8),(176,300,-8)]
ROUND=[(-131,0,112),(-110,0,115),(-70,0,116),(-30,0,119),(20,0,116),(70,0,119),(118,0,117),(143,0,110),(152,0,90),(150,0,50),(153,0,10),(150,0,-30),(153,0,-70),(149,0,-102),(132,0,-117),(105,0,-119),(60,0,-117),(10,0,-120),(-40,0,-118),(-85,0,-119),(-101,0,-117)]
LONG=[(5.5,-28.5,8.5),(3.6,-25.5,9.8),(1.0,-22,8.2),(-.6,-19.4,3.2),(-1.8,-17,-3),(-8,-9,-4),(-26,0,-4),(-50,4,-4),(-66,14,-4),(-62,30,-4),(-38,40,-4),(-4,46,-4),(32,54,-4),(58,68,-4),(60,88,-4),(36,103,-4),(0,112,-4),(-38,124,-4),(-58,144,-4),(-46,168,-4),(-10,184,-4),(30,200,-4),(48,226,-4),(34,256,-4),(4,280,-4),(-20,310,-4),(-18,350,-4),(0,400,-4)]
def tips(M,at,seed=0):
    """the moment before: five feeler tips in a crack, nothing else of him"""
    global R0
    def band(p,u,h,n): q=u*7+.8*np.sin(u*6.3+p[:,0])+.45*wob(p,1.6); w=wob(p,3.,3); t=np.where(tri(q)>.52,.64-.08*u,.12)+.06*w; t=np.where(wob(p,2.1,5)>.8,.24+.05*w,t); t-=.12*(np.abs(np.sin(u*70))<.16); return tone(WH,np.clip(t,.03,1)),np.zeros(len(p))
    for i,(x,y,h,lx,ly) in enumerate(((0,0,6.2,1.0,.5),(-1.9,.25,4.6,-1.2,.8),(1.8,-.2,5.0,2.0,.4),(-3.6,-.1,3.0,-1.7,.2),(3.7,.3,3.5,1.2,1.5))):
        b=V(at[0]+x,at[1]+y,-1.5); c=[(*b,.36),(*(b+V(.1*lx,0,h*.45+1.2)),.30),(*(b+V(.35*lx,.3*ly,h*.85+1.2)),.205),(*(b+V(.9*lx,.8*ly,h+1.5)),.12),(*(b+V(1.7*lx,1.5*ly,h+1.0)),.02)]; limb(M,c,band,34,9,.05); cv=curve(c,50)
        for j in range(4): k=22+6*j+i%3; P=cv[k,:3]-V(0,0,cv[k,3]*.7); l=.12+.30*abs(math.sin(i+j*2)); limb(M,[(*P,.045),(*(P-V(0,0,l*.6)),.026),(*(P-V(0,0,l)),.004)],lambda p,u,h,n:(tone(WH,.86+0*u),np.zeros(len(p))),4,5,.05)
