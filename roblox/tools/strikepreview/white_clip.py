import sys; sys.argv=['x']
exec(open(__file__.replace('white_clip.py','white_styles.py')).read().split("P='/mnt/project-files")[0])
import os
os.makedirs('/tmp/varprev/frames',exist_ok=True)
full=swing('heavy'); n=0
def save(img):
    global n; img.save(f'/tmp/varprev/frames/{n:04d}.jpg',quality=90); n+=1
base=bg('grass')
for k in list(range(4,41,3))+[40]*2:
    im=base.convert('RGBA'); ov=Image.new('RGBA',im.size,(0,0,0,0)); d=ImageDraw.Draw(ov)
    B=Band(full[:k]); style_B(d,B,WHITE,1.35)
    if k>=40: burst(d,B.pt(0.98,1.0),WHITE,40)
    save(Image.alpha_composite(im,ov).convert('RGB'))
B=Band(full)
for i in range(12):
    age=i/11*0.95
    im=base.convert('RGBA'); ov=Image.new('RGBA',im.size,(0,0,0,0)); d=ImageDraw.Draw(ov)
    style_B(d,B,WHITE,1.35,age); save(Image.alpha_composite(im,ov).convert('RGB'))
for i in range(6): save(base)
