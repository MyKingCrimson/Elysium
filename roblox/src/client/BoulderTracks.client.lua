--!strict
-- Purpose: what a boulder crab leaves behind, on this client: the stone that broke off it, its footprints to the sea; and it shakes off whoever stands on it when it wakes. Looks only, but for that push.
-- Dependencies: BoulderClips, BoulderSites, BoulderWay, BoulderDust, ObjectPool, QualityService, the tag BoulderHusk with the attributes BoulderMind sets (Who, Site, Lies, Broke, Left); the template ReplicatedStorage.Creatures.BoulderPrint.
-- Public: none. Every print follows from the road and the time, so a player who comes an hour later finds the same ones.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local BOOKS = require(ReplicatedStorage:WaitForChild("BoulderClips")) :: any
local WAY = require(ReplicatedStorage:WaitForChild("BoulderWay")) :: any
local DUST = require(ReplicatedStorage:WaitForChild("BoulderDust")) :: any
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local CFG = {
	Look = 0.5, -- seconds between two looks at what has to show
	Far = 1500, Mid = 240, Moves = 700, -- studs: nothing is done for one farther off; its lighter stone; its stone moves up to here
	Prints = { [0] = 16, 32, 64, 96 }, PrintFar = 260, -- per quality level; studs from the camera
	Wide = 11, Small = 4.2, High = 0.07, Dark = 0.62, -- studs a print is across (Small: of the young one), over the ground, and its colour against the ground's
	Shake = { Up = 26, Out = 34, Every = 0.6, Above = 8, Reach = 44, Small = 14 }, -- studs a second; from so many studs over its foot, and so near its middle
}

type Husk = { model: Model, who: string, site: string?, lies: CFrame, pose: { [string]: CFrame }, still: number, detail: string, near: number }
local husks: { [Instance]: Husk } = {}
local prints: { [string]: BasePart } = {}
local waited, shaken = 0, 0

local pool = POOL.new(function(): Instance
	local templates = ReplicatedStorage:FindFirstChild("Creatures")
	local template = templates and templates:FindFirstChild("BoulderPrint")
	local made: BasePart
	if template and template:IsA("BasePart") then made = template:Clone()
	else -- without its mesh a flat dark round
		local round = Instance.new("Part")
		round.Shape, round.Size = Enum.PartType.Cylinder, Vector3.new(0.1, 1, 1)
		made = round
	end
	made.Name, made.Anchored = "BoulderPrint", true
	made.CanCollide, made.CanTouch, made.CanQuery, made.CastShadow = false, false, false, false
	return made
end, CFG.Prints[3])

local function add(inst: Instance)
	if husks[inst] or not inst:IsA("Model") then return end
	local lies = inst:GetAttribute("Lies")
	if typeof(lies) ~= "CFrame" then return end
	husks[inst] = { model = inst, who = inst:GetAttribute("Who") :: string, site = inst:GetAttribute("Site") :: string?, lies = lies, pose = {}, still = -1, detail = "", near = math.huge }
end

local function drop(inst: Instance)
	husks[inst] = nil
end

-- One set of its stone shows; the bones go to where they are at this moment, and are left alone once they lie still.
local function stone(husk: Husk, now: number)
	local broke = husk.model:GetAttribute("Broke") :: number?
	local info = BOOKS.Info[husk.who]
	local frame = if broke then math.clamp((now - broke) * 60, 0, info.frames.Break) else 0
	if frame == 0 then return end
	local bones = 0
	for _, piece in husk.model:GetChildren() do bones += #piece:GetChildren() end
	local key = frame + bones * 1e6 -- a mesh that streamed in later is put right too
	if key == husk.still then return end
	husk.still = key
	BOOKS.of(husk.who).husk:sample("Break", frame, husk.pose)
	for _, piece in husk.model:GetChildren() do
		if not piece:IsA("BasePart") or piece.Transparency == 1 then continue end
		for _, bone in piece:GetDescendants() do
			local cf = if bone:IsA("Bone") then husk.pose[bone.Name] else nil
			if cf then (bone :: Bone).Transform = cf end
		end
	end
end

local function choose(husk: Husk, eye: Vector3)
	husk.near = (husk.lies.Position - eye).Magnitude
	local detail = if husk.near > CFG.Mid * (if husk.detail == "Mid" then 0.9 else 1) then "Mid" else "Near"
	local has: { [string]: boolean } = {}
	for _, piece in husk.model:GetChildren() do has[tostring(piece:GetAttribute("Detail"))] = true end
	if not has[detail] then detail = if detail == "Mid" then "Near" else "Mid" end
	if detail ~= husk.detail then husk.detail, husk.still = detail, -1 end
	for _, piece in husk.model:GetChildren() do
		if piece:IsA("BasePart") then piece.Transparency = if piece:GetAttribute("Detail") == detail then 0 else 1 end
	end
end

-- The prints near the camera, of every crab that has set out from here.
local function track(now: number, eye: Vector3)
	local most = CFG.Prints[QualityService.GetLevel()] or CFG.Prints[3]
	local wanted: { { key: string, at: Vector3, yaw: number, wide: number, far: number } } = {}
	for _, husk in husks do
		local left = husk.model:GetAttribute("Left") :: number?
		if not left or now < left then continue end
		local info, way = BOOKS.Info[husk.who], if husk.site then WAY.of(husk.site) else WAY.ahead(husk.who, husk.lies)
		local gone = math.min(way:gone(now - left), way.sea)
		local wide = if husk.who == "Young" then CFG.Small else CFG.Wide
		local step = math.max(info.stride, 8)
		-- the stretches of its road that come near the camera
		for s = 0, gone, step do
			local flat = (way:at(s).Position - eye) * Vector3.new(1, 0.5, 1)
			if flat.Magnitude > CFG.PrintFar + 90 then continue end
			for leg, off in info.feet do
				local turn = math.floor(off + s / info.stride)
				while true do -- every turn of this leg that begins in this stretch
					local mid = (turn + (1 + info.swing) / 2 - off) * info.stride
					if mid >= s + step then break end
					if mid >= s and (turn + info.swing - off) * info.stride <= gone then
						local at = way:foot(info, leg, turn)
						local far = (at - eye).Magnitude
						if far < CFG.PrintFar then table.insert(wanted, { key = husk.who .. leg .. turn, at = at, yaw = turn * 2.4 + #leg, wide = wide, far = far }) end
					end
					turn += 1
				end
			end
		end
	end
	table.sort(wanted, function(a, b) return a.far < b.far end)
	local keep: { [string]: boolean } = {}
	for i = 1, math.min(#wanted, most) do
		local one = wanted[i]
		keep[one.key] = true
		if not prints[one.key] then
			local y, colour = DUST.ground(one.at)
			local ahead, side = DUST.ground(one.at + Vector3.new(2, 0, 0)), DUST.ground(one.at + Vector3.new(0, 0, 2))
			if not (y and ahead and side) then continue end -- its ground has not streamed in
			local up = Vector3.new(0, side - y, 2):Cross(Vector3.new(2, ahead - y, 0)).Unit
			local made = pool:take() :: BasePart
			local across = one.wide / math.max(made.Size.Y, made.Size.Z)
			made.Size *= Vector3.new(1, across, across)
			made.CFrame = CFrame.fromMatrix(Vector3.new(one.at.X, y + CFG.High, one.at.Z), up, up:Cross(Vector3.zAxis).Unit) * CFrame.Angles(one.yaw, 0, 0)
			made.Color = (colour or Color3.new(0.35, 0.3, 0.24)):Lerp(Color3.new(), 1 - CFG.Dark)
			made.Parent = workspace
			prints[one.key] = made
		end
	end
	for key, made in prints do
		if not keep[key] then
			prints[key] = nil
			pool:give(made)
		end
	end
end

-- Whoever stands on it when it breaks out slides off its side.
local function shake(husk: Husk, now: number)
	local broke = husk.model:GetAttribute("Broke") :: number?
	local info = BOOKS.Info[husk.who]
	if not broke or now < broke + info.cracks - 0.3 or now > broke + info.frames.Break / 60 then return end
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then return end
	local off = root.Position - husk.lies.Position
	local flat = off * Vector3.new(1, 0, 1)
	local reach = if husk.who == "Young" then CFG.Shake.Small else CFG.Shake.Reach
	if off.Y < CFG.Shake.Above or off.Y > 140 or flat.Magnitude > reach or now - shaken < CFG.Shake.Every then return end
	shaken = now
	local out = if flat.Magnitude > 1 then flat.Unit else husk.lies.RightVector
	root.AssemblyLinearVelocity = out * CFG.Shake.Out + Vector3.new(0, CFG.Shake.Up, 0)
end

RunService.PreAnimation:Connect(function(dt: number)
	if next(husks) == nil and next(prints) == nil then return end
	local camera = workspace.CurrentCamera
	if not camera then return end
	local now = workspace:GetServerTimeNow()
	waited += dt
	if waited >= CFG.Look then
		waited = 0
		for _, husk in husks do choose(husk, camera.CFrame.Position) end
		track(now, camera.CFrame.Position)
	end
	for _, husk in husks do
		if husk.near > CFG.Far then continue end
		if husk.near < CFG.Moves or waited == 0 then stone(husk, now) end
		shake(husk, now)
	end
end)
CollectionService:GetInstanceAddedSignal("BoulderHusk"):Connect(add)
CollectionService:GetInstanceRemovedSignal("BoulderHusk"):Connect(drop)
for _, inst in CollectionService:GetTagged("BoulderHusk") do add(inst) end
