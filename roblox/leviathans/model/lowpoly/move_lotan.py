"""How Lotan moves: python3 move_lotan.py -> checks. at(t) gives every bone at second t of the hunt: her head breaks the sea from below and her body follows it up, she looms, draws back, strikes past the ship and pours after her own head."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; from pose import *
J=json.load(open('/tmp/g/out/lotan/bones.json')); DUR=13.4; LATE=1.4; DT=1/48.
ARCH=[(3,14,-9),(13,26,-7),(22,33,2),(30,35,6.6),(38,33,3),(44,28,-5),(51,22,-9),(58,17,-11),(65,14,-12),(74,12,-13),(84,12,-14)]
ROOT=[(-6.5,2,7),(-3.5,3,-3)]
F={ # the reared front, from the head down to where it leaves the sea
 'deep': [(27,3,-12),(21,4,-7),(14,4.5,1.),(6,4.5,7.5),(-2,4,10.5),(-9,3.5,8.5),(-11.5,3,2),(-9,3,-6)],
 'low':  [(19,3,7),(13.5,4,12),(6,4.5,16),(-2,4,15.5),(-7.5,3.5,10.5),(-9,3,4.5),(-7.2,2.6,-1),(-4,3,-6)],
 'tall': [(15,-1,33),(10.5,-.6,36.6),(4,0,37.5),(-4,.4,33.5),(-9.5,1,25.5),(-10.5,1.5,16),(-6.5,2,6),(-3.5,3,-4)],
 'loom': [(20,-9,27),(14.5,-7,31.5),(7,-4.5,34),(-1.5,-2,32),(-8,.2,25),(-9.5,1.4,15.5),(-6.2,2,6),(-3.5,3,-4)],
 'over': [(17,-15,31),(11.5,-11,35),(4,-6.5,36),(-3.8,-2.6,32.5),(-9,.2,25),(-10,1.4,15.8),(-6.4,2,6),(-3.5,3,-4)],
 'back': [(6,3,34),(.5,4.5,38.5),(-7,4.5,38),(-12.5,3,32),(-13.5,2,24),(-10.5,1.8,15),(-6.5,2,5.6),(-3.5,3,-4)],
 'hit':  [(33,-13,2),(28,-10.5,12),(20.5,-7.5,20),(11,-4,23.5),(1.5,-1,21),(-4.5,1,14),(-5.5,2,5),(-3.5,3,-4)],
 'under':[(44,-14,-13),(37,-13.5,-5.5),(31,-11.5,5),(22.5,-8,14.5),(12,-4.2,17.5),(2.5,-.8,13.5),(-2.6,1.6,5.5),(-3.3,3,-4)],
 'gone': [(92,-4,-17),(76,-8,-17),(60,-11.5,-16),(46,-13,-11),(36,-12,-3),(27,-9.4,5),(17,-5.6,8.8),(7,-1.6,7),(.6,1.4,2),(-2.8,3,-5)]}
KEYS=[(-2,'tall'),(3.5,'tall'),(4.9,'loom'),(6.3,'over'),(7.5,'back'),(7.9,'back'),(8.75,'hit'),(9.6,'under'),(12.6,'gone')]
def even(c,n=12): q,_=lk.spine([tuple(a) for a in c],n); return q
P_={k:even(v) for k,v in F.items()}
def target(t,i):
    """where point i wants to be; a rise starts at the water and runs up, a strike starts at the head and pulls the rest after it"""
    lag=(.055*(11-i)) if t<7.6 else .035*i; t=t-lag; k=[a for a,_ in KEYS]; j=min(max(int(np.searchsorted(k,t,'right'))-1,0),len(KEYS)-2); a,b=KEYS[j],KEYS[j+1]; u=np.clip((t-a[0])/(b[0]-a[0]),0,1); u=u**2.1/(u**2.1+(1-u)**1.5) if b[1]=='hit' else (u if b[1]in('under','gone') else u*u*(3-2*u)); return P_[a[1]][i]*(1-u)+P_[b[1]][i]*u
def simulate():
    n=int(12/DT)+1; X=np.array([target(0,i) for i in range(12)]); V_=np.zeros_like(X); out=[]
    for f in range(n):
        t=f*DT; w=np.interp(t,[0,7.4,8.0,9.2,10],[3.4,3.8,11,9,6])*np.linspace(1.12,1.,12); z=np.interp(t,[0,7,8,12],[.82,.8,.9,1.])
        for _ in range(4): h=DT/4; T_=np.array([target(t,i) for i in range(12)]); V_=V_+h*(w[:,None]**2*(T_-X)-2*z*w[:,None]*V_); X=X+h*V_
        out.append(X.copy())
    return np.array(out)
SIM=simulate(); ts=np.arange(len(SIM))*DT
WAY=np.array([(-1.6,80.),(-.6,73.),(.1,64.),(.8,49.),(1.6,32.),(2.6,15.),(3.6,4.),(4.6,0.),(20,0.)])
def way(t):
    """how much of her is still to come: her head follows its own road up out of the deep, everything else follows her head"""
    from scipy.interpolate import PchipInterpolator as Pc; return float(Pc(WAY[:,0],WAY[:,1])(t))
def curve_at(t):
    A=np.stack([[np.interp(t,ts,SIM[:,i,k]) for k in range(3)] for i in range(12)]); u=np.linspace(0,1,12); liv=np.interp(t,[0,7.4,8.2,9.5],[1,1,.15,.5])*np.sin(np.pi*np.clip(u*1.0,0,1))**.7                       # a slow curl from the water up, never the same length twice
    ph=1.05*t+.35*np.sin(.41*t); A=A+liv[:,None]*np.stack([.55*np.sin(ph*.8-3.2*(1-u)+1),1.5*np.sin(ph-3.6*(1-u))+.5*np.sin(1.63*ph+4*u),.5*np.sin(ph*.7-3*(1-u)+2)],1)
    t_=t; B=np.array(ARCH,float); B[:,2]-=30.*(1-float(ss(2.6,5.8,t))); v=np.arange(len(B)); B=B+np.stack([.9*np.sin(.62*t-.7*v),.8*np.sin(.5*t-.8*v+1),(.9+.5*np.sin(.23*t))*np.sin(.75*t-.85*v+.5)],1)*np.minimum(v/2,1)[:,None]; return [tuple(a) for a in np.r_[A,B]]
SHIP_=V(28,-25,2.)
S_ARM=(7.5,11.5,16,21,26.5,33,40,49,60,72,86,100)
def yaw_to(d): d=unit(d); up=unit(V(0,0,1)-d*d[2]) if abs(d[2])<.97 else V(1,0,0); return np.stack([d,np.cross(up,d),up],1)
def rough(t,k): return math.sin(t*1.7+k*2.1)*.6+math.sin(t*2.9+k*4.7)*.4
def at(film,b=None):
    """b = another blow (blows.py): its own curve, and what her face and sails do with it"""
    t=film-LATE; s0=way(t); c=b['curve'] if b else curve_at(t); fr,T=frames(c,np.array(J['spine'])/SC+s0,*(b.get('upright',(52.,84.)) if b else ())); T.s0=s0; nose=T.at(s0)[0]; N0=fr[0][:3,2]; tan=-T.at(s0+.5)[1]; g=SHIP_+V(2*rough(t*.4,1),0,2)-nose; g=unit(V(max(g[0],0)+14,g[1]*.55,0)); g=unit(g+V(0,0,-.42+.10*rough(t*.5,7))); q=np.interp(t,[-.4,.2,1.4,2.8,7.6,8.3,9],[.1,.22,.62,.80,.86,.45,0]); d=unit(tan*(1-q)+g*q); d=unit(d+V(0,0,.05*rough(t*.6,3))); up=unit(N0-d*(N0@d)); roll=math.radians(9*rough(t*.45,5)*np.interp(t,[0,7.4,8],[1,1,0])); S_=np.cross(up,d); up=up*math.cos(roll)+S_*math.sin(roll); H=np.stack([d,np.cross(up,d),up],1)
    gape=np.interp(t,[-.2,.5,1.4,2.6,3.7,4.9,6.3,7.2,8.0,8.55,8.8,9.3],[9,14,26,50,32,20,28,48,56,56,16,8])+1.6*math.sin(t*1.9)*np.interp(t,[0,7,8],[1,1,0])          # she breathes through it, opens for the warning, shuts on the strike
    gape=b.get('gape',gape) if b else gape; tr={'Jaw':((0,1,0),gape-30)}; lu=np.interp(t,[0,6.9,7.8,8.5,9],[0,0,1,1,0]); tr['InnerUp']=((0,1,0),-14*lu-4*math.sin(t*2.3)); tr['InnerLow']=((0,1,0),14*lu+4*math.sin(t*2.3)); tr['Inner']=((0,1,0),(gape-30)*.42)
    fl=lambda u:np.interp(u,[0,1.,3.2,5,6.4,7.5,8.0,8.6,9.4,12],[8,8,6,-3,4,15,15,-8,-10,-8]); sw=lambda u:np.interp(u,[0,1,3.3,6.4,7.5,8.0,8.7,12],[0,0,0,0,10,10,-34,-26])        # sails: folded in the water, thrown open for the warning, laid flat for the strike
    rage=np.interp(t,[-2,1.5,2.6,3.8,5,6.6,7.4,8.6,9.2],[0,0,1.,.35,.15,.4,1.,1.,.2])
    if b: rage=b.get('rage',rage); up_=b.get('sails',0.); fl0=fl; fl=lambda u:fl0(u)+up_
    br=.5+.5*math.sin(1.25*t)                             # what she feels: the brows come down, the snout wrinkles up, the gills stand open, the throat fills before the strike
    for n,sg in (('L',1),('R',-1)): tr['Brow'+n]=(((0,1,0),26*rage),((1,0,0),-sg*9*rage)); tr['Gill'+n]=((0,0,1),-sg*(5+7*br+17*rage))
    tr['Snout']=((0,1,0),-15*rage+1.2*math.sin(2.1*t)); tr['Throat']=((0,1,0),4*br+15*np.interp(t,[-2,6.6,7.8,8.5,8.8],[0,0,1,1,0])-3)
    rows=T.P; z_=lambda s:float(np.interp(s,T.s,rows[:,2])); out_=lambda i:float(ss(-1.,9.,z_(S_ARM[i]+s0))) if t<6 else 1.                                       # the arms and sails open as each pair comes out of the sea
    for b in J['bones']:
        n=b['n']
        if n[0]=='A' and n[1].isdigit():
            i=int(n[1:3]); o_=out_(min(i,len(S_ARM)-1)); s=1 if n[3]=='R' else -1; e=t-.10*i; k=i*1.3+(0 if s>0 else .9); amp=1 if i<8 else .6
            if n[4]=='3': tr[n]=(((1,0,0),s*(-7+11*math.sin(1.35*(e-.6)+k)*(1-.6*rage)+(24*rage if t>6 else -20*(1-o_)))),((0,0,1),s*6*rough(e*.7,k)))        # hands: they open and close slowly, spread for the warning
            elif n[4]=='1': tr[n]=(((1,0,0),s*amp*(fl(e)*o_-17*(1-o_)+5*math.sin(1.35*e-.0*k)+3*rough(e*.8,k))),((0,0,1),s*amp*(sw(e)*o_-27*(1-o_)+4*math.sin(1.1*e+.6))))
            else: tr[n]=(((1,0,0),s*(-.45*fl(e-.25)+6*math.sin(1.35*(e-.35))+4*rough(e,k+2))),)
        if n.startswith('Feel'):
            s=1 if n[4]=='R' else -1; j=int(n[5]); e=t-.22*j; tr[n]=(((0,1,0),(3+2.2*j)*math.sin(1.5*e+s)+ (2+1.5*j)*math.sin(2.6*e+2*s)-6*np.interp(e,[7.9,8.4,9.2],[0,1,.2])),((0,0,1),(3+2.5*j)*math.sin(1.2*e+2.1*s+1)))
    D,W=solve(J,c,tr,H,trunk=(fr,T)); return D,W,T
# ---------- where it is filmed
def crossings(T): z=T.P[:,2]; k=np.where((z[:-1]*z[1:]<0)&(T.s[:-1]>T.s0-1.))[0]; return [(T.P[a][0],T.P[a][1],float(lotan.R(np.array([T.s[a]]))[0]),T.s[a]) for a in k]
HIT=8.72
UP=(-5.,2.); OUT=.12                                                          # where and when her head breaks the sea
def rings(film):
    t=film-LATE; e=t-OUT
    if t<HIT-1: return [(*UP,.6,2.2*float(ss(-1.1,0,e))*math.exp(-max(e,0)/.25)),(*UP,3.,1.5*float(ss(-1.1,0,e))*math.exp(-max(e,0)/.3))]+([(*UP,2.5+6.5*e,1.5*min(e*4,1)*math.exp(-e/1.4))] if e>0 else [])
    return [] if t<HIT else [(33.5,-13.,2.+7.*(t-HIT),1.9*math.exp(-(t-HIT)/1.5)),(33.5,-13.,7.*(t-HIT)-5.,1.1*math.exp(-(t-HIT)/1.8))] if t>HIT+.8 else [(33.5,-13.,2.+7.*(t-HIT),1.9*min((t-HIT)*5,1))]
def stage(k):
    import dread; from dread import heaven,sun,longship,lamp; import film
    lk.EYEK=.42; heaven('#6b7688','#20242e',(20,0),0.,amb=.28); bpy.data.objects['s'].data.energy=.0; sun(24,-160,3.2,(.80,.88,1.)); sun(28,38,1.5,(.75,.84,1.))
    c=dict(lo='#5f6878',hi='#10141d',glow='#9fb0cf',glowdir=(-.35,1,.10),top=.6,gk=.35,gp=7,gw=.30,sea=1.35,fog=(52,250,11,1.8),ck=.75,cs=1.7,seed=4,rain=dread.RAIN,exp=1.25); E,T_=(47,-60,6.6),(15,-3,18.5)
    old=set(bpy.data.objects); longship((0,0,0),0,0); L=[o for o in bpy.data.objects if o not in old]; root=bpy.data.objects.new('hull',None); bpy.context.collection.objects.link(root)
    for o in L:
        if o.parent is None or o.parent not in L: m=o.matrix_world.copy(); o.parent=root; o.matrix_world=m
    lp=bpy.data.lights.new('p','POINT'); lp.energy=45; lp.color=(1.,.62,.3); lp.shadow_soft_size=.05; lo=bpy.data.objects.new('p',lp); lo.location=(-3.5*.42,0,.8); lo.parent=root; bpy.context.collection.objects.link(lo)
    def ship(film_):
        from mathutils import Matrix
        t=film_-LATE
        x,y=27.4+.18*t,-28.5-.10*t; yaw=math.radians(205-1.0*t); cl=float(film.calm(math.hypot(x-E[0],y-E[1]))); h=lambda u,v:float(film.seaz(np.array(x+u),np.array(y+v),t,1.35))*cl+sum(a*math.exp(-((math.hypot(x+u-q,y+v-w)-r)/(1.6+.12*r))**2) for q,w,r,a in rings(film_)); f=V(math.cos(yaw),math.sin(yaw),0); s=V(-f[1],f[0],0); z=(h(0,0)+h(*(f*1.6)[:2])+h(*(-f*1.6)[:2]))/3; fw=unit(f*3.2+V(0,0,h(*(f*1.6)[:2])-h(*(-f*1.6)[:2]))); sd=unit(s*1.1+V(0,0,h(*(s*.55)[:2])-h(*(-s*.55)[:2]))); up=unit(np.cross(fw,sd)); sd=np.cross(up,fw); M=np.eye(4); M[:3,:3]=np.stack([fw,sd,up],1); M[:3,3]=(x,y,z-.10); root.matrix_world=Matrix(M.tolist())
    base=lambda t:tuple(min(crossings(at(t)[2]),key=lambda q:abs(q[3]-45),default=(-5,2,4,0))[:2])
    dr=[(HIT-.05,.25,7000,lambda t:(33.5,-13.),3.8,21.,8.,.10),(HIT,.9,5000,lambda t:(33.5,-13.),4.4,13.,4.,.08),(HIT+.8,2.4,3500,lambda t:(34,-13.),4.,4.5,2.,.05),(OUT-.05,.35,5200,lambda t:UP,3.4,17.,4.5,.09),(OUT+.05,1.5,4200,lambda t:UP,4.2,8.,2.6,.06),(OUT+1.5,2.2,2200,lambda t:UP,5.,3.,1.2,.05)]
    dr=[(a+LATE,*b) for a,*b in dr]
    return dict(pal='#05080c #0a1118 #131d27 #253340 #aebac4',E=E,T=T_,h=1.35,c=c,ship=ship,drops=dr,amb=.28)
FLASH=[(OUT+.12,.9,.17,-.02,.10),(4.95,1.,.66,-.02,-.12),(5.10,.6,.66,-.02,-.12),(7.62,.8,.40,-.02,.08),(HIT+.06,1.2,.60,-.02,.05),(HIT+.22,.7,.60,-.02,.05)]
def weather_at(film,T,c):
    t=film-LATE
    fl=sum(a*math.exp(-(t-q)/.10) for q,a,*_ in FLASH if t>=q)
    for q,a,x,y,an in FLASH:
        if q<=t<q+.13: c['bolt']=([(x,y,an,22)],int(q*100))
    c['exp']=1.25*(1+.55*min(fl,1.2)); e=t-HIT; S=[(x,y,1.15*r+1,1.05*r+.8,9+(5*math.exp(-e/1.2) if e>0 and x>28 else 0)) for x,y,r,s in crossings(T)[:5]]
    if -.7<t-OUT<1.2: S.append((*UP,4.6+1.5*max(t-OUT,0),4.4+1.5*max(t-OUT,0),13*float(ss(-.7,.1,t-OUT))))
    if e>0 and not any(abs(q[0]-33.5)<6 and q[1]<-6 for q in S): S.append((33.5,-13,5.5+1.2*e,5.+1.2*e,13*math.exp(-e/1.6)))
    c['surf']=S; c['mist']=.62+.25*(math.exp(-e/1.) if e>0 else 0); sh=.35*math.exp(-e/.45) if e>0 else (.22*math.exp(-(t-OUT)/.5) if t>OUT else .03*float(ss(-1,.5,t))); E=V(47,-60,6.6)+V(0,0,.22*math.sin(.8*t)+.12*math.sin(1.7*t)); Tg=V(15,-3,16.6)+V(np.interp(t,[-1.4,.4,3,7.6,9,12],[-2,-2,0,0,4,7]),0,np.interp(t,[-1.4,.4,3.2,7.6,9.2,12],[-9,-8,0,.5,-5,-8]))+V(math.sin(t*61),0,math.cos(t*53))*sh; c['roll']=1.1*math.sin(.7*t); return c,tuple(E),tuple(Tg),27
if __name__=='__main__':
    H=[];Z=[]
    for t in np.arange(0,12,.125):
        c=curve_at(t); q,s=lk.spine(c,300); q=q[s>=way(t)]; q,s=lk.spine([tuple(a) for a in q[::4]],300); tg=unit(np.gradient(q,axis=0)); m=0
        for a in range(0,int(100/s[-1]*300)): b=int(np.searchsorted(s,s[a]+25)); b=min(b,299); m=max(m,math.degrees(math.acos(np.clip(tg[a]@tg[b],-1,1))))
        # deepest nearness of parts further than 30 along
        Pq=q[::3]; D_=np.linalg.norm(Pq[:,None]-Pq[None],axis=2); sq=s[::3]; far=np.abs(sq[:,None]-sq[None])>32; near=D_[far].min(); H.append((t,m,near,s[-1],q[0][2]))
    H=np.array(H); print('sharpest turn within 3 thicknesses',H[:,1].max().round(),'at',H[H[:,1].argmax(),0]); print('nearest two lengths come (she is 11.7 thick)',H[:,2].min().round(1),'at',H[H[:,2].argmin(),0]); print('curve length',H[:,3].min().round(),H[:,3].max().round()); v=np.linalg.norm(np.diff(SIM[:,0],axis=0),axis=1)/DT; print('head: top speed studs/s',(v.max()*SC).round(),'at',ts[v.argmax()].round(2)); print('sharpest change of head speed in one 24th',np.abs(np.diff(v[::2])).max().round(2))
