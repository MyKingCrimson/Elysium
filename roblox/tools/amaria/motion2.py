"""Movements of "to be known" and "to be held", stage 4. t (seconds) -> {bone: (place, turn)} in studs; origin = the ground under it, forward is -y.
python3 motion2.py checks everything and writes motion/known4_*.json and motion/held4_*.json"""
import numpy as np, math, json, sys, os, pathlib
from motion import rx,ry,rz,turn,ease,keys,lerpv,unit
HERE=pathlib.Path(__file__).resolve().parent; R0=json.load(open(HERE/'rigs.json')); RIGS_={f'{k}_{w}':r for k,d in R0.items() for w,r in d.items()}
def rig(f): return [(n,p,np.array(h),np.array(t)) for n,p,h,t in RIGS_[f]]
KR=rig('Known_4_m1'); HR=rig('Held_4_a'); S=2.62
def fk(R_,rot,loc={}):
    """every bone turns about its own start, turns given in the parent's frame"""
    F={}; H={n:h for n,_,h,_ in R_}
    for n,p,h,_ in R_:
        P0,Rp=F[p] if p else (np.zeros(3),np.eye(3)); h0=H[p] if p else np.zeros(3); F[n]=(P0+Rp@(h-h0+np.array(loc.get(n,(0,0,0)),float)),Rp@rot.get(n,np.eye(3)))
    return F
def limb(F,R_,names,to,pole):
    """two stretches from the start of the first bone to a place; the joint bends towards pole; third name follows the second"""
    B={n:(p,h,t) for n,p,h,t in R_}; a,b=names[:2]; p,ha,_=B[a]; hb=B[b][1]; te=B[names[-1]][2]; l1=np.linalg.norm(hb-ha); l2=np.linalg.norm(te-hb); Pp,Rp=F[p]; s=Pp+Rp@(ha-B[p][1]); d=np.array(to,float)-s; L=np.linalg.norm(d); F.setdefault('_over',{})[a]=round(float(L-(l1+l2)),2); L=min(max(L,abs(l1-l2)+.05),(l1+l2)*.998); d=d/np.linalg.norm(d)
    c=(l1*l1+L*L-l2*l2)/(2*l1*L); q=np.array(pole,float); q=unit(q-d*(q@d)); e=s+d*l1*c+q*l1*math.sqrt(max(0,1-c*c)); u,f=unit(e-s),unit(s+d*L-e); Q=turn(Rp@unit(hb-ha),u)@Rp; Q2=turn(Q@unit(te-hb),f)@Q; F[a]=(s,Q); F[b]=(e,Q2)
    for n in names[2:]: F[n]=(e+Q2@(B[n][1]-hb),Q2)
    return F
def tip(F,R_,n): h,t=[(h,t) for m,_,h,t in R_ if m==n][0]; a,R=F[n]; return a+R@(t-h)
def smooth(t,ks):
    """through all points without stopping, except where two neighbours are equal"""
    T=[q[0] for q in ks]; V=[np.atleast_1d(np.array(q[1],float)) for q in ks]; n=len(T)
    if t<=T[0]: return V[0]
    if t>=T[-1]: return V[-1]
    i=int(np.searchsorted(T,t,'right'))-1
    def g(j):
        if j in(0,n-1) or np.allclose(V[j],V[j-1]) or np.allclose(V[j],V[j+1]): return np.zeros_like(V[j])
        return (V[j+1]-V[j-1])/(T[j+1]-T[j-1])
    h=T[i+1]-T[i]; x=(t-T[i])/h; return V[i]*(2*x**3-3*x*x+1)+g(i)*h*(x**3-2*x*x+x)+V[i+1]*(3*x*x-2*x**3)+g(i+1)*h*(x**3-x*x)
num=lambda t,ks: float(smooth(t,ks)[0])
# =============================================================== TO BE KNOWN: three coats, one in the other, the child behind the last one
LAY=[('',1.,.80),('B',.78,.76),('C',.60,.62)]; H_={n:h for n,_,h,_ in KR}
def known(root=(0,0,0),tilt=0,lean=0,side=0,hips=0,chest=0,twist=0,shut=(0,0,0),gap=None,hem=(0,0),tail=0,head=0,look=0,arms=None,seed=0,loose=(0,0,0),tuck=0,low=0):
    """tilt: the whole coat about its hem (degrees forward); shut: how far each coat is closed, outermost first; arms: (hand place, which way the elbow goes, 'body' or 'ground') for R, L"""
    rot={},{}; rot,loc=rot; pv=np.array((0,-2.5 if tilt>0 else 3.6,0.)); Rr=rz(lean)@ry(side)@rx(tilt); rot['Root']=Rr; loc['Root']=np.array(root,float)+pv-rx(tilt)@pv
    rot['Hips']=rx(hips)@rz(twist*.4); C=rx(chest)@rz(twist*.6); rot['Chest']=C; pc=H_['Chest']
    for n in('BChest','CChest','SeedChest'): rot[n]=C; loc[n]=(np.eye(3)-C)@(pc-H_[n])
    rot['SeedHead']=rx(-seed)
    for (L,f,w),q,lo in zip(LAY,shut,loose):
        s=S*f; rot[L+'Tail']=rx(-hips*.9-tail)
        for k,nm in((1,'R'),(-1,'L')):
            loc[f'{L}Flap{nm}']=np.array((-k*w*s*q*.985,-.10*s*q,0)); rot[f'{L}Flap{nm}']=rz(-k*(4*q)); rot[f'{L}Hem{nm}']=rx(-(hips+chest)*1.15-(hem[0] if k>0 else hem[1])*(1 if not L else .5))
            loc[f'{L}Head{nm}']=np.array((-k*.17*s*q,0,0)); rot[f'{L}Head{nm}']=rx(head)@rz(look)
    loc['BHips']=np.array((0,-1.0*tuck,-15.0*tuck))     # bent over, the inner coats sink so that nothing of them shows under or behind the outer one
    q=ease((shut[2]-.35)/.6)
    for k,nm in((1,'R'),(-1,'L')): loc['CShut'+nm]=np.array((-k*.62*q,1.15*q,-.35*q))     # the closed lower half slips inside the coat it belongs to
    F=fk(KR,rot,loc); Pc,Rc=F['Chest']
    if low>0: # all coats are closed: the child waits below the ground, so that nothing can ever reach it
        for n in F:
            if n.startswith('Seed'): F[n]=(F[n][0]-np.array((0,0,16.*low)),F[n][1])
    for k,nm in((1,'R'),(-1,'L')):
        to,pole=(arms or REST)[0 if k>0 else 1]; sh=Pc+Rc@(H_['Arm'+nm]-pc)
        if len(to)==3: to=sh+Rc@np.array(to,float); pole=Rc@np.array(pole,float)
        else: w=to[3]; g=np.array(to[:3]); to=(sh+Rc@np.array(to[4:7]))*(1-w)+g*w; pole=Rc@np.array(pole,float)
        limb(F,KR,['Arm'+nm,'Fore'+nm,'Hand'+nm],to,pole)
    return F
HANG=lambda k,a=0,o=0: ((k*(.45+o),-1.2+a,-5.95),(k*.6,1,.0))
REST=(HANG(1),HANG(-1))
KI,KC,KE,KF=6.,2.2,4.3,7.4; KWARN,KHIT,KOPEN=.94,1.20,2.45; KON=(1.11,1.24)
def k_idle(t):
    w=2*math.pi*t/KI; b=lambda d:.5-.5*math.cos(w-d)      # the coats breathe one after the other, the innermost first
    return known(root=(0,0,.05*b(.6)),side=.9*math.sin(w),chest=1.6*b(.8)-1,shut=(.10*b(1.6),.13*b(.9),.10*b(.2)),hem=(1.5*math.sin(w),1.5*math.sin(w+.6)),head=5*b(1.2),look=4*math.sin(w-.4),arms=(HANG(1,.25*math.sin(w)),HANG(-1,.25*math.sin(w+.7))),seed=4*b(.3))
KSPEED=3.2
def k_walk(t):
    """no feet to be seen: the weight goes from side to side, the light side of the hem is pushed ahead, the back of the coat drags"""
    w=2*math.pi*t/KC; s=math.sin(w); d=math.sin(w-.7); u=math.cos(2*w)
    return known(root=(.42*s,-.25*math.sin(2*w),.14*(1-u)*.5),side=3.2*s,tilt=0,hips=3+1.*u,chest=5+1.6*math.sin(2*w-.8),twist=5*math.cos(w),shut=(.05+.05*math.sin(2*w),.06+.06*math.sin(2*w-.7),.05+.05*math.sin(2*w-1.3)),hem=(3+9*max(0,-math.cos(w+.5)),3+9*max(0,math.cos(w+.5))),tail=5+3*math.sin(2*w-1.),head=-3+2*math.sin(2*w-1.2),look=-4*math.cos(w-.3),arms=(HANG(1,1.1*math.cos(w-.4),.15*d),HANG(-1,-1.1*math.cos(w-.4),-.15*d)),seed=2)
KBACK=3.30     # everything is back in its place; only from here on the coats open, the outermost first
def k_attack(t):
    """it closes itself, innermost coat first; draws back, both hands behind the head; then the whole closed weight comes down on both hands"""
    c=lambda a,o: float(keys(t,[(a,0),(a+.30,1),(o,1),(o+.50,0)])); sh=(c(.26,KBACK+.10),c(.13,KBACK+.30),c(.0,KBACK+.50)); low=float(keys(t,[(.57,0),(.70,1),(KBACK-.12,1),(KBACK,0)])); w=float(keys(t,[(.30,0),(.88,1),(KWARN,1),(KHIT-.02,0)]))
    dn=num(t,[(KWARN-.02,0),(KHIT-.07,.55),(KHIT,1),(KHIT+.16,1.09),(KHIT+.45,1.),(KOPEN,1.),(KBACK-.15,0)]); late=num(t,[(KWARN+.04,0),(KHIT+.02,.8),(KHIT+.22,1.12),(KHIT+.55,1.),(KOPEN,1.),(KBACK-.05,0)]); jolt=0 if t<KHIT else math.exp(-(t-KHIT)*7)*math.sin((t-KHIT)*40); b=.5*math.sin(t*3)*(KHIT+.6<t<KOPEN); A=[]
    for k,o in((1,0),(-1,.03)):
        up=np.array((-k*1.2,2.3,2.6)); h0=np.array(HANG(k)[0]); mid=np.array((k*2.3,-1.9,-2.7)); mi2=np.array((k*1.4,-1.0,2.9)); over=np.array((-k*.4,-2.2,4.6)); loc=smooth(t+o,[(.30,h0),(.54,mid),(.74,mi2),(.88,up),(KWARN,up),(KWARN+.12,over),(KHIT,(k*-.3,-4.,-5)),(KOPEN+.35,(k*-.3,-4.,-5)),(KBACK+.2,h0)]); g=float(keys(t,[(KWARN+.07,0),(KHIT,1,'in'),(KOPEN,1),(KOPEN+.45,0)])); pole=smooth(t,[(.30,(k*.6,1,0)),(.54,(k*1,.55,.25)),(.80,(k*1,.05,.35)),(KWARN,(k*1,.05,.35)),(KHIT,(k*1,.3,.3)),(KOPEN,(k*1,.3,.3)),(KBACK+.2,(k*.6,1,0))]); A.append(((k*1.7,-8.9,.06,g,*loc),pole))
    return known(root=(0,-1.0*dn+.35*w,-2.6*dn),tilt=-7*w+17*dn,hips=-3*w+26*dn,chest=-7*w+34*late+1.2*jolt+b,shut=sh,hem=(-4*w+3*dn,-4*w+3*dn),tail=4*w-6*late,head=-6*w+14*late+2*jolt,arms=A,tuck=min(1,max(0,dn)),low=low)
KGONE=[(2.15,2.75),(3.35,3.90),(6.7,7.35)]      # the two outer coats thin out; the last one, a collar with no head in it, opens, is empty, and sinks flat
KEMPTY=.95      # from here on (all closed, nobody can see it) the child, the smallest head and the closed lower half are gone for good
def k_fall(t):
    """the coats close before anything else; it holds itself shut, sinks, and goes coat by coat; the last one is only cloth"""
    c=lambda a: float(keys(t,[(a,0),(a+.45,1)])); tr=0 if t>1.4 else .5*math.sin(t*37)*math.sin(math.pi*t/1.4); sag=num(t,[(1.0,0),(1.75,1),(2.0,.93),(3.,1)]); b2=num(t,[(2.75,0),(3.2,1),(3.35,.95)]); w=float(keys(t,[(.35,0),(1.15,1)])); op=num(t,[(4.0,0),(4.65,1.08),(4.95,1.)]); A=[]
    for k in(1,-1): h0=np.array(HANG(k)[0]); A.append((h0*(1-w)+np.array((-k*(3.0 if k>0 else 2.6),-3.0,-2.3-(k<0)*1.1))*w+np.array((k*.6*math.sin(math.pi*w),-1.0*math.sin(math.pi*w),0)),(k*1,.3,-.35)))
    F=known(root=(0,0,-.85*sag),side=tr,hips=5*sag,chest=tr+11*sag,shut=(c(.42),c(.20),c(0.)-1.12*op),hem=(3*sag,3*sag),head=15*sag,arms=A,low=float(keys(t,[(.88,0),(KEMPTY,1)])))
    R=rx(5*b2)
    for n in F:
        if n.startswith('B') and n[1:2].isupper(): F[n]=(R@F[n][0]+np.array((0,0,-.45*b2)),R@F[n][1])
    fl=float(keys(t,[(5.15,0),(6.15,1,'in')])); so=float(keys(t,[(5.15,0),(6.30,1)]))
    if fl>0: # nothing holds it up any more: shoulders straight down, the skirt runs out over the ground
        for n in [n for n in F if n.startswith('C') and n[1:2].isupper()]:
            p,Q=F[n]; k=1 if n.endswith('R') else -1; q=lerpv(p,p+np.array((0,0,FLATC)),fl); G=Q
            if n=='CChest': G=rz(-10*fl)@rx(-16*fl)@Q
            if 'Flap' in n: G=rz(k*16*so)@Q
            if 'Hem' in n: q=lerpv(p,np.array((k*1.5,-.1,3.3)),fl); G=rz(k*34*so)@rx(-72*so)@Q
            if 'Tail' in n: q=lerpv(p,np.array((.2,1.7,.45)),fl); G=rz(14*so)@rx(74*so)@Q
            F[n]=(q,G)
    return F
FLATC=-6.7
# =============================================================== TO BE HELD: forty-four people as one giant
HI,HC,HE,HF=7.,2.6,3.9,6.4; HH={n:h for n,_,h,_ in HR}; FOOT={1:np.array((2.3,.8,0.)),-1:np.array((-2.3,.8,0.))}; HSTANCE=.62; HSTEP=4.4; HSPEED=HSTEP/(HSTANCE*HC)
def held(root=(0,0,0),hips=np.eye(3),chest=np.eye(3),top=np.eye(3),feet=None,hands=None,knee=((.25,-1,0),(-.25,-1,0))):
    """hands: (place seen from the shoulder in the chest's frame, elbow) or (place on the ground's frame, elbow, 'world')"""
    F=fk(HR,{'Hips':hips,'Chest':chest,'Top':top},{'Hips':root}); Pc,Rc=F['Chest']
    for i,(k,nm) in enumerate(((1,'R'),(-1,'L'))):
        limb(F,HR,['Leg'+nm,'Shin'+nm],(feet or FOOT)[k],knee[i]); h=(hands or HREST)[i]; s=Pc+Rc@(HH['Arm'+nm]-HH['Chest']); w=h[2] if len(h)>2 else 0; g=h[3] if len(h)>3 else (0,0,0); to=(s+Rc@np.array(h[0],float))*(1-w)+np.array(g,float)*w; limb(F,HR,['Arm'+nm,'Fore'+nm],to,Rc@np.array(h[1],float))
    return F
HL=lambda k,y=0.,x=0.,z=0.: ((k*(2.0+x),-2.9+y,-10.3+z),(k*1,.35,0)); HREST=(HL(1),HL(-1))
def h_idle(t):
    w=2*math.pi*t/HI; b=math.sin(2*w)   # they rock each other
    return held(root=(.45*math.sin(w),0,-.22-.06*b),hips=ry(1.5*math.sin(w)),chest=ry(-2.6*math.sin(w-.5))@rx(1.2*b),top=ry(-4*math.sin(w-1.))@rx(2.5+2.5*math.sin(2*w-.8)),hands=(HL(1,.3*math.sin(w-.9)),HL(-1,.3*math.sin(w-.4))))
def h_foot(ph,k):
    if ph<HSTANCE: return FOOT[k]+np.array((0,-HSTEP/2+HSTEP*ph/HSTANCE,0))
    u=(ph-HSTANCE)/(1-HSTANCE); return FOOT[k]+np.array((0,HSTEP/2-HSTEP*ease(u),1.25*math.sin(math.pi*u)**1.2))
def h_walk(t):
    ph=(t/HC)%1; w=2*math.pi*ph; m=2*math.pi*(ph-HSTANCE/2); c=math.cos(m); s=math.sin(m)      # c: the weight is on its R foot
    return held(root=(.75*c,-.15,-.62+.20*math.cos(2*m)),hips=ry(2.4*c)@rz(6*s),chest=ry(-4.5*math.cos(m-.35))@rz(-9*math.sin(m-.2))@rx(5+1.8*math.cos(2*m-1)),top=ry(-3*math.cos(m-.8))@rx(3+2.5*math.cos(2*m-1.5)),feet={1:h_foot(ph,1),-1:h_foot((ph+.5)%1,-1)},hands=(HL(1,2.2*math.sin(m-.3),0,.7),HL(-1,-2.2*math.sin(m-.3),0,.7)))
HWARN,HHIT,HLET=1.06,1.24,2.40; HON=(1.12,1.60)
def h_attack(t):
    """it turns away and draws one arm out to the side, low; then the arm sweeps everything in front of it in, and the other arm closes the ring"""
    g=num(t,[(0,0),(.70,1),(.96,1.06),(HWARN,.95),(HHIT,-.62),(HHIT+.17,-1.12),(HHIT+.5,-1.),(HLET,-1.),(HE,0)]); lag=num(t,[(.06,0),(.80,1),(HWARN,1.05),(HHIT,.1),(HHIT+.24,-1.16),(HHIT+.6,-1.),(HLET,-1.),(HE,0)]); low=num(t,[(0,0),(.8,.62),(HWARN,.7),(HHIT,1.05),(HHIT+.3,1.12),(HLET,1),(HE,0)]); sq=num(t,[(HHIT+.1,0),(HHIT+.55,1),(HLET-.2,1),(HE-.4,0)])
    r=smooth(t,[(0,(5.5,-2.3,1.3)),(.45,(8.9,.4,2.0)),(.90,(11.2,3.6,5.0)),(HWARN,(11.4,2.6,4.8)),(1.15,(10.1,-5.6,2.7)),(HHIT,(4.1,-10.9,2.5)),(1.33,(-1.8,-9.9,2.7)),(1.52,(-3.2,-7.6,2.8)),(HLET,(-3.2,-7.6,2.8)),(3.1,(3.0,-7.,2.2)),(HE,(5.5,-2.3,1.3))]); l=smooth(t,[(0,(-5.5,-2.3,1.3)),(.8,(-4.9,-4.6,2.6)),(HWARN,(-5.3,-4.8,2.8)),(1.34,(-6.6,-7.6,2.9)),(1.48,(-2.6,-10.0,2.8)),(1.62,(-.2,-10.0,2.7)),(HLET,(-.2,-10.0,2.7)),(3.1,(-5.2,-5.,2.6)),(HE,(-5.5,-2.3,1.3))]); ep=smooth(t,[(0,(1,.35,0)),(.9,(.6,.5,.7)),(HWARN,(.6,.5,.7)),(1.4,(1,-.3,.5)),(HLET,(1,-.3,.5)),(HE,(1,.35,0))])
    return held(root=(.95*g,-.7*low,-1.25*low-.1),hips=rz(-18*g)@ry(1.5*g)@rx(6*low),chest=rz(-24*lag)@rx(4+20*low+3*sq),top=rz(-12*lag)@rx(3+4*low+12*sq),hands=((HL(1)[0],ep,1.,r),(HL(-1)[0],(-1,.1,.3),1.,l)))
HGONE=(3.0,4.5); HTWO=(5.4,6.2)      # it thins out from the edges inwards; the last two stay a moment, standing, then they are gone too
def h_fall(t):
    """the knees give, but it stays on its feet, so that it never looks like a heap: shoulders broad, heads bowed together, both arms round itself, and it rocks and breathes until it is gone"""
    k=num(t,[(.25,0),(1.05,1),(1.25,.95),(1.6,1)]); a=float(keys(t,[(.20,0),(1.35,1)])); bow=num(t,[(.5,0),(1.15,.7),(2.0,1),(2.6,1)]); tr=0 if t>1 else .9*math.sin(t*33)*math.sin(math.pi*t); on=ease((t-1.0)/.8); w=2*math.pi*(t-1.0)/2.5; rk=on*math.sin(w); br=on*math.sin(2*w-.6); H=[]
    for q,u in((1,0),(-1,1.3)): h0=np.array(HL(q)[0]); H.append((h0*(1-a)+np.array((-q*3.6,-3.7-.25*br-(q>0)*.7,-3.6-u+.2*br))*a+np.array((q*1.8*math.sin(math.pi*a),-1.8*math.sin(math.pi*a),0)),(q*1,.25*(1-a),-.1+.25*a)))
    ft={q:FOOT[q]+np.array((q*.35*k,0,0)) for q in(1,-1)}
    return held(root=(.25*tr+.55*rk,-.1*k,-1.45*k-.2+.12*br),hips=ry(tr+2.4*rk)@rx(3*k),chest=ry(-5*on*math.sin(w-.5))@rx(2*k+5*bow+2.5*br),top=ry(-5*on*math.sin(w-1.))@rx(3+19*bow+3*on*math.sin(2*w-1.3)),feet=ft,hands=H,knee=((.45,-1,0),(-.45,-1,0)))
# =============================================================== TO BE SEEN: every strand is somebody's look; it goes where it is looked at
SR=rig('Seen_4_m1'); HS={n:h for n,_,h,_ in SR}; TS_={n:t for n,_,_,t in SR}; SC=2.55
SI,SW,SE,SF=7.,2.3,4.0,7.0; SSTANCE=.60; SSTEP=3.6; SSPEED=SSTEP/(SSTANCE*SW)
PLEN={i:sum(np.linalg.norm(TS_[f'Pull{i}_{j}']-HS[f'Pull{i}_{j}']) for j in(1,2,3)) for i in range(1,7)}
OUT={1:(10.6,-5.9,4.4),2:(-9.9,-6.3,5.2),3:(8.8,7.9,4.9),4:(-9.9,5.0,4.8),5:(11.2,1.2,3.0),6:(-9.2,-7.0,12.6)}      # where the looks come from while it stands
TUCK={5:np.array((-1.75,-.45,-.3))}     # the lowest one's cloth begins deeper in the skirt, so that no corner of it stands out when it hangs
def strand(F,i,to,bow=(0,0,-1.),least=0.):
    """three stretches from its root to a place, bent evenly to the side bow"""
    n=[f'Pull{i}_{j}' for j in(1,2,3)]; Pc,Rc=F['Chest']; p=Pc+Rc@(HS[n[0]]-HS['Chest']+TUCK.get(i,0)); d=np.array(to,float)-p; L=np.linalg.norm(d); d=d/L; l=PLEN[i]; L=max(L,least*l); F.setdefault('_over',{})[n[0]]=round(float(L-l),2); b=math.acos(min(1,max(-.3,(3*min(L,l*.998)/l-1)/2))); q=np.array(bow,float); q=q-d*(q@d); q=unit(q) if np.linalg.norm(q)>1e-3 else unit(np.cross(d,(0,1,.1))); Rp=Rc
    for k,m in enumerate(n): a=(1-k)*b; u=d*math.cos(a)+q*math.sin(a); r0=unit(TS_[m]-HS[m]); Q=turn(Rp@r0,u)@Rp; F[m]=(p,Q); p=p+Q@(TS_[m]-HS[m]); Rp=Q
    return F
def E3(*l):
    R=np.eye(3)
    for ax,d in l: R=R@{'X':rx,'Y':ry,'Z':rz}[ax](d)
    return R
def seen(root=(0,0,0),hips=np.eye(3),chest=np.eye(3),neck=np.eye(3),head=np.eye(3),armR=np.eye(3),foreR=np.eye(3),armL=np.eye(3),foreL=np.eye(3),skirt=(0,0,0,0),look=0,ends=None,bows=None,least=0.):
    """skirt: front, back, right, left, degrees outwards; look: the second face turns inside the worn one; ends: strand -> place"""
    f,b,ri,le=skirt; er,el=EXTRA['R'],EXTRA['L']; armR=rx(er[0])@ry(-er[1])@armR; armL=rx(el[0])@ry(el[1])@armL; F=fk(SR,{'Hips':hips,'Chest':chest,'Neck':neck,'Head':head,'ArmR':armR,'ForeR':foreR,'ArmL':armL,'ForeL':foreL,'SkirtF':hips.T@rx(-f),'SkirtB':hips.T@rx(b),'SkirtR':hips.T@ry(-ri),'SkirtL':hips.T@ry(le)},{'Hips':root})
    a,R=F['Head']; F['DarkHead']=(a+R@(HS['DarkHead']-HS['Head']),R@rz(look))
    for i in range(1,7): strand(F,i,(ends or OUT)[i],(bows or {}).get(i,(0,0,-1.)),least)
    return F
def sbase(g,x=0.): # g: how strongly it is given over to the pull; x: which way it is drawn just now
    return dict(hips=E3(('Y',-4*g+1.5*x)),chest=E3(('Y',10*g-4*x),('Z',10*g-5*x)),neck=E3(('Y',-12*g+5*x),('X',10*g)),head=E3(('X',12*g),('Y',-11*g+4*x),('Z',-14*g+6*x)),armR=E3(('Y',-30*g+5*x),('X',10*g)),foreR=E3(('X',-34*g)),armL=E3(('Y',18*g+5*x),('X',-8*g)),foreL=E3(('X',-26*g)))
def s_idle(t):
    """drawn now to one side, now to the other; one strand after the other tightens; only the second face keeps watching you"""
    w=2*math.pi*t/SI; x=math.sin(w); E={}
    for i,p in OUT.items(): u=max(0,math.sin(w-i*1.05))**2; p=np.array(p); c=np.array((0,0,p[2])); E[i]=p+(p-c)/np.linalg.norm(p-c)*(.45*u-.9*(1-u))+np.array((.5*math.sin(w+i),0,.45*math.sin(2*w+i*1.7)))
    return seen(root=(.38*math.sin(w+.3),0,-.05-.05*math.sin(2*w)),skirt=(1,1,1+1.5*x,1-1.5*x),look=14*math.sin(w-.8)+6,ends=E,**sbase(.95,x))
def s_walk(t):
    """it does not walk: the two looks ahead tighten in turn and drag it after them, the ones behind hold it back"""
    ph=(t/SW)%1; w=2*math.pi*ph; m=w-math.pi*SSTANCE; c=math.cos(m)
    j=math.sin(2*m-.5)     # the jerk of each pull
    F=seen(root=(.55*c,.22*j,-.12+.08*math.cos(2*m)),hips=E3(('X',6+1.5*j),('Y',2.2*c),('Z',5*c)),chest=E3(('X',15+4*j),('Y',5*math.cos(m-.3)),('Z',9*math.cos(m-.3))),neck=E3(('X',-7-4*math.sin(2*m-1.2)),('Y',-5*math.cos(m-.7))),head=E3(('X',6-5*math.sin(2*m-1.6)),('Y',-6*math.cos(m-1.)),('Z',-8*math.cos(m-1.))),armR=E3(('Y',-16-6*c),('X',-14*c+8)),foreR=E3(('X',-20-8*c)),armL=E3(('Y',16-6*c),('X',14*c+8)),foreL=E3(('X',-20+8*c)),skirt=(-1+2*j,11+4*math.sin(2*m-1.4),3-3*math.cos(m-.8),3+3*math.cos(m-.8)),look=10*math.cos(m-.5),ends=s_steps(ph)[0])
    U=[]     # the farther out on a strand, the later it comes: the root goes with the step, the tip trails after it
    for lag in(0,.045,.10): E,bw=s_steps((ph-lag)%1); G=dict(F); [strand(G,i,E[i],bw[i]) for i in E]; U.append(G)
    for i in range(1,7): along(F,i,[U[q][f'Pull{i}_{q+1}'][1]@unit(TS_[f'Pull{i}_{q+1}']-HS[f'Pull{i}_{q+1}']) for q in range(3)])
    return F
def along(F,i,us):
    """three stretches from its root, each the way it is told"""
    P,Rp=F['Chest']; p=P+Rp@(HS[f'Pull{i}_1']-HS['Chest']+TUCK.get(i,0))
    for j,u in enumerate(us):
        if j: d=math.acos(max(-1,min(1,float(us[j-1]@u)))); w=math.radians(36); us[j]=u=u if d<w else unit(us[j-1]*math.sin(d-w)+u*math.sin(w))     # never a sharp knee
        m=f'Pull{i}_{j+1}'; Q=turn(Rp@unit(TS_[m]-HS[m]),u)@Rp; F[m]=(p,Q); p=p+Q@(TS_[m]-HS[m]); Rp=Q
def s_steps(ph):
    """where each strand reaches, and the side it hangs to: the two ahead taut while they pull, loose while they reach for the next step"""
    w=2*math.pi*ph; E={}; bw={}
    for i,k,p in((1,1,ph),(2,-1,(ph+.5)%1)):
        x,y0,z=7.4*k,-6.5,3.1
        if p<SSTANCE: s=math.sin(math.pi*p/SSTANCE); E[i]=np.array((x+.5*k*(1-s),y0-SSTEP/2+SSTEP*p/SSTANCE,z+.3*(1-s)))
        else: u=(p-SSTANCE)/(1-SSTANCE); s=math.sin(math.pi*u); E[i]=np.array((x+.5*k-.5*k*s,y0+SSTEP/2-SSTEP*ease(u),z+.3+1.7*s))
        bw[i]=np.array((.5*k,.5,-1.))
    for i,k,x,y,z in((3,1,6.9,7.4,3.2),(4,-1,-6.6,7.4,3.0),(5,1,8.6,4.4,2.4)): E[i]=np.array((x+.8*math.sin(w-1-i),y+.9*math.sin(2*w-1.5+i),z+.9*math.sin(2*w-i))); bw[i]=np.array((.35*k,.3*math.sin(w-i),-1.))
    E[6]=np.array((-9.4+.8*math.sin(w-.7),-1.6+1.3*math.sin(w+.4),7.6+1.0*math.sin(2*w-1.6))); bw[6]=np.array((-.3,.3,1.))     # the upper one goes off to the side, never up beside the head nor across the face
    return E,bw
SWARN,SHIT,SLET=1.00,1.18,2.30; SON=(1.08,1.24)
AIM={1:(-.9,-13.4,2.8),2:(1.0,-13.0,3.3),3:(-1.9,-9.6,2.6),4:(1.9,-9.0,3.2),5:(-.7,-6.5,2.5),6:(.3,-14.0,3.9)}   # they cross in front of it, so that nobody can stand between them
PREY=10.7; BOXED=False     # how far ahead whoever it strikes stands; BOXED: the lines of the invisible hitbox, which fill what the tips stand round
RING={1:(38,2.9),2:(-38,3.4),3:(68,2.5),4:(-68,3.1),5:(14,1.9),6:(-12,4.3)}; NEAR={1:(74,3.6),2:(-74,3.9),3:(96,2.2),4:(-96,2.7),5:(84,1.2),6:(-84,4.9)}
def s_goal(i,c=None):
    """a tip never goes into anybody: it stops a little before them, each on its own side; whoever stands close has them come round from left and right. The same rule works in the game on where they really stand: AmariaPoses"""
    c=np.array((0,-PREY)) if c is None else np.array(c,float); far=min(1,max(0,(np.linalg.norm(c)-5.5)/4.5)); (a,z),(a1,z1)=NEAR[i],RING[i]; a=math.radians(a+(a1-a)*far); z=z+(z1-z)*far; r=1.6+.9*abs(math.sin(a)); d=-c/np.linalg.norm(c); k=1 if i in(1,3,5) else -1; s=np.array((d[1],-d[0]))     # s: to the side of +x when it stands ahead
    q=c+(d*math.cos(a)+s*math.sin(a))*r; return np.array((q[0],q[1],z)),np.array((k*1.,0,.35))
def s_attack(t):
    """the strands are drawn far back and the bowed head comes up: for the first time it looks at you; then every look lands on the same place"""
    b=num(t,[(0,0),(.70,1),(.90,1.05),(SWARN,1.)]) if t<SWARN else num(t,[(SWARN,1.),(SHIT-.02,0),(9,0)]); f=num(t,[(SWARN,0),(SHIT,.85),(SHIT+.18,1.12),(SHIT+.5,1),(SLET,1),(SE-.35,0)]); lt=num(t,[(SWARN+.05,0),(SHIT+.05,.8),(SHIT+.28,1.12),(SHIT+.65,1),(SLET,1),(SE,0)]); g=.95*(1-max(0,min(1,max(b,f)))); tug=.35*math.sin(t*7)*(SHIT+.5<t<SLET)*math.sin(math.pi*(t-SHIT-.5)/(SLET-SHIT-.5)); B=sbase(g); E={}; bw={}
    root=np.array((0,.9*b-2.5*f+.3*tug,-.05-.8*f)); add=lambda k,R: B.__setitem__(k,B[k]@R)
    add('hips',rx(-6*b+14*f)); add('chest',rx(-13*b+33*lt+1.5*tug)); add('neck',rx(6*b-6*lt)); add('head',rx(3*b-14*lt)); add('armR',rx(18*b-52*lt)@ry(-14*b-6*f)); add('armL',rx(18*b-46*lt)@ry(14*b+6*f)); add('foreR',rx(-16*b-12*lt)); add('foreL',rx(-16*b-14*lt))
    for i in range(1,7):
        k=1 if i in(1,3,5) else -1; o=.012*(i%3); back=np.array({1:(9.6,4.6,9.5),2:(-9.6,4.2,8.8),3:(6.6,9.0,7.0),4:(-6.6,8.8,6.4),5:(8.4,7.2,3.6),6:(-7.4,5.4,15.0)}[i],float); r0=HS[f'Pull{i}_1']; back=r0+unit(back+np.array((0,0,{1:3.5,2:1.0,3:2.5,4:-1.,5:0,6:0}[i]))-r0)*PLEN[i]*.95+np.array((0,1.2,-.3)); a,out=(np.array(AIM[i],float),None) if BOXED else s_goal(i); side=np.array((k*(8.6 if i in(1,2,6) else 8.2),-4.2,(back[2]+a[2])/2)); idle_=np.array(s_idle_end(i)); rel=np.array((k*7.0,-7.5,3.4))
        E[i]=smooth(t,[(0,idle_),(.35+o*3,(idle_+back)*.5+np.array((k*1.2,0,1.))),(.80+o,back),(SWARN+o,back),(SWARN+.09+o*.5,side),(SHIT,a),(SLET+o*5,a),(SLET+.65+o*5,rel),(SE,idle_)]); ac=min(1,max(0,b,f)); bw[i]=np.array((k*.45*ac,.4*math.sin(math.pi*min(1,max(0,(t-SWARN)/(SHIT-SWARN)))),-1.+.15*ac)); h=float(num(t,[(SWARN+.04,0),(SHIT-.03,1),(SLET,1),(SLET+.6,0)])); h=min(1,max(0,h)); bw[i]=bw[i] if BOXED else bw[i]*(1-h)+out*h
    return seen(root=root,skirt=(-3*b+4*f,4*b+9*lt,1,1),look=(6+14*math.sin(-.8))*(1-max(b,f if f>0 else 0)),ends=E,bows={i:q for i,q in bw.items()},**B)
def s_idle_end(i): w=0.; u=max(0,math.sin(w-i*1.05))**2; p=np.array(OUT[i]); c=np.array((0,0,p[2])); return p+(p-c)/np.linalg.norm(p-c)*(.45*u-.9*(1-u))+np.array((.5*math.sin(w+i),0,.45*math.sin(2*w+i*1.7)))
SLACK={6:.30,1:.75,4:1.20,3:1.60,5:1.95,2:2.40}; SGONE=(4.7,6.7)     # one look after the other turns away; the strands thin out first, then what is left of it
def s_fall(t):
    """nobody looks any more: strand after strand goes slack and drops; each time it gives way to the other side; at last nothing pulls, it stands straight, lifts its head, looks for somebody, and is no longer there"""
    E={}; bw={}; x=0; g=.95; kick=0
    for i,t0 in SLACK.items():
        k=1 if i in(1,3,5) else -1; o=np.array(s_idle_end(i)); y=-1 if i in(1,2,6) else 1; lie=np.array((k*(5.6 if i!=5 else 6.6),y*4.4 if i!=5 else 1.2,.30 if i!=6 else .35)); q=float(keys(t,[(t0,0),(t0+.80,1,'in')])); jolt=0 if t<t0 else math.exp(-(t-t0)*2.6)*math.sin((t-t0)*6); x-=k*jolt*.9; kick+=jolt; g-=.95/6*ease((t-t0)/.9)
        E[i]=o*(1-q)+lie*q+np.array((k*.8*math.sin(math.pi*q),0,0)); bw[i]=np.array((k*1.,y*.3,-1.+1.2*q))
    B=sbase(max(0,g),x); up=float(keys(t,[(3.1,0),(3.9,1)])); s=float(smooth(t,[(3.7,0),(4.3,1),(5.0,-1),(5.7,0)])[0]) if t>3.7 else 0.; br=math.sin((t-3.)*2.2)*up; B['head']=B['head']@rx(-7*up)@rz(20*s); B['chest']=B['chest']@rx(-2*up+1.0*br)@rz(6*s); B['armR']=B['armR']@rx(1.5*br); B['armL']=B['armL']@rx(1.5*br)
    return seen(root=(.35*x,0,-.05-.25*min(1,abs(kick))),skirt=(1+2*abs(x),1+2*abs(x),1+3*x,1-3*x),look=12*s,ends=E,bows=bw,**B)
EXTRA={'R':(0,0),'L':(0,0)}      # how far the arms give way to the strands beside them, in degrees back and out: made by arms.py
ASIDE=json.load(open(str(HERE/'seen_arms.json'))) if os.path.exists(str(HERE/'seen_arms.json')) else {}
def aside(nm,f):
    def g(t):
        for k in 'RL':
            T=ASIDE.get(nm,{}).get(k); EXTRA[k]=(0,0)
            if T: u=min(max(t*30,0),len(T)-1.001); i=int(u); EXTRA[k]=tuple(a+(b-a)*(u-i) for a,b in zip(T[i],T[i+1]))
        F=f(t); EXTRA['R']=EXTRA['L']=(0,0); return F
    return g
s_idle,s_walk,s_attack,s_fall=aside('idle',s_idle),aside('walk',s_walk),aside('attack',s_attack),aside('fall',s_fall)
MOVES={'known':{'idle':(k_idle,KI),'walk':(k_walk,KC),'attack':(k_attack,KE),'fall':(k_fall,KF)},'held':{'idle':(h_idle,HI),'walk':(h_walk,HC),'attack':(h_attack,HE),'fall':(h_fall,HF)},'seen':{'idle':(s_idle,SI),'walk':(s_walk,SW),'attack':(s_attack,SE),'fall':(s_fall,SF)}}
def frames(kind,nm,t): F=MOVES[kind][nm][0](t); return F
# ---------------------------------------------------------------- the invisible hitboxes: what you see come down, only while it comes down
def seg(kind,t):
    """[(from, to, radius)]"""
    if kind=='known': F=k_attack(t); c=F['Chest'][0]; n=c+F['Chest'][1]@np.array((0,0,3.6)); return [(F['Fore'+k][0],tip(F,KR,'Hand'+k),1.25) for k in 'RL']+[(c,n,2.1)]
    if kind=='seen': F=s_attack(t); return [(F[f'Pull{i}_{j}'][0],tip(F,SR,f'Pull{i}_{j}'),.55) for i in range(1,7) for j in(2,3)]
    F=h_attack(t); S_=[]     # first the sweeping arm, then the one that closes the ring
    for k in ('R' if t<=1.33 else '')+('L' if t>=1.36 else ''): e=F['Fore'+k][0]; S_+=[(e*.5+F['Arm'+k][0]*.5,e,1.2),(e,tip(F,HR,'Fore'+k),1.3)]
    return S_
def struck(kind,x,y):
    from motion import gap
    a,b=dict(known=KON,held=HON,seen=SON)[kind]
    for i in range(int(a*240),int(b*240)+1):
        for p,q,r_ in SEGS.setdefault((kind,i),seg(kind,i/240)):
            for u in np.linspace(0,1,9):
                if gap(p+(q-p)*u,x,y)<r_: return i/240
SEGS={}
def export():
    import bpy; from mathutils import Matrix
    for kind in MOVES:
        for nm,(f,T) in MOVES[kind].items():
            K=[]
            for i in range(round(T*30)+1): F=f(min(T,i/30)); F.pop('_over'); K.append({b:[round(float(x),4) for x in (*a,*Matrix(np.asarray(R).tolist()).to_quaternion())] for b,(a,R) in F.items()})
            d=dict(name=nm,length=T,fps=30,loop=nm in('idle','walk'),unit='studs',up='z',forward='-y',keys=K)
            if nm=='walk': d['speed']=round(dict(known=KSPEED,held=HSPEED,seen=SSPEED)[kind],3)
            if kind=='seen': 
                if nm=='fall': d['events']=dict(slack=SLACK,thinsOut=SGONE)
                if nm=='attack': d['hit']=dict(warn=[0,SWARN],on=SON,lands=SHIT,stuck=[SHIT,SLET],bones=[[f'Pull{i}_2',f'Pull{i}_3',.55] for i in range(1,7)])
                json.dump(d,open(f'{HERE}/out/{kind}4_{nm}.json','w'),separators=(',',':')); continue
            if nm=='fall': d['events']=dict(layersToMist=KGONE,childGone=KEMPTY,smallestHeadGone=KEMPTY) if kind=='known' else dict(allToMist=HGONE,twoLeftFrom=HGONE[0]+.6,mist='pale, thin, from the edges inwards, drifting sideways',twoToMist=HTWO)
            if nm=='attack': W=(KWARN,KHIT,KOPEN,KON) if kind=='known' else (HWARN,HHIT,HLET,HON); d['hit']=dict(warn=[0,W[0]],on=W[3],lands=W[1],stuck=[W[1],W[2]],bones=[['ForeR','HandR',1.25],['ForeL','HandL',1.25],['Chest','neck',2.1]] if kind=='known' else [['ArmR half','ForeR',1.2,1.12,1.33],['ForeR','tip',1.3,1.12,1.33],['ArmL half','ForeL',1.2,1.36,1.60],['ForeL','tip',1.3,1.36,1.60]])
            json.dump(d,open(f'{HERE}/out/{kind}4_{nm}.json','w'),separators=(',',':'))
if __name__=='__main__':
    ONLY=[k for k in sys.argv[1:] if k in MOVES] or list(MOVES)
    for kind,R_ in [q for q in(('known',KR),('held',HR),('seen',SR)) if q[0] in ONLY]:
        ends=('HandR','HandL') if kind=='known' else tuple(f'Pull{i}_3' for i in range(1,7))+('HandR','HandL') if kind=='seen' else ('ForeR','ForeL','ShinR','ShinL')
        for nm,(f,T) in MOVES[kind].items():
            lo={e:9 for e in ends}; ov={}; v=(0,); pr=None
            for i in range(int(T*60)+1):
                F=f(i/60); O=F.pop('_over'); [ov.__setitem__(k,max(ov.get(k,-9),x)) for k,x in O.items()]; q={e:tip(F,R_,e) for e in ends}; [lo.__setitem__(e,min(lo[e],round(float(q[e][2]),2))) for e in ends]; Q={**{n:F[n][0] for n in F},**{e+'_':q[e] for e in ends}}
                if pr: m=max(Q,key=lambda n:np.linalg.norm(Q[n]-pr[n])); v=max(v,(round(float(np.linalg.norm(Q[m]-pr[m])*60),1),m,round(i/60,2)))
                pr=Q
            a,b=f(0),f(T); jump=max(np.linalg.norm(a[n][0]-b[n][0]) for n in a if n!='_over'); print(kind,nm,'lowest',lo,'arm short by',ov,'fastest',v,'loop',round(float(jump),3))
    print('speeds',KSPEED,round(HSPEED,2))
    for t in() if 'known' not in ONLY else (0,.5,.7,.9,1.0,1.08,1.14,1.2,1.4,2.2): F=k_attack(t); print('known',t,'shoulder',np.round(F['ArmR'][0],1),'hand',np.round(tip(F,KR,'HandR'),1),'head',np.round(tip(F,KR,'HeadR'),1),F['_over']['ArmR'])
    if 'seen' in ONLY: print('planted strands, slide in studs:',[(i,round(max(np.linalg.norm(tip(s_walk(q*SW+o*SW),SR,f'Pull{i}_3')-np.array((7.6*k,-6.7-SSTEP/2+SSTEP*q/SSTANCE,3.1))) for q in np.linspace(0,SSTANCE,9)),2)) for i,k,o in((1,1,0),(2,-1,.5))])
    for t in() if 'held' not in ONLY else (0,.9,1.06,1.12,1.18,1.24,1.31,1.5): F=h_attack(t); print('held',t,'shoulder',np.round(F['ArmR'][0],1),'hand',np.round(tip(F,HR,'ForeR'),1),'L',np.round(tip(F,HR,'ForeL'),1),F['_over'])
    for kind in ONLY:
        print(kind,'who is struck, 1 stud steps, -14..14 across, rows = studs ahead')
        for y in range(-2,16): print('%3d '%y,''.join('X' if struck(kind,x,-y) else '.' for x in range(-14,15)))
    if 'x' in sys.argv: export()
