--!strict
-- Purpose: the standing storm over the great whirlpool: storm weather, wind that turns with the water, long rain, torn water, low clouds that wheel above it, lightning.
-- Dependencies: SeaConfig.Whirls, Sea, SeaWhirl, SeaClock (the sea), WeatherData.setRegion, WindField.setLocal, SkySystem.flash, WeatherFX.thunder, LightningBolt, ElysiumTheme.Sky, QualityService.
-- Public: start(Sky, WeatherFX) -> boolean, stop(), CFG; pure: share(r), wind(dx, dz, now), gust(now), strike(n). Client only; off while SeaConfig.SunlessOurs is off.
-- Everything here is looks: every client works out the same strikes and wind from the sea's clock, nothing is sent.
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
	Exposure = -0.35, -- and how much darker it is there than in a storm on land
	Full = 1800, -- studs from the middle: inside this the storm is whole
	Edge = 3200, -- outside this there is none of it
	Keep = 400, -- studs past the edge before its pieces are thrown away, so that a ship on the edge does not build them again and again
	PerFrame = 10, -- pieces made in one frame at most: all at once would be a stutter
	Wind = { Round = 62, In = 16, Rim = 0.55, Gust = 0.3, GustEvery = 4 }, -- studs/s round with the water and inward; Rim = share left at the edge; Gust = how much it swells and drops
	-- long streaks further out than WeatherFX's drops: veils of rain across the hole
	Rain = {
		Count = { [0] = 90, 200, 420, 800 },
		Box = { 190, 440 }, -- half of the streaks fall in the small box round the eye, the rest in the large one (studs across)
		High = 0.7, -- height of a box as a share of its width
		Near = 38, -- none closer to the eye than this: WeatherFX rains there
		Fall = { 160, 215 }, -- studs a second
		Lean = 2.3, -- how much the wind slants it; every streak takes the wind of its own place, so they bend round the hole
		Lull = 0.5, -- share of the streaks left between two gusts
		Long = 0.15, -- seconds of its fall that a streak shows
		Wide = { 0.13, 0.32 }, -- studs, small and large box
		Transparency = { 0.45, 0.5 },
	},
	-- veils of water the wind tears off the white arms and draws round the wall and down into the hole
	Torn = {
		Emitters = { [0] = 4, 10, 18, 32 },
		Rate = { [0] = 8, 12, 17, 24 }, -- flecks a second from one that blows
		Blow = { 1.6, 3.4 }, -- seconds one place gives off water before the wind drops there
		Tries = 4, -- places looked at in one frame, for one emitter
		From = 230, To = 1500, -- studs from the middle
		Reach = { 1.2, 560, 200 }, -- round the eye: radians along the wall to each side, studs down it and studs up
		View = 0.6, -- only where the eye looks (the cosine to its line of sight): nobody sees the rest
		Foam = 0.5, -- only off water at least this white
		Near = 90, -- studs from the eye: closer, a fleck would cover the picture
		Life = { 1.7, 2.6 }, Size = { 5, 23 }, Up = 14, In = 75, Over = 50, -- thrown up and inward this fast; blown this much faster than the stream
		Fall = 32, Transparency = 0.7,
		Squash = 3, -- above 0: drawn out along the flight, thin across it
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
		Seed = 5533, -- another number, another run of strikes
		Spare = 12, -- times LightningBolt.warm lays parts by, so that the first strike makes none
		Slot = 7, -- at most one strike in every so many seconds
		Bolt = 0.28, Sheet = 0.54, -- share of the slots with a bolt, and with a glow inside the clouds alone; the rest stay dark
		Away = { 1500, 2100 }, -- studs from the middle where it strikes, on the far side of the hole
		Aside = 0.5, -- radians to each side of where the player looks: a flash without its bolt or glow is only a jolt
		High = 760, -- studs above still water where it leaves the clouds
		Power = { 0.34, 0.16 }, Direct = { 0.6, 0.35 }, -- flash of a bolt and of a sheet: over everything, and from the light's side, which catches the edges of the waves (Sky.flash)
		-- the clouds it stands in light up first and go out last
		Glow = { Wide = { 2600, 2100 }, Aspect = 0.5, Height = 560, Alpha = { 0.85, 0.6 }, Card = 0.4, Fade = 0.55, Lift = 0.3 }, -- Lift: how much paler the wheeling clouds before it get; Card: share of Alpha where no glow can be painted and a cloud card stands in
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

-- How hard it blows in gusts right now, 0..1.
function WhirlStorm.gust(now: number): number
	return clamp(0.5 + math.noise(now / CFG.Wind.GustEvery, 0.37, 0.71) * 1.3, 0, 1)
end

export type Strike = { at: number, bolt: boolean, aside: number, away: number, seed: number }
-- What slot n of the sea's clock holds: when it strikes, whether a bolt comes down, how far aside of the player's look and how far from
-- the middle. nil = a dark slot. The moment is the same for everybody, the place is where each player can see it.
function WhirlStorm.strike(n: number): Strike?
	local L = CFG.Lightning
	n = n % 100000 + L.Seed -- the rest of 100,000 keeps the sine's precision
	local kind = hash(n, 1)
	if kind > L.Bolt + L.Sheet then
		return nil
	end
	return {
		at = hash(n, 4) * (L.Slot - 1.5), bolt = kind <= L.Bolt, aside = (hash(n, 2) * 2 - 1) * L.Aside,
		away = L.Away[1] + (L.Away[2] - L.Away[1]) * hash(n, 3), seed = floor(hash(n, 5) * 1e6),
	}
end

---------------------------------------------------------------- running
type Streak = { part: Part, box: number, x: number, y: number, z: number, fall: number }
type Jet = { at: Attachment, emitter: ParticleEmitter, r: number, turn: number, ends: number, rests: number }
type Card = { part: Part, image: ImageLabel, turn: number, radius: number, height: number }

local started = false
local folder: Folder? = nil
local whirl: any, Sea: any, SeaWhirl: any, SeaClock: any, sky: any, weather: any = nil, nil, nil, nil, nil, nil
local streaks: { Streak } = {}
local rainParts: { BasePart }, rainFrames: { CFrame } = {}, {}
local jets: { Jet } = {}
local jetTurn = 1
local glow: Card? = nil -- the lit cloud a strike stands in
local glowLeft, glowMost, glowShare = 0, 0, 1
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
	glow, glowLeft = nil, 0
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
			e.SpreadAngle = Vector2.new(5, 5)
			e.Rate = T.Rate[level]
			e.Lifetime = NumberRange.new(T.Life[1], T.Life[2])
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, T.Size[1]), NumberSequenceKeypoint.new(1, T.Size[2]) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, T.Transparency), NumberSequenceKeypoint.new(1, 1) })
			e.Parent = at
			table.insert(jets, { at = at, emitter = e, r = 0, turn = 0, ends = 0, rests = 0 })
		end)
	end
end

local function cloudCard(name: string, wide: number, aspect: number, image: string, into: Instance): (Part, ImageLabel)
	local p = plain(name)
	p.Transparency = 1
	p.Size = Vector3.new(wide, wide * aspect, 0.05)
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
	label.Image = image
	label.ImageTransparency = 1
	label.Parent = gui
	p.Parent = into
	return p, label
end

local function buildLid(level: number, into: Instance)
	local L = CFG.Lid
	local images = Theme.Sky.CloudCards and Theme.Sky.CloudCards.Images or {}
	if #images == 0 then
		return
	end
	table.insert(toBuild, function()
		local G = CFG.Lightning.Glow
		local p, label = cloudCard("LitCloud", G.Wide[1], G.Aspect, images[1], into)
		label.ImageColor3 = Theme.Sky.Lightning.Bolt
		glowShare = if sky.softGlow(label) then 1 else G.Card
		glow = { part = p, image = label, turn = 0, radius = 0, height = G.Height }
	end)
	for i = 1, L.Cards[level] do
		table.insert(toBuild, function()
			local wide = L.Width[1] + (L.Width[2] - L.Width[1]) * hash(i, 11)
			local p, label = cloudCard("WheelingCloud", wide, L.Aspect, images[(i - 1) % #images + 1], into)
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
local function stepRain(eye: Vector3, wind: Vector3, dt: number, now: number, share: number)
	local R, W = CFG.Rain, CFG.Wind
	blown += wind * (R.Lean * dt)
	local shown = floor(#streaks * share * (R.Lull + (1 - R.Lull) * WhirlStorm.gust(now)) + 0.5)
	local strong = wind.Magnitude * R.Lean / sqrt(W.Round * W.Round + W.In * W.In)
	local clock = os.clock()
	for i, s in streaks do
		if i > shown then
			rainFrames[i] = CFrame.new(eye.X, eye.Y - 5000, eye.Z)
			continue
		end
		local box, high = s.box, s.box * R.High
		local x = (s.x * box + blown.X - eye.X) % box - box / 2
		local z = (s.z * box + blown.Z - eye.Z) % box - box / 2
		local y = (s.y * high - s.fall * clock - eye.Y) % high - high / 2
		if x * x + y * y + z * z < R.Near * R.Near then
			y -= 5000
		end
		local at = eye + Vector3.new(x, y, z)
		local dx, dz = at.X - whirl.x, at.Z - whirl.z
		local r = max(sqrt(dx * dx + dz * dz), 1)
		rainFrames[i] = CFrame.lookAt(at, at + Vector3.new((-dz * W.Round - dx * W.In) / r * strong, -s.fall, (dx * W.Round - dz * W.In) / r * strong))
	end
	if #rainParts > 0 then
		workspace:BulkMoveTo(rainParts, rainFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- An emitter blows from one white crest for a while and rides with it, so its flecks make one long veil; then it rests until they are gone.
local function stepTorn(eye: Vector3, now: number, share: number)
	local T = CFG.Torn
	local turned = whirl.period
	for _, jet in jets do
		if now < jet.ends then
			local turn = jet.turn + (now - jet.ends) / turned * TAU
			local x, z = whirl.x + cos(turn) * jet.r, whirl.z + sin(turn) * jet.r
			jet.at.WorldCFrame = jet.at.WorldCFrame.Rotation + Vector3.new(x, Sea.height(x, z, now) + 1.5, z)
		elseif jet.emitter.Enabled then
			jet.emitter.Enabled = false
			jet.rests = now + T.Life[2]
		end
	end
	local jet = jets[jetTurn]
	if not jet then
		return
	end
	jetTurn = jetTurn % #jets + 1
	local dx, dz = eye.X - whirl.x, eye.Z - whirl.z
	local out = sqrt(dx * dx + dz * dz)
	if now < jet.ends or now < jet.rests or share < 0.5 or out > T.To + 400 then
		return
	end
	local side, sight = math.atan2(dz, dx), workspace.CurrentCamera.CFrame.LookVector
	for _ = 1, T.Tries do
		local turn = side + rng:NextNumber(-T.Reach[1], T.Reach[1])
		local r = clamp(out + rng:NextNumber(-T.Reach[2], T.Reach[3]), T.From, T.To)
		local x, z = whirl.x + cos(turn) * r, whirl.z + sin(turn) * r
		local _, foam = SeaWhirl.shape(whirl, x, z, now)
		if foam >= T.Foam then
			local from = Vector3.new(x, Sea.height(x, z, now) + 1.5, z)
			local to = from - eye
			if to.Magnitude > T.Near and to:Dot(sight) > T.View * to.Magnitude then
				local speed = min(whirl.stream / r, whirl.streamMost) + T.Over
				local inward = Vector3.new(-cos(turn), 0, -sin(turn))
				local fly = Vector3.new(-sin(turn) * speed, T.Up, cos(turn) * speed) + inward * T.In
				local blow = rng:NextNumber(T.Blow[1], T.Blow[2])
				jet.r, jet.ends, jet.turn = r, now + blow, turn + blow / turned * TAU
				jet.at.WorldCFrame = CFrame.lookAt(from, from + fly)
				jet.emitter.Speed = NumberRange.new(fly.Magnitude * 0.88, fly.Magnitude * 1.1)
				jet.emitter.Acceleration = inward * (speed * speed / r) + Vector3.new(0, -T.Fall, 0) -- bent round the hole and down its wall
				jet.emitter.Enabled = true
				return
			end
		end
	end
end

local function stepLid(eye: Vector3, now: number, share: number)
	local L = CFG.Lid
	local _, colour = sky.cloudLook()
	local tone: Color3 = colour or Theme.Sky.Clouds.Storm
	local lit = L.Tone * (1 + CFG.Lightning.Glow.Lift * glowLeft)
	tone = Color3.new(min(tone.R * lit, 1), min(tone.G * lit, 1), min(tone.B * lit, 1))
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

-- Where a strike stands: the way the player looks (and a little aside), on the far side of the hole.
local function strikePlace(eye: Vector3, s: Strike): (number, number)
	local look = workspace.CurrentCamera.CFrame.LookVector
	local turn = math.atan2(look.Z, look.X) + s.aside
	local ax, az = cos(turn), sin(turn)
	local px, pz = eye.X - whirl.x, eye.Z - whirl.z
	local b = px * ax + pz * az
	local under = b * b - px * px - pz * pz + s.away * s.away
	local far = max(if under > 0 then sqrt(under) - b else 0, 700)
	return eye.X + ax * far, eye.Z + az * far
end

local function stepLightning(eye: Vector3, now: number, dt: number, share: number)
	local L = CFG.Lightning
	local G = L.Glow
	if glow and glowLeft > 0 then
		glowLeft = max(glowLeft - dt / G.Fade, 0)
		glow.image.ImageTransparency = 1 - glowMost * glowLeft * glowLeft
	end
	local slot = floor(now / L.Slot)
	if slot ~= slotSeen then
		slotSeen = slot
		waiting = WhirlStorm.strike(slot)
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
	local x, z = strikePlace(eye, s)
	sky.flash(L.Power[n] * share, L.Direct[n] * share)
	if glow then
		local at = Vector3.new(x, G.Height, z)
		glow.part.Size = Vector3.new(G.Wide[n], G.Wide[n] * G.Aspect, 0.05)
		glow.part.CFrame = CFrame.lookAt(at, Vector3.new(eye.X, at.Y, eye.Z))
		glowLeft, glowMost = 1, G.Alpha[n] * share * glowShare
		glow.image.ImageTransparency = 1 - glowMost
	end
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
	stepRain(eye, WindField.vector(eye.X, eye.Z), dt, now, share)
	stepTorn(eye, now, share)
	stepLid(eye, now, share)
	if share > 0 then
		stepLightning(eye, now, dt, share)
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
	end, CFG.Exposure)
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
