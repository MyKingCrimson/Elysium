"""films a game model in its own weather: python3 film.py lotan pre  (sheet of stills) | python3 film.py lotan K N  (every N-th picture from K, for sharing the work)"""
import sys,os,time; sys.path[:0]=['/tmp/g','/tmp/m']; import dread; from dread import *; from pose import *; import importlib
import numba as nb
@nb.njit(parallel=True,fastmath=True,cache=True)
def _oct(G,v,u):
    out=np.zeros(v.size,np.float32)
    for i in nb.prange(v.size):
        a,b,am,t=v[i],u[i],.5,0.
        for k in range(G.shape[0]):
            y,x=a%64.,b%64.; j,l=int(y),int(x); f,g=y-j,x-l; j&=63; l&=63; m,n=(j+1)&63,(l+1)&63; t+=am*((G[k,j,l]*(1-g)+G[k,j,n]*g)*(1-f)+(G[k,m,l]*(1-g)+G[k,m,n]*g)*f); am*=.5; a*=2.; b*=2.
        out[i]=t
    return out
_G={}
def fbm(u,v,seed=0,o=5):
    if (seed,o) not in _G: r=np.random.default_rng(seed); _G[seed,o]=np.stack([r.random((64,64),dtype='f') for _ in range(o)])
    u,v=np.broadcast_arrays(u,v); return _oct(_G[seed,o],v.astype('f8').ravel(),u.astype('f8').ravel()).reshape(u.shape)
dread.fbm=fbm; _gf=dread.gf
def gf(a,s):
    if s<9: return _gf(a,s)
    k=int(s//4); H,W=a.shape; h,w=H//k,W//k; b=a[:h*k,:w*k].reshape(h,k,w,k).mean((1,3)); from scipy.ndimage import map_coordinates as mc_; b=np.pad(_gf(b,s/k),1,mode='edge'); return rs(b[...,None],H+2*k,W+2*k)[k:-k,k:-k,0] if 0 else np.asarray(__import__('PIL.Image',fromlist=['Image']).fromarray(b[1:-1,1:-1].astype('f')).resize((W,H),3))
dread.gf=gf
who,mode=sys.argv[1],sys.argv[2]; mv=importlib.import_module('move_'+who); FPS=24
class Live:
    """the pieces, bent again for every picture"""
    def __init__(s,who): s.k=getattr(mv,'PIECES',None); s.o=show(who,None,1/SC) if s.k is None else sum([show(who,None,1/SC,only=[p]) for p,_ in s.k],[]); s.z=[np.load(f'/tmp/g/out/{who}/{o.name.split(".")[0]}.npz') for o in s.o]; s.z=[{k:z[k] for k in z.files} for z in s.z]
    def set(s,D):
        for i,(o,z) in enumerate(zip(s.o,s.z)): P,N=bend(z,D if s.k is None else D[s.k[i][1]]); me=o.data; me.vertices.foreach_set('co',(P/SC).astype('f').ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update()
def seaz(x,y,t,h):
    r=lambda q:1-2*(np.sin(q)**2+.02)**.5; return h*(.62*r(.105*x+.052*y+.4+.30*t)+.42*r(.12*y-.10*x+1.3+.5*np.sin(.05*x)+.34*t)+.26*np.sin(.41*x+.33*y+.6+1.05*t)+.14*np.sin(.9*x-.65*y+1.7*t)+.07*np.sin(1.7*y+1.2*x+2.5*t))
calm=lambda R:(.16+.84*ss(26,75,R))/(1+(R/170)**2)                                 # the water close to the eye stays low, or a swell hides the ship
class Sea:
    """a fan of water from the eye, painted at its points"""
    def __init__(s,pal,E,look,h,surf=None):
        s.h,s.E=h,E; P=ramp(pal); s.P=np.r_[P[:-1]*1.9,P[-1:]]; a0=math.atan2(look[1]-E[1],look[0]-E[0]); an=a0+np.radians(np.linspace(-52,52,840)); rs=4*1.0125**np.arange(420); A,R_=np.meshgrid(an,rs); s.X=E[0]+R_*np.cos(A); s.Y=E[1]+R_*np.sin(A); s.R=R_; r,c=A.shape; k=np.arange(r*c).reshape(r,c); F=np.stack([k[:-1,:-1],k[:-1,1:],k[1:,1:],k[1:,:-1]],-1).reshape(-1,4)
        me=bpy.data.meshes.new('sea'); me.from_pydata(np.stack([s.X,s.Y,s.X*0],-1).reshape(-1,3).tolist(),[],F[:,::-1].tolist()); me.polygons.foreach_set('use_smooth',np.ones(len(F),bool)); s.col=me.color_attributes.new('c','FLOAT_COLOR','POINT'); s.me=me; m=bpy.data.materials.new('sea'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; n=nt.nodes.new('ShaderNodeAttribute'); n.attribute_name='c'; nt.links.new(n.outputs['Color'],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.62; b.inputs['Specular IOR Level'].default_value=0.; me.materials.append(m); o=bpy.data.objects.new('sea',me); bpy.context.collection.objects.link(o)
        q=lambda sx,sy,k:wob(np.stack([s.X.ravel()*sx,s.Y.ravel()*sy,0*s.X.ravel()],1),1.,k).reshape(A.shape); s.q=q
    def set(s,t,rings=()):
        Z=seaz(s.X,s.Y,t,s.h)*calm(s.R); h=s.h
        for (x,y,r,a) in rings: d=np.hypot(s.X-x,s.Y-y); Z=Z+a*np.exp(-((d-r)/(1.6+.12*r))**2)
        if hasattr(mv,'well'):
            hd,hr,hc,dr=mv.well(t); rr=np.hypot(s.X,s.Y); Z=Z*ss(9,24,rr)-hd*np.exp(-(rr/hr)**1.4)-np.where(rr<hc,dr,0)
        X0,Y0=s.X.copy(),s.Y.copy(); dx=t*.35; pts=lambda sx,sy:np.stack([(X0+dx).ravel()*sx,(Y0+.4*dx).ravel()*sy,np.full(X0.size,t*.06)],1); a=wob(pts(.12,.34),1.).reshape(Z.shape); b=wob(pts(.5,1.2),1.,2).reshape(Z.shape); c_=wob(pts(1.5,3.4),1.,4).reshape(Z.shape)*ss(110,30,s.R); z=Z/h/calm(s.R) if not hasattr(mv,'well') else .72*seaz(s.X,s.Y,t,s.h)/h; P=s.P
        col=tone(P[:-1],(.30+.16*a+.13*b+.10*c_+.22*np.clip(z,-1,1)).ravel()).reshape(Z.shape+(3,)); fa=(ss(0,.42,z-.72-.3*b-.1*c_)*ss(.52,.95,tri((Y0+.4*dx)*1.1-(X0+dx)*.35+.9*b+.4*c_))*(.7+.3*np.clip(c_,-1,1)))[...,None]; col=col*(1-fa)+P[-1]*.62*fa
        s.me.vertices.foreach_set('co',np.stack([s.X,s.Y,Z],-1).astype('f').ravel()); s.col.data.foreach_set('color',np.dstack([col,np.ones(Z.shape)]).astype('f').ravel()); s.me.update()
class Spray:
    """drops and torn water: small slivers on their own flight, thrown where she breaks the sea"""
    def __init__(s): s.o=None
    def set(s,P,sz,V_):
        if s.o: bpy.data.meshes.remove(s.o.data)
        n=len(P); d=unit(V_+1e-6); sd=unit(np.cross(d,V(.3,-1,.2))); L=(sz*(1+.05*np.linalg.norm(V_,axis=1)))[:,None]; w=sz[:,None]*.42; Q=np.stack([P-d*L,P+sd*w,P+d*L,P-sd*w],1).reshape(-1,3); me=bpy.data.meshes.new('spray'); me.from_pydata(Q.tolist(),[],(np.arange(4*n).reshape(-1,4)).tolist()); m=bpy.data.materials.get('spray')
        if m is None: m=bpy.data.materials.new('spray'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*SPR,1); b.inputs['Roughness'].default_value=.9
        me.materials.append(m); s.o=bpy.data.objects.new('spray',me); bpy.context.collection.objects.link(s.o)
class Drops:
    def __init__(s,events,g=8.,seed=2):
        """events: (from second, for how long, number, x(t),y(t), ring radius, up speed, out speed, size); 5.2 units a second each second is what 9.8 m reads as at this size"""
        r=np.random.default_rng(seed); A=[]
        for (t0,dur,n,xy,R_,up,out,sz) in events:
            nj=max(n//110,8); jt=r.integers(0,nj,n); ja=r.uniform(0,2*np.pi,nj); jh=r.uniform(.45,1.,nj); jo=r.uniform(.4,1.,nj); t=t0+dur*(r.random(nj)[jt]*.6+.4*r.random(n))**1.3; a=ja[jt]+r.normal(0,.07,n); c=np.array([xy(q) for q in t]); rr=R_*r.uniform(.9,1.1,n); o=np.stack([np.cos(a),np.sin(a)],1); q_=r.uniform(.12,1.,n)**.8; u=up*jh[jt]*q_*r.normal(1,.05,n); v=out*jo[jt]*(.35+.65*q_)*r.normal(1,.12,n); A.append(np.c_[t,c+o*rr[:,None],np.zeros(n),o*v[:,None],u,sz*r.lognormal(0,.55,n)])
        s.A=np.concatenate(A) if A else np.zeros((0,8)); s.g=g
    def at(s,t): A=s.A; e=t-A[:,0]; z=A[:,6]*e-s.g*e*e/2; k=(e>0)&(z>-1.)&(e<2.1); A,e,z=A[k],e[k],z[k]; return np.c_[A[:,1]+A[:,4]*e,A[:,2]+A[:,5]*e,z],A[:,7]*np.clip(e*5,0,1)*np.exp(-e/1.3),np.c_[A[:,4],A[:,5],A[:,6]-s.g*e]
if __name__=='__main__':
    pre=mode=='pre'; k=.25 if pre else float(os.environ.get('K','.6667')); st=mv.stage(k)            # light, weather, eye, ship
    L=Live(who); sea=Sea(st['pal'],st['E'],st['T'],st['h']); SPR=st.get('spray',(.62,.68,.76)); sp=Spray(); drops=Drops(st['drops']); out=f'/tmp/g/f_{who}'; os.makedirs(out,exist_ok=True); n=int(mv.DUR*FPS)
    fr=[int(float(a)*FPS) for a in sys.argv[3].split(',')] if pre else range(int(sys.argv[2]),n,int(sys.argv[3]))
    if os.environ.get('ONE'): bpy.context.scene.render.threads_mode='FIXED'; bpy.context.scene.render.threads=int(os.environ['ONE'])
    for i in fr:
        p=f'{out}/{"p" if pre else "f"}{i:04d}.png'
        if not pre:
            if os.path.exists(p): continue
            try: os.close(os.open(p+'.lock',os.O_CREAT|os.O_EXCL))            # another worker has this one
            except FileExistsError: continue
        bpy.data.orphans_purge(do_recursive=True); t0=time.time(); t=i/FPS; D,W,T=mv.at(t); L.set(D); c,E,Tg,ln=mv.weather_at(t,T,dict(st['c'])); sea.set(t,mv.rings(t)); P,sz,v=drops.at(t)
        if len(P): sp.set(P,sz,v)
        elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
        st['ship'](t); c['t']=t; c['rs']=1000+i
        for cam in [q for q in bpy.data.objects if q.type=='CAMERA']: bpy.data.objects.remove(cam)
        w0=bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1]; amb=st['amb']; w0.default_value=amb; bpy.context.view_layer.material_override=None; dread.cine(p,E,Tg,ln,(int(1920*k),int(1080*k)),c,8); print(i,round(time.time()-t0,1),flush=True); made=globals().get('made',0)+1
        if not pre and made>=30: break                                     # begins afresh: Blender keeps memory
