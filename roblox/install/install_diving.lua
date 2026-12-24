-- Elysium: Diving installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[DivingInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.Diving', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the folder of the diving system; requiring it gives the tables other systems read.
-- Dependencies: its children DiveConfig, DiveItems, DiveSites.
-- Public: .Config, .Items, .Sites.
return { Config = require(script:WaitForChild("DiveConfig")), Items = require(script:WaitForChild("DiveItems")), Sites = require(script:WaitForChild("DiveSites")) }
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number of swimming and diving: breath, cold, pressure, weight, strokes, light, gear (data only).
-- Dependencies: none (plain numbers, so server, client and the offline tests read the same table).
-- Public: the table below. Lengths in studs, times in seconds, speeds in studs/s. Colours are in ElysiumTheme.Dive.

local Config = {}

-- Four waters, by depth under the still water. from = where it begins; sight = how far you see at noon; clear = share of it before the water begins to thicken; light = share of daylight left; eyes = the faint light by which eyes used to the dark still make out shapes.
Config.Bands = {
	{ id = "green", name = "The Green", from = 0, sight = 180, clear = 0.07, light = 1, eyes = 0 },
	{ id = "blue", name = "The Blue", from = 30, sight = 135, clear = 0.07, light = 0.62, eyes = 0.1 },
	{ id = "dim", name = "The Dim", from = 90, sight = 105, clear = 0.1, light = 0.26, eyes = 0.45 },
	{ id = "black", name = "The Black", from = 160, sight = 85, clear = 0.16, light = 0.05, eyes = 0.9 },
}

Config.Breath = {
	Full = 55, PerVigor = 0.6, Most = 110, -- seconds with quiet lungs
	Refill = 4.5, RefillByShip = 3, -- seconds from empty to full with the head in the air
	Idle = 0.75, Swim = 1, Strong = 2.1, -- how fast it runs, by what the body does
	Kick = 3.5, -- one burst of speed costs this many seconds
	Tumbled = 9, Struck = 5, -- a breaking wave, a bite or a blow
	Low = 0.3, Last = 0.12, -- shares at which the diver is warned
	Turn = { Share = 1.25, Spare = 4, Health = 0.3 }, -- told to turn back while there is still this much more than the way up needs, and so many seconds besides; and while the deep has left at least this share of health
	Drown = 0.09, -- share of full health lost each second with no breath left
}

-- A body can go this deep. Past it the chest is squeezed: breath runs faster, then it hurts.
Config.Pressure = { Limit = 70, Breath = 28, HurtFrom = 45, Hurt = 0.035 } -- every Breath studs too deep double the use of breath

-- Cold climbs from 0 to 1. Seconds from warm to frozen at the surface by day; deeper and by night it goes faster.
Config.Cold = {
	Seconds = { orchard = 420, storm = 260, north = 110, reefs = 900, south = 320, cradle = 380, bay = 700 },
	Depth = 110, Night = 1.35, -- twice as fast this deep
	Warm = 70, -- seconds on land from frozen to warm
	Numb = 0.55, NumbBreath = 0.7, NumbSpeed = 0.82, -- from here on lungs and arms are weaker, fully so at 1
	Hurt = 0.012,
}

-- What a body weighs in the water. Close to the surface it rises, deeper it sinks, as every free diver knows.
Config.Weight = {
	Rise = 6, Even = 38, Sink = 2.2, -- drift up at the surface, none at Even, down below it
	ArmourFrom = 20, ArmourFull = 40, Armour = 11, -- GearArmor as AnimConfig.Loco.Load reads it: full plate pulls down this fast
	PackFrom = 0.5, Pack = 9, -- share of the carry limit at which the pack begins to pull, and how hard a full one does
	Slow = 0.4, -- share of speed a fully laden body loses
	Stone = 21, -- with a diving stone in the arms
}

Config.Move = {
	Enter = 4.2, Leave = 3.4, -- depth at which feet lose the ground, and find it again (as SeaConfig.Swim)
	Float = 1.1, FloatBreast = 0.65, FloatLying = 0.3, -- the middle rides this far under the surface: upright, in the breaststroke, lying in the crawl
	Gulp = 0.6, -- a mouth less far under than this still gets its breath between the strokes
	Head = 1.7, -- the mouth is this far above the middle of the root
	Surface = 13, Crawl = 19, Under = 14, Strong = 21, Kick = 31, KickEvery = 1.1,
	Thrust = 3.4, Drag = 1.15, -- how fast the speed follows, with and without a stroke: letting go means gliding
	Pulse = 0.38, -- how much of the speed comes and goes with each stroke
	RideMost = 45, -- the swell lifts and lowers a swimmer no faster than this
	Pull = 6, Plunge = 16, -- spring to the surface; first push of a duck dive
	FastMost = 24, FastIdle = 3, Brake = 12, -- a plunge is braked down to these speeds
	Belly = 1.9, -- the middle of the body stays this far off the ground
	Leap = 15, LeapMost = 34, LeapUp = 1.25, -- rising faster than this out of the water becomes a leap
	Take = { Hand = 1, Front = 0.9, Back = { 2.3, 2.8 }, Up = { 1.7, 2.6 }, Lie = { 1.0, 0.75 }, Side = 0.7, Near = 6, Brake = 0.45, Lift = 0.7, Hold = 1 }, -- lifting a find, always from the same arm's length, so that only a hand goes near it: Hand = where it is held above its foot unless DiveSites.Kinds says otherwise; Front = radians from straight before its opening; Brake = seconds it looks ahead so as not to drift into it; how far the middle of the body stays behind and above it and how it lies (from upright, radians), at the find and with it held up; Side = the right hand, not the head, is over it; Near = where it slows down; Lift, Hold = seconds
	Turn = 7, TurnTop = 9, -- how fast the body follows where it is going
	Current = 1, CurrentFades = 50, CurrentLeast = 0.12, -- the sea's stream weakens with depth
	Cycle = { tread = 0.62, breast = 0.72, crawl = 1.02, under = 0.7, strong = 1.15 }, -- strokes a second
}

-- A crest that stands over a swimmer at the surface rolls them under. Below Under it only passes overhead.
Config.Wave = { Height = 13, Steep = 0.34, Under = 12, Seconds = 1.7, Down = 15, Push = 24, Again = 5 }

-- Climbing out: onto a deck, a quay, a rock.
Config.Climb = { Reach = 5, High = 11, Seconds = 0.75, ShipSpeed = 12, ShipReach = 14 }

-- The oil lamp burns dark red under water until the oil is gone (sourcebook, Siren's End). What it throws on stone is amber (Theme.Dive.LampCast, the ships' ShipConfig.LampCast): red light on pale stone looks like blood.
Config.Lamp = { Oil = 150, Range = 46, Brightness = 3.2, Seen = 260 } -- seconds a flask lasts; Seen = how far beasts notice it

-- Kit works from the pack; the best of each kind counts.
Config.Kit = {
	DiversHook = { pry = 0.4 }, -- share of the time a sealed thing needs
	SaltDrakeSkins = { press = 60, cold = 0.65 }, -- deeper before it hurts; cold comes slower
	DeepSkins = { press = 125, cold = 0.45 },
}
Config.Use = {
	GooseGrease = { cold = 0.5, seconds = 600 },
	Lungwort = { breath = 25, seconds = 300 }, -- longer breath for a while
	AirBladder = { gives = 20 }, -- seconds of breath, once
}

-- A lift bladder carries a find to the surface, where anyone may take it.
Config.Lift = { Rise = 9, Stays = 420, Most = 40, Reach = 9 }

-- Things to take at a site. They come back with the tide: high water after every second low water.
Config.Finds = { Reach = 9, Hold = 0.6, Slack = 5, Tides = 2 }

-- "I will not take more than is given": this many finds a dive are given. Each one more, and the sea notices.
Config.Given = { Finds = 4, Pull = 1.6, Cold = 1.25 } -- pull down in studs/s and faster cold, for every find past it

-- The reef eel: it waits in its hole, shows itself, then strikes. It flinches from a lamp.
Config.Eel = { Sees = 17, Shows = 0.75, Arrives = 0.2167, Reach = 12.2, Least = 5.5, Wide = 2.4, Bite = 0.11, Again = 7, Drawn = 170, Fine = { [0] = 20, 35, 55, 70 } } -- it warns for Shows seconds, its mouth is there Arrives later; Wide = studs from the line of its strike that are still bitten; Fine = the full mesh is drawn nearer than this, by quality level

-- Finds and beasts exist while a diver is this near the edge of a site, and Quiet seconds longer.
Config.Awake = { Reach = 260, Quiet = 60 }

-- Places a leviathan holds. Answered, she lets that crew pass; slain, the place stands open for everybody.
Config.Guard = { Pass = 7200, Open = 2400, Told = 20 } -- seconds; Told = seconds between warnings

-- Names given back need water this deep.
Config.Names = { Depth = 30 }

-- Blows under water are slower; nobody fights while keeping their head up.
Config.Fight = { Rate = 0.72, Rise = 11, Tip = 1.1, Speed = 0.45, After = 0.35 } -- a blow: how quickly the body comes upright for it, how far it tips after the look (radians), what is left of the stroke, how long it stays so

-- What a drowned body carried sinks no farther than this below it.
Config.Loot = { Sinks = 60 }

-- The server's step and what a client may claim.
Config.Net = { Step = 0.2, Tell = 0.5, Burst = 6, PerSecond = 4, Pack = 2, Ashore = 2.5, NearShip = 80, LeapSpeed = 21, Leapt = 4 } -- Pack = seconds between looks into the pack; Ashore = seconds dry before a dive is over; whoever climbed at LeapSpeed at most Leapt seconds before the water meant to go in

-- Underwater look by quality level 0..3: motes, light shafts, bubbles a second.
Config.Look = {
	Motes = { [0] = 0, 14, 30, 46 }, Shafts = { [0] = 0, 2, 4, 6 }, Bubbles = { [0] = 3, 6, 10, 14 },
	EyesRange = 60, EyesNight = 0.35, -- how far that faint light reaches; how much of it is added by night in every water
	Range = 320, -- finds, weed and eels are only drawn this near
	LightUpTo = 1, -- quality levels 0 to this one stand the light version of a place (<model>_Low), where there is one
	Fade = 0.35, -- seconds for the eye to change between air and water
}

-- Fish and jellyfish by quality level 0..3. Fish = most pieces in all, Each = in one school (a piece is one mesh of eight fish; Trail = seconds from the first fish of a school to its last), Lights = jellyfish that light their surroundings.
Config.Life = {
	Cell = 84, Range = { [0] = 110, 150, 200, 240 }, Near = 120, Above = 70, -- beyond Near they are moved every fourth frame; Above = the eye may be this high over the sea
	Fish = { [0] = 12, 30, 50, 72 }, Each = { [0] = 8, 16, 28, 40 }, Trail = 5, Jellies = { [0] = 4, 8, 14, 20 }, Lights = { [0] = 0, 1, 3, 5 }, LightRange = 70, Glows = 6, GlowWide = 40, Shine = 0.95, -- Glows = the strongest groups of shining corals, handed to the sea, which paints their light (GlowWide studs) into the water above them
	FootWide = 13, FootDown = 3, FootShine = 0.8, BellHeart = 3.4, -- the sea's bright soft hearts: one low on each group of corals, one in every jellyfish (times its radius)
	Bells = 2, BellWide = 18, BellShine = 0.6, -- so many of the largest jellyfish over a reef carry a light of their own (the sea takes eight from divers)
	Rides = -45, Least = 18, -- what lives above Rides goes down with the tide; with less water than Least over the ground nothing swims there
	Shallow = -20, Deepest = 90, Shy = 15, Push = 11, -- they part before a diver this near, by so much
	Schools = 0.4, SchoolsReef = 0.75, LitSchools = 0.4, Blooms = 0.28, BloomsReef = 0.6, -- shares of the squares
}

-- Turtles, rays and sea bass, by quality level 0..3. One square of Cell studs holds one or none; Sites = what always lives at a dive site.
Config.Beasts = {
	Cell = 230, Share = 0.5, Apart = 90, Range = { [0] = 130, 190, 250, 300 }, Most = { [0] = 1, 3, 5, 7 }, Near = 130, -- Apart = studs from a site's edge without strays; beyond Near they are moved every third frame
	Roof = 38, Foot = 1.06, Above = { 0.62, 0.42 }, Top = 3, -- over a site they keep this high over its floor; share of its radius on which they go round its foot, or above it; the back stays Top under the still water
	Shy = 13, Push = 9, -- they make room for a diver this near, by so much
	Kinds = { -- under = from, to under the surface; over = over the ground; needs = depth of ground; stroke = seconds; glide = share of it spent gliding; wave = how far the front of the wing goes ahead of its back; bob = studs, speed
		turtle = { speed = 4.6, size = { 0.75, 1.15 }, under = { 13, 30 }, needs = 26, clear = 3, stroke = 3.6, strokes = 6, glide = 0.42, bob = { 5, 0.09 }, bank = 0.12 },
		ray = { speed = 6.2, size = { 1, 1.7 }, under = { 18, 46 }, needs = 42, clear = 5, stroke = 5.2, wave = 0.16, bob = { 4, 0.13 }, bank = 0.2 },
		bass = { speed = 3, size = { 0.8, 1.35 }, under = { 20, 40 }, over = { 5, 11 }, needs = 30, clear = 3, stroke = 2.6, bob = { 1.2, 0.21 }, bank = 0.03 },
	},
	Regions = { reefs = { "turtle", "ray", "turtle", "bass" }, orchard = { "bass", "turtle", "ray" }, bay = { "turtle", "bass" }, south = { "ray", "bass" }, cradle = { "bass", "ray" }, storm = { "ray", "bass" } }, -- the north is too cold for all three
	Sites = { street = { "turtle" }, barge = { "bass", "turtle" }, gardens = { "turtle", "ray", "bass", "turtle" }, jaeger = { "bass", "ray" }, press = { "bass", "bass" }, toll = { "ray" }, offering = { "ray", "ray" } },
	Pieces = { -- written by model/life.py: size and middle of every piece as Studio sees it, and the point it turns about
		TurtleBody = { size = Vector3.new(3.785, 1.8, 6.7), middle = Vector3.new(0, 0.4, -0.15), hinge = Vector3.new(0, 0, 0) },
		TurtleFlipper = { size = Vector3.new(3.3, 0.313, 2.59), middle = Vector3.new(2.8, 0.013, -0.325), hinge = Vector3.new(1.2, 0, -1.1) },
		RayBody = { size = Vector3.new(2.5, 0.975, 11.431), middle = Vector3.new(0, 0.132, 2.485), hinge = Vector3.new(0, 0, 0) },
		RayInner = { size = Vector3.new(2.4, 0.48, 3.75), middle = Vector3.new(2.05, 0.06, -0.125), hinge = Vector3.new(0.95, 0, 0) },
		RayOuter = { size = Vector3.new(3.05, 0.176, 2.42), middle = Vector3.new(4.625, 0.052, 0.57), hinge = Vector3.new(3.18, 0.03, 0.3) },
		BassFront = { size = Vector3.new(3.24, 3.781, 4.463), middle = Vector3.new(0, 0.231, -1.432), hinge = Vector3.new(0, 0, 0.2) },
		BassMiddle = { size = Vector3.new(1.82, 3.423, 2.77), middle = Vector3.new(0, 0.208, 0.985), hinge = Vector3.new(0, 0, 0.2) },
		BassTail = { size = Vector3.new(0.92, 2.4, 2.48), middle = Vector3.new(0, 0, 2.94), hinge = Vector3.new(0, 0, 2.1) },
		TurtleFlipperL = { size = Vector3.new(3.3, 0.313, 2.59), middle = Vector3.new(-2.8, 0.013, -0.325), hinge = Vector3.new(-1.2, 0, -1.1) },
		RayInnerL = { size = Vector3.new(2.4, 0.48, 3.75), middle = Vector3.new(-2.05, 0.06, -0.125), hinge = Vector3.new(-0.95, 0, 0) },
		RayOuterL = { size = Vector3.new(3.05, 0.176, 2.42), middle = Vector3.new(-4.625, 0.052, 0.57), hinge = Vector3.new(-3.18, 0.03, 0.3) },
	},
}

return Config
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveRules', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the water does to a body: breath, cold, pressure, weight, the measure of what is given. Pure numbers, no instances.
-- Dependencies: DiveConfig.
-- Public: way(state, env) and pain(state, env) = what the way up costs in breath and in health; new(vigor), step(state, env, dt) -> harm (share of full health lost), band(depth) -> index, share; limit(kit), kit(counts) -> Kit,
--   drift(depth, load, armour, extra) -> studs/s, tumbled(state), struck(state), kick(state) -> boolean, full(state),
--   way(state, env) -> breath the way up to the air costs from here.

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local B, P, C, W = Config.Breath, Config.Pressure, Config.Cold, Config.Weight

export type Kit = { press: number, cold: number, pry: number }
export type Env = {
	under: boolean, -- the mouth is under water
	wet: boolean, -- any of the body is
	depth: number, -- under the still water
	effort: number, -- 0 still, 1 swimming, 2 strong strokes
	region: string, night: boolean, byShip: boolean,
	kit: Kit,
	breath: number, cold: number, press: number, -- the goddess's boons, 1 = unchanged
	extra: number, -- finds taken past what is given
}
export type State = {
	breath: number, vigor: number, cold: number,
	greased: number, wort: number, -- seconds left
	squeezed: number, -- studs too deep
}

local Rules = {}

function Rules.new(vigor: number): State
	return { breath = math.min(B.Most, B.Full + vigor * B.PerVigor), vigor = vigor, cold = 0, greased = 0, wort = 0, squeezed = 0 }
end

local function numb(s: State): number
	return math.clamp((s.cold - C.Numb) / (1 - C.Numb), 0, 1)
end

function Rules.full(s: State): number
	local most = math.min(B.Most, B.Full + s.vigor * B.PerVigor)
	if s.wort > 0 then
		most += Config.Use.Lungwort.breath
	end
	return most * (1 + (C.NumbBreath - 1) * numb(s))
end

function Rules.speed(s: State): number
	return 1 + (C.NumbSpeed - 1) * numb(s)
end

-- Which water this is, and how far into it, 0..1.
function Rules.band(depth: number): (number, number)
	local bands = Config.Bands
	for i = #bands, 1, -1 do
		if depth >= bands[i].from then
			local after = bands[i + 1]
			return i, if after then (depth - bands[i].from) / (after.from - bands[i].from) else 1
		end
	end
	return 1, 0
end

-- The best of what the pack holds.
function Rules.kit(has: (string) -> boolean): Kit
	local kit = { press = 0, cold = 1, pry = 1 }
	for id, gives in Config.Kit :: { [string]: any } do
		if has(id) then
			kit.press = math.max(kit.press, gives.press or 0)
			kit.cold = math.min(kit.cold, gives.cold or 1)
			kit.pry = math.min(kit.pry, gives.pry or 1)
		end
	end
	return kit
end

function Rules.limit(kit: Kit, boon: number): number
	return (P.Limit + kit.press) / boon
end

function Rules.step(s: State, env: Env, dt: number): number
	local harm = 0
	s.greased, s.wort = math.max(0, s.greased - dt), math.max(0, s.wort - dt)

	if env.wet then
		local seconds = (C.Seconds :: { [string]: number })[env.region] or 400
		local rate = (1 + math.max(0, env.depth) / C.Depth) / seconds * env.kit.cold * env.cold
		rate *= if env.night then C.Night else 1
		rate *= if s.greased > 0 then Config.Use.GooseGrease.cold else 1
		rate *= Config.Given.Cold ^ env.extra
		s.cold = math.min(1, s.cold + rate * dt)
		if s.cold >= 1 then
			harm += C.Hurt * dt
		end
	else
		s.cold = math.max(0, s.cold - dt / C.Warm)
	end

	local full = Rules.full(s)
	s.squeezed = if env.under then math.max(0, env.depth - Rules.limit(env.kit, env.press)) else 0
	if env.under then
		local rate = if env.effort >= 2 then B.Strong elseif env.effort >= 1 then B.Swim else B.Idle
		rate *= env.breath * 2 ^ (s.squeezed / P.Breath)
		s.breath = math.min(s.breath, full) - rate * dt
		if s.breath <= 0 then
			s.breath = 0
			harm += B.Drown * dt
		end
		if s.squeezed > P.HurtFrom then
			harm += P.Hurt * dt
		end
	else
		s.breath = math.min(full, s.breath + full / (if env.byShip then B.RefillByShip else B.Refill) * dt)
	end
	return harm
end

-- What the straight way up costs, in seconds of breath, with quiet strokes. Deep down that is far more than the clock says, because every breath is shorter there.
function Rules.way(s: State, env: Env): number
	local limit, speed = Rules.limit(env.kit, env.press), Config.Move.Under * Rules.speed(s)
	local near = math.min(env.depth, limit)
	local squeezed = env.depth - near
	local deep = if squeezed > 0 then P.Breath / math.log(2) * (2 ^ (squeezed / P.Breath) - 1) else 0
	return (near + deep) / speed * B.Swim * env.breath
end

-- What the straight way up still costs a crushed chest, as a share of full health.
function Rules.pain(s: State, env: Env): number
	local over = env.depth - Rules.limit(env.kit, env.press) - P.HurtFrom
	return math.max(0, over) / (Config.Move.Under * Rules.speed(s)) * P.Hurt
end

-- Falling (below 0) or rising of a body that does nothing.
function Rules.drift(depth: number, load: number, armour: number, extra: number): number
	local up = if depth < W.Even then W.Rise * (1 - depth / W.Even) else -W.Sink * math.min(1, (depth - W.Even) / W.Even)
	up -= W.Armour * math.clamp((armour - W.ArmourFrom) / (W.ArmourFull - W.ArmourFrom), 0, 1)
	up -= W.Pack * math.clamp((load - W.PackFrom) / (1 - W.PackFrom), 0, 1.5)
	return up - Config.Given.Pull * extra
end

-- Share of speed left under that weight.
function Rules.burden(load: number, armour: number): number
	local a = math.clamp((armour - W.ArmourFrom) / (W.ArmourFull - W.ArmourFrom), 0, 1)
	local p = math.clamp((load - W.PackFrom) / (1 - W.PackFrom), 0, 1)
	return 1 - W.Slow * math.max(a, p)
end

function Rules.tumbled(s: State)
	s.breath = math.max(0, s.breath - B.Tumbled)
end

function Rules.struck(s: State)
	s.breath = math.max(0, s.breath - B.Struck)
end

function Rules.kick(s: State): boolean
	if s.breath <= B.Kick then
		return false
	end
	s.breath -= B.Kick
	return true
end

return Rules
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveMove', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a swimmer moves: strokes that push and let go, gliding, sinking, duck dives, waves that roll you, the leap out. Pure numbers.
-- Dependencies: DiveConfig, DiveRules (drift, burden).
-- Public: new(), step(state, input, env, dt) -> vx, vy, vz (what the body's speed becomes); facing(from, find, yaw, front?), take(state, input, from, find, yaw, lift) (sets the input so that the hands come to a find and the body keeps away); state.mode, .phase, .pitch, .yaw, .roll for the pose.

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Rules = require((script.Parent :: any):WaitForChild("DiveRules")) :: any
local M, V = Config.Move, Config.Wave

export type Input = {
	x: number, y: number, z: number, -- where the player wants to go, world space, length 0..1; y from the look and the keys
	strong: boolean, kick: boolean, down: boolean,
	strike: number?, tip: number?, -- a blow under water: the yaw it goes to, and how far the look is raised (radians)
	take: number?, lift: number?, -- both hands at a find: the way the body faces meanwhile; how far it is lifted
}
export type Env = {
	y: number, -- the middle of the body
	surface: number, level: number, -- the water here now, and without its waves
	slope: number, slopeX: number, slopeZ: number, -- how steep the water stands, and which way it falls
	cx: number, cz: number, -- the sea's stream
	hx: number, hz: number, -- the stream out of a place a leviathan holds: no depth weakens it, no stroke beats it
	floor: number, -- the ground below
	load: number, armour: number, extra: number, speed: number, stone: boolean,
}
-- tread, breast, crawl at the surface; under, strong, glide, sink below it; tumble; leap for one step on the way out
export type State = {
	mode: string, vx: number, vy: number, vz: number, phase: number, pitch: number, yaw: number, roll: number,
	tumble: number, again: number, kick: number, kicked: number, out: boolean, plunge: number, time: number,
	was: number?, rise: number, riding: boolean, -- where the water stood a step ago, and how fast it climbs or falls under the swimmer
}

local Move = {}

function Move.new(): State
	return {
		mode = "tread", vx = 0, vy = 0, vz = 0, phase = 0, pitch = 0, yaw = 0, roll = 0,
		tumble = 0, again = 0, kick = 0, kicked = 0, out = false, plunge = 0, time = 0, rise = 0, riding = false,
	}
end

local function toward(v: number, want: number, rate: number, dt: number): number
	return v + (want - v) * (1 - math.exp(-rate * dt))
end

local function turn(v: number, want: number, rate: number, dt: number): number
	local d = (want - v + math.pi) % (2 * math.pi) - math.pi
	return v + d * (1 - math.exp(-rate * dt))
end

-- The way to face a find, settled once: whoever is right over it keeps their own. front = the way it opens: nobody reaches through a lid.
function Move.facing(from: Vector3, find: Vector3, yaw: number, front: Vector3?): number
	local dx, dz = find.X - from.X, find.Z - from.Z
	local own = if dx * dx + dz * dz > 0.8 then math.atan2(-dx, -dz) else yaw
	if front then
		local before = math.atan2(front.X, front.Z)
		return before + math.clamp((own - before + math.pi) % (2 * math.pi) - math.pi, -M.Take.Front, M.Take.Front)
	end
	return own
end

-- Never feet first and never too close: the body hangs an arm's length behind and above the find, head over the rim, and comes upright as it lifts it (lift 0..1).
function Move.take(s: State, input: Input, from: Vector3, find: Vector3, yaw: number, lift: number)
	local T = M.Take
	local back, up = T.Back[1] + (T.Back[2] - T.Back[1]) * lift, T.Up[1] + (T.Up[2] - T.Up[1]) * lift
	local sn, c = math.sin(yaw), math.cos(yaw)
	local x, y, z = find.X + sn * back - c * T.Side - from.X - s.vx * T.Brake, find.Y + up - from.Y - s.vy * T.Brake, find.Z + c * back + sn * T.Side - from.Z - s.vz * T.Brake
	local far = math.sqrt(x * x + y * y + z * z)
	local k = math.min(1, far / T.Near) / math.max(far, 0.1)
	input.x, input.y, input.z, input.take, input.lift = x * k, y * k, z * k, yaw, lift
	input.strong, input.kick, input.down = false, false, false
end

-- A stroke pushes for part of its cycle: strongest where legs snap shut (breast, under), twice a cycle in the crawl.
local function pulse(mode: string, phase: number): number
	local a = phase * 2 * math.pi
	if mode == "crawl" then
		return math.cos(a * 2)
	elseif mode == "strong" then
		return math.sin(a * 2)
	end
	return math.cos(a - 5.4)
end

function Move.step(s: State, input: Input, env: Env, dt: number): (number, number, number)
	s.time += dt
	s.again, s.kick = math.max(0, s.again - dt), math.max(0, s.kick - dt)
	s.kicked, s.plunge = math.max(0, s.kicked - dt), math.max(0, s.plunge - dt)
	s.out = false

	local depth = env.level - env.y
	local below = env.surface - env.y -- the middle of the body under the moving water
	local rose = s.rise
	s.rise = if s.was and dt > 0 then math.clamp((env.surface - s.was) / dt, -M.RideMost, M.RideMost) else 0
	s.was = env.surface
	local wants = math.sqrt(input.x * input.x + input.y * input.y + input.z * input.z)
	local flat = math.sqrt(input.x * input.x + input.z * input.z)
	local top = below < M.Float + 2.2 and s.plunge <= 0

	-- a crest over the head: rolled under, unless the diver went below it in time
	if s.again <= 0 and below < V.Under and below > -3 and env.surface - env.level > V.Height and env.slope > V.Steep then
		s.tumble, s.again = V.Seconds, V.Again
	end
	if s.tumble > 0 then
		s.tumble -= dt
		s.mode, s.riding = "tumble", false
		local k = s.tumble / V.Seconds
		s.vx = toward(s.vx, env.slopeX * V.Push, 5, dt)
		s.vz = toward(s.vz, env.slopeZ * V.Push, 5, dt)
		s.vy = toward(s.vy, if k > 0.45 then -V.Down else 3, 5, dt)
		s.pitch += dt * 9 * k
		s.roll += dt * 5 * k
		return s.vx + env.hx, s.vy, s.vz + env.hz
	end

	local slow = env.speed * Rules.burden(env.load, env.armour)
	local drift = Rules.drift(math.max(0, depth), env.load, env.armour, env.extra)
	local mode: string
	if top then
		if input.down or input.y < -0.45 then -- the duck dive: fold at the hips and go
			s.plunge = 0.55
			s.vy = -M.Plunge * 0.55
			top, mode = false, "under"
		else
			mode = if flat < 0.15 then "tread" elseif input.strong then "crawl" else "breast"
		end
	else
		mode = if wants < 0.15 then (if drift < -5 or env.stone then "sink" else "glide") elseif input.strong then "strong" else "under"
	end
	if input.take and not top then
		mode = "take"
	elseif input.strike and not top and not env.stone then
		mode = "fight"
	end
	s.mode = mode

	if input.kick and s.kick <= 0 and not top and wants > 0.15 then
		s.kick, s.kicked = M.KickEvery, 0.4
		local k = M.Kick * slow / wants
		s.vx, s.vy, s.vz = input.x * k, input.y * k, input.z * k
	end

	local cycle = (M.Cycle :: { [string]: number })[mode] or 0.35
	s.phase = (s.phase + cycle * (if mode == "tread" then 1 else 0.75 + 0.25 * slow) * dt) % 1

	local fade = math.max(M.CurrentLeast, 1 - math.max(0, depth) / M.CurrentFades) * M.Current
	local cx, cz = env.cx * fade, env.cz * fade
	if top then
		local speed = (if mode == "crawl" then M.Crawl else M.Surface) * slow * (1 + M.Pulse * 0.5 * pulse(mode, s.phase))
		s.vx = toward(s.vx, input.x * speed + cx, M.Thrust, dt)
		s.vz = toward(s.vz, input.z * speed + cz, M.Thrust, dt)
		if s.vy - s.rise > M.Leap and below < M.Float + 0.6 then
			s.vy = math.min(M.LeapMost, s.vy * M.LeapUp)
			s.out, s.mode = true, "leap"
			return s.vx + env.hx, s.vy, s.vz + env.hz
		end
		-- too heavy to float: the swimmer has to work, and sinks without it
		local heavy = math.max(0, -drift - 3)
		local sit = (if mode == "crawl" then M.FloatLying elseif mode == "breast" then M.FloatBreast else M.Float) + (if flat > 0.15 then 0.25 else 0.6) * math.min(heavy, 5)
		local lift = math.clamp((below - sit) * M.Pull, -9, 12) - (if flat < 0.15 then heavy * 0.6 else 0)
		-- the swell carries the swimmer: only what comes on top of its own speed has to be swum
		local own = if s.riding then s.vy - rose else s.vy - s.rise
		s.vy = (if own > M.Leap then own else toward(own, lift, 9, dt)) + s.rise
	else
		local speed = (if mode == "strong" then M.Strong else M.Under) * slow * (1 + M.Pulse * pulse(mode, s.phase)) * (if mode == "fight" then Config.Fight.Speed else 1)
		local rate = if wants > 0.15 then M.Thrust else M.Drag
		if s.kicked > 0 then
			rate = 0.6 -- the burst carries on by itself
		end
		local fall = if env.stone then -Config.Weight.Stone else drift
		s.vx = toward(s.vx, input.x * speed + cx, rate, dt)
		s.vz = toward(s.vz, input.z * speed + cz, rate, dt)
		s.vy = toward(s.vy, input.y * speed + fall * (if wants > 0.15 then 0.45 else 1), rate, dt)
		if s.plunge > 0 then
			s.vy = math.min(s.vy, -M.Plunge * 0.6)
		end
	end
	s.riding = top
	-- water stops a falling body within a few lengths; a stroke or a stone may still go this fast
	local free = if wants > 0.15 or env.stone or s.plunge > 0 then M.FastMost else M.FastIdle
	if math.abs(s.vy) > free and s.kicked <= 0 and not top then
		s.vy = toward(s.vy, if s.vy > 0 then free else -free, M.Brake, dt)
	end
	local room = env.y - env.floor - M.Belly
	if s.vy < 0 and -s.vy * dt * 6 > room then
		s.vy = math.max(s.vy, -room * 6) -- the ground comes up softly, and lifts whoever is in it
	end

	-- the body lies along its way: 0 upright, a quarter turn lying forward, more with the head down
	local vx, vz = s.vx - cx, s.vz - cz
	local going = math.sqrt(vx * vx + vz * vz)
	local before = s.yaw
	if mode == "take" then
		s.yaw = turn(s.yaw, input.take :: number, M.Turn * 0.6, dt)
	elseif mode == "fight" then
		s.yaw = turn(s.yaw, input.strike :: number, Config.Fight.Rise, dt)
	elseif flat > 0.15 or (going > 2.5 and not top) then
		local tx, tz = if flat > 0.15 then input.x else vx, if flat > 0.15 then input.z else vz
		s.yaw = turn(s.yaw, math.atan2(-tx, -tz), if top then M.TurnTop else M.Turn, dt)
	end
	local lie: number
	if mode == "take" then
		lie = M.Take.Lie[1] + (M.Take.Lie[2] - M.Take.Lie[1]) * (input.lift or 0)
	elseif mode == "fight" then
		lie = math.clamp(-(input.tip or 0), -Config.Fight.Tip, Config.Fight.Tip) -- the blow goes where the look goes
	elseif mode == "tread" then
		lie = 0.1
	elseif mode == "crawl" then
		lie = 1.5
	elseif mode == "breast" then
		lie = 1.18 + 0.14 * math.sin(s.phase * 2 * math.pi)
	elseif mode == "sink" then
		lie = if env.stone then 2.75 else 0.2
	elseif s.plunge > 0 then
		lie = 2.7
	elseif mode == "glide" and going < 3 and math.abs(s.vy) < 6 then
		lie = 0.35
	else
		lie = math.pi / 2 - math.atan2(s.vy, math.max(going, 0.01))
	end
	s.pitch = turn(s.pitch, lie, if mode == "fight" then Config.Fight.Rise elseif s.plunge > 0 then 6.5 else 4.2, dt)
	local bank = ((s.yaw - before + math.pi) % (2 * math.pi) - math.pi) / math.max(dt, 1e-4)
	s.roll = turn(s.roll, if top then 0 else math.clamp(bank * 0.22, -0.75, 0.75), 4, dt)
	return s.vx + env.hx, s.vy, s.vz + env.hz
end

return Move
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.SwimPose', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the whole body in the water: treading, breaststroke, crawl, dolphin kick, glide, sinking, rolled by a wave, hauling out.
-- Dependencies: none. The root itself is tilted by DiveClient; these angles are the body's own (degrees, WeaponAnims order).
-- Public: new(), update(state, dt, input) -> pose { [joint] = { x, y, z } }. The table is reused every frame.

export type Input = {
	mode: string, phase: number, speed: number, -- DiveMove's state
	turn: number, -- how hard the body is turning, -1..1
	climb: number?, -- 0..1 through hauling out, else nil
	strain: number, -- 0 calm, 1 out of breath
	armed: boolean?, stone: boolean?,
	lift: number?, -- mode take: 0 both hands at the find, 1 it is held up before the face
}
export type Angles = { number }
export type State = { pose: { [string]: Angles }, want: { [string]: Angles }, time: number, seed: number, mode: string, since: number }

local SwimPose = {}
local TAU = math.pi * 2
local JOINTS = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }

function SwimPose.new(): State
	local pose, want = {}, {}
	for _, j in JOINTS do
		pose[j], want[j] = { 0, 0, 0 }, { 0, 0, 0 }
	end
	return { pose = pose, want = want, time = 0, seed = math.random() * 40, mode = "", since = 0 }
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Reads a row of keys { time, value } on a closed cycle, eased between them.
local function cycle(keys: { Angles }, u: number): number
	u %= 1
	local n = #keys
	for i = 1, n do
		local a = keys[i]
		local b = keys[i % n + 1]
		local to = if i == n then b[1] + 1 else b[1]
		local at = if i == n and u < keys[1][1] then u + 1 else u
		if at >= a[1] and at <= to then
			return a[2] + (b[2] - a[2]) * smooth((at - a[1]) / math.max(1e-4, to - a[1]))
		end
	end
	return keys[n][2]
end

local function set(w: { [string]: Angles }, j: string, x: number, y: number, z: number)
	local a = w[j]
	a[1], a[2], a[3] = x, y, z
end

-- both sides alike; the left mirrors turn and spread
local function pair(w: { [string]: Angles }, j: string, x: number, y: number, z: number)
	set(w, "R" .. j, x, y, z)
	set(w, "L" .. j, x, -y, -z)
end

-- Breaststroke. Glide long, pull wide, hands under the chin, shoot forward as the legs snap shut.
local ARM_X = { { 0, 176 }, { 0.3, 174 }, { 0.44, 150 }, { 0.58, 84 }, { 0.68, 58 }, { 0.8, 104 }, { 0.92, 168 } }
local ARM_Z = { { 0, -4 }, { 0.3, -2 }, { 0.44, 42 }, { 0.58, 58 }, { 0.68, 12 }, { 0.8, -8 }, { 0.92, -6 } }
local ELBOW = { { 0, 4 }, { 0.3, 6 }, { 0.44, 24 }, { 0.58, 74 }, { 0.68, 124 }, { 0.8, 96 }, { 0.92, 18 } }
local HIP_X = { { 0, -6 }, { 0.5, -8 }, { 0.68, 38 }, { 0.78, 50 }, { 0.88, 18 }, { 0.96, -4 } }
local HIP_Z = { { 0, 2 }, { 0.5, 4 }, { 0.68, 20 }, { 0.78, 34 }, { 0.88, 36 }, { 0.96, 6 } }
local KNEE = { { 0, -5 }, { 0.5, -8 }, { 0.68, -98 }, { 0.78, -112 }, { 0.88, -34 }, { 0.96, -4 } }
local FOOT = { { 0, -52 }, { 0.5, -44 }, { 0.7, 4 }, { 0.82, 18 }, { 0.92, -30 } }

local function breast(w: { [string]: Angles }, u: number, top: boolean, big: number)
	local lift = cycle({ { 0, 0 }, { 0.36, 0 }, { 0.6, 1 }, { 0.72, 0.8 }, { 0.9, 0 } }, u)
	set(w, "R", 0, 0, 0)
	set(w, "W", (if top then 10 else 3) + lift * (if top then 17 else 7), 0, 0)
	set(w, "N", (if top then 34 else 20) + lift * 14, 0, 0)
	pair(w, "S", cycle(ARM_X, u) * (0.9 + 0.1 * big), 0, cycle(ARM_Z, u) * big)
	pair(w, "E", cycle(ELBOW, u), 0, 0)
	pair(w, "W", 6, 0, 0)
	pair(w, "H", cycle(HIP_X, u) * big, 0, cycle(HIP_Z, u) * big)
	pair(w, "K", cycle(KNEE, u) * big, 0, 0)
	pair(w, "A", cycle(FOOT, u), 0, 0)
end

-- Front crawl: one arm pulls under the body while the other comes over the water, the chest rolls with them.
local function crawlArm(w: { [string]: Angles }, side: string, u: number)
	u %= 1
	-- 0 the hand enters ahead, 0.55 it leaves at the hip, then over the water, elbow high
	local pull = u < 0.55
	local k = if pull then smooth(u / 0.55) else smooth((u - 0.55) / 0.45)
	local x = if pull then 176 - 196 * k else -20 - 164 * k
	local arch = math.sin(math.pi * k)
	local out = if pull then 6 + 10 * arch else 12 + 30 * arch
	local bend = if pull then 8 + 52 * arch else 14 + 84 * arch
	local s = if side == "R" then 1 else -1
	set(w, side .. "S", x, 0, out * s)
	set(w, side .. "E", bend, 0, 0)
	set(w, side .. "W", if pull then 4 else 14 * arch, 0, 0)
end

local function flutter(w: { [string]: Angles }, u: number, most: number)
	for i, side in { "R", "L" } do
		local a = u * TAU * 3 + (i - 1) * math.pi
		set(w, side .. "H", most * math.sin(a), 0, if i == 1 then 3 else -3)
		set(w, side .. "K", -8 - most * 0.9 * (1 + math.sin(a - 1.1)) * 0.5, 0, 0)
		set(w, side .. "A", -42 + 12 * math.sin(a - 1.6), 0, 0)
	end
end

-- Dolphin: a wave runs from the hands through chest and hips to the feet, each a breath later than the last.
local function dolphin(w: { [string]: Angles }, u: number, big: number)
	local a = u * TAU * 2
	set(w, "R", 9 * big * math.sin(a), 0, 0)
	set(w, "W", -13 * big * math.sin(a + 0.9), 0, 0)
	set(w, "N", 16 + 7 * big * math.sin(a + 0.6), 0, 0)
	pair(w, "S", 177 + 5 * big * math.sin(a + 1.4), 0, -5)
	pair(w, "E", 5, 0, 0)
	pair(w, "W", 6 * math.sin(a + 1), 0, 0)
	pair(w, "H", 6 + 24 * big * math.sin(a - 0.8), 0, 2)
	pair(w, "K", -20 * big - 24 * big * math.sin(a - 1.9), 0, 0)
	pair(w, "A", -48 + 14 * math.sin(a - 2.4), 0, 0)
end

local function tread(w: { [string]: Angles }, u: number, t: number, strain: number)
	local a = u * TAU
	local hands = 1 + strain * 0.5
	set(w, "R", -7 + 2 * math.sin(a), 0, 2.5 * math.sin(t * 0.9))
	set(w, "W", 4, 5 * math.sin(t * 0.7), 0)
	set(w, "N", 9 + strain * 14, 10 * math.sin(t * 0.43), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		-- the hands draw flat eights just under the surface, a little out of step with each other
		set(w, side .. "S", 46 + 10 * math.sin(a * 2 + i), 0, s * (46 + 24 * hands * math.sin(a + i * 0.35)))
		set(w, side .. "E", 48 - 20 * math.sin(a + i * 0.35 + 0.5), 0, 0)
		set(w, side .. "W", 0, 0, s * 22 * math.cos(a + i * 0.35))
		-- eggbeater: one leg round while the other opens
		local b = a + (i - 1) * math.pi
		set(w, side .. "H", 42 + 20 * math.sin(b), 0, s * (20 + 13 * math.cos(b)))
		set(w, side .. "K", -72 - 32 * math.sin(b - 0.9), 0, 0)
		set(w, side .. "A", -18 + 22 * math.sin(b - 1.4), 0, 0)
	end
end

-- Hanging in the water, or sliding on after a stroke.
local function glide(w: { [string]: Angles }, t: number, speed: number)
	local k = math.clamp(speed / 10, 0, 1) -- fast: stretched out; slow: loose
	local breathe = math.sin(t * 1.1)
	local wave = math.sin(t * 1.9)
	set(w, "R", -4 * (1 - k), 0, 1.5 * wave * (1 - k))
	set(w, "W", 5 + 2 * breathe, 0, 0)
	set(w, "N", 8 + 14 * k + 2 * breathe, 8 * math.sin(t * 0.37) * (1 - k), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local own = math.sin(t * 1.3 + i * 1.7)
		set(w, side .. "S", 40 + (158 - 40) * k + 7 * own * (1 - k), 0, s * (44 - 36 * k + 6 * own * (1 - k)))
		set(w, side .. "E", 34 - 24 * k + 8 * own * (1 - k), 0, 0)
		set(w, side .. "W", -8 * own * (1 - k), 0, 0)
		set(w, side .. "H", (16 + 8 * i) * (1 - k) - 5 * k + 5 * own, 0, s * 7)
		set(w, side .. "K", -(38 + 8 * own) * (1 - k) - 9 - 6 * own * k, 0, 0)
		set(w, side .. "A", -34 - 10 * k, 0, 0)
	end
end

local function sink(w: { [string]: Angles }, t: number, stone: boolean)
	local own = math.sin(t * 1.4)
	set(w, "R", 0, 0, 2 * own)
	set(w, "W", if stone then -4 else 4, 0, 0)
	set(w, "N", if stone then 24 else -10, 0, 0)
	if stone then -- arms round the stone, legs trailing above
		pair(w, "S", 112, 0, -8)
		pair(w, "E", 62, 0, 0)
		pair(w, "W", 0, 0, 0)
		pair(w, "H", -6 + 5 * own, 0, 3)
		pair(w, "K", -12 - 6 * own, 0, 0)
	else -- pulled down by the weight, arms lifted by the water
		pair(w, "S", 96 + 8 * own, 0, 48)
		pair(w, "E", 30 - 6 * own, 0, 0)
		pair(w, "W", -14, 0, 0)
		pair(w, "H", 12 + 5 * own, 0, 8)
		pair(w, "K", -26 - 6 * own, 0, 0)
	end
	pair(w, "A", -40, 0, 0)
end

-- Both hands at a find: the left holds on to the rim, the right goes in, closes, and brings it up before the eyes. The legs tread slowly behind.
local function take(w: { [string]: Angles }, t: number, lift: number)
	local k = smooth(lift)
	local feel = math.sin(t * 2.3) * (1 - k)
	set(w, "R", 0, 0, 0)
	set(w, "W", -6, 16 - 10 * k, 0)
	set(w, "N", 10 - 8 * k, -10 + 10 * k, 0)
	set(w, "RS", 104 - 14 * k + 4 * feel, 0, -10)
	set(w, "RE", 4 + 34 * k - 4 * feel, 0, 0)
	set(w, "RW", 8, 0, 8 * feel)
	set(w, "LS", 88 - 40 * k, 0, -8 - 14 * k)
	set(w, "LE", 20, 0, 0)
	set(w, "LW", -16, 0, 0)
	for i, side in { "R", "L" } do
		local own = math.sin(t * 1.7 + i * 2.6)
		set(w, side .. "H", 4 + 11 * own, 0, if i == 1 then 9 else -9)
		set(w, side .. "K", -30 - 14 * math.sin(t * 1.7 + i * 2.6 - 1), 0, 0)
		set(w, side .. "A", -40, 0, 0)
	end
end

-- A blow under water: the legs hold the body against it, one drawn up, one stretched back; arms and chest are the weapon's (CombatClient).
local function fight(w: { [string]: Angles }, t: number)
	set(w, "R", 0, 0, 0)
	set(w, "W", 0, 0, 0)
	set(w, "N", 0, 0, 0)
	pair(w, "S", 30, 0, 16)
	pair(w, "E", 40, 0, 0)
	pair(w, "W", 0, 0, 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local own = math.sin(t * 4.2 + i * math.pi)
		set(w, side .. "H", (if i == 1 then -8 else 46) + 13 * own, 0, s * 13)
		set(w, side .. "K", (if i == 1 then -34 else -66) - 15 * math.sin(t * 4.2 + i * math.pi - 1), 0, 0)
		set(w, side .. "A", -30 + 8 * own, 0, 0)
	end
end

local function tumble(w: { [string]: Angles }, t: number)
	set(w, "R", 0, 0, 0)
	set(w, "W", -26, 14 * math.sin(t * 7), 0)
	set(w, "N", -18, 0, 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local f = math.sin(t * 9 + i * 2.1)
		set(w, side .. "S", 74 + 46 * f, 0, s * (38 + 26 * f))
		set(w, side .. "E", 66 - 28 * f, 0, 0)
		set(w, side .. "W", 0, 0, 0)
		set(w, side .. "H", 58 + 26 * math.sin(t * 8 + i * 2.6), 0, s * 10)
		set(w, side .. "K", -84 + 24 * f, 0, 0)
		set(w, side .. "A", -20, 0, 0)
	end
end

-- Hands on the edge, the chest over it, one knee up, stand.
local CLIMB = {
	S = { { 0, 158 }, { 0.3, 118 }, { 0.6, 34 }, { 0.85, 14 }, { 1, 0 } }, E = { { 0, 12 }, { 0.3, 74 }, { 0.6, 30 }, { 1, 8 } },
	W = { { 0, 8 }, { 0.35, -14 }, { 0.65, -36 }, { 1, 0 } }, N = { { 0, 34 }, { 0.5, 22 }, { 1, 0 } },
	RH = { { 0, 0 }, { 0.35, 24 }, { 0.6, 96 }, { 0.82, 60 }, { 1, 0 } }, RK = { { 0, -14 }, { 0.35, -46 }, { 0.6, -108 }, { 0.82, -64 }, { 1, 0 } },
	LH = { { 0, -4 }, { 0.5, 6 }, { 0.75, 34 }, { 1, 0 } }, LK = { { 0, -18 }, { 0.5, -30 }, { 0.75, -62 }, { 1, 0 } },
}
local function track(keys: { Angles }, u: number): number
	for i = 1, #keys - 1 do
		if u <= keys[i + 1][1] then
			return keys[i][2] + (keys[i + 1][2] - keys[i][2]) * smooth((u - keys[i][1]) / (keys[i + 1][1] - keys[i][1]))
		end
	end
	return keys[#keys][2]
end
local function climb(w: { [string]: Angles }, u: number)
	set(w, "R", 0, 0, 0)
	set(w, "W", track(CLIMB.W, u), 0, 0)
	set(w, "N", track(CLIMB.N, u), 0, 0)
	pair(w, "S", track(CLIMB.S, u), 0, 10)
	pair(w, "E", track(CLIMB.E, u), 0, 0)
	pair(w, "W", 0, 0, 0)
	set(w, "RH", track(CLIMB.RH, u), 0, 6)
	set(w, "RK", track(CLIMB.RK, u), 0, 0)
	set(w, "LH", track(CLIMB.LH, u), 0, -5)
	set(w, "LK", track(CLIMB.LK, u), 0, 0)
	pair(w, "A", -10, 0, 0)
end

-- how quickly the body goes over into each way of moving
local EASE = { tread = 7, breast = 12, crawl = 20, under = 12, strong = 14, glide = 4.5, sink = 4.5, tumble = 13, leap = 9, climb = 22, take = 7, fight = 13 }

function SwimPose.update(s: State, dt: number, input: Input): { [string]: Angles }
	s.time += dt
	local w, t, u = s.want, s.time + s.seed, input.phase
	local mode = if input.climb then "climb" else input.mode
	if mode ~= s.mode then
		s.mode, s.since = mode, 0
	end
	s.since += dt
	if mode == "climb" then
		climb(w, input.climb :: number)
	elseif mode == "tread" then
		tread(w, u, t, input.strain)
	elseif mode == "breast" then
		breast(w, u, true, 1)
	elseif mode == "crawl" then
		crawlArm(w, "R", u)
		crawlArm(w, "L", u + 0.5)
		flutter(w, u, 19)
		local roll = math.sin(u * TAU + 0.5)
		set(w, "R", 0, 20 * roll, 0)
		set(w, "W", 7, 9 * roll, 0)
		-- the face turns out to breathe every other stroke of the right arm
		local breath = math.max(0, math.sin(u * TAU - 2.4)) ^ 2
		set(w, "N", 22, -20 * roll - 34 * breath, 0)
	elseif mode == "under" then
		breast(w, u, false, 1)
	elseif mode == "strong" then
		dolphin(w, u, 1)
	elseif mode == "sink" then
		sink(w, t, input.stone == true)
	elseif mode == "take" then
		take(w, t, input.lift or 0)
	elseif mode == "fight" then
		fight(w, t)
	elseif mode == "tumble" then
		tumble(w, t)
	else
		glide(w, t, input.speed)
	end
	if mode ~= "climb" and mode ~= "tumble" and mode ~= "fight" then
		-- the body bends into a turn, chest and hips after the head
		w.W[2] += input.turn * 16
		w.W[3] -= input.turn * 9
		w.N[2] += input.turn * 20
		if input.strain > 0 then -- no air left: shoulders up, jerks through the chest
			local jerk = math.max(0, math.sin(t * 7.3)) ^ 6 * input.strain
			w.W[1] -= 12 * jerk
			w.N[1] -= 10 * jerk
			w.RE[1] += 14 * jerk
			w.LE[1] += 14 * jerk
		end
	end
	-- the crawl's arm goes round past the shoulder: take the short way, or it would swing back through the body
	local k = 1 - math.exp(-(EASE :: { [string]: number })[mode] * dt * math.min(1, 0.35 + s.since * 1.6))
	for _, j in JOINTS do
		local p, a = s.pose[j], w[j]
		for i = 1, 3 do
			local d = (a[i] - p[i] + 180) % 360 - 180
			p[i] = p[i] + d * k
		end
	end
	return s.pose
end

return SwimPose
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveSites', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the eight dive sites: where they lie, who holds them, what stands there, what can be taken, where air is caught and where eels wait (data only).
-- Dependencies: none. Heights follow Sea.bed, so the sea's own numbers stay true. The site models are built from this same list (diving/model/).
-- Public: .Sites, .ById, .Kinds (finds), .near(x, z, reach) -> Site?, .place(site, x, z) -> world x, z; .floor(x, z, bed) -> y; .held(site) -> studs, .stream(site, x, z) -> vx, vz (held places); .air(site, x, y, z) -> boolean

export type Find = { kind: string, x: number, y: number, z: number } -- studs from the middle of the site; y above its floor
export type Site = {
	id: string, name: string, line: string, region: string,
	x: number, z: number, yaw: number, floor: number, radius: number,
	guard: string?, -- the leviathan that keeps it shut until she lets go or is slain (LeviathanData ids)
	model: string, finds: { Find }, air: { { x: number, y: number, z: number, r: number } }, eels: { { x: number, y: number, z: number, yaw: number } },
	glow: { { x: number, y: number, z: number, tint: number } }?, -- where the reef's living light is strongest (tint of ElysiumTheme.Dive.Life.Glow); printed by model/build.py
}

local Sites = {}
Sites.Held = { Edge = 0.78, Clear = 45, Soft = 30, Push = 40 }
-- the stream begins at this share of the radius, but at least Clear studs from the last find: a diver sees the place and cannot reach it; Soft = studs until it is at its strongest
Sites.Edge = 120 -- studs over which the levelled ground runs out into the sea's own

-- hold = seconds to work it loose; sealed = a diver's hook helps; hand = where a hand takes it, in the model's own space (front = it opens towards its -Z); items = id, least, most, chance
Sites.Kinds = {
	amphorae = { name = "Amphorae", hold = 0.8, items = { { "DrownedAmphora", 1, 3, 1 } } },
	iron = { name = "Ship's iron", hold = 1.4, sealed = true, items = { { "OldShipIron", 3, 7, 1 } } },
	oak = { name = "Black timber", hold = 1.6, sealed = true, items = { { "BogOak", 2, 4, 1 } } },
	copper = { name = "Copper plates", hold = 1.6, sealed = true, items = { { "CopperSheathing", 2, 5, 1 } } },
	cask = { name = "Sealed cask", hold = 1, items = { { "SealedCask", 1, 1, 1 } } },
	bell = { name = "Ship's bell", hold = 3, sealed = true, items = { { "ShipsBell", 1, 1, 1 } } },
	chest = { name = "Drowned chest", hand = { 0, 1.95, 0, front = true }, hold = 2.6, sealed = true, items = { { "PathCoin", 10, 26, 1 }, { "OldHackSilver", 1, 4, 0.7 }, { "BoneScrimshaw", 1, 1, 0.35 }, { "SeaPearl", 1, 2, 0.3 } } },
	silver = { name = "Hack-silver", hold = 0.6, items = { { "OldHackSilver", 2, 6, 1 } } },
	red = { name = "Red coral", hold = 1.1, items = { { "RedCoral", 1, 3, 1 } } },
	clam = { name = "Giant clam", hand = { 0, 2.1, -0.7, front = true }, hold = 1.8, sealed = true, items = { { "SeaPearl", 1, 2, 1 }, { "BlackPearl", 1, 1, 0.22 } } },
	dark_clam = { name = "Black clam", hand = { 0, 2.1, -0.7, front = true }, hold = 2.2, sealed = true, items = { { "BlackPearl", 1, 2, 1 }, { "AbyssalPearl", 1, 1, 0.04 } } },
	glass = { name = "Storm-glass", hold = 1.2, items = { { "StormGlass", 1, 2, 1 } } },
	toll = { name = "Tolled coins", hold = 1, robbed = true, items = { { "TollCoin", 4, 12, 1 } } },
	idol = { name = "Lapis votive", hand = { 0, 2, 0 }, hold = 3.5, robbed = true, items = { { "LapisIdol", 1, 1, 1 } } },
	hoard = { name = "What she kept", hand = { 0, 1.9, 0 }, hold = 4, sealed = true, items = { { "PathCoin", 40, 90, 1 }, { "OldHackSilver", 3, 8, 1 }, { "BlackPearl", 1, 2, 0.7 }, { "StormGlass", 1, 2, 0.5 }, { "LapisIdol", 1, 1, 0.12 }, { "AbyssalPearl", 1, 1, 0.12 } } }, -- only where a leviathan holds the place
	name = { name = "A sailor's name", hold = 0.8, given = true, items = { { "DrownedName", 1, 1, 1 } } }, -- given: never counts as taking
} :: { [string]: { name: string, hold: number, hand: any?, sealed: boolean?, robbed: boolean?, given: boolean?, items: { { any } } } }

local function f(kind: string, x: number, y: number, z: number): Find
	return { kind = kind, x = x, y = y, z = z }
end

Sites.Sites = {
	{ -- at the lowest water it falls dry for a while and can be walked: the place to learn
		id = "street", name = "The Drowned Street", line = "Doors on both sides, all of them open.", region = "orchard",
		x = -10340, z = -1180, yaw = 0.35, floor = -22, radius = 120, model = "Street",
		finds = { f("amphorae", -14, 0, 22), f("amphorae", 17, 0, -30), f("iron", 12, 0, 44), f("chest", -22, 0, -46), f("silver", 21, 0, 8), f("clam", -4, 0, 66), f("name", -20, 0, 4) },
		air = {}, eels = { { x = 24, y = 0.2, z = -14, yaw = 1.6 } },
	},
	{
		id = "barge", name = "The Wine Barge", line = "She went down full. Nobody drank.", region = "orchard",
		x = -9842, z = 2895, yaw = -0.7, floor = -45, radius = 110, model = "Barge",
		finds = { f("amphorae", 0, 0.6, 6), f("amphorae", -8, 0, 16), f("amphorae", 12, 0, -10), f("oak", 5, 0.9, 24), f("iron", -10, 0, -22), f("bell", 2, 5, -30), f("name", 9, 0, 34) },
		air = { { x = 0, y = 7, z = 14, r = 5 } }, eels = { { x = -13, y = 0.2, z = 2, yaw = -1.6 } },
	},
	{
		id = "gardens", name = "The Pearl Gardens", line = "The merfolk count them. They will not say why.", guard = "Labbu", region = "reefs",
		x = 14420, z = -7180, yaw = 0, floor = -62, radius = 150, model = "Gardens",
		finds = { f("clam", 18, 0, 12), f("clam", -26, 0, 30), f("clam", 44, 0, -34), f("clam", -52, 0, -18), f("red", 30, 0, 47), f("red", -19, 0, -52), f("red", 57, 0, 2), f("dark_clam", -70, 0, -60), f("hoard", 4, 0, -14) },
		glow = { { x = -52, y = 11, z = -63, tint = 1 }, { x = 79, y = 9, z = 48, tint = 1 }, { x = 16, y = 12, z = 60, tint = 2 }, { x = 51, y = 9, z = 80, tint = 1 }, { x = 46, y = 10, z = 36, tint = 1 }, { x = -41, y = 10, z = 46, tint = 2 }, { x = 77, y = 20, z = -52, tint = 1 }, { x = 51, y = 4, z = -12, tint = 1 }, { x = 54, y = 4, z = -56, tint = 1 }, { x = -41, y = 3, z = -4, tint = 2 }, { x = -35, y = 2, z = -89, tint = 2 }, { x = -80, y = 3, z = -7, tint = 1 } },
		air = {}, eels = { { x = 40, y = 0.2, z = 52, yaw = 2.4 }, { x = -46, y = 0.2, z = -30, yaw = -0.8 } },
	},
	{
		id = "jaeger", name = "The Broken Jaeger", line = "Siren's End buries its ships loudly. Not this one.", region = "cradle",
		x = 6120, z = -3890, yaw = 0.5, floor = -89, radius = 150, model = "Jaeger",
		finds = { f("chest", 2, 1, 27), f("iron", -16, 0, 8), f("cask", 7, 2, -12), f("cask", -11, 0, 36), f("copper", 14, 0, 18), f("bell", 0, 1.5, -34), f("oak", -6, 1, -26), f("name", 4, 1, 34), f("name", -20, 0, -16) },
		air = { { x = 1, y = 13, z = 31, r = 5 } }, eels = { { x = 15, y = 0.2, z = -4, yaw = 1.5 }, { x = -17, y = 0.2, z = 25, yaw = -1.7 } },
	},
	{ -- the walking island crossed it once, and lies on it when she is not walking
		id = "press", name = "The Drowned Press", line = "Kishar walked over it once. The cellars held.", guard = "Kishar", region = "orchard",
		x = -15500, z = -3700, yaw = 0.2, floor = -136, radius = 160, model = "Press",
		finds = { f("hoard", 0, -1, -6), f("amphorae", -18, 0, 12), f("amphorae", -22, 0, 18), f("amphorae", 16, 0, 26), f("cask", 24, 0, -14), f("chest", 30, 0, 8), f("dark_clam", -46, 0, -40), f("red", -34, 0, 36), f("oak", 12, 0, -34), f("name", 6, 0, 16), f("name", -10, 0, -28) },
		air = { { x = 0, y = 9, z = -18, r = 6 } }, eels = { { x = -28, y = 0.2, z = -8, yaw = -1.2 } },
	},
	{ -- at full ebb the stream here is stronger than a swimmer
		id = "toll", name = "The Toll Fleet", line = "Three captains would not pay StormWall. The storm collected.", guard = "Lotan", region = "storm",
		x = -18893, z = -4500, yaw = 1.2, floor = -112, radius = 180, model = "TollFleet",
		finds = { f("glass", 26, 0, 10), f("glass", -34, 0, -22), f("glass", 6, 0, 58), f("copper", 40, 2, -30), f("copper", -48, 0.1, 26), f("chest", 52, 1, -8), f("chest", -20, 0, 44), f("silver", 8, 0, -48), f("name", 44, 1, 2), f("hoard", 14, 0, 4) },
		air = { { x = -44, y = 9, z = 30, r = 5 } }, eels = { { x = 30, y = 0.2, z = -26, yaw = 0.4 } },
	},
	{
		id = "grave", name = "The White Grave", line = "The cold kept them. Knock on the ice and they look up.", guard = "Shaqum", region = "north",
		x = -998, z = -14825, yaw = -0.3, floor = -79, radius = 130, model = "Grave",
		finds = { f("oak", -8, -0.1, 12), f("oak", 6, 0, -20), f("silver", 1, -1.4, 4), f("silver", -3, -1.2, -8), f("hoard", 0, -0.2, 30), f("iron", 12, 0, 20), f("name", -5, 1, 18), f("name", 4, 1, 22), f("name", -2, 0, -28) },
		air = {}, eels = {},
	},
	{ -- the coin, the fish and the name of twelve hundred years of sailors
		id = "offering", name = "The Offering Floor", line = "Everything here was given.", guard = "Nuru", region = "south",
		x = 7077, z = 13775, yaw = 0, floor = -178, radius = 170, model = "Offering",
		finds = { f("toll", 0, 1, 0), f("toll", 22, 1, 26), f("toll", -28, 1, 18), f("toll", -16, -0.3, -34), f("idol", 0, 6, -62), f("hoard", 30, 0, -40), f("dark_clam", 58, 0, 34), f("dark_clam", -64, 0, -12), f("red", 40, 8, -44) },
		air = { { x = 0, y = 17, z = -58, r = 7 } }, eels = {},
	},
} :: { Site }

Sites.ById = {} :: { [string]: Site }
for _, site in Sites.Sites do
	Sites.ById[site.id] = site
end

function Sites.near(x: number, z: number, reach: number): Site?
	for _, site in Sites.Sites do
		local r = site.radius + reach
		if (x - site.x) ^ 2 + (z - site.z) ^ 2 < r * r then
			return site
		end
	end
	return nil
end

-- A place given in the site's own space, in the world.
function Sites.place(site: Site, x: number, z: number): (number, number)
	local c, s = math.cos(site.yaw), math.sin(site.yaw)
	return site.x + x * c + z * s, site.z - x * s + z * c
end

-- The sea floor there: the sea's own bed, levelled where a site stands, so that wreck, finds and sand meet.
function Sites.floor(x: number, z: number, bed: number): number
	local site = Sites.near(x, z, Sites.Edge)
	if not site then
		return bed
	end
	local far = math.sqrt((x - site.x) ^ 2 + (z - site.z) ^ 2)
	local k = math.clamp((site.radius + Sites.Edge - far) / (Sites.Edge + site.radius * 0.3), 0, 1)
	k = k * k * (3 - 2 * k)
	return bed + (site.floor - bed) * k
end

local keeps: { [string]: number } = {}
for _, site in Sites.Sites do
	local most = 0
	for _, find in site.finds do
		most = math.max(most, math.sqrt(find.x * find.x + find.z * find.z))
	end
	keeps[site.id] = most
end

-- How far from its middle a held place starts to push.
function Sites.held(site: Site): number
	return math.max(site.radius * Sites.Held.Edge, keeps[site.id] + Sites.Held.Clear)
end

-- A held place breathes out: the water streams away from it faster than anyone swims. Returns the push there.
function Sites.stream(site: Site, x: number, z: number): (number, number)
	local dx, dz = x - site.x, z - site.z
	local far = math.sqrt(dx * dx + dz * dz)
	local edge = Sites.held(site)
	if far > edge or far < 0.01 then
		return 0, 0
	end
	local k = Sites.Held.Push * math.clamp((edge - far) / Sites.Held.Soft, 0, 1) / far
	return dx * k, dz * k
end

-- Air caught under a deck or a vault: a mouth inside it breathes.
function Sites.air(site: Site, x: number, y: number, z: number): boolean
	for _, pocket in site.air do
		local px, pz = Sites.place(site, pocket.x, pocket.z)
		if (x - px) ^ 2 + (y - site.floor - pocket.y) ^ 2 + (z - pz) ^ 2 < pocket.r * pocket.r then
			return true
		end
	end
	return false
end

return Sites
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveItems', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a diver finds and what a diver wears, in ItemData's shape, with crafting recipes and guide values.
-- Dependencies: none. ItemData merges .Items (patch marker [ElysiumDiving]), so pack, F2 menu, market and GiveItem see them.
-- Public: .Items { [id] = def }, .Finds { [id] = true } (what a lift bladder may carry), .Value { [id] = gold }, .Recipes (RecipeConfig.Crafting rows),
--   .Opens { [id] = { { id, least, most } } }.

local M = {}
M.Items = {} :: { [string]: any }
M.Finds = {} :: { [string]: boolean }
M.Value = {} :: { [string]: number }

local function find(id: string, name: string, rarity: string, icon: string, color: string, weight: number, value: number, stack: number, desc: string)
	M.Items[id] = { name = name, kind = "material", rarity = rarity, stack = stack, weight = weight, icon = icon, iconColor = Color3.fromHex(color), caption = "From the seabed", desc = desc }
	M.Finds[id], M.Value[id] = true, value
end
-- BogOak, CopperSheathing and ShipsBell are the names the ships' upgrades ask for.
find("OldShipIron", "Old Ship Iron", "common", "bar", "#6B5A4E", 2.5, 14, 20, "Nails and knees from a drowned hull. The rust is only skin deep. It smelts like any other iron.")
find("BogOak", "Black Bog-oak", "uncommon", "bar", "#2B2622", 4, 38, 20, "Ship's oak that lay so long in the dark it turned black and hard as horn. Shipwrights ask for it by name.")
find("CopperSheathing", "Copper Sheathing", "uncommon", "bar", "#6F9A86", 3, 32, 20, "Green plates from below a waterline. Worms do not like the taste.")
find("ShipsBell", "Ship's Bell", "rare", "charm", "#8A7A52", 14, 420, 1, "The name on it is still readable. Somewhere a harbour stopped ringing back.")
find("SealedCask", "Sealed Oil Cask", "uncommon", "bag", "#5D4B3C", 12, 90, 3, "Dwarf whale oil, still tight after all these years. Open it on dry ground.")
find("DrownedAmphora", "Drowned Amphora", "common", "flask", "#A2745A", 5, 45, 5, "Orchard clay with the stopper waxed in. Something moves inside when you tilt it.")
find("RedCoral", "Red Coral", "uncommon", "horn", "#8E3B3A", 0.6, 60, 20, "It grows a finger's width in a lifetime, and only where the light is almost gone.")
find("BlackPearl", "Black Pearl", "rare", "gem", "#3E4650", 0.1, 380, 10, "Clams below the light make these. Hold it to a lamp and there is green in it.")
find("StormGlass", "Storm-glass", "rare", "gem", "#8FB4C6", 1, 260, 10, "Lightning went into the sand here and stayed. It hums before bad weather.")
find("OldHackSilver", "Drowned Hack-silver", "uncommon", "coin", "#A9ABA6", 1.5, 110, 20, "Arm rings and coins chopped up for their weight. Nobody asked the silver whose it was.")
find("BoneScrimshaw", "Sailor's Scrimshaw", "rare", "bone", "#C9BFA6", 0.8, 210, 5, "A dwarf whale's tooth, carved on a long watch: a door, a table, a plate set for one.")
find("TollCoin", "Tolled Coin", "rare", "coin", "#B9A36A", 0.2, 150, 50, "Given to the sea with a fish and a name. It was never yours.")
find("LapisIdol", "Lapis Votive", "legendary", "charm", "#2F4F86", 3, 1900, 1, "A small blue figure with its hands folded. Its eyes are shell, and they are very patient.")
find("AbyssalPearl", "Pearl of the Black Water", "legendary", "gem", "#CFE3EA", 0.2, 2600, 1, "It gives a little cold light of its own. It is brighter on the ebb.")

-- "I will return your dead to your waters with proper words."
M.Items.DrownedName = {
	name = "Name of the Drowned", kind = "quest", rarity = "rare", stack = 10, weight = 0.1, icon = "charm", iconColor = Color3.fromHex("#9AA7A2"), caption = "A sailor's name-tag",
	desc = "A bone tag with a name cut into it. Say the words over deep water and let it go. Or sell it; there are people who buy names.",
}
M.Value.DrownedName = 160

local function gear(id: string, name: string, kind: string, rarity: string, icon: string, color: string, weight: number, value: number, stack: number, caption: string, desc: string)
	M.Items[id] = { name = name, kind = kind, rarity = rarity, stack = stack, weight = weight, icon = icon, iconColor = Color3.fromHex(color), caption = caption, desc = desc, dive = if kind == "consumable" then id else nil }
	M.Value[id] = value
end
gear("DivingStone", "Diving Stone", "consumable", "common", "ore", "#77736A", 4, 12, 5, "Diver's kit", "Flat, smooth, with a hole for the rope. Take it in your arms and you are at the bottom before you have used a breath. It stays there.")
gear("DiversLamp", "Diver's Lamp", "consumable", "uncommon", "flask", "#7A1F1A", 3, 140, 1, "Diver's kit · burns Dwarf Whale Oil", "Whale oil burns dark red under water and does not go out until it is gone. Eels hate it. Larger things are drawn to it.")
gear("DiversHook", "Diver's Hook", "material", "uncommon", "pick", "#6E6A5E", 2.5, 90, 1, "Diver's kit · carried", "Short, flat and mean. What the sea has sealed opens in less than half the time.")
gear("LiftBladder", "Lift Bladder", "consumable", "common", "bag", "#A38B6A", 0.6, 25, 10, "Diver's kit", "Tie it to the heaviest thing you found and let go. It rises to the surface and bobs there for whoever gets to it first.")
gear("AirBladder", "Air Bladder", "consumable", "uncommon", "bag", "#B79F7C", 0.6, 45, 5, "Diver's kit", "A goat's bladder full of morning air. One long breath, twenty seconds, tastes of goat.")
gear("GooseGrease", "Goose Grease", "consumable", "common", "flask", "#D8CFA8", 0.4, 18, 10, "Diver's kit", "Rubbed on thick. The cold needs twice as long to find you. So do your friends.")
gear("Lungwort", "Lungwort Tea", "consumable", "uncommon", "flask", "#6E8C6A", 0.4, 40, 10, "Diver's kit", "Bitter and grey-green. For five minutes the chest feels one size larger.")
gear("SaltDrakeSkins", "Salt-drake Skins", "material", "rare", "hide", "#3F5358", 6, 900, 1, "Diver's kit · carried, worn in the water", "Cut from the medium beasts of the Cradle and sewn with sinew. Sixty studs deeper before the sea begins to lean on you.")
gear("DeepSkins", "Deepwalker's Skins", "material", "legendary", "hide", "#22303A", 8, 4800, 1, "Diver's kit · carried, worn in the water", "Drake skin over black coral rings, as the divers of the deep-water clergy wear. The Black lets you in. It does not promise to let you out.")

M.Opens = {
	SealedCask = { { "WhaleOil", 6, 10 } },
	DrownedAmphora = { { "PathCoin", 1, 4 }, { "SeaPearl", 0, 1 } },
}
M.Items.SealedCask.dive, M.Items.DrownedAmphora.dive, M.Items.DrownedName.dive = "Open", "Open", "Name"

local COMPONENT = function(item: string) return { { type = "component", item = item } } end
M.Recipes = {
	{ output = "DivingStone", level = 1, xp = 8, category = "Diving", materials = { { "Comp_ClothWrap", 1 } }, unlock = { { type = "starter" } } },
	{ output = "GooseGrease", qty = 2, level = 4, xp = 16, category = "Diving", materials = { { "WhaleOil", 1 }, { "Comp_ClothWrap", 1 } }, unlock = { { type = "starter" } } },
	{ output = "LiftBladder", qty = 2, level = 6, xp = 22, category = "Diving", materials = { { "Comp_LeatherStrap", 1 }, { "Comp_ClothWrap", 1 } }, unlock = COMPONENT("Comp_LeatherStrap") },
	{ output = "AirBladder", level = 10, xp = 34, category = "Diving", materials = { { "Comp_LeatherStrap", 2 } }, unlock = COMPONENT("Comp_LeatherStrap") },
	{ output = "DiversHook", level = 12, xp = 44, category = "Diving", materials = { { "OldShipIron", 4 }, { "Comp_LeatherStrap", 1 } }, unlock = COMPONENT("OldShipIron") },
	{ output = "DiversLamp", level = 16, xp = 58, category = "Diving", materials = { { "CopperSheathing", 2 }, { "WhaleOil", 1 }, { "Comp_LeatherStrap", 1 } }, unlock = COMPONENT("CopperSheathing") },
	{ output = "Lungwort", qty = 2, level = 18, xp = 60, category = "Diving", materials = { { "SeaCoral", 2 }, { "Comp_ClothWrap", 1 } }, unlock = COMPONENT("SeaCoral") },
	{ output = "SaltDrakeSkins", level = 30, xp = 140, category = "Diving", materials = { { "Comp_LeatherStrap", 8 }, { "RedCoral", 4 }, { "WhaleOil", 4 } }, unlock = COMPONENT("RedCoral") },
	{ output = "DeepSkins", level = 55, xp = 420, category = "Diving", materials = { { "SaltDrakeSkins", 1 }, { "BlackPearl", 6 }, { "StormGlass", 3 }, { "RedCoral", 10 } }, unlock = COMPONENT("BlackPearl") },
}
-- old iron is straightened and forged into bars like any other
table.insert(M.Recipes, { output = "Bar_Iron", level = 8, xp = 20, category = "Diving", materials = { { "OldShipIron", 2 } }, unlock = COMPONENT("OldShipIron") })
for _, row in M.Recipes do
	(row :: any).graded = false -- a stone is a stone: kit has no grades, so its id stays the same in every pack
end

return M
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveLook', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the eye sees and the ear hears below the surface: fog that closes, colour that goes, light from above, motes, muffled sound.
-- Dependencies: DiveConfig, DiveRules (band), ElysiumTheme.Dive, QualityService, Sea. Client only. Takes the sky's Atmosphere away while the eye is under, because plain fog can close and air cannot.
-- Public: start(), step(dt, under, depth, now), light() -> 0..1 share of daylight at the eye.

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local LOOK, BANDS = Config.Look, Config.Bands

local Look = {}
local WALL = { Sides = 24, Radius = 1000, Up = 60, Down = 700 }
local SHAFT = { Length = 90, Width = 20, Spread = 60, Again = 9 }

local shown = 0 -- 0 air, 1 water
local light = 1
local air: Atmosphere?
local kept: { fogEnd: number, fogStart: number, fogColor: Color3 }?
local colour: ColorCorrectionEffect?
local muffle: EqualizerSoundEffect?
local wall: MeshPart?
local motes: ParticleEmitter?
local eyes: PointLight? -- so faint that it only gives shapes back
local nest: Part? -- an unseen part at the eye that carries motes and shafts
local shafts: { { beam: Beam, a: Attachment, b: Attachment, x: number, z: number, at: number } } = {}

-- A drum around the eye, closed below: beyond the fog the sky must not show.
local function drum(): MeshPart?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local rim: { { number } } = {}
	for i = 1, WALL.Sides do
		local a = i / WALL.Sides * math.pi * 2
		local x, z = math.cos(a) * WALL.Radius, math.sin(a) * WALL.Radius
		rim[i] = { mesh:AddVertex(Vector3.new(x, WALL.Up, z)), mesh:AddVertex(Vector3.new(x, -WALL.Down, z)) }
	end
	local middle = mesh:AddVertex(Vector3.new(0, -WALL.Down, 0))
	for i = 1, WALL.Sides do
		local a, b = rim[i], rim[i % WALL.Sides + 1]
		mesh:AddTriangle(a[1], b[1], a[2])
		mesh:AddTriangle(b[1], b[2], a[2])
		mesh:AddTriangle(a[2], b[2], middle)
	end
	local ok, made = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("DiveLook: no wall:", made)
		return nil
	end
	local part = made :: MeshPart
	part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = "DiveWall", true, false, false, false, false
	part.DoubleSided, part.Material = true, Enum.Material.SmoothPlastic
	return part
end

local function dive()
	local found = Lighting:FindFirstChildOfClass("Atmosphere")
	if found then
		air = found
		found.Parent = nil
	end
	kept = { fogEnd = Lighting.FogEnd, fogStart = Lighting.FogStart, fogColor = Lighting.FogColor }
	if wall then
		wall.Parent = workspace
	end
	if nest then
		nest.Parent = workspace
	end
	if motes then
		motes.Rate = LOOK.Motes[Quality.GetLevel()]
	end
end

local function surface()
	if air then
		air.Parent = Lighting
		air = nil
	end
	if kept then
		Lighting.FogEnd, Lighting.FogStart, Lighting.FogColor = kept.fogEnd, kept.fogStart, kept.fogColor
		kept = nil
	end
	if wall then
		wall.Parent = nil
	end
	if nest then
		nest.Parent = nil
	end
end

local function mix(depth: number, key: string): Color3
	local i, share = Rules.band(depth)
	local a, b = Theme.Dive.Bands[i], Theme.Dive.Bands[math.min(i + 1, #BANDS)]
	return a[key]:Lerp(b[key], share)
end

local function number(depth: number, key: string): number
	local i, share = Rules.band(depth)
	local a, b = BANDS[i], BANDS[math.min(i + 1, #BANDS)]
	return a[key] + (b[key] - a[key]) * share
end

local function stepShafts(eye: Vector3, now: number, day: number, tone: Color3)
	for i, s in shafts do
		if now > s.at or (Vector3.new(s.x, eye.Y, s.z) - eye).Magnitude > SHAFT.Spread * 1.6 then
			local a, r = math.random() * math.pi * 2, 14 + math.random() * SHAFT.Spread
			s.x, s.z, s.at = eye.X + math.cos(a) * r, eye.Z + math.sin(a) * r, now + SHAFT.Again * (0.6 + math.random() * 0.8)
		end
		local top = Sea.height(s.x, s.z, now)
		s.a.WorldPosition = Vector3.new(s.x, top, s.z)
		s.b.WorldPosition = Vector3.new(s.x + 16, top - SHAFT.Length, s.z + 9)
		local life = math.clamp((s.at - now) / 2, 0, 1) * (0.6 + 0.4 * math.sin(now * 1.3 + i * 2))
		s.beam.Color = ColorSequence.new(tone)
		s.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - 0.15 * life * day), NumberSequenceKeypoint.new(1, 1) })
	end
end

function Look.light(): number
	return light
end

function Look.step(dt: number, under: boolean, depth: number, now: number)
	local before = shown
	shown = math.clamp(shown + (if under then dt else -dt) / LOOK.Fade, 0, 1)
	if under and not kept then
		dive()
	elseif not under and kept then
		surface() -- the eye is out: the sky at once, the colour fades
	end
	if colour then
		colour.Enabled = shown > 0
	end
	if shown == 0 then
		if before > 0 and muffle then
			muffle.Enabled = false
		end
		return
	end
	local hour = Lighting.ClockTime
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
	light = number(depth, "light") * sun
	if colour then
		local k = shown
		colour.TintColor = Color3.new(1, 1, 1):Lerp(mix(depth, "tint"), k)
		colour.Saturation = 0.04 * k
		-- darkest in the middle waters: at the bottom the picture is dark already, and any more would leave nothing to see
		local left = number(depth, "light")
		colour.Brightness = -0.2 * (1 - left) * left * k
		colour.Contrast = 0.08 * math.min(1, left * 2) * k
	end
	if muffle then
		muffle.Enabled = true
		muffle.HighGain, muffle.MidGain, muffle.LowGain = -34 * shown, -12 * shown, 3 * shown
	end
	if not under then
		return
	end
	local eye = workspace.CurrentCamera.CFrame.Position
	local own = Theme.Dive.Region[Sea.region(eye.X, eye.Z)]
	local fog = mix(depth, "fog")
	if own then
		fog = fog:Lerp(own, 0.3 * number(depth, "light"))
	end
	fog = Color3.new(0, 0, 0):Lerp(fog, 1 - 0.75 * (1 - sun) * number(depth, "light")) -- night takes nothing from water the day never reached
	local sight = number(depth, "sight") * (0.7 + 0.3 * sun)
	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, sight * number(depth, "clear"), sight
	if wall then
		wall.Color = fog
		wall.CFrame = CFrame.new(eye.X, eye.Y + math.min(0, depth - WALL.Up + 6), eye.Z)
	end
	if nest then
		nest.CFrame = CFrame.new(eye)
		if eyes then
			eyes.Brightness = number(depth, "eyes") + LOOK.EyesNight * (1 - sun)
		end
		stepShafts(eye, now, light, mix(depth, "shaft"))
	end
end

local function build(level: number)
	for _, s in shafts do
		s.beam:Destroy()
		s.a:Destroy()
		s.b:Destroy()
	end
	table.clear(shafts)
	if not nest then
		return
	end
	for i = 1, LOOK.Shafts[level] do
		local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		a.Parent, b.Parent = nest, nest
		beam.Attachment0, beam.Attachment1, beam.FaceCamera = a, b, true
		beam.Width0, beam.Width1, beam.LightEmission, beam.LightInfluence, beam.Segments = SHAFT.Width * 0.4, SHAFT.Width * (1 + i % 3 * 0.5), 0.6, 0, 1
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = nest
		shafts[i] = { beam = beam, a = a, b = b, x = 0, z = 0, at = 0 }
	end
	if motes then
		motes.Rate = LOOK.Motes[level]
	end
end

function Look.start()
	local c = Instance.new("ColorCorrectionEffect")
	c.Name, c.Enabled, c.Parent = "DiveColour", false, Lighting
	colour = c
	local e = Instance.new("EqualizerSoundEffect")
	e.Name, e.Enabled, e.Parent = "DiveMuffle", false, SoundService
	muffle = e
	local n = Instance.new("Part")
	n.Name, n.Anchored, n.CanCollide, n.CanTouch, n.CanQuery, n.Transparency = "DiveEye", true, false, false, false, 1
	n.Size = Vector3.new(70, 40, 70)
	nest = n
	local p = Instance.new("ParticleEmitter")
	p.Color, p.LightEmission, p.LightInfluence = ColorSequence.new(Theme.Dive.Mote), 0.2, 0.6
	p.Size = NumberSequence.new(0.09, 0.05)
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 1) })
	p.Lifetime, p.Speed, p.SpreadAngle = NumberRange.new(5, 9), NumberRange.new(0.2, 0.8), Vector2.new(180, 180)
	p.Shape, p.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	p.Parent = n
	motes = p
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = Theme.Dive.Eyes, LOOK.EyesRange, 0, false
	l.Parent = n
	eyes = l
	build(Quality.GetLevel())
	Quality.OnChanged(build)
	task.spawn(function()
		wall = drum() -- made once, off the first frame
	end)
end

return Look
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveLife', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: life in the sea that is only looked at: schools of fish and jellyfish that carry their own light, seen by divers and from a ship above.
-- Dependencies: DiveConfig.Life, DiveSites, ElysiumTheme.Dive.Life, QualityService, Sea, SeaClear.tone and SeaRender.below (optional: what a ship sees of it); ReplicatedStorage.DiveMeshes (Fish, JellyBell, JellyArms1..3). Client only.
-- Public: step(dt, now, under), count() -> fish, jellies; fromAbove(colour, shines, x, y, z, under, now) -> the colour a ship sees; maths: beat(t, seed) -> draws together 0..1, pushed on; swim(school, k, t) -> position; hash(a, b), ride(y, bed, level); home(i, j) -> what lives in a square of the sea.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local LIFE = Config.Life

local Life = {}

export type School = { x: number, y: number, z: number, wide: number, round: number, turn: number, seed: number, size: number, light: boolean }
export type Jelly = { x: number, y: number, z: number, r: number, seed: number, tint: number }
type Home = { school: School?, jellies: { Jelly }, bed: number } -- heights are those of high water; bed = the ground there

local function hash(a: number, b: number): number
	return (math.sin(a * 127.1 + b * 311.7) * 43758.5453) % 1
end

Life.hash = hash

---------------------------------------------------------------------- where they live: the same squares hold the same life for everybody

function Life.home(i: number, j: number): Home
	local cell = LIFE.Cell
	local x, z = (i + 0.2 + 0.6 * hash(i, j)) * cell, (j + 0.2 + 0.6 * hash(j + 5, i)) * cell
	local home: Home = { jellies = {}, bed = -math.huge }
	if not Sea.covers(x, z) then
		return home
	end
	local bed = Sites.floor(x, z, Sea.bed(x, z))
	if bed > LIFE.Shallow then
		return home
	end
	home.bed = bed
	local reef = Sea.region(x, z) == "reefs"
	local h = hash(i + 3, j + 9)
	if h < (if reef then LIFE.SchoolsReef else LIFE.Schools) then
		local wide = 7 + 5 * hash(j, i + 2)
		-- half of them just under the surface, where a ship sees them; the rest over the ground
		local y = if hash(i, j + 4) < 0.5 then -(14 + 12 * hash(i + 1, j)) else bed + 10 + 12 * hash(i + 1, j)
		home.school = {
			x = x, y = math.max(math.min(y, -14), bed + 6), z = z, wide = wide, round = 14 + 10 * hash(j + 2, i),
			turn = (0.2 + 0.12 * h) * (if hash(i, j + 8) < 0.5 then -1 else 1), seed = hash(i + 11, j) * 100, size = 0.6 + 0.6 * hash(i, j + 1), light = hash(j + 6, i) < LIFE.LitSchools,
		}
	end
	local n = if hash(i + 21, j) < (if reef then LIFE.BloomsReef else LIFE.Blooms) then 3 + math.floor(4 * hash(i, j + 21)) else 0 -- one large, the others small, close together
	for k = 1, n do
		local a, b, c = hash(i + k, j + 31), hash(j + k, i + 37), hash(i + k * 3, j + k)
		local r = if reef then (if k == 1 then 4.5 + 2.5 * a else 2.6 + 1.4 * c) elseif k == 1 then 3 + 3 * a else 0.9 + 1.8 * c * a
		local down = if reef then math.max(10 + 16 * b, 6.5 + r) else math.max(LIFE.Deepest * (0.12 + 0.88 * b), 13 + r) -- on a reef a ship sees them; everywhere the top stays in the water while they rise and sink
		table.insert(home.jellies, { x = x + (a - 0.5) * 38, y = math.max(bed + 9, -down), z = z + (c - 0.5) * 38, r = r, seed = (a + b + c) * 50, tint = if reef then 1 + k % 2 else 1 + math.floor(h * 2.999) })
	end
	return home
end

-- What swims high goes down with the tide; what lives deep stays. At ebb there may be no water left for either.
function Life.ride(y: number, bed: number, level: number): number
	return if y > LIFE.Rides then math.max(y + math.min(0, level), bed + 6) else y
end

---------------------------------------------------------------------- how they move

-- A bell draws together quickly and opens slowly. The push is spent within the beat, so it goes on in soft steps.
function Life.beat(t: number, seed: number): (number, number)
	local x = t / (3.2 + seed % 1.6) + seed
	local n = math.floor(x)
	local p = x - n
	local together = if p < 0.28 then math.sin(p / 0.28 * math.pi / 2) else math.cos((p - 0.28) / 0.72 * math.pi / 2) ^ 1.4
	return together, n + 1 - (1 - p) ^ 2.4
end

-- It climbs beat by beat, tires, and sinks back: a slow round that never ends.
local function drift(j: Jelly, t: number): Vector3
	local _, gone = Life.beat(t, j.seed)
	local a = gone * 0.11 + j.seed
	return Vector3.new(j.x + math.cos(a) * 9 + math.sin(t * 0.21 + j.seed) * 0.8, j.y + math.sin(a * 0.7) * 4.5, j.z + math.sin(a) * 9 + math.cos(t * 0.19 + j.seed) * 0.8)
end

function Life.swim(s: School, k: number, t: number): Vector3
	local a, b, c = hash(k, s.seed), hash(s.seed, k), hash(k + 7, s.seed + 3)
	local u = t - a * LIFE.Trail -- each follows the same way a little later than the one before it
	local w = s.turn * u + s.seed
	local v = u * 0.9 + c * 6.28
	return Vector3.new(
		s.x + math.cos(w) * s.round + (b - 0.5) * s.wide * 1.6 + math.sin(v) * 0.8,
		s.y + math.sin(u * 0.4 + s.seed) * 2.4 + (c - 0.5) * s.wide * 0.7 + math.sin(v * 1.3) * 0.4,
		s.z + math.sin(w) * s.round + (a - 0.5) * s.wide * 1.6 + math.cos(v) * 0.8
	)
end

---------------------------------------------------------------------- drawing: parts from a store, moved together

type ShownSchool = { kind: "school", s: School, parts: { BasePart } }
type ShownJelly = { kind: "jelly", j: Jelly, parts: { BasePart } }
type Shown = { [string]: { school: ShownSchool?, jellies: { ShownJelly }, home: Home, high: { number }, placed: boolean? } } -- high = the heights at high water, the school first

local shown: Shown = {}
local spare: { [string]: { BasePart } } = {}
local fish, jellies = 0, 0
local folder: Folder? = nil
local clear: any = nil

-- Until the models are uploaded a round body stands in for each piece: how much of the piece's size it fills. A slim fish, a bell, a thin arm.
local PLAIN = { Fish = Vector3.new(0.22, 0.36, 0.62), JellyBell = Vector3.one, JellyArms = Vector3.new(0.3, 1.1, 0.3) }

local function part(name: string, size: Vector3): BasePart
	local kept = spare[name] and table.remove(spare[name])
	if kept then
		kept.Parent = folder
		return kept
	end
	local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
	local source = meshes and meshes:FindFirstChild(name)
	local p: BasePart
	if source and source:IsA("BasePart") then
		p = source:Clone()
	else
		p = Instance.new("Part")
		p.Size = size
		local round = Instance.new("SpecialMesh")
		round.MeshType, round.Scale = Enum.MeshType.Sphere, PLAIN[name] or PLAIN.JellyArms
		round.Parent = p
	end
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = folder
	return p
end

local function store(p: BasePart)
	p.Parent = nil
	spare[p.Name] = spare[p.Name] or {}
	table.insert(spare[p.Name], p)
end

local function putAway(key: string)
	local home = shown[key]
	shown[key] = nil
	if home.school then
		for _, p in home.school.parts do
			store(p)
		end
		fish -= #home.school.parts
	end
	for _, j in home.jellies do
		for _, p in j.parts do
			store(p)
		end
		jellies -= 1
	end
end

-- A bell is three, one in the other: a dark rim, a bright middle. What shines by itself has no shade, so one alone looks flat.
local HEARTS = { { wide = 0.76, up = 0.29 }, { wide = 0.5, up = 0.36 } }
local BRIGHT = Color3.new(0.62, 1, 1)
local function jellyTone(own: Color3, k: number): Color3
	if k == 1 then
		return own:Lerp(Theme.Dive.Life.Deep, 0.58)
	elseif k <= 4 then
		return own:Lerp(Theme.Dive.Life.Deep, 0.12 * (k - 1) - 0.02)
	end
	return if k == 5 then own:Lerp(Theme.Dive.Life.Deep, 0.3) else own:Lerp(BRIGHT, 0.45)
end

local function bringOut(key: string, home: Home, level: number)
	local made: { school: ShownSchool?, jellies: { ShownJelly }, home: Home, high: { number }, placed: boolean? } = { jellies = {}, home = home, high = {} }
	made.high[1] = if home.school then home.school.y else 0
	for k, j in home.jellies do
		made.high[k + 1] = j.y
	end
	local s = home.school
	if s then
		local n = math.min(LIFE.Each[level], LIFE.Fish[level] - fish)
		if n >= 5 then
			local parts = table.create(n)
			for k = 1, n do
				local p = part("Fish", Vector3.new(2.4, 1.7, 3.7)) -- eight slim fish in one mesh
				p.Size = Vector3.new(4.6, 3.2, 7) * s.size * (0.75 + 0.5 * hash(k, s.seed))
				p.Material = if s.light then Enum.Material.Neon else Enum.Material.SmoothPlastic
				p.Color = if s.light then Theme.Dive.Life.Glow[1 + math.floor(s.seed) % 2] else Theme.Dive.Life.Fish
				parts[k] = p
			end
			fish += n
			made.school = { kind = "school", s = s, parts = parts }
		end
	end
	for _, j in home.jellies do
		if jellies >= LIFE.Jellies[level] then
			break
		end
		local parts = { part("JellyBell", Vector3.new(2, 1, 2)) }
		for k = 1, 3 do
			parts[k + 1] = part("JellyArms" .. k, Vector3.new(1.2, 0.9, 1.2))
		end
		for k = 5, 6 do
			parts[k] = part("JellyBell", Vector3.new(2, 1, 2))
		end
		for k, p in parts do
			p.Material = Enum.Material.Neon
			p.Color = jellyTone(Theme.Dive.Life.Glow[j.tint], k)
		end
		jellies += 1
		table.insert(made.jellies, { kind = "jelly", j = j, parts = parts } :: ShownJelly)
	end
	shown[key] = made
end

local places: { BasePart }, frames: { CFrame } = {}, {}
local function move(p: BasePart, cf: CFrame)
	table.insert(places, p)
	table.insert(frames, cf)
end

local function drawSchool(d: ShownSchool, eye: Vector3, now: number, under: boolean)
	for k, p in d.parts do
		local at, next_ = Life.swim(d.s, k, now), Life.swim(d.s, k, now + 0.12)
		if under then -- it parts before a diver
			local away = at - eye
			local far = away.Magnitude
			if far < LIFE.Shy and far > 0.1 then
				local push = away * ((1 - far / LIFE.Shy) ^ 1.6 * LIFE.Push / far)
				at += push
				next_ += push
			end
		end
		move(p, CFrame.lookAt(at, next_) * CFrame.Angles(0, math.sin(now * 11 + k) * 0.07, 0))
	end
end

local function drawJelly(d: ShownJelly, now: number)
	local j = d.j
	local at = drift(j, now)
	local together = Life.beat(now, j.seed)
	local on = drift(j, now + 0.4) - drift(j, now - 0.4)
	local up = Vector3.new(on.X * 0.35, 2.4, on.Z * 0.35).Unit
	local turn = CFrame.lookAt(Vector3.zero, up:Cross(Vector3.new(0, 0, 1)), up)
	local r = j.r * (1 - 0.26 * together)
	local high = j.r * (1 + 0.22 * together)
	d.parts[1].Size = Vector3.new(r * 2, high, r * 2)
	move(d.parts[1], turn + at)
	for k, heart in HEARTS do
		local p = d.parts[k + 4]
		p.Size = Vector3.new(r * 2 * heart.wide, high * 0.6, r * 2 * heart.wide)
		move(p, turn + (at + up * (high * heart.up)))
	end
	for k = 1, 3 do -- the arms follow late, each piece later than the one above it
		local then_ = now - k * 0.32
		local drawn = Life.beat(then_, j.seed)
		local wide = j.r * (1.5 - 0.22 * k) * (1 - 0.24 * drawn)
		local long = j.r * 1.05
		d.parts[k + 1].Size = Vector3.new(wide, long, wide)
		move(d.parts[k + 1], CFrame.new(drift(j, then_) - up * (long * (k - 0.35))) * turn * CFrame.Angles(math.sin(now * 0.9 + k + j.seed) * 0.05 * k, 0, math.cos(now * 0.8 + k + j.seed) * 0.05 * k))
	end
end

-- From above, a thing takes on the water's colour the deeper it lies, by the sea's own rule: tinted, then a dark shape, then only water.
-- Under water the fog does this by itself.
function Life.fromAbove(own: Color3, shines: boolean, x: number, y: number, z: number, under: boolean, now: number): Color3
	if not clear then
		local found = ReplicatedStorage:FindFirstChild("SeaClear")
		clear = found and (require :: any)(found) or false
	end
	if under or not clear then
		return own
	end
	local sea = Theme.Sea[Sea.region(x, z)] or Theme.Sea.orchard
	return clear.tone(own, sea.deep, math.max(0, Sea.level(x, z, now) - y), shines, clear.night(Lighting.ClockTime), 0, Sea.open(x, z, now))
end

type Heart = { x: number, y: number, z: number, radius: number, colour: Color3, strength: number, core: boolean, j: Jelly?, far: number }
local hearts: { Heart } = {} -- the sea keeps this very list; only its numbers change from frame to frame
local laid = false
local render: any = nil

local function sea(): any
	if not render then -- asked again until it is there: what the game sends may arrive late
		local scripts = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerScripts")
		local found = scripts and scripts:FindFirstChild("SeaRender")
		render = found and (require :: any)(found) or false
	end
	return render
end

-- A heart follows its jellyfish, a little above the middle of the bell.
local function follow(h: Heart, now: number)
	if h.j then
		local at = drift(h.j, now)
		h.x, h.y, h.z = at.X, at.Y + 0.3 * h.j.r, at.Z
	end
end

-- The sea shows as many as the quality level allows, the first ones first: the corals, then the nearest jellyfish; on the two low levels simply the nearest.
local function layHearts(feet: { Heart }, bells: { Jelly }, glow: { Color3 }, now: number, eye: Vector3)
	for _, j in bells do
		table.insert(feet, { x = 0, y = 0, z = 0, radius = LIFE.BellHeart * j.r, colour = glow[1 + j.tint % 2], strength = 1, core = true, j = j, far = 0 })
	end
	local mixed = Quality.GetLevel() <= 1
	for _, h in feet do
		follow(h, now)
		h.far = (Vector3.new(h.x, h.y, h.z) - eye).Magnitude + (if h.core and not mixed then 1e4 else 0)
	end
	table.sort(feet, function(a, b)
		return a.far < b.far
	end)
	hearts = feet
	if #feet > 0 or laid then
		sea().hearts("dive", if #feet > 0 then feet else nil)
		laid = #feet > 0
	end
end

-- What shines deeper down is handed to the sea, which paints it into its own colours: a soft glow without edges.
local handed = false
local function tone(under: boolean, now: number, eye: Vector3)
	local night, still = if clear then clear.night(Lighting.ClockTime) else 0, Sea.level(eye.X, eye.Z, now)
	local spots = {}
	local glow = if under then Theme.Dive.Life.Glow else Theme.Sea.Glow or Theme.Dive.Life.Glow -- the violet of the divers turns red over dark water
	local function shine(x: number, y: number, z: number, radius: number, own: Color3, most: number)
		if not under then
			table.insert(spots, { x = x, y = y, z = z, radius = radius, colour = own, strength = (0.25 + 0.75 * night) * math.clamp(1.2 - (still - y) / 160, 0, 1) * most, light = true })
		end
	end
	local bells: { Jelly }, feet: { Heart } = {}, {}
	local bright = clear and sea() and sea().hearts ~= nil -- an older sea has only the broad shine
	for key, home in shown do
		if key ~= "asked" then -- down with the tide, and away where the sand falls dry
			local x, z = if home.school then home.school.s.x else home.jellies[1] and home.jellies[1].j.x, if home.school then home.school.s.z else home.jellies[1] and home.jellies[1].j.z
			if x and z then
				local water = Sea.level(x, z, now)
				if water - home.home.bed < LIFE.Least then
					putAway(key)
					continue
				end
				if home.school then
					home.school.s.y = Life.ride(home.high[1], home.home.bed, water)
				end
				for k, d in home.jellies do
					d.j.y = Life.ride(home.high[k + 1], home.home.bed, water)
				end
			end
		end
		local s = home.school
		if s then
			local own = if s.s.light then glow[1 + math.floor(s.s.seed) % 2] else Theme.Dive.Life.Fish
			local c = Life.fromAbove(own, s.s.light, s.s.x, s.s.y, s.s.z, under, now)
			for _, p in s.parts do
				p.Color = c
			end
		end
		for _, d in home.jellies do
			local own = glow[if under then d.j.tint else 1 + d.j.tint % 2] -- from a ship a rose shine looks like blood in the water
			table.insert(bells, d.j)
			for k, p in d.parts do
				p.Color = Life.fromAbove(jellyTone(own, k), true, d.j.x, d.j.y, d.j.z, under, now)
			end
		end
	end
	local site = Sites.near(eye.X, eye.Z, LIFE.Near)
	if site and site.glow then
		for i = 1, math.min(LIFE.Glows, #site.glow) do -- a light without a source looks wrong: few of them, each exactly on its own corals
			local g = site.glow[i]
			local x, z = Sites.place(site, g.x, g.z)
			shine(x, site.floor + g.y, z, LIFE.GlowWide, glow[g.tint], LIFE.Shine)
			table.insert(feet, { x = x, y = site.floor + g.y - LIFE.FootDown, z = z, radius = LIFE.FootWide, colour = glow[g.tint], strength = LIFE.FootShine, core = false, far = 0 })
		end
		-- without the hearts the two largest jellyfish carry a small light of their own
		table.sort(bells, function(a, b)
			return a.r > b.r
		end)
		for i = 1, if bright then 0 else math.min(LIFE.Bells, #bells) do
			local at = drift(bells[i], now)
			shine(at.X, at.Y, at.Z, LIFE.BellWide, glow[1 + bells[i].tint % 2], LIFE.BellShine)
		end
	end
	if clear and (handed or #spots > 0) then
		if sea() then
			sea().below("dive", if #spots > 0 then spots else nil)
		end
		handed = #spots > 0
	end
	if bright then
		layHearts(if under then {} else feet, if under then {} else bells, glow, now, eye)
	end
end

-- A few soft lights on stone and water, where a bell or a glowing coral is nearest to the eye; they move from one to the next.
type Lit = { at: Vector3, r: number, tint: number }
local lit: { { part: BasePart, light: PointLight } } = {}
local function lamps(eye: Vector3, level: number)
	local near: { Lit } = {}
	local function offer(at: Vector3, r: number, tint: number)
		if (at - eye).Magnitude < LIFE.LightRange then
			table.insert(near, { at = at, r = r, tint = tint })
		end
	end
	for _, home in shown do
		for _, d in home.jellies do
			offer(d.parts[1].Position, 9 + d.j.r * 4, d.j.tint)
		end
	end
	local site = Sites.near(eye.X, eye.Z, LIFE.LightRange)
	if site and site.glow then
		for _, g in site.glow do
			local x, z = Sites.place(site, g.x, g.z)
			offer(Vector3.new(x, site.floor + g.y + 2, z), 20, g.tint)
		end
	end
	table.sort(near, function(a, b)
		return (a.at - eye).Magnitude < (b.at - eye).Magnitude
	end)
	for n = 1, math.max(#lit, LIFE.Lights[level]) do
		local want = if n <= LIFE.Lights[level] then near[n] else nil
		local have = lit[n]
		if want and not have then
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency, p.Size = true, false, false, false, false, 1, Vector3.one
			local l = Instance.new("PointLight")
			l.Shadows, l.Brightness = false, 1.1
			l.Parent, p.Parent = p, folder
			have = { part = p, light = l }
			lit[n] = have
		end
		if have then
			have.light.Enabled = want ~= nil
			if want then
				have.part.CFrame = CFrame.new(want.at)
				have.light.Range, have.light.Color = want.r, Theme.Dive.Life.Glow[want.tint]
			end
		end
	end
end

function Life.count(): (number, number)
	return fish, jellies
end

function Life.clear()
	for key in shown do
		putAway(key)
	end
end

local slow, frame, level = 0, 0, -1
local made: any = nil
function Life.step(dt: number, now: number, under: boolean)
	local eye = workspace.CurrentCamera.CFrame.Position
	slow -= dt
	if slow <= 0 then
		slow = 0.5
		if not folder then
			local f = Instance.new("Folder")
			f.Name, f.Parent = "DiveLife", workspace
			folder = f
		end
		local cell, range = LIFE.Cell, LIFE.Range[Quality.GetLevel()]
		if level ~= Quality.GetLevel() then
			Life.clear()
			level = Quality.GetLevel()
		end
		local wet = Sea.covers(eye.X, eye.Z) and eye.Y < LIFE.Above
		for key in shown do
			local i, j = key:match("^(-?%d+):(-?%d+)$")
			if not i then
				continue -- the one the F2 menu asked for
			end
			local dx, dz = ((tonumber(i) :: number) + 0.5) * cell - eye.X, ((tonumber(j) :: number) + 0.5) * cell - eye.Z
			if not wet or dx * dx + dz * dz > (range + cell * 0.8) ^ 2 then
				putAway(key)
			end
		end
		if wet then
			local ci, cj, reach = math.floor(eye.X / cell), math.floor(eye.Z / cell), math.ceil(range / cell)
			for ring = 0, reach do -- the nearest squares first: they get what the quality level allows
				for i = -ring, ring do
					for j = -ring, ring do
						local dx, dz = (ci + i + 0.5) * cell - eye.X, (cj + j + 0.5) * cell - eye.Z
						local key = (ci + i) .. ":" .. (cj + j)
						if math.max(math.abs(i), math.abs(j)) == ring and dx * dx + dz * dz < range * range and not shown[key] then
							local home = Life.home(ci + i, cj + j)
							if Sea.level((ci + i + 0.5) * cell, (cj + j + 0.5) * cell, now) - home.bed >= LIFE.Least + 1 then
								bringOut(key, home, level)
							end
						end
					end
				end
			end
		end
		local asked = ReplicatedStorage:GetAttribute("DiveLifeAt") -- the F2 menu: a school and jellyfish before you
		if asked ~= made then
			made = asked
			if shown.asked then
				putAway("asked")
			end
			if typeof(asked) == "Vector3" then
				local at: Vector3 = asked
				local y = at.Y - 6
				bringOut("asked", {
					bed = -math.huge,
					school = { x = at.X, y = y + 4, z = at.Z, wide = 9, round = 15, turn = 0.28, seed = 8, size = 1, light = true },
					jellies = { { x = at.X + 9, y = y, z = at.Z, r = 3, seed = 3, tint = 1 }, { x = at.X - 8, y = y + 3, z = at.Z + 6, r = 2, seed = 9, tint = 2 }, { x = at.X, y = y - 3, z = at.Z - 9, r = 4.4, seed = 21, tint = 3 } },
				}, level)
			end
		end
		tone(under, now, eye)
		lamps(eye, level)
	end
	if next(shown) == nil then
		return
	end
	for _, h in hearts do
		follow(h, now)
	end
	frame += 1
	table.clear(places)
	table.clear(frames)
	local n = 0
	for _, home in shown do
		n += 1
		local first = not home.placed -- a part from the store still stands where it was used last
		home.placed = true
		local s = home.school
		if s then
			local far = (Vector3.new(s.s.x, s.s.y, s.s.z) - eye).Magnitude > LIFE.Near
			if first or not far or (frame + n) % 4 == 0 then
				drawSchool(s, eye, now, under)
			end
		end
		for _, d in home.jellies do
			local far = (Vector3.new(d.j.x, d.j.y, d.j.z) - eye).Magnitude > LIFE.Near
			if first or not far or (frame + n) % 4 == 0 then
				drawJelly(d, now)
			end
		end
	end
	if #places > 0 then
		workspace:BulkMoveTo(places, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Life
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveBeasts', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the large quiet animals of the sea: turtles that row and glide, rays on slow wings, heavy sea bass over the ground. They are only looked at.
-- Dependencies: DiveConfig.Beasts, DiveSites, DiveLife (hash, ride, fromAbove), QualityService, Sea; ReplicatedStorage.DiveMeshes (the pieces named in Beasts.Pieces; without them nothing is drawn). Client only, nothing is sent.
-- Public: step(dt, now, under) once a frame, count(), clear(); maths: home(i, j) -> beast or nil, around(site) -> beasts, path(beast, t) -> position at high water, pieces(kind, t, seed, gait) -> { { name, CFrame } }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Life = require(here:WaitForChild("DiveLife")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local BEASTS = Config.Beasts
local PIECES = BEASTS.Pieces
local hash = Life.hash

local Beasts = {}

export type Beast = { kind: string, x: number, y: number, z: number, round: number, turn: number, seed: number, size: number, bed: number }

---------------------------------------------------------------------- where they live: the same for everybody

local function new(kind: string, x: number, y: number, z: number, round: number, a: number, b: number, bed: number): Beast
	local k = BEASTS.Kinds[kind]
	return {
		kind = kind, x = x, y = y, z = z, round = round, turn = k.speed / round * (if a < 0.5 then -1 else 1), seed = (a + b) * 50,
		size = k.size[1] + (k.size[2] - k.size[1]) * b, bed = bed,
	}
end

local function height(kind: string, bed: number, h: number): number
	local k = BEASTS.Kinds[kind]
	return if k.over then bed + k.over[1] + (k.over[2] - k.over[1]) * h else math.max(-(k.under[1] + (k.under[2] - k.under[1]) * h), bed + k.clear)
end

-- One square of the open sea holds one of them or none.
function Beasts.home(i: number, j: number): Beast?
	local cell = BEASTS.Cell
	local x, z = (i + 0.3 + 0.4 * hash(i + 2, j)) * cell, (j + 0.3 + 0.4 * hash(j, i + 6)) * cell
	if hash(i + 13, j + 5) > BEASTS.Share or not Sea.covers(x, z) or Sites.near(x, z, BEASTS.Apart) then
		return nil
	end
	local kinds = BEASTS.Regions[Sea.region(x, z)]
	local bed = Sites.floor(x, z, Sea.bed(x, z))
	if not kinds then
		return nil
	end
	local kind = kinds[1 + math.floor(hash(i, j + 17) * #kinds * 0.999)]
	if bed > -BEASTS.Kinds[kind].needs then
		return nil
	end
	local round = 38 + 22 * hash(j + 3, i)
	return new(kind, x, height(kind, bed, hash(i + 9, j)), z, round, hash(i, j + 23), hash(j + 19, i), bed)
end

-- What lives at a dive site: the swimmers of the open water circle over it, the bass round its foot, so that none goes through a wall.
function Beasts.around(site: any): { Beast }
	local list: { Beast } = {}
	for n, kind in BEASTS.Sites[site.id] or {} do
		local over = BEASTS.Kinds[kind].over ~= nil
		local deep = -site.floor > BEASTS.Roof + BEASTS.Kinds[kind].under[1]
		local round = site.radius * (if over or not deep then BEASTS.Foot else BEASTS.Above[1 + n % #BEASTS.Above])
		local h = hash(n, site.radius + site.x)
		local y = if over then height(kind, site.floor, h) elseif deep then math.max(math.min(site.floor + BEASTS.Roof + 14 * h, -BEASTS.Kinds[kind].under[1]), site.floor + BEASTS.Roof) else height(kind, site.floor, h)
		table.insert(list, new(kind, site.x, y, site.z, round, hash(n + 4, site.x), (n * 0.37 + h) % 1, site.floor))
	end
	return list
end

---------------------------------------------------------------------- how they move

-- A wide round that is never quite the same twice; the turtle climbs for air now and then.
function Beasts.path(b: Beast, t: number): Vector3
	local w = b.turn * t + b.seed
	local r = b.round * (1 + 0.08 * math.sin(w * 0.37 + b.seed) + 0.04 * math.sin(w * 1.7))
	local k = BEASTS.Kinds[b.kind]
	return Vector3.new(b.x + math.cos(w) * r, b.y + math.sin(t * k.bob[2] + b.seed) * k.bob[1], b.z + math.sin(w) * r)
end

local function piece(out: { { any } }, name: string, frame: CFrame, turn: CFrame?): CFrame
	local p = PIECES[name]
	local moved = if turn then frame * CFrame.new(p.hinge) * turn * CFrame.new(-p.hinge) else frame
	table.insert(out, { name, moved * CFrame.new(p.middle) })
	return moved
end

local ANGLES = CFrame.Angles
local MOVE: { [string]: ({ { any } }, number, number, number) -> () } = {}

-- One stroke, then a glide with the wings a little lifted; after a few strokes a longer glide. In a hurry it hardly glides.
function MOVE.turtle(out, t, seed, gait)
	local k = BEASTS.Kinds.turtle
	local p = t / k.stroke + seed
	local rows = math.clamp(math.sin(p * 2 * math.pi / k.strokes) * 2.2 + 0.9 + gait * 2, 0, 1)
	local x = math.min(p % 1 / (1 - k.glide * (1 - 0.6 * math.clamp(gait, 0, 1))), 1)
	local e = math.sin(x * math.pi) ^ 2 * rows -- nothing turns while it glides
	local a = x * x * (3 - 2 * x) * 2 * math.pi
	local flap, twist, sweep = 0.12 + 0.62 * math.sin(a) * rows, 0.38 * math.cos(a) * e, 0.14 * math.cos(a) * e
	local body = ANGLES(0.05 * math.sin(a) * rows, 0, 0.03 * math.sin(p * 1.9))
	piece(out, "TurtleBody", body)
	piece(out, "TurtleFlipper", body, ANGLES(0, sweep, flap) * ANGLES(-twist, 0, 0))
	piece(out, "TurtleFlipperL", body, ANGLES(0, -sweep, -flap) * ANGLES(-twist, 0, 0))
end

-- A slow wave runs through the wings: outward, the tip after the root, and from front to back, the front edge ahead of the hind one.
function MOVE.ray(out, t, seed, gait)
	local k = BEASTS.Kinds.ray
	local a = (t / k.stroke + seed) * 2 * math.pi
	local much = 0.72 + 0.28 * math.sin(a * 0.13 + seed) + gait * 0.3
	local root, tip = 0.06 + 0.30 * much * math.sin(a), 0.05 + 0.46 * much * math.sin(a - 1.05)
	local near, far = k.wave * 0.45 * much * math.cos(a), k.wave * much * math.cos(a - 1.05)
	local body = CFrame.new(0, -0.22 * much * math.sin(a), 0) * ANGLES(0.05 * much * math.cos(a), 0, 0)
	piece(out, "RayBody", body)
	piece(out, "RayOuter", piece(out, "RayInner", body, ANGLES(near, 0, root)), ANGLES(far, 0, tip))
	piece(out, "RayOuterL", piece(out, "RayInnerL", body, ANGLES(near, 0, -root)), ANGLES(far, 0, -tip))
end

-- A heavy body: the head hardly moves, the tail does the work.
function MOVE.bass(out, t, seed, gait)
	local a = (t / BEASTS.Kinds.bass.stroke + seed) * 2 * math.pi
	local much = 0.75 + 0.25 * math.sin(a * 0.17) + gait
	local front = piece(out, "BassFront", ANGLES(0, 0.05 * much * math.sin(a), 0.03 * math.sin(a * 0.4)))
	local middle = piece(out, "BassMiddle", front, ANGLES(0, 0.13 * much * math.sin(a - 0.8), 0))
	piece(out, "BassTail", middle, ANGLES(0, 0.30 * much * math.sin(a - 1.7), 0))
end

-- Where every piece of an animal is, in studs of the model, seen from its middle. gait = 0 at ease, 1 hurrying away.
function Beasts.pieces(kind: string, t: number, seed: number, gait: number): { { any } }
	local out = {}
	MOVE[kind](out, t, seed, gait)
	return out
end

---------------------------------------------------------------------- drawing

type Shown = { b: Beast, parts: { BasePart }, off: Vector3, gait: number, beat: number, far: number, placed: boolean }
local shown: { [string]: Shown } = {}
local spare: { [string]: { BasePart } } = {}
local folder: Folder? = nil
local living = 0

local function part(name: string, size: number): BasePart?
	local kept = spare[name] and table.remove(spare[name])
	if not kept then
		local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
		local source = meshes and meshes:FindFirstChild(name)
		if not source or not source:IsA("BasePart") then
			return nil
		end
		local p = source:Clone()
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = name, true, false, false, false, false
		kept = p
	end
	local p = kept :: BasePart
	p.Size = PIECES[name].size * size
	p.Parent = folder
	return p
end

local function putAway(key: string)
	local s = shown[key]
	shown[key] = nil
	living -= 1
	for _, p in s.parts do
		p.Parent = nil
		spare[p.Name] = spare[p.Name] or {}
		table.insert(spare[p.Name], p)
	end
end

local function bringOut(key: string, b: Beast, most: number)
	if living >= most then
		return
	end
	local parts: { BasePart } = {}
	for _, one in Beasts.pieces(b.kind, 0, b.seed, 0) do
		local p = part(one[1], b.size)
		if not p then
			for _, had in parts do
				had:Destroy()
			end
			return -- its models are not uploaded yet
		end
		table.insert(parts, p)
	end
	living += 1
	shown[key] = { b = b, parts = parts, off = Vector3.zero, gait = 0, beat = 0, far = 0, placed = false }
end

function Beasts.count(): number
	return living
end

function Beasts.clear()
	for key in shown do
		putAway(key)
	end
end

local moving: { BasePart }, places: { CFrame } = {}, {}

local function where(b: Beast, t: number, now: number): Vector3
	local at = Beasts.path(b, t)
	local k = BEASTS.Kinds[b.kind]
	local ground = Sites.floor(at.X, at.Z, Sea.bed(at.X, at.Z)) + k.clear * b.size
	local top = Sea.level(at.X, at.Z, now) - BEASTS.Top * b.size
	return Vector3.new(at.X, math.min(math.max(if k.over then at.Y else Life.ride(at.Y, b.bed, Sea.level(at.X, at.Z, now)), ground), top), at.Z)
end

local function draw(s: Shown, dt: number, now: number, swimmer: Vector3?)
	local b = s.b
	local at, on = where(b, now, now), where(b, now + 0.6, now)
	-- it keeps its distance from a diver, without haste
	local want, hurry = Vector3.zero, 0
	if swimmer then
		local away = at - swimmer
		local near = 1 - away.Magnitude / (BEASTS.Shy + 4 * b.size)
		if near > 0 then
			want, hurry = Vector3.new(away.X, math.max(0, away.Y) * 0.5, away.Z).Unit * BEASTS.Push * near, near
		end
	end
	local ease = 1 - math.exp(-dt * 1.1)
	local before = s.off
	s.off += (want - s.off) * ease
	s.gait += (hurry - s.gait) * ease
	s.beat += dt * (1 + 0.9 * s.gait) -- the strokes quicken without a jump
	at += s.off
	local way = on - at + s.off + (s.off - before) / math.max(dt, 1e-3) * 0.6
	if way.Magnitude < 0.05 then
		way = Vector3.new(0, 0, -1)
	end
	way = Vector3.new(way.X, math.clamp(way.Y, -0.5 * math.sqrt(way.X * way.X + way.Z * way.Z) - 0.01, 0.5 * math.sqrt(way.X * way.X + way.Z * way.Z) + 0.01), way.Z)
	local k = BEASTS.Kinds[b.kind]
	local frame = CFrame.lookAt(at, at + way) * ANGLES(0, 0, k.bank * (if b.turn > 0 then -1 else 1))
	for n, one in Beasts.pieces(b.kind, s.beat + b.seed, b.seed, s.gait) do
		local c = one[2] :: CFrame
		table.insert(moving, s.parts[n])
		table.insert(places, frame * (c.Rotation + c.Position * b.size))
	end
end

local WHITE = Color3.new(1, 1, 1) -- the colours sit in the corners of the models
local slow, frame, level, asked = 0, 0, -1, nil :: any

local function look(now: number, under: boolean, eye: Vector3)
	if not folder then
		local f = Instance.new("Folder")
		f.Name, f.Parent = "DiveBeasts", workspace
		folder = f
	end
	if level ~= Quality.GetLevel() then
		Beasts.clear()
		level = Quality.GetLevel()
	end
	local most, range = BEASTS.Most[level], BEASTS.Range[level]
	local wet = Sea.covers(eye.X, eye.Z) and eye.Y < Config.Life.Above
	for key, s in shown do
		local at = where(s.b, now, now)
		s.far = (at - eye).Magnitude
		local shallow = Sea.level(at.X, at.Z, now) - s.b.bed < BEASTS.Kinds[s.b.kind].clear * s.b.size + BEASTS.Top * s.b.size + 4
		if not wet or shallow or s.far > range + 30 then
			putAway(key)
		else
			local c = Life.fromAbove(WHITE, false, at.X, at.Y, at.Z, under, now)
			for _, p in s.parts do
				p.Color = c
			end
		end
	end
	local wanted = ReplicatedStorage:GetAttribute("DiveBeastAt") -- the F2 menu: { kind } @ place
	if wanted ~= asked then
		asked = wanted
		if shown.asked then
			putAway("asked")
		end
		local kind = ReplicatedStorage:GetAttribute("DiveBeast")
		if typeof(wanted) == "Vector3" and type(kind) == "string" and BEASTS.Kinds[kind] then
			local at: Vector3 = wanted
			bringOut("asked", { kind = kind, x = at.X, y = at.Y, z = at.Z, round = 16, turn = BEASTS.Kinds[kind].speed / 16, seed = 3, size = 1, bed = -math.huge }, math.huge)
		end
	end
	if not wet then
		return
	end
	local function offer(key: string, b: Beast)
		if not shown[key] and (where(b, now, now) - eye).Magnitude < range then
			bringOut(key, b, most)
		end
	end
	for _, site in Sites.Sites do
		if (site.x - eye.X) ^ 2 + (site.z - eye.Z) ^ 2 < (site.radius * 1.2 + range) ^ 2 then
			for n, b in Beasts.around(site) do
				offer(site.id .. n, b)
			end
		end
	end
	local ci, cj = math.floor(eye.X / BEASTS.Cell), math.floor(eye.Z / BEASTS.Cell)
	for i = ci - 2, ci + 2 do
		for j = cj - 2, cj + 2 do
			local b = Beasts.home(i, j)
			if b then
				offer(i .. ":" .. j, b)
			end
		end
	end
end

-- Your own diver: every client makes its animals shy of its own player only, so nothing has to be sent.
local function diver(under: boolean): Vector3?
	local body = under and Players.LocalPlayer.Character
	local root = body and body:FindFirstChild("HumanoidRootPart")
	return if root then (root :: BasePart).Position else nil
end

function Beasts.step(dt: number, now: number, under: boolean)
	local eye = workspace.CurrentCamera.CFrame.Position
	slow -= dt
	if slow <= 0 then
		slow = 0.5
		look(now, under, eye)
	end
	if living == 0 then
		return
	end
	frame += 1
	local swimmer = diver(under)
	table.clear(moving)
	table.clear(places)
	for _, s in shown do
		if s.far < BEASTS.Near or not s.placed or frame % 3 == 0 then
			draw(s, if s.far < BEASTS.Near or not s.placed then dt else dt * 3, now, swimmer)
			s.placed = true
		end
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Beasts
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveEel', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: draws the reef eel (a moray): its skinned mesh stands in the middle of its burrow and moves by MorayMotion; the server says only when, where to and how far it strikes.
-- Dependencies: MorayMotion, MorayRig (animation thread), DiveConfig.Eel, QualityService; ReplicatedStorage.DiveMeshes.Moray and .Moray_Mid (MeshParts with bones). Client only.
-- Public: new(burrow, folder) -> eel; step(eel, dt, now, eye, lampNear) ; drop(eel). The burrow is the server's part "DiveEel" with the attributes Warned, Aim, Reach.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Motion = require(ReplicatedStorage:WaitForChild("MorayMotion")) :: any
local Rig = require(ReplicatedStorage:WaitForChild("MorayRig")) :: any
local EEL = Config.Eel
local LASTS = Motion.Strike.frames / 60

local DiveEel = {}

export type Eel = { burrow: BasePart, folder: Instance, state: any, name: string?, mesh: MeshPart?, bones: { [string]: Bone }, wait: number }

function DiveEel.new(burrow: BasePart, folder: Instance): Eel
	return { burrow = burrow, folder = folder, state = Motion.new(Rig.Parts, burrow.Position.X + burrow.Position.Z), bones = {}, wait = 0 }
end

function DiveEel.drop(e: Eel)
	if e.mesh then
		e.mesh:Destroy()
	end
	e.mesh, e.name = nil, nil
	table.clear(e.bones)
end

-- The nearer mesh or the lighter one. The models may not be there yet: then nothing is drawn, and the bite's warning on the HUD still tells.
local function choose(e: Eel, far: number)
	local near = far < EEL.Fine[Quality.GetLevel()] * (if e.name == "Moray" then 1.1 else 1)
	local name = if near then "Moray" else "Moray_Mid"
	if name == e.name then
		return
	end
	local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
	local source = meshes and meshes:FindFirstChild(name)
	if not source or not source:IsA("MeshPart") then
		return
	end
	DiveEel.drop(e)
	local mesh = source:Clone()
	mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery = true, false, false, false
	for _, bone in mesh:GetDescendants() do
		if bone:IsA("Bone") then
			e.bones[bone.Name] = bone
		end
	end
	local root = e.bones.Root
	-- upright, its Root in the middle of the opening; this part is never turned, the movement turns by itself
	mesh.CFrame = CFrame.new(e.burrow.Position) * (if root then root.CFrame:Inverse() else CFrame.new())
	mesh.Parent = e.folder
	e.mesh, e.name = mesh, name
end

function DiveEel.step(e: Eel, dt: number, now: number, eye: Vector3, nearest: Vector3?, lamp: boolean)
	local far = (e.burrow.Position - eye).Magnitude
	if far > EEL.Drawn then
		if e.mesh then
			DiveEel.drop(e)
		end
		return
	end
	e.wait -= dt
	if e.wait <= 0 then
		e.wait = 0.5
		choose(e, far)
	end
	if not e.mesh then
		return
	end
	local warned = e.burrow:GetAttribute("Warned")
	local since: number? = if type(warned) == "number" and warned > 0 then now - warned else nil
	if since and (since < 0 or since > LASTS) then
		since = nil
	end
	local pose = Motion.update(e.state, dt, {
		since = since, aim = e.burrow:GetAttribute("Aim"), reach = e.burrow:GetAttribute("Reach"),
		look = nearest and nearest - e.burrow.Position, lamp = lamp,
	})
	for name, turn in pose do
		local bone = e.bones[name]
		if bone then
			bone.Transform = turn
		end
	end
end

return DiveEel
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveScene', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the things a diver sees: the sea floor, the sites' models, weed, lamps, bubbles, eels, fish and jellyfish (through DiveEel and DiveLife), lift bladders, splashes.
-- Dependencies: DiveSites, DiveEel, DiveLife, DiveConfig, ElysiumTheme.Dive, QualityService, Sea; ReplicatedStorage.DiveModels (one Model per site.model, pivot on the floor in its middle; <model>_Low is the light one), ShipClient.Wakes. Client only.
-- Public: start(), step(dt, now, under), splash(position, strength), shipNear(position) -> boolean, kit(kit) (shortens holds with a diver's hook).

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Eel = require(here:WaitForChild("DiveEel")) :: any
local Life = require(here:WaitForChild("DiveLife")) :: any
local Beasts = require(here:WaitForChild("DiveBeasts")) :: any
local LOOK, EEL, LIFT = Config.Look, Config.Eel, Config.Lift

local Scene = {}
local FLOOR = { Cells = { [0] = 20, 28, 36, 44 }, Cell = 16, Snap = 64, Rows = 6, Under = 0.8, Ashore = 3 } -- Rows = rows of corners set a frame; it lies Under studs below ground that was really built; Ashore = seen from the air only where less water than this stands
local WEED = { Max = { [0] = 0, 20, 45, 80 }, Cell = 22, Range = 110, Deepest = -95 }

local folder: Folder
local pry = 1

local function dark(size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.Color, p.Material = size, color, material or Enum.Material.Slate
	return p
end

local function bed(x: number, z: number): number
	return Sites.floor(x, z, Sea.bed(x, z))
end

---------------------------------------------------------------------- the floor: one mesh is shown while its twin is laid ahead of the diver

type Sheet = { mesh: EditableMesh, part: MeshPart, verts: { number }, normals: { number }, colors: { number }, x: number, z: number }
local sheets: { Sheet } = {}
local front, row, busy = 1, 0, false
local cells = 0

local function sheet(n: number): Sheet?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local s: Sheet = { mesh = mesh, part = nil :: any, verts = {}, normals = {}, colors = {}, x = 1e9, z = 1e9 }
	local half = n * FLOOR.Cell / 2
	for j = 0, n do
		for i = 0, n do
			table.insert(s.verts, mesh:AddVertex(Vector3.new(i * FLOOR.Cell - half, 0, j * FLOOR.Cell - half)))
			table.insert(s.normals, mesh:AddNormal(Vector3.yAxis))
			table.insert(s.colors, mesh:AddColor(Color3.new(1, 1, 1), 1))
		end
	end
	local function face(a: number, b: number, c: number)
		local id = mesh:AddTriangle(s.verts[a], s.verts[b], s.verts[c])
		mesh:SetFaceNormals(id, { s.normals[a], s.normals[b], s.normals[c] })
		mesh:SetFaceColors(id, { s.colors[a], s.colors[b], s.colors[c] })
	end
	for j = 0, n - 1 do
		for i = 1, n do
			local a = j * (n + 1) + i
			face(a, a + n + 1, a + 1)
			face(a + 1, a + n + 1, a + n + 2)
		end
	end
	for _, y in { -400, 100 } do -- two specks hold the box around every depth
		mesh:AddTriangle(mesh:AddVertex(Vector3.new(0, y, 0)), mesh:AddVertex(Vector3.new(0.01, y, 0)), mesh:AddVertex(Vector3.new(0, y, 0.01)))
	end
	local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("DiveScene: no sea floor:", part)
		mesh:Destroy()
		return nil
	end
	local p = part :: MeshPart
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = "DiveFloor", true, false, false, false, false
	p.Material = Enum.Material.Sand
	s.part = p
	return s
end

local function buildFloor(level: number)
	for _, s in sheets do
		s.part:Destroy()
		s.mesh:Destroy()
	end
	table.clear(sheets)
	cells, busy, front = FLOOR.Cells[level], false, 1
	for _ = 1, 2 do
		local s = sheet(cells)
		if s then
			table.insert(sheets, s)
		end
	end
end

local function layRow(s: Sheet, j: number)
	local n, half = cells, cells * FLOOR.Cell / 2
	for i = 0, n do
		local k = j * (n + 1) + i + 1
		local x, z = s.x + i * FLOOR.Cell - half, s.z + j * FLOOR.Cell - half
		local y = bed(x, z)
		local dx, dz = bed(x + 6, z) - y, bed(x, z + 6) - y
		s.mesh:SetPosition(s.verts[k], Vector3.new(x - s.x, y - FLOOR.Under, z - s.z))
		s.mesh:SetNormal(s.normals[k], Vector3.new(-dx, 6, -dz).Unit)
		local tone = Theme.Dive.Floor[Sea.region(x, z)] or Theme.Dive.Floor.orchard
		-- a few broad strokes of light, as if a brush had laid them: never a fine net
		local stroke = math.clamp((math.noise(x * 0.011 + z * 0.004, z * 0.026 - x * 0.006, 9) - 0.12) * 6, 0, 1) * 0.24 * math.exp(y / 120)
		local grain = stroke + 0.86 + 0.14 * math.noise(x * 0.031, z * 0.031, 4) - math.min(0.35, math.sqrt(dx * dx + dz * dz) * 0.06)
		s.mesh:SetColor(s.colors[k], Color3.new(tone.R * grain, tone.G * grain, tone.B * grain))
	end
end

-- From a ship the sand would shine brown through the sea. It is drawn for divers, and for whoever walks where the tide has gone out.
local function stepFloor(eye: Vector3, under: boolean, now: number)
	if #sheets < 2 then
		return
	end
	local shownNow, next_ = sheets[front], sheets[3 - front]
	local seen = if under or Sea.level(eye.X, eye.Z, now) - bed(eye.X, eye.Z) < FLOOR.Ashore then 0 else 1
	for _, s in sheets do
		if s.part.Transparency ~= seen then
			s.part.Transparency = seen
		end
	end
	if busy then
		for _ = 1, FLOOR.Rows do
			if row > cells then
				busy = false
				next_.part.CFrame = CFrame.new(next_.x, -150, next_.z)
				next_.part.Parent, shownNow.part.Parent = folder, nil
				front = 3 - front
				return
			end
			layRow(next_, row)
			row += 1
		end
		return
	end
	local x, z = math.round(eye.X / FLOOR.Snap) * FLOOR.Snap, math.round(eye.Z / FLOOR.Snap) * FLOOR.Snap
	if x ~= shownNow.x or z ~= shownNow.z then
		next_.x, next_.z, row, busy = x, z, 0, true
	end
end

---------------------------------------------------------------------- weed: the same plants in the same places for everybody

type Plant = { parts: { Part }, x: number, y: number, z: number, tall: number, seed: number }
local plants: { [string]: Plant } = {}
local spare: { { Part } } = {}
local planted = 0

local function hash(i: number, j: number): number
	return (math.sin(i * 127.1 + j * 311.7) * 43758.5453) % 1
end

local function plant(i: number, j: number): Plant?
	local h = hash(i, j)
	if h < 0.55 then
		return nil
	end
	local x, z = (i + hash(j, i)) * WEED.Cell, (j + hash(i + 7, j)) * WEED.Cell
	local y = bed(x, z)
	if y > -9 or y < WEED.Deepest then
		return nil
	end
	local parts = table.remove(spare)
	if not parts then
		parts = {}
		for _ = 1, 3 do
			local p = Instance.new("WedgePart")
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Material = true, false, false, false, false, Enum.Material.Fabric
			table.insert(parts :: any, p)
		end
	end
	local made: Plant = { parts = parts :: any, x = x, y = y, z = z, tall = math.min(6 + h * 16, -y - 5), seed = h * 40 }
	for k, p in made.parts do
		p.Color = Theme.Dive.Weed[k]
		p.Size = Vector3.new(0.16, made.tall * (0.6 + 0.2 * k), 1.1)
		p.Parent = folder
	end
	return made
end

local function drop(key: string, p: Plant)
	plants[key] = nil
	planted -= 1
	for _, part in p.parts do
		part.Parent = nil
	end
	table.insert(spare, p.parts)
end

local function stepWeed(eye: Vector3, now: number)
	local most = WEED.Max[Quality.GetLevel()]
	for key, p in plants do
		if (p.x - eye.X) ^ 2 + (p.z - eye.Z) ^ 2 > (WEED.Range + 30) ^ 2 or planted > most then
			drop(key, p)
		end
	end
	-- a few squares looked at each time, round and round
	local reach = math.floor(WEED.Range / WEED.Cell)
	local ci, cj = math.floor(eye.X / WEED.Cell), math.floor(eye.Z / WEED.Cell)
	for n = 1, 6 do
		if planted >= most then
			break
		end
		local i, j = ci + math.random(-reach, reach), cj + math.random(-reach, reach)
		local key = i .. ":" .. j
		if not plants[key] then
			local made = plant(i, j)
			if made then
				plants[key] = made
				planted += 1
			end
		end
	end
	for _, p in plants do
		for k, part in p.parts do
			local a = p.seed + k * 2.1
			local bend = 0.16 + 0.1 * math.sin(now * 0.8 + a)
			part.CFrame = CFrame.new(p.x + math.cos(a) * 0.8, p.y - 0.4, p.z + math.sin(a) * 0.8) * CFrame.Angles(bend, a, 0.08 * math.sin(now * 0.6 + a)) * CFrame.new(0, part.Size.Y / 2, 0)
		end
	end
end

---------------------------------------------------------------------- the sites' models

local standing: { [string]: Model } = {}

-- From above a place is only hinted at: its colours are drawn towards the water's own (Roblox puts no fog inside the sea).
-- What lies there to be taken doesn't show at all: that is what the dive is for.
type Shade = { set: (Color3) -> (), own: Color3, glows: boolean, y: number }
local shades: { [Model]: { list: { Shade }, last: Color3? } } = {}

local function shadesOf(model: Model): { Shade }
	local list: { Shade } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local p: BasePart = d
			table.insert(list, { set = function(c)
				p.Color = c
			end, own = p.Color, glows = p.Material == Enum.Material.Neon, y = p.Position.Y })
		elseif d:IsA("SurfaceAppearance") then
			local s = d :: any
			table.insert(list, { set = function(c)
				s.Color = c
			end, own = s.Color, glows = false, y = (d.Parent :: BasePart).Position.Y })
		end
	end
	return list
end

local function shadeSites(under: boolean, now: number)
	for _, site in Sites.Sites do
		local model = standing[site.id]
		if not model then
			continue
		end
		local s = shades[model]
		if not s then
			s = { list = shadesOf(model), last = nil }
			shades[model] = s
		end
		local probe = Life.fromAbove(Color3.new(1, 1, 1), false, site.x, site.floor + 6, site.z, under, now)
		local last = s.last
		if not last or math.abs(probe.R - last.R) + math.abs(probe.G - last.G) + math.abs(probe.B - last.B) > 0.01 then -- tide, hour or eye have changed it
			s.last = probe
			for _, one in s.list do
				one.set(Life.fromAbove(one.own, one.glows, site.x, one.y, site.z, under, now))
			end
		end
	end
end

local covered = false
local function cover(child: Instance)
	if child:IsA("Model") and child:GetAttribute("DiveFind") then
		for _, p in child:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = if covered then 1 else 0
			end
		end
	end
end

-- another quality level may want the other version of a place: put all away, the next look brings the right one
local function changeSites()
	for id, model in standing do
		standing[id] = nil
		shades[model] = nil
		model:Destroy()
	end
end

local function stepSites(eye: Vector3)
	local models = ReplicatedStorage:FindFirstChild("DiveModels")
	if not models then
		return
	end
	for _, site in Sites.Sites do
		local near = (site.x - eye.X) ^ 2 + (site.z - eye.Z) ^ 2 < (site.radius + LOOK.Range) ^ 2
		local model = standing[site.id]
		if near and not model then
			local light = Quality.GetLevel() <= LOOK.LightUpTo and models:FindFirstChild(site.model .. "_Low")
			local source = light or models:FindFirstChild(site.model)
			if source and source:IsA("Model") then
				local copy = source:Clone()
				copy.Name = site.model
				copy:PivotTo(CFrame.new(site.x, site.floor, site.z) * CFrame.Angles(0, site.yaw, 0))
				copy.Parent = folder
				standing[site.id] = copy
			end
		elseif model and not near then
			standing[site.id] = nil
			shades[model] = nil
			model:Destroy()
		end
	end
end

---------------------------------------------------------------------- lamps and bubbles on swimmers

type Dress = { bubbles: ParticleEmitter, mouth: Attachment, lamp: Part?, light: PointLight? }
local dressed: { [Model]: Dress } = {}

local function undress(char: Model)
	local d = dressed[char]
	dressed[char] = nil
	if d then
		d.mouth:Destroy()
		if d.lamp then
			d.lamp:Destroy()
		end
	end
end

local function dress(char: Model): Dress?
	local head = char:FindFirstChild("Head")
	if not head then
		return nil
	end
	local mouth = Instance.new("Attachment")
	mouth.Name, mouth.Position = "DiveMouth", Vector3.new(0, -0.3, -0.6)
	mouth.Parent = head
	local e = Instance.new("ParticleEmitter")
	e.Color, e.LightEmission = ColorSequence.new(Theme.Dive.Bubble), 0.3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 0.3) })
	e.Transparency = NumberSequence.new(0.35, 0.8)
	e.Lifetime, e.Speed, e.Acceleration, e.SpreadAngle = NumberRange.new(1.6, 2.8), NumberRange.new(1, 2.5), Vector3.new(0, 7, 0), Vector2.new(24, 24)
	e.Enabled = false
	e.Parent = mouth
	local d: Dress = { bubbles = e, mouth = mouth }
	dressed[char] = d
	return d
end

local function stepSwimmers(eye: Vector3, now: number)
	local level = Quality.GetLevel()
	for char in dressed do
		if not char.Parent or char:GetAttribute("SeaSwim") ~= true and not char:GetAttribute("DiveLamp") then
			undress(char)
		end
	end
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char.PrimaryPart
		if char and root and (char:GetAttribute("SeaSwim") == true or char:GetAttribute("DiveLamp")) and (root.Position - eye).Magnitude < LOOK.Range then
			local d = dressed[char] or dress(char)
			if d then
				-- a breath let go every few seconds, more with a hard stroke
				local under = d.mouth.WorldPosition.Y < Sea.height(root.Position.X, root.Position.Z, now)
				local beat = (now * 0.35 + #player.Name * 0.31) % 1 < 0.22
				d.bubbles.Rate = LOOK.Bubbles[level]
				d.bubbles.Enabled = under and beat
				local lit = char:GetAttribute("DiveLamp")
				local hand = char:FindFirstChild("LeftHand")
				if type(lit) == "number" and lit > now and hand and hand:IsA("BasePart") then
					if not d.lamp then
						local lamp = dark(Vector3.new(0.8, 1, 0.8), Theme.Dive.Lamp, Enum.Material.Neon)
						lamp.Name, lamp.Anchored, lamp.Massless = "DiveLamp", false, true
						local light = Instance.new("PointLight")
						light.Color, light.Range, light.Brightness, light.Shadows = Theme.Dive.LampCast, Config.Lamp.Range, Config.Lamp.Brightness, false
						light.Parent = lamp
						local weld = Instance.new("Weld")
						weld.Part0, weld.Part1, weld.C0 = hand, lamp, CFrame.new(0, -0.9, 0)
						weld.Parent = lamp
						lamp.Parent = folder
						d.lamp, d.light = lamp, light
					end
					local left = math.clamp((lit - now) / 12, 0, 1);
					(d.light :: PointLight).Brightness = Config.Lamp.Brightness * (0.35 + 0.65 * left) * (0.94 + 0.06 * math.sin(now * 5.3))
				elseif d.lamp then
					d.lamp:Destroy()
					d.lamp, d.light = nil, nil
				end
			end
		end
	end
end

---------------------------------------------------------------------- eels, lifts, finds: the server's parts, drawn here

local eels: { [Instance]: any } = {}

-- What an eel sees: the nearest swimmer, and whether a lamp shines on it.
local function stepEel(e: any, dt: number, now: number, eye: Vector3)
	local hole = (e.burrow :: BasePart).Position
	local nearest: Vector3?, best, lamp = nil, EEL.Sees * 1.6, false
	for char, d in dressed do
		local root = char.PrimaryPart
		local far = root and (root.Position - hole).Magnitude or math.huge
		if root and far < best then
			nearest, best = root.Position, far
		end
		if d.lamp and far < EEL.Sees then
			lamp = true
		end
	end
	Eel.step(e, dt, now, eye, nearest, lamp)
end

local function came(child: Instance)
	cover(child)
	if not child:IsA("BasePart") then
		if child:IsA("Model") and child:GetAttribute("DiveFind") then
			local prompt = child:FindFirstChildWhichIsA("ProximityPrompt", true)
			local kind = Sites.Kinds[child:GetAttribute("DiveFind")]
			if prompt and kind then
				prompt.HoldDuration = kind.hold * (if kind.sealed then pry else 1)
			end
		end
		return
	end
	if child.Name ~= "DiveEel" then
		return
	end
	eels[child] = Eel.new(child, folder)
end

local function went(child: Instance)
	local e = eels[child]
	if e then
		eels[child] = nil
		Eel.drop(e)
	end
end

local function stepLifts(finds: Instance, now: number)
	for _, part in finds:GetChildren() do
		if part.Name == "DiveLift" and part:IsA("BasePart") then
			local y0, t0 = part:GetAttribute("Y0"), part:GetAttribute("T0")
			if type(y0) == "number" and type(t0) == "number" then
				local p = part.Position
				part.CFrame = CFrame.new(p.X, math.min(Sea.height(p.X, p.Z, now), y0 + (now - t0) * LIFT.Rise), p.Z) * CFrame.Angles(0.1 * math.sin(now), now * 0.3, 0)
			end
		end
	end
end

function Scene.kit(kit: any)
	if kit.pry == pry then
		return
	end
	pry = kit.pry
	local finds = workspace:FindFirstChild("DiveFinds")
	if finds then
		for _, child in finds:GetChildren() do
			if child:IsA("Model") then
				came(child)
			end
		end
	end
end

---------------------------------------------------------------------- splashes, ships

local splashPart: Part, splashDrops: ParticleEmitter, splashRing: ParticleEmitter

function Scene.splash(at: Vector3, strength: number)
	splashPart.CFrame = CFrame.new(at)
	local level = Quality.GetLevel()
	splashDrops.Speed = NumberRange.new(8 + 14 * strength, 14 + 26 * strength)
	splashDrops:Emit(math.floor((6 + 34 * strength) * (0.4 + 0.2 * level)))
	splashRing:Emit(1)
end

local function buildSplash()
	splashPart = dark(Vector3.new(3, 0.2, 3), Theme.Sea.foam)
	splashPart.Name, splashPart.Transparency = "DiveSplash", 1
	splashPart.Parent = folder
	local function emitter(size: NumberSequence, life: NumberRange): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Color, e.Size, e.Lifetime, e.Rate = ColorSequence.new(Theme.Sea.foam), size, life, 0
		e.Transparency = NumberSequence.new(0.2, 1)
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = splashPart
		return e
	end
	splashDrops = emitter(NumberSequence.new(0.35, 0.12), NumberRange.new(0.5, 1.1))
	splashDrops.Acceleration, splashDrops.SpreadAngle = Vector3.new(0, -60, 0), Vector2.new(38, 38)
	splashRing = emitter(NumberSequence.new(2, 11), NumberRange.new(1.4, 1.4))
	splashRing.Orientation, splashRing.Speed = Enum.ParticleOrientation.VelocityPerpendicular, NumberRange.new(0.01)
end

local wakes: any
function Scene.shipNear(at: Vector3): boolean
	if not wakes then
		local ships = ReplicatedStorage:FindFirstChild("Ships")
		local client = ships and ships:FindFirstChild("ShipClient")
		wakes = client and (require :: any)(client).Wakes or false
	end
	for _, w in wakes or {} do
		local reach = w.length / 2 + Config.Climb.ShipReach
		if (w.x - at.X) ^ 2 + (w.z - at.Z) ^ 2 < reach * reach then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------- frame

local slow = 0
function Scene.step(dt: number, now: number, under: boolean)
	local eye = workspace.CurrentCamera.CFrame.Position
	local finds = workspace:FindFirstChild("DiveFinds")
	slow -= dt
	local often = slow <= 0
	if often then
		slow = 0.5
		stepSites(eye)
		shadeSites(under, now)
	end
	if finds and covered == under then
		covered = not under
		for _, child in finds:GetChildren() do
			cover(child)
		end
	end
	stepSwimmers(eye, now)
	if finds then
		stepLifts(finds, now)
	end
	if not Sea.covers(eye.X, eye.Z) or eye.Y > 60 then
		return
	end
	stepFloor(eye, under, now)
	Life.step(dt, now, under)
	Beasts.step(dt, now, under)
	if under then
		stepWeed(eye, now)
		for _, e in eels do
			stepEel(e, dt, now, eye)
		end
	end
end

function Scene.start()
	folder = Instance.new("Folder")
	folder.Name = "DiveScene"
	folder.Parent = workspace
	buildSplash()
	Quality.OnChanged(changeSites)
	task.spawn(function()
		buildFloor(Quality.GetLevel())
		Quality.OnChanged(buildFloor)
	end)
	task.spawn(function()
		local finds = workspace:WaitForChild("DiveFinds")
		finds.ChildAdded:Connect(function(child)
			task.defer(came, child)
		end)
		finds.ChildRemoved:Connect(went)
		for _, child in finds:GetChildren() do
			came(child)
		end
	end)
end

return Scene
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveHud', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the diver's screen: breath, which water this is and how deep, cold, what the sea has given; one line of warning; touch buttons.
-- Dependencies: DiveConfig, DiveRules (band, limit), ElysiumUI, ElysiumTheme.Dive. Client only; hidden on land.
-- Public: start({ up, down, strong, kick }), step(dt, view), warn(text).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local DIVE = UI.Theme.Dive

local Hud = {}
local WIDTH, BOTTOM = 380, 250
local PLATE = 0.35 -- lighter than the theme's own plate: the sea stays in sight
local STEP = 0.1 -- the numbers change ten times a second at most

local gui: ScreenGui
local breath: any, cold: any
local waterName: TextLabel, depthText: TextLabel, line: TextLabel, given: TextLabel
local buttons: Frame
local linePlate: Frame -- under the warning, so that it is read against any water
local wait, said, saidUntil = 0, "", 0
local low = false

local function set(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

function Hud.warn(text: string)
	said, saidUntil = text, os.clock() + 3
end

-- The one thing the diver must know now.
local function warning(v: any): string
	if os.clock() < saidUntil then
		return said
	elseif v.held then
		return ("The water pushes you out. %s is still here."):format(v.held)
	elseif v.under and v.breath <= 0 then
		return "Up. Now."
	elseif v.turn then
		return if v.broken then "Turn back now. The deep is breaking your ribs." elseif v.squeezed > 0 then "Turn back now. You are too deep for these lungs." else "Turn back now. This breath only just reaches the air."
	elseif v.squeezed > Config.Pressure.HurtFrom then
		return "Your ribs are giving way."
	elseif v.under and v.breath < v.full * Config.Breath.Low then
		return "Your chest is burning."
	elseif v.squeezed > 0 then
		return "The sea leans on you. Every breath is shorter here."
	elseif v.cold >= 1 then
		return "You have stopped shivering."
	elseif v.cold > Config.Cold.Numb then
		return "You can't feel your hands."
	end
	return ""
end

function Hud.step(dt: number, v: any)
	local show = v.swimming or (v.rules ~= nil and v.breath < v.full * 0.98)
	if gui.Enabled ~= show then
		gui.Enabled = show
	end
	if not show then
		return
	end
	wait -= dt
	if wait > 0 then
		return
	end
	wait = STEP
	local share = v.breath / math.max(v.full, 1)
	breath.set(share)
	local isLow = v.turn or v.under and share < Config.Breath.Low
	if isLow ~= low then
		low = isLow
		breath.fill.BackgroundColor3 = if low then DIVE.Low else DIVE.Breath
	end
	cold.set(v.cold)
	cold.frame.Visible = v.cold > 0.02
	set(waterName, Config.Bands[(Rules.band(v.depth))].name)
	set(depthText, tostring(math.floor(v.depth + 0.5)))
	set(line, warning(v))
	linePlate.Visible = line.Text ~= ""
	linePlate.BackgroundTransparency = if v.turn then PLATE * (0.5 + 0.5 * math.cos(os.clock() * 6)) else PLATE -- the one that saves a life beats like a heart
	local left = Config.Given.Finds - v.taken
	set(given, if v.taken == 0 then "" elseif left > 0 then ("%d more is given"):format(left) elseif left == 0 then "No more is given" else ("%d more than was given"):format(-left))
	buttons.Visible = UI.isTouch() and v.swimming
end

local function touch(text: string, y: number, x: number, down: (boolean) -> ())
	local b = UI.button(text, nil, { Size = UDim2.fromOffset(104, 72), Position = UDim2.new(1, x, 1, y), AnchorPoint = Vector2.new(1, 1), Parent = buttons })
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			down(true)
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			down(false)
		end
	end)
end

function Hud.start(on: { up: (boolean) -> (), down: (boolean) -> (), strong: () -> (), kick: () -> () })
	local root, screen = UI.screen("Dive", 4)
	gui = screen
	gui.Enabled = false
	local box = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -BOTTOM), Size = UDim2.fromOffset(WIDTH, 92), Parent = root })
	-- a dark plate, so the words stand out against bright water and pale sand
	UI.new("Frame", { BackgroundColor3 = UI.Theme.Color.HudPlate, BackgroundTransparency = PLATE, Position = UDim2.fromOffset(-12, -6), Size = UDim2.new(1, 24, 0, 60), ZIndex = 0, Parent = box })
	linePlate = UI.new("Frame", { BackgroundColor3 = UI.Theme.Color.HudPlate, BackgroundTransparency = PLATE, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -8), Size = UDim2.fromOffset(WIDTH + 40, 30), Visible = false, ZIndex = 0, Parent = box })
	line = UI.text("Prose", "", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(WIDTH + 200, 30), TextXAlignment = Enum.TextXAlignment.Center, Parent = box })
	waterName = UI.text("HudLabel", "", { Size = UDim2.new(0.6, 0, 0, 22), Parent = box })
	depthText = UI.text("HudValue", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, Parent = box })
	breath = UI.bar(DIVE.Breath, 10, { Position = UDim2.fromOffset(0, 28), Parent = box })
	cold = UI.bar(DIVE.Cold, 4, { Position = UDim2.fromOffset(0, 43), Parent = box })
	cold.set(0)
	given = UI.text("Small", "", { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, Parent = box })
	for _, label in { line, waterName, depthText, given } do
		UI.halo(label)
	end
	buttons = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = root })
	touch("Up", -330, -40, on.up)
	touch("Down", -250, -40, on.down)
	touch("Strong", -330, -154, function(pressed)
		if pressed then
			on.strong()
		end
	end)
	touch("Kick", -250, -154, function(pressed)
		if pressed then
			on.kick()
		end
	end)
end

return Hud
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveClient', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: your own body in the water: reads keys, pad and touch, asks DiveMove how to move, drives the root; and the swimming pose of every swimmer.
-- Dependencies: DiveMove, DiveRules, SwimPose, DiveSites, DiveLook, DiveScene, DiveHud, Sea, SeaClock, Parkour.Local, DiveRemote. Called by the sea's SeaClient.
-- Public: start(), step(dt), isSwimming(), reaching() -> hands at a find?, pose(char, root, dt) -> pose? (CombatClient, for Locomotion), view (what the screen parts read).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local Move = require(here:WaitForChild("DiveMove")) :: any
local Pose = require(here:WaitForChild("SwimPose")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Look = require(here:WaitForChild("DiveLook")) :: any
local Scene = require(here:WaitForChild("DiveScene")) :: any
local Hud = require(here:WaitForChild("DiveHud")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaClock = require(ReplicatedStorage:WaitForChild("SeaClock")) :: any
local M, CLIMB = Config.Move, Config.Climb

local Client = {}

export type View = {
	swimming: boolean, under: boolean, depth: number, breath: number, full: number, cold: number, squeezed: number,
	taken: number, turn: boolean, broken: boolean, byShip: boolean, held: string?, rules: any, mode: string,
}
local view: View = { swimming = false, under = false, depth = 0, breath = 1, full = 1, cold = 0, squeezed = 0, taken = 0, turn = false, broken = false, byShip = false, held = nil, rules = nil, mode = "tread" }
Client.view = view

local player = Players.LocalPlayer
local remote: RemoteEvent
local rules: any = Rules.new(0)
local ruleEnv = { under = false, wet = false, depth = 0, effort = 0, region = "", night = false, byShip = false, kit = Rules.kit(function() return false end), breath = 1, cold = 1, press = 1, extra = 0 }
local move: any = Move.new()
local input = { x = 0, y = 0, z = 0, strong = false, kick = false, down = false, take = nil :: number?, lift = nil :: number? }
local taking: { at: Vector3, yaw: number, got: number? }? -- the find under the diver's hands; got = seconds since it came loose
local env = { y = 0, surface = 0, level = 0, slope = 0, slopeX = 0, slopeZ = 0, cx = 0, cz = 0, hx = 0, hz = 0, floor = -1e3, load = 0, armour = 0, extra = 0, speed = 1, stone = false }

local driver: { force: LinearVelocity, turn: AlignOrientation, at: Attachment, human: Humanoid, root: BasePart }?
local climb: { from: Vector3, to: Vector3, t: number, yaw: number }?
local kickAsked, jumpAsked = false, false
local strongLatch = false -- pad and touch switch it, keys hold it
local rested = 0 -- after a leap the water does not take the body back at once
local touched = { up = false, down = false }
local slow = 0

local OFF = { Enum.HumanoidStateType.Freefall, Enum.HumanoidStateType.Running, Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Landed, Enum.HumanoidStateType.Jumping, Enum.HumanoidStateType.Swimming }

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

local function parkour(): any
	local m = ReplicatedStorage:FindFirstChild("Parkour")
	local p = m and (require :: any)(m)
	return p and p.Local
end

local function hold(on: boolean)
	local p = parkour()
	if p and p.hold then
		p.hold(on, "swim")
	end
end

---------------------------------------------------------------------- into the water and out of it

local function leave(launch: Vector3?)
	local d = driver
	if not d then
		return
	end
	driver, climb, taking = nil, nil, nil
	d.force:Destroy()
	d.turn:Destroy()
	d.at:Destroy()
	view.swimming = false
	if not d.human.Parent then
		return
	end
	for _, state in OFF do
		d.human:SetStateEnabled(state, true)
	end
	d.human.AutoRotate = true
	d.human.CameraOffset = Vector3.zero
	d.human.Parent:SetAttribute("SeaSwim", nil)
	d.root.CFrame = CFrame.new(d.root.Position) * CFrame.Angles(0, move.yaw, 0)
	d.root.AssemblyAngularVelocity = Vector3.zero
	d.human:ChangeState(if launch then Enum.HumanoidStateType.Freefall else Enum.HumanoidStateType.GettingUp)
	hold(false)
	if launch then
		local p = parkour()
		if p and p.launch then
			p.launch(launch, nil, 0.3)
		else
			d.root.AssemblyLinearVelocity = launch
		end
	end
end

local function enter(human: Humanoid, root: BasePart, surface: number)
	hold(true)
	for _, state in OFF do
		human:SetStateEnabled(state, false)
	end
	human.AutoRotate = false
	human:ChangeState(Enum.HumanoidStateType.Physics)
	local at = Instance.new("Attachment")
	at.Name = "Swim"
	at.Parent = root
	local force = Instance.new("LinearVelocity")
	force.Name, force.Attachment0, force.RelativeTo = "Swim", at, Enum.ActuatorRelativeTo.World
	force.MaxForce = root.AssemblyMass * workspace.Gravity * 6
	force.VectorVelocity = root.AssemblyLinearVelocity -- it goes in at the speed it came with
	force.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Name, turn.Mode, turn.Attachment0 = "Swim", Enum.OrientationAlignmentMode.OneAttachment, at
	turn.Responsiveness, turn.MaxTorque, turn.CFrame = 45, math.huge, root.CFrame.Rotation
	turn.Parent = root
	driver = { force = force, turn = turn, at = at, human = human, root = root }
	move = Move.new()
	local v = root.AssemblyLinearVelocity
	local _, yaw = root.CFrame:ToOrientation()
	move.yaw, move.vx, move.vy, move.vz = yaw, v.X, v.Y, v.Z
	if v.Y < -26 then
		-- from a height the body goes in head first and carries on down
		move.plunge, move.pitch = 0.2, 2.4
		local p = parkour()
		if p and p.dip then
			p.dip(-v.Y)
		end
	end
	Scene.splash(Vector3.new(root.Position.X, surface, root.Position.Z), math.clamp(-v.Y / 40, 0.15, 1))
	view.swimming = true
	if human.Parent then
		human.Parent:SetAttribute("SeaSwim", true)
	end
end

---------------------------------------------------------------------- hands and keys

local BLOW = { windup = true, active = true, recovery = true }
local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Is this one in the middle of a blow, or just out of it? (between two blows the body does not lie down again)
local function striking(char: Model): boolean
	local now = os.clock()
	if BLOW[char:GetAttribute("CombatPhase") :: any] then
		struck[char] = now
	end
	return now - (struck[char] or -math.huge) < Config.Fight.After
end

local function readInput(char: Model, human: Humanoid, top: boolean)
	local dir = human.MoveDirection
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local function key(code: Enum.KeyCode): boolean
		return not typing and UserInputService:IsKeyDown(code)
	end
	local function pad(code: Enum.KeyCode): boolean
		return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, code)
	end
	local up = key(Enum.KeyCode.Space) or pad(Enum.KeyCode.ButtonA) or touched.up
	local down = key(Enum.KeyCode.C) or pad(Enum.KeyCode.ButtonB) or touched.down
	if dir.Magnitude < 0.1 then
		strongLatch = false
	end
	input.strong = key(Enum.KeyCode.LeftControl) or strongLatch
	input.down = down
	-- forward goes where you look, sideways stays level
	local look = workspace.CurrentCamera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 0.01 then dir:Dot(flat.Unit) else 0
	local y = look.Y * forward
	if top and y > -0.45 then
		y = 0
	end
	local side = dir * math.sqrt(math.max(0, 1 - y * y))
	y += (if up and not top then 1 else 0) - (if down then 1 else 0)
	local v = Vector3.new(side.X, y, side.Z)
	if v.Magnitude > 1 then
		v = v.Unit
	end
	input.x, input.y, input.z = v.X, v.Y, v.Z
	input.kick, kickAsked = kickAsked, false
	-- a blow goes where you look, not to where the body happens to lie
	if striking(char) then
		input.strike, input.tip = math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
	else
		input.strike = nil
	end
end

---------------------------------------------------------------------- hands at a find

local function reachFor(prompt: ProximityPrompt)
	local d, finds = driver, workspace:FindFirstChild("DiveFinds")
	if not d or not finds or not prompt:IsDescendantOf(finds) then
		return
	end
	local model = prompt:FindFirstAncestorOfClass("Model")
	local kind = model and Sites.Kinds[model:GetAttribute("DiveFind")]
	if model and kind then
		local pivot, hand = model:GetPivot(), kind.hand or { 0, M.Take.Hand, 0 }
		local at = pivot * Vector3.new(hand[1], hand[2], hand[3])
		taking = { at = at, yaw = Move.facing(d.root.Position, at, move.yaw, if hand.front then pivot.LookVector else nil) }
	end
end

-- The body holds still while the hands work and shows for a moment what they brought up. Whoever swims on is let go at once.
local function stepTaking(dt: number, from: Vector3)
	input.take, input.lift = nil, nil
	local t = taking
	if not t then
		return
	end
	if t.got then
		t.got += dt
	end
	local lift = math.clamp((t.got or 0) / M.Take.Lift, 0, 1)
	if input.x * input.x + input.y * input.y + input.z * input.z > 0.02 or input.kick or (t.got or 0) > M.Take.Lift + M.Take.Hold then
		taking = nil
		return
	end
	Move.take(move, input, from, t.at, t.yaw, lift)
end

---------------------------------------------------------------------- hauling out

local function findLedge(root: BasePart, surface: number): Vector3?
	local ahead = Vector3.new(-math.sin(move.yaw), 0, -math.cos(move.yaw))
	local from = Vector3.new(root.Position.X, surface + 0.5, root.Position.Z)
	local wall = workspace:Raycast(from, ahead * CLIMB.Reach, rays)
	if not wall or math.abs(wall.Normal.Y) > 0.6 then
		return nil
	end
	local over = wall.Position + ahead * 1.4 + Vector3.new(0, CLIMB.High, 0)
	local top = workspace:Raycast(over, Vector3.new(0, -CLIMB.High - 1, 0), rays)
	if not top or top.Normal.Y < 0.6 or top.Distance < 4 then
		return nil
	end
	return top.Position
end

local function stepClimb(dt: number)
	local c, d = climb, driver
	if not c or not d then
		return
	end
	c.t = math.min(1, c.t + dt / CLIMB.Seconds)
	local up, over = math.clamp(c.t / 0.65, 0, 1), math.clamp((c.t - 0.5) / 0.5, 0, 1)
	up, over = up * up * (3 - 2 * up), over * over * (3 - 2 * over)
	local at = Vector3.new(c.from.X + (c.to.X - c.from.X) * over, c.from.Y + (c.to.Y - c.from.Y) * up, c.from.Z + (c.to.Z - c.from.Z) * over)
	d.root.CFrame = CFrame.new(at) * CFrame.Angles(0, c.yaw, 0) * CFrame.Angles(-0.35 * math.sin(c.t * math.pi), 0, 0)
	d.force.VectorVelocity = Vector3.zero
	move.pitch = 0
	if c.t >= 1 then
		leave()
	end
end

---------------------------------------------------------------------- the frame

local function eye(dt: number, now: number)
	local p = workspace.CurrentCamera.CFrame.Position
	local under, depth = false, 0
	if Sea.covers(p.X, p.Z) then
		depth = Sea.level(p.X, p.Z, now) - p.Y
		local site = Sites.near(p.X, p.Z, 0)
		under = Sea.height(p.X, p.Z, now) > p.Y and not (site ~= nil and Sites.air(site, p.X, p.Y, p.Z))
	end
	Look.step(dt, under, math.max(0, depth), now)
	Scene.step(dt, now, under)
end

local function heldBy(site: any, now: number): string?
	if not site or not site.guard then
		return nil
	end
	local all, mine = ReplicatedStorage:GetAttribute("DiveOpen_" .. site.guard), player:GetAttribute("DivePass_" .. site.guard)
	if (type(all) == "number" and all > now) or (type(mine) == "number" and mine > now) then
		return nil
	end
	return site.guard
end

local function water(p: Vector3, now: number)
	local x, z = p.X, p.Z
	env.y = p.Y
	env.surface = Sea.height(x, z, now)
	-- how steep the water stands, over a body's length each way
	local sx = (Sea.height(x + 6, z, now) - Sea.height(x - 6, z, now)) / 12
	local sz = (Sea.height(x, z + 6, now) - Sea.height(x, z - 6, now)) / 12
	env.slope = math.sqrt(sx * sx + sz * sz)
	local k = 1 / math.max(env.slope, 1e-3)
	env.slopeX, env.slopeZ = -sx * k, -sz * k
end

local function slowWater(p: Vector3, now: number, char: Model)
	env.level = Sea.level(p.X, p.Z, now)
	env.cx, env.cz = Sea.current(p.X, p.Z, now)
	env.floor = Sites.floor(p.X, p.Z, Sea.bed(p.X, p.Z))
	env.load = tonumber(char:GetAttribute("CarryShare")) or 0
	env.armour = tonumber(char:GetAttribute("GearArmor")) or 0
	env.stone = char:GetAttribute("DiveStone") == true
	ruleEnv.region = Sea.region(p.X, p.Z)
	local hour = game:GetService("Lighting").ClockTime
	ruleEnv.night = hour < 6 or hour > 18.5
end

local function feel(dt: number, p: Vector3, up: Vector3, wet: boolean)
	local site = Sites.near(p.X, p.Z, 80)
	local mouth = p + up * M.Head
	ruleEnv.wet = wet
	ruleEnv.under = wet and mouth.Y < env.surface - M.Gulp and not (site and Sites.air(site, mouth.X, mouth.Y, mouth.Z))
	ruleEnv.depth = if wet then math.max(0, env.level - p.Y) else 0
	ruleEnv.effort = if not wet then 0 elseif move.mode == "strong" or move.mode == "crawl" then 2 elseif move.mode == "under" or move.mode == "breast" then 1 else 0
	ruleEnv.extra = math.max(0, view.taken - Config.Given.Finds)
	Rules.step(rules, ruleEnv, dt) -- the server's own step decides; this one only keeps the bar moving between its words
	view.under, view.depth, view.breath, view.full = ruleEnv.under, ruleEnv.depth, rules.breath, Rules.full(rules)
	view.cold, view.squeezed, view.mode, view.byShip, view.rules = rules.cold, rules.squeezed, move.mode, ruleEnv.byShip, rules
	local spare = Config.Breath.Turn
	local need = Rules.way(rules, ruleEnv) * spare.Share + spare.Spare
	local out = rules.breath < need * (if view.turn then 1.15 else 1) and rules.breath < view.full * 0.98 -- once said it stays until there is clearly enough again
	local human = driver and driver.human
	view.broken = human ~= nil and rules.squeezed > Config.Pressure.HurtFrom and human.Health / math.max(human.MaxHealth, 1) < Rules.pain(rules, ruleEnv) * spare.Share + spare.Health
	view.turn = ruleEnv.under and (out or view.broken)
	env.speed, env.extra = Rules.speed(rules), ruleEnv.extra
end

function Client.isSwimming(): boolean
	return driver ~= nil
end

function Client.reaching(): boolean
	return taking ~= nil
end

function Client.step(dt: number)
	local now = SeaClock.now()
	eye(dt, now)
	rested = math.max(0, rested - dt)
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = human and human.RootPart
	if not char or not human or not root or human.Health <= 0 or human.Sit or root.Anchored then
		leave()
		Hud.step(dt, view)
		return
	end
	if climb then
		stepClimb(dt)
		return
	end
	local p = root.Position
	if not Sea.covers(p.X, p.Z) then
		leave()
		feel(dt, p, Vector3.yAxis, false)
		Hud.step(dt, view)
		return
	end
	water(p, now)
	slow -= dt
	if slow <= 0 then
		slow = 0.2
		slowWater(p, now, char)
		rays.FilterDescendantsInstances = { char }
	end
	if not driver then
		local feet = p.Y - root.Size.Y / 2 - human.HipHeight
		if rested <= 0 and env.surface - feet > M.Enter and p.Y < env.surface + 1 then
			enter(human, root, env.surface)
		end
		feel(dt, p, Vector3.yAxis, false)
		Hud.step(dt, view)
		jumpAsked = false
		return
	end
	local d = driver :: any
	local ground = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
	if ground then
		env.floor = math.max(env.floor, ground.Position.Y)
		if env.surface - ground.Position.Y < M.Leave then
			leave()
			return
		end
	end
	if human:GetState() ~= Enum.HumanoidStateType.Physics then
		human:ChangeState(Enum.HumanoidStateType.Physics)
	end

	local top = env.surface - p.Y < M.Float + 2.2
	local site = Sites.near(p.X, p.Z, 80)
	view.held = heldBy(site, now)
	env.hx, env.hz = 0, 0
	if view.held then
		env.hx, env.hz = Sites.stream(site, p.X, p.Z)
	end
	readInput(char, human, top)
	stepTaking(dt, p)
	if jumpAsked then
		jumpAsked = false
		if env.stone then
			remote:FireServer("stone")
			env.stone = false
		elseif top then
			local ledge = findLedge(root, env.surface)
			if ledge then
				climb = { from = p, to = ledge + Vector3.new(0, human.HipHeight + root.Size.Y / 2, 0), t = 0, yaw = move.yaw }
				return
			elseif Scene.shipNear(p) then
				leave()
				rested = 0.4
				remote:FireServer("board")
				return
			end
		end
	end
	if input.kick and not top and move.kick <= 0 then
		if Rules.kick(rules) then
			remote:FireServer("kick")
		else
			input.kick = false
		end
	end
	local tumbling = move.tumble > 0
	local vx, vy, vz = Move.step(move, input, env, dt)
	if move.tumble > 0 and not tumbling then
		Rules.tumbled(rules)
		remote:FireServer("tumble")
		Scene.splash(Vector3.new(p.X, env.surface, p.Z), 1)
	end
	if move.out then
		rested = 0.35
		Scene.splash(Vector3.new(p.X, env.surface, p.Z), 0.8)
		leave(Vector3.new(vx, vy, vz))
		feel(dt, p, Vector3.yAxis, false)
		return
	end
	d.force.VectorVelocity = Vector3.new(vx, vy, vz)
	d.turn.CFrame = CFrame.Angles(0, move.yaw, 0) * CFrame.Angles(-move.pitch, 0, 0) * CFrame.Angles(0, move.roll, 0)
	-- the eye trails a little behind the body
	local drag = Vector3.new(vx, vy, vz) * -0.035
	human.CameraOffset = human.CameraOffset:Lerp(root.CFrame:VectorToObjectSpace(drag), 1 - math.exp(-4 * dt))
	feel(dt, p, root.CFrame.UpVector, true)
	Hud.step(dt, view)
end

---------------------------------------------------------------------- how a swimmer looks, yours and everybody else's

type Seen = { pose: any, phase: number, turn: number, yaw: number, mode: string, at: number }
local seen: { [Model]: Seen } = setmetatable({}, { __mode = "k" }) :: any
local poseInput = { mode = "tread", phase = 0, speed = 0, turn = 0, strain = 0, stone = false, climb = nil :: number?, lift = nil :: number? }

-- Others only send where their body is and how it lies: the stroke is read from that.
local function guess(root: BasePart, surface: number, stone: boolean): string
	local v = root.AssemblyLinearVelocity
	local flat = math.sqrt(v.X * v.X + v.Z * v.Z)
	if surface - root.Position.Y < M.Float + 2.2 then
		return if flat < 3 then "tread" elseif flat > (M.Surface + M.Crawl) / 2 then "crawl" else "breast"
	end
	if stone then
		return "sink"
	end
	local speed = v.Magnitude
	return if speed < 4 then "glide" elseif speed > (M.Under + M.Strong) / 2 then "strong" else "under"
end

function Client.pose(char: Model, root: BasePart, dt: number): any
	local own = char == player.Character
	if own and not driver or not own and char:GetAttribute("SeaSwim") ~= true then -- your own body needs no word from the server
		return nil
	end
	local s = seen[char]
	if not s then
		s = { pose = Pose.new(), phase = 0, turn = 0, yaw = 0, mode = "tread", at = 0 }
		seen[char] = s
	end
	local speed = root.AssemblyLinearVelocity.Magnitude
	if own then
		s.mode, s.phase = move.mode, move.phase
		poseInput.climb, poseInput.lift = climb and climb.t or nil, input.lift
		poseInput.strain = if view.under then math.clamp(1 - view.breath / view.full / Config.Breath.Low, 0, 1) else 0
	else
		s.at -= dt
		if s.at <= 0 then -- a few times a second: strokes do not flicker
			s.at = 0.25
			s.mode = guess(root, Sea.height(root.Position.X, root.Position.Z, SeaClock.now()), char:GetAttribute("DiveStone") == true)
		end
		if char:GetAttribute("Swim") == "under" and striking(char) then
			s.mode, s.at = "fight", 0
		end
		s.phase = (s.phase + ((M.Cycle :: any)[s.mode] or 0.35) * dt) % 1
		poseInput.climb, poseInput.strain, poseInput.lift = nil, 0, nil
	end
	local _, yaw = root.CFrame:ToOrientation()
	local rate = ((yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi) / math.max(dt, 1e-3)
	s.yaw = yaw
	s.turn += (math.clamp(rate / 2.5, -1, 1) - s.turn) * (1 - math.exp(-5 * dt))
	poseInput.mode, poseInput.phase, poseInput.speed, poseInput.turn = s.mode, s.phase, speed, s.turn
	poseInput.stone = char:GetAttribute("DiveStone") == true
	return Pose.update(s.pose, dt, poseInput)
end

---------------------------------------------------------------------- start

local function heard(what: string, a: any, ...: any)
	if what == "state" then
		rules.breath, rules.cold, rules.greased, rules.wort, rules.vigor = a.breath, a.cold, a.greased, a.wort, a.vigor
		ruleEnv.kit, ruleEnv.byShip = a.kit, a.byShip
		ruleEnv.breath, ruleEnv.cold, ruleEnv.press = a.boons[1], a.boons[2], a.boons[3]
		view.taken = a.taken
		Scene.kit(a.kit)
	elseif what == "bite" then
		Hud.warn("It let go. This time.")
	end
end

function Client.start()
	remote = ReplicatedStorage:WaitForChild("DiveRemote") :: RemoteEvent
	remote.OnClientEvent:Connect(heard)
	Look.start()
	Scene.start()
	Hud.start({
		up = function(on: boolean)
			touched.up = on
			jumpAsked = jumpAsked or on
		end,
		down = function(on: boolean)
			touched.down = on
		end,
		strong = function()
			strongLatch = not strongLatch
		end,
		kick = function()
			kickAsked = true
		end,
	})
	UserInputService.InputBegan:Connect(function(key, processed)
		if processed or not driver then
			return
		end
		local code = key.KeyCode
		if code == Enum.KeyCode.Q or code == Enum.KeyCode.ButtonX and view.under then
			kickAsked = true
		elseif code == Enum.KeyCode.Space or code == Enum.KeyCode.ButtonA then
			jumpAsked = true -- while the body is held Space comes as a key, not as JumpRequest
		elseif code == Enum.KeyCode.ButtonL3 then
			strongLatch = not strongLatch
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(reachFor)
	ProximityPromptService.PromptTriggered:Connect(function()
		if taking then
			taking.got = taking.got or 0
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function()
		task.defer(function() -- a finished hold ends too: what it brought up is still shown
			if taking and not taking.got then
				taking = nil
			end
		end)
	end)
	player.CharacterRemoving:Connect(function()
		driver, climb, taking = nil, nil, nil
		view.swimming, view.under, view.taken = false, false, 0
		hold(false)
	end)
end

return Client
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.MorayMotion', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how the Moray moves: looking out of its burrow, rising to warn, striking, sliding back, shrinking from a lamp. Maths only.
-- Dependencies: MotionMath, StrikeFlow, BoneRig.
-- Public: MorayMotion.new(parts, seed) -> state; update(state, dt, input) -> pose; Strike (its frames, 60 a second).
--
-- The axes are those of the middle of its opening, upright and never turned: the body turns by itself towards `aim` and `look`.
-- pose: name -> CFrame about the joint, axes as at rest: exactly a Bone's Transform. Put the mesh's Root bone in the middle of the opening.
-- What shows of the body lies along one curve from the opening to the snout; the rest hangs straight down under the ground. So nothing
-- stretches: as the snout goes out, the body is drawn after it out of the burrow.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local FLOW = require(script.Parent:WaitForChild("StrikeFlow")) :: any
local RIG = require(script.Parent:WaitForChild("BoneRig")) :: any

export type Input = {
	since: number?, -- seconds since its warning began; nil or past the end: at rest
	aim: Vector3?, -- where it strikes: a direction from the opening, kept from the start of the warning
	reach: number?, -- studs from the opening to whom it strikes
	look: Vector3?, -- the nearest diver, from the opening
	lamp: boolean?, -- a lamp shines on it
}

local CFG = {
	Snout = 14, -- studs from the tail's end to the snout
	Longest = 13.1, Far = 12.2, Least = 5.5, -- studs of it that ever leave the burrow; and it strikes no farther and no shorter than this
	Points = 24, -- of the curve
	Low = 1.35, Near = { 7, 0.35 }, -- studs over the ground its snout strikes at least; and nearer than so many studs, higher by so much a stud: it cannot bend that tight
	-- shapes: where the snout is, how the body leaves the opening, and how it comes to the head (the longer, the farther it runs that way)
	Rest = { snout = Vector3.new(0, 2.9, -3.6), from = Vector3.new(0, 6, 0), to = Vector3.new(0, -1.2, -4.2) },
	Coil = { snout = Vector3.new(0, 5.2, -1.5), from = Vector3.new(0, 8.5, -9), to = 10 }, -- `to`: along the aim
	Across = 0.6, -- studs that S also goes to the side, so it shows from the front
	Strike = { from = Vector3.new(0, 11, 0), to = 8 },
	Hide = 0.6, -- studs its snout is under the ground when it hides from a lamp
	Slow = { 0.9, 0.7, 0.8 }, -- studs its head goes forward, up and down on its own at rest, over many seconds; and how much its snout sinks and lifts with it
	Sink = { 0.06, 0.45 }, -- sometimes it sinks back: times a second, and how much of that time it does not
	Sunk = { snout = Vector3.new(0, 1.75, -1.9), from = Vector3.new(0, 2.6, 0.3), to = Vector3.new(0, 1, -2.8) }, -- then its nose leans over the edge, the eyes above the sand
	Breath = 3.4, Gape = { 0.04, 0.27 }, -- seconds a breath; radians the jaw is open, out and in: a moray breathes through its mouth
	Sway = { 0.5, 0.11, 0.16, 0.17 }, -- studs and swings a second: to the side, then up and down
	Wander = { 0.35, 0.07 }, -- radians and turns a second it looks about when nobody is there
	Turn = { 2.2, 10 }, -- how fast it turns after a diver, and to its aim
	Shy = { 16, 2.4 }, -- how fast it goes in from a lamp, and comes out again
	Wave = { 0.22, 0.85, 1.5 }, -- a slow bend that runs along what shows: studs, radians a stud, radians a second
	Shake = { 1.15, 27, 1.5, 0.45 }, -- after the bite, two hard shakes: studs, frames, frames a bend takes to run a stud down the body, and how much weaker the second is
	Bunch = { 0.75, 2.6, 1.7 }, -- as the bite stops it, the body runs up behind the head: studs its neck lifts, studs behind the head, studs long
	Nod = { Head = 0.16, Body11 = 0.09, Body10 = 0.05 }, -- the share of the jaw's opening that skull and neck tip back
	Soft = 5, -- so many joints behind the head share a sharp bend
	Shut = { 45, 3, 0.2 }, -- from a lamp its mouth snaps shut first and stays shut until it is out again: how fast, how slowly it opens, and how far it must have shut before it goes
}

-- frames: warning up to `strike`, the jaws close at `hit`, back in its burrow at `frames`
local MorayMotion = { Strike = { strike = 45, hit = 58, frames = 146 } }
local STRIKE = MorayMotion.Strike

-- frame, how far it is drawn up, how far it is out, radians the jaw is open
local KEYS = {
	{ 0, 0, 0, 0.09 }, { 20, 0.74, 0, 0.24 }, { 36, 1, 0, 0.56 }, { 45, 1.1, 0, 0.66 }, { 49, 0.92, 0.13, 0.8 }, { 54, 0.24, 0.76, 0.86 }, { 57, 0, 0.99, 0.62 },
	{ 59, 0, 1.05, 0.02 }, { 62, 0, 1.08, 0 }, { 68, 0, 0.99, 0 }, { 84, 0.02, 0.97, 0 }, { 93, 0.2, 0.55, 0 }, { 104, 0.24, 0.36, 0.03 }, { 126, 0.1, 0.09, 0.1 }, { 146, 0, 0, 0.09 },
}

local pi, sin, cos = math.pi, math.sin, math.cos
local UP = Vector3.yAxis

type Curve = { at: { Vector3 }, along: { number } } -- points, and studs along the curve to each
export type State = { rig: any, chain: { string }, along: { number }, t: number, yaw: number?, home: number, spin: { x: number, v: number }, shy: { x: number, v: number }, shut: { x: number, v: number }, curve: Curve }

function MorayMotion.new(parts: { [string]: any }, seed: number?): State
	local chain, along = {}, {}
	local name: string? = "Head"
	while name and name ~= "Root" do
		table.insert(chain, 1, name :: string)
		table.insert(along, 1, CFG.Snout + parts[name :: string].pivot.Z) -- studs behind the snout
		name = parts[name :: string].parent
	end
	return {
		rig = RIG.new(parts), chain = chain, along = along, t = 60 * MM.chance(seed or 1), yaw = nil, home = 0, spin = { x = 0, v = 0 }, shy = { x = 0, v = 0 }, shut = { x = 0, v = 0 },
		curve = { at = table.create(CFG.Points + 1, Vector3.zero), along = table.create(CFG.Points + 1, 0) },
	}
end

-- The curve from the opening to the snout; returns its length.
local function draw(curve: Curve, snout: Vector3, from: Vector3, to: Vector3): number
	local at, along, n = curve.at, curve.along, CFG.Points
	at[1], along[1] = Vector3.zero, 0
	for i = 1, n do
		local u = i / n
		local uu, uuu = u * u, u * u * u
		at[i + 1] = from * (uuu - 2 * uu + u) + snout * (3 * uu - 2 * uuu) + to * (uuu - uu)
		along[i + 1] = along[i] + (at[i + 1] - at[i]).Magnitude
	end
	return along[n + 1]
end

-- The point so many studs along it; before its start it hangs straight down, and past its end it goes straight on.
local function point(curve: Curve, s: number, ahead: Vector3): Vector3
	if s <= 0 then return Vector3.new(0, s, 0) end
	local over = s - curve.along[CFG.Points + 1]
	if over >= 0 then return curve.at[CFG.Points + 1] + ahead * over end
	local along, i = curve.along, 1
	while i < CFG.Points and along[i + 1] < s do i += 1 end
	return curve.at[i]:Lerp(curve.at[i + 1], (s - along[i]) / math.max(along[i + 1] - along[i], 1e-6))
end

local function yawOf(way: Vector3): number return math.atan2(-way.X, -way.Z) end

-- Turns towards `goal` the short way round.
local function turn(state: State, goal: number, speed: number, dt: number): number
	local yaw = state.yaw or goal
	local spin = state.spin
	spin.x = yaw
	yaw = MM.follow(spin, yaw + (goal - yaw + pi) % (2 * pi) - pi, speed, dt)
	state.yaw = yaw
	return yaw
end

function MorayMotion.update(state: State, dt: number, input: Input): { [string]: CFrame }
	state.t += dt
	local t, rig = state.t, state.rig
	local frame = if input.since then input.since * 60 else -1
	local busy = frame >= 0 and frame < STRIKE.frames
	local flat = if busy then input.aim else input.look
	if flat and flat.X ^ 2 + flat.Z ^ 2 < 0.04 then flat = nil end -- straight above it: it keeps its way
	if flat then state.home = yawOf(flat) end
	local goal = state.home + (if flat then 0 else CFG.Wander[1] * sin(t * CFG.Wander[2] * 2 * pi))
	local yaw = turn(state, goal, if busy then CFG.Turn[2] else CFG.Turn[1], dt)
	local shut = MM.follow(state.shut, if input.lamp or state.shy.x > 0.12 then 1 else 0, if input.lamp then CFG.Shut[1] else CFG.Shut[2], dt)
	local flees = input.lamp and shut > 1 - CFG.Shut[3]
	local shy = MM.follow(state.shy, if flees then 1 elseif input.lamp then state.shy.x else 0, if input.lamp then CFG.Shy[1] else CFG.Shy[2], dt)

	-- how much of each shape it has now
	local coil, out = 0, 0
	local breath = 0.5 - 0.5 * cos(t * 2 * pi / CFG.Breath)
	local gape = CFG.Gape[1] + (CFG.Gape[2] - CFG.Gape[1]) * breath
	local aim = Vector3.new(0, 0, -1)
	if busy then
		coil, out = FLOW.at(KEYS, frame, 2), FLOW.at(KEYS, frame, 3)
		local calm = MM.smooth(math.clamp(math.min(frame / 20, (STRIKE.frames - frame) / 16), 0, 1))
		gape += (FLOW.at(KEYS, frame, 4) - gape) * calm
		local way = (input.aim or aim)
		aim = Vector3.new(0, way.Y, -math.sqrt(way.X ^ 2 + way.Z ^ 2)).Unit -- in the plane it has turned to
	end
	gape *= 1 - shut
	local rest = 1 - coil - out
	local hit = aim * math.clamp(input.reach or CFG.Far, CFG.Least, CFG.Far)
	hit = Vector3.new(0, math.max(hit.Y, CFG.Low + math.max(CFG.Near[1] - hit.Magnitude, 0) * CFG.Near[2]), hit.Z)
	local snout = CFG.Rest.snout * rest + CFG.Coil.snout * coil + hit * out
	local from = CFG.Rest.from * rest + CFG.Coil.from * coil + CFG.Strike.from * out
	local to = CFG.Rest.to * rest + aim * (CFG.Coil.to * coil + CFG.Strike.to * out)

	-- alive: it is never twice in the same place
	local easy = math.max(rest, 0) * 0.8 + 0.2
	local idle = math.max(rest, 0) ^ 2
	local slow = sin(t * 0.37) * 0.6 + sin(t * 0.23 + 2) * 0.4
	local lift = sin(t * 0.29 + 1) * 0.6 + sin(t * 0.47) * 0.4
	snout += Vector3.new(CFG.Sway[1] * sin(t * CFG.Sway[2] * 2 * pi) * easy, CFG.Sway[3] * sin(t * CFG.Sway[4] * 2 * pi + 1) * easy + CFG.Slow[2] * lift * idle, CFG.Slow[1] * slow * idle)
	to += Vector3.new(0, CFG.Slow[3] * 2 * sin(t * 0.41 + 0.6) * idle, 0)
	local sunk = MM.smooth(math.clamp((sin(t * CFG.Sink[1] * 2 * pi) - CFG.Sink[2]) / (1 - CFG.Sink[2]) * 1.6, 0, 1)) * idle
	snout, from, to = snout:Lerp(CFG.Sunk.snout, sunk), from:Lerp(CFG.Sunk.from, sunk), to:Lerp(CFG.Sunk.to, sunk)

	-- the head is one stiff piece at the end of the curve
	local curve, head = state.curve, state.along[#state.along]
	local ahead = to.Unit
	local neck = snout - ahead * head
	local long = draw(curve, neck, from, to)
	if long + head > CFG.Longest then -- it cannot come farther out
		neck *= (CFG.Longest - head) / long
		long = draw(curve, neck, from, to)
	end
	local after = if busy then frame - STRIKE.hit else -1
	local bunch = if after > 0 then CFG.Bunch[1] * MM.pulse(after, 5, 14) else 0
	local function aside(s: number): number -- how far the body is to the side, so many studs along it; nothing at the opening
		local x = CFG.Wave[1] * sin(s * CFG.Wave[2] - t * CFG.Wave[3]) * easy
		local shaken = (after - 2 - math.max(long + head - s, 0) * CFG.Shake[3]) / CFG.Shake[2]
		if shaken > 0 and shaken < 1 then x += CFG.Shake[1] * sin(shaken * 4 * pi) * (1 - CFG.Shake[4] * shaken) * math.min(shaken * 8, (1 - shaken) * 4, 1) end
		return x * MM.smooth(math.min(s / 7, 1)) - CFG.Across * coil * sin(math.clamp(s / math.max(long, 1), 0, 1) * 2 * pi)
	end
	for i, p in curve.at do
		local s = curve.along[i]
		local up = bunch * math.exp(-((long - CFG.Bunch[2] - s) / CFG.Bunch[3]) ^ 2) * math.min(s / 3, 1)
		curve.at[i] = p + Vector3.new(aside(s), up, 0)
	end
	ahead = (ahead * head + Vector3.new(aside(long + head) - aside(long), 0, 0)).Unit

	-- from a lamp it slides back the way it came out
	long += head
	long -= shy * (long + CFG.Hide)

	-- the bones along the curve; the skin keeps its back on the outside of the bend, so nothing twists
	local chain, along = state.chain, state.along
	local count = #chain
	local way, held = UP, CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis, -UP)
	local around = CFrame.Angles(0, yaw, 0)
	local here = point(curve, long - CFG.Snout, ahead)
	local turns: { CFrame } = table.create(count)
	local root = held
	local spot, drift, weight = point(curve, long - along[1], ahead), Vector3.zero, 0
	local ways = table.create(count)
	for k = 1, count do
		local a, b = point(curve, long - along[k], ahead), point(curve, if k < count then long - along[k + 1] else long, ahead)
		ways[k] = if (b - a).Magnitude > 1e-4 then (b - a).Unit else UP
	end
	for _ = 1, 2 do -- no joint of the throat takes a bend alone
		local before = ways[count - CFG.Soft]
		for k = count - CFG.Soft + 1, count - 1 do
			local this = ways[k]
			ways[k] = (before + this * 2 + ways[k + 1]).Unit
			before = this
		end
	end
	for k = 1, count do
		local start = long - along[k]
		local a = point(curve, start, ahead)
		local new = ways[k]
		-- a rigid piece is a little shorter than the bend it spans: what adds up is taken back where the body leaves the opening
		local w = math.max(1 - math.abs(start) / 1.6, 0)
		drift += (a - spot) * w
		weight += w
		spot += new * ((if k < count then along[k] - along[k + 1] else along[k]))
		held = MM.align(way, new) * held
		way = new
		turns[k] = held
	end
	if weight > 0 then drift /= weight end
	RIG.place(rig, "Root", CFrame.new(around * (here + drift)) * around * root)
	for k, name in chain do
		RIG.stand(rig, name, around * turns[k] * CFrame.Angles(gape * (CFG.Nod[name] or 0), 0, 0))
	end
	RIG.place(rig, "Jaw", CFrame.Angles(-gape, 0, 0))
	return rig.pose
end

return MorayMotion
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.MorayRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the pieces of the Moray: what each hangs on, its pivot and its middle, in studs, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from diving/models/moray/Moray.json; do not edit.
-- Public: MorayRig.Parts (what MorayMotion.new takes).
return {
	Parts = {
		Body1 = { parent = "Root", pivot = Vector3.new(0, 0, -0.62), centre = Vector3.new(0.0001, 0.0336, -0.8094) },
		Body10 = { parent = "Body9", pivot = Vector3.new(0, 0, -10.52), centre = Vector3.new(0.0008, 0.0804, -11.054) },
		Body11 = { parent = "Body10", pivot = Vector3.new(0, 0, -11.62), centre = Vector3.new(-0, 0.0414, -11.7531) },
		Body2 = { parent = "Body1", pivot = Vector3.new(0, 0, -1.72), centre = Vector3.new(0.0007, 0.0532, -2.2703) },
		Body3 = { parent = "Body2", pivot = Vector3.new(0, 0, -2.82), centre = Vector3.new(-0.0008, 0.0612, -3.3697) },
		Body4 = { parent = "Body3", pivot = Vector3.new(0, 0, -3.92), centre = Vector3.new(0.0008, 0.0697, -4.4694) },
		Body5 = { parent = "Body4", pivot = Vector3.new(0, 0, -5.02), centre = Vector3.new(-0.0009, 0.1039, -5.5631) },
		Body6 = { parent = "Body5", pivot = Vector3.new(0, 0, -6.12), centre = Vector3.new(0.0009, 0.118, -6.6696) },
		Body7 = { parent = "Body6", pivot = Vector3.new(0, 0, -7.22), centre = Vector3.new(-0.0008, 0.1207, -7.7701) },
		Body8 = { parent = "Body7", pivot = Vector3.new(0, 0, -8.32), centre = Vector3.new(0.0008, 0.1219, -8.8702) },
		Body9 = { parent = "Body8", pivot = Vector3.new(0, 0, -9.42), centre = Vector3.new(-0.0007, 0.1166, -9.9695) },
		Head = { parent = "Body11", pivot = Vector3.new(0, 0.06, -12.12), centre = Vector3.new(0.0003, 0.0969, -13.1336) },
		Jaw = { parent = "Head", pivot = Vector3.new(0, -0.13, -12.42), centre = Vector3.new(0, -0.2489, -13.1067) },
		Root = { pivot = Vector3.new(0, 0, 0), centre = Vector3.new(0, 0, 0) },
	} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3?, shut: Vector3?, axis: Vector3?, open: number?, at: Vector3? } },
}
]=] })
table.insert(NEW, { path = 'ServerScriptService.DiveService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: owns every swimmer on the server: breath, cold, pressure, harm, the finds of the dive sites, diver's kit, lift bladders, eels, names given back, places a leviathan holds.
-- Dependencies: Sea, SeaClock, SeaService (SeaServer), GameServer's hooks; ShipService, SeaFavourService and LeviathanService when present.
-- Public: init({ current, notify, carry }), start(), handles(def), use(player, list, index) (GameServer.useItem), state(player), sink(position) (LootService),
--   admin(op, player, arg) -> { ok, msg }. Character attributes: SeaSwim, Swim ("top" | "under"), SeaDive (went in with a leap), CarryShare, DiveLamp (server time it goes out), DiveStone. Player attribute DivePass_<Leviathan>,
--   ReplicatedStorage attribute DiveOpen_<Leviathan>: server time until which her place stands open for that player, or for everybody.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local set = ReplicatedStorage:WaitForChild("Diving")
local Config = require(set:WaitForChild("DiveConfig")) :: any
local Rules = require(set:WaitForChild("DiveRules")) :: any
local Sites = require(set:WaitForChild("DiveSites")) :: any
local Items = require(set:WaitForChild("DiveItems")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaClock = require(ReplicatedStorage:WaitForChild("SeaClock")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local NET, MOVE, LIFT, EEL = Config.Net, Config.Move, Config.Lift, Config.Eel

local Service = {}

type Host = { current: (Player) -> any, notify: (Player, string) -> (), carry: (any) -> (number, number) }
type Diver = {
	char: Model, root: BasePart, human: Humanoid, rules: any, env: any,
	under: boolean, wet: boolean, depth: number, region: string,
	stone: boolean, lamp: number, taken: number, dry: number, packAt: number, tellAt: number, lureAt: number, leapt: number,
	last: Vector3, tokens: number, holding: { [any]: number },
}
type Eel = { x: number, y: number, z: number, part: BasePart, at: number, ready: number, aim: Vector3, reach: number }
type Awake = { site: any, seen: number, finds: { [number]: Model }, eels: { Eel } }
type Lift = { part: BasePart, x: number, z: number, y0: number, t0: number, id: string, count: number }

local host: Host?
local remote: RemoteEvent?
local folder: Folder
local divers: { [Player]: Diver } = {}
local awake: { [string]: Awake } = {}
local spent: { [string]: number } = {} -- "site:index" -> low waters left until it is there again
local lifts: { Lift } = {}
local rng = Random.new()
local owed = 0
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

---------------------------------------------------------------------- neighbours that may be missing

local cache: { [string]: any } = {}
local function neighbour(name: string): any
	local found = cache[name]
	if not found then -- asked again: its owner may start later
		local m = ServerScriptService:FindFirstChild(name)
		found = m and (require :: any)(m) or false
		cache[name] = found
	end
	return found or nil
end

local function say(player: Player, text: string)
	if host then
		host.notify(player, text)
	end
end

local function hook(name: string, ...: any): any
	local fn = ServerStorage:FindFirstChild(name)
	if not fn then
		return nil
	end
	local ok, got = pcall((fn :: any).Invoke, fn, ...)
	if not ok then
		warn("DiveService: " .. name .. " failed: " .. tostring(got))
		return nil
	end
	return got
end

local function deed(player: Player, name: string): number
	local favour = neighbour("SeaFavourService")
	return if favour then favour.deed(player, name) else 0
end

local function boons(player: Player): { [string]: number }
	local favour = neighbour("SeaFavourService")
	return if favour then favour.get(player) else {}
end

local function isNight(): boolean
	local hour = game:GetService("Lighting").ClockTime
	return hour < 6 or hour > 18.5
end

local function floorAt(x: number, z: number): number
	return Sites.floor(x, z, Sea.bed(x, z))
end

---------------------------------------------------------------------- one swimmer

-- a pass that was saved with the character
local function readPasses(player: Player)
	local favour = neighbour("SeaFavourService")
	if not favour or not favour.pass then
		return
	end
	for _, site in Sites.Sites do
		if site.guard then
			local left = favour.pass(player, site.guard)
			if type(left) == "number" and left > 0 then
				player:SetAttribute("DivePass_" .. site.guard, SeaClock.now() + left)
			end
		end
	end
end

local function follow(player: Player): Diver?
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not human or not root or human.Health <= 0 then
		divers[player] = nil
		return nil
	end
	local d = divers[player]
	if d and d.char == char then
		return d
	end
	local c = host and host.current(player)
	if not c then
		return nil
	end
	local vigor = c.attributes and tonumber(c.attributes.Vigor) or 0
	local made: Diver = {
		char = char, root = root :: BasePart, human = human, rules = Rules.new(vigor),
		env = { under = false, wet = false, depth = 0, effort = 0, region = "", night = false, byShip = false, kit = Rules.kit(function() return false end), breath = 1, cold = 1, press = 1, extra = 0 },
		under = false, wet = false, depth = 0, region = "", stone = false, lamp = 0, taken = 0, dry = 0, packAt = 0, tellAt = 0, lureAt = 0, leapt = -math.huge,
		last = (root :: BasePart).Position, tokens = NET.Burst, holding = {},
	}
	divers[player] = made
	readPasses(player)
	return made
end

local function lookInPack(player: Player, d: Diver)
	local c = host and host.current(player)
	if not c or not host then
		return
	end
	local has: { [string]: boolean } = {}
	for _, list in { c.inv.bag, c.inv.bar } do
		for _, slot in list do
			if slot then
				has[slot.id] = true
			end
		end
	end
	d.env.kit = Rules.kit(function(id) return has[id] == true end)
	local gives = boons(player)
	d.env.breath, d.env.cold, d.env.press = gives.breath or 1, gives.cold or 1, gives.press or 1
	local load, capacity = host.carry(c)
	local share = math.floor(load / math.max(capacity, 1) * 20 + 0.5) / 20
	if d.char:GetAttribute("CarryShare") ~= share then
		d.char:SetAttribute("CarryShare", share)
	end
end

local function extra(d: Diver): number
	return math.max(0, d.taken - Config.Given.Finds)
end

local function tell(player: Player, d: Diver)
	d.tellAt = os.clock() + NET.Tell
	if remote then
		local s = d.rules
		remote:FireClient(player, "state", {
			breath = s.breath, cold = s.cold, greased = s.greased, wort = s.wort, vigor = s.vigor,
			kit = d.env.kit, boons = { d.env.breath, d.env.cold, d.env.press }, taken = d.taken, byShip = d.env.byShip,
		})
	end
end

local function attribute(char: Model, name: string, value: any)
	if char:GetAttribute(name) ~= value then
		char:SetAttribute(name, value)
	end
end

local function leaveWater(d: Diver)
	attribute(d.char, "SeaSwim", nil)
	attribute(d.char, "SeaDive", nil)
	attribute(d.char, "Swim", nil)
	d.stone = false
	attribute(d.char, "DiveStone", nil)
end

local function lampOf(d: Diver, now: number)
	if d.lamp > 0 and now >= d.lamp then
		d.lamp = 0
		attribute(d.char, "DiveLamp", nil)
	end
	-- what lives in the deep sees a red light from far off
	if d.lamp > 0 and d.under and d.depth > Config.Bands[2].from and now >= d.lureAt then
		d.lureAt = now + 10
		local beasts = neighbour("LeviathanService")
		if beasts and beasts.lure then
			beasts.lure(d.root.Position.X, d.root.Position.Z, 12, Config.Lamp.Seen)
		end
	end
end

local function swim(player: Player, dt: number, now: number)
	local d = follow(player)
	if not d then
		return
	end
	d.tokens = math.min(NET.Burst, d.tokens + NET.PerSecond * dt)
	local p = d.root.Position
	local moved = (p - d.last).Magnitude / dt
	if math.max(d.root.AssemblyLinearVelocity.Y, (p.Y - d.last.Y) / dt) > NET.LeapSpeed then
		d.leapt = now -- a leap is shorter than two looks here, so the way it climbed counts too
	end
	d.last = p
	local surface = -math.huge
	if not d.human.Sit and p.Y < SeaConfig.Look.Reach and Sea.covers(p.X, p.Z) then
		surface = Sea.height(p.X, p.Z, now)
	end
	local feet = p.Y - d.root.Size.Y / 2 - d.human.HipHeight
	local deep = surface - feet
	-- lying in the water the feet are not under the middle: the depth of the middle counts once afloat
	local afloat = deep > MOVE.Enter
	if d.wet or not afloat and p.Y < surface + 0.5 then -- whoever dropped in upright rides at the surface before the next look, and is never seen this deep
		rays.FilterDescendantsInstances = { d.char }
		local ground = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
		local floor = math.max(floorAt(p.X, p.Z), if ground then ground.Position.Y else -math.huge)
		afloat = p.Y < surface + 3 and surface - floor > (if d.wet then MOVE.Leave else MOVE.Enter)
	end
	local ships = neighbour("ShipService")
	if afloat and ships and ships.riderAt(player) then
		afloat = false
	end
	local s, env = d.rules, d.env
	if not afloat then
		if d.wet then
			d.wet, d.under = false, false
			leaveWater(d)
			tell(player, d)
		end
		d.dry += dt
		if d.dry > NET.Ashore then
			d.taken = 0
		end
		if s.cold > 0 or s.breath < Rules.full(s) then
			env.under, env.wet, env.depth, env.byShip = false, false, 0, false
			Rules.step(s, env, dt)
			if os.clock() >= d.tellAt then
				tell(player, d)
			end
		end
		lampOf(d, now)
		return
	end

	if not d.wet then
		d.wet, d.packAt = true, 0
		attribute(d.char, "SeaDive", if now - d.leapt < NET.Leapt then true else nil) -- first, so that a crew hears of a dive and not of a man overboard
		attribute(d.char, "SeaSwim", true)
		attribute(d.char, "Sprinting", false)
	end
	d.dry = 0
	if os.clock() >= d.packAt then
		d.packAt = os.clock() + NET.Pack
		lookInPack(player, d)
	end
	local mouth = p + d.root.CFrame.UpVector * MOVE.Head
	local site = Sites.near(p.X, p.Z, 0)
	d.under = mouth.Y < surface - MOVE.Gulp and not (site and Sites.air(site, mouth.X, mouth.Y, mouth.Z))
	d.depth = math.max(0, Sea.level(p.X, p.Z, now) - p.Y)
	d.region = Sea.region(p.X, p.Z)
	env.under, env.wet, env.depth, env.region = d.under, true, d.depth, d.region
	env.night, env.extra = isNight(), extra(d)
	env.byShip = not d.under and ships ~= nil and #ships.near(p.X, p.Z, NET.NearShip) > 0
	env.effort = if moved > (MOVE.Under + MOVE.Strong) / 2 and not d.stone then 2 elseif moved > 4 then 1 else 0
	attribute(d.char, "Swim", if d.under then "under" else "top")
	if d.stone and (d.depth < 3 and not d.under or p.Y - floorAt(p.X, p.Z) < 4) then
		d.stone = false -- it stays on the floor
		attribute(d.char, "DiveStone", nil)
	end
	local harm = Rules.step(s, env, dt)
	if harm > 0 then
		d.human.Health -= harm * d.human.MaxHealth
	end
	lampOf(d, now)
	if os.clock() >= d.tellAt then
		tell(player, d)
	end
end

---------------------------------------------------------------------- finds

-- Who may enter: her own place opens to a crew she let go, and to everybody once she is slain.
local function held(player: Player?, site: any): boolean
	if not site.guard then
		return false
	end
	local now = SeaClock.now()
	local all, mine = ReplicatedStorage:GetAttribute("DiveOpen_" .. site.guard), player and player:GetAttribute("DivePass_" .. site.guard)
	return not (type(all) == "number" and all > now) and not (type(mine) == "number" and mine > now)
end

local function siteOf(kindId: string): any
	for _, site in Sites.Sites do
		if site.guard and site.guard:lower() == tostring(kindId):lower() then
			return site
		end
	end
	return nil
end

local function letPass(player: Player, kindId: string, seconds: number)
	local favour = neighbour("SeaFavourService")
	if favour and favour.pass then
		favour.pass(player, kindId, seconds) -- kept with the character
	end
	player:SetAttribute("DivePass_" .. kindId, SeaClock.now() + seconds)
end

-- She circles her place while nothing hunts her (the leviathans draw that); gone while it stands open.
local function circle(site: any, on: boolean)
	local beasts = neighbour("LeviathanService")
	if beasts and beasts.guard then
		if on then
			beasts.guard(site.guard, site.x, site.z, site.radius)
		else
			beasts.guard(site.guard)
		end
	end
end

local function onSlain(record: any)
	local site = siteOf(record.kind)
	if site then
		ReplicatedStorage:SetAttribute("DiveOpen_" .. site.guard, SeaClock.now() + Config.Guard.Open)
		circle(site, false)
		task.delay(Config.Guard.Open, function()
			if held(nil, site) then -- not slain a second time meanwhile
				circle(site, true)
			end
		end)
		for _, player in Players:GetPlayers() do
			say(player, ("%s is dead. Nothing holds %s any more."):format(record.kind, site.name))
		end
	end
end

local function onEnded(kindId: string, how: string, player: Player?, _: number?, _: number?, aboard: { Player }?)
	local site = siteOf(kindId)
	if how ~= "letgo" or not site then
		return
	end
	local crew = aboard or {}
	if player and not table.find(crew, player) then
		crew = table.clone(crew)
		table.insert(crew, player)
	end
	for _, who in crew do
		letPass(who, site.guard, Config.Guard.Pass)
		say(who, ("%s will let you into %s."):format(kindId, site.name))
	end
end

local LOOKS: { [string]: { { any } } } = {
	-- size, offset, colour key, shape; the first carries the prompt. Meshes of the same name in ReplicatedStorage.DiveMeshes replace them.
	amphorae = { { Vector3.new(3.4, 1.5, 1.5), Vector3.new(0, 0.6, 0), "Clay", "Cylinder" }, { Vector3.new(3, 1.3, 1.3), Vector3.new(0.6, 0.5, 1.7), "Clay", "Cylinder" } },
	iron = { { Vector3.new(3.2, 0.5, 0.5), Vector3.new(0, 0.3, 0), "Rust", "Block" }, { Vector3.new(0.5, 0.5, 2.4), Vector3.new(0.6, 0.6, 0.4), "Rust", "Block" } },
	oak = { { Vector3.new(6, 0.8, 1), Vector3.new(0, 0.4, 0), "Oak", "Block" }, { Vector3.new(4.5, 0.7, 0.9), Vector3.new(0.4, 0.9, 0.9), "Oak", "Block" } },
	copper = { { Vector3.new(2.6, 0.2, 2), Vector3.new(0, 0.3, 0), "Copper", "Block" }, { Vector3.new(2.2, 0.2, 1.8), Vector3.new(0.5, 0.6, 0.3), "Copper", "Block" } },
	cask = { { Vector3.new(2.8, 2.1, 2.1), Vector3.new(0, 0.8, 0), "Oak", "Cylinder" } },
	bell = { { Vector3.new(1.9, 1.9, 1.9), Vector3.new(0, 1, 0), "Bronze", "Ball" } },
	chest = { { Vector3.new(3.4, 1.8, 2.1), Vector3.new(0, 0.7, 0), "Oak", "Block" }, { Vector3.new(0.4, 1.9, 2.2), Vector3.new(0.9, 0.7, 0), "Rust", "Block" } },
	silver = { { Vector3.new(1.4, 0.3, 1.2), Vector3.new(0, 0.2, 0), "Silver", "Block" } },
	red = { { Vector3.new(0.5, 3, 0.5), Vector3.new(0, 1.4, 0), "Red", "Block" }, { Vector3.new(0.4, 2.2, 0.4), Vector3.new(0.8, 1.1, 0.2), "Red", "Block" }, { Vector3.new(0.4, 1.8, 0.4), Vector3.new(-0.7, 0.9, 0.4), "Red", "Block" } },
	clam = { { Vector3.new(4, 1.2, 3), Vector3.new(0, 0.5, 0), "Shell", "Block" }, { Vector3.new(4, 0.9, 3), Vector3.new(0, 1.6, -0.7), "Shell", "Block" } },
	dark_clam = { { Vector3.new(4.6, 1.4, 3.4), Vector3.new(0, 0.6, 0), "DarkShell", "Block" }, { Vector3.new(4.6, 1, 3.4), Vector3.new(0, 1.8, -0.7), "DarkShell", "Block" } },
	glass = { { Vector3.new(0.5, 3.6, 0.5), Vector3.new(0, 1.6, 0), "Glass", "Block" }, { Vector3.new(0.4, 2.2, 0.4), Vector3.new(0.6, 1, 0.3), "Glass", "Block" } },
	toll = { { Vector3.new(2.4, 0.5, 2.4), Vector3.new(0, 0.2, 0), "Silver", "Block" } },
	idol = { { Vector3.new(1, 2.6, 0.9), Vector3.new(0, 1.3, 0), "Lapis", "Block" } },
	hoard = { { Vector3.new(4.4, 1.6, 3.6), Vector3.new(0, 0.5, 0), "Silver", "Block" }, { Vector3.new(3, 1.7, 2), Vector3.new(0.8, 1, -0.6), "Oak", "Block" } },
	name = { { Vector3.new(0.7, 0.15, 1.1), Vector3.new(0, 0.15, 0), "Bone", "Block" } },
}

local function plain(size: Vector3, at: CFrame, color: Color3, shape: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, at, color, Enum.Material.Slate
	p.Shape = (Enum.PartType :: any)[shape]
	p.Parent = parent
	return p
end

local function look(kindId: string, at: CFrame): Model
	local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
	local made = meshes and meshes:FindFirstChild(kindId)
	if made and made:IsA("Model") and made.PrimaryPart then
		local copy = made:Clone()
		copy:PivotTo(at)
		return copy
	end
	local model = Instance.new("Model")
	for i, spec in LOOKS[kindId] do
		local p = plain(spec[1], at * CFrame.new(spec[2]), Theme.Dive.Finds[spec[3]], spec[4], model)
		if i == 1 then
			model.PrimaryPart = p
		end
	end
	return model
end

-- true when at least one thing went into the pack
local function hand(player: Player, items: { { any } }, all: boolean?): boolean
	local took = false
	for _, item in items do
		if all or rng:NextNumber() <= (item[4] or 1) then
			local count = rng:NextInteger(item[2], item[3])
			if count > 0 then
				local left = hook("GiveItem", player, item[1], count)
				took = took or (type(left) == "number" and left < count)
			end
		end
	end
	return took
end

local function take(player: Player, a: Awake, index: number, kindId: string)
	local d, model = divers[player], a.finds[index]
	if not d or not model or d.human.Health <= 0 then
		return
	end
	local kind = Sites.Kinds[kindId]
	if (d.root.Position - model:GetPivot().Position).Magnitude > Config.Finds.Reach + Config.Finds.Slack then
		return
	end
	if held(player, a.site) then
		say(player, ("%s has not let go of this place."):format(a.site.guard))
		return
	end
	local need = kind.hold * (if kind.sealed then d.env.kit.pry else 1)
	local began = d.holding[model]
	d.holding[model] = nil
	if not began or os.clock() - began < need * 0.8 - 0.1 then
		return
	end
	a.finds[index] = nil -- claimed before anything can yield: nobody gets it twice
	if not hand(player, kind.items) then
		a.finds[index] = model
		say(player, "Your pack is full. A lift bladder would take something up.")
		return
	end
	model:Destroy()
	spent[a.site.id .. ":" .. index] = Config.Finds.Tides
	if kind.robbed then
		deed(player, "offering_robbed")
		say(player, "The water goes still.")
	end
	if not kind.given then
		d.taken += 1
		if extra(d) == 1 then
			say(player, "More than is given. The sea has begun to count.")
		end
	end
	tell(player, d)
end

local function lay(a: Awake, index: number, find: any)
	local site = a.site
	local x, z = Sites.place(site, find.x, find.z)
	local at = CFrame.new(x, floorAt(x, z) + find.y, z) * CFrame.Angles(0.08, site.yaw + index * 2.1, 0.12)
	local model = look(find.kind, at)
	local kind = Sites.Kinds[find.kind]
	model.Name = kind.name
	model:SetAttribute("DiveFind", find.kind)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if kind.sealed then "Pry loose" elseif kind.robbed then "Take what was given" else "Take"
	prompt.ObjectText = kind.name
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = kind.hold, Config.Finds.Reach, false
	prompt.Parent = model.PrimaryPart
	prompt.PromptButtonHoldBegan:Connect(function(player) -- both go with the model
		local d = divers[player]
		if d then
			d.holding[model] = os.clock()
		end
	end)
	prompt.Triggered:Connect(function(player)
		take(player, a, index, find.kind)
	end)
	a.finds[index] = model
	model.Parent = folder
end

---------------------------------------------------------------------- eels

local function lampAt(hole: Vector3): boolean
	for _, d in divers do
		if d.lamp > 0 and (d.root.Position - hole).Magnitude < EEL.Sees then
			return true
		end
	end
	return false
end

local function eelStep(a: Awake, eel: Eel, now: number)
	local hole = Vector3.new(eel.x, eel.y, eel.z)
	if eel.at > 0 then
		if now < eel.at then -- at = the moment its mouth arrives
			return
		end
		eel.at = 0
		eel.ready = now + EEL.Again
		if lampAt(hole) then
			return -- the light drove it in while it still warned
		end
		-- whoever is on the line of its strike when the mouth arrives
		for player, d in divers do
			local to = d.root.Position - hole
			local along = math.clamp(to:Dot(eel.aim), 0, eel.reach + 1)
			if d.wet and (to - eel.aim * along).Magnitude < EEL.Wide then
				d.human.Health -= EEL.Bite * d.human.MaxHealth
				Rules.struck(d.rules)
				tell(player, d)
				if remote then
					remote:FireClient(player, "bite", eel.x, eel.y, eel.z)
				end
			end
		end
		return
	end
	if now < eel.ready then
		return
	end
	if lampAt(hole) then
		return
	end
	for _, d in divers do
		local to = d.root.Position - hole
		local far = to.Magnitude
		if d.wet and far < EEL.Sees and far > 0.5 then
			eel.at, eel.aim, eel.reach = now + EEL.Shows + EEL.Arrives, to.Unit, math.clamp(far, EEL.Least, EEL.Reach)
			eel.part:SetAttribute("Aim", eel.aim)
			eel.part:SetAttribute("Reach", eel.reach)
			eel.part:SetAttribute("Warned", now) -- clients draw warning, strike and sliding back from this moment
			return
		end
	end
end

local function burrow(a: Awake, x: number, z: number, out: Vector3)
	local y = floorAt(x, z) + 0.2
	local part = plain(Vector3.one, CFrame.new(x, y, z), Theme.Dive.Finds.DarkShell, "Block", folder)
	part.Name, part.Transparency = "DiveEel", 1
	table.insert(a.eels, { x = x, y = y, z = z, part = part, at = 0, ready = 0, aim = out, reach = EEL.Least })
end

local function wake(site: any): Awake
	local a: Awake = { site = site, seen = os.clock(), finds = {}, eels = {} }
	awake[site.id] = a
	for index, find in site.finds do
		if not spent[site.id .. ":" .. index] then
			lay(a, index, find)
		end
	end
	for _, spot in site.eels do
		local x, z = Sites.place(site, spot.x, spot.z)
		burrow(a, x, z, CFrame.Angles(0, site.yaw + spot.yaw, 0).LookVector)
	end
	return a
end

local function sleep(a: Awake)
	awake[a.site.id] = nil
	for _, model in a.finds do
		model:Destroy()
	end
	for _, eel in a.eels do
		eel.part:Destroy()
	end
end

local function sites(now: number)
	for _, d in divers do
		if d.wet or d.root.Position.Y < SeaConfig.Look.Reach then
			local site = Sites.near(d.root.Position.X, d.root.Position.Z, Config.Awake.Reach)
			if site then
				(awake[site.id] or wake(site)).seen = os.clock()
			end
		end
	end
	for _, a in awake do
		if os.clock() - a.seen > Config.Awake.Quiet then
			sleep(a)
		else
			for _, eel in a.eels do
				eelStep(a, eel, now)
			end
		end
	end
end

-- The tide lays new things where the old ones were taken, never before somebody's eyes.
local function turn(state: string)
	if state ~= "low" then
		return
	end
	for key, left in spent do
		if left > 1 then
			spent[key] = left - 1
		elseif not awake[key:match("^[^:]+") :: string] then
			spent[key] = nil
		end
	end
end

---------------------------------------------------------------------- lift bladders

local function liftY(l: Lift, now: number): number
	return math.min(Sea.height(l.x, l.z, now), l.y0 + (now - l.t0) * LIFT.Rise)
end

local function endLift(l: Lift)
	local i = table.find(lifts, l)
	if i then
		table.remove(lifts, i)
	end
	l.part:Destroy()
end

local function liftUp(player: Player, d: Diver): (boolean, string?)
	local c = host and host.current(player)
	if not c or not d.under then
		return false, "It needs water to rise through."
	end
	if #lifts >= LIFT.Most then
		return false, "The sea carries enough already."
	end
	local best, worth = nil, 0
	for _, slot in c.inv.bag do
		if slot and Items.Finds[slot.id] then
			local v = (Items.Items[slot.id].weight or 0) * slot.count
			if v > worth then
				best, worth = slot, v
			end
		end
	end
	if not best then
		return false, "You carry nothing the sea gave you."
	end
	local id, count = best.id, best.count
	count = hook("TakeItem", player, id, count) or 0
	if count <= 0 then
		return false, "You carry nothing the sea gave you."
	end
	local p, now = d.root.Position, SeaClock.now()
	local part = plain(Vector3.new(2.4, 2.4, 2.4), CFrame.new(p), Theme.Dive.Bladder, "Ball", folder)
	part.Name = "DiveLift"
	local l: Lift = { part = part, x = p.X, z = p.Z, y0 = p.Y, t0 = now, id = id, count = count }
	part:SetAttribute("Y0", p.Y)
	part:SetAttribute("T0", now)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Take", ("%s x%d"):format(Items.Items[id].name, count)
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Config.Finds.Hold, LIFT.Reach, false
	prompt.Parent = part
	prompt.Triggered:Connect(function(who) -- goes with the part
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if l.count <= 0 or not root or ((root :: BasePart).Position - part.Position).Magnitude > LIFT.Reach + 8 then
			return
		end
		local had = l.count
		l.count = 0
		local left = hook("GiveItem", who, id, had)
		l.count = if type(left) == "number" then left else had
		if l.count <= 0 then
			endLift(l)
		end
	end)
	table.insert(lifts, l)
	return true, nil
end

local function liftsStep(now: number)
	for i = #lifts, 1, -1 do
		local l = lifts[i]
		if now - l.t0 > LIFT.Stays then
			endLift(l)
		else
			l.part.CFrame = CFrame.new(l.x, liftY(l, now), l.z)
		end
	end
end

---------------------------------------------------------------------- the diver's kit

type Use = (Player, Diver) -> (boolean, string?) -- true = one is used up
local USES: { [string]: Use } = {}

function USES.DivingStone(_, d)
	if not d.wet or d.depth > Config.Bands[2].from then
		return false, "Take it in your arms at the surface."
	end
	d.stone = true
	attribute(d.char, "DiveStone", true)
	return true, nil
end

function USES.DiversLamp(player, d)
	if d.lamp > 0 then
		d.lamp = 0
		attribute(d.char, "DiveLamp", nil)
		return false, "You close the lamp. The rest of the oil is lost."
	end
	if (hook("TakeItem", player, "WhaleOil", 1) or 0) < 1 then
		return false, "The lamp is dry. It burns dwarf whale oil."
	end
	d.lamp = SeaClock.now() + Config.Lamp.Oil
	attribute(d.char, "DiveLamp", d.lamp)
	return false, nil
end

function USES.GooseGrease(_, d)
	d.rules.greased = Config.Use.GooseGrease.seconds
	return true, "You smell like a holiday."
end

function USES.Lungwort(_, d)
	d.rules.wort = Config.Use.Lungwort.seconds
	return true, nil
end

function USES.AirBladder(_, d)
	if not d.under then
		return false, "Keep it for when you need it."
	end
	d.rules.breath = math.min(Rules.full(d.rules), d.rules.breath + Config.Use.AirBladder.gives)
	return true, nil
end

function USES.LiftBladder(player, d)
	return liftUp(player, d)
end

function USES.Name(player, d)
	local p = d.root.Position
	if Sea.covers(p.X, p.Z) == false or Sea.depth(p.X, p.Z, SeaClock.now()) < Config.Names.Depth then
		return false, "Not here. Deep water, and the proper words."
	end
	local got = deed(player, "name_returned")
	return true, if got > 0 then "I return your dead to your waters. The water takes the name, gently." else "The water takes the name. She has heard you enough for now."
end

function Service.handles(def: any): boolean
	return type(def) == "table" and type(def.dive) == "string"
end

function Service.use(player: Player, list: any, index: number)
	local d, slot = follow(player), list[index]
	local def = slot and Items.Items[slot.id]
	if not d or not def then
		return
	end
	local id = slot.id
	if def.dive == "Open" then
		if d.wet then
			say(player, "Open it on dry ground.")
		elseif (hook("TakeItem", player, id, 1) or 0) == 1 and not hand(player, Items.Opens[id], true) then
			say(player, if id == "DrownedAmphora" then "Sea water, and one disappointed crab." else "Your pack is full.")
			if id == "SealedCask" then
				hook("GiveItem", player, id, 1)
			end
		end
		return
	end
	local used, why = USES[def.dive](player, d)
	if used then
		hook("TakeItem", player, id, 1)
	end
	if why then
		say(player, why)
	end
	tell(player, d)
end

---------------------------------------------------------------------- what a client may ask

local ASKS: { [string]: (Player, Diver) -> () } = {}

function ASKS.kick(player, d)
	if d.under and not Rules.kick(d.rules) then
		tell(player, d)
	end
end

function ASKS.tumble(player, d)
	local p = d.root.Position
	if d.wet and Sea.height(p.X, p.Z, SeaClock.now()) - Sea.level(p.X, p.Z, SeaClock.now()) > Config.Wave.Height * 0.5 then
		Rules.tumbled(d.rules)
		tell(player, d)
	end
end

function ASKS.stone(_, d) -- let go of it
	d.stone = false
	attribute(d.char, "DiveStone", nil)
end

function ASKS.board(player, d)
	local ships = neighbour("ShipService")
	if not ships or not ships.board then
		return
	end
	local p = d.root.Position
	local best, near = nil, 90
	for _, s in ships.near(p.X, p.Z, 160) do
		local _, _, z = ships.toShip(s.id, p.X, p.Y, p.Z)
		local x = ships.toShip(s.id, p.X, p.Y, p.Z)
		local far = math.abs(x) + math.abs(z) * 0.2
		if far < near then
			best, near = { id = s.id, side = if x < 0 then -1 else 1 }, far
		end
	end
	if best then
		local ok, why = ships.board(player, best.id, best.side)
		if not ok then
			say(player, if why == "too fast" then "She is moving too fast to catch." else "Swim closer to her side.")
		end
	end
end

local function asked(player: Player, what: unknown)
	local d = divers[player]
	local fn = type(what) == "string" and ASKS[what :: string]
	if d and fn and d.tokens >= 1 then
		d.tokens -= 1
		fn(player, d)
	end
end

---------------------------------------------------------------------- others

function Service.state(player: Player): Diver?
	return divers[player]
end

-- Where a drowned pack comes to rest (LootService finds no floor under open water).
function Service.sink(position: Vector3): Vector3
	if not Sea.covers(position.X, position.Z) then
		return position
	end
	local y = math.max(floorAt(position.X, position.Z) + 1, position.Y - Config.Loot.Sinks)
	return Vector3.new(position.X, math.min(y, position.Y), position.Z)
end

local ADMIN: { [string]: (Player, Diver, any) -> string } = {}
function ADMIN.site(_, d, id)
	local site = Sites.ById[id]
	if not site then
		return "No such place."
	end
	d.char:PivotTo(CFrame.new(site.x, Sea.height(site.x, site.z, SeaClock.now()) - 1, site.z))
	return site.name .. " lies below you."
end
function ADMIN.floor(_, d, id)
	local site = Sites.ById[id]
	if not site then
		return "No such place."
	end
	local x, z = Sites.place(site, 0, site.radius * 0.5)
	d.char:PivotTo(CFrame.new(x, site.floor + 10, z))
	d.rules.breath = Rules.full(d.rules)
	d.tellAt = 0
	return if -site.floor > Rules.limit(d.env.kit, d.env.press) + Config.Pressure.Breath then ("%s is %d studs down. Bare lungs last seconds here: take the Diver's kit first."):format(site.name, -site.floor) else "You stand before " .. site.name .. "."
end
function ADMIN.finds()
	table.clear(spent)
	for _, a in awake do
		sleep(a)
	end
	return "Every find lies in its place again."
end
function ADMIN.find(_, d, kindId)
	if not Sites.Kinds[kindId] then
		return "No such find."
	end
	local a: Awake = awake.admin or { site = { id = "admin", yaw = 0 }, seen = 0, finds = {}, eels = {} }
	awake.admin = a
	a.seen = os.clock() + 600
	local p = d.root.Position + d.root.CFrame.LookVector * 7
	local index = #a.finds + 1
	lay({ site = { id = "admin", x = p.X, z = p.Z, yaw = 0 }, seen = 0, finds = a.finds, eels = {} }, index, { kind = kindId, x = 0, y = p.Y - floorAt(p.X, p.Z) - 2, z = 0 })
	return Sites.Kinds[kindId].name .. " lies ahead of you."
end
function ADMIN.eel(_, d)
	local a: Awake = awake.admin or { site = { id = "admin", yaw = 0 }, seen = 0, finds = {}, eels = {} }
	awake.admin = a
	a.seen = os.clock() + 600
	local p = d.root.Position + d.root.CFrame.LookVector * 11
	burrow(a, p.X, p.Z, -d.root.CFrame.LookVector)
	return "An eel has its burrow ahead of you."
end
function ADMIN.life(_, d)
	ReplicatedStorage:SetAttribute("DiveLifeAt", d.root.Position + d.root.CFrame.LookVector * 26)
	return "A school and three jellyfish live ahead of you."
end
function ADMIN.beast(_, d, kind)
	if type(kind) ~= "string" or not Config.Beasts.Kinds[kind] then
		return "No such animal."
	end
	ReplicatedStorage:SetAttribute("DiveBeast", kind)
	ReplicatedStorage:SetAttribute("DiveBeastAt", d.root.Position + d.root.CFrame.LookVector * 30)
	return "It goes round ahead of you, if its model is in the game."
end
function ADMIN.guard(player, _, args)
	local kind = type(args) == "table" and args.kind
	if type(kind) ~= "string" or not siteOf(kind) then
		return "No such guard."
	end
	if args.how == "slain" then
		onSlain({ kind = kind })
	elseif args.how == "letgo" then
		onEnded(kind, "letgo", player)
	else
		ReplicatedStorage:SetAttribute("DiveOpen_" .. kind, nil)
		circle(siteOf(kind), true)
		player:SetAttribute("DivePass_" .. kind, nil)
		return kind .. " holds her place again."
	end
	return siteOf(kind).name .. " is open."
end
function ADMIN.breath(_, d, share)
	d.rules.breath = Rules.full(d.rules) * math.clamp(tonumber(share) or 1, 0, 1)
	return "Breath set."
end
function ADMIN.cold(_, d, share)
	d.rules.cold = math.clamp(tonumber(share) or 0, 0, 1)
	return "Cold set."
end
function ADMIN.kit(player)
	for _, item in { { "DiversLamp", 1 }, { "WhaleOil", 6 }, { "DiversHook", 1 }, { "SaltDrakeSkins", 1 }, { "DivingStone", 5 }, { "LiftBladder", 5 }, { "AirBladder", 3 }, { "GooseGrease", 3 }, { "Lungwort", 3 } } do
		hook("GiveItem", player, item[1], item[2])
	end
	return "Diver's kit in your pack."
end

function Service.admin(op: string, player: Player, arg: any): any
	local d, run = follow(player), ADMIN[op]
	if not d or not run then
		return { ok = false, msg = if run then "You have no character." else "Unknown diving tool." }
	end
	local msg = run(player, d, arg)
	tell(player, d)
	return { ok = true, msg = msg }
end

function Service.init(h: Host)
	host = h
end

function Service.start()
	folder = Instance.new("Folder")
	folder.Name = "DiveFinds"
	folder.Parent = workspace
	local r = Instance.new("RemoteEvent")
	r.Name = "DiveRemote"
	r.Parent = ReplicatedStorage
	remote = r
	r.OnServerEvent:Connect(asked)
	local admin = Instance.new("BindableFunction")
	admin.Name = "DiveAdmin"
	admin.OnInvoke = Service.admin
	admin.Parent = ServerStorage
	Players.PlayerRemoving:Connect(function(player)
		divers[player] = nil
	end)
	local tides = neighbour("SeaService")
	if tides then
		tides.DryChanged:Connect(turn)
	end
	local beasts = neighbour("LeviathanService")
	if beasts then
		beasts.Ended:Connect(onEnded)
		beasts.Slain:Connect(onSlain)
		for _, site in Sites.Sites do
			if site.guard then
				circle(site, true)
			end
		end
	end
	RunService.Heartbeat:Connect(function(dt)
		owed += dt
		if owed < NET.Step then
			return
		end
		local step = math.min(owed, 1)
		owed = 0
		local now = SeaClock.now()
		for _, player in Players:GetPlayers() do
			swim(player, step, now)
		end
		sites(now)
		liftsStep(now)
	end)
end

return Service
]=] })
table.insert(NEW, { path = 'ServerScriptService.DiveServer', class = 'Script', source = [=[
--!strict
-- Purpose: starts swimming and diving on the server.
-- Dependencies: ServerScriptService.DiveService (GameServer hands it the character functions).
-- Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("DiveService")).start()
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.SeaSwim', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the sea's swimming, handed over to Diving.DiveClient; keeps the name and calls SeaClient knows.
-- Dependencies: ReplicatedStorage.Diving.
-- Public: start(), step(dt), isSwimming() -> boolean. Character attribute "SeaSwim" is true while afloat.
return (require :: any)(game:GetService("ReplicatedStorage"):WaitForChild("Diving"):WaitForChild("DiveClient"))
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
-- The world tone as a function:]=], [=[
-- [ElysiumDiving] the four waters: fog = what the eye loses itself in, tint = what the water does to colour, shaft = light from above
UI.Dive = {
	Bands = {
		{ fog = hex("#3F9A97"), tint = hex("#C6E4DC"), shaft = hex("#CFEDE4") },
		{ fog = hex("#1F6C84"), tint = hex("#9CC6CE"), shaft = hex("#A6D0D8") },
		{ fog = hex("#1F5676"), tint = hex("#7F9FB0"), shaft = hex("#7FA6B8") },
		{ fog = hex("#20425C"), tint = hex("#7E97A8"), shaft = hex("#4F6E84") },
	},
	Region = { reefs = hex("#5FB0AE"), storm = hex("#51707A"), north = hex("#5C8F8E"), south = hex("#46598A"), cradle = hex("#6F9196") }, -- pulls the fog a little towards the sea it is in
	Breath = hex("#BFE9F0"), Low = hex("#C98F86"), Cold = hex("#8FB4C6"),
	Lamp = hex("#A3231A"), LampCast = hex("#FF8F45"), Eyes = hex("#9CC6D8"), Glass = hex("#5A1512"), Bladder = hex("#A38B6A"), Bubble = hex("#D8F0F0"), Mote = hex("#A9C6BB"),
	Life = { Glow = { hex("#63F0DD"), hex("#A98CFF"), hex("#FF86A8") }, Fish = hex("#B9CDCA"), Deep = hex("#12303F") }, -- cold or the reef's own colours, never gold
	Weed = { hex("#4A5638"), hex("#5B5A34"), hex("#3B4A3C") },
	Floor = { orchard = hex("#7C7660"), storm = hex("#4D5558"), north = hex("#7E8C8C"), reefs = hex("#B0A98E"), south = hex("#54566A"), cradle = hex("#75766A"), bay = hex("#77786A") },
	Finds = {
		Clay = hex("#A2745A"), Rust = hex("#6B5A4E"), Oak = hex("#3A3029"), Copper = hex("#6F9A86"), Bronze = hex("#8A7A52"), Silver = hex("#A9ABA6"),
		Red = hex("#8E3B3A"), Shell = hex("#B8AE9C"), DarkShell = hex("#3C4148"), Glass = hex("#8FB4C6"), Lapis = hex("#2F4F86"), Bone = hex("#C9BFA6"),
	},
}

-- The world tone as a function:]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ItemData', hunks = { { [=[

-- What a new Ringbearer starts with.]=], [=[

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

-- What a new Ringbearer starts with.]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
	{
		name = "World",
]=], [=[
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
	{
		name = "World",
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Locomotion', hunks = { { [=[
	-- parkour: the pose of the move takes the whole body, eased in and out ----------
]=], [=[
	-- [ElysiumDiving] in the water the whole body swims; the root itself is tilted by DiveClient
	local sw = type(opts) == "table" and opts.swim or nil
	st.swW = math.clamp((st.swW or 0) + (sw and dt / 0.22 or -dt / 0.3), 0, 1)
	if sw then st.swPose = sw end
	if st.swW > 0 and st.swPose then
		local w = smooth(st.swW)
		toward(pose, st.swPose, w)
		dashDrop *= 1 - w
		full = math.max(full, w)
	end -- [ElysiumDiving] end

	-- parkour: the pose of the move takes the whole body, eased in and out ----------
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.RecipeConfig', hunks = { { [=[
R.SmithingCategoryOrder = {]=], [=[
-- [ElysiumDiving] diver's kit (ReplicatedStorage.Diving.DiveItems)
do
	local set = game:GetService("ReplicatedStorage"):WaitForChild("Diving", 5)
	if set then
		for _, row in ipairs(require(set:WaitForChild("DiveItems")).Recipes) do table.insert(R.Crafting, row) end
		table.insert(R.CraftingCategoryOrder, "Diving")
	end
end -- [ElysiumDiving] end
R.SmithingCategoryOrder = {]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.CraftData', hunks = { { [=[
function D.extend(ext) table.insert(D.extensions, ext) end
]=], [=[
function D.extend(ext) table.insert(D.extensions, ext) end
-- [ElysiumDiving] what divers bring up is sold on the market
do
	local set = game:GetService("ReplicatedStorage"):WaitForChild("Diving", 5)
	if set then
		local dive = require(set:WaitForChild("DiveItems"))
		D.extend({ guide = function(id) return dive.Value[id] end, category = function(id) return dive.Value[id] and "material" or nil end })
	end
end -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.Recipes', hunks = { { [=[
for _, e in ipairs(R.Crafting) do gradedBase[e.output] = true end]=], [=[
for _, e in ipairs(R.Crafting) do if e.graded ~= false then gradedBase[e.output] = true end end -- [ElysiumDiving] a row may say it is not graded]=] }, { [=[
outputQty = e.qty or 1, graded = true,]=], [=[
outputQty = e.qty or 1, graded = e.graded ~= false, -- [ElysiumDiving]]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
WaitForChild("StyleService")).init({ current = current, notify = notify })
]=], [=[
WaitForChild("StyleService")).init({ current = current, notify = notify })
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
]=] }, { [=[
	if EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]
]=], [=[
	if EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]
	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.LootService', hunks = { { [=[
	local spot = hit and hit.Position or position
]=], [=[
	local spot = hit and hit.Position or position
	if not hit then -- [ElysiumDiving] open water has no floor to hit: a drowned pack sinks to the sea bed, or as far as it goes
		local dive = game:GetService("ServerScriptService"):FindFirstChild("DiveService")
		if dive then spot = (require(dive) :: any).sink(position) end
	end -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
	local top = 2.2
]=], [=[
	local top = 2.2
	if target.char:GetAttribute("Swim") then -- [ElysiumDiving] a swimmer is met where the body lies
		local up = target.root.CFrame.UpVector
		return pos - up * 2.7 * s, pos + up * top * s, 1.0 * s + 0.35
	end -- [ElysiumDiving] end
]=] }, { [=[
	if not f.player then return 0 end
	local late = ]=], [=[
	if not f.player or f.char:GetAttribute("Swim") then return 0 end -- [ElysiumDiving] nobody falls in the water
	local late = ]=] }, { [=[
function attack(f, kind)
]=], [=[
function attack(f, kind)
	local swim = f.char:GetAttribute("Swim") -- [ElysiumDiving] "top": both arms keep the head up; "under": light blows only, slower
	if swim and (swim == "top" or kind ~= "Light") then return false end -- [ElysiumDiving] end
]=] }, { [=[
		if inAir and set.Air then
]=], [=[
		if not swim and inAir and set.Air then -- [ElysiumDiving]
]=] }, { [=[
		elseif t <= (f.dashAttackUntil or 0) or (f.sprinting and flatSpeed(f) >= ACFG.Input.SprintAttackSpeed) then
]=], [=[
		elseif not swim and (t <= (f.dashAttackUntil or 0) or (f.sprinting and flatSpeed(f) >= ACFG.Input.SprintAttackSpeed)) then -- [ElysiumDiving]
]=] }, { [=[
	rate = math.clamp(rate, 0.6, range and move.f[1] / range.startup[1] or 1.25)
]=], [=[
	rate = math.clamp(rate, 0.6, range and move.f[1] / range.startup[1] or 1.25)
	if swim then rate *= 0.72 end -- [ElysiumDiving] DiveConfig.Fight.Rate
]=] }, { [=[
function dodge(f, fwd, side)
]=], [=[
function dodge(f, fwd, side)
	if f.char:GetAttribute("Swim") then return false end -- [ElysiumDiving] the water has its own burst
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
-- Test hook: ServerStorage.AdminDebug]=], [=[
-- [ElysiumDiving] dive sites, finds, breath and the leviathans' hold on their places
handlers.Dive = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("DiveAdmin")
	if not hook then return { ok = false, msg = "Diving is not installed." } end
	if type(op) ~= "string" then return { ok = false, msg = "Unknown diving tool." } end
	return hook:Invoke(op, player, args)
end -- [ElysiumDiving] end

-- Test hook: ServerStorage.AdminDebug]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
	end -- [ElysiumLore] end
]=], [=[
	end -- [ElysiumLore] end
	-- [ElysiumDiving] every site of DiveSites and every kind of find is listed here by itself
	local okDive, dives = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("Diving")) end)
	if okDive and dives then
		local dt = addTab("Diving", 11)
		local dl = scroller(dt, { Size = UDim2.fromScale(1, 1) })
		row(dl, "Diver's kit", nil, "LAMP, OIL, HOOK, SKINS, STONES, BLADDERS, GREASE, LUNGWORT", { { text = "Give", variant = "primary", onClick = function() call("Dive", "kit") end } }, 1)
		row(dl, "Breath", nil, "SET YOUR BREATH", { { text = "Full", width = 70, onClick = function() call("Dive", "breath", 1) end }, { text = "Low", width = 70, onClick = function() call("Dive", "breath", 0.2) end } }, 2)
		row(dl, "Cold", nil, "SET HOW COLD YOU ARE", { { text = "Warm", width = 70, onClick = function() call("Dive", "cold", 0) end }, { text = "Numb", width = 70, onClick = function() call("Dive", "cold", 0.8) end } }, 3)
		row(dl, "Finds", nil, "EVERY FIND BACK IN ITS PLACE", { { text = "Renew", onClick = function() call("Dive", "finds") end } }, 4)
		row(dl, "Moray", nil, "A BURROW AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "eel") end } }, 5)
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
		for i, site in ipairs(dives.Sites.Sites) do
			local buttons = {
				{ text = "Above", width = 70, onClick = function() call("Dive", "site", site.id) end },
				{ text = "Floor", width = 70, onClick = function() call("Dive", "floor", site.id) end },
			}
			if site.guard then
				table.insert(buttons, { text = "Slain", width = 64, onClick = function() call("Dive", "guard", { kind = site.guard, how = "slain" }) end })
				table.insert(buttons, { text = "Let go", width = 70, onClick = function() call("Dive", "guard", { kind = site.guard, how = "letgo" }) end })
				table.insert(buttons, { text = "Hold", width = 64, onClick = function() call("Dive", "guard", { kind = site.guard, how = "hold" }) end })
			end
			row(dl, site.name, nil, ("%d STUDS DOWN%s"):format(-site.floor, site.guard and (" · HELD BY " .. string.upper(site.guard)) or ""), buttons, 10 + i)
		end
		local kinds = {}
		for id in pairs(dives.Sites.Kinds) do table.insert(kinds, id) end
		table.sort(kinds)
		for i, id in ipairs(kinds) do
			row(dl, "Dive find: " .. dives.Sites.Kinds[id].name, nil, "LIES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "find", id) end } }, 40 + i)
		end
	end -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
local PARKOUR = ReplicatedStorage:FindFirstChild("Parkour") and require(ReplicatedStorage.Parkour) -- optional: momentum moves
]=], [=[
local PARKOUR = ReplicatedStorage:FindFirstChild("Parkour") and require(ReplicatedStorage.Parkour) -- optional: momentum moves
local DIVE = ReplicatedStorage:FindFirstChild("Diving") and require(ReplicatedStorage.Diving:WaitForChild("DiveClient")) -- [ElysiumDiving] how swimmers look
]=] }, { [=[
		local moveW = 1 - r.fullW
]=], [=[
		local moveW = 1 - r.fullW
		-- [ElysiumDiving] a blow under water: the swimming body gives arms and chest back to the weapon, the legs only for a kick
		r.waterW = math.clamp((r.waterW or 0) + (r.locoOpts.swim and r.play and not riding and dt / 0.12 or -dt / 0.2), 0, 1)
		local dryW = r.waterW * r.waterW * (3 - 2 * r.waterW) -- [ElysiumDiving] end
]=] }, { [=[
				local cw = mp and r.legW * combatW or 1
]=], [=[
				local cw = mp and r.legW * (src and LEG_BLOWS[src] and math.max(combatW, dryW) or combatW) or 1 -- [ElysiumDiving]
]=] }, { [=[
				local cw = combatW
]=], [=[
				local cw = math.max(combatW, dryW) -- [ElysiumDiving]
]=] }, { [=[
((riding and key == "R") and 1 or upperMove)
]=], [=[
((riding and key == "R") and 1 or upperMove) * (1 - dryW) -- [ElysiumDiving]
]=] }, { [=[
 and (weights.full or 0) < 0.5
]=], [=[
 and ((weights.full or 0) < 0.5 or dryW > 0.5) -- [ElysiumDiving]
]=] }, { [=[
char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")
]=], [=[
char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")
			opts.swim = DIVE and DIVE.pose(char, root, dt) or nil -- [ElysiumDiving]
]=] } } })
local WAS = { { 'ReplicatedStorage.ElysiumTheme', [=[
fog = hex("#143A5A"), tint = hex("#6E93A6")]=], [=[
fog = hex("#1F5676"), tint = hex("#7F9FB0")]=] }, { 'ReplicatedStorage.ElysiumTheme', [=[
fog = hex("#080F26"), tint = hex("#4C6478")]=], [=[
fog = hex("#20425C"), tint = hex("#7E97A8")]=] }, { 'ReplicatedStorage.ElysiumTheme', [=[
LampCast = hex("#FF8F45"), Glass]=], [=[
LampCast = hex("#FF8F45"), Eyes = hex("#9CC6D8"), Glass]=] }, { 'StarterPlayer.StarterPlayerScripts.AdminClient', [=[
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
]=], [=[
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
]=] } }

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for _, w in ipairs(WAS) do -- an earlier install of this set: its old lines first
		local at = w[1] == p.path and not string.find(src, w[3], 1, true) and string.find(src, w[2], 1, true)
		if at then
			src = src:sub(1, at - 1) .. w[3] .. src:sub(at + #w[2])
			applied += 1
		end
	end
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
local first = not ServerStorage:FindFirstChild("DivingInstallBackup")
local backup = ServerStorage:FindFirstChild("DivingInstallBackup") or Instance.new("Folder")
backup.Name = "DivingInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
if first then -- what stood in the place of a new script comes back with the undo
	for _, n in ipairs(NEW) do
		local was = find(n.path)
		if was then
			local copy = was:Clone()
			copy.Name = n.path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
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
local rv = ServerStorage:FindFirstChild("DivingInstallReport") or Instance.new("StringValue")
rv.Name = "DivingInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[DivingInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

