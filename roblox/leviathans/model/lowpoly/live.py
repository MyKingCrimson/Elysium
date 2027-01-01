"""runs LeviathanLiving itself: run(script of events, times) -> for every time {bone: matrix (drawing units world, as pose.bend wants)}, plus numbers"""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import json,subprocess,tempfile,numpy as np; from pathlib import Path
R=Path('/home/user/Elysium/roblox/leviathans'); J=json.load(open('/tmp/g/out2/lotan/bones.json')); H={b['n']:np.array(b['h'],float) for b in J['bones']}; PAR={b['n']:b['p'] for b in J['bones']}; NAMES=[b['n'] for b in J['bones']]
strip=lambda s:s.replace('--!strict','')
MODS='local Living=(function()\n'+strip((R/'LeviathanLiving.lua').read_text()).replace('export type','type')+'\nend)()\n'
def lua(body):
    rig='local Rig=(function()\n'+strip((R/'LeviathanRigLotan.lua').read_text())+'\nend)()\n'
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write('local Living=(function()\n'+strip((R/'LeviathanLiving.lua').read_text()).replace('export type','type')+'\nend)()\n'+rig+body)
    r=subprocess.run(['/tmp/luau/luau',f.name],capture_output=True,text=True)
    if r.returncode or 'rror' in r.stderr: raise SystemExit((r.stdout[-500:]+r.stderr)[-3000:])
    return r.stdout
def run(times,events='',until=None,place='return 0,0,0',look='return vector.create(330,0,-950)',seed=3,fps=60):
    """events: lua lines using a (animal), t; place(t) -> x,z,yaw"""
    out=lua(f'''
local a=Living.new(Rig,{seed}) local want={{{','.join('%g'%t for t in times)}}} local nxt=1
local function place(t) {place} end local function look(t) {look} end
for f=0,{int((until or max(times)+.1)*fps)} do local t=f/{fps} {events}
 local x,z,y=place(t) local s=a:step(t,x,z,y,0,look(t))
 if nxt<=#want and t>=want[nxt]-1e-6 then nxt+=1 local o={{}} a:pose(o) for i,v in o do o[i]=string.format("%.5g",v) end print("P",t,s.x,s.z,a.mode,table.concat(o," ")) end end''')
    res=[]
    for l in out.splitlines():
        if not l.startswith('P'): print(l); continue
        _,t,x,z,mode,rest=l.split('\t') if '\t' in l else l.split(' ',5); v=np.array(rest.split(),float).reshape(-1,7); res.append((float(t),mode,mats(v,float(x),float(z))))
    return res
A=np.array([[0,-1,0],[0,0,1],[-1,0,0.]])
def mats(v,x,z):
    from scipy.spatial.transform import Rotation as Ro
    W={}; D={}
    for n,q in zip(NAMES,v):
        M=np.eye(4); M[:3,:3]=A.T@Ro.from_quat(q[:4]).as_matrix()@A; o=A.T@q[4:]; p=PAR[n]
        if p in W: M[:3,3]=H[n]-H[p]+o; M=W[p]@M
        else: M[:3,3]=H[n]+o+A.T@np.array([x,0,z])
        W[n]=M; I=np.eye(4); I[:3,3]=-H[n]; D[n]=M@I
    return D
def joint(D,n): return (D[n]@np.r_[H[n],1])[:3]/30
