"""new weather on a drawn picture: python3 tune.py who view 'dict(fog=(..))' [colour gain in the darks]"""
import sys,re; sys.argv,A=sys.argv[:1],sys.argv[1:]
from dread import *
src=open('dread.py').read(); b=src[src.index(f"if who=='{A[0]}'"):]; i=b.index('c=dict('); n=0
for j in range(i+6,len(b)):
    n+={'(':1,')':-1}.get(b[j],0)
    if n==0: break
import labbu; hero=A[1]=='hero'; A8=[(17.6*math.cos(labbu.ang(i)),17.6*math.sin(labbu.ang(i)),3.3,3.3,4.5) for i in range(8)]
c=eval(b[i+2:j+1]); c.update(eval(A[2]) if len(A)>2 else {})
if A[1]=='face': c['exp']=c.get('exp',1.)*1.4
z=np.load(f'_raw_d_{A[0]}_{A[1]}.npz'); C=z['C'].astype('f4'); g=float(A[3]) if len(A)>3 else 1.
C=C*(1+(g-1)*np.exp(-C.max(-1)/.12))[...,None]
weather(f'/tmp/m/d_{A[0]}_{A[1]}.png',C,z['D'],z['R'].astype(float),z['pos'],float(z['lens']),c)
