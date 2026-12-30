"""From the feral drake (creatures/dragons/opus-1/kit3.py, PR 73), unchanged but for carry(). Creature kit: light meshes whose detail is painted. Every low-poly face is cut into tiny flat pieces only for the picture, so painted
edges are as crisp as a texture would make them; the true triangle count is kept in Mesh.tris."""
import bpy, numpy as np, math
from skimage.measure import marching_cubes
V=lambda *a: np.array(a,float)
def unit(v): v=np.asarray(v,float); return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
def hx(h): c=np.array([int(h[i:i+2],16) for i in (1,3,5)])/255.; return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def curve(P,n):
    """smooth path through rows (any number of columns), n points evenly in parameter"""
    P=np.asarray(P,float); k=len(P)-1; Q=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); out=[]
    for u in np.linspace(0,k,n):
        i=min(int(u),k-1); f=u-i; a,b,c,d=Q[i:i+4]; out.append(.5*((2*b)+(c-a)*f+(2*a-5*b+4*c-d)*f*f+(3*b-a-3*c+d)*f**3))
    return np.array(out)
def wob(p,s=1.,k=0):
    """cheap smooth wobble, about -1..1"""
    x,y,z=[p[...,i]*s for i in range(3)]; return (np.sin(1.7*x+2.3*y+k)+np.sin(2.9*z-1.3*x+1.7*k)+np.sin(2.1*y+1.9*z+.6*k))/3
HARD=.72
import os; DET=float(os.environ.get('DET','1.25'))
class Mesh:
    warp=None; part='body'
    def __init__(s): s.tris=0; s.P=[];s.N=[];s.C=[];s.G=[]
    def add(s,T,paint,X=None,soft=None,cell=.13,both=False):
        """T (n,3,3) triangles; X (n,3,a) values carried to paint; soft (n,3,3) rounded normals; paint(p,x,nrm)->(colour,glow)"""
        T=np.asarray(T,float); n=len(T); s.tris+=n*(2 if both else 1); X=np.zeros((n,3,1)) if X is None else np.asarray(X,float)
        fn=unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); Nn=np.repeat(fn[:,None],3,1) if soft is None else unit(np.repeat(fn[:,None],3,1)*HARD+soft*(1-HARD))
        e=np.linalg.norm(T-np.roll(T,1,1),axis=2).max(1); lv=np.clip(np.round(np.log2(np.maximum(e/(cell*DET),1))),0,6).astype(int)
        for L in np.unique(lv):
            m=lv==L; D=np.concatenate([T[m],X[m],Nn[m]],2)
            for _ in range(L):
                a,b,c=D[:,0],D[:,1],D[:,2]; ab,bc,ca=(a+b)/2,(b+c)/2,(c+a)/2; D=np.concatenate([np.stack(q,1) for q in ((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca))])
            p=D[:,:,:3]; x=D[:,:,3:-3]; nn=unit(D[:,:,-3:]); col,gl=paint(p.mean(1),x.mean(1),unit(nn.mean(1)))
            if np.ndim(gl) and (gl<0).any(): kp=gl>=0; p,nn,col,gl=p[kp],nn[kp],np.broadcast_to(col,(len(kp),3))[kp],gl[kp]     # torn away
            if s.warp is not None: p,nn=s.warp(p,nn,s.part)
            p=p.astype('f'); nn=nn.astype('f'); s.P.append(p); s.N.append(nn); s.C.append(np.broadcast_to(col,(len(p),3))); s.G.append(np.broadcast_to(gl,(len(p),)))
            if both: s.P.append(p[:,::-1]-nn[:,::-1]*.02); s.N.append(-nn[:,::-1]); s.C.append(s.C[-1]); s.G.append(s.G[-1])
    def grid(s,Q,UV,paint,both=False,cell=.13,close=False,soft=False):
        """Q (r,c,3) points"""
        r,c=Q.shape[:2]; T=[];X=[]; SN=None
        if soft:
            du=np.gradient(Q,axis=0); dv=(np.roll(Q,-1,1)-np.roll(Q,1,1)) if close else np.gradient(Q,axis=1); SN=unit(np.cross(du,dv)); S=[]
        for i in range(r-1):
            for j in range(c if close else c-1):
                k=(j+1)%c; q=[(i,j),(i+1,j),(i+1,k),(i,k)]; uv=[UV[a] for a in q]
                if close and k==0: uv=[UV[i,j],UV[i+1,j],UV[i+1,j]*[1,0]+[0,1],UV[i,j]*[1,0]+[0,1]]
                for t in ((0,1,2),(0,2,3)):
                    tr=np.array([Q[q[a]] for a in t])
                    if np.linalg.norm(np.cross(tr[1]-tr[0],tr[2]-tr[0]))<1e-7: continue
                    T.append(tr); X.append([uv[a] for a in t]); 
                    if soft: S.append([SN[q[a]] for a in t])
        s.add(T,paint,X,np.array(S) if soft else None,cell,both)
    def build(s,name):
        P=np.concatenate(s.P).reshape(-1,3).astype('f'); s.P=[]; N=np.concatenate(s.N).reshape(-1,3).astype('f'); s.N=[]; C=np.repeat(np.c_[np.concatenate(s.C),np.concatenate(s.G)],3,0); n=len(P)
        me=bpy.data.meshes.new(name); me.vertices.add(n); me.vertices.foreach_set('co',P.astype('f').ravel()); me.loops.add(n); me.loops.foreach_set('vertex_index',np.arange(n,dtype='i')); me.polygons.add(n//3); me.polygons.foreach_set('loop_start',np.arange(0,n,3,dtype='i'))
        me.update(); a=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); a.data.foreach_set('color',C.astype('f').ravel()); me.polygons.foreach_set('use_smooth',np.ones(n//3,bool)); me.normals_split_custom_set_from_vertices(N.astype('f'))
        me.materials.append(material()); o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); return n//3
def material():
    m=bpy.data.materials.get('paint')
    if m: return m
    m=bpy.data.materials.new('paint'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; a=nt.nodes.new('ShaderNodeVertexColor'); a.layer_name='Col'
    nt.links.new(a.outputs['Color'],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.8; b.inputs['Specular IOR Level'].default_value=.2
    e=nt.nodes.new('ShaderNodeEmission'); nt.links.new(a.outputs['Color'],e.inputs['Color']); mx=nt.nodes.new('ShaderNodeMixShader'); nt.links.new(a.outputs['Alpha'],mx.inputs[0]); nt.links.new(b.outputs[0],mx.inputs[1]); nt.links.new(e.outputs[0],mx.inputs[2]); nt.links.new(mx.outputs[0],nt.nodes['Material Output'].inputs['Surface']); return m
class Clay:
    def __init__(s,lo,hi,h):
        s.lo=np.array(lo,float); s.h=h; ax=[np.arange(l,u,h,dtype='f') for l,u in zip(lo,hi)]; s.X=np.stack(np.meshgrid(*ax,indexing='ij'),-1); s.F=np.full(s.X.shape[:3],9.,'f')
    def mix(s,d,k,cut=False):
        if cut: d=-d; h=np.maximum(k-np.abs(s.F-d),0)/k; s.F=np.maximum(s.F,d)+h*h*k*.25
        else: h=np.maximum(k-np.abs(s.F-d),0)/k; s.F=np.minimum(s.F,d)-h*h*k*.25
    def cone(s,a,b,ra,rb,k=.5,cut=False,sq=(1,1,1)):
        sq=np.array(sq,'f'); a=np.array(a,'f')/sq; b=np.array(b,'f')/sq; X=s.X/sq; d=b-a; t=np.clip(((X-a)@d)/max(d@d,1e-9),0,1); s.mix(np.linalg.norm(X-a-t[...,None]*d,axis=-1)-(ra+(rb-ra)*t),k,cut)
    def chain(s,rows,k=.5):
        for p,q in zip(rows[:-1],rows[1:]): s.cone(p[:3],q[:3],p[3],q[3],k)
    def ball(s,c,r,k=.5,R=None,cut=False):
        X=s.X-np.array(c,'f'); X=X if R is None else X@np.asarray(R,'f'); r=np.array(r,'f'); q=np.linalg.norm(X/r,axis=-1); s.mix((q-1)*r.min()*np.minimum(1,.6+.4*q),k,cut)
    def at(s,p):
        from scipy.ndimage import map_coordinates as mc
        return mc(s.F,((np.asarray(p)-s.lo)/s.h).reshape(-1,3).T,order=1,mode='nearest').reshape(np.shape(p)[:-1])
    def shade(s,p,n):
        """0 open .. 1 deep in a crease, read from the clay itself"""
        return np.clip(sum(np.clip((d-s.at(p+n*d))/d,0,1.4)*w for d,w in ((.35,.30),(.8,.36),(1.7,.34))),0,1)
    def hit(s,o,d):
        """where a ray from inside leaves the skin, and the skin's direction there"""
        t=np.arange(0,9,.06); f=s.at(o+d*t[:,None]); i=int(np.argmax(f>0)); p=o+d*t[i]; e=np.eye(3)*.25; return p,unit(np.array([s.at(p+q)-s.at(p-q) for q in e]))
    def light(s,faces):
        """skin of about this many triangles: (tris, rounded normals)"""
        v,f,_,_=marching_cubes(s.F,0.); v=v*s.h+s.lo; f=f[:,::-1] if s_inside(s,v,f) else f
        me=bpy.data.meshes.new('c'); me.from_pydata(v.tolist(),[],f.tolist()); o=bpy.data.objects.new('c',me); bpy.context.collection.objects.link(o)
        d=o.modifiers.new('d','DECIMATE'); d.ratio=faces/len(f); e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
        w=np.array([q.co for q in e.vertices]); t=np.array([q.vertices for q in e.loop_triangles]); fn=np.cross(w[t[:,1]]-w[t[:,0]],w[t[:,2]]-w[t[:,0]]); vn=np.zeros_like(w)
        for i in range(3): np.add.at(vn,t[:,i],fn)
        bpy.data.objects.remove(o); return w[t],unit(vn)[t]
def s_inside(s,v,f):
    a=np.einsum('ij,ij->i',v[f[:,0]],np.cross(v[f[:,1]],v[f[:,2]])).sum(); return a<0
def carry(P,up=V(0,0,1)):
    t=unit(np.gradient(P,axis=0)); up=V(1,0,0) if abs(t[0]@up)>.96 else up; N=np.zeros_like(P); N[0]=unit(up-t[0]*(t[0]@up))
    for i in range(1,len(P)): N[i]=unit(N[i-1]-t[i]*(t[i]@N[i-1]))
    return t,N,np.cross(N,t)
def tube(M,ctl,paint,n=10,sides=8,flat=1.,cell=.13,up=V(0,0,1)):
    """ctl rows x,y,z,r; paint gets u along, v round (0 top, .5 below)"""
    q=curve(ctl,n); P=q[:,:3]; t,N,S=carry(P,up); a=np.linspace(0,2*np.pi,sides,endpoint=False); r=np.maximum(q[:,3],.01)
    Q=P[:,None]+(N[:,None]*np.cos(a)[None,:,None]+S[:,None]*np.sin(a)[None,:,None]*flat)*r[:,None,None]
    UV=np.stack(np.meshgrid(np.linspace(0,1,n),a/(2*np.pi),indexing='ij'),-1); M.grid(Q,UV,paint,close=True,soft=True,cell=cell); return P,t,N,S
def leaf(M,base,d,side,L,W,paint,bend=0.,shape=(.35,1.,.85,.45,0),fold=.18,cell=.13):
    """a flat blade with a raised middle rib; paint gets u along, v across (-1..1)"""
    d=unit(d); side=unit(side-d*(side@d)); nr=np.cross(d,side); k=len(shape); u=np.linspace(0,1,k); c=base+d*(u*L)[:,None]+nr*(bend*L*u**2)[:,None]; w=np.array(shape)*W/2
    Q=np.stack([c-side*w[:,None]-nr*(w*fold)[:,None],c,c+side*w[:,None]-nr*(w*fold)[:,None]],1); UV=np.stack(np.meshgrid(u,[-1,0,1],indexing='ij'),-1)
    M.grid(Q,UV,lambda p,x,n:paint(x[:,0],x[:,1],p),both=True,cell=cell)
def box(M,c,size,col,R=np.eye(3)):
    h=np.array(size)/2; q=np.array([c+R@(V(a,b,d)*h) for a in (-1,1) for b in (-1,1) for d in (-1,1)]); T=[]
    for f in ((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)): T+= [q[[f[0],f[1],f[2]]],q[[f[0],f[2],f[3]]]]
    M.add(T,lambda p,x,n:(np.tile(col,(len(p),1)),np.zeros(len(p))),cell=9)
def stage():
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; nt=w.node_tree; bg=nt.nodes['Background']
    tc=nt.nodes.new('ShaderNodeTexCoord'); sp=nt.nodes.new('ShaderNodeSeparateXYZ'); rp=nt.nodes.new('ShaderNodeValToRGB'); nt.links.new(tc.outputs['Generated'],sp.inputs[0]); nt.links.new(sp.outputs['Z'],rp.inputs[0]); nt.links.new(rp.outputs[0],bg.inputs[0]); e=rp.color_ramp.elements
    e[0].position=.0; e[0].color=(*hx('#d6e6ee'),1); e[1].position=.55; e[1].color=(*hx('#5f9fd6'),1); bg.inputs[1].default_value=.85
    l=bpy.data.lights.new('s','SUN'); l.energy=3.7; l.angle=.03; l.color=(1,.95,.86); o=bpy.data.objects.new('s',l); o.rotation_euler=(math.radians(50),0,math.radians(62)); bpy.context.collection.objects.link(o)
def shoot(path,pos,look,lens,res,samples=32):
    from mathutils import Vector
    sc=bpy.context.scene; c=bpy.data.cameras.new('c'); c.lens=lens; o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); o.location=pos; o.rotation_euler=(Vector(look)-Vector(pos)).to_track_quat('-Z','Y').to_euler(); sc.camera=o
    sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.use_denoising=True; sc.cycles.max_bounces=2; sc.cycles.diffuse_bounces=0; sc.render.resolution_x,sc.render.resolution_y=res; sc.view_settings.view_transform='Standard'; sc.render.filepath=path; sc.render.image_settings.file_format='PNG'; bpy.ops.render.render(write_still=True)
