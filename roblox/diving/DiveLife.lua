--!strict
-- Purpose: life in the sea that is only looked at: schools of fish and jellyfish that carry their own light, seen by divers and from a ship above.
-- Dependencies: DiveConfig.Life, DiveGround.bank, DiveSites, DivePlaces, ElysiumTheme.Dive.Life, QualityService, Sea, SeaClear.tone and SeaRender.below (optional: what a ship sees of it); ReplicatedStorage.DiveMeshes (Fish, JellyBell, JellyArms1..3). Client only.
-- Public: step(dt, now, under), count() -> fish, jellies; fromAbove(colour, shines, x, y, z, under, now) -> the colour a ship sees; maths: beat(t, seed) -> draws together 0..1, pushed on; swim(school, k, t) -> position; hash(a, b), ride(y, bed, level); home(i, j) -> what lives in a square of the sea.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Ground = require(here:WaitForChild("DiveGround")) :: any
local Places = require(here:WaitForChild("DivePlaces")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local LIFE = Config.Life

local Life = {}

export type School = { x: number, y: number, z: number, wide: number, round: number, turn: number, seed: number, size: number, light: boolean, kind: Kind, rise: { number }? }
-- way = how they go: ring (a mill round one spot), stream (a long ribbon that passes), hug (low over the ground, up and down with it), hang (a still column), dart (rushes and rests). shape = times the plain fish; tone = of Theme.Dive.Life.Shoals
export type Kind = { way: string, shape: Vector3, tone: string, size: number?, trail: number? }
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
	if not Sea.covers(x, z) or Sites.kept(x, z, 20) or Places.on() and Places.near(x, z, 45) then -- a built place has its own fish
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
		-- some just under the surface, where a ship sees them; the rest where a diver is
		local where = hash(i, j + 4)
		local y = if where < LIFE.High then -(14 + 12 * hash(i + 1, j)) elseif where < LIFE.High + (if reef or bed < LIFE.Night then LIFE.MiddleReef else LIFE.Middle) then bed + 25 + 14 * hash(i + 1, j) else bed + 10 + 12 * hash(i + 1, j)
		local deep = bed < LIFE.Night and y < LIFE.Night
		local own = if deep then LIFE.Kinds.night else LIFE.Kinds[Sea.region(x, z)] or LIFE.Kinds.orchard
		local kind: Kind = own[if y > bed + 23 then 1 else 2]
		local rise: { number }? = nil
		local round = 14 + 10 * hash(j + 2, i)
		if kind.way == "hug" then -- the ground under their round, asked once
			if reef then -- among the corals: over the thickest of nine spots in this square
				local most, mx, mz = Ground.bank(x, z), x, z
				for k = 1, 8 do
					local px, pz = x + math.cos(k * 2.4) * k * 3.2, z + math.sin(k * 2.4) * k * 3.2
					local b = Ground.bank(px, pz)
					if b > most then
						most, mx, mz = b, px, pz
					end
				end
				x, z = mx, mz
				bed = Sites.floor(x, z, Sea.bed(x, z))
				round *= 0.55
			end
			local r = round
			local heights: { number } = {}
			rise = heights
			for k = 1, 8 do
				local a = (k - 1) * math.pi / 4
				local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
				heights[k] = Sites.floor(px, pz, Sea.bed(px, pz)) - bed
			end
			y = bed + (if reef then 8.5 else 6.5)
			wide *= 0.7
		end
		home.school = {
			kind = kind, rise = rise,
			x = x, y = math.max(math.min(y, -14), bed + 6), z = z, wide = wide, round = round,
			turn = (0.2 + 0.12 * h) * (if hash(i, j + 8) < 0.5 then -1 else 1), seed = hash(i + 11, j) * 100, size = 0.6 + 0.6 * hash(i, j + 1), light = hash(j + 6, i) < (if deep then LIFE.LitNight else LIFE.LitSchools),
		}
	end
	local n = if hash(i + 21, j) < (if reef then LIFE.BloomsReef elseif bed < LIFE.Night then LIFE.BloomsNight else LIFE.Blooms) then 3 + math.floor(4 * hash(i, j + 21)) else 0 -- one large, the others small, close together
	for k = 1, n do
		local a, b, c = hash(i + k, j + 31), hash(j + k, i + 37), hash(i + k * 3, j + k)
		local r = if reef then (if k == 1 then 4.5 + 2.5 * a else 2.6 + 1.4 * c) elseif k == 1 then 3 + 3 * a else 0.9 + 1.8 * c * a
		local down = if reef then math.max(10 + 16 * b, 6.5 + r) else math.max(LIFE.Deepest * (0.12 + 0.88 * b), 13 + r) -- on a reef a ship sees them; everywhere the top stays in the water while they rise and sink
		if bed < LIFE.Night and k > 1 then -- in the dark all but the largest hang low, where a diver meets them
			down = -bed - 11 - r - 22 * b
		end
		table.insert(home.jellies, { x = x + (a - 0.5) * 38, y = math.max(bed + 9, -down), z = z + (c - 0.5) * 38, r = r, seed = (a + b + c) * 50, tint = if reef or bed < LIFE.Night then 1 + k % 2 else 1 + math.floor(h * 2.999) })
	end
	return home
end

function Life.tone(s: School): Color3
	return s.kind and Theme.Dive.Life.Shoals[s.kind.tone] or Theme.Dive.Life.Fish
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
	local way = s.kind and s.kind.way or "ring"
	local u = t - a * LIFE.Trail * (s.kind and s.kind.trail or 1) -- each follows the same way a little later than the one before it
	local w = s.turn * u + s.seed
	local v = u * 0.9 + c * 6.28
	if way == "stream" then -- one long ribbon on a wide bent road
		w = s.turn * 0.55 * u + s.seed
		local r = s.round * 2.3 * (1 + 0.22 * math.sin(w * 2.3))
		return Vector3.new(s.x + math.cos(w) * r + (b - 0.5) * s.wide * 0.8, s.y + math.sin(w * 1.7) * 4 + (c - 0.5) * s.wide * 0.45 + math.sin(v) * 0.3, s.z + math.sin(w) * r + (b - 0.5) * s.wide * 0.8)
	elseif way == "hug" then
		local at = (w / (2 * math.pi)) % 1 * 8
		local k0 = math.floor(at)
		local rise = s.rise
		local y = if rise then rise[k0 % 8 + 1] * (1 - at + k0) + rise[(k0 + 1) % 8 + 1] * (at - k0) else 0
		return Vector3.new(s.x + math.cos(w) * s.round + (b - 0.5) * s.wide * 1.7, s.y - 3 + y + c * 3.4 + math.sin(v) * 0.3, s.z + math.sin(w) * s.round + (a - 0.5) * s.wide * 1.7)
	elseif way == "hang" then
		w = s.turn * 0.4 * t + s.seed + a * 6.28
		local r = s.wide * (0.35 + 0.75 * b)
		return Vector3.new(s.x + math.cos(w) * r, s.y + (c - 0.5) * s.wide * 1.9 + math.sin(t * 0.3 + c * 9) * 0.5, s.z + math.sin(w) * r)
	elseif way == "dart" then -- three seconds of rest, then a rush
		local beat = s.turn * u * 1.3
		w = beat - 0.92 * math.sin(beat * 6) / 6 + s.seed
	end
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
				p.Size = Vector3.new(4.6, 3.2, 7) * LIFE.Piece * (s.kind and s.kind.shape or Vector3.one) * (s.size * (s.kind and s.kind.size or 1) * (0.75 + 0.5 * hash(k, s.seed)))
				p.Material = if s.light then Enum.Material.Neon else Enum.Material.SmoothPlastic
				p.Color = if s.light then Life.tone(s):Lerp(Theme.Dive.Life.Glow[1], 0.55) else Life.tone(s)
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
			local own = if s.s.light then Life.tone(s.s):Lerp(glow[1], 0.55) else Life.tone(s.s)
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
	if site and site.glow and not Sites.kept(site.x, site.z, 0) then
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
	if site and site.glow and not Sites.kept(site.x, site.z, 0) then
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
