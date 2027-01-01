"""How Nuru moves: two harbour lights over the mist, swinging as lamps on a quay do. They rise. The sea opens round the ship, arm after arm, and the arms begin to close."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; from pose import *; import nuru as N_
J=json.load(open('/tmp/g/out/nuru/bones.json')); DUR=14.; NAMES=[b['n'] for b in J['bones']]; H0={b['n']:np.array(b['h'])/SC for b in J['bones']}
HERO=[a for a,r in N_.ARMS]; HERO[0]=[(27,-13,3),(34,-22,14),(35,-27,27),(29,-28,36),(23,-24,35)]; HERO[4]=[(34,-8,-2),(47,-12,1),(56,-19,12),(57,-25,25),(51,-27,33)]
CLOSE=[list(a) for a in HERO]; CLOSE[0]=[(27,-14,3),(31,-21,14),(36,-27,22),(41,-31,19.5),(41,-33,10.5)]; CLOSE[4]=[(34,-8,-2),(48,-12,2),(57,-20,13),(56,-29,22),(48,-34,21)]; CLOSE[2]=[(20,-17,-3),(20,-30,3),(20,-39,11),(24,-45,17),(30,-48,16)]; CLOSE[1]=[(30,8,4),(39,10,15),(45,5,26),(45,-4,33),(41,-10,32)]
LAMP=[[(12,-9,28),(15,-20,39),(24,-26,40),(31,-28,31)],[(19,8,25),(30,14,26),(38,17,36),(46,14,43),(54,8,41),(57,6,36)]]
QUAY=[[(13,-9,3),(17,-17,12),(23,-22,16.5),(29,-24,11.)],[(19,8,2),(30,13,3),(39,15,11),(47,13,17),(53,9,16.5),(56,7,12.5)]]
RISE=[6.3,5.2,7.1,5.8,6.0,7.6,6.8]; SHUT=[9.6,9.9,10.2,10.4,9.7,10.6,10.5]; HIT=6.35
LASH=12.6; WIND=[(27,-14,3),(30,-20,14),(33,-24,24),(35,-24,33),(40,-28,37)]; DOWN=[(27,-14,3),(30.5,-20.5,10),(35,-27,10.5),(38.6,-33.2,2.6),(42,-40,-5)]   # the arm nearest the ship goes up over the mast and comes down across it
hump=lambda t,a,d:float(ss(0,1,(t-a)/d))
def body(t): u=hump(t,3.6,4.6); return V(0,0,-24*(1-u)+.55*math.sin(.8*t)*u),2.4*math.sin(.42*t+.5),1.8*math.sin(.55*t)*u-5*(1-u)
def arm(i,t):
    a,b=np.array(HERO[i],float),np.array(CLOSE[i],float); n=len(a); u=np.arange(1,n+1)/n; lo=np.stack([a[:,0]*.92+1,a[:,1]*.92,-9-3.*u],1); out=[]
    for k in range(n):
        e=t-RISE[i]-.42*k*(1 if i%2 else .85); r=hump(e+1.0,0,2.7); r+=.07*math.sin(np.pi*np.clip((e-1.2)/1.6,0,1)); c=hump(t-SHUT[i]-.34*(n-1-k),0,3.0)
        m=a[k]*(1-c)+b[k]*c
        if i==0 and t>10.6: w=hump(t-10.7-.10*k,0,1.25); l=min(max((t-LASH+.86-.08*k)/.48,0),1)**2.2; m=(m*(1-w)+np.array(WIND[k],float)*w)*(1-l)+np.array(DOWN[k],float)*l; free=1-l
        p=lo[k]*(1-r)+m*r; q=u[k]**1.2*r*(free if i==0 and t>10.6 else 1.); ph=.95*t-2.1*u[k]+1.9*i; p=p+q*V(1.7*math.sin(ph)+.6*math.sin(1.9*ph+1),1.5*math.sin(.83*ph+2),1.5*math.sin(1.13*ph+1)); out.append(p)
    return out
def lamp(i,t):
    a,b=np.array(QUAY[i],float),np.array(LAMP[i],float); n=len(a); o=[]
    for k in range(n): u=(k+1)/n; r=hump(t-4.4-.35*k,0,3.4); ph=.8*t-1.3*u+2*i; p=a[k]*(1-r)+b[k]*r+u*V(.7*math.sin(ph)+.3*math.sin(1.7*ph),.8*math.sin(.8*ph+1),.45*math.sin(1.3*ph)); o.append(p)
    return o
LID={k:np.array(next(b['h'] for b in json.load(open('/tmp/g/out/nuru/bones.json'))['bones'] if b['n']==v),float) for k,v in dict(L='LidL',R='LidR',Head='Head').items()}
def lid(n,deg):
    from scipy.spatial.transform import Rotation as Ro
    h=LID[n]; o=(h-LID['Head'])*(1,1,0); o=o/np.linalg.norm(o); M=np.eye(4); M[:3,:3]=Ro.from_rotvec(np.cross((0,0,1),o)*math.radians(deg)).as_matrix(); M[:3,3]=h-M[:3,:3]@h; return M      # rolls down over the ball, the way that eye looks
def at(t,b=None):
    """b = another blow (blows.py): shift and pitch of her body, own curves for arms and lamps, how far the lids sink"""
    dz,yw,pt=body(t); dz=dz+V(*b.get('shift',(0,0,0))) if b else dz; pt=pt+b.get('pitch',0.) if b else pt; c=V(-3,2,17); R_=rot(yw,pt); M=np.eye(4); M[:3,:3]=R_; M[:3,3]=(c+dz-R_@c)*SC; D={n:M.copy() for n in NAMES}; mp=lambda p:R_@(V(*p)-c)+c+dz
    X=Xf((-3,2,17),rot(-31,0),1.); hd=Xf(X((9.5,0,-10.2)),X.R@rot(0,8),2.2); cur=[]
    def local(names,ax,deg):
        for n in names: h=H0[n]*SC; T_=np.eye(4); T_[:3,3]=h; I=np.eye(4); I[:3,3]=-h; D[n]=M@T_@spin(ax,deg)@I
    br=.5+.5*math.sin(1.1*t); g=np.interp(t,[0,8,10,14],[0,.2,.7,1.]); side=tuple(hd.R[:,1]); local(['BeakLow'],side,3+4*br+10*g); local(['BeakUp'],side,-2*br-4*g)
    f=lambda k:.6*math.sin(.9*t+k)+.4*math.sin(2.3*t+2*k); local([n for n in NAMES if n.startswith('Eye')],(0,0,1),6*f(1))
    local(['Hood'],side,-1.5-2.5*br+5*g); bl=max(math.exp(-((t%4.7-2.2)/.13)**2),b.get('lid',0.) if b else 0.); [D.__setitem__('Lid'+n,D['Lid'+n]@lid(n,-4+37*bl+17*g)) for n in 'LR']                # the hood breathes; the lids blink, and sink as the arms close
    for i in range(7): q=[mp(hd((-.4,(1 if i%2 else -1)*(1.0+.5*(i//2)),-1.6-.5*(i//3))))]+(b['arm'](i,arm(i,t)) if b and 'arm' in b else arm(i,t)); chain(J,[n for n in NAMES if n.startswith(f'Arm{i+1}_')],[tuple(a) for a in q],D); cur.append(q)
    for i in range(2): q=[mp(hd((-1.5,(-1 if i==0 else 1)*1.6,2.4)))]+(b['lamp'](i,lamp(i,t)) if b and 'lamp' in b else lamp(i,t)); chain(J,[n for n in NAMES if n.startswith('Lamp'+'RL'[i])],[tuple(a) for a in q],D); cur.append(q)
    return D,None,cur
def breaks(cur):
    o=[]
    for i,q in enumerate(cur[:7]):
        p,s=lk.spine([tuple(a) for a in q],160); z=p[:,2]; k=np.where(z[:-1]*z[1:]<0)[0]
        for a in k: o.append((p[a][0],p[a][1],1.6+1.8*(1-a/160),i))
    return o
UPS=None
def firsts():
    """second and place where every arm first comes through the sea"""
    global UPS
    if UPS is None:
        UPS=[]
        for i in range(7):
            for t in np.arange(0,DUR,1/12):
                q=arm(i,t); p,s=lk.spine([tuple(a) for a in q],80); m=np.where((p[:,2]>0)&(np.arange(80)>12))[0]
                if len(m): a=p[m[np.argmax(p[m,2])]]; UPS.append((t,a[0],a[1],i)); break
    return UPS
def rings(t): return [(x,y,1.+4.2*(t-a),.55*min((t-a)*4,1)*math.exp(-(t-a)/1.2)) for a,x,y,i in firsts() if 0<t-a<4]+([(38.6,-33.4,1.5+8*(t-LASH),1.3*min((t-LASH)*5,1)*math.exp(-(t-LASH)/1.1))] if t>LASH else [])
def stage(k):
    import dread; from dread import heaven,sun; from common import ship_on
    lk.EYEK=.95; heaven('#30353f','#0d0e13',(20,0),0.,amb=.30); bpy.data.objects['s'].data.energy=0; sun(16,-160,1.3,(.75,.86,1.))
    c=dict(lo='#2f3440',hi='#07080c',glow='#4f6470',glowdir=(-.4,1,.06),top=.5,gk=.25,gp=9,gw=.35,sea=.8,fw=1.3,fog=(50,210,12,1.8),ck=.6,cs=1.4,seed=8,exp=1.35,th=.5,bloom=1.25); E=(44,-72,5.4); g=hx('#a9f2d8'); L=[]
    for i,(w,r) in enumerate(((9000,1.7),(6500,1.35))): l=bpy.data.lights.new('q','POINT'); l.energy=w; l.color=tuple(g); l.shadow_soft_size=1.; o=bpy.data.objects.new('q',l); bpy.context.collection.objects.link(o); L.append((o,r))
    ride=ship_on(E,.5,lambda t:(36.5+.16*t,-34.6+.12*t,200+1.2*t)+(-1.3*hump(t,LASH,1.2),1.5*hump(t,LASH,.5),.5*math.sin(2.1*t)*hump(t,6,2)+.9*hump(t,LASH,.6)),rings,170)
    def ship(t):
        ride(t)
        for i,(o,r) in enumerate(L): o.location=tuple(lamp(i,t)[-1]+V(0,0,-r*1.75-r*2.6))
    dr=[(a-.05,.9,1500,(lambda x,y:lambda t:(x,y))(x,y),2.,8.,2.6,.06) for a,x,y,i in firsts()]+[(a+.8,2.6,900,(lambda x,y:lambda t:(x,y))(x,y),2.,2.6,.9,.04) for a,x,y,i in firsts()]
    dr+=[(LASH-.03,.25,6000,lambda t:(38.6,-33.4),3.,13.,5.5,.07),(LASH,1.,3000,lambda t:(39.5,-36.),3.6,8.,3.,.055)]
    return dict(pal='#04060a #0a0e14 #141b24 #26323c #9fb4b2',E=E,T=(17,-4,18),h=.5,c=c,ship=ship,drops=dr,amb=.30,spray=(.40,.47,.50))
def weather_at(t,cur,c):
    S=[(x,y,1.9*r,1.7*r,5.) for x,y,r,i in breaks(cur)][:9]; dz=body(t)[0][2]
    if dz>-19: S.append((0,1,13,8.5,8))
    if t>LASH-.05: S=[(38.8,-34.,3.+1.2*(t-LASH),2.4+1.*(t-LASH),4.)]+S
    c['surf']=S[:10]; k=hump(t,3.,5.); E=V(44,-72,5.4)+V(0,0,.18*math.sin(.7*t)); Tg=V(27,-8,11)*(1-k)+V(20,-5,18.4)*k; sh=sum(.10*math.exp(-(t-a)/.4) for a,*_ in firsts() if t>a)+(.38*math.exp(-(t-LASH)/.45) if t>LASH else 0); Tg=Tg+V(math.sin(t*61),0,math.cos(t*53))*sh; c['roll']=.8*math.sin(.6*t); return c,tuple(E),tuple(Tg),24.
if __name__=='__main__':
    print('arms come up',[tuple(np.round(a,1)) for a in firsts()]); near=99; w=None
    for t in np.arange(6,DUR,.25):
        P=[lk.spine([tuple(a) for a in q],60)[0] for q in at(t)[2]]
        for a in range(9):
            for b in range(a): d=np.linalg.norm(P[a][14:,None]-P[b][None,14:],axis=2).min(); 
            if a and d<near: near=d; w=(round(t,2),a,b)
    print('nearest two arms come, middle to middle',round(near,2),w)
