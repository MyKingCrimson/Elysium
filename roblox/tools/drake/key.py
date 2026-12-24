"""Fewest pictures that still say the same: which keys of a joint's turn (quaternions) and shift are kept."""
import numpy as np
from numba import njit
def quats(R):
    t=np.trace(R,axis1=-2,axis2=-1); q=np.empty(R.shape[:-2]+(4,)); 
    a=np.stack([t,R[...,0,0],R[...,1,1],R[...,2,2]],-1).argmax(-1); S=np.sqrt(np.maximum(1e-12,np.stack([1+t,1+2*R[...,0,0]-t,1+2*R[...,1,1]-t,1+2*R[...,2,2]-t],-1)))*2
    s=np.take_along_axis(S,a[...,None],-1)[...,0]; r=lambda i,j:R[...,i,j]
    c=[(s/4,(r(2,1)-r(1,2))/s,(r(0,2)-r(2,0))/s,(r(1,0)-r(0,1))/s),((r(2,1)-r(1,2))/s,s/4,(r(0,1)+r(1,0))/s,(r(0,2)+r(2,0))/s),((r(0,2)-r(2,0))/s,(r(0,1)+r(1,0))/s,s/4,(r(1,2)+r(2,1))/s),((r(1,0)-r(0,1))/s,(r(0,2)+r(2,0))/s,(r(1,2)+r(2,1))/s,s/4)]
    for k in range(4): q=np.where((a==k)[...,None],np.stack(c[k],-1),q)
    for f in range(1,len(q)): q[f]*=np.sign((q[f]*q[f-1]).sum(-1,keepdims=True)+1e-15)
    return q
@njit(cache=True)
def keep(v,tol,unit,most):
    """v: pictures x k; straight lines between the kept ones stay within tol (for quaternions: normalised)."""
    n=len(v); k=v.shape[1]; out=[0]; a=0
    while a<n-1:
        good=a+1; b=a+2; hop=2
        def_ok=True
        while b<n and b-a<=most:
            ok=True
            for f in range(a+1,b):
                u=(f-a)/(b-a); s=0.; e=0.
                for j in range(k): s+=(v[a,j]+(v[b,j]-v[a,j])*u)**2
                s=np.sqrt(s) if unit else 1.
                for j in range(k): e+=((v[a,j]+(v[b,j]-v[a,j])*u)/s-v[f,j])**2
                if e>tol*tol: ok=False; break
            if ok: good=b; b+=1
            else: break
        out.append(good); a=good
    return np.array(out)
if __name__=='__main__':
    import bake,sys
    R,d=bake.local(np.fromfile('ff2.bin','f4')); q=quats(R); d[:,0]*=0
    for tol in (.2,.35,.5):
        nk=[len(keep(q[:,i].copy(),np.radians(tol)/2,True,250)) if np.abs(q[:,i]-q[0,i]).max()>.002 else 1 for i in range(bake.n)]; ds=[len(keep(d[:,i].copy(),.03,False,250)) if np.abs(d[:,i]).max()>.03 else 0 for i in range(bake.n)]
        print(tol,'keys',sum(nk),'shift keys',sum(ds),'KB',(sum(nk)+sum(ds))*8/1024, 'base64',(sum(nk)+sum(ds))*8/1024*4/3)
