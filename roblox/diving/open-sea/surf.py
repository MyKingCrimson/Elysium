"""The land's own painted surfaces on the sea's pieces. A paint made by S() gives no colour but a tint; the picture beneath is the one the land wears (MaterialVariant WS_/WR3_ in the game: box projection in the piece's own axes, so many studs a tile, times corner colour).
Surface 'rock' is whatever rock that coast has (ROCKS): one model, another stone in every sea."""
import os,numpy as np,math,bpy
import drake_kit; from drake_kit import Mesh as _Mesh,wob,unit,hx,V,material as _material
from sea import ss,cells,pal,ramp
T_=os.environ.get('SURF','/tmp/of/tex')
TILE=dict(pass_a=20,sea_a=20,sea_b=20,ravine_a=20,mine_a=20,planks=14,beams=14,boards=14,logwall=14,fieldwall_a1=14,king_stone=14,canvas=16,apple_bark=8,travertine=14,log_end=4,carved_band=6,army_stone=14,sand=20,silt=20,grit=20)
GT=float(os.environ.get('GROUND',20)); TILE.update(sand=GT,silt=GT)
ROCKS=dict(orchard='pass_a',bay='pass_a',cradle='sea_a',storm='sea_a',north='pass_a',reefs='sea_b',south='mine_a',sunless='sea_a'); COAST=['orchard']
def S(name,tint='#ffffff',vary=.12,moss=.5,foot=4.,k=0.,low=.55):
    t=hx(tint) if isinstance(tint,str) else np.array(tint,float); G=np.array([.50,.68,.30])
    def f(p,x,n):
        v=1+k+vary*wob(p,.16)+.6*vary*wob(p,.5,2); v=v*(low+(1-low)*ss(-1.5,foot,p[:,2]+.8*wob(p,.4))); m=moss*ss(.50,1.05,.75*n[:,2]+.62*wob(p,.30,1)+.12); c=t*np.clip(v,0,1.25)[:,None]; return c*(1-m[:,None])+c*G*m[:,None],np.zeros(len(p))
    f.surf=name; return f
class Mesh(_Mesh):
    """keeps for every face which surface it wears and where in the picture it lies. frame = (turn, place): own axes of the part being added (a hull's planks run along the hull); wear = surface forced on what comes next, whose paint is then a tint"""
    def __init__(s): super().__init__(); s.S=[]; s.U=[]; s.frame=None; s.wear=None; s.pick=None
    def add(s,T,paint,X=None,soft=None,cell=.13,both=False):
        name=s.wear or getattr(paint,'surf',None); n0=len(s.P); tr=s.tris
        super().add(T,paint,X,soft,cell,both)
        for p in s.P[n0:]:
            q=p.astype(float)
            if name is None: s.S.append(np.zeros(len(p),int)); s.U.append(np.zeros((len(p),3,2),'f')); continue
            if s.frame: q=(q-s.frame[1])@s.frame[0]
            n=np.abs(np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])); a=n.argmax(1); u=np.where((a==0)[:,None],q[:,:,1],q[:,:,0]); v=np.where((a==2)[:,None],q[:,:,1],q[:,:,2])
            uv=np.stack([u,v],-1)
            if s.pick is not None:                                                    # ground: every wedge lies turned its own way
                h=np.modf(np.abs(np.sin(q[:,:,:2].mean(1)@V(12.9898,78.233)))*43758.5)[0]; c_,s_=np.cos(h*6.283),np.sin(h*6.283); uv=np.stack([uv[...,0]*c_[:,None]-uv[...,1]*s_[:,None]+h[:,None]*77,uv[...,0]*s_[:,None]+uv[...,1]*c_[:,None]],-1)
            s.S.append(np.full(len(p),index(name))); s.U.append((uv/TILE[real(name)]).astype('f'))
    def build(s,name):
        S_=np.concatenate(s.S); U=np.concatenate(s.U); nt=super().build(name); o=bpy.data.objects[name]; me=o.data; l=me.uv_layers.new(name='T'); l.data.foreach_set('uv',U.reshape(-1,2).ravel()); ks=np.unique(S_); me.materials.clear()
        for k in ks: me.materials.append(matter(NAMES[k]))
        me.polygons.foreach_set('material_index',np.searchsorted(ks,S_).astype('i')); me.update(); s.S=[]; s.U=[]; return nt
NAMES=[None]
def real(n): return ROCKS[COAST[0]] if n=='rock' else n
def index(n):
    if n not in NAMES: NAMES.append(n)
    return NAMES.index(n)
def matter(n):
    m=_material()
    if n is None: return m
    n=real(n); k='paint_'+n
    if k in bpy.data.materials: return bpy.data.materials[k]
    m=bpy.data.materials.new(k); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; L=nt.links; b=N['Principled BSDF']; a=N.new('ShaderNodeVertexColor'); a.layer_name='Col'; uv=N.new('ShaderNodeUVMap'); uv.uv_map='T'
    im=N.new('ShaderNodeTexImage'); im.image=bpy.data.images.load(f'{T_}/{n}_Color.png'); L.new(uv.outputs[0],im.inputs[0]); mx=N.new('ShaderNodeVectorMath'); mx.operation='MULTIPLY'; L.new(im.outputs[0],mx.inputs[0]); L.new(a.outputs['Color'],mx.inputs[1]); L.new(mx.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.85; b.inputs['Specular IOR Level'].default_value=.15
    if os.path.exists(f'{T_}/{n}_Normal.png'): q=N.new('ShaderNodeTexImage'); q.image=bpy.data.images.load(f'{T_}/{n}_Normal.png'); q.image.colorspace_settings.name='Non-Color'; L.new(uv.outputs[0],q.inputs[0]); nm=N.new('ShaderNodeNormalMap'); nm.uv_map='T'; L.new(q.outputs[0],nm.inputs['Color']); nm.inputs['Strength'].default_value=.9; L.new(nm.outputs[0],b.inputs['Normal'])
    e=N.new('ShaderNodeEmission'); L.new(mx.outputs[0],e.inputs[0]); ms=N.new('ShaderNodeMixShader'); L.new(a.outputs['Alpha'],ms.inputs[0]); L.new(b.outputs[0],ms.inputs[1]); L.new(e.outputs[0],ms.inputs[2]); L.new(ms.outputs[0],N['Material Output'].inputs['Surface']); return m
def waterize_all(places,*a,**k):
    """the same fog in every surface"""
    old=places.material
    for m in [_material()]+[m for m in bpy.data.materials if m.name.startswith('paint_')]: places.material=lambda m=m:m; places.waterize(*a,**k)
    places.material=old
# --- what the land has no picture for is painted by hand, as richly as its neighbours: patches, dark seams, specks, growth
def rich(R,s=.5,seam=0.,speck=0.,grow=0.,up=.25,k=0.,gcol='#5d7040',size=1.,foot=0.):
    R=ramp(*R) if isinstance(R[0],str) else R; g_=hx(gcol)
    def f(p,x,n):
        t=.45+k+.15*wob(p,s)+.08*wob(p,s*2.7,3)+up*n[:,2]
        if foot: t=t-.3*(1-ss(0,foot,p[:,2]))
        d1,d2,q=cells(p,size); c=pal(np.clip(t+.12*(q-.5),0,1),R)
        if seam: c=c*(1-seam*(1-ss(0,.13,d2-d1)))[:,None]
        if speck: e1,_,q2=cells(p,size*.42,5); m=(e1<.30)&(q2<speck); c[m]=np.clip(c[m]*1.7+.03,0,1)
        if grow: m=grow*ss(.1,.6,wob(p,.55,4)+.6*n[:,2]-.25); c=c*(1-m[:,None])+g_*(.7+.5*q[:,None])*m[:,None]
        return c,np.zeros(len(p))
    return f
