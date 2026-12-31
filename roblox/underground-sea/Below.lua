-- Purpose: the places and the light of the sea under the continent (static data).
-- Dependencies: none. Public: .Sea, .Top, .FallAt, .Islands, .Look, .SkyGui. A new island goes into Islands and appears in the F2 menu by itself.
return {
	Sea = -3000, -- height of its water
	Top = -1500, -- a camera below this is under the continent
	FallAt = -500, -- the height where the engine took fallen bodies before
	SkyGui = "SkyBodies", -- the suns and the moon are drawn on this ScreenGui
	Look = {
		Ambient = Color3.fromRGB(146, 169, 179), Exposure = 0.5, Shine = 0.12, -- seen in the game: enough to find your feet; the lamps do the rest
		Mist = Color3.fromRGB(24, 38, 45), FogEnd = 3000, Curtain = 3100, Lid = -1500, Floor = -3000, -- Curtain: how far off the mist closes the view
		Water = Color3.fromRGB(36, 58, 66), Far = Color3.fromRGB(30, 44, 50),
	},
	Core = { -- the hall of the core, 3,400 under the sea: its own light, and all of it stays loaded for whoever is in it
		Island = "CoreHall", Top = -4100, Sea = -6400,
		Look = {
			Ambient = Color3.fromRGB(195, 156, 122), Exposure = 0.55, Shine = 0.1,
			Mist = Color3.fromRGB(70, 42, 24), FogEnd = 9000, Curtain = 8900, Lid = -3250, Floor = -6400,
			Water = Color3.fromRGB(56, 37, 25),
		},
	},
	Rise = { Island = "BreathingWater", Depth = 150, Moves = 60, UpFor = 360, DownFor = 1980 }, -- the back: up every 40 minutes, for six
	Roof = {
		Height = -1560, -- the plane of the stars
		Tile = 2000, Reach = 2, -- one mesh covers this square; so many squares in each direction
		TeethEvery = 1400, TeethReach = 4, TeethChance = 0.45, -- hanging rock: one in each square of this size, where chance allows
		KeepFree = 1100, -- none this near an island's middle
		Cold = Color3.fromRGB(150, 190, 215), Warm = Color3.fromRGB(255, 190, 120), Rock = Color3.fromRGB(16, 21, 24),
	},
	Calls = { -- rows of the F2 menu that are no island
		{ op = "back", title = "The One Who Breathes", text = "BACK UP OR DOWN, TAKES A MINUTE", button = "Move" },
	},
	Islands = {
		{ name = "RopeHarbour", title = "Rope Harbour", arrive = Vector3.new(-12590.0, -2992.0, -2369.4), look = Vector3.new(-12570.2, -2992.0, -2374.9) },
		{ name = "HalfwayRock", title = "Halfway Rock", arrive = Vector3.new(948.0, -2995.6, -2463.0), look = Vector3.new(980.0, -2993.0, -2467.0) },
		{ name = "HearthSpur", title = "Hearth Spur", arrive = Vector3.new(-6030.0, -2995.8, 4190.0), look = Vector3.new(-6028.8, -2995.3, 4185.0) },
		{ name = "Spine", title = "The Spine", arrive = Vector3.new(-8427.7, -2995.0, 2116.6), look = Vector3.new(-8426.5, -2995.0, 2096.7) },
		{ name = "QuietIsle", title = "Quiet Isle", arrive = Vector3.new(-7456.0, -2997.4, -4980.0), look = Vector3.new(-7464.0, -2994.0, -5012.0) },
		{ name = "FallsIsle", title = "Falls' Isle", arrive = Vector3.new(5578.0, -2995.6, -982.0), look = Vector3.new(5630.0, -2995.4, -986.0) },
		{ name = "Tether", title = "The Tether", arrive = Vector3.new(7746.8, -2995.1, -2797.8), look = Vector3.new(7717.5, -2993.1, -2818.7) },
		{ name = "Coil", title = "The Coil", arrive = Vector3.new(13128.0, -2995.0, -410.0), look = Vector3.new(13050.0, -2995.0, -304.0) },
		{ name = "BurningShore", title = "Burning Shore", arrive = Vector3.new(10534.0, -2995.6, -5360.0), look = Vector3.new(10534.0, -2995.4, -5432.0) },
		{ name = "LongWall", title = "Long Wall's gap", arrive = Vector3.new(10077.4, -2995.0, 3372.6), look = Vector3.new(10060.1, -2995.0, 3370.8) },
		{ name = "BellColumn", title = "The Bell Column", arrive = Vector3.new(-1730.0, -2995.0, -6056.0), look = Vector3.new(-1727.0, -2994.8, -6068.0) },
		{ name = "BreathingWater", title = "The Breathing Water", arrive = Vector3.new(-13808.0, -2970.8, 3780.0), look = Vector3.new(-13824.0, -2969.0, 3798.0) },
		{ name = "LowRoof", title = "The Low Roof", arrive = Vector3.new(-9796.0, -2955.7, -4998.5), look = Vector3.new(-9797.0, -2955.7, -5004.0) },
		{ name = "LampField", title = "The Lamp Field", arrive = Vector3.new(3620.0, -2998.0, -2942.0), look = Vector3.new(3623.0, -2997.4, -2956.0) },
		{ name = "Upright", title = "The Upright", arrive = Vector3.new(-2102.0, -2994.0, -880.0), look = Vector3.new(-2116.0, -2989.0, -898.0) },
		{ name = "GiantsTools", title = "The Giant's Tools", arrive = Vector3.new(-4046.0, -2997.5, 1222.0), look = Vector3.new(-4034.0, -2996.4, 1210.0) },
		{ name = "PaleBanks", title = "The Pale Banks", arrive = Vector3.new(-5740.0, -2998.6, -2434.0), look = Vector3.new(-5732.0, -2997.6, -2460.0) },
		{ name = "DriftLine", title = "The Drift Line", arrive = Vector3.new(4885.0, -2998.9, 2645.0), look = Vector3.new(4922.0, -2998.9, 2631.0) },
		{ name = "CoreHall", title = "The Core's Hall", arrive = Vector3.new(7450.0, -6400.0, 3460.0), look = Vector3.new(9770.0, -6400.0, 2260.0), sea = -6400 }, -- no landing: one stands on a raft and looks
	},
}
