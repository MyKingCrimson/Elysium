"""Movements of "to have her back", stage 4. One function per movement: t (seconds) -> {bone: (place, turn)} in studs, the carrier's own ground point is the origin, forward is -y.
The long arms are telescopes: straight from shoulder to hand, their three stretches slide into one another. python3 motion.py checks everything and writes motion/*.json"""
import numpy as np, math, json, sys, pathlib; HERE=pathlib.Path(__file__).resolve().parent
K=1.5; N=8; SEG=10./N; Z0=3.5; Y0=.42; ARM=3.0*2.3*K; SLIDE=1.035   # the hand's block is .07 of the arm; the sleeves give a little beyond their rest length
def rx(d): a=math.radians(d); c,s=math.cos(a),math.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def ry(d): a=math.radians(d); c,s=math.cos(a),math.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def rz(d): a=math.radians(d); c,s=math.cos(a),math.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def turn(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b
    if c<-.9999: return rx(180)
    k=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+k+k@k/(1+c)
def ease(x): x=min(1,max(0,x)); return x*x*x*(x*(6*x-15)+10)
def keys(t,ks):
    """soft curve through (time, value[, how]) ; value number or tuple; how 'in' = falls faster and faster"""
    if t<=ks[0][0]: return np.array(ks[0][1],float)
    for a,b in zip(ks,ks[1:]):
        if t<=b[0]: x=(t-a[0])/(b[0]-a[0]); h=b[2] if len(b)>2 else ''; w=x**2.2 if h=='in' else 1-(1-x)**3 if h=='out' else ease(x); return np.array(a[1],float)*(1-w)+np.array(b[1],float)*w
    return np.array(ks[-1][1],float)
def lerpv(a,b,w): return np.array(a,float)*(1-w)+np.array(b,float)*w
# the carrier's bones: name, parent, rest place
BODY=[('Hips',None,(0,0,2.7)),('Chest','Hips',(0,0,3.1)),('Head','Chest',(0,0,4.7))]+[x for k,n in((1,'R'),(-1,'L')) for x in(('Arm'+n,'Chest',(1.5*k,0,4.45)),('Fore'+n,'Arm'+n,(1.5*k,0,3.6)),('Hand'+n,'Fore'+n,(1.5*k,0,2.45)),('Leg'+n,'Hips',(.5*k,0,2.7)),('Shin'+n,'Leg'+n,(.5*k,0,1.45)),('Foot'+n,'Shin'+n,(.5*k,0,.3)))]
def pose(p):
    """p: root (place), carrier {bone: turn about x or matrix}, spine 8 turns, side 8 turns sideways, chest, neck, head (matrices or degrees), hands {R,L: place}, grip"""
    F={}; rest=dict((n,np.array(h,float)) for n,_,h in BODY); m=lambda v: v if isinstance(v,np.ndarray) and v.shape==(3,3) else rx(v)
    root=np.array(p.get('root',(0,0,0)),float); C=p.get('carrier',{}); R0=m(p.get('rootturn',0.)); F['Root']=(root,R0)
    for n,par,h in BODY:
        if par is None: P0,Rp,h0=root,R0,np.zeros(3)
        else: P0,Rp=F[par]; h0=rest[par]
        F[n]=(P0+Rp@(np.array(h,float)-h0),Rp@m(C.get(n,0)))
    P,R=F['Chest']; P=P+R@(np.array((0,Y0,Z0))-rest['Chest']); sd=p.get('side',[0]*N); tw=p.get('twist',[0]*N)
    for i,(d,s,w) in enumerate(zip(p['spine'],sd,tw)): R=R@rx(d)@ry(s)@rz(w); F[f'Her{i+1}']=(P,R); P=P+R@np.array((0,0,SEG))
    R=R@m(p.get('chest',0)); F['HerChest']=(P,R); W,RW=P,R; n=P+R@np.array((0,0,1.9*K)); Rn=R@m(p.get('neck',0)); F['HerNeck']=(n,Rn); h=n+Rn@np.array((0,0,.35*K)); F['HerHead']=(h,Rn@m(p.get('head',0)))
    F['_len']={}
    if p.get('swing'): # the carried one swings from the place between his shoulder blades
        A0=F['Her1'][0]; S_=rx(p['swing'])
        for b in ['Root']+[x[0] for x in BODY]: F[b]=(A0+S_@(F[b][0]-A0),S_@F[b][1])
    for nm,k in(('R',1),('L',-1)):
        s=W+RW@np.array((1.36*K*k,0,1.7*K))
        if p.get('bend',{}).get(nm): F.update(bent(s,RW,nm,*p['bend'][nm])); F['_len'][nm]=ARM; continue
        to=np.array(p['hands'][nm],float); d=to-s; L=np.linalg.norm(d); d=d/L; F['_len'][nm]=L
        L=min(L,ARM*SLIDE)
        ref=RW@np.array((0,0,-1.)); Q=turn(ref,d)@RW; hd=L-ARM*.07; low=hd-ARM*.28; F['HerArm'+nm]=(s,Q); F['HerFore'+nm]=(s+d*max(.0,min(low*.52,ARM*.31)),Q); F['HerLow'+nm]=(s+d*low,Q)
        g=p.get('palm',{}).get(nm); F['HerHand'+nm]=(s+d*hd,Q if g is None else Q@m(g))
    return F
def unit(v): v=np.array(v,float); return v/np.linalg.norm(v)
def bent(s,RW,nm,u,lu,f,lf):
    """an arm with its elbow bent: upper arm in direction u, forearm with the hand in direction f, both lengths in studs"""
    u,f=unit(u),unit(f); Q=turn(RW@np.array((0,0,-1.)),u)@RW; Q2=turn(u,f)@Q if u@f>-.999 else Q; e=s+u*lu; hd=lf-ARM*.07
    return {'HerArm'+nm:(s,Q),'HerFore'+nm:(e,Q2),'HerLow'+nm:(e+f*max(.0,min(hd-ARM*.28,ARM*.30)),Q2),'HerHand'+nm:(e+f*hd,Q2)}
def shoulder(p,nm):
    q=dict(p,hands={'R':(0,0,-50),'L':(0,0,-50)}); return pose(q)['HerArm'+nm][0]
# ---------------------------------------------------------------- walking
SP=(-57,-5,26,38,35,24,14,4); HANG={'Hips':2,'Chest':3,'Head':-4,'LegR':8,'LegL':14,'ShinR':10,'ShinL':14,'FootR':34,'FootL':38,'ArmR':-3,'ArmL':-6}
CYC=2.4; STANCE=.62; STEP=6.2; SPEED=STEP/(STANCE*CYC)      # studs a second: a planted hand never slides
HX=2.35; HY=-4.95
def hand(ph,k):
    """one hand in the walk; ph 0..1, planted for the first part, then drawn in, carried forward and set down"""
    x=HX*k
    if ph<STANCE: return np.array((x,HY-STEP/2+STEP*ph/STANCE,0.)),1.
    u=(ph-STANCE)/(1-STANCE); f=ease(u); up=math.sin(math.pi*u**.85)**1.25; return np.array((x+.35*k*up,HY+STEP/2-STEP*f,2.6*up)),0.
def walk(t):
    ph=(t/CYC)%1; w=2*math.pi*ph; b=2*w; R,_=hand(ph,1); L,_=hand((ph+.5)%1,-1); lean=math.cos(w-2*math.pi*STANCE/2)
    sw=[1.6*math.sin(w-.35*i+1.) for i in range(N)]; brk=[1.0*math.sin(b-.5*i) for i in range(N)]
    C=dict(HANG); lag=math.sin(b-1.2); C.update({'Hips':2+1.5*lag,'Chest':3+1.5*math.sin(b-.7),'Head':-4+3*math.sin(b-1.6),'LegR':10+5*math.sin(b-1.9),'LegL':14+5*math.sin(b-2.3),'ShinR':12+5*math.sin(b-2.4),'ShinL':15+5*math.sin(b-2.8),'ArmR':-4+5*math.sin(b-1.5),'ArmL':-6+5*math.sin(b-1.8)})
    return dict(root=(.10*math.sin(w+.4),.10*math.sin(b-.9),.02+.06*(1+math.sin(b-.4))),carrier=C,spine=[a+c for a,c in zip(SP,brk)],side=sw,chest=6+1.5*math.sin(b),neck=rx(-30+2*math.sin(b-.8))@ry(3*math.sin(w)),head=rx(-30+3*math.sin(b-1.2))@rz(5*math.sin(w-.5)),hands={'R':R,'L':L})
# ---------------------------------------------------------------- one attack: the long arm goes up, stays, and is laid down where you stand
WARN,HIT,STUCK,END=1.04,1.20,2.35,3.6; REACH=-12.4      # the hand comes down 12 to 13 studs before the carrier
DROP=.94     # the arm starts down here; seven pictures of thirty a second until it lands
def swing(t,p,r0,down):
    """where the arm points: close to the body on the way up, elbow bent out to the side, forearm and hand hanging behind the head; it straightens only on the way down"""
    s=shoulder(p,'R'); d0=unit(r0-s); L0=np.linalg.norm(r0-s); d1=unit(down-s); L1=np.linalg.norm(down-s); U,Fo=ARM*.35,ARM*.65
    up_u,up_f=(.80,.10,.52),(-.50,.86,-.10)
    if HIT<=t<=STUCK: return None
    if t<HIT:
        k=[(0,(*d0,L0*.35)),(.32,(.80,.05,-.55,U*.95)),(.76,(*up_u,U)),(DROP,(*up_u,U)),(DROP+.13,(.55,-.72,.30,U),'in'),(HIT-.045,(*unit(d1+np.array((.10,0,.30))),L1*.35)),(HIT,(*d1,L1*.35))]
        m=[(0,(*d0,L0*.65)),(.32,(-.25,-.10,-.95,4.6)),(.55,(-.45,.45,-.60,4.4)),(.76,(*up_f,4.6)),(DROP,(*up_f,4.6)),(DROP+.09,(-.25,.30,.90,5.6)),(DROP+.17,(.0,-.55,.80,Fo)),(HIT-.03,(*unit(d1+np.array((0,0,.42))),L1*.65)),(HIT,(*d1,L1*.65))]
    else:
        k=[(STUCK,(*d1,L1*.35)),(STUCK+.45,(.70,-.30,-.60,U*.95)),(END,(*d0,L0*.35))]; m=[(STUCK,(*d1,L1*.65)),(STUCK+.45,(-.20,-.45,-.85,4.6)),(END,(*d0,L0*.65))]
    lin=lambda ks: curve(t,ks)
    a,b=lin(k),lin(m); return a[:3],a[3],b[:3],b[3]
def curve(t,ks):
    """smooth through all points without stopping at them (only where two neighbours are equal)"""
    T=[q[0] for q in ks]; V=[np.array(q[1],float) for q in ks]; i=max(0,min(len(T)-2,int(np.searchsorted(T,t,'right'))-1)); g=lambda j: np.zeros(4) if j in(0,len(T)-1) and j==0 or j>0 and np.allclose(V[j],V[j-1]) or j<len(T)-1 and np.allclose(V[j],V[j+1]) else (V[min(j+1,len(T)-1)]-V[max(j-1,0)])/(T[min(j+1,len(T)-1)]-T[max(j-1,0)])
    h=T[i+1]-T[i]; x=min(1,max(0,(t-T[i])/h)); return V[i]*(2*x**3-3*x*x+1)+g(i)*h*(x**3-2*x*x+x)+V[i+1]*(3*x*x-2*x**3)+g(i+1)*h*(x**3-x*x)
def attack(t):
    base=walk(0.); r0,l0=base['hands']['R'],base['hands']['L']; plant=np.array((-2.9,-5.0,0.)); down=np.array((-1.0,REACH,0.))
    L=keys(t,[(0,l0),(.12,l0),(.30,lerpv(l0,plant,.5)+np.array((0,0,1.2))),(.46,plant),(STUCK+.55,plant),(STUCK+.8,lerpv(l0,plant,.5)+np.array((0,0,1.2))),(END-.1,l0)])
    up=float(keys(t,[(0,0),(.76,1),(DROP-.10,1),(HIT-.04,0),(3,0)])); sink=.93*np.array((3.5,4,5,6,7,6.5,5,3.)); rise_=np.array((0,-1,-2,-2,-2,-1,0,0.)); dn=[]
    for i in range(N): # the back gives way first where it leaves him, the shoulders follow, all of it sinks on after the hand has landed
        o=.022*i; dn.append(float(keys(t,[(DROP-.16+o,0),(DROP-.02+o,.22),(HIT-.01+o*.35,1),(HIT+.20+o,1.22),(HIT+.62+o,1.),(STUCK,1.),(END,0)])))
    m=dn[-1]; tau=max(0,t-(DROP-.02)); sw=0 if t>HIT+2 else 9*math.exp(-1.5*tau)*math.sin(2*math.pi*tau/1.25)*ease(tau/.15)*(1-ease((t-HIT-1.2)/.8)); hold=.5*math.sin(t*2.1)
    shake=0 if t<HIT or t>HIT+.5 else math.exp(-(t-HIT)*9)*math.sin((t-HIT)*46); C=dict(HANG); C.update({'Head':-4+8*up+.5*sw,'LegR':8+.9*sw,'LegL':14+.7*sw,'ShinR':10+.6*sw,'ShinL':14+.5*sw,'ArmR':-3-1.1*sw,'ArmL':-6-1.0*sw,'Chest':3+2*up})
    pull=float(keys(t,[(DROP,0),(HIT+.02,-.5),(HIT+.50,.10),(HIT+1.0,0)])); p=dict(root=(0,pull,.05+.10*up),carrier=C,swing=sw,spine=[a+u*up+d*w+.8*shake+hold*(HIT+.7<t<STUCK) for a,u,d,w in zip(SP,rise_,sink,dn)],twist=[-1.6*up+1.2*m]*N,chest=rx(6-4*up+8*m)@ry(-20*up+4*m),neck=rx(-30+10*up-4*m),head=rx(-30+14*up-12*m)@ry(-8*up),hands={'R':down,'L':L})
    q=swing(t,p,r0,down); 
    if q is not None: p['bend']={'R':q}
    return p
# ---------------------------------------------------------------- between two shapes of the long body: rising from rest, and the fall
def slerp(A,B,w):
    D=A.T@B; a=math.acos(max(-1,min(1,(np.trace(D)-1)/2)))
    if a<1e-5: return A
    if a>3.10: ax=np.array((1.,0,0)) # half a turn: over the side axis
    else: ax=np.array((D[2,1]-D[1,2],D[0,2]-D[2,0],D[1,0]-D[0,1]))/(2*math.sin(a))
    q=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return A@(np.eye(3)+math.sin(a*w)*q+(1-math.cos(a*w))*q@q)
def quiet(f,*a):
    import io,contextlib
    with contextlib.redirect_stdout(io.StringIO()): return f(*a)
def nodes(F): return np.array([F[f'Her{i+1}'][0] for i in range(N)]+[F['HerChest'][0]])
def between(P,E,neck,head,hands,p):
    """frames from the nine places of the body and the turn of her chest"""
    import poses
    F=pose(dict(p,spine=[0]*N,hands={'R':(0,0,-50),'L':(0,0,-50)})); R=quiet(poses.body,P,None,E)
    for i in range(N): F[f'Her{i+1}']=(P[i],R[i])
    W=P[N]; F['HerChest']=(W,E); n=W+E@np.array((0,0,1.9*K)); Rn=E@neck; F['HerNeck']=(n,Rn); F['HerHead']=(n+Rn@np.array((0,0,.35*K)),Rn@head)
    for nm,k in(('R',1),('L',-1)):
        s=W+E@np.array((1.36*K*k,0,1.7*K)); d=np.array(hands[nm],float)-s; L=np.linalg.norm(d); d=d/L; F['_len'][nm]=L; L=min(max(L,3.7),ARM*SLIDE); Q=turn(E@np.array((0,0,-1.)),d)@E; hd=L-ARM*.07; low=hd-ARM*.28; F['HerArm'+nm]=(s,Q); F['HerFore'+nm]=(s+d*min(low*.52,ARM*.31),Q); F['HerLow'+nm]=(s+d*low,Q); F['HerHand'+nm]=(s+d*hd,Q)
    return F
def tip(F,nm): a,R=F['HerHand'+nm]; return a+R@np.array((0,0,-ARM*.07))
def parts(F): E=F['HerChest'][1]; Rn=F['HerNeck'][1]; return nodes(F),E,E.T@Rn,Rn.T@F['HerHead'][1],{k:tip(F,k) for k in 'RL'}
def wide(i): t=i/N; return float(np.interp(t,[0,.12,.38,1.],[.4,.7,1.45,1.25]))
def off(P,at=(0,0)):
    """pushes the body sideways until its cloth lies clear of him, head and shoulders too; softly, by height"""
    P=np.array(P,float)
    for i in range(3,N+1):
        d=P[i,:2]-np.array(at); r_=np.linalg.norm(d); low=1-ease((P[i,2]-5.4-wide(i)*.8)/1.3); need=(1.25+wide(i))*low
        if r_<need: P[i,:2]=np.array(at)+(d/r_ if r_>.3 else np.array((1.,.0)))*need
    return P
RISE=2.8
def rise(t):
    """from rest to the walk: the long body slides off the ground, up past his shoulder and over him"""
    if t<=0: return idle(0)
    if t>=RISE: return pose(walk(0))
    A,B=parts(idle(0)),parts(pose(walk(0))); P=[]
    for i in range(N+1): # first up beside him, then in over him
        o=.05*(N-i); z=float(keys(t,[(.25+o,0),(1.55+o,1)])); w=float(keys(t,[(.95+o,0),(2.15+o,1)])); q=lerpv(A[0][i],B[0][i],w); P.append(np.array((q[0]+1.2*math.sin(math.pi*w)*(i/N),q[1],A[0][i][2]*(1-z)+B[0][i][2]*z+.5*math.sin(math.pi*z)*(i/N))))
    P=off(P)
    w=float(keys(t,[(.35,0),(2.1,1)])); H={}
    for nm,t0 in(('R',.35),('L',1.35)): u=float(keys(t,[(t0,0),(t0+1.0,1)])); H[nm]=lerpv(A[4][nm],B[4][nm],u)+np.array((0,0,3.0*math.sin(math.pi*u)))
    a=float(keys(t,[(.7,0),(2.0,1)])); C={k:v*a for k,v in walk(0)['carrier'].items()}
    return between(np.array(P),slerp(A[1],B[1],w),slerp(A[2],B[2],w),slerp(A[3],B[3],w),H,dict(root=np.array(walk(0)['root'])*a,carrier=C))
FALL=5.6; LOOSE=1.75; GONE=(1.05,1.65)     # the coat comes loose; the lost one's head and hands turn to mist
LIE=[(.9,2.9,.0),(1.9,3.1,.0),(3.0,2.7,.0),(3.9,1.8,.0),(4.4,.6,.0),(4.6,-.8,.0),(4.5,-2.4,.0)]
FLAT=[.28-q for q in(.30,.45,.75,1.0,.98,.92,.86,.80,.62)]      # how deep each place sinks in, so that only a low fold of cloth is left above the ground
def fall(t):
    """a trembling; the arms give way; the long body sinks beside him, never on him; head and hands turn to mist; the coat comes loose from his back, slides off and lies there flat and empty; he staggers a step, lifts his shoulders, and looks round at it"""
    import poses
    B=parts(pose(walk(0))); P0=quiet(poses.path,LIE,N,SEG); P0[:,2]=FLAT; E=rz(-10)@rx(88); sh=0 if t>.8 else .10*math.sin(t*41)*math.sin(math.pi*t/.8); P=[]
    for i in range(N+1):
        o=.03*(N-i); h=float(keys(t,[(.45+o,0),(1.50+o,1)])); z=float(keys(t,[(.70+o,0),(1.95+.04*(N-i),.93,'in'),(3.6,1)]))
        if i<3: a=float(keys(t,[(LOOSE+.10*i,0),(LOOSE+.75+.06*i,1,'in')])); q0=B[0][i]*(1-ease((t-.6)/1.1))+np.array([(0,.42,3.5),(.10,1.35,2.75),(.95,2.35,1.5)][i])*ease((t-.6)/1.1); q=lerpv(q0,P0[i],a); q[1]+=.5*math.sin(math.pi*a)
        else: q=np.array((*lerpv(B[0][i],P0[i],h)[:2],B[0][i][2]*(1-z)+P0[i][2]*z)); q[0]+=1.0*math.sin(math.pi*h)*(i/N)
        P.append(q+np.array((sh*(i/N),0,0)))
    step=float(keys(t,[(LOOSE+.05,0),(LOOSE+.60,1)])); at=np.array((0,-1.15*step)); P=off(P,(0,0)) if t<LOOSE+.3 else P
    w=float(keys(t,[(.55,0),(1.95,1,'in')])); R=slerp(B[1],E,w); nk=slerp(B[2],rx(-4),w); hd=slerp(B[3],rx(-4),w); P=np.array(P); H={}
    for nm,k in(('R',1),('L',-1)):
        s=P[N]+R@np.array((1.36*K*k,0,1.7*K)); by=s+R@np.array((.7*k,.0,-4.6)); by[2]=lerpv(max(.45,by[2]),-.24,w); g=B[4][nm]+np.array((1.8*w,0,0)); H[nm]=lerpv(g,by,float(keys(t,[(.95,0),(2.0,1)])))
    a=float(keys(t,[(.6,0),(1.35,1)])); C={k:v*(1-a) for k,v in walk(0)['carrier'].items()}; jolt=0 if t<1.35 else math.exp(-(t-1.35)*3.2)*math.sin((t-1.35)*8); mv=math.sin(math.pi*step)
    breath=float(keys(t,[(2.6,0),(3.1,1),(3.7,.15)])); look=float(keys(t,[(3.3,0),(4.7,1)]))
    C.update({'Hips':C['Hips']+5*jolt+7*mv,'LegR':C['LegR']+rx0(-34*mv),'ShinR':C['ShinR']+30*mv,'LegL':C['LegL']+16*mv,'ShinL':C['ShinL']+12*mv,'ArmR':C['ArmR']-20*mv-3*breath,'ArmL':C['ArmL']+16*mv-3*breath})
    foot=math.sin(math.pi*min(1,max(0,(t-3.7)/.75)))**2; C['LegR']+=-20*foot; C['ShinR']+=30*foot; C['Hips']=rz(24*look*LOOK)@rx(C['Hips']); C['Chest']=rx(C['Chest']+6*jolt-5*breath)@rz(26*look*LOOK); C['Head']=rx(C['Head']+8*jolt-6*breath+15*look)@rz(32*look*LOOK)
    F=between(P,R,nk,hd,H,dict(root=np.array(walk(0)['root'])*(1-a)+np.array((0,at[1],.0)),carrier=C))
    for nm in 'RL': # shoulders lifted with the breath
        for b in('Arm','Fore','Hand'): F[b+nm]=(F[b+nm][0]+np.array((0,0,.16*breath)),F[b+nm][1])
    return F
rx0=float; LOOK=1.      # which way his head turns: to the side where the coat lies
# ---------------------------------------------------------------- at rest, face to face
IDLE=8.
def idle(t,stoop=.75):
    import io,contextlib,poses
    with contextlib.redirect_stdout(io.StringIO()): G=poses.rest(stoop)
    w=2*math.pi*t/IDLE; br=math.sin(2*w); nod=float(keys(t,[(2.2,0),(3.4,1),(5.2,1),(6.8,0)])); F={k:(np.array(a,float),np.array(b,float)) for k,(a,b) in G.items()}
    C={'Chest':.8*br,'Head':7*nod+1.0*math.sin(2*w-.6),'ArmR':-1.5+1.2*math.sin(w),'ArmL':1.5-1.2*math.sin(w+.7)}; B=pose(dict(root=(0,0,0),carrier=C,spine=[0]*N,hands={'R':(0,0,-50),'L':(0,0,-50)})); F.update({k:B[k] for k in B if not k.startswith('Her')})
    up=np.array((0,.03*br,.07*br))
    for k in('HerChest','HerNeck','HerHead','HerArmR','HerArmL','HerForeR','HerForeL'): F[k]=(F[k][0]+up*(1 if 'Fore' not in k else .5),F[k][1])
    n,R=F['HerNeck']; h,Rh=F['HerHead']; T=ry(9*nod)@rx(5*nod); F['HerHead']=(n+T@(h-n),T@rz(-6*nod)@Rh); F['HerNeck']=(n,T@R); F['_len']={'R':5,'L':5}; return F
def frames(nm,t):
    f=MOVES[nm][0](t); return pose(f) if 'spine' in f else f
MOVES={'idle':(idle,IDLE),'rise':(rise,RISE),'walk':(walk,CYC),'attack':(attack,END),'fall':(fall,FALL)}
if __name__=='__main__':
    for nm,(_,T) in MOVES.items():
        mx=[0,0]; mn=[99,99]; low=9; lo_sp=9; feet=[]; v=0; pr=None
        for i in range(int(T*60)+1):
            F=frames(nm,i/60); l=F['_len']; mx=[max(a,l[k]) for a,k in zip(mx,'RL')]; mn=[min(a,l[k]) for a,k in zip(mn,'RL')]; low=min(low,F['HerHead'][0][2]); lo_sp=min(lo_sp,min(F[f'Her{j}'][0][2] for j in range(1,9)),F['HerChest'][0][2]); fz=min((F['Foot'+k][0]+F['Foot'+k][1]@np.array((0,y,-.3)))[2] for k in 'RL' for y in(-.5,.5)); feet.append(fz)
            q=np.array([F[b][0] for b in sorted(F) if b!='_len']); 
            if pr is not None: v=max(v,np.abs(q-pr).max()*60)
            if pr is not None and np.abs(q-pr).max()*60>v-1e-9: vt=(round(i/60,2),[b for b in sorted(F) if b!='_len'][np.abs(q-pr).max(1).argmax()])
            pr=q
        print(nm,'arm',ARM,'max',np.round(mx,2),'min',np.round(mn,2),'head low',round(low,2),'body low',round(lo_sp,2),'feet',round(min(feet),2),round(max(feet),2),'speed',round(v,1),vt)
    print('walks',round(SPEED,2),'studs a second'); 
    for t in(0,.8,1.04,1.12,1.2,2): print(t,np.round(shoulder(attack(t),'R'),1),np.round(attack(t)['hands']['R'],1),round(pose(attack(t))['_len']['R'],1))

# ---------------------------------------------------------------- the invisible hitbox of the blow: the sleeve you see, from its middle to the hand
HALF=.36*K; PART=(.15,.40,.60,.80,1.0); ON=(1.12,1.25)   # half width, share of the arm, seconds in which it can hit
def pieces(t):
    F=frames('attack',t); s=F['HerArmR'][0]; c=F['HerForeR'][0]; e=tip(F,'R'); return [c+(e-c)*q for q in PART]   # forearm and hand, wherever the elbow is
def gap(p,x,y):   # distance from a point to a standing person: head, chest, legs as the game has them
    a=np.array((x,y,.8)); b=np.array((x,y,4.4)); u=np.clip((p-a)@(b-a)/((b-a)@(b-a)),0,1); return np.linalg.norm(p-(a+(b-a)*u))-.75
def struck(x,y):
    for i in range(int(ON[0]*480),int(ON[1]*480)+1):
        P=pieces(i/480)
        for a,b in zip(P,P[1:]):
            for u in(0,.25,.5,.75,1):
                if gap(a+(b-a)*u,x,y)<HALF+.2: return i/480
    return None
def export():
    """thirty pictures a second, every bone as place and turn (quaternion) against its rest in the model's own space"""
    import bpy; from mathutils import Matrix
    for nm,(_,T) in MOVES.items():
        n=round(T*30); K_=[]
        for i in range(n+1):
            F=frames(nm,min(T,i/30)); row={}
            for b,(a,R) in F.items() if False else [(k,v) for k,v in F.items() if k!='_len']: q=Matrix(np.asarray(R).tolist()).to_quaternion(); row[b]=[round(float(x),4) for x in (*a,q.w,q.x,q.y,q.z)]
            K_.append(row)
        d=dict(name=nm,length=T,fps=30,loop=nm in('idle','walk'),unit='studs',up='z',forward='-y',keys=K_)
        if nm=='walk': d['speed']=round(SPEED,3)
        if nm=='fall': d['events']=dict(headAndHandsToMist=list(GONE),coatLoose=LOOSE,coatFades=[4.6,5.6])
        if nm=='attack': d['hit']=dict(warn=[0,WARN],on=list(ON),lands=HIT,stuck=[HIT,STUCK],half=HALF,share=list(PART),limb=['HerForeR','HerHandR'])
        json.dump(d,open(f'{HERE}/out/back4_{nm}.json','w'),separators=(',',':'))
if __name__=='__main__' and len(sys.argv)>1:
    export(); print('who is struck (across: -5..5 beside, down: studs ahead)')
    for y in range(1,17): print('%3d '%y,''.join('X' if struck(x,-y) else '.' for x in range(-6,7)))
    def clear(nm):
        """smallest gap between the cloth and him (head, chest, legs), leaving out the place where it grows from him"""
        w=(9,0)
        for i in range(int(MOVES[nm][1]*30)):
            F=frames(nm,i/30); Q=nodes(F); o=F['Hips'][0]-np.array((0,0,2.7))
            for j in range(3,N):
                for u in(0,.5): q=Q[j]*(1-u)+Q[j+1]*u; b=wide(j+u); z=min(max(q[2],.6),5.3); g=max(np.linalg.norm(q[:2]-o[:2])-1.05-b if q[2]-b*.8<5.6 else 9,0) if q[2]>=-.0 else 9; w=min(w,(round(float(np.linalg.norm(q[:2]-o[:2])-1.05-b),2),round(i/30,2),j)) if q[2]-b*.8<5.6 and q[2]>.1 else w
        return w
    print({m:clear(m) for m in('rise','walk','attack','fall')})
    print('hand, studs in each thirtieth:',[round(float(np.linalg.norm(tip(frames('attack',(i+1)/30),'R')-tip(frames('attack',i/30),'R'))),1) for i in range(22,38)])
