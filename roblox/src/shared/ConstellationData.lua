--!strict
-- ConstellationData: the named star figures of Elysium's night sky (static data, no logic).
-- Dependencies: none.
-- API: Data.List = { { Name, Of, Season, Dec, Stars = { {dx, dy, size} }, Lines = { {i, j} } } }.
--
-- Season: 1 spring, 2 summer, 3 autumn, 4 winter = the season in which the
-- figure stands highest at midnight; 0 = it circles the pole and never sets.
-- Dec: degrees above the suns' path (0 = follows the path of the red giant).
-- Stars: offsets in degrees from the figure's centre (dx towards the east,
-- dy towards the pole) and a size 1 (faint) to 3 (bright).
-- The figures are the signs the atlas gives the gods (deities.symbol).

local Data = {}

Data.List = {
	{
		Name = "The Absence", Of = "The Creator", Season = 0, Dec = 89,
		-- a ring of faint stars round an empty pole: the place where a star should be
		Stars = { { 0, 9, 2 }, { 7, 5.6, 1 }, { 8.8, -2, 1 }, { 3.9, -8.1, 2 }, { -3.9, -8.1, 1 }, { -8.8, -2, 1 }, { -7, 5.6, 2 } },
		Lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 }, { 7, 1 } },
	},
	{
		Name = "The Root-Shrine", Of = "Aranyi", Season = 1, Dec = 24,
		Stars = { { 0, -8, 3 }, { 0, -1, 2 }, { 0, 6, 2 }, { -6, 11, 2 }, { 6, 11, 1 }, { -5, -13, 1 }, { 5, -13, 2 } },
		Lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 3, 5 }, { 1, 6 }, { 1, 7 } },
	},
	{
		Name = "The Pressed Coin", Of = "The Warden of the Way", Season = 1, Dec = -6,
		Stars = { { 0, 7, 2 }, { 6, 3.5, 1 }, { 6, -3.5, 2 }, { 0, -7, 2 }, { -6, -3.5, 1 }, { -6, 3.5, 2 }, { 0, 0, 3 }, { 2.5, -13, 1 }, { -1, -19, 1 } },
		Lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 1 }, { 4, 8 }, { 8, 9 } },
	},
	{
		Name = "The Open Flame", Of = "Agni", Season = 2, Dec = 28,
		Stars = { { 0, 12, 2 }, { -4, 4, 1 }, { -6, -4, 2 }, { 0, -9, 3 }, { 6, -4, 2 }, { 4, 4, 1 }, { 0, 0, 2 } },
		Lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 1 }, { 4, 7 } },
	},
	{
		Name = "The Leviathan", Of = "Thalasys", Season = 2, Dec = -8,
		Stars = { { -19, -4, 2 }, { -12, 2, 1 }, { -6, 5, 2 }, { 0, 2, 2 }, { 6, -3, 1 }, { 12, -2, 2 }, { 17, 4, 3 }, { 21, 8, 1 }, { 22, 1, 1 } },
		Lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 }, { 7, 8 }, { 7, 9 } },
	},
	{
		Name = "The Throne", Of = "Asthopholes", Season = 3, Dec = 30,
		Stars = { { -5, -9, 1 }, { 6, -9, 1 }, { -5, 0, 2 }, { 6, 0, 2 }, { -5, 12, 3 }, { 1, 13, 2 } },
		Lines = { { 1, 3 }, { 2, 4 }, { 3, 4 }, { 3, 5 }, { 5, 6 } },
	},
	{
		Name = "The Wolf", Of = "Vargos", Season = 3, Dec = -4,
		Stars = { { -11, 1, 1 }, { -4, 2, 2 }, { 3, 3, 2 }, { 8, 8, 1 }, { 10, 3, 3 }, { 14, 0, 2 }, { 2, -6, 1 }, { -5, -6, 1 } },
		Lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 3, 5 }, { 3, 7 }, { 2, 8 } },
	},
	{
		Name = "The Splitting Sky", Of = "Hadad", Season = 4, Dec = 26,
		Stars = { { -3, 14, 2 }, { 2, 7, 2 }, { -2, 4, 1 }, { 3, -3, 3 }, { -1, -6, 1 }, { 1, -13, 2 }, { 8, -9, 1 } },
		Lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 4, 7 } },
	},
	{
		Name = "The Sundered Comet", Of = "The Hatching", Season = 4, Dec = -6,
		Stars = { { -15, -6, 1 }, { -8, -3, 1 }, { -2, 0, 2 }, { 5, 5, 2 }, { 10, 9, 3 }, { 5, -3, 2 }, { 11, -6, 3 } },
		Lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 3, 6 }, { 6, 7 } },
	},
}

return Data
