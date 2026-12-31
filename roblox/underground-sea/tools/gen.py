import json,glob,re,os,math
M='/mnt/project-files/underground-sea/models/'; base=open('base.lua').read(); OUT='/tmp/pk/turn/'
R=json.load(open(M+'pieces.json')); surf=json.load(open('surf.json')); T={}
for f in ('res_files_0','res_files_1','res_props'): T.update(json.load(open(f+'.json')))
NAKED=re.compile(r'^(Bush|Fern|Drape|Washing|Pennant|LampString|RopeSpan|RopeFall|RopeNet|Net\d|Birds|BirdFly|SparRag|Awning\d|SilkEdge|MooringSail|LampHook|HangingLamp|ShipLantern|BottleLamp|OilFlask|BrassScales|RopeCoil|Slide_rope)$')
HULL=re.compile(r'^(Boulder\d|GlassTeeth\d|Ore\w+|Bollard|Anvil|Anchor|Fang|MarkStone|GreasePot|QuenchTub)$'); BOX=re.compile(r'^(SeaCrate|SeaBarrel|SeaSack|Barrel|CrewChest|IronStove|KeeperCot|HullBench|ChartTable|Lectern|OilRack)$')
own=lambda i,p: f'{i}.{p}' if any(v['piece']==f'{i}/{p}' for v in T.values()) else p
def hit(piece,s):
    b=piece.split('/')[-1]
    if NAKED.match(b) or s in('glow','lamp','green','flame','Glow','Pane'): return 0
    return 1 if BOX.match(b) else 2 if HULL.match(b) else 3
F={}
for n,v in T.items(): F.setdefault(v['file'],[]).append((v['piece'].replace('/','.'),v['surface'],*v['centre'],*v['size'],hit(v['piece'],v['surface'])))
q=lambda x:f'"{x}"'; num=lambda x:f'{x:g}'
body='\n'.join(f'\t{f} = {{\n'+''.join('\t\t{ '+', '.join([q(a),q(b)]+[num(x) for x in r])+' },\n' for a,b,*r in L)+'\t},' for f,L in sorted(F.items()))
both=[k for k,v in R.items() if v.get('both_sides')]; bothn=[v['piece'].replace('/','.') for v in T.values() if v['piece'].split('/')[-1] in both]
lib=open('library.lua').read().replace('--@BASE',base).replace('--@FILES',body).replace('--@SURF',', '.join(map(q,surf))).replace('--@BOTH',', '.join(f'["{k}"] = true' for k in sorted(set(bothn)))); open(OUT+'1_library.lua','w').write(lib)
ISL=[ # name, folder, title, x, z, turn, info, water width, water shift z, fires(x,y,z,range), look for the arrival (yaw is set to the next way point)
('RopeHarbour','rope-harbour','Rope Harbour',-12400,-2400,0,'harbour',1600,0,[(66,-50,15,40)]),
('HalfwayRock','halfway-rock','Halfway Rock',1130,-2525,0,'halfway',1600,0,[]),
('HearthSpur','hearth-spur','Hearth Spur',-5990,4040,0,'spur',1600,0,[(0,-6,16,48)]),
('Spine','spine','The Spine',-8450,1850,90,'spine',2400,0,[]),
('QuietIsle','quiet-isle','Quiet Isle',-7360,-5130,0,'quiet',1600,0,[]),
('FallsIsle','falls-isle',"Falls' Isle",5930,-1020,0,'falls',1600,0,[]),
('Tether','tether','The Tether',7800,-2900,0,'tether',1600,0,[]),
('Coil','coil','The Coil',12900,-600,0,'coil',1600,0,[]),
('BurningShore','burning-shore','Burning Shore',10500,-5500,0,'shore',1600,0,[(-19,49,28,60),(-34,10,34,60)]),
('LongWall','long-wall',"Long Wall's gap",9770,3412,180,'longwall',2400,0,[])]
SEA=-3000; W=[]
if not os.path.exists('info_halfway.json'):
    s=open('/tmp/k/halfway.py').read().split('\n'); ns={}
    for l in s:
        if re.match(r'PATH2?=',l): exec(l.split('  #')[0],{},ns)
    json.dump(dict(folder='halfway-rock',ways={'up to the tower':ns['PATH'],'to the boat':ns['PATH2']}),open('info_halfway.json','w'))
def world(p,x0,z0,turn): a=math.radians(turn); X,Z=p[0],-p[1]; return x0+X*math.cos(a)+Z*math.sin(a),SEA+p[2],z0-X*math.sin(a)+Z*math.cos(a)
for k,(name,folder,title,x,z,turn,info,wide,sh,fires) in enumerate(ISL):
    d=json.load(open(f'{M}{folder}/placement.json')); P=d['pieces']; placed={p['piece'] for p in P}; P+=[dict(piece=n.split('/')[1],pos=[0,0,0],yaw=0,scale=1,tilt=0,lean=0) for n in sorted({v['piece'] for v in T.values()}) if n.startswith(folder+'/') and n.split('/')[1] not in placed]; names=sorted({own(folder,p['piece']) for p in P}); idx={n:i+1 for i,n in enumerate(names)}; rows=[]
    for p in P:
        lit=p.get('power',0) or 12 if (p.get('lit') or (p.get('power') and not p.get('real')) or p['piece'] in('ShoreFire','IronStove') and p.get('real')) else (0 if 'lit' not in p else -1)
        if p['piece'] in('ShoreFire','IronStove') and 'power' not in p: lit=40 if p['piece']=='ShoreFire' else 14
        rows.append(' '.join(num(round(v,3)) for v in (idx[own(folder,p['piece'])],*p['pos'],p['yaw'],p['scale'],p['tilt'],p['lean'],lit)))
    s=open('island.lua').read()
    for a,b in {'--@BASE':base,'@NAME':name,'@TITLE':title,'@ORIGIN':f'{x}, {SEA}, {z}','@TURN':str(turn),'@SKIN':', '.join(f'{a} = "{b}"' for a,b in (d.get('surfaces') or {}).items()),'@PIECES':', '.join(map(q,names)),'@LAY':'\n'.join(rows),'@SEA':str(SEA),'@FIRES':', '.join('{ '+', '.join(map(str,f))+' }' for f in fires)}.items(): s=s.replace(a,b)
    s=s.replace('WIDE, DEEP = -3000, 1600, 40',f'WIDE, DEEP = -3000, {wide}, 40')
    open(f'{OUT}2_island_{k+1:02d}_{name}.lua','w').write(s)
    ways=json.load(open(f'info_{info}.json'))['ways']; W.append((name,title,x,z,wide,{w:[world(p,x,z,turn) for p in L] for w,L in ways.items()}))
json.dump(W,open('ways.json','w')); print(len(F),'files',len(T),'meshes',[os.path.getsize(f) for f in sorted(glob.glob(OUT+'*'))])
v3=lambda p:f'Vector3.new({p[0]:.1f}, {p[1]:.1f}, {p[2]:.1f})'
isl=''
for n,t,x,z,w,ways in W:
    L=next(iter(ways.values())); isl+=f'\t\t{{ name = "{n}", title = "{t}", arrive = {v3(L[0])}, look = {v3(L[1])} }},\n'
data=f'''-- Purpose: the places and the light of the sea under the continent (static data).
-- Dependencies: none. Public: .Sea, .Top, .FallAt, .Islands, .Look, .SkyGui. A new island goes into Islands and appears in the F2 menu by itself.
return {{
	Sea = -3000, -- height of its water
	Top = -1500, -- a camera below this is under the continent
	FallAt = -500, -- the height where the engine took fallen bodies before
	SkyGui = "SkyBodies", -- the suns and the moon are drawn on this ScreenGui
	Look = {{
		Ambient = Color3.fromRGB(20, 29, 34), Exposure = 0.15, Shine = 0.12, -- enough to find your feet; the lamps do the rest
		Density = 0.38, Haze = 1.6, Mist = Color3.fromRGB(30, 48, 57), MistFar = Color3.fromRGB(10, 17, 21),
		Water = Color3.fromRGB(9, 18, 22),
	}},
	Islands = {{
{isl}	}},
}}
'''
s=open('scripts.lua').read()
for a,b in {'--@BASE':base,'@DATA':data,'@SERVER':open('code/BelowServer.lua').read(),'@CLIENT':open('code/BelowClient.lua').read()}.items(): s=s.replace(a,b)
open(OUT+'3_scripts.lua','w').write(s); open('code/Below.lua','w').write(data)
wl=''.join(f'\t{{ "{n}", {{ '+', '.join('{ "'+w+'", '+', '.join('{ %.1f, %.1f, %.1f }'%tuple(p) for p in L)+' }' for w,L in ways.items())+' } },\n' for n,t,x,z,w_,ways in W)
open(OUT+'4_check.lua','w').write(open('check.lua').read().replace('--@BASE',base).replace('@WAYS\n',wl))
