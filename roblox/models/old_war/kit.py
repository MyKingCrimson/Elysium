"""Building blocks for the Old War Wood's pieces. Y is up, 1 unit = 1 stud. Every piece is built three times from the same numbers: lod 0 near, 1 middle, 2 far."""
from fl import *
import json
RC=json.load(open('rects.json'));V3=lambda *a:np.array(a,float);I3=np.eye(3)
class S:
    lod=0
    def __init__(s,name,lod,seed=None):
        s.n,s.L=name,lod;s.r=np.random.default_rng(zlib.crc32((seed or name).encode()));s.q=np.random.default_rng(5);s.b=dict(Paint=B(),Cloth=B());s.M=(I3,V3(0,0,0));s.solid=[]
    def at(s,R=I3,t=(0,0,0)):                       # everything after this is turned and moved
        s.M=(np.asarray(R),V3(*t));return s
    def add(s,V,N,U,F,k='Paint'):R,t=s.M;s.b[k].add(np.asarray(V)@R.T+t,np.asarray(N)@R.T,U,F)
    def box(s,c,sz,R=I3,kind='Block'):              # what is solid: simple shapes only
        M,t=s.M;R=M@np.asarray(R);s.solid.append(dict(kind=kind,at=[round(float(v),3) for v in M@V3(*c)+t],size=[round(float(v),3) for v in sz],rows=[[round(float(v),5) for v in w] for w in R]))
    def out(s):
        R={}
        for k,b in s.b.items():
            if b.V:m=b.out();m['F']=m['F'][area(m['V'],m['F'])>1e-6];R[k]=m
        return R
def rot(ax,a):
    c,s_=np.cos(a),np.sin(a);return np.array(dict(x=[[1,0,0],[0,c,-s_],[0,s_,c]],y=[[c,0,s_],[0,1,0],[-s_,0,c]],z=[[c,-s_,0],[s_,c,0],[0,0,1]])[ax],float)
def uv(p,a,b):x,y,w,h=RC[p];return np.stack([(x+.8+np.clip(a,0,1)*(w-1.6))/1024,(y+.8+np.clip(b,0,1)*(h-1.6))/1024],-1)
def face(s,q,p,px=51.,N=None):                      # four corners in turn, a piece of the picture as large as the face
    q=np.asarray(q);w=max(np.linalg.norm(q[1]-q[0]),np.linalg.norm(q[2]-q[3]));h=max(np.linalg.norm(q[3]-q[0]),np.linalg.norm(q[2]-q[1]));x,y,W,H=RC[p];a=min(w*px/W,1);c=min(h*px/H,1);i,j=s.q.random(2);i*=1-a;j*=1-c;n=unit(np.cross(q[1]-q[0],q[3]-q[0]))
    if N is not None and N@n<0:n=-n
    s.add(q,n if N is None else N,uv(p,np.array([i,i+a,i+a,i]),np.array([j+c,j+c,j,j])),[[0,1,2],[0,2,3]])
FC=dict(l=(0,1,3,2),r=(4,6,7,5),d=(0,4,5,1),u=(2,3,7,6),b=(0,2,6,4),f=(1,5,7,3))
def stone(s,c,sz,R=I3,seed=0,see='lrubf',rough=1.,moss=.5,p='stone',soft=.28):  # a cut or broken stone; only the sides one can see
    r=np.random.default_rng(seed);K=np.array([[i,j,k] for i in(-1,1) for j in(-1,1) for k in(-1,1)],float)*.5;K=K*(1+r.uniform(-.26,.10,(8,3))*rough)*sz;K[:,1]+=K[:,0]*r.normal(0,.05)*rough;K=K@np.asarray(R).T+c;m=K.mean(0);mo=r.random()<moss
    for k in see:
        q=K[list(FC[k])];n=unit(np.cross(q[1]-q[0],q[2]-q[0]));g=q[::-1] if n@(q.mean(0)-m)<0 else q;n=n*np.sign(n@(q.mean(0)-m));i=s.q.random(2);w=max(np.linalg.norm(g[1]-g[0]),np.linalg.norm(g[2]-g[3]));h=max(np.linalg.norm(g[3]-g[0]),np.linalg.norm(g[2]-g[1]));P='moss' if (k=='u' and mo) else p;x,y,W,H=RC[P];a,e=min(w*51/W,1),min(h*51/H,1);i=i*[1-a,1-e]
        s.add(g,[unit(n+unit(v-m)*soft) for v in g],uv(P,i[0]+a*np.array([0,1,1,0]),i[1]+e*np.array([1,1,0,0])),[[0,1,2],[0,2,3]])
def beam(s,a,b,w,p='wood',h=None,snap=(0,0),ends=True,dark=None):  # a squared timber, its grain along it; snap = splintered end
    a,b=V3(*a),V3(*b);h=h or w;d=unit(b-a);l=np.linalg.norm(b-a);u=unit(np.cross(d,[0,1,.013]));v=np.cross(u,d);r=np.random.default_rng(int(abs(a@[7.1,3.3,1.7]+b@[1.3,9.1,2.2])*100)%99991);o=[(-1,-1),(1,-1),(1,1),(-1,1)]
    A=[a+u*i*w/2+v*j*h/2+d*snap[0]*r.uniform(0,1.6)*w for i,j in o];C=[b+u*i*w/2+v*j*h/2-d*snap[1]*r.uniform(0,1.6)*w for i,j in o];k=int(r.integers(6));y=min(l*40/384,1);y0=r.random()*(1-y);half=.5 if p=='red' else 1
    for i in range(4):
        j=(i+1)%4;q=[A[i],A[j],C[j],C[i]];n=unit(np.cross(q[1]-q[0],q[3]-q[0]));m=sum(q)/4-(a+b)/2;n=n if n@m>0 else -n;x=((k+i//2)%6*42+2)/256;z=min(.15,w*40/256);s.add(q,n,uv(p,np.array([x,x+z,x+z,x]),np.array([y0+y,y0+y,y0,y0])),[[0,1,2],[0,2,3]])
    if ends and s.L<2:
        for E,n,sn in((A,-d,snap[0]),(C,d,snap[1])):x=(k*42+4)/256;s.add(E,n,uv(p,np.array([x,x+.1,x+.1,x]),np.array([.1,.1,.06,.06]) if not sn else np.array([.3,.3,.1,.1])),[[0,1,2],[0,2,3]])
    if s.L==0:
        for E,C_,sn,sg in((A,a,snap[0],-1),(C,b,snap[1],1)):
            if sn:
                for t in range(3):
                    c=C_+u*r.uniform(-.3,.3)*w+v*r.uniform(-.3,.3)*h-d*sg*.9*w*sn;e=c+d*sg*r.uniform(1.2,2.)*w*sn;g=unit(u*r.normal()+v*r.normal());m=np.cross(g,d);Q=[c-g*w*.17,c+g*w*.17,c+m*w*.22]
                    for z in range(3):A_,B_=Q[z],Q[(z+1)%3];n=unit(np.cross(B_-A_,e-A_));n*=np.sign(n@((A_+B_)/2-sum(Q)/3)) or 1;s.add([A_,B_,e],n,uv('wood',np.array([.02,.14,.08])+.16*t,np.array([.4,.4,.2])),[[0,1,2]])
def pipe(s,C,rr,p,sides=(10,7,4),v=(1,0),span=1.,caps=True,flat=False,tol=(.0,.10,.35)): # a round thing along a line; strips take the colour by v, other pictures go round it
    C=np.asarray(C,float);rr=np.broadcast_to(np.asarray(rr,float),len(C)).copy();st=p.startswith('s_');t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(C,axis=0),axis=1))];L0=t[-1];t=t/t[-1]
    if s.L and len(C)>3:
        keep=along(np.c_[C,rr*2][:,:3],np.arange(len(C)).astype(float),tol[s.L],99)[1].astype(int);C,rr,t=C[keep],rr[keep],t[keep]
    k=sides[s.L];g=(np.sin(2*np.pi/sides[0])*sides[0]/(np.sin(2*np.pi/k)*k))**.5;T=unit(np.gradient(C,axis=0)) if len(C)>1 else None;a=unit(np.cross(T[0],[.31,.17,1]));V=[];N=[];U=[];m=k+1
    for i,c in enumerate(C):
        a=unit(a-T[i]*(a@T[i]));w=np.cross(T[i],a)
        for j in range(m):
            q=j/k*6.28318;d=a*np.cos(q)+w*np.sin(q);V.append(c+d*rr[i]*g);N.append(d);vv=v[0]+(v[1]-v[0])*t[i];U.append(uv(p,.2+.6*abs(j/k*2-1),vv) if st else uv(p,j/k*span,vv))
    s.add(V,N,U,[f for i in range(len(C)-1) for j in range(k) for f in([i*m+j,i*m+j+1,(i+1)*m+j+1],[i*m+j,(i+1)*m+j+1,(i+1)*m+j])])
    if caps and s.L<2:
        for i,n in((0,-T[0]),(len(C)-1,T[-1])):
            if rr[i]>.03:s.add(np.array(V)[i*m:i*m+k],n,uv(p,.5,v[0] if i==0 else v[1]) if st else uv(p,.5+.05*np.cos(np.arange(k)),.5+.05*np.sin(np.arange(k))),[[0,j,j+1] for j in range(1,k-1)])
def turn(s,pr,p,sides=(14,9,6),rows=None,flat=False,ph=0.,vr=(1,0),moss=None,inner=False,scale=1.,px=51.):  # turned on a wheel: (radius, height) from below upwards
    pr=np.array(pr,float)*scale;k=sides[s.L];g=(np.sin(2*np.pi/sides[0])*sides[0]/(np.sin(2*np.pi/k)*k))**.5 if not flat else 1;st=p.startswith('s_')
    if rows and s.L:pr=pr[list(rows[s.L-1])]
    l=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pr,axis=0),axis=1))];A=np.arange(k+1)/k*6.28318+ph;f0=s.q.random()*.4
    for i in range(len(pr)-1):
        (r0,y0),(r1,y1)=pr[i],pr[i+1];d=pr[i+1]-pr[i]
        if flat:n0=n1=d
        else:n0=pr[i+1]-pr[max(i-1,0)];n1=pr[min(i+2,len(pr)-1)]-pr[i]
        up=-d[0]/(np.linalg.norm(d)+1e-9);P='moss' if moss is not None and up>moss else p
        for j in range(k):
            a0,a1=A[j],A[j+1];c=lambda a,r_,y:[np.cos(a)*r_*g,y,np.sin(a)*r_*g];q=[c(a0,r0,y0),c(a1,r0,y0),c(a1,r1,y1),c(a0,r1,y1)];am=(a0+a1)/2
            if flat:N=[unit(V3(np.cos(am)*d[1],-d[0],np.sin(am)*d[1])+1e-6)]*4
            else:N=[unit(V3(np.cos(a)*n_[1],-n_[0],np.sin(a)*n_[1])+1e-6) for a,n_ in((a0,n0),(a1,n0),(a1,n1),(a0,n1))]
            if inner:N=[-n for n in N]
            if st:e=vr[0]+(vr[1]-vr[0])*l/l[-1];U=uv(p,np.array([.2,.8,.8,.2]) if k<9 else .2+.6*abs(np.array([j,j+1,j+1,j])/k*2-1),np.array([e[i],e[i],e[i+1],e[i+1]]))
            else:
                x,y,W,H=RC[P];R_=max(r0,r1);w=min(1.,6.28*R_*g*px/W);u=np.array([j,j+1,j+1,j])/k*w;h=min(.9,l[-1]*px/H);e=(1-l/l[-1])*h+(f0*(1-h));U=uv(P,u,np.array([e[i],e[i],e[i+1],e[i+1]]))
                if P=='moss':U=uv(P,np.array([.3,.3+w/k,.3+w/k,.3])+(j*.37%1)*.5,np.array([.6,.6,.3,.3]))
            F=[t for t,ok in(([0,1,2],r0>1e-3),([0,2,3],r1>1e-3)) if ok];s.add(q,N,U,F)
def hump(s,c,w,h,d=None,seed=0,p='green',n=(1,1,0)):   # a cushion of moss or a mound
    U_,F=ICO[n[s.L]] if s.L or n[0]<2 else ico(2);r=np.random.default_rng(seed);D=V3(w/2,h,(d or w)/2);k=sum(np.cos(U_@(r.normal(size=3)*f)+r.uniform(0,6))*a for f,a in((2.,.14),(5,.07)));V=U_*(1+k)[:,None]*D;keep=[f for f in F if V[f][:,1].max()>-.12*h];N=unit(V/D**2);V=V+c;V[:,1]-=.12*h
    R_=max(w,d or w);e=min(1,R_*51/256);o=r.random(2)*(1-e)
    for f in keep:s.add(V[f],N[f],uv(p,o[0]+e*((V[f][:,0]-c[0])/R_+.5),o[1]+e*((V[f][:,2]-c[2])/R_+.5)),[[0,1,2]])
def sheet(s,f,nu,nv,pic,u=(0,1),v=(0,1),k='Cloth',both=True,keep=None): # cloth from a function of (along the bar, down), seen from both sides
    U_,W=np.meshgrid(np.linspace(*u,nu+1),np.linspace(*v,nv+1));P=np.array([[f(a,b) for a,b in zip(x,y)] for x,y in zip(U_,W)]);du=np.gradient(P,axis=1);dv=np.gradient(P,axis=0);N=unit(np.cross(dv,du)).reshape(-1,3);m=nu+1;F=[q for i in range(nv) for j in range(nu) if keep is None or keep(U_[i:i+2,j:j+2].mean(),W[i:i+2,j:j+2].mean()) for q in([i*m+j,i*m+j+1,(i+1)*m+j+1],[i*m+j,(i+1)*m+j+1,(i+1)*m+j])]
    for g in((1,-1) if both else (1,)):s.add(P.reshape(-1,3)+N*g*.008*both,N*g,uv(pic,U_.ravel(),W.ravel()),F,k)
def smooth(P,n):                                     # a line through the given points
    from scipy.interpolate import PchipInterpolator as Q;P=np.array(P,float);t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))];return Q(t,P,axis=0)(np.linspace(0,t[-1],n))
def rootline(s,P,r0,r1,n=14,seed=0,sides=(9,6,4)):   # a root: bark round it, thicker and thinner
    C=smooth(P,n);r=np.random.default_rng(seed);rr=np.linspace(r0,r1,n)*(1+.10*np.sin(np.arange(n)*1.7+r.uniform(0,6)))
    L=np.linalg.norm(np.diff(C,axis=0),axis=1).sum();pipe(s,C,rr,'bark',sides,(min(1,L/9),0),1,False,tol=(0,.12,.4))
def roof(s,c,W,D,h,lift,ridge=.3,broken=None,seed=0,th=.5,M=I3,under=True,n0=16,hips=True):  # a tiled roof that swings up at its corners; broken(x,z)>0 = fallen in
    r=np.random.default_rng(seed);nz=r.normal(size=(8,8));nz=(nz+np.roll(nz,1,0)+np.roll(nz,1,1))/3;nz/=nz.std();n=(n0,n0//2,4)[s.L];c=V3(*c);M=np.asarray(M);O=lambda X,y,Z_:c+M@V3(X,y,Z_)
    bad=lambda x,z,i,j,k:broken is not None and broken(x,z)+.13*nz[int(min(7,i*8)),int(min(7,j*8))]>0
    def P(k,v,u):
        q=ridge+(1-ridge)*v
        X,Z_=((u*W*q,(-1 if k else 1)*D*v) if k<2 else ((-1 if k==3 else 1)*W*q,u*D*v));return X,h*(1-v)**1.55+lift*abs(u)**3.2*v**2.2,Z_
    for k in range(4):
        wide=2*(W if k<2 else D);deep=D if k<2 else W*(1-ridge)+1;pw=lambda x:min((1,2,4,8),key=lambda t:abs(np.log(t/x)));tc,tr=pw(wide/n/.87),pw(deep/n/.5)
        vs=np.linspace(0,1,n+1);us=np.linspace(-1,1,n+1);G=np.array([[O(*P(k,v,u)) for u in us] for v in vs]);du=np.gradient(G,axis=1);dv=np.gradient(G,axis=0);N=np.cross(du,dv);N*=np.sign(N[...,1:2]+1e-9);N[0]=N[1];N=unit(N);ok=np.array([[not bad(*[(lambda q:(q[0]/W,q[2]/D))(P(k,(i+.5)/n,(j+.5)/n*2-1))][0],(i+.5)/n,(j+.5)/n,k) for j in range(n)] for i in range(n)])
        from scipy.ndimage import label;lb,nl=label(ok)           # no tiles hanging alone in the air
        for z in range(1,nl+1):
            if (lb==z).sum()<(16,4,2)[s.L]:ok[lb==z]=False
        dn=V3(0,th,0)
        for i in range(n):
            for j in range(n):
                if not ok[i,j]:continue
                q=[G[i+1,j],G[i+1,j+1],G[i,j+1],G[i,j]];m=[N[i+1,j],N[i+1,j+1],N[i,j+1],N[i,j]];a=(j*tc%8)/8;b=(i*tr%8)/8;t=[[0,1,2]]+([[0,2,3]] if i or k<2 else []);s.add(q,m,uv('tile',np.array([a,a+tc/8,a+tc/8,a]),np.array([b+tr/8,b+tr/8,b,b])),t)
                if s.L==0 and under:x=((j*3+k)%6*42+2)/256;s.add([e-dn for e in q],[-e for e in m],uv('wood',np.array([x,x+.13,x+.13,x]),np.array([.1,.1,.0,.0])+(i%9)*.1),t)
                if s.L==0:                                 # the thickness where it has broken off
                    for (di,dj),e in(((-1,0),(3,2)),((1,0),(0,1)),((0,-1),(0,3)),((0,1),(1,2))):
                        I,J=i+di,j+dj
                        if (0<=I<n and 0<=J<n and not ok[I,J]):A_,C_=q[e[0]],q[e[1]];nn=unit(np.cross(C_-A_,dn));nn=nn*np.sign(nn@((A_+C_)/2-sum(q)/4));face(s,[A_-dn,C_-dn,C_,A_],'wood',30,nn)
        if s.L and under:                            # from below: boards in larger sheets
            z=1;nn=n
            for i in range(nn):
                for j in range(nn):
                    if ok[i*z:(i+1)*z,j*z:(j+1)*z].mean()<.6:continue
                    q=[G[(i+1)*z,j*z],G[(i+1)*z,(j+1)*z],G[i*z,(j+1)*z],G[i*z,j*z]];s.add([e-dn*.7 for e in q],-N[i*z,j*z],uv('wood',np.array([.02,.6,.6,.02]),np.array([.3,.3,.0,.0])),[[0,1,2],[0,2,3]])
        run=[]                                       # the board under the eaves
        for j in range(n+1):
            if ok[n-1,min(j,n-1)] or ok[n-1,max(j-1,0)]:run.append(G[n,j]-dn*.5)
            if (not (ok[n-1,min(j,n-1)]) or j==n) and len(run)>1:pipe(s,run,th*.62,'s_pole',(6,4,3),(.5,.5));run=[]
            elif not ok[n-1,min(j,n-1)]:run=[]
    if hips:
        for sx in(-1,1):
            for sz in(-1,1):
                vv=[v for v in np.linspace(0,1,10) if broken is None or broken(sx*(ridge+(1-ridge)*v),sz*v)<-.05]
                if len(vv)<4 or vv[0]>.01:continue
                L=[O(sx*W*(ridge+(1-ridge)*v),h*(1-v)**1.55+lift*v**2.2+.3*th/.5,sz*D*v) for v in vv];L+=[O(sx*W*1.05,lift*1.45+.3,sz*D*1.05)] if vv[-1]>.99 else [];pipe(s,L,np.linspace(.84,.6,len(L))*th,'s_ridge',(6,5,3),(.9,.2))
        e=th/.5;R_=[(-1.08,.9),(-.8,.35),(.8,.35),(1.08,.9)];R_=[(x,y) for x,y in R_ if broken is None or broken(x*ridge,0)<0]
        if len(R_)>1:pipe(s,[O(x*W*ridge,h+y*e,0) for x,y in R_],.55*e,'s_ridge',(6,5,4),(.5,.5))
