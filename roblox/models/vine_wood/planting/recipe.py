"""Writes the Vine Wood's recipe (r2.lua) from the planted wood: what grows by rule, tie points on trees and vines, the vines from tree to tree. Copies the shapes for the drawing."""
import sys,os,pickle,json,re,shutil,numpy as np
sys.path[:0]=['/tmp/t6','/tmp/t5'];os.chdir('/tmp/t5');import tree,kinds,trunk3
O=pickle.load(open('/tmp/vi/out.pkl','rb'));pickle.dump(O,open('/tmp/vp/shapes.pkl','wb'));W=pickle.load(open('/tmp/vp/wood2.pkl','rb'));PC=json.load(open('/tmp/vp/pieces.json'));r=np.random.default_rng(4)
unit=lambda v:v/np.linalg.norm(v)
# ---- tie points in studs from the foot at scale 1, written as shares of a box of 100
def crown(b,lift):
    birch='Birch' in b;V=kinds.kind(b,1)['Leaves'][0][0]*[1,lift,1] if birch else tree.make(b,1)[0][0]+[0,14*(lift-1),0];q=[]
    for _ in range(900):
        a=r.uniform(0,6.283);d=(4 if birch else 7)+(9 if birch else 25)*r.random()**.7;x,z=np.cos(a)*d,np.sin(a)*d;n=V[np.hypot(V[:,0]-x,V[:,2]-z)<2.6]
        if len(n)<2:continue
        y=np.sort(n[:,1])[1]+.9
        if y<=58:q.append((x,y,z))
    q=np.array(q);o=[int(r.integers(len(q)))]
    while len(o)<16:o.append(int(np.argmax(np.min(np.linalg.norm((q[:,None]-q[o][None])*[1,.6,1],axis=2),1))))
    return q[o]
def stem(b,lift,h):
    V=trunk3.trunk(b,1)[0][0]*[1,lift,1];i=np.argsort(abs(V[:,1]-h)+.6*np.hypot(V[:,0],V[:,2]))[:12];c=np.median(V[i],0);return c[[0,2]],float(np.median(np.hypot(*(V[i]-c)[:,[0,2]].T)))
n3=lambda v:'%.3g'%round(float(v),4);HL=''
for b in ['ForestOak%d'%i for i in range(1,8)]+['ForestBirch%d'%i for i in(1,2,3)]:
    for pre,l in(('',1.9),('House',2.5)) if 'Oak' in b else (('',1.22),):
        P=['{ "%s", %s, %s, %s }'%('top' if y>39 else 'bough' if y>31 else 'low',n3(x/100),n3(y/100),n3(z/100)) for x,y,z in crown(b,l)]
        if 'Oak' in b:
            c0,r0=stem(b,l,7);c1,r1=stem(b,l,26);le=(c1-c0)/19;f=c0-le*7;rad=max(r0,r1)*.98;P.insert(0,'{ "bark", %s, 0, %s, 0, %s, %s, %s }'%(n3(f[0]/100),n3(f[1]/100),n3(rad/100),n3(le[0]),n3(le[1])))
            for i in range(7):                          # fruit close to the trunk, at the height one looks at
                h=8.5+i*1.9;c,q=stem(b,l,h);a=i*2.4+r.uniform(0,.5);P.append('{ "stem", %s, %s, %s }'%tuple(n3(v/100) for v in(c[0]+np.cos(a)*(q+.55),h,c[1]+np.sin(a)*(q+.55))))
        for red in('','Red') if 'Oak' in b else ('',):HL+='\t\tVine%s_%s%s = { %s },\n'%(pre,red,b,', '.join(P))
for n in('VineBow1','VineBow2','VineBow3'):
    V=O[n]['near']['Paint']['V'];P=[]
    for f in np.linspace(.1,.9,{'1':8,'2':10,'3':12}[n[-1]]):x=V[:,0].min()+f*np.ptp(V[:,0]);q=V[np.argsort(abs(V[:,0]-x))[:14]];P.append('{ "bow", %s, %s, %s }'%tuple(n3(v/100) for v in(x,q[:,1].mean()-.3,q[:,2].mean())))
    HL+='\t\t%s = { %s },\n'%(n,', '.join(P))
HL+='\t\tWoodWall = { %s },\n'%', '.join('{ "wall", %g, 0.5, %g }'%(round(x,3),z) for x in np.linspace(-.42,.42,7) for z in(-.5,.5))
low=lambda n:round(-min(float(m['V'][:,1].min()) for m in O[n]['near'].values())+.05,1);C=dict(Amber=(30,60),GrapeB=(45,110),Berry=(40,100),GrapeC=(28,65),Grapes=(30,60),RedM=(40,85),Straw=(25,45),VineBl=(25,55),VineBow=(50,120),Vine=(60,130));SH='';LO=[]
for n in O:
    if n.startswith(('Amber','Grape','BerryBush','RedM','Straw','Vine')):
        c=next(v for k,v in C.items() if n.startswith(k));e='Change = { %d, %d }'%c
        if n.startswith(('VineHang','VineBundle','Grapes','GrapeCl')):LO.append('%s = %s'%(n,low(n)))
        if n.startswith('VineWrap'):e+=', Wraps = %s'%dict(VineWrap1=2.55,VineWrap2=3.5)[n]
        if n.startswith('VineBow'):e+=', Span = { %s }'%', '.join('%.2f'%v for v in W['SPAN'][n])
        SH+=f'\t\t{n} = {{ {e} }},\n'
TH=', '.join('{ %.0f, %.0f, 2, 2, 0 }'%tuple(q) for q in W['THK']);ST=', '.join('{ %.0f, %.0f, 2, 2, 0 }'%(p[1],p[3]) for p in PC if p[0].startswith('Broken'));SP=',\n\t\t\t'.join(', '.join('{ %g, %g, %g, %g, %g, %g, %d }'%tuple(q) for q in W['SPANS'][i:i+6]) for i in range(0,len(W['SPANS']),6))
open('/tmp/vp/r2.lua','w').write('''-- The Vine Wood: everything small and every vine, laid by rule near the player. Stored as pieces are only tree houses, gate and broken columns.
-- Plants stand in thickets round trunks, ruins and along the paths, with open ground between. Written by roblox/models/vine_wood/planting/recipe.py.
return {
	Wood = "Vine", Foot = true, Replaces = true, Edge = 110, Outside = 50,
	Shapes = {
'''+SH+'''	},
	Hosts = { -- tree points are shares of a box of 100 studs standing on the tree's pivot, times its scale; bark: x, y, z, turn, trunk's radius, lean
'''+HL+'''	},
	Long = { '''+', '.join(LO)+''' }, -- studs each hangs down at scale 1
	Things = { Thicket = { '''+TH+''' }, Stone = { '''+ST+''' } },
	Layers = {
		{ Kinds = { "VineBow1", "VineBow2", "VineBow3" }, Seen = 300, Spans = {
			'''+SP+''' } },
		{ Kinds = { "GrapeBush1", "GrapeBush2", "GrapeBush3" }, Cell = 10, Base = 0.02, Patch = 0.1, Scale = 30, Seed = 41, By = { Thicket = { 16, 0.9 }, Stone = { 11, 0.36 }, Trunk = { 10, 0.14 } }, Path = 4.5, Verge = { 15, 0.1 }, Size = { 0.75, 1.15 }, Room = 4, Clear = 2.2, Seen = 200 },
		{ Kinds = { "BerryBush1", "BerryBush2" }, Cell = 10, Base = 0.02, Patch = 0.1, Scale = 26, Seed = 47, By = { Thicket = { 20, 0.35 }, Stone = { 12, 0.22 }, Trunk = { 11, 0.13 } }, Path = 4, Verge = { 12, 0.1 }, Size = { 0.75, 1.15 }, Room = 3.2, Clear = 2, Seen = 160 },
		{ Kinds = { "RedMonstera1", "RedMonstera2", "RedMonstera3" }, Cell = 5.2, Base = -0.07, Patch = 0.58, Scale = 21, Seed = 5, By = { Trunk = { 15, 0.75 }, Stone = { 14, 0.8 }, Thicket = { 14, 0.6 } }, Path = 2.6, Verge = { 11, 0.45 }, Size = { 0.6, 1.1 }, Room = 2.3, Clear = 1.5, Seen = 120 },
		{ Kinds = { "RedMonstera4" }, Cell = 3.3, Base = -0.08, Patch = 0.56, Scale = 21, Seed = 5, By = { Trunk = { 13, 0.65 }, Stone = { 12, 0.7 }, Thicket = { 12, 0.5 } }, Path = 1.6, Verge = { 8, 0.45 }, Size = { 0.6, 1.1 }, Room = 1.3, Clear = 0.9, Seen = 85 },
		{ Kinds = { "Strawberry1", "Strawberry2", "Strawberry3" }, Cell = 2.5, Base = -0.02, Patch = 0.62, Scale = 13, Seed = 9, By = { Trunk = { 12, 0.5 }, Stone = { 11, 0.6 } }, Path = 0.9, Verge = { 7, 0.55 }, Size = { 0.8, 1.35 }, Room = 0.9, Clear = 0.5, Seen = 60, Slope = true },
		{ Kinds = { "VineCreep1", "VineCreep2" }, Cell = 8, Base = 0.04, Patch = 0.4, Scale = 29, Seed = 15, By = { Trunk = { 12, 0.5 }, Stone = { 10, 0.5 } }, Path = 1.5, Size = { 0.7, 1.1 }, Room = 2.5, Clear = 1, Seen = 100, Slope = true },
		{ Kinds = { "AmberCap1", "AmberCap2", "AmberCap3" }, Cell = 1.8, Base = -0.3, Patch = 0.5, Scale = 7, Seed = 19, By = { Trunk = { 7, 0.5 }, Stone = { 6, 0.5 } }, Path = 0.8, Size = { 0.8, 1.7 }, Room = 0.35, Clear = 0.2, Seen = 55 },
		{ Kinds = { "AmberCap1", "AmberCap2", "AmberCap3" }, Cell = 4.4, Base = -0.02, Patch = 0.4, Scale = 18, Seed = 23, By = { Trunk = { 8, 0.34 }, Stone = { 7, 0.4 } }, Path = 2.5, Size = { 1.9, 3.1 }, Room = 1.4, Clear = 0.8, Seen = 150 }, -- the big ones: the wood's lights at night
		{ Hook = "bark", Kinds = { "VineWrap1", "VineWrap2" }, Share = 0.72, Most = 1, Seen = 260 },
		{ Hook = "stem", Kinds = { "GrapeCluster1", "GrapeCluster2", "GrapeCluster3", "GrapeCluster4" }, Share = 0.3, Most = 3, Size = { 0.85, 1.15 }, Seen = 130 },
		{ Hook = "top", Kinds = { "VineHang6", "VineHang7", "VineHang6", "VineHang7", "VineHang5" }, Share = 0.5, Most = 4, Size = { 0.85, 1.05 }, Seen = 260, Sway = 2 },
		{ Hook = "bough", Kinds = { "VineHang4", "VineHang5", "VineBundle1", "VineBundle2" }, Share = 0.5, Most = 4, Size = { 0.85, 1.1 }, Seen = 240, Sway = 2 },
		{ Hook = "low", Kinds = { "VineHang1", "VineHang2", "VineHang3", "VineHang1", "VineBundle2" }, Share = 0.5, Most = 4, Size = { 0.85, 1.2 }, Seen = 180, Sway = 4 },
		{ Hook = "bow", Kinds = { "VineHang1", "VineHang2", "VineHang3" }, Share = 0.35, Most = 4, Size = { 0.7, 1.15 }, Seen = 160, Sway = 4 },
		{ Hook = "bow", Kinds = { "VineBlossom" }, Share = 0.3, Most = 3, Size = { 0.9, 1.3 }, Seen = 80 },
		{ Hook = "bow", Kinds = { "GrapeCluster1", "GrapeCluster2", "GrapeCluster4", "GrapeCluster3", "GrapeCluster1" }, Share = 0.5, Most = 5, Size = { 0.9, 1.25 }, Seen = 130, Sway = 3 },
		{ Hook = "wall", Kinds = { "VineHang1", "VineHang2", "VineHang3" }, Share = 0.35, Most = 5, Size = { 0.8, 1.1 }, Seen = 160 },
		{ Hook = "wall", Kinds = { "GrapeCluster1", "GrapeCluster2", "GrapeCluster3" }, Share = 0.35, Most = 4, Size = { 0.8, 1.05 }, Seen = 110 },
	},
}
''');print('recipe',os.path.getsize('/tmp/vp/r2.lua'))
