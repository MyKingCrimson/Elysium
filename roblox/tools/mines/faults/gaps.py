# narrow gaps one can drop through: open at floor level, much lower ground below, width below W
import sys,struct,pickle,numpy as np,collections; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']
import spots
from scipy.ndimage import label,binary_dilation,distance_transform_edt,binary_erosion
T=np.dtype([('x','i4'),('z','i4'),('y','f4'),('c','f4'),('id','i4'),('f','i4')])
d=pickle.load(open('/tmp/sc/mines.pkl','rb')); import mine,fixes; fixes.put(d); DROP,WID=float(sys.argv[1]),float(sys.argv[2])
bx_=None
for n in sys.argv[3:]:
    p=f'/tmp/sc/{n}.first.bin'; a=np.fromfile(p+'.res',T); x0,z0,nx,nz=struct.unpack('<ffii',open(p,'rb').read(16)); O=d['extra']['origins'][n]
    X=np.c_[x0+a['x']*.5,a['y'],z0+a['z']*.5]; import add
    ins=(a['f']&255)==4
    for l in [n]+mine.WAYS.get(n,[]):
        q=np.array(add.D[l.split('.')[0]]['air'],float).reshape(-1,6); o=d['extra']['origins'][l]; M=(X-o[:3,3])@o[:3,:3]
        for b in q: ins|=(M>=b[:3]-2).all(1)&(M<=b[:3]+b[3:]+2).all(1)
    a=a[ins]; y=np.maximum(a['y'],-1e5); out=[]; c=np.minimum(a['c'],1e5)
    for lv in np.arange(np.floor(y[y>-1e4].min()),y.max()+1,1.):
        up=np.zeros((nz,nx),bool); m=(y>lv-1.5)&(y<lv+1.5); up[a['z'][m],a['x'][m]]=True
        op=np.zeros((nz,nx),bool); m=(y<lv-DROP)&(c>lv+.5); op[a['z'][m],a['x'][m]]=True; op&=~up
        if not op.any(): continue
        dt=distance_transform_edt(np.pad(op,1))[1:-1,1:-1]*.5; wide=dt>WID/2; w2=(distance_transform_edt(~wide)*.5<=WID/2+.5) if wide.any() else np.zeros_like(op); nar=op&~w2
        L,k=label(nar,np.ones((3,3)))
        if not k: continue
        ar=np.bincount(L.ravel()); rim=binary_dilation(up)&nar
        ok=np.unique(L[rim]); 
        for i in ok:
            if ar[i]*.25<1: continue
            zz,xx=np.nonzero(L==i); nf=rim[zz,xx].sum(); 
            if nf<2: continue
            out.append((lv,i,ar[i]*.25,nf,x0+xx.mean()*.5,z0+zz.mean()*.5,np.ptp(xx)*.5,np.ptp(zz)*.5,xx[0],zz[0]))
    best={}
    for o_ in out:
        k=(round(o_[4]/5),round(o_[5]/5)); f=[q for q in best if abs(q[0]-k[0])<2 and abs(q[1]-k[1])<2 and abs(best[q][0]-o_[0])<7]
        if f: 
            if o_[3]>best[f[0]][3]: best[f[0]]=o_
        else: best[k]=o_
    print('##',n,len(best))
    for o_ in sorted(best.values(),key=lambda q:-q[3]):
        M=(np.array([o_[4],o_[0],o_[5]])-O[:3,3])@O[:3,:3]; m=(a['x']==o_[8])&(a['z']==o_[9])&(y<o_[0]-DROP); yy=y[m].max() if m.any() else -999
        near=(np.abs(a['x']-o_[8])<5)&(np.abs(a['z']-o_[9])<5)&(np.abs(y-o_[0])<1.6); print('  mine',M.round(1),'area %.1f rim %d size %.1fx%.1f drop %.0f'%(o_[2],o_[3],o_[6],o_[7],o_[0]-yy),[spots.label(d,int(t)).split('.')[-1] for t,_ in collections.Counter(a['id'][near].tolist()).most_common(3)])
