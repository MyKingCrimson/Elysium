"""poses given as places: her long body follows a path, then every bone gets a place and a turn"""
import numpy as np, math
def nz(v): v=np.array(v,float); return v/np.linalg.norm(v)
def turn(a,b): # smallest turn from direction a to b
    a,b=nz(a),nz(b); v=np.cross(a,b); c=a@b; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c+1e-9)
def about(ax,t): ax=nz(ax); K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+math.sin(t)*K+(1-math.cos(t))*K@K
def path(ctrl,n,step):
    """n+1 points, a fixed step apart, along a smooth line that is scaled only between its ends"""
    P=np.array(ctrl,float); m=len(P); Q=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); C=[]
    for i in range(m-1):
        a,b,c,d=Q[i:i+4]
        for t in np.linspace(0,1,40,endpoint=False): C.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    C=np.array(C+[P[-1]]); s=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(C,axis=0),axis=1))]); print('path',round(s[-1],2),'needs',round(n*step,2)); u=np.linspace(0,s[-1],n+1); return np.stack([np.interp(u,s,C[:,k]) for k in range(3)],1)
def body(pts,start_front,end_R):
    """turns for each stretch; what is left over in twist is shared out evenly"""
    n=len(pts)-1; D=[nz(pts[i+1]-pts[i]) for i in range(n)]; z=np.array((0,0,1.)); R=[turn(z,D[0])]
    for i in range(1,n): R.append(turn(D[i-1],D[i])@R[-1])
    e=turn(D[-1],end_R@z)@R[-1]; d=e.T@end_R; t=math.atan2(d[1,0]-d[0,1],d[0,0]+d[1,1]); print('twist',round(math.degrees(t)))
    return [about(D[i],t*(i+1)/(n+1))@R[i] for i in range(n)]
def rest(stoop=0,k=1.5,arm=3.0,ln=10.,N=8):
    """she has come all the way round him on the ground and stands face to face with him"""
    F={}; W=np.array((0,-4.3,1.75)); up=nz((0,.10,1.)); E_=np.diag((-1.,-1.,1.)); E_=turn((0,0,1),up)@E_
    pts=path([(0,.42,3.5),(.1,1.75,3.0),(1.4,3.0,.95),(3.2,1.0,.1),(3.15,-2.0,.05),(1.7,-4.2,.35),tuple(W)],N,ln/N); R=body(pts,None,E_)
    for i in range(N): F[f'Her{i+1}']=(pts[i],R[i])
    F['HerChest']=(W,E_); n=W+up*1.9*k; nd=nz((0,.10+stoop,1)); F['HerNeck']=(n,turn((0,0,1),nd)@np.diag((-1.,-1.,1.))); h=n+nd*.35*k; F['HerHead']=(h,about((1,0,0),math.radians(-9-stoop*8))@np.diag((-1.,-1.,1.)))
    A=arm*2.3*k; B=np.diag((-1.,-1.,1.))
    for nm,sx in(('R',-1),('L',1)): # the sleeves slid together: arms straight down beside her hips, hands on the ground
        s=W+E_@np.array((-1.36*k*sx,0,1.7*k)); to=np.array((s[0]+sx*.12,s[1]+.35,.02)); L=np.linalg.norm(to-s); d=(to-s)/L; Q=turn((0,0,-1),d)@B; hd=L-A*.07; F['HerArm'+nm]=(s,Q); F['HerFore'+nm]=(s+d*.35,Q); F['HerLow'+nm]=(s+d*(hd-A*.28),Q); F['HerHand'+nm]=(s+d*hd,Q); print(nm,'arm',round(L,2),'low starts',round(hd-A*.28,2))
    return F
