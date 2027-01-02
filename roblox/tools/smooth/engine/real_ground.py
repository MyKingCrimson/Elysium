import sys; sys.path.insert(0,'/home/user/Elysium/roblox/tools/smooth')
from rbx import Place
import numpy as np, collections, pickle, math
out=pickle.load(open('/tmp/fields.pkl','rb'))
p=Place('/tmp/playtest-1639.rbxl')
G={x for x in p.cls if p.name.get(x) in('Ground','Terrain') and 'ElysiumMap' in p.path(x) and p.path(x).count('/')+p.path(x).count('.')<=3}
print([p.path(g) for g in G])
par={c:f for f,k in p.kids.items() for c in k}; memo={}
def under(r):
    t=[];q=r
    while q is not None and q not in memo and q not in G: t.append(q); q=par.get(q)
    v=(q in G) or memo.get(q,False)
    for a in t: memo[a]=v
    return v
lo=np.min([o[1] for o in out],0)-120; hi=np.max([o[1] for o in out],0)+120
pcs=[]
for cl in('WedgePart','Part'):
    R,X=p.arr(cl,'CFrame'); S=p.arr(cl,'size'); rf=p.refs[cl].tolist()
    for i in np.nonzero(((X>lo)&(X<hi)).all(1))[0]:
        if under(rf[i]): pcs.append((cl,R[i].reshape(3,3),X[i],S[i]))
print('ground pieces near',len(pcs))
grid=collections.defaultdict(list)
for k,(cl,R,X,S) in enumerate(pcs):
    e=np.abs(R)@(S/2)
    for a in range(int((X[0]-e[0])//32),int((X[0]+e[0])//32)+1):
        for b in range(int((X[2]-e[2])//32),int((X[2]+e[2])//32)+1): grid[a,b].append(k)
def ray(x,y,z,up=12,dn=12):
    best=None; o=np.array([x,y+up,z])
    for k in grid.get((int(x//32),int(z//32)),()):
        cl,R,X,S=pcs[k]; a=(o-X)@R; d=-R[1]; h=S/2
        pl=[((1,0,0),h[0]),((-1,0,0),h[0]),((0,-1,0),h[1]),((0,0,1),h[2])]
        pl+= [((0,1,0),h[1]),((0,0,-1),h[2])] if cl=='Part' else [((0,S[2],-S[1]),0.)]
        t0,t1=0,up+dn; ok=True
        for n,c in pl:
            nd=n[0]*d[0]+n[1]*d[1]+n[2]*d[2]; na=n[0]*a[0]+n[1]*a[1]+n[2]*a[2]-c
            if abs(nd)<1e-9:
                if na>0: ok=False;break
            elif nd<0: t0=max(t0,-na/nd)
            else: t1=min(t1,-na/nd)
            if t0>t1: ok=False;break
        if ok and t0>0 and (best is None or t0<best): best=t0
    return None if best is None else y+up-best
pickle.dump((pcs,dict(grid)),open('/tmp/groundnear.pkl','wb'))
F=collections.defaultdict(list)
for o in out: F[o[0]].append(o[1:])
dif={-4:[],-1:[],1.5:[],4:[],8:[],12:[],18:[]}; no=0
for n,m in F.items():
    for i,(x,R,s) in enumerate(m):
        for side in range(4):
            sg=1 if side%2 else -1; ax=0 if side<2 else 2; lon=s[2-ax]/2
            for t in np.arange(-lon+4,lon,16):
                def at(d):
                    v=np.zeros(3); v[ax]=sg*(s[ax]/2+d); v[2-ax]=t; v[1]=s[1]/2; return x+R@v
                b=at(2.5)
                if any(abs((q:=(b-X)@Q)[0])<S[0]/2+.5 and abs(q[2])<S[2]/2+.5 and abs(q[1])<6 for j,(X,Q,S) in enumerate(m) if j!=i): continue
                for d in dif:
                    w=at(d); g=ray(*w)
                    if g is None: no+=1
                    else: dif[d].append(g-w[1])
print('none',no)
for d,v in dif.items(): v=np.array(v); print(d,len(v),np.percentile(v,[2,10,25,50,75,90,98]).round(2),'within1.2',(abs(v)<1.2).mean().round(2))
