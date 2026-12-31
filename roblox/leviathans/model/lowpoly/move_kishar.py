"""How Kishar moves: she walks. Eight legs, four and four; a foot that stands does not slide by a hair. Then the great claw opens over the ship and shuts."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; from pose import *; import kishar as K
J=json.load(open('/tmp/g/out/kishar/bones.json')); B={b['n']:(b['p'],np.array(b['h'])/SC) for b in J['bones']}; DUR=14.; FPS=24
CYC=5.6; SW=.27; SPEED=2.5                                                  # seconds for a whole round of steps, share a foot is in the air, units a second (75 studs)
T0=-SPEED*10.4                                                              # where she starts, so that she stands as in the approved picture at second 10.4
def go(t):                                                                  # she comes to rest before the strike; the legs take their last steps under her
    e=min(t,8.6); s=T0+SPEED*(e if t<=8.6 else 8.6)+ (SPEED*1.8*(1-math.exp(-(t-8.6)/1.0)) if t>8.6 else 0); return s
LEGS=[(f'Leg{"RL"[j]}{i+1}',j,i) for j in (0,1) for i in range(4)]
def foot0(j,i): p=V(*K.LEG[i][2]); s=(-1,1)[j]; return V(p[0]+K.STEP[j][i],s*p[1],p[2])
PH=lambda j,i:((i+j)%2)*.5+.035*i                                           # neighbours never lift together; the hind feet a touch later
def foot(j,i,t):
    def plant(n): tl=(n-PH(j,i)+SW)*CYC; return go(tl)*.5+go(tl+(1-SW)*CYC)*.5
    c=t/CYC+PH(j,i); n=math.floor(c); u=c-n; h=foot0(j,i)-V(K.STEP[j][i],0,0)
    if u>=SW: return h+V(plant(n),0,0),0.
    a,b=plant(n-1),plant(n); q=u/SW; e=q*q*(3-2*q); L=min(abs(b-a)/8,1); return h+V(a+(b-a)*e,0,L*11.*math.sin(np.pi*q**.8)**1.15),L*math.sin(np.pi*q)
fr=lambda d,n:(lambda d,n:np.stack([d,n,np.cross(d,n)],1))(unit(d),unit(n-unit(d)*(n@unit(d))))
def mat(R_,at,to): M=np.eye(4); M[:3,:3]=R_; M[:3,3]=(to-R_@at)*SC; return M
def body(t):
    x=go(t); mv_=np.interp(t,[0,8.6,10],[1,1,.25]); w=2*math.pi*t/CYC; b=sum(foot(j,i,t)[1]*(-1 if j else 1) for _,j,i in LEGS); lean=np.interp(t,[0,8.4,9.6,10.6,10.95,11.6,14],[0,0,-1.6,-2.,3.,2.2,1.])
    z=mv_*.75*math.sin(2*w+.6)+.25*math.sin(.9*t); R_=rot(1.0*mv_*math.sin(w+.4),lean+.9*mv_*math.sin(2*w)+.5*math.sin(.7*t),1.5*mv_*math.sin(w)); c=V(0,0,24); return R_,c+V(x+.6*lean,mv_*.8*math.sin(w+.3),z-.35*abs(lean)),c
def keyed(t,ks,w=5.,z=.85):
    """angles pulled to their keys by a strong slow muscle, past and back"""
    k=(id(ks),w); 
    if k not in _S:
        n=int(DUR*96)+2; tt=np.array([a[0] for a in ks]); vv=np.array([a[1] for a in ks],float); T_=np.arange(n)/96; G=np.stack([np.interp(T_,tt,vv[:,i]) for i in range(vv.shape[1])],1); X=G[0].copy(); v=X*0; o=[]
        for g in G: v=v+(w*w*(g-X)-2*z*w*v)/96; X=X+v/96; o.append(X.copy())
        _S[k]=np.array(o)
    A=_S[k]; f=min(t*96,len(A)-1.001); i=int(f); return A[i]*(1-f+i)+A[i+1]*(f-i)
_S={}
# raise and swing of upper arm, forearm, hand, and how far the claw stands open (0 = as in the picture)
CR=[(0,(-24,-30,-26,12,-16,-26)),(3.,(-20,-24,-22,10,-14,-24)),(6.,(-10,-12,-10,6,-8,-14)),(8.6,(0,0,0,0,0,2)),(10.0,(9,4,10,0,10,9)),(10.6,(10,4,12,0,12,11)),(10.95,(-16,-16,-19,-8,-18,-4)),(11.2,(-15,-17,-17,-9,-10,-34)),(12.4,(-14,-17,-16,-9,-9,-35)),(14,(-6,-12,-6,-5,-4,-33))]
CU=[(0,(10,-16,12,10,8,-18)),(4,(5,-9,7,6,5,-8)),(7,(8,-4,6,2,3,-15)),(8.6,(0,0,0,0,0,0)),(10.6,(3,-4,3,-3,2,4)),(11.2,(-2,2,-3,0,-3,-10)),(14,(2,0,2,0,2,-4))]
def at(t,b=None):
    """b = another blow (blows.py): turns and shifts her body, and puts single feet elsewhere"""
    Rb,to,c=body(t)
    if b: Rb=rot(*b['turn'])@Rb; to=to+V(*b['shift'])
    D={'Body':mat(Rb,c,to)}; w3=lambda M,p:M[:3,:3]@p+M[:3,3]/SC
    for n,j,i in LEGS:
        h,w=B[n+'A'][1],B[n+'C'][1]; f0=foot0(j,i); H=w3(D['Body'],h); F,_=foot(j,i,t); F=b['feet'](n,F) if b else F; L1,L2=np.linalg.norm(w-h),np.linalg.norm(f0-w); d=F-H; L=min(np.linalg.norm(d),L1+L2-.4); u=unit(d); s=(-1,1)[j]; out=unit(V((w-h)[0],(w-h)[1],0)); pole=unit(V(0,0,1)*.9+out*.6); n0=unit(np.cross(w-h,f0-w)); pn=np.cross(u,pole); pn=unit(pn) if pn@n0>0 else -unit(pn); sd=unit(np.cross(pn,u)); a=math.acos(np.clip((L1*L1+L*L-L2*L2)/(2*L1*L),-1,1)); k=[H+u*L1*math.cos(a)+q*sd*L1*math.sin(a) for q in (1,-1)]; W_=max(k,key=lambda q:q[2])
        RA=fr(W_-H,pn)@fr(w-h,n0).T; RC=fr(F-W_,pn)@fr(f0-w,n0).T; D[n+'A']=D[n+'B']=mat(RA,h,H); D[n+'C']=D[n+'D']=mat(RC,w,W_)
    def child(n,axdeg):
        p,h=B[n]; M=np.eye(4)
        for ax,dg in axdeg: M=M@spin(ax,dg)
        T_=np.eye(4); T_[:3,3]=h*SC; I=np.eye(4); I[:3,3]=-h*SC; D[n]=D[p]@T_@M@I
    for a,ks,s in (('ArmL',CR,1),('ArmR',CU,-1)):
        q=keyed(t,ks,6. if t<10.4 else 6.); q=q+np.array(b['arms'][s]) if b and 'arms' in b else q; liv=1.6*math.sin(.8*t+s); nx=[B[a+k][1] for k in 'ABC']+[B[a+'D'][1]]
        for k in range(3):
            d=nx[k+1]-nx[k]; ax=unit(np.cross(d,V(0,0,1))); child(a+'ABC'[k],((tuple(ax),q[2*k if k<2 else 4]+liv*(1-.2*k)),((0,0,1),(q[2*k+1]*s if k<2 else 0)+.8*liv)))
        d=nx[3]-nx[2]; cl=(.86,-.36,-.42) if s>0 else (.80,.30,-.52); up=(.25,.1,1) if s>0 else (.45,.1,.85); side=unit(np.cross(V(*up),V(*cl))); child(a+'D',((tuple(side),-(q[5]+1.2*math.sin(1.1*t))),))
    br=.5+.5*math.sin(1.25*t)
    for s,x in ((1,'L'),(-1,'R')):
        op=np.interp(t,[0,8.6,10.4,11,12],[0,0,1,.2,.4]); child('Stalk'+x,(((0,0,1),s*(5*math.sin(.6*t+s)+4*op)),((0,1,0),-6*op+4*math.sin(.83*t+2*s)))); child('Stalk'+x+'2',(((0,0,1),s*(9*math.sin(.93*t+1.3*s)+5*math.sin(2.3*t+s)-7*op)),((0,1,0),9*math.sin(.71*t+2*s)+15*op))); child('DoorA'+x,(((1,0,0),s*(6*br+15*op)),((0,1,0),-4*math.sin(1.25*t+s)))); child('DoorB'+x,(((1,0,0),s*(9*math.sin(1.25*t-.9)+14*op)),))
        for q in 'UL': child('Mill'+x+q,(((0,0,1),s*(8*math.sin(2.1*t+(0 if q=='U' else 1.6))+9*op)),))
    for i in range(9): e=t-.33*i; child(f'Tail{i}',(((0,1,0),2.2*math.sin(.95*e)+1.2*math.sin(.41*e+1)),((0,0,1),(1.2+.5*i)*math.sin(.7*e))))
    for i in range(5): child(f'Fan{i+1}',(((0,1,0),6*math.sin(.95*t-3.2-.2*i)),((0,0,1),(i-2)*(-7+7*math.sin(.6*t)))))
    Wm=np.eye(4); Wm[:3,:3]=rot(K.YAW,0); Wm[:3,3]=V(*K.AT)*SC; return {k:Wm@v for k,v in D.items()},None,t
# ---------- where it is filmed
HIT=11.25; SPOT=(38.5,-28.5)
def lands():
    out=[]
    for n,j,i in LEGS:
        for q in range(-1,4):
            tl=(q-PH(j,i)+SW)*CYC
            if 0<tl<11: a=foot(j,i,tl-.02)[0]; b=foot(j,i,tl-SW*CYC*.5)[1]; w=K.world(a); out.append((tl,w[0],w[1],b))
    return sorted(out)
LAND=lands()
def rings(t):
    R=[(x,y,1.5+4.5*(t-a),.55*k*min((t-a)*4,1)*math.exp(-(t-a)/1.1)) for a,x,y,k in LAND if 0<t-a<3.5 and k>.2]
    if t>HIT: e=t-HIT; R+=[(*SPOT,2.5+7.*e,2.0*min(e*5,1)*math.exp(-e/1.6)),(*SPOT,7.*e-5.,1.0*math.exp(-e/1.9)*min(e*2,1))]
    return R
def stage(k):
    import dread; from dread import heaven,sun; from common import ship_on
    lk.EYEK=.25; heaven('#8b8a86','#3a3d42',(20,0),0.,amb=.30); bpy.data.objects['s'].data.energy=0; sun(20,-155,2.6,(1.,.95,.86)); sun(30,40,1.5,(.9,.92,1.))
    c=dict(lo='#8d8b84',hi='#2c2f33',glow='#cfc6b2',glowdir=(-.5,1,.16),top=.6,gk=.45,gp=10,gw=.35,sea=1.1,fog=(64,330,10,1.7),ck=.5,cs=1.3,seed=11,exp=1.05,rain=[(260,.03,1,.05,.1)]); E=(45,-84,5.6)
    ship=ship_on(E,1.1,lambda t:(41.5+.22*t,-42.5-.12*t,200-.8*t),rings,90)
    dr=[(a-.03,.35,900,lambda t,x=x,y=y:(x,y),2.2,7.5,2.4,.075) for a,x,y,k in LAND if k>.2]+[(a-SW*CYC*.92,.8,500,lambda t,x=x,y=y:(x-5,y+4),1.4,3.,.8,.05) for a,x,y,k in LAND if k>.2]+[(HIT-.03,.25,11000,lambda t:SPOT,4.2,23.,9.,.085),(HIT,.9,6000,lambda t:SPOT,4.8,12.,4.,.07)]
    return dict(pal='#070a0a #0f1515 #1b2423 #37423f #b9bcb2',E=E,T=(26,-4,20),h=1.1,c=c,ship=ship,drops=dr,amb=.30,spray=(.42,.41,.38))
def weather_at(t,T,c):
    e=t-HIT; S=[]
    for n,j,i in LEGS:
        F,l=foot(j,i,t); w=K.world(F); 
        if F[2]<0: S.append((w[0],w[1],3.,3.,6*(1+.8*l)))
    if e>-.05: S=[(SPOT[0],SPOT[1],6.+1.3*max(e,0),5.4+1.3*max(e,0),14*math.exp(-max(e,0)/1.8))]+S
    c['surf']=S; c['mist']=.62+.2*(math.exp(-e) if e>0 else 0); near=sum(k*math.exp(-(t-a)/.35) for a,x,y,k in LAND if t>a); sh=.10*near+(.45*math.exp(-e/.5) if e>0 else 0); E=V(45,-84,5.6)+V(0,0,.25*math.sin(.7*t)+.1*math.sin(1.6*t)); u=ss(2,10,t); Tg=V(17,0,21)*(1-u)+V(31,-6,21.5)*u+V(math.sin(t*57),0,math.cos(t*49))*sh; c['roll']=.9*math.sin(.6*t); return c,tuple(E),tuple(Tg),24
if __name__=='__main__':
    slip=0; short=0
    for n,j,i in LEGS:
        f0=foot0(j,i); last=None
        for t in np.arange(0,DUR,1/24):
            D,_,_=at(t); M=D[n+'D']; p=M[:3,:3]@f0+M[:3,3]/SC; F,l=foot(j,i,t); w=K.world(F); short=max(short,np.linalg.norm(p-w))
            if l==0 and last is not None: slip=max(slip,np.linalg.norm(p-last))
            last=p if l==0 else None
    print('largest slip of a standing foot (studs)',round(slip*SC,3),'| largest miss of a foot from its place (studs)',round(short*SC,2))
