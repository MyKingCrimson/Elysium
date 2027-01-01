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
	Fire = { -- low flames between the logs: under a pot they end at its foot. The engine thins all of it on weak devices, and CookScene by quality level
		Far = 250, Slack = 15, Look = 1, -- studs from the camera where flames and flicker stop, and only the lamp burns on; seconds between two looks
		up = 0.42, wide = 1.1, power = 2.4, warm = 0.35, -- studs over the ground; studs across; how strong the lamp is; 0 to 1 from the flame's colour to the hottest
		Flame = { texture = "rbxasset://textures/particles/fire_main.dds", rate = 24, life = { 0.4, 0.8 }, speed = { 0.9, 1.7 }, spread = 9, turn = 20, size = { { 0, 0.7 }, { 0.3, 0.9 }, { 1, 0.15 } }, clear = { { 0, 0.55 }, { 0.2, 0.15 }, { 0.7, 0.35 }, { 1, 1 } }, glow = 0.85, lit = 0 },
		Sparks = { texture = "rbxasset://textures/particles/sparkles_main.dds", rate = 5, life = { 1.1, 2.2 }, speed = { 1.4, 2.8 }, spread = 24, turn = 90, size = { { 0, 0.16 }, { 1, 0.05 } }, clear = { { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } }, glow = 1, lit = 0 },
		Smoke = { texture = "rbxasset://textures/particles/smoke_main.dds", rate = 1.6, life = { 3, 4.5 }, speed = { 1.5, 2 }, spread = 4, turn = 25, size = { { 0, 0.35 }, { 1, 1.5 } }, clear = { { 0, 1 }, { 0.2, 0.76 }, { 1, 1 } }, glow = 0, lit = 1 },
		Share = { [0] = 0.5, 0.75, 1, 1 }, -- of the flames and sparks by quality level; smoke only from level 2
		Flicker = { power = 0.22, every = 0.31, reach = 0.06, beat = 0.47 }, -- the lamp: how far down it goes and in how many seconds, the same for how far it shines; the two never meet
	},
	Hammer = 50, -- Camp Hammer: the wear that is left
	Edge = { more = 0.03, time = 1800, studs = 10 },
	Trophy = { less = 0.05, time = 3600, rest = 5, away = 5.6, step = 2, -- seconds of sitting by it; studs from the fire, behind whoever sits there; how much higher or lower the ground may be there
		Of = { -- what can hang there -> the kinds of creature it speaks of
			{ id = "AlphaWolfPelt", name = "wolves", kinds = { Wolf = true } },
			{ id = "GreatBearHeart", piece = "Heart", name = "bears", kinds = { Bear = true } },
			{ id = "MoonmarkedPelt", name = "moonmarked wolves", kinds = { MoonmarkedWolf = true } },
		},
	},
	Banner = { studs = 30, more = 1.2, time = 600 },
	Truce = { studs = 15, time = 180 },
	Set = { -- the carved pieces in ServerStorage.CampSet: studs; at: the middle of the piece from its own origin (the front of a camp is -Z, trophy and cloth hang at +Z)
		Campfire = { size = { 3.558, 0.774, 3.586 }, at = { 0.072, 0.294, 0.038 } },
		PotRack = { size = { 3.517, 5.655, 3.761 }, at = { -0.366, 2.676, 0.144 } },
		Spit = { size = { 5.021, 3.052, 0.792 }, at = { 0.152, 1.365, 0.012 } },
		TrophyPost = { size = { 3.255, 4.871, 0.976 }, at = { 0.953, 2.258, -0.034 } },
		Pelt = { size = { 2.01, 3.502, 0.562 }, at = { 1.328, 2.948, 0.214 } },
		Heart = { size = { 1.217, 2.408, 0.872 }, at = { 1.437, 3.508, 0.13 } },
		Banner = { size = { 2.684, 9.414, 0.89 }, at = { -0.008, 4.548, 0.01 } },
		BannerCloth = { size = { 2.298, 4.659, 0.633 }, at = { -0.002, 6.109, 0.26 } },
		Bowl = { size = { 0.852, 0.447, 0.854 }, at = { -0.002, -0.059, 0.001 } },
		Ladle = { size = { 0.41, 1.716, 0.402 }, at = { 0.007, 0.696, -0.001 } },
		Stew = { size = { 1.598, 0.166, 1.598 }, at = { 0, 0.028, -0.002 } },
	},
}
