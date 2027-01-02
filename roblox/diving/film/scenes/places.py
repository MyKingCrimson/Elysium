from PIL import Image,ImageDraw,ImageFont
import glob
L=[('Street','The Drowned Street','Open to all. The place to learn.'),('Barge','The Wine Barge','Open to all.'),('Jaeger','The Broken Jaeger','Open to all, 89 studs down.'),('Gardens','The Pearl Gardens','Held by Labbu.'),('Grave','The White Grave','Held by Shaqum.'),('TollFleet','The Toll Fleet','Held by Lotan.'),('Press','The Drowned Press','Held by Kishar. Seen by a diver\'s lamp.'),('Offering','The Offering Floor','Held by Nuru, 178 studs down. Seen by a diver\'s lamp.')]
C=ImageFont.truetype('fonts/Cinzel-Variable.ttf',30);G=ImageFont.truetype('fonts/Gelasio-Italic.ttf',23)
o=Image.new('RGB',(960*2+20,(540+84)*4),'#1A1614');d=ImageDraw.Draw(o)
for i,(s,n,t) in enumerate(L):
    x=i%2*980;y=i//2*624;f=f's_{s}_000{dict(Jaeger=1,Gardens=3,Press=2,Offering=2).get(s,0)}.jpg';o.paste(Image.open(f).resize((960,540),Image.LANCZOS),(x,y))
    d.text((x+18,y+546),n,font=C,fill='#E9E3D9');d.text((x+18,y+583),t,font=G,fill='#A99F92')
o.save('/mnt/project-files/diving/pictures/1-eight-places.jpg',quality=90)
o.resize((970,1248)).save('pl.jpg')
