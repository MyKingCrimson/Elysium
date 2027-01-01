from PIL import Image,ImageDraw,ImageFont
from changed import L
f=lambda s:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf',s)
N=dict(p_Vampire_1='Vampire: larger fangs',p_HighElf_1='High Elf: darker brows',p_Tiefling_1='Tiefling: brighter eyes',p_Tiefling_2='Tiefling: brighter eyes',x_Bandage='Bandage: linen',x_WarPaint='War paint: broad strokes',x_Runes='Cheek runes: cuneiform')
T=300;F=190;g=10;W=Image.new('RGB',(7*(T+g)+g,90+2*(T+F+60)),'#1b1714');d=ImageDraw.Draw(W);d.text((14,20),'What changed after the design check (below each: from 20 studs)',fill='#e8dcc4',font=f(34))
for i,k in enumerate(L):
    x,y=g+i%7*(T+g),84+i//7*(T+F+60); W.paste(Image.open(f"full/{k}{'_c' if k[0]=='p' else ''}.png").convert('RGB').resize((T,T),Image.LANCZOS),(x,y))
    q=Image.open(f'full/{k}_far.png').convert('RGB').resize((300,300),Image.LANCZOS).crop((0,10,300,10+F)); W.paste(q,(x,y+T+4)); d.text((x+3,y+T+F+10),N.get(k,k[4:]),fill='#e8dcc4',font=f(18))
W.save('faces-08-changed.jpg',quality=92)
