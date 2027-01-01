"""python3 rig_labbu.py   LeviathanRigLabbu.lua from the approved skeleton (out/labbu/bones.json), with the tips of the sixteen mouth legs and the eight stones measured on the skin. Nothing is uploaded again."""
import json,numpy as np; B=json.load(open('/tmp/g/out/labbu/bones.json'))['bones']; o=[]; left=list(B)
while left: b=next(b for b in left if b['p']=='Root' or any(q['n']==b['p'] for q in o)); o.append(b); left.remove(b)
ix={b['n']:i+1 for i,b in enumerate(o)}; H={b['n']:np.array(b['h'],float) for b in o}; r=lambda h:'{ %g, %g, %g }'%(round(-h[1],2)+0.,round(h[2],2)+0.,round(-h[0],2)+0.); tips=[]; skin={}
for f in ('MouthLegs','StonesA','StonesB'):
    z=np.load(f'/tmp/g/out/labbu/{f}.npz')
    for k,n in enumerate(z['bones']): P=z['P'][((z['j']==k)*z['w']).sum(1)>.6]; skin[str(n)]=P
for n in [f'Leg{i}C' for i in range(1,17)]+[f'Stone{i}' for i in range(1,9)]:
    P=skin[n]; d=np.linalg.norm(P-H[n],axis=1); tips.append(P[d>=np.quantile(d,.97)].mean(0)); print(n,len(P),(H[n]/30).round(1),(tips[-1]/30).round(1),round(float(d.max()/30),1))
open('/home/user/Elysium/roblox/leviathans/LeviathanRigLabbu.lua','w').write('--!strict\n-- Purpose: Labbu\'s joints at rest, written by model/lowpoly/rig_labbu.py (do not edit). Read by LeviathanLivingLabbu.\n-- rest: right, up, back in studs; tips: the ends of the sixteen legs of the mouth, then of the eight stones.\nreturn {\n\tnames = { '+', '.join(f'"{b["n"]}"' for b in o)+' },\n\tparent = { '+', '.join(str(ix.get(b['p'],0)) for b in o)+' },\n\trest = { '+', '.join(r(b['h']) for b in o)+' },\n\ttips = { '+', '.join(r(t) for t in tips)+' },\n}\n'); print(len(o))
