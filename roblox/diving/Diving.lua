--!strict
-- Purpose: the folder of the diving system; requiring it gives the tables other systems read.
-- Dependencies: its children DiveConfig, DiveGround, DiveItems, DiveSites, DivePlaces, SeaAnimalMoves.
-- Public: .Config, .Items, .Sites, .Places, .Animals (kind -> movement), .Ground (the open sea's land and its pieces).
return {
	Config = require(script:WaitForChild("DiveConfig")), Items = require(script:WaitForChild("DiveItems")), Sites = require(script:WaitForChild("DiveSites")),
	Places = require(script:WaitForChild("DivePlaces")), Animals = require(script:WaitForChild("SeaAnimalMoves")),
	Ground = require(script:WaitForChild("DiveGround")),
}
