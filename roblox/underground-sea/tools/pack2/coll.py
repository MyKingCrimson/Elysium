import sys; sys.argv=['x','none']
from pack import *
T={}
for f in ('res_files_0','res_files_1'): T.update(json.load(open(f'/tmp/pk/{f}.json')))
P=json.load(open('/tmp/pk/res_props.json')); props_={v['piece'] for v in P.values()}
use={p['piece'] for d in PLC.values() for p in d['pieces'] if not p.get('real')}
for k in sorted(use&HAVE):
    if k in props_: print('PROP NAME',k)
    a={n:(v['tris'],v['size']) for n,v in T.items() if v['piece']==k}
    b={nm.replace('palette2','palette'):(len(F),[round(float(x),3) for x in np.ptp(vs,axis=0)[[0,2,1]]]) for nm,g,vs,F,uv,ns in split(k,load(f'{M}pieces/{k}.glb'))}
    ok=set(a)==set(b) and all(a[n][0]==b[n][0] and max(abs(x-y) for x,y in zip(a[n][1],b[n][1]))<.01 for n in a)
    ok or print('DIFFERS',k,a,b)
