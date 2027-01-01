"""vault.py: a great field of the ceiling: hanging drapery of rock, black, lit only by the colonies that live in its folds. Studs, z up, 0 = the roof. Vertex colours hold the light; one mesh a pocket."""
import numpy as np, math
from scipy.ndimage import gaussian_filter,distance_transform_edt
from scipy.spatial import cKDTree
def noise(seed):
    r=np.random.default_rng(seed); G=r.random((64,64))
    def f(x,y):
        xi=np.floor(x).astype(int); yi=np.floor(y).astype(int); u=x-xi; v=y-yi; u=u*u*(3-2*u); v=v*v*(3-2*v); g=lambda a,b:G[a%64,b%64]
        return (g(xi,yi)*(1-u)+g(xi+1,yi)*u)*(1-v)+(g(xi,yi+1)*(1-u)+g(xi+1,yi+1)*u)*v
    return f
def fbm(n,x,y,o=4): s=0;a=.5
def build(seed,LX=3900,LY=2800,step=26,masses=17,colonies=15):
    r=np.random.default_rng(seed); n1,n2,n3=noise(seed+1),noise(seed+2),noise(seed+3)
    nx,ny=int(LX/step)+1,int(LY/step)+1; X,Y=np.meshgrid(np.linspace(-LX/2,LX/2,nx),np.linspace(-LY/2,LY/2,ny),indexing='ij')
    X=X+r.uniform(-.12,.12,X.shape)*step; Y=Y+r.uniform(-.12,.12,X.shape)*step
    wx=X+150*(n1(X/420,Y/420)-.5)+60*(n2(X/150,Y/150)-.5); wy=Y+150*(n2(X/420+9,Y/420)-.5)+60*(n1(X/150+5,Y/150)-.5)
    Hh=np.zeros_like(X); C=[]
    spine=r.uniform(-.25,.25)
    for i in range(masses):                                       # hanging masses, long ones, along a crooked spine
        t=(i+.5)/masses*2-1; c=np.array([t*LX*.40+r.normal(0,70),math.sin(t*2.6+seed)*LY*.20+r.normal(0,LY*.13)]); a=r.uniform(190,420)*(1.15-.55*abs(t)); b=a*r.uniform(.38,.7); th=spine+r.normal(0,.7); h=r.uniform(420,900)*(1.08-.40*abs(t)); C.append((c,a,b,th,h))
        u=(wx-c[0])*math.cos(th)+(wy-c[1])*math.sin(th); v=-(wx-c[0])*math.sin(th)+(wy-c[1])*math.cos(th); an=np.arctan2(v/b,u/a); d=np.sqrt((u/a)**2+(v/b)**2)
        d=d*(1+.10*np.sin(an*r.integers(9,15)+i)+.05*np.sin(an*r.integers(21,33)+2*i))      # drapery: folds that run down its flanks
        k=np.clip(1.25-d,0,1); k=k*k*(3-2*k); tip=.84+.30*n3(wx/190+i,wy/160); Hh=np.maximum(Hh,h*(k**.8)*tip)
    edge=np.clip(1-np.maximum(abs(X)/(LX/2),abs(Y)/(LY/2)),0,1); e=np.clip(edge/.12,0,1)
    ridge=1-abs(2*n1(wx/190,wy/190)-1); Hh=Hh*e+(95*ridge**2+48*n2(wx/105,wy/105))*e
    ledge=np.round(Hh/88)*88; Hh=gaussian_filter(Hh*.62+ledge*.38,.95); fade=np.clip(distance_transform_edt(Hh>16)/7,0,1)*np.clip(distance_transform_edt(np.pad(np.ones_like(Hh),1))[1:-1,1:-1]/9,0,1); fade=(fade*fade*(3-2*fade)).ravel()   # lit rock never ends in an edge                    # worn ledges
    P=np.stack([X,Y,-Hh],-1); gx=np.gradient(P,axis=0); gy=np.gradient(P,axis=1); N=np.cross(gy,gx); N/=np.linalg.norm(N,axis=-1,keepdims=True)
    occ=sum(np.clip((np.roll(np.roll(Hh,a,0),b,1)-Hh)/(step*max(abs(a),abs(b))),0,1.6) for a,b in((2,0),(-2,0),(0,2),(0,-2),(4,4),(-4,-4),(4,-4),(-4,4)))/8   # how deep in a fold
    # colonies: a few seeds on flanks, lights drawn to folds near them
    flank=1-abs(N[...,2]); w=(flank*(Hh>60)*e*np.clip(Hh/420,.12,1)**1.6).ravel(); V=P.reshape(-1,3); Nn=N.reshape(-1,3); cs=[]
    while len(cs)<colonies:
        q=V[r.choice(len(V),p=w/w.sum())]
        if all(np.linalg.norm((q-k)[:2])>400 for k in cs): cs.append(q)
    cs=np.array(cs); cell=((V[:,None,:2]-cs[None,:,:2])**2).sum(-1).argmin(1)
    big=r.uniform(.45,1.25,colonies); big[r.permutation(colonies)[:2]]*=1.5; L=[]
    for k,q in enumerate(cs):
        d=np.linalg.norm(V-q,axis=1); rad=290*big[k]; p=np.exp(-(d/rad)**2*1.1)*(.05+occ.ravel()**1.5*2+flank.ravel()*.5)*(cell==k)*(Hh.ravel()>25)*(fade>.5); p/=p.sum(); m=int(165*big[k]**1.5)
        for i in r.choice(len(V),m,p=p): L.append((V[i]+Nn[i]*9+r.normal(0,7,3),k,i))
    lp=np.array([l[0] for l in L]); lk=np.array([l[1] for l in L]); lb=np.array([l[2] for l in L]); I=.16+r.pareto(2.2,len(L))*.28; I=np.minimum(I,2.6)
    E=np.zeros((len(V),3)); tint=np.array([[.40,.82,.80],[.38,.76,.84],[.42,.84,.77],[.40,.74,.84]])
    for k in range(colonies):                                       # the light each colony throws on its own pocket, black at its borders
        s=np.where(cell==k)[0]; j=np.where(lk==k)[0]
        if not len(s) or not len(j): continue
        d=lp[j][None]-V[s][:,None]; dd=(d**2).sum(-1); nl=(d*Nn[s][:,None]).sum(-1)/np.sqrt(dd); E1=(I[j]*(np.clip(nl,0,1)*.85+.06)*(2600/(dd+500)+1300/(dd+7000)*.8)).sum(-1)
        d2=np.sort(((V[s][:,None,:2]-cs[None,:,:2])**2).sum(-1)**.5,1); b=np.clip((d2[:,1]-d2[:,0])/120,0,1); b=b*b*(3-2*b); c=tint[k%4]*(1-.10*r.random())
        E[s]=(1-np.exp(-E1*.44*b*(1-.45*occ.ravel()[s])))[:,None]*c
    amb=(.055*np.clip(Hh/300,0,1)*e*(.35+.65*flank)*(1-.6*np.clip(occ,0,1))*(.5+n1(X/700,Y/700))).ravel(); E=(E+amb[:,None]*np.array([.30,.80,.82]))*fade[:,None]     # a breath of light over all of it, so the folds come out of the black
    alb=((.50+.7*n3(X/34,Y/34)*n1(X/70,Y/70+3))*r.uniform(.55,1.32,X.shape)*(1.08-.42*(.5+.5*np.sin(2*math.pi*(Hh+46*n1(X/260,Y/260))/104))**3)).ravel()[:,None]; E=np.clip(E*alb,0,1); l_=E.max(1,keepdims=True); E=np.clip(E/np.maximum(l_,1e-6)*(1-.38*l_)+.38*l_,0,1)*l_**.80*.92
    T=[]; cand=np.where((Hh.ravel()>170)&(e.ravel()>.9))[0]; rc=np.random.default_rng(seed+77)
    for c_ in range(9):                                             # curtains: dozens of threads along a crooked line under a mass, each its own length and bow
        q=V[rc.choice(cand,p=(Hh.ravel()[cand]**2)/(Hh.ravel()[cand]**2).sum())]; th=rc.uniform(0,math.pi); Ln=rc.uniform(260,620); n=int(rc.integers(26,44)); top=rc.uniform(160,430); ths=[]
        for j in range(n):
            t=(j+rc.uniform(-.4,.4))/n-.5; a=th+1.1*math.sin(t*3+c_)*.5; x=q[0]+Ln*t*math.cos(a)+rc.normal(0,9); y=q[1]+Ln*t*math.sin(a)+rc.normal(0,9)
            i=int(np.clip((x+LX/2)/LX*(nx-1),0,nx-1)); jj=int(np.clip((y+LY/2)/LY*(ny-1),0,ny-1)); z=-Hh[i,jj]
            if Hh[i,jj]<60: continue
            l=top*(.25+.85*rc.random()**1.3)*(1-.5*abs(2*t)**2); bow=rc.normal(0,.07)*l; da=rc.uniform(0,6.28); ths.append((x,y,z+14,l+14,bow,da,rc.random()))
        T.append(ths)
    Q=np.array([[i*ny+j,i*ny+j+1,(i+1)*ny+j+1,(i+1)*ny+j] for i in range(nx-1) for j in range(ny-1)])
    flat=(Hh.ravel()[Q].max(1)<14)                                  # nothing where the roof is bare
    Q=Q[~flat]; hx=np.gradient(Hh,axis=0)/step; hy=np.gradient(Hh,axis=1)/step; g2=hx**2+hy**2+1e-6; mv=np.clip(14-Hh,0,None); rim=(np.isin(np.arange(Hh.size),Q)&(Hh.ravel()<14))   # the outline follows the rock, not the grid
    for d_,h_ in((0,hx),(1,hy)): V[rim,d_]+=np.clip(mv*h_/g2,-step*1.1,step*1.1).ravel()[rim]
    GROW=np.array([1.28,1.28,1.06]); V=V*GROW; lp=lp*GROW; T=[[(a*1.28,b*1.28,z*1.06,l,bw,da,ph) for a,b,z,l,bw,da,ph in t] for t in T]; return dict(V=V,Q=Q,C=np.clip(E,0,1),cell=cell,col=cs,big=big,lights=lp,lb=lb,lk=lk,I=I,tint=tint,H=Hh,threads=T,base=V,N=Nn,nx=nx,ny=ny)
def curtain(ths,base,wide=6.5,seg=7):
    V=[];F=[];C=[]
    for x,y,z,l,bow,da,ph in ths:
        r=np.random.default_rng(int(ph*1e6)); beads=np.r_[r.uniform(.25,.95,3),1.0]
        for o in(0,1):
            ax=np.array([math.cos(da+o*1.57),math.sin(da+o*1.57),0]); i0=len(V)
            ts=np.unique(np.clip(np.r_[0,.5,1,beads,beads-.022,beads+.022],0,1)); m=len(ts)       # a thin string with drops on it
            for k,t in enumerate(ts):
                d=float(np.exp(-((t-beads)/.014)**2).max()); w=wide*(.34+.66*d*(.6+.4*t))*(1 if k<m-1 else .35); p=np.array([x+bow*t*t*math.cos(da),y+bow*t*t*math.sin(da),z-l*t]); c=np.array([.44,.80,.78])*(.13+.17*t+.85*d*(.45+.55*t))*.9; V+=[p-ax*w/2,p+ax*w/2]; C+=[c,c]
            for k in range(m-1): a=i0+2*k; F.append((a,a+1,a+3,a+2))
    return np.array(V),np.array(F),np.array(C)+base

BG=np.array([9,15,19])/255.                                       # unlit rock has the colour of the dark behind it, so a field has no edge
def dots(f,pick,rng,core):
    """soft lights, in two layers: the halo lies in the rock's own mesh, from the rock's colour at its rim to a soft shine; the small bright heart is a mesh of its own, so it can rise and sink"""
    V=[];F=[];C=[]; R=f.setdefault('tree',cKDTree(f['V'])); N=f['N'].reshape(-1,3); N=np.where(N[:,2:]>0,-N,N); col=BG+f['C']*(1-BG)
    def lay(q,up):                                                   # every point lies on the rock under it, so a halo bends over folds and never sticks out as a shard
        d,j=R.query(q,k=3); w=1/(d+1)**2; w/=w.sum(1,keepdims=True); g=((q[:,None]-f['V'][j])*N[j]).sum(-1); m_=(N[j]*w[...,None]).sum(1); m_/=np.linalg.norm(m_,axis=1,keepdims=True); return q+m_*(up-(g*w).sum(1))[:,None],(col[j]*w[...,None]).sum(1)
    for i in pick:
        b=f['lb'][i]; n=N[b]; k=f['kind'][i]; z=f['size'][i]; r=((6.5,10,15) if core else (13,22,38))[k]*z; m=(5,7,9)[k]; p=f['lights'][i][None]
        t=np.cross(n,[0,0,1.]) if abs(n[2])<.95 else np.array([1.,0,0]); t/=np.linalg.norm(t); u=np.cross(n,t); a=rng.uniform(0,6.28)+np.arange(m)*2*math.pi/m; ring=t*np.cos(a)[:,None]+u*np.sin(a)[:,None]
        p,rc=lay(p,9. if core else 6.); mid=np.minimum(rc[0]*.8+np.array([.28,.47,.46])*(.5,.75,.95)[k],1); o=len(V)
        if core: Q,_=lay(p+ring*r,7.); V+=[p[0]+n*2,*Q]; C+=[np.minimum(mid*.5+np.array([.62,.90,.89])*(.9,1.,1.1)[k],1)]+[mid]*m; F+=[(o,o+1+j,o+1+(j+1)%m) for j in range(m)]; continue
        Q,c=lay(p+ring*r,1.2)
        if k==0: V+=[p[0],*Q]; C+=[mid,*c]; F+=[(o,o+1+j,o+1+(j+1)%m) for j in range(m)]; continue
        Q1,c1=lay(p+ring*r*.45,4.); V+=[p[0],*Q1,*Q]; C+=[mid,*(c1*.62+mid*.38),*c]
        for j in range(m): h=(j+1)%m; F+=[(o,o+1+j,o+1+h),(o+1+j,o+1+m+j,o+1+m+h),(o+1+j,o+1+m+h,o+1+h)]
    return np.array(V),F,np.array(C)
def far(f,reg):
    """the same field for the distance: every second point of the rock, every light one small lozenge, every thread one blade; a mesh a quarter, all its light baked in"""
    nx,ny=f['nx'],f['ny']; col=(BG+f['C']*(1-BG)).reshape(nx,ny,3); col=gaussian_filter(col,(.8,.8,0)); V=f['V'].reshape(nx,ny,3); keep=np.zeros((nx,ny),bool); keep.ravel()[np.unique(f['Q'])]=True; cell=f['cell'].reshape(nx,ny); rng=np.random.default_rng(4)
    N=f['N'].reshape(-1,3); N=np.where(N[:,2:]>0,-N,N); out=[]
    th=[(t,int(reg[np.argmin(((f['pk'][:,:2]-np.array([[np.mean([x[0] for x in t]),np.mean([x[1] for x in t])]]))**2).sum(1))])) for t in f['threads'] if len(t)>=8]
    for g in range(4):
        ix={}; VV=[]; CC=[]; F=[]
        def at(i,j):
            if (i,j) not in ix: ix[i,j]=len(VV); VV.append(V[i,j]); CC.append(col[i,j])
            return ix[i,j]
        for i in range(0,nx-2,2):
            for j in range(0,ny-2,2):
                c=[(i,j),(i,j+2),(i+2,j+2),(i+2,j)]
                if reg[cell[i,j]]==g and sum(keep[q] for q in c)>=3: F.append(tuple(at(*q) for q in c))
        for i in np.where(reg[f['lk']]==g)[0]:
            k=f['kind'][i]
            if k==0 and rng.random()<.42: continue
            b=f['lb'][i]; n=N[b]; t=np.cross(n,[0,0,1.]) if abs(n[2])<.95 else np.array([1.,0,0]); t/=np.linalg.norm(t); u=np.cross(n,t); p=f['lights'][i]+n*9; r=(6,8.5,11.5)[k]*f['size'][i]; c=np.minimum(BG+f['C'][b]*.5+np.array([.50,.78,.76])*(.62,.85,1.)[k],1)
            m=(5,7,9)[k]; rim=BG+f['C'][b]*(1-BG); w=rng.uniform(0,6.28)+np.arange(m)*2*math.pi/m; ring=t*np.cos(w)[:,None]+u*np.sin(w)[:,None]; o=len(VV); VV.append(p); c=rim+(c-rim)*(.72,.85,1.)[k]; CC.append(c)     # soft: bright in the middle, the rock's own colour at the rim
            if k==0: VV+=list(p-n*6+ring*r*1.9); CC+=[rim]*m; F+=[(o,o+1+w_,o+1+(w_+1)%m) for w_ in range(m)]; continue
            VV+=list(p-n*2+ring*r*.95); CC+=[rim*.62+c*.38]*m; VV+=list(p-n*8+ring*r*2.9); CC+=[rim]*m
            for w_ in range(m): h_=(w_+1)%m; F+=[(o,o+1+w_,o+1+h_),(o+1+w_,o+1+m+w_,o+1+m+h_),(o+1+w_,o+1+m+h_,o+1+h_)]
        for t,q in th:
            if q!=g: continue
            for x,y,z,l,bow,da,ph in t:
                d=np.array([math.cos(da),math.sin(da),0]); o=len(VV); rr=np.random.default_rng(int(ph*1e6)); VV+=[np.array([x,y,z])-d*1.6,np.array([x,y,z])+d*1.6,np.array([x,y,z-l])+d*(bow+1.2),np.array([x,y,z-l])+d*(bow-1.2)]; CC+=[BG+np.array([.44,.80,.78])*.14]*2+[BG+np.array([.44,.80,.78])*.30]*2; F.append((o,o+1,o+2,o+3))
                for b in (rr.uniform(.45,.95),1.): o=len(VV); q_=np.array([x,y,z-l*b])+d*bow*b*b; VV+=[q_+d*4.5,q_+[0,0,6],q_-d*4.5,q_-[0,0,6]]; CC+=[np.minimum(BG+np.array([.44,.80,.78])*(.35+.55*b),1)]*4; F.append((o,o+1,o+2,o+3))
        out.append((np.array(VV),F,np.array(CC)))
    return out
def parts(seed):
    """one variant: {name: (V,F,C)}, and what the game must know of it"""
    f=build(seed); rng=np.random.default_rng(seed+5); n=len(f['I']); o=np.argsort(-f['I']); f['kind']=np.zeros(n,int); f['kind'][o[:max(n//50,1)]]=2; f['kind'][o[n//50:n//6]]=1
    P={}; meta=dict(pockets=[],curtains=[],bright=[]); col=BG+f['C']*(1-BG); qc=f['cell'][f['Q'][:,0]]; f['size']=rng.uniform(.75,1.25,n); still_=(rng.random(n)<.5)&(f['kind']==0)
    for k in range(len(f['col'])):
        q=f['Q'][qc==k]; ids,inv=np.unique(q,return_inverse=True); a=dots(f,np.where(f['lk']==k)[0],rng,False); V=f['V'][ids]; F=[tuple(x) for x in inv.reshape(q.shape)]
        if len(a[0]): F+=[tuple(i+len(V) for i in t) for t in a[1]]; V=np.r_[V,a[0]]; C=np.r_[col[ids],a[2]]
        else: C=col[ids]
        P[f'P{k+1:02d}']=(V,F,C); l=f['lights'][f['lk']==k]; meta['pockets'].append((l.mean(0) if len(l) else f['col'][k]).tolist()+[float(f['big'][k])])
    pc=np.array(meta['pockets'])[:,:2]; o=np.argsort(pc[:,0]); reg=np.zeros(len(pc),int); h=len(o)//2
    for a,q in enumerate((o[:h],o[h:])): q=q[np.argsort(pc[q,1])]; reg[q[:len(q)//2]]=a*2; reg[q[len(q)//2:]]=a*2+1
    grp=reg[f['lk']]*2+rng.integers(0,2,n); meta['groups']=[f['lights'][grp//2==a].mean(0).tolist() for a in range(4)]       # four quarters, two rhythms in each
    for g in range(8): P[f'G{g+1:02d}']=dots(f,np.where((grp==g)&~still_)[0],rng,True)
    f['pk']=np.array(meta['pockets'])[:,:2]
    for a,m_ in enumerate(far(f,reg)): P[f'F{a+1:02d}']=m_
    for k in range(len(reg)): meta['pockets'][k].append(int(reg[k])+1)
    for i in np.where(f['kind']==2)[0]: meta['bright'].append(f['lights'][i].tolist()+[30.,int(grp[i])+1])
    for k,t in enumerate(f['threads']):
        if len(t)<8: continue
        V,F,C=curtain(t,BG); P[f'C{len(meta["curtains"])+1:02d}']=(V,F,np.minimum(C,1)); meta['curtains'].append([float(np.mean([x[0] for x in t])),float(np.mean([x[1] for x in t])),float(np.mean([x[2] for x in t]))]); meta['curtains'][-1].append(int(reg[np.argmin(((f['pk']-meta['curtains'][-1][:2])**2).sum(1))])+1)
    return P,meta
def body():
    """the one that swims past: a dark long body in pieces, faint uneven lights in its skin. Each piece is one long (x from -.5 to .5) and one wide"""
    r=np.random.default_rng(9); out={}; DK=np.array([.008,.016,.021])
    for name,kind in(('BHead',0),('BMidA',1),('BMidB',2),('BTail',3),('BFin',4)):
        n,m=14,18; V=[];C=[];F=[]
        for i in range(n+1):
            t=i/n
            if kind==0: w=math.sin(min(t*1.25,1)*math.pi/2)**.7; h=w*.62
            elif kind==3: w=(1-t)**.75; h=w*.5
            elif kind==4: w=.5*(1-t)**.6*(.35+t) ; h=.05*(1-t)
            else: w=1-.30*abs(2*t-1)**3; h=.72*w
            for j in range(m):
                a=j*2*math.pi/m; rib=1+.035*math.sin(t*math.pi*6+(a>math.pi)*1.)*(kind in(1,2)); x=.5-t*(1 if kind not in(1,2) else 1.12)+(.06 if kind in(1,2) else 0); V.append((x,.5*w*math.cos(a)*rib,.5*h*math.sin(a)*rib+(.16*max(math.sin(a),0)**6*(1-abs(2*t-1)) if kind in(1,2) else 0))); C.append(DK+(BG*.95-DK)*abs(math.sin(a))**3)
        for i in range(n):
            for j in range(m): a=i*m+j; b=i*m+(j+1)%m; F.append((a,b,b+m,a+m))
        V=np.array(V); C=np.array(C)
        VV=list(V);CC=list(C); nl=(30,40,30,20,0)[kind]; cs=[(r.uniform(.1,.9),r.uniform(math.pi*.9,math.pi*2.1)) for _ in range(5)]          # uneven: a few crowded patches low on its sides, the rest bare
        for _ in range(nl):
            ct,ca=cs[r.integers(5)]; t=float(np.clip(ct+r.normal(0,.10),.02,.93)); a=ca+r.normal(0,.28)
            if r.random()<.15: t,a=r.uniform(.03,.92),r.uniform(0,6.28)
            x=t*n; i=min(int(x),n-1); y=(a%(2*math.pi))/(2*math.pi)*m; j=int(y)%m; u=x-i; v=y-int(y); P=lambda ii,jj:V[ii*m+jj%m]
            p=(P(i,j)*(1-v)+P(i,j+1)*v)*(1-u)+(P(i+1,j)*(1-v)+P(i+1,j+1)*v)*u; h=max(i,2) if i<n/2 else min(i,n-3); e1=P(h+1,j)-P(h,j); e1/=max(np.linalg.norm(e1),1e-6); e2=P(h,j+1)-P(h,j); e2-=e1*(e2@e1); e2/=max(np.linalg.norm(e2),1e-6); nn=np.cross(e1,e2); nn=nn if nn@np.array([0,p[1],p[2]])>0 else -nn
            q=r.uniform(.007,.019)*(1.8 if r.random()<.1 else 1); o=len(VV); VV.append(p+nn*.02); CC.append(np.array([.40,.84,.84])*r.uniform(.12,.8))
            for w_ in range(6): b_=w_*math.pi/3; VV.append(p+nn*.007+e1*q*.8*math.cos(b_)+e2*q*math.sin(b_)); CC.append(DK*1.5)
            F+=[(o,o+1+w_,o+1+(w_+1)%6) for w_ in range(6)]
        out[name]=(np.array(VV),F,np.array(CC))
    return out
SEEDS=(3,5,11)
if __name__=='__main__':                                            # -> all shapes, and BelowVaultData.lua
    import os,pickle; W=os.path.dirname(os.path.abspath(__file__))+'/../'; A={}; out='--!strict\n-- Purpose: what the game must know of the three great fields of the roof and their lights. Numbers only, made by src-jan1/vault.py, don\'t edit.\n-- Dependencies: none. Public: a list of { pockets = { x, up, z, size, quarter }, curtains = { x, up, z of the line they hang on, quarter }, groups = { x, up, z of a quarter: lights G1 and G2 belong to the first, and so on }, bright = { x, up, z, size, group } }, studs from the field\'s middle on the roof.\nreturn {\n'
    num=lambda v:', '.join(f'{x:g}' for x in v)
    for n,s in zip('ABC',SEEDS):
        P,m=parts(s); A.update({f'Vault{n}_{k}':v for k,v in P.items()}); g=lambda l,e:', '.join('{ '+num([round(a[0]),round(a[2]),round(-a[1])]+[round(x,2) for x in a[3:]])+' }' for a in l)
        out+=f'\t{{ name = "{n}",\n\t\tpockets = {{ {g(m["pockets"],0)} }},\n\t\tcurtains = {{ {g(m["curtains"],0)} }},\n\t\tgroups = {{ {g(m["groups"],0)} }},\n\t\tbright = {{ {g(m["bright"],0)} }},\n\t}},\n'
    A.update({f'Vault_{k}':v for k,v in body().items()}); open(W+'BelowVaultData.lua','w').write(out+'}\n'); pickle.dump(A,open('/tmp/f/vault.pkl','wb')); tr=lambda F:sum(len(x)-2 for x in F); print(len(A),'shapes',{n:sum(tr(v[1]) for k,v in A.items() if k.startswith('Vault'+n)) for n in('A','B','C','_')},'largest',max(tr(v[1]) for v in A.values()))
