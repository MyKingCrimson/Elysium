-- Elysium: AshRoof installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[AshRoofInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.AshRoof', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how far under the roof of ash this screen is (0 open sky, 1 pitch black); the sky's own scripts read it, AshRoofView draws it.
-- Dependencies: none (the sea's table and its config are handed in, so that it runs outside Studio too).
-- Public: Config; gloom, sky, light (0..1: the day sinks before the edge, then the sky closes, then the light goes); dim() = share of daylight gone; measure(Sea, SeaConfig, eye), closed(), dark(colour), left(), behindWall(origin, direction), rim(SeaConfig, x, z); written / take() (the sky wrote its light in this frame).
local AshRoof = {}

local Config = {
	Switch = "AshRoof", -- Lighting attribute for tests: unset = by place, a number 0..1 = that share everywhere, 0 = off
	BankSwitch = "AshBank", -- Lighting attribute for tests: false = the bank is not seen from far off, whatever Wall.FromFar says
	Gloom = { From = 600, Full = -100, Light = 0.75, Sky = 0.3, Sea = 1 }, -- studs outside the edge where the day starts to sink, and where it has; shares of the light and the sky it takes, and how grey it makes the sea
	Sky = { From = 0.1, Full = 0.6 }, -- weight of the Sunless Sea at the eye between which the sky closes
	Light = { From = 0.45, Full = 0.9 }, -- and the light goes; SeaConfig.Dark wins, so that water and air turn together
	Closed = 0.35, -- above this share suns, moon, stars, flares and lightning are gone
	Air = { Density = 0.22, Haze = 0 }, -- the air under it: thin, so that a fire is seen from far away, and black
	Wall = { -- the bank of ash seen from outside. It stands so far inside that the sky over a ship has closed before she meets it
		Inside = 824, Height = 1700, Foot = -40, Panels = 26, -- studs inside the edge, how high, how deep, how many pieces
		Fade = { { 0, 0 }, { 0.38, 0 }, { 0.48, 0.1 }, { 0.62, 0.5 }, { 0.8, 0.86 }, { 1, 1 } }, -- how clear it is from its foot up to its top
		Haze = 0.05, -- how much of the air's colour lies over it
		Edge = { 0.08, 0.45 }, -- a piece seen from its side goes out between these (sine of the angle it is seen under)
		Far = { 900, 2600, 0.25 }, -- studs between which it sinks into the haze, and what is left of it where the great cloud (AshStain) cannot be painted; with it nothing is left, for the cloud stands there already
		Gone = 0.7, -- how closed the sky is when nothing of it is left
		See = 7000, -- and from where on it is not drawn
		FromFar = true, -- false: it is only seen from Near studs on, so never from Siren's End
		Near = 1300,
		Tall = { 700, 1500, 0.3, 32 }, -- studs between which it sinks low on the horizon, what is left of its height, in how many steps
	},
	Billow = { -- clouds of ash along its top (pictures the game has): width, height of the middle, studs before the bank, share of the air's colour, opacity, from which quality
		Aspect = 0.5,
		Rows = { { Wide = 3000, High = 700, Out = 120, Haze = 0.06, Seen = 0.6, Least = 0 }, { Wide = 3600, High = 980, Out = 60, Haze = 0.12, Seen = 0.42, Least = 1 } },
	},
	Dome = { -- the closed sky, which goes with the eye
		Reach = 4200, Sides = 24, Foot = -600,
		Rim = 520, -- studs above the eye: under this line daylight can still come in from the open side
		Soft = 0.45, -- share of that row over which the sky's edge fades down into it
		Ahead = 900, -- how far that way the edge is looked for
		Step = 6, -- studs the eye moves before the dome follows
	},
	Hang = { -- ash that hangs over that daylight and tears its upper edge (the same pictures, upside down); where less light is left it hangs lower
		Count = { 10, 14, 18, 18 }, -- by quality level
		Reach = 3900, Wide = 2500, Aspect = 0.5, Low = 60, High = 500, Uneven = 110, Seen = 0.95, Turn = 180,
		Lit = { 0.1, 0.32 }, -- how much of the open day lies on it: where no gap is left, and what a full gap adds
		Sky = { 0.3, 0.75 }, -- how closed the sky is while it comes
	},
	Fall = { -- flakes of ash round the eye, seen where light falls on them
		Rate = { 10, 22, 40, 60 }, -- a second, by quality level
		Box = Vector3.new(70, 1, 70), Above = 20, Ahead = 14, Life = { 6, 9 }, Speed = { 2, 4 }, Size = { 0.1, 0.26 }, Wind = 0.12, Spin = 60, From = 0.25,
		Picture = "rbxasset://textures/particles/smoke_main.dds",
	},
	Glint = { -- thin amber lights on the wave crests round a lantern
		Count = { 10, 18, 30, 44 }, -- by quality level
		Reach = 60, Every = 1, -- studs round a lantern; seconds between looks for lanterns
		Life = { 0.45, 0.95 }, Tries = 4, Least = 0.05, -- spots looked at before one is taken, the least shine worth drawing
		Long = { 1.6, 4.2 }, Thin = 0.14, Lift = 0.08, Slope = 1.5, Births = 2, -- studs over which the water's slope is taken; new ones a frame, each asks the sea a few times
		Sharp = 14, Broad = 0.25, -- how narrow the path towards the eye is, what shines beside it
		From = 0.35, -- share of the light gone from which they show
		Ships = "ClientShips", Lantern = "Lantern", Ship = 400, -- the ships' folder, the name of every lantern's attachment, studs within which a ship is searched for them
	},
	Tones = 16, -- steps from day to black in the painted far land
	Hz = 10, -- colours and the strip of daylight, times a second
}
AshRoof.Config = Config
AshRoof.gloom, AshRoof.sky, AshRoof.light = 0, 0, 0
AshRoof.written = false

local BLACK = Color3.new(0, 0, 0)

local function smooth(a: number, b: number, v: number): number
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Weight of the Sunless Sea at a spot, from its circle alone (the eye's own weight comes from the sea's map).
local function circle(seaConfig: any, x: number, z: number): number
	local s = seaConfig.Sunless
	return 1 - smooth(s.inner, s.outer, math.sqrt((x - s.x) ^ 2 + (z - s.z) ^ 2))
end

-- Both shares for the eye. `forced` = the test switch. Only the upper sea lies under this roof.
function AshRoof.measure(Sea: any, seaConfig: any, eye: Vector3, forced: number?)
	if forced then
		local share = math.clamp(forced, 0, 1)
		AshRoof.gloom, AshRoof.sky, AshRoof.light = share, share, share
		return
	end
	AshRoof.gloom, AshRoof.sky, AshRoof.light = 0, 0, 0
	local s = seaConfig.Sunless
	local flat = (eye.X - s.x) ^ 2 + (eye.Z - s.z) ^ 2
	if flat > s.rim ^ 2 or (Sea.at and Sea.at(eye.Y) ~= Sea) then
		return
	end
	local weight = Sea.place(eye.X, eye.Z).weights[AshRoof.index]
	local dark = seaConfig.Dark or Config.Light
	local G = Config.Gloom
	AshRoof.gloom = 1 - smooth(s.outer + G.Full, s.outer + G.From, math.sqrt(flat))
	AshRoof.sky = math.max(smooth(Config.Sky.From, Config.Sky.Full, weight), AshRoof.gloom * G.Sky)
	AshRoof.light = smooth(dark.From, dark.Full, weight)
end
AshRoof.index = 0 -- of the Sunless Sea among the sea's regions, set by AshRoofView

-- How far the sky has closed at a spot near the eye.
function AshRoof.rim(seaConfig: any, x: number, z: number): number
	return smooth(Config.Sky.From, Config.Sky.Full, circle(seaConfig, x, z))
end

-- How much of the daylight is gone: the long dusk before the edge, then the dark.
function AshRoof.dim(): number
	return 1 - (1 - AshRoof.light) * (1 - AshRoof.gloom * Config.Gloom.Light)
end

-- How grey the sea is under the coming ash, 0..1 (for SeaRender).
function AshRoof.grey(): number
	return AshRoof.gloom * Config.Gloom.Sea
end

function AshRoof.closed(): boolean
	return AshRoof.sky > Config.Closed
end

-- What is left of a colour painted far away (land, haze).
function AshRoof.dark(colour: Color3): Color3
	-- in steps, because the far land is painted anew for every new colour
	local share = math.floor(AshRoof.sky * Config.Tones + 0.5) / Config.Tones
	return if share > 0 then colour:Lerp(BLACK, share) else colour
end

-- What is left of something seen against the sky (clouds, mist), 0..1.
function AshRoof.left(): number
	return 1 - AshRoof.sky
end

-- What a lantern at l gives back to an eye at e from water at p with the normal n: a thin path towards the eye, and a little everywhere.
function AshRoof.glint(p: Vector3, n: Vector3, l: Vector3, e: Vector3): number
	local G = Config.Glint
	local toLamp, toEye = l - p, e - p
	local far = toLamp.Magnitude
	if far >= G.Reach or far < 0.01 then return 0 end
	local a = toLamp / far
	local face = n:Dot(a)
	if face <= 0 then return 0 end
	local half = (a + toEye.Unit).Unit
	return (math.max(n:Dot(half), 0) ^ G.Sharp + G.Broad * face) * (1 - (far / G.Reach) ^ 2) ^ 2
end

-- True once for every frame in which the sky wrote its light; only then may it be darkened, or it would sink frame by frame.
function AshRoof.take(): boolean
	local was = AshRoof.written
	AshRoof.written = false
	return was
end

-- Does the wall of ash stand before this piece of sky? Worked out, because it meets no ray.
AshRoof.stain = nil :: ((Vector3, Vector3) -> boolean)? -- the great cloud seen from afar, set by AshStainView
AshRoof.wall = nil :: { x: number, z: number, r: number, top: number }?
function AshRoof.behindWall(origin: Vector3, direction: Vector3): boolean
	local stain = AshRoof.stain
	if stain and stain(origin, direction) then return true end
	local w = AshRoof.wall
	if not w then return false end
	local x, z, dx, dz = origin.X - w.x, origin.Z - w.z, direction.X, direction.Z
	local a, c = dx * dx + dz * dz, x * x + z * z - w.r * w.r
	local b = x * dx + z * dz
	local root = b * b - a * c
	if a < 1e-8 or c <= 0 or b >= 0 or root <= 0 then return false end
	return origin.Y + direction.Y * (-b - math.sqrt(root)) / a < w.top
end

return AshRoof
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AshStain', class = 'ModuleScript', source = [=[
--!strict
--!native
-- Purpose: the picture of the great ash cloud over the Sunless Sea as the whole map sees it: a long low roof of ash with a torn top and a sagging belly, ash falling out of all of it, its dirt spreading into the sky and over the water.
-- Dependencies: none (pure sums over math.noise, so that it runs outside Studio too).
-- Public: Config; column(out, wide, high, x, look) paints one column into a buffer of RGBA (the picture's right half lies under its left one); covers(u, v, look) -> whether that spot lies in it. look = { time, phase, lean, night, pale }.
local AshStain = {}

local Config = {
	U = { -2.4, 2.4 }, -- the picture's ends, in half widths of the real bank (0 = its middle, +- 1 = its ends; beyond them it thins out)
	V = { -0.08, 1 }, -- its foot and top, in heights; below 0 lies the sea
	Aspect = 1.15, -- one half width in heights
	Roof = { High = 0.56, Roll = { 0.05, 0.03 }, Torn = 0.17, Soft = { 0.035, 0.07 } }, -- height of its top, how far that rolls, how ragged and how soft it is
	Belly = { High = 0.2, Sag = 0.2, Soft = 0.12 }, -- its underside
	Ends = { From = 0.95, Wind = 1.95, Lee = 2.38 }, -- where it starts to thin, and where it is gone on the side of the wind and on the other
	Rain = { Cover = 0.84, Lean = 0.3 }, -- the ash that falls out of it
	Veil = { Cover = 0.72, Deep = 0.2 }, -- its dirt in the sky round it
	Sea = 0.5, -- and on the water under it
	Tone = { Base = 0.4, Fold = 0.78, Edge = 0.12, Under = 0.1, Rain = 0.5, Mist = 0.35, Veil = 0.72, Night = 0.3, Rim = 2.6 }, -- its middle tone, the folds, the thin edge, how much darker its underside is, and the tones of rain, its foot and the veil; what a night leaves, the moon on its upper folds
	Creep = 0.0011, -- how fast it changes
	Drag = 0.0009, -- how fast it moves with the wind
	Show = { -- how it is put into the sky (AshStainView)
		Switch = "AshStain", -- Lighting attribute for tests: false = no cloud from afar
		Pixels = { 2040, 256 }, Panels = 6, -- the painted picture (its halves lie one under the other, for an image is at most 1,024 wide), over how many flat pieces
		Reach = 2600, -- studs from the eye: behind the painted far land (1,600) and nearly every cloud, before the painted sky
		See = 12000, Step = 1, -- studs from which a piece is drawn at all; studs the eye moves before they follow
		Nearest = 5400, -- nearer to the middle than this it grows no more (there the roof itself closes the sky)
		Grow = { 7000, 16000, 0.35 }, -- from the far side of the map it stands this much larger than true, so that it stays a landmark; it still grows with every step towards it
		Every = { 0, 90, 40, 40 }, -- seconds between two pictures, by quality level (0 = it stands still)
		Turn = 0.14, Dusk = 0.3, -- a new one also comes when it is seen from this much another direction (radians), or that much of the night has come or gone
		Phase = 3.2, -- how far along the cloud another direction looks
		Fade = 6, -- seconds in which the next picture comes, and then the last one goes
		Budget = 0.0003, First = 0.0015, -- seconds a frame for painting; the same while there is none yet
		Day = 21600, -- seconds after which its time starts again
		Map = 15500, -- studs from the map's middle: what lies further out are the towns behind their gates
		Pale = { 0.34, 0.08 }, -- how much of that haze is painted into the picture itself at the far end, and after how much change it is painted anew
		Haze = { 6000, 18000, 0.05, 0.55 }, -- studs between which the air's colour comes over it, least and most of it
		Mist = 1.6, -- as many times that at its foot
		Foot = { 0.66, 0.94 }, -- between these heights (from the top) the colour goes over to the foot's
		Night = { 0.15, 0.45 }, -- daylight between which the moon's colours go over into the day's
		Band = { Reach = 1590, Seen = 0.9, Above = 0.004, Step = 120 }, -- its dirt on the far water lies just before the painted land and sea; not where land stands above the horizon (looked for this high, every so many studs)
	},
}
AshStain.Config = Config

export type Look = { time: number, phase: number, lean: number, night: number, pale: number } -- phase: another stretch of cloud for another direction; lean -1 .. 1: where the wind goes, seen from here; night 0 .. 1; pale 0 .. 1: how much haze lies between

local noise, floor, abs, exp, max, min = math.noise, math.floor, math.abs, math.exp, math.max, math.min

local function smooth(a: number, b: number, v: number): number
	local t = (v - a) / (b - a)
	t = if t < 0 then 0 elseif t > 1 then 1 else t
	return t * t * (3 - 2 * t)
end

local function top(p: number, t: number): number
	local R = Config.Roof
	return R.High + R.Roll[1] * 2 * noise(p * 0.85, 2.7, t) + R.Roll[2] * 2 * noise(p * 2.4, 8.1, t)
end

-- How much of it there is at u, from its middle out to where it is haze.
local function ends(u: number, lean: number): number
	local E = Config.Ends
	local side = if lean < 0 then -u else u
	local out = if side > 0 then E.Wind + (E.Lee - E.Wind) * abs(lean) else E.Wind
	return smooth(out, E.From, abs(u))
end

-- Folds: long ones with finer and finer ones on them, drawn out sideways.
local function folds(x: number, y: number, t: number): number
	local a = abs(noise(x * 1.5, y * 1.1, t)) * 0.62 + abs(noise(x * 3.7 + 4, y * 2.9, t * 1.5)) * 0.4 + abs(noise(x * 8.3, y * 6.9 + 9, t * 2)) * 0.2
	return 0.35 * noise(x * 0.6, y * 0.8 + 3, t) + a + abs(noise(x * 19 + 2, y * 16, t * 2.6)) * 0.09 + noise(x * 41 + 6, y * 36, t * 3) * 0.025 - 0.27
end

function AshStain.covers(u: number, v: number, look: Look): boolean
	local p = u * Config.Aspect + look.phase - look.time * Config.Drag * look.lean
	local e = ends(u, look.lean)
	return e > 0.45 and v < top(p, look.time * Config.Creep) - 0.13 * (1 - e) + 0.05 * noise(p * 5, 1.5)
end

-- RGBA: the tone (0 dark .. 255 bright, the same in all three, the hour gives the colour) and how closed it is.
function AshStain.column(out: buffer, wide: number, high: number, x: number, look: Look)
	local R, B, N, V = Config.Roof, Config.Belly, Config.Tone, Config.V
	local u = Config.U[1] + (x + 0.5) / wide * (Config.U[2] - Config.U[1])
	local lean, night, t = look.lean, look.night, look.time * Config.Creep
	local p = u * Config.Aspect + look.phase - look.time * Config.Drag * lean
	local e = ends(u, lean)
	local far = smooth(2.4, 1.9, abs(u)) -- no edge of the picture ever shows
	local roof = top(p, t) - 0.13 * (1 - e)
	local belly = B.High + B.Sag * (noise(p * 1.25, 5.5, t) + 0.6 * noise(p * 3.1, 3.5, t))
	local softer = R.Soft[1] + R.Soft[2] * max(0, 0.5 + 1.4 * noise(p * 1.9, 6.6, t))
	local half = wide / 2
	local at = if x >= half then (high * half + x - half) * 4 else x * 4
	for y = 0, high - 1 do
		local v = V[2] - (y + 0.5) / high * (V[2] - V[1])
		local cover, tone = 0, 0
		if v <= 0 then -- its dirt on the water
			cover = Config.Sea * smooth(V[1], 0, v) * smooth(0, 0.7, e) * (0.85 + 0.6 * noise(p * 2, v * 60, t))
			tone = N.Base * 0.8
		else
			local wx = p * 1.35 + 0.25 * noise(p * 0.9, v * 1.6, t)
			local wy = v * 3.6 + 0.2 * noise(p * 1.1 + 5, v * 1.9, t)
			local away = v - roof
			-- veils: long and low, thinner the further off
			local veil = 0
			if away > -0.2 then
				local streak = 0.45 + 1.1 * noise(p * 0.6 - v * 1.2, v * 3.2, t) + 0.5 * noise(p * 1.9 - v * 2, v * 8.5, t) + 0.22 * noise(p * 6, v * 21, t)
				veil = Config.Veil.Cover * min(max(streak, 0), 1) * exp(-max(away, 0) / Config.Veil.Deep) * smooth(1, 0.8, v)
			end
			local a, s = 0, 0
			if away < 0.2 then
				local f = folds(wx, wy, t)
				local d = -away + f * R.Torn * (0.6 + 0.8 * smooth(-0.3, 0, away))
				a = smooth(-softer, softer, d)
				if a > 0 then
					local lit = f - folds(wx - 0.04, wy + 0.1, t) -- the day comes from above
					local calm = 0.25 + 0.9 * smooth(-0.15, 0.3, noise(p * 0.8 + 3, v * 1.7, t)) -- large stretches lie still and dark
					local edge = smooth(0.12, 0, d)
					s = N.Base + lit * N.Fold * calm + N.Edge * edge - N.Under * smooth(roof, belly, v)
					-- under the belly only falling ash
					local below = smooth(belly + B.Soft, belly - B.Soft, v + f * 0.1)
					if below > 0 then
						local q = p + v * Config.Rain.Lean * (if lean < 0 then -1 else 1)
						local fall = 0.78 + 0.8 * noise(q * 2.6, v * 0.7, t * 3) + 0.42 * noise(q * 8, v * 1.1, t * 4) + 0.14 * noise(q * 23, v * 2, t * 5)
						a *= 1 + (Config.Rain.Cover * min(max(fall, 0.35), 1.15) - 1) * below
						s += (N.Rain + N.Mist * smooth(0.2, 0, v) - s) * below * 0.8
					end
					if night > 0 then
						local moon = max(lit - 0.035, 0) * N.Rim * smooth(0.22, 0.02, d) * smooth(0.02, 0.25, noise(p * 1.7 + 8, 4.4, t))
						s = s * (1 - night * (1 - N.Night)) + moon * night
					end
				end
				a *= smooth(0, 0.55, e)
			end
			cover = 1 - (1 - a) * (1 - veil * smooth(0, 0.35, e + 0.2))
			tone = if cover > 0 then (s * a + N.Veil * (1 - night * (1 - N.Night)) * (cover - a)) / cover else 0
			cover *= 1 - 0.32 * smooth(0.2, 0, v) -- its foot is lost in grey haze
		end
		cover *= far
		tone += (N.Veil * (1 - night * 0.85) - tone) * look.pale -- far off its darks are haze too
		local c = if tone < 0 then 0 elseif tone > 1 then 255 else floor(tone * 255 + 0.5)
		local k = if cover < 0 then 0 elseif cover > 1 then 255 else floor(cover * 255 + 0.5)
		buffer.writeu32(out, at, c + c * 256 + c * 65536 + k * 16777216)
		at += wide * 2 -- four bytes a point, half the picture's width a row
	end
end

return AshStain
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AshStainView', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: shows the great ash cloud of the Sunless Sea in the sky of every place on the map: painted here, in true direction, larger the nearer one comes, slowly creeping.
-- Dependencies: AshStain (the painter and its Config.Show), AshRoof (stain: what it hides), HorizonRing (where land stands before it), ElysiumTheme.AshRoof (stain, stainFoot, and both by night). Client only.
-- Public: start(parent, place), step(eye, quality, share), colours(day, air, dense), stop(), ready() -> whether there is a picture, stats().
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local AshStain = require(ReplicatedStorage:WaitForChild("AshStain")) :: any
local AshRoof = require(ReplicatedStorage:WaitForChild("AshRoof")) :: any
local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local CFG = AshStain.Config
local SHOW = CFG.Show
local LOOK = Theme.AshRoof
local WIDE, HIGH = SHOW.Pixels[1], SHOW.Pixels[2]
local SPAN = CFG.U[2] - CFG.U[1]
local TALL = CFG.V[2] - CFG.V[1]
local HALF = WIDE / 2 -- of the picture, as it lies in the image
local SEA = math.floor(HIGH * -CFG.V[1] / TALL) -- its lowest rows: the water
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

type Look = { time: number, phase: number, lean: number, night: number, pale: number }
type Picture = { image: EditableImage, labels: { ImageLabel }, bands: { ImageLabel }, seen: number, look: Look? }
type Paint = { into: Picture, out: buffer, x: number, look: Look }

local View = {}
local folder: Folder? = nil
local parent: Instance? = nil
local parts: { BasePart } = {}
local places: { CFrame } = {}
local bands: { { part: BasePart, fades: { UIGradient } } } = {} -- its dirt on the far water
local pictures: { Picture } = {}
local gradients: { UIGradient } = {}
local front = 0 -- which picture is shown; 0 = none yet
local paint: Paint? = nil
local wait = 0
local middle = { x = 0, z = 0, r = 1 }
local up, stands = false, { at = Vector3.new(math.huge, 0, 0), from = Vector3.new(math.huge, 0, 0) }
local lastOnMap: Vector3? = nil
local looked = Vector3.new(math.huge, 0, 0) -- where land was last looked for
local sized = 0 -- width of a piece as last set
local lastSeen, lastTint, lastFoot = -1, WHITE, WHITE
local view = { fx = 1, fz = 0, scale = 1, away = 1, y = 0, half = 1, high = 1, bearing = 0, night = 0, pale = 0 } -- how it stands now, for what it hides

local function smooth(a: number, b: number, v: number): number
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function newPicture(): Picture?
	local ok, image = pcall(function()
		return assert(AssetService:CreateEditableImage({ Size = Vector2.new(HALF, HIGH * 2) }), "no EditableImage")
	end)
	if not ok then
		warn("[AshStain] EditableImage unavailable, no ash cloud from afar: " .. tostring(image))
		return nil
	end
	return { image = image, labels = {}, bands = {}, seen = 0 }
end

-- One flat piece with both pictures on it; rows = the part of the picture it shows.
local function piece(f: Folder, name: string, i: number, from: number, rows: number, list: string): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency = true, false, false, false, false, 1
	local wide = WIDE / SHOW.Panels
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.MaxDistance = Enum.NormalId.Front, 0, SHOW.See
	gui.SizingMode, gui.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(wide, rows)
	gui.Parent = p
	local x = (i - 1) * wide
	for k, picture in pictures do
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency, label.ImageTransparency, label.Size, label.ZIndex = 1, 1, UDim2.fromScale(1, 1), k
		label.ImageContent = Content.fromObject(picture.image)
		label.ImageRectOffset, label.ImageRectSize = Vector2.new(x % HALF, x // HALF * HIGH + from), Vector2.new(wide, rows)
		label.Parent = gui
		table.insert((picture :: any)[list], label)
	end
	p.Parent = f
	return p
end

local function build(f: Folder)
	for i = 1, SHOW.Panels do
		local p = piece(f, "AshStain", i, 0, HIGH, "labels")
		local band = { part = piece(f, "AshStainSea", i, HIGH - SEA, SEA, "bands"), fades = {} }
		for _, label in band.part:FindFirstChildOfClass("SurfaceGui"):GetChildren() do
			local fade = Instance.new("UIGradient") -- sideways, so that neighbours meet without a seam
			fade.Parent = label
			table.insert(band.fades, fade)
		end
		bands[i] = band
		for _, label in p:FindFirstChildOfClass("SurfaceGui"):GetChildren() do
			local gradient = Instance.new("UIGradient")
			gradient.Rotation = 90
			gradient.Parent = label
			table.insert(gradients, gradient)
		end
		parts[i], places[i] = p, CFrame.identity
	end
end

-- Is the picture that shows still right for this direction and this hour?
local function stale(look: Look?): boolean
	if not look then return true end
	local turned = (view.bearing - look.phase / SHOW.Phase + math.pi) % (2 * math.pi) - math.pi
	return math.abs(turned) > SHOW.Turn or math.abs(view.night - look.night) > SHOW.Dusk or math.abs(view.pale - look.pale) > SHOW.Pale[2]
end

-- A few columns a frame. The next picture is painted while the last one shows.
local function work(dt: number, quality: number)
	local now = paint
	if not now then
		wait -= dt
		local last = pictures[front]
		if last and (last.seen < 1 or pictures[3 - front].seen > 0) then return end -- still changing
		local every = SHOW.Every[quality + 1]
		if not last or (wait <= 0 and every > 0) or stale(last.look) then
			paint = { into = pictures[front % 2 + 1], out = buffer.create(WIDE * HIGH * 4), x = 0, look = { time = workspace:GetServerTimeNow() % SHOW.Day, phase = view.bearing * SHOW.Phase, lean = math.cos(view.bearing), night = view.night, pale = view.pale } }
		end
		return
	end
	local till = os.clock() + (if front == 0 then SHOW.First else SHOW.Budget)
	repeat
		AshStain.column(now.out, WIDE, HIGH, now.x, now.look)
		now.x += 1
	until now.x >= WIDE or os.clock() > till
	if now.x < WIDE then return end
	now.into.image:WritePixelsBuffer(Vector2.zero, Vector2.new(HALF, HIGH * 2), now.out)
	now.into.look = now.look
	paint, wait = nil, SHOW.Every[quality + 1]
	front = front % 2 + 1
end

-- Where the cloud would be seen from: the towns behind the gates lie off the map, so there it stands as from the gate.
local function spot(eye: Vector3): Vector3
	local M = SHOW.Map
	if math.abs(eye.X) < M and math.abs(eye.Z) < M then
		lastOnMap = eye
		return eye
	end
	local last = lastOnMap
	return if last then Vector3.new(last.X, eye.Y, last.Z) else eye
end

-- Which way the cloud lies, also before there is a picture of it.
local function aim(eye: Vector3): (Vector3, number, number)
	local from = spot(eye)
	local dx, dz = middle.x - from.X, middle.z - from.Z
	view.bearing = math.atan2(dz, dx)
	view.pale = SHOW.Pale[1] * smooth(SHOW.Haze[1], SHOW.Haze[2], math.sqrt(dx * dx + dz * dz))
	return from, dx, dz
end

-- Its dirt lies on the water only where water reaches the horizon.
local function open(i: number): number -- at the seam after piece i
	local sum = 0
	for k = -1, 1 do
		local side = (CFG.U[1] + (i + k * 0.35) * SPAN / SHOW.Panels) * view.half / view.away
		if not HorizonRing.blocked(Vector3.new(view.fx - view.fz * side, SHOW.Band.Above, view.fz + view.fx * side)) then
			sum += 1 / 3
		end
	end
	return sum
end

-- One flat picture standing at the circle's middle, drawn SHOW.Reach studs away at the size it has from here.
local function stand(eye: Vector3)
	local from, dx, dz = aim(eye)
	stands.at, stands.from = eye, from
	local far = math.max(math.sqrt(dx * dx + dz * dz), 1)
	local away = math.max(far, SHOW.Nearest)
	local fx, fz = dx / far, dz / far
	local grow = 1 + SHOW.Grow[3] * smooth(SHOW.Grow[1], SHOW.Grow[2], away)
	local scale = SHOW.Reach / away
	local half, high = middle.r * grow, middle.r / CFG.Aspect * grow
	view.fx, view.fz, view.half, view.high, view.away, view.y = fx, fz, half, high, away, eye.Y
	local wide = half * SPAN / SHOW.Panels * scale
	local size = Vector3.new(wide, high * TALL * scale, 0.2)
	local resize = math.abs(wide - sized) > 0.25 -- studs
	if resize then sized = wide end
	local out = Vector3.new(-fx, 0, -fz)
	local y = eye.Y + (high * (CFG.V[2] + CFG.V[1]) / 2 - eye.Y) * scale
	local near = SHOW.Band.Reach / SHOW.Reach
	local low = -CFG.V[1] * high * scale * near
	local again = (eye - looked).Magnitude > SHOW.Band.Step
	if again then
		looked = eye
		local last = open(0)
		for i, band in bands do
			local next = open(i)
			for _, fade in band.fades do
				fade.Transparency = NumberSequence.new(1 - last, 1 - next)
			end
			last = next
		end
	end
	for i, p in parts do
		local side = (CFG.U[1] * half + (i - 0.5) * half * SPAN / SHOW.Panels) * scale
		places[i] = CFrame.lookAlong(Vector3.new(eye.X + fx * SHOW.Reach - fz * side, y, eye.Z + fz * SHOW.Reach + fx * side), out)
		local band = bands[i]
		band.part.CFrame = CFrame.lookAlong(Vector3.new(eye.X + (fx * SHOW.Reach - fz * side) * near, eye.Y * (1 - scale * near) - low / 2, eye.Z + (fz * SHOW.Reach + fx * side) * near), out)
		if resize then
			p.Size = size
			band.part.Size = Vector3.new(wide * near, low, 0.2)
		end
	end
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Does the cloud stand before this piece of sky? Suns, moon and stars ask through AshRoof.behindWall.
local function hides(_: Vector3, direction: Vector3): boolean
	local ahead = direction.X * view.fx + direction.Z * view.fz
	if ahead < 0.05 then return false end
	local side = direction.Z * view.fx - direction.X * view.fz
	return AshStain.covers(side / ahead * view.away / view.half, (view.y + direction.Y / ahead * view.away) / view.high, pictures[front].look)
end

local function setUp(on: boolean)
	if up == on or not folder then return end
	up = on
	folder.Parent = if on then parent else nil
	AshRoof.stain = if on then hides else nil
	stands.at = Vector3.new(math.huge, 0, 0)
	lastSeen = -1
end

-- place = { x, z, r }: the circle it stands over.
function View.start(into: Instance, place: { x: number, z: number, r: number })
	if folder then return end
	local one, two = newPicture(), newPicture()
	if not one or not two then return end
	pictures, parent, middle = { one, two }, into, place
	front, wait, paint = 0, 0, nil
	local f = Instance.new("Folder")
	f.Name = "AshStain"
	build(f)
	folder, up = f, false
end

-- Once a frame. share = how much of it may show here (0 under the roof itself and below the ground).
function View.step(dt: number, eye: Vector3, quality: number, share: number)
	if not folder then return end
	local on = share > 0.01 and Lighting:GetAttribute(SHOW.Switch) ~= false
	if on then
		if front == 0 then aim(eye) end
		work(dt, quality)
	end
	setUp(on and front > 0)
	if not up then return end
	local old = pictures[3 - front]
	local new = pictures[front]
	-- first the new one comes, then the old one goes: where both are, nothing ever thins
	local pace = dt / SHOW.Fade
	if new.seen < 1 then
		new.seen = math.min(new.seen + pace, 1)
		lastSeen = -1
	elseif old.seen > 0 then
		old.seen = math.max(old.seen - pace, 0)
		lastSeen = -1
	end
	if math.abs(lastSeen - share) > 0.004 then
		lastSeen = share
		for _, picture in pictures do
			for _, label in picture.labels do
				label.ImageTransparency = 1 - share * smooth(0, 1, picture.seen)
			end
			for _, label in picture.bands do
				label.ImageTransparency = 1 - share * smooth(0, 1, picture.seen) * SHOW.Band.Seen
			end
		end
	end
	if (eye - stands.at).Magnitude > SHOW.Step then
		stand(eye)
	end
end

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
end

-- day = how bright the day is, air = the haze's colour, both ten times a second from AshRoofView.
function View.colours(day: number, air: Color3)
	view.night = 1 - smooth(SHOW.Night[1], SHOW.Night[2], day)
	if not up then return end
	local H = SHOW.Haze
	local veil = H[3] + (H[4] - H[3]) * smooth(H[1], H[2], view.away)
	local light = BLACK:Lerp(LOOK.stain, day)
	local tint = light:Lerp(LOOK.stainNight, view.night):Lerp(air, veil)
	local foot = light:Lerp(LOOK.stainNightFoot, view.night):Lerp(air, math.min(veil * SHOW.Mist, 1))
	if near(tint, lastTint) and near(foot, lastFoot) then return end
	lastTint, lastFoot = tint, foot
	local colours = ColorSequence.new({ ColorSequenceKeypoint.new(0, tint), ColorSequenceKeypoint.new(SHOW.Foot[1], tint), ColorSequenceKeypoint.new(SHOW.Foot[2], foot), ColorSequenceKeypoint.new(1, foot) })
	for _, g in gradients do
		g.Color = colours
	end
	for _, picture in pictures do
		for _, label in picture.bands do label.ImageColor3 = foot end
	end
end

function View.ready(): boolean
	return front > 0
end

function View.stop()
	if not folder then return end
	setUp(false)
	folder:Destroy()
	for _, picture in pictures do
		for _, list in { picture.labels, picture.bands } do
			for _, label in list do label:Destroy() end
		end
		picture.image:Destroy()
	end
	for _, list in { parts, places, pictures, gradients, bands } :: { { any } } do table.clear(list) end
	folder, parent, paint, lastOnMap, front, sized = nil, nil, nil, nil, 0, 0
	lastTint, lastFoot, looked = WHITE, WHITE, Vector3.new(math.huge, 0, 0)
end

function View.stats(): { [string]: any }
	return { up = up, front = front, painting = paint ~= nil, parts = #parts, away = view.away }
end

return View
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AshNear', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the eye sees close by under the roof of ash: flakes falling on the deck, and thin amber lights on the wave crests round the ships' lanterns.
-- Dependencies: AshRoof (Config.Fall, .Glint), Sea, SeaClock, WindField, ElysiumTheme.AshRoof, ShipClient.Wakes (to keep off the hulls), SeaRender.lanterns (their light on the black water; both may be missing). Client only.
-- Public: start(parent), step(dt, eye, quality, over), stop(), lanterns() -> attachments, stats().
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local AshRoof = require(ReplicatedStorage:WaitForChild("AshRoof")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaClock = require(ReplicatedStorage:WaitForChild("SeaClock")) :: any
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local FALL, GLINT = AshRoof.Config.Fall, AshRoof.Config.Glint
local LOOK = Theme.AshRoof
local BLACK = Color3.new(0, 0, 0)
local SLOPE = GLINT.Slope

type Glint = { part: BasePart, born: number, life: number, at: Vector3, rise: number, turn: CFrame, shine: number }

local Near = {}
local holder: Folder? = nil
local cloud: BasePart? = nil
local flakes: ParticleEmitter? = nil
local slots: { Glint } = {}
local lamps: { Attachment } = {}
local shipsAt: Instance? = nil
local wakes: { any } = {}
local render: any = nil -- SeaRender, when it knows lanterns
local spots: { { x: number, y: number, z: number } } = {} -- where they are now, read by SeaRender
local told = false
local looked, lit, rate = 0, 0, -1
local random = Random.new()

local function buildFlakes(into: Instance): ParticleEmitter
	local box = Instance.new("Part")
	box.Name = "AshFall"
	box.Anchored, box.CanCollide, box.CanTouch, box.CanQuery, box.CastShadow = true, false, false, false, false
	box.Size, box.Transparency = FALL.Box, 1
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color = FALL.Picture, ColorSequence.new(LOOK.flake)
	e.LightInfluence, e.LightEmission = 1, 0 -- ash does not shine: it is seen where a lantern or a fire reaches it
	e.Lifetime, e.Speed = NumberRange.new(FALL.Life[1], FALL.Life[2]), NumberRange.new(FALL.Speed[1], FALL.Speed[2])
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, FALL.Size[1], 0), NumberSequenceKeypoint.new(1, FALL.Size[2], FALL.Size[2] / 2) })
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-FALL.Spin, FALL.Spin)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Rate, e.Enabled = 0, false
	e.Parent = box
	box.Parent = into
	cloud = box
	return e
end

-- Which lanterns burn near the eye. The folder holds one model a ship.
local function look(eye: Vector3)
	table.clear(lamps)
	shipsAt = shipsAt or workspace:FindFirstChild(GLINT.Ships)
	if not shipsAt then return end
	for _, ship in shipsAt:GetChildren() do
		-- far ships are not searched; a ship can carry several lanterns
		if not ship:IsA("Model") or (ship:GetPivot().Position - eye).Magnitude > GLINT.Ship then continue end
		for _, lantern in ship:GetDescendants() do
			if lantern.Name ~= GLINT.Lantern or not lantern:IsA("Attachment") then continue end
			local light = lantern:FindFirstChildOfClass("PointLight")
			-- on the lowest quality the light itself is off and only the glass glows
			if light and (light.Enabled or lantern.Parent.Material == Enum.Material.Neon) and (lantern.WorldPosition - eye).Magnitude < GLINT.Reach * 3 then
				table.insert(lamps, lantern)
			end
		end
	end
end

local function onHull(x: number, z: number): boolean
	for _, w in wakes do
		local dx, dz, s, c = x - w.x, z - w.z, math.sin(w.yaw), math.cos(w.yaw)
		if math.abs(dx * s + dz * c) < w.length / 2 and math.abs(dx * c - dz * s) < w.beam / 2 then return true end
	end
	return false
end

-- A new place for a glint: the one that shines most out of a few on the water round a lantern.
local function bear(g: Glint, now: number, eye: Vector3)
	local lamp = lamps[random:NextInteger(1, #lamps)].WorldPosition
	local best, at, normal = GLINT.Least, nil :: Vector3?, Vector3.yAxis
	for _ = 1, GLINT.Tries do
		local a, r = random:NextNumber(0, 2 * math.pi), GLINT.Reach * random:NextNumber()
		local x, z = lamp.X + math.cos(a) * r, lamp.Z + math.sin(a) * r
		if not onHull(x, z) then
			local y = Sea.height(x, z, now)
			local n = Vector3.new(y - Sea.height(x + SLOPE, z, now), SLOPE, y - Sea.height(x, z + SLOPE, now)).Unit
			local p = Vector3.new(x, y, z)
			local shine = AshRoof.glint(p, n, lamp, eye)
			if shine > best then
				best, at, normal = shine, p, n
			end
		end
	end
	g.born, g.life = now, random:NextNumber(GLINT.Life[1], GLINT.Life[2])
	g.shine = if at then math.min(best, 1) else 0
	if at then
		g.at, g.rise = at + normal * GLINT.Lift, (Sea.height(at.X, at.Z, now + g.life) - at.Y) / g.life
		-- it lies along the crest: level, across the slope; on flat water across the view
		local away = at - eye
		local along = if normal.Y < 0.999 then normal:Cross(Vector3.yAxis) else Vector3.new(-away.Z, 0, away.X)
		g.turn = CFrame.lookAlong(Vector3.zero, along.Unit, normal)
		g.part.Size = Vector3.new(GLINT.Thin, GLINT.Thin / 3, GLINT.Long[1] + (GLINT.Long[2] - GLINT.Long[1]) * random:NextNumber())
	end
end

local function glints(eye: Vector3, count: number)
	local now = SeaClock.now()
	local born = 0
	for i, g in slots do
		local k = (now - g.born) / g.life
		if (k >= 1 or k < 0) and i <= count and born < GLINT.Births and #lamps > 0 then
			born += 1
			bear(g, now, eye)
			k = 0
		end
		local shine = if k < 1 and k >= 0 then g.shine * 4 * k * (1 - k) * lit else 0
		if shine > 0.01 then
			g.part.Color = BLACK:Lerp(LOOK.glint, shine)
			g.part.Transparency = 1 - math.min(shine * 1.5, 1)
			g.part.CFrame = g.turn + (g.at + Vector3.yAxis * g.rise * (now - g.born))
		elseif g.part.Transparency < 1 then
			g.part.Transparency = 1
		end
	end
end

-- The sea paints their light on the water itself; it keeps the list and reads it every frame.
local function tell(dark: boolean)
	if not render then return end
	local want = dark and #lamps > 0
	while #spots > #lamps do table.remove(spots) end
	for i, lamp in lamps do
		local p = lamp.WorldPosition
		local s = spots[i] or { x = 0, y = 0, z = 0 }
		s.x, s.y, s.z = p.X, p.Y, p.Z
		spots[i] = s
	end
	if want ~= told then
		told = want
		render.lanterns("AshNear", if want then spots else nil)
	end
end

function Near.start(parent: Instance)
	if holder then return end
	local f = Instance.new("Folder")
	f.Name = "Near"
	flakes = buildFlakes(f)
	for i = 1, GLINT.Count[#GLINT.Count] do
		local p = Instance.new("Part")
		p.Name = "LanternGlint"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material, p.Transparency = Enum.Material.Neon, 1
		p.Parent = f
		slots[i] = { part = p, born = 0, life = 1, at = Vector3.zero, rise = 0, turn = CFrame.identity, shine = 0 }
	end
	holder, looked, rate = f, 0, -1
	f.Parent = parent
	task.spawn(function()
		local ships = ReplicatedStorage:FindFirstChild("Ships")
		local client = ships and ships:FindFirstChild("ShipClient")
		if client then
			wakes = (require(client) :: any).Wakes or wakes
		end
		local sea = Players.LocalPlayer:WaitForChild("PlayerScripts"):FindFirstChild("SeaRender", true)
		local found = sea and require(sea) :: any
		render = if found and found.lanterns then found else nil
	end)
end

-- Once a frame while ash hangs over the eye; `over` = the eye is above the water.
function Near.step(dt: number, eye: Vector3, quality: number, over: boolean)
	local e, box = flakes, cloud
	if not e or not box then return end
	local G = AshRoof.gloom
	local thick = if over then math.clamp((G - FALL.From) / (1 - FALL.From), 0, 1) else 0
	local want = math.floor(FALL.Rate[quality + 1] * thick + 0.5)
	if want ~= rate then
		rate = want
		e.Rate, e.Enabled = want, want > 0
	end
	if want > 0 then
		local facing = workspace.CurrentCamera.CFrame.LookVector
		local wind = WindField.vector(eye.X, eye.Z) * FALL.Wind
		box.CFrame = CFrame.new(eye + Vector3.new(facing.X * FALL.Ahead, FALL.Above, facing.Z * FALL.Ahead) - wind * FALL.Life[1] / 2)
		e.Acceleration = wind
	end
	lit = math.clamp((AshRoof.light - GLINT.From) / (1 - GLINT.From), 0, 1)
	looked -= dt
	if lit > 0 and looked <= 0 then
		looked = GLINT.Every
		look(eye)
	end
	tell(lit > 0)
	glints(eye, if lit > 0 then GLINT.Count[quality + 1] else 0)
end

-- Where lanterns burn near the eye: for whoever lights the water (SeaRender).
function Near.lanterns(): { Attachment }
	return lamps
end

function Near.stop()
	if not holder then return end
	holder:Destroy()
	table.clear(slots)
	table.clear(lamps)
	tell(false)
	holder, cloud, flakes, shipsAt, lit, rate = nil, nil, nil, nil, 0, -1
end

function Near.stats(): { [string]: any }
	local on = 0
	for _, g in slots do
		if g.part.Transparency < 1 then on += 1 end
	end
	return { flakes = rate, glints = on, lanterns = #lamps }
end

return Near
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AshRoofView', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the roof of ash over the Sunless Sea on this screen: its wall from outside, the closed sky within, and the light taken away. Turns the sea's black water on with it.
-- Dependencies: AshRoof, Sea, SeaField, SeaConfig, QualityService, AshNear, AshStainView, ElysiumTheme (AshRoof, Sky.CloudCards). Client only; runs after every script that writes the sky's light.
-- Public: start(), stop(), stats().
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local AshRoof = require(ReplicatedStorage:WaitForChild("AshRoof")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaField = require(ReplicatedStorage:WaitForChild("SeaField")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Near = require(script.Parent:WaitForChild("AshNear")) :: any
local Stain = require(script.Parent:WaitForChild("AshStainView")) :: any
local CFG = AshRoof.Config
local LOOK = Theme.AshRoof
local BLACK = Color3.new(0, 0, 0)
local BIND = "ElysiumAshRoof"
local ORDER = Enum.RenderPriority.Camera.Value + 9 -- sky +2, clouds +3, mist +4 and +6, towns +7
local DAY, DARKEST = 1.6, 0.08 -- the day's light on the bank from the open sky's, and what a night leaves
local LARGEST = 2048 -- studs, the engine's largest part

type Billow = { part: BasePart, wide: number, at: Vector3, out: Vector3, gui: SurfaceGui, label: ImageLabel, line: any, tone: Color3 }

local View = {}
local folder: Folder? = nil
local wall: { { part: BasePart, up: UIGradient, plain: Frame, sides: UIGradient, ends: { Vector3 }, outs: { Vector3 } } } = {}
local billows: { Billow } = {}
local tall = -1 -- share of the bank's height that shows
local hang: { { way: Vector3, slot: number, lift: number, gui: SurfaceGui, label: ImageLabel } } = {}
local dome: { BasePart } = {} -- plain black pieces
local strip: { { across: UIGradient, up: UIGradient, from: Vector3, to: Vector3 } } = {} -- the lowest row, which lets daylight in
local moving, stands, places = {} :: { BasePart }, {} :: { CFrame }, {} :: { CFrame }
local domeUp, wallUp, near = false, false, false
local domeAt = Vector3.new(math.huge, 0, 0)
local shown, clock, closed = -1, 0, 0
local quality = 3
local changed: RBXScriptConnection? = nil
local disc: any = nil -- what hides suns and stars for somebody outside
local seaWas: boolean? = nil

local function piece(name: string, size: Vector3, colour: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Size, p.Color, p.Transparency = size, colour, 1
	return p
end

local function screenOn(part: BasePart, canvas: Vector2): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = canvas
	gui.LightInfluence = 0
	gui.Parent = part
	return gui
end

local function way(angle: number): Vector3
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local function sheet(gui: GuiBase2d, turned: number): (Frame, UIGradient)
	local frame = Instance.new("Frame")
	frame.Size, frame.BorderSizePixel, frame.BackgroundColor3 = UDim2.fromScale(1, 1), 0, BLACK
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = turned
	gradient.Parent = frame
	frame.Parent = gui
	return frame, gradient
end

local function setUp(part: BasePart, at: Vector3, out: Vector3, order: number): SurfaceGui
	part.CFrame = CFrame.lookAlong(at, out)
	local gui = screenOn(part, Vector2.new(512, 256))
	gui.MaxDistance = 2 * CFG.Wall.See
	gui.ZOffset = order -- which of two lies in front is settled once, so they never change places
	return gui
end

-- The bank stands still in the world: a dark sheet that thins towards its top, and clouds of ash along that top.
local function buildWall(into: Instance)
	local S, W, B = SeaConfig.Sunless, CFG.Wall, CFG.Billow
	local r = S.outer - W.Inside
	local images = Theme.Sky.CloudCards and Theme.Sky.CloudCards.Images or {}
	local middle = Vector3.new(S.x, 0, S.z) -- the open sea's level
	disc = { x = S.x, z = S.z, r = r, top = middle.Y + W.Height * 0.5 }
	local turn = 2 * math.pi / W.Panels
	local wide = 2 * r * math.tan(turn / 2)
	local random = Random.new(W.Panels)
	for i = 1, W.Panels do
		local a = i * turn
		local p = piece("AshWall", Vector3.new(wide, W.Height - W.Foot, 1), BLACK)
		local stand = middle + way(a) * r + Vector3.yAxis * (W.Height + W.Foot) / 2
		-- one fade goes up, the other sideways: a group carries the second
		local group = Instance.new("CanvasGroup")
		group.Size, group.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		local sides = Instance.new("UIGradient")
		sides.Parent = group
		group.Parent = setUp(p, stand, way(a), 0)
		local plain, gradient = sheet(group, 90)
		-- from outside the sheet's left end is the one further round; neighbours share their ends, so no seam shows
		local outs = { way(a + turn / 2), way(a - turn / 2) }
		local long = r / math.cos(turn / 2)
		p.Parent = into
		table.insert(wall, { part = p, up = gradient, plain = plain, sides = sides, ends = { middle + outs[1] * long, middle + outs[2] * long }, outs = outs })
		for row, line in B.Rows do
			if #images == 0 then break end
			local b = a + (row % 2) * turn / 2
			local width = line.Wide * random:NextNumber(0.85, 1.15)
			local card = piece("AshBillow", Vector3.new(width, width * B.Aspect, 1), BLACK)
			-- every second one a step further out, so that neighbours never lie in one plane
			local at = middle + way(b) * (r + line.Out + (i % 2) * 24) + Vector3.yAxis * line.High * random:NextNumber(0.85, 1.15)
			local gui = setUp(card, at, way(b), 1 + line.Out + i % 2)
			gui.Enabled = false
			local label = Instance.new("ImageLabel")
			label.BackgroundTransparency, label.Size = 1, UDim2.fromScale(1, 1)
			label.Image = images[(i * 5 + row * 2 + (i * i) % 3) % #images + 1]
			label.Parent = gui
			card.Parent = into
			table.insert(billows, { part = card, wide = width, at = at, out = way(b), gui = gui, label = label, line = line, tone = LOOK.billow[row] })
		end
	end
end

-- From far off the bank lies low on the horizon and rises as one comes nearer. In steps, so that it is worked out seldom.
local function setTall(share: number)
	local W = CFG.Wall
	share = math.floor(share * W.Tall[4] + 0.5) / W.Tall[4]
	if share == tall then return end
	tall = share
	local foot, keys = -W.Foot / (W.Height - W.Foot), {}
	local function up(k: number): number -- the sheet's own foot lies under water and stays there
		return foot + (1 - foot) * k * share
	end
	if share < 1 then
		table.insert(keys, NumberSequenceKeypoint.new(0, 1))
	end
	for i = #W.Fade, 1, -1 do
		local k = W.Fade[i]
		table.insert(keys, NumberSequenceKeypoint.new(if k[1] == 0 then 1 else 1 - up(k[1]), k[2])) -- a sheet's first end is its top
	end
	for _, w in wall do
		w.up.Transparency = NumberSequence.new(keys)
	end
	for _, b in billows do
		b.part.Size = Vector3.new(b.wide, b.wide * CFG.Billow.Aspect * share, 1)
		b.part.CFrame = CFrame.lookAlong(Vector3.new(b.at.X, b.at.Y * share, b.at.Z), b.out)
	end
end

local function rides(p: BasePart, at: CFrame, into: Instance)
	p.Parent = into
	table.insert(moving, p)
	table.insert(stands, at)
	table.insert(places, at)
end

-- Two rows round the eye and a lid. The rows meet edge to edge and never lie over each other.
local function buildDome(into: Instance)
	local D = CFG.Dome
	local turn = 2 * math.pi / D.Sides
	local wide = 2 * D.Reach * math.tan(turn / 2)
	local top = D.Rim + LARGEST
	for i = 1, D.Sides do
		local a = i * turn
		local out = way(a)
		local low = piece("AshRim", Vector3.new(wide, D.Rim - D.Foot, 1), BLACK)
		rides(low, CFrame.lookAlong(out * D.Reach + Vector3.yAxis * (D.Rim + D.Foot) / 2, -out), into)
		local gui = screenOn(low, Vector2.new(64, 64))
		gui.MaxDistance = 2 * D.Reach
		local _, across = sheet(gui, 0)
		local _, up = sheet(gui, 90)
		table.insert(strip, { across = across, up = up, from = way(a - turn / 2), to = way(a + turn / 2) })
		local high = piece("AshDome", Vector3.new(wide, LARGEST, 1), BLACK)
		rides(high, CFrame.lookAlong(out * D.Reach + Vector3.yAxis * (D.Rim + LARGEST / 2), -out), into)
		table.insert(dome, high)
	end
	local H, images = CFG.Hang, Theme.Sky.CloudCards and Theme.Sky.CloudCards.Images or {}
	local most = if #images > 0 then H.Count[#H.Count] else 0
	for i = 1, most do
		local out = way(i * 2 * math.pi / most)
		local card = piece("AshHang", Vector3.new(H.Wide, H.Wide * H.Aspect, 1), BLACK)
		-- every second one a step nearer, so that neighbours never lie in one plane
		rides(card, CFrame.lookAlong(out * (H.Reach - (i % 2) * 24), -out), into)
		local gui = screenOn(card, Vector2.new(512, 256))
		gui.MaxDistance, gui.ZOffset, gui.Enabled = 2 * H.Reach, 1 + i % 2, false
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency, label.Size, label.Rotation = 1, UDim2.fromScale(1, 1), H.Turn
		label.Image = images[(i * 5 + (i * i) % 3) % #images + 1]
		label.Parent = gui
		table.insert(hang, { way = out, slot = #stands, lift = ((i * 7) % 5 / 2 - 1) * H.Uneven, gui = gui, label = label })
	end
	local cells = math.ceil(2 * D.Reach / LARGEST)
	for ix = 1, cells do
		for iz = 1, cells do
			local x, z = (ix - (cells + 1) / 2) * LARGEST, (iz - (cells + 1) / 2) * LARGEST
			local lid = piece("AshLid", Vector3.new(LARGEST, 1, LARGEST), BLACK)
			rides(lid, CFrame.new(x, top, z), into)
			table.insert(dome, lid)
		end
	end
end

-- A sheet seen from its side would stand there as an upright line: it goes out before.
local function facing(at: Vector3, out: Vector3, eye: Vector3): number
	local x, z = eye.X - at.X, eye.Z - at.Z
	local edge = CFG.Wall.Edge
	local t = math.clamp((math.abs(x * out.X + z * out.Z) / math.max(math.sqrt(x * x + z * z), 1) - edge[1]) / (edge[2] - edge[1]), 0, 1)
	return t * t * (3 - 2 * t)
end

-- How bright the day is on ash, which takes no light of the world by itself.
local function daylight(): number
	local o = Lighting.OutdoorAmbient
	return math.clamp(math.max(o.R, o.G, o.B) * DAY, DARKEST, 1)
end

local function setWall(seen: number, air: Color3, eye: Vector3)
	local day = daylight()
	local colour = BLACK:Lerp(LOOK.wall, day):Lerp(air, CFG.Wall.Haze)
	for _, w in wall do
		w.sides.Transparency = NumberSequence.new(1 - seen * facing(w.ends[1], w.outs[1], eye), 1 - seen * facing(w.ends[2], w.outs[2], eye))
		w.plain.BackgroundColor3 = colour
	end
	for _, b in billows do
		local on = seen > 0.01 and quality >= b.line.Least
		if b.gui.Enabled ~= on then
			b.gui.Enabled = on
		end
		if on then
			b.label.ImageTransparency = 1 - seen * b.line.Seen * facing(b.at, b.out, eye)
			b.label.ImageColor3 = BLACK:Lerp(b.tone, day):Lerp(air, b.line.Haze)
		end
	end
end

-- The strip of daylight under the roof's edge, on the open side. Sideways each piece fades from the one beside it;
-- upwards a second sheet closes it into the sky above, so neither has a seam.
local function setStrip(eye: Vector3)
	local ahead, sky, light = CFG.Dome.Ahead, AshRoof.sky, AshRoof.light
	local function cover(way: Vector3): number
		return math.max(sky * AshRoof.rim(SeaConfig, eye.X + way.X * ahead, eye.Z + way.Z * ahead), light)
	end
	for _, s in strip do
		local a, b = cover(s.from), cover(s.to)
		s.across.Transparency = NumberSequence.new(1 - a, 1 - b)
		local open = 1 - (a + b) / 2
		local rest = if open > 0.001 then math.min(1, (1 - sky) / open) else 1
		s.up.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, rest), NumberSequenceKeypoint.new(CFG.Dome.Soft, 1), NumberSequenceKeypoint.new(1, 1) })
	end
	-- the hanging ash sinks where little daylight is left, so that the gap narrows to a tear and never ends in an upright line
	local H = CFG.Hang
	local come = math.clamp((sky - H.Sky[1]) / (H.Sky[2] - H.Sky[1]), 0, 1) * (1 - light) * H.Seen
	local every = #hang / H.Count[quality + 1]
	local day = daylight() / math.max(1 - AshRoof.dim(), DARKEST) -- it hangs before the open sky, which the dusk does not reach
	for i, h in hang do
		local open = 1 - cover(h.way)
		local on = come > 0.01 and math.floor(i / every) ~= math.floor((i - 1) / every)
		if h.gui.Enabled ~= on then
			h.gui.Enabled = on
		end
		if on then
			local at = stands[h.slot].Position
			stands[h.slot] = CFrame.lookAlong(Vector3.new(at.X, H.Low + (H.High - H.Low) * open + h.lift, at.Z), -h.way)
			h.label.ImageTransparency, h.label.ImageColor3 = 1 - come, BLACK:Lerp(LOOK.hang, math.min(day, 1) * (H.Lit[1] + H.Lit[2] * open))
			domeAt = Vector3.new(math.huge, 0, 0)
		end
	end
end

local function setDome(on: boolean)
	if domeUp == on or not folder then return end
	domeUp = on
	shown, domeAt = -1, Vector3.new(math.huge, 0, 0)
	for _, p in moving do
		p.Parent = if on then folder else nil
	end
end

local function setWallUp(on: boolean)
	if wallUp == on or not folder then return end
	wallUp = on
	AshRoof.wall = if on then disc else nil
	for _, w in wall do
		w.part.Parent = if on then folder else nil
	end
	for _, b in billows do
		b.part.Parent = if on then folder else nil
	end
end

local function darken()
	local light, sky, dim = AshRoof.light, AshRoof.sky, AshRoof.dim()
	Lighting.Brightness *= 1 - dim
	Lighting.Ambient = Lighting.Ambient:Lerp(LOOK.left, dim)
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(LOOK.left, dim)
	Lighting.ColorShift_Top = Lighting.ColorShift_Top:Lerp(BLACK, dim)
	Lighting.ExposureCompensation *= 1 - light
	Lighting.EnvironmentDiffuseScale *= 1 - dim
	Lighting.EnvironmentSpecularScale *= 1 - dim
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Color = air.Color:Lerp(BLACK, sky)
		air.Decay = air.Decay:Lerp(BLACK, sky)
		air.Glare *= 1 - sky
		air.Haze += (CFG.Air.Haze - air.Haze) * sky
		air.Density += (CFG.Air.Density - air.Density) * sky
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	local forced = Lighting:GetAttribute(CFG.Switch)
	AshRoof.measure(Sea, SeaConfig, eye, if type(forced) == "number" then forced else nil)
	local sky = AshRoof.sky
	local wrote = AshRoof.take()
	local S = SeaConfig.Sunless
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	-- the bank and the great cloud go with the sky that closes before them, not with the dusk that comes earlier
	local gone = math.clamp((sky - CFG.Gloom.Sky) / (CFG.Wall.Gone - CFG.Gloom.Sky), 0, 1)
	Stain.step(dt, eye, quality, if forced == 0 or (Sea.at and Sea.at(eye.Y) ~= Sea) then 0 else 1 - gone)
	clock += dt
	local tick = clock >= 1 / CFG.Hz
	if tick then
		clock = 0
		Stain.colours(daylight(), if air then air.Color else BLACK)
		local upper = not Sea.at or Sea.at(eye.Y) == Sea
		local W = CFG.Wall
		local away = math.sqrt((eye.X - S.x) ^ 2 + (eye.Z - S.z) ^ 2) - (S.outer - W.Inside)
		local see = if W.FromFar and Lighting:GetAttribute(CFG.BankSwitch) ~= false then (if Stain.ready() then W.Far[2] else W.See) else W.Near
		setWallUp(upper and away < (if wallUp then see + 200 else see) and sky < 1 and forced ~= 0)
		if wallUp then
			local far = math.clamp((away - W.Far[1]) / (W.Far[2] - W.Far[1]), 0, 1)
			local low = math.clamp((away - W.Tall[1]) / (W.Tall[2] - W.Tall[1]), 0, 1)
			setTall(1 - (1 - W.Tall[3]) * low)
			local left = if Stain.ready() then 0 else W.Far[3]
			-- with the switch off it comes out of the haze instead of standing there at once
			local come = if see < W.See then math.clamp((see - away) / (W.Near - W.Tall[1]), 0, 1) else 1
			setWall((1 - gone) * come * (1 - (1 - left) * far * far * (3 - 2 * far)), if air then air.Color else BLACK, eye)
		end
	end
	if sky > 0 and wrote then
		darken()
	end
	setDome(sky > 0)
	if sky > 0 or near then
		near = sky > 0 -- one step more after the way out, which ends it
		Near.step(dt, eye, quality, eye.Y > Sea.level(eye.X, eye.Z, 0))
	end
	if not domeUp then return end
	if shown < 0 or (tick and (AshRoof.light < 1 or closed < 1)) then
		closed = AshRoof.light
		setStrip(eye)
	end
	if (eye - domeAt).Magnitude > CFG.Dome.Step then
		domeAt = eye
		for i, at in stands do
			places[i] = at + eye
		end
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if shown ~= sky then
		shown = sky
		for _, p in dome do
			p.Transparency = 1 - sky
		end
	end
end

function View.start()
	if folder then return end
	AshRoof.index = SeaField.Index.sunless
	local f = Instance.new("Folder")
	f.Name = "ClientAshRoof"
	buildWall(f)
	buildDome(f)
	Near.start(f)
	Stain.start(f, { x = SeaConfig.Sunless.x, z = SeaConfig.Sunless.z, r = SeaConfig.Sunless.outer - CFG.Wall.Inside })
	f.Parent = workspace
	folder, domeUp, wallUp, tall = f, true, true, -1
	setDome(false)
	setWallUp(false)
	quality = QualityService.GetLevel()
	changed = QualityService.OnChanged(function(level: number)
		quality = level
	end)
	-- black water only ever comes with the black sky
	if SeaConfig.Dark then
		seaWas = SeaConfig.Dark.On
		SeaConfig.Dark.On = true
	end
	RunService:BindToRenderStep(BIND, ORDER, step)
end

function View.stop()
	if not folder then return end
	RunService:UnbindFromRenderStep(BIND)
	Near.stop()
	Stain.stop()
	near = false
	if changed then changed:Disconnect() end
	if SeaConfig.Dark and seaWas ~= nil then SeaConfig.Dark.On = seaWas end
	for _, p in moving do p:Destroy() end
	for _, w in wall do w.part:Destroy() end
	for _, b in billows do b.part:Destroy() end
	for _, list in { moving, wall, billows, dome, strip, hang, stands, places } :: { { any } } do table.clear(list) end
	folder:Destroy()
	folder, AshRoof.wall, AshRoof.gloom, AshRoof.sky, AshRoof.light = nil, nil, 0, 0, 0
end

function View.stats(): { [string]: any }
	return { gloom = AshRoof.gloom, sky = AshRoof.sky, light = AshRoof.light, dome = domeUp, wall = wallUp, parts = #moving + #wall + #billows, near = Near.stats(), stain = Stain.stats() }
end

return View
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AshRoofClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: starts the roof of ash over the Sunless Sea on this screen.  Dependencies: AshRoofView.  Public: none.
require(script.Parent:WaitForChild("AshRoofView") :: any).start()
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
-- Text drawn straight on the world with no plate (a nameplate, a sign, a
]=], [=[
-- [ElysiumAshRoof] the roof of ash over the Sunless Sea: the bank and its two rows of billows by day, the little that is left to see by under it, its falling flakes, a lantern's light on the crests (ShipConfig.LampCast), and the great cloud seen from the whole map (stain; by night only the moon on its folds)
UI.AshRoof = { wall = hex("#090808"), billow = { hex("#161313"), hex("#3B3532") }, left = Color3.new(0.03, 0.04, 0.055), hang = hex("#4A4548"), flake = hex("#8A817B"), glint = hex("#FF8F45"), stain = hex("#7A6E67"), stainNight = hex("#3A4258"), stainNightFoot = hex("#262B3A") }

-- Text drawn straight on the world with no plate (a nameplate, a sign, a
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.SkySystem', hunks = { { [=[
local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing"))
]=], [=[
local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
local function skyBlocked(origin, dir)
]=], [=[
local function skyBlocked(origin, dir)
	if AshRoof.closed() or AshRoof.behindWall(origin, dir) then return true end -- [ElysiumAshRoof]
]=] }, { [=[
function Sky.flash(strength)
]=], [=[
function Sky.flash(strength)
	if AshRoof.closed() then return end -- [ElysiumAshRoof] no light comes through the ash
]=] }, { [=[
	Lighting.Brightness = bright * lightDip
]=], [=[
	Lighting.Brightness = bright * lightDip
	AshRoof.written = true -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.HorizonRing', hunks = { { [=[
local SeaField = require(script.Parent:WaitForChild("SeaField"))
]=], [=[
local SeaField = require(script.Parent:WaitForChild("SeaField"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	if not started or refused then return end
	local pos = cam.CFrame.Position
]=], [=[
	if not started or refused then return end
	landTint, haze = AshRoof.dark(landTint), AshRoof.dark(haze) -- [ElysiumAshRoof]
	if sides then sides = { sun = sides.sun, toward = AshRoof.dark(sides.toward), away = AshRoof.dark(sides.away) } end
	local pos = cam.CFrame.Position
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.CloudCards', hunks = { { [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
]=], [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	local hide = 1 - veil * CFG.VeilHide
]=], [=[
	local hide = (1 - veil * CFG.VeilHide) * AshRoof.left() -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.WeatherFX', hunks = { { [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField"))
]=], [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	if flat < CFG.BoltRange then
]=], [=[
	if flat < CFG.BoltRange and not AshRoof.closed() then -- [ElysiumAshRoof] under the ash thunder is only heard
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.GroundMist', hunks = { { [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
]=], [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	amount = math.clamp(a, 0, 1)
]=], [=[
	amount = math.clamp(a, 0, 1) * AshRoof.left() -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.MistAwe', hunks = { { [=[
local GroundMist: any = require(ReplicatedStorage:WaitForChild("GroundMist"))
]=], [=[
local GroundMist: any = require(ReplicatedStorage:WaitForChild("GroundMist"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	local strength = now.Sheet * amount
]=], [=[
	local strength = now.Sheet * amount * AshRoof.left() -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Diving.DiveLook', hunks = { { [=[
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
]=], [=[
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
]=], [=[
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
	sun += (0.12 - sun) * AshRoof.light -- [ElysiumAshRoof] under the ash the water is as dark as at night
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
local backup = ServerStorage:FindFirstChild("AshRoofInstallBackup") or Instance.new("Folder")
backup.Name = "AshRoofInstallBackup"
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
	if s:IsA("LuaSourceContainer") then s.Source = n.source end
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("AshRoofInstallReport") or Instance.new("StringValue")
rv.Name = "AshRoofInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[AshRoofInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

