# add world boxes x0,x1,y0,y1,z0,z1 to a mine's lids
import sys,json,re,numpy as np; sys.path[:0]=['/tmp/sc','/tmp/w/stuck']; import add
n=sys.argv[1]; F=json.load(open('/tmp/sc/fix.json')); O=add.O[n]; inv=np.linalg.inv(O)
for b in sys.argv[2:]:
    x0,x1,y0,y1,z0,z1=map(float,b.split(',')); c=np.array([(x0+x1)/2,(y0+y1)/2,(z0+z1)/2,1]); s=np.abs(inv[:3,:3]@np.array([x1-x0,y1-y0,z1-z0])); F.setdefault(n,{}).setdefault('lids',[]).append([round(float(v),2) for v in (*(inv@c)[:3],*s)])
json.dump(F,open('/tmp/sc/fix.json','w')); print(n,len(F[n]['lids']))
