--!strict
-- Purpose: starts spell effects and the injuries shown on bodies on this client and sends cast requests (keyboard, gamepad and a touch button).
-- Dependencies: ReplicatedStorage.SpellData, SpellFX; remotes made by ServerScriptService.MagicService.
-- Public: none. Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "MagicClient".

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpellData = require(ReplicatedStorage:WaitForChild("SpellData"))
local SpellFX = require(ReplicatedStorage:WaitForChild("SpellFX"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))

local player = Players.LocalPlayer :: Player
local castRemote = ReplicatedStorage:WaitForChild(SpellData.Net.Folder):WaitForChild("Cast") :: RemoteEvent
local lastSent = 0

SpellFX.start()
require(ReplicatedStorage:WaitForChild("InjuryFX")).start()

-- The server decides; this only avoids sending requests it would refuse anyway.
local function ready(spellId: string): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then return false end
	if character:GetAttribute("Casting") ~= nil then return false end
	-- a menu or a minigame has the keys (the rhythm game plays on Z / X)
	if UI.anyOverlay() or player:GetAttribute("CharacterName") == nil then return false end
	local readyAt = player:GetAttribute("CD_" .. spellId)
	if typeof(readyAt) == "number" and readyAt > workspace:GetServerTimeNow() then return false end
	return os.clock() - lastSent >= SpellData.Net.MinGap
end

for _, spellId in SpellData.Order do
	local input = SpellData.Input[spellId]
	local spell = SpellData.Spells[spellId]
	if input and spell then
		local action = "Cast" .. spellId
		ContextActionService:BindAction(action, function(_, state: Enum.UserInputState): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
			if ready(spellId) then
				lastSent = os.clock()
				castRemote:FireServer(spellId)
			end
			return Enum.ContextActionResult.Sink
		end, true, input.Key, input.Pad)
		ContextActionService:SetTitle(action, spell.name)
	end
end
