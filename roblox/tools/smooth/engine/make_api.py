"""Roblox's own list of classes, properties, methods and enums as one Luau table, from the npm package @rbxts/types.
python3 make_api.py <package/include> <out.luau>   (npm pack @rbxts/types; tar xzf)"""
import re,sys,json
I,out=sys.argv[1:3]
none,plug=[re.sub(r'/\*.*?\*/','',open(I+'/generated/%s.d.ts'%n).read(),flags=re.S) for n in('None','PluginSecurity')]
text=none
cls={}
for only,m in((t is plug,m) for t in(none,plug) for m in re.finditer(r'^interface (\w+)(?:<[^{\n]*?>)?(?: extends (?:Omit<)?(\w+)[^{\n]*)? \{\n(.*?)^\}',t,re.S|re.M)):
    c=cls.setdefault(m[1],{'super':None,'p':{},'m':{}})
    if m[2] and not(only and c['super']): c['super']=m[2]
    for l in m[3].split('\n'):
        l=l.strip().rstrip(';')
        f=re.match(r'(\w+)(?:<.*?>)?\(this: [^,)]+(?:, )?(.*)\): (.*)$',l)
        if f and only: continue
        if f: c['m'].setdefault(f[1],{'a':f[2],'r':f[3]}); continue
        g=re.match(r'(get|set) (\w+)\((?:value: (.*))?\)(?:: (.*))?$',l)
        if g:
            o=c['p'].get(g[2]); c['p'][g[2]]={'t':g[3] or g[4],'ro':(only or g[1]=='get') and (o is None or o['ro'])}; continue
        q=re.match(r'(readonly )?(\w+)\??: (.*)$',l)
        if q and not q[2].startswith('_nominal'): c['p'][q[2]]=c['p'].get(q[2]) or {'t':q[3],'ro':bool(q[1]) or only}   # a plugin may write these, a game script only read
def args(s):
    o=[];d=0;cur=''
    for ch in s:
        if ch in '<([{': d+=1
        if ch in '>)]}': d-=1
        if ch==',' and d==0: o.append(cur); cur=''
        else: cur+=ch
    if cur.strip(): o.append(cur)
    r=[]
    for a in o:
        m=re.match(r'\s*(\.\.\.)?(\w+)(\?)?: (.*)$',a,re.S)
        if m: r.append((m[4].strip(),bool(m[3] or 'undefined' in m[4]),bool(m[1])))
    return r

E={}
et=re.sub(r'/\*.*?\*/','',open(I+'/generated/enums.d.ts').read(),flags=re.S)
for m in re.finditer(r'export namespace (\w+) \{(.*?)^    \}',et,re.S|re.M):
    E[m[1]]=re.findall(r'interface (\w+) extends.*?Value: (-?\d+)',m[2],re.S)
creat=re.search(r'interface CreatableInstances \{(.*?)^\}',text,re.S|re.M)
made=set(re.findall(r'^\s*(\w+): ',creat[1],re.M)) if creat else set()
made|={"RemoteEvent","RemoteFunction","BindableEvent","BindableFunction","UnreliableRemoteEvent"}
q=json.dumps
with open(out,'w') as f:
    f.write('return {class={\n')
    for n,c in cls.items():
        f.write('[%s]={super=%s,made=%s,p={%s},m={%s}},\n'%(q(n),q(c['super']) if c['super'] else 'nil','true' if n in made else 'false',
            ','.join('[%s]={%s,%s}'%(q(k),q(v['t']),'true' if v['ro'] else 'false') for k,v in c['p'].items()),
            ','.join('[%s]={{%s},%s}'%(q(k),','.join('{%s,%s,%s}'%(q(t),str(o).lower(),str(v_).lower()) for t,o,v_ in args(v['a'])),q(v['r'])) for k,v in c['m'].items())))
    f.write('},enum={\n')
    for n,v in E.items(): f.write('[%s]={%s},\n'%(q(n),','.join('{%s,%s}'%(q(a),b) for a,b in v)))
    f.write('}}\n')
print(len(cls),'classes',len(E),'enums',len(made),'creatable')
