"""Grape clusters, grape bushes and berry bushes, each one mesh of fruit: adds GrapeCluster1-4, GrapeBush1-3, BerryBush1-2 to out.pkl. Run after shade.py, before export.py."""
import sys,os,pickle,json,numpy as np
sys.path.insert(0,'/tmp/t5');os.chdir('/tmp/t5');import tree
O=pickle.load(open('/tmp/vi/out.pkl','rb'));[O.pop(n) for n in list(O) if n.startswith(('GrapeCl','GrapeBu','BerryBu'))];r=np.random.default_rng(4);LIST={};LV=('near','mid','far')
def join(Q):
    o=0;F=[]
    for m in Q:F.append(m['F']+o);o+=len(m['V'])
    return {**{k:np.concatenate([m[k] for m in Q]) for k in('V','N','U')},'F':np.concatenate(F)}
def at(m,s,p,a=0):c,q=np.cos(a),np.sin(a);R=np.array([[c,0,-q],[0,1,0],[q,0,c]]);return dict(V=m['V']@R*s+p,N=m['N']@R,U=m['U'],F=m['F'])
def bush(name,src,w,fr,n,s0):
    L={l:tree.make(src,i)[0] for i,l in enumerate(LV)};k=w/np.ptp(L['near'][0][:,0]);V=L['mid'][0]*k;c=V.mean(0);d=np.linalg.norm((V-c)/[1,.8,1],axis=1);ok=np.where((d>np.quantile(d,.5))&(V[:,1]>1.6)&(V[:,1]<V[:,1].max()*(.74 if 'Grape' in name else .95)))[0];pts=[];LIST[name]=dict(bush=src,scale=round(float(k),3))
    for j in r.permutation(ok):
        if all(np.linalg.norm(V[j]-V[q])>w*.15 for q in pts):pts.append(j)
        if len(pts)>=n:break
    Q={l:[] for l in LV}
    for i,j in enumerate(pts):
        f=fr[int(r.integers(len(fr)))];s=float(r.uniform(*s0));a=V[j]-c;a/=np.linalg.norm(a);p=V[j]+a*[.5,.1,.5]+[0,(.25,.1)['Berry' in name],0]
        for l in LV:
            if l=='far' and i%2:continue
            Q[l].append(at(O[f]['mid' if l=='near' and i%2 and 'Grape' in name else l]['Paint'],s,p,i*2.1))
    O[name]={l:dict(bush=dict(V=L[l][0]*k-[0,.35,0],N=L[l][1],U=L[l][2],F=L[l][3]),Paint=join(Q[l])) for l in LV}
G=['Grapes1','Grapes2','Grapes3','Grapes1','GrapesGreen']
bush('GrapeBush1','Bush1',8,G,14,(.75,1.1));bush('GrapeBush2','Thicket1',13,G,22,(.8,1.2));bush('GrapeBush3','Bush2',7,G,12,(.75,1.05));bush('BerryBush1','Bush2',6.5,['BerryRed','BerryRed2','BerryRed','BerryBlue'],14,(.9,1.4));bush('BerryBush2','Thicket2',9,['BerryRed','BerryRed','BerryRed2'],20,(.9,1.4))
LEAF=O['VineHang1']
def cluster(name,kinds,seed):                          # bunches one over the other on a short runner, leaves at the top
    r=np.random.default_rng(seed);Q={l:[] for l in LV};n=len(kinds);H=.62*n
    for i,f in enumerate(kinds):
        a=i*2.4+r.uniform(-.4,.4);y=-.25-H*(i/(n-1))**1.15+r.uniform(-.15,.1);q=(.75,.55)[i==n-1]*r.uniform(.8,1.1)*(1-.35*i/n);p=np.array([np.cos(a)*q,y,np.sin(a)*q]);s=r.uniform(.82,1.12)*(1-.12*i/n)
        for l in LV:
            if l=='far' and i%2 and n>4:continue
            Q[l].append(at(O[f]['near' if l=='near' and i in(1,n-1) else 'mid' if l=='near' else l if l=='far' or i<3 else 'far']['Paint'],s,p,a))
    m=LEAF['near']['leaves_plane'];F=m['F'];C=m['V'][F].mean(1);o={l:{'Paint':join(Q[l])} for l in LV};k=len(F)//2
    for l,w in zip(LV,(9,5,2)):                        # leaves: the vine's own cards, gathered at the top
        V=[];N=[];U=[];T=[];t=0
        for i in range(w):
            f=F[2*(i*3%k):2*(i*3%k)+2];ix,g=np.unique(f,return_inverse=True);v=m['V'][ix];c=v.mean(0);a=i*2.4;e=np.array([np.cos(a)*.75,.1-.28*i*(9/w)**.5*.6,np.sin(a)*.75]);V.append((v-c)*(1,1.2,1.8)[LV.index(l)]+e);N.append(m['N'][ix]);U.append(m['U'][ix]);T.append(g.reshape(-1,3)+t);t+=len(ix)
        o[l]['leaves_plane']=dict(V=np.concatenate(V),N=np.concatenate(N),U=np.concatenate(U),F=np.concatenate(T))
    O[name]=o
cluster('GrapeCluster1',['Grapes1','Grapes3','Grapes2','Grapes1'],1);cluster('GrapeCluster2',['Grapes3','Grapes1','GrapesGreen','Grapes2','Grapes1'],2);cluster('GrapeCluster3',['GrapesGreen','GrapesGreen','Grapes2','GrapesGreen'],3);cluster('GrapeCluster4',['Grapes1','Grapes2','Grapes3','Grapes1','Grapes3','Grapes2'],4)
pickle.dump(O,open('/tmp/vi/out.pkl','wb'));json.dump(LIST,open('/tmp/vp/bushes.json','w'))
for n in O:
    if n.startswith(('GrapeCl','GrapeBu','BerryBu')):print(n,[sum(len(m['F']) for m in O[n][l].values()) for l in LV])
