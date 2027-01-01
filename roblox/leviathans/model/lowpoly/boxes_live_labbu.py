"""python3 boxes_live_labbu.py [--write]   the invisible hitboxes of the eight stones that shut and of the two legs that come down on a hull, read from LeviathanLivingLabbu itself for three animals, written into LeviathanBoxesLive.lua.
The stones stand where the ring lies (reach 0: her own place and yaw); the legs as in boxes_live.py: zero 1,000 studs short of the told place on the line from her place to it, -Z towards it."""
import sys; from live_labbu import *; H=H
A=getattr(Q,'A',None); RATE,FROM,TILL,REACH=30,-.30,.40,1000.; n=int(round((TILL-FROM)*RATE))+1; skin={}
for z in Z.values():
    for k,b in enumerate(z['bones']): skin.setdefault(str(b),[]).append(z['P'][((z['j']==k)*z['w']).sum(1)>.5])
skin={k:np.concatenate(v) for k,v in skin.items()}
def w(D,b,q): return A@(D[b]@np.r_[q,1])[:3]
def caps(names):
    out=[]
    for a,b in names:
        P=skin[a]; q=H[a]
        if b: e=H[b]
        else: d=np.linalg.norm(P-q,axis=1); e=P[d>=np.quantile(d,.97)].mean(0)
        u=e-q; k=np.clip((P-q)@u/(u@u),0,1); out.append((a,q,e,float(np.quantile(np.linalg.norm(P-(q+k[:,None]*u),axis=1),.7))))
    return out
def frames(id,wind,seed,dist): return run([14+wind+FROM+i/RATE for i in range(n)],f'if f==0 then a:stage("hunt",t) end if f==60*14 then a:windup("{id}",0,{-dist},{wind},t) end',look=f'return vector.create(0,0,{-dist})',seed=seed)
def blow(id,wind,names,reach,tops={}):
    c=caps(names); c=[(a,q,tops.get(a,e),r) for a,q,e,r in c]; X=[]
    for seed,dist in ((3,700),(11,660),(58,735)):
        o=np.array([0,0,reach-dist if reach else 0],float); X.append([[v for a,q,e,_ in c for v in (*(w(D,a,q)-o),*(w(D,a,e)-o))] for _,_,D in frames(id,wind,seed,dist)])
    X=np.array(X).reshape(3,n,len(c),6); i=int(-FROM*RATE); print(id,'two animals differ at most',np.abs(X[1:,i-3:]-X[:1,i-3:]).max((0,1,3)).round().tolist(),'radii',[round(q[3]) for q in c]); print('  at the blow',X[0,i].round().tolist())
    return 'from = %g, till = %g, bones = { %s }, radius = { %s }, reach = %d, frames = {\n'%(FROM,TILL,', '.join(f'"{q[0]}"' for q in c),', '.join('%d'%round(q[3]) for q in c),reach)+''.join('\t\t{ '+', '.join('%d'%round(v) for v in g.ravel())+' },\n' for g in X[0])+'\t}'
import re as _r; T=np.array([[float(x) for x in t.split(',')] for t in _r.findall(r'\{ ([-\d., ]+) \}',(R/'LeviathanRigLabbu.lua').read_text().split('tips = {')[1])]); B=np.linalg.inv(A[:3,:3]); print(len(T))
tops={f'Stone{i+1}':B@T[16+i] for i in range(8)}|{f'Leg{i}C':B@T[i-1] for i in (15,16)}
stones=blow('stones',2.8,[(f'Stone{i}',None) for i in range(1,9)],0,tops); feel=blow('feeler',2.6,[(f'Leg{i}{k}',f'Leg{i}C' if k=='B' else None) for i in (15,16) for k in 'BC'],1000,tops)
if '--write' in sys.argv:
    f=Path('/home/user/Elysium/roblox/leviathans/LeviathanBoxesLive.lua'); s=f.read_text()
    if '\tLabbu = {' in s: s=s.split('\tLabbu = {')[0].rstrip()+'\n}\n'
    f.write_text(s.rstrip().removesuffix('}').rstrip()+'\n\tLabbu = { '+stones+', also = { -- the two legs\n\tfeeler = { '+feel+' } } },\n}\n')
