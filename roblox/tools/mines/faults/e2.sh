E2 () 
{ 
    python3 - "$@" <<'E'
import sys; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']
import doors,pickle,numpy as np,add,spots,collections
d=pickle.load(open('/tmp/sc/mines_last.pkl' if sys.argv[2]=='last' else '/tmp/sc/mines.pkl','rb')); n=sys.argv[1]
import fixes; fixes.put(d)
x0,z0,nx,nz,a,area,grp,P=doors.pairs(n,sys.argv[2]); o=np.linalg.inv(add.O[n]); L=np.c_[x0+a['x']*.5,a['y'],z0+a['z']*.5,np.ones(len(a))]@o.T
for g,v in collections.Counter(grp[(grp>=0)].tolist()).most_common(8):
    m=grp==g; print(n,'group',v*.25,np.round(L[m][:,:3].min(0)),np.round(L[m][:,:3].max(0)),np.round(L[m][v//2,:3],1),[(spots.label(d,i).split('.',1)[-1],c) for i,c in collections.Counter(a['id'][m].tolist()).most_common(4)])
E

}
