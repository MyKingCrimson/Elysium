import sys,pickle,numpy as np
sys.path.insert(0,'/tmp/stuck'); import collide
d=pickle.load(open('/tmp/stuck/scene.pkl','rb'))
RAD=np.linalg.norm(d['size'],axis=1)/2
def name(i):
    r=int(d['ref'][i]); n=[]
    while r in d['name'] and r!=d['ws']: n.append(d['name'][r]); r=d['parent'].get(r,-1)
    return '.'.join(reversed(n))
def solid(x0,x1,z0,z1,bands,s=4,drawn=False):
    """bands: [(ylo,yhi)] -> bool maps (len(bands), nz, nx): anything solid in the column between these heights"""
    nx,nz=int((x1-x0)/s),int((z1-z0)/s); X=x0+(np.arange(nx)+.5)*s; Z=z0+(np.arange(nz)+.5)*s
    B=np.zeros((len(bands),nz,nx),bool); P=d['P']; ymin=min(b[0] for b in bands); ymax=max(b[1] for b in bands)
    m=(d['col'])&(P[:,0]+RAD>x0)&(P[:,0]-RAD<x1)&(P[:,2]+RAD>z0)&(P[:,2]-RAD<z1)&(P[:,1]+RAD>ymin)&(P[:,1]-RAD<ymax)
    who={}
    for i in np.nonzero(m)[0]:
        R,p=d['R'][i],P[i]; ps,tr=collide.pieces(d,i); hit=False
        for n,o,v in ps:
            w=v@R.T+p; lo,hi=w.min(0),w.max(0)
            if hi[1]<ymin or lo[1]>ymax: continue
            i0,i1=max(0,int((lo[0]-x0)/s)),min(nx,int((hi[0]-x0)/s)+1); j0,j1=max(0,int((lo[2]-z0)/s)),min(nz,int((hi[2]-z0)/s)+1)
            if i1<=i0 or j1<=j0: continue
            N=n@R.T; D=o+N@p; XX,ZZ=np.meshgrid(X[i0:i1],Z[j0:j1]); a=np.full(XX.shape,-1e9); b=np.full(XX.shape,1e9); ok=np.ones(XX.shape,bool)
            for q,k in zip(N,D):
                r=k-q[0]*XX-q[2]*ZZ+(abs(q[0])+abs(q[2]))*s*.3
                if abs(q[1])<1e-6: ok&=r>=0
                elif q[1]>0: b=np.minimum(b,r/q[1])
                else: a=np.maximum(a,r/q[1])
            for k,(l,h) in enumerate(bands):
                c=ok&(a<=b)&(b>l)&(a<h)
                if c.any(): B[k,j0:j1,i0:i1]|=c; hit=True
        if tr is not None:
            w=tr.reshape(-1,3)@R.T+p; w=w.reshape(-1,3,3)
            w=w[(w[:,:,1].max(1)>ymin)&(w[:,:,1].min(1)<ymax)]
            if len(w):
                L=max(np.linalg.norm(w[:,0]-w[:,1],axis=1).max(),np.linalg.norm(w[:,0]-w[:,2],axis=1).max()); k=min(60,int(L/(s*.7))+2)
                g=[(u/k,v/k) for u in range(k+1) for v in range(k+1-u)]
                for u,v in g:
                    q=w[:,0]*(1-u-v)+w[:,1]*u+w[:,2]*v
                    ii=((q[:,0]-x0)/s).astype(int); jj=((q[:,2]-z0)/s).astype(int)
                    for kk,(l,h) in enumerate(bands):
                        c=(q[:,0]>x0)&(q[:,2]>z0)&(ii<nx)&(jj<nz)&(q[:,1]>l)&(q[:,1]<h)
                        if c.any(): B[kk,jj[c],ii[c]]=True; hit=True
        if hit: 
            k='.'.join(name(i).split('.')[:4]); who[k]=who.get(k,0)+1
    return X,Z,B,who
