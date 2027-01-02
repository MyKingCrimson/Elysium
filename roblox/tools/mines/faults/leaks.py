"""where does one slip out of the hollow a mine was built as (its air boxes) without coming out on the land?"""
import sys,pickle,collections,os,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']
import spots,add,mine
from scipy.sparse.csgraph import connected_components; from scipy.spatial import cKDTree
M=float(os.environ.get('MARGIN',3))
def inside(d,n,W):
    "W world points -> in the air of the mine or its ways, M studs wider"
    r=np.zeros(len(W),bool)
    for l in [n]+mine.WAYS.get(n,[]):
        q=np.array(add.D[l.split('.')[0]]['air'],float).reshape(-1,6); O=np.linalg.inv(d['extra']['origins'][l]); L=(np.c_[W,np.ones(len(W))]@O.T)[:,:3]
        for b in q: r|=((L>=b[:3]-M)&(L<=b[:3]+b[3:]+M)).all(1)
    return r
if __name__=='__main__':
    d=pickle.load(open('/tmp/sc/mines.pkl','rb')); tag=sys.argv[1]
    for n in sys.argv[2:] or add.SP:
        x0,z0,nx,nz,a=spots.load(f'/tmp/sc/{n}.{tag}.bin',f'/tmp/sc/{n}.{tag}.bin.res'); W=np.c_[x0+a['x']*.5,a['y'],z0+a['z']*.5]; o=np.linalg.inv(d['extra']['origins'][n])
        ins=inside(d,n,W); sky=a['c']>9e5
        J=np.nonzero(~ins&~sky)[0]; k=a['z'][J].astype(np.int64)*nx+a['x'][J]; s=np.argsort(k,kind='stable'); J=J[s]; k=k[s]; S=np.nonzero(ins|sky)[0]; out=[]
        for dz in(-1,0,1):
            for dx in(-1,0,1):
                kk=(a['z'][S].astype(np.int64)+dz)*nx+a['x'][S]+dx; l=np.searchsorted(k,kk)
                for t in range(6):
                    q=l+t; ok=q<len(k); ok[ok]=k[q[ok]]==kk[ok]; i=S[ok]; j=J[q[ok]]; m=np.maximum(a['y'][i],a['y'][j]); g=(m<=a['c'][j]-.1)&(m<=a['c'][i]-.1)&(a['y'][j]-a['y'][i]<1.25); out.append(np.c_[i[g],j[g]])
        P=np.concatenate(out); print('##',n,'outside reached',len(J)*.25)
        if not len(P): continue
        E=W[P[:,0]]; t=cKDTree(E); nc,lab=connected_components(t.sparse_distance_matrix(t,2.5)); L=(np.c_[E,np.ones(len(E))]@o.T)[:,:3]; rows=[]
        for g in range(nc):
            m=lab==g; i,j=P[m].T; rows.append((m.sum(),np.round(L[m].mean(0),1).tolist(),np.round(np.ptp(L[m],axis=0),1).tolist(),float(np.median(a['y'][i]-a['y'][j])),spots.label(d,collections.Counter(a['id'][i].tolist()).most_common(1)[0][0]).split('.',1)[-1],spots.label(d,collections.Counter(a['id'][j].tolist()).most_common(1)[0][0]).split('.',1)[-1]))
        for r in sorted(rows,key=lambda r:-r[3])[:int(os.environ.get('TOP',14))]: print('  %4d at %s span %s drop %.1f  %s > %s'%r)
