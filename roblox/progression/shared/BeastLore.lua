--!strict
-- Purpose: what every creature is weak to and what it resists, and the numbers of the cards about it (Read the Beast, Lecture, Miner's Arm).
-- Dependencies: none. Ids are those of SkillConfig.Creatures and CreatureData.Kinds; kinds of blows are the weapon classes and the magic schools.
-- Public API: More, Less, Look, Lecture, Stone, Of[creature] = { weak, resists, stone }, Words[kind], of(creature), mul(creature, class?, school?) -> number, line(list) -> text.

type Beast = { weak: { string }, resists: { string }?, stone: boolean? }
local B = {}

B.More, B.Less = 0.15, 0.15 -- damage more to a weakness, less to what it resists; for everybody, with or without a card
B.Look = { time = 5, studs = 45, dot = 0.85, lapse = 0.6, every = 0.2, known = 60 } -- seconds; studs; how straight you face it; seconds you may look away; between two looks; seconds it then stays readable
B.Lecture = { more = 0.05, time = 300 }
B.Stone = 0.25 -- Miner's Arm

local function stone(): Beast return { weak = { "Heavy", "Force" }, resists = { "Light", "Fire" }, stone = true } end
B.Of = {
	Boar = { weak = { "Heavy" }, resists = { "Light" } },
	Wolf = { weak = { "Light", "Fire" }, resists = { "Sea" } },
	Bear = { weak = { "Medium", "Fire" }, resists = { "Light" } },
	MoonmarkedWolf = { weak = { "Medium", "Fire" }, resists = { "Sea" } },
	Clinger = { weak = { "Light", "Fire" } },
	Keeper = { weak = { "Medium", "Fire" }, resists = { "Sea" } },
	Stooper = { weak = { "Heavy", "Fire" }, resists = { "Sea" } },
	ElderMind = { weak = { "Heavy", "Storm" }, resists = { "Light", "Sea" } },
	ElderRest = { weak = { "Heavy", "Storm" }, resists = { "Light", "Sea" } },
	Cradle = { weak = { "Fire", "Storm" }, resists = { "Sea" } },
	KoboldClaw = { weak = { "Light" } },
	KoboldHorn = { weak = { "Medium" }, resists = { "Heavy" } },
	KoboldScale = { weak = { "Heavy" }, resists = { "Light" } },
	KoboldTail = { weak = { "Light", "Sea" } },
	KoboldElder = { weak = { "Light" }, resists = { "Force" } },
	KoboldYoung = { weak = { "Force" } },
	FeralDrake = { weak = { "Heavy", "Storm" }, resists = { "Fire", "Sea" } }, -- proposed by the creatures thread
	BoulderMeadow = stone(), BoulderShore = stone(), BoulderMoor = stone(), BoulderForest = stone(), BoulderBasalt = stone(), BoulderYoung = stone(),
} :: { [string]: Beast }

B.Words = {
	Light = "light weapons", Medium = "medium weapons", Heavy = "heavy weapons",
	Fire = "fire", Storm = "storm", Sea = "sea and ice", Holy = "holy magic", Blood = "blood magic", Nature = "nature", Death = "death magic", Force = "force", Ash = "ash",
} :: { [string]: string }

-- the small and tiny ones share the row of the full grown
function B.of(creature: any): Beast?
	if type(creature) ~= "string" then return nil end
	return B.Of[creature] or B.Of[(creature:gsub("Small$", ""):gsub("Tiny$", ""))]
end
function B.mul(creature: string, class: string?, school: string?): number
	local b = B.of(creature)
	local kind = school or class
	if not (b and kind) then return 1 end
	if table.find(b.weak, kind) then return 1 + B.More end
	return b.resists and table.find(b.resists, kind) and 1 - B.Less or 1
end
function B.line(list: { string }?): string
	local out = {}
	for _, kind in ipairs(list or {}) do table.insert(out, B.Words[kind]) end
	return #out > 0 and table.concat(out, ", ") or "nothing"
end

return B
