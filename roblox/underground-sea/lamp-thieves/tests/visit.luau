-- whole visits outside Studio: nobody aboard looks; somebody guards the lamp; somebody fights; the blow through frames as CombatServer asks for them
local V=vector.create
local Mind,Road,Data=require("../LampThiefMind"),require("../LampThiefRoad"),require("../LampThiefData")
local function rnd(seed) local s=seed return function() s=(s*16807)%2147483647 return s/2147483647 end end
local function ship(t) return Road.frame(0,-3000+0.9*math.sin(t*.8),0,0,0.04*math.sin(t*.8+1),0.05*math.sin(t)) end
local STAND={Jaeger=V(80,9,29.1),Longship=V(37,2,5.2),WhiteOak=V(60,-5,25.2)}
local function top(m) local z=-1e9 for n,f in m.sim.frames do if n~="Lamp" then z=math.max(z,f.p.z) end end return z+3000 end
local function visit(kind,hull,opt)
	local m=Mind.new(kind,hull,7,rnd(4242)) if not m then print(kind,hull,"no room") return end
	local road=m.road local lit=true local log={} local t=0 local hp=m.def.health local hits,frames=0,nil
	local fall=1e9 local deep=0
	while t<300 do t+=1/30
		local F=ship(t)
		local foe,far=nil,999
		if opt.guard and t>(opt.guard) then foe=Road.at(F,(STAND[hull] or V(60,3,29))) if m.sim.frames.P3 or m.sim.frames.S26 then far=vector.magnitude(m:middle()-foe) end end
		if opt.dodge and m.sim.mode=="strike" and m.clock/60>opt.dodge then foe=Road.at(F,(STAND[hull] or V(60,3,29))+V(0,-7,0)) end
		local s={ship=F,lit=lit,foe=foe,foeFar=far,atLamp=foe~=nil,free=true}
		if m.sim.mode=="strike" and frames then -- the combat system's part
			s.frames=frames+2
			if frames>=m.def.from*60 and frames<m.def.to*60 then m.senses=s m:blowsUntil(frames+2) local f=m:touch(frames,frames+2,foe-V(0,0,2),foe+V(0,0,2.4),1.0) if f and not opt.done then hits+=1 opt.done=true table.insert(log,string.format("%.1f HIT at frame %.0f",t,f)) end end
			frames+=2
		end
		for _,e in m:step(1/30,s) do
			if e[1]=="stole" then lit=false elseif e[1]=="lost" then lit=true elseif e[1]=="strike" then m:strike(1) frames=0 opt.done=false end
			if e[1]=="gone" then table.insert(log,string.format("%.1f gone, with the lamp: %s, highest part %.1f",t,tostring(e[2]),top(m))) print(kind,hull,opt.name) print("   "..table.concat(log," | ")) return end
			table.insert(log,string.format("%.1f %s",t,e[2] or string.upper(e[1])))
		end
		if t<0.05 then table.insert(log,string.format("highest part at the start %.1f",top(m))) end
		if opt.hit and t>opt.hit then opt.hit=opt.once and 1e9 or t+3.2 if m.phase~="arrive" and m.phase~="leave" then hp-=opt.dmg m:struck(hp<=0) end end
	end
	print(kind,hull,opt.name,"NEVER ENDED",m.phase,m.sim.mode,table.concat(log," | "))
end
for _,k in {{"Stalk","Jaeger"},{"Stalk","Longship"},{"Stalk","Coaster"},{"Snuffer","Jaeger"},{"Snuffer","Longship"},{"Snuffer","Cog"}} do visit(k[1],k[2],{name="unseen"}) end
visit("Stalk","WhiteOak",{name="somebody stands at the lamp",guard=12})
visit("Stalk","WhiteOak",{name="fought from second 40",guard=40,hit=41,dmg=25})
visit("Stalk","Jaeger",{name="struck once while it holds the lamp",hit=42,guard=41,dmg=5,once=true})
visit("Snuffer","Jaeger",{name="somebody stands at the lamp",guard=20})
visit("Snuffer","Longship",{name="the same, stepping aside",guard=20,dodge=.95})
visit("Snuffer","Longship",{name="killed",guard=20,hit=34,dmg=170})
