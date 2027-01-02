# the approved picture's own flowers, once all near, once by distance
import json,sys;from pic import *;from scipy.interpolate import griddata
O=pickle.load(open('out.pkl','rb'));P=json.load(open('/tmp/ef/places.json'));G=np.array([p[1:4] for p in P if 'Flower' in p[0] or p[0].startswith(('Pale','Big'))]);eye=np.array([1742.,0,2276]);print(G.min(0),G.max(0))
fw=np.array([54.,0,-59]);fw/=np.linalg.norm(fw);eye[1]=np.percentile(G[:,1],50)+14
for mode in sys.argv[1:]:
    s=start(1600,900,48)
    gx,gz=np.meshgrid(np.linspace(G[:,0].min()-30,G[:,0].max()+30,70),np.linspace(G[:,2].min()-30,G[:,2].max()+30,70));gy=griddata(G[:,[0,2]],G[:,1],(gx,gz),'linear');nn=griddata(G[:,[0,2]],G[:,1],(gx,gz),'nearest');gy=np.where(np.isnan(gy),nn,gy)-.1
    me=bpy.data.meshes.new('g');me.from_pydata(np.c_[gx.ravel(),-gz.ravel(),gy.ravel()].tolist(),[],[(i*70+j,i*70+j+1,i*70+j+71,i*70+j+70) for i in range(69) for j in range(69)]);m=bpy.data.materials.new('g');m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF'];b.inputs[0].default_value=(.035,.06,.035,1);b.inputs['Roughness'].default_value=1;me.materials.append(m);s.collection.objects.link(bpy.data.objects.new('g',me))
    C={};T=0;c={'near':0,'mid':0,'far':0}
    for n,x,y,z,sc,a in P:
        d=np.linalg.norm(np.array([x,y,z])-eye);l='near' if mode=='near' or d<40 else 'mid' if d<85 else 'far';c[l]+=1
        for k,me in O[n][l].items():
            i=(n,l,k)
            if i not in C:C[i]=mesh(str(i),k,me)
            put(C[i],(x,y,z),sc,a);T+=len(me['F'])
    print(mode,c,'triangles',T);cam(eye,eye+fw*50+np.array([0,-6,0]),math.radians(50));shot(f'/tmp/ef/w/p_{mode}.png')
