from PIL import Image,ImageDraw,ImageFont
f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',22);O='/mnt/project-files/world-surfaces/woods-v2/elven-shapes/far/'
A,B_,C=[[(lambda im,h:im.crop((0,i*h,im.size[0],(i+1)*h-6)))(Image.open(f'{k}.png').convert('RGB'),Image.open(f'{k}.png').size[1]//4) for i in range(4)] for k in('c1','c3','c2')]
C=[c.resize((c.size[0]//2,c.size[1]//2),Image.LANCZOS) for c in C];lab=('near','middle','middle','far');t=(210,200,150)
s=Image.new('RGB',(1871,2500),(24,28,30));d=ImageDraw.Draw(s);d.text((10,10),'As the player sees them on a 1080-line screen, enlarged three times (vines one and a half times)',(230,230,220),f);y=50
for k in range(4):d.text((10,y),f'{lab[k]}, {(40,40,85,85)[k]} studs',t,f);s.paste(A[k],(10,y+30));y+=264
for k in range(4):x=10+(k%2)*830;yy=y+(k//2)*350;d.text((x,yy),f'{lab[k]}, {(40,40,85,85)[k]} studs',t,f);s.paste(B_[k],(x,yy+30))
y+=710
w=460
for k in range(4):c=C[k];c=c.crop((40,0,40+w-10,c.size[1]));d.text((10+k*w,y),f'vines: {lab[k]}, {(60,60,120,120)[k]} studs',t,f);s.paste(c,(10+k*w,y+30))
y+=C[0].size[1]+40;s=s.crop((0,0,1871,y))
s.save(O+'1-near-middle-far.jpg',quality=92);print(y)
a,b=[Image.open(f'p_{k}.png').convert('RGB').crop((100,0,1500,760)) for k in('near','lod')]
s=Image.new('RGB',(1400,1590),(24,28,30));d=ImageDraw.Draw(s);d.text((10,6),'The approved place (flowers only), near shapes everywhere: 1,240,000 triangles',t,f);s.paste(a,(0,35));d.text((10,801),'The same by distance, seen from 45 to 200 studs: 80,000 triangles',t,f);s.paste(b,(0,830));s.save(O+'2-same-place-by-distance.jpg',quality=92)
