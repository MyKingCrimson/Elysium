"""film.py KIND SCENE.luau OUT.json [seed] : runs the movement and writes mesh + frames"""
import sys,pathlib,subprocess,json,base64,numpy as np
C=pathlib.Path('/tmp/cb/roblox');H=pathlib.Path('/home/user/Elysium/roblox/hunting');S=pathlib.Path('/tmp/beasts/new')
k,scene,out=sys.argv[1:4];seed=sys.argv[4] if len(sys.argv)>4 else '3'
rig=S/f'{k}Rig.lua'
s=(C/'tools/animlab/shim.luau').read_text()
for n,p in {'MotionMath':C/'src/shared/MotionMath.lua','BoneRig':C/'src/shared/BoneRig.lua','BeastMotion':H/'shared/BeastMotion.lua','BirdMotion':H/'shared/BirdMotion.lua',k+'Rig':rig}.items():
    if p.exists(): s+=f'\nMODS["{n}"]=function(script)\n{p.read_text()}\nend\n'
s+='\nif not game then game={GetService=function() return {WaitForChild=function(_,n) return {__mod=n} end} end} end\n'
s+=f'KIND="{k}" SEED={seed}\n{pathlib.Path(scene).read_text()}\n'+pathlib.Path('/tmp/live3d/drive.luau').read_text()
f=out+'.luau';open(f,'w').write(s);o=subprocess.run(['/tmp/luau-bin',f],capture_output=True,text=True)
if o.returncode: print((o.stderr or o.stdout)[:1500]);sys.exit(1)
L=o.stdout.splitlines();[print(l) for l in L if l[:2]=='# '];d=json.loads(L[-1])
l=np.load(S/f'out/{k.lower()}_look.npz');V,F,W,N,UV,HD=(l[q] for q in('V','F','W','N','UV','heads'));NM=list(map(str,l['bones']))
g=lambda a:np.stack([-a[...,1],a[...,2],-a[...,0]],-1)
idx=F.ravel();w=W[idx];o4=np.argsort(-w,1)[:,:4];w4=np.take_along_axis(w,o4,1);w4/=w4.sum(1,keepdims=True);order=[d['names'].index(n) for n in NM]
b=lambda a,t:base64.b64encode(np.ascontiguousarray(a).astype(t).tobytes()).decode()
fr=np.array(d['frames']);root=fr[:,:3];M=fr[:,3:].reshape(len(fr),len(d['names']),12)[:,order]
json.dump(dict(digs=[list(map(float,l.split()[1:])) for l in L if l.startswith('#dig')],pos=b(g(V[idx]),'<f4'),nor=b(g(N.reshape(-1,3)),'<f4'),uv=b(UV.reshape(-1,2),'<f4'),bi=b(o4,'<u2'),bw=b(w4,'<f4'),heads=b(g(HD),'<f4'),nb=len(NM),nf=len(fr),root=root.round(4).tolist(),frames=b(M,'<f4'),tex=str(S/f'out/Hunt_{k}_Color.png')),open(out,'w'))
print('#',k,len(fr),'frames')
