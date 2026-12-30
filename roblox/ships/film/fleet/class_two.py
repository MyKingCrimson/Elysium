"""The first sheet of class two: outlines on one scale, colours and home ports, no finished pictures. python3 class_two.py, after `finish.py ~/w/c2 cutter,lifter,cog,longship` and a link ~/w/film/c2. Fonts in /tmp/fonts."""
import json,subprocess,os
from PIL import Image,ImageDraw,ImageFont
import numpy as np
os.environ['NODE_PATH']=subprocess.check_output(['npm','root','-g'],text=True).strip(); os.chdir('/root/w/film')
lin=lambda h,k=1.25:[round(((int(h[i:i+2],16)/255)**2.2)*k*1.5,3) for i in (1,3,5)]
S=[('cutter','Storm cutter','StormWall','Scouting. The fastest small ship, with one bow.',{'HullPaint':'#8f9aa3','HullTrim':'#e0a52c','Copper':'#5fa58c','Sail':'#e3a92f','Roof':'#5fa58c'},'Storm grey hull, warning-yellow sails, copper gone green below the water.'),
 ('lifter','Twin-hulled lifter',"The Breaker's yards",'Salvage. She lifts wrecks between her two hulls.',{'HullPaint':'#b5653a','HullTrim':'#4c4a49','Sail':'#8d8378','Wreck':'#6f7f78'},'Rust-orange hulls, black iron edge, patched sails of brown cloth.'),
 ('cog','Orchard cog','Orchard harbours','Cargo. The largest hold for her size.',{'HullPaint':'#efe2bd','HullTrim':'#7fa335','Sail':'#86a83c','Roof':'#8a5230'},'Cream hull with an apple-green band, a green sail. The coaster turned about: same port, other ship.'),
 ('longship','Dalbry longship','Dalbry','Raids and rivers. Thirty oars, lands on any beach.',{'HullPaint':'#c98f4e','HullTrim':'#2c5f8f','Sail':'#3f7fb8','ShieldsB':'#4fa0e0','Shields':'#fff8ea'},'Honey-coloured oiled oak, fjord-blue sail, shields in cream and sea green.')]
def shot(k,items,cam,at,fov,w,h,out,**o):
    json.dump(dict(w=w,h=h,cam=cam,at=at,fov=fov,items=items,**o),open('/tmp/c.json','w')); subprocess.run(['node','bench.js',out,'/tmp/c.json'],check=True)
for k,*_,c,d in S:
    f=dict(file='c2/%s.glb'%k,at=[0,0,0],tint={a:lin(b,6 if 'Shield' in a else 3.4 if k=='lifter' and a=='Sail' else 1.25) for a,b in c.items()})
    shot(k,[f],[-190,46,-205],[0,33,-8],27,1400,900,'/tmp/c2_%s.jpg'%k,bg='#a9b4bd',floor=0,floorColor='#2f5f6b',reach=120)
    shot(k,[dict(file='c2/%s.glb'%k,at=[0,0,0])],[-900,36,0],[0,36,0],9.6,1100,820,'/tmp/o2_%s.jpg'%k,bg='#ffffff')
F=lambda n,s:ImageFont.truetype('/tmp/fonts/%s.ttf'%n,s)
W=2000;im=Image.new('RGB',(W,1950),(20,19,18));d=ImageDraw.Draw(im);INK=(232,224,208);SOFT=(206,202,192);MUTE=(158,160,156)
def wrap(t,f,w):
    o=['']
    for q in t.split():
        if d.textlength((o[-1]+' '+q).strip(),font=f)>w:o.append(q)
        else:o[-1]=(o[-1]+' '+q).strip()
    return o
for i,(k,n,port,line,c,col) in enumerate(S):
    a=np.asarray(Image.open('/tmp/o2_%s.jpg'%k).resize((495,369)).convert('L')).astype(float); m=(a<225)
    im.paste(Image.composite(Image.new('RGB',(495,369),(222,214,198)),Image.new('RGB',(495,369),(20,19,18)),Image.fromarray((m*255).astype('uint8'))),(i*500,20))
    x,y=(i%2)*1005,400+(i//2)*775; im.paste(Image.open('/tmp/c2_%s.jpg'%k).resize((995,640),Image.LANCZOS).crop((0,60,995,580)),(x,y)); y+=536
    d.text((x+16,y),n,INK,F('cinzel',36)); d.text((x+980-d.textlength(port,font=F('gelasio-semi',27)),y+8),port,MUTE,F('gelasio-semi',27)); y+=54
    d.text((x+16,y),line,SOFT,F('gelasio-it',26)); y+=40
    for l in wrap(col,F('gelasio',26),960): d.text((x+16,y),l,INK,F('gelasio',26)); y+=36
os.makedirs('/mnt/project-files/ships/fleet/class-2',exist_ok=True); im.save('/mnt/project-files/ships/fleet/class-2/1-outlines-and-colours.jpg',quality=92); im.resize((1400,1365)).save('/tmp/o.jpg')
