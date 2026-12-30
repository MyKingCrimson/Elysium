from PIL import Image,ImageDraw,ImageFont
import textwrap
D='/usr/share/fonts/truetype/dejavu/DejaVuSans'; B=ImageFont.truetype(D+'-Bold.ttf',30); T=ImageFont.truetype(D+'.ttf',21)
I=[('sea','1  Sea: weight','The tide goes out, then one wave comes over your shoulder, buries them and drags back. The signs ride in the water.'),
('holy','2  Holy: drawing','Every hit draws one wedge of light round them and it stays. The last hit closes the sign of Wholeness.'),
('blood','3  Blood: leash','Stays as you like it: cut out of them, hangs behind them, drawn back into the blade. Only finished better.'),
('nature','4  Nature: growth','Every hit plants something under them. The last one tears out of the ground, holds them by arm and leg, then withers.'),
('death','5  Death: the gate','Every hit pulls back one bar. The last blow knocks their shade out of them, colour drains, the gate takes it and shuts.'),
('force','6  Force: gravity','No light at all, only bent air. One huge wedge of weight comes down on their back and the ground gives way.'),
('ash','7  Ash: smothering','A mountain of ash swallows them without a sound. Your cut is the only clear air in it. They come out grey.'),
('corruption','8  Corruption: too much','One cut comes back as too many. Every hit adds petals, the last one opens them all, then the flower shuts on them.'),
('plain','9  No magic: the clean cut','One white line, nothing else. It snaps where it hit, and the grass and dust jump. All the others start from this.')]
w,h=880,495; im=Image.new('RGB',(3*w+40,3*(h+150)+10),(24,22,20)); d=ImageDraw.Draw(im)
for i,(n,a,t) in enumerate(I):
    x,y=10+i%3*(w+10),10+i//3*(h+150); im.paste(Image.open(n+'.png').convert('RGB').resize((w,h),Image.LANCZOS),(x,y)); d.text((x+8,y+h+12),a,font=B,fill='white')
    d.multiline_text((x+8,y+h+56),'\n'.join(textwrap.wrap(t,76)),font=T,fill=(214,208,198),spacing=6)
import os; os.makedirs('/mnt/project-files/effects-preview/ideas',exist_ok=True); im.save('/mnt/project-files/effects-preview/ideas/all-other-strikes.jpg',quality=91); im.save('/tmp/sh/all.jpg')
