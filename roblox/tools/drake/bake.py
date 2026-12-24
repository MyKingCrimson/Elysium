"""Film matrices -> what every joint does against its parent, in Roblox axes (right, up, back) and Roblox studs."""
import json,os,numpy as np
RIG=os.environ.get('DRAKE_RIG','.')+'/'; OUT=os.environ.get('DRAKE_OUT','.')+'/'      # the film's folder (bones.json, ff2.bin, wk.bin, fight2.py), and where the results go
B=json.load(open(RIG+'bones.json')); n=len(B); NM=[b['n'] for b in B]; IX={b['n']:i for i,b in enumerate(B)}; PA=np.array([IX[b['p']] if b['p'] else -1 for b in B]); HD=np.array([b['h'] for b in B],float)
C=np.array([[0,-1,0],[0,0,1],[-1,0,0]],float); SC=1/.717                       # film: x ahead, y left, z up
def local(M):
    """M: pictures x joints x 4 x 4 as in the .bin files (rows). Returns turns R (f,n,3,3) and shifts d (f,n,3)."""
    M=np.asarray(M,float).reshape(-1,n,4,4); R=np.swapaxes(M[:,:,:3,:3],2,3); p=np.einsum('fnij,nj->fni',R,HD)+M[:,:,3,:3]
    r=np.empty_like(R); d=np.empty_like(p)
    for i in range(n):
        a=PA[i]
        if a<0: r[:,i]=R[:,i]; d[:,i]=p[:,i]-HD[i]
        else: r[:,i]=np.einsum('fji,fjk->fik',R[:,a],R[:,i]); d[:,i]=np.einsum('fji,fj->fi',R[:,a],p[:,i]-p[:,a])-(HD[i]-HD[a])
    return np.einsum('ij,fnjk,lk->fnil',C,r,C),d@C.T*SC
if __name__=='__main__':
    import sys
    R,d=local(np.fromfile(sys.argv[1]+'.bin','f4')); ang=np.degrees(np.arccos(np.clip((np.trace(R,axis1=2,axis2=3)-1)/2,-1,1))); print('orthonormal',np.abs(np.einsum('fnij,fnkj->fnik',R,R)-np.eye(3)).max().round(4))
    sh=np.linalg.norm(d,axis=2); print('shifting',[(NM[i],round(float(sh[:,i].max()),2)) for i in np.argsort(-sh.max(0))[:60]]); print('count >.02',(sh.max(0)>.02).sum(),'turn never',[NM[i] for i in range(n) if ang[:,i].max()<.3]); print('root z',d[0,0],d[600,0])
