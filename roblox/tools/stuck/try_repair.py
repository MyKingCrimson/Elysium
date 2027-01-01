"""The map's repair files put into the offline scene, with the installers' own search rules (scene.pkl in the working folder).
   python3 try_repair.py vl out.pkl <folder of stuck-repairs>   v = Vessina, l = Lumengard, g = only the ground mend"""
import os,pickle,re,sys,json,numpy as np,collections
d=pickle.load(open('scene.pkl','rb')); nm,pa=d['name'],d['parent']; ws=d['ws']
byname=lambda par,n:[r for r,q in kids[par] if q==n]
kids=collections.defaultdict(list)
for r,q in pa.items(): kids[q].append((r,nm.get(r)))
emap=byname(ws,'ElysiumMap'); print('ElysiumMap',emap); emap=emap[0]
row={int(r):i for i,r in enumerate(d['ref'])}
rootof={}
ROOTS=[r for r,n in kids[emap] if n in('VessinaHarbour','WineRiverNew','Vineyards','Ground','CityShells','LumengardGate')]
def desc(r,o):
    st=[r]
    while st:
        x=st.pop()
        for k,_ in kids.get(x,()):
            if k in row:o.append(row[k])
            st.append(k)
    return o
D={}
for r in ROOTS: D.setdefault(nm[r],[]).extend(desc(r,[]))
print({k:len(v) for k,v in D.items()})
mends=desc(byname(emap,'StuckMends')[0],[]); print('mends',len(mends))
new=[]; nref=int(max(nm))+1
def q2m(q):
    x,y,z,w=q; n=(x*x+y*y+z*z+w*w)**.5; x,y,z,w=x/n,y/n,z/n,w/n
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
F=lambda s:np.array([float(v) for v in s.split(',')])
def add(cls,name,P,R,S,tr):
    new.append((cls,name,P,R,S,tr))
# 1 ground
from math import inf
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../safety/install_ground.lua')).read(); T=[list(map(float,l.split())) for l in re.search(r'LINES = \[\[\n(.*?)\]\]',src,re.S)[1].strip().split('\n')]
def tri(t):
    a,b,c=(np.array(t[i:i+3])/10 for i in(0,3,6)); ab,bc,ca=(np.linalg.norm(v) for v in(a-b,b-c,c-a))
    if ab>=bc and ab>=ca: pass
    elif bc>=ca: a,b,c=b,c,a
    else: a,b,c=c,a,b
    o=np.cross(b-a,c-a); o/=np.linalg.norm(o); o=-o if o[1]<0 else o; u=(b-a)/np.linalg.norm(b-a); foot=a+u*np.dot(c-a,u)
    for far in(a,b):
        up,back=c-foot,foot-far; lu,lb=np.linalg.norm(up),np.linalg.norm(back)
        if lu<.05 or lb<.05: continue
        y,z=up/lu,back/lb; add('WedgePart','GroundMend',(c+far)/2-o*3.05,np.stack([np.cross(y,z),y,z],1),np.array([6,lu,lb]),0.)
for t in T: tri(t)
print('ground wedges',len(new)); rep={}
def run(files,roots,label):
    ops,looks,adds,lands=[],[],[],[]
    for f in files:
        for l in open(os.path.join(sys.argv[3],f)):
            p=l.rstrip('\n').split('|')
            if len(p)>1: {'O':ops,'L':looks,'M':lands,'A':adds}[p[0]].append(p)
    cell=collections.defaultdict(list)
    for r in roots:
        for i in D[r]: cell[(r,nm[int(d['ref'][i])],int(np.floor(d['P'][i,0])),int(np.floor(d['P'][i,2])))].append(i)
    taken=set()
    def find(r,n,p,s,free,C=cell):
        p,s=F(p),F(s)
        for a in(-1,0,1):
            for b in(-1,0,1):
                for q in C.get((r,n,int(np.floor(p[0]))+a,int(np.floor(p[2]))+b),()):
                    if not(free and q in taken) and np.linalg.norm(d['P'][q]-p)<.05 and np.linalg.norm(d['size'][q]-s)<.05:
                        if free: taken.add(q)
                        return q
    miss=[]; parts=[find(f[1],f[2],f[3],f[4],True) for f in ops]; lk=[find(f[1],f[2],f[3],f[4],False) for f in looks]
    mc=collections.defaultdict(list)
    for i in mends: mc[('M','',int(np.floor(d['P'][i,0])),int(np.floor(d['P'][i,2])))].append(i)
    gone=[find('M','',f[1],f[2],True,mc) for f in lands]
    print(label,len(ops),'ops',parts.count(None),'missing;',len(looks),'looks',lk.count(None),'missing;',len(adds),'new;',len(lands),'landings',gone.count(None),'missing')
    print('  kinds',collections.Counter((f[1],f[2]) for f in adds),'| op classes',collections.Counter((d['cls'][q],f[5],bool(f[6:])) for f,q in zip(ops,parts) if q is not None))
    for f,q in zip(ops,parts):
        if q is None: print('   ?',f[:5]); continue
        d['col'][q]=f[5]=='1'
        if f[6:]: d['size'][q]=F(f[8]); d['P'][q]=F(f[6]); d['R'][q]=q2m(F(f[7]))
    for q in gone:
        if q is not None: d['col'][q]=False; d['P'][q]=(0,-1e5,0)
    for f in adds: 
        k=int(f[3]); l=lk[k-1] if k>0 else None
        cl='WedgePart' if (f[1]=='land' and l is not None and d['cls'][l]=='WedgePart') or f[2]=='W' else 'Part'
        add(cl,('Mend_' if 'Lum' in label else 'Vessina_')+f[1],F(f[4]),q2m(F(f[5])),F(f[6]),0. if f[1] in('land','earth','step') else 1.)
    return adds
which=sys.argv[1]
if 'v' in which: run([f'VessinaRepairData{i}.lua' for i in(1,2,3)],["VessinaHarbour","WineRiverNew","Vineyards","Ground","CityShells"],'Vessina')
if 'l' in which: run(['LumengardRepairData1.lua'],["Ground","LumengardGate"],'Lumengard')
n=len(new); refs=np.arange(nref,nref+n); N=dict(ref=refs,cls=np.array([a[0] for a in new]),col=np.ones(n,bool),anch=np.ones(n,bool),tr=np.array([a[5] for a in new]),size=np.array([a[4] for a in new]),R=np.array([a[3] for a in new]),P=np.array([a[2] for a in new]),shape=np.ones(n,int),mat=np.full(n,272),grp=np.array(['Default']*n),pcd=np.zeros(n,int),isz=np.array([a[4] for a in new]))
for r,a in zip(refs,new): nm[int(r)]=a[1]; pa[int(r)]=emap
for k,v in N.items(): d[k]=np.concatenate([d[k],v])
pickle.dump(d,open(sys.argv[2],'wb'),protocol=4)
# tiles touched
t=collections.Counter((int(a[2][0]//1000),int(a[2][2]//1000)) for a in new if a[1]!='GroundMend'); print('tiles',t)
