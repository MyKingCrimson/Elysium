# a seen floor with nothing solid in it, beside ground one can stand on
import sys,struct,pickle,numpy as np,collections; sys.path[:0]=['/tmp/w/stuck','/tmp/sc','/tmp']
import seen,mine,os
from scipy.ndimage import label,binary_dilation
T=np.dtype([('x','i4'),('z','i4'),('y','f4'),('c','f4'),('id','i4'),('f','i4')])
d=pickle.load(open('/tmp/sc/mines.pkl','rb'))
for n in sys.argv[1:]:
    p=f'/tmp/sc/{n}.first.bin'; a=np.fromfile(p+'.res',T); x0,z0,nx,nz=struct.unpack('<ffii',open(p,'rb').read(16)); O=d['extra']['origins'][n]; inv=np.linalg.inv(O)
    o=np.argsort(a['z'].astype('i8')*nx+a['x'],kind='stable'); a=a[o]; key=a['z'].astype('i8')*nx+a['x']; st=np.searchsorted(key,np.arange(nx*nz+1))
    pts=[];nm=[]
    for name,t in seen.tris(n):
        w=t.reshape(-1,3)@O[:3,:3].T+O[:3,3]; w=w.reshape(-1,3,3); N=np.cross(w[:,1]-w[:,0],w[:,2]-w[:,0]); L=np.linalg.norm(N,axis=1)+1e-9; w=w[np.abs(N[:,1])/L>.7]
        for A,B,C in w:
            i0,i1=int(np.ceil((min(A[0],B[0],C[0])-x0)*2)),int(np.floor((max(A[0],B[0],C[0])-x0)*2)); j0,j1=int(np.ceil((min(A[2],B[2],C[2])-z0)*2)),int(np.floor((max(A[2],B[2],C[2])-z0)*2))
            if i1<i0 or j1<j0: continue
            I,J=np.meshgrid(np.arange(i0,i1+1),np.arange(j0,j1+1)); I=I.ravel();J=J.ravel(); X=x0+I*.5;Z=z0+J*.5; D=(B[2]-C[2])*(A[0]-C[0])+(C[0]-B[0])*(A[2]-C[2])
            if abs(D)<1e-6: continue
            u=((B[2]-C[2])*(X-C[0])+(C[0]-B[0])*(Z-C[2]))/D; v=((C[2]-A[2])*(X-C[0])+(A[0]-C[0])*(Z-C[2]))/D; g=(u>=-.001)&(v>=-.001)&(u+v<=1.001)&(I>=0)&(J>=0)&(I<nx)&(J<nz)
            if g.any(): pts.append(np.c_[I[g],J[g],(u*A[1]+v*B[1]+(1-u-v)*C[1])[g]]); nm+= [name]*int(g.sum())
    P=np.concatenate(pts); nm=np.array(nm,object); I=P[:,0].astype(int);J=P[:,1].astype(int); y=P[:,2]; hit=np.full(len(P),-1)
    for k in range(8):
        q=st[J*nx+I]+k; ok=q<st[J*nx+I+1]; q=np.minimum(q,len(a)-1); m=ok&(a['y'][q]<y-1.3)&(a['c'][q]>y+2.5); hit[m]=q[m]
    m=hit>=0; I,J,y,h,nm=I[m],J[m],y[m],hit[m],nm[m]; near=np.zeros(len(y),bool)
    for dx in range(-3,4):
        for dz in range(-3,4):
            X=np.clip(I+dx,0,nx-1);Z=np.clip(J+dz,0,nz-1)
            for k in range(6):
                q=st[Z*nx+X]+k; ok=q<st[Z*nx+X+1]; q=np.minimum(q,len(a)-1); near|=ok&(np.abs(a['y'][q]-y)<.7)
    g=np.zeros((nz,nx),bool); g[J[near],I[near]]=True; L,k=label(g,np.ones((3,3))); print(n,'seen floor without ground beside ground:',near.sum(),'samples',k,'spots'); lb=L[J,I]
    for i in range(1,k+1):
        q=near&(lb==i); 
        if (L==i).sum()*.25<1.5: continue
        W=np.c_[x0+I[q]*.5,y[q],z0+J[q]*.5]; M=(W-O[:3,3])@O[:3,:3]; print('  area %.1f'%((L==i).sum()*.25),'mine',M.min(0).round(1),M.max(0).round(1),'drop %.1f'%np.max(y[q]-a['y'][h[q]]),collections.Counter(nm[q].tolist()).most_common(3))
