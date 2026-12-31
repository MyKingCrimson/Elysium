"""How Shaqum moves: five feelers in a crack are the only warning; then the ice lifts, he pours up out of it, listens, and shuts on the ship from the side."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; from pose import *; import shaqum as Q_
J=json.load(open('/tmp/g/out/shaqum/bones.json')); R0_=rest(J['bones']); PAR={b['n']:b['p'] for b in J['bones']}; INV={n:np.linalg.inv(m) for n,m in R0_.items()}; ORD=[b['n'] for b in J['bones']]; DUR=12.; CUT={n:(a/SC,b/SC) for n,a,b in J['cut']}; ST=J['spine'][1]/SC
NM=6; PIECES=[('Head',0),('Front',0)]+[('Middle',i+1) for i in range(NM)]; MA,MB=CUT['Middle']; HAS={}
for p in ('Head','Front','Middle'): HAS[p]=set(np.load(f'/tmp/g/out/shaqum/{p}.npz')['bones'].tolist())
UPc=lk.spine(Q_.UP,1400); BREAK=2.55; HIT=9.3
P0,S0=UPc
def way(t):
    if B_: return B_['way']
    """how far along his own path the head has come: 0 = as in the approved picture, more = still below"""
    ks=[(0,64.),(1.6,61.5),(2.35,59.5),(3.7,14.),(4.8,1.),(6.,0.),(7.9,3.5),(8.5,5.),(9.3,2.),(12,0.)]; x=np.array(ks); return _pull(t,'way',x[:,0],x[:,1:],5.)[0]
_S={}; B_=None                                                       # another blow (blows.py): how far along, look, sickles, feelers
def _pull(t,key,tt,vv,w,z=.9):
    if key not in _S:
        n=int(DUR*96)+2; T_=np.arange(n)/96; G=np.stack([np.interp(T_,tt,vv[:,i]) for i in range(vv.shape[1])],1); X=G[0].copy(); v=X*0; o=[]
        for g in G: v=v+(w*w*(g-X)-2*z*w*v)/96; X=X+v/96; o.append(X.copy())
        _S[key]=np.array(o)
    A=_S[key]; f=min(t*96,len(A)-1.001); i=int(f); return A[i]*(1-f+i)+A[i+1]*(f-i)
# where the head wants to be, away from the picture: looming to the left, drawn back and up, through the ship's bow, and still down there
HD=np.array([(0,0,0,0),(4.6,0,0,0),(6.,-1.5,2.5,.5),(7.3,2.5,-1.,-2.),(8.55,-5.,7.,5.),(8.75,-5.,7.,5.5),(9.3,7.5,-10.5,-19.5),(10.2,7.,-11.,-20.5),(12,5.,-9.,-17.)])
def curve_at(t):
    s0=way(t); g0=1-ss(10,20,s0) if B_ else float(s0<20); s=np.linspace(s0,s0+400,320); q=np.stack([np.interp(s,S0,P0[:,k]) for k in range(3)],1); r=s-s0; h=_pull(t,'head',HD[:,0],HD[:,1:],np.interp(0,[0],[7.])); g=np.clip(1-r/44.,0,1); g=g*g*(3-2*g); up=ss(-2,8,q[:,2]); q=q+h*(g*up*g0)[:,None]
    a=ss(-6,6,q[:,2]); a=a*ss(0,1,(t-2.6)/2.4); w=.85*t; q=q+np.stack([.8*np.sin(w-.085*r),1.*np.sin(.77*w-.075*r+1),.5*np.sin(1.2*w-.10*r+2)],1)*(a*np.interp(r,[0,40,60],[1.,1.,1.1]))[:,None]
    q[:,2]-=17.*(B_['dip'] if B_ else 1-ss(4.4,6.1,t))*ss(50,66,s); return q[::4]
def at(t):
    c=curve_at(t); c=[tuple(a) for a in c]; q,s=lk.spine(c,1200); up=V(-1,0,0) if abs(unit(V(*c[1])-V(*c[0]))[2])>.75 else V(0,0,1); tn,N,S=carry(q[::-1],V(0,0,1)); tn,N,S=-tn[::-1],N[::-1],S[::-1]        # carried from the far end forward, so the head never spins
    def frame(x): i=min(max(x,0)/s[-1]*1199,1198.); k=int(i); f=i-k; g=lambda A:A[k]*(1-f)+A[k+1]*f; t_=unit(g(tn)); n=g(N); n=unit(n-t_*(n@t_)); W=np.eye(4); W[:3,:3]=np.stack([-t_,np.cross(n,-t_),n],1); W[:3,3]=(g(q)+t_*max(0,x-s[-1]))*SC; return W
    e1=t-HIT; out=[]
    tan=-unit(q[12]-q[0]); lk_=B_['look'] if B_ else _pull(t,'look',np.array([0,2.4,4,5,7,8.6,9.2,12]),np.array([[0.],[0],[.5],[1],[1],[.8],[.55],[.6]]),6.)[0]; tgt=unit(V(29.,-33.,1.5)-q[0]); d=unit(tan*(1-lk_)+tgt*lk_)
    sick=B_['sick'] if B_ else _pull(t,'sick',np.array([0,2.3,3.3,4.6,5.6,7.4,8.4,8.95,9.32,10.2,11,12]),np.array([[105.],[105],[-20],[4],[-6],[3],[17],[20],[-50],[-52],[-46],[-50]]),11.,.8)[0]
    for idx in range(NM+1):
        sh=0. if idx==0 else (idx-1)*(MB-MA); D={}; need=HAS['Head']|HAS['Front'] if idx==0 else HAS['Middle']; W={}
        def ww(n):
            if n in W: return W[n]
            if n[0]=='S' and n[1].isdigit(): W[n]=frame(int(n[1:])*ST+sh); return W[n]
            if n=='Head':
                M=np.eye(4); u=frame(0)[:3,2]; back=V(46,-66,4)-V(19,-20,20); b=unit(back-d*(back@d)); up_=unit(u-d*(u@d)); k=ss(3.2,4.8,t); u=unit(up_*(1-k)+b*k*1.001+1e-6); u=unit(u-d*(u@d)); M[:3,:3]=np.stack([d,np.cross(u,d),u],1); M[:3,3]=q[0]*SC; W[n]=M; return M
            p=PAR[n]; M=ww(p)@INV[p]@R0_[n]
            if n.startswith('Foot'):
                k=int(n[5:7]); r=k*ST+sh; g=1 if n[4]=='L' else -1; a=(16*math.sin(3.4*t-.42*k-(sh/ST)*.42+(0 if g>0 else 2.6)))*np.interp(t,[0,2.3,2.8,5,6],[.4,.4,1.5,1.4,.8]); M=M@spin((0,0,1),g*a)@spin((1,0,0),g*5*math.sin(3.4*t-.42*k+1))
            elif n.startswith('Sickle'):
                g=1 if n[-1]=='L' or n.endswith('LTip') else -1; big='Big' in n; e=sick if big else sick*.8+5*math.sin(2.1*t+g); M=M@spin((0,0,1),g*((e*.35 if n.endswith('Tip') else e*.8)+1.5*math.sin(.9*t+2*g)))
            elif n.startswith('Feel'):
                i=int(n[4])-1; j=int(n[6]); e=t-.20*j; cl=B_['curl'] if B_ else np.interp(t,[0,2.4,4.4,8.7,9.2,10.5],[.9,.9,0,0,1,.7]); y=(0,.55,-.55,.95,-.95)[i]; M=M@spin((0,1,0),-cl*((-5 if j>1 else 26)) + (3.5+1.5*j)*math.sin(1.15*e+1.7*i)+(1+1.*j)*math.sin(2.7*e+i))@spin((0,0,1),-cl*(14*y if j<3 else 4*y)+(3+1.5*j)*math.sin(.93*e+2.3*i))
            elif n[:3]=='Lip': M=M@spin((0,1,0),(-1 if n=='LipU' else 1)*(4+4*math.sin(1.1*t)+max(sick,0)*.9))
            W[n]=M; return M
        for n in need: D[n]=ww(n)@INV[n]
        out.append(D)
    class T_: P=q
    T_.s=s; T_.L=s[-1]; T_.R=staticmethod(lambda x:Q_.R0*np.ones_like(x)); return out,None,T_
# ---------- where it is filmed
HIT=9.5; SPOT=(26.5,-31.); OTHER=5.1
def rings(t):
    e=t-HIT; R=[(*SPOT,1.5+6.*e,1.6*min(e*5,1)*math.exp(-e/1.5)),(*SPOT,6.*e-4.5,.8*min(e*2,1)*math.exp(-e/1.8))] if e>0 else []; b=t-BREAK; return R+([(12.,-24.,3+9.*b,.5*math.exp(-b/1.2))] if 0<b<5 else [])
def stage(k):
    import dread; from dread import heaven,sun; from common import ship_on
    lk.EYEK=1.; Q_.ICE=ramp('#141b21 #28333b #48555d #6d7a81 #8c979c #a5adb0 #b9bfc1'); heaven('#7d868d','#2a3036',(20,0),0.,amb=.30); bpy.data.objects['s'].data.energy=0; sun(22,-150,2.4,(.86,.93,1.)); sun(30,60,2.4,(.85,.92,1.))
    c=dict(lo='#7d868d',hi='#1d2329',glow='#b9c8d2',glowdir=(-.42,1,.42),top=.6,gk=.3,gp=8,gw=.3,sea=.45,fog=(60,230,12,1.5),ck=.45,cs=1.2,seed=6,exp=1.05,run=.55,fw=1.15,rain=[(1500,.004,2,.30,1.2),(500,.012,3,.22,1.25),(60,.03,7,.12,1.3)]); E,T_=(46,-66,4.6),(13,-5,18.)
    T=Q_.Trunk(Q_.UP,1600,26,Q_.Rof(lk.spine(Q_.UP,50)[1][-1]),Q_.sec,up=V(0,0,1)); H=Q_.crossings(T); ice=[]; print('holes',[tuple(np.round(h,1)) for h in H]); tr=Q_.shade(T); hs=[h for h in H if h[2]>2]; f=H[0]; 
    for a in ([(f[0]+x,f[1]+y,.85) for x,y in ((-3,0),(-1.4,.7),(.4,-.5),(2,.4),(3.6,0))],[f],H): Q_.FROM=np.array(E,float) if len(ice)==2 else None; Q_.shore(E,T_,50.,a,*tr,T=None); o=bpy.data.objects['ice']; o.name=f'ice_{len(ice)}'; ice.append(o)
    ride=ship_on(E,.45,lambda t:(28.8+.10*t,-35.2-.05*t,203-.6*t)+((0,0,0) if t<HIT else (0,.0,1.3*math.exp(-(t-HIT)/1.6)*math.sin(3.2*(t-HIT)))),rings,60)
    def ship(t):
        ride(t); w=0 if t<BREAK else (1 if t<OTHER else 2)
        for i,o in enumerate(ice): o.hide_render=i!=w
    at0=lambda q:(lambda t:q); a=(f[0],f[1]); dr=[(BREAK-.05,.3,9000,at0(a),4.,17.,8.,.12),(BREAK+.1,1.3,6000,at0(a),4.6,10.,4.,.09),(HIT-.03,.25,8000,at0(SPOT),3.6,16.,6.5,.075),(HIT,.9,4000,at0(SPOT),4.,9.,3.,.06)]+[(OTHER-.05,.6,4000,at0((h[0],h[1])),4.,13.,5.,.12) for h in hs[1:3]]
    return dict(pal='#070b0f #0f161c #1a242c #35444e #c3ced4',E=E,T=T_,h=.45,c=c,ship=ship,drops=dr,amb=.30,spray=(.56,.60,.63))
def weather_at(t,T,c):
    e=t-HIT; b=t-BREAK; X=[h for h in Q_.crossings(T)][:3]; S=[(h[0],h[1],6.3,6.3,(17 if i==0 else 11)) for i,h in enumerate(X) if t>BREAK and (i==0 or t>OTHER)]
    if e>-.05: S=[(*SPOT,3.0+.8*max(e,0),2.6+.8*max(e,0),4.5*math.exp(-max(e,0)/1.5))]+S
    c['surf']=S; sh=(.40*math.exp(-b/.6) if b>0 else .05*ss(1.4,2.5,t))+(.35*math.exp(-e/.45) if e>0 else 0)+(.18*math.exp(-(t-OTHER)/.5) if t>OTHER else 0); E=V(46,-66,4.6)+V(0,0,.12*math.sin(.8*t)); k=ss(1.5,4.,t); Tg=V(11,-12,8.5)*(1-k)+V(14,-5,17.4)*k+V(3*ss(8.8,9.8,t),0,-3.5*ss(8.8,9.8,t))+V(math.sin(t*61),0,math.cos(t*53))*sh; c['roll']=.6*math.sin(.7*t); return c,tuple(E),tuple(Tg),24.
if __name__=='__main__':
    for t in np.arange(0,DUR,.6): D,_,T=at(t); print(round(t,1),'head',T.P[0].round(1),'crossings',[tuple(np.round(a[:2],1)) for a in Q_.crossings(T)][:4])
