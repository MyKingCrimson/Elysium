import json,struct,numpy as np
from collections import Counter
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
def load(p):
    b=open(p,'rb').read();n=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+n]);bn=b[28+n:]
    def acc(i):
        a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];k={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']];t={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']]
        return np.frombuffer(bn,t,a['count']*k,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
    o={}
    for nd in j['nodes']:
        pr=j['meshes'][nd['mesh']]['primitives'];assert len(pr)==1 and not any(k in nd for k in('translation','rotation','scale','matrix')),nd
        a=pr[0]['attributes'];o[nd['name']]=dict(V=acc(a['POSITION']).astype(float),N=acc(a['NORMAL']).astype(float),U=acc(a['TEXCOORD_0']).astype(float),F=acc(pr[0]['indices']).reshape(-1,3).astype(int))
    return o
def comps(m):
    F=m['F'];n=len(m['V']);e=np.r_[F[:,:2],F[:,1:]];_,l=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)),False);lf=l[F[:,0]]
    od=np.argsort(lf,kind='stable');cut=np.flatnonzero(np.diff(lf[od]))+1
    for ix in np.split(od,cut):f=F[ix];v,i=np.unique(f,return_inverse=True);yield dict(V=m['V'][v],N=m['N'][v],U=m['U'][v],F=i.reshape(-1,3))
if __name__=='__main__':
    for k,m in load('/tmp/ef/elven-shapes-v1.glb').items():print(k,len(m['F']),dict(Counter((len(c['F']),len(c['V'])) for c in comps(m)).most_common(9)))
