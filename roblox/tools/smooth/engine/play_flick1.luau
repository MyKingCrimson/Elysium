local P=require("./player")
local src=require("./flick_src")
local E,w=P.E,P.E.world
local V3,CF,task,Inst=E.lib.Vector3,E.lib.CFrame,E.lib.task,E.lib.Instance
local ws,RS=w:GetService("Workspace"),w:GetService("ReplicatedStorage")
P.start()
local function exec(s,name,side)
	local o=Inst.new("LocalScript") o.Name=name
	local f,err=loadstring(s,"@"..name) assert(f,err)
	setfenv(f,E.env(o,side.side))
	local out E.run(function() out=table.pack(f()) end,side) return out and out[1]
end
print(exec(src[1],"flick1",P.server))
local s=src[2]:gsub("local ONLY = nil",'local ONLY = { "Golden Wood" }')
-- things that flash, placed where it goes
E.run(function()
	local f=Inst.new("Folder") f.Name="FakeLayer" f.Parent=ws:FindFirstChild("ElysiumMap") or ws
	local a=Inst.new("Part") a.Name="Blinker7" a.Anchored=true a.Size=V3.new(20,20,20) a.Position=V3.new(-3136,255,3120) a.Parent=f
	local b=a:Clone() b.Name="Fader" b.Parent=f
	local c=a:Clone() c.Name="Streamed" c.Parent=f
	local many={} for i=1,40 do local p=a:Clone() p.Name="Blade" p.Size=V3.new(4,4,4) p.Position=V3.new(-3136+(i-20)*2,250,3148+(if i%2==0 then 50 else -50)) p.Parent=f many[i]=p end
	local lamp=Inst.new("PointLight") lamp.Parent=a
	task.spawn(function() while true do
		task.wait(2) a.Transparency=1 lamp.Enabled=false task.wait(0.4) a.Transparency=0 lamp.Enabled=true
		for i=1,10 do b.LocalTransparencyModifier=i/10 task.wait(0.07) end for i=10,0,-1 do b.LocalTransparencyModifier=i/10 task.wait(0.07) end
		c.Parent=nil task.wait(0.5) c.Parent=f
		for _,p in many do p.Transparency=1 end task.wait(0.4) for _,p in many do p.Transparency=0 end
		w:GetService("Lighting").ExposureCompensation+=0.5 task.wait(0.3) w:GetService("Lighting").ExposureCompensation-=0.5
	end end)
end,P.client)
print(exec(s,"flick2",P.client))
local c=os.clock()
E.play(18,1/60)
E.run(function() local o=E.lib.OverlapParams.new() o.MaxParts=4000 local r=ws:GetPartBoundsInRadius(ws.CurrentCamera.CFrame.Position,150,o) print("bounds",#r) for _,p in r do if p.Name=="Blinker7" then print("there",#p:GetChildren()) end end end,P.client)
print("took",os.clock()-c, RS:GetAttribute("FlickerState"))
print(exec(src[3],"flick3",P.client))
E.report()
