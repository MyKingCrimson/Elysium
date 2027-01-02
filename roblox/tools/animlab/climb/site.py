"""python3 site.py NAME X Z R -> climb/NAME.lua: pieces near a spot as planes (nx,ny,nz,d | inside: n.p<=d), box, name, never"""
import sys,pickle,numpy as np,re
from scipy.spatial import ConvexHull
W,paths=pickle.load(open('/tmp/w/world.pkl','rb'));B=dict(np.load('/tmp/w/boxes.npz'))
def planes(v):
    try: q=ConvexHull(v.astype(float),qhull_options='QJ' if len(v)>400 else 'Qt').equations
    except Exception: return None
    q=np.unique(np.round(q,3),axis=0);return np.column_stack([q[:,:3],-q[:,3]])
YLO,YHI=-900,1e9
def dump(name,x,z,r):
    m=np.where((B['hi'][:,0]>x-r)&(B['lo'][:,0]<x+r)&(B['hi'][:,2]>z-r)&(B['lo'][:,2]<z+r)&(B['hi'][:,1]>YLO)&(B['lo'][:,1]<YHI))[0]
    out=['return {'];n=0
    for i in m:
        q=planes(W[i][3])
        if q is None: continue
        nm=paths[W[i][1]].split('.')[-1];nv=bool(re.match(r'(CityShellBarrier|Stop)',nm));n+=1
        b=[*B['lo'][i],*B['hi'][i]]
        out.append('{n="%s",never=%s,see=%s,b={%s},p={%s}},'%(nm,str(nv).lower(),str(bool(W[i][2]<.9)).lower(),','.join('%.2f'%t for t in b),','.join('%.3f'%t for t in q.ravel())))
    out.append('}');open('/tmp/w/climb/%s.lua'%name,'w').write('\n'.join(out));return n
if __name__=='__main__': print(dump(sys.argv[1],*map(float,sys.argv[2:5])))
