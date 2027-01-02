"""before and after, one scale: python3 compare.py OUT.jpg (old renders in /tmp/old, new in /tmp/sa: NAME.py 1 2 3 bare)"""
import sys,subprocess; from PIL import Image
from sheet_css import CSS
T=[('cobbleshark','Cobble Shark','wobbegong','Shorter, flatter head. The tail grew by a third, with both back fins far down it.'),
('kraken','Lesser Kraken','colossal squid','Tail fins now cover half the body. Slimmer arms, and small clubs on thin tentacles.'),
('ray','Pearl Ray','spotted eagle ray','Deeper, fuller wings, a longer whip tail, and fin feathers a third shorter.'),
('saltdrake','Salt-drake','marine iguana','Short blunt head, a tail longer than the body, thinner legs, long spread toes.'),
('caskbreaker','Cask-breaker','mantis shrimp','Smaller head shell, a low body that widens to a big tail fan, smaller clubs.'),
('thresher','Storm Thresher','thresher shark','Smaller, narrower head. The tail flows out of the body and is as long as it.'),
('seal','Rime Seal','leopard seal','Smaller head on a longer body, slimmer neck, shorter front flippers.'),
('viper','Offering Viper','viperfish','A slim body behind a big head, so the jaw and fangs carry it.'),
('whale','Dwarf Whale','bowhead whale','The head is now about a third of the body, with paddle flippers and wide tail flukes.')]
rows=''
for m,n,r,t in T:
    I={}
    for d in ('old','sa'):
        for k in (2,3): I[d,k]=Image.open(f'/tmp/{d}/{m}_{k}b.png').convert('RGBA')
    x0=min(I[q].getbbox()[0] for q in I); x1=max(I[q].getbbox()[2] for q in I); mid=(x0+x1)//2; hw=(x1-x0)//2+110; Z=1560/(2*hw)
    for d in ('old','sa'):
        c=Image.new('RGBA',(1560,0+0+620),'#c3cec6'); y=0; hs=[I['old',k].getbbox() for k in (2,3)]; b=[(min(I['old',k].getbbox()[1],I['sa',k].getbbox()[1]),max(I['old',k].getbbox()[3],I['sa',k].getbbox()[3])) for k in (2,3)]; h=[q[1]-q[0] for q in b]; H=sum(h)+90; c=Image.new('RGBA',(2*hw,H),'#c3cec6'); y=30
        for k,(a,e) in zip((2,3),b): s=I[d,k].crop((mid-hw,a,mid+hw,e)); c.alpha_composite(s,(0,y)); y+=e-a+30
        q=Image.open('/tmp/sa/d_2.png').convert('RGBA'); q=q.crop(q.getbbox()); c.alpha_composite(q,(2*hw-q.width-14,H-q.height-20)); c.convert('RGB').save(f'/tmp/sa/x_{d}_{m}.jpg',quality=93)
    rows+=f'<div class=b><div class=q><h2>{n}</h2><div class=w>Checked against a {r}</div><p>{t}</div><img src=x_old_{m}.jpg><img src=x_sa_{m}.jpg></div>'
open('/tmp/sa/s.html','w').write(f'<meta charset=utf8><style>{CSS}.b{{display:grid;grid-template-columns:420px 1fr 1fr;gap:14px;margin-bottom:14px;background:#1d1915;border:1px solid #3a3128;align-items:center}}.b img{{width:100%;display:block}}.q{{padding:10px 0 10px 24px}}.q h2{{font:600 30px Cz;margin:0;color:#fff5de}}.q p{{margin:6px 0}}.h{{background:none;border:0;font:600 28px Cz;color:#c9a562}}</style><h1>Proportions, before and after</h1><div class=sub>Side and top view of each, before and after at one scale. The small figure in the corner is a player.</div><div class="b h"><span></span><span>Before</span><span>After</span></div>{rows}')
subprocess.run(['node','shot.cjs',sys.argv[1],'2200'],check=True)
