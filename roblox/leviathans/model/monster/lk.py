"""Leviathan kit: the feral drake's own method (light meshes, painted markings), 1 unit = 10 studs, water at z = 0."""
import sys; sys.path[:0]=['/tmp/o1','/tmp/m']
from four3 import *
import bpy, numpy as np, math
from mathutils import Vector
import kit3
def tube(M,ctl,paint,n=10,sides=8,flat=1.,cell=.13,up=V(0,0,1)):
    c=np.asarray(ctl,float)[:,:3]; d=unit(c[1]-c[0]); up=np.asarray(up,float)
    if abs(d@up)>.9: up=V(1,0,0) if abs(d[0])<.9 else V(0,1,0)
    return kit3.tube(M,ctl,paint,n,sides,flat,cell,up)
def ramp(s): return np.array([hx(c) for c in s.split()])
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def tone(R,t):
    s=np.clip(t,0,.999)*(len(R)-1); i=s.astype(int); f=ss(.66,.84,s-i)[:,None]; return R[i]*(1-f)+R[i+1]*f
def mixc(a,b,t): t=np.clip(t,0,1)[:,None]; return a*(1-t)+b*t
def tri(x): return np.abs(x%1-.5)*2      # 1 at whole numbers, 0 between
EYEK=1.
class Xf:
    """a frame with an own stretch per axis (wide skulls, flat skulls)"""
    def __init__(s,o=(0,0,0),R=np.eye(3),k=1.,w=(1,1,1)): s.o=V(*o); s.R=np.asarray(R,float); s.k=k; s.w=V(*w)
    def __call__(s,q): return s.o+s.k*((np.asarray(q,float)*s.w)@s.R.T)
    def inv(s,p): return (p-s.o)@s.R/s.k/s.w
    def d(s,v): return np.asarray(v,float)@s.R.T
    def then(s,o,R,k=1.): return Xf(s(o),s.R@R,s.k*k,s.w)
def put(M,C,faces,X,paint,cell=.13):
    """a sculpt onto the model; paint(q,n,shade) in the sculpt's own space"""
    T,S=C.light(faces)
    def f(p,x,n):
        q=X.inv(p); m=n@X.R; return paint(q,m,C.shade(q,m))
    M.add(X(T),f,None,X.d(S),cell=cell)
def spine(ctl,n):
    """even steps along a path; rows x,y,z"""
    q=curve(ctl,1200)[:,:3]; L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; s=np.linspace(0,L[-1],n); return np.stack([np.interp(s,L,q[:,i]) for i in range(3)],1),s
class Trunk:
    """a long body: even grid, so it bends without tearing. R(s) radius, sec(a,s)->(side,up) factors"""
    def __init__(b,ctl,rows,sides,R,sec,up=V(0,0,1)):
        b.P,b.s=spine(ctl,rows); b.t,b.N,b.S=carry(b.P,up); b.L=b.s[-1]; b.R=R; a=np.linspace(0,2*np.pi,sides,endpoint=False); b.a=a; A,SS=np.meshgrid(a,b.s); y,z=sec(A,SS); r=R(b.s)[:,None]
        b.Q=b.P[:,None]+b.S[:,None]*(y*r)[...,None]+b.N[:,None]*(z*r)[...,None]; b.UV=np.stack([SS,A/(2*np.pi)],-1)
    def draw(b,M,paint,cell=.13): M.grid(b.Q,b.UV,paint,close=True,soft=True,cell=cell)
    def at(b,s): f=lambda A:np.array([np.interp(s,b.s,A[:,i]) for i in range(3)]); return f(b.P),unit(f(b.t)),unit(f(b.N)),unit(f(b.S)),float(b.R(np.array([s]))[0])
    def skin(b,s,a):
        i=np.clip(s/b.L*(len(b.s)-1),0,len(b.s)-1.001); i0=int(i); j=(a%(2*np.pi))/(2*np.pi)*len(b.a); j0=int(j)%len(b.a); f,g=i-i0,j-int(j); j1=(j0+1)%len(b.a); Q=b.Q
        return (Q[i0,j0]*(1-g)+Q[i0,j1]*g)*(1-f)+(Q[i0+1,j0]*(1-g)+Q[i0+1,j1]*g)*f
def limb(M,ctl,paint,n=14,sides=9,cell=.13,flat=1.,up=V(0,0,1)):
    """ctl rows x,y,z,r with knuckles where r swells"""
    return tube(M,ctl,lambda p,x,n_:paint(p,x[:,0],np.minimum(x[:,1],1-x[:,1])*2,n_),n,sides,flat,cell,up)
def plate(M,base,d,out,L,W,H,paint,shape=(.55,1.,.95,.6,.05),bend=0.,cell=.13):
    """a thick plate: rib in the middle, bevelled edge, lies along d, faces out"""
    d=unit(d); out=unit(out-d*(out@d)); sd=np.cross(out,d); k=len(shape); u=np.linspace(0,1,k); w=np.array(shape)*W/2; c=base+d*(u*L)[:,None]+out*(bend*L*u**2)[:,None]; h=H*(1-.55*u)
    X=np.array([-1,-.72,0,.72,1]); Z=np.array([0,.62,1,.62,0]); Q=c[:,None]+sd*(w[:,None]*X)[...,None]+out*(h[:,None]*Z)[...,None]; UV=np.stack(np.meshgrid(u,X,indexing='ij'),-1)
    M.grid(Q,UV,lambda p,x,n:paint(x[:,0],x[:,1],p),both=True,cell=cell)
def web(M,A,B,paint,ru=10,rv=6,lim=.25,belly=.0,cell=.13,torn=None):
    """skin between two rays A(u), B(u) (arrays n,3), hollow at the rim"""
    U,W=np.meshgrid(np.linspace(0,1,ru),np.linspace(0,1,rv),indexing='ij'); uu=U*(1-lim*np.sin(np.pi*W)**.8); ev=lambda C:np.stack([np.interp(uu*(len(C)-1),np.arange(len(C)),C[:,i]) for i in range(3)],-1); a,b=ev(A),ev(B); Q=a*(1-W)[...,None]+b*W[...,None]
    n=unit(np.cross(A[-1]-A[0],B[-1]-A[0])); Q=Q+n*(belly*np.sin(np.pi*W)*U)[...,None]
    def f(p,x,nn):
        c,g=paint(p,x[:,0],x[:,1],x[:,2]); g=np.broadcast_to(g,(len(p),)).copy()
        if torn is not None: g[torn(p,x[:,0],x[:,1])]=-1
        return c,g
    M.grid(Q,np.stack([U,W,uu],-1),f,both=True,cell=cell,soft=True)
def eye(M,c,out,ax,r,iris,gaze,hide,ink,open_=.6,axis=1.75,pupil='slit',cell=.05):
    """a real eye: a swell of hide, heavy lids, a wet ball turned to what it hunts"""
    r=r*EYEK; out=unit(out); ax=unit(ax-out*(ax@out)); up=np.cross(out,ax); up=up if up[2]>0 else -up; B=np.stack([ax,up,out],1)
    if np.linalg.det(B)<0: B[:,0]*=-1
    C=Clay((-2.7,-1.9,-1.3),(2.7,1.9,1.7),.085); C.ball((0,0,-.10),(axis*1.12,1.18,.98),.3); C.cone((-axis*.95,.10,.42),(.2,.80,.98),.16,.32,.25); C.cone((.2,.80,.98),(axis*.95,.16,.42),.32,.15,.25); C.cone((-axis*.85,-.12,.55),(0,-.60,.86),.12,.19,.18); C.cone((0,-.60,.86),(axis*.85,-.10,.55),.19,.12,.18)
    C.F=np.maximum(C.F,-(C.X[...,2]+.30)).astype('f'); C.ball((0,.02,1.0),(1.22,.60*open_+.04,.85),.10,cut=True)
    def lid(q,n,sh):
        rim=np.abs(np.hypot(q[:,0]/1.30,(q[:,1]-.02)/(.60*open_+.13))-1)<.13; e=ss(1.0,2.0,np.hypot(q[:,0]/1.05,q[:,1])); col=mixc(np.minimum(hide*1.3,1),hide*.8,e); fold=np.abs(np.sin(np.hypot(q[:,0]*.8,q[:,1]*1.25)*7.5))<.16; col[fold&(q[:,2]>.2)]*=.65; col[rim&(q[:,2]>.35)]=ink
        return col*(1-.75*sh)[:,None],np.zeros(len(q))
    X=Xf(c,B,r); put(M,C,560,X,lid,cell*r)
    n=16; th=np.linspace(0,np.pi*.62,9); ph=np.linspace(0,2*np.pi,n,endpoint=False); q_=unit((np.asarray(gaze,float)-c)@B); q_=np.clip(q_[:2]/max(q_[2],.3),[-.42,-.28],[.42,.28]); g=unit(V(q_[0],q_[1],1)); a=unit(np.cross(V(0,0,1)@B,g)); b=np.cross(g,a); R=.80; o=V(0,0,.08)
    Q=o+R*(np.cos(th)[:,None,None]*g+np.sin(th)[:,None,None]*(np.cos(ph)[None,:,None]*a+np.sin(ph)[None,:,None]*b)); UV=np.stack(np.meshgrid(th,ph/(2*np.pi),indexing='ij'),-1)
    def ball(p,x,nn):
        q=(X.inv(p)-o); X_,Y,Z=q@a/R,q@b/R,q@g/R; d=np.where(Z>0,np.hypot(X_,Y),9); k=np.arctan2(Y,X_); col=np.tile(ink*1.5,(len(p),1)); ir=d<.70; col[ir]=mixc(iris*1.05,iris*.28,ss(.30,.70,d+.05*np.sin(k*23)))[ir]; col[np.abs(d-.70)<.05]=ink*.5
        pu=(np.abs(Y)<.13*np.clip(1.25-np.abs(X_)*1.1,0,1))&(np.abs(X_)<.52) if pupil=='slit' else (d<.30 if pupil=='round' else (np.abs(X_)<.13*np.clip(1.25-np.abs(Y)*1.1,0,1))&(np.abs(Y)<.5)); col[pu]=.002; hi=np.hypot(X_+.26,(Y-.06)*1.6)<.11
        if globals().get('WET'): col[ir]*=.75+.5*np.abs(np.sin(k[ir]*9))[:,None]; col=col+(1.7*np.exp(-(np.hypot(X_+.26,(Y-.06)*1.3)/.075)**2)*(Z>0))[:,None]; pu=pu&~hi
        return col,np.where(ir&~pu,.5,0)
    M.grid(X(Q),UV,ball,close=True,soft=True,cell=.035*r)
def tooth(M,b,d,L,r,col,root,bend=V(0,0,0),cell=.06):
    b=np.asarray(b,float); d=unit(d); tube(M,[(*(b-d*L*.08),r),(*(b+d*L*.35+np.asarray(bend)*.15*L),r*.86),(*(b+d*L*.72+np.asarray(bend)*.55*L),r*.5),(*(b+d*L+np.asarray(bend)*L),.01)],lambda p,x,n:(mixc(root,col,ss(.05,.5,x[:,0]))*(1-.22*(tri(x[:,0]*4.3)<.10))[:,None],np.zeros(len(p))),5,6,cell=cell)
def strands(M,A,B,n,r,sag,seed,mat):
    """slime or sinew hung between two edges, given as arrays of points"""
    g=np.random.default_rng(seed)
    for i in range(n):
        u=g.uniform(); k=u*(len(A)-1); j=min(int(k),len(A)-2); a=A[j]+(A[j+1]-A[j])*(k-j); v=np.clip(u+g.normal()*.10,0,1); k=v*(len(B)-1); j=min(int(k),len(B)-2); b=B[j]+(B[j+1]-B[j])*(k-j); L=np.linalg.norm(b-a); w=r*g.uniform(.5,1.3); limb(M,[(*a,w*1.5),(*(a*.7+b*.3-V(0,0,sag*L*.8)),w*.55),(*(a*.35+b*.65-V(0,0,sag*L)),w*.42),(*b,w*1.3)],mat,14,5,.10)
def sinews(M,A,B,rows,mat,down=V(0,0,-1),bury=.5,foot=None):
    """wet strands between two edges, rooted in the flesh: rows of (u, v, radius, sag, kind); kind 0 whole, 1 snapped, 2 forked, 3 a stump from below"""
    foot=bury if foot is None else foot; A,B=np.asarray(A,float),np.asarray(B,float); ev=lambda C,t:np.array([np.interp(t*(len(C)-1),np.arange(len(C)),C[:,i]) for i in range(3)])
    for i,(u,v,r,sag,kind) in enumerate(rows):
        a,b=ev(A,u),ev(B,v)
        if kind==3: a,b=b,a
        d=b-a; L=np.linalg.norm(d); d=d/L; sd=unit(np.cross(d,down)+V(1e-6,0,0)); g=down*(1 if kind!=3 else .3); wv=.05*L*math.sin(i*2.3); p=lambda t,k=0.:a+d*L*t+g*sag*L*4*(t*(1-t))**1.0*(1+.5*(t-.3))+sd*(wv*math.sin(t*5)+k)
        if kind in (0,2): limb(M,[(*(a-d*bury*L),r*2.6),(*p(.0),r*2.),(*p(.16),r*1.15),(*p(.5),r*.62),(*p(.84),r*1.05),(*p(1.),r*1.7),(*(b+d*foot*L),r*2.)],mat,22,7,.09)
        else: e=p(.42)+g*L*(.30 if kind==1 else -.05)+sd*L*.10; limb(M,[(*(a-d*bury*L),r*2.6),(*p(.0),r*2.),(*p(.18),r*1.1),(*p(.36),r*.75),(*((p(.42)+e)/2+sd*L*.05),r*.5),(*e,.01)],mat,16,7,.09)
        if kind==2: q=ev(B,min(1,v+.13)); limb(M,[(*(p(.42)-d*.04*L),r*.5),(*p(.52),r*.62),(*((p(.55)+q)/2+down*sag*L),r*.42),(*q,r*1.3),(*(q+d*foot*L),r*1.5)],mat,14,6,.09)
# ---- the world round them
def heaven(lo,hi,sun=(50,62),power=3.4,col=(1,.95,.88),amb=.95,mid=None):
    stage(); nt=bpy.data.worlds['w'].node_tree; rp=[n for n in nt.nodes if n.type=='VALTORGB'][0].color_ramp.elements; rp[0].position=.0; rp[0].color=(*hx(lo),1); rp[1].color=(*hx(hi),1); rp[1].position=.6
    if mid: e=rp.new(.18); e.color=(*hx(mid),1)
    nt.nodes['Background'].inputs[1].default_value=amb; l=bpy.data.objects['s']; l.data.energy=power; l.data.color=col; l.data.angle=.05; l.rotation_euler=(math.radians(sun[0]),0,math.radians(sun[1]))
def swell(x,y,h): return h*(.55*np.sin(.115*x+.05*y)+.35*np.sin(.21*y-.09*x+1.3)+.25*np.sin(.33*x+.27*y+.6)+.10*np.sin(.8*x-.55*y))
def foam_ring(c,h,ex,ey,colour,hole=None,N=1500):
    """pale rings on the water as a picture with soft edges, so no triangle shows in the line"""
    cx,cy,rx,ry=c; m=min(rx,ry); w=min(1.,3.5/max(m,1)); reach=1.25+1.3*w; u=np.linspace(-reach,reach,N,dtype='f'); U,W=np.meshgrid(u,u); x=cx+U*rx; y=cy+W*ry; p=np.stack([x,y,np.zeros_like(x)],-1).reshape(-1,3); b=wob(p*V(.22,.55,1),1.,2).reshape(N,N); a=wob(p*V(.05,.16,1),1.).reshape(N,N)
    an=np.arctan2(W,U); r=np.hypot(U,W); e=(r+.09*np.sin(an*7+1)+.06*np.sin(an*13)+.05*b-1)/w; px=2*reach/N/w*1.6; band=lambda d,k:np.clip((k-d)/px+.5,0,1)
    A=np.maximum.reduce([band(np.abs(e-.10),.13*np.clip(.75+.5*b,.35,1.2)),band(np.abs(e-.6),.055)*np.clip((b+.2)*9,0,1),band(np.abs(e-1.15),.032)*np.clip(a*9,0,1)])
    im=bpy.data.images.new('foam',N,N,alpha=False,float_buffer=True); im.colorspace_settings.name='Non-Color'; im.pixels.foreach_set(np.stack([A,A,A,np.ones_like(A)],-1).astype('f').ravel()); im.pack()
    k=110; g=np.linspace(-reach,reach,k); X,Y=np.meshgrid(cx+g*rx,cy+g*ry); Z=swell(X,Y,h)/(1+(np.hypot(X-ex,Y-ey)/170)**2)+.07
    if hole is not None: Z=Z-hole[2]*np.exp(-(np.hypot(X-hole[0],Y-hole[1])/hole[3])**2)
    vs=np.stack([X,Y,Z],-1).reshape(-1,3); q=np.arange(k*k).reshape(k,k); F=np.stack([q[:-1,:-1],q[:-1,1:],q[1:,1:],q[1:,:-1]],-1).reshape(-1,4); me=bpy.data.meshes.new('foam'); me.from_pydata(vs.tolist(),[],F.tolist()); uv=me.uv_layers.new(); t=np.linspace(0,1,k); UV=np.stack(np.meshgrid(t,t),-1).reshape(-1,2); uv.data.foreach_set('uv',UV[F.ravel()].astype('f').ravel())
    mt=bpy.data.materials.new('foam'); mt.use_nodes=True; nt=mt.node_tree; B=nt.nodes['Principled BSDF']; B.inputs['Base Color'].default_value=(*colour,1); B.inputs['Roughness'].default_value=.8; I=nt.nodes.new('ShaderNodeTexImage'); I.image=im; I.extension='CLIP'; nt.links.new(I.outputs['Color'],B.inputs['Alpha']); me.materials.append(mt); o=bpy.data.objects.new('foam',me); o.visible_shadow=False; bpy.context.collection.objects.link(o)
def sea(pal,haze,pos,look,h=.7,foam=(),far=(90,330),wake=(),fov=62,px=.0042,hole=None):
    """painted water, laid out from the camera: calm flat strokes, pale rings where something breaks the surface"""
    G=Mesh(); P=ramp(pal); H=hx(haze)*bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value; ex,ey=pos[0],pos[1]; a0=math.atan2(look[1]-ey,look[0]-ex); an=a0+np.radians(np.linspace(-fov,fov,150)); rs=10*1.04**np.arange(136)
    def f(p,x,n):
        q=np.hypot(p[:,0]-ex,p[:,1]-ey); a=wob(p*V(.05,.16,1),1.);b=wob(p*V(.22,.55,1),1.,2); c_=wob(p*V(.6,1.5,1),1.,4)*ss(120,40,q); t=.40+.24*a+.18*b+.10*c_+.24*np.clip(p[:,2]/max(h,.01),-1,1); col=tone(P[:-1],t); fo=np.zeros(len(p),bool)
        for (cx,cy,rx,ry) in foam:
            e=np.hypot((p[:,0]-cx)/rx,(p[:,1]-cy)/ry); an_=np.arctan2(p[:,1]-cy,p[:,0]-cx); j=.09*np.sin(an_*7+1)+.06*np.sin(an_*13); col=np.where(((e+j<1.0)&(hole is None))[:,None],col*.7,col)
        for (ax_,ay,bx,by,w0,w1) in wake:
            D=V(bx-ax_,by-ay); L=np.linalg.norm(D); D=D/L; u=((p[:,0]-ax_)*D[0]+(p[:,1]-ay)*D[1])/L; v=np.abs(-(p[:,0]-ax_)*D[1]+(p[:,1]-ay)*D[0]); w=w0+(w1-w0)*u; fo|=(u>0)&(u<1)&(np.abs(v-w+.4*b)<.22*(1.2-u))
        cut=np.zeros(len(p),bool)
        if hole is not None:
            hx_,hy=p[:,0]-hole[0],p[:,1]-hole[1]; r_=np.hypot(hx_,hy); sw=np.arctan2(hy,hx_)/(2*np.pi); z_=ss(hole[3]*1.9,hole[3]*1.2,r_); st=tri(sw*5+np.log(np.maximum(r_,.5))*1.9+.10*b)>.72; col=mixc(col,np.tile(P[0]*.8,(len(p),1)),z_*.55); col=np.where((st&(z_>.05))[:,None],P[3]*(.75+.25*z_)[:,None],col); fo|=(tri(sw*5+np.log(np.maximum(r_,.5))*1.9+.10*b+.18)>.95)&(z_>.2); cut=r_<hole[4]
        col[fo]=P[-1]; return mixc(col,H,ss(far[0],far[1],q)),np.where(cut,-1.,np.where(q>far[1]*.98,1.,0.))
    for i in range(0,135,9):
        r=rs[i:i+10]; A,Rr=np.meshgrid(an,r); X=ex+Rr*np.cos(A); Y=ey+Rr*np.sin(A); Zz=swell(X,Y,h)/(1+(Rr/170)**2); Zz=Zz if hole is None else Zz-hole[2]*np.exp(-(np.hypot(X-hole[0],Y-hole[1])/hole[3])**2); Q=np.stack([X,Y,Zz],-1).transpose(1,0,2); G.grid(Q,np.zeros(Q.shape[:2]+(2,)),f,cell=max(r[0]*px,.03)*1.0,soft=True)
    G.build('sea'); [foam_ring(c,h,ex,ey,P[-1],hole) for c in foam]
def man(M,at,yaw,c='#8c3f33',k=.1):
    R=rot(yaw,0); B=lambda q,s,col: box(M,at+k*(R@V(*q)),np.array(s)*k,hx(col),R)
    for y in (-.5,.5): B((0,y,1),(.98,.98,2),'#31405a')
    B((0,0,3),(1,2,2),c); B((0,0,4.6),(1.2,1.2,1.2),'#d9ab84'); B((-.06,0,5.05),(1.35,1.35,.5),'#4a3222')
    for y in (-1.5,1.5): B((0,y,3),(.98,.98,2),'#d9ab84')
def ship(at,yaw,L=20.,sail='#7d2b2a',heel=0.,crew=True,masts=(0,1,2)):
    """a warship 200 studs long, so size can be read"""
    M=Mesh(); X=Xf(at,rot(yaw,0,heel),L/20); W1,W2,W3=hx('#3a2a22'),hx('#5a4030'),hx('#8a6a48'); u=np.linspace(0,1,17); x=-9+18.5*u; bm=2.3*np.sin(np.pi*np.clip(.16+.80*u,0,1))**.62; bm[-1]=.10; bm[0]=1.35; dk=1.75+1.5*(1-u)**3+1.2*u**5; kl=-1.25+1.0*ss(.82,1,u)+.35*ss(.2,0,u)
    sec=[(-1,1),(-1.03,.55),(-.86,.12),(-.45,-.6),(0,-1),(.45,-.6),(.86,.12),(1.03,.55),(1,1)]; Q=np.array([[X((x[i],s*bm[i],(dk[i] if z==1 else (z*dk[i] if z>0 else -z*kl[i])))) for s,z in sec] for i in range(17)]); UV=np.stack(np.meshgrid(u,np.linspace(0,1,9),indexing='ij'),-1)
    def hull(p,_,n):
        q=X.inv(p); z=q[:,2]; k=tri(z*2.4+.02*np.sin(q[:,0])); c=np.where((k>.86)[:,None],W1,W2)*(.92+.16*np.sin(np.floor(z*2.4)*5.1))[:,None]; c[(z<.35)]=W1*.8; dz=np.interp(q[:,0],x,dk); c[np.abs(z-dz+.28)<.13]=W3; po=(np.abs(z-dz+.95)<.17)&(tri(q[:,0]/1.25+.5)<.30)&(np.abs(q[:,0])<6.6); c[po]=W1*.35; return c,np.zeros(len(p))
    M.grid(Q,UV,hull,both=True,cell=.10); D=np.array([[X((x[i],s*bm[i]*.96,dk[i]-.35)) for s in (-1,0,1)] for i in range(17)]); M.grid(D,np.zeros((17,3,2)),lambda p,_,n:(np.where((tri(X.inv(p)[:,1]*3)>.85)[:,None],W2*.8,W3*.85),np.zeros(len(p))),both=True,cell=.12)
    M.grid(np.stack([Q[0],np.repeat(X((x[0],0,.6))[None],9,0)]),np.zeros((2,9,2)),lambda p,_,n:(np.where((tri(X.inv(p)[:,2]*2.4)>.86)[:,None],W1,W2),np.zeros(len(p))),both=True,cell=.1)
    wood=lambda p,x,n:(np.where((tri(x[:,0]*9)>.9)[:,None],W1,W2),np.zeros(len(p)))
    limbs=[m for i,m in enumerate([((-5.4,0),11.),((-.3,0),14.5),((4.9,0),12.)]) if i in masts]
    tube(M,[(*X((8.2,0,2.4)),.22),(*X((13.4,0,4.8)),.06)],wood,4,6); S=hx(sail); S2=S*.62; S3=np.minimum(S*1.45,1)
    for (mx,my),H in limbs:
        tube(M,[(*X((mx,0,1.)),.24),(*X((mx,0,H*.6)),.17),(*X((mx,0,H+1)),.05)],wood,5,6)
        for a,b,w in ((.20,.56,3.5),(.58,.82,2.7),(.84,.98,1.8)):
            if H<11.5 and a==.84: continue
            z0,z1=1+a*H,1+b*H; tube(M,[(*X((mx+.1,-w,z1)),.09),(*X((mx+.1,w,z1)),.09)],wood,3,5,up=V(1,0,0)); U,Vv=np.meshgrid(np.linspace(0,1,6),np.linspace(-1,1,7),indexing='ij'); Qs=np.stack([mx+.25+.95*np.sin(np.pi*U*.85)*(1-.35*Vv**2),Vv*w*(1-.10*(1-U)-.05*U),z1-(z1-z0)*U+.25*U*Vv**2],-1)
            M.grid(X(Qs),np.stack([U,Vv],-1),lambda p,x,n:(np.where((tri(x[:,1]*2.5)>.90)[:,None],S2,np.where((x[:,0]>.84)[:,None],S2,np.where((x[:,0]<.2)[:,None],S3,S))),np.zeros(len(p))),both=True,cell=.12,soft=True)
    for (mx,_),H in limbs:
        for s in (-1,1):
            for dx in (-.9,0,.9): tube(M,[(*X((mx+dx-.4,s*2.1,2.0)),.035),(*X((mx,0,H*.86)),.02)],lambda p,x,n:(np.tile(W1*.6,(len(p),1)),np.zeros(len(p))),2,3)
    for s in (-.9,.9): box(M,X((-9.1,s,3.6)),np.array((.3,.3,.45))*L/20,hx('#ffcf86'),X.R)
    M.G[-1]=np.ones_like(M.G[-1]); M.G[-2]=np.ones_like(M.G[-2])
    if crew:
        for q,yw in (((-6.8,.6,2.75),0),((-2.5,-.9,1.6),40),((1.6,.8,1.5),-30),((3.2,-.7,1.5),80),((6.9,.2,1.9),0)): man(M,X(q),yaw+yw,k=.1*L/20*1.0)
    return M.build('ship')
def view(path,pos,look,lens,res,samples=24): shoot(path,pos,look,lens,(int(res[0]),int(res[1])),samples)
