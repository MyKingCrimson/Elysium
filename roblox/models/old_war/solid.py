"""Does the simple collision agree with what one sees? Rays from above over walkable pieces, and a body (2 wide, 5.5 high) sent through the gates and up the stair."""
import bpy,pickle,numpy as np;from mathutils import Vector;from mathutils.bvhtree import BVHTree
O=pickle.load(open('out.pkl','rb'))
def boxes(S):
    V=[];F=[]
    for q in S:
        R=np.array(q['rows']);K=np.array([[i,j,k] for i in(-1,1) for j in(-1,1) for k in(-1,1)])*.5*q['size'];n=len(V)*8;V.append(K@R.T+q['at']);F+=[[a+n for a in f] for f in((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3))]
    return BVHTree.FromPolygons([Vector(v) for v in np.concatenate(V)],F)
def seen(ns):
    V=[];F=[];n=0
    for a in ns:
        for m in O[a]['near'].values():V.append(m['V']);F.append(m['F']+n);n+=len(m['V'])
    return BVHTree.FromPolygons([Vector(v) for v in np.concatenate(V)],np.concatenate(F).tolist())
top=lambda t,x,z,h=60:(lambda q:q[0][1] if q[0] else 0)(t.ray_cast(Vector((x,h,z)),Vector((0,-1,0))))
T=['TempleTerrace1','TempleStair1'];s,c=seen(T),boxes(sum((O[n]['solid'] for n in T),[]));D=[]
for x in np.arange(-22,22.1,1.1):
    for z in np.arange(-18,39,.7):D.append((x,z,top(s,x,z),top(c,x,z)))
D=np.array(D);e=D[:,3]-D[:,2];w=(abs(D[:,0])<6.5)&(D[:,1]>8);print('stair: solid minus seen',np.percentile(e[w],[0,5,50,95,100]).round(2));print('terrace and floor',np.percentile(e[~w],[0,5,50,95,100]).round(2));bad=D[(e<-1)|(e>1)];print('further than 1 stud',len(bad),'of',len(D));print(bad[:8].round(1))
# walking: the height never jumps by more than 1.2 on the way up and over the floor
for x in(-5,0,5):h=[top(c,x,z) for z in np.arange(40,-6,-.25)];print('way up x',x,'highest single step',np.diff(h).max().round(2),'ends at',round(h[-1],2))
def free(ns,x0,z0,z1,w=2,h=5.5):
    t=boxes(sum((O[n]['solid'] for n in ns),[]));return all(t.ray_cast(Vector((x0+dx,y,z0)),Vector((0,0,-1 if z1<z0 else 1)),abs(z1-z0))[0] is None for dx in np.linspace(-w/2,w/2,5) for y in np.linspace(.3,h,9))
for n in('Gate1','GateBroken1','WallLantern2','Shrine1'):print(n,'open along z at x=',[x for x in np.arange(-6,6.1,1) if free([n],x,9,-9)])
