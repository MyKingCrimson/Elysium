# keep only the new lids a walker still touches
import sys,os,pickle,json,struct,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']
from scipy.spatial import cKDTree
T=np.dtype([('x','i4'),('z','i4'),('y','f4'),('c','f4'),('id','i4'),('f','i4')]); F=json.load(open('/tmp/sc/fix.json')); B=json.load(open('/tmp/sc/fix_base.json')); d=pickle.load(open('/tmp/sc/mines.pkl','rb'))
for n in sys.argv[1:]:
    p=f'/tmp/sc/{n}.first.bin'; a=np.fromfile(p+'.res',T); x0,z0,nx,nz=struct.unpack('<ffii',open(p,'rb').read(16)); X=np.c_[x0+a['x']*.5,a['y'],z0+a['z']*.5]; C=a['c']; O=d['extra']['origins'][n]; tr=cKDTree(X[:,[0,2]]); nb=len(B.get(n,{}).get('lids',[])); L=F[n]['lids']; keep=[]
    for b in L[nb:]:
        c=O[:3,:3]@np.array(b[:3])+O[:3,3]; h=np.abs(O[:3,:3])@np.array(b[3:])/2; ok=False
        q=tr.query_ball_point(c[[0,2]],np.hypot(h[0],h[2])+1.6)
        for i in q:
            x=X[i]
            if abs(x[0]-c[0])<h[0]+1.2 and abs(x[2]-c[2])<h[2]+1.2 and x[1]<c[1]+h[1]+1.5 and C[i]+5>c[1]-h[1]: ok=True; break
        if ok: keep.append(b)
    F[n]['lids']=L[:nb]+keep; print(n,'new',len(L)-nb,'kept',len(keep))
json.dump(F,open('/tmp/sc/fix.json','w'))
