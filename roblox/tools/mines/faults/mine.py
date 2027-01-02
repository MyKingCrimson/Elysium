import sys,pickle,struct,subprocess,json,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc','/tmp']
import collide,add
def world(o,q): return (o@np.array([*q,1.]))[:3]
EXTRA=[]
RIDES={'HearthholmDelve':[((-2.5,3,-18.5),(7,-53,-21))],'CoalCave':[((-7.6,3,0),(7.6,-35,0)),((7.6,-35,0),(7.6,-187,0)),((7.6,-187,0),(0,-247,-7.8))]}
WAYS={}
for n,m in add.J.items():
    WAYS.setdefault(m[2],[]).append(n+'.A')
    if m[5]: WAYS.setdefault(m[5],[]).append(n+'.B')
import re as _re
from glb import load
import shapes,os
def true_shapes(d,pat=r'MushStem|LeadBar'):
    "what the repair makes of them: the seen shape itself is solid"
    for i in np.nonzero((np.array(d['ref'])>=10**8)&(d['cls']=='MeshPart'))[0]:
        n=d['name'][int(d['ref'][i])]; site=d['name'][d['parent'][int(d['ref'][i])]][5:].split('.')[0]
        if not _re.search(pat,n): continue
        for s in('studio-turn-31dec','studio-turn-joins'):
            q=f'/mnt/project-files/mines/{s}/{site}.glb'
            if os.path.exists(q):
                P,F=load(q)[n]; c=(P.min(0)+P.max(0))/2; A=(P-c)[F]; A[:,:,[0,2]]*=-1; f=d['size'][i]/np.maximum(d['isz'][i],1e-6); collide.cache[d['pcd'][i]]=([],A/f)
def run(d,name,tag,start=None,box=None,closed=()):
    ex=d['extra']; o=ex['origins'][name]; a=np.array(add.D[name.split('.')[0]]['air'],float).reshape(-1,6); labs=[name]+WAYS.get(name,[])
    c=[]
    for l in labs:
        q=np.array(add.D[l.split('.')[0]]['air'],float).reshape(-1,6); O=ex['origins'][l]
        if add.J.get(l.split('.')[0]) and add.J[l.split('.')[0]][8]: q=q[q[:,1]>-200]
        for k in(q[:,:3],q[:,:3]+q[:,3:]): c.append(k@O[:3,:3].T+O[:3,3])
    c=np.concatenate(c); MG=int(os.environ.get('MARGIN',60)); lo,hi=np.floor(c.min(0)/4)*4-MG,np.ceil(c.max(0)/4)*4+MG; y0=c.min(0)[1]-12
    m=world(o,add.D[name]['mouth']) if start is None else world(o,start)
    out=f'/tmp/sc/{name}.{tag}.bin'; collide.cut(d,out,lo[0],lo[2],hi[0],hi[2],m)
    b=open(out,'rb').read(); x0,z0,nx,nz=struct.unpack_from('<ffii',b); w=np.full((nz,nx),-1e6,'f4')
    for l,level,O,bx,dry in ex['water']:
        if l not in labs: continue
        B=np.array(bx,float).reshape(-1,6)
        for q in B:
            p=(np.array([q[:3],q[:3]+q[3:]])@O[:3,:3].T+O[:3,3]); p0,p1=p.min(0),p.max(0); top=min(level+O[1,3],p1[1])
            i0,i1=int(round((p0[0]-x0)*2)),int(round((p1[0]-x0)*2)); j0,j1=int(round((p0[2]-z0)*2)),int(round((p1[2]-z0)*2)); s=w[max(0,j0):j1,max(0,i0):i1]; np.maximum(s,top,out=s)
    lk=[]
    for l,x,z,ya,yb in ex['links']:
        if l in labs: lk.append((x,ya,z,x,yb,z))
    ch=[]
    for q in lk: # a ladder of several lengths is one ladder
        if ch and abs(ch[-1][4]-q[1])<.6 and np.hypot(ch[-1][3]-q[0],ch[-1][5]-q[2])<4: ch[-1]=(*ch[-1][:3],*q[3:])
        else: ch.append(q)
    lk=ch
    for p,q in RIDES.get(name,[])+[tuple(k) for k in ex.get('rides',{}).get(name,[])]: lk.append((*world(o,p),*world(o,q)))
    low_=y0-35
    b=b[:16]+w.tobytes()+b[16+w.nbytes:-12]+struct.pack('<i',len(lk))+b''.join(struct.pack('<6f',*k) for k in lk)+struct.pack('<3f',*m)
    open(out,'wb').write(b)
    if os.environ.get('SINK'):
        B=[]
        for l in labs:
            O=ex['origins'][l]
            for q in np.array(add.D[l.split('.')[0]]['air'],float).reshape(-1,6): p=np.array([q[:3]-3,q[:3]+q[3:]+3])@O[:3,:3].T+O[:3,3]; B.append([*p.min(0),*p.max(0)])
        B+=EXTRA
        np.array(B,'f4').tofile('/tmp/sc/air.bin'); os.environ['AIR']='/tmp/sc/air.bin'
    r=subprocess.run(['/tmp/sc/mwalk',out,out+'.res']+[os.environ.get('PULL','6.4'),str(low_),'/tmp/sc/tags.bin'],capture_output=True,text=True); print(name,tag,'x',x0,'z',z0,r.stderr)
    return out
if __name__=='__main__':
    tag=sys.argv[1]; d=pickle.load(open('/tmp/sc/mines_last.pkl' if tag=='last' else '/tmp/sc/mines.pkl','rb'))
    if os.environ.get('FIX'): true_shapes(d); import fixes; fixes.put(d)
    for n in sys.argv[2:] or add.SP:
        out=run(d,n,tag)
