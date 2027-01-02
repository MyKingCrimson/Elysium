-- Four ships: poses, pieces written, sea asked and replays a second; then one ship per captain: dying and sailing again leaves no second ship.
local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 then at = { x, z } end end end end, P.client)
P.go(V3.new(at[1], 5, at[2]))
local function tool(...) local r = ask(RS.AdminRemote, ...) print("F2", r and r.ok, r and r.msg) end
tool("Ship", "sail", { id = "Ironside" }) E.play(1)
for _, id in { "Bulwark", "Deepmaw", "WhiteOak" } do tool("Ship", "spawn", { id = id }) E.play(1) end
E.play(6)
local n = { poses = 0, writes = 0, asks = 0, steps = 0, words = 0 }
local Fleet, Service
E.run(function()
	for _, name in { "height" } do local f = S[name] S[name] = function(...) n.asks += 1 return f(...) end end
	local function count(m, name, key) local t = E.require(m) local f = t[name] t[name] = function(...) n[key] += 1 return f(...) end end
	count(RS.Ships.SailorPose, "joints", "poses") count(RS.Ships.ShipSim, "step", "steps") count(RS.Ships.ShipPredict, "server", "words")
	Fleet = E.require(RS.Ships.ShipFleet)
end, P.client)
local body = E.run and nil
local w0, f0
E.run(function() w0 = E.require(RS.Ships.ShipBody).writes end, P.client) f0 = E.frame
E.play(5)
local w1 E.run(function() w1 = E.require(RS.Ships.ShipBody).writes end, P.client)
local f = E.frame - f0
print(("LIGHT frames %d, a frame: poses %.2f, written %.1f, steps %.2f, words %.2f, sea asked %.1f"):format(f, n.poses / f, (w1 - w0) / f, n.steps / f, n.words / f, n.asks / f))
for id, s in Fleet.ships do print("PREDICT", s.hull, "replays", s.predict.replays, "added", s.predict.added, "jumps", s.predict.jumps) end
local pl = w:GetService("Players"):GetPlayers()[1]
local function list(what) local t = {} for id, s in Fleet.ships do table.insert(t, s.hull .. " " .. id) end table.sort(t) print("SHIPS " .. what .. ": " .. table.concat(t, ", ")) return #t end
local before = list("before death")
E.run(function() pl.Character.Humanoid.Health = 0 end) E.play(8) list("after death")
P.go(V3.new(at[1] - 1500, 5, at[2]))
tool("Ship", "sail", { id = "Cog" }) E.play(3)
assert(list("sailed again") == before, "one ship per captain")
E.report()
