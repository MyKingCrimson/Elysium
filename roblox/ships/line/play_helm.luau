-- The whole wheel of a ship, every post and the rigging, with every key and the gamepad. Argument: a hull (default Jaeger), or "old" to read nothing extra.
-- Needs player.luau. A fault shows as ERROR; what never ran as COVER.
local hull = ... or "Jaeger"
local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local at
E.run(function()
	local S
	for _, name in { "Sea", "SeaSurface", "SeaField" } do local m = RS:FindFirstChild(name, true) local ok, v = pcall(E.require, m) if ok and type(v) == "table" and v.depth then S = v break end end
	for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 and S.depth(x, z - 900, 1.8e9) > 60 and S.depth(x + 600, z + 600, 1.8e9) > 60 then at = { x, z } end end end
end, server)
P.go(V3.new(at[1], 5, at[2]))
local admin = RS.AdminRemote
local function tool(...) local r = ask(admin, ...) print("F2", select(2, ...), r and r.ok, r and r.msg) return r end
local Client E.run(function() Client = E.require(RS.Ships.ShipClient) end, P.client)
local function here(f) local r E.run(function() r = f() end, P.client) return r end
local function say(what, ok) print((if ok then "ok    " else "FAULT ") .. what) end
local function sim() return Client.ship() and Client.ship().predict.sim end
tool("Ship", "sail", { id = hull })
for _, op in { "ship", "fill" } do tool("Company", op, { id = hull }) end
E.play(4)
P.tap("E") E.play(1.5)
say("E takes the wheel", Client.atHelm())
P.tap("W") P.tap("W") P.tap("W") E.play(5) say("sails up: " .. sim().sail, sim().sail > 2)
local yaw = sim().yaw P.press("A") E.play(4) P.press("A", true) say(("port: %.2f"):format(sim().yaw - yaw), math.abs(sim().yaw - yaw) > 0.03) local one = sim().yaw - yaw
yaw = sim().yaw E.play(1.5) P.press("D") E.play(6) local turned = sim().yaw - yaw P.press("D", true) say(("starboard: %.2f"):format(turned), turned * one < 0)
P.press("A") P.press("D") E.play(1) say("both keys: rudder in the middle", math.abs(Client.ship().predict.input.rudder) < 0.01) P.press("A", true) P.press("D", true)
P.press("F") E.play(1) say("brace", Client.ship().predict.input.brace == true) P.press("F", true) E.play(0.5) say("brace over", not Client.ship().predict.input.brace)
P.press("MouseButton2") E.play(0.5) P.tap("MouseButton1") E.play(1.5) P.press("MouseButton2", true)
P.tap("R") E.play(4) P.tap("MouseButton1") E.play(3)
tool("Ship", "spawn", { id = "Coaster", foe = true }) E.play(8) P.tap("MouseButton1") E.play(4)
P.tap("E") E.play(1)
for _, k in { "L", "L", "T" } do P.tap(k) E.play(2) end
P.tap("C") E.play(1) P.press("A") E.play(1) P.press("A", true) P.tap("C") E.play(1)
for _, op in { "hit", "mast", "mend", "alongside" } do tool("Ship", op, {}) E.play(4) end
-- the gamepad
for _, k in { "DPadUp", "DPadDown", "ButtonL1", "ButtonL2", "ButtonR2", "ButtonR1", "ButtonX", "DPadLeft", "DPadRight", "ButtonY", "ButtonY" } do P.tap(k) E.play(0.6) end
P.tap("S") P.tap("S") P.tap("S") P.tap("S") E.play(4) say("sails in: " .. sim().sail, sim().sail < 0.3)
P.tap("X") E.play(2) say("left the wheel", not Client.atHelm())
-- the wheel again with E, off with B
local Deck, Muster = P.need(RS.Ships.ShipDeck), P.need(RS.Ships.Muster)
local function stand(x, y, z) -- feet at a place on the deck
	local p = Client.ship().predict.pose
	local a, b, c = here(function() return table.pack(E.require(RS.Ships.ShipSim).toWorld(p, x, y + 3, z)) end)[1], nil, nil
	local t = here(function() return table.pack(E.require(RS.Ships.ShipSim).toWorld(p, x, y + 3, z)) end)
	P.go(V3.new(t[1], t[2], t[3])) E.play(1)
end
local h = Deck.wheel(hull) stand(h.x, h.y, h.z) P.tap("E") E.play(1.5) say("E takes the wheel", Client.atHelm()) P.tap("ButtonB") E.play(1.5) say("B leaves it", not Client.atHelm())
local Station, Climb, Sim E.run(function() Station = E.require(RS.Ships.ShipStation) Climb = E.require(RS.RigClimb) Sim = E.require(RS.Ships.ShipSim) end, P.client)
for _, id in { "sails", "port", "starboard", "fore", "mend", "oil", "watch" } do
	if Muster.post(hull, id) then
		tool("Company", "post", { id = id }) E.play(if id == "oil" then 6 else 1.5) P.tap("E") E.play(1.5) say("post " .. id, Station.post() == id)
		P.tap("MouseButton1") E.play(1) P.tap("R") E.play(1) P.tap("C") E.play(0.5) say("book opens", Client.reading()) P.tap("C") E.play(0.5) say("the same key shuts it", not Client.reading())
		P.tap("X") E.play(1.5) say("left " .. id, Station.post() == nil)
	else print("no post " .. id) end
end
-- the rigging: up, rest, down with C; up again, slide with Space
local Rig E.run(function() Rig = E.require(RS.Rigging) end, P.client)
local ladders = here(function() return Climb.ladders(hull) end)
print("ladders", #ladders)
for n, l in ladders do
	if n > 2 then break end
	local base = if l.wall then l.wall.foot + l.wall.out * (if n == 1 then 0.9 else 1.5) else l.foot + l.along * l.gate + V3.new(-1.7 * l.side, 0, 1.6 * l.entry)
	stand(base.X, base.Y, base.Z)
	for _, off in { "C", "Space" } do
		local d = w:GetService("Workspace"):FindFirstChild("ShroudFoot") local p = d and d:FindFirstChildOfClass("ProximityPrompt")
		say("ladder " .. n .. " offered: " .. tostring(p and p.ActionText) .. " " .. tostring(p and p.Enabled), p ~= nil)
		if p then
			E.run(function() E.require(RS.TraverseLocal).moveInput = function() return 1, 0 end end, P.client) P.tap("E") E.play(0.3)
			if not Rig.busy() and p.Enabled and p.Parent and p.Parent.Parent then E.hear(p, "Triggered", E.player) end
			local function walk(k) E.run(function() E.require(RS.TraverseLocal).moveInput = function() return k, 0 end end, P.client) E.play(if k == 0 then 0.1 else 5) end -- the stand-in does not turn W into a walk
			walk(1) walk(1) say("no post taken along", here(function() return E.require(RS.Ships.ShipStation).post() == nil end)) say("no post taken along", here(function() return E.require(RS.Ships.ShipStation).post() == nil end)) say("climbing, now " .. tostring(E.player.Character.HumanoidRootPart.Position.Y - Client.ship().predict.pose.y) .. " above the keel's line", Rig.busy() == "rig") walk(0) E.play(2) for n, b in E.binds do for _, k in b.keys do if k.Name == off then print("bound", n, b.pr, b.n) end end end P.tap(off) E.play(if off == "C" then 3 else 8) if off == "Space" then walk(-1) walk(0) end say("down by " .. off, Rig.busy() == nil)
			stand(base.X, base.Y, base.Z)
		end
	end
end
tool("Ship", "clear") E.play(1)
E.report()
for _, n in { "ShipClient", "ShipStation", "ShipCrew", "ShipView", "Rigging", "RigClimb" } do E.unused(n) end
