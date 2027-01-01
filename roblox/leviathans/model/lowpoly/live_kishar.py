"""runs LeviathanLivingKishar itself: run(times, events, ...) -> for every time (t, mode, matrices, extra); skin(D) -> points and faces of all pieces in lengths, x ahead (south in the game: -Z), y left, z up.
python3 live_kishar.py OUT.png "[times]" "lua events" [eye aim lens] : quick grey stills for the working table"""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import json,subprocess,tempfile,numpy as np; from pathlib import Path
import live_shaqum as Q
R=Q.R; J=json.load(open('/tmp/g/out/kishar/bones.json')); H={b['n']:np.array(b['h'],float) for b in J['bones']}; PAR={b['n']:b['p'] for b in J['bones']}; Q.H,Q.PAR=H,PAR
import re; NAMES=re.findall(r'"(\w+)"',(R/'LeviathanRigKishar.lua').read_text().split('names')[1].split('}')[0])
def lua(body):
    s=Q.strip; mods='local L0=(function()\n'+s((R/'LeviathanLiving.lua').read_text())+'\nend)()\nlocal Living=(function()\nlocal require=function() return L0 end\n'+s((R/'LeviathanLivingKishar.lua').read_text())+'\nend)()\nlocal Rig=(function()\n'+s((R/'LeviathanRigKishar.lua').read_text())+'\nend)()\n'
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(mods+body)
    r=subprocess.run(['/tmp/luau/luau',f.name],capture_output=True,text=True)
    if r.returncode or 'rror' in r.stderr: raise SystemExit((r.stdout[-500:]+r.stderr)[-3000:])
    return r.stdout
def run(times,events='',place='return 0,0,0',look='return vector.create(0,0,-1800)',seed=3,fps=60,each=''):
    out=lua(f'''
local a=Living.new(Rig,{seed}) local want={{{','.join('%g'%t for t in times)}}} local nxt=1
local function place(t) {place} end local function look(t) {look} end
for f=0,{int((max(times)+.1)*fps)} do local t=f/{fps} {events}
 local x,z,y=place(t) local s=a:step(t,x,z,y,0,look(t)) {each}
 if nxt<=#want and t>=want[nxt]-1e-6 then nxt+=1 local o={{}} if not s.hidden then a:pose(o) for i,v in o do o[i]=string.format("%.5g",v) end end print("P\\t"..t.."\\t"..s.x.."\\t"..s.z.."\\t"..a.mode.."\\t"..table.concat(o," ")) end end''')
    res=[]
    for l in out.splitlines():
        if not l.startswith('P\t'): print(l); continue
        _,t,x,z,mode,rest=l.split('\t'); res.append((float(t),mode,Q.mats(np.array(rest.split(),float).reshape(-1,7),NAMES,float(x),float(z)) if rest else None))
    return res
Z={p['n'] if isinstance(p,dict) else p:None for p in []}
Z={f.stem:dict(np.load(f)) for f in Path('/tmp/g/out/kishar').glob('*.npz')}
def skin(D):
    import pose; out=[]
    if D is None: return out
    for p,z in Z.items(): P,N=pose.bend(z,D); out.append((p,0,P/30,N,z['F']))
    return out
joint=Q.joint
if __name__=='__main__':
    Q.skin=skin; a=sys.argv; cam=eval(a[4]) if len(a)>4 else ((110,-95,40),(10,0,12),55); Q.quick(run(eval(a[2]),a[3]),a[1],*cam,ship=(60,0))
