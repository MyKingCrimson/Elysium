"""Tools for the sea animals, on top of the feral drake's kit: lofted bodies, ray fins, cell patterns, wet eyes, teeth, a diver for size.
1 unit = 1 stud. An animal faces +x, up is z."""
from drake_kit import *
from scipy.interpolate import PchipInterpolator as PC
import sys, time
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def mixc(a,b,t): t=np.clip(t,0,1); t=t[:,None] if np.ndim(t) else t; return np.asarray(a)*(1-t)+np.asarray(b)*t
def ramp(*c): return np.array([hx(q) for q in c])
def pal(t,R):
    """painted steps, not a spray"""
    s=np.clip(t,0,.999)*(len(R)-1); i=s.astype(int); f=ss(.55,.9,s-i); return R[i]*(1-f[:,None])+R[i+1]*f[:,None]
def cells(p,s,k=0,sq=(1,1,1)):
    """distance to the nearest and second nearest scattered point, and that point's number 0..1"""
    q=p*np.array(sq)/s; b=np.floor(q); d1=np.full(len(p),9.); d2=d1.copy(); n=np.zeros(len(p))
    for a in np.ndindex(3,3,3):
        c=b+np.array(a)-1; h=lambda m:np.modf(np.abs(np.sin(c@np.array([127.1+m,311.7,74.7+k+m]))*43758.5))[0]
        d=np.linalg.norm(c+np.stack([h(0),h(5),h(9)],1)-q,axis=1); m=d<d1; d2=np.where(m,d1,np.minimum(d2,d)); n=np.where(m,h(13),n); d1=np.where(m,d,d1)
    return d1,d2,n
class Clay2(Clay):
    def loft(s,rows,k=.3,p=2.,cut=False):
        """a body along x: rows of x, side shift, height, half width, height above, height below"""
        r=np.array(sorted(rows),float); f=PC(r[:,0],r[:,1:],axis=0); x=s.X[...,0]; xx=s.lo[0]+s.h*np.arange(s.X.shape[0]); v=f(np.clip(xx,r[0,0],r[-1,0])); yc,zc,w,a,b=[v[:,i][:,None,None] for i in range(5)]
        w,a,b=[np.maximum(q,.02) for q in (w,a,b)]; z=s.X[...,2]-zc; h=np.where(z>0,a,b); q=(np.abs((s.X[...,1]-yc)/w)**p+np.abs(z/h)**p)**(1/p)
        d=(q-1)*np.minimum(w,h); ex=np.maximum(r[0,0]-x,x-r[-1,0]); s.mix(np.where(ex>0,np.hypot(np.maximum(d,0),ex),d).astype('f'),k,cut)
    def slab(s,z,th,k=.3): s.mix(((np.abs(s.X[...,2]-z)-th)*.75).astype('f'),k)
rng=np.random.default_rng(7); E6=np.vstack([np.eye(3),-np.eye(3)])
def skin(M,C,faces,col,cell=.11,worn=.10,deep=.7,jit=.06):
    """the clay as a light mesh; col(p,n) gives colour and glow; creases darken and ridges wear pale by themselves"""
    T,S=C.light(faces); R=rng.uniform(1-jit,1+jit,len(T))
    def f(p,x,n):
        c,g=col(p,n); sh=C.shade(p,n); cv=np.mean([C.at(p+e*.3) for e in E6],0)/.3; k=(1-deep*sh**1.1)*(.84+.20*n[:,2])*x[:,0]*(1+np.clip(cv*1.2,-.2,worn*2.5)); return np.where(np.reshape(g,(-1,1))>0,c,c*np.stack([k,k**1.05,k**1.07],1)),g
    M.add(T,f,np.repeat(R[:,None,None],3,1),S,cell=cell)
def fin(M,root,tip,paint,rays=9,scal=.12,bow=(0,0,0),nu=7,ridge=.08,cell=.11,torn=0,per=2):
    """a fin of skin between rays: root and tip are rows of points; paint(u from root, v along, r distance to the nearest ray 0..1, p)"""
    nv=(rays-1)*per+1; a,b=curve(root,nv),curve(tip,nv); U,Vv=np.meshgrid(np.linspace(0,1,nu),np.linspace(0,1,nv),indexing='ij'); between=np.abs(np.sin(np.pi*Vv*(rays-1))); uu=U*(1-scal*between); Q=a[None]*(1-uu)[...,None]+b[None]*uu[...,None]+np.array(bow)*np.sin(np.pi*uu*.9)[...,None]
    nr=unit(np.cross(b[-1]-a[0],b[0]-a[-1])); Q=Q+nr*(ridge*np.cos(2*np.pi*Vv*(rays-1))*(1-U*.6))[...,None]; tr=rng.uniform(.05,.95,torn); td=rng.uniform(.08,.3,torn)
    def f(p,x,n):
        u,v=x.T; r=np.abs((v*(rays-1)+.5)%1-.5)*2; c,g=paint(u,v,r,p); g=np.array(np.broadcast_to(g,(len(p),)),float); c=np.array(np.broadcast_to(c,(len(p),3)))*(.80+.26*np.abs(n[:,2:3]))
        for a_,d_ in zip(tr,td): g[np.abs(v-a_-.012*np.sin(u*30))<.022*np.clip((u-(1-d_))/d_,0,1)]=-1
        return c,g
    M.grid(Q,np.stack([U,Vv],-1),f,both=True,cell=cell,soft=True)
def finp(D,Mi,L,edge=.82,bar=None,every=.2,ray=.55):
    """dark at the root, its own colour, pale lip; bars across when asked"""
    D,Mi,L=hx(D),hx(Mi),hx(L)
    def f(u,v,r,p):
        c=mixc(D,Mi,ss(.05,.55,u+.06*wob(p,1.2))); 
        if bar: c=np.where((np.abs((u+.02*np.sin(v*40))/every%1-.5)<.17)[:,None],hx(bar),c)
        c=mixc(c,L,ss(edge-.05,edge+.03,u+.05*np.sin(v*50)+.03*wob(p,3))); c=c*np.where(r<.16,ray,1.)[:,None]; return c,0.
    return f
def eye(M,c,out,r,iris,ax=(1,0,0),hide='#2a211d',open_=.6,pupil='slit',glow=.35,gaze=(.1,.05),lids=True):
    out=unit(out); ax=np.asarray(ax,float); ax=unit(ax-out*(ax@out)); up=np.cross(out,ax); up=up if up[2]>0 else -up; ax=np.cross(up,out); B=np.stack([ax,up,out],1); hide=hx(hide); iris=hx(iris); c=np.asarray(c,float)
    if lids:
        C=Clay((-2.4,-1.8,-1.2),(2.4,1.8,1.6),.09); C.ball((0,0,-.10),(1.85,1.22,.98),.3); C.cone((-1.55,.05,.42),(.1,.84,.98),.16,.32,.25); C.cone((.1,.84,.98),(1.6,.05,.42),.32,.15,.25); C.cone((-1.4,-.12,.55),(0,-.62,.86),.12,.19,.18); C.cone((0,-.62,.86),(1.4,-.10,.55),.19,.12,.18)
        C.F=np.maximum(C.F,-(C.X[...,2]+.30)).astype('f'); C.ball((0,.02,1.0),(1.24,.66*open_+.06,.9),.10,cut=True); T,S=C.light(420)
        def lid(p,x,n):
            q=(p-c)@B/r; sh=C.shade(q,n@B); col=np.tile(hide,(len(p),1)); col[(np.hypot(q[:,0]/1.4,q[:,1]/(.66*open_+.25))<1.05)&(q[:,2]>.3)]*=.3; col*=(1-.6*sh)[:,None]*(.85+.3*np.clip((n@up)[:,None],0,1)); return col,np.zeros(len(p))
        M.add(c+r*(T@B.T),lid,None,S@B.T,cell=.06*r)
    g=unit(V(gaze[0],gaze[1],1)); a=unit(np.cross(V(0,1,0),g)); b=np.cross(g,a); R=.82 if lids else 1.; o=V(0,0,.08); th=np.linspace(0,np.pi*.62,9); ph=np.linspace(0,2*np.pi,14,endpoint=False)
    Q=o+R*(np.cos(th)[:,None,None]*g+np.sin(th)[:,None,None]*(np.cos(ph)[None,:,None]*a+np.sin(ph)[None,:,None]*b))
    def ball(p,x,nn):
        q=(p-c)@B/r-o; X,Y,Z=q@a/R,q@b/R,q@g/R; d=np.where(Z>0,np.hypot(X,Y),9); k=np.arctan2(Y,X); col=np.tile(hx('#140d0b'),(len(p),1)); ir=d<.74; col[ir]=mixc(iris*1.1,iris*.3,ss(.35,.74,d+.05*np.sin(k*19)))[ir]
        pu={'slit':(np.abs(X)<.13*np.clip(1.2-np.abs(Y)*1.2,0,1))&(np.abs(Y)<.55),'bar':(np.abs(Y)<.14)&(np.abs(X)<.5),'round':d<.36}[pupil]; col[pu]=.002; hi=np.hypot(X+.24,Y-.28)<.12; col[hi]=1.; return col,np.where(hi,1.,np.where(ir&~pu,glow,0))
    M.grid(c+r*(Q@B.T),np.zeros((9,14,2)),ball,close=True,soft=True,cell=.045*r)
def solid(*cols):
    """a horn, tooth or feeler: colours from root to tip"""
    R=ramp(*cols)
    def f(p,x,n): u=np.clip(x[:,0],0,.999)*(len(R)-1); i=u.astype(int) if len(R)>1 else np.zeros(len(u),int); c=R[i] if len(R)==1 else mixc(R[i],R[np.minimum(i+1,len(R)-1)],u-i); return c*(.76+.34*np.clip(n[:,2:3]*.5+.5,0,1)),np.zeros(len(p))
    return f
TOOTH=solid('#6d5a3c','#d9caa0','#f4ecd4')
def tooth(M,b,d,L,r,back=(0,0,0),paint=TOOTH): b,d,k=V(*b),unit(d),V(*back); tube(M,[(*(b-d*.25*L),r),(*(b+d*L*.45+k*L*.12),r*.72),(*(b+d*L+k*L*.4),.01)],paint,5,5,cell=.05)
def lamp(M,c,r,col='#ffc25a',core='#fff1c8',n=None):
    a,b=hx(col),hx(core); th=np.linspace(0,np.pi,7); ph=np.linspace(0,2*np.pi,9,endpoint=False); Q=V(*c)+r*np.stack([np.sin(th)[:,None]*np.cos(ph),np.sin(th)[:,None]*np.sin(ph),np.cos(th)[:,None]*np.ones(9)],-1)
    M.grid(Q,np.zeros((7,9,2)),lambda p,x,n:(np.where((n[:,2]>.35)[:,None],b,a),np.ones(len(p))),close=True,soft=True,cell=r*.4)
def turn(yaw=0,pitch=0,roll=0):
    a,b,c=np.radians([yaw,pitch,roll]); Z=np.array([[np.cos(a),-np.sin(a),0],[np.sin(a),np.cos(a),0],[0,0,1]]); Y=np.array([[np.cos(b),0,-np.sin(b)],[0,1,0],[np.sin(b),0,np.cos(b)]]); X=np.array([[1,0,0],[0,np.cos(c),-np.sin(c)],[0,np.sin(c),np.cos(c)]]); return Z@Y@X
def place(M,R=np.eye(3),at=(0,0,0),pivot=(0,0,0),under=None):
    """everything added from now on is turned about pivot and moved; None ends it"""
    if R is None: M.warp=under; return
    A,P=V(*at),V(*pivot); g=lambda p,n,part:((p-P)@R.T+P+A,n@R.T); M.warp=g if under is None else (lambda p,n,part:under(*g(p,n,part),part))
def diver(M,at,yaw=0,pitch=-20):
    if "bare" in sys.argv: return
    place(M,turn(yaw,pitch),at); q=lambda c,s,h,R=np.eye(3):box(M,V(*c),s,hx(h),R)
    q((0,0,0),(2.0,2.0,1.0),'#c9bfa8'); q((-1.05,0,0),(.35,2.04,1.04),'#6d4a2c'); q((1.6,0,.05),(1.15,1.15,1.15),'#a06f4e'); q((1.85,0,.28),(.85,1.25,.95),'#2a1a14'); q((1.6,0,.1),(.5,1.22,.9),'#2a1a14')
    q((-2.2,.52,-.1),(2.1,.9,.9),'#4a3a2c',turn(0,8)); q((-2.2,-.52,.1),(2.1,.9,.9),'#4a3a2c',turn(0,-10)); q((1.6,1.5,-.1),(2.,.8,.8),'#b9ad95',turn(20,0)); q((.5,-1.5,-.7),(2.,.8,.8),'#b9ad95',turn(-10,40)); lamp(M,(2.9,1.95,-.3),.36); place(M,None)
def studio(amb=.95,sun=3.4,rot=(48,0,30)):
    stage(); w=bpy.context.scene.world.node_tree; w.nodes['Background'].inputs[1].default_value=amb; bpy.data.objects['s'].rotation_euler=[math.radians(a) for a in rot]; bpy.data.lights['s'].energy=sun; bpy.data.lights['s'].angle=.12
    l=bpy.data.lights.new('rim','SUN'); l.energy=1.1; l.color=(.75,.95,1); o=bpy.data.objects.new('rim',l); o.rotation_euler=(math.radians(60),0,math.radians(205)); bpy.context.collection.objects.link(o)
def run(name,build,views,size=(0,0,0)):
    """python3 NAME.py SCALE VIEW..: views are (camera, look at, lens, (w,h))"""
    t0=time.time(); studio(); M=Mesh(); build(M); A=np.concatenate(M.P).reshape(-1,3)[::97]; print(name,'triangles',M.tris,'pieces',M.build(name),round(time.time()-t0),flush=True); np.save(f'/tmp/sa/{name}_len.npy',np.ptp(A,axis=0)); bpy.context.scene.render.film_transparent=True; sc=float(sys.argv[1]); c=-8
    def fit(p,l,f,r,m=.90):                                                        # same direction, everything in the picture
        p,l=V(*p),V(*l); d=unit(l-p); R=unit(np.cross(d,V(0,0,1))); U=np.cross(R,d)
        for _ in range(4): q=A-p; z=q@d; u,v=(q@R)/z,(q@U)/z; l=p+(d+R*(u.max()+u.min())/2+U*(v.max()+v.min())/2)*np.linalg.norm(l-p); d=unit(l-p); R=unit(np.cross(d,V(0,0,1))); U=np.cross(R,d)
        q=A-p; z=q@d; u,v=np.ptp((q@R)/z),np.ptp((q@U)/z); return tuple(p),tuple(l),36*m/max(u,v*r[0]/r[1]),r
    for k in [int(a) for a in sys.argv[2:] if a!="bare"]: p,l,f,r=(fit(*views[0]) if k==0 else views[1]) if k<2 else [((c,-420,0),(c,0,0),220,(1600,640)),((c,-.5,420),(c,0,0),220,(1600,800))][k-2]; shoot(f'/tmp/sa/{name}_{k}{"b" if "bare" in sys.argv else ""}.png',p,l,f,(int(r[0]*sc),int(r[1]*sc)),12 if sc<.7 else 24)
    print('done',round(time.time()-t0),flush=True)
def prop(M,rows,anchor=0.):
    """proportions, measured against the real animal: rows of x, length factor, width factor, height factor, axis y, axis z.
    Everything added afterwards (skin, eyes, teeth, fins) follows, until place(M,None)."""
    r=np.array(sorted(rows),float); xs=np.linspace(-60,60,2401); v=PC(r[:,0],r[:,1:],axis=0)(np.clip(xs,r[0,0],r[-1,0])); L=np.concatenate([[0],np.cumsum((v[1:,0]+v[:-1,0])/2*np.diff(xs))]); L-=np.interp(anchor,xs,L); L+=anchor
    def g(p,n,part):
        x=p[...,0]; f=[np.interp(x,xs,v[:,i]) for i in range(5)]; q=np.stack([np.interp(x,xs,L),f[3]+(p[...,1]-f[3])*f[1],f[4]+(p[...,2]-f[4])*f[2]],-1); return q,(unit(n/np.stack(f[:3],-1)) if n is not None else n)
    M.warp=g
