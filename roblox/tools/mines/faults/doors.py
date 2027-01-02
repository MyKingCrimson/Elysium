"""every place where one goes from safe ground into a place without a way back: rim, landing, parts"""
import sys,pickle,collections,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']
import spots,add
from scipy.sparse.csgraph import connected_components; from scipy.spatial import cKDTree
def pairs(n,tag):
    x0,z0,nx,nz,a=spots.load(f'/tmp/sc/{n}.{tag}.bin',f'/tmp/sc/{n}.{tag}.bin.res'); fl=a['f']>>8; safe=(fl&1)>0; st=~safe
    gi,lab,N=spots.groups(a,nx,st); area=np.zeros(len(a)); cnt=np.bincount(lab) if N else []; grp=np.full(len(a),-1); 
    if N: area[gi]=cnt[lab]*.25; grp[gi]=lab
    S=np.nonzero(safe&((fl&8)>0))[0]; J=np.nonzero(st)[0]; kj=a['z'][J].astype(np.int64)*nx+a['x'][J]; o=np.argsort(kj,kind='stable'); J=J[o]; kj=kj[o]; out=[]
    for dz in(-1,0,1):
        for dx in(-1,0,1):
            k=(a['z'][S].astype(np.int64)+dz)*nx+a['x'][S]+dx; l=np.searchsorted(kj,k); 
            for t in range(6):
                q=l+t; ok=q<len(kj); ok[ok]=kj[q[ok]]==k[ok]; i=S[ok]; j=J[q[ok]]; m=np.maximum(a['y'][i],a['y'][j]); g=(m<=a['c'][j]-.1)&(m<=a['c'][i]-.1)&(a['y'][j]-a['y'][i]<1.25); out.append(np.c_[i[g],j[g]])
    return x0,z0,nx,nz,a,area,grp,np.concatenate(out) if out else np.zeros((0,2),int)
if __name__=='__main__':
    d=pickle.load(open('/tmp/sc/mines_last.pkl' if 'last' in sys.argv else '/tmp/sc/mines.pkl','rb')); tag=sys.argv[1]; big=float(__import__('os').environ.get('BIG',0))
    import fixes; fixes.put(d)
    for n in sys.argv[2:] or add.SP:
        x0,z0,nx,nz,a,area,grp,P=pairs(n,tag); o=np.linalg.inv(d['extra']['origins'][n])
        if not len(P): print('##',n,'clean'); continue
        i,j=P.T; E=np.c_[x0+a['x'][i]*.5,a['y'][i],z0+a['z'][i]*.5]; L=(np.c_[E,np.ones(len(E))]@o.T)[:,:3]; t=cKDTree(E); nc,lab=connected_components(t.sparse_distance_matrix(t,2.5)); rows=[]
        for g in range(nc):
            m=lab==g; drop=np.median(a['y'][i[m]]-a['y'][j[m]]); rows.append((area[j[m]].max(),m.sum(),L[m].mean(0),np.ptp(L[m],axis=0),drop,collections.Counter(a['id'][i[m]].tolist()).most_common(1)[0][0],collections.Counter(a['id'][j[m]].tolist()).most_common(1)[0][0],(a['f'][j[m]]&255==4).any()))
        rows.sort(key=lambda r:-r[0]); print('##',n,len(rows),'doors; small (<60 sq)',sum(r[0]<60 for r in rows))
        for r in rows:
            if r[0]>=big: print('  into %7.1f sq %s local %6.1f %6.1f %6.1f span %4.1f %4.1f %4.1f drop %7.1f  %s > %s'%(r[0],'VOID' if r[7] else '    ',*r[2],*r[3],min(r[4],9999),spots.label(d,r[5]).split('.',1)[-1],spots.label(d,r[6]).split('.',1)[-1]))
