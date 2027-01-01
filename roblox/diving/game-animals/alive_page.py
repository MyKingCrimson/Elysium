"""python3 alive_page.py DIR OUT1 OUT2 : lays the stills of alive_sheet.py out on two pages"""
import sys; from PIL import Image,ImageDraw,ImageFont
D,A,B=sys.argv[1:4]; F=lambda s:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf',s); ink=(28,38,48); bg=(208,225,232)
K=[('cobbleshark','Cobble Shark','The Drowned Terraces'),('seal','Rime Seal','The White Grave'),('ray','Pearl Ray','The Pearl Gardens'),('thresher','Storm Thresher','The Toll Fleet'),('saltdrake','Salt-drake','The Broken Jaeger'),('viper','Offering Viper','The Offering Floor'),('whale','Dwarf Whale','Open water'),('kraken','Lesser Kraken','The Wine Barge'),('caskbreaker','Cask-breaker','The Drowned Press')]
h=270; w=420; S=Image.new('RGB',(190+w*8+30,70+h*9),bg); d=ImageDraw.Draw(S); d.text((200,18),'before: one swing, in step, always the same bow',font=F(28),fill=ink); d.text((220+w*4,18),'now: pushes, glides, bends with its road, limbs follow late',font=F(28),fill=ink)
for i,(k,n,_) in enumerate(K):
    d.text((14,70+h*i+h//2-14),n.replace(' ','\n'),font=F(24),fill=ink)
    for j,v in enumerate(('old','new')):
        a=Image.open(f'{D}/{k}_{v}.jpg')
        for m in range(4): S.paste(a.crop((560*m,0,560*m+560,360)).resize((w,h)),(190+j*(w*4+30)+w*m,70+h*i))
d.line((190+w*4+15,60,190+w*4+15,S.height-10),fill=(150,170,180),width=3); S.save(A,quality=90)
R=Image.new('RGB',(3000,1980),bg); d=ImageDraw.Draw(R)
for i,(k,n,p) in enumerate(K): x,y=1000*(i%3),660*(i//3); R.paste(Image.open(f'{D}/{k}_road.png').convert('RGB'),(x,y)); d.text((x+24,y+18),f'{n}, {p}',font=F(28),fill=ink)
R.save(B,quality=90)
