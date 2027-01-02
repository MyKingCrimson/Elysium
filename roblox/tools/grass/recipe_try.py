# the real trunks and ways of the world round a spot, a recipe, and what the layer lays there
# python3 recipe_try.py OldWar -7699 -1521 OUT.json   (shapes from the wood's game list.json)
import sys,json,pickle,subprocess,numpy as np
R='/home/user/Elysium/roblox/'; W='/mnt/project-files/world-surfaces/woods-v2/'
T=open(R+'tools/grass/test_plant_layer.py').read()
STUBS=open(R+'tools/grass/test_meadow.py').read().split('STUBS = r"""',1)[1].split('"""',1)[0]; MORE=T.split('MORE = r"""',1)[1].split('"""',1)[0]
rec,x0,z0,out=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]),sys.argv[4]
P=[]
for o in pickle.load(open('/tmp/q/world.pkl','rb')):
    n=o[1].split('.')
    if abs(o[2][0]-x0)<290 and abs(o[2][2]-z0)<290 and n[-1] in('Trunk','Walk','NoGrass') and '.Look.' not in o[1]:
        r=np.array(o[3]); P.append([o[1],n[-1]]+[round(float(v),4) for v in [*o[2],*r.ravel(),*o[4]]])
json.dump(P,open(out+'.parts','w'))
L=json.load(open(W+{'OldWar':'old-war','Vine':'vine','Golden':'golden'}[rec]+'-shapes/'+('' if rec=='Golden' else 'game/')+'list.json'))
L=L['shapes'] if isinstance(L,dict) else {p['name']:{'parts':[dict(p,middle=[0,p['size'][1]/2,0])]} for p in L}
S=','.join('{"%s",%s}'%(p['name'],','.join(map(str,p['size']+p['middle']))) for s in L.values() for p in s['parts'])
body=r'''
local X, Z = %f, %f
local Floor = require(ReplicatedStorage.GrassWoodFloor)
local all = {}
local kinds = {}
for i, q in PARTS do
	local name = nil
	if q[2] == "Trunk" then name = NAMES[i] end
	local host = if name then inst("Model", name) else map
	if name then host._.many = true end
	local p = inst("Part", q[2], host)
	-- the stand-in's CFrame is made from turns, so read them from the rows: x = pitch, y = yaw, z = roll as Angles gives them
	local a = CFrame.new(q[3], q[4], q[5]) * CFrame.Angles(0, math.atan2(q[8], q[14]), 0)
	p._.Size, p._.CFrame = v3(q[15], q[16], q[17]), a
	table.insert(all, p)
end
function M.GetPartBoundsInBox(_, at, size)
	local l = {}
	for _, p in all do
		local q = p.Position
		local r = math.max(p.Size.X, p.Size.Z) / 2
		if math.abs(q.X - at.X) <= size.X / 2 + r and math.abs(q.Z - at.Z) <= size.Z / 2 + r then table.insert(l, p) end
	end
	return l
end
local function base(x, z) return FLOOR(x, z) end
local function ground(x, z) return v3(x, base(x, z), z) end
Floor.start(ground, function(name) return name == "NoGrass" or name == "Walk" end)
local source, rules = inst("Folder", "PlantShapes", ReplicatedStorage), inst("Folder", "PlantRecipes", ReplicatedStorage)
for _, s in SHAPES do
	local p = inst("MeshPart", s[1], source)
	p._.Size, p._.Transparency = v3(s[2], s[3], s[4]), 0
	p._.attributes.Middle = v3(s[5], s[6], s[7])
end
inst("ModuleScript", "%s", rules)
inst("ModuleScript", "PlantLayer", ReplicatedStorage)
local Layer = require(ReplicatedStorage.PlantLayer)
Layer.start()
local cam = workspace.CurrentCamera
local function stay(x, z, n)
	cam.CFrame = CFrame.new(x, base(x, z) + 7, z)
	for _ = 1, n do clock += 1 / 60 for fn in beats do fn(1 / 60) end end
end
stay(X, Z, 300)
local s = Layer.stats()
local per, hundred, hang = {}, {}, 0
Layer.each(function(q)
	local p = q.cf.Position
	per[q.shape] = (per[q.shape] or 0) + 1
	if math.abs(p.X - X) < 50 and math.abs(p.Z - Z) < 50 then hundred[q.shape] = (hundred[q.shape] or 0) + 1 end
	if q.hook and q.sway and (p.X - X) ^ 2 + (p.Z - Z) ^ 2 < 130 ^ 2 then hang += 1 end
end)
local function show(t) local l, n = {}, 0 for k, v in t do table.insert(l, k .. " " .. v) n += v end table.sort(l) return n .. ": " .. table.concat(l, ", ") end
print("shown", s.shown, "parts", s.parts, "factor", s.factor, "waiting", s.waiting, "depth here", Layer.depth(loaders[NAME](), X, Z))
print("100 x 100 round it, ", show(hundred)) print("hanging within 130 studs", hang)
local rows = {}
Layer.each(function(q)
	local p, x, y = q.cf.Position, q.cf.x, q.cf.y
	table.insert(rows, string.format('["%%s","%%s",%%.3f,%%.3f,%%.3f,%%.4f,%%.4f,%%.4f,%%.4f,%%.4f,%%.4f,%%.4f]', q.shape, q.level, p.X - X, p.Y, p.Z - Z, x.X, x.Y, x.Z, y.X, y.Y, y.Z, q.scale))
end)
print("ROWS[" .. table.concat(rows, ",") .. "]")
for _, w in warned do print("warned", w) end
'''%(x0,z0,rec)
# ground: a smooth sheet through the feet of the trunks and the tops of the ways
pts=[(p[2],p[3]-p[15]/2 if p[1]=='Trunk' else p[3]+p[15]/2,p[4]) for p in P]
pts=[p for p in pts]; med=float(np.median([p[1] for p in pts])); pts=[p for p in pts if abs(p[1]-med)<60]
A=np.array(pts); N=48; G=np.zeros((N+1,N+1))
for i in range(N+1):
    for j in range(N+1):
        d=(A[:,0]-(x0-300+i*12.5))**2+(A[:,2]-(z0-300+j*12.5))**2; k=np.exp(-d/2/18**2)+1e-9/(1+d); G[i,j]=(k*A[:,1]).sum()/k.sum()
np.save(out+'.ground.npy',G)
floor='local H={%s}\nlocal function FLOOR(x,z) local i,j=(x-(%f))/12.5,(z-(%f))/12.5 local a,b=math.clamp(math.floor(i),0,47),math.clamp(math.floor(j),0,47) local u,v=math.clamp(i-a,0,1),math.clamp(j-b,0,1) local function h(p,q) return H[p*49+q+1] end return (h(a,b)*(1-u)+h(a+1,b)*u)*(1-v)+(h(a,b+1)*(1-u)+h(a+1,b+1)*u)*v end\n'%(','.join('%.2f'%v for v in G.ravel()),x0-300,z0-300)
code=[STUBS,MORE]
for n in('GrassWoodPlaces','GrassWoodFloor','PlantLayer'):
    c=open(R+f'src/shared/{n}.lua').read().replace('--!native','').replace('--!strict','')
    code.append(('' if n=='PlantLayer' else f'inst("ModuleScript","{n}",ReplicatedStorage)\n')+f'loaders.{n}=function()\n{c}\nend\n')
code.append(f'loaders.{rec}=function()\n'+open(f'/mnt/project-files/grass-carpet/plant-layer/recipes/{rec}.lua').read()+'\nend\n')
names=','.join('"%s"'%(p[0].split('.')[-2] if p[1]=='Trunk' else '') for p in P)
code.append('do\nlocal NAME="%s"\nlocal NAMES={%s}\nlocal SHAPES={%s}\nlocal PARTS={%s}\n%s%s\nend'%(rec,names,S,','.join('{%d,"%s",%s}'%(i,p[1],','.join(map(str,p[2:]))) for i,p in enumerate(P)),floor,body))
open(out+'.lua','w').write('--!optimize 2\n'+'\n'.join(code))
r=subprocess.run(['/tmp/lt/luau','-O2','--codegen',out+'.lua'],capture_output=True,text=True); t=r.stdout+r.stderr
for l in t.splitlines():
    if l.startswith('ROWS'): open(out,'w').write(l[4:])
    else: print(l[:1500])
