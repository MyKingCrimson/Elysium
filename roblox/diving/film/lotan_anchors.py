import numpy as np,json
b=open('/tmp/film/lotan.bin','rb').read();n=json.load(open('/tmp/film/lotan.json'))['n'];P=np.frombuffer(b,'<f4',n*3).reshape(-1,3);L=np.load('/tmp/lotL.npy');C=np.load('/tmp/lotC.npz');lo,hi=C['lo'],C['hi']
HEAD=425;a=np.minimum(P[:,2],HEAD)
arm=(lo[:,1]<-60)&(lo[:,2]>280)&(hi[:,2]<400);head=(hi[:,2]>440);head[[28,36]]=False
print('arm parts',arm.sum(),'head parts',head.sum())
a[arm[L]]=322;a[head[L]]=HEAD
# small things on the arms, spurs
sm=(lo[:,1]<-32)&(lo[:,2]>280)&(hi[:,2]<400)&~arm;print('spurs',sm.sum());a[sm[L]]=322
# raised rods: rigid from where they stand on the back
rods=[i for i in range(len(lo)) if hi[i][1]>110 and i not in(28,36)]
o=np.argsort(L,kind='stable');cnt=np.bincount(L);s=np.r_[0,np.cumsum(cnt)[:-1]]
for i in rods:
  q=P[o[s[i]:s[i]+cnt[i]]];r=np.hypot(q[:,0],q[:,1]);z=q[r<np.quantile(r,.03)][:,2];span=hi[i][2]-lo[i][2];foot=z.mean();print(i,cnt[i],'foot',foot.round(),z.std().round(1),'span',span.round())
  if z.std()<14:a[L==i]=foot
a.astype('<f4').tofile('/tmp/film/lotan_anc.bin')
from scipy.spatial import cKDTree
big=(cnt>=30000);bi=np.flatnonzero(big[L])[::3];T=cKDTree(P[bi]);f=0
for i in range(len(cnt)):
  if big[i] or arm[i] or head[i] or sm[i]: continue
  q=o[s[i]:s[i]+cnt[i]];d,w=T.query(P[q[::7]]);k=bi[w[d.argmin()]]
  if hi[i][1]>60 : a[q]=a[k];f+=1
print('spurs on rods',f);a.astype('<f4').tofile('/tmp/film/lotan_anc.bin')
a[np.isin(L,[10,212])]=9999;a.astype('<f4').tofile('/tmp/film/lotan_anc.bin')
