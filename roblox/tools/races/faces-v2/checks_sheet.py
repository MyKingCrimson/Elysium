from PIL import Image,ImageDraw,ImageFont
f=lambda s:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf',s)
T,g=480,12
def page(out,title,rows):
    n=max(len(r[1]) for r in rows); W=Image.new('RGB',(n*(T+g)+g,96+sum(T+96 for r in rows)),'#1b1714'); d=ImageDraw.Draw(W); d.text((18,22),title,fill='#e8dcc4',font=f(38)); y=96
    for head,cells in rows:
        d.text((18,y),head,fill='#c9a85c',font=f(24)); y+=40
        for i,(src,cap) in enumerate(cells):
            im=Image.open(src).convert('RGB').resize((T,T),Image.LANCZOS); W.paste(im,(g+i*(T+g),y)); d.text((g+i*(T+g)+4,y+T+8),cap,fill='#e8dcc4',font=f(20))
        y+=T+56
    W.save(out,quality=91)
o=lambda n,v='front':f'out2/{n}_{v}.png'
page('faces-03-corrected.jpg','Faces, second round: the corrected ones',[
 ('Corrected',[(o('Steady_fair'),'Steady'),(o('Gentle_deep'),'Gentle'),(o('Hollow_fair'),'Hollow'),(o('Orc'),'Stern, orc'),(o('Werewolf'),'Keen, werewolf')]),
 ('Turned a little',[(o('Steady_fair','three'),'Steady'),(o('Gentle_deep','three'),'Gentle'),(o('Hollow_fair','three'),'Hollow'),(o('Orc','three'),'Stern, orc'),(o('Werewolf','three'),'Keen, werewolf')])])
F=['Steady','Keen','Gentle','Hollow']
page('faces-04-checks.jpg','Faces, second round: skin, fringe and helmet checks',[
 ('Lightest human skin',[(o(n+'_fair'),n) for n in F]+[(o('Crowned'),'Crowned, new mouth')]),
 ('Darkest human skin (last column: the two others with a new mouth)',[(o(n+'_deep'),n) for n in F]+[(o('HighElf'),'Hooded, high elf, new mouth')]),
 ('Full fringe',[(o('fringe_Steady_fair'),'Steady'),(o('fringe_Gentle_deep'),'Gentle'),(o('fringe_Keen_fair'),'Keen'),(o('fringe_Orc'),'Stern, orc')]),
 ('Helmets from the game',[(o('helm_Steady_fair'),'Hare cap'),(o('helm_Hollow_deep'),'Ranger hood'),(o('helm_Gentle_deep'),'Inquisitor'),(o('helm_Orc'),'Boar cap'),(o('helm_Werewolf'),'Hare cap')])])
