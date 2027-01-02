import re,os,glob,collections
D='/tmp/r37/final/'; mods={}
for p in glob.glob(D+'*.lua'):
    f=os.path.basename(p)[:-4]
    if 'ackup' in f: continue
    mods.setdefault(f.split('.')[-1],[]).append((f,open(p,errors='replace').read()))
names=collections.Counter()
for k,v in list(mods.items()):
    for f,s in v:
        for m in re.finditer(r'local (\w+)(?:\s*:\s*\w+)?\s*=\s*require\(([^\n]*?)\)\s*(?:::\s*any)?\s*(?:\n|$|--|;)',s):
            x,e=m[1],m[2]; n=re.findall(r'WaitForChild\("(\w+)"|FindFirstChild\("(\w+)"|\.(\w+)$',e)
            if not n: continue
            n=[a for a in n[-1] if a][0]
            if n not in mods or len(mods[n])!=1: continue
            src=mods[n][0][1]
            for mem in set(re.findall(r'(?<![\w.:"])'+x+r'[.:](\w+)\s*\(',s)):
                if not re.search(r'\b'+mem+r'\b',src): print(f,'->',n+'.'+mem)
