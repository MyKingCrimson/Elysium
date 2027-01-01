"""her movement at a blessing, from the film (src/bones.js) to rotations per joint -> GoddessPose.lua. python3 pose.py dumps out.lua"""
import json,sys,glob,numpy as np
from scipy.spatial.transform import Rotation as R,Slerp
src=sys.argv[1];meta=np.load('/tmp/L/game/goddess.npz',allow_pickle=True);b=meta['bones'];par=meta['parent']
F=sorted(glob.glob(src+'/blessing_*.json'),key=lambda f:float(f.split('_')[-1][:-5]));T=np.array([float(f.split('_')[-1][:-5]) for f in F])
rot=np.zeros((len(F),190,3,3));move=0;scale=0;obj=[]
for k,f in enumerate(F):
    g=[x for x in json.load(open(f)) if 'thalasys' in x['name']]
    if not g: rot[k]=np.nan;obj.append(None);continue
    g=g[0];D=np.array(g['D']).reshape(-1,4,4).transpose(0,2,1);obj.append(np.array(g['obj']).reshape(4,4).T)
    for i in range(190):
        p=par[i];L=(np.linalg.inv(D[p]) if p>=0 else np.eye(4))@D[i];s=np.cbrt(np.linalg.det(L[:3,:3]));scale=max(scale,abs(s-1));rot[k,i]=L[:3,:3]
        want=L[:3,:3]@b[i]+L[:3,3];move=max(move,np.linalg.norm(want-b[i]))
print('frames',len(F),T[0],T[-1],'seen',[t for t,o in zip(T,obj) if o is not None][:1],'joint slip',move,'scale',scale)
for k in (0,20,40,56):
    if k<len(obj) and obj[k] is not None: print(T[k],np.round(obj[k],2).tolist())
rv=R.from_matrix(rot.reshape(-1,3,3)).as_rotvec().reshape(len(F),190,3)
print('angle max',np.degrees(np.linalg.norm(rv,axis=2)).max(),'range',np.degrees((rv.max(0)-rv.min(0)).max()))
# keys every STEP seconds, a rotation per joint as its mean + small steps of one byte
STEP=.5;K=np.arange(0,14.01,STEP);ki=[int(np.argmin(abs(T-k))) for k in K];mean=(rv.max(0)+rv.min(0))/2;half=np.abs(rv-mean).max(0).max(1)+1e-6
q=np.round((rv[ki]-mean)/half[None,:,None]*127).astype(int)
def cat(P,u):
    i=np.clip(np.floor(u/STEP).astype(int),0,len(K)-2);f=(u/STEP-i)[:,None,None];a,b_,c,d=P[np.maximum(i-1,0)],P[i],P[i+1],P[np.minimum(i+2,len(K)-1)]
    return .5*(2*b_+(c-a)*f+(2*a-5*b_+4*c-d)*f**2+(3*b_-a-3*c+d)*f**3)
P=np.array([[*o[:3,3]] for o in obj]);dec=mean+cat(q/127*half[None,:,None],T)
def world(rvs):
    D=np.zeros((190,4,4))
    for i in range(190):
        L=np.eye(4);L[:3,:3]=R.from_rotvec(rvs[i]).as_matrix();L[:3,3]=b[i]-L[:3,:3]@b[i];D[i]=(D[par[i]] if par[i]>=0 else np.eye(4))@L
    return np.einsum('nij,nj->ni',D,np.c_[b,np.ones(190)])[:,:3]
err=[];
for k in range(len(F)):err.append(np.linalg.norm(world(dec[k])-world(rv[k]),axis=1).max())
pos=cat(P[ki][:,None,:],T)[:,0]
print('joint error, body studs: max',max(err),'position error, picture studs',np.linalg.norm(pos-P,axis=1).max())
O=obj[0][:3,:3];G=np.cbrt(np.linalg.det(O));O=O/G
import base64
raw=(q.reshape(-1)+128).astype(np.uint8).tobytes();txt=base64.b64encode(raw).decode()
f3=lambda a:', '.join(f'{x:.4g}' for x in a)
if len(sys.argv)>2:
    lines='\n'.join('\t"'+txt[i:i+4000]+'",' for i in range(0,len(txt),4000))
    rows='\n'.join(f'\t{{ "{n}", {f3(mean[i])}, {half[i]:.4g} }},' for i,n in enumerate(meta['names']))
    open(sys.argv[2],'w').write(f'''--!strict
-- Purpose: her movement at a blessing, baked from the film by model/game/pose.py. Data only; do not edit by hand.
-- Dependencies: none. GoddessScene.lua plays it.
-- Public: Step, Keys, Size, Place (nine numbers of her turn, row by row), At (where she stands at every key), Joints {{ name, mean turn x y z, reach }}, Steps (one byte per joint and axis, key after key, base64).

return {{
	Step = {STEP},
	Keys = {len(K)},
	Size = {G:.4g},
	Place = {{ {f3(O.reshape(-1))} }},
	At = {{ {', '.join(f'vector.create({p[0]:.2f}, {p[1]:.2f}, {p[2]:.2f})' for p in P[ki])} }},
	Joints = {{
{rows}
	}} :: {{ {{ any }} }},
	Steps = table.concat({{
{lines}
	}}),
}}
''')
