-- Purpose: the way down for testing, and nobody falls out of the world. Dependencies: ReplicatedStorage.Below.
-- Public: ServerStorage.BelowAdmin:Invoke("go", player, islandName) / ("up", player) / ("back", player) -> { ok, msg }.
-- The character attribute "Below" marks who may be under the continent; the ways down set it when they exist.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Below = require(RS:WaitForChild("Below"))
local from: { [Player]: CFrame } = {}

-- the back of the One Who Breathes: one welded body on one anchored root; only the root moves, the sea stays where it is
local RISE = Below.Rise
local rising: Model? = nil
local up, nextAt = true, 0
local function moveBack(toUp: boolean)
	local body = rising
	local root = body and body.PrimaryPart
	if not body or not root then return end
	up, nextAt = toUp, os.clock() + RISE.Moves + (toUp and RISE.UpFor or RISE.DownFor)
	body:SetAttribute("Up", toUp)
	local home = body:GetAttribute("Home") :: CFrame
	TweenService:Create(root, TweenInfo.new(RISE.Moves, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = toUp and home or home - Vector3.new(0, RISE.Depth, 0) }):Play()
end
do
	local all = workspace:FindFirstChild("Below")
	local isle = all and all:FindFirstChild("Below_" .. RISE.Island)
	rising = isle and isle:FindFirstChild("Rising") :: Model?
	local root = rising and rising.PrimaryPart
	if rising and root then
		rising:SetAttribute("Home", root.CFrame)
		rising:SetAttribute("Up", true)
		nextAt = os.clock() + RISE.UpFor -- it lies above the water when the world begins
	end
end

-- the core's hall is wider than what is loaded round a player: whoever is in it gets all of it, and gives it back on leaving
local inHall: { [Player]: boolean } = {}
local function hall(player: Player, inside: boolean)
	if (inHall[player] or false) == inside then return end
	local all = workspace:FindFirstChild("Below")
	local model = all and all:FindFirstChild("Below_" .. Below.Core.Island)
	if not model or not model:IsA("Model") then return end
	inHall[player] = inside or nil
	if inside then model:AddPersistentPlayer(player) else model:RemovePersistentPlayer(player) end
end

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
				if name == Below.Core.Island then hall(player, true) end
				put(player, char, CFrame.lookAt(place.arrive + Vector3.new(0, 5, 0), Vector3.new(place.look.X, place.arrive.Y + 5, place.look.Z)))
				return { ok = true, msg = place.title }
			end
		end
	elseif op == "back" then
		if not rising then return { ok = false, msg = "The Breathing Water is not in this file yet." } end
		moveBack(not up)
		return { ok = true, msg = up and "The back rises" or "The back goes down" }
	elseif op == "swim" then -- [LivingRoof] every client draws it from these two
		workspace:SetAttribute("BelowSwimAt", root.Position)
		workspace:SetAttribute("BelowSwim", workspace:GetServerTimeNow())
		return { ok = true, msg = "Look north, up at the roof" }
	elseif op == "up" then
		if not from[player] then return { ok = false, msg = "You are not below." } end
		local at = from[player]
		from[player] = nil
		put(player, char, at + Vector3.new(0, 3, 0))
		char:SetAttribute("Below", nil)
		return { ok = true, msg = "Back above ground" }
	end
	local thieves = ServerStorage:FindFirstChild("LampThiefAdmin") -- [ElysiumThieves]
	if thieves and type(op) == "string" and string.sub(op, 1, 6) == "thief:" then return thieves:Invoke(string.sub(op, 7), player) end
	return { ok = false, msg = "Unknown." }
end
Players.PlayerRemoving:Connect(function(player) from[player], inHall[player] = nil, nil end)

while task.wait(0.5) do
	if rising and os.clock() > nextAt then moveBack(not up) end
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then hall(player, root.Position.Y < Below.Core.Top) end
		if root and root.Position.Y < Below.FallAt then
			local name = char:GetAttribute("Below")
			if not name then -- fell through the ground above: what the engine did at this height before
				local human = char:FindFirstChildOfClass("Humanoid")
				if human and human.Health > 0 then human.Health = 0 end
			elseif root.Position.Y < (inHall[player] and Below.Core.Sea or Below.Sea) - 60 then -- past the sea's floor: back to the nearest landing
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
