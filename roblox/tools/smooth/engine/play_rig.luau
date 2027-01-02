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
local Deck, Muster = P.need(RS.Ships.ShipDeck), P.need(RS.Ships.Muster)
local function stand(x, y, z) -- feet at a place on the deck
	local p = Client.ship().predict.pose
	local a, b, c = here(function() return table.pack(E.require(RS.Ships.ShipSim).toWorld(p, x, y + 3, z)) end)[1], nil, nil
	local t = here(function() return table.pack(E.require(RS.Ships.ShipSim).toWorld(p, x, y + 3, z)) end)
	P.go(V3.new(t[1], t[2], t[3])) E.play(1)
end
local Climb, Sim E.run(function() Climb = E.require(RS.RigClimb) Sim = E.require(RS.Ships.ShipSim) end, P.client)

tool("Company", "post", { id = "oil" }) E.play(1.5)
local St E.run(function() St = E.require(RS.Ships.ShipStation) end, P.client)
for _, d in w:GetDescendants() do if d:IsA("ProximityPrompt") and d.Enabled and d.Parent:IsA("BasePart") and (d.Parent.Position - E.player.Character.HumanoidRootPart.Position).Magnitude < 15 then print("prompt", d.ActionText, d.ObjectText, (d.Parent.Position - E.player.Character.HumanoidRootPart.Position).Magnitude, d.MaxActivationDistance, d.Parent.Name) end end
P.tap("E") E.play(1.5) print("post", St.post(), Client.atHelm())
P.tap("X") E.play(1)
-- the rigging: up, rest, down with C; up again, slide with Space
local Rig E.run(function() Rig = E.require(RS.Rigging) end, P.client)
local ladders = here(function() return Climb.ladders(hull) end)
print("ladders", #ladders)
print(xpcall(function()
for n, l in ladders do
	if n > 2 then break end
	local base = if l.wall then l.wall.foot + l.wall.out * (if n == 1 then 0.9 else 1.5) else l.foot + l.along * l.gate + V3.new(-1.7 * l.side, 0, 1.6 * l.entry)
	stand(base.X, base.Y, base.Z)
	local r = here(function() local L = E.require(RS.TraverseLocal) local c, rt = L.body() local p = Client.ship().predict.pose return { L.owner, rt and rt.Position, c and c.Name } end) print("body", r[1], r[2], r[3], V3.new(base.X, base.Y, base.Z), E.player.Character.HumanoidRootPart.Position)
	local q = here(function() local p = Client.ship().predict.pose local c = E.player.Character.HumanoidRootPart.Position local D = E.require(RS.Ships.ShipDeck) local a = table.pack(Sim.toShip(p, c.X, c.Y, c.Z)) return { p.y, a[1], a[2], a[3], D.aboard(hull, a[1], a[2] - 3, a[3]), D.height and D.height(hull, a[1], a[3]), tostring(Client.aboard and Client.aboard(E.player)), E.require(RS.Rigging).busy(), w:FindFirstChild("ShroudFoot", true) } end) print("ship y", q[1], "me", q[2], q[3], q[4], "aboard", q[5], q[6], q[7], q[8], q[9])
	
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

end, function(e) return (type(e) == "table" and (e.message or e[1]) or tostring(e)) .. debug.traceback() end))
tool("Ship", "clear") E.play(1)
E.report()
for _, n in { "ShipClient", "ShipStation", "ShipCrew", "ShipView", "Rigging", "RigClimb" } do E.unused(n) end
