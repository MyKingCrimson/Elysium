"""how does one get there?  trace.py <mine> "x,y,z" (mine studs) [n steps]"""
import sys,pickle,re,subprocess,os,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']
import add,spots
n,q=sys.argv[1:3]; k=int(sys.argv[3]) if len(sys.argv)>3 else 40
d=pickle.load(open('/tmp/sc/mines.pkl','rb')); O=d['extra']['origins'][n]; o=np.linalg.inv(O)
import fixes
if os.environ.get('FIX'): fixes.put(d)
air=0; f=f'/tmp/sc/{n}.first.bin'; L=[l for l in open('/tmp/sc/'+os.environ.get('LOG','f1.log'))]
w=(O@np.array([*map(float,q.split(',')),1]))[:3]
r=subprocess.run(['/tmp/sc/mwalk',f,'/tmp/sc/trace.res',os.environ.get('PULL','11'),os.environ.get('LOW','-1e9'),'/tmp/sc/tags.bin'],capture_output=True,text=True,env=dict(os.environ,TRACE='%f,%f,%f'%tuple(w))).stderr
last=None; c=0
for l in r.splitlines():
    if l[0:2]=='TR': print(l)
    if l[:2]!='T ': continue
    t=l.split(); p=(o@np.array([float(t[1]),float(t[2]),float(t[3]),1]))[:3]; nm=spots.label(d,int(t[6][2:])).split('.',1)[-1]
    if last is None or np.linalg.norm(p-last)>1.6 or nm!=lastn: print(np.round(p,1).tolist(),t[4],t[5],nm); c+=1; last=p; lastn=nm
    if c>k: break
