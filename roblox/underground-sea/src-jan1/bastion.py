"""The bastion under Kairos: the wound ring, the rift between its two ends, the grey floor, the keep over the rift.
x east, y north, z up, sea 0, the keep's middle at 0,0. World = (11954+x, -3000+z, 8022-y). Plan: kairos-bastion/PLAN.md"""
import sys; sys.path[:0]=['/tmp/k','/tmp/m','/tmp/o1']
from cave import *; import geo; from geo import *; import math
geo.TILE.update(b_stone=30.,b_rib=64.,b_plaster=40.,b_foot=34.,b_green=26.,b_slate=34.,b_rock=78.,b_floor=90.,b_statue=52.,b_bed=52.,b_old=19.,b_sand=46.,b_pan=66.,b_pan2=66.,b_wet=52.,b_salt=24.,wooddamp=14.,woodworn=14.)
geo.PLAIN.update(b_lit=(.16,.20,.15),pool=(.004,.008,.010),void=(.0015,.0015,.0018),b_mark=(.155,.168,.16),page=(.34,.31,.25),ink=(.02,.018,.016),b_study=(.20,.26,.19))
FLOOR=96.; C0=V(0,-130,0); SQ=.88
rng=np.random.default_rng
def cellv(x,z,sx,sz,seed):
    """a value for each jittered block of rock: (0..1, nearness to the joint)"""
    x,z=np.asarray(x,float)/sx,np.asarray(z,float)/sz; i,j=np.floor(x),np.floor(z); b1=np.full(x.shape,9.); b2=b1.copy(); v=np.zeros(x.shape); rn=lambda a,b,k:(np.sin(a*127.1+b*311.7+seed*74.7+k*19.19)*43758.5453)%1
    for di in(-1,0,1):
        for dj in(-1,0,1):
            a,b=i+di,j+dj; d=np.hypot(x-a-.15-.7*rn(a,b,1),z-b-.15-.7*rn(a,b,2)); m=d<b1; b2=np.where(m,b1,np.minimum(b2,d)); v=np.where(m,rn(a,b,3),v); b1=np.where(m,d,b1)
    return v,b2-b1
def nz(seed,f0=.01,o=4,k=6):
    r=rng(seed); W=[(r.normal(0,1,3)*f0*2**i,r.uniform(0,6.3),.55**i) for i in range(o) for _ in range(k)]; n=math.sqrt(sum(a*a for *_,a in W)/2); return lambda P: sum(a*np.sin(np.asarray(P)@w+p) for w,p,a in W)/n
N1,N2,N3=nz(1,.006),nz(2,.022,4),nz(3,.07,3)
# ---- the wound ring: one end passes outside the other -------------------------------------------------
TH0,TH1=math.radians(-205),math.radians(360-69); THJ=math.radians(-118)
def rad(t): u=(t-THJ)/(2*math.pi); x=np.maximum(1-u/.42,0); x=np.where(x<.7,x,.7+.36*np.tanh((x-.7)/.36)); return 720+430*x**1.35-34*np.clip(u,0,9)
def axis(t): t=np.asarray(t,float); r=rad(t); return np.stack([C0[0]+r*np.cos(t),C0[1]+r*np.sin(t)*SQ,0*t],-1)
def ends(t): return np.clip((t-TH0)/3.5,0,1)**.8*np.clip((TH1-t)/.34,0,1)**.45      # the outer end runs out long and low, like a tail; the inner one is blunt
def width(t): return 16+100*ends(t)+9*np.sin(t*5+1)*ends(t)
def crest(t): return 30+262*ends(t)**.9+40*np.sin(t*3.1+.6)*ends(t)+20*np.sin(t*7.7)*ends(t)
def ring():
    n=1100; q_=np.linspace(0,1,4000); wgt=1+1.0*((q_<.30)|(q_>.84)); cu=np.r_[0,np.cumsum((wgt[1:]+wgt[:-1])/2)]; t=TH0+(TH1-TH0)*np.interp(np.linspace(0,cu[-1],n),cu,q_); A=axis(t); d=np.gradient(A,axis=0); d/=np.linalg.norm(d,axis=1)[:,None]; S=np.stack([d[:,1],-d[:,0],0*t],1); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(A,axis=0),axis=1))]
    v=np.linspace(-1,1,43); v=np.sign(v)*np.abs(v)**.82; G=[]; Q=np.zeros((n,len(v),3))
    for i in range(n):
        w,h=width(t[i]),crest(t[i]); x=v*w; z=-16+(h+16)*np.maximum(1-np.abs(v)**2.7,0)**.62; P=A[i]+S[i]*x[:,None]; P[:,2]=z; out=S[i]*np.sign(v)[:,None]*np.abs(v)[:,None]**.7+V(0,0,1)*(1-np.abs(v)[:,None]**2)
        rib=np.cos(s[i]*2*math.pi/118+.9*N1(P))                       # great slow folds across the ridge: rock, until you have seen the whole
        bed=np.abs(((z+14*N2(P*V(.5,.5,.2)))/31.)%1-.5)*2; zz=P[:,2]; ss_=np.full(len(v),s[i])+np.sign(v)*300+9*N2(P); c1,e1=cellv(ss_,zz*.55+4*N3(P),58,64,21); c2,e2=cellv(ss_+.12*zz,zz*.8,25,30,33); E_=.25+.75*float(ends(t[i])); o=E_*(19*rib*(.35+.65*(1-np.abs(v)**3))+10*N2(P)+2.6*N3(P)+5*(bed-.5)+15*(c1-.5)+8*(c2-.5)-9*np.clip(1-e1/.13,0,1)-4.5*np.clip(1-e2/.14,0,1)); Q[i]=P+out*o[:,None]
        Q[i,:,2]=np.where(np.abs(v)>.999,-18,Q[i,:,2])
    k=10
    for h in range(k):
        a,b=h*(n-1)//k,(h+1)*(n-1)//k; g=Geo('BastionRing%02d'%(h+1)); g.loft(Q[a:b+1],'b_rock',smooth=False); g.wound=True; g.inward(0,lambda c:c*V(1,1,0)+V(0,0,c[2]+500)); G.append(g)
    return G,Q,t,S
def spike(g,c,h,r,seed,mat='b_rock',lean=.12,sides=6):
    q=rng(seed); a0=q.uniform(0,6.3); a=a0+np.arange(sides)/sides*2*np.pi; rr=r*q.uniform(.7,1.25,sides); L=V(q.uniform(-lean,lean),q.uniform(-lean,lean),0)*h; R=[]
    for u,k in((-.12,1.12),(.1,1.),(.32,.70),(.6,.40),(.85,.15),(1.,.02)): R.append(np.stack([c[0]+L[0]*u+np.cos(a)*rr*k*q.uniform(.86,1.14,sides),c[1]+L[1]*u+np.sin(a)*rr*k*q.uniform(.86,1.14,sides),np.full(sides,c[2]+h*u)],1))
    n0=len(g.f); g.loft(np.array(R),mat,True,False,None,(False,False)); 
def needles(Q,t):
    """a spine: one tall row along the top of the back, one on every slow fold, smaller ones beside it, all shrinking towards the tapered end"""
    r=rng(8); G=[Geo('BastionSpikes%d'%(i+1)) for i in range(4)]; C=Q[:,21]; s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(C*V(1,1,0),axis=0),axis=1))]; q=30.; k=0
    while q<s[-1]-25:
        i=int(np.argmin(np.abs(s-q))); e=float(ends(t[i])); h=(22+108*e)*r.uniform(.78,1.18); spike(G[min(3,i*4//len(Q))],C[i]-V(0,0,8),h,h*r.uniform(.15,.19),1000+k,lean=.07)
        for sd in(-1,1):
            for j_ in(6,11):
                if r.random()<.72: j=21+sd*(j_+int(r.integers(-1,2))); i2=int(np.clip(i+r.integers(-3,4),0,len(Q)-1)); h2=h*(.50 if j_==6 else .30)*r.uniform(.6,1.2); spike(G[min(3,i*4//len(Q))],Q[i2,j]-V(0,0,5),h2,h2*r.uniform(.15,.2),3000+k*9+j_+sd)
        q+=(26+40*e)*r.uniform(.85,1.15); k+=1
    return G
# ---- the rift ------------------------------------------------------------------------------------------
def pol(a,r): a=math.radians(a); return (C0[0]+r*math.cos(a),C0[1]+r*math.sin(a)*SQ,0)
MID=crv(np.array([pol(-62,812),(330,-640,0),(262,-500,0),(150,-380,0),(48,-262,0),(0,-150,0),(0,-100,0),(0,-58,0)],float),210)
CHAN=crv(np.array([pol(-150,1120),pol(-132,1000),pol(-118,905),pol(-100,880),pol(-82,868),pol(-68,842),(330,-640,0)],float),60)
def riftw(s): return riftw_(s)
def riftw_(s): return np.interp(s,[0,250,560,760,900],[60,54,48,46,46])
def sides():
    d=np.gradient(MID,axis=0); d/=np.linalg.norm(d,axis=1)[:,None]; S=np.stack([d[:,1],-d[:,0],0*d[:,0]],1); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(MID,axis=0),axis=1))]; w=riftw(s)[:,None]; return s,S,MID+S*w,MID-S*w
def riftwalls():
    """long beds, leaning and worn round by water, cut by deep upright cracks; dark wet feet, a few great ledges, and a slow swelling that comes back"""
    s,S,R_,L_=sides(); G=[]; z=np.r_[-14,np.arange(-2,FLOOR-4,3.6),FLOOR-2.5,FLOOR+.5,FLOOR+.7,FLOOR-5]
    for nm,E,sg,sd in(('East',R_,1,4),('West',L_,-1,5)):
        g=Geo('RiftWall'+nm); Q=np.zeros((len(E),len(z),3)); r=rng(sd); ck=np.cumsum(r.uniform(26,74,40)); cd=r.uniform(3.5,9,40); cw=r.uniform(2.2,4.6,40); thick=r.uniform(.55,1.5,40); bb=np.r_[0,np.cumsum(thick*11)]-60; out_=r.uniform(-2.2,2.6,40); out_[[9,14]]+=(5.5,4.5)
        for i in range(len(E)):
            P=np.repeat(E[i][None],len(z),0); P[:,2]=z; q=z+.13*s[i]*sg+7*N1(P*V(1,1,.2))+1.2*N2(P); q=np.clip((q+60)%(bb[-1]-2),0,None); k=np.clip(np.searchsorted(bb-bb[0],q)-1,0,38); u=(q-(bb-bb[0])[k])/(thick[k]*11); belly=(1-np.abs(2*u-.9).clip(0,1)**2.6)
            o=out_[k]+4.6*(belly-.6)+2.6*N2(P)+.7*N3(P)+5.5*math.cos(s[i]*2*math.pi/118+.6)*np.sin(np.clip((z+10)/110,0,1)*math.pi)
            for c,d,w in zip(ck,cd,cw): o-=d*np.exp(-np.abs((s[i]-c-2.6*np.sin(z*.07+c)-.05*(z-50))/w)**1.5)*(.45+.55*np.clip(.5+N2(P*V(1,1,.6)+c),0,1))
            o+=1.5-3.2*np.exp(-((z-2)/6.)**2)
            stair=(s[i]>84)&(s[i]<272); o=np.minimum(o-5.5,np.where((z<19)|stair,.4,99)) if sg<0 and s[i]>84 else o; o=np.where(z>FLOOR-3,1. if not (sg<0 and stair) else .4,o); ext=np.r_[np.zeros(len(z)-3),9,26,44]*(1+.25*math.sin(s[i]*.07)); keep=np.exp(-(max(0,-E[i][1]-75)/40)**2) if E[i][1]<-75 else 1; o=o*(1-.9*keep); Q[i]=P+S[i]*sg*(ext-o)[:,None]; Q[i,:,2]=z
        a=len(g.f); g.loft(Q,'b_bed',smooth=False); m=len(z)-1
        for k_ in range(a,len(g.f)): 
            if z[(k_-a)%m]<9+5*math.sin(((k_-a)//m)*.31): g.m[k_]='b_wet'
        g.wound=True; g.inward(0,lambda c,m=MID:(m[int(np.argmin(((m[:,:2]-c[:2])**2).sum(1)))]*V(1,1,0)+V(0,0,c[2]+60))); G.append(g)
    return G
from matplotlib.path import Path
POOLS=[(-330,-250,95,60,.4),(-180,-520,80,45,-.5),(430,-180,110,62,1.1),(-430,60,70,46,.2),(470,-360,62,34,.8),(-60,-420,54,30,.3),(470,90,64,50,0),(-250,-380,40,24,1.)]
def pool_(X,Y):
    b=np.full(np.shape(X),9.)
    for x,y,a,c,t in POOLS: u=(X-x)*math.cos(t)+(Y-y)*math.sin(t); v=-(X-x)*math.sin(t)+(Y-y)*math.cos(t); w=np.arctan2(v/c,u/a); b=np.minimum(b,np.hypot(u/a,v/c)*(1+.16*np.sin(3*w+x)+.10*np.sin(5*w+y)+.05*np.sin(11*w)))
    return b
def pools():
    g=Geo('StillPools')
    for x,y,a,c,t in POOLS: q=np.arange(40)/40*2*np.pi; k=1.45; g.add([V(x+a*k*math.cos(w)*math.cos(t)-c*k*math.sin(w)*math.sin(t),y+a*k*math.cos(w)*math.sin(t)+c*k*math.sin(w)*math.cos(t),FLOOR-2.3) for w in q],[list(range(40))],[np.zeros((40,2))],'pool')
    return g
def cells(seed=17,sx=150.,sz=130.):
    """the same jittered cells as cellv, as points, and the cracks between them as wavy lines"""
    from scipy.spatial import Voronoi
    i,j=np.meshgrid(np.arange(-9,11),np.arange(-11,9),indexing='ij'); rn=lambda a,b,k:(np.sin(a*127.1+b*311.7+seed*74.7+k*19.19)*43758.5453)%1; C=np.stack([(i+.15+.7*rn(i,j,1))*sx,(j+.15+.7*rn(i,j,2))*sz],-1).reshape(-1,2); val=rn(i,j,3).ravel(); v=Voronoi(C); wob=lambda p:p+np.stack([7*N2(np.c_[p,0*p[:,0]])+15*N1(np.c_[p,0*p[:,0]]),7*N2(np.c_[p[:,::-1],0*p[:,0]+7])+15*N1(np.c_[p[:,::-1],0*p[:,0]+9])],1); L=[]
    for a,b in v.ridge_vertices:
        if a<0 or b<0: continue
        p,q=v.vertices[a],v.vertices[b]; n=max(2,int(np.linalg.norm(q-p)/9)+1)
        if np.abs(p).max()<1300 and np.abs(q).max()<1300: L.append(wob(p+(q-p)*np.linspace(0,1,n)[:,None]))
    return C,val,L,wob
def dist_rift(p):
    W_=riftw(sides()[0]); g=np.full(len(p),1e9)
    for m,w_ in zip(MID[::2],W_[::2]): g=np.minimum(g,np.hypot(p[:,0]-m[0],p[:,1]-m[1])-w_)
    return g
def ring_path():
    t=np.linspace(TH0,TH1,700); A=axis(t); i0=int(np.argmin(np.linalg.norm((A-MID[0])[:260,:2],axis=1))); return Path(np.vstack([A[i0:],MID[:6],A[i0:i0+1]])[:,:2])
def fz(p):
    p=np.asarray(p,float).reshape(-1,2); q=np.c_[p,0*p[:,0]]; gone=dist_rift(p); near=np.interp(gone,[0,40,90],[1,1,0]); pb=pool_(p[:,0],p[:,1]); z=np.maximum(FLOOR-.2+.7*N1(q*2.2)+.3*N2(q),FLOOR-1.9); return z*(1-near)+(FLOOR-.1)*near-4.5*np.clip((1.12-pb)/.45,0,1)*(1-near)
def built(p): return ((np.abs(p[:,0])<54)&(p[:,1]>-90)&(p[:,1]<44))|np.any([(np.abs(p[:,0]-w[1][0])<w[2]/2-2)&(np.abs(p[:,1]-w[1][1])<w[3]/2-2) for w in WINGS],0)
def floor():
    from scipy.spatial import Delaunay,cKDTree
    g=[Geo('GreyFloor%d'%(i+1)) for i in range(4)]; C,val,L,wob=cells(); E=np.vstack(L); T_=cKDTree(E); st=17.; X,Y=np.meshgrid(np.arange(-900,1100,st),np.arange(-1040,660,st),indexing='ij'); P=np.stack([X,Y],-1).reshape(-1,2); r=rng(4); P=P+r.uniform(-4,4,P.shape); P=P[T_.query(P)[0]>8.5]; E=E[np.unique(np.round(E/3).astype(int),axis=0,return_index=True)[1]]
    P=np.vstack([E,P]); D=Delaunay(P).simplices; c=P[D].mean(1); rg=ring_path(); ok=rg.contains_points(c)&~built(c)&(dist_rift(c)>12); D,c=D[ok],c[ok]; Cw=wob(C); zid=cKDTree(Cw).query(c)[1]
    # which plate: nearest cell point, measured in the same bent space as the cracks (one step of undoing the bend)
    back=c-(wob(c)-c); zid=cKDTree(C).query(back)[1]; z=fz(P)
    for t_,ce,k in zip(D,c,zid): h=g[(ce[0]>0)*2+(ce[1]>-200)]; v=val[k]; R=rz(v*997%360)[:2,:2]; uv=np.array([(R@P[q])/(94+40*v)+v*7 for q in t_]); h.add([V(*P[q],z[q]) for q in t_],[[0,1,2]],[uv],'b_pan' if v<.6 else 'b_pan2',True)
    for h in g: h.inward(0,lambda c:c+V(0,0,99))
    return g
def strip(g,L,w,mat,dz,rg,skip=None,seed=0):
    """a narrow band laid on the floor along a line"""
    d=np.gradient(L,axis=0); d/=np.maximum(np.linalg.norm(d,axis=1),1e-6)[:,None]; n=np.stack([-d[:,1],d[:,0]],1); w=np.asarray(w,float)*np.ones(len(L)); ok=rg.contains_points(L)&~built(L)&(dist_rift(L)>34)
    if skip is not None: ok&=~skip
    a=L+n*w[:,None]/2; b=L-n*w[:,None]/2; za,zb=fz(a)+dz,fz(b)+dz
    for i in range(len(L)-1):
        if ok[i] and ok[i+1]: g.add([V(*a[i],za[i]),V(*b[i],zb[i]),V(*b[i+1],zb[i+1]),V(*a[i+1],za[i+1])],[[0,1,2,3]],[np.array([(0,0),(.1,0),(.1,.5),(0,.5)])],mat)
def floorlines():
    """water standing in the cracks; and his oldest measuring marks, curving in to the keep"""
    rg=ring_path(); W=Geo('FloorCracks'); M=Geo('FloorMarks'); r=rng(6)
    for L in cells()[2]:
        if r.random()<.10 or len(L)<3: continue
        n=(len(L)-1)*2+1; F=np.stack([np.interp(np.linspace(0,1,n),np.linspace(0,1,len(L)),L[:,k]) for k in(0,1)],1); F[1:-1]+=r.normal(0,.9,(n-2,2)); w=r.uniform(.9,2.1)*(.55+.45*np.sin(np.linspace(0,math.pi,n))+r.uniform(-.2,.35,n)); strip(W,F,np.clip(w,.5,4.5),'pool',.10,rg)
    for k in range(9):                                       # nine long curves, each wound the way the ring is wound
        a0=k*2*math.pi/9+.2; u=np.linspace(0,1,210); rr=620-500*u; a=a0+1.15*u**1.1; L=np.stack([rr*np.cos(a),-60+rr*np.sin(a)*.92],1); gone=(np.sin(u*41+k*2.1)+np.sin(u*97+k))>1.05; pb=pool_(L[:,0],L[:,1])<1.2; strip(M,L,1.5,'b_mark',.16,rg,gone|pb)
        for i in range(0,210,7): 
            if gone[i] or pb[i]: continue
            d=unit(np.r_[L[min(i+1,209)]-L[i-1 if i else 0],0])[:2]; n=V(-d[1],d[0]); l=13 if i%35==0 else 5.; strip(M,np.array([L[i]-n*l/2,L[i],L[i]+n*l/2]),1.0,'b_mark',.17,rg)
    for h in(W,M): h.inward(0,lambda c:c+V(0,0,99))
    return [W,M]
# ---- the keep ------------------------------------------------------------------------------------------
def plan(a,b,n,p=3.2): t=np.arange(n)/n*2*np.pi+np.pi/n; c,s=np.cos(t),np.sin(t); return np.stack([a*np.sign(c)*np.abs(c)**(2/p),b*np.sign(s)*np.abs(s)**(2/p)],1)
def lancet(w,h,n=7):
    """half a pointed arch from the foot up: x,z rows, left to right"""
    sp=h-w*1.55; a=np.linspace(0,1,n); x=w/2*(1-a**1.0); z=sp+(h-sp)*np.sin(a*math.pi/2)**.9; L=np.stack([-x,z],1); return np.vstack([[(-w/2,0)],L,(L*V(-1,1))[::-1][1:],[(w/2,0)]])
def window(g,c,n,w,h,lit=0,deep=1.6,mat='b_stone',frame=True):
    """a pointed window let into a wall: c its foot's middle on the wall, n the way out"""
    n=unit(n); x=V(-n[1],n[0],0); Q=lancet(w,h); P=[c+x*q[0]+V(0,0,q[1]) for q in Q]; g.add([p+n*.35 for p in P],[list(range(len(P)))],[np.array([(q[0]/9,q[1]/9) for q in Q])],'b_lit' if lit else 'glassrock')
    if frame: g.sweep([p+n*.5 for p in P],w*.085+.35,mat,5,False,up=tuple(n)); g.beam(c+n*.7,c+n*.7+V(0,0,h*.93),.55+w*.02,mat=mat,up=tuple(n)); [g.beam(c+x*(-w/2)+n*.7+V(0,0,h*f),c+x*(w/2)+n*.7+V(0,0,h*f),.5,mat=mat) for f in(.3,.55)]
def needle(g,c,h,r,seed=0,mat='b_green',n=8):
    """a green iron needle: ribbed, hollow-waisted, a thorn or two"""
    a=np.arange(2*n)/(2*n)*2*np.pi; R=[]
    for u in np.linspace(0,1,13): k=(1-u)**1.55*.94+.012; k*=1+.12*math.exp(-((u-.17)/.03)**2)+.16*math.exp(-((u-.45)/.02)**2); R.append(np.stack([c[0]+np.cos(a)*r*k*np.where(np.arange(2*n)%2,1,.66),c[1]+np.sin(a)*r*k*np.where(np.arange(2*n)%2,1,.66),np.full(2*n,c[2]+h*u)],1))
    g.loft(np.array(R),mat,True,False,None,(False,True))
    for i in range(n//2): q=a[1+4*i]+.2*seed; d=V(math.cos(q),math.sin(q),0); z=c[2]+h*.16; g.sweep([c*V(1,1,0)+d*r*.72+V(0,0,z),c*V(1,1,0)+d*r*1.35+V(0,0,z+h*.03),c*V(1,1,0)+d*r*1.5+V(0,0,z+h*.13,),],r*.07,mat,5); 
TIER=[(FLOOR-4,318,74,60,26),(318,452,58,47,22),(452,520,44,36,18)]
def keep():
    B=Geo('KeepWalls'); R=Geo('KeepRibs'); W=Geo('KeepWindows'); K=Geo('KeepCrown'); r=rng(5)
    for k,(z0,z1,a,b,n) in enumerate(TIER):
        P=plan(a,b,n); rows=[(z0,1.05),(z0+20,1.)]+[(z,1.-.03*(z-z0)/(z1-z0)) for z in np.linspace(z0+50,z1-9,5)]+[(z1-7,1.0),(z1-5,1.05),(z1,1.05)]; B.loft(np.array([np.c_[P*f,np.full(n,z)] for z,f in rows]),'b_stone',True,False,None,(False,True))
        if k==0: B.loft(np.array([np.c_[P*f,np.full(n,z)] for z,f in((FLOOR-6,1.10),(FLOOR+26,1.09),(FLOOR+30,1.055))]),'b_foot',True,False)
        for i in range(n):
            p=P[i]; nn=unit(V(p[0]/a**2,p[1]/b**2,0)); c=V(*p,0); front=abs(p[0])<46 and p[1]<0 and k==0
            if front: continue
            top=z1+r.uniform(10,26)+(18 if i%3==0 else 0); w=5.2-.9*k
            R.loft(np.array([[c+nn*(o-1.5)+V(-nn[1],nn[0],0)*s*w/2*q+V(0,0,z) for s,o in((-1,0),(-1,1*d),(1,1*d),(1,0))] for z,d,q in((z0-3,13-2*k,1.25),(z0+34,11-2*k,1.1),(z0+36,8.5-k,1.),((z0+z1)/2,7.5-k,.95),(z1-12,6.5-k,.9),(z1+3,6.2-k,.9),(top,2.4,.25))]),'b_rib' if k or True else 'b_stone',True,False,None,(False,True))
            j=(i+1)%n; m=V(*((P[i]+P[j])/2),0); e=np.linalg.norm(P[j]-P[i]); nm=unit(V(-(P[j]-P[i])[1],(P[j]-P[i])[0],0)); nm=nm if nm@m>0 else -nm
            if e<7 or (abs(m[0])<50 and m[1]<0 and k==0): continue
            wd=min(e*.42,7.5); lits=[(0,i) for i in()]
            for z,h in (((z0+50,62),(z0+128,70)) if k==0 else ((z0+22,86),) if k==1 else ((z0+12,38),)): f=1-.03*(z-z0)/(z1-z0); window(W,m*V(f,f,0)+nm*.2+V(0,0,z),nm,wd,h,lit=r.random()<.10)
    # the round window of the study, to the south, over the door
    y=-TIER[1][3]*.99; a=np.arange(28)/28*2*np.pi; W.add([V(13*math.cos(q),y-1.4,385+13*math.sin(q)) for q in a],[list(range(28))],[np.stack([np.cos(a),np.sin(a)],1)],'b_study'); W.sweep([(13.6*math.cos(q),y-1.5,385+13.6*math.sin(q)) for q in np.r_[a,a[:1]]],1.7,'b_green',6,up=(0,1,0),cap=(False,False))
    for q in np.arange(9)*2*np.pi/9: W.beam((0,y-2,385),(13*math.cos(q),y-2,385+13*math.sin(q)),.8,mat='b_green',up=(0,1,0))
    W.sweep([(5*math.cos(q),y-2,385+5*math.sin(q)) for q in np.r_[a,a[:1]]],.5,'b_green',5,up=(0,1,0),cap=(False,False))
    # crown
    needle(K,V(0,4,500),238,22,1); z=505
    for i in range(6): q=i*math.pi/3+.52; c=V(math.cos(q)*35,math.sin(q)*29,z); h=(150,118,166,132,112,158)[i]; needle(K,c,h,11.5,i); K.sweep([c+V(0,0,h*.30),c*V(.55,.55,1)+V(0,0,h*.46),V(0,4,z+h*.44)+V(c[0],c[1],0)*.18],1.5,'b_green',5)
    for i in range(18): P_=plan(50,41,18)[i]; spike(K,V(*P_,516),r.uniform(26,50),2.6,i+50,'b_green',.02,4)
    for i in range(22): P_=plan(68,55,22)[i]; 
    for g in(R,): pass
    return [B,R,W,K]
PORCH=-88.
def portal():
    """the great pointed door over the rift, and the water arch under it"""
    g=Geo('GreatDoor'); y=PORCH; w,h=72.,172.; z=FLOOR+4
    g.add([V(-52,y+7,-14),V(52,y+7,-14),V(52,y+7,FLOOR+2),V(-52,y+7,FLOOR+2)],[[0,1,2,3]],[np.array([(0,0),(3.4,0),(3.4,3.6),(0,3.6)])],'b_stone') if False else None
    # front slab with the two openings: built from a ring of quads round each opening
    def slab(Q,x0,x1,z0,z1,yf):
        n=len(Q); per=[]
        for q in Q:                                             # outer partner: straight out to the slab's edge
            if q[1]<=Q[0][1]+1e-6: per.append((x0 if q[0]<0 else x1,z0))
            else: m=V(0,Q[0][1]+(Q[:,1].max()-Q[0][1])*.35); d=V(*q)-m; t=min([(x1-m[0])/d[0] if d[0]>1e-6 else 1e9,(x0-m[0])/d[0] if d[0]<-1e-6 else 1e9,(z1-m[1])/d[1] if d[1]>1e-6 else 1e9]); per.append(tuple(m+d*t))
        for i in range(n-1):
            a=[Q[i],Q[i+1],per[i+1],per[i]]; g.add([V(p[0],yf,p[1]) for p in a],[[0,1,2,3]],[np.array([(p[0]/30,p[1]/30) for p in a])],'b_stone')
            if abs(per[i][0]-per[i+1][0])>1 and abs(per[i][1]-per[i+1][1])>1: cx=x0 if per[i][0]<0 and per[i+1][0]<=0 else x1; a=[per[i],per[i+1],(cx,z1)]; g.add([V(p[0],yf,p[1]) for p in a],[[0,1,2]],[np.array([(p[0]/30,p[1]/30) for p in a])],'b_stone')
    D=lancet(w,h,12)+V(0,z); slab(D,-52,52,z,306,y); A=lancet(58,74,10)+V(0,-14); slab(A,-52,52,-14,FLOOR+4,y)
    for k,(o,d,rr,m) in enumerate(((0,0,3.2,'b_rib'),(-4.6,4.5,2.8,'b_stone'),(-9,9,2.5,'b_rib'),(-13,13.5,2.2,'b_green'))): f=(w+2*o)/w; g.sweep([(q[0]*f,y-1+d,z+(q[1]-z)*(1+o/h)) for q in D],rr,m,7,False,up=(0,1,0),cap=(False,False))
    for (Q0,dz) in((D,13.5),(A,30)):
        P=np.array([[V(q[0],y+s,q[1]) for q in Q0] for s in(0,dz)]); g.loft(P,'b_stone',smooth=False)
    Dk=lancet(w-26,h-12,12)+V(0,z); P=[V(q[0],y+14,q[1]) for q in Dk]; g.add(P,[list(range(len(P)))],[np.array([(p[0]/26,p[2]/26) for p in P])],'b_green')
    for x in np.linspace(-20,20,9): hh=np.interp(abs(x),[0,23],[h-14,h-58]); g.beam((x,y+12.6,z),(x,y+12.6,z+hh),1.9 if abs(x)>1 else 3.,1.6,'b_foot',up=(0,1,0))
    for zz in(.14,.34,.54,.72): g.box((0,y+12.8,z+h*zz),(44 if zz<.6 else 34,1.4,3.2),'b_foot')
    for x in(-5.5,5.5): a=np.arange(15)/14*2*np.pi; g.sweep([(x+3.4*math.cos(q),y+10.6,z+30+3.4*math.sin(q)) for q in a],.7,'b_green',6,up=(0,1,0),cap=(False,False))
    # gable over the door, and stone blades either side
    top=V(0,y-2,z+h+48); [g.beam(V(s*56,y-2,z+108),top,7,6,'b_rib',up=(0,1,0)) for s in(-1,1)]; needle(g,V(0,y-2,z+h+40),62,6,1,n=6)
    for s in(-1,1):
        for x,ht,d in((49,250,15),(60,215,11)): Q=[[V(s*x+dx*q,y+4-dd*dq,zz) for dx,dd in((-4.5,0),(-4.5,d),(4.5,d),(4.5,0))] for zz,q,dq in((-14,1.3,1.35),(FLOOR-6,1.3,1.35),(FLOOR+2,1.1,1.15),(FLOOR+70,1.,1.),(FLOOR+ht-50,.9,.8),(FLOOR+ht,.12,.3))]; g.loft(np.array(Q),'b_rib',True,False,None,(False,True))
    for s in(-1,1): g.add([V(s*52,y,-14),V(s*52,y+34,-14),V(s*52,y+34,306),V(s*52,y,306)],[[0,1,2,3]],[np.array([(0,0),(1.1,0),(1.1,10),(0,10)])],'b_stone')
    g.add([V(-52,y,306),V(52,y,306),V(44,y+34,330),V(-44,y+34,330)],[[0,1,2,3]],[np.array([(0,0),(3.4,0),(3,1.3),(.3,1.3)])],'b_slate')
    # portcullis half down in the water arch
    for x in np.linspace(-26,26,11): g.beam((x,y+8,27),(x,y+8,60),1.3,mat='oldiron',up=(0,1,0)); spike(g,V(x,y+8,27),-9,1.,3,'oldiron',0,4)
    for zz in(33,44,55): g.beam((-29,y+8,zz),(29,y+8,zz),1.2,mat='oldiron')
    return g
def bridge():
    g=Geo('RiftBridge'); y=PORCH-16; b=26; L=62
    a=np.linspace(-1,1,13); P=np.array([[V(x*L,y+s*b/2,FLOOR-26+20*(1-x*x)) for x in a] for s in(-1,1)]); g.loft(P,'b_stone',smooth=False)
    for s in(-1,1):
        for i in range(12): x0,x1=a[i]*L,a[i+1]*L; z0,z1=FLOOR-26+20*(1-a[i]**2),FLOOR-26+20*(1-a[i+1]**2); g.add([V(x0,y+s*b/2,z0),V(x1,y+s*b/2,z1),V(x1,y+s*b/2,FLOOR+3),V(x0,y+s*b/2,FLOOR+3)],[[0,1,2,3]],[np.array([(x0/30,z0/30),(x1/30,z1/30),(x1/30,3.3),(x0/30,3.3)])],'b_stone')
        g.box((0,y+s*(b/2-.8),FLOOR+5.2),(2*L-26,2.4,5),'b_rib')
        for x in np.linspace(-L+16,L-16,9): spike(g,V(x,y+s*(b/2-.8),FLOOR+7.5),9,.9,abs(int(x))+99,'oldiron',0,4)
    g.box((0,y,FLOOR+1.6),(2*L,b,3.2),'b_stone'); return g
def roof(g,c,sx,sy,z0,h,ov=4,along='x'):
    a,b=(sx/2+ov,sy/2+ov) if along=='x' else (sy/2+ov,sx/2+ov); u,v=(V(1,0,0),V(0,1,0)) if along=='x' else (V(0,1,0),V(1,0,0)); c=V(c[0],c[1],0); H=a-b*.55
    r0,r1=c-u*H+V(0,0,z0+h),c+u*H+V(0,0,z0+h)
    for s in(-1,1):
        q=[c-u*a+v*s*b+V(0,0,z0),c+u*a+v*s*b+V(0,0,z0),r1,r0]; m=[(q[0]+q[3])/2-V(0,0,h*.07),(q[1]+q[2])/2-V(0,0,h*.07)]; sl=math.hypot(b,h)
        for A,t0,t1 in(([q[0],q[1],m[1],m[0]],0,sl/2),([m[0],m[1],q[2],q[3]],sl/2,sl)): g.add(A,[[0,1,2,3]],[np.array([((p@u)/34,t/34) for p,t in zip(A,(t0,t0,t1,t1))])],'b_slate')
        e=[c+u*s*a-v*b+V(0,0,z0),c+u*s*a+v*b+V(0,0,z0),r1 if s>0 else r0]; g.add(e,[[0,1,2]],[np.array([((p@v)/34,(p[2]-z0)/34*1.1) for p in e])],'b_slate')
    g.beam(r0,r1,2.6,3.4,'b_green'); n=int(2*H/9)
    for i in range(n+1): p=r0+(r1-r0)*i/max(n,1); spike(g,p,13 if i in(0,n) else 7,.9,i,'b_green',0,4)
WINGS=[('WingSouthWest',(-150,-8),118,80,64,46),('WingSouthEast',(150,-8),118,80,64,46),('WingNorthWest',(-122,104),92,74,74,44),('WingNorthEast',(122,104),92,74,74,44)]
def wing(nm,c,sx,sy,hw,hr):
    g=Geo(nm); z=FLOOR-2; r=rng(len(nm)+abs(int(c[0]))); cz=V(c[0],c[1],0)
    for s_,zz,h,m in((1.05,0,20,'b_foot'),(1.,18,hw-18,'b_plaster')): g.box(cz+V(0,0,z+zz+h/2),(sx*s_,sy*s_,h),m)
    g.box(cz+V(0,0,z+hw-1),(sx+5,sy+5,4),'b_rib'); roof(g,c,sx,sy,z+hw+1,hr)
    for ax in(0,1):
        L,D=(sx,sy) if ax==0 else (sy,sx); k=int(L//17)
        for s in(-1,1):
            nn=V(0,s,0) if ax==0 else V(s,0,0); x=V(1,0,0) if ax==0 else V(0,1,0)
            for i in range(k+1):
                p=cz+nn*D/2+x*(-L/2+L*i/k); g.loft(np.array([[p+nn*(d*q-1)+x*e*3*f+V(0,0,zz) for e,d in((-1,0),(-1,7),(1,7),(1,0))] for zz,q,f in((z-2,1.25,1.15),(z+20,1.2,1.1),(z+23,.9,1.),(z+hw*.8,.8,.9),(z+hw+16,.3,.15))]),'b_rib',True,False,None,(False,True))
                if i<k: window(g,p+x*L/k/2+V(0,0,z+24),nn,6.6,hw-31,lit=r.random()<.13)
    return g
def links_():
    g=Geo('WingBridges')
    for s in(-1,1):
        g.box((s*84,-6,FLOOR+20),(30,20,44),'b_plaster'); roof(g,(s*84,-6),30,20,FLOOR+42,14,2); g.box((s*70,66,FLOOR+22),(24,56,48),'b_plaster'); roof(g,(s*70,66),24,56,FLOOR+46,14,2,'y')
    return g
STAR=[(-68,-98),(-172,-176),(-158,-102),(-262,-132),(-236,-20),(-300,58),(-214,96),(-214,196),(-112,172),(0,236),(112,172),(214,196),(214,96),(300,58),(236,-20),(262,-132),(158,-102),(172,-176),(68,-98)]
def flyers():
    """stone arms from the wings up to the keep"""
    g=Geo('KeepArms')
    for s in(-1,1):
        for x0,y0,x1,y1,z0,z1 in((178,-34,66,-30,FLOOR+86,300),(178,18,70,14,FLOOR+86,300),(150,128,50,48,FLOOR+92,292),(108,140,24,58,FLOOR+92,292)):
            a=V(s*x0,y0,z0); b=V(s*x1,y1,z1); C=[a+(b-a)*t+V(0,0,(1 if k else 0)*0+34*math.sin(math.pi*t)*(.6)) for k in(0,) for t in np.linspace(0,1,11)]
            for p,q in zip(C[:-1],C[1:]): g.beam(p,q+(q-p)*.06,4.2,7,'b_rib')
            g.beam(a-V(0,0,60),a+V(0,0,16),8,9,'b_rib',up=(0,1,0)); needle(g,a+V(0,0,14),34,4.6,1,n=4)
    return g
def star():
    G=[]; 
    for h in range(2):
        g=Geo('StarWall'+'WE'[h]); P=STAR[:10] if h==0 else STAR[9:]
        for i,(p,q) in enumerate(zip(P[:-1],P[1:])):
            p,q=V(*p,0),V(*q,0); d=unit(q-p); n=V(-d[1],d[0],0); n=n if n@((p+q)/2-V(0,20,0))>0 else -n; L=np.linalg.norm(q-p)
            Q=[[e+n*o+V(0,0,FLOOR+z_) for o,z_ in((16,-6),(8,22),(8.6,25),(4,27),(-3,27),(-4,18),(-4,-6))] for e in(p-d*3,q+d*3)]; g.loft(np.array(Q).transpose(1,0,2)[:2],'b_foot',smooth=False); g.loft(np.array(Q).transpose(1,0,2)[1:],'b_rib',smooth=False)
            for k in range(int(L/9)): c=p+d*(6+k*9)+n*6+V(0,0,FLOOR+26); inw=(i*7+k*3+h)%11==0; e=c+(n if not inw else -n)*9+V(0,0,13); R=fr(e-c); g.sweep([c,c+(e-c)*.6+V(0,0,-1),e],.01,'oldiron',4) if False else g.loft(np.array([[c+(e-c)*u+(R[:,0]*a+R[:,1]*b)*rr for a,b in((1,0),(0,1),(-1,0),(0,-1))] for u,rr in((0,.95),(.55,.75),(1,.05))]),'oldiron',True,False)
        for p in P[1:-1] if h==0 else P[:-1]: m=V(*p,0); u=unit(m-V(0,20,0)); spike(g,m+u*3+V(0,0,FLOOR-3),52,7.,abs(int(p[0]))+400,'b_rib',.0,5)
        g.both=True; G.append(g)
    return G
def figure(nm,seed):
    """one of the two standing figures: a hood with nothing in it, a bowl held out over the water. Built facing -y (out to the rift), foot at 0,0,0, 206 high"""
    g=Geo(nm); na=56; a=np.arange(na)/na*2*np.pi; r=rng(seed); ph=r.uniform(0,6.3,4); lean=lambda z:-30*(z/200)**2.1; R=[]
    prof=[(0,31,28),(14,27,25),(40,23,21),(75,20.5,18),(105,19,16.5),(128,20.5,16),(146,23.5,15.5),(158,23,14),(167,16,11.5),(174,10,9)]
    for z in np.linspace(0,174,30):
        rx=np.interp(z,*np.array(prof).T[[0,1]]); ry=np.interp(z,*np.array(prof).T[[0,2]]); k=np.interp(z,[0,60,130,174],[1,.8,.32,.15]); f=(.085*np.sin(9*a+ph[0]+z*.008)+.055*np.sin(17*a+ph[1]-z*.012)+.04*np.sin(5*a+ph[2]))*k; f=np.where(f<0,f*1.7,f*.8); R.append(np.stack([rx*np.cos(a)*(1+f),lean(z)+ry*np.sin(a)*(1+f),np.full(na,z)],1))
    g.loft(np.array(R),'b_statue',True,True,None,(False,False))
    # hood: deep cloth with a long point that falls forward, pushed in where the face should be
    c=V(0,lean(180)-3,180); m,n=46,88; q=np.linspace(0,math.pi*.94,m); b=np.arange(n)/n*2*np.pi; H=[]
    for u in q:
        row=[]
        for w in b:
            d=V(math.sin(u)*math.cos(w),math.sin(u)*math.sin(w),math.cos(u)); k=1+.05*math.sin(8*w+2.5*u)*(1-max(0,d[2]))*(.5+.5*math.sin(w)); p=d*V(12.2,15.5,20)*k; lo=max(0,-d[2]); p[0]*=1+.45*lo; p[1]*=1+.25*lo; p[2]+=9*max(0,d[2])**5; p[1]-=7*max(0,d[2])**4; fx,fz=d[0]/(.44*(1-.45*max(0,d[2]-.05))),(d[2]+.03)/.74; e=fx*fx+fz*fz
            if d[1]<0: h_=min(1,max(0,(1.05-e)/.34)); p[1]+=25*h_*h_*(3-2*h_); p[1]-=3.4*math.exp(-((e-1.18)/.22)**2)
            row.append(c+p)
        H.append(row)
    f0=len(g.f); g.loft(np.array(H),'b_statue',True,True)
    for k_ in range(f0,len(g.f)):
        q_=np.mean([g.p[j_] for j_ in g.f[k_]],0)-c; fx,fz_=q_[0]/5.9,(q_[2]+.6)/15.2
        if fx*fx+fz_*fz_<.72 and q_[1]>-13.2: g.m[k_]='void'
    bowl=V(0,lean(150)-37,131)
    for s in(-1,1):                                            # thin arms in long sleeves that hang open, bare fingers on the rim
        sh=V(s*20,lean(152)+2,152); el=V(s*27,lean(128)-9,127); ha=bowl+V(s*15.5,7,1); C=crv(np.array([sh,el,ha]),15); S_=[]
        for i,p in enumerate(C):
            u=i/14; w=np.interp(u,[0,.5,.9,1],[8.5,6.2,5.6,4.6]); dr=np.interp(u,[0,.35,.62,.9,1],[1,1.3,3.6,6.4,5.9]); e=np.arange(22)/22*2*np.pi; d=unit(np.gradient(C,axis=0)[i]); sd=unit(np.cross(d,V(0,0,1))); up=V(0,0,1)*.8+np.cross(sd,d)*.2; fl=np.interp(u,[0,.5,1],[1,.8,.62]); S_.append([p+sd*w*fl*math.cos(x)*(1+.10*math.sin(7*x)*min(1,2*u))*(1-.45*max(0,-math.sin(x))*min(1,1.6*u))+up*w*(math.sin(x) if math.sin(x)>0 else math.sin(x)*dr*(1+.05*math.sin(5*x))) for x in e])
        g.loft(np.array(S_),'b_statue',True,True,None,(True,True))
        for k in range(4): y=5.5-3.6*k; g.sweep([ha+V(-s*.5,y*.55,-1),bowl+V(s*17.5,y,3.5),bowl+V(s*16.9,y*.96,8.4),bowl+V(s*13.2,y*.92,7.4)],1.25,'b_statue',7,n=8)
    for s in(-1,1): g.sweep([V(s*17,lean(160)-9,161),V(s*9,lean(148)-15,147),V(0,lean(138)-17.5,137)],3.,'b_statue',8,n=10)      # the hood's hem, laid over the breast
    a=np.arange(24)/24*2*np.pi; g.loft(np.array([np.stack([bowl[0]+q*np.cos(a),bowl[1]+q*np.sin(a),np.full(24,bowl[2]+z)],1) for q,z in((3,-7),(9,-5),(15,1),(17,6.5),(18.4,7.4),(17.2,8.2),(14.4,2),(0.3,.5))]),'b_green',True,True,None,(True,False))
    for z,s in((-10,38),(-3,34)): g.box((0,0,z),(2*s,2*s*.9,8),'b_rib')
    g.bowl=bowl+V(0,0,9); return g
FIG=[((-74,-220,0),34),((74,-220,0),-34)]          # foot, turn: both look in over the rift and a little out to whoever comes
CAV=V(0,70,0); PASS=V(-178,26,0)
def hidden():
    """the hidden stair: from the ledge in the hollow up into the south-west wing"""
    g=Geo('HiddenStair'); R=11.; n=40; c=PASS; a0=0.; r=rng(2); a=np.arange(20)/20*2*np.pi; z0,z1=8.,FLOOR+14; n0=0
    zs=np.arange(z0-2,z1+.1,(z1-z0+2)/12)
    for i in range(len(zs)-1):
        for j in range(20):
            m=(a[j]+a[(j+1)%20]/1 if j<19 else a[j]+2*np.pi)/2 if False else a[j]+np.pi/20
            if math.cos(m)>.80 and (zs[i]<18): continue
            q=[V(c[0]+R*math.cos(w),c[1]+R*math.sin(w),z) for w,z in((a[j],zs[i]),(a[j]+np.pi/10,zs[i]),(a[j]+np.pi/10,zs[i+1]),(a[j],zs[i+1]))]; g.add(q,[[0,1,2,3]],[np.array([((j+e)*3.45/30,(zs[i+h])/30) for e,h in((0,0),(1,0),(1,1),(0,1))])],'b_stone')
    g.inward(0,lambda p:V(c[0],c[1],p[2])); g.sweep([(c[0],c[1],z0-2),(c[0],c[1],z1-4)],1.7,'b_rib',8); N=int((FLOOR+2-z0)/1.5)
    for k in range(N):
        w=a0+k*.36; u=V(math.cos(w),math.sin(w),0); g.box(V(c[0],c[1],0)+u*6.3+V(0,0,z0+1.5*(k+1)-.9),(9.6,4.5,1.8),'b_stone',np.stack([u,V(-u[1],u[0],0),V(0,0,1)],1),taper=1.)
    g.disc((c[0],c[1],z0-1),R+.5,-1,1,'b_stone',20)
    x0,x1=c[0]+R*.86,-124.; n1=len(g.f); L=lancet(10.5,13.5,5)
    P=np.array([[V(x,c[1]+q[0],z0-.2+q[1]) for q in L] for x in(x0,x1)]); g.loft(P,'b_stone',smooth=False); g.inward(n1,lambda p:V(p[0],c[1],z0+5)); g.box(((x0+x1)/2,c[1],z0-1.1),(x1-x0+4,11,2),'b_pan'); g.sweep([(x1+.5,c[1]+q[0],z0-.2+q[1]) for q in L],1.2,'b_rib',6,up=(1,0,0)); g.top=(c,N,a0,z0); return g
def cavern():
    """Where It Lies: a hollow under the keep, open upwards into the keep's own shaft"""
    n=96; a=np.arange(n)/n*2*np.pi-np.pi/2; R_=152+14*np.sin(a*3+1)+9*np.sin(a*5); U=plan(64,51,n); ang=np.arctan2(U[:,1],U[:,0]); rows=[]
    rim=np.array([[np.interp((w+np.pi)%(2*np.pi)-np.pi,np.sort(ang),U[np.argsort(ang)][:,k],period=2*np.pi) for k in(0,1)] for w in a]); 
    zs=[(-14,1.),(6,1.01),(18,1.03),(30,1.03),(42,1.01),(54,.97),(64,.90),(73,.80),(80,.68),(85,.55),(88.5,.40),(90.5,.24),(91.5,.10),(92,0.)]
    Q=[]
    for z,k in zs: p=np.stack([rim[:,0]*(1-k)+(CAV[0]+R_*np.cos(a))*k,rim[:,1]*(1-k)+(CAV[1]+R_*.93*np.sin(a))*k,np.full(n,z)],1); c1,e1=cellv(a*150+300,p[:,2]*.8,30,24,3); c2,e2=cellv(a*150+300+.2*z,p[:,2],13,11,4); o=((c1-.5)*15+(c2-.5)*6-6*np.clip(1-e1/.14,0,1)+4*N2(p))*min(1,k*2.2); d=p-np.array([0,70,40]); d/=np.linalg.norm(d,axis=1)[:,None]; Q.append(p+d*o[:,None])
    Q=np.array(Q); g=Geo('CavernRock'); c=n
    for i in range(len(zs)-1):
        for j in range(n):
            q=[Q[i,j],Q[i,(j+1)%n],Q[i+1,(j+1)%n],Q[i+1,j]]; m=sum(q)/4
            if m[1]<0 and abs(m[0])<34 and m[2]<60: continue
            if m[0]<-112 and abs(m[1]-PASS[1])<8.5 and 4<m[2]<22: continue
            uv=[((j+e)*150/n*2*np.pi/52,-(zs[i+f][0]+(1-zs[i+f][1])*110)/52) for e,f in((0,0),(1,0),(1,1),(0,1))] if i<6 else [(p[0]/52,p[1]/52) for p in q]; g.add(q,[[0,1,2],[0,2,3]],[np.array([uv[k] for k in(0,1,2)]),np.array([uv[k] for k in(0,2,3)])],'b_bed')
    g.inward(0,lambda c:V(0,70,45) if c[2]<80 else V(c[0]*.9,70+(c[1]-70)*.9,0)); g.wound=True; L=Geo('CavernLedge')
    for lo,hi in((.0,1.),):                                     # the walk along the wall, broken where the water comes in
        t=np.linspace(-math.pi/2+.36,1.5*math.pi-.36,110); r1=np.interp((t+np.pi/2)%(2*np.pi),a+np.pi/2,R_,period=2*np.pi); w=30+9*np.sin(t*4+.5)+5*np.sin(t*11); ins=lambda f,z,jit=0:np.stack([CAV[0]+(r1-w*f+jit)*np.cos(t),CAV[1]+(r1-w*f+jit)*.93*np.sin(t),z],1); j=2.5*np.sin(t*37)+1.6*np.sin(t*61)
        L.loft(np.array([ins(-.5,np.full(110,8.4)),ins(.45,8+.5*np.sin(t*23)),ins(.96,7.8+.4*np.sin(t*31),j),ins(1.05,np.full(110,5.5),j),ins(1.02,np.full(110,1.),j*1.6),ins(1.16,np.full(110,-12.),j)]),'b_pan',smooth=False); L.both=True
    # the keep's shaft over it, with two galleries and the beams the rods hang from
    S=Geo('KeepShaft'); P=plan(64,51,28); S.loft(np.array([np.c_[P*f,np.full(28,z)] for z,f in((91,1.),(104,1.),(200,1.),(300,.97))]),'b_stone',True,False); S.add([V(*p,300) for p in P*.97],[list(range(28))],[P/30],'b_stone'); S.inward(0,lambda c:V(0,0,c[2] if c[2]<299 else 0)); 
    H=Geo('HallOfHours')
    for z in(104,186):
        I_=plan(49,36,28); H.loft(np.array([np.c_[q,np.full(28,zz)] for q,zz in((P,z),(I_,z),(I_*.99,z-4),(P,z-9))]),'b_stone',True,False)
        for i in range(28): p=V(*I_[i]*1.03,z); q=V(*I_[(i+1)%28]*1.03,z); H.beam(p,p+V(0,0,4.6),.55,mat='b_foot'); H.beam(p+V(0,0,4.5),q+V(0,0,4.5),.45,mat='b_foot'); H.beam(p+V(0,0,2.4),q+V(0,0,2.4),.28,mat='b_foot')
        for i in range(0,28,2): p=V(*P[i]*.99,z); nn=unit(V(-P[i][0],-P[i][1],0)); H.loft(np.array([[p+nn*d+V(-nn[1],nn[0],0)*e*2.2+V(0,0,y) for e,d in((-1,0),(-1,4),(1,4),(1,0))] for y in(0,82 if z<150 else 112)]),'b_rib',True,False)
    for x in np.linspace(-40,40,5): H.beam((x,-52,282),(x,52,282),4.5,6,'b_rib')
    return [g,L,S,H]
def old():
    """what lies there. It comes out of one wall and goes into the other. Heavy folds that sag and press on each other, old closed scars, salt where the water has dried"""
    g=Geo('WhatLiesThere'); X=Geo('SaltCrust'); K=crv(np.array([(-215,120,-16),(-150,104,2),(-84,80,19),(-10,62,25),(62,66,19),(132,92,0),(205,128,-22)],float),250); m=76; a=np.arange(m)/m*2*np.pi; t=np.gradient(K,axis=0); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(K,axis=0),axis=1))]; Q=[]; O=[]; r_=rng(21); SC=[(120,1.1,62,.9,1.),(171,.5,40,-.7,.8),(262,2.0,70,.5,1.),(301,.75,46,1.0,.9),(352,1.5,52,-.5,.8)]; va=(a+np.pi)%(2*np.pi)-np.pi
    for i,c in enumerate(K):
        d=unit(t[i]); sd=unit(np.cross(d,V(0,0,1))); up=np.cross(sd,d); r=35+5*math.sin(s[i]*.011+.5); sag=1+.10*np.maximum(0,-np.sin(a)); P=c+np.cos(a)[:,None]*sd*(r*1.12*sag)[:,None]+np.sin(a)[:,None]*up*r
        q=(s[i]+9*np.sin(a*2+s[i]*.021)+9*N1(P*2)+4*N2(P)-7*np.maximum(0,-np.sin(a)))/23.; u=q%1; n_=np.floor(q); big=.65+.7*((np.sin(n_*12.9898)*43758.5)%1); fold=(np.clip(u/.78,0,1)**.55)*(1-np.clip((u-.78)/.22,0,1)**1.6)         # leans over on the next one
        fine=np.abs(np.sin((q*3.3+.8*N2(P*1.3)+.3*np.sin(a*9))*math.pi)); wr=np.sin(q*2*math.pi*7+4*N2(P*1.5)+2.5*np.sin(a*6)); o=7.4*big*(fold-.72)+1.5*(fine**.6-.6)+.34*wr+3.4*N1(P*1.6)+.5*N3(P)
        u2=(s[i]-218)/36; v=(va-.42)/.46; e=u2*u2+v*v; lid=np.exp(-((e-.0)/.9)**2); o=o*(1-.72*np.clip(1.3-e,0,1))+6.5*lid-7.5*np.exp(-((v+.16*(1-u2*u2))/.07)**2)*(1 if abs(u2)<1 else 0)*max(0,1-u2*u2)**.6-2.6*np.exp(-((e-1.3)/.16)**2)+1.5*np.exp(-((e-1.75)/.2)**2)-1.6*np.exp(-((e-2.3)/.22)**2)
        for s0,a0,l,sl,k in SC: w=(s[i]-s0)/l; x=(va-a0-sl*w*.9-.05*math.sin(s[i]*.3))*r; f_=max(0,1-w*w*4)**.5; o+=k*f_*(-2.5*np.exp(-(x/1.3)**2)+1.5*np.exp(-((np.abs(x)-3.2)/1.5)**2))
        rad_=(np.cos(a)[:,None]*sd+np.sin(a)[:,None]*up); p=P+rad_*o[:,None]; Q.append(p); O.append(np.stack([fold*0+o,np.full(m,1.)],1))
    Q=np.array(Q); g.loft(Q,'b_old',True,True); g.C=K
    # salt: low crusts, thick where it touches the ledge's height and in the folds' lee
    n0=0
    for _ in range(5200):
        i=int(r_.integers(20,230)); j=int(r_.integers(0,m)); p=Q[i,j]; 
        if p[2]<4 or p[2]>52: continue
        nb=(Q[i-2,j]+Q[i+2,j])/2; cen=K[i]; out=unit(p-cen); dep=(nb-p)@out; want=.9*math.exp(-((p[2]-11)/7.)**2)+.5*(dep>.9)*math.exp(-p[2]/40)
        if r_.random()>want or n0>680: continue
        if abs(s[i]-218)<44 and p[1]<62: continue
        n0+=1; k=r_.uniform(.35,1.5); tx=unit(np.cross(out,V(.3,.2,1))); ty=np.cross(out,tx); b=np.arange(6)/6*2*np.pi+r_.uniform(0,1); rr=k*r_.uniform(.65,1.35,6); f0=lambda f,h:np.array([p+out*(h*r_.uniform(.7,1.2))+(tx*math.cos(w)+ty*math.sin(w))*q*f for w,q in zip(b,rr)]); X.loft(np.array([f0(1.1,-.35),f0(.6,.34*k)]),'b_salt',True,False,None,(False,True))
    return [g,X]
def gauges():
    """his instruments: three great callipers on stone feet; every point stops a hand's breadth from the skin"""
    g=Geo('Callipers'); 
    for x,y,c,tn in((-74,77,19,-.25),(48,64,21,.10),(108,82,6,.36)):
        d=V(math.cos(tn),math.sin(tn),0); n=V(-d[1],d[0],0); R=52; c=V(x,y,c); A=np.linspace(-.28,math.pi+.28,30)
        for o in(-2.2,2.2): g.sweep([c+d*o+n*R*math.cos(q)+V(0,0,R*math.sin(q)) for q in A],1.25,'b_green',6)
        for q in np.linspace(-.1,math.pi+.1,15): p=c+n*R*math.cos(q)+V(0,0,R*math.sin(q)); g.beam(p-d*2.6,p+d*2.6,.9,mat='b_green'); g.beam(p,p-(n*math.cos(q)+V(0,0,math.sin(q)))*(3 if int(q*10)%2 else 5),.35,mat='b_green')
        for q in(.35,1.05,1.75,2.5): u=n*math.cos(q)+V(0,0,math.sin(q)); g.sweep([c+u*(R+9),c+u*(R-2),c+u*41.5],.01,'oldiron',5) if False else g.loft(np.array([[c+u*k+(d*a_+np.cross(d,u)*b_)*w for a_,b_ in((1,0),(0,1),(-1,0),(0,-1))] for k,w in((R+11,1.1),(R-2,.9),(44,.5),(41.6,.05))]),'oldiron',True,False); g.disc(c+u*(R+11)-V(0,0,1),1.9,-1,1.,'b_green',10)
        for s in(-1,1): f=c+n*s*R*.99; g.loft(np.array([[V(f[0],f[1],0)+d*a_*w+n*b_*w+V(0,0,z) for a_,b_ in((-1,-1),(1,-1),(1,1),(-1,1))] for z,w in((-14,9.5),(c[2]-20,7.6),(c[2]-18,8.6),(c[2]-13,8.6))]),'b_stone',True,False,None,(False,True))
    return g
def desk():
    """where he writes down when. The page for why is open too, and empty. Built at 0,0,0, sitter's side -y"""
    g=Geo('HourDesk'); g.box((0,0,3.35),(11,4.6,.45),'wooddamp'); [g.box((x,y,1.6),(.6,.6,3.2),'wooddamp') for x in(-4.9,4.9) for y in(-1.8,1.8)]; g.box((0,1.9,2.2),(9.4,.3,1.8),'wooddamp'); g.box((0,-4.4,1.9),(4.4,1.8,.35),'wooddamp'); [g.box((x,-4.4,.9),(.4,1.5,1.8),'wooddamp') for x in(-1.7,1.7)]
    for x,yaw,w in((-2.9,8,1.),(1.5,-5,1.)):
        R=rz(yaw); g.box((x,-.3,3.66),(4.1,2.9,.16),'b_foot',R)
        for s_ in(-1,1): u=np.linspace(0,1,6); P=np.array([[V(s_*(.06+1.85*q),yy,.16+.20*math.sin(math.pi*min(1,q*1.15))**.7) for q in u] for yy in(-1.3,1.3)]); g.loft(P@R.T+V(x,-.3,3.66),'page',smooth=True); 
        if x<0: [g.box(V(x,-.3,3.66)+R@V(s_*1.02,-1.02+.2*k,.385),(1.25-.5*((k*7)%3==0),.055,.012),'ink',R) for s_ in(-1,1) for k in range(11)]
    for k,(x,y,z,w,m) in enumerate(((-4.6,1.2,3.6,2.4,'b_foot'),(-4.5,1.1,4.05,2.2,'b_slate'),(-4.7,1.2,4.5,2.,'b_foot'),(4.4,1.1,3.6,2.3,'b_slate'))): g.box((x,y,z+.2),(w,1.7,.42),m,rz(k*7-8)); g.box((x+.05,y-.03,z+.2),(w*.98,1.72,.30),'page',rz(k*7-8))
    g.disc((3.9,-.9,3.58),.3,0,.55,'glassrock',8); g.sweep([(3.9,-.9,4.),(4.3,-.7,5.3)],.05,'page',4); g.both=True; return g
SWING=.085
def rods(lean=SWING):
    """rows of weights, one row for each of the great ones. They should all swing by themselves"""
    g=Geo('Rods'); r=rng(11); d=unit(V(.35,-1,0)); g.at=[]
    for i,x in enumerate(np.linspace(-32,32,5)):
        for y in np.linspace(-21,21,4 if i in(0,4) else 5):
            L=[176,168,182,172,179][i]+r.uniform(-2.5,2.5); top=V(x,y,279); u=unit(V(0,0,-1)+d*math.tan(lean)); e=top+u*L; g.beam(top,e,.55,mat='b_green'); R=fr(unit(np.cross(u,V(1,0,0))),u); a=np.arange(18)/18*2*np.pi; ax=unit(np.cross(u,d)); k_=r.uniform(.85,1.25); b2=np.cross(u,ax); g.loft(np.array([[e+u*(z*k_-5)+(ax*math.cos(q)+b2*math.sin(q))*w*k_ for q in a] for z,w in((-1.2,.3),(-1,1.1),(0,1.2),(.4,2.6),(1.4,3.25),(2.6,3.3),(3.2,2.9),(3.3,3.3),(3.9,3.2),(5.6,2.3),(7.6,1.1),(9.6,.35),(11.6,.03))]),'b_green',True,True); g.at.append(e)
    return g
def quay():
    """the grey quay in the rift's west wall, the stair up to the floor, and the old planks that go on under it towards the keep"""
    s,S,R_,L_=sides(); f=lambda q,o:np.array([np.interp(q,s,(L_+S*o)[:,k]) for k in range(3)]); d=lambda q:unit(f(q+2,0)-f(q-2,0)); g=Geo('GreyQuay'); W=Geo('RiftPlanks'); a0,a1=96.,172.
    for q in np.arange(a0,a1,9.5): u=d(q+4.5); g.box(f(q+4.7,5.5)+V(0,0,-1.5),(9.45,23,15),'b_stone',np.stack([u,V(-u[1],u[0],0),V(0,0,1)],1))
    n=60; rise=(FLOOR-6)/n; run=2.45
    for k in range(n): q=a0+12+k*run; u=d(q); z=6+rise*(k+1); g.box(f(q,1.5)+V(0,0,z-2.6),(run+.5,13,5.2),'b_stone',np.stack([u,V(-u[1],u[0],0),V(0,0,1)],1))
    for k in range(0,n+1,5): q=a0+12+k*run; z=6+rise*k; p=f(q,7.2)+V(0,0,z); g.beam(p,p+V(0,0,4.6),.5,mat='oldiron'); k and g.beam(f(q-5*run,7.2)+V(0,0,z-5*rise+4.3),p+V(0,0,4.3),.3,mat='oldiron')
    u=d(a0+12+n*run+5); g.box(f(a0+12+n*run+5,-3)+V(0,0,FLOOR-2.4),(15,24,5.6),'b_stone',np.stack([u,V(-u[1],u[0],0),V(0,0,1)],1))
    for k in range(3): q=a0+8+k*26; p=f(q,15.6); g.beam(V(p[0],p[1],-8),V(p[0],p[1],10.5),1.5,mat='wooddamp'); g.disc(V(p[0],p[1],10.5),1.05,0,.5,'oldiron',8)
    r=rng(3); q=a1-2
    while f(q+10,0)[1]<-112:
        l=r.uniform(8,11); u=d(q+l/2); M=np.stack([u,V(-u[1],u[0],0),V(0,0,1)],1); z=6.2+r.uniform(-.3,.3)
        for o in(3.,5.3): W.box(f(q+l/2,o+1.6)+V(0,0,z),(l,2.1,.45),'wooddamp',M)
        for e in(.15,.85): p=f(q+l*e,0); W.beam(f(q+l*e,-3)+V(0,0,z-.6),f(q+l*e,7.9)+V(0,0,z-.6),.7,mat='oldiron'); W.beam(f(q+l*e,-1)+V(0,0,z-5),f(q+l*e,6.8)+V(0,0,z-.8),.5,mat='oldiron')
        q+=l+(.25 if r.random()<.72 else r.uniform(3.5,6.))
    W.end=f(q,4.6)
    def run_(P,wide=4.4):                                           # planks laid along points, for the turn through the water arch
        for a,b in zip(P[:-1],P[1:]):
            a,b=V(*a),V(*b); u=unit(b-a); M=np.stack([u,V(-u[1],u[0],0),V(0,0,1)],1); m=int(np.ceil(np.linalg.norm(b-a)/2.3)); n_=np.linalg.norm(b-a)
            for o in(-1.5,1.5): W.box((a+b)/2+V(-u[1],u[0],0)*o+V(0,0,-.55),(n_+1.5,.6,.6),'wooddamp',M)
            for k in range(m): W.box(a+u*(k+.5)*n_/m+V(0,0,r.uniform(-.06,.06)),(n_/m-.16,wide+r.uniform(-.7,.7),.4),'wooddamp',M)
    run_([W.end+V(0,0,0),V(-20.5,-98,6.1),V(-20.5,-54,6.1),V(-46,-52,7.9),V(-58,-50,8.2)])
    g.lamp=[f(a0+18,13)+V(0,0,6),f(330,1)+V(0,0,16),f(s[-1]-60,8)]; return [g,W]
def parts():
    r,Q,t,S=ring(); G=r+needles(Q,t)+riftwalls()+floor()+floorlines()+[pools()]+keep()+[portal(),bridge(),links_(),flyers()]+[wing(*w) for w in WINGS]+star()+quay()+cavern()+[hidden()]+old()+[gauges(),rods()]; return G
if __name__=='__main__':
    for g in parts(): print(g.name,g.tris(),sorted(set(g.m)))
    print(figure('StandingFigure',3).tris())
