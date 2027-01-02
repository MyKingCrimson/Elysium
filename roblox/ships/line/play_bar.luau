local P = require("./player") local E, w = P.E, P.E.world local RS = w:GetService("ReplicatedStorage") local V3=E.lib.Vector3
P.start() local W,C,B=P.need(RS.Ships.ShipWaters),P.need(RS.Ships.ShipConfig),P.need(RS.Ships.HarbourBerths)
local low local Sea E.run(function() Sea=E.require(RS.Sea) low=W.lowest() end,P.server)
E.run(function() for _,id in {"StormCutter","Jaeger","Deepmaw","Bulwark"} do for s=0,1500,10 do if W.of(0).depth(-7850,6344,low+s)>=C.hull(id).draft+1 then print("OPENS",id,Sea.level(20000,0,low+s),s) break end end end end,P.server)
for _,a in {{"low",-5},{"high",1410}} do
 E.run(function() E.now=low-1.8e9+a[2] end,P.server) E.play(2)
 for _,id in {"Skiff","Jaeger","Bulwark"} do for _,h in {"hearthholm","dalbry"} do
  local p for _,q in B.Places do if q.id==h then p=q end end
  P.root().Anchored=true P.go(V3.new(p.desk[1],p.desk[2]+3,p.desk[3])) E.play(.5)
  P.ask(RS.AdminRemote,"Company","reset",{}) P.ask(RS.AdminRemote,"Company","ship",{id=id}) E.play(.6)
  print("BAR",a[1],id,h,select(2,P.ask(RS.CompanyRemotes.Ask,"launch"))) E.play(1) P.ask(RS.AdminRemote,"Ship","clear",{}) E.play(.3) end end end
E.report()
