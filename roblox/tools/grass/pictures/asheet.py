from PIL import Image,ImageDraw,ImageFont
import glob
F=lambda s:ImageFont.truetype((glob.glob('/usr/share/fonts/**/DejaVuSerif-Bold.ttf',recursive=True)+glob.glob('/usr/share/fonts/**/*.ttf',recursive=True))[0],s)
N=[('coast','West coast','short salt turf combed by the wind, pink thrift round the rocks, sand'),('moor','Moor round Coppmansthorpe','rust-brown, with heather'),('hearth',"Hearthholm's common",'grazed green, daisies and buttercups'),('kairo','Kairos marsh','cold and dark: pools, sedge, reed and cattail'),('vess',"Vessina's wine country",'dry tufts on red earth, purple thyme, loose poppies'),('aurum','Aurumvale','honey-coloured hay, cornflowers and poppies'),('war','Lumengard and the War Road','worn down by the war camp: mud, wheel ruts, dock and nettle'),('astor',"Astorre's mountains",'thin tufts between stones and gravel, blue gentians')]
for q in(0,1):
    W=Image.new('RGB',(2460,1660),(24,23,21)); d=ImageDraw.Draw(W)
    d.text((30,24),'The grass of eight areas, %d of 2'%(q+1),font=F(54),fill=(226,214,186)); d.text((30,96),'Drawn outside the game from its own grass code. Walls, trees, houses and big rocks are stand-ins.',font=F(28),fill=(170,162,144))
    for i,(k,t,s) in enumerate(N[q*4:q*4+4]):
        x=30+i%2*1215; y=160+i//2*755; W.paste(Image.open(f'i_{k}_new.jpg').resize((1185,667),Image.LANCZOS),(x,y)); d.text((x,y+674),t,font=F(32),fill=(226,196,128)); d.text((x,y+714),s,font=F(24),fill=(200,192,172))
    W.save('/mnt/project-files/grass-carpet/areas-2jan/%d-four-areas.jpg'%(q+1),quality=90); W.resize((1230,830)).save('/tmp/q/as%d.jpg'%q)
