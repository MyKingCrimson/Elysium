"""Sculpt -> one closed skin (inner shells gone) -> thinned out in Blender. python3 remesh.py name voxel triangles out.npz"""
import sys,json,numpy as np,bpy,time
name,vox,tris,out=sys.argv[1],float(sys.argv[2]),int(sys.argv[3]),sys.argv[4];t=time.time();KEEP=int(sys.argv[5]) if len(sys.argv)>5 else 200
j=json.load(open(f'/tmp/L/out/{name}.json'));n=j['n'];b=open(f'/tmp/L/out/{name}.bin','rb').read();P=np.frombuffer(b,'<f4',n*3).reshape(n,3)
J=np.frombuffer(b,'u1',n*4,n*20).reshape(n,4);W=np.frombuffer(b,'u1',n*4,n*24).reshape(n,4);own=J[np.arange(n),W.argmax(1)];thin=np.zeros(len(j['bones']),bool);tubes=[]
for c,(i0,m) in j['chains'].items():
    if c.startswith('whip'):
        thin[i0:i0+m]=True;B=np.array(j['bones'],float)[i0:i0+m];k=(own>=i0)&(own<i0+m);Q=P[own==i0+m-1];e=Q[np.argmax(np.linalg.norm(Q-B[-2],axis=1))];B=np.r_[B,[e]];X=np.r_[[2*B[0]-B[1]],B,[2*B[-1]-B[-2]]];cr=lambda a,b_,c,d,u:.5*(2*b_+(c-a)*u+(2*a-5*b_+4*c-d)*u*u+(3*b_-a-3*c+d)*u**3);B=np.array([cr(*X[i:i+4],u) for i in range(m) for u in np.arange(6)/6]+[e]);r=np.linspace(.62,.22,len(B))
        S=3;v_=[];T=np.gradient(B,axis=0);T/=np.linalg.norm(T,axis=1,keepdims=True);x=np.cross(T[0],[.3,.8,.5]);x/=np.linalg.norm(x)
        for i in range(len(B)):
            x=x-T[i]*(x@T[i]);x/=np.linalg.norm(x);y=np.cross(T[i],x);v_+= [B[i]+r[i]*(x*np.cos(a)+y*np.sin(a)) for a in np.arange(S)*2*np.pi/S]
        f_=[];
        for i in range(len(B)-1):
            for k in range(S): a,b_,c_,d_=i*S+k,i*S+(k+1)%S,(i+1)*S+k,(i+1)*S+(k+1)%S;f_+=[[a,b_,d_],[a,d_,c_]]
        tubes.append((np.array(v_),np.array(f_),np.repeat(np.minimum(np.arange(len(B))/6,m),S),i0,m))
keepv=~thin[own].reshape(-1,3).any(1).repeat(3);P=P[keepv];n=len(P)
key,inv=np.unique(np.round(P*20).astype(np.int64),axis=0,return_inverse=True);F=inv.ravel().reshape(-1,3);F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])];V=key/20.
def cap(V,F):
    m=len(V);D=np.r_[F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]];h=D[:,0]*m+D[:,1];r=D[:,1]*m+D[:,0];B=D[~np.isin(h,r)];nx={}
    for a,b_ in B: nx.setdefault(b_,[]).append(a)   # walk backwards so the lid faces outwards
    V=list(V);T=[];loops=0
    while nx:
        a=next(iter(nx));L=[a];
        while True:
            q=nx.get(L[-1]);
            if not q: break
            c=q.pop()
            if not q: del nx[L[-1]]
            if c==a: break
            L.append(c)
        if len(L)>2:
            loops+=1;V.append(np.mean([V[i] for i in L],0));k=len(V)-1;T+=[[L[i],L[(i+1)%len(L)],k] for i in range(len(L))]
    print('lids',loops,len(T));return np.array(V),np.r_[F,np.array(T,F.dtype).reshape(-1,3)]
V,F=cap(V,F)
def mesh(V,F):
    m=bpy.data.meshes.new('m');m.vertices.add(len(V));m.vertices.foreach_set('co',V.astype('f4').ravel());m.loops.add(F.size);m.loops.foreach_set('vertex_index',F.astype('i4').ravel());m.polygons.add(len(F));m.polygons.foreach_set('loop_start',np.arange(0,F.size,3,dtype='i4'));m.update(calc_edges=True);o=bpy.data.objects.new('o',m);bpy.context.scene.collection.objects.link(o);bpy.context.view_layer.objects.active=o;return o
o=mesh(V,F);r=o.modifiers.new('r','REMESH');r.mode='VOXEL';r.voxel_size=vox;r.adaptivity=0
def ev(o):
    m=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh();m.calc_loop_triangles();v=np.zeros(len(m.vertices)*3,'f4');m.vertices.foreach_get('co',v);f=np.zeros(len(m.loop_triangles)*3,'i4');m.loop_triangles.foreach_get('vertices',f);return v.reshape(-1,3),f.reshape(-1,3)
v,f=ev(o);print('remesh',len(f),round(time.time()-t));import fast_simplification as fs
# throw away the skins that lie inside another one and crumbs
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components as cc
m=len(v);k,l=cc(coo_matrix((np.ones(len(f)*2),(np.r_[f[:,0],f[:,1]],np.r_[f[:,1],f[:,2]])),(m,m)),False);s=np.bincount(l[f[:,0]],minlength=k)
from mathutils.bvhtree import BVHTree
i=np.argsort(-s);vol=np.bincount(l[f[:,0]],np.einsum('ij,ij->i',v[f[:,0]],np.cross(v[f[:,1]],v[f[:,2]]))/6,minlength=k)
print(k,'skins');[print(s[c],round(vol[c]),v[l==c].min(0).round(),v[l==c].max(0).round()) for c in i[:24]]
keep=(s>=KEEP)&(vol>0);print('kept',keep.sum(),s[keep].sum(),'of',s.sum());f=f[keep[l[f[:,0]]]];u,q=np.unique(f,return_inverse=True);v,f=v[u],q.reshape(-1,3).astype('i4')
if '--fine' in sys.argv: np.savez(sys.argv[sys.argv.index('--fine')+1],v=v,f=f)
v,f=fs.simplify(v,f,target_reduction=max(0,1-tris*8/len(f)),agg=5);o2=mesh(v,f);d=o2.modifiers.new('d','DECIMATE');d.ratio=tris/len(f);v,f=ev(o2);
along=np.full(len(v),-1.);chain=np.zeros(len(v),int);joints=np.zeros(len(v),int)
for a,q,l,i0,m in tubes: f=np.r_[f,q+len(v)];v=np.r_[v,a];along=np.r_[along,l];chain=np.r_[chain,np.full(len(a),i0)];joints=np.r_[joints,np.full(len(a),m)]
print('done',len(f),len(v),v.min(0),v.max(0),round(time.time()-t));np.savez(out,v=v,f=f,along=along,chain=chain,joints=joints)
