--!strict
-- Purpose: the standing storm over the great whirlpool: storm weather, wind that turns with the water, long rain, torn water, low clouds that wheel above it, lightning.
-- Dependencies: SeaConfig.Whirls, Sea, SeaWhirl, SeaClock (the sea), WeatherData.setRegion, WindField.setLocal, SkySystem.flash, WeatherFX.thunder, LightningBolt, ElysiumTheme.Sky, QualityService.
-- Public: start(Sky, WeatherFX) -> boolean, stop(), CFG; pure: share(r), wind(dx, dz, now), strike(n, lightTurn). Client only; off while SeaConfig.SunlessOurs is off.
-- Everything here is looks: every client works out the same strikes and wind from the sea's clock, nothing is sent.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData")) :: any
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
local LightningBolt = require(ReplicatedStorage:WaitForChild("LightningBolt")) :: any

local CFG = {
	StepName = "ElysiumWhirlStorm",
	Weather = "Storm", -- the WeatherData state that stands over the hole
	Full = 1800, -- studs from the middle: inside this the storm is whole
	Edge = 3200, -- outside this there is none of it
	Keep = 400, -- studs past the edge before its pieces are thrown away, so that a ship on the edge does not build them again and again
	PerFrame = 10, -- pieces made in one frame at most: all at once would be a stutter
	Wind = { Round = 62, In = 16, Rim = 0.55, Gust = 0.3, GustEvery = 4 }, -- studs/s round with the water and inward; Rim = share left at the edge; Gust = how much it swells and drops
	-- long streaks further out than WeatherFX's drops: veils of rain across the hole
	Rain = {
		Count = { [0] = 0, 110, 220, 400 },
		Box = { 170, 380 }, -- half of the streaks fall in the small box round the eye, the rest in the large one (studs across)
		High = 0.7, -- height of a box as a share of its width
		Near = 34, -- none closer to the eye than this: WeatherFX rains there
		Fall = { 160, 215 }, -- studs a second
		Long = 0.06, -- seconds of its fall that a streak shows
		Wide = { 0.12, 0.26 }, -- studs, small and large box
		Transparency = { 0.52, 0.6 },
	},
	-- water the wind tears off the white arms and carries round the wall
	Torn = {
		Emitters = { [0] = 3, 8, 14, 22 },
		Burst = { [0] = 1, 1, 2, 3 }, -- flecks a burst: more of them in one place are a puff of smoke, not torn water
		Every = 0.17, -- seconds in which each emitter jumps once
		AtOnce = 5, -- jumps in one frame at most
		Tries = 10, -- places looked at for one jump
		From = 230, To = 1500, -- studs from the middle
		Reach = { 1, 480 }, -- round the eye: radians along the wall to each side, studs up and down it
		View = 0.35, -- only where the eye looks (the cosine to its line of sight): nobody sees the rest
		Foam = 0.45, -- only off water at least this white
		Near = 60, -- studs from the eye: closer, a fleck would cover the picture
		Life = { 1.1, 1.9 }, Size = { 7, 34 }, Up = 7, Over = 22, -- thrown up this fast; blown this much faster than the stream
		Fall = 8, Transparency = 0.76,
		Squash = 1, -- above 0: drawn out along the flight, thin across it
		Texture = "rbxasset://textures/particles/smoke_main.dds",
	},
	-- low torn clouds that wheel above the hole, the way the water turns
	Lid = {
		Cards = { [0] = 0, 5, 8, 12 },
		Radius = { 620, 1750 }, Height = { 330, 620 }, Width = { 620, 1050 }, Aspect = 0.42,
		Turn = 210, -- seconds for one round
		Opacity = 0.45, Tone = 0.62, -- darker than the sky's own cloud colour, as a share of it
		Fade = 340, -- studs from the eye within which a card fades: from below, a flat card gives itself away
	},
	Lightning = {
		Seed = 1998, -- another number, another run of strikes
		Spare = 12, -- times LightningBolt.warm lays parts by, so that the first strike makes none
		Slot = 7, -- at most one strike in every so many seconds
		Bolt = 0.42, Sheet = 0.4, -- share of the slots with a bolt, and with a flash inside the clouds alone; the rest stay dark
		From = 700, To = 2100, -- studs from the middle where a bolt comes down
		Aside = 0.9, -- radians to each side of the light's own direction, so that waves and bolt agree
		High = 760, -- studs above still water where it leaves the clouds
		Power = { 0.7, 0.35 }, Direct = { 1.1, 0.45 }, -- flash of a bolt and of a sheet: over everything, and from the light's side (Sky.flash)
	},
}
local WhirlStorm = { CFG = CFG }

local TAU = math.pi * 2
local cos, sin, sqrt, max, min, clamp, floor = math.cos, math.sin, math.sqrt, math.max, math.min, math.clamp, math.floor

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end
local function hash(n: number, k: number): number
	local v = sin(n * 127.1 + k * 311.7) * 43758.5453
	return v - floor(v)
end

---------------------------------------------------------------- pure
-- How much of the storm stands here, r studs from the middle.
function WhirlStorm.share(r: number): number
	return 1 - smooth((r - CFG.Full) / (CFG.Edge - CFG.Full))
end

-- The wind over the hole: round the way the water turns (east to south) and a little inward, swelling in gusts.
function WhirlStorm.wind(dx: number, dz: number, now: number): (number, number)
	local W = CFG.Wind
	local r = max(sqrt(dx * dx + dz * dz), 1)
	local x, z = dx / r, dz / r
	local gust = 1 + W.Gust * 2 * math.noise(now / W.GustEvery, x * 1.3, z * 1.3)
	local strong = gust * min(r / 200, 1) * (1 - (1 - W.Rim) * smooth(r / CFG.Edge))
	return (-z * W.Round - x * W.In) * strong, (x * W.Round - z * W.In) * strong
end

export type Strike = { at: number, bolt: boolean, x: number, z: number, seed: number }
-- What slot n of the sea's clock holds: when it strikes, whether a bolt comes down, and where (from the middle). nil = a dark slot.
-- lightTurn = the direction (atan2(z, x)) the sun or moon stands in.
function WhirlStorm.strike(n: number, lightTurn: number): Strike?
	local L = CFG.Lightning
	n = n % 100000 + L.Seed -- the rest of 100,000 keeps the sine's precision
	local kind = hash(n, 1)
	if kind > L.Bolt + L.Sheet then
		return nil
	end
	local turn = lightTurn + (hash(n, 2) * 2 - 1) * L.Aside
	local r = L.From + (L.To - L.From) * hash(n, 3)
	return { at = hash(n, 4) * (L.Slot - 1.5), bolt = kind <= L.Bolt, x = cos(turn) * r, z = sin(turn) * r, seed = floor(hash(n, 5) * 1e6) }
end

---------------------------------------------------------------- running
type Streak = { part: Part, box: number, x: number, y: number, z: number, fall: number }
type Jet = { at: Attachment, emitter: ParticleEmitter }
type Card = { part: Part, image: ImageLabel, turn: number, radius: number, height: number }

local started = false
local folder: Folder? = nil
local whirl: any, Sea: any, SeaWhirl: any, SeaClock: any, sky: any, weather: any = nil, nil, nil, nil, nil, nil
local streaks: { Streak } = {}
local rainParts: { BasePart }, rainFrames: { CFrame } = {}, {}
local jets: { Jet } = {}
local jetTurn, jetWait = 1, 0
local cards: { Card } = {}
local slotSeen = -1
local waiting: Strike? = nil
local built = -1 -- quality level the pieces were made for
local toBuild: { () -> () } = {} -- pieces still to be made, last one first
local rng = Random.new()
local blown = Vector3.zero -- how far the wind has carried the rain so far
local hiddenNow = true

local function plain(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	return p
end

local function clear()
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(streaks)
	table.clear(rainParts)
	table.clear(rainFrames)
	table.clear(jets)
	table.clear(cards)
	table.clear(toBuild)
	built, jetTurn = -1, 1
end

local function buildRain(level: number, into: Instance)
	local R = CFG.Rain
	for i = 1, R.Count[level] do
		table.insert(toBuild, function()
			local box = if i % 2 == 1 then 1 else 2
			local fall = R.Fall[1] + (R.Fall[2] - R.Fall[1]) * hash(i, 4)
			local p = plain("Streak")
			p.Material = Enum.Material.SmoothPlastic
			p.Color = Theme.Sky.Rain.Drop
			p.Transparency = R.Transparency[box]
			p.Size = Vector3.new(R.Wide[box], R.Wide[box], fall * R.Long)
			p.Parent = into
			table.insert(streaks, { part = p, box = R.Box[box], x = hash(i, 1), y = hash(i, 2), z = hash(i, 3), fall = fall })
			table.insert(rainParts, p)
			table.insert(rainFrames, CFrame.identity)
		end)
	end
end

local function buildTorn(level: number, into: Instance)
	local T = CFG.Torn
	local holder = plain("Torn")
	holder.Size, holder.Transparency = Vector3.one, 1
	holder.CFrame = CFrame.new(whirl.x, 0, whirl.z)
	holder.Parent = into
	for i = 1, T.Emitters[level] do
		table.insert(toBuild, function()
			local at = Instance.new("Attachment")
			at.Parent = holder
			local e = Instance.new("ParticleEmitter")
			e.Enabled = false
			e.Texture = T.Texture
			e.Color = ColorSequence.new(Theme.Sea.foam)
			e.LightInfluence = 1
			e.Orientation = Enum.ParticleOrientation.VelocityParallel -- drawn out along its flight
			e.Squash = NumberSequence.new(T.Squash)
			e.EmissionDirection = Enum.NormalId.Front
			e.SpreadAngle = Vector2.new(9, 9)
			e.Lifetime = NumberRange.new(T.Life[1], T.Life[2])
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, T.Size[1]), NumberSequenceKeypoint.new(1, T.Size[2]) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, T.Transparency), NumberSequenceKeypoint.new(1, 1) })
			e.Acceleration = Vector3.new(0, -T.Fall, 0)
			e.Parent = at
			table.insert(jets, { at = at, emitter = e })
		end)
	end
end

local function buildLid(level: number, into: Instance)
	local L = CFG.Lid
	local images = Theme.Sky.CloudCards and Theme.Sky.CloudCards.Images or {}
	if #images == 0 then
		return
	end
	for i = 1, L.Cards[level] do
		table.insert(toBuild, function()
			local wide = L.Width[1] + (L.Width[2] - L.Width[1]) * hash(i, 11)
			local p = plain("WheelingCloud")
			p.Transparency = 1
			p.Size = Vector3.new(wide, wide * L.Aspect, 0.05)
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			gui.CanvasSize = Vector2.new(512, 256)
			gui.LightInfluence = 0 -- the sky's colour lights it, as with CloudCards
			gui.MaxDistance = CFG.Edge * 2
			gui.Parent = p
			local label = Instance.new("ImageLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Image = images[(i - 1) % #images + 1]
			label.ImageTransparency = 1
			label.Parent = gui
			p.Parent = into
			table.insert(cards, {
				part = p, image = label,
				turn = (i + hash(i, 12) * 0.6) / L.Cards[level] * TAU,
				radius = L.Radius[1] + (L.Radius[2] - L.Radius[1]) * ((i * 0.618) % 1),
				height = L.Height[1] + (L.Height[2] - L.Height[1]) * hash(i, 13),
			})
		end)
	end
end

local function build(level: number)
	clear()
	local f = Instance.new("Folder")
	f.Name = "ClientWhirlStorm"
	f.Parent = workspace
	folder = f
	buildRain(level, f)
	buildTorn(level, f)
	buildLid(level, f)
	for _ = 1, CFG.Lightning.Spare do
		table.insert(toBuild, LightningBolt.warm)
	end
	built = level
end

-- A streak keeps its place in a box that travels with the eye: what leaves on one side comes in on the other.
local function stepRain(eye: Vector3, wind: Vector3, dt: number, share: number)
	local R = CFG.Rain
	blown += wind * dt
	local now = os.clock()
	local shown = floor(#streaks * share + 0.5)
	for i, s in streaks do
		if i > shown then
			rainFrames[i] = CFrame.new(eye.X, eye.Y - 5000, eye.Z)
			continue
		end
		local box, high = s.box, s.box * R.High
		local x = (s.x * box + blown.X - eye.X) % box - box / 2
		local z = (s.z * box + blown.Z - eye.Z) % box - box / 2
		local y = (s.y * high - s.fall * now - eye.Y) % high - high / 2
		if x * x + y * y + z * z < R.Near * R.Near then
			y -= 5000
		end
		local at = eye + Vector3.new(x, y, z)
		rainFrames[i] = CFrame.lookAt(at, at + Vector3.new(wind.X, -s.fall, wind.Z))
	end
	if #rainParts > 0 then
		workspace:BulkMoveTo(rainParts, rainFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function stepTorn(eye: Vector3, now: number, dt: number, share: number)
	local T = CFG.Torn
	jetWait += dt
	if #jets == 0 then
		return
	end
	local jumps = min(floor(jetWait * #jets / T.Every), T.AtOnce)
	if jumps == 0 then
		return
	end
	jetWait = 0
	local dx, dz = eye.X - whirl.x, eye.Z - whirl.z
	if share < 0.5 or dx * dx + dz * dz > (T.To + 400) ^ 2 then
		return
	end
	local side, out0 = math.atan2(dz, dx), sqrt(dx * dx + dz * dz)
	local sight = workspace.CurrentCamera.CFrame.LookVector
	for _ = 1, T.Tries * jumps do
		local turn = side + rng:NextNumber(-T.Reach[1], T.Reach[1])
		local r = clamp(out0 + rng:NextNumber(-T.Reach[2], T.Reach[2]), T.From, T.To)
		local x, z = whirl.x + cos(turn) * r, whirl.z + sin(turn) * r
		local _, foam = SeaWhirl.shape(whirl, x, z, now)
		if foam >= T.Foam then
			local from = Vector3.new(x, Sea.height(x, z, now) + 1.5, z)
			local to = from - eye
			if to.Magnitude > T.Near and to:Dot(sight) > T.View * to.Magnitude then
				local speed = min(whirl.stream / r, whirl.streamMost) + T.Over
				local out = Vector3.new(-sin(turn) * speed, T.Up, cos(turn) * speed) -- along the stream
				local jet = jets[jetTurn]
				jetTurn = jetTurn % #jets + 1
				jet.at.WorldCFrame = CFrame.lookAt(from, from + out)
				jet.emitter.Speed = NumberRange.new(out.Magnitude * 0.85, out.Magnitude * 1.1)
				jet.emitter:Emit(T.Burst[built])
				jumps -= 1
				if jumps == 0 then
					return
				end
			end
		end
	end
end

local function stepLid(eye: Vector3, now: number, share: number)
	local L = CFG.Lid
	local _, colour = sky.cloudLook()
	local tone: Color3 = colour or Theme.Sky.Clouds.Storm
	tone = Color3.new(tone.R * L.Tone, tone.G * L.Tone, tone.B * L.Tone)
	for _, c in cards do
		local turn = c.turn + now % L.Turn / L.Turn * TAU
		local at = Vector3.new(whirl.x + cos(turn) * c.radius, c.height, whirl.z + sin(turn) * c.radius)
		local away = Vector3.new(at.X - eye.X, 0, at.Z - eye.Z).Magnitude
		c.part.CFrame = CFrame.lookAt(at, Vector3.new(eye.X, at.Y, eye.Z))
		local alpha = L.Opacity * share * smooth((away - L.Fade * 0.5) / (L.Fade * 0.5))
		c.image.ImageTransparency = 1 - floor(alpha * 100 + 0.5) / 100
		c.image.ImageColor3 = tone
	end
end

local function lightTurn(): number
	local sun = Lighting:GetSunDirection()
	if sun.Y < -0.08 then -- the sea takes the moon from here on too (SeaRender)
		sun = Lighting:GetMoonDirection()
	end
	return math.atan2(sun.Z, sun.X)
end

local function stepLightning(eye: Vector3, now: number, share: number)
	local L = CFG.Lightning
	local slot = floor(now / L.Slot)
	if slot ~= slotSeen then
		slotSeen = slot
		waiting = WhirlStorm.strike(slot, lightTurn())
		if waiting and now - slot * L.Slot > waiting.at then
			waiting = nil -- came in after it had struck
		end
	end
	local s = waiting
	if not s or now - slot * L.Slot < s.at then
		return
	end
	waiting = nil
	local n = if s.bolt then 1 else 2
	sky.flash(L.Power[n] * share, L.Direct[n] * share)
	local x, z = whirl.x + s.x, whirl.z + s.z
	local foot = Vector3.new(x, Sea.height(x, z, now), z)
	if s.bolt then
		local lean = Vector3.new((hash(s.seed, 6) - 0.5) * 260, 0, (hash(s.seed, 7) - 0.5) * 260)
		LightningBolt.strike(Vector3.new(x, L.High, z) + lean, foot, s.seed)
	end
	weather.thunder((foot - eye).Magnitude)
end

local function away(): (number, Vector3)
	local eye = workspace.CurrentCamera.CFrame.Position
	local dx, dz = eye.X - whirl.x, eye.Z - whirl.z
	return sqrt(dx * dx + dz * dz), eye
end

local function step(dt: number)
	local r, eye = away()
	local share = WhirlStorm.share(r)
	if share <= 0 and (hiddenNow or r > CFG.Edge + CFG.Keep) then
		if not hiddenNow then
			hiddenNow = true
			clear() -- nothing of it is kept for those who are elsewhere
		end
		return
	end
	hiddenNow = false
	local level = QualityService.GetLevel()
	if built ~= level then
		build(level)
	end
	for _ = 1, min(#toBuild, CFG.PerFrame) do
		(table.remove(toBuild) :: () -> ())()
	end
	local now = SeaClock.now()
	stepRain(eye, WindField.vector(eye.X, eye.Z), dt, share)
	stepTorn(eye, now, dt, share)
	stepLid(eye, now, share)
	if share > 0 then
		stepLightning(eye, now, share)
	end
end

-- Sky = SkySystem, weatherFX = WeatherFX. false when this place has no such sea, or the new sea still sleeps there.
function WhirlStorm.start(Sky: any, weatherFX: any): boolean
	local config = ReplicatedStorage:FindFirstChild("SeaConfig")
	if started or not config then
		return started
	end
	local Config = require(config) :: any
	if not Config.SunlessOurs or not Config.Whirls or not Config.Whirls.upper then
		return false
	end
	started = true
	whirl, sky, weather = Config.Whirls.upper, Sky, weatherFX
	Sea = require(ReplicatedStorage:WaitForChild("Sea"))
	SeaWhirl = require(ReplicatedStorage:WaitForChild("SeaWhirl"))
	SeaClock = require(ReplicatedStorage:WaitForChild("SeaClock"))
	WeatherData.setRegion("Whirlpool", CFG.Weather, function(x: number, z: number): number
		return WhirlStorm.share(sqrt((x - whirl.x) ^ 2 + (z - whirl.z) ^ 2))
	end)
	WindField.setLocal(function(x: number, z: number): (number, number, number)
		local dx, dz = x - whirl.x, z - whirl.z
		local share = WhirlStorm.share(sqrt(dx * dx + dz * dz))
		if share <= 0 then
			return 0, 0, 0
		end
		local vx, vz = WhirlStorm.wind(dx, dz, SeaClock.now())
		return vx, vz, share
	end)
	RunService:BindToRenderStep(CFG.StepName, Enum.RenderPriority.Camera.Value + 5, step)
	return true
end

function WhirlStorm.stop()
	if not started then
		return
	end
	started = false
	RunService:UnbindFromRenderStep(CFG.StepName)
	WeatherData.setRegion("Whirlpool", nil, nil)
	WindField.setLocal(nil)
	clear()
	hiddenNow, waiting, slotSeen = true, nil, -1
end

return WhirlStorm
