"""One long body as several meshes, each under 20,000 triangles with pictures of its own: python3 parts.py lotan fine.npz  -> l_front.npz, l_back.npz
The pieces overlap by a ring of skin, so no gap opens where they meet."""
import sys,json,numpy as np,bpy,fast_simplification as fs
from scipy.spatial import cKDTree
name,fine=sys.argv[1:3];d=np.load(fine);v,f=d['v'],d['f'];tubes=np.load(sys.argv[3])
j=json.load(open(f'/tmp/L/out/{name}.json'));n=j['n'];b=open(f'/tmp/L/out/{name}.bin','rb').read();P=np.frombuffer(b,'<f4',n*3).reshape(n,3)[::2];J=np.frombuffer(b,'u1',n*4,n*20).reshape(n,4)[::2];W=np.frombuffer(b,'u1',n*4,n*24).reshape(n,4)[::2];own=J[np.arange(len(P)),W.argmax(1)]
CUT=215.;LAP=7.;BACK=('rod3','rod4','rod5');nm=j['names'];kind=np.array([0 if x.startswith('spine') else 1 if x.startswith(BACK) else 2 for x in nm])  # 0 by place, 1 back, 2 front
c=v[f].mean(1);k=kind[own[cKDTree(P).query(c)[1]]]
def mesh(V,F):
    m=bpy.data.meshes.new('m');m.from_pydata(V.tolist(),[],F.tolist());o=bpy.data.objects.new('o',m);bpy.context.scene.collection.objects.link(o);return o
def ev(o):
    m=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh();m.calc_loop_triangles();return np.array([x.co for x in m.vertices]),np.array([x.vertices for x in m.loop_triangles])
for part,who,count in (('front',(k==2)|((k==0)&(c[:,2]>CUT-LAP)),int(sys.argv[4])),('back',(k==1)|((k==0)&(c[:,2]<CUT+LAP)),int(sys.argv[5]))):
    u,q=np.unique(f[who],return_inverse=True);a,t=v[u].astype('f4'),q.reshape(-1,3).astype('i4')
    # crumbs that lost their body at the cut
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components as cc
    _,l=cc(coo_matrix((np.ones(len(t)*2),(np.r_[t[:,0],t[:,1]],np.r_[t[:,1],t[:,2]])),(len(a),len(a))),False);s=np.bincount(l[t[:,0]]);t=t[s[l[t[:,0]]]>400]
    a,t=fs.simplify(a,t,target_reduction=max(0,1-count*6/len(t)),agg=4);o=mesh(a,t);m=o.modifiers.new('d','DECIMATE');m.ratio=count/len(t)
    if part=='back':  # a tail that bends: even triangles, thinning would leave long flat ones in the fins that tear in a turn
        import pyacvd,pyvista as pv
        q=pyacvd.Clustering(pv.PolyData(a,np.c_[np.full(len(t),3),t].ravel()));q.subdivide(1);q.cluster(count//2);r=q.create_mesh();a,t=np.array(r.points),r.faces.reshape(-1,4)[:,1:]
        e1,e2=a[t[:,1]]-a[t[:,0]],a[t[:,2]]-a[t[:,0]];print('volume',(np.cross(a[t[:,0]],a[t[:,1]])*a[t[:,2]]).sum())
    else: a,t=ev(o)
    al=np.full(len(a),-1.);ch=np.zeros(len(a),int);jo=np.zeros(len(a),int)
    if part=='front':
        w=tubes['along']>=0;u=np.flatnonzero(w);re=np.full(len(w),-1);re[u]=np.arange(len(u))+len(a);tf=tubes['f'][w[tubes['f']].all(1)];t=np.r_[t,re[tf]];a=np.r_[a,tubes['v'][u]];al=np.r_[al,tubes['along'][u]];ch=np.r_[ch,tubes['chain'][u]];jo=np.r_[jo,tubes['joints'][u]]
    print(part,len(t),a.min(0).round(),a.max(0).round());np.savez(f'l_{part}.npz',v=a,f=t,along=al,chain=ch,joints=jo)
