-- 17_check_winch.lua: reads only. Slides a person-sized box along the way from the gallery's mouth onto the cargo floor, and the cargo floor down its shaft; names whatever is in the way.
-- Edit mode, after 16 (the mines' gallery itself is not laid in Edit mode, the way starts at its mouth).
local hall = workspace.Below.Below_WinchHall
local O = Vector3.new(-12400, -3000, -2400)
local function at(x, y, z) return O + Vector3.new(x, z, -y) end
local out = {}
local WAY = { at(172 - 12, 500, 360), at(172, 500, 360), at(155.9897, 484.1911, 360), at(102.1767, 422.4627, 360), at(48.3637, 360.7342, 360), at(-5.4493, 299.0058, 360), at(-59.2623, 237.2774, 360), at(-113.0753, 175.5489, 360), at(-166.8883, 113.8205, 360), at(-236, 36.9858, 360), at(-236, 0, 360), at(-236, -50, 360), at(-236, -80, 360), at(-246, -88, 360) }
local params = RaycastParams.new()
params.RespectCanCollide = true
params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { hall.Bar } -- it lifts when the game runs
local bad, steps = 0, 0
for i = 1, #WAY - 1 do
	local a, b = WAY[i], WAY[i + 1]
	local n = math.ceil((b - a).Magnitude / 2)
	for k = 0, n - 1 do
		local p = a:Lerp(b, k / n)
		steps += 1
		local floor = workspace:Raycast(p + Vector3.yAxis * 2.5, -Vector3.yAxis * 6, params)
		if not floor or math.abs(floor.Position.Y - p.Y) > 1 then
			bad += 1
			table.insert(out, ("floor at %s: %s"):format(tostring(p - O), if floor then tostring(floor.Position.Y - p.Y) .. " " .. floor.Instance:GetFullName() else "none"))
		end
		local over = OverlapParams.new()
		over.RespectCanCollide = true
		for _, hit in workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.yAxis * 3.8), Vector3.new(2.4, 5, 2.4), over) do
			if hit == hall.Bar then continue end
			local probe = Instance.new("Part")
			probe.Size, probe.CFrame, probe.Anchored, probe.Parent = Vector3.new(2.4, 5, 2.4), CFrame.new(p + Vector3.yAxis * 3.8), true, workspace
			if table.find(workspace:GetPartsInPart(probe, over), hit) then bad += 1 table.insert(out, ("in the way at %s: %s"):format(tostring(p - O), hit:GetFullName())) end
			probe.Parent = nil
		end
	end
end
local probe = Instance.new("Part") -- the floor with its rails and a person on it, every 6 studs of the shaft
probe.Size, probe.Anchored = Vector3.new(38, 9, 28), true
local over = OverlapParams.new()
over.RespectCanCollide, over.FilterType, over.FilterDescendantsInstances = true, Enum.RaycastFilterType.Exclude, { hall }
for z = 22.2, 360, 6 do
	probe.CFrame = CFrame.new(at(-246, -88, z + 4.6))
	probe.Parent = workspace
	for _, hit in workspace:GetPartsInPart(probe, over) do bad += 1 table.insert(out, ("in the shaft at height %d: %s"):format(z, hit:GetFullName())) end
end
probe.Parent = nil
return ("%d steps, %d troubles\n%s"):format(steps, bad, table.concat(out, "\n", 1, math.min(#out, 40)))
