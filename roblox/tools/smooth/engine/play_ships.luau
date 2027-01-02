-- A ship with a full crew for half a minute, hit, without her mast, and a foe beside her. Argument "late": figures arrive piece by piece, as they do on a player's machine.
local mode = ...
local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, need = w:GetService("ReplicatedStorage"), P.need
P.start()
local t = 1.8e9
local at
E.run(function()
	local S = nil
	local src = w:GetService("ServerScriptService").ShipService
	for _, name in { "Sea", "SeaSurface", "SeaField", "SeaState" } do local m = RS:FindFirstChild(name, true) if m and m.ClassName == "ModuleScript" then local ok, v = pcall(E.require, m) if ok and type(v) == "table" and v.depth then S = v break end end end
	if not S then print("no sea module") return end
	for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, t + E.now) > 60 and S.depth(x - 600, z, t + E.now) > 60 and S.depth(x, z - 600, t + E.now) > 60 then at = { x, z } end end end
end, server)
print("sea at", at and at[1], at and at[2])
if at then P.go(E.lib.Vector3.new(at[1], 5, at[2])) end
local admin = RS.AdminRemote
local kinds = (ask(admin, "Ship", "list") or {})
local hulls = need(RS.Ships.ShipConfig).HullOrder
for i, id in hulls do if mode == "late" and i < #hulls - 1 then continue end if mode == "late" and i == #hulls - 1 then print("arriving late:", E.late(6, "ShipSailors")) end
	local r = ask(admin, "Ship", "sail", { id = id })
	print(id, r and r.ok, r and r.msg)
	for _, op in { "ship", "fill" } do local q = ask(admin, "Company", op, { id = id }) if i == #hulls or not (q and q.ok) then print(op, q and q.msg) end end
	E.play(if i == #hulls then 20 else 6)
	if i == #hulls then
		for _, op in { "hit", "mast", "alongside" } do local q = ask(admin, "Ship", op, {}) print(op, q and q.msg) E.play(6) end
		print("foe", (ask(admin, "Ship", "spawn", { id = hulls[1], foe = true }) or {}).msg) E.play(15)
	end
	print("clear", (ask(admin, "Ship", "clear") or {}).msg)
	E.play(1)
end
E.report()
for _, n in { "Ships%.", "ShipService", "ShipSailors", "ShipClient", "Rig" } do E.unused(n) end
