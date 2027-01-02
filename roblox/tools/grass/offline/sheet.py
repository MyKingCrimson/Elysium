from PIL import Image,ImageDraw,ImageFont
import glob
F=lambda s:ImageFont.truetype(next(iter(glob.glob('/usr/share/fonts/**/DejaVuSerif-Bold.ttf',recursive=True)+glob.glob('/usr/share/fonts/**/*Serif*.ttf',recursive=True)+glob.glob('/usr/share/fonts/**/*.ttf',recursive=True))),s)
N={'brew':('1-open-meadow','Open meadow west of Brewham'),'ves':('2-fields-by-vessina','Fields south of Vessina'),'edge':('3-woods-edge',"Edge of the Golden Wood"),'town':('4-town-lawn','Lawn between the houses of Hearthholm')}
import os
O='/mnt/project-files/grass-carpet/repair-2jan/look'; os.makedirs(O,exist_ok=True)
for s,(f,t) in N.items():
    im=Image.new('RGB',(2320,1990),(24,23,21)); d=ImageDraw.Draw(im); d.text((30,24),t,font=F(50),fill=(226,214,186))
    for i,(v,l) in enumerate((('today','Today'),('new','New'))):
        y=100+945*i; im.paste(Image.open(f'/tmp/q/i_{s}_{v}.jpg'),(0,y)); w=d.textlength(l,font=F(40)); d.rectangle((0,y,w+60,y+70),fill=(24,23,21)); d.text((30,y+10),l,font=F(40),fill=(236,226,200))
    im.paste(Image.open(f'/tmp/q/i_{s}_best.jpg').resize((680,382),Image.LANCZOS),(1620,170)); d.text((1620,112),'Best earlier (Dec 24)',font=F(34),fill=(236,226,200))
    y=1060
    for l in ('Drawn outside the game','from its own grass code.','Trees, houses and the lie','of the land are stand-ins.'): d.text((1620,y),l,font=F(30),fill=(170,162,144)); y+=46
    im.save(f'{O}/{f}.jpg',quality=90); im.resize((1160,995)).save(f'/tmp/q/m_{s}.jpg')
