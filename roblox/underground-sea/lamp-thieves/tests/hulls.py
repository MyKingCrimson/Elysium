"""How the ships were measured for LampThiefRoad.Lines (needs Blender's bpy and the hull meshes of the sailing branch; paths as used then)."""
# --- a.py
import bpy,json,re,numpy as np
from PIL import Image,ImageDraw
src=open('/tmp/ref/ShipConfig.lua').read()
blk=src[src.index('ShipConfig.Lamps = {'):]; blk=blk[:blk.index('\n}')]
L={m[0]:tuple(map(float,m[1].split(','))) for m in re.findall(r'(\w+) = \{ stern = v\(([^)]*)\)',blk)}
P={m[0]:tuple(map(float,m[1].split(','))) for m in re.findall(r'(\w+) = \{ stern = v\([^)]*\), prow = v\(([^)]*)\)',blk)}
import os
F=dict(Skiff='skiff',Coaster='coaster',BellTender='bellboat',StormCutter='cutter',Lifter='lifter',Cog='cog',Longship='longship',WhiteOak='whiteoak',Ironside='ironside',Jaeger='jaeger',Bulwark='bulwark',Drakewing='drakewing')
import sys
W=Image.new('RGB',(2000,1500),'white'); d=ImageDraw.Draw(W)
S={}
for n,(h,f) in enumerate(F.items()):
    p=None
    for c in ('class-1-and-2','class-3','class-4','class-5'):
        q=f'/mnt/project-files/ships/fleet/{c}/models/{f}.glb'
        if os.path.exists(q): p=q
    p=p or f'/mnt/project-files/ships/fleet/{f}.glb'
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=p)
    E=[]; names=[]
    for o in bpy.data.objects:
        if o.type!='MESH': continue
        names.append(o.name)
        if re.search('sail|shot|rope',o.name,re.I): continue
        v=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get('co',v); v=v.reshape(-1,3); M=np.array(o.matrix_world); v=v@M[:3,:3].T+M[:3,3]
        v=np.c_[v[:,0],v[:,2],-v[:,1]]
        e=np.empty(len(o.data.edges)*2,int); o.data.edges.foreach_get('vertices',e); E.append(v[e.reshape(-1,2)])
    E=np.concatenate(E); lx,ly,lz=L[h]; np.save(f'/tmp/h/{h}.npy',E.astype('f'))
    print(h,p[-30:],[round(float(x),1) for x in E.reshape(-1,3).min(0)],[round(float(x),1) for x in E.reshape(-1,3).max(0)],L[h],names[:12],flush=True)
    k=(np.abs(E[:,:,0]-lx)<2.5).all(1)&(E[:,:,2]>lz-40).all(1)&(E[:,:,1]>ly-50).all(1)
    ox,oy=(n%4)*500,(n//4)*500; s=8
    for a,b in E[k]:
        d.line([(ox+330+(a[2]-lz)*s,oy+100-(a[1]-ly)*s),(ox+330+(b[2]-lz)*s,oy+100-(b[1]-ly)*s)],fill=(120,120,120))
    d.ellipse([ox+324,oy+94,ox+336,oy+106],outline='red',width=3); d.line([(ox,oy+100+ly*s),(ox+500,oy+100+ly*s)],fill='blue'); d.text((ox+8,oy+8),h,fill='black'); d.rectangle([ox,oy,ox+500,oy+500],outline='black')
W.save('/tmp/h/a.png')

# --- b.py
import numpy as np
L=dict(StormCutter=(0,13.2,39.2),Lifter=(16.2,16.7,35.1),Cog=(3,34.8,46.2),Longship=(0,20.3,51.6),WhiteOak=(-8.3,33,67.6),Ironside=(-9.6,35.9,78.7),Jaeger=(0,41.1,104),Coaster=(2.6,8.9,20),BellTender=(7.8,9.3,18.9))
t=np.linspace(0,1,40)[:,None,None]
for h,(lx,ly,lz) in L.items():
    E=np.load(f'/tmp/h/{h}.npy'); E=E[(E[:,:,2]>lz-40).any(1)]
    p=(E[:,0]*(1-t)+E[:,1]*t).reshape(-1,3); p=p[(np.abs(p[:,0]-lx)<3)&(p[:,2]>lz-40)]
    out=[]
    for y in np.arange(-4,ly+8,2.5):
        q=p[np.abs(p[:,1]-y)<1.25]; out.append(f'{y:.0f}:{q[:,2].max():.0f}' if len(q) else f'{y:.0f}:-')
    print(h,(lx,ly,lz),' '.join(out))

# --- r.py
import numpy as np
P={}
for l in open('/tmp/h/road.txt'):
    w=l.split()
    if w[0]=='road': P.setdefault(w[1],[]).append([float(x) for x in w[2:]])
t=np.linspace(0,1,40)[:,None,None]
for h,r in P.items():
    r=np.array(r); E=np.load(f'/tmp/h/{h}.npy'); E=E[(E[:,:,2]>20).any(1)]; p=(E[:,0]*(1-t)+E[:,1]*t).reshape(-1,3)  # x,y,z
    for a,b,c in r[::4]:
        d=np.linalg.norm(p-[b,c,a],axis=1).min(); q=p[(abs(p[:,0]-b)<2.5)&(abs(p[:,1]-c)<2)]
        print(h,f'aft {a:.1f} star {b:.1f} up {c:.1f} nearest wood {d:.1f} aftmost there',round(float(q[:,2].max()),1) if len(q) else '-') if c>-9 else 0

