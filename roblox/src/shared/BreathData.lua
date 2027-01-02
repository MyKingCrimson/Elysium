--!strict
-- Purpose: how a creature's breath looks, one row per kind (client). Where and when it hurts is the creature's own data.
-- Dependencies: ElysiumTheme (colours). Puffs are written as in StrikeComboData and drawn by StrikeSchools' particle code.
-- Public: Tag, Mouth, Attributes, Far, Breaths, Rows.

local Theme = require(script.Parent:WaitForChild("ElysiumTheme")) :: any
local S = Theme.Strike

local COLD = S.FrostPale:Lerp(S.Frost, 0.3)

return {
	Tag = "Breather", -- CollectionService tag on the creature's model
	Mouth = "BreathMouth", -- Attachment, its LookVector the way the breath goes
	-- on the model, set by the server. Start last: a change of it starts the breath. Times are workspace:GetServerTimeNow().
	Attributes = { Kind = "BreathKind", Start = "BreathStart", End = "BreathEnd", Reach = "BreathReach", Width = "BreathWidth" },
	Reach = 45, Width = 6, -- studs, when the model does not say
	Far = 260, -- studs from the camera beyond which nothing is drawn
	Breaths = { [0] = 1, 2, 2, 3 }, -- drawn at once
	Look = 0.06, -- seconds between two looks at the ground it passes over
	Tail = 0.32, -- the last seconds of a breath, in which it thins out to a point
	Longest = 8, -- a breath whose end never comes stops after this many seconds

	Rows = {
		-- fire rolls along the ground, stands there for a moment and leaves it black
		fire = {
			Element = "BreathFire", Speed = 62, Behind = 1.5, -- studs inside the mouth where it is born, so that it is there at the lips
			Lift = 0.58, -- how high over the ground its rolling part stands, as a share of its size
			Low = 7, -- the ground burns where the breath passes lower than this over it
			Step = 0.8, -- share of its width between two spots of ground
			Spread = 0, -- share of its width it creeps outward from where it lands, per second
			Stream = { "Flame", "Heart" }, Rate = { [0] = 12, 24, 36, 48 }, -- bursts per second at the mouth
			Roll = { { "RollA" }, { "RollB" } }, RollRate = { [0] = 8, 18, 30, 42 }, -- along the part that touches the ground
			Smoke = { "Smoke" }, SmokeRate = { [0] = 0, 3, 6, 9 },
			Flames = { { "FloorS", "Bed" }, { "FloorL", "Bed" } }, FlameRate = { [0] = 12, 34, 64, 96 }, Burn = 1.5, -- per second over all burning ground; seconds a spot burns
			Stain = Theme.Color.Bg, StainAlpha = 0.35, StainLit = 1, StainStay = 7, StainOut = 2.5,
			Touch = "Burn", Send = { Strength = 1, Seconds = 0.4 },
			Light = { Color = S.Fire, Brightness = 5, Range = 34, Fade = 0.5 },
			Puffs = {
				Flame = { Asset = "FireStrikeLickB", Flipbook = 8, Velocity = true, Life = { 0.5, 0.72 }, Speed = { 52, 66 }, Spread = 7, Rise = 6, Drag = 0.5, Size = { 3.4, 9 }, Alpha = { 0, 0 }, Hold = 0.74, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.5, Count = { [0] = 1, 1, 1, 1 } },
				Heart = { Asset = "StrikeGlow", Velocity = true, Life = { 0.22, 0.32 }, Speed = { 52, 62 }, Spread = 3, Size = { 0.9, 2.2 }, Alpha = { 0.5, 0.9 }, Emission = 0.8, Bright = 1.2, Colors = { S.FireHot, S.Fire }, ZOffset = 0.8, Count = { [0] = 0, 0, 1, 1 } },
				-- these pictures shrink towards their foot when they go out: nothing tall is left to fade against the sky
				RollA = { Asset = "FireStrikeLickA", Flipbook = 8, Upright = true, Life = { 0.4, 0.48 }, Speed = { 9, 20 }, Spread = 16, Rise = 0, Drag = 1.2, Size = { 4, 5.5 }, Alpha = { 0, 0 }, Hold = 0.74, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.3, Count = { [0] = 1, 1, 1, 1 } },
				RollB = { Asset = "FireStrikeLickB", Flipbook = 8, Upright = true, Life = { 0.4, 0.5 }, Speed = { 9, 20 }, Spread = 16, Rise = 0, Drag = 1.2, Size = { 4.5, 6.5 }, Alpha = { 0, 0 }, Hold = 0.74, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.3, Count = { [0] = 1, 1, 1, 1 } },
				FloorS = { Asset = "FireStrikeGround", Flipbook = 8, Upright = true, Life = { 0.5, 0.75 }, Speed = { 0, 0.4 }, Spread = 10, Size = { 1.7, 1.2 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.5, Count = { [0] = 1, 1, 1, 1 } },
				FloorL = { Asset = "FireStrikeLickB", Flipbook = 8, Upright = true, Life = { 0.4, 0.5 }, Speed = { 0, 0.4 }, Spread = 10, Size = { 4.2, 4.2 }, Alpha = { 0, 0 }, Hold = 0.74, Emission = 0.15, Bright = 1.1, Colors = { S.Cut }, ZOffset = 0.2, Count = { [0] = 1, 1, 1, 1 } },
				Bed = { Asset = "StrikeGlow", Life = { 0.6, 0.9 }, Speed = { 0, 0.3 }, Spread = 10, Size = { 2.6, 3.4 }, Alpha = { 0.92, 0.97 }, Emission = 0.6, Colors = { S.Fire }, ZOffset = 0.6, Count = { [0] = 0, 1, 1, 1 } }, -- glow at the feet of the flames
				Smoke = { Asset = "Dust", Lit = true, Life = { 1.2, 2 }, Speed = { 3, 8 }, Spread = 30, Drag = 1, Rise = 5, Size = { 4, 10 }, Alpha = { 0.55, 0.85 }, Emission = 0, Colors = { Theme.Color.Bg:Lerp(Theme.Color.Fog, 0.25) }, ZOffset = -0.5, Count = { [0] = 0, 1, 1, 1 } },
			},
		},

		-- cold pours down dense and slow, creeps outward and lets ice grow where it has been
		frost = {
			Element = "BreathFrost", Speed = 46, Behind = 3.4,
			Lift = 0.4, Low = 5, Step = 0.45, Spread = 1.1,
			Stream = { "Cloud", "Vein" }, Rate = { [0] = 10, 22, 38, 56 },
			Roll = { { "Creep" }, { "Tongue" } }, RollRate = { [0] = 6, 12, 20, 28 },
			Smoke = { "Glint" }, SmokeRate = { [0] = 0, 6, 12, 20 },
			Stain = S.FrostPale, StainAlpha = 0.3, StainLit = 0.6, StainStay = 6, StainOut = 2,
			Touch = "Frost", Send = { Strength = 1, Seconds = 0.5 },
			Light = { Color = S.Frost, Brightness = 3, Range = 30, Fade = 0.6 },
			-- ice points: many small ones and a few large, leaning away from the breath. For the eye only.
			Ice = {
				Count = { [0] = 14, 34, 62, 96 }, Per = { [0] = 3, 5, 8, 11 }, -- at once; per patch of ground
				Small = { 0.7, 2.2 }, Large = { 3.2, 6 }, LargeShare = 0.22, Slim = { 0.28, 0.42 }, -- studs high; how wide for its height
				Lean = { 12, 38 }, Grow = 0.16, Wait = 0.35, Stay = { 4.5, 6.5 }, Sink = 0.9, -- degrees; seconds
				Rime = { "Rime" }, RimeRate = { [0] = 4, 6, 8, 11 }, -- a pale breath behind the points: their outline stays readable at night
				Light = { Color = S.FrostPale, Brightness = 2.8, Range = 20, Fade = 1.2 }, -- faint, over the points while they stand
				Colors = { S.Frost, S.FrostPale }, Material = Enum.Material.Ice, Clear = 0.08,
			},
			Puffs = {
				Cloud = { Asset = "BreathFrostCloud", Flipbook = 8, Turn = 180, Life = { 0.8, 1.05 }, Speed = { 36, 52 }, Spread = 8, Drag = 0.25, Rise = -5, Size = { 3.4, 11 }, Alpha = { 0, 0.15 }, Hold = true, Emission = 0, Lit = 0.6, Colors = { COLD, S.Frost }, ZOffset = 0.2, Count = { [0] = 1, 1, 1, 1 } },
				Vein = { Asset = "StrikeGlow", Velocity = true, Life = { 0.25, 0.35 }, Speed = { 46, 56 }, Spread = 3, Size = { 1, 2 }, Alpha = { 0.7, 0.92 }, Emission = 0.2, Colors = { S.SeaFoam, S.Frost }, ZOffset = 0.5, Count = { [0] = 0, 0, 1, 1 } },
				Creep = { Asset = "BreathFrostCloud", Flipbook = 8, Turn = 14, Life = { 1, 1.6 }, Speed = { 5, 13 }, Spread = 12, Drag = 1.5, Size = { 5, 8 }, Alpha = { 0.05, 0.25 }, Hold = true, Emission = 0, Lit = 0.6, Colors = { COLD, S.Frost }, ZOffset = 0, Count = { [0] = 1, 1, 1, 1 } },
				Tongue = { Asset = "BreathFrostCloud", Flipbook = 8, Turn = 14, Life = { 0.8, 1.3 }, Speed = { 12, 21 }, Spread = 10, Drag = 1.8, Size = { 2.4, 3.8 }, Alpha = { 0.05, 0.25 }, Hold = true, Emission = 0, Lit = 0.6, Colors = { COLD, S.Frost }, ZOffset = 0.3, Count = { [0] = 1, 1, 1, 1 } }, -- low, ahead of the bank
				Rime = { Asset = "StrikeGlow", Life = { 1.2, 1.8 }, Speed = { 0.2, 0.8 }, Spread = 20, Size = { 4.6, 6 }, Alpha = { 0.93, 0.965 }, Emission = 0.35, Colors = { S.FrostPale, S.Frost }, ZOffset = -1.2, Count = { [0] = 1, 1, 1, 1 } },
				Glint = { Asset = "Spark", Life = { 0.5, 1 }, Speed = { 2, 7 }, Spread = 70, Drag = 1, Rise = -5, Size = { 0.35, 0.05 }, Alpha = { 0.05, 0.4 }, Emission = 0.9, Bright = 1.6, Colors = { S.SeaFoam }, ZOffset = 0.6, Count = { [0] = 0, 1, 1, 1 } },
			},
		},
	},
}
