"""python3 walk_winch.py out.txt : walks the way from the gallery's mouth onto the cargo floor and off it at the stage; looks for holes in the walls."""
import sys,json,math,os
import numpy as np
J=json.load(open(os.path.dirname(os.path.abspath(__file__))+'/../src-jan1/res.json')); O=np.array([-12400,-3000,-2400.]); B=[]
for l in open(sys.argv[1]):
    if not l.startswith('P '): continue
    _,par,name,c,*n=l.split(); n=list(map(float,n))
    if c=='1': B.append((par,name,np.array(n[:3]),np.array(n[3:6])/2,np.array(n[6:]).reshape(3,3)))
P=np.array([b[2] for b in B]); H=np.array([b[3] for b in B]); Rm=np.array([b[4] for b in B])
def hit(p,d,far,skip=()): # slab test against every box: the nearest
    o=np.einsum('nji,nj->ni',Rm,p-P); v=np.einsum('nji,j->ni',Rm,d); v=np.where(abs(v)<1e-9,1e-9,v)
    a=(-H-o)/v; b=(H-o)/v; lo=np.minimum(a,b).max(1); hi=np.maximum(a,b).min(1); ok=(hi>=lo)&(hi>0)&(lo<far)&(lo>-1e-6)
    i=np.where(ok)[0]
    if not len(i): return None
    k=i[np.argmin(lo[i])]; return lo[k],B[k]
w=lambda x,y,z:O+np.array([x,z,-y]); D=np.array([0,-1,0.])
ca,cb=J['ca'],J['cb']; way=[(150,500)]+[(ca[0],ca[1])]+[(s[0]+J['head'][0]*(-3),s[1]+J['head'][1]*(-3)) for s in J['start'][:1]]+[tuple(J['start'][i][:2]) for i in range(1,7)]+[(cb[0],cb[1]),(-236,0),(-236,-50),(-236,-80),(-246,-88)]
z=360.; bad=0
for a,b in zip(way,way[1:]):
    a,b=np.array(a),np.array(b); L=np.linalg.norm(b-a); u=(b-a)/L; s=np.array([-u[1],u[0]])
    for t in np.arange(0,L,1.0):
        q=a+u*t; h=hit(w(*q,z+2.2),D,8)
        if not h: print('no floor at',q.round(1),round(z,2)); bad+=1; continue
        z=z+2.2-h[0]
        for hh in (2.4,4.8):
            for side in (-1,0,1):
                g=hit(w(*(q+s*side),z+hh),np.array([u[0],0,-u[1]]),1.6)
                if g: print('blocked at',q.round(1),'z',round(z,2),'by',g[1][0],g[1][1],g[1][2]-O); bad+=1
    print('walked to',b.round(1),'floor',round(z,2))
# holes: from the middle of every room, flat rays all round
for name,(x,y) in {'room A':ca[:2],'room B':cb[:2],'throat':(-236,0),'hall':(-225,-50),'hall back':(-246,-112)}.items():
    for hh in (1.5,4,7):
        miss=[d for d in range(0,360,3) if not hit(w(x,y,360+hh),np.array([math.cos(math.radians(d)),0,-math.sin(math.radians(d))]),150)]
        if miss: print(name,'height',hh,'open towards',miss)
print('trouble spots',bad)
