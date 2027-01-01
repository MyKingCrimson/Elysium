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
