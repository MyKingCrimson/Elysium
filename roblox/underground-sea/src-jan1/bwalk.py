import sys,math; sys.argv=['x']; sys.path[:0]=['/tmp/k','/tmp/m','/tmp/o1']
import bpy,bmesh,numpy as np; import bastion as B; from mathutils.bvhtree import BVHTree; from mathutils import Vector; from geo import V,unit
G=B.parts(); T=[]
for g in G: b=bmesh.new(); b.from_mesh(g.obj()); T.append((g.name,BVHTree.FromBMesh(b)))
s,S,R_,L_=B.sides(); f=lambda q,o:np.array([np.interp(q,s,(L_+S*o)[:,k]) for k in range(3)])
Hc=[g for g in G if g.name=='HiddenStair'][0]; c,N,a0,z0=Hc.top; W=[g for g in G if g.name=='RiftPlanks'][0].end
ways=dict(quay=[f(q,8)+V(0,0,6) for q in(98,106)],stair=[f(108+k*2.45,3.5)+V(0,0,6+1.5*k) for k in range(0,61,2)],
 floor=[f(108+147,3.5)+V(0,0,96),f(262,-9)+V(0,0,97),V(-20,-330,97),V(-100,-280,97),V(-130,-222,97),V(-100,-160,97),V(-70,-130,97),V(-57,-121,97),V(-56,-105,99.2),V(0,-104,99),V(0,-92,100)],
 planks=[f(172+k*8,4.6)+V(0,0,6.4) for k in range(200) if f(172+k*8,0)[1]<-118]+[W+V(0,0,.2),V(-20.5,-98,6.3),V(-20.5,-54,6.3),V(-46,-52,8.1),V(-62,-46,8.4)],
 ledge=[(lambda q:V(-math.cos(w)*q,70-math.sin(w)*.93*q,8.2))((lambda a:152+14*math.sin(a*3+1)+9*math.sin(a*5)-15)(math.pi+w)) for w in np.linspace(1.12,.36,9)]+[V(-122,26,8),V(-150,26,8),V(-168,26,8)],
 spiral=[V(c[0],c[1],0)+V(math.cos(a0+k*.36),math.sin(a0+k*.36),0)*6.8+V(0,0,z0+1.5*(k+1)) for k in range(N)],
 hall=[V(*(B.plan(56.5,43.5,40)[k]),104) for k in range(0,40,2)])
for nm,P in ways.items():
    bad={}; gap=[]; n=0; prev=None; jump=0
    for a,b in zip(P[:-1],P[1:]):
        for q in [a+(b-a)*k/max(1,int(np.linalg.norm(b-a)/3)) for k in range(max(1,int(np.linalg.norm(b-a)/3)))]:
            n+=1; h=[(x[3],k) for k,t in T for x in [t.ray_cast(Vector(q+V(0,0,3.4)),Vector((0,0,-1)))] if x[0] is not None]; d=min(h) if h else (99,'-'); y=q[2]+3.4-d[0]
            if abs(y-q[2])>1.8: gap.append(([round(float(v)) for v in q],round(y-q[2],1),d[1]))
            p=V(q[0],q[1],y if abs(y-q[2])<3 else q[2])
            for e in(2.9,4.9):
                for k,t in T:
                    x=t.find_nearest(Vector(p+V(0,0,e)),1.25)
                    if x[0] is not None: bad.setdefault(k,[]).append([round(float(v)) for v in p])
    print(nm,n,'| no floor',len(gap),gap[:5],'| in the way',{k:(len(v),v[:3]) for k,v in bad.items()})
