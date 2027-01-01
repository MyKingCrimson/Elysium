"""Lotan lying straight along +X (head at +X), painted, for the sea thread. 1 unit = 1 stud."""
import os; os.environ['DET']='3'
import sys,json; from dread import *; import lotan
lk.EYEK=.42; keep=lambda gl,p:((np.abs(gl-.5)<.02)|((np.abs(gl-.85)<.02)&(wob(p,.35)>.0)),np.where(np.abs(gl-.5)<.02,1.6,.55))
stage() if 'stage' in globals() else None
M=Dark('#5d6675',.22,.004,.20,1.15,keep); T,X=lotan.build(M,[(88-11*i,0,0) for i in range(17)],(200,-60,-20),(1,0,-.02),18,pads=1.)
P=np.concatenate(M.P).reshape(-1,3)*30; C=np.repeat(np.concatenate(M.C),3,0); G=np.repeat(np.concatenate(M.G),3,0); print(len(P)//3,P.min(0),P.max(0),T.L*30)
me=bpy.data.meshes.new('Lotan'); n=len(P); me.from_pydata(P.tolist(),[],np.arange(n).reshape(-1,3).tolist()); a=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); a.data.foreach_set('color',np.c_[np.clip(C,0,1),np.ones(n)].astype('f').ravel()); me.color_attributes.active_color=a; me.materials.append(material()); o=bpy.data.objects.new('Lotan',me); bpy.context.collection.objects.link(o)
for q in bpy.data.objects: q.select_set(q is o)
bpy.ops.export_scene.gltf(filepath='/tmp/m/lotan-round6-straight.glb',use_selection=True,export_yup=True,export_vertex_color='ACTIVE',export_all_vertex_colors=True)
np.savez_compressed('/tmp/m/lotan-round6-straight.npz',P=P.astype('f4'),C=C.astype('f4'),G=G.astype('f4'))
json.dump(dict(unit='studs',axis='+X is the head, +Z up (npz); the glb is Y up',triangles=n//3,body_length=round(T.L*30),low=P.min(0).round(1).tolist(),high=P.max(0).round(1).tolist(),spine=[[round(float(T.at(s)[0][0]*30),1),0,0,round(float(T.at(s)[4]*30),1)] for s in np.linspace(0,T.L,40)],spine_is='x, y, z, body radius from head to tail'),open('/tmp/m/lotan-round6-straight.json','w'))
