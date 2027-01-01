--!strict
-- Purpose: brings back a player who falls out of the world or into a pit without a way out. The world ends at -9,000 for the ways to the sea, so nothing else catches them.
-- Dependencies: MineConfig (Fall). Asks nothing of the client.
-- Public: start(); hopeless(root) -> true when somebody falls fast with nothing under them; count (rescues so far)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local G = require(ReplicatedStorage:WaitForChild("Mines"):WaitForChild("MineConfig")) :: any
local F = G.Fall

local R = { count = 0 }
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

function R.hopeless(root: BasePart, char: Model): boolean
	params.FilterDescendantsInstances = { char }
	return workspace:Raycast(root.Position, Vector3.new(0, -F.Look, 0), params) == nil
end

-- in a pit of MineConfig.Fall.Pits: the place beside it to stand on again, else nil. Their mines stand in workspace.Mines and say where their mouth is
function R.pit(at: Vector3): CFrame?
	local mines = workspace:FindFirstChild("Mines")
	for _, b in ipairs(F.Pits) do
		local mine = mines and mines:FindFirstChild(b[1])
		local origin = mine and mine:GetAttribute("Origin")
		if typeof(origin) == "CFrame" then
			local p = origin:PointToObjectSpace(at)
			if p.X > b[2] and p.Y > b[3] and p.Z > b[4] and p.X < b[5] and p.Y < b[6] and p.Z < b[7] then return origin * CFrame.new(b[8], b[9], b[10]) end
		end
	end
	return nil
end

-- the last two places a player stood on: the newest may be the very edge they slipped off
type Stand = { now: CFrame, before: CFrame }

local function back(char: Model, root: BasePart, to: CFrame)
	root.AssemblyLinearVelocity = Vector3.zero
	local _, turn = to:ToOrientation()
	char:PivotTo(CFrame.new(to.Position + Vector3.new(0, F.Lift, 0)) * CFrame.Angles(0, turn, 0))
	R.count += 1
end

function R.start()
	local stood: { [Player]: Stand }, trapped: { [Player]: number } = {}, {}
	Players.PlayerRemoving:Connect(function(p) stood[p], trapped[p] = nil, nil end)
	task.spawn(function()
		while true do
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local root = char and char.PrimaryPart
				local human = char and char:FindFirstChildOfClass("Humanoid")
				if char and root and human and human.Health > 0 then
					local at = stood[player]
					local out = R.pit(root.Position)
					if out then
						local since = trapped[player] or os.clock()
						trapped[player] = since
						if os.clock() - since > F.Wait then back(char, root, out) end
						continue
					end
					trapped[player] = nil
					if human.FloorMaterial ~= Enum.Material.Air then
						if not at then
							stood[player] = { now = root.CFrame, before = root.CFrame }
						elseif (at.now.Position - root.Position).Magnitude > 6 then
							stood[player] = { now = root.CFrame, before = at.now }
						end
					elseif at and root.AssemblyLinearVelocity.Y < -F.Speed and at.now.Y - root.Position.Y > F.Drop and R.hopeless(root, char) then
						back(char, root, at.before)
						warn(("[FallRescue] %s fell out of the world near %d, %d, %d"):format(player.Name, at.now.X, at.now.Y, at.now.Z))
					end
				else
					stood[player] = nil -- a new character starts from its own spawn
				end
			end
			task.wait(F.Tick)
		end
	end)
end

return R
