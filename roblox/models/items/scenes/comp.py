import sys; sys.path.insert(0,'/tmp/mg'); from post import finish
from PIL import Image,ImageDraw,ImageFont
import numpy as np,os
w=sys.argv[1]
if w=='1': finish('/tmp/mg/s1','/tmp/mg/s1.jpg',(.035,.05,.09),26,75,.55,1.02,dust=260,floor=.75,contrast=1.2,sat=1.08,vign=.55)
if w=='3':
    finish('/tmp/mg/s3','/tmp/mg/s3.jpg',(.05,.05,.075),24,60,.4,1.2,dust=200,dustc=(1,.7,.45),sparks=[(.655,.60,-.35,-1,150,(2.4,1.3,.45),.75,.13),(.37,.60,.1,-1,45,(2.0,.9,.3),.35,.22)])
if w=='2':
    p=[]
    for i in(1,2,3): finish(f'/tmp/mg/s2{i}',f'/tmp/mg/s2{i}.png',(.045,.045,.08),22,50,.5,1.25,dust=70,floor=.5,sparks=[] if i<3 else [(.56,.62,0,-1,150,(1.6,1.0,2.2),1.0,.5)]); p.append(Image.open(f'/tmp/mg/s2{i}.png'))
    W=Image.new('RGB',(p[0].width*3+24,p[0].height),'#0c0b10'); [W.paste(q,(i*(q.width+12),0)) for i,q in enumerate(p)]; W.save('/tmp/mg/s2.jpg',quality=93)
