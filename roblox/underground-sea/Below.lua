-- Purpose: the places and the light of the sea under the continent (static data).
-- Dependencies: none. Public: .Sea, .Top, .FallAt, .Islands, .Look, .SkyGui. A new island goes into Islands and appears in the F2 menu by itself.
return {
	Sea = -3000, -- height of its water
	Top = -1500, -- a camera below this is under the continent
	FallAt = -500, -- the height where the engine took fallen bodies before
	SkyGui = "SkyBodies", -- the suns and the moon are drawn on this ScreenGui
	Look = {
		Ambient = Color3.fromRGB(146, 169, 179), Exposure = 0.5, Shine = 0.12, -- seen in the game: enough to find your feet; the lamps do the rest
		Mist = Color3.fromRGB(9, 15, 19), FogEnd = 3000, Curtain = 3100, Lid = -1500, Floor = -3000, -- Curtain: how far off the mist closes the view
		Water = Color3.fromRGB(24, 44, 52), Far = Color3.fromRGB(13, 22, 27),
	},
	Core = { -- the hall of the core, 3,400 under the sea: its own light, and all of it stays loaded for whoever is in it
		Island = "CoreHall", Top = -4100, Sea = -6400,
		Look = {
			Ambient = Color3.fromRGB(195, 156, 122), Exposure = 0.55, Shine = 0.1,
			Mist = Color3.fromRGB(19, 12, 8), FogEnd = 9000, Curtain = 8900, Lid = -3250, Floor = -6400,
			Water = Color3.fromRGB(5, 5, 6), -- black: brown or red water reads as blood
		},
	},
	Air = { -- BelowAir: haze only behind the great shapes, the far air is near black
		Layers = 3, Bright = 5, Colour = Color3.fromRGB(62, 92, 104), Amber = Color3.fromRGB(255, 160, 80),
		Puff = "rbxasset://textures/particles/smoke_main.dds", Glint = "rbxasset://textures/particles/sparkles_main.dds", -- the engine's own pictures
		Strips = { 6, 9, 12, 16 }, StripFar = 900, -- lamp light on the water, by quality level; none farther off than this
		Haze = { -- at: the middle of the shape on the water; behind: how far beyond it; thick: 0 to 1; far: seen from no farther
			{ at = Vector3.new(1130, -3000, -2525), behind = 260, wide = 900, tall = 420, thick = 0.5, far = 1700 }, -- Halfway Rock
			{ at = Vector3.new(-5990, -3000, 3900), behind = 420, wide = 1500, tall = 480, thick = 0.45, far = 2000 }, -- Hearth Spur
			{ at = Vector3.new(-7360, -3000, -5130), behind = 260, wide = 800, tall = 330, thick = 0.45, far = 1600 }, -- Quiet Isle
			{ at = Vector3.new(5930, -3000, -1020), behind = 420, wide = 1400, tall = 430, thick = 0.45, far = 1900 }, -- Falls' Isle
			{ at = Vector3.new(7800, -3000, -2900), behind = 260, wide = 900, tall = 520, thick = 0.5, far = 1700 }, -- the Tether
			{ at = Vector3.new(12900, -3000, -600), behind = 320, wide = 1100, tall = 400, thick = 0.5, far = 1800 }, -- the Coil
			{ at = Vector3.new(10500, -3000, -5500), behind = 420, wide = 1400, tall = 520, thick = 0.45, far = 1900 }, -- Burning Shore
			{ at = Vector3.new(-1710, -3000, -6150), behind = 300, wide = 1000, tall = 760, thick = 0.55, far = 1800 }, -- the Bell Column
			{ at = Vector3.new(-13900, -3000, 3770), behind = 520, wide = 1700, tall = 300, thick = 0.5, far = 2000 }, -- the One Who Breathes
			{ at = Vector3.new(3600, -3000, -3000), behind = 240, wide = 800, tall = 260, thick = 0.5, far = 1500 }, -- the Lamp Field
			{ at = Vector3.new(-2200, -3000, -900), behind = 240, wide = 760, tall = 420, thick = 0.5, far = 1500 }, -- the Upright
			{ at = Vector3.new(-3900, -3000, 1200), behind = 260, wide = 900, tall = 380, thick = 0.5, far = 1600 }, -- the Giant's Tools
			{ at = Vector3.new(-5710, -3000, -2530), behind = 240, wide = 800, tall = 220, thick = 0.45, far = 1400 }, -- the Pale Banks
			{ at = Vector3.new(5100, -3000, 2600), behind = 240, wide = 800, tall = 240, thick = 0.45, far = 1400 }, -- the Drift Line
			{ at = Vector3.new(9770, -6400, 2260), behind = 1700, wide = 7600, tall = 3000, thick = 0.5, far = 9000, colour = Color3.fromRGB(120, 62, 28), core = true },
		},
		Falls = { At = Vector3.new(9770, -3000, 2260), Far = 7000, Drawn = 1500, Wide = 420, Thick = 0.55, Colour = Color3.fromRGB(84, 112, 120) }, -- the water that comes through the roof
		Core = { Middle = Vector3.new(9770, -6400, 2260), Glint = Color3.fromRGB(255, 128, 48) },
	},
	Rise = { Island = "BreathingWater", Depth = 150, Moves = 60, UpFor = 360, DownFor = 1980 }, -- the back: up every 40 minutes, for six
	Roof = {
		Height = -1560, -- the plane of the lights
		Tile = 2000, Reach = 3, -- the old still tiles, only for a device that can't make the moving lights
		TeethEvery = 1400, TeethReach = 4, TeethChance = 0.45, -- hanging rock: one in each square of this size, where chance allows
		KeepFree = 1100, -- none this near an island's middle
		Cold = Color3.fromRGB(150, 190, 215), Warm = Color3.fromRGB(255, 190, 120), Rock = Color3.fromRGB(16, 21, 24),
		Most = { 450, 900, 1350, 1800 }, Flares = { 24, 60, 90, 120 }, Rays = { 10, 20, 32, 44 }, Parts = { 6, 4, 3, 3 }, -- by quality level; Parts: a light is moved every so many frames
		Drawn = 700, -- how far off they are drawn, in their true direction and as big as they look: nearer than the fog
		Biggest = 0.0085, -- no light looks larger than this (its half, in radians), also right over your head
		Lowest = 0.085, -- none lower over the water than this (sine of the angle)
		See = 1.15, -- the smallest light, in studs at Drawn
		Fill = 0.3, FillFar = 60, -- the faint light they throw on faces and decks
		Shower = { Every = 41, Lasts = 6, Near = 220, Far = 620, High = 520 }, -- sparks that come loose and go out on the water
		Stars = {
			Most = 11000, Height = -1560, Cell = 400, PerCell = 54,
			Reach = { 11000, 7600, 5200, 3200 }, -- how far the great ones are seen, and the smaller kinds
			Great = 0.22, Size = { 3.5, 11, 15, 42 }, Warm = 0.045, Twinkle = { 0.5, 2.6 },
			Colours = { Color3.fromRGB(158, 206, 226), Color3.fromRGB(120, 190, 205), Color3.fromRGB(205, 226, 232), Color3.fromRGB(110, 160, 205) }, WarmColour = Color3.fromRGB(255, 190, 120),
			Threads = { Every = 1500, Reach = 4200, Chance = 0.42, Rows = { 6, 10 }, Apart = 30, Long = { 110, 700 }, Drop = 64, Size = 6 },
			Patch = { Cell = 800, Reach = 8000, Thick = 0.16 },
			Waves = { Long = 2600, Speed = 230, Strong = 0.75 },
			Rings = { Region = 12000, Every = 70, Lasts = 9, Speed = 400, Wide = 170, Strong = 1.1 },
			Shape = { Region = 12000, Every = 210, Speed = 150, Long = 3100, Wide = 330, Rim = 0.7, Lights = 110, Size = 13 },
		},
	},
	Calls = { -- rows of the F2 menu that are no island
		{ op = "back", title = "The One Who Breathes", text = "BACK UP OR DOWN, TAKES A MINUTE", button = "Move" },
		{ op = "thief:Stalk", title = "Stalk", text = "COMES FOR THE LAMP OF THE SHIP YOU STAND ON", button = "Call" }, -- [ElysiumThieves]
		{ op = "thief:Snuffer", title = "Snuffer", text = "THE SAME, ONLY ON A LONGSHIP OR A JAEGER", button = "Call" },
		{ op = "thief:next", title = "Lamp thief: go on", text = "ENDS ITS WAITING", button = "Next" },
		{ op = "thief:strike", title = "Lamp thief: strike", text = "WHOEVER STANDS IN ITS REACH", button = "Strike" },
		{ op = "thief:leave", title = "Lamp thief: send away", text = "THE LAMP COMES BACK", button = "Away" },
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
