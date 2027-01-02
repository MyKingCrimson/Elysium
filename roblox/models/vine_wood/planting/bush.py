"""Grape and berry bushes put together from the game's own bushes and the fruit of vine-1: no upload of their own. Adds GrapeBush1-3, BerryBush1-2 to shapes.pkl."""
import sys,os,pickle,numpy as np
sys.path.insert(0,'/tmp/t5');os.chdir('/tmp/t5');import tree
O=pickle.load(open('/tmp/vi/out.pkl','rb'));r=np.random.default_rng(4);LIST={}
def make(name,src,w,fr,n,s0):
    L={l:tree.make(src,i)[0] for l,i in(('near',0),('mid',1),('far',2))};k=w/np.ptp(L['near'][0][:,0]);V,N,U,F=L['mid'];V=V*k;c=V.mean(0);d=np.linalg.norm((V-c)/[1,.8,1],axis=1);ok=np.where((d>np.quantile(d,.5))&(V[:,1]>.9))[0];P=[];pts=[]
    for j in r.permutation(ok):
        if all(np.linalg.norm(V[j]-V[q])>w*.17 for q in pts):pts.append(j)
        if len(pts)>=n:break
    out={l:{'bush':dict(V=L[l][0]*k-[0,.35,0],N=L[l][1],U=L[l][2],F=L[l][3])} for l in L};LIST[name]=dict(bush=src,scale=round(float(k),3),fruit=[])
    for i,j in enumerate(pts):
        f=fr[int(r.integers(len(fr)))];s=float(r.uniform(*s0));a=(V[j]-c);a/=np.linalg.norm(a);at=V[j]+a*.3+[0,.1,0];LIST[name]['fruit'].append([f,*np.round(at,2).tolist(),round(s,2)])
        for l in('near','mid','far'):
            if l=='far' and i%2:continue
            m=O[f][l]['Paint'];out[l][f'Fruit{i}']=dict(V=m['V']*s+at,N=m['N'],U=m['U'],F=m['F'])
    for l in out:                                       # for the drawing: the fruit as one mesh
        q=[out[l].pop(k) for k in list(out[l]) if k!='bush'];o=0;Fs=[]
        for m in q:Fs.append(m['F']+o);o+=len(m['V'])
        out[l]['Paint']=dict(V=np.concatenate([m['V'] for m in q]),N=np.concatenate([m['N'] for m in q]),U=np.concatenate([m['U'] for m in q]),F=np.concatenate(Fs))
    O[name]=out
G=['Grapes1','Grapes2','Grapes3','Grapes1','GrapesGreen']
make('GrapeBush1','Bush1',8,G,11,(.7,1.05));make('GrapeBush2','Thicket1',13,G,16,(.75,1.15));make('GrapeBush3','Bush2',7,G,9,(.7,1.));make('BerryBush1','Bush2',6.5,['BerryRed','BerryRed2','BerryRed','BerryBlue'],14,(.9,1.4));make('BerryBush2','Thicket2',9,['BerryRed','BerryRed','BerryRed2'],20,(.9,1.4))
pickle.dump(O,open('/tmp/vp/shapes.pkl','wb'));import json;json.dump(LIST,open('/tmp/vp/bushes.json','w'))
pts={}
for n in('VineBow1','VineBow2','VineBow3'):             # tie points along each bow, in shares of the rope's box
    V=O[n]['near']['Paint']['V'];lo,hi=V.min(0),V.max(0);q=[]
    for f in np.linspace(.12,.88,{'VineBow1':5,'VineBow2':7,'VineBow3':9}[n]):x=lo[0]+f*(hi[0]-lo[0]);i=np.argsort(abs(V[:,0]-x))[:9];p=V[i].mean(0);q.append([round(float(v),3) for v in (p-(lo+hi)/2)/(hi-lo)])
    pts[n]=q
W=[[round(x,3),.5,z] for x in np.linspace(-.42,.42,7) for z in(-.5,.5)]
t=open('/tmp/vp/r0.lua').read();h=''.join('\t\t%s = { %s },\n'%(n,', '.join('{ "bow", %g, %g, %g }'%tuple(p) for p in q)) for n,q in pts.items())+'\t\tWoodWall = { %s },\n'%', '.join('{ "wall", %g, %g, %g }'%tuple(p) for p in W)
t=t.replace('\tHosts = {\n','\tHosts = {\n'+h,1).replace('Edge = 90','Edge = 110',1).replace('Outside = 40','Outside = 50',1)
add='''		{ Kinds = { "GrapeBush1", "GrapeBush2", "GrapeBush3" }, Cell = 12, Base = 0.07, Patch = 0.16, Scale = 30, Seed = 41, By = { Thicket = { 16, 0.9 }, Wall = { 9, 0.16 } }, Path = 4, Verge = { 15, 0.1 }, Size = { 0.8, 1.25 }, Room = 4, Clear = 2.2, Seen = 220 },
		{ Kinds = { "BerryBush1", "BerryBush2" }, Cell = 12, Base = 0.06, Patch = 0.14, Scale = 26, Seed = 47, By = { Thicket = { 20, 0.35 } }, Path = 3.5, Verge = { 12, 0.1 }, Size = { 0.8, 1.2 }, Room = 3.2, Clear = 2, Seen = 180 },
'''
t=t.replace('\tLayers = {\n','\tLayers = {\n'+add,1)
tail='''		{ Hook = "bow", Kinds = { "VineHang1", "VineHang2", "VineHang3" }, Share = 0.5, Most = 5, Size = { 0.7, 1.15 }, Seen = 180, Sway = 4 },
		{ Hook = "bow", Kinds = { "Grapes1", "Grapes2", "Grapes3", "GrapesGreen" }, Share = 0.6, Most = 5, Size = { 0.9, 1.3 }, Seen = 90, Sway = 3 },
		{ Hook = "wall", Kinds = { "VineHang1", "VineHang2", "VineHang3" }, Share = 0.35, Most = 5, Size = { 0.8, 1.1 }, Seen = 160 },
		{ Hook = "wall", Kinds = { "Grapes1", "Grapes2", "Grapes3" }, Share = 0.25, Most = 3, Size = { 0.9, 1.2 }, Seen = 90 },
'''
i=t.index('\t},\n\tBoost');t=t[:i]+tail+t[i:]
import pickle as pk;TH=pk.load(open('/tmp/vp/wood2.pkl','rb'))['THK'] if os.path.exists('/tmp/vp/wood2.pkl') else []
i=t.rindex('}');t=t[:i]+'\tThings = { Thicket = { %s } },\n}\n'%', '.join('{ %.0f, %.0f, 2, 2, 0 }'%q for q in TH)
open('/tmp/vp/r1.lua','w').write(t)
# ---- tie points on the trees: under the leaves of the lifted crown, in studs from the tree's foot at size 1 (here as shares of a box of 100) -------
import re
OAK=1.9;HOUSE=2.5
def points(b,lift):
    birch='Birch' in b
    if birch:import kinds;V=kinds.kind(b,1)['Leaves'][0][0]*[1,lift,1]
    else:V=tree.make(b,1)[0][0]+[0,14*(lift-1),0]
    q=[]
    for _ in range(900):
        a=r.uniform(0,6.283);d=(4 if birch else 7)+(9 if birch else 25)*r.random()**.7;x,z=np.cos(a)*d,np.sin(a)*d;n=V[np.hypot(V[:,0]-x,V[:,2]-z)<2.6]
        if len(n)<2:continue
        y=np.sort(n[:,1])[1]+.9
        if y>58:continue
        q.append((x,y,z))
    q=np.array(q);o=[int(r.integers(len(q)))]
    while len(o)<16:o.append(int(np.argmax(np.min(np.linalg.norm((q[:,None]-q[o][None])*[1,.6,1],axis=2),1))))
    return q[o]
HS={'':OAK,'House':HOUSE};lines='';KIND=['ForestOak%d'%i for i in range(1,8)]+['ForestBirch%d'%i for i in(1,2,3)]
for b in KIND:
    for pre,l in HS.items():
        if 'Birch' in b and pre:continue
        q=points(b,1.22 if 'Birch' in b else l);p=', '.join('{ "%s", %.3f, %.3f, %.3f }'%('top' if y>39 else 'bough' if y>31 else 'low',x/100,y/100,z/100) for x,y,z in q)
        if 'Oak' in b:p='{ "bark", 0, 0, 0, 0 }, '+p
        for red in(('','Red') if 'Oak' in b else ('',)):lines+=f'\t\tVine{pre}_{red}{b} = {{ {p} }},\n'
t=open('/tmp/vp/r1.lua').read();t=re.sub(r'\n\t\t(Red)?Forest(Oak|Birch)\d = [^\n]*','',t);t=t.replace('\tHosts = {\n','\tHosts = {\n'+lines,1)
a=t.index('\t\t{ Hook = "bark"');b_=t.index('\t\t{ Hook = "bow"')
t=t[:a]+'''		{ Hook = "bark", Kinds = { "VineWrap1", "VineWrap2" }, Share = 0.62, Most = 1, Size = { 1, 1.2 }, Seen = 260 },
		{ Hook = "top", Kinds = { "VineHang6", "VineHang7", "VineHang6", "VineHang7", "VineHang5" }, Share = 0.5, Most = 4, Size = { 0.85, 1.05 }, Seen = 260, Sway = 2 },
		{ Hook = "bough", Kinds = { "VineHang4", "VineHang5", "VineBundle1", "VineBundle2" }, Share = 0.5, Most = 4, Size = { 0.85, 1.1 }, Seen = 240, Sway = 2 },
		{ Hook = "low", Kinds = { "VineHang1", "VineHang2", "VineHang3", "VineBundle2" }, Share = 0.5, Most = 4, Size = { 0.85, 1.2 }, Seen = 180, Sway = 4 },
'''+t[b_:]
for a,b in(('Cell = 7.2, Base = -0.05','Cell = 7.2, Base = 0.16'),('Cell = 4.6, Base = -0.14','Cell = 4.6, Base = 0.02'),('Cell = 3.8, Base = -0.1,','Cell = 3.8, Base = 0.05,'),('Cell = 11, Base = 0.02','Cell = 9, Base = 0.12'),('Cell = 2, Base = -0.34','Cell = 2, Base = -0.17')):
    assert a in t,a;t=t.replace(a,b)
t=t.replace('\t\t{ Hook = "bow", Kinds = { "Grapes1"','\t\t{ Hook = "bow", Kinds = { "VineBlossom" }, Share = 0.35, Most = 3, Size = { 0.9, 1.3 }, Seen = 90 },\n\t\t{ Hook = "bow", Kinds = { "Grapes1"',1)
O_=pk.load(open('/tmp/vp/shapes.pkl','rb'));LONG={n:round(-min(float(m['V'][:,1].min()) for m in O_[n]['near'].values())+.05,1) for n in O_ if n.startswith(('VineHang','VineBundle','Grapes'))}
t=t.replace('\tLayers = {\n','\tLong = { '+', '.join('%s = %s'%q for q in LONG.items())+' }, -- studs each hangs down at size 1\n\tLayers = {\n',1).replace('{ Hook = "bark",','{ Hook = "bark", Grow = true,').replace('"VineHang3", "VineBundle2" }, Share','"VineHang3", "VineHang1", "VineBundle2" }, Share')
open('/tmp/vp/r1.lua','w').write(t)
