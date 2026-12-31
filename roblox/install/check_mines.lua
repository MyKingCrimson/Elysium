-- Elysium mines, step 4: walks every way of every mine with a ray and names holes and narrow spots. Run in Studio (Edit mode) after arrange_mines.lua.
-- It sets each mine up high above the map for a moment and takes it away again. Nothing is changed.
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local models = SS:FindFirstChild("MineModels")
if not models then
	warn("[mines] no MineModels, run arrange_mines.lua first")
	return
end
for _, source in ipairs(models:GetChildren()) do
	local data = require(RS.Mines.Data:FindFirstChild(source.Name))
	local model = source:Clone()
	local at = CFrame.new(0, 6000, 0)
	model.WorldPivot = CFrame.identity
	model:PivotTo(at)
	model.Parent = workspace
	task.wait(0.2) -- the collision shapes have to be there
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { model }
	local holes, low, n = {}, {}, 0
	for _, q in ipairs(data.path or data.way) do
		n += 1
		local p = (at * CFrame.new(q[1], q[2] + 3.5, q[3])).Position
		local name = ("%d,%d,%d"):format(q[1], q[2], q[3])
		if not workspace:Raycast(p, Vector3.new(0, -7, 0), params) then table.insert(holes, name) end
		local up = workspace:Raycast(p, Vector3.new(0, 3, 0), params)
		if up then table.insert(low, name) end
	end
	print(("[mines] %s: %d spots, no ground at %d (%s), low at %d (%s)"):format(source.Name, n, #holes, table.concat(holes, "  "), #low, table.concat(low, "  ")))
	model:Destroy()
end
