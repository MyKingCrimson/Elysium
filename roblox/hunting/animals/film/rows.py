"""python3 rows.py Deer|Boar|Wolf OUT.jpg : one page of stills, each row one movement at close moments (film.py + shoot.js, paths of this machine), with the numbers of smooth.py beside it (SMOOTH = its output)."""
import sys,json,subprocess,pathlib,base64,os
k,out=sys.argv[1:3];W=pathlib.Path('/tmp/live3d');num=open(os.environ.get('SMOOTH','/tmp/smooth.txt')).read().splitlines()
L='look=Vector3.new(%s)'
def s(body): return 'function SCENE(t) %s end'%body
stop='if t>7 then return nil end '
R=dict(Deer=[
 ('It hears you','feeding, then the head comes up before the body, and it stands',s(stop+'return {speed=0,mood=if t<3 then "feed" elseif t<3.6 then "rise" else "listen",at=Vector3.new(-14,4,-10)}'),2.95,4,75,13.5,'head up, alarmed'),
 ('It leaps away','down into the hind legs, and out of them',s(stop+'return {speed=if t<2 then 0 else 24,mood=if t<2 then "listen" else nil,at=Vector3.new(-14,4,-10)}'),1.95,4,90,14,'sets off running'),
 ('Full flight','one bound: the back gathers and stretches, all four feet off the ground',s(stop+'return {speed=24}'),3,4,90,14,'at 24 studs a second'),
 ('Walk','each foot on its own beat, the weight passes from side to side',s(stop+'return {speed=5}'),3,6,70,13,'at 5 studs a second'),
 ('Small life','it bends round and nibbles at its flank',s(stop+'return {speed=0,graze=false,act=t>1 and "flank" or nil,hand=1,long=3}'),1.1,17,60,12.5,'standing'),
 ('It falls','hit in full flight: the chest goes first, the rest comes after',s(stop+'return {speed=if t<2 then 24 else 0,dead=t>2 and t-2 or nil,fall=1}'),2.05,6,90,15,'falls, running')],
Boar=[
 ('It roots','leans in, drives the snout through the earth, and throws it up',s(stop+'return {speed=0,graze=true,act=t>2 and "shove" or nil,long=2}'),2.1,13,75,9,'grazing'),
 ('It shakes itself','from the head to the tail, and it dies away',s(stop+'return {speed=0,graze=false,act=t>2 and "shake" or nil,long=1.3}'),2.2,4,140,8.5,'standing'),
 ('The warning','faces you, bristles up, one hoof scrapes',s(stop+'return {speed=0,angry=t>1,warn=t>1,look=Vector3.new(0,3,-8)}'),1.05,6,62,9,'warns'),
 ('The charge','off the hind legs, tail up',s(stop+'return {speed=if t<2 then 0 else 17,angry=true,look=Vector3.new(0,3,-20)}'),2,4,90,10,'sets off running'),
 ('The blow','weight back, one drive, the tusks rip up and aside',s(stop+'return {speed=0,angry=true,blow=t>2 and t-2<1.45 and t-2 or nil,hit=.55,over=1.15,look=Vector3.new(0,3,-8)}'),2.2,5,75,11.5,'strikes'),
 ('It falls','the forelegs give, then it rolls over its shoulder',s(stop+'return {speed=if t<2 then 17 else 0,dead=t>2 and t-2 or nil,fall=-1}'),2.05,7,80,13,'falls, running')],
Wolf=[
 ('It circles you','head low, eyes on you, the feet cross',s(stop+'return {speed=6,turn=.9,angry=true,at=Vector3.new(-6.5,3,-6)}'),2,6,-125,9.5,'at 9 studs a second'),
 ('The spring','gathers, leaves the ground, lands, and the jaws shut',s(stop+'return {speed=0,angry=true,blow=t>2 and t-2<1.25 and t-2 or nil,hit=.45,over=.95,look=Vector3.new(0,3,-8)}'),2.1,4,80,12,'strikes'),
 ('Full run','the back bends like a bow',s(stop+'return {speed=20}'),3,4,90,10.5,'at 20 studs a second'),
 ('Walk','shoulders and hips pass each step on, the tail comes late',s(stop+'return {speed=5}'),3,6,70,9.5,'at 5 studs a second'),
 ('Small life','it stretches and yawns',s(stop+'return {speed=0,graze=false,act=t>1.5 and "stretch" or nil,long=3}'),1.6,20,75,9.5,'standing'),
 ('It falls','standing: the legs give, and it goes over',s(stop+'return {speed=0,dead=t>2 and t-2 or nil,fall=-1}'),2.05,8,75,10,'falls, standing')])[k]
coat=dict(Deer='#9c6b45',Boar='#4a3a2e',Wolf='#77736c')[k];rows=''
for i,(t,sub,scene,start,step,yaw,dist,key) in enumerate(R):
    f=W/f'r{i}.luau';f.write_text(scene);d=W/f'r{i}.json';subprocess.run(['python3',W/'film.py',k,f,d,'5'],check=True,stdout=subprocess.DEVNULL)
    fr=[int(start*60)+step*j for j in range(8)];im=W/f'r{i}.png'
    json.dump(dict(w=460,h=330,actors=[dict(file=str(d),coat=coat)],frames=fr,cam=dict(rel=1,dist=dist*.94,yaw=yaw,high=3.2,look=3.4 if k=='Deer' else 1.7,lag=40),out=str(im),mode='sheet',cols=8,grass=14000,fov=38),open(W/'job.json','w'))
    subprocess.run(['node',W/'shoot.js',W/'job.json'],check=True)
    n=next(l for l in num if l.startswith(k) and l[6:33].strip()==key);v=n[33:].split()
    if 'slip' in v: n=f'feet slide {v[v.index("slip")+1]} of a step'
    elif 'frozen' in v: n=f'{v[1]} still frames in {int(v[3])/60:.0f} s'
    else: n=f'speeds up over {v[v.index("build")+1]} frames, largest jump {float(v[v.index("jolt")+1])*100:.0f}% of top speed'
    rows+=f'<div class=r><div class=t><b>{t}</b><span>{sub}</span><i>every {step} frames · {n}</i></div><img src="data:image/png;base64,{base64.b64encode(im.read_bytes()).decode()}"></div>'
h=f'''<meta charset=utf8><style>body{{margin:0;background:#16130f;color:#e6d9bd;font-family:"EB Garamond",Georgia,"DejaVu Serif",serif;width:3000px;padding:44px 40px 30px}}h1{{font-weight:400;font-size:64px;margin:0 0 26px}}.r{{margin:0 0 22px}}.t{{display:flex;align-items:baseline;gap:24px;font-size:32px;margin-bottom:8px}}.t b{{font-weight:600;font-size:38px;color:#d9b46a}}.t i{{margin-left:auto;font-style:normal;color:#a89a7e;font-size:27px}}img{{width:100%;display:block}}</style><h1>The {k.lower()}, moment by moment</h1>{rows}'''
(W/'page.html').write_text(h)
subprocess.run(['node','-e',f"const{{chromium}}=require('playwright');(async()=>{{const b=await chromium.launch();const p=await b.newPage({{viewport:{{width:3080,height:1000}}}});await p.goto('file:///tmp/live3d/page.html');await p.screenshot({{path:'{out}',fullPage:true,type:'jpeg',quality:88}});await b.close()}})()"],check=True,cwd=W)
