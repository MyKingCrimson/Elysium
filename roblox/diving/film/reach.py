"""How near the diver's head, body and arms come to the chest and the clam while taking a find (studs). python3 reach.py LUAU MOVEMENT_ROBLOX_DIR"""
import json,subprocess,numpy as np,sys
import pathlib
HERE=pathlib.Path(__file__).resolve().parent;sys.path.insert(0,str(HERE.parent/'model'))
R=str(HERE/'run.py')
r=subprocess.run(['python3',R,sys.argv[1],sys.argv[2],str(HERE/'reach.luau')],capture_output=True,text=True)
try:F=json.loads(r.stdout)
except Exception:print(r.stdout[-500:],r.stderr[-800:]);raise
N="R W N RS RE RW LS LE LW RH RK RA LH LK LA".split()
B=dict(R=((0,0,0),(.95,.42,.5)),W=((0,.08,0),(.95,.85,.5)),N=((0,0,0),(.65,.68,.65)),RW=((0,0,0),(.5,.15,.5)),LW=((0,0,0),(.5,.15,.5)))
for k in('RS','LS','RH','LH','RK','LK'):B[k]=((0,0,0),(.5,.6,.5))
for k in('RE','LE'):B[k]=((0,.1,0),(.5,.6,.5))
for k in('RA','LA'):B[k]=((0,0,0),(.5,.15,.5))
def rot(q):
  w,x,y,z=q;return np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]])
import finds,kit
def pts(L):
  P=np.concatenate([np.asarray(m.P).reshape(-1,3) for m in L]).reshape(-1,3,3);o=[]
  for u in np.linspace(0,1,7):
    for v in np.linspace(0,1-u,6):o.append(P[:,0]*(1-u-v)+P[:,1]*u+P[:,2]*v)
  return np.concatenate(o)
rng=np.random.default_rng(0)
sets={'chest':(pts([m for m in finds.chest()]),0.,np.array([0,1.95,-.0])),'clam':(pts(finds.clam()),0.,np.array([0,2.07,-.69]))}
# find at (0,-44,0); diver faces -z, so thing's front (-z) must look to +z : turn pi
for l in(0,1):
  f=[x for x in F if x['l']==l][-1]['b'];C=np.array([-0.,-44,0])
  g=lambda k:np.array(f[N.index(k)*7:N.index(k)*7+3])-C
  print('lift',l,{k:[round(x,2) for x in g(k)] for k in('R','N','RS','RW','LW','RA','LA')})
  for nm,(P,yaw,at) in sets.items():
    a=np.pi+yaw;M=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]]);Q=(P@M.T)-(at if nm=='x' else M@np.array([at[0],0,at[2]])+np.array([0,at[1],0]))
    h={}
    for fr in [x['b'] for x in F if x['l']==l]:
     for i,k in enumerate(N):
      c,s=B[k];m=rot(fr[i*7+3:i*7+7]);L=(Q-(np.array(fr[i*7:i*7+3])-C))@m-np.array(c);d=np.linalg.norm(np.maximum(abs(L)-np.array(s),0),axis=1);h[k]=min(h.get(k,9),d.min())
    print('  ',nm,{k:round(float(v),2) for k,v in h.items() if v<.35})
