"""python3 build.py [name-beginnings]: builds every piece near, middle and far; out.pkl"""
import sys,pickle,re;from shapes import *
sys.path.insert(0,'/tmp/ef/w')
want=sys.argv[1:];O={}
t=lambda q:sum(len(m['F']) for m in q.values())
for n,f in SH.items():
    if want and not n.startswith(tuple(want)):continue
    q=[]
    for L in(0,1,2):s=S(n,L);f(s);q.append(s.out());sol=s.solid if L==0 else sol
    O[n]=dict(near=q[0],mid=q[1],far=q[2],solid=sol,size='huge' if n in HUGE else 'big' if n in BIG else 'small')
for n,(p,h,k) in FLOW.items():
    if want and not n.startswith(tuple(want)):continue
    s=S(n,0);patch(s,p,h,**k);P=s.out();m,f=make('War'+n,P);O[n]=dict(near=P,mid=m,far=f,solid=[],size='small')
if not want or 'Vine' in want:                          # the Elven Wood's blossoms and vines in this wood's two colours
    E=pickle.load(open('/tmp/ef/w/out.pkl','rb'));RE=json.load(open('elven_strips.json'))
    def light(m):                                       # close by: every petal one triangle; the same flowers in the same places
        b=B();R=read(m);L=flowers(R['petals']);[star(b,f) for f in L];[heart(b,h,L) for h in R['hearts']] if L else [b.add(h['V'],h['N'],h['U'],h['F']) for h in R['hearts'][:0]]
        for c in R['tubes']:C,q=longtube(c);C,q=along(C,q,.05,60);tube(b,C,q,c['U'].mean(0),4,1.1)
        return b.out()
    for src,dst in(('Blossom1','Blossom{}1'),('Blossom3','Blossom{}2'),('Tail1','Tail{}1'),('Tail2','Tail{}2'),('FlowerVineHang1','VineHang{}1'),('FlowerVineHang2','VineHang{}2'),('FlowerVineWrap1','VineWrap{}1')):
        for c,pet in(('White','blw'),('Rust','blr')):
            q={}
            for l in('near','mid','far'):
                b=B();lv=None
                for k,m in E[src][l].items():
                    if l=='near' and 'Vine' in src and k!='leaves_silver':m=light(m)
                    if k=='leaves_silver':lv=B();lv.add(m['V'],m['N'],m['U'],m['F']);continue
                    U=m['U'].copy()
                    i=np.floor(U[:,0]*32).astype(int)+32*np.floor(U[:,1]*1024/140).astype(int)
                    for z in np.unique(i):
                        w=i==z;v=((m['U'][w,1]*1024)%140/128).clip(.02,.98);U[w]=uv('s_'+dict(p=pet,h='blh',v='vine')[RE[str(z)]],np.full(w.sum(),.5),v)
                    b.add(m['V'],m['N'],U,m['F'])
                q[l]=dict(Paint=b.out(),**({'leaves_green':lv.out()} if lv else {}))
            O[dst.format(c)]=dict(**q,solid=[],size='big' if 'Vine' in src else 'small')
if not want or 'Vine' in want:                          # plain ivy of the approved picture; temple, gate and stone-thrower each have their own
    from rd import load as rload;W=rload('old-war-shapes-v1.glb');tu=json.load(open('places.json'))['temple'][3];c_,s_=np.cos(tu),np.sin(tu);RT=np.array([[c_,0,-s_],[0,1,0],[s_,0,c_]])
    for src,dst in(('IvyHang1','IvyHang1'),('IvyHang2','IvyHang2'),('IvyHang3','IvyHang3'),('IvyWrap1','IvyWrap1'),('IvyWrap2','IvyWrap2'),('StoneThrowerVines','ThrowerVines1'),('GateVines','GateVines1'),('TempleVines','TempleVines1')):
        M=(lambda V:V@RT.T+[0,.1,0]) if src[0]=='T' else (lambda V:V);N=(lambda V:V@RT.T) if src[0]=='T' else (lambda V:V);q={}
        st=[longtube(c) for c in comps(W[src+'_Paint'])];m=W[src+'_leaves_green'];K=list(comps(m))
        for l,sd,tol,sh in(('near',5,.04,1),('mid',3,.14,.62),('far',3,.5,.30)):
            b=B();lv=B()
            for C,r in st:C,r=along(C,r,tol,60);tube(b,M(C),r,uv('s_vine',.5,.4),sd,1.1 if l=='near' else 1.35)
            n=max(3,round(len(K)*sh));ix=pick(K,n,lambda c:c['V'].mean(0),[area(c['V'],c['F']).sum() for c in K]);g=min(1.55,(len(K)/n)**.5)
            for i in ix:c=K[i];o=c['V'].mean(0);lv.add(M(o+(c['V']-o)*g),N(c['N']),c['U'],c['F'])
            q[l]=dict(Paint=b.out(),leaves_green=lv.out())
        O[dst]=dict(**q,solid=[],size='huge' if src[0]!='I' else 'big')
for n,q in O.items():
    V=np.concatenate([m['V'] for m in q['near'].values()]);assert all(np.isfinite(m['V']).all() and np.isfinite(m['N']).all() for l in('near','mid','far') for m in q[l].values()),n
    print(n.ljust(24),*[str(t(q[l])).rjust(6) for l in('near','mid','far')],np.ptp(V,0).round(1),'lowest',V[:,1].min().round(1),'solid',len(q['solid']))
pickle.dump(O,open('out.pkl','wb'))
