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
			{ id = "GreatBearHeart", name = "bears", kinds = { Bear = true } },
			{ id = "MoonmarkedPelt", name = "moonmarked wolves", kinds = { MoonmarkedWolf = true } },
		},
	},
	Banner = { studs = 30, more = 1.2, time = 600 },
	Truce = { studs = 15, time = 180 },
}
