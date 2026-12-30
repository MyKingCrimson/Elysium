"""python3 bake.py OUT [WHO ...]   the movements of move_WHO.py as tracks for the game: OUT/Clip<Who>.lua (one track a leviathan and its named stretches), OUT/<who>_check.json (some joints, to test the reader).
Track: for every picture and bone the turn against rest in its parent (3 x int16, the shorter quaternion) and, where a joint also travels, its place (3 x int16, tenths of a stud). Roblox axes: right, up, back.
The frame is hers: zero = under the head as she stands over a ship, -Z = towards the ship."""
import sys,importlib,base64,os; sys.path[:0]=['/tmp/g','/tmp/m']; from pose import *; from scipy.spatial.transform import Rotation as Ro
OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True); A=np.array([[0,-1,0],[0,0,1],[-1,0,0.]])             # model (ahead, left, up) -> Roblox
def stretch(a,b,**k): return dict(a=a,b=b,**k)
PLAN=dict(                                                                    # head = joint under which zero lies, stand = second, spot = where the blow lands, in drawing units
 lotan=dict(fps=12,head='Head',stand=7.,spot=(33.5,-13.),clips=dict(rise=stretch(.6,6.),stand=stretch(5.8,8.3,loop=.9),strike=stretch(7.12,13.4,hit=10.12,under=True))),
 kishar=dict(fps=12,head='StalkL',stand=8.6,spot=(31.,-35.5),walk=2.5,clips=dict(walk=stretch(0.,5.6,cycle=True),stand=stretch(8.0,9.6,loop=.6),strike=stretch(7.45,13.9,hit=11.25))),
 shaqum=dict(fps=10,head='Head',stand=6.3,spot=(26.5,-31.),clips=dict(wait=stretch(0.,2.2,loop=.6),rise=stretch(2.2,5.2),stand=stretch(5.2,7.6,loop=.8),strike=stretch(6.5,11.9,hit=9.5))),
 nuru=dict(fps=12,head='BeakLow',stand=9.4,spot=(40.2,-36.4),clips=dict(wait=stretch(0.,3.4,loop=.9),rise=stretch(3.4,9.4),stand=stretch(8.6,11.,loop=.9),strike=stretch(9.4,13.9,hit=12.6))),
 labbu=dict(fps=10,head='Mouth',stand=9.,spot=(0,0),clips=dict(rise=stretch(1.2,8.6),stand=stretch(8.4,11.2,loop=1.),strike=stretch(11.2,13.9,hit=13.6))))
def b64(a): return base64.b64encode(np.asarray(a,'<i2').tobytes()).decode()
def bake(who):
    p=PLAN[who]; mv=importlib.import_module('move_'+who); J=json.load(open(f'/tmp/g/out/{who}/bones.json')); B=[b for b in J['bones'] if b['n']!='Root']; names=[b['n'] for b in B]; H={b['n']:np.array(b['h'],float) for b in B}; H['Root']=np.zeros(3)
    def world(t,idx=0):
        D=mv.at(t)[0]; D=D[idx] if isinstance(D,list) else D; return D
    def joint(D,n): return (D[n]@np.r_[H[n],1])[:3]
    parts=getattr(mv,'PIECES',None); D0=world(p['stand']); D0={**D0}; h=joint(D0,p['head']); s=np.r_[np.array(p['spot'],float)*SC,0]; f=(s-h)*(1,1,0); f=unit(f) if np.linalg.norm(f)>60 else V(1,0,0); L=V(-f[1],f[0],0); F=np.eye(4); F[:3,:3]=np.stack([f,L,V(0,0,1)]); F[:3,3]=-F[:3,:3]@(h*(1,1,0)); go=getattr(mv,'go',None)
    if p.get('walk'):                                                         # her own frame walks with her; the walking is given back by the place the server gives
        import kishar as K; ax=rot(K.YAW,0)@V(1,0,0)
    n=int(mv.DUR*p['fps']); T_=np.arange(n)/p['fps']; idxs=[0] if parts is None else [0,1,2,3,4]; out=[]
    for idx in idxs:
        nm=[x for x in names if x in world(0.,idx)]; par={b['n']:(b['p'] if b['p'] in nm else None) for b in B if b['n'] in nm}; Q=np.zeros((n,len(nm),3)); X=np.zeros((n,len(nm),3)); chk=[]
        for i,t in enumerate(T_):
            D=world(t,idx); G=F.copy()
            if p.get('walk'): S=np.eye(4); S[:3,3]=-ax*(go(t)-go(p['stand']))*SC; G=F@S
            W={x:G@D[x] for x in nm}
            for k,x in enumerate(nm):
                q=par[x]; h0=H[x]; M=W[x].copy(); M[:3,3]=M[:3,:3]@h0+M[:3,3]                      # world frame of the joint
                if q is None: Rl=M[:3,:3]; o=M[:3,3]-h0
                else: Mp=W[q]; Rp=Mp[:3,:3]; pj=Rp@H[q]+Mp[:3,3]; Rl=Rp.T@M[:3,:3]; o=Rp.T@(M[:3,3]-pj)-(h0-H[q])
                U,_,Vt=np.linalg.svd(Rl); Rl=U@Vt; w=Ro.from_matrix(A@Rl@A.T).as_quat(); w=w if w[3]>=0 else -w; Q[i,k]=w[:3]; X[i,k]=A@o
            if i%max(n//6,1)==0: chk.append(dict(i=i,at={x:(A@(W[x]@np.r_[H[x],1])[:3]).round(2).tolist() for x in nm[::max(len(nm)//9,1)]}))
        mvs=[k for k in range(len(nm)) if np.abs(X[:,k]).max()>.6]; assert np.abs(X).max()<3400,np.abs(X).max(); X=np.clip(X,-3276,3276);                  # the last few studs lie far under water
        out.append(dict(names=nm,par=[(nm.index(par[x])+1 if par[x] else 0) for x in nm],rest=[(A@H[x]).round(2).tolist() for x in nm],Q=b64(np.round(Q*32767)),X=b64(np.round(X[:,mvs]*10)),mvs=[k+1 for k in mvs],chk=chk))
    spot=(A@(F@np.r_[s,1])[:3]).round(1).tolist(); lua=lambda v:'{ '+', '.join(v)+' }'; g=lambda x:('%g'%x)
    st=lambda d:lua([f'{k} = '+(str(v).lower() if isinstance(v,bool) else g(v)) for k,v in d.items()]); txt=f'--!strict\n-- Purpose: how {who.title()} moves, baked from model/lowpoly/move_{who}.py by bake.py (do not edit). Read by LeviathanMotion.\nreturn {{\n\tfps = {p["fps"]}, frames = {n}, spot = {lua([g(x) for x in spot])}, stand = {g(p["stand"])},'+(f' walk = {g(p["walk"]*SC)},' if p.get('walk') else '')+'\n\tclips = {\n'+''.join(f'\t\t{k} = {st(v)},\n' for k,v in p['clips'].items())+'\t},\n\ttracks = {\n'; head=txt; books=[]; txt=''
    apart=[]                                                                  # a track too long for one module keeps its places in the next
    for k_,o in enumerate(out):
        if len(o['Q'])+len(o['X'])>185000: apart.append((k_+1,o['X'])); o['X']=''
        one='\t\t{\n\t\t\tnames = '+lua([f'"{x}"' for x in o['names']])+',\n\t\t\tparent = '+lua([str(x) for x in o['par']])+',\n\t\t\trest = '+lua(['{ '+', '.join(g(c) for c in r)+' }' for r in o['rest']])+',\n\t\t\ttravel = '+lua([str(x) for x in o['mvs']])+f',\n\t\t\tturns = "{o["Q"]}",\n\t\t\tplaces = "{o["X"]}",\n\t\t}},\n'
        if txt and len(txt)+len(one)>185000: books.append(txt); txt=''
        txt+=one
    books.append(txt); txt=''.join(books)
    for i,b in enumerate(books): open(f'{OUT}/Clip{who.title()}{i+1 if i else ""}.lua','w').write((head.replace('\tclips = {',f'\tbooks = {len(books)+bool(apart)},\n\tclips = {{') if i==0 else f'--!strict\n-- Purpose: more tracks of Clip{who.title()} (one module holds 200,000 characters).\nreturn {{\n\ttracks = {{\n')+b+'\t},\n}\n')
    if apart: open(f'{OUT}/Clip{who.title()}{len(books)+1}.lua','w').write(f'--!strict\n-- Purpose: where the travelling joints of Clip{who.title()} are (one module holds 200,000 characters).\nreturn {{\n\ttracks = {{}},\n\tplaces = {{\n'+''.join(f'\t\t[{k}] = "{x}",\n' for k,x in apart)+'\t},\n}\n')
    json.dump([o['chk'] for o in out],open(f'{OUT}/{who}_check.json','w')); print(who,n,'pictures',[len(o['names']) for o in out],'bones, travelling',[len(o['mvs']) for o in out],len(txt)//1000,'KB','spot',spot,flush=True)
for w in sys.argv[2:] or PLAN: bake(w)
