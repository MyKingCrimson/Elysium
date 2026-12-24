import json,numpy as np,sys
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components as cc
for name in ['thalasys','deep']:
    j=json.load(open(f'/tmp/L/out/{name}.json'));n=j['n'];b=open(f'/tmp/L/out/{name}.bin','rb').read();P=np.frombuffer(b,'<f4',n*3).reshape(n,3)
    key,inv=np.unique(np.round(P*20).astype(np.int64),axis=0,return_inverse=True);F=inv.ravel().reshape(-1,3);F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
    m=len(key);k,l=cc(coo_matrix((np.ones(len(F)*2),(np.r_[F[:,0],F[:,1]],np.r_[F[:,1],F[:,2]])),(m,m)),False);s=np.bincount(l[F[:,0]],minlength=k)
    E=np.sort(np.r_[F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]],1);_,c=np.unique(E[:,0]*m+E[:,1],return_counts=True)
    print(name,len(F),'components',k,np.sort(s)[::-1][:12],'small',(s<200).sum(),'border edges',(c==1).sum(),'nonmanifold',(c>2).sum(), 'median edge',np.median(np.linalg.norm(key[F[:,0]]/20-key[F[:,1]]/20,axis=1)))
