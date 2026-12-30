-- Elysium: StrikeSchools installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[StrikeSchoolsInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.SwingWay', class = 'ModuleScript', source = [=[
--!strict
-- SwingWay: where a move's blade goes between two frames on screen, read from the animation itself. A fast blade turns
-- half a circle and more in one frame at 60 fps, so what the screen shows is too little to draw its cut from.
-- Needs AnimConfig, Clips, Kinematics. API: note(char, clip, move, wdef, frame) by CombatClient; frame(char), at(char, frame), clip(char) by StrikeFX.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig")) :: any
local Clips = require(ReplicatedStorage:WaitForChild("Clips")) :: any
local K = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any

local GRID = 6 -- positions kept per animation frame (360 a second); each is worked out once per clip, when first needed
local LEAD = 2 -- frames before HitStart in which the trail comes on (CombatClient)
local AHEAD = 10 -- spots worked out per call while the blade is still being drawn back, so that the cut finds them ready
local STOCK = K.stockRig(1)

export type Spot = { base: Vector3, tip: Vector3 }
type Swing = { clip: any, move: any, wdef: any, frame: number, scale: number, ready: number }

local SwingWay = {}

local swings: { [Model]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local ways: { [any]: { [number]: Spot } } = setmetatable({}, { __mode = "k" }) :: any -- by clip: goes when the clip goes
local scratch = {}

function SwingWay.frame(char: Model): number?
	local s = swings[char]
	return if s then s.frame else nil
end

local function spotOf(s: Swing, index: number): Spot?
	local way = ways[s.clip]
	if not way then
		way = {}
		ways[s.clip] = way
	end
	local spot = way[index]
	if not spot then
		local pose, roll, yaw, lunge = Clips.sample(s.clip, index / GRID, scratch)
		pose.yaw = yaw
		local base, tip = K.striker(STOCK, pose, s.wdef, s.move.src, roll)
		pose.yaw = nil
		if not base then return nil end
		local forward = Vector3.new(0, 0, -(lunge or 0))
		local width = (CFG.Trail[s.move.kind] or CFG.Trail.light).width -- the trail covers this much of the blade, from the tip
		spot = { base = tip + (base - tip) * width + forward, tip = tip + forward }
		way[index] = spot :: Spot
	end
	return spot
end

-- The frame of the move this character shows now; called through the whole attack.
function SwingWay.note(char: Model, clip: any, move: any, wdef: any, frame: number)
	local s = swings[char]
	if not s or s.clip ~= clip then
		local ok, scale = pcall(char.GetScale, char)
		s = { clip = clip, move = move, wdef = wdef, frame = frame, scale = if ok then scale else 1, ready = 0 }
		swings[char] = s
	end
	s.frame = frame
	local from, to = (clip.marks.HitStart - LEAD) * GRID, (clip.marks.HitEnd + CFG.Keying.FollowFrames) * GRID
	for index = from + s.ready, math.min(from + s.ready + AHEAD - 1, to) do spotOf(s, index) end
	s.ready = math.min(s.ready + AHEAD, to - from + 1)
end

-- The blade's base and tip at a frame of the move, seen from the character's root.
function SwingWay.at(char: Model, frame: number): (Vector3?, Vector3?)
	local s = swings[char]
	if not s then return nil, nil end
	local x = math.clamp(frame, 0, s.clip.len) * GRID
	local a, b = spotOf(s, math.floor(x)), spotOf(s, math.ceil(x))
	if not a or not b then return nil, nil end
	return a.base:Lerp(b.base, x % 1) * s.scale, a.tip:Lerp(b.tip, x % 1) * s.scale
end

-- The clip shown and the frames its trail is on for: together they say where the whole cut will go.
function SwingWay.clip(char: Model): (any, number, number)
	local s = swings[char]
	if not s then return nil, 0, 0 end
	return s.clip, s.clip.marks.HitStart - LEAD, s.clip.marks.HitEnd + CFG.Keying.FollowFrames
end

return SwingWay
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeComboData', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeHeavy', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the pieces every heavy strike is made of (client): a band behind the blade, a contact shape, pictures on the ground, light on the grass, the screen, a beat that comes later.
-- Dependencies: StrikeSchools lends its beams, bursts and loop (install, through StrikeCombos). Used by StrikeStorm, StrikeFire, StrikeSea, StrikeHoly; every number is in their rows of StrikeComboData.
-- Public: the functions in the table at the end; install(kit), stop().

local Players = game:GetService("Players")

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }

local StrikeHeavy = {}
local kit: any

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function between(range: { number }): number
	return lerp(range[1], range[2], math.random())
end

local function unit(v: Vector3, other: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else other
end

local function around(a: number): Vector3
	return Vector3.new(math.cos(a), 0, math.sin(a))
end

-- Any direction square to v.
local function aside(v: Vector3): Vector3
	local x = v:Cross(if math.abs(v.Y) < 0.9 then UP else Vector3.xAxis).Unit
	local a = math.random() * 2 * math.pi
	return x * math.cos(a) + x:Cross(v.Unit) * math.sin(a)
end

-- A picture lying on the ground, round its middle. size(t) = studs from the middle to its edge, or nil when it is over.
local function onGround(picture: string, tint: Color3, emission: number, bright: number, z: number, foot: Vector3, normal: Vector3, size: (t: number) -> number?, alpha: (t: number) -> number, up: Vector3?, deep: number?, paint: ((beam: Beam, t: number) -> ())?)
	local link = kit.takeLink(kit.image(picture), tint, emission, z, 1)
	link.beam.Brightness = bright
	local x = if up then -up else around(math.random() * 2 * math.pi) -- up = the way the top of the picture points
	x = (x - normal * x:Dot(normal)).Unit
	local y = normal:Cross(x)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local far = size(t)
			if not far then return false end
			local at = foot + normal * 0.09
			link.a0.WorldCFrame = CFrame.fromMatrix(at - x * far, x, y)
			link.a1.WorldCFrame = CFrame.fromMatrix(at + x * far, x, y)
			link.beam.FaceCamera = false
			local wide = far * 2 * (deep or 1)
			link.beam.Width0, link.beam.Width1 = wide, wide
			if paint then paint(link.beam, t) else link.beam.Transparency = NumberSequence.new(math.clamp(alpha(t), 0, 1)) end
			link.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

local function limbOf(row: any, body: Model): BasePart?
	local limb = body:FindFirstChild(row.Limbs[math.random(#row.Limbs)])
	return if limb and limb:IsA("BasePart") then limb else kit.rootOf(body)
end

---------------------------------------------------------------------------
-- The screen of the two who fight: it goes dark while a power move gathers, one hard picture at most, then it comes back. One effect for all.
---------------------------------------------------------------------------
local screen: ColorCorrectionEffect? = nil
type Shade = { dark: number, hard: number, ease: number, look: any } -- look = the Screen numbers of its row
local shades: { [any]: Shade } = {}

local function grade()
	local dark, hard, ease = 0, 0, 0
	local G, most = nil :: any, -1
	for _, s in shades do
		if s.dark + s.hard + s.ease > most then G, most = s.look, s.dark + s.hard + s.ease end
		dark, hard, ease = math.max(dark, s.dark), math.max(hard, s.hard), math.max(ease, s.ease)
	end
	local camera = workspace.CurrentCamera
	if not screen and camera then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "HeavyStrike"
		made.Parent = camera
		screen = made
	end
	local cc = screen
	if not cc then return end
	if not G then
		cc.Enabled = false
		return
	end
	local darkness, hardness = if kit.isNight() then G.DarkNight else G.Dark, if kit.isNight() then G.HardNight else G.Hard
	cc.Enabled = dark > 0.004 or hard > 0.004 or ease > 0.004
	cc.Brightness = darkness[1] * dark + hardness[1] * hard + G.After[1] * ease
	cc.Contrast = darkness[2] * dark + hardness[2] * hard + G.After[2] * ease
	cc.Saturation = math.max(-1, darkness[3] * dark + hardness[3] * hard + G.After[3] * ease)
	cc.TintColor = WHITE:Lerp(G.Tint, math.min(1, dark + ease * 0.5))
end

-- How much of it this player sees: all of it in or beside the fight, nothing from afar.
local function share(row: any, at: Vector3, info: HitInfo): number
	local camera = workspace.CurrentCamera
	if not camera or kit.host.level() < row.Screen.From then return 0 end
	-- only for the two who fight: anyone else sees the bolt, not a changed picture
	local me = Players.LocalPlayer
	local body = if me then me.Character else nil
	if not body or (body ~= info.target and body ~= info.attacker) then return 0 end
	local far = (camera.CFrame.Position - at).Magnitude
	return 1 - math.clamp((far - row.Screen.Near) / (row.Screen.Far - row.Screen.Near), 0, 1)
end

---------------------------------------------------------------------------
-- The cut: a band of pictures behind the blade (row.Wake)
---------------------------------------------------------------------------
local function band(s: any)
	local row = s.row
	local W = row.Wake
	local most = W.Pieces[kit.host.level()]
	if most == 0 or not kit.claim(W) then return end
	local tips: { Vector3 }, insides: { Vector3 }, along: { number } = {}, {}, {}
	s.tips, s.insides, s.along = tips, insides, along
	local start = math.random()
	local layers: { { links: { any }, spec: any } } = {}
	for _, spec in W.Layers do
		if kit.host.level() < (spec.From or 0) then continue end
		local links = {}
		local emission = if kit.isNight() then spec.Night or spec.Emission else spec.Emission
		for i = 1, most do links[i] = kit.takeLink(kit.image(spec.Picture), spec.Tint, emission, spec.Z, 1) end
		table.insert(layers, { links = links, spec = spec })
	end
	local over: number? = nil
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			if s.done and not over then over = now end
			local u = if over then (now - over) / W.Life else 0
			if u >= 1 then return false end
			local n = #tips
			if n < 3 then return over == nil end
			local camera = workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else tips[n] + UP * 100
			local own = kit.rootOf(s.body)
			local sight = if own then own.Position + UP * 0.6 - eye else nil
			-- even pieces over the whole way, however many points it has
			local total = along[n]
			local shown = math.min(most, math.max(2, math.ceil(total / W.Piece)))
			local at, frames, s0s = 1, {}, {}
			for k = 0, shown do
				local want = total * k / shown
				while at < n - 1 and along[at + 1] < want do at += 1 end
				local f = math.clamp((want - along[at]) / math.max(along[at + 1] - along[at], 1e-4), 0, 1)
				frames[k + 1] = { tip = tips[at]:Lerp(tips[at + 1], f), inside = insides[at]:Lerp(insides[at + 1], f) }
				s0s[k + 1] = want
			end
			-- a blade that swings back before it cuts makes a sharp corner: the band begins after it
			local from = 0
			for k = 2, math.floor(shown * 0.6) do
				local x, y = frames[k].tip - frames[k - 1].tip, frames[k + 1].tip - frames[k].tip
				if unit(x, UP):Dot(unit(y, UP)) < W.Corner then from = s0s[k] end
			end
			for _, layer in layers do
				local spec = layer.spec
				local gone = math.clamp(u / spec.Ends, 0, 1)
				for i, link in layer.links do
					local a, b = frames[i], frames[i + 1]
					if not a or not b then
						link.beam.Enabled = false
						continue
					end
					local before, after = (frames[i - 1] or a).tip, (frames[i + 2] or b).tip
					local x0, x1 = unit(b.tip - before, UP), unit(after - a.tip, UP)
					local grown = 1 + W.Swell * u
					local function lay(p: any, x: Vector3, s: number): (CFrame, number, number)
						local inn = p.inside - p.tip
						inn = unit(inn - x * inn:Dot(x), aside(x))
						-- a level cut is seen on its edge from behind the player: the band leans a little toward the eye, its outer edge stays on the blade's path
						local side = unit(x:Cross(eye - p.tip), inn)
						inn = unit(inn:Lerp(if side:Dot(inn) < 0 then -side else side, W.Lean), inn)
						-- thin where the cut began, full behind the blade
						local full = math.clamp((s - from) / math.max(total - from, 1e-3) / 0.4, 0, 1) * math.clamp((total - s) / 0.8 + 0.35, 0, 1)
						-- thin where it would lie over the one who cuts, as this player sees them
						if sight then
							local reach = p.tip + inn * 0.8 - eye
							local f = reach:Dot(sight) / sight:Dot(sight)
							full *= math.clamp(((reach / math.max(f, 0.1) - sight).Magnitude - W.Clear[1]) / (W.Clear[2] - W.Clear[1]), W.Clear[3], 1)
						end
						local wide = spec.Wide * (0.08 + 0.92 * full) * grown
						return CFrame.fromMatrix(p.tip + inn * (wide / 2 - spec.Out * grown), x, inn), wide, full
					end
					local c0, w0, f0 = lay(a, x0, s0s[i])
					local c1, w1, f1 = lay(b, x1, s0s[i + 1])
					link.a0.WorldCFrame, link.a1.WorldCFrame = c0, c1
					link.beam.FaceCamera = false
					link.beam.Brightness = spec.Bright or 1
					link.beam.Width0, link.beam.Width1 = w0, w1
					link.beam.TextureLength = (s0s[i + 1] - s0s[i]) / W.Picture
					link.beam:SetTextureOffset((start + s0s[i] / W.Picture + (spec.Flow or 0) * (now - t0)) % 1)
					local clear = 1 - (1 - spec.Alpha) * (1 - gone) ^ 1.3
					link.beam.Transparency = NumberSequence.new(1 - (1 - clear) * f0 ^ 0.8 :: number, 1 - (1 - clear) * f1 ^ 0.8 :: number)
					link.beam.Enabled = true
				end
			end
			return true
		end,
		done = function()
			for _, layer in layers do kit.giveAll(layer.links) end
			kit.release(W)
		end,
	})
end

-- One more point of the cut, from the school's feed. Returns the studs it has travelled before and after it.
local cuts: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any -- the way each blade was going last
local function feed(s: any, at: Vector3, base: Vector3): (number?, number)
	local tips = s.tips
	if not tips then return nil, 0 end
	local n = #tips
	local before = s.along[n] or 0
	s.along[n + 1] = if n > 0 then before + (at - tips[n]).Magnitude else 0
	tips[n + 1], s.insides[n + 1] = at, base
	if n > 0 and (at - tips[n]).Magnitude > 0.05 then cuts[s.body] = (at - tips[n]).Unit end
	return before, s.along[n + 1]
end

-- The way a hit's cut ran, square to the blow.
local function cutOf(info: HitInfo): (Vector3?, Vector3)
	local cut = if info.attacker then cuts[info.attacker] else nil
	return cut, if cut then unit(cut - info.blow * cut:Dot(info.blow), aside(info.blow)) else aside(info.blow)
end

-- Light that falls on the grass round a hit.
local function shed(row: any, foot: Vector3, normal: Vector3, size: number, lives: number)
	local G = row.Pool
	onGround("StrikeGlow", G.Tint, if kit.isNight() then 1 else G.Emission, G.Bright, 0.02, foot, normal, function(t: number): number?
		return if t < lives then size else nil
	end, function(t: number): number return lerp(G.Alpha, 1, (t / lives) ^ 0.6) end)
end

local function sprinkle(row: any, name: string, foot: Vector3, count: number, out: number, up: number, size: number)
	local turn = math.random() * 6
	for i = 1, count do
		local way = around(turn + 2 * math.pi * i / count)
		kit.burst(row, { name }, foot + way * out + UP * 0.45, (way + UP * up).Unit, Vector3.zero, 1, size)
	end
end

-- Something that comes a moment later: every part of the blow has its own beat.
local function after(seconds: number, call_: () -> ())
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			if now - t0 < seconds then return true end
			call_()
			return false
		end,
		done = function() end,
	})
end

-- The contact itself: a lens of light along the cut, whole for two frames, then it closes to a line.
local function gash(row: any, at: Vector3, along: Vector3, size: number)
	local G = row.Gash
	local light = kit.takeLink(kit.image("StrikeGlow"), G.Tint, G.Emission, 1.8, 1)
	local shade = if kit.host.level() >= 1 then kit.takeLink(kit.image("StrikeGlow"), row.ShadeTint, 0, 1.5, 1) else nil
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= G.Life then return false end
			local u = math.max(0, t - G.Holds) / (G.Life - G.Holds)
			for i, link in { light, shade } do
				local far = along * (G.Long * size * (1 + 0.35 * u) * (if i == 1 then 1 else 1.12))
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(at - far, along, aside(along)), CFrame.fromMatrix(at + far, along, aside(along))
				link.beam.FaceCamera = true
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.Brightness = if i == 1 then G.Bright else 1
				local wide = G.Wide * size * (1 - u) ^ 1.6 * (if i == 1 then 1 else 1.7)
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.Transparency = NumberSequence.new(if i == 1 then 0 else 0.25 + 0.75 * u)
				link.beam.Enabled = true
			end
			return true
		end,
		done = function() kit.giveAll(if shade then { light, shade } else { light }) end,
	})
end

-- Where a picture is in its life: keys are {seconds, share of its width, transparency}. Nil when it is over.
local function aged(keys: { { number } }, t: number): (number?, number)
	if t < keys[1][1] then return 0, 1 end
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t < b[1] then
			local u = (t - a[1]) / (b[1] - a[1])
			return lerp(a[2], b[2], u), lerp(a[3], b[3], u)
		end
	end
	return nil, 1
end

StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.aside = lerp, between, unit, around, aside
StrikeHeavy.onGround, StrikeHeavy.limbOf, StrikeHeavy.shed, StrikeHeavy.sprinkle = onGround, limbOf, shed, sprinkle
StrikeHeavy.after, StrikeHeavy.gash, StrikeHeavy.aged = after, gash, aged
StrikeHeavy.band, StrikeHeavy.feed, StrikeHeavy.cutOf = band, feed, cutOf
StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share = shades, grade, share

function StrikeHeavy.install(lent: any)
	kit = lent
end

function StrikeHeavy.stop()
	if screen then screen:Destroy() end
	screen = nil
	table.clear(shades)
	table.clear(cuts)
end

return StrikeHeavy
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeStorm', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the storm strike as a heavy one (client): a charged blade, a cut that tears a cloud open, hits that burst, and a power move that calls the sky down and leaves the ground split and smoking.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, lights and loop (through StrikeCombos.install); numbers in StrikeComboData.stormHeavy; ObjectPool; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, touch), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MAX_DT = 1 / 30
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Ends = () -> (Vector3?, Vector3?)

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, between, unit, around, aside = StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.aside
local onGround, limbOf, shed, sprinkle = StrikeHeavy.onGround, StrikeHeavy.limbOf, StrikeHeavy.shed, StrikeHeavy.sprinkle
local after, gash, aged, cutOf = StrikeHeavy.after, StrikeHeavy.gash, StrikeHeavy.aged, StrikeHeavy.cutOf
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeStorm = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, bulk, isBig

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
type Look = { Wide: number, Life: number, Bow: number?, Bright: number?, Tint: Color3?, Hold: number?, Grow: number?, Z: number?, Tip: number? } -- Tip = width at its far end, share of the near one
local arcs = 0

-- One painted arc from one place to another. It is there at once, stands for a moment and thins out: nothing blinks.
local function zap(row: any, ends: Ends, look: Look): boolean
	local a, b = ends()
	if not a or not b or arcs >= row.Arcs[kit.host.level()] then return false end
	arcs += 1
	local link = kit.takeLink(kit.image(row.ArcPictures[math.random(#row.ArcPictures)]), look.Tint or row.Tint, if kit.isNight() then row.GlowNight else row.GlowDay, look.Z or 0.4, if look.Bow then 6 else 1)
	link.beam.Brightness = look.Bright or row.Bright
	local bend = aside(unit(b - a, UP)) * (look.Bow or 0)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / look.Life
			local p, q = ends()
			if u >= 1 or not p or not q then return false end
			if look.Grow and u < look.Grow then q = p:Lerp(q, math.max(0.08, u / look.Grow)) end
			local way = q - p
			local far = way.Magnitude
			if far < 0.05 then return true end
			local hold = look.Hold or 0.25
			local left = if u < hold then 1 else 1 - (u - hold) / (1 - hold)
			local x0, x1 = (way + bend).Unit, (way - bend).Unit
			link.a0.WorldCFrame = CFrame.fromMatrix(p, x0, aside(x0))
			link.a1.WorldCFrame = CFrame.fromMatrix(q, x1, aside(x1))
			link.beam.FaceCamera = true
			link.beam.CurveSize0, link.beam.CurveSize1 = if look.Bow then far / 3 else 0, if look.Bow then far / 3 else 0
			local wide = look.Wide * (0.45 + 0.55 * left)
			link.beam.Width0, link.beam.Width1 = wide, wide * (look.Tip or 1)
			link.beam.Transparency = NumberSequence.new(1 - left ^ 0.7)
			link.beam.Enabled = true
			return true
		end,
		done = function()
			arcs -= 1
			kit.giveAll({ link })
		end,
	})
	return true
end

-- Lightning that crawls over a body: from one limb to another, over the outside.
local function crawl(row: any, body: Model, look: Look)
	local from, to = limbOf(row, body), limbOf(row, body)
	if not from or not to then return end
	local p, q = (aside(UP) + UP * (math.random() - 0.5)) * 0.62, (aside(UP) - UP * math.random() * 0.8) * 0.62
	zap(row, function(): (Vector3?, Vector3?)
		if not from:IsDescendantOf(workspace) or not to:IsDescendantOf(workspace) then return nil, nil end
		return from.Position + p, to.Position + q
	end, look)
end

---------------------------------------------------------------------------
-- The charge on the blade: it lives from the first cut until a while after the last
---------------------------------------------------------------------------
type Blade = { a0: Attachment, a1: Attachment, untilT: number, next: number, heat: number, drip: number }
local blades: { [Model]: Blade } = setmetatable({}, { __mode = "k" }) :: any

local function chargeBlade(row: any, body: Model, heat: number)
	local now = os.clock()
	local b = blades[body]
	if b then
		b.untilT = math.max(b.untilT, now + row.Blade.Stays)
		b.heat = math.min(1, math.max(b.heat, heat))
		return
	end
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return end
	local blade: Blade = { a0 = base, a1 = tip, untilT = now + row.Blade.Stays, next = now, heat = heat, drip = now }
	blades[body] = blade
	kit.host.run({
		step = function(t: number, dt: number): boolean
			if t >= blade.untilT or not blade.a1:IsDescendantOf(workspace) then return false end
			blade.heat = math.max(0.25, blade.heat - dt * 0.35)
			if t >= blade.next then
				local every = row.Blade.Every[kit.host.level()]
				if every <= 0 then return true end
				blade.next = t + every * lerp(1.5, 0.7, blade.heat)
				-- a piece of the blade, a hand's breadth off the steel
				local s0 = math.random() * 0.4
				local s1 = math.min(1.04, s0 + lerp(0.5, 0.85, math.random()))
				if math.random() < 0.5 then s0, s1 = s1, s0 end
				local off = (Vector3.new(math.random(), math.random(), math.random()) - Vector3.new(0.5, 0.5, 0.5)) * 0.35
				zap(row, function(): (Vector3?, Vector3?)
					if not blade.a1:IsDescendantOf(workspace) then return nil, nil end
					local p, q = blade.a0.WorldPosition, blade.a1.WorldPosition
					p -= (q - p) * 0.35 -- the trail covers only the outer part of the blade
					return p:Lerp(q, s0) + off, p:Lerp(q, s1) - off
				end, { Wide = row.Blade.Wide * lerp(0.7, 1.2, blade.heat), Life = 0.13, Hold = 0.4, Bright = row.Blade.Bright })
			end
			if t >= blade.drip then
				blade.drip = t + row.Blade.Drip
				kit.burst(row, { "Drip" }, blade.a0.WorldPosition:Lerp(blade.a1.WorldPosition, math.random()), UP, Vector3.zero, 1, 1)
			end
			return true
		end,
		done = function()
			if blades[body] == blade then blades[body] = nil end
		end,
	})
end

---------------------------------------------------------------------------
-- The one who is hit: marks add up over a combo, on the body and in the ground
---------------------------------------------------------------------------
type Stone = { part: Part, home: Vector3, up: number, turn: CFrame, spin: Vector3, high: number, v: Vector3, at: Vector3, slab: CFrame?, born: number }
type Mark = { hits: number, last: number, foot: Vector3, normal: Vector3, size: number, held: number, stones: { Stone }, falling: number?, looping: boolean, target: Model, hung: { Hung }, side: number, still: boolean }
type Hung = { called: number?, woke: number?, fades: boolean?, off: Vector3, last: Vector3, side: Vector3, pull: number? }
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local pool: any = nil
local stonesOut = 0

local function newStone(): Instance
	local part = Instance.new("Part")
	part.Name = "StormStone"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function takeStone(row: any, size: Vector3, colour: Color3): Part?
	if not pool then pool = kit.pool(newStone, 48) end
	if stonesOut >= row.StoneMost[kit.host.level()] then return nil end
	stonesOut += 1
	local part = pool:take() :: Part
	part.Shape = if math.random() < 0.6 then Enum.PartType.CornerWedge else Enum.PartType.Wedge
	part.Size = size
	part.Color = colour
	part.Material = row.Material
	part.Transparency = 0
	part.Parent = kit.host.folder()
	return part
end

local function liftStones(row: any, m: Mark, count: number)
	for _ = 1, count do
		local a, d = math.random() * 2 * math.pi, lerp(row.Around[1], row.Around[2], math.random() ^ 0.6)
		local size = lerp(row.Stone[1], row.Stone[2], math.random() ^ 1.7)
		local part = takeStone(row, Vector3.new(size, size * lerp(0.35, 0.6, math.random()), size * lerp(0.6, 1.3, math.random())), row.StoneColor:Lerp(row.StoneDark, math.random()))
		if not part then return end
		local home = help.onSlope(m.foot, m.normal, m.foot.X + math.cos(a) * d, m.foot.Z + math.sin(a) * d) + UP * (size * 0.2)
		part.CFrame = CFrame.new(home)
		table.insert(m.stones, { part = part, home = home, up = (0.3 + 0.7 * math.random()) * (1.2 - 0.16 * d), turn = CFrame.Angles(math.random() * 6, math.random() * 6, 0), spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 6, high = 0, v = Vector3.zero, at = home, born = os.clock() })
	end
end

-- Stones hang while the air is charged, are thrown when the bolt lands, lie and sink away. Slabs stand up out of the ground.
local function moveStones(row: any, m: Mark)
	if m.looping then return end
	m.looping = true
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			local fallen = m.falling
			if not fallen and now - m.last > row.Hang then
				m.falling = now
				fallen = now
			end
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			local lift = row.Lift * m.held
			for i, s in m.stones do
				if s.slab then
					local u = math.min(1, (now - s.born) / 0.09)
					parts[i], frames[i] = s.part, s.slab * CFrame.new(0, -s.part.Size.Y * (1 - u * (2 - u)) * 0.9, 0)
				else
					if not fallen then
						local goal = s.home.Y + lift * s.up + 0.1 * math.sin(s.high * 4 + s.home.X * 5)
						if not m.still then s.at += UP * ((goal - s.at.Y) * math.min(1, dt * 9)) end
						if not m.still then s.high += dt * 0.7 end
					else
						s.v -= UP * (row.Fall * dt)
						s.at += s.v * dt
						s.high += dt * math.min(3, s.v.Magnitude * 0.4)
						if s.at.Y <= s.home.Y then
							s.at = Vector3.new(s.at.X, s.home.Y, s.at.Z)
							s.v = if s.v.Y < -6 then s.v * Vector3.new(0.5, -0.3, 0.5) else Vector3.zero
						end
					end
					parts[i], frames[i] = s.part, CFrame.new(s.at) * s.turn * CFrame.Angles(s.spin.X * s.high, s.spin.Y * s.high, s.spin.Z * s.high)
				end
			end
			local after = if fallen then now - fallen - row.Rest else 0
			if after > 0 then
				for i, s in m.stones do frames[i] -= UP * (s.part.Size.Y * 1.6 * math.min(1, after / 0.6)) end -- back into the ground they came from
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return after < 0.6
		end,
		done = function()
			for _, s in m.stones do
				pool:give(s.part)
				stonesOut -= 1
			end
			table.clear(m.stones)
			m.looping = false
			if marks[m.target] == m then marks[m.target] = nil end
		end,
	})
end

-- The storm's sign, burnt into the ground: it glows white, then violet, and stays as a dark print.
local function sign(row: any, foot: Vector3, normal: Vector3, ahead: Vector3) -- ahead = where the top of the sign points
	local C = row.Sign
	if kit.host.level() >= C.CharFrom then
		onGround("StormChar", C.Char, 0, 1, 0, foot, normal, function(t: number): number?
			return if t < C.Stays then C.Size else nil
		end, function(t: number): number
			return lerp(1, lerp(C.CharAlpha, 1, math.max(0, t / C.Stays - 0.55) / 0.45), math.min(1, t / 0.12))
		end, ahead, C.Deep)
	end
	-- it is burnt in along its stroke, and cools behind the point that burns: white, violet, dark
	onGround("StormScorch", WHITE, if kit.isNight() then 1 else C.Emission, C.Bright, 0.05, foot + normal * 0.03, normal, function(t: number): number?
		return if t < C.Glow then C.Size else nil
	end, function(): number return 0 end, ahead, C.Deep, function(beam: Beam, t: number)
		local clear: { NumberSequenceKeypoint }, hue: { ColorSequenceKeypoint } = {}, {}
		for i = 0, 8 do
			local u = i / 8
			local age = t - u * C.Runs
			local cold = math.clamp(age / (C.Glow - C.Runs), 0, 1)
			clear[i + 1] = NumberSequenceKeypoint.new(u, if age <= 0 then 1 else cold ^ 2)
			hue[i + 1] = ColorSequenceKeypoint.new(u, if cold < 0.25 then WHITE:Lerp(row.Tint, cold * 4) else row.Tint:Lerp(C.Cold, (cold - 0.25) / 0.75))
		end
		beam.Transparency = NumberSequence.new(clear)
		beam.Color = ColorSequence.new(hue)
	end)
end

-- What makes it the storm: it marks them, then it answers. Every light hit leaves one splinter of lightning hanging by them, a wedge
-- of the storm's sign, almost still; the power move sends its bolt down through all of them. A combo broken off lets them go out one by one.
local function place(row: any, mine: Hung): Vector3
	return mine.last + mine.off * row.Mark.Off
end

local function hang(row: any, m: Mark, root: BasePart, info: HitInfo, cut: Vector3?)
	local K = row.Mark
	local n = #m.hung + 1
	if n > #K.Ways then return end
	local ahead = unit(info.blow * FLAT, Vector3.xAxis)
	local right = ahead:Cross(UP)
	-- the first hangs on the side the blade went out, the second opposite, the third above
	if n == 1 then m.side = if cut and cut:Dot(right) < 0 then -1 else 1 end
	local spot = K.Ways[n]
	local off = right * (spot[1] * m.side) + UP * spot[2] + ahead * spot[3]
	local mine: Hung = { called = nil, off = off, last = root.Position, side = right * (spot[1] * m.side) }
	m.hung[n] = mine
	local wound = info.position - root.Position
	local tie = 0
	local lean = unit(-right * (spot[1] * m.side) * 0.55 - UP, UP) -- its tail points down at them
	local night = kit.isNight()
	local picture = kit.image("StormMark")
	local links = { kit.takeLink(picture, row.Tint, if night then row.GlowNight else row.GlowDay, 0.1, 1) }
	if kit.host.level() >= 1 then links[2] = kit.takeLink(picture, row.ShadeTint, 0, 0, 1) end
	local t0 = os.clock()
	local spark = t0 + K.Sparks
	kit.host.run({
		step = function(now: number): boolean
			if root:IsDescendantOf(workspace) then mine.last = root.Position end
			local t = now - t0
			if not mine.called and now - m.last > row.Hang + K.OneByOne * (n - 1) then mine.called, mine.fades = now, true end
			local settled = math.clamp((t - 0.05) / K.Settles, 0, 1)
			local alpha, bright, size = K.Alpha * settled, lerp(K.Flare, K.Bright, settled), lerp(1.35, 1, settled)
			local woke = mine.woke
			if woke and now >= woke then
				local u = math.min(1, (now - woke) / 0.05)
				alpha, bright, size = K.Alpha * (1 - u), lerp(K.Bright, K.Flare, u), 1 + 0.25 * u
			end
			local called = mine.called
			if called and now >= called then
				local u = (now - called) / (if mine.fades then K.Fades else K.Bursts)
				if u >= 1 then return false end
				alpha = lerp(alpha, 1, u)
				if not mine.fades then size += 0.5 * u end
			end
			local at = place(row, mine) + UP * (0.05 * math.sin(now * 2.2 + n * 2))
			local long = size
			local way = lean
			local fly = math.min(1, t / K.Flies)
			if fly < 1 then
				-- torn out of the wound, it flies to its place and is drawn long on the way
				local from = mine.last + wound
				way = unit(from - at, lean)
				at = from:Lerp(at, 1 - (1 - fly) ^ 2.4)
				long = size * lerp(1.7, 1, fly)
			elseif m.still then
				-- it feels the sky: it trembles and is pulled towards it
				mine.pull = math.min(1, (mine.pull or 0) + 0.09)
				local pull = mine.pull :: number
				at += UP * (0.5 * pull) + Vector3.new(math.sin(now * 61 + n), math.sin(now * 53), math.sin(now * 47 + n)) * (0.07 * pull)
				long = size * (1 + 0.35 * pull)
			end
			local half = way * (K.Long * long / 2)
			if t >= tie and not called then
				-- a thread back to the wound it came from, close at first, then now and then
				tie = t + (if fly < 1 then 0.05 else K.Tie * lerp(0.7, 1.4, math.random()))
				zap(row, function(): (Vector3?, Vector3?)
					return place(row, mine) + lean * (K.Long * 0.45), mine.last + wound * 0.8
				end, { Wide = 1.1, Life = 0.16, Bow = 0.25, Hold = 0.3, Tip = 0.4 })
			end
			if now >= spark and not called then
				spark = now + K.Sparks * lerp(0.7, 1.3, math.random())
				kit.burst(row, { "Drip" }, at + half, lean, Vector3.zero, 1, 1)
			end
			for i, link in links do
				local grow = if i == 1 then 1 else K.Shade
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(at - half * (0.5 + 0.5 * grow), way, aside(way)), CFrame.fromMatrix(at + half * (0.5 + 0.5 * grow), way, aside(way))
				link.beam.FaceCamera = true
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.Brightness = if i == 1 then bright else 1
				link.beam.Width0, link.beam.Width1 = K.Long * size * K.Slim * grow, K.Long * size * K.Slim * grow
				link.beam.Transparency = NumberSequence.new(if i == 1 then alpha else lerp(K.ShadeAlpha, 1, alpha))
				link.beam.Enabled = true
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

local function lightHit(row: any, info: HitInfo, root: BasePart, m: Mark)
	local q = kit.host.level()
	local n = math.min(m.hits, 3)
	local at = info.position
	local size = row.HitSize[n]
	local cut, along = cutOf(info)
	-- one bold white shape along the cut for a moment, then it tears open
	gash(row, at, along, size)
	kit.burst(row, { "StarDark", "Star" }, at, along, Vector3.zero, 1, size)
	kit.burst(row, { "Splinter" }, at, unit(along + info.blow * 0.5, UP), Vector3.zero, 0.4 + 0.3 * n, 1)
	sprinkle(row, "Dust", m.foot, row.DustRing[q], 0.7, 0.06, 0.6 + 0.2 * n)
	shed(row, m.foot, m.normal, row.Pool.Size[n], 0.3)
	-- it runs over them from where it went in
	local start = at - root.Position
	for i = 1, row.HitArcs[q] * n do
		after(0.02 + 0.045 * (i - 1) / n, function()
			local limb = limbOf(row, info.target)
			if not limb then return end
			local off = (aside(UP) + UP * (math.random() - 0.5)) * 0.6
			zap(row, function(): (Vector3?, Vector3?) return root.Position + start, limb.Position + off end, { Wide = 1.5, Life = lerp(0.12, 0.18, math.random()), Bow = 0.35, Hold = 0.35, Tip = 0.35, Z = 1 })
		end)
	end
	hang(row, m, root, info, cut)
	kit.shine(row, function(): Vector3? return at end, info.bright)
end

-- What stays on the body: arcs run over it, fewer and fewer.
local function haunt(row: any, body: Model, seconds: number, rate: number)
	local every = row.BodyEvery[kit.host.level()] / rate
	local t0, due = os.clock(), 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= seconds then return false end
			if t >= due then
				due = t + every * (1 + 2.5 * t / seconds)
				crawl(row, body, { Wide = 1.05, Life = 0.15, Bow = 0.4, Hold = 0.35 })
			end
			return true
		end,
		done = function() end,
	})
end

---------------------------------------------------------------------------
-- The power move
---------------------------------------------------------------------------
type Leg = { from: Vector3, to: Vector3, starts: number, w0: number, w1: number, older: number, crowd: number? }

-- The bolt: down from the cloud to the first bend, then one prong through every mark into the ground (Hadad's fork when there are three).
-- Its tip races down (one prong leads), it strikes, draws itself again twice, thinner on the same road and never dark in between, and breaks up into beads from the top down.
local function bolt(row: any, foot: Vector3, normal: Vector3, hung: { Hung }): { Vector3 }
	local B = row.Bolt
	local q = kit.host.level()
	local night = kit.isNight()
	local lean = aside(UP)
	local crown = foot + UP * B.Crown + lean * 0.9
	local R = B.Race -- seconds each leg takes on its way down
	local legs: { Leg } = { { from = foot + UP * B.High - lean * 2, to = crown, starts = 0, w0 = 1.25, w1 = if #hung > 0 then 0.8 else 0.95, older = B.Older } }
	local feet: { Vector3 } = {}
	local through = false
	for _, h in hung do
		local at = place(row, h)
		local side = h.side.Magnitude > 0.3
		local to = if side then help.onSlope(foot, normal, foot.X + h.side.X * B.Out, foot.Z + h.side.Z * B.Out) else foot
		if side then table.insert(feet, to) else through = true end
		local late = if side then R else 0
		local thick = if side then B.Side else 0.8
		table.insert(legs, { from = crown, to = at, starts = R + late, w0 = thick, w1 = thick * 0.8, older = B.Older / 2, crowd = if side then 0 else B.Middle })
		table.insert(legs, { from = at, to = to + UP * 0.05, starts = R * 2 + late, w0 = thick * 0.85, w1 = thick * 0.42, older = 0 })
	end
	if not through then table.insert(legs, { from = crown, to = foot + UP * 0.05, starts = R, w0 = 0.95, w1 = 0.5, older = 0 }) end
	local made: { { link: any, spec: any, leg: Leg } } = {}
	for _, leg in legs do
		for _, spec in B.Layers do
			if q < (spec.From or 0) then continue end
			local link = kit.takeLink(kit.image(spec.Picture), spec.Tint, if night then spec.Night else spec.Day, spec.Z, 1)
			link.beam.Brightness = spec.Bright
			link.beam.FaceCamera = true
			link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
			table.insert(made, { link = link, spec = spec, leg = leg })
		end
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local alive = false
			for _, e in made do
				local spec, leg, link = e.spec, e.leg, e.link
				local down = (t - leg.starts) / R
				local wide, alpha = aged(spec.Keys, math.max(0, t - R * 4) * (1 + leg.older))
				if wide then alive = true end
				-- where the prongs meet their branches would pile up into a ball: at first only the middle one carries them, thin
				if wide and leg.crowd and spec.Branches then wide *= lerp(leg.crowd, 1, math.clamp((t - R * 4 - B.Clears[1]) / (B.Clears[2] - B.Clears[1]), 0, 1)) end
				if not wide or down <= 0 or alpha >= 1 then
					link.beam.Enabled = false
					continue
				end
				local x = unit(leg.to - leg.from, UP)
				local y = aside(x)
				-- what is left of it sinks and drifts apart
				local loose = if spec.Drift then UP * (-spec.Drift * math.max(0, t - spec.Keys[1][1])) else Vector3.zero
				local to = leg.from:Lerp(leg.to, math.min(1, down))
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(leg.from - x * 0.15 + loose, x, y), CFrame.fromMatrix(to + x * 0.15 + loose, x, y) -- a little over the bends: no gap and no cut edge
				link.beam.Width0, link.beam.Width1 = spec.Wide * wide * leg.w0, spec.Wide * wide * leg.w1
				link.beam.Transparency = NumberSequence.new(alpha)
				link.beam.Enabled = true
			end
			return alive
		end,
		done = function()
			for _, e in made do kit.giveAll({ e.link }) end
		end,
	})
	return feet
end

-- Lightning that runs out over the ground from where the bolt went in: uneven arms, each dies in its own time, from its end inward.
local function arm(row: any, foot: Vector3, normal: Vector3, way: Vector3, long: number, lives: number)
	local G = row.Arms
	local link = kit.takeLink(kit.image("StormArcA"), row.Tint, if kit.isNight() then 1 else 0.6, 0.08, 1)
	link.beam.Brightness = G.Bright
	local x = (way - normal * way:Dot(normal)).Unit
	local y = normal:Cross(x)
	local from = foot + normal * 0.13
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= lives then return false end
			local back = math.clamp((t - lives * 0.45) / (lives * 0.55), 0, 1)
			local far = long * math.min(1, 0.4 + t / 0.05) * (1 - 0.75 * back * back)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(from, x, y), CFrame.fromMatrix(from + x * far, x, y)
			link.beam.FaceCamera = false
			link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
			link.beam.Width0, link.beam.Width1 = G.Wide * (1 - 0.6 * back), G.Wide * (1 - 0.6 * back)
			link.beam.Transparency = NumberSequence.new(back ^ 1.5)
			link.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

local function slabs(row: any, m: Mark)
	local S = row.Slabs
	local count = S.Count[kit.host.level()]
	local turn = math.random() * 6
	for i = 1, count do
		local a = turn + 2 * math.pi * (i + (math.random() - 0.5) * 0.7) / count
		local way = around(a)
		local d, size = between(S.Out), between(S.Size)
		local part = takeStone(row, Vector3.new(size * lerp(0.8, 1.2, math.random()), size * lerp(0.9, 1.5, math.random()), size * 0.5), row.StoneColor:Lerp(row.StoneDark, math.random()))
		if not part then return end
		part.Shape = Enum.PartType.Wedge
		local home = help.onSlope(m.foot, m.normal, m.foot.X + way.X * d, m.foot.Z + way.Z * d)
		-- each leans away from where the bolt went in
		local frame = CFrame.lookAt(home, home + way) * CFrame.Angles(-math.rad(between(S.Lean)), (math.random() - 0.5) * 0.7, (math.random() - 0.5) * 0.5) * CFrame.new(0, size * 0.2, 0)
		part.CFrame = frame
		table.insert(m.stones, { part = part, home = home, up = 0, turn = CFrame.identity, spin = Vector3.zero, high = 0, v = Vector3.zero, at = home, slab = frame, born = os.clock() })
	end
end

local function land(row: any, info: HitInfo, m: Mark, s: any, feet: { Vector3 })
	local q = kit.host.level()
	local root = kit.rootOf(info.target)
	if root then
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		m.foot, m.normal = foot, normal
	end
	local foot, normal = m.foot, m.normal
	local now = os.clock()
	-- one loud thing at a time. First the bolt, which has just come in
	local ahead = unit((if info.attacker and kit.rootOf(info.attacker) then foot - kit.rootOf(info.attacker).Position else info.blow) * FLAT, Vector3.xAxis)
	for i = 1, row.LitCloud[q] do kit.burst(row, { "Lit" }, foot + UP * (row.Power.Sky - 0.5) + around(i * 2.1) * 1.8, UP, Vector3.zero, 1, 1) end -- the cloud lights up from within
	kit.burst(row, { "Nova" }, foot + UP * 2.6 + ahead * 1.6, UP, Vector3.zero, 1, 1) -- behind them: they stand dark in front of it
	kit.burst(row, { "Splinter" }, foot + UP * 2.6, UP, Vector3.zero, 1.4, 1.3)
	table.insert(feet, foot)
	local T = row.Beats
	local arms = row.Arms.Count[q]
	local turn = math.random() * 6.28
	for i = 1, arms do
		-- uneven: long ones beside short ones, one dies at once, one crackles on
		local a = turn + 6.28 * (i + (math.random() - 0.5) * 0.8) / arms
		arm(row, foot, normal, around(a), between(row.Arms.Long), lerp(row.Arms.Life[1], row.Arms.Life[2], ((i * 0.618) % 1) ^ 1.5))
	end
	for _, at in feet do
		if at ~= foot then
			kit.burst(row, { "Splinter" }, at + UP * 0.3, UP, Vector3.zero, 0.35, 0.8)
			for i = 1, math.min(3, q) do arm(row, at, normal, around(turn + i * 2.1), between(row.Arms.Long) * 0.45, 0.2 + 0.1 * i) end
		end
	end
	slabs(row, m)
	-- then the shock, as the bolt dies
	after(T.Ring, function()
		onGround("StormRing", row.Tint, if kit.isNight() then 1 else 0.5, 1.2, 0.1, foot + normal * 0.06, normal, function(t: number): number?
			return if t < 0.34 then lerp(2, row.RingWide, 1 - (1 - t / 0.34) ^ 2.2) else nil
		end, function(t: number): number return (t / 0.34) ^ 1.6 end)
	end)
	-- then what it drags along, low over the ground, and smoke that rises behind them and is gone
	after(T.Dust, function()
		sprinkle(row, "Wave", foot, row.WaveRing[q], 3, 0.03, 1)
		for i = 1, row.Plume[q] do kit.burst(row, { "Plume" }, foot + ahead * 3 + around(i * 2.4) * 0.8 + UP * 0.8, UP, Vector3.zero, 1, 1) end
	end)
	-- and the sign it leaves, read from where the blow came from
	after(T.Sign, function()
		local at = foot + ahead * row.Sign.Behind
		sign(row, help.onSlope(foot, normal, at.X, at.Z), normal, ahead:Cross(UP)) -- lies across their view, behind the one who was struck
	end)
	m.falling = now
	for _, stone in m.stones do
		if stone.slab then continue end
		stone.v = unit((stone.at - foot) * FLAT, Vector3.xAxis) * (row.Kick * (0.6 + 0.8 * math.random())) + UP * (6 + 16 * math.random())
	end
	help.touch("Bolt", foot, { Size = row.TouchSize[2], Strength = 1 })
	kit.shine(row, function(): Vector3? return foot + UP * 4 end, info.bright)
	haunt(row, info.target, 1.1, 1.6)
	shed(row, foot, normal, row.Pool.Size[4], 0.55)
	if info.attacker then chargeBlade(row, info.attacker, 1) end
	-- the one who was struck smokes and drips sparks, and those leap once more off the ground
	local smoulder, next_ = now + 1.1, 0
	if q >= 1 then
		kit.host.run({
			step = function(t: number): boolean
				if t >= smoulder then return false end
				if t >= next_ then
					next_ = t + row.Smoulder[q]
					local chest = info.target:FindFirstChild("UpperTorso")
					if chest and chest:IsA("BasePart") then
						local side = around(math.random() * 6.28)
						kit.burst(row, { "Wisp", "Drip" }, chest.Position + UP * 0.8 + side * 0.8, UP, Vector3.zero, 1, 1)
						kit.burst(row, { "Hop" }, foot + side * lerp(0.8, 4, math.random()) + UP * 0.15, UP, Vector3.zero, 1, 1)
					end
				end
				return true
			end,
			done = function() end,
		})
	end
	-- what is left leaps about in the crater
	local due, t0 = 0, now
	kit.host.run({
		step = function(t: number): boolean
			local since = t - t0
			if since >= row.Left.Seconds then return false end
			if since >= due then
				due = since + row.Left.Every[q] * (1 + 2 * since / row.Left.Seconds)
				local a, d = math.random() * 6.28, lerp(1, row.Slabs.Out[2] + 0.6, math.random())
				local p = help.onSlope(foot, normal, foot.X + math.cos(a) * d, foot.Z + math.sin(a) * d) + UP * 0.1
				local r = p + around(a + lerp(1.2, 2.4, math.random())) * lerp(1.4, 3, math.random())
				zap(row, function(): (Vector3?, Vector3?) return p, Vector3.new(r.X, p.Y + 0.1, r.Z) end, { Wide = 1.1, Life = 0.17, Bow = 1.4, Hold = 0.35 })
			end
			return true
		end,
		done = function() end,
	})
	-- the picture: one hard moment, then the light comes back
	local flash = if info.bright then 1 else 0
	local seen = share(row, foot, info)
	local dark = s.dark
	kit.host.run({
		step = function(t: number): boolean
			local since = t - now
			local G = row.Screen
			local leaves = math.clamp((since - G.HardFor) / G.HardOut, 0, 1) -- a few frames, not one step
			s.hard = flash * seen * (1 - leaves)
			s.ease = flash * seen * leaves * math.max(0, 1 - math.max(0, since - G.HardFor) / G.AfterFor) ^ 1.5
			s.dark = dark * math.max(0, 1 - since / G.Back) ^ 1.3 * (if flash > 0 then leaves else 1)
			grade()
			return since < G.Back + 0.02
		end,
		done = function()
			shades[s] = nil
			grade()
			kit.release(row)
		end,
	})
end

local function call(row: any, info: HitInfo, root: BasePart, m: Mark)
	if not kit.claim(row) then
		lightHit(row, info, root, m)
		return
	end
	local q = kit.host.level()
	local P = row.Power
	local s = { dark = 0, hard = 0, ease = 0, look = row.Screen }
	shades[s] = s
	local t0 = os.clock()
	local seen = share(row, m.foot, info)
	-- the blow itself, small: the sky's answer is the loud one
	local cut = cutOf(info)
	kit.burst(row, { "StarDark", "Star" }, info.position, if cut then unit(cut, UP) else aside(info.blow), Vector3.zero, 1, 0.8)
	kit.burst(row, { "Splinter" }, info.position, unit(info.blow + UP * 0.25, UP), Vector3.zero, 0.6, 1)
	help.touch("Charge", m.foot, { Size = row.TouchSize[1], Strength = 1, Seconds = P.Wait })
	liftStones(row, m, row.Stones[q])
	m.falling = nil
	moveStones(row, m)
	-- the sky closes over them
	local sky = m.foot + UP * P.Sky
	for i = 1, P.Clouds[q] do
		local way = around(i * 2.399)
		kit.burst(row, { "Cloud" }, sky + way * (1.7 * math.sqrt(i)) + UP * (math.random() * 1.8), unit(way:Cross(UP) - way * 0.4, UP), Vector3.zero, 1, lerp(0.75, 1.25, math.random()))
	end
	for i, h in m.hung do h.woke = t0 + P.First + P.Apart * (i - 1) end -- one, two, three
	local thread = false
	local feet: { Vector3 }? = nil
	local due, turn, drawn = 0, math.random() * 6, 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local u = math.clamp(t / P.Wait, 0, 1)
			s.dark = seen * u * (2 - u)
			grade()
			m.held = 1 + 0.6 * u
			local at = kit.rootOf(info.target)
			local heart = if at then at.Position else m.foot + UP * 3
			while t < P.Hush and drawn < P.Drawn[q] * t / P.Hush do
				-- the light around is pulled in to them
				drawn += 1
				turn += 2.4
				local from = heart + around(turn) * lerp(5, 7.5, math.random()) + UP * lerp(-2, 4, math.random())
				kit.burst(row, { "Drawn" }, from, (heart - from).Unit, Vector3.zero, 1, 1)
			end
			if t >= due and t < P.Hush then -- after that nothing moves: the held breath before the bolt
				due = t + P.Every[q]
				local a = math.random() * 6.28
				local p = m.foot + around(a) * lerp(1.6, 3.6, math.random())
				local high = lerp(1.5, 3, u) * lerp(0.7, 1.2, math.random())
				zap(row, function(): (Vector3?, Vector3?) return p, p + UP * high - around(a) * 0.8 end, { Wide = 1.2, Life = 0.2, Grow = 0.5, Hold = 0.6, Tip = 0.2 }) -- feelers reach up out of the ground
				crawl(row, info.target, { Wide = 1, Life = 0.14, Bow = 0.4 })
				if u > 0.3 then
					local b = math.random() * 6.28
					zap(row, function(): (Vector3?, Vector3?) return sky + around(b) * 1.5, sky + around(b + 1) * lerp(3, 5, math.random()) end, { Wide = 1.6, Life = 0.12, Hold = 0.5 })
				end
			end
			if t >= P.Hush and not thread then
				-- the held breath: nothing moves, one hair runs from them up into the cloud
				thread, m.still = true, true
				zap(row, function(): (Vector3?, Vector3?)
					local body = kit.rootOf(info.target)
					return (if body then body.Position else m.foot + UP * 3) + UP * 1.5, sky
				end, { Wide = 0.55, Life = P.Wait - P.Hush, Hold = 0.99, Grow = 0.45 })
			end
			if not feet and t >= P.Wait - row.Bolt.Race * 4 then
				local body = kit.rootOf(info.target)
				if body then m.foot, m.normal = help.groundUnder(body.Position, if info.attacker then { info.target, info.attacker } else { info.target }) end
				feet = bolt(row, m.foot, m.normal, m.hung)
				for _, h in m.hung do h.called = now + row.Bolt.Race end
				table.clear(m.hung)
			end
			if t < P.Wait or not feet then return true end
			m.still = false
			land(row, info, m, s, feet)
			return false
		end,
		done = function() end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeStorm.element = {
	start = function(s: any)
		chargeBlade(s.row, s.body, math.min(1, 0.35 + s.strength * 0.6))
		StrikeHeavy.band(s)
	end,
	feed = function(s: any, at: Vector3, base: Vector3)
		local before = StrikeHeavy.feed(s, at, base)
		local tips = s.tips
		if not before then return end
		local n = #tips - 1
		-- tendrils leap off the outside of the cut
		local row = s.row
		local T = row.Tendrils
		while n > 0 and s.along[n + 1] >= (s.nextTendril or T.First) do
			local where = s.nextTendril or T.First
			s.nextTendril = where + between(T.Apart)
			s.tendrils = (s.tendrils or 0) + 1
			if s.tendrils > T.Count[kit.host.level()] then return end
			local f = (where - s.along[n]) / math.max(s.along[n + 1] - s.along[n], 1e-4)
			local p = tips[n]:Lerp(at, f)
			local out, back = unit(at - base, UP), unit(tips[n] - at, UP)
			local tip = p + (out + back * lerp(0.1, 0.9, math.random()) + aside(out) * 0.35).Unit * between(T.Long) * (0.8 + 0.5 * s.strength)
			zap(row, function(): (Vector3?, Vector3?) return p, tip end, { Wide = T.Wide, Life = between(T.Life), Bow = 0.5, Grow = 0.2, Tip = 0.12 })
		end
	end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if not m or m.falling then
			m = { hits = 0, last = now, foot = foot, normal = normal, size = 0, held = 0, stones = {}, falling = nil, looping = false, target = info.target, hung = {}, side = 1, still = false }
			marks[info.target] = m
		end
		m.hits += 1
		m.last, m.foot, m.normal = now, foot, normal
		m.held = math.min(1, 0.35 * m.hits)
		if info.attacker then chargeBlade(row, info.attacker, if big then 1 else 0.5 + 0.2 * m.hits) end
		if big then
			call(row, info, root, m)
		else
			lightHit(row, info, root, m)
			liftStones(row, m, row.StonesLight[kit.host.level()])
			moveStones(row, m)
			haunt(row, info.target, 0.4 + 0.12 * m.hits, 1)
			help.touch("Charge", foot, { Size = row.TouchSize[1] * 0.6, Strength = 0.4, Seconds = 0.2 })
		end
	end,
}

function StrikeStorm.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeStorm.stats(): { arcs: number, stones: number }
	return { arcs = arcs, stones = stonesOut }
end

function StrikeStorm.stop()
	if pool then pool:destroy() end
	pool = nil
	arcs, stonesOut = 0, 0
	for _, t in { marks, blades } :: { any } do table.clear(t) end
end

return StrikeStorm
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeFire', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the fire strike as a heavy one (client): fire is a hunger nobody controls (owner, Dec 30: "fickle magic that burns uncontrolably"). Flames leap off the wound, come down where they like and run on; before the power move they leap back into the victim, then break loose, lopsided and in uneven beats, and starve.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, lights and loop (through StrikeCombos.install); numbers in StrikeComboData.fireHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MAX_DT = 1 / 30

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Wound = { limb: BasePart, at: Vector3, along: Vector3, out: Vector3, born: number }
type Tongue = { a: number, next: number, tall: number }
type Patch = { at: Vector3, way: number, turn: number, wait: number, born: number, lives: number, next: number, mood: number, change: number, went: number, wide: number }
type Fire = {
	target: Model, from: Model?, foot: Vector3, normal: Vector3, way: Vector3, hits: number, last: number, heat: number, owed: number, ate: number,
	wounds: { Wound }, reach: number, want: number, pace: number, breath: number, fed: number?, edge: { Tongue }, touch: any, over: boolean, inner: number, patches: { Patch }, spots: number, wild: number, side: number, hush: number,
}

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, between, unit, around, aside = StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.aside
local onGround, shed = StrikeHeavy.onGround, StrikeHeavy.shed
local after, gash, cutOf = StrikeHeavy.after, StrikeHeavy.gash, StrikeHeavy.cutOf
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeFire = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local fires: { [Model]: Fire } = setmetatable({}, { __mode = "k" }) :: any

local ropes = 0 -- leaping flames in the air

-- Its own wind: it leans one way, drops, and jumps round to another. One for all fires, so that a fight burns as one thing.
local wind, windNext = Vector3.zero, 0
local function gust(row: any, now: number): Vector3
	if now >= windNext then
		windNext = now + between(row.Gust.Every)
		wind = if math.random() < row.Gust.Calm then Vector3.zero else around(math.random() * 2 * math.pi) * between(row.Gust.Force)
	end
	return wind
end

-- A flame stands on the foot of its picture.
local function flame(row: any, name: string, foot: Vector3, size: number, carry: Vector3?)
	kit.burst(row, { name }, foot + UP * (row.Puffs[name].Size[1] * size * row.Foot), UP, (carry or Vector3.zero) + gust(row, os.clock()), 1, size)
end

-- A flame that leaps from one place to another: its head tears ahead, its tail lets go and follows, and it writhes on the way.
local function leap(row: any, from: () -> Vector3, to: () -> Vector3, high: number, flight: number, wide: number, landed: ((at: Vector3) -> ())?, breaks: number?)
	local L = row.Leap
	local q = kit.host.level()
	local arrive = function()
		if landed and not breaks then landed(to()) end
	end
	if ropes >= L.Most[q] then
		after(flight, arrive) -- too many in the air: it still catches there
		return
	end
	ropes += 1
	local n = L.Pieces[q]
	local links = {}
	local emission = if kit.isNight() then L.Night else L.Day
	for i = 1, n do
		links[i] = kit.takeLink(kit.image("FireRope"), L.Tint, emission, L.Z, 4)
		links[i].beam.Brightness = lerp(L.Bright, L.Head, (i / n) ^ 2)
	end
	local t0, phase, side = os.clock(), math.random() * 6, aside(UP) * FLAT
	side = unit(side, Vector3.xAxis)
	local start = math.random()
	local there = false
	local spark = 0
	local function at(u: number, a: Vector3, b: Vector3, now: number): Vector3
		local free = 4 * u * (1 - u)
		return a:Lerp(b, u) + UP * (high * free) + (side * math.sin(u * 7 + phase - now * 11) + UP * (0.6 * math.sin(u * 9 + phase * 2 - now * 13))) * (L.Writhe * free)
	end
	kit.host.run({
		step = function(now: number): boolean
			local t = (now - t0) / flight
			local head = math.min(1, 1 - (1 - math.min(t, 1)) ^ 1.6)
			local tail = math.clamp((t - L.Lets) / (1 + L.Drags - L.Lets), 0, 1) ^ 1.3
			local a, b = from(), to()
			if t >= 1 and not there then
				there = true
				arrive()
			end
			if breaks and t >= breaks then
				-- it tears in the air and comes down as burning scraps
				for i = 1, n do
					local p = at(lerp(tail, head, i / n), a, b, now)
					kit.burst(row, if i == n then { "Scrap", "Molten" } else { "Scrap" }, p, unit(b - a + UP * 2, UP), Vector3.zero, 1, lerp(0.7, 1.2, math.random()))
				end
				return false
			end
			if tail >= 0.98 then return false end
			local total = 0
			for i, link in links do
				local s0, s1 = (i - 1) / n, i / n
				local u0, u1 = lerp(tail, head, s0), lerp(tail, head, s1)
				local p0, p1 = at(u0, a, b, now), at(u1, a, b, now)
				local far = (p1 - p0).Magnitude
				if far < 0.03 then
					link.beam.Enabled = false
					continue
				end
				local d = math.max((u1 - u0) * 0.2, 1e-3)
				local x0 = unit(at(u0 + d, a, b, now) - at(u0 - d, a, b, now), UP)
				local x1 = unit(at(u1 + d, a, b, now) - at(u1 - d, a, b, now), UP)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p0, x0, aside(x0)), CFrame.fromMatrix(p1, x1, aside(x1))
				link.beam.FaceCamera = true
				link.beam.CurveSize0, link.beam.CurveSize1 = far / 3, far / 3
				-- drawn out thin behind, thick just before its head, and the head comes to a point
				local function full(k: number): number return (0.1 + 0.9 * k ^ 1.15) * math.min(1, (1 - k) / 0.1 + 0.2) end
				link.beam.Width0, link.beam.Width1 = wide * full(s0), wide * full(s1)
				link.beam.TextureLength = far / L.Picture
				link.beam:SetTextureOffset((start + total / L.Picture - now * L.Flow) % 1)
				link.beam.Transparency = NumberSequence.new(0)
				link.beam.Enabled = true
				total += far
			end
			if now >= spark and t < 1 then
				spark = now + 0.035
				local h = at(head, a, b, now)
				kit.burst(row, { "Shed" }, h, unit(h - at(math.max(0, head - 0.08), a, b, now), UP), Vector3.zero, 1, 1)
			end
			return true
		end,
		done = function()
			ropes -= 1
			kit.giveAll(links)
		end,
	})
end

---------------------------------------------------------------------------
-- On the one who was hit
---------------------------------------------------------------------------
-- The cut itself keeps glowing on the body, and cools from its ends inward.
local function wound(row: any, f: Fire, info: HitInfo, root: BasePart, along: Vector3)
	local W = row.Wound
	local best, near = root, math.huge
	for _, name in row.Limbs do
		local limb = info.target:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local d = (limb.Position - info.position).Magnitude
			if d < near then best, near = limb, d end
		end
	end
	local out = unit((info.position - best.Position) * FLAT, -info.blow)
	local at = best.Position + out * (math.min(best.Size.X, best.Size.Z) * 0.5 + 0.06) + UP * math.clamp(info.position.Y - best.Position.Y, -best.Size.Y * 0.35, best.Size.Y * 0.35)
	local mine: Wound = { limb = best, at = best.CFrame:PointToObjectSpace(at), along = best.CFrame:VectorToObjectSpace(along), out = best.CFrame:VectorToObjectSpace(out), born = os.clock() }
	table.insert(f.wounds, mine)
	if #f.wounds > W.Most then table.remove(f.wounds, 1) end
	local links = { kit.takeLink(kit.image("StrikeGlow"), W.Char, 0, 0.05, 1), kit.takeLink(kit.image("StrikeGlow"), W.Tint, if kit.isNight() then 1 else W.Emission, 0.12, 1) }
	kit.host.run({
		step = function(now: number): boolean
			if not mine.limb:IsDescendantOf(workspace) then return false end
			local t = now - mine.born
			-- it glows as long as the fire has something to eat here
			local cold = math.clamp((t - W.Glows) / W.Cools, 0, 1)
			if cold >= 1 and f.over then return false end -- the char stays until the fire is gone
			local frame = mine.limb.CFrame
			local p, x, z = frame:PointToWorldSpace(mine.at), frame:VectorToWorldSpace(mine.along), frame:VectorToWorldSpace(mine.out)
			x = unit(x - z * x:Dot(z), aside(z))
			local open = math.min(1, t / 0.05)
			for i, link in links do
				local far = W.Long * open * (if i == 1 then 1.15 else 1 - 0.65 * cold)
				local y = z:Cross(x)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p - x * far, x, y), CFrame.fromMatrix(p + x * far, x, y)
				link.beam.FaceCamera = false
				local wide = if i == 1 then W.Wide * 2.2 else W.Wide * (1 - 0.5 * cold) * (1 + 0.2 * math.sin(now * 23 + mine.born))
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.Brightness = if i == 1 then 1 else W.Bright
				link.beam.Transparency = NumberSequence.new(if i == 1 then 0.15 else cold ^ 2)
				link.beam.Enabled = true
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

-- It eats outward from the wounds: only what lies within its reach of one of them burns.
local function burning(row: any, f: Fire): (Vector3?, BasePart?)
	local w = f.wounds[math.random(math.max(1, #f.wounds))]
	if not w or not w.limb:IsDescendantOf(workspace) then return nil, nil end
	local from = w.limb.CFrame:PointToWorldSpace(w.at)
	for _ = 1, 4 do
		local limb = f.target:FindFirstChild(row.Limbs[math.random(#row.Limbs)])
		if limb and limb:IsA("BasePart") then
			local size = limb.Size
			local side = if math.random() < 0.5 then -1 else 1
			-- the back and the sides burn: the face stays clear to read the fighter
			local at = limb.CFrame * Vector3.new(size.X * 0.45 * side * math.random(), size.Y * (math.random() - 0.45), size.Z * lerp(0.15, 0.55, math.random()))
			if (at - from).Magnitude < f.ate then return at, limb end
		end
	end
	return from, w.limb
end

---------------------------------------------------------------------------
-- On the ground: burnt earth, embers in its cracks, and the edge that eats on
---------------------------------------------------------------------------
local function ground(row: any, f: Fire)
	local G = row.Ground
	local gone: number? = nil
	local function far(): number?
		if f.over then
			gone = gone or os.clock()
			if os.clock() - (gone :: number) >= G.Stays then return nil end
		end
		return math.max(0.05, f.reach) * G.Picture
	end
	local function left(): number return if gone then math.clamp((os.clock() - gone) / G.Stays, 0, 1) else 0 end
	local q = kit.host.level()
	local foot = f.foot
	if q >= G.CharFrom then
		onGround("FireChar", G.Tint, 0, 1, G.Under, foot, f.normal, far, function(): number return lerp(G.CharAlpha, 1, left() ^ 3) end, f.way)
	end
	if q >= G.VeinsFrom then
		onGround("FireVeins", G.Tint, if kit.isNight() then 0.8 else 0.35, 1, G.Under + 0.1, foot + f.normal * 0.02, f.normal, far, function(): number
			-- embers breathe, and go out long before the char does
			local heat = math.clamp(f.heat, 0, 1) ^ 1.6
			return 1 - heat * G.Embers * (0.85 + 0.15 * math.sin(os.clock() * 7))
		end, f.way)
	end
	onGround("FireRim", G.Tint, if kit.isNight() then 0.7 else 0.25, G.Bright, G.Under + 0.2, foot + f.normal * 0.04, f.normal, far, function(): number
		local starve = math.clamp((f.want - f.reach) / math.max(f.want, 0.1) * 6, 0, 1) -- hot while it still eats
		local live = if f.fed then math.max(starve, f.heat - 0.55) else math.max(starve, f.heat)
		return 1 - math.clamp(live, 0, 1) ^ 0.7 * (if f.breath > 0 then 1 - 0.7 * f.breath else 1)
	end, f.way)
end

-- Does a flame here stand between the camera and a fighter?
local function hides(at: Vector3, eye: Vector3, root: BasePart?): boolean
	if not root then return false end
	local to, on = (root.Position - eye) * FLAT, (at - eye) * FLAT
	local far = to.Magnitude
	if far < 1e-3 then return false end
	local along = on:Dot(to) / far
	return along < far + 0.3 and (on - to * (along / far)).Magnitude < 1.8
end

-- Burnt spots away from the main one: capped, each stays a while.
local function spot(row: any, f: Fire, at: Vector3, wide: number)
	local S = row.Spot
	if f.spots >= S.Most[kit.host.level()] then return end
	f.spots += 1
	onGround("FireChar", row.Ground.Tint, 0, 1, 0, at, f.normal, function(t: number): number?
		if t < S.Stays then return wide * (1 - (1 - math.min(1, t / 0.3)) ^ 2) * row.Ground.Picture + 0.02 end
		f.spots -= 1
		return nil
	end, function(t: number): number return lerp(row.Ground.CharAlpha, 1, math.max(0, t / S.Stays - 0.5) * 2) end)
end

-- Somewhere on the ground round `from` that this fire fancies, but never toward the one who struck.
local function fancy(row: any, f: Fire, from: Vector3, out: { number }, stray: number?): Vector3
	local striker = if f.from then kit.rootOf(f.from) else nil
	local way, far = around(math.random() * 2 * math.pi), between(out)
	-- more often to the sides of this player's view than straight away from it, where nobody would see it go
	local camera = workspace.CurrentCamera
	if camera then
		f.side = -f.side
		way = unit(way * (stray or 0.75) + unit(camera.CFrame.RightVector * FLAT, Vector3.xAxis) * f.side, way)
	end
	if striker then
		local toward = unit((striker.Position - from) * FLAT, Vector3.xAxis)
		if way:Dot(toward) > row.Leap.Shuns then way = unit(way - toward * (2 * way:Dot(toward)), -toward) end
	end
	return help.onSlope(f.foot, f.normal, from.X + way.X * far, from.Z + way.Z * far)
end

-- It catches here, and does not stay: it creeps off through the grass (burn() moves it).
local function catch(row: any, f: Fire, at: Vector3, wide: number, lives: number, way: number?)
	local now = os.clock()
	if #f.patches >= row.Patch.Most[kit.host.level()] then table.remove(f.patches, 1) end
	table.insert(f.patches, { at = at, way = way or math.random() * 2 * math.pi, turn = 0, wait = 0, born = now, lives = lives, next = now, mood = 1, change = now + 0.08, went = 0, wide = wide })
	spot(row, f, at, wide)
end

-- One step of such a fire: it leans the way it creeps, doubles back, all but dies, flares up, splits in two.
local function creep(row: any, f: Fire, p: Patch, now: number, dt: number, shut: (at: Vector3) -> boolean)
	local P = row.Patch
	local age = (now - p.born) / p.lives
	if now >= p.change then
		p.change = now + between(P.Mood)
		local roll = math.random()
		p.mood = if roll < 0.32 then 0.15 elseif roll < 0.62 then 0.55 else lerp(0.95, 1.4, math.random())
		if math.random() < 0.3 then p.way += (math.random() - 0.5) * 3.4 end
		if p.mood > 0.9 and age < 0.5 and p.wide > 0.6 and math.random() < P.Splits then
			p.wide *= 0.75
			catch(row, f, p.at, p.wide, p.lives * 0.7, p.way + (if math.random() < 0.5 then 1.4 else -1.4))
		end
	end
	p.turn = math.clamp(p.turn + (math.random() - 0.5) * P.Wild * dt, -9, 9)
	p.way += p.turn * dt
	local go = lerp(P.Speed[1], P.Speed[2], math.min(1, p.mood)) * (1 - 0.7 * age) * dt
	local far = p.at + around(p.way) * go
	local striker = if f.from then kit.rootOf(f.from) else nil
	if striker and ((far - striker.Position) * FLAT).Magnitude < row.Clear then
		p.way += 2
		return
	end
	p.at = help.onSlope(f.foot, f.normal, far.X, far.Z)
	p.went += go
	if p.went > P.Trail then
		p.went = 0
		spot(row, f, p.at, p.wide * lerp(0.45, 0.8, math.random()))
	end
	if now < p.next then return end
	p.next = now + lerp(0.13, 0.055, math.min(1, p.mood))
	local size = p.mood * p.wide * lerp(0.75, 1.15, math.random()) * (1 - 0.6 * age)
	if shut(p.at) then size = math.min(size, row.Edge.Before) end
	local lean = unit(around(p.way + (math.random() - 0.5) * 1.2) * between(P.Lean) + UP, UP)
	local at = p.at - around(p.way) * (0.5 * math.random()) + aside(lean) * ((math.random() - 0.5) * 0.6 * p.wide)
	kit.burst(row, { "Creep" }, at + lean * (row.Puffs.Creep.Size[1] * size * row.Foot), lean, gust(row, now), 1, size)
	if math.random() < 0.2 then kit.burst(row, { "Fly" }, at + UP * 0.4, UP, Vector3.zero, 1, 1) end
end

-- Where it comes down it catches, throws up its arms, and either leaps on or creeps away.
local function lands(row: any, f: Fire, at: Vector3, size: number, again: number)
	if f.over then return end
	local P = row.Patch
	catch(row, f, at, between(P.Wide) * size, between(P.Lives))
	kit.burst(row, { "Bite" }, at + UP * (1.4 * size), UP, Vector3.zero, 1, 0.75 * size)
	kit.burst(row, { "Molten" }, at + UP * 0.3, UP, Vector3.zero, 0.3, 0.8)
	if again > 0 and math.random() < row.Leap.Again then
		after(lerp(0.03, 0.2, math.random()), function()
			if f.over then return end
			local next_ = fancy(row, f, at, row.Leap.Skip)
			leap(row, function(): Vector3 return at + UP * 0.3 end, function(): Vector3 return next_ + UP * 0.2 end, lerp(1, 3, math.random()), between(row.Leap.Flight) * 0.8, row.Leap.Wide * 0.7 * size, function() lands(row, f, next_, size * 0.75, again - 1) end)
		end)
	end
end

-- One flame gets away from the wound.
local function escape(row: any, f: Fire, size: number, out: { number }, high: { number }, again: number, slow: number?, breaks: number?)
	local start = if #f.wounds > 0 then f.wounds[#f.wounds] else nil
	local root = kit.rootOf(f.target)
	local fixed = if root then root.Position else f.foot + UP * 3
	local goal = fancy(row, f, f.foot, out, 0.45)
	leap(row, function(): Vector3
		local body = kit.rootOf(f.target)
		if start and start.limb:IsDescendantOf(workspace) then return start.limb.CFrame:PointToWorldSpace(start.at) end
		return if body then body.Position else fixed
	end, function(): Vector3 return goal + UP * 0.2 end, between(high), between(row.Leap.Flight) * (slow or 1), row.Leap.Wide * size, function() lands(row, f, goal, math.min(size, 1.3), again) end, breaks)
end

local function burn(row: any, f: Fire)
	ground(row, f)
	kit.shine(row, function(): Vector3?
		local root = kit.rootOf(f.target)
		return if f.heat > 0.04 and not f.over then (if root then root.Position + UP else f.foot + UP * 2) else nil
	end, true)
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			local q = kit.host.level()
			local since = now - f.last
			f.heat = math.max(0, f.heat - dt * (if since > row.Starve then row.Cool else 0.12))
			f.ate += dt * row.Eats
			-- the edge runs out fast and slows as it starves
			local gap = f.want * (1 - 0.45 * f.breath) - f.reach
			f.reach += gap * math.min(1, dt * f.pace)
			local root = kit.rootOf(f.target)
			local carry = if root then root.AssemblyLinearVelocity * 0.35 else Vector3.zero
			if root and f.breath <= 0 then
				f.owed += dt * row.Body[q] * (if now < f.hush then row.Leap.Hush else 1) * math.min(1.5, f.heat) * (if kit.isMe(f.target) then row.Own else 1)
				while f.owed >= 1 do
					f.owed -= 1
					local at = burning(row, f)
					if at then
						local big = math.random() < 0.3 + 0.1 * f.hits
						flame(row, if big then "LickL" else "LickS", at - UP * 0.35, lerp(0.75, 1.2, math.random()) * (0.8 + 0.12 * math.min(f.hits, 4)), carry)
						if math.random() < 0.4 then kit.burst(row, { "Fly" }, at, UP, carry, 1, 1) end
					end
				end
			end
			-- the edge on the ground carries the flames, taller while it is still running
			if f.breath <= 0 and f.heat > 0.05 then
				local camera = workspace.CurrentCamera
				local eye = if camera then camera.CFrame.Position else f.foot + UP * 1000
				local striker = if f.from then kit.rootOf(f.from) else nil
				local count = row.Edge.Count[q] * math.clamp(f.reach / row.Reach[4], 0.25, 1)
				-- once it has fed the flames are down to embers within a second: burnt ground does not hurt and must not look as if
				local spent = if f.fed then math.clamp((now - (f.fed :: number) - row.Edge.Full) / row.Edge.Dies, 0, 1) else 0
				count *= 1 - spent
				for i, t in f.edge do
					if i > count then break end
					if now < t.next then continue end
					t.next = now + between(row.Edge.Again)
					-- it does not burn evenly: it races round the edge, here high, there gone
					local mood = math.sin(t.a * 2 + now * 6.5 + f.wild) + 0.7 * math.sin(t.a * 3 - now * 4.1 + f.wild * 2)
					if mood < -0.35 or now < f.hush and i % 3 > 0 then continue end
					local r = f.reach * (0.93 + 0.08 * math.sin(t.a * 5) + 0.05 * math.sin(t.a * 11))
					-- some of what is left inside still burns
					if i % 4 == 0 then r *= lerp(0.35, 0.8, math.random()) end
					local at = help.onSlope(f.foot, f.normal, f.foot.X + math.cos(t.a) * r, f.foot.Z + math.sin(t.a) * r)
					t.a += (math.random() - 0.5) * 0.25
					local size = t.tall * lerp(0.65, 1.3, math.clamp(mood / 1.5, 0, 1)) * lerp(row.Edge.Low, 1, math.clamp(gap / math.max(f.want, 1) * 3, 0, 1)) * math.clamp(f.heat * 1.6, 0.45, 1)
					-- low where it burns between this player's eye and the fight, tall behind it
					local before = math.clamp(((f.foot - eye) * FLAT).Magnitude - ((at - eye) * FLAT).Magnitude, 0, 3) / 3
					size *= lerp(1, row.Edge.Before, before)
					if hides(at, eye, root) or hides(at, eye, striker) then size = math.min(size, row.Edge.Before) end
					if striker and ((striker.Position - at) * FLAT).Magnitude < row.Clear then size *= 0.5 end -- it eats the victim, not the one who struck
					flame(row, "Ground", at, size * (1 - 0.6 * spent))
					if math.random() < 0.35 then kit.burst(row, { "Fly" }, at + UP * 0.4, UP, Vector3.zero, 1, 1) end
				end
			end
			-- the places it has leapt to
			if #f.patches > 0 and f.breath <= 0 then
				local camera = workspace.CurrentCamera
				local eye = if camera then camera.CFrame.Position else nil
				local striker = if f.from then kit.rootOf(f.from) else nil
				local function shut(at: Vector3): boolean return eye ~= nil and (hides(at, eye, root) or hides(at, eye, striker)) end
				for i = #f.patches, 1, -1 do
					local p = f.patches[i]
					if now - p.born >= p.lives then
						table.remove(f.patches, i)
						kit.burst(row, { "Ash", "Fly" }, p.at + UP * 0.3, UP, Vector3.zero, 1, 0.5)
					else
						creep(row, f, p, now, dt, shut)
					end
				end
			end
			-- what it has eaten: ash that floats up, smoke
			if f.fed and now >= f.inner then
				f.inner = now + row.AshEvery[q]
				local a, d = math.random() * 6.28, f.reach * math.sqrt(math.random())
				local at = help.onSlope(f.foot, f.normal, f.foot.X + math.cos(a) * d, f.foot.Z + math.sin(a) * d)
				kit.burst(row, { "Ash", "Fly" }, at + UP * 0.2, UP, Vector3.zero, 1, 1)
				if math.random() < 0.3 then kit.burst(row, { "Smoke" }, at + UP * 0.5, UP, Vector3.zero, 1, 0.55) end
				if root and math.random() < 0.35 then kit.burst(row, { "Smoke" }, root.Position + UP * 1.2 + around(a) * 0.5, UP, Vector3.zero, 1, 0.6) end
			end
			return f.heat > 0 or since < 0.5 or #f.patches > 0
		end,
		done = function()
			f.heat, f.over = 0, true
			if fires[f.target] == f then fires[f.target] = nil end
			kit.release(row)
		end,
	})
end

---------------------------------------------------------------------------
-- The hits
---------------------------------------------------------------------------
-- The blade goes in: a hot lens, the flames are blown on through them the way it went, and molten sparks.
local function bite(row: any, f: Fire?, info: HitInfo, root: BasePart, n: number)
	local _, along = cutOf(info)
	local at = info.position
	gash(row, at, along, row.HitSize[n])
	kit.burst(row, { "Bite" }, at + info.blow * 0.8, along, Vector3.zero, 1, row.HitSize[n])
	kit.burst(row, { "Molten" }, at, unit(along * 0.8 + info.blow * 0.6 + UP * 0.25, UP), Vector3.zero, 0.45 + 0.25 * n, 1)
	-- tongues that the blow drives out behind them, longest along the cut
	local count = row.Driven[kit.host.level()]
	for i = 1, count do
		local lean = lerp(-1, 1, (i - 0.5) / count)
		local way = unit(info.blow + along * (0.45 + 0.35 * lean) + UP * (0.25 + 0.3 * math.abs(lean)), UP)
		kit.burst(row, { "Driven" }, at + way * lerp(0.5, 1.2, math.random()), way, Vector3.zero, 1, lerp(0.7, 1.15, math.random()) * row.HitSize[n])
	end
	if f then
		wound(row, f, info, root, along)
		shed(row, f.foot, f.normal, row.Pool.Size[n], 0.4)
	end
end

-- It has all it needs: the blaze goes up behind them and out from under them, and the edge runs.
local function feedOn(row: any, info: HitInfo, f: Fire, s: any)
	local q = kit.host.level()
	local now = os.clock()
	local root = kit.rootOf(info.target)
	if root then
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		f.foot, f.normal = foot, normal
	end
	local foot = f.foot
	local heart = if root then root.Position else foot + UP * 3
	local camera = workspace.CurrentCamera
	local away = unit((heart - (if camera then camera.CFrame.Position else heart - info.blow)) * FLAT, info.blow) -- behind them as this player sees it
	f.breath, f.heat, f.fed, f.last, f.ate = 0, row.Feast, now, now, 99
	f.want, f.pace = row.Reach[4] * (1 + row.PerHit * (math.min(f.hits, 4) - 4)), row.Pace[2]
	local own = if kit.isMe(info.target) then row.OwnSize else 1 -- whoever burns must still see the one who struck
	local tilt = away:Cross(UP) * lerp(-1.6, 1.6, math.random()) -- never straight up: it breaks out to one side
	kit.burst(row, { "Bloom" }, heart + away * 1.8 + UP * 0.6 + tilt, unit(UP + tilt * 0.35, UP), Vector3.zero, 1, own)
	kit.burst(row, { "Molten" }, heart, UP, Vector3.zero, 2, 1.4)
	-- a few broad flames thrown out of them, no two alike, away from the blow and up
	local count = row.Thrown[q]
	local across = away:Cross(UP)
	local lean = info.blow:Dot(across)
	for i = 1, count do
		local a = lerp(-1.35, 1.35, (i - 0.5 + (math.random() - 0.5) * 0.9) / count) + lean * 0.5
		local way = unit(UP * math.cos(a) + across * math.sin(a) + away * 0.45, UP)
		local size = lerp(0.35, 1.45, ((i * 0.618) % 1) ^ 1.5)
		after(0.02 + 0.09 * math.random(), function()
			kit.burst(row, { "Thrown" }, heart + way * 1.4 + away * 1.2 - UP, way, Vector3.zero, 1, size * own)
		end)
	end
	-- it is loose: flames get away over everyone's head, two at once, then one, then a late one nobody counted on
	-- one low and far, one high and short on the other side a beat later, one that tears in the air
	for i = 1, row.Loose[q] do
		local way = row.Ways[(i - 1) % #row.Ways + 1]
		after(way.At + 0.05 * math.random(), function()
			if not f.over then escape(row, f, way.Size * row.Leap.Big, way.Out, way.High, way.Again, way.Slow, way.Breaks) end
		end)
	end
	-- it stands tall behind them for a moment
	for i, side in { 0, -1, 1, -1.9, 1.9 } do
		if i > row.Tower[q] then break end
		after(0.03 + 0.05 * math.abs(side), function()
			local at = foot + away * lerp(2, 1.2, math.abs(side) / 2) + across * (side * 1.9)
			flame(row, "Tower", help.onSlope(foot, f.normal, at.X, at.Z), lerp(1.1, 0.62, math.abs(side) / 1.9) * lerp(0.92, 1.08, math.random()) * own)
		end)
	end
	-- the edge: every place on it has its own height, a few high ones among low ones
	table.clear(f.edge)
	local most = row.Edge.Count[q]
	for i = 1, most do
		f.edge[i] = { a = 2 * math.pi * (i + (math.random() - 0.5) * 0.7) / most, next = now + 0.05 + 0.12 * math.random(), tall = lerp(0.6, 1.5, math.random() ^ 2.2) }
	end
	f.touch = help.touch("Burn", foot, { Size = f.want, Strength = 1, Seconds = 1.2, Id = f }) or f.touch
	shed(row, foot, f.normal, row.Pool.Size[4], 0.9)
	kit.shine(row, function(): Vector3? return if os.clock() - now < 0.15 then heart + UP * 2 + away * 2 else nil end, true)
	after(0.3, function()
		for i = 1, row.Plume[q] do kit.burst(row, { "Smoke" }, foot + away * 2.2 + around(i * 2.4) + UP * lerp(2, 4, math.random()), UP, Vector3.zero, 1, 1.6) end
	end)
	-- the light comes back
	local dark, seen = s.dark, share(row, foot, info)
	kit.host.run({
		step = function(t: number): boolean
			local since = t - now
			s.dark = dark * math.max(0, 1 - since / 0.08)
			s.ease = seen * math.max(0, 1 - since / row.Screen.AfterFor) ^ 1.5
			grade()
			return since < row.Screen.AfterFor
		end,
		done = function()
			shades[s] = nil
			grade()
		end,
	})
end

-- Before that it draws in its breath: every flame bends into them, the ground goes dim, one coal is left in their chest.
local function inhale(row: any, info: HitInfo, root: BasePart, f: Fire)
	local P = row.Power
	local q = kit.host.level()
	local s = { dark = 0, hard = 0, ease = 0, look = row.Screen }
	shades[s] = s
	local seen = share(row, f.foot, info)
	local t0 = os.clock()
	local coal = kit.takeLink(kit.image("StrikeGlow"), P.Coal, if kit.isNight() then 1 else 0.7, 1.1, 1)
	-- everything that got away leaps back into them, one after the other
	for i, p in f.patches do
		after(lerp(0, P.Hush * 0.45, (i - 1) / math.max(1, #f.patches)), function()
			leap(row, function(): Vector3 return p.at + UP * 0.3 end, function(): Vector3
				local body = kit.rootOf(info.target)
				return if body then body.Position + UP * 0.4 else f.foot + UP * 3
			end, lerp(1.5, 3.5, math.random()), P.Back, row.Leap.Wide * 0.8, nil)
		end)
	end
	table.clear(f.patches)
	local drawn, turn = 0, math.random() * 6
	local striker = if info.attacker then kit.rootOf(info.attacker) else nil
	local clear = unit(((if striker then root.Position - striker.Position else info.blow)) * FLAT, Vector3.xAxis)
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local u = math.clamp(t / P.Wait, 0, 1)
			f.breath, f.last = math.min(1, t / (P.Wait * 0.6)), now
			s.dark = seen * u * (2 - u)
			grade()
			local body = kit.rootOf(info.target)
			local heart = if body then body.Position + UP * 0.4 else f.foot + UP * 3
			while t < P.Hush and drawn < P.Drawn[q] * t / P.Hush do
				drawn += 1
				turn += 2.4
				-- off the burning ground and out of the air, in one bend to the heart
				-- from the sides and from behind them: nothing crosses the one who struck
				local out = around(turn)
				if clear:Dot(out) < 0.25 then out = unit(out - clear * (2 * clear:Dot(out)) + clear * 0.3, clear) end
				local from = f.foot + out * lerp(3.2, 6.5, math.random()) + UP * lerp(0.3, 4.5, math.random())
				local way = heart - from
				local far = way.Magnitude
				local speed = far / 0.2
				kit.burst(row, { if drawn % 3 == 0 then "Pulled" else "Drawn" }, from, unit(way + UP:Cross(way) * (if turn % 2 < 1 then 0.12 else -0.12), UP), Vector3.zero, 1, lerp(0.8, 1.2, math.random()) * speed / 25)
			end
			-- the coal: it swells, and just before it lets go it is small and white hot
			local size = if t < P.Hush then lerp(0.6, P.CoalSize, u) * (1 + 0.12 * math.sin(now * 38)) else P.CoalSize * lerp(0.8, 0.35, (t - P.Hush) / (P.Wait - P.Hush))
			local camera = workspace.CurrentCamera
			local x = if camera then camera.CFrame.RightVector else Vector3.xAxis
			if striker and camera then
				-- behind the back of the one who struck it would be lost: it shows past their shoulder
				local eye = camera.CFrame.Position
				local to = unit((heart - eye) * FLAT, x)
				local past = ((heart - striker.Position) * FLAT):Dot(x)
				if (striker.Position - eye):Dot(to) < (heart - eye):Dot(to) and math.abs(past) < P.Past then heart += x * (if past < 0 then -P.Past - past else P.Past - past) end
			end
			coal.a0.WorldCFrame, coal.a1.WorldCFrame = CFrame.fromMatrix(heart - x * size, x, UP), CFrame.fromMatrix(heart + x * size, x, UP)
			coal.beam.FaceCamera = true
			coal.beam.CurveSize0, coal.beam.CurveSize1 = 0, 0
			coal.beam.Width0, coal.beam.Width1 = size * 2, size * 2
			coal.beam.Color = ColorSequence.new(if t < P.Hush then P.Coal else P.CoalHot)
			coal.beam.Brightness = if t < P.Hush then 1.6 else 3
			coal.beam.Transparency = NumberSequence.new(0)
			coal.beam.Enabled = true
			if t < P.Wait then return true end
			feedOn(row, info, f, s)
			return false
		end,
		done = function() kit.giveAll({ coal }) end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeFire.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3)
		local before, now_ = StrikeHeavy.feed(s, at, base)
		if not before then return end
		local row = s.row
		local C = row.Shed
		-- small flames come loose from the cut and rise where it has been
		while now_ >= (s.nextLoose or C.First) do
			s.nextLoose = (s.nextLoose or C.First) + between(C.Apart)
			s.loose = (s.loose or 0) + 1
			if s.loose > C.Count[kit.host.level()] then return end
			local k = #s.tips
			local back = unit(s.tips[math.max(1, k - 1)] - at, UP)
			local p = at:Lerp(base, 0.12) + back * 0.6
			kit.burst(row, { "Loose" }, p, unit(back * 0.9 + UP * lerp(0.4, 1.2, math.random()), UP), Vector3.zero, 1, lerp(0.6, 1.25, math.random()))
			kit.burst(row, { "Fly" }, p, back, Vector3.zero, 1, 1)
		end
	end,
	-- the cut does not fade: it breaks up into flames that go their own way
	stop = function(s: any)
		local tips = s.tips
		if not tips or #tips < 4 then return end
		local row = s.row
		local count = row.Shed.Last[kit.host.level()]
		for i = 1, count do
			local k = math.clamp(math.floor(#tips * lerp(0.3, 1, i / count)), 2, #tips)
			after(0.05 * math.random() + 0.06 * (1 - i / count), function()
				kit.burst(row, { "Loose" }, tips[k]:Lerp(s.insides[k], 0.15 * math.random()), unit(UP + (tips[k - 1] - tips[k]) * 0.4, UP), Vector3.zero, 1, lerp(0.7, 1.3, math.random()))
			end)
		end
	end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local big = help.isBig(row, info)
		local f = fires[info.target]
		-- a new fire where the old one has fed, or where they have run away from it
		if f and (f.fed or f.breath > 0 or ((f.foot - foot) * FLAT).Magnitude > row.Rejoin) then
			f.heat = math.min(f.heat, 0.3)
			if f.breath > 0 then
				bite(row, nil, info, root, 2)
				return
			end
			f = nil :: any
		end
		if not f then
			if not kit.claim(row) then
				bite(row, nil, info, root, if big then 3 else 1)
				return
			end
			f = {
				target = info.target, from = info.attacker, foot = foot, normal = normal, way = unit(info.blow * FLAT, Vector3.xAxis), hits = 0, last = now, heat = row.Heat[1], owed = 1, ate = 0.7,
				wounds = {}, reach = 0.2, want = 0.2, pace = row.Pace[1], breath = 0, fed = nil, edge = {}, touch = nil, over = false, inner = 0, patches = {}, spots = 0, wild = math.random() * 6, side = if math.random() < 0.5 then 1 else -1, hush = 0,
			}
			fires[info.target] = f
			for i = 1, row.Edge.Count[kit.host.level()] do f.edge[i] = { a = i * 2.4, next = now + 0.1 * math.random(), tall = lerp(0.35, 0.8, math.random() ^ 2) } end
			burn(row, f)
		end
		f.hits += 1
		f.last, f.from = now, info.attacker
		local n = math.min(f.hits, 3)
		bite(row, f, info, root, n)
		f.heat = row.Heat[n]
		f.want = math.max(f.want, row.Reach[n])
		if big then
			inhale(row, info, root, f)
		else
			-- one flame more gets away with every hit, each in its own time
			for i = 1, math.min(n, row.Leap.PerHit[kit.host.level()]) do
				after(if i == 1 then row.Leap.After else row.Leap.After + lerp(0.1, 0.28, math.random()), function()
					if i == 1 then f.hush = os.clock() + row.Leap.Flight[2] end -- the one loud thing now: the rest burns low
					if not f.over and f.breath <= 0 then escape(row, f, lerp(0.7, 1, math.random()), row.Leap.Out, row.Leap.High, 1) end
				end)
			end
			f.touch = help.touch("Burn", f.foot, { Size = f.want, Strength = 0.35 + 0.1 * n, Seconds = 0.6, Id = f }) or f.touch
		end
	end,
}

function StrikeFire.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeFire.stats(): { fires: number }
	local n = 0
	for _ in fires do n += 1 end
	return { fires = n }
end

function StrikeFire.stop()
	table.clear(fires)
	ropes = 0
end

return StrikeFire
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeCombos', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the school strikes drawn as whole combos (client): fire hungers outward from its victim, storm waits and then falls, sea trails the blade and rolls on when it stops, holy draws a sign line by line.
-- Dependencies: StrikeSchools (calls install and lends its beams, bursts, lights and loop), rows in StrikeComboData, WorldTouch (optional: tells the grass what the strike did).
-- Public: install(kit, elements), ready(row). Looks only: when a hit lands and what it does is the server's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local StrikeFire = require((script.Parent :: Instance):WaitForChild("StrikeFire")) :: any
local StrikeStorm = require((script.Parent :: Instance):WaitForChild("StrikeStorm")) :: any

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MAX_DT = 1 / 30
local ALONG, ACROSS = 9, 5 -- joints of the sea sheet (models/strikefx/sea_sheet.py)

local StrikeCombos = {}

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }

local kit: any
local touchModule: any = nil

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function between(range: { number }): number
	return lerp(range[1], range[2], math.random())
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function unit(v: Vector3, other: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else other
end

local function isBig(row: any, info: HitInfo): boolean
	return info.finisher or info.strength >= row.BigFrom
end

-- Tells the ground what happened there (grass thread's service); nil without it, or when it is too far to be seen.
local function touch(kind: string, position: Vector3, options: any): any
	if not touchModule then
		local found = ReplicatedStorage:FindFirstChild("WorldTouch")
		if not found then return nil end
		touchModule = require(found) :: any
	end
	return touchModule.send(kind, position, options)
end

-- How much bigger than a person the one who was hit is.
local function bulk(root: BasePart): number
	return math.clamp(root.Size.Y / 2, 1, 2.5)
end

-- The ground under a point: a place on it, its slope, and whether things grow there.
local function groundUnder(at: Vector3, ignore: { Instance }): (Vector3, Vector3, boolean)
	local list = table.clone(ignore)
	table.insert(list, kit.host.folder() :: Instance)
	local hit = kit.host.ray(at, -UP * 12, list)
	if not hit then return at - UP * 3, UP, false end
	local m = hit.Material
	local soft = m == Enum.Material.Grass or m == Enum.Material.LeafyGrass or m == Enum.Material.Ground or m == Enum.Material.Mud
	if not soft then
		-- the map's own ground is painted plastic: its facets say what they are, the older ones only show it by their colour
		local kind, c = hit.Instance:GetAttribute("Ground"), hit.Instance.Color
		if kind then soft = kind == "Grass" or kind == "Earth"
		elseif m == Enum.Material.SmoothPlastic then soft = c.G > c.R * 0.85 and c.G > c.B * 1.25 end
	end
	return hit.Position, if hit.Normal.Y > 0.4 then hit.Normal else UP, soft
end

-- The point of a sloped ground right above or below (x, z).
local function onSlope(foot: Vector3, normal: Vector3, x: number, z: number): Vector3
	return Vector3.new(x, foot.Y - (normal.X * (x - foot.X) + normal.Z * (z - foot.Z)) / normal.Y, z)
end

local function attackLine(target: BasePart, attacker: Model?, blow: Vector3): Vector3
	local from = kit.rootOf(attacker)
	return unit((if from then target.Position - from.Position else blow) * FLAT, Vector3.xAxis)
end

---------------------------------------------------------------------------
-- Fire: a hunger. The cut burns away, the flames jump to the victim and eat outward along the ground, then starve.
---------------------------------------------------------------------------
type Spot = { at: Vector3, field: number, big: boolean, lit: number?, next: number, lasts: number, ash: boolean }
type Fire = { target: Model, centre: Vector3, hits: number, size: number, steps: { { from: number, to: number, t0: number, seconds: number } }, touch: any, spots: { Spot }, heat: number, last: number, untilT: number, owed: number, tall: number, from: Model? }
local fires: { [Model]: Fire } = setmetatable({}, { __mode = "k" }) :: any
local fireCount = 0

local CUT_FLAME = { "LickS" }
local LICK = { { "LickA" }, { "LickB" } }
local FLOOR_FLAME = { { "GroundS" }, { "GroundL" } }
local FLOOR_FOOT = { "GroundFoot" } -- small flames and a low glow in front: no flame shows where it stands

-- A flame that is dragged along behind the blade: its foot on the cut, its tip back where the blade came from.
local function dragged(row: any, at: Vector3, way: Vector3, size: number)
	local lean = row.CutLean
	local up = unit(UP * lerp(lean[1], lean[2], math.random()) - way, UP)
	kit.burst(row, CUT_FLAME, at + up * (row.Puffs[CUT_FLAME[1]].Size[1] * size * 0.34), up, Vector3.zero, 1, size)
end

-- Many small ones, few large: a row of equal flames reads as candles.
local function cutSize(row: any): number
	return lerp(row.CutSize[1], row.CutSize[2], math.random() ^ 1.5)
end

local function flame(row: any, names: { string }, at: Vector3, size: number?, foot: number?)
	-- a flame stands on the lower third of its picture
	kit.burst(row, names, at + UP * (row.Puffs[names[1]].Size[1] * (size or 1) * (foot or 0.36)), UP, Vector3.zero, 1, size or 1)
end

-- WorldTouch owns the burn edge, so that flames stand on the scorch line; without it a plain ragged circle.
local function fieldOf(f: Fire, x: number, z: number): number
	if f.touch then return touchModule.field(f.touch, x, z) end
	return Vector3.new(x - f.centre.X, 0, z - f.centre.Z).Magnitude * (1 + 0.15 * math.sin(x * 1.7 + z * 0.9) + 0.07 * math.sin(z * 2.3 - x * 1.1))
end

local function reachOf(f: Fire, now: number): number
	if f.touch then return touchModule.reach(f.touch, now) end
	local far = 0
	for _, step in f.steps do
		local left = 1 - math.clamp((now - step.t0) / step.seconds, 0, 1)
		far += (step.to - step.from) * (1 - left * left)
	end
	return far
end

local function scatter(row: any, f: Fire, foot: Vector3, normal: Vector3, far: number)
	local want = row.Spots[kit.host.level()]
	local ring, turn = math.floor(want * row.Ring), math.random() * 2 * math.pi
	for try = 1, want * 8 do
		if #f.spots >= want then break end
		local a, d = math.random() * 2 * math.pi, far * 1.1 * math.random() ^ 0.6
		-- first a closed ring along the edge, then the inside
		if try <= ring then a, d = turn + try / ring * 2 * math.pi, far * lerp(0.72, 0.86, math.random()) end
		local at = onSlope(foot, normal, foot.X + math.cos(a) * d, foot.Z + math.sin(a) * d)
		local field = fieldOf(f, at.X, at.Z)
		local free = field < far - 0.05 and field > 0.35
		for _, other in f.spots do
			if not free or (other.at - at).Magnitude < row.Apart then
				free = false
				break
			end
		end
		if free then table.insert(f.spots, { at = at, field = field, big = math.random() < 0.42, lit = nil, next = 0, lasts = lerp(row.Burn[1], row.Burn[2], math.random()), ash = false }) end
	end
end

-- Does a flame here stand between the camera and a fighter?
local function hides(at: Vector3, eye: Vector3, root: BasePart?): boolean
	if not root then return false end
	local to, on = (root.Position - eye) * FLAT, (at - eye) * FLAT
	local far = to.Magnitude
	if far < 1e-3 then return false end
	local along = on:Dot(to) / far
	return along < far + 0.3 and (on - to * (along / far)).Magnitude < 1.7
end

local function burn(row: any, f: Fire)
	kit.shine(row, function(): Vector3?
		local root = kit.rootOf(f.target)
		return if f.heat > 0.05 then (if root then root.Position else f.centre + UP * 2) else nil
	end, true)
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			local since = now - f.last
			f.heat = math.max(0, f.heat - dt * (if since > row.Starve then row.Cool else 0.28))
			-- on the one who was hit
			local root = kit.rootOf(f.target)
			if root then
				f.owed += dt * row.Body[kit.host.level()] * math.min(f.heat, 1.6) * (if kit.isMe(f.target) then row.Own else 1)
				while f.owed >= 1 do
					f.owed -= 1
					local limb = f.target:FindFirstChild(row.Limbs[math.random(#row.Limbs)])
					local host = if limb and limb:IsA("BasePart") then limb else root
					-- their back and sides burn: face and chest stay clear to read the fighter
					local size = host.Size
					local at = host.CFrame * Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.3) * size.Y, size.Z * (0.2 + 0.4 * math.random()))
					flame(row, LICK[if math.random() < 0.4 and f.heat > 0.6 then 2 else 1], at - UP * 0.4)
				end
			end
			-- on the ground: a spot catches when the front reaches it, burns a while and is ash
			local reach = reachOf(f, now)
			local striker = if f.from then kit.rootOf(f.from) else nil
			local camera = workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else f.centre + UP * 1000
			for _, spot in f.spots do
				if spot.field > reach then continue end
				local lit = spot.lit
				if not lit then
					lit = now
					spot.lit = now
					spot.next = now
				end
				if now - (lit :: number) < spot.lasts then
					if now >= spot.next then
						spot.next = now + between(row.Again)
						if striker and ((striker.Position - spot.at) * FLAT).Magnitude < row.Clear then continue end -- it eats the victim, not the one who struck
						-- a power move stands tall for a moment, then it is down at the knee
						local tall = spot.big and now < f.tall and not hides(spot.at, eye, root) and not hides(spot.at, eye, striker)
						local size = lerp(row.Low[1], row.Low[2], math.random()) * (if now - (lit :: number) > spot.lasts * 0.55 then 0.75 else 1)
						flame(row, FLOOR_FLAME[if tall then 2 else 1], spot.at, if tall then 1 else size, row.Foot)
						if spot.big then
							local near = unit((eye - spot.at) * FLAT, Vector3.xAxis)
							flame(row, FLOOR_FOOT, spot.at + near * 0.4 + near:Cross(UP) * (math.random() - 0.5), 1, row.Foot)
							kit.burst(row, { "Bed" }, spot.at + UP * 0.35, UP, Vector3.zero, 1, 1)
						end
						if math.random() < 0.3 then kit.burst(row, { "Fly" }, spot.at + UP * 0.5, UP, Vector3.zero, 1, 1) end
					end
				elseif not spot.ash then
					spot.ash = true
					kit.burst(row, { "Ash" }, spot.at + UP * 0.2, UP, Vector3.zero, 1, 1)
				end
			end
			return now < f.untilT
		end,
		done = function()
			f.heat = 0 -- its light goes out
			if fires[f.target] == f then fires[f.target] = nil end
			kit.release(row)
		end,
	})
end

local fire = {
	-- the first flames catch right behind the blade, so that they sit on the cut and not where it has been
	feed = function(s: any, at: Vector3)
		local row = s.row
		local before = s.points[#s.points - 1]
		if not before then return end
		local step, most = (at - before).Magnitude, row.CutFlames[kit.host.level()] * row.CutEarly * math.clamp(s.travelled / row.CutLong, 1, 2) -- a whirl has a second round
		if step < 1e-3 then return end
		local fed, due, way = s.flames or 0, s.flameAt or 0.3, (at - before) / step
		-- a fast blade is studs further each time: the flames are laid out along the way in between, each over a third of the last
		while fed < most and s.travelled >= due do
			fed += 1
			local size = cutSize(row)
			dragged(row, at:Lerp(before, math.clamp((s.travelled - due) / step, 0, 1)), way, size)
			due += row.Puffs[CUT_FLAME[1]].Size[1] * size * row.CutLap
			if fed > 2 and math.random() < row.CutGap[1] then due += row.CutGap[2] * (0.6 + 0.8 * math.random()) end
		end
		s.flameAt = due
		s.flames = fed
	end,
	-- the cut that was left in the air feeds the rest while it burns away (StrikeFX draws the burning, row.Cut.Burn)
	stop = function(s: any)
		local row = s.row
		local n = #s.points
		local flames, embers = row.CutFlames[kit.host.level()], row.CutEmbers[kit.host.level()]
		if n < 3 then return end
		local t0, fed, thrown = os.clock(), s.flames or 0, 0
		kit.host.run({
			step = function(now: number): boolean
				local u = (now - t0) / row.CutFeed
				while fed < flames * math.min(u, 1) do
					fed += 1
					-- the start of the cut goes out first: what is still fed is fed near its end
					local x = lerp(1, n - 0.01, 0.35 + 0.6 * math.random() ^ 0.7)
					local k = math.floor(x)
					local a, b = s.points[k], s.points[k + 1]
					dragged(row, a:Lerp(b, x - k), unit(b - a, UP), row.CutSize[1])
				end
				while thrown < embers * math.min(u, 1) do
					thrown += 1
					kit.burst(row, { "Fly" }, s.points[math.random(n)], UP, Vector3.zero, 1, 1)
				end
				return u < 1
			end,
			done = function() end,
		})
	end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local ignore: { Instance } = { info.target }
		if info.attacker then table.insert(ignore, info.attacker) end
		local foot, normal, soft = groundUnder(root.Position, ignore)
		local big = isBig(row, info)
		-- the flames jump over: a few licks from the blade into the body
		for k = 1, if big then 4 else 2 do
			flame(row, LICK[if big or k == 1 then 2 else 1], info.position + info.blow * (0.35 * k) + UP * (math.random() * 1.2 - 1))
		end
		kit.burst(row, { "Ember" }, info.position, unit(info.blow + UP, UP), Vector3.zero, if big then 2 else 1, 1)

		local f = fires[info.target]
		if f and (f.centre - foot).Magnitude > row.Rejoin * bulk(root) then f = nil :: any end
		if not f then
			if not kit.claim(row) then return end
			fireCount += 1
			f = { target = info.target, centre = foot, hits = 0, size = 0, steps = {}, touch = nil, spots = {}, heat = 0.1, last = now, untilT = now, owed = 0, tall = 0, from = info.attacker }
			fires[info.target] = f
			burn(row, f)
		end
		f.hits += 1
		f.last = now
		f.from = info.attacker
		if big then f.tall = now + row.Tall end
		f.heat += row.Heat[if big then 3 else math.min(f.hits, 2)]
		local stage = if big then 3 else math.min(f.hits, 2)
		local scale = (if soft then 1 else row.Stone) * bulk(root)
		local size, seconds = row.Reach[stage] * scale, row.Spread[stage]
		if size > f.size then
			table.insert(f.steps, { from = f.size, to = size, t0 = now, seconds = seconds })
			f.size = size
		end
		f.touch = touch("Burn", f.centre, { Size = f.size, Strength = row.Send[stage], Seconds = seconds, Id = f }) or f.touch
		if #f.spots == 0 then scatter(row, f, foot, normal, row.Reach[3] * scale) end
		f.untilT = math.max(f.untilT, now + seconds + row.Burn[2] + 0.3)
	end,
}

---------------------------------------------------------------------------
-- Storm: a delay. A near-silent cut; everything light lifts off the ground; then the bolt.
---------------------------------------------------------------------------
type Stone = { part: Part, home: Vector3, near: number, up: number, turn: CFrame, spin: Vector3, high: number, v: Vector3, at: Vector3 }
type Charge = { target: Model, t0: number, delay: number, big: boolean, struck: boolean, bright: boolean, stones: { Stone }, foot: Vector3, struckAt: number, info: HitInfo, mote: number }
local charges: { [Model]: Charge } = setmetatable({}, { __mode = "k" }) :: any
local stonePool: any = nil

local function newStone(): Instance
	local part = Instance.new("Part")
	part.Name = "StormStone"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- One jagged line that lives for a moment: a wide glow with a hard core.
type Line = { glow: { any }, core: { any }, points: { Vector3 }, width: { number }, swell: { number }?, beads: number? } -- hidden = pieces left out
local function line(row: any, points: { Vector3 }, w0: number, w1: number, coreOnly: boolean?): Line
	local core, glow = {}, {}
	local texture = kit.image("StormStrikeBolt")
	for _ = 1, #points - 1 do
		table.insert(core, (kit.takeLink(texture, row.Core, 1, 0.3, 1)))
		if not coreOnly then table.insert(glow, (kit.takeLink(texture, row.Glow, if kit.isNight() then row.GlowNight else row.GlowDay, 0.2, 1))) end
	end
	return { glow = glow, core = core, points = points, width = { w0, w1 } }
end

local function drawLine(row: any, l: Line, left: number)
	left = math.clamp(left, 0, 1)
	local last = #l.points - 1
	local function wide(s: number): number
		local w = lerp(l.width[1], l.width[2], s) * (0.5 + 0.5 * left)
		local i = math.floor(s * last + 0.5)
		if l.swell then w *= l.swell[i + 1] or 1 end
		-- cooling: it is drawn in to nothing between the beads, so no piece has a cut-off end
		if l.beads then w *= lerp(1, math.max(0, math.cos(2 * math.pi * i / row.Bolt.Beads)), l.beads) end
		return w
	end
	if #l.glow > 0 then
		kit.lay(l.glow, l.points, false, wide, function(): number return 1 - left ^ 0.6 end)
		kit.lay(l.core, l.points, false, function(s: number): number return wide(s) * row.CoreShare end, function(): number return 1 - left ^ 0.8 end)
	else
		kit.lay(l.core, l.points, false, wide, function(s: number): number return 1 - left * (1 - 0.5 * s) end)
	end
end

local function dropLine(l: Line)
	kit.giveAll(l.glow)
	kit.giveAll(l.core)
end

-- Runs a set of lines for `life` seconds and gives them back. shape(u) may rebuild them.
local function lines(row: any, life: number, made: { Line }, each: ((k: number, l: Line, t: number) -> number)?)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= life then return false end
			for k, l in made do drawLine(row, l, if each then (each :: any)(k, l, t) else (1 - t / life) ^ 1.3) end
			return true
		end,
		done = function()
			for _, l in made do dropLine(l) end
		end,
	})
end

local function quickArc(row: any, c: Charge, root: BasePart)
	local arc = row.Arc
	-- it comes in along the line of the cut
	local from = root.Position - unit(c.info.blow, UP) * 4 + UP * 1.6
	local body = root.Position + UP * 0.4
	local side = (root.CFrame.RightVector * FLAT).Unit
	local way = if math.random() < 0.5 then 1 else -1
	local ends = { { from, body, 3 }, { body, root.Position + UP * 1.9 + side * (0.6 * way), 2 }, { body, c.foot + side * (-0.9 * way) + UP * 0.05, 2 } }
	local made = {}
	for k, e in ends do made[k] = line(row, kit.broken({ e[1], e[2] }, arc.Rough, e[3] :: any), arc.Width[1] / (if k == 1 then 1 else 1.8), arc.Width[2] / (if k == 1 then 1 else 2.5), k > 1) end
	local turned = false
	lines(row, arc.Life, made, function(k: number, l: Line, t: number): number
		if t > arc.Reshape and not turned then
			if k == #ends then turned = true end
			l.points = kit.broken({ ends[k][1], ends[k][2] }, arc.Rough, ends[k][3])
		end
		return (1 - t / arc.Life) ^ 1.2
	end)
end

local function bigBolt(row: any, c: Charge, root: BasePart)
	local B = row.Bolt
	local q = kit.host.level()
	local head = root.Position + UP * (2.2 * bulk(root))
	local side = attackLine(root, c.info.attacker, c.info.blow):Cross(UP)
	local slant = side * (row.Slant[1] * (if math.random() < 0.5 then 1 else -1)) + side:Cross(UP) * -row.Slant[2]
	local top = head + UP * row.Sky + slant
	local main = kit.broken({ top, head }, B.Rough, B.Splits[q])
	local made = { line(row, main, B.Width[1], B.Width[2]) }
	local swell = {}
	for k = 1, #main do swell[k] = lerp(B.Uneven, 1, math.random()) end
	made[1].swell = swell -- no two pieces equally thick: an even band reads as a tube
	for i = 1, B.Forks[q] do
		-- branches leave the bolt outward and down, shorter toward the ground, and end in a point
		local k = math.clamp(math.floor(#main * (0.4 + 0.55 * (i - math.random() * 0.6) / B.Forks[q])), 2, #main - 1)
		local out = side * (if i % 2 == 0 then 1 else -1) * (0.6 + 0.4 * math.random()) - UP * (0.6 + 0.4 * math.random()) - side:Cross(UP) * (0.7 * math.random()) -- and never back onto the attacker
		table.insert(made, line(row, kit.broken({ main[k], main[k] + out.Unit * between(B.ForkLong) }, B.Rough, 2), B.ForkWidth, 0, true))
	end
	lines(row, B.Life, made, function(k: number, l: Line, t: number): number
		if k > 1 then return 1 - t / B.ForkLife end
		-- the channel cools into a string of beads
		l.beads = smooth(B.Bead, B.Bead + 0.14, t)
		return (1 - t / B.Life) ^ 1.4
	end)
	-- down over the body into the ground, beside the face; the first on the side the camera sees
	local camera = workspace.CurrentCamera
	if camera and side:Dot(camera.CFrame.Position - root.Position) < 0 then side = -side end
	local downs = {}
	for i = 1, row.Down[q] do
		local way = if i % 2 == 0 then -1 else 1
		local middle = root.Position + side * (way * (1.5 + 0.5 * math.random())) + UP * (math.random() * 0.8)
		local foot = c.foot + side * (way * (0.5 + math.random())) + UP * 0.05
		table.insert(downs, line(row, kit.broken({ head, middle, foot }, B.Rough, 1), if i == 1 then 0.8 else 0.5, 0.35, i > 1))
	end
	lines(row, B.Life * 0.8, downs)
end

-- Light runs through the cracks of the ground, away from where the bolt went in.
local function roots(row: any, foot: Vector3, normal: Vector3)
	local R = row.Roots
	local made: { { links: { any }, points: { Vector3 } } } = {}
	local count = R.Count[kit.host.level()]
	for i = 1, count do
		local a = 2 * math.pi * (i + math.random() * 0.5) / count
		local points, at = { foot + normal * 0.08 }, foot
		local long = R.Long * (0.6 + 0.5 * math.random())
		for _ = 1, 4 do
			a += (math.random() - 0.5) * 1.3
			at += Vector3.new(math.cos(a), 0, math.sin(a)) * (long / 4)
			at = onSlope(foot, normal, at.X, at.Z)
			table.insert(points, at + normal * 0.08)
		end
		local links = {}
		for k = 1, 4 do links[k] = kit.takeLink(kit.image("StormStrikeBolt"), row.Core:Lerp(row.Glow, 0.35), 1, 0.1, 1) end
		table.insert(made, { links = links, points = points })
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= R.Life then return false end
			local left = (1 - t / R.Life) ^ 1.8
			for _, r in made do
				for k, link in r.links do
					local a, b = r.points[k], r.points[k + 1]
					local x = (b - a).Unit
					local frame = CFrame.fromMatrix(a, x, normal:Cross(x))
					link.a0.WorldCFrame, link.a1.WorldCFrame = frame, frame + (b - a)
					link.beam.FaceCamera = false
					link.beam.Width0, link.beam.Width1 = lerp(R.Width[1], R.Width[2], (k - 1) / 4), lerp(R.Width[1], R.Width[2], k / 4)
					link.beam.Transparency = NumberSequence.new(1 - left :: number)
					link.beam.Enabled = t * 1.5 >= 0.05 * (k - 1)
				end
			end
			return true
		end,
		done = function()
			for _, r in made do kit.giveAll(r.links) end
		end,
	})
end

local function strike(row: any, c: Charge, now: number)
	c.struck, c.struckAt = true, now
	local root = kit.rootOf(c.target)
	if not root then return end
	local foot, normal = groundUnder(root.Position, if c.info.attacker then { c.target, c.info.attacker } else { c.target })
	c.foot = foot
	touch("Bolt", foot, { Size = row.BoltSize[if c.big then 2 else 1], Strength = row.Send[if c.big then 2 else 1] })
	kit.burst(row, { "Spark" }, root.Position + UP * (if c.big then -1.5 else 0.4), UP, Vector3.zero, if c.big then 1 else 0.4, 1)
	if not c.big then
		quickArc(row, c, root)
	else
		local at = root.Position + UP * 2
		kit.shine(row, function(): Vector3? return at end, c.bright)
		bigBolt(row, c, root)
		roots(row, foot, normal)
		local ring = row.Ring[kit.host.level()]
		for i = 1, ring do
			local a = 2 * math.pi * i / ring
			local out = Vector3.new(math.cos(a), 0.08, math.sin(a)).Unit
			kit.burst(row, { "Dust" }, foot + UP * 0.35 + out * 0.6, out, Vector3.zero, 1, 1)
		end
	end
	for _, s in c.stones do
		local out = unit((s.at - foot) * FLAT, Vector3.xAxis)
		local k = if c.big then 1 else 0.16
		s.v = out * (row.Kick * (0.7 + 0.6 * math.random()) * k) + UP * (6 * math.random() * k)
	end
end

local function leaders(row: any, c: Charge, root: BasePart)
	local count = row.Leaders[kit.host.level()]
	if count == 0 then return end
	local made = {}
	for i = 1, count do
		local a = i * 2 * math.pi / count + math.random() * 0.4
		local out = Vector3.new(math.cos(a), 0, math.sin(a)) * (1 + 1.6 * math.random())
		local from = c.foot + out + UP * 0.05
		made[i] = line(row, kit.broken({ from, c.foot + out * 0.6 + UP * between(row.LeaderHigh) }, row.Arc.Rough, 2), row.LeaderWidth, 0.03, true)
	end
	lines(row, c.delay, made, function(k: number, l: Line, t: number): number
		-- each feels its way up, one link after another
		local shown = t / c.delay * 1.4 - 0.06 * k
		l.hidden = function(i: number): boolean return i / #l.core > shown end
		return row.LeaderAlpha
	end)
end

local function charge(row: any, c: Charge)
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			local t = now - c.t0
			if not c.struck and t >= c.delay then strike(row, c, now) end
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			for i, s in c.stones do
				if not c.struck then
					local u = 1 - (1 - math.min(t / c.delay, 1)) ^ 2.4
					local goal = s.home.Y + row.Lift[if c.big then 2 else 1] * s.up * s.near * u
					s.at += UP * ((goal - s.at.Y) * math.min(1, dt * 30))
					s.high += dt * 0.5
				else
					s.v -= UP * (row.Fall * dt)
					s.at += s.v * dt
					s.high += dt * math.min(3, s.v.Magnitude * 0.5)
					if s.at.Y <= s.home.Y then
						s.at = Vector3.new(s.at.X, s.home.Y, s.at.Z)
						s.v = if s.v.Y < -5 then s.v * Vector3.new(0.45, -0.25, 0.45) else Vector3.zero
					end
				end
				parts[i] = s.part
				frames[i] = CFrame.new(s.at) * s.turn * CFrame.Angles(s.spin.X * s.high, s.spin.Y * s.high, s.spin.Z * s.high)
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			if not c.struck and c.big and now >= c.mote then
				c.mote = now + 0.02
				kit.burst(row, { "Mote" }, c.foot + Vector3.new((math.random() - 0.5) * 5.5, 0.1, (math.random() - 0.5) * 5.5), UP, Vector3.zero, 1, 1)
			end
			if not c.struck then return true end
			local after = now - c.struckAt - row.Rest
			if after > 0 then
				for _, s in c.stones do s.part.Transparency = math.min(1, after / 0.25) end
			end
			return after < 0.25
		end,
		done = function()
			for _, s in c.stones do stonePool:give(s.part) end
			table.clear(c.stones)
			if charges[c.target] == c then charges[c.target] = nil end
			kit.release(row)
		end,
	})
end

local storm = {
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local big = isBig(row, info)
		local foot, normal = groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local delay = row.Delay[if big then 2 else 1]
		local c = charges[info.target]
		if c and not c.struck then
			-- a second blow before the first bolt fell: one bolt for both
			c.big = c.big or big
			c.info = info
			c.bright = c.bright or info.bright
			c.delay = math.max(c.delay, now - c.t0 + (if big then delay * 0.6 else 0))
			return
		end
		if c and (c.foot - foot).Magnitude < 2.5 then
			for _, s in c.stones do s.part.Transparency, s.v = 0, Vector3.zero end
			c.t0, c.delay, c.big, c.struck, c.bright, c.foot, c.info = now, delay, big, false, info.bright, foot, info
		else
			if not kit.claim(row) then return end
			if not stonePool then stonePool = kit.pool(newStone, 30) end
			local stones: { Stone } = {}
			for i = 1, row.Stones[kit.host.level()] do
				local a, d = math.random() * 2 * math.pi, lerp(row.Around[1], row.Around[2], math.random() ^ 0.6)
				local size = lerp(row.Stone[1], row.Stone[2], math.random() ^ 1.8)
				local home = onSlope(foot, normal, foot.X + math.cos(a) * d, foot.Z + math.sin(a) * d) + UP * (size * 0.3)
				local part = stonePool:take() :: Part
				-- flat, broken shards, no two alike: wedges and corners, never cubes
				part.Shape = if math.random() < 0.6 then Enum.PartType.CornerWedge else Enum.PartType.Wedge
				part.Size = Vector3.new(size, size * lerp(0.3, 0.55, math.random()), size * lerp(0.6, 1.3, math.random()))
				part.Color = row.StoneColor
				part.Material = row.Material
				part.Transparency = 0
				part.CFrame = CFrame.new(home)
				part.Parent = kit.host.folder()
				stones[i] = { part = part, home = home, near = 1.15 - 0.18 * d, up = 0.35 + 0.65 * math.random(), turn = CFrame.Angles(math.random() * 6, math.random() * 6, 0), spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 6, high = 0, v = Vector3.zero, at = home }
			end
			c = { target = info.target, t0 = now, delay = delay, big = big, struck = false, bright = info.bright, stones = stones, foot = foot, struckAt = now, info = info, mote = now }
			charges[info.target] = c
			charge(row, c)
		end
		touch("Charge", foot, { Size = row.ChargeSize, Strength = row.Send[if big then 2 else 1], Seconds = delay })
		if big then leaders(row, c, root) end
	end,
}

---------------------------------------------------------------------------
-- Sea: a weight. One sheet of water hangs on the path the blade has travelled, always late; when the blade stops it cannot.
---------------------------------------------------------------------------
type Water = {
	body: Model, skin: any, template: MeshPart, lip: { any }, veins: { { any } },
	p: { Vector3 }, v: { Vector3 }, path: { Vector3 }, back: number, length: number, fresh: boolean,
	swings: number, last: number, seen: number, phase: string, since: number,
	turn: number, own: boolean, from: Vector3, way: Vector3, foot: Vector3, normal: Vector3, size: number, crowns: number, cards: number, landed: number?, landedAt: { [number]: boolean }, sent: boolean,
	tip: Attachment?, swing: any,
}
local waters: { [Model]: Water } = setmetatable({}, { __mode = "k" }) :: any

local function sheetBones(part: Instance): { Bone }
	local found: { Bone } = {}
	for _, child in part:GetDescendants() do
		if child:IsA("Bone") then
			local i, j = string.match(child.Name, "^S(%d+)_(%d+)$")
			if i and j then found[(tonumber(i) :: number - 1) * ACROSS + (tonumber(j) :: number)] = child end
		end
	end
	return found
end

local function sheetTemplate(row: any): MeshPart?
	local found = kit.assets():FindFirstChild(row.Mesh)
	return if found and found:IsA("MeshPart") then found else nil
end

-- A point on the blade's past path, `back` studs behind its end.
local function onPath(w: Water, back: number): Vector3
	local path = w.path
	local at = path[#path]
	for k = #path - 1, 1, -1 do
		local step = (path[k] - at).Magnitude
		if step >= back then return at:Lerp(path[k], back / math.max(step, 1e-4)) end
		back -= step
		at = path[k]
	end
	return at
end

local function extend(w: Water, at: Vector3)
	local last = w.path[#w.path]
	if last then
		local step = (at - last).Magnitude
		if step < 0.12 then return end
		w.back += step
		w.length += step
	end
	table.insert(w.path, at)
	if #w.path > 90 then w.length -= (w.path[2] - (table.remove(w.path, 1) :: Vector3)).Magnitude end
end

-- The next cut starts somewhere else: the water swings over there around the fighter, past the front, not straight through anyone.
local function swingOver(w: Water, root: BasePart, to: Vector3)
	local from = w.path[#w.path]
	if not from or (to - from).Magnitude < 2 then return end
	local a, b = root.CFrame:PointToObjectSpace(from), root.CFrame:PointToObjectSpace(to)
	-- angle from straight ahead: 0 is the front, so going from one to the other passes it
	local a0, b0 = math.atan2(a.X, -a.Z), math.atan2(b.X, -b.Z)
	local ra, rb = Vector3.new(a.X, 0, a.Z).Magnitude, Vector3.new(b.X, 0, b.Z).Magnitude
	local bow = 2.6 * (1 - math.clamp(math.abs(b0 - a0) / math.pi, 0, 1))
	for k = 1, 9 do
		local u = k / 10
		-- bowed outward, more so for a short way over: water that turns back on the spot would fold up into a lump
		local angle, r = lerp(a0, b0, u), lerp(ra, rb, u) + math.sin(math.pi * u) * bow
		extend(w, root.CFrame * Vector3.new(math.sin(angle) * r, lerp(a.Y, b.Y, u), -math.cos(angle) * r))
	end
end

local function profileAt(row: any, s: number): (number, number)
	local P = row.Profile
	local u = math.clamp(s, 0, 1) * (#P - 1)
	local k = math.min(math.floor(u), #P - 2)
	local a, b = P[k + 1], P[k + 2]
	return lerp(a[1], b[1], u - k), lerp(a[2], b[2], u - k)
end

local function letFall(w: Water, now: number)
	w.phase, w.since = "free", now
	if waters[w.body] == w then waters[w.body] = nil end
	w.foot, w.normal = groundUnder(w.p[math.ceil(#w.p / 2)] + UP * 2, { w.body })
end

local function leash(row: any, w: Water, now: number, h: number)
	local root = kit.rootOf(w.body)
	local tip = w.tip
	-- only the cut itself leads it: between two cuts it hangs where the last one ended, and the next pulls it over
	if root and tip and not w.swing.done and tip:IsDescendantOf(workspace) then
		-- outside the swing, so that the fighters stay in sight
		local at = tip.WorldPosition
		local out = unit((at - root.Position) * FLAT, root.CFrame.LookVector)
		at += out * row.Outside
		local floor = root.Position.Y - 3
		at = Vector3.new(at.X, math.clamp(at.Y, floor + row.Low, floor + row.High), at.Z)
		if w.fresh then
			w.fresh = false
			swingOver(w, root, at)
		end
		extend(w, at)
	end
	-- heavy: it hangs on a moment longer before it follows a new cut, and no longer follows once the wave is coming
	if w.phase == "leash" and (w.swings == 1 or now - w.last > row.Late) then
		w.back = math.max(0, w.back - (row.Chase[1] + row.Chase[2] * w.back) * h)
	end
	if #w.path == 0 then return end
	local full = math.clamp((w.swings - 1) / 2, 0, 1)
	local long, wide = lerp(row.Long[1], row.Long[2], full), lerp(row.Wide[1], row.Wide[2], full) / 2
	-- there is only as much water as there is path yet
	local grown = math.clamp((w.length - w.back) / long, 0.05, 1)
	long *= grown
	wide *= 0.3 + 0.7 * grown
	local centres: { Vector3 } = {}
	for i = 1, ALONG do centres[i] = onPath(w, w.back + (1 - (i - 1) / (ALONG - 1)) * long) end
	local middle = if root then root.Position else centres[1]
	local idle = if w.swing.done then smooth(0.1, 0.45, now - w.last) else 0
	for i = 1, ALONG do
		local s = (i - 1) / (ALONG - 1)
		local along = unit(centres[math.min(i + 1, ALONG)] - centres[math.max(i - 1, 1)], UP)
		local out = unit((centres[i] - middle) * FLAT, Vector3.xAxis)
		local across = along:Cross(out)
		if across.Y > 0 then across = -across end -- the torn edge hangs down
		across = unit(across, -UP)
		-- hanging still it is still water: a slow swell runs through it and its tail sinks
		local wave = out * (math.sin(s * 8 - now * 10) * row.Ripple) + UP * (math.sin(s * 5 - now * 6) * row.Ripple * 0.7)
			+ (UP * math.sin(s * 5.5 - now * 7.5) + out * math.cos(s * 5.5 - now * 7.5)) * (row.Swell * idle) - UP * (row.Sag * idle * (1 - s) ^ 1.5)
		for j = 1, ACROSS do
			local k = (i - 1) * ACROSS + j
			local side = (j - 1) / (ACROSS - 1) * 2 - 1
			local goal = centres[i] + across * (side * wide) + wave - out * (0.22 * side * side)
			local v = w.v[k] + ((goal - w.p[k]) * row.Spring - w.v[k] * row.Damp) * h
			if v.Magnitude > 60 then v = v.Unit * 60 end
			w.v[k] = v
			w.p[k] += v * h
		end
	end
end

local function roll(row: any, w: Water, now: number, h: number)
	local t = now - w.since
	local run = row.Start + row.Speed * t - 1.4 * math.exp(-6 * t)
	local rise, curl = smooth(0, 0.26, t), smooth(0.16, 0.44, t)
	local side = w.way:Cross(UP) * w.turn
	local pull = lerp(90, 300, smooth(0, 0.16, t)) -- gathers first, then snaps up
	for i = 1, ALONG do
		local s = (i - 1) / (ALONG - 1)
		local ahead, high = profileAt(row, s)
		if s > 0.6 then -- the lip stands up first and curls over later
			ahead -= (s - 0.6) * (1 - curl) * 3
			high += (s - 0.6) * (1 - curl) * 4
		end
		for j = 1, ACROSS do
			local k = (i - 1) * ACROSS + j
			local a = (j - 1) / (ACROSS - 1) * 2 - 1
			local edge = 1 - 0.42 * a * a
			local spot = w.from + w.way * (run + (ahead * (0.75 + 0.25 * edge) - 1.4 * a * a) * w.size) + side * (a * row.Half * w.size * (0.6 + 0.4 * rise))
			local goal = onSlope(w.foot, w.normal, spot.X, spot.Z) + UP * (0.2 + high * row.Tall * edge * w.size * (0.35 + 0.65 * rise))
			w.v[k] += ((goal - w.p[k]) * pull - (w.v[k] - w.way * row.Speed) * 26) * h
			w.p[k] += w.v[k] * h
		end
	end
	if t >= row.Free then
		for i = 1, ALONG do
			local s = (i - 1) / (ALONG - 1)
			for j = 1, ACROSS do
				local k = (i - 1) * ACROSS + j
				local a = (j - 1) / (ACROSS - 1) * 2 - 1
				w.v[k] = w.way * (6.5 + 7 * s) + side * (a * 1.6) + UP * (w.v[k].Y * 0.4 - 6 * smooth(0.7, 1, s))
			end
		end
		w.phase, w.since = "free", now
	end
end

-- Loose water: it falls, runs on along the ground, lies there and sinks in.
local function pour(row: any, w: Water, now: number, h: number): number
	local rolled = w.way.Magnitude > 0.5
	for k = 1, #w.p do
		local floor = onSlope(w.foot, w.normal, w.p[k].X, w.p[k].Z).Y + 0.1
		local v = w.v[k] - UP * (row.Gravity * h)
		local p = w.p[k] + v * h
		if p.Y <= floor then
			p = Vector3.new(p.X, floor, p.Z)
			v = Vector3.new(v.X, 0, v.Z) * math.max(0, 1 - row.Rub * h)
			if not w.landedAt[k] then
				w.landedAt[k] = true
				w.landed = w.landed or now
				-- crowns where it comes down first, foam that runs on
				if w.crowns > 0 and k % 3 == 0 then
					w.crowns -= 1
					kit.burst(row, { "Crown", "Mist" }, p + UP * 0.1, unit(UP + v * 0.05, UP), Vector3.zero, if rolled then 1 else 0.6, 1)
				end
				if rolled and w.cards > 0 and now - w.landed > 0.1 then
					-- one torn line of unequal patches comes out from under the front of the wave
					local front = w.p[(ALONG - 1) * ACROSS + 3]
					local side = w.way:Cross(UP)
					for i = 1, w.cards do
						local patch = row.Patches[i]
						local spot = front + (w.way * (patch.Ahead - row.CardBack) + side * patch.Side) * w.size
						kit.groundCard(row, onSlope(w.foot, w.normal, spot.X, spot.Z), w.way + side * patch.Turn, row.Foam, patch)
					end
					w.cards = 0
				end
			end
		end
		w.v[k], w.p[k] = v, p
	end
	local landed = w.landed
	return if landed then smooth(row.Lie, row.Lie + row.Sink, now - landed) else 0
end

local function drawWater(row: any, w: Water, sunk: number, now: number)
	local p = w.p
	local n = #p
	w.skin.part.CFrame = CFrame.new(p[math.ceil(n / 2)]) -- the engine culls a mesh by its part's box
	for i = 1, ALONG do
		for j = 1, ACROSS do
			local k = (i - 1) * ACROSS + j
			local x = p[k + (if i < ALONG then ACROSS else 0)] - p[k - (if i > 1 then ACROSS else 0)]
			local z = p[k + (if j < ACROSS then 1 else 0)] - p[k - (if j > 1 then 1 else 0)]
			x = unit(x, Vector3.xAxis)
			local y = z:Cross(x)
			y = if y.Magnitude > 1e-3 then y.Unit else unit(UP - x * x.Y, Vector3.zAxis)
			-- lying on the ground it goes down into it
			local bone = w.skin.bones[k]
			-- Studio's importer leaves out bones that hold no part of the mesh (two corners of the pointed tail)
			if bone then bone.WorldCFrame = CFrame.fromMatrix(p[k] - UP * (0.6 * sunk), x, y) * w.skin.turn[k] end
		end
	end
	-- the first drops are not a sheet yet: it shows once there is enough of it to be drawn out
	w.seen = math.max(w.seen, if w.phase == "leash" then smooth(3, 6.5, w.length - w.back) else smooth(0, 0.12, now - w.since))
	local born = w.seen
	local clear = if w.phase == "leash" then row.Clear else row.WaveClear
	if w.own then clear = math.max(clear, row.OwnClear) end
	local shown = born * (1 - sunk)
	w.skin.part.Transparency = 1 - (1 - clear) * shown
	-- the pale rim: along the sheet's upper edge; as a wave it runs out before the tip, where the torn foam takes over
	local L = row.Lip
	if #w.lip > 0 then
		local night = kit.isNight()
		local alpha = if night then L.Alpha.Night else L.Alpha.Day
		-- a line along the sheet, between its middle and a side; the sheet narrows toward its ends (sea_sheet.py, outline)
		local function along(side: number, out: number): { Vector3 }
			local made = {}
			for i = 1, ALONG do
				local full = math.max(0, math.sin(math.pi * math.clamp((i - 1) / (ALONG - 1) * 0.8 + 0.02, 0, 1))) ^ 0.62
				table.insert(made, p[(i - 1) * ACROSS + 3]:Lerp(p[(i - 1) * ACROSS + side], full * out))
			end
			return made
		end
		local leashed = w.phase == "leash"
		local dry = if w.landed and not leashed then 1 - smooth(0.1, 0.5, now - w.landed) else 1 -- the lines go before the water has sunk in
		if leashed or night then
			local edge = along(1, 0.95)
			kit.lay(w.lip, edge, true, function(s: number): number return lerp(L.Width[1], L.Width[2], s) * math.sin(math.pi * (0.08 + 0.88 * s)) end, function(s: number): number
				if leashed then return 1 - (1 - alpha) * shown * s end
				-- on the wave it is broken and half as strong: the torn crest is the brightest part
				local torn = smooth(0.35, 0.75, 0.5 + 0.5 * math.sin(s * L.Breaks * 6.28 - now * L.Veins.Slide))
				return 1 - (1 - alpha) * L.Wave * shown * dry * torn * math.sin(math.pi * math.clamp(s * 1.15, 0, 1))
			end)
		else
			for _, link in w.lip do link.beam.Enabled = false end
		end
		for k, links in w.veins do
			local V = L.Veins
			-- as a wave the lower one moves out to the far edge, which the crest does not reach
			kit.lay(links, along(V.Side[k], if leashed or k == 1 then V.Out[k] else 0.95), true, function(s: number): number return V.Width[k] * math.sin(math.pi * (0.06 + 0.88 * s)) end, function(s: number): number
				-- broken and slowly sliding, as light on water is; a whole line would read as a wire
				local glint = math.clamp(0.35 + 0.75 * math.sin(s * V.Breaks[k] * 6.28 + k * 2 - now * V.Slide), 0, 1)
				return 1 - (1 - V.Alpha) * shown * dry * glint * math.sin(math.pi * math.clamp((s - (1 - V.Long[k]) / 2) / V.Long[k], 0, 1))
			end)
		end
	end
end

local function flow(row: any, w: Water)
	local spray = 0
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local left = math.min(dt, 1 / 15)
			local sunk = 0
			if w.phase == "leash" and (now - w.last > row.Drop or not w.body:IsDescendantOf(workspace)) then letFall(w, now) end
			-- stiff springs: small even steps, or a slow frame throws the water about
			while left > 1e-5 do
				local h = math.min(left, 1 / 120)
				left -= h
				if w.phase == "leash" then leash(row, w, now, h) elseif w.phase == "wave" then
					if now >= w.since then roll(row, w, now, h) else leash(row, w, now, h) end
				else sunk = pour(row, w, now, h) end
			end
			if w.phase == "free" and w.way.Magnitude > 0.5 and not w.sent then
				w.sent = true
				local S = row.Send
				touch("Water", onSlope(w.foot, w.normal, w.foot.X, w.foot.Z), { Size = S.Half * w.size, Strength = S.Strength, Direction = w.way, Length = S.Length * w.size, Seconds = S.Seconds })
			end
			-- drops torn off while it is whipped round
			spray += dt
			if spray > 0.035 and w.phase ~= "free" then
				spray = 0
				local k = math.random(#w.p)
				if w.v[k].Magnitude > 12 then kit.burst(row, { "Spray" }, w.p[k], w.v[k].Unit, Vector3.zero, 1, 1) end
				if w.phase == "wave" and now >= w.since then
					-- the crest tears off into foam while it runs
					for n = 1, row.Torn[kit.host.level()] do
						kit.burst(row, if n == 1 then { "Foam", "Mist" } else { "Foam" }, w.p[(ALONG - math.random(1, 3)) * ACROSS + math.random(ACROSS)] + UP * 0.1, unit(w.way + UP * (0.3 + 0.7 * math.random()), UP), Vector3.zero, 1, 1)
					end
				end
			end
			drawWater(row, w, sunk, now)
			return sunk < 1 and now - w.since < 6 or w.phase == "leash"
		end,
		done = function()
			kit.giveSkin(w.template, w.skin)
			kit.giveAll(w.lip)
			for _, links in w.veins do kit.giveAll(links) end
			if waters[w.body] == w then waters[w.body] = nil end
			kit.release(row)
		end,
	})
end

local sea = {
	start = function(s: any)
		local row = s.row
		local now = os.clock()
		local w = waters[s.body]
		if w then
			w.swings += 1
			w.swing = s
			w.fresh = true
			w.last = now
			return
		end
		local template = sheetTemplate(row)
		if not template or not kit.claim(row) then return end
		local skin = kit.takeSkin(template, if kit.isNight() then row.Water:Lerp(Color3.new(), 0.25) else row.Water, Enum.Material.SmoothPlastic, 0.12, sheetBones)
		-- a see-through part shows only the painted streaks of a plain texture: the sheet in the place carries them as an overlay on its own colour
		if not skin.part:FindFirstChildOfClass("SurfaceAppearance") then skin.part.TextureID = kit.image("SeaStrikeSkin") or "" end
		skin.part.Transparency = 1
		local lip, veins = {}, {}
		if kit.host.level() >= row.Lip.From then
			local pale = row.Lip.Color:Lerp(Color3.new(), 1 - (if kit.isNight() then row.Lip.Dim.Night else row.Lip.Dim.Day))
			for k = 1, ALONG - 1 do lip[k] = kit.takeLink(kit.image("StrikeGlow"), pale, 0.1, 0.1, 3) end
			if kit.isNight() then
				-- by night the streaks of the water carry a little light too: the edge alone does not show its body
				for k in row.Lip.Veins.Side do
					veins[k] = {}
					for i = 1, ALONG - 1 do veins[k][i] = kit.takeLink(nil, row.Lip.Veins.Color, 0.3, row.Lip.Over, 4) end
				end
			end
			for _, link in lip do link.beam.Texture = "" end -- a plain soft line; its width does the drawing
		end
		local at = s.points[1] or s.body:GetPivot().Position
		local tip = s.body:FindFirstChild("TrailTip", true)
		local made: Water = {
			body = s.body, skin = skin, template = template, lip = lip, veins = veins, p = table.create(ALONG * ACROSS, at), v = table.create(ALONG * ACROSS, Vector3.zero), path = {}, back = 0, length = 0, fresh = false,
			swings = 1, last = now, seen = 0, phase = "leash", since = now, turn = 1, own = kit.isMe(s.body), from = at, way = Vector3.zero, foot = at, normal = UP, size = 1,
			crowns = row.Puffs.Crown.Count[kit.host.level()], cards = row.Cards[kit.host.level()], landed = nil, landedAt = {}, sent = false,
			tip = if tip and tip:IsA("Attachment") then tip else nil, swing = s,
		}
		waters[s.body] = made
		flow(row, made)
	end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		kit.burst(row, { "Crown" }, info.position, unit(info.blow + UP * 0.6, UP), Vector3.zero, 0.5, 1)
		local w = info.attacker and waters[info.attacker]
		if not w or w.phase ~= "leash" then return end
		if kit.isMe(info.target) then w.own = true end
		if not isBig(row, info) then return end
		-- the blade stops, the water does not
		local mine = kit.rootOf(info.attacker) or root
		w.phase, w.since = "wave", os.clock() + row.Gather
		waters[w.body] = nil
		w.way = attackLine(root, info.attacker, info.blow)
		w.foot, w.normal = groundUnder(root.Position, { info.target, w.body })
		-- it breaks loose where it hangs, beside the victim, not back at the striker's feet
		local reach = math.max(0, ((root.Position - mine.Position) * FLAT).Magnitude - row.Short)
		w.from = Vector3.new(mine.Position.X, w.foot.Y, mine.Position.Z) + w.way * reach
		-- the sheet hangs on edge: it opens out to the side its lower edge already leans to
		local lean = Vector3.zero
		for k = 1, #w.p, ACROSS do lean += w.p[k + ACROSS - 1] - w.p[k] end
		w.turn = if lean:Dot(w.way:Cross(UP)) < 0 then -1 else 1
		w.size = lerp(row.Wave[1], row.Wave[2], math.clamp((w.swings - 1) / 2, 0, 1)) * bulk(root)
	end,
}

---------------------------------------------------------------------------
-- Holy: a drawing. Nothing moves. Each hit presses straight lines of light into the air; the last completes the sign, and light comes down.
---------------------------------------------------------------------------
type Stroke = { shade: any, lit: any, print: any, at: number, star: boolean, out: number? }
type Sign = { target: Model, centre: Vector3, face: Vector3, side: Vector3, foot: Vector3, fall: Vector3, strokes: { [number]: Stroke }, last: number, whole: number?, shafts: { any }, gone: boolean, scale: number, moted: number }
local signs: { [Model]: Sign } = setmetatable({}, { __mode = "k" }) :: any

-- Places one flat picture from `tail` to `head` (its width lies along `across`).
local function press(link: any, tail: Vector3, head: Vector3, across: Vector3, width: number)
	local x = (head - tail).Unit
	local frame = CFrame.fromMatrix(tail, x, (across - x * across:Dot(x)).Unit)
	link.a0.WorldCFrame, link.a1.WorldCFrame = frame, frame + (head - tail)
	link.beam.FaceCamera = false
	link.beam.Width0, link.beam.Width1 = width, width
end

local function stroke(row: any, sign: Sign, index: number, at: number)
	if sign.strokes[index] then return end
	local star = index == #row.Wedges + 1
	local night = kit.isNight()
	local texture = kit.image(if star then "HolyStrikeStar" else "HolyStrikeWedge")
	local s: Stroke = {
		shade = kit.takeLink(texture, row.Shade, 0, 0, 1),
		lit = kit.takeLink(texture, row.Line, if night then row.Glow.Night else row.Glow.Day, 0.1, 1),
		print = kit.takeLink(texture, row.Line, 0.8, 0.05, 1),
		at = at, star = star, out = nil,
	}
	local w = if star then { 0, row.StarWide / 2, 0, -row.StarWide / 2 } else row.Wedges[index]
	local size, print = row.Size * sign.scale, row.Print * sign.scale
	local function air(x: number, y: number): Vector3 return sign.centre + sign.side * (x * size) + UP * (y * size) end
	local function floor(x: number, y: number): Vector3 return sign.foot + sign.side * (x * print) - sign.face * (y * print) end
	local wide = (if star then row.StarWide else row.WedgeWide)
	local lineAir = (air(w[1], w[2]) - air(w[3], w[4])).Unit
	press(s.lit, air(w[3], w[4]), air(w[1], w[2]), lineAir:Cross(sign.face), wide * size)
	press(s.shade, air(w[3] * 1.06, w[4] * 1.06), air(w[1] * 1.02, w[2] * 1.02), lineAir:Cross(sign.face), wide * size * 1.12)
	local lineFloor = (floor(w[1], w[2]) - floor(w[3], w[4])).Unit
	press(s.print, floor(w[3], w[4]), floor(w[1], w[2]), lineFloor:Cross(UP), wide * print)
	sign.strokes[index] = s
end

-- Transparency of a line that is drawn from its head: a0 is the tail.
local function drawn(alpha: number, u: number): NumberSequence
	alpha = math.clamp(alpha, 0, 1)
	if u >= 1 then return NumberSequence.new(alpha) end
	if u <= 0.02 then return NumberSequence.new(1) end
	local edge = math.clamp(1 - u, 0.01, 0.97)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(edge, 1), NumberSequenceKeypoint.new(edge + 0.02, alpha), NumberSequenceKeypoint.new(1, alpha) })
end

local function lightFalls(row: any, sign: Sign)
	local camera = workspace.CurrentCamera
	if not camera then return end
	-- the light finds the victim, who may have been driven a step or two away from the sign
	local root = kit.rootOf(sign.target)
	if root and (root.Position - sign.foot).Magnitude <= row.Moved * sign.scale then sign.fall = groundUnder(root.Position, { sign.target }) + UP * 0.12 end
	local look = unit((sign.fall - camera.CFrame.Position) * FLAT, Vector3.zAxis)
	local side = look:Cross(UP)
	for i = 1, row.Count[kit.host.level()] do
		local spec = row.Shafts[i]
		local link = kit.takeLink(kit.image("HolyStrikeShaft"), row.Shaft, if kit.isNight() then 1 else row.Added, 0, 1)
		local base = sign.fall + side * (spec.Side * sign.scale) + look * 0.9
		link.a0.WorldPosition, link.a1.WorldPosition = base, base + UP * row.High
		link.beam.Width0, link.beam.Width1 = spec.Width * sign.scale, spec.Width * sign.scale
		table.insert(sign.shafts, { link = link, spec = spec })
	end
	kit.shine(row, function(): Vector3? return sign.fall + UP * 6.5 end, true)
	touch("Bless", sign.fall, { Size = row.Send.Size * sign.scale, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
end

local function stand(row: any, sign: Sign)
	kit.host.run({
		step = function(now: number): boolean
			local night = kit.isNight()
			local whole = sign.whole
			local light = if whole then now - (whole + row.Hold) else -1
			if light >= 0 and #sign.shafts == 0 then lightFalls(row, sign) end
			-- when each line goes out
			local leaving = if whole then whole + row.Hold + row.After elseif now - sign.last > row.Broken then sign.last + row.Broken else nil
			if leaving and now >= leaving and signs[sign.target] == sign then signs[sign.target] = nil end
			local alive = false
			local quiet = if whole and light < 0 then smooth(0.06, 0.3, now - whole) * row.Quiet else 0
			local pulse = if light >= 0 then math.exp(-light * 3) else 0
			for index, s in sign.strokes do
				local age = now - s.at
				if age < 0 then
					alive = true
					continue
				end
				local gone = 0
				if leaving then
					local place = table.find(row.Order, index) or #row.Order + 1
					local each, fade = row.Each, row.Fade
					if not whole then each, fade = row.Out / 8, row.Out / 2 end
					gone = smooth(0, fade, now - leaving - each * (place - 1))
				end
				local on = s.lit.beam
				local u = if s.star then (if age > 0.02 then 1 else 0) else age / row.Press
				if gone < 1 then alive = true end
				local white = math.clamp(1 - age / row.White, 0, 1) + pulse * 0.6
				local lit = if night then row.Lit.Night else row.Lit.Day
				on.Color = ColorSequence.new(row.Line:Lerp(row.Bright, math.min(1, if night then 0.25 + white else white * 0.45)) :: Color3)
				on.Brightness = 1 + (if night then 1.2 else 0.3) * white
				on.Transparency = drawn(1 - (1 - lit) * (1 - quiet) * (1 - gone), u)
				s.shade.beam.Transparency = drawn(1 - (1 - (if night then row.ShadeAlpha.Night else row.ShadeAlpha.Day)) * (1 - gone), u)
				s.print.beam.Transparency = drawn(1 - (1 - lerp(row.PrintAlpha, row.PrintLit, pulse)) * (1 - gone), u)
				on.Enabled, s.shade.beam.Enabled, s.print.beam.Enabled = gone < 1, gone < 1, gone < 1
			end
			-- five straight shafts, a fixed order, the middle one first
			if light >= 0 then
				local power = if night then row.Power.Night else row.Power.Day
				for i, shaft in sign.shafts do
					local t = light - 0.045 * (i - 1)
					local strength = shaft.spec.Strength * power * smooth(0, 0.06, t) * (1 - smooth(row.Stay - 0.06 * (i - 1), row.Stay + row.Leave - 0.1 * (i - 1), t))
					if strength > 0.004 then alive = true end
					local fallen = 1 - math.clamp(t / row.Fall, 0, 1)
					local keys: { NumberSequenceKeypoint } = {}
					for k = 0, 8 do
						local y = k / 8
						local there = if y >= fallen - 1e-6 then 1 else 0
						keys[k + 1] = NumberSequenceKeypoint.new(y, 1 - math.clamp(strength * there * (1 - 0.8 * y), 0, 1))
					end
					shaft.link.beam.Transparency = NumberSequence.new(keys)
					shaft.link.beam.Enabled = t >= 0
				end
				if light < row.After and now >= sign.moted then
					sign.moted = now + 0.12
					for _ = 1, 2 do kit.burst(row, { "Mote" }, sign.fall + sign.side * ((math.random() - 0.5) * 5) + sign.face * ((math.random() - 0.5) * 5) + UP * (math.random() * 4), UP, Vector3.zero, 1, 1) end
				end
			end
			return alive
		end,
		done = function()
			for _, s in sign.strokes do kit.giveAll({ s.shade, s.lit, s.print }) end
			for _, shaft in sign.shafts do kit.giveAll({ shaft.link }) end
			if signs[sign.target] == sign then signs[sign.target] = nil end
			kit.release(row)
		end,
	})
end

local holy = {
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local sign = signs[info.target]
		if sign and (sign.whole or (sign.foot - root.Position).Magnitude > row.Moved * sign.scale) then sign = nil :: any end
		if not sign then
			if not kit.claim(row) then return end
			local way = attackLine(root, info.attacker, info.blow)
			local turn = math.rad(row.Turn)
			local face = -way * math.cos(turn) + way:Cross(UP) * math.sin(turn)
			local scale = bulk(root)
			local foot = groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
			local made: Sign = {
				target = info.target, centre = root.Position + UP * (row.Up * scale) + way * row.Behind, face = face, side = UP:Cross(face).Unit, foot = foot + UP * 0.12, fall = foot + UP * 0.12,
				strokes = {}, last = now, whole = nil, shafts = {}, gone = false, scale = scale, moted = 0,
			}
			signs[info.target] = made
			stand(row, made)
			sign = made
		end
		if not sign then return end
		sign.last = now
		local n, late = #row.Wedges, 0
		local wanted = if isBig(row, info) then n else 2
		for index = 1, n do
			if wanted > 0 and not sign.strokes[index] then
				stroke(row, sign, index, now + late)
				late += row.Late
				wanted -= 1
			end
		end
		if isBig(row, info) then
			stroke(row, sign, n + 1, now + late)
			sign.whole = now + late
		end
	end,
}

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
-- True when everything a row needs is in the place; until then its school keeps the older look.
function StrikeCombos.ready(row: any): boolean
	for _, name in row.Needs or {} do
		if not kit.uploaded(name) then return false end
	end
	return not row.Mesh or sheetTemplate(row) ~= nil
end

function StrikeCombos.install(lent: any, elements: { [string]: any })
	kit = lent
	StrikeHeavy.install(lent)
	local helpers = { groundUnder = groundUnder, onSlope = onSlope, touch = touch, isBig = isBig }
	StrikeStorm.install(lent, helpers)
	StrikeFire.install(lent, helpers)
	elements.StormHeavy, elements.FireHeavy = StrikeStorm.element, StrikeFire.element
	elements.FireHunger, elements.StormDelay, elements.SeaWeight, elements.HolyDrawing = fire, storm, sea, holy
end

-- The meshes that must be drawn once before their first strike.
function StrikeCombos.warm(rows: any): { MeshPart }
	local sheet = sheetTemplate(rows.sea)
	return if sheet then { sheet } else {}
end

function StrikeCombos.stats(): { fires: number, charges: number, waters: number, signs: number }
	local function count(t: any): number
		local n = 0
		for _ in t do n += 1 end
		return n
	end
	return { fires = count(fires), charges = count(charges), waters = count(waters), signs = count(signs) }
end

function StrikeCombos.stop()
	StrikeStorm.stop()
	StrikeFire.stop()
	StrikeHeavy.stop()
	if stonePool then stonePool:destroy() end
	stonePool = nil
	for _, t in { fires, charges, waters, signs } :: { any } do table.clear(t) end
end

return StrikeCombos
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number and colour of the strike effects (sword wind, blood, cracks in walls and floors), read by StrikeFX.
-- Dependencies: StrikeComboData, ElysiumTheme (colours, through the world tone).
-- Public: the config table: Range, Assets, Colors, Trail, Ribbon, Crescent, Wind, Contact, Schools, Blood, Crack, Debris.

local Theme = require((script.Parent :: Instance):WaitForChild("ElysiumTheme")) :: any

local ComboRows = require((script.Parent :: Instance):WaitForChild("StrikeComboData")) :: any

local StrikeData = {
	-- nothing is drawn for a strike further than this from the camera
	Range = 140,

	-- Uploaded images (asset ids, uploaded Dec 17 2026; mesh textures: ink_stroke 104553597242422, thrust_wind 103412086044643; 0 = not uploaded yet: that layer falls back to the plain part look or is skipped).
	-- Painted by roblox/models/strikefx/strike_assets.py (out/ folder, file name in brackets).
	Assets = {
		InkTrail = 104553597242422, -- [ink_stroke.png] the ink stroke drawn along the blade by its own swing trail, head on the newest end (user Dec 17: ink_trail.png 85716468100753 ran backwards)
		Starburst = 131442840036595, -- [starburst_sheet.png] 2x2 flipbook, 8 straight spikes
		Core = 79169740348869, -- [starburst_0.png] the one hard core frame
		Spark = 107653231548236, -- [spark_leaf.png]
		Splatter = 138570541373044, -- [blood_sheet.png] 2x2 flipbook
		Dust = 102767354141270, -- [dust_puff.png]
		Cracks = { 87050333700622, 85847696455494, 95200348093274 }, -- [crack_1.png, crack_2.png, crack_3.png]
		-- colourable stroke: white masks of the ink stroke's dark body and light rim, each tinted by Colors (0 = the baked two-value stroke above)
		InkBody = 108771891169122, -- [ink_body.png]
		InkRim = 137577353729268, -- [ink_rim.png]
		-- School strikes, painted by roblox/models/strikefx/school_textures.py (out/schools). White masks, tinted by Theme.Strike.
		-- 0 = not uploaded yet: the element is drawn with the plain stand-in named in Schools.StandIn, or as a flat band.
		StrikeCut = 139551764940051, -- [strike_cut.png] bright at the blade's edge, gone at its root
		FireStrikeFlame = 87288140821084, -- [fire_strike_flame.png] 4x4 flipbook, one flame eroding
		StrikeGlow = 104738138342907, -- [strike_glow.png] soft round dot: embers, motes
		BloodStrikeSplash = 116334860657256, -- [blood_strike_splash.png] one strand of the stream a blood strike draws back
		StormStrikeBolt = 114324494242274, -- [storm_strike_bolt.png] hard core in a soft glow
		SeaStrikeWater = 135183444431691, -- [sea_strike_water.png] torn water strip
		SeaStrikeFoam = 134722898771108, -- [sea_strike_foam.png] foam lace on the ground
		SeaStrikeDrop = 95708489313014, -- [sea_strike_drop.png] torn drop of a splash
		HolyStrikeShaft = 103715762922881, -- [holy_strike_shaft.png] soft shaft of light
		-- The combo strikes, made by roblox/models/strikefx/combo_textures.py (out/combo). While one is 0 its school keeps the older look.
		FireStrikeLickA = 126315679568349, -- [fire_strike_lick_a.png] 8x8 flipbook of a simulated flame, in its own colours
		FireStrikeLickB = 104740542959638, -- [fire_strike_lick_b.png]
		FireStrikeGround = 123494481264191, -- [fire_strike_ground.png] the same for a flame that keeps burning
		SeaStrikeSkin = 71975877322129, -- [sea_strike_skin.png] streaks and foam on the sheet of water; its clear parts show the mesh's colour
		HolyStrikeWedge = 81938060510784, -- [holy_strike_wedge.png] one line of the Wholeness sign
		HolyStrikeStar = 76613369251454, -- [holy_strike_star.png] the star in its middle
		-- The heavy storm strike, made by roblox/models/strikefx/storm_textures.py (out/heavy). While one is 0 the storm keeps its combo look.
		StormBoltA = 0, -- [storm_bolt_a.png] the whole branching bolt
		StormBoltB = 0, -- [storm_bolt_b.png] a second shape of it
		StormBoltC = 0, -- [storm_bolt_c.png] what is left of it
		StormArcA = 0, -- [storm_arc_a.png] one arc with its side branches
		StormMark = 0, -- [storm_mark.png]
		StormCutCloud = 0, -- [storm_cut_cloud.png] torn cloud behind the blade, tiles along it
		StormCutVeins = 0, -- [storm_cut_veins.png] the lightning inside it
		StormScorch = 0, -- [storm_scorch.png] the figure lightning leaves in the ground
		StormChar = 0, -- [storm_char.png] burnt ground under it
		StormRing = 0, -- [storm_ring.png] shock ring
		StormBurst = 0, -- [storm_burst.png] 4x4 flipbook, a star of lightning
		StormSmoke = 0, -- [storm_smoke.png] 4x4 flipbook, one billow in light and shade
		-- The heavy fire strike, made by roblox/models/strikefx/fire_textures.py (out/heavy), all in their own colours. While one is 0 the fire keeps its combo look.
		FireTongue = 0, -- [fire_tongue.png] 8x8 flipbook, one lick that is torn off upward
		FireBurst = 0, -- [fire_burst.png] 8x8 flipbook, a blaze that opens and is eaten from inside
		FireBand = 0, -- [fire_band.png] flames dragged behind the blade, tiles along it
		FireRim = 0, -- [fire_rim.png] the burning edge on the ground
		FireChar = 0, -- [fire_char.png] burnt ground inside it
		FireRope = 0, -- [fire_rope.png] a flame that leaps, licks torn back on both sides, tiles along it
		FireVeins = 0, -- [fire_veins.png] embers in the ash
		BreathFrostCloud = 0, -- [breath_frost_cloud.png] 8x8 flipbook of curling fog, for a creature's cold breath (BreathData)
	},

	-- Colours of the strike look. Change them here for everyone, per weapon in Weapons, or per character with the
	-- attributes named in Attributes (a Color3 on the character model: a skill, a curse, a faction can set them).
	-- Order: character attribute, then the school of the strike (Schools), then FxColor (rim only), then the weapon's entry, then the defaults.
	Colors = {
		Body = Theme.Strike.Cut, -- the body of the stroke and crescent (plain white: owner, Dec 21)
		Rim = Theme.Strike.Cut, -- the light edge, and the starburst, core frame, sparks, thrust ring and speed lines
		Weapons = {
			-- example: Katana = { Body = Theme.Strike.Cut, Rim = Theme.Color.Gold },
		},
		Attributes = { Body = "StrikeBody", Rim = "StrikeRim" },
	},

	-- The weapon's own swing trail (made by the combat client on every swing) is restyled into the ink stroke,
	-- so the stroke is drawn exactly where each blade travels. Only when Assets.InkTrail is set.
	Trail = {
		LifeScale = 1.6, -- the stroke lingers this much longer than the combat client's trail
		KeepTint = 0, -- share of the combat client's colour mixed into the rim: none, a plain strike is white (the heavy's warning is its wind-up glint)
		LightEmission = 0, -- two-value ink: no glow
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.65, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		}),
		WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.45) }),
	},

	-- The slash ribbon (Dec 17, user: the crescent "doesnt follow the swords motion"): a band of Beams laid on the
	-- exact path the blade swept, from the blade's root to just past its tip, smoothed between frames (Catmull-Rom
	-- tangents as Bezier curves). Drawn live while the blade moves (the weapon's own trail is hidden then), then it
	-- stays where it was cut and dissolves tail first. Thrusts still use the thrust mesh below.
	-- Which part of the blade's way is the cut (StrikeFX.cutOf); measured on the real moves of 22 weapons (tools: strikeschools/test/moves).
	Cut = {
		Speed = 18, -- studs per second the tip must reach (the slowest real thrust, a dagger's air stab, peaks at 25, a heavy at 540)
		More = 0.3, -- and, where the animation is known, a further round this share of the move's fastest frame
		Slow = 0.25, -- share of its fastest speed under which the cut is over
		Turn = -0.2, -- it is also over once the tip travels this much against its fastest moment (cosine: -0.2 = 102 degrees)
		Behind = 190, -- its beginning may turn so many degrees when it goes round the same way: a heavy starts behind the shoulder
		Short = 2.5, -- studs; of a shorter one (a jab) all that is fast is drawn, whichever way it wavers
		Whirl = 0.9, Round = 150, -- except in a whirl, where the blade keeps circling level (cosine of its turning axis to straight up): so many degrees to each side of that moment
		Again = 0.3, -- a whirl that goes on at this share of its fastest speed draws its next round as a cut of its own
		Still = 0.02, Wait = 0.1, -- less than so many studs is a frame without movement, which counts as a stop only after so many seconds
		Freeze = 0.25, -- where the animation is known, it may stand still this long in the middle of a cut (the longest hit freeze is 0.1)
		Fine = 6, FineMost = 12, -- a fast blade jumps 90 degrees and more in one frame: its way in between is read from the animation (SwingWay) in so many steps per animation frame, at most so many per frame on screen
		Step = 25, Way = 2.5, Pivot = 0.9, -- where the animation is not known: an arc round the shoulder (so far over the root) in steps of at most so many degrees and studs
		Most = 240, -- points kept of one swing
	},

	Ribbon = {
		Enabled = true, -- false = the fitted crescent mesh and the weapon's own trail, as before
		Keys = 8, -- points along the swept path (Keys - 1 beams per layer)
		Segments = 6, -- Beam.Segments per beam (curve smoothness)
		Inner = 0, -- where the band starts along the blade (0 = trail base, 1 = tip): the whole blade cuts (critic Dec 17)
		Tilt = 0.32, -- how far the inner side of a level round is lifted, for each stud of blade (18 degrees), so that it has width from the side
		Outer = 1.04, -- where it ends: just past the tip, under half a stud (critic Dec 24)
		Taper = { 0.02, 0.75 }, -- band width share at the tail and at the head (the head is where the blade is); 0.75 keeps the opponent readable through a heavy (critic)
		TaperCurve = 0.7,
		Slim = 0.25, -- the band is never wider than this share of the length drawn so far
		Rim = 0.16, -- share of the band drawn as the rim along its outer edge
		RimZ = 0.05, -- studs the rim is drawn toward the camera over the body
		Alpha = { 0.1, 0 }, -- starting transparency, light to heavy
		FlatAlpha = 0.6, -- the same for the body while its texture (StrikeCut) is missing: a flat band must stay thin
		LightEmission = 0.6, -- 1 = pure light (lost on bright ground), 0 = paint
		Linger = { 0.15, 0.2 }, Close = 0.25, Head = 0.6, -- the head is the band from this share of its length on; Close = share of it in which the head closes to a point; seconds it stays after the blade stops, light to heavy
		Grow = { 1, 1.03 }, -- outward spread from the blade's turning point while it dissolves
		Drift = { 0, 0.2 }, -- studs it drifts along the swing's facing while it dissolves
		WidthAxis = "Y", -- the attachment axis a Beam's width runs along (FaceCamera off): Y, seen in Studio Dec 17 (Z left the rim floating beside the band)
		Textures = { Body = "StrikeCut" }, -- Assets key; the image fades from the edge to the root across the band
		Mirror = true, -- the engine lays the right side of a beam's image toward the attachment's -Y: turned, or the band is bright at its root and empty at its edge (seen in Studio Dec 22)
		Pool = 8, -- ribbons kept ready
	},

	-- A thrust's gust: a narrow cone of air along the shaft, drawn while the point drives forward and for Seconds after
	-- (critic Dec 22: by day the old strands could hardly be seen).
	Gust = {
		Length = { 6, 7 }, Width = { 1.2, 1.6 }, -- studs, light to heavy; long enough to show in front of a body the point went through
		Shoulder = 0.5, -- share of the length behind its point where it is widest
		Ahead = 0.4, Travel = 0.6, -- studs its point runs ahead of the blade, and pushes on after the thrust
		Seconds = 0.12, Alpha = 0.05, Core = 0.35, -- Alpha = clearness at the shoulder (the point is solid), Core = bright middle, share of the width
		Texture = "HolyStrikeShaft", -- a band that is soft on both sides
	},

	-- The crescent that flies off the swing: a mesh fitted to the arc the blade really travelled (its tilt, its
	-- radius, its middle), then carried on along the swing's facing. Templates are MeshParts in
	-- ReplicatedStorage[Folder] (imported FBX from the same tool, ink_stroke.png as TextureID, DoubleSided on).
	-- Without them the part-built crescent in Wind is drawn instead.
	Crescent = {
		Folder = "StrikeAssets",
		HeavyFrom = 0.5, -- strength from which the wide 165 degree crescent is used
		MaxRadius = 9, -- studs: a fitted turning point further than this from the tip is ignored
		Out = 1.06, -- radius share: the crescent sits just outside the tip's path (the air pushed, not the blade)
		Scale = { 1, 1.12 }, -- light to heavy
		Alpha = { 0.12, 0 }, -- starting transparency; the texture carries its own two values
		Flip = true, -- mirrors the mesh: the head (thick end) sits where the blade ended (user Dec 17: it showed at the start)
		ThrustWidth = { 2, 3.4 }, -- thrust strands' width scale, light to heavy
		ThrustLength = 1.3, -- thrust gust length as a share of the blade's straight travel
		Pool = 12,
		Material = Enum.Material.SmoothPlastic,
		-- colourable crescents: SurfaceAppearance templates in the same folder (ColorMap = the masks, AlphaMode Transparency),
		-- cloned onto a body copy and a rim copy of the mesh and tinted by Colors; without them the mesh's own TextureID is used
		Looks = { Body = "InkBodyLook", Rim = "InkRimLook", Thrust = "ThrustLook" },
		RimLift = 0.03, -- studs the rim copy sits toward the camera, so it always draws over the body
		-- each mesh at unit radius (unit length for the thrust), in Roblox axes: size and the box centre's
		-- offset from the arc's centre; from out/mesh_bounds.json
		Shapes = {
			SlashLight = { Size = Vector3.new(1.7321, 0.0104, 0.501), Centre = Vector3.new(0, 0.0052, -0.7495) },
			SlashHeavy = { Size = Vector3.new(1.9829, 0.0208, 0.8697), Centre = Vector3.new(0, 0.0104, -0.5651) },
			SlashThrust = { Size = Vector3.new(0.3304, 0.3263, 1), Centre = Vector3.new(-0.012, -0.0092, -0.5) },
		},
	},

	-- Sword wind: the blade's swing leaves a pale crescent of moving air that flies on and thins out.
	-- Taken from the swing trail the combat client already shows during a strike's active frames (its tip
	-- and base are sampled every frame), so it follows the real arc of every weapon and move.
	-- Strength runs from 0 (a quick light) to 1 (a heavy, skill or finisher), read from the trail's Lifetime
	-- between Life[1] and Life[2] (AnimConfig.Trail: light 0.11 ... skill 0.26).
	Wind = {
		Life = { 0.11, 0.26 },
		Points = 9, -- the arc is drawn with this many points (8 segments)
		MinArc = 1.2, -- studs the tip must travel for a crescent at all
		Width = { 0.35, 0.95 }, -- widest part of the crescent, light to heavy (studs)
		Thick = 0.06,
		Travel = { 3, 9 }, -- studs it flies on along the swing's facing, light to heavy
		Grow = { 1.15, 1.6 }, -- how much it spreads while flying
		Seconds = { 0.28, 0.5 }, -- how long it lasts
		Alpha = { 0.55, 0.3 }, -- starting transparency, light to heavy
		Color = Theme.Color.Ink,
		Material = Enum.Material.ForceField,
		Thrust = 0.6, -- a strike whose point travels along the blade for this share of its way or more is a thrust: a straight gust instead
		Grass = { 0.5, 1 }, -- strength of the grass laid flat along the wind's path
		Max = { [0] = 2, 3, 6, 10 }, -- live crescents/ribbons by quality level (level 0 still draws every swing's ribbon: the gameplay read)
		-- level 0 (gameplay-critical hit marker only): one flat card, for heavies and finishers alone
		Level0MinStrength = 0.6,
		-- a thin fog strand along the trailing edge: gone on dark ground, the silhouette on snow, sand and gold
		Rim = { Color = Theme.Color.Fog, Alpha = 0.55, Behind = 0.06, Width = 0.08 },
		Level0Material = Enum.Material.SmoothPlastic,
	},

	-- Where a hit lands: a small stack of short layers (the Archived recipe), at the blade's tip, thrown along
	-- the blade's travel. Layers without an uploaded image are skipped. Flash = a big hard flash: only while the safety gate (Schools.Flash) allows it. Count tables are by quality level.
	-- Star = the mark of a plain or fire hit; kept small and short, it must never hide the face and tells of the one hit. Schools with OwnHit draw none.
	Contact = {
		Kinds = { light = 0.3, sprint = 0.55, air = 0.55, heavy = 0.8, skill = 0.8, finisher = 1 }, -- strength; other kinds draw no contact
		Slots = 6, -- hits drawn at once (round robin)
		Reach = 1.1, -- studs from the hit limb's centre toward the blade tip
		Remember = 0.35, -- seconds a finished swing still counts as the one that landed
		Layers = {
			Starburst = { Asset = "Starburst", Star = true, Flipbook = true, Life = { 0.04, 0.04 }, Speed = { 0, 0 }, Spread = 0, Size = { 1.1, 1.3 }, Heavy = 1.5, Alpha = { 0, 0.2 }, Count = { [0] = 1, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1.5, Spin = true },
			Core = { Asset = "Core", Star = true, Flash = true, Life = { 0.034, 0.034 }, Speed = { 0, 0 }, Spread = 0, Size = { 1.8, 1.8 }, Heavy = 1.4, Alpha = { 0, 0 }, Count = { [0] = 1, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 2, Spin = true },
			Sparks = { Asset = "Spark", Life = { 0.08, 0.12 }, Speed = { 8, 14 }, Spread = 35, Drag = 8, Acceleration = Vector3.zero, Velocity = true, Size = { 0.15, 0 }, Heavy = 1.2, Alpha = { 0, 0.3 }, Count = { [0] = 2, 3, 6, 8 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1 }, -- flat short slivers that stay within a body width: a flash, not debris (critic)
			Splatter = { Asset = "Splatter", Flipbook = true, Blood = true, Life = { 0.14, 0.2 }, Speed = { 5, 10 }, Spread = 25, Acceleration = Vector3.new(0, -60, 0), Size = { 0.9, 1.3 }, Heavy = 1.25, Alpha = { 0.1, 0.3 }, Count = { [0] = 0, 1, 1, 1 }, Color = Theme.Color.Blood:Lerp(Theme.Color.Bg, 0.35), ZOffset = 1, Spin = true },
			Dust = { Asset = "Dust", Dust = true, Life = { 0.45, 0.7 }, Speed = { 3, 6 }, Spread = 60, Drag = 4, Size = { 0.8, 2.4 }, Heavy = 1.3, Alpha = { 0.5, 1 }, Count = { [0] = 0, 0, 2, 3 }, Color = Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.6), LightInfluence = 1 },
			-- a finisher's dust column, rising from the ground under the one who fell
			Column = { Asset = "Dust", Dust = true, Ground = true, Finisher = true, Life = { 0.9, 1.4 }, Speed = { 8, 14 }, Spread = 18, Drag = 2.5, Size = { 1.5, 5 }, Heavy = 1, Alpha = { 0.2, 1 }, Count = { [0] = 0, 0, 6, 10 }, Color = Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.45), LightInfluence = 1 },
		},
		-- the body that was hit flashes in the strike's own rim colour (Highlight; the engine allows 31 at once); Reduced = its alpha with the reduced flashing setting
		Flash = { Alpha = 0.68, Reduced = 0.88, In = 0.03, Out = 0.07, Max = { [0] = 2, 4, 6, 8 } },
		-- heavies and finishers: ink speed lines shoot along the ground under the striker
		Lines = { From = 0.75, Count = { [0] = 0, 3, 5, 6 }, Length = { 2, 4 }, Width = { 0.04, 0.08 }, Thick = 0.02, Side = 1.6, Start = { -1, 1 }, Travel = 5, Seconds = 0.25, Lift = 0.03, Down = 7, Tint = "Rim", Color = Theme.Color.Ink },
	},

	-- One row per school of magic (looks approved by the owner Dec 21-22; previews: tools/strikepreview/scene3d).
	-- A character strikes in a school while the server attribute Attribute names it (StrikeSchoolServer); without it the
	-- strike is plain white. Looks only: hit timing, range and damage never depend on a row.
	-- Every { [0] = ... } table is by quality level: level 0 keeps one simple shape per school so it can still be told apart.
	Schools = {
		Attribute = "StrikeSchool",
		-- "combo" = the strikes redesigned as whole combos (owner, Dec 24; rows in StrikeComboData, drawn by StrikeCombos),
		-- "heavy" = StrikeStorm for the storm, the combos for the rest; "combo" = the quieter storm; "classic" = the looks below, one strike at a time. A workspace attribute of the name LookAttribute wins, so the two can be compared in Play.
		Look = "heavy", LookAttribute = "StrikeLook", Combo = ComboRows,
		-- schools whose new look is in the place but still waits for the owner's yes: they show the classic one unless the attribute says "combo"
		Waiting = {} :: { [string]: boolean },
		Order = { "fire", "storm", "sea", "holy", "blood" },
		Far = 60, -- studs from the camera beyond which only the cut is drawn, in the school's colour
		Remember = 0.35, -- seconds a finished swing still owns the hit that lands late
		Night = { From = 18.5, To = 5.5 }, -- Lighting.ClockTime between which the night values are used
		-- flashing safety, for every strike of every player together on this screen: at most PerSecond big flashes in any
		-- second, one per strike, none at all while the player attribute Attribute is on (menu: Settings, Flashes)
		Flash = { PerSecond = 3, Window = 1.35, Attribute = "ReducedFlashing" }, -- Window: a second plus the time a bolt may wait for its cut to end
		Lights = { [0] = 0, 1, 3, 4 }, -- point lights at once (no shadows)
		Nodes = { [0] = 6, 12, 24, 36 }, -- emitter points, reused round robin
		StandIn = { FireStrikeFlame = "Dust", StrikeGlow = "Spark", SeaStrikeDrop = "Spark" },
		-- Cut: colours of the ribbon, seconds it lingers, share of the plain width, Emission (1 = light, 0 = paint; light colours turn
		-- white on a bright sky). Only the plain strike is white: a school's cut has its colour and lets go at once.  Life: seconds the element lasts.
		-- Cap: elements of this school alive at once (fire: burning swings).
		Rows = {
			fire = {
				Name = "Fire", Element = "Fire",
				Cut = { Body = Theme.Strike.Fire, Rim = Theme.Strike.FireHot, Linger = { 0.05, 0.06 }, Width = 0.7, Emission = 0.5 },
				Light = { Color = Theme.Strike.Fire, Brightness = 2.4, Range = 14, Fade = 0.35 },
				Cap = { [0] = 2, 2, 4, 6 },
				-- flames are born along the blade's path: dark soft bodies first, bright cores over them, a few embers
				Spacing = { [0] = 2.6, 1.8, 1.2, 0.9 }, -- studs of blade path per flame point
				PerFrame = 5, -- flame points one frame may add
				Along = 0.85, -- where on the blade (0 = root, 1 = tip)
				Carry = 0.3, -- push along the cut: studs/s2 per stud/s of the blade
				OnHit = 3, -- a hit burns like this many flame points at once
				Puffs = {
					Body = { Asset = "FireStrikeFlame", Flipbook = 4, Life = { 0.38, 0.5 }, Speed = { 1, 3 }, Spread = 25, Rise = 9, Drag = 3, Size = { 2, 3 }, Alpha = { 0.3, 0.75 }, Emission = 0.15, Colors = { Theme.Strike.Fire, Theme.Strike.FireDeep }, ZOffset = 0, Count = { [0] = 1, 1, 1, 2 } },
					Core = { Asset = "FireStrikeFlame", Flipbook = 4, Life = { 0.26, 0.36 }, Speed = { 1, 3 }, Spread = 20, Rise = 9, Drag = 3, Size = { 1.4, 1.9 }, Alpha = { 0.05, 0.6 }, Emission = 0.9, Colors = { Theme.Strike.FireCore, Theme.Strike.FireHot, Theme.Strike.Fire }, ZOffset = 0.6, Count = { [0] = 1, 1, 1, 1 } },
					Ember = { Asset = "StrikeGlow", Life = { 0.4, 0.8 }, Speed = { 3, 8 }, Spread = 60, Rise = 5, Drag = 2, Size = { 0.12, 0.03 }, Alpha = { 0, 0.5 }, Emission = 1, Colors = { Theme.Strike.FireHot }, ZOffset = 1, Count = { [0] = 0, 0, 1, 1 } },
				},
			},
			storm = {
				Name = "Storm", Element = "Storm", OwnHit = true, NoSparks = true,
				Cut = { Body = Theme.Strike.StormGlow, Rim = Theme.Strike.Storm, Linger = { 0.06, 0.06 }, Width = 0.5, Emission = 0.15, Yields = true }, -- Yields = fades from the moment the bolt falls, so the two never compete
				Light = { Color = Theme.Strike.StormLight, Brightness = 2.4, Range = 11, Fade = 0.2, Hard = 0.034, Rest = 0.55, Flash = true },
				Life = 0.24, Cap = { [0] = 1, 2, 2, 3 },
				-- one bolt out of the sky, down past the far side of the one who is hit and into the ground at their feet; it takes a new shape at each of Shapes, never dark in between, thinning to the end
				Shapes = { 0, 0.067, 0.134, 0.2 }, Follow = 0.015, -- seconds after the hit it strikes
				Along = 0.85,
				Glow = Theme.Strike.StormGlow, GlowDay = 0.15, GlowNight = 0.6, Core = Theme.Strike.StormCore, -- outer band and its light by day and night, thin core
				Sky = 9, Slant = 2.6, Past = 1.1, GroundReach = 12, -- studs above the hit it starts, sideways lean of its top, how far past the body it runs; a strike that hits nobody comes down where the blade ended
				Kinks = { [0] = 5, 8, 9, 10 }, Kink = { 0.15, 0.7 }, Uneven = 0.35, -- pieces from top to bottom, never turning back up; studs each corner stands out, left and right in turn; how unlike their lengths are
				Branches = { [0] = 0, 1, 2, 3 }, BranchShare = { 0.2, 0.32 }, BranchFrom = { 0.2, 0.75 }, BranchSplits = 2, BranchRough = { 0.22, 0.16 }, -- length as a share of the bolt, where on it they leave
				Width = { 1.3, 0.4 }, BranchWidth = { 0.55, 0 }, -- studs at the top and at the end
				CoreShare = 0.3, -- white core, share of the glow's width
				Puffs = {
					Star = { Asset = "Spark", Life = { 0.08, 0.12 }, Speed = { 8, 14 }, Spread = 40, Drag = 6, Size = { 0.08, 0 }, Alpha = { 0, 0.2 }, Emission = 1, Velocity = true, Colors = { Theme.Strike.StormCore }, ZOffset = 1.5, Count = { [0] = 3, 4, 5, 6 } },
					Ground = { Asset = "Spark", Life = { 0.25, 0.35 }, Speed = { 5, 10 }, Spread = 50, Rise = -36, Size = { 0.14, 0.03 }, Alpha = { 0, 0.4 }, Emission = 1, Velocity = true, Colors = { Theme.Strike.Storm }, ZOffset = 0.5, Count = { [0] = 0, 0, 4, 6 } },
				},
			},
			sea = {
				Name = "Sea", Element = "Sea", OwnHit = true,
				Cut = { Body = Theme.Strike.SeaPale, Rim = Theme.Strike.SeaPale:Lerp(Theme.Strike.SeaFoam, 0.4), Linger = { 0.04, 0.05 }, Width = 0.4, Emission = 0.1 },
				Water = Theme.Strike.Sea:Lerp(Theme.Strike.SeaDeep, 0.45), Foam = Theme.Strike.SeaFoam,
				NightBody = 0.6, NightEdge = 0.95, -- brightness at night: water dark, foam edge kept readable; the sea gives no light
				Life = 0.8, Cap = { [0] = 1, 2, 2, 3 },
				-- heavy strips of water on a leash: thrown off the blade, joined by soft springs, they overshoot, fall and pour out
				Strands = { -- Share = width, Delay = seconds behind the blade, Drag, Side = studs off the path, Scroll and From = speed and start of its texture (never two alike)
					{ Share = 1, Delay = 0, Drag = 6, Side = 0, Scroll = 2, From = 0 },
					{ Share = 0.42, Delay = 0.02, Drag = 8, Side = 0.35, Scroll = 2.7, From = 0.37 },
					{ Share = 0.34, Delay = 0.04, Drag = 11, Side = -0.3, Scroll = 1.5, From = 0.71 },
				},
				Count = { [0] = 1, 1, 2, 3 }, -- strands drawn
				Part = 0.75, -- the strips leave the cut as one body of water and have parted at this share of their length
				Streaks = { From = 2, Color = Theme.Strike.SeaPale, Alpha = 0.55, Lines = { { Out = -0.27, Share = 0.1 }, { Out = 0.06, Share = 0.07 } } }, -- light running along the first strip: lowest level; place and width as shares of its width
				Points = { [0] = 5, 6, 8, 9 }, -- points per strand
				Along = 0.92, Gap = 1.2, Carry = 0.4, -- Gap = studs of path between two points; Carry = share of the blade's speed
				MaxSpeed = 34, FallAfter = 0.12, Gravity = 60, Spring = 90, Rest = 0.7,
				Push = 130, PushFor = 0.14, NoReturn = 0.85, Pours = 2, PourFrom = 3.5, Foot = 1.3, -- thrown on past the target: studs/s2, seconds; share of the swing's way back that is dropped; crowns per strand, how far ahead of the fighter they start; studs over which the band dissolves above the ground
				-- where the first strand lands a flat card runs on along the ground: a dark film, a torn foam rim at its front
				Card = { Element = "SeaCard", Cap = { [0] = 0, 1, 2, 3 }, From = 1, Film = Theme.Strike.SeaDeep, FilmAlpha = 0.5, FoamAlpha = 0.35, Length = { 2, 5 }, Slide = 2.2, Seconds = 0.5, Lift = 0.05 }, -- length twice the width
				Width = 2.2, Clear = 0.06, EdgeShare = 0.24, EdgeOut = 0.36, EdgeAlpha = 0.7, FoamFrom = 1, -- the foam lip: share of the width, how far out from the middle, opacity; FoamFrom = lowest level that draws it
				Puffs = {
					Crown = { Asset = "SeaStrikeDrop", Life = { 0.3, 0.42 }, Speed = { 9, 15 }, Spread = 38, Rise = -30, Size = { 0.16, 0.06 }, Alpha = { 0.1, 0.7 }, Emission = 0, Velocity = true, Colors = { Theme.Strike.SeaFoam, Theme.Strike.SeaPale }, ZOffset = 0.3, Count = { [0] = 3, 6, 9, 12 } },
				},
			},
			holy = {
				Name = "Holy", Element = "Holy", OwnHit = true,
				-- the cut hangs dead still, then hands its light over to straight parallel shafts on the one who was hit
				Cut = { Body = Theme.Strike.Holy, Rim = Theme.Strike.HolyCore, Linger = { 0.35, 0.35 }, Still = true, Emission = 0.35, Soft = "HolyStrikeShaft", Core = 0.4 }, -- Soft = one soft band with this image, its hot core down the middle, Core of the width
				Light = { Color = Theme.Strike.HolyLight, Brightness = 1.6, Range = 14, Fade = 0.95, Rise = 0.15 },
				Life = 0.8, Cap = { [0] = 1, 2, 3, 4 },
				Top = 0.35, -- share of its height from which a shaft fades away into the sky
				Shafts = { -- Side = studs across the view from the middle one, Strength = 1 - transparency; the first ones are kept at low levels
					{ Side = 0, Strength = 0.35, Width = 2.2, Height = 11 },
					{ Side = -1.9, Strength = 0.28, Width = 1.2, Height = 9.4 },
					{ Side = 1.8, Strength = 0.28, Width = 0.9, Height = 8.6 },
					{ Side = -3.5, Strength = 0.24, Width = 0.8, Height = 8.2 },
					{ Side = 4, Strength = 0.22, Width = 1.4, Height = 9 },
				},
				Count = { [0] = 1, 3, 5, 5 },
				Shaft = Theme.Strike.Holy:Lerp(Theme.Strike.HolyLight, 0.3), Glow = { Day = 0.5, Night = 1 }, Power = { Day = 3.6, Night = 2 }, -- by day light added to a bright sky burns out to white: there the shafts are partly paint, and stronger
				MoteSide = 1.8, -- the motes rise from the ground this far to each side, never past the face
				Lean = 8, -- degrees, all the same way: parallel is what tells light from fire
				Start = 0.12, Swell = 0.18, Release = 0.35, ReleaseTime = 0.45, Edge = 2.5, -- the dark rises from the ground as one soft edge, Edge studs deep
				Puffs = {
					Mote = { Asset = "StrikeGlow", Life = { 0.5, 0.7 }, Speed = { 2, 5 }, Spread = 70, Drag = 3, Size = { 0.16, 0.05 }, Alpha = { 0.3, 0.8 }, Emission = 1, Colors = { Theme.Strike.Holy }, ZOffset = 0.5, Count = { [0] = 0, 0, 4, 6 } },
				},
			},
			blood = {
				Name = "Blood", Element = "Blood", OwnHit = true, NoDust = true,
				-- a thin plain cut darkened toward wine; then the owner's wish (Dec 22): it splashes out behind the one who was
				-- cut, hangs there fluid in the air, and is drawn back into the blade when the combo ends
				Cut = { Body = Theme.Strike.BloodEdge:Lerp(Theme.Strike.Blood, 0.7), Rim = Theme.Strike.BloodEdge:Lerp(Theme.Strike.Blood, 0.35), Linger = { 0.05, 0.06 }, Width = 0.5, Emission = 0 },
				Shapes = { "BloodStrikeSplashA", "BloodStrikeSplashB" }, -- skinned meshes in ReplicatedStorage.StrikeAssets, each with a "...Glow" shell; without them the plain drops are drawn
				Body = Theme.Strike.Blood:Lerp(Theme.Strike.BloodEdge, 0.35), Material = Enum.Material.SmoothPlastic, Shine = 0.12, -- near-black and wet
				Edge = Theme.Strike.BloodGlow, Glow = { Day = 0.25, Night = 0.1 }, GlowFrom = 1, -- the rim round it: transparency by day and night, lowest level that draws it
				Life = 1.5, -- seconds after the last hit before a broken combo's blood fades
				Fade = 0.35, Longest = 8, -- seconds a splash can hang at most, however long the combo
				Cap = { [0] = 2, 3, 5, 6 }, PerVictim = { [0] = 1, 2, 3, 3 },
				SplitAt = 0.16, -- seconds after the hit its loose drops come off the fingers
				Out = 1.3, Reach = { 0.75, 1 }, Lift = 0.38, Throw = 7.5, Creep = 0.05, -- studs behind the body it starts, size light to heavy, upward lean, how fast it is thrown, share it drifts on per second
				Sway = 0.38, SwayRate = 1.9, Ripple = 0.5, -- studs it flows; a later hit knocks the older liquid this far
				-- a finisher's recovery lasts 0.50 to 0.73 s (Movesets), so the last blood arrives as the fighter settles back into guard;
				-- it follows the blade's tip wherever that is. Not faster: the owner found the first lashback too fast
				Return = {
					After = 0.1, Time = 0.26, Stagger = 0.18, Next = 0.05, -- after a finisher: seconds; seconds per joint, spread along a finger, wait of each older splash
					Over = 4.6, Behind = 0.6, -- where it gathers: studs above the victim's root (2 clear of the head) and behind it
					-- from there a thin stream runs over to the blade: the tip when it is held up, else the hilt, from above; never in front of the victim
					Stream = { Strands = { [0] = 1, 2, 2, 2 }, Points = 8, From = 0.23, Run = 0.18, Tail = 0.46, TailRun = 0.2, Width = { 0.6, 0.2 }, Twist = 0.17, Turns = 1.5, Spin = 7, Scroll = 5, Soft = 0.18, Lift = 0.8, Bow = 2 }, -- seconds after the pull starts; studs at the gathering point and at the blade; Twist = studs the strands stand off the middle; Lift, Bow = studs its bend rises, and stands out to the sword hand so it comes down beside the head
				},
				Own = { Size = 0.6, Alpha = 0.55 }, -- on the victim's own screen it is smaller and see-through: it hangs before their camera
				Puffs = {
					-- gone before the stream is: nothing of it stays behind
					Drop = { Asset = "StrikeGlow", Life = { 0.35, 0.5 }, Speed = { 2, 5 }, Spread = 40, Drag = 5, Size = { 0.24, 0.12 }, Alpha = { 0, 0.3 }, Emission = 0, Colors = { Theme.Strike.Blood }, Count = { [0] = 0, 0, 5, 10 } },
				},
			},
		} :: { [string]: any },
	},

	-- Blood from a hit on flesh: drops thrown along the blow that splash where they land and fade.
	Blood = {
		-- toned down Dec 17 (an upload elsewhere got the account flagged for excessive blood): few drops, dark ink-wine, short-lived
		Drops = { light = 2, heavy = 4, skill = 4, finisher = 6, sprint = 3, air = 3, spell = 0, bump = 0 },
		Share = { [0] = 0, 0.4, 0.7, 1 }, -- of those, by quality level
		Speed = { 9, 18 }, -- studs/s along the blow
		Rise = { 3, 9 },
		Spread = 5, -- studs/s sideways scatter
		Gravity = 0.55, -- share of workspace.Gravity (drops are a little floaty, so they read)
		Size = { 0.1, 0.22 },
		Color = Theme.Color.Blood:Lerp(Theme.Color.Bg, 0.35),
		Splat = { Size = { 0.35, 0.8 }, Thick = 0.03, Darken = 0.75, Stay = 6, Fade = 2, Vary = { 0.55, 1.5 }, Long = { 0.5, 1 }, Join = 0.4 }, -- no two alike: size, width for its length, how often a smaller one runs into it
		MaxDrops = 30,
		MaxSplats = { [0] = 3, 6, 10, 14 },
		Level0Splat = true, -- level 0: no drops, one splat under the hit
		DropLife = 1.6, -- a drop that never lands is gone after this
	},

	-- Cracks: a body thrown into a wall or slammed to the floor breaks the surface it hits.
	Crack = {
		Reactions = { knockdown = true, stagger = true }, -- hit reactions that can throw a body hard enough
		Watch = 0.45, -- seconds after the hit a thrown body is followed for a wall
		Reach = 2.4, -- studs ahead of the body's centre a wall must be
		FloorAfter = 0.3, -- a knockdown cracks the floor this long after the hit
		Painted = false, -- true = the uploaded images (Assets.Cracks); their many thin even legs read as a spider (critic, Dec 24)
		Rays = { 3, 5 }, Side = { 0.3, 0.6 }, Bend = 38, -- two halves of one long break, the rest side cracks: their share of its length and width; degrees a piece may turn
		Length = { 1.6, 2.8 }, -- studs per crack ray
		Bends = 3, -- segments per ray
		Width = { 0.18, 0.32 },
		Thick = 0.04,
		Lift = 0.02, -- studs off the surface
		Darken = 0.3, -- crack colour: the surface's own, this bright
		Stay = 14,
		Fade = 3,
		Max = { [0] = 2, 3, 6, 10 }, -- level 0 keeps the crack itself (it marks a knockdown); no chips or dust there
		Fallback = Theme.Color.Fog, -- surface colour when the hit part gives none
		Draw = 0.08, -- seconds the crack takes to run out from the centre (no pop-in)
		NeverTag = "NoCrack",
		DecalSize = { 3.2, 4.6 }, -- studs across, with crack images (Assets.Cracks); else the part-drawn crack above
		DecalFrom = 0.35, -- a decal crack grows from this share of its size over Draw
	},

	-- Chips knocked out of a cracked surface, and a puff of its dust.
	Debris = {
		Count = { [0] = 0, 3, 5, 8 },
		Size = { 0.12, 0.45 }, Flat = { 0.25, 0.5 }, Long = { 0.6, 1.3 }, -- studs; thickness and length for its size
		Speed = { 8, 16 },
		Life = 1.1,
		Dust = { Asset = "Dust", Count = { [0] = 0, 0, 3, 4 }, Life = { 0.5, 0.8 }, Speed = { 2, 5 }, Spread = 60, Drag = 3, Acceleration = Vector3.new(0, 1, 0), Size = { 0.9, 2.4 }, Alpha = { 0.55, 1 }, LightInfluence = 1, Spin = true, Color = Theme.Color.Fog, TowardFog = 0.3 }, -- dust = the surface colour lightened toward fog
	},
}

return StrikeData
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeSchools', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a school of magic adds to a sword strike (client): fire, storm, sea, holy light or blood on top of the white cut that StrikeFX draws.
-- Dependencies: StrikeData (Schools: every number and colour), StrikeCombos (the strikes drawn as whole combos), ObjectPool; StrikeFX calls it and lends it its loop, folder and rays.
-- Public: init(host), rowOf(body), begin(body, strength, tip), feed(swing, tip, base), finish(swing), hit(attacker, target, position, blow, strength, finisher, bright),
--   allowFlash(body?), reduced(), stats(), stop().

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CFG = require(ReplicatedStorage:WaitForChild("StrikeData"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local StrikeCombos = require(ReplicatedStorage:WaitForChild("StrikeCombos"))
local DATA = CFG.Schools
local COMBO = DATA.Combo :: { [string]: any }
local ASSETS, STAND_IN = CFG.Assets :: { [string]: any }, CFG.Schools.StandIn :: { [string]: string }
local ROWS = DATA.Rows :: { [string]: any }
local UP = Vector3.yAxis
local MAX_DT = 1 / 30 -- longest step the water is simulated with

local StrikeSchools = {}

export type Host = {
	run: (effect: { step: (now: number, dt: number) -> boolean, done: () -> () }) -> (),
	folder: () -> Instance,
	ray: (origin: Vector3, direction: Vector3, ignore: { Instance }) -> RaycastResult?,
	level: () -> number,
}
export type Swing = {
	row: any,
	body: Model,
	strength: number,
	points: { Vector3 }, -- the blade's path, at row.Along
	last: Vector3?,
	velocity: Vector3,
	travelled: number,
	near: boolean, -- close enough for more than the cut
	done: boolean,
	ended: number,
	spent: boolean, -- the element that plays once per strike has played
	claimed: boolean, -- holds one of the row's Cap places until the swing ends
	water: any,
	struckAt: number,
	spentAt: number?, -- storm: when the bolt fell; the cut fades from then on
	struck: any, -- storm: the hit that arrived before the cut was finished
}
type Link = { a0: Attachment, a1: Attachment, beam: Beam }
type Node = { at: Attachment, emitters: { [string]: ParticleEmitter } }

local player = Players.LocalPlayer
local host: Host
local holder: Part? = nil
local nodes: { Node } = {}
local nextNode = 0
local lightsAlive = 0
local alive: { [string]: number } = {}
local swings: { [Model]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local flashTimes: { number } = {}
local flashedAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local splashes: { any } = {}
local WARM = { "StrikeCut", "FireStrikeFlame", "StrikeGlow", "StormStrikeBolt", "SeaStrikeWater", "SeaStrikeFoam", "SeaStrikeDrop", "HolyStrikeShaft", "BloodStrikeSplash", "Starburst", "Core", "Spark", "Dust", "FireStrikeLickA", "FireStrikeLickB", "FireStrikeGround", "SeaStrikeSkin", "HolyStrikeWedge", "HolyStrikeStar", "BreathFrostCloud", "StormBoltA", "StormBoltB", "StormBoltC", "StormArcA", "StormMark", "StormCutCloud", "StormCutVeins", "StormScorch", "StormChar", "StormRing", "StormBurst", "StormSmoke", "FireTongue", "FireBurst", "FireBand", "FireRim", "FireChar", "FireVeins", "FireRope" }
local WARM_AFTER, WARM_AGAIN = 2, 300 -- seconds after a spawn, and at least this long between two warm-ups
local WARM_SECONDS, WARM_SIZE, WARM_COLUMNS, WARM_CLEAR = 12, 3, 5, 0.98 -- how long, studs per image, images side by side, how clear

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function image(name: string): string?
	local id = ASSETS[name]
	if not id or id == 0 then
		local other = STAND_IN[name]
		id = other and ASSETS[other]
	end
	return if type(id) == "number" and id > 0 then "rbxassetid://" .. tostring(id) else nil
end

local function isNight(): boolean
	local hour = Lighting.ClockTime
	return hour >= DATA.Night.From or hour < DATA.Night.To
end

local function dim(colour: Color3, by: number): Color3
	return Color3.new(math.min(1, colour.R * by), math.min(1, colour.G * by), math.min(1, colour.B * by))
end

local function rootOf(body: Model?): BasePart?
	local root = body and body:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function near(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= DATA.Far
end

-- counts one more live element of a row; false when its cap for this quality level is reached
local function claim(row: any): boolean
	local n = alive[row.Element] or 0
	if n >= (row.Cap[host.level()] or 0) then return false end
	alive[row.Element] = n + 1
	return true
end

local function release(row: any)
	alive[row.Element] = math.max(0, (alive[row.Element] or 0) - 1)
end

local function holderPart(): Part
	local current = holder
	if current and current.Parent then return current end
	local part = Instance.new("Part")
	part.Name = "StrikeSchools"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.CFrame = CFrame.identity
	part.Parent = host.folder()
	holder = part
	table.clear(nodes)
	return part
end

---------------------------------------------------------------------------
-- Flashing safety: one shared gate for every strike on this screen
---------------------------------------------------------------------------
function StrikeSchools.reduced(): boolean
	return player ~= nil and player:GetAttribute(DATA.Flash.Attribute) == true
end

-- True when one more big flash may be shown now (and counts it). A strike (one body's swing) gets one.
function StrikeSchools.allowFlash(body: Model?): boolean
	if StrikeSchools.reduced() then return false end
	local now = os.clock()
	while flashTimes[1] and now - flashTimes[1] >= DATA.Flash.Window do table.remove(flashTimes, 1) end
	if #flashTimes >= DATA.Flash.PerSecond then return false end
	if body then
		local swing = swings[body]
		if flashedAt[body] and swing and not (swing.done and now - swing.ended > DATA.Remember) then return false end
		flashedAt[body] = now
	end
	table.insert(flashTimes, now)
	return true
end

---------------------------------------------------------------------------
-- Shared pieces: beams laid along points, emitter points, lights
---------------------------------------------------------------------------
-- A pooled beam keeps its two attachments as children; in use they stand on the holder part.
local beamPool = ObjectPool.new(function(): Instance
	local beam = Instance.new("Beam")
	beam.LightInfluence = 0
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	local a0 = Instance.new("Attachment")
	local a1 = Instance.new("Attachment")
	a0.Parent = beam
	a1.Parent = beam
	beam.Attachment0, beam.Attachment1 = a0, a1
	return beam
end, 160)

local function takeLink(texture: string?, colour: Color3, emission: number, z: number, segments: number): Link
	local beam = beamPool:take() :: Beam
	local link: Link = { a0 = beam.Attachment0 :: Attachment, a1 = beam.Attachment1 :: Attachment, beam = beam }
	local parent = holderPart()
	beam.Texture = texture or ""
	beam.Color = ColorSequence.new(colour)
	beam.LightEmission = emission
	beam.ZOffset = z
	beam.FaceCamera = true
	beam.Segments = segments
	beam.CurveSize0, beam.CurveSize1 = 0, 0
	beam.TextureSpeed = 0
	beam.TextureLength = 1
	beam.Brightness = 1
	beam:SetTextureOffset(0)
	beam.Enabled = false
	link.a0.Parent = parent
	link.a1.Parent = parent
	beam.Parent = parent
	return link
end

local function giveLink(link: Link)
	link.beam.Enabled = false
	for _, at in { link.a0, link.a1 } do at.Parent = link.beam end
	beamPool:give(link.beam)
end

local function giveAll(links: { Link })
	for _, link in links do giveLink(link) end
	table.clear(links)
end

-- Lays links end to end through points, as one band that faces the camera. width(s) and alpha(s): s runs 0..1 from the
-- first point to the last. Two links share one side line at the point where they meet: beams that face the camera by
-- themselves (FaceCamera) each pick their own, and show a hard cut at every joint (seen in Studio, Dec 22).
local function lay(links: { Link }, points: { Vector3 }, curved: boolean, width: (s: number) -> number, alpha: (s: number) -> number)
	local n = #points
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else UP * 1000
	local frames: { CFrame }, wide: { number } = {}, {}
	local before: Vector3? = nil
	for k = 1, n do
		local p = points[k]
		local a, b = points[k - 1] or p, points[k + 1] or p
		local run = b - a
		if not curved and k > 1 and k < n then
			-- a sharp corner is mitred: its side line halves the angle, and the band keeps its width round it
			local into, out = p - a, b - p
			if into.Magnitude > 1e-3 and out.Magnitude > 1e-3 then run = into.Unit + out.Unit end
		end
		local x = if run.Magnitude > 1e-3 then run.Unit else Vector3.xAxis
		local side = x:Cross(eye - p)
		if side.Magnitude < 1e-3 then side = if math.abs(x.Y) < 0.95 then x:Cross(UP) else x:Cross(Vector3.xAxis) end
		side = side.Unit
		if before and side:Dot(before) < 0 then side = -side end
		before = side
		frames[k] = CFrame.fromMatrix(p, x, side)
		local w = width((k - 1) / (n - 1))
		if not curved and k < n and (b - p).Magnitude > 1e-3 then w /= math.max(0.65, x:Dot((b - p).Unit)) end
		wide[k] = w
	end
	for k, link in links do
		if k >= n then
			link.beam.Enabled = false
			continue
		end
		local curve = if curved then (points[k + 1] - points[k]).Magnitude / 3 else 0
		link.a0.WorldCFrame, link.a1.WorldCFrame = frames[k], frames[k + 1]
		link.beam.FaceCamera = false
		link.beam.CurveSize0, link.beam.CurveSize1 = curve, curve
		link.beam.Width0, link.beam.Width1 = wide[k], wide[k + 1]
		link.beam.Transparency = NumberSequence.new(math.clamp(alpha((k - 1) / (n - 1)), 0, 1), math.clamp(alpha(k / (n - 1)), 0, 1))
		link.beam.Enabled = true
	end
end

local FLIPBOOK = { [2] = Enum.ParticleFlipbookLayout.Grid2x2, [4] = Enum.ParticleFlipbookLayout.Grid4x4, [8] = Enum.ParticleFlipbookLayout.Grid8x8 }

local function emitterOf(node: Node, key: string, spec: any): ParticleEmitter?
	local made = node.emitters[key]
	if made then return made end
	local texture = image(spec.Asset)
	if not texture then return nil end
	local e = Instance.new("ParticleEmitter")
	e.Name = key
	e.Enabled = false
	e.Rate = 0
	e.Texture = texture
	e.LightEmission = spec.Emission
	e.LightInfluence = if spec.Lit == true then 1 else spec.Lit or 0 -- a share: partly lit by the world, partly by itself
	e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	e.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	e.Drag = spec.Drag or 0
	e.ZOffset = spec.ZOffset or 0
	e.EmissionDirection = Enum.NormalId.Top
	if spec.Turn then e.Rotation = NumberRange.new(-spec.Turn, spec.Turn) end
	e.Brightness = spec.Bright or 1
	if spec.Squash then e.Squash = NumberSequence.new(spec.Squash) end -- above 0: longer and thinner
	-- Hold: a flipbook that burns out by itself is only let in and out (a number: the moment it is let out, before its last frames)
	e.Transparency = NumberSequence.new(if spec.Hold then {
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.08, spec.Alpha[1]),
		NumberSequenceKeypoint.new(if spec.Hold == true then 0.8 else spec.Hold, spec.Alpha[2]),
		NumberSequenceKeypoint.new(if spec.Hold == true then 0.99 else spec.Hold + 0.1, 1),
		NumberSequenceKeypoint.new(1, 1),
	} else {
		NumberSequenceKeypoint.new(0, spec.Alpha[1]),
		NumberSequenceKeypoint.new(0.6, lerp(spec.Alpha[1], spec.Alpha[2], 0.5)),
		NumberSequenceKeypoint.new(1, 1),
	})
	local keys: { ColorSequenceKeypoint } = {}
	local colours: { Color3 } = spec.Colors
	for i, colour in colours do table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(1, #colours - 1), colour)) end
	if #keys == 1 then table.insert(keys, ColorSequenceKeypoint.new(1, colours[1])) end
	e.Color = ColorSequence.new(keys)
	if spec.Velocity then e.Orientation = Enum.ParticleOrientation.VelocityParallel elseif spec.Upright then e.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp end
	-- the flipbook only applies to the real sheet, not to a stand-in image
	if spec.Flipbook and (ASSETS[spec.Asset] or 0) > 0 then
		e.FlipbookLayout = FLIPBOOK[spec.Flipbook]
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = node.at
	node.emitters[key] = e
	return e
end

-- Throws the puffs of a row named in `names` from one point. Each call uses its own point, because particles take
-- the place their attachment has when the frame is drawn, not when Emit was called.
local function burst(row: any, names: { string }, position: Vector3, direction: Vector3, carry: Vector3, times: number, size: number)
	local parent = holderPart()
	local cap = DATA.Nodes[host.level()] or 1
	nextNode = nextNode % cap + 1
	local node = nodes[nextNode]
	if not node then
		local at = Instance.new("Attachment")
		at.Parent = parent
		node = { at = at, emitters = {} }
		nodes[nextNode] = node
	end
	node.at.WorldCFrame = CFrame.fromMatrix(position, if math.abs(direction.Y) < 0.95 then direction:Cross(UP).Unit else direction:Cross(Vector3.xAxis).Unit, direction)
	for _, name in names do
		local spec = row.Puffs[name]
		local count = math.floor((spec.Count[host.level()] or 0) * times + 0.5)
		local e = if count > 0 then emitterOf(node, row.Element .. name, spec) else nil
		if e then
			e.Size = NumberSequence.new(spec.Size[1] * size, spec.Size[2] * size)
			e.Acceleration = UP * (spec.Rise or 0) + carry
			e:Emit(count)
		end
	end
end

-- A light that follows `at` until it returns nil, then fades. Hard = one full-strength flash of that length first.
local function shine(row: any, at: () -> Vector3?, bright: boolean)
	local L = row.Light
	if not L or lightsAlive >= (DATA.Lights[host.level()] or 0) then return end
	if L.Flash and not bright then return end
	local where = at()
	if not where then return end
	lightsAlive += 1
	local point = Instance.new("Attachment")
	point.WorldPosition = where
	point.Parent = holderPart()
	local light = Instance.new("PointLight")
	light.Color = L.Color
	light.Range = L.Range
	light.Shadows = false
	light.Brightness = 0
	light.Parent = point
	local t0 = os.clock()
	local letGo: number? = nil
	host.run({
		step = function(now: number): boolean
			local spot = at()
			if spot then point.WorldPosition = spot elseif not letGo then letGo = now end
			local t = now - (if L.Hard or L.Rise then t0 else (letGo or now))
			local k: number
			if L.Hard then
				k = if t < L.Hard then 1 else (1 - (t - L.Hard) / L.Fade) * L.Rest
			elseif L.Rise then
				k = if t < L.Rise then lerp(0.3, 1, t / L.Rise) else 1 - smooth(L.Rise, L.Fade, t)
			else
				k = math.min(1, (now - t0) / 0.06) * (1 - t / L.Fade)
			end
			light.Brightness = L.Brightness * math.max(0, k) * (if L.Day and not isNight() then L.Day else 1)
			return k > 0 or now <= t0 -- its first step can come in the frame it was made
		end,
		done = function()
			point:Destroy()
			lightsAlive -= 1
		end,
	})
end

---------------------------------------------------------------------------
-- Elements: each may have start(swing), feed(swing, at, from), stop(swing), hit(swing?, row, info)
---------------------------------------------------------------------------
type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Element = {
	start: ((s: Swing) -> ())?,
	feed: ((s: Swing, at: Vector3, base: Vector3) -> ())?,
	stop: ((s: Swing) -> ())?,
	hit: ((s: Swing?, row: any, info: HitInfo) -> ())?,
}
local elements: { [string]: Element } = {}

-- Fire: flames born along the cut that rise and burn out together.
local FIRE_PUFFS = { "Body", "Core", "Ember" }
elements.Fire = {
	start = function(s: Swing)
		s.claimed = claim(s.row)
		if not s.claimed then return end
		shine(s.row, function(): Vector3? return if s.done then nil else s.last or s.points[1] end, true)
	end,
	feed = function(s: Swing, at: Vector3, _: Vector3)
		local step = s.row.Spacing[host.level()]
		if not s.claimed or s.travelled < step then return end
		-- a fast blade passes several steps in one frame: each gets its flame, or the cut burns in patches
		local count = math.min(math.floor(s.travelled / step), s.row.PerFrame)
		s.travelled %= step
		local before = s.points[#s.points - 1] or at
		for k = 1, count do
			burst(s.row, FIRE_PUFFS, before:Lerp(at, k / count), UP, s.velocity * s.row.Carry, 1, lerp(0.85, 1.2, s.strength))
		end
	end,
	stop = function(s: Swing)
		if s.claimed then release(s.row) end
		s.claimed = false
	end,
	hit = function(_: Swing?, row: any, info: HitInfo)
		burst(row, FIRE_PUFFS, info.position, UP, info.blow * 6, row.OnHit, lerp(1, 1.4, info.strength))
	end,
}

-- Storm: one bolt out of the sky onto the one who is hit, that jumps to a new shape a few times while it thins out.
local function broken(points: { Vector3 }, rough: { number }, splits: number): { Vector3 }
	local out = points
	for r = 1, splits do
		local finer = { out[1] }
		for i = 1, #out - 1 do
			local a, b = out[i], out[i + 1]
			local length = (b - a).Magnitude
			local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (length * (rough[r] or rough[#rough]) * 2)
			table.insert(finer, a:Lerp(b, 0.35 + math.random() * 0.3) + jitter)
			table.insert(finer, b)
		end
		out = finer
	end
	return out
end

local function pieces(row: any, count: number): ({ Link }, { Link })
	local texture = image("StormStrikeBolt")
	local glow: { Link }, core: { Link } = {}, {}
	for _ = 1, count do
		table.insert(core, takeLink(texture, row.Core, 1, 0.3, 1))
		-- violet drawn as light turns white on a bright sky: the outer band is nearly paint
		table.insert(glow, takeLink(texture, row.Glow, if isNight() then row.GlowNight else row.GlowDay, 0.2, 1))
	end
	return glow, core
end

-- Where a bolt starts in the sky and goes to ground: past the far side of the one who was hit, or at the end of a cut that hit nobody.
-- The third value is where it passes the blow.
local function boltEnds(s: Swing, info: any): (Vector3, Vector3, Vector3)
	local row = s.row
	local own = s.body:GetPivot().Position
	local root = info and rootOf(info.target)
	local at = if info then info.position else s.points[#s.points]
	local middle = if root then root.Position else at
	local away = (middle - own) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 1e-3 then away.Unit else Vector3.xAxis
	-- its top leans to the side the blade came from
	local side = away:Cross(UP)
	if side:Dot(s.points[1] - middle) < 0 then side = -side end
	local past = Vector3.new(middle.X, at.Y, middle.Z) + away * (if root then row.Past else 0)
	local ignore: { Instance } = { s.body, host.folder() }
	if info then table.insert(ignore, info.target) end
	local ground = host.ray(past, -UP * row.GroundReach, ignore)
	return past + UP * row.Sky + side * row.Slant, if ground then ground.Position else past - UP * 3, past
end

-- One line from top to bottom through uneven kinks, left and right in turn, that never turns back up.
local function boltLine(row: any, top: Vector3, foot: Vector3, count: number): { Vector3 }
	local camera = workspace.CurrentCamera
	local run = foot - top
	local across = run:Cross(if camera then camera.CFrame.Position - top else Vector3.zAxis)
	across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
	across = Vector3.new(across.X, 0, across.Z)
	local out = { top }
	local way = if math.random() < 0.5 then 1 else -1
	for k = 1, count - 1 do
		local u = (k + (math.random() - 0.5) * 2 * row.Uneven) / count
		out[k + 1] = top + run * u + across * (way * lerp(row.Kink[1], row.Kink[2], math.random()))
		way = -way
	end
	out[count + 1] = foot
	return out
end

local function bolt(s: Swing, info: any, bright: boolean)
	local row = s.row
	if s.spent or not s.near or #s.points < 3 or not claim(row) then return end
	s.spent, s.spentAt = true, os.clock()
	local q = host.level()
	local top, foot, blow = boltEnds(s, info)
	local count = row.Kinks[q]
	local glow, core = pieces(row, count)
	local branches: { { glow: { Link }, core: { Link } } } = {}
	for _ = 1, row.Branches[q] do
		local g, c = pieces(row, 2 ^ row.BranchSplits)
		table.insert(branches, { glow = g, core = c })
	end
	shine(row, function(): Vector3? return blow end, bright)
	local t0 = os.clock()
	local shape = 0
	local main: { Vector3 } = {}
	local forks: { { Vector3 } } = {}
	host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= row.Life then return false end
			local want = shape
			for i, at in row.Shapes do if t >= at then want = math.max(want, i) end end
			if want ~= shape then
				shape = want
				main = boltLine(row, top, foot, count)
				for i in branches do
					-- each leaves the bolt at a corner of its own and goes on outward and down
					local k = math.clamp(math.floor(count * lerp(row.BranchFrom[1], row.BranchFrom[2], (i - math.random() * 0.6) / #branches) + 0.5) + 1, 2, count)
					if k % 2 ~= i % 2 then k += if k < count then 1 else -1 end -- the corners go left and right in turn, so the branches do too
					local start = main[k]
					local out = (start - (main[k - 1] + main[k + 1]) / 2) * Vector3.new(1, 0, 1)
					out = if out.Magnitude > 1e-3 then out.Unit else Vector3.xAxis
					local length = (foot - top).Magnitude * lerp(row.BranchShare[1], row.BranchShare[2], math.random())
					local goal = start + (out * 0.8 - UP).Unit * length
					if goal.Y < foot.Y then goal = Vector3.new(goal.X, foot.Y, goal.Z) end
					forks[i] = broken({ start, goal }, row.BranchRough, row.BranchSplits)
				end
			end
			local left = 1 - t / row.Life
			local function wide(share: number): (number) -> number
				return function(p: number): number return lerp(row.Width[1], row.Width[2], p) * share end
			end
			local function thin(share: number): (number) -> number
				return function(p: number): number return lerp(row.BranchWidth[1], row.BranchWidth[2], p) * share end
			end
			lay(glow, main, false, wide(1), function(): number return 1 - left ^ 0.5 end)
			lay(core, main, false, wide(row.CoreShare), function(): number return 1 - left ^ 0.8 end)
			for i, fork in branches do
				if forks[i] then
					lay(fork.glow, forks[i], false, thin(1), function(): number return 1 - left ^ 0.6 end)
					lay(fork.core, forks[i], false, thin(row.CoreShare), function(): number return 1 - left end)
				end
			end
			return true
		end,
		done = function()
			giveAll(glow)
			giveAll(core)
			for _, fork in branches do
				giveAll(fork.glow)
				giveAll(fork.core)
			end
			release(row)
		end,
	})
end

elements.Storm = {
	feed = function(s: Swing, _: Vector3)
		if s.struck and not s.spent and os.clock() - s.struckAt >= s.row.Follow then bolt(s, s.struck, s.struck.bright) end
	end,
	stop = function(s: Swing)
		if s.spent then return end
		local struck = s.struck
		bolt(s, struck, if struck then struck.bright else StrikeSchools.allowFlash(s.body))
	end,
	hit = function(s: Swing?, row: any, info: HitInfo)
		-- the server's hit comes while the blade is still on its way on this screen: the bolt waits a moment for it
		if s and s.done then bolt(s, info, info.bright) elseif s then s.struck, s.struckAt = info, os.clock() end
		burst(row, { "Star" }, info.position, info.blow, Vector3.zero, 1, lerp(1, 1.4, info.strength))
		local ground = host.ray(info.position, -UP * 7, { info.target, host.folder() })
		if ground then burst(row, { "Ground" }, ground.Position + UP * 0.1, UP, Vector3.zero, 1, 1) end
	end,
}

-- Sea: strips of water thrown off the blade, on springs, that overshoot, fall and pour out on the ground.
type Drop = { p: Vector3, v: Vector3, born: number, landed: boolean }

-- The water that runs on along the ground: a flat card, twice as long as wide, foam only at its front.
-- shape (optional): one torn patch of several, { Long, Wide = shares of the card's length and of its half width, Seconds, Slide, Film }
local function groundCard(row: any, at: Vector3, heading: Vector3, foam: Color3, shape: any?)
	local card = row.Card
	local flat = heading * Vector3.new(1, 0, 1)
	if host.level() < card.From or flat.Magnitude < 1e-3 or not claim(card) then return end
	flat = flat.Unit
	local long, wide = if shape then shape.Long else 1, if shape then shape.Wide else 1
	local seconds, slide = if shape then shape.Seconds else card.Seconds, if shape then shape.Slide else card.Slide
	local film = if shape and not shape.Film then nil else takeLink(image("StrikeGlow"), card.Film, 0, 0, 1)
	local foamAlpha = if card.FoamNight and isNight() then card.FoamNight else card.FoamAlpha
	local lace = takeLink(image("SeaStrikeFoam"), foam, 0, 0.05, 1)
	local side = flat:Cross(UP)
	local t0 = os.clock()
	host.run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			local eased = 1 - (1 - u) * (1 - u)
			local length = lerp(card.Length[1], card.Length[2], eased) * long
			local back = at + flat * (slide * eased) + UP * card.Lift
			for _, link in if film then { film, lace } else { lace } do
				-- not facing the camera, a beam is as wide as its attachments' Y axis is long: across the ground
				link.a0.WorldCFrame = CFrame.fromMatrix(back, flat, side)
				link.a1.WorldCFrame = CFrame.fromMatrix(back + flat * length, flat, side)
				link.beam.FaceCamera = false
				link.beam.Width0, link.beam.Width1 = length / 2 * wide, length / 2 * wide
				link.beam.Transparency = NumberSequence.new(lerp(if link == film then card.FilmAlpha else foamAlpha, 1, u * u))
				link.beam.Enabled = true
			end
			return true
		end,
		done = function()
			if film then giveLink(film) end
			giveLink(lace)
			release(card)
		end,
	})
end

elements.Sea = {
	start = function(s: Swing)
		local row = s.row
		if not claim(row) then return end
		local q = host.level()
		local night = isNight()
		local body = if night then dim(row.Water, row.NightBody) else row.Water
		local foam = if night then dim(row.Foam, row.NightEdge) else row.Foam
		local texture = image("SeaStrikeWater")
		local floor = host.ray(s.points[1] or s.body:GetPivot().Position, -UP * 14, { s.body, host.folder() })
		local floorY = if floor then floor.Position.Y + 0.08 else -math.huge
		local heading = s.body:GetPivot().LookVector * Vector3.new(1, 0, 1)
		heading = if heading.Magnitude > 1e-3 then heading.Unit else Vector3.zero
		local strands: { any } = {}
		for i = 1, row.Count[q] do
			local spec = row.Strands[i]
			local strand = { spec = spec, drops = {} :: { Drop }, water = {} :: { Link }, foam = {} :: { Link }, streaks = {} :: { { Link } }, poured = 0 }
			for _ = 1, row.Points[q] - 1 do
				local link = takeLink(texture, body, 0, 0.1, 6)
				link.beam.TextureSpeed = spec.Scroll
				link.beam:SetTextureOffset(spec.From)
				table.insert(strand.water, link)
				if q >= row.FoamFrom and i == 1 then -- one white lip for the whole body of water: a line round each strip reads as claws
					local lip = takeLink(texture, foam, 0.2, 0.25, 6)
					lip.beam.TextureSpeed = spec.Scroll * 1.4
					lip.beam:SetTextureOffset((spec.From + 0.5) % 1)
					table.insert(strand.foam, lip)
				end
			end
			if i == 1 and q >= row.Streaks.From then
				for k in row.Streaks.Lines do
					local links: { Link } = {}
					for _ = 1, row.Points[q] - 1 do
						local link = takeLink(image("StrikeGlow"), if night then dim(row.Streaks.Color, row.NightBody) else row.Streaks.Color, 0.1, 0.2, 6)
						table.insert(links, link)
					end
					strand.streaks[k] = links
				end
			end
			table.insert(strands, strand)
		end
		s.water = strands
		local t0 = os.clock()
		host.run({
			step = function(now: number, dt: number): boolean
				local t = now - t0
				if s.done and now - s.ended >= row.Life then return false end
				if not s.done and t > 2 then return false end -- a swing whose end never came
				local h = math.min(dt, MAX_DT)
				local fade = if s.done then smooth(row.Life * 0.55, row.Life, now - s.ended) else 0
				local lead: { Vector3 }? = nil
				for _, strand in strands do
					local drops: { Drop } = strand.drops
					local positions: { Vector3 } = {}
					for i, d in drops do
						if not d.landed then
							local a, b = drops[i - 1], drops[i + 1]
							local pull = Vector3.zero
							for _, other in { a, b } do
								if other then
									local gap = other.p - d.p
									if gap.Magnitude > row.Rest then pull += gap.Unit * (gap.Magnitude - row.Rest) * row.Spring end
								end
							end
							if now - d.born > row.FallAfter then pull -= UP * row.Gravity end
							-- the water leaves the cut: it is thrown on the way the fighter faces, past the one who is hit
							if now - d.born < row.PushFor then pull += heading * row.Push end
							d.v = (d.v + pull * h) * math.exp(-strand.spec.Drag * h * 0.5)
							d.p += d.v * h
							if d.p.Y <= floorY then
								d.p = Vector3.new(d.p.X, floorY, d.p.Z)
								d.landed = true
								-- only where the water is seen pouring in: a crown at the fighter's own feet belongs to nothing
								if strand.poured < row.Pours and (d.p - s.body:GetPivot().Position):Dot(heading) > row.PourFrom then
									strand.poured += 1
									burst(row, { "Crown" }, d.p + UP * 0.05, (UP + heading * 0.7).Unit, Vector3.zero, strand.spec.Share, 1)
									if strand == strands[1] then groundCard(row, d.p, heading, foam) end
								end
							end
						end
						positions[i] = d.p + UP * strand.spec.Side
					end
					if not lead then
						lead = positions
					elseif #lead >= 2 and #positions >= 2 then
						for i, p in positions do
							local share = (i - 1) / (#positions - 1)
							local on = share * (#lead - 1) + 1
							local k = math.min(math.floor(on), #lead - 1)
							positions[i] = lead[k]:Lerp(lead[k + 1], on - k):Lerp(p, smooth(0, row.Part, share))
						end
					end
					if #positions >= 2 then
						local width = row.Width * strand.spec.Share * lerp(0.8, 1.25, s.strength)
						-- thin at the tail, full in the middle, and the tail lets go first
						local function shape(p: number): number return width * (0.05 + 0.95 * math.sin(math.pi * math.clamp(p * 0.98 + 0.01, 0, 1))) end
						-- and water lying on the ground is drawn by the card and the crown, not by the band: a band there reads as a slab
						local function gone(p: number): number
							local at = positions[math.floor(p * (#positions - 1) + 1.5)]
							local air = smooth(floorY + 0.1, floorY + row.Foot, at.Y - UP.Y * strand.spec.Side)
							return 1 - (1 - row.Clear) * air * (1 - math.clamp(fade * 1.7 - p * 0.7, 0, 1))
						end
						lay(strand.water, positions, true, shape, gone)
						-- the foam runs along the water's outer edge, away from the one who struck: down the middle it reads as a painted line
						local camera = workspace.CurrentCamera
						local middle = s.body:GetPivot().Position
						local function beside(out: number): { Vector3 }
							local line: { Vector3 } = {}
							for i, p in positions do
								local run = (positions[i + 1] or p) - (positions[i - 1] or p)
								local across = if camera then run:Cross(camera.CFrame.Position - p) else Vector3.zero
								if across.Magnitude > 1e-3 then
									across = across.Unit
									if across:Dot(p - middle) < 0 then across = -across end
									p += across * (shape((i - 1) / (#positions - 1)) * out)
								end
								line[i] = p
							end
							return line
						end
						for k, links in strand.streaks do
							local line = row.Streaks.Lines[k]
							lay(links, beside(line.Out), true, function(p: number): number return shape(p) * line.Share end, function(p: number): number return 1 - (1 - gone(p)) * (1 - row.Streaks.Alpha) end)
						end
						if #strand.foam > 0 then lay(strand.foam, beside(row.EdgeOut), true, function(p: number): number return shape(p) * row.EdgeShare end, function(p: number): number return 1 - (1 - gone(p)) * row.EdgeAlpha end) end
					end
				end
				return true
			end,
			done = function()
				for _, strand in strands do
					giveAll(strand.water)
					giveAll(strand.foam)
					for _, links in strand.streaks do giveAll(links) end
				end
				s.water = nil
				release(row)
			end,
		})
	end,
	feed = function(s: Swing, _: Vector3)
		if not s.water then return end
		local row = s.row
		local n = row.Points[host.level()]
		local now = os.clock()
		for _, strand in s.water do
			local drops: { Drop } = strand.drops
			local last = drops[#drops]
			local from = s.points[math.max(1, #s.points - math.floor(strand.spec.Delay * 60 + 0.5))] -- a late strand trails the blade
			-- spread the points over the whole cut
			if #drops < n and (not last or (from - last.p).Magnitude > row.Gap) then
				local v = s.velocity * row.Carry
				if v.Magnitude > row.MaxSpeed then v = v.Unit * row.MaxSpeed end
				-- the end of a swing comes back toward the fighter: the water does not
				local facing = s.body:GetPivot().LookVector
				local back = v:Dot(facing)
				if back < 0 then v -= facing * (back * row.NoReturn) end
				table.insert(drops, { p = from, v = v, born = now, landed = false })
			end
		end
	end,
}

-- Holy: the cut hangs still (StrikeFX, row.Cut.Still) and gives its light over to parallel shafts on the one hit.
elements.Holy = {
	hit = function(_: Swing?, row: any, info: HitInfo)
		local root = rootOf(info.target)
		local camera = workspace.CurrentCamera
		if not root or not camera or not claim(row) then return end
		local ground = host.ray(root.Position, -UP * 10, { info.target, host.folder() })
		local foot = if ground then ground.Position else root.Position - UP * 3
		local look = (foot - camera.CFrame.Position) * Vector3.new(1, 0, 1)
		look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
		local side = look:Cross(UP)
		local lean, power = math.rad(row.Lean), if isNight() then row.Power.Night else row.Power.Day
		local axis = UP * math.cos(lean) + side * math.sin(lean)
		local texture = image("HolyStrikeShaft")
		local shafts: { any } = {}
		for i = 1, row.Count[host.level()] do
			local spec = row.Shafts[i]
			local link = takeLink(texture, if isNight() then row.Cut.Body else row.Shaft, if isNight() then row.Glow.Night else row.Glow.Day, 0, 12)
			local base = foot + side * spec.Side + look * 0.5
			link.a0.WorldPosition, link.a1.WorldPosition = base, base + axis * spec.Height
			link.beam.Width0, link.beam.Width1 = spec.Width, spec.Width
			table.insert(shafts, { link = link, spec = spec })
		end
		shine(row, function(): Vector3? return info.position end, true)
		local t0 = os.clock()
		local moted = false
		host.run({
			step = function(now: number): boolean
				local t = now - t0
				if t >= row.Release + row.ReleaseTime then return false end
				if t < row.Start then return true end
				if not moted then
					moted = true
					for _, way in { -1, 1 } do burst(row, { "Mote" }, foot + side * (way * row.MoteSide), UP, Vector3.zero, 0.5, 1) end
				end
				local swell = smooth(row.Start, row.Start + row.Swell, t)
				for _, shaft in shafts do
					local H = shaft.spec.Height
					local edge = lerp(-row.Edge, H + 0.01, smooth(row.Release, row.Release + row.ReleaseTime, t))
					local keys: { NumberSequenceKeypoint } = {}
					for k = 0, 8 do
						local y = H * k / 8
						local light = smooth(0, 1.5, y + 0.4) * (1 - smooth(H * row.Top, H, y)) * smooth(edge, edge + row.Edge, y)
						keys[k + 1] = NumberSequenceKeypoint.new(k / 8, 1 - math.min(light * swell * shaft.spec.Strength * power, 1))
					end
					shaft.link.beam.Transparency = NumberSequence.new(keys)
					shaft.link.beam.Enabled = true
				end
				return true
			end,
			done = function()
				for _, shaft in shafts do giveLink(shaft.link) end
				release(row)
			end,
		})
	end,
}

-- Blood: each hit throws a splash of liquid out behind the victim; it hangs and flows, then is gathered above the victim's head
-- and runs into the blade once the combo ends (a finisher), or fades when it is broken off. The splash is a skinned mesh (made by
-- models/strikefx/blood_splash.py) with a thin glowing shell round it; its joints are placed one by one.
type Skin = { part: MeshPart, bones: { Bone }, turn: { CFrame } } -- turn = each bone's own rotation in the mesh as imported
type Joint = { finger: number, at: number, rest: Vector3, frame: CFrame, seed: number } -- at = 0 at the root, 1 at a finger's head
type Shape = { joints: { Joint }, body: MeshPart, glow: MeshPart? }
local shapes: { [string]: Shape } = {}
local skinPools: { [MeshPart]: any } = {}

-- A frame whose X runs along `run`, its Y as near `up` as it can be.
local function facing(at: Vector3, run: Vector3, up: Vector3): CFrame
	local x = if run.Magnitude > 1e-3 then run.Unit else Vector3.xAxis
	local y = up - x * up:Dot(x)
	if y.Magnitude < 0.05 then y = if math.abs(x.X) < 0.9 then Vector3.xAxis - x * x.X else Vector3.zAxis - x * x.Z end
	return CFrame.fromMatrix(at, x, y.Unit)
end

-- The joints before and after a joint on its finger (Root is joint 1, then three for each finger).
local function neighbours(k: number): (number, number)
	if k == 1 then return 1, 1 end
	local first = (k - 2) % 3 == 0
	return if first then 1 else k - 1, if (k - 2) % 3 == 2 then k else k + 1
end

local function bonesOf(part: Instance): { Bone }
	local found: { Bone } = {}
	for _, child in part:GetDescendants() do
		if child:IsA("Bone") then
			local finger, step = string.match(child.Name, "^F(%d+)_(%d+)$")
			if child.Name == "Root" then found[1] = child elseif finger and step then found[2 + (tonumber(finger) :: number - 1) * 3 + (tonumber(step) :: number - 1)] = child end
		end
	end
	return found
end

-- What a splash looks like at rest, read once from its imported mesh; nil while the mesh is not in the place.
local function shapeOf(name: string): Shape?
	if shapes[name] then return shapes[name] end
	local folder = ReplicatedStorage:FindFirstChild(CFG.Crescent.Folder)
	local body, glow = folder and folder:FindFirstChild(name), folder and folder:FindFirstChild(name .. "Glow")
	if not (body and body:IsA("MeshPart")) then return nil end
	local bones = bonesOf(body)
	if #bones < 4 or (#bones - 1) % 3 ~= 0 then return nil end
	local at: { Vector3 } = {}
	for k, bone in bones do at[k] = body.CFrame:ToObjectSpace(bone.WorldCFrame).Position end
	local joints: { Joint } = {}
	for k in bones do
		local a, b = neighbours(k)
		joints[k] = {
			finger = if k == 1 then 0 else (k - 2) // 3 + 1, at = if k == 1 then 0 else ((k - 2) % 3 + 1) / 3, rest = at[k] - at[1],
			frame = facing(Vector3.zero, if k == 1 then Vector3.xAxis else at[b] - at[a], UP), seed = (k * 7.31) % 40,
		}
	end
	local shape: Shape = { joints = joints, body = body, glow = if glow and glow:IsA("MeshPart") then glow else nil }
	shapes[name] = shape
	return shape
end

local function takeSkin(template: MeshPart, colour: Color3, material: Enum.Material, shine: number, read: ((part: Instance) -> { Bone })?): Skin
	local bonesIn = read or bonesOf
	local pool = skinPools[template]
	if not pool then
		pool = ObjectPool.new(function(): Instance
			local part = template:Clone()
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			return part
		end, 6)
		skinPools[template] = pool
	end
	local part = pool:take() :: MeshPart
	part.Color = colour
	part.Material = material
	part.Reflectance = shine
	part.Parent = holderPart()
	local bones, turn = bonesIn(part), {}
	for k, bone in bonesIn(template) do turn[k] = template.CFrame:ToObjectSpace(bone.WorldCFrame).Rotation end
	return { part = part, bones = bones, turn = turn }
end

local function giveSkin(template: MeshPart, skin: Skin)
	local pool = skinPools[template]
	if pool then pool:give(skin.part) else skin.part:Destroy() end
end

-- Where a blood strike's liquid goes home to: the blade's tip while it is held up, else the hilt (marks the combat client keeps on
-- the blade), else the attacker. Nil once the attacker is gone.
local function homeOf(attacker: Model?): Vector3?
	if not attacker or not attacker:IsDescendantOf(workspace) then return nil end
	local tip, hilt = attacker:FindFirstChild("TrailTip", true), attacker:FindFirstChild("TrailBase", true)
	if tip and hilt and tip:IsA("Attachment") and hilt:IsA("Attachment") then
		local a, b = tip.WorldPosition, hilt.WorldPosition
		return if a.Y > b.Y + 1 then a else b
	end
	local root = rootOf(attacker)
	return if root then root.Position + UP * 1.5 else nil
end

-- The point above and behind the victim's head where the liquid gathers before it goes home.
local function gatherAt(row: any, target: Model, attacker: Model?, fallback: Vector3): Vector3
	local root, from = rootOf(target), rootOf(attacker)
	local at = if root then root.Position else fallback
	local away = if from then (at - from.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	return at + UP * row.Return.Over + (if away.Magnitude > 1e-3 then away.Unit else Vector3.zero) * row.Return.Behind
end

-- The thin stream from the point above the victim's head to the blade: strands wound round each other.
-- It follows the victim: a finisher knocks them back while their liquid gathers.
local function stream(row: any, target: Model, attacker: Model?, hitAt: Vector3, startsAt: number, waves: number)
	local cfg = row.Return.Stream
	local strands: { { Link } } = {}
	for k = 1, cfg.Strands[host.level()] do
		strands[k] = {}
		for i = 1, cfg.Points - 1 do
			local link = takeLink(image("BloodStrikeSplash"), if k == 1 then row.Body else row.Body:Lerp(row.Edge, 0.3), 0, 0.1 * k, 4)
			link.beam.TextureSpeed = cfg.Scroll
			link.beam.TextureLength = 0.5 -- one strand of the image runs over two links
			link.beam:SetTextureOffset(((i + k) % 2) * 0.5)
			strands[k][i] = link
		end
	end
	local tailAt = cfg.Tail + row.Return.Next * waves
	local from = gatherAt(row, target, attacker, hitAt)
	host.run({
		step = function(now: number): boolean
			local t = now - startsAt
			if t < cfg.From then return true end
			local home = homeOf(attacker)
			if t >= tailAt + cfg.TailRun or not home then return false end
			local front = (t - cfg.From) / cfg.Run * (1 + cfg.Soft)
			local tail = (t - tailAt) / cfg.TailRun * (1 + cfg.Soft)
			-- level with the gathering point until it is above the blade, then down to it
			if rootOf(target) then from = gatherAt(row, target, attacker, hitAt) end
			local hand = rootOf(attacker)
			local bend = Vector3.new(home.X, math.max(from.Y, home.Y) + cfg.Lift, home.Z) + (if hand then hand.CFrame.LookVector:Cross(UP) * cfg.Bow else Vector3.zero)
			local run = home - from
			local side = run:Cross(UP)
			side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
			for k, links in strands do
				local points: { Vector3 } = {}
				for i = 1, cfg.Points do
					local u = (i - 1) / (cfg.Points - 1)
					local p = from:Lerp(bend, u):Lerp(bend:Lerp(home, u), u)
					local turn = u * cfg.Turns * 2 * math.pi - now * cfg.Spin + k * math.pi
					local along = (bend - from):Lerp(home - bend, u)
					local up = side:Cross(along)
					up = if up.Magnitude > 1e-3 then up.Unit else UP
					points[i] = p + (side * math.cos(turn) + up * math.sin(turn)) * (cfg.Twist * (1 - 0.8 * u))
				end
				lay(links, points, true, function(u: number): number return lerp(cfg.Width[1], cfg.Width[2], u) end, function(u: number): number
					return 1 - math.clamp((front - u) / cfg.Soft, 0, 1) * (1 - math.clamp((tail - u) / cfg.Soft, 0, 1))
				end)
			end
			return true
		end,
		done = function()
			for _, links in strands do giveAll(links) end
		end,
	})
end

local function combo(target: Model, attacker: Model?): { any }
	local list = {}
	for _, sp in splashes do
		if sp.target == target and sp.attacker == attacker and not sp.backAt then table.insert(list, sp) end
	end
	return list
end

local turnOf = 0 -- the splash shapes take turns, and each second one is mirrored, so no two in a row are alike
elements.Blood = {
	hit = function(_: Swing?, row: any, info: HitInfo)
		local now = os.clock()
		local q = host.level()
		local root = rootOf(info.target)
		if not root then return end
		-- a new hit keeps the older liquid in the air a while longer, and knocks it
		local older = combo(info.target, info.attacker)
		for _, sp in older do
			sp.last = now
			sp.knock = now
		end
		if info.finisher then
			for i, sp in older do sp.backAt = now + row.Return.After + row.Return.Next * i end
			stream(row, info.target, info.attacker, info.position, now + row.Return.After, #older)
		end
		turnOf += 1
		local shape = shapeOf(row.Shapes[turnOf % #row.Shapes + 1])
		if not shape then return end
		local mine = 0
		for _, sp in splashes do if sp.target == info.target then mine += 1 end end
		if mine >= row.PerVictim[q] or not claim(row) then return end

		local own = player ~= nil and info.target == player.Character
		local size = (if own then row.Own.Size else 1) * lerp(row.Reach[1], row.Reach[2], info.strength)
		local clear = if own then row.Own.Alpha else 0
		local from = rootOf(info.attacker)
		local away = (if from then root.Position - from.Position else root.CFrame.LookVector) * Vector3.new(1, 0, 1)
		away = if away.Magnitude > 1e-3 then away.Unit else Vector3.zAxis
		-- the cut's own line: how the blade crossed the body
		local cut = info.blow - away * info.blow:Dot(away)
		cut = if cut.Magnitude > 0.2 then cut.Unit else away:Cross(UP)
		local up = cut:Cross(away)
		if up.Y < -0.2 then cut, up = -cut, -up end -- its liquid lifts, whichever way the blade went
		local start = info.position + away * row.Out
		local night = isNight()
		local body = takeSkin(shape.body, row.Body, row.Material, row.Shine)
		local glow = if q >= row.GlowFrom and shape.glow then takeSkin(shape.glow, row.Edge, Enum.Material.Neon, 0) else nil
		local glowAlpha = if night then row.Glow.Night else row.Glow.Day
		local skins = if glow then { body, glow } else { body }
		local joints = shape.joints
		local centre = start + away * (2.5 * size) + UP * size
		for _, skin in skins do skin.part.CFrame = CFrame.new(centre) end -- the engine culls a mesh by its part's box
		local loose = own -- drops come off once, not on the victim's own screen

		local splash = { target = info.target, attacker = info.attacker, last = now, knock = -math.huge, backAt = if info.finisher then now + row.Return.After else nil :: number? }
		table.insert(splashes, splash)
		local over: Vector3? = nil
		local fingers = (#joints - 1) / 3
		host.run({
			step = function(t: number): boolean
				local age = t - now
				local back = if splash.backAt then t - splash.backAt else -1
				local fade = 0
				if not splash.backAt then
					fade = math.max(smooth(row.Life, row.Life + row.Fade, t - splash.last), smooth(row.Longest, row.Longest + row.Fade, age))
				end
				if back > 0 and (not over or rootOf(splash.target)) then over = gatherAt(row, splash.target, splash.attacker, info.position) end
				if back > 0 and not homeOf(splash.attacker) then fade = smooth(0, row.Fade, back) end
				if fade >= 1 then return false end
				local thrown = 1 - math.exp(-row.Throw * age)
				local flow = smooth(0.05, 0.5, age) * row.Sway
				local knocked = t - splash.knock
				local ripple = if knocked < 1.2 then math.exp(-4.5 * knocked) * math.sin(knocked * 13) * row.Ripple else 0
				local creep = 1 + row.Creep * math.min(age, 2) -- it never quite stops
				local at: { Vector3 } = {}
				local drawn = 1
				for k, joint in joints do
					local w, rest = joint.at, joint.rest
					local p = start + (away * rest.X + up * rest.Y + cut * rest.Z) * (size * thrown * creep) + UP * ((row.Lift * rest.X + 0.5 * w * w) * size * thrown)
					local r = t * row.SwayRate + joint.finger * 2.4
					p += Vector3.new(math.sin(r - w * 2.2), 1.2 * math.sin(r * 0.85 - w * 3 + 1), math.sin(r * 1.1 - w * 2 + 4)) * (flow * (0.2 + 0.8 * w))
					local out = p - centre
					if out.Magnitude > 1e-3 then p += out.Unit * ripple end
					if over then
						-- what is nearest the way over goes first and pulls the fingers after it, one a little later than the next
						local wait = row.Return.Stagger * (0.92 * w + (if joint.finger > 0 then 0.08 * (joint.finger - 1) / math.max(1, fingers - 1) else 0))
						local u = math.clamp((back - wait) / row.Return.Time, 0, 1)
						drawn = math.min(drawn, u)
						u = u ^ 1.7
						p = p:Lerp(over + away * 1.2, u):Lerp((over + away * 1.2):Lerp(over, u), u)
					else
						drawn = 0
					end
					at[k] = p
				end
				if not loose and age >= row.SplitAt then
					loose = true
					for k, joint in joints do
						if joint.at == 1 then burst(row, { "Drop" }, at[k], (at[k] - start).Unit, Vector3.zero, 1 / fingers, 1) end
					end
				end
				local alpha = 1 - smooth(0, 0.04, age) * (1 - fade) * (1 - clear) * (1 - smooth(0.25, 0.75, drawn))
				for k, joint in joints do
					local a, b = neighbours(k)
					local frame = facing(at[k], if k == 1 then at[2 + 3 * (fingers // 2)] - at[1] else at[b] - at[a], up)
					local turned = frame * joint.frame:Inverse()
					for _, skin in skins do skin.bones[k].WorldCFrame = turned * skin.turn[k] end
				end
				body.part.Transparency = alpha
				if glow then glow.part.Transparency = 1 - (1 - alpha) * (1 - glowAlpha) * (1 - smooth(row.Return.Time * 0.7, row.Return.Time * 1.4, back)) end
				return drawn < 1
			end,
			done = function()
				giveSkin(shape.body, body)
				if glow then giveSkin(shape.glow :: MeshPart, glow) end
				local index = table.find(splashes, splash)
				if index then table.remove(splashes, index) end
				release(row)
			end,
		})
	end,
}

---------------------------------------------------------------------------
-- The strikes drawn as whole combos: StrikeCombos adds its elements and uses the pieces above
---------------------------------------------------------------------------
local function pieces(): any
	return {
		host = host, lay = lay, takeLink = takeLink, giveAll = giveAll, burst = burst, shine = shine, claim = claim, release = release, image = image, isNight = isNight,
		rootOf = rootOf, homeOf = homeOf, broken = broken, groundCard = groundCard, takeSkin = takeSkin, giveSkin = giveSkin, pool = ObjectPool.new,
		uploaded = function(name: string): boolean return (ASSETS[name] or 0) > 0 end,
		assets = function(): Instance return ReplicatedStorage:FindFirstChild(CFG.Crescent.Folder) or ReplicatedStorage end,
		isMe = function(body: Model): boolean return player ~= nil and body == player.Character end,
	}
end

-- The same tools for effects that are no sword strike but must look like the schools (BreathFX). After init.
function StrikeSchools.lend(): any
	assert(host, "StrikeFX.start() comes first")
	return pieces()
end

---------------------------------------------------------------------------
-- What StrikeFX calls
---------------------------------------------------------------------------
-- Draws every image and blood mesh once, so that the first strike with a school already looks right.
local function warmUp()
	-- An image is only fetched when something first draws it, in a sharpness that fits its size on the screen; until then a beam
	-- is a flat slab and a flame does not show at all (seen in Studio Dec 22; PreloadAsync alone, or drawing them hair-thin, did
	-- not help, nor did one second per image). So all images hang side by side ahead of the camera, large and all but clear. This
	-- waits for a character in the world: behind the title menu the world itself is still loading.
	local camera = workspace.CurrentCamera
	local warm: { Link } = {}
	for _, name in WARM do
		local texture = image(name)
		if texture then table.insert(warm, takeLink(texture, Color3.new(1, 1, 1), 0, 0, 1)) end
	end
	-- the same for the blood splash: its first one showed the thin shell without the liquid
	local skins: { { template: MeshPart, skin: Skin } } = {}
	for _, name in ROWS.blood.Shapes do
		local shape = shapeOf(name)
		if shape then
			for _, template in { shape.body, shape.glow } do
				table.insert(skins, { template = template, skin = takeSkin(template, Color3.new(), Enum.Material.SmoothPlastic, 0) })
			end
		end
	end
	for _, template in StrikeCombos.warm(COMBO) do
		table.insert(skins, { template = template, skin = takeSkin(template, Color3.new(), Enum.Material.SmoothPlastic, 0) })
	end
	local t0 = os.clock()
	host.run({
		step = function(now: number): boolean
			camera = workspace.CurrentCamera
			if camera then
				local rows = math.ceil(#warm / WARM_COLUMNS)
				for i, link in warm do
					local x = ((i - 1) % WARM_COLUMNS - (WARM_COLUMNS - 1) / 2) * WARM_SIZE
					local y = (math.floor((i - 1) / WARM_COLUMNS) - (rows - 1) / 2) * WARM_SIZE
					link.a0.WorldPosition = camera.CFrame * Vector3.new(x, y - WARM_SIZE / 2, -7)
					link.a1.WorldPosition = camera.CFrame * Vector3.new(x, y + WARM_SIZE / 2, -7)
					link.beam.Width0, link.beam.Width1 = WARM_SIZE, WARM_SIZE
					link.beam.Transparency = NumberSequence.new(WARM_CLEAR)
					link.beam.Enabled = true
				end
				for _, entry in skins do
					entry.skin.part.CFrame = camera.CFrame * CFrame.new(0, 0, -40)
					entry.skin.part.Transparency = 0.98
				end
			end
			return now - t0 < WARM_SECONDS
		end,
		done = function()
			giveAll(warm)
			for _, entry in skins do giveSkin(entry.template, entry.skin) end
		end,
	})
end

function StrikeSchools.init(lent: Host)
	host = lent
	StrikeCombos.install(pieces(), elements)
	local last = -math.huge
	player.CharacterAdded:Connect(function(body)
		if os.clock() - last < WARM_AGAIN then return end
		last = os.clock()
		task.delay(WARM_AFTER, function()
			if body.Parent then warmUp() end
		end)
	end)
end

-- The school row a body strikes with, or nil for a plain strike.
function StrikeSchools.rowOf(body: Model?): any
	local id = body and body:GetAttribute(DATA.Attribute)
	if type(id) ~= "string" then return nil end
	local look = workspace:GetAttribute(DATA.LookAttribute) or (if DATA.Waiting[id] then "classic" else DATA.Look)
	local heavy, combo = COMBO[id .. "Heavy"], COMBO[id]
	if heavy and look == "heavy" and StrikeCombos.ready(heavy) then return heavy end
	if combo and look ~= "classic" and StrikeCombos.ready(combo) then return combo end
	return ROWS[id]
end

-- A swing starts. Plain strikes get a record too: the flash gate counts one flash per swing.
function StrikeSchools.begin(body: Model?, strength: number, tip: Vector3): Swing?
	if not body then return nil end
	local row = StrikeSchools.rowOf(body)
	local swing: Swing = {
		row = row, body = body, strength = strength, points = {}, last = nil, velocity = Vector3.zero, travelled = 0,
		near = row ~= nil and near(tip), done = false, ended = os.clock(), spent = false, claimed = false, water = nil, struck = nil, struckAt = 0,
	}
	flashedAt[body] = nil
	swings[body] = swing
	if swing.near then
		table.insert(swing.points, tip)
		local element = elements[row.Element]
		if element.start then element.start(swing) end
	end
	return swing
end

-- The blade moved: called once a frame while it cuts.
function StrikeSchools.feed(s: Swing, tip: Vector3, base: Vector3, dt: number)
	if not s.near then return end
	local at = base:Lerp(tip, s.row.Along or 1)
	local last = s.last
	if last then
		s.velocity = (at - last) / math.max(dt, 1e-3)
		s.travelled += (at - last).Magnitude
	end
	s.last = at
	table.insert(s.points, at)
	local element = elements[s.row.Element]
	if element.feed then element.feed(s, at, base) end
end

function StrikeSchools.finish(s: Swing)
	if s.done then return end
	s.done = true
	s.ended = os.clock()
	if not s.near then return end
	local element = elements[s.row.Element]
	if element.stop then element.stop(s) end
end

-- A strike landed. First: true when StrikeFX must leave the plain blood drops out (magic never draws them; blood does only while
-- its meshes are missing). Second: true when the school has its own mark for the hit, so no star is drawn.
function StrikeSchools.hit(attacker: Model?, target: Model, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean): (boolean, boolean)
	local row = StrikeSchools.rowOf(attacker)
	if not row or not near(position) then return false, false end
	local s = attacker and swings[attacker]
	if s and (s.row ~= row or (s.done and os.clock() - s.ended > DATA.Remember)) then s = nil end
	local element = elements[row.Element]
	if element.hit then
		element.hit(s, row, { target = target, attacker = attacker, position = position, blow = blow, strength = strength, finisher = finisher, bright = bright })
	end
	return row.Element ~= "Blood" or shapeOf(row.Shapes[1]) ~= nil, row.OwnHit == true
end

function StrikeSchools.stats(): { elements: { [string]: number }, lights: number, splashes: number }
	return { elements = table.clone(alive), lights = lightsAlive, splashes = #splashes }
end

-- After StrikeFX has ended every running effect (their done() gives everything back).
function StrikeSchools.stop()
	StrikeCombos.stop()
	beamPool:destroy()
	for _, pool in skinPools do pool:destroy() end
	table.clear(skinPools)
	table.clear(shapes)
	if holder then holder:Destroy() end
	holder = nil
	table.clear(nodes)
	table.clear(swings)
	table.clear(flashTimes)
	table.clear(alive)
	lightsAlive = 0
	nextNode = 0
end

return StrikeSchools
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeFX', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the look of strikes (client): the ink stroke each blade draws (its own swing trail, restyled), the crescent that flies off
-- the real arc, the contact stack where a hit lands, blood thrown by a hit, cracks where a body is driven into a wall or the floor.
-- Dependencies: StrikeData, StrikeSchools (fire, storm, sea, holy, blood on top of the white strike), ObjectPool, LimbData, GrassSystem (optional, wind lays the grass); the combat client's swing trails (SwingTrail) and CombatRemote "Hit".
-- Public: StrikeFX.start(), .stop(), .stats(), .crack(position, normal, colour?, material?), .blood(target, attacker, region?, kind). Asset ids and numbers: StrikeData.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CFG = require(ReplicatedStorage:WaitForChild("StrikeData"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local Schools = require(ReplicatedStorage:WaitForChild("StrikeSchools"))
local LimbData = require(ReplicatedStorage:WaitForChild("LimbData")) :: any

local WIND, BLOOD, CRACK, DEBRIS = CFG.Wind, CFG.Blood, CFG.Crack, CFG.Debris
local ASSETS, TRAIL, CRES, CONTACT, COLORS, RIB, CUT = CFG.Assets, CFG.Trail, CFG.Crescent, CFG.Contact, CFG.Colors, CFG.Ribbon, CFG.Cut
local UP = Vector3.yAxis
-- the combat's own knowledge of a swing between two frames; a place without it gets the guess in `follow`
local swingWay = (function(): any
	local module = ReplicatedStorage:FindFirstChild("SwingWay")
	return if module then require(module) :: any else nil
end)()
local TAU = math.pi * 2

local StrikeFX = {}

type Effect = { step: (now: number, dt: number) -> boolean, done: () -> () }
-- Everything a blade did while its trail was on, and which part of that is the cut (follow, below).
-- speeds = of every step between two points; first, last = the cut's points; over = it has ended, and what follows is not
-- drawn; round = how level the blade circled at its fastest moment (levelOf); waited = seconds since it last moved;
-- least = the speed a cut of this move must reach, 0 = not known
type Path = { tips: { Vector3 }, bases: { Vector3 }, speeds: { number }, first: number, last: number, over: boolean, round: number, waited: number, least: number }
-- frame = the move's frame at the last point (SwingWay), seen = the blade on the last frame before the cut began; tips, bases = the cut so far; fed = the last point of the path the school has been told about
type Sampling = { trail: Trail, a0: Attachment, a1: Attachment, root: BasePart?, path: Path, tips: { Vector3 }, bases: { Vector3 }, fed: number, frame: number?, held: number?, seen: { frame: number, tip: Vector3, base: Vector3 }?, body: Model?, life: number, colours: Colours, ribbon: Ribbon?, school: Schools.Swing? }
type Ribbon = { body: { Beam }, rim: { Beam }, inner: { Attachment }, outer: { Attachment }, edge: { Attachment }, grain: number } -- grain = where a burning cut opens first
type Swing = { tip: Vector3, base: Vector3, dir: Vector3?, thrust: boolean, at: number }
type Colours = { body: Color3, rim: Color3, cut: any } -- cut = the school's Cut table, nil for a plain strike
type Slot = { hit: Attachment, ground: Attachment, emitters: { [string]: ParticleEmitter } }

local player = Players.LocalPlayer
local effects: { Effect } = {}
local sampling: { [Trail]: Sampling } = {}
local hooked: { [Trail]: RBXScriptConnection } = {}
local connections: { RBXScriptConnection } = {}
local stepConnection: RBXScriptConnection? = nil
local started = false
local folder: Folder? = nil
local windAlive, dropsAlive = 0, 0
local splats: { { part: Part, born: number } } = {}
local cracks: { { parts: { Part }, born: number, retire: boolean } } = {}
local grass: any = nil
local lastSwing: { [Model]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local meshPools: { [string]: any } = {}
local slots: { Slot } = {}
local nextSlot = 0
local holder: Part? = nil
local ribbonHolder: Part? = nil
local freeRibbons: { Ribbon } = {}
local ribbonsAlive = 0
local hideTrail: (trail: Trail) -> ()
local flashes: { Highlight } = {}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function level(): number
	local value = player and player:GetAttribute("Quality")
	if typeof(value) == "number" then return math.clamp(math.floor(value), 0, 3) end
	return 3
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function pick(range: { number }, rng: Random?): number
	local u = if rng then rng:NextNumber() else math.random()
	return range[1] + (range[2] - range[1]) * u
end

local function fxFolder(): Folder
	if folder and folder.Parent then return folder end
	local f = Instance.new("Folder")
	f.Name = "StrikeFX"
	f.Parent = workspace
	folder = f
	return f
end

local function tooFar(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return not camera or (camera.CFrame.Position - position).Magnitude > CFG.Range
end

local function plain(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.Locked = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local blockPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeBlock"
	plain(part)
	return part
end, 160)

local ballPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeDrop"
	part.Shape = Enum.PartType.Ball
	plain(part)
	return part
end, 80)

local discPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeDisc"
	part.Shape = Enum.PartType.Cylinder
	plain(part)
	return part
end, 60)

local crackPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeCrack"
	plain(part)
	part.Transparency = 1
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Parent = part
	return part
end, 12)

-- "rbxassetid://..." for an uploaded image, nil while its id is still 0
local function assetId(id: any): string?
	if type(id) == "number" and id > 0 then return "rbxassetid://" .. tostring(id) end
	return nil
end

local function colourAttr(body: Model?, name: string): Color3?
	local value = body and body:GetAttribute(name)
	return if typeof(value) == "Color3" then value else nil
end

-- The strike colours of a body: its own attributes, then the school it strikes in, then FxColor (rim), then its weapon's entry, then the defaults.
-- combatTint is the combat client's swing colour (a heavy's alarm), mixed into a default rim only.
local function coloursOf(body: Model?, combatTint: Color3?): Colours
	local weapon = body and body:GetAttribute("Weapon")
	local own = if type(weapon) == "string" then COLORS.Weapons[weapon] else nil
	local row = Schools.rowOf(body)
	local cut = row and row.Cut
	local rim = colourAttr(body, COLORS.Attributes.Rim) or (cut and cut.Rim) or colourAttr(body, "FxColor") or (own and own.Rim)
	if not rim then
		rim = if combatTint then COLORS.Rim:Lerp(combatTint, TRAIL.KeepTint) else COLORS.Rim
	end
	return {
		body = colourAttr(body, COLORS.Attributes.Body) or (cut and cut.Body) or (own and own.Body) or COLORS.Body,
		rim = rim :: Color3,
		cut = cut,
	}
end

local function take(pool: any, colour: Color3, material: Enum.Material, transparency: number): Part
	local part = pool:take() :: Part
	part.Color = colour
	part.Material = material
	part.Transparency = transparency
	part.Parent = fxFolder()
	return part
end

local function give(part: Part)
	if part.Name == "StrikeDrop" then
		ballPool:give(part)
	elseif part.Name == "StrikeDisc" then
		discPool:give(part)
	elseif part.Name == "StrikeCrack" then
		crackPool:give(part)
	else
		blockPool:give(part)
	end
end

local function run(effect: Effect)
	table.insert(effects, effect)
end

local function grassSystem(): any
	if grass == nil then
		local module = ReplicatedStorage:FindFirstChild("GrassSystem")
		local ok, result = pcall(function() return module and (require :: any)(module) end)
		grass = ok and result or false
	end
	return grass
end

-- the character a part belongs to (a model with a Humanoid), or nil
local function bodyOf(inst: Instance): Model?
	local node: Instance? = inst
	while node and node ~= workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return node end
		node = node.Parent
	end
	return nil
end

local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude
worldParams.RespectCanCollide = true
worldParams.IgnoreWater = true

-- a ray that only stops on the fixed world: bodies and anything loose are passed through
local function worldRay(origin: Vector3, direction: Vector3, ignore: { Instance }): RaycastResult?
	worldParams.FilterDescendantsInstances = ignore
	for _ = 1, 3 do
		local hit = workspace:Raycast(origin, direction, worldParams)
		if not hit then return nil end
		local inst = hit.Instance
		if inst:IsA("Terrain") or (inst.Anchored and not bodyOf(inst)) then return hit end
		table.insert(ignore, bodyOf(inst) or inst)
		worldParams.FilterDescendantsInstances = ignore
	end
	return nil
end

local function surfaceColour(hit: RaycastResult): Color3
	if hit.Instance:IsA("Terrain") then return workspace.Terrain:GetMaterialColor(hit.Material) end
	return (hit.Instance :: BasePart).Color
end

local function across(normal: Vector3): (Vector3, Vector3)
	local u = if math.abs(normal.Y) < 0.9 then normal:Cross(UP).Unit else normal:Cross(Vector3.xAxis).Unit
	return u, normal:Cross(u).Unit
end

---------------------------------------------------------------------------
-- Sword wind
---------------------------------------------------------------------------
-- Even points along a sampled path, by distance travelled.
local function resample(path: { Vector3 }, count: number): ({ Vector3 }, number)
	local lengths = { 0 }
	for i = 2, #path do
		lengths[i] = lengths[i - 1] + (path[i] - path[i - 1]).Magnitude
	end
	local total = lengths[#path]
	local out: { Vector3 } = {}
	local j = 1
	for k = 1, count do
		local want = total * (k - 1) / (count - 1)
		while j < #path - 1 and lengths[j + 1] < want do j += 1 end
		local span = lengths[j + 1] - lengths[j]
		local t = if span > 1e-6 then (want - lengths[j]) / span else 0
		out[k] = path[j]:Lerp(path[j + 1], math.clamp(t, 0, 1))
	end
	return out, total
end

-- A thrust drives the point along the blade; a cut sweeps it sideways, however short or straight its path is.
local function isThrust(tips: { Vector3 }, bases: { Vector3 }): boolean
	local along, total = 0, 0
	for i = 2, #tips do
		local step, blade = tips[i] - tips[i - 1], tips[i] - bases[i]
		total += step.Magnitude
		if blade.Magnitude > 1e-3 then along += math.abs(step:Dot(blade.Unit)) end
	end
	return total > 1e-3 and along / total >= WIND.Thrust
end

-- The swing the blade is making (or just made): where its tip is, which way it travels, and whether it is a thrust.
local function swingOf(body: Model?): Swing?
	if not body then return nil end
	for _, s in sampling do
		local tips = s.tips
		if s.body == body and #tips >= 2 then
			local travel = tips[#tips] - tips[#tips - 1]
			return {
				tip = tips[#tips],
				base = s.bases[#tips],
				dir = if travel.Magnitude > 1e-3 then travel.Unit else nil,
				thrust = isThrust(tips, s.bases),
				at = os.clock(),
			}
		end
	end
	local last = lastSwing[body]
	if last and os.clock() - last.at <= CONTACT.Remember then return last end
	return nil
end

-- The weapon's own trail becomes the ink stroke: it is drawn wherever the blade goes, on every weapon and move.
-- Called after the combat client has set the swing's colour, lifetime and transparency.
-- The rim layer of a split stroke: a second trail on the same attachments, made once per weapon part.
local function rimTrailOf(trail: Trail): Trail
	local parent = trail.Parent :: Instance
	local rim = parent:FindFirstChild("SwingTrailRim")
	if rim and rim:IsA("Trail") then return rim end
	local made = Instance.new("Trail")
	made.Name = "SwingTrailRim"
	made.Attachment0, made.Attachment1 = trail.Attachment0, trail.Attachment1
	made.MinLength = 0
	made.LightInfluence = 0
	made.FaceCamera = false
	made.Enabled = false
	made.Parent = parent
	return made
end

local function inkLayer(trail: Trail, texture: string, colour: Color3, life: number)
	trail.Texture = texture
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.TextureLength = 1
	trail.LightEmission = TRAIL.LightEmission
	trail.Color = ColorSequence.new(colour)
	trail.Lifetime = life
	trail.Transparency = TRAIL.Transparency
	trail.WidthScale = TRAIL.WidthScale
end

-- The weapon's own trail becomes the ink stroke. Split masks: the trail draws the body and a twin draws the rim,
-- each in its own colour; else the baked two-value stroke, tinted by the rim colour.
local function restyle(trail: Trail, colours: Colours)
	local life = trail.Lifetime * TRAIL.LifeScale
	local body, rim = assetId(ASSETS.InkBody), assetId(ASSETS.InkRim)
	if body and rim then
		inkLayer(trail, body, colours.body, life)
		local twin = rimTrailOf(trail)
		inkLayer(twin, rim, colours.rim, life)
		twin.Enabled = true
		return
	end
	local baked = assetId(ASSETS.InkTrail)
	if baked then inkLayer(trail, baked, Color3.new(1, 1, 1):Lerp(colours.rim, TRAIL.KeepTint), life) end
end

-- A SurfaceAppearance template that can be tinted (its Color property), or nil.
local tintable: boolean? = nil
local function lookOf(name: string?): SurfaceAppearance?
	local templates = ReplicatedStorage:FindFirstChild(CRES.Folder)
	local look = name and templates and templates:FindFirstChild(name)
	if not (look and look:IsA("SurfaceAppearance")) then return nil end
	if tintable == nil then
		tintable = pcall(function() return (look :: any).Color end)
	end
	return if tintable then look else nil
end

-- A pooled copy of a crescent mesh, wearing the named look (or its own TextureID without one).
local function takeMesh(name: string, lookName: string?): MeshPart?
	local templates = ReplicatedStorage:FindFirstChild(CRES.Folder)
	local template = templates and templates:FindFirstChild(name)
	if not (template and template:IsA("MeshPart")) then return nil end
	local look = lookOf(lookName)
	local key = name .. ":" .. (if look then look.Name else "")
	local pool = meshPools[key]
	if not pool then
		pool = ObjectPool.new(function(): Instance
			local part = (template :: MeshPart):Clone()
			plain(part)
			part.Material = CRES.Material
			if look then
				part.TextureID = ""
				look:Clone().Parent = part
			end
			return part
		end, CRES.Pool)
		meshPools[key] = pool
	end
	local part = pool:take() :: MeshPart
	part:SetAttribute("StrikePool", key)
	part.Parent = fxFolder()
	return part
end

local function tint(part: MeshPart, colour: Color3)
	local look = part:FindFirstChildOfClass("SurfaceAppearance")
	if look then (look :: any).Color = colour end
end

local function giveMesh(part: MeshPart)
	local pool = meshPools[part:GetAttribute("StrikePool") :: string]
	if pool then pool:give(part) else part:Destroy() end
end

-- The point the blade turned about: closest to every sampled blade line (base -> tip), by least squares.
-- The trail's base sits partway up the blade, so the bases alone would put the centre far too close to the tips.
local function pivotOf(points: { Vector3 }, roots: { Vector3 }): Vector3?
	local m11, m12, m13, m22, m23, m33 = 0, 0, 0, 0, 0, 0
	local b = Vector3.zero
	for i, a in roots do
		local d = points[i] - a
		if d.Magnitude > 1e-3 then
			d = d.Unit
			m11 += 1 - d.X * d.X
			m12 -= d.X * d.Y
			m13 -= d.X * d.Z
			m22 += 1 - d.Y * d.Y
			m23 -= d.Y * d.Z
			m33 += 1 - d.Z * d.Z
			b += a - d * d:Dot(a)
		end
	end
	local det = m11 * (m22 * m33 - m23 * m23) - m12 * (m12 * m33 - m23 * m13) + m13 * (m12 * m23 - m22 * m13)
	if math.abs(det) < 1e-4 then return nil end
	local x = (b.X * (m22 * m33 - m23 * m23) - m12 * (b.Y * m33 - m23 * b.Z) + m13 * (b.Y * m23 - m22 * b.Z)) / det
	local y = (m11 * (b.Y * m33 - m23 * b.Z) - b.X * (m12 * m33 - m23 * m13) + m13 * (m12 * b.Z - b.Y * m13)) / det
	local z = (m11 * (m22 * b.Z - b.Y * m23) - m12 * (m12 * b.Z - b.Y * m13) + b.X * (m12 * m23 - m22 * m13)) / det
	return Vector3.new(x, y, z)
end

-- The plane, centre, middle and radius of the arc the tip travelled (nil for a path with no turn in it).
local function fitArc(points: { Vector3 }, roots: { Vector3 }): (Vector3?, Vector3, Vector3, number)
	local centre = Vector3.zero
	for _, p in roots do centre += p end
	centre /= #roots
	local pivot = pivotOf(points, roots)
	-- trust the pivot only when it lies behind the bases, within a long blade's reach of the tips
	if pivot and (points[1] - pivot).Magnitude <= CRES.MaxRadius and (pivot - centre):Dot(points[math.ceil(#points / 2)] - centre) < 0 then
		centre = pivot
	end
	local normal = Vector3.zero
	for i = 1, #points - 1 do normal += (points[i] - centre):Cross(points[i + 1] - centre) end
	if normal.Magnitude < 1e-4 then return nil, UP, UP, 0 end
	normal = normal.Unit
	local radius = 0
	for _, p in points do
		local d = p - centre
		radius += (d - normal * d:Dot(normal)).Magnitude
	end
	radius /= #points
	local middle = points[math.ceil(#points / 2)] - centre
	middle -= normal * middle:Dot(normal)
	if middle.Magnitude < 1e-3 or radius < 1e-2 then return nil, UP, UP, 0 end
	return centre, normal, middle.Unit, radius
end

-- The crescent mesh laid on the real arc (head where the blade ended), then flown on. False when no template.
local function emitCrescent(points: { Vector3 }, roots: { Vector3 }, strength: number, thrust: boolean, heading: Vector3, colours: Colours): boolean
	local name = if thrust then "SlashThrust" elseif strength >= CRES.HeavyFrom then "SlashHeavy" else "SlashLight"
	local shape = CRES.Shapes[name]
	local frameAt: (spread: number, shift: Vector3) -> (CFrame, Vector3)
	if thrust then
		local start = points[1]
		local dir = (points[#points] - points[1]).Unit
		local width = lerp(CRES.ThrustWidth[1], CRES.ThrustWidth[2], strength)
		local length = (points[#points] - points[1]).Magnitude * CRES.ThrustLength
		frameAt = function(spread: number, shift: Vector3): (CFrame, Vector3)
			local scale = Vector3.new(width, width, length * spread)
			return CFrame.lookAt(start + shift, start + shift + dir) * CFrame.new(shape.Centre * scale), shape.Size * scale
		end
	else
		local centre, normal, middle, radius = fitArc(points, roots)
		if not centre then return false end
		-- the mesh runs tail (+X) to head (-X) turning about +Y, the way a swing turns about its own normal
		local turn = CFrame.lookAt(Vector3.zero, middle, if CRES.Flip then -normal else normal)
		local r = radius * CRES.Out * lerp(CRES.Scale[1], CRES.Scale[2], strength)
		frameAt = function(spread: number, shift: Vector3): (CFrame, Vector3)
			local R = r * spread
			return CFrame.new(centre + shift) * turn * CFrame.new(shape.Centre * R), shape.Size * R
		end
	end
	-- split looks: a body copy and a rim copy drawn over it, each in its own colour; else one baked copy
	local parts: { MeshPart } = {}
	local first = takeMesh(name, if thrust then CRES.Looks.Thrust else CRES.Looks.Body)
	if not first then return false end
	table.insert(parts, first)
	if first:FindFirstChildOfClass("SurfaceAppearance") then
		tint(first, if thrust then colours.rim else colours.body)
		if not thrust then
			local rim = takeMesh(name, CRES.Looks.Rim)
			if rim and rim:FindFirstChildOfClass("SurfaceAppearance") then
				tint(rim, colours.rim)
				table.insert(parts, rim)
			elseif rim then
				giveMesh(rim)
			end
		end
	end
	local travel = lerp(WIND.Travel[1], WIND.Travel[2], strength)
	local grow = lerp(WIND.Grow[1], WIND.Grow[2], strength)
	local seconds = lerp(WIND.Seconds[1], WIND.Seconds[2], strength)
	local alpha = lerp(CRES.Alpha[1], CRES.Alpha[2], strength)
	local function place(u: number)
		local frame, size = frameAt(1 + (grow - 1) * u, heading * travel * (1 - (1 - u) * (1 - u)))
		local camera = workspace.CurrentCamera
		local toward = if camera then (camera.CFrame.Position - frame.Position).Unit * CRES.RimLift else Vector3.zero
		for i, part in parts do
			part.Size = size
			part.CFrame = if i == 1 then frame else frame + toward
			part.Transparency = alpha + (1 - alpha) * u ^ 1.2
		end
	end
	place(0)
	windAlive += 1
	local t0 = os.clock()
	run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			place(u)
			return true
		end,
		done = function()
			for _, part in parts do giveMesh(part) end
			windAlive -= 1
		end,
	})
	return true
end

local function emitShape(s: Sampling)
	local tips, bases = s.tips, s.bases
	if #tips < 3 or windAlive >= (WIND.Max[level()] or 0) then return end
	local points, arc = resample(tips, WIND.Points)
	if arc < WIND.MinArc then return end
	local roots = resample(bases, WIND.Points)
	local strength = math.clamp((s.life - WIND.Life[1]) / (WIND.Life[2] - WIND.Life[1]), 0, 1)
	local low = level() == 0
	if low and strength < WIND.Level0MinStrength then return end
	local chord = (points[#points] - points[1]).Magnitude
	local thrust = isThrust(tips, bases)
	-- the way it flies: where the body faces, else along the cut
	local root = s.body and s.body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local heading = if root then root.CFrame.LookVector else (points[#points] - points[1]).Unit
	if thrust then heading = (points[#points] - points[1]).Unit end
	local field = grassSystem()
	if emitCrescent(points, roots, strength, thrust, heading, s.colours) then
		if field and field.sweep then
			local width = lerp(WIND.Width[1], WIND.Width[2], strength)
			local seconds = lerp(WIND.Seconds[1], WIND.Seconds[2], strength)
			field.sweep(points[1], heading, lerp(WIND.Travel[1], WIND.Travel[2], strength) + chord, width * 4, lerp(WIND.Grass[1], WIND.Grass[2], strength), seconds * 2)
		end
		return
	end
	local centre = Vector3.zero
	for _, p in roots do centre += p end
	centre /= #roots
	local width = lerp(WIND.Width[1], WIND.Width[2], strength)
	local travel = lerp(WIND.Travel[1], WIND.Travel[2], strength)
	local grow = lerp(WIND.Grow[1], WIND.Grow[2], strength)
	local seconds = lerp(WIND.Seconds[1], WIND.Seconds[2], strength)
	local alpha = lerp(WIND.Alpha[1], WIND.Alpha[2], strength)
	-- the crescent sits just off the edge: the air the blade pushed, not the blade
	local edge: { Vector3 } = {}
	for i, p in points do
		local out = p - roots[i]
		edge[i] = p + (if out.Magnitude > 1e-3 then out.Unit * width * 0.6 else Vector3.zero)
	end
	local parts: { Part } = {}
	local rims: { Part } = {}
	for _ = 1, #edge - 1 do
		table.insert(parts, take(blockPool, WIND.Color, if low then WIND.Level0Material else WIND.Material, alpha))
		if not low then table.insert(rims, take(blockPool, WIND.Rim.Color, Enum.Material.SmoothPlastic, 1 - (1 - WIND.Rim.Alpha) * (1 - alpha))) end
	end
	windAlive += 1
	local t0 = os.clock()
	local moved: { BasePart } = {}
	local frames: { CFrame } = {}
	local function place(u: number)
		local spread = 1 + (grow - 1) * u
		local shift = heading * travel * (1 - (1 - u) * (1 - u))
		table.clear(moved)
		table.clear(frames)
		for i, part in parts do
			local a = centre + (edge[i] - centre) * spread + shift
			local b = centre + (edge[i + 1] - centre) * spread + shift
			local along = b - a
			local length = along.Magnitude
			if length > 1e-3 then
				local mid = (a + b) / 2
				local radial = (mid - (centre + shift))
				radial -= along.Unit * radial:Dot(along.Unit)
				if radial.Magnitude < 1e-3 then radial = along:Cross(UP) end
				local taper = math.sin(math.pi * (i - 0.5) / #parts)
				local w = math.max(0.02, width * taper * spread)
				part.Size = Vector3.new(w, WIND.Thick, length + 0.05)
				local frame = CFrame.lookAt(mid, b, radial.Unit:Cross(along.Unit))
				table.insert(moved, part)
				table.insert(frames, frame)
				local rim = rims[i]
				if rim then
					-- on the inner (trailing) edge, a little behind the core
					rim.Size = Vector3.new(WIND.Rim.Width, WIND.Thick, length + 0.05)
					table.insert(moved, rim)
					table.insert(frames, frame * CFrame.new(-(w / 2), 0, 0) - heading * WIND.Rim.Behind)
				end
			end
		end
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	place(0)
	if field and field.sweep then
		field.sweep(centre, heading, travel + chord, width * 4, lerp(WIND.Grass[1], WIND.Grass[2], strength), seconds * 2)
	end
	run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			place(u)
			local fade = alpha + (1 - alpha) * u ^ 1.2
			for _, part in parts do part.Transparency = fade end
			for _, rim in rims do rim.Transparency = 1 - (1 - WIND.Rim.Alpha) * (1 - fade) end
			return true
		end,
		done = function()
			for _, part in parts do give(part) end
			for _, rim in rims do give(rim) end
			windAlive -= 1
		end,
	})
end

---------------------------------------------------------------------------
-- Slash ribbon: a band of Beams on the exact path the blade swept
---------------------------------------------------------------------------
local function ribbonParent(): Part
	if ribbonHolder and ribbonHolder.Parent then return ribbonHolder end
	local part = Instance.new("Part")
	part.Name = "StrikeRibbons"
	plain(part)
	part.Transparency = 1
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.CFrame = CFrame.identity
	part.Parent = fxFolder()
	ribbonHolder = part
	table.clear(freeRibbons) -- their attachments went with the old holder
	return part
end

local function newBeam(a0: Attachment, a1: Attachment, texture: string?, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = false
	beam.LightInfluence = 0
	beam.LightEmission = RIB.LightEmission
	beam.Segments = RIB.Segments
	local id = if texture then assetId((ASSETS :: any)[texture]) else nil
	if id then
		beam.Texture = id
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
	end
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

local function takeRibbon(): Ribbon?
	if ribbonsAlive >= (WIND.Max[level()] or 0) then return nil end
	local parent = ribbonParent()
	local ribbon = table.remove(freeRibbons)
	if not ribbon then
		local made: Ribbon = { body = {}, rim = {}, inner = {}, outer = {}, edge = {}, grain = 0 }
		for k = 1, RIB.Keys do
			for _, list in { made.inner, made.outer, made.edge } do
				local a = Instance.new("Attachment")
				a.Parent = parent
				list[k] = a
			end
		end
		for k = 1, RIB.Keys - 1 do
			made.body[k] = newBeam(made.inner[k], made.inner[k + 1], RIB.Textures.Body, parent)
			made.rim[k] = newBeam(made.edge[k], made.edge[k + 1], nil, parent)
			made.rim[k].ZOffset = RIB.RimZ
		end
		ribbon = made
	end
	ribbon.grain = math.random() * 40
	ribbonsAlive += 1
	return ribbon
end

local function giveRibbon(ribbon: Ribbon)
	for _, beam in ribbon.body do beam.Enabled = false end
	for _, beam in ribbon.rim do beam.Enabled = false end
	ribbonsAlive -= 1
	if #freeRibbons < RIB.Pool and ribbon.inner[1].Parent == ribbonHolder then
		table.insert(freeRibbons, ribbon)
	else
		for _, list in { ribbon.body, ribbon.rim, ribbon.inner, ribbon.outer, ribbon.edge } do
			for _, inst in list :: { Instance } do inst:Destroy() end
		end
	end
end

-- Base and tip pairs evenly spaced along the tip's path (by distance), so both stay matched.
local function resamplePairs(tips: { Vector3 }, bases: { Vector3 }, count: number): ({ Vector3 }, { Vector3 })
	local lengths = { 0 }
	for i = 2, #tips do lengths[i] = lengths[i - 1] + (tips[i] - tips[i - 1]).Magnitude end
	local total = lengths[#tips]
	local outTips: { Vector3 }, outBases: { Vector3 } = {}, {}
	local j = 1
	for k = 1, count do
		local want = total * (k - 1) / (count - 1)
		while j < #tips - 1 and lengths[j + 1] < want do j += 1 end
		local span = lengths[j + 1] - lengths[j]
		local t = math.clamp(if span > 1e-6 then (want - lengths[j]) / span else 0, 0, 1)
		outTips[k] = tips[j]:Lerp(tips[j + 1], t)
		outBases[k] = bases[j]:Lerp(bases[j + 1], t)
	end
	return outTips, outBases
end

-- A frame whose X runs along the path (Beam curves bend along X) and whose width axis runs along the blade.
local function keyFrame(at: Vector3, along: Vector3, blade: Vector3): CFrame?
	if along.Magnitude < 1e-4 then return nil end
	local x = along.Unit
	local w = blade - x * blade:Dot(x)
	if w.Magnitude < 1e-4 then return nil end
	w = if RIB.Mirror then -w.Unit else w.Unit
	if RIB.WidthAxis == "Y" then return CFrame.fromMatrix(at, x, w, x:Cross(w)) end
	return CFrame.fromMatrix(at, x, w:Cross(x), w)
end

-- Lays the ribbon on the swept path. u: 0 while live, then 0..1 while it dissolves; centre/shift spread and drift it.
-- A cut that burns like paper (fire): holes open along it, each with a glowing lip and a charred edge. u runs 0 to 1.
local BURN_KEYS = 9
local function burnAway(beam: Beam, burn: any, alpha: number, s0: number, s1: number, u: number, grain: number)
	local clear: { NumberSequenceKeypoint }, tint: { ColorSequenceKeypoint } = {}, {}
	for k = 0, BURN_KEYS do
		local t = k / BURN_KEYS
		local s = lerp(s0, s1, t)
		-- what is left of this spot's life; the start of the cut goes first
		local rough = 0.5 + 0.3 * math.sin(s * burn.Grain * 6.3 + grain) + 0.2 * math.sin(s * burn.Grain * 17 + grain * 2.7)
		local left = 0.15 + 0.45 * rough + 0.5 * s - u * 1.15
		local colour = if left < burn.LipWide then burn.Lip:Lerp(burn.Hot, math.clamp(1 - left / burn.LipWide, 0, 1)) elseif left < burn.CharWide then burn.Char else burn.Paper
		clear[k + 1] = NumberSequenceKeypoint.new(t, if left <= 0 then 1 else alpha)
		tint[k + 1] = ColorSequenceKeypoint.new(t, colour)
	end
	beam.Transparency = NumberSequence.new(clear)
	beam.Color = ColorSequence.new(tint)
end

local function layRibbon(ribbon: Ribbon, tips: { Vector3 }, bases: { Vector3 }, strength: number, colours: Colours, u: number, centre: Vector3?, shift: Vector3)
	if #tips < 2 then return end
	-- few samples (a fast swing, a slow frame rate): use them as they are, so the curves bend through the blade's
	-- real positions instead of along straight chords between them
	local keys = math.min(#tips, RIB.Keys)
	local tipsK, basesK = tips, bases
	if #tips > RIB.Keys then tipsK, basesK = resamplePairs(tips, bases, keys) end
	local cut = colours.cut
	local still = cut ~= nil and cut.Still == true
	local grow = if still then 1 else 1 + (lerp(RIB.Grow[1], RIB.Grow[2], strength) - 1) * u
	local thin = if cut then cut.Width or 1 else 1
	local length = 0
	for i = 2, #tips do length += (tips[i] - tips[i - 1]).Magnitude end
	-- a whirl flat round the fighter would be a line from the side: its inner side is lifted a little, all along the same
	local flat = 0
	for k = 2, keys do
		local round = (tipsK[k] - basesK[k]):Cross(tipsK[k] - tipsK[k - 1])
		if round.Magnitude > 1e-3 then flat += math.abs(round.Unit.Y) / (keys - 1) end
	end
	local lift = RIB.Tilt * math.clamp((flat - 0.8) / 0.15, 0, 1)
	local mids: { Vector3 }, blades: { Vector3 }, widths: { number } = {}, {}, {}
	for k = 1, keys do
		local base, tip = basesK[k], tipsK[k]
		if centre then
			base = centre + (base - centre) * grow
			tip = centre + (tip - centre) * grow
		end
		base += UP * ((tip - base).Magnitude * lift)
		local blade = tip - base
		local a = base + blade * RIB.Inner + shift
		local b = base + blade * RIB.Outer + shift
		local s = (k - 1) / (keys - 1)
		local taper = lerp(RIB.Taper[1], RIB.Taper[2], s ^ RIB.TaperCurve) * thin
		taper *= 1 - math.min(u / RIB.Close, 1) * math.clamp((s - RIB.Head) / (1 - RIB.Head), 0, 1) -- the blade has gone: the head closes to a point
		taper = math.min(taper, length * RIB.Slim / math.max((b - a).Magnitude, 1e-3)) -- a cut that has only begun is a sliver
		mids[k] = b + (a - b) * (taper / 2) -- the band hugs the outer edge; the tail is thin there
		blades[k] = blade
		widths[k] = (b - a).Magnitude * taper
	end
	local alpha = lerp(RIB.Alpha[1], RIB.Alpha[2], strength)
	local bodyAlpha = if assetId((ASSETS :: any)[RIB.Textures.Body]) then alpha else math.max(alpha, RIB.FlatAlpha)
	-- a soft cut (holy) is one band with a hot core down its middle; the others carry a rim on their outer edge
	local soft = if cut and cut.Soft then assetId((ASSETS :: any)[cut.Soft]) else nil
	local rimShare = if soft then cut.Core else RIB.Rim
	local bodyImage = soft or assetId((ASSETS :: any)[RIB.Textures.Body]) or ""
	local frames: { CFrame? } = {}
	local tangents: { Vector3 } = {}
	for k = 1, keys do
		local prev, nxt = mids[math.max(1, k - 1)], mids[math.min(keys, k + 1)]
		tangents[k] = (nxt - prev) / (if k == 1 or k == keys then 1 else 2)
		frames[k] = keyFrame(mids[k], tangents[k], blades[k])
	end
	for k = 1, keys do
		local frame = frames[k] or frames[k - 1] or frames[k + 1]
		if frame then
			local w = widths[k]
			local out = if RIB.WidthAxis == "Y" then frame.UpVector else frame.LookVector
			-- the band's outer edge points along the blade; flip so it does
			local sign = if out:Dot(blades[k]) >= 0 then 1 else -1
			ribbon.inner[k].WorldCFrame = frame
			ribbon.edge[k].WorldCFrame = frame + (if soft then Vector3.zero else out * sign * (w / 2 - w * rimShare / 2))
		end
	end
	for k = keys, RIB.Keys - 1 do
		ribbon.body[k].Enabled = false
		ribbon.rim[k].Enabled = false
	end
	for k = 1, keys - 1 do
		local body, rim = ribbon.body[k], ribbon.rim[k]
		local s0, s1 = (k - 1) / (keys - 1), k / (keys - 1)
		local curve = (mids[k + 1] - mids[k]).Magnitude / 3
		local c0 = (tangents[k].Magnitude > 0 and curve) or 0
		local c1 = (tangents[k + 1].Magnitude > 0 and curve) or 0
		-- dissolve: the tail goes first; a still cut hangs, then dims as one line
		local f0 = math.clamp(u * 1.6 - s0 * 0.6, 0, 1) ^ 1.2
		local f1 = math.clamp(u * 1.6 - s1 * 0.6, 0, 1) ^ 1.2
		if still then
			f0 = math.clamp((u - 0.4) / 0.6, 0, 1)
			f1 = f0
		end
		local burns = cut ~= nil and cut.Burn ~= nil and u > 0
		for _, beam in { body, rim } do
			beam.CurveSize0, beam.CurveSize1 = c0, c1
			local a = if beam == body then bodyAlpha else alpha
			if burns and beam == rim then
				-- the hot edge stays under the flames, whole, and cools from the start of the cut
				local g0, g1 = math.clamp(u * 1.7 - s0 * 0.7, 0, 1), math.clamp(u * 1.7 - s1 * 0.7, 0, 1)
				beam.Transparency = NumberSequence.new(g0 ^ 3, g1 ^ 3)
				beam.Color = ColorSequence.new(cut.Burn.Lip:Lerp(cut.Burn.Hot, g0), cut.Burn.Lip:Lerp(cut.Burn.Hot, g1))
			elseif burns then
				burnAway(beam, cut.Burn, a, s0, s1, math.min(u / cut.Burn.Over, 1), ribbon.grain)
			else
				beam.Transparency = NumberSequence.new(a + (1 - a) * f0, a + (1 - a) * f1)
			end
		end
		body.FaceCamera, rim.FaceCamera = false, false -- a gust may have used them before
		if body.Texture ~= bodyImage then body.Texture = bodyImage end
		if rim.Texture ~= (soft or "") then
			rim.Texture = soft or ""
			rim.TextureMode = Enum.TextureMode.Stretch
			rim.TextureLength = 1
		end
		body.Width0, body.Width1 = widths[k], widths[k + 1]
		rim.Width0, rim.Width1 = widths[k] * rimShare, widths[k + 1] * rimShare
		body.LightEmission = if cut then cut.Emission or RIB.LightEmission else RIB.LightEmission
		rim.LightEmission = body.LightEmission
		if not burns then
			body.Color = ColorSequence.new(colours.body)
			rim.Color = ColorSequence.new(colours.rim)
		end
		body.Enabled = true
		rim.Enabled = level() > 0
	end
end

-- A thrust: one narrow gust of air along the shaft, closing to a bright point at the tip. It uses two beams of the
-- ribbon the swing already holds, turned to the camera. u: 0 while live, then 0..1 while it dissolves.
local function layGust(ribbon: Ribbon, tip: Vector3, along: Vector3, strength: number, colours: Colours, u: number)
	local G = CFG.Gust
	local length = lerp(G.Length[1], G.Length[2], strength)
	local width = lerp(G.Width[1], G.Width[2], strength) * (1 - 0.5 * u)
	local front = tip + along * G.Ahead
	local points = { front - along * length, front - along * (length * G.Shoulder), front }
	local widths = { 0, width, 0 }
	local clear = { 1, lerp(G.Alpha, 1, u), u }
	local soft = assetId((ASSETS :: any)[G.Texture]) or ""
	for k, at in points do
		local frame = CFrame.new(at)
		ribbon.inner[k].WorldCFrame = frame
		ribbon.edge[k].WorldCFrame = frame
	end
	for k = 1, RIB.Keys - 1 do
		local shown = k <= 2
		local body, rim = ribbon.body[k], ribbon.rim[k]
		body.Enabled = shown
		rim.Enabled = shown and level() > 0
		if shown then
			for _, beam in { body, rim } do
				local share = if beam == body then 1 else G.Core
				beam.FaceCamera = true
				beam.CurveSize0, beam.CurveSize1 = 0, 0
				beam.Width0, beam.Width1 = widths[k] * share, widths[k + 1] * share
				beam.Transparency = NumberSequence.new(clear[k], clear[k + 1])
				beam.LightEmission = RIB.LightEmission
				if beam.Texture ~= soft then
					beam.Texture = soft
					beam.TextureMode = Enum.TextureMode.Stretch
					beam.TextureLength = 1
				end
			end
			body.Color = ColorSequence.new(colours.body)
			rim.Color = ColorSequence.new(colours.rim)
		end
	end
end

-- The way a thrust points: along the shaft, or nil when its point is pulled back.
local function thrustWay(tips: { Vector3 }, bases: { Vector3 }): Vector3?
	local shaft = tips[#tips] - bases[#bases]
	return if shaft.Magnitude > 1e-3 and shaft:Dot(tips[#tips] - tips[1]) > 0 then shaft.Unit else nil
end

-- How level the blade circles in one step of its way: 1 = flat round to the left, -1 = flat round to the right, 0 = up or down.
local function levelOf(tips: { Vector3 }, bases: { Vector3 }, i: number): number
	local blade, way = tips[i] - bases[i], tips[i + 1] - tips[i]
	local axis = blade:Cross(way)
	-- a step along the blade is a thrust, which circles no way round
	return if axis.Magnitude > 0.5 * blade.Magnitude * way.Magnitude and way.Magnitude > 1e-3 then axis.Unit.Y else 0
end

-- The combat client keeps the trail on from before the cut until after the follow-through, and a heavy's blade draws almost
-- a closed loop in that time. The cut is the part round its fastest moment: it ends where the blade slows down or has
-- turned back; a whirl round the body keeps its circle. Returns its first and last sample (nil while nothing fast has happened), whether the cut is over, and how level it is.
local function cutOf(tips: { Vector3 }, bases: { Vector3 }, speeds: { number }, least: number): (number?, number?, boolean, number)
	local peak = if #speeds > 0 then math.max(table.unpack(speeds)) else 0
	if peak < math.max(CUT.Speed, least) then return nil, nil, false, 0 end
	-- the middle of its fastest frame, which can hold several steps
	local from = 1
	while speeds[from] < peak * 0.99 do from += 1 end
	local to = from
	while speeds[to + 1] and speeds[to + 1] >= peak * 0.99 do to += 1 end
	local fastest = (from + to) // 2
	local function wayAt(i: number): Vector3
		local way = tips[i + 1] - tips[i]
		return if way.Magnitude > 1e-3 then way.Unit else Vector3.zero
	end
	local function axisOf(i: number): Vector3
		local axis = (tips[i] - bases[i]):Cross(tips[i + 1] - tips[i])
		return if axis.Magnitude > 1e-3 then axis.Unit else Vector3.zero
	end
	local main, round, turn = wayAt(fastest), levelOf(tips, bases, fastest), axisOf(fastest)
	-- the last step that still belongs to the cut, going from the fastest one to its start (-1) or its end (1)
	local function reach(side: number, anyWay: boolean): number
		local at, turned = fastest, 0
		while (speeds[at + side] or 0) >= peak * CUT.Slow do
			local way = wayAt(at + side)
			turned += math.deg(math.acos(math.clamp(way:Dot(wayAt(at)), -1, 1)))
			if anyWay then
				-- only its speed counts
			elseif math.abs(round) >= CUT.Whirl then
				-- a whirl: only what circles level, so not the blade coming down into it
				if levelOf(tips, bases, at + side) * math.sign(round) < CUT.Whirl or turned > CUT.Round then break end
			elseif way:Dot(main) < CUT.Turn then
				-- a big blow starts behind the shoulder: its beginning may go on round the same way
				if side > 0 or turned > CUT.Behind or axisOf(at + side):Dot(turn) < 0.5 then break end
			end
			at += side
		end
		return at
	end
	local first, last = reach(-1, false), reach(1, false)
	-- a short thrust wavers more than it travels: all of its fast part is the cut
	local studs = 0
	for i = first, last do studs += (tips[i + 1] - tips[i]).Magnitude end
	if studs < CUT.Short then first, last = reach(-1, true), reach(1, true) end
	return first, last + 1, last < #speeds, round
end

-- After a cut: does its last step carry a whirl of that way round (round, from cutOf) into the next circle?
local function whirlsOn(tips: { Vector3 }, bases: { Vector3 }, speeds: { number }, round: number): boolean
	return math.abs(round) >= CUT.Whirl and levelOf(tips, bases, #speeds) * math.sign(round) >= CUT.Whirl
		and speeds[#speeds] >= math.max(CUT.Speed, CUT.Again * math.max(table.unpack(speeds)))
end

-- One point between two, on the arc round the pivot.
local function onArc(pivot: Vector3, a: Vector3, b: Vector3, share: number): Vector3
	local from, to = a - pivot, b - pivot
	if from.Magnitude < 1e-3 or to.Magnitude < 1e-3 then return a:Lerp(b, share) end
	local angle = math.acos(math.clamp(from.Unit:Dot(to.Unit), -1, 1))
	if angle < 0.02 or angle > 3.1 then return a:Lerp(b, share) end
	local way = (from.Unit * math.sin((1 - share) * angle) + to.Unit * math.sin(share * angle)) / math.sin(angle)
	return pivot + way * lerp(from.Magnitude, to.Magnitude, share)
end

local function newPath(): Path
	return { tips = {}, bases = {}, speeds = {}, first = 0, last = 0, over = false, round = 0, waited = 0, least = 0 }
end

-- The blade one frame on. Returns whether the cut (path.first to path.last) is another one than the last time ("new"), has
-- changed ("more"), or that there is nothing to draw (nil). frames, between, peak = how many frames of its animation that
-- were, where the animation had the blade at a share of them, and how far the tip goes in the move's fastest frame; without these the way is guessed as an arc round the pivot.
local function follow(path: Path, pivot: Vector3?, tip: Vector3, base: Vector3, dt: number, frames: number?, between: ((share: number) -> (Vector3?, Vector3?))?, peak: number?): string?
	local tips, bases, speeds = path.tips, path.bases, path.speeds
	path.waited += dt
	local before, hilt = tips[#tips], bases[#bases]
	local steps = 1
	if before then
		if (tip - before).Magnitude < CUT.Still and path.waited < CUT.Wait then return nil end -- a frame in which the animation did not move is no end
		local a, b = before - (pivot or before), tip - (pivot or tip)
		if between and frames then
			steps = math.clamp(math.ceil(frames * CUT.Fine), 1, CUT.FineMost)
			path.waited = frames / 60 -- the animation's own time: a hit freeze or a slow frame rate does not slow the cut
			path.least = (if path.first == 0 then CUT.Slow else CUT.More) * (peak or 0) * 60
		elseif pivot and a.Magnitude > 1 and b.Magnitude > 1 then
			local angle = math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
			if angle < 170 then steps = math.max(1, math.ceil(angle / CUT.Step), math.ceil((tip - before).Magnitude / CUT.Way)) end -- half a circle in one frame: no telling which way round
		end
		local at = before
		for i = 1, steps do
			local share = i / steps
			local root: Vector3?, point: Vector3? = base, tip
			if i < steps then
				if between then
					root, point = between(share)
				else
					root, point = onArc(pivot :: Vector3, hilt, base, share), onArc(pivot :: Vector3, before, tip, share)
				end
			end
			local here = point or before:Lerp(tip, share)
			table.insert(tips, here)
			table.insert(bases, root or hilt:Lerp(base, share))
			table.insert(speeds, (here - at).Magnitude * steps / path.waited)
			at = here
		end
	else
		table.insert(tips, tip)
		table.insert(bases, base)
	end
	path.waited = 0
	if path.over and whirlsOn(tips, bases, speeds, path.round) then
		-- the next round starts with this frame
		tips = table.move(tips, #tips - steps, #tips, 1, {})
		bases = table.move(bases, #bases - steps, #bases, 1, {})
		speeds = table.move(speeds, #speeds - steps + 1, #speeds, 1, {})
		path.tips, path.bases, path.speeds = tips, bases, speeds
	end
	local first, last, over, round = cutOf(tips, bases, speeds, path.least)
	if not first or not last or path.over and first == path.first and last == path.last then return nil end -- after a cut only a faster one counts: that was its wind-up
	local new = path.over or path.first == 0
	path.first, path.last, path.over, path.round = first, last, over, round
	return if new then "new" else "more"
end

-- Where in the whole way of a move its cut begins (a point of the list), and how far the tip goes in its fastest frame.
-- tips, bases = the blade at every CUT.Fine-th of a frame.
local function beginOf(tips: { Vector3 }, bases: { Vector3 }): (number, number)
	local speeds = {}
	for i = 2, #tips do speeds[i - 1] = (tips[i] - tips[i - 1]).Magnitude * CUT.Fine * 60 end
	local first = cutOf(tips, bases, speeds, 0)
	return first or 1, math.max(table.unpack(speeds)) / 60
end

-- When a school's own strike took over from the cut (storm: the bolt fell), or nil: from then on the cut fades.
local function letGoOf(s: Sampling): number?
	local cut, school = s.colours.cut, s.school
	return if cut and cut.Yields and school then school.spentAt else nil
end

-- The blade has stopped: the ribbon stays where it was cut, spreads a little and dissolves tail first.
local function lingerRibbon(s: Sampling, ribbon: Ribbon, strength: number, heading: Vector3)
	local tips, bases = table.clone(s.tips), table.clone(s.bases)
	local centre = nil
	if #tips >= 3 then
		local p, r = resample(tips, WIND.Points), resample(bases, WIND.Points)
		centre = pivotOf(p, r)
		if centre and (tips[#tips] - centre).Magnitude > CRES.MaxRadius then centre = nil end
	end
	local cut = s.colours.cut
	local linger = if cut then cut.Linger else RIB.Linger
	local seconds = lerp(linger[1], linger[2], strength)
	local drift = if cut and cut.Still then 0 else lerp(RIB.Drift[1], RIB.Drift[2], strength)
	local t0 = letGoOf(s) or os.clock()
	windAlive += 1
	run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			layRibbon(ribbon, tips, bases, strength, s.colours, u, centre, heading * drift * (1 - (1 - u) * (1 - u)))
			return true
		end,
		done = function()
			giveRibbon(ribbon)
			windAlive -= 1
		end,
	})
end

local function strengthOf(life: number): number
	return math.clamp((life - WIND.Life[1]) / (WIND.Life[2] - WIND.Life[1]), 0, 1)
end

-- The thrust has landed: its gust pushes on a little and is gone.
local function lingerGust(s: Sampling, ribbon: Ribbon, way: Vector3)
	local tip, strength = s.tips[#s.tips], strengthOf(s.life)
	local t0 = os.clock()
	windAlive += 1
	run({
		step = function(now: number): boolean
			local u = (now - t0) / CFG.Gust.Seconds
			if u >= 1 then return false end
			layGust(ribbon, tip + way * (CFG.Gust.Travel * u), way, strength, s.colours, u)
			return true
		end,
		done = function()
			giveRibbon(ribbon)
			windAlive -= 1
		end,
	})
	local field = grassSystem()
	if field and field.sweep then
		field.sweep(tip - way * CFG.Gust.Length[1], way, CFG.Gust.Length[1] + CFG.Gust.Travel, lerp(CFG.Gust.Width[1], CFG.Gust.Width[2], strength) * 2, lerp(WIND.Grass[1], WIND.Grass[2], strength), CFG.Gust.Seconds * 2)
	end
end

-- The blade stopped: a swing keeps its ribbon where it was cut; a thrust (or a ribbon-less swing) gets the shaped crescent.
local function emitWind(s: Sampling)
	local ribbon = s.ribbon
	s.ribbon = nil
	if not ribbon then
		emitShape(s)
		return
	end
	local tips = s.tips
	local arc = 0
	for i = 2, #tips do arc += (tips[i] - tips[i - 1]).Magnitude end
	local thrust = isThrust(tips, s.bases)
	if #tips < 3 or arc < WIND.MinArc or thrust then
		local way = if thrust and arc >= WIND.MinArc then thrustWay(tips, s.bases) else nil
		if way then lingerGust(s, ribbon, way) else giveRibbon(ribbon) end
		return
	end
	local strength = strengthOf(s.life)
	local root = s.body and s.body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local heading = if root then root.CFrame.LookVector else (tips[#tips] - tips[1]).Unit
	lingerRibbon(s, ribbon, strength, heading)
	local field = grassSystem()
	if field and field.sweep then
		local width = lerp(WIND.Width[1], WIND.Width[2], strength)
		local seconds = lerp(RIB.Linger[1], RIB.Linger[2], strength)
		field.sweep(tips[1], heading, (tips[#tips] - tips[1]).Magnitude + lerp(RIB.Drift[1], RIB.Drift[2], strength), width * 4, lerp(WIND.Grass[1], WIND.Grass[2], strength), seconds * 2)
	end
end

local function dropSampling(trail: Trail)
	local s = sampling[trail]
	if s and s.ribbon then giveRibbon(s.ribbon) end
	if s and s.school then Schools.finish(s.school) end
	sampling[trail] = nil
end

-- The ribbon draws the stroke: the weapon's own trail (straight segments between frames) and its rim twin stay hidden.
local HIDDEN = NumberSequence.new(1)
hideTrail = function(trail: Trail)
	if trail.Transparency ~= HIDDEN then trail.Transparency = HIDDEN end
	local twin = trail.Parent and trail.Parent:FindFirstChild("SwingTrailRim")
	if twin and twin:IsA("Trail") and twin.Enabled then twin.Enabled = false end
end

local function beginSwing(trail: Trail)
	if not trail.Enabled or sampling[trail] or not trail.Parent then return end
	local life = trail.Lifetime -- the combat client's, before restyle lengthens it: it says how strong the move is
	local body = bodyOf(trail)
	local colours = coloursOf(body, trail.Color.Keypoints[1].Value)
	restyle(trail, colours)
	local a0, a1 = trail.Attachment0, trail.Attachment1
	if not (a0 and a1) or tooFar(a1.WorldPosition) then return end
	local ribbon = if RIB.Enabled then takeRibbon() else nil
	if ribbon then hideTrail(trail) end
	sampling[trail] = { trail = trail, a0 = a0, a1 = a1, root = if body then body:FindFirstChild("HumanoidRootPart") :: BasePart? else nil, path = newPath(), tips = {}, bases = {}, fed = 0, frame = nil, seen = nil, body = body, life = life, colours = colours, ribbon = ribbon, school = nil }
end

local function onTrailEnabled(trail: Trail)
	if trail.Enabled then
		-- deferred: a new trail is born enabled, and its colour and lifetime are set just after
		task.defer(beginSwing, trail)
	else
		local twin = trail.Parent and trail.Parent:FindFirstChild("SwingTrailRim")
		if twin and twin:IsA("Trail") then twin.Enabled = false end
		local s = sampling[trail]
		if not s then return end
		if s.body then
			local swing = swingOf(s.body) -- while it is still sampled: a hit can arrive just after the trail stops
			if swing then lastSwing[s.body] = swing end
		end
		sampling[trail] = nil
		if not s.path.over then emitWind(s) end
		if s.school then Schools.finish(s.school) end
	end
end

local function hookTrail(inst: Instance)
	if not inst:IsA("Trail") or inst.Name ~= "SwingTrail" or hooked[inst] then return end
	local trail = inst :: Trail
	hooked[trail] = trail:GetPropertyChangedSignal("Enabled"):Connect(function()
		onTrailEnabled(trail)
	end)
	trail.Destroying:Connect(function()
		local c = hooked[trail]
		if c then c:Disconnect() end
		hooked[trail] = nil
		dropSampling(trail)
	end)
	if trail.Enabled then onTrailEnabled(trail) end
end

---------------------------------------------------------------------------
-- Blood
---------------------------------------------------------------------------
local function splat(hit: RaycastResult, size: number, joined: boolean?)
	local cap = BLOOD.MaxSplats[level()] or 0
	if cap <= 0 then return end
	while #splats >= cap do
		local old = table.remove(splats, 1)
		if old then give(old.part) end
	end
	local S = BLOOD.Splat
	local part = take(discPool, BLOOD.Color:Lerp(Color3.new(0, 0, 0), 1 - S.Darken), Enum.Material.SmoothPlastic, 0.05)
	local d = lerp(S.Size[1], S.Size[2], math.clamp(size / BLOOD.Size[2], 0, 1)) * pick(S.Vary) * (if joined then 0.6 else 1)
	local u, v = across(hit.Normal)
	local turn = math.random() * TAU
	local along = u * math.cos(turn) + v * math.sin(turn)
	local at = hit.Position + along * (if joined then S.Size[2] * 0.4 else 0)
	part.Size = Vector3.new(S.Thick, d, d * pick(S.Long))
	part.CFrame = CFrame.fromMatrix(at + hit.Normal * (S.Thick / 2 + 0.005), hit.Normal, along)
	table.insert(splats, { part = part, born = os.clock() })
	if not joined and math.random() < S.Join and level() > 1 then splat(hit, size, true) end -- a smaller one runs into it
end

-- The body part a hit landed on: the region's first limb part, else the torso.
local function hostOf(target: Model, region: string?): BasePart?
	local names = region and LimbData.Parts and LimbData.Parts[region]
	local host = (names and target:FindFirstChild(names[1])) or target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")
	if host and host:IsA("BasePart") and not tooFar(host.Position) then return host end
	return nil
end

function StrikeFX.blood(target: Model, attacker: Model?, region: string?, kind: string)
	local drops = BLOOD.Drops[kind] or BLOOD.Drops.light
	local count = math.floor(drops * (BLOOD.Share[level()] or 0) + 0.5)
	local underOnly = count <= 0 and drops > 0 and level() == 0 and BLOOD.Level0Splat
	if count <= 0 and not underOnly then return end
	local host = hostOf(target, region)
	if not host then return end
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dir = if from then (host.Position - from.Position) * Vector3.new(1, 0, 1) else host.CFrame.LookVector
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.xAxis
	local gravity = workspace.Gravity * BLOOD.Gravity
	local ignore: { Instance } = { target, fxFolder() }
	if attacker then table.insert(ignore, attacker) end
	if underOnly then
		local below = worldRay(host.Position + dir, -UP * 8, table.clone(ignore))
		if below then splat(below, BLOOD.Size[2]) end
		return
	end
	for _ = 1, count do
		if dropsAlive >= BLOOD.MaxDrops then break end
		local size = pick(BLOOD.Size)
		local drop = take(ballPool, BLOOD.Color, Enum.Material.SmoothPlastic, 0)
		drop.Size = Vector3.new(size, size, size)
		local side = dir:Cross(UP)
		local v = dir * pick(BLOOD.Speed) + UP * pick(BLOOD.Rise) + side * ((math.random() * 2 - 1) * BLOOD.Spread)
		local pos = host.Position + dir * (host.Size.Z / 2)
		drop.CFrame = CFrame.new(pos)
		dropsAlive += 1
		local t0 = os.clock()
		run({
			step = function(now: number, dt: number): boolean
				if now - t0 > BLOOD.DropLife then return false end
				local nextPos = pos + v * dt
				v -= UP * gravity * dt
				local hit = worldRay(pos, nextPos - pos, table.clone(ignore))
				if hit then
					splat(hit, size)
					return false
				end
				pos = nextPos
				drop.CFrame = CFrame.new(pos)
				return true
			end,
			done = function()
				give(drop)
				dropsAlive -= 1
			end,
		})
	end
end

---------------------------------------------------------------------------
-- Cracks, chips and dust
---------------------------------------------------------------------------
local slotAt, emitterFor -- the points and emitters of a contact, below
local function chips(position: Vector3, normal: Vector3, colour: Color3, material: Enum.Material)
	local q = level()
	local count = DEBRIS.Count[q] or 0
	local gravity = workspace.Gravity * 0.8
	for _ = 1, count do
		local size = pick(DEBRIS.Size)
		local chip = take(blockPool, colour, material, 0)
		chip.Size = Vector3.new(size, size * pick(DEBRIS.Flat), size * pick(DEBRIS.Long))
		local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.2
		local v = (normal + spread).Unit * pick(DEBRIS.Speed)
		local spin = Vector3.new(math.random(), math.random(), math.random()) * 12
		local pos, t0 = position + normal * 0.2, os.clock()
		run({
			step = function(now: number, dt: number): boolean
				local t = now - t0
				if t >= DEBRIS.Life then return false end
				v -= UP * gravity * dt
				pos += v * dt
				chip.CFrame = CFrame.new(pos) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				chip.Transparency = math.max(0, (t / DEBRIS.Life - 0.6) / 0.4)
				return true
			end,
			done = function() give(chip) end,
		})
	end
	local D = DEBRIS.Dust
	local puffs = D.Count[q] or 0
	if puffs <= 0 then return end
	nextSlot = nextSlot % CONTACT.Slots + 1
	local slot = slotAt(nextSlot)
	slot.hit.WorldCFrame = CFrame.fromMatrix(position + normal * 0.3, (across(normal)), normal)
	local e = emitterFor(slot, "Rubble", D)
	if not e then return end
	-- toward fog, but never darker than the surface (a dark halo reads as soot)
	local toward = colour:Lerp(D.Color, D.TowardFog)
	e.Color = ColorSequence.new(Color3.new(math.max(colour.R, toward.R), math.max(colour.G, toward.G), math.max(colour.B, toward.B)))
	e.Size = NumberSequence.new(D.Size[1], D.Size[2])
	e:Emit(puffs)
end

-- A painted crack: one decal that grows out from the centre over Draw, stays, then fades.
local function decalCrack(image: string, position: Vector3, normal: Vector3, u: Vector3, v: Vector3, tint: Color3)
	local part = crackPool:take() :: Part
	local decal = part:FindFirstChildOfClass("Decal") :: Decal
	decal.Texture = image
	decal.Color3 = tint
	decal.Transparency = 0
	local angle = math.random() * TAU
	local frame = CFrame.fromMatrix(position + normal * CRACK.Lift, u * math.cos(angle) + v * math.sin(angle), normal)
	local size = pick(CRACK.DecalSize)
	local function grow(g: number)
		part.Size = Vector3.new(size * g, CRACK.Thick, size * g)
		part.CFrame = frame
	end
	grow(CRACK.DecalFrom)
	part.Parent = fxFolder()
	local entry = { parts = { part }, born = os.clock(), retire = false }
	table.insert(cracks, entry)
	run({
		step = function(now: number): boolean
			local age = now - entry.born
			if entry.retire and age < CRACK.Stay then entry.born = now - CRACK.Stay end
			if age <= CRACK.Draw + 0.05 then
				local t = math.clamp(age / CRACK.Draw, 0, 1)
				grow(CRACK.DecalFrom + (1 - CRACK.DecalFrom) * (1 - (1 - t) * (1 - t)))
			end
			if age < CRACK.Stay then return true end
			local fade = (age - CRACK.Stay) / CRACK.Fade
			if fade >= 1 then return false end
			decal.Transparency = fade
			return true
		end,
		done = function()
			give(part)
			local i = table.find(cracks, entry)
			if i then table.remove(cracks, i) end
		end,
	})
end

-- Breaks a surface at a point: jagged dark lines running out from a dark dent, with chips and dust.
function StrikeFX.crack(position: Vector3, normal: Vector3, colour: Color3?, material: Enum.Material?)
	local cap = CRACK.Max[level()] or 0
	if cap <= 0 or tooFar(position) then return end
	for i = 1, #cracks - cap + 1 do
		local old = cracks[i]
		if old then old.retire = true end
	end
	local base = colour or CRACK.Fallback
	local dark = base:Lerp(Color3.new(0, 0, 0), 1 - CRACK.Darken)
	local u, v = across(normal)
	local images: { string } = {}
	for _, id in ASSETS.Cracks do
		local image = assetId(id)
		if image then table.insert(images, image) end
	end
	if CRACK.Painted and #images > 0 then
		decalCrack(images[math.random(#images)], position, normal, u, v, base) -- the image carries its own dark; tinted by the surface
		if level() > 0 then chips(position, normal, base, material or Enum.Material.Slate) end
		return
	end
	local parts: { Part } = {}
	local reach: { number } = {} -- each piece's share of the way out, for drawing the crack outward
	local rays = math.random(CRACK.Rays[1], CRACK.Rays[2])
	local turn = math.random() * TAU
	for r = 1, rays do
		-- one long break through the point, the others shorter and unevenly spaced: equal legs all round read as a spider
		local angle = turn + (if r == 1 then 0 elseif r == 2 then math.pi + (math.random() - 0.5) * 0.7 else math.random() * TAU)
		local dir = u * math.cos(angle) + v * math.sin(angle)
		local share = if r <= 2 then 1 else pick(CRACK.Side)
		local length = pick(CRACK.Length) * share
		local at = if r <= 2 then position else position + (u * math.cos(turn) + v * math.sin(turn)) * ((math.random() - 0.5) * CRACK.Length[1])
		local width = pick(CRACK.Width) * share
		for b = 1, CRACK.Bends do
			local bend = math.rad((math.random() * 2 - 1) * CRACK.Bend)
			dir = (dir * math.cos(bend) + normal:Cross(dir) * math.sin(bend)).Unit
			local seg = length / CRACK.Bends
			local nextAt = at + dir * seg
			local w = width * (1 - (b - 1) / CRACK.Bends * 0.85) * (0.75 + 0.5 * math.random())
			local part = take(blockPool, dark, Enum.Material.SmoothPlastic, 0)
			part.Size = Vector3.new(w, CRACK.Thick, seg + w * 0.5)
			part.CFrame = CFrame.lookAt((at + nextAt) / 2 + normal * CRACK.Lift, nextAt + normal * CRACK.Lift, normal)
			table.insert(parts, part)
			table.insert(reach, b / CRACK.Bends)
			part.Transparency = 1
			at = nextAt
		end
	end
	local entry = { parts = parts, born = os.clock(), retire = false }
	table.insert(cracks, entry)
	if level() > 0 then chips(position, normal, base, material or Enum.Material.Slate) end
	run({
		step = function(now: number): boolean
			local age = now - entry.born
			if entry.retire and age < CRACK.Stay then entry.born = now - CRACK.Stay end
			if age <= CRACK.Draw + 0.05 then
				local out = age / CRACK.Draw
				for i, part in parts do part.Transparency = if reach[i] <= out then 0 else 1 end
			end
			if age < CRACK.Stay then return true end
			local u2 = (age - CRACK.Stay) / CRACK.Fade
			if u2 >= 1 then return false end
			for _, part in parts do part.Transparency = u2 end
			return true
		end,
		done = function()
			for _, part in parts do give(part) end
			local i = table.find(cracks, entry)
			if i then table.remove(cracks, i) end
		end,
	})
end

---------------------------------------------------------------------------
-- Contact: the short stack of layers where a hit lands
---------------------------------------------------------------------------
function slotAt(index: number): Slot
	local slot = slots[index]
	if slot and slot.hit.Parent and slot.ground.Parent then return slot end
	if not (holder and holder.Parent) then
		local part = Instance.new("Part")
		part.Name = "StrikeEmitters"
		plain(part)
		part.Transparency = 1
		part.Size = Vector3.new(0.1, 0.1, 0.1)
		part.CFrame = CFrame.identity
		part.Parent = fxFolder()
		holder = part
		table.clear(slots)
	end
	local hit = Instance.new("Attachment")
	hit.Name = "Hit" .. index
	hit.Parent = holder
	local ground = Instance.new("Attachment")
	ground.Name = "Ground" .. index
	ground.Parent = holder
	slot = { hit = hit, ground = ground, emitters = {} }
	slots[index] = slot
	return slot
end

function emitterFor(slot: Slot, layer: string, spec: any): ParticleEmitter?
	local made = slot.emitters[layer]
	if made then return made end
	local texture = assetId(ASSETS[spec.Asset])
	if not texture then return nil end
	local e = Instance.new("ParticleEmitter")
	e.Name = layer
	e.Enabled = false
	e.Rate = 0
	e.Texture = texture
	e.Color = ColorSequence.new(spec.Color)
	e.LightEmission = 0
	e.LightInfluence = spec.LightInfluence or 0
	e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	e.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	e.Drag = spec.Drag or 0
	e.Acceleration = spec.Acceleration or Vector3.zero
	e.Transparency = NumberSequence.new(spec.Alpha[1], spec.Alpha[2])
	e.ZOffset = spec.ZOffset or 0
	e.EmissionDirection = Enum.NormalId.Top
	if spec.Spin then e.Rotation = NumberRange.new(0, 360) end
	if spec.Velocity then e.Orientation = Enum.ParticleOrientation.VelocityParallel end
	if spec.Flipbook then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = if spec.Ground then slot.ground else slot.hit
	slot.emitters[layer] = e
	return e
end

-- The body that was hit flashes in the strike's colour for an instant (a smooth swell, not a hard flash).
local function flash(target: Model, colour: Color3)
	local F = CONTACT.Flash
	local cap = F.Max[level()] or 0
	local h: Highlight? = nil
	for _, free in flashes do
		if free.Adornee == nil then
			h = free
			break
		end
	end
	if not h then
		if #flashes >= cap then return end
		local made = Instance.new("Highlight")
		made.Name = "StrikeFlash"
		made.OutlineTransparency = 1
		made.DepthMode = Enum.HighlightDepthMode.Occluded
		table.insert(flashes, made)
		h = made
	end
	local light = h :: Highlight
	light.FillColor = colour
	local peak = 1 - (if Schools.reduced() then F.Reduced else F.Alpha)
	light.FillTransparency = 1
	light.Adornee = target
	light.Parent = fxFolder()
	local t0 = os.clock()
	run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= F.In + F.Out or not target.Parent then return false end
			local a = if t < F.In then t / F.In else 1 - (t - F.In) / F.Out
			light.FillTransparency = 1 - peak * a
			return true
		end,
		done = function()
			light.Adornee = nil
			light.FillTransparency = 1
		end,
	})
end

-- Heavies: ink speed lines shoot along the ground under the striker.
local function speedLines(attacker: Model, strength: number, colour: Color3)
	local L = CONTACT.Lines
	local count = L.Count[level()] or 0
	local root = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	if count <= 0 or strength < L.From or not root then return end
	local ground = worldRay(root.Position, -UP * L.Down, { attacker, fxFolder() })
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if not ground or flat.Magnitude < 1e-3 then return end
	flat = flat.Unit
	local side = flat:Cross(UP)
	for _ = 1, count do
		local part = take(blockPool, if L.Tint == "Rim" then colour else L.Color, Enum.Material.SmoothPlastic, 0)
		part.Size = Vector3.new(pick(L.Width), L.Thick, pick(L.Length))
		local base = ground.Position + UP * L.Lift + side * ((math.random() * 2 - 1) * L.Side) + flat * pick(L.Start)
		local t0 = os.clock()
		run({
			step = function(now: number): boolean
				local u = (now - t0) / L.Seconds
				if u >= 1 then return false end
				local at = base + flat * L.Travel * (1 - (1 - u) * (1 - u))
				part.CFrame = CFrame.lookAt(at, at + flat)
				part.Transparency = u ^ 0.7
				return true
			end,
			done = function() give(part) end,
		})
	end
end

-- Where a hit lands: where the blade touches, thrown along the blade's travel (else along the line between the two bodies).
-- True when the strike's school draws its own blood.
local function contact(target: Model, attacker: Model?, region: string?, kind: string): boolean
	local strength = CONTACT.Kinds[kind]
	if not strength then return false end
	local host = hostOf(target, region)
	if not host then return false end
	local q = level()
	local swing = swingOf(attacker)
	local colours = coloursOf(attacker)
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local line = if from then (host.Position - from.Position) else host.CFrame.LookVector
	local blow = if swing and swing.dir then swing.dir elseif line.Magnitude > 1e-3 then line.Unit else UP
	local position = host.Position - blow * 0.6
	if swing then
		-- the point of the blade nearest to the limb: that is where it touches
		local blade = swing.tip - swing.base
		local along = if blade.Magnitude > 1e-3 then math.clamp((host.Position - swing.base):Dot(blade) / blade:Dot(blade), 0, 1) else 1
		local reach = swing.base + blade * along - host.Position
		position = host.Position + (if reach.Magnitude > CONTACT.Reach then reach.Unit * CONTACT.Reach else reach)
	end
	nextSlot = nextSlot % CONTACT.Slots + 1
	local slot = slotAt(nextSlot)
	slot.hit.WorldCFrame = CFrame.fromMatrix(position, (across(blow)), blow)
	local finisher = kind == "finisher"
	if finisher then
		local below = worldRay(host.Position, -UP * 8, { target, fxFolder() })
		if below then
			slot.ground.WorldCFrame = CFrame.new(below.Position)
			if q > 0 then chips(below.Position, below.Normal, surfaceColour(below), below.Material) end
		end
	end
	local bright = Schools.allowFlash(attacker) -- one big flash per strike, few per second on the whole screen
	local ownBlood, ownHit = Schools.hit(attacker, target, position, blow, strength, finisher, bright)
	local school = Schools.rowOf(attacker)
	local bleeds = not ownBlood and (BLOOD.Drops[kind] or 0) > 0
	for layer, spec in CONTACT.Layers do
		local count = spec.Count[q] or 0
		local wanted = count > 0
			and (not spec.Blood or bleeds)
			and (not spec.Finisher or finisher)
			and (not spec.Flash or bright)
			and not (spec.Star and ownHit)
			and not (spec.Dust and school and school.NoDust)
			and not (layer == "Sparks" and school and school.NoSparks)
		local e = if wanted then emitterFor(slot, layer, spec) else nil
		if e and spec.Tint == "Rim" then e.Color = ColorSequence.new(colours.rim) end
		if e then
			local k = lerp(1, spec.Heavy, strength)
			e.Size = NumberSequence.new(spec.Size[1] * k, spec.Size[2] * k)
			e:Emit(math.max(1, math.floor(count * (0.5 + 0.5 * strength) + 0.5)))
		end
	end
	flash(target, colours.rim)
	if attacker then speedLines(attacker, strength, colours.rim) end
	return ownBlood
end

-- A body thrown by a hit: the first wall it meets cracks; a knockdown also cracks the floor it lands on.
local function watchThrow(target: Model, attacker: Model?, reaction: string?)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or tooFar(root.Position) or (CRACK.Max[level()] or 0) <= 0 then return end
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dir = if from then (root.Position - from.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	if dir.Magnitude < 1e-3 then return end
	dir = dir.Unit
	local t0 = os.clock()
	local walled, floored = false, reaction ~= "knockdown"
	local function hitsWorld(hit: RaycastResult?): boolean
		return hit ~= nil and not CollectionService:HasTag(hit.Instance, CRACK.NeverTag)
	end
	run({
		step = function(now: number): boolean
			local t = now - t0
			if not root.Parent then return false end
			if not walled and t <= CRACK.Watch then
				local ignore: { Instance } = { target, fxFolder() }
				if attacker then table.insert(ignore, attacker) end
				local hit = worldRay(root.Position, dir * CRACK.Reach, ignore)
				if hit and hitsWorld(hit) and math.abs(hit.Normal.Y) < 0.55 then
					walled = true
					StrikeFX.crack(hit.Position, hit.Normal, surfaceColour(hit), hit.Material)
				end
			end
			if not floored and t >= CRACK.FloorAfter then
				floored = true
				local hit = worldRay(root.Position, -UP * 6, { target, fxFolder() })
				if hit and hitsWorld(hit) and hit.Normal.Y >= 0.55 then
					StrikeFX.crack(hit.Position, hit.Normal, surfaceColour(hit), hit.Material)
				end
			end
			return (not walled and t <= CRACK.Watch) or not floored
		end,
		done = function() end,
	})
end

local function onHit(target: any, attacker: any, region: any, _: any, finisher: any, info: any)
	if typeof(target) ~= "Instance" or not target:IsA("Model") then return end
	local kind = if type(info) == "table" and type(info.kind) == "string" then info.kind else "light"
	local reaction = if type(info) == "table" and type(info.reaction) == "string" then info.reaction else nil
	local by = if typeof(attacker) == "Instance" and attacker:IsA("Model") and attacker ~= target then attacker else nil
	if finisher == true then kind = "finisher" end
	local where = if type(region) == "string" then region else nil
	if not contact(target, by, where, kind) then StrikeFX.blood(target, by, where, kind) end
	if finisher == true or (reaction and CRACK.Reactions[reaction]) then
		watchThrow(target, by, if finisher == true then "knockdown" else reaction)
	end
end

---------------------------------------------------------------------------
-- The one loop: runs only while something is alive
---------------------------------------------------------------------------
-- Where the animation had the blade between two frames on screen, joined to where the screen really showed it at both.
local function betweenOf(body: Model, root: BasePart, from: number, to: number, tip0: Vector3, base0: Vector3, tip1: Vector3, base1: Vector3): ((share: number) -> (Vector3?, Vector3?))?
	local frame = root.CFrame
	local a0, b0 = swingWay.at(body, from)
	local a1, b1 = swingWay.at(body, to)
	if not (a0 and b0 and a1 and b1) then return nil end
	local baseOff0, baseOff1 = base0 - frame * a0, base1 - frame * a1
	local tipOff0, tipOff1 = tip0 - frame * b0, tip1 - frame * b1
	return function(share: number): (Vector3?, Vector3?)
		local a, b = swingWay.at(body, from + (to - from) * share)
		if not a or not b then return nil, nil end
		return frame * a + baseOff0:Lerp(baseOff1, share), frame * b + tipOff0:Lerp(tipOff1, share)
	end
end

local begins: { [any]: { frame: number, peak: number } } = setmetatable({}, { __mode = "k" }) :: any -- by clip
-- The frame of the move at which its cut begins, so that nothing before it is drawn, and its fastest frame's way.
local function beginFor(body: Model): { frame: number, peak: number }?
	local clip, from, to = swingWay.clip(body)
	if not clip then return nil end
	local known = begins[clip]
	if not known then
		local tips, bases = {}, {}
		for i = 0, math.floor((to - from) * CUT.Fine) do
			local base, tip = swingWay.at(body, from + i / CUT.Fine)
			if not base or not tip then return nil end
			tips[i + 1], bases[i + 1] = tip, base
		end
		if #tips < 2 then return nil end
		local first, peak = beginOf(tips, bases)
		known = { frame = from + (first - 1) / CUT.Fine, peak = peak }
		begins[clip] = known
	end
	return known
end

-- One more frame of a swing: follows the blade, and draws the part of its way that cuts.
local function sample(s: Sampling, now: number, dt: number)
	local tip, base = s.a1.WorldPosition, s.a0.WorldPosition
	if s.ribbon then hideTrail(s.trail) end
	local path, root = s.path, s.root
	local whole = path.tips
	local frame, between, begin = nil, nil, nil
	if swingWay and s.body and root then
		frame = swingWay.frame(s.body)
		begin = beginFor(s.body)
		local seen = s.seen
		if frame and begin and #whole == 0 then
			s.seen = { frame = frame, tip = tip, base = base }
			if frame <= begin.frame then return end -- still the wind-up
			local join = if seen then betweenOf(s.body, root, seen.frame, frame, seen.tip, seen.base, tip, base) else nil
			if seen and join then
				-- the cut began since the last frame: from there
				local share = (begin.frame - seen.frame) / (frame - seen.frame)
				local b, t = join(share)
				if b and t then
					follow(path, nil, t, b, 0)
					s.frame = begin.frame
					dt *= 1 - share
				end
			end
		end
		if frame and s.frame and #whole > 0 and frame - s.frame < 0.01 then
			-- the blow has landed and the animation holds still for a moment: the cut goes on after it
			s.held = (s.held or 0) + dt
			if s.held < CUT.Freeze then return end
		else
			s.held = 0
		end
		if frame and s.frame and frame > s.frame and #whole > 0 then between = betweenOf(s.body, root, s.frame, frame, whole[#whole], path.bases[#whole], tip, base) end
	end
	local change = follow(path, if root then root.Position + UP * CUT.Pivot else nil, tip, base, dt, if between then frame - s.frame else nil, between, if begin then begin.peak else nil)
	if path.waited == 0 then s.frame = frame end
	if path.tips ~= whole then s.fed = 1 end -- a whirl's next round: the path starts anew
	if not change then return end
	if change == "new" and not s.ribbon and RIB.Enabled then s.ribbon = takeRibbon() end
	local first, last = path.first, path.last
	s.tips = table.move(path.tips, first, last, 1, {})
	s.bases = table.move(path.bases, first, last, 1, {})
	local school = s.school or Schools.begin(s.body, strengthOf(s.life), s.tips[1])
	s.school = school
	if school then
		-- they need no finer steps than CUT.Way
		local way, seconds = 0, 0
		for i = math.max(first, s.fed + 1), last do
			local before = path.tips[i - 1]
			local studs = if before then (path.tips[i] - before).Magnitude else 0
			way += studs
			seconds += if before then studs / math.max(path.speeds[i - 1], 1e-3) else dt
			if way >= CUT.Way or i == last or i == first then
				Schools.feed(school, path.tips[i], path.bases[i], seconds)
				way, seconds = 0, 0
			end
		end
		s.fed = math.max(s.fed, last)
	end
	local ribbon = s.ribbon
	if ribbon and #s.tips >= 2 then
		local gone = letGoOf(s)
		local u = if gone then math.min((now - gone) / s.colours.cut.Linger[1], 1) else 0
		local way = if isThrust(s.tips, s.bases) then thrustWay(s.tips, s.bases) else nil
		if way then
			layGust(ribbon, s.tips[#s.tips], way, strengthOf(s.life), s.colours, u)
		else
			layRibbon(ribbon, s.tips, s.bases, strengthOf(s.life), s.colours, u, nil, Vector3.zero)
		end
	end
	if path.over then emitWind(s) end
end

local function step(dt: number)
	local now = os.clock()
	for trail, s in sampling do
		-- a fighter removed mid-swing takes the trail along inside its model: the trail still has a parent then
		if not trail:IsDescendantOf(workspace) then
			dropSampling(trail)
		elseif #s.path.tips < CUT.Most then
			sample(s, now, dt)
		end
	end
	local i = 1
	while i <= #effects do
		local effect = effects[i]
		local ok, alive = pcall(effect.step, now, dt)
		if ok and alive then
			i += 1
		else
			effect.done()
			effects[i] = effects[#effects]
			effects[#effects] = nil
		end
	end
	-- splats fade out on their own clock (they are not effects: nothing moves)
	local S = BLOOD.Splat
	local j = 1
	while j <= #splats do
		local entry = splats[j]
		local age = now - entry.born
		if age >= S.Stay + S.Fade then
			give(entry.part)
			table.remove(splats, j)
		else
			if age > S.Stay then entry.part.Transparency = 0.05 + 0.95 * (age - S.Stay) / S.Fade end
			j += 1
		end
	end
end

function StrikeFX.start()
	if started then return end
	started = true
	Schools.init({ run = run, folder = fxFolder, ray = worldRay, level = level })
	stepConnection = RunService.Heartbeat:Connect(step)
	table.insert(connections, workspace.DescendantAdded:Connect(hookTrail))
	for _, other in Players:GetPlayers() do
		if other.Character then
			for _, inst in other.Character:GetDescendants() do hookTrail(inst) end
		end
	end
	local remote = ReplicatedStorage:WaitForChild("CombatRemote", 30)
	if remote and remote:IsA("RemoteEvent") then
		table.insert(connections, remote.OnClientEvent:Connect(function(event: any, ...: any)
			if event == "Hit" then onHit(...) end
		end))
	end
end

function StrikeFX.stop()
	started = false
	for _, c in connections do c:Disconnect() end
	table.clear(connections)
	for trail, c in hooked do
		c:Disconnect()
		hooked[trail] = nil
	end
	for trail in sampling do dropSampling(trail) end
	if stepConnection then stepConnection:Disconnect() end
	stepConnection = nil
	for _, effect in effects do effect.done() end
	table.clear(effects)
	Schools.stop()
	for _, entry in splats do give(entry.part) end
	table.clear(splats)
	for _, light in flashes do light:Destroy() end
	table.clear(flashes)
	if holder then holder:Destroy() end
	holder = nil
	if ribbonHolder then ribbonHolder:Destroy() end
	ribbonHolder = nil
	table.clear(freeRibbons)
	ribbonsAlive = 0
	table.clear(slots)
	table.clear(lastSwing)
end

StrikeFX.newPath, StrikeFX.follow, StrikeFX.beginOf = newPath, follow, beginOf -- for the test on the real moves (strikeschools/test/moves)

function StrikeFX.stats(): { effects: number, wind: number, drops: number, splats: number, cracks: number }
	return { effects = #effects, wind = windAlive, drops = dropsAlive, splats = #splats, cracks = #cracks }
end

return StrikeFX
]=] })
table.insert(NEW, { path = 'ServerScriptService.StrikeSchoolServer', class = 'Script', source = [=[
--!strict
-- Purpose: says which school of magic a character's sword strikes are drawn in (server). Looks only: no timing, range or damage depends on it.
-- Dependencies: StrikeData.Schools (the known schools and the attribute's name).
-- Public: ServerStorage.StrikeSchool:Invoke(subject: Player | Model, school: string?) -> (ok, message). A Player keeps it over respawns; nil = plain white.
-- Put this Script in ServerScriptService, named "StrikeSchoolServer".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local SCHOOLS = require(ReplicatedStorage:WaitForChild("StrikeData")).Schools

local kept: { [Player]: string } = {}

local function set(subject: any, school: any): (boolean, string)
	if school ~= nil and not (type(school) == "string" and SCHOOLS.Rows[school]) then return false, "Unknown school." end
	if typeof(subject) ~= "Instance" then return false, "Nobody to set it on." end
	if subject:IsA("Player") then
		kept[subject] = school
		if subject.Character then subject.Character:SetAttribute(SCHOOLS.Attribute, school) end
		return true, ""
	end
	if not (subject:IsA("Model") and subject:FindFirstChildOfClass("Humanoid")) then return false, "Not a character." end
	subject:SetAttribute(SCHOOLS.Attribute, school)
	return true, ""
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		if kept[player] then character:SetAttribute(SCHOOLS.Attribute, kept[player]) end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do watch(player) end
Players.PlayerRemoving:Connect(function(player: Player) kept[player] = nil end)

local hook = Instance.new("BindableFunction")
hook.Name = "StrikeSchool"
hook.OnInvoke = set
hook.Parent = ServerStorage
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
	Gold = hex("#C2A059"), -- hope. Rule 3: gold is earned
	OnWine = hex("#14110F"), -- text on a wine fill
]=], [=[
	Gold = hex("#C2A059"), -- hope. Rule 3: gold is earned
	CastGold = hex("#FFD275"), -- magic being cast (owner, Dec 21: "ethereal gold"): Gold's hue lit from inside; effects only, not UI
	OnWine = hex("#14110F"), -- text on a wine fill
]=] }, { [=[
	Wax = hex("#8F3C3C"),
}
]=], [=[
	Wax = hex("#8F3C3C"),
}
-- Sword strikes (owner, Dec 21-22: plain white, with a look per school of magic). Effects only, never UI.
UI.Strike = {
	Cut = hex("#FFFFFF"), -- the plain strike
	FireDeep = hex("#801405"), Fire = hex("#F25210"), FireHot = hex("#FFAE40"), FireCore = hex("#FFEBBF"),
	Storm = hex("#B8B4E8"), StormGlow = hex("#9985FF"), StormCore = hex("#F7F5FF"), StormLight = hex("#7A55FF"),
	SeaDeep = hex("#1A476B"), Sea = hex("#3D8AAD"), SeaPale = hex("#9ED6E6"), SeaFoam = hex("#F0F7F5"),
	Frost = hex("#8CC4DC"), FrostPale = hex("#DCF0F7"), -- a creature's cold breath and its ice
	Holy = UI.Color.CastGold, HolyLight = hex("#FFA63D"), HolyCore = hex("#FFF0CC"), -- the light it throws (orange, or grass turns olive), the hot middle
	Blood = hex("#1A0710"), BloodEdge = hex("#7C1F5E"), BloodGlow = hex("#4A1A66"), -- near-black with a faint glow (owner's pick, Dec 22); never red
}
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[

-- [ElysiumMagic] for testing healing: breaks every limb region of your character
]=], [=[

-- [ElysiumStrikes] draws your sword strikes (or, with who = "npcs", those of every fighter without a player) in one school; "plain" = white
handlers.StrikeSchool = function(player, school, who)
	local hook = ServerStorage:FindFirstChild("StrikeSchool")
	if not hook then return { ok = false, msg = "Strike schools are not installed." } end
	local id = if school ~= "plain" then school else nil
	if who ~= "npcs" then
		local ok, reason = hook:Invoke(player, id)
		return { ok = ok, msg = if ok then "Your strikes: " .. tostring(school) .. "." else reason }
	end
	local count = 0
	for _, hum in ipairs(workspace:GetDescendants()) do
		local model = hum:IsA("Humanoid") and hum.Parent
		if model and model:GetAttribute("Weapon") and not game:GetService("Players"):GetPlayerFromCharacter(model) then
			local ok, reason = hook:Invoke(model, id)
			if not ok then return { ok = false, msg = reason } end
			count += 1
		end
	end
	return { ok = true, msg = ("%d fighters now strike: %s."):format(count, tostring(school)) }
end

-- [ElysiumMagic] for testing healing: breaks every limb region of your character
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
	end -- [ElysiumMagic] end
]=], [=[
	end -- [ElysiumMagic] end
	-- [ElysiumStrikes] every school in StrikeData.Schools.Order is listed here by itself
	local okStrikes, strikeData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("StrikeData")) end)
	if okStrikes and type(strikeData) == "table" and strikeData.Schools then
		local schools = { { id = "plain", name = "Plain" } }
		for _, id in ipairs(strikeData.Schools.Order) do table.insert(schools, { id = id, name = strikeData.Schools.Rows[id].Name }) end
		for i, who in ipairs({ { name = "Force my strike school", caption = "HOW YOUR SWORD STRIKES LOOK" }, { name = "Force NPC strike school", caption = "THE SAME FOR EVERY SPAWNED FIGHTER", id = "npcs" } }) do
			local buttons = {}
			for _, school in ipairs(schools) do
				table.insert(buttons, { text = school.name, width = 62, onClick = function() call("StrikeSchool", school.id, who.id) end })
			end
			row(tl, who.name, nil, who.caption, buttons, 37 + i)
		end
	end
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MenuClient', hunks = { { [=[
	end, { LayoutOrder = 13, Parent = side })
	spacer(20, 6)
]=], [=[
	end, { LayoutOrder = 13, Parent = side })
	-- read by StrikeSchools: reduced = no hard light flashes from strikes
	UI.choice("Flashes", { { "Full", false }, { "Reduced", true } }, player:GetAttribute("ReducedFlashing") == true, function(v)
		player:SetAttribute("ReducedFlashing", v)
	end, { LayoutOrder = 14, Parent = side })
	spacer(20, 6)
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("StrikeSchoolsInstallBackup") or Instance.new("Folder")
backup.Name = "StrikeSchoolsInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("StrikeSchoolsInstallReport") or Instance.new("StringValue")
rv.Name = "StrikeSchoolsInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[StrikeSchoolsInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

