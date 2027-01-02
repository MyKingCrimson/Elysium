--!strict
-- ClearView: plants that stand between the view and the player turn see-through, so the player is never lost behind them.
-- Dependencies: workspace.ElysiumMap (parts named Trunk, Leaves, Leaves1; Bush, Fern, Birch in folders named Plants).
-- API: step(dt, char, root) by ParkourClient after the camera is placed; mark(part) for code that already knows what is in the way (TravelCam).
local CFG = {
	Fade = 0.78, In = 12, Out = 4, Hold = 0.25, -- how see-through, how quickly it goes and comes back (per second), and the seconds it stays after the way is free
	Every = 0.1, -- seconds between two looks
	Most = 24, -- plants faded at once
	Pierce = 4, -- plants one ray looks through
	Points = { 1.6, 0, -1.8 }, -- heights on the body that must be seen, from its middle
	Fill = 0.85, -- a bush counts as filling this share of its box
	Cell = 48,
	Near = 9, -- a trunk this near behind the player goes first: before it stops the default camera
}
local PLANT = { Trunk = true, Leaves = true, Leaves1 = true }
local SMALL = { Bush = true, Fern = true, Birch = true } -- these can't be hit by a ray

local faded: { [BasePart]: { seen: number, fade: number } } = {}
local count = 0
local cells: { [string]: { [BasePart]: boolean } } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local near = OverlapParams.new()
near.FilterType = Enum.RaycastFilterType.Exclude

local ClearView = {}
function ClearView.mark(part: BasePart)
	local f = faded[part]
	if f then
		f.seen = os.clock()
	elseif count < CFG.Most then
		count += 1
		faded[part] = { seen = os.clock(), fade = 0 }
	end
end

local function key(x: number, z: number): string
	return math.floor(x / CFG.Cell) .. "," .. math.floor(z / CFG.Cell)
end
local function plants(folder: Instance)
	local function add(part: Instance)
		if not (part:IsA("BasePart") and SMALL[part.Name]) then return end
		local k = key(part.Position.X, part.Position.Z)
		cells[k] = cells[k] or {}
		cells[k][part] = true
	end
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(function(part)
		if not part:IsA("BasePart") then return end
		local cell = cells[key(part.Position.X, part.Position.Z)]
		if cell then cell[part] = nil end
		if faded[part] then -- streamed out: nothing left to give back
			part.LocalTransparencyModifier = 0
			faded[part] = nil
			count -= 1
		end
	end)
	for _, part in folder:GetChildren() do add(part) end
end
local function wood(folder: Instance)
	local function look(child: Instance)
		if child.Name == "Plants" and child:IsA("Folder") then plants(child) end
	end
	folder.ChildAdded:Connect(look)
	for _, child in folder:GetChildren() do look(child) end
end

local function look(eye: Vector3, char: Model, root: BasePart)
	for _, y in CFG.Points do
		params.FilterDescendantsInstances = { char }
		local target = root.Position + Vector3.yAxis * y
		for _ = 1, CFG.Pierce do
			local hit = workspace:Raycast(eye, target - eye, params)
			if not hit then break end
			local part = hit.Instance :: BasePart
			if PLANT[part.Name] and part.Anchored then
				ClearView.mark(part)
			elseif part.Transparency < 0.5 then
				break -- a wall: that is the camera's business
			end
			params:AddToFilter(part)
		end
	end
	near.FilterDescendantsInstances = { char }
	local back = ((eye - root.Position) * Vector3.new(1, 0, 1))
	if back.Magnitude > 1 then
		back = back.Unit
		for _, part in workspace:GetPartBoundsInRadius(root.Position + back * 4, CFG.Near, near) do
			if part.Name == "Trunk" and part.CanCollide and part.Anchored then
				local to = (part.Position - root.Position) * Vector3.new(1, 0, 1)
				local along = to:Dot(back)
				if along > 0 and (to - back * along).Magnitude < CFG.Near / 2 then ClearView.mark(part) end
			end
		end
	end
	-- bushes: an egg as big as the bush, and the line from the view to the body
	local x0, x1 = math.min(eye.X, root.Position.X) - 10, math.max(eye.X, root.Position.X) + 10
	local z0, z1 = math.min(eye.Z, root.Position.Z) - 10, math.max(eye.Z, root.Position.Z) + 10
	for cx = math.floor(x0 / CFG.Cell), math.floor(x1 / CFG.Cell) do
		for cz = math.floor(z0 / CFG.Cell), math.floor(z1 / CFG.Cell) do
			for part in cells[cx .. "," .. cz] or {} do
				local size = part.Size / 2 * CFG.Fill + Vector3.one * 0.5
				local a, b = part.CFrame:PointToObjectSpace(eye) / size, part.CFrame:PointToObjectSpace(root.Position) / size
				local way = b - a
				local t = math.clamp(-a:Dot(way) / math.max(way:Dot(way), 1e-6), 0, 1)
				if (a + way * t).Magnitude < 1 then ClearView.mark(part) end
			end
		end
	end
end

local nextLook, started = 0, false
function ClearView.step(dt: number, char: Model, root: BasePart)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local now = os.clock()
	if not started then
		local function map(m: Instance)
			m.ChildAdded:Connect(wood)
			for _, child in m:GetChildren() do wood(child) end
		end
		local m = workspace:FindFirstChild("ElysiumMap")
		if m then
			started = true
			map(m)
		end
	end
	if now >= nextLook then
		nextLook = now + CFG.Every
		if cam.CameraType == Enum.CameraType.Custom then look(cam.CFrame.Position, char, root) end
	end
	for part, f in faded do
		local goal = if now - f.seen < CFG.Hold and part.Parent then CFG.Fade else 0
		f.fade += (goal - f.fade) * (1 - math.exp(-math.min(dt, 0.1) * (if goal > 0 then CFG.In else CFG.Out)))
		if goal == 0 and f.fade < 0.02 then
			part.LocalTransparencyModifier = 0
			faded[part] = nil
			count -= 1
		else
			part.LocalTransparencyModifier = f.fade
		end
	end
end

return ClearView
