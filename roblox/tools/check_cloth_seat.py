"""Where ClothWear lays every cloth: the seat of ClothShapeData against the bones, through a random import rotation and rounding."""
# Usage: PYTHONPATH=models/items:models/cloth python3 tools/check_cloth_seat.py cloth/ClothShapeData.lua (exit 1 when a cloth sits more than 0.02 studs off)
import re,sys,numpy as np,cloth_meshes as cm,panel_cloths,petal_cloths
S=lambda p:np.array((-p[0],p[2],p[1])); V=lambda t:np.array([float(k) for k in t.split(',')]); u=lambda v:v/np.linalg.norm(v)
rng=np.random.default_rng(1); worst=0
fm=lambda x,y:np.stack([x,y,np.cross(x,y)],1)
for l in open(sys.argv[1]):
    m=re.match(r'\s*(\w+) = \{ PinMid = Vector3.new\((.*?)\), Across = Vector3.new\((.*?)\), Up = Vector3.new\((.*?)\), Far = (\d+)',l)
    if not m: continue
    g=np.array(cm.sheet(m[1])['grid'],float); C=g.shape[1]; q=np.array([S(p) for p in g.reshape(-1,3)])
    R0=np.linalg.qr(rng.normal(size=(3,3)))[0]; R0*=np.sign(np.linalg.det(R0)); I=(q@R0.T+rng.normal(size=3))+rng.normal(size=q.shape)*2e-4
    a,b,c=I[0],I[int(m[5])-1],I[C]; x=u(b-a); y=a-c; y=u(y-x*y.dot(x)); seat=fm(x,y); mid=(a+b)/2; E=fm(V(m[3]),V(m[4]))
    out=(I-mid)@seat@E.T+V(m[2]); d=np.linalg.norm(out-q,axis=1).max(); worst=max(worst,d); print(f'{m[1]:18s} far {m[5]} off by {d:.4f}')
print("worst",round(worst,4)); sys.exit(1 if worst > 0.02 else 0)
