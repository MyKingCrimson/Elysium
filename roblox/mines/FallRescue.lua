--!strict
-- Purpose: brings back a player who falls out of the world. The world ends at -9,000 for the ways to the sea, so nothing else catches them.
-- Older than the game: the playtest file has roblox/safety/FallRescue.lua (PR 77), which also knows pits, hollows and wedged players.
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

-- the last two places a player stood on: the newest may be the very edge they slipped off
type Stand = { now: CFrame, before: CFrame }

function R.start()
	local stood: { [Player]: Stand } = {}
	Players.PlayerRemoving:Connect(function(p) stood[p] = nil end)
	task.spawn(function()
		while true do
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local root = char and char.PrimaryPart
				local human = char and char:FindFirstChildOfClass("Humanoid")
				if char and root and human and human.Health > 0 then
					local at = stood[player]
					if human.FloorMaterial ~= Enum.Material.Air then
						if not at then
							stood[player] = { now = root.CFrame, before = root.CFrame }
						elseif (at.now.Position - root.Position).Magnitude > 6 then
							stood[player] = { now = root.CFrame, before = at.now }
						end
					elseif at and root.AssemblyLinearVelocity.Y < -F.Speed and at.now.Y - root.Position.Y > F.Drop and R.hopeless(root, char) then
						root.AssemblyLinearVelocity = Vector3.zero
						local _, turn = at.before:ToOrientation()
						char:PivotTo(CFrame.new(at.before.Position + Vector3.new(0, F.Lift, 0)) * CFrame.Angles(0, turn, 0))
						R.count += 1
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
