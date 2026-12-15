-- Elysium: Ringbearers — starts the world clock and the weather (server)
-- Put this Script in ServerScriptService, named "WorldServer".
-- Needs ReplicatedStorage.WorldTime, ReplicatedStorage.WeatherData and
-- ServerScriptService.WeatherService.
--
-- Testing hooks (command bar, Server view, or other server scripts):
--   game.ServerStorage.SetClock:Invoke(5)          -- jump to 05:00
--   game.ServerStorage.SetTimeScale:Invoke(30)     -- 30x speed (1 = normal)
--   game.ServerStorage.SetMoonPhase:Invoke(4)      -- tonight is a full moon
--   game.ServerStorage.SetSeason:Invoke(4)         -- 1 spring, 2 summer, 3 autumn, 4 winter
--   game.ServerStorage.SetWeather:Invoke("Storm")  -- blend to a state
--   game.ServerStorage.SetWeather:Invoke("Rain", true) -- switch at once
--   game.ServerStorage.SetWetness:Invoke(1)        -- soak the ground

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Lighting = game:GetService("Lighting")

local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime"))
local WeatherService = require(ServerScriptService:WaitForChild("WeatherService"))

-- Sky geometry. North is -Z and east is +X on the map (the map image's top is
-- north). The client sky (ReplicatedStorage.SkySystem) checks at start that the
-- sun really comes up on the +X side and prints a warning if it does not.
local GEOGRAPHIC_LATITUDE = 23 -- tilts the suns' path a little to the south

Lighting.GeographicLatitude = GEOGRAPHIC_LATITUDE
WorldTime.init()
WeatherService.start()

local function hook(name, fn)
	local f = ServerStorage:FindFirstChild(name)
	if f then f:Destroy() end
	f = Instance.new("BindableFunction")
	f.Name = name
	f.OnInvoke = fn
	f.Parent = ServerStorage
end
hook("SetClock", function(h) WorldTime.setClock(h) return WorldTime.clock() end)
hook("SetTimeScale", function(x) WorldTime.setScale(x) return x end)
hook("SetMoonPhase", function(p) WorldTime.setMoonPhase(p) return WorldTime.moonPhase() end)
hook("SetSeason", function(s) WorldTime.setSeason(s) return WorldTime.state().seasonName end)
hook("SetWeather", function(name, instant) WeatherService.set(name, instant) return name end)
hook("SetWetness", function(x) WeatherService.setWetness(x) return x end)

WorldTime.on("FullMoon", function(st)
	print(("[World] Full moon rises (cycle %d)"):format(st.cycle))
end)
