"""All 22 alchemy plants, near / middle / far from the same numbers. Y up, root at 0,0,0, front +Z, 1 unit = 1 stud. Parts: Stem, Bloom, Heart (as the game's code expects)."""
import numpy as np,json,zlib
RC=json.load(open('rects.json'));V3=lambda *a:np.array(a,float);T=2*np.pi
unit=lambda v:np.asarray(v,float)/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
def area(V,F):return .5*np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1)
class B:
    def __init__(s):s.V,s.N,s.U,s.F=[],[],[],[];s.n=0
    def add(s,V,N,U,F):
        V=np.asarray(V,float);N=unit(np.broadcast_to(np.asarray(N,float),V.shape));F=np.asarray(F,int);g=np.einsum('ij,ij->i',np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),N[F].sum(1))<0;F=np.where(g[:,None],F[:,[0,2,1]],F);s.V.append(V);s.N.append(N);s.U.append(np.broadcast_to(np.asarray(U,float),(len(V),2)));s.F.append(F+s.n);s.n+=len(V)
    def out(s):
        if not s.V:return None
        V,N,U,F=map(np.concatenate,(s.V,s.N,s.U,s.F));return dict(V=V,N=N,U=U,F=F[area(V,F)>2e-7])
def uv(c,u,v):x,y,w,h=RC[c];u,v=np.broadcast_arrays(u,v);return np.stack([(x+1.5+np.clip(u,0,1)*(w-3))/1024,(y+1.5+np.clip(v,0,1)*(h-3))/1024],-1)
def frame(ax,spin=0):                               # columns: side, axis, front
    y=unit(ax);x=unit(np.cross(y,[.13,.02,1.]));z=np.cross(x,y);c,s=np.cos(spin),np.sin(spin);return np.stack([x*c+z*s,y,z*c-x*s],1)
def smooth(P,n):
    from scipy.interpolate import PchipInterpolator as Q;P=np.array(P,float);t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))];return Q(t,P,axis=0)(np.linspace(0,t[-1],n))
PROF=dict(oval=lambda t:np.clip(np.sin(np.pi*np.clip(.06+.94*t,0,1)**.8),0,1)**.75,spoon=lambda t:np.where(t<.72,.16+.84*np.sin(np.pi/2*np.clip(t/.72,0,1))**1.5,np.sqrt(np.clip(1-((t-.72)/.28)**2,0,1))),lance=lambda t:np.clip(np.sin(np.pi*np.clip(.1+.9*t,0,1)**.62),0,1)**1.05,strap=lambda t:np.clip(.75+.5*t,0,1)*np.clip((1-t)/.55,0,1)**.55,full=lambda t:np.where(t<.6,.34+.66*np.sin(np.pi/2*t/.6),np.clip(1-((t-.6)/.4)**2.6,0,1)**.5),spear=lambda t:(1-t)**.7)
class P:
    def __init__(s,name,L):s.n,s.L=name,L;s.r=np.random.default_rng(zlib.crc32(name.encode()));s.b={k:B() for k in('Stem','Bloom','Heart')}
    def few(s,n,m=.6,f=.35):return n if s.L==0 else max(3 if n>4 else 1,round(n*(m if s.L==1 else f*.8)))
    def petal(s,k,p,R,yaw,L,W,e0,e1,cell,prof='oval',cup=.2,ruf=0,rf=3,pw=1.,r0=0,nu=4,nv=7,notch=0,jag=0,twist=0,lift=0,sweep=0):
        nu,nv=((nu,nv),(2,3),(1,2))[s.L];t=np.linspace(0,1,nv+1)**(.85 if s.L<2 else 1);e=np.radians(e0+(e1-e0)*t**pw);d=np.diff(t,prepend=0)
        em=np.r_[e[0],(e[1:]+e[:-1])/2];r=r0+np.cumsum(np.cos(em)*d)*L;y=lift+np.cumsum(np.sin(em)*d)*L;w=PROF[prof](t)*W/2*(1,1.05,1.12)[s.L]
        if prof not in('strap','spear'):w[0]=max(w[0],.10*W/2)
        if prof in('full','spoon') and s.L==1:w[-1]=W*.14
        if s.L==2:w[:]=[0,W*.56*(.8 if prof in('lance','strap','spear') else 1),0]
        q=np.linspace(-1,1,nu+1);ca,sa=np.cos(yaw),np.sin(yaw);o=V3(ca,0,sa);c=V3(-sa,0,ca);up=V3(0,1,0);ph=s.r.random()*T;G=np.zeros((nv+1,nu+1,3))
        for i in range(nv+1):
            if sweep:yy=yaw+sweep*t[i]**1.3;o=V3(np.cos(yy),0,np.sin(yy));c=V3(-np.sin(yy),0,np.cos(yy))
            n_=-o*np.sin(e[i])+up*np.cos(e[i]);j=1+(jag*((i%2)*2-1) if 0<i<nv else 0);tw=twist*t[i];cc=c*np.cos(tw)+n_*np.sin(tw);nn=n_*np.cos(tw)-c*np.sin(tw)
            for a,z in enumerate(q):G[i,a]=o*r[i]+up*y[i]+cc*z*w[i]*j+nn*(cup*w[i]*z*z*1.6+ruf*L*np.sin(rf*T*t[i]*.5+ph+z*1.7)*abs(z)**1.5*t[i])-(o*np.cos(e[i])+up*np.sin(e[i]))*notch*L*(1-abs(z))**1.2*(t[i]>.99)
        du=np.gradient(G,axis=1);dv=np.gradient(G,axis=0);N=np.cross(dv,du);N[-1]=N[-2];N=unit(N);m=nu+1;F=[f for i in range(nv) for a in range(nu) for f in([i*m+a,i*m+a+1,(i+1)*m+a+1],[i*m+a,(i+1)*m+a+1,(i+1)*m+a])]
        U=uv(cell,np.tile(q*(.5 if s.L<2 else .22)+.5,(nv+1,1)),np.repeat((t if s.L<2 else .28+.36*t)[:,None],nu+1,1)).reshape(-1,2);s.b[k].add(G.reshape(-1,3)@R.T+p,N.reshape(-1,3)@R.T,U,F)
    def rose(s,k,p,R,n,L,W,e0,e1,cell,phase=0,jit=.12,**kw):
        m=s.few(n,.75,.55) if n>6 else (n if n<5 or s.L<2 else 4);g=(n/m)**.8
        for i in range(m):s.petal(k,p,R,phase+(i+s.r.uniform(-.5,.5)*jit)/m*T,L*(1+s.r.uniform(-.5,.5)*jit),W*g,e0+s.r.normal()*jit*18,e1+s.r.normal()*jit*40,cell,**kw)
    def tube(s,k,C,r0,r1,cell,sides=(6,4,3),v=(0,1),u=(.2,.8),bulge=None):
        C=np.asarray(C,float);n=len(C)
        if s.L:keep=np.unique(np.linspace(0,n-1,(0,max(3,n//2),3)[s.L]).round().astype(int));t=np.linspace(0,1,n)[keep];C=C[keep]
        else:t=np.linspace(0,1,n)
        sd=sides[s.L];D=unit(np.gradient(C,axis=0));a=unit(np.cross(D[0],[.31,.17,1]));V=[];N=[];U=[]
        for i,c in enumerate(C):
            a=unit(a-D[i]*(a@D[i]));w=np.cross(D[i],a);rr=(r0+(r1-r0)*t[i])*(1,1.1,1.5)[s.L]*(bulge(t[i]) if bulge else 1)
            for j in range(sd+1):q=j/sd*T;d=a*np.cos(q)+w*np.sin(q);V.append(c+d*rr);N.append(d);U.append(uv(cell,u[0]+(u[1]-u[0])*abs(j/sd*2-1),v[0]+(v[1]-v[0])*t[i]))
        m=sd+1;s.b[k].add(V,N,U,[f for i in range(len(C)-1) for j in range(sd) for f in([i*m+j,i*m+j+1,(i+1)*m+j+1],[i*m+j,(i+1)*m+j+1,(i+1)*m+j])])
    def lathe(s,k,p,R,prof,cell,sides=(10,6,3),v=(0,1),lobes=0,lobe=0,twist=0,urep=1,fl=0):  # prof: (radius, height along the axis); lobes cut the last ring into lips
        pr=np.array(prof,float);
        if s.L and len(pr)>3:pr=pr[np.unique(np.linspace(0,len(pr)-1,(0,4,3)[s.L]).round().astype(int))]
        sd=sides[s.L]
        if lobes:sd=lobes*((3 if lobes>4 else 2),1 if 0 else 2,1)[s.L] if s.L<2 else 3
        t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pr,axis=0),axis=1))];t/=t[-1];A=np.arange(sd+1)/sd*T;V=[];U=[]
        for i,(r_,y) in enumerate(pr):
            for j,a in enumerate(A):
                z=0;rr=r_
                if lobes:c=.5+.5*np.cos(a*lobes);f=np.clip((t[i]-.55)/.45,0,1)**2;z=lobe*(c-.5)*f*2;rr=r_*(1+fl*c*f);uu=abs((a*lobes/T)%1*2-1) if s.L<2 else .5+.3*(j%2)
                else:uu=(j/sd*urep)%1.0001 if urep>1 else .5+.45*np.sin(a)
                q=a+twist*t[i];V.append([np.cos(q)*rr,y+z,np.sin(q)*rr]);U.append(uv(cell,uu,v[0]+(v[1]-v[0])*t[i]))
        m=sd+1;G=np.array(V).reshape(len(pr),m,3);du=np.gradient(G,axis=1);du[:,0]=du[:,-1]=G[:,1]-G[:,-2];dv=np.gradient(G,axis=0);N=np.cross(dv,du);N=unit(N+1e-9);mid=G.mean((0,1));o=G-mid
        for i in range(len(pr)):
            if pr[i][0]<1e-3:N[i]=V3(0,1 if pr[i][1]>mid[1] else -1,0)
        if (N*o).sum()<0:
            N=-N
            for i in range(len(pr)):
                if pr[i][0]<1e-3:N[i]=-N[i]
        s.b[k].add(G.reshape(-1,3)@R.T+p,N.reshape(-1,3)@R.T,U,[f for i in range(len(pr)-1) for j in range(sd) for f in([i*m+j,i*m+j+1,(i+1)*m+j+1],[i*m+j,(i+1)*m+j+1,(i+1)*m+j])])
    def ball(s,k,p,r,cell,sq=1.,R=np.eye(3),n=5,sides=(8,5,3)):
        n=(n,3,2)[s.L];a=np.linspace(-np.pi/2,np.pi/2,n+1);s.lathe(k,p,R,[(r*np.cos(x) if 0<i<n else 0,r*sq*np.sin(x)) for i,x in enumerate(a)],cell,sides)
    def hair(s,k,a,b,w0,w1,cell,bend=0,v=(0,1)):
        if s.L==2:return       # a thread: three sides, tapering
        a,b=V3(*a),V3(*b);m=(a+b)/2+V3(0,bend,0);s.tube(k,[a,b] if not bend or s.L else smooth([a,m,b],4),w0,w1,cell,(3,3,3),v)
    def stalk(s,a,b,bow,r0,r1,cell='L_green',n=7,k='Stem',sides=(6,4,3)):
        a,b=V3(*a),V3(*b);C=smooth([a,a*.55+b*.45+V3(*bow),b],n);s.tube(k,C,r0*.78,r1*.74,cell,sides,(.1,.9),(.15,.45));return C,unit(C[-1]-C[-2])
    def crook(s,root,top,out,yaw,drop,r0,r1,cell='L_green',n=15,sides=(6,4,3)):  # rises, bows over and hangs; gives its end
        o=V3(np.cos(yaw),0,np.sin(yaw));root=V3(*root);C=smooth([root,root+V3(0,top*.55,0)+o*out*.08,root+V3(0,top*.93,0)+o*out*.3,root+V3(0,top,0)+o*out*.62,root+V3(0,top-drop*.3,0)+o*out*.93,root+V3(0,top-drop,0)+o*out],n);s.tube('Stem',C,r0*.8,r1*.8,cell,sides,(.1,.9),(.15,.45));return C[-1]
    def leaves(s,n,L,W,e0,e1,cell,phase=0,r0=.03,jit=.25,p=(0,0,0),**kw):s.rose('Stem',V3(*p),np.eye(3),n,L,W,e0,e1,cell,phase,jit,r0=r0,**kw)
    def out(s):return {k:m for k,b in s.b.items() if (m:=b.out())}
UP=np.eye(3)
def on(C,t):i=t*(len(C)-1);a=min(int(i),len(C)-2);return C[a]+(C[a+1]-C[a])*(i-a)
# ------------------------------------------------------------ the fifteen flowers of the areas
def WaysideMarigold(s):
    for i,(x,z,h,sc,y) in enumerate([(.04,0,2.35,1.05,.9),(-.36,.10,1.78,.85,2.6),(.38,.16,1.50,.80,.3),(.08,-.34,1.95,.7,-1.4)]):
        C,d=s.stalk((x*.15,0,z*.15),(x,h,z),(x*.05,0,z*.1),.05,.032);ax=unit(V3(x*.6,1,z*.6+.55)+.25*V3(np.cos(y),0,np.sin(y)));R=frame(ax,y);p=C[-1]
        s.lathe('Stem',p-ax*.09*sc,R,[(.03,0),(.10*sc,.03),(.13*sc,.10*sc)],'L_green',(7,5,3))
        for n,L,e,lf in((13,.44,2,0),(11,.35,20,.02),(9,.23,42,.045)) if s.L<2 else ((9,.44,6,0),(6,.28,35,.03)):s.rose('Bloom',p,R,n,L*sc,L*sc*.46,e+10,e-14,'mar',n*.3,.10,prof='spoon',cup=.22,r0=.055*sc,lift=lf*sc,notch=.10,nu=2,nv=4)
        s.ball('Heart',p+ax*.07*sc,.125*sc,'seed',.62,R)
        for q in range(s.few(11,0,0)):a=q*T/11;s.hair('Heart',p+R@V3(np.cos(a)*.10*sc,.08*sc,np.sin(a)*.10*sc),p+R@V3(np.cos(a)*.15*sc,.17*sc,np.sin(a)*.15*sc),.012,.018,'gold')
        for t,a in((.35,y+2),(.62,y-1)):s.petal('Stem',on(C,t),UP,a,.42*sc,.13,48,-15,'L_green',cup=.35,nu=2,nv=4)
    s.leaves(8,.72,.22,52,-28,'L_green',prof='lance',cup=.3,nv=6)
def Rainbell(s):
    for i,(y,h,o,n) in enumerate([(.4,2.45,.85,6),(2.5,2.05,.75,5),(4.5,1.75,.66,4)]):
        q=V3(np.cos(y),0,np.sin(y));root=q*.05;C=smooth([root,root+V3(0,h*.5,0)+q*o*.05,root+V3(0,h*.88,0)+q*o*.28,root+V3(0,h,0)+q*o*.62,root+V3(0,h*.95,0)+q*o*1.0],13);s.tube('Stem',C,.04,.016,'L_dark',(6,4,3),(.1,.9),(.15,.45))
        m=s.few(n,1,.7)
        for j in range(m):
            t=.50+.50*j/(m-1);c=on(C,t);sd=(j%2*2-1)*.14*(1-.6*(t>.97));g=np.cross(q,[0,1,0]);e=c+g*sd+V3(0,-.13,0);s.hair('Stem',c,e,.014,.012,'L_dark');sc=1.12-.42*(t-.5)/.5;ax=unit(V3(0,-1,0)+g*sd*1.1+q*.12);R=frame(ax,j)
            s.lathe('Bloom',e-ax*.01,R,[(.012,0),(.075*sc,.03*sc),(.120*sc,.14*sc),(.145*sc,.30*sc),(.235*sc,.39*sc)],'rain',lobes=5,lobe=.065*sc,fl=.16)
            if s.L<2:s.rose('Stem',e,R,5,.11*sc,.05,60,65,'L_dark',nu=1,nv=2)
            s.ball('Heart',e+ax*.40*sc,.042*sc,'dew',1.25,R,4,(6,4,3));s.L<2 and s.hair('Heart',e+ax*.1,e+ax*.37*sc,.008,.008,'straw')
    s.leaves(9,1.0,.085,70,-20,'L_dark',prof='strap',cup=.3,nu=2,nv=6)
def Stormthrift(s):
    w=V3(1,0,.25);n=s.few(80,.5,.16)
    for i in range(n):a=i*2.4;s.petal('Stem',V3(np.cos(a),0,np.sin(a))*.34*(i/n)**.5,UP,a*.35+s.r.normal()*.9 if i%3 else s.r.normal()*.5,s.r.uniform(.5,.95),.06*(80/n)**.5,78,0,'L_blue','spear',.2,nu=1,nv=3)
    for i,(x,z,h,sc) in enumerate([(.0,0,1.95,1.1),(-.33,.22,1.55,.95),(.30,.28,1.35,.9),(.34,-.24,1.68,.85),(-.28,-.26,1.25,.8),(.05,.42,1.05,.72),(-.52,-.05,.95,.7),(.55,.02,1.12,.66)]):
        b=V3(x*.4,0,z*.4);p=V3(x,h,z)+w*.28*h/1.9;C,d=s.stalk(b,p,-w*.05*h,.03,.022,'L_blue',6,sides=(5,3,3));R=frame(unit(V3(.35,1,.2)),i);m=s.few(24,.5,.2)
        s.ball('Heart',p,.13*sc,'seed',.9,R,4,(6,5,3));
        for j in range(m):
            f=(j+.5)/m;y=1-1.25*f;rr=np.sqrt(max(0,1-y*y));a=j*2.39996;o=R@V3(np.cos(a)*rr,y,np.sin(a)*rr);S_=frame(o,j);q=p+o*.19*sc*V3(1,.72,1)
            if s.L==0:s.rose('Bloom',q,S_,5,.115*sc,.09*sc,38,4,'thr',j,.1,prof='full',cup=.15,nu=1,nv=2)
            else:
                c=.135*sc*(1.05 if s.L==1 else 1.35);V=np.array([[np.cos(k*T/5)*c,.02,np.sin(k*T/5)*c] for k in range(5)]+[[0,-.03,0]]);s.b['Bloom'].add(V@S_.T+q,[unit(o)]*6,uv('thr',.5,np.r_[[.9]*5,.2]),[[k,(k+1)%5,5] for k in range(5)] if s.L==1 else [[0,1,3],[1,2,3],[3,4,0]])
def WineIris(s):
    for y,n in((.25,7),(.25+np.pi,6)):
        for i in range(n):s.petal('Stem',V3(np.cos(y)*.05*i,0,np.sin(y)*.05*i),UP,y+s.r.normal()*.12,1.95-.17*i+s.r.uniform(-.1,.1),.15,88-7*i,62-15*i,'L_blue','spear',.25,nu=2,nv=6,pw=2.2)
    for i,(x,z,h,sc,yw) in enumerate([(.02,.0,2.45,1.1,.5),(-.42,.12,1.9,.95,1.6),(.40,.15,1.55,.85,2.7)]):
        C,d=s.stalk((x*.2,0,z*.2),(x,h,z),(x*.02,0,0),.05,.04,'L_blue');p=C[-1]+V3(0,.06,0)
        s.ball('Stem',p-V3(0,.1,0),.065*sc,'bud',1.9)
        for j in range(3):
            a=yw+j*T/3;s.petal('Bloom',p,UP,a,.72*sc,.44*sc,38,-98,'fall','spoon',-.12,.035,4,pw=.85,nu=4,nv=8);s.petal('Bloom',p,UP,a+T/6,.60*sc,.36*sc,58,116,'std','spoon',.42,.03,3,nu=4,nv=7)
            s.petal('Bloom',p+V3(0,.03,0),UP,a,.27*sc,.12*sc,48,8,'std','full',-.3,nu=2,nv=3)
            o=V3(np.cos(a),0,np.sin(a))
            for q in range(s.few(8,.4,0) if s.L<2 else 0):t=.05+.032*q;yy=.06+t*.62-t*t*1.7;s.hair('Heart',p+o*t*sc+V3(0,yy,0)*sc,p+o*(t+.03)*sc+V3(0,yy+.06,0)*sc,.02,.012,'gold')
        for t in(.45,.8):s.petal('Stem',on(C,t),UP,yw+t*7,.42,.11,80,60,'L_blue','spear',.5,nu=2,nv=3)
    C,d=s.stalk((.05,0,-.08),(.16,2.0,-.34),(0,0,0),.04,.03,'L_blue');s.lathe('Bloom',C[-1],frame(d),[(.04,-.05),(.085,.1),(.07,.24),(0,.42)],'std',(7,5,3),twist=1.5)
def VintnersThistle(s):
    for i,(x,z,h,sc,y) in enumerate([(.02,0,2.25,1.15,0),(-.42,.18,1.72,.9,2.4),(.40,.22,1.42,.8,.6),(.22,-.34,1.85,.72,5)]):
        C,d=s.stalk((x*.1,0,z*.1),(x,h,z),(0,0,0),.055,.045,'L_thorn');ax=unit(V3(x*.5,1,z*.5+.15));R=frame(ax,y);p=C[-1]
        s.ball('Heart',p+ax*.13*sc,.20*sc,'scale',.95,R,6,(10,6,4))
        for k in range(s.few(5,.6,0) if s.L<2 else 0):
            t=-.75+k*(1.35/s.few(5,.6))
            m=s.few(11,.7)
            for j in range(m):a=(j+k*.5)/m*T;c=np.cos(t);s.petal('Heart',p+ax*.13*sc+R@V3(np.cos(a)*c*.19,np.sin(t)*.18,np.sin(a)*c*.19)*sc,R,a,.15*sc,.075*sc,50+t*22,8+t*10,'L_thorn','spear',.2,nu=1,nv=2)
        m=s.few(70,.5,.22)
        for j in range(m):
            f=(j+.5)/m;a=j*2.39996;e=88-62*f**.9;s.petal('Bloom',p+ax*.27*sc+R@V3(np.cos(a),0,np.sin(a))*.10*sc*f**.5,R,a,(.40+.06*s.r.random())*sc*(1-.12*f),.05*sc*(70/m)**.5,e+6,e-12*f,'brush','strap',.1,nu=1,nv=2 if s.L==0 else 1)
        for t,a in((.28,y+1),(.5,y+3.3),(.72,y+5.2)):s.petal('Stem',on(C,t),UP,a,.58*sc,.22*sc,50,-30,'L_thorn','lance',.35,.05,7,jag=.5 if s.L==0 else .0,nu=2,nv=9)
    s.leaves(8,.95,.34,42,-30,'L_thorn',prof='lance',cup=.3,ruf=.04,rf=8,jag=.5 if s.L==0 else 0,nu=2,nv=11)
def AranyisLantern(s):
    for i,(y,top,out,sc) in enumerate([(1.3,2.45,.52,1.15),(3.5,1.95,.55,1.0),(5.6,1.62,.62,.92),(.2,1.28,.50,.7)]):
        e=s.crook((np.cos(y)*.05,0,np.sin(y)*.05),top,out,y,.36,.05,.024,'L_dark',22);ax=V3(0,-1,0);R=frame(ax,y)
        s.rose('Stem',e,R,5,.17*sc,.10*sc,14,70,'L_dark',nu=2,nv=3,cup=.2)
        n=(8,8,6)[s.L]
        for j in range(n):s.petal('Bloom',e,R,j/n*T,.80*sc,.25*sc,-4,148,'lan','oval',-.16,nu=3,nv=9,pw=.9,r0=.01)   # ribs of a closed paper lantern, open below
        s.ball('Heart',e+ax*.31*sc,.175*sc,'gold',1.25,R)
        for j in range(s.few(5,.6,0) if s.L<2 else 0):a=j*T/5;s.hair('Heart',e+ax*.36*sc,e+ax*.60*sc+V3(np.cos(a),0,np.sin(a))*.06*sc,.008,.018,'gold')
    s.leaves(5,1.0,.52,48,-22,'L_dark',prof='full',cup=.22,ruf=.012,nu=4,nv=7)
def Bonebell(s):
    for i in range(5):                                # bent stems, the bells hang free below them
        y=i*2.4+.5;h=1.98-.17*i;o=.46+.06*i;q=V3(np.cos(y),0,np.sin(y));g=np.cross(q,[0,1,0]);C=smooth([q*.05,q*(.05+o*.16)+V3(0,h*.55,0),q*(.05+o*.48)+V3(0,h*.90,0),q*(.05+o)+V3(0,h,0),q*(.05+o*1.5)+V3(0,h*.93,0)],14);s.tube('Stem',C,.032,.012,'L_dead',(5,3,3),(.1,.9),(.15,.45));m=s.few(6,1,.7)
        for j in range(m):
            t=.56+.44*j/(m-1);c=on(C,t);sd=(j%2*2-1)*(1-.8*(j==m-1));sc=(1.65-.65*(t-.56)/.44)*(1,1.1,1.35)[s.L];e=c+g*.075*sd*sc+V3(0,-.07*sc,0);s.hair('Stem',c,e,.010,.009,'L_dead');ax=unit(V3(0,-1,0)+g*sd*.35+q*.12);R=frame(ax,j)
            s.lathe('Bloom',e,R,[(.01,0),(.072*sc,.05*sc),(.055*sc,.14*sc),(.074*sc,.178*sc)],'bone',lobes=4,lobe=.022*sc,fl=.10) if s.L<2 else s.lathe('Bloom',e,R,[(.01,0),(.08*sc,.06*sc),(.06*sc,.18*sc)],'bone',(4,4,3))
            s.hair('Heart',e+ax*.1*sc,e+ax*.235*sc,.011,.016,'seed')
        for j in range(s.few(13,.5,.2)):s.petal('Stem',on(C,.04+.030*j*(13/s.few(13,.5,.2))),UP,j*2.4,.20,.042,55,20,'L_dark','spear',nu=1,nv=1)
    s.leaves(12,.50,.07,60,10,'L_dark',prof='spear',nu=1,nv=2)
def Saltstar(s):
    for n,L,e,l in((9,.62,14,.02),(8,.48,38,.05),(6,.32,62,.08)) if s.L<2 else ((7,.6,22,.02),):s.leaves(n,L,.24,e,e-4,'L_silver',n,.02,.15,(0,l,0),prof='spoon',cup=.5,nu=3,nv=5)
    for i,(y,o,h,sc) in enumerate([(1.4,.06,1.15,1.15),(3.0,.34,.82,.95),(4.8,.38,.92,.9),(.1,.40,.72,.85),(5.9,.10,.62,.7)]):
        q=V3(np.cos(y),0,np.sin(y));C,d=s.stalk(q*.04,q*o+V3(0,h,0),(0,0,0),.035,.026,'L_silver',5,sides=(5,3,3));R=frame(unit(q*.6+V3(0,1,.35)),y);p=C[-1]
        s.rose('Bloom',p,R,6,.43*sc,.155*sc,24,-8,'salt',0,.05,prof='lance',cup=.45,nu=2,nv=5);s.rose('Bloom',p,R,6,.27*sc,.085*sc,48,22,'salt',T/12,.05,prof='lance',cup=.4,lift=.01,nu=2,nv=3) if s.L<2 else 0
        s.ball('Heart',p+R[:,1]*.05*sc,.065*sc,'gold',.8,R)
        for j in range(s.few(6,0,0)):a=j*T/6;s.hair('Heart',p+R@V3(0,.05,0)*sc,p+R@V3(np.cos(a)*.11,.17,np.sin(a)*.11)*sc,.008,.018,'gold')
    for i in range(0 if s.L>1 else 7):                # grains of salt on the sand round its foot
        a=i*2.4+1;p=V3(np.cos(a),0,np.sin(a))*s.r.uniform(.45,.72);h=s.r.uniform(.05,.13);s.lathe('Bloom',p,frame(V3(s.r.normal()*.3,1,s.r.normal()*.3),i),[(h*.6,-.02),(h*.6,h),(0,h*1.5)],'pearl',(4,4,3))
def Frostcap(s):
    s.leaves(11,.55,.15,38,-12,'L_silver',prof='lance',cup=.35,nu=2,nv=4)
    for i,(y,o,h,sc) in enumerate([(1.5,.04,1.35,1.2),(2.9,.34,.98,.95),(5.3,.36,1.08,.92),(.3,.42,.74,.85),(4.0,.40,.66,.72)]):
        q=V3(np.cos(y),0,np.sin(y));C,d=s.stalk(q*.05,q*o+V3(0,h,0),(0,0,0),.04,.035,'L_silver',5,sides=(6,4,3));R=frame(unit(q*.45+V3(0,1,.45)),y);p=C[-1]
        for n,L,W,e,l in((9,.40,.25,-4,0),(7,.31,.22,14,.04),(5,.20,.17,34,.07)) if s.L<2 else ((7,.42,.26,8,0),):s.rose('Bloom',p,R,n,L*sc,W*sc,e+14,e-22,'frost',n*.5,.18,prof='oval',cup=-.30,lift=l*sc,nu=2,nv=4)
        for j in range(6 if s.L<2 else 1):a=j*T/5;k=0 if j==5 or s.L>1 else .085;s.ball('Heart',p+R@V3(np.cos(a)*k,.085,np.sin(a)*k)*sc,(.066 if s.L<2 else .13)*sc,'gold',.85,R,4,(6,4,3))
        if s.L<2:
            for t in(.35,.65):s.petal('Stem',on(C,t),UP,y+t*9,.24*sc,.08,55,20,'L_silver','lance',.3,nu=1,nv=3)
def rosehead(s,p,R,sc,cell,open_=1.,k='Bloom'):
    for i,(n,L,W,e0,e1,l) in enumerate([(6,.50,.46,30,-32,0),(5,.44,.44,52,-2,.03),(5,.38,.38,68,44,.05),(4,.30,.32,80,78,.07),(3,.24,.26,88,108,.09)] if s.L==0 else [(5,.50,.54,32,-25,0),(4,.42,.46,58,16,.03),(3,.30,.36,80,80,.06)] if s.L==1 else [(4,.50,.56,26,0,0),(3,.36,.40,75,70,.05)]):
        q=(1-open_)*(3-min(i,3))*22;s.rose(k,p,R,n,L*sc,W*sc,e0+q,e1+q*1.3,cell,i*1.1,.10,prof='full',cup=.30,ruf=.03,rf=2,r0=(.05-.008*i)*sc,lift=l*sc,nu=3,nv=5)
def Duskrose(s):
    def head(p,d,sc,o):
        R=frame(d,sc*7);s.rose('Stem',p,R,5,.30*sc,.10*sc,5,-45,'L_dark',nu=2,nv=3,cup=.3);s.ball('Stem',p-R[:,1]*.04,.075*sc,'bud',1.1);rosehead(s,p,R,sc,'dusk',o)
        for j in range(s.few(7,.5,0) if o>.8 and s.L<2 else 0):a=j*T/7;s.hair('Heart',p+R@V3(0,.12,0)*sc,p+R@V3(np.cos(a)*.07,.33,np.sin(a)*.07)*sc,.008,.02,'gold')
        if o>.8 and s.L==2:s.ball('Heart',p+R@V3(0,.25,0)*sc,.06,'gold')
    C,d=s.stalk((0,0,0),(.10,2.12,.10),(-.16,0,-.04),.06,.042,'L_dark',11);head(C[-1],unit(V3(.15,1,.62)),1.22,1)
    A,d2=s.stalk(on(C,.45),(-.48,1.72,.24),(-.10,-.1,0),.042,.032,'L_dark',7);head(A[-1],unit(V3(-.4,1,.5)),.85,.85)
    D,d3=s.stalk(on(C,.30),(.48,1.32,.22),(.08,-.1,0),.038,.028,'L_dark',7);head(D[-1],unit(V3(.4,1,.3)),.62,.25)
    for c,t,a in((C,.14,0),(C,.26,2.2),(C,.56,4.2),(C,.74,.9),(A,.45,3.4),(D,.5,.3),(C,.05,3.6),(C,.1,5.2)):
        p=on(c,t)
        for j,(da,l) in enumerate([(0,.42),(.95,.32),(-.95,.32)] if s.L<2 else [(0,.5)]):s.petal('Stem',p+V3(np.cos(a),.2,np.sin(a))*(.14 if j==0 else .06),UP,a+da,l,l*.62,28,-28,'L_dark','full' if 0 else 'oval',.2,nu=3,nv=5)
        if s.L<2:s.hair('Stem',p,p+V3(np.cos(a),.2,np.sin(a))*.16,.014,.012,'L_dark')
    for j in range(s.few(13,0,0)):t=.08+.065*j;a=j*2.4;p=on(C,t);s.hair('Stem',p,p+V3(np.cos(a)*.12,.05,np.sin(a)*.12),.022,.001,'sap')
def mound(s,c,w,h,seed,nx=9):
    nx=(7,5,2)[s.L];na=(14,10,5)[s.L];r=np.random.default_rng(seed);k=r.normal(size=(5,2))*3;ph=r.uniform(0,6,5);f=lambda x,z:sum(np.sin(x*a+z*b+p)*.055 for (a,b),p in zip(k,ph));V=[];N=[];U=[]
    for i in range(nx+1):
        t=i/nx*1.62
        for j in range(na+1):a=j/na*T;d=V3(np.sin(t)*np.cos(a),np.cos(t),np.sin(t)*np.sin(a));g=1+f(d[0]*1.3,d[2]*1.3);V.append(V3(*c)+d*V3(w/2,h,w/2)*g);N.append(d/V3(w/2,h,w/2));U.append(uv('moss',.5+.46*np.sin(t)*np.cos(a),.5+.46*np.sin(t)*np.sin(a)))
    m=na+1;s.b['Stem'].add(V,N,U,[q for i in range(nx) for j in range(na) for q in([i*m+j,i*m+j+1,(i+1)*m+j+1],[i*m+j,(i+1)*m+j+1,(i+1)*m+j])]);return V,N
def Feymoss(s):
    Q=[((0,0,0),1.15,.62,1),((.55,0,.30),.80,.40,2),((-.55,0,.22),.72,.36,3),((.10,0,-.52),.85,.42,4),((-.12,0,.62),.60,.26,5)];al=[]
    for c,w,h,sd in Q:V,N=mound(s,c,w,h,sd);al+=[(v,unit(n)) for v,n in zip(V,N) if v[1]>.07]
    for i in range(s.few(420,.2,0) if s.L<2 else 0):
        v,n=al[s.r.integers(len(al))];v=v+s.r.normal(size=3)*.03;R=frame(unit(n+V3(0,.6,0)),i);s.petal('Stem',v-n*.02,R,i*2.4,s.r.uniform(.10,.19),.055*(1 if s.L==0 else 2),70,30,'L_green','spear',nu=1,nv=1)
    tp=[q for q in al if q[1][1]>.35]
    for i in range(s.few(24,.6,.3)):                 # thin threads with a closed, shining cap
        v,n=tp[(i*37)%len(tp)];a=i*2.4;h=s.r.uniform(.34,.85)*(1.3 if v[1]>.4 else .95);e=v+V3(np.cos(a)*.13,h,np.sin(a)*.13);C=s.stalk(v,e,(0,.05,0),.011,.009,'moss',5,'Bloom',(3,3,3))[0];sc=s.r.uniform(.6,.95)*(1,1.1,1.8)[s.L];ax=unit(V3(np.cos(a)*.6,-.7,np.sin(a)*.6));s.lathe('Heart',C[-1]-ax*.03,frame(ax),[(0,-.01),(.045*sc,.03*sc),(.055*sc,.085*sc),(.03*sc,.14*sc),(0,.18*sc)],'dew',(6,4,3))
    for i in range(4 if s.L<2 else 2):                # fern heads still rolled up
        a=i*1.7+.5;b=V3(np.cos(a)*.42,.15,np.sin(a)*.42);o=V3(np.cos(a),0,np.sin(a));h=.62+.13*i;K=[b,b+V3(0,h*.6,0)+o*.03]+[b+V3(0,h,0)+o*.13+(.13-.018*k)*(-o*np.cos(k*.75)+V3(0,1,0)*np.sin(k*.75)) for k in range(7)];s.tube('Bloom',smooth(K,15),.032,.016,'moss',(5,4,3),(.5,1))
def Ashbloom(s):
    for i,(y,top,out,sc) in enumerate([(.9,2.45,.72,1.2),(2.9,1.95,.62,1.0),(5.0,1.5,.58,.85)]):
        e=s.crook((np.cos(y)*.04,0,np.sin(y)*.04),top,out,y,.28,.055,.03,'L_ash',22);o=V3(np.cos(y),0,np.sin(y));ax=unit(o*.62+V3(0,-.8,0));R=frame(ax,y);p=e
        s.lathe('Bloom',p-ax*.03,R,[(.03,0),(.055*sc,.06*sc),(.085*sc,.17*sc)],'ash',(6,5,3),(0,.25))
        s.rose('Bloom',p+ax*.13*sc,R,6,.72*sc,.24*sc,76,-62,'ash',0,.06,prof='lance',cup=.3,ruf=.03,rf=3,r0=.05*sc,pw=1.5,nu=3,nv=8)
        for j in range(s.few(7,.6,.3)):a=j*T/7;q=R@V3(np.cos(a)*.15,.62,np.sin(a)*.15)*sc;s.hair('Heart',p+ax*.12*sc,p+q,.012,.011,'sap');s.ball('Heart',p+q,.035*sc*(1,1.1,1.6)[s.L],'sap',1.5,R,4,(5,4,3))
        s.ball('Heart',p+ax*.20*sc,.07*sc,'sap',1.3,R,4)
        s.petal('Stem',V3(np.cos(y)*.06,top*.45,np.sin(y)*.06),UP,y+2.4,.5,.13,45,-50,'L_ash','lance',.3,nu=2,nv=5)
    s.leaves(7,.95,.17,48,-42,'L_ash',prof='lance',cup=.35,twist=.5,nu=2,nv=7)
    for i in range(0 if s.L>1 else 4):a=i*1.6+.4;s.petal('Bloom',V3(np.cos(a)*.6,.02,np.sin(a)*.5),UP,a*3,.24,.12,6,12,'ash','lance',.4,nu=2,nv=3)  # fallen petals
def SerpentsSap(s):
    def coil(t,f=0):a=t*T*2.35+f;r=.44*(1-t)**.8+.10;return V3(np.cos(a)*r,.05+2.15*t**1.05,np.sin(a)*r)
    C=np.array([coil(t) for t in np.linspace(0,1,34)]);h=C[-1];C=np.r_[C,[h+V3(.03,.14,.16),h+V3(.02,.17,.34),h+V3(0,.06,.46)]]
    if s.L:C=C[::(1,2,4)[s.L]]
    n=len(C);sd=(7,4,3)[s.L];L0=s.L;s.L=0;s.tube('Stem',C,.085 if L0<2 else .1,.03,'L_swamp',(sd,)*3,(0,1),(.05,.95));s.L=L0
    if s.L<2:D=np.array([coil(t,2.6)*V3(1.15,.62,1.15) for t in np.linspace(0,1,20)]);s.tube('Stem',D,.045,.014,'L_swamp',(5,3,3))
    for i,(t,sc) in enumerate([(.98,1.15),(.72,1.0),(.52,.95),(.34,.9),(.17,.8)][:5 if s.L<2 else 4]):
        p=on(C,t);o=unit(p*V3(1,0,1)+V3(0,0,.1)) if i else V3(0,0,1);ax=unit(o+V3(0,.30,0) if i else V3(0,-.1,1));e=p+ax*.14;s.hair('Stem',p,e,.03,.03,'L_swamp');R=frame(ax,i)
        s.lathe('Bloom',e,R,[(.028,0),(.05*sc,.10*sc),(.085*sc,.24*sc),(.14*sc,.34*sc)],'serp',(8,5,4),(0,.45));s.rose('Bloom',e+ax*.30*sc,R,5,.34*sc,.26*sc,52,-46,'serp',0,.06,prof='full',cup=.15,ruf=.035,r0=.11*sc,nu=3,nv=5)
        s.hair('Heart',e+ax*.2*sc,e+ax*.56*sc,.022,.016,'sap');s.ball('Heart',e+ax*.58*sc,.045*sc,'sap',1.2,R,4)
        if s.L<2 or i<2:b=e+ax*.44*sc+V3(0,-.33*sc,0);s.lathe('Heart',b,UP,[(0,-.085),(.034,-.03),(.026,.02),(0,.10)],'straw',(6,4,3))   # a drop of sap
        a=np.arctan2(ax[2],ax[0]);
        for da in(1.0,-1.0):s.petal('Stem',p,UP,a+da,.42*sc,.27*sc,38,-45,'L_swamp','full',.2,nu=3,nv=5)
    for i in range(0 if s.L>1 else 3):t=.25+.27*i;p=on(C,t);a=i*2+1;K=[p+V3(np.cos(a)*(.06+.03*k),.02*k,np.sin(a)*(.06+.03*k))+.07*np.exp(-k*.12)*V3(np.cos(k*.9),np.sin(k*.9),0) for k in range(12)];s.tube('Stem',np.array(K),.012,.006,'L_fresh',(3,3,3))
    s.leaves(6,.66,.36,26,-22,'L_swamp',prof='full',cup=.2,nu=3,nv=5)
def FellLantern(s):
    for i,(y,top,out,sc) in enumerate([(1.1,2.5,.42,1.2),(3.3,1.85,.58,1.0),(5.3,1.45,.60,.85)]):
        e=s.crook((np.cos(y)*.05,0,np.sin(y)*.05),top,out,y,.30,.05,.022,'L_swamp',22);ax=V3(0,-1,0);R=frame(ax,y)
        s.lathe('Heart',e+ax*.03,R,[(.02,0),(.11*sc,.08*sc),(.165*sc,.22*sc),(.15*sc,.36*sc),(.07*sc,.47*sc),(0,.53*sc)],'pearl',(10,6,4))
        for j in range(6):s.petal('Bloom',e,R,j/6*T,1.0*sc,.155*sc,2,112,'fell','lance',-.2,nu=2,nv=9,pw=.55,r0=.02,twist=.35)     # a cage of pale ribs, its tips flaring out below
        s.rose('Bloom',e,R,6,.30*sc,.12*sc,-10,40,'fell',T/12,.1,prof='lance',nu=2,nv=3) if s.L<2 else 0
    s.leaves(9,1.05,.15,55,-50,'L_swamp',prof='lance',cup=.35,twist=.6,nu=2,nv=7)
def lilyhead(s,p,R,sc,cell,e1,hc,W=.27,st=6,sl=.52,tip='gold',L=.74,ruf=.025,thr=.16):
    s.lathe('Bloom',p,R,[(.03*sc,0),(.05*sc,.08*sc),(.09*sc,thr*sc+.02)],cell,(6,5,3),(0,.18))
    s.rose('Bloom',p+R[:,1]*thr*sc*.7,R,3,L*sc,W*1.15*sc,68,e1,cell,0,.05,prof='oval',cup=.28,ruf=ruf,r0=.05*sc,pw=1.3,nu=4,nv=8);s.rose('Bloom',p+R[:,1]*thr*sc*.6,R,3,L*.97*sc,W*.86*sc,62,e1-8,cell,T/6,.05,prof='lance',cup=.3,r0=.055*sc,pw=1.3,nu=4,nv=8)
    for j in range(s.few(st,.7,.5)):a=(j+.5)*T/st;q=R@V3(np.cos(a)*.17,sl,np.sin(a)*.17)*sc;s.hair('Heart',p+R[:,1]*.12*sc,p+q,.012*sc,.010*sc,hc,.0 if s.L else .02);s.ball('Heart',p+q,.03*sc*(1,1.2,1.8)[s.L],tip,1.9,frame(V3(-np.sin(a),.2,np.cos(a))),4,(5,4,3))
    s.hair('Heart',p+R[:,1]*.1*sc,p+R[:,1]*(sl+.13)*sc,.016*sc,.012*sc,hc)
def BloomdustLily(s):
    for i,(x,z,h,sc) in enumerate([(.03,.05,2.25,1.25),(-.45,.12,1.65,.98),(.42,.12,1.32,.85)]):
        C,d=s.stalk((x*.1,0,z*.1),(x,h,z),(x*.1,0,0),.055,.045,'L_green');R=frame(unit(V3(x*.8,1,.75)),i*1.3);lilyhead(s,C[-1],R,sc,'dust',-38,'straw',.30,7)
        for j in range(s.few(7,.6,.4)):t=.25+.65*j/s.few(7,.6,.4);s.petal('Stem',on(C,t),UP,j*2.4+i,.46*(1.2-.4*t),.12,40,-32,'L_green','lance',.3,nu=2,nv=4)
        if s.L==0:                                    # bloomdust lies on and about the petals
            for j in range(16):a=j*2.4;q=C[-1]+R@V3(np.cos(a)*(.12+.02*j),.34+.14*np.sin(j*1.9)+.015*j,np.sin(a)*(.12+.02*j))*sc;s.ball('Heart',q,.014,'gold',1,UP,2,(4,3,3))
    C,d=s.stalk((.0,0,-.06),(.12,1.85,-.38),(0,0,-.04),.045,.03,'L_green');s.lathe('Bloom',C[-1],frame(V3(.1,1,-.3)),[(.03,-.02),(.085,.14),(.075,.32),(0,.52)],'dust',(6,5,3))
    s.leaves(8,.85,.20,50,-35,'L_green',prof='lance',cup=.3,nu=2,nv=6)
# ------------------------------------------------------------ the seven rare blooms
def LedgerLily(s):
    C,d=s.stalk((0,0,0),(.06,2.42,.06),(-.12,0,-.02),.062,.045,'L_ink',11);lilyhead(s,C[-1],frame(unit(V3(.05,1,.60)),.5),1.5,'led',-46,'ink',.25,6,.60,'ink',.78,.015,.2)
    A,d=s.stalk(on(C,.58),(-.36,2.05,.16),(-.08,-.06,0),.036,.028,'L_ink',6);lilyhead(s,A[-1],frame(unit(V3(-.75,1,.4)),1),.68,'led',15,'ink',.27,6,.5,'ink',.72,.01,.2)
    D,d=s.stalk(on(C,.70),(.32,2.25,-.10),(.06,-.06,0),.032,.024,'L_ink',6);s.lathe('Bloom',D[-1],frame(V3(.35,1,0)),[(.028,-.02),(.07,.12),(.06,.28),(0,.46)],'led',(6,5,3))
    for j in range(s.few(12,.6,.4)):t=.10+.78*j/s.few(12,.6,.4);s.petal('Stem',on(C,t),UP,j*2.4,.66-.36*t,.12-.03*t,35,-48,'L_ink','lance',.35,nu=2,nv=5)
    s.leaves(8,.95,.17,46,-46,'L_ink',prof='lance',cup=.4,nu=2,nv=7)
def whirl(s,p,R,sc,o=1.):                             # a rose in motion: every petal turns on into the next
    for i,(n,L,W,e0,e1,sw,l) in enumerate([(7,.72,.34,26,-20,1.25,0),(6,.56,.32,46,12,1.35,.04),(5,.42,.27,64,46,1.5,.07),(4,.29,.21,80,84,1.7,.09)] if s.L<2 else [(4,.72,.62,24,-10,1.1,0),(3,.46,.44,58,40,1.3,.05)]):
        q=(1-o)*(3-min(i,3))*20;s.rose('Bloom',p,R,n,L*sc,W*sc,e0+q,e1+q*1.3,'uns',i*.55,.08,prof='oval',cup=.34,ruf=.02,rf=2,r0=(.05-.009*i)*sc,lift=l*sc,nu=3,nv=6,sweep=sw,twist=.35)
def UnstillRose(s):
    legs=[V3(-.50,0,.10),V3(.30,0,-.20)];hip=V3(-.06,.72,.0);K=[hip,V3(.10,1.2,.05),V3(.26,1.75,.05),V3(.16,2.28,.14)]            # two feet, one before the other, the body leaning into the step
    for a,knee in((legs[0],V3(-.40,.42,.10)),(legs[1],V3(.26,.36,-.14))):
        s.tube('Stem',smooth([a,knee,hip],8),.045,.055,'L_green',(6,4,3),(.1,.9),(.15,.45))
        for y in((0,1.3,2.6,3.9,5.2) if s.L<2 else (1,3)):s.petal('Stem',a+V3(0,.02,0),UP,y,.30,.10,24,-25,'L_green','lance',.3,nu=2,nv=3)
    C=smooth(K,14);s.tube('Stem',C,.055,.038,'L_green',(6,4,3),(.1,.9),(.15,.45))
    def head(p,d,sc,o):
        R=frame(d,sc*5);s.ball('Stem',p-R[:,1]*.03,.075*sc,'bud',1.1);s.rose('Stem',p,R,5,.30*sc,.10*sc,5,-45,'L_green',nu=2,nv=3,cup=.3,sweep=.9);whirl(s,p,R,sc,o)
        if o>.7:
            for j in range(s.few(6,.5,.17)):b=j*T/6;s.hair('Heart',p+R@V3(0,.12,0)*sc,p+R@V3(np.cos(b+.7)*.07,.32,np.sin(b+.7)*.07)*sc,.01,.024,'gold')
    head(C[-1],unit(V3(.05,1,.70)),1.2,1)
    for t,e,sc,o in((.55,(-.44,1.72,.24),.82,.8),(.30,(.60,1.25,.28),.60,.4),(.12,(-.50,1.02,-.22),.36,0)):A,d=s.stalk(on(C,t),e,(0,-.10,0),.036,.026,'L_green',6);head(A[-1],unit(V3(e[0]*1.2,1,.5)),sc,o)
    for t,y in((.05,.3),(.16,2.6),(.34,4.6),(.48,1.2),(.64,3.3),(.8,5.6)):
        p=on(C,t)
        for j,(da,l) in enumerate([(0,.42),(.95,.32),(-.95,.32)] if s.L<2 else [(0,.5)]):s.petal('Stem',p+V3(np.cos(y),.2,np.sin(y))*(.14 if j==0 else .06),UP,y+da,l,l*.6,28,-28,'L_green','oval',.2,nu=3,nv=5)
    if s.L<2:                                         # petals that let go, in a curl behind it
        for j,(x,y,z,a) in enumerate([(-.62,2.30,.10,.4),(-.92,2.08,.0,1.9),(-1.06,1.74,-.08,3.3),(-.98,1.36,-.10,4.9),(-.78,.06,-.30,2)]):s.petal('Bloom',V3(x,y,z),frame(unit(V3(np.cos(a),.8,np.sin(a*2)))),a,.27,.19,18,-26,'uns','oval',.35,nu=2,nv=4,sweep=.8)
def SaltlightAnemone(s):
    s.lathe('Stem',V3(0,0,0),UP,[(.62,-.03),(.50,.05),(.38,.18),(.34,.40),(.37,.60),(.47,.74),(.50,.82),(.42,.84),(.20,.76),(0,.72)],'body',(16,9,6),urep=2)
    for i in range(s.few(22,.5,0) if s.L<2 else 0):a=i*2.4;t=i/22;h=.08+.58*t;r=.40+.14*(1-t)**3-.04*np.sin(t*3);s.ball('Stem',V3(np.cos(a)*r,h,np.sin(a)*r),.045,'pearl',1,UP,3,(5,4,3))
    Q=[(17,1.0,.47,-.10,0),(13,1.20,.36,.45,.15),(7,1.18,.22,1.5,.3)]
    for n,L,r,el,ph in Q:
        m=s.few(n,.6,.45)
        for j in range(m):
            a=(j+ph)/m*T+s.r.normal()*.07;l=L*s.r.uniform(.85,1.12);o=V3(np.cos(a),0,np.sin(a));g=np.cross(o,[0,1,0]);w=s.r.normal()*.13;rise={-.10:.55,.45:.92,1.5:1.16}[el];out={-.10:.80,.45:.46,1.5:.14}[el];b=o*r*.9+V3(0,.80,0);K=[b,b+V3(0,l*rise*.5,0)+o*l*out*.28+g*w*.5,b+V3(0,l*rise*.88,0)+o*l*out*.68-g*w*.3,b+V3(0,l*rise*.92,0)+o*l*out*1.02+g*w]
            if el<0:K[-1]=K[-1]-V3(0,.10,0)
            q_=np.linspace(0,1,7)[:,None];C=(1-q_)**3*K[0]+3*q_*(1-q_)**2*(K[0]+V3(0,l*rise*.75,0))+3*q_*q_*(1-q_)*(K[2]+V3(0,l*.22,0))+q_**3*K[3];s.tube('Bloom',C,.066,.022,'tent',(5,4,3));s.ball('Heart',C[-1],.050*(1,1.1,1.5)[s.L],'pearl',1.25,frame(C[-1]-C[-2]),3,(5,4,3))
    s.ball('Heart',V3(0,.78,0),.17,'pearl',.5)
def Moonwrit(s):
    C,d=s.stalk((0,0,0),(.0,1.98,.06),(.16,0,-.08),.06,.042,'L_moon',11);p=C[-1];R=frame(unit(V3(0,1,.10)),0)
    for a in(0,np.pi):                                # two great petals bend up into the horns of a moon
        s.petal('Bloom',p,R,a,1.62,.52,-4,152,'moon','lance',.34,nu=4,nv=12,pw=.95,r0=.02)
        if s.L<2:s.petal('Bloom',p+V3(0,.03,0),R,a,1.20,.40,8,150,'moon','lance',.40,nu=3,nv=9,pw=.9,r0=.02)
    for a in(1.15,1.99,-1.15,-1.99):s.petal('Bloom',p,R,a,.80,.34,-2,128,'moon','oval',.40,nu=3,nv=7,pw=.95,r0=.02)
    for a,L,W in((1.57,.62,.40),(-1.57,.70,.42),(0,.55,.36),(3.14,.55,.36)) if s.L<2 else ((1.57,.6,.4),):s.petal('Bloom',p+V3(0,.05,0),R,a,L,W,76,96,'moon','full',1.15,nu=6,nv=6,r0=.07)                             # pages, half rolled up
    for j in range(s.few(5,.6,.35)):a=j*T/5;q=R@V3(np.cos(a)*.09,.78+.05*(j%2),np.sin(a)*.09);s.hair('Heart',p+R[:,1]*.1,p+q,.010,.008,'pearl');s.ball('Heart',p+q,.034*(1,1.2,1.8)[s.L],'pearl',1.2,UP,4,(5,4,3))
    s.rose('Stem',p,R,4,.26,.12,10,60,'L_moon',.4,nu=2,nv=3,cup=.3)
    A,d=s.stalk(on(C,.55),(-.46,1.50,.16),(-.1,-.05,0),.034,.026,'L_moon',6);q=frame(unit(V3(-.35,1,.2)))
    for a in(0,np.pi):s.petal('Bloom',A[-1],q,a,.62,.24,5,138,'moon','lance',.4,nu=2,nv=6,pw=.95,r0=.01)
    s.leaves(7,1.05,.20,46,-36,'L_moon',prof='lance',cup=.35,nu=2,nv=7);s.leaves(5,.6,.15,68,12,'L_moon',.4,prof='lance',cup=.35,nu=2,nv=5)
    for j in range(s.few(5,.8,.6)):t=.25+.13*j;s.petal('Stem',on(C,t),UP,j*2.4,.5,.12,42,-30,'L_moon','lance',.3,nu=2,nv=4)
def AgnisWick(s):
    C,d=s.stalk((0,0,0),(.02,2.34,.02),(.07,0,-.03),.062,.05,'L_dead',10);p=C[-1];R=UP
    s.lathe('Bloom',p-V3(0,.05,0),R,[(.045,0),(.10,.05),(.20,.16),(.24,.28),(.21,.38)],'wick',(10,6,4),(0,.8))      # the cup, like an oil lamp
    s.rose('Bloom',p+V3(0,.02,0),R,6,.60,.30,42,70,'wick',0,.05,prof='oval',cup=.42,nu=4,nv=6,r0=.10);s.rose('Bloom',p-V3(0,.01,0),R,6,.66,.26,18,-58,'wick',T/12,.06,prof='lance',cup=.3,nu=3,nv=7,r0=.08,pw=1.4)
    for j,(a,h,w,o) in enumerate([(0,.86,.17,0),(1.9,.52,.11,.075),(4.0,.60,.11,.075),(5.4,.40,.08,.09)]):        # the flame itself
        q=p+V3(np.cos(a)*o,.14,np.sin(a)*o);K=smooth([q,q+V3(.02,h*.4,.01),q+V3(-.035,h*.75,0),q+V3(.02,h,.0)],8);s.tube('Heart',K,w,w*.02,'white',(8,5,4),bulge=lambda t:.55+1.75*t*(1-t)**.8+.05)
    for t,y,sc in((.30,.4,1),(.46,2.9,.9),(.62,5.0,.75)):s.petal('Stem',on(C,t),UP,y,.62*sc,.20*sc,55,-25,'L_thorn','lance',.4,nu=2,nv=5)
    for y,h,o in((2.3,1.50,.45),(5.5,1.20,.48)):q=V3(np.cos(y),0,np.sin(y));A,d=s.stalk(q*.03,q*o+V3(0,h,0),q*.1,.04,.034,'L_dead',6);s.rose('Bloom',A[-1],UP,5,.36,.20,62,88,'wick',0,.05,prof='oval',cup=.45,nu=3,nv=5,r0=.03)   # two cups not yet lit
    s.leaves(8,.72,.22,34,-22,'L_thorn',prof='lance',cup=.35,nu=2,nv=6)
def PactBloom(s):
    for i,(x,z,h,sc,o) in enumerate([(.02,0,2.25,1.2,0),(-.40,.16,1.72,1.0,.1),(.38,.20,1.38,.9,.25),(.18,-.34,1.62,.7,-.3)]):
        C,d=s.stalk((x*.15,0,z*.15),(x,h,z),(x*.35,-.05,z*.3),.055,.042,'L_fresh');p=C[-1];R=frame(unit(V3(x*.5,1,z*.4+.42)),i)
        s.rose('Stem',p,R,5,.22*sc,.11*sc,20,48,'L_fresh',nu=2,nv=3,cup=.3)
        s.rose('Bloom',p,R,6,.56*sc,.36*sc,24,92+o*-90,'pact',0,.05,prof='full',cup=.34,nu=4,nv=6,r0=.03,pw=.6);s.rose('Bloom',p+R[:,1]*.03,R,4,.44*sc,.30*sc,40,98-o*60,'pact',.5,.05,prof='full',cup=.4,nu=3,nv=5,r0=.02,pw=.6) if s.L<2 else 0
        s.ball('Heart',p+R[:,1]*.25*sc,.105*sc,'pearl',1.05,R)
        for j in range(s.few(8,.5,0) if s.L<2 else 0):a=j*T/8;s.hair('Heart',p+R@V3(np.cos(a)*.06,.12,np.sin(a)*.06)*sc,p+R@V3(np.cos(a)*.14,.40,np.sin(a)*.14)*sc,.008,.02,'pearl')
    s.leaves(6,1.05,.42,58,-20,'L_fresh',prof='full',cup=.35,ruf=.02,nu=4,nv=7);s.leaves(5,.55,.22,72,30,'L_fresh',.5,prof='full',cup=.4,nu=3,nv=4)
def HorsemansStep(s):                                 # a hoof's print, its toe toward +Z: pressed ground inside, blossoms on the open curve round it
    arc=lambda u:V3(np.sin(u)*.74*(1-.10*(abs(u)>2)),0,np.cos(u)*.88-.02)
    n=(20,12,8)[s.L];A=np.arange(n)/n*T;Q=[(.62,.02),(.90,.075),(1.08,.02)];V=[[0,.015,0]]+[[np.sin(a)*.74*r_,y,np.cos(a)*.88*r_] for r_,y in Q for a in A];U=np.array([uv('L_dead',.5,.12)]+[uv('L_dead',.1+.8*abs(np.sin(a*2)),v) for v in(.16,.5,.3) for a in A]).reshape(-1,2);F=[[0,1+j,1+(j+1)%n] for j in range(n)]+[q for i in range(2) for j in range(n) for a,b,c,d in [(1+i*n+j,1+i*n+(j+1)%n,1+(i+1)*n+(j+1)%n,1+(i+1)*n+j)] for q in([a,d,c],[a,c,b])];V=np.array(V,float);s.b['Stem'].add(V,unit(V*[.3,0,.3]+[0,1,0]),U,np.array(F))
    for k in range(s.few(26,.5,.15)):                 # grass trodden flat, all of it lying the way the hoof went
        x,z=s.r.uniform(-.46,.46),s.r.uniform(-.70,.35);s.petal('Stem',V3(x,.025,z),UP,np.pi/2+s.r.normal()*.25,s.r.uniform(.24,.42),.05,9,-5,'L_dead','lance',.2,nu=1,nv=2)
    m=s.few(22,.5,.3)
    for k in range(m):                                # withered leaves outside the curve
        p=arc((k/(m-1)*2-1)*2.5)*1.12;s.petal('Stem',p,UP,np.arctan2(p[2],p[0])+s.r.normal()*.4,s.r.uniform(.28,.46),.075,55,-70,'L_dead','lance',.4,twist=s.r.normal()*.8,nu=1,nv=4)
    m=s.few(23,.7,.5)
    for k in range(m):
        u=(k/(m-1)*2-1)*2.35;p=arc(u)*(1.0+.12*(k%2)-.03);top=.13+.34*np.cos(u/2)**2+.05*(k%3);o=unit(p+V3(0,0,1e-6));e=p+V3(0,top,0)+o*(.06+.12*(k%2));sc=(.74+.30*np.cos(u/2)**2)*s.r.uniform(.92,1.1)*(1 if s.L<2 else 1.35);C,d=s.stalk(p,e,(0,0,0),.020,.016,'L_fresh' if k%3 else 'L_dead',4,sides=(4,3,3));R=frame(unit(o*.45+V3(0,1,-.10)),k)
        s.rose('Bloom',C[-1],R,6,.235*sc,.155*sc,34,-14,'step',0,.08,prof='full',cup=.25,nu=2,nv=3,r0=.02)
        s.ball('Heart',C[-1]+R[:,1]*.045*sc,.05*sc,'gold',.9,R,4,(5,4,3))
        if s.L<2:s.petal('Stem',p,UP,np.arctan2(p[2],p[0])+k,.24,.09,40,-5,'L_fresh','oval',.3,nu=1,nv=3)
ORDER=['WaysideMarigold','Rainbell','Stormthrift','WineIris','VintnersThistle','AranyisLantern','Bonebell','Saltstar','Frostcap','Duskrose','Feymoss','Ashbloom','SerpentsSap','FellLantern','BloomdustLily','LedgerLily','UnstillRose','SaltlightAnemone','Moonwrit','AgnisWick','PactBloom','HorsemansStep']
LV=('near','mid','far');USE=(0,2)
SCALE=dict(Feymoss=1.22,AranyisLantern=1.22,LedgerLily=.91,Ashbloom=.98,FellLantern=1.05,WineIris=.96,VintnersThistle=.80,Stormthrift=.86,BloomdustLily=.92,Duskrose=.82,Moonwrit=1.02,Bonebell=1.02,HorsemansStep=.92)   # to the heights of the new grass
TINT=dict(UnstillRose=('Bloom',),SaltlightAnemone=('Heart',),HorsemansStep=('Bloom','Heart'),AgnisWick=('Heart',))         # the game colours these itself: shades in the points, no picture
GLOW=('AranyisLantern','Feymoss','Ashbloom','FellLantern','BloomdustLily')                                              # Neon hearts: one plain colour
ATL=None
def points(m):
    global ATL
    if ATL is None:
        from PIL import Image,ImageFilter;ATL=np.asarray(Image.open('alchemy-atlas.png').convert('RGB').filter(ImageFilter.BoxBlur(3)),float)/255
    return ATL[(m['U'][:,1]*1024).astype(int).clip(0,1023),(m['U'][:,0]*1024).astype(int).clip(0,1023)]
COL=json.load(open('colours.json'));rgb=lambda h:np.array([int(h[i:i+2],16)/255 for i in(1,3,5)])
def make(n,L):
    s=P(n,L);globals()[n](s);o=s.out()
    for m in o.values():m['V']=m['V']*SCALE.get(n,1)
    for k in TINT.get(n,()):
        c=points(o[k])
        if n=='UnstillRose':                         # deep shade at each petal's root, a light rim
            x,y,w,h=RC['uns'];u=(o[k]['U'][:,0]*1024-x)/w;v=(o[k]['U'][:,1]*1024-y)/h;c=c*(.46+.54*np.clip(v*1.5,0,1)**.8+.10*abs(u-.5)*2)[:,None].clip(0,1.15);c=np.minimum(c,1)
        o[k]['C']=c if n!='HorsemansStep' else np.clip(c/rgb(COL[n][k]['color']),0,1)
        if k=='Heart':o[k]['C']=np.ones_like(c)*np.clip(.80+.2*(o[k]['V'][:,1:2]-o[k]['V'][:,1].min())/np.ptp(o[k]['V'][:,1]),0,1)
    if L==2:                                         # one piece, its colours in the points
        V=[];N=[];C=[];F=[];n0=0
        for k,m in o.items():
            c=points(m);t=rgb(COL[n][k]['color'])
            if k in TINT.get(n,()):c=m['C']*t
            elif k=='Heart' and n in GLOW:c=np.ones_like(c)*t
            V.append(m['V']);N.append(m['N']);C.append(c);F.append(m['F']+n0);n0+=len(m['V'])
        o=dict(Far=dict(V=np.concatenate(V),N=np.concatenate(N),C=np.concatenate(C),F=np.concatenate(F)))
    return o
if __name__=='__main__':
    import pickle,sys
    O={}
    for n in ORDER:
        O[n]={LV[L]:make(n,L) for L in USE};V=np.concatenate([m['V'] for m in O[n]['near'].values()]);print(f'{n:18}',*[sum(len(m['F']) for m in O[n][l].values()) for l in('near','far')],(V.max(0)-V.min(0)).round(2),V.min(0)[1].round(2))
    pickle.dump(O,open('out.pkl','wb'))
