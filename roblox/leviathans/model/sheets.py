import math
def W(*ws):  # wedge glyph: (x,y,angle deg,length,width)
    o=''
    for x,y,a,L,w in ws:
        a=math.radians(a);u=(math.cos(a),math.sin(a));q=(-u[1],u[0]);P=lambda f,s:f'{x+u[0]*f+q[0]*s:.1f},{y+u[1]*f+q[1]*s:.1f}'
        o+=f'<polygon points="{P(0,w)} {P(w*.42,0)} {P(0,-w)} {P(w*1.15,-w*.18)} {P(L,0)} {P(w*1.15,w*.18)}"/>'
    return f'<svg viewBox="0 0 100 100" class="g">{o}</svg>'
R=lambda n,r,l,w,inw=1,off=0:[(50+r*math.cos(k/n*6.2832+off),50+r*math.sin(k/n*6.2832+off),math.degrees(k/n*6.2832+off)+(180 if inw else 0),l,w) for k in range(n)]
G=dict(
 read=W(*[(12+k*19,30+(k%2)*8,0,24,7) for k in range(4)],*[(12+k*19,62+(k%2)*8,0,24,7) for k in range(4)]),
 follow=W((14,32,0,70,10),(26,50,0,66,10),(14,68,0,70,10)),
 climb=W((16,80,-52,46,10),(44,58,-52,46,10),(16,86,0,72,7)),
 berth=W((12,64,0,76,9),(30,44,60,18,8),(50,38,90,22,9),(70,44,120,18,8)),
 tight=W((30,14,90,70,9),(50,14,90,70,9),(70,14,90,70,9),(14,50,0,72,6)),
 quiet=W(*R(5,34,20,9)),
 hush=W(*R(12,42,16,6),(24,50,0,54,8)),
 ninth=W((14,82,-70,50,9),(30,82,-70,62,10),(48,82,-70,74,11),(70,20,130,30,8)),
 breath=W((12,30,0,50,9),(12,50,0,76,11),(12,70,0,50,9),(66,30,45,20,7),(66,70,-45,20,7)),
 mend=W((20,20,45,42,10),(80,20,135,42,10),(20,80,-45,42,10),(80,80,-135,42,10)),
 blue=W((50,12,90,60,12),(34,34,75,44,9),(66,34,105,44,9),(16,86,0,70,6)),
 carry=W((82,30,180,52,10),(26,34,90,34,10),(24,74,0,60,10)),
 reef=W((18,84,-90,40,10),(40,84,-90,60,12),(62,84,-90,48,11),(82,84,-90,32,9)),
 thunder=W((58,8,118,40,12),(36,46,0,34,9),(64,46,112,46,11)),
 echo=W(*R(8,14,32,7,0)),
 harbour=W((50,16,90,28,13),*R(6,16,22,7,0,.52),(14,88,0,72,7)),
 ring=W(*[(50+36*math.cos(k/9*6.2832),50+36*math.sin(k/9*6.2832),math.degrees(k/9*6.2832)+120,26,8) for k in range(9)]),
)
L=[('kishar','Kishar','The Drowned Shore','The Orchard\'s Sea','An island with a drowned village on her back. When the tide draws out, the island stands up.','What will you take?','Land on her and take little, and she lets you go.','750 studs long, 440 tall'),
('lotan','Lotan','The Thunder\'s Coil','The Western Waters','The storm serpent. Her raised back limbs drink the lightning and give it back.','Will you turn?','Hold your course while she rises beside you.','1,200 studs long'),
('shaqum','Shaqum','The White Silence','The Beleth Sea','Blind, asleep upright between the ice like a pillar. Her whole face is an ear.','Can you be quiet?','Furl the sails, douse the oil, let the ice drift past.','730 studs long, 300 above the water'),
('nuru','Nuru','The Drowning Lantern','The Southern Deep','A shell full of wrecks. Her lights look like a harbour in the mist.','What are you following?','Turn your back on the light you came for.','710 studs long, 530 tall'),
('labbu','Labbu','The Ring of Stones','The Eastern Reefs','A ring of standing stones you can walk among at low tide. At high tide it is a mouth.','Will you leave in time?','Be out of the ring before the water returns.','300 studs across the ring')]
Z={'lotan':[(65,15,'Lightning limbs','Six pairs. Each one broken takes a bolt out of her storm.'),(16,55,'Mouth legs','They hold a ship. Shoot them and the grip lets go.'),(75,47,'The bright seam','Opens when she discharges. The heart lies behind it.')],
'kishar':[(75,59,'Knees','Eight. Break two on one side and the island tilts to the water: a way up.'),(33,50,'Crest and eyes','Blind one side and she turns wide on that side.'),(59,24,'Bell tower','Beneath the bell floor lies the well that leads to her heart.')],
'shaqum':[(34,69,'Fourteen mouth legs','They close over her face like a gate.'),(38,53,'The listening dish','A bell, a horn or oil fire this close stuns her.'),(27,37,'Tusk','Comes up through the ice and the keel. It can be snapped.')],
'nuru':[(26,61,'Lanterns','Put out both and she has to come and look for you.'),(50,57,'Eyes','Two. She draws in when one is hit and bares the shell mouth.'),(61,46,'Shell mouth','The heart sits inside, among the wrecks she kept.')],
'labbu':[(39,27,'Standing stones','Thirteen teeth. Three broken in a row make a gap wide enough for a ship.'),(77,46,'Feelers','They read the current. Cut them and the whirlpool slows.'),(50,45,'The throat','Open only while she drinks the sea.')]}
P={'kishar':[('Shore-shell plating','Plating','Hull +25%, speed −4%'),('Drowned bell','Figurehead','Waves hurt 20% less')],
'lotan':[('Storm-limb bows','Bows','Reload 15% faster, damage +8%'),('Coil keel','Keel','Turns 14% tighter, climbs waves better')],
'shaqum':[('Silent tusk','Ram','Ramming +35%'),('Hush-hide sails','Sails','Heard 40% less')],
'nuru':[('Drowned lantern','Lantern','Bracing +15%, heard 15% less'),('Shell rudder','Rudder','Turns 20% tighter')],
'labbu':[('Whirl keel','Keel','Gathers speed 18% faster'),('Standing tooth','Ram','Ramming +20%, hull +8%')]}
b=[]
def head(e,t,p): return f'<header><div class="e">{e}</div><h1>{t}</h1><p>{p}</p></header>'
# 1 overview
order=['kishar','lotan','shaqum','nuru','labbu']; d={x[0]:x for x in L}
card=lambda k:f'<figure class="c"><img src="../final/{k}.jpg"><figcaption><div class="e">{d[k][3]}</div><h2>{d[k][1]}</h2><h3>{d[k][2]}</h3><p>{d[k][4]}</p><p class="q">“{d[k][5]}”</p></figcaption></figure>'
b.append(f'<section id="s1" data-theme="dark">{head("The deep of Elysium","Five leviathans, one for each sea","Every one is born from the goddess in your friend’s drawing: her swept crest, her jointed mouth legs, her long feelers, her pale plates that light up. The ship beside each is a hundred studs long.")}<div class="g2"><figure class="c wide"><img src="../final/goddess.jpg"><figcaption><div class="e">Every open sea</div><h2>The goddess</h2><h3>One of her many forms</h3><p>Seen once, far off, in the silence before the mark. She is never fought.</p></figcaption></figure>{"".join(card(k) for k in order)}<figure class="c"><img src="../final/stones.jpg"><figcaption><div class="e">Labbu at low tide</div><h2>The same ring, dry</h2><h3>The stones stand still</h3><p>People climb up, pray and pick the shells. They only bend when the water is back and she drinks.</p></figcaption></figure></div></section>')
# 2 sizes
b.append(f'''<section id="s2" data-theme="light">{head("All drawn to one scale","How large they are","The ship is the Jaeger, 100 studs. The small boat is 26. The upright speck beside it is a player, 5 studs tall.")}
<div class="row"><img src="../final/l/r1.jpg"><span style="left:3%;top:6%"><b>Lotan</b>{d["lotan"][7]}</span></div>
<div class="row"><img src="../final/l/r2.jpg"><span style="left:3%;top:6%"><b>Kishar</b>{d["kishar"][7]}</span><span style="left:52%;top:6%"><b>Nuru</b>{d["nuru"][7]}</span></div>
<div class="row"><img src="../final/l/r3.jpg"><span style="left:3%;top:6%"><b>Shaqum</b>{d["shaqum"][7]}</span><span style="left:52%;top:6%"><b>Labbu</b>{d["labbu"][7]}</span></div></section>''')
# 3 hunt
ST=[('goddess','I','The hush','Sail far enough out and the wind dies. The sea turns to glass, and she stands on the horizon. She commends you for your courage.'),
('mark','II','The mark','Her seal opens in cold light under your hull and sinks into it. From now on you are marked by the leviathan of this sea. The mark is on the captain, and it stays if you leave the game.'),
('shadow','III','The shadow','Only signs at first: birds leave, the water darkens, something longer than your ship passes under it. Run for the shelf now and you may still make it.'),
('measure','IV','The measuring','It rises beside you, slowly, and looks. Each leviathan asks one question without words. Answer well and it lets you pass. That is not approval, only the absence of refusal.'),
('hunt','V','The hunt','Answer badly, or fire first, and it comes. It uses the weather of its own sea against you. Escape over the shelf and hold there until the tide turns, and the mark fades.'),
('board','VI','On her back','Break the outer parts with bows, hold her up with harpoon lines, then climb across. The heart can only be reached on foot, while she rolls and dives.'),
('rite','VII','The rite','A dead leviathan floats for eight minutes. Cut what you can carry, but others see the lights too. Then the captain chooses: bring the heart-bone to Siren’s End, or give it back to the sea.')]
b.append(f'<section id="s3" data-theme="dark">{head("From the first silence to the last word","The mark and the hunt","Shown with Lotan, the storm serpent. Each of the five follows the same steps in its own way.")}<div class="st"><figure class="c wide"><img src="../final/{ST[0][0]}.jpg"><figcaption><h2><i>{ST[0][1]}</i>{ST[0][2]}</h2><p>{ST[0][3]}</p></figcaption></figure>'+''.join(f'<figure class="c"><img src="../final/{a}.jpg"><figcaption><h2><i>{n}</i>{t}</h2><p>{x}</p></figcaption></figure>' for a,n,t,x in ST[1:])+'</div><div class="out"><div><h3>Taken</h3><p>The ship is lost. Part of the cargo washes up on the dry reef at the next low tide, for whoever finds it first. The mark is gone.</p></div><div><h3>Let go</h3><p>The question was answered. A little favour, and the crew has a story. That sea will not mark you again for a while.</p></div><div><h3>Escaped</h3><p>You reached the shelf and held it. No favour, no loss. She remembers that you ran.</p></div><div><h3>Slain with a witness</h3><p>If the master of another house saw it, the kill is written in the Rolls of the Cradle. The greatest honour Siren’s End can give.</p></div></div></section>')
# 4 weak points and salvage
def plate(k):
    m=''.join(f'<b class="m" style="left:{x}%;top:{y}%">{i+1}</b>' for i,(x,y,_,_) in enumerate(Z[k])); z=''.join(f'<li><b>{t}.</b> {s}</li>' for _,_,t,s in Z[k]); p=''.join(f'<tr><td><b>{n}</b></td><td>{s}</td><td>{e}</td></tr>' for n,s,e in P[k])
    return f'<article><div class="pl"><img src="../final/l/{k}_plate.jpg">{m}</div><div class="tx"><h2>{d[k][1]}</h2><h3>{d[k][2]}</h3><ol>{z}</ol><table>{p}</table></div></article>'
b.append(f'<section id="s4" data-theme="light">{head("Where to strike, what to bring home","Weak points and salvage","Every leviathan also gives bone, hide and seam-plates, and one heart-bone. Parts are fitted to your ship. All numbers are first proposals.")}{"".join(plate(k) for k in order)}<article class="law"><div><h2>The law of the deep</h2><p class="q">I will not take more than is given, I will not waste what is taken, I will return your dead to your waters with proper words.</p></div><div><p>A carcass gives eight shares. Take up to five and the goddess says nothing. Take more and your favour falls with every cut. Speak the words before the first cut and she remembers that too.</p></div></article></section>')
# 5 boons
BO=[('Not refused',[('read','Read water','Currents and coming great waves show as faint lines.'),('follow','Following sea','Speed +6%.'),('tight','Tight seams','Leaks 20% slower.'),('mend','Barnacle mend','Skill. Leaks close by themselves for a while.')]),
('Acknowledged',[('climb','Climbing heart','Loses 12% less speed uphill on a wave.'),('berth','Easy berth','Waves hurt the hull 15% less.'),('breath','Breath of the deep','Skill. The sails fill at once.'),('blue','Blue fire','Skill. Your lanterns burn under water and show weak points.')]),
('Known by name',[('quiet','Quiet wake','Heard 20% less.'),('hush','Her hush','Skill. The sea around your ship falls flat.'),('ninth','The ninth wave','Skill. One great wave rises and runs where you point.'),('carry','Carry me back','Skill, once a voyage. Overboard, a wave returns you to your deck.')])]
GI=[('reef','Kishar','Standing reef','Rock rises behind your ship and stays for twenty seconds.'),('thunder','Lotan','Borrowed thunder','Your next hit within ten seconds calls a bolt on that spot.'),('echo','Shaqum','No echo','For twelve seconds nothing at sea can hear your ship.'),('harbour','Nuru','False harbour','A lantern on the water that beasts and lookouts take for your ship.'),('ring','Labbu','The ring closes','A small whirlpool that drags at everything in it but you.')]
TI=[('Refused','Killed at sea without the words, or took too much. The sea marks you sooner.'),('Trespassing','Crossed her deep without greeting.'),('Unmet','Where everyone begins.'),('Not refused','You met a leviathan and lived.'),('Acknowledged','Offerings, returned dead, one heart-bone given back.'),('Known by name','She calls you by it. The five gifts open.')]
one=lambda g,n,t:f'<div class="bo">{G[g]}<div><h4>{n}</h4><p>{t}</p></div></div>'
b.append(f'<section id="s5" data-theme="dark">{head("What the sea gives back","The goddess’s favour","Six steps, earned at sea and never bought. You carry three quiet boons, two skills and one gift at a time, and only the captain’s boons move a ship.")}<div class="la">'+''.join(f'<div class="{"on" if i>2 else "mid" if i==2 else "low"}"><h3>{a}</h3><p>{t}</p></div>' for i,(a,t) in enumerate(TI))+'</div><div class="bc">'+''.join(f'<div><h2>{t}</h2>{"".join(one(*x) for x in v)}</div>' for t,v in BO)+'</div><h2 class="mid2">The five gifts</h2><p class="sub">Given back a heart-bone? The sea returns something of the leviathan it came from.</p><div class="gi">'+''.join(f'<div>{G[g]}<div class="e">{w}</div><h4>{n}</h4><p>{t}</p></div>' for g,w,n,t in GI)+'</div><div class="two"><div><h2>Heart-bone to Siren’s End</h2><p>Great standing with the houses, most of all House Pristane, who keep the old rite. Your name in the Rolls. The right to have the great ship parts fitted.</p></div><div><h2>Heart-bone to the sea</h2><p>The largest step in her favour, and the gift of that leviathan. Siren’s End honours it quietly. You cannot have both from one kill.</p></div></div></section>')
css='''@font-face{font-family:Cinzel;src:url(fonts/Cinzel-Variable.woff2);font-weight:400 900}@font-face{font-family:Gelasio;src:url(fonts/Gelasio-Regular.woff2)}@font-face{font-family:Gelasio;font-weight:600;src:url(fonts/Gelasio-SemiBold.woff2)}@font-face{font-family:Fell;src:url(fonts/IMFellEnglish-Italic.woff2)}
*{box-sizing:border-box;margin:0}body{margin:0;width:1920px}section{width:1920px;padding:64px 60px 60px;background:var(--bg);color:var(--ink);font:24px/1.42 Gelasio}
header{text-align:center;max-width:1400px;margin:0 auto 44px}h1{font:600 60px/1.15 Cinzel;margin:10px 0 14px}header p{color:var(--ink-soft);font-size:27px;text-wrap:balance}.e{font:500 17px Cinzel;letter-spacing:.16em;text-transform:uppercase;color:var(--ink-faint)}
h2{font:600 34px/1.2 Cinzel}h3{font:500 21px/1.3 Cinzel;color:var(--ink-soft);letter-spacing:.03em}h4{font:600 23px/1.25 Cinzel}.q{font:27px/1.35 Fell;color:var(--ink)}
.g2{display:grid;grid-template-columns:1fr 1fr;gap:28px}.c{border:1px solid var(--rule);background:var(--surface)}.c img{display:block;width:100%}figcaption{padding:20px 26px 24px}figcaption p{margin-top:8px;color:var(--ink-soft)}figcaption p.q{color:var(--ink)}figcaption h2{margin-top:4px}
.row{position:relative;border-top:1px solid var(--rule)}.row img{width:100%;display:block}.row span{position:absolute;color:var(--ink-soft);font-size:24px}.row b{display:block;font:600 36px Cinzel;color:var(--ink)}
.st{display:grid;grid-template-columns:1fr 1fr;gap:28px}.wide{grid-column:1/3;display:grid;grid-template-columns:1190px 1fr;align-items:center}.wide figcaption{padding:40px}.wide p{font-size:28px}.c i{font:500 22px Cinzel;color:var(--ink-faint);margin-right:16px}
.out{display:grid;grid-template-columns:repeat(4,1fr);gap:28px;margin-top:40px;border-top:1px solid var(--rule);padding-top:28px}.out h3{color:var(--ink);font-size:25px;margin-bottom:6px}.out p{color:var(--ink-soft)}
article{display:grid;grid-template-columns:860px 1fr;gap:44px;border-top:1px solid var(--rule);padding:26px 0;align-items:center}.pl{position:relative}.pl img{width:100%;display:block}.m{position:absolute;width:40px;height:40px;margin:-20px;border-radius:50%;background:var(--ink);color:var(--bg);font:600 22px/40px Gelasio;text-align:center;border:0;outline:3px solid var(--bg)}ol{margin:14px 0 14px 28px;padding:0}li{margin-bottom:6px}li b,td b{font-weight:600}table{border-collapse:collapse;width:100%;font-size:23px}td{border-top:1px solid var(--rule);padding:8px 14px 8px 0}td:nth-child(1){width:270px}td:nth-child(2){color:var(--ink-soft);width:130px}.law{grid-template-columns:1fr 1fr}.law .q{font-size:32px;margin-top:8px}
.g{width:92px;height:92px;fill:#a9d6de;flex:none}.la{display:grid;grid-template-columns:repeat(6,1fr);border:1px solid var(--rule);margin-bottom:44px}.la>div{padding:20px;border-right:1px solid var(--rule);font-size:21px;color:var(--ink-soft)}.la h3{color:var(--ink);margin-bottom:6px}.la .on{background:var(--surface-2);box-shadow:inset 0 3px #a9d6de}.la .low{color:var(--ink-faint)}
.bc{display:grid;grid-template-columns:repeat(3,1fr);gap:44px}.bc h2{border-bottom:1px solid var(--rule);padding-bottom:12px}.bo{display:flex;gap:22px;align-items:center;padding:18px 0;border-bottom:1px solid var(--rule-soft)}.bo p,.gi p{color:var(--ink-soft);font-size:23px}
.mid2{text-align:center;margin-top:52px}.sub{text-align:center;color:var(--ink-soft);margin:6px 0 26px}.gi{display:grid;grid-template-columns:repeat(5,1fr);gap:24px}.gi>div{border:1px solid var(--rule);background:var(--surface);padding:26px 22px;text-align:center}.gi .g{width:130px;height:130px;margin-bottom:12px}.gi h4{margin:4px 0 8px}.two{display:grid;grid-template-columns:1fr 1fr;gap:44px;margin-top:44px;border-top:1px solid var(--rule);padding-top:28px}.two p{color:var(--ink-soft);margin-top:8px}'''
open('index.html','w').write(f'<!doctype html><meta charset=utf8><link rel=stylesheet href=tokens.css><style>{css}</style>'+''.join(b))
