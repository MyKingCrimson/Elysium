"""Every stage of all four: the earlier stages (1 to 3) of her corrupted people, and being struck for all of them. Stage 4 comes from motion.py and motion2.py.
frames(Kind, stage, clip, t) -> {bone: (place, turn)}; CLIPS[Kind, stage] = {clip: seconds}; SPEED, HITS (when and with what it strikes).
Known 1 to 3, Seen 1 to 3 and Held 3 move like their last stage, fitted to their own skeleton; the others are made here. python3 motion3.py : checks"""
import json, math, sys, pathlib, numpy as np; HERE=pathlib.Path(__file__).resolve().parent
import motion as B, motion2 as M
from motion import rx,ry,rz,ease,keys,unit
RIGS=json.load(open(HERE/'rigs.json'))
RIG={k:[(n,p,np.array(h),np.array(t)) for n,p,h,t in d.get('m1',list(d.values())[0])] for k,d in RIGS.items()}
REST={k:{n:h for n,_,h,_ in r} for k,r in RIG.items()}; TAIL={k:{n:t for n,_,_,t in r} for k,r in RIG.items()}; I3=np.eye(3)
num=M.num; smooth=M.smooth
def jolt(t,f=7,d=4.5): return math.exp(-d*t)*math.sin(f*t) if t>0 else 0.
# --------------------------------------------------------------- being struck, stage 4: thrown back at once, it takes its time to come back
HT=1.0
def blow(t): return num(t,[(0,0),(.08,1),(.30,.55),(HT,0)]),num(t,[(0,0),(.16,1),(.42,.5),(HT,0)])   # the body, and what hangs on it a little later
def known_hit(t):
    a,b=blow(t); q=num(t,[(.04,0),(.26,1),(.5,.8),(HT,0)])       # the coats draw together by themselves
    return M.known(root=(0,.5*a,0),tilt=-5*a,side=3*a,hips=-3*a,chest=-1-9*b,twist=6*a,shut=(.34*q,.42*q,.5*q),hem=(-8*b,-5*b),tail=-7*b,head=14*a-9*b,look=8*b,arms=(M.HANG(1,-1.1*b,.35*a),M.HANG(-1,-.7*b,.35*a)),seed=3*b)
def held_hit(t):
    a,b=blow(t); return M.held(root=(.5*a,.9*a,-.28-.5*b),hips=ry(-2*a)@rx(-4*a),chest=ry(3*b)@rx(-9*b),top=rx(2.5+9*a-12*b)@ry(4*b),hands=(M.HL(1,1.0*b,.9*a,.5*b),M.HL(-1,.7*b,.7*a,.5*b)))
def seen_hit(t):
    a,b=blow(t); S=M.sbase(.95-.5*a); E={}
    for i in M.OUT: o=np.array(M.s_idle_end(i)); E[i]=o+np.array((0,1.4*b,1.3*a-.5*b))
    for k,R in(('hips',rx(-4*a)),('chest',rx(-13*b)@rz(7*a)),('head',rx(15*a-12*b)),('armR',rx(22*b)),('armL',rx(18*b))): S[k]=S[k]@R
    return M.seen(root=(0,.8*a,-.05-.2*b),skirt=(6*b,-3*b,1,1),look=6-16*a,ends=E,**S)
def back_stand(t):
    w=2*math.pi*t/6; p=B.walk(0.); b=math.sin(w); p['spine']=[x+.5*b for x in p['spine']]; p['root']=np.array(p['root'])+np.array((0,0,.05*b)); p['head']=p['head']@rx(3*math.sin(w-.8))@rz(4*math.sin(w*1)); p['neck']=p['neck']@rx(2*math.sin(w-.5)); p['carrier']=dict(p['carrier']); p['carrier']['Head']+=4*math.sin(w-1); return p
def back_hit(t):
    a,b=blow(t); p=B.walk(0.); p['spine']=[x+d*b for x,d in zip(p['spine'],(4,4,3,2,0,-3,-4,-3))]; p['side']=[x+1.2*a for x in p['side']]; p['neck']=p['neck']@rx(20*a-12*b); p['head']=p['head']@rx(12*a)@rz(14*b); p['swing']=8*jolt(t,5,2)*(1-ease(t/HT)); p['root']=np.array(p['root'])+np.array((0,.45*b,-.10*b)); return p
# --------------------------------------------------------------- the last stage's movement on a smaller skeleton
RATIO={('Known',1):.38,('Known',2):.501,('Known',3):.699,('Seen',1):.393,('Seen',2):.526,('Seen',3):.716,('Held',3):.549}
GAP={1:(.02,.0),2:(.08,.56),3:(.93,1.)}      # how far its coats and its two half faces stand open, against the last stage
def fit(K,s,F4):
    k4,k=f'{K}_4',f'{K}_{s}'; r=RATIO[K,s]; F={}
    for n,p,h,_ in RIG[k]:
        if n not in F4:
            P,R=F[p]; F[n]=(P+R@(h-REST[k][p]),R); continue
        if p is None: F[n]=(F4[n][0]*r,F4[n][1]); continue
        q4,Q4=F4[p]; a,A=F4[n]; d=Q4.T@(a-q4)-(REST[k4][n]-REST[k4][p])
        if K=='Known': d=d*(GAP[s][1] if 'Head' in n else GAP[s][0] if 'Flap' in n else 1.)
        P,R=F[p]; F[n]=(P+R@(h-REST[k][p]+d*r),R@(Q4.T@A))
    return F
def leg(F,k,nm,foot,pitch=0.):
    """a leg with a knee: the ankle goes to `foot` (the spot its sole stands on)"""
    M.limb(F,RIG[k],['Leg'+nm,'Shin'+nm],np.array(foot)+np.array((0,0,TAIL[k]['Shin'+nm][2])),(0,-1,0)); F['_over']={}
    a,R=F['Shin'+nm]; h=REST[k]; F['Foot'+nm]=(a+R@(h['Foot'+nm]-h['Shin'+nm]),rx(pitch))
STANCE=.6
def step(ph,length,lift):
    """(studs ahead (-), studs up, pitch) of a foot; planted for the first part"""
    ph%=1
    if ph<STANCE: u=ph/STANCE; return length*(u-.5),0.,0.
    u=(ph-STANCE)/(1-STANCE); return length*(.5-ease(u)),lift*math.sin(math.pi*u)**1.1,28*math.sin(math.pi*u)*(1-u)-14*math.sin(math.pi*u)*u
FT={1:.5,2:.6,3:.80}; WALKS={('Known',1):4.0,('Known',2):4.4,('Known',3):3.2,('Seen',1):4.0,('Seen',2):4.0,('Seen',3):3.0}
PACE={1:.74,2:.82,3:.92}       # the smaller, the quicker
T4={'Known':{'Idle':M.KI,'Walk':M.KC,'Strike':M.KE,'Hit':HT,'Die':M.KF},'Seen':{'Idle':M.SI,'Walk':M.SW,'Strike':M.SE,'Hit':HT,'Die':M.SF},'Held':{'Idle':M.HI,'Walk':M.HC,'Strike':M.HE,'Hit':HT,'Die':M.HF},'Back':{'Idle':6.,'Rest':B.IDLE,'Rise':B.RISE,'Walk':B.CYC,'Strike':B.END,'Hit':HT,'Die':B.FALL}}
OF={'Idle':'idle','Walk':'walk','Strike':'attack','Die':'fall'}
def last(K,c,t):
    if K=='Back': F=B.frames({'Rest':'idle','Rise':'rise'}.get(c,OF.get(c)),t) if c not in('Idle','Hit') else B.pose(back_stand(t) if c=='Idle' else back_hit(t)); F=dict(F); F.pop('_len',0); return F
    F=dict({'Known':known_hit,'Held':held_hit,'Seen':seen_hit}[K](t) if c=='Hit' else M.frames(K.lower(),OF[c],t)); F.pop('_over',0); return F
ENDS={('Known',1):(2.9,),('Known',2):(2.9,),('Known',3):(4.1,)}        # how much of the last stage's fall there is to fall: as many coats as it has
def fitted(K,s,c,t):
    k=f'{K}_{s}'; T=CLIPS[K,s][c]; t4=t*T4[K][c]/T if not(K=='Known' and c=='Die') else t/PACE[s]; F=fit(K,s,last(K,c,t4)); r=RATIO[K,s]
    if K=='Seen' and c!='Walk' or K=='Seen' and s==3: strands(F,k,last(K,c,t4),r)
    elif K=='Seen' and s==2: strands(F,k,last(K,c,t4),r)
    if K=='Held':
        F4=last(K,c,t4)
        for nm in 'RL': M.limb(F,RIG[k],['Leg'+nm,'Shin'+nm],M.tip(F4,M.HR,'Shin'+nm)*np.array((r,r,1)),(0,-1,0))
        F.pop('_over',0)
    if K=='Known' and s<3 and c=='Die': # it does not sink into its own knees
        z=-.8*F['Root'][0][2]
        for n in F: F[n]=(F[n][0]+np.array((0,0,z)),F[n][1])
    if K=='Known' and s<3 and c=='Die': # both arms folded before the chest, never lower
        v=ease(t/.8)
        for nm in 'RL':
            o=F['Arm'+nm][0]; X=rx(-16*v)
            for n in('Arm','Fore','Hand'): F[n+nm]=(o+X@(F[n+nm][0]-o),X@F[n+nm][1])
    if 'LegR' in REST[k] and K in('Known','Seen'):
        L=WALKS[K,s]*STANCE*T; sc=REST[k]['Hips'][2]/2.7; z={'R':(0,0,0),'L':(0,0,0)}
        if c=='Walk': z={'R':step(t/T+.5*STANCE,L,.55*sc),'L':step(t/T+.5+.5*STANCE,L,.55*sc)}
        if c=='Strike': # one step into the blow, and back again
            u=num(t4,[(M.KWARN-.10,0),(M.KHIT-.04,1),(M.KOPEN+.2,1),(M.KBACK,0)]) if K=='Known' else num(t4,[(M.SWARN-.1,0),(M.SHIT-.02,1),(M.SLET+.2,1),(M.SE-.3,0)]); v=math.sin(math.pi*u); z={'R':(-1.5*sc*u,.5*sc*v,0),'L':(.5*sc*u,0,8*u)}
        if c=='Hit': a,_=blow(t); z={'R':(.5*sc*a,.1*a,0),'L':(0,0,0)}
        for nm in 'RL':
            y,up,pt=z[nm]
            if K=='Known': h=F['Leg'+nm][0]; leg(F,k,nm,(REST[k]['Leg'+nm][0]*1.05,y,up),pt); F.pop('_over',0)
            else: # one stretch, under the skirt
                P,R=F['Hips']; a=P+R@(REST[k]['Leg'+nm]-REST[k]['Hips']); d=np.array((REST[k]['Leg'+nm][0],y,up+TAIL[k]['Leg'+nm][2]))-a; F['Leg'+nm]=(a,B.turn(np.array((0,0,-1.)),unit(d)))
    return F
def strands(F,k,F4,r):
    for i in range(1,7):
        n=[f'Pull{i}_{j}' for j in(1,2,3)]
        if n[0] not in REST[k]: continue
        l4=M.PLEN[i]; l=sum(np.linalg.norm(TAIL[k][m]-REST[k][m]) for m in n); q=l/l4; root4=F4[n[0]][0]; P,Rp=F['Chest']; p=P+Rp@(REST[k][n[0]]-REST[k]['Chest']+M.TUCK.get(i,0)*r)
        for m in n: Q=F4[m][1]; u=Q@unit(M.TS_[m]-M.HS[m]); r0=unit(TAIL[k][m]-REST[k][m]); Q2=B.turn(Rp@r0,u)@Rp; F[m]=(p,Q2); p=p+Q2@(TAIL[k][m]-REST[k][m]); Rp=Q2
# --------------------------------------------------------------- SEEN 1: still a person; it takes hold of you with both hands so that you look at it
S1E,S1=2.5,(.86,1.0,1.42); HITAT={2:1.12}
def seen1_strike(t,s=1):
    k=f'Seen_{s}'; q_=REST[k]['Hips'][2]/2.7; t0=t; t=t*S1E/CLIPS['Seen',s]['Strike']; w=num(t,[(0,0),(.55,1),(.80,1.05),(S1[1]-.03,0)]); d=num(t,[(.80,0),(S1[1],1),(S1[1]+.12,1.08),(S1[2]+.3,1),(S1E-.1,0)]); l=num(t,[(.84,0),(S1[1]+.06,1),(S1[2]+.35,1),(S1E,0)]); p=math.sin(t*9)*.6*(S1[1]+.15<t<S1[2]+.3)
    F=M.fk(RIG[k],{'Hips':rx(-4*w+10*d),'Chest':rx(-9*w+20*l+p),'Head':rx(-8*w-20*l),'ArmR':rx(38*w-92*d)@ry(-16*w+9*d),'ArmL':rx(38*w-92*d)@ry(16*w-9*d),'ForeR':rx(-75*w-8*d),'ForeL':rx(-75*w-8*d),'SkirtB':rx(8*l),'SkirtF':rx(-4*d),'DarkHead':rx(-8*w-20*l)},{'Hips':np.array((0,.25*w-1.25*d,-.05*w-.18*d))*q_})
    if s==2: strands(F,k,last('Seen','Strike',t0*M.SHIT/HITAT[2]),1)
    for nm,y,z in(('R',-1.9*d*q_,.35*math.sin(math.pi*min(1,max(0,d)))*(t<1.2)),('L',-.3*d*q_,0)):
        P,R=F['Hips']; a=P+R@(REST[k]['Leg'+nm]-REST[k]['Hips']); F['Leg'+nm]=(a,B.turn(np.array((0,0,-1.)),unit(np.array((REST[k]['Leg'+nm][0],y,z+TAIL[k]['Leg'+nm][2]))-a)))
    return F
# --------------------------------------------------------------- BACK 1 to 3: somebody carries a loss that grows on their back
BT={1:(1.0,4.4),2:(1.1,4.0),3:(1.3,3.6)}; BE={1:2.5,2:2.8,3:3.1}; BH={1:(.84,.98,1.45),2:(.92,1.06,1.65),3:(.98,1.12,1.85)}     # starts down, lands, lets go
POSE={1:{'Chest':6,'Head':10},2:{'Chest':5,'Head':16,'Her1':-20,'Her2':6,'HerChest':8,'HerHead':16,'HerArmR':-14,'HerArmL':-22},3:{'Chest':8,'Head':24,'Her1':-36,'Her2':6,'Her3':12,'Her4':14,'Her5':14,'HerChest':14,'HerNeck':-10,'HerHead':14,'HerArmR':-48,'HerArmL':-40,'HerForeR':-14,'HerForeL':-20,'ArmR':-8,'ArmL':-8}}
def back(s,add={},root=(0,0,0),feet=None,turns={}):
    k=f'Back_{s}'; A=dict(POSE[s]); rot={}
    for n,v in add.items(): A[n]=A.get(n,0)+v
    for n in set(A)|set(turns): rot[n]=turns.get(n,I3)@rx(A.get(n,0))
    F=M.fk(RIG[k],{n:R for n,R in rot.items() if n in REST[k]},{'Hips':root}); feet=feet or {'R':(0,0,0),'L':(0,0,0)}
    for nm in 'RL': y,z,p=feet[nm]; leg(F,k,nm,(REST[k]['Leg'+nm][0]*1.08,y,z),p)
    F.pop('_over',0); return F
TW={2:12,3:19}
def back_low(s,c,t):
    T=CLIPS['Back',s][c]; w=2*math.pi*t/T; sp=('Her1','Her2','Her3','Her4','Her5')
    if c=='Idle':
        b=math.sin(2*w); A={'Chest':1.2*b,'Head':4*math.sin(w-.5)-2*b,'ArmR':1.5*math.sin(w),'ArmL':-1.5*math.sin(w+.6),'HerChest':2*math.sin(w-.8),'HerHead':(5 if s>1 else 7)*math.sin(w-1.4),'HerArmR':4*math.sin(w-1.1),'HerArmL':4*math.sin(w-.7),'HerForeR':3*math.sin(w-1.6),'HerForeL':3*math.sin(w-1.2)}; A.update({n:.7*math.sin(w-.3*i) for i,n in enumerate(sp)})
        return back(s,A,(.06*math.sin(w),0,-.10+.03*b),turns={'HerHead':rz(10*math.sin(w-1)),'Head':rz(-7*math.sin(w)),'Chest':ry(1.5*math.sin(w))})
    if c=='Walk':
        L=BT[s][1]*STANCE*T; m=w; cc=math.cos(w); b2=math.cos(2*w); A={'Hips':4+2*s,'Chest':4+1.5*b2,'Head':-6+2*b2,'ArmR':24*cc*-1,'ArmL':24*cc,'ForeR':-16-8*cc,'ForeL':-16+8*cc,'HerChest':3*math.cos(2*w-.9),'HerHead':5*math.cos(2*w-1.5),'HerArmR':-5+9*math.sin(w-.6),'HerArmL':-5-9*math.sin(w-.6),'HerForeR':-4+6*math.sin(w-1.3),'HerForeL':-4-6*math.sin(w-1.3)}; A.update({n:1.2*math.cos(2*w-.5*i) for i,n in enumerate(sp)})
        return back(s,A,(.09*cc,0,-.20+.07*b2),{'R':step(t/T+.5*STANCE,L,.5),'L':step(t/T+.5+.5*STANCE,L,.5)},{'Chest':rz(-5*math.sin(w)*1)@ry(2*cc),'Hips':rz(5*math.sin(w)),'Her1':ry(-3*math.cos(w-.8)),'HerHead':rz(6*math.sin(w-1))})
    if c=='Hit':
        a,b=blow(t); A={'Hips':-5*a,'Chest':-13*b,'Head':12*a-14*b,'ArmR':20*b,'ArmL':14*b,'ForeR':-20*b,'ForeL':-16*b,'Her1':6*b,'HerChest':10*b,'HerHead':-16*a+10*b,'HerArmR':-24*b,'HerArmL':-18*b}
        return back(s,A,(0,.35*a,-.12-.1*b),{'R':(.45*a,.08*a,0),'L':(0,0,0)},{'Chest':rz(8*a)})
    if c=='Strike':
        D,H,G=BH[s]; E=T; up=num(t,[(0,0),(D-.34,1),(D-.06,1.04),(H-.03,0)]); dn=num(t,[(D-.04,0),(H,1),(H+.13,1.1),(H+.35,1),(G,1),(E-.05,0)]); lg=num(t,[(D,0),(H+.06,1),(H+.22,1.1),(G+.1,1),(E,0)]); u=num(t,[(D-.06,0),(H-.02,1),(G+.15,1),(E-.1,0)]); st={'R':(-1.5*u,.45*math.sin(math.pi*min(1,max(0,u)))*(t<1.4 or t>G+.15),0),'L':(.35*u,0,10*u)}; sh=.8*math.sin(t*8)*(H+.3<t<G)
        if s==1: # the arm is swung by what sits on their back
            A={'Hips':-4*up+10*dn,'Chest':-10*up+26*lg+sh,'Head':4*up-22*lg,'HerHead':-26*up+22*lg,'ArmL':20*up-10*dn,'ForeL':-20*up-25*dn,'ForeR':-95*up-6*dn}; return back(s,A,(0,.15*up-.95*dn,-.08-.34*dn),st,{'ArmR':rz(-16*dn)@rx(-165*up-78*dn)@ry(-10*up),'Chest':rz(20*up-16*lg)})
        q=1. if s==3 else .9; A={'Hips':-5*up+12*dn,'Chest':-8*up+(20 if s==2 else 10)*lg+sh,'Head':8*up-4*lg,'ArmR':12*up-26*lg,'ArmL':12*up-26*lg,'ForeR':-20*lg,'ForeL':-20*lg,'Her1':10*up-(6 if s==2 else 0)*lg,'HerChest':-12*up+(26 if s==2 else 20)*lg,'HerNeck':-4*lg,'HerHead':-10*up-26*lg,'HerForeR':-80*up-4*dn,'HerForeL':-74*up-4*dn}; tg=-92 if s==2 else -78; b0=POSE[s]['HerArmR']; b1=POSE[s]['HerArmL']
        A.update({n:(-2*up+(6 if s==3 else 0)*lg) for n in sp[1:]}); A['HerArmR']=(-165-b0)*up*q+(tg-b0)*dn; A['HerArmL']=(-158-b1)*up*q+(tg-4-b1)*dn
        return back(s,A,(0,.2*up-1.0*dn,-.12-.38*dn),st,{'HerArmR':rz(-TW[s]*dn)@ry(-6*up),'HerArmL':rz(TW[s]*dn)@ry(6*up)})
    # fall: what they carry lets go of them; they stand up, breathe, look round for it
    a=num(t,[(.15,0),(.9,1)]); g=num(t,[(.5,0),(1.5,1)]); u=num(t,[(1.3,0),(2.2,1)]); br=math.sin(math.pi*min(1,max(0,(t-1.9)/1.3))); lk=num(t,[(2.5,0),(3.5,1)]); j=jolt(t-.2,9,3); P=POSE[s]
    lean=sum(v for n,v in P.items() if n in('Chest','Her1','Her2','Her3','Her4','Her5','HerChest')); A={'Hips':3*j,'Chest':8*a*(1-u)-P['Chest']*u-4*br+3*j,'Head':10*a*(1-u)-P['Head']*u-5*br+12*lk,'HerChest':5*g,'HerNeck':6*g,'HerHead':(14 if s>1 else -24)*g}
    for q in 'RL': A['HerArm'+q]=-(P.get('HerArm'+q,0)+lean+5)*g+5*j; A['HerFore'+q]=-P.get('HerFore'+q,0)*g
    A.update({n:1.5*g for n in sp[1:]})      # nothing holds them up any more: arms straight down, and they sink behind the back they hung on
    F=back(s,A,(0,-.25*a,-.10-.16*a*(1-u)+.10*u),{'R':(-.45*a,.18*math.sin(math.pi*a),0),'L':(0,0,0)},{'Chest':rz(20*lk),'Head':rz(30*lk),'Hips':rz(8*lk)}); dn=ease((t-.7)/1.6)
    for n in F:
        if n.startswith('Her'): F[n]=(F[n][0]+np.array((0,.35*dn,-(1.0+.3*s)*dn)),F[n][1])
    return F
# --------------------------------------------------------------- HELD 1 and 2: two, then five, who do not let go of each other
H1E,H1=2.6,(.84,1.0,1.55); H2E,H2=2.9,(.92,1.08,1.7)
def held1(c,t):
    k='Held_1'; T=CLIPS['Held',1][c]; w=2*math.pi*t/T; rot={}; loc={}; ft={'RA':(0,0),'LA':(0,0),'RB':(0,0),'LB':(0,0)}; r=np.zeros(3)
    if c=='Idle':
        b=math.sin(2*w); rk=math.sin(w); rot={'BodyA':ry(2.2*rk)@rx(1.2*b),'BodyB':ry(2.2*rk)@rx(-1.*b),'HeadA':ry(3*math.sin(w-.6))@rx(3*b),'HeadB':ry(3*math.sin(w-.6))@rx(-2*b),'ArmA':rx(3*rk),'ArmB':rx(-3*rk)}; r=np.array((.10*rk,0,-.03))
    elif c=='Walk':
        L=WALK_H[1]*STANCE*T; cc=math.cos(w); b2=math.cos(2*w); rot={'BodyA':rx(7+2*b2)@ry(3*cc),'BodyB':rx(7+2*math.cos(2*w-.7))@ry(3*cc),'HeadA':rx(-5+3*math.cos(2*w-1)),'HeadB':rx(-5+3*math.cos(2*w-1.7)),'ArmA':rx(-4+6*math.sin(w)),'ArmB':rx(-4-6*math.sin(w))}; r=np.array((.14*cc,0,-.16+.06*b2))
        for n,o in(('RA',0),('LA',.5),('RB',.5),('LB',0)): y,z,_=step(t/T+o+.5*STANCE,L,.5); ft[n]=(y,z)
    elif c=='Hit': a,b=blow(t); rot={'BodyA':rx(-10*b)@rz(6*a),'BodyB':rx(-14*a)@rz(6*a),'HeadA':rx(10*a-10*b),'HeadB':rx(14*a-12*b),'ArmA':rx(-14*b),'ArmB':rx(-20*b)}; r=np.array((0,.35*a,-.08*b)); ft['LB']=(.4*a,.08*a)
    elif c=='Strike':
        D,H,G=H1; up=num(t,[(0,0),(D-.30,1),(D,1.04),(H,0)]); dn=num(t,[(D-.02,0),(H,1),(H+.12,1.1),(H+.4,1),(G,1),(T-.05,0)]); u=num(t,[(D-.06,0),(H-.02,1),(G+.1,1),(T-.1,0)]); r=np.array((0,.15*up-1.1*dn,-.05-.2*dn)); rot={'BodyA':ry(9*up-5*dn)@rx(-7*up+17*dn),'BodyB':ry(-9*up+5*dn)@rx(-7*up+17*dn),'HeadA':rx(-6*up+5*dn)@ry(8*dn),'HeadB':rx(-6*up+5*dn)@ry(-8*dn),'ArmA':rz(-30*up+44*dn)@rx(-20*up-72*dn)@ry(55*up),'ArmB':rz(30*up-44*dn)@rx(-20*up-72*dn)@ry(-55*up)}; v=.4*math.sin(math.pi*min(1,max(0,u))); ft={'RA':(-1.5*u,v),'LA':(.1*u,0),'RB':(.1*u,0),'LB':(-1.5*u,v)}
    else:
        a=num(t,[(.2,0),(1.3,1)]); on=ease((t-1)/.8); rk=on*math.sin((t-1)*2.4); rot={'BodyA':ry(3*a+3*rk)@rx(4*a),'BodyB':ry(-3*a+3*rk)@rx(4*a),'HeadA':rx(12*a)@ry(6*a+3*rk),'HeadB':rx(12*a)@ry(-6*a+3*rk),'ArmA':rx(-16*a),'ArmB':rx(-16*a)}; r=np.array((.12*rk,0,-.05*a))
    F=M.fk(RIG[k],rot,{n:r for n in REST[k] if n in('BodyA','BodyB','LegRA','LegLA','LegRB','LegLB')})
    for n,(y,z) in ft.items(): a=F['Leg'+n][0]; x=REST[k]['Leg'+n][0]; F['Leg'+n]=(a,B.turn(np.array((0,0,-1.)),unit(np.array((x,y,z+.2))-a)))
    return F
WHERE=json.load(open(HERE/'held2_where.json'))
def held2(c,t):
    """each of the five turns about the spot they stand on"""
    k='Held_2'; T=CLIPS['Held',2][c]; w=2*math.pi*t/T; F={'Root':(np.zeros(3),I3),**{f'P{i}':(REST[k][f'P{i}'],I3) for i in(2,4)}}
    for i in(0,2,4):
        g=np.array((*WHERE[i],0.)); o=unit(g); ph=i*2.4; G=np.zeros(3); R=I3; ax=np.array((-o[1],o[0],0)); tilt=lambda d: B.turn(np.array((0,0,1.)),unit(np.array((0,0,1.))+o*math.tan(math.radians(d))))      # leans outwards
        if c=='Idle': R=ry(1.6*math.sin(w))@tilt(1.4*math.sin(2*w-i*.5)-1); G=np.array((0,0,.03*math.sin(2*w-i)))
        elif c=='Walk': q=w+ph; R=ry(3.2*math.cos(q))@rx(6+2*math.cos(2*q)); G=np.array((0,-.16*math.sin(q),.22*max(0,math.sin(q))))      # small steps, each in their own time
        elif c=='Hit': a,b=blow(max(0,t-.02*i)); R=rx(-11*a)@tilt(5*b); G=np.array((0,.4*a,0))
        elif c=='Strike': D,H,L_=H2; s=.02*(i%3); up=num(t,[(0,0),(D-.30,1),(D+s,1.04),(H,0)]); dn=num(t,[(D-.02+s,0),(H,1),(H+.14,1.1),(H+.45,1),(L_,1),(T-.05,0)]); R=rx(-8*up+30*dn)@tilt(12*up-5*dn); G=np.array((0,.3*up-1.9*dn,.35*math.sin(math.pi*min(1,max(0,dn)))*(t<H)))+o*(.5*up-.15*dn)
        else: a=num(t,[(.2,0),(1.4,1)]); on=ease((t-1)/.8); R=ry(3*on*math.sin((t-1)*2.3))@tilt(-5*a+1.2*on*math.sin((t-1)*4.6)); G=-o*.12*a
        a=REST[k][f'P{i+1}']; F[f'P{i+1}']=(g+G+R@(a-g),R)
    return F
WALK_H={1:4.0,2:3.2}
# --------------------------------------------------------------- lengths, speeds, what strikes and when
CLIPS={}; SPEED={}; HITS={}; FADES={}
for K in T4:
    for s in(1,2,3,4):
        C=dict(T4[K]); 
        if s<4:
            C={c:round(C[c]*PACE[s],2) for c in('Idle','Strike','Hit','Die')}|{'Walk':round(C['Walk']*FT[s],2)}; C['Idle']=round(T4[K]['Idle']*.9,2)
            if K=='Known': C['Die']=round(ENDS[K,s][0]*PACE[s],2)
        CLIPS[K,s]=C
for s in(1,2,3): CLIPS['Back',s]={'Idle':6.,'Walk':BT[s][0],'Strike':BE[s],'Hit':.8,'Die':4.2}
CLIPS['Seen',1]['Strike']=S1E; CLIPS['Seen',2]['Strike']=2.8; CLIPS['Held',3]['Walk']=1.6; CLIPS['Held',1]={'Idle':6.,'Walk':1.15,'Strike':H1E,'Hit':.8,'Die':4.4}; CLIPS['Held',2]={'Idle':6.,'Walk':1.3,'Strike':H2E,'Hit':.8,'Die':4.6}
SPEED={('Known',4):M.KSPEED,('Seen',4):M.SSPEED,('Held',4):M.HSPEED,('Back',4):B.SPEED,('Held',3):M.HSPEED*.549*2.6/1.6,('Held',1):4.0,('Held',2):3.2,**WALKS,**{('Back',s):BT[s][1] for s in BT}}
def frames(K,s,c,t):
    if s==4: return last(K,c,t)
    if K=='Back': return back_low(s,c,t)
    if K=='Held' and s<3: return (held1 if s==1 else held2)(c,t)
    if K=='Seen' and s<3 and c=='Strike': return seen1_strike(t,s)
    return fitted(K,s,c,t)
def end(F,k,n): a,R=F[n]; return a+R@(TAIL[k][n]-REST[k][n])
def strikes(K,s,t):
    """[(from, to, radius)] of what strikes at t, in studs; () when it does not"""
    k=f'{K}_{s}'; lo,hi=HITS[K,s]
    if not lo-1e-6<=t<=hi+1e-6: return []
    M.BOXED=True; F=frames(K,s,'Strike',t); M.BOXED=False; f=PACE.get(s,1); e=lambda n: end(F,k,n)
    if K=='Known': r=RATIO.get((K,s),1); c,R=F['Chest']; return [(F['Fore'+q][0],e('Hand'+q),1.25*r) for q in 'RL']+[(c,c+R@np.array((0,0,3.6*r)),2.1*r)]
    if K=='Seen':
        A=[(F['Arm'+q][0],e('Hand'+q),.5) for q in 'RL'] if s<3 else []
        return A+[(F[f'Pull{i}_{j}'][0],e(f'Pull{i}_{j}'),.55) for i in range(1,7) for j in(1,2,3) if f'Pull{i}_{j}' in F and (s<4 or j>1)]
    if K=='Back':
        if s==4: P=B.pieces(t); return [(a,b,B.HALF) for a,b in zip(P,P[1:])]
        if s==1: return [(F['ArmR'][0],e('HandR'),.5)]
        return [(F['HerArm'+q][0],e('HerHand'+q),.45 if s==2 else .6) for q in 'RL']
    if s==1: return [(F['Arm'+q][0],e('Arm'+q),.55) for q in 'AB']+[(F['Body'+q][0],e('Body'+q),.9) for q in 'AB']
    if s==2: return [(F[f'P{i}'][0]+F[f'P{i}'][1]@np.array((*WHERE[i-1],0.)),F[f'P{i}'][0]+F[f'P{i}'][1]@np.array((*WHERE[i-1],2.9)),1.0) for i in(1,3,5)]
    r=1 if s==4 else .549; g=1 if s==4 else f; S=[]
    for q in ('R' if t<=1.33*g+1e-6 else '')+('L' if t>=1.36*g-1e-6 else ''): a=F['Fore'+q][0]; S+=[(a*.5+F['Arm'+q][0]*.5,a,1.2*r),(a,e('Fore'+q),1.3*r)]
    return S
for s in(1,2,3,4):
    f=PACE.get(s,1); HITS['Known',s]=(M.KON[0]*f,M.KON[1]*f); HITS['Seen',s]=(M.SON[0]*f,M.SON[1]*f); HITS['Held',s]=(M.HON[0]*f,M.HON[1]*f); HITS['Back',s]=B.ON if s==4 else (BH[s][1]-.06,BH[s][1]+.06)
HITS['Seen',1]=(S1[1]-.06,S1[1]+.06); HITS['Seen',2]=(1.06,1.18); HITS['Held',1]=(H1[1]-.06,H1[1]+.06); HITS['Held',2]=(H2[1]-.06,H2[1]+.06)
# when its parts go, in the clip Die: [from, to] seconds, by the name of the part ('' = all that has no name of its own); two: they come first, then go
def fades(K,s):
    T=CLIPS[K,s]['Die']; f=T/T4[K]['Die'] if s<4 else 1.; g=lambda a,b: [round(a*f,2),round(b*f,2)]
    if K=='Known': return {'':[round(T-.9,2),T]} if s<3 else {'':[1.98,2.53],'B':[round(T-.8,2),T]} if s==3 else {'':list(M.KGONE[0]),'B':list(M.KGONE[1]),'C':list(M.KGONE[2]),'Child':[.90,.92]}
    if K=='Seen': return {'':g(4.7,6.7),'Strands':g(3.3,4.6)}
    if K=='Back': return {'':[5.0,5.6],'Lost':list(B.GONE),'Coat':[4.6,5.6]} if s==4 else {'':[3.4,4.2],'Lost':[.9,1.5],'Coat':[1.2,2.2]}
    return {'':[2.8,4.4]} if s<3 else {'Edge':g(3.0,3.9),'':g(3.5,4.5)} if s==3 else {'Edge':[3.0,3.9],'':[3.5,4.5],'Two':[5.4,6.2]}
def struck(K,s):
    """which spots (across, ahead) it wounds somebody on"""
    from motion import gap
    a,b=HITS[K,s]; Q=[strikes(K,s,t) for t in np.arange(a,b+.001,1/60)]; w=14 if s==4 else 8; far=16 if s==4 else 11; G={}
    for y in range(-2,far):
        for x in range(-w,w+1): G[x,y]=any(gap(p+(q-p)*u,x,-y)<r+.0 for S in Q for p,q,r in S for u in np.linspace(0,1,7))
    return G
if __name__=='__main__':
    only=sys.argv[1:] 
    for (K,s),C in CLIPS.items():
        if only and f'{K}_{s}' not in only and K not in only: continue
        k=f'{K}_{s}'; print(k,'walks',round(SPEED[K,s],2))
        for c,T in C.items():
            v=(0,); lo=(9,); pr=None; miss=set(REST[k])-set(frames(K,s,c,0))
            for i in range(int(T*30)+1):
                F=frames(K,s,c,i/30); E={n:end(F,k,n) for n in F if n in TAIL[k] and n!='Root'}; m=min(E,key=lambda n:E[n][2]); lo=min(lo,(round(float(E[m][2]),2),m,round(i/30,2)))
                if pr: m=max(E,key=lambda n:np.linalg.norm(E[n]-pr[n])); v=max(v,(round(float(np.linalg.norm(E[m]-pr[m])*30),1),m,round(i/30,2)))
                pr=E
            a,b=frames(K,s,c,0),frames(K,s,c,T); print(f'  {c:7}{T:5} lowest {lo} fastest {v}','loop %.3f'%max(np.linalg.norm(a[n][0]-b[n][0]) for n in a) if c in('Idle','Walk','Rest') else '','MISSING %s'%miss if miss else '')
        G=struck(K,s); ys=sorted({y for _,y in G}); xs=sorted({x for x,_ in G})
        print('\n'.join('%4d '%y+''.join('X' if G[x,y] else '.' for x in xs) for y in ys if any(G[x,y] for x in xs)))
