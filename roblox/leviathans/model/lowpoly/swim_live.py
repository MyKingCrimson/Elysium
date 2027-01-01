import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import numpy as np,os,json
from live import run
import bpy
from PIL import Image
R=run([26,29,32],'if f==0 then a:stage("measure",t) end if f==60*9 then a:stage("shadow",t) end if f==60*13 then a:stage("shadow",t) a.cruise=true a.asked="up" end',place='return 1500*math.sin(t/7),-t*330+2400,0',look='return vector.create(0,0,-90000)')
print([m for _,m,_ in R])
os.chdir('/tmp/g/o2'); sys.argv=['x','lotan','pre']
from pose import *; import film
heaven('#7f97a3','#1b2a33',(42,60),3,amb=.9); sun(70,-40,2.2,(.8,.92,1.)) if 'sun' in globals() else None
L=None; ims=[]; 
J=json.load(open('out/lotan/bones.json')); o=show('lotan',None,1/SC,gain=2.2); z=[np.load(f'out/lotan/{q.name.split(".")[0]}.npz') for q in o]; z=[{k:a[k] for k in a.files} for a in z]
for i,(t,m,D) in enumerate(R):
    al=[]
    for q,a in zip(o,z): P,N=bend(a,D); me=q.data; me.vertices.foreach_set('co',(P/SC).astype('f').ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update(); al.append(P/SC)
    al=np.concatenate(al); mid=(al.min(0)+al.max(0))/2
    print(al.min(0),al.max(0))
    shoot(f'/tmp/g/sw{i}.png',tuple(mid+np.array([10,-100,165])),tuple(mid),36,(960,540),8); ims.append(Image.open(f'/tmp/g/sw{i}.png').convert('RGB'))
s=Image.new('RGB',(960*3,540)); [s.paste(q,(960*i,0)) for i,q in enumerate(ims)]; s.save('/tmp/g/swim.jpg',quality=90)
