# the rails and shrouds of the ship models as ship-space points, for DeckStand.HOLDS
# holds.py SHIPS_MODEL_DIR skiff [coaster ...]   (SHIPS_MODEL_DIR = roblox/ships/model of the sailing branch)
import sys; sys.path.insert(0,sys.argv[1])
sys.dont_write_bytecode=True
import numpy as np, yard, fleet
rec=[]
o=yard.Ship.shrouds
def sh(self,at,top,z,n=4,gap=1.7,y=None,r=.12,steps=12,spread=0,up=.6,x0=0):
    for i in range(n):
        zz=z+i*gap; s=float(np.clip(zz/self.L,-1,1)); yy=y if y is not None else self.rail(s)
        p=(x0+self.inside(zz,min(yy,self.rail(s)-.1))+spread,yy,zz); q=at(top); rec.append((p,(q[0]+up,q[1],q[2]+.2)))
    return o(self,at,top,z,n,gap,y,r,steps,spread,up,x0)
yard.Ship.shrouds=sh
K=1.35
for n in sys.argv[2:]:
    rec.clear(); s=getattr(fleet,n)()
    print(n,'L',s.L,'places',{k:v for k,v in s.places.items()} if hasattr(s,'places') else '')
    for z in np.linspace(-s.L*.9,s.L*.95,13): print('  {%.2f, %.2f, %.2f}'%(z*K,s.inside(z,s.rail(z/s.L)-.02)*K,s.rail(z/s.L)*K),end='')
    print()
    for p,q in rec: print('  sh',[round(c*K,2) for c in p],[round(c*K,2) for c in q])
