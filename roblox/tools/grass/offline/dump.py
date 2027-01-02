#!/usr/bin/env python3
"""dump.py <version> <x> <z> <out.json> [look 0/1] [quality]: runs a version's whole grass offline at a real spot of the map and writes every drawn part."""
import sys,subprocess,json,os,re
V,X,Z,OUT=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]),sys.argv[4]
LOOK=int(sys.argv[5]) if len(sys.argv)>5 else 1; QL=int(sys.argv[6]) if len(sys.argv)>6 else 3
H='/tmp/h/'; R='/home/user/Elysium/roblox/'
B=H+'pt1b/ReplicatedStorage.'
src={n:B+n+'.lua' for n in('GrassBiomes','GrassField','GrassMeadowMeshes','GrassMeadow','WorldTouch','GrassRings','GrassTouch','GrassCarpet','GrassSystem','SeaField','Arrivals','MeadowMap','GrassReactions')}
S=H+'pt1b/ServerStorage.'
src['SeaField']='/tmp/q/seafield.lua'; src['Arrivals']='/tmp/q/arrivals.lua'
if V=='carpet':
    for n in('GrassBiomes','GrassCarpet','GrassSystem','GrassField'): src[n]=H+'main24a/ReplicatedStorage.'+n+'.lua'
    for n in('GrassMeadow','GrassRings','GrassTouch','MeadowMap'): del src[n]
elif V=='round1':
    for n in('GrassMeadow','GrassRings','GrassTouch','GrassSystem'): src[n]=S+'GrassBefore2d.'+n+'.lua'
    del src['MeadowMap']
elif V=='round2':
    for n in('GrassMeadow','GrassRings','GrassSystem'): src[n]=S+'GrassBeforeMix.'+n+'.lua'
    del src['MeadowMap']
elif V=='new':
    for n in('GrassMeadow','GrassRings','GrassTouch','GrassSystem','GrassMeadowMeshes'):
        p=os.environ.get('NEWDIR','/tmp/q/new')+'/'+n+'.lua'
        if os.path.exists(p): src[n]=p
t=open(R+'tools/grass/test_meadow.py').read(); st=t[t.index('STUBS = r"""')+12:]; st=st[:st.index('\n"""')]
st=st.replace('local function groundY(x, z) return 6 * math.sin(x / 90) + 5 * math.cos(z / 110) end','local function groundY(x, z) return 3.2 * math.sin((x+40) / 75) + 3 * math.cos(z / 95) + 1.2*math.sin((x+z)/37) end')
st=st.replace('local function isRoad(x, z) return math.abs(z - 40) < 6 end','local function isRoad(x, z) return false end')
lua=[st]
for n,p in src.items():
    c=open(p).read().replace('--!native','').replace('--!strict','').replace('--!nonstrict','').replace('export type','type').replace('\r','')
    lua.append(f'inst("ModuleScript","{n}",ReplicatedStorage)\nloaders.{n}=function()\n{c}\nend\n')
lua.append(f'''
do
local parts = inst("Folder","GrassMeadowParts",ReplicatedStorage)
if "{V}" ~= "carpet" then for name in require(ReplicatedStorage.GrassMeadowMeshes) do local p=inst("MeshPart",name,parts) p._.Mesh=name end end
local heads = inst("Folder","GrassSprigs",ReplicatedStorage)
for _,n in {{"Grass1","Grass2","Grass3","Tall1","Tall2","Clover1","Clover2","Reed1","Reed2","Tuft1","Tuft2","Fern1","Fern2","Cushion1","Cushion2","Carpet1","Carpet2","CarpetFar1","CarpetFar2","FlowerDaisy","FlowerCup","FlowerPink","FlowerCorn","FlowerSpike"}} do local p=inst("MeshPart",n,heads) p._.Mesh="S_"..n end
me._.attributes.Quality={QL}
Lighting._.attributes.MistAwe={LOOK}
ground._.Color=c3(0.353,0.392,0.216)
local all={{}}
local old=M.Clone
M.Clone=function(o) local c=old(o) table.insert(all,c) return c end
local G=require(ReplicatedStorage.GrassSystem)
root._.CFrame=CFrame.new({X},groundY({X},{Z})+3,{Z})
workspace._.CurrentCamera.CFrame=CFrame.new({X},groundY({X},{Z})+8,{Z})
G.start()
local n=0
for i=1,1500 do local d=if i<1300 then 1/60 else 0.1 clock+=d for fn in table.clone(beats) do fn(d) end stepFn(d) end
for _,p in all do local q=p._ local P=q.CFrame.p
 if q.Parent and not q.gone and q.Mesh and P.Y>-1000 then local f=q.CFrame
 print(string.format("P %s %.3f %.3f %.3f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.3f %.3f %.3f %.4f %.4f %.4f",q.Mesh,P.X-({X}),P.Y,P.Z-({Z}),f.x.X,f.x.Y,f.x.Z,f.y.X,f.y.Y,f.y.Z,f.z.X,f.z.Y,f.z.Z,q.Size.X,q.Size.Y,q.Size.Z,q.Color.R,q.Color.G,q.Color.B)) end end
local map_=ReplicatedStorage._.children.MeadowMap and require(ReplicatedStorage.MeadowMap)
local L="{V}"~="carpet" and require(ReplicatedStorage.GrassMeadow)
for i=-60,60 do for j=-60,60 do
 local s=if math.max(math.abs(i),math.abs(j))<41 then 3 else 3
 local x,z={X}+i*s,{Z}+j*s
 local r,g,b,k=0.353,0.392,0.216,0
 if L then local c=L.spot(x,10,z,"Grass").color r,g,b=c.R*.8,c.G*.8,c.B*.8 end
 if map_ then local a1,a2,a3,a4=map_.colour(x,z) r,g,b=r+(a1-r)*a4,g+(a2-g)*a4,b+(a3-b)*a4 end
 print(string.format("G %d %d %.4f %.4f %.4f",i,j,r,g,b)) end end
for i=-20,20 do for j=-20,20 do local x,z={X}+i*6,{Z}+j*6 if L then local s=L.spot(x,10,z,"Grass") print(string.format("S %.3f %.3f %.3f %.3f %d %.3f",s.height,s.density,s.bare or 0,s.straw or 0,if s.lawn then 1 else 0,s.shade)) end end end
end
''')
open(OUT+'.lua','w').write('--!optimize 2\n'+'\n'.join(lua))
r=subprocess.run(['/tmp/lt/luau','-O2',OUT+'.lua'],capture_output=True,text=True)
if r.returncode: sys.exit(r.stdout[-600:]+r.stderr[-1500:])
parts,g,s=[],[],[]
for l in r.stdout.splitlines():
    q=l.split()
    if q and q[0]=='P': parts.append([q[1]]+[float(v) for v in q[2:]])
    elif q and q[0]=='G': g.append([float(v) for v in q[1:]])
    elif q and q[0]=='S': s.append([float(v) for v in q[1:]])
    elif l.startswith('WARN'): print(l)
json.dump({'parts':parts,'ground':g},open(OUT,'w'))
from collections import Counter
import statistics as T
near=[p for p in parts if p[1]**2+p[3]**2<46**2]
cl=[p for p in near if p[0].startswith(('Clump','Tuft','S_Grass','S_Tall'))]
print(V,X,Z,'parts',len(parts),'| <46: clumps',len(cl),'mean h %.2f'%(T.mean(p[14] for p in cl) if cl else 0),'cover',sum(p[0].startswith(('Sward','Lawn','S_Carpet')) for p in near),'weeds',sum(p[0].startswith(('Dock','Thi','Net','Par','Bra','Dan','Mul','Pop','Stand')) for p in near),'flowers',sum('Flower' in p[0] for p in parts))
if s: print('   spot: height %.2f density %.2f bare>.4 %.0f%% straw %.2f lawn %.0f%%'%(T.mean(a[0] for a in s),T.mean(a[1] for a in s),100*T.mean(a[2]>.4 for a in s),T.mean(a[3] for a in s),100*T.mean(a[4] for a in s)))
