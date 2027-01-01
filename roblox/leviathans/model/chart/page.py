import json,re,shutil
J=json.load(open('out/realms.json')); RE,col=J['RE'],J['col']; F=1800/J['W']; P=lambda x,z:((x-J['X0'])/J['sc']*F,(z-J['Z0'])/J['sc']*F)
shutil.copy('/tmp/m/tokens.css','out/tokens.css'); H=J['H']*F
css='body{margin:0;background:#0d0d0e;color:#e6e2da;font-family:Gelasio,Georgia,serif}.s{width:1920px;padding:52px 60px 56px;box-sizing:border-box;background:#0d0d0e}h1{font:600 62px/1 Cinzel;margin:0;text-transform:uppercase}.hd{display:flex;align-items:baseline;justify-content:space-between;margin-bottom:26px}.by{font:italic 27px Gelasio,Georgia,serif;color:#bdb7ad}'
T=[]
def t(x,z,s,cls,an='middle',c='#e6e2da',dy=0): a,b=P(x,z); T.append(f'<text x={a:.0f} y={b+dy:.0f} text-anchor={an} class={cls} fill="{c}">{s}</text>')
lab=dict(Kishar=(-16300,3700),Lotan=(-19300,-10700),Shaqum=(13000,-21200),Nuru=(14500,15100),Labbu=(23600,-14700))
lab=dict(Kishar=(-21700,900,'end'),Lotan=(-22700,9500,'start'),Shaqum=(15900,-20400,'start'),Nuru=(15600,18200,'start'),Labbu=(27500,-14900,'end'))
for k,(x,z,an) in lab.items(): t(x,z,k,'n',an,col[k]); t(x,z,RE[k]['name'],'r',an,'#e6e2da',30)
t(-26800,-14300,'Hadar','h','start',col['Hadar']); t(-26800,-14300,'The Storm Sovereign','r','start','#e6e2da',32); t(-26800,-14300,'He rules here. The leviathans do not enter.','p','start','#cfc8bb',62)
for n,x,z,an,dx in (("Dalbry",-13173,-6282,'start',300),("StormWall",-17223,-5500,'middle',0),("Siren's End",4390,-2950,'end',-300),("Hearthholm",-6700,5250,'start',300),("AshenFell",2870,-10263,'start',300)):
    a,b=P(x,z); 
    if n!='StormWall': T.append(f'<circle cx={a:.0f} cy={b:.0f} r=5 fill="#e6e2da"/>')
    t(x+dx,z,n,'p',an,'#cfc8bb',7)
t(9560,-900,'The Sunless Sea','p','middle','#8c8a86')
for k,r in RE.items():
    x,z=r['hold']; a,b=P(x,z); T.append(f'<path d="M{a:.0f} {b-11:.0f}l9 11l-9 11l-9-11z" fill="#0d0d0e" stroke="{col[k]}" stroke-width=3 />')
key='<path d="M1106 1322l9 11l-9 11l-9-11z" fill="#0d0d0e" stroke="#e6e2da" stroke-width=3 />'
h=f'<!doctype html><meta charset=utf8><link rel=stylesheet href=tokens.css><style>{css}svg text{{paint-order:stroke;stroke:#0b1113;stroke-width:5px;stroke-linejoin:round}}.n{{font:600 40px Cinzel}}.h{{font:700 58px Cinzel}}.r{{font:italic 25px Gelasio,Georgia,serif}}.p{{font:22px Gelasio,Georgia,serif}}.m{{position:relative}}.m img{{width:1800px;display:block}}.m svg{{position:absolute;left:0;top:0}}.k{{display:flex;gap:54px;font-size:25px;color:#cdc7bc;margin-top:22px}}.k svg{{vertical-align:-5px;margin-right:12px}}</style><div class=s id=s0><div class=hd><h1>Who holds the sea</h1><span class=by>Every leviathan is drawn in its true size. All five stand below Hadar.</span></div><div class=m><img src=base.png><svg width=1800 height={H:.0f}>{"".join(T)}</svg></div><div class=k><span><svg width=26 height=26><path d="M13 2l9 11l-9 11l-9-11z" fill="#0d0d0e" stroke="#e6e2da" stroke-width=3 /></svg>A dive place in the colour of whoever holds that water</span><span>Between the borders lies open sea, where leviathans need far longer to notice you.</span></div></div>'
B=re.findall(r'\{ id = "(\w+)", name = "([^"]+)", kind = "(leave|trophy|gift)".*?text = "([^"]+)".*?\}',open('/home/user/Elysium/roblox/leviathans/SeaFavour.lua').read())
W={}
for l in open('/home/user/Elysium/roblox/leviathans/SeaFavour.lua'):
    m=re.search(r'name = "([^"]+)", kind = "(leave|trophy|gift)"',l)
    if m: W[(re.search(r'whose = "(\w+)"',l).group(1),m.group(2))]=(m.group(1),re.search(r'text = "([^"]+)"',l).group(1))
Q=dict(Kishar='Give the sea something first',Lotan='Sail straight at her',Shaqum='Be quiet',Nuru='Turn your back on the lights',Labbu='Leave before she drinks')
h2=f'<style>.w{{display:grid;grid-template-columns:560px 1fr;gap:40px;margin-top:30px;border-top:1px solid #35322e;padding-top:30px}}.w img{{width:560px;height:315px;object-fit:cover;display:block}}.t{{display:flex;align-items:baseline;gap:22px}}.t b{{font:600 42px/1 Cinzel}}.t span{{font:italic 27px Gelasio,Georgia,serif;color:#cdc7bc}}.g{{font:25px/1.4 Gelasio,Georgia,serif;color:#a9a298;margin:12px 0 22px}}.c{{display:grid;grid-template-columns:1fr 1fr 1fr;gap:30px}}.c small{{display:block;font:23px/1.35 Gelasio,Georgia,serif;color:#a9a298;min-height:66px}}.c b{{display:block;font:500 28px/1.2 Cinzel;margin:10px 0 8px}}.c p{{font-size:25px;line-height:1.38;margin:0;color:#dcd6cb}}</style><div class=s id=s1><div class=hd><h1>What each one gives</h1><span class=by>You carry one of each kind: one leave, one trophy, one gift.</span></div>'
for k in ('Kishar','Lotan','Shaqum','Nuru','Labbu'):
    pr='him' if k=='Shaqum' else 'her'; ps='his' if k=='Shaqum' else 'her'
    cells=''.join(f'<div><small>{hd}</small><b style="color:{col[k]}">{W[(k,kd)][0]}</b><p>{W[(k,kd)][1]}</p></div>' for kd,hd in (('leave',f'Answer {pr}. {Q[k]}.'),('trophy',f'Kill {pr}. This ends {ps} leave.'),('gift',f'Kill {pr}, then give {ps} heart back to the sea.')))
    h2+=f'<div class=w><img src=/tmp/m/d_{k.lower()}_hero.png><div><div class=t><b>{k}</b><span>{RE[k]["name"]}</span></div><div class=g>At the border: {RE[k]["sign"]}</div><div class=c>{cells}</div></div></div>'
open('out/index.html','w').write(h+h2+'</div>')
