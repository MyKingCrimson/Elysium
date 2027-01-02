-- Four ships close together: what each guarded part of the ships' frame costs, and how often it asks the sea. Interpreted stand-in: shares, not milliseconds of the game.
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
E.play(10)
local cost, asks, calls, counting = {}, {}, {}, nil
local asked = 0
E.run(function()
	local G = E.require(RS.Ships.ShipClient).guard
	for _, name in { "height", "bed", "depth", "current", "keep", "whirl" } do local f = S[name] if f then S[name] = function(...) asked += 1 return f(...) end end end
	local function note(key, c, a) cost[key] = (cost[key] or 0) + c asks[key] = (asks[key] or 0) + a calls[key] = (calls[key] or 0) + 1 end
	local run = G.run
	G.run = function(self, key, fn, ...) local a, q = os.clock(), asked local r = table.pack(run(self, key, fn, ...)) note(key:gsub(" %d+", ""), os.clock() - a, asked - q) return table.unpack(r, 1, r.n) end
	local function wrap(t, n, label) local f = t[n] t[n] = function(...) local a, q = os.clock(), asked local r = table.pack(f(...)) note(label, os.clock() - a, asked - q) return table.unpack(r, 1, r.n) end end
	local M = RS.Ships
	wrap(E.require(M.ShipPredict), "frame", "  . predict") wrap(E.require(M.ShipPredict), "server", "  . server's word") wrap(E.require(M.ShipSim), "step", "  . one step") wrap(E.require(M.ShipView), "pose", "  . hull drawn") wrap(E.require(M.SailorPose), "joints", "  . limbs") wrap(E.require(M.ShipBody), "move", "  . whole bodies moved") wrap(E.require(M.ShipBody), "put", "  . pieces put") wrap(E.require(M.ShipRopes), "halyards", "  . halyards") wrap(E.require(M.ShipRopes), "fall", "  . deck rope") wrap(E.require(M.ShipRopes), "beat", "  . rope beat") wrap(E.require(M.ShipCrew), "weather", "  . rough water") wrap(E.require(M.ShipCrew), "pose", "  . crews posed") wrap(E.require(M.CrewWatch), "step", "  . crew watch") wrap(E.require(M.SailorPose), "at", "  . stances") wrap(E.require(M.SailorPose), "mix", "  . stances mixed")
end, P.client)
local Fleet = nil E.run(function() Fleet = E.require(RS.Ships.ShipFleet) end, P.client)
local look = {} local f0 = E.frame
for i = 1, 20 do E.play(0.2) for _, s in Fleet.ships do local c = s.crew if c.mine then for k, f in c.figures do local key = c.places[k].job look[key] = look[key] or { n = 0, far = 0, every = 0, rest = 0 } local l = look[key] l.n += 1 l.far += f.far l.every += f.every l.rest += f.rest or 0 end print("MINE looms", c.looms, "wet", c.wet, "rough", c.watch.rough, "alarm", c.ready) end end end
for job, l in look do print(("HAND %-8s %5.0f studs, every %4.1f, rest %.2f"):format(job, l.far / l.n, l.every / l.n, l.rest / l.n)) end local n = E.frame - f0
local l = {} for k, c in cost do table.insert(l, k) end table.sort(l, function(a, b) return cost[a] > cost[b] end)
for _, k in l do print(("PART %-20s %7.3f ms  %6.1f asks  %5.1f calls a frame"):format(k, cost[k] / n * 1000, asks[k] / n, calls[k] / n)) end
print("sea asked in all", asked / n, "frames", n)
