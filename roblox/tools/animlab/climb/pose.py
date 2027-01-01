"""pose.py OUT.json SITE X Z R TRY WEAPON [k=v] : track from climb.py, frames with the climbing pose, rock triangles"""
import sys,subprocess,json,re,runpy,numpy as np,os
from scipy.spatial import ConvexHull
sys.path.insert(0,'/tmp/w')
L='/home/user/Elysium/roblox/tools/animlab/'
out,site,x,z,r,i,wp=sys.argv[1:8];kv=sys.argv[8:]
t=subprocess.run(['python3','/tmp/w/climb.py',site+'t',x,z,r,'/tmp/w/climb/PC2.lua','/tmp/w/climb/PK2.lua','/tmp/w/climb/WS.lua','trace='+i,*kv],capture_output=True,text=True,cwd='/tmp/w',env={**os.environ,'FULL':'1'}).stdout
tr=[l[6:] for l in t.splitlines() if l.startswith('TRACK')];print(len(tr),'frames',re.findall(r'all \d+/\d+',t))
sim=open('/tmp/w/climb/sim.luau').read()
ray=sim[sim.index('local GRID'):sim.index('-- push a ball')]
mod=lambda p:open(p).read().replace('--!strict','')
src='BOX='+__import__('box').box(sys.argv[7])+'\nlocal WORLD=(function()\n'+open('/tmp/w/climb/%st.lua'%site).read()+'\nend)()\ndo local V3=Vector3.new\n'+ray+'\nRAY=raycast end\nTRACK={\n'+'\n'.join(tr)+'\n}\nMODS.ScalePose=function()\n'+mod('/home/user/Elysium/roblox/src/shared/ScalePose.lua').replace('return ScalePose','ScalePose.probe=function(c) return bodies[c] and bodies[c].limbs end return ScalePose')+'\nend\n'+open(L+'climb/pose.luau').read()
open('/tmp/w/climb/ps.luau','w').write(src)
p=subprocess.run(['python3',L+'run.py','/tmp/w/luau/luau','/home/user/Elysium/roblox','/tmp/w/climb/ps.luau',wp],capture_output=True,text=True);o=p.stdout
print('\n'.join(l for l in o.splitlines() if l.startswith('W ')),p.stderr[-800:], '' if 'J[' in o else o[-800:])
fr=json.loads(o[o.index('\nJ[' if '\nJ[' in o else 'J[')+(2 if '\nJ[' in o else 1):])
a=[float(v) for v in re.findall(r'[-\d.]+',tr[0])[:3]];P0=np.array([a[0],a[1]-3,a[2]])
pts=np.array([[float(v) for v in re.findall(r'[-\d.]+',q)[:3]] for q in tr]);lo,hi=pts.min(0)-25,pts.max(0)+25
m=runpy.run_path('/tmp/w/climb.py',run_name='q');B,W=m['B'],m['W'];rock=[]
for j in np.where((B['lo']<hi).all(1)&(B['hi']>lo).all(1))[0]:
    v=W[j][3].astype(float)
    if W[j][2]>.9 and re.match('CityShell|Stop',m['paths'][W[j][1]].split('.')[-1]): continue
    try:h=ConvexHull(v)
    except Exception:continue
    c=v.mean(0);t3=[]
    for s in h.simplices:
        q=v[s]
        if np.dot(np.cross(q[1]-q[0],q[2]-q[0]),q[0]-c)<0:q=q[::-1]
        t3+=(q-P0).ravel().round(3).tolist()
    rock.append({'t':t3,'c':'#%02x%02x%02x'%tuple(int(k+(j*37%17)-8) for k in(128,122,110))})
json.dump({'weapon':wp if wp!='none' else '','frames':fr,'rock':rock,'looks':[[float(v) for v in re.findall(r'[-\d.]+',q)[3:5]] for q in tr]},open(out,'w'));print(len(rock),'rocks')
