"""python3 boxes_live.py OUT.lua   the invisible hitboxes of Lotan's ram, read from LeviathanLiving itself (live.py) for three animals in different moods: the middle one is written, the others show how far two bodies can differ.
Frame: zero 1,000 studs short of the told place on the line from her place to it, -Z towards it."""
import sys; from live import *
RATE,FROM,TILL,REACH=30,-.30,.40,1000.; CH=[('Head',None),('Jaw',None)]+[(f'S{i:02d}',f'S{i+2:02d}') for i in range(0,12,2)]
Z=[np.load(f'/tmp/g/out2/lotan/{p}.npz') for p in J['pieces']]; skin={}
for z in Z:
    for k,b in enumerate(z['bones']): skin.setdefault(str(b),[]).append(z['P'][((z['j']==k)*z['w']).sum(1)>.45])
skin={k:np.concatenate(v) for k,v in skin.items()}; caps=[]
for a,b in CH:
    P=np.concatenate([skin[a]]+([skin[f'S{int(a[1:])+1:02d}']] if b else [])); q=H[a]
    if b: e=H[b]
    else: d=np.linalg.norm(P-q,axis=1); e=P[d>=np.quantile(d,.95)].mean(0)
    u=e-q; k=np.clip((P-q)@u/(u@u),0,1); caps.append((a,q,e,float(np.quantile(np.linalg.norm(P-(q+k[:,None]*u),axis=1),.72 if b else .8))))      # the thick of her, not the sails
n=int(round((TILL-FROM)*RATE))+1; X=[]; near=[]
for seed in (3,11,58):
    T=20+3.4; R=run([T+FROM+i/RATE for i in range(n)],'if f==0 then a:stage("measure",t) end if f==60*20 then a:windup("ram",300,-1500,3.4,t) end',place='return 0,0,0',look='return vector.create(300,0,-1400)',seed=seed)
    d=np.array([300,0,-1500.]); d/=np.linalg.norm(d); o=np.array([300,0,-1500.])-d*REACH; side=np.array([-d[2],0,d[0]])
    def loc(p): w=A@p-o; return [w@side,w[1],-(w@d)]                                     # right, up, back
    X.append([[c for a,q,e,r in caps for c in (*loc((D[a]@np.r_[q,1])[:3]),*loc((D[a]@np.r_[e,1])[:3]))] for _,_,D in R])
X=np.array(X).reshape(3,n,len(caps),6); print('two animals differ at most (studs)',np.abs(X-X[:1]).max((0,1,3)).round(),'radii',[round(c[3]) for c in caps])
i=int(-FROM*RATE); mid=(X[0,i,0,:3]+X[0,i,0,3:])/2; print('head at the blow',X[0,i,0].round(),'told place 0 0',-REACH)
keep=[c for c in range(len(caps)) if min(X[0,:,c,1].min(),X[0,:,c,4].min())-caps[c][3]<90]; G=X[0][:,keep]; caps=[caps[c] for c in keep]
open(sys.argv[1],'w').write('--!strict\n-- Purpose: hitboxes on the bones that strike, for the bodies that live, read from LeviathanLiving by model/lowpoly/boxes_live.py (do not edit). Same form as LeviathanBoxes; read by LeviathanHitbox.\nreturn {\n\trate = 30,\n\tLotan = { from = %g, till = %g, bones = { %s }, radius = { %s }, reach = %d, frames = {\n'%(FROM,TILL,', '.join(f'"{c[0]}"' for c in caps),', '.join('%d'%round(c[3]) for c in caps),REACH)+''.join('\t\t{ '+', '.join('%d'%round(v) for v in f.ravel())+' },\n' for f in G)+'\t} },\n}\n')
