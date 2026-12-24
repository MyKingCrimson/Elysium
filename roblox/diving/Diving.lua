--!strict
-- Purpose: the folder of the diving system; requiring it gives the tables other systems read.
-- Dependencies: its children DiveConfig, DiveItems, DiveSites.
-- Public: .Config, .Items, .Sites.
return { Config = require(script:WaitForChild("DiveConfig")), Items = require(script:WaitForChild("DiveItems")), Sites = require(script:WaitForChild("DiveSites")) }
