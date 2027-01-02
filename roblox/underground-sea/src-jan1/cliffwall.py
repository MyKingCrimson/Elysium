"""the unseen wall of the Rope Harbour's western cliff, as plain boxes: the old shape reached into the winch hall. python3 cliffwall.py Below_Winch1.glb -> cliffwall.json (harbour's x, y, z of the middle, size)"""
import bpy,sys,json,numpy as np,os
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=sys.argv[1])
P=[]
for o in bpy.data.objects:
    if o.type!='MESH' or not o.name.startswith(('NewBasaltA','NewBasaltBack')): continue
    m=o.data; m.calc_loop_triangles(); v=np.array([o.matrix_world@x.co for x in m.vertices]); t=v[np.array([x.vertices[:] for x in m.loop_triangles])]
    a=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)/2; rng=np.random.default_rng(1)
    k=np.repeat(np.arange(len(t)),np.maximum(4,a*.8).astype(int)); u=rng.random((len(k),2)); f=u.sum(1)>1; u[f]=1-u[f]; P.append(t[k,0]+(t[k,1]-t[k,0])*u[:,:1]+(t[k,2]-t[k,0])*u[:,1:])
P=np.concatenate(P); print('points',len(P),P.min(0),P.max(0)); out=[]
for lo,hi,g in ((-20,60,4),(60,340,8)):
    q=P[(P[:,2]>lo)&(P[:,2]<hi)]; c=np.floor(q[:,:2]/g).astype(int); S,n=np.unique(c,axis=0,return_counts=True); S={tuple(x) for x,k in zip(S,n) if k>6}
    N=0
    while S:
        x,y=min(S); w=1
        while (x+w,y) in S: w+=1
        h=1
        while (x,y+h) in S: h+=1
        r=[(x+i,y) for i in range(w)] if w>=h else [(x,y+i) for i in range(h)]
        if w>=h:
            k=1
            while all((x+i,y+k) in S for i in range(w)): r+=[(x+i,y+k) for i in range(w)]; k+=1
            h=k
        else:
            k=1
            while all((x+k,y+i) in S for i in range(h)): r+=[(x+k,y+i) for i in range(h)]; k+=1
            w=k
        S-=set(r); N+=1; out.append([(x+w/2)*g,(y+h/2)*g,(lo+hi)/2,w*g,h*g,hi-lo])
    print('band',lo,hi,N)
json.dump(out,open(os.path.dirname(os.path.abspath(__file__))+'/cliffwall.json','w'))
b=np.array(out); near=[x for x in out if abs(x[0]+246)<21+x[3]/2 and abs(x[1]+86)<18+x[4]/2]; print(len(out),'in the shaft',near)
st=[x for x in out if x[0]-x[3]/2<-197 and x[0]+x[3]/2>-277 and x[1]-x[4]/2<-58 and x[1]+x[4]/2>-106]; print('over the stage',st)
