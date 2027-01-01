"""python3 mocktest_roof.py : the roof's client module in a mock engine: a walk, a turn, another place, out and in again; every quality level"""
import subprocess,os
H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; rd=lambda f:open(R+f).read().replace('--!strict','').replace('--!native','')
o=open(H+'mock.luau').read().replace('os.date=nil','').replace('local M={}','M={}',1).replace('local function inst','function inst',1)
o+='''
local CF=getmetatable(CFrame.new(0,0,0)) CF.__index=function(s,k) local r=rawget(s,"r") if k=="Rotation" then return s-s.Position end if k=="LookVector" then return Vector3.new(-r[3],-r[6],-r[9]) end if k=="RightVector" then return Vector3.new(r[1],r[4],r[7]) end if k=="UpVector" then return Vector3.new(r[2],r[5],r[8]) end return CF[k] end CF.identity=CFrame.new(0,0,0)
Vector3.yAxis=Vector3.new(0,1,0) Vector3.xAxis=Vector3.new(1,0,0) getmetatable(Vector3.new()).__index=(function(old) return function(s,k) if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end return old(s,k) end end)(getmetatable(Vector3.new()).__index)
Vector2={new=function(x,y) return {X=x,Y=y} end}
Content={fromObject=function(x) return x end} local function t(...) return {...} end ColorSequence={new=t} NumberSequence={new=t} NumberSequenceKeypoint={new=t} NumberRange={new=t} RaycastParams={new=function() return {} end}
local KM={} KM.__index=KM function KM.Lerp(a,b,q) return setmetatable({a[1]+(b[1]-a[1])*q,a[2]+(b[2]-a[2])*q,a[3]+(b[3]-a[3])*q},KM) end Color3={new=function(...) return setmetatable({...},KM) end,fromRGB=function(a,b,c) return setmetatable({a/255,b/255,c/255},KM) end}
task={spawn=function(f) coroutine.wrap(f)() end,wait=function() end} Random={new=function(s) return {NextNumber=function() return (s*16807%2147483647)/2147483647 end} end}
NOW=1000 function M.GetServerTimeNow() return NOW end rays=0 function M.Raycast(_,a,u) rays+=1 return nil end
local nv=0 local batches,bad=0,0 function M.CreateEditableMesh() if NOMESH then return nil end local m={} function m.AddNormal() return 1 end function m.AddColor() nv+=1 return nv end function m.AddVertex() nv+=1 return nv end function m.AddTriangle(_,a,b,c) assert(a and b and c) return 1 end function m.SetFaceNormals() end function m.SetFaceColors() end function m.Destroy() end function m.BatchSetValues(_,ids,vals) batches+=1 assert(#ids==#vals,"ids "..#ids.." values "..#vals) if RENAMED then for _,i in ids do assert(i and i>1e6,"old id") end end if vals[1].Y then LAST=vals end end return m end function M.CreateMeshPartAsync() return inst("MeshPart") end
function M.Destroy(s) s.Parent=nil end
local RS=game:GetService("ReplicatedStorage") local P=game:GetService("Players") P.LocalPlayer=inst("Player")
local BM=inst("Folder") BM.Name="BelowRoofMeshes" BM.Parent=RS for _,n in {"StarsColdA","StarsColdB","ToothA","ToothB","ToothC"} do local p=inst("MeshPart") p.Name=n p.Size=Vector3.new(800,900,800) p.Parent=BM end local w=inst("Folder") w.Name="Below" w.Parent=workspace
M.WaitForChild=M.FindFirstChild for _,n in {"Below","BelowStars","BelowWalls"} do local p=inst("ModuleScript") p.Name=n p.Parent=RS end
'''
o+='local mods={} function require(x) return mods[x.Name] end\nmods.Below=(function()\n'+rd('Below.lua')+'\nend)()\nmods.BelowStars=(function()\n'+rd('BelowStars.lua')+'\nend)()\nmods.BelowWalls=(function()\n'+rd('BelowWalls.lua')+'\nend)()\nlocal Roof=(function()\n'+rd('BelowRoof.lua')+'\nend)()\n'
o+='''
local cam={ViewportSize={X=1920,Y=1080},FieldOfView=70,Focus=CFrame.new(0,-2990,0)} workspace.CurrentCamera=cam
local real=os.clock local clock=0 os=setmetatable({clock=function() return clock end},{__index=os})
local function shown() local c=0 local l=LAST for _,v in l do if v.Y<899 then c+=1 end end return c,#l end
local sm=inst("ModuleScript") sm.Name="SeaMesh"
mods.SeaMesh={finish=function(m,ids) RENAMED=true for _,k in {"verts","colors"} do for i,v in ids[k] do ids[k][i]=v+1e6 end end return m,inst("MeshPart") end}
for q=0,3 do if q>1 then sm.Parent=game:GetService("StarterPlayer") end P.LocalPlayer:SetAttribute("Quality",q) local worst,total,n=0,0,0
 for f=1,240 do clock+=1/60 NOW+=1/60 local x=948+(f>160 and 900 or f*0.6) cam.CFrame=(q==2 and CFrame.new(-12440,-2935,-1780+x-948) or CFrame.new(x,-2985,-2200))*CFrame.Angles(0,f>80 and 2 or f*0.01,0)*CFrame.Angles(0.15,0,0) cam.Focus=cam.CFrame
  if f%15==1 then Roof.show(cam.CFrame.Position) end local a=real() Roof.frame() local d=(real()-a)*1000 if f>20 then total+=d n+=1 worst=math.max(worst,d) end end
 local L=Roof.lights() local s,a=shown() print("level",q,"lights",#L,"corners in use",s,"of",a,"ms a frame (slow mock)",total/n,"worst",worst,"overhead",Roof.near(),"glow",Roof.glow(1,NOW),"rays",rays,"beams") for _,v in LAST do assert(v.X==v.X and (v.Y>899 or v.Magnitude<760),"corner too far "..v.Magnitude) end Roof.hide() assert(#Roof.lights()==0) end
assert(RENAMED,"the sea's mesh helper was not used") NOMESH=true for f=1,30 do clock+=.1 Roof.show(cam.CFrame.Position) Roof.frame() end print("fallback tiles",#workspace.BelowRoof:GetChildren()) Roof.hide() print("left behind",workspace:FindFirstChild("BelowRoof"))
'''
open('/tmp/roof.luau','w').write(o); r=subprocess.run(['/tmp/luau/luau','-O2','/tmp/roof.luau'],capture_output=True,text=True,timeout=100); print((r.stdout+r.stderr)[-2500:])
