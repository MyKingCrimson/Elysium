"""solid where nothing is seen, or seen floor that is not solid: both tops compared column by column inside the mines. air.py <mine>..."""
import sys,pickle,os,collections,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc','/tmp']
import add,mine,shapes,collide,spots
from glb import load
from scipy.sparse.csgraph import connected_components; from scipy.spatial import cKDTree
d=pickle.load(open('/tmp/sc/mines.pkl','rb')); mine.true_shapes(d); ref=np.array(d['ref']); Gs={}
def glb(s):
    if s not in Gs:
        Gs[s]={}
        for q in('studio-turn-31dec','studio-turn-joins'):
            f=f'/mnt/project-files/mines/{q}/{s}.glb'
            if os.path.exists(f): Gs[s].update(load(f))
        import glob
        for f in glob.glob('/mnt/project-files/mines/studio-turn-joins/*.glb'):
            for k,v in load(f).items():
                if k.startswith(s+'__'): Gs[s][k.split('__')[1]]=v
    return Gs[s]
for n in sys.argv[1:]:
    x0,z0,nx,nz,a=spots.load(f'/tmp/sc/{n}.first.bin',f'/tmp/sc/{n}.first.bin.res'); o=np.linalg.inv(d['extra']['origins'][n]); labs=[n]+mine.WAYS.get(n,[])
    T=[]
    for i in np.nonzero((ref>=10**8)&(ref<3*10**8)&(d['cls']=='MeshPart'))[0]:
        l=d['name'][d['parent'][int(ref[i])]][5:]; nm=d['name'][int(ref[i])].split('/')[-1]
        if l not in labs: continue
        G=glb(l.split('.')[0])
        if nm not in G: print('no seen shape',l,nm); continue
        P,F=G[nm]; c=(P.min(0)+P.max(0))/2; A=(P-c)[F].copy(); A[:,:,[0,2]]*=-1; f=d['size'][i]/np.maximum(d['isz'][i],1e-6); T.append((A*f)@d['R'][i].T+d['P'][i])
    T=np.concatenate(T)
    # heights of the seen surface per column
    st=a[((a['f']&255)<3)&(a['id']>=0)]; st=st[(ref[np.clip(st['id'],0,len(ref)-1)]>=10**8)&(st['id']<len(ref))]
    st=st[(st['x']%2==0)&(st['z']%2==0)]; W=np.c_[x0+st['x']*.5,st['y'],z0+st['z']*.5]
    lo=T.min(1); hi=T.max(1); best=np.full(len(W),9.); cell=collections.defaultdict(list)
    for t in range(len(T)):
        for gx in range(int(lo[t,0]//8),int(hi[t,0]//8)+1):
            for gz in range(int(lo[t,2]//8),int(hi[t,2]//8)+1): cell[gx,gz].append(t)
    gk=np.floor(W[:,[0,2]]/8).astype(int); od=np.lexsort((gk[:,1],gk[:,0])); cut=np.nonzero(np.any(np.diff(gk[od],axis=0),axis=1))[0]+1
    for b in np.split(od,cut):
        t=np.array(cell.get(tuple(gk[b[0]]),[]),int)
        if not len(t): continue
        A,B,C=T[t,0],T[t,1],T[t,2]; den=(B[:,2]-C[:,2])*(A[:,0]-C[:,0])+(C[:,0]-B[:,0])*(A[:,2]-C[:,2]); ok=abs(den)>1e-6; A,B,C,den=A[ok],B[ok],C[ok],den[ok]
        px,pz=W[b,0][:,None],W[b,2][:,None]; u=((B[:,2]-C[:,2])*(px-C[:,0])+(C[:,0]-B[:,0])*(pz-C[:,2]))/den; v=((C[:,2]-A[:,2])*(px-C[:,0])+(A[:,0]-C[:,0])*(pz-C[:,2]))/den
        g=(u>=-.02)&(v>=-.02)&(u+v<=1.02); y=u*A[:,1]+v*B[:,1]+(1-u-v)*C[:,1]; dy=np.where(g,np.abs(y-W[b,1][:,None]),9); best[b]=np.minimum(best[b],dy.min(1))
    q=best>1.2; L=(np.c_[W,np.ones(len(W))]@o.T)[:,:3]; E=L[q]; print('##',n,'standing places off the seen ground by more than 1.2: ',q.sum(),'of',len(W),'sq')
    if not q.any(): continue
    nc,lab=connected_components(cKDTree(E).sparse_distance_matrix(cKDTree(E),2.1)); ids=st['id'][q]
    for g in sorted(range(nc),key=lambda g:-(lab==g).sum())[:int(os.environ.get('TOP',12))]:
        m=lab==g
        if m.sum()<4: break
        print('  %5d sq at %s span %s  %s off %.1f'%(m.sum(),np.round(E[m].mean(0),1).tolist(),np.round(np.ptp(E[m],axis=0),1).tolist(),[spots.label(d,k).split('.',1)[-1]+' x%d'%c for k,c in collections.Counter(ids[m].tolist()).most_common(2)],np.median(best[q][m])))
