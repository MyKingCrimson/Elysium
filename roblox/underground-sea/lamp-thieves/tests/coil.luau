-- the snuffer on the ships it can wind itself round: does the bell meet the lamp, does the neck stay out of the post. Prints the road for tests/hulls.py
local V=vector.create
local M,R,Road,Live=require("../SnufferMotion"),require("../SnufferRig"),require("../LampThiefRoad"),require("../LivePose")
local len,dot=vector.magnitude,vector.dot
for _,hull in {"Longship","Jaeger"} do
	local r=Road.of(hull) local L=r.lamp local road=Road.coil(r,M.wind) local stem=road.stem
	local S=M.new(R,road,4) S.q=road.stop
	local miss,shut,into=99,99,0
	for i=1,60*13 do local t=i/60 if i==60 then S:order("take") end
		local F=Road.frame(0,0.9*math.sin(t*.8),0,0.3,0.04*math.sin(t*.8+1),0.05*math.sin(t))
		local W={ship=F,lamp=Road.at(F,L)} S:step(1/60,W)
		if S.events.dark then local h=S.frames.S41 local e=W.lamp-(h.p+h.x*(M.CFG.Gap)) e-=h.x*dot(e,h.x) miss=len(e) shut=dot(W.lamp-(h.p+h.x*M.CFG.Gap),h.x) end
		if i%6==0 then for k=26,41 do local q=S.frames["S"..k].p-F.p q=V(dot(q,F.x),dot(q,F.y),dot(q,F.z)) local b=99 for j=1,#stem-1 do local ab=stem[j+1]-stem[j] local c=stem[j]+ab*math.clamp(dot(q-stem[j],ab)/dot(ab,ab),0,1) b=math.min(b,len(q-c)) end into=math.max(into,1.6-b) end end
	end
	print(string.format("%s: aside %.2f along %.2f into %.2f",hull,miss,shut,into))
	for i,p in road.p do print("road",hull,p.x,p.y,p.z) end
end
