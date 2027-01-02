"""Stills of the planted Vine Wood from any spot, the game's pieces by distance, lit as the game lights. python3 draw.py out.jpg ex ez lx lz lup [W H spp] ; NIGHT=1"""
import sys,os,pickle,json,math,numpy as np
OUT=os.path.abspath(sys.argv[1]);ex,ez,lx,lz,lup=map(float,sys.argv[2:7]);WP,HP,SP=[int(v) for v in(sys.argv[7:10] or (960,540,8))];NIGHT=bool(os.environ.get('NIGHT'));LAY=os.environ.get('LAY','/tmp/vp/lay2.json');CROWN=float(os.environ.get('CROWN','1'))
sys.path[:0]=['/tmp/vp','/tmp/t6','/tmp/t5'];os.chdir('/tmp/t5');import scene;from scene import *
import tree,kinds,trunk3,tree_middle_tucked as tuck
from scipy import ndimage as nd
W=pickle.load(open('/tmp/vp/wood2.pkl','rb'));O=pickle.load(open('/tmp/vp/shapes.pkl','rb'));L=json.load(open(LAY));PC=json.load(open('/tmp/vp/pieces.json'));DE=np.array(L['depth']);LI=json.load(open('/mnt/project-files/world-surfaces/woods-v2/vine-shapes/game/list.json'))['shapes']
CF=dict(sc=(1,.84,.62),fill=(.44,.43,.45),mist=(158,148,142),warm=(244,216,172),near=30,far=190,power=3.5,sun=(.55,-.62,.30))
if NIGHT:CF.update(sc=(.52,.66,1.),fill=(.15,.17,.25),mist=(30,36,58),warm=(74,78,104),near=24,far=150,power=.9)
scene.SUNC=CF['sc'];scene.FILL=CF['fill'];mat.__defaults__=mat.__defaults__[:-1]+(CF['fill'],)
H,D,X0,Z0,ST,N=[W[k] for k in('H','D','X0','Z0','ST','N')];s2=lambda A,x,z,a=X0,b=Z0,s=ST:float(nd.map_coordinates(A,[[(x-a)/s],[(z-b)/s]],order=1,mode='nearest')[0])
Y=lambda x,z:s2(H,x,z);PD=lambda x,z:s2(D,x,z);DP=lambda x,z:s2(DE,x,z,-9120,2440,10);V3=lambda *a:np.array(a,float)
fw=V3(lx-ex,0,lz-ez);fw/=np.linalg.norm(fw);rt=V3(-fw[2],0,fw[0]);ey=Y(ex,ez)+float(os.environ.get('EYE','6.5'));TAN=math.tan(math.radians(31))*WP/HP
def seen(x,z,pad):o=V3(x-ex,0,z-ez);f,r=o@fw,o@rt;return f>-pad and abs(r)<max(f,0)*TAN*1.1+pad*1.25
TD='/tmp/t5/tex/';T6='/tmp/t6/tex/';VI='/tmp/vi/';tri=dict(trees=0,small=0,pieces=0);dr=dict(trees=0,small=0,pieces=0)
# ground
ns=lambda s,k:nd.gaussian_filter(np.random.default_rng(k).normal(size=(N,N)),s);nz=lambda a:a/a.std();XX,ZZ=np.meshgrid(X0+np.arange(N)*ST,Z0+np.arange(N)*ST,indexing='ij');PW=np.clip(1-(D+nz(ns(1.4,1))*1.3-1.2)/4.5,0,1);mo=nz(ns(4.5,2))+.5*nz(ns(1.5,3));MW=np.clip((mo-np.quantile(mo,.62))*1.6+.5,0,1)*(1-PW);DG=nd.map_coordinates(DE,[(XX+9120)/10,(ZZ-2440)/10],order=1,mode='nearest');MW=np.maximum(MW,np.clip(1.15-DG*2.2+.35*nz(ns(3,9)),0,1)*(1-PW))
m=mat(TD+'f_wine.png',scale=.055);n=m.node_tree;NN=n.nodes.new;K=n.links.new;x=[q for q in n.nodes if q.type=='MIX'][0];img=[q for q in n.nodes if q.type=='TEX_IMAGE'][0];src=img.inputs[0].links[0].from_socket;col=img.outputs[0];at=NN('ShaderNodeVertexColor');at.layer_name='W';sp=NN('ShaderNodeSeparateColor');K(at.outputs[0],sp.inputs[0])
for k,pic in((0,'f_moss_dk'),(1,'f_path')):
    i=NN('ShaderNodeTexImage');i.image=bpy.data.images.load(TD+pic+'.png',check_existing=True);K(src,i.inputs[0]);y=NN('ShaderNodeMix');y.data_type='RGBA';K(sp.outputs[k],y.inputs[0]);K(col,y.inputs[6]);K(i.outputs[0],y.inputs[7]);col=y.outputs[2]
y=NN('ShaderNodeMix');y.data_type='RGBA';y.blend_type='MULTIPLY';y.inputs[0].default_value=1;K(col,y.inputs[6]);K(sp.outputs[2],y.inputs[7]);K(y.outputs[2],x.inputs[6])
i,j=np.meshgrid(np.arange(N-1),np.arange(N-1),indexing='ij');k=(i*N+j).ravel();gV=np.stack([XX-ex,H,ZZ-ez],-1).reshape(-1,3);gF=np.concatenate([np.stack([k,k+1,k+N+1],1),np.stack([k,k+N+1,k+N],1)]);dx,dz=np.gradient(H,ST);gN=np.stack([-dx,np.ones_like(dx),-dz],-1).reshape(-1,3);gN/=np.linalg.norm(gN,axis=1,keepdims=True)
me=mesh((gV,gN,np.zeros((len(gV),2)),gF),m);ca=me.color_attributes.new('W','FLOAT_COLOR','POINT');br=np.clip(.92+.12*nz(ns(5.6,5)),.66,1.15);ca.data.foreach_set('color',np.stack([MW,PW,br,np.ones_like(br)],-1).reshape(-1).astype('f4'));put(me,0,0,0)
# trees
MC={};bk=lambda p:mat(T6+p+'3.png',(1,1,1),nor=T6+p+'3_n.png')
def leafmat(n):return mat(T6+'leaves_autumn3.png',(.66,.36,.62),alpha=True) if 'Red' in n else mat(T6+('leaves_birch3' if 'Birch' in n else 'leaves_green3')+'.png',(.98,.94,.70),alpha=True)
from mathutils.bvhtree import BVHTree
sys.path.insert(0,'/tmp/vi')
def near_only(a,far=1.):                                      # leaves that stand free of their crown from afar are left out (told to the style thread)
    from rd import comps
    V,N_,U,F=a[:4];K=np.round(V,3);_,f,ix=np.unique(K,axis=0,return_index=True,return_inverse=True);ix=ix.ravel();from scipy.sparse import coo_matrix;from scipy.sparse.csgraph import connected_components as cc
    G_=ix[F];e=np.r_[G_[:,:2],G_[:,1:]];_,lab=cc(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(len(f),len(f))),False);lf=lab[G_[:,0]];cn=np.bincount(lf);big=cn[lf]>12;t=BVHTree.FromPolygons(V.tolist(),F[big].tolist());keep=big.copy()
    for q in np.unique(lf[~big]):
        m=lf==q;P=V[F[m].ravel()];d=[t.find_nearest(p.tolist())[3] for p in P];keep[m]=np.mean(d)<2.7*far and min(d)<1.3*far
    return (V,N_,U,F[keep])
def treeparts(n,l):
    if (n,l) in MC:return MC[n,l]
    b=n.replace('Red','');R=[]
    if 'Oak' in b:
        a,t=tree.make(b,l);a=tuck.make(b,1)[0] if l==1 else near_only(a,2.2) if l else a;R=[(mesh(a,leafmat(n)),'L',len(a[3]))]
        if l<2:t=trunk3.trunk(b,l)[0]
        R.append((mesh(t,bk('oak_bark') if l<2 else mat(TD+'oak_bark.png')),'T',len(t[3])))
    else:
        for k,(a,p) in kinds.kind(b,l).items():
            if 'bark' in p and l<2:a=trunk3.trunk(b,l)[0]
            R.append((mesh(a,(bk(p) if l<2 else mat(TD+p+'.png')) if 'bark' in p else mat(TD+'wild.png',(.88,.98,.86),alpha=True) if p=='wild' else mat(T6+'leaves_birch3.png',(.88,.98,.70),alpha=True) if 'Willow' in n else leafmat(n)),'T' if 'bark' in p else 'B',len(a[3])))
    MC[n,l]=R;return R
for t in W['T2']:
    x,y,z=t['foot'];d=math.hypot(x-ex,z-ez)
    if d>430 or not seen(x,z,60*t['k']) or d<3.5:continue
    l=0 if d<75 else 1 if d<180 else 2
    for me,w,c in treeparts(t['n'],l):
        s=t['k'];put(me,x-ex,y+(14*s*(t['lift']-1) if w=='L' else 0),z-ez,s if w=='L' else (s,s*t['lift'],s),t['ry']);tri['trees']+=c;dr['trees']+=1
# pieces and small plants
TEX=dict(Paint='vine-atlas',Glow='vine-atlas',Monstera='vine-monstera',boards='vine-wood',weave='weave',leaf_wine='leaf_wine',leaves_plane='leaves_plane',stone='stone',f_moss='f_moss');HOLE=('Monstera','leaf_wine','leaves_plane')
def glow(pic,c,e):
    m=bpy.data.materials.new('g');m.use_nodes=True;n=m.node_tree;n.nodes.clear();i=n.nodes.new('ShaderNodeTexImage');i.image=bpy.data.images.load(pic,check_existing=True);E=n.nodes.new('ShaderNodeEmission');E.inputs[1].default_value=e;n.links.new(i.outputs[0],E.inputs[0]);A=n.nodes.new('ShaderNodeAddShader');B_=n.nodes.new('ShaderNodeEmission');B_.inputs[1].default_value=0;n.links.new(E.outputs[0],A.inputs[0]);n.links.new(B_.outputs[0],A.inputs[1]);o=n.nodes.new('ShaderNodeOutputMaterial');n.links.new(A.outputs[0],o.inputs[0]);return m
def pmat(k,sh):
    if k=='Glow':return glow(VI+'vine-atlas.png',None,1.5)
    if k=='bush':return mat(T6+('leaves_plane3' if 'Grape' in sh else 'leaves_green3')+'.png',(.72,.90,.42) if 'Grape' in sh else (.80,.84,.52),alpha=True)
    t=dict(leaves_plane=(.78,1.,.50),f_moss=(1.1,1.15,.7),stone=(1.1,1.04,.96)).get(k,(1,1,1));return mat(VI+TEX[k]+'.png',t,alpha=k in HOLE)
PM={}
def part(n,l,k,mid=None):
    q=(n,l,k)
    if q not in PM:m=O[n][l][k];PM[q]=(mesh((m['V'],m['N'],m['U'],m['F']),pmat(k,n)),len(m['F']))
    return PM[q]
from mathutils import Matrix;Cc=np.array([[1,0,0],[0,0,-1],[0,1,0]])
def place(n,x,y,z,s,R,kind,change,gone,pad=8):
    d=math.sqrt((x-ex)**2+(z-ez)**2+.25*(y-ey)**2)
    if d>gone or not seen(x,z,pad) or d<1.2:return
    l='near' if d<change[0] else 'mid' if d<change[1] else 'far'
    for k in O[n][l]:
        me,c=part(n,l,k);o=bpy.data.objects.new('o',me);S.collection.objects.link(o);o.location=(x-ex,-(z-ez),y);o.scale=(s,)*3;o.rotation_mode='QUATERNION';o.rotation_quaternion=Matrix((Cc@R@Cc.T).tolist()).to_quaternion();tri[kind]+=c;dr[kind]+=1
RY=lambda a:np.array([[math.cos(a),0,math.sin(a)],[0,1,0],[-math.sin(a),0,math.cos(a)]])
HOUSES=[]
for n,x,y,z,s,a,R in PC:
    i=LI[n];place(n,x,y,z,s,RY(a) if R is None else np.array(R),'pieces',i['change'],i['gone'] or 480,26)
    if n in('TreeHouse1','TreeHouse2'):HOUSES.append((x,y,z,a,n))
cnt=0
for n,x,y,z,s,rx,ry_,rz,ux,uy,uz,sn,rank,hook in L['plants']:
    u=V3(ux,uy,uz);u/=np.linalg.norm(u);e=V3(rx,ry_,rz);e-=u*(e@u);e/=np.linalg.norm(e);R=np.stack([e,u,np.cross(e,u)],1);ch=LI[n]['change'] if n in LI else (45,100);place(n,x,y,z,s,R,'small',ch,sn*(.62+.38*(rank*7.31%1)),10 if hook else 5);cnt+=1
# walls of the terraces: field stone
sys.path.insert(0,'/tmp/t5');r=np.random.default_rng(5);ST_=mat(TD+'stone_dry.png',(1.02,.96,.88),scale=.11);ST2=mat(TD+'stone_dry.png',(.80,.77,.72),scale=.11)
def block(c,s,a,m,rn):
    K_=np.array([[i,j,k] for i in(-1,1) for j in(-1,1) for k in(-1,1)],float)*.5*(1+rn.uniform(-.22,.08,(8,3)))*s;co,si=math.cos(a),math.sin(a);K_=np.stack([K_[:,0]*co+K_[:,2]*si,K_[:,1],-K_[:,0]*si+K_[:,2]*co],1);V=[];Nn=[];F=[]
    for f in((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)):
        q=K_[list(f)];nn=np.cross(q[1]-q[0],q[2]-q[0]);nn/=np.linalg.norm(nn)
        if nn@q.mean(0)<0:q=q[::-1];nn=-nn
        o=len(V);V+=list(q+c);Nn+=[nn]*4;F+=[[o,o+1,o+2],[o,o+2,o+3]]
    return V,Nn,F
for w in W['WALLS']:
    if not seen(w[0],w[2],26) or math.hypot(w[0]-ex,w[2]-ez)>300:continue
    a=w[3];o=V3(math.cos(a),0,-math.sin(a));rn=np.random.default_rng(int(abs(w[0])*3));B=[[[],[],[]],[[],[],[]]];y=0
    while y<w[5]:
        h=rn.uniform(.8,1.5);t=-w[4]/2+rn.uniform(-.8,0)
        while t<w[4]/2-.3:
            b=rn.uniform(1.6,4.4);
            if y<w[5]*(1-.38*abs(math.sin(t*.31+w[0]))):
                c=V3(w[0]-ex,0,w[2]-ez)+o*(t+b/2);c[1]=w[1]-w[5]/2+y+h/2;q=B[int(rn.integers(2))];V,Nn,F=block(c,np.array([b*.98,h*1.02,3.1*rn.uniform(.86,1.1)]),a+rn.normal(0,.03),None,rn);k=len(q[0]);q[0]+=V;q[1]+=Nn;q[2]+=[[i+k for i in f] for f in F]
            t+=b
        y+=h
    for q,mm in zip(B,(ST_,ST2)):
        if q[0]:put(mesh((np.array(q[0]),np.array(q[1]),np.zeros((len(q[0]),2)),np.array(q[2])),mm),0,0,0);tri['pieces']+=len(q[2]);dr['pieces']+=1
# grass: the meadow's own blades in this wood's height and colour
from PIL import Image
g0,g1=((70,78,40),(146,140,78));a=np.linspace(0,1,64)[:,None,None];Image.fromarray(np.broadcast_to(np.array(g0)*a+np.array(g1)*(1-a),(64,8,3)).astype('uint8')).save('/tmp/vp/gr.png');gm=mat('/tmp/vp/gr.png')
def tuft(seed):
    r=np.random.default_rng(seed);V=[];U=[];F=[]
    for _ in range(110):
        a=r.uniform(0,6.3);q=2.4*math.sqrt(r.random());p=V3(math.cos(a)*q,0,math.sin(a)*q);a=r.uniform(0,6.3);o=V3(math.cos(a),0,math.sin(a));l=1.1*r.uniform(.4,1.15);bn=r.uniform(.15,.6)*l;w=V3(-o[2],0,o[0])*.055;k=len(V);V+=[p-w,p+w,p+V3(0,l*.55,0)+o*bn*.3-w*.8,p+V3(0,l*.55,0)+o*bn*.3+w*.8,p+V3(0,l,0)+o*bn];U+=[[.5,.98],[.5,.98],[.5,.5],[.5,.5],[.5,.03]];F+=[[k,k+1,k+3],[k,k+3,k+2],[k+2,k+3,k+4]]
    return np.array(V),np.tile([0,1.,0],(len(V),1)),np.array(U),np.array(F)
TF=[mesh(tuft(i),gm) for i in range(5)];gr=nz(ns(2.5,31));r=np.random.default_rng(8);G=0
for _ in range(26000):
    f=3+105*r.random()**.75;q=r.uniform(-1,1)*(f*TAN*1.05+5);x,z=ex+fw[0]*f+rt[0]*q,ez+fw[2]*f+rt[2]*q;e=min((s2(gr,x,z)+.22*math.sin(x*1.7+z*.6)*math.sin(z*1.9-x*.8)-.45-(.3 if f>60 else 0))/.75,(PD(x,z)-2.2)/5)
    if e<=0 or r.random()>.12+.88*e:continue
    e=min(1,e);sx,sz=(Y(x+2,z)-Y(x-2,z))/4,(Y(x,z+2)-Y(x,z-2))/4;o=put(TF[int(r.integers(5))],x-ex,Y(x,z)-.06,z-ez,float(r.uniform(.6,1.1))*(.42+.58*e),float(r.uniform(0,6.3)));u=mathutils.Vector((-sx,sz,1)).normalized();o.rotation_euler=(mathutils.Vector((0,0,1)).rotation_difference(u).to_matrix()@mathutils.Matrix.Rotation(r.uniform(0,6.3),3,'Z')).to_euler();G+=1
    if G>4500:break
# one player for the size, lamps of the houses
if os.environ.get('MAN','1')=='1':
    a,b=[float(v) for v in os.environ.get('MANAT','17,2').split(',')];x,z=ex+fw[0]*a+rt[0]*b,ez+fw[2]*a+rt[2]*b;man(x-ex,z-ez,Y(x,z))
for x,y,z,a,n in HOUSES:
    m=next(p['middle'] for p in LI[n]['parts'] if p['surface']=='Glow');c=V3(x,y,z)+RY(a)@np.array(m)
    if seen(c[0],c[2],10):
        HALO.append((c[0]-ex,c[1],c[2]-ez,(13 if NIGHT else 9),.42 if NIGHT else .10,(1,.72,.40)))
        if NIGHT:
            o=V3(math.cos(0),0,0);l=bpy.data.lights.new('p','POINT');l.energy=9000;l.color=(1,.62,.3);l.shadow_soft_size=.6;q=bpy.data.objects.new('p',l);S.collection.objects.link(q);v=RY(a)@np.array([m[0],0,m[2]]);v/=np.linalg.norm(v)+1e-9;q.location=(c[0]-ex+v[0]*6,-(c[2]-ez+v[2]*6),c[1]-2)
if NIGHT:
    for p in L['plants']:
        if p[0].startswith('Amber') and seen(p[1],p[3],2) and 4<math.hypot(p[1]-ex,p[3]-ez)<min(150,p[11]):HALO.append((p[1]-ex,p[2]+1.1*p[4],p[3]-ez,(1.5 if p[4]<1.8 else 2.6)*p[4]/1.5,.75,(1,.64,.26)));NG=globals().get('NG',0)+1
r=np.random.default_rng(2)
for _ in range(45):f=r.uniform(8,90);q=r.uniform(-1,1)*f*.8;x,z=ex+fw[0]*f+rt[0]*q,ez+fw[2]*f+rt[2]*q;HALO.append((x-ex,Y(x,z)+r.uniform(1,20),z-ez,r.uniform(.12,.26),1.,(1,.82,.5)))
print('glows',globals().get('NG'),os.path.basename(OUT),'triangles',tri,sum(tri.values()),'parts',dr,sum(dr.values()),'trees',dr['trees']//2,'depth',round(DP(ex,ez),2),'path',round(PD(ex,ez),1))
shoot(OUT,(0,ey,0),(lx-ex,Y(lx,lz)+lup,lz-ez),62,WP,HP,SP,CF['sun'],CF['power'],CF['mist'],CF['far'],.92,CF['warm'],CF['near'])
