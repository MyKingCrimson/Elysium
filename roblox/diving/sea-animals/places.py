"""the eight dive places in 3D with the animals in them: python3 places.py SCALE LETTER.. -> /tmp/sa/place_LETTER.jpg
The water is painted into every material: colour by height in the picture, thicker with distance. x right, y away, z up, 1 unit = 1 stud."""
import sys,importlib
SC=float(sys.argv[1]); WANT=sys.argv[2:]; sys.argv=['places','1','bare']
from sea import *
from PIL import Image,ImageFilter
R_=np.random.default_rng(11); U_=lambda a,b,n=None:R_.uniform(a,b,n)
STONE=ramp('#4f4a3c','#7d745c','#a89c7c','#cdc3a0'); WOOD=ramp('#2a1a14','#4d3021','#75492e','#a3704a'); IRON=ramp('#1d2022','#363c3c','#59605c'); BONE=ramp('#6f5c40','#b39d72','#e0cfa2','#f6ebca')
def pt(R,s=.5,up=.30,k=.0,spots=None):
    """hard painted patches, lighter on top"""
    def f(p,x,n):
        t=.42+k+.17*wob(p,s)+.07*wob(p,s*3.1)+up*n[:,2]; c=pal(np.clip(t,0,1),R)
        if spots: d,_,q=cells(p,spots[1],3); m=(d<spots[2])&(q>.4); c[m]=hx(spots[0])
        return c,np.zeros(len(p))
    return f
def glowp(c,g=1.): c=hx(c); return lambda p,x,n:(np.tile(c,(len(p),1)),np.full(len(p),g))
def block(M,c,size,P,R=np.eye(3),j=.0,cell=.6,taper=1.):
    h=np.array(size)/2; q=[]
    for a in (-1,1):
        for b in (-1,1):
            for d in (-1,1): k=taper if d>0 else 1; q.append(V(*c)+R@(V(a*k,b*k,d)*h+U_(-j,j,3)))
    q=np.array(q); T=[]
    for f in ((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)): T+=[q[[f[0],f[1],f[2]]],q[[f[0],f[2],f[3]]]]
    M.add(np.array(T),P,cell=cell)
def ground(M,hf,P,xr,yr,st=2.6,flip=False,cell=1.):
    x=np.arange(*xr,st); y=np.arange(*yr,st); X,Y=np.meshgrid(x,y,indexing='ij'); X=X+U_(-.3,.3,X.shape)*st; Y=Y+U_(-.3,.3,X.shape)*st; Q=np.stack([X,Y,hf(X,Y)+U_(-.13,.13,X.shape)*st],-1); a,b,c,d=Q[:-1,:-1],Q[1:,:-1],Q[1:,1:],Q[:-1,1:]; T=np.concatenate([np.stack([a,b,c],2).reshape(-1,3,3),np.stack([a,c,d],2).reshape(-1,3,3)]); T=T[:,::-1] if flip else T
    M.add(T,P,cell=cell)
def rock(M,c,r,P,cell=.6):
    th=np.linspace(0,np.pi,6); ph=np.linspace(0,2*np.pi,8,endpoint=False); Q=np.stack([np.sin(th)[:,None]*np.cos(ph),np.sin(th)[:,None]*np.sin(ph),np.cos(th)[:,None]*np.ones(8)],-1)*(1+U_(-.2,.2,(6,8,1))); Q[0]=Q[0].mean(0); Q[-1]=Q[-1].mean(0); M.grid(V(*c)+Q*np.array(r),np.zeros((6,8,2)),P,close=True,cell=cell)
def kelp(M,b,h,P,n=11,w=1.,sway=2.4):
    b=V(*b); a=U_(0,6.28); q=[(*(b+V(math.sin(a+i*1.1)*sway*i/5,math.cos(a+i*.9)*sway*i/5,h*i/5)),.26*w*(1.15-i/6)) for i in range(6)]; pp,tt,_,_=tube(M,q,solid('#1c3314','#4c6a26','#8fa23e'),22,4,cell=.6)
    for i in range(1,22,max(1,22//n)): 
        t=U_(0,6.28); leaf(M,pp[i],V(math.cos(t),math.sin(t)*.7,.45),V(0,.3,1),U_(3.2,5.2)*w,1.1*w,P,bend=-.25,cell=.4)
def lf(a,b,c): a,b,c=hx(a),hx(b),hx(c); return lambda u,v,p:(mixc(a,mixc(b,c,ss(.6,1,u)),ss(0,.55,u))*np.where(v>0,1.12,.80)[:,None],np.zeros(len(u)))
def shoal(M,c,n,sp,a,b,s=1.1,yaw=0.):
    f=lambda u,v,p:(np.where((v>0)[:,None],hx(a),hx(b)),np.zeros(len(u)))
    for _ in range(n): o=V(*c)+R_.normal(0,1,3)*V(*sp); d=V(math.cos(yaw+U_(-.2,.2)),math.sin(yaw),U_(-.1,.1)); leaf(M,o,d,V(0,0,1),s*U_(.8,1.3),s*.5,f,shape=(.1,.9,1,.4,.15,.7),cell=.3)
def house(M,at,yaw,w=20,d=15,h=11,roof=9,P=None,RF=None):
    P=P or pt(ramp('#8f7d52','#c9b680','#e8d9a8','#fbf1c8'),.35); RF=RF or ramp('#5a2d1a','#8f4a28','#bd6c3c','#dc9a62'); Z=turn(yaw,0,U_(-3,3)); O=V(*at); q=lambda x,y,z:O+Z@V(x,y,z); T=solid('#33231a'); B=pt(WOOD,.8,.1,-.25)
    block(M,q(0,0,h/2),(w,d,h),P,Z,cell=.5)
    for s in (1,-1): M.add(np.array([[q(s*w/2,-d/2,h),q(s*w/2,d/2,h),q(s*w/2,0,h+roof)][::s]]),P,cell=.5)
    for s in (1,-1):                                                                # tiles in rows, some gone
        for i in range(7):
            for k in range(10):
                if U_(0,1)<.10: continue
                u=(i+.5)/7; n=unit(V(0,s*roof,d/2)); x=-w/2-1+(k+.5)*(w+2)/10; c=q(x,s*(d/2+1.2)*(1-u),h-1.2*roof/(d/2)*0+roof*u-.9*(1-u))+Z@n*(.25+.12*(i%2)); e=unit(V(0,-s*d/2,roof)); R=Z@np.stack([V(1,0,0),e,np.cross(V(1,0,0),e)],1); block(M,c,((w+2)/10*.97,math.hypot(d/2,roof)/7*1.25,.35),pt(RF,.9,.12,U_(-.2,.22)),R@turn(U_(-3,3)),.06,cell=.7)
    for f,(a,b) in ((-1,(d,w)),):
        for x in (-w/2+.3,-w/6,w/6,w/2-.3): block(M,q(x,-d/2-.1,h/2),(.8,.5,h),B,Z,.04)
        for z in (.4,h*.52,h-.3): block(M,q(0,-d/2-.12,z),(w,.5,.8),B,Z,.04)
        block(M,q(-w/3,-d/2-.12,h*.76),(.6,.45,h*.6),B,Z@turn(0,0,0)@turn(0,40)); block(M,q(w/3,-d/2-.12,h*.76),(.6,.45,h*.6),B,Z@turn(0,-40)); D=pt(ramp('#120d08','#1d150e','#241a12'),.5,0); block(M,q(0,-d/2-.1,h*.24),(w*.24,.35,h*.48),D,Z); block(M,q(-w/3,-d/2-.1,h*.72),(w*.13,.35,h*.24),D,Z); block(M,q(w/3,-d/2-.1,h*.72),(w*.13,.35,h*.24),D,Z)
    for s in (1,-1):
        for y in (-d/2+.3,0,d/2-.3): block(M,q(s*(w/2+.1),y,h/2),(.5,.8,h),B,Z)
        block(M,q(s*(w/2+.1),0,h-.3),(.5,d,.8),B,Z); block(M,q(s*(w/2+.12),0,h+roof*.42),(.5,.8,roof*.8),B,Z); block(M,q(s*(w/2+.1),0,h*.72),(.45,2.6,2.6),pt(ramp('#120d08','#1d150e'),.5,0),Z)
    W=lf('#4c5a1c','#8b9c35','#d3d977')
    for _ in range(16): x=U_(-w/2,w/2); leaf(M,q(x,-d/2-.8,h-.6),Z@V(U_(-.3,.3),-.15,-1),Z@V(1,0,0),U_(1.6,4),.8,W,cell=.4)
def apple(M,at,s,LF=None,fruit='#e8913a'):
    """a drowned apple tree: bare, weed hanging from it, a last few apples"""
    B=pt(ramp('#2c2a22','#4d4838','#6f6a52','#8d8a6c'),.8,.2); L=lf('#33401f','#5f7038','#93a05c')
    def br(a,d,l,w,k):
        m=a+d*l*.5+U_(-.10,.10,3)*l; e=a+d*l; tube(M,[(*a,w),(*m,w*.8),(*e,w*.55)],B,5,6,cell=.45)
        if k<3 and U_(0,1)<.62:
            for _ in range(2): leaf(M,m+(e-m)*U_(0,1),V(U_(-.25,.25)+.18,U_(-.2,.2),-1),V(1,.3,0),s*U_(.12,.30),s*.045,L,bend=.12,cell=.4)
        if k:
            for _ in range(3 if k>1 else 2): br(e,unit(d+V(U_(-1,1),U_(-1,1),U_(-.2,.4))),l*.76,w*.55,k-1)
        elif U_(0,1)<.16: lamp(M,e-V(0,0,s*.04),s*.036,fruit,'#ffc57a')
    br(V(*at),unit(V(U_(-.22,.22),0,1)),s*.36,s*.07,3)
def caskat(M,o,s,yaw=0,pitch=90,P=None):
    th=np.linspace(0,2*np.pi,14,endpoint=False); z=np.linspace(-1,1,9); r=.74-.13*z*z; R=turn(yaw,pitch); O=V(*o); Q=np.stack([r[:,None]*np.cos(th),r[:,None]*np.sin(th),z[:,None]*np.ones(14)],-1)*s; W=ramp('#3f2420','#6d4230','#9a6748','#c9976c') if P is None else P
    def f(p,x,n): q=(p-O)@R/s; a=np.arctan2(q[:,1],q[:,0])/(2*np.pi)*14; c=pal(.45+.25*np.modf(np.abs(np.sin(np.floor(a)*9.1))*7)[0]+.2*n[:,2],W); c[(a%1)<.07]*=.45; h=(np.abs(np.abs(q[:,2])-.62)<.075)|(np.abs(np.abs(q[:,2])-.93)<.05); c[h]=pal(.4+.3*n[h,2],IRON); return c,np.zeros(len(p))
    M.grid(O+Q@R.T,np.zeros((9,14,2)),f,close=True,cell=.28)
    for e in (-.93,.93): M.add(np.array([[O+V(0,0,e*s)@R.T,O+V(math.cos(a)*.61*s,math.sin(a)*.61*s,e*s)@R.T,O+V(math.cos(b)*.61*s,math.sin(b)*.61*s,e*s)@R.T] for a,b in zip(th,np.roll(th,-1))]),pt(W,.8,.1),cell=.5)
def hull(M,Rm,at,L,B,D,P,lines=7,sheer=.28,holes=(),deck=True,wd=None,fine=2.6,cell=.5):
    """a ship's shell from keel to rail; Rm turns it"""
    s=np.linspace(-1,1,34); v=np.linspace(-1,1,17); A=V(*at); S,Vv=np.meshgrid(s,v,indexing='ij'); full=(1-np.abs(S)**fine)**.75; y=B/2*np.sign(Vv)*np.abs(Vv)**.55*full; rail=D*(.5+sheer*np.abs(S)**2.2*2); z=-D*.5*full**.35+(rail+D*.5*full**.35)*np.abs(Vv)**2.1; Q=np.stack([S*L/2*(1+.05*np.abs(Vv)),y,z],-1)
    def f(p,x,n):
        a,b=x.T; k=np.abs(b)*lines; c=pal(np.clip(.45+.22*np.modf(np.abs(np.sin(np.floor(k)*7.3+np.floor(a*5+np.floor(k)*.37)*3.1))*9)[0]-.12+.14*wob(p,.4)+.12*n[:,2],0,1),P); c[(k%1)<.10]*=.42; c[np.abs(b)>.95]=pal(.2+.3*wob(p[np.abs(b)>.95],.5),WOOD); g=np.zeros(len(p))
        for (hs,hv,r) in holes: kk=np.floor(np.abs(b)*lines); mid=(kk+.5)/(lines)*np.sign(b); q=np.clip(1-((mid-hv)*D*.9/r)**2,0,1)**.5; e1,e2=[.62+.75*np.modf(np.abs(np.sin(kk*7.7+hs*31+o_))*917)[0] for o_ in (0,4)]; w_=(a-hs)*L/2; fr=(np.abs(b)*lines)%1; sl=1.3*(fr-.5)+.9*np.abs(((fr*3+kk*.37)%1)-.5); g[(w_+sl<r*q*e1)&(w_+sl>-r*q*e2)&(q>0)]=-1; rim=(w_+sl<r*q*e1+.28)&(w_+sl>-r*q*e2-.28)&(q>0); c[rim]=pal(np.full(rim.sum(),.45),WOOD)
        return c,g
    M.grid(A+Q@Rm.T,np.stack([S,Vv],-1),f,both=True,cell=cell)
    def surf(a,b): fu=(1-abs(a)**fine)**.75; rl=D*(.5+sheer*abs(a)**2.2*2); lo=-D*.5*fu**.35; return A+Rm@V(a*L/2*(1+.05*abs(b)),B/2*math.copysign(abs(b)**.55,b)*fu,lo+(rl-lo)*abs(b)**2.1)
    for (hs,hv,r) in holes:                                                          # sprung planks still hanging over the hole
        for i in range(6):
            b=hv+U_(-.85,.85)*r/(D*.9); b=math.copysign(min(abs(b),.93),hv); e=1 if U_(0,1)<.5 else -1; a0=hs+e*r*U_(.8,1.25)*2/L; a1=a0-e*r*U_(.5,1.1)*2/L; p,q=surf(a0,b),surf(a1,b+U_(-.08,.08)); o=unit(Rm@V(0,math.copysign(1,hv),0)); q=q+o*U_(-.6,1.3); d=unit(q-p); s_=unit(np.cross(o,d)); block(M,(p+q)/2+o*.15,(np.linalg.norm(q-p),.28,D*U_(.07,.10)),pt(P,.8,.2,U_(-.15,.1)),np.stack([d,np.cross(s_,d),s_],1),.16,cell=.5)
    if deck:
        s2=np.linspace(-.93,.93,20); v2=np.linspace(-1,1,9); S2,V2=np.meshgrid(s2,v2,indexing='ij'); f2=(1-np.abs(S2)**fine)**.75; Q=np.stack([S2*L/2,V2*B/2*.93*f2,D*(.30+sheer*np.abs(S2)**2.2*2)],-1); W=WOOD if wd is None else wd; M.grid(A+Q@Rm.T,np.stack([S2,V2],-1),lambda p,x,n:((lambda c,k:np.where((k[:,None]%1)<.12,c*.5,c))(pal(.45+.2*wob(p,.6),W),x[:,1]*6+9),np.zeros(len(p))),both=True,cell=cell)
    for q in (1,-1): 
        k=[A+Rm@V(q*L/2*(1.0+.05*t),0,-D*.35+t*(D*(.5+sheer*2)+D*.55)) for t in (0,.5,1)]; tube(M,[(*k[0],.5),(*k[1],.55),(*(k[2]+Rm@V(q*.6,0,1.)),.45)],pt(WOOD if wd is None else wd,.6,.2),6,6)
    return lambda x,y,z:A+Rm@V(x,y,z)
def mast(M,q,x,h,z0,sail=None,yard=.72,lean=0,w=9,P=None):
    P=P or pt(WOOD,.6,.2); a,b=q(x,0,z0),q(x+lean,0,z0+h); tube(M,[(*a,.62),(*((a+b)/2),.5),(*b,.32)],P,8,7,cell=.6); t=q(x+lean*yard,0,z0+h*yard); e=unit(q(0,1,0)-q(0,0,0)); u=unit(b-a); fwd=np.cross(e,u); e=unit(e*.5+fwd*.85); l,r=t-e*w+u*.9,t+e*w-u*1.2; tube(M,[(*l,.24),(*t,.34),(*r,.22)],P,8,6,cell=.6)
    if sail:
        c=ramp(*sail); n=13; U,Vv=np.meshgrid(np.linspace(0,1,8),np.linspace(.06,.9,n),indexing='ij'); hh=h*.42*(1-.35*np.abs(np.sin(np.arange(n)*1.9))); Q=l+(r-l)*Vv[...,None]-u*(U*hh)[...,None]+np.cross(e,u)*(1.6*np.sin(np.pi*U)*np.sin(np.pi*Vv))[...,None]
        M.grid(Q,np.stack([U,Vv],-1),lambda p,x,n_:((lambda k:np.where((np.abs((x[:,1]*6)%1-.5)>.46)[:,None],k*.7,k))(pal(.55+.25*wob(p,.4),c)),np.where((wob(p,.55)>.95)&(x[:,0]>.35),-1.,0.)),both=True,cell=.45,soft=True)
LAMPS=[]; STREAMS=[]
def light(p,col,r,s=1.,e=0):
    """a glow painted on afterwards; e: strength of a real light"""
    LAMPS.append((V(*p),hx(col),r,s))
    if e: l=bpy.data.lights.new('l','POINT'); l.energy=e; l.color=tuple(hx(col)); l.shadow_soft_size=1.; o=bpy.data.objects.new('l',l); o.location=V(*p); bpy.context.collection.objects.link(o)
def swim(at,yaw=0,pitch=0,lampcol='#ffb35a'):
    sys.argv.remove('bare') if 'bare' in sys.argv else 0; M=Mesh(); diver(M,(0,0,0),0,0); M.build('diver'); o=bpy.data.objects['diver']; o.name='d'; R=turn(yaw,pitch); from mathutils import Matrix; o.matrix_world=Matrix([[*R[i],at[i]] for i in range(3)]+[[0,0,0,1]]); light(V(*at)+R@V(2.9,1.95,-.3),lampcol,5.5,.8,700)
def beast(name,at,yaw=0,pitch=0,roll=0,s=1.):
    if 'bare' not in sys.argv: sys.argv.append('bare')
    m=importlib.import_module(name); M=Mesh(); m.build(M); print(name,M.tris,flush=True); M.build(name+str(at[0])); o=bpy.data.objects[name+str(at[0])]; R=turn(yaw,pitch,roll)*s; from mathutils import Matrix; o.matrix_world=Matrix([[*R[i],at[i]] for i in range(3)]+[[0,0,0,1]]); return lambda p:R@V(*p)+V(*at)
def waterize(cols,dist,near=0,mist=None,cap=.97):
    """fog in every material: the same colours as the water behind, plus an optional mist lying on the floor (colour, height, softness, strength)"""
    m=material(); nt=m.node_tree; N=nt.nodes; L=nt.links; out=N['Material Output']; src=out.inputs['Surface'].links[0].from_socket
    def ma(op,a,b=None):
        n=N.new('ShaderNodeMath'); n.operation=op
        for i,q in enumerate((a,b)):
            if q is None: continue
            if isinstance(q,(int,float)): n.inputs[i].default_value=q
            else: L.new(q,n.inputs[i])
        return n.outputs[0]
    cd=N.new('ShaderNodeCameraData'); z_=cd.outputs['View Distance']; st=lambda a:ma('MINIMUM',ma('MAXIMUM',ma('DIVIDE',ma('SUBTRACT',z_,near+dist*a),dist*.13),0.),1.); f=ma('MULTIPLY',ma('ADD',ma('ADD',ma('MULTIPLY',st(.0),.34),ma('MULTIPLY',st(.36),.33)),ma('MULTIPLY',st(.80),.33)),cap); tc=N.new('ShaderNodeTexCoord'); sp=N.new('ShaderNodeSeparateXYZ'); L.new(tc.outputs['Window'],sp.inputs[0]); rp=N.new('ShaderNodeValToRGB'); L.new(sp.outputs['Y'],rp.inputs[0]); e=rp.color_ramp.elements; n=len(cols)
    while len(e)<n: e.new(.5)
    for i,c in enumerate(cols[::-1]): e[i].position=i/(n-1); e[i].color=(*hx(c),1)
    def over(src,fac,col):
        em=N.new('ShaderNodeEmission'); (L.new(col,em.inputs[0]) if not isinstance(col,str) else setattr(em.inputs[0],'default_value',(*hx(col),1))); mx=N.new('ShaderNodeMixShader'); L.new(fac,mx.inputs[0]); L.new(src,mx.inputs[1]); L.new(em.outputs[0],mx.inputs[2]); return mx.outputs[0]
    if mist:
        g=N.new('ShaderNodeNewGeometry'); s=N.new('ShaderNodeSeparateXYZ'); L.new(g.outputs['Position'],s.inputs[0]); w=ma('MULTIPLY',ma('ADD',ma('SINE',ma('MULTIPLY',s.outputs['X'],.17)),ma('SINE',ma('MULTIPLY',s.outputs['Y'],.23))),.7); h=ma('DIVIDE',ma('SUBTRACT',float(mist[1]),ma('ADD',s.outputs['Z'],w)),float(mist[2])); h=ma('MULTIPLY',ma('MINIMUM',ma('MAXIMUM',h,0.),1.),float(mist[3])); src=over(src,h,mist[0])
    L.new(over(src,f,rp.outputs[0]),out.inputs['Surface'])
def srgb(c): c=np.clip(c,0,1); return np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055)
def calm(M,k,frm=0):
    """take strength out of the scenery added since frm; what comes later, or was added before, keeps its full colour"""
    for i in range(frm,len(M.C)):
        c=np.asarray(M.C[i],float); m=(c@V(.25,.62,.13))[:,None]; g=np.asarray(M.G[i])[:,None]; M.C[i]=np.where(g>.2,c,np.maximum(m+(c-m)*k,0))
def picture(key,cols,cam,look,lens,shafts=None,motes=None,vig=('#000000',.45),amb=.9,sun=3.,suncol='#fff3d8',rot=(38,0,24),top=None):
    sc=bpy.context.scene; w=sc.world.node_tree; w.nodes['Background'].inputs[1].default_value=amb; e=[n for n in w.nodes if n.type=='VALTORGB'][0].color_ramp.elements; e[0].color=(*hx(cols[-1])*.6+.12,1); e[1].color=(*hx(cols[0])*.7+.25,1); l=bpy.data.lights['s']; l.energy=sun; l.color=tuple(hx(suncol)); l.angle=.1; bpy.data.objects['s'].rotation_euler=[math.radians(a) for a in rot]
    W,H=int(1600*SC),int(1000*SC); sc.render.film_transparent=True; shoot(f'/tmp/sa/p_{key}.png',cam,look,lens,(W,H),14 if SC<.8 else 32); im=np.asarray(Image.open(f'/tmp/sa/p_{key}.png').convert('RGBA'),float)/255; al=im[...,3:]; im=im[...,:3]
    v=np.linspace(0,1,H)[:,None]*(len(cols)-1); i=np.minimum(v.astype(int),len(cols)-2); c=np.array([hx(q) for q in cols]); g=srgb(c[i[:,0]]*(1-(v-i))+c[i[:,0]+1]*(v-i))[:,None,:]*np.ones((1,W,1)); a=g*(1-al)+im*al; m_=a.mean(-1,keepdims=True); a=np.clip(m_+(a-m_)*1.02,0,1); a=a+(a-.5)*.10*(1-np.abs(2*a-1)); y,x=np.mgrid[0:H,0:W]; u,vv=x/W,y/H; r=np.random.default_rng(ord(key))
    if shafts:
        k,n,lean=shafts; k=srgb(hx(k))
        for _ in range(n): x0,wd,s=r.uniform(-.2,1.1),r.uniform(.03,.10),r.uniform(.10,.30); d=np.abs(u-x0-vv*lean)/(wd*(1+vv)); q=(s*np.clip(1-d,0,1)**.45*np.clip(1-vv*1.05,0,1))[...,None]; a=a+(np.maximum(k,a)-a)*q
    P,F=V(*cam),V(*look); F=unit(F-P); Rr=unit(np.cross(F,V(0,0,1))); Uu=np.cross(Rr,F); f=lens/36*W
    from mathutils import Vector as V3_
    for sd,(pts,wd,lo_,hi_,s) in enumerate(STREAMS):                                  # falling sand: soft streaks painted afterwards, thinner and paler further down
        Pp=np.array([V(*q) for q in pts]); q=Pp-P; z=q@F; X=W/2+(q@Rr)/z*f; Y=H/2-(q@Uu)/z*f; dg=bpy.context.evaluated_depsgraph_get()
        vis=[0. if sc.ray_cast(dg,V3_(P),V3_(unit(k)),distance=float(np.linalg.norm(k))-3.2)[0] else 1. for k in q]
        for yy in range(max(0,int(Y[0])),min(H,int(Y[-1])+1)):
            t=min(1.,max(0.,(yy-Y[0])/max(1,Y[-1]-Y[0]))); xc=np.interp(yy,Y,X); w_=wd*(1.05-.62*t**.8)*f/np.interp(yy,Y,z); a0,a1=max(0,int(xc-w_*1.3)),min(W,int(xc+w_*1.3)+1)
            if a1<=a0: continue
            e=(np.arange(a0,a1)-xc)/w_; o=sd*2.7; n1=np.sin(e*9+o+.7*np.sin(t*5+o))+.7*np.sin(e*21+o*2-t*3)+.25*np.sin(e*43+o); al_=np.clip(1-np.abs(e)*(.86+.12*np.sin(t*23+o+e*3)),0,1)**.6*np.clip(1.06-.62*t+.20*n1*(.35+t),0,1)*np.clip(t*12,0,1)*np.interp(yy,Y,vis)*s; tn=np.clip(.58+.15*n1,0,1); tn=(np.floor(tn*6)/5.).clip(0,1)[:,None]; a[yy,a0:a1]+=((srgb(hx(lo_))*(1-tn)+srgb(hx(hi_))*tn)-a[yy,a0:a1])*al_[:,None]
    for p,col,rad,s in LAMPS:
        q=p-P; z=q@F
        if z<1: continue
        L_=float(np.linalg.norm(q)); from mathutils import Vector
        if L_>4 and sc.ray_cast(bpy.context.evaluated_depsgraph_get(),Vector(P),Vector(q/L_),distance=L_-2.6)[0]: continue      # something stands before it
        X,Y=W/2+(q@Rr)/z*f,H/2-(q@Uu)/z*f; d=np.hypot(x-X,y-Y)/(rad/z*f); a=a+(1-a)*(srgb(col)*(s*np.clip(1-d,0,1)**2.2)[...,None])
    if motes:
        k,n,big=motes; M_=Image.new('L',(W,H)); from PIL import ImageDraw; D=ImageDraw.Draw(M_)
        for _ in range(n): X,Y,q=r.uniform(0,W),r.uniform(0,H),r.uniform(.5,big)*SC; D.polygon([(X-q,Y),(X,Y-q*.8),(X+q*1.1,Y),(X+q*.2,Y+q)],fill=int(r.uniform(60,220)))
        m=(np.asarray(M_,float)/255)[...,None]; a=a*(1-m)+srgb(hx(k))*m
    d=np.clip(np.hypot((u-.5)/.62,(vv-.48)/.62)-.55,0,1)[...,None]; a=a+(srgb(hx(vig[0]))-a)*np.clip(d*vig[1]*1.6,0,.8); Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).save(f'/tmp/sa/place_{key}.jpg',quality=94)
def roofed(M):
    """what M holds so far lets the light through: ice and the water's surface"""
    n=f'roof{len(bpy.data.objects)}'; M.build(n); bpy.data.objects[n].visible_shadow=False; M.P,M.N,M.C,M.G=[],[],[],[]
def new(): 
    global R_; R_=np.random.default_rng(11); studio(); bpy.data.objects.remove(bpy.data.objects['rim']); LAMPS.clear(); STREAMS.clear(); return Mesh()
def go(**F):
    for k in WANT: t=time.time(); M=new(); a=F[k](M); print(k,'triangles',M.tris,round(time.time()-t),flush=True)
