"""The winch hall under the overhang of the Rope Harbour, and its way in from the mines' gallery. Harbour's own numbers: x east, y north, z up, sea 0, floor 360.
python3 winch.py info -> numbers for the installer"""
import sys; sys.path[:0]=['/tmp/k','/tmp/m','/tmp/o1']
from cave import *; import pieces as P_, geo; from geo import *; import math,json
geo.TILE.update(basalt_col=64.,rock_beds=28.); Z0=360.; CF=(-246.,-88.); RUNS=7; STEP=(81.66306754436823,-6.114134243999892); REACH=22.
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
def vault(g,c,r,h,seed):
    """a rough round roof, seen from inside"""
    R_=np.random.default_rng(seed); n=18; a=np.arange(n)/n*2*np.pi; rows=[]
    for k,z in((1.34,h-5),(1.16,h-1.5),(.9,h+1.4),(.58,h+3.6),(.26,h+4.6),(.02,h+4.9)): q=r*k*(1+R_.uniform(-.06,.06,n)); rows.append(np.stack([c[0]+q*np.cos(a),c[1]+q*np.sin(a),c[2]+z+R_.uniform(-.9,.9,n)*(k>.1)],1))
    Q=np.array(rows)
    for i in range(len(rows)-1):
        for j in range(n):
            q=[Q[i,j],Q[i,(j+1)%n],Q[i+1,(j+1)%n],Q[i+1,j]]; m=sum(q)/4; u=lambda p:((p[0]-c[0])/28,(p[1]-c[1])/28)
            for t in((0,1,2),(0,2,3)):
                T=[q[w] for w in t]
                if np.linalg.norm(np.cross(T[1]-T[0],T[2]-T[0]))<.05: continue
                g.add(T,[[0,1,2]],[np.array([u(p) for p in T])],'rock_beds'); g.fc.append(unit(c+V(0,0,4)-m))
def room(name,c,doors,seed):
    """a round room where carts are turned. doors: directions (unit vectors) of the openings, 10 wide, 10 high"""
    g,w=new(name+'Rock'),Geo(name); R=REACH-1.; r=np.random.default_rng(seed); n=21
    for i in range(n):
        a=i/n*2*math.pi+.1; d=V(math.cos(a),math.sin(a),0)
        if any(d@q>math.cos(.35) for q in doors): continue
        rr=R+2.6+r.uniform(-.8,1.6); p=c+d*rr; pillar(g,p[0],p[1],c[2]-3,c[2]+r.uniform(12.5,17.5),4.0,seed*50+i,(False,True),int(r.integers(1,5)),-d)
        if r.random()<.45: p=c+d*(rr-4.6)+V(-d[1],d[0],0)*r.uniform(-2,2); pillar(g,p[0],p[1],c[2]-3,c[2]+r.uniform(.9,3.4),2.5,seed*70+i,(False,True),4)
    vault(g,c,R,15,seed)
    m=24; a=np.arange(m)/m*2*np.pi; rim=[c+V(math.cos(t),math.sin(t),0)*(R+6) for t in a]; I_=[c+V(math.cos(t),math.sin(t),0)*10.2 for t in a]
    for j in range(m): q=[I_[j],rim[j],rim[(j+1)%m],I_[(j+1)%m]]; g.add(q,[[0,1,2,3]],[np.array([(p[0]/28,p[1]/28) for p in q])],'rock_beds'); g.fc.append(V(0,0,1))
    b=new('x'); q=[c+V(math.cos(t),math.sin(t),0)*10.6+V(0,0,-.75) for t in a]; g.add(q,[list(range(m))],[np.zeros((m,2))+.05],'basalt_col'); g.fc.append(V(0,0,1))
    # the turning floor: planks in a ring of iron, one pair of rails
    for i in range(10): y=-9+2*i; l=2*math.sqrt(max(10.1**2-(abs(y)+.9)**2,1)); D=unit(doors[-1]); S=V(-D[1],D[0],0); w.box(c+S*y+V(0,0,-.3),(l,1.9,.6),'wood',np.stack([D,S,V(0,0,1)],1),skip=((2,-1),))
    w.sweep([c+V(10.3*math.cos(t),10.3*math.sin(t),-.05) for t in np.arange(25)/24*2*np.pi],.34,'iron',4,smooth=False,cap=(False,False)); D=unit(doors[-1]); S=V(-D[1],D[0],0)
    for s in(-1,1): w.beam(c+S*s*1.9-D*10+V(0,0,.12),c+S*s*1.9+D*10+V(0,0,.12),.3,.3,mat='iron')
    w.beam(c+S*9.3+D*2+V(0,0,-.2),c+S*9.9+D*2+V(0,0,4.6),.5,mat='wood')                  # the bar it is pushed round with
    for d in doors:
        d=unit(d); s=V(-d[1],d[0],0); B=np.stack([s,d,V(0,0,1)],1); p=c+d*(R+.4)
        for k in(-1,1): w.beam(p+s*k*5.0+V(0,0,-1),p+s*k*4.8+V(0,0,10.2),1.3,mat='wood'); w.beam(p+s*k*4.6+V(0,0,7.6),p+s*k*2.2+V(0,0,10.1),.8,mat='wood'); 
        w.beam(p-s*6.6+V(0,0,10.7),p+s*6.6+V(0,0,10.7),1.5,mat='wood')
        for k in(-1,1):
            q=p+s*k*(5.3+3.1)+d*1.2; pillar(g,q[0],q[1],c[2]-3,c[2]+16,3.6,seed*90+int(k)+7,(False,True),2)
            q=p+s*k*(5.3+2.9)+d*5.4; pillar(g,q[0],q[1],c[2]-3,c[2]+15,3.6,seed*91+int(k)+7,(False,True),1)
        for q_ in range(4): q=p+s*(-4.8+3.2*q_)+d*2.2; pillar(g,q[0],q[1],c[2]+10.6+r.uniform(0,.9),c[2]+18,2.5,seed*95+q_,(True,False),2)
        solid(p+d*2.4+V(0,0,-1),(13,9,2),math.degrees(math.atan2(s[1],s[0])))
        for k in(-1,1): solid(p+s*k*6.6+d*2+V(0,0,7),(2.6,8,16),math.degrees(math.atan2(s[1],s[0])),'wall')
    solid(c+V(0,0,-1),(2*R+2,2*R+2,2),0,'floor'); k=16
    for i in range(k):
        t=(i+.5)/k*2*math.pi; d=V(math.cos(t),math.sin(t),0)
        if any(d@unit(q)>math.cos(.37) for q in doors): continue
        solid(c+d*(R+1.2)+V(0,0,8),(3,2*(R+1)*math.tan(math.pi/k)+.6,20),math.degrees(t),'wall')
    return g,w
def throat():
    """the last steps through the rock: daylight would be at its end if there were any"""
    g,w=new('ThroatRock'),Geo('Throat'); y0,y1=CB[1]-REACH-3.,-24.; x=CB[0]; r=np.random.default_rng(3); n=int((y0-y1)/6)+1
    for i in range(n):
        y=y0-(y0-y1)*i/(n-1)
        for s in(-1,1): pillar(g,x+s*(10.6+r.uniform(-.7,.9)),y,Z0-4,Z0+18,4.,300+i*2+(s>0),(False,True),int(r.integers(1,5)))
        for k in range(4): pillar(g,x-9+6*k,y,Z0+12.8+r.uniform(-.8,1.8),Z0+22,3.9,400+i*4+k,(True,False),2)
        if i%2==1:
            for s in(-1,1): w.beam((x+s*6.3,y,Z0-.5),(x+s*6.,y,Z0+11.4),1.1)
            w.beam((x-7.6,y,Z0+11.8),(x+7.6,y,Z0+11.8),1.2)
    for i in range(int((y0-y1)/2.)): y=y0-1-2*i; w.box((x+r.uniform(-.3,.3),y,Z0-.3),(12.6+r.uniform(-.6,.6),1.86,.55),'wood',skip=((2,-1),))
    for s in(-1,1): w.beam((x+s*1.9,y0+6,Z0+.14),(x+s*1.9,-70,Z0+.14),.3,.3,mat='iron')
    solid((x,(y0+y1)/2,Z0-1),(16,y0-y1+6,2)); [solid((x+s*8.2,(y0+y1)/2,Z0+7),(2.4,y0-y1+4,16),0,'wall') for s in(-1,1)]
    # the mouth in the cliff: pillars stand in a row behind the hall, broken off over its door
    for i,xx in enumerate(np.arange(-300,-190,7.4)):
        o=abs(xx-x)<9.5; yy=-20+3.5*math.sin(xx*.09)+r.uniform(-1.5,1.5); pillar(g,xx,yy,Z0+13.5 if o else 338,416,5.2,500+i,(o,False),int(r.integers(1,5)),V(0,-1,0))
        if not o and r.random()<.6: pillar(g,xx+3,yy-7,338,Z0+r.uniform(-2,10)-(6 if -282<xx<-208 else 0),4.4,540+i,(False,True),3,V(0,-1,0))
    return g,w
X0,X1,YF,YB=-281.,-211.,-120.,-22.; HX=(-266.6,-225.4); HY=(-102.6,-73.4)
def hall():
    """a hull turned keel up over a floor that hangs in the air; a hole in the floor, a drum over it"""
    g=Geo('WinchHall'); r=np.random.default_rng(21); n=int((YB-YF)/2)
    for i in range(n):
        y=YF+1+2*i; seg=[(X0,HX[0]),(HX[1],X1)] if HY[0]<y<HY[1] else [(X0,X1)]
        for a,b in seg:
            a+=r.uniform(-.9,.5)*(a==X0); b+=r.uniform(-.5,.9)*(b==X1); cut=[a,b] if b-a<40 else [a,a+(b-a)*r.uniform(.35,.65),b]
            for p,q in zip(cut[:-1],cut[1:]): g.box(((p+q)/2,y,Z0-.35+r.uniform(-.04,.04)),(q-p-.12,1.86,.65),'wood')
    for x in(X0+2,HX[0]-1.1,HX[1]+1.1,X1-2): g.beam((x,YF-1.5,Z0-1.7),(x,YB+4,Z0-1.7),1.9,2.)
    for y in(YF+1.5,HY[0]-1.1,HY[1]+1.1,-48,YB): g.beam((X0-1,y,Z0-3.4),(X1+1,y,Z0-3.4),1.7)
    for x in(X0+2,HX[0]-1.1,HX[1]+1.1,X1-2):                                                 # it leans on the cliff with long legs
        g.beam((x,YF+5,Z0-4),(x*.9-24.6,-30,Z0-76),2.1,mat='wood'); g.beam((x,-82,Z0-4),(x*.95-12.3,-26,Z0-58),1.7,mat='wood'); g.beam((x,-95,Z0-13),(x,-60,Z0-4),1.1)
    for k in(0,1): z=Z0-22-20*k; y=YF+5+(18+20*k)*1.25; f=lambda x,t:x+(x*.9-24.6-x)*t; t=(18+20*k)/72.; g.beam((f(X0+2,t)-2,y,z),(f(X1-2,t)+2,y,z),1.2)
    # posts, and the hull for a roof, its stem far out over the water
    for x in(X0+2,X1-2):
        for y in(YF+4,-98,-74,-50,-28): g.beam((x,y,Z0-3),(x,y,Z0+25),1.7); g.beam((x,y,Z0+17),(x+(5 if x<-246 else -5),y,Z0+25),1.)
        g.beam((x,YF+1,Z0+25.4),(x,YB,Z0+25.4),1.8)
    for y in(YF+4,-98,-74,-50,-28): g.beam((X0,y,Z0+26),(X1,y,Z0+26),1.6)
    Q=P_.hullsec(150,78,19,17,11,.08); Q=Q*V(1,1,-1)+V(0,0,Z0+27.5+19); R_=np.array([[0,1,0],[-1,0,0],[0,0,1.]]); T=lambda A:A@R_.T+V(-246,-78,0); n0=len(g.f); g.loft(T(Q).transpose(1,0,2),'woodtar',smooth=False); n1=len(g.f); J=Q*V(.985,.97,1)-V(0,0,.9); g.loft(T(J)[1:-1].transpose(1,0,2),'wood',smooth=False); g.skin=[(n0,n1,1),(n1,len(g.f),-1)]
    keel=T(np.stack([Q[:,5,0],Q[:,5,1]*0,Q[:,5,2]+.6],1)); g.sweep(keel,1.1,sides=4,smooth=False)
    for i in range(2,15,2): g.sweep(T(J[i]-V(0,0,.5)),.7,'wood',4,smooth=False,cap=(False,False))
    # sides: boarded at the back, open towards the sea
    for x in(X0+1,X1-1):
        for i in range(24): y=-26-2*i; top=Z0+25 if i<17 else Z0+25-(i-16)*2.3; g.box((x,y,(Z0+top)/2),(.6,1.9-.05,top-Z0),'woodtar' if i%5 else 'woodrust')
    def rail(a,b,mat='rope'):
        a,b=V(*a),V(*b); L=np.linalg.norm(b-a); m=max(1,round(L/9)); [g.beam(a+(b-a)*i/m,a+(b-a)*i/m+V(0,0,4.5),.65) for i in range(m+1)]; [g.sweep([a+(b-a)*(i+f)/m+V(0,0,z-.5*math.sin(math.pi*f)) for f in(0,.5,1)],.16,'rope',4,cap=(False,False)) for i in range(m) for z in(4.1,2.3)]
        c=(a+b)/2; solid(c+V(0,0,2.6),(L,1.,5.2),math.degrees(math.atan2(b[1]-a[1],b[0]-a[0])),'wall')
    rail((X0+1,YF+1,Z0),(X1-1,YF+1,Z0)); rail((X0+1,YF+1,Z0),(X0+1,-74,Z0)); rail((X1-1,YF+1,Z0),(X1-1,-74,Z0)); rail((HX[0]-1,HY[0]-1,Z0),(HX[1]+1,HY[0]-1,Z0)); rail((HX[0]-1,HY[0]-1,Z0),(HX[0]-1,HY[1]+1,Z0)); rail((HX[1]+1,HY[0]-1,Z0),(HX[1]+1,HY[1]+1,Z0)); [g.beam((x,HY[1]+1.2,Z0-1),(x,HY[1]+1.2,Z0+5),1.) for x in(HX[0]-1,HX[1]+1)]
    # sheaves over the four corners, and the drum's bed
    for s in(-1,1):
        x=CF[0]+18*s; g.beam((x,-106,Z0+27.8),(x,-46,Z0+27.8),1.8)
        for t in(-1,1): y=CF[1]+13*t; [g.box((x+q,y,Z0+25.4),(.4,2.6,3.6),'iron') for q in(-1.,1.)]; n_=14; a=np.arange(n_)/n_*2*np.pi; g.loft(np.array([np.stack([np.full(n_,x+q),y+1.9*np.cos(a),Z0+24.6+1.9*np.sin(a)],1) for q in(-.7,.7)]),'iron',True,False,None,(True,True)); g.sweep([(x,y+1.9,Z0+24.8),(x,-64-3*t,Z0+20.5)],.34,'rope',5)
        x=CF[0]+24*s; g.beam((x,-72,Z0),(x,-64,Z0+18),1.5); g.beam((x,-56,Z0),(x,-64,Z0+18),1.5); g.beam((x,-69,Z0+7),(x,-59,Z0+7),1.); solid((x,-64,Z0+5),(2,15,10),0,'wall')
    # brake, and the outrigger of the counterweight
    g.box((-219,-60,Z0+1.2),(2.6,4,2.4),'iron'); g.beam((-288.6,-76,Z0+27.5),(-270,-76,Z0+27.5),1.6); g.beam((-288,-76,Z0+27),(-279,-76,Z0+17),1.)
    solid(((X0+X1)/2,(YF+HY[0])/2,Z0-1),(X1-X0,HY[0]-YF,2)); solid(((X0+X1)/2,(YB+HY[1])/2,Z0-1),(X1-X0,YB-HY[1]+2,2)); solid(((X0+HX[0])/2,CF[1],Z0-1),(HX[0]-X0,HY[1]-HY[0]+.1,2)); solid(((X1+HX[1])/2,CF[1],Z0-1),(X1-HX[1],HY[1]-HY[0]+.1,2))
    [solid((x,-50,Z0+12),(1.4,50,26),0,'wall') for x in(X0+1,X1-1)]; [solid(((a+b)/2,YB+1,Z0+10),(b-a,3,22),0,'wall') for a,b in((X0-2,CB[0]-7.2),(CB[0]+7.2,X1+2))]
    return g
def drum():
    """turns with the ride; axle along x through the origin"""
    g=Geo('WinchDrum'); n=16; a=np.arange(n)/n*2*np.pi; ring=lambda x,R:np.stack([np.full(n,x),R*np.cos(a),R*np.sin(a)],1); g.loft(np.array([ring(x,5.2) for x in(-19,19)]),'wood',True,False,None,(True,True))
    g.sweep([(-25.5,0,0),(25.5,0,0)],1.1,'iron',8)
    for x in(-19,0,19): g.loft(np.array([ring(x-.5,7.2),ring(x+.5,7.2)]),'woodtar',True,False,None,(True,True))
    for s in(-1,1): t=np.linspace(0,11*2*np.pi,11*9); g.sweep(np.stack([s*(2.+t/t[-1]*15.4),5.55*np.cos(t),5.55*np.sin(t)],1),.42,'rope',4,cap=(False,False))
    for x in(-22,22):
        R=8.6; b=np.arange(17)/16*2*np.pi; g.sweep(np.stack([np.full(17,x),R*np.cos(b),R*np.sin(b)],1),.42,'wood',4,smooth=False,cap=(False,False)); [g.beam((x,-R*math.cos(q),-R*math.sin(q)),(x,R*math.cos(q),R*math.sin(q)),.55) for q in(0,math.pi/4,math.pi/2,3*math.pi/4)]; [g.beam((x-1.3,R*math.cos(q),R*math.sin(q)),(x+1.3,R*math.cos(q),R*math.sin(q)),.45) for q in b[:-1:2]]
    return g
def weight():
    """stones in a net, as heavy as the floor; origin at the hook"""
    g=Geo('WinchWeight'); r=np.random.default_rng(8); [chunk(g,(r.uniform(-1.7,1.7),r.uniform(-1.7,1.7),-7-1.9*i),(5.6,5.,3.6),60+i,'rock_beds',cuts=5) for i in range(5)]; n=8; a=np.arange(n)/n*2*np.pi; prof=((0,.2),(-4,2.6),(-8,4.3),(-13,4.2),(-17,2.2),(-18.4,.3)); [g.sweep([(q*math.cos(t),q*math.sin(t),z) for z,q in prof],.17,'rope',3) for t in a]; [g.sweep([(q*math.cos(t),q*math.sin(t),z) for t in np.arange(n+1)/n*2*np.pi],.15,'rope',3,cap=(False,False)) for z,q in prof[1:5]]; return g
def brake(): g=Geo('WinchBrake'); g.beam((0,0,0),(0,0,7),.55,mat='iron'); g.beam((-1.2,0,7),(1.2,0,7),.5); return g
def ramp(): g=Geo('WinchRamp'); [g.box((0,-.9-1.9*i,-.0-.42*i+1.75),(17.4,1.8,.45),'wood',R=np.array(Matrix.Rotation(-.215,3,'X')).T) for i in range(5)]; [g.beam((x,0,1.3),(x,-9.4,-.55),.7) for x in(-7,0,7)]; return g
def bar():
    """falls across the open side of the hole while the floor is away"""
    g=Geo('WinchBar'); g.beam((-20.6,0,4),(20.6,0,4),.8); g.beam((-20.6,0,2.2),(20.6,0,2.2),.5); [g.beam((x,0,1.9),(x,0,4.3),.5) for x in(-14,0,14)]; return g
def all_():
    BOX.clear(); d1=V(-1,0,0); o=[]
    for a in(room('TurnA',CA,[d1,HEAD],3),room('TurnB',CB,[-HEAD,V(0,-1,0)],5),throat()): o+=list(a)
    o+=[hall(),drum(),weight(),brake(),ramp(),bar()]
    for g in o:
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
