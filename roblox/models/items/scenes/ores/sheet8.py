import re
src=open('/tmp/mg/sheet.py').read().split("stack([head('Every ore")[0]
exec(src)
row=lambda n:names([(x[0],NICE.get(re.sub('B$','',k),re.sub('B$','',k))) for k,x in json.load(open(f'/tmp/mg/{n}.png.json')).items()])
K={'CoalB':'black bands between shale and sandstone','CopperB':'native copper, branched like a tree','IronB':'kidney ore, one dome broken','LeadB':'galena cubes on limestone','SilverB':'wire silver in white calcite','ColdIronB':'iron fallen from the sky','GoldB':'in the cracks of white quartz','AmethystB':'a geode in old lava','SapphireB':'six-sided spindles in marble','ObsidianB':'volcanic glass, shell-shaped breaks','EmeraldB':'long columns in mica schist','RubyB':'flat six-sided plates in zoisite'}
def told(n):
    b=bar(74); d=ImageDraw.Draw(b)
    for k,x in json.load(open(f'/tmp/mg/{n}.png.json')).items():
        d.text((x[0]*W,8),NICE.get(k[:-1],k[:-1]),INK,F(27),anchor='ma'); d.text((x[0]*W,41),K[k],DIM,F(21),anchor='ma')
    return b
stack([head('Every ore the way it really grows','the figure is a player, true to scale'),I('n1'),told('n1'),I('n2'),told('n2'),I('n3'),told('n3')],'8-true-to-life.jpg')
stack([head('How they break','above: three quarters, the first piece is off; below: after the last hit'),I('b1'),I('b2'),row('b2'),I('b3'),I('b4'),row('b4'),I('b5'),I('b6'),row('b6')],'9-true-to-life-breaking.jpg')
