--!strict
-- Purpose: every number of camps, and of the cards that need one.
-- Dependencies: none.
-- Public API: the table itself.

return {
	Hold = 0.8, -- seconds the crouch key is held, while you sit, to light a fire
	Price = { id = "Coal", n = 1, name = "a piece of coal" },
	Every = 15, -- seconds between two fires of one player
	Ahead = 4, -- studs in front of whoever sits
	Apart = 30, Clear = 14, -- studs to the next camp; to a door, an anvil or anything else with a prompt
	Steep = 0.75, -- how level the ground must be (1: flat)
	Most = 30, -- fires at once on one server: then the oldest without anybody goes out
	Alone = 120, Look = 5, Keep = 60, -- seconds a fire burns with nobody within Keep studs; seconds between two looks
	Warm = { studs = 12, more = 1.5 }, -- sitting this near heals so many times as fast
	Light = 24, -- studs, for the lamp and for who counts as standing in the light
	Hammer = 50, -- Camp Hammer: the wear that is left
	Edge = { more = 0.03, time = 1800, studs = 10 },
	Trophy = { less = 0.05, time = 3600, rest = 5, -- seconds of sitting by it
		Of = { -- what can hang there -> the kinds of creature it speaks of
			{ id = "AlphaWolfPelt", name = "wolves", kinds = { Wolf = true } },
			{ id = "GreatBearHeart", piece = "Heart", name = "bears", kinds = { Bear = true } },
			{ id = "MoonmarkedPelt", name = "moonmarked wolves", kinds = { MoonmarkedWolf = true } },
		},
	},
	Banner = { studs = 30, more = 1.2, time = 600 },
	Truce = { studs = 15, time = 180 },
	Set = { -- the carved pieces in ServerStorage.CampSet: studs; at: the middle of the piece from its own origin (the front of a camp is -Z, trophy and cloth hang at +Z)
		Campfire = { size = { 3.503, 0.769, 3.532 }, at = { 0.056, 0.291, 0.028 } },
		PotRack = { size = { 3.517, 5.655, 3.761 }, at = { -0.366, 2.676, 0.144 } },
		Spit = { size = { 5.021, 2.776, 0.606 }, at = { 0.152, 1.276, 0.027 } },
		TrophyPost = { size = { 1.842, 4.969, 0.89 }, at = { -0.019, 2.312, 0.01 } },
		Pelt = { size = { 1.511, 2.281, 0.364 }, at = { -0.017, 3.123, 0.191 } },
		Heart = { size = { 0.915, 1.683, 0.655 }, at = { 0.008, 3.418, 0.223 } },
		Banner = { size = { 2.684, 9.414, 0.89 }, at = { -0.008, 4.548, 0.01 } },
		BannerCloth = { size = { 2.298, 4.659, 0.633 }, at = { -0.002, 6.109, 0.26 } },
		Bowl = { size = { 0.852, 0.447, 0.854 }, at = { -0.002, -0.059, 0.001 } },
		Ladle = { size = { 0.41, 1.716, 0.402 }, at = { 0.007, 0.696, -0.001 } },
	},
}
