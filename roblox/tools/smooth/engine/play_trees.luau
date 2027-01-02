local P=require("./player")
local E,w=P.E,P.E.world
local V3,CF,task,Inst=E.lib.Vector3,E.lib.CFrame,E.lib.task,E.lib.Instance
local ws,RS,CS=w:GetService("Workspace"),w:GetService("ReplicatedStorage"),w:GetService("CollectionService")
P.start()
for _,l in {0,1,2,3} do local f=RS.TreeShapes:FindFirstChild("ForestBirch1_L"..l) if f then local n={} for _,c in f:GetChildren() do table.insert(n,c.Name) end print("L"..l,table.concat(n," ")) end end
local cam=ws.CurrentCamera
local at=cam.CFrame.Position
local list={}
E.run(function()
	local f=Inst.new("Folder") f.Name="Wood" f.Parent=ws
	for i,d in {40,150,250,350,500} do
		local m=Inst.new("Model") m.Name="ForestBirch1" m.WorldPivot=CF.new(at+V3.new(d,-5,i*3)) m.Parent=f m:AddTag("ForestClump")
		list[i]={m=m,d=d}
	end
end,P.client)
local holder=ws.ForestFarLocal
local function look(t)
	local out={}
	for i,e in list do
		local p=e.m:GetPivot().Position
		local near,own=0,0
		for _,q in holder:GetChildren() do local o=q.Position-p if math.abs(o.X)<1.5 and math.abs(o.Z)<1.5 then near=math.max(near,1-q.LocalTransparencyModifier) end end
		for _,q in e.m:GetChildren() do own=math.max(own,1-q.LocalTransparencyModifier) end
		table.insert(out,("%d: far %.1f own %.1f%s"):format(e.d,near,own,if math.max(near,own)<0.99 then " GAP" else ""))
	end
	print(t,table.concat(out," | "))
end
local function parts(on,which)
	E.run(function()
		for _,e in list do
			if on then
				for _,n in which or {"Leaves","Trunk"} do local p=Inst.new("MeshPart") p.Name=n p.Anchored=true p.Size=V3.new(8,10,8) p.Position=e.m:GetPivot().Position p.Parent=e.m end
			else for _,c in e.m:GetChildren() do c.Parent=nil end end
		end
	end,P.client)
end
E.play(2) look("empty models")
parts(true,{"Leaves"}) E.step(1/60) look("leaves only") E.play(1.5) look("leaves, later")
parts(true,{"Trunk"}) for i=1,10 do E.play(0.25) look("whole +"..i*0.25) end
parts(false) E.step(1/60) look("streamed out, one frame") E.play(1) look("out, later")
parts(true) E.play(3) look("back")
E.report()
