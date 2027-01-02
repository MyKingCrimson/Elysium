import json,statistics as S,collections
b=json.load(open('/tmp/q/r3.json')); N="Clump1 Clump2 Clump3 Tuft1 Tuft2 Lawn1 Lawn2 Sward1 Sward2 Stand1 Stand2 Poppy PoppyFar Mullein MulleinFar Dock DockFar Bracken BrackenFar Bramble BrambleFar".split()
col=collections.defaultdict(list)
for s in('edge','town','brew','ves'):
    for p in json.load(open(f'/tmp/q/p_{s}_new.json'))['parts']: col[p[0]].append(p[16:19])
out={}
for n in N:
    a=b[n]; v=a['v']; w,h=a['size']; xs=[v[i::3] for i in range(3)]; lo=[min(x) for x in xs]; hi=[max(x) for x in xs]
    c=[S.median(q[i] for q in col[n]) for i in range(3)]
    V=[round(v[i]*(h if i%3==1 else w),4) for i in range(len(v))]
    out[n]=dict(v=V,n=a['n'],c=a['c'],col=c,w=(hi[0]-lo[0])*w,h=(hi[1]-lo[1])*h,d=(hi[2]-lo[2])*w,tris=a['tris'],cx=(hi[0]+lo[0])/2*w,cz=(hi[2]+lo[2])/2*w)
json.dump(out,open('/tmp/q/shapes.json','w'))
