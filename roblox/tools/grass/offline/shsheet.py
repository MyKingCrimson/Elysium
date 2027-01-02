from PIL import Image,ImageDraw,ImageFont
import json,glob
A=json.load(open('/tmp/q/shapes.json')); P=glob.glob('/usr/share/fonts/**/DejaVuSerif-Bold.ttf',recursive=True)[0]; F=lambda s:ImageFont.truetype(P,s)
G=[('GRASSES','Clump1 Clump2 Clump3 Lawn1 Lawn2 Stand1 Stand2 Sward1 Sward2 Tuft1 Tuft2'.split(),4),('WILD FLOWERS AND PLANTS','Poppy PoppyFar Mullein MulleinFar Dock DockFar Bracken BrackenFar Bramble BrambleFar'.split(),4)]
T=dict(Clump1='Meadow tuft, first',Clump2='Meadow tuft, second',Clump3='Meadow tuft, third',Lawn1='Short lawn, first',Lawn2='Short lawn, second',Stand1='Tall seeding grass, first',Stand2='Tall seeding grass, second',Sward1='Thick ground cover, first',Sward2='Thick ground cover, second',Tuft1='Tuft for farther off, first',Tuft2='Tuft for farther off, second',Poppy='Poppy',PoppyFar='Poppy, farther off',Mullein='Mullein',MulleinFar='Mullein, farther off',Dock='Dock',DockFar='Dock, farther off',Bracken='Bracken fern',BrackenFar='Bracken fern, farther off',Bramble='Bramble',BrambleFar='Bramble, farther off')
W,H,M=560+200,470+64,16; C=4; BG=(24,23,21); rows=6
im=Image.new('RGB',(C*(W+M)+M,120+2*70+rows*(H+M)+10),BG); d=ImageDraw.Draw(im); d.text((M+6,26),'The 21 plant shapes',font=F(54),fill=(226,214,186))
d.text((im.width-M-6,46),'small picture: size beside a player. Drawn outside the game, in the colours the game gives them',font=F(26),fill=(170,162,144),anchor='ra')
y=120; k=0
for t,l,c in G:
    d.text((M+6,y+10),t,font=F(34),fill=(200,178,120)); y+=70
    for i,n in enumerate(l):
        k+=1; x=M+(i%c)*(W+M); yy=y+(i//c)*(H+M); im.paste(Image.open(f'/tmp/q/sh_{n}_big.jpg'),(x,yy)); s=Image.open(f'/tmp/q/sh_{n}_man.jpg'); im.paste(s.resize((192,192)),(x+W-192,yy))
        d.text((x+6,yy+480),f'{k}. {T[n]}',font=F(27),fill=(236,226,200))
    y+=((len(l)+c-1)//c)*(H+M)
im.save('/mnt/project-files/grass-carpet/repair-2jan/look/5-all-21-shapes.jpg',quality=91); im.resize((im.width//2,im.height//2)).save('/tmp/q/q.jpg')
