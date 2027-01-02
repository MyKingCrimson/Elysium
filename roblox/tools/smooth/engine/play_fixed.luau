-- Do the rays that look for the fixed world (StrikeFX, Grapple) still take a ship's deck for fixed?
local P = require("./player")
local E, w, ask = P.E, P.E.world, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
P.go(V3.new(-24000, 5, 0)) 
local r = ask(RS.AdminRemote, "Ship", "spawn", { id = "Ironside" }) print("F2", r and r.ok, r and r.msg) E.play(4)
local floors, now, wanted = 0, 0, 0
for _, p in w:GetService("Workspace").ClientShips:GetDescendants() do if p:IsA("BasePart") and p.Name == "WalkFloor" then
	floors += 1 if p.Anchored then now += 1 end local root = p.AssemblyRootPart if p.Anchored or root and root.Anchored then wanted += 1 end
end end
print(("FLOORS %d: %d pass as fixed by the rule of today, %d when the root is asked"):format(floors, now, wanted))
E.report()
