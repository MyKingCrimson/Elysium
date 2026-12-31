"""After trial.py: 4,000 random points round each mine. Is the ground outside the cut as it was, is the opening free?"""
import os, sys; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.dirname(HERE)]
from ray import *; import ray; from sites import SITES_
from scipy.spatial import cKDTree
gone=[];new={}
for q in open(os.environ.get('FIT', '/tmp/fit.txt')):
    k=q.split()
    if k[0]=='@-': gone.append([float(u) for u in k[1:]])
    else: new.setdefault(k[1][5:],[]).append([float(u) for u in k[2:]])
N=dict(emerald='EmeraldCave',sapphire='SapphireCave',coal='CoalCave',lead='LeadCave',amethyst='AmethystCave',ruby='RubyCave',delve='HearthholmDelve'); g=np.random.default_rng(0)
for n,s in SITES_.items():
    if len(sys.argv)>1 and n not in sys.argv[1:]: continue
    o=s['o']; x0,x1,y0,y1=s['outline']; S=near(o[0],o[2],420); S=S[[('ElysiumMap/Ground' in top(I[j],2)) and K[j]<2 for j in S]]; d,_=cKDTree(np.array(gone)).query(np.c_[POS[S],ROT[S].reshape(-1,9)]); L=S[d>.02]
    A=np.array(new[N[n]]); m0=len(POS); ray.POS=np.r_[POS,A[:,:3]]; ray.SZ=np.r_[SZ,A[:,3:6]]; ray.ROT=np.r_[ROT,A[:,6:15].reshape(-1,3,3)]; ray.K=np.r_[K,np.ones(len(A),int)]
    T=np.r_[L,np.arange(m0,m0+len(A))]; bad=0; hi=0; tot=0; ex=[]; inn=0; ti=0
    for _ in range(4000):
        x=g.uniform(x0-90,x1+90); y=g.uniform(y0-90,y1+90); u,w=rotq(x,-y,s['q']); u+=o[0]; w+=o[2]; out=max(x0-x,x-x1,y0-y,y-y1)
        a=hits(S,u,w)[0]; b=hits(T,u,w)[0]
        if not a: continue
        if out>.3:
            tot+=1
            if not b: bad+=1; ex.append((round(x),round(y),[(round(float(h[0]),1),top(I[h[2]],4) if h[2]<len(I) else 'new',round(float(SZ[h[2]].min()),1) if h[2]<len(I) else 0) for h in a]))
            else: hi=max(hi,abs(max(h[0] for h in a)-max(h[0] for h in b)))
        elif out<-.3: ti+=1; inn+=bool(b)
    print(n,'outside',tot,'missing',bad,ex[:5],'height off by',round(float(hi),2),'| inside',ti,'still covered',inn)
