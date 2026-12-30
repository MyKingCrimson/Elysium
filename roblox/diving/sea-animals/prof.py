import sys; from PIL import Image
n=sys.argv[2:]; c=Image.new('RGB',(1280,280*len(n)),'#b8c4bd')
for i,m in enumerate(n):
    for k,x in ((2,0),(3,640)): o=Image.open(f'/tmp/sa/{m}_{k}b.png').convert('RGBA').resize((640,256 if k==2 else 320)); o=o if k==2 else o.crop((0,20,640,300)); c.paste(o,(x,280*i),o)
c.save(sys.argv[1],quality=90)
