--!strict
-- Purpose: every number and colour of the school strikes drawn as whole combos (owner's yes to fire and storm, Dec 24): fire is a hunger, storm a delay, sea a weight, holy a drawing.
-- Dependencies: ElysiumTheme.
-- Public: rows by school, the shape of StrikeData.Schools.Rows; read through StrikeData.Schools.Combo by StrikeSchools and StrikeCombos. Every { [0] = ... } table is by quality level.

local Theme = require((script.Parent :: Instance):WaitForChild("ElysiumTheme")) :: any
local S = Theme.Strike

local DEEP = S.StormLight:Lerp(Theme.Color.Bg, 0.72) -- the dark violet of a storm cloud: what the white stands out from
local DUST = Theme.Color.Fog:Lerp(S.Cut, 0.7)
local WHITE = Color3.new(1, 1, 1) -- a picture in its own colours
local SOOT = Theme.Color.Fog:Lerp(Theme.Color.Bg, 0.72)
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

	-- The fire as a heavy strike (owner, Dec 30: "the same treatment for all other strikes"): StrikeFire draws it.
	fireHeavy = {
		Name = "Fire", Element = "FireHeavy", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "FireTongue", "FireBurst", "FireBand", "FireRim", "FireChar", "FireVeins", "FireRope", "StormSmoke" },
		Cut = { Body = S.FireCore, Rim = S.FireHot, Linger = { 0.14, 0.18 }, Width = 0.34, Emission = 0.5 },
		Light = { Color = S.Fire:Lerp(S.FireHot, 0.55), Brightness = 3, Day = 0.7, Range = 24, Fade = 0.7 },
		Along = 1, Cap = { [0] = 1, 2, 3, 4 }, -- fires at once
		ShadeTint = S.FireDeep:Lerp(Theme.Color.Bg, 0.75),
		-- the flames the cut drags behind it: two sheets that run back at their own pace, so that it burns while it hangs there
		Wake = {
			Element = "FireWake", Cap = { [0] = 0, 2, 4, 6 }, Pieces = { [0] = 0, 8, 12, 16 }, Piece = 1.1, Picture = 9, Life = 0.2, Swell = 0.25, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8,
			Layers = {
				{ Picture = "FireBand", Tint = S.Fire, Emission = 0.1, Night = 0.5, Wide = 3.1, Out = 0.05, Alpha = 0.1, Ends = 1, Z = -0.1, Flow = 0.9, From = 1 },
				{ Picture = "FireBand", Tint = WHITE, Emission = 0.15, Night = 0.4, Wide = 2.2, Out = 0.12, Alpha = 0, Ends = 0.8, Z = 0.1, Flow = 1.7 },
			},
		},
		Shed = { First = 3, Apart = { 0.9, 2.4 }, Count = { [0] = 2, 4, 6, 8 }, Last = { [0] = 0, 2, 4, 5 } }, -- flames that come loose from the cut, and those it breaks up into
		-- the hit
		HitSize = { 0.8, 0.95, 1.15 }, Driven = { [0] = 1, 2, 3, 4 },
		Gash = { Tint = S.FireHot, Emission = 0.5, Bright = 1.7, Long = 3, Wide = 1.15, Life = 0.14, Holds = 0.034 },
		Pool = { Tint = S.Fire:Lerp(S.FireHot, 0.2), Emission = 0.8, Bright = 0.7, Alpha = 0.62, Size = { 4.5, 5.5, 7, 15 } }, -- light on the grass
		Wound = { Most = 3, Long = 0.95, Wide = 0.3, Tint = S.FireHot, Char = S.FireDeep:Lerp(Theme.Color.Bg, 0.85), Emission = 0.8, Bright = 2.2, Glows = 0.9, Cools = 1.6 },
		Limbs = { "UpperTorso", "LowerTorso", "RightUpperArm", "LeftUpperArm", "RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg", "UpperTorso", "RightLowerArm", "LeftLowerArm" },
		Eats = 2.4, Body = { [0] = 6, 12, 18, 24 }, Own = 0.4, OwnSize = 0.6, Heat = { 0.6, 0.8, 1 }, Starve = 1, Cool = 0.75, Feast = 1.35, -- studs per second it eats from a wound over the body; flames per second there at full heat; seconds after the last hit it starts to starve
		-- nobody controls it: flames that leap from the wound, catch where they land and run on; its own wind
		Gust = { Every = { 0.16, 0.5 }, Force = { 6, 17 }, Calm = 0.25 },
		Leap = {
			Most = { [0] = 1, 3, 5, 7 }, Pieces = { [0] = 4, 5, 6, 7 }, PerHit = { [0] = 1, 1, 2, 3 }, Tint = WHITE, Day = 0.12, Night = 0.3, Bright = 1, Head = 1.5, Z = 0.2,
			Wide = 2.7, Picture = 7.5, Flow = 1.6, Writhe = 0.85, Lets = 0.38, Drags = 0.55, -- studs one length of the picture covers; how far it swings on its way; share of the flight after which its tail lets go, share it needs longer than the head
			Out = { 4.5, 7 }, High = { 4.2, 6.2 }, Big = 1.3, After = 0.07, Flight = { 0.26, 0.34 }, Hush = 0.25, Skip = { 2, 4 }, Again = 0.4, Shuns = 0.25, -- studs it leaps after a hit, how high; seconds after the hit and in the air, how much of the rest burns meanwhile; its second leap, how likely that is; it never goes toward the one who struck
		},
		-- how the flames break loose after a power move, in this order: when, how far, how high; Breaks = share of its flight at which it tears in the air
		Loose = { [0] = 2, 3, 4, 6 },
		Ways = {
			{ At = 0.02, Size = 1.25, Out = { 9, 12 }, High = { 3.8, 4.8 }, Again = 2, Slow = 1.3 },
			{ At = 0.24, Size = 1.15, Out = { 5.5, 7 }, High = { 8.5, 10 }, Again = 1, Slow = 1.7 },
			{ At = 0.4, Size = 1.05, Out = { 8, 10 }, High = { 6, 7.5 }, Again = 0, Slow = 1.6, Breaks = 0.62 },
			{ At = 0.13, Size = 0.7, Out = { 5, 7 }, High = { 1.4, 2.4 }, Again = 1, Slow = 1 },
			{ At = 0.72, Size = 0.75, Out = { 7, 10 }, High = { 4.5, 6 }, Again = 1, Slow = 1.4 },
			{ At = 0.5, Size = 0.55, Out = { 3, 5 }, High = { 2, 4 }, Again = 0, Slow = 1 },
		},
		Patch = { Most = { [0] = 2, 4, 6, 8 }, Wide = { 0.7, 1.2 }, Lives = { 0.5, 0.85 }, Mood = { 0.06, 0.2 }, Speed = { 2, 12 }, Wild = 130, Lean = { 0.5, 1.7 }, Splits = 0.4, Trail = 0.75 },
		Spot = { Most = { [0] = 2, 5, 10, 16 }, Stays = 2 },
		-- the ground
		Foot = 0.37, Rejoin = 6, Clear = 2.4,
		Reach = { 1.2, 1.9, 2.6, 6 }, PerHit = 0.08, Pace = { 5, 2.6 }, -- studs eaten after the first, second, third hit, a power move (a longer combo feeds it more); how fast it gets there
		Edge = { Count = { [0] = 8, 14, 22, 30 }, Again = { 0.3, 0.44 }, Low = 0.75, Before = 0.42, Full = 0.55, Dies = 0.6 },
		Ground = { Picture = 1.25, Tint = WHITE, CharAlpha = 0.08, Embers = 1, CharFrom = 0, VeinsFrom = 1, Bright = 1.15, Stays = 3.2, Under = 0 }, -- Picture = its edge lies at 0.8 of the picture; Under = how far toward the eye it is drawn: below 0 it sinks into the ground, and the flames on it must stay well above it (0.8) or the two swap places from frame to frame
		AshEvery = { [0] = 0.4, 0.12, 0.07, 0.05 },
		-- the power move: it draws in its breath, then it feeds. Looks only: the damage is the server's and already done
		Power = { Wait = 0.46, Hush = 0.36, Back = 0.2, Drawn = { [0] = 4, 10, 18, 26 }, Coal = S.Fire:Lerp(S.FireHot, 0.5), CoalHot = S.FireCore, CoalSize = 2.1, Past = 1.15 },
		Thrown = { [0] = 3, 4, 6, 8 }, Tower = { [0] = 1, 3, 5, 5 }, Plume = { [0] = 0, 2, 4, 6 },
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.09, 0.12, -0.15 }, DarkNight = { -0.02, 0.04, -0.1 }, Hard = { 0, 0, 0 }, HardNight = { 0, 0, 0 }, After = { 0.03, 0.12, 0.12 }, Tint = Color3.new(1, 0.93, 0.84), AfterFor = 0.35 },
		Puffs = {
			Bite = { Asset = "FireBurst", Flipbook = 8, Life = { 0.34, 0.4 }, Speed = { 0, 0.5 }, Spread = 0, Turn = 180, Size = { 3.6, 4.4 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.1, Bright = 1.1, Colors = { WHITE }, ZOffset = -0.6, Count = { [0] = 1, 1, 1, 1 } },
			Bloom = { Asset = "FireBurst", Flipbook = 8, Life = { 0.46, 0.5 }, Speed = { 1.5, 2 }, Spread = 0, Turn = 14, Size = { 9, 12 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = -2, Count = { [0] = 1, 1, 1, 1 } },
			Driven = { Asset = "FireTongue", Flipbook = 8, Velocity = true, Squash = 0.35, Life = { 0.26, 0.38 }, Speed = { 7, 12 }, Spread = 6, Drag = 5, Size = { 2.6, 3.2 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = -0.3, Count = { [0] = 1, 1, 1, 1 } },
			Thrown = { Asset = "FireTongue", Flipbook = 8, Velocity = true, Squash = 0.1, Life = { 0.36, 0.7 }, Speed = { 12, 20 }, Spread = 6, Drag = 4, Size = { 4.6, 5.6 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = -1.2, Count = { [0] = 1, 1, 1, 1 } },
			Tower = { Asset = "FireTongue", Flipbook = 8, Upright = true, Life = { 0.6, 0.85 }, Speed = { 1, 2 }, Spread = 4, Size = { 9, 10.5 }, Squash = 0.25, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = -1.5, Count = { [0] = 1, 1, 1, 1 } },
			LickS = { Asset = "FireTongue", Flipbook = 8, Upright = true, Life = { 0.36, 0.5 }, Speed = { 0.8, 1.8 }, Spread = 14, Rise = 3, Size = { 1.7, 2 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = 0.1, Count = { [0] = 1, 1, 1, 1 } },
			LickL = { Asset = "FireTongue", Flipbook = 8, Upright = true, Life = { 0.42, 0.62 }, Speed = { 0.8, 2 }, Spread = 12, Rise = 3, Size = { 2.8, 3.4 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = -0.9, Count = { [0] = 1, 1, 1, 1 } },
			Ground = { Asset = "FireTongue", Flipbook = 8, Upright = true, Life = { 0.42, 0.62 }, Speed = { 0, 0.3 }, Spread = 6, Size = { 4, 3.4 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = 0.8, Count = { [0] = 1, 1, 1, 1 } },
			Loose = { Asset = "FireTongue", Flipbook = 8, Velocity = true, Squash = 0.7, Life = { 0.24, 0.38 }, Speed = { 2, 4.5 }, Spread = 16, Rise = 5, Drag = 2, Size = { 1.2, 0.7 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = 0.3, Count = { [0] = 1, 1, 1, 1 } },
			Pulled = { Asset = "FireTongue", Flipbook = 8, Velocity = true, Squash = 0.7, Life = { 0.18, 0.22 }, Speed = { 23, 27 }, Spread = 3, Size = { 1.9, 1 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = 0.3, Count = { [0] = 1, 1, 1, 1 } },
			Drawn = { Asset = "Spark", Squash = 1.6, Life = { 0.18, 0.22 }, Speed = { 23, 27 }, Spread = 3, Size = { 0.34, 0.12 }, Alpha = { 0, 0 }, Emission = 0.8, Bright = 2.2, Velocity = true, Colors = { S.Fire, S.FireHot }, ZOffset = 0.5, Count = { [0] = 1, 1, 1, 1 } },
			Creep = { Asset = "FireTongue", Flipbook = 8, Velocity = true, Squash = 0.1, Life = { 0.28, 0.44 }, Speed = { 1.5, 4 }, Spread = 8, Size = { 3.4, 2.4 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = 0.8, Count = { [0] = 1, 1, 1, 1 } }, -- leans the way it creeps
			Scrap = { Asset = "FireTongue", Flipbook = 8, Velocity = true, Squash = 0.2, Life = { 0.35, 0.6 }, Speed = { 2, 7 }, Spread = 60, Rise = -26, Size = { 1.7, 0.6 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = 0.3, Count = { [0] = 1, 1, 1, 2 } },
			Shed = { Asset = "FireTongue", Flipbook = 8, Velocity = true, Squash = 0.3, Life = { 0.2, 0.34 }, Speed = { 1, 5 }, Spread = 40, Rise = 4, Drag = 2, Size = { 1.5, 0.9 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.1, Colors = { WHITE }, ZOffset = 0.3, Count = { [0] = 0, 1, 1, 1 } }, -- off the head of a flame that leaps
			Molten = { Asset = "Spark", Squash = 1.7, Life = { 0.3, 0.75 }, Speed = { 12, 40 }, Spread = 48, Drag = 4, Rise = -34, Size = { 0.26, 0.05 }, Alpha = { 0, 0.1 }, Emission = 0.7, Bright = 2.4, Velocity = true, Colors = { S.FireCore, S.FireHot, S.Fire }, ZOffset = 1, Count = { [0] = 4, 8, 14, 20 } },
			Fly = { Asset = "StrikeGlow", Life = { 0.7, 1.4 }, Speed = { 1.5, 4.5 }, Spread = 35, Rise = 2.5, Drag = 0.8, Size = { 0.11, 0.03 }, Alpha = { 0, 0.3 }, Emission = 1, Bright = 2.2, Colors = { S.FireHot, S.Fire }, ZOffset = 0.5, Count = { [0] = 0, 1, 1, 1 } },
			Ash = { Asset = "StrikeGlow", Life = { 1.2, 2.2 }, Speed = { 0.8, 2.2 }, Spread = 30, Rise = 0.5, Size = { 0.13, 0.08 }, Squash = 0.8, Turn = 180, Alpha = { 0.1, 0.5 }, Emission = 0, Colors = { S.FireDeep:Lerp(Theme.Color.Bg, 0.8) }, ZOffset = 0.2, Count = { [0] = 0, 1, 1, 1 } },
			Smoke = { Asset = "StormSmoke", Flipbook = 4, Lit = 0.6, Life = { 0.9, 1.5 }, Speed = { 2.5, 4.5 }, Spread = 16, Drag = 0.8, Rise = 1.5, Size = { 1, 2.8 }, Turn = 60, Alpha = { 0.55, 0.8 }, Emission = 0, Colors = { S.Fire:Lerp(Theme.Color.Bg, 0.6), SOOT, SOOT }, ZOffset = -1.5, Count = { [0] = 0, 1, 1, 1 } },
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

	-- The storm as a heavy strike (owner, Dec 30: "the strikes need heavy vfx work"): StrikeStorm draws it.
	stormHeavy = {
		Name = "Storm", Element = "StormHeavy", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "StormBoltA", "StormBoltB", "StormBoltC", "StormArcA", "StormMark", "StormCutCloud", "StormCutVeins", "StormScorch", "StormChar", "StormRing", "StormBurst", "StormSmoke" },
		Cut = { Body = S.StormCore, Rim = S.StormCore, Linger = { 0.1, 0.13 }, Width = 0.5, Emission = 0.5 }, -- the white cut every strike has; the cloud hangs under it
		Light = { Color = S.StormLight:Lerp(S.StormCore, 0.35), Brightness = 6, Range = 30, Fade = 0.6, Hard = 0.05, Rest = 0.55, Flash = true },
		Along = 1, Cap = { [0] = 1, 2, 2, 3 }, -- power moves at once
		Tint = S.Storm:Lerp(S.StormGlow, 0.45), Bright = 2, GlowDay = 0.5, GlowNight = 1, -- violet at its edges; where it is thick it burns out to white by itself
		ArcPictures = { "StormArcA" }, Arcs = { [0] = 4, 14, 26, 40 }, -- arcs alive at once
		Limbs = { "UpperTorso", "Head", "RightUpperArm", "LeftUpperArm", "RightHand", "LeftHand", "RightLowerLeg", "LeftLowerLeg", "LowerTorso" },
		-- charge on the blade
		Blade = { Stays = 0.8, Every = { [0] = 0, 0.14, 0.11, 0.09 }, Wide = 0.6, Bright = 1.8, Drip = 0.09 },
		-- the cut
		Wake = {
			Element = "StormWake", Cap = { [0] = 0, 2, 4, 6 }, Pieces = { [0] = 0, 8, 12, 16 }, Piece = 1.1, Picture = 9, Life = 0.24, Swell = 0.35, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8, -- Piece = studs each covers; Picture = studs one length of the picture covers; Swell = how much wider it hangs before it is gone
			Layers = {
				{ Picture = "StormCutCloud", Tint = DEEP, Emission = 0, Wide = 2.4, Out = 0.25, Alpha = 0.25, Ends = 1, Z = -0.1 },
				{ Picture = "StormCutVeins", Tint = S.Storm:Lerp(S.StormGlow, 0.45), Emission = 0.6, Night = 1, Bright = 2.2, Wide = 2.1, Out = 0.3, Alpha = 0, Ends = 0.7, Z = 0.1, From = 1 },
			},
		},
		Tendrils = { First = 1.5, Apart = { 1.3, 2.4 }, Count = { [0] = 0, 2, 3, 4 }, Long = { 1.8, 3.2 }, Wide = 0.8, Life = { 0.14, 0.24 } },
		-- the splinter a light hit leaves hanging: where round them (right or left, up, away), one more with every hit, three at most
		Mark = { Ways = { { 1, 0.62, 0.3 }, { -1, 0.72, 0.3 }, { 0, 1.6, 0.3 } }, Off = 3.3, Long = 4, Slim = 0.3333, Flies = 0.14, Tie = 0.38, Settles = 0.25, Flare = 2.6, Bright = 1.5, Alpha = 0.12, Shade = 1.3, ShadeAlpha = 0.15, Fades = 0.3, OneByOne = 0.16, Sparks = 0.35, Bursts = 0.12 },
		HitSize = { 0.75, 0.9, 1.15 },
		ShadeTint = DEEP,
		-- the hit
		HitArcs = { [0] = 1, 2, 3, 3 }, BodyEvery = { [0] = 0.25, 0.14, 0.11, 0.09 }, DustRing = { [0] = 0, 2, 3, 4 },
		Sign = { Size = 8, Deep = 1.6, Behind = 3.6, Glow = 1.5, Stays = 5, Bright = 2.2, Emission = 0.6, Char = Theme.Color.Bg:Lerp(DEEP, 0.4), CharAlpha = 0.2, CharFrom = 1, Runs = 0.22, Cold = DEEP }, -- Size = studs from its middle to its edge
		Arms = { Count = { [0] = 3, 5, 7, 9 }, Long = { 3, 8 }, Life = { 0.18, 0.75 }, Wide = 2.1, Bright = 1.6 },
		Beats = { Ring = 0.13, Dust = 0.24, Sign = 0.34 }, -- after the bolt
		TouchSize = { 4.5, 5.5 },
		-- stones
		Stones = { [0] = 0, 8, 14, 20 }, StonesLight = { [0] = 0, 2, 4, 6 }, StoneMost = { [0] = 0, 16, 32, 48 }, Stone = { 0.22, 0.85 }, Around = { 1, 4.4 }, Lift = 3.4, Hang = 1.35, Fall = 95, Kick = 15, Rest = 1.5,
		StoneColor = Theme.Color.Fog:Lerp(S.Cut, 0.2), StoneDark = Theme.Color.Fog:Lerp(Theme.Color.Bg, 0.45), Material = Enum.Material.SmoothPlastic,
		Slabs = { Count = { [0] = 0, 5, 8, 11 }, Out = { 2.3, 3.4 }, Size = { 0.9, 1.7 }, Lean = { 25, 50 } },
		-- the power move: the air charges, then the sky comes down
		Power = { Wait = 0.48, First = 0.03, Apart = 0.07, Hush = 0.25, Sky = 14.5, Clouds = { [0] = 0, 5, 9, 14 }, Drawn = { [0] = 0, 5, 8, 10 }, Every = { [0] = 0.2, 0.09, 0.07, 0.06 } }, -- Wait = looks only: the damage is the server's and already done
		Bolt = {
			High = 24, Crown = 11.5, Out = 1.6, Side = 0.62, Race = 0.017, Older = 0.35, Middle = 0.5, Clears = { 0.07, 0.13 }, -- Crown = where it first bends; Out = how far beyond its mark a prong goes in; Side = width of the outer prongs; Race = seconds for each leg on the way down; Older = how much sooner the top dies
			Layers = { -- Day, Night = how much is light and not paint; Keys = seconds since it struck, share of its width, transparency
				{ Picture = "StormBoltA", Tint = DEEP, Day = 0, Night = 0, Bright = 1, Wide = 8, Z = -1.6, Keys = { { 0, 1.1, 0.05 }, { 0.2, 0.9, 0.3 }, { 0.32, 0.8, 1 } } }, -- a dark body: without it white has nothing to stand out from by day
				{ Picture = "StormBoltA", Tint = S.Storm:Lerp(S.StormGlow, 0.55), Day = 0.45, Night = 0.8, Bright = 1.25, Wide = 6.6, Branches = true, Z = -1.4, Keys = { { 0, 1.05, 0 }, { 0.05, 0.95, 0 }, { 0.09, 0.75, 0.4 }, { 0.115, 0.85, 0.05 }, { 0.17, 0.6, 0.5 }, { 0.195, 0.68, 0.15 }, { 0.29, 0.4, 1 } } },
				{ Picture = "StormBoltB", Tint = S.StormCore, Day = 0.6, Night = 0.9, Bright = 2.2, Wide = 6.6, Z = -1.2, Keys = { { 0, 1.2, 0 }, { 0.04, 0.95, 0 }, { 0.1, 0.55, 0 }, { 0.115, 0.85, 0 }, { 0.18, 0.4, 0 }, { 0.195, 0.6, 0 }, { 0.28, 0.22, 0.2 }, { 0.32, 0.2, 1 } } },
				{ Picture = "StormBoltC", Tint = S.Storm, Day = 0.5, Night = 0.9, Bright = 1.8, Wide = 6.2, Z = -1.1, From = 1, Drift = 1.6, Keys = { { 0.2, 0.7, 1 }, { 0.28, 0.9, 0 }, { 0.42, 0.8, 0.1 }, { 0.7, 0.45, 1 } } }, -- it breaks up into beads
			},
		},
		Gash = { Tint = S.StormCore, Emission = 0.6, Bright = 1.8, Long = 3.2, Wide = 1.25, Life = 0.12, Holds = 0.034 },
		Pool = { Tint = S.StormLight, Emission = 0.8, Bright = 0.8, Alpha = 0.5, Size = { 4, 5, 6.5, 12 } }, -- light on the grass: first, second, third hit, power move
		Smoulder = { [0] = 0, 0.16, 0.11, 0.08 }, LitCloud = { [0] = 0, 2, 3, 4 },
		RingWide = 12.5, WaveRing = { [0] = 0, 7, 11, 15 }, Plume = { [0] = 0, 1, 2, 2 },
		Left = { Seconds = 1.1, Every = { [0] = 0.4, 0.16, 0.12, 0.1 } },
		-- the screen, only near the fight: {brightness, contrast, saturation}. Hard is the one flash of the strike (left out with reduced flashing)
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.11, 0.1, -0.35 }, DarkNight = { -0.02, 0, -0.3 }, Hard = { -0.32, 1.2, -1 }, HardNight = { 0.24, 0.6, -1 }, After = { 0.1, 0.25, -0.3 }, Tint = Color3.new(0.86, 0.85, 1), HardFor = 0.034, HardOut = 0.06, AfterFor = 0.22, Back = 0.45 },
		Puffs = {
			Star = { Asset = "StormBurst", Flipbook = 4, Squash = 0.75, Life = { 0.18, 0.22 }, Speed = { 1.5, 2 }, Spread = 0, Size = { 2.3, 3 }, Velocity = true, Alpha = { 0, 0 }, Emission = 0.6, Bright = 1.7, Colors = { S.StormCore, S.Storm:Lerp(S.StormGlow, 0.5) }, ZOffset = 1.6, Count = { [0] = 1, 1, 1, 1 } },
			StarDark = { Asset = "StormBurst", Flipbook = 4, Squash = 0.75, Life = { 0.22, 0.26 }, Speed = { 1.5, 2 }, Spread = 0, Size = { 3, 3.9 }, Velocity = true, Alpha = { 0.1, 0.3 }, Emission = 0, Colors = { DEEP }, ZOffset = 1.4, Count = { [0] = 0, 1, 1, 1 } },
			Nova = { Asset = "StormBurst", Flipbook = 4, Life = { 0.2, 0.24 }, Speed = { 0, 0 }, Spread = 0, Size = { 4.4, 5.6 }, Turn = 180, Alpha = { 0, 0.1 }, Emission = 0.5, Bright = 1.5, Colors = { S.StormCore, S.Storm:Lerp(S.StormGlow, 0.5) }, ZOffset = -1.8, Count = { [0] = 1, 1, 1, 1 } }, -- behind the one who is struck
			Splinter = { Asset = "Spark", Squash = 2.2, Life = { 0.16, 0.42 }, Speed = { 14, 52 }, Spread = 55, Drag = 6, Rise = -20, Size = { 0.26, 0.04 }, Alpha = { 0, 0.2 }, Emission = 0.8, Bright = 2.5, Velocity = true, Colors = { S.StormCore, S.Storm }, ZOffset = 1.5, Count = { [0] = 5, 9, 14, 20 } },
			Drip = { Asset = "Spark", Squash = 0.7, Life = { 0.25, 0.45 }, Speed = { 0.5, 3 }, Spread = 80, Rise = -30, Size = { 0.13, 0.02 }, Alpha = { 0, 0.3 }, Emission = 1, Bright = 2.5, Velocity = true, Colors = { S.StormCore, S.Storm }, ZOffset = 0.4, Count = { [0] = 0, 0, 1, 2 } },
			Drawn = { Asset = "Spark", Squash = 1.6, Life = { 0.16, 0.22 }, Speed = { 26, 34 }, Spread = 3, Size = { 0.34, 0.1 }, Alpha = { 0.1, 0 }, Emission = 0.8, Bright = 2.5, Velocity = true, Colors = { S.Storm, S.StormCore }, ZOffset = 0.5, Count = { [0] = 0, 1, 1, 1 } },
			Hop = { Asset = "Spark", Squash = 1.4, Life = { 0.2, 0.42 }, Speed = { 5, 13 }, Spread = 50, Rise = -48, Size = { 0.13, 0.02 }, Alpha = { 0, 0.2 }, Emission = 1, Bright = 2.5, Velocity = true, Colors = { S.StormCore, S.Storm }, ZOffset = 0.3, Count = { [0] = 0, 1, 2, 3 } }, -- sparks that leap off the ground
			Wisp = { Asset = "StormSmoke", Flipbook = 4, Lit = 0.6, Life = { 0.5, 0.8 }, Speed = { 2, 3.5 }, Spread = 18, Drag = 1, Rise = 2, Size = { 0.4, 1.2 }, Turn = 60, Alpha = { 0.55, 0.75 }, Emission = 0, Colors = { S.StormGlow, DEEP }, ZOffset = 0, Count = { [0] = 0, 1, 1, 1 } },
			Lit = { Asset = "StormSmoke", Flipbook = 4, Life = { 0.14, 0.24 }, Speed = { 0, 1 }, Spread = 10, Size = { 3.4, 4.2 }, Turn = 60, Alpha = { 0.25, 0.5 }, Emission = 0.7, Bright = 1.4, Colors = { S.StormLight, S.StormGlow }, ZOffset = -6, Count = { [0] = 0, 1, 1, 1 } },
			Dust = { Asset = "StormSmoke", Flipbook = 4, Lit = true, Life = { 0.45, 0.7 }, Speed = { 8, 13 }, Spread = 8, Drag = 5, Rise = 0.5, Size = { 0.9, 1.7 }, Squash = 0.4, Velocity = true, Alpha = { 0.35, 0.5 }, Emission = 0, Colors = { DUST:Lerp(S.StormLight, 0.45), DUST, DUST }, ZOffset = 0, Count = { [0] = 0, 1, 1, 1 } },
			Wave = { Asset = "StormSmoke", Flipbook = 4, Lit = true, Life = { 0.45, 0.8 }, Speed = { 26, 42 }, Spread = 6, Drag = 4.2, Rise = 0.6, Size = { 1, 2.6 }, Squash = 0.7, Velocity = true, Alpha = { 0.58, 0.75 }, Emission = 0, Colors = { DUST:Lerp(S.StormLight, 0.45), DUST, DUST }, ZOffset = 0, Count = { [0] = 0, 1, 1, 1 } },
			Plume = { Asset = "StormSmoke", Flipbook = 4, Lit = 0.5, Life = { 0.34, 0.42 }, Speed = { 7, 11 }, Spread = 20, Drag = 1, Rise = 2, Size = { 1.4, 2.6 }, Turn = 40, Alpha = { 0.15, 0.4 }, Emission = 0, Colors = { S.StormGlow, S.StormGlow:Lerp(DEEP, 0.6), DEEP, DEEP }, ZOffset = -1.5, Count = { [0] = 0, 1, 1, 1 } },
			Cloud = { Asset = "StormSmoke", Flipbook = 4, Lit = 0.4, Life = { 0.95, 1.25 }, Speed = { 2, 5 }, Spread = 10, Drag = 1, Size = { 3.4, 5.6 }, Turn = 60, Hold = 0.6, Alpha = { 0.1, 0.25 }, Emission = 0, Colors = { DEEP:Lerp(S.StormGlow, 0.5), DEEP:Lerp(S.StormGlow, 0.2) }, ZOffset = -7, Count = { [0] = 0, 1, 1, 1 } },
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
