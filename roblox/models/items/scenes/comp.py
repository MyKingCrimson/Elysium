import sys; sys.path.insert(0,'/tmp/mg'); from post import finish
from PIL import Image,ImageDraw,ImageFont
import numpy as np,os
w=sys.argv[1]; XY=tuple(map(float,open('/tmp/mg/xy.txt').read().split()))
if w=='1': finish('/tmp/mg/s1','/tmp/mg/s1.jpg',(.035,.05,.09),26,75,.55,1.02,dust=260,floor=.75,contrast=1.2,sat=1.08,vign=.55)
if w=='3':
    finish('/tmp/mg/s3','/tmp/mg/s3.jpg',(.04,.05,.09),26,62,.4,1.15,dust=160,dustc=(1,.7,.45),contrast=1.12,sat=1.05,vign=.5,streaks=[(*XY,130,(5,2.6,.8),112,.62,.30),(*XY,60,(6,3.6,1.4),105,1.25,.20)],stars=[(*XY,.10,(1.0,.62,.25),9,1.1)],sparks=[(.27,.62,.1,-1,22,(2.0,.9,.3),.3,.2)])
if w=='2':
    p=[]
    for i in(1,2,3): finish(f'/tmp/mg/s2{i}',f'/tmp/mg/s2{i}.png',(.045,.045,.08),22,50,.5,1.25,dust=70,floor=.5,stars=[] if i<3 else [(.555,.655,.62,(.85,.5,1.25),17,1.0)],streaks=[] if i<3 else [(.555,.655,60,(2.6,1.7,3.6),90,1.2,.6)]); p.append(Image.open(f'/tmp/mg/s2{i}.png'))
    W=Image.new('RGB',(p[0].width*3+24,p[0].height),'#0c0b10'); [W.paste(q,(i*(q.width+12),0)) for i,q in enumerate(p)]; W.save('/tmp/mg/s2.jpg',quality=93)
