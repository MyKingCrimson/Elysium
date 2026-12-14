-- Elysium: Ringbearers — parkour movement (server)
-- Script in ServerScriptService, named "ParkourServer".
--
-- The moves themselves run on the player's client, as all Roblox character motion
-- does. This script decides whether a state is allowed (alive, not mid-attack or
-- stunned, not spammed) and publishes it as the character attribute "Parkour" for
-- other clients to pose from. It never moves anyone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local PARKOUR = require(ReplicatedStorage:WaitForChild("Parkour"))
local CFG = PARKOUR.Config.Server

local remote = ReplicatedStorage:FindFirstChild("ParkourRemote")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "ParkourRemote"
	remote.Parent = ReplicatedStorage
end

local budget = {} -- [player] = { window start, count }

local function allowed(char)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.SeatPart then return false end
	local phase = char:GetAttribute("CombatPhase")
	return phase == nil or CFG.Phases[phase] == true
end

remote.OnServerEvent:Connect(function(player, state)
	local char = player.Character
	if not char then return end
	if state ~= nil and (type(state) ~= "string" or not PARKOUR.States[state]) then return end
	local now = os.clock()
	local b = budget[player]
	if not b or now - b[1] >= 1 then b = { now, 0 } budget[player] = b end
	b[2] += 1
	if b[2] > CFG.MaxPerSecond then return end
	if state and not allowed(char) then state = nil end
	if char:GetAttribute("Parkour") ~= state then char:SetAttribute("Parkour", state) end
end)

-- an attack, a block or a hit ends any move
local function watch(char)
	char:GetAttributeChangedSignal("CombatPhase"):Connect(function()
		if char:GetAttribute("Parkour") and not allowed(char) then char:SetAttribute("Parkour", nil) end
	end)
end
local function onPlayer(player)
	player.CharacterAdded:Connect(watch)
	if player.Character then watch(player.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerRemoving:Connect(function(p) budget[p] = nil end)
