"""runs LeviathanLivingLabbu itself, as live_kishar.py does: run(times, events, ...), skin(D), joint(D, name).
python3 live_labbu.py OUT.png "[times]" "lua events" [eye aim lens] : quick grey stills for the working table"""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import json,re,numpy as np; from pathlib import Path
import live_kishar as K
Q,R=K.Q,K.R; J=json.load(open('/tmp/g/out/labbu/bones.json')); H={b['n']:np.array(b['h'],float) for b in J['bones']}; PAR={b['n']:b['p'] for b in J['bones']}; Q.H,Q.PAR=K.H,K.PAR=H,PAR
K.NAMES=NAMES=re.findall(r'"(\w+)"',(R/'LeviathanRigLabbu.lua').read_text().split('names')[1].split('}')[0])
_lua=K.lua
class Text(str): pass
def lua(body):
    import subprocess,tempfile; s=Q.strip; f_=lambda n:s((R/n).read_text())
    mods='local L0=(function()\n'+f_('LeviathanLiving.lua')+'\nend)()\nlocal Living=(function()\nlocal require=function() return L0 end\n'+f_('LeviathanLivingLabbu.lua')+'\nend)()\nlocal Rig=(function()\n'+f_('LeviathanRigLabbu.lua')+'\nend)()\n'
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(mods+body)
    r=subprocess.run(['/tmp/luau/luau',f.name],capture_output=True,text=True)
    if r.returncode or 'rror' in r.stderr: raise SystemExit((r.stdout[-500:]+r.stderr)[-3000:])
    return r.stdout
K.lua=lua
def run(times,events='',place='return 0,0,0',look='return vector.create(0,0,-1450)',**k): return K.run(times,events,place,look,**k)
Z={f.stem:dict(np.load(f)) for f in Path('/tmp/g/out/labbu').glob('*.npz')}; K.Z=Z; skin=K.skin; joint=Q.joint
if __name__=='__main__':
    Q.skin=skin; a=sys.argv; cam=eval(a[4]) if len(a)>4 else ((105,-85,32),(18,0,12),58); Q.quick(run(eval(a[2]),a[3]),a[1],*cam,ship=(48.3,0))
