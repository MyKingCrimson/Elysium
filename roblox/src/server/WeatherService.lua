-- Elysium: Ringbearers — server weather: state machine, wetness, lightning
-- Put this ModuleScript in ServerScriptService, named "WeatherService".
-- Started by ServerScriptService.WorldServer.
--
-- Picks the next state from the current one's Next weights (WeatherData),
-- blends to it over CFG.Transition seconds, and publishes the attributes that
-- WeatherData.current() reads. Visuals are all on the clients.
--
-- Ground wetness rises while it rains and dries afterwards (faster by day).
-- Rain during a day leaves extra dawn fog the next morning (W_FogBoost).
-- In storms the server picks lightning strikes near players and tells every
-- client through ReplicatedStorage.WorldRemotes.Lightning(position, seed).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData"))
local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime"))

local WeatherService = {}

local CFG = {
	StartState = "Clear",
	Transition = { 150, 300 }, -- real seconds to blend into a new state
	Prevailing = 20, -- degrees the wind usually blows towards (0 = east/+X, 90 = south/+Z)
	-- the wind veers from the prevailing direction as the weather turns bad and comes back after
	Veer = { Clear = 0, Cloudy = 12, Overcast = 28, Drizzle = 34, Rain = 45, Storm = 70, Fog = -10 },
	VeerJitter = 8, -- random degrees either way so no two fronts are identical
	WetRate = 1 / 150, -- wetness per second at full rain (wet in ~2.5 min)
	DryRateDay = 1 / 420, -- drying per second by day (~7 min)
	DryRateNight = 1 / 900, -- drying per second at night (~15 min)
	FogPerRain = 1 / 300, -- dawn-fog boost gained per second of full rain
	FogBoostMax = 1,
	LightningRange = { 250, 2600 }, -- studs from a player a strike lands
	Tick = 1, -- seconds between updates
}
WeatherService.CFG = CFG

local rng = Random.new()
local current = CFG.StartState
local stateEnds = 0
local wet = 0
local rainToday = 0
local strikeDebt = 0
local lightningRemote

local function now()
	return workspace:GetServerTimeNow()
end

local function pickNext(name)
	local nxt = WeatherData.States[name].Next
	local total = 0
	for _, w in pairs(nxt) do total += w end
	local r = rng:NextNumber() * total
	for k, w in pairs(nxt) do
		r -= w
		if r <= 0 then return k end
	end
	return "Clear"
end

local function minutesFor(name)
	local m = WeatherData.States[name].Minutes
	return (m[1] + rng:NextNumber() * (m[2] - m[1])) * 60
end

-- Start blending to a state. instant = no blend (for testing).
function WeatherService.set(name, instant)
	assert(WeatherData.States[name], "WeatherService: no state " .. tostring(name))
	local w = WeatherData.current()
	local len = instant and 1 or rng:NextInteger(CFG.Transition[1], CFG.Transition[2])
	ReplicatedStorage:SetAttribute("W_From", instant and name or w.name)
	ReplicatedStorage:SetAttribute("W_To", name)
	ReplicatedStorage:SetAttribute("W_Start", now())
	ReplicatedStorage:SetAttribute("W_Len", len)
	local ang = CFG.Prevailing + (CFG.Veer[name] or 0) + rng:NextNumber(-CFG.VeerJitter, CFG.VeerJitter)
	ReplicatedStorage:SetAttribute("W_WindAngle", ang % 360)
	current = name
	stateEnds = now() + len + minutesFor(name)
end

function WeatherService.get()
	return current, WeatherData.current()
end

function WeatherService.setWetness(x)
	wet = math.clamp(x, 0, 1)
	ReplicatedStorage:SetAttribute("W_Wet", wet)
end

local function strike()
	local list = Players:GetPlayers()
	if #list == 0 then return end
	local plr = list[rng:NextInteger(1, #list)]
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local a = rng:NextNumber() * math.pi * 2
	local d = rng:NextNumber(CFG.LightningRange[1], CFG.LightningRange[2])
	local p = root.Position + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
	lightningRemote:FireAllClients(p, rng:NextInteger(1, 1e6))
end

local function tick(dt)
	if now() >= stateEnds then
		WeatherService.set(pickNext(current))
	end
	local w = WeatherData.current()
	local st = WorldTime.state()
	-- wetness
	if w.Rain > 0.05 then
		wet = math.min(1, wet + w.Rain * CFG.WetRate * dt)
		rainToday = math.min(CFG.FogBoostMax / CFG.FogPerRain, rainToday + w.Rain * dt)
	else
		wet = math.max(0, wet - (st.isDay and CFG.DryRateDay or CFG.DryRateNight) * dt)
	end
	ReplicatedStorage:SetAttribute("W_Wet", math.floor(wet * 1000 + 0.5) / 1000)
	-- lightning
	if w.Lightning > 0 then
		strikeDebt += w.Lightning / 60 * dt * rng:NextNumber(0.4, 1.6)
		while strikeDebt >= 1 do
			strikeDebt -= 1
			task.delay(rng:NextNumber() * dt, strike)
		end
	else
		strikeDebt = 0
	end
end

function WeatherService.start()
	local remotes = ReplicatedStorage:FindFirstChild("WorldRemotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "WorldRemotes"
		remotes.Parent = ReplicatedStorage
	end
	lightningRemote = remotes:FindFirstChild("Lightning") or Instance.new("RemoteEvent")
	lightningRemote.Name = "Lightning"
	lightningRemote.Parent = remotes

	ReplicatedStorage:SetAttribute("W_FogBoost", 0)
	WeatherService.set(CFG.StartState, true)

	-- the day's rain becomes the next dawn's fog; it lifts once the morning is over
	WorldTime.on("NightStarted", function()
		ReplicatedStorage:SetAttribute("W_FogBoost", math.min(CFG.FogBoostMax, rainToday * CFG.FogPerRain))
		rainToday = 0
	end)
	WorldTime.on("HourChanged", function(st)
		if st.isDay and st.clock >= 9 and st.clock < 10 then
			ReplicatedStorage:SetAttribute("W_FogBoost", 0)
		end
	end)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(CFG.Tick)
			local t = os.clock()
			tick(t - last)
			last = t
		end
	end)
end

return WeatherService
