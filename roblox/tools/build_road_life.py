"""Makes the golden road's life map (lanes, spots where people press coins) from the map's golden-road-line.json.

python3 build_road_life.py, then build_life_map.py gilded_path=<out>. Paths below."""
import json,math
d=json.load(open('/mnt/project-files/golden-road-heights-20261222T194147-73b3.json')); R={r['id']:r['points'] for r in d['roads']}
def cut(P,step=4):
    out=[P[0]]
    for i in range(1,len(P)-1):  # keep a point where the road bends or its slope changes, and at least every 60 studs
        a,b,c=out[-1],P[i],P[i+1]
        h=abs((math.atan2(c[2]-b[2],c[0]-b[0])-math.atan2(b[2]-a[2],b[0]-a[0])+math.pi)%(2*math.pi)-math.pi)
        g=math.hypot(b[0]-a[0],b[2]-a[2]); s=abs((c[1]-b[1])/max(math.hypot(c[0]-b[0],c[2]-b[2]),.1)-(b[1]-a[1])/max(g,.1))
        if g>=60 or (g>=10 and (h>.05 or s>.03)): out.append(b)
    return out+[P[-1]]
A=R['golden_astorre_aurumvale']; L=R['golden_aurumvale_lumengard']; V=R['golden_crossroads_vessina']
x=min(range(len(L)),key=lambda i:math.hypot(L[i][0]-V[0][0],L[i][2]-V[0][2])); assert all(p[1] is not None for p in A+L+V)
def at(P,s,off):
    t=0
    for a,b in zip(P,P[1:]):
        g=math.hypot(b[0]-a[0],b[2]-a[2])
        if t+g>=s:
            k=(s-t)/g; dx,dz=(b[0]-a[0])/g,(b[2]-a[2])/g
            q=[a[0]+(b[0]-a[0])*k-dz*off,a[1]+(b[1]-a[1])*k,a[2]+(b[2]-a[2])*k+dx*off]
            # they kneel at the side and face the middle: direction to the middle = (dz,-dx)*sign
            fx,fz=dz*math.copysign(1,off),-dx*math.copysign(1,off); return q,math.degrees(math.atan2(-fx,-fz))
        t+=g
spots=[]
def spot(i,P,s,off):
    q,f=at(P,s,off); spots.append(dict(id=i,x=round(q[0],1),y=round(q[1],1),z=round(q[2],1),facing=round(f)))
spot('astorre_gate',A,2,.1); length=lambda P:sum(math.hypot(b[0]-a[0],b[2]-a[2]) for a,b in zip(P,P[1:]))
spot('auramvale_north',A,length(A)-6,.1)
for i,(s,o) in enumerate(((700,7),(1650,-6.5),(2700,7.5),(3650,-7)),1): spot(f'astorre_{i}',A,s,o)
spot('auramvale_south',L,2,.1); spot('wall_1',L,2100,7); spot('wall_2',L,3300,-7); spot('wall_3',L,4300,7.5); spot('lumengard_gate',L,length(L)-6,.1); spot('vessina_1',V,520,6); spot('vessina_gate',V,length(V)-4,.1)
json.dump(dict(spots=spots,lanes=[cut(A),cut(L),cut(V)]),open('/tmp/scr/gilded_path-life.json','w'))
print(len(cut(A)),len(cut(L)),len(cut(V)))
