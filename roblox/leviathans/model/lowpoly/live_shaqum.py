"""runs LeviathanLivingShaqum itself: run(times, events, ...) -> for every time (t, mode, [matrices per track]); skin(frame) -> points and faces of all pieces in lengths, x ahead (south in the game: -Z), y left, z up.
python3 live_shaqum.py OUT.png "[times]" "lua events" [eye aim lens] : quick grey stills for the working table"""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import json,subprocess,tempfile,numpy as np; from pathlib import Path; from scipy.spatial.transform import Rotation as Ro
R=Path('/home/user/Elysium/roblox/leviathans'); J=json.load(open('/tmp/g/out2/shaqum/bones.json')); H={b['n']:np.array(b['h'],float) for b in J['bones']}; PAR={b['n']:b['p'] for b in J['bones']}; TR=J['tracks']; A=np.array([[0,-1,0],[0,0,1],[-1,0,0.]])
strip=lambda s:s.replace('--!strict','').replace('export type','type')
def lua(body):
    mods='local L0=(function()\n'+strip((R/'LeviathanLiving.lua').read_text())+'\nend)()\nlocal Living=(function()\nlocal require=function() return L0 end\n'+strip((R/'LeviathanLivingShaqum.lua').read_text())+'\nend)()\nlocal Rig=(function()\n'+strip((R/'LeviathanRigShaqum.lua').read_text())+'\nend)()\n'
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(mods+body)
    r=subprocess.run(['/tmp/luau/luau',f.name],capture_output=True,text=True)
    if r.returncode or 'rror' in r.stderr: raise SystemExit((r.stdout[-500:]+r.stderr)[-3000:])
    return r.stdout
def run(times,events='',place='return 0,0,0',look='return vector.create(0,0,-1100)',seed=3,fps=60):
    out=lua(f'''
local a=Living.new(Rig,{seed}) local want={{{','.join('%g'%t for t in times)}}} local nxt=1
local function place(t) {place} end local function look(t) {look} end
for f=0,{int((max(times)+.1)*fps)} do local t=f/{fps} {events}
 local x,z,y=place(t) local s=a:step(t,x,z,y,0,look(t))
 if nxt<=#want and t>=want[nxt]-1e-6 then nxt+=1 local line={{}} if not s.hidden then for k=1,5 do local o={{}} a:pose(o,k) for i,v in o do o[i]=string.format("%.5g",v) end table.insert(line,table.concat(o," ")) end end print("P\\t"..t.."\\t"..s.x.."\\t"..s.z.."\\t"..a.mode.."\\t"..table.concat(line,"|")) end end''')
    res=[]
    for l in out.splitlines():
        if not l.startswith('P'): print(l); continue
        _,t,x,z,mode,rest=l.split('\t'); res.append((float(t),mode,[mats(np.array(q.split(),float).reshape(-1,7),TR[min(k,1)],float(x),float(z)) for k,q in enumerate(rest.split('|'))] if rest else []))
    return res
def mats(v,names,x,z):
    W={}; D={}
    for n,q in zip(names,v):
        M=np.eye(4); M[:3,:3]=A.T@Ro.from_quat(q[:4]).as_matrix()@A; o=A.T@q[4:]; p=PAR[n]
        if p in W: M[:3,3]=H[n]-H[p]+o; M=W[p]@M
        else: M[:3,3]=H[n]+o+A.T@np.array([x,0,z])
        W[n]=M; I=np.eye(4); I[:3,3]=-H[n]; D[n]=M@I
    return D
Z={p:dict(np.load(f'/tmp/g/out2/shaqum/{p}.npz')) for p in ('Head','Front','Middle')}
def skin(tr):
    import pose; out=[]
    for k,D in enumerate(tr):
        for p in (('Head','Front') if k==0 else ('Middle',)): P,N=pose.bend(Z[p],D); out.append((p,k,P/30,N,Z[p]['F']))
    return out
def joint(D,n): return (D[n]@np.r_[H[n],1])[:3]/30
def quick(frames,path,eye,aim,lens,size=(640,400),cols=3,ship=(36.7,0)):
    import numba as nb; from PIL import Image,ImageDraw
    f=np.array(aim,float)-eye; f/=np.linalg.norm(f); r=np.cross(f,(0,0,1)); r/=np.linalg.norm(r); u=np.cross(r,f); w,h=size; k=w/2/np.tan(np.radians(lens)/2); im=[]
    for t,mode,tr in frames:
        z=np.full((h,w),1e9); c=np.tile(np.array([[.62,.66,.70]]),(h*w,1)).reshape(h,w,3)
        def put(P,N,F,tint):
            q=P-np.array(eye); d=q@f; S=np.stack([w/2+k*(q@r)/np.maximum(d,.1),h/2-k*(q@u)/np.maximum(d,.1)],1); l=.35+.45*np.clip(N@np.array([.3,-.5,.8]),0,1)+.2*np.clip(N@(-f),0,1); draw(S,d,F,l,np.array(tint),z,c)
        s=150.; g=np.array([[-s,-s,0],[s,-s,0],[s,s,0],[-s,s,0.]]); n=40; gx,gy=np.meshgrid(np.linspace(-90,190,n),np.linspace(-140,140,n)); G=np.stack([gx.ravel(),gy.ravel(),0*gx.ravel()],1); i=np.arange(n*n).reshape(n,n); GF=np.concatenate([np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:]],-1).reshape(-1,3),np.stack([i[:-1,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,3)]); put(G,np.tile([0,0,1.],(len(G),1)),GF,(.25,.36,.42))
        b=np.array([[-1.6,-.4,0],[1.6,-.4,0],[1.6,.4,0],[-1.6,.4,0],[0,0,4.]])+[ship[0],ship[1],.3]; put(b,np.tile([0,0,1.],(5,1)),np.array([[0,1,4],[1,2,4],[2,3,4],[3,0,4]]),(.9,.35,.1))
        for p,_,P,N,F in skin(tr): put(P,N,F,(.62,.60,.66) if p!='Head' else (.45,.42,.46))
        I=Image.fromarray((np.clip(c,0,1)*255).astype('u1')); ImageDraw.Draw(I).text((6,4),f'{t:g} {mode}',fill=(255,255,0)); im.append(I)
    S=Image.new('RGB',(w*cols,h*-(-len(im)//cols))); [S.paste(a,(i%cols*w,i//cols*h)) for i,a in enumerate(im)]; S.save(path)
import numba as nb
@nb.njit(cache=True)
def draw(S,d,F,l,tint,z,c):
    h,w=z.shape
    for a,b,e in F:
        if min(d[a],d[b],d[e])<.5: continue
        x0,y0=S[a]; x1,y1=S[b]; x2,y2=S[e]; D=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if abs(D)<1e-9: continue
        for y in range(max(int(min(y0,y1,y2)),0),min(int(max(y0,y1,y2))+2,h)):
            for x in range(max(int(min(x0,x1,x2)),0),min(int(max(x0,x1,x2))+2,w)):
                v=((x-x0)*(y2-y0)-(x2-x0)*(y-y0))/D; q=((x1-x0)*(y-y0)-(x-x0)*(y1-y0))/D; o=1-v-q
                if min(o,v,q)<-1e-6: continue
                k=1/(o/d[a]+v/d[b]+q/d[e])
                if k<z[y,x]: z[y,x]=k; s=o*l[a]+v*l[b]+q*l[e]; m=min(k/420,1.)**1.2; c[y,x,0]=tint[0]*s*(1-m)+.62*m; c[y,x,1]=tint[1]*s*(1-m)+.66*m; c[y,x,2]=tint[2]*s*(1-m)+.70*m
if __name__=='__main__':
    a=sys.argv; cam=eval(a[4]) if len(a)>4 else ((62,-78,9),(8,0,17),48); quick(run(eval(a[2]),a[3]),a[1],*cam)
