-- where on the after deck a blow lands: people stand on the ships' own floors (ShipDeck), the lamp thief sits at the lamp. Also: stepping aside, and a guard beyond reach
local V=vector.create
local Mind,Road,Data=require("../LampThiefMind"),require("../LampThiefRoad"),require("../LampThiefData")
-- after deck: { from, to (aft), half its breadth, floor }
local DECK={Jaeger={56,82,14,26.1},Longship={27,40,5,2.16},WhiteOak={40,62,8,22.2},Ironside={48,74,9,26.1},Cog={26,45,7,25.3},Coaster={12,20,5,1.9},BellTender={10,20,7,2.2},StormCutter={22,36,5,3.51},Lifter={24,36,3,9.65}}
local function blow(kind,h,at,aside)
	local m=Mind.new(kind,h,7,function() return .5 end) local t=0
	Mind.place(kind,m.sim,Mind.seat(kind,m.road,m.sim)) m.phase,m.wait,m.most,m.t="watch",1e9,1e9,1
	local foe=at
	local function s() local F=Road.frame(0,-3000+.9*math.sin(t*.8),0,0,.04*math.sin(t*.8+1),.05*math.sin(t)) return {ship=F,lit=true,foe=Road.at(F,foe),foeFar=9,free=false} end
	for i=1,150 do t+=1/60 m:step(1/60,s()) end
	local far=vector.magnitude(m:middle()-s().foe) m:strike(1) local hit,near=nil,99
	for f=2,m.def.to*60,2 do t+=2/60 if aside and f>=aside then foe=at+V(0,at.y>0 and -7 or 7,0) end local q=s() m.senses=q m:blowsUntil(f)
		hit=hit or (f>m.def.from*60 and m:touch(math.max(m.def.from*60,f-2),f,q.foe-V(0,0,2),q.foe+V(0,0,2.4),1.0) or nil)
		if not aside then local tr=m.trace[#m.trace] if tr.shapes then for _,r in tr.shapes do near=math.min(near,vector.magnitude(r.b-q.foe)-r.r) end end end end
	return hit,far,near
end
for _,k in {{"Snuffer","Jaeger"},{"Snuffer","Longship"},{"Stalk","Jaeger"},{"Stalk","Longship"},{"Stalk","WhiteOak"},{"Stalk","Ironside"},{"Stalk","Cog"},{"Stalk","Coaster"},{"Stalk","StormCutter"}} do
	local d,r=DECK[k[2]],Road.of(k[2]) print(k[1].." on "..k[2])
	for i=0,3 do local x=d[2]-(d[2]-d[1])*i/3 local o={} for _,side in {-1,0,1} do local at=V(x,r.lamp.y*0+side*d[3]*.8,d[4]+3)
		local hit,far,near=blow(k[1],k[2],at) table.insert(o,string.format("%s far %.0f near %.1f",hit and string.format("hit %.2f",hit/60) or "-",far,near)) end print(string.format("  %.0f aft: ",x)..table.concat(o,"   ")) end
end
