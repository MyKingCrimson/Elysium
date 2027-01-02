"""what a body could stand on before and no longer now: is something in the way?  python3 reach.py tx tz, in a folder with scene_b.pkl (before), scene_r.pkl (after), terr.pkl and walk"""
import sys,os,pickle,subprocess,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import collide,spots
from scipy import ndimage
x,z=int(sys.argv[1])*1000,int(sys.argv[2])*1000; top=collide.watertops('terr.pkl'); H={}
for n in('b','r'):
    d=pickle.load(open(f'scene_{n}.pkl','rb')); b=f'rc{x}{z}{n}.bin'; o=b+'.out'
    collide.cut(d,b,x-50,z-50,x+1050,z+1050,(0,1e9,0),terr=top); subprocess.run(['./walk',b,o],capture_output=True)
    x0,z0,nx,nz,a=spots.load(b,o); fl=a['f']>>8; k=((fl&1)>0)&((fl&2)>0)&((fl&4)==0)&(a['y']>0) # reached, stands, dry
    H[n]=(a['x'][k].astype(int),a['z'][k].astype(int),a['y'][k]); os.remove(b); os.remove(o)
from scipy.spatial import cKDTree
def lost(p,q):
    t=cKDTree(np.stack([q[0]*.5,q[1]*.5,q[2]/2],1)); di,_=t.query(np.stack([p[0]*.5,p[1]*.5,p[2]/2],1),distance_upper_bound=2.5,workers=4); m=~np.isfinite(di)
    g=np.zeros((nx,nz),bool); y=np.zeros((nx,nz)); g[p[0][m],p[1][m]]=1; y[p[0][m],p[1][m]]=p[2][m]; g=ndimage.binary_opening(g,np.ones((3,3))); l,n=ndimage.label(g); r=[]
    for i,s in enumerate(ndimage.find_objects(l)):
        w=l[s]==i+1; ar=w.sum()*.25
        if ar>=40: r.append((ar,round(x0+(s[0].start+s[0].stop)/4),round(float(np.median(y[s][w]))),round(z0+(s[1].start+s[1].stop)/4),(s[0].stop-s[0].start)//2,(s[1].stop-s[1].start)//2))
    return sorted(r,reverse=True)
for w,a,b in(('LOST','b','r'),('WON','r','b')):
    r=lost(H[a],H[b]); print(x//1000,z//1000,w,len(r),'areas',round(sum(q[0] for q in r))); print('\n'.join(map(str,r[:14])))
m0=cKDTree(np.stack([H['b'][0]*.5,H['b'][1]*.5],1)); # where the lost ones went
a,b=H['b'],H['r']; t=cKDTree(np.stack([b[0]*.5,b[1]*.5,b[2]/2],1)); di,_=t.query(np.stack([a[0]*.5,a[1]*.5,a[2]/2],1),distance_upper_bound=2.5,workers=4); m=~np.isfinite(di)
key=lambda p:p[0]*100000+p[1]; kb=key(b); o=np.argsort(kb); kb=kb[o]; yb=b[2][o]; ka=key(a)[m]; ya=a[2][m]
lo=np.searchsorted(kb,ka); hi=np.searchsorted(kb,ka,'right'); none=hi==lo; print('lost columns',len(ka),'with no standing place at all now',none.sum()); 
dy=np.array([yb[l:h][np.abs(yb[l:h]-y).argmin()]-y for l,h,y in zip(lo[~none],hi[~none],ya[~none])]); print('others moved by',np.percentile(dy,[5,25,50,75,95]).round(1))
g=np.zeros((nx,nz),bool); yy=np.zeros((nx,nz)); q=ka[none]; g[q//100000,q%100000]=1; yy[q//100000,q%100000]=ya[none]; g=ndimage.binary_opening(g,np.ones((3,3))); l,n=ndimage.label(g); R=[]
for i,s in enumerate(ndimage.find_objects(l)):
    w=l[s]==i+1
    if w.sum()>=240: R.append((w.sum()*.25,round(x0+(s[0].start+s[0].stop)/4),round(float(np.median(yy[s][w]))),round(z0+(s[1].start+s[1].stop)/4),(s[0].stop-s[0].start)//2,(s[1].stop-s[1].start)//2))
for r in sorted(R,reverse=True)[:16]: print('NONE',*r)
