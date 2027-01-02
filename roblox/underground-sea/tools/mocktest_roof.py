"""python3 mocktest_roof.py : the roof's client module in a mock engine: a walk, a turn, the cliff, out and in again; every quality level. Needs /tmp/f/vault.pkl (src-jan1/vault.py, cliffglow.py) for the sizes"""
import subprocess,os,pickle
H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; rd=lambda f:open(R+f).read().replace('--!strict','').replace('--!native','')
o=open(H+'mock.luau').read().replace('os.date=nil','').replace('local M={}','M={}',1).replace('local function inst','function inst',1)
o+='''
local CF=getmetatable(CFrame.new(0,0,0)) CF.__index=function(s,k) local r=rawget(s,"r") if k=="Rotation" then return s-s.Position end if k=="LookVector" then return Vector3.new(-r[3],-r[6],-r[9]) end if k=="RightVector" then return Vector3.new(r[1],r[4],r[7]) end if k=="UpVector" then return Vector3.new(r[2],r[5],r[8]) end return CF[k] end CF.identity=CFrame.new(0,0,0)
Vector3.yAxis=Vector3.new(0,1,0) Vector3.xAxis=Vector3.new(1,0,0) getmetatable(Vector3.new()).__index=(function(old) return function(s,k) if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end return old(s,k) end end)(getmetatable(Vector3.new()).__index)
Vector2={new=function(x,y) return {X=x,Y=y} end}
local function t(...) return {...} end ColorSequence={new=t} NumberSequence={new=t} NumberSequenceKeypoint={new=t} NumberRange={new=t} Color3={new=t,fromRGB=function(a,b,c) return {a/255,b/255,c/255} end}
Enum=Enum Random={new=function(s) return {NextNumber=function() return (s*16807%2147483647)/2147483647 end} end}
function M.Emit() end
NOW=1000 function M.GetServerTimeNow() return NOW end moved=0 function M.BulkMoveTo(_,p,c) assert(#p==#c) moved=#p for i,x in p do assert(x.Parent,"a hidden part is moved") local q=c[i].Position assert(q.X==q.X and math.abs(q.X)<60000) x.CFrame=c[i] end end
made=0 function M.Destroy(s) s.Parent=nil end function M.Clone(s) made+=1 local p=inst("MeshPart") p.Name=s.Name p.Size=s.Size for _,k in {"Offset","Full","Turn"} do p:SetAttribute(k,s:GetAttribute(k)) end return p end M.WaitForChild=M.FindFirstChild
local RS=game:GetService("ReplicatedStorage") local P=game:GetService("Players") P.LocalPlayer=inst("Player")
local BM=inst("Folder") BM.Name="BelowVaultMeshes" BM.Parent=RS local w=inst("Folder") w.Name="Below" w.Parent=workspace
for _,n in {"Below","BelowVault","BelowVaultData","BelowCliffGlow"} do local p=inst("ModuleScript") p.Name=n p.Parent=RS end

'''
for k,(V,F,C) in pickle.load(open('/tmp/f/vault.pkl','rb')).items():
    lo,hi=V.min(0),V.max(0); c,s=(lo+hi)/2,hi-lo; o+=f'do local p=inst("MeshPart") p.Name="{k}" p.Size=Vector3.new({s[0]:.4f},{s[2]:.4f},{s[1]:.4f}) p:SetAttribute("Offset",Vector3.new({c[0]:.4f},{c[2]:.4f},{-c[1]:.4f})) p:SetAttribute("Full",p.Size) p:SetAttribute("Turn",CFrame.new(0,0,0)) p.Parent=BM end\n'
o+='local mods={} function require(x) return mods[x.Name] end\n'+''.join(f'mods.{n}=(function()\n{rd(n+".lua")}\nend)()\n' for n in('Below','BelowVaultData','BelowCliffGlow','BelowVault'))+'local Roof=(function()\n'+rd('BelowRoof.lua')+'\nend)()\n'
o+='''
local cam={ViewportSize={X=1920,Y=1080},FieldOfView=70,Focus=CFrame.new(0,-2990,0)} workspace.CurrentCamera=cam
local real=os.clock local clock=0 os=setmetatable({clock=function() return clock end},{__index=os})
for q=0,3 do if q==2 then workspace:SetAttribute("BelowSwim",NOW) workspace:SetAttribute("BelowSwimAt",Vector3.new(948,-2990,-2200)) end P.LocalPlayer:SetAttribute("Quality",q) made=0 local worst,total,n,most,near=0,0,0,0,0
 for f=1,600 do clock+=1/60 NOW+=1/60 local p=if f<200 then Vector3.new(948+f*.6,-2985,-2200) elseif f<400 then Vector3.new(-12440,-2935,-2500+f) else Vector3.new(7800+f*6,-2980,-2000) cam.CFrame=CFrame.new(p.X,p.Y,p.Z)*CFrame.Angles(0,f*.01,0) cam.Focus=cam.CFrame
  if f%15==1 then Roof.show(p) end local a=real() Roof.frame() local d=(real()-a)*1000 most=math.max(most,moved) if f%200>20 then total+=d n+=1 worst=math.max(worst,d) end end
 local L=Roof.lights() local soft,glow=0,0 for i,l in L do local g=Roof.glow(i,NOW) assert(g>=0 and g<=1) glow+=g if l.soft then soft+=1 end end local parts,tris=0,0 for _,c in workspace.BelowRoof:GetChildren() do parts+=1 assert(c.Size.X>0 and math.max(c.Size.X,c.Size.Y,c.Size.Z)<=2048) end
 print("level",q,"parts",parts,"made",made,"moved a frame",most,"lights",#L,"soft",soft,"mean glow",glow/#L,"ms a frame (slow mock)",total/n,"worst",worst,"overhead",Roof.near()) Roof.hide() assert(#Roof.lights()==0) end
print("left behind",workspace:FindFirstChild("BelowRoof"))
'''
open('/tmp/roof.luau','w').write(o); r=subprocess.run(['/tmp/luau/luau','-O2','/tmp/roof.luau'],capture_output=True,text=True,timeout=100); print((r.stdout+r.stderr)[-2500:])
