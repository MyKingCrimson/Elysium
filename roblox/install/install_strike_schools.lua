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
local LEAD = CFG.Keying.TrailLead or 2 -- frames before HitStart in which the trail comes on (CombatClient)
local STRIKES = 2 -- and from so many frames before HitStart on its fastest moment is the blow, not the wind-up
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
		local pose, roll, yaw, lunge, drop = Clips.sample(s.clip, index / GRID, scratch)
		pose.yaw = yaw
		local base, tip = K.striker(STOCK, pose, s.wdef, s.move.src, roll)
		pose.yaw = nil
		if not base then return nil end
		-- a weapon's own blow also steps aside and sinks (WeaponStyles)
		local forward = if s.clip.settle then Vector3.new(Clips.track(s.clip.side, index / GRID), -drop, -lunge) else Vector3.new(0, 0, -(lunge or 0))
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
	local from, to = math.max(0, clip.marks.HitStart - LEAD) * GRID, (clip.marks.HitEnd + CFG.Keying.FollowFrames) * GRID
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

-- The clip shown, the frames its trail is on for (together they say where the whole cut will go) and the frame from which its fastest moment is the blow.
function SwingWay.clip(char: Model): (any, number, number, number)
	local s = swings[char]
	if not s then return nil, 0, 0, 0 end
	return s.clip, math.max(0, s.clip.marks.HitStart - LEAD), s.clip.marks.HitEnd + CFG.Keying.FollowFrames, s.clip.marks.HitStart - STRIKES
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeHeavy', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the pieces every heavy strike is made of (client): a band behind the blade, a contact shape, pictures on the ground, light on the grass, the screen, air that bends, a body that is dragged or pressed, a beat that comes later.
-- Dependencies: StrikeSchools lends its beams, bursts and loop (install, through StrikeCombos). CharacterLayers (optional). Used by every heavy strike; every number is in their rows of StrikeComboData.
-- Public: the functions in the table at the end; install(kit), stop().

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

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
-- The cut: a band of pictures behind the blade (row.Wake). W.Crescent = pointed at both ends, and its tail runs after its head when the blade has passed.
---------------------------------------------------------------------------
-- Through four points in a row: the way between the middle two.
local function flow(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, f: number): Vector3
	return p1 + ((p2 - p0) * f + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * (f * f) + (p1 * 3 - p0 - p2 * 3 + p3) * (f * f * f)) * 0.5
end

local function band(cut: any)
	local row = cut.row
	local W = row.Wake
	local most = W.Pieces[kit.host.level()]
	if most == 0 or not kit.claim(W) then return end
	local tips: { Vector3 }, insides: { Vector3 }, along: { number }, paces: { number } = {}, {}, {}, {}
	cut.tips, cut.insides, cut.along, cut.paces = tips, insides, along, paces
	local start = math.random()
	local layers: { { links: { any }, spec: any } } = {}
	for _, spec in W.Layers do
		if kit.host.level() < (spec.From or 0) then continue end
		local links = {}
		local emission = if kit.isNight() then spec.Night or spec.Emission else spec.Emission
		for i = 1, most do links[i] = kit.takeLink(kit.image(spec.Picture), if spec.Dull and kit.isNight() then spec.Tint:Lerp(Color3.new(), spec.Dull) else spec.Tint, emission, spec.Z, 1) end
		table.insert(layers, { links = links, spec = spec })
	end
	local over: number? = nil
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			if (cut.done or cut.halted) and not cut.held and not over then over = now end -- halted: the school lets it go before the swing is over; held: it stays until the school lets go
			local u = if over then (now - over) / (W.Life * (cut.quick or 1)) else 0 -- quick: an answered cut is gone sooner
			if u >= 1 then return false end
			local n = #tips
			if n < 3 then return over == nil end
			local camera = workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else tips[n] + UP * 100
			local own = kit.rootOf(cut.body)
			local sight = if own then own.Position + UP * 0.6 - eye else nil
			-- even pieces over the whole way, however many points it has
			local total = along[n]
			local shown = math.min(most, math.max(2, math.ceil(total / W.Piece)))
			local at, frames, s0s, strong = 1, {}, {}, {}
			for k = 0, shown do
				local want = total * k / shown
				while at < n - 1 and along[at + 1] < want do at += 1 end
				local f = math.clamp((want - along[at]) / math.max(along[at + 1] - along[at], 1e-4), 0, 1)
				local b0, b3 = math.max(1, at - 1), math.min(n, at + 2)
				frames[k + 1] = { tip = flow(tips[b0], tips[at], tips[at + 1], tips[b3], f), inside = flow(insides[b0], insides[at], insides[at + 1], insides[b3], f) }
				if cut.move then frames[k + 1] = { tip = cut.move * frames[k + 1].tip, inside = cut.move * frames[k + 1].inside } end -- a swing that stays can be carried elsewhere
				s0s[k + 1] = want
				strong[k + 1] = lerp(W.Slow or 0.1, 1, lerp(paces[at] or 1, paces[at + 1] or 1, f)) -- as strong as the blade was fast there
			end
			-- a blade that swings back before it cuts makes a sharp corner: the band begins after it
			local from = 0
			for k = 2, math.floor(shown * 0.6) do
				local x, y = frames[k].tip - frames[k - 1].tip, frames[k + 1].tip - frames[k].tip
				if unit(x, UP):Dot(unit(y, UP)) < W.Corner then from = s0s[k] end
			end
			local to = total
			if W.Crescent then
				-- and where it turns back after the cut, the cut is over
				for k = math.floor(shown * 0.6) + 1, shown do
					local x, y = frames[k].tip - frames[k - 1].tip, frames[k + 1].tip - frames[k].tip
					if unit(x, UP):Dot(unit(y, UP)) < 0.6 then
						to = s0s[k]
						break
					end
				end
				from = lerp(from, to, 0.85 * u ^ 1.5)
			end
			-- a swing that is made again: only its stretch behind the blade is there
			if cut.sweep then
				local first, last = from, to
				to = lerp(first, last, cut.sweep)
				from = lerp(first, last, math.max(0, cut.sweep - (cut.trails or 1)))
			end
			for _, layer in layers do
				local spec = layer.spec
				local gone = math.clamp(u / spec.Ends, 0, 1)
				for i, link in layer.links do
					local a, b = frames[i], frames[i + 1]
					if not a or not b or s0s[i] >= to - 1e-3 then
						link.beam.Enabled = false
						continue
					end
					local before, after = (frames[i - 1] or a).tip, (frames[i + 2] or b).tip
					local x0, x1 = unit(b.tip - before, UP), unit(after - a.tip, UP)
					local grown = 1 + W.Swell * u
					local function lay(p: any, x: Vector3, s: number, strength: number): (CFrame, number, number)
						local inn = p.inside - p.tip
						inn = unit(inn - x * inn:Dot(x), aside(x))
						-- a level cut is seen on its edge from behind the player: the band leans a little toward the eye, its outer edge stays on the blade's path
						local side = unit(x:Cross(eye - p.tip), inn)
						inn = unit(inn:Lerp(if side:Dot(inn) < 0 then -side else side, W.Lean), inn)
						-- thin where the cut began, full behind the blade
						local full = math.clamp((s - from) / math.max(total - from, 1e-3) / 0.4, 0, 1) * math.clamp((total - s) / 0.8 + 0.35, 0, 1)
						if W.Crescent then
							local k = math.clamp((s - from) / math.max(to - from, 1e-3), 0, 1)
							full = math.max(0, math.sin(math.pi * k ^ 1.35)) ^ 0.9
						end
						full *= strength
						-- thin where it would lie over the one who cuts, as this player sees them
						if sight then
							local reach = p.tip + inn * 0.8 - eye
							local f = reach:Dot(sight) / sight:Dot(sight)
							full *= math.clamp(((reach / math.max(f, 0.1) - sight).Magnitude - W.Clear[1]) / (W.Clear[2] - W.Clear[1]), W.Clear[3], 1)
						end
						local wide = spec.Wide * (cut.wide or 1) * (0.08 + 0.92 * full) * grown
						return CFrame.fromMatrix(p.tip + inn * (wide / 2 - spec.Out * grown), x, inn), wide, full
					end
					local c0, w0, f0 = lay(a, x0, s0s[i], strong[i])
					local c1, w1, f1 = lay(b, x1, s0s[i + 1], strong[i + 1])
					link.a0.WorldCFrame, link.a1.WorldCFrame = c0, c1
					local bow = (b.tip - a.tip).Magnitude / 3
					link.beam.CurveSize0, link.beam.CurveSize1 = bow, bow
					link.beam.FaceCamera = false
					link.beam.Brightness = spec.Bright or 1
					if cut.dim then link.beam.Color = ColorSequence.new(spec.Tint:Lerp(cut.dim, cut.dims or 0)) end
					link.beam.Width0, link.beam.Width1 = w0, w1
					link.beam.TextureLength = (s0s[i + 1] - s0s[i]) / W.Picture
					link.beam:SetTextureOffset((start + s0s[i] / W.Picture + (spec.Flow or 0) * (now - t0)) % 1)
					local clear = 1 - (1 - spec.Alpha) * (1 - gone) ^ 1.3 * (cut.faint or 1) -- faint: it went through nobody
					-- a swing that stays gives way to the weapon that is raised again
					if cut.veil then f0, f1 = f0 * cut.veil(a.tip:Lerp(a.inside, 0.5)), f1 * cut.veil(b.tip:Lerp(b.inside, 0.5)) end
					link.beam.Transparency = NumberSequence.new(1 - (1 - clear) * f0 ^ (spec.Solid or 0.8) :: number, 1 - (1 - clear) * f1 ^ (spec.Solid or 0.8) :: number)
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
	if s.paces then s.paces[n + 1] = s.pace or 1 end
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

-- How far a mark of `long` studs may run from `at` along `way`: a thrust's mark stops before the one who thrusts.
local function room(attacker: Model?, at: Vector3, way: Vector3, long: number): number
	local root = if attacker then kit.rootOf(attacker) else nil
	if not root then return long end
	local to = root.Position - at
	local off = to - way * to:Dot(way)
	return if to:Dot(way) > 0 and off.Magnitude < 2 then math.clamp(to:Dot(way) - 1, 0.3, long) else long
end

-- Which side of the struck one the weapon and the one who holds it are on, seen along `right`: -1 or 1, 0 when there is none to see.
-- What a school leaves hanging in a pause goes to the other side, so that the blow that comes can be read. was: the answer before; it
-- changes only when they are clearly on the other side.
local function armed(attacker: Model?, at: Vector3, right: Vector3, was: number?): number
	local tip = if attacker then attacker:FindFirstChild("TrailTip", true) else nil
	local root = if attacker then kit.rootOf(attacker) else nil
	if not tip or not tip:IsA("Attachment") or not root then return 0 end
	local off = ((tip.WorldPosition + (tip.Parent :: BasePart).CFrame.Position + root.Position) / 3 - at):Dot(right)
	if was and was ~= 0 and math.abs(off) < 0.5 then return was end
	return if off < 0 then -1 else 1
end

-- How much of something at p may be seen where it stands before `behind`, as this player sees them: 0 within `near` studs of it on the screen.
local function before(V: any, behind: Vector3, p: Vector3, near: number): number
	local camera = workspace.CurrentCamera
	if not camera then return 1 end
	local eye = camera.CFrame.Position
	local sight = behind - eye
	local f = (p - eye):Dot(sight) / math.max(sight:Dot(sight), 1e-3)
	if f > 1.06 or f < 0.05 then return 1 end
	local off = ((p - eye) / f - sight).Magnitude
	return math.clamp((off - near) / V.Soft, 0, 1)
end

-- The same for the one who strikes, both hands and the raised weapon, so that the next blow can be read. V = { Sight, Near, Soft, Weapon }
local function reads(V: any, attacker: Model?): (p: Vector3) -> number
	local tip = if attacker then attacker:FindFirstChild("TrailTip", true) else nil
	local striker = if attacker then kit.rootOf(attacker) else nil
	return function(p: Vector3): number
		if not striker then return 1 end
		local left = before(V, striker.Position + UP * 0.9, p, V.Sight)
		if left > 0 then left *= before(V, striker.Position - UP * 0.6, p, V.Sight) end
		if left > 0 and tip and tip:IsA("Attachment") then
			local a, b = tip.WorldPosition, (tip.Parent :: BasePart).CFrame.Position
			for _, k in V.Weapon do
				if left > 0 then left *= before(V, a:Lerp(b, k), p, V.Near) end
			end
		end
		return left
	end
end

-- The contact itself: a lens of light along the cut, whole for two frames, then it closes to a line.
local function gash(row: any, at: Vector3, along: Vector3, size: number, attacker: Model?)
	local G = row.Gash
	local back, fore = room(attacker, at, -along, G.Long * size * 2), room(attacker, at, along, G.Long * size * 2)
	local light = kit.takeLink(kit.image("StrikeGlow"), G.Tint, G.Emission, 1.8, 1)
	local shade = if kit.host.level() >= 1 then kit.takeLink(kit.image("StrikeGlow"), row.ShadeTint, 0, 1.5, 1) else nil
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= G.Life then return false end
			local u = math.max(0, t - G.Holds) / (G.Life - G.Holds)
			for i, link in { light, shade } do
				local far = G.Long * size * (1 + 0.35 * u) * (if i == 1 then 1 else 1.12)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(at - along * math.min(far, back), along, aside(along)), CFrame.fromMatrix(at + along * math.min(far, fore), along, aside(along))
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

-- Air that wavers, in the only way the engine offers: clear glass bends what lies behind it (transparency above 1 together with a
-- Highlight, from graphics level 8 up; below quality 2 there is none). Glass hides beams and
-- particles behind it, so it stands on the far side of what burns, seen from this player's eye, and comes when the flames have gone.
local air: { model: Model?, light: Highlight?, free: { BasePart }, alive: number } = { free = {}, alive = 0 }

local function lens(): BasePart
	local model = air.model
	if not model or not model.Parent then
		local made, light = Instance.new("Model"), Instance.new("Highlight")
		made.Name = "StrikeAir"
		light.FillTransparency, light.OutlineTransparency = 1, 1
		light.DepthMode = Enum.HighlightDepthMode.Occluded
		light.Parent = made
		made.Parent = workspace
		air.model, air.light, model = made, light, made
	end
	local part = table.remove(air.free)
	if not part then
		part = Instance.new("Part")
		part.Name, part.Shape, part.Material = "StrikeAir", Enum.PartType.Ball, Enum.Material.Glass
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	end
	part.Transparency = 4
	part.Parent = model
	return part
end

local function waver(row: any, at: () -> Vector3?, size: number, life: number)
	local A = row.Air
	local last = at()
	if not last then return end
	if air.alive >= A.Most[kit.host.level()] then return end
	air.alive += 1
	local part = lens()
	if air.light then air.light.Enabled = true end
	local t0, seed = os.clock(), math.random() * 9
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / life
			if u >= 1 then return false end
			last = at() or last
			local camera = workspace.CurrentCamera
			local sight = unit(last - (if camera then camera.CFrame.Position else last), UP)
			local far = size * math.max(0.05, math.max(0, math.sin(math.pi * u)) ^ 0.6)
			part.Size = Vector3.new(far, far, far)
			part.CFrame = CFrame.new(last + sight * (A.Beyond + far * 0.5) + UP * (A.Rise * (now - t0)) + aside(sight) * (0.3 * math.sin(now * 5 + seed)))
			return true
		end,
		done = function()
			air.alive -= 1
			part.Parent = nil
			table.insert(air.free, part)
			if air.alive <= 0 and air.light then air.light.Enabled = false end
		end,
	})
end

---------------------------------------------------------------------------
-- A body that is dragged or pressed: this client's picture of it only, through CharacterLayers (CombatClient poses every joint with it)
---------------------------------------------------------------------------
type Pull = { joints: { [string]: { number } }, sink: number }
local pulls: { [Model]: Pull } = {}
local layers: any = nil
local pulling: RBXScriptConnection? = nil

local function pullOf(body: Model): Pull
	local mine = pulls[body]
	if not mine then
		mine = { joints = {}, sink = 0 }
		pulls[body] = mine
	end
	if pulling or not layers then return mine end
	-- after ConditionClient has written this frame's layers (RenderStepped), before CombatClient reads them (PreSimulation)
	pulling = RunService.PreAnimation:Connect(function()
		for who, p in pulls do
			-- whoever strikes or guards is never moved: what they are about to do must stay readable
			local phase = who:GetAttribute("CombatPhase")
			if phase ~= nil and phase ~= "idle" then continue end
			local state = layers.get(who)
			for name, joint in p.joints do
				-- a broken arm or a hand on a wound that holds the joint harder keeps it
				if joint[4] > (state.overW[name] or 0) then
					state.over[name] = joint
					state.overW[name] = joint[4]
				end
			end
			state.drop = math.max(state.drop, p.sink)
		end
	end)
	return mine
end

-- A joint goes towards a pose (WeaponAnims' angles) by weight.
local function pull(body: Model, key: string, angles: { number }, weight: number)
	pullOf(body).joints[key] = { angles[1], angles[2], angles[3], weight }
end

local LEG = 1.2 -- studs of a thigh, and of a shin
-- Knees that give way by so many studs; the feet stay where they are.
local function buckle(body: Model, studs: number)
	local mine = pullOf(body)
	mine.sink = studs
	local a = math.deg(math.acos(math.clamp(1 - studs / (2 * LEG), 0.3, 1)))
	local weight = math.clamp(studs / 0.2, 0, 1)
	for _, side in { "R", "L" } do
		pull(body, side .. "H", { a, 0, 0 }, weight)
		pull(body, side .. "K", { -2 * a, 0, 0 }, weight)
		pull(body, side .. "A", { a, 0, 0 }, weight)
	end
end

local function letGo(body: Model)
	pulls[body] = nil
	-- CharacterLayers' tables are only rebuilt near the camera
	local state = if layers then layers.peek(body) else nil
	if state then state.over, state.overW, state.drop = {}, {}, 0 end
	if pulling and not next(pulls) then
		pulling:Disconnect()
		pulling = nil
	end
end

StrikeHeavy.waver, StrikeHeavy.pull, StrikeHeavy.buckle, StrikeHeavy.letGo = waver, pull, buckle, letGo
StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.aside = lerp, between, unit, around, aside
StrikeHeavy.onGround, StrikeHeavy.limbOf, StrikeHeavy.shed, StrikeHeavy.sprinkle = onGround, limbOf, shed, sprinkle
StrikeHeavy.after, StrikeHeavy.gash, StrikeHeavy.room, StrikeHeavy.armed, StrikeHeavy.aged = after, gash, room, armed, aged
StrikeHeavy.before, StrikeHeavy.reads = before, reads
StrikeHeavy.band, StrikeHeavy.feed, StrikeHeavy.cutOf = band, feed, cutOf
StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share = shades, grade, share

function StrikeHeavy.install(lent: any)
	kit = lent
	local found = (script.Parent :: Instance):FindFirstChild("CharacterLayers")
	layers = if found then require(found) :: any else nil
end

function StrikeHeavy.stop()
	if screen then screen:Destroy() end
	screen = nil
	table.clear(shades)
	table.clear(cuts)
	for body in table.clone(pulls) do letGo(body) end
	if air.model then air.model:Destroy() end
	for _, part in air.free do part:Destroy() end
	air = { free = {}, alive = 0 }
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
	local freed = 0
	local mine: Hung = { called = nil, off = off, last = root.Position, side = right * (spot[1] * m.side) }
	m.hung[n] = mine
	local wound = info.position - root.Position
	local reads = StrikeHeavy.reads(row.Reads, info.attacker)
	local tie = 0
	local lean = unit(-right * (spot[1] * m.side) * 0.55 - UP, UP) -- its tail points down at them
	local night = kit.isNight()
	local picture = kit.image("StormMark")
	local links = { kit.takeLink(picture, row.Tint, if night then row.GlowNight else row.GlowDay, 0.1, 1) }
	if kit.host.level() >= 1 then links[2] = kit.takeLink(picture, row.ShadeTint, 0, 0, 1) end
	local t0 = os.clock()
	local spark = t0 + K.Sparks
	kit.host.run({
		step = function(now: number, dt: number): boolean
			if root:IsDescendantOf(workspace) then mine.last = root.Position end
			local t = now - t0
			if not mine.called and now - m.last > row.Hang + K.OneByOne * (n - 1) then mine.called, mine.fades = now, true end
			local settled = math.clamp((t - 0.05) / K.Settles, 0, 1)
			if now - m.last < K.Calm then
				freed = 0
			elseif not mine.called and not m.still then
				-- between two strings it drifts to where no weapon is: that one is the thing to watch
				freed = -StrikeHeavy.armed(info.attacker, mine.last, right, -freed)
				mine.off = mine.off:Lerp(right * (K.Free[n][1] * freed) + UP * K.Free[n][2] + ahead * K.Free[n][3], math.min(1, dt * K.Drifts))
			end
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
			-- between two strings it is smaller and duller: the eye belongs to the weapon that is raised
			local calm = if called or m.still then 0 else math.clamp((now - m.last - K.Calm) / 0.15, 0, 1)
			local rests = lerp(1, K.Rests, calm)
			size, long, bright = size * rests, long * rests, bright * rests
			local half = way * (K.Long * long / 2)
			-- where it still hangs before the one who strikes it is hardly there
			local seen = if calm > 0 then lerp(1, lerp(row.Reads.Least, 1, math.min(reads(at - half * 0.8), reads(at), reads(at + half * 0.8))), calm) else 1
			alpha = lerp(1, alpha, seen)
			if t >= tie and not called and seen > 0.6 then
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
	gash(row, at, along, size, info.attacker)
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
-- Purpose: the fire strike as a heavy one (client; owner, Dec 30: the feeling of Yamamoto's last sword, "fickle magic that burns uncontrolably", heat one can see, fire only on contact and behind the one who is hit). The blade chars and shows no flame, only live fire in its cracks; the air round it wavers. Every hit drives fire out of the victim's back. After the last one all of it turns round, is drawn back into them and goes out.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, lights and loop (through StrikeCombos.install); numbers in StrikeComboData.fireHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
type Blade = { a0: Attachment, a1: Attachment, long: number, untilT: number, heat: number, want: number, most: number, next: number, still: boolean }
type Mark = { target: Model, hits: number, last: number, foot: Vector3, normal: Vector3, dry: number, holes: number, touch: any, over: boolean, spent: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, between, unit, around, aside = StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.aside
local onGround, after, cutOf = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.cutOf
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local waver = StrikeHeavy.waver

local StrikeFire = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local blades: { [Model]: Blade } = setmetatable({}, { __mode = "k" }) :: any
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

-- Pictures that do not glow by themselves must not shine at night.
local function dull(c: Color3): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), 0.62) else c
end

local function eased(t: number): number
	return 1 - (1 - math.clamp(t, 0, 1)) ^ 2.4
end

-- One straight piece of a picture between two points.
local function lay(link: any, a: Vector3, b: Vector3, wide0: number, wide1: number, y: Vector3?)
	local x = unit(b - a, UP)
	local side = if y then unit(y - x * y:Dot(x), aside(x)) else aside(x)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, x, side), CFrame.fromMatrix(b, x, side)
	link.beam.FaceCamera = y == nil
	local even = (b - a).Magnitude / 3 -- a third each: the only curve on which the picture is not squeezed towards the middle
	link.beam.CurveSize0, link.beam.CurveSize1 = even, even
	link.beam.Width0, link.beam.Width1 = wide0, wide1
	link.beam.Enabled = true
end

---------------------------------------------------------------------------
-- The blade that holds it: from the first cut until a while after the last
---------------------------------------------------------------------------
local function ends(b: Blade): (Vector3, Vector3)
	local tip = b.a1.WorldPosition
	return tip + unit(b.a0.WorldPosition - tip, -UP) * b.long, tip
end

-- See-through from the hilt on, there from `far` of its length before the point: 0 = nothing, 1 = all of it.
local function fromPoint(far: number, soft: number, clear: number, rest: number?, cooled: number?): NumberSequence
	local dead = rest or 1 -- how see-through the other part is
	local old = math.max(clear, cooled or clear) -- and at the point, where it began
	if far >= 0.97 then return NumberSequence.new(clear, old) end
	if far <= 0.03 then return NumberSequence.new(dead) end
	local u = 0.95 - 0.91 * far
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, dead), NumberSequenceKeypoint.new(math.max(0.01, u - soft), dead), NumberSequenceKeypoint.new(math.min(0.99, u + 0.01), clear), NumberSequenceKeypoint.new(1, lerp(clear, old, far)) })
end

local function hold(row: any, body: Model, big: boolean)
	local B = row.Blade
	local now = os.clock()
	local b = blades[body]
	local function long(a0: Attachment, a1: Attachment): number
		return math.min(B.Most, (a0.WorldPosition - a1.WorldPosition).Magnitude / (if big then 1 else B.Shown))
	end
	if b then
		b.untilT = now + B.Stays
		b.long = math.max(0.5, math.min(b.long, long(b.a0, b.a1)))
		return
	end
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return end
	local blade: Blade = { a0 = base, a1 = tip, long = math.max(0.5, long(base, tip)), untilT = now + B.Stays, heat = 0, want = B.Heat[1], most = 0, next = now, still = false }
	blades[body] = blade
	local coal, edge = kit.takeLink(kit.image("FireBlade"), dull(B.Tint), 0, 0.28, 16), kit.takeLink(kit.image("FireEdge"), B.Tint, if kit.isNight() then 1 else B.Emission, 0.32, 16)
	local rim = kit.takeLink(kit.image("StrikeGlow"), B.Rim.Tint, if kit.isNight() then 1 else B.Rim.Emission, 0.2, 1)
	local seed = math.random() * 9
	kit.host.run({
		step = function(t: number, dt: number): boolean
			if t >= blade.untilT + B.Leaves or not blade.a1:IsDescendantOf(workspace) then return false end
			local gone = math.clamp((t - blade.untilT) / B.Leaves, 0, 1)
			blade.heat += (blade.want - blade.heat) * math.min(1, dt * (if blade.want > blade.heat then 16 else 7))
			local heat = blade.heat * (1 - gone)
			local p, q = ends(blade)
			-- it is barely held in: the glow never burns evenly
			local flutter = 1 + 0.1 * math.sin(t * 9 + seed) + 0.06 * math.sin(t * 23 + seed * 2)
			lay(coal, p, q, B.Wide, B.Wide)
			-- it chars the weapon from the point down, a quarter with every hit: the rest is still the player's own blade
			blade.most = math.max(blade.most, heat)
			coal.beam.Transparency = fromPoint(blade.most, 0.1, gone ^ 2)
			-- a thin line of glow round what is charred, or a black blade is lost in front of dark trees
			lay(rim, p, q + (q - p).Unit * B.Rim.Past, B.Rim.Wide, B.Rim.Wide)
			rim.beam.Transparency = fromPoint(blade.most, 0.1, lerp(B.Rim.Alpha, 1, gone))
			lay(edge, p, q, B.Wide, B.Wide)
			-- and in each charred quarter the cracks burn through; when it lets go they die down from the hilt on, to a last dull glow
			edge.beam.Transparency = fromPoint(heat, 0.02, gone, if blade.most >= 0.97 then lerp(B.Dull, 1, gone) else nil, B.Cooled) -- the newest burns brightest
			edge.beam.Brightness = lerp(B.Bright[1], B.Bright[2], heat) * flutter
			if blade.still or gone > 0 then return true end
			if t >= blade.next then
				-- no flame shows on it: only the air round it says how hot it is
				blade.next = t + B.HazeEvery[kit.host.level()] * lerp(1.5, 0.8, heat)
				local k = 0.25 + 0.65 * math.random()
				waver(row, function(): Vector3?
					if not blade.a1:IsDescendantOf(workspace) then return nil end
					local a, c = ends(blade)
					return a:Lerp(c, k)
				end, lerp(2.4, 4.6, heat), 0.55)
			end
			return true
		end,
		done = function()
			if blades[body] == blade then blades[body] = nil end
			kit.giveAll({ coal, edge, rim })
		end,
	})
end

-- What it burns makes the blade hotter.
local function warm(body: Model?, heat: number)
	local b = if body then blades[body] else nil
	if b then b.want, b.next = math.max(b.want, heat), os.clock() + 0.45 end
end

---------------------------------------------------------------------------
-- What the edge touches is gone: a line, a hole that eats on like burning paper
---------------------------------------------------------------------------
local function cutLine(row: any, at: Vector3, along: Vector3, size: number)
	local L = row.Line
	local core, glow = kit.takeLink(kit.image("StrikeGlow"), L.Core, 1, 1.9, 1), kit.takeLink(kit.image("StrikeGlow"), L.Glow, L.Emission, 1.7, 1)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= L.Life then return false end
			local u = math.max(0, t - L.Holds) / (L.Life - L.Holds)
			local far = along * (L.Long * size * lerp(0.75, 1.1, eased(t / L.Life)))
			for i, link in { core, glow } do
				local wide = (if i == 1 then L.Wide else L.Wide * 5) * size * (1 - u) ^ 1.3
				lay(link, at - far, at + far, wide, wide)
				link.beam.Brightness = if i == 1 then 3 else 1.6
				link.beam.Transparency = NumberSequence.new(if i == 1 then 0 else 0.35 + 0.65 * u)
			end
			return true
		end,
		done = function() kit.giveAll({ core, glow }) end,
	})
end

local function eat(row: any, m: Mark, info: HitInfo, root: BasePart, along: Vector3, size: number)
	local H = row.Hole
	local limb, near = root, math.huge
	for _, name in H.Limbs do
		local part = info.target:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local d = (part.Position - info.position).Magnitude
			if d < near then limb, near = part, d end
		end
	end
	local out = unit((if info.attacker and kit.rootOf(info.attacker) then kit.rootOf(info.attacker).Position - root.Position else -info.blow) * FLAT, -info.blow)
	local place = limb.Position + out * (math.min(limb.Size.X, limb.Size.Z) * 0.5 + 0.07) + UP * math.clamp(info.position.Y - limb.Position.Y, -limb.Size.Y * 0.3, limb.Size.Y * 0.3)
	local at, x, z = limb.CFrame:PointToObjectSpace(place), limb.CFrame:VectorToObjectSpace(along), limb.CFrame:VectorToObjectSpace(out)
	local function where(): Vector3? return if limb:IsDescendantOf(workspace) then limb.CFrame:PointToWorldSpace(at) else nil end
	if m.holes >= H.Most then return end
	m.holes += 1
	local link = kit.takeLink(kit.image("FireEaten"), H.Tint, H.Emission, 0.06 + 0.03 * m.holes, 1)
	local cut, halo = kit.takeLink(kit.image("StrikeGlow"), row.Line.Core, 1, 0.24, 1), kit.takeLink(kit.image("StrikeGlow"), row.Line.Glow, 0.8, 0.2, 1)
	local t0 = os.clock()
	local ended: number? = nil
	kit.host.run({
		step = function(now: number): boolean
			local p = where()
			if not p then return false end
			local t = now - t0
			if m.over and not ended then ended = now end
			local leaves = if ended then (now - ended) / H.Leaves else 0
			if leaves >= 1 then return false end
			-- by jerks, as paper burns
			local grown = H.Size * size * (0.18 + 0.82 * eased(t / H.Grows + 0.05 * math.sin(t * 27))) * (1 - leaves ^ 2)
			local dir, face = unit(limb.CFrame:VectorToWorldSpace(x), UP), unit(limb.CFrame:VectorToWorldSpace(z), Vector3.zAxis)
			dir = unit(dir - face * dir:Dot(face), aside(face))
			lay(link, p - dir * grown * 1.35, p + dir * grown * 1.35, grown * 2, grown * 2, face:Cross(dir))
			local cold = math.clamp((t - H.Glows) / H.Cools, 0, 1)
			link.beam.Brightness = lerp(H.Bright, 0.8, cold)
			link.beam.Color = ColorSequence.new(H.Tint:Lerp(dull(H.Cold), cold))
			link.beam.Transparency = NumberSequence.new(leaves)
			-- the cut itself, white hot, sunk into them; it goes out from its ends
			local w = math.clamp(t / H.White, 0, 1)
			cut.beam.Enabled, halo.beam.Enabled = w < 1, w < 1
			if w < 1 then
				local far = H.Size * size * lerp(1.5, 0.5, w ^ 2)
				lay(halo, p - dir * far * 1.25, p + dir * far * 1.25, H.Cut * size * 5 * (1 - 0.5 * w), H.Cut * size * 5 * (1 - 0.5 * w), face:Cross(dir))
				lay(cut, p + face * 0.03 - dir * far, p + face * 0.03 + dir * far, H.Cut * size * 1.6 * (1 - w ^ 2), H.Cut * size * 1.6 * (1 - w ^ 2), face:Cross(dir))
				halo.beam.Brightness, cut.beam.Brightness = 2, 3
				halo.beam.Transparency = NumberSequence.new(0.1 + 0.9 * w ^ 2)
				cut.beam.Transparency = NumberSequence.new(0)
			end
			return true
		end,
		done = function()
			m.holes -= 1
			kit.giveAll({ link, cut, halo })
		end,
	})
end

-- The heat alone kills the ground round them: it dries, no flame touches it.
local function parch(row: any, m: Mark)
	local G = row.Dry
	local size = 0.4
	local ended: number? = nil
	onGround("FireDry", dull(G.Tint), 0, 1, 0, m.foot, m.normal, function(_: number): number?
		size += (m.dry - size) * 0.07
		if m.over then ended = ended or os.clock() end
		return if ended and os.clock() - ended > G.Stays then nil else size
	end, function(t: number): number
		return lerp(1 - G.Strong * math.min(1, t / 0.4), 1, if ended then ((os.clock() - ended) / G.Stays) ^ 2 else 0)
	end)
end

---------------------------------------------------------------------------
-- Fire: only where a blow lands, and only out of the back of the one it hit
---------------------------------------------------------------------------
local function awayFrom(info: HitInfo, root: BasePart): Vector3
	local from = if info.attacker then kit.rootOf(info.attacker) else nil
	return unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
end

-- A blow drives the flames through them: a spray of tongues that leaves on the far side.
local function spray(row: any, root: BasePart, away: Vector3, along: Vector3, count: number, size: number)
	local J = row.Jets
	for i = 1, count do
		after(0.05 * (i - 1) / count, function()
			if not root:IsDescendantOf(workspace) then return end
			local side = (2 * (i - 0.5) / count - 1)
			local way = unit(away + along * side * J.Side + UP * ((0.25 + 0.5 * math.random()) * J.Up), away)
			kit.burst(row, { "Jet" }, root.Position + away * (0.9 + size * 0.35) + along * side * J.Side * 0.93 + UP * ((math.random() - 0.3) * math.min(1, J.Side * 2)), way, Vector3.zero, 1, size * lerp(0.7, 1.2, math.random()))
		end)
	end
end

local function outBehind(row: any, info: HitInfo, root: BasePart, along: Vector3, n: number)
	local J = row.Jets
	local away = awayFrom(info, root)
	spray(row, root, away, along, J.Count[kit.host.level()] + n, J.Size[n])
	-- and the air behind them wavers after it
	for i = 1, J.Haze[kit.host.level()] do
		local at = root.Position + away * (0.8 + i) + UP * 1.8
		after(0.3 + 0.12 * i, function() waver(row, function(): Vector3? return at end, 3.2 + 0.8 * n, 1.1) end)
	end
end

-- The power move's fire: a fan that opens away from the one who was struck.
local function fan(row: any, info: HitInfo, root: BasePart, m: Mark, along: Vector3, away: Vector3)
	local F = row.Fan
	local q = kit.host.level()
	local own = kit.isMe(info.target)
	spray(row, root, away, along, F.Jets[q], F.JetSize)
	for _, line in F.Rows do
		local count = line.Count[q]
		for i = 1, count do
			local u = 2 * (i - 0.5) / count - 1
			after(line.At + 0.04 * math.random(), function()
				local p = m.foot + away * (line.Away * (1 - 0.18 * u * u) + math.random() - 0.5) + along * (u * line.Wide + (math.random() - 0.5) * 1.2)
				local at = help.onSlope(m.foot, m.normal, p.X, p.Z)
				local size = between(line.Size) * lerp(1.1, 0.55, math.abs(u) ^ 1.2) * (if math.random() < 0.25 then 0.65 else 1)
				local camera = workspace.CurrentCamera
				local eye = if camera then camera.CFrame.Position else nil
				if own then size *= F.Own end
				if eye then size *= math.clamp((eye - at).Magnitude / F.Close, 0.45, 1) end -- right before the camera: small and fine
				if eye and (eye - root.Position):Dot(away) > 0 then size *= F.Before end -- between this player's eye and the fight it stays low
				kit.burst(row, { "Pillar" }, at + UP * (size * F.Foot), UP, away * F.Leans, 1, size / 10)
			end)
		end
	end
	local t0 = os.clock()
	kit.shine(row, function(): Vector3? return if os.clock() - t0 < 0.4 then root.Position + away * 3 + UP else nil end, true)
	local G = row.Pool
	onGround("StrikeGlow", G.Tint, if kit.isNight() then 1 else G.Emission, G.Bright, 0.02, m.foot + away * 4, m.normal, function(t: number): number?
		return if t < G.Lives then G.Size else nil
	end, function(t: number): number
		return 1 - (1 - G.Alpha) * math.min(1, t / G.Rises) * (1 - math.max(0, t - G.Rises) / (G.Lives - G.Rises)) ^ 0.8 * (1 + 0.06 * math.sin(t * 40))
	end)
	for i = 1, F.Haze[q] do
		after(0.85 + 0.06 * i, function() -- where it burnt, the ground gives the heat back
			local p = m.foot + away * lerp(2, 9, math.random()) + along * ((math.random() - 0.5) * 11)
			local at = help.onSlope(m.foot, m.normal, p.X, p.Z) + UP * lerp(1.5, 4, math.random())
			waver(row, function(): Vector3? return at end, lerp(5, 7, math.random()), lerp(1.1, 1.7, math.random()))
		end)
	end
end

---------------------------------------------------------------------------
-- The last breath: the fire that broke out of them is drawn back in and is gone
---------------------------------------------------------------------------
local function lastBreath(row: any, info: HitInfo, root: BasePart, m: Mark, along: Vector3, seen: number)
	local P = row.Last
	local q = kit.host.level()
	local away = awayFrom(info, root)
	local across = unit(away:Cross(UP), Vector3.xAxis)
	if across:Dot(along) < 0 then across = -across end
	local middle = Vector3.new(root.Position.X, math.max(info.position.Y, m.foot.Y + 2.6), root.Position.Z) + away * P.Behind
	local b = if info.attacker then blades[info.attacker] else nil
	if b then b.still, b.want = true, 1 end
	local s = { dark = 0, hard = 0, ease = 0, look = row.Screen }
	shades[s] = s
	fan(row, info, root, m, across, away)
	m.dry = row.Dry.Size[4]
	m.touch = help.touch("Burn", m.foot + away * 4, { Size = row.TouchSize, Strength = 1, Seconds = 1.2, Id = m }) or m.touch
	local t0 = os.clock()
	kit.shine(P, function(): Vector3? return if os.clock() - t0 < P.Falls + P.In then middle else nil end, true)
	local drawn, embers, gone = 0, 0, false
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= P.Falls + P.In + row.Screen.AfterFor then return false end
			-- it takes the light with it
			s.dark = seen * P.Dim * math.clamp((t - P.Falls) / P.In, 0, 1) * (1 - math.clamp((t - P.Falls - P.In) / row.Screen.AfterFor, 0, 1))
			grade()
			local w = (t - P.Falls) / P.In
			if w < 0 then return true end
			if w < 1 then
				-- what is still burning turns round and runs back, from further away first, faster and faster
				while drawn < math.ceil(P.Flames[q] * math.min(1, w / 0.7)) do
					drawn += 1
					local far = lerp(P.Reach, 2.5, w) * lerp(0.7, 1.1, math.random())
					local side = math.random() * 2 - 1
					local from = middle + away * far * (1 - 0.4 * side * side) + across * side * far * 0.8 + UP * lerp(-1.4, 0.55 * far, math.random())
					kit.burst(row, { "Back" }, from, unit(middle - from, -away), Vector3.zero, 1, lerp(1.15, 0.5, w) * math.clamp(far / 6, 0.6, 1.3))
				end
				while embers < math.ceil(P.Count[q] * w) do
					embers += 1
					local from = middle + across * ((math.random() * 2 - 1) * 5) + away * lerp(0, 6, math.random()) + UP * lerp(-2, 4, math.random())
					local way = middle - from
					kit.burst(row, { "Ember" }, from, unit(way, UP), Vector3.zero, 1, math.clamp(way.Magnitude / 4, 0.5, 1.6))
				end
				return true
			end
			if not gone then
				gone = true
				if b then b.want = 0 end -- it has let go of all of it: the blade is only coal now
				-- nothing flies out of it but heat: air that shakes
				for i = 1, P.Shakes[q] do
					local way = across * (2 * i / (P.Shakes[q] + 1) - 1)
					local born = os.clock()
					waver(row, function(): Vector3? return middle + UP + way * (1 + 5 * eased((os.clock() - born) / 0.8)) end, lerp(5, 7.5, math.random()), 1.2)
				end
			end
			return true
		end,
		done = function()
			shades[s] = nil
			grade()
			if b then b.still, b.want = false, 0 end
			m.spent = true
		end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeFire.element = {
	start = function(s: any)
		hold(s.row, s.body, s.strength >= s.row.BigFrom)
		StrikeHeavy.band(s)
	end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and (m.spent or m.over or ((m.foot - foot) * FLAT).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, hits = 0, last = now, foot = foot, normal = normal, dry = 0.4, holes = 0, touch = nil, over = false, spent = false }
			m = made
			marks[info.target] = made
			parch(row, made)
			kit.host.run({
				step = function(t: number): boolean return t - made.last < row.Lasts end,
				done = function()
					made.over = true
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		local n = math.min(m.hits, 3)
		local _, along = cutOf(info)
		cutLine(row, info.position, along, if big then 1.4 else 0.75 + 0.25 * n)
		eat(row, m, info, root, along, if big then 1.4 else 0.7 + 0.2 * n)
		if big then
			lastBreath(row, info, root, m, along, share(row, m.foot, info))
		else
			m.dry = math.max(m.dry, row.Dry.Size[n])
			-- its light falls on their whole side and on the grass, further with every hit
			local G = row.Glow[n]
			onGround("StrikeGlow", G.Light.Color, if kit.isNight() then 1 else 0.7, 0.8, 0.02, foot, normal, function(t: number): number?
				return if t < G.Lives then G.Size * lerp(0.8, 1, eased(t / G.Lives)) else nil
			end, function(t: number): number return 1 - G.Strong * math.min(1, t / 0.04) * (1 - t / G.Lives) end)
			kit.shine(G, function(): Vector3? return if os.clock() - now < 0.12 then info.position - info.blow else nil end, true)
			warm(info.attacker, row.Blade.Heat[n + 1])
			outBehind(row, info, root, along, n)
			m.touch = help.touch("Burn", m.foot, { Size = row.Dry.Size[n] * 0.5, Strength = 0.3 + 0.1 * n, Seconds = 0.6, Id = m }) or m.touch
		end
	end,
}

function StrikeFire.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeFire.stats(): { fires: number }
	local n = 0
	for _ in marks do n += 1 end
	return { fires = n }
end

function StrikeFire.stop()
	table.clear(marks)
	table.clear(blades)
end

return StrikeFire
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeSea', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the sea strike as a heavy one (client): water under pressure, shaped by the swing that carries it. A level cut carries a breaking wave on through them (breaker), a rising cut or a thrust opens a dead straight jet (main), the power move is a wave that is stopped dead and shoots straight up (wall).
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.seaHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is held or moved by the water, the body leans on this client only; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
type Mark = { target: Model, root: BasePart, hits: number, last: number, busy: number, over: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, aside = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.aside
local after, waver = StrikeHeavy.after, StrikeHeavy.waver
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeSea = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local swings: { [Model]: any } = setmetatable({}, { __mode = "k" }) :: any
local thrusts: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any -- where each blade points, to know a thrust from a cut

local WHITE = Color3.new(1, 1, 1)

-- Water is paint, not light: it goes dark with the night.
local function tint(): Color3
	return if kit.isNight() then WHITE:Lerp(Color3.new(), 0.45) else WHITE
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function some(a: number, b: number): number
	return lerp(a, b, math.random())
end

-- Calls beat(k) `count` times, evenly over `seconds`; k runs from 0 to 1. The first comes at once.
local function beats(count: number, seconds: number, beat: (k: number) -> ())
	local t0, done = os.clock(), 0
	kit.host.run({
		step = function(now: number): boolean
			while done < count and now - t0 >= seconds * done / count do
				beat(if count > 1 then done / (count - 1) else 0)
				done += 1
			end
			return done < count
		end,
		done = function() end,
	})
end

---------------------------------------------------------------------------
-- The body gives way before the water: it leans the way the water goes, at once, and comes back slowly
---------------------------------------------------------------------------
local function yield(m: Mark, way: Vector3, degrees: number, holds: number, sinks: number)
	local t0 = os.clock()
	m.busy = t0
	local own = m.root.CFrame
	local right, back = way:Dot(own.RightVector), -way:Dot(own.LookVector)
	local lean = { back * degrees, 0, -right * degrees }
	local head = { back * degrees * 0.7, 0, -right * degrees * 0.8 }
	kit.host.run({
		step = function(now: number): boolean
			if m.busy ~= t0 or not m.root:IsDescendantOf(workspace) then return false end
			local t = now - t0
			local w = math.min(1, t / 0.05) * (1 - smooth((t - holds) / 0.3))
			if t > holds + 0.3 then return false end
			StrikeHeavy.pull(m.target, "W", lean, w)
			StrikeHeavy.pull(m.target, "N", head, w)
			if sinks > 0 then StrikeHeavy.buckle(m.target, sinks * w) end
			return true
		end,
		done = function()
			if m.busy == t0 then StrikeHeavy.letGo(m.target) end
		end,
	})
end

---------------------------------------------------------------------------
-- Breaker: the wave the blade carries. The blade stops on them, the water does not.
---------------------------------------------------------------------------
local function breaker(row: any, m: Mark, n: number, cut: Vector3, away: Vector3)
	local B = row.Breaker
	local q = kit.host.level()
	-- never back at the one who strikes, whichever way the blade came
	local flat = cut * FLAT
	local way = unit((flat - away * math.min(0, flat:Dot(away))) * 0.92 + away * 0.45, away)
	local tilt = math.clamp(cut.Y, -0.5, 0.5)
	local middle = m.root.Position
	local high, size = B.High[n], B.Size[n]
	beats(B.Beats[q], B.Seconds, function(k: number)
		-- its front runs on beat by beat, and rises as it runs; what comes last is lower and torn
		local front = middle + way * lerp(B.From, B.Reach, k)
		local tall = high * (0.55 + 0.45 * math.sin(math.pi * math.min(1, 0.25 + k)))
		for i = 1, B.Each[q] do
			local h = (i - 0.5) / B.Each[q]
			local at = front + away * some(-0.35, 0.65) * B.Deep + UP * (B.Foot + tall * h + tilt * lerp(B.From, B.Reach, k))
			-- the top is thrown over: it goes faster and up, the foot is dragged along
			local dir = unit(way + UP * (B.Curl * (h * 2 - 0.55) + tilt * 0.5), way)
			kit.burst(row, { if h < 0.45 then "Foot" else "Rush" }, at, dir, Vector3.zero, 1, size * some(0.85, 1.15) * (1.1 - 0.25 * h))
		end
		if q >= 2 then kit.burst(row, { "Mist" }, front + UP * (tall * 0.6 + B.Foot), unit(way + UP * 0.4, way), way * 8, 1, size * 0.8) end
	end)
	yield(m, way, B.Lean[n], 0.12, 0)
end

---------------------------------------------------------------------------
-- Burst main: one jet, dead straight, on and off at once
---------------------------------------------------------------------------
local function main(row: any, m: Mark, cut: Vector3, away: Vector3, J: any, much: number)
	local q = kit.host.level()
	local way = unit(away + UP * math.clamp(cut.Y, 0, 1) * J.Up + cut * FLAT * 0.25, away)
	local links = {}
	for i, spec in J.Layers do
		if q >= spec.Level then links[i] = kit.takeLink(kit.image("SeaJet"), tint(), 0, spec.Z, 8) end
	end
	local t0 = os.clock()
	local lasts = J.Opens + J.Runs
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[m] = b end
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local gone = (t - lasts) / J.Shuts
			if gone >= 1 or not m.root:IsDescendantOf(workspace) then return false end
			local hit = m.root.Position
			local start = hit + way * J.From
			local open = math.min(1, (t + 1 / 60) / J.Opens)
			-- shut: its end flies after its head
			local p, e = start + way * (J.Long - J.From) * math.max(0, gone) ^ 0.8, start + way * (J.Long - J.From) * open
			local x = unit(e - p, way)
			for i, link in links do
				local spec = J.Layers[i]
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p, x, aside(x)), CFrame.fromMatrix(e, x, aside(x))
				link.beam.FaceCamera = true
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				-- under pressure its width shivers, its line never bends
				local wide = spec.Wide * (1.25 - 0.25 * math.min(1, t / 0.06)) * (1 + 0.05 * math.sin(now * 170 + i)) * (1 - 0.5 * math.max(0, gone))
				link.beam.Width0, link.beam.Width1 = wide * 0.55, wide * 1.5
				link.beam.TextureLength = math.max((e - p).Magnitude / J.Picture, 0.01)
				link.beam:SetTextureOffset((-J.Speed * t / J.Picture + i * 0.4) % 1)
				link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, math.max(spec.Alpha, 0.1)), NumberSequenceKeypoint.new(0.15, spec.Alpha), NumberSequenceKeypoint.new(0.5, lerp(spec.Alpha, 1, 0.15)), NumberSequenceKeypoint.new(1, 1) })
				link.beam.Enabled = true
			end
			if b then
				b.dark = much * smooth(t / 0.09) * (1 - smooth((t - 0.12) / lasts))
				grade()
			end
			return true
		end,
		done = function()
			local all = {}
			for _, link in links do table.insert(all, link) end
			kit.giveAll(all)
			if b then
				shades[m] = nil
				grade()
			end
		end,
	})
	local side = unit(way:Cross(UP), Vector3.xAxis)
	local over = side:Cross(way)
	local turn = math.random() * 6
	beats(J.Beats[q], lasts, function(k: number)
		if not m.root:IsDescendantOf(workspace) then return end
		local at = m.root.Position
		-- where it meets them it can only go sideways; the rest tears past them, out behind their back
		for i = 1, if k > (J.Parts or 1) then 0 elseif q >= 2 then 2 else 1 do
			local a = (k * 9 + i + math.random()) * math.pi
			local out = side * math.cos(a) + over * math.sin(a)
			kit.burst(row, { "Side" }, at - way * J.Side + out * J.Rim, unit(out * J.Turn + way, way), Vector3.zero, 1, some(0.8, 1.2))
		end
		-- drops along the whole of it, so that it is water and no ribbon
		if q >= 2 then
			local a = turn + k * 23
			kit.burst(row, { "Skin" }, at + way * some(J.From, 1) + (side * math.cos(a) + over * math.sin(a)) * 0.35, way, Vector3.zero, 1, some(0.8, 1.2))
		end
		local a = turn + k * 14
		kit.burst(row, if J.Out then J.Out elseif q >= 2 and k < 0.8 then { "Past", "Mist" } else { "Past" }, at + way * J.Past + (side * math.cos(a) + over * math.sin(a)) * 0.6, way, Vector3.zero, 1, some(0.85, 1.2) * (J.Torn or 1))
	end)
	yield(m, way, J.Lean, lasts, 0)
end

---------------------------------------------------------------------------
-- Wall: all of it stopped dead, and only one way left
---------------------------------------------------------------------------
local function wall(row: any, m: Mark, foot: Vector3, away: Vector3, much: number)
	local W = row.Wall
	local q = kit.host.level()
	local side = unit(away:Cross(UP), Vector3.xAxis)
	local base = foot + away * W.Behind
	local t0 = os.clock()
	local links = {}
	for i = 1, W.From[q] do links[i] = kit.takeLink(kit.image("SeaJet"), tint(), 0, -0.4 - 0.25 * i, 8) end
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[m] = b end
	local life = W.Up + W.Stands + W.Tears
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= life then return false end
			for i, link in links do
				local C = W.Columns[i]
				local late = t - 0.018 * (i - 1)
				if late < 0 then continue end
				-- up as if shot, slower and slower; then its foot leaves the ground and it tears from below
				local up = 1 - (1 - math.min(1, late / W.Up)) ^ 2
				local tear = math.clamp((late - W.Up - W.Stands) / W.Tears, 0, 1)
				local head, tail = C.High * (up + 0.12 * late / life), C.High * 0.85 * smooth(tear)
				local at = base + side * C.At
				local out = unit(UP + side * C.At * 0.05 + away * 0.08, UP)
				local p, e = at + out * tail, at + out * math.max(head, tail + 0.3)
				local n = unit(side, Vector3.xAxis)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p, out, unit(n - out * n:Dot(out), n)), CFrame.fromMatrix(e, out, unit(n - out * n:Dot(out), n))
				link.beam.FaceCamera = true
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				local wide = C.Wide * (1 + 0.5 * tear)
				link.beam.Width0, link.beam.Width1 = wide, wide * 0.6
				link.beam.TextureLength = (e - p).Magnitude / W.Picture
				link.beam:SetTextureOffset((-W.Speed * t * (1 - 0.45 * t / life) / W.Picture + i * 0.37) % 1)
				local clear = lerp(W.Alpha, 1, tear ^ 1.4)
				link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, lerp(clear, 1, math.min(1, tear * 3))), NumberSequenceKeypoint.new(0.2, clear), NumberSequenceKeypoint.new(0.6, clear), NumberSequenceKeypoint.new(1, 1) })
				link.beam.Enabled = true
			end
			if b then
				b.dark = much * smooth(t / 0.09) * (1 - smooth((t - 0.12) / (life - 0.12)))
				grade()
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if b then
				shades[m] = nil
				grade()
			end
		end,
	})
	beats(W.Beats[q], W.Seconds, function(k: number)
		for i = 1, W.Each[q] do
			-- the middle first and highest, its ends later and lower
			local s = ((i - 0.5) / W.Each[q] * 2 - 1) * (0.35 + 0.65 * math.min(1, k * 1.6)) + some(-0.12, 0.12)
			local tall = math.exp(-s * s * 1.9) * W.Tall
			local at = base + side * s * W.Half + away * some(-0.3, 0.3) + UP * (0.5 + 1.6 * tall * math.random())
			kit.burst(row, { if tall > 0.8 then "Peak" elseif tall > 0.45 then "Up" else "Low" }, at, unit(UP + side * s * 0.12 + away * some(-0.02, 0.12), UP), Vector3.zero, 1, lerp(W.Size[2], W.Size[1], tall / W.Tall) * some(0.75, 1.1))
		end
		if k < 0.6 then
			for _, s in { -1, 1 } do kit.burst(row, { "Side", "Mist" }, base + side * s * 1.4 + UP * 0.9, unit(side * s * 0.8 + away * 0.15 + UP, UP), Vector3.zero, 1, 1.2) end
		end
	end)
	waver(row, function(): Vector3? return base + UP * (3 + 22 * (os.clock() - t0)) end, 6, 0.4)
	yield(m, unit(away + UP * 0.3, away), W.Lean, 0.3, W.Sinks)
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeSea.element = {
	start = function(s: any)
		s.wide = 1
		s.flung, s.flown, s.fedAt = 0, 0, os.clock()
		swings[s.body] = s
		StrikeHeavy.band(s)
	end,
	-- water flies off the blade, more the faster it goes
	feed = function(s: any, at: Vector3, base: Vector3)
		local F = s.row.Fling
		local tips = s.tips
		local last = if tips then tips[#tips] else nil
		StrikeHeavy.feed(s, at, base)
		thrusts[s.body] = unit(at - base, UP)
		if not last or not s.velocity or s.halted then return end
		local step = at - last
		s.flown += step.Magnitude
		if s.flown < F.Every or s.flung >= F.Most[kit.host.level()] or s.velocity.Magnitude < F.Speed then return end
		s.flown = 0
		local out = unit(at - base, UP)
		local spot = at:Lerp(base, math.random() * 0.8)
		local own = kit.rootOf(s.body)
		if own and ((spot - own.Position) * FLAT).Magnitude < F.Clear then return end
		s.flung += 1
		kit.burst(s.row, { "Fling" }, spot, unit(unit(step, out) + out * 0.35, out), Vector3.zero, 1, some(0.7, 1.2))
	end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if not m or m.over then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, hits = 0, last = now, busy = 0, over = false }
			m = made
			marks[info.target] = made
			local function free()
				if os.clock() - made.last < row.Lasts then
					after(row.Lasts - (os.clock() - made.last), free)
					return
				end
				made.over = true
				if marks[made.target] == made then marks[made.target] = nil end
				kit.release(row)
			end
			after(row.Lasts, free)
		end
		m.hits += 1
		m.last = now
		-- the blade stops on them; its water does not hang in the air with it
		local swing = if info.attacker then swings[info.attacker] else nil
		if swing then swing.halted = true end
		local n = math.min(3, m.hits)
		local cut = StrikeHeavy.cutOf(info) or unit(away:Cross(UP), Vector3.xAxis)
		local points = if info.attacker then thrusts[info.attacker] else nil
		local thrust = points ~= nil and cut:Dot(points) > 0.8
		if big then
			local foot = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
			local much = share(row, root.Position, info)
			if row.Form == "point" then main(row, m, cut, away, row.Pierce, much) else wall(row, m, foot, away, much) end
			help.touch("Press", foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
			m.hits = 0
		elseif thrust or n == 3 or cut.Y > row.Rising then
			main(row, m, cut, away, row.Main, 0)
		else
			breaker(row, m, n, cut, away)
		end
	end,
}

function StrikeSea.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeSea.stats(): { waters: number }
	local n = 0
	for _ in marks do n += 1 end
	return { waters = n }
end

function StrikeSea.stop()
	table.clear(marks)
	table.clear(swings)
	table.clear(thrusts)
end

return StrikeSea
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeHoly', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the holy strike as a heavy one (client): a judgement. Every hit calls a golden chain down from the heavens that shuts round a limb; on the last one light falls from above and its blow drags every chain its own way, until the shackles break.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); CharacterLayers (optional: the dragged limbs); numbers in StrikeComboData.holyHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is held by a chain, when a hit lands and what it does is the server's.


local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
type Chain = { hold: any, links: { any }, born: number, side: Vector3, shut: boolean, broken: boolean, at: Vector3 }
type Mark = { target: Model, root: BasePart, chains: { Chain }, hits: number, last: number, foot: Vector3, normal: Vector3, away: Vector3, falls: number?, glow: number, gone: boolean, touch: any, attacker: Model?, free: number, lean: number, reads: (p: Vector3) -> number }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, around = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.around
local onGround, after, cutOf, limbOf, aside = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.cutOf, StrikeHeavy.limbOf, StrikeHeavy.aside
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local pull, letGo = StrikeHeavy.pull, StrikeHeavy.letGo

local StrikeHoly = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- By day light is mostly paint (added light over a pale sky always ends white), by night it is light.
local function lit(pair: { number }): number
	return if kit.isNight() then pair[2] else pair[1]
end

---------------------------------------------------------------------------
-- The chains
---------------------------------------------------------------------------
local function call_(row: any, m: Mark, hold: any, late: number)
	local C = row.Chain
	local links = { kit.takeLink(kit.image("HolyChain"), C.Tint, lit(C.Emission), 0.5, 6), kit.takeLink(kit.image("HolyCuff"), C.Tint, lit(C.Emission), 0.75, 1) }
	for _, link in links do
		link.beam.Brightness = lit(C.Bright)
		link.beam.Transparency = NumberSequence.new(0)
	end
	table.insert(m.chains, { hold = hold, links = links, born = os.clock() + late, side = around(math.random() * 6.3), shut = false, broken = false, at = m.root.Position })
end

-- One more of them than there are, on the limb nearest to where the blade went in.
local function bind(row: any, m: Mark, count: number, along: Vector3)
	local C = row.Chain
	local right = m.away:Cross(UP) * -1
	local first = if along:Dot(right) > 0 then 0 else 1
	for i = 1, count do
		local n = #m.chains
		if n >= C.Most[kit.host.level()] then return end
		-- arms first, then legs, the body last. The blade comes back over the side the cut came from: the first arm is the other one
		local index = if n < 2 then (n + first) % 2 + 1 else n + 1
		if n == 1 and m.chains[1].hold == C.Holds[index] then index = 3 - index end
		call_(row, m, C.Holds[index], 0.035 * (i - 1))
	end
end

local function moveChains(row: any, m: Mark, now: number, dt: number)
	local C, D, F = row.Chain, row.Doom, row.Fall
	local blow = if m.falls then now - m.falls - D.Waits - F.Drops else -1 -- seconds since the light has struck
	-- one hard jerk, then they go on pulling for as long as the shackles hold
	local strain = math.clamp((blow - D.Wrench) / (D.Holds - D.Wrench), 0, 1)
	local wrench = if blow > 0 then (1 - (1 - math.min(1, blow / D.Wrench)) ^ 3) * lerp(D.First, 1, strain ^ 0.7) else 0
	local free = if m.falls then blow - D.Holds else now - m.last - row.Lasts + C.Leaves -- without a last blow they let go by themselves
	local ahead = -m.away -- the one who is hit looks at the striker
	local right = ahead:Cross(UP)
	-- between two strings no rope hangs before the weapon: one that is tied there runs up over their back to the other side
	local calm = if m.falls then 0 else smooth((now - m.last - C.Calm) / 0.2)
	if calm <= 0 then
		m.free, m.lean = 0, 0
	else
		local new = m.free == 0
		m.free = -StrikeHeavy.armed(m.attacker, m.root.Position, right, -m.free)
		m.lean = if new then m.free else lerp(m.lean, m.free, math.min(1, dt * C.Changes))
	end
	for i, chain in m.chains do
		local hold = chain.hold
		local limb = m.target:FindFirstChild(hold.Limb)
		local t = now - chain.born
		local rope, cuff = chain.links[1], chain.links[2]
		if t <= 0 or m.gone or free >= C.Leaves then
			rope.beam.Enabled, cuff.beam.Enabled = false, false
			continue
		end
		if limb and limb:IsA("BasePart") and not chain.broken then chain.at = limb.CFrame:PointToWorldSpace(Vector3.new(0, hold.At, 0)) end
		local at = chain.at
		local sky: Vector3 = hold.Sky
		local over = -math.sign(sky.X) * m.lean
		if over > 0 then sky = sky:Lerp(Vector3.new(-C.Over.X * math.sign(sky.X), 0, C.Over.Z), calm * over) end
		local high = m.root.Position + right * sky.X + ahead * sky.Z + UP * C.High
		local out = m.root.Position + (right * hold.Out.X + UP * hold.Out.Y + ahead * hold.Out.Z) * (1 + D.Further * strain)
		-- its far end is torn from the sky to its own side
		local from = high:Lerp(out, wrench)
		local down = math.min(1, t / C.Falls) ^ 1.5
		local fast = math.max(0, 1 - math.max(0, t - C.Falls) / C.Trembles)
		local shake = 0.22 * fast * math.sin(now * 95 + i) + (if blow > 0 and free < 0 then 0.05 + 0.2 * math.max(0, 1 - blow / 0.2) + 0.1 * strain ^ 2 else 0) * math.sin(now * 120 + i * 2)
		local a, b = from, from:Lerp(at, down)
		if free > 0 then
			-- broken loose: the end whips after the rest
			if not chain.broken then
				chain.broken = true
				kit.burst(row, { "Glint" }, at, unit(from - at, UP), Vector3.zero, 0.8, 1)
			end
			local u = (free / C.Leaves) ^ 1.5
			b = at:Lerp(from + UP * 2, u)
			shake = 1.6 * math.sin(free * 30 + i) * (1 - u)
			a = from + (from - at).Unit * 14 * u
		end
		local way = b - a
		local long = way.Magnitude
		if long < 0.3 then
			rope.beam.Enabled = false
		else
			local x = way / long
			local side = unit(x:Cross(chain.side), UP)
			-- it rings like a string, both halves the same way
			local x0, x1 = unit(x + side * shake * 4 / long, x), unit(x - side * shake * 4 / long, x)
			rope.a0.WorldCFrame, rope.a1.WorldCFrame = CFrame.fromMatrix(a, x0, aside(x0)), CFrame.fromMatrix(b, x1, aside(x1))
			rope.beam.CurveSize0, rope.beam.CurveSize1 = long / 3, long / 3
			local wide = C.Wide * lerp(1, C.Rests.Wide, calm) -- thin and faint between two strings: the weapon is what counts
			rope.beam.Width0, rope.beam.Width1 = wide, wide
			rope.beam.FaceCamera = true
			local tiles = long / C.Picture
			rope.beam.TextureLength = tiles
			rope.beam:SetTextureOffset(-tiles % 1) -- the links stay where they are on the chain while it runs out
			local far = math.max(0, free / C.Leaves) ^ 2
			local keys = { NumberSequenceKeypoint.new(0, 1) }
			for _, k in C.Sees do
				local seen = if calm > 0 then lerp(1, m.reads(a:Lerp(b, k)) * C.Rests.Seen, calm) else 1
				table.insert(keys, NumberSequenceKeypoint.new(k, 1 - (1 - far) * seen))
			end
			rope.beam.Transparency = NumberSequence.new(keys)
			rope.beam.Enabled = true
		end
		-- the shackle flies open on the chain's end and snaps shut
		local held = down >= 1 and free <= 0 and limb ~= nil
		cuff.beam.Enabled = held
		if held then
			local shut = math.clamp((t - C.Falls) / C.Shuts, 0, 1)
			if not chain.shut then
				chain.shut = true
				kit.burst(row, { "Glint" }, at, -unit(way, UP), Vector3.zero, 0.5, 0.8)
			end
			local up = (limb :: BasePart).CFrame.YVector
			local deep, wide = C.Cuff[1], (hold.Cuff or 1) * C.Cuff[2] * (1 + 0.7 * (1 - shut) ^ 2)
			local n = aside(up)
			cuff.a0.WorldCFrame, cuff.a1.WorldCFrame = CFrame.fromMatrix(at + up * deep, -up, n), CFrame.fromMatrix(at - up * deep, -up, n)
			cuff.beam.Width0, cuff.beam.Width1 = wide, wide
			cuff.beam.FaceCamera = true
		end
		-- and the limb goes where it is dragged
		local weight = if free > 0 then math.max(0, 1 - free / C.Leaves) else math.max(C.Tug * math.clamp((t - C.Falls) / 0.05, 0, 1) * math.max(0, 1 - (t - C.Falls) / 0.4), wrench)
		for key, angles in hold.Pose do pull(m.target, key, angles, weight) end
	end
end

---------------------------------------------------------------------------
-- The light from above
---------------------------------------------------------------------------
local function descend(row: any, m: Mark, info: HitInfo, much: number)
	local F = row.Fall
	local q = kit.host.level()
	local links = {}
	for i, spec in F.Layers do
		if q >= spec.From then links[i] = kit.takeLink(kit.image(spec.Picture), F.Tint, lit(spec.Emission), spec.Z, 1) end
	end
	local at = m.foot + m.away * F.Behind
	local t0 = os.clock() + F.Hush -- it goes dark first, softly
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[m] = b end
	local landed = false
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t > F.Drops + F.Stays + F.Leaves then return false end
			local down = math.clamp(t / F.Drops, 0, 1) ^ 2
			local out = math.max(0, (t - F.Drops - F.Stays) / F.Leaves)
			local swell = 1 + 0.35 * math.max(0, 1 - math.max(0, t - F.Drops) / 0.12)
			for i, link in links do
				local spec = F.Layers[i]
				local top = at + UP * F.High
				local low = top:Lerp(at, down)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(top, -UP, Vector3.xAxis), CFrame.fromMatrix(low - UP * 0.1, -UP, Vector3.xAxis)
				link.beam.FaceCamera = true
				link.beam.Brightness = lit(spec.Bright)
				-- it goes the way it came: narrower and narrower, never just clearer
				local wide = spec.Wide * swell * (1 - out) ^ 1.5
				link.beam.Width0, link.beam.Width1 = wide * 0.8, wide
				link.beam.Transparency = NumberSequence.new(lerp(spec.Alpha, 1, out * out))
				if spec.Runs then
					link.beam.TextureLength = spec.Tiles -- how many times the picture runs over its length
					link.beam:SetTextureOffset((spec.Runs * t) % 1)
				end
				link.beam.Enabled = t > 0.01 and out < 0.98
			end
			if b then
				b.dark = much * smooth(t / F.Hush + 1) * (1 - out)
				grade()
			end
			if not landed and t >= F.Drops then
				landed = true
				local P = row.Pool
				onGround("HolyPool", P.Tint, lit(P.Emission), lit(P.Bright), 0.05, m.foot, m.normal, function(k: number): number?
					local over = k / P.Lasts
					return if over < 1 then P.Out * (1 - math.exp(-9 * k)) * (1 - 0.55 * smooth((over - 0.35) / 0.65)) else nil
				end, function(k: number): number return smooth((k / P.Lasts - 0.55) / 0.45) end)
				kit.shine(row, function(): Vector3? return if os.clock() - t0 < F.Drops + F.Stays then m.foot + UP * 4 else nil end, info.bright)
				kit.burst(row, { "Glint" }, m.foot + UP * 0.4, UP, Vector3.zero, 1.6, 1)
				m.touch = help.touch("Bless", m.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) or m.touch
			end
			return true
		end,
		done = function()
			local all = {}
			for _, link in links do table.insert(all, link) end
			kit.giveAll(all)
			if b then
				shades[m] = nil
				grade()
			end
		end,
	})
	-- what it leaves on them rises again
	for i = 1, row.Rise.Count[q] do
		after(F.Hush + F.Drops + 0.1 + row.Rise.For * i / row.Rise.Count[q], function()
			local limb = limbOf(row, info.target)
			if limb then kit.burst(row, { "Mote" }, limb.Position, UP, Vector3.zero, 1, 1) end
		end)
	end
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeHoly.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local D, F = row.Doom, row.Fall
		local m = marks[info.target]
		if m and (m.falls or m.gone or ((m.foot - foot) * FLAT).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, chains = {}, hits = 0, last = now, foot = foot, normal = normal, away = away, falls = nil, glow = 0, gone = false, touch = nil, attacker = info.attacker, free = 0, lean = 0, reads = StrikeHeavy.reads(row.Reads, info.attacker) }
			m = made
			marks[info.target] = made
			local P = row.Pool
			onGround("HolyPool", P.Tint, lit(P.Emission), lit(P.Bright), 0.03, foot, normal, function(_: number): number?
				if made.gone or (made.falls and os.clock() - made.falls > D.Waits + F.Drops) then return nil end
				made.glow += (P.Size[math.min(3, made.hits)] - made.glow) * 0.18
				return math.max(0.1, made.glow)
			end, function(t: number): number return P.Alpha + 0.06 * math.sin(t * 6) end)
			kit.host.run({
				step = function(t: number, dt: number): boolean
					if not made.root:IsDescendantOf(workspace) then return false end
					local over = if made.falls then made.falls + D.Waits + F.Drops + D.Holds + row.Chain.Leaves else made.last + row.Lasts
					moveChains(row, made, t, dt)
					return t < over
				end,
				done = function()
					made.gone = true
					for _, chain in made.chains do kit.giveAll(chain.links) end
					letGo(made.target)
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		local _, along = cutOf(info)
		bind(row, m, if big then 5 else 1, along)
		kit.burst(row, { "Glint" }, info.position, along, Vector3.zero, if big then 0.8 else 0.5, 1)
		if big then
			m.falls = now
			m.away, m.foot, m.normal = away, foot, normal -- where they stand now: a heavy chain walks them along
			local much = share(row, m.foot, info)
			after(D.Waits - F.Hush, function()
				if m.root:IsDescendantOf(workspace) then descend(row, m, info, much) end
			end)
		else
			m.touch = help.touch("Bless", foot, { Size = row.Send.Size * 0.4, Strength = 0.3, Seconds = 0.4 }) or m.touch
		end
	end,
}

function StrikeHoly.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeHoly.stats(): { judged: number }
	local n = 0
	for _ in marks do n += 1 end
	return { judged = n }
end

function StrikeHoly.stop()
	table.clear(marks)
end

return StrikeHoly
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeBlood', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the blood strike as a heavy one (client): the blade drinks. Every hit throws a splash out behind them that stops and lays itself on their back (StrikeSchools draws it, row.Cling); the last blow calls all of it home into the blade, and from the hilt into the one who holds it.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, loop and its own blood splash (through StrikeCombos.install); numbers in StrikeComboData.bloodHeavy.
-- Public: element (start, feed, stop, hit), install(kit, helpers, elements), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local unit, after, onGround = StrikeHeavy.unit, StrikeHeavy.after, StrikeHeavy.onGround

local StrikeBlood = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local schools: { [string]: any } -- StrikeSchools' elements: its Blood throws the splash and draws it back

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Liquid is paint: it goes dark with the night, but never so far that its edge is lost.
local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

---------------------------------------------------------------------------
-- The blade that has drunk: it comes over the point, runs up to the hilt and soaks in
---------------------------------------------------------------------------
local function drink(row: any, body: Model)
	local D = row.Drink
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return end
	local coat = kit.takeLink(kit.image("BloodCoat"), dull(D.Tint, D.Night), 0, 0.28, 8)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t > D.Comes + D.Stays + D.Soaks or not tip:IsDescendantOf(workspace) then return false end
			local a, b = base.WorldPosition, tip.WorldPosition
			local x = unit(b - a, UP)
			coat.a0.WorldCFrame, coat.a1.WorldCFrame = CFrame.fromMatrix(a, x, StrikeHeavy.aside(x)), CFrame.fromMatrix(b, x, StrikeHeavy.aside(x))
			local even = (b - a).Magnitude / 3
			coat.beam.CurveSize0, coat.beam.CurveSize1 = even, even
			coat.beam.FaceCamera = true
			local gone = math.clamp((t - D.Comes - D.Stays) / D.Soaks, 0, 1)
			local wide = D.Wide * (1 + 0.35 * math.exp(-9 * t)) * (1 - 0.35 * gone)
			coat.beam.Width0, coat.beam.Width1 = wide, wide
			local comes = smooth(t / D.Comes) * 1.15
			local keys = {}
			for k = 0, 8 do
				local u = k / 8
				-- from the point to the hilt, and away the same way
				keys[k + 1] = NumberSequenceKeypoint.new(u, 1 - math.clamp((comes - (1 - u)) / 0.15, 0, 1) * (1 - math.clamp((gone * 1.4 - (1 - u)) / 0.4, 0, 1)))
			end
			coat.beam.Transparency = NumberSequence.new(keys)
			coat.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ coat }) end,
	})
end

---------------------------------------------------------------------------
-- And from the hilt into the one who holds it: threads wind up the arm, sink into the chest, and the body beats once
---------------------------------------------------------------------------
local function take(row: any, body: Model)
	local T = row.Take
	local base = body:FindFirstChild("TrailBase", true)
	local root = kit.rootOf(body)
	if not base or not base:IsA("Attachment") or not root then return end
	local links = {}
	for i = 1, T.Threads[kit.host.level()] do links[i] = kit.takeLink(kit.image("BloodThread"), dull(T.Tint, T.Night), 0, 0.5, 10) end
	local light: Highlight? = nil
	if kit.host.level() >= T.BeatFrom then
		local made = Instance.new("Highlight")
		made.Name = "StrikeBlood"
		made.OutlineTransparency, made.FillTransparency = 1, 1
		made.DepthMode = Enum.HighlightDepthMode.Occluded
		made.FillColor = T.Beat
		made.Adornee = body
		made.Parent = kit.host.folder()
		light = made
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t > T.Runs + T.Sinks + T.Beats or not base:IsDescendantOf(workspace) or not root:IsDescendantOf(workspace) then return false end
			local hilt, heart = base.WorldPosition, root.CFrame:PointToWorldSpace(T.Heart)
			local way = heart - hilt
			local front, tail = smooth(t / T.Runs) * 1.2, smooth((t - T.Runs * 0.6) / T.Sinks) * 1.2
			for i, link in links do
				-- wound round the arm: every thread stands off to its own side and comes in from there
				local turn = i * 2 * math.pi / #links + t * 7
				local side = unit(way:Cross(UP), Vector3.xAxis)
				local off = side * math.cos(turn) + unit(side:Cross(way), UP) * math.sin(turn)
				local x0, x1 = unit(way + off * way.Magnitude * 0.9, UP), unit(way - off * way.Magnitude * 0.6, UP)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(hilt, x0, StrikeHeavy.aside(x0)), CFrame.fromMatrix(heart, x1, StrikeHeavy.aside(x1))
				link.beam.CurveSize0, link.beam.CurveSize1 = way.Magnitude * 0.7, way.Magnitude * 0.6
				link.beam.FaceCamera = true
				link.beam.Width0, link.beam.Width1 = T.Wide, T.Wide * 0.55
				link.beam.TextureLength = 0.5
				link.beam:SetTextureOffset((i * 0.37 - 3 * t) % 1)
				local keys = {}
				for k = 0, 8 do
					local u = k / 8
					keys[k + 1] = NumberSequenceKeypoint.new(u, 1 - math.clamp((front - u) / 0.2, 0, 1) * (1 - math.clamp((tail - u) / 0.2, 0, 1)))
				end
				link.beam.Transparency = NumberSequence.new(keys)
				link.beam.Enabled = tail < 1.2
			end
			if light then
				local b = (t - T.Runs) / (T.Sinks + T.Beats)
				light.FillTransparency = 1 - (if b > 0 then T.Deep * math.sin(math.pi * math.min(1, b) ^ 0.55) else 0)
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if light then light:Destroy() end
		end,
	})
end

---------------------------------------------------------------------------
-- What runs off their back gathers on the ground behind them; the last blow lifts all of it
---------------------------------------------------------------------------
type Pool = { target: Model, foot: Vector3, normal: Vector3, away: Vector3, hits: number, last: number, born: number, size: number, lifted: number?, over: boolean }
local pools: { [Model]: Pool } = setmetatable({}, { __mode = "k" }) :: any

local function thread(link: any, a: Vector3, b: Vector3, x0: Vector3, x1: Vector3, bow: number, wide0: number, wide1: number)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, x0, StrikeHeavy.aside(x0)), CFrame.fromMatrix(b, x1, StrikeHeavy.aside(x1))
	link.beam.CurveSize0, link.beam.CurveSize1 = bow, bow
	link.beam.FaceCamera = true
	link.beam.Width0, link.beam.Width1 = wide0, wide1
	link.beam.TextureLength = math.max(0.1, (b - a).Magnitude / 6)
end

local function gather(row: any, info: HitInfo, root: BasePart)
	local P = row.Pool
	local now = os.clock()
	local away = if info.attacker and kit.rootOf(info.attacker) then root.Position - kit.rootOf(info.attacker).Position else info.blow
	away = unit(away * Vector3.new(1, 0, 1), Vector3.xAxis)
	local foot, normal = help.groundUnder(root.Position + away * P.Behind, if info.attacker then { info.target, info.attacker } else { info.target })
	local p = pools[info.target]
	if p and not p.lifted and not p.over then
		p.hits += 1
		p.last = now
		return
	end
	if not kit.claim(P) then return end
	local own: Pool = { target = info.target, foot = foot, normal = normal, away = away, hits = 1, last = now, born = now, size = 0, lifted = nil, over = false }
	pools[info.target] = own
	local tint = dull(P.Tint, P.Night)
	onGround("BloodPool", tint, 0, 1, 0.06, foot, normal, function(_: number): number?
		return if own.over then nil else math.max(0.02, own.size)
	end, function(_: number): number return 0 end)
	local q = kit.host.level()
	local runs, lifts = {}, {}
	for i = 1, P.Runs.Count[q] do runs[i] = kit.takeLink(kit.image("BloodThread"), tint, 0, 0.3, 6) end
	local side = UP:Cross(away)
	kit.host.run({
		step = function(t: number, dt: number): boolean
			local left = 1 - smooth((t - own.last - row.Life + P.Sinks) / P.Sinks)
			local torso = own.target:FindFirstChild("UpperTorso")
			local back = if torso and torso:IsA("BasePart") then torso.Position else root.Position
			local lifted = if own.lifted then t - own.lifted - P.Lift.Waits else -1
			local up = math.clamp(lifted / P.Lift.Time, 0, 1)
			local want = if t - own.born < P.After then 0 else P.Size[math.min(#P.Size, own.hits)] * left * (1 - smooth(up / 0.8))
			own.size += (want - own.size) * math.min(1, dt * (if lifted > 0 then 14 else P.Pace))
			-- it keeps running off them into the pool, as long as they stand near it
			local near = ((back - own.foot) * Vector3.new(1, 0, 1)).Magnitude < 4
			for i, link in runs do
				local fall = math.clamp((t - own.born - P.After + P.Runs.Falls) / P.Runs.Falls, 0, 1)
				local f = i - (#runs + 1) / 2
				local a = back + own.away * 0.75 + side * (f * P.Runs.Apart * 0.7) - UP * 0.5
				local b = own.foot + side * (f * P.Runs.Apart)
				link.beam.Enabled = near and fall > 0 and lifted < 0 and left > 0.05
				if link.beam.Enabled then
					local to = a:Lerp(b, fall ^ 2)
					local x0 = unit(own.away * 0.7 - UP, UP)
					thread(link, a, to, x0, -UP, (to - a).Magnitude * 0.35, P.Runs.Wide * left, P.Runs.Wide * 0.7 * left)
					link.beam:SetTextureOffset((i * 0.37 - P.Runs.Speed * t) % 1)
					link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.15, 0), NumberSequenceKeypoint.new(1, 0) })
				end
			end
			if lifted > 0 then
				local L = P.Lift
				if not lifts[1] then
					for i = 1, L.Threads[q] do lifts[i] = kit.takeLink(kit.image("BloodThread"), tint, 0, 0.5, 12) end
				end
				local over_ = root.Position + UP * L.High + own.away * L.Behind
				local head, tail = smooth(up / 0.45), smooth((up - 0.5) / 0.5)
				for i, link in lifts do
					-- wound round each other like a rope being pulled tight
					local turn = i * 2 * math.pi / #lifts + lifted * L.Turns
					local off = side * math.cos(turn) + own.away * math.sin(turn)
					local a = own.foot + off * (P.Size[math.min(#P.Size, own.hits)] * 0.4 * (1 - tail)) + own.away * 0.5
					local x0, x1 = unit(UP - off * 0.3 + own.away * 0.5, UP), unit(over_ - a - own.away * 1.5, UP)
					local s0, s1 = a:Lerp(over_, tail), a:Lerp(over_, math.max(head, 0.02))
					if (s1 - s0).Magnitude > 0.1 then
						thread(link, s0, s1, x0, x1, (s1 - s0).Magnitude * 0.4, L.Wide * (1 - 0.5 * tail), L.Wide * 0.6)
						link.beam:SetTextureOffset((i * 0.37 - 5 * t) % 1)
						link.beam.Transparency = NumberSequence.new(0)
					end
					link.beam.Enabled = up < 1 and (s1 - s0).Magnitude > 0.1
				end
			end
			return left > 0 and up < 1 and root:IsDescendantOf(workspace)
		end,
		done = function()
			own.over = true
			kit.giveAll(runs)
			kit.giveAll(lifts)
			if pools[own.target] == own then pools[own.target] = nil end
			kit.release(P)
		end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeBlood.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(s: any, row: any, info: HitInfo)
		local big = help.isBig(row, info)
		local home = table.clone(info)
		home.finisher = big -- the power blow calls it home, a combo's last blow or not
		schools.Blood.hit(s, row, home)
		local root = kit.rootOf(info.target)
		local p = pools[info.target]
		if big then
			if p then p.lifted = p.lifted or os.clock() end
		elseif root then
			gather(row, info, root)
		end
		local attacker = info.attacker
		if not big or not attacker or not kit.claim(row.Drink) then return end
		after(row.Drink.After, function()
			if attacker:IsDescendantOf(workspace) then drink(row, attacker) end
		end)
		after(row.Drink.After + row.Take.After, function()
			kit.release(row.Drink)
			if attacker:IsDescendantOf(workspace) then take(row, attacker) end
		end)
	end,
}

function StrikeBlood.install(lent: any, helpers: any, elements: { [string]: any })
	kit, help, schools = lent, helpers, elements
end

function StrikeBlood.stop()
	table.clear(pools)
end

return StrikeBlood
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeNature', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the nature strike as a heavy one (client): a storm of what grows where they fight. The blade comes apart into petals; every hit sends a river of them past the one who is hit and leaves more of them circling behind; the last one draws the storm shut round them and lets it go as one great river into the sky. Petals, leaves, needles, seeds or snow blossom: the place and the season choose (kindAt).
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.natureHeavy; GrassBiomes and WorldTime (both optional) for the place and the season; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), kindAt(position), stats(), stop(). Looks only: it holds nobody; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
type Mark = { target: Model, root: BasePart, foot: Vector3, away: Vector3, row: any, hits: number, last: number, burst: number?, over: boolean, winds: number, alive: number }
type Shape = (t: number) -> (((k: number) -> Vector3)?, number, number, ((k: number) -> number)?) -- where it runs (k = 0 to 1 along it), its width, studs its petals have flown, how clear it is; nil = over

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit = StrikeHeavy.lerp, StrikeHeavy.unit
local cutOf = StrikeHeavy.cutOf

local StrikeNature = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local biomes: any, worldTime: any = nil, nil
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

-- Petals are lit by the world: darker at night, never black.
local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

---------------------------------------------------------------------------
-- What flies here: the grass knows the place, the calendar the season
---------------------------------------------------------------------------
local base: any = nil -- the row as it stands in StrikeComboData
local dressed: { [string]: any } = {} -- that row in the clothes of one kind, for one size of weapon

function StrikeNature.kindAt(position: Vector3): string
	local asked = workspace:GetAttribute("StrikeNature") -- to look at one of them (F2 menu, films)
	if type(asked) == "string" and base and base.Kinds[asked] then return asked end
	local place = "Meadow"
	if biomes then
		local mix = biomes.sample(position.X, position.Y, position.Z, nil)
		place = biomes.pick(mix, 0.5).Name
	end
	local where = base.Where[place] or base.Where.Meadow
	return where[if worldTime then worldTime.state().season else 1]
end

local function dress(row: any, name: string): any
	base = base or row
	local key = name .. (row.Fit or 1)
	local v = dressed[key]
	if v then return v end
	local K = base.Kinds[name]
	v = table.clone(row)
	v.Kind, v.Stream, v.Tints = name, "Nature" .. K.Shape .. "Stream", K.Tints
	v.Wake = table.clone(row.Wake)
	v.Wake.Layers = {}
	for i, layer in row.Wake.Layers do
		local own = table.clone(layer)
		own.Picture, own.Tint = v.Stream, K.Tints[i]
		v.Wake.Layers[i] = own
	end
	v.Puffs, v.Of = {}, {}
	for puff, spec in base.Puffs do
		local own = table.clone(spec)
		own.Asset, own.Colors = "Nature" .. K.Shape, K.Tints
		own.Size = { spec.Size[1] * K.Big, spec.Size[2] * K.Big }
		own.Rise = spec.Rise * K.Falls
		v.Of[puff] = name .. puff -- its own name: emitters are kept by name
		v.Puffs[name .. puff] = own
	end
	dressed[key] = v
	return v
end

local function throw(v: any, puff: string, at: Vector3, way: Vector3, times: number)
	kit.burst(v, { v.Of[puff] }, at, way, Vector3.zero, times, 1)
end

---------------------------------------------------------------------------
-- A ribbon of wind full of petals, along any way that keeps changing. All of the storm is made of these.
---------------------------------------------------------------------------
local function ribbon(v: any, i: number, z: number, shape: Shape, done: (() -> ())?)
	local W = v.Wind
	local q = kit.host.level()
	local n = W.Parts[q]
	local links = {}
	local tint = dull(v.Tints[(i - 1) % #v.Tints + 1], v.Night)
	for k = 1, n do links[k] = kit.takeLink(kit.image(v.Stream), tint, W.Emission, z, W.Segments[q]) end
	local t0, start = os.clock(), math.random()
	kit.host.run({
		step = function(now: number): boolean
			local at, wide, flown, clear = shape(now - t0)
			if not at or not clear then return false end
			local e = 0.01
			local p0, v0 = at(0), (at(e) - at(0)) / e
			local gone = 0
			for k, link in links do
				local k1 = k / n
				local p1 = at(k1)
				local v1 = (at(k1 + e) - at(k1 - e)) / (2 * e)
				local x0, x1 = unit(v0, UP), unit(v1, UP)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p0, x0, StrikeHeavy.aside(x0)), CFrame.fromMatrix(p1, x1, StrikeHeavy.aside(x1))
				link.beam.CurveSize0, link.beam.CurveSize1 = v0.Magnitude / n / 3, v1.Magnitude / n / 3
				link.beam.FaceCamera = true
				link.beam.Width0, link.beam.Width1 = wide, wide
				local long = (v0.Magnitude + v1.Magnitude) / 2 / n / W.Picture
				link.beam.TextureLength = math.max(long, 0.02)
				link.beam:SetTextureOffset((start + gone - flown / W.Picture) % 1)
				gone += long
				link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, clear((k - 1) / n)), NumberSequenceKeypoint.new(0.5, clear((k - 0.5) / n)), NumberSequenceKeypoint.new(1, clear(k1)) })
				link.beam.Enabled = (p1 - p0).Magnitude > 0.05
				p0, v0 = p1, v1
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if done then done() end
		end,
	})
end

-- Petals come out of nothing and are lost again: both ends of a ribbon thin out.
local function ends(k: number, soft: number, calm: number): number
	return 1 - smooth(math.min(k, 1 - k) / soft) * (1 - calm)
end

---------------------------------------------------------------------------
-- The storm
---------------------------------------------------------------------------
-- What keeps circling whoever was hit: an arc behind them, open toward the one who strikes.
local function circle(v: any, m: Mark)
	local C = v.Circle
	if m.winds >= C.Most[kit.host.level()] then return end
	m.winds += 1
	m.alive += 1
	local i = m.winds
	local high, tilt, far, turn = C.High[i], C.Tilt[i], C.Far[i], math.random() * 6
	local dir = if i % 2 == 0 then -1 else 1 -- half of them fly the other way
	local flown, before, low = 0, 0, 0
	local side = m.away:Cross(UP)
	ribbon(v, i, 0.4 + 0.08 * i, function(t: number)
		local now = os.clock()
		-- the last blow draws the storm shut: tighter, faster, then it is let go
		local shut = if m.burst then math.clamp((now - m.burst) / v.Shut.Time, 0, 1) else 0
		local calm = math.clamp((now - m.last - v.Lasts) / C.Dies, 0, 1)
		if shut >= 1 or (calm >= 1 and not m.burst) or m.over then return nil, 0, 0, nil end
		flown += (t - before) * C.Speed * (1 + v.Shut.Faster * shut)
		-- between two strings it sinks and thins round their legs, so that whoever is held sees the weapon raised against them; the next hit throws it up again
		local rest = if m.burst then 0 else smooth((now - m.last - C.Rests) / 0.3)
		low += (rest - low) * math.min(1, (t - before) * (if rest > low then 8 else 18))
		before = t
		local came = smooth(t / C.Comes)
		local half = lerp(0.3, C.Half, came) * (1 + 0.15 * shut)
		local centre = m.root.Position * FLAT + UP * (m.foot.Y + lerp(lerp(high, 3, 0.6 * shut), C.Low + 0.3 * i, low) + 0.12 * math.sin(now * 2.1 + turn))
		local wide = far * lerp(1.25, 1, came) * lerp(1, v.Shut.Far, shut * shut) + 0.5 * calm
		return function(k: number): Vector3
			local a = (k * 2 - 1) * half * dir
			local r = wide + 0.16 * math.sin(a * 3 + now * 3 + turn)
			return centre + (m.away * math.cos(a) + side * math.sin(a)) * r + UP * (math.sin(a) * tilt * (1 - 0.4 * shut) * (1 - 0.7 * low) + 0.15 * math.sin(a * 2 - now * 2.6))
		end, C.Wide * (0.45 + 0.55 * came), flown, function(k: number): number return ends(k, 0.3, math.max(calm, C.Thin * low)) end
	end, function() m.alive -= 1 end)
end

-- A river of them that is gone as fast as it came: along a curve from `from`, past `by`, to `to`. Its tail runs after its head.
local function river(v: any, i: number, from: Vector3, by: Vector3, to: Vector3, wide: number, lives: number, late: number, twist: number)
	local R = v.River
	local line = to - from
	local side = unit(line:Cross(UP), Vector3.xAxis)
	local up = unit(side:Cross(line), UP)
	local seed = math.random() * 6
	StrikeHeavy.after(late, function()
		ribbon(v, i, 0.5, function(t: number)
			local u = t / lives
			if u >= 1 then return nil, 0, 0, nil end
			local head, tail = 1 - (1 - math.min(1, u / R.Head)) ^ 2.2, smooth((u - R.Tail) / (1 - R.Tail)) * 0.85
			return function(k: number): Vector3
				local s = lerp(tail, head, k)
				local a = seed + s * R.Turns * 6.28
				-- it winds round its own way, more the further it gets
				return from * (1 - s) ^ 2 + by * (2 * s * (1 - s)) + to * (s * s) + (side * math.cos(a) + up * math.sin(a)) * (twist * s)
			end, wide * (0.6 + 0.6 * head), t * R.Speed, function(k: number): number return ends(k, 0.28, smooth((u - 0.7) / 0.3)) end
		end)
	end)
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeNature.element = {
	start = function(s: any)
		base = base or s.row
		local root = kit.rootOf(s.body)
		s.row = dress(s.row, StrikeNature.kindAt(if root then root.Position else Vector3.zero))
		StrikeHeavy.band(s)
	end,
	feed = function(s: any, at: Vector3, inner: Vector3)
		local before, along = StrikeHeavy.feed(s, at, inner)
		-- the edge comes apart: single petals stay in the air where it passed
		if before and s.row.Of and math.floor(along / s.row.Loose) > math.floor(before / s.row.Loose) then
			throw(s.row, "Loose", at:Lerp(inner, 0.3 * math.random()), UP, 1)
		end
	end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and (m.burst or m.over) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local foot = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
			base = base or row
			local made: Mark = { target = info.target, root = root, foot = foot, away = away, row = dress(row, StrikeNature.kindAt(root.Position)), hits = 0, last = now, burst = nil, over = false, winds = 0, alive = 0 }
			m = made
			marks[info.target] = made
			kit.host.run({
				step = function(t: number): boolean
					return made.root:IsDescendantOf(workspace) and (made.alive > 0 or t - made.last < 0.1)
				end,
				done = function()
					made.over = true
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		m.away = away
		local v = m.row
		local n = math.min(m.hits, 3)
		local _, along = cutOf(info)
		local R = v.River
		local side = unit(along * FLAT, away:Cross(UP))
		if not big then
			-- a river goes past them the way the blade went, and out behind; what it leaves goes on circling
			throw(v, "Petal", info.position, unit(away + along * 0.5 + UP * 0.35, UP), 0.6 + 0.25 * n)
			for i = 1, R.Count[1][q] do
				local s = if i % 2 == 1 then 1 else -1
				local start = info.position - side * (1.6 * s) - away * 0.4 + UP * (0.3 * s)
				river(v, i, start, info.position + side * (2.2 * s) + away * 1.5, root.Position + away * (R.Far[1] + n) + side * (s * -1.5) + UP * lerp(0.6, 3.4, i / 3), R.Wide[1], R.Lives[1], 0.03 * (i - 1), 0.9)
			end
			for _ = 1, v.Circle.PerHit[q] do circle(v, m) end
			help.touch("Bless", m.foot, { Size = 1.2 + 0.4 * n, Strength = 0.4, Seconds = 0.6 })
			return
		end
		m.burst = now
		throw(v, "Petal", info.position, unit(away + UP * 0.4, UP), 1)
		-- it shuts round them, whole for a breath, then all of it goes at once: away from the one who struck, and up
		while m.winds < v.Circle.Most[q] do circle(v, m) end
		local foot = m.foot
		StrikeHeavy.after(v.Shut.Time * 0.7, function()
			local middle = foot + UP * 2.6
			throw(v, "Storm", middle, unit(away * 0.9 + UP * 0.8, UP), 1)
			local across = away:Cross(UP)
			local count = R.Count[2][q]
			for i = 1, count do
				local f = if count > 1 then 2 * (i - 1) / (count - 1) - 1 else 0
				local to = foot + away * R.Far[2] * (1 - 0.18 * f * f) + across * (f * R.Fan) + UP * (R.High * (1 - 0.35 * math.abs(f)) + (i % 2) * 2.5)
				river(v, i, middle + across * (f * 0.8), foot + away * (R.Far[2] * 0.5) + across * (f * R.Fan * 0.35) + UP * 1.6, to, R.Wide[2], R.Lives[2], 0.025 * (i - 1), 1.5)
			end
		end)
		help.touch("Bless", foot, { Size = v.Send.Size, Strength = v.Send.Strength, Seconds = v.Send.Seconds })
	end,
}

function StrikeNature.install(lent: any, helpers: any)
	kit, help = lent, helpers
	local parent = script.Parent :: Instance
	local grass, clock = parent:FindFirstChild("GrassBiomes"), parent:FindFirstChild("WorldTime")
	biomes = if grass then require(grass) :: any else nil
	worldTime = if clock then require(clock) :: any else nil
end

function StrikeNature.stats(): { storms: number }
	local n = 0
	for _ in marks do n += 1 end
	return { storms = n }
end

function StrikeNature.stop()
	for _, m in marks do m.over = true end
	table.clear(marks)
end

return StrikeNature
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeDeath', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the death strike as a heavy one (client): entropy, the force death claims souls through. Every hit rules straight bounds through them that go in whole and come out in pieces; the body turns black and runs out along them, one way only; the last hit turns every bound the same way, all of it is taken in one light, and the body drops.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.deathHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: the black lies over the body, no part of it is changed, and the one who drops is posed on this client only and never while they strike or guard; who dies is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }
type Rot = { limb: BasePart, link: any, born: number, start: number }
type Bound = { link: any, way: Vector3, through: Vector3, level: Vector3, born: number, run: number }
type Mark = { target: Model, root: BasePart, away: Vector3, course: Vector3, behind: number, bounds: { Bound }, hits: number, last: number, weight: number, rots: { Rot }, ends: number?, share: number, over: boolean, crit: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, between, after = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.between, StrikeHeavy.after
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeDeath = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local lights: { Highlight } = {}
local around4 = { Vector3.xAxis, Vector3.zAxis, -Vector3.xAxis, -Vector3.zAxis }

local function cutAlong(info: HitInfo): Vector3
	local _, along = StrikeHeavy.cutOf(info)
	return along
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

---------------------------------------------------------------------------
-- The bounds: the oldest law, ruled dead straight through them. Each goes in whole on one side and comes out in pieces on the other, all of them the same way; the disorder climbs up the line.
---------------------------------------------------------------------------
local function draw(row: any, m: Mark, at: Vector3, count: number, over: number)
	local B = row.Bound
	local side = m.course:Cross(UP)
	for i = 1, count do
		if #m.bounds >= B.Most[kit.host.level()] then return end
		local k = #m.bounds
		-- each new one leans another way: over, under, from behind, never through the one who strikes
		local lean = B.Leans[k % #B.Leans + 1]
		local way = unit(m.course + UP * (lean[1] + between({ -0.05, 0.05 })) + side * lean[2] * m.behind, m.course)
		local through = at:Lerp(m.root.Position, if k == 0 then 0.35 else 0.75) + UP * lean[3] - m.root.Position
		table.insert(m.bounds, { link = kit.takeLink(kit.image("DeathBound"), WHITE, 0, 1.1, 8), way = way, through = through, born = os.clock() + over * (i - 1) / math.max(1, count), run = 0, level = UP * (((k * 0.618) % 1) * 3.4 - 1.9) + m.course * between({ -2.5, 2.5 }) })
	end
end

local function rule(row: any, m: Mark, now: number, dt: number, going: number)
	local B = row.Bound
	-- between two strings they pale, so that whoever is held sees the weapon that is raised against them
	if not m.ends then going = math.max(going, B.Pale * smooth((now - m.last - B.Calm) / 0.25)) end
	local close = if m.ends then smooth(1 - (m.ends - B.Snap - now) / B.Turns) else 0 -- the last blow turns them all one way
	for _, b in m.bounds do
		local age = now - b.born
		local link = b.link
		link.beam.Enabled = age > 0 and going < 1 and not (m.ends and now >= m.ends)
		if not link.beam.Enabled then continue end
		b.run = math.min(1, b.run + dt * (if m.ends then B.Runs[2] else B.Runs[1]))
		local way = unit(b.way:Lerp(m.course, close), m.course)
		local middle = m.root.Position + b.through:Lerp(b.level, close)
		local long = B.Long * math.min(1, age / B.Draws)
		-- at the very end they are pulled through and out
		local slip = if m.ends then math.clamp((now - m.ends + B.Snap) / B.Snap, 0, 1) ^ 2 else 0
		local from = middle + way * (-B.Before + (B.Before + 1) * slip)
		local to = middle + way * (long - B.Before)
		local x = unit(to - from, way)
		link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(from, x, StrikeHeavy.aside(x)), CFrame.fromMatrix(to, x, StrikeHeavy.aside(x))
		link.beam.FaceCamera = true
		link.beam.Width0, link.beam.Width1 = B.Wide, B.Wide
		local span = (to - from).Magnitude / B.Picture
		link.beam.TextureLength = span
		link.beam:SetTextureOffset(math.min((1 - B.Long / B.Picture) * b.run + (from - middle + way * B.Before).Magnitude / B.Picture, 0.999 - span))
		link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, going), NumberSequenceKeypoint.new(1, going) })
	end
end

---------------------------------------------------------------------------
-- The shattering: plates break out of their limbs in the limb's own colour, hang where they broke for a moment, turn black and run out along the bounds, less and less with every jerk
---------------------------------------------------------------------------
type Plate = { part: Part, limb: BasePart, off: Vector3, out: Vector3, size: Vector3, seat: CFrame, spin: Vector3, born: number, goes: number, lives: number, far: number, own: Color3, step: number }

local plates: any = nil
local broken: Model? = nil
local loose = 0

local function newPlate(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikePlate"
	part.Shape = Enum.PartType.Wedge
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material, part.Transparency = Enum.Material.SmoothPlastic, 0
	return part
end

-- All pieces lie in one model, so that one Highlight draws the edge of every one of them.
local function wreck(row: any): Model
	if broken and broken.Parent then return broken end
	local model = Instance.new("Model")
	model.Name = "StrikePlates"
	local edge = Instance.new("Highlight")
	edge.DepthMode = Enum.HighlightDepthMode.Occluded
	edge.FillTransparency, edge.OutlineTransparency = 1, row.Shatter.Edge
	edge.OutlineColor = row.Hide.Edge
	edge.Adornee = model
	edge.Parent = model
	model.Parent = kit.host.folder()
	broken = model
	return model
end

local function shatter(row: any, m: Mark, n: number, at: Vector3?, ends: number?, attacker: Model?)
	local way: Vector3? = nil
	local S = row.Shatter
	local count, big, far = S.Count[n][kit.host.level()], S.Big[n], S.Lift[n]
	local most = S.Most[kit.host.level()]
	local made: { Plate } = {}
	local now = os.clock()
	if not plates then plates = kit.pool(newPlate, S.Most[3]) end
	local limbs = {}
	for _, name in row.Limbs do
		local limb = m.target:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then table.insert(limbs, limb) end
	end
	if #limbs == 0 then return end
	-- nothing breaks loose between them and the one who strikes: the weapon and the hand that holds it stay in sight
	local beyond: { BasePart } = {}
	for _, limb in limbs do
		if (limb.Position - m.root.Position):Dot(m.away) > -0.5 then table.insert(beyond, limb) end
	end
	if #beyond > 0 then limbs = beyond end
	-- where the blade went in it breaks first
	if at then table.sort(limbs, function(a: BasePart, b: BasePart): boolean return (a.Position - at).Magnitude < (b.Position - at).Magnitude end) end
	local span = if at then math.min(#limbs, S.Near) else #limbs
	for i = 1, count do
		if loose >= most then break end
		local limb = limbs[(i - 1) % span + 1]
		local half = limb.Size / 2
		-- on one of its four sides
		local side = around4[(i + math.floor(i / 4)) % 4 + 1]
		if limb.CFrame:VectorToWorldSpace(side):Dot(m.away) < -0.3 then side = -side end
		local off = side * half * 1.02 + Vector3.new(1 - math.abs(side.X), 1, 1 - math.abs(side.Z)) * half * Vector3.new(between({ -0.8, 0.8 }), between({ -0.85, 0.85 }), between({ -0.8, 0.8 }))
		local wide = between(S.Size) * big
		local part = plates:take() :: Part
		loose += 1
		part.Parent = wreck(row)
		table.insert(made, {
			part = part, limb = limb, off = off, out = side, size = Vector3.new(S.Thick, wide * between({ 0.8, 1.5 }), wide * between({ 0.7, 1.1 })),
			seat = CFrame.lookAt(Vector3.zero, side) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.random() * 6.3, 0, 0), spin = Vector3.new(between({ -1, 1 }), between({ -1, 1 }), between({ -1, 1 })) * S.Spin,
			born = now + math.random() * S.Spreads, goes = if ends then ends - S.Lives[1] * between({ 0.9, 1.25 }) else now + between(S.Hangs), lives = if ends then S.Lives[1] else between(S.Lives), far = between(S.Far), own = limb.Color:Lerp(row.Hide.Fill, 0.3), step = -1,
		})
	end
	local ended: { [Plate]: { at: Vector3, turn: CFrame } } = {}
	kit.host.run({
		step = function(t: number): boolean
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			local left = false
			for _, p in made do
				local age = t - p.born
				local u = (t - p.goes) / p.lives
				if u >= 1 or age < 0 or p.limb.Parent == nil then
					table.insert(parts, p.part)
					table.insert(frames, CFrame.new(0, -500, 0))
					left = left or (age < 0 and p.limb.Parent ~= nil)
					continue
				end
				left = true
				-- it breaks out at once and stands off the body
				local lift = far * (1 - (1 - math.min(1, age / S.Breaks)) ^ 3)
				local gone = ended[p]
				if u <= 0 or not gone then
					local turn = p.limb.CFrame.Rotation
					gone = { at = p.limb.CFrame:PointToWorldSpace(p.off + p.out * lift) + m.away * (S.Behind * lift / far), turn = turn * p.seat }
					ended[p] = gone
				end
				local k = math.max(0, u)
				if k > 0 and not way then
					-- where they run out to: never past the weapon that hangs there between two blows
					way = m.course
					local right = UP:Cross(m.away)
					local aside_ = m.course:Dot(right)
					if not ends and aside_ * StrikeHeavy.armed(attacker, m.root.Position, right) > 0 then way = unit(m.course - right * (1.6 * aside_) + m.away * 0.5, m.away) end
				end
				local place = gone.at + (way or m.course) * (p.far * k ^ 1.7) + (gone.at - m.root.Position) * (0.35 * k)
				table.insert(parts, p.part)
				table.insert(frames, CFrame.new(place) * gone.turn * CFrame.Angles(p.spin.X * k, p.spin.Y * k, p.spin.Z * k))
				-- less and less of it, in jerks, never smoothly
				local step = math.floor(k * S.Steps)
				if step ~= p.step then
					p.step = step
					p.part.Size = p.size * Vector3.new(1, 1 - 0.8 * step / S.Steps, 1 - 0.7 * step / S.Steps)
				end
				local black = smooth((age - S.Holds) / S.Blackens)
				p.part.Color = p.own:Lerp(row.Hide.Fill, black)
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return left
		end,
		done = function()
			for _, p in made do
				plates:give(p.part)
				loose -= 1
			end
		end,
	})
end

---------------------------------------------------------------------------
-- The body as it comes apart: black over one limb after another, pieces torn off it in jerks
---------------------------------------------------------------------------
local function spread(row: any, m: Mark)
	local R = row.Rot
	local q = kit.host.level()
	local want = math.min(R.Most[q], R.Limbs[math.min(m.hits, #R.Limbs)])
	local now = os.clock()
	for _, name in row.Limbs do
		if #m.rots >= want then break end
		local limb = m.target:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") then continue end
		local has = false
		for _, r in m.rots do has = has or r.limb == limb end
		if has then continue end
		table.insert(m.rots, { limb = limb, link = kit.takeLink(kit.image("DeathRot"), WHITE, 0, R.Z, 1), born = now + 0.03 * #m.rots, start = math.random() })
	end
end

local function decay(row: any, m: Mark)
	local R, E, H = row.Rot, row.End, row.Hide
	local light = table.remove(lights)
	if not light then
		light = Instance.new("Highlight")
		light.Name = "StrikeDeath"
		light.DepthMode = Enum.HighlightDepthMode.Occluded
	end
	light.FillColor, light.OutlineColor = H.Fill, H.Edge
	light.FillTransparency, light.OutlineTransparency = 1, 1
	light.Adornee = m.target
	light.Parent = kit.host.folder()
	local shade = if m.share > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if shade then shades[m] = shade end
	local shown, torn, jerk = 0, 0, {} :: { [string]: { number } }
	local lit = false
	local flash: any, heart: any = nil, nil
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local e = if m.ends then now - m.ends else -1 -- since the light
			local t = now - m.last
			local going = if m.ends then 0 else smooth((t - row.Lasts) / R.Leaves)
			if (m.ends and e > E.Still + E.Rises) or going >= 1 or m.target.Parent == nil then return false end
			if e < 0 then
				-- it keeps eating while they stand, in jerks, never evenly
				shown += (m.weight * (1 - going) - shown) * math.min(1, dt * (if m.ends then 16 else 10))
				if now > torn and going <= 0 then
					torn = now + between(R.Every) * (if m.ends then 0.35 else 1)
					local r = m.rots[math.random(math.max(1, #m.rots))]
					if r then
						r.start = math.random()
						kit.burst(row, { if m.ends then "Drawn" else "Shred" }, r.limb.Position, m.course, Vector3.zero, 1, 1)
						for _, b in m.bounds do b.run += row.Bound.Jumps * math.random() end
					end
					for key, most in row.Jerk do jerk[key] = { (math.random() - 0.5) * most, (math.random() - 0.5) * most, (math.random() - 0.5) * most } end
				end
				local hold = math.clamp((torn - now) / R.Every[2], 0, 1) * (1 - going)
				for key, angles in jerk do StrikeHeavy.pull(m.target, key, angles, 0.8 * hold * m.weight) end
				light.FillTransparency = 1 - shown
				light.OutlineTransparency = 1 - H.Rim * math.min(1, shown * 1.6)
			end
			rule(row, m, now, dt, going)
			for _, r in m.rots do
				local age = now - r.born
				r.link.beam.Enabled = e < 0 and age > 0 and r.limb:IsDescendantOf(workspace)
				if r.link.beam.Enabled then
					local size = r.limb.Size
					local long, wide = size.Y * R.Over, math.max(size.X, size.Z) * R.Over
					local x = -r.limb.CFrame.YVector
					local grown = smooth(age / R.Grows)
					local middle = r.limb.Position
					r.link.a0.WorldCFrame, r.link.a1.WorldCFrame = CFrame.fromMatrix(middle - x * long / 2, x, StrikeHeavy.aside(x)), CFrame.fromMatrix(middle + x * long / 2, x, StrikeHeavy.aside(x))
					r.link.beam.FaceCamera = true
					r.link.beam.Width0, r.link.beam.Width1 = wide * grown, wide * grown
					r.link.beam.TextureLength = long / R.Picture
					r.link.beam:SetTextureOffset(r.start)
					-- on the arm they hold out it thins between two blows: behind it is the hand that holds the weapon
					local front = if m.ends then 0 else row.Bound.Pale * smooth((t - row.Bound.Calm) / 0.25) * smooth(((m.root.Position - middle):Dot(m.away) - 0.3) / 0.5)
					r.link.beam.Transparency = NumberSequence.new(math.max(going, front))
				end
			end
			if shade then
				shade.dark += ((if e >= 0 then m.share * (1 - smooth((e - E.Quiet) / E.Rises)) elseif m.ends then m.share * 0.6 else 0) - shade.dark) * math.min(1, dt * 18)
				grade()
			end
			if e >= 0 then
				-- one light. Then it is over, all of it, at once
				if not lit then
					lit = true
					kit.shine(row, function(): Vector3? return if os.clock() - (m.ends :: number) < E.Light then m.root.Position else nil end, true)
					local K = row.Crit
					flash = kit.takeLink(kit.image("DeathFlash"), if m.crit then K.Tint else WHITE, 1, if m.crit then K.Behind else 2.2, 1)
					if m.crit then heart = kit.takeLink(kit.image("StrikeGlow"), H.Fill, 0, K.Behind + 0.5, 1) end
				end
				if flash then
					local u = e / E.Light
					local camera = workspace.CurrentCamera
					if u >= 1 or not camera then
						kit.giveAll({ flash })
						if heart then kit.giveAll({ heart }) end
						flash, heart = nil, nil
					else
						local size = E.Size * lerp(0.75, 1.1, u ^ 0.4) / 2 * (if m.crit then row.Crit.Size else 1)
						local up = camera.CFrame.UpVector
						flash.a0.WorldCFrame, flash.a1.WorldCFrame = CFrame.fromMatrix(m.root.Position + up * size, -up, camera.CFrame.RightVector), CFrame.fromMatrix(m.root.Position - up * size, -up, camera.CFrame.RightVector)
						flash.beam.FaceCamera = true
						flash.beam.Width0, flash.beam.Width1 = size * 2, size * 2
						flash.beam.Transparency = NumberSequence.new(math.clamp((u - 0.35) / 0.65, 0, 1) ^ 0.7)
						flash.beam.Enabled = true
						if heart then
							local dark = size * row.Crit.Heart
							heart.a0.WorldCFrame, heart.a1.WorldCFrame = CFrame.fromMatrix(m.root.Position + up * dark, -up, camera.CFrame.RightVector), CFrame.fromMatrix(m.root.Position - up * dark, -up, camera.CFrame.RightVector)
							heart.beam.FaceCamera = true
							heart.beam.Width0, heart.beam.Width1 = dark * 2, dark * 2
							heart.beam.Transparency = NumberSequence.new(math.clamp((u - 0.6) / 0.4, 0, 1)) -- the dark is the last to go
							heart.beam.Enabled = true
						end
					end
				end
				light.FillColor = if m.crit then H.Fill else H.Flash
				light.FillTransparency = lerp(0.05, 1, smooth((e - 0.05) / (E.Light - 0.05)))
				light.OutlineTransparency = if m.crit then light.FillTransparency else 1
				if m.crit then light.OutlineColor = row.Crit.Rim end
				-- the strings are cut
				local limp = smooth(e / E.Drops) * (1 - smooth((e - E.Still) / E.Rises))
				StrikeHeavy.buckle(m.target, E.Sinks * limp)
				for key, angles in row.Limp do StrikeHeavy.pull(m.target, key, angles, limp) end
			end
			return true
		end,
		done = function()
			for _, r in m.rots do kit.giveAll({ r.link }) end
			for _, b in m.bounds do kit.giveAll({ b.link }) end
			if flash then kit.giveAll({ flash }) end
			if heart then kit.giveAll({ heart }) end
			light.Adornee = nil
			light.FillTransparency, light.OutlineTransparency = 1, 1
			table.insert(lights, light)
			if shade then
				shades[m] = nil
				grade()
			end
			m.over = true
			-- the same body may already be a new mark
			if marks[m.target] == m then
				StrikeHeavy.letGo(m.target)
				marks[m.target] = nil
			end
			kit.release(row)
		end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeDeath.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and m.ends then
			if now < m.ends then return end -- it is being taken in already
			m.last = now
			m = nil :: any
		end
		if not m then
			if not kit.claim(row) then return end
			-- everything runs out the way the first blade went, across the fight
			local across = away:Cross(UP)
			local course = unit((if cutAlong(info):Dot(across) < 0 then -across else across) + UP * row.Bound.Up, across)
			local made: Mark = { target = info.target, root = root, away = away, course = course, behind = if course:Cross(UP):Dot(away) > 0 then 1 else -1, bounds = {}, hits = 0, last = now, weight = 0, rots = {}, ends = nil, share = share(row, root.Position, info), over = false, crit = false }
			m = made
			marks[info.target] = made
			decay(row, made)
		end
		m.hits += 1
		m.last = now
		m.away = away
		local n = math.min(m.hits, 3)
		local B = row.Bound
		if big then
			m.hits = #row.Rot.Limbs
			m.weight = row.Rot.Weight[4]
			m.crit = info.critical == true
			m.ends = now + row.End.Waits
			spread(row, m)
			draw(row, m, info.position, B.Count[4][q], B.Over)
			shatter(row, m, 4, nil, m.ends)
			after(row.End.Waits, function() help.touch("Bless", root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) end)
		else
			m.weight = row.Rot.Weight[n]
			spread(row, m)
			draw(row, m, info.position, B.Count[n][q], 0.05)
			shatter(row, m, n, info.position, nil, info.attacker)
			kit.burst(row, { "Shred" }, info.position, m.course, Vector3.zero, 1 + n, 1)
		end
	end,
}

function StrikeDeath.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeDeath.stats(): { marks: number }
	local n = 0
	for _ in marks do n += 1 end
	return { marks = n }
end

function StrikeDeath.stop()
	table.clear(marks)
	for _, light in lights do light:Destroy() end
	table.clear(lights)
	if plates then plates:destroy() end
	if broken then broken:Destroy() end
	plates, broken, loose = nil, nil, 0
end

return StrikeDeath
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeForce', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the force strike as a heavy one (client): weight, and it is in the weapon. No light and no colour, only bent air. Every hit makes the blade heavier: stones leave the ground and hang round it, its cut grows wider, the knees of whoever it hits give. The last one puts all of it into one blow: the stones go down with the blade and the ground is shoved away in front of it.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, pools and loop (through StrikeCombos.install); numbers in StrikeComboData.forceHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is slowed or held by it; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local MAX_DT = 0.05

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
type Block = { part: Part, home: CFrame, high: number, late: number }
type Stone = { part: Part, at: Vector3, from: Vector3, along: number, out: number, turn: number, rises: number, seat: CFrame, home: boolean, loud: boolean, loose: boolean, lies: boolean, told: boolean, turned: number, spin: Vector3, born: number, speed: Vector3 }
type Load = { body: Model, hits: number, last: number, stones: { Stone }, slam: { at: Vector3, away: Vector3, when: number, broken: boolean }?, drops: number?, foot: Vector3, normal: Vector3, away: Vector3 }
type Mark = {
	target: Model, foot: Vector3, normal: Vector3, away: Vector3, hits: number, last: number, size: number, want: number, fallen: number?, over: boolean,
	bent: number, sag: number, blocks: { Block },
}

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, around, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.between
local aside = StrikeHeavy.aside
local onGround, after, waver = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.waver
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeForce = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local loads: { [Model]: Load } = setmetatable({}, { __mode = "k" }) :: any -- what each weapon carries
local pool: any = nil
local FLAT = Vector3.new(1, 0, 1)
local out = 0 -- blocks in use

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

---------------------------------------------------------------------------
-- Blocks: earth that is shoved up in front of the blow, and small stones the weapon draws to itself
---------------------------------------------------------------------------
local function newBlock(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeBlock"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

local function takeBlock(row: any, size: Vector3, stone: boolean?): Part?
	local B = row.Blocks
	if out >= B.Most[kit.host.level()] then return nil end
	if not pool then pool = kit.pool(newBlock, 72) end
	out += 1
	local part = pool:take() :: Part
	-- slabs of ground are wedges with an edge; stones are blunt, so that together they read as one boulder
	part.Shape = if stone then (if math.random() < 0.5 then Enum.PartType.Block else Enum.PartType.Wedge) elseif math.random() < 0.6 then Enum.PartType.CornerWedge else Enum.PartType.Wedge
	part.Size, part.Material, part.Transparency = size, B.Material, 0
	part.Color = dull((if stone then B.Stone else B.Color):Lerp(B.Dark, math.random() * 0.6), row.Night * 0.6)
	part.Parent = kit.host.folder()
	return part
end

-- They let go of the blade, a little way towards the one who was struck.
local function drop(row: any, mine: Load, now: number)
	mine.drops = nil
	for _, s in mine.stones do
		if s.loose then continue end
		s.loose, s.lies, s.told, s.born, s.turned = true, false, false, now, 0
		s.speed = mine.away * between({ 2, 7 }) + around(s.turn) * between({ 0.5, 3 }) + UP * between({ 0, 4 })
	end
end

-- A swing calls them: off the ground and onto the steel while it runs, so that every blow lands with their weight.
local function summon(row: any, mine: Load, now: number)
	local L = row.Load
	mine.drops = now + L.Misses
	for i, s in mine.stones do
		if not s.loose then continue end
		s.loose, s.home, s.from, s.born, s.rises, s.speed = false, false, s.at, now + L.Late * (i % 4), L.Flies, Vector3.zero
	end
end

-- The weapon's stones: thrown out of the ground by each hit, on the blade only while it cuts, on the ground between.
local function load(row: any, body: Model, m: Mark): Load?
	local mine = loads[body]
	if mine then return mine end
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return nil end
	local made: Load = { body = body, hits = 0, last = os.clock(), stones = {}, slam = nil, drops = nil, foot = m.foot, normal = m.normal, away = m.away }
	loads[body] = made
	local L = row.Load
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			if not tip:IsDescendantOf(workspace) then return false end
			local head = tip.WorldPosition
			local hilt = base.WorldPosition:Lerp(head, -0.6) -- the trail's inner point sits half way up the blade
			local axis = unit(head - hilt, UP)
			local x = unit(axis:Cross(if math.abs(axis.Y) < 0.9 then UP else Vector3.xAxis), Vector3.xAxis)
			local y = axis:Cross(x)
			local slam = made.slam
			if slam and now >= slam.when + L.Slams and not slam.broken then
				slam.broken = true
				for _, s in made.stones do
					-- to both sides and away, never back at the one who strikes
					local out_ = around(s.turn) * 0.75
					out_ -= slam.away * math.min(0, out_:Dot(slam.away))
					s.speed = unit(slam.away * between({ 0.2, 1.3 }) + out_, slam.away) * between({ 7, 20 }) + UP * between({ 4, 17 })
				end
			end
			local tired = now - made.last - L.Lasts
			if not slam and made.drops and now >= made.drops then drop(row, made, now) end
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			for i, s in made.stones do
				local t = math.max(0, now - s.born)
				if slam and s.speed ~= Vector3.zero then
					-- the mass breaks on the ground, every stone its own way
					s.speed -= UP * (70 * dt)
					s.at += s.speed * dt
					parts[i], frames[i] = s.part, CFrame.new(s.at) * CFrame.Angles(s.spin.X * t, s.spin.Y * t, s.spin.Z * t)
					continue
				elseif tired > 0 then
					s.at -= UP * (4 * dt) -- back into the ground they came from
				elseif s.loose then
					-- between the blows they lie on the ground: the blade is free and can be read
					if s.lies then
						if s.told then continue end
						s.told = true
					else
						s.speed -= UP * (L.Falls * dt)
						s.at += s.speed * dt
						local floor = help.onSlope(made.foot, made.normal, s.at.X, s.at.Z).Y + s.part.Size.Y * 0.25
						if s.at.Y < floor and s.speed.Y < 0 then
							s.at = Vector3.new(s.at.X, floor, s.at.Z)
							s.lies = true
							if s.loud then kit.burst(row, { "Grit" }, s.at, UP, Vector3.zero, 0.3, 1) end
						end
						s.turned = t
					end
					parts[i], frames[i] = s.part, CFrame.new(s.at) * CFrame.Angles(s.spin.X * s.turned, s.spin.Y * s.turned, s.spin.Z * s.turned)
					continue
				else
					-- out of the ground slowly, then home into its place on the blade: there it sits, rigid with the steel, one mass
					local a = s.turn
					local goal = hilt:Lerp(head, s.along) + (x * math.cos(a) + y * math.sin(a)) * s.out
					local rise = math.clamp(t / s.rises, 0, 1)
					if rise < 1 then
						s.at = s.from:Lerp(goal, rise ^ 3) + UP * (L.Lifts * smooth(math.min(1, rise * 1.6)) * (1 - rise ^ 3))
					else
						-- the last blow: the whole mass goes on down into the ground, faster than the blade
						s.at = if slam then goal + (slam.at - head) * math.clamp((now - slam.when) / L.Slams, 0, 1) ^ 2 else goal
						if not s.home then
							s.home = true
							if s.loud then kit.burst(row, { "Grit" }, goal, UP, Vector3.zero, 0.3, 1) end
						end
						parts[i], frames[i] = s.part, CFrame.fromMatrix(s.at, x, axis) * s.seat
						continue
					end
				end
				parts[i], frames[i] = s.part, CFrame.new(s.at) * CFrame.Angles(s.spin.X * t, s.spin.Y * t, s.spin.Z * t)
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return if slam then now - slam.when < L.Breaks else tired < 0.4
		end,
		done = function()
			for _, s in made.stones do
				pool:give(s.part)
				out -= 1
			end
			table.clear(made.stones)
			if loads[body] == made then loads[body] = nil end
		end,
	})
	return made
end

local function gather(row: any, mine: Load, m: Mark, count: number, n: number)
	local L = row.Load
	for i = 1, count do
		local size = between(L.Size[n])
		local part = takeBlock(row, Vector3.new(size * between({ 0.55, 0.8 }), size * between({ 0.9, 1.3 }), size * between({ 0.8, 1.2 })), true)
		if not part then return end
		-- beside and behind them, never under the one who strikes
		local at = m.foot + unit(around(math.random() * 2 * math.pi) + m.away * 0.9, m.away) * lerp(1, 2.8, math.random())
		local from = help.onSlope(m.foot, m.normal, at.X, at.Z) - UP * size
		part.CFrame = CFrame.new(from)
		local k = #mine.stones
		-- packed from the point down, layer on layer: the golden angle leaves no gap twice
		table.insert(mine.stones, {
			part = part, at = from, from = from, turn = k * 2.39996, along = lerp(L.Along[2], L.Along[1], ((k * 0.618) % 1)), out = L.Out[n] * between({ 0.8, 1.1 }),
			rises = L.Flies, loose = true, lies = false, told = false, turned = 0, seat = CFrame.Angles(between({ -0.5, 0.5 }), math.random() * 6.3, between({ -0.5, 0.5 })), home = false, loud = i % 3 == 1,
			spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 9, born = os.clock(), speed = UP * between(L.Jumps) + unit((at - m.foot) * FLAT, m.away) * between({ 0, 2.5 }),
		})
	end
end

-- Slabs of turf and earth, thrown up row after row in front of the blow; the further away the later, none in the way of the eye.
local function tilt(row: any, m: Mark, rows: number, big: number)
	local B = row.Blocks
	local side0 = UP:Cross(m.away)
	for line = 1, rows do
		local R = B.Rows[line]
		local count = R.Count[kit.host.level()]
		for i = 1, count do
			local angle = ((i - 0.5) / count - 0.5) * B.Fan + (math.random() - 0.5) * 0.25
			local way = m.away * math.cos(angle) + side0 * math.sin(angle)
			local size = lerp(B.Size[1], B.Size[2], math.random()) * R.Big * big * (1 - 0.35 * math.abs(angle) / B.Fan)
			local part = takeBlock(row, Vector3.new(size * between({ 0.8, 1.2 }), size * between({ 0.6, 0.95 }), size * between({ 0.8, 1.2 })))
			if not part then return end
			local at = m.foot + way * (R.Out * between({ 0.88, 1.12 }))
			local side = UP:Cross(way)
			local lean = CFrame.fromAxisAngle(side, -math.rad(between(B.Lean)))
			local home = CFrame.new(help.onSlope(m.foot, m.normal, at.X, at.Z)) * lean * CFrame.fromMatrix(Vector3.zero, side, UP) * CFrame.Angles(0, between({ -0.5, 0.5 }), between({ -0.2, 0.2 }))
			part.CFrame = home - UP * 6
			table.insert(m.blocks, { part = part, home = home, high = part.Size.Y * 0.2, late = os.clock() + B.Apart * (line - 1) + math.random() * 0.03 })
		end
	end
end

---------------------------------------------------------------------------
-- The shove: air pressed together in front of the blade goes through them and on
---------------------------------------------------------------------------
local function shove(row: any, from: Vector3, way: Vector3, far: number, lasts: number, wide: number, alpha: number, late: number)
	local link = kit.takeLink(kit.image("ForceCap"), dull(row.Tint, row.Night), 0, 1.2, 1)
	local t0 = os.clock() + late
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / lasts
			if u >= 1 then return false end
			if u < 0 then return true end
			local run = 1 - (1 - u) ^ 2.6 -- all of it at once, then the air takes it
			local head = from + way * (far * run)
			local w = wide * (0.45 + 0.55 * run)
			local deep = w * 0.8 * (1 - 0.55 * u)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(head - way * deep, way, aside(way)), CFrame.fromMatrix(head, way, aside(way))
			link.beam.FaceCamera = true
			link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
			link.beam.Width0, link.beam.Width1 = w, w
			link.beam.Transparency = NumberSequence.new(lerp(alpha, 1, u ^ 1.8))
			link.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

local function ring(row: any, m: Mark, size: number, lives: number)
	local R = row.Ring
	onGround("ForceRing", dull(row.Tint, row.Night), 0, 1, 0.14, m.foot, m.normal, function(t: number): number?
		return if t < lives then size * (0.15 + 0.85 * (1 - (1 - t / lives) ^ 2.4)) else nil
	end, function(t: number): number return lerp(R.Alpha, 1, (t / lives) ^ 1.8) end)
end

---------------------------------------------------------------------------
-- One who is made heavy: ground, knees and blocks in one loop
---------------------------------------------------------------------------
local function press(row: any, m: Mark)
	local C, B = row.Crater, row.Blocks
	onGround("ForceCrater", dull(Color3.new(1, 1, 1), row.Night), 0, 1, 0.04, m.foot, m.normal, function(_: number): number?
		return if m.over then nil else math.max(0.05, m.size)
	end, function(_: number): number
		return lerp(C.Alpha, 1, smooth((os.clock() - m.last - (if m.fallen then C.Stays else row.Lasts)) / C.Heals))
	end, m.away) -- the ground breaks the way the blow went
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			m.size += (m.want - m.size) * math.min(1, dt * C.Pace)
			-- down at once, up again slowly
			local hold = now - m.last - row.KneesFor
			local goal = if hold < 0 then m.sag else m.sag * (1 - smooth(hold / 0.4))
			m.bent += (goal - m.bent) * math.min(1, dt * (if goal > m.bent then 32 else 14))
			StrikeHeavy.buckle(m.target, m.bent)
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			local rests = if m.fallen then smooth((now - m.fallen - B.Rest) / B.Sinks) else smooth((now - m.last - row.Lasts) / B.Sinks)
			for i, b in m.blocks do
				local t = math.max(0, now - b.late)
				local u = 1 - (1 - math.min(1, t / B.Rises)) ^ 2
				local at = b.home + UP * (b.high - b.part.Size.Y * 2 * (1 - u))
				parts[i], frames[i] = b.part, at - UP * (2.2 * rests)
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return now - m.last < (if m.fallen then C.Stays else row.Lasts) + C.Heals
		end,
		done = function()
			for _, b in m.blocks do
				pool:give(b.part)
				out -= 1
			end
			table.clear(m.blocks)
			m.over = true
			-- the same body may already stand on a new piece of ground
			if marks[m.target] == m then
				StrikeHeavy.letGo(m.target)
				marks[m.target] = nil
			end
			kit.release(row)
		end,
	})
end

local function puffs(row: any, m: Mark, count: number, far: number, size: number)
	local turn = math.random() * 6
	for i = 1, count do
		local way = around(turn + 2 * math.pi * i / count)
		kit.burst(row, { "Dust" }, m.foot + way * far + UP * 0.35, unit(way + UP * 0.12, UP), Vector3.zero, 1, size)
	end
	kit.burst(row, { "Grit" }, m.foot + UP * 0.3, UP, Vector3.zero, size, 1)
end

-- The last blow: everything the weapon has gathered, in one instant.
local function slam(row: any, m: Mark, mine: Load?, info: HitInfo, much: number)
	local S = row.Slam
	local q = kit.host.level()
	local t0 = os.clock()
	if much > 0 then
		local b = { dark = 0, hard = 0, ease = 0, look = row.Screen }
		shades[m] = b
		kit.host.run({
			step = function(now: number): boolean
				local t = now - t0
				b.dark = much * smooth(t / 0.12) * (1 - smooth((t - 0.12) / (S.Dark - 0.12)))
				grade()
				return t < S.Dark
			end,
			done = function()
				shades[m] = nil
				grade()
			end,
		})
	end
	if mine then mine.slam = { at = m.foot + m.away * 1.6 + UP * 0.5, away = m.away, when = t0, broken = false } end
	-- down with the blade first
	local down = unit(m.away * 0.55 - UP, -UP)
	for i = 1, S.Down[q] do shove(row, info.position + UP * (3.4 - 0.5 * i) - m.away * 0.6, down, 4.6, 0.16, S.Wide * (0.75 + 0.12 * i), 0.05 + 0.1 * i, 0.02 * (i - 1)) end
	after(S.Falls, function()
		local now = os.clock()
		m.fallen, m.last = now, now
		m.want, m.sag = row.Crater.Size[4], row.Knees[4]
		tilt(row, m, #row.Blocks.Rows, 1)
		ring(row, m, row.Ring.Size[4], row.Ring.Seconds[2])
		-- then along the ground, away from the one who struck
		for i = 1, S.Ahead[q] do
			local angle = if S.Ahead[q] > 1 then ((i - 1) / (S.Ahead[q] - 1) - 0.5) * 1.1 else 0
			local way = m.away * math.cos(angle) + UP:Cross(m.away) * math.sin(angle)
			shove(row, m.foot + UP * 1.3, unit(way + UP * 0.05, way), S.Far, S.Lasts, S.Wide * (1 - 0.35 * math.abs(angle)), 0.1, 0.03 * math.abs(angle))
		end
		puffs(row, m, 9, 2.6, 1.5)
		for i, R in row.Blocks.Rows do
			after(row.Blocks.Apart * (i - 1), function() kit.burst(row, { "Dust", "Grit" }, m.foot + m.away * R.Out + UP * 0.6, unit(m.away + UP * 0.5, UP), Vector3.zero, 1.4, 1.5 * R.Big) end)
		end
		help.touch("Press", m.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
		for i = 1, 3 do waver(row, function(): Vector3? return m.foot + m.away * (2.4 * i + 9 * (os.clock() - now)) + UP * 2.2 end, 5, 0.45) end
	end)
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeForce.element = {
	start = function(s: any)
		local mine = loads[s.body]
		if mine and not mine.slam then summon(s.row, mine, os.clock()) end
		-- no arc: the air itself gives way before the blade (and the cut's way is still noted for the hit)
		s.tips, s.insides, s.along = {}, {}, {}
	end,
	feed = function(s: any, at: Vector3, base: Vector3)
		StrikeHeavy.feed(s, at, base)
		local D = s.row.Dent
		local now = os.clock()
		if now < (s.dents or 0) then return end
		s.dents = now + D.Every
		waver(s.row, function(): Vector3? return at:Lerp(base, 0.3) end, D.Size, D.Lasts)
	end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local big = help.isBig(row, info)
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * Vector3.new(1, 0, 1), Vector3.xAxis)
		local m = marks[info.target]
		if m and (m.over or m.fallen or ((root.Position - m.foot) * Vector3.new(1, 0, 1)).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
			local under, normal = help.groundUnder(root.Position, ignore)
			local made: Mark = { target = info.target, foot = under, normal = normal or UP, away = away, hits = 0, last = now, size = 0.2, want = 0.2, fallen = nil, over = false, bent = 0, sag = 0, blocks = {} }
			m = made
			marks[info.target] = made
			press(row, made)
		end
		m.hits += 1
		m.last = now
		m.away = away
		local mine = if info.attacker then load(row, info.attacker, m) else nil
		if mine then
			mine.hits += 1
			mine.last = now
			mine.foot, mine.normal, mine.away = m.foot, m.normal, away
			if not big then mine.drops = now + row.Load.Holds end
		end
		local n = math.min(3, if mine then math.max(mine.hits, m.hits) else m.hits)
		m.sag = row.Knees[n]
		if big then
			slam(row, m, mine, info, share(row, root.Position, info))
			return
		end
		local P = row.Shove
		m.want = row.Crater.Size[n]
		local way = unit(away - UP * 0.12, away)
		for i = 1, math.min(P.Count[kit.host.level()], n + 1) do shove(row, info.position - away * 0.4, way, P.Far[n] * (1 - 0.16 * (i - 1)), P.Lasts, P.Wide[n] * (1 - 0.14 * (i - 1)), P.Alpha, 0.035 * (i - 1)) end
		ring(row, m, row.Ring.Size[n], row.Ring.Seconds[1])
		kit.burst(row, { "Dust", "Grit" }, m.foot + away * 1.2 + UP * 0.4, unit(away + UP * 0.25, UP), Vector3.zero, 0.8 + 0.5 * n, 0.7 + 0.2 * n)
		if n == m.hits or m.hits == 1 then tilt(row, m, 1, row.Answers[n]) end -- the ground answers, higher every time
		if mine then gather(row, mine, m, row.Load.Count[n][kit.host.level()], n) end
		waver(row, function(): Vector3? return root.Position + away * (1 + P.Far[n] * 2 * (os.clock() - now)) end, P.Wide[n] * 1.1, 0.35)
	end,
}

function StrikeForce.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeForce.stats(): { marks: number, blocks: number, loads: number }
	local n = 0
	for _ in marks do n += 1 end
	local k = 0
	for _ in loads do k += 1 end
	return { marks = n, blocks = out, loads = k }
end

function StrikeForce.stop()
	table.clear(marks)
	table.clear(loads)
	if pool then pool:destroy() end
	pool, out = nil, 0
end

return StrikeForce
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeCorruption', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: Amaria's corruption strike as a heavy one (client): every swing is a pale sheet ruled with straight wine lines, every hit leaves one more line on the struck one, and when the last blow finds them ruled it grants one of her five wishes: to have her back, to be held, to be known, to be seen, to rest.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams and loop (through StrikeCombos.install); numbers in StrikeComboData.corruptionHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), wishOf(attacker), install(kit, helpers), stats(), stop(). Looks only: nothing here moves, holds or hurts anyone; what a wish does to a fighter is the server's (not built yet). The wish is the attribute row.Attribute on the attacker, else on the workspace.

local Players = game:GetService("Players")

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)
local AWAY = CFrame.new(0, -500, 0)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }
type Line = { limb: BasePart, link: any }
type Twin = { model: Model, parts: { BasePart }, source: { BasePart }, whole: boolean, at: Vector3, record: { { CFrame } }, struck: number, shown: number, colour: number, lines: { Line } }
type Stand = { cut: any, twin: Twin?, foe: Vector3, aside: number? } -- where the struck one stood; degrees round them that it steps aside
type Mark = { target: Model, root: BasePart, attacker: Model?, away: Vector3, hits: number, last: number, lines: { Line }, stands: { Stand }, wish: string?, ends: number?, plucked: number, copies: { Twin }, share: number, over: boolean, place: any?, ruled: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local before = StrikeHeavy.before
local lerp, unit, after, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.after, StrikeHeavy.between
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeCorruption = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local lights: { Highlight } = {}
local spare: { [Model]: { Twin } } = setmetatable({}, { __mode = "k" }) :: any -- copies of a fighter that wait for their next strike

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Up, a while whole, and down again: 0 to 1 to 0.
local function breath(t: number, up: number, holds: number, down: number): number
	return smooth(t / up) * (1 - smooth((t - up - holds) / down))
end

local function mine(body: Model?): boolean
	local me = Players.LocalPlayer
	return body ~= nil and me ~= nil and me.Character == body
end

---------------------------------------------------------------------------
-- The lines on a body: level, and the same lines over every limb, as if it had been ruled standing. They never wave; struck, they swing like a string
---------------------------------------------------------------------------
local function ruled(limb: BasePart, row: any, picture: string): Line
	return { limb = limb, link = kit.takeLink(kit.image(picture), WHITE, 0, row.Lines.Z, 1) }
end

-- from, to = which lines (counted down from a point high over them), nil = all. pluck = how far they swing, in gaps.
local function rule(row: any, line: Line, middle: Vector3, from: number?, to: number?, swing: number, alpha: number)
	local L = row.Lines
	local beam, limb = line.link.beam, line.limb
	local camera = workspace.CurrentCamera
	if alpha >= 1 or not camera or limb.Parent == nil then
		beam.Enabled = false
		return
	end
	local frame, half = limb.CFrame, limb.Size / 2
	local axis = frame.YVector
	local a, b = frame.Position + axis * half.Y, frame.Position - axis * half.Y
	local eye = middle + UP * L.Over
	local d0, d1 = (a - eye).Magnitude / L.Gap, (b - eye).Magnitude / L.Gap
	-- a limb held level lies along its lines: they are ruled across it instead
	if math.abs(d1 - d0) < half.Y / L.Gap then
		local centre, step = (d0 + d1) / 2, half.Y / L.Gap * (if d1 < d0 then -1 else 1)
		d0, d1 = centre - step, centre + step
	end
	if d1 < d0 then a, b, d0, d1 = b, a, d1, d0 end
	if from and to then
		local lo, hi = math.max(d0, from), math.min(d1, to)
		if hi - lo < 0.05 then
			beam.Enabled = false
			return
		end
		a, b = a:Lerp(b, (lo - d0) / (d1 - d0)), a:Lerp(b, (hi - d0) / (d1 - d0))
		d0, d1 = lo, hi
	end
	local x = unit(b - a, -UP)
	local side = unit(x:Cross(camera.CFrame.Position - (a + b) / 2), frame.XVector)
	line.link.a0.WorldCFrame, line.link.a1.WorldCFrame = CFrame.fromMatrix(a, x, side), CFrame.fromMatrix(b, x, side)
	-- as wide as the limb looks from here, so that no line stands out beside it
	local wide = 0.92 * (half.X * 2 * math.abs(frame.XVector:Dot(side)) + half.Z * 2 * math.abs(frame.ZVector:Dot(side)))
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = wide, wide
	beam.TextureLength = d1 - d0
	beam:SetTextureOffset((d0 + swing) % 1)
	beam.Transparency = NumberSequence.new(alpha)
	beam.Enabled = true
end

local function limbsOf(row: any, body: Model, most: number): { BasePart }
	local found: { BasePart } = {}
	for _, name in row.Limbs do
		local limb = body:FindFirstChild(name)
		if limb and limb:IsA("BasePart") and #found < most then table.insert(found, limb) end
	end
	return found
end

---------------------------------------------------------------------------
-- A copy of a fighter. Bare: the limbs and the weapon, pale and without a face. Whole: everything they wear, in their own colours
---------------------------------------------------------------------------
local function copyOf(row: any, body: Model, whole: boolean): Twin?
	local T = row.Twin
	local tip = body:FindFirstChild("TrailTip", true)
	local held = tip and tip:FindFirstAncestorWhichIsA("Model")
	if held == body then held = nil end
	local source: { BasePart } = {}
	local function add(d: Instance?)
		if d and d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Transparency < 1 and #source < T.Parts and not table.find(source, d) then table.insert(source, d) end
	end
	-- the limbs that are ruled come first
	for _, name in row.Limbs do add(body:FindFirstChild(name)) end
	for _, name in row.Ends do add(body:FindFirstChild(name)) end
	if whole then
		for _, d in body:GetDescendants() do
			if not (held and d:IsDescendantOf(held)) then add(d) end
		end
	elseif held then
		for _, d in held:GetDescendants() do add(d) end
	end
	if #source == 0 then return nil end
	local kept = spare[body]
	for i, old in kept or {} do
		if old.whole ~= whole then continue end
		table.remove(kept, i)
		-- another weapon or other clothes since then: that copy is out of date
		local same = #old.source == #source
		for k, part in source do same = same and old.source[k] == part end
		if same then return old end
		old.model:Destroy()
		break
	end
	local model = Instance.new("Model")
	model.Name = "StrikeTwin"
	local parts: { BasePart } = {}
	for i, from in source do
		local part = from:Clone() :: BasePart
		for _, d in part:GetChildren() do
			if not (d:IsA("DataModelMesh") or (whole and (d:IsA("Decal") or d:IsA("SurfaceAppearance")))) then d:Destroy() end
		end
		part.Name = "StrikeTwinPart"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		if not whole then
			part.Material = Enum.Material.SmoothPlastic
			if part:IsA("MeshPart") then part.TextureID = "" end
		end
		part.Parent = model
		parts[i] = part
	end
	return { model = model, parts = parts, source = source, whole = whole, at = Vector3.zero, record = {}, struck = 1, shown = 0, colour = -1, lines = {} }
end

local function keep(body: Model, twin: Twin)
	for _, line in twin.lines do kit.giveAll({ line.link }) end
	twin.lines, twin.record, twin.colour, twin.shown = {}, {}, -1, 0
	twin.model.Parent = nil
	local kept = spare[body] or {}
	spare[body] = kept
	table.insert(kept, twin)
end

local function snapshot(twin: Twin)
	local frames = {}
	for i, part in twin.source do frames[i] = part.CFrame end
	table.insert(twin.record, frames)
end

-- shown 0..1; dark 0..1 while they hold their breath
local function pose(row: any, twin: Twin, frame: number, shown: number, dark: number, swing: number, move: CFrame?)
	if shown <= 0.01 then
		if twin.shown > 0 then twin.model.Parent = nil end
		twin.shown = 0
		for _, line in twin.lines do line.link.beam.Enabled = false end
		return
	end
	local frames = twin.record[math.clamp(math.floor(frame + 0.5), 1, #twin.record)]
	if not frames then return end
	if move then
		local moved = table.create(#frames)
		for i, at in frames do moved[i] = move * at end
		frames = moved
	end
	if twin.shown == 0 then twin.model.Parent = kit.host.folder() end
	workspace:BulkMoveTo(twin.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	if math.abs(shown - twin.shown) > 0.02 or math.abs(dark - twin.colour) > 0.05 then
		local T = row.Twin
		local tint = T.Pale:Lerp(T.Dark, math.max(T.Matt, dark)) -- never white, not in the blow either
		if kit.isNight() then tint = tint:Lerp(Color3.new(), T.Night) end
		for _, part in twin.parts do
			part.Transparency = 1 - shown
			if not twin.whole then part.Color = tint end
		end
		twin.shown, twin.colour = shown, dark
	end
	local middle = if move then move * twin.at else twin.at
	for _, line in twin.lines do rule(row, line, middle, nil, nil, swing, 1 - shown) end
end

-- Keeps every movement of the one who strikes, from the first moment of the swing until it is over, so that a copy can make it again.
local function film(row: any, s: any)
	local T = row.Twin
	local twin = copyOf(row, s.body, false)
	if not twin then return end
	s.twin = twin
	local t0, last, over = os.clock(), 0, nil :: number?
	kit.host.run({
		step = function(now: number): boolean
			if s.done and not over then over = now end
			if now - last >= T.Every and #twin.record < T.Most and not (over and now - over > T.After) then
				last = now
				snapshot(twin)
			end
			return now - t0 < T.Gives and not (over and now - over > T.Waits)
		end,
		done = function()
			if not s.stands then keep(s.body, twin) end -- it hit nobody
		end,
	})
end

---------------------------------------------------------------------------
-- Slips: flat pieces in one pool, for the wishes that open, copy or lay down a body. place(i, t) = frame, size, transparency
---------------------------------------------------------------------------
type Slip = { part: Part, face: Decal, backs: Decal }
local slips: any = nil
local slipsOut = 0

local function newSlip(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeSlip"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local decal = Instance.new("Decal")
		decal.Name = if side == Enum.NormalId.Front then "Face" else "Lines"
		decal.Face = side
		decal.Parent = part
	end
	return part
end

type Piece = { colour: Color3, face: string?, back: string?, place: (t: number) -> (CFrame, Vector3, number) }

local function lay(row: any, pieces: { Piece }, lives: number)
	local most = row.Slips.Most[kit.host.level()]
	if not slips then slips = kit.pool(newSlip, row.Slips.Most[3]) end
	local used: { { part: Part, piece: Piece, clear: number } } = {}
	for _, piece in pieces do
		if slipsOut >= most then break end
		local part = slips:take() :: Part
		slipsOut += 1
		part.Color = if kit.isNight() then piece.colour:Lerp(Color3.new(), row.Twin.Night) else piece.colour
		local face, back = part:FindFirstChild("Face") :: Decal, part:FindFirstChild("Lines") :: Decal
		face.Texture, back.Texture = piece.face or "", piece.back or ""
		part.Parent = kit.host.folder()
		table.insert(used, { part = part, piece = piece, clear = -1 })
	end
	if #used == 0 then return end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= lives then return false end
			local parts, frames = table.create(#used), table.create(#used)
			for i, u in used do
				local frame, size, clear = u.piece.place(t)
				parts[i], frames[i] = u.part, if clear >= 1 then AWAY else frame
				if (u.part.Size - size).Magnitude > 0.02 then u.part.Size = size end
				if math.abs(u.clear - clear) > 0.02 then
					u.clear = clear
					u.part.Transparency = clear
					for _, d in u.part:GetChildren() do (d :: Decal).Transparency = clear end
				end
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			return true
		end,
		done = function()
			for _, u in used do
				slips:give(u.part)
				slipsOut -= 1
			end
		end,
	})
end

-- The body itself goes dark, and comes back.
local function darken(row: any, body: Model, colour: Color3, most: number, up: number, holds: number, down: number)
	local light = table.remove(lights)
	if not light then
		light = Instance.new("Highlight")
		light.Name = "StrikeCorruption"
		light.DepthMode = Enum.HighlightDepthMode.Occluded
		light.OutlineTransparency = 1
	end
	light.FillColor, light.FillTransparency = colour, 1
	light.Adornee = body
	light.Parent = kit.host.folder()
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			light.FillTransparency = 1 - most * breath(t, up, holds, down)
			return t < up + holds + down and body.Parent ~= nil
		end,
		done = function()
			light.Adornee = nil
			light.FillTransparency = 1
			table.insert(lights, light)
		end,
	})
end

---------------------------------------------------------------------------
-- To be known: every limb opens along its edges like a box that is unfolded. There is nothing in it
---------------------------------------------------------------------------
local SIDES = { { Vector3.zAxis, Vector3.xAxis }, { -Vector3.zAxis, -Vector3.xAxis }, { Vector3.xAxis, -Vector3.zAxis }, { -Vector3.xAxis, Vector3.zAxis } } -- a side, and the edge it hangs on

local function known(row: any, m: Mark)
	local K = row.Known
	local pieces: { Piece } = {}
	for i, limb in limbsOf(row, m.target, K.Limbs[kit.host.level()]) do
		for _, side in SIDES do
			local out, edge = side[1], side[2]
			table.insert(pieces, {
				colour = limb.Color:Lerp(row.Twin.Pale, K.Pale), back = kit.image("WishSheet"),
				place = function(t: number): (CFrame, Vector3, number)
					local half = limb.Size / 2
					local wide = math.abs(edge:Dot(half)) * 2
					local open = breath(t - 0.006 * i, K.Opens, K.Holds, K.Closes)
					local far = if out.Z < 0 then K.Front else K.Turn
					local hinge = limb.CFrame * CFrame.new(out * (math.abs(out:Dot(half)) + 0.03) + edge * (wide / 2))
					-- a frame whose front looks out, turned about the edge
					local turn = CFrame.fromMatrix(Vector3.zero, edge, UP, edge:Cross(UP)) -- its x runs to the hinge
					local sign = if (-edge:Cross(UP)):Dot(out) > 0 then 1 else -1
					return hinge * turn * CFrame.Angles(0, sign * math.rad(far) * open, 0) * CFrame.new(-wide / 2, 0, 0), Vector3.new(wide * 0.98, half.Y * 2 * 0.96, K.Thick), if open <= 0.01 then 1 else 0
				end,
			})
		end
	end
	lay(row, pieces, K.Opens + K.Holds + K.Closes + 0.1)
	darken(row, m.target, row.Hollow, K.Dark, K.Opens, K.Holds, K.Closes)
end

---------------------------------------------------------------------------
-- To be seen: four whole fronts of them step out, one to every side; the faces stay
---------------------------------------------------------------------------
local function seen(row: any, m: Mark)
	local S = row.Seen
	local head = m.target:FindFirstChild("Head")
	local face: string? = nil
	if head then
		for _, d in head:GetChildren() do
			if d:IsA("Decal") and d.Face == Enum.NormalId.Front and d.Texture ~= "" then face = d.Texture end
		end
	end
	-- whole people, as they are at this moment and as they move on; their own body is the fourth, and stays where it is
	local out = m.copies
	m.copies = {}
	local t0 = os.clock()
	for k, twin in out do
		twin.record = { table.create(#twin.parts) }
		for i = 1, row.Twin.Ruled[kit.host.level()] do
			if twin.parts[i] then table.insert(twin.lines, ruled(twin.parts[i], row, "WishLine")) end
		end
	end
	if #out > 0 then
		kit.host.run({
			step = function(now: number): boolean
				local t = now - t0
				if t >= S.Out + S.Holds + S.Back or m.root.Parent == nil then return false end
				local far = S.Far * breath(t, S.Out, S.Holds, S.Back)
				local home = m.root.CFrame
				for k, twin in out do
					local move = home * CFrame.Angles(0, math.pi / 2 * k, 0) * CFrame.new(0, 0, -far) * home:Inverse()
					local frames = twin.record[1]
					for i, part in twin.source do frames[i] = move * part.CFrame end
					twin.at = (move * home).Position
					pose(row, twin, 1, smooth((far - 0.25) / 0.5), 0, 0.05 * math.sin(now * row.Lines.Pitch))
				end
				return true
			end,
			done = function()
				for _, twin in out do keep(m.target, twin) end
			end,
		})
	end
	if not (head and head:IsA("BasePart")) then return end
	-- a face on every side of the head, a little while longer
	local faces: { Piece } = {}
	for k = 1, 3 do
		local turn = CFrame.Angles(0, math.pi / 2 * k, 0)
		table.insert(faces, {
			colour = head.Color, face = face,
			place = function(t: number): (CFrame, Vector3, number)
				local size = head.Size
				local deep = if k == 2 then size.Z / 2 else size.X / 2
				return head.CFrame * turn * CFrame.new(0, 0, -deep - S.Lies), Vector3.new(size.X * 0.96, size.Y * 0.94, 0.06), if t < S.Out + S.Holds then 1 else smooth((t - S.Faces + 0.25) / 0.25)
			end,
		})
	end
	lay(row, faces, S.Faces)
end

---------------------------------------------------------------------------
-- To rest: they lie down behind themselves, flat as a shadow, and what still stands there is dark
---------------------------------------------------------------------------
local function rest(row: any, m: Mark, foot: Vector3, normal: Vector3)
	local R = row.Rest
	local right = unit(m.away:Cross(UP), Vector3.xAxis)
	local pieces: { Piece } = {}
	for _, limb in limbsOf(row, m.target, R.Limbs[kit.host.level()]) do
		local from = m.root.CFrame:PointToObjectSpace(limb.Position)
		local long = (from.Y + 3) * R.Long
		-- it lies on its back: what was up points away from the one who struck
		local x = unit(right - normal * right:Dot(normal), right)
		local y = normal:Cross(x)
		if y:Dot(m.away) < 0 then x, y = -x, -y end
		table.insert(pieces, {
			colour = limb.Color:Lerp(row.Twin.Pale, R.Pale), face = kit.image("WishSheet"), back = kit.image("WishSheet"),
			place = function(t: number): (CFrame, Vector3, number)
				local down = breath(t, R.Falls, R.Lies, R.Rises)
				local at = foot + x * from.X + y * ((long + 0.4) * down + 0.1) + normal * (0.1 + 0.01 * math.abs(from.X))
				return CFrame.fromMatrix(at, x, y), Vector3.new(limb.Size.X, math.max(0.1, limb.Size.Y * R.Long * down), 0.08), 1 - math.min(1, down * 2)
			end,
		})
	end
	lay(row, pieces, R.Falls + R.Lies + R.Rises)
	darken(row, m.target, row.Hollow, R.Dark, R.Falls, R.Stands, R.Back)
end

---------------------------------------------------------------------------
-- To be held: on the struck one's own screen the place itself bends up round them, like the inside of a ball. Everyone else sees lines that close in on the ground
---------------------------------------------------------------------------
type Tile = { part: BasePart, flat: CFrame, way: Vector3, far: number, own: boolean, size: number, line: any?, walls: { { link: any, a: Vector3, b: Vector3 } } }
type Place = { foot: Vector3, tiles: { Tile }, due: { { way: Vector3, far: number, wide: number, layer: number } }, parts: { BasePart } }
local tilePool: any = nil

local function newTile(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeTile"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

-- How far along the ball something lies that stands so far away: what is near stays, what is far is drawn in, and the sky stays open.
local function drawnIn(H: any, far: number): number
	local most = H.Radius * H.Reach
	return most * (1 - math.exp(-far / most))
end

-- What stands and lies round them is looked up a little at a time while the lines gather, so that the last blow costs nothing.
local function survey(row: any, m: Mark, foot: Vector3): Place
	local H = row.Held
	local q = kit.host.level()
	local place: Place = { foot = foot, tiles = {}, due = {}, parts = {} }
	local far, ring = H.From, 0
	while far < H.Radius * H.Edge do
		ring += 1
		local round = math.max(5, math.ceil(2 * math.pi * H.Radius * math.sin(math.min((far + H.Tile[q] / 2) / H.Radius, math.pi / 2)) / H.Tile[q]))
		for i = 1, round do
			local a = 2 * math.pi * (i + 0.5 * (ring % 2)) / round
			table.insert(place.due, { torn = (i * 3 + ring) % H.Torn == 0, way = Vector3.new(math.cos(a), 0, math.sin(a)), far = far, wide = 2 * H.Radius * math.sin(math.min((far + H.Tile[q] / 2) / H.Radius, math.pi / 2)) * math.tan(math.pi / round), layer = (i % 2) * 0.03 + (ring % 2) * 0.06 })
		end
		far += H.Tile[q]
	end
	local filter = OverlapParams.new()
	filter.FilterType = Enum.RaycastFilterType.Exclude
	filter.FilterDescendantsInstances = { m.target, m.attacker or m.target, kit.host.folder() }
	filter.MaxParts = H.Search
	-- the houses, trees and stones that are biggest to the eye
	local looks: { [BasePart]: number } = {}
	local camera = workspace.CurrentCamera
	local look = unit((if camera then camera.CFrame.LookVector else m.away) * FLAT, m.away)
	for _, part in workspace:GetPartBoundsInRadius(foot, H.Sees, filter) do
		local size = part.Size.Magnitude
		local off = ((part.Position - foot) * FLAT).Magnitude
		if part.Anchored and part.Transparency < 0.3 and size > H.Sizes[1] and size < H.Sizes[2] and part.Position.Y + part.Size.Y / 2 > foot.Y + 0.6 and off > H.From - 1 and part.Position.Y - part.Size.Y / 2 < foot.Y + H.Foot then
			looks[part] = size / off * (1 + 0.9 * look:Dot(unit((part.Position - foot) * FLAT, look))) -- what they are looking at first
			table.insert(place.parts, part)
		end
	end
	table.sort(place.parts, function(a: BasePart, b: BasePart): boolean return looks[a] < looks[b] end)
	while #place.parts > H.Copies[q] do table.remove(place.parts, 1) end
	return place
end

-- The lines run over a wall where the wall is: between the points that a level row of looks from the struck one meets on it.
local function wall(row: any, m: Mark, place: Place, tile: Tile, from: BasePart)
	local H = row.Held
	local wide = math.max(from.Size.X, from.Size.Z) / 2
	local centre = from.Position
	local across = tile.way:Cross(UP)
	for level = 1, H.Walls[kit.host.level()] do
		local eye = place.foot + UP * (level * H.Apart - 0.6)
		local first: Vector3?, last: Vector3?, face: Vector3? = nil, nil, nil
		local function close()
			if first and last and face and (last - first).Magnitude > 1.5 then
				table.insert(tile.walls, { link = kit.takeLink("", H.Ink, 0, 0.1, 1), a = tile.flat:PointToObjectSpace(first + face * 0.15), b = tile.flat:PointToObjectSpace(last + face * 0.15) })
			end
			first, last, face = nil, nil, nil
		end
		for k = -H.Looks, H.Looks do
			local aim = (centre + across * (wide * k / H.Looks) - eye) * FLAT
			local hit = kit.host.ray(eye, aim * 1.3, { kit.host.folder(), m.target, m.attacker or m.target })
			local there = hit and hit.Instance == from and math.abs(hit.Normal.Y) < 0.3
			if not there or (face and face:Dot(hit.Normal) < 0.97) then close() end
			if there then
				first, last, face = first or hit.Position, hit.Position, hit.Normal
			end
		end
		close()
	end
end

local function gather(row: any, m: Mark, place: Place)
	local H = row.Held
	if not tilePool then tilePool = kit.pool(newTile, H.Pool) end
	local folder = kit.host.folder()
	local left = H.Each
	while left > 0 and #place.due > 0 do
		left -= 1
		local spot = table.remove(place.due) :: any
		local at = place.foot + spot.way * spot.far
		local hit = kit.host.ray(at + UP * 14, -UP * 30, { folder, m.target, m.attacker or m.target })
		if not hit then continue end
		local part = tilePool:take() :: Part
		part.Color = if hit.Instance:IsA("Terrain") then workspace.Terrain:GetMaterialColor(hit.Material) else hit.Instance.Color
		part.Material = hit.Material
		local long = H.Tile[kit.host.level()]
		part.Size = Vector3.new(spot.wide * 1.04, 0.3, long * 1.06)
		-- the lines on the ground: across the tile, so that they close into rings round them, and tear where the ground does
		local line = if spot.torn then nil else kit.takeLink(kit.image("WishLine"), WHITE, 0, 0.05, 1)
		if line then
			line.beam.FaceCamera = false
			line.beam.Width0, line.beam.Width1 = spot.wide * 0.94, spot.wide * 0.94
			line.beam.Transparency = NumberSequence.new(0)
			line.beam.TextureLength = math.max(1, math.floor(long / H.Gap + 0.5))
		end
		table.insert(place.tiles, { part = part, flat = CFrame.fromMatrix(at + UP * (spot.layer - 0.15), spot.way:Cross(UP), UP), way = spot.way, far = spot.far, own = true, size = 1, line = line, walls = {} })
	end
	if left > 0 and #place.parts > 0 and #place.due == 0 then
		local from = table.remove(place.parts) :: BasePart -- one copy in a frame, the biggest first
		if from.Parent == nil then return end
		local part = from:Clone() :: BasePart?
		if not part then return end
		for _, d in part:GetChildren() do
			if not (d:IsA("DataModelMesh") or d:IsA("SurfaceAppearance") or d:IsA("Decal")) then d:Destroy() end
		end
		part.Name = "StrikeTileCopy"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		local to = (from.Position - place.foot) * FLAT
		local size = math.clamp(drawnIn(H, to.Magnitude) / math.max(to.Magnitude, 1), 0.4, 1)
		part.Size = from.Size * size
		local tile: Tile = { part = part, flat = from.CFrame, way = unit(to, Vector3.xAxis), far = to.Magnitude, own = false, size = size, line = nil, walls = {} }
		table.insert(place.tiles, tile)
		if from.Size.Y > H.Tall then wall(row, m, place, tile, from) end
	end
end

local function leave(place: Place)
	for _, tile in place.tiles do
		if tile.line then kit.giveAll({ tile.line }) end
		for _, w in tile.walls do kit.giveAll({ w.link }) end
		if tile.own then tilePool:give(tile.part) else tile.part:Destroy() end
	end
	table.clear(place.tiles)
end

local function held(row: any, m: Mark, place: Place)
	local H = row.Held
	m.place = nil
	local t0 = os.clock()
	local folder = kit.host.folder()
	for _, tile in place.tiles do tile.part.Parent = folder end
	local long = H.Tile[kit.host.level()] * 0.5
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= H.Bends + H.Holds + H.Opens then return false end
			local camera = workspace.CurrentCamera
			if not camera then return true end
			local bend = breath(t, H.Bends, H.Holds, H.Opens)
			local R = H.Radius / math.max(bend, 0.02)
			local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
			local tug = CFrame.new(0, 0, 0.1 * math.exp(-t / 0.15) * math.sin(t * row.Lines.Pitch)) -- the lines on the ground are plucked too
			local parts, frames = table.create(#place.tiles), table.create(#place.tiles)
			for i, tile in place.tiles do
				local far = if tile.own then tile.far else lerp(tile.far, drawnIn(H, tile.far), bend)
				local a = far / R
				local at = place.foot + tile.way * (R * math.sin(a)) + UP * (R * (1 - math.cos(a)))
				-- the frame of the ground there, flat and bent
				local x = tile.way:Cross(UP)
				local flat = CFrame.fromMatrix(place.foot + tile.way * tile.far, x, UP)
				local bent = CFrame.fromMatrix(at, x, UP * math.cos(a) - tile.way * math.sin(a))
				local own = flat:Inverse() * tile.flat
				if tile.size < 1 then own = own.Rotation + own.Position * tile.size end
				local frame = bent * own
				parts[i] = tile.part
				-- nothing of it ever stands between them and their own eye
				local there = bend >= 0.04 and (at - eye):Dot(look) > 3
				frames[i] = if there then frame else AWAY
				if tile.line then
					local link = tile.line
					link.beam.Enabled = there
					if there then
						local on = frame * CFrame.new(0, 0.2, 0) * tug
						link.a0.WorldCFrame = CFrame.fromMatrix(on * Vector3.new(0, 0, -long), on.ZVector, on.XVector)
						link.a1.WorldCFrame = CFrame.fromMatrix(on * Vector3.new(0, 0, long), on.ZVector, on.XVector)
					end
				end
				for _, w in tile.walls do
					w.link.beam.Enabled = there
					if there then
						local a0, a1 = frame * (w.a * tile.size), frame * (w.b * tile.size)
						local way = unit(a1 - a0, x)
						w.link.a0.WorldCFrame, w.link.a1.WorldCFrame = CFrame.fromMatrix(a0, way, StrikeHeavy.aside(way)), CFrame.fromMatrix(a1, way, StrikeHeavy.aside(way))
						w.link.beam.Transparency = NumberSequence.new(0)
						w.link.beam.Width0, w.link.beam.Width1 = H.Thick, H.Thick
					end
				end
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return true
		end,
		done = function() leave(place) end,
	})
end

---------------------------------------------------------------------------
-- The mark, from the first line to the last
---------------------------------------------------------------------------
-- The wish a fighter's strikes grant: their own attribute, else the place's, else the first.
function StrikeCorruption.wishOf(row: any, attacker: Model?): string
	local own = attacker and attacker:GetAttribute(row.Attribute) or workspace:GetAttribute(row.Attribute)
	return if type(own) == "string" and table.find(row.Wishes, own) then own else row.Wishes[1]
end

-- How much of a standing swing is left before the two who fight, their hands and the weapon that is raised again, so that the next blow can be read.
local function veil(row: any, attacker: Model?, m: Mark): (p: Vector3) -> number
	local V = row.Stand
	local reads = StrikeHeavy.reads(V, attacker)
	return function(p: Vector3): number
		if m.ends then return 1 end
		local clear = smooth((os.clock() - m.last - V.Calm) / 0.1)
		if clear <= 0 then return 1 end
		return lerp(1, before(V, m.root.Position + UP * 0.6, p, V.Sight) * reads(p), clear)
	end
end

-- How a copy throws its whole body into the blow: turned back against the cut (back 0..1, below 0 = past it), then a step towards the struck one (step 0..1).
local function wound(row: any, foe: Vector3, cut: any, twin: Twin, back: number, step: number): CFrame
	local B = row.Back
	local tips = cut.tips
	local first, last = tips[1], tips[#tips]
	local turn = 0
	if first and last then
		local level = ((first - twin.at) * FLAT):Cross((last - twin.at) * FLAT).Y
		turn = -math.sign(level) * math.rad(B.Turns) * back
	end
	local way = unit((foe - twin.at) * FLAT, Vector3.xAxis)
	return CFrame.new(twin.at + way * (B.Steps * step - 0.5 * math.max(0, back))) * CFrame.Angles(0, turn, 0) * CFrame.new(-twin.at)
end

-- Where the one who strikes still stands there, their copies step out to both sides of the struck one, and their swings with them: so they never cover each other, and every blow reaches.
local function sides(row: any, m: Mark)
	local from = if m.attacker then kit.rootOf(m.attacker) else nil
	local n = 0
	for _, stand in m.stands do
		if not stand.twin then
			if row.Twin.Count[kit.host.level()] > 0 then stand.cut.held = false end -- more swings than copies: these are let go
		elseif from and ((from.Position - stand.twin.at) * FLAT).Magnitude < row.Back.Clear then
			n += 1
			stand.aside = row.Back.Aside[n]
		end
	end
end

local function steppedAside(m: Mark, stand: Stand, k: number, room: number): CFrame
	local shift = (m.root.Position - stand.foe) * FLAT
	local back = if stand.twin then (stand.twin.at - stand.foe) * FLAT else Vector3.zero
	return CFrame.new(stand.foe + shift * k) * CFrame.Angles(0, math.rad(stand.aside or 0) * k, 0) * CFrame.new(unit(back, Vector3.zero) * (math.max(0, room - back.Magnitude) * k) - stand.foe)
end

local function attend(row: any, m: Mark)
	local L, T = row.Lines, row.Twin
	local shade = if m.share > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if shade then shades[m] = shade end
	local struck = false
	local quiet = 0
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local e = if m.ends then now - m.ends else -1
			local going = if m.ends then smooth((e - L.Stays) / L.Leaves) else smooth((now - m.last - row.Lasts) / L.Fades)
			if going >= 1 or m.target.Parent == nil or m.root.Parent == nil then return false end
			local since = now - m.plucked
			-- a plucked string: it is two lines at once, then one
			local force = math.exp(-since / L.Rings)
			local swing = if m.ends then L.Swings * force * math.sin(since * L.Pitch) else 0
			local picture = kit.image(if since < (if m.ends then L.Blurs[2] else L.Blurs[1]) then "WishPluck" else "WishLine")
			local all = m.ruled
			local from = L.First - math.floor(m.hits / 2)
			-- while they stand open there is nothing to rule
			local K = row.Known
			local hidden = if m.wish == "known" then math.max(going, breath(e, K.Opens * 0.5, K.Opens * 0.5 + K.Holds, K.Closes)) else going
			for _, line in m.lines do
				if line.link.beam.Texture ~= picture then line.link.beam.Texture = picture end
				rule(row, line, m.root.Position, if all then nil else from, if all then nil else from + m.hits, swing, hidden)
			end
			-- the swings that stand there, and the one who made them
			local own = mine(m.target)
			local from_ = if m.attacker then kit.rootOf(m.attacker) else nil
			local B = row.Back
			for _, stand in m.stands do
				local twin, cut = stand.twin, stand.cut
				local move: CFrame? = nil
				local dark, frame, gone = 0, if twin then twin.struck else 1, 0
				if m.ends and m.wish == "back" then
					local w = B.Waits + e -- since the last blow
					dark = smooth(w / 0.3) * (1 - smooth(e / 0.05))
					local drawn = smooth(w / B.Draws)
					local out = if stand.aside then steppedAside(m, stand, smooth(w / B.Parts), B.Room) else nil
					local foe = if out then stand.foe else m.root.Position
					cut.move = out
					if e < 0 then
						-- they draw back, and their swing is reeled in onto the blade
						cut.sweep = lerp(1, B.Left, drawn)
						if twin then
							frame = lerp(twin.struck, 1, drawn)
							move = wound(row, foe, cut, twin, drawn, 0)
						end
					else
						-- and all of them strike, the whole blow from its beginning
						local k = math.min(1, e / B.Strikes) ^ 1.25
						cut.sweep, cut.trails, cut.wide = lerp(B.Left, 1, k), 0.8, lerp(1, B.Wider, k)
						if twin then
							frame = lerp(1, #twin.record, k)
							move = wound(row, foe, cut, twin, 1 - k * 1.5, k)
						end
						if e >= B.Strikes then cut.held = false end
						gone = smooth((e - B.Strikes - 0.08) / B.Goes)
					end
					if out then move = if move then out * move else out end
					cut.dim, cut.dims = T.Dark, dark
				end
				if not twin then continue end
				local apart = if from_ then ((from_.Position - (if move then move * twin.at else twin.at)) * FLAT).Magnitude else 99
				local shown = smooth((apart - T.Near[1]) / (T.Near[2] - T.Near[1])) * (if own then T.Own else 1)
				-- before the two who fight a copy gives way, until it has stepped aside
				local parted = if not m.ends then 0 elseif stand.aside then smooth((B.Waits + e) / B.Parts) else 1
				if parted < 1 then
					local clear = before(row.Stand, m.root.Position, twin.at, T.Sight)
					if from_ and clear > 0 then clear *= math.min(before(row.Stand, from_.Position + UP, twin.at + UP, T.Before), before(row.Stand, from_.Position + UP, twin.at - UP, T.Before)) end
					shown *= lerp(lerp(row.Stand.Least, 1, clear), 1, parted)
				end
				pose(row, twin, frame, shown * (1 - gone), dark, 0.05 * dark * math.sin(now * L.Pitch), move)
			end
			if e >= 0 and not struck then
				struck = true
				if m.wish == "back" then
					m.plucked = now
					help.touch("Press", m.root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
				end
			end
			if shade then
				quiet += ((if m.ends and going < 0.3 then m.share else 0) - quiet) * math.min(1, dt * 12)
				shade.dark = quiet
				grade()
			end
			if m.place and not m.ends then gather(row, m, m.place) end
			return true
		end,
		done = function()
			for _, line in m.lines do kit.giveAll({ line.link }) end
			for _, stand in m.stands do
				stand.cut.held = false -- without the one who made them they fall to nothing
				if stand.twin and m.attacker then keep(m.attacker, stand.twin) end
			end
			for _, twin in m.copies do keep(m.target, twin) end
			if m.place then leave(m.place) end
			if shade then
				shades[m] = nil
				grade()
			end
			m.over = true
			if marks[m.target] == m then marks[m.target] = nil end
			kit.release(row)
		end,
	})
end

-- A critical: every swing that was never finished closes in on them at once, and the lines on them shiver as it does. Pale and matt, no light.
local function closeIn(row: any, m: Mark, info: HitInfo)
	local K = row.Close
	local n = K.Count[kit.host.level()]
	local cuts = {}
	for i = 1, n do
		local way = CFrame.Angles(0, math.rad(K.Fan * ((i - 0.5) / n - 0.5) + between({ -8, 8 })), 0) * m.away
		local stands = m.root.Position + way * K.Stands + UP * lerp(K.High[1], K.High[2], (i * 0.618) % 1)
		local level = CFrame.fromAxisAngle(way, math.rad(between({ -K.Tilt, K.Tilt })))
		local turns = if i % 2 == 0 then 1 else -1
		local cut: any = { row = row, body = info.attacker or m.target, done = true, held = true, sweep = 0, wide = K.Wide }
		StrikeHeavy.band(cut)
		if not cut.tips then break end
		for k = 0, K.Steps do
			local out = level * (CFrame.Angles(0, math.rad(K.Arc * turns * (2 * k / K.Steps - 1)), 0) * -way)
			local tip = stands + out * (K.Reach + K.Blade / 2)
			cut.tips[k + 1], cut.insides[k + 1] = tip, stands + out * (K.Reach - K.Blade / 2)
			cut.along[k + 1] = if k > 0 then cut.along[k] + (tip - cut.tips[k]).Magnitude else 0
		end
		table.insert(cuts, cut)
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local through = math.clamp((t - K.Waits) / K.Takes, 0, 1)
			for _, cut in cuts do cut.sweep = math.max(0.02, lerp(K.Hangs * smooth(t / K.Waits), 1, through ^ 1.25)) end
			if through < 1 then return m.root.Parent ~= nil end
			m.plucked = now
			help.touch("Press", m.root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
			return false
		end,
		done = function()
			for _, cut in cuts do cut.held = false end
		end,
	})
end

local function release(row: any, m: Mark, info: HitInfo, foot: Vector3, normal: Vector3, wish: string?)
	local now = os.clock()
	m.wish = wish
	m.ends = now + (if wish == "back" then row.Back.Waits else 0)
	m.plucked = now
	if wish == "back" then sides(row, m) end
	m.ruled = wish ~= nil or info.critical == true
	-- every limb is ruled now
	for _, limb in limbsOf(row, m.target, row.Lines.Limbs[kit.host.level()]) do
		local has = false
		for _, line in m.lines do has = has or line.limb == limb end
		if not has then table.insert(m.lines, ruled(limb, row, "WishLine")) end
	end
	local G = row.Ground
	local closes = wish == "held"
	StrikeHeavy.onGround("WishGround", WHITE, 0, 1, 0.03, foot, normal, function(t: number): number?
		return if t >= G.Lasts then nil elseif closes then lerp(G.Size, G.Size * 0.35, smooth(t / G.Closes)) else G.Size * lerp(0.9, 1, smooth(t / 0.1))
	end, function(t: number): number return math.max(1 - smooth(t / 0.05), smooth((t - G.Lasts + G.Fades) / G.Fades)) end)
	if info.critical then closeIn(row, m, info) end
	if wish and wish ~= "back" then help.touch("Press", m.root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) end
	if wish == "known" then known(row, m)
	elseif wish == "seen" then seen(row, m)
	elseif wish == "rest" then rest(row, m, foot, normal)
	elseif wish == "held" and m.place then held(row, m, m.place) end
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeCorruption.element = {
	start = function(s: any)
		StrikeHeavy.band(s)
		if s.tips and s.row.Twin.Count[kit.host.level()] > 0 and StrikeCorruption.wishOf(s.row, s.body) == "back" then film(s.row, s) end
	end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(s: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local m = marks[info.target]
		if m and m.ends then
			if now < m.ends + row.Lines.Stays then return end -- a wish is being granted already
			marks[info.target] = nil
			m = nil :: any
		end
		local wish = StrikeCorruption.wishOf(row, info.attacker)
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, attacker = info.attacker, away = away, hits = 0, last = now, lines = {}, stands = {}, wish = nil, ends = nil, plucked = now, copies = {}, share = share(row, root.Position, info), over = false, place = nil, ruled = false }
			for _, limb in limbsOf(row, info.target, row.Lines.Chest[q]) do table.insert(made.lines, ruled(limb, row, "WishLine")) end
			m = made
			marks[info.target] = made
			attend(row, made)
			if wish == "held" and mine(info.target) and row.Held.Copies[q] > 0 then made.place = survey(row, made, foot) end
		end
		m.hits += 1
		m.last, m.plucked, m.away = now, now, away
		local big = help.isBig(row, info)
		local last = big and m.hits >= row.Releases
		if wish == "back" and not last and s and s.tips and info.attacker and info.attacker == m.attacker and #m.stands < row.Stand.Most then
			-- the swing stays where it was made, and so does a copy of the one who made it
			s.held, s.veil, s.stands = true, veil(row, info.attacker, m), true
			local twin = s.twin
			if twin and from then
				if #m.stands >= row.Twin.Count[q] then
					s.stands, twin = false, nil
				else
					twin.at, twin.struck = from.Position, math.max(1, #twin.record)
					for i = 1, row.Twin.Ruled[q] do
						if twin.parts[i] then table.insert(twin.lines, ruled(twin.parts[i], row, "WishLine")) end
					end
				end
			end
			table.insert(m.stands, { cut = s, twin = twin, foe = root.Position, aside = nil })
		end
		-- the people who will step out are made ready one at a time, before the last blow
		if wish == "seen" and #m.copies < row.Seen.Copies[q] then
			local twin = copyOf(row, info.target, true)
			if twin then table.insert(m.copies, twin) end
			if last or m.hits == 2 then
				while #m.copies < row.Seen.Copies[q] do
					local more = copyOf(row, info.target, true)
					if not more then break end
					table.insert(m.copies, more)
				end
			end
		end
		if last or info.critical then release(row, m, info, foot, normal, if last then wish else nil) end
	end,
}

function StrikeCorruption.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeCorruption.stats(): { marks: number, slips: number }
	local n = 0
	for _ in marks do n += 1 end
	return { marks = n, slips = slipsOut }
end

function StrikeCorruption.stop()
	table.clear(marks)
	for _, kept in spare do
		for _, twin in kept do twin.model:Destroy() end
	end
	table.clear(spare)
	for _, light in lights do light:Destroy() end
	table.clear(lights)
	if slips then slips:destroy() end
	if tilePool then tilePool:destroy() end
	slips, tilePool, slipsOut = nil, nil, 0
end

return StrikeCorruption
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeAsh', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the ash strike as a heavy one (client): it takes the colour out of you. Every hit draws strands of the victim's own colours out of their back; they go grey on the way and fall as flakes. The body, the grass round it and the picture of the two who fight lose colour hit by hit, the head hangs lower. The last one takes what is left.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.ashHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is slowed by it and no part of a body is recoloured (a Highlight lies over it); when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }
type Mark = { target: Model, foot: Vector3, normal: Vector3, away: Vector3, hits: number, last: number, size: number, want: number, grey: number, sad: number, share: number, colours: { Color3 }, over: boolean, drained: boolean, calm: () -> number, seen: (p: Vector3) -> number, sink: (p: Vector3) -> Vector3 }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, around, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.between
local onGround = StrikeHeavy.onGround
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

-- Only the one who is struck sees the world lose its colour, never the one who strikes (owner, Dec 30).
local function ownBody(body: Model): boolean
	local me = game:GetService("Players").LocalPlayer
	return me ~= nil and me.Character == body
end

local StrikeAsh = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local lights: { Highlight } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

---------------------------------------------------------------------------
-- A strand: colour that leaves a limb. It stays tied to it while it runs out, dies from its far end back, then breaks up into flakes.
---------------------------------------------------------------------------
-- The colours somebody is wearing: every part of them that has one, made as strong as colour in the air has to be. The row's own are always among them, or a body in warm colours would seem to burn.
local function coloursOf(row: any, body: Model): { Color3 }
	local T = row.Strand
	local found: { Color3 } = {}
	for _, part in body:GetDescendants() do
		if #found >= T.Most then break end
		if not part:IsA("BasePart") or part.Transparency == 1 then continue end
		local h, s, v = part.Color:ToHSV()
		if s < T.Least or v < 0.1 then continue end
		local red = h < 0.045 or h > 0.92 -- rose, never red: it must not look like blood
		local own = Color3.fromHSV(h, math.min(if red then T.Rose else 1, s * T.Rich[1]), math.clamp(v * T.Rich[2], if red then 0.9 else T.Rich[3], 1))
		local new = true
		for _, c in found do
			if math.abs(c.R - own.R) + math.abs(c.G - own.G) + math.abs(c.B - own.B) < 0.12 then new = false end
		end
		if new then table.insert(found, own) end
	end
	for i, c in row.Colours do table.insert(found, math.min(#found + 1, 2 * i), c) end
	return found
end

local function strand(row: any, limb: BasePart, colour: Color3, way: Vector3, long: number, wide: number, late: number, holds: number, m: Mark)
	local T = row.Strand
	local seen = m.seen
	local own = dull(colour, row.Night)
	local dead = dull(row.Dead, row.Night)
	local q = kit.host.level()
	local links = {}
	for i = 1, T.Parts[q] do links[i] = kit.takeLink(kit.image("AshInk"), own, 0, 0.5, T.Segments[q]) end
	local side = unit(way:Cross(UP), Vector3.xAxis) * (if math.random() < 0.5 then -1 else 1)
	local swing, seed = between(T.Swing), math.random() * 6
	local t0 = os.clock() + late
	local lives = T.Grows + holds + T.Dies
	local anchor = limb.Position
	local shed = 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t < 0 then return true end
			if t >= lives then return false end
			if limb:IsDescendantOf(workspace) and t < T.Grows + holds then anchor = limb.Position end
			local grown = 1 - (1 - math.min(1, t / T.Grows)) ^ 2.5
			local gone = math.clamp((t - T.Grows - holds) / T.Dies, 0, 1)
			local head, foot = grown * long * (1 + 0.15 * gone), long * 0.9 * gone ^ 1.6
			local function at(d: number): Vector3
				local u = d / long
				return m.sink(anchor + way * d + UP * (T.Rise * u * u - 1.4 * gone * gone * u) + side * (swing * math.sin(u * 4.2 + seed + t * 1.3) * u) + UP * (0.35 * math.sin(u * 5 + seed * 2 - t * 1.7) * u))
			end
			-- grey comes back along it towards the body
			local front = 1.35 - 1.75 * smooth((t / (T.Grows + holds) - 0.45) / 0.75)
			local n = #links
			for i, link in links do
				local d0, d1 = lerp(foot, head, i / n), lerp(foot, head, (i - 1) / n) -- the picture's foot is at the body: a beam runs from its far end in
				local p0, p1 = at(d0), at(d1)
				local e = 0.05
				local k = (d0 - d1) / 3
				local x0, x1 = (at(d0 - e) - at(d0 + e)) / (2 * e) * k, (at(d1 - e) - at(d1 + e)) / (2 * e) * k
				local u0, u1 = unit(x0, -way), unit(x1, -way)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p0, u0, StrikeHeavy.aside(u0)), CFrame.fromMatrix(p1, u1, StrikeHeavy.aside(u1))
				link.beam.CurveSize0, link.beam.CurveSize1 = x0.Magnitude, x1.Magnitude
				link.beam.FaceCamera = true
				local function w(d: number): number return wide * (0.35 + 0.65 * math.sin(math.pi * math.clamp(0.1 + 0.75 * d / long, 0, 1))) * (1 - 0.3 * gone) end
				link.beam.Width0, link.beam.Width1 = w(d0), w(d1)
				link.beam.TextureLength = 1 / n
				link.beam:SetTextureOffset((n - i) / n)
				local function tint(d: number): Color3 return own:Lerp(dead, smooth((d / long - front) / 0.45 + 0.5)) end
				link.beam.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, tint(d0)), ColorSequenceKeypoint.new(0.5, tint((d0 + d1) / 2)), ColorSequenceKeypoint.new(1, tint(d1)) })
				link.beam.Transparency = NumberSequence.new(1 - (1 - gone ^ 1.5) * seen(p0), 1 - (1 - gone ^ 1.5) * seen(p1))
				link.beam.Enabled = true
			end
			if t > T.Grows * 0.6 and now > shed then
				shed = now + T.Sheds[q]
				local from = at(lerp(foot, head, 1 - 0.6 * math.random() * (0.4 + gone)))
				if seen(from) > 0.5 then kit.burst(row, { "Flake" }, from, way, Vector3.zero, 1, 1) end
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

local function drain(row: any, body: Model, colours: { Color3 }, away: Vector3, count: number, long: { number }, wide: number, holds: number, up: number, m: Mark)
	local side = UP:Cross(away)
	local first = math.random(#row.Limbs)
	for i = 1, count do
		local limb = body:FindFirstChild(row.Limbs[(first + i) % #row.Limbs + 1])
		if not limb or not limb:IsA("BasePart") then continue end
		local f = if count > 1 then 2 * (i - 1) / (count - 1) - 1 else 0
		strand(row, limb, colours[(first + i) % #colours + 1], unit(away + side * (f * 0.75) + UP * (up + 0.3 * math.random()), away), between(long), wide * between({ 0.8, 1.2 }), 0.02 * (i - 1), holds, m)
	end
end

---------------------------------------------------------------------------
-- One who is being drained: their colour, their back, the grass and the picture, in one loop
---------------------------------------------------------------------------
local function wither(row: any, m: Mark)
	local G, A = row.Ground, row.Grey
	onGround("AshGround", dull(Color3.new(1, 1, 1), row.Night), 0, 1, 0.05, m.foot, m.normal, function(_: number): number?
		return if m.over then nil else math.max(0.05, m.size)
	end, function(_: number): number
		return lerp(G.Alpha, 1, smooth((os.clock() - m.last - G.Stays) / G.Sinks))
	end)
	local light = table.remove(lights)
	if not light then
		light = Instance.new("Highlight")
		light.Name = "StrikeAsh"
		light.OutlineTransparency = 1
		light.DepthMode = Enum.HighlightDepthMode.Occluded
	end
	light.FillColor = dull(A.Color, row.Night)
	light.FillTransparency = 1
	light.Adornee = m.target
	light.Parent = kit.host.folder()
	local shade = if m.share > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if shade then shades[m] = shade end
	local shown, slumped, flake, seep = 0, 0, 0, os.clock() + row.Seep.Every[1]
	-- the light round them goes with it
	local S = row.Shadow
	onGround("StrikeGlow", Color3.new(), 0, 1, 0.08, m.foot, m.normal, function(_: number): number?
		return if m.over then nil else S.Size
	end, function(_: number): number return 1 - S.Dark * shown / A.Weight[4] end)
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local t = now - m.last
			m.size += (m.want - m.size) * math.min(1, dt * G.Pace)
			local back = 1 - smooth((t - row.Lasts) / A.Leaves) -- it all comes back
			local calm = m.calm()
			shown += (m.grey * back * lerp(1, A.Rests, calm) - shown) * math.min(1, dt * lerp(A.Pace, A.Eases, calm)) -- a little of their colour fights its way back, so that the one behind them stands out
			light.FillTransparency = 1 - shown
			slumped += (m.sad * (1 - smooth((t - row.SadFor) / 0.4)) - slumped) * math.min(1, dt * row.SadPace)
			for key, angles in row.Sad do StrikeHeavy.pull(m.target, key, angles, slumped) end
			if shade then
				-- the picture follows late: first their colour is seen leaving, then it is missed
				local goal = if t < A.Late then shade.dark else m.share * shown / A.Weight[4]
				shade.dark += (goal - shade.dark) * math.min(1, dt * 7)
				grade()
			end
			-- between the hits it goes on leaving them, a wisp at a time, more of it the more hits there were
			local W = row.Seep
			if t < (if m.drained then W.For else row.Reads.Calm) and now > seep then
				local n = if m.drained then 4 else math.min(3, m.hits)
				seep = now + W.Every[n] * between({ 0.8, 1.2 }) / math.max(0.3, W.Share[kit.host.level()])
				drain(row, m.target, m.colours, m.away, 1, W.Long, W.Wide * between({ 0.7, 1.1 }), W.Holds, W.Up, m)
			end
			-- after the last blow it comes down like the first snow of a bad winter
			if m.drained and t < row.Fall.For and now > flake then
				flake = now + row.Fall.Every[kit.host.level()]
				kit.burst(row, { "Snow" }, m.foot + around(math.random() * 6.3) * (6 * math.sqrt(math.random())) + UP * between({ 4, 8 }), -UP, Vector3.zero, 1, 1)
			end
			return t < math.max(G.Stays + G.Sinks, row.Lasts + A.Leaves) and m.target.Parent ~= nil
		end,
		done = function()
			light.Adornee = nil
			light.FillTransparency = 1
			table.insert(lights, light)
			if shade then
				shades[m] = nil
				grade()
			end
			m.over = true
			-- the same body may already be a new mark
			if marks[m.target] == m then
				StrikeHeavy.letGo(m.target)
				marks[m.target] = nil
			end
			kit.release(row)
		end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeAsh.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and (m.over or m.drained or ((root.Position - m.foot) * FLAT).Magnitude > row.Rejoin) then
			-- two of them on one body would fight over its colour
			m.grey, m.sad, m.share = 0, 0, 0
			m = nil :: any
		end
		if not m then
			if not kit.claim(row) then return end
			local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
			local under, normal = help.groundUnder(root.Position, ignore)
			local made: Mark = { target = info.target, foot = under, normal = normal or UP, away = away, hits = 0, last = now, size = 0.3, want = 0.3, grey = 0, sad = 0, share = if ownBody(info.target) then share(row, root.Position, info) else 0, colours = coloursOf(row, info.target), over = false, drained = false, calm = function(): number return 0 end, seen = function(): number return 1 end, sink = function(p: Vector3): Vector3 return p end }
			local reads = StrikeHeavy.reads(row.Reads, info.attacker)
			local function resting(): number
				return if made.drained then 0 else smooth((os.clock() - made.last - row.Reads.Calm) / row.Rests.Takes)
			end
			made.calm = resting
			made.seen = function(p: Vector3): number -- between two hits nothing of it stands before the one who strikes
				local calm = resting()
				return if calm > 0 then lerp(1, reads(p) * row.Rests.Left, calm) else 1
			end
			made.sink = function(p: Vector3): Vector3 -- and what there is has come down to the ground round them
				local calm = resting()
				return if calm > 0 then p - UP * math.max(0, (p.Y - under.Y - row.Rests.High) * calm * 0.9) else p
			end
			m = made
			marks[info.target] = made
			wither(row, made)
		end
		m.hits += 1
		m.last, m.away = now, away
		local n = if big then 4 else math.min(3, m.hits)
		m.drained = big
		local K = row.Crit
		if info.critical then m.colours = if kit.isNight() then K.Night else K.Day end
		m.grey, m.sad, m.want = row.Grey.Weight[n], row.SadBy[n], row.Ground.Size[n]
		local D = row.Drain
		drain(row, info.target, m.colours, away, D.Count[n][q] + (if info.critical then K.More[q] else 0), D.Long[n], D.Wide[n] * (if info.critical then K.Wide else 1), D.Holds[n], row.Drain.Up, m)
		-- small and clear: here it struck. What comes off them is dark from the first blow on, torn along the cut
		local _, along = StrikeHeavy.cutOf(info)
		kit.burst(row, { "Tick" }, info.position, unit(away + UP * 0.2, UP), Vector3.zero, 1, 1)
		kit.burst(row, { "Torn" }, info.position + away * 0.6, unit(along + away * 0.9 + UP * 0.25, away), Vector3.zero, 0.8 + 0.2 * n, 1)
		if info.critical then
			for _, k in K.Burst do kit.burst(row, { "Shower", "ShowerPale" }, info.position + away * 0.7 * k, unit(away + UP * 0.45 * k, away), Vector3.zero, k, 1) end
		end
		if big then help.touch("Press", m.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) end
	end,
}

function StrikeAsh.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeAsh.stats(): { marks: number }
	local n = 0
	for _ in marks do n += 1 end
	return { marks = n }
end

function StrikeAsh.stop()
	table.clear(marks)
	for _, light in lights do light:Destroy() end
	table.clear(lights)
end

return StrikeAsh
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikePlain', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the plain strike (client): one clean white stroke, nothing else. The line it leaves in them parts in the middle, the cut itself flies on behind them and the grass jumps under its way. Every other school starts from this.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.plainHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, aside, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.aside, StrikeHeavy.between
local cutOf, sprinkle = StrikeHeavy.cutOf, StrikeHeavy.sprinkle

local StrikePlain = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local snaps = 0

-- The line goes through them whole, holds for a moment, breaks where it hit: both halves spring back and shrink, splinters fly on with the blow.
local function snap(row: any, at: Vector3, along: Vector3, blow: Vector3, size: number, attacker: Model?)
	local L = row.Line
	local tint = if kit.isNight() then L.Tint:Lerp(Color3.new(), L.Night) else L.Tint
	local halves = {}
	local most = { StrikeHeavy.room(attacker, at, along, L.Long * size), StrikeHeavy.room(attacker, at, -along, L.Long * size) }
	for i = 1, 2 do halves[i] = kit.takeLink(kit.image("PlainLine"), tint, L.Emission, 1.6, 6) end
	local bits: { { link: any, way: Vector3, far: number, long: number } } = {}
	local links = table.clone(halves)
	for _ = 1, L.Bits[kit.host.level()] do
		local link = kit.takeLink(kit.image("PlainLine"), tint, L.Emission, 1.2, 1)
		table.insert(links, link)
		table.insert(bits, { link = link, way = unit(blow + aside(blow) * between({ 0.2, 0.9 }), blow), far = between(L.Flies) * size, long = between(L.Bit) * size })
	end
	local t0 = os.clock()
	snaps += 1
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local u = (t - L.Holds) / L.Life
			if u >= 1 then return false end
			local broken = math.max(0, u)
			local sprung = 1 - (1 - broken) ^ 3
			for i, link in halves do
				local way = along * (if i == 1 then 1 else -1)
				local long = most[i]
				-- it parts where it hit: both halves run out along the cut, straight, and are gone at their thin ends
				local shot = math.min(1, t / L.Shoots)
				local near = at + way * (long * 0.94 * sprung)
				local far = at + way * (long * (if i == 1 then 1 else shot) * (1 + 0.18 * sprung) + 0.05)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(far, -way, aside(way)), CFrame.fromMatrix(near, -way, aside(way))
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.FaceCamera = true
				local wide = L.Wide * size * (1 - broken) ^ 1.3 * (0.7 + 0.3 * shot)
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.Transparency = NumberSequence.new(0)
				link.beam.Enabled = true
			end
			for _, b in bits do
				if broken <= 0 then continue end
				local out = b.far * sprung
				local long = b.long * (1 - broken)
				local head = at + b.way * (out + long) - UP * (1.2 * broken * broken)
				b.link.a0.WorldCFrame, b.link.a1.WorldCFrame = CFrame.fromMatrix(head - b.way * long, b.way, aside(b.way)), CFrame.fromMatrix(head, b.way, aside(b.way))
				b.link.beam.FaceCamera = true
				b.link.beam.Width0, b.link.beam.Width1 = L.Wide * 0.55 * size * (1 - broken), L.Wide * 0.55 * size * (1 - broken)
				b.link.beam.Transparency = NumberSequence.new(0)
				b.link.beam.Enabled = true
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			snaps -= 1
			kit.release(row)
		end,
	})
end

-- The cut goes on without the blade: an arc that flies out behind them, bends forward in the middle and thins to a hair.
local function fly(row: any, from: Vector3, along: Vector3, way: Vector3, size: number, floor: Vector3?)
	local F = row.Flight
	local link = kit.takeLink(kit.image("PlainArc"), if kit.isNight() then row.Line.Tint:Lerp(Color3.new(), row.Line.Night) else row.Line.Tint, row.Line.Emission, 1.4, F.Segments[kit.host.level()])
	local t0 = os.clock()
	local far, half = F.Far * size, F.Half * size
	local mown = 0
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / F.Life
			if u >= 1 then return false end
			local run = 1 - (1 - u) ^ 2.2
			local at = from + way * (far * run)
			local h = half * (0.75 + 0.5 * run)
			local bow = h * lerp(0.35, 0.75, run)
			local x0, x1 = unit(along * h + way * bow * 1.6, along), unit(along * h - way * bow * 1.6, along)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(at - along * h, x0, aside(x0)), CFrame.fromMatrix(at + along * h, x1, aside(x1))
			link.beam.CurveSize0, link.beam.CurveSize1 = h * 0.8, h * 0.8
			link.beam.FaceCamera = true
			-- its hard front is the side it flies to, as this player sees it
			local camera = workspace.CurrentCamera
			local look = if camera then unit(at - camera.CFrame.Position, way) else way
			local wide = F.Wide * size * (1 - u) ^ 0.9 * (if along:Cross(look):Dot(way) > 0 then -1 else 1)
			link.beam.Width0, link.beam.Width1 = wide, wide
			link.beam.TextureLength = 1
			link.beam.Transparency = NumberSequence.new(u ^ 3)
			link.beam.Enabled = true
			if floor and far * run > mown then
				mown += F.Mows
				kit.burst(row, { "Grass" }, floor + way * (far * run) + UP * 0.35, unit(UP + way * 0.7, UP), Vector3.zero, 1, 0.9 * size ^ 0.4)
			end
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

-- A critical tears the ground open behind them: a dark furrow with lighter lips, and earth that flies up along it.
local function tear(row: any, foot: Vector3, normal: Vector3, way: Vector3, size: number)
	local F = row.Crit.Furrow
	local along = unit(way - normal * way:Dot(normal), way)
	local across = normal:Cross(along)
	local links = {}
	for i, tint in { F.Lip, F.Soil } do
		links[i] = kit.takeLink(kit.image("PlainLine"), if kit.isNight() then tint:Lerp(Color3.new(), 0.6) else tint, 0, 0.05 * i, 1)
		links[i].beam.FaceCamera = false
	end
	local t0 = os.clock()
	local long, thrown = F.Long * size, 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= F.Stays + F.Sinks then return false end
			local cut = math.min(1, t / F.Cuts)
			local gone = math.max(0, (t - F.Stays) / F.Sinks)
			for i, link in links do
				local from, to = foot - along * 0.5 + normal * 0.06 * i, foot + along * (long * cut) + normal * 0.06 * i
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(from, along, across), CFrame.fromMatrix(to, along, across)
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.FaceCamera = false
				local wide = F.Wide * size * (if i == 1 then 1.7 else 1)
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.TextureLength = 1
				link.beam.Transparency = NumberSequence.new(gone)
				link.beam.Enabled = true
			end
			while thrown < long * cut do
				kit.burst(row, { "Clod", "Grass" }, foot + along * thrown + UP * 0.25, unit(UP + along * 0.8, UP), Vector3.zero, 1, size)
				thrown += F.Every
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

StrikePlain.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root or not kit.claim(row) then return end
		local big = help.isBig(row, info)
		local _, along = cutOf(info)
		local size = if big then row.Big else lerp(0.8, 1, info.strength)
		local K = row.Crit
		snap(row, info.position, along, info.blow, if info.critical then size * K.Line else size, info.attacker)
		local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
		local foot, normal, soft = help.groundUnder(root.Position, ignore)
		local striker = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if striker then root.Position - striker.Position else info.blow) * Vector3.new(1, 0, 1), info.blow)
		if kit.host.level() >= row.Flight.From then fly(row, root.Position + away * 0.9 + UP * 0.3, unit(along - away * along:Dot(away), aside(away)), away, if info.critical then size * K.Flight else size, if soft then foot + away * 0.9 else nil) end
		if info.critical then tear(row, foot, normal or UP, away, size / row.Big) end
		sprinkle(row, "Dust", foot, if big then 7 else 3, if big then 1.4 else 0.7, 0.7, if big then 1.3 else 0.8)
		if soft then sprinkle(row, "Grass", foot, if big then 9 else 5, if big then 1.8 else 1, 1.6, if big then 1.2 else 1) end
		help.touch("Wind", foot, { Size = if big then row.Send.Size[2] else row.Send.Size[1], Strength = if big then 1 else row.Send.Strength })
	end,
}

function StrikePlain.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikePlain.stats(): { snaps: number }
	return { snaps = snaps }
end

function StrikePlain.stop()
	snaps = 0
end

return StrikePlain
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeCritical', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a weapon's critical hit adds to its school's strike (client). Before it: a gleam runs up the blade while it is held, to its point as the blow starts. On the last blow: a breath is held for as long as the blow stands still, one line right through them and nothing of the school yet, and only then the school's ending breaks out.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams and loop (through StrikeCombos.install) and asks for both; numbers in StrikeComboData.critical.
-- Public: blowOf(weapon, info), still(), tell(attacker, row, startup), breathe(row, info, form, size, seconds, release), install(kit), stats(), stop(). Looks only: what a critical does is the server's.

local UP = Vector3.yAxis
local parent = script.Parent :: Instance
local StrikeHeavy = require(parent:WaitForChild("StrikeHeavy")) :: any
local C = (require(parent:WaitForChild("StrikeComboData")) :: any).critical
local lerp, unit, aside, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.aside, StrikeHeavy.between

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }

local StrikeCritical = {}
local kit: any
local alive = { tells = 0, breaths = 0 }

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function lay(link: any, a: Vector3, b: Vector3, wide0: number, wide1: number, alpha: NumberSequence)
	local way = unit(b - a, UP)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, way, aside(way)), CFrame.fromMatrix(b, way, aside(way))
	link.beam.Width0, link.beam.Width1 = wide0, wide1
	link.beam.Transparency = alpha
	link.beam.Enabled = true
end

-- Which blow of a critical this hit was: "first" when another one of the same critical is still to come, "last", or nil for any other hit.
function StrikeCritical.blowOf(weapon: any, info: any): string?
	if type(info) ~= "table" or info.kind ~= "skill" then return nil end
	local last = type(weapon) == "string" and C.LastFrom[weapon]
	return if last and type(info.frame) == "number" and info.frame < last then "first" else "last"
end

-- A light runs up the blade and stands as a star on its point. It warns the defender, so it is fair: it always faces the eye, never shrinks below a clear size and is drawn before the bodies.
function StrikeCritical.tell(attacker: Model, row: any, startup: number)
	local T = C.Tell
	local most = T.Most[kit.host.level()]
	local tip, base = attacker:FindFirstChild("TrailTip", true), attacker:FindFirstChild("TrailBase", true)
	if alive.tells >= most or not tip or not base or not tip:IsA("Attachment") or not base:IsA("Attachment") then return end
	local tint = (C.Tints[row and row.Name or "Plain"] or C.Tints.Plain):Lerp(Color3.new(1, 1, 1), T.White)
	local halo = if kit.isNight() then nil else kit.takeLink(kit.image("StrikeGlow"), T.Halo.Color, 0, T.Z - 0.3, 1)
	local function take() return kit.takeLink(kit.image("PlainLine"), tint, T.Emission, T.Z, 1) end
	local line, across, along = take(), take(), take()
	local links = { line, across, along, halo }
	local t0 = os.clock() + math.max(0, startup - T.Before)
	alive.tells += 1
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t < 0 then return attacker.Parent ~= nil end
			local camera = workspace.CurrentCamera
			if t >= T.Time + T.For or not attacker.Parent or not camera then return false end
			local a, b = (base :: Attachment).WorldPosition, (tip :: Attachment).WorldPosition
			local run = smooth(t / T.Time)
			local stays = math.clamp((t - T.Time) / T.For, 0, 1)
			local at = a:Lerp(b, run)
			line.beam.Enabled = stays < 1 and run > 0.05
			if line.beam.Enabled then lay(line, at, a:Lerp(b, math.max(0, lerp(run - T.Long, 1, stays))), T.Wide, 0, NumberSequence.new(0, T.Tail)) end
			local eye = camera.CFrame
			local far = (at - eye.Position).Magnitude
			local k = lerp(T.Star.Starts, 1, run) * (1 - stays ^ 3)
			local blade = b - a
			local flat = blade - eye.LookVector * blade:Dot(eye.LookVector)
			local up = if flat.Magnitude > 0.3 then flat.Unit else eye.UpVector
			local side = eye.LookVector:Cross(up)
			local size = math.max(1, far * T.Star.See / T.Star.Across) * k
			local thick = T.Star.Thick * size
			lay(across, at - side * (T.Star.Across * size), at + side * (T.Star.Across * size), thick, thick, NumberSequence.new(0))
			lay(along, at - up * (T.Star.Along * size), at + up * (T.Star.Along * size), thick, thick, NumberSequence.new(0))
			if halo then
				local wide = T.Halo.Size * size
				lay(halo, at - side * wide, at + side * wide, wide * 2, wide * 2, NumberSequence.new(1 - T.Halo.Alpha * k))
			end
			return true
		end,
		done = function()
			for _, link in links do kit.giveAll({ link }) end
			alive.tells -= 1
		end,
	})
end

-- How the struck one stands while the breath is held, the same in every school: fill, how dense, rim, how dense.
function StrikeCritical.still(): (Color3, number, Color3, number)
	local S = C.Breath.Still
	return S.Fill, S.Alpha, S.Rim, S.RimAlpha
end

-- seconds: how long the blow stands still. A thrust's line runs on through them, every other one lies along the cut.
function StrikeCritical.breathe(row: any, info: HitInfo, form: string?, size: number, seconds: number, release: () -> ())
	local B = C.Breath
	local q = kit.host.level()
	if alive.breaths >= B.Most[q] then return release() end
	alive.breaths += 1
	local _, along = StrikeHeavy.cutOf(info)
	if form == "point" then along = info.blow end
	local at = info.position
	local wide = B.Wide * (B.Form[form or ""] or 1)
	local emission = B.Emission[if kit.isNight() then 2 else 1]
	local root = kit.rootOf(info.target)
	local striker = if info.attacker then kit.rootOf(info.attacker) else nil
	local away = unit((if striker and root then root.Position - striker.Position else info.blow) * Vector3.new(1, 0, 1), info.blow)
	local shade = if q >= 1 then kit.takeLink(kit.image("StrikeGlow"), B.ShadeTint, 0, B.Z - 0.1, 1) else nil
	local links = { kit.takeLink(kit.image("PlainLine"), B.Tint, emission, B.Z, 4), kit.takeLink(kit.image("PlainLine"), B.Tint, emission, B.Z, 4) }
	local room = { StrikeHeavy.room(info.attacker, at, along, B.Long * size), StrikeHeavy.room(info.attacker, at, -along, B.Long * size) }
	local shared = StrikeHeavy.share(B, at, info)
	local quiet = if shared > 0 then { dark = 0, hard = 0, ease = 0, look = B.Screen } else nil
	if quiet then StrikeHeavy.shades[quiet] = quiet end
	local holds = math.clamp(seconds, B.Holds[1], B.Holds[2])
	local t0 = os.clock()
	local let = false
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= holds and not let then
				let = true
				-- who has struck in passing stands behind them by now: what breaks out goes to the side that is free
				if striker and root then
					local past = (root.Position - striker.Position) * Vector3.new(1, 0, 1)
					if past.Magnitude > 0.1 and past.Unit:Dot(away) < B.Passed then
						local side = unit(Vector3.new(-away.Z, 0, away.X), Vector3.xAxis)
						info.away = if past:Dot(side) < 0 then -side else side
					end
				end
				release()
			end
			if quiet then
				quiet.dark = shared * math.min(1, t / B.In) * math.clamp(1 - (t - holds) / B.Out, 0, 1)
				StrikeHeavy.grade()
			end
			local over = (t - holds) / B.Leaves
			if over >= 1 then return false end
			local shot = math.min(1, t / B.Shoots)
			local gone = math.max(0, over)
			local thin = wide * (1 - gone) ^ 1.5 * lerp(1, B.Closes, math.min(1, t / holds)) -- it closes while the breath is held
			for i = 1, 2 do
				local way = along * (if i == 1 then 1 else -1)
				links[i].beam.Enabled = shot > 0.15 -- shorter it would stand there as a dot
				if links[i].beam.Enabled then lay(links[i], at + way * (room[i] * shot), at, thin, thin, NumberSequence.new(0)) end
			end
			if shade then
				local dark = wide * B.Shade * (1 - gone)
				lay(shade, at + along * (room[1] * shot), at - along * (room[2] * shot), dark, dark, NumberSequence.new(lerp(B.Dark, 1, gone)))
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if shade then kit.giveAll({ shade }) end
			if quiet then
				StrikeHeavy.shades[quiet] = nil
				StrikeHeavy.grade()
			end
			alive.breaths -= 1
		end,
	})
end

function StrikeCritical.install(lent: any)
	kit = lent
end

function StrikeCritical.stats(): { tells: number, breaths: number }
	return table.clone(alive)
end

function StrikeCritical.stop()
	alive.tells, alive.breaths = 0, 0
end

return StrikeCritical
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeGuard', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a defence looks like (client). Parry: a ring of steel that the two crossed blades cut open. Block: half an arc pressed against the one who holds, by the form of the weapon, and their heels in the ground. Guard break: that arc in splinters. Dodge: one thin line from where they stood to where they stand.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop; numbers in StrikeComboData.guard; StrikeFX hands over the combat server's events.
-- Public: take(), on(), parry(parrier, attacker), block(target, attacker, heavy), broke(body, striker?), step(body), dodge(target), quick(), faint(), install(kit, flash), stats(), stop(). Looks only: windows, stuns and damage are the server's; the stop of both bodies is CombatClient's.

local UP = Vector3.yAxis
local parent = script.Parent :: Instance
local StrikeHeavy = require(parent:WaitForChild("StrikeHeavy")) :: any
local G = (require(parent:WaitForChild("StrikeComboData")) :: any).guard
local SCHOOLS = (require(parent:WaitForChild("StrikeData")) :: any).Schools
local lerp, unit, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.between
local FLAT = Vector3.new(1, 0, 1)

local StrikeGuard = {}
local kit: any
local flash: any
local alive = { parries = 0, blocks = 0, breaks = 0, dodges = 0 }
-- who stood against whom last: the server's "GuardBreak" names only the one who was broken
local against: { [Model]: { by: Model, at: number, parried: boolean } } = setmetatable({}, { __mode = "k" }) :: any

-- CombatClient calls this once when it starts: from then on it leaves these looks to this module. Until a version of it does, its own
-- effects are shown and nothing here is, so that no parry is ever drawn twice.
local handed = false
function StrikeGuard.take()
	handed = true
end

-- While this is true CombatClient leaves its own light, wave and sparks of a parry and a block out.
function StrikeGuard.on(): boolean
	if not kit or not handed then return false end
	local look = workspace:GetAttribute(SCHOOLS.LookAttribute)
	return look == nil or look == "heavy"
end

-- How much of a cut is left when it went through nobody.
function StrikeGuard.faint(): number
	return G.Dodge.Cut
end

-- The share of its usual time an answered cut still hangs.
function StrikeGuard.quick(): number
	return G.Quick
end

local function open(name: string, row: any): boolean
	if (alive :: any)[name] >= row.Most[kit.host.level()] then return false end
	(alive :: any)[name] += 1
	return true
end

local function shade(tint: Color3): Color3
	return if kit.isNight() then tint:Lerp(Color3.new(), G.Night) else tint
end

-- The weapon in somebody's hand as a line, or nil.
local function blade(body: Model?): (Vector3?, Vector3?)
	local base = if body then body:FindFirstChild("TrailBase", true) else nil
	local tip = if body then body:FindFirstChild("TrailTip", true) else nil
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return nil, nil end
	local a, b = base.WorldPosition, tip.WorldPosition
	if (b - a).Magnitude < 0.2 then return nil, nil end
	return a - (b - a).Unit * G.Hilt, b -- the trail begins above the hilt
end

-- The place on the first line that is closest to the second one, and how far apart they are there.
local function crossing(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3): (Vector3, Vector3)
	local u, v, w = a1 - a0, b1 - b0, a0 - b0
	local a, b, c, d, e = u:Dot(u), u:Dot(v), v:Dot(v), u:Dot(w), v:Dot(w)
	local den = a * c - b * b
	local s = if den > 1e-4 then math.clamp((b * e - c * d) / den, 0, 1) else 0.5
	local t = math.clamp((b * s + e) / c, 0, 1)
	s = math.clamp((b * t - d) / a, G.Blade[1], G.Blade[2])
	return a0 + u * s, b0 + v * t
end

-- The place where the two weapons meet: on the weapon of the one who answers, past their hands. Between the two fighters when it cannot be seen.
local function meeting(one: Model, other: Model?, mine: BasePart, theirs: BasePart?): Vector3
	local a0, a1 = blade(one)
	local b0, b1 = blade(other)
	if a0 and a1 and b0 and b1 then
		local p, q = crossing(a0, a1, b0, b1)
		return if (p - q).Magnitude < G.Gap then (p + q) / 2 else p
	end
	return if theirs then mine.Position:Lerp(theirs.Position, G.Between) + UP * G.Chest else mine.Position + mine.CFrame.LookVector * 1.6 + UP * G.Chest
end

-- One piece of steel through points: a grey body, a thin bright rim on its outer side, a dark inner edge. Thick in its middle and nothing at both ends, unless its form says otherwise.
type Steel = { body: { any }, rim: { any }, dark: { any } }
local function steel(count: number, z: number, whole: boolean, dull: number?): Steel
	local made: Steel = { body = {}, rim = {}, dark = {} }
	local grey = shade(G.Body:Lerp(G.Back, dull or 0))
	for i = 1, count do
		made.body[i] = kit.takeLink(nil, grey, 0, z, 5)
		made.rim[i] = kit.takeLink(nil, shade(G.Steel:Lerp(G.Body, (dull or 0) * 1.5)), if kit.isNight() then G.Emission[2] else G.Emission[1], z + 0.1, 5)
		if whole then made.dark[i] = kit.takeLink(nil, G.Back, 0, z - 0.1, 5) end
	end
	return made
end

local function swell(s: number): number
	return math.sin(math.pi * math.clamp(s, 0, 1)) ^ 0.75
end

-- a ring keeps its thickness and ends short: cut through, not faded
local function hoop(s: number): number
	return math.min(1, math.min(s, 1 - s) * 14 + 0.3)
end

local function draw(s: Steel, points: { Vector3 }, heart: Vector3, wide: number, alpha: number, shape: ((s: number) -> number)?, straight: boolean?)
	local form = shape or swell
	local function layer(links: { any }, off: number, share: number, clear: number)
		if #links == 0 then return end
		local moved = table.create(#points)
		for i, p in points do moved[i] = p + unit(heart - p, UP) * (wide * off * form((i - 1) / (#points - 1))) end
		kit.lay(links, moved, not straight, function(k: number): number return wide * share * form(k) end, function(): number return clear end)
	end
	layer(s.body, 0, 1, alpha)
	layer(s.rim, -0.5, G.RimWide, alpha)
	layer(s.dark, 0.5, G.BackWide, alpha)
end

local function giveSteel(s: Steel)
	kit.giveAll(s.body)
	kit.giveAll(s.rim)
	kit.giveAll(s.dark)
end

-- A thin line of one colour.
local function hair(count: number, z: number): { any }
	local links = {}
	for i = 1, count do links[i] = kit.takeLink(nil, shade(G.Steel), 0, z, 5) end
	return links
end

local function formOf(attacker: Model?): (string, number)
	local weapon = if attacker then attacker:GetAttribute("Weapon") else nil
	if type(weapon) ~= "string" then return "edge", 1 end
	return SCHOOLS.WeaponForm[weapon] or "edge", SCHOOLS.WeaponSize[weapon] or 1
end

local function awayFrom(body: BasePart, other: BasePart?): Vector3
	return unit((if other then body.Position - other.Position else -body.CFrame.LookVector) * FLAT, -body.CFrame.LookVector)
end

local function footOf(root: BasePart, ignore: { Instance }): (Vector3?, Vector3)
	local hit = kit.host.ray(root.Position, -UP * 8, ignore)
	return if hit then hit.Position else nil, if hit then hit.Normal else UP
end

-- Two heels that are pushed over the ground: the marks follow the one who slides as far as the server lets them.
local function heels(root: BasePart, ignore: { Instance }, away: Vector3, deep: number)
	local H = G.Heels
	local foot, normal = footOf(root, ignore)
	if not foot or not kit.uploaded("PlainLine") or kit.host.level() < H.From then return end
	local from = root.Position
	local links = {}
	for i = 1, 2 do
		for _, tint in { H.Lip, H.Soil } do
			table.insert(links, kit.takeLink(kit.image("PlainLine"), if kit.isNight() then tint:Lerp(Color3.new(), 0.6) else tint, 0, 0.05 * #links, 1))
		end
	end
	local far, thrown = 0, 0
	local way = away
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= H.Stays + H.Sinks or not root.Parent then return false end
			if t < H.Slides then
				local gone = (root.Position - from) * FLAT
				if gone:Dot(away) > far then
					far = gone:Dot(away)
					if far > 0.3 then way = unit(gone, away) end
				end
			end
			local long = far + H.Least
			local across = normal:Cross(way)
			while thrown < far and t < H.Slides do
				for side = -1, 1, 2 do kit.burst(G, { "Grit" }, foot + way * thrown + across * (H.Apart * side) + UP * 0.2, unit(way + UP * 0.9, UP), Vector3.zero, 1, deep) end
				thrown += H.Every
			end
			local sinks = math.max(0, (t - H.Stays) / H.Sinks)
			for i, link in links do
				local side = if i <= 2 then -1 else 1
				local lip = i % 2 == 1
				local lift = normal * (if lip then 0.06 else 0.09)
				-- the one in front was set back a little: nobody stands with both feet on one line
				local start = foot + across * (H.Apart * side) + way * (if side < 0 then 0.5 else -0.35) + lift
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(start + way * long, -way, across), CFrame.fromMatrix(start, -way, across)
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.FaceCamera = false
				local wide = H.Wide * deep * (if lip then 1.7 else 1)
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.Transparency = NumberSequence.new(sinks)
				link.beam.Enabled = true
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

---------------------------------------------------------------------------
-- Parry: the ring is hollow and open where the blades leave it, so both stay free to read
---------------------------------------------------------------------------
function StrikeGuard.parry(parrier: Model, attacker: Model?)
	local P = G.Parry
	local mine = kit.rootOf(parrier)
	local camera = workspace.CurrentCamera
	if not mine or not camera or not open("parries", P) then return end
	local theirs = if attacker then kit.rootOf(attacker) else nil
	if attacker then against[attacker] = { by = parrier, at = os.clock(), parried = true } end
	local at = meeting(parrier, attacker, mine, theirs)
	local _, size = formOf(attacker)
	size = lerp(1, size, 0.5)
	local q = kit.host.level()
	-- it stands across the sight of whoever looks, leaning a little with the blow
	local look = unit(at - camera.CFrame.Position, camera.CFrame.LookVector)
	-- longer along the weapon that turned the blow away, and heavier on the side the blow came from: struck steel, not a drawn circle
	local a0, a1 = blade(parrier)
	local mineWay = if a0 and a1 then a1 - a0 else UP
	local top = unit(mineWay - look * mineWay:Dot(look), UP)
	local side = look:Cross(top) * P.Narrow
	local _, cut = StrikeHeavy.cutOf({ attacker = attacker, blow = look })
	local heavy = math.atan2(-cut:Dot(top), -cut:Dot(side))
	-- the four ends of the two blades, as this player sees them: the ring has a gap at each
	local rays: { { at: number, gap: number } } = {}
	local full = P.Radius * size
	for _, body in { parrier, attacker :: any } do
		local a, b = blade(body)
		if a and b then
			for _, p in { a, b } do
				local off = p - at
				local x, y = off:Dot(side) / (P.Narrow * P.Narrow), off:Dot(top)
				if x * x + y * y > 0.16 then table.insert(rays, { at = math.atan2(y, x) % (2 * math.pi), gap = P.Gap }) end
			end
		end
		-- and where a hand lies over it
		for _, name in { "RightHand", "LeftHand" } do
			local hand = body and body:FindFirstChild(name)
			if not hand or not hand:IsA("BasePart") then continue end
			local off = hand.Position - at
			local x, y = off:Dot(side) / (P.Narrow * P.Narrow), off:Dot(top)
			if math.abs(math.sqrt(x * x + y * y) - full) < P.Hand then table.insert(rays, { at = math.atan2(y, x) % (2 * math.pi), gap = P.Hand / full }) end
		end
	end
	if #rays < 2 then rays = { { at = 0.7, gap = P.Gap }, { at = 0.7 + math.pi, gap = P.Gap } } end
	table.sort(rays, function(a, b): boolean return a.at < b.at end)
	local arcs: { { from: number, to: number, steel: Steel, echo: { any }?, form: (s: number) -> number } } = {}
	for i, ray in rays do
		local following = rays[i % #rays + 1]
		local from, to = ray.at + ray.gap, following.at + (if i == #rays then 2 * math.pi else 0) - following.gap
		if to - from < P.Least then continue end
		local share = math.clamp((to - from) / math.pi, 0.35, 1)
		local count = math.max(2, math.ceil(P.Links[q] * share))
		table.insert(arcs, { from = from, to = to, steel = steel(count, P.Z, q >= 1), echo = if q >= 2 then hair(math.max(2, math.ceil(count * 0.6)), P.Z - 0.2) else nil, form = function(s: number): number return hoop(s) * lerp(P.Light, 1, (1 + math.cos(lerp(from, to, s) - heavy)) / 2) end })
	end
	local function ring(arc: any, count: number, radius: number, turn: number): { Vector3 }
		local points = table.create(count + 1)
		for k = 0, count do
			local a = lerp(arc.from, arc.to, k / count) + turn
			points[k + 1] = at + (side * math.cos(a) + top * math.sin(a)) * radius
		end
		return points
	end
	if q >= 1 then
		-- what flies off goes back along the blow, never at the one who parried
		local back = if theirs then unit((theirs.Position - mine.Position) * FLAT, mine.CFrame.LookVector) else mine.CFrame.LookVector
		kit.burst(G, { "Spark" }, at, unit(back * 0.5 + UP * 0.7 + look:Cross(top) * between({ -0.8, 0.8 }), UP), Vector3.zero, 1, 1)
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= P.Gone then return false end
			local out = 1 - (1 - math.min(1, t / P.Opens)) ^ 3
			local ends = math.clamp((t - P.Holds) / (P.Gone - P.Holds), 0, 1)
			local radius = P.Radius * size * (lerp(P.Starts, 1, out) + P.Drifts * math.min(1, t / P.Gone))
			local rung = math.clamp((t - P.Echo.After) / (P.Gone - P.Echo.After), 0, 1)
			for _, arc in arcs do
				-- while it ends, every arc draws back from its ends
				local short = (arc.to - arc.from) * 0.3 * ends
				local now_ = { from = arc.from + short, to = arc.to - short }
				draw(arc.steel, ring(now_, #arc.steel.body, radius, 0), at, P.Wide * size * (1 - ends) ^ 1.2, 0, arc.form)
				if arc.echo then
					if t < P.Echo.After then continue end
					kit.lay(arc.echo, ring(arc, #arc.echo, radius * lerp(1.12, P.Echo.Far, 1 - (1 - rung) ^ 2), 0), true, function(): number return P.Echo.Wide * size * (1 - rung) end, function(): number return P.Echo.Alpha end)
				end
			end
			return true
		end,
		done = function()
			for _, arc in arcs do
				giveSteel(arc.steel)
				if arc.echo then kit.giveAll(arc.echo) end
			end
			alive.parries -= 1
		end,
	})
end

---------------------------------------------------------------------------
-- The arc of a block: bent round the one who holds, open where the weapons meet
---------------------------------------------------------------------------
type Arc = { at: Vector3, along: Vector3, back: Vector3, half: number, deep: number }
local function bent(arc: Arc, from: number, to: number, count: number, pressed: number): { Vector3 }
	local points = table.create(count + 1)
	for k = 0, count do
		local a = lerp(from, to, k / count)
		points[k + 1] = arc.at + arc.along * (arc.half * math.sin(a)) + arc.back * (arc.half * arc.deep * (1 - math.cos(a)) + pressed)
	end
	return points
end

-- Which way an arc bends: round the one who holds and a little to the side the eye is on, so that it is an arc from the front and from behind too, never a straight line.
local function bendOf(at: Vector3, along: Vector3, away: Vector3): Vector3
	local camera = workspace.CurrentCamera
	local side = unit(along:Cross(away), away)
	local look = if camera then unit(at - camera.CFrame.Position, away) else away
	local across = unit(along:Cross(look), side)
	if across:Dot(away) < 0 then across = -across end
	return unit(away + across * G.Block.Turn, away)
end

-- Square to the push: along the cut, but never so flat that it cannot be told from a line on the ground.
local function alongOf(attacker: Model?, away: Vector3, form: string): Vector3
	if form == "point" then return unit(UP * 0.9 + away:Cross(UP) * 0.45, UP) end
	local _, cut = StrikeHeavy.cutOf({ attacker = attacker, blow = away })
	cut = unit(cut - away * cut:Dot(away), UP)
	local stands = G.Block.Stands
	if math.abs(cut.Y) < stands then cut = unit(cut * FLAT + UP * (if cut.Y < 0 then -stands else stands), UP) end
	return cut
end

function StrikeGuard.block(target: Model, attacker: Model?, heavy: boolean?)
	local B = G.Block
	local root = kit.rootOf(target)
	if not root or not open("blocks", B) then return end
	local theirs = if attacker then kit.rootOf(attacker) else nil
	if attacker then against[target] = { by = attacker, at = os.clock(), parried = false } end
	local form, size = formOf(attacker)
	local F = B.Forms[form]
	local big = if heavy then B.Heavy else 1
	local away = awayFrom(root, theirs)
	local at = meeting(target, attacker, root, theirs)
	local along = alongOf(attacker, away, form)
	-- before the weapon, never over the hands that hold it
	local front = (root.Position - at):Dot(away)
	if front < B.Before then at -= away * (B.Before - front) end
	at = Vector3.new(at.X, math.min(at.Y, root.Position.Y + B.Top), at.Z)
	-- who looks over the back of the one who holds sees it beside them, on the side the blow came to, not hidden by them or across their head
	local camera = workspace.CurrentCamera
	local sight = if camera then unit((root.Position - camera.CFrame.Position) * FLAT, away) else away
	if sight:Dot(away) < -0.5 then
		local side = sight:Cross(UP)
		local off = (at - root.Position):Dot(side)
		if math.abs(off) < B.Beside then at += side * ((if off < 0 then -B.Beside else B.Beside) - off) end
	end
	local offset = at - root.Position
	local arc: Arc = { at = at, along = along, back = bendOf(at, along, away), half = F.Half * size * big, deep = F.Deep }
	local q = kit.host.level()
	local count = B.Links[q]
	local dull = if heavy then B.Dull * 0.5 else B.Dull
	local horns = { steel(count, B.Z, q >= 1, dull), steel(count, B.Z, q >= 1, dull) }
	local wide = F.Wide * big
	local ignore: { Instance } = if attacker then { target, attacker } else { target }
	if q >= 1 then
		kit.burst(G, { F.Puff }, at, unit(along * (if form == "blunt" then 0.2 else 1) + UP * 0.25 - away * 0.25, UP), Vector3.zero, big, big)
	end
	local foot = footOf(root, ignore)
	if foot then kit.burst(G, { "Dust" }, foot + away * 0.5 + UP * 0.3, unit(away + UP * 0.35, UP), Vector3.zero, if heavy then 2 * F.Ground else F.Ground, if heavy then 1.3 else 0.8) end
	if heavy or form == "blunt" then heels(root, ignore, away, if heavy then F.Heel else F.Heel * 0.7) end
	local gone = B.Gone * F.Lasts * (if heavy then 1.25 else 1)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= gone or not root.Parent then return false end
			arc.at = root.Position + offset -- it goes along with the one who is pushed
			local u = t / gone
			local hit = math.min(1, t / B.Opens)
			-- it arrives thick, is pressed in and thins: weight that was taken, not thrown back
			local pressed = B.Pressed * F.Push * big * (1 - (1 - u) ^ 3)
			local thin = wide * (1 - u ^ 1.6)
			for i, horn in horns do
				local way = if i == 1 then 1 else -1
				local reach = F.Open * lerp(0.45, 1, hit)
				-- a thin blade slides: one horn runs on, the other is left behind
				if F.Slides then reach *= if i == 1 then 1 + 0.35 * u else 1 - 0.55 * u end
				draw(horn, bent(arc, way * B.Gap / arc.half, way * math.max(reach, B.Gap / arc.half + 0.1), count, pressed), arc.at + arc.back * 9, thin, 0, function(k: number): number return math.min(1, k * 9 + 0.5) * (1 - k ^ 1.5) ^ 0.8 end)
			end
			return true
		end,
		done = function()
			for _, horn in horns do giveSteel(horn) end
			alive.blocks -= 1
		end,
	})
end

---------------------------------------------------------------------------
-- Guard break: the arc bursts into uneven iron splinters that are flung outward and fall
---------------------------------------------------------------------------
local function shatter(body: Model, root: BasePart, by: Model?)
	local K = G.Break
	if not body.Parent or not open("breaks", K) then return end
	local theirs = if by then kit.rootOf(by) else nil
	local away = awayFrom(root, theirs)
	local side = away:Cross(UP)
	local at = root.Position - away * K.Before + UP * 0.5
	local q = kit.host.level()
	local count = K.Pieces[q]
	local along = unit(UP + side * K.Lean, UP)
	local across = unit(along:Cross(away), side)
	local pieces: { { steel: Steel, mid: Vector3, points: { Vector3 }, heart: Vector3, fly: Vector3, axis: Vector3, spin: number, wide: number, form: (s: number) -> number } } = {}
	local arc: Arc = { at = at, along = along, back = bendOf(at, along, away), half = K.Half, deep = K.Deep }
	local from = -K.Open
	for i = 1, count do
		-- no two alike: long and short, each broken off with a corner in it and a blunt end
		local long = 2 * K.Open / count * between(K.Uneven)
		local points = bent(arc, from, math.min(K.Open, from + long), 2, 0)
		from += 2 * K.Open / count
		local mid = (points[1] + points[3]) / 2
		local out = unit(mid - at - away * (mid - at):Dot(away), along * (if math.random() < 0.5 then 1 else -1))
		points[2] += out * (between(K.Corner) * (if i % 2 == 0 then 1 else -0.7)) + across * between({ -0.2, 0.2 })
		for n, p in points do points[n] = p - mid end
		local ends = { between({ 0.3, 0.6 }), 1, between({ 0.12, 0.45 }) }
		if math.random() < 0.5 then ends[1], ends[3] = ends[3], ends[1] end
		table.insert(pieces, {
			steel = steel(2, K.Z, q >= 1, K.Dull), mid = mid, points = points, heart = -out * 9, wide = K.Wide * between({ 0.65, 1.2 }),
			fly = out * between(K.Out) + across * (between(K.Aside) * (if i % 2 == 0 then 1 else -1)) + away * between(K.Past) + UP * between(K.Up),
			axis = unit(away + across * between({ -0.8, 0.8 }) + along * between({ -0.5, 0.5 }), away), spin = between(K.Spin) * (if math.random() < 0.5 then -1 else 1),
			form = function(s: number): number return if s < 0.5 then lerp(ends[1], ends[2], s * 2) else lerp(ends[2], ends[3], s * 2 - 1) end,
		})
	end
	local ignore: { Instance } = if by then { body, by } else { body }
	local foot, normal = footOf(root, ignore)
	if foot then
		for i = 1, K.Dust do
			local a = (i - 0.5) / K.Dust * math.pi - math.pi / 2
			local way = away * math.cos(a) + side * math.sin(a)
			kit.burst(G, { "Dust" }, foot + way * 0.8 + UP * 0.3, unit(way + UP * 0.3, UP), Vector3.zero, 2, 1.5)
		end
	end
	heels(root, ignore, away, 1.3)
	if q >= 1 then kit.burst(G, { "Spark" }, at, unit(away + UP * 0.6, UP), Vector3.zero, 1.6, 1.2) end
	-- as long as the guard is open a thin pale edge stands round them
	if flash then flash(body, G.Back, K.Rim.Fill, K.Rim.Holds, shade(G.Steel), K.Rim.Alpha) end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= K.Gone then return false end
			local free = math.max(0, t - K.Whole)
			local u = free / (K.Gone - K.Whole)
			local run = (1 - 2 ^ (-K.Drag * free)) / (K.Drag * 0.693)
			for _, p in pieces do
				local turn = CFrame.fromAxisAngle(p.axis, p.spin * run)
				local mid = p.mid + p.fly * run - UP * (K.Falls * free * free / 2)
				if normal and foot then mid = Vector3.new(mid.X, math.max(mid.Y, foot.Y + 0.25), mid.Z) end
				local points = table.create(#p.points)
				for n, q_ in p.points do points[n] = mid + turn * q_ end
				draw(p.steel, points, mid + turn * p.heart, p.wide * (1 - u ^ 3), 0, p.form, true)
			end
			return true
		end,
		done = function()
			for _, p in pieces do giveSteel(p.steel) end
			alive.breaks -= 1
		end,
	})
end

function StrikeGuard.broke(body: Model, striker: Model?)
	local root = kit.rootOf(body)
	if not root then return end
	local last = against[body]
	local fresh = last ~= nil and os.clock() - last.at < G.Break.Remember
	local by = if fresh then last.by else striker
	-- a parry broke it: first the ring, then the guard, one loud thing at a time
	if fresh and last.parried then
		StrikeHeavy.after(math.max(0, G.Parry.Holds - (os.clock() - last.at)), function() shatter(body, root, by) end)
	else
		shatter(body, root, by)
	end
end

---------------------------------------------------------------------------
-- Dodge: quiet. One thin line from where they stood to where they stand, and the dust of the step
---------------------------------------------------------------------------
local steps: { [Model]: { from: Vector3, at: number } } = setmetatable({}, { __mode = "k" }) :: any

-- Somebody starts to dash: if a blow misses them for it, the line begins here.
function StrikeGuard.step(body: Model)
	local root = kit.rootOf(body)
	if root then steps[body] = { from = root.Position, at = os.clock() } end
end

function StrikeGuard.dodge(target: Model)
	local D = G.Dodge
	local root = kit.rootOf(target)
	if not root or not open("dodges", D) then return end
	local step = steps[target]
	-- their own dash is not always sent to them: then from where their speed says they come
	local from = if step and os.clock() - step.at < D.Remember then step.from else root.Position - root.AssemblyLinearVelocity * FLAT * D.Back
	local foot, normal = footOf(root, { target })
	local low = if foot then root.Position.Y - foot.Y - D.High else 2
	local links = { kit.takeLink(nil, shade(G.Steel), 0, 0.3, 1), kit.takeLink(nil, shade(G.Steel), 0, 0.3, 1) }
	local way = unit((root.Position - from) * FLAT, root.CFrame.LookVector)
	if foot then
		for i = 0, 1 do kit.burst(G, { "Low" }, Vector3.new(from.X, foot.Y + 0.3, from.Z) + way * (0.9 * i), unit(-way + normal * 0.25, UP), Vector3.zero, 1, 1) end
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / D.Gone
			if u >= 1 or not root.Parent then return false end
			-- it lets go where they stood first
			local a, b = from - UP * low, root.Position - UP * low
			local tail = a:Lerp(b, 0.85 * u ^ 1.5)
			kit.lay(links, { tail, tail:Lerp(b, 0.6), b }, false, function(s: number): number return D.Wide * (if s < 0.01 then 0 elseif s < 0.7 then 1 else 0.5) end, function(): number return lerp(D.Alpha, 1, u ^ 2) end)
			return true
		end,
		done = function()
			kit.giveAll(links)
			alive.dodges -= 1
		end,
	})
end

function StrikeGuard.install(lent: any, flashes: any)
	kit, flash = lent, flashes
end

function StrikeGuard.stats(): { parries: number, blocks: number, breaks: number, dodges: number }
	return table.clone(alive)
end

function StrikeGuard.stop()
	kit = nil
	alive.parries, alive.blocks, alive.breaks, alive.dodges = 0, 0, 0, 0
	table.clear(against)
	table.clear(steps)
end

return StrikeGuard
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeCombos', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the school strikes drawn as whole combos (client): fire hungers outward from its victim, storm waits and then falls, sea trails the blade and rolls on when it stops, holy draws a sign line by line.
-- Dependencies: StrikeSchools (calls install and lends its beams, bursts, lights and loop), rows in StrikeComboData, WorldTouch (optional: tells the grass what the strike did).
-- Public: install(kit, elements), ready(row). Looks only: when a hit lands and what it does is the server's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local StrikeFire = require((script.Parent :: Instance):WaitForChild("StrikeFire")) :: any
local StrikeSea = require((script.Parent :: Instance):WaitForChild("StrikeSea")) :: any
local StrikeHoly = require((script.Parent :: Instance):WaitForChild("StrikeHoly")) :: any
local StrikeBlood = require((script.Parent :: Instance):WaitForChild("StrikeBlood")) :: any
local StrikeNature = require((script.Parent :: Instance):WaitForChild("StrikeNature")) :: any
local StrikeDeath = require((script.Parent :: Instance):WaitForChild("StrikeDeath")) :: any
local StrikeForce = require((script.Parent :: Instance):WaitForChild("StrikeForce")) :: any
local StrikeCorruption = require((script.Parent :: Instance):WaitForChild("StrikeCorruption")) :: any
local StrikeAsh = require((script.Parent :: Instance):WaitForChild("StrikeAsh")) :: any
local StrikePlain = require((script.Parent :: Instance):WaitForChild("StrikePlain")) :: any
local StrikeCritical = require((script.Parent :: Instance):WaitForChild("StrikeCritical")) :: any
local StrikeStorm = require((script.Parent :: Instance):WaitForChild("StrikeStorm")) :: any

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MAX_DT = 1 / 30
local ALONG, ACROSS = 9, 5 -- joints of the sea sheet (models/strikefx/sea_sheet.py)

local StrikeCombos = {}

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }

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
	StrikeSea.install(lent, helpers)
	StrikeHoly.install(lent, helpers)
	StrikeBlood.install(lent, helpers, elements)
	StrikeNature.install(lent, helpers)
	StrikeDeath.install(lent, helpers)
	StrikeForce.install(lent, helpers)
	StrikeAsh.install(lent, helpers)
	StrikeCorruption.install(lent, helpers)
	StrikePlain.install(lent, helpers)
	StrikeCritical.install(lent)
	elements.PlainHeavy = StrikePlain.element
	elements.CorruptHeavy = StrikeCorruption.element
	elements.ForceHeavy, elements.AshHeavy = StrikeForce.element, StrikeAsh.element
	elements.BloodHeavy, elements.NatureHeavy, elements.DeathHeavy = StrikeBlood.element, StrikeNature.element, StrikeDeath.element
	elements.StormHeavy, elements.FireHeavy, elements.SeaHeavy, elements.HolyHeavy = StrikeStorm.element, StrikeFire.element, StrikeSea.element, StrikeHoly.element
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
	StrikeSea.stop()
	StrikeHoly.stop()
	StrikeBlood.stop()
	StrikeNature.stop()
	StrikeDeath.stop()
	StrikeForce.stop()
	StrikeAsh.stop()
	StrikeCorruption.stop()
	StrikePlain.stop()
	StrikeCritical.stop()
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
		StormBoltA = 134308024002089, -- [storm_bolt_a.png] the whole branching bolt
		StormBoltB = 102910466051355, -- [storm_bolt_b.png] a second shape of it
		StormBoltC = 88401876626225, -- [storm_bolt_c.png] what is left of it
		StormArcA = 122421336049765, -- [storm_arc_a.png] one arc with its side branches
		StormMark = 135240759568296, -- [storm_mark.png]
		StormCutCloud = 138538224596690, -- [storm_cut_cloud.png] torn cloud behind the blade, tiles along it
		StormCutVeins = 129246179756846, -- [storm_cut_veins.png] the lightning inside it
		StormScorch = 83457024690005, -- [storm_scorch.png] the figure lightning leaves in the ground
		StormChar = 75446490422855, -- [storm_char.png] burnt ground under it
		StormRing = 75521625708721, -- [storm_ring.png] shock ring
		StormBurst = 77155282453533, -- [storm_burst.png] 4x4 flipbook, a star of lightning
		StormSmoke = 78470275286086, -- [storm_smoke.png] 4x4 flipbook, one billow in light and shade
		-- The heavy fire strike, made by roblox/models/strikefx/fire_textures.py (out/heavy), all in their own colours. While one is 0 the fire keeps its combo look.
		FireTongue = 128257849858120, -- [fire_tongue.png] 8x8 flipbook: a lick that gets out
		FireBlade = 95119465919971, -- [fire_blade.png] laid over the blade: burnt to coal
		FireEdge = 107205830343945, -- [fire_edge.png] what glows out of it
		FireWake = 120671122203234, -- [fire_wake.png] the air it cut, tiles along it
		FireEaten = 106465792464980, -- [fire_eaten.png] what it touched burns away like paper
		FireDry = 79791847467888, -- [fire_dry.png] ground the heat has killed
		FirePillar = 104225747632581, -- [fire_pillar.png] 4x4 flipbook: the fire gets out
		-- The heavy sea strike, made by roblox/models/strikefx/sea_textures.py (out/heavy), all in their own colours. While one is 0 the sea keeps its combo look.
		SeaTorn = 75623110933493, -- [sea_torn.png] thrown water that tears, 4 x 4 flipbook, flies upwards
		SeaJet = 117323326045810, -- [sea_jet.png] water let out under all its weight, tiles along it
		SeaMist = 112001149962249, -- [sea_mist.png] what the wind tears off it
		SeaBand = 115897497834711, -- [sea_band.png] the water a blade drags, tiles along it
		-- The heavy holy strike, made by roblox/models/strikefx/holy_textures.py (out/heavy). While one is 0 holy keeps its combo look.
		HolyChain = 113307536218008, -- [holy_chain.png] four links of a golden chain, tiles along it
		HolyCuff = 132961355092620, -- [holy_cuff.png] the shackle at its end
		HolyShaft = 109525345283188, -- [holy_shaft.png] the light that comes down
		HolyFall = 82680984943338, -- [holy_fall.png] glints that run down it, tiles
		HolyPool = 76207600419804, -- [holy_pool.png] its light on the ground
		HolyBand = 130454036929868, -- [holy_band.png] what the blade leaves, tiles along it
		-- The heavy blood strike, made by roblox/models/strikefx/blood_textures.py (out/heavy). While one is 0 blood keeps its older look.
		BloodBand = 98075052209412, -- [blood_band.png] the sheet of liquid the blade drags, tiles along it
		BloodThread = 106151702719691, -- [blood_thread.png] one thread of the leash, tiles
		BloodCoat = 121940704101660, -- [blood_coat.png] what lies over the blade that has drunk
		BloodPool = 76603821849382, -- [blood_pool.png] what gathers on the ground behind them
		-- The nature strike, made by roblox/models/strikefx/nature_textures.py (out/heavy), in their own colours. While one is 0 its strikes are plain white.
		NaturePetal = 132371419188430, -- [nature_petal.png] 4x4 flipbook, painted without colour: one petal as it tumbles
		NaturePetalStream = 118383330415255, -- [nature_petal_stream.png] a wind full of them, tiles along it
		NatureLeaf = 96271235874496, -- [nature_leaf.png] 4x4 flipbook, painted without colour: one leaf as it tumbles
		NatureLeafStream = 114172662639156, -- [nature_leaf_stream.png] a wind full of them, tiles along it
		NatureNeedle = 136502748544664, -- [nature_needle.png] 4x4 flipbook, painted without colour: one pair of needles as it tumbles
		NatureNeedleStream = 110728814405165, -- [nature_needle_stream.png] a wind full of them, tiles along it
		NatureSeed = 109268530361868, -- [nature_seed.png] 4x4 flipbook, painted without colour: one winged seed as it tumbles
		NatureSeedStream = 103164725997987, -- [nature_seed_stream.png] a wind full of them, tiles along it
		NatureBloom = 70632045535660, -- [nature_bloom.png] 4x4 flipbook, painted without colour: one snow blossom as it tumbles
		NatureBloomStream = 79156017470497, -- [nature_bloom_stream.png] a wind full of them, tiles along it
		-- The death strike, made by roblox/models/strikefx/death_textures.py (out/heavy). While one is 0 its strikes are plain white.
		DeathBand = 120860507607736, -- [death_band.png] a cut out of the world, tiles along it
		DeathBound = 79753232482503, -- [death_bound.png] a ruled line that loses its order towards the foot
		DeathRot = 136380682900618, -- [death_rot.png] black that breaks up what it lies on, tiles
		DeathShred = 85404759300709, -- [death_shred.png] 4x4 flipbook: a piece that is less and less
		DeathFlash = 82910394877283, -- [death_flash.png] the one light at the end
		-- The plain strike, made by roblox/models/strikefx/plain_textures.py (out/heavy). While one is 0 the white ribbon of StrikeFX is drawn.
		PlainBand = 117686340037700, -- [plain_band.png] the cut, tiles along it
		PlainLine = 123108601496479, -- [plain_line.png] half of the line that snaps
		PlainGrass = 103206772103760, -- [plain_grass.png] a torn blade of grass
		PlainArc = 109789061207039, -- [plain_arc.png] the cut that flies on
		-- The force strike, made by roblox/models/strikefx/force_textures.py (out/heavy). While one is 0 its strikes are plain white.
		ForceCap = 73419936370335, -- [force_cap.png] the front of the weight, seen from the side
		ForceRing = 94650880910290, -- [force_ring.png] the shock that runs out over the ground
		ForceCrater = 137382628199729, -- [force_crater.png] ground that has given way, its cracks
		-- The ash strike, made by roblox/models/strikefx/ash_textures.py (out/heavy). While one is 0 its strikes are plain white.
		AshInk = 132396660765576, -- [ash_ink.png] a strand of colour that leaves a body, white so it takes any colour
		AshFlake = 128174427650868, -- [ash_flake.png] 4x4 flipbook: a burnt flake that curls as it falls
		AshGround = 103083005559694, -- [ash_ground.png] ash that lies on the ground
		AshBand = 86363279345508, -- [ash_band.png] the cut, tiles along it
		-- Amaria's corruption strike, made by roblox/models/strikefx/corruption_textures.py (out/heavy). While one is 0 its strikes are plain white.
		WishSheet = 133629200583564, -- [wish_sheet.png] a swing that stays: pale linen with straight wine lines, tiles along it
		WishLine = 139305018399674, -- [wish_line.png] one of the lines on a body
		WishPluck = 87421626779939, -- [wish_pluck.png] the same line while it swings like a string
		WishGround = 77120159406270, -- [wish_ground.png] torn pieces of lines on the ground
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
		Known = 8, -- the same where the animation is known: then it is a blow for sure, only a slow one (a dagger pushed in from close by)
		More = 0.3, -- and, where the animation is known, a further round this share of the move's fastest frame
		Faster = 1.25, -- what comes before the blow and is this much faster than it is the wind-up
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
		Chest = 0.8, Least = 1.5, -- studs before the middle of the one who thrusts where it begins; the shortest it can be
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
		Order = { "fire", "storm", "sea", "holy", "blood", "nature", "death", "force", "ash", "corruption" },
		Far = 60, -- studs from the camera beyond which only the cut is drawn, in the school's colour
		-- how big a strike is, by the weapon in the hand (its attribute "Weapon"): a dagger never throws a greatsword's wave. A weapon that
		-- is not here has the full size. What it scales in a row is that row's Fits; what a row throws as particles follows by itself.
		WeaponSize = {
			Fists = 0.7, Dagger = 0.7, Karambit = 0.7, Kali = 0.75, TwinBlades = 0.75, Gladius = 0.8,
			Rapier = 0.85, Sabre = 0.87, Katana = 0.87, Sword = 0.87, Mace = 0.87, VikingAxe = 0.87, Bo = 0.9, Longsword = 0.93,
			Doubletide = 0.9, Drakespine = 0.93,
		} :: { [string]: number },
		-- and what shape it has (owner's critic, Jan 1: weight from shape, not only from size): "point" drives one narrow stream straight through,
		-- "thin" is wide, slim and quick, "blunt" is short, broad and low and the ground answers. A row's Forms say by how much its numbers change.
		WeaponForm = {
			Rapier = "point", Spear = "point", Qiang = "point", Hoplite = "point", Sabre = "thin", Karambit = "thin",
			Mace = "blunt", Greataxe = "blunt", Battleaxe = "blunt", VikingAxe = "blunt",
			Gatekey = "point", Bellbreaker = "blunt",
		} :: { [string]: string },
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
			-- the newer schools have only their heavy look (StrikeComboData): until its pictures are uploaded their strikes are plain white
			nature = { Name = "Nature", New = true },
			death = { Name = "Death", New = true },
			force = { Name = "Force", New = true },
			ash = { Name = "Ash", New = true },
			corruption = { Name = "Corruption", New = true },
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

-- The heavy blood strike is the approved one with a leash: whatever its row does not say, the approved row says.
for key, value in (StrikeData.Schools.Rows :: any).blood do
	if ComboRows.bloodHeavy[key] == nil then ComboRows.bloodHeavy[key] = value end
end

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
local StrikeCritical = require((script.Parent :: Instance):WaitForChild("StrikeCritical")) :: any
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
	row: any, -- fitted to the weapon
	base: any, -- the same row as it stands in the data
	body: Model,
	strength: number,
	points: { Vector3 }, -- the blade's path, at row.Along
	last: Vector3?,
	velocity: Vector3,
	travelled: number, pace: number?,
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
local WARM = { "StrikeCut", "FireStrikeFlame", "StrikeGlow", "StormStrikeBolt", "SeaStrikeWater", "SeaStrikeFoam", "SeaStrikeDrop", "HolyStrikeShaft", "BloodStrikeSplash", "Starburst", "Core", "Spark", "Dust", "FireStrikeLickA", "FireStrikeLickB", "FireStrikeGround", "SeaStrikeSkin", "HolyStrikeWedge", "HolyStrikeStar", "BreathFrostCloud", "StormBoltA", "StormBoltB", "StormBoltC", "StormArcA", "StormMark", "StormCutCloud", "StormCutVeins", "StormScorch", "StormChar", "StormRing", "StormBurst", "StormSmoke", "FireTongue", "FireBlade", "FireEdge", "FireWake", "FireEaten", "FireDry", "FirePillar", "SeaTorn", "SeaJet", "SeaMist", "SeaBand", "HolyChain", "HolyCuff", "HolyShaft", "HolyFall", "HolyPool", "HolyBand", "BloodBand", "BloodThread", "BloodCoat", "BloodPool", "NaturePetal", "NaturePetalStream", "NatureLeaf", "NatureLeafStream", "NatureNeedle", "NatureNeedleStream", "NatureSeed", "NatureSeedStream", "NatureBloom", "NatureBloomStream", "DeathBand", "DeathBound", "DeathRot", "DeathShred", "DeathFlash", "PlainBand", "PlainLine", "PlainGrass", "PlainArc", "ForceCap", "ForceRing", "ForceCrater", "WishSheet", "WishLine", "WishPluck", "WishGround", "AshInk", "AshFlake", "AshGround", "AshBand" }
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
end, 240)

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
	size *= row.Fit or 1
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
type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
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
		local away = (info.away or if from then root.Position - from.Position else root.CFrame.LookVector) * Vector3.new(1, 0, 1)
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
		-- row.Cling: what was thrown stops in the air and lays itself on the side of the body it came out of; the body carries it from then on
		local C = row.Cling
		local outward = root.CFrame:VectorToObjectSpace(away)
		local spot = if C then Vector3.new(lerp(-1, 1, (turnOf * 0.382) % 1) * C.Spread, lerp(C.High[1], C.High[2], (turnOf * 0.618) % 1), 0) else Vector3.zero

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
				local held = if C then smooth(C.From, C.From + C.Takes, age) else 0
				local torso = if held > 0 then splash.target:FindFirstChild("UpperTorso") or rootOf(splash.target) else nil -- the torso leans, the root does not
				local carrier = if torso and torso:IsA("BasePart") then torso else nil
				if not carrier then held = 0 end
				local side_, out_ = Vector3.xAxis, away
				if carrier then
					out_ = carrier.CFrame:VectorToWorldSpace(outward)
					side_ = UP:Cross(out_)
					side_ = if side_.Magnitude > 1e-3 then side_.Unit else Vector3.xAxis
				end
				for k, joint in joints do
					local w, rest = joint.at, joint.rest
					local p = start + (away * rest.X + up * rest.Y + cut * rest.Z) * (size * thrown * creep) + UP * ((row.Lift * rest.X + 0.5 * w * w) * size * thrown)
					local r = t * row.SwayRate + joint.finger * 2.4
					p += Vector3.new(math.sin(r - w * 2.2), 1.2 * math.sin(r * 0.85 - w * 3 + 1), math.sin(r * 1.1 - w * 2 + 4)) * (flow * (0.2 + 0.8 * w) * (1 - 0.85 * held))
					if carrier then
						-- its fingers spread over their back, the ends hang and grow longer
						local angle = joint.finger * 2.4 + joint.seed * 0.05
						local long = C.Long * (0.7 + 0.3 * math.sin(joint.finger * 5.1)) * w * size
						local down = (C.Hangs + C.Runs * math.min(age, 3)) * w * w
						local lies = carrier.Position + side_ * (spot.X + math.cos(angle) * long) + UP * (spot.Y + math.sin(angle) * long * 0.9 - down) + out_ * (C.Off + 0.16 * math.sin(r * 1.3 + w * 3) * w)
						p = p:Lerp(lies, held)
					end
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
				if carrier then
					for _, skin in skins do skin.part.CFrame = CFrame.new(carrier.Position + UP) end -- the engine culls it by its part
				end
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
local quiet: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- until when a critical's blows stay plain white

local function schoolOf(body: Model?): any
	local id = body and body:GetAttribute(DATA.Attribute)
	if type(id) ~= "string" then
		local plain = COMBO.plainHeavy
		return if (workspace:GetAttribute(DATA.LookAttribute) or DATA.Look) == "heavy" and StrikeCombos.ready(plain) then plain else nil
	end
	local look = workspace:GetAttribute(DATA.LookAttribute) or (if DATA.Waiting[id] then "classic" else DATA.Look)
	local heavy, combo = COMBO[id .. "Heavy"], COMBO[id]
	if heavy and look == "heavy" and StrikeCombos.ready(heavy) then return heavy end
	if combo and look ~= "classic" and StrikeCombos.ready(combo) then return combo end
	local row = ROWS[id]
	return if row and row.New then nil else row
end

-- What a body's blows are drawn as right now: its school, or plain white until a critical breaks out.
function StrikeSchools.rowOf(body: Model?): any
	local row = schoolOf(body)
	local still = body and quiet[body]
	return if row and still and os.clock() < still and row.Name ~= "Plain" and StrikeCombos.ready(COMBO.plainHeavy) then COMBO.plainHeavy else row
end

-- Copies `at` along one path of names and multiplies what lies at its end by k; a list on the way means every one in it.
local function grown(at: any, path: { string }, i: number, k: number): any
	if type(at) == "number" then return at * k end
	if type(at) ~= "table" then return at end
	local name = path[i]
	local copy = table.clone(at)
	if name and at[name] ~= nil then
		copy[name] = grown(at[name], path, i + 1, k)
	elseif not name or #at > 0 then
		for key, value in at do copy[key] = grown(value, path, i, k) end
	end
	return copy
end

-- The row at the size and in the form of the weapon in the hand, made once for each pair. Fits = "Group.Name", or { "Group.Name", power };
-- Forms = { thin = { ["Group.Name"] = times } }.
local fits: { [any]: { [string]: any } } = {}
local function fitted(row: any, body: Model?): any
	local held = body and body:GetAttribute("Weapon")
	local size = if type(held) == "string" then DATA.WeaponSize[held] or 1 else 1
	local form = if type(held) == "string" then DATA.WeaponForm[held] else nil
	local forms = if form and row.Forms then row.Forms[form] else nil
	if (size == 1 or not row.Fits) and not forms then return row end
	local key = `{size}{form}`
	local made = fits[row]
	if not made then
		made = {}
		fits[row] = made
	end
	local own = made[key]
	if not own then
		own = table.clone(row)
		for _, fit in row.Fits or {} do
			local path, power = if type(fit) == "table" then fit[1] else fit, if type(fit) == "table" then fit[2] else 1
			own = grown(own, string.split(path, "."), 1, size ^ power)
		end
		for path, times in forms or {} do own = grown(own, string.split(path, "."), 1, times) end
		own.Fit, own.Form = size, form
		made[key] = own
	end
	return own
end

-- A swing starts. Plain strikes get a record too: the flash gate counts one flash per swing.
function StrikeSchools.begin(body: Model?, strength: number, tip: Vector3): Swing?
	if not body then return nil end
	local base = StrikeSchools.rowOf(body)
	local row = base and fitted(base, body)
	local swing: Swing = {
		row = row, base = base, body = body, strength = strength, points = {}, last = nil, velocity = Vector3.zero, travelled = 0,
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

-- A swing is being wound up. startup: for a critical hit, seconds until the blow starts to move; nil for any other.
function StrikeSchools.tell(attacker: Model, startup: number?)
	quiet[attacker] = if startup then os.clock() + startup + COMBO.critical.Quiet else nil
	if not startup then return end
	local root = rootOf(attacker)
	if root and near(root.Position) then StrikeCritical.tell(attacker, schoolOf(attacker), startup) end
end

-- A strike landed. critical: which blow of a critical it was and the seconds the blow stands still. First: true when StrikeFX must leave the plain blood drops out (magic never draws them; blood does only while
-- its meshes are missing). Second: true when the school has its own mark for the hit, so no star is drawn.
function StrikeSchools.hit(attacker: Model?, target: Model, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, critical: { blow: string, stop: number }?): (boolean, boolean)
	local last = critical ~= nil and critical.blow == "last"
	local row = if last then schoolOf(attacker) else StrikeSchools.rowOf(attacker)
	if not row or not near(position) then return false, false end
	local s = attacker and swings[attacker]
	if s and (s.base ~= row or (s.done and os.clock() - s.ended > DATA.Remember)) then s = nil end
	local element = elements[row.Element]
	if element.hit then
		local own = fitted(row, attacker)
		local info = { target = target, attacker = attacker, position = position, blow = blow, strength = strength, finisher = finisher, bright = bright, critical = last }
		if critical and last then
			info.strength = 1
			local held = attacker and attacker:GetAttribute("Weapon")
			local form, size = if type(held) == "string" then DATA.WeaponForm[held] else nil, if type(held) == "string" then DATA.WeaponSize[held] or 1 else 1
			StrikeCritical.breathe(own, info, form, size, critical.stop, function()
				if attacker then quiet[attacker] = nil end
				element.hit(s, own, info)
			end)
		else
			if critical then info.strength = COMBO.critical.First end
			element.hit(s, own, info)
		end
	end
	return not row.KeepsBlood and (not row.Shapes or shapeOf(row.Shapes[1]) ~= nil), row.OwnHit == true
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
local Critical = require((script.Parent :: Instance):WaitForChild("StrikeCritical")) :: any
local Guard = require((script.Parent :: Instance):WaitForChild("StrikeGuard")) :: any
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
type Sampling = { trail: Trail, a0: Attachment, a1: Attachment, root: BasePart?, path: Path, tips: { Vector3 }, bases: { Vector3 }, fed: number, frame: number?, held: number?, stopped: boolean?, seen: { frame: number, tip: Vector3, base: Vector3 }?, body: Model?, life: number, colours: Colours, ribbon: Ribbon?, school: Schools.Swing? }
type Ribbon = { body: { Beam }, rim: { Beam }, inner: { Attachment }, outer: { Attachment }, edge: { Attachment }, grain: number } -- grain = where a burning cut opens first
type Swing = { tip: Vector3, base: Vector3, dir: Vector3?, thrust: boolean, at: number }
type Colours = { body: Color3, rim: Color3, cut: any } -- cut = the school's Cut table, nil for a plain strike
type Slot = { hit: Attachment, ground: Attachment, emitters: { [string]: ParticleEmitter } }

local player = Players.LocalPlayer
local effects: { Effect } = {}
local sampling: { [Trail]: Sampling } = {}
local answered: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- whose last cut was parried, blocked or broke a guard: what is left of it goes at once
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
local function layGust(ribbon: Ribbon, tip: Vector3, along: Vector3, strength: number, colours: Colours, u: number, root: BasePart?)
	local G = CFG.Gust
	local length = lerp(G.Length[1], G.Length[2], strength)
	local front = tip + along * G.Ahead
	local full = length
	-- it begins before the chest of the one who thrusts: a short blade has a short gust, never one out behind their back
	if root then length = math.clamp((front - root.Position):Dot(along) - G.Chest, G.Least, length) end
	local width = lerp(G.Width[1], G.Width[2], strength) * (0.5 + 0.5 * length / full) * (1 - 0.5 * u)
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
-- turned back; a whirl round the body keeps its circle. after = the step from which that moment counts: a wind-up can be faster than its blow. Returns its first and last sample (nil while nothing fast has happened), whether the cut is over, and how level it is.
local function cutOf(tips: { Vector3 }, bases: { Vector3 }, speeds: { number }, least: number, after: number?): (number?, number?, boolean, number)
	local since = math.min(after or 1, #speeds)
	local peak = if #speeds > 0 then math.max(table.unpack(speeds, since)) else 0
	if peak < (if after or least > 0 then math.max(CUT.Known, least) else CUT.Speed) then return nil, nil, false, 0 end
	-- the middle of its fastest frame, which can hold several steps
	local from = since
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
			if side < 0 and speeds[at - 1] > peak * CUT.Faster then
				-- faster than the blow: still the wind-up, and the cut begins where that had slowed down
				while at < fastest and speeds[at + 1] < speeds[at] do at += 1 end
				break
			end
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
-- tips, bases = the blade at every CUT.Fine-th of a frame; after = the point from which its fastest moment is looked for.
local function beginOf(tips: { Vector3 }, bases: { Vector3 }, after: number?): (number, number)
	local speeds = {}
	for i = 2, #tips do speeds[i - 1] = (tips[i] - tips[i - 1]).Magnitude * CUT.Fine * 60 end
	local first = cutOf(tips, bases, speeds, 0, after)
	return first or after or 1, math.max(table.unpack(speeds, math.min(after or 1, #speeds))) / 60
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
			if s.body and answered[s.body] then return false end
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
			if s.body and answered[s.body] then return false end
			local u = (now - t0) / CFG.Gust.Seconds
			if u >= 1 then return false end
			layGust(ribbon, tip + way * (CFG.Gust.Travel * u), way, strength, s.colours, u, s.root)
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
	if body then answered[body] = nil end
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
local function flash(target: Model, colour: Color3, alpha: number?, holds: number?, rim: Color3?, edge: number?)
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
	local peak = alpha or 1 - (if Schools.reduced() then F.Reduced else F.Alpha)
	local stays = F.In + (holds or 0)
	light.FillTransparency, light.OutlineTransparency = 1, 1
	if rim then light.OutlineColor = rim end
	light.Adornee = target
	light.Parent = fxFolder()
	local t0 = os.clock()
	run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= stays + F.Out or not target.Parent then return false end
			local a = if t < F.In then t / F.In elseif t < stays then 1 else 1 - (t - stays) / F.Out
			light.FillTransparency = 1 - peak * a
			if rim then light.OutlineTransparency = 1 - (edge or 1) * a end
			return true
		end,
		done = function()
			light.Adornee = nil
			light.FillTransparency, light.OutlineTransparency = 1, 1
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
local function contact(target: Model, attacker: Model?, region: string?, kind: string, critical: { blow: string, stop: number }?): boolean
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
	local ownBlood, ownHit = Schools.hit(attacker, target, position, blow, strength, finisher, bright, critical)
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
	if critical and critical.blow == "last" then
		local dark, alpha, rim, edge = Critical.still()
		flash(target, dark, alpha, critical.stop, rim, edge)
	else
		flash(target, colours.rim)
	end
	if attacker and not (school and school.NoLines) then speedLines(attacker, strength, colours.rim) end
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
	local blow = if by then Critical.blowOf(by:GetAttribute("Weapon"), info) else nil
	local critical = if blow then { blow = blow, stop = (tonumber(info.stop) or 0) / 60 } else nil -- hit-stops are counted in frames of 60 a second
	if not contact(target, by, where, kind, critical) then StrikeFX.blood(target, by, where, kind) end
	if finisher == true or (reaction and CRACK.Reactions[reaction]) then
		watchThrow(target, by, if finisher == true then "knockdown" else reaction)
	end
end

local BREAKER = 12 -- studs: a blade farther off did not break this guard
local DEFENCE: { [any]: boolean } = { Parry = true, Blocked = true, GuardBreak = true, Dodged = true, Dash = true }
-- The server's word that a blow was answered: (who answered, who struck, heavy), only the broken one for "GuardBreak".
local function onDefence(event: string, body: any, by: any, heavy: any)
	local function model(v: any): Model?
		return if typeof(v) == "Instance" and v:IsA("Model") and v.Parent then v else nil
	end
	local one, other = model(body), model(by)
	local root = one and one:FindFirstChild("HumanoidRootPart")
	if not one or not root or tooFar((root :: BasePart).Position) then return end
	-- the cut ends where it was answered: nothing of it goes on through the one who held it
	if event == "GuardBreak" then
		-- the server names only the one who was broken: it was the one whose blade is on its way at them
		local best = BREAKER
		for _, s in sampling do
			local far = if s.root and s.body ~= one then (s.root.Position - (root :: BasePart).Position).Magnitude else math.huge
			if far < best then best, other = far, s.body end
		end
	end
	if other and event ~= "Dodged" and event ~= "Dash" then
		answered[other] = true
		for _, s in sampling do
			if s.body ~= other then continue end
			s.stopped, s.path.over = true, true
			if s.ribbon then giveRibbon(s.ribbon) end
			s.ribbon = nil
			if s.school then s.school.halted, s.school.quick = true, Guard.quick() end
		end
	end
	if event == "Parry" then
		Guard.parry(one, other)
	elseif event == "Dash" then
		Guard.step(one)
	elseif event == "Blocked" then
		Guard.block(one, other, heavy == true)
	elseif event == "GuardBreak" then
		Guard.broke(one, other)
	else
		if other then
			for _, s in sampling do
				if s.body == other and s.school then s.school.faint = Guard.faint() end
			end
		end
		Guard.dodge(one)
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
	local clip, from, to, strikes = swingWay.clip(body)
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
		local first, peak = beginOf(tips, bases, if strikes then math.max(1, math.floor((strikes - from) * CUT.Fine) + 1) else nil)
		known = { frame = from + (first - 1) / CUT.Fine, peak = peak }
		begins[clip] = known
	end
	return known
end

-- One more frame of a swing: follows the blade, and draws the part of its way that cuts.
local function sample(s: Sampling, now: number, dt: number)
	if s.stopped then return hideTrail(s.trail) end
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
		local top = math.max(if begin then begin.peak * 60 else 0, 1e-3, table.unpack(path.speeds, first, last - 1)) -- the cut's top speed, known beforehand where the animation is
		for i = math.max(first, s.fed + 1), last do
			local before = path.tips[i - 1]
			local studs = if before then (path.tips[i] - before).Magnitude else 0
			way += studs
			seconds += if before then studs / math.max(path.speeds[i - 1], 1e-3) else dt
			if way >= CUT.Way or i == last or i == first then
				school.pace = math.clamp((path.speeds[i - 1] or 0) / top, 0, 1)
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
			layGust(ribbon, s.tips[#s.tips], way, strengthOf(s.life), s.colours, u, s.root)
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
	Guard.install(Schools.lend(), flash)
	stepConnection = RunService.Heartbeat:Connect(step)
	-- Arrivals (smoothness thread) hands over new trails only; without it every object that streams in would be looked at
	local arrivals = game:GetService("ReplicatedStorage"):FindFirstChild("Arrivals")
	table.insert(connections, if arrivals then (require(arrivals) :: any).now("Trail", hookTrail) else workspace.DescendantAdded:Connect(hookTrail))
	for _, other in Players:GetPlayers() do
		if other.Character then
			for _, inst in other.Character:GetDescendants() do hookTrail(inst) end
		end
	end
	local remote = ReplicatedStorage:WaitForChild("CombatRemote", 30)
	if remote and remote:IsA("RemoteEvent") then
		table.insert(connections, remote.OnClientEvent:Connect(function(event: any, ...: any)
			if event == "Hit" then
				onHit(...)
			elseif event == "Swing" then
				local body, _, _, _, startup, _, info = ...
				if typeof(body) == "Instance" and body:IsA("Model") then Schools.tell(body, if type(info) == "table" and info.slot == "Skill" and type(startup) == "number" then startup else nil) end
			elseif DEFENCE[event] and Guard.on() then
				onDefence(event, ...)
			end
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
	Guard.stop()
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
]=], [=[
-- Sword strikes (owner, Dec 21-22: plain white, with a look per school of magic). Effects only, never UI.
UI.Strike = {
	Cut = hex("#FFFFFF"), -- the plain strike
	FireDeep = hex("#801405"), Fire = hex("#F25210"), FireHot = hex("#FFAE40"), FireCore = hex("#FFEBBF"),
	Storm = hex("#B8B4E8"), StormGlow = hex("#9985FF"), StormCore = hex("#F7F5FF"), StormLight = hex("#7A55FF"),
	SeaDeep = hex("#1A476B"), Sea = hex("#3D8AAD"), SeaPale = hex("#9ED6E6"), SeaFoam = hex("#F0F7F5"), SeaShade = hex("#9DBDCB"),
	Frost = hex("#8CC4DC"), FrostPale = hex("#DCF0F7"), -- a creature's cold breath and its ice
	Holy = UI.Color.CastGold, HolyLight = hex("#FFA63D"), HolyCore = hex("#FFF0CC"), -- the light it throws (orange, or grass turns olive), the hot middle
	Leaf = hex("#57A05C"), LeafPale = hex("#D8F0DC"), Soil = hex("#6B5236"), Petal = hex("#FFD9E3"), PetalDeep = hex("#F5A9C0"), -- nature: petals over a meadow
	-- what the nature strike throws, by place and season: three colours each
	NatureCherry = { hex("#F7B2C8"), hex("#FFE1EA"), hex("#E98BAC") },
	NatureWild = { hex("#FFF3D6"), hex("#B9A6F2"), hex("#FFD35C") },
	NatureHeather = { hex("#B07CC6"), hex("#D9B4E2"), hex("#8C5FAE") },
	NatureGreen = { hex("#8CC152"), hex("#C7E58A"), hex("#5E9E48") },
	NatureDeep = { hex("#4F8A45"), hex("#7DB05A"), hex("#356B3C") },
	NatureGold = { hex("#F0B540"), hex("#FFD977"), hex("#D98E2B") },
	NatureCopper = { hex("#D9813A"), hex("#F0A95A"), hex("#A85A2C") },
	NaturePine = { hex("#5C9468"), hex("#8DBB86"), hex("#3F7354") },
	NatureFrost = { hex("#CFE6F2"), hex("#FFFFFF"), hex("#9CC4DC") },
	NatureDown = { hex("#FFFFFF"), hex("#E9EEE4"), hex("#D3DDD0") },
	NatureStraw = { hex("#EAD9A0"), hex("#FFF2C9"), hex("#C9AF6A") },
	NatureSnow = { hex("#FFFFFF"), hex("#E4F0FA"), hex("#F6E3EC") },
	Death = hex("#5A3BFF"), DeathPale = hex("#E4DEFF"), DeathDark = hex("#08050F"), -- death: black, and an edge like black light
	Grass = hex("#98A652"), -- blades a blow tears up
	Force = hex("#EFEDE7"), ForceEarth = hex("#836B50"), ForceDeep = hex("#3A2C20"), -- force: no colour of its own, only bent air and broken ground
	Ash = hex("#A7A29A"), AshPale = hex("#D8D3CA"), AshDark = hex("#4C4845"), -- ash: grey, warm, dead
	Wish = hex("#EEE4D6"), WishDim = hex("#A89A90"), WishHollow = hex("#130C0F"), WishInk = hex("#3A0816"), -- Amaria: pale linen, the same while it holds its breath, what is inside (nothing), her lines
	Blood = hex("#1A0710"), BloodEdge = hex("#7C1F5E"), BloodGlow = hex("#4A1A66"), -- near-black with a faint glow (owner's pick, Dec 22); never red
}
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
-- [ElysiumStrikes] draws your sword]=], [=[
-- [ElysiumWish] which wish of Amaria's the corruption strikes grant, for everyone in this place
handlers.StrikeWish = function(_, wish)
	local found, data = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("StrikeComboData")) end)
	local row = if found and type(data) == "table" then data.corruptionHeavy else nil
	if not row or not table.find(row.Wishes, wish) then return { ok = false, msg = "Unknown wish." } end
	workspace:SetAttribute(row.Attribute, wish)
	return { ok = true, msg = "Corruption grants: " .. wish .. "." }
end

-- [ElysiumStrikes] draws your sword]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
			row(tl, who.name, nil, who.caption, buttons, 37 + i)
		end
	end
]=], [=[
			row(tl, who.name, nil, who.caption, buttons, 37 + i)
		end
	end
	-- [ElysiumWish] which wish of Amaria's the corruption strikes grant (StrikeComboData.corruptionHeavy)
	local okRows, rows = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("StrikeComboData")) end)
	if okRows and type(rows) == "table" and rows.corruptionHeavy then
		local buttons = {}
		for _, wish in ipairs(rows.corruptionHeavy.Wishes) do
			table.insert(buttons, { text = wish, width = 62, onClick = function() call("StrikeWish", wish) end })
		end
		row(tl, "Corruption's wish", nil, "WHAT THE THIRD LINE GRANTS, FOR EVERYONE", buttons, 40)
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

