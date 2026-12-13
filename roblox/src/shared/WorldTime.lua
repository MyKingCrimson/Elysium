-- Elysium: Ringbearers — world clock: uneven day/night and the four-night moon cycle
-- Put this ModuleScript in ReplicatedStorage, named "WorldTime".
--
-- The server owns the clock. It publishes two attributes on ReplicatedStorage
-- (WT_Epoch = server time when cycle 0 began at 06:00, WT_Scale = speed) and
-- every client works the time out from workspace:GetServerTimeNow(), so all
-- players see the same sky and nothing is sent over the network per frame.
--
-- One cycle = CFG.DayMinutes + CFG.NightMinutes of real time and runs from
-- 06:00 to 06:00. Day (06:00-18:00) and night (18:00-06:00) tick at different
-- speeds: with the defaults one game hour is 3.75 min by day, 2.5 min by night.
-- The night that ends cycle N has moon phase (N mod 4) + 1:
--   1 crescent, 2 half, 3 gibbous, 4 FULL.
-- A season lasts CFG.SeasonCycles cycles; four seasons make a year. The sky,
-- the constellations and (later) the weather read state.season.
--
-- Events (both sides; each side runs its own watcher, started by WorldTime.on):
--   WorldTime.on("DayStarted", fn(state))     06:00
--   WorldTime.on("NightStarted", fn(state))   18:00
--   WorldTime.on("FullMoon", fn(state))       18:00 on a full-moon night
--   WorldTime.on("FullMoonEnded", fn(state))  06:00 after it
--   WorldTime.on("HourChanged", fn(state))    every game hour
--   WorldTime.on("PhaseChanged", fn(state))   new moon phase (at 06:00)
--   WorldTime.on("SeasonChanged", fn(state))  new season (at 06:00)
-- FullMoon is also fired through ReplicatedStorage.WorldEvents.FullMoon
-- (a BindableEvent, so scripts that don't require this module can listen).
--
-- Server only: WorldTime.setClock(hours), WorldTime.setScale(x),
-- WorldTime.setMoonPhase(1..4), WorldTime.setSeason(1..4). ServerStorage.SetClock /
-- SetTimeScale / SetMoonPhase / SetSeason (BindableFunctions made by WorldServer) call these.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldTime = {}

local CFG = {
	DayMinutes = 45, -- real minutes from 06:00 to 18:00
	NightMinutes = 30, -- real minutes from 18:00 to 06:00
	DayStart = 6, -- game hour the day begins
	DayEnd = 18, -- game hour the night begins
	Phases = 4, -- nights in a moon cycle; the last one is full
	StartClock = 7.5, -- game hour a fresh server starts at
	StartPhase = 1, -- moon phase of a fresh server's first night
	SeasonCycles = 4, -- cycles in a season (one moon cycle with the defaults: 5 real hours)
	StartSeason = 1, -- season a fresh server starts in
	WatchInterval = 0.25, -- seconds between event checks
}
WorldTime.CFG = CFG

local PHASE_NAMES = { "Crescent", "Half", "Gibbous", "Full" }
WorldTime.PhaseNames = PHASE_NAMES
local SEASON_NAMES = { "Spring", "Summer", "Autumn", "Winter" }
WorldTime.SeasonNames = SEASON_NAMES
local YEAR_CYCLES = CFG.SeasonCycles * #SEASON_NAMES

local DAY_S = CFG.DayMinutes * 60
local NIGHT_S = CFG.NightMinutes * 60
local CYCLE_S = DAY_S + NIGHT_S
local DAY_HOURS = CFG.DayEnd - CFG.DayStart
local NIGHT_HOURS = 24 - DAY_HOURS
WorldTime.CycleSeconds = CYCLE_S

local function serverNow()
	return workspace:GetServerTimeNow()
end
WorldTime.serverNow = serverNow

local function epochAndScale()
	local e = ReplicatedStorage:GetAttribute("WT_Epoch")
	local s = ReplicatedStorage:GetAttribute("WT_Scale")
	if typeof(e) ~= "number" then
		-- not published yet (client joined early): pretend the server just began
		e = serverNow() - (CFG.StartClock - CFG.DayStart) * DAY_S / DAY_HOURS
	end
	if typeof(s) ~= "number" then s = 1 end
	return e, s
end

-- Cycle seconds -> game clock hours (0-24).
local function clockFromPos(pos)
	if pos < DAY_S then
		return CFG.DayStart + pos / DAY_S * DAY_HOURS
	end
	local h = CFG.DayEnd + (pos - DAY_S) / NIGHT_S * NIGHT_HOURS
	if h >= 24 then h -= 24 end
	return h
end

-- Game clock hours -> seconds into the cycle.
local function posFromClock(h)
	h = h % 24
	local sinceStart = (h - CFG.DayStart) % 24
	if sinceStart < DAY_HOURS then
		return sinceStart / DAY_HOURS * DAY_S
	end
	return DAY_S + (sinceStart - DAY_HOURS) / NIGHT_HOURS * NIGHT_S
end
WorldTime.clockFromPos = clockFromPos
WorldTime.posFromClock = posFromClock

-- Real seconds per game hour at a given clock.
function WorldTime.secondsPerHour(h)
	local sinceStart = (h - CFG.DayStart) % 24
	return sinceStart < DAY_HOURS and DAY_S / DAY_HOURS or NIGHT_S / NIGHT_HOURS
end

-- The full state at server time t (default now).
-- clock: 0-24 game hours. cycle: whole cycles since the epoch.
-- phase: moon phase of this cycle's night (also shown during its day).
function WorldTime.state(t)
	local epoch, scale = epochAndScale()
	local e = ((t or serverNow()) - epoch) * scale
	local cycle = math.floor(e / CYCLE_S)
	local pos = e - cycle * CYCLE_S
	local clock = clockFromPos(pos)
	local phase = cycle % CFG.Phases + 1
	local yearPos = (cycle % YEAR_CYCLES + pos / CYCLE_S) / CFG.SeasonCycles -- 0..4 through the year
	local season = math.floor(yearPos) % #SEASON_NAMES + 1
	return {
		season = season,
		seasonName = SEASON_NAMES[season],
		seasonProgress = yearPos % 1, -- 0..1 through this season
		yearFraction = yearPos / #SEASON_NAMES, -- 0..1 through the year; 0 = first dawn of spring
		clock = clock,
		cycle = cycle,
		pos = pos,
		isDay = pos < DAY_S,
		phase = phase,
		phaseName = PHASE_NAMES[phase] or tostring(phase),
		fullMoon = phase == CFG.Phases,
		-- 0 (darkest) .. 1 (full); used for night brightness
		moonLight = (phase - 1) / math.max(1, CFG.Phases - 1),
		dayFraction = pos < DAY_S and pos / DAY_S or nil,
		nightFraction = pos >= DAY_S and (pos - DAY_S) / NIGHT_S or nil,
	}
end

function WorldTime.clock()
	return WorldTime.state().clock
end

function WorldTime.moonPhase()
	return WorldTime.state().phase
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local listeners = {}
local watching = false

local function fire(name, st)
	local list = listeners[name]
	if list then
		for _, fn in ipairs(list) do
			task.spawn(fn, st)
		end
	end
	if name == "FullMoon" or name == "FullMoonEnded" then
		local folder = ReplicatedStorage:FindFirstChild("WorldEvents")
		local ev = folder and folder:FindFirstChild(name)
		if ev and ev:IsA("BindableEvent") then
			ev:Fire(st)
		end
	end
end

local function startWatcher()
	if watching then return end
	watching = true
	task.spawn(function()
		local last = WorldTime.state()
		while watching do
			task.wait(CFG.WatchInterval)
			local st = WorldTime.state()
			if math.floor(st.clock) ~= math.floor(last.clock) then
				fire("HourChanged", st)
			end
			if st.isDay ~= last.isDay or st.cycle ~= last.cycle then
				if st.isDay then
					fire("DayStarted", st)
					if last.fullMoon and not last.isDay then fire("FullMoonEnded", st) end
				else
					fire("NightStarted", st)
					if st.fullMoon then fire("FullMoon", st) end
				end
			end
			if st.phase ~= last.phase then
				fire("PhaseChanged", st)
			end
			if st.season ~= last.season then
				fire("SeasonChanged", st)
			end
			last = st
		end
	end)
end

-- Subscribe to an event. Returns a function that unsubscribes.
function WorldTime.on(name, fn)
	listeners[name] = listeners[name] or {}
	table.insert(listeners[name], fn)
	startWatcher()
	return function()
		local list = listeners[name]
		local i = list and table.find(list, fn)
		if i then table.remove(list, i) end
	end
end

-- True during a full-moon night (18:00-06:00).
function WorldTime.isFullMoonNight()
	local st = WorldTime.state()
	return st.fullMoon and not st.isDay
end

---------------------------------------------------------------------------
-- Server control
---------------------------------------------------------------------------
local function requireServer()
	assert(RunService:IsServer(), "WorldTime: only the server can change the clock")
end

-- Publish a clock: elapsed game seconds e at server time now.
local function publish(e, scale)
	ReplicatedStorage:SetAttribute("WT_Scale", scale)
	ReplicatedStorage:SetAttribute("WT_Epoch", serverNow() - e / scale)
end

function WorldTime.init()
	requireServer()
	if typeof(ReplicatedStorage:GetAttribute("WT_Epoch")) ~= "number" then
		local cycle = (CFG.StartSeason - 1) * CFG.SeasonCycles + (CFG.StartPhase - 1) % CFG.Phases
		publish(cycle * CYCLE_S + posFromClock(CFG.StartClock), 1)
	end
	local folder = ReplicatedStorage:FindFirstChild("WorldEvents")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "WorldEvents"
		folder.Parent = ReplicatedStorage
	end
	for _, n in ipairs({ "FullMoon", "FullMoonEnded" }) do
		if not folder:FindFirstChild(n) then
			local b = Instance.new("BindableEvent")
			b.Name = n
			b.Parent = folder
		end
	end
end

-- Jump to a game hour, keeping the current cycle (and so the moon phase).
function WorldTime.setClock(h)
	requireServer()
	local st = WorldTime.state()
	local _, scale = epochAndScale()
	local pos = posFromClock(h)
	publish(st.cycle * CYCLE_S + pos, scale)
end

-- 1 = normal speed; 60 = a whole cycle in 75 s (for testing).
function WorldTime.setScale(x)
	requireServer()
	x = math.max(0.001, x)
	local epoch, scale = epochAndScale()
	local e = (serverNow() - epoch) * scale
	publish(e, x)
end

-- Keep the clock, change which night of the moon cycle this is.
function WorldTime.setMoonPhase(p)
	requireServer()
	local st = WorldTime.state()
	local _, scale = epochAndScale()
	local base = st.cycle - st.cycle % CFG.Phases
	publish((base + (p - 1) % CFG.Phases) * CYCLE_S + st.pos, scale)
end

-- Keep the clock and the place within the season, change the season. With
-- SeasonCycles a multiple of Phases (the default) the moon phase is kept too.
function WorldTime.setSeason(s)
	requireServer()
	local st = WorldTime.state()
	local _, scale = epochAndScale()
	local shift = ((s - st.season) % #SEASON_NAMES) * CFG.SeasonCycles
	publish((st.cycle + shift) * CYCLE_S + st.pos, scale)
end

return WorldTime
