-- Every piece of a ship hangs on one body: is it where it should be, whatever happens to her? Hull, parts fitted, holes, oars, the mast that falls, far and near again, a crew that comes and goes.
local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local hull = (...) or "Ironside" if hull == "" then hull = "Ironside" end
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local bad = 0
local function say(what, ok) if not ok then bad += 1 end print(if ok then "ok   " else "FAULT", what) end
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 and S.depth(x, z - 900, 1.8e9) > 60 and S.depth(x + 600, z + 600, 1.8e9) > 60 then at = { x, z } end end end end, server)
P.go(V3.new(at[1], 5, at[2]))
local function tool(...) local r = ask(RS.AdminRemote, ...) print("F2", r and r.ok, r and r.msg) end
tool("Ship", "sail", { id = hull }) E.play(1) tool("Company", "fill", { id = hull }) E.play(12)
local Client, View, Body E.run(function() Client, View, Body = E.require(RS.Ships.ShipClient), E.require(RS.Ships.ShipView), E.require(RS.Ships.ShipBody) end, P.client)
local ship = Client.ship() local v = ship.view
local W = w:GetService("Workspace")
local cam = W.CurrentCamera
-- every piece that is in the world: carried by something anchored, and where the ship has it
local function check(what, falling)
	local c, lost, off, far, n = ship.cf, 0, 0, 0, 0
	local fell = {} for _, s in v.spars do fell[s.part] = true end for _, k in v.turning do fell[v.parts[k.index]] = true end for _, i in v.nets do fell[v.parts[i]] = true end
	for i, p in v.parts do
		if p:IsDescendantOf(W) then n += 1 if not fell[p] and (p.Position - (c * v.rel[i]).Position).Magnitude > 0.05 then off += 1 end end
	end
	local tops = { W.ClientShips } local reach = (v.isFar and 900 or 1) * 0 + 260
	for _, p in W.ClientShips:GetDescendants() do
		if p:IsA("BasePart") then if not E.holds(p) then lost += 1 print("  loose", p:GetFullName()) end
			if p.Transparency < 1 and p:IsDescendantOf(v.model) and not falling and (p.Position - c.Position).Magnitude > reach then far += 1 print("  astray", p:GetFullName(), p.Position - c.Position) end end
	end
	say(("%s: %d pieces, %d off their place, %d loose, %d astray"):format(what, n, off, lost, far), off + lost + far == 0)
end
check("lying there")
local was = Body.writes E.frame0 = E.frame E.play(2) print(("writes a frame %.1f"):format((Body.writes - was) / (E.frame - E.frame0)))
E.run(function() ship.predict:steer(1, 0.6, false) end, P.client) E.play(6) check("under way in the waves")
tool("Ship", "hit") E.play(2) tool("Ship", "hit") E.play(3) check("holes in her side, holed " .. v.holed) say("she has holes", v.holed > 0)
E.run(function() v:fit({ "BoneRam", "SeamLantern", "Work_RunningGear3", "Work_DeckLamps3", "Work_Caulking2" }) end, P.client) E.play(1) check("fitted, " .. #v.parts - v.bare .. " pieces more")
local function high() local y, n = 0, 0 for _, s in v.spars do y += ship.cf:PointToObjectSpace(s.part.Position).Y n += 1 end return n > 0 and y / n or 0 end
local before = high() tool("Ship", "mast") E.play(1.2) print("mast", before, high()) E.play(6) say(("the mast is down: %.1f, now %.1f"):format(before, high()), #v.spars == 0 or high() < before - 3) check("mast down", true)
for _, s in v.sails do if s.falls and s.part.Transparency < 1 then say("a sail of the broken mast hangs with it", E.holds(s.part)) break end end
if #v.spars > 0 then -- cut loose long ago: gone, and sinking no further (the end of the world would take a joined mast for good)
	E.run(function() v:cutLoose(W:GetServerTimeNow() - 2000) end, P.client) E.play(1) say(("cut loose long ago: at %.0f"):format(high()), high() > -200)
end
tool("Ship", "mend") E.play(3) say(("the mast stands again: %.1f"):format(high()), math.abs(high() - before) < 0.1) check("whole again")
-- far off and back: the light version, then she herself
E.run(function() for _, d in { 1200, 60 } do for i = 1, 20 do v:pose(ship.pose, ship.predict.sim, 1.8e9 + E.now + i / 60, d) end if d == 1200 then local far = v.distant if far then local ok = true for _, p in far.model:GetChildren() do if p.Name ~= "Keel" and p:IsA("BasePart") and not E.holds(p) then ok = false end end print("far version", #far.model:GetChildren(), (far.FarHull.Position - ship.cf.Position).Magnitude) say("far version hangs together and is where she is", ok and v.model.Parent == nil and (far.FarHull.Position - ship.cf.Position).Magnitude < 60) else print("no far version") end end end end, P.client)
E.play(1) check("near again")
-- a hand makes room and comes back
local c = ship.crew local post for i = 1, c.hands do if c.places[i].post and c.places[i].post ~= "helm" then post = c.places[i].post break end end
if post then
E.run(function() c:held({ [post] = 99 }) end, P.client) E.play(1) local gone = 0 for i = 1, c.hands do if c.away[i] and c.figures[i].model.Parent == nil and c.figures[i].trim.Parent == nil then gone += 1 end end say("one hand made room at " .. post, gone == 1)
E.run(function() c:held({}) end, P.client) E.play(1) gone = 0 for i = 1, c.hands do if c.figures[i].model.Parent == nil then gone += 1 end end say("and is back", gone == 0) check("crew whole")
else print("no posts aboard") end
E.run(function() for _, q in { 0, 3 } do RS.Ships:SetAttribute("x", q) E.require(RS.Ships.ShipCrew).setQuality(q) View.setQuality(q) for _ = 1, 60 do E.step(1 / 30) end end end, P.client) check("quality down and up")
tool("Ship", "clear") E.play(2) local left = 0 for _, m in W.ClientShips:GetChildren() do left += 1 end say("nothing is left of her: " .. left, left == 0)
print(bad == 0 and "ALL OK" or bad .. " FAULTS")
E.report()
