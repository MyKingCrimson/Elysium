"""python3 boxes_live_shaqum.py [--write]   the invisible hitboxes of Shaqum's sickles, read from LeviathanLivingShaqum itself for three animals at three distances, written into LeviathanBoxesLive.lua;
and those of the breach and the feelers (table `also`). Frame as in boxes_live.py: zero 1,000 studs short of the told place, -Z towards it."""
import sys; from live_shaqum import *; import re
RATE,FROM,TILL,REACH=30,-.30,.40,1000.; skin={}
for p in ('Head','Front'):
    z=Z[p]
    for k,b in enumerate(z['bones']): skin.setdefault(str(b),[]).append(z['P'][((z['j']==k)*z['w']).sum(1)>.45])
skin={k:np.concatenate(v) for k,v in skin.items()}; n=int(round((TILL-FROM)*RATE))+1
def frames(id,dist,wind,seed,times): return run([14+wind+e for e in times],f'if f==0 then a:stage("measure",t) end if f==60*14 then a:windup("{id}",0,{-dist},{wind},t) end',look=f'return vector.create(0,0,{-dist})',seed=seed)
def w(D,b,q): return A@(D[b]@np.r_[q,1])[:3]
caps=[]
for a,b in [('Head',None),('SickleBigL','SickleBigLTip'),('SickleBigR','SickleBigRTip')]+[(f'S{i:02d}',f'S{i+2:02d}') for i in range(0,10,2)]:
    P=np.concatenate([skin[k] for k in ([a] if b is None or b[0]!='S' or 'Tip' in b else [a,f'S{int(a[1:])+1:02d}']) if k in skin]); q=H[a]
    if a[0]=='S' and a[1]!='i': e=H[b]
    else:
        T=np.concatenate([P]+([skin[b]] if b and b in skin else [])); d=np.linalg.norm(T-q,axis=1); e=T[d>=np.quantile(d,.95)].mean(0)
    u=e-q; k=np.clip((P-q)@u/(u@u),0,1); caps.append((a,b if b and 'Tip' in b else a,q,e,float(np.quantile(np.linalg.norm(P-(q+k[:,None]*u),axis=1),.72))))
X=[]
for seed,dist in ((3,1050),(11,850),(58,1250)):
    o=np.array([0,0,-dist+REACH]); R=frames('sickles',dist,3,seed,[FROM+i/RATE for i in range(n)])
    X.append([[c for a,b,q,e,r in caps for c in (*(w(D[0],a,q)-o),*(w(D[0],b,e)-o))] for _,_,D in R])
X=np.array(X).reshape(3,n,len(caps),6); i=int(-FROM*RATE)
print('differ at most',np.abs(X[:,i-3:i+4]-X[:1,i-3:i+4]).max((1,3)).round().tolist(),'radii',[(c[0],round(c[4])) for c in caps]); print('at the blow',X[0,i].round().tolist())
keep=[c for c in range(len(caps)) if min(X[0,:,c,1].min(),X[0,:,c,4].min())-caps[c][4]<90]; G=X[0][:,keep]; caps=[caps[c] for c in keep]; print('kept',[c[0] for c in caps])
def text(frm,till,caps,G): return 'from = %g, till = %g, bones = { %s }, radius = { %s }, reach = %d, frames = {\n'%(frm,till,', '.join(f'"{c[0]}"' for c in caps),', '.join('%d'%round(c[-1]) for c in caps),REACH)+''.join('\t\t{ '+', '.join('%d'%round(v) for v in g.ravel())+' },\n' for g in G)+'\t}'
def other(id,wind,names,frm=FROM,share=.72):                                                     # names: pieces of a limb as (joint, next joint)
    c=[]
    for a,b in names:
        P=skin[a]; E=H[b] if b else caps[0][3] if a=='Head' else P[np.linalg.norm(P-H[a],axis=1).argmax()]; u=E-H[a]; k=np.clip((P-H[a])@u/(u@u),0,1); c.append((a,b or a,E,float(np.quantile(np.linalg.norm(P-(H[a]+k[:,None]*u),axis=1),share))))
    Y=[]; m=int(round((TILL-frm)*RATE))+1
    for seed,dist in ((3,1000),(11,1000),(58,1000)):
        R=frames(id,dist,wind,seed,[frm+q/RATE for q in range(m)]); Y.append([[v for a,b,E,_ in c for v in (*w(D[0],a,H[a]),*w(D[0],b,E))] for _,_,D in R])
    Y=np.array(Y).reshape(3,m,len(c),6); print(id,'differ at most',np.abs(Y[1:]-Y[:1]).max().round(),'radii',[round(q[3]) for q in c]); return c,Y[0],text(frm,TILL,c,Y[0])
_,B,breach=other('breach',3.6,[('Head',None),('S00','S02'),('S02','S04'),('S04','S06'),('S06','S08')]); print(B[[0,9,15,21],0].round())
fc,F,feel=other('feelers',2.6,[(f'Feel{f}_{k}',f'Feel{f}_{k+2}' if k<9 else None) for f in range(1,6) for k in (3,5,7,9)],share=.98); print(F[[9,15,21]].reshape(3,5,4,6)[:,:,3].round())
if '--write' in sys.argv:
    f=Path('/home/user/Elysium/roblox/leviathans/LeviathanBoxesLive.lua'); old=f.read_text().split('\tShaqum = {')[0].rstrip().removesuffix('\n}')
    f.write_text(old+'\n\tShaqum = { '+text(FROM,TILL,caps,G)+', also = { -- his other two blows\n\tbreach = { '+breach+' },\n\tfeelers = { '+feel+' } } },\n}\n')
