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
local SOIL, LIP = S.Soil:Lerp(Theme.Color.Bg, 0.72), S.Soil:Lerp(Theme.Color.Bg, 0.1) -- torn earth: the furrow and its lips
local EMBER = S.Soil:Lerp(Theme.Color.Bg, 0.6) -- an ember that has gone out
-- In a pause nothing stands before the one who strikes or the weapon they raise: studs on the screen round the body, round the weapon, over which it comes back; where
-- along the weapon is looked (tip 0, hand 1); seconds after the hit it gives way; what is left of a mark
local READS = { Sight = 1.3, Near = 0.6, Soft = 0.8, Weapon = { 0, 0.35, 0.7, 1, 1.25 }, Calm = 0.2, Least = 0.08 }
local BigFrom = 0.75 -- strength from which a hit is a power move (heavy, skill, finisher): the school shows its last act

return {
	-- What a weapon's critical hit adds (owner, Dec 30: every weapon its own style and critical). StrikeCritical draws it, in the colours of the school in hand.
	critical = {
		LastFrom = { Greatsword = 43, Longsword = 38, Mace = 38, Bo = 36, Sabre = 28, Dagger = 11, Battleaxe = 38, Moonglaive = 38, Qiang = 36, Ribcleaver = 43, Drakespine = 38, Doubletide = 36, Bellbreaker = 38, GraveScythe = 38, Gatekey = 36 }, -- criticals of two blows: the frame (weapon styles, skill.windows) from which a hit is the last one. Before it the school answers as to a light hit
		First = 0.5, -- strength of a first blow
		Quiet = 1.6, -- seconds after the wind-up in which its blows stay plain white if the last one never lands; until then nothing of the school shows
		-- The server parries a critical in 7 frames (0.7 of the usual 10): who answers the glint at the point a quarter to a third of a second after it stands is in time
		Tell = {
			Before = 0.44, Time = 0.12, For = 0.16, Most = { [0] = 1, 2, 4, 6 }, -- seconds before the blow starts to move, up the blade, and how long the glint stays at the point; blades at once
			Long = 0.55, Wide = 0.5, Tail = 0.7, Emission = 0.7, White = 0.55, Z = 3, -- the light on the blade: its length as a share of it; how far every school's colour goes to white; studs it is drawn nearer to the eye, so that no body hides it
			Star = { Across = 1.25, Along = 0.8, Thick = 0.28, Starts = 0.35, See = 0.03 }, Halo = { Size = 1.5, Alpha = 0.45, Color = SOOT }, -- half its two rays; its size at the hilt; the least half ray as a share of the distance to the eye; a dark breath behind it by day, against a pale sky
		},
		Breath = {
			Most = { [0] = 1, 2, 3, 4 }, Holds = { 0.06, 0.14 }, Leaves = 0.16, Shoots = 0.034, -- the blow's own hit-stop, within these seconds
			Long = 4.1, Wide = 0.85, Closes = 0.35, Form = { point = 0.8, thin = 0.65, blunt = 1.5 }, Shade = 3.2, Dark = 0.35, Z = 1.9,
			Still = { Fill = Theme.Color.Bg:Lerp(Color3.new(), 0.3), Alpha = 0.88, Rim = S.Cut, RimAlpha = 0.55 }, -- the one who is struck, the same in every school: ink, with a thin pale rim
			Passed = 0.35, -- below this much of the first direction the striker counts as having run past
			Tint = S.Cut, ShadeTint = SOOT, Emission = { 0.3, 0.6 }, -- day, night
			Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.06, 0.04, -0.5 }, DarkNight = { -0.03, 0.06, -0.4 }, Hard = { 0, 0, 0 }, HardNight = { 0, 0, 0 }, After = { 0, 0, 0 }, Tint = WHITE }, In = 0.03, Out = 0.12, -- the picture goes quiet for the two who fight
		},
		Tints = { -- of the gleam, by a row's Name
			Plain = S.Cut, Fire = S.FireCore, Storm = S.StormCore, Sea = S.SeaFoam, Holy = S.HolyCore, Blood = S.BloodEdge, Nature = S.Petal, Death = S.DeathPale, Force = S.Force, Ash = S.AshPale, Corruption = S.Wish,
		},
	},
	-- What a defence looks like (coordinator's order, Jan 1). StrikeGuard draws it. Steel and dark iron, never gold: gold is Mend and holy magic.
	guard = {
		Element = "Guard", Fit = 1, Steel = S.Cut:Lerp(S.Force, 0.12), Body = S.Cut:Lerp(Theme.Color.Bg, 0.52), Back = Theme.Color.Bg:Lerp(Theme.Color.Fog, 0.15), RimWide = 0.24, BackWide = 0.34, Emission = { 0.1, 0.25 }, Night = 0.28, -- bright rim, grey body, dark inner edge; rim and edge as shares of the body's width; the rim's own light by day and night
		Quick = 0.4, -- an answered cut is gone in this share of its time
		Hilt = 0.9, Gap = 1.6, Blade = { 0.34, 0.9 }, Between = 0.45, Chest = 0.9, -- studs of weapon below its trail; two weapons this close have met; where on a weapon that can be, as a share of its length; else where between them, studs above the root
		-- CombatClient holds both bodies still from the same moment: the attacker 8 frames, the one who parried 5 at most. The ring is full by frame 4 and gone by frame 12
		Parry = {
			Most = { [0] = 1, 2, 3, 3 }, Links = { [0] = 2, 3, 4, 5 }, Z = 3, Gap = 0.12, Least = 0.5, -- radians free on each side of a blade
			Opens = 4 / 60, Holds = 7 / 60, Gone = 12 / 60, Radius = 1.18, Hand = 0.38, Starts = 0.45, Drifts = 0.1, Narrow = 0.86, Wide = 0.34, Light = 0.45,
			Echo = { After = 3 / 60, Far = 1.5, Wide = 0.05, Alpha = 0.25 }, -- a second, hair-thin ring that runs on: the sound of it
		},
		Block = {
			Most = { [0] = 1, 3, 4, 4 }, Links = { [0] = 2, 2, 3, 3 }, Z = 0.8, Turn = 1.3, Opens = 2 / 60, Gone = 0.2, Heavy = 1.3, Gap = 0.16, Dull = 0.22, Before = 2.75, Top = 0.7, Beside = 2.5, Pressed = 0.35, Stands = 0.45,
			Forms = { -- Half = studs to a horn's end, Open = how far round it goes (radians), Deep = how hard it bends, Push = how far it is driven in, Heel = the width of the marks their heels leave
				edge = { Half = 1.7, Open = 1.25, Deep = 0.6, Wide = 0.36, Push = 1, Lasts = 1, Puff = "Spark", Ground = 2, Heel = 1 },
				thin = { Half = 2, Open = 1.2, Deep = 0.5, Wide = 0.27, Push = 0.5, Lasts = 0.9, Puff = "Skid", Ground = 1, Heel = 0.8, Slides = true },
				point = { Half = 1.1, Open = 1.25, Deep = 1, Wide = 0.34, Push = 1.5, Lasts = 0.85, Puff = "Spark", Ground = 1, Heel = 0.8 },
				blunt = { Half = 1.4, Open = 1.35, Deep = 0.7, Wide = 0.6, Push = 1.3, Lasts = 1.25, Puff = "Chip", Ground = 4, Heel = 1.4 },
			} :: { [string]: any },
		},
		Heels = { From = 1, Apart = 0.45, Least = 0.35, Wide = 0.5, Slides = 0.32, Stays = 1.1, Sinks = 0.5, Every = 0.7, Soil = SOIL, Lip = LIP }, -- studs beside the middle, shortest mark, seconds it follows the slide and lies there
		Break = {
			Most = { [0] = 1, 1, 2, 3 }, Pieces = { [0] = 4, 5, 6, 6 }, Z = 3, Remember = 0.6, Dull = 0.45,
			Before = 1.2, Half = 2.5, Open = 1.25, Deep = 0.7, Lean = 0.75, Wide = 0.62, Uneven = { 0.7, 1.9 }, Corner = { 0.15, 0.4 }, Whole = 2 / 60, Gone = 0.32, -- studs before the body, the arc it was; how unlike the splinters are, how far a corner stands out; seconds until they fly and until they are gone
			Out = { 11, 21 }, Aside = { 4, 15 }, Past = { 1, 8 }, Up = { 2, 7 }, Spin = { 5, 13 }, Drag = 3, Falls = 62, Dust = 7,
			Rim = { Fill = 0.3, Holds = 1, Alpha = 0.75 }, -- how dark they stand, seconds (the server's stun is 1.2)
		},
		Dodge = { Most = { [0] = 1, 2, 3, 4 }, Wide = 0.09, Alpha = 0.15, Gone = 0.3, High = 0.75, Remember = 0.6, Back = 0.15, Cut = 0.5 }, -- studs above the ground; seconds a dash is remembered; else seconds back along their speed; what is left of the cut that missed
		Puffs = {
			Spark = { Asset = "Spark", Life = { 0.16, 0.34 }, Speed = { 12, 26 }, Spread = 38, Drag = 3, Rise = -46, Size = { 0.1, 0.04 }, Alpha = { 0, 0.2 }, Emission = 0.6, Velocity = true, Squash = 1.5, Colors = { S.Cut, S.Force }, ZOffset = 0.8, Count = { [0] = 0, 4, 7, 10 } },
			Skid = { Asset = "Spark", Life = { 0.14, 0.26 }, Speed = { 16, 32 }, Spread = 7, Drag = 3, Rise = -20, Size = { 0.09, 0.03 }, Alpha = { 0, 0.2 }, Emission = 0.6, Velocity = true, Squash = 1.8, Colors = { S.Cut, S.Force }, ZOffset = 0.8, Count = { [0] = 0, 4, 7, 11 } },
			Chip = { Asset = "Spark", Life = { 0.2, 0.34 }, Speed = { 8, 16 }, Spread = 50, Drag = 2, Rise = -60, Squash = 1, Size = { 0.1, 0.06 }, Alpha = { 0, 0.1 }, Emission = 0.1, Velocity = true, Colors = { S.Force, DUST }, ZOffset = 0.8, Count = { [0] = 0, 2, 3, 5 } },
			Dust = { Asset = "Dust", Lit = true, Life = { 0.3, 0.55 }, Speed = { 4, 10 }, Spread = 30, Drag = 5, Rise = -2, Size = { 0.5, 1.5 }, Alpha = { 0.5, 1 }, Emission = 0, Colors = { DUST }, ZOffset = 0.2, Count = { [0] = 0, 1, 1, 1 } },
			Low = { Asset = "Dust", Lit = true, Life = { 0.35, 0.55 }, Speed = { 1, 4 }, Spread = 28, Drag = 5, Rise = 0, Size = { 1.3, 3 }, Alpha = { 0.1, 1 }, Emission = 0, Colors = { DUST }, ZOffset = 0.2, Count = { [0] = 0, 4, 6, 9 } },
			Grit = { Asset = "PlainGrass", Lit = true, Life = { 0.35, 0.6 }, Speed = { 5, 11 }, Spread = 30, Drag = 1, Rise = -40, Turn = 360, Size = { 0.2, 0.14 }, Alpha = { 0, 0 }, Hold = true, Emission = 0, Colors = { SOIL }, ZOffset = 0.3, Count = { [0] = 0, 1, 1, 2 } },
		},
	},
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

	-- The fire as a heavy strike (owner, Dec 30: the feeling of Yamamoto's last sword, "fickle magic that burns uncontrolably"): StrikeFire draws it.
	fireHeavy = {
		Name = "Fire", Element = "FireHeavy", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "FireTongue", "FireBlade", "FireEdge", "FireWake", "FireEaten", "FireDry", "FirePillar" },
		Fits = { "Wake.Layers.Wide", "Glow.Size", "Line.Long", "Dry.Size", "Fan.Rows.Away", "Fan.Rows.Wide", "Pool.Size" }, -- what follows the size of the weapon (Schools.WeaponSize)
		Forms = {
			point = { ["Wake.Layers.Wide"] = 0.6, ["Jets.Side"] = 0.15, ["Jets.Up"] = 0.2, ["Fan.JetSize"] = 0.8, ["Fan.Rows.Wide"] = 0.22, ["Fan.Rows.Size"] = 0.5, ["Fan.Rows.Away"] = 1.45, ["Pool.Size"] = 0.7, ["Line.Long"] = 0.6 },
			thin = { ["Wake.Layers.Wide"] = 0.6, ["Jets.Size"] = 0.7, ["Jets.Side"] = 1.3, ["Jets.Up"] = 0.7, ["Fan.JetSize"] = 0.62, ["Fan.Rows.Wide"] = 1.15, ["Fan.Rows.Size"] = 0.52, ["Fan.Rows.Away"] = 0.85, ["Pool.Size"] = 0.8, ["Line.Wide"] = 0.7 },
			blunt = { ["Wake.Layers.Wide"] = 1.15, ["Jets.Up"] = 0.3, ["Jets.Side"] = 1.6, ["Jets.Size"] = 0.85, ["Fan.JetSize"] = 0.62, ["Fan.Rows.Wide"] = 1.55, ["Fan.Rows.Size"] = 0.66, ["Fan.Rows.Away"] = 0.85, ["Dry.Size"] = 1.1, ["Line.Long"] = 0.75, ["Line.Wide"] = 1.5 },
		},
		Cut = { Body = S.FireCore, Rim = S.FireHot, Linger = { 0.1, 0.14 }, Width = 0.12, Emission = 0.8 },
		Light = { Color = S.FireHot, Brightness = 4, Day = 0.75, Range = 30, Fade = 0.6 },
		Along = 1, Cap = { [0] = 1, 2, 3, 4 }, -- struck ones at once
		Lasts = 2.4, Rejoin = 6, TouchSize = 7, -- seconds after the last hit until it lets go of them; studs they may walk before it starts anew
		-- the air it cut: a hair of heat and soot
		Wake = {
			Element = "FireWake", Cap = { [0] = 1, 2, 4, 6 }, Pieces = { [0] = 5, 8, 12, 16 }, Piece = 1.1, Picture = 10, Life = 0.2, Swell = 0.12, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8,
			Layers = { { Picture = "FireWake", Tint = WHITE, Emission = 0.05, Night = 0.25, Wide = 2.8, Out = 0.15, Alpha = 0, Ends = 1, Z = 0, Flow = 0.35, Bright = 1.3 } },
		},
		Blade = {
			Tint = WHITE, Emission = 0.7, Bright = { 1.2, 1.7 }, Dull = 0.7, Cooled = 0.5, Wide = 1.1, Shown = 0.55, Rim = { Tint = S.Fire:Lerp(S.FireHot, 0.8), Emission = 1, Wide = 1.5, Past = 0.15, Alpha = 0 }, Most = 6, Stays = 1.7, Leaves = 0.5, -- Shown = share of the blade the trail of a light cut covers
			Heat = { 0.25, 0.5, 0.75, 1 }, HazeEvery = { [0] = 0.4, 0.22, 0.14, 0.1 }, -- how hot it is before the first hit, after the first, second, third
		},
		Glow = { -- what the hot cut lights: first, second, third hit
			{ Size = 7, Strong = 0.32, Lives = 0.45, Light = { Color = S.Fire:Lerp(S.FireHot, 0.25), Brightness = 5, Range = 14, Fade = 0.35 } },
			{ Size = 9, Strong = 0.4, Lives = 0.5, Light = { Color = S.Fire:Lerp(S.FireHot, 0.25), Brightness = 6.5, Range = 17, Fade = 0.4 } },
			{ Size = 11, Strong = 0.48, Lives = 0.55, Light = { Color = S.Fire:Lerp(S.FireHot, 0.25), Brightness = 8, Range = 20, Fade = 0.45 } },
		},
		Air = { Most = { [0] = 0, 0, 9, 16 }, Beyond = 0.8, Rise = 1.1 }, -- glass that bends what is behind it: how many at once, studs beyond what burns, studs a second
		Jets = { Side = 0.75, Up = 1, Count = { [0] = 2, 3, 4, 6 }, Size = { 0.8, 1.05, 1.3 }, Haze = { [0] = 0, 1, 2, 3 } }, -- out of their back: first, second, third hit
		Line = { Core = WHITE, Glow = S.Fire, Emission = 0.9, Long = 2.6, Wide = 0.2, Holds = 0.08, Life = 0.24 },
		Hole = {
			White = 0.42, Cut = 0.3, -- seconds the cut in them stays white hot, studs it is wide
			Most = 4, Size = 0.85, Grows = 0.55, Glows = 0.9, Cools = 0.8, Leaves = 0.5, Tint = WHITE, Cold = Color3.new(0.55, 0.5, 0.48), Emission = 0.1, Bright = 2.1, 
			Limbs = { "UpperTorso", "LowerTorso", "RightUpperArm", "LeftUpperArm", "RightUpperLeg", "LeftUpperLeg" },
		},
		Dry = { Size = { 2.6, 3.8, 5, 8.5 }, Strong = 0.85, Tint = Color3.new(0.82, 0.8, 0.78), Stays = 2.5 },
		-- the power move. Looks only: the damage is the server's and already done
		Fan = {
			Jets = { [0] = 4, 6, 9, 12 }, JetSize = 2, Foot = 0.42, Own = 0.6, Before = 0.4, Close = 26, Leans = 9, Haze = { [0] = 0, 3, 6, 9 },
			Rows = { -- seconds, studs behind them, studs to either side
				{ At = 0, Away = 1.6, Wide = 1.6, Size = { 6, 8 }, Count = { [0] = 1, 2, 3, 3 } },
				{ At = 0.05, Away = 2.4, Wide = 2.2, Size = { 7, 10 }, Count = { [0] = 1, 3, 4, 5 } },
				{ At = 0.12, Away = 3, Wide = 2.6, Size = { 7.5, 11 }, Count = { [0] = 1, 3, 5, 7 } },
			},
		},
		Last = { -- the fire is drawn back into them
			Falls = 0.62, In = 0.4, Dim = 0.75, Behind = 1.1, Reach = 9, -- seconds until it turns round, how long it takes; how much of the dark; studs behind them; studs away it still catches fire
			Flames = { [0] = 4, 10, 18, 26 }, Count = { [0] = 5, 10, 16, 24 }, Shakes = { [0] = 1, 2, 4, 6 },
			Light = { Color = S.Fire:Lerp(S.FireHot, 0.3), Brightness = 6, Range = 22, Fade = 0.2 },
		},
		Pool = { Tint = S.Fire:Lerp(S.FireHot, 0.2), Emission = 0.7, Bright = 0.8, Alpha = 0.58, Size = 18, Rises = 0.24, Lives = 1 }, -- light on the grass
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.2, 0.18, -0.35 }, DarkNight = { -0.05, 0.08, -0.4 }, Hard = { 0, 0, 0 }, HardNight = { 0, 0, 0 }, After = { 0.03, 0.12, 0.12 }, Tint = Color3.new(1, 0.93, 0.84), AfterFor = 0.4 },
		Puffs = {
			Jet = { Asset = "FireTongue", Flipbook = 8, Velocity = true, Squash = 0.25, Life = { 0.26, 0.42 }, Speed = { 9, 17 }, Spread = 10, Drag = 4, Size = { 2.6, 3.4 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.2, Colors = { WHITE }, ZOffset = 0.2, Count = { [0] = 1, 1, 1, 1 } },
			Ember = { Asset = "Spark", Squash = 1.5, Life = { 0.15, 0.19 }, Speed = { 23, 27 }, Spread = 4, Size = { 0.17, 0.05 }, Alpha = { 0, 0 }, Emission = 0.8, Bright = 2.4, Velocity = true, Colors = { S.Fire, S.FireHot }, ZOffset = 0.5, Count = { [0] = 1, 1, 1, 1 } },
			Back = { Asset = "FireTongue", Flipbook = 8, Velocity = true, Squash = 0.35, Life = { 0.2, 0.26 }, Speed = { 24, 30 }, Spread = 3, Drag = 0, Size = { 3.2, 1.2 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.12, Bright = 1.25, Colors = { WHITE }, ZOffset = 0.3, Count = { [0] = 1, 1, 1, 1 } },
			Pillar = { Asset = "FirePillar", Flipbook = 4, Upright = true, Life = { 0.62, 0.85 }, Speed = { 0.5, 1.5 }, Spread = 3, Size = { 10, 11 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.15, Bright = 1.15, Colors = { WHITE }, ZOffset = 0, Count = { [0] = 1, 1, 1, 1 } },
		},
	},

	-- The sea as a heavy strike (owner, Dec 30: the pressure of the ocean, the weapon a whip of water): StrikeSea draws it.
	seaHeavy = { -- the power of the sea in your hands (owner, Dec 30: a mix of the burst main, the wave on the wall and the breaker, fitted to the swings; no whip, no pool)
		Name = "Sea", Element = "SeaHeavy", OwnHit = true, NoLines = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "SeaTorn", "SeaJet", "SeaMist", "SeaBand" },
		Fits = { "Wake.Layers.Wide", "Breaker.High", "Breaker.Deep", "Main.Long", "Main.Layers.Wide", "Wall.Half", "Wall.Columns.High", "Wall.Columns.Wide", "Wall.Columns.At", { "Wall.Sinks", 5 } }, -- what follows the size of the weapon (Schools.WeaponSize)
		Forms = {
			point = { ["Wake.Layers.Wide"] = 0.6, ["Main.Layers.Wide"] = 0.72 }, -- its last blow is Pierce and no wall
			thin = { ["Wake.Layers.Wide"] = 0.6, ["Breaker.High"] = 0.8, ["Breaker.Size"] = 0.72, ["Wall.Half"] = 0.8, ["Wall.Columns.High"] = 0.62, ["Wall.Columns.Wide"] = 0.42, ["Wall.Columns.At"] = 0.95, ["Wall.Size"] = 0.55, ["Wall.Tall"] = 0.5, ["Wall.Lean"] = 0.7, ["Wall.Tears"] = 0.75 },
			blunt = { ["Wake.Layers.Wide"] = 1.2, ["Breaker.High"] = 0.72, ["Breaker.Size"] = 1.2, ["Wall.Half"] = 1.25, ["Wall.Columns.High"] = 0.36, ["Wall.Columns.Wide"] = 1.45, ["Wall.Columns.At"] = 1.35, ["Wall.Tall"] = 0.44, ["Wall.Size"] = 1.35, ["Wall.Sinks"] = 1.5 },
		},
		Cut = { Body = S.SeaPale, Rim = S.SeaFoam, Linger = { 0.05, 0.06 }, Width = 0.1, Emission = 0.1 },
		Along = 1, Cap = { [0] = 1, 2, 3, 4 }, Lasts = 1.5, -- struck ones at once; seconds a combo waits for its next hit
		Wake = { -- the water the blade drags: a hard white lip, torn behind it
			Element = "SeaWake", Cap = { [0] = 1, 2, 4, 6 }, Pieces = { [0] = 5, 8, 12, 16 }, Piece = 1.1, Picture = 9, Life = 0.08, Swell = 0.25, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8, Crescent = true,
			Layers = { { Picture = "SeaBand", Tint = WHITE, Dull = 0.5, Emission = 0, Wide = 2.4, Out = 0.15, Alpha = 0, Ends = 1, Z = 0, Flow = -2.5 } },
		},
		Fling = { Speed = 60, Every = 1.3, Most = { [0] = 0, 4, 8, 12 }, Clear = 3 }, -- torn off the blade while it is faster than Speed (studs a second), one mass every so many studs; never within Clear studs of the one who strikes
		Rising = 0.5, -- a cut that goes up by this share is a burst main; so is a thrust, and the third hit whatever its cut
		-- Breaker: a level or falling cut carries a breaking wave on, through them, after the blade has stopped on them
		Breaker = {
			Seconds = 0.12, Beats = { [0] = 1, 3, 5, 7 }, Each = { [0] = 1, 2, 4, 6 }, From = -2.2, Reach = 2.2, Deep = 2.2, High = { 2.6, 3.4, 4 }, Foot = -1.7, -- for how long, how often, how many masses a beat; starts so far before them, its front runs so far on; how deep and how tall it stands (first, second, third hit)
			Curl = 0.35, Size = { 0.85, 1, 1.15 }, Lean = { 24, 30, 34 },
		},
		-- Main: dead straight, white, opened like a tap and shut as hard
		Main = {
			Opens = 0.03, Runs = 0.2, Shuts = 0.07, Long = 5.5, From = -2.4, Speed = 170, Picture = 13, Up = 0.55, Lean = 40,
			Layers = { { Wide = 1.9, Z = 0.3, Level = 0, Alpha = 0 }, { Wide = 3.4, Z = -0.6, Level = 2, Alpha = 0.45 } },
			Beats = { [0] = 1, 3, 5, 8 }, Side = 0.1, Rim = 0.7, Turn = 0.75, Past = 1.2, -- how often water is thrown while it runs: where it meets them it is torn apart round them (that far before them, that far from its middle, so much sideways for one part on), on behind their back
		},
		Pierce = { -- the last blow of a thrusting weapon: the same jet, drilled through them, longer and harder
			Opens = 0.03, Runs = 0.3, Shuts = 0.08, Long = 5, From = -2.2, Speed = 230, Picture = 13, Up = 0, Lean = 46,
			Layers = { { Wide = 1.7, Z = 0.9, Level = 0, Alpha = 0 }, { Wide = 2.6, Z = -0.6, Level = 2, Alpha = 0.45 } },
			Beats = { [0] = 2, 5, 8, 12 }, Side = 0.1, Rim = 0.4, Turn = 0.45, Past = 0.3, Torn = 1.9, Parts = 0.25, Out = { "Skin" }, -- Parts = only for that share of it something goes sideways; Out = what flies on behind them
		},
		-- Wall: the last blow. A wave that is stopped dead and has only one way left, straight up
		Wall = {
			Tall = 1,
			Seconds = 0.09, Beats = { [0] = 2, 4, 6, 9 }, Each = { [0] = 1, 2, 5, 8 }, Half = 3.4, Behind = 2.3, Size = { 1.5, 0.9 }, Lean = 46, Sinks = 0.8, -- half its breadth across the blow, studs behind the middle of them, size in its middle and at its ends
			Columns = { { At = 0, High = 19, Wide = 3.6 }, { At = -1.7, High = 13, Wide = 3 }, { At = 1.8, High = 11, Wide = 3 }, { At = 0.6, High = 8, Wide = 4.4 } }, From = { [0] = 1, 2, 3, 4 }, -- the mass in its middle: how many, by quality
			Up = 0.06, Stands = 0.02, Tears = 0.14, Speed = 120, Picture = 14, Alpha = 0.05,
		},
		Air = { Most = { [0] = 0, 0, 3, 5 }, Beyond = 0.8, Rise = 2 },
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.045, 0.05, -0.1 }, DarkNight = { -0.02, 0.03, -0.1 }, Hard = { 0, 0, 0 }, HardNight = { 0, 0, 0 }, After = { 0, 0, 0 }, Tint = Color3.new(0.9, 0.97, 1) },
		Send = { Strength = 1, Size = 6, Seconds = 0.5 },
		Puffs = { -- one mass = one picture of some hundred drops that tears as it flies
			Rush = { Asset = "SeaTorn", Flipbook = 4, Velocity = true, Squash = 0.55, Life = { 0.13, 0.21 }, Speed = { 40, 58 }, Spread = 8, Drag = 8, Rise = -16, Size = { 2.5, 3.9 }, Alpha = { 0, 0 }, Emission = 0, Lit = 0.7, Colors = { WHITE }, ZOffset = 0, Count = { [0] = 1, 1, 1, 1 } },
			Foot = { Asset = "SeaTorn", Flipbook = 4, Velocity = true, Squash = 0.55, Life = { 0.13, 0.21 }, Speed = { 26, 38 }, Spread = 8, Drag = 8, Rise = -16, Size = { 2.5, 3.9 }, Alpha = { 0, 0 }, Emission = 0, Lit = 0.7, Colors = { S.SeaShade }, ZOffset = 0, Count = { [0] = 1, 1, 1, 1 } },
			Fling = { Asset = "SeaTorn", Flipbook = 4, Velocity = true, Squash = 0.7, Life = { 0.12, 0.2 }, Speed = { 40, 70 }, Spread = 6, Drag = 7, Rise = -12, Size = { 1.5, 2.4 }, Alpha = { 0.05, 0.2 }, Emission = 0, Lit = 0.7, Colors = { WHITE }, ZOffset = 0, Count = { [0] = 1, 1, 1, 1 } },
			Side = { Asset = "SeaTorn", Flipbook = 4, Velocity = true, Squash = 1.3, Life = { 0.09, 0.16 }, Speed = { 38, 62 }, Spread = 9, Drag = 8, Rise = -14, Size = { 0.9, 1.7 }, Alpha = { 0, 0.1 }, Emission = 0, Lit = 0.7, Colors = { WHITE }, ZOffset = 0.2, Count = { [0] = 1, 1, 2, 3 } },
			Past = { Asset = "SeaTorn", Flipbook = 4, Velocity = true, Squash = 0.8, Life = { 0.16, 0.3 }, Speed = { 24, 44 }, Spread = 24, Drag = 8, Rise = -14, Size = { 2, 3.8 }, Alpha = { 0, 0.1 }, Emission = 0, Lit = 0.7, Colors = { WHITE }, ZOffset = 0, Count = { [0] = 1, 1, 2, 2 } },
			Skin = { Asset = "SeaTorn", Flipbook = 4, Velocity = true, Squash = 1.2, Life = { 0.08, 0.14 }, Speed = { 50, 80 }, Spread = 3, Drag = 9, Rise = -14, Size = { 1.2, 2.2 }, Alpha = { 0, 0.1 }, Emission = 0, Lit = 0.7, Colors = { WHITE }, ZOffset = 0.5, Count = { [0] = 1, 1, 2, 2 } },
			Peak = { Asset = "SeaTorn", Flipbook = 4, Velocity = true, Squash = 0.75, Life = { 0.24, 0.4 }, Speed = { 48, 96 }, Spread = 4, Drag = 1.6, Rise = -52, Size = { 2.2, 3.6 }, Alpha = { 0, 0.1 }, Emission = 0, Lit = 0.7, Colors = { WHITE }, ZOffset = 0, Count = { [0] = 1, 1, 1, 1 } },
			Up = { Asset = "SeaTorn", Flipbook = 4, Velocity = true, Squash = 0.65, Life = { 0.14, 0.26 }, Speed = { 36, 66 }, Spread = 4, Drag = 1.6, Rise = -52, Size = { 2.4, 3.8 }, Alpha = { 0, 0.1 }, Emission = 0, Lit = 0.7, Colors = { WHITE }, ZOffset = 0, Count = { [0] = 1, 1, 1, 1 } },
			Low = { Asset = "SeaTorn", Flipbook = 4, Velocity = true, Squash = 0.4, Life = { 0.08, 0.14 }, Speed = { 12, 30 }, Spread = 4, Drag = 1.6, Rise = -52, Size = { 2, 3 }, Alpha = { 0, 0.1 }, Emission = 0, Lit = 0.7, Colors = { S.SeaShade }, ZOffset = 0, Count = { [0] = 1, 1, 1, 1 } },
			Mist = { Asset = "SeaMist", Life = { 0.3, 0.6 }, Speed = { 6, 16 }, Spread = 40, Drag = 4, Rise = -2, Turn = 180, Size = { 2.4, 5.5 }, Alpha = { 0.6, 0.85 }, Emission = 0, Lit = 0.7, Colors = { WHITE }, ZOffset = -0.5, Count = { [0] = 0, 1, 1, 1 } },
		},
	},

	-- Holy as a heavy strike (owner, Dec 30: chains from the heavens, no gore): StrikeHoly draws it. Pairs { day, night }.
	holyHeavy = {
		Reads = READS,
		Name = "Holy", Element = "HolyHeavy", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "HolyChain", "HolyCuff", "HolyShaft", "HolyFall", "HolyPool", "HolyBand" },
		Fits = { "Wake.Layers.Wide", "Chain.Wide", "Fall.Layers.Wide", "Pool.Size" }, -- what follows the size of the weapon (Schools.WeaponSize)
		Cut = { Body = S.HolyCore, Rim = S.Holy, Linger = { 0.05, 0.06 }, Width = 0.12, Emission = 0.3 },
		Along = 1, Cap = { [0] = 1, 2, 3, 4 }, -- struck ones at once
		Lasts = 1.8, Rejoin = 6, -- seconds the chains wait for another hit; studs they may walk before new ones start
		Limbs = { "UpperTorso", "LowerTorso", "RightLowerArm", "LeftLowerArm", "RightUpperArm", "LeftUpperArm", "RightUpperLeg", "LeftUpperLeg" },
		Wake = {
			Element = "HolyWake", Cap = { [0] = 1, 2, 4, 6 }, Pieces = { [0] = 5, 8, 12, 16 }, Piece = 1.1, Picture = 9, Life = 0.22, Swell = 0, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8,
			Layers = { { Picture = "HolyBand", Tint = WHITE, Emission = 0.25, Night = 0.8, Wide = 2, Out = 0.1, Alpha = 0.05, Ends = 1, Z = 0, Flow = 0 } },
		},
		Chain = {
			Tint = WHITE, Emission = { 0.05, 0.3 }, Bright = { 1, 1.1 }, Wide = 0.85, Picture = 3.4, High = 30, -- studs: its width, one picture of four links, how far up it hangs
			Calm = 0.2, Changes = 9, Sees = { 0.3, 0.5, 0.65, 0.8, 0.9, 1 }, Over = Vector3.new(11, 0, -1.5), Rests = { Wide = 0.6, Seen = 0.5 }, Falls = 0.07, Shuts = 0.06, Trembles = 0.12, Leaves = 0.2, Cuff = { 0.8, 1.45 }, Most = { [0] = 4, 4, 5, 5 }, -- seconds: down from the sky, the shackle shuts, it shakes; it is gone; its length and width
			-- which limb, which way the last blow drags it (right, up, forward of the one who is hit), where from in the sky, the joints it drags (WeaponAnims' angles), how far along the limb
			Holds = {
				{ Limb = "RightLowerArm", Out = Vector3.new(15, 8, 1), Sky = Vector3.new(4, 0, -5), Pose = { RS = { 0, 0, 112 }, RE = { 0, 0, 0 }, RW = { 0, 0, 0 } }, At = -0.3 },
				{ Limb = "LeftLowerArm", Out = Vector3.new(-15, 8, 1), Sky = Vector3.new(-4, 0, -5), Pose = { LS = { 0, 0, -112 }, LE = { 0, 0, 0 }, LW = { 0, 0, 0 } }, At = -0.3 },
				{ Limb = "LeftLowerLeg", Out = Vector3.new(-14, -1.2, -3), Sky = Vector3.new(-7, 0, -8), Pose = { LH = { 0, 0, -20 }, LK = { 0, 0, 0 } }, At = -0.3 },
				{ Limb = "RightLowerLeg", Out = Vector3.new(14, -1.2, -3), Sky = Vector3.new(7, 0, -8), Pose = { RH = { 0, 0, 20 }, RK = { 0, 0, 0 } }, At = -0.3 },
				{ Limb = "UpperTorso", Out = Vector3.new(0, 6, -15), Sky = Vector3.new(0, 0, -9), Pose = {}, At = 0, Cuff = 1.9 },
			},
			Tug = 0.45, -- how far a limb is jerked towards that pose when the shackle shuts
		},
		Doom = { Waits = 0.17, Wrench = 0.07, First = 0.72, Holds = 0.55, Further = 0.3 }, -- the last hit: the light comes; its blow jerks every chain its own way (First = that share of the pose), they go on pulling (owner, Dec 30: longer), then the shackles break
		Fall = {
			High = 34, Behind = 0.6, Hush = 0.12, Drops = 0.07, Stays = 0.44, Leaves = 0.24, Tint = WHITE,
			Layers = {
				{ Picture = "HolyShaft", From = 0, Wide = 6.8, Emission = { 0.06, 0.6 }, Bright = { 0.95, 0.9 }, Alpha = 0.05, Z = -1.2 },
				{ Picture = "HolyFall", From = 1, Wide = 4.2, Emission = { 0.3, 1 }, Bright = { 1.2, 1 }, Alpha = 0.1, Z = -0.6, Runs = 3, Tiles = 0.3 },
				{ Picture = "HolyShaft", From = 2, Wide = 4.5, Emission = { 0.2, 0.8 }, Bright = { 1, 0.8 }, Alpha = 0.72, Z = 2.2 }, -- a breath of it in front of them
			},
		},
		Pool = { Tint = WHITE, Emission = { 0.08, 0.7 }, Bright = { 0.9, 0.8 }, Size = { 2.2, 3, 3.8 }, Alpha = 0.35, Out = 8.5, Lasts = 0.85 },
		Rise = { Count = { [0] = 0, 5, 10, 16 }, For = 0.5 },
		Light = { Color = S.HolyLight:Lerp(S.HolyCore, 0.45), Brightness = 2, Range = 18, Fade = 0.7, Rise = 0.05 },
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.14, 0.1, -0.12 }, DarkNight = { -0.03, 0.04, -0.1 }, Hard = { 0, 0, 0 }, HardNight = { 0, 0, 0 }, After = { 0, 0, 0 }, Tint = Color3.new(1, 0.95, 0.86) },
		Send = { Strength = 1, Size = 4, Seconds = 0.8 },
		Puffs = {
			Glint = { Asset = "StrikeGlow", Velocity = true, Life = { 0.25, 0.55 }, Speed = { 6, 16 }, Spread = 45, Drag = 3, Rise = -4, Size = { 0.2, 0.05 }, Alpha = { 0, 0.4 }, Emission = 0.6, Bright = 1.6, Colors = { S.HolyCore, S.Holy }, ZOffset = 0.5, Count = { [0] = 1, 4, 7, 10 } },
			Mote = { Asset = "StrikeGlow", Life = { 0.7, 1.2 }, Speed = { 0.8, 2.4 }, Spread = 20, Rise = 2.5, Size = { 0.16, 0.04 }, Alpha = { 0.05, 0.6 }, Emission = 0.7, Bright = 1.7, Colors = { S.HolyCore, S.Holy }, ZOffset = 0.5, Count = { [0] = 0, 1, 1, 2 } },
		},
	},

	-- Blood as a heavy strike (owner, Dec 30: stays as liked, only finished better): StrikeBlood adds a leash. What is not here comes from
	-- StrikeData.Schools.Rows.blood, the approved look.
	bloodHeavy = {
		Element = "BloodHeavy", NoSparks = true, BigFrom = BigFrom,
		Needs = { "BloodBand", "BloodThread", "BloodCoat", "BloodPool" }, -- a key that is not here comes from Schools.Rows.blood
		Fits = { "Wake.Layers.Wide", "Reach", "Pool.Size", "Pool.Lift.High" }, -- what follows the size of the weapon (Schools.WeaponSize)
		Along = 1,
		Wake = { -- the liquid the blade drags
			Element = "BloodWake", Cap = { [0] = 1, 2, 4, 6 }, Pieces = { [0] = 5, 8, 12, 16 }, Piece = 1.1, Picture = 8, Life = 0.24, Swell = 0.1, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8,
			Layers = { { Picture = "BloodBand", Tint = WHITE, Dull = 0.35, Emission = 0, Wide = 1.25, Out = 0.08, Alpha = 0, Ends = 1, Z = 0, Flow = 0.35 } },
		},
		Life = 2.4, -- seconds after the last hit before what is on their back runs off
		Reach = { 1, 1.3 }, -- how big a splash is, light to heavy
		Cling = { From = 0.26, Takes = 0.24, Spread = 0.3, High = { -0.2, 0.45 }, Long = 1.75, Off = 0.85, Hangs = 0.9, Runs = 0.35 }, -- seconds in the air, until it lies on them; studs: how far apart two splashes lie, how high, how long a finger is, how far off the body's middle, how far its ends hang, studs a second they go on running
		Pool = { Element = "BloodPool", Cap = { [0] = 1, 2, 3, 4 }, -- and what runs off them gathers behind them, more with every hit, until the last blow lifts it (owner, Dec 30)
			Behind = 1.7, Size = { 1.7, 2.5, 3.3 }, After = 0.42, Pace = 5, Tint = WHITE, Night = 0.4, Sinks = 0.6, -- studs behind them, studs from its middle to its edge by hit, seconds until the first of it is down, how fast it spreads
			Runs = { Count = { [0] = 0, 1, 2, 3 }, Wide = 0.42, Apart = 0.8, Speed = 1.6, Falls = 0.2 }, -- threads from their back into it
			Lift = { Waits = 0.12, Time = 0.5, Threads = { [0] = 1, 2, 3, 4 }, Wide = 0.85, High = 4.6, Behind = 0.6, Turns = 5 }, -- the last blow: it rises to where the rest of it gathers (Return.Over, Return.Behind)
		},
		Drink = { Element = "BloodDrink", Cap = { [0] = 1, 2, 3, 4 }, After = 0.42, Tint = WHITE, Night = 0.3, Wide = 0.85, Comes = 0.16, Stays = 0.28, Soaks = 0.3 },
		Take = { -- from the hilt up the arm into the chest; looks only, it heals nobody
			After = 0.26, Threads = { [0] = 1, 2, 3, 4 }, Tint = WHITE, Night = 0.3, Wide = 0.5, Runs = 0.2, Sinks = 0.22, Heart = Vector3.new(0, 0.55, -0.3), -- seconds; where the chest is, seen from the body's middle
			BeatFrom = 1, Beats = 0.3, Beat = S.BloodEdge, Deep = 0.4, -- the body takes its colour once
		},
	},

	-- Nature (owner, Dec 30: only the storm of petals, nothing that sprouts from the floor; it changes with the place and the season). StrikeNature draws it.
	natureHeavy = {
		Name = "Nature", Element = "NatureHeavy", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "NaturePetal", "NaturePetalStream", "NatureLeaf", "NatureLeafStream", "NatureNeedle", "NatureNeedleStream", "NatureSeed", "NatureSeedStream", "NatureBloom", "NatureBloomStream" },
		Fits = { "Wake.Layers.Wide", "Circle.Wide", "River.Wide", "River.High" }, -- what follows the size of the weapon (Schools.WeaponSize)
		Forms = {
			point = { ["Wake.Layers.Wide"] = 0.6, ["River.Wide"] = 0.6, ["Circle.Wide"] = 0.85 },
			thin = { ["Wake.Layers.Wide"] = 0.65, ["River.High"] = 0.75, ["River.Wide"] = 0.8 },
			blunt = { ["Wake.Layers.Wide"] = 1.15, ["River.High"] = 0.7, ["River.Wide"] = 1.3 },
		},
		Cut = { Body = S.Petal, Rim = S.PetalDeep, Linger = { 0.05, 0.06 }, Width = 0.12, Emission = 0.1 },
		Along = 1, Cap = { [0] = 1, 2, 2, 3 }, Night = 0.4, -- struck ones at once; how much darker petals are at night
		Lasts = 1.5, Loose = 1.1, -- seconds the storm waits for another hit; studs of the blade's way between two loose petals
		-- what flies: its shape (two pictures each, painted without colour), its three colours, how big single ones are, how fast they fall
		Kinds = {
			cherry = { Shape = "Petal", Tints = S.NatureCherry, Big = 1, Falls = 1 },
			wild = { Shape = "Petal", Tints = S.NatureWild, Big = 1, Falls = 1 },
			heather = { Shape = "Petal", Tints = S.NatureHeather, Big = 0.8, Falls = 1 },
			green = { Shape = "Leaf", Tints = S.NatureGreen, Big = 1.1, Falls = 1.1 },
			deep = { Shape = "Leaf", Tints = S.NatureDeep, Big = 1.25, Falls = 1.1 },
			gold = { Shape = "Leaf", Tints = S.NatureGold, Big = 1.15, Falls = 1.1 },
			copper = { Shape = "Leaf", Tints = S.NatureCopper, Big = 1.25, Falls = 1.1 },
			pine = { Shape = "Needle", Tints = S.NaturePine, Big = 1.1, Falls = 1.6 },
			frost = { Shape = "Needle", Tints = S.NatureFrost, Big = 1.1, Falls = 1.3 },
			down = { Shape = "Seed", Tints = S.NatureDown, Big = 1.1, Falls = 0.35 },
			straw = { Shape = "Seed", Tints = S.NatureStraw, Big = 1, Falls = 0.5 },
			snow = { Shape = "Bloom", Tints = S.NatureSnow, Big = 1.05, Falls = 0.7 },
		},
		-- which of them, by the grass that grows there (GrassBiomes.Sets): spring, summer, autumn, winter (WorldTime)
		Where = {
			Meadow = { "cherry", "wild", "gold", "snow" },
			Lush = { "green", "wild", "gold", "snow" },
			Causse = { "cherry", "straw", "gold", "frost" },
			Coast = { "down", "down", "straw", "frost" },
			Heath = { "heather", "heather", "copper", "frost" },
			Ash = { "straw", "straw", "straw", "frost" },
			Marsh = { "green", "down", "gold", "frost" },
			Upland = { "wild", "pine", "copper", "snow" },
			Alpine = { "pine", "pine", "pine", "snow" },
			Forest = { "green", "deep", "copper", "frost" },
			Bank = { "green", "down", "gold", "snow" },
			Dune = { "straw", "straw", "straw", "frost" },
		},
		Wake = { -- the blade comes apart: two sheets of petals behind it
			Element = "NatureWake", Cap = { [0] = 1, 2, 4, 6 }, Pieces = { [0] = 5, 8, 12, 16 }, Piece = 1.1, Picture = 7, Life = 0.42, Swell = 0.7, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.6, Corner = 0.8,
			Layers = {
				{ Picture = "NaturePetalStream", Tint = WHITE, Dull = 0.4, Emission = 0.08, Wide = 2.6, Out = 0.15, Alpha = 0, Ends = 1, Z = 0.1, Flow = 0.5 },
				{ Picture = "NaturePetalStream", Tint = WHITE, Dull = 0.4, Emission = 0.08, Wide = 3.8, Out = 0.15, Alpha = 0, Ends = 1, Z = 0, Flow = 0.9, From = 1 },
			},
		},
		Wind = { Parts = { [0] = 2, 3, 4, 4 }, Segments = { [0] = 5, 6, 8, 8 }, Picture = 8, Emission = 0.05 }, -- one ribbon of it; studs one picture is long
		Circle = { Most = { [0] = 1, 2, 3, 4 }, PerHit = { [0] = 1, 1, 1, 2 }, High = { 2.3, 4, 1.1, 3.2 }, Tilt = { 0.8, -0.9, -0.5, 1.5 }, Far = { 2.4, 2.1, 2.9, 3 }, Half = 2.2, Wide = 2.6, Speed = 11, Comes = 0.25, Dies = 0.4, Rests = 0.28, Low = 0.5, Thin = 0.3 }, -- half the arc in radians; studs a second
		Shut = { Time = 0.3, Far = 0.5, Faster = 2.5 }, -- the last blow: seconds until it is shut round them, how near it comes, how much faster it flies
		River = { Count = { { [0] = 0, 1, 2, 2 }, { [0] = 1, 3, 4, 5 } }, Far = { 2, 7 }, Fan = 5, High = 19, Wide = { 1.9, 5 }, Lives = { 0.42, 1.05 }, Head = 0.55, Tail = 0.3, Turns = 0.8, Speed = 34 }, -- by a hit, after the last one
		Send = { Strength = 1, Size = 4, Seconds = 0.8 },
		Puffs = {
			Petal = { Asset = "NaturePetal", Flipbook = 4, Life = { 0.6, 1.1 }, Speed = { 8, 20 }, Spread = 38, Drag = 4, Rise = -5, Size = { 0.36, 0.3 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.05, Lit = 0.7, Turn = 200, Colors = { WHITE }, ZOffset = 0.4, Count = { [0] = 5, 12, 22, 30 } },
			Loose = { Asset = "NaturePetal", Flipbook = 4, Life = { 0.5, 0.9 }, Speed = { 0.5, 2.5 }, Spread = 180, Drag = 2, Rise = -4, Size = { 0.32, 0.26 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.05, Lit = 0.7, Turn = 200, Colors = { WHITE }, ZOffset = 0.3, Count = { [0] = 0, 1, 2, 2 } },
			Storm = { Asset = "NaturePetal", Flipbook = 4, Life = { 0.8, 1.5 }, Speed = { 12, 34 }, Spread = 42, Drag = 3, Rise = -5, Size = { 0.42, 0.34 }, Alpha = { 0, 0 }, Hold = true, Emission = 0.05, Lit = 0.7, Turn = 240, Colors = { WHITE }, ZOffset = 0.5, Count = { [0] = 16, 40, 80, 120 } },
		},
	},

	-- Death (owner, Dec 30: no reaper, no hands, no door; the essence of death forced into a body until it comes apart, then one light and it drops). StrikeDeath draws it.
	deathHeavy = {
		Name = "Death", Element = "DeathHeavy", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "DeathBand", "DeathBound", "DeathRot", "DeathShred", "DeathFlash" },
		Fits = { "Wake.Layers.Wide", "Bound.Long", "Bound.Before", "Shatter.Size", "Shatter.Far", "End.Size", { "End.Sinks", 5 }, { "End.Still", 3 } }, -- what follows the size of the weapon (Schools.WeaponSize)
		Forms = {
			point = { ["Wake.Layers.Wide"] = 0.6, ["Bound.Leans"] = 0.35, ["Shatter.Far"] = 1.1, ["Shatter.Size"] = 0.8 },
			thin = { ["Wake.Layers.Wide"] = 0.6, ["Bound.Wide"] = 0.62, ["Shatter.Size"] = 0.7 },
			blunt = { ["Wake.Layers.Wide"] = 1.15, ["Bound.Long"] = 0.85, ["Shatter.Size"] = 1.35, ["Shatter.Far"] = 0.75, ["Shatter.Lift"] = 0.6 },
		},
		Cut = { Body = S.DeathDark, Rim = S.Death, Linger = { 0.05, 0.06 }, Width = 0.1, Emission = 0 },
		Along = 1, Cap = { [0] = 1, 2, 2, 3 }, -- struck ones at once
		Lasts = 1.5, -- seconds it goes on eating without another hit
		Limbs = { "UpperTorso", "LowerTorso", "RightUpperArm", "LeftUpperLeg", "LeftUpperArm", "RightLowerArm", "RightUpperLeg", "Head", "LeftLowerArm", "LeftLowerLeg", "RightLowerLeg" }, -- the order in which it takes them
		Wake = {
			Element = "DeathWake", Cap = { [0] = 1, 2, 4, 6 }, Pieces = { [0] = 5, 8, 12, 16 }, Piece = 1.1, Picture = 8, Life = 0.2, Swell = -0.4, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8,
			Layers = { { Picture = "DeathBand", Tint = WHITE, Emission = 0, Night = 0.15, Wide = 1.9, Out = 0.1, Alpha = 0, Ends = 1, Z = 0, Flow = 0 } },
		},
		Bound = { -- straight lines through them: ruled on one side, in pieces on the other (owner, Dec 30: the primordials' bounds, entropy)
			Count = { { [0] = 1, 1, 1, 2 }, { [0] = 1, 1, 1, 1 }, { [0] = 1, 1, 2, 2 }, { [0] = 2, 3, 4, 5 } }, Most = { [0] = 4, 6, 8, 10 }, -- new ones per hit; at once
			Long = 10, Before = 4.5, Calm = 0.3, Pale = 0.8, Wide = 1.9, Picture = 29, Draws = 0.06, Up = 0.16, -- studs: whole, how much of it before them, picture; seconds to draw it; how much it climbs
			Leans = { { 0.1, 0.15, 0 }, { -0.42, 0.3, 0.5 }, { 0.5, 0.45, -0.3 }, { -0.12, 0.85, 0.9 }, { 0.3, -0.2, -1 }, { -0.62, 0.2, 0.2 }, { 0.72, 0.5, 0.1 } }, -- up, behind them, studs higher
			Runs = { 0.3, 2 }, Jumps = 0.1, Turns = 0.14, Snap = 0.1, Over = 0.12, -- how fast the disorder climbs (shares of its way a second, before and in the last blow), in jerks; seconds: they turn one way, are pulled through; the last ones come one after another
		},
		Shatter = { -- the body breaks: plates of it in its own colours, then black, out along the bounds (owner, Dec 30: more of the shattering of the victim itself)
			Count = { { [0] = 2, 4, 7, 9 }, { [0] = 2, 5, 9, 12 }, { [0] = 3, 7, 12, 15 }, { [0] = 6, 16, 28, 38 } }, Most = { [0] = 10, 28, 56, 84 }, Big = { 0.85, 1, 1.1, 1.15 }, Near = 5, -- plates per hit, of all bodies together, how big; how many limbs round the blow
			Size = { 0.75, 1.5 }, Thick = 0.16, Behind = 0.9, Lift = { 0.5, 0.65, 0.8, 1.3 }, Breaks = 0.06, Spreads = 0.05, Hangs = { 0.16, 0.5 }, Holds = 0.1, Blackens = 0.2, Lives = { 0.24, 0.5 }, Far = { 5, 10 }, Spin = 3.5, Steps = 5, Edge = 0.1, -- studs; seconds: it is out, one after another, hangs there, keeps its colour, turns black, runs out; studs it gets; jerks
		},
		Rot = { Limbs = { 3, 6, 9, 11 }, Most = { [0] = 2, 5, 8, 11 }, Weight = { 0.3, 0.48, 0.66, 0.94 }, Over = 1.22, Picture = 6, Z = 0.7, Grows = 0.12, Every = { 0.1, 0.2 }, Leaves = 0.35 }, -- limbs by hit, how black the rest of them is; seconds between two jerks
		Hide = { Fill = S.DeathDark, Edge = S.Death, Rim = 0.75, Flash = S.DeathPale },
		Jerk = { N = 26, W = 12, RS = 24, LS = 24, RE = 30, LE = 30 }, -- degrees a joint is thrown about while it eats
		Crit = { Size = 0.5, Tint = S.DeathPale:Lerp(S.Death, 0.3), Heart = 0.95, Behind = -2.2, Rim = S.DeathPale }, -- a critical's light: half as big, behind them, with a dark heart; they stand black before it with a pale rim
		End = { Waits = 0.36, Light = 0.2, Size = 15, Drops = 0.17, Sinks = 1.2, Quiet = 0.35, Still = 0.62, Rises = 0.3 }, -- seconds until everything is taken in; the one light and its studs; the body drops, how far; how long nothing moves; until they stand again
		Limp = { N = { -52, 8, 0 }, W = { -26, 0, 4 }, RS = { 8, 0, 0 }, LS = { 4, 0, 0 }, RE = { 6, 0, 0 }, LE = { 6, 0, 0 } },
		Light = { Color = S.Death, Brightness = 3, Range = 26, Fade = 0.2, Hard = 0.05, Rest = 0.8 },
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.09, 0.08, -0.3 }, DarkNight = { -0.03, 0.03, -0.25 }, Hard = { 0, 0, 0 }, HardNight = { 0, 0, 0 }, After = { 0, 0, 0 }, Tint = Color3.new(0.95, 0.94, 1) },
		Send = { Strength = 1, Size = 5, Seconds = 0.4 },
		Puffs = {
			Shred = { Asset = "DeathShred", Flipbook = 4, Life = { 0.35, 0.7 }, Speed = { 9, 20 }, Spread = 9, Drag = 1.5, Rise = 0, Size = { 0.85, 0.5 }, Alpha = { 0, 0 }, Hold = true, Emission = 0, Turn = 260, Colors = { WHITE }, ZOffset = 0.8, Count = { [0] = 1, 2, 3, 4 } },
			Drawn = { Asset = "DeathShred", Flipbook = 4, Life = { 0.2, 0.3 }, Speed = { 18, 30 }, Spread = 6, Drag = 0, Rise = 0, Size = { 0.8, 0.5 }, Alpha = { 0, 0 }, Hold = true, Emission = 0, Turn = 260, Colors = { WHITE }, ZOffset = 0.8, Count = { [0] = 1, 1, 2, 2 } },
		},
	},

	-- Force (owner's yes to the idea, Dec 30): gravity. No glow, only bent air. StrikeForce draws it.
	forceHeavy = {
		Name = "Force", Element = "ForceHeavy", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "ForceCap", "ForceRing", "ForceCrater" },
		Fits = { { "Load.Size", 2 }, { "Load.Out", 2 }, "Shove.Wide", "Shove.Far", "Slam.Wide", "Slam.Far", "Crater.Size", "Ring.Size", "Blocks.Rows.Big", "Blocks.Rows.Out", { "Knees", 3 } }, -- what follows the size of the weapon (Schools.WeaponSize)
		Forms = {
			point = { ["Blocks.Fan"] = 0.3, ["Blocks.Rows.Big"] = 0.85, ["Slam.Wide"] = 0.55, ["Shove.Wide"] = 0.55, ["Crater.Size"] = 0.8, ["Ring.Size"] = 0.7 },
			thin = { ["Blocks.Rows.Big"] = 0.62, ["Blocks.Fan"] = 1.15, ["Crater.Size"] = 0.75, ["Slam.Wide"] = 0.7, ["Load.Size"] = 0.75, ["Knees"] = 0.7 },
			blunt = { ["Blocks.Fan"] = 1.4, ["Blocks.Rows.Big"] = 1.15, ["Blocks.Rows.Out"] = 0.85, ["Slam.Wide"] = 1.15, ["Knees"] = 1.15 },
		},
		Cut = { Body = S.ForceEarth, Rim = S.ForceEarth, Linger = { 0.03, 0.04 }, Width = 0, Emission = 0 },
		Along = 1, Cap = { [0] = 1, 2, 3, 4 }, -- struck ones at once
		Lasts = 1.5, Rejoin = 5, -- seconds the ground waits for another hit; studs they may walk before it gives way anew
		Air = { Most = { [0] = 0, 0, 5, 9 }, Beyond = 0.8, Rise = -1 }, -- glass that bends what is behind it (StrikeHeavy.waver)
		Tint = WHITE, Night = 0.45, -- there is no light in it: it goes dark with the night
		Knees = { 0.25, 0.42, 0.6, 1.15 }, KneesFor = 0.45, -- studs they sink under the first, second, third hit, the last one; seconds
		Load = { Count = { { [0] = 0, 3, 6, 8 }, { [0] = 0, 3, 7, 10 }, { [0] = 0, 4, 8, 11 } }, Size = { { 0.5, 0.75 }, { 0.65, 1 }, { 0.85, 1.3 } }, Out = { 0.22, 0.42, 0.68 }, Along = { 0.62, 1.04 }, Flies = 0.07, Holds = 0.07, Misses = 0.4, Falls = 70, Jumps = { 9, 17 }, Late = 0.008, Lifts = 0.6, Slams = 0.05, Breaks = 0.6, Lasts = 1.6 }, -- stones a hit throws out of the ground: how many and how big by hit, how far from the steel they lock and between which shares of it; seconds of a swing until they are on the blade, after the hit until they let go (or after a miss), how they fall and jump; until the mass strikes the ground, until its pieces are gone; seconds they lie
		Answers = { 0.5, 0.66, 0.85 }, -- how big the ground that jumps up is at the first, the second and the third hit
		Dent = { Every = 0.035, Size = 2.6, Lasts = 0.16 }, -- the air gives way before the blade
		Shove = { Count = { [0] = 1, 1, 1, 1 }, Alpha = 0.45, Far = { 3.2, 3.7, 4.2 }, Wide = { 3, 3.9, 4.8 }, Lasts = 0.26 }, -- a light hit: pressed air goes through them and on
		Slam = { Falls = 0.05, Down = { [0] = 1, 2, 3, 4 }, Ahead = { [0] = 1, 1, 3, 3 }, Wide = 5.4, Far = 5, Lasts = 0.3, Dark = 0.45 }, -- the last hit: down with the blade, then away over the ground
		Crater = { Size = { 2.4, 3.6, 4.8, 7.4 }, Alpha = 0.04, Pace = 26, Stays = 1.3, Heals = 0.6 },
		Ring = { Size = { 3.6, 4.4, 5, 6 }, Seconds = { 0.24, 0.42 }, Alpha = 0.15 },
		Blocks = { Rows = { { Out = 2.7, Big = 0.8, Count = { [0] = 0, 3, 5, 6 } }, { Out = 3.9, Big = 1.2, Count = { [0] = 0, 3, 5, 7 } }, { Out = 4.6, Big = 1.1, Count = { [0] = 0, 0, 4, 6 } } }, Fan = 2.5, Apart = 0.05, Most = { [0] = 0, 18, 46, 72 }, Size = { 1.2, 2.2 }, Lean = { 38, 62 }, Rises = 0.07, Color = S.ForceEarth, Stone = S.ForceEarth:Lerp(Color3.fromRGB(128, 124, 118), 0.55), Dark = S.ForceDeep, Material = Enum.Material.SmoothPlastic, Rest = 0.8, Sinks = 0.45 },
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.05, 0.07, -0.25 }, DarkNight = { -0.02, 0.05, -0.2 }, Hard = { 0, 0, 0 }, HardNight = { 0, 0, 0 }, After = { 0, 0, 0 }, Tint = Color3.new(0.95, 0.97, 1) },
		Send = { Strength = 1, Size = 7.5, Seconds = 1.2 },
		Puffs = {
			Dust = { Asset = "Dust", Lit = true, Life = { 0.45, 0.9 }, Speed = { 10, 20 }, Spread = 16, Drag = 4.5, Rise = 1, Size = { 0.9, 2.8 }, Alpha = { 0.45, 1 }, Emission = 0, Colors = { S.ForceEarth:Lerp(S.Force, 0.45) }, ZOffset = 0.2, Count = { [0] = 1, 1, 2, 2 } },
			Grit = { Asset = "Dust", Lit = true, Life = { 0.25, 0.5 }, Speed = { 6, 14 }, Spread = 40, Rise = -60, Size = { 0.22, 0.12 }, Alpha = { 0, 0.2 }, Emission = 0, Colors = { S.ForceEarth }, ZOffset = 0.3, Count = { [0] = 1, 3, 5, 8 } },
		},
	},

	-- No school at all (owner's yes to the idea, Dec 30): one white line. StrikePlain draws it; StrikeSchools.rowOf hands it to every body without a school.
	plainHeavy = {
		Name = "Plain", Element = "PlainHeavy", OwnHit = true, KeepsBlood = true, NoDust = true, NoLines = true, BigFrom = BigFrom,
		Needs = { "PlainBand", "PlainLine", "PlainGrass", "PlainArc" },
		Fits = { "Wake.Layers.Wide", "Line.Long", "Flight.Far", "Flight.Half", "Flight.Wide" }, -- what follows the size of the weapon (Schools.WeaponSize)
		Forms = {
			point = { ["Wake.Layers.Wide"] = 0.6, ["Line.Wide"] = 0.8, ["Flight.Half"] = 0.45, ["Flight.Far"] = 1.5, ["Flight.Wide"] = 0.7 },
			thin = { ["Wake.Layers.Wide"] = 0.6, ["Line.Wide"] = 0.6, ["Line.Long"] = 1.1, ["Flight.Wide"] = 0.55, ["Flight.Life"] = 0.8 },
			blunt = { ["Wake.Layers.Wide"] = 1.25, ["Line.Wide"] = 1.7, ["Line.Long"] = 0.7, ["Flight.Far"] = 0.6, ["Flight.Half"] = 1.1, ["Flight.Wide"] = 1.4 },
		},
		Cut = { Body = S.Cut, Rim = S.Cut, Linger = { 0.03, 0.04 }, Width = 0.06, Emission = 0 },
		Along = 1, Cap = { [0] = 2, 4, 6, 8 }, Big = 1.7,
		Wake = {
			Element = "PlainWake", Cap = { [0] = 2, 4, 6, 8 }, Pieces = { [0] = 5, 8, 11, 14 }, Piece = 1.1, Picture = 11, Life = 0.2, Swell = -0.35, Crescent = true, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8,
			Layers = { { Picture = "PlainBand", Tint = S.Cut, Dull = 0.25, Emission = 0.1, Wide = 2.1, Out = 0.05, Alpha = 0, Ends = 1.4, Z = 0, Flow = 0 } },
		},
		Line = { Tint = S.Cut, Night = 0.15, Emission = 0.2, Long = 3.1, Wide = 0.34, Shoots = 0.034, Holds = 0.05, Life = 0.18, Bits = { [0] = 0, 2, 3, 5 }, Flies = { 1.6, 3.6 }, Bit = { 0.5, 1.1 } }, -- half its length in studs, seconds until it breaks and until it is gone, splinters
		Crit = { Line = 1.5, Flight = 1.35, Furrow = { Long = 5.4, Wide = 2.1, Cuts = 0.09, Stays = 1.1, Sinks = 0.5, Soil = SOIL, Lip = LIP, Every = 0.55 } }, -- after a critical's held breath: times the power move's line and flying cut; the ground torn open behind them: studs, seconds, studs between two handfuls of earth
		Flight = { From = 1, Far = 2.4, Half = 1.9, Wide = 1.3, Life = 0.24, Mows = 1.1, Segments = { [0] = 6, 8, 10, 12 } }, -- the cut that flies on behind them: studs, half its length, seconds, studs between two tufts of grass it throws up
		Send = { Strength = 0.45, Size = { 3, 5.5 } },
		Puffs = {
			Dust = { Asset = "Dust", Lit = true, Life = { 0.35, 0.65 }, Speed = { 4, 9 }, Spread = 20, Drag = 5, Rise = -3, Size = { 0.6, 1.7 }, Alpha = { 0.5, 1 }, Emission = 0, Colors = { DUST }, ZOffset = 0.2, Count = { [0] = 1, 1, 1, 1 } },
			Clod = { Asset = "PlainGrass", Lit = true, Life = { 0.5, 0.85 }, Speed = { 7, 16 }, Spread = 30, Drag = 1, Rise = -40, Turn = 360, Size = { 0.24, 0.18 }, Alpha = { 0, 0 }, Hold = true, Emission = 0, Colors = { SOIL }, ZOffset = 0.35, Count = { [0] = 1, 1, 2, 3 } },
			Grass = { Asset = "PlainGrass", Lit = true, Life = { 0.45, 0.8 }, Speed = { 9, 18 }, Spread = 24, Drag = 1.5, Rise = -34, Turn = 360, Size = { 0.3, 0.24 }, Alpha = { 0, 0 }, Hold = true, Emission = 0, Colors = { S.Grass }, ZOffset = 0.3, Count = { [0] = 1, 1, 2, 3 } },
		},
	},

	-- Amaria's corruption (owner, Dec 30: "These are great just refine them", Dec 31: "Great"; the films in project folder amaria-corruption/film). Drawn by StrikeCorruption.
	corruptionHeavy = {
		Name = "Corruption", Element = "CorruptHeavy", OwnHit = true, NoLines = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "WishSheet", "WishLine", "WishPluck", "WishGround" },
		Fits = { "Wake.Layers.Wide", "Ground.Size" }, -- what follows the size of the weapon (Schools.WeaponSize)
		Attribute = "StrikeWish", Wishes = { "back", "held", "known", "seen", "rest" }, -- which wish a fighter's strikes grant; the first one without the attribute
		Releases = 3, -- a last blow grants it from this many lines on, its own counted (proposal: the greatsword has only two light blows before it)
		Cut = { Body = S.Wish, Rim = S.Wish, Linger = { 0.03, 0.04 }, Width = 0, Emission = 0 },
		Along = 1, Cap = { [0] = 1, 2, 2, 3 }, -- struck ones at once
		Lasts = 6, -- seconds the lines stay without another hit
		Hollow = S.WishHollow, Ends = { "RightHand", "LeftHand", "RightFoot", "LeftFoot" },
		Limbs = { "UpperTorso", "RightUpperArm", "LeftUpperArm", "Head", "LowerTorso", "RightUpperLeg", "LeftUpperLeg", "RightLowerArm", "LeftLowerArm", "RightLowerLeg", "LeftLowerLeg" },
		Wake = {
			Element = "WishWake", Cap = { [0] = 2, 4, 6, 8 }, Pieces = { [0] = 5, 8, 12, 16 }, Piece = 1, Picture = 5.9, Life = 0.22, Swell = 0, Clear = { 0.7, 2.2, 0.1 }, Lean = 0.55, Corner = 0.8, Crescent = true,
			Layers = { { Picture = "WishSheet", Tint = WHITE, Dull = 0.5, Emission = 0, Wide = 2.5, Out = 0.05, Alpha = 0, Ends = 1, Z = 0, Flow = 0, Solid = 0.12 } },
		},
		Stand = { Most = 4, Least = 0.1, Calm = 0.06, Sight = 1.9, Near = 0.9, Soft = 1.2, Weapon = { 0, 0.5, 1, 1.5 } }, -- swings that stay at once; seconds after the hit they give way; studs on the screen round the two who fight, and round the raised weapon (Weapon = where along it, tip 0, its middle 1, the hand 1.5)
		Lines = { Gap = 0.74, Over = 6.1, First = 7, Z = 0.75, Chest = { [0] = 1, 3, 3, 3 }, Limbs = { [0] = 3, 6, 11, 11 }, Swings = 0.16, Pitch = 62, Rings = 0.14, Blurs = { 0.07, 0.3 }, Stays = 0.5, Leaves = 0.4, Fades = 0.4 }, -- studs between two, the point above them they are measured from, the first one's number; limbs; how far they swing (in gaps), how fast, for how long; seconds they stay
		Twin = { Count = { [0] = 0, 1, 2, 3 }, Ruled = { [0] = 0, 0, 3, 7 }, Parts = 48, Near = { 1.8, 3 }, Own = 0.35, Sight = 1.7, Before = 2.6, Every = 1 / 61, Most = 40, After = 0.1, Waits = 0.4, Gives = 1.5, Pale = S.Wish, Dark = S.WishDim, Night = 0.3, Matt = 0.35 }, -- copies of the one who strikes, limbs with lines on them; studs they must have left that place; how much of a copy the struck one sees; seconds between two pictures of the swing, how many, how long after it; until a swing that hit nobody is given up
		Back = { Waits = 0.9, Draws = 0.45, Left = 0.06, Strikes = 0.22, Wider = 1.5, Turns = 48, Steps = 1.3, Goes = 0.2, Clear = 4.5, Aside = { 64, -64, 130 }, Parts = 0.35, Room = 4.8 }, -- seconds they hold their breath, draw back in it, how much of their swing is left then; the blow made again, how much broader, degrees they turn back first, studs they step into it; until they are gone; nearer than this to the one who strikes (studs) they step aside, by so many degrees round the struck one, in so many seconds, and at least so far from them (studs)
		Slips = { Most = { [0] = 0, 24, 52, 72 } },
		Known = { Limbs = { [0] = 0, 4, 7, 11 }, Opens = 0.04, Holds = 0.09, Closes = 0.11, Turn = 105, Front = 150, Thick = 0.07, Pale = 0.5, Dark = 0.97 },
		Seen = { Copies = { [0] = 0, 2, 3, 3 }, Far = 2.6, Out = 0.06, Holds = 0.1, Back = 0.08, Faces = 1.5, Lies = 0.04 }, -- whole people who step out (with their own body: one to every side), studs; seconds; the faces that stay
		Rest = { Limbs = { [0] = 0, 6, 9, 11 }, Long = 0.86, Falls = 0.06, Lies = 0.34, Rises = 0.25, Stands = 0.1, Back = 0.16, Dark = 0.93, Pale = 0.55 },
		Held = { Radius = 21, Reach = 1, Edge = 0.95, Sees = 86, From = 5, Tile = { [0] = 9, 9, 8, 7 }, Copies = { [0] = 0, 6, 12, 20 }, Sizes = { 2, 66 }, Search = 400, Each = 12, Pool = 60, Bends = 0.1, Holds = 0.14, Opens = 0.22, Gap = 1.17, Apart = 2, Torn = 7, Foot = 7, Ink = S.WishInk, Thick = 0.2, Walls = { [0] = 0, 0, 2, 3 }, Looks = 4, Tall = 5 }, -- studs of the ball, how far round it the houses and the ground go (the sky stays open above), how far they are seen, where it begins; pieces looked up in a frame; seconds; studs between two lines on the ground, on a wall, one piece in so many has none, how high a house may begin; lines on a wall, looks to each side, what counts as a wall
		Ground = { Size = 5, Lasts = 0.95, Fades = 0.4, Closes = 0.4 },
		Close = { Count = { [0] = 2, 4, 5, 6 }, Fan = 260, Stands = 4.7, Reach = 4.1, Blade = 1.3, Arc = 58, Tilt = 50, High = { -0.9, 1.3 }, Steps = 12, Hangs = 0.42, Wide = 0.78, Waits = 0.07, Takes = 0.13 }, -- a critical: swings that were never finished close in on them from every side but the striker's. Each is the blow of somebody who stands there: degrees between them, studs from the struck one, of the arm and the blade, half the swing's degrees, its slope, height; how much of it hangs there, seconds it hangs and until it is through
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.035, 0.04, -0.3 }, DarkNight = { -0.01, 0.02, -0.25 }, Hard = { 0, 0, 0 }, HardNight = { 0, 0, 0 }, After = { 0, 0, 0 }, Tint = Color3.new(1, 0.97, 0.95) },
		Send = { Strength = 1, Size = 5, Seconds = 1.2 },
	},

	-- Ash (owner, Dec 30: it should drain your colour and your will to live, never look like flour). StrikeAsh draws it.
	ashHeavy = {
		Reads = READS,
		Rests = { Takes = 0.2, High = 0.4, Left = 0.5 }, -- between two strings it sinks: seconds, studs over the ground, how much of it is left
		Name = "Ash", Element = "AshHeavy", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "AshInk", "AshFlake", "AshGround", "AshBand" },
		Fits = { "Wake.Layers.Wide", "Drain.Long", "Seep.Long", "Shadow.Size", "Ground.Size" }, -- what follows the size of the weapon (Schools.WeaponSize)
		Cut = { Body = S.AshDark, Rim = S.AshDark, Linger = { 0.04, 0.05 }, Width = 0.08, Emission = 0 },
		Along = 1, Cap = { [0] = 1, 2, 2, 3 }, -- struck ones at once
		Lasts = 2, Rejoin = 7,
		Limbs = { "UpperTorso", "RightLowerArm", "LeftUpperLeg", "Head", "LowerTorso", "LeftLowerArm", "RightUpperLeg", "RightUpperArm", "LeftUpperArm" }, -- where colour leaves them
		Wake = {
			Element = "AshWake", Cap = { [0] = 1, 2, 4, 6 }, Pieces = { [0] = 5, 8, 12, 16 }, Piece = 1.1, Picture = 9, Life = 0.4, Swell = 0.4, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8,
			Layers = { { Picture = "AshBand", Tint = S.Ash:Lerp(S.AshDark, 0.55), Dull = 0.55, Emission = 0, Wide = 2, Out = 0.1, Alpha = 0.05, Ends = 1, Z = 0, Flow = 0 } },
		},
		Night = 0.55, Dead = S.Ash, Colours = { Color3.fromRGB(82, 122, 128), Color3.fromRGB(104, 108, 146), Color3.fromRGB(106, 124, 92) }, -- always lost with their own
		Strand = { Parts = { [0] = 1, 1, 2, 3 }, Segments = { [0] = 5, 7, 8, 8 }, Rich = { 0.95, 1.05, 0.46 }, Rose = 0.36, Least = 0.15, Most = 4, Grows = 0.85, Dies = 1, Rise = 2.6, Swing = { 0.5, 1.3 }, Sheds = { [0] = 0.5, 0.4, 0.32, 0.26 } }, -- Rich: how much stronger the colour is in the air than on the body, and how bright at least
		Drain = { Up = 0.55, Count = { { [0] = 1, 1, 2, 2 }, { [0] = 1, 1, 2, 2 }, { [0] = 1, 2, 2, 3 }, { [0] = 1, 2, 3, 4 } }, Long = { { 2.6, 3.4 }, { 3, 4 }, { 3.4, 4.6 }, { 4.4, 6.2 } }, Wide = { 1.1, 1.2, 1.35, 1.7 }, Holds = { 0.1, 0.1, 0.15, 0.4 } }, -- no burst: it is drawn out of them slowly (owner, Dec 30)
		Seep = { Every = { 0.5, 0.36, 0.26, 0.2 }, Share = { [0] = 0.3, 0.5, 0.8, 1 }, For = 1.1, Long = { 2.6, 4.2 }, Wide = 1, Holds = 0.1, Up = 0.7 }, -- seconds between two wisps by hit, how long after a hit
		Shadow = { Size = 13, Dark = 0.55 }, -- the light round them leaves
		Ground = { Size = { 2.6, 3.8, 5, 8.5 }, Alpha = 0.04, Pace = 2.4, Stays = 2, Sinks = 0.8 },
		Grey = { Pace = 2.2, Weight = { 0.24, 0.42, 0.6, 0.86 }, Color = Color3.fromRGB(88, 86, 86), Late = 0.26, Leaves = 0.9, Rests = 0.55, Eases = 7 }, -- how much of their colour is gone after each hit; dim, never pale
		Sad = { N = { -40, 0, 0 }, W = { -14, 0, 0 }, RS = { 6, 0, 0 }, LS = { 6, 0, 0 }, RE = { 10, 0, 0 }, LE = { 10, 0, 0 } }, SadBy = { 0.3, 0.45, 0.6, 1 }, SadFor = 1.6, SadPace = 2.6, -- the head hangs; how far, by hit; seconds
		Crit = { Day = { S.AshDark, S.Ash:Lerp(S.AshDark, 0.5), EMBER }, Night = { S.AshPale, S.Ash, S.AshPale }, Wide = 1.35, More = { [0] = 1, 1, 2, 2 }, Burst = { 1, 1.5 } }, -- a critical: no colour of theirs, only grey and ember-dark; wider and more strands, sizes of its two bursts of flakes
		Fall = { Every = { [0] = 0.3, 0.16, 0.09, 0.06 }, For = 1.3 }, -- flakes that come down after it
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.12, 0.02, -0.92 }, DarkNight = { -0.02, -0.02, -0.7 }, Hard = { 0, 0, 0 }, HardNight = { 0, 0, 0 }, After = { 0, 0, 0 }, Tint = Color3.new(1, 1, 1) },
		Send = { Strength = 1, Size = 6, Seconds = 1 },
		Puffs = {
			Tick = { Asset = "AshFlake", Flipbook = 4, Lit = true, Life = { 0.25, 0.45 }, Speed = { 3, 7 }, Spread = 35, Drag = 6, Rise = -2, Size = { 0.3, 0.2 }, Alpha = { 0, 0.1 }, Hold = true, Turn = 90, Emission = 0, Colors = { WHITE }, ZOffset = 0.6, Count = { [0] = 2, 3, 5, 6 } },
			Torn = { Asset = "AshFlake", Flipbook = 4, Lit = true, Life = { 0.5, 1 }, Speed = { 4, 13 }, Spread = 26, Drag = 4.5, Rise = -3, Size = { 0.62, 0.34 }, Alpha = { 0, 0.1 }, Hold = true, Turn = 120, Emission = 0, Colors = { S.AshDark }, ZOffset = 0.6, Count = { [0] = 3, 6, 9, 12 } },
			Shower = { Asset = "AshFlake", Flipbook = 4, Lit = true, Life = { 0.6, 1.25 }, Speed = { 6, 24 }, Spread = 65, Drag = 3.4, Rise = -3, Size = { 0.42, 0.26 }, Alpha = { 0, 0.1 }, Hold = true, Turn = 160, Emission = 0, Colors = { S.AshDark, EMBER }, ZOffset = 0.6, Count = { [0] = 6, 12, 22, 32 } },
			ShowerPale = { Asset = "AshFlake", Flipbook = 4, Life = { 0.6, 1.25 }, Speed = { 5, 20 }, Spread = 70, Drag = 3.4, Rise = -3, Size = { 0.34, 0.2 }, Alpha = { 0, 0.1 }, Hold = true, Turn = 160, Emission = 0, Colors = { S.Ash }, ZOffset = 0.7, Count = { [0] = 2, 4, 7, 10 } },
			Flake = { Asset = "AshFlake", Flipbook = 4, Lit = true, Life = { 0.7, 1.3 }, Speed = { 0.4, 1.8 }, Spread = 90, Drag = 1.5, Rise = -3.2, Size = { 0.34, 0.24 }, Alpha = { 0, 0.1 }, Hold = true, Turn = 90, Emission = 0, Colors = { WHITE }, ZOffset = 0.5, Count = { [0] = 1, 1, 1, 2 } },
			Snow = { Asset = "AshFlake", Flipbook = 4, Lit = true, Life = { 1, 1.5 }, Speed = { 0.3, 1.2 }, Spread = 60, Drag = 1, Rise = -3, Size = { 0.26, 0.2 }, Alpha = { 0, 0.2 }, Hold = true, Turn = 90, Emission = 0, Colors = { WHITE }, ZOffset = 0.3, Count = { [0] = 1, 1, 1, 2 } },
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
		Reads = READS,
		Name = "Storm", Element = "StormHeavy", OwnHit = true, NoSparks = true, NoDust = true, BigFrom = BigFrom,
		Needs = { "StormBoltA", "StormBoltB", "StormBoltC", "StormArcA", "StormMark", "StormCutCloud", "StormCutVeins", "StormScorch", "StormChar", "StormRing", "StormBurst", "StormSmoke" },
		Fits = { "Wake.Layers.Wide", "Mark.Off", "Mark.Long", "Bolt.Layers.Wide", "Sign.Size", "Arms.Long", "Gash.Long", "Pool.Size", "RingWide" }, -- what follows the size of the weapon (Schools.WeaponSize)
		Forms = {
			point = { ["Wake.Layers.Wide"] = 0.6, ["Bolt.Layers.Wide"] = 0.7, ["Bolt.Out"] = 0.4, ["Sign.Size"] = 0.75, ["Arms.Long"] = 0.7, ["Slabs.Out"] = 0.75, ["Mark.Rests"] = 0.6 },
			thin = { ["Wake.Layers.Wide"] = 0.6, ["Bolt.Layers.Wide"] = 0.65, ["Sign.Size"] = 0.8, ["Slabs.Size"] = 0.6, ["Mark.Long"] = 0.8 },
			blunt = { ["Wake.Layers.Wide"] = 1.15, ["Bolt.Layers.Wide"] = 1.2, ["Slabs.Size"] = 1.35, ["Arms.Long"] = 1.1 },
		},
		Cut = { Body = S.StormCore, Rim = S.StormCore, Linger = { 0.1, 0.13 }, Width = 0.5, Emission = 0.5 }, -- the white cut every strike has; the cloud hangs under it
		Light = { Color = S.StormLight:Lerp(S.StormCore, 0.35), Brightness = 6, Range = 30, Fade = 0.6, Hard = 0.05, Rest = 0.55, Flash = true },
		Along = 1, Cap = { [0] = 1, 2, 2, 3 }, -- power moves at once
		Tint = S.Storm:Lerp(S.StormGlow, 0.45), Bright = 2, GlowDay = 0.5, GlowNight = 1, -- violet at its edges; where it is thick it burns out to white by itself
		ArcPictures = { "StormArcA" }, Arcs = { [0] = 4, 14, 26, 40 }, -- arcs alive at once
		Limbs = { "UpperTorso", "Head", "RightUpperArm", "LeftUpperArm", "RightHand", "LeftHand", "RightLowerLeg", "LeftLowerLeg", "LowerTorso" },
		-- charge on the blade
		Blade = { Stays = 0.18, Every = { [0] = 0, 0.14, 0.11, 0.09 }, Wide = 0.6, Bright = 1.8, Drip = 0.09 },
		-- the cut
		Wake = {
			Element = "StormWake", Cap = { [0] = 0, 2, 4, 6 }, Pieces = { [0] = 0, 8, 12, 16 }, Piece = 1.1, Picture = 9, Life = 0.24, Swell = 0.35, Clear = { 0.7, 2.4, 0.12 }, Lean = 0.5, Corner = 0.8, -- Piece = studs each covers; Picture = studs one length of the picture covers; Swell = how much wider it hangs before it is gone
			Layers = {
				{ Picture = "StormCutCloud", Tint = DEEP, Emission = 0, Wide = 2.4, Out = 0.25, Alpha = 0.25, Ends = 1, Z = -0.1 },
				{ Picture = "StormCutVeins", Tint = S.Storm:Lerp(S.StormGlow, 0.45), Emission = 0.6, Night = 1, Bright = 2.2, Wide = 2.1, Out = 0.15, Alpha = 0, Ends = 0.7, Z = 0.1, From = 1 },
			},
		},
		Tendrils = { First = 1.5, Apart = { 1.3, 2.4 }, Count = { [0] = 0, 2, 3, 4 }, Long = { 1.8, 3.2 }, Wide = 0.8, Life = { 0.14, 0.24 } },
		-- the splinter a light hit leaves hanging: where round them (right or left, up, away), one more with every hit, three at most
		Mark = { Ways = { { 1, 0.62, 0.3 }, { -1, 0.72, 0.3 }, { 0, 1.6, 0.3 } }, Rests = 0.8, Free = { { 1.1, 0.5, 0.35 }, { 0.95, 1.15, 0.35 }, { 0.6, 1.75, 0.35 } }, Calm = 0.2, Drifts = 11, Off = 3.3, Long = 4, Slim = 0.3333, Flies = 0.14, Tie = 0.38, Settles = 0.25, Flare = 2.6, Bright = 1.5, Alpha = 0.12, Shade = 1.3, ShadeAlpha = 0.15, Fades = 0.3, OneByOne = 0.16, Sparks = 0.35, Bursts = 0.12 },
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
		Gash = { Tint = S.StormCore, Emission = 0.6, Bright = 1.8, Long = 2, Wide = 0.85, Life = 0.12, Holds = 0.034 },
		Pool = { Tint = S.StormLight, Emission = 0.8, Bright = 0.8, Alpha = 0.5, Size = { 4, 5, 6.5, 12 } }, -- light on the grass: first, second, third hit, power move
		Smoulder = { [0] = 0, 0.16, 0.11, 0.08 }, LitCloud = { [0] = 0, 2, 3, 4 },
		RingWide = 12.5, WaveRing = { [0] = 0, 7, 11, 15 }, Plume = { [0] = 0, 1, 2, 2 },
		Left = { Seconds = 1.1, Every = { [0] = 0.4, 0.16, 0.12, 0.1 } },
		-- the screen, only near the fight: {brightness, contrast, saturation}. Hard is the one flash of the strike (left out with reduced flashing)
		Screen = { From = 1, Near = 35, Far = 70, Dark = { -0.11, 0.1, -0.35 }, DarkNight = { -0.02, 0, -0.3 }, Hard = { -0.32, 1.2, -1 }, HardNight = { 0.24, 0.6, -1 }, After = { 0.1, 0.25, -0.3 }, Tint = Color3.new(0.86, 0.85, 1), HardFor = 0.034, HardOut = 0.06, AfterFor = 0.22, Back = 0.45 },
		Puffs = {
			Star = { Asset = "StormBurst", Flipbook = 4, Squash = 0.75, Life = { 0.18, 0.22 }, Speed = { 1.5, 2 }, Spread = 0, Size = { 1.2, 1.6 }, Velocity = true, Alpha = { 0, 0 }, Emission = 0.6, Bright = 1.7, Colors = { S.StormCore, S.Storm:Lerp(S.StormGlow, 0.5) }, ZOffset = 1.6, Count = { [0] = 1, 1, 1, 1 } },
			StarDark = { Asset = "StormBurst", Flipbook = 4, Squash = 0.75, Life = { 0.22, 0.26 }, Speed = { 1.5, 2 }, Spread = 0, Size = { 1.6, 2.1 }, Velocity = true, Alpha = { 0.1, 0.3 }, Emission = 0, Colors = { DEEP }, ZOffset = 1.4, Count = { [0] = 0, 1, 1, 1 } },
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
