--!strict
-- Purpose: the feral Drake's row for CreatureData.Kinds, and the numbers only he has: who may lead, his breaths, the clips of his moves.
-- Dependencies: none.
-- Public: Kind, Leads[lead], Breaths[attack], Clips, Stride, ArcSeconds.
--
-- He ate four rivals. One of them leads at a time: its colour burns in his chest and in the eyes on his wings, its tail stands up, and its breath is his.
local DrakeData = {}

DrakeData.Kind = {
	name = "Feral Drake", desc = "He ate four rivals, and they take turns to lead him. Watch the eyes on his wings: they tell whose breath comes next.",
	mind = "Drake", body = "Drake",
	health = 3200, speed = 11, stroll = 6.6, notice = 130, giveUp = 260,
	root = Vector3.new(14, 10, 44), float = 6, turn = 0.8, room = 95, wide = 100, remains = 6, fades = 4,
	bodies = { -- his feet, his hanging neck and chest, and where the tails begin: what a blade can reach
		{ from = Vector3.new(-9.5, 0.8, -20), to = Vector3.new(-9, 10, -16), radius = 3 }, { from = Vector3.new(9.5, 0.8, -20), to = Vector3.new(9, 10, -16), radius = 3 },
		{ from = Vector3.new(-7, 0.8, 9), to = Vector3.new(-6, 9, 13), radius = 2.8 }, { from = Vector3.new(7, 0.8, 9), to = Vector3.new(6, 9, 13), radius = 2.8 },
		{ from = Vector3.new(0, 11, -26), to = Vector3.new(0, 7, -42), radius = 3.6 },
		{ from = Vector3.new(0, 11, -16), to = Vector3.new(0, 11, 12), radius = 5 },
		{ from = Vector3.new(0, 9, 20), to = Vector3.new(0, 7, 48), radius = 3 },
	},
	attacks = {
		Charge = { kind = "heavy", damage = 34, poise = 70, knockback = 50, reach = { 16, 116 }, rest = { 1.2, 2.2 }, armor = true },
		Sweep = { kind = "heavy", damage = 26, poise = 55, knockback = 42, reach = { 34, 88 }, rest = { 1, 1.8 }, armor = true },
		Fire = { kind = "heavy", damage = 30, poise = 45, reach = { 50, 84 }, rest = { 1.4, 2.4 }, armor = true },
		Cold = { kind = "heavy", damage = 22, poise = 60, reach = { 40, 70 }, rest = { 1.4, 2.4 }, armor = true },
	},
	own = {
		Alert = 1.6, Engage = 105, Roam = 90, Dash = { 30, 70 }, Pause = { 3, 7 }, -- seconds; studs; studs from home, studs, seconds
		Turns = { 3, 4 }, -- attacks before another rival takes over: least, most
		Shift = 1.8, Roar = 4.05, Flinch = 1.95, -- seconds, the length of the clips
		Hurt = 0.09, -- the share of his health that has to go before he flinches
		-- how far round to his left somebody may stand, in radians (to his right is less than 0): from, to. His tail comes from behind on his right and
		-- ends before him: his left side is the safe one. tools/drake/run.py LUAU map draws where each attack hurts
		Sides = { Charge = { -0.1, 0.1 }, Sweep = { -2.7, -0.2 }, Fire = { -0.35, 0.35 }, Cold = { -0.35, 0.35 } },
		Faces = 0.5, -- so nearly he has to look at you before he roars
		Wall = 8, -- studs over the ground at which he looks whether the way is free
	},
}

-- green and ochre wait for their own colours, breath and movement
DrakeData.Order = { "Red", "Blue" }
DrakeData.Leads = {
	Red = { color = Color3.fromRGB(242, 82, 16), breath = "Fire" },
	Blue = { color = Color3.fromRGB(96, 190, 235), breath = "Cold" },
}

DrakeData.Eyes = Color3.fromRGB(240, 150, 60) -- his own two

-- from, to: seconds into the clip; reach and wide (half the width where it lands): studs, for what is seen and for what wounds; warm: seconds into the clip at which his chest begins to light up;
-- aside: radians he turns to the left of whom he means, because this breath leaves his mouth to the right of him
DrakeData.Breaths = {
	Fire = { kind = "fire", from = 1.52, to = 3.65, reach = 45, wide = 6, warm = 0.3 },
	Cold = { kind = "frost", from = 0.8, to = 2.75, reach = 45, wide = 8, warm = 0, aside = math.rad(10) },
}

DrakeData.Clips = { Roar = "Roar", Charge = "Charge", Sweep = "Sweep", Fire = "Fire", Cold = "Cold", Shift = "Shift", Flinch = "Flinch" }
DrakeData.Stride = 17.85 -- studs he walks in one turn of the clip Walk
DrakeData.ArcSeconds = 0.55 -- so long before the tail comes the snow trembles where it will pass

return DrakeData
