"""The approved picture with the game's pieces, from places.json: near only, or each by its distance. The trees are the game's own and only hinted at."""
import sys,json;MODE=sys.argv[1];sys.argv=['look.py','x','near','1','1','x'];exec(open('look.py').read().split("if __name__=='__main__'")[0]);P=json.load(open('places.json'));r=np.random.default_rng(3);from scipy.interpolate import griddata;from scipy.ndimage import gaussian_filter
S=P['small'];gr=np.array([q[1:4] for q in S if q[0].startswith(('RedMon','Amber','Straw'))]);gy0=lambda x,z:float(griddata(gr[:,[0,2]],gr[:,1],[(x,z)],'nearest')[0]);ex,ez=P['eye'];eye=np.array([ex,gy0(ex,ez)+5.6,ez]);ah=np.array([P['ahead'][0],0,P['ahead'][1]])
start(1600,900,40);C={};cnt={};T={'near':0,'mid':0,'far':0}
D=dict(Grape=(30,60),Berry=(25,55),VineBlossom=(25,55),Straw=(25,50),Amber=(30,60),RedM=(40,85),TreeHouse=(80,180),Old=(90,200),Broken=(70,160),Ladder=(60,140),Vine=(60,130))
def dist(n):
    if n.endswith('Vines'):return (60,150)
    return next(v for k,v in D.items() if n.startswith(k))
def p(n,x,y,z,s=1,a=0,R=None):
    d=np.linalg.norm(np.array([x,y,z])-eye);c=dist(n);l='near' if MODE=='near' or d<c[0] else 'mid' if d<c[1] else 'far';cnt[l]=cnt.get(l,0)+1
    for k,m in O[n][l].items():
        i=(n,l,k);C.setdefault(i,None)
        if C[i] is None:C[i]=mesh(n,k,m)
        put(C[i],(x-ex,y,z-ez),s,a,R);T[l]+=len(m['F'])
for q in S:p(q[0],*q[1:4],q[4],q[5])
H={n:np.ptp(np.concatenate([m['V'] for m in O[n]['near'].values()])[:,1]) for n in O if n.startswith('VineHang')};W={n:np.ptp(np.concatenate([m['V'] for m in O[n]['near'].values()]),0) for n in O if n.startswith('VineBow')}
for k,v in P['vines']:
    if k=='hang':n=min(H,key=lambda n:abs(H[n]-v[1])+.6*((int(v[2])+ord(n[-1]))%3));p(n,*v[0],v[1]/H[n],v[2])
    else:
        a,b=np.array(v[0]),np.array(v[1]);d=b-a;l=np.linalg.norm(d);n=min(W,key=lambda n:abs(max(W[n][0],W[n][2])-l));c=np.concatenate([m['V'] for m in O[n]['near'].values()]);s=l/max(W[n][0],W[n][2]);x_=d/l;z_=np.cross(x_,[0,1,0]);z_/=np.linalg.norm(z_);y_=np.cross(z_,x_);R=np.stack([x_,y_,z_],1);o=(c.max(0)+c.min(0))/2;o[1]=c[:,1].max();q=(a+b)/2-R@o*s;p(n,*q,s,0,R)
def trunk(x,z,y0,y1,r0,r1):
    b=[];me=bpy.data.meshes.new('t');n=14;V=[(x-ex+rr*math.cos(i/n*6.2832),-(z-ez+rr*math.sin(i/n*6.2832)),y) for y,rr in((y0,r0*1.5),(y0+5,r0),(y1,r1)) for i in range(n)];me.from_pydata(V,[],[(k*n+i,k*n+(i+1)%n,k*n+n+(i+1)%n,k*n+n+i) for k in(0,1) for i in range(n)]);m=bpy.data.materials.new('t');m.use_nodes=True;q=m.node_tree.nodes['Principled BSDF'];q.inputs[0].default_value=(.075,.06,.045,1);q.inputs['Roughness'].default_value=1;me.materials.append(m);bpy.context.scene.collection.objects.link(bpy.data.objects.new('t',me))
for i,h in enumerate(P['treehouses']):
    i=i+1;x,y,z=h['deck'];[p(n,x,y,z) for n in(f'TreeHouse{i}',f'TreeHouse{i}Vines',f'Ladder{i}')];g=gy0(x,z);trunk(x,z,g-2,y+32,2.8,1.9)
yaw=math.atan2(-ah[0],-ah[2]);x,y,z=P['arch'];p('OldGate',x,y,z,1,yaw)
for i,(x,y,z,h) in enumerate(P['pillars']):p(f'BrokenColumn{1+i%3}',x,y,z,1,i*1.9)
gx,gz=np.meshgrid(np.linspace(ex-120,ex+120,90),np.linspace(ez-150,ez+40,90));gy=gaussian_filter(griddata(gr[:,[0,2]],gr[:,1],(gx,gz),'nearest'),2)-.15
me=bpy.data.meshes.new('g');me.from_pydata(np.c_[gx.ravel()-ex,-(gz.ravel()-ez),gy.ravel()].tolist(),[],[(i*90+j+90,i*90+j+91,i*90+j+1,i*90+j) for i in range(89) for j in range(89)]);m=bpy.data.materials.new('g');m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF'];b.inputs[0].default_value=(.10,.085,.045,1);b.inputs['Roughness'].default_value=1;me.materials.append(m);bpy.context.scene.collection.objects.link(bpy.data.objects.new('g',me))
bpy.context.scene.view_settings.exposure=-.3;e=np.array([0,eye[1],0]);cam(e,e+ah*50+[0,11,0],math.radians(62));shot(f'p_{MODE}.jpg');print(MODE,cnt,T,sum(T.values()))
