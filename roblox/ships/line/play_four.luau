-- Four ships close together (two Ironsides, Bulwark, Deepmaw): what each part of a frame costs a client, and how many parts move. Interpreted stand-in: compare before with after, never with a real frame.
local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local level = tonumber((...) or "") 
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 and S.depth(x, z - 900, 1.8e9) > 60 and S.depth(x + 600, z + 600, 1.8e9) > 60 then at = { x, z } end end end end, server)
P.go(V3.new(at[1], 5, at[2]))
local function tool(...) local r = ask(RS.AdminRemote, ...) print("F2", select(3, ...) and select(3, ...).id, r and r.ok, r and r.msg) end
tool("Ship", "sail", { id = "Ironside" }) E.play(1)
for _, id in { "Bulwark", "Deepmaw", "WhiteOak" } do tool("Ship", "spawn", { id = id }) E.play(1) end
E.play(10)
local frames = {} local cost, calls, moved, ships = {}, {}, {}, nil
E.run(function()
	local function wrap(t, name, label) local f = t[name] t[name] = function(...) local a = os.clock() local r = table.pack(f(...)) local c = os.clock() - a if label == "spray" then table.insert(frames, {}) end local f = frames[#frames] if f then f[label] = (f[label] or 0) + c end cost[label] = (cost[label] or 0) + c calls[label] = (calls[label] or 0) + 1 return table.unpack(r, 1, r.n) end end
	local M = RS.Ships
	local V, C, Sp, Pr, Po, F, H, St = E.require(M.ShipView), E.require(M.ShipCrew), E.require(M.ShipSpray), E.require(M.ShipPredict), E.require(M.SailorPose), E.require(M.ShipFire), E.require(M.ShipHands), E.require(M.ShipStation)
	if level then V.setQuality(level) C.setQuality(level) Sp.setQuality(level) end
	wrap(V, "pose", "view.pose") wrap(C, "pose", "crew.pose") wrap(Sp, "frame", "spray") wrap(Pr, "frame", "predict") wrap(Po, "joints", " (joints)") wrap(F, "show", "fire.show") wrap(H, "frame", "hands") wrap(St, "frame", "station") wrap(V, "clear", "view.clear")
end, P.client)
local parts = 0
E.run(function() local W = E.lib.Workspace or w:GetService("Workspace") end, P.client)
local N = 150
E.writes.parts, E.writes.joints, E.writes.by = 0, 0, {} E.frame0 = E.frame E.play(N / 60)
local shown = E.frame - E.frame0 do local l = {} for k, v in E.writes.by do table.insert(l, { k, v / shown }) end table.sort(l, function(a, b) return a[2] > b[2] end) for i = 1, math.min(#l, 22) do print(("BY %7.1f %s"):format(l[i][2], l[i][1])) end end E.writes.by = nil print(("WRITES a frame: places of parts %.1f, joints %.1f, together %.1f"):format(E.writes.parts / shown, E.writes.joints / shown, (E.writes.parts + E.writes.joints) / shown))
if not calls["spray"] then E.report() end
local n = calls["spray"] or 1
do local l = {} for i = 1, #frames - 1 do local a = 0 for _, k in { "crew.pose" } do a += frames[i][k] or 0 end table.insert(l, a * 1000) end table.sort(l) local a = 0 for i = 1, #l * 0.9 // 1 do a += l[i] end print(("CREW mean of the quieter nine tenths %.2f, slowest tenth from %.2f"):format(a / (#l * 0.9 // 1), l[#l * 0.9 // 1])) end
for k in cost do local l = {} for i = 1, #frames - 1 do table.insert(l, frames[i][k] or 0) end table.sort(l) print(("MEDIAN %-12s %.3f"):format(k, l[#l // 2] * 1000)) end
for k, v in cost do print(("COST %-12s %7.3f ms a frame, %.1f calls"):format(k, v / n * 1000, calls[k] / n)) end
local Client E.run(function() Client = E.require(RS.Ships.ShipClient) end, P.client)
local eye = w:GetService("Workspace").CurrentCamera.CFrame.Position
for id = 1, 400 do local s = Client.byId(id) if s then local p = s.predict.pose local c = s.crew local sh, tr = 0, 0 local limbs = 0 for _, f in c.figures do for _, q in f.parts do limbs += 1 if q.CastShadow then sh += 1 end end if f.trim.Parent then tr += #f.trims end end print("SHIP", s.hull, math.floor(math.sqrt((p.x - eye.X) ^ 2 + (p.z - eye.Z) ^ 2)), "hands", c.hands, "limbs", limbs, "trims shown", tr, "with shadow", sh, "hull parts", #s.view.parts) end end
E.report()
if level == nil then for id = 1, 400 do local s = Client.byId(id) if s and s.hull == "Deepmaw" then for _, i in { 1, 2, 3 } do local f = s.crew.figures[i] local t = {} for n, p in f.parts do t[n] = ("%s %.1f %.1f %.1f%s"):format(p.Name, p.Size.X, p.Size.Y, p.Size.Z, if p.CastShadow then "*" else "") end print("FIG", s.crew.places[i].who, f.plain, table.concat(t, " | ")) end break end end end
