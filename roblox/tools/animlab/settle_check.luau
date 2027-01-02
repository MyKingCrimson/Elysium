-- how the added swing itself dies down after a turn about, a running landing and a stop: degrees of chest, arms, head behind or past the lean
local DT=1/60
local LC=require({__mod="AnimConfig"}).Loco
local function go(name,act)
 local b=Body.new(ARGS[1]~="none" and ARGS[1] or nil) b.stance,b.loco.seed="Idle",3 local v=Vector3.zero
 local function st(want,n,keep) local o={} for f=1,n do local d=want-v v=d.Magnitude<=190*DT and want or v+d.Unit*190*DT if not b.grounded then b.vy-=196.2*DT end b:step(DT,v) local y=b.loco.yield local lt=b.loco.late if keep and f%3==0 then table.insert(o,string.format("%d:%.0f/%.0f/%.0f",f,(lt[1]-lt[4]*0)*0.35+y.W[7],lt[2]+y.LS[7],lt[3]*.4+y.N[7])) end end if keep then print(name,table.concat(o," ")) end end
 act(b,st)
end
go("turn",function(b,st) st(Vector3.new(0,0,-16),90) st(Vector3.new(0,0,16),42,true) end)
go("land",function(b,st) st(Vector3.new(0,0,-16),90) b.grounded,b.vy=false,50 st(Vector3.new(0,0,-16),30) b.pos=Vector3.new(b.pos.X,3,b.pos.Z) b.grounded,b.vy=true,nil st(Vector3.new(0,0,-16),42,true) end)
go("stop",function(b,st) st(Vector3.new(0,0,-25),90) st(Vector3.zero,42,true) end)
