--!strict
-- Purpose: every number and colour of the school strikes drawn as whole combos (owner's yes to fire and storm, Dec 24): fire is a hunger, storm a delay, sea a weight, holy a drawing.
-- Dependencies: ElysiumTheme.
-- Public: rows by school, the shape of StrikeData.Schools.Rows; read through StrikeData.Schools.Combo by StrikeSchools and StrikeCombos. Every { [0] = ... } table is by quality level.

local Theme = require((script.Parent :: Instance):WaitForChild("ElysiumTheme")) :: any
local S = Theme.Strike

local BigFrom = 0.75 -- strength from which a hit is a power move (heavy, skill, finisher): the school shows its last act

return {
	fire = {
		Name = "Fire", Element = "FireHunger", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "FireStrikeLickA", "FireStrikeLickB", "FireStrikeGround" }, -- not uploaded = the older look of this school is drawn
		-- the plain white cut stays in the air and burns away like paper
		Cut = {
			Body = S.Cut:Lerp(S.FireHot, 0.35), Rim = S.FireHot, Linger = { 0.32, 0.38 }, Still = true, Width = 0.4, Emission = 0.6,
			Burn = { Paper = S.Cut:Lerp(S.FireHot, 0.35), Lip = S.FireHot, Hot = S.Fire, Char = S.FireDeep:Lerp(Theme.Color.Bg, 0.6), Grain = 5.3, LipWide = 0.26, CharWide = 0.34, Over = 0.6 }, -- Grain = how many holes along the cut; shares of a spot's life its glowing lip and its char last; the share of Linger after which the paper is gone and only the thin hot edge under the flames is left
		},
		Light = { Color = S.Fire:Lerp(S.FireHot, 0.6), Brightness = 1.7, Day = 0.6, Range = 16, Fade = 0.6 },
		Along = 0.95, Cap = { [0] = 1, 2, 3, 4 },
		Reach = { 1.7, 2.7, 4.1 }, Spread = { 0.6, 0.7, 1.15 }, -- studs the ground fire has eaten after the first hit, the next ones, a power move; seconds it takes
		Stone = 0.55, -- share of that on ground that is not grass, leaves or earth
		Send = { 0.35, 0.45, 1 }, -- strength told to the grass (below 0.7 it only singes)
		Rejoin = 4, -- a victim this many studs from the old fire starts a new one
		Spots = { [0] = 10, 18, 30, 42 }, Ring = 0.6, Apart = 0.55, -- places on the ground that can burn, the share of them spread evenly along the edge, studs between two
		Burn = { 0.5, 1 }, Again = { 0.42, 0.55 }, -- seconds a spot feeds flames, seconds between two of its flames
		Body = { [0] = 5, 9, 14, 19 }, Heat = { 0.8, 0.7, 1.1 }, Starve = 0.5, Cool = 1.3, -- flames per second on the victim at full heat; heat a hit adds; seconds after the last hit it starts to starve, heat lost per second then
		Own = 0.4, -- share of that on the player's own body
		CutFlames = { [0] = 5, 10, 16, 22 }, CutEmbers = { [0] = 0, 2, 4, 6 }, CutEarly = 0.85, CutSize = { 0.5, 1.4 }, CutFeed = 0.06, -- off the burning cut: how many, the share that catches behind the blade, how big they are, seconds the rest takes
		CutLong = 16, CutLap = 0.6, CutGap = { 0.18, 1.1 }, CutLean = { 0.25, 0.7 }, -- studs of cut that number is for; share of its size after which the next flame stands; how often there is a gap and its studs; how much a flame rises for each stud it is dragged back
		Tall = 0.25, Low = { 0.7, 1.15 }, Foot = 0.26, Clear = 2.2, -- seconds a power move's fire stands tall; size of the knee-high flames after that; where on its picture a flame meets the ground; studs round the striker that stay free
		Limbs = { "UpperTorso", "LowerTorso", "RightUpperArm", "LeftUpperArm", "UpperTorso", "Head" },
		Puffs = {
			LickS = { Asset = "FireStrikeLickA", Flipbook = 8, Velocity = true, Life = { 0.22, 0.34 }, Speed = { 1.5, 3 }, Spread = 12, Rise = 3, Drag = 2, Size = { 1.5, 1.2 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.5, Count = { [0] = 1, 1, 1, 1 } }, -- off the burning cut
			LickA = { Asset = "FireStrikeLickA", Flipbook = 8, Upright = true, Life = { 0.4, 0.55 }, Speed = { 0.4, 1.2 }, Spread = 15, Rise = 2, Drag = 1, Size = { 2.1, 2.3 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.4, Count = { [0] = 1, 1, 1, 1 } },
			LickB = { Asset = "FireStrikeLickB", Flipbook = 8, Upright = true, Life = { 0.42, 0.6 }, Speed = { 0.4, 1.2 }, Spread = 15, Rise = 2, Drag = 1, Size = { 2.6, 2.9 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.4, Count = { [0] = 1, 1, 1, 1 } },
			GroundS = { Asset = "FireStrikeLickA", Flipbook = 8, Upright = true, Life = { 0.5, 0.7 }, Speed = { 0, 0.2 }, Spread = 10, Size = { 1.9, 1.6 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.2, Count = { [0] = 1, 1, 1, 1 } },
			GroundL = { Asset = "FireStrikeLickB", Flipbook = 8, Upright = true, Life = { 0.3, 0.38 }, Speed = { 0, 0.2 }, Spread = 10, Size = { 4, 3 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.2, Count = { [0] = 1, 1, 1, 1 } },
			GroundFoot = { Asset = "FireStrikeLickA", Flipbook = 8, Upright = true, Life = { 0.4, 0.6 }, Speed = { 0, 0.2 }, Spread = 10, Size = { 1, 0.8 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.4, Count = { [0] = 0, 1, 1, 1 } },
			Bed = { Asset = "StrikeGlow", Life = { 0.5, 0.75 }, Speed = { 0, 0.2 }, Spread = 10, Size = { 1.8, 2.2 }, Alpha = { 0.8, 0.95 }, Emission = 0.6, Colors = { S.Fire }, ZOffset = 0.5, Count = { [0] = 0, 1, 1, 1 } }, -- a low glow at their feet
			Ember = { Asset = "StrikeGlow", Life = { 0.6, 1.3 }, Speed = { 2, 7 }, Spread = 70, Rise = 2, Drag = 1.6, Size = { 0.11, 0.02 }, Alpha = { 0, 0.4 }, Emission = 1, Bright = 2, Colors = { S.FireHot, S.Fire }, ZOffset = 1, Count = { [0] = 0, 2, 5, 8 } },
			Fly = { Asset = "StrikeGlow", Life = { 0.6, 1.2 }, Speed = { 1.5, 4 }, Spread = 30, Rise = 1, Drag = 1, Size = { 0.09, 0.02 }, Alpha = { 0, 0.4 }, Emission = 1, Bright = 2, Colors = { S.FireHot, S.Fire }, ZOffset = 1, Count = { [0] = 0, 0, 1, 1 } },
			Ash = { Asset = "StrikeGlow", Life = { 1.1, 1.9 }, Speed = { 0.7, 1.8 }, Spread = 25, Rise = 0.3, Size = { 0.1, 0.07 }, Alpha = { 0.2, 0.6 }, Emission = 0, Colors = { S.FireDeep:Lerp(Theme.Color.Bg, 0.75) }, ZOffset = 0.3, Count = { [0] = 0, 0, 1, 1 } },
		},
	},

	storm = {
		Name = "Storm", Element = "StormDelay", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Cut = { Body = S.Storm, Rim = S.StormCore, Linger = { 0.06, 0.08 }, Width = 0.28, Emission = 0.2 }, -- near silent
		Light = { Color = S.StormLight:Lerp(S.StormCore, 0.5), Brightness = 2, Range = 16, Fade = 0.24, Hard = 0.034, Rest = 0.5, Flash = true },
		Along = 1, Cap = { [0] = 1, 2, 3, 4 },
		Delay = { 0.13, 0.27 }, -- seconds from the hit to the bolt: quick, power move. Looks only: the damage is the server's and already done
		Send = { 0.35, 1 }, ChargeSize = 3.5, BoltSize = { 2, 4.5 },
		-- stones that lift while it waits
		Stones = { [0] = 0, 7, 12, 18 }, Stone = { 0.2, 0.75 }, Around = { 0.9, 3.6 }, Lift = { 2.4, 6 }, Fall = 120, Kick = 11, Rest = 0.7, -- edge length, studs from the victim, studs they rise, gravity, sideways push of a power bolt, seconds they lie before they fade
		StoneColor = Theme.Color.Fog:Lerp(S.Cut, 0.35), Material = Enum.Material.SmoothPlastic, -- the place's painted Slate and Rock turn them into black lumps
		-- faint threads that feel their way up before a power bolt
		Leaders = { [0] = 0, 2, 4, 6 }, LeaderAlpha = 0.45, LeaderWidth = 0.14, LeaderHigh = { 1.8, 3.8 },
		-- quick hit: blade to body, over the shoulder, into the ground
		Arc = { Life = 0.17, Width = { 0.55, 0.3 }, Reshape = 0.06, Rough = { 0.24, 0.2 } },
		-- power move: the bolt
		Sky = 24, Slant = { 1.2, 4 }, Bolt = { Life = 0.42, Width = { 1.15, 0.85 }, Uneven = 0.45, Splits = { [0] = 3, 4, 5, 5 }, Rough = { 0.1, 0.17, 0.24, 0.28, 0.28 }, Bead = 0.12, Beads = 5, Forks = { [0] = 0, 3, 5, 7 }, ForkLong = { 2.5, 6 }, ForkLife = 0.17, ForkWidth = 0.42 }, -- Uneven = its thinnest place, share of its width; Beads = pieces from one bead to the next while it cools
		Down = { [0] = 1, 2, 3, 3 }, -- arcs that run down the body into the ground
		Roots = { Count = { [0] = 0, 3, 5, 7 }, Long = 3.6, Width = { 0.42, 0.06 }, Life = 0.7 }, -- light in the cracks of the ground
		Glow = S.StormGlow, GlowDay = 0.15, GlowNight = 0.6, Core = S.StormCore, CoreShare = 0.32,
		Ring = { [0] = 0, 4, 6, 8 }, -- puffs of the dust ring
		Puffs = {
			Spark = { Asset = "Spark", Life = { 0.18, 0.4 }, Speed = { 5, 13 }, Spread = 75, Rise = -34, Size = { 0.12, 0.02 }, Alpha = { 0, 0.3 }, Emission = 1, Bright = 2, Velocity = true, Colors = { S.StormCore, S.Storm }, ZOffset = 1, Count = { [0] = 4, 8, 14, 20 } },
			Mote = { Asset = "StrikeGlow", Life = { 0.22, 0.4 }, Speed = { 4, 8 }, Spread = 4, Size = { 0.1, 0.03 }, Alpha = { 0.1, 0.6 }, Emission = 1, Bright = 2, Colors = { S.StormCore }, ZOffset = 0.5, Count = { [0] = 0, 0, 1, 1 } },
			Dust = { Asset = "Dust", Lit = true, Life = { 0.45, 0.75 }, Speed = { 8, 14 }, Spread = 12, Drag = 4, Rise = 1, Size = { 0.7, 2.3 }, Alpha = { 0.6, 0.85 }, Emission = 0, Colors = { Theme.Color.Fog }, ZOffset = 0, Count = { [0] = 0, 1, 2, 2 } },
		},
	},

	sea = {
		Name = "Sea", Element = "SeaWeight", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "SeaStrikeSkin" }, Mesh = "SeaStrikeSheet", -- a skinned sheet in ReplicatedStorage.StrikeAssets (models/strikefx/sea_sheet.py), 1,760 triangles
		Cut = { Body = S.SeaPale, Rim = S.SeaFoam, Linger = { 0.05, 0.06 }, Width = 0.32, Emission = 0.1 },
		Along = 1, Cap = { [0] = 1, 1, 2, 3 },
		Water = S.Sea:Lerp(S.SeaDeep, 0.6), Clear = 0.3, OwnClear = 0.5, WaveClear = 0.12, -- how see-through: on the leash, on the striker's or victim's own screen, as a wave
		-- the leash: one sheet on the path the blade has travelled, always late, outside the swing
		Outside = 1.4, Chase = { 34, 8 }, Late = 0.12, -- studs beyond the blade's path; it runs after the blade at this many studs per second, plus this for each stud it is behind; seconds it waits before it follows the next cut
		Long = { 7, 9.5 }, Wide = { 1.8, 2.7 }, Low = 1, High = 4.6, -- its length and width after the first hit and with all its water; never lower than this over the ground, never higher (heads stay clear)
		Spring = 330, Damp = 27, Ripple = 0.16, Swell = 0.34, Sag = 0.9, -- studs; the swell and the sinking tail only while it hangs between two cuts
		Drop = 0.9, -- a combo broken off this long lets its water fall
		-- the wave after a power move: run forward from the striker along the attack
		Gather = 0.1, Free = 0.46, Speed = 13.6, Start = 0.6, Short = 2.6, Wave = { 0.7, 1 }, Half = 2.7, Tall = 0.8, -- seconds after the hit it lets go of the blade, seconds it holds its shape, studs per second, how far short of the victim it starts, size with one hit's water and with all, half its width, share of the profile's height
		Profile = { { -3.4, 0.15 }, { -1.9, 0.6 }, { -0.8, 1.6 }, { -0.1, 2.9 }, { 0.5, 4.1 }, { 1.4, 4.9 }, { 2.4, 4.8 }, { 3.1, 4.1 }, { 3.2, 3.2 } }, -- forward, up: tail, back, crest, curling lip
		Gravity = 46, Rub = 1.8, Lie = 0.35, Sink = 0.5, -- after it breaks: fall, how fast the ground stops it, seconds it lies there, seconds it takes to sink in
		Send = { Strength = 1, Length = 9, Half = 2.7, Seconds = 0.6 },
		Lip = { Color = S.SeaFoam, Width = { 0.08, 0.2 }, Alpha = { Day = 0.55, Night = 0.2 }, Dim = { Day = 1, Night = 0.8 }, Wave = 0.5, Breaks = 2.3, From = 1, Over = 0.7, -- studs the crest and the streaks are drawn in front of the water's thickness
			Veins = { Side = { 1, 5 }, Out = { 0.45, 0.55 }, Width = { 0.15, 0.08 }, Long = { 1, 0.6 }, Alpha = 0.5, Breaks = { 1.7, 1.2 }, Slide = 5, Color = S.SeaPale:Lerp(S.Sea, 0.35) } }, -- at night only -- the pale rim that keeps it readable at night
		Card = { Element = "SeaCard", Cap = { [0] = 0, 2, 6, 10 }, From = 1, Film = S.SeaDeep, FilmAlpha = 0.6, FoamAlpha = 0.25, FoamNight = 0.5, Length = { 2.5, 5 }, Slide = 2.4, Seconds = 0.8, Lift = 0.06 }, Cards = { [0] = 0, 2, 3, 5 }, CardBack = 1.4,
		Patches = { -- the foam it leaves: one torn line, no two patches alike (equal ovals read as eyes)
			{ Side = 0.5, Ahead = 0, Long = 0.72, Wide = 0.95, Turn = 0.25, Seconds = 0.95, Slide = 2.4, Film = true },
			{ Side = -1.5, Ahead = 0.5, Long = 0.5, Wide = 0.8, Turn = -0.5, Seconds = 0.62, Slide = 2 },
			{ Side = 2, Ahead = -0.7, Long = 0.4, Wide = 1.1, Turn = 0.8, Seconds = 0.78, Slide = 1.5 },
			{ Side = -0.5, Ahead = 1.1, Long = 0.3, Wide = 1.3, Turn = 0.1, Seconds = 0.5, Slide = 2.8 },
			{ Side = -2.6, Ahead = -0.4, Long = 0.27, Wide = 1, Turn = -1, Seconds = 0.85, Slide = 1.2 },
		},
		Foam = S.SeaFoam, Torn = { [0] = 0, 1, 2, 4 }, -- places of the crest that throw foam, each 0.035 s
		Puffs = {
			Spray = { Asset = "SeaStrikeDrop", Life = { 0.3, 0.5 }, Speed = { 2, 6 }, Spread = 40, Rise = -34, Size = { 0.11, 0.03 }, Alpha = { 0.15, 0.7 }, Emission = 0, Velocity = true, Colors = { S.SeaFoam, S.SeaPale }, ZOffset = 0.2, Count = { [0] = 0, 1, 1, 2 } },
			Crown = { Asset = "SeaStrikeDrop", Life = { 0.4, 0.7 }, Speed = { 6, 14 }, Spread = 42, Rise = -36, Size = { 0.13, 0.03 }, Alpha = { 0.15, 0.75 }, Emission = 0, Velocity = true, Colors = { S.SeaFoam, S.SeaPale }, ZOffset = 0.3, Count = { [0] = 3, 5, 8, 11 } },
			Foam = { Asset = "SeaStrikeDrop", Life = { 0.12, 0.4 }, Speed = { 9, 15 }, Spread = 24, Rise = -30, Size = { 0.24, 0.03 }, Alpha = { 0.1, 0.75 }, Emission = 0, Velocity = true, Colors = { S.SeaFoam }, ZOffset = 0.4, Count = { [0] = 0, 1, 1, 2 } }, -- torn off the crest of the wave
			Mist = { Asset = "Dust", Lit = true, Life = { 0.5, 0.85 }, Speed = { 2, 6 }, Spread = 50, Drag = 2, Rise = -3, Size = { 0.8, 1.8 }, Alpha = { 0.72, 0.92 }, Emission = 0, Colors = { S.SeaPale }, ZOffset = 0, Count = { [0] = 0, 1, 1, 2 } },
		},
	},

	holy = {
		Name = "Holy", Element = "HolyDrawing", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "HolyStrikeWedge", "HolyStrikeStar" },
		Cut = { Body = S.HolyCore, Rim = S.Holy:Lerp(S.HolyLight, 0.6), Linger = { 0.16, 0.2 }, Still = true, Width = 0.4, Emission = 0.2 }, -- white with a gold edge (critic, Dec 24)
		Light = { Color = S.HolyLight:Lerp(S.HolyCore, 0.45), Brightness = 1.3, Range = 16, Fade = 1.05, Rise = 0.12 },
		Along = 1, Cap = { [0] = 1, 2, 3, 4 },
		-- the Wholeness sign (owner's pick for holy magic): four wedges round a star, in units of Size; head x, y, tail x, y
		Wedges = { { -0.86, 0.13, -0.12, 0.76 }, { 0.86, -0.13, 0.12, -0.76 }, { 0.13, 0.86, 0.76, 0.12 }, { -0.13, -0.86, -0.76, -0.12 } },
		Order = { 1, 3, 2, 4 }, -- they go out in this order, the star last
		Size = 3.1, Up = 4.9, Behind = 1.1, Turn = 45, Print = 4.2, WedgeWide = 0.34, StarWide = 0.66, -- studs: half its size, its middle over the victim's middle (critic: clear of the head), behind the victim; degrees between the attack and its face; half size of its print on the ground
		Moved = 5, -- a victim further than this from the sign gets a new one
		Line = S.Holy, Bright = S.HolyCore, Press = 0.07, White = 0.18, Late = 0.05, -- seconds a line takes to be drawn, shines white, and between two lines drawn at once
		Glow = { Day = 0.12, Night = 1 }, Lit = { Day = 0.05, Night = 0.12 }, Quiet = 0.3, Shade = Theme.Color.Bg, ShadeAlpha = { Day = 0.15, Night = 0.8 }, -- how much it is light or paint, transparency while it stands, how far it dims in the held breath, the dark edge under it by day
		PrintAlpha = 0.82, PrintLit = 0.2,
		Broken = 0.9, Out = 0.4, -- a combo broken off this long lets go of the sign, within this many seconds
		Hold = 0.36, After = 0.62, Each = 0.13, Fade = 0.16, -- held breath after the last hit; then the light: seconds until the lines go out, one after another
		Shafts = { { Side = 0.1, Strength = 1, Width = 2.6 }, { Side = -1.55, Strength = 0.55, Width = 1.2 }, { Side = 1.85, Strength = 0.48, Width = 1 }, { Side = -3.1, Strength = 0.3, Width = 0.75 }, { Side = 3, Strength = 0.26, Width = 0.65 } },
		Count = { [0] = 1, 3, 5, 5 }, High = 24, Fall = 0.11, Stay = 0.55, Leave = 0.5, Shaft = S.Holy:Lerp(S.HolyLight, 0.3), Power = { Day = 0.5, Night = 0.42 }, Added = 0.12, -- by day mostly paint: added light over a pale sky ends white
		Send = { Strength = 1, Size = 4, Seconds = 0.8 },
		Puffs = {
			Mote = { Asset = "StrikeGlow", Life = { 0.9, 1.5 }, Speed = { 0.6, 2 }, Spread = 20, Rise = 1.5, Size = { 0.12, 0.04 }, Alpha = { 0.1, 0.7 }, Emission = 1, Bright = 2, Colors = { S.HolyCore, S.Holy }, ZOffset = 0.3, Count = { [0] = 0, 0, 1, 2 } },
		},
	},
}
