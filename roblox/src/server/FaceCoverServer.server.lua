--!strict
-- Purpose: owns whether a character's face cover (visor, mask, scarf) is up or down. Looks only: no stat reads it.
-- Dependencies: ReplicatedStorage.ItemModels (config and which helms have a hinge).
-- Public API: RemoteEvent ReplicatedStorage.FaceCoverEvent (client asks to toggle); character attribute FaceCoverOpen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemModels = require(ReplicatedStorage:WaitForChild("ItemModels"))
local CFG = ItemModels.CFG.FaceCover

local remote = Instance.new("RemoteEvent")
remote.Name = CFG.Remote
remote.Parent = ReplicatedStorage

local lastToggle: { [Player]: number } = {}

remote.OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if now - (lastToggle[player] or 0) < CFG.Cooldown then return end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and humanoid and humanoid.Health > 0 and ItemModels.hinged(char)) then return end
	lastToggle[player] = now
	char:SetAttribute(CFG.Attribute, char:GetAttribute(CFG.Attribute) ~= true)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	lastToggle[player] = nil
end)
