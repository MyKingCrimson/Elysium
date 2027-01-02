from PIL import Image,ImageDraw,ImageFont
import glob
F=lambda s:ImageFont.truetype((glob.glob('/usr/share/fonts/**/DejaVuSerif-Bold.ttf',recursive=True)+glob.glob('/usr/share/fonts/**/*.ttf',recursive=True))[0],s)

N=[('city','Old city wall','moss in the lower joints, toadflax, one climbing ivy, grass along the foot'),('ruin','Ruin','moss on every ledge, hanging vines, ivy, fern and grass on the broken top'),('cottage','Lived-in cottage','moss on slate and footing, ivy beside the window, the door stays free'),('kept','Kept wall (Lumengard, palaces)','nearly bare: a thread of moss in the shade, three small tufts')]
W=Image.new('RGB',(2460,1660),(24,23,21)); d=ImageDraw.Draw(W)
d.text((30,24),'Green on walls',font=F(54),fill=(226,214,186)); d.text((30,96),'Drawn outside the game. The walls are stand-ins, it is about what grows on them and how much.',font=F(28),fill=(170,162,144))
for i,(k,t,s) in enumerate(N):
    x=30+i%2*1215; y=160+i//2*755; W.paste(Image.open(f'/tmp/q/wall_{k}.jpg').resize((1185,667),Image.LANCZOS),(x,y)); d.text((x,y+674),t,font=F(32),fill=(226,196,128)); d.text((x,y+714),s,font=F(24),fill=(200,192,172))
W.save('/mnt/project-files/grass-carpet/areas-2jan/3-four-walls.jpg',quality=91); W.resize((1230,830)).save('/tmp/q/ws.jpg')
