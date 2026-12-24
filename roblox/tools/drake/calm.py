"""calm.py SET : a toe's first joint that flips over in one picture is eased over the pictures around it (only there). Prints the pictures that changed."""
import numpy as np,json,sys
from scipy.spatial.transform import Rotation as R
B=json.load(open('bones.json')); nm=[b['n'] for b in B]; f=sys.argv[1]+'.bin'; M=np.fromfile(f,'f4').reshape(-1,len(nm),4,4); ch=set()
for n in nm:
    if not(len(n)==5 and n[2]=='t' and n[4]=='a'): continue
    i=nm.index(n); p=nm.index(B[i]['p']); H=np.array(B[i]['h']); r=M[:,i,:3,:3].transpose(0,2,1).astype(float); q_=M[:,p,:3,:3].transpose(0,2,1).astype(float); h=np.einsum('nij,j->ni',r,H)+M[:,i,3,:3]
    q=R.from_matrix(q_.transpose(0,2,1)@r).as_quat()
    for k in range(1,len(q)):
        if q[k]@q[k-1]<0: q[k]*=-1
    st=np.degrees(2*np.arccos(np.clip(abs((q[1:]*q[:-1]).sum(1)),0,1)))
    w=np.zeros(len(q)); 
    for k in np.flatnonzero(st>22): w=np.maximum(w,np.clip(1.4-abs(np.arange(len(q))-k-.5)/14,0,1))
    if not w.any(): continue
    w=w*w*(3-2*w); g=np.exp(-.5*(np.arange(-16,17)/6.)**2); g/=g.sum(); s=np.stack([np.convolve(np.pad(q[:,c],16,'edge'),g,'valid') for c in range(4)],1); s/=np.linalg.norm(s,axis=1,keepdims=True)
    k=np.flatnonzero(w>0); z=q[k]*(1-w[k,None])+s[k]*w[k,None]; z/=np.linalg.norm(z,axis=1,keepdims=True); rn=q_[k]@R.from_quat(z).as_matrix(); M[k,i,:3,:3]=rn.transpose(0,2,1); M[k,i,3,:3]=h[k]-np.einsum('nij,j->ni',rn,H); ch|=set(k.tolist())
    a=np.degrees(2*np.arccos(np.clip(abs((np.vstack([z])[1:]*z[:-1]).sum(1)),0,1))); print(n,'largest turn in a picture was',st.max().round(),'now',a.max().round())
M.astype('f4').tofile(f); open(sys.argv[1]+'.ch','w').write(' '.join(map(str,sorted(ch)))); print(len(ch),'pictures changed')
