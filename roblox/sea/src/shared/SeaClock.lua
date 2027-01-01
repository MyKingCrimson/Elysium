--!strict
-- Purpose: feeds the water function what changes: the game clock (tide), the weather (roughness), disturbances, leviathans.
-- Dependencies: Sea, SeaConfig, WorldTime's and WeatherService's attributes on ReplicatedStorage. Same on server and client.
-- Public: start(), now() -> server time, tide() -> ebb, pull, state, secondsLeft, Changed (clock or weather set anew).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local Sea = require(here:WaitForChild("Sea"))

local SeaClock = {}
SeaClock.Attribute = "SeaDisturb" -- the server's list, as JSON on ReplicatedStorage
SeaClock.Beasts = "SeaBeasts" -- the leviathans near the surface, the same way

local changed = Instance.new("BindableEvent")
SeaClock.Changed = changed.Event
local started = false

function SeaClock.now(): number
	return workspace:GetServerTimeNow()
end

function SeaClock.tide(): (number, number, string, number)
	return Sea.tide(SeaClock.now())
end

local function number(name: string, fallback: number): number
	local v = ReplicatedStorage:GetAttribute(name)
	return if type(v) == "number" then v else fallback
end

local function readClock()
	local ok, cfg = pcall(function()
		return (require(ReplicatedStorage:FindFirstChild("WorldTime") :: any) :: any).CFG
	end)
	local day = if ok and cfg and cfg.DayMinutes then cfg.DayMinutes * 60 else Config.Tide.DaySeconds
	local night = if ok and cfg and cfg.NightMinutes then cfg.NightMinutes * 60 else Config.Tide.NightSeconds
	Sea.setClock(number("WT_Epoch", 0), math.max(number("WT_Scale", 1), 0.01), day, night)
	changed:Fire()
end

local function readWeather()
	local waves = Config.Weather :: { [string]: number }
	local from = waves[tostring(ReplicatedStorage:GetAttribute("W_From"))] or 1
	local to = waves[tostring(ReplicatedStorage:GetAttribute("W_To"))] or 1
	local start = number("W_Start", 0)
	Sea.setRough(from, to, start, start + math.max(number("W_Len", 0), Config.WeatherSeconds))
end

-- Hands a list the server keeps as JSON to the sea; a text that can't be read changes nothing.
local function read(name: string, set: ({ any }) -> ())
	local text = ReplicatedStorage:GetAttribute(name)
	if type(text) ~= "string" or text == "" then
		set({})
		return
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, text)
	if ok and type(list) == "table" then
		set(list)
	end
end

function SeaClock.start()
	if started then
		return
	end
	started = true
	for _, name in { "WT_Epoch", "WT_Scale" } do
		ReplicatedStorage:GetAttributeChangedSignal(name):Connect(readClock)
	end
	for _, name in { "W_From", "W_To", "W_Start", "W_Len" } do
		ReplicatedStorage:GetAttributeChangedSignal(name):Connect(readWeather)
	end
	-- every water gets its own: a record without a water belongs to the upper sea
	local function share(name: string): ({ any }) -> ()
		return function(list)
			for _, water in Sea.all do
				local mine = {}
				for _, record in list do
					if (record.water or "upper") == water.id then
						table.insert(mine, record)
					end
				end
				water[name](mine)
			end
		end
	end
	for name, set in { [SeaClock.Attribute] = share("setDisturbances"), [SeaClock.Beasts] = share("setBeasts") } do
		ReplicatedStorage:GetAttributeChangedSignal(name):Connect(function()
			read(name, set)
		end)
		read(name, set)
	end
	readClock()
	readWeather()
end

return SeaClock
