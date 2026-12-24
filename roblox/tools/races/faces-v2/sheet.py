from PIL import Image,ImageDraw,ImageFont
import sys
f=lambda n,s:ImageFont.truetype(f'/usr/share/fonts/truetype/dejavu/{n}.ttf',s)
NAMES=[('h_Steady','Steady','Human, common'),('h_Keen','Keen','Human, common'),('h_Gentle','Gentle','Human, common'),('h_Hollow','Hollow','Human, superior'),('h_Crowned','Crowned','Human, mythic'),('o_Stern','Stern','Orc'),('w_Keen','Keen','Werewolf'),('e_Hooded','Hooded','High Elf')]
T=430;FW,FH=270,T;g=10;Lw=210
def page(names,out,title,sub):
    cols=[('old','front'),('new','front'),('old','three'),('new','three'),('old','far'),('new','far')]
    w=[T,T,T,T,FW,FW]; X=[Lw]
    for i,a in enumerate(w): X.append(X[-1]+a+(g if i%2==0 else 3*g))
    W=Image.new('RGB',(X[-1],150+len(names)*(T+g)+10),'#1b1714'); d=ImageDraw.Draw(W)
    d.text((24,20),title,fill='#e8dcc4',font=f('DejaVuSerif',40)); d.text((24,74),sub,fill='#a39680',font=f('DejaVuSerif',21))
    for i,(a,b) in enumerate(cols): d.text((X[i]+4,116),{'old':'Now','new':'New'}[a]+{'front':'','three':'','far':', from 20 studs'}[b],fill='#c9a85c' if a=='new' else '#a39680',font=f('DejaVuSerif',21))
    for r,(id,n,s) in enumerate(names):
        y=150+r*(T+g); d.text((24,y+170),n,fill='#e8dcc4',font=f('DejaVuSerif',28)); d.text((24,y+210),s,fill='#a39680',font=f('DejaVuSerif',17))
        for i,(a,b) in enumerate(cols):
            im=Image.open(f'out/{id}_{a}_{b}.png').convert('RGB')
            if b=='far': im=im.resize((im.width*3,im.height*3),Image.LANCZOS); cx=im.width//2; im=im.crop((cx-FW//2,0,cx+FW//2,FH))
            else: im=im.resize((T,T),Image.LANCZOS)
            W.paste(im,(X[i],y))
    W.save(out,quality=91)
page(NAMES[:4],'s1.jpg','Faces, second look: old beside new','Same heads, same skin and dyes, with the new hair')
page(NAMES[4:],'s2.jpg','Faces, second look: old beside new','Same heads, same skin and dyes, with the new hair')
page(NAMES,'sheet.jpg','Faces, second look: old beside new','Same heads, same skin and dyes, with the new hair. The far view is a 1080p game window, enlarged three times.')
C=620;cw=C;W=Image.new('RGB',(4*(C+12)+12,110+2*(C+62)),'#1b1714');d=ImageDraw.Draw(W);d.text((20,24),'Faces, second look: close-ups',fill='#e8dcc4',font=f('DejaVuSerif',40))
for i,(id,n,s) in enumerate(NAMES):
    im=Image.open(f'big/{id}.png').convert('RGB').resize((C,C),Image.LANCZOS);x=12+i%4*(C+12);y=100+i//4*(C+62);W.paste(im,(x,y));d.text((x+4,y+C+8),f'{n}  ·  {s}',fill='#e8dcc4',font=f('DejaVuSerif',24))
W.save('close.jpg',quality=91)
