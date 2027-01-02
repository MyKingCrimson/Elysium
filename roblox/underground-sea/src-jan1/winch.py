"""The winch hall under the overhang of the Rope Harbour, and its way in from the mines' gallery. Harbour's own numbers: x east, y north, z up, sea 0, floor 360.
python3 winch.py info -> numbers for the installer"""
import sys; sys.path[:0]=['/tmp/k','/tmp/m','/tmp/o1']
from cave import *; import pieces as P_, geo; from geo import *; import math,json
geo.TILE.update(basalt_col=64.,rock_beds=28.,woodwet=14.,wooddamp=14.,woodworn=14.,cave=34.,hemp=4.,gravel=14.); Z0=360.; CF=(-246.,-88.); RUNS=7; STEP=(81.66306754436823,-6.114134243999892); REACH=22.
CA=V(150+REACH,500,Z0); _w=math.hypot(STEP[0]*RUNS+2*REACH,STEP[1]*RUNS); CB=V(-236.,500-math.sqrt(_w**2-(CA[0]+236)**2),Z0)
# heading of the seven pieces, in the harbour's plane: each starts and ends looking the same way, 6 studs to its left (Roblox -Z = the harbour's +y)
_a=math.atan2(CB[1]-CA[1],CB[0]-CA[0])-math.atan2(-STEP[1]*RUNS,STEP[0]*RUNS+2*REACH); HEAD=V(math.cos(_a),math.sin(_a),0); LEFT=V(-HEAD[1],HEAD[0],0)
START=[CA+HEAD*REACH+(HEAD*STEP[0]+LEFT*-STEP[1])*i for i in range(RUNS)]; BOX=[]        # unseen boxes that carry and hold people: centre, size, yaw
def solid(c,s,yaw=0.,kind='floor'): BOX.append((tuple(round(float(q),2) for q in c),tuple(round(float(q),2) for q in s),round(float(yaw),2),kind))
def pillar(g,x,y,z0,z1,R,seed,caps=(True,True),tone=3,face=None):
    """one basalt pillar; face = only the sides that look that way"""
    r=np.random.default_rng(seed); a0=r.uniform(0,1); zs=[z0]
    while z1-zs[-1]>34: zs.append(zs[-1]+r.uniform(16,30))
    zs.append(z1); hx=lambda k:V(math.cos(a0+k*math.pi/3),math.sin(a0+k*math.pi/3),0)
    for i,(p,q) in enumerate(zip(zs[:-1],zs[1:])):
        c=V(x,y,0)+V(*r.uniform(-.5,.5,2),0)*(i>0); v0=r.random()
        for k in range(6):
            n=unit(hx(k)+hx(k+1))
            if face is not None and n@face<-.3: continue
            s=int(np.clip(tone+r.integers(-1,2),0,6)); g.add([c+hx(k)*R+V(0,0,p),c+hx(k+1)*R+V(0,0,p),c+hx(k+1)*R+V(0,0,q),c+hx(k)*R+V(0,0,q)],[[0,1,2,3]],[np.array([((s+.03+.94*e)/8,v0+k*.37+z/64) for e,z in((0,p),(1,p),(1,q),(0,q))])],'basalt_col'); g.fc.append(n)
        for on,z,d in((caps[1] or i<len(zs)-2,q,1),(caps[0] and i==0,p,-1)):
            if on: g.add([c+hx(k)*R+V(0,0,z+r.uniform(-.5,.3)*(d<0)) for k in range(6)],[list(range(6))],[np.array([(.9375+.055*hx(k)[0],v0+.055*hx(k)[1]) for k in range(6)])],'basalt_col'); g.fc.append(V(0,0,d))
def new(n): g=Geo(n); g.fc=[]; return g
def done(g):
    """faces added by the kit's own shapes turn outwards by themselves; pillars and vaults know their side"""
    n=len(g.f); fc=g.fc
    def turn(bm):
        bm.faces.ensure_lookup_table()
        for i,f in enumerate(list(bm.faces)):
            d=g.side.get(i)
            if d is not None:
                f.normal_update()
                if np.array(f.normal)@d<0: f.normal_flip()
    g.turn=turn; return g
class G2:
    """a pillar mesh and a timber mesh kept apart, so the kit's outward rule works for the timber"""
def face(g,q,uv,mat,n): g.add(q,[list(range(len(q)))],[np.array(uv,float)],mat); g.fc.append(unit(n))
def noise(seed,k=7):
    r=np.random.default_rng(seed); W_=[(r.normal(0,1,3)*f,r.uniform(0,6.3),1/f**.8) for f in(.10,.16,.27,.45,.8) for _ in range(k)]; n=math.sqrt(sum(a*a for _,_,a in W_)/2)
    return lambda P: sum(a*np.sin(P@w+p) for w,p,a in W_)/n
def skin(g,Q,mat,into,keep=None,smooth=True):
    """a rock skin over a grid of points, seen from the side of `into`; keep(i,j) leaves holes"""
    Q=np.asarray(Q); r,c=Q.shape[:2]; du=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=1),axis=2).mean(0))]/geo.TILE[mat]; dv=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=2).mean(1))]/geo.TILE[mat]; o=len(g.p); ks=[(i,j) for i in range(r-1) for j in range(c-1) if keep is None or keep(i,j)]
    P=Q.reshape(-1,3); F=[]; U=[]
    for i,j in ks:
        q=[(i,j),(i,j+1),(i+1,j+1),(i+1,j)]; p=[Q[t] for t in q]; n=into(sum(p)/4)-sum(p)/4
        for t in((0,1,2),(0,2,3)):
            if np.linalg.norm(np.cross(p[t[1]]-p[t[0]],p[t[2]]-p[t[0]]))<.02: continue
            F.append([q[k][0]*c+q[k][1] for k in t]); U.append(np.array([(du[q[k][1]],dv[q[k][0]]) for k in t])); g.fc.append(unit(n))
    g.add(P,F,U,mat,smooth)
def arch(w,h,n=15): t=np.linspace(math.pi,0,n); x=np.cos(t); z=np.sin(t); return np.stack([w*np.sign(x)*np.abs(x)**.55,np.where(z<1e-6,-1.,h*np.abs(z)**.5)],1)
def lump(g,c,s,seed,mat='cave'):
    """a fallen stone, its faces turned outwards like all the rock"""
    t=Geo('t'); chunk(t,(0,0,0),s,seed,mat,cuts=5); P=np.array(t.p); m=P.mean(0); k=len(t.f); g.add(P+V(*c),t.f,t.uv,mat); g.fc+= [unit(P[list(f)].mean(0)-m) for f in t.f]; assert len(t.f)==k
def table(w,c,doors):
    """the turning floor: planks cut round, flush with an iron ring; a pair of rails for every way in, and they meet the rails outside"""
    R=9.9; D=unit(doors[-1]); S=V(-D[1],D[0],0); r=np.random.default_rng(int(abs(c[0]))); hw=R/5
    for i in range(10):
        y0,y1=-R+i*hw+.05,-R+(i+1)*hw-.05; e=lambda y,s:s*math.sqrt(max(R*R-y*y,0)); ys=np.linspace(y0,y1,4); E=[(e(y,-1),y) for y in ys[::-1]]+[(e(y,1),y) for y in ys]; uo=(int(r.integers(0,12))+.5)/12; vo=r.random()
        w.add([c+D*a+S*b for a,b in E],[list(range(8))],[np.array([(uo+(b-(y0+y1)/2)/hw/12*.9,vo+a/14) for a,b in E])],'wooddamp' if i in(3,4,5,6) else 'woodwet')
    w.turnup=True; k=48; a=np.arange(k)/k*2*np.pi; ring=lambda q,z:np.stack([c[0]+q*np.cos(a),c[1]+q*np.sin(a),np.full(k,c[2]+z)],1)
    w.loft(np.array([ring(R-.35,-.3),ring(R-.35,.07),ring(R+.7,.07),ring(R+.7,-.3)]),'iron',True,False)
    for j,d in enumerate(doors):
        d=unit(d); s=V(-d[1],d[0],0); z=.16-.07*(j%2)
        for q in(-1,1): w.beam(c+s*q*1.9-d*(R-.4)+V(0,0,z),c+s*q*1.9+d*(R-.4)+V(0,0,z),.3,.3,mat='iron'); w.beam(c+s*q*1.9+d*(R+.72)+V(0,0,z),c+s*q*1.9+d*(REACH+.4)+V(0,0,z),.3,.3,mat='iron')
        for i in range(5): p=c+d*(R+1.9+2.4*i); w.beam(p-s*3.1+V(0,0,-.03),p+s*3.1+V(0,0,-.03),.95,.22,'wooddamp')
    D=unit(unit(doors[0])*.2+unit(doors[-1])); D=unit(V(-D[1],D[0],0)); w.beam(c+D*9.0+V(0,0,-.2),c+D*9.9+V(0,0,4.2),.5,mat='wooddamp'); w.beam(c+D*9.5+V(0,0,3.1),c+D*13.6+V(0,0,3.5),.42,mat='wooddamp')      # the bar it is pushed round with
def room(name,c,doors,seed):
    """a round room where carts are turned, in settled rock. doors: directions (unit vectors) of the openings, 10 wide, 10 high"""
    g,w=new(name+'Rock'),Geo(name); R=REACH-1.; r=np.random.default_rng(seed); nz=noise(seed*11); n=60; a=np.arange(n+1)/n*2*np.pi+.05; rows=[]
    for k,z in((1.,-1.2),(1.02,1.6),(1.0,4.4),(1.03,7.2),(.99,9.8),(.95,12.2),(.84,14.6),(.66,16.6),(.43,18.0),(.2,18.7),(.0,18.9)):
        P=np.stack([c[0]+(R+1.5)*k*np.cos(a),c[1]+(R+1.5)*k*np.sin(a),np.full(n+1,c[2]+z)],1); q=nz(P*V(1,1,1.7)); bed=.45*np.sign(np.sin(z*1.9+nz(P*.35)*1.6)); out=np.stack([np.cos(a),np.sin(a),0*a],1); P=P+out*(np.clip(q,-1.6,1.6)*.75+bed)[:,None]*min(1,k*1.4)+np.stack([0*a,0*a,np.clip(nz(P+50),-1.5,1.5)*(.7 if z>9 else .1)*min(1,k*2)],1); P[-1]=P[0]; rows.append(P)
    rows=np.array(rows); mid=(a[:-1]+a[1:])/2; zs=rows[:,:,2].mean(1)-c[2]
    def keep(i,j): d=V(math.cos(mid[j]),math.sin(mid[j]),0); return not any(d@unit(q)>math.cos(.30) and zs[i]<11.4 for q in doors)
    skin(g,rows,'cave',lambda p:c+V(0,0,5),keep)
    k=48; t=np.arange(k+1)/k*2*np.pi
    for r0,r1 in((10.55,16.),(16.,R+4)):
        q=[[c+V(math.cos(x)*rr,math.sin(x)*rr,0) for x in t] for rr in(r0,r1)]
        for j in range(k): f=[q[0][j],q[1][j],q[1][j+1],q[0][j+1]]; face(g,f,[(p[0]/34,p[1]/34) for p in f],'cave',V(0,0,1))
    f=[c+V(math.cos(x),math.sin(x),0)*10.8+V(0,0,-.9) for x in t[:-1]]; face(g,f,np.zeros((k,2))+.05,'cave',V(0,0,1))
    for i in range(26):
        x=r.uniform(0,6.28); d=V(math.cos(x),math.sin(x),0)
        if any(d@unit(q)>math.cos(.42) for q in doors): continue
        z=r.uniform(.5,1.9); p=c+d*(R+.6-z*.4); lump(g,(p[0],p[1],c[2]+z*.25),(z*1.5,z*1.3,z),seed*40+i)
    table(w,c,doors)
    for d in doors:
        d=unit(d); s=V(-d[1],d[0],0); p=c+d*(R+.4); nn=noise(seed*13+int(d[0]*9)); wide=7.0 if abs(d[1]+1)<.01 else 5.9; rings=[]
        for e,w_,h_ in((.2,10.5,15.),(1.4,8.2,12.8),(3.2,wide+.5,11.9),(5.4,wide+.2,11.5),(7.4,wide,11.3)):
            A=arch(w_,h_); P=np.array([p+d*e+s*x+V(0,0,z) for x,z in A]); o=np.array([s*x+V(0,0,z-5) for x,z in A]); o/=np.linalg.norm(o,axis=1)[:,None]; rings.append(P+o*np.clip(nn(P),0,1.5)[:,None]*.6)
        skin(g,rings,'cave',lambda q:p+d*((q-p)@d)+V(0,0,5))
        for k in(-1,1): w.beam(p+s*k*5.0+V(0,0,-1),p+s*k*4.8+V(0,0,10.2),1.3,mat='wooddamp'); w.beam(p+s*k*4.6+V(0,0,7.6),p+s*k*2.2+V(0,0,10.1),.8,mat='wooddamp'); lump(g,p+s*k*6.4+d*-.4+V(0,0,.5),(2.,2.,2.2),seed*60+k+2)
        w.beam(p-s*6.6+V(0,0,10.7),p+s*6.6+V(0,0,10.7),1.5,mat='wooddamp')
        solid(p+d*2.4+V(0,0,-1),(13,9,2),math.degrees(math.atan2(s[1],s[0])))
        for k in(-1,1): solid(p+s*k*6.6+d*2+V(0,0,7),(2.6,8,16),math.degrees(math.atan2(s[1],s[0])),'wall')
    solid(c+V(0,0,-1),(2*R+2,2*R+2,2),0,'floor'); k=16
    for i in range(k):
        t=(i+.5)/k*2*math.pi; d=V(math.cos(t),math.sin(t),0)
        if any(d@unit(q)>math.cos(.37) for q in doors): continue
        solid(c+d*(R+1.2)+V(0,0,8),(3,2*(R+1)*math.tan(math.pi/k)+.6,20),math.degrees(t),'wall')
    return g,w
def throat():
    """the last steps through the rock; at their end stands the first faint shine of the sea"""
    g,w=new('ThroatRock'),Geo('Throat'); y0,y1=CB[1]-REACH-3.,-24.; x=CB[0]; r=np.random.default_rng(3); n=int((y0-y1)/3.4)+1; nz=noise(77); rings=[]
    for y in np.linspace(y0,y1,n):
        A=arch(7.3,13.4,17); P=np.array([(x+u,y,Z0+z) for u,z in A]); o=np.array([(u,0,z-5) for u,z in A]); o/=np.linalg.norm(o,axis=1)[:,None]; rings.append(P+o*(np.clip(nz(P*V(1,1,1.7))+.6,0,2)*.8+.35*(np.sin(P[:,2]*1.9+nz(P*.35))>0))[:,None])
    skin(g,rings,'cave',lambda q:V(x,q[1],Z0+5))
    for i in range(1,int((y0-y1)/12)+1):
        y=y0-12*i+4
        for s in(-1,1): w.beam((x+s*6.3,y,Z0-.5),(x+s*6.,y,Z0+11.4),1.1,mat='wooddamp'); lump(g,(x+s*6.6,y-4+r.uniform(-2,2),Z0+.3),(1.6,1.9,1.5),900+i*2+s)
        w.beam((x-7.6,y,Z0+11.8),(x+7.6,y,Z0+11.8),1.2,mat='wooddamp')
    for i in range(int((y0-y1)/2.)): y=y0-1-2*i; w.box((x+r.uniform(-.3,.3),y,Z0-.3),(13.4+r.uniform(-.6,.6),1.86,.55),'woodworn' if r.random()<.7 else 'wooddamp',skip=((2,-1),))
    for s in(-1,1): w.beam((x+s*1.9,y0+6,Z0+.14),(x+s*1.9,-71.6,Z0+.14),.3,.3,mat='iron')
    solid((x,(y0+y1)/2,Z0-1),(16,y0-y1+6,2)); [solid((x+s*8.2,(y0+y1)/2,Z0+7),(2.4,y0-y1+4,16),0,'wall') for s in(-1,1)]
    # the mouth in the cliff: pillars stand in a row behind the hall, broken off over its door
    for i,xx in enumerate(np.arange(-300,-190,7.4)):
        o=abs(xx-x)<9.5; yy=-20+3.5*math.sin(xx*.09)+r.uniform(-1.5,1.5); pillar(g,xx,yy,Z0+13.5 if o else 338,416,5.2,500+i,(o,False),int(r.integers(1,5)),V(0,-1,0))
        if not o and r.random()<.6: pillar(g,xx+3,yy-7,338,Z0+r.uniform(-2,10)-(6 if -282<xx<-208 else 0),4.4,540+i,(False,True),3,V(0,-1,0))
    return g,w
X0,X1,YF,YB=-281.,-211.,-120.,-22.; HX=(-266.6,-225.4); HY=(-102.6,-73.4)
GATE=(-242.2,-229.8); LEVER=V(-247.4,-69.6,Z0+1.7); AX=V(-246,-64,378.)                                                 # the one way on to the floor; the drum's axle
def hall():
    """a hull turned keel up over a floor that hangs in the air; a hole in the floor, a drum over it"""
    g=Geo('WinchHall'); r=np.random.default_rng(21); n=int((YB-YF)/2)
    for i in range(n):
        y=YF+1+2*i; seg=[(X0,HX[0]),(HX[1],X1)] if HY[0]<y<HY[1] else [(X0,X1)]
        for a,b in seg:
            a+=r.uniform(-.9,.5)*(a==X0); b+=r.uniform(-.5,.9)*(b==X1); cut=[a,b] if b-a<40 else [a,a+(b-a)*r.uniform(.2,.35),b]
            if y>HY[1]: cut=[a]+([a+r.uniform(12,22)] if r.random()<.6 else [])+[GATE[0]+r.uniform(-1.6,.6),GATE[1]+r.uniform(-.6,1.6),b]   # the way everybody walks
            for p,q in zip(cut[:-1],cut[1:]):
                worn=y>HY[1] and abs((p+q)/2+236)<3; wet=HY[0]-3<y<HY[1]+2.4 and not worn and(abs(y-HY[0])<3 or abs(y-HY[1])<2.4 or min(abs(p-HX[1]),abs(q-HX[0]))<1); m='woodworn' if worn else 'woodwet' if wet or r.random()<.16 else 'wooddamp'; g.box(((p+q)/2,y,Z0-.35+r.uniform(-.04,.04)),(q-p-.12,1.86,.65),m)
    for x,y,l,t in((-252,-37,9,0),(-270,-90,7,90),(-219,-84,8,90),(-250,-111,10,0),(-227,-32,6,0)):                     # mended places
        for k in range(2): e=V(1,0,0) if t==0 else V(0,1,0); q=V(e[1],e[0],0); g.beam(V(x,y,Z0+.06)+q*2*k-e*l/2+e*k,V(x,y,Z0+.06)+q*2*k+e*l/2+e*k,.16,1.7,'woodworn') if t else g.beam(V(x,y,Z0+.06)+q*2*k-e*l/2+e*k,V(x,y,Z0+.06)+q*2*k+e*l/2+e*k,1.7,.16,'woodworn')
    for x in(X0+2,HX[0]-1.1,HX[1]+1.1,X1-2): g.beam((x,YF-1.5,Z0-1.7),(x,YB+4,Z0-1.7),1.9,2.,'woodwet')
    for y in(YF+1.5,HY[0]-1.1,HY[1]+1.1,-48,YB): g.beam((X0-1,y,Z0-3.4),(X1+1,y,Z0-3.4),1.7,mat='woodwet')
    for x in(HX[0]+.35,HX[1]-.35): g.box((x,CF[1],Z0-.6),(.5,HY[1]-HY[0]-.3,1.7),'woodwet')                            # the wet lip of the shaft
    for y in(HY[0]+.3,HY[1]-.25): g.box((CF[0],y,Z0-.6),(HX[1]-HX[0]-.3,.4,1.7),'woodwet')
    for x in(X0+2,HX[0]-1.1,HX[1]+1.1,X1-2):                                                 # it leans on the cliff with long legs
        g.beam((x,YF+5,Z0-4),(x*.9-24.6,-30,Z0-76),2.1,mat='woodwet'); g.beam((x,-82,Z0-4),(x*.95-12.3,-26,Z0-58),1.7,mat='woodwet'); g.beam((x,-95,Z0-13),(x,-60,Z0-4),1.1,mat='woodwet')
    for k in(0,1): z=Z0-22-20*k; y=YF+5+(18+20*k)*1.25; f=lambda x,t:x+(x*.9-24.6-x)*t; t=(18+20*k)/72.; g.beam((f(X0+2,t)-2,y,z),(f(X1-2,t)+2,y,z),1.2,mat='woodwet')
    D='wooddamp'
    # posts, and the hull for a roof, its stem far out over the water
    for x in(X0+2,X1-2):
        for y in(YF+4,-98,-74,-50,-28): g.beam((x,y,Z0-3),(x,y,Z0+25),1.7,mat=D); g.beam((x,y,Z0+17),(x+(5 if x<-246 else -5),y,Z0+25),1.,mat=D)
        g.beam((x,YF+1,Z0+25.9),(x,YB,Z0+25.9),1.8,mat=D)
    for y in(YF+4,-98,-80,-50,-28): g.beam((X0,y,Z0+27.9),(X1,y,Z0+27.9),1.6,mat=D)
    Q=P_.hullsec(150,78,19,17,11,.08); Q=Q*V(1,1,-1)+V(0,0,Z0+28.9+19); R_=np.array([[0,1,0],[-1,0,0],[0,0,1.]]); T=lambda A:A@R_.T+V(-246,-78,0); n0=len(g.f); g.loft(T(Q).transpose(1,0,2),'woodtar',smooth=False); n1=len(g.f); J=Q*V(.985,.97,1)-V(0,0,.9); g.loft(T(J)[1:-1].transpose(1,0,2),'woodwet',smooth=False); g.skin=[(n0,n1,1),(n1,len(g.f),-1)]
    keel=T(np.stack([Q[:,5,0],Q[:,5,1]*0,Q[:,5,2]+.6],1)); g.sweep(keel,1.1,'woodtar',4,smooth=False)
    for i in range(2,15,2): g.sweep(T(J[i]-V(0,0,.5)),.7,D,4,smooth=False,cap=(False,False))
    # sides: boarded at the back, open towards the sea; a few boards are younger than the rest
    for x in(X0+1,X1-1):
        for i in range(24): y=-26-2*i; top=Z0+25 if i<17 else Z0+25-(i-16)*2.3; g.box((x,y,(Z0+top)/2),(.6,1.9-.05,top-Z0),'woodwet' if r.random()<.72 else 'wooddamp')
        for y,z,l in((-34,8,9),(-44,15,7),(-58,5,8)): g.beam((x+(.5 if x<-246 else -.5),y-l/2,Z0+z),(x+(.5 if x<-246 else -.5),y+l/2,Z0+z+r.uniform(-.8,.8)),.3,1.5,'woodworn',up=(0,0,1))
    def rail(a,b,mat='hemp'):
        a,b=V(*a),V(*b); L=np.linalg.norm(b-a); m=max(1,round(L/9)); [g.beam(a+(b-a)*i/m,a+(b-a)*i/m+V(0,0,4.5),.65,mat=D) for i in range(m+1)]; [g.sweep([a+(b-a)*(i+f)/m+V(0,0,z-.5*math.sin(math.pi*f)) for f in(0,.5,1)],.16,'hemp',4,cap=(False,False)) for i in range(m) for z in(4.1,2.3)]
        c=(a+b)/2; solid(c+V(0,0,2.6),(L,1.,5.2),math.degrees(math.atan2(b[1]-a[1],b[0]-a[0])),'wall')
    rail((X0+1,YF+1,Z0),(X1-1,YF+1,Z0)); rail((X0+1,YF+1,Z0),(X0+1,-74,Z0)); rail((X1-1,YF+1,Z0),(X1-1,-74,Z0)); rail((HX[0]-1,HY[0]-1,Z0),(HX[1]+1,HY[0]-1,Z0)); rail((HX[0]-1,HY[0]-1,Z0),(HX[0]-1,HY[1]+1.2,Z0)); rail((HX[1]+1,HY[0]-1,Z0),(HX[1]+1,HY[1]+1.2,Z0)); rail((HX[0]-1,HY[1]+1.2,Z0),(GATE[0],HY[1]+1.2,Z0)); rail((GATE[1],HY[1]+1.2,Z0),(HX[1]+1,HY[1]+1.2,Z0))
    for x in GATE: g.beam((x,HY[1]+1.2,Z0-2),(x,HY[1]+1.2,Z0+14.6),1.15,mat=D); s=-1 if x==GATE[0] else 1; g.beam((x,HY[1]+1.2,Z0+10.6),(x+s*3.,HY[1]+1.2,Z0+10.6),.5,mat=D); g.beam((x,HY[1]+1.2,Z0+8.2),(x+s*2.2,HY[1]+1.2,Z0+10.4),.4,mat=D)      # gate posts, an arm for a lamp on each
    # THE MACHINE. the floor's ropes: off the drum's crown, over their wheels, straight down to the floor's corners
    wheel=lambda c,R:[g.loft(np.array([np.stack([np.full(18,c[0]+x),c[1]+q*np.cos(a),c[2]+q*np.sin(a)],1) for x,q in((-.55,R+.45),(-.25,R-.05),(.25,R-.05),(.55,R+.45))]),'iron',True,False,None,(True,True)) for a in [np.arange(18)/18*2*np.pi]]
    for s in(-1,1):
        x=CF[0]+18*s; g.beam((x,-110,Z0+27.9),(x,-46,Z0+27.9),1.7,mat=D)
        for t in(-1,1):
            X=x; y=CF[1]+13*t+2.2; z=Z0+24.0; wheel((X,y,z),2.2); [g.beam((X+q,y,z-.9),(X+q,y,Z0+27.4),1.5,.35,'iron') for q in(-.95,.95)]; g.sweep([(X-1.3,y,z),(X+1.3,y,z)],.42,'iron',8); top=z+2.45; xd=AX[0]+(15.2 if t<0 else 9.)*s; a=np.linspace(0,math.pi/2,5)
            g.sweep([(xd,AX[1]-1.,AX[2]+6.05),((X+xd)/2,(y+AX[1])/2,(top+AX[2]+6.05)/2-.05),(X,y+.3,top)]+[(X,y-2.45*math.sin(q),z+2.45*math.cos(q)) for q in a]+[(X,y-2.45,z-1.)],.36,'hemp',8)
        # its bed: a trestle of heavy timber, iron block, grease
        X=AX[0]+24.4*s
        for d in(-1,1): g.beam((X,-64+8.2*d,Z0-.1),(X,-64+1.5*d,AX[2]-1.6),2.,mat=D); g.beam((X,-64+8.2*d,Z0+.35),(X+4*s,-64+8.2*d,Z0+.35),1.6,.9,D)
        g.beam((X,-70,Z0+6.5),(X,-58,Z0+6.5),1.3,mat=D); g.beam((X,-67.4,AX[2]-2.5),(X,-60.6,AX[2]-2.5),2.3,1.8,D); g.box((X,-64,AX[2]-.5),(2.,4.6,2.6),'iron'); g.box((X,-64,AX[2]+1.2),(1.7,3.,1.4),'iron'); [g.box((X,-64+1.9*d,AX[2]+1.),(.7,.6,.7),'oldiron' if 0 else 'iron') for d in(-1,1)]
        g.sweep([(X-1.3*s,-64,AX[2]-1.5,.34),(X-1.35*s,-63.7,AX[2]-3.6,.25),(X-1.35*s,-63.8,AX[2]-5.2,.1)],.34,'grease',5); solid((X,-64,Z0+5),(2.4,18,10),0,'wall')
    # the toothed wheel's catch, and the small wheel two people turn when the weight is not enough (the left side is the cliff's)
    x=AX[0]+20.8; g.beam((x,-73.6,AX[2]+7.6),(x,-66.9,AX[2]+8.0),1.,.7,'iron',taper=.6); g.sweep([(x+2.6,-73.6,AX[2]+7.6),(x-1.2,-73.6,AX[2]+7.6)],.45,'iron',8); g.beam((x+2.4,-73.6,AX[2]+7.4),(x+2.4,-73.6,Z0+27.2),.9,mat=D); g.beam((x+2.4,-73.6,Z0+27.2),(x+2.4,-80,Z0+27.2),.9,mat=D)
    zc=Z0+7.3; A_=lambda q:AX[0]+q; cog(g,(A_(22.9),-64,zc),1.9,9,1.3); g.sweep([(A_(21.4),-64,zc),(A_(26.9),-64,zc)],.38,'iron',8); g.sweep([(A_(31.2),-64,zc),(A_(33.),-64,zc)],.38,'iron',8)
    for x in(A_(26.6),A_(31.5)): g.beam((x,-64,zc),(x,-62.0,zc-1.3),.7,.4,'iron')
    g.sweep([(A_(26.6),-62.0,zc-1.3),(A_(31.5),-62.0,zc-1.3)],.3,'woodworn',8); g.beam((A_(32.7),-64,Z0),(A_(32.7),-64,zc+1),1.,mat=D)
    for i in range(4): g.box((A_(29.5),-61.2+1.9*i-1.9,Z0+2.55),(5.6,1.8,.5),'woodworn' if i in(1,2) else D)                             # the step they stand on
    for x in(27.2,31.8): [g.beam((A_(x),y,Z0),(A_(x),y,Z0+2.3),.8,mat=D) for y in(-62.4,-58.2)]
    g.box((A_(29.5),-55.6,Z0+1.1),(5.,1.6,.45),D); [g.beam((A_(x),-55.6,Z0),(A_(x),-55.6,Z0+1.),.7,mat=D) for x in(27.6,31.4)]; solid((A_(29.5),-60.3,Z0+1.4),(5.6,7.6,2.8)); solid((A_(29.5),-55.6,Z0+.66),(5.,1.6,1.32)); solid((A_(29.5),-64.6,Z0+4),(7,.8,8),0,'wall')
    # the brake: an iron band over the wooden wheel, drawn tight through a low shaft by the long lever beside the gate
    x=AX[0]-20.8; a=np.linspace(-.5,math.pi+.35,20); g.loft(np.array([np.stack([np.full(20,x+q),AX[1]-8.35*np.cos(a),AX[2]+8.35*np.sin(a)],1) for q in(-.7,.7)]).transpose(1,0,2),'iron',False,True); q=(x,AX[1]-8.35*math.cos(-.5),AX[2]+8.35*math.sin(-.5)); g.sweep([q,(x,-71.3,Z0+1.9)],.24,'iron',6); q=(x,AX[1]-8.35*math.cos(math.pi+.35),AX[2]+8.35*math.sin(math.pi+.35)); g.sweep([q,(x,-55.4,Z0+10.),(x,-55.4,Z0)],.24,'iron',6)
    g.beam((x,-69.6,Z0+1.7),(x,-71.5,Z0+1.9),.8,.5,'iron'); g.sweep([(x-1.4,-69.6,Z0+1.7),(LEVER[0]+.8,-69.6,Z0+1.7)],.36,'iron',8)
    for q in(x-1.6,-257,LEVER[0]-1.5): g.box((q,-69.6,Z0+.5),(1.2,3.,1.),D); g.box((q,-69.6,Z0+1.5),(.8,1.5,1.5),'iron')
    solid(((x+LEVER[0])/2,-69.6,Z0+1.1),(LEVER[0]-x+2,1.,2.2),0,'wall')
    # the counterweight's rope: over a wheel on the outrigger, back to the drum
    for y in(-77.2,-74.8): g.beam((-289,y,Z0+28.2),(-270,y,Z0+28.2),.9,1.4,D)
    a=np.arange(16)/16*2*np.pi; c=V(-282.2,-76,Z0+25.2); g.loft(np.array([np.stack([c[0]+q*np.cos(a),np.full(16,c[1]+e),c[2]+q*np.sin(a)],1) for e,q in((-.5,2.45),(-.2,1.95),(.2,1.95),(.5,2.45))]),'iron',True,False,None,(True,True)); [g.beam((c[0],-76+e,c[2]-.8),(c[0],-76+e,Z0+28),1.3,.3,'iron') for e in(-.85,.85)]; b=np.linspace(0,math.pi/2,5)
    g.sweep([(AX[0]-17.2,-64.8,AX[2]+6.05),(-272,-71.5,Z0+26.9),(c[0],-76,c[2]+2.3)]+[(c[0]-2.3*math.sin(q),-76,c[2]+2.3*math.cos(q)) for q in b]+[(-284.5,-76,c[2]-2)],.38,'hemp',8)
    # coal: a heap by the door, lumps and crumbs towards the gate
    a=np.arange(15)/15*2*np.pi; nz=noise(5); H=[]
    for k,z in((1,0.02),(.8,.9),(.52,2.2),(.24,3.1),(.02,3.4)): P=np.stack([-221.5+5.2*k*np.cos(a),-33+4.3*k*np.sin(a),np.full(15,Z0+z)],1); H.append(P+np.stack([nz(P*3)*.35*(k<1),nz(P*3+9)*.35*(k<1),nz(P*2)*.2*(k<1)],1))
    g.loft(np.array(H),'gravel',True,False); solid((-221.5,-33,Z0+1.2),(8,7,2.4),0,'wall')
    for i in range(26): t=r.uniform(0,1)**1.6; q=r.uniform(.25,.75); chunk(g,(-226+r.uniform(-3,4)-5*t,-37-28*t+r.uniform(-2.5,2.5),Z0+q*.25),(q*1.3,q,q*.8),800+i,'gravel',cuts=3)
    solid(((X0+X1)/2,(YF+HY[0])/2,Z0-1),(X1-X0,HY[0]-YF,2)); solid(((X0+X1)/2,(YB+HY[1])/2,Z0-1),(X1-X0,YB-HY[1]+2,2)); solid(((X0+HX[0])/2,CF[1],Z0-1),(HX[0]-X0,HY[1]-HY[0]+.1,2)); solid(((X1+HX[1])/2,CF[1],Z0-1),(X1-HX[1],HY[1]-HY[0]+.1,2))
    solid((-277.5,-53.5,Z0+8),(9,13,18),0,'wall')                                                        # the cliff's own pillar comes in here
    [solid((x,-50,Z0+12),(1.4,50,26),0,'wall') for x in(X0+1,X1-1)]; [solid(((a+b)/2,YB+1,Z0+10),(b-a,3,22),0,'wall') for a,b in((X0-2,CB[0]-7.2),(CB[0]+7.2,X1+2))]
    return g
def cog(g,c,R,teeth,wide,inner=None,tooth=1.,saw=False):
    """a toothed wheel, axle along x; saw = teeth that let it run one way only"""
    c=V(*c); t=[]; st=2*math.pi/teeth
    for i in range(teeth): t+=[(i*st,R-tooth),(i*st+.12*st,R),(i*st+.9*st,R-tooth*.9)] if saw else [(i*st,R-tooth),(i*st+.16*st,R),(i*st+.42*st,R),(i*st+.58*st,R-tooth)]
    ring=lambda x,f:np.array([c+V(x,f(q)*math.cos(a),f(q)*math.sin(a)) for a,q in t]); h=wide/2; i_=inner or .2; g.loft(np.array([ring(-h,lambda q:i_),ring(-h,lambda q:q),ring(h,lambda q:q),ring(h,lambda q:i_),ring(-h,lambda q:i_)]),'iron',True,False)
def drum():
    """turns with the ride; axle along x through the origin"""
    g=Geo('WinchDrum'); n=24; a=np.arange(n)/n*2*np.pi; ring=lambda x,R:np.stack([np.full(n,x),R*np.cos(a),R*np.sin(a)],1); g.loft(np.array([ring(x,5.2) for x in(-18.4,18.4)]),'wooddamp',True,False,None,(True,True)); r=np.random.default_rng(4)
    g.sweep([(-26.4,0,0),(26.4,0,0)],1.5,'iron',12); [g.sweep([(x-.5,0,0),(x+.5,0,0)],2.3,'iron',12) for x in(-25.9,-22.6,22.6,25.9)]
    for x in(-18.6,0,18.6): g.loft(np.array([ring(x-.5,5.),ring(x-.5,7.4),ring(x+.5,7.4),ring(x+.5,5.)]),'woodwet',True,False); [g.sweep(np.vstack([ring(x+q,7.42),ring(x+q,7.42)[:1]]),.16,'iron',4,smooth=False,cap=(False,False)) for q in(-.3,.3)]
    # two ropes, each in one piece, wound tight; pressed flat where the load has lain on them
    for s in(-1,1):
        turns=20; m=18; t=np.arange(turns*m+1)/m; x=s*(.95+t/turns*16.7); worn=np.clip(np.sin(t*.9+s)+np.sin(t*.31+2)-.6,0,1); R=5.62-.05*worn; P=np.stack([x,R*np.cos(t*2*np.pi),R*np.sin(t*2*np.pi)],1); cs=np.arange(6)/6*2*np.pi+math.pi/6; Q=[]
        for i,p in enumerate(P): u=unit(V(0,p[1],p[2])); Q.append([p+V(1,0,0)*.43*math.cos(c)+u*.43*math.sin(c)*(1-.4*worn[i]*max(math.sin(c),0)) for c in cs])
        g.loft(np.array(Q),'hemp',True,True)
    cog(g,(20.8,0,0),8.8,26,1.3,6.9,1.,True); [g.beam((20.8,-7.2*math.cos(q),-7.2*math.sin(q)),(20.8,7.2*math.cos(q),7.2*math.sin(q)),1.2,.8,'iron',up=(1,0,0)) for q in np.arange(3)*math.pi/3]
    g.loft(np.array([ring(x,R) for x,R in((-21.6,6.4),(-21.6,8.2),(-20,8.2),(-20,6.4),(-21.6,6.4))]),'woodwet',True,False); [g.beam((-20.8,-7*math.cos(q),-7*math.sin(q)),(-20.8,7*math.cos(q),7*math.sin(q)),1.2,.9,'wooddamp',up=(1,0,0)) for q in np.arange(3)*math.pi/3+.3]
    return g
def weight():
    """stones in a net, as heavy as the floor; origin at the hook"""
    g=Geo('WinchWeight'); r=np.random.default_rng(8); [chunk(g,(r.uniform(-1.7,1.7),r.uniform(-1.7,1.7),-7-1.9*i),(5.6,5.,3.6),60+i,'rock_beds',cuts=5) for i in range(5)]; n=8; a=np.arange(n)/n*2*np.pi; prof=((0,.2),(-4,2.6),(-8,4.3),(-13,4.2),(-17,2.2),(-18.4,.3)); [g.sweep([(q*math.cos(t),q*math.sin(t),z) for z,q in prof],.17,'hemp',3) for t in a]; [g.sweep([(q*math.cos(t),q*math.sin(t),z) for t in np.arange(n+1)/n*2*np.pi],.15,'hemp',3,cap=(False,False)) for z,q in prof[1:5]]; return g
def brake(): g=Geo('WinchBrake'); g.sweep([(0,0,-.3,.5),(0,.3,3.,.42),(0,.9,6.0,.3)],.4,'woodworn',8); g.sweep([(0,.88,5.9),(0,1.2,7.3)],.36,'iron',8); [g.sweep([(0,.02+k*.2,z),(0,.05+k*.2,z+.5)],.55,'iron',8) for k,z in((0,0.),(1,2.4))]; return g
def ramp(): g=Geo('WinchRamp'); [g.box((0,-.9-1.9*i,-.0-.42*i+1.75),(17.4,1.8,.45),'wooddamp',R=np.array(Matrix.Rotation(-.215,3,'X')).T) for i in range(5)]; [g.beam((x,0,1.3),(x,-9.4,-.55),.7,mat='woodwet') for x in(-7,0,7)]; return g
def bar():
    """the gate of the boarding place: slides up between its posts when the floor is there; origin in the middle of its foot"""
    g=Geo('WinchBar'); h=(GATE[1]-GATE[0])/2-.75; [g.beam((-h,0,z),(h,0,z),.55,mat='wooddamp') for z in(.5,4.4)]; [g.beam((x,0,.3),(x,0,5.2),.5,mat='wooddamp') for x in np.linspace(-h+.3,h-.3,6)]; g.beam((-h,-.05,.7),(h,-.05,4.2),.4,mat='woodworn'); [g.beam((-h,.34*q,z),(h,.34*q,z),.12,.5,'iron',up=(0,1,0)) for z in(.5,4.4) for q in(-1,1)]; return g
def all_():
    BOX.clear(); d1=V(-1,0,0); o=[]
    for a in(room('TurnA',CA,[d1,HEAD],3),room('TurnB',CB,[-HEAD,V(0,-1,0)],5),throat()): o+=list(a)
    o+=[hall(),drum(),weight(),brake(),ramp(),bar()]
    for g in o:
        if getattr(g,'turnup',False):
            def turn(bm,g=g):
                bm.faces.ensure_lookup_table()
                for f in list(bm.faces)[:10]:
                    f.normal_update()
                    if f.normal.z<0: f.normal_flip()
            g.turn=turn
        if hasattr(g,'fc') and g.fc:
            def turn(bm,g=g):
                bm.faces.ensure_lookup_table()
                for f,d in zip(list(bm.faces),g.fc):
                    f.normal_update()
                    if np.array(f.normal)@d<0: f.normal_flip()
            g.turn=turn
        if hasattr(g,'skin'):                                                            # the hull's outside looks out, its inside in
            def turn(bm,g=g):
                bm.faces.ensure_lookup_table(); F=list(bm.faces)
                for a,b,s in g.skin:
                    for f in F[a:b]:
                        f.normal_update(); c=np.array(f.calc_center_median()); 
                        if np.array(f.normal)@((c-V(CF[0],np.clip(c[1],-130,-20),Z0+27))*s)<0: f.normal_flip()
            g.turn=turn
    return o
if __name__=='__main__':
    o=all_(); print('CA',CA,'CB',CB,'head',HEAD,'end',START[-1]+HEAD*STEP[0]+LEFT*-STEP[1]+HEAD*REACH); [print(g.name,g.tris(),sorted(set(g.m))) for g in o]; print(len(BOX),'boxes')
