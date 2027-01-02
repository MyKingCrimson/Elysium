-- Elysium mines: which part of the view in Amethyst's hall costs the frames (1 January 2027). Studio, in Play, CLIENT side, about 70 seconds. Changes nothing for good.
-- First on the server: put the character at the spot (feet at -5428, 205, 4901) and wait 15 seconds, or the loading is measured.
-- Each line: what was switched off, frames per second, slowest twentieth of the frames in ms.
local Run, Lighting = game:GetService("RunService"), game:GetService("Lighting")
local EYE, SECONDS, SETTLE = CFrame.new(-5428, 211, 4901), 5, 2 -- an unturned camera looks along -Z
local cam, sea = workspace.CurrentCamera, workspace:FindFirstChild("ClientSea")
local kind, shadows, unseen = cam.CameraType, Lighting.GlobalShadows, sea and sea:GetAttribute("Unseen")
local hold = Run.RenderStepped:Connect(function() cam.CameraType = Enum.CameraType.Scriptable cam.CFrame = EYE end)

local mine = workspace.Mines:FindFirstChild("AmethystCave")
local land, lamps = {}, {}
local near = OverlapParams.new()
near.FilterType, near.FilterDescendantsInstances, near.MaxParts = Enum.RaycastFilterType.Exclude, { workspace.Mines, workspace.Terrain, sea or workspace.Terrain }, 20000
for _, p in ipairs(workspace:GetPartBoundsInBox(EYE * CFrame.new(0, 0, -900), Vector3.new(2400, 1400, 1800), near)) do
	if p.LocalTransparencyModifier == 0 then table.insert(land, p) end
end
for _, d in ipairs(mine and mine:GetDescendants() or {}) do if d:IsA("Light") and d.Enabled then table.insert(lamps, d) end end

local said = {}
local function measure(what: string)
	task.wait(SETTLE)
	local all, t = {}, 0
	while t < SECONDS do
		local dt = Run.RenderStepped:Wait()
		t += dt
		table.insert(all, dt)
	end
	table.sort(all)
	table.insert(said, ("%-34s %5.1f fps   %5.1f ms"):format(what, #all / t, all[math.ceil(#all * 0.95)] * 1000))
end
local ok, why = pcall(function()
	if sea then sea:SetAttribute("Unseen", nil) end
	measure("as it was before the repair")
	if sea then sea:SetAttribute("Unseen", true) end
	measure("sea at rest (the repair)")
	Lighting.GlobalShadows = false
	measure("... and no sun shadows")
	Lighting.GlobalShadows = shadows
	for _, p in ipairs(land) do p.LocalTransparencyModifier = 1 end
	measure(("... and no land outside (%d)"):format(#land))
	for _, p in ipairs(land) do p.LocalTransparencyModifier = 0 end
	for _, l in ipairs(lamps) do l.Enabled = false end
	measure(("... and no lamps in the mine (%d)"):format(#lamps))
end)
for _, p in ipairs(land) do p.LocalTransparencyModifier = 0 end
for _, l in ipairs(lamps) do l.Enabled = true end
Lighting.GlobalShadows = shadows
if sea then sea:SetAttribute("Unseen", unseen) end
hold:Disconnect()
cam.CameraType = kind
return (ok and "" or "STOPPED: " .. tostring(why) .. "\n") .. table.concat(said, "\n")
