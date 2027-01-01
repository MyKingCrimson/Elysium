"""python3 rows.py Deer|Boar|Wolf|Hare|Grouse|Bear OUT.jpg : one page of stills, each row one movement at close moments (film.py + shoot.js, paths of this machine), with the numbers of smooth.py beside it (SMOOTH = its output)."""
import sys,json,subprocess,pathlib,base64,os
k,out=sys.argv[1:3];W=pathlib.Path('/tmp/live3d');num=open(os.environ.get('SMOOTH','/tmp/smooth.txt')).read().splitlines()
L='look=Vector3.new(%s)'
def s(body): return 'function SCENE(t) %s end'%body
stop='if t>9 then return nil end '
R=dict(Deer=[
 ('It hears you','feeding, then the head comes up before the body, and it stands',s(stop+'return {speed=0,mood=if t<3 then "feed" elseif t<3.6 then "rise" else "listen",at=Vector3.new(-14,4,-10)}'),2.95,4,75,13.5,'head up, alarmed'),
 ('It leaps away','down into the hind legs, and out of them',s(stop+'return {speed=if t<2 then 0 else 24,mood=if t<2 then "listen" else nil,at=Vector3.new(-14,4,-10)}'),2.0,4,90,15,'sets off running'),
 ('Full flight','one bound: the back gathers and stretches, all four feet off the ground',s(stop+'return {speed=24}'),3,4,90,14,'running'),
 ('Walk','each foot on its own beat, the weight passes from side to side',s(stop+'return {speed=5}'),3,5,65,11.5,'walking'),
 ('Small life','it shakes itself: a wave from the head to the tail',s(stop+'return {speed=0,graze=false,act=t>2 and "shake" or nil,long=1.4}'),2.1,6,55,11,'shaking itself'),
 ('It falls','hit in full flight: the chest goes first, the rest comes after',s(stop+'return {speed=if t<2 then 24 else 0,dead=t>2 and t-2 or nil,fall=1}'),2.05,13,90,15,'falls, running')],
Boar=[
 ('It roots','leans in, drives the snout through the earth, and throws it up',s(stop+'return {speed=0,graze=true,act=t>2 and "shove" or nil,long=2}'),2.35,11,70,9,'grazing'),
 ('It shakes itself','from the head to the tail, and it dies away',s(stop+'return {speed=0,graze=false,act=t>2 and "shake" or nil,long=1.3}'),2.1,5,55,8.5,'shaking itself'),
 ('The warning','faces you, bristles up, one hoof scrapes',s(stop+'return {speed=0,graze=false,act="scent",long=.5,angry=t>1,warn=t>1,look=Vector3.new(0,3,-8)}'),1.05,6,62,9,'warns'),
 ('The charge','off the hind legs, tail up',s(stop+'return {speed=if t<2 then 0 else 17,angry=true,look=Vector3.new(0,3,-20)}'),2,4,90,10,'sets off running'),
 ('The blow','weight back, one drive, the tusks rip up and aside',s(stop+'return {speed=0,angry=true,blow=t>2 and t-2<1.45 and t-2 or nil,hit=.55,over=1.15,look=Vector3.new(0,3,-8)}'),2.2,5,75,11.5,'strikes'),
 ('It falls','the forelegs give, then it rolls over its shoulder',s(stop+'return {speed=if t<2 then 17 else 0,dead=t>2 and t-2 or nil,fall=1}'),2.05,13,90,12,'falls, running')],
Wolf=[
 ('It circles you','head low, eyes on you, the feet cross',s(stop+'return {speed=6,turn=.9,angry=true,look=Vector3.new(-7.6,2.6,-5.4)}'),2,6,-125,9.5,'at 9 studs a second'),
 ('The spring','gathers, leaves the ground, lands, and the jaws shut',s(stop+'return {speed=0,angry=true,blow=t>2 and t-2<1.25 and t-2 or nil,hit=.45,over=.95,look=Vector3.new(0,3,-8)}'),2.1,4,80,12,'strikes'),
 ('Full run','the back bends like a bow',s(stop+'return {speed=20}'),3,4,90,10.5,'running'),
 ('Walk','shoulders and hips pass each step on, the tail comes late',s(stop+'return {speed=5}'),3,5,65,9,'walking'),
 ('Small life','it stretches and yawns',s(stop+'return {speed=0,graze=false,act=t>1.5 and "stretch" or nil,long=3}'),1.6,20,75,9.5,'standing'),
 ('It falls','standing: the legs give, and it goes over',s(stop+'return {speed=0,dead=t>2 and t-2 or nil,fall=1}'),2.05,11,85,10,'falls, standing')],
Hare=[
 ('It hears you','head and ears go up before the body, then nothing moves but the nose',s(stop+'return {speed=0,mood=if t<3 then "feed" elseif t<3.6 then "rise" else "listen",at=Vector3.new(-14,4,-10)}'),2.95,5,75,9,'head up, alarmed'),
 ('It is off','folded over both hind legs, then one long line',s(stop+'return {speed=if t<2 then 0 else 24}'),2.0,4,90,13.5,'sets off running'),
 ('Full flight','the hind feet land ahead of the front ones, the back opens and shuts',s(stop+'return {speed=24}'),3,3,90,12,'running'),
 ('It hops','without hurry',s(stop+'return {speed=5}'),3,5,70,9,'walking'),
 ('Small life','it shakes its head, and the ears fly after it',s(stop+'return {speed=0,graze=false,act=t>2 and "shake" or nil,long=1.4}'),2.1,5,40,8.5,'shaking itself'),
 ('It falls','hit in full flight: over its chest, onto its side, the head last',s(stop+'return {speed=if t<2 then 24 else 0,dead=t>2 and t-2 or nil,fall=1}'),2.05,12,90,12,'falls, running')],
Bear=[
 ('The warning','arms wide, it roars from side to side, takes a step, and drops',s(stop+'return {speed=0,graze=false,act="scent",long=.5,angry=t>1,warn=t>1 and t<2.2,look=Vector3.new(0,3,-12)}'),1.35,12,152,17,'warns'),
 ('The blow','claws against the sky, then the paw carries the shoulder past you, the head comes last',s(stop+'return {speed=0,graze=false,act="scent",long=.5,angry=true,blow=t>2 and t-2<1.9 and t-2 or nil,hit=.8,over=1.6,look=Vector3.new(0,3,-8)}'),2.14,8,140,17,'strikes'),
 ('It hunts you','the back rounds and opens, the weight rolls over the shoulders',s(stop+'return {speed=20,angry=true}'),3,5,90,15,'running'),
 ('Walk','the whole foot on the ground, the shoulder blade comes up over the leg that carries',s(stop+'return {speed=4.5}'),3,8,60,13,'walking'),
 ('Small life','it digs for roots with a forepaw',s(stop+'return {speed=0,graze=true,act=t>2 and "rake" or nil,long=3}'),2.2,9,-150,12.5,'grazing'),
 ('It falls','standing: the forelegs give, the hips follow, the head last',s(stop+'return {speed=0,graze=false,act="scent",long=.5,dead=t>2 and t-2 or nil,fall=1}'),2.05,11,70,14.5,'falls, standing')],
Grouse=[
 ('It bursts away','down into its legs, out of them, and the wings open',s(stop+'return {speed=if t<3 then 0 else 26,mood=if t<3 then "listen" else nil,at=Vector3.new(-10,4,-6)}'),3,4,90,11,'sets off running'),
 ('Flight','whirring wings, then a glide',s(stop+'return {speed=26}'),4.3,3,40,9,None),
 ('It lands','breast up, wings against the air, and the legs take its weight',s(stop+'return {speed=if t<4 then 26 else 3}'),4,7,90,11,'stops from a run'),
 ('It walks','the head stays where it is while the body goes on',s(stop+'return {speed=3}'),3,4,80,7,'walking'),
 ('Small life','it turns its head and preens its breast',s(stop+'return {speed=0,graze=false,bird=t>1.5 and "preen" or nil}'),1.5,16,55,6.5,'standing'),
 ('It falls','hit in the air: it tumbles, lands on its breast, rolls over, the head last',s(stop+'return {speed=if t<2 then 26 else 0,dead=t>2 and t-2 or nil,fall=1}'),2.05,11,90,11,'falls, running')])[k]
coat=dict(Deer='#9c6b45',Boar='#4a3a2e',Wolf='#77736c',Hare='#a58a68',Grouse='#7a6448',Bear='#4a3527')[k];rows=''
for i,(t,sub,scene,start,step,yaw,dist,key) in enumerate(R):
    f=W/f'r{i}.luau';f.write_text(scene);d=W/f'r{i}.json';subprocess.run(['python3',W/'film.py',k,f,d,'5'],check=True,stdout=subprocess.DEVNULL)
    fr=[int(start*60)+step*j for j in range(8)];im=W/f'r{i}.png'
    json.dump(dict(w=460,h=330,actors=[dict(file=str(d),coat=coat)],frames=fr,cam=dict(rel=1,dist=dist*.94,yaw=yaw,high=3.2,look=4.9 if t=='Flight' else 3.4 if k=='Deer' or t=='The warning' and k=='Bear' else 2.6 if k=='Bear' else 3 if k=='Grouse' and dist>10 else 1.7,lag=12 if k=='Bear' else 40),out=str(im),mode='sheet',cols=8,grass=14000,fov=38),open(W/'job.json','w'))
    subprocess.run(['node',W/'shoot.js',W/'job.json'],check=True)
    n=next((l for l in num if l.startswith(k.ljust(6)) and l[6:33].strip()==key),'');v=n[33:].split()
    if not v: n='eight and a half wing beats a second'
    elif 'chest' in v: n=f'chest against hips {v[3]} studs, head against chest {v[8].rstrip(',')}, the back turns {v[11]}°'
    elif 'slip' in v: n=f'feet slide {v[v.index("slip")+1]} of a step'
    elif 'frozen' in v: n=f'{v[1]} still frames in {int(v[3])/60:.0f} s'
    else: n=f'speeds up over {v[v.index("build")+1]} frames, largest jump {float(v[v.index("jolt")+1])*100:.0f}% of top speed'
    rows+=f'<div class=r><div class=t><b>{t}</b><span>{sub}</span><i>every {step} frames · {n}</i></div><img src="data:image/png;base64,{base64.b64encode(im.read_bytes()).decode()}"></div>'
h=f'''<meta charset=utf8><style>body{{margin:0;background:#16130f;color:#e6d9bd;font-family:"EB Garamond",Georgia,"DejaVu Serif",serif;width:3000px;padding:44px 40px 30px}}h1{{font-weight:400;font-size:64px;margin:0 0 26px}}.r{{margin:0 0 22px}}.t{{display:flex;align-items:baseline;gap:24px;font-size:32px;margin-bottom:8px}}.t b{{font-weight:600;font-size:38px;color:#d9b46a}}.t i{{margin-left:auto;font-style:normal;color:#a89a7e;font-size:27px}}img{{width:100%;display:block}}</style><h1>The {k.lower()}, moment by moment</h1>{rows}'''
(W/'page.html').write_text(h)
subprocess.run(['node','-e',f"const{{chromium}}=require('playwright');(async()=>{{const b=await chromium.launch();const p=await b.newPage({{viewport:{{width:3080,height:1000}}}});await p.goto('file:///tmp/live3d/page.html');await p.screenshot({{path:'{out}',fullPage:true,type:'jpeg',quality:88}});await b.close()}})()"],check=True,cwd=W)
