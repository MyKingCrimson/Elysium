"""packs one dump for the drawing: scene.py <spot> <version>"""
import json,sys,numpy as np
spot,v=sys.argv[1:]
d=json.load(open(f'/tmp/q/p_{spot}_{v}.json')); M={}
M.update(json.load(open('/tmp/q/r1.json')) if v!='new' else json.load(open('/tmp/q/r3.json')))
r1=json.load(open('/tmp/q/r1.json')) ; M.update(json.load(open('/tmp/q/old.json')))
used={}; out={'mesh':{},'inst':{}}
for p in d['parts']: used.setdefault(p[0],[]).append(p[1:])
miss=[k for k in used if k not in M]; print(spot,v,'missing',miss)
for k,l in used.items():
    if k in miss: continue
    a=np.array(M[k]['v']).reshape(-1,3); lo,hi=a.min(0),a.max(0); c,s=(lo+hi)/2,np.maximum(hi-lo,1e-3)
    out['mesh'][k]=dict(v=((a-c)/s).round(4).ravel().tolist(),n=np.round(M[k]['n'],3).tolist(),c=np.round(M[k]['c'],3).tolist())
    out['inst'][k]=[x for p in l for x in p]
out['ground']=d['ground']; out['trees']=json.load(open('/tmp/q/trees.json'))[spot]
json.dump(out,open(f'/tmp/q/s_{spot}_{v}.json','w'))
