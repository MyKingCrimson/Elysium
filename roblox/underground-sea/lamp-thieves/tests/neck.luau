-- the neck of the snuffer up and down a whole post: no bend sharper than 37 degrees, no whipping (fastest head), hardly ever inside the wood
local Mind,Road=require("../LampThiefMind"),require("../LampThiefRoad")
-- sharpest bend between two joints of the neck, and how near it comes to the post, over a whole visit
for _,h in {"Longship","Jaeger"} do local m=Mind.new("Snuffer",h,7,function() return .5 end) local s=m.sim local F=Road.frame(0,-3000,0,0,0,0) local function w() return Mind.world("Snuffer",m.road,F,{}) end
local sharp,at,near=1,0,99 local up=true local st=m.road.coil.stem s:order("climb",{to=Mind.seat("Snuffer",m.road,s)}) IN={} local many=0 local mx,last,fast=0,nil,0
for i=1,3000 do s:step(1/60,w()) if s.events.there and up then up=false s:order("climb",{to=m.start}) end
 local P=s.frames.S41.p if last then local v=vector.magnitude(P-last)*60 mx=math.max(mx,v) if v>110 then fast+=1 end end last=P
 for k=26,40 do local c=vector.dot(s.frames["S"..k].x,s.frames["S"..(k+1)].x) if c<.8 then many+=1 end if c<sharp then sharp=c at=i/60 end local p=s.frames["S"..k].p-F.p if k>27 and p.z>0 then for _,q in st do local r_=(vector.magnitude(vector.create(p.x,p.y,p.z)-q)) near=math.min(near,r_) if r_<.85 then IN[k]=(IN[k] or 0)+1 break end end end end end
print(h,"sharpest bend",math.deg(math.acos(math.max(-1,sharp))),"at",at,"bends over 37 degrees",many,"nearest to the timber",near,"fastest head",mx,"frames over 110:",fast) local o={} for k,v in IN do table.insert(o,k..":"..v) end print("inside the wood, frames of 3000 a joint",table.concat(o," ")) end

