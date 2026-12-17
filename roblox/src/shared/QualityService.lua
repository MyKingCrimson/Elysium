--!strict
-- Purpose: the one quality level (0 lowest .. 3 high) every visual effect on this client scales by.
-- Dependencies: QualityConfig.  Public: GetLevel(), SetLevel(n), OnChanged(fn) -> RBXScriptConnection, Changed (signal).
-- Mirrored to Players.LocalPlayer attribute "Quality" so UI and scripts that cannot require can still read it.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Config = require(script.Parent:WaitForChild("QualityConfig"))

local QualityService = {}
local changed = Instance.new("BindableEvent")
QualityService.Changed = changed.Event
local level: number

local function defaultLevel(): number
	if UIS.TouchEnabled and not UIS.KeyboardEnabled and not UIS.GamepadEnabled then return Config.DefaultPhone end
	return Config.DefaultOther
end

function QualityService.GetLevel(): number
	return level
end

function QualityService.SetLevel(n: number)
	n = math.clamp(math.floor(n), 0, 3)
	if n == level then return end
	level = n
	local player = Players.LocalPlayer
	if player then player:SetAttribute("Quality", n) end
	changed:Fire(n)
end

function QualityService.OnChanged(fn: (number) -> ()): RBXScriptConnection
	return changed.Event:Connect(fn)
end

level = defaultLevel()
local player = Players.LocalPlayer
if player then
	local saved = player:GetAttribute("Quality")
	if typeof(saved) == "number" then level = math.clamp(saved, 0, 3) end
	player:SetAttribute("Quality", level)
	-- a Settings menu or another script may set the attribute directly
	player:GetAttributeChangedSignal("Quality"):Connect(function()
		local v = player:GetAttribute("Quality")
		if typeof(v) == "number" then QualityService.SetLevel(v) end
	end)
end
return QualityService
