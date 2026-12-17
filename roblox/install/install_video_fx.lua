-- Elysium: VideoFX installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[VideoFXInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.StrikeData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number and colour of the strike effects (sword wind, blood, cracks in walls and floors), read by StrikeFX.
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Range, Assets, Trail, Crescent, Wind, Contact, Blood, Crack, Debris.

local Theme = require((script.Parent :: Instance):WaitForChild("ElysiumTheme")) :: any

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
		Ring = 94117677791162, -- [fx_ring.png] the ring a thrust punches through the air
		Cracks = { 87050333700622, 85847696455494, 95200348093274 }, -- [crack_1.png, crack_2.png, crack_3.png]
		-- colourable stroke: white masks of the ink stroke's dark body and light rim, each tinted by Colors (0 = the baked two-value stroke above)
		InkBody = 108771891169122, -- [ink_body.png]
		InkRim = 137577353729268, -- [ink_rim.png]
	},

	-- Colours of the strike look. Change them here for everyone, per weapon in Weapons, or per character with the
	-- attributes named in Attributes (a Color3 on the character model: a skill, a curse, a faction can set them).
	-- Order: character attribute, then FxColor (rim only), then the weapon's entry, then the defaults.
	Colors = {
		Body = Theme.Color.Bg, -- the dark body of the stroke and crescent
		Rim = Theme.Color.Ink, -- the light edge, and the starburst, core frame, sparks, thrust ring and speed lines
		Weapons = {
			-- example: Katana = { Body = Theme.Color.Bg, Rim = Theme.Color.Gold },
		},
		Attributes = { Body = "StrikeBody", Rim = "StrikeRim" },
	},

	-- The weapon's own swing trail (made by the combat client on every swing) is restyled into the ink stroke,
	-- so the stroke is drawn exactly where each blade travels. Only when Assets.InkTrail is set.
	Trail = {
		LifeScale = 1.6, -- the stroke lingers this much longer than the combat client's trail
		KeepTint = 0.35, -- share of the combat client's colour mixed into the rim (a heavy's alarm tint stays readable), unless a colour is set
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
	Ribbon = {
		Enabled = true, -- false = the fitted crescent mesh and the weapon's own trail, as before
		Keys = 8, -- points along the swept path (Keys - 1 beams per layer)
		Segments = 6, -- Beam.Segments per beam (curve smoothness)
		Inner = 0, -- where the band starts along the blade (0 = trail base, 1 = tip): the whole blade cuts (critic Dec 17)
		Outer = 1.12, -- where it ends: just past the tip (the air pushed)
		Taper = { 0.02, 0.75 }, -- band width share at the tail and at the head (the head is where the blade is); 0.75 keeps the opponent readable through a heavy (critic)
		TaperCurve = 0.7,
		Rim = 0.16, -- share of the band drawn as the rim along its outer edge
		RimZ = 0.05, -- studs the rim is drawn toward the camera over the body
		Alpha = { 0.15, 0 }, -- starting transparency, light to heavy
		Linger = { 0.18, 0.3 }, -- seconds it stays after the blade stops, light to heavy
		Grow = { 1.04, 1.12 }, -- outward spread from the blade's turning point while it dissolves
		Drift = { 0.3, 1.2 }, -- studs it drifts along the swing's facing while it dissolves
		WidthAxis = "Y", -- the attachment axis a Beam's width runs along (FaceCamera off): Y, seen in Studio Dec 17 (Z left the rim floating beside the band)
		Textures = { Body = 0, Rim = 0 }, -- optional ink grain across the band (0 = flat colour)
		Pool = 8, -- ribbons kept ready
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
		Thrust = 0.55, -- a path whose chord is this share of its length or more is a thrust: a straight gust instead
		Grass = { 0.5, 1 }, -- strength of the grass laid flat along the wind's path
		Max = { [0] = 2, 3, 6, 10 }, -- live crescents/ribbons by quality level (level 0 still draws every swing's ribbon: the gameplay read)
		-- level 0 (gameplay-critical hit marker only): one flat card, for heavies and finishers alone
		Level0MinStrength = 0.6,
		-- a thin fog strand along the trailing edge: gone on dark ground, the silhouette on snow, sand and gold
		Rim = { Color = Theme.Color.Fog, Alpha = 0.55, Behind = 0.06, Width = 0.08 },
		Level0Material = Enum.Material.SmoothPlastic,
	},

	-- Where a hit lands: a small stack of short layers (the Archived recipe), at the blade's tip, thrown along
	-- the blade's travel. Layers without an uploaded image are skipped. Count tables are by quality level.
	Contact = {
		Kinds = { light = 0.3, sprint = 0.55, air = 0.55, heavy = 0.8, skill = 0.8, finisher = 1 }, -- strength; other kinds draw no contact
		Slots = 6, -- hits drawn at once (round robin)
		Reach = 1.1, -- studs from the hit limb's centre toward the blade tip
		Remember = 0.35, -- seconds a finished swing still counts as the one that landed
		Layers = {
			Starburst = { Asset = "Starburst", Flipbook = true, Life = { 0.12, 0.12 }, Speed = { 0, 0 }, Spread = 0, Size = { 2.2, 2.6 }, Heavy = 1.5, Alpha = { 0, 0.2 }, Count = { [0] = 1, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1.5, Spin = true },
			Core = { Asset = "Core", Life = { 0.034, 0.034 }, Speed = { 0, 0 }, Spread = 0, Size = { 3.6, 3.6 }, Heavy = 1.4, Alpha = { 0, 0 }, Count = { [0] = 1, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 2, Spin = true },
			Sparks = { Asset = "Spark", Life = { 0.08, 0.12 }, Speed = { 8, 14 }, Spread = 35, Drag = 8, Acceleration = Vector3.zero, Velocity = true, Size = { 0.15, 0 }, Heavy = 1.2, Alpha = { 0, 0.3 }, Count = { [0] = 2, 3, 6, 8 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1 }, -- flat short slivers that stay within a body width: a flash, not debris (critic)
			Splatter = { Asset = "Splatter", Flipbook = true, Blood = true, Life = { 0.18, 0.22 }, Speed = { 2, 4 }, Spread = 25, Size = { 0.9, 1.3 }, Heavy = 1.25, Alpha = { 0.1, 0.3 }, Count = { [0] = 0, 1, 1, 1 }, Color = Theme.Color.Blood:Lerp(Theme.Color.Bg, 0.35), ZOffset = 1, Spin = true },
			Dust = { Asset = "Dust", Life = { 0.45, 0.7 }, Speed = { 3, 6 }, Spread = 60, Drag = 4, Size = { 0.8, 2.4 }, Heavy = 1.3, Alpha = { 0.5, 1 }, Count = { [0] = 0, 0, 2, 3 }, Color = Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.6), LightInfluence = 1 },
			Ring = { Asset = "Ring", Thrust = true, Facing = true, Life = { 0.18, 0.18 }, Speed = { 1, 1 }, Spread = 0, Size = { 0.4, 3 }, Heavy = 1.3, Alpha = { 0, 1 }, Count = { [0] = 0, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1 },
			-- a finisher's dust column, rising from the ground under the one who fell
			Column = { Asset = "Dust", Ground = true, Finisher = true, Life = { 0.9, 1.4 }, Speed = { 8, 14 }, Spread = 18, Drag = 2.5, Size = { 1.5, 5 }, Heavy = 1, Alpha = { 0.2, 1 }, Count = { [0] = 0, 0, 6, 10 }, Color = Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.45), LightInfluence = 1 },
		},
		-- the body that was hit flashes wine for an instant (Highlight; the engine allows 31 at once)
		Flash = { Color = Theme.Color.WineSoft, Alpha = 0.6, In = 0.08, Out = 0.12, Max = { [0] = 2, 4, 6, 8 } },
		-- heavies and finishers: ink speed lines shoot along the ground under the striker
		Lines = { From = 0.75, Count = { [0] = 0, 3, 5, 6 }, Length = { 2, 4 }, Width = { 0.04, 0.08 }, Thick = 0.02, Side = 1.6, Start = { -1, 1 }, Travel = 5, Seconds = 0.25, Lift = 0.03, Down = 7, Tint = "Rim", Color = Theme.Color.Ink },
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
		Splat = { Size = { 0.35, 0.8 }, Thick = 0.03, Darken = 0.75, Stay = 6, Fade = 2 },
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
		Rays = { 6, 9 },
		Length = { 1.4, 3.2 }, -- studs per crack ray
		Bends = 3, -- segments per ray
		Width = { 0.07, 0.15 },
		Thick = 0.04,
		Lift = 0.02, -- studs off the surface
		Darken = 0.3, -- crack colour: the surface's own, this bright
		Dent = 0.9, -- diameter of the dark centre (studs)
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
		Size = { 0.15, 0.4 },
		Speed = { 8, 16 },
		Life = 1.1,
		Dust = { Count = 3, Size = { 1.2, 2.6 }, Life = 0.6, Alpha = 0.45, Color = Theme.Color.Fog, TowardFog = 0.3 }, -- dust = the surface colour lightened toward fog
	},
}

return StrikeData
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeFX', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the look of strikes (client): the ink stroke each blade draws (its own swing trail, restyled), the crescent that flies off
-- the real arc, the contact stack where a hit lands, blood thrown by a hit, cracks where a body is driven into a wall or the floor.
-- Dependencies: StrikeData, ObjectPool, LimbData, GrassSystem (optional, wind lays the grass); the combat client's swing trails (SwingTrail) and CombatRemote "Hit".
-- Public: StrikeFX.start(), .stop(), .stats(), .crack(position, normal, colour?, material?), .blood(target, attacker, region?, kind). Asset ids and numbers: StrikeData.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CFG = require(ReplicatedStorage:WaitForChild("StrikeData"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local LimbData = require(ReplicatedStorage:WaitForChild("LimbData")) :: any

local WIND, BLOOD, CRACK, DEBRIS = CFG.Wind, CFG.Blood, CFG.Crack, CFG.Debris
local ASSETS, TRAIL, CRES, CONTACT, COLORS, RIB = CFG.Assets, CFG.Trail, CFG.Crescent, CFG.Contact, CFG.Colors, CFG.Ribbon
local UP = Vector3.yAxis
local TAU = math.pi * 2

local StrikeFX = {}

type Effect = { step: (now: number, dt: number) -> boolean, done: () -> () }
type Sampling = { trail: Trail, a0: Attachment, a1: Attachment, tips: { Vector3 }, bases: { Vector3 }, body: Model?, life: number, colours: Colours, ribbon: Ribbon? }
type Ribbon = { body: { Beam }, rim: { Beam }, inner: { Attachment }, outer: { Attachment }, edge: { Attachment } }
type Swing = { tip: Vector3, dir: Vector3?, thrust: boolean, at: number }
type Colours = { body: Color3, rim: Color3 }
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

-- The strike colours of a body: its own attributes, then FxColor (rim), then its weapon's entry, then the defaults.
-- combatTint is the combat client's swing colour (a heavy's alarm), mixed into a default rim only.
local function coloursOf(body: Model?, combatTint: Color3?): Colours
	local weapon = body and body:GetAttribute("Weapon")
	local own = if type(weapon) == "string" then COLORS.Weapons[weapon] else nil
	local rim = colourAttr(body, COLORS.Attributes.Rim) or colourAttr(body, "FxColor") or (own and own.Rim)
	if not rim then
		rim = if combatTint then COLORS.Rim:Lerp(combatTint, TRAIL.KeepTint) else COLORS.Rim
	end
	return {
		body = colourAttr(body, COLORS.Attributes.Body) or (own and own.Body) or COLORS.Body,
		rim = rim :: Color3,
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

-- The swing the blade is making (or just made): where its tip is, which way it travels, and whether it is a thrust.
local function swingOf(body: Model?): Swing?
	if not body then return nil end
	for _, s in sampling do
		local tips = s.tips
		if s.body == body and #tips >= 2 then
			local arc = 0
			for i = 2, #tips do arc += (tips[i] - tips[i - 1]).Magnitude end
			local travel = tips[#tips] - tips[#tips - 1]
			local chord = (tips[#tips] - tips[1]).Magnitude
			return {
				tip = tips[#tips],
				dir = if travel.Magnitude > 1e-3 then travel.Unit else nil,
				thrust = arc > 1e-3 and chord / arc >= WIND.Thrust,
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
	local thrust = chord / arc >= WIND.Thrust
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

local function newBeam(a0: Attachment, a1: Attachment, texture: number, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = false
	beam.LightInfluence = 0
	beam.LightEmission = 0
	beam.Segments = RIB.Segments
	local id = assetId(texture)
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
		local made: Ribbon = { body = {}, rim = {}, inner = {}, outer = {}, edge = {} }
		for k = 1, RIB.Keys do
			for _, list in { made.inner, made.outer, made.edge } do
				local a = Instance.new("Attachment")
				a.Parent = parent
				list[k] = a
			end
		end
		for k = 1, RIB.Keys - 1 do
			made.body[k] = newBeam(made.inner[k], made.inner[k + 1], RIB.Textures.Body, parent)
			made.rim[k] = newBeam(made.edge[k], made.edge[k + 1], RIB.Textures.Rim, parent)
			made.rim[k].ZOffset = RIB.RimZ
		end
		ribbon = made
	end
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
	w = w.Unit
	if RIB.WidthAxis == "Y" then return CFrame.fromMatrix(at, x, w, x:Cross(w)) end
	return CFrame.fromMatrix(at, x, w:Cross(x), w)
end

-- Lays the ribbon on the swept path. u: 0 while live, then 0..1 while it dissolves; centre/shift spread and drift it.
local function layRibbon(ribbon: Ribbon, tips: { Vector3 }, bases: { Vector3 }, strength: number, colours: Colours, u: number, centre: Vector3?, shift: Vector3)
	if #tips < 2 then return end
	-- few samples (a fast swing, a slow frame rate): use them as they are, so the curves bend through the blade's
	-- real positions instead of along straight chords between them
	local keys = math.min(#tips, RIB.Keys)
	local tipsK, basesK = tips, bases
	if #tips > RIB.Keys then tipsK, basesK = resamplePairs(tips, bases, keys) end
	local grow = 1 + (lerp(RIB.Grow[1], RIB.Grow[2], strength) - 1) * u
	local mids: { Vector3 }, blades: { Vector3 }, widths: { number } = {}, {}, {}
	for k = 1, keys do
		local base, tip = basesK[k], tipsK[k]
		if centre then
			base = centre + (base - centre) * grow
			tip = centre + (tip - centre) * grow
		end
		local blade = tip - base
		local a = base + blade * RIB.Inner + shift
		local b = base + blade * RIB.Outer + shift
		local s = (k - 1) / (keys - 1)
		local taper = lerp(RIB.Taper[1], RIB.Taper[2], s ^ RIB.TaperCurve)
		mids[k] = b + (a - b) * (taper / 2) -- the band hugs the outer edge; the tail is thin there
		blades[k] = blade
		widths[k] = (b - a).Magnitude * taper
	end
	local alpha = lerp(RIB.Alpha[1], RIB.Alpha[2], strength)
	local rimShare = RIB.Rim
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
			ribbon.edge[k].WorldCFrame = frame + out * sign * (w / 2 - w * rimShare / 2)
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
		-- dissolve: the tail goes first
		local f0 = math.clamp(u * 1.6 - s0 * 0.6, 0, 1) ^ 1.2
		local f1 = math.clamp(u * 1.6 - s1 * 0.6, 0, 1) ^ 1.2
		local t = NumberSequence.new(alpha + (1 - alpha) * f0, alpha + (1 - alpha) * f1)
		for _, beam in { body, rim } do
			beam.CurveSize0, beam.CurveSize1 = c0, c1
			beam.Transparency = t
		end
		body.Width0, body.Width1 = widths[k], widths[k + 1]
		rim.Width0, rim.Width1 = widths[k] * rimShare, widths[k + 1] * rimShare
		body.Color = ColorSequence.new(colours.body)
		rim.Color = ColorSequence.new(colours.rim)
		body.Enabled = true
		rim.Enabled = level() > 0
	end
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
	local seconds = lerp(RIB.Linger[1], RIB.Linger[2], strength)
	local drift = lerp(RIB.Drift[1], RIB.Drift[2], strength)
	local t0 = os.clock()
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
	local thrust = #tips >= 2 and arc > 1e-3 and (tips[#tips] - tips[1]).Magnitude / arc >= WIND.Thrust
	if #tips < 3 or arc < WIND.MinArc or thrust then
		giveRibbon(ribbon)
		emitShape(s)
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
	sampling[trail] = { trail = trail, a0 = a0, a1 = a1, tips = {}, bases = {}, body = body, life = life, colours = colours, ribbon = ribbon }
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
		emitWind(s)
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
local function splat(hit: RaycastResult, size: number)
	local cap = BLOOD.MaxSplats[level()] or 0
	if cap <= 0 then return end
	while #splats >= cap do
		local old = table.remove(splats, 1)
		if old then give(old.part) end
	end
	local S = BLOOD.Splat
	local part = take(discPool, BLOOD.Color:Lerp(Color3.new(0, 0, 0), 1 - S.Darken), Enum.Material.SmoothPlastic, 0.05)
	local d = lerp(S.Size[1], S.Size[2], math.clamp(size / BLOOD.Size[2], 0, 1))
	local u = across(hit.Normal)
	part.Size = Vector3.new(S.Thick, d, d * (0.7 + math.random() * 0.5))
	part.CFrame = CFrame.fromMatrix(hit.Position + hit.Normal * (S.Thick / 2 + 0.005), hit.Normal, u)
	table.insert(splats, { part = part, born = os.clock() })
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
local function chips(position: Vector3, normal: Vector3, colour: Color3, material: Enum.Material)
	local q = level()
	local count = DEBRIS.Count[q] or 0
	local gravity = workspace.Gravity * 0.8
	for _ = 1, count do
		local size = pick(DEBRIS.Size)
		local chip = take(blockPool, colour, material, 0)
		chip.Size = Vector3.new(size, size * 0.7, size * 0.9)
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
	if q < 2 then return end
	for _ = 1, D.Count do
		-- toward fog, but never darker than the surface (a dark halo reads as soot)
		local toward = colour:Lerp(D.Color, D.TowardFog)
		local tint = Color3.new(math.max(colour.R, toward.R), math.max(colour.G, toward.G), math.max(colour.B, toward.B))
		local puff = take(ballPool, tint, Enum.Material.SmoothPlastic, D.Alpha)
		local size = pick(D.Size)
		local drift = (normal + Vector3.new(math.random() - 0.5, math.random() * 0.4, math.random() - 0.5)).Unit * 2.2
		local t0 = os.clock()
		run({
			step = function(now: number): boolean
				local u = (now - t0) / D.Life
				if u >= 1 then return false end
				local d = size * (0.5 + u)
				puff.Size = Vector3.new(d, d, d)
				puff.CFrame = CFrame.new(position + normal * 0.4 + drift * u)
				puff.Transparency = D.Alpha + (1 - D.Alpha) * u
				return true
			end,
			done = function() give(puff) end,
		})
	end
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
	if #images > 0 then
		decalCrack(images[math.random(#images)], position, normal, u, v, base) -- the image carries its own dark; tinted by the surface
		if level() > 0 then chips(position, normal, base, material or Enum.Material.Slate) end
		return
	end
	local parts: { Part } = {}
	local reach: { number } = {} -- each piece's share of the way out, for drawing the crack outward
	local dent = take(discPool, dark, Enum.Material.SmoothPlastic, 0)
	dent.Size = Vector3.new(CRACK.Thick, CRACK.Dent, CRACK.Dent)
	dent.CFrame = CFrame.fromMatrix(position + normal * CRACK.Lift, normal, u)
	table.insert(parts, dent)
	table.insert(reach, 0)
	local rays = math.random(CRACK.Rays[1], CRACK.Rays[2])
	for r = 1, rays do
		local angle = (r - 1 + math.random() * 0.6) / rays * TAU
		local dir = u * math.cos(angle) + v * math.sin(angle)
		local length = pick(CRACK.Length)
		local at = position
		local width = pick(CRACK.Width)
		for b = 1, CRACK.Bends do
			local bend = math.rad((math.random() * 2 - 1) * 28)
			dir = (dir * math.cos(bend) + normal:Cross(dir) * math.sin(bend)).Unit
			local seg = length / CRACK.Bends
			local nextAt = at + dir * seg
			local w = width * (1 - (b - 1) / CRACK.Bends * 0.7)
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
local function slotAt(index: number): Slot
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

local function emitterFor(slot: Slot, layer: string, spec: any): ParticleEmitter?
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
	if spec.Facing then e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular end
	if spec.Flipbook then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = if spec.Ground then slot.ground else slot.hit
	slot.emitters[layer] = e
	return e
end

-- The body that was hit flashes wine for an instant.
local function flash(target: Model)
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
	light.FillColor = F.Color
	light.FillTransparency = 1
	light.Adornee = target
	light.Parent = fxFolder()
	local t0 = os.clock()
	run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= F.In + F.Out or not target.Parent then return false end
			local a = if t < F.In then t / F.In else 1 - (t - F.In) / F.Out
			light.FillTransparency = 1 - (1 - F.Alpha) * a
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

-- Where a hit lands: at the blade's tip, thrown along the blade's travel (else along the line between the two bodies).
local function contact(target: Model, attacker: Model?, region: string?, kind: string)
	local strength = CONTACT.Kinds[kind]
	if not strength then return end
	local host = hostOf(target, region)
	if not host then return end
	local q = level()
	local swing = swingOf(attacker)
	local colours = coloursOf(attacker)
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local line = if from then (host.Position - from.Position) else host.CFrame.LookVector
	local blow = if swing and swing.dir then swing.dir elseif line.Magnitude > 1e-3 then line.Unit else UP
	local position = host.Position - blow * 0.6
	if swing then
		local reach = swing.tip - host.Position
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
	local bleeds = (BLOOD.Drops[kind] or 0) > 0
	local thrust = swing ~= nil and swing.thrust
	for layer, spec in CONTACT.Layers do
		local count = spec.Count[q] or 0
		local wanted = count > 0
			and (not spec.Blood or bleeds)
			and (not spec.Thrust or thrust)
			and (not spec.Finisher or finisher)
		local e = if wanted then emitterFor(slot, layer, spec) else nil
		if e and spec.Tint == "Rim" then e.Color = ColorSequence.new(colours.rim) end
		if e then
			local k = lerp(1, spec.Heavy, strength)
			e.Size = NumberSequence.new(spec.Size[1] * k, spec.Size[2] * k)
			e:Emit(math.max(1, math.floor(count * (0.5 + 0.5 * strength) + 0.5)))
		end
	end
	flash(target)
	if attacker then speedLines(attacker, strength, colours.rim) end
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
	contact(target, by, where, kind)
	StrikeFX.blood(target, by, where, kind)
	if finisher == true or (reaction and CRACK.Reactions[reaction]) then
		watchThrow(target, by, if finisher == true then "knockdown" else reaction)
	end
end

---------------------------------------------------------------------------
-- The one loop: runs only while something is alive
---------------------------------------------------------------------------
local function step(dt: number)
	local now = os.clock()
	for trail, s in sampling do
		if not trail.Parent then
			dropSampling(trail)
		elseif #s.tips < 60 then
			table.insert(s.tips, s.a1.WorldPosition)
			table.insert(s.bases, s.a0.WorldPosition)
			local ribbon = s.ribbon
			if ribbon then hideTrail(trail) end
			if ribbon and #s.tips >= 2 then
				layRibbon(ribbon, s.tips, s.bases, strengthOf(s.life), s.colours, 0, nil, Vector3.zero)
			end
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

function StrikeFX.stats(): { effects: number, wind: number, drops: number, splats: number, cracks: number }
	return { effects = #effects, wind = windAlive, drops = dropsAlive, splats = #splats, cracks = #cracks }
end

return StrikeFX
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.StrikeClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: starts the strike effects on this client: sword wind off swings, blood from hits, cracks where bodies are driven into walls and floors.
-- Dependencies: ReplicatedStorage.StrikeFX (reads the Quality attribute itself, so no setting hook is needed here).
-- Public: none. Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "StrikeClient".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StrikeFX = require(ReplicatedStorage:WaitForChild("StrikeFX"))

StrikeFX.start()
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.LootMarks', class = 'LocalScript', source = [=[
--!strict
-- Purpose: marks loot sacks near you: an outline on the nearest one in reach and, over the nearest few, how many items each holds.
-- Dependencies: LootConfig (Marks, Tag), ElysiumUI (design system); sacks carry the attributes Items and Death (LootService).
-- Public: none. Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "LootMarks".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CFG = require(ReplicatedStorage:WaitForChild("LootConfig"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))

local MARKS = CFG.Marks
local player = Players.LocalPlayer

-- one Highlight for the whole game (Roblox draws few at once), moved to the sack that matters
local outline = Instance.new("Highlight")
outline.Name = "LootOutline"
outline.DepthMode = Enum.HighlightDepthMode.Occluded
outline.FillTransparency = MARKS.OutlineFill
outline.OutlineTransparency = 0
outline.Enabled = false
outline.Parent = player:WaitForChild("PlayerGui")

-- count badges: a fixed few, reused
type Badge = { gui: BillboardGui, label: TextLabel }
local badges: { Badge } = {}
for i = 1, MARKS.MaxCounts do
	local gui = Instance.new("BillboardGui")
	gui.Name = "LootCount" .. i
	gui.Size = UDim2.fromOffset(44, 22)
	gui.StudsOffsetWorldSpace = Vector3.new(0, MARKS.BadgeHeight, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = MARKS.CountRange
	gui.Enabled = false
	local label = UI.text("Caption", "", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = UI.Color.Ink,
		BackgroundColor3 = UI.Color.HudPlate,
		BackgroundTransparency = UI.Alpha.HudPlate,
		Parent = gui,
	}) :: TextLabel
	UI.stroke(label, UI.Color.Rule)
	gui.Parent = player:WaitForChild("PlayerGui")
	badges[i] = { gui = gui, label = label }
end

type Near = { model: Model, d: number }
local near: { Near } = {}
local byDistance = function(a: Near, b: Near): boolean return a.d < b.d end

local function refresh()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	table.clear(near)
	if root then
		local here = root.Position
		for _, bag in CollectionService:GetTagged(CFG.Tag) do
			local sack = bag:IsA("Model") and bag.PrimaryPart
			if sack and bag:IsDescendantOf(workspace) then
				local d = (sack.Position - here).Magnitude
				if d <= MARKS.CountRange then table.insert(near, { model = bag :: Model, d = d }) end
			end
		end
		table.sort(near, byDistance)
	end
	local first = near[1]
	if first and first.d <= MARKS.OutlineRange then
		local death = first.model:GetAttribute("Death") == true
		outline.OutlineColor = if death then MARKS.DeathOutline else MARKS.Outline
		outline.FillColor = outline.OutlineColor
		outline.Adornee = first.model
		outline.Enabled = true
	else
		outline.Enabled = false
		outline.Adornee = nil :: any
	end
	for i, badge in badges do
		local entry = near[i]
		local count = entry and entry.model:GetAttribute("Items")
		if entry and typeof(count) == "number" and count > 0 then
			badge.gui.Adornee = entry.model.PrimaryPart :: any
			badge.label.Text = "×" .. tostring(count)
			badge.gui.Enabled = true
		else
			badge.gui.Enabled = false
			badge.gui.Adornee = nil :: any
		end
	end
end

-- a few times a second is enough to follow a walk; nothing runs per frame
local since = 0
RunService.Heartbeat:Connect(function(dt: number)
	since += dt
	if since < MARKS.Seconds then return end
	since = 0
	refresh()
end)
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
UI.Color.Poise = UI.Color.Stamina
UI.Color.Resolve = UI.Color.Mana
]=], [=[
UI.Color.Poise = UI.Color.Stamina
-- Blood (effects): wine-soft darkened halfway toward bg. In Elysium blood is the colour of Vessina's
-- wine, dark and close, never bright red (VFX master prompt, Blood family).
UI.Color.Blood = UI.Color.WineSoft:Lerp(UI.Color.Bg, 0.45)
UI.Color.Resolve = UI.Color.Mana
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.LootConfig', hunks = { { [=[
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Reach, Seconds, MaxEntries, MaxBags, MergeRadius, RateLimit, Look, Prompt, Remote, Folder, Tag.

]=], [=[
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Reach, Seconds, MaxEntries, MaxBags, MergeRadius, RateLimit, Look, Prompt, Marks, Remote, Folder, Tag.

]=] }, { [=[

	-- the bag model: a tied sack in four anchored parts, no collision, no shadow.
]=], [=[

	-- what marks a sack for players near it (LootMarks, client): an outline on the nearest one in reach,
	-- and how many items it holds over each of the nearest few. Seconds = how often the nearest are found.
	Marks = {
		OutlineRange = 24, CountRange = 40, MaxCounts = 6, Seconds = 0.2,
		Outline = Theme.Color.Ink, DeathOutline = Theme.Color.Wine, OutlineFill = 0.88,
		BadgeHeight = 2.6, -- studs over the sack's top
	},

	-- the bag model: a tied sack in four anchored parts, no collision, no shadow.
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.LootService', hunks = { { [=[
	local prompt = bag.model.PrimaryPart and bag.model.PrimaryPart:FindFirstChild("LootPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		local n = 0
		for _, s in ipairs(bag.items) do n += s.count end
		prompt.ObjectText = ("%s's %s (%d)"):format(bag.ownerName, bag.kind == "Death" and "pouch" or "bag", n)
]=], [=[
	local prompt = bag.model.PrimaryPart and bag.model.PrimaryPart:FindFirstChild("LootPrompt")
	local n = 0
	for _, s in ipairs(bag.items) do n += s.count end
	-- the count clients show over the sack from further away than the prompt (LootMarks)
	bag.model:SetAttribute("Items", n)
	bag.model:SetAttribute("Death", bag.kind == "Death")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.ObjectText = ("%s's %s (%d)"):format(bag.ownerName, bag.kind == "Death" and "pouch" or "bag", n)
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
local backup = ServerStorage:FindFirstChild("VideoFXInstallBackup") or Instance.new("Folder")
backup.Name = "VideoFXInstallBackup"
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
local rv = ServerStorage:FindFirstChild("VideoFXInstallReport") or Instance.new("StringValue")
rv.Name = "VideoFXInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[VideoFXInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

