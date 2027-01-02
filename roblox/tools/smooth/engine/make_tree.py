"""The things of a saved place the scripts may ask for, as a Luau text module for engine.luau.
python3 -I make_tree.py <place.rbxl> <folder of final scripts> <api.luau> <out.luau>
Left out: old copies kept in ServerStorage, and the built world (only its folders and the first pieces of each are kept)."""
import sys,os,re,struct,glob,math
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'))
import rbx,numpy as np
place,final,api,out=sys.argv[1:5]
p=rbx.Place(place)
OLD=re.compile(r'(Old|_Old|Before|Backup|Removed|BeforeR\d*|Out)$|^CityInstances$|^GrownBefore$|^MineImport$|^DebugPassBackup$')
API={}
for m in re.finditer(r'^\["(\w+)"\]=\{super=("(\w+)"|nil),made=\w+,p=\{(.*?)\},m=',open(api).read(),re.M):
    API[m[1]]=(m[3],dict(re.findall(r'\["(\w+)"\]=\{"((?:[^"\\]|\\.)*)"',m[4])))
def ptype(c,n):
    while c in API:
        if n in API[c][1]: return API[c][1][n]
        c=API[c][0]
keep=[]
roots=[r for r in p.kids.get(-1,[]) if r in p.cls]
WANT={'Workspace','ReplicatedStorage','ServerStorage','StarterPlayer','StarterGui','Lighting','ReplicatedFirst','SoundService','MaterialService','ServerScriptService','StarterPack','Teams','Players','TextChatService'}
def walk(r,depth,world):
    n=p.name.get(r,'');c=p.cls[r]
    if c in('LuaSourceContainer','Script','LocalScript','ModuleScript') : pass
    keep.append(r)
    ks=[k for k in p.kids.get(r,[]) if k in p.cls]
    if world and depth>=2:
        # the built world: folders and models whole down to depth 5, of loose pieces only six
        few=0;k2=[]
        for k in ks:
            if p.cls[k] in('Folder','Model','Configuration') and depth<6 and len(k2)<400: k2.append(k)
            elif few<6: k2.append(k);few+=1
        ks=k2
    for k in ks:
        if depth==0 and p.cls[r]=='ServerStorage' and OLD.search(p.name.get(k,'')): continue
        walk(k,depth+1,world or (p.cls[r]=='Workspace' and p.name.get(k)in('ElysiumMap','Below')))
sys.setrecursionlimit(10000)
for r in roots:
    if p.cls[r] in WANT: walk(r,0,False)
ids={r:i+1 for i,r in enumerate(keep)}
byc={}
for r in keep: byc.setdefault(p.cls[r],[]).append(r)
def f(x): x=float(x); return '0' if x==0 else ('%.6g'%x)
def esc(s): return s.replace('\\','\\\\').replace('\n','\\n').replace('\t','\\t').replace('\r','\\r').replace('\x1f','')
def attrs(b):
    o=[]
    if not b: return o
    n,=struct.unpack_from('<I',b,0);i=4
    def s_():
        nonlocal i
        l,=struct.unpack_from('<I',b,i);v=b[i+4:i+4+l].decode('utf8','replace');i+=4+l;return v
    def fl(k):
        nonlocal i
        v=struct.unpack_from('<%df'%k,b,i);i+=4*k;return v
    for _ in range(n):
        k=s_();t=b[i];i+=1
        if t==2:o.append((k,'s'+esc(s_())))
        elif t==3:o.append((k,'b%d'%b[i]));i+=1
        elif t==5:o.append((k,'n'+f(fl(1)[0])))
        elif t==6:o.append((k,'n%r'%struct.unpack_from('<d',b,i)[0]));i+=8
        elif t==0x0F:o.append((k,'k'+','.join(map(f,fl(3)))))
        elif t==0x10:o.append((k,'w'+','.join(map(f,fl(2)))))
        elif t==0x11:o.append((k,'v'+','.join(map(f,fl(3)))))
        elif t==0x14:
            P=fl(3);r=b[i];i+=1
            R=fl(9) if r==0 else tuple(rbx._basic(r).reshape(9))
            o.append((k,'c'+','.join(map(f,P+R))))
        elif t==0x09:o.append((k,'n0'));i+=8
        elif t==0x0A:i+=16
        elif t==0x0E:i+=4
        elif t==0x1B:fl(2)
        elif t==0x1C:fl(4)
        elif t==0x17:
            c,=struct.unpack_from('<I',b,i);i+=4+12*c
        elif t==0x19:
            c,=struct.unpack_from('<I',b,i);i+=4+20*c
        else: break
    return o
REN={'size':'Size','Color3uint8':'Color','formFactorRaw':None,'shape':'Shape','InitialSize':None,'Health_XML':'Health','MeshID':'MeshId'}
pr={r:[] for r in keep}
for c,rs in byc.items():
    refs=p.refs[c].tolist();pos={r:i for i,r in enumerate(refs)}
    for pn in p.props(c):
        if pn in('Name','Source','Tags','AttributesSerialize','ScriptGuid'): continue
        nm=REN.get(pn,pn)
        if nm is None: continue
        t=ptype(c,nm)
        if t is None:continue
        v=p.arr(c,pn)
        if v is None: continue
        for r in rs:
            x=v[pos[r]] if not isinstance(v,tuple) else (v[0][pos[r]],v[1][pos[r]])
            if t=='boolean': e='b%d'%bool(x)
            elif t.startswith('Enum.'): e='e%d'%int(x)
            elif t=='number': e='n'+f(x)
            elif t=='Vector3': e='v'+','.join(map(f,x))
            elif t=='Vector2': e='w'+','.join(map(f,x))
            elif t=='Color3': e='k'+','.join(map(f,x))
            elif t=='CFrame' and isinstance(x,tuple): e='c'+','.join(map(f,list(x[1])+list(x[0].reshape(9))))
            elif t in('string','ContentId'): e='s'+esc(x) if isinstance(x,str) else None
            elif isinstance(v,np.ndarray) and v.ndim==1 and ('undefined' in t or t in API):
                e='r%d'%ids[int(x)] if int(x) in ids else None
            else: e=None
            if e is not None: pr[r].append(nm+'='+e)
    at=p.arr(c,'AttributesSerialize')
    if at:
        for r in rs:
            for k,v in attrs(at[pos[r]]): pr[r].append('@'+esc(k)+'='+v)
    tg=p.arr(c,'Tags')
    if tg:
        for r in rs:
            for k in tg[pos[r]].split(b'\0'):
                if k: pr[r].append('#'+k.decode()+'=b1')
lines=[]
for r in keep: lines.append('\x1f'.join(['%d'%ids.get(p.parent.get(r),0),p.cls[r],esc(p.name.get(r,''))]+pr[r]))
# sources: the final set of scripts wins; those the place does not hold yet are added by path
have={}
for r in keep:
    if p.cls[r] in('Script','LocalScript','ModuleScript'): have[p.path(r)]=ids[r]
norm={k.replace(' ','_'):k for k in have}
src={}
kind=re.compile(r'^return\b',re.M)
paths={p.path(r):ids[r] for r in keep}
import json
idx=os.path.join(final,'_index.json');types={}
if os.path.exists(idx):
    j=json.load(open(idx))
    for e in (j if isinstance(j,list) else j.values()):
        if isinstance(e,dict) and 'path' in e: types[e['path']]=e.get('class')
nid=len(keep);added=[]
for g in sorted(glob.glob(final+'/*.lua'),key=len):
    pa=os.path.basename(g)[:-4];s=open(g,errors='replace').read()
    pa=norm.get(pa.replace(' ','_'),pa)
    if pa in have: src[have[pa]]=s;continue
    if pa.split('.')[0]not in WANT or any(OLD.search(x) for x in pa.split('.')[1:2]): continue
    bits=pa.split('.');cur='.'.join(bits[:1])
    for b in bits[1:-1]:
        nx=cur+'.'+b
        if nx not in paths:
            nid+=1;paths[nx]=nid;lines.append('\x1f'.join([str(paths[cur]),'Folder',b]))
        cur=nx
    nid+=1;t=types.get(pa) or('ModuleScript' if re.search(r'^return [^\n]',s,re.M) else 'LocalScript' if bits[0].startswith('Starter') else 'Script')
    lines.append('\x1f'.join([str(paths.get(cur,0)),t,bits[-1]]));paths[pa]=nid;have[pa]=nid;src[nid]=s;added.append((pa,t))
def long(s):
    n=0
    while ']'+'='*n+']' in s or s.endswith(']'+'='*n): n+=1
    return '['+'='*n+'[\n'+s+']'+'='*n+']'
with open(out,'w') as o:
    o.write('return {tree='+long('\n'.join(lines))+',src={\n')
    for i,s in src.items(): o.write('[%d]=%s,\n'%(i,long(s)))
    o.write('}}\n')
gone=[k for k,v in have.items() if v not in src]
print(len(lines),'things',len(src),'scripts',len(added),'new ones',len(gone),'without source',gone[:8]); print(added[:12])
