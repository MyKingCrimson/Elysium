local P=require("./player")
local E,w=P.E,P.E.world
local V3,CF=E.lib.Vector3,E.lib.CFrame
P.start()
local ws=w:GetService("Workspace")
local function ride(name,at,dir,speed,secs)
	P.go(at) E.play(6,1/30)
	E.cost={} local c=os.clock() local n=math.floor(secs*60)
	for i=1,n do
		local r=P.root() if r then r.CFrame=CF.lookAlong(r.Position+dir*speed/60,dir) end
		ws.CurrentCamera.CFrame=CF.lookAlong(at+dir*speed/60*i+V3.new(0,8,0)-dir*13,dir)
		E.real=os.clock() E.play(1/60,1/60) E.real=nil
	end
	local all={} local sum=0
	for k,q in E.cost do table.insert(all,{k,q[1]*1000/n,q[2]/n,q[3]*1000}) sum+=q[1] end
	table.sort(all,function(a,b) return a[2]>b[2] end)
	print("== "..name,"whole ms a frame",(os.clock()-c)*1000/n,"scripts",sum*1000/n)
	for i=1,math.min(32,#all) do local q=all[i] print(("%-95s %7.3f ms  %5.1f calls  worst %7.1f"):format(q[1],q[2],q[3],q[4])) end
	E.cost=nil
end
ride("War Road",V3.new(-2634,215,4150),V3.new(0,0,1),60,5)
ride("Vessina meadow",V3.new(-6213,100,800),V3.new(-.5,0,.86),60,5)
ride("Sea",V3.new(-6700,8,5900),V3.new(0,0,1),40,4)
