src=open('/tmp/mg/sheet.py').read().split("stack([head('Every ore")[0]
exec(src)
from PIL import ImageEnhance
ST=['first hits: cracks open','half: light runs along the cracks','three quarters: a piece breaks off','last hit: big pieces drop and roll']
NOTE={'Lead':'splits in squares, flying cubes','Gold':'the quartz breaks round the gold, no glow','Sapphire':'splits along and across the crystal','Obsidian':'breaks in shells, like glass','Ruby':'thin dark cracks, amber light deep inside','Mithral':'long cracks, brightest light'}
P=[head('How the cracks grow','every hit throws chips, dust and a short light; frozen a moment after the hit'),names([((k+.5)/4,t) for k,t in enumerate(ST)])]
for n in NOTE:
    s=Image.new('RGB',(W,int(W/4*.9)),BG); w=W//4
    for m in range(4): s.paste(Image.open(f'/tmp/ck2/st/{n}_{m+1}.png').convert('RGB').resize((w-4,int(w*.9)-4),Image.LANCZOS),(m*w+2,2))
    b=bar(46); d=ImageDraw.Draw(b); d.text((14,6),n,INK,F(27)); d.text((14+d.textlength(n,F(27))+16,11),NOTE[n],DIM,F(21)); P+=[s,b]
stack(P,'10-how-the-cracks-grow.jpg')
R=[['Coal','Copper','Iron','Lead'],['Silver','ColdIron','Gold','Amethyst'],['Sapphire','Obsidian','Emerald','Ruby'],['Platinum','Diamond','Mithral','Adamante','GlacialObsidian']]
Q=[head('Every ore just before it bursts','cracks only, without the flying pieces')]
for i,r in enumerate(R):
    p=Image.open(f'/tmp/ck2/s{i+1}.png').convert('RGB'); Q+=[p.resize((W,int(p.height*W/p.width)))]; x=json.load(open(f'/tmp/ck2/s{i+1}.png.json')); Q+=[names([(x[n][0],NICE.get(n,n)) for n in r])]
stack(Q,'11-every-ore-cracked.jpg')
