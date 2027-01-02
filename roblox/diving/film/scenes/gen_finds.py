import re,json
s=open('/home/user/dive/roblox/diving/DiveSites.lua').read(); o={}
for b in re.split(r'\n\t\{',s[s.index('Sites.Sites = {'):])[1:]:
    m=re.search(r'model = "(\w+)"',b)
    if m: o[m[1]]=dict(floor=float(re.search(r'floor = (-?[\d.]+)',b)[1]),finds=[[k,*map(float,p.split(','))] for k,p in re.findall(r'f\("(\w+)", ([^)]*)\)',b)],eels=[list(map(float,e)) for e in re.findall(r'\{ x = ([-\d.]+), y = ([-\d.]+), z = ([-\d.]+), yaw = ([-\d.]+) \}',b)],air=[list(map(float,e)) for e in re.findall(r'\{ x = ([-\d.]+), y = ([-\d.]+), z = ([-\d.]+), r = ([-\d.]+) \}',b)])
open('/tmp/film/sites.json','w').write(json.dumps(o)); print({k:len(v['finds']) for k,v in o.items()})
