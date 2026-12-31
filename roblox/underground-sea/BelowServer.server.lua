-- Purpose: the way down for testing, and nobody falls out of the world. Dependencies: ReplicatedStorage.Below.
-- Public: ServerStorage.BelowAdmin:Invoke("go", player, islandName) / ("up", player) -> { ok, msg }.
-- The character attribute "Below" marks who may be under the continent; the ways down set it when they exist.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Below = require(RS:WaitForChild("Below"))
local from: { [Player]: CFrame } = {}

local function put(player: Player, char: Model, at: CFrame)
	pcall(function() player:RequestStreamAroundAsync(at.Position, 10) end) -- the island first, then the player
	if char.Parent and player.Character == char then char:PivotTo(at) end
end

local hook = ServerStorage:FindFirstChild("BelowAdmin") or Instance.new("BindableFunction")
hook.Name, hook.Parent = "BelowAdmin", ServerStorage
hook.OnInvoke = function(op, player, name)
	local char = player and player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return { ok = false, msg = "No character." } end
	if op == "go" then
		for _, place in Below.Islands do
			if place.name == name then
				if not (workspace:FindFirstChild("Below") and workspace.Below:FindFirstChild("Below_" .. name)) then
					return { ok = false, msg = place.title .. " is not in this file yet." }
				end
				if not char:GetAttribute("Below") then from[player] = char:GetPivot() end
				char:SetAttribute("Below", name)
				put(player, char, CFrame.lookAt(place.arrive + Vector3.new(0, 5, 0), Vector3.new(place.look.X, place.arrive.Y + 5, place.look.Z)))
				return { ok = true, msg = place.title }
			end
		end
	elseif op == "up" then
		if not from[player] then return { ok = false, msg = "You are not below." } end
		local at = from[player]
		from[player] = nil
		put(player, char, at + Vector3.new(0, 3, 0))
		char:SetAttribute("Below", nil)
		return { ok = true, msg = "Back above ground" }
	end
	return { ok = false, msg = "Unknown." }
end
Players.PlayerRemoving:Connect(function(player) from[player] = nil end)

while task.wait(0.5) do
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root.Position.Y < Below.FallAt then
			local name = char:GetAttribute("Below")
			if not name then -- fell through the ground above: what the engine did at this height before
				local human = char:FindFirstChildOfClass("Humanoid")
				if human and human.Health > 0 then human.Health = 0 end
			elseif root.Position.Y < Below.Sea - 60 then -- past the sea's floor: back to the nearest landing
				local best, far = nil, math.huge
				for _, place in Below.Islands do
					local d = (place.arrive - root.Position).Magnitude
					if d < far then best, far = place, d end
				end
				root.AssemblyLinearVelocity = Vector3.zero
				if best then put(player, char, CFrame.new(best.arrive + Vector3.new(0, 5, 0))) end
			end
		end
	end
end
