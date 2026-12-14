-- Elysium: Ringbearers — starts the client sky, fog and weather effects
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "WorldClient".
-- The systems themselves are ModuleScripts in ReplicatedStorage:
-- FogService (atmosphere thickness, fog zones, ground mist), SkySystem (suns, moon, lighting),
-- WeatherFX, CloudCards (moving clouds). FogService starts first: SkySystem reads it every frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FogService = require(ReplicatedStorage:WaitForChild("FogService"))
local Sky = require(ReplicatedStorage:WaitForChild("SkySystem"))
local WeatherFX = require(ReplicatedStorage:WaitForChild("WeatherFX"))
local CloudCards = require(ReplicatedStorage:WaitForChild("CloudCards"))
FogService.start()
Sky.start()
WeatherFX.start(Sky)
CloudCards.start(Sky)
