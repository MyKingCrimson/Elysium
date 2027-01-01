import sys; sys.path.insert(0,__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','smooth'))
from rbx import Place, PARTS
import numpy as np, collections, pickle
p=Place(sys.argv[1])
ws=int(p.refs['Workspace'][0])
inws={}
def under(r):
    s=[]
    while r not in inws:
        if r==ws: inws[r]=True;break
        s.append(r); q=p.parent.get(r,-1)
        if q==-1: 
            for k in s: inws[k]=False
            return False
        r=q
    v=inws[r]
    for k in s: inws[k]=v
    return v
out={k:[] for k in 'ref cls col anch tr size R P shape mat grp pcd isz mesh q'.split()}
pcds={}; plist=[]
for c in PARTS:
    if c not in p.refs or not len(p.refs[c]): continue
    refs=p.refs[c]; m=np.array([under(int(r)) for r in refs]); print(c,m.sum())
    if not m.any(): continue
    n=len(refs); R,P=p.arr(c,'CFrame')
    out['ref'].append(refs[m]); out['cls'].append(np.array([c]*m.sum()))
    out['col'].append(p.arr(c,'CanCollide')[m]); out['anch'].append(p.arr(c,'Anchored')[m]); out['tr'].append(p.arr(c,'Transparency')[m])
    s=p.arr(c,'size'); out['size'].append(s[m]); out['R'].append(R[m]); out['P'].append(P[m])
    sh=p.arr(c,'shape'); out['shape'].append((sh if sh is not None else np.full(n,1))[m])
    out['mat'].append(p.arr(c,'Material')[m])
    g=p.arr(c,'CollisionGroup'); out['grp'].append(np.array(g if g is not None else ['Default']*n)[m])
    a=p.arr(c,'PhysicalConfigData'); iz=p.arr(c,'InitialSize')
    ids=[]
    for i in np.nonzero(m)[0]:
        b=a[i] if a else b''
        if b not in pcds: pcds[b]=len(plist); plist.append(b)
        ids.append(pcds[b])
    out['pcd'].append(np.array(ids)); out['isz'].append((iz if iz is not None else s)[m])
d={k:np.concatenate(v) for k,v in out.items() if v}
d['name']=p.name; d['parent']=p.parent; d['plist']=plist; d['ws']=ws
pickle.dump(d,open('scene.pkl','wb'),protocol=4)
print(len(d['ref']), 'colliding',d['col'].sum(), collections.Counter(d['cls']), collections.Counter(zip(d['cls'][d['col']],d['shape'][d['col']])), collections.Counter(d['grp'][d['col']]))
print('ext',d['P'].min(0),d['P'].max(0))
print('mesh scale ne', (np.abs(d['isz']-d['size']).max(1)>.01)[d['cls']=='MeshPart'].sum())
sg=p.arr('Terrain','SmoothGrid')[0]; print('smoothgrid',type(sg),len(sg)); pg=p.arr('Terrain','PhysicsGrid'); print(len(pg[0]) if pg else None)
open('smooth.bin','wb').write(sg if isinstance(sg,bytes) else sg.encode('latin1','replace'))
print(p.arr('Workspace','FallenPartsDestroyHeight'),p.arr('Workspace','CollisionGroupData')[0][:400])
loc=[r for r,n in p.name.items() if n=='Locations']
for l in loc:
    for k in p.kids.get(l,[]):
        pass
