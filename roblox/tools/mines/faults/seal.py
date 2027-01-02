"""closes the leaks: a thin floor over the slit, and a wall two studs out where there is nothing beyond"""
import sys,json,pickle,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']
import spots,add,leaks,fixes
from scipy.spatial import cKDTree
d=pickle.load(open('/tmp/sc/mines.pkl','rb')); tag=sys.argv[1]; F=fixes.read(); DEEP=float(__import__('os').environ.get('DEEP',20))
for n in sys.argv[2:]:
    x0,z0,nx,nz,a=spots.load(f'/tmp/sc/{n}.{tag}.bin',f'/tmp/sc/{n}.{tag}.bin.res'); W=np.c_[x0+a['x']*.5,a['y'],z0+a['z']*.5]; o=np.linalg.inv(d['extra']['origins'][n])
    ins=leaks.inside(d,n,W); sky=a['c']>9e5; J=np.nonzero(~ins&~sky)[0]; S=np.nonzero(ins&~sky)[0]
    key=a['z'][J].astype(np.int64)*nx+a['x'][J]; s=np.argsort(key,kind='stable'); J=J[s]; key=key[s]; rim=[]
    for dz in(-1,0,1):
        for dx in(-1,0,1):
            kk=(a['z'][S].astype(np.int64)+dz)*nx+a['x'][S]+dx; l=np.searchsorted(key,kk)
            for t in range(6):
                q=l+t; ok=q<len(key); ok[ok]=key[q[ok]]==kk[ok]; i=S[ok]; j=J[q[ok]]; m=a['y'][i]; g=(m<=a['c'][j]-.1)&(m-a['y'][j]>DEEP); rim.append(i[g])
    rim=np.unique(np.concatenate(rim)); print(n,'rim',len(rim))
    if not len(rim): continue
    P=W[rim]; T=cKDTree(P[:,[0,2]]); Jx=W[J][:,[0,2]]; near=T.query_ball_point(Jx,2.3); lid={}; wall={}
    for jj,nb in zip(J,near):
        nb=[k for k in nb if a['y'][jj]<P[k,1]-3 and P[k,1]<=a['c'][jj]+1]
        if not nb: continue
        D=np.hypot(P[nb,0]-W[jj,0],P[nb,2]-W[jj,2]); k=nb[int(np.argmin(D))]; y=P[k,1]; c=(int(a['x'][jj]),int(a['z'][jj]))
        if D.min()<=1.2: lid[c]=min(lid.get(c,1e9),round(y*2-.3)/2)
        else: lo,hi=wall.get(c,(1e9,-1e9)); wall[c]=(min(lo,y),max(hi,y))
    L=[]
    def put(x,z,w,h,ya,yb):
        c=np.array([x0+(x+(w-1)/2)*.5,(ya+yb)/2,z0+(z+(h-1)/2)*.5,1]); q=(o@c)[:3]; sz=np.abs(o[:3,:3]@np.array([w*.5+.3,yb-ya,h*.5+.3])); L.append([round(float(v),2) for v in (*q,*sz)])
    for x,z,w,h,l in fixes.boxes(lid): put(x,z,w,h,l-1,l)
    for x,z,w,h,l in fixes.boxes({c:(round((lo-2)/3)*3.,round((hi+7)/3)*3.) for c,(lo,hi) in wall.items()}): put(x,z,w,h,*l)
    f=F.setdefault(n,{}); f.setdefault('lids',[]).extend(L); print('  lid cells',len(lid),'wall cells',len(wall),'parts +',len(L),'=',len(f['lids']))
json.dump(F,open(fixes.J,'w'))
