-- A mast that is cut loose and never mended: where does it end up, and is it still there when she is made whole? And does a strike's ray still find the deck?
local P = require("./player")
local E, w, ask = P.E, P.E.world, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 then at = { x, z } end end end end, P.client)
P.go(V3.new(at[1], 5, at[2]))
local function tool(...) local r = ask(RS.AdminRemote, ...) print("F2", r and r.ok, r and r.msg) end
tool("Ship", "sail", { id = "Ironside" }) E.play(4)
local C E.run(function() C = E.require(RS.Ships.ShipClient) end, P.client)
local v = C.ship().view
local function low() local y = math.huge for _, s in v.spars do y = math.min(y, s.part.Position.Y) end return y end
local function anch() local a, n = 0, 0 for _, p in v.parts do n += 1 if p.Anchored then a += 1 end end return a .. " of " .. n .. " pieces anchored themselves" end
print("PIECES", anch())
E.run(function() -- the ray of StrikeFX, word for word in its rule
	local W, r = w:GetService("Workspace"), P.root()
	local q = E.lib.RaycastParams.new() q.FilterType = E.lib.Enum.RaycastFilterType.Exclude q.RespectCanCollide = true q.FilterDescendantsInstances = { E.player.Character }
	local hit = W:Raycast(r.Position, V3.new(0, -8, 0), q)
	print("RAY", hit and hit.Instance.Name, hit and hit.Instance.Anchored, hit and hit.Instance.AssemblyRootPart and hit.Instance.AssemblyRootPart.Anchored)
end, P.client)
tool("Ship", "mast") E.play(6) print("DOWN", low())
E.run(function() v:cutLoose(w:GetService("Workspace"):GetServerTimeNow()) end, P.client)
for _, s in { 5, 15, 20 } do E.play(s) print("CUT, +" .. s, low(), v.mast and v.mast.gone) end
tool("Ship", "mend") E.play(3) print("MENDED", low())
E.report()
