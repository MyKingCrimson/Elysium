-- 12_after_the_look.lua: the repairs after the first look at the sea in the game (Dec 31). Built by tools/repairs.py. Edit mode, after 11; safe to run again.
-- 1 the scripts (air near black, haze behind the shapes, lamp light on the water) 2 cliff, hide and tower stone in large quiet pictures 3 the core's hall
-- 4 the Spine's lamps 5 wider pools of lamp light 6 the great fire 7 the pools of the Falls' Isle. Undo: the backup taken before the turn.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local SOURCES = {
	Below = [==[-- Purpose: the places and the light of the sea under the continent (static data).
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
		Height = -1560, -- the plane of the stars
		Tile = 2000, Reach = 2, -- one mesh covers this square; so many squares in each direction
		TeethEvery = 1400, TeethReach = 4, TeethChance = 0.45, -- hanging rock: one in each square of this size, where chance allows
		KeepFree = 1100, -- none this near an island's middle
		Cold = Color3.fromRGB(150, 190, 215), Warm = Color3.fromRGB(255, 190, 120), Rock = Color3.fromRGB(16, 21, 24),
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
]==],
	BelowAir = [==[--!strict
-- Purpose: what lies between the eye and a place under the continent: pale haze behind each great shape, broken lamp light on black water, the Falls far off.
-- Dependencies: ReplicatedStorage.Below (.Air). Client only; Beams with the engine's own soft pictures, all out of fixed pools, nothing uploaded.
-- Public: BelowAir.show(core: boolean) a few times a second (chooses), BelowAir.frame() every frame (moves at most 16 strips), BelowAir.hide().
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Below = require(RS:WaitForChild("Below")) :: any
local AIR = Below.Air

type Veil = { beams: { Beam }, foot: { Attachment }, head: { Attachment }, thick: number }
type Strip = { beam: Beam, near: Attachment, far: Attachment, lamp: Vector3?, wide: number }

local BelowAir = {}
local FLAT = Vector3.new(1, 0, 1)
local holder: Part? = nil
local veils: { Veil } = {}
local strips: { Strip } = {}
local lamps: { [PointLight]: boolean } = {}
local watching: { RBXScriptConnection } = {}
local heat: { Vector3 } = {} -- places where the core's fire meets the water and can be seen
local heatAt = 0

local function level(): number
	local q = Players.LocalPlayer:GetAttribute("Quality")
	return if type(q) == "number" then math.clamp(math.floor(q), 0, 3) else 3
end

local function place(): Part
	local p = holder
	if p and p.Parent then return p end
	local new = Instance.new("Part")
	new.Name, new.Anchored, new.Transparency, new.Size = "BelowAir", true, 1, Vector3.one
	new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow = false, false, false, false
	new.CFrame = CFrame.new(0, Below.Sea, 0)
	new.Parent = workspace
	holder = new
	table.clear(veils)
	table.clear(strips)
	return new
end

local function pair(): (Beam, Attachment, Attachment)
	local home = place()
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Parent, b.Parent = home, home
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera, beam.LightInfluence, beam.CurveSize0, beam.CurveSize1 = true, 0, 0, 0
	beam.Enabled = false
	beam.Parent = home
	return beam, a, b
end

-- a veil: a few soft puffs inside each other. Its brightest part lies at the water, half of it under it; so it thins out to the sides and the top without an edge
local function veil(i: number): Veil
	local v = veils[i]
	if not v then
		v = { beams = {}, foot = {}, head = {}, thick = -1 }
		for k = 1, AIR.Layers do
			local beam, a, b = pair()
			beam.Segments, beam.Brightness = 12, AIR.Bright
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = AIR.Puff, Enum.TextureMode.Stretch, 0.97, 0
			v.beams[k], v.foot[k], v.head[k] = beam, a, b
		end
		veils[i] = v
	end
	return v
end

-- sink and rise: how far it goes on under its foot and over its top, in parts of its height
local function draw(v: Veil, at: Vector3, wide: number, tall: number, colour: Color3, thick: number, sink: number, rise: number)
	local layers = math.min(AIR.Layers, 1 + level())
	for k, beam in v.beams do
		beam.Enabled = k <= layers and thick > 0.004
		if beam.Enabled then
			local w = wide * 1.7 * (1 - (k - 1) / AIR.Layers * 0.85)
			beam.Width0, beam.Width1 = w, w
			beam.Color = ColorSequence.new(colour)
			v.foot[k].WorldPosition, v.head[k].WorldPosition = at - Vector3.new(0, tall * sink, 0), at + Vector3.new(0, tall * (1 + rise - (k - 1) * 0.06), 0)
		end
	end
	if math.abs(v.thick - thick) > 0.004 then
		v.thick = thick
		local a = 1 - (1 - thick) ^ (AIR.Layers / layers) -- as thick with fewer layers
		local fade = NumberSequence.new(1 - a) -- even all along: far off the engine only draws a beam's two ends, clear ends would take the veil away
		for _, beam in v.beams do beam.Transparency = fade end
	end
end

local function off(v: Veil)
	for _, beam in v.beams do beam.Enabled = false end
end

-- lamp light on water: not a line but short bright pieces, closer together near the middle
local function broken(seed: number): NumberSequence
	local r = Random.new(seed)
	local keys = { NumberSequenceKeypoint.new(0, 1) }
	for i = 1, 17 do
		local t = i / 18
		local body = math.sin(t * math.pi) ^ 0.7
		local lit = if i % 2 == 0 then body * r:NextNumber(0.45, 0.8) else body * r:NextNumber(0, 0.12)
		keys[#keys + 1] = NumberSequenceKeypoint.new(t + r:NextNumber(-0.015, 0.015), 1 - lit)
	end
	keys[#keys + 1] = NumberSequenceKeypoint.new(1, 1)
	return NumberSequence.new(keys)
end

local function strip(i: number): Strip
	local s = strips[i]
	if not s then
		local beam, a, b = pair()
		beam.Segments, beam.LightEmission, beam.Transparency, beam.Brightness = 40, 1, broken(i * 977), 3
		beam.Texture, beam.TextureMode, beam.TextureSpeed = AIR.Glint, Enum.TextureMode.Wrap, 0 -- each repeat is one glint, lying across
		s = { beam = beam, near = a, far = b, lamp = nil, wide = 1 }
		strips[i] = s
	end
	return s
end

local function watch()
	if #watching > 0 then return end
	local all = workspace:FindFirstChild("Below")
	if not all then return end
	local function add(d: Instance)
		if d:IsA("PointLight") and (d.Name == "Lamp" or d.Name == "Fire") then lamps[d] = true end
	end
	for _, d in all:GetDescendants() do add(d) end
	watching[1] = all.DescendantAdded:Connect(add)
	watching[2] = all.DescendantRemoving:Connect(function(d) lamps[d :: any] = nil end)
end

local function seeHeat(eye: Vector3)
	if os.clock() < heatAt then return end
	heatAt = os.clock() + 1.5
	table.clear(heat)
	local hall = workspace.Below:FindFirstChild("Below_" .. Below.Core.Island)
	if not hall then return end
	local only = RaycastParams.new()
	only.FilterType, only.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { hall }
	local middle = AIR.Core.Middle :: Vector3
	local from = Vector3.new(eye.X, Below.Core.Sea + 40, eye.Z)
	local to = (middle - from) * FLAT
	if to.Magnitude < 1500 then return end
	for i = -6, 6 do
		local dir = CFrame.Angles(0, math.rad(i * 5.5), 0):VectorToWorldSpace(to.Unit)
		local hit = workspace:Raycast(from, dir * 5000 + Vector3.new(0, 90, 0), only)
		if hit and string.find(hit.Instance.Name, "core_fire", 1, true) then table.insert(heat, hit.Position) end
	end
end

local function choose(eye: Vector3, core: boolean)
	local sea = if core then Below.Core.Sea else Below.Sea
	local most = AIR.Strips[level() + 1]
	local list: { { at: Vector3, d: number, colour: Color3, wide: number } } = {}
	if core then
		seeHeat(eye)
		for _, p in heat do list[#list + 1] = { at = p, d = 0, colour = AIR.Core.Glint, wide = 16 } end
	else
		watch()
		for lamp in lamps do
			local part = lamp.Parent
			if part and part:IsA("BasePart") then
				local p = part.Position
				local d = ((p - eye) * FLAT).Magnitude
				if d > 25 and d < AIR.StripFar and p.Y > sea and p.Y < sea + 170 then
					list[#list + 1] = { at = p, d = d / lamp.Range, colour = lamp.Color, wide = 0.6 + lamp.Range * 0.035 }
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	for i = 1, math.max(#strips, math.min(most, #list)) do
		local s = strip(i)
		local l = if i <= most then list[i] else nil
		s.lamp = l and l.at or nil
		if l then
			s.wide = l.wide
			s.beam.Color = ColorSequence.new(if core then l.colour else l.colour:Lerp(AIR.Amber, 0.8))
		end
		s.beam.Enabled = l ~= nil
	end
end

function BelowAir.frame()
	local camera = workspace.CurrentCamera
	if not camera or #strips == 0 then return end
	local eye = camera.CFrame.Position
	local sea = if eye.Y < Below.Core.Top then Below.Core.Sea else Below.Sea
	local high = eye.Y - sea
	if high < 1 then high = 1 end
	for _, s in strips do
		local lamp = s.lamp
		if lamp then
			local to = (eye - lamp) * FLAT
			local far = to.Magnitude
			local up = math.max(lamp.Y - sea, 2)
			-- where a still mirror would show the lamp; the waves pull it out both ways, most of all towards the eye
			local mirror = up / (up + high)
			local a, b = math.clamp(mirror - 0.28, 0.01, 0.9), math.clamp(mirror + 0.32, 0.06, 0.97)
			local foot = Vector3.new(lamp.X, sea + 0.55, lamp.Z)
			s.far.WorldPosition, s.near.WorldPosition = foot + to * a, foot + to * b
			local depth = 1 + far * 0.004
			local w = s.wide * depth * 2
			s.beam.Width1, s.beam.Width0, s.beam.TextureLength = w, w * 1.25, w * 0.23 -- Width0 is the end at the eye
		end
	end
end

function BelowAir.show(core: boolean)
	local camera = workspace.CurrentCamera
	if not camera then return end
	place()
	local eye = camera.CFrame.Position
	local n = 0
	for _, h in AIR.Haze do
		if (h.core == true) == core then
			local to = (h.at - eye) * FLAT
			local d = to.Magnitude
			if d < h.far then
				n += 1
				-- it stands behind the shape as seen from here, and goes when one walks into it
				local thick = h.thick * math.clamp((d - h.wide * 0.18) / (h.wide * 0.25), 0, 1) * math.clamp((h.far - d) / 400, 0, 1)
				local at = h.at + (if d > 1 then to.Unit else Vector3.xAxis) * h.behind
				draw(veil(n), at, h.wide, h.tall, h.colour or AIR.Colour, thick, 1.4, 0.4)
			end
		end
	end
	local falls = AIR.Falls
	if not core and falls then
		local to = (falls.At - eye) * FLAT
		local d = to.Magnitude
		if d < falls.Far and d > 700 then
			-- farther than the mist lets one see: drawn nearer and smaller, so that it stands at the right place in the view
			local k = math.min(1, falls.Drawn / d)
			local at = Vector3.new(eye.X, eye.Y + (Below.Sea - eye.Y) * k, eye.Z) + to * k
			n += 1
			draw(veil(n), at, falls.Wide * k, (Below.Roof.Height - Below.Sea) * k * 1.7, falls.Colour, falls.Thick, 0.2, 0.2) -- past the roof: a veil fades towards its top
			n += 1
			draw(veil(n), at, falls.Wide * 4 * k, 190 * k, falls.Colour, falls.Thick * 0.8, 1.4, 0.4)
		end
	end
	for i = n + 1, #veils do off(veils[i]) end
	choose(eye, core)
end

function BelowAir.hide()
	for _, c in watching do c:Disconnect() end
	table.clear(watching)
	table.clear(lamps)
	table.clear(heat)
	table.clear(veils)
	table.clear(strips)
	if holder then holder:Destroy() holder = nil end
end

return BelowAir
]==],
	BelowClient = [==[-- Purpose: under the continent it is dark: no sky, no weather, no open sea; the lamps carry the picture.
-- Dependencies: ReplicatedStorage.Below, BelowRoof and BelowAir (optional: the roof of stars; haze and lamp light on the water), Sea (optional), HorizonRing (optional), CraftClient's cave light (attribute InCave).
-- Public: none; the player attribute "UnderSea" is true while the camera is below Below.Top.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Below = require(RS:WaitForChild("Below"))
local player = Players.LocalPlayer
local LOOK = Below.Look -- or the light of the core's hall
local roofModule = RS:FindFirstChild("BelowRoof")
local okRoof, Roof = pcall(function() return roofModule and require(roofModule) end)
if not okRoof then Roof = nil end
local airModule = RS:FindFirstChild("BelowAir")
local okAir, Air = pcall(function() return airModule and require(airModule) end)
if not okAir then Air = nil end

local under = false
local was: { [string]: any } = {}
local hidden: { { any } } = {}

-- the open sea has no height in its questions: below the ground it covers nothing
local sea = RS:FindFirstChild("Sea")
if sea then
	local ok, Sea = pcall(require, sea)
	if ok and type(Sea) == "table" and type(Sea.covers) == "function" and not table.isfrozen(Sea) then
		local covers = Sea.covers
		Sea.covers = function(...)
			return not under and covers(...)
		end
	end
end

local function ring(): any
	local m = RS:FindFirstChild("HorizonRing", true)
	local ok, r = pcall(function() return m and require(m) end)
	return ok and r or nil
end

local function hide(inst: Instance?, key: string, value: any)
	if not inst then return end
	table.insert(hidden, { inst, key, (inst :: any)[key] })
	local _ = pcall(function() (inst :: any)[key] = value end)
end

local function look()
	Lighting.Ambient, Lighting.OutdoorAmbient = LOOK.Ambient, LOOK.Ambient
	Lighting.Brightness, Lighting.ExposureCompensation = 0, LOOK.Exposure
	Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0, LOOK.Shine
	Lighting.ClockTime = 0
	-- without a sun the Atmosphere is black: down here plain fog of one colour is the mist
	hide(Lighting:FindFirstChildOfClass("Atmosphere"), "Parent", nil)
	for _, e in Lighting:GetChildren() do -- the day's contrast crushes the few dark tones there are down here
		if e:IsA("ColorCorrectionEffect") and e.Contrast > 0 then hide(e, "Contrast", 0) end
	end
	Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = 0, LOOK.FogEnd, LOOK.Mist
end

-- a ring of plain walls where the fog is whole, a lid over the stars and a floor where the water is not loaded any more:
-- they take the fog's colour, so no sky and no far ground shows behind it
local curtain: Folder? = nil
local hung = Vector3.zero
local function hang(at: Vector3?)
	if not at or not LOOK.Curtain then
		if curtain then curtain:Destroy() curtain = nil end
		return
	end
	local fresh = curtain == nil
	if not fresh and ((at - hung) * Vector3.new(1, 0, 1)).Magnitude < 60 then return end
	hung = at
	local folder = curtain or Instance.new("Folder")
	-- no part may be longer than 2,048: as many walls, in as many rows, as the distance asks for
	local n = math.max(12, math.ceil(math.pi / math.atan(1000 / LOOK.Curtain)))
	local rows = math.ceil((LOOK.Lid - LOOK.Floor + 100) / 2000)
	local tall = (LOOK.Lid - LOOK.Floor + 100) / rows
	for i = 1, n do
		for row = 1, rows do
			local name = `{i},{row}`
			local wall = folder:FindFirstChild(name) :: Part?
			if not wall then
				local w = Instance.new("Part")
				w.Name, w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = name, true, false, false, false, false
				w.Material, w.Color = Enum.Material.SmoothPlastic, Color3.new(0, 0, 0)
				w.Size = Vector3.new(2 * LOOK.Curtain * math.tan(math.pi / n) + 4, tall, 2)
				w.Parent = folder
				wall = w
			end
			(wall :: Part).CFrame = CFrame.new(at.X, LOOK.Floor - 50 + (row - 0.5) * tall, at.Z) * CFrame.Angles(0, i * 2 * math.pi / n, 0) * CFrame.new(0, 0, -LOOK.Curtain)
		end
	end
	local function sheet(name: string, size: number, x: number, y: number, z: number, colour: Color3, thick: number)
		local p = folder:FindFirstChild(name) :: Part?
		if not p then
			local q = Instance.new("Part")
			q.Name, q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = name, true, false, false, false, false
			q.Material, q.Color, q.Size = Enum.Material.SmoothPlastic, colour, Vector3.new(size, thick, size)
			q.Parent = folder
			p = q
		end
		(p :: Part).CFrame = CFrame.new(at.X + x, y, at.Z + z)
	end
	local wide = math.ceil(LOOK.Curtain / 2048)
	for i = -wide, wide - 1 do
		for j = -wide, wide - 1 do sheet(`lid{i},{j}`, 2048, i * 2048 + 1024, LOOK.Lid - 5, j * 2048 + 1024, Color3.new(0, 0, 0), 2) end
	end
	for i = -4, LOOK.Far and 3 or -5 do
		for j = -4, 3 do
			local x, z = i * 1024 + 512, j * 1024 + 512
			-- near by it lies deep, under the bed of the water that is there; far off just under the surface
			sheet(`floor{i},{j}`, 1024, x, LOOK.Floor - (if math.sqrt(x * x + z * z) > 1400 then 66 else 120), z, LOOK.Far, 120)
		end
	end
	folder.Name, folder.Parent = "BelowCurtain", workspace
	curtain = folder
end

-- what the weather of the day keeps in the workspace; a change of the quality level builds it anew, so it is looked for again and again
local SKY = { "ClientClouds", "ClientMist", "ClientMistSheets", "ClientWeather" }
local function sky()
	for _, name in SKY do hide(workspace:FindFirstChild(name), "Parent", nil) end
end

local function waters()
	local terrain = workspace.Terrain
	terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = LOOK.Water, 0.1, 0.5
	terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.12, 6
end

local function enter()
	under = true
	player:SetAttribute("UnderSea", true)
	if player:GetAttribute("InCave") == nil then
		was.cave = true
		player:SetAttribute("InCave", true) -- the cave light, the weather's rest and the hidden sea are there already
	end
	local terrain = workspace.Terrain
	was.water = { terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize, terrain.WaterWaveSpeed }
	was.fog = { Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor }
	waters()
	hide(terrain:FindFirstChildOfClass("Clouds"), "Enabled", false)
	sky()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	hide(gui and gui:FindFirstChild(Below.SkyGui), "Enabled", false)
	local far = ring()
	if far then pcall(far.stop) was.ring = far end
	task.defer(look) -- after the cave light has been set
end

local function leave()
	under = false
	if Roof then Roof.hide() end
	if Air then Air.hide() end
	hang(nil)
	if was.fog then Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = was.fog[1], was.fog[2], was.fog[3] end
	player:SetAttribute("UnderSea", nil)
	for i = #hidden, 1, -1 do
		local h = hidden[i]
		pcall(function() h[1][h[2]] = h[3] end)
	end
	table.clear(hidden)
	if was.water then
		local terrain, w = workspace.Terrain, was.water
		terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize, terrain.WaterWaveSpeed = w[1], w[2], w[3], w[4], w[5]
	end
	if was.ring then pcall(was.ring.start) end
	if was.cave then player:SetAttribute("InCave", nil) end
	table.clear(was)
end

if Air then
	game:GetService("RunService").PreRender:Connect(function() if under then Air.frame() end end)
end

while task.wait(0.25) do -- four looks a second, no work between them
	local camera = workspace.CurrentCamera
	local down = camera ~= nil and camera.CFrame.Position.Y < Below.Top
	local core = down and camera.CFrame.Position.Y < Below.Core.Top
	local want = core and Below.Core.Look or Below.Look
	if want ~= LOOK then
		LOOK = want
		hang(nil)
		if under and down then look() waters() end
		if core and Roof then Roof.hide() end
	end
	if down ~= under then
		if down then enter() else leave() end
	elseif under and (Lighting.Brightness ~= 0 or Lighting:FindFirstChildOfClass("Atmosphere")) then
		look() -- something wrote the light of the day again
	end
	if under then sky() end
	if under and camera then hang(camera.CFrame.Position) end
	if under and Roof and camera and not core then Roof.show(camera.CFrame.Position) end -- works only when the camera enters another square
	if under and Air and camera then Air.show(core) end
end
]==],
}
local CS = game:GetService("CollectionService")
local lib, home = ServerStorage.BelowLibrary, workspace.Below
local pieces, plates = lib.Pieces, lib.Surfaces
local MARK = "BelowAfterLook" -- what this script added; taken out first when it runs again
for _, d in CS:GetTagged(MARK) do d.Parent = nil end
local function added(d: Instance) CS:AddTag(d, MARK) end
local function plain(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
end

-- 1 scripts
RS.Below.Source = SOURCES.Below
local air = RS:FindFirstChild("BelowAir") or Instance.new("ModuleScript")
air.Name, air.Source, air.Parent = "BelowAir", SOURCES.BelowAir, RS
game:GetService("StarterPlayer").StarterPlayerScripts.BelowClient.Source = SOURCES.BelowClient
log("scripts written")

-- 2 pictures laid by the world's own measure, not by the shape's: larger, and turned from tile to tile
local MS = game:GetService("MaterialService")
local LARGE = { cliff_big = { "BelowCliff", 150, Enum.MaterialPattern.Organic }, hide_big = { "BelowHide", 260, Enum.MaterialPattern.Organic }, tower_big = { "BelowTower", 44, Enum.MaterialPattern.Regular } }
for surface, l in LARGE do
	local from = plates[surface]:FindFirstChildOfClass("SurfaceAppearance")
	local v = MS:FindFirstChild(l[1]) or Instance.new("MaterialVariant")
	v.Name, v.BaseMaterial, v.StudsPerTile, v.MaterialPattern = l[1], Enum.Material.Slate, l[2], l[3]
	v.ColorMap, v.NormalMap = from.ColorMap, from.NormalMap
	v.Parent = MS
	log(("%s: %g studs a tile, asked %g"):format(l[1], v.StudsPerTile, l[2]))
end
local function wear(p: MeshPart, variant: string, colour: Color3?)
	local a = p:FindFirstChildOfClass("SurfaceAppearance")
	if a then a.Parent = nil end
	p.TextureID, p.Material, p.MaterialVariant, p.Color = "", Enum.Material.Slate, variant, colour or Color3.new(1, 1, 1)
end
local function tint(p: MeshPart, colour: Color3)
	local a = p:FindFirstChildOfClass("SurfaceAppearance")
	if a then a.Color = colour end
end
local RULES = { -- island, pattern of the part's name, what happens
	{ "RopeHarbour", "^rope%-harbour%.Basalt.*__rock$", function(p) wear(p, "BelowCliff", Color3.fromRGB(225, 232, 238)) end },
	{ "RopeHarbour", "^rope%-harbour%.BasaltBack__palette$", function(p) wear(p, "BelowCliff", Color3.fromRGB(225, 232, 238)) end },
	{ "RopeHarbour", "^rope%-harbour%.SlipRock__rock$", function(p) wear(p, "BelowCliff", Color3.fromRGB(225, 232, 238)) end },
	{ "Spine", "^spine%.Face.*__rock$", function(p) wear(p, "BelowCliff") end },
	{ "Spine", "__run$", function(p) tint(p, Color3.fromRGB(104, 109, 110)) end },
	{ "Spine", "__dung$", function(p) tint(p, Color3.fromRGB(120, 122, 118)) end },
	{ "HalfwayRock", "^Tower__tower$", function(p) wear(p, "BelowTower") end },
	{ "CoreHall", "__holder$", function(p) wear(p, "BelowHide", Color3.fromRGB(176, 182, 186)) end },
	{ "CoreHall", "__core_fire$", function(p) -- deeper, so that the veins show and nothing burns out to white
		local a = p:FindFirstChildOfClass("SurfaceAppearance")
		if a then a.EmissiveTint, a.EmissiveStrength = Color3.fromRGB(255, 122, 50), 0.95 end
	end },
	{ "CoreHall", "^FarWater$", function(p) p.Color, p.Reflectance = Color3.fromRGB(5, 5, 6), 0.05 end },
	{ "CoreHall", "^SeaFloor$", function(p) p.Color = Color3.fromRGB(4, 4, 5) end },
}
for _, r in RULES do
	local n = 0
	for _, p in home["Below_" .. r[1]]:GetDescendants() do
		if p:IsA("BasePart") and string.find(p.Name, r[2]) then r[3](p) n += 1 end
	end
	log(("%s %s: %d"):format(r[1], r[2], n))
end

-- a new part of a piece, laid on a part of the same piece that stands in the world already
local function lay(placed: BasePart, was: BasePart, new: BasePart): BasePart
	local scale = placed.Size.X / was.Size.X
	local function grown(c: CFrame) return c - c.Position + c.Position * scale end
	local q = new:Clone()
	q.Size = new.Size * scale
	q.CFrame = placed.CFrame * grown(was.CFrame):ToObjectSpace(grown(new.CFrame))
	plain(q)
	q.Parent = placed.Parent
	added(q)
	return q
end

-- 3 the hall: lids for the eyes, a second crust before the fire
local lids, crusts = 0, 0
for _, p in home.Below_CoreHall:GetDescendants() do
	if p:IsA("MeshPart") then
		local k = string.match(p.Name, "^Eye(%d)__oldeye$")
		local i = string.match(p.Name, "^core%-hall%.Heat(%d)__core_fire$")
		if k then
			wear(lay(p, pieces["Eye" .. k][p.Name], pieces["Lid" .. k]["Lid" .. k .. "__hide_big"]) :: MeshPart, "BelowHide", Color3.fromRGB(176, 182, 186))
			lids += 1
		elseif i and pieces:FindFirstChild("Inner" .. i) then
			local q = lay(p, pieces["core-hall.Heat" .. i][p.Name], pieces["Inner" .. i]["Inner" .. i .. "__flow"]) :: MeshPart
			q.TextureID, q.Material, q.Color = "", Enum.Material.Slate, Color3.fromRGB(20, 12, 9)
			crusts += 1
		end
	end
end
log(("%d lids (5 wanted), %d pieces of the second crust (10 wanted)"):format(lids, crusts))

-- 4 the Spine: a lamp at the mooring and one where each part of the climb ends, so that the way up can be read from the water
local post, lamp = {}, {}
for _, p in home.Below_LampField:GetDescendants() do
	if p:IsA("BasePart") then
		if string.find(p.Name, "^LampPost__") then post[#post + 1] = p elseif string.find(p.Name, "^HangingLamp__") then lamp[#lamp + 1] = p end
	end
end
local foot = CFrame.new(3600 + 24.8, -3000 + 2, -3000 + 49.6) -- where that post stands
for _, at in { { -8431, -2995, 2106, 0 }, { -8480, -2914, 1722, 1.6 }, { -8461, -2835, 1982, 3.1 }, { -8452, -2733.5, 1752, 1.6 }, { -8474, -2700, 1532, 0 }, { -8508, -2601, 1690, 3.1 }, { -8530, -2545, 1910, 0 } } do
	local v = Vector3.new(at[1], at[2], at[3])
	local down = RaycastParams.new()
	down.FilterType, down.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { home.Below_Spine }
	local hit = workspace:Raycast(v + Vector3.new(0, 5, 0), Vector3.new(0, -14, 0), down)
	local to = CFrame.new(hit and hit.Position or v) * CFrame.Angles(0, at[4], 0)
	for _, list in { post, lamp } do
		for _, p in list do
			local q = p:Clone()
			q.CFrame = to * foot:ToObjectSpace(p.CFrame)
			plain(q)
			local l = q:FindFirstChildOfClass("PointLight")
			if l then l.Range, l.Brightness, l.Shadows = 52, 2.2, false end
			q.Parent = home.Below_Spine
			added(q)
		end
	end
end
log(("the Spine: %d posts, %d lamp parts each"):format(#post, #lamp))

-- 5 the lamps that are there light a wider pool; none is new and none throws more shadow than before
local WIDER = { "Tether", "LampField", "BellColumn", "Upright", "GiantsTools", "PaleBanks", "DriftLine", "FallsIsle", "HearthSpur" }
local n = 0
for _, name in WIDER do
	for _, l in home["Below_" .. name]:GetDescendants() do
		if l:IsA("PointLight") and l.Name == "Lamp" then
			local before = l:GetAttribute("RangeBefore") or l.Range
			l:SetAttribute("RangeBefore", before)
			l.Range, l.Brightness = math.min(before * 1.7, 60), 2
			n += 1
		end
	end
end
log(n .. " lamps light wider")

-- 6 fire: flames out of the engine's own pictures
local function flames(p: BasePart, size: number, rate: number, sparks: boolean)
	local f = Instance.new("ParticleEmitter")
	f.Name, f.Texture = "Flames", "rbxasset://textures/particles/fire_main.dds"
	f.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 176, 92)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 112, 36)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 30, 8)) })
	f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.6), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, size * 0.15) })
	f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.35), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) })
	f.Lifetime, f.Rate, f.Speed = NumberRange.new(0.6, 1.2), rate, NumberRange.new(size * 0.9, size * 1.6)
	f.SpreadAngle, f.RotSpeed, f.Rotation = Vector2.new(9, 9), NumberRange.new(-60, 60), NumberRange.new(0, 360)
	f.LightEmission, f.LightInfluence, f.EmissionDirection = 0.8, 0, Enum.NormalId.Top
	f.Parent = p
	added(f)
	if sparks then
		local s = Instance.new("ParticleEmitter")
		s.Name, s.Texture = "Sparks", "rbxasset://textures/particles/sparkles_main.dds"
		s.Color, s.Size = ColorSequence.new(Color3.fromRGB(255, 140, 56)), NumberSequence.new(0.35, 0.1)
		s.Lifetime, s.Rate, s.Speed, s.SpreadAngle = NumberRange.new(1.6, 3.2), 9, NumberRange.new(9, 17), Vector2.new(16, 16)
		s.Acceleration, s.Drag, s.LightEmission, s.LightInfluence, s.EmissionDirection = Vector3.new(1.5, 2, 0), 0.6, 1, 0, Enum.NormalId.Top
		s.Parent = p
		added(s)
	end
end
local hearth = Instance.new("Part") -- the bed of embers in the ring of stones
hearth.Name, hearth.Shape, hearth.Material, hearth.Color = "GreatFire", Enum.PartType.Cylinder, Enum.Material.Neon, Color3.fromRGB(150, 52, 20)
plain(hearth)
hearth.Size, hearth.CFrame = Vector3.new(0.5, 9.5, 9.5), CFrame.new(-5990, -3000 + 14.75, 4046) * CFrame.Angles(0, 0, math.rad(90))
hearth.Parent = home.Below_HearthSpur
added(hearth)
local seat = Instance.new("Part") -- upright, so that the flames rise
seat.Name, seat.Transparency, seat.Size, seat.CFrame = "GreatFireSeat", 1, Vector3.new(6, 0.5, 6), CFrame.new(-5990, -3000 + 15.6, 4046)
plain(seat)
seat.Parent = home.Below_HearthSpur
added(seat)
flames(seat, 9, 30, true)
local high = Instance.new("Attachment")
high.Position = Vector3.new(0, 26, 0)
high.Parent = seat
local glow = Instance.new("PointLight") -- the cave over the fire
glow.Name, glow.Color, glow.Range, glow.Brightness, glow.Shadows = "FireGlow", Color3.fromRGB(255, 150, 80), 60, 3, false
glow.Parent = high
for _, l in home.Below_HearthSpur:GetDescendants() do
	if l:IsA("PointLight") and l.Name == "Fire" then l.Range, l.Brightness, l.Color = 60, 4, Color3.fromRGB(255, 140, 64) end
end
local small = 0
for _, p in home:GetDescendants() do
	if p:IsA("BasePart") and p.Name == "ShoreFire__Glow" then flames(p, 2.2, 12, false) small += 1 end
end
log(("the great fire burns, %d shore fires have flames"):format(small))

-- 7 the pools: a film of water over lip and front, threads that run over, steam on every third
local wet, steam = 0, 0
for _, p in home.Below_FallsIsle:GetDescendants() do
	local k = p:IsA("MeshPart") and string.match(p.Name, "^Basin(%d)__sinter$")
	if k then
		local was, own = pieces["Basin" .. k][p.Name], pieces["Basin" .. k]
		local film, run = lay(p, was, own["Basin" .. k .. "__wet"]), lay(p, was, own["Basin" .. k .. "__run"])
		film.Material, film.Color, film.Transparency, film.Reflectance = Enum.Material.SmoothPlastic, Color3.fromRGB(26, 32, 31), 0.42, 0.1
		run.Material, run.Color, run.Transparency, run.Reflectance = Enum.Material.SmoothPlastic, Color3.fromRGB(116, 146, 148), 0.5, 0.05
		wet += 1
		if wet % 3 == 0 then
			local s = Instance.new("ParticleEmitter")
			s.Name, s.Texture, s.Color = "Steam", "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(Color3.fromRGB(70, 88, 94))
			s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 19) })
			s.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(1, 1) })
			s.Lifetime, s.Rate, s.Speed, s.SpreadAngle = NumberRange.new(5, 8), 1.4, NumberRange.new(1, 2.4), Vector2.new(20, 20)
			s.RotSpeed, s.Rotation, s.LightInfluence, s.EmissionDirection = NumberRange.new(-8, 8), NumberRange.new(0, 360), 0, Enum.NormalId.Top
			s.Parent = film
			added(s)
			steam += 1
		end
	end
end
log(("%d pools wet, %d steam"):format(wet, steam))
return done("AfterLook")
