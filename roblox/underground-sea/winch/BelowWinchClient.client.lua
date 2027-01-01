--!strict
-- Purpose: draws the winch hall's ride: the floor, the drum, the counterweight. Whoever stands on the floor keeps their place on it, on every screen.
-- Dependencies: ReplicatedStorage.BelowWinch, models tagged CONFIG.Tag. Public: nothing.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local W = require(game:GetService("ReplicatedStorage"):WaitForChild("BelowWinch")) :: any
local C = W.CONFIG
local me = Players.LocalPlayer

local function person(p: Player): (BasePart?, Humanoid?)
	local char = p.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	return if human and human.Health > 0 then human.RootPart else nil, human
end

local function watch(moves: Model): () -> ()
	local hall = moves.Parent :: Instance
	local stand: Vector3? = nil -- where this player stands on the floor
	local before: number? = nil
	local turn: RBXScriptConnection
	turn = RunService.PreSimulation:Connect(function(dt)
		local root = moves.PrimaryPart
		local camera = workspace.CurrentCamera
		if not root or not camera then return end
		local now = workspace:GetServerTimeNow()
		local high = W.height(moves, now)
		if high == before then stand = nil return end
		if ((camera.CFrame.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude > C.See then return end
		before = high
		local moving = W.moving(moves, now)
		local top = C.Sea + high
		local old = root.CFrame
		root.CFrame = old.Rotation + Vector3.new(old.X, top - root.Size.Y / 2, old.Z)
		local drum, weight = hall:FindFirstChild("Drum") :: Model?, hall:FindFirstChild("Weight") :: Model?
		if drum and drum.PrimaryPart then drum:PivotTo((drum:GetAttribute("Home") :: CFrame) * CFrame.Angles(high / C.Drum, 0, 0)) end
		if weight and weight.PrimaryPart then
			local at = weight:GetPivot()
			weight:PivotTo(at.Rotation + Vector3.new(at.X, C.Sea + C.Weight - high, at.Z))
		end
		for _, p in Players:GetPlayers() do
			local body, human = person(p)
			if not body or not human then
				if p == me then stand = nil end
				continue
			end
			local feet = human.HipHeight + body.Size.Y / 2
			local q = old:PointToObjectSpace(body.Position)
			local inside = math.abs(q.X) < C.Half.X and math.abs(q.Z) < C.Half.Z
			if p ~= me then -- their place comes late over the net: only the height is put right, or they would hang over the planks
				if inside and math.abs(q.Y - root.Size.Y / 2 - feet) < 7 then
					body.CFrame = body.CFrame.Rotation + Vector3.new(body.Position.X, top + feet, body.Position.Z)
				end
				continue
			end
			if not moving and not stand then continue end
			if not stand then
				if inside and math.abs(q.Y - root.Size.Y / 2 - feet) < 2.5 then
					stand = q
				elseif inside and q.Y < 0 and q.Y > -14 and W.speed(moves, now) < 0 then -- under a floor that comes down: aside
					local side = if C.Half.Z - math.abs(q.Z) < C.Half.X - math.abs(q.X) then Vector3.new(0, 0, if q.Z < 0 then -1 else 1) else Vector3.new(if q.X < 0 then -1 else 1, 0, 0)
					body.CFrame += old:VectorToWorldSpace(side) * 40 * dt
				end
			end
			local s = stand
			if s then
				local walk = old:VectorToObjectSpace(human.MoveDirection) * human.WalkSpeed * 0.8 * dt
				s = Vector3.new(math.clamp(s.X + walk.X, C.Skin - C.Half.X, C.Half.X - C.Skin), root.Size.Y / 2 + feet, math.clamp(s.Z + walk.Z, C.Skin - C.Half.Z, C.Half.Z - C.Skin))
				stand = s
				body.CFrame = body.CFrame.Rotation + root.CFrame:PointToWorldSpace(s)
				body.AssemblyLinearVelocity = if moving then Vector3.new(0, W.speed(moves, now), 0) else Vector3.zero -- nobody keeps the floor's speed on arrival
				if not moving then stand = nil end
			end
		end
	end)
	return function() turn:Disconnect() end
end

local running: { [Instance]: () -> () } = {}
local function add(m: Instance)
	if m:IsA("Model") and not running[m] and m:IsDescendantOf(workspace) then running[m] = watch(m) end
end
CollectionService:GetInstanceAddedSignal(C.Tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(C.Tag):Connect(function(m)
	local stop = running[m]
	running[m] = nil
	if stop then stop() end
end)
for _, m in CollectionService:GetTagged(C.Tag) do add(m) end
