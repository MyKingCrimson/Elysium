"""Counts over the whole planted wood: plants within reach, hanging ends over the ground and over the path, bare spots. Prints random spots."""
import json,pickle,numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
L=json.load(open('lay1.json'));W=pickle.load(open('wood2.pkl','rb'));O=pickle.load(open('shapes.pkl','rb'));P=L['plants'];DE=np.array(L['depth']);PC=json.load(open('pieces.json'))
s=lambda A,x,z,a,b,st:nd.map_coordinates(A,[(np.atleast_1d(x)-a)/st,(np.atleast_1d(z)-b)/st],order=1,mode='nearest')
Y=lambda x,z:s(W['H'],x,z,W['X0'],W['Z0'],4);PD=lambda x,z:s(W['D'],x,z,W['X0'],W['Z0'],4);DP=lambda x,z:s(DE,x,z,-9120,2440,10)
A=np.array([[p[1],p[2],p[3],p[4],p[11],p[12]] for p in P]);nm=np.array([p[0] for p in P]);hk=np.array([p[13] for p in P]);see=A[:,4]*(.62+.38*(A[:,5]*7.31%1))
r=np.random.default_rng(20270102);S=[]
while len(S)<400:
    x,z=r.uniform(-9100,-6250),r.uniform(2500,5100)
    if DP(x,z)[0]>.5:S.append((x,z))
S=np.array(S);c=[];
for x,z in S:
    d=np.hypot(A[:,0]-x,A[:,2]-z);c.append((d<see).sum())
c=np.array(c);print('plants in reach: median',np.median(c),'95%',np.quantile(c,.95),'max',c.max(),'min',c.min())
low={};bot={n:min(m['V'][:,1].min() for m in O[n]['near'].values()) for n in set(nm)}
b=A[:,1]+A[:,3]*np.array([bot[n] for n in nm])-Y(A[:,0],A[:,2]);pd=PD(A[:,0],A[:,2])
for n in sorted(set(nm)):
    m=(nm==n)&(hk!=0)
    if m.any():print(n,m.sum(),'end above ground min/5%/median',b[m].min().round(1),np.quantile(b[m],.05).round(1),np.median(b[m]).round(1),'over path under 6:',(m&(pd<3)&(b<6)).sum(),'in ground',(m&(b<0)).sum())
m=(hk==0)&(pd<1.5);print('floor plants on the path',m.sum());T=np.array([t['foot'] for t in W['T2']]);k=np.array([t['k'] for t in W['T2']]);d,i=cKDTree(T[:,[0,2]]).query(A[:,[0,2]]);print('floor plants in trunks',((hk==0)&(d<1.6*k[i])).sum())
g=np.array([[p[1],p[3]] for p in PC]);print('pieces',len(PC),{n:sum(p[0]==n for p in PC) for n in sorted({p[0] for p in PC})})
print('hooks kinds',{h:int((hk==h).sum()) for h in set(hk)})
# trees with something on them
m=np.isin(nm,[n for n in set(nm) if n.startswith(('VineWrap','VineBundle','VineHang'))]);q=np.zeros(len(T));np.add.at(q,i[m&(d<14*k[i])],1);u=DP(T[:,0],T[:,2])>.5;print('trees with vines',(q[u]>0).mean().round(2))
for j in range(8):
    a=r.uniform(0,6.28);print('spot',j,S[j].round().tolist(),'look',(S[j]+70*np.array([np.cos(a),np.sin(a)])).round().tolist(),'trunk',round(float(np.hypot(*(T[:,[0,2]]-S[j]).T).min()),1),'path',PD(*S[j]).round(1)[0],'reach',c[j])
