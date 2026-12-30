--!strict
-- Purpose: a likeness of somebody else (or a thing), shown in the copy of a way we have just changed to, for the fraction of a second
--   until their own move reaches this machine. The real body is never touched: Studio showed (Dec 30) that a machine which writes the
--   place of a body it does not own stops hearing where that body goes, for as long as it writes and 0.2 s longer.
-- Dependencies: none.
-- Public: make(sources) -> standIn; standIn:show(offset): stands where offset * the real parts are, with their pose; :hide(); :destroy().

local CollectionService = game:GetService("CollectionService")

local PassageStandIn = {}
PassageStandIn.__index = PassageStandIn

export type StandIn = typeof(setmetatable({} :: { models: { Instance }, real: { BasePart }, like: { BasePart }, at: { CFrame }, up: boolean }, PassageStandIn))

local folder: Folder?
local function home(): Folder
	local now = folder
	if not now or not now.Parent then
		now = Instance.new("Folder")
		now.Name = "PassageStandIns"
		now.Parent = workspace
		folder = now
	end
	return now :: Folder
end

-- everything that acts by itself goes: what is left only shows
local function still(d: Instance): boolean
	return not (d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Constraint") or d:IsA("NoCollisionConstraint") or d:IsA("JointInstance")
		or d:IsA("WeldConstraint") or d:IsA("Animator") or d:IsA("ProximityPrompt") or d:IsA("Trail"))
end

local function pair(real: Instance, like: Instance, a: { BasePart }, b: { BasePart })
	if real:IsA("BasePart") and like:IsA("BasePart") then
		like.Anchored, like.CanCollide, like.CanTouch, like.CanQuery = true, false, false, false
		table.insert(a, real)
		table.insert(b, like)
	elseif like:IsA("Humanoid") then -- stays for the clothes it draws
		like.EvaluateStateMachine, like.BreakJointsOnDeath, like.RequiresNeck = false, false, false
		like.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	for _, tag in CollectionService:GetTags(like) do
		CollectionService:RemoveTag(like, tag)
	end
	-- a copy keeps the order of the children and leaves out those that may not be copied
	local theirs = like:GetChildren()
	local n = 0
	for _, child in real:GetChildren() do
		if child.Archivable then
			n += 1
			local twin = theirs[n]
			if not twin or twin.ClassName ~= child.ClassName then
				break
			elseif still(twin) then
				pair(child, twin, a, b)
			else
				twin:Destroy()
			end
		end
	end
end

function PassageStandIn.make(sources: { Instance }): StandIn
	local self = setmetatable({ models = {}, real = {}, like = {}, at = {}, up = false }, PassageStandIn)
	for _, source in sources do
		local may = source.Archivable
		source.Archivable = true
		local model = source:Clone()
		source.Archivable = may
		if model then
			model.Name = "StandIn"
			pair(source, model, self.real, self.like)
			table.insert(self.models, model)
		end
	end
	return self
end

function PassageStandIn.show(self: StandIn, offset: CFrame)
	for i, part in self.real do
		self.at[i] = offset * part.CFrame
	end
	workspace:BulkMoveTo(self.like, self.at, Enum.BulkMoveMode.FireCFrameChanged)
	if not self.up then
		self.up = true
		for _, model in self.models do
			model.Parent = home()
		end
	end
end

function PassageStandIn.hide(self: StandIn)
	if self.up then
		self.up = false
		for _, model in self.models do
			model.Parent = nil
		end
	end
end

function PassageStandIn.destroy(self: StandIn)
	for _, model in self.models do
		model:Destroy()
	end
	table.clear(self.models)
	table.clear(self.real)
	table.clear(self.like)
end

return PassageStandIn
