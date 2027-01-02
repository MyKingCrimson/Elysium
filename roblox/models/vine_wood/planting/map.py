"""The whole planted wood from above: fin/map.jpg"""
import json,pickle,numpy as np
from PIL import Image,ImageDraw
W=pickle.load(open('/tmp/vp/wood2.pkl','rb'));L=json.load(open('/tmp/vp/lay2.json'));PC=json.load(open('/tmp/vp/pieces.json'));c=lambda x,z:((x+9200)*.5,(z-2400)*.5)
im=Image.new('RGB',(1540,1420),(70,74,52));d=ImageDraw.Draw(im);I=Image.fromarray((np.array(L['depth']).T*255).astype('uint8')).resize((1465,1365));im.paste(Image.new('RGB',I.size,(64,40,36)),(40,20),I)
for p in W['PATH']:
    x,_,z=p['c'];a,_,b=p['s'];m=p['m'];u=np.array([m[0][0],m[2][0]]);v=np.array([m[0][2],m[2][2]])
    if max(a,b)<400:d.polygon([c(*(np.array([x,z])+u*i*a/2+v*j*b/2)) for i,j in((-1,-1),(1,-1),(1,1),(-1,1))],fill=(150,120,84))
for p in L['plants']:
    if p[0].startswith(('RedM','Grape','Berry')):d.point(c(p[1],p[3]),fill=(190,40,48) if p[0][0] in 'RB' else (160,100,235))
for q in W['SPANS']:d.line([c(q[0],q[2]),c(q[3],q[5])],fill=(120,230,110),width=2)
for t in W['T2']:x,y=c(t['foot'][0],t['foot'][2]);d.ellipse((x-3,y-3,x+3,y+3),fill=(150,190,90) if 'Red' not in t['n'] else (196,92,60))
for n,x,y,z,*_ in PC:
    x,y=c(x,z)
    if n.startswith('Broken'):d.rectangle((x-2,y-2,x+2,y+2),fill=(225,225,225))
    if n in('TreeHouse1','TreeHouse2','OldGate'):d.ellipse((x-9,y-9,x+9,y+9),outline=(255,210,60),width=4)
im.save('/tmp/vp/fin/map.jpg',quality=90)
