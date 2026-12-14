-- Elysium: Ringbearers — starts the client sky, dawn fog and weather effects
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "WorldClient".
-- The systems themselves are ModuleScripts in ReplicatedStorage:
-- SkySystem (suns, moon, lighting), DawnFog, WeatherFX, CloudCards (moving clouds).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sky = require(ReplicatedStorage:WaitForChild("SkySystem"))
local DawnFog = require(ReplicatedStorage:WaitForChild("DawnFog"))
local WeatherFX = require(ReplicatedStorage:WaitForChild("WeatherFX"))
local CloudCards = require(ReplicatedStorage:WaitForChild("CloudCards"))
Sky.start()
DawnFog.start(Sky)
WeatherFX.start(Sky)
CloudCards.start(Sky)
