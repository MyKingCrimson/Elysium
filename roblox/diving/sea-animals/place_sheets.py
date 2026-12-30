"""python3 place_sheets.py OUTDIR: the places on two sheets, and each picture on its own"""
import sys,subprocess,shutil
from sheet_css import CSS
D=[('A','The Drowned Street','22 studs deep, open','Cobble Shark','It lies on the cobbles, coloured like them. Look before you swim low.'),
('B','The Wine Barge','45 studs deep, open','Lesser Kraken','It reaches over the rail for whoever comes to the casks in the wine mist.'),
('C','The Pearl Gardens','62 studs deep, held by Labbu','Pearl Ray','It tends the pearl rows, and only turns on thieves.'),
('D','The Broken Jaeger','89 studs deep, open','Salt-drake','It hunts between the ribs, where the spilled oil still burns.'),
('E','The Drowned Press','136 studs deep, held by Kishar','Cask-breaker','It cracks casks in front of the cellars full of bottles.'),
('F','The Toll Fleet','112 studs deep, held by Lotan','Storm Thresher','It circles the copper ships while lightning comes down.'),
('G','The White Grave','79 studs deep, held by Shaqum','Rime Seals','One waits at the breathing hole while the other comes from behind.'),
('H','The Offering Floor','178 studs deep, held by Nuru','Offering Viper','Two of these lamps are not offerings.'),
('I','Open water','Between the places','Dwarf Whales','A herd with a calf passes under a boat. They never attack.')]
X='.g{display:grid;grid-template-columns:1fr 1fr;gap:22px}.c{background:#1d1915;border:1px solid #3a3128}.c img{width:100%;display:block}.c div{padding:12px 24px 18px}.c h2{font:600 32px Cz;margin:0;color:#fff5de}.c h2 span{color:#c9a562;margin-right:10px}.c p{margin:4px 0 0}.wide{grid-column:1/3}'
def card(i,w=''): k,t,d,b,s=D[i]; return f'<div class="c {w}"><img src=place_{k}.jpg><div><h2><span>{k}</span>{t}</h2><span class=w>{d}. Lives here: {b}</span><p>{s}</p></div></div>'
o=sys.argv[1]
for f,h,c in (('2-places-A-to-D','Four places and what lives there',''.join(card(i) for i in range(4))),('3-places-E-to-I','The deeper places, and the open water',''.join(card(i,'wide' if i==8 else '') for i in range(4,9)))):
    open('/tmp/sa/s.html','w').write(f'<meta charset=utf8><style>{CSS}{X}</style><h1>{h}</h1><div class=sub>The places from the last sketches, now in 3D with the corrected creatures. The swimmer with the lamp is a player.</div><div class=g>{c}</div>'); subprocess.run(['node','shot.cjs',f'{o}/{f}.jpg','2200'],check=True)
for k,t,*_ in D: shutil.copy(f'/tmp/sa/place_{k}.jpg',f'{o}/{k}-{t.lower().replace("the ","").replace(" ","-")}.jpg')
