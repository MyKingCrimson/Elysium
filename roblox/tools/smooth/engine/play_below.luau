-- The ceiling of the underground sea: seen from the stair, the beach, under the first field, far out; its mist, its lights, hiding and coming back.
local P = require("./player")
local E, w = P.E, P.E.world
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
local CF = require("./datatypes").CFrame
local shelf = RS:FindFirstChild("BelowVaultMeshes") or E.raw("Folder", "BelowVaultMeshes") shelf.Parent = RS
E.edit = true
for _, m in require("./shapes") do local p = E.raw("MeshPart", m[1]) p.Size = V3.new(m[6], m[7], m[8]) p:SetAttribute("Full", p.Size) p:SetAttribute("Offset", V3.new(m[3], m[4], m[5])) p:SetAttribute("Turn", CF.identity) p.Parent = shelf end
E.edit = false
P.start()
local Roof E.run(function() Roof = E.require(RS.BelowRoof) end, P.client)
local cam = w:GetService("Workspace").CurrentCamera
local function see(tag)
	local f = w:GetService("Workspace"):FindFirstChild("BelowRoof")
	if not f then print(tag, "no roof") return end
	local n, on, bad, far, wide = 0, 0, 0, 0, 0
	for _, b in f:GetDescendants() do if b.Name == "RoofVeil" then n += 1 if b.Enabled then on += 1 end
		local a = b.Attachment0.WorldPosition if a.X ~= a.X or b.Width0 ~= b.Width0 then bad += 1 end far = math.max(far, (a - cam.CFrame.Position).Magnitude) wide = math.max(wide, b.Width0) end end
	local l, near E.run(function() l, near = #Roof.lights(), Roof.near() end, P.client)
	print(("%s: veil %d, on %d, bad %d, farthest %.0f, widest %.0f; lights %d near %.2f things %d"):format(tag, n, on, bad, far, wide, l, near, #f:GetDescendants()))
end
local function at(p, tag)
	E.run(function()
		for i = 1, 40 do cam.CFrame = CF.new(p + V3.new(0, 0, i * 0.3)) cam.Focus = cam.CFrame * CF.new(0, 0, -10) if i % 10 == 1 then Roof.show(p) end Roof.frame() end
	end, P.client) see(tag) E.play(0.2)
end

local function walk(tag)
	local f = w:GetService("Workspace").BelowRoof
	local last, jump, line = nil, 0, {}
	for z = 6200, 8000, 20 do
		E.run(function() local p = V3.new(-5598, -2990, z) cam.CFrame = CF.new(p) cam.Focus = cam.CFrame * CF.new(0, 0, -10) Roof.show(p) Roof.frame() end, P.client)
		local b = f:FindFirstChild("RoofVeil", true)
		local seen = if b and b.Enabled then 1 - b.Transparency.Keypoints[1].Value else 0
		if last then jump = math.max(jump, math.abs(seen - last)) end
		last = seen if z % 200 == 0 then table.insert(line, ("%d:%.2f"):format(10024 - z, seen)) end
	end
	print(tag, ("largest step in 20 studs %.2f"):format(jump), table.concat(line, " "))
end
local stair, first = V3.new(-6025, -2975, 4000), V3.new(-5598, -2990, 10024)
at(stair, "stair") at(V3.new(-5960, -2990, 4300), "beach") at(V3.new(-5700, -2990, 6500), "half way") at(V3.new(-5620, -2990, 8600), "under the rim")
at(first, "under the field") at(V3.new(-5700, -2990, 6500), "back out") at(V3.new(9000, -2990, -9000), "far off") at(stair, "stair again")
E.run(function() Roof.hide() end, P.client) see("hidden") at(stair, "after hiding")
E.player:SetAttribute("Quality", 3) for q = 3, 3 do E.player:SetAttribute("Quality", q) at(V3.new(-5960, -2990, 4300 + q), "quality " .. q) end
E.run(function() Roof.hide() end, P.client)
at(stair, "stair") walk("veil by distance") E.report() E.unused("BelowRoof") E.unused("BelowVault") E.unused("SeaVault") E.unused("SeaMirror")
