import numpy as np,json
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
b=open('/tmp/film/lotan.bin','rb').read();n=json.load(open('/tmp/film/lotan.json'))['n'];P=np.frombuffer(b,'<f4',n*3).reshape(-1,3)
print(n,P.min(0),P.max(0))
q=np.round(P*20).astype(np.int64);key=(q[:,0]+40000)*(1<<40)+(q[:,1]+40000)*(1<<20)+(q[:,2]+40000)
u,inv=np.unique(key,return_inverse=True);f=inv.reshape(-1,3);r=np.r_[f[:,0],f[:,1]];c=np.r_[f[:,1],f[:,2]]
k,l=connected_components(coo_matrix((np.ones(len(r),bool),(r,c)),shape=(len(u),len(u))),directed=False);L=l[inv];np.save('/tmp/lotL.npy',L.astype(np.int32));print('comps',k)
cnt=np.bincount(L)
o=np.argsort(L,kind='stable');s=np.r_[0,np.cumsum(cnt)[:-1]];lo=np.minimum.reduceat(P[o],s);hi=np.maximum.reduceat(P[o],s)
np.savez('/tmp/lotC.npz',lo=lo,hi=hi,cnt=cnt)
for i in np.argsort(-cnt)[:12]:print(i,cnt[i],lo[i].round(),hi[i].round())
z=[i for i in range(k) if hi[i][2]>250 and lo[i][1]<-28];print(len(z))
for i in sorted(z,key=lambda i:-cnt[i])[:50]:print(i,cnt[i],lo[i].round(),hi[i].round())
