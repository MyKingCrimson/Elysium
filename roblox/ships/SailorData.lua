--!strict
-- Purpose: how tall and how wide each of the hired hands is, and where the pieces of a plain stand-in of that size sit.
-- Dependencies: none.
-- Public: SailorData[who] = { h, w, parts = { [piece] = { x, y, z } } }: h and w as SailorPose measures a body, middle of each piece with the feet at 0, front -Z. Who wears what: ShipSailors (server).

local TALL = 0.82 -- a player-sized body of the game against the figure SailorPose is written for (shoulders at 3.76 studs, not 4.35; hips at 2, not 2.6)
-- middle of each piece of the game's blocky body at scale 1: studs
local BODY: { [string]: { number } } = {
	LowerTorso = { 0, 2.2 }, UpperTorso = { 0, 3.2 }, Head = { 0, 4.6 }, UpperArm = { 1.5, 3.37 }, LowerArm = { 1.5, 2.64 },
	UpperLeg = { 0.5, 1.58 }, LowerLeg = { 0.5, 0.86 }, Foot = { 0.5, 0.15 },
}

export type Body = { h: number, w: number, parts: { [string]: { number } } }

-- The scales are those of the people they belong to (RaceLookData).
local function body(height: number, width: number): Body
	local parts: { [string]: { number } } = {}
	for name, at in BODY do
		if at[1] == 0 then
			parts[name] = { 0, at[2] * height, 0 }
		else
			parts[name .. "L"], parts[name .. "R"] = { -at[1] * width, at[2] * height, 0 }, { at[1] * width, at[2] * height, 0 }
		end
	end
	return { h = TALL * height, w = width, parts = parts }
end

return {
	SeWright = body(0.8, 1.25), -- Dwarf
	SeCaller = body(1, 1), -- Human
	SeMender = body(1, 1), -- Human
	BoatAesir = body(1.06, 1.05), -- Aesir
	BoatWoman = body(1, 1), -- Human
	BoatCaptain = body(1, 1), -- Human
	BayMender = body(1, 1), -- Human
	Fisher = body(1, 1), -- Human
	DeckOrc = body(1.08, 1.2), -- Orc
	DeckTiefling = body(1, 0.98), -- Tiefling
} :: { [string]: Body }
