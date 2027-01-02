"""The approved picture once more, with the game's pieces, from the style thread's places.json: near only, or each by its distance."""
import sys,json;MODE=sys.argv[1];sys.argv=['look.py','x','near','1','1','x'];exec(open('look.py').read().split("if __name__")[0]);P=json.load(open('places.json'));r=np.random.default_rng(3);eye=V=np.array([-7731.,83.2+6.2,-1434.]);to=np.array([-7677.,0,-1504.]);Rx=lambda a:np.array([[1,0,0],[0,math.cos(a),-math.sin(a)],[0,math.sin(a),math.cos(a)]]);Ry=lambda a:np.array([[math.cos(a),0,math.sin(a)],[0,1,0],[-math.sin(a),0,math.cos(a)]]);Rz=lambda a:np.array([[math.cos(a),-math.sin(a),0],[math.sin(a),math.cos(a),0],[0,0,1]])
start(1600,900,48);bpy.context.scene.view_settings.exposure=-.6;C={};cnt={};T=[0];CH=dict(small=(40,85),big=(60,130),huge=(90,200));S3=dict(madder='Sun',slate='Tree',ochre='Ochre')
def p(n,x,y,z,s=1,a=0,R=None):
    d=np.linalg.norm(np.array([x,y,z])-eye);c=CH[O[n]['size']];l='near' if MODE=='near' or d<c[0] else 'mid' if d<c[1] else 'far';cnt[l]=cnt.get(l,0)+1
    for k,m in O[n][l].items():
        i=(n,l,k);C.setdefault(i,None)
        if C[i] is None:C[i]=mesh(n,k,m)
        put(C[i],(x-eye[0],y,z-eye[2]),s,a,R);T[0]+=len(m['F'])
fl={'RedFlower4':'RedFlower3','CreamFlower1':'WhiteFlower1','CreamFlower2':'WhiteFlower2','RustFlower3':'RustFlower1'}
for n,x,y,z,s,a in P['flowers']:
    n=fl.get(n,n)
    if n.startswith(('Blossom','Tail')):n={'1':'White','2':'Rust','3':'Rust'}[n[-1]].join(n[:-1] and [n[:-1],'1'])
    p(n,x,y,z,s,a)
k=0;G=[]
for t,x,y,z,o in P['things']:
    k+=1;G.append((x,y,z))
    if t=='sword':p(f'Sword{1+k%2}',x,y,z,o[2],0,Ry(o[0])@Rx(o[1]*.8))
    if t=='spear':p('SpearBroken1' if o[0]<5 else f'Spear{1+k%2}',x,y,z,1,0,Ry(o[1])@Rz(-min(o[2],.9)))
    if t=='shield':p(f'Shield{S3[o[3]]}{1+k%4}',x,y+(1.5*abs(math.sin(o[2]))*.7 if k%4<2 else 0),z,1,0,Ry(o[1])@Rx(o[2] if k%4<2 else .12))
    if t=='helm':p(f'Helmet{1+k%3}',x,y,z,o[0],o[1])
    if t=='standing':p(f'BannerStanding{S3[o[2]]}{1+(k%3)}',x,y,z,o[1]/4.3,o[3])
    if t=='lying':p(f'BannerFallen{S3[o[1]]}{1+k%3}',x,y+.05,z,1,o[2])
    if t=='torn':p(f"BannerCaught{('Sun','Tree','Ochre')[o[1]]}{1+k%2}",x,y,z,1,o[2]-.9)
    if t=='lanternstone':p(f'StoneLantern{(1,2,1,3,1)[k%5]}',x,y,z,o[0],o[1])
    if t=='moundstone':p(f'StackedStone{1+(k%3==0)}',x,y,z,1,k)
    if t=='engine':[p(n,x,y,z,o[1],o[0]) for n in('StoneThrower1','ThrowerRoots1','ThrowerVines1')]
    if t=='gate':[p(n,x,y,z,o[1],o[0]) for n in('Gate1','GateVines1')]
    if t=='wagon':p('Wagon2',x,y,z,1,o[0])
    if t=='rampart':p('Rampart1' if o[1]!=10 else 'Rampart2',x,y,z,1,o[2])
for i in range(70):
    f,q=r.uniform(8,80),r.uniform(-1,1);d=(to-eye)*[1,0,1];d/=np.linalg.norm(d);s_=np.array([-d[2],0,d[0]]);w=eye+d*f+s_*q*f*.8
    if abs(q*f*.8)>3:p('Arrow1',w[0],83.15,w[2],1,r.normal(0,.5))
x,y,z,a=P['temple'];[p(n,x,y-.1,z,1,a) for n in O if n.startswith('Temple') and n!='TempleCorner1']
from scipy.interpolate import griddata
G+=[tuple(q[1:4]) for q in P['flowers'] if 'Flower' in q[0]];G=np.array(G);G=G[[i for i in range(len(G)) if G[i,1]<86]];gx,gz=np.meshgrid(np.linspace(-7860,-7560,70),np.linspace(-1640,-1400,70));gy=griddata(G[:,[0,2]],G[:,1],(gx,gz),'nearest')-.08
from scipy.ndimage import gaussian_filter;gy=gaussian_filter(gy,1.2)
me=bpy.data.meshes.new('g');me.from_pydata(np.c_[gx.ravel()-eye[0],-(gz.ravel()-eye[2]),gy.ravel()].tolist(),[],[(i*70+j+70,i*70+j+71,i*70+j+1,i*70+j) for i in range(69) for j in range(69)]);m=bpy.data.materials.new('g');m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF'];b.inputs[0].default_value=(.06,.10,.035,1);b.inputs['Roughness'].default_value=1;me.materials.append(m);bpy.context.scene.collection.objects.link(bpy.data.objects.new('g',me))
d=(to-eye)*[1,0,1];d/=np.linalg.norm(d);e=np.array([0,eye[1],0]);cam(e,e+d*50+[0,2.5,0],math.radians(58));shot(f'p_{MODE}.jpg');print(MODE,cnt,'triangles',T[0])
