-- Swaps forest clumps (tag ForestClump) for their simple far versions (ReplicatedStorage.ForestFar) with distance.
-- Both versions are shown for a short cross-fade, and the two distances overlap, so a tree never flickers at the edge.
-- Landmarks (ReplicatedStorage.ForestLandmarks, the elder oaks) show their far version even where the map is not streamed in.
-- If many cross-fades at once cost frames, set fade = 0: trees then switch at once, each at its own distance (jitter).
-- A clump that streams out keeps its far version standing. Everything here is local to this player.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local CONFIG = { toFar = 420, toNear = 370, fade = 0.7, jitter = 40, perFrame = 250 }

local folder = game:GetService("ReplicatedStorage"):WaitForChild("ForestFar")
local holder = Instance.new("Folder")
holder.Name = "ForestFarLocal"
holder.Parent = workspace

local list, index, fading = {}, {}, {}
local byModel = {} -- [model] = its entry, so a clump that streams out is found without searching all 11,000

local function apply(e)
	-- the near version fades in fully before the far one leaves, so the crown is never see-through
	local near = 1 - math.clamp(e.f * 2 - 1, 0, 1)
	local far = math.clamp(e.f * 2, 0, 1)
	if e.model then
		for _, p in ipairs(if e.deep then e.model:GetDescendants() else e.model:GetChildren()) do
			if p:IsA("BasePart") then p.LocalTransparencyModifier = 1 - near end
		end
	end
	if e.far then
		e.far.LocalTransparencyModifier = 1 - far
		if e.f <= 0 then e.far.Parent = nil elseif e.far.Parent == nil then e.far.Parent = holder end
	end
end

local function entry(name, pivot, scale, farAt)
	local key = string.format("%s/%d/%d", name, math.round(pivot.X), math.round(pivot.Z))
	if index[key] then return index[key] end
	local tpl = folder:FindFirstChild(name)
	if not tpl then return nil end
	local far = tpl:Clone()
	far.Size = tpl.Size * scale
	far.CFrame = pivot * CFrame.new(tpl.Position * scale)
	local toFar = (farAt or CONFIG.toFar) - (math.round(pivot.X) * 7 + math.round(pivot.Z) * 13) % (CONFIG.jitter + 1)
	local e = { far = far, at = pivot.Position, f = 1, goal = 1, toFar = toFar, toNear = toFar - (CONFIG.toFar - CONFIG.toNear) }
	index[key] = e
	list[#list + 1] = e
	return e
end

local function add(m)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) then return end
	local pivot = m:GetPivot()
	local name = m:GetAttribute("FarName") or m.Name
	local known = #list
	local e = entry(name, pivot, m:GetScale(), m:GetAttribute("FarAt"))
	if not e then return end
	if e.model then byModel[e.model] = nil end
	e.model = m
	byModel[m] = e
	e.deep = m:GetAttribute("FarName") ~= nil -- a landmark hides its chest too, or it hangs in the air far away
	local cam = workspace.CurrentCamera
	if #list > known and cam and (cam.CFrame.Position - e.at).Magnitude < e.toFar then e.f, e.goal = 0, 0 end
	m.ChildAdded:Connect(function() task.defer(function() if e.model == m then apply(e) end end) end) -- parts can stream in after their model
	apply(e)
end

local function landmark(v)
	local e = entry(v:GetAttribute("FarName"), v.Value, 1, v:GetAttribute("FarAt"))
	if e then apply(e) end
end
local marks = game:GetService("ReplicatedStorage"):FindFirstChild("ForestLandmarks")
if marks then for _, v in ipairs(marks:GetChildren()) do landmark(v) end end

CollectionService:GetInstanceAddedSignal("ForestClump"):Connect(function(m) task.defer(add, m) end)
CollectionService:GetInstanceRemovedSignal("ForestClump"):Connect(function(m)
	local e = byModel[m]
	if not e then return end
	byModel[m] = nil
	e.model = nil e.f, e.goal = 1, 1 fading[e] = nil apply(e)
end)
for _, m in ipairs(CollectionService:GetTagged("ForestClump")) do add(m) end

local cursor = 0
RunService.Heartbeat:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam or #list == 0 then return end
	local eye = cam.CFrame.Position
	for _ = 1, math.min(CONFIG.perFrame, #list) do
		cursor = cursor % #list + 1
		local e = list[cursor]
		if e.model then
			local d = (e.at - eye).Magnitude
			local goal = d > e.toFar and 1 or d < e.toNear and 0 or e.goal
			if goal ~= e.goal then e.goal = goal fading[e] = true end
		end
	end
	for e in pairs(fading) do
		local step = CONFIG.fade > 0 and dt / CONFIG.fade or 1
		e.f = e.goal > e.f and math.min(e.goal, e.f + step) or math.max(e.goal, e.f - step)
		apply(e)
		if e.f == e.goal then fading[e] = nil end
	end
end)
