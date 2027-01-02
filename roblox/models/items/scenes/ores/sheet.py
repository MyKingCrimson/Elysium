from PIL import Image,ImageDraw,ImageFont; import json
F=lambda s,b=False:ImageFont.truetype('/usr/share/fonts/truetype/liberation/LiberationSerif-%s.ttf'%('Bold' if b else 'Regular'),s)
BG=(16,14,15); INK=(232,222,204); DIM=(168,158,142); W=1800
D='/mnt/project-files/item-textures/ores/'; NICE={'ColdIron':'Cold iron','GlacialObsidian':'Glacial obsidian'}
def bar(h): return Image.new('RGB',(W,h),BG)
def head(t,sub=''):
    b=bar(74); d=ImageDraw.Draw(b); d.text((28,18),t,INK,F(36,True)); x=28+d.textlength(t,F(36,True))+22; d.text((x,31),sub,DIM,F(23)); return b
def names(row,y=8):  # [(x share, text)]
    b=bar(46); d=ImageDraw.Draw(b)
    for x,t in row: d.text((x*W,y),t,INK,F(23),anchor='ma')
    return b
def stack(parts,out):
    H=sum(p.height for p in parts); s=Image.new('RGB',(W,H),BG); y=0
    for p in parts: s.paste(p,(0,y)); y+=p.height
    s.save(D+out,quality=92); print(out,s.size)
I=lambda n:Image.open(f'/tmp/mg/{n}.png').convert('RGB')
row=lambda n:names([(x[0],NICE.get(k,k)) for k,x in json.load(open(f'/tmp/mg/{n}.png.json')).items()])
stack([head('Every ore, from common to unique','the figure is a player, true to scale'),head('Common and uncommon'),I('r1'),row('r1'),head('Rare'),I('r2'),row('r2'),head('Legendary, and the one unique'),I('r3'),row('r3')],'1-every-ore.jpg')
st=['whole','a quarter: dark cracks','half: light in the cracks','three quarters: the point snaps off','the last hit: it bursts']
def srow(step): w=4.2+step*5.16; return names([((4.2+step*(k+.5))/w,t) for k,t in enumerate(st)])
L='Coal Copper Iron Lead Silver ColdIron Gold Amethyst Sapphire Obsidian Emerald Ruby Platinum Diamond Mithral Adamante GlacialObsidian'.split()
stack([head('How a vein breaks','each player sees their own'),I('t1'),srow(9.5),I('t2'),srow(15),head('What you carry','a lump of every ore, a bar of every metal cast its own way, five cut gems'),I('g1')],'2-breaking-and-carried.jpg')
stack([head('The smithy'),I('s1'),head('The mine','with copper and iron as seams in the wall'),I('s2')],'3-smithy-and-mine.jpg')
stack([head('Six ores and one lamp','copper, gold, emerald, diamond, mithral and ruby'),I('dkf')],'4-in-the-dark.jpg')
