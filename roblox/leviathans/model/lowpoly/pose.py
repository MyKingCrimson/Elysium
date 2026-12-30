"""the game model in Blender: load(names) builds the pieces, pose(...) bends them by their bones, exactly as the game does (four bones a point, straight mixing)"""
from gm import *; import lotan
def frames(ctl,SJ,from_=52.,to=84.):
    """joints along the curve; the back keeps its own turn in front and rolls upright behind, so the sail always stands out of the water"""
    T=lotan.Trunk(ctl,241,8,lotan.R,lotan.sec); L=T.L; out=[]; roll=0.
    for s in SJ:
        P,t,N,S,r=T.at(min(s,L-1))
        if s>L-1: P=P+t*(s-L+1)
        k=float(ss(from_,to,s)); U=V(0,0,1)-t*t[2]
        if np.linalg.norm(U)>.3: U=unit(U); a=math.atan2(-U@S,U@N); a+=2*math.pi*round((roll-a)/(2*math.pi)); roll=a     # the turn runs on without a jump
        a=-roll*k; N=N*math.cos(a)+S*math.sin(a); S=np.cross(N,t); M=np.eye(4); M[:3,:3]=np.stack([-t,S,N],1); M[:3,3]=P*SC; out.append(M)
    return out,T
def rest(bones):
    R={}
    for b in bones: M=np.eye(4); M[:3,3]=b['h']; R[b['n']]=M
    return R
def spin(ax,deg): from mathutils import Matrix; return np.array(Matrix.Rotation(math.radians(deg),4,Vector(ax)))
def solve(J,ctl,turn={},head=None,shift=0.,trunk=None):
    """world matrix of every bone: the spine lies on the curve, the rest hangs on its parent, turn = {bone: (axis, degrees)}"""
    bones=J['bones']; R=rest(bones); W={}; fr,T=trunk or frames(ctl,np.array(J['spine'])/SC+shift); par={b['n']:b['p'] for b in bones}
    # side axis of the rest body: t=-X, N=Z -> S = N x t = -Y
    base=np.diag([1.,-1.,1.,1.])
    for b in bones:
        n=b['n']
        if n[0]=='S' and n[1].isdigit(): W[n]=fr[int(n[1:])]@base
        else:
            p=par[n]; L=np.linalg.inv(R[p])@R[n]; W[n]=W[p]@L
            if n=='Head' and head is not None: W[n][:3,:3]=head
            if n in turn:
                q=turn[n]; q=q if isinstance(q[0][0],(tuple,list)) else (q,)
                for ax,d in q: W[n]=W[n]@spin(ax,d)
    return {n:W[n]@np.linalg.inv(R[n]) for n in W},W
def along(P,n=240):
    """a curve through points: places, steps, frames carried without a twist"""
    q,s=lk.spine(P,n); up=V(0,0,1) if abs(unit(V(*P[1])-V(*P[0]))[2])<.9 else V(-1,0,0); t,N,S=carry(q,up); return q,s,t,N,S
def chain(J,names,ctl,D,k=SC):
    """lays a chain of bones (an arm, a lamp stalk) on a new curve, in drawing units; every joint keeps its share of the length"""
    R={b['n']:np.array(b['h'])/k for b in J['bones']}; rq=[tuple(R[n]) for n in names]; e=V(*rq[-1])*2-V(*rq[-2]); a=along(rq+[tuple(e)]); b=along(ctl); La,Lb=a[1][-1],b[1][-1]
    from scipy.spatial import cKDTree; sa=a[1][cKDTree(a[0]).query(np.array(rq))[1]]; F=lambda c,s,m:(lambda f:np.stack([unit(f(c[2])),unit(f(c[4])),unit(f(c[3]))],1))(lambda A:np.array([np.interp(s,c[1],A[:,i]) for i in range(3)]))
    for j,n in enumerate(names):
        u=(j/len(names))**(1/.9); M=np.eye(4); Ro=F(b,u*Lb,0)@F(a,sa[j],0).T; p=np.array([np.interp(u*Lb,b[1],b[0][:,i]) for i in range(3)]); M[:3,:3]=Ro; M[:3,3]=(p-Ro@R[n])*k; D[n]=M
def bend(z,D):
    P=np.c_[z['P'],np.ones(len(z['P']))]; A=np.stack([D[n] for n in z['bones']]); Q=np.zeros((len(P),3)); N=np.zeros((len(P),3))
    for k in range(4): m=A[z['j'][:,k]]; Q+=z['w'][:,k:k+1]*np.einsum('nij,nj->ni',m,P)[:,:3]; N+=z['w'][:,k:k+1]*np.einsum('nij,nj->ni',m[:,:3,:3],z['N'])
    return Q,unit(N)
def show(who,D=None,k=1.,glow=1.,gain=1.,only=None):
    """k = scale into the scene"""
    out=[]
    for p in only or sorted(json.load(open(f'out/{who}/bones.json'))['pieces']):
        z=np.load(f'out/{who}/{p}.npz'); P,N=(z['P'],z['N']) if D is None else bend(z,D); me=bpy.data.meshes.new(p); me.from_pydata((P*k).tolist(),[],z['F'].tolist()); uv=me.uv_layers.new(); u=z['UV'][z['F'].ravel()]; uv.data.foreach_set('uv',np.c_[u[:,0],1-u[:,1]].astype('f').ravel()); me.polygons.foreach_set('use_smooth',np.ones(len(z['F']),bool)); me.normals_split_custom_set_from_vertices(N.tolist())
        lin=np.load(f'out/{who}/{p}_lin.npy')[::-1]; im=bpy.data.images.new(p,1024,1024,alpha=True,float_buffer=True); im.colorspace_settings.name='Non-Color'; im.alpha_mode='CHANNEL_PACKED'; im.pixels.foreach_set(lin.astype('f').ravel()); im.pack()
        m=bpy.data.materials.new(p); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; i=nt.nodes.new('ShaderNodeTexImage'); i.image=im; g=nt.nodes.new('ShaderNodeVectorMath'); g.operation='SCALE'; g.inputs[3].default_value=gain; nt.links.new(i.outputs[0],g.inputs[0]); nt.links.new(g.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.8; b.inputs['Specular IOR Level'].default_value=.2
        e=nt.nodes.new('ShaderNodeEmission'); nt.links.new(i.outputs[0],e.inputs['Color']); e.inputs[1].default_value=glow; mx=nt.nodes.new('ShaderNodeMixShader'); nt.links.new(i.outputs[1],mx.inputs[0]); nt.links.new(b.outputs[0],mx.inputs[1]); nt.links.new(e.outputs[0],mx.inputs[2]); nt.links.new(mx.outputs[0],nt.nodes['Material Output'].inputs['Surface']); me.materials.append(m); o=bpy.data.objects.new(p,me); bpy.context.collection.objects.link(o); out.append(o)
    return out
if __name__=='__main__':
    J=json.load(open('out/lotan/bones.json')); k=1/SC; what=sys.argv[1]
    if what=='rest': heaven('#e3e4e6','#c4c9d6',(42,30),6,amb=1.6); show('lotan',None,k,gain=3.); shoot('v_rest.png',(20,-170,60),(-2,0,0),40,(1900,800),16)
    if what=='face': heaven('#e3e4e6','#c4c9d6',(42,30),6,amb=1.6); show('lotan',None,k,gain=3.); shoot('v_face.png',(110,-34,14),(86,0,-1),45,(1500,1000),16)
    if what=='hunt':
        heaven('#e3e4e6','#c4c9d6',(42,30),6,amb=1.6); f=unit(V(1,-.18,-.42)); up=unit(V(0,0,1)-f*f[2]); D,W=solve(J,lotan.HUNT,head=np.stack([f,np.cross(up,f),up],1)); show('lotan',D,k,gain=3.); shoot('v_hunt.png',(47,-75,10),(18,2,14),29,(1500,1000),16)
