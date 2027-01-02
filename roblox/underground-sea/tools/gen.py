"""python3 gen.py : all three packs. Pack 1 the ten islands (turn/1 to 4), pack 2 the eight new places and the roof of stars (turn/5, 6), pack 3 the core's hall (turn/7, 8); scripts and check serve all"""
import json,glob,re,os,math
M='/mnt/project-files/underground-sea/models/'; base=open('base.lua').read(); OUT='/tmp/pk/turn/'
R=json.load(open(M+'pieces.json')); surf=json.load(open('surf.json')); T={}; TB={}
for f in ('res_files_0','res_files_1','res_props'): T.update(json.load(open(f+'.json')))
for f in ('res_files_0','res_files_1'): TB.update(json.load(open('/tmp/pk2/'+f+'.json')))
TC=json.load(open('/tmp/pk3/res.json')); surfC=json.load(open('/tmp/pk3/surf.json')); CUTS=json.load(open('/tmp/pk3/split.json'))
surfB=json.load(open('/tmp/pk2/surf.json'))
NAKED=re.compile(r'^(Bush|Fern|Drape|Washing|Pennant|LampString|RopeSpan|RopeFall|RopeNet|Net\d|Birds|BirdFly|SparRag|Awning\d|SilkEdge|MooringSail|LampHook|HangingLamp|ShipLantern|BottleLamp|OilFlask|BrassScales|RopeCoil|Slide_rope|Weed|TornRope|Worms\d|Lamps\d|LampOne|Garland|SilkRack|LittleBells|BellLink|FishLine|Shoal|CradleRope|DropRope|LeeRope|RopeDown|SkinRope|Rag|WallHook|Shells|Pearls|Scar|Marks|Mark|Mussels|DripGroup\d|Stars\w+|Tooth\w)$')
HULL=re.compile(r'^(Boulder\d|GlassTeeth\d|Ore\w+|Bollard|Anvil|Anchor|Fang|MarkStone|GreasePot|QuenchTub)$'); BOX=re.compile(r'^(SeaCrate|SeaBarrel|SeaSack|Barrel|CrewChest|IronStove|KeeperCot|HullBench|ChartTable|Lectern|OilRack)$')
own=lambda i,p: f'{i}.{p}' if any(v['piece']==f'{i}/{p}' for v in ALL) else p
ALL=list(T.values())+list(TB.values())+list(TC.values())
def hit(piece,s):
    b=piece.split('/')[-1]
    if any(v['piece']==piece for v in TC.values()): return 0 if re.match(r'Cup|CometNeedle|Brow|Eye|Heat',b) else 2 if b=='Shard' else 3
    if NAKED.match(b) or s in('glow','lamp','green','flame','worm','wormdim','Glow','Pane'): return 0
    return 1 if BOX.match(b) else 2 if HULL.match(b) else 3
q=lambda x:f'"{x}"'; num=lambda x:f'{x:g}'
def library(T,surf,name):
    F={}
    for n,v in T.items(): F.setdefault(v['file'],[]).append((v['piece'].replace('/','.'),v['surface'],*v['centre'],*v['size'],hit(v['piece'],v['surface'])))
    body='\n'.join(f'\t{f} = {{\n'+''.join('\t\t{ '+', '.join([q(a),q(b)]+[num(x) for x in r])+' },\n' for a,b,*r in L)+'\t},' for f,L in sorted(F.items()))
    both=[k for k,v in R.items() if v.get('both_sides')]; bothn=[v['piece'].replace('/','.') for v in T.values() if v['piece'].split('/')[-1] in both]
    open(OUT+name,'w').write(open('library.lua').read().replace('--@BASE',base).replace('--@FILES',body).replace('--@SURF',', '.join(map(q,surf))).replace('--@BOTH',', '.join(f'["{k}"] = true' for k in sorted(set(bothn))))); return len(F)
nf=library(T,surf,'1_library.lua'),library(TB,surfB,'5_library_new_places.lua'),library(TC,surfC,'7_library_core.lua')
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
('LongWall','long-wall',"Long Wall's gap",9770,3412,180,'longwall',2400,0,[]),
# pack 2
('BellColumn','bell-column','The Bell Column',-1710,-6150,0,'column',1600,0,[]),
('BreathingWater','breathing-water','The Breathing Water',-13900,3770,0,'breath',1600,0,[]),
('LowRoof','low-roof','The Low Roof',-9820,-5000,0,'lowroof',1600,0,[]),
('LampField','lamp-field','The Lamp Field',3600,-3000,0,'lampfield',1600,0,[]),
('Upright','upright','The Upright',-2200,-900,0,'upright',1600,0,[]),
('GiantsTools','giants-tools',"The Giant's Tools",-3900,1200,0,'tools',1600,0,[]),
('PaleBanks','pale-banks','The Pale Banks',-5710,-2530,0,'banks',1600,0,[]),
('DriftLine','drift-line','The Drift Line',5100,2600,0,'drift',2400,0,[]),
# pack 3: straight under the whirlpool, 3,400 deeper than the sea; WIDE is not used, its water is a ring
('CoreHall','core-hall',"The Core's Hall",9770,2260,0,None,0,0,[])]
HALL=dict(sea=-6400,arrive=(-2320,-1200),look=(0,0))
UP={'BreathingWater':25}                    # its sea lies at -25 of its own model
def rises(name,p): return name=='BreathingWater' and (re.match(r'Back\d$|Vent$|Lid$',p['piece']) or p['pos'][0]<-140)
SEA=-3000; W=[]
if not os.path.exists('info_halfway.json'):
    s=open('/tmp/k/halfway.py').read().split('\n'); ns={}
    for l in s:
        if re.match(r'PATH2?=',l): exec(l.split('  #')[0],{},ns)
    json.dump(dict(folder='halfway-rock',ways={'up to the tower':ns['PATH'],'to the boat':ns['PATH2']}),open('info_halfway.json','w'))
def world(p,x0,z0,turn,up=0,sea=SEA): a=math.radians(turn); X,Z=p[0],-p[1]; return x0+X*math.cos(a)+Z*math.sin(a),sea+up+p[2],z0-X*math.sin(a)+Z*math.cos(a)
for k,(name,folder,title,x,z,turn,info,wide,sh,fires) in enumerate(ISL):
    d=json.load(open(f'{M}{folder}/placement.json')); P=[p for p in d['pieces'] if p['piece']!='FarColumn']; hall=name=='CoreHall'; sea=HALL['sea'] if hall else SEA
    if hall: P=[dict(p,piece=n) for p in P for n in([f"{p['piece']}p{i}" for i in range(CUTS[p['piece']])] if p['piece'] in CUTS else [p['piece']])]+[dict(piece='Raft',pos=[*HALL['arrive'],0],yaw=20,scale=1,tilt=0,lean=0)]
    up=UP.get(name,0); placed={p['piece'] for p in P}; P+=[dict(piece=n.split('/')[1],pos=[0,0,0],yaw=0,scale=1,tilt=0,lean=0) for n in sorted({v['piece'] for v in ALL}) if n.startswith(folder+'/') and n.split('/')[1] not in placed]; names=sorted({own(folder,p['piece']) for p in P}); idx={n:i+1 for i,n in enumerate(names)}; rows=[]
    for p in P:
        lit=p.get('power',0) or 12 if (p.get('lit') or (p.get('power') and not p.get('real')) or p['piece'] in('ShoreFire','IronStove') and p.get('real')) else (0 if 'lit' not in p else -1)
        if p['piece'] in('ShoreFire','IronStove') and 'power' not in p: lit=40 if p['piece']=='ShoreFire' else 14
        rows.append(' '.join(num(round(v,3)) for v in (idx[own(folder,p['piece'])],*p['pos'],p['yaw'],p['scale'],p['tilt'],p['lean'],lit)+((1,) if rises(name,p) else ())))
    s=open('island.lua').read()
    for a,b in {'--@BASE':base,'@NAME':name,'@TITLE':title,'@ORIGIN':f'{x}, {sea+up}, {z}','@TURN':str(turn),'@SKIN':', '.join(f'{a} = "{b}"' for a,b in (d.get('surfaces') or {}).items()),'@PIECES':', '.join(map(q,names)),'@LAY':'\n'.join(rows),'@SEA':str(sea),'@FIRES':', '.join('{ '+', '.join(map(str,f))+' }' for f in fires)}.items(): s=s.replace(a,b)
    s=s.replace('WIDE, DEEP = -3000, 1600, 40',f'WIDE, DEEP = -3000, {wide}, 40')
    if hall: s=s.replace('local RING = nil','local RING = { 1200, 3200, 5000 }')
    open(f'{OUT}{2 if k<10 else 8 if hall else 6}_island_{k+1:02d}_{name}.lua','w').write(s)
    if hall: W.append((name,title,x,z,wide,{})); continue
    ways=json.load(open(f'{"" if k<10 else "/tmp/pk2/"}info_{info}.json'))['ways']; W.append((name,title,x,z,wide,{w:[world(p,x,z,turn,up) for p in L] for w,L in ways.items()}))
json.dump(W,open('ways.json','w')); print(nf,'files',len(T),len(TB),len(TC),'meshes',[os.path.getsize(f) for f in sorted(glob.glob(OUT+'*'))])
v3=lambda p:f'Vector3.new({p[0]:.1f}, {p[1]:.1f}, {p[2]:.1f})'
isl=''
for n,t,x,z,w,ways in W:
    if n=='CoreHall': a,b=[world((*HALL[k],0),x,z,0,0,HALL['sea']) for k in('arrive','look')]; isl+=f'\t\t{{ name = "{n}", title = "{t}", arrive = {v3(a)}, look = {v3(b)}, sea = {HALL["sea"]} }}, -- no landing: one stands on a raft and looks\n'; continue
    L=ways['landing to the pier'][::-1] if n=='BellColumn' else next(iter(ways.values())); isl+=f'\t\t{{ name = "{n}", title = "{t}", arrive = {v3(L[0])}, look = {v3(L[1])} }},\n'
data=f'''-- Purpose: the places and the light of the sea under the continent (static data).
-- Dependencies: none. Public: .Sea, .Top, .FallAt, .Islands, .Look, .SkyGui. A new island goes into Islands and appears in the F2 menu by itself.
return {{
	Sea = -3000, -- height of its water
	Top = -1500, -- a camera below this is under the continent
	FallAt = -500, -- the height where the engine took fallen bodies before
	SkyGui = "SkyBodies", -- the suns and the moon are drawn on this ScreenGui
	Look = {{
		Ambient = Color3.fromRGB(146, 169, 179), Exposure = 0.5, Shine = 0.12, -- seen in the game: enough to find your feet; the lamps do the rest
		Mist = Color3.fromRGB(24, 38, 45), FogEnd = 3000, Curtain = 3100, Lid = -1500, Floor = -3000, -- Curtain: how far off the mist closes the view
		Water = Color3.fromRGB(36, 58, 66), Far = Color3.fromRGB(30, 44, 50),
	}},
	Core = {{ -- the hall of the core, 3,400 under the sea: its own light, and all of it stays loaded for whoever is in it
		Island = "CoreHall", Top = -4100, Sea = -6400,
		Look = {{
			Ambient = Color3.fromRGB(195, 156, 122), Exposure = 0.55, Shine = 0.1,
			Mist = Color3.fromRGB(70, 42, 24), FogEnd = 9000, Curtain = 8900, Lid = -3250, Floor = -6400,
			Water = Color3.fromRGB(56, 37, 25),
		}},
	}},
	Rise = {{ Island = "BreathingWater", Depth = 150, Moves = 60, UpFor = 360, DownFor = 1980 }}, -- the back: up every 40 minutes, for six
	Roof = {{
		Height = -1560, -- the plane of the stars
		Tile = 2000, Reach = 2, -- one mesh covers this square; so many squares in each direction
		TeethEvery = 1400, TeethReach = 4, TeethChance = 0.45, -- hanging rock: one in each square of this size, where chance allows
		KeepFree = 1100, -- none this near an island's middle
		Cold = Color3.fromRGB(150, 190, 215), Warm = Color3.fromRGB(255, 190, 120), Rock = Color3.fromRGB(16, 21, 24),
	}},
	Calls = {{ -- rows of the F2 menu that are no island
		{{ op = "back", title = "The One Who Breathes", text = "BACK UP OR DOWN, TAKES A MINUTE", button = "Move" }},
	}},
	Islands = {{
{isl}	}},
}}
'''
s=open('scripts.lua').read()
for a,b in {'--@BASE':base,'@DATA':data,'@ROOF':open('code/BelowRoof.lua').read(),'@SERVER':open('code/BelowServer.lua').read(),'@CLIENT':open('code/BelowClient.lua').read()}.items(): s=s.replace(a,b)
open(OUT+'3_scripts.lua','w').write(s); open('code/Below.lua','w').write(data)
wl=''.join(f'\t{{ "{n}", {{ '+', '.join('{ "'+w+'", '+', '.join('{ %.1f, %.1f, %.1f }'%tuple(p) for p in L)+' }' for w,L in ways.items())+' } },\n' for n,t,x,z,w_,ways in W)
open(OUT+'4_check.lua','w').write(open('check.lua').read().replace('--@BASE',base).replace('@WAYS\n',wl))
