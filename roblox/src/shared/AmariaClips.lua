--!strict
-- Purpose: the movements of Amaria's corrupted people. The text of one of them is only read once the first of its kind and stage is seen.
-- Dependencies: CreatureClips, AmariaText<Kind><Stage>. Made by tools/amaria/mkclips.py; do not edit.
-- Public: of(who) -> { book, frames[clip], walk, fades }: walk = studs a second at which the clip Walk was made; fades[part] = seconds into the clip Die from and to which that part goes (Body: what has no name of its own). 60 pictures a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

type Info = { names: { string }, frames: { [string]: number }, walk: number, fades: { [string]: { number } } }
local INFO: { [string]: Info } = {
	Known1 = {
		names = { "Hips", "Chest", "FlapR", "HemR", "HeadR", "FlapL", "HemL", "HeadL", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Tail", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 324, Strike = 191, Hit = 44, Die = 129, Walk = 66 }, walk = 4,
		fades = { Body = { 1.25, 2.15 } },
	},
	Known2 = {
		names = { "Hips", "Chest", "FlapR", "HemR", "HeadR", "FlapL", "HemL", "HeadL", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Tail", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 324, Strike = 212, Hit = 49, Die = 143, Walk = 79 }, walk = 4.4,
		fades = { Body = { 1.48, 2.38 } },
	},
	Known3 = {
		names = { "Hips", "Chest", "FlapR", "HemR", "HeadR", "FlapL", "HemL", "HeadL", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Tail", "BHips", "BChest", "BFlapR", "BHemR", "BHeadR", "BFlapL", "BHemL", "BHeadL", "BTail" },
		frames = { Idle = 324, Strike = 238, Hit = 55, Die = 226, Walk = 106 }, walk = 3.2,
		fades = { Body = { 1.98, 2.53 }, B = { 2.97, 3.77 } },
	},
	Known4 = {
		names = { "Hips", "Chest", "FlapR", "HemR", "HeadR", "FlapL", "HemL", "HeadL", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Tail", "BHips", "BChest", "BFlapR", "BHemR", "BHeadR", "BFlapL", "BHemL", "BHeadL", "BTail", "CHips", "CChest", "CFlapR", "CHemR", "CHeadR", "CFlapL", "CHemL", "CHeadL", "CTail", "SeedChest", "SeedHead", "SeedArmR", "SeedLegR", "SeedArmL", "SeedLegL", "CShutR", "CShutL" },
		frames = { Idle = 360, Walk = 132, Strike = 258, Hit = 60, Die = 444 }, walk = 3.2,
		fades = { Body = { 2.15, 2.75 }, B = { 3.35, 3.9 }, C = { 6.7, 7.35 }, Child = { 0.9, 0.92 } },
	},
	Seen1 = {
		names = { "Hips", "Chest", "Neck", "Head", "DarkChest", "DarkHead", "ArmR", "ForeR", "HandR", "DarkForeR", "DarkArmR", "ArmL", "ForeL", "HandL", "DarkForeL", "DarkArmL", "SkirtF", "SkirtB", "SkirtR", "SkirtL", "LegR", "LegL" },
		frames = { Idle = 378, Strike = 150, Hit = 44, Die = 311, Walk = 69 }, walk = 4,
		fades = { Body = { 3.48, 4.96 }, Strands = { 2.44, 3.4 } },
	},
	Seen2 = {
		names = { "Hips", "Chest", "Neck", "Head", "DarkChest", "DarkHead", "ArmR", "ForeR", "HandR", "DarkForeR", "DarkArmR", "ArmL", "ForeL", "HandL", "DarkForeL", "DarkArmL", "Pull2_1", "Pull2_2", "Pull2_3", "SkirtF", "SkirtB", "SkirtR", "SkirtL", "LegR", "LegL" },
		frames = { Idle = 378, Strike = 168, Hit = 49, Die = 344, Walk = 83 }, walk = 4,
		fades = { Body = { 3.85, 5.49 }, Strands = { 2.71, 3.77 } },
	},
	Seen3 = {
		names = { "Hips", "Chest", "Neck", "Head", "DarkChest", "DarkHead", "ArmR", "ForeR", "HandR", "DarkForeR", "DarkArmR", "ArmL", "ForeL", "HandL", "DarkForeL", "DarkArmL", "Pull1_1", "Pull1_2", "Pull1_3", "Pull2_1", "Pull2_2", "Pull2_3", "Pull6_1", "Pull6_2", "Pull6_3", "SkirtF", "SkirtB", "SkirtR", "SkirtL" },
		frames = { Idle = 378, Strike = 221, Hit = 55, Die = 386, Walk = 110 }, walk = 3,
		fades = { Body = { 4.32, 6.16 }, Strands = { 3.04, 4.23 } },
	},
	Seen4 = {
		names = { "Hips", "Chest", "Neck", "Head", "DarkChest", "DarkHead", "ArmR", "ForeR", "HandR", "DarkForeR", "DarkArmR", "ArmL", "ForeL", "HandL", "DarkForeL", "DarkArmL", "Pull1_1", "Pull1_2", "Pull1_3", "Pull2_1", "Pull2_2", "Pull2_3", "Pull3_1", "Pull3_2", "Pull3_3", "Pull4_1", "Pull4_2", "Pull4_3", "Pull5_1", "Pull5_2", "Pull5_3", "Pull6_1", "Pull6_2", "Pull6_3", "SkirtF", "SkirtB", "SkirtR", "SkirtL" },
		frames = { Idle = 420, Walk = 138, Strike = 240, Hit = 60, Die = 420 }, walk = 2.61,
		fades = { Body = { 4.7, 6.7 }, Strands = { 3.3, 4.6 } },
	},
	Held1 = {
		names = { "BodyA", "HeadA", "ArmA", "LegRA", "LegLA", "BodyB", "HeadB", "ArmB", "LegRB", "LegLB" },
		frames = { Idle = 360, Walk = 69, Strike = 156, Hit = 48, Die = 264 }, walk = 4,
		fades = { Body = { 2.8, 4.4 } },
	},
	Held2 = {
		names = { "P1", "P2", "P3", "P4", "P5" },
		frames = { Idle = 360, Walk = 78, Strike = 174, Hit = 48, Die = 276 }, walk = 3.2,
		fades = { Body = { 2.8, 4.4 } },
	},
	Held3 = {
		names = { "Hips", "Chest", "Top", "ArmR", "ForeR", "ArmL", "ForeL", "LegR", "ShinR", "LegL", "ShinL" },
		frames = { Idle = 378, Strike = 215, Hit = 55, Die = 353, Walk = 96 }, walk = 2.44,
		fades = { Edge = { 2.76, 3.59 }, Body = { 3.22, 4.14 } },
	},
	Held4 = {
		names = { "Hips", "Chest", "Top", "ArmR", "ForeR", "ArmL", "ForeL", "LegR", "ShinR", "LegL", "ShinL" },
		frames = { Idle = 420, Walk = 156, Strike = 234, Hit = 60, Die = 384 }, walk = 2.73,
		fades = { Edge = { 3, 3.9 }, Body = { 3.5, 4.5 }, Two = { 5.4, 6.2 } },
	},
	Back1 = {
		names = { "Hips", "Chest", "Head", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "HerHead", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 360, Walk = 60, Strike = 150, Hit = 48, Die = 252 }, walk = 4.4,
		fades = { Body = { 3.4, 4.2 }, Lost = { 0.9, 1.5 }, Coat = { 1.2, 2.2 } },
	},
	Back2 = {
		names = { "Hips", "Chest", "Head", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Her1", "Her2", "HerChest", "HerNeck", "HerHead", "HerArmR", "HerForeR", "HerLowR", "HerHandR", "HerArmL", "HerForeL", "HerLowL", "HerHandL", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 360, Walk = 66, Strike = 168, Hit = 48, Die = 252 }, walk = 4,
		fades = { Body = { 3.4, 4.2 }, Lost = { 0.9, 1.5 }, Coat = { 1.2, 2.2 } },
	},
	Back3 = {
		names = { "Hips", "Chest", "Head", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Her1", "Her2", "Her3", "Her4", "Her5", "HerChest", "HerNeck", "HerHead", "HerArmR", "HerForeR", "HerLowR", "HerHandR", "HerArmL", "HerForeL", "HerLowL", "HerHandL", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 360, Walk = 78, Strike = 186, Hit = 48, Die = 252 }, walk = 3.6,
		fades = { Body = { 3.4, 4.2 }, Lost = { 0.9, 1.5 }, Coat = { 1.2, 2.2 } },
	},
	Back4 = {
		names = { "Hips", "Chest", "Head", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Her1", "Her2", "Her3", "Her4", "Her5", "Her6", "Her7", "Her8", "HerChest", "HerNeck", "HerHead", "HerArmR", "HerForeR", "HerLowR", "HerHandR", "HerArmL", "HerForeL", "HerLowL", "HerHandL", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 360, Rest = 480, Rise = 168, Walk = 144, Strike = 216, Hit = 60, Die = 336 }, walk = 4.17,
		fades = { Body = { 5, 5.6 }, Lost = { 1.05, 1.65 }, Coat = { 4.6, 5.6 } },
	},
}

local AmariaClips = {}
local open: { [string]: any } = {}

function AmariaClips.of(who: string): any
	local found = open[who]
	if not found then
		local info = INFO[who]
		found = { book = CLIPS.open(info.names, require(ReplicatedStorage:WaitForChild("AmariaText" .. who)) :: any), frames = info.frames, walk = info.walk, fades = info.fades }
		open[who] = found
	end
	return found
end

return AmariaClips
