"""ground of the game under each mine, in the mine's own studs (z up, y = -json z): heights over the mine's zero point, 4-stud grid"""
import os, sys; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.dirname(HERE)]
from ray import *
from sites import SITES_
from scipy.sparse import lil_matrix; from scipy.sparse.linalg import spsolve
def make(name):
    s=SITES_[name]; o=s['o']; q=s['q']; x0,x1,y0,y1=s['field']; st=4.; X=np.arange(x0,x1+.1,st); Y=np.arange(y0,y1+.1,st)
    S=near(o[0],o[2],max(map(abs,s['field']))*1.5+60); S=S[[('ElysiumMap/Ground' in top(I[j],2)) and K[j]<2 for j in S]]; r=np.linalg.norm(SZ[S],axis=1)/2; H=np.full((len(X),len(Y)),np.nan)
    for a,x in enumerate(X):
        for b,y in enumerate(Y):
            u,w=rotq(x,-y,q); u+=o[0]; w+=o[2]; t=S[(abs(POS[S,0]-u)<r)&(abs(POS[S,2]-w)<r)]
            if len(t):
                h,_=hits(t,u,w); h=[k[0] for k in h]
                if h: H[a,b]=max(h)-o[1]
    bad=np.isnan(H); idx=-np.ones(H.shape,int); idx[bad]=np.arange(bad.sum()); n=bad.sum()
    if n: # the gap of the old entrance: a smooth skin between its edges
        A=lil_matrix((n,n)); B=np.zeros(n)
        for a,b in np.argwhere(bad):
            i=idx[a,b]; c=0
            for d in((1,0),(-1,0),(0,1),(0,-1)):
                e,f=a+d[0],b+d[1]
                if 0<=e<H.shape[0] and 0<=f<H.shape[1]:
                    c+=1
                    if bad[e,f]: A[i,idx[e,f]]=-1
                    else: B[i]+=H[e,f]
            A[i,i]=c
        H[bad]=spsolve(A.tocsr(),B)
    np.savez(f'/mnt/project-files/mines/ground/{name}.npz',x=X,y=Y,h=H,gap=bad); print(name,'gap',bad.sum(),'heights',H.min().round(),H.max().round()); return X,Y,H,bad
for n in sys.argv[1:]:
    X,Y,H,bad=make(n)
    for b in range(len(Y)-1,-1,-6): print('%5d '%Y[b],' '.join(('%4d'%H[a,b])+('*' if bad[a,b] else ' ') for a in range(0,len(X),5)))
    print('      ',' '.join('%4d '%X[a] for a in range(0,len(X),5)))
