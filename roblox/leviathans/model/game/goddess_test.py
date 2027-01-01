"""Runs GoddessScene.lua on a small stand-in for Roblox and writes where every bone of every model ends up: python3 goddess_test.py out.json [luau]
The models are built from the same .npz files as the FBX, with bones turned at random at rest, because an importer may turn them."""
import json,subprocess,sys,numpy as np,pathlib
HERE=pathlib.Path(__file__).resolve().parent;R=pathlib.Path('/home/user/Elysium/roblox/leviathans') if not (HERE.parents[1]/'GoddessScene.lua').exists() else HERE.parents[1]
T=[1.5,3,4.75,6,7.5,8,9.55,11,12.6];LUAU=sys.argv[2] if len(sys.argv)>2 else '/tmp/luau/luau'
g=np.load('/tmp/L/game/goddess.npz',allow_pickle=True);G=2.15*.25;b=g['bones']*G
rows=','.join('{%s,%d,%.6f,%.6f,%.6f}'%(json.dumps(str(n)),p+1,*q) for n,p,q in zip(g['names'],g['parent'],b))
z=np.linspace(0,2000,24)*.98*1.35*.25;coil=','.join('{"c%d",0,0,0,%.6f}'%(i,x) for i,x in enumerate(z))
stub=r'''
local function rad() end
local V={} V.__index=function(v,k) if k=="Magnitude" then return math.sqrt(v.X^2+v.Y^2+v.Z^2) elseif k=="Unit" then return v/v.Magnitude end return V[k] or v[string.upper(k)] end
local function v3(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},V) end
V.__add=function(a,b) return v3(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end V.__sub=function(a,b) return v3(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end V.__unm=function(a) return v3(-a.X,-a.Y,-a.Z) end
V.__mul=function(a,b) if type(a)=="number" then a,b=b,a end if type(b)=="number" then return v3(a.X*b,a.Y*b,a.Z*b) end return v3(a.X*b.X,a.Y*b.Y,a.Z*b.Z) end
V.__div=function(a,b) return v3(a.X/b,a.Y/b,a.Z/b) end
function V.Cross(a,b) return v3(a.Y*b.Z-a.Z*b.Y,a.Z*b.X-a.X*b.Z,a.X*b.Y-a.Y*b.X) end function V.Dot(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
local Vector3={new=v3,zero=v3(),xAxis=v3(1),yAxis=v3(0,1),zAxis=v3(0,0,1)}
local C={} local function cf(x,y,z,...) local r={...} if #r==0 then r={1,0,0,0,1,0,0,0,1} end return setmetatable({p=v3(x,y,z),r=r},C) end
C.__index=function(c,k) if k=="Position" then return c.p elseif k=="Rotation" then return cf(0,0,0,table.unpack(c.r)) end return C[k] end
local function mv(r,v) return v3(r[1]*v.X+r[2]*v.Y+r[3]*v.Z,r[4]*v.X+r[5]*v.Y+r[6]*v.Z,r[7]*v.X+r[8]*v.Y+r[9]*v.Z) end
local function tr(r) return {r[1],r[4],r[7],r[2],r[5],r[8],r[3],r[6],r[9]} end
C.__mul=function(a,b) if getmetatable(b)==V then return mv(a.r,b)+a.p end local q={} for i=0,2 do for j=1,3 do q[i*3+j]=a.r[i*3+1]*b.r[j]+a.r[i*3+2]*b.r[3+j]+a.r[i*3+3]*b.r[6+j] end end local p=mv(a.r,b.p)+a.p return cf(p.X,p.Y,p.Z,table.unpack(q)) end
function C.Inverse(a) local r=tr(a.r) local p=mv(r,a.p) return cf(-p.X,-p.Y,-p.Z,table.unpack(r)) end function C.VectorToObjectSpace(a,v) return mv(tr(a.r),v) end
local CFrame={new=function(x,...) if type(x)=="table" then return cf(x.X,x.Y,x.Z) end return cf(x or 0,...) end}
function CFrame.fromMatrix(p,x,y,z) z=z or x:Cross(y) return cf(p.X,p.Y,p.Z,x.X,y.X,z.X,x.Y,y.Y,z.Y,x.Z,y.Z,z.Z) end
function CFrame.fromAxisAngle(a,w) local c,s,k=math.cos(w),math.sin(w),1-math.cos(w) local x,y,z=a.X,a.Y,a.Z return cf(0,0,0,c+x*x*k,x*y*k-z*s,x*z*k+y*s,y*x*k+z*s,c+y*y*k,y*z*k-x*s,z*x*k-y*s,z*y*k+x*s,c+z*z*k) end
function CFrame.Angles(x,y,z) return CFrame.fromAxisAngle(v3(1),x)*CFrame.fromAxisAngle(v3(0,1),y)*CFrame.fromAxisAngle(v3(0,0,1),z) end
function CFrame.lookAt() return cf(0,0,0) end CFrame.identity=cf(0,0,0)
local K={} K.__index=K local function c3(r,g,b) return setmetatable({r or 0,g or 0,b or 0},K) end function K.Lerp(a,b,k) return c3(a[1]+(b[1]-a[1])*k,a[2]+(b[2]-a[2])*k,a[3]+(b[3]-a[3])*k) end
local Color3={new=c3,fromHex=function(h) return c3(tonumber(h:sub(2,3),16)/255,tonumber(h:sub(4,5),16)/255,tonumber(h:sub(6,7),16)/255) end}
local I={} local function inst(cl,name) return setmetatable({ClassName=cl,Name=name or cl,kids={},attrs={}},I) end
I.__newindex=function(i,k,v) if k=="Parent" then local o=rawget(i,"par") if o then local at=table.find(o.kids,i) if at then table.remove(o.kids,at) end end rawset(i,"par",v) if v then table.insert(v.kids,i) end else rawset(i,k,v) end end
I.__index=function(i,k) if k=="Parent" then return rawget(i,"par") end if I[k] then return I[k] end for _,c in rawget(i,"kids") or {} do if c.Name==k then return c end end return nil end
function I.FindFirstChild(i,n) for _,c in i.kids do if c.Name==n then return c end end return nil end I.WaitForChild=I.FindFirstChild
function I.FindFirstChildOfClass(i,n) for _,c in i.kids do if c.ClassName==n then return c end end return nil end
function I.GetDescendants(i) local o={} local function w(x) for _,c in x.kids do table.insert(o,c) w(c) end end w(i) return o end
V.Lerp=function(a,b,k) return a+(b-a)*k end function I.GetAttribute(i,k) return i.attrs[k] end function I.IsA(i,k) return i.ClassName==k end function I.Destroy(i) i.dead=true i.Parent=nil end
local made=0 function I.Clone(i) made+=1 local n=inst(i.ClassName,i.Name) for k,v in i do if k~="kids" and k~="par" and k~="attrs" then rawset(n,k,v) end end n.order=made n.attrs=table.clone(i.attrs) for _,c in i.kids do c:Clone().Parent=n end return n end
function I.PivotTo(i,c) i.pivot=c end
local Instance={new=function(c) local i=inst(c) if c=="Frame" then i.AbsoluteSize={X=1920,Y=1080} end return i end}
local UDim2={fromScale=function(x,y) return {x,y} end} local UDim={new=function(a,b) return {a,b} end} local Vector2={new=function(a,b) return {a,b} end}
local Random={new=function(s) math.randomseed(s) return {NextNumber=function(_,a,b) local r=math.random() if a then return a+(b-a)*r end return r end} end}
local Enum=setmetatable({},{__index=function(t,k) return setmetatable({},{__index=function(_,j) return j end}) end})
local function model(name,rows,neat)
	local m=inst("MeshPart",name) m.attrs.Rest=neat and cf(0,0,0) or (name=="Eye" and cf(0,0,0) or cf(1.5,-2,3)) m.CFrame=cf(9,9,9) m.Size=v3(1,1,1) inst("SurfaceAppearance").Parent=m
	local root=inst("Bone","Root") root.CFrame=m.attrs.Rest:Inverse()*(neat and cf(0,0,0) or cf(0,0,0)) root.Parent=m local made,world={},{}
	for i,r in rows do local b_=inst("Bone",r[1]) local w=cf(r[3],r[4],r[5])*(neat and cf(0,0,0) or CFrame.Angles(i*.7,i*1.3,i)) world[i]=w local p=made[r[2]] b_.CFrame=(p and world[r[2]] or cf(0,0,0)):Inverse()*w b_.Parent=p or root made[i]=b_ end
	return m
end
local RS=inst("Folder","ReplicatedStorage") local SG=inst("Folder","SeaGoddess") SG.Parent=RS SG.attrs.Glow="rbxassetid://1"
model("Goddess",{%G%}).Parent=SG for _,n in {"CoilL","CoilM","CoilS"} do model(n,{%C%}).Parent=SG end model("Eye",{}).Parent=SG
local you=inst("Model","You") inst("Humanoid").Parent=you
local step,clock=nil,100
local gui=inst("Folder","PlayerGui") local Player=inst("Player") Player.Character=you gui.Parent=Player
local services={Players={LocalPlayer=Player},ReplicatedStorage=RS,RunService={PreRender={Connect=function(_,f) step=f return {Disconnect=function() step=nil end} end}}}
local game={GetService=function(_,n) return services[n] end}
for _,n in {"CharacterPreview","QualityService"} do inst("ModuleScript",n).Parent=RS end
local parent=inst("Folder","Leviathans") for _,n in {"GoddessStage","GoddessPose"} do inst("ModuleScript",n).Parent=parent end
local script={Parent=parent}
local real=os local os={clock=function() return clock end}
local mods={} local function require(m) return mods[m.Name] end
mods.CharacterPreview={cloneCharacter=function(c) return c:Clone() end} mods.QualityService={GetLevel=function() return 2 end}
'''.replace('%G%',rows).replace('%C%',coil)
part=lambda n:f'mods.{n}=(function()\n'+(R/f'{n}.lua').read_text().replace('--!strict','').replace('export type','type')+'\nend)()\n'
end=r'''
local S=mods.GoddessScene assert(S.ready()) assert(S.play(14)) local began=clock
local function out(c) local r,p=c.r,c.p return string.format("[%.5f,%.5f,%.5f,0,%.5f,%.5f,%.5f,0,%.5f,%.5f,%.5f,0,%.4f,%.4f,%.4f,1]",r[1],r[4],r[7],r[2],r[5],r[8],r[3],r[6],r[9],p.X,p.Y,p.Z) end
for _,t in {%T%} do clock=began+t step()
	local screen=gui.kids[1].kids[1] local views={} for _,k in screen.kids do if k.ClassName=="ViewportFrame" then table.insert(views,k) end end local lines={}
	for layer=1,2 do for _,m in views[layer].kids[1].kids do if m.ClassName=="MeshPart" then
		if m.Name=="Eye" then table.insert(lines,'{"n":"Eye","near":'..(layer-1)..',"s":'..m.Size.X..',"D":['..out(m.CFrame)..']}') else
		local D={} local seat=m.attrs.Rest
		local function walk(b,restUp,nowUp,first) for _,c in b.kids do if c.ClassName=="Bone" then local rest=restUp*c.CFrame local now=nowUp*c.CFrame*(c.Transform or cf(0,0,0)) if c.Name~="Root" then table.insert(D,'"'..c.Name..'":'..out(now*rest:Inverse())) end walk(c,rest,now) end end end
		walk(m,seat,m.CFrame) table.insert(lines,'{"n":"'..m.Name..'","i":'..(m.order or 0)..',"near":'..(layer-1)..',"tint":'..m.Color[1]..',"D":{'..table.concat(D,",")..'}}') end end end end
	local soft={} for _,k in screen.kids do if k.ClassName=="ImageLabel" and k.Position then table.insert(soft,string.format("[%f,%f,%f,%f,%d,%f,%f,%f]",k.Position[1],k.Position[2],k.Size[1],1-k.ImageTransparency,k.ZIndex,k.ImageColor3[1],k.ImageColor3[2],k.ImageColor3[3])) end end local function tri(a,b,c) return "["..a..","..b..","..c.."]" end local n=views[3] local yo=views[3].kids[1].kids[1]
	print('{"t":'..t..',"dark":'..screen.BackgroundTransparency..',"soft":['..table.concat(soft,",")..'],"amb":'..tri(n.Ambient[1],n.Ambient[2],n.Ambient[3])..',"sun":'..tri(n.LightColor[1],n.LightColor[2],n.LightColor[3])..',"dir":'..tri(-n.LightDirection.X,-n.LightDirection.Y,-n.LightDirection.Z)..',"you":'..out(yo.pivot)..',"m":['..table.concat(lines,",").."]}")
end
local a=real.clock() for i=1,100 do clock=began+4+i*.05 step() end print("ms a frame "..(real.clock()-a)*10)
clock=began+14.01 step() assert(step==nil and #gui.kids==0,"not cleaned up") assert(S.play(14)) S.stop() assert(#gui.kids==0) SG.Parent=nil assert(not S.play(14)) print("ALL OK")
'''.replace('%T%',','.join(map(str,T)))
pathlib.Path('/tmp/gs.luau').write_text(stub+part('GoddessStage')+part('GoddessPose')+part('GoddessScene')+end)
r=subprocess.run([LUAU,'/tmp/gs.luau'],capture_output=True,text=True);L=r.stdout.splitlines();print(r.stderr[:1500]);print('\n'.join(l for l in L if l[:1]!='{'))
J=[json.loads(l) for l in L if l[:1]=='{']
for f in J:f['m'].sort(key=lambda m:m.get('i',1e9))  # coils in the order of GoddessStage
json.dump(J,open(sys.argv[1],'w'))
