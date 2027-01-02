import json
from PIL import Image,ImageDraw,ImageFont
import sheet
D=json.load(open('colours.json'));from plants import ORDER
f=lambda s,b='-Bold':ImageFont.truetype(f'/usr/share/fonts/truetype/dejavu/DejaVuSerif{b}.ttf',s)
WHEN=dict(Duskrose='opens at night',LedgerLily='opens at night',Moonwrit='full moon only',BloomdustLily='early in each season')
pw,ph=700,448;iw=322;cw=pw+iw+6+26;rh=ph+92;C=3
def block(L,y):
    for i,n in enumerate(L):
        x=30+i%C*cw;Y=y+i//C*rh;S.paste(Image.open(f'p/{n}-a.png').convert('RGB').resize((pw,ph),3),(x,Y));S.paste(Image.open(f'p/{n}-b.png').convert('RGB').resize((iw,ph),3),(x+pw+6,Y))
        for t,xx in(('Today',x),('New',x+pw//2)):w=d.textlength(t,f(20));d.rectangle((xx,Y,xx+w+20,Y+32),fill=(26,24,22));d.text((xx+10,Y+4),t,font=f(20),fill=(240,228,204))
        d.text((x,Y+ph+6),D[n]['name'],font=f(28),fill=(240,228,204));q=D[n]['biome'];b=f"Alchemy {D[n]['level']}  ·  {q}"+(f"  ·  {WHEN[n]}" if n in WHEN and 'dusk' not in q and 'season' not in q and 'moon' not in q else '');d.text((x,Y+ph+42),b,font=f(20,''),fill=(170,160,142))
    return y+(len(L)+C-1)//C*rh
R=[n for n in ORDER if D[n]['rare']];A=[n for n in ORDER if not D[n]['rare']];H=120+50+5*rh+70+3*rh+10;S=Image.new('RGB',(30+C*cw,H),(26,24,22));d=ImageDraw.Draw(S)
d.text((30,22),'The 22 alchemy plants, today and new',font=f(48),fill=(240,228,204));d.text((30,84),'Left: both at the same size. Right: the new plant in its area\'s new grass, beside a player. Drawn outside the game.',font=f(22,''),fill=(170,160,142))
g=(214,178,98);d.text((30,128),'FLOWERS OF THE AREAS',font=f(26),fill=g);y=block(A,170);d.text((30,y+14),'RARE BLOOMS  (models only, their effects stay as they are)',font=f(26),fill=g);block(R,y+58)
S.save('1-all-22-today-and-new.jpg',quality=90);print(S.size)
