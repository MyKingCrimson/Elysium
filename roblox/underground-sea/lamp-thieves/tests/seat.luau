-- for every ship: where must the stalk sit so that its claws meet the lamp, and does its body stay out of the wood
local V=vector.create
local M,R,Road=require("../StalkMotion"),require("../StalkRig"),require("../LampThiefRoad")
local function run(hull,seat,verbose)
	local road=Road.of(hull) local S=M.new(R,3) 
	local s=0 for i=1,#road.stem do if road.stem[i].z<seat then s=road.run[i] end end
	S.s=s local gap,into=99,0
	for i=1,60*9 do local t=i/60
		if i==20 then S:order("steal") end
		local F=Road.frame(0,0.9*math.sin(t*.8),0,0.3,0.04*math.sin(t*.8+1),0.05*math.sin(t))
		local W={path=Road.path(road,F),lamp=Road.lamp(road,F),last=road.last}
		S:step(1/60,W)
		if S.events.taken then gap=vector.magnitude(S.frames.Grip.p-S.home) end
		-- into the wood: behind the outermost line, below its end
		for _,n in {"P5","P4","P3","P2","Head"} do local q=S.frames[n].p-F.p local l=V(vector.dot(q,F.x),vector.dot(q,F.y),vector.dot(q,F.z))
			for j=1,#road.stem-1 do local a,b=road.stem[j],road.stem[j+1] if l.z>=a.z and l.z<b.z then local x=a.x+(b.x-a.x)*(l.z-a.z)/(b.z-a.z)+.75 into=math.max(into,x+0.9-l.x) break end end end
	end
	return gap,into
end
for _,hull in {"StormCutter","Lifter","Cog","Longship","WhiteOak","Ironside","Jaeger","Coaster","BellTender"} do
	local o={hull}
	local L=Road.of(hull).lamp.z
	for d=-26,-8,3 do local g,i=run(hull,L+d) table.insert(o,string.format("%d: %.2f/%.1f",L+d,g,i)) end
	print(table.concat(o,"  "))
end
