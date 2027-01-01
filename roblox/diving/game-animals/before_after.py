"""python3 before_after.py OUT.jpg OLDDIR NEWDIR KIND.. : sheets of blow_sheet.py (1000 x 760 a moment, named KIND.jpg) laid under each other, before and now"""
import sys,glob,numpy as np; from PIL import Image,ImageDraw,ImageFont
out,old,new,*ks=sys.argv[1:]; W,H=480,300
F=[x for x in glob.glob('/usr/share/fonts/**/*.ttf',recursive=True) if 'Serif' in x and 'Bold' not in x and 'Italic' not in x][0]; f=lambda z:ImageFont.truetype(F,z)
N=dict(saltdrake='Salt drake',cobbleshark='Cobbleshark',seal='Rime seal',caskbreaker='Cask-breaker',viper='Lamp viper',thresher='Thresher')
S=Image.new('RGB',(W*4+100,(H*2+46)*len(ks)+50),(16,24,34)); D=ImageDraw.Draw(S)
for j,t in enumerate(('drawing back','at its quickest','landed','a moment after')): D.text((110+W*j,10),t,fill=(214,224,230),font=f(24))
for q,k in enumerate(ks):
    y0=50+q*(H*2+46); D.text((12,y0+6),N.get(k,k),fill=(214,224,230),font=f(26)); I=[Image.open(f'{d}/{k}.jpg') for d in (old,new)]
    for j,m in enumerate((0,2,3,4)):
        T=[x.crop((1000*m,0,1000*m+1000,760)) for x in I]; M=np.zeros((760,1000),bool); bg=T[0].getpixel((3,3))
        for t in T: a=np.asarray(t).astype(int); M|=(abs(a-a[3,3]).sum(2)>40)
        ys,xs=np.where(M); cx,cy=(xs.min()+xs.max())/2,(ys.min()+ys.max())/2; w=max(np.ptp(xs)*1.06,np.ptp(ys)*1.06*W/H); h=w*H/W
        for r,t in enumerate(T):
            big=Image.new('RGB',(2000,1760),bg); big.paste(t,(500,500)); S.paste(big.crop((int(500+cx-w/2),int(500+cy-h/2),int(500+cx+w/2),int(500+cy+h/2))).resize((W-6,H-6),3),(100+W*j,y0+40+H*r))
    for r,t in enumerate(('before','now')): D.text((12,y0+40+H*r+H//2),t,fill=(150,170,180),font=f(22))
S.save(out,quality=90)
