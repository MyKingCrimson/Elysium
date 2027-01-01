from PIL import Image,ImageDraw,ImageFont
import glob
F=lambda s:ImageFont.truetype(sorted(glob.glob('/usr/share/fonts/**/DejaVuSans.ttf',recursive=True))[0],s)
T=dict(idle=('1-standing','Standing over a ship, one picture every 2 seconds',[f'{2*i} s' for i in range(6)]),rise=('2-rising','Rising, head first',['1.6 s','2.6 s','3.4 s','4.4 s','5.6 s','7.4 s']),turn=('3-turning','Turning to a ship behind her',['0 s','1 s','2 s','3.5 s','5.5 s','8 s']),ram=('4-the-strike','The ram: gathers, strikes, the body pours after the head',['-2.4 s','-1.3 s','-0.8 s, held','-0.15 s','+0.15 s','+0.8 s']))
for k,(f,t,l) in T.items():
    w,h=640,360; S=Image.new('RGB',(w*3,2*(h*2+44)+56),'#0d1117'); d=ImageDraw.Draw(S); d.text((20,12),t,font=F(28),fill='#dde3ea'); y=56
    for a,n in(('old','Before: as it is in the playtest file'),('new','Now: moved live by the game code')):
        d.text((20,y+8),n,font=F(22),fill='#9fb0cf'); im=Image.open(f'/tmp/g/fl_{a}_{k}.jpg').resize((w*3,h*2),3); S.paste(im,(0,y+44))
        for i,x in enumerate(l): d.text((i%3*w+12,y+44+i//3*h+8),x,font=F(20),fill='#dde3ea')
        y+=h*2+44
    S.save(f'/mnt/project-files/leviathans/lotan-alive/{f}.jpg',quality=90); S.resize((960,S.height//2)).save(f'/tmp/g/fin_{k}.jpg')
q=Image.open('/tmp/g/swim.jpg').resize((1920,360),3); S=Image.new('RGB',(1920,416),'#0d1117'); S.paste(q,(0,56)); ImageDraw.Draw(S).text((20,12),'Swimming, the whole body seen from above and aside, 3 seconds apart',font=F(28),fill='#dde3ea'); S.save('/mnt/project-files/leviathans/lotan-alive/5-swimming.jpg',quality=90)
Image.open('/tmp/g/warn.png').convert('RGB').save('/mnt/project-files/leviathans/lotan-alive/6-the-warning-from-the-ship.jpg',quality=92)
a=Image.new('RGB',(1920,2600))
for i,k in enumerate(T): q=Image.open(f'/tmp/g/fin_{k}.jpg'); a.paste(q,(i%2*960,i//2*810))
a.paste(S,(0,1620)); a.paste(Image.open('/tmp/g/warn.png').convert('RGB').resize((960,540)),(0,2050)); a.save('/tmp/g/fin.jpg',quality=85)
