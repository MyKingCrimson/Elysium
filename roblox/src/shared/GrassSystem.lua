--!native
--!optimize 2
-- Elysium: Ringbearers — grass that sways in the wind and parts when walked through
-- Put this ModuleScript in ReplicatedStorage, named "GrassSystem".
-- Started by StarterPlayerScripts.GrassClient. Client only: every player
-- grows their own grass, so it costs the server and the network nothing.
--
-- How it works
--   * The world around the camera is split into square chunks (CFG.ChunkSize).
--     Chunks within CFG.Radius get grass; chunks that fall out of range give
--     their blades back to a pool, so the part count stays flat while you travel.
--   * A chunk's blades are placed once by raycasting down onto the ground and
--     remembered, so walking back is free. Grass grows on Grass / LeafyGrass
--     terrain and on ground parts painted any grassy tone, fresh green to dry
--     olive (CFG.Ground: by hue, so dirt, sand, rock and roads stay bare).
--     Where the map has ground folders (ElysiumMap.Ground / .Terrain) only
--     parts inside them grow grass, so roofs, walls and floors never do; a part
--     elsewhere can opt in with the tag or attribute GrassGround. Steep slopes,
--     building materials and anything tagged or attributed NoGrass are
--     skipped. Blades take the colour of the ground they stand on, shifted
--     towards a few grass tones in wide patches (CFG.Tones).
--   * Each blade is one thin WedgePart (a triangle seen from the side). Blades
--     are anchored, have no collision, no queries, no touch and no shadow, and
--     all of them are moved with one workspace:BulkMoveTo call per frame.
--   * Wind: workspace.GlobalWind if it is set, otherwise CFG.Wind. A travelling
--     sine wave plus slow noise gusts that roll across the field.
--   * Walking: every character (players, NPCs, horses: any model with a
--     Humanoid) pushes blades within CFG.PushRadius away from it. Blades fold
--     fast and spring back slowly, so a trail stays behind you for a moment.
--   * Cost control: chunks near you animate every frame, mid-range chunks every
--     other frame, far chunks hold still at their rest lean. Chunks behind
--     the camera animate at a quarter rate. Which chunks should exist is worked
--     out a few times a second, not every frame. Blade count, range
--     and animation range follow Roblox's graphics quality (Low/Medium/High),
--     or GrassSystem.setQuality(name). The player's "Quality" attribute
--     (0..3, written by QualityService and the Graphics setting) wins when set.
--   * Wake: a moving character pushes blades ahead of and beside it further
--     than a standing one, and released blades spring back with a small
--     overshoot instead of easing straight up.
--   * Sprigs (the main look once ReplicatedStorage.GrassSprigs holds the
--     sprig meshes): each part is a small 3D mesh of nine short curved blades
--     standing in a clump, coloured like the ground it stands on. One part
--     then draws nine real blades, so the meadow is far denser for the same
--     number of moving parts. A sprig hinges at the root like a single blade.
--     Without the meshes the grass falls back to single blades.
--   * Curved blades (single-blade fallback only): at Medium and High the nearest band of grass is built
--     from two parts per blade (a stem and a tip). The tip bends further
--     than the stem and trails it a little, so blades curve instead of
--     tilting like boards.
--   * Variety: sprig meshes come in kinds, told apart by the mesh's name.
--     Grass* is the common clump, Tall* is seed stalks that stand in the lush
--     patches, Clover* is low leaf that fills the thin patches.
--   * Carpet (GrassCarpet, once its meshes are in GrassSprigs): patches of thick low grass that never
--     move cover the ground under the sprigs and carry the field on far past them, so the moving sprigs
--     only reach QUALITY's Carpet.Near and the grass still looks fuller and goes further.
--   * Meadow (GrassMeadow, GrassRings, GrassTouch, once all their meshes are in ReplicatedStorage.GrassMeadowParts):
--     the new look. It takes the place of the sprig meshes and the carpet: moving clumps near you, still rings to the
--     horizon, weeds, wild and kept places, and grass that answers WorldTouch (fire, cuts, bolts, water, footsteps).
--     Without the meshes everything above stays as it was.
--   * Trample: heavy or fast movers leave the grass lying for a while
--     (CFG.Trample), so a horse or a sprint leaves a trail that slowly stands up.
--   * Landings: anything that bends grass and lands hard sends out a ring.
--   * Sweeps: GrassSystem.sweep(origin, direction, length, width, strength,
--     seconds) lays the grass along a line (a sword's wind, a dash).
--   * Cutting: GrassSystem.cut(position, radius) crops the blades there to
--     stubble, throws a few clippings and lets them grow back (CFG.Cut).
--   * Bloom: GrassSystem.bloom(position, radius, seconds) opens extra flowers
--     for a while (healing magic).
--   * Clearings: GrassSystem.clear(position, radius) -> id keeps the grass short and sparse
--     around a spot until GrassSystem.unclear(id) (Alchemy flowers stay findable).
--   * Impulses: GrassSystem.impulse(position, radius, strength, seconds) sends
--     one ring of bent grass outward (spell bursts, landings, heavy hits).
--   * Motes: a single capped emitter of drifting glow motes follows the player
--     over grass, more of them at dusk and night. Off at the lowest quality.
--
-- Tuning lives in CFG and QUALITY below. GrassSystem.stats() returns the
-- live blade count and the average milliseconds per frame.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
-- biome grass sets (which grass grows where); optional: without it every spot is the original meadow
local Biomes = nil
do
	local m = script.Parent:FindFirstChild("GrassBiomes") or ReplicatedStorage:FindFirstChild("GrassBiomes")
	if m then
		local ok, mod = pcall(require, m)
		if ok then Biomes = mod else warn("[GrassSystem] GrassBiomes failed to load:", mod) end
	end
end

-- the carpet of low, thick grass (optional: without it, or without its meshes, the sprigs do everything)
local Carpet = nil
do
	local m = script.Parent:FindFirstChild("GrassCarpet") or ReplicatedStorage:FindFirstChild("GrassCarpet")
	if m then
		local ok, mod = pcall(require, m)
		if ok then Carpet = mod else warn("[GrassSystem] GrassCarpet failed to load:", mod) end
	end
end
-- one table, because this file is close to Luau's limit of 200 local variables:
--   on = its meshes are installed; ms = time spent since the last stats; look, LOD, radius(), refresh() below
local Cover = { on = false, ms = 0 }
-- the meadow: Cover.meadow = its meshes are installed and it is the grass now. Cover.carpet = the carpet it replaces.
Cover.meadow, Cover.carpet = false, Carpet
do
	local names = { "GrassMeadow", "GrassRings", "GrassTouch" }
	local mods = {}
	for _, name in names do
		local m = ReplicatedStorage:FindFirstChild(name)
		if not m then break end
		local ok, mod = pcall(require, m)
		if not ok then
			warn("[GrassSystem]", name, "failed to load:", mod)
			break
		end
		table.insert(mods, mod)
	end
	if Biomes and #mods == #names then Cover.Look, Cover.Rings, Cover.Touch = mods[1], mods[2], mods[3] end
	-- camps, streets and wet edges the map has tagged "GroundUse" (Cover.Use is set once its meshes are installed)
	local m = Cover.Look and ReplicatedStorage:FindFirstChild("GrassGround")
	if m then
		local ok, mod = pcall(require, m)
		if ok then Cover.Ground = mod else warn("[GrassSystem] GrassGround failed to load:", mod) end
	end
	-- the floors of the five woods come with it, once their shapes are installed
	m = Cover.Ground and ReplicatedStorage:FindFirstChild("GrassWoodFloor")
	if m then
		local ok, mod = pcall(require, m)
		if ok then Cover.Floor = mod else warn("[GrassSystem] GrassWoodFloor failed to load:", mod) end
	end
end

local Grass = {}

local CFG = {
	ChunkSize = 16, -- studs per chunk side
	ChunksPerFrame = 2, -- most chunks grown per frame (spreads raycasts out)
	PlanBudgetMs = 0.8, -- (was 1.2; Dec 15, with nearest-first ranking from the lead point: riding on High 52-55 -> 56-58.5 fps, grass stays full around the rider, the outer ring fills in a little later) most milliseconds a frame spends growing, showing and re-detailing chunks; the rest waits for the next frame
	CarpetBudgetMs = 0.3, -- most milliseconds a frame spends placing the carpet (times Fast.CarpetMul at a gallop)
	RingsBudgetMs = 0.6, -- the same for the meadow's rings; twice as much while more than RingsBusy tiles still wait (after a jump)
	RingsBusy = 200,
	RingsMostMs = 1.6, -- and never more than this
	SlowFrame = 1 / 50, SlowShare = 0.6, -- when frames take longer than SlowFrame, both budgets shrink to this share
	LateMs = 0.25, -- most milliseconds a frame spends on map parts that just arrived
	LateWait = 0.2, -- seconds after such a part before the chunks under it are placed again (all of a burst at once)
	HidesPerFrame = 3, -- chunks given back in a frame (a sixth of them when many wait, after a jump)
	Ahead = { Seconds = 0.3, Most = 14, Share = 0.25 }, -- moving fast, the whole meadow is centred this far ahead of you (studs at most, and share of the moving blades' reach)
	SpareKeep = 40, SpareAfter = 45, -- spare parts of one meadow mesh that are kept, and for how many seconds the rest is
	LateReach = 400, -- studs around you in which a map part that streams in late re-places the grass under it
	CacheChunks = 900, -- most chunks whose placed blades are remembered; past this the furthest are forgotten (regrown if you come back)
	Height = { 0.7, 1.6 }, -- blade height range (wedge fallback)
	Width = { 0.24, 0.45 }, -- blade width range (wedge fallback)
	Thickness = 0.06,
	MaxSlope = 0.72, -- surface normal Y below this: too steep for grass
	Wind = Vector3.new(1, 0, 0.35), -- used when workspace.GlobalWind is zero
	WindSway = 8, -- degrees of steady lean and sway (kept small: grass should stir, not thrash)
	WindSpeed = 1.7, -- sway speed
	WindWave = 0.12, -- how tightly the sway wave travels across the field
	GustStrength = 9, -- extra degrees in a gust
	GustScale = 0.018, -- gust patch size (smaller = bigger patches)
	GustSpeed = 6, -- studs per second the gust pattern drifts downwind
	PushRadius = 3.6, -- studs around a character's feet that part the grass
	PushAngle = 58, -- degrees a blade folds right under a foot
	PushIn = 20, -- fold speed (higher = snappier)
	SpringHz = 0.75, -- spring-back: swings per second of a released blade
	SpringDamping = 0.62, -- 1 = no overshoot, lower = more wobble after release
	SpringOvershoot = 0.22, -- furthest a blade may swing past upright (share of PushAngle)
	PushSpeedFull = 26, -- studs/s at which a mover pushes its widest wake
	PushSpeedGrow = 0.45, -- wake radius gained at that speed (share of PushRadius)
	WakeBias = 0.55, -- at that speed, how much blades fold along the travel direction instead of straight away
	CurveLow = 0.55, -- curved blades: share of the lean the stem takes
	CurveHigh = 1.45, -- and the tip (more than 1: the tip bends past the stem)
	CurveWhip = 0.05, -- how far the tip trails behind when a blade swings back (radians per unit of swing speed)
	CrossWave = 0.3, -- share of the sway that comes from a second, faster ripple running at an angle
	PlanInterval = 0.25, -- seconds between checks of which chunks should exist (sooner when you cross a chunk edge)
	PlanLead = 0.35, -- seconds ahead along your travel that chunks are ranked from, so grass ahead of a rider is drawn first
	PlanLeadMax = 120, -- studs/s above which movement counts as a teleport (no lead)
	-- Fast travel (a galloping horse): grass ahead must be grown sooner than at a walk. From From studs/s to
	-- Full studs/s the lead grows to LeadMul x PlanLead and the growing budget to BudgetMs; the wind sway of
	-- the mid and far bands slows by AnimSlow there to pay for it (a blur at that speed anyway).
	Fast = { From = 22, Full = 55, LeadMul = 2.2, BudgetMs = 1.5, AnimSlow = 2, CarpetMul = 2 },
	-- Where grass grows on parts. Hue in degrees (0 red, 60 yellow, 120 green): olive and dry meadow
	-- (~55-65) grow grass, dirt and sand (~20-45) do not. Folders: ground folders under workspace.ElysiumMap;
	-- when any exists, only parts inside them (or tagged / attributed GrassGround) grow grass.
	Ground = {
		Hue = { 48, 170 }, MinSaturation = 0.1, MinValue = 0.16,
		Folders = { "Ground", "Terrain" }, Tag = "GrassGround",
		-- The remade map marks each ground facet with a Ground attribute. Facets that carry one grow
		-- grass by kind instead of by hue (so bare-earth and forest floors grow too, in their biome's
		-- colours); kinds not listed stay bare (Rock, Snow, Bed = river and sea beds).
		Kinds = { Grass = true, Earth = true, Ash = true, Sand = true },
		-- Ground pieces without that attribute are read by their colour (Cover.kindOf): green ones grow grass, grey
		-- rock never. Brown and tan ones count as Earth and Sand only in these folders; elsewhere (woods, road
		-- banks, fields) brown is a path, a rut or ploughed land and stays bare.
		ByColour = { NewLandGround = true },
		Dull = 0.12, Tan = 0.58, Dark = 0.33, -- below this saturation = rock; brown brighter than Tan = sand, darker than Dark = a bed
		Water = 0.3, -- such sand and earth below this height is sea floor
		-- Village greens: grassy plates outside the ground folders, by name.
		Greens = { Common = true },
		-- Folders with nothing but trees, under any child of ElysiumMap: rays pass them, so a wood's floor grows grass.
		TreeFolders = { MeadowLife = true, Wood = true, Forests = true },
		BareMaterials = { "Brick", "Cobblestone", "Concrete", "WoodPlanks", "Wood", "Slate", "Marble", "Granite",
			"Pebble", "Metal", "CorrodedMetal", "DiamondPlate", "Glass", "Fabric", "Pavement", "Asphalt", "Basalt",
			"Limestone", "Sandstone", "Sand", "Rock", "Salt", "Ice", "Glacier", "Snow", "ClayRoofTiles",
			"RoofShingles", "CeramicTiles", "Plaster", "Carpet", "Leather", "Cardboard", "Rubber", "Foil", "Neon" },
	},
	-- Grass tones laid over the ground's colour in wide patches (noise, so they keep their place):
	-- Scale = patch size (smaller = bigger), Strength = how far a blade moves towards the tone.
	Tones = {
		Scale = 0.0065, Strength = 0.34,
		Fresh = Color3.fromRGB(104, 156, 66), Dry = Color3.fromRGB(182, 166, 96), Cool = Color3.fromRGB(72, 128, 98),
		DryTall = 0.35, -- extra share of seed stalks in dry patches
	},
	BehindRate = 12, -- chunks outside the view animate every this many frames (was 4, then 8; Dec 15 perf pass: unseen, so only the springs need to keep going)
	ViewMargin = 12, -- degrees added to the camera's half angle before a chunk counts as out of view
	NearShare = 0.4, -- (was 0.5, Dec 15 perf) share of the full-rate range (Anim) that really moves every frame; the rest of it every 2nd
	MidRate = 4, -- chunks between NearShare of Anim and Anim move every this many frames (was 2, then 3)
	FarRate = 10, -- chunks between Anim and Anim2 move every this many frames (was 4, then 6; Dec 15 clean test with MidRate 4, BehindRate 12, StillAngle 0.01: riding 52 -> 54.5 fps; Dec 15: a full meadow on High moved ~1,200 parts a frame, 2.9 ms of BulkMoveTo)
	StillAngle = 0.01, -- (was 0.003, then 0.005, Dec 15 perf) radians: a blade whose lean changed less than this since it was last posed is not moved
	RescanInterval = 5, -- seconds between safety re-scans for things that bend grass (events catch the rest)
	MaxImpulses = 8, -- live impulse rings (the oldest is dropped)
	ImpulseBand = 0.35, -- width of an impulse ring's bent band (share of its radius, at least 2 studs)
	LushScale = 0.03, -- size of the tall-grass patches (smaller = bigger patches)
	LushHeight = 0.3, -- extra blade height in the middle of a lush patch (share)
	LushWidth = 0.25, -- extra blade width there (share)
	Flutter = 0.03, -- radians of small fast wobble across the wind
	Trample = {
		Hold = 0.75, -- how flat trampled grass stays (share of a full fold)
		Fade = 14, -- seconds for fully trampled grass to stand up again
		Heavy = 1.3, -- root size factor (see PushRadius) from which a mover tramples at full weight (horses)
		RunWeight = 0.6, -- weight of a light mover at PushSpeedFull; standing still tramples nothing
	},
	Land = {
		Speed = 26, -- studs/s of fall at which a landing sends out a ring
		Radius = { 5, 11 }, -- ring radius at that speed and at three times it
		Strength = 0.85,
		Time = 0.55,
	},
	MaxSweeps = 8, -- live sweeps (the oldest is dropped)
	Cut = {
		To = 0.3, -- height left after a cut (share)
		Delay = 20, -- seconds before cut grass starts to grow back
		Regrow = 25, -- seconds it then takes
		PerFrame = 24, -- cut blades re-sized per frame while they grow (spreads the work)
		Clippings = { [0] = 0, 4, 8, 14 }, -- flying bits per cut, by quality level
		ClipTime = 0.8,
		MaxClippings = 40,
	},
	Bloom = {
		Max = { [0] = 0, 12, 24, 36 }, -- extra flower heads per bloom, by quality level
	},
	Sprigs = {
		Tall = { Share = 0.4, Above = 0.7, Height = { 1.5, 2.3 }, Width = { 0.7, 1.1 }, Straw = 0.3 }, -- seed stalks where lushness is above this
		Clover = { Share = 0.45, Below = 0.32, Height = { 0.3, 0.5 }, Width = { 1.2, 1.9 }, Deepen = 0.12 }, -- low leaf where it is below this
		-- biome kinds (GrassBiomes sets ask for them; meshes Reed*, Tuft*, Fern*, Cushion*)
		Reed = { Height = { 1.7, 2.6 }, Width = { 0.9, 1.3 } }, -- riverbanks and marsh
		Tuft = { Height = { 0.7, 1.2 }, Width = { 1.2, 1.8 }, Straw = 0.35 }, -- dry curled clump: causse, heath, upland, ash, dunes
		Fern = { Height = { 1.1, 1.7 }, Width = { 1.6, 2.4 }, Deepen = 0.08 }, -- forest floor
		Cushion = { Height = { 0.5, 0.8 }, Width = { 1.4, 2.0 } }, -- low dense mound: heath and alpine
		Folder = "GrassSprigs", -- in ReplicatedStorage: one MeshPart per sprig shape (roblox/assets/grass/sprig*.obj)
		Height = { 0.9, 1.6 }, -- sprig height: grass reaches the shin to the knee of a 5.5 stud character
		Width = { 1.4, 2.2 }, -- sprig footprint; neighbours overlap, so the ground is covered
	},
	Motes = {
		Texture = "", -- own glow-dot image once uploaded; empty = Roblox's built-in sparkle
		Box = Vector3.new(56, 2.4, 56), -- volume around the player the motes appear in: low over the blades, never up at the roofs
		Rate = { [0] = 0, 2, 4, 7 }, -- motes per second by quality level, at night over full grass
		DayShare = 0.3, -- share of that rate in daylight (pollen instead of fireflies)
		MinBlades = 300, -- fewer live blades than this: not a meadow, no motes
		Lifetime = NumberRange.new(4, 7),
		Size = 0.16,
		Rise = 0, -- studs/s2 upwards: they stay down in the meadow
		Search = 16, -- studs around the player in which grass must stand; the motes hang over that grass
		Follow = 6, -- studs the player moves before the emitter is re-centred
	},
	FarPushRange = 6, -- vertical studs between feet and ground that still count
	WindFull = 16, -- workspace.GlobalWind speed (studs/s) that counts as a full wind
	WindMax = 2.0, -- strongest wind multiplier (storms bend the grass far over)
	WindMin = 0.06, -- weakest (a lull: the grass stands almost still)
	FarFrames = 8, -- far chunks follow the wind once every this many frames
	FlowerChance = 0.045, -- share of blades that carry a flower head
	FlowerSize = 0.3, -- of the plain cubes, used only without the flower meshes
	FlowerTilt = 15, -- degrees a drawn head nods off the vertical, so it shows its face
	FlowerRise = { -0.75, -0.25, -0.5, -0.05 }, -- studs a drawn head stands above its blade's tip, per size: some half hidden, no bare stems
	FlowerScales = { 0.4, 0.48, 0.58, 0.72 }, -- sizes the drawn heads come in, as shares of the mesh
	-- wild flowers stand in loose patches of one or two kinds, with plain grass between
	FlowerPatch = { Size = 17, From = 0.17, To = 0.33, Gain = 6.5, Most = 0.5, KindSize = 28, Second = 0.28 },
	FlowerQuiet = 4, -- studs beyond a clearing (an Alchemy flower) that stay free of them
	FlowerColors = {
		Color3.fromRGB(246, 232, 120), -- buttercup
		Color3.fromRGB(250, 250, 244), -- daisy
		Color3.fromRGB(196, 140, 230), -- violet
		Color3.fromRGB(236, 120, 150), -- campion
		Color3.fromRGB(130, 170, 240), -- cornflower
	},
}

-- Grass quality presets. Radius = how far grass grows; Blades = per chunk on
-- full grass ground; Anim = full-rate animation range; Anim2 = half-rate range.
-- Sprigs = sprig meshes per chunk when the meshes are installed (nine blades each).
-- Measured in Studio Dec 15 (town, desktop, warm session, Studio in focus, 60 fps cap): these counts hold
-- 60 fps at every level with a 0.2 / 0.4 / 0.9 / 1.3 ms step (High: about 11,000 sprigs). Before the step was
-- made cheaper the same counts ran at 59 / 48 / 34 fps at Low / Medium / High. Measure again after any change here.
-- Carpet = with the carpet meshes installed: sprigs reach Near instead of Radius, the carpet reaches Far
-- (High, open meadow, Studio Dec 22: 6,068 sprigs + 2,585 patches instead of 14,369 sprigs; 60 fps standing, 59 to 60 at 70 studs/s
-- in the runs where the PC was quiet; Lowest dipped in the same runs High did).
local QUALITY = {
	Lowest = { Radius = 56, Blades = 45, Sprigs = 45, Anim = 14, Anim2 = 22, Curve = false, Carpet = { Near = 40, Far = 88 } },
	Low = { Radius = 80, Blades = 75, Sprigs = 80, Anim = 18, Anim2 = 30, Curve = false, Carpet = { Near = 54, Far = 120 } },
	Medium = { Radius = 112, Blades = 115, Sprigs = 120, Anim = 24, Anim2 = 42, Curve = true, Carpet = { Near = 70, Far = 160 } },
	High = { Radius = 144, Blades = 160, Sprigs = 160, Anim = 30, Anim2 = 54, Curve = true, Carpet = { Near = 88, Far = 200 } },
}

-- The meadow's ranges in studs: moving clumps to Near (Tries = attempts per chunk), then the still rings of GrassRings.
Cover.MEADOW = {
	Lowest = { Near = 22, Tries = 84, Sward = 44, Plants = 60, Broad = 96, Horizon = 320 },
	Low = { Near = 30, Tries = 127, Sward = 60, Plants = 80, Broad = 130, Horizon = 380 },
	Medium = { Near = 40, Tries = 168, Sward = 84, Plants = 110, Broad = 190, Horizon = 520 },
	High = { Near = 48, Tries = 210, Sward = 104, Plants = 130, Broad = 250, Horizon = 760 },
}
-- A thinner High to compare with in Studio (Grass.lean): the far grass goes first, everything that reacts stays.
Cover.LEAN = { Near = 48, Tries = 210, Sward = 82, Plants = 100, Broad = 170, Horizon = 640 }

for name, q in QUALITY do q.Meadow = Cover.MEADOW[name] end

local GREEN_MATERIALS = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
}
local BARE_MATERIALS = {}
for _, name in CFG.Ground.BareMaterials do
	local ok, material = pcall(function() return (Enum.Material :: any)[name] end)
	if ok and material then BARE_MATERIALS[material] = true end
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local Q = QUALITY.Medium
local folder -- workspace.ClientGrass
local pool = {} -- spare blade parts
local flowerPool = {} -- spare flower heads
local chunks = {} -- [key] = chunk (live)
local cache = {} -- [key] = blade data (placed once, kept up to CFG.CacheChunks)
local cacheCount = 0
local growJob = nil -- { k, co, need }: the nearest chunk whose blades are being placed over several frames
local pushers = {} -- HumanoidRootParts that bend grass
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
-- leaves, crowns and other walk-through decoration do not hide the ground under them (map parts became
-- queryable on Dec 17 so the sun can be hidden by them); roofs and floors still do
rayParams.RespectCanCollide = true
local started = false
local frame = 0
local stepTimes, stepCount = 0, 0
local planTimes, moveTimes, movedCount = 0, 0, 0 -- split of stepTimes, for GrassSystem.stats and the folder's attributes
local showTimes, showCount, hideTimes, growTimes = 0, 0, 0, 0
local lastStats = { blades = 0, chunks = 0, ms = 0 }
local impulses = {} -- live impulse rings: { x, y, z, r, t0, dur, f }
local level = 2 -- quality level 0..3 (motes read it)
local LEVEL_NAMES = { [0] = "Lowest", "Low", "Medium", "High" }
local LEVEL_OF = { Lowest = 0, Low = 1, Medium = 2, High = 3 }
local moteAnchor, moteEmitter
local moteAt = Vector3.zero

local function key(cx, cz)
	-- a number, not a string: the plan builds hundreds of these a frame
	return cx * 131072 + cz
end

---------------------------------------------------------------------------
-- Blade parts
---------------------------------------------------------------------------
local template = Instance.new("WedgePart")
template.Name = "Blade"
template.Anchored = true
template.CanCollide = false
template.CanQuery = false
template.CanTouch = false
template.CastShadow = false
template.Massless = true
template.Material = Enum.Material.SmoothPlastic
template.TopSurface = Enum.SurfaceType.Smooth
template.BottomSurface = Enum.SurfaceType.Smooth
template.Locked = true

-- Spare parts stay in the folder and are parked out of sight in one BulkMoveTo.
-- Taking thousands of parts out of the world and back in (Parent changes) as you
-- moved cost up to 40 ms a frame while riding; moving them costs a fraction.
-- Each part is parked straight below where it stood, so the parked parts stay
-- spread out (thousands stacked on one spot made every move in or out slow).
-- Every function that parks parts flushes before it returns.
local PARK_DEPTH = -20000
local parkParts, parkCFrames = {}, {}
local function park(p)
	local n = #parkParts + 1
	local at = p.Position
	parkParts[n] = p
	parkCFrames[n] = CFrame.new(at.X, PARK_DEPTH, at.Z)
end
local function flushPark()
	if #parkParts == 0 then return end
	workspace:BulkMoveTo(parkParts, parkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(parkParts)
	table.clear(parkCFrames)
end

-- a part handed out must not still wait in the park list (it would be parked
-- again after it was placed): every take flushes first
local function takePart()
	if #parkParts > 0 then flushPark() end
	local p = table.remove(pool)
	if not p then
		p = template:Clone()
	end
	return p
end

local function givePart(p)
	park(p)
	table.insert(pool, p)
end

-- sprig meshes: templates come from ReplicatedStorage.GrassSprigs (MeshIds
-- cannot be set by script, so the meshes are imported once in Studio)
local sprigTemplates = {}
local sprigPools = {}
local sprigKinds = { Grass = {}, Tall = {}, Clover = {}, Reed = {}, Tuft = {}, Fern = {}, Cushion = {} } -- kind -> template indices
local KIND_PREFIXES = { "Tall", "Clover", "Reed", "Tuft", "Fern", "Cushion" }

-- The meadow's meshes. True when all of them are there: then they are the grass.
function Cover.loadMeadow()
	local source = ReplicatedStorage:FindFirstChild("GrassMeadowParts")
	if not (Cover.Look and source) then return false end
	local ok, used = Cover.Rings.load(source)
	if not ok then return false end
	Cover.Use = if used then Cover.Ground else nil
	Cover.Rings.Use = Cover.Use
	local floor = if Cover.Use and Cover.Floor and Cover.Look.hasFloor(source) then Cover.Floor else nil
	if Cover.Ground then Cover.Ground.Floor = floor end
	Cover.Look.Floor = floor
	if floor then floor.start(Cover.groundAt, Cover.Ground.isWay) end
	Cover.meshOf, Cover.variantOf = {}, {}
	for name, mesh in Cover.Look.mesh do
		local part = source:FindFirstChild(name)
		if not part then continue end
		local t = part:Clone()
		t.Name = "Sprig"
		t.Anchored, t.Massless, t.Locked = true, true, true
		t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = false, false, false, false
		t.Material = Enum.Material.Plaster -- matt: SmoothPlastic mirrors the low sun
		table.insert(sprigTemplates, t)
		sprigPools[#sprigTemplates] = {}
		Cover.meshOf[#sprigTemplates], Cover.variantOf[name] = mesh, #sprigTemplates
	end
	local heads = ReplicatedStorage:FindFirstChild(CFG.Sprigs.Folder)
	if heads then Cover.loadHeads(heads) end
	Carpet = Cover.Rings
	Cover.on, Cover.meadow = true, true
	Cover.keepClearings()
	return true
end

local function loadSprigs()
	for _, list in pairs(sprigPools) do
		for _, p in ipairs(list) do p:Destroy() end
	end
	table.clear(sprigPools)
	table.clear(sprigTemplates)
	for _, list in pairs(sprigKinds) do table.clear(list) end
	Cover.on, Cover.meadow = false, false
	Carpet = Cover.carpet
	if Cover.loadMeadow() then return end
	local source = ReplicatedStorage:FindFirstChild(CFG.Sprigs.Folder)
	if not source then return end
	for _, child in ipairs(source:GetChildren()) do
		if child:IsA("MeshPart") and string.sub(child.Name, 1, 6) ~= "Carpet" and string.sub(child.Name, 1, 6) ~= "Flower" then
			local t = child:Clone()
			t.Name = "Sprig"
			t.Anchored = true
			t.CanCollide = false
			t.CanQuery = false
			t.CanTouch = false
			t.CastShadow = false
			t.Massless = true
			t.Material = Enum.Material.SmoothPlastic
			t.Locked = true
			table.insert(sprigTemplates, t)
			sprigPools[#sprigTemplates] = {}
			-- the kind is the start of the mesh's name; anything else counts as common grass
			local kind = "Grass"
			for _, prefix in KIND_PREFIXES do
				if string.sub(child.Name, 1, #prefix) == prefix then
					kind = prefix
					break
				end
			end
			table.insert(sprigKinds[kind], #sprigTemplates)
		end
	end
	if #sprigKinds.Grass == 0 then
		-- without a common clump there is nothing to cover the ground with
		table.clear(sprigTemplates)
	end
	Cover.loadHeads(source)
	Cover.on = Carpet ~= nil and #sprigTemplates > 0 and Carpet.load(source)
end

local function usingSprigs()
	return #sprigTemplates > 0
end

local function takeSprig(variant)
	if #parkParts > 0 then flushPark() end
	return table.remove(sprigPools[variant]) or sprigTemplates[variant]:Clone()
end

local function giveSprig(p, variant)
	park(p)
	table.insert(sprigPools[variant], p)
end

-- Spare meadow parts nobody has needed for a while are destroyed, a few a frame (GrassRings does the same with its own).
Cover.spareSince = {}
function Cover.trimSpares(now)
	local left = 4
	for variant, spares in sprigPools do
		if #spares <= CFG.SpareKeep then
			Cover.spareSince[variant] = now
			continue
		end
		local since = Cover.spareSince[variant]
		if not since then
			Cover.spareSince[variant] = now
		elseif now - since > CFG.SpareAfter then
			while left > 0 and #spares > CFG.SpareKeep do
				table.remove(spares):Destroy()
				left -= 1
			end
		end
		if left <= 0 then return end
	end
end

-- the lower half of a curved blade: a flat strip (the wedge above it is the tip)
local stemPool = {}
local stemTemplate = Instance.new("Part")
stemTemplate.Name = "Stem"
stemTemplate.Anchored = true
stemTemplate.CanCollide = false
stemTemplate.CanQuery = false
stemTemplate.CanTouch = false
stemTemplate.CastShadow = false
stemTemplate.Massless = true
stemTemplate.Material = Enum.Material.SmoothPlastic
stemTemplate.TopSurface = Enum.SurfaceType.Smooth
stemTemplate.BottomSurface = Enum.SurfaceType.Smooth
stemTemplate.Locked = true

local function takeStem()
	if #parkParts > 0 then flushPark() end
	return table.remove(stemPool) or stemTemplate:Clone()
end

local function giveStem(p)
	park(p)
	table.insert(stemPool, p)
end

local flowerTemplate = Instance.new("Part")
flowerTemplate.Name = "Flower"
flowerTemplate.Anchored = true
flowerTemplate.CanCollide = false
flowerTemplate.CanQuery = false
flowerTemplate.CanTouch = false
flowerTemplate.CastShadow = false
flowerTemplate.Massless = true
flowerTemplate.Material = Enum.Material.SmoothPlastic
flowerTemplate.Locked = true
-- without the flower meshes a head is a cube on the blade tip, turned onto a corner
local FLOWER_TIP = CFrame.Angles(math.rad(45), 0, math.rad(45))

-- Drawn heads (meshes Flower<Kind> in GrassSprigs, made by roblox/tools/grass/make_flower_heads.py): their colours
-- are in the mesh, so Part.Color only shifts the shade towards the biome's flower colour. Size, Head (the head's
-- centre above the middle of the part) and Petal come from that tool.
Cover.HEADS = {
	Daisy = { Size = Vector3.new(0.842, 1.071, 0.855), Head = 0.444, Petal = Color3.new(0.95, 0.94, 0.89) },
	Cup = { Size = Vector3.new(0.710, 1.235, 0.746), Head = 0.433, Petal = Color3.new(0.91, 0.79, 0.42) },
	Pink = { Size = Vector3.new(0.791, 1.232, 0.831), Head = 0.476, Petal = Color3.new(0.87, 0.65, 0.7) },
	Corn = { Size = Vector3.new(0.747, 1.330, 0.766), Head = 0.455, Petal = Color3.new(0.6, 0.68, 0.85) },
	Spike = { Size = Vector3.new(0.433, 1.148, 0.427), Head = 0.434, Petal = Color3.new(0.79, 0.66, 0.86) },
}
Cover.heads = {} -- [kind] = { template, pool, petal, sizes, seats }
Cover.headOf = setmetatable({}, { __mode = "k" }) -- [part] = its entry in Cover.heads
function Cover.loadHeads(source)
	for _, head in Cover.heads do
		for _, p in head.pool do p:Destroy() end
	end
	table.clear(Cover.heads)
	for kind, look in Cover.HEADS do
		local mesh = source:FindFirstChild("Flower" .. kind)
		if not (mesh and mesh:IsA("MeshPart")) then
			table.clear(Cover.heads) -- all of them or none
			return
		end
		local t = mesh:Clone()
		t.Name = "Flower"
		t.Anchored, t.Massless, t.Locked = true, true, true
		t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = false, false, false, false
		t.Material = Enum.Material.SmoothPlastic
		Cover.heads[kind] = {
			template = t, pool = {}, petal = look.Petal,
			seats = {}, sizes = {},
		}
		for i, k in CFG.FlowerScales do
			if kind == "Corn" or kind == "Cup" then k *= 0.67 end -- the two widest heads
			Cover.heads[kind].sizes[i] = look.Size * k
			Cover.heads[kind].seats[i] = CFrame.new(0, CFG.FlowerRise[i], 0) * CFrame.Angles(math.rad(CFG.FlowerTilt), 0, 0) * CFrame.new(0, -look.Head * k, 0)
		end
	end
end
-- One colour is always the same flower.
function Cover.headFor(c)
	local h, s = c:ToHSV()
	h *= 360
	return s < 0.07 and "Daisy" or h < 75 and "Cup" or h < 250 and "Corn" or h < 320 and "Spike" or "Pink"
end

-- How many wild flowers a spot carries (a factor on its biome's share): many inside a patch, none between.
function Cover.patch(x, z)
	local P = CFG.FlowerPatch
	local t = math.clamp((math.noise(x / P.Size, z / P.Size, 31.7) - P.From) / (P.To - P.From), 0, 1)
	return P.Gain * t * t * (3 - 2 * t)
end
-- Which of n flowers grows at a spot: every field of KindSize studs has a main kind and a second one, and
-- roll (0 to 1) picks between them. The fields' edges wander, so no straight line shows.
function Cover.flowerKind(x, z, n, roll)
	local P = CFG.FlowerPatch
	local i = math.floor(x / P.KindSize + math.noise(x / 19, z / 19, 12.3))
	local j = math.floor(z / P.KindSize + math.noise(x / 19, z / 19, 45.6))
	local h = math.sin(i * 127.1 + j * 311.7) * 43758.5453 % 1
	if roll < P.Second then h = h * 97 % 1 end
	return 1 + math.floor(h * n) % n
end

-- A flower head in colour c; phase picks its size. Returns the part, its size and how it sits on the blade's tip.
local function takeFlower(c, phase)
	if #parkParts > 0 then flushPark() end
	local head = Cover.heads[Cover.headFor(c)]
	if not head then
		local p = table.remove(flowerPool) or flowerTemplate:Clone()
		return p, Vector3.one * CFG.FlowerSize, FLOWER_TIP, c
	end
	local p = table.remove(head.pool)
	if not p then
		p = head.template:Clone()
		Cover.headOf[p] = head
	end
	local function shift(a, b) return 1 + (math.clamp(a / b, 0.7, 1) - 1) * 0.6 end
	local step = 1 + math.floor(phase * 613) % #head.sizes
	return p, head.sizes[step], head.seats[step], Color3.new(shift(c.R, head.petal.R), shift(c.G, head.petal.G), shift(c.B, head.petal.B))
end

local function giveFlower(p)
	park(p)
	local head = Cover.headOf[p]
	table.insert(head and head.pool or flowerPool, p)
end

---------------------------------------------------------------------------
-- Where grass grows
---------------------------------------------------------------------------
-- The map's ground folders (streamed in late, so looked for again now and then).
local groundFolders = {}
local groundLookAt = 0
local function mapGround()
	local now = os.clock()
	if now >= groundLookAt then
		groundLookAt = now + 5
		table.clear(groundFolders)
		local map = workspace:FindFirstChild("ElysiumMap")
		if map then
			for _, name in CFG.Ground.Folders do
				local f = map:FindFirstChild(name)
				if f then table.insert(groundFolders, f) end
			end
			Cover.findWoods()
		end
	end
	return groundFolders
end

-- Trees of the woods are one mesh each, and a ray stops at the block round the whole crown: their folders are
-- left out of every ground ray. Looked for again with the ground folders, as the map streams in.
Cover.woods = {}
function Cover.findWoods()
	local map = workspace:FindFirstChild("ElysiumMap")
	if not map then return end
	local names, list = CFG.Ground.TreeFolders, {}
	for _, f in map:GetChildren() do
		if names[f.Name] then
			table.insert(list, f)
		elseif f:IsA("Folder") or f:IsA("Model") then
			for name in names do
				local w = f:FindFirstChild(name)
				if w and not w:IsA("BasePart") then table.insert(list, w) end
			end
		end
	end
	local same = #list == #Cover.woods
	for i, f in list do same = same and Cover.woods[i] == f end
	if same then return end
	Cover.woods = list
	if Cover.refreshFilter then Cover.refreshFilter() end
end

-- What a ground piece without a Ground attribute is, by its colour: "Grass", "Earth", "Sand", or nil = stays bare.
-- painted: the mist look has painted it (greener and matt), so only a true green counts as grass.
Cover.byColour = setmetatable({}, { __mode = "k" }) -- [part] = inside a ByColour folder, read once
function Cover.kindOf(inst, c, y, painted)
	local G = CFG.Ground
	local h, s, v = c:ToHSV()
	h *= 360
	if s <= G.Dull or h > G.Hue[2] or v < G.MinValue then return nil end
	if h >= (if painted then 60 else G.Hue[1]) and (v >= G.Dark or h >= 60) then return "Grass" end
	local mine = Cover.byColour[inst]
	if mine == nil then
		mine = false
		local node = inst.Parent
		for _ = 1, 4 do
			if not node or node == workspace then break end
			if G.ByColour[node.Name] then mine = true break end
			node = node.Parent
		end
		Cover.byColour[inst] = mine
	end
	if not mine or h < 20 or v < G.Dark - (if painted then 0.05 else 0) or y < G.Water then return nil end
	return if v >= G.Tan then "Sand" else "Earth"
end

-- True when a part counts as ground: inside a ground folder, or opted in. Read once per part.
local isGroundOf = setmetatable({}, { __mode = "k" })
local function isGround(inst)
	local v = isGroundOf[inst]
	if v ~= nil then return v end
	local folders = mapGround()
	if #folders == 0 then
		v = true -- a place without the map's folders: colour and material decide alone
	else
		v = false
		for _, f in folders do
			if inst:IsDescendantOf(f) then
				v = true
				break
			end
		end
		local node = inst
		while not v and node and node ~= workspace do
			if CFG.Ground.Greens[node.Name] and node:IsA("BasePart") and node.Material == Enum.Material.Grass then v = true end
			if node:GetAttribute(CFG.Ground.Tag) or CollectionService:HasTag(node, CFG.Ground.Tag) then v = true end
			node = node.Parent
		end
	end
	isGroundOf[inst] = v
	return v
end

local noGrassOf = setmetatable({}, { __mode = "k" }) -- [part] = bool, read once: every blade of a chunk asked again
local function noGrassWalk(inst)
	local node = inst
	while node and node ~= workspace do
		if node:GetAttribute("NoGrass") or CollectionService:HasTag(node, "NoGrass") then return true end
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return true end
		node = node.Parent
	end
	return false
end
local function noGrass(inst)
	local v = noGrassOf[inst]
	if v == nil then
		v = noGrassWalk(inst)
		noGrassOf[inst] = v
	end
	return v
end

local terrainGrass = {} -- [material] = colour, read once
local groundKindOf = setmetatable({}, { __mode = "k" }) -- [part] = Ground attribute or false, read once
local function groundKind(inst)
	local v = groundKindOf[inst]
	if v == nil then
		local a = inst:GetAttribute("Ground")
		v = if typeof(a) == "string" then a else false
		groundKindOf[inst] = v
	end
	return v or nil
end
-- Cover: ground under a roof that you can walk through (CanCollide off, so the ground ray passes it,
-- e.g. the overhead structure at Arrendell) grows no grass. One upward ray per 8-stud cell, cached.
-- Trees (WindTree, the map's tree folders) are not cover: forest floors grow grass.
local coverParams = RaycastParams.new()
coverParams.FilterType = Enum.RaycastFilterType.Exclude
coverParams.IgnoreWater = true
coverParams.RespectCanCollide = false
local coverCache, coverCount = {}, 0
local TREE_FOLDERS = { "ForestPilot", "Forest", "Nature", "Trees", "Woods" }
local treeOf = setmetatable({}, { __mode = "k" })
local function isTree(inst)
	local v = treeOf[inst]
	if v ~= nil then return v end
	v = false
	local node = inst
	for _ = 1, 6 do
		if not node or node == workspace then break end
		if CollectionService:HasTag(node, "WindTree") then v = true break end
		node = node.Parent
	end
	if not v then
		local map = workspace:FindFirstChild("ElysiumMap")
		if map then
			for _, n in TREE_FOLDERS do
				local f = map:FindFirstChild(n)
				if f and inst:IsDescendantOf(f) then v = true break end
			end
		end
	end
	treeOf[inst] = v
	return v
end
local function covered(pos)
	local cx, cz = pos.X // 8, pos.Z // 8
	local key = cx * 100003 + cz
	local v = coverCache[key]
	if v ~= nil then return v end
	coverParams.FilterDescendantsInstances = rayParams.FilterDescendantsInstances
	v = false
	local from = pos + Vector3.new(0, 0.5, 0)
	for _ = 1, 3 do
		local hit = workspace:Raycast(from, Vector3.new(0, 80, 0), coverParams)
		if not hit then break end
		local inst = hit.Instance
		if inst:IsA("BasePart") and inst.Transparency < 0.5 and not isTree(inst)
			and inst.Size.X >= 6 and inst.Size.Z >= 6 then
			v = true
			break
		end
		from = hit.Position + Vector3.new(0, 0.05, 0)
	end
	coverCount += 1
	if coverCount > 20000 then coverCache, coverCount = {}, 0 end
	coverCache[key] = v
	return v
end

-- Returns position, solid, colour, and the facet's Ground kind (nil when it has none). A bare spot
-- also returns, fifth, why it is bare and the part hit (read by Grass.probe; growing ignores them).
-- depth: how far down to look (600). Given for far ground only, where roofs are not looked for.
local function groundAt(x, z, topY, depth)
	local hit = workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -(depth or 600), 0), rayParams)
	if not hit then return nil, false, nil, nil, "nohit" end
	local inst = hit.Instance
	if hit.Normal.Y < CFG.MaxSlope then return nil, true, nil, nil, "steep", inst end
	local color
	if inst:IsA("Terrain") then
		if not GREEN_MATERIALS[hit.Material] then return nil, true, nil, nil, "terrainmat", inst end
		-- each green terrain material has its own colour (meadow Grass, dry upland LeafyGrass)
		color = terrainGrass[hit.Material]
		if not color then
			color = workspace.Terrain:GetMaterialColor(hit.Material)
			terrainGrass[hit.Material] = color
		end
	elseif inst:IsA("BasePart") then
		if inst.Transparency > 0.5 then return nil, true, nil, nil, "clear", inst end
		local kind = Biomes and groundKind(inst)
		-- the mist look paints the map's ground with matt Plaster (SmoothPlastic mirrors the low sun): that is still
		-- ground, with or without the map's own label
		local painted = hit.Material == Enum.Material.Plaster
		if BARE_MATERIALS[hit.Material] and not (painted and (kind or isGround(inst))) then
			return nil, true, nil, nil, "material", inst
		end
		if kind == "Bank" and Cover.Use and Cover.Use.meadow(inst, hit.Position) then kind = "Grass" end -- up from the water
		if kind then
			if not CFG.Ground.Kinds[kind] then return nil, true, nil, nil, "kind", inst end
		elseif not GREEN_MATERIALS[hit.Material] then
			kind = Cover.kindOf(inst, inst.Color, hit.Position.Y, painted)
			if not kind then return nil, true, nil, nil, "colour", inst end
			if kind == "Grass" then kind = nil end
		end
		if noGrass(inst) then return nil, true, nil, nil, "nograss", inst end
		if not isGround(inst) then return nil, true, nil, nil, "notground", inst end
		if not depth and covered(hit.Position) then return nil, true, nil, nil, "covered", inst end
		return hit.Position, true, inst.Color, kind
	else
		return nil, true, nil, nil, "other", inst
	end
	return hit.Position, true, color
end

Cover.groundAt = groundAt

-- Places a chunk's blades once. Returns nil to try again later when nothing
-- under it has loaded yet (streaming).
-- Colours that pass through the world tone, worked out once (not per blade).
local TONED_FLOWERS, TONED_STRAW = {}, nil
local TONE_FRESH, TONE_DRY, TONE_COOL
local function tonedColours()
	if TONED_STRAW then return end
	for i, c in ipairs(CFG.FlowerColors) do TONED_FLOWERS[i] = Theme.worldTone(c) end
	TONED_STRAW = Theme.worldTone(Color3.fromRGB(196, 182, 112))
	TONE_FRESH, TONE_DRY, TONE_COOL = Theme.worldTone(CFG.Tones.Fresh), Theme.worldTone(CFG.Tones.Dry), Theme.worldTone(CFG.Tones.Cool)
end

-- The grass tone of a spot: weights of the dry, fresh and cool patches there (each 0..1).
local function toneAt(x, z)
	local s = CFG.Tones.Scale
	local a = math.noise(x * s, z * s, 3.7) * 1.6
	local b = math.noise(x * s * 1.7, z * s * 1.7, 11.3) * 1.6
	return math.clamp(a, 0, 1), math.clamp(-a, 0, 1), math.clamp(b - 0.2, 0, 1)
end

-- A chunk is grown only as far as its detail band needs: a chunk at the
-- edge of the range shows a tenth of its blades, so only that tenth is
-- raycast; the rest is placed when it comes closer. Blades are drawn from the
-- chunk's own random sequence in a fixed order, so a chunk always grows the
-- same blades. Growth runs in a coroutine that yields once the frame's plan
-- budget (growStopAt) is spent, so the raycasts spread over frames.
local growStopAt = math.huge
local GROW_CHECK = 6 -- attempts between budget checks

local function newChunkData(cx, cz)
	local size = CFG.ChunkSize
	local sprigs = usingSprigs()
	return {
		n = 0, x = cx * size + size / 2, z = cz * size + size / 2, sprigs = sprigs,
		cx = cx, cz = cz,
		rng = Random.new(cx * 73856093 + cz * 19349663),
		tried = 0, -- attempts made so far
		full = Cover.meadow and Q.Meadow.Tries or sprigs and Q.Sprigs or Q.Blades, -- attempts in a fully grown chunk
		cum = {}, -- [attempt] = blades placed up to and including it
		anyGround = false,
	}
end

-- Biome kinds drawn while their own meshes are not installed yet.
local BIOME_FALLBACK = Biomes and Biomes.CFG.Fallback or {}
-- Biome colours passed through the world tone once each (blend results are rounded so the cache stays small).
local tintCache = {}
local function tonedTint(c)
	local k = math.floor(c.R * 63 + 0.5) * 4096 + math.floor(c.G * 63 + 0.5) * 64 + math.floor(c.B * 63 + 0.5)
	local v = tintCache[k]
	if not v then
		v = Theme.worldTone(c)
		tintCache[k] = v
	end
	return v
end

-- Places the blades of attempts data.tried + 1 .. upTo.
local function growMore(data, upTo, topY)
	tonedColours()
	local size = CFG.ChunkSize
	local rng = data.rng
	local x0, z0 = data.cx * size, data.cz * size
	local sprigs = data.sprigs
	local heights, widths = sprigs and CFG.Sprigs.Height or CFG.Height, sprigs and CFG.Sprigs.Width or CFG.Width
	for i = data.tried + 1, upTo do
		if i % GROW_CHECK == 0 and os.clock() > growStopAt and coroutine.isyieldable() then
			coroutine.yield()
		end
		local x = x0 + rng:NextNumber() * size
		local z = z0 + rng:NextNumber() * size
		-- random numbers are drawn whether or not the blade lands, so a chunk
		-- grows the same blades every time
		local h = heights[1] + (heights[2] - heights[1]) * rng:NextNumber() ^ 1.4
		local w = widths[1] + (widths[2] - widths[1]) * rng:NextNumber()
		local yaw = rng:NextNumber() * math.pi * 2
		local phase = rng:NextNumber() * math.pi * 2
		local shade = 0.86 + rng:NextNumber() * 0.26
		local warm = rng:NextNumber()
		local flowerRoll = rng:NextNumber()
		-- tall-grass patches: smooth noise over the world, so they keep their place
		local lush = math.clamp(math.noise(x * CFG.LushScale, z * CFG.LushScale, 9.1) * 1.4 + 0.5, 0, 1)
		h *= 1 + CFG.LushHeight * lush
		w *= 1 + CFG.LushWidth * lush
		local kindRoll, sizeRoll, widthRoll = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local dry, fresh, cool = toneAt(x, z)
		local pos, solid, ground, gkind = groundAt(x, z, topY)
		data.anyGround = data.anyGround or solid
		data.missing = data.missing or not solid
		-- the biome mix here (nil = original meadow everywhere). Extra rolls are taken from the blade's own
		-- numbers, so the meadow keeps exactly the blades it always had.
		local mixed, set = nil, nil
		if pos and Biomes then
			mixed = Biomes.sample(x, pos.Y, z, gkind)
			if (yaw * 7.3891) % 1 >= mixed.density then
				pos = nil -- this biome grows thinner here
			else
				set = Biomes.pick(mixed, (phase * 5.1371) % 1)
			end
		end
		local kind = "Grass"
		if pos and sprigs then
			local S = CFG.Sprigs
			local other = nil
			-- clumps: the patch noise shifts the roll, so neighbours tend to draw the same kind
			local asked = set and Biomes.kindOf(set, math.clamp(kindRoll + mixed.clump, 0, 0.999))
			if asked then
				if asked ~= "Grass" then
					if #sprigKinds[asked] == 0 then asked = BIOME_FALLBACK[asked] or "Grass" end
					if asked ~= "Grass" and #sprigKinds[asked] > 0 then
						kind, other = asked, S[asked]
					end
				end
			else
				local T, C = S.Tall, S.Clover
				if (lush > T.Above and kindRoll < T.Share or kindRoll < dry * CFG.Tones.DryTall) and #sprigKinds.Tall > 0 then
					kind, other = "Tall", T
				elseif lush < C.Below and kindRoll < C.Share and #sprigKinds.Clover > 0 then
					kind, other = "Clover", C
				end
			end
			if other then
				h = other.Height[1] + (other.Height[2] - other.Height[1]) * sizeRoll
				w = other.Width[1] + (other.Width[2] - other.Width[1]) * widthRoll
			end
		end
		if mixed then
			h *= mixed.height
			w *= 0.85 + 0.15 * mixed.height
		end
		if pos then
			local n = data.n + 1
			data.n = n
			-- ground that is not grassy itself (bare earth, ash, sand) takes the biome's grass colour
			-- and every facet is pulled towards the smooth biome colour field, so facet edges and biome
			-- borders do not show as patches
			local base = ground
			if mixed and (gkind or mixed.basePull > 0) then
				base = ground:Lerp(tonedTint(mixed.base), mixed.basePull)
			end
			-- blades a little lighter and yellower than the ground, varied
			local c = base:Lerp(Color3.fromRGB(190, 200, 110), 0.04 + warm * 0.14)
			local toneK = CFG.Tones.Strength
			if dry > 0 then c = c:Lerp(TONE_DRY, dry * toneK) end
			if fresh > 0 then c = c:Lerp(TONE_FRESH, fresh * toneK) end
			if cool > 0 then c = c:Lerp(TONE_COOL, cool * toneK * 0.8) end
			if mixed and mixed.tint then
				c = c:Lerp(tonedTint(mixed.tint), math.min(0.85, mixed.tintK))
			end
			c = Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade))
			local straw = set and set.Straw
			if kind == "Tall" then
				c = c:Lerp(TONED_STRAW, straw or CFG.Sprigs.Tall.Straw) -- ripening seed heads
			elseif kind == "Clover" or kind == "Fern" then
				c = c:Lerp(Color3.new(c.R * 0.6, c.G * 0.85, c.B * 0.6), CFG.Sprigs[kind].Deepen * 4)
			elseif kind == "Tuft" then
				c = c:Lerp(TONED_STRAW, straw or CFG.Sprigs.Tuft.Straw)
			elseif kind == "Reed" then
				c = c:Lerp(Color3.new(c.R * 0.8, c.G * 0.95, c.B * 0.75), 0.4)
			end
			-- flowers: the blade's set decides how many and which
			local flower = nil
			if set and set.Flowers ~= nil then
				local f = set.Flowers
				if flowerRoll < math.min(CFG.FlowerPatch.Most, f[1] * mixed.drift * Cover.patch(pos.X, pos.Z)) then
					local list = f[2]
					flower = tonedTint(list[Cover.flowerKind(pos.X, pos.Z, #list, warm)])
				end
			elseif set == nil or set.Name == "Meadow" then
				if flowerRoll < CFG.FlowerChance * Cover.patch(pos.X, pos.Z) then
					flower = TONED_FLOWERS[Cover.flowerKind(pos.X, pos.Z, #TONED_FLOWERS, warm)]
				end
			end
			local list = sprigs and sprigKinds[kind]
			data[n] = {
				pos = pos - Vector3.new(0, 0.15, 0), -- root slightly into the ground
				yaw = CFrame.Angles(0, yaw, 0),
				h = h,
				w = w,
				lift = CFrame.new(0, h / 2, 0),
				color = c,
				ground = ground, -- far blades fade into this so the edge melts away
				phase = phase,
				flower = flower,
				variant = list and list[1 + math.floor(phase * 997) % #list] or nil,
				flat = 0,
				push = 0,
				pushV = 0,
				pushX = 0,
				pushZ = 0,
			}
		end
		data.tried = i
		data.cum[i] = data.n
	end
end

-- The same for the meadow: clumps from GrassMeadow's look, and with attempt 1 the chunk's weeds and tall stands
-- (every detail band shows those; past the clumps GrassRings carries them on, from the same list).
function Cover.growMeadow(data, upTo, topY)
	local Look = Cover.Look
	local MESH = Look.mesh
	local size, rng = CFG.ChunkSize, data.rng
	local x0, z0 = data.cx * size, data.cz * size
	local windYaw = Look.windYaw()
	tonedColours()
	local function add(pos, turn, w, h, color, near, far, phase, flower)
		local n = data.n + 1
		data.n = n
		data[n] = {
			pos = pos - Vector3.new(0, 0.1, 0), yaw = CFrame.Angles(0, turn, 0), w = w, h = h,
			lift = CFrame.new(0, h / 2, 0), color = color, phase = phase, flower = flower,
			variant = Cover.variantOf[near], near = Cover.variantOf[near], far = Cover.variantOf[far],
			flat = 0, push = 0, pushV = 0, pushX = 0, pushZ = 0,
		}
	end
	for i = data.tried + 1, upTo do
		if i % GROW_CHECK == 0 and os.clock() > growStopAt and coroutine.isyieldable() then
			coroutine.yield()
		end
		if i == 1 then
			if not data.plants then data.plants, data.plantAt = Look.plants(data.cx, data.cz), 0 end
			while data.plantAt < #data.plants do
				data.plantAt += 1
				local p = data.plants[data.plantAt]
				local pos, solid, _, gkind = groundAt(p.x, p.z, topY)
				data.anyGround = data.anyGround or solid
				data.missing = data.missing or not solid
				if pos then
					local s = Look.spot(p.x, pos.Y, p.z, gkind)
					if Look.plantGrows(p, s) then
						local mesh = MESH[p.kind]
						add(pos, p.turn or (windYaw + (p.roll - 0.5) * 1.1), mesh.W * p.size, mesh.H * p.size * math.clamp(s.height, 0.7, 1.15),
							Look.plantColor(p, s), p.kind, if p.stand then p.kind else p.kind .. "Far", p.roll * math.pi * 2, nil)
					end
				end
				if data.plantAt % GROW_CHECK == 0 and os.clock() > growStopAt and coroutine.isyieldable() then
					coroutine.yield()
				end
			end
			data.plants = nil
			local used = Cover.Use and Cover.Use.tile(data.cx, data.cz, function()
				if os.clock() > growStopAt and coroutine.isyieldable() then coroutine.yield() end
			end, topY)
			if used then
				data.anyGround = true
				for _, p in used do
					local low = Look.FLAT[p.kind]
					add(Vector3.new(p.x, if low then p.y + 0.1 else p.y, p.z), p.turn, p.w, p.h, Look.useColor(p), p.kind,
						if MESH[p.kind .. "Far"] then p.kind .. "Far" else p.kind, p.tone * 40 % 6.283, nil)
					data[data.n].still = low
					if p.sx then data[data.n].yaw = Look.leaning(CFrame.new(), p) * data[data.n].yaw end
				end
			end
		end
		local x, z = x0 + rng:NextNumber() * size, z0 + rng:NextNumber() * size
		local pick, turn, tall, wide = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local shade, flowerRoll, warm = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local pos, solid, soil, gkind = groundAt(x, z, topY)
		data.anyGround = data.anyGround or solid
		data.missing = data.missing or not solid
		if pos then
			local s = Look.spot(x, pos.Y, z, gkind)
			local lawn = s.lawn
			-- between thin drifts there is only the low, even cover; a lawn has somewhat fewer tufts, short ones
			local grown, share = Look.grows(x, z, s.density)
			if grown and share == 1 and not (lawn and pick > 0.88) then
				local c = if lawn then Look.lawnColor(s.color, soil) else Look.lit(s.color)
				local k = 0.9 + 0.2 * shade
				c = Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
				local h = (if lawn then 1.7 else 1.75) * s.height * (0.8 + 0.4 * tall)
				local flower = nil
				if flowerRoll < CFG.FlowerPatch.Most then
					local mixed = Biomes.sample(x, pos.Y, z, gkind)
					local f = Biomes.pick(mixed, warm).Flowers
					if f and flowerRoll < f[1] * mixed.drift * Cover.patch(x, z) then
						flower = tonedTint(f[2][Cover.flowerKind(x, z, #f[2], warm)])
					elseif not f and flowerRoll < CFG.FlowerChance * 1.7 * Cover.patch(x, z) then
						-- the plain meadow's own five; forgotten from Dec 24 to Jan 2
						flower = TONED_FLOWERS[Cover.flowerKind(x, z, #TONED_FLOWERS, warm)]
					end
				end
				add(pos, windYaw + (turn - 0.5) * 1.1, (2.3 + 0.7 * wide) * s.slim * Cover.clumpWide, h, c,
					"Clump" .. 1 + math.floor(pick * 2.999), if pick > 0.5 then "Tuft1" else "Tuft2", turn * math.pi * 2, flower)
			end
		end
		data.tried = i
		data.cum[i] = data.n
	end
end

-- How a carpet patch looks at a spot: whether one stands there, its height factor and its colour. The same
-- steps as an average blade in growMore, without the blade-to-blade variation, so sprigs and carpet match.
function Cover.look(x, y, z, ground, gkind, roll, density)
	tonedColours()
	local lush = math.clamp(math.noise(x * CFG.LushScale, z * CFG.LushScale, 9.1) * 1.4 + 0.5, 0, 1)
	local tall = 1 + CFG.LushHeight * lush
	local mixed = Biomes and Biomes.sample(x, y, z, gkind)
	local c = ground
	if mixed then
		-- thin biomes: whole drifts are left out, by noise, so the small and the large patches agree
		if mixed.density * density < 1 and math.clamp(math.noise(x * 0.09, z * 0.09, 57.3) * 1.1 + 0.5, 0, 1) >= mixed.density * density then
			return false
		end
		tall *= mixed.height
		if gkind or mixed.basePull > 0 then c = c:Lerp(tonedTint(mixed.base), mixed.basePull) end
	end
	c = c:Lerp(Color3.fromRGB(190, 200, 110), 0.11)
	local dry, fresh, cool = toneAt(x, z)
	local toneK = CFG.Tones.Strength
	if dry > 0 then c = c:Lerp(TONE_DRY, dry * toneK) end
	if fresh > 0 then c = c:Lerp(TONE_FRESH, fresh * toneK) end
	if cool > 0 then c = c:Lerp(TONE_COOL, cool * toneK * 0.8) end
	if mixed and mixed.tint then c = c:Lerp(tonedTint(mixed.tint), math.min(0.85, mixed.tintK)) end
	local shade = 0.95 + 0.06 * roll
	return true, tall, Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade))
end

---------------------------------------------------------------------------
-- Motion
---------------------------------------------------------------------------
local RAD = math.pi / 180
local sin, max, exp, sqrt, noise = math.sin, math.max, math.exp, math.sqrt, math.noise
local fromAxisAngle = CFrame.fromAxisAngle
local UP = Vector3.yAxis

-- The shared wind field (ReplicatedStorage.WindField), when the weather system
-- is installed: it gives every spot its own wind, so gusts cross the grass as
-- moving fronts. Without it the grass falls back to workspace.GlobalWind.
local WindField
local function windField()
	if WindField == nil then
		local m = ReplicatedStorage:FindFirstChild("WindField")
		local ok, mod = pcall(function() return m and require(m) end)
		WindField = ok and mod or false
	end
	return WindField
end

local function strengthOf(speed)
	return math.clamp(speed / CFG.WindFull, CFG.WindMin, CFG.WindMax)
end

-- Wind strength at a chunk: at its upwind and downwind edges, so blades in
-- between can be blended and a front moves smoothly through the chunk.
local function chunkWind(data, ws, wx, wz)
	local F = windField()
	if not F then return ws, ws end
	local h = CFG.ChunkSize / 2
	return strengthOf(F.at(data.x - wx * h, data.z - wz * h)), strengthOf(F.at(data.x + wx * h, data.z + wz * h))
end

local function windVector()
	local F = windField()
	if F then
		local here = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or Vector3.zero
		local dx, dz = F.direction()
		return strengthOf(F.at(here.X, here.Z)), dx, dz
	end
	local w = workspace.GlobalWind
	if w.Magnitude < 0.05 then w = CFG.Wind end
	local flat = Vector3.new(w.X, 0, w.Z)
	local speed = flat.Magnitude
	if speed < 1e-3 then return 1, 0, 0 end
	-- strength: 1 at CFG.WindFull studs/s (WeatherFX sets GlobalWind from the weather)
	local strength = strengthOf(speed)
	return strength, flat.X / speed, flat.Z / speed
end

-- Bend one blade: lean angles along X and Z combined into a single tilt about
-- the horizontal axis at right angles to the lean.
local function bladeCFrame(b, ax, az)
	local mag = sqrt(ax * ax + az * az)
	local base = CFrame.new(b.pos)
	if mag < 1e-4 or b.still then -- still: lilies lie flat
		return base * b.yaw * b.lift
	end
	local axis = Vector3.new(az / mag, 0, -ax / mag) -- UP x lean direction
	return base * fromAxisAngle(axis, mag) * b.yaw * b.lift
end

-- Writes one blade's parts and CFrames into the lists from index n, and
-- returns the new n. A curved blade is a stem leaning part of the way and a
-- tip hinged on the stem's top leaning further; whip is extra tip lean.
local sinf, cosf = math.sin, math.cos
local function pose(b, ax, az, whip, parts, cfs, n)
	local top = b.top
	local cf
	if not top then
		cf = bladeCFrame(b, ax, az)
		if b.sprig then
			b.cf0 = cf -- where it stands, for a blade that comes up or goes
			if b.rise then
				if parts == Cover.list then return n end -- Cover.moveAll moves it this frame
				cf = CFrame.new(0, -b.down, 0) * cf
			end
		end
		n += 1
		parts[n] = b.part
		cfs[n] = cf
	else
		local mag = sqrt(ax * ax + az * az)
		local bp = b.pos
		if mag < 1e-4 then
			local low = CFrame.new(bp) * b.yaw * b.lift
			cf = low * b.lift * b.lift
			parts[n + 1], cfs[n + 1] = b.part, low
		else
			local dx, dz = ax / mag, az / mag
			local axis = Vector3.new(dz, 0, -dx)
			local a1 = mag * CFG.CurveLow
			local half = b.half
			local s1 = sinf(a1) * half
			parts[n + 1], cfs[n + 1] = b.part, CFrame.new(bp) * fromAxisAngle(axis, a1) * b.yaw * b.lift
			cf = CFrame.new(bp.X + dx * s1, bp.Y + cosf(a1) * half, bp.Z + dz * s1)
				* fromAxisAngle(axis, mag * CFG.CurveHigh + whip) * b.yaw * b.lift
		end
		parts[n + 2], cfs[n + 2] = top, cf
		n += 2
	end
	if b.fpart then
		n += 1
		parts[n] = b.fpart
		cf = cf * b.tip * b.seat
		cfs[n], b.fcf = cf, cf
	end
	return n
end

local function restLean(ws)
	return CFG.WindSway * 0.55 * ws * RAD
end

---------------------------------------------------------------------------
-- Chunks
---------------------------------------------------------------------------
-- Level of detail by distance, so the grass thins and shortens towards the
-- edge of its range instead of stopping at a hard circle.
-- Each band keeps fewer, shorter blades and tints them towards the ground
-- colour, and the outermost bands drop flowers, so the field feathers out.
local LOD = {
	{ upTo = 0.34, keep = 1, height = 1, tint = 0 },
	{ upTo = 0.5, keep = 0.7, height = 0.92, tint = 0.12 },
	{ upTo = 0.66, keep = 0.42, height = 0.8, tint = 0.3 },
	{ upTo = 0.82, keep = 0.22, height = 0.66, tint = 0.5, noFlowers = true },
	{ upTo = 9, keep = 0.1, height = 0.52, tint = 0.72, noFlowers = true },
}
-- With the carpet the sprigs only have to feather out into it: it hides the ground, so they can thin
-- sooner, and they keep more of their height and colour because it carries on in both.
Cover.LOD = {
	{ upTo = 0.42, keep = 1, height = 1, tint = 0 },
	{ upTo = 0.62, keep = 0.55, height = 0.94, tint = 0.08 },
	{ upTo = 0.8, keep = 0.28, height = 0.86, tint = 0.18 },
	{ upTo = 9, keep = 0.1, height = 0.76, tint = 0.3, noFlowers = true },
}
Cover.ALONE = LOD
-- In the meadow the rings stand at the same height and colour, so clumps only thin out and change to their far mesh.
Cover.MEADOW_LOD = {
	{ upTo = 0.54, keep = 1, height = 1, tint = 0, near = true },
	{ upTo = 0.8, keep = 0.5, height = 1, tint = 0 }, -- as many as ever; the richer ground is the inner half
	{ upTo = 9, keep = 0.32, height = 1, tint = 0 },
}
-- How far the sprigs reach now.
Cover.Sea = ReplicatedStorage:FindFirstChild("SeaField") and require(ReplicatedStorage:WaitForChild("SeaField")) :: any
function Cover.radius()
	return Cover.meadow and Q.Meadow.Near or Cover.on and Q.Carpet.Near or Q.Radius
end
-- After the meshes or the quality changed: the bands and ranges that go with them (call clearAll first).
-- The mist look's switch (attribute MistAwe on Lighting, 0..1) changes the meadow's colours with it.
function Cover.readLook()
	if not Cover.Look then return end
	local on = (tonumber(Lighting:GetAttribute("MistAwe")) or 0) > 0.5
	if Cover.Look.setLook(on) and started and Cover.meadow then
		Cover.clearAll()
		Cover.refresh()
	end
end

function Cover.refresh()
	if Cover.Touch then Cover.Touch.reset() end
	if Cover.meadow then
		LOD = Cover.MEADOW_LOD
		Carpet.setRange(Q.Meadow.Near, Q.Meadow)
		Cover.Touch.setLevel(level)
		return
	end
	LOD = Cover.on and Cover.LOD or Cover.ALONE
	if Cover.on then Carpet.setRange(Q.Carpet.Near, Q.Carpet.Far) end
end
-- The edge is not a perfect circle: each chunk's distance is stretched or
-- shrunk a little by smooth noise, so the outline wanders like a real meadow.
local EDGE_WOBBLE = 0.22
local function edgeDistance(d, cx, cz)
	return d * (1 - EDGE_WOBBLE * math.clamp(math.noise(cx * 0.21, cz * 0.21, 3.7) * 1.6, -1, 1))
end
local function lodFor(d)
	local f = d / Cover.radius()
	for i, l in ipairs(LOD) do
		if f <= l.upTo then return i end
	end
	return #LOD
end
-- Attempts a detail band needs, and how many blades they placed.
local function needFor(data, lod)
	return math.min(data.full, math.ceil(data.full * LOD[lod].keep))
end
local function shownCount(data, lod)
	local need = needFor(data, lod)
	return need > 0 and (data.cum[need] or data.n) or 0
end


local sweeps = {} -- sweeps: { x, z, dx, dz, len, half, t0, dur, f, y }
local cutList = {} -- blades growing back: { b = blade, ch = chunk }
local bloomList = {} -- extra flower heads: { b = blade, untilT = number }
local clippings = {} -- flying bits: { part, x, y, z, vx, vy, vz, t0, spin }
local clipPool = {}

-- How much of its height a blade has right now (1 unless it was cut).
local function cutFactor(b, now)
	local at = b.cutAt
	if not at then return 1 end
	local C = CFG.Cut
	local grown = (now - at - C.Delay) / C.Regrow
	if grown >= 1 then
		b.cutAt = nil
		return 1
	end
	return C.To + (1 - C.To) * math.max(0, grown)
end

-- Clearings (Grass.clear): short, sparse grass around a spot, such as an Alchemy flower, so a
-- small find is not drowned by tall blades. Kept in a 16-stud grid; each blade caches its factor
-- until the clearings change (clearVersion).
local CLEAR_CELL = 16
local clearGrid = {} -- [cellKey] = { clearing, ... }
local clearById = {}
local clearVersion, clearNext = 0, 0
local function clearCellKey(cx, cz) return cx * 65536 + cz end
local function clearFactor(b)
	if b.cv == clearVersion then return b.cf end
	local f = 1
	local x, z = b.pos.X, b.pos.Z
	local list = clearGrid[clearCellKey(math.floor(x / CLEAR_CELL), math.floor(z / CLEAR_CELL))]
	if list then
		for _, c in ipairs(list) do
			local dx, dz = x - c.x, z - c.z
			local d2 = dx * dx + dz * dz
			if d2 < c.r * c.r then
				local t = math.sqrt(d2) / c.r -- 0 at the centre, 1 at the rim
				local keep = 0.3 + 0.7 * t -- sparser towards the centre
				local g
				if (b.phase * 7.919) % 1 > keep then
					g = 0.04 -- this blade sinks out of sight
				else
					g = 0.3 + 0.7 * t ^ 1.3 -- and shorter: a soft falloff, not a mown circle
				end
				if c.flat then g = math.min(g, 0.1 + 0.9 * math.clamp((t - 0.75) / 0.25, 0, 1)) end -- pressed down, up again at its rim
				if g < f then f = g end
			end
		end
	end
	b.cv, b.cf = clearVersion, f
	return f
end

-- The clearings that were asked for before the meadow's rings took over.
function Cover.keepClearings()
	for id, c in clearById do Carpet.clear(id, c.x, c.z, c.r, c.flat) end
end

-- How high a shown blade stands now: its own height, less what was cut, cleared, burnt or lowered (GrassTouch).
function Cover.heightNow(b, now)
	return b.hShown * cutFactor(b, now) * clearFactor(b) * math.min(b.tH or 1, b.tW or 1)
end

-- Beside a clearing no wild flower stands, so the flower you can pick is the only one there.
function Cover.quiet(b)
	for _, c in clearById do
		local dx, dz, r = b.pos.X - c.x, b.pos.Z - c.z, c.r + CFG.FlowerQuiet
		if dx * dx + dz * dz < r * r then return true end
	end
	return false
end

-- Size and Color are only written when they change: resizing a MeshPart is
-- far dearer than moving it, and pooled parts often come back already right.
local sizedAs = setmetatable({}, { __mode = "k" })
local colouredAs = setmetatable({}, { __mode = "k" })
local function setSize(p, v)
	if sizedAs[p] ~= v then
		p.Size = v
		sizedAs[p] = v
	end
end
local function setColor(p, c, flower)
	if colouredAs[p] ~= c then
		if Cover.meadow and not flower then Cover.Look.paint(p, c) else p.Color = c end
		colouredAs[p] = c
	end
end

-- Sets a shown blade's height (parts, hinge offsets, flower seat).
-- A detail band shortens a blade (b.lodH) by sinking it into the ground, not
-- by resizing it, so moving between bands never resizes a part.
local function applyHeight(b, h)
	if b.top then
		local size = Vector3.new(CFG.Thickness, h / 2, b.w)
		setSize(b.part, size)
		setSize(b.top, size)
		b.half = h / 2
		b.lift = CFrame.new(0, h / 4, 0)
		b.tip = b.lift
	else
		local full = h / (b.lodH or 1)
		local mesh = Cover.meadow and Cover.meshOf[b.variant]
		if mesh then
			-- these meshes lean, so their box does not stand centred on the root
			local w, size, off = b.w, mesh.Size, mesh.Off
			setSize(b.part, Vector3.new(w * size.X, full * size.Y, w * size.Z))
			b.lift = CFrame.new(w * off.X, h - full + full * off.Y, w * off.Z)
			b.tip = CFrame.new(0, full * size.Y / 2, 0)
			b.ax = nil
			return
		elseif b.sprig then
			setSize(b.part, Vector3.new(b.w, full, b.w))
		else
			setSize(b.part, Vector3.new(CFG.Thickness, full, b.w))
		end
		-- top at h, the rest of the part below the ground
		b.lift = CFrame.new(0, h - full / 2, 0)
		b.tip = CFrame.new(0, full / 2, 0)
	end
	b.ax = nil -- its hinge moved: pose it again even if the lean is the same
end

local function bandColor(b, l)
	return b.tC or (l.tint > 0 and b.ground) and b.color:Lerp(b.ground, l.tint) or b.color
end

-- Meadow blades come up and sink away in a moment; nothing pops. Cover.still = true while blades take the place of the same ones.
Cover.moving, Cover.still = {}, false
Cover.clumpWide = math.clamp(require(ReplicatedStorage:WaitForChild("GrassMeadowMeshes")).Clump1.W / 2.9, 1, 1.35) -- the finer tufts of Jan 2 arch further over
Cover.RISE, Cover.MOST, Cover.quick = 0.3, 1150, 1 -- seconds; blades on their way at once (after a jump the rest stands at once)
function Cover.full(b) -- no room for another one; close to you there is always some
	local here, most = Cover.here, Cover.MOST
	if #Cover.moving < most * 1.5 then return false end
	return not here or #Cover.moving >= most * 2 or (b.pos - here).Magnitude > 34
end
function Cover.rise(b)
	if not Cover.meadow or Cover.still or Cover.full(b) then return end
	b.down, b.cf0 = b.hShown or b.h, nil
	local r = { b = b, h = b.down, t = os.clock(), s = Cover.RISE * Cover.quick }
	b.rise = r
	table.insert(Cover.moving, r)
end
-- Takes the blade's parts away from it: they sink and then go to their pools. False = do it at once.
function Cover.sink(b)
	if not b.sprig or not b.cf0 or not Cover.meadow or Cover.still or Cover.full(b) then return false end
	table.insert(Cover.moving, { p = b.part, v = b.variant, cf = if b.rise then CFrame.new(0, -b.down, 0) * b.cf0 else b.cf0, h = b.hShown or b.h, t = os.clock(), s = Cover.RISE * Cover.quick, f = b.fpart, fcf = b.fcf })
	b.part, b.sprig, b.fpart, b.bloom, b.ch, b.cf0, b.rise, b.down = nil, nil, nil, nil, nil, nil, nil, nil
	return true
end
-- One step for all of them, added to the list of parts to move.
function Cover.moveAll(now, n, parts, cfs, seat)
	local list = Cover.moving
	for i = #list, 1, -1 do
		local r = list[i]
		local b, k = r.b, (now - r.t) / r.s
		local done = k >= 1
		if b then
			if b.rise ~= r or not b.part then
				done = true
			else
				local left = if done then 0 else (1 - k) * (1 - k)
				b.down = r.h * left
				if b.cf0 then
					local cf = if done then b.cf0 else CFrame.new(0, -b.down, 0) * b.cf0
					n += 1
					parts[n], cfs[n] = b.part, cf
					if b.fpart then
						n += 1
						parts[n], cfs[n] = b.fpart, cf * b.tip * b.seat
					end
				end
				if done then b.rise, b.down = nil, nil end
			end
		elseif done then
			giveSprig(r.p, r.v)
			if r.f then Cover.giveFlower(r.f) end
		else
			local low = CFrame.new(0, -r.h * k * k, 0)
			n += 1
			parts[n], cfs[n] = r.p, low * r.cf
			if r.f and r.fcf then
				n += 1
				parts[n], cfs[n] = r.f, low * r.fcf
			end
		end
		if done then
			list[i] = list[#list]
			list[#list] = nil
		end
	end
	return n
end
-- Everything still on its way, at once (before the grass is cleared).
function Cover.endMoves()
	for _, r in Cover.moving do
		if r.b then
			if r.b.rise == r then r.b.rise, r.b.down = nil, nil end
		else
			giveSprig(r.p, r.v)
			if r.f then Cover.giveFlower(r.f) end
		end
	end
	table.clear(Cover.moving)
end

-- Gives a blade its parts for a detail band (from the pools).
local function dressBlade(b, color, curved)
	if curved then
		local stem, top = takeStem(), takePart()
		setColor(stem, color)
		setColor(top, color)
		b.part, b.top = stem, top
	elseif b.variant then
		local p = takeSprig(b.variant)
		setColor(p, color)
		b.part, b.top, b.sprig = p, nil, true
	else
		local p = takePart()
		setColor(p, color)
		b.part, b.top = p, nil
	end
end

local function dressFlower(b)
	if Cover.quiet(b) or (b.tH and b.tH < 0.6) then return end
	local f, size, seat, color = takeFlower(b.flower, b.phase)
	setSize(f, size)
	setColor(f, color, true)
	b.fpart, b.seat, b.fsize = f, seat, size
end

-- Returns a blade's parts to the pools (parked: call flushPark after).
Cover.giveFlower = giveFlower
local function releaseBlade(b)
	if Cover.sink(b) then return end
	b.rise, b.down, b.cf0 = nil, nil, nil
	if b.top then
		giveStem(b.part)
		givePart(b.top)
		b.part, b.top = nil, nil
	elseif b.sprig then
		giveSprig(b.part, b.variant)
		b.part, b.sprig = nil, nil
	elseif b.part then
		givePart(b.part)
		b.part = nil
	end
	if b.fpart then
		giveFlower(b.fpart)
		b.fpart = nil
		b.bloom = nil
	end
	b.ch = nil
end

-- Showing a chunk, or moving it to another detail band, is spread over
-- frames: each chunk keeps a cursor, and workChunk dresses or re-details
-- blades until the frame's plan budget is spent. A chunk part-way through is
-- shown as far as it got.
--   ch.n      blades that have parts (animated)
--   ch.target blades its band shows
--   ch.fix    blades 1..fix still carry the previous band's colour and sinking
--   ch.fixAt  next blade to re-detail
local busy = {} -- keys of chunks with work left, nearest to the lead point first
local leadX, leadZ = 0, 0 -- the point chunks are ranked from (where you will be in PlanLead seconds)
local fastShare = 0 -- 0 at a walk, 1 at CFG.Fast.Full studs/s and over
local workParts, workCFrames = {}, {}
Cover.swapped = {} -- parts whose blade took its other mesh, and their variants

local function workChunk(k, ch, stopAt)
	local data, l = ch.data, LOD[ch.lod]
	local curved = Q.Curve and ch.lod == 1 and not data.sprigs
	local lx, lz = ch.leanX, ch.leanZ
	local now = os.clock()
	local nb = 0
	local steps = 0
	while ch.fixAt <= ch.fix do
		local b = data[ch.fixAt]
		local color = bandColor(b, l)
		if b.near then
			local variant = l.near and b.near or b.far
			if variant ~= b.variant then
				table.insert(Cover.swapped, b.part)
				table.insert(Cover.swapped, b.variant)
				b.part, b.variant = takeSprig(variant), variant
			end
		end
		setColor(b.part, color)
		if b.top then setColor(b.top, color) end
		b.lodH = curved and 1 or l.height
		b.hShown = b.h * l.height
		applyHeight(b, Cover.heightNow(b, now))
		if l.noFlowers then
			if b.fpart then
				giveFlower(b.fpart)
				b.fpart, b.bloom = nil, nil
			end
		elseif b.flower and not b.fpart then
			dressFlower(b)
		end
		nb = pose(b, lx, lz, 0, workParts, workCFrames, nb)
		b.ax, b.az = lx, lz
		ch.fixAt += 1
		steps += 1
		if steps % 8 == 0 and os.clock() >= stopAt then break end
	end
	while ch.fixAt > ch.fix and ch.n < ch.target and (steps % 8 ~= 0 or steps == 0 or os.clock() < stopAt) do
		local i = ch.n + 1
		local b = data[i]
		if b.near then b.variant = l.near and b.near or b.far end
		b.ch = ch
		dressBlade(b, bandColor(b, l), curved)
		b.lodH = curved and 1 or l.height
		b.hShown = b.h * l.height
		applyHeight(b, Cover.heightNow(b, now))
		b.push, b.pushV, b.pushX, b.pushZ, b.flat = 0, 0, 0, 0, 0
		Cover.rise(b)
		if b.flower and not l.noFlowers then dressFlower(b) end
		nb = pose(b, lx, lz, 0, workParts, workCFrames, nb)
		b.ax, b.az = lx, lz
		ch.n = i
		steps += 1
	end
	if nb > 0 then
		for i = nb + 1, #workParts do
			workParts[i] = nil
			workCFrames[i] = nil
		end
		workspace:BulkMoveTo(workParts, workCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		for i = 1, nb do
			local p = workParts[i]
			if p.Parent ~= folder then p.Parent = folder end
		end
	end
	for i = 1, #Cover.swapped, 2 do giveSprig(Cover.swapped[i], Cover.swapped[i + 1]) end
	table.clear(Cover.swapped)
	flushPark() -- flowers given back in a band without flowers
	return ch.fixAt > ch.fix and ch.n >= ch.target
end

local function showChunk(k, data, ws, wx, wz, lod)
	-- posed at the same lean the far-chunk pass would give it, and remembered,
	-- so the next frame does not move every new blade a second time
	local wa, wb = chunkWind(data, ws, wx, wz)
	local lean = restLean((wa + wb) / 2)
	local count = shownCount(data, lod)
	chunks[k] = {
		data = data, n = 0, target = count, fix = 0, fixAt = 1, lod = lod,
		settled = true, skip = count % 8, leanX = wx * lean, leanZ = wz * lean, queued = true,
	}
	table.insert(busy, k)
end

local function hideChunk(k)
	local ch = chunks[k]
	if not ch then return end
	local tHide = os.clock()
	for i = 1, ch.n do
		releaseBlade(ch.data[i])
	end
	ch.gone = true -- cut and bloom lists still holding this chunk skip it
	chunks[k] = nil
	flushPark()
	hideTimes += os.clock() - tHide
end

-- A shown chunk that crossed into another detail band keeps the parts of the
-- blades it still shows: only their colour and sinking change (over frames),
-- blades it no longer shows go back to the pools and new ones are dressed.
local function redetailChunk(k, ws, wx, wz, lod)
	local ch = chunks[k]
	local data = ch.data
	local curvedOld = Q.Curve and ch.lod == 1 and not data.sprigs
	local curved = Q.Curve and lod == 1 and not data.sprigs
	if curvedOld ~= curved then
		hideChunk(k)
		showChunk(k, data, ws, wx, wz, lod)
		workChunk(k, chunks[k], math.huge) -- in the same frame, or the near grass blinks
		return
	end
	local count = shownCount(data, lod)
	for i = count + 1, ch.n do
		releaseBlade(data[i])
	end
	flushPark()
	ch.n = math.min(ch.n, count)
	ch.fix, ch.fixAt = ch.n, 1
	ch.target, ch.lod = count, lod
	if not ch.queued then
		table.insert(busy, k)
	end
	ch.queued = true
end

local function leadDistance(k)
	local ch = chunks[k]
	if not ch then return -1 end -- gone: dropped first
	local dx, dz = ch.data.x - leadX, ch.data.z - leadZ
	return dx * dx + dz * dz
end
local byLead = function(a, b) return leadDistance(a) < leadDistance(b) end

-- Carries on the chunks with work left, nearest to the lead point first,
-- until stopAt. Returns true while any is left.
local function workBusy(stopAt)
	if #busy > 1 then table.sort(busy, byLead) end
	local i = 1
	while i <= #busy do
		if os.clock() >= stopAt then return true end
		local k = busy[i]
		local ch = chunks[k]
		if not ch then
			table.remove(busy, i)
		else
			local t0 = os.clock()
			local done = workChunk(k, ch, stopAt)
			showTimes += os.clock() - t0
			showCount += 1
			if done then
				ch.queued = nil
				table.remove(busy, i)
			else
				return true
			end
		end
	end
	return false
end

local function clearAll()
	if Cover.Touch then Cover.Touch.reset() end
	Cover.still = true
	for k in pairs(chunks) do hideChunk(k) end
	Cover.still = false
	Cover.endMoves()
	table.clear(cache)
	table.clear(busy)
	cacheCount = 0
	growJob, Cover.job = nil, nil
	table.clear(Cover.stale)
	table.clear(Cover.drop)
	if Carpet then Carpet.clearAll() end
end
Cover.clearAll = clearAll

---------------------------------------------------------------------------
-- Who bends grass
---------------------------------------------------------------------------
local extraRoots = {}
local rescanAt = nil -- os.clock() of the next scan for grass pushers; nil while stopped
local connections = {} -- everything Grass.start connects, for Grass.stop
local function scanCharacters()
	table.clear(extraRoots)
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and not Players:GetPlayerFromCharacter(m) then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local root = hum and (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart)
			if root then table.insert(extraRoots, root) end
		end
	end
	-- anything else can join with the GrassPusher tag (a cart, a boulder)
	for _, p in ipairs(CollectionService:GetTagged("GrassPusher")) do
		if p:IsA("BasePart") then table.insert(extraRoots, p) end
	end
end

local lastFall = setmetatable({}, { __mode = "k" }) -- [root] = vertical speed last frame

local function gatherPushers(center, range)
	table.clear(pushers)
	local function add(root)
		if root and root.Parent then
			local p = root.Position
			if (Vector3.new(p.X - center.X, 0, p.Z - center.Z)).Magnitude < range then
				-- feet, not hips: a character's root sits ~3 studs up
				local size = root.Size
				local v = root.AssemblyLinearVelocity
				local speed = sqrt(v.X * v.X + v.Z * v.Z)
				local sp = math.min(speed / CFG.PushSpeedFull, 1)
				local r = CFG.PushRadius * math.clamp(max(size.X, size.Z) / 2, 1, 3) * (1 + CFG.PushSpeedGrow * sp)
				local big = math.clamp(max(size.X, size.Z) / 2, 1, 3)
				local tramp = big >= CFG.Trample.Heavy and (speed > 1 and 1 or 0) or CFG.Trample.RunWeight * sp
				local ps = { x = p.X, y = p.Y - size.Y / 2 - 2, z = p.Z, r = r, bias = 0, vx = 0, vz = 0, tramp = tramp }
				-- a hard landing: it was falling fast last frame and is not any more
				local fell = lastFall[root]
				lastFall[root] = v.Y
				if fell and fell < -CFG.Land.Speed and v.Y > -2 then
					local L = CFG.Land
					local hard = math.clamp((-fell - L.Speed) / (L.Speed * 2), 0, 1)
					Grass.impulse(Vector3.new(ps.x, ps.y, ps.z), L.Radius[1] + (L.Radius[2] - L.Radius[1]) * hard, Cover.meadow and 0.5 + 0.35 * hard or L.Strength, L.Time)
				end
				if speed > 1 then
					ps.bias, ps.vx, ps.vz = CFG.WakeBias * sp, v.X / speed, v.Z / speed
				end
				table.insert(pushers, ps)
				-- a horse presses the low cover too, so its hoofprints can be seen
				if Cover.meadow and tramp == 1 then Cover.Touch.tread(root, ps.x, ps.y, ps.z) end
			end
		end
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local c = plr.Character
		add(c and c:FindFirstChild("HumanoidRootPart"))
	end
	for _, r in ipairs(extraRoots) do add(r) end
	-- impulse rings: a band of bent grass that travels outward and fades
	local now = os.clock()
	for i = #impulses, 1, -1 do
		local im = impulses[i]
		local u = (now - im.t0) / im.dur
		if u >= 1 then
			table.remove(impulses, i)
		else
			local front = im.r * (1 - (1 - u) * (1 - u)) -- fast at first, slowing
			local band = max(2, im.r * CFG.ImpulseBand)
			table.insert(pushers, { x = im.x, y = im.y, z = im.z, r = front + band, ring = front, band = band, f = im.f * (1 - u) })
		end
	end
	-- sweeps: a strip of grass laid along a line, running out from its origin and fading
	for i = #sweeps, 1, -1 do
		local sw = sweeps[i]
		local u = (now - sw.t0) / sw.dur
		if u >= 1 then
			table.remove(sweeps, i)
		else
			local reach = sw.len * math.min(1, u * 3) -- the front runs out in the first third
			table.insert(pushers, {
				x = sw.x + sw.dx * sw.len / 2, y = sw.y, z = sw.z + sw.dz * sw.len / 2, r = sw.len / 2 + sw.half,
				sweep = sw, reach = reach, f = sw.f * (1 - u * u),
			})
		end
	end
end

---------------------------------------------------------------------------
-- Centre of the grass: your character, else the title-menu focus, else the camera
---------------------------------------------------------------------------
local function centre()
	local plr = Players.LocalPlayer
	local c = plr and plr.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root then
		-- a camera that has left its player (films, scenes) takes the grass along, or it looks at the coarse far patches
		local cam = workspace.CurrentCamera
		local eye = cam and cam.CFrame.Position
		local away = eye and (eye - root.Position).Magnitude or 0
		Cover.withCamera = away > (if Cover.withCamera then 70 else 95)
		return if Cover.withCamera then eye else root.Position
	end
	local focus = ReplicatedStorage:GetAttribute("MenuFocus")
	if typeof(focus) == "Vector3" then return focus end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or Vector3.zero
end

---------------------------------------------------------------------------
-- Motes: one emitter that follows the player over grass
---------------------------------------------------------------------------
local WorldTime
local function nightShare()
	if WorldTime == nil then
		local m = ReplicatedStorage:FindFirstChild("WorldTime")
		local ok, mod = pcall(function() return m and require(m) end)
		WorldTime = ok and mod or false
	end
	if not WorldTime then return 0 end
	local ok, clock = pcall(WorldTime.clock)
	if not ok or type(clock) ~= "number" then return 0 end
	-- 0 by day, 1 at night, easing through the hour around 06:00 and 18:00
	local toDusk = math.min(math.abs(clock - 6), math.abs(clock - 18))
	local dark = (clock < 6 or clock > 18) and 1 or 0
	return toDusk >= 0.5 and dark or (0.5 + (dark - 0.5) * toDusk * 2)
end

local function ensureMotes()
	if moteEmitter then return end
	local M = CFG.Motes
	moteAnchor = Instance.new("Part")
	moteAnchor.Name = "GrassMotes"
	moteAnchor.Anchored = true
	moteAnchor.CanCollide = false
	moteAnchor.CanQuery = false
	moteAnchor.CanTouch = false
	moteAnchor.CastShadow = false
	moteAnchor.Transparency = 1
	moteAnchor.Size = M.Box
	moteEmitter = Instance.new("ParticleEmitter")
	moteEmitter.Name = "Motes"
	if M.Texture ~= "" then moteEmitter.Texture = M.Texture end
	moteEmitter.Color = ColorSequence.new(Theme.Color.Gold)
	moteEmitter.LightEmission = 1
	moteEmitter.LightInfluence = 0
	moteEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, M.Size),
		NumberSequenceKeypoint.new(0.8, M.Size),
		NumberSequenceKeypoint.new(1, 0),
	})
	moteEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.15),
		NumberSequenceKeypoint.new(0.75, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	moteEmitter.Lifetime = M.Lifetime
	moteEmitter.Speed = NumberRange.new(0.2, 0.9)
	moteEmitter.SpreadAngle = Vector2.new(180, 180)
	moteEmitter.Drag = 0.6
	moteEmitter.Rate = 0
	moteEmitter.Parent = moteAnchor
	moteAnchor.Parent = folder
end

-- Called with the stats, twice a second or so: rate follows quality, time of
-- day and how much grass is actually around; motes drift with the wind.
local function tuneMotes(blades, ws, wx, wz)
	local M = CFG.Motes
	local rate = 0
	if blades >= M.MinBlades then
		rate = (M.Rate[level] or 0) * (M.DayShare + (1 - M.DayShare) * nightShare())
	end
	if rate <= 0 and not moteEmitter then return end
	ensureMotes()
	moteEmitter.Rate = rate
	moteEmitter.Acceleration = Vector3.new(wx * ws * 1.5, M.Rise, wz * ws * 1.5)
	if not moteEmitter.Enabled then moteAt = Vector3.zero end -- look again: the grass here may only just have grown
end

local function followMotes(here)
	if not moteAnchor or moteEmitter.Rate <= 0 then return end
	if (here - moteAt).Magnitude < CFG.Motes.Follow then return end
	moteAt = here
	-- over the grass itself, not at the player's height (a horse, a slope); with no grass at your feet, as on a roof
	-- or in a street, there are none
	local n, y, h = 0, 0, 0
	Cover.eachBlade(here, CFG.Motes.Search, function(b)
		n += 1
		y += b.pos.Y
		h += b.hShown or 0
	end)
	moteEmitter.Enabled = n > 0
	if n == 0 then return end
	moteAnchor.CFrame = CFrame.new(here.X, y / n + math.max(1, h / n * 0.6) + CFG.Motes.Box.Y / 2, here.Z)
end

---------------------------------------------------------------------------
-- Per frame
---------------------------------------------------------------------------
local movedParts, movedCFrames = {}, {}
Cover.list = movedParts
local nearBuf = {}
local want, wantList = {}, {}
local planAt, planCx, planCz, planPending = 0, nil, nil, false
local byDistance = function(a, b) return a.s < b.s end -- ranked from the lead point
local forgetList = {}
local byFar = function(a, b) return a.d > b.d end

-- Forgets the placed blades of the furthest chunks that are not shown, so the
-- remembered field does not grow without end as you travel.
-- Map parts stream in after the grass around them now and then (a jump across the map, a slow connection):
-- a road then lies over grass that already grew, or grass is missing on ground that came late. Every wide
-- part that arrives marks the grown chunks under it, and the next plan places those again.
-- Hundreds of parts can arrive in one frame, so they only join a queue here; Cover.workLate takes them out a few at
-- a time. A chunk or tile is placed again in the background and its old grass stands until the new one is ready.
Cover.stale = {} -- [chunk key] = when to place it again
Cover.late, Cover.lateAt = {}, 1
function Cover.arrived(p)
	if not p:IsA("BasePart") then return end
	local sz = p.Size
	if sz.X * sz.Z < 12 and sz.X * sz.Y < 12 and sz.Y * sz.Z < 12 then return end
	if not started or not p.CanQuery or not p.CanCollide or p.Transparency > 0.5 then return end
	table.insert(Cover.late, p)
end
function Cover.workLate(now)
	local list = Cover.late
	if #list == 0 then return end
	local stopAt = os.clock() + CFG.LateMs / 1000
	while Cover.lateAt <= #list do
		Cover.placeLate(list[Cover.lateAt], now)
		Cover.lateAt += 1
		if Cover.lateAt % 8 == 0 and os.clock() >= stopAt then break end
	end
	if Cover.lateAt > #list then Cover.late, Cover.lateAt = {}, 1 end
end
function Cover.placeLate(p, now)
	local way = Cover.wayNew[p]
	Cover.wayNew[p] = nil
	if not p.Parent then return end
	if not way then
		for _, f in Cover.woods do
			if p:IsDescendantOf(f) then return end -- rays pass the trees
		end
	end
	local cf, sz = p.CFrame, p.Size
	local r, u, b = cf.RightVector, cf.UpVector, cf.LookVector
	local hx = (math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(b.X) * sz.Z) / 2
	local hz = (math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(b.Z) * sz.Z) / 2
	if hx * hz < 2 then return end
	if way then hx += 8 hz += 8 end -- its soft edge
	local here = Cover.here or cf.Position
	-- more ground changes nothing where all the ground was there already; a road, a wall or a roof does
	local use = Cover.Use and Cover.Use.USES[groundKind(p) or ""]
	if Cover.Use and (use or not isGround(p)) then Cover.Use.forget(cf.X - hx, cf.Z - hz, cf.X + hx, cf.Z + hz) end
	local onlyGround = not way and not use and isGround(p) and (groundKind(p) ~= nil or CFG.Ground.ByColour[p.Parent.Name] == true)
	local size = CFG.ChunkSize
	local reach = CFG.LateReach
	local x0, x1 = math.max(cf.X - hx, here.X - reach), math.min(cf.X + hx, here.X + reach)
	local z0, z1 = math.max(cf.Z - hz, here.Z - reach), math.min(cf.Z + hz, here.Z + reach)
	if x0 <= x1 and z0 <= z1 then
		for cx = math.floor(x0 / size), math.floor(x1 / size) do
			for cz = math.floor(z0 / size), math.floor(z1 / size) do
				local k = key(cx, cz)
				local data = cache[k]
				if data and data.empty then
					data.retryAt = math.min(data.retryAt, now + 0.2)
				elseif data and (data.missing or not onlyGround) and not Cover.stale[k] then
					Cover.stale[k] = now + CFG.LateWait
				end
			end
		end
		if not onlyGround then
			-- it may be a roof or a bridge: what stood under open sky is asked again
			local n = (hx // 4 + 2) * (hz // 4 + 2)
			if n > 400 then
				coverCache, coverCount = {}, 0
			else
				for cx = x0 // 8, x1 // 8 do
					for cz = z0 // 8, z1 // 8 do coverCache[cx * 100003 + cz] = nil end
				end
			end
		end
	end
	if Cover.meadow or Cover.on then
		-- the rings reach further than the sprigs
		local far = if Cover.meadow then math.max(Q.Meadow.Horizon, Q.Meadow.Broad) * 1.25 else reach
		x0, x1 = math.max(cf.X - hx, here.X - far), math.min(cf.X + hx, here.X + far)
		z0, z1 = math.max(cf.Z - hz, here.Z - far), math.min(cf.Z + hz, here.Z + far)
		if x0 <= x1 and z0 <= z1 then Carpet.late(x0, z0, x1, z1, onlyGround) end
	end
end
-- Places stale chunks again, one at a time, until stopAt.
function Cover.renew(now, stopAt, topY, ws, wx, wz)
	local job = Cover.job
	if not job then
		for k, at in Cover.stale do
			local ch, data = chunks[k], cache[k]
			if not data or data.empty then
				Cover.stale[k] = nil
			elseif not ch then
				if now >= at then
					Cover.stale[k], cache[k] = nil, nil
					cacheCount -= 1
					if growJob and growJob.k == k then growJob = nil end
				end
			elseif now >= at and not ch.queued then
				local fresh = newChunkData(data.cx, data.cz)
				job = { k = k, old = data, data = fresh, co = coroutine.create(Cover.meadow and Cover.growMeadow or growMore), need = needFor(fresh, ch.lod) }
				Cover.job, Cover.stale[k] = job, nil
				break
			end
		end
		if not job then return end
	end
	if cache[job.k] ~= job.old or not chunks[job.k] then Cover.job = nil return end
	growStopAt = stopAt
	local ok = coroutine.resume(job.co, job.data, job.need, topY)
	growStopAt = math.huge
	if ok and coroutine.status(job.co) ~= "dead" then return end
	Cover.job = nil
	if not ok then return end
	-- swapped in one go, so the grass never blinks
	local lod = chunks[job.k].lod
	Cover.still = true
	hideChunk(job.k)
	cache[job.k] = job.data
	showChunk(job.k, job.data, ws, wx, wz, lod)
	workChunk(job.k, chunks[job.k], math.huge)
	Cover.still = false
end

local function trimCache(here)
	if cacheCount <= CFG.CacheChunks then return end
	table.clear(forgetList)
	for k, data in pairs(cache) do
		if not chunks[k] and not (growJob and growJob.k == k) then
			local x, z = data.x or 0, data.z or 0
			if data.empty then
				-- empty markers carry no position: forget them first
				table.insert(forgetList, { k = k, d = math.huge })
			else
				local dx, dz = x - here.X, z - here.Z
				table.insert(forgetList, { k = k, d = dx * dx + dz * dz })
			end
		end
	end
	table.sort(forgetList, byFar)
	local drop = cacheCount - math.floor(CFG.CacheChunks * 0.75)
	for i = 1, math.min(drop, #forgetList) do
		cache[forgetList[i].k] = nil
		cacheCount -= 1
	end
	table.clear(forgetList)
end

-- A chunk out of range stays until the still plants of its tile have come up (they are the same plants), 2 seconds at most.
function Cover.heldBy(cx, cz)
	local ch = chunks[key(cx, cz)]
	if not ch or ch.leave then return false, false end
	return true, ch.n >= ch.target
end
function Cover.mayGo(k, now, here)
	local ch = chunks[k]
	if not ch or not Cover.meadow then return true end
	ch.leave = ch.leave or now
	local dx, dz = ch.data.x - here.X, ch.data.z - here.Z
	local far = Cover.radius() * 1.25 + 24
	return dx * dx + dz * dz > far * far or now - ch.leave > 2 or Cover.Rings.standing(ch.data.cx, ch.data.cz, now)
end

-- Which chunks should exist: grows missing ones nearest first (a few per
-- call), rebuilds ones that crossed into another detail band, drops ones out
-- of range. Returns true while chunks are still waiting to be grown.
Cover.drop = {} -- chunks out of range, given back a few a frame
Cover.share = 1 -- share of the budgets this frame may use (less when frames are slow)
Cover.frameTime = 1 / 60
local function plan(here, now, ws, wx, wz, full, lead)
	local size = CFG.ChunkSize
	local ccx, ccz = math.floor(here.X / size), math.floor(here.Z / size)
	local radius = Cover.radius()
	local reach = math.ceil(radius * (1 + EDGE_WOBBLE) / size)
	-- growing, showing and re-detailing chunks stops at the frame's budget;
	-- what is left waits for the next frame (the plan stays pending)
	local budget = (CFG.PlanBudgetMs + (CFG.Fast.BudgetMs - CFG.PlanBudgetMs) * fastShare) * Cover.share
	local stopAt = os.clock() + budget / 1000
	local pending = false
	-- the wanted set is worked out when you cross a chunk edge or the interval
	-- is up; frames in between only carry on down the same list
	leadX, leadZ = lead.X, lead.Z
	if full then
		table.clear(want)
		table.clear(wantList)
		for dx = -reach, reach do
			for dz = -reach, reach do
				local cx, cz = ccx + dx, ccz + dz
				local mx, mz = (cx + 0.5) * size - here.X, (cz + 0.5) * size - here.Z
				local d = edgeDistance(sqrt(mx * mx + mz * mz), cx, cz)
				local k = key(cx, cz)
				local ch = chunks[k]
				-- what stands holds on a little, so walking to and fro over an edge changes nothing
				if d <= radius or (ch and d <= radius + 5) then
					want[k] = true
					local lod = lodFor(d)
					if ch then
						ch.leave = nil
						if ch.lod ~= lod and (lodFor(d - 3) == ch.lod or lodFor(d + 3) == ch.lod) then lod = ch.lod end
					end
					if not ch or ch.lod ~= lod then
						-- missing, or crossed into another detail band
						local sx, sz = (cx + 0.5) * size - lead.X, (cz + 0.5) * size - lead.Z
						table.insert(wantList, { k = k, cx = cx, cz = cz, d = d, s = sx * sx + sz * sz, lod = lod })
					end
				end
			end
		end
		table.sort(wantList, byDistance)
	end
	-- chunks part-way through being shown come first (they are on screen)
	if workBusy(stopAt) then pending = true end
	-- growth goes to the nearest chunk that needs it: a far chunk part-way
	-- through growing is left (what it placed so far is kept, and a later job
	-- carries on from there) when a nearer one comes up
	growStopAt = stopAt
	if growJob and not want[growJob.k] then growJob = nil end
	if #wantList > 0 then
		for _, w in ipairs(wantList) do
			local k = w.k
			local done = chunks[k]
			if done and done.lod == w.lod then continue end
			if not want[k] then continue end
			if os.clock() >= stopAt then
				pending = true
				break
			end
			if w.d > 24 and #Cover.moving >= Cover.MOST - 200 then -- no room to come up: it waits its turn, it does not pop up
				pending = true
				continue
			end
			local data = cache[k]
			if data == nil or (data.empty and now >= data.retryAt) then
				if data == nil then cacheCount += 1 end
				data = newChunkData(w.cx, w.cz)
				cache[k] = data
			end
			if not data.empty then
				local need = needFor(data, w.lod)
				if data.tried < need then
					-- needs more blades placed first: one chunk grows at a time
					local tGrow = os.clock()
					local co, ok
					if growJob and growJob.k == k and growJob.need == need then
						co = growJob.co
						ok = coroutine.resume(co)
					else
						co = coroutine.create(Cover.meadow and Cover.growMeadow or growMore)
						ok = coroutine.resume(co, data, need, here.Y + 120)
					end
					growTimes += os.clock() - tGrow
					if ok and coroutine.status(co) ~= "dead" then
						growJob = { k = k, co = co, need = need }
						pending = true
						break
					end
					growJob = nil
				end
				if data.tried >= need then
					if data.tried > 0 and not data.anyGround then
						-- nothing under it has streamed in yet: try again later
						cache[k] = { n = 0, retryAt = now + 1, empty = true }
						if chunks[k] then hideChunk(k) end
					else
						if chunks[k] then
							redetailChunk(k, ws, wx, wz, w.lod)
						else
							showChunk(k, data, ws, wx, wz, w.lod)
						end
					end
				end
			end
		end
	end
	growStopAt = math.huge
	-- chunks queued this frame start with what is left of the budget
	if os.clock() < stopAt then
		if workBusy(stopAt) then pending = true end
	elseif #busy > 0 then
		pending = true
	end
	if full then
		table.clear(Cover.drop)
		for k in pairs(chunks) do
			if not want[k] then table.insert(Cover.drop, k) end
		end
		trimCache(here)
	end
	return pending
end

-- Slow work spread over frames: cut grass growing back, bloom flowers closing,
-- clippings in flight. Returns the new count of parts to move this frame.
local cutCursor = 0
local function housekeeping(now, n)
	local C = CFG.Cut
	local count = #cutList
	for _ = 1, math.min(C.PerFrame, count) do
		cutCursor = cutCursor % #cutList + 1
		local entry = cutList[cutCursor]
		local b, ch = entry.b, entry.ch
		if ch.gone or not b.part then
			-- its chunk went out of range: showChunk applies the cut when it comes back
			table.remove(cutList, cutCursor)
		else
			local factor = cutFactor(b, now)
			applyHeight(b, b.hShown * factor * clearFactor(b))
			ch.settled = false
			if factor >= 1 then table.remove(cutList, cutCursor) end
		end
		if #cutList == 0 then break end
	end
	for i = #bloomList, 1, -1 do
		local entry = bloomList[i]
		local b = entry.b
		if not b.bloom then
			table.remove(bloomList, i)
		elseif now >= entry.untilT then
			if b.fpart then giveFlower(b.fpart) end
			b.fpart, b.bloom = nil, nil
			table.remove(bloomList, i)
		elseif b.fpart then
			-- opens in the first half second, closes in the last
			local open = math.min(1, (now - entry.t0) / 0.5, (entry.untilT - now) / 0.5)
			setSize(b.fpart, b.fsize * math.max(0.05, open))
		end
	end
	for i = #clippings, 1, -1 do
		local c = clippings[i]
		local t = now - c.t0
		if t >= C.ClipTime then
			c.part.Parent = nil
			table.insert(clipPool, c.part)
			table.remove(clippings, i)
		else
			n += 1
			movedParts[n] = c.part
			movedCFrames[n] = CFrame.new(c.x + c.vx * t, c.y + c.vy * t - 20 * t * t, c.z + c.vz * t) * CFrame.Angles(c.spin * t, c.spin * 0.7 * t, 0)
		end
	end
	flushPark()
	return n
end

local lastCentre, leadVel = nil, Vector3.zero
local function step(dt)
	local t0 = os.clock()
	frame += 1
	local now = t0
	local here = centre()
	-- where you will be shortly: chunks are ranked from there, so a rider's
	-- grass ahead is drawn before the grass at their sides
	if lastCentre and dt > 0 then
		local v = (here - lastCentre) / dt
		local flat = Vector3.new(v.X, 0, v.Z)
		if flat.Magnitude <= CFG.PlanLeadMax then
			leadVel = leadVel:Lerp(flat, math.min(1, dt * 8))
		else
			leadVel = Vector3.zero -- a teleport or respawn
		end
	end
	lastCentre, Cover.here = here, here
	local F = CFG.Fast
	fastShare = math.clamp((leadVel.Magnitude - F.From) / (F.Full - F.From), 0, 1)
	Cover.quick = 1 - 0.5 * fastShare -- up and down in half the time at a gallop: more can take their turn
	if Cover.meadow then Carpet.quick = Cover.quick end
	local lead = here + leadVel * CFG.PlanLead * (1 + (F.LeadMul - 1) * fastShare)
	local size = CFG.ChunkSize
	local ws, wx, wz = windVector()
	Cover.frameTime += (math.min(dt, 0.1) - Cover.frameTime) * 0.1
	Cover.share = if Cover.frameTime > CFG.SlowFrame then CFG.SlowShare else 1
	-- moving fast, the meadow is centred a little ahead of you, where you look and where it has to be ready
	local A = CFG.Ahead
	local mid = here
	if fastShare > 0 then
		local most = math.min(A.Most, Cover.radius() * A.Share) * fastShare
		local v = leadVel * A.Seconds
		mid = here + (if v.Magnitude > most then v.Unit * most else v)
	end

	-- out at sea, farther from land than any blade is drawn: once the last of it is put away all of this rests
	local out = here.Z < 15000 and here.Y > -60 and here.Y < 150 and Cover.Sea and Cover.Sea.shore(here.X, here.Z) > Cover.radius() + 150
	Cover.sea = if out then Cover.sea or now else nil
	if Cover.sea and now - Cover.sea > 4 and not planPending and #Cover.drop == 0 and not Cover.job then
		return
	end

	-- 1. chunks: while some are still growing every frame, otherwise only when
	-- you cross a chunk edge or the interval is up
	mapGround() -- looks for the map's folders again every few seconds
	Cover.workLate(now)
	local ccx, ccz = math.floor(mid.X / size), math.floor(mid.Z / size)
	local crossed = ccx ~= planCx or ccz ~= planCz or now >= planAt
	if planPending or crossed then
		if crossed then planCx, planCz, planAt = ccx, ccz, now + CFG.PlanInterval end
		planPending = plan(mid, now, ws, wx, wz, crossed, lead)
		planTimes += os.clock() - t0
	end
	local goes = math.max(CFG.HidesPerFrame, #Cover.drop // 6)
	for i = #Cover.drop, 1, -1 do
		local k = Cover.drop[i]
		if want[k] then
			table.remove(Cover.drop, i)
		elseif goes > 0 and (#Cover.moving < Cover.MOST - 200 or #Cover.drop > 30) and Cover.mayGo(k, now, here) then
			hideChunk(k)
			table.remove(Cover.drop, i)
			goes -= 1
		end
	end
	-- renewing never waits for the plan: on a fast ride the plan is never finished
	if Cover.job or next(Cover.stale) then
		Cover.renew(now, os.clock() + CFG.PlanBudgetMs * (if planPending then 0.5 else 1) * Cover.share / 1000, here.Y + 120, ws, wx, wz)
	end
	if Cover.on then
		local tCarpet = os.clock()
		local ms = CFG.CarpetBudgetMs
		if Cover.meadow then
			local _, waiting = Carpet.stats()
			ms = CFG.RingsBudgetMs * (waiting > CFG.RingsBusy and 2 or 1)
		end
		ms *= 1 + (F.CarpetMul - 1) * fastShare
		Carpet.step(mid, lead, now, (if Cover.meadow then math.min(ms, CFG.RingsMostMs) else ms) * Cover.share)
		Cover.ms += os.clock() - tCarpet
	end
	if Cover.meadow then
		Cover.Touch.step(now)
		Cover.trimSpares(now)
	end
	if rescanAt and now >= rescanAt then
		rescanAt = now + CFG.RescanInterval
		scanCharacters()
	end

	-- 2. animate
	gatherPushers(here, Q.Anim2 + 8)
	local overshoot = -CFG.SpringOvershoot
	local springW = CFG.SpringHz * 2 * math.pi
	local springK, springC = springW * springW, 2 * CFG.SpringDamping * springW
	local whipK = CFG.CurveWhip
	local flatFade, flatHold = 1 / CFG.Trample.Fade, CFG.Trample.Hold
	local t = now
	-- per unit of wind strength; each chunk scales these by its own wind
	local sway = CFG.WindSway * RAD
	local gustA = CFG.GustStrength * RAD
	-- a fixed ripple speed: scaling it by the wind made every blade's phase jump
	-- whenever the wind changed, which read as random twitching
	local speed = CFG.WindSpeed
	local size16 = 1 / CFG.ChunkSize
	local drift = t * CFG.GustSpeed
	local gs = CFG.GustScale
	local wave = CFG.WindWave
	local cross = CFG.CrossWave
	local main = 0.45 * (1 - cross)
	local crossA = 0.45 * cross
	local pushMax = CFG.PushAngle * RAD
	local inK = 1 - exp(-CFG.PushIn * dt)
	local behindRate = CFG.BehindRate
	local cam = workspace.CurrentCamera
	local look = cam and cam.CFrame.LookVector or Vector3.zAxis
	local camPos = cam and cam.CFrame.Position or here
	-- the view as a wedge on the ground: chunks outside it are not seen, so they
	-- only tick over. Looking steeply up or down the wedge means little, so
	-- everything counts as seen then.
	local lookLen = sqrt(look.X * look.X + look.Z * look.Z)
	local lookX, lookZ = 0, 0
	local viewCos = -2
	if cam and lookLen > 0.5 then
		lookX, lookZ = look.X / lookLen, look.Z / lookLen
		local vp = cam.ViewportSize
		local halfH = math.atan(math.tan(math.rad(cam.FieldOfView) / 2) * (vp.X / math.max(vp.Y, 1)))
		viewCos = math.cos(math.min(halfH + CFG.ViewMargin * RAD, math.pi))
	end
	local nearRange = Q.Anim * CFG.NearShare
	-- at a gallop the mid and far sway slows down: that time goes to growing the grass ahead
	local slow = 1 + (CFG.Fast.AnimSlow - 1) * fastShare
	local farRate = math.floor(CFG.FarRate * slow + 0.5)
	local midRate = math.floor(CFG.MidRate * slow + 0.5)
	local still = CFG.StillAngle
	local n = 0
	local blades = 0
	for _, ch in pairs(chunks) do
		local data = ch.data
		local count = ch.n
		blades += count
		if count > 0 then
			local dx, dz = data.x - here.X, data.z - here.Z
			local d = sqrt(dx * dx + dz * dz)
			-- how often this chunk moves: every frame around you, less often further out
			local rate = d < nearRange and 1 or (d < Q.Anim and midRate or (d < Q.Anim2 and farRate or 0))
			if rate ~= 0 and rate < behindRate then
				-- a chunk outside the view is not seen: keep its springs and wind
				-- moving, but only now and then. Chunks right at the camera always count as seen.
				local vx, vz = data.x - camPos.X, data.z - camPos.Z
				local vd = sqrt(vx * vx + vz * vz)
				if vd > size * 1.5 and vx * lookX + vz * lookZ < viewCos * vd then rate = behindRate end
			end
			if rate == 0 then
				-- far chunks: no ripple, but they still lean with the wind that is
				-- over them, a few chunks per frame, so you see a gust coming
				ch.skip += 1
				if not ch.settled or ch.skip >= CFG.FarFrames then
					ch.skip = 0
					local wa, wb = chunkWind(data, ws, wx, wz)
					local lean = restLean((wa + wb) / 2)
					local lx, lz = wx * lean, wz * lean
					-- steady wind: the chunk already stands like this, nothing to move
					local ox, oz = ch.leanX, ch.leanZ
					if not ch.settled or not ox or math.abs(lx - ox) + math.abs(lz - oz) > still then
						ch.leanX, ch.leanZ = lx, lz
						for i = 1, count do
							local b = data[i]
							b.push, b.pushV, b.flat = 0, 0, 0
							b.ax = nil
							n = pose(b, lx, lz, 0, movedParts, movedCFrames, n)
						end
					end
					ch.settled = true
				end
			else
				ch.skip += 1
				if ch.skip >= rate then
					ch.skip = 0
					ch.settled = false
					local cdt = math.min(dt * rate, 0.1) -- a hitch must not kick the springs
					local inC = rate == 1 and inK or (1 - exp(-CFG.PushIn * cdt))
					local wa, wb = chunkWind(data, ws, wx, wz)
					local calm = if Cover.hush then Cover.calmAt(data.x, data.z, now) else 1 -- 0: it leans, but nothing sways
					local alongMid = data.x * wx + data.z * wz
					-- pushers near this chunk only
					local nearN = 0
					local half = size * 0.75
					local cxm, czm = data.x, data.z
					for _, ps in ipairs(pushers) do
						if math.abs(ps.x - cxm) < half + ps.r and math.abs(ps.z - czm) < half + ps.r then
							nearN += 1
							nearBuf[nearN] = ps
						end
					end
					for i = 1, count do
						local b = data[i]
						local bp = b.pos
						-- wind: steady lean + travelling sway + a faster cross ripple + rolling gusts
						local along = bp.X * wx + bp.Z * wz
						local across = bp.Z * wx - bp.X * wz
						-- minus: the ripple runs downwind (it used to run into the wind)
						local s = 0.55 + calm * (main * sin(t * speed + b.phase * 0.35 - along * wave)
							+ crossA * sin(t * speed * 1.73 + b.phase - (along * 0.6 + across) * wave * 1.9))
						local g = noise(bp.X * gs - drift * wx * gs, bp.Z * gs - drift * wz * gs, 0.5)
						-- this blade's wind: between the chunk's upwind and downwind edges
						local fr = (along - alongMid) * size16 + 0.5
						local wl = wa + (wb - wa) * (fr < 0 and 0 or (fr > 1 and 1 or fr))
						local lean = (sway * s + gustA * max(0, g * 1.6) * calm) * wl
						-- flutter: a small fast wobble across the wind
						local flutter = sin(t * 6.3 + b.phase) * CFG.Flutter * wl * calm
						local ax = wx * lean - wz * flutter
						local az = wz * lean + wx * flutter
						-- feet and impulse rings
						local target, tx, tz = 0, 0, 0
						for j = 1, nearN do
							local ps = nearBuf[j]
							local ox, oz = bp.X - ps.x, bp.Z - ps.z
							local dd = ox * ox + oz * oz
							if dd < ps.r * ps.r and math.abs(bp.Y - ps.y) < CFG.FarPushRange then
								local dist = sqrt(dd)
								local f
								local sw = ps.sweep
								if sw then
									-- along and across the sweep line, from its origin
									local rx, rz = bp.X - sw.x, bp.Z - sw.z
									local al = rx * sw.dx + rz * sw.dz
									local ac = (rz * sw.dx - rx * sw.dz) / sw.half
									f = (al >= 0 and al <= ps.reach and ac > -1 and ac < 1) and ps.f * (1 - ac * ac) or 0
									if f > target then
										target, tx, tz = f, sw.dx, sw.dz
									end
									f = 0
								elseif ps.ring then
									local off = math.abs(dist - ps.ring) / ps.band
									f = off < 1 and ps.f * (1 - off * off) or 0
								else
									local q = dist / ps.r
									f = 1 - q * q -- soft falloff: the outer ring still leans
								end
								if f > target then
									target = f
									if dist > 1e-3 then
										tx, tz = ox / dist, oz / dist
									else
										tx, tz = wx, wz
									end
									if not ps.ring and ps.bias > 0 then
										-- a mover lays the grass along its path, not only aside
										local bx, bz = tx + (ps.vx - tx) * ps.bias, tz + (ps.vz - tz) * ps.bias
										local bl = sqrt(bx * bx + bz * bz)
										if bl > 1e-3 then tx, tz = bx / bl, bz / bl end
									end
									local tr = ps.tramp
									if tr and tr > 0 and f * tr > b.flat then b.flat = f * tr end
								end
							end
						end
						-- trampled grass stays down for a while, lying the way it was pushed
						local flat = b.flat
						local lying = false
						if flat > 0 then
							flat -= cdt * flatFade
							b.flat = flat > 0 and flat or 0
							if flat * flatHold > target then
								target, lying = flat * flatHold, true
							end
						end
						local push = b.push
						local whip = 0
						if target > push then
							push += (target - push) * inC
							b.pushV = 0
							if not lying then
								-- turn towards the new direction instead of snapping to it
								b.pushX += (tx - b.pushX) * inC
								b.pushZ += (tz - b.pushZ) * inC
							end
						elseif push ~= 0 or b.pushV ~= 0 then
							-- released: a damped spring, so the blade swings past upright and settles
							local pv = b.pushV + (-springK * (push - target) - springC * b.pushV) * cdt
							push += pv * cdt
							if push < overshoot then push, pv = overshoot, 0 end
							if target == 0 and push > -0.004 and push < 0.004 and pv > -0.02 and pv < 0.02 then
								push, pv = 0, 0
							end
							b.pushV = pv
							whip = -pv * whipK -- the tip trails the stem on the way back
						end
						b.push = push
						if push ~= 0 then
							local pa = push * pushMax
							-- a folded blade barely feels the wind
							local keep = 1 - math.min(math.abs(push), 1) * 0.85
							ax = ax * keep + b.pushX * pa
							az = az * keep + b.pushZ * pa
						end
						-- a blade that would land where it already stands is left alone
						local pax = b.ax
						if whip ~= 0 or not pax or math.abs(ax - pax) + math.abs(az - b.az) > still then
							b.ax, b.az = ax, az
							n = pose(b, ax, az, whip, movedParts, movedCFrames, n)
						end
					end
				end
			end
		end
	end
	n = housekeeping(now, n)
	if #Cover.moving > 0 then
		n = Cover.moveAll(now, n, movedParts, movedCFrames)
		-- parts that have sunk are parked in one go; none of them is in the list above
		flushPark()
	end
	local tMove = os.clock()
	movedCount += n
	if n > 0 then
		-- trim leftovers from a bigger frame
		for i = n + 1, #movedParts do
			movedParts[i] = nil
			movedCFrames[i] = nil
		end
		workspace:BulkMoveTo(movedParts, movedCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	moveTimes += os.clock() - tMove
	followMotes(here)
	if Cover.meadow then Cover.Look.repaint(120) end
	stepTimes += os.clock() - t0
	stepCount += 1
	if stepCount >= 120 then
		local count = 0
		for _ in pairs(chunks) do count += 1 end
		lastStats = { blades = blades, chunks = count, ms = stepTimes / stepCount * 1000, parts = n }
		folder:SetAttribute("Blades", blades)
		folder:SetAttribute("StepMs", math.floor(lastStats.ms * 100) / 100)
		folder:SetAttribute("PlanMs", math.floor(planTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("MoveMs", math.floor(moveTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("MovedPerFrame", math.floor(movedCount / stepCount))
		folder:SetAttribute("ShowMs", math.floor(showTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("HideMs", math.floor(hideTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("GrowMs", math.floor(growTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("ShowsPerFrame", math.floor(showCount / stepCount * 100) / 100)
		if Cover.on then
			local patches, waiting = Carpet.stats()
			lastStats.patches = patches
			folder:SetAttribute("CarpetMs", math.floor(Cover.ms / stepCount * 1e5) / 100)
			folder:SetAttribute("CarpetPatches", patches)
			folder:SetAttribute("CarpetWaiting", waiting)
		end
		Cover.ms = 0
		planTimes, moveTimes, movedCount = 0, 0, 0
		showTimes, showCount, hideTimes, growTimes = 0, 0, 0, 0
		-- live tuning while measuring: a number attribute TuneX on the folder sets
		-- CFG.X, TuneQ_X sets the current quality's X (Studio only)
		if RunService:IsStudio() then
			local lean = folder:GetAttribute("Lean")
			if lean ~= nil then Grass.lean(lean) end
			for name, value in pairs(folder:GetAttributes()) do
				if type(value) == "number" then
					local q = string.match(name, "^TuneQ_(.+)$")
					local c = not q and string.match(name, "^Tune(.+)$")
					if q and type(Q[q]) == "number" then
						Q[q] = value
					elseif c and type(CFG[c]) == "number" then
						CFG[c] = value
					end
				end
			end
		end
		tuneMotes(blades, ws, wx, wz)
		if Cover.meadow then Cover.Look.setNight(nightShare()) end
		stepTimes, stepCount = 0, 0
	end
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------
local function autoQuality()
	-- the game's own Graphics setting (QualityService mirrors it here) comes first
	local plr = Players.LocalPlayer
	local own = plr and plr:GetAttribute("Quality")
	if typeof(own) == "number" and LEVEL_NAMES[own] then return LEVEL_NAMES[own] end
	local ok, saved = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or saved == 0 then return "Medium" end -- 0 = Automatic
	if saved <= 3 then return "Low" end
	if saved <= 7 then return "Medium" end
	return "High"
end

function Grass.setQuality(name)
	local q = QUALITY[name]
	if not q or q == Q then return end
	Q = q
	level = LEVEL_OF[name] or level
	if started and Cover.meadow then
		-- what stands stays: its chunks are counted again one by one, and the rings only change their reach
		for k in pairs(cache) do
			if not chunks[k] then cache[k] = nil cacheCount -= 1 end
		end
		growJob, Cover.job = nil, nil
		for k in pairs(chunks) do Cover.stale[k] = os.clock() end
	elseif started then
		clearAll()
	end
	Cover.refresh()
	planAt = 0
	if folder then folder:SetAttribute("Quality", name) end
end

-- One ring of bent grass travelling outward from `position` to `radius` studs
-- over `seconds`. strength 0..1 is how far the blades fold at the start.
-- Client only and purely cosmetic: call it from effect code on each client.
function Grass.impulse(position, radius, strength, seconds)
	if not started or typeof(position) ~= "Vector3" then return end
	radius = math.clamp(tonumber(radius) or 8, 1, 40)
	if #impulses >= CFG.MaxImpulses then table.remove(impulses, 1) end
	table.insert(impulses, {
		x = position.X, y = position.Y, z = position.Z, r = radius,
		t0 = os.clock(), dur = math.clamp(tonumber(seconds) or 0.6, 0.1, 3),
		f = math.clamp(tonumber(strength) or 1, 0, 1),
	})
end

-- Re-reads ReplicatedStorage.GrassSprigs and regrows the grass (after the
-- sprig meshes are installed or changed while the game runs).
-- The grass round a spot stops swaying for some seconds and keeps its lean (a deer looks up). Feet still move it.
-- hush(nil) or 0 seconds: the wind comes back.
function Grass.hush(position, radius, seconds)
	local now = os.clock()
	local h = Cover.hush
	if not position or (seconds or 0) <= 0 then
		if h then h.untilT = math.min(h.untilT, now) end
		return
	end
	local from = if h then 1 - Cover.calmAt(h.x, h.z, now) else 0 -- already still: it does not stir again
	Cover.hush = { x = position.X, z = position.Z, r = math.clamp(radius or 30, 8, 80), t0 = now, from = from, untilT = now + math.min(seconds, 60) }
end
function Cover.calmAt(x, z, now)
	local h = Cover.hush
	if not h then return 1 end
	local k = h.from + (1 - h.from) * math.clamp((now - h.t0) / 0.25, 0, 1)
	if now > h.untilT then
		k *= 1 - (now - h.untilT) / 2.5
		if k <= 0 then
			Cover.hush = nil
			return 1
		end
	end
	local d = math.sqrt((x - h.x) ^ 2 + (z - h.z) ^ 2)
	return 1 - k * math.clamp((h.r + 10 - d) / 10, 0, 1)
end

function Grass.reloadSprigs()
	if started then clearAll() end
	loadSprigs()
	Cover.refresh()
	planAt = 0
end

-- Lays the grass along a line: from `origin`, `length` studs along
-- `direction`, `width` studs wide. For the wind of a swing or a dash.
function Grass.sweep(origin, direction, length, width, strength, seconds)
	if not started or typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then return end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-3 then return end
	flat = flat.Unit
	if #sweeps >= CFG.MaxSweeps then table.remove(sweeps, 1) end
	table.insert(sweeps, {
		x = origin.X, y = origin.Y, z = origin.Z, dx = flat.X, dz = flat.Z,
		len = math.clamp(tonumber(length) or 6, 1, 30), half = math.clamp(tonumber(width) or 3, 0.5, 12) / 2,
		t0 = os.clock(), dur = math.clamp(tonumber(seconds) or 0.5, 0.1, 3), f = math.clamp(tonumber(strength) or 1, 0, 1),
	})
end

-- Calls fn(blade, chunk) for every shown blade within `radius` of `position`.
local function eachBladeNear(position, radius, fn)
	local reach = radius + CFG.ChunkSize * 0.75
	for _, ch in pairs(chunks) do
		local data = ch.data
		if math.abs(data.x - position.X) < reach and math.abs(data.z - position.Z) < reach then
			for i = 1, ch.n do
				local b = data[i]
				local ox, oz = b.pos.X - position.X, b.pos.Z - position.Z
				if ox * ox + oz * oz < radius * radius and math.abs(b.pos.Y - position.Y) < CFG.FarPushRange then
					fn(b, ch)
				end
			end
		end
	end
end
Cover.eachBlade = eachBladeNear

-- One clipping flies off a blade. False when enough are in the air.
function Cover.clip(b)
	if #clippings >= CFG.Cut.MaxClippings then return false end
	local part = table.remove(clipPool) or template:Clone()
	part.Size = Vector3.new(CFG.Thickness, 0.35, 0.16)
	part.Color = if Cover.meadow then Cover.Look.bright(b.color) else b.color
	part.Parent = folder
	local a = b.phase
	table.insert(clippings, {
		part = part, x = b.pos.X, y = b.pos.Y + b.hShown * CFG.Cut.To, z = b.pos.Z,
		vx = math.cos(a) * 4, vy = 9 + 5 * math.abs(math.sin(a * 3)), vz = math.sin(a) * 4,
		t0 = os.clock(), spin = 9 + 6 * math.sin(a * 5),
	})
	return true
end

-- What GrassTouch needs from here. A blade shows its touch at once, whatever its chunk's turn to move is.
Cover.shownParts, Cover.shownCFrames = {}, {}
function Cover.startTouch()
	Cover.Touch.start({
		each = eachBladeNear, rings = Cover.Rings, clip = Cover.clip,
		ground = groundAt, folder = folder,
		impulse = Grass.impulse, bloom = Grass.bloom, sweep = Grass.sweep,
		blade = function(b)
			local ch = b.ch
			if not ch or not b.part then return end
			local l = LOD[ch.lod]
			setColor(b.part, bandColor(b, l))
			local ax, az = b.ax or ch.leanX or 0, b.az or ch.leanZ or 0
			applyHeight(b, Cover.heightNow(b, os.clock()))
			if b.flower and not b.fpart and not b.tH and not l.noFlowers then
				dressFlower(b)
				if b.fpart then b.fpart.Parent = folder end
			end
			pose(b, ax, az, 0, Cover.shownParts, Cover.shownCFrames, #Cover.shownParts)
			b.ax, b.az = ax, az
		end,
		dropFlower = function(b)
			if not b.fpart then return end
			giveFlower(b.fpart)
			b.fpart, b.bloom = nil, nil
		end,
		flush = function()
			flushPark()
			if #Cover.shownParts > 0 then
				workspace:BulkMoveTo(Cover.shownParts, Cover.shownCFrames, Enum.BulkMoveMode.FireCFrameChanged)
				table.clear(Cover.shownParts)
				table.clear(Cover.shownCFrames)
			end
			Cover.Rings.flush()
		end,
	})
end

-- Studio only, for measuring: High with the thinner far grass, or back. Also the attribute Lean on workspace.ClientGrass.
function Grass.lean(on)
	local ranges = if on then Cover.LEAN else Cover.MEADOW.High
	if QUALITY.High.Meadow == ranges then return end
	QUALITY.High.Meadow = ranges
	if started then clearAll() end
	Cover.refresh()
	planAt = 0
end

-- True while the meadow is the grass (GrassReactions swings more softly then).
function Grass.meadow()
	return Cover.meadow
end

-- Crops the grass within `radius` of `position` to stubble. It grows back by
-- itself (CFG.Cut). A few clippings fly, by quality level.
function Grass.cut(position, radius)
	if not started or typeof(position) ~= "Vector3" then return end
	radius = math.clamp(tonumber(radius) or 3, 0.5, 12)
	local now = os.clock()
	local C = CFG.Cut
	local bits = C.Clippings[level] or 0
	if Cover.meadow then
		Cover.Touch.mow(position, radius)
		return
	end
	if Cover.on then Carpet.dip(position.X, position.Z, radius, C.Delay + C.Regrow * 0.4) end
	eachBladeNear(position, radius, function(b, ch)
		if b.cutAt and now - b.cutAt < C.Delay then return end -- already stubble
		local fresh = b.cutAt == nil
		b.cutAt = now
		applyHeight(b, b.hShown * C.To * clearFactor(b))
		ch.settled = false
		if fresh then table.insert(cutList, { b = b, ch = ch }) end
		if bits > 0 and Cover.clip(b) then bits -= 1 end
	end)
end

-- Opens extra flower heads on the grass within `radius` for `seconds`.
function Grass.bloom(position, radius, seconds)
	if not started or typeof(position) ~= "Vector3" then return end
	radius = math.clamp(tonumber(radius) or 6, 1, 20)
	local left = CFG.Bloom.Max[level] or 0
	if left <= 0 then return end
	local now = os.clock()
	local untilT = now + math.clamp(tonumber(seconds) or 8, 1, 60)
	local colors = CFG.FlowerColors
	eachBladeNear(position, radius, function(b)
		-- every third blade, so the flowers spread over the ring instead of filling one side
		if left <= 0 or b.fpart or not b.part or (b.phase * 977) % 3 > 1 then return end
		left -= 1
		local f, size, seat, color = takeFlower(Theme.worldTone(colors[1 + math.floor(b.phase * 131) % #colors]), b.phase)
		setSize(f, size * 0.05)
		setColor(f, color, true)
		f.CFrame = CFrame.new(b.pos + Vector3.new(0, b.hShown, 0))
		f.Parent = folder
		b.fpart, b.bloom, b.seat, b.fsize = f, true, seat, size
		b.ax = nil -- pose the new flower head on the next step
		table.insert(bloomList, { b = b, t0 = now, untilT = untilT })
	end)
end

-- Keeps the grass short and sparse within `radius` (1..6 studs) of `position` until Grass.unclear(id):
-- shorter and thinner towards the centre with a soft rim. Returns an id. Used by AlchemyClient so a
-- flower is not hidden in tall grass. Works before Grass.start too (blades grown later read it).
-- flat: pressed to the ground, for what is lower than the grass.
function Grass.clear(position, radius, flat)
	if typeof(position) ~= "Vector3" then return nil end
	radius = math.clamp(tonumber(radius) or 3, 1, 6)
	clearNext += 1
	local c = { id = clearNext, x = position.X, y = position.Y, z = position.Z, r = radius, flat = flat == true, cells = {} }
	for cx = math.floor((c.x - radius) / CLEAR_CELL), math.floor((c.x + radius) / CLEAR_CELL) do
		for cz = math.floor((c.z - radius) / CLEAR_CELL), math.floor((c.z + radius) / CLEAR_CELL) do
			local k = clearCellKey(cx, cz)
			local list = clearGrid[k]
			if not list then
				list = {}
				clearGrid[k] = list
			end
			table.insert(list, c)
			table.insert(c.cells, k)
		end
	end
	clearById[c.id] = c
	clearVersion += 1
	if Carpet then Carpet.clear(c.id, c.x, c.z, radius, c.flat) end
	if started then
		local now = os.clock()
		-- wild flowers taken away here come back when their chunk is next dressed
		eachBladeNear(position, radius + CFG.FlowerQuiet, function(b, ch)
			if b.fpart and not b.bloom then
				giveFlower(b.fpart)
				b.fpart = nil
			end
			applyHeight(b, Cover.heightNow(b, now))
			ch.settled = false
		end)
	end
	return c.id
end

function Grass.unclear(id)
	local c = id and clearById[id]
	if not c then return end
	clearById[id] = nil
	for _, k in ipairs(c.cells) do
		local list = clearGrid[k]
		if list then
			local i = table.find(list, c)
			if i then table.remove(list, i) end
			if #list == 0 then clearGrid[k] = nil end
		end
	end
	clearVersion += 1
	if Carpet then Carpet.unclear(id) end
	if started then
		local now = os.clock()
		eachBladeNear(Vector3.new(c.x, c.y, c.z), c.r + 0.5, function(b, ch)
			applyHeight(b, Cover.heightNow(b, now))
			ch.settled = false
		end)
	end
end

-- Debug: would grass grow at (x, z)? topY is where the downward ray starts (in play: the player's
-- height + 120); by default just above the highest solid surface there, so a roof is judged as a
-- roof. Returns grows, reason ("grow" or why it is bare), the part hit and the ground position.
-- Works in Edit mode too (nothing streams out there), for whole-map audits.
function Grass.probe(x, z, topY)
	if not topY then
		local top = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -6000, 0), rayParams)
		if not top then return false, "nohit", nil, nil end
		topY = top.Position.Y + 5
	end
	local pos, _, _, _, why, inst = groundAt(x, z, topY)
	if pos then
		local hit = workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -600, 0), rayParams)
		return true, "grow", hit and hit.Instance, pos
	end
	return false, why, inst, nil
end

function Grass.stats()
	return lastStats
end

function Grass.config()
	return CFG, QUALITY
end

-- Bedrolls lie on the grass but rays pass through them, so the grass would grow through the blanket.
Cover.bedrolls = {}
Cover.wayNew = {} -- roads and paths waiting in Cover.late
-- The walked pieces of roads, and the plates that keep the paths in the woods clear, tell the meadow where people go.
function Cover.way(d)
	if d.ClassName ~= "Part" or not Cover.Look then return end
	local reach
	if d.Name == "NoGrass" then
		reach = 4
	elseif d.Name == "Walk" then
		local at = d.Parent
		at = at and at.Parent
		at = at and at.Parent
		if at and at.Name == "Roads" then reach = 12 end
	end
	if not reach then return end
	local cf, size = d.CFrame, d.Size
	local way, long, wide = cf.RightVector, size.X, size.Z
	if wide > long then way, long, wide = cf.LookVector, size.Z, size.X end
	local flat = math.max(math.sqrt(way.X * way.X + way.Z * way.Z), 1e-3)
	-- grass that stood here before its road came in is placed again
	if Cover.Look.addWay(cf.X, cf.Z, way.X / flat, way.Z / flat, long / 2, wide / 2, reach) then Cover.wayNew[d] = true table.insert(Cover.late, d) end
end

function Cover.bedroll(d)
	if not (string.find(d.Name, "Bedroll", 1, true) and d:IsA("BasePart")) then return end
	local at = d.Position
	local k = math.round(at.X) .. " " .. math.round(at.Z) -- streaming brings the same one in again
	if Cover.bedrolls[k] then return end
	Cover.bedrolls[k] = true
	Grass.clear(at, d.Size.X * 0.3)
end

function Grass.start()
	if started then return end
	started = true
	folder = workspace:FindFirstChild("ClientGrass") or Instance.new("Folder")
	folder.Name = "ClientGrass"
	folder.Parent = workspace
	rayParams.FilterDescendantsInstances = { folder }
	local deps = { groundAt = groundAt, lookAt = Cover.look, edgeDistance = edgeDistance, folder = folder, heldBy = Cover.heldBy }
	if Cover.carpet then Cover.carpet.setup(deps) end
	if Cover.Rings then Cover.Rings.setup(deps) end
	if Cover.Ground then Cover.Ground.start(rayParams) end
	loadSprigs()
	if Cover.Touch then Cover.startTouch() end -- it finds nothing to do while the meadow is not the grass
	Cover.readLook()
	table.insert(connections, Lighting:GetAttributeChangedSignal("MistAwe"):Connect(Cover.readLook))
	Grass.setQuality(autoQuality())
	Cover.refresh() -- setQuality does nothing when the level is already right
	folder:SetAttribute("Quality", autoQuality())
	if Biomes then Biomes.start() end

	-- characters never count as ground
	local function refreshFilter()
		local list = { folder }
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character then table.insert(list, plr.Character) end
		end
		for _, f in Cover.woods do table.insert(list, f) end
		rayParams.FilterDescendantsInstances = list
	end
	Cover.refreshFilter = refreshFilter
	refreshFilter()
	-- characters and other pushers are tracked by events; step() re-scans
	-- shortly after anything changes and on a slow safety interval
	local function soon()
		rescanAt = math.min(rescanAt or math.huge, os.clock() + 0.5)
	end
	local function watch(plr)
		table.insert(connections, plr.CharacterAdded:Connect(function()
			refreshFilter()
			soon()
		end))
		table.insert(connections, plr.CharacterRemoving:Connect(function()
			task.defer(refreshFilter)
			soon()
		end))
	end
	for _, plr in ipairs(Players:GetPlayers()) do watch(plr) end
	table.insert(connections, Players.PlayerAdded:Connect(watch))
	table.insert(connections, workspace.ChildAdded:Connect(soon))
	table.insert(connections, workspace.ChildRemoved:Connect(soon))
	table.insert(connections, CollectionService:GetInstanceAddedSignal("GrassPusher"):Connect(soon))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal("GrassPusher"):Connect(soon))
	rescanAt = os.clock()
	task.spawn(function()
		local map = workspace:WaitForChild("ElysiumMap", 30)
		if map and started then
			-- smooth: ok one listener on the map alone; it only looks at the kind and size and puts large pieces in a queue
			local function arrived(d: any)
				Cover.arrived(d)
				Cover.bedroll(d)
				Cover.way(d)
			end
			local arrivals = ReplicatedStorage:FindFirstChild("Arrivals") :: any -- one shared listener for the whole game, where it is installed
			table.insert(connections, if arrivals then require(arrivals).parts(30, map, arrived) else map.DescendantAdded:Connect(function(d) -- smooth: ok only where Arrivals is not installed
				if d:IsA("BasePart") then arrived(d) end
			end))
			for i, d in map:GetDescendants() do -- smooth: ok a rest every 2000
				if i % 2000 == 0 then
					task.wait()
					if not started then return end
				end
				Cover.bedroll(d)
				Cover.way(d)
			end
		end
	end)

	pcall(function()
		local settingsObj = UserSettings():GetService("UserGameSettings")
		table.insert(connections, settingsObj:GetPropertyChangedSignal("SavedQualityLevel"):Connect(function()
			Grass.setQuality(autoQuality())
		end))
	end)
	local plr = Players.LocalPlayer
	if plr then
		table.insert(connections, plr:GetAttributeChangedSignal("Quality"):Connect(function()
			Grass.setQuality(autoQuality())
		end))
	end

	RunService:BindToRenderStep("ElysiumGrass", Enum.RenderPriority.Camera.Value + 1, step)
end

function Grass.stop()
	if not started then return end
	started = false
	RunService:UnbindFromRenderStep("ElysiumGrass")
	for _, c in ipairs(connections) do c:Disconnect() end
	table.clear(connections)
	rescanAt = nil
	table.clear(impulses)
	table.clear(sweeps)
	table.clear(cutList)
	table.clear(bloomList)
	for _, c in ipairs(clippings) do c.part:Destroy() end
	table.clear(clippings)
	if moteEmitter then moteEmitter.Rate = 0 end
	if Cover.Touch then Cover.Touch.stop() end
	clearAll()
	if Biomes then Biomes.stop() end
end

return Grass
