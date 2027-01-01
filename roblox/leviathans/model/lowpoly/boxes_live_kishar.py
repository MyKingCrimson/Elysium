"""python3 boxes_live_kishar.py [--write]   the invisible hitboxes of Kishar's claw and of the foot she stamps with, read from LeviathanLivingKishar itself for three animals at three distances, written into LeviathanBoxesLive.lua.
Frame as in boxes_live.py: zero 1,000 studs short of the told place on the line from her place to it, -Z towards it."""
import sys; from live_kishar import *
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
def blow(id,wind,names,share=1):
    c=caps(names); X=[]
    for seed,dist,side in ((3,1700,0),(11,1550,160),(58,1850,-120)):
        R=run([14+wind+FROM+i/RATE for i in range(n)],f'if f==0 then a:stage("measure",t) end if f==60*14 then a:windup("{id}",{side},{-dist},{wind},t) end',look=f'return vector.create({side},0,{-dist})',seed=seed)
        d=np.array([side,0,-dist],float); o=d.copy(); d/=np.linalg.norm(d); o=o-d*REACH; r=np.array([-d[2],0,d[0]])
        loc=lambda p:(lambda v:[v@r,v[1],-(v@d)])(p-o)
        X.append([[v for a,q,e,_ in c for v in (*loc(w(D,a,q)),*loc(w(D,a,e)))] for _,_,D in R])
    X=np.array(X).reshape(3,n,len(c),6); i=int(-FROM*RATE); print(id,'two animals differ at most',np.abs(X[1:,i-3:]-X[:1,i-3:]).max((0,1,3)).round().tolist(),'radii',[round(q[3]) for q in c]); print('  at the blow',X[0,i].round().tolist())
    return 'from = %g, till = %g, bones = { %s }, radius = { %s }, reach = %d, frames = {\n'%(FROM,TILL,', '.join(f'"{q[0]}"' for q in c),', '.join('%d'%round(q[3]) for q in c),REACH)+''.join('\t\t{ '+', '.join('%d'%round(v) for v in g.ravel())+' },\n' for g in X[0])+'\t}'
claw=blow('claw',3.8,[('ArmLB','ArmLC'),('ArmLC',None),('ArmLD',None)]); stamp=blow('stamp',3.4,[('LegL1C','LegL1D'),('LegL1D',None)])
if '--write' in sys.argv:
    f=Path('/home/user/Elysium/roblox/leviathans/LeviathanBoxesLive.lua'); s=f.read_text()
    if '\tKishar = {' in s: s=s.split('\tKishar = {')[0].rstrip()+'\n}\n'
    f.write_text(s.rstrip().removesuffix('}').rstrip()+'\n\tKishar = { '+claw+', also = { -- the foot\n\tstamp = { '+stamp+' } } },\n}\n')
