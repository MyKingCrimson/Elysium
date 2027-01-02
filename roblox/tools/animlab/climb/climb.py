"""python3 climb.py SITE X Z R CLIENT PARKOUR [SCALE] [n=60] [only=name] [trace=i]: the real ParkourClient against real shapes"""
import sys,os,subprocess,pickle,numpy as np,collections,re
sys.path.insert(0,'/tmp/w');import site as _;import importlib.util
sp=importlib.util.spec_from_file_location('site_',"/tmp/w/site.py");S=importlib.util.module_from_spec(sp);sp.loader.exec_module(S)
W=S.W;B=S.B;paths=S.paths
_pl={}
def pl(i):
    if i not in _pl: _pl[i]=S.planes(W[i][3])
    return _pl[i]
def top(ids,x,z,ymax=1e9):
    """highest solid top under (x,z) below ymax -> (y,id,normal y)"""
    b=(-1e9,None,0)
    for i in ids.get((int(x//8),int(z//8)),()):
        if not(B['lo'][i,0]<=x<=B['hi'][i,0] and B['lo'][i,2]<=z<=B['hi'][i,2]): continue
        q=pl(i)
        if q is None: continue
        up=q[:,1]>1e-6;dn=q[:,1]<-1e-6;fl=~up&~dn
        h=q[:,3]-q[:,0]*x-q[:,2]*z
        if (h[fl]<0).any(): continue
        t=h[up]/q[up,1];lo=(h[dn]/q[dn,1]).max() if dn.any() else -1e9
        if len(t)==0: continue
        k=t.argmin();y=t[k]
        if y<lo or y>ymax: continue
        if y>b[0]: b=(y,i,q[up][k,1])
    return b
def starts(x,z,r,n,only,seed=1,hmin=2,hmax=70):
    rng=np.random.default_rng(seed);out=[];per=collections.Counter()
    near=np.where((B['hi'][:,0]>x-r)&(B['lo'][:,0]<x+r)&(B['hi'][:,2]>z-r)&(B['lo'][:,2]<z+r)&(B['hi'][:,1]>S.YLO)&(B['lo'][:,1]<S.YHI))[0]
    near=[i for i in near if not re.match('CityShellBarrier|Stop|Water',paths[W[i][1]].split('.')[-1])]
    cells=collections.defaultdict(list)
    for i in near:
        for cx in range(int(max(B['lo'][i,0],x-r-20)//8),int(min(B['hi'][i,0],x+r+20)//8)+1):
            for cz in range(int(max(B['lo'][i,2],z-r-20)//8),int(min(B['hi'][i,2],z+r+20)//8)+1): cells[cx,cz].append(i)
    near=cells
    t=0
    while len(out)<n and t<n*400:
        t+=1;px,pz=x+rng.uniform(-r*.8,r*.8),z+rng.uniform(-r*.8,r*.8);a=rng.uniform(0,6.283);d=np.array([np.cos(a),np.sin(a)])
        y0,i0,n0=top(near,px,pz)
        if i0 is None or n0<.8 or y0<WATER: continue
        # free where it stands
        prev=y0;hit=None
        for k in range(1,9):
            y,i,ny=top(near,px+d[0]*k,pz+d[1]*k)
            if y-prev>hmin: hit=(k,y,i);break
            if y<prev-3: break
            prev=y
        if not hit or hit[0]<3: continue
        k=hit[0];ys=[top(near,px+d[0]*(k+e),pz+d[1]*(k+e)) for e in(.5,1.5,2.5)];y,i,ny=max(ys,key=lambda t:t[0]);h=min(q[0] for q in ys)-y0
        if h>hmax or h<hmin: continue
        nm=paths[W[i][1]].split('.');nm='/'.join(nm[-2:])
        if only and not re.search(only,nm): continue
        if per[nm]>=max(4,n//5): continue
        per[nm]+=1;out.append((px,y0,pz,d[0],d[1],y0+h,6+h/6,nm))
    return out
WATER=66
if __name__=='__main__':
    a=[q for q in sys.argv[1:] if '=' not in q];o=dict(q.split('=') for q in sys.argv[1:] if '=' in q)
    name,x,z,r=a[0],*map(float,a[1:4]);cl,pk=a[4],a[5];sc=a[6] if len(a)>6 else None
    if 'deep' in o: S.YLO,S.YHI=-7000,-900
    WATER=float(o.get('water',66));S.dump(name,x,z,r+30)
    st=starts(x,z,r,int(o.get('n',60)),o.get('only'),int(o.get('seed',1)))
    if 'trace' in o: st=[st[int(o['trace'])-1]];print(st)
    f='/tmp/w/climb/run_%s_%d.luau'%(name,os.getpid())
    L=lambda s:'{'+','.join('%.3f'%v if not isinstance(v,str) else '"%s"'%v for v in s)+'}'
    body=open('/home/user/Elysium/roblox/tools/animlab/shim.luau').read().replace('--!nocheck','')
    src='--!nocheck\n--!optimize 2\n'+"do end\n"+'local WORLD=(function()\n'+open('/tmp/w/climb/%s.lua'%name).read()+'\nend)()\nlocal STARTS={'+',\n'.join(map(L,st))+'}\nlocal TRACE=%s\n'%('true' if 'trace' in o else 'false')
    g=lambda n,p:'local function %s()\n%s\nend\n'%(n,re.sub(r'^--!strict.*$','',open(p).read(),flags=re.M)) if p else 'local %s=nil\n'%n
    src+='local POCKETS=%s\n'%('{%f,%f,%f,%f}'%(x,z,r*.9,WATER) if 'pockets' in o else 'nil')
    src+='(function()\n'+body+'\nend)()\n'+g('SRC_PARKOUR',pk)+g('SRC_SCALE',sc)+g('SRC_CLIENT',cl)+open('/tmp/w/climb/sim.luau').read()
    open(f,'w').write(src)
    r_=subprocess.run(['/tmp/w/luau/luau','--codegen',f],capture_output=True,text=True,timeout=500)
    out=r_.stdout;
    if r_.returncode or 'trace' in o: print(out if os.environ.get('FULL') else out[-6000:],r_.stderr[-1500:])
    print('\n'.join(l for l in out.splitlines() if l.startswith('POCKET')))
    g_=collections.defaultdict(list);rows=[l.split('\t') for l in out.splitlines() if l.startswith('R\t')];np_=sum(q[2]=='past' for q in rows);rows=[q for q in rows if q[2]!='past']
    for q in rows: g_[q[5]].append(q)
    b=lambda h:'2-5' if h<5 else '5-10' if h<10 else '10-17' if h<17 else '17-30' if h<30 else '30+'
    H=collections.defaultdict(lambda:[0,0])
    for q in rows: k=b(float(q[4]));H[k][0]+=q[2]!='no';H[k][1]+=1
    print('walked past',np_,'| by height',{k:'%d/%d'%tuple(v) for k,v in sorted(H.items())},'all %d/%d'%(sum(q[2]!='no' for q in rows),len(rows)),'largest step',max(float(q[6]) for q in rows) if rows else '')
    for k,v in sorted(g_.items(),key=lambda t:-len(t[1])): print('%2d/%2d'%(sum(q[2]!='no' for q in v),len(v)),k,'fails:',[(q[1],q[3]+' of '+q[4],q[7]) for q in v if q[2]=='no'][:4])
    os.remove(f) if 'keep' not in o else None
