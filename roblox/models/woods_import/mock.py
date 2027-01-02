# runs the script against a pretended Studio: files imported 100 times too small and turned round, one straight, one broken
import re,subprocess,json
S=open('/mnt/project-files/world-surfaces/woods-v2/import/1-shelve-pieces.lua').read();rows=re.search(r'local ROWS = \[\[\n(.*?)\n\]\]',S,re.S).group(1)
pre='''
local function V(x,y,z) return setmetatable({X=x,Y=y,Z=z,Magnitude=math.sqrt(x*x+y*y+z*z)},VM) end
VM={__add=function(a,b) return V(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end,__sub=function(a,b) return V(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end,__div=function(a,k) return V(a.X/k,a.Y/k,a.Z/k) end}
V=function(x,y,z) return setmetatable({X=x,Y=y,Z=z,Magnitude=math.sqrt(x*x+y*y+z*z)},VM) end
Vector3={new=V}
local CM={} CM.__index=function(s,k) if k=="Rotation" then return CF(V(0,0,0),s.a) end return CM[k] end
CM.__mul=function(s,o) local c,n=math.cos(s.a),math.sin(s.a) local p=o.p return CF(V(s.p.X+c*p.X+n*p.Z,s.p.Y+p.Y,s.p.Z-n*p.X+c*p.Z),s.a+o.a) end
function CM.Inverse(s) local i=CF(V(0,0,0),-s.a) local q=i*CF(V(-s.p.X,-s.p.Y,-s.p.Z),0) return CF(q.p,-s.a) end
CF=function(p,a) return setmetatable({p=p,a=a},CM) end
CFrame={new=function(p) return CF(p or V(0,0,0),0) end,Angles=function(x,y,z) return CF(V(0,0,0),y) end}
Color3={new=function() return 1 end}
Enum=setmetatable({},{__index=function(t,k) return setmetatable({},{__index=function(_,j) return k.."."..j end}) end})
local I={} 
function I.FindFirstChild(s,n) for _,c in s.kids do if c.Name==n then return c end end end
function I.GetChildren(s) return table.clone(s.kids) end
function I.GetDescendants(s) local o={} local function w(x) for _,c in x.kids do table.insert(o,c) w(c) end end w(s) return o end
function I.IsA(s,c) return s.ClassName==c end
function I.FindFirstChildWhichIsA(s,c) for _,k in s.kids do if k.ClassName==c then return k end end end
function I.Destroy(s) s.Parent=nil end
function I.SetAttribute(s,k,v) s.at[k]=v end
local IM={__index=function(s,k) if I[k] then return I[k] end if k=="Position" then return s.raw.CFrame.p end return s.raw[k] end,
__newindex=function(s,k,v) if k=="Parent" then local o=s.raw.Parent if o then table.remove(o.kids,table.find(o.kids,s)) end if v then table.insert(v.kids,s) end end s.raw[k]=v end}
local function new(c,n) return setmetatable({raw={ClassName=c,Name=n or c},kids={},at={}},IM) end
Instance={new=function(c) return new(c) end}
workspace=new("Workspace") RSx=new("RS") SSx=new("SS")
game={Name="Elysium Playtest 24dec",GetService=function(_,n) return if n=="RunService" then {IsRunning=function() return false end} elseif n=="ServerStorage" then SSx else RSx end}
local b=new("MeshPart","Boulder") local sa=new("SurfaceAppearance") sa.ColorMap="rbxassetid://stone" sa.Parent=b b.Parent=workspace
function import(rows,skip)
 local F={}
 for l in string.gmatch(rows,"[^\\n]+") do local q=string.split(l,",")
  if not F[q[1]] then F[q[1]]=new("Model",q[1]) F[q[1]].Parent=workspace end
  if q[2]==skip then continue end
  local k=if string.find(q[1],"war") then .01 else 1 local a=if string.find(q[1],"vine") then 0 else math.pi
  local n=function(i) return tonumber(q[i])*k end
  local p=new("MeshPart",q[2]) p.Size=V(n(8),n(9),n(10)) local s=if a==0 then 1 else -1 p.CFrame=CF(V(5+s*n(11),3+n(12),-9+s*n(13)),a) p.Parent=F[q[1]] end
end
'''
run=lambda mode,pic:f'print("--- {mode}") print((function() local MODE="{mode}" local PIC={pic}\n{S}\nend)())\n'
P='{elven_atlas="a",war_atlas="a",war_cloth="a",vine_atlas="a",vine_monstera="a",vine_wood="a",weave="a",leaf_wine="a",f_moss="a",f_moss_sv="a"}'
t=pre+f'local RW=[[\n{rows}\n]]\n'+run('check',P)+'import(RW,"Gate1_Paint_Far")\n'+run('check',P)+run('check','{}')+run('place',P)+run('place',P)+'''
local worst,c=0,0 for _,w in RSx:FindFirstChild("WoodPieces").kids do for _,p in w.kids do c+=1 local q=p.CFrame*p.PivotOffset worst=math.max(worst,q.p.Magnitude,math.abs(math.sin(p.CFrame.a)),math.abs(math.cos(p.CFrame.a)-1)) end end
print("on the shelf",c,"furthest foot or turn from 0:",worst,"left in Workspace:",#workspace.kids) import(RW) '''+run('place',P)+run('undo',P)+'print("shelf gone",RSx:FindFirstChild("WoodPieces")==nil)\n'+run('place',P)+'print("shelf back",RSx:FindFirstChild("WoodPieces")~=nil)'
open('t.luau','w').write(t);r=subprocess.run(['/tmp/luau/luau','t.luau'],capture_output=True,text=True);print(r.stdout[-4500:],r.stderr[-1500:])
