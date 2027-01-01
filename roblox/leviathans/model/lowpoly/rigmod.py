"""python3 rigmod.py   out2/lotan/bones.json -> LeviathanRigLotan.lua, parents before children"""
import json
J=json.load(open('/tmp/g/out2/lotan/bones.json')); B={b['n']:b for b in J['bones']}; o=[b['n'] for b in J['bones'] if b['n'][0]=='S' and b['n'][1].isdigit()]
while len(o)<len(B): o+=[n for n in B if n not in o and B[n]['p'] in o]
J['bones']=[B[n] for n in o]; json.dump(J,open('/tmp/g/out2/lotan/bones.json','w')); ix={a:i+1 for i,a in enumerate(o)}; r=lambda h:'{ %g, %g, %g }'%(round(-h[1],2)+0.,round(h[2],2)+0.,round(-h[0],2)+0.)
assert all(ix.get(b['p'],0)<ix[b['n']] for b in J['bones'])
open('/home/user/Elysium/roblox/leviathans/LeviathanRigLotan.lua','w').write('--!strict\n-- Purpose: Lotan\'s joints at rest, written by model/lowpoly/rigmod.py (do not edit). Read by LeviathanLiving.\n-- rest: right, up, back in studs. spine: studs from the head backwards, the first joints of the list.\nreturn {\n\tnames = { '+', '.join(f'"{a}"' for a in o)+' },\n\tparent = { '+', '.join(str(ix.get(B[n]['p'],0)) for n in o)+' },\n\trest = { '+', '.join(r(B[n]['h']) for n in o)+' },\n\tspine = { '+', '.join('%g'%s for s in J['spine'])+' },\n\tarms = { '+', '.join('%g'%s for s in J['arms_at'])+' },\n}\n')
