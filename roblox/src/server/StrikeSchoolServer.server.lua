--!strict
-- Purpose: says which school of magic a character's sword strikes are drawn in (server). Looks only: no timing, range or damage depends on it.
-- Dependencies: StrikeData.Schools (the known schools and the attribute's name).
-- Public: ServerStorage.StrikeSchool:Invoke(subject: Player | Model, school: string?) -> (ok, message). A Player keeps it over respawns; nil = plain white.
-- Put this Script in ServerScriptService, named "StrikeSchoolServer".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local SCHOOLS = require(ReplicatedStorage:WaitForChild("StrikeData")).Schools

local kept: { [Player]: string } = {}

local function set(subject: any, school: any): (boolean, string)
	if school ~= nil and not (type(school) == "string" and SCHOOLS.Rows[school]) then return false, "Unknown school." end
	if typeof(subject) ~= "Instance" then return false, "Nobody to set it on." end
	if subject:IsA("Player") then
		kept[subject] = school
		if subject.Character then subject.Character:SetAttribute(SCHOOLS.Attribute, school) end
		return true, ""
	end
	if not (subject:IsA("Model") and subject:FindFirstChildOfClass("Humanoid")) then return false, "Not a character." end
	subject:SetAttribute(SCHOOLS.Attribute, school)
	return true, ""
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		if kept[player] then character:SetAttribute(SCHOOLS.Attribute, kept[player]) end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do watch(player) end
Players.PlayerRemoving:Connect(function(player: Player) kept[player] = nil end)

local hook = Instance.new("BindableFunction")
hook.Name = "StrikeSchool"
hook.OnInvoke = set
hook.Parent = ServerStorage
