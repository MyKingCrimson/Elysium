--!strict
-- Purpose: the small lamp at the belt: lit and put out by its owner, seen by everybody, with what it costs (creatures notice you from further) and the card Longer Light.
-- Dependencies: BodyConfig (Lamp), CampModels (the lamp itself), StanceService (how far you are noticed), CardEffects, AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks, light(fighter, on). Character attribute Lamp. FearService finds its PointLight.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BODY = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, ON = BODY.Lamp, BODY.On
local MODELS = require(ServerScriptService:WaitForChild("CampModels")) :: any
local STANCE = require(ServerScriptService:WaitForChild("StanceService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Lit = { model: any, lamp: any, far: boolean? }

local M = {}
local A: any
local lit: { [Fighter]: Lit } = setmetatable({}, { __mode = "k" }) :: any
local changed: { [Fighter]: number } = setmetatable({}, { __mode = "k" }) :: any

local function dark(f: Fighter): boolean
	local hour = Lighting.ClockTime
	return hour > N.Night[1] or hour < N.Night[2] or f.player:GetAttribute("InCave") ~= nil
end
local function out(f: Fighter)
	local l = lit[f]
	if not l then return end
	lit[f] = nil
	l.model:Destroy()
	f.char:SetAttribute("Lamp", nil)
	STANCE.noticed(f)
end
function M.light(f: Fighter, on: boolean)
	if on == (lit[f] ~= nil) or not f.player then return end
	if on and (ON.lamp ~= 1 or A.now() - (changed[f] or -math.huge) < N.Every or not dark(f) or f.char:GetAttribute("Swim")) then return end
	changed[f] = A.now()
	if not on then return out(f) end
	local model, lamp = MODELS.lamp(f.char, f.root, N)
	lit[f] = { model = model, lamp = lamp }
	f.char:SetAttribute("Lamp", true)
	STANCE.noticed(f)
end

function M.bind(api: any) A = api end
function M.over(hooks: any): any
	local o = setmetatable({}, { __index = hooks })
	function o.tick(f: Fighter)
		hooks.tick(f)
		local l = lit[f]
		if not l then return end
		-- water, daylight and death put it out
		if ON.lamp ~= 1 or f.state == "dead" or f.char:GetAttribute("Swim") or not dark(f) then return out(f) end
		local far = f.player:GetAttribute("InCave") ~= nil and CARDS.has(f, "LongerLight")
		if far ~= l.far then
			l.far = far
			l.lamp.Range = N.range * (far and N.longer or 1)
		end
	end
	function o.spawned(f: Fighter)
		hooks.spawned(f)
		lit[f] = nil
	end
	return o
end

return M
