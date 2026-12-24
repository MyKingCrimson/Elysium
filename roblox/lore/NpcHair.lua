--!strict
-- Purpose: which modelled hairstyles lore NPCs and townsfolk of each people draw from when their look names none.
-- Dependencies: none (pure data). The style ids are HairData's; NpcService.buildRig picks one by a hash of the spawn id,
--   so the same NPC always wears the same hair, dyed like its brows.
-- Public API: returns { pools = { [race | "default"] = { style id } } }. An empty pool means bald.
--
-- A spawn can name its own: look.hair = "<style id>", or look.hair = false for bald; look.hairDye = a HairData.Dyes index.

-- Everyday cuts for townsfolk; the showy ones (mohawks, spikes, loose war hair) are left to fighters and players.
local pools: { [string]: { string } } = {
	default = {
		"Buzz", "Crew", "Caesar", "Tonsure", "Balding", "SidePart", "SlickBack", "Tousled", "BowlCut", "Curtains", "Shag",
		"Lob", "ChinBob", "Waves", "Tucked", "LongStraight", "LongWaves", "LowTail", "NapeTail", "HalfUp", "LowBun", "MessyBun",
		"Chignon", "SingleBraid", "TwinBraids", "SideBraid", "CrownBraid", "ShortAfro", "Afro", "Cornrows", "BoxBraids",
		"CurlyCrop", "CurlyBob", "LongLocs",
	},
	Dwarf = { "Balding", "Crew", "SlickBack", "NapeTail", "WarBraids", "Raider", "SingleBraid", "TwinBraids", "BeadedElder", "DutchBraids" },
	Orc = { "Mohawk", "WarHawk", "Topknot", "Raider", "WarBraids", "LocTail", "DreadHawk", "HighTail", "Buzz" },
	HighElf = { "ElvenHalf", "SlickLong", "LongStraight", "WaistLength", "HalfUp", "Hime", "CrownBraid", "LowTied" },
	WoodElf = { "DruidMane", "Shieldmaiden", "LooseMane", "LongLocs", "SideBraid", "ElvenHalf", "LowTail" },
	Vampire = { "SlickBack", "SlickLong", "LongStraight", "LowTied", "Chignon", "Pompadour", "Ringlets" },
	Tiefling = { "Layered", "SweptUndercut", "LongWaves", "HalfShaved", "WolfCut", "HighTail" },
	Aesir = { "Raider", "Shieldmaiden", "WarBraids", "SlickLong", "SingleBraid", "BunUndercut", "HighBraid" },
	Vanir = { "CrownBraid", "ElvenHalf", "LongWaves", "SideBraid", "LooseMane", "TwinBraids" },
	Werewolf = { "WolfCut", "Shaggy", "LooseMane", "Mullet", "Bedhead" },
}

return { pools = pools }
