import subprocess,re
import sys;O,N,D=[x+'/' for x in sys.argv[1:4]]
L=lambda t:'[=======[\n'+t+']=======]'
names=['GrassMeadow','GrassRings','GrassSystem','GrassTouch','GrassMeadowMeshes']
ins=open(D+'1-install-grass-look.lua').read()
want=re.findall(r'^\t([A-Z]\w*) = \{ ([\d.]+), ([\d.]+), ([\d.]+) \},$',ins,re.M)
s='''local REG={}
local mt={} mt.__index=function(o,k) return mt[k] or rawget(o,"kids")[k] end
local function I(c,n) return setmetatable({Class=c,Name=n or c,kids={}},mt) end
function mt.FindFirstChild(o,n) for _,c in o.kids do if c.Name==n then return c end end end
function mt.GetChildren(o) local t={} for _,c in o.kids do table.insert(t,c) end return t end
function mt.GetDescendants(o) local t={} for _,c in o.kids do table.insert(t,c) for _,d in c:GetDescendants() do table.insert(t,d) end end return t end
function mt.IsA(o,c) return o.Class==c or c=="BasePart" and o.Class=="MeshPart" end
function mt.FindFirstAncestorOfClass(o,c) local p=rawget(o,"P") while p do if p.Class==c then return p end p=rawget(p,"P") end end
function mt.FindFirstChildWhichIsA(o,c) for _,d in o:GetDescendants() do if d:IsA(c) then return d end end end
local function out(o) local p=rawget(o,"P") if p then table.remove(p.kids,table.find(p.kids,o)) rawset(o,"P",nil) end end
function mt.Destroy(o) out(o) end
function mt.Clone(o) local c=I(o.Class,o.Name) for k,v in o do if k~="kids" and k~="P" then rawset(c,k,v) end end for _,d in o.kids do local e=d:Clone() rawset(e,"P",c) table.insert(c.kids,e) end return c end
mt.__newindex=function(o,k,v) if k=="Parent" then out(o) if v then rawset(o,"P",v) table.insert(v.kids,o) end else rawset(o,k,v) end end
local ix=mt.__index mt.__index=function(o,k) if k=="Parent" then return rawget(o,"P") end if mt[k] then return mt[k] end for _,c in rawget(o,"kids") do if c.Name==k then return c end end end
local RS,SS,workspace=I"RS",I"SS",I"Workspace"
local game={Name="Elysium Playtest 24dec",GetService=function(_,n) return n=="ReplicatedStorage" and RS or n=="ServerStorage" and SS or {IsRunning=function() return false end} end}
local Instance={new=function(c) return I(c) end} local Color3={new=function() return 1 end} local Enum={Material={Plaster=1},CollisionFidelity={Box=1},RenderFidelity={Performance=1}} local Vector3={new=function(x,y,z) return {X=x,Y=y,Z=z} end}
local P=I("Folder","GrassMeadowParts") P.Parent=RS
'''
for n,_,_,_ in want: s+=f'do local p=I("MeshPart","{n}") p.tag="old" p.Parent=P end\n'
s+='do local p=I("MeshPart","Thistle") p.tag="old" p.Parent=P end\n'
for n in names: s+=f'do local m=I("ModuleScript","{n}") m.Source={L(open(O+n+".lua").read())} m.Parent=RS end\n'
f=lambda n:'(function()\n'+open(D+n).read()+'\nend)()'
s+='local function imp(k) local M=I("Model","grass_look") M.Parent=workspace\n'
for n,a,b,c in want: s+=f'do local p=I("MeshPart","MW_{n}") p.tag="new" p.Size=Vector3.new({a}*k,{b}*k,{c}*k) p.Parent=M end\n'
s+='return M end\nlocal function C() local o,n=0,0 for _,p in RS.GrassMeadowParts.kids do if p.tag=="old" then o+=1 else n+=1 end end return "shapes old "..o.." new "..n.." workspace "..#workspace.kids.." SS "..#SS.kids end\n'
c,i,u=f('0-check-grass-look.lua'),f('1-install-grass-look.lua'),f('2-undo-grass-look.lua')
s+=f'local chk=function() return {c} end local ins=function() return {i} end local und=function() return {u} end\n'
s+='print("no model:",chk()) print("no model:",ins()) local M=imp(2) print("scale 2:",ins()) M:Destroy() imp(1) print("check:",chk(),C()) print("install:",ins(),C())\n'
for n in names: s+=f'assert(RS.{n}.Source=={L(open((N if __import__("os").path.exists(N+n+".lua") else O)+n+".lua").read())},"{n}")\n'
s+='do local k=RS.GrassSystem.Source RS.GrassSystem.Source="-- x\\n"..k print("undo after a later change:",und()) RS.GrassSystem.Source=k end '
s+='print("again:",ins()) print("undo:",und(),C())\n'
for n in names: s+=f'assert(RS.{n}.Source=={L(open(O+n+".lua").read())},"{n}")\n'
s+='print("undo again:",und()) print"OK"'
open('/tmp/q/il.lua','w').write(s); r=subprocess.run(['/tmp/lt/luau','/tmp/q/il.lua'],capture_output=True,text=True); print(r.stdout[-2500:],r.stderr[-900:])
