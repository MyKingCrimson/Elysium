"""the three repairs of Jan 1 in one model file, the two stone pictures in a second. python3 pack5.py -> import/Below_Winch1.glb, Below_SurfacesE1.glb, res.json"""
import sys,json; sys.argv=['x','none']; sys.path[:0]=['/tmp/r2','/tmp/pk2','/tmp/k','/tmp/m','/tmp/o1']
import pack; from pack import *; import numpy as np
import harbour2 as h2, harbour as H, winch as W, ground; from harbour import I
pack.OUT='/tmp/r2/import'
I.PL[:]=[]; h2.terraces(); M=[]; clean()
for g in I.G:
    if g.name.startswith('Basalt'): M+=[('New'+g.name,*m) for m in split('New'+g.name,g.obj())]
for g in W.all_(): M+=[(g.name,*m) for m in split(g.name,g.obj())]
SK={'rock':'rock_beds'}
for n,mt,v,F,uv,N in ground.meshes(): M.append(('New'+n,f'New{n}__{SK.get(mt,mt)}',SK.get(mt,mt),v,F,uv,N))
clean(); [bpy.data.meshes.remove(m) for m in list(bpy.data.meshes)]; res={}
for pc,nm,g,v,F,uv,N in M:
    v=np.asarray(v); F=[f for f in F if np.linalg.norm(np.cross(v[f[1]]-v[f[0]],v[f[2]]-v[f[0]]))>1e-5]; use=sorted({i for f in F for i in f}); mp={i:j for j,i in enumerate(use)}; v=v[use]; uv=np.asarray(uv)[use]; N=np.asarray(N)[use]; F=[[mp[i] for i in f] for f in F]
    assert len(F)<20000 and nm not in res,(nm,len(F)); assert len(nm)<50
    fn=np.array([np.cross(v[f[1]]-v[f[0]],v[f[2]]-v[f[0]]) for f in F]); bad=sum(np.dot(a,N[f[0]])<0 for a,f in zip(fn,F))
    if bad: print('turned',nm,bad,len(F))
    obj(nm,v,F,uv,N); lo,hi=v.min(0),v.max(0); c=(lo+hi)/2; s=hi-lo; res[nm]=dict(piece=pc,surface=g,tris=len(F),centre=[round(float(x),3) for x in(c[0],c[2],-c[1])],size=[round(float(x),3) for x in(s[0],s[2],s[1])])
marks('Below_Winch1'); print(round(write('Below_Winch1'),2),'MB'); json.dump(dict(res=res,box=W.BOX,lever=list(map(float,W.LEVER)),start=[list(map(float,p)) for p in W.START],head=list(map(float,W.HEAD)),ca=list(map(float,W.CA)),cb=list(map(float,W.CB))),open('/tmp/r2/res.json','w'),indent=0)
def mat(n):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.9; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'/tmp/r2/{n}.png'); nt.links.new(t.outputs[0],b.inputs['Base Color']); t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'/tmp/r2/{n}_n.png'); t.image.colorspace_settings.name='Non-Color'; q=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs[0],q.inputs['Color']); nt.links.new(q.outputs[0],b.inputs['Normal']); return m
for j,k in enumerate(('basalt_col','rock_beds')): p=np.array([(-3,-3,0),(3,-3,0),(3,3,0),(-3,3,0),(0,0,-1)],float)+(j*8,0,0); obj(f'Surf__{k}',p,[[0,1,2],[0,2,3],[1,0,4],[0,3,4],[3,2,4],[2,1,4]],[(0,0),(1,0),(1,1),(0,1),(.5,.5)],None,mat(k))
print(round(write('Below_SurfacesE1',True),2),'MB'); print(len(res),'shapes',sum(v['tris'] for v in res.values()),'triangles',sorted({v['surface'] for v in res.values()}))
