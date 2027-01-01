"""The blows a leviathan gives besides the one in her film: blow(who, id, e) -> what move_<who>.at gives, e = seconds from the moment it lands.
BLOWS[who][id]: a, b = first and last second; spot = where it lands (drawing units, the same world as the films); dive = she goes under with it and rises anew.
Every one begins and ends as she stands, so it fades out of the standing stretch and back into it."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import importlib; from pose import *
M_={}
def mv(who):
    if who not in M_: M_[who]=importlib.import_module('move_'+who)
    return M_[who]
def key(e,ks):
    """soft from key to key: ((second, value or tuple), ...)"""
    if e<=ks[0][0]: return np.array(ks[0][1],float)
    for (a,x),(b,y) in zip(ks,ks[1:]):
        if e<b: k=float(ss(a,b,e)); return np.array(x,float)*(1-k)+np.array(y,float)*k
    return np.array(ks[-1][1],float)
def fall(e,a,p=2.2): return min(max((e-a)/-a,0),1)**p                          # 0 at second a, 1 at the blow: a weight that lets go
# ---------------------------------------------------------------- Lotan
C_=(27.,-13.)                                                                  # where the ship lies under her head
def lotan_front(m,tau): c=np.array(m.curve_at(tau)); return c[:12]
def lotan_coil(e):
    """her back comes up all round the ship, shuts, and lets go"""
    m=mv('lotan'); front=lotan_front(m,6.3+.22*e); r=float(key(e,((-3.4,15.),(-1.5,12.6),(-.9,12.8),(0,5.3),(1.1,5.0),(2.6,10.)))); z=float(key(e,((-3.3,-15.),(-1.5,1.4),(1.2,1.0),(2.7,-15.)))); c=V(*C_,0)
    a=np.radians(np.linspace(150,-170,15)); ring=[c+V(r*math.cos(q),r*math.sin(q),z-2.4*(k/14)+.7*math.sin(1.6*e-1.1*k)) for k,q in enumerate(a)]                         # goes round once; the far end passes a little lower
    into=[V(-3,9,-13),V(4,10,-19),V(12,6,min(-14,z-8))]; out=[ring[-1]+V(-6,-10,-9),ring[-1]+V(-2,-26,-17),ring[-1]+V(20,-44,-21),ring[-1]+V(60,-60,-24)]
    rg=float(key(e,((-3.4,.2),(-1.2,.8),(0,1.),(1.5,.5),(2.7,.2)))); return m.at(6.3+.22*e+m.LATE,dict(curve=[tuple(p) for p in (*front,*into,*ring,*out)],gape=16+30*rg,rage=rg,sails=-6*rg))
def lotan_tail(e):
    """her tail stands up out of the sea on the far side of the ship and comes down across it, thickest part first, the tip last"""
    m=mv('lotan'); front=lotan_front(m,6.3+.22*e); c=V(*C_,0); d=unit(V(-1,.35,0)); base=c-d*13.; sd=V(-d[1],d[0],0); n=9; L=33.
    up=float(key(e,((-2.9,0.),(-1.25,1.)))); dn=float(key(e,((1.0,0.),(2.6,1.)))); pts=[]; p=base+V(0,0,-10+8*up-9*dn); pts.append(p.copy())
    for k in range(n):
        u=(k+.5)/n; w=e-.10*u; g=(-2.+4*math.sin(1.7*e)*0)+(1-u)*0; a=(96+16*math.sin(1.1*(e+2.9)-2.2*u)*(1-fall(w,-.55)))*(1-fall(w,-.55,1.7)); a+=9*max(0,1-abs(e+.75)/.5)*u-22*dn*u        # hangs back a moment before it falls
        pts.append(pts[-1]+(d*math.cos(math.radians(a))+V(0,0,math.sin(math.radians(a))))*L/n)
    q=np.array(pts); q[1:,2]=np.where(e>-.3,np.maximum(q[1:,2],-1.-12*dn),q[1:,2]); q[:,2]-=(1-up)*30
    road=[V(-2,9,-13),V(5,15,-20),V(18,14,-23),V(32,5,-23),V(41,-5,-21),base-d*4+V(0,0,-17+4*up)]
    rg=float(key(e,((-2.9,.2),(-1.,.7),(0,1.),(1.5,.3),(2.6,.2)))); return m.at(6.3+.22*e+m.LATE,dict(curve=[tuple(p) for p in (*front,*road,*q)],upright=(900.,901.),gape=14+26*rg,rage=rg))
def lotan_bolt(e):
    """draws herself up and holds every sail to the sky; the lightning comes; they drop"""
    m=mv('lotan'); tau=float(key(e,((-2.8,6.3),(-.5,7.75),(.15,7.75),(2.2,6.3)))); s=float(key(e,((-2.8,0.),(-.7,1.),(.1,1.),(.5,-.35),(2.2,0.)))); return m.at(tau+m.LATE,dict(curve=m.curve_at(tau),gape=18+40*max(s,0),rage=.3+.7*max(s,0),sails=26*s))
# ---------------------------------------------------------------- Kishar
STAND=8.8
def kishar_stamp(e):
    """she leans away, a fore leg goes up as high as her shell and comes straight down"""
    m=mv('kishar'); q=float(key(e,((-3.4,0.),(-1.3,1.),(-.55,1.08)))) if e<-.55 else 1.08*(1-fall(e+0,-.55)) if e<0 else 0.; w=float(key(e,((-3.4,0.),(-1.2,1.),(-.5,1.),(0.,-.75),(.7,-.5),(2.6,0.)))); jolt=1.1*math.exp(-e/.35)*math.sin(11*e) if e>0 else 0
    go=float(key(e,((-3.2,0.),(-1.3,1.),(1.4,1.),(2.6,0.)))); back=math.sin(np.pi*np.clip((e-1.4)/1.2,0,1))*2.5
    def feet(n,F):
        F=V(F[0],F[1],DOWN)                                               # nobody else lifts a foot meanwhile
        if n!=LEG_: return F
        return V(F[0]+5.*go+2.5*q,F[1]-5.*go-1.5*q,DOWN+18.*q+back)
    return m.at(STAND+.18*math.sin(.8*e),dict(turn=(-1.5*w,-3.2*w+.5*jolt,5.2*w),shift=(-1.2*w,1.4*w,1.4*w+.35*jolt),feet=feet))
LEG_='LegR1'; DOWN=-8.                                                         # the feet stand on the ground under the sea
def kishar_tilt(e):
    """the whole shell goes down in front, eight legs folded; the sea runs from under her edge"""
    m=mv('kishar'); w=float(key(e,((-4.2,0.),(-3.,-.35),(-1.,.62),(-.5,.60),(0,1.),(.5,.94),(1.4,.96),(3.,0.)))); jolt=.9*math.exp(-e/.4)*math.sin(9*e) if e>0 else 0
    return m.at(STAND+.18*math.sin(.8*e),dict(turn=(0,11.*w+jolt,0),shift=(3.4*w,0,-8.6*w+.3*jolt),feet=lambda n,F:V(F[0],F[1],DOWN),arms={1:(-16*w,6*w,-10*w,5*w,-6*w,8*max(w,0)),-1:(-14*w,-6*w,-8*w,-4*w,-5*w,8*max(w,0))}))
# ---------------------------------------------------------------- Shaqum
def shaqum_(e,way,look,sick,curl):
    m=mv('shaqum'); m.B_=dict(way=way,look=look,sick=sick,curl=curl,dip=float(ss(14,40,way)))
    try: return m.at(7.+.6*e if e<0 else 7.+.3*e)
    finally: m.B_=None
def shaqum_breach(e):
    """down his own hole, and up again with the ship over it"""
    w=float(np.interp(e,[-3.6,-3.3,-2.9,-2.4,-2.0,-1.5,-.45,0.,.35,.7,1.1,1.7,2.4],[0,1.5,9,34,52,61.5,62.5,53.,33,15.5,5.5,-.0,0.])); return shaqum_(e,w,float(key(e,((-3.6,.9),(-3.,0.),(.7,0.),(1.9,1.)))),float(key(e,((-3.6,3.),(-3.,105.),(-.1,105.),(.35,-20.),(.8,-14.),(1.6,4.)))),float(key(e,((-3.6,0.),(-3.,.9),(.2,.9),(1.4,0.)))))
def shaqum_feelers(e):
    """only his feelers come back up, all round the hull, and close over it"""
    w=float(np.interp(e,[-3.6,-3.3,-2.9,-2.4,-2.0,-1.5,-.9,0.,1.3,2.6],[0,1.5,9,36,56,63.,60.2,59.6,60.,70.])); return shaqum_(e,w,float(key(e,((-3.6,.9),(-3.,0.)))),float(key(e,((-3.6,3.),(-3.,105.)))),float(key(e,((-3.6,0.),(-3.,.9),(-1.6,.9),(-.8,-.15),(-.45,-.15),(0,1.6),(1.2,1.7),(2.4,.9)))))
# ---------------------------------------------------------------- Nuru
SUNK=[[(13,-9,7),(18,-14,4),(24,-19,-5),(27,-21,-14)],[(19,8,6),(28,12,5),(36,14,-1),(42,14,-7),(46,13,-12),(48,12,-17)]]
def nuru_drown(e):
    """both lights go under, the lids shut, the hood fills; then she drops and the sea goes with her"""
    m=mv('nuru'); d=float(key(e,((-3.8,0.),(-2.3,1.),(1.2,1.),(2.9,0.)))); f=float(key(e,((-3.8,0.),(-2.2,.2),(-.7,1.),(-.35,1.),(.25,-1.15),(.9,-1.),(2.9,0.))))
    def lamp(i,p): return [np.array(q)*(1-d)+np.array(SUNK[i][k],float)*d for k,q in enumerate(p)]
    def arm(i,p):
        out=[]
        for k,q in enumerate(p): u=(k+1)/len(p); g=np.clip(f,0,1); s=np.clip(-f,0,1); out.append(V(q[0]*(1+.10*g*u),q[1]*(1+.10*g*u),q[2]+(7*g*u if q[2]>0 else 0))*(1-s)+V(q[0]*(1-.05*u)+1,q[1]*(1-.05*u),1.5-5.*u)*s)
        return out
    return m.at(9.4+.25*e,dict(shift=(0,0,4.6*max(f,0)-11.*max(-f,0)),pitch=-5*max(f,0)+7*max(-f,0),lamp=lamp,arm=arm,lid=.95*d))
LURE=dict(wind=[(11,-9,30),(9,-17,43),(13,-25,52),(20,-31,56)],hit=[(15,-11,24),(24,-20,25),(33,-28,15),(38.6,-33.2,1.4)],deep=[(15,-11,23),(24,-20,21),(33,-28,9),(38.,-33.,-6.)])
def nuru_lure(e):
    """one lantern swings back over her head and comes down like a mace"""
    m=mv('nuru')
    def lamp(i,p):
        if i==1: return p
        o=[]
        for k,q in enumerate(p):
            w=float(ss(-2.8+.06*k,-1.1+.06*k,e)); l=fall(e-.03*(3-k),-.62-.05*(3-k),2.0); dn=float(ss(0,.5,e)); b=float(ss(1.0-.05*k,2.7,e)); v=np.array(q)*(1-w)+np.array(LURE['wind'][k],float)*w; h=np.array(LURE['hit'][k],float)*(1-dn)+np.array(LURE['deep'][k],float)*dn; v=v*(1-l)+h*l; v=v+V(0,0,10*math.sin(np.pi*l)*(k/3.)); o.append(v*(1-b)+np.array(q)*b)
        return o
    return m.at(9.4+.25*e,dict(lamp=lamp,lid=float(key(e,((-2.6,0.),(-1.2,.4),(0,.4),(2.,0.)))),pitch=float(key(e,((-2.7,0.),(-.9,-3.),(0,3.),(2.4,0.))))))
# ---------------------------------------------------------------- Labbu
def labbu_drink(e):
    """she opens as wide as she can and drinks; at the end every leg shuts over the hole at once"""
    m=mv('labbu'); o=float(key(e,((-6.5,0.),(-4.,1.),(-.6,1.),(-.5,1.),(0,-1.),(.9,-.8),(2.6,0.)))); s=float(key(e,((-.7,0.),(.15,1.),(1.,1.),(2.6,0.)))); g=.5+.5*math.sin(2.6*e)
    def leg(k,q): t=np.array([-22,-12,-14.]) if o>0 else np.array([34.,-25,-38]); w=abs(o); r=np.array(q)*(1-w)+t*w; r[0]+=2.5*math.sin(2.3*e+k*1.9)*max(o,0); return r
    return m.at(10.,dict(stone=-5.*max(o,0)+5.*max(-o,0),leg=leg,swallow=.45*g*max(o,0)+s,lift=1.6*s))
def labbu_feeler(e):
    """the legs climb out over the rim between the stones, reach up, and beat on the sea outside"""
    m=mv('labbu'); u=float(key(e,((-3.4,0.),(-1.9,.8),(-.75,1.)))); l=fall(e,-.5,1.9); b=float(ss(.7,2.4,e))
    def leg(k,q): sway=2.2*math.sin(1.9*e+1.7*k)*(1-l); r=np.array(q)*(1-u)+np.array([-39+sway,-37,-16+sway])*u; r=r*(1-l)+np.array([21.,-27,-16])*l; r=r*(1-b)+np.array(q)*b; w=float(ss(-3.2,-1.3,e))*(1-float(ss(1.,2.4,e))); return (*r,(170 if k%2 else -170)*w)      # turns outwards on its root while it is up
    return m.at(10.,dict(stone=-3.*u*(1-b),leg=leg))
BLOWS=dict(
 lotan=dict(coil=dict(f=lotan_coil,a=-3.4,b=2.7,spot=C_,win=(-.35,.6)),tail=dict(f=lotan_tail,a=-2.9,b=2.6,spot=C_,win=(-.3,.4)),bolt=dict(f=lotan_bolt,a=-2.8,b=2.2,spot=C_,win=None)),
 kishar=dict(stamp=dict(f=kishar_stamp,a=-3.4,b=2.6,spot=None,win=(-.3,.25)),tilt=dict(f=kishar_tilt,a=-4.2,b=3.,spot=(31.,-35.5),win=None)),
 shaqum=dict(breach=dict(f=shaqum_breach,a=-3.6,b=2.4,spot=None,win=(-.2,.7)),feelers=dict(f=shaqum_feelers,a=-3.6,b=2.6,spot=None,win=(-.35,.4),dive=True)),
 nuru=dict(drown=dict(f=nuru_drown,a=-3.8,b=2.9,spot=(40.2,-36.4),win=None),lure=dict(f=nuru_lure,a=-2.8,b=2.7,spot=(38.6,-33.2),win=(-.3,.2))),
 labbu=dict(drink=dict(f=labbu_drink,a=-6.5,b=2.6,spot=(0,0),win=(-.35,.5)),feeler=dict(f=labbu_feeler,a=-3.4,b=2.4,spot=None,win=(-.3,.25))))
def pose_of(who,id,e): return BLOWS[who][id]['f'](e)
