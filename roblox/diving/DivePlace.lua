--!strict
-- Purpose: brings a place under the sea to life while a diver is near: its meshes, lamps, falling sand, fish, animals and the storm's flash; and says what its water looks like.
-- Dependencies: DivePlaces, SeaAnimal, SeaAnimalLiving, SeaAnimalBlows (when each strikes), SeaAnimalWater (what the water does round them), Sea, ElysiumTheme.Dive.Floor, QualityService; ReplicatedStorage.DivePlaces (Models Place_A .. Place_Q, put there by the arranger). Client only.
-- Public: start(parent), step(dt, now, eye, under), water(x, z) -> water?, share (0..1), standing(id) -> model?, all() -> what stands, bodies() -> { { at, wide } } (the animals in sight: they stand in the light), script(id, act) (the film: act = seconds into the picture, nil ends it), guest(kind, at) (one animal for the F2 menu), count() -> parts.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Places = require(here:WaitForChild("DivePlaces")) :: any
local SeaAnimal = require(here:WaitForChild("SeaAnimal")) :: any
local Moves = require(here:WaitForChild("SeaAnimalMoves")) :: any
local Living = require(here:WaitForChild("SeaAnimalLiving")) :: any
local Blows = require(here:WaitForChild("SeaAnimalBlows")) :: any
local Wet = require(here:WaitForChild("SeaAnimalWater")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Players = game:GetService("Players")
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local Place = {}
local SHOW = {
	Lowest = -1500, -- an eye under this is in the world below
	Range = 170, Fade = 70, -- studs beyond a place's edge at which it is there; at which its water begins
	Lamps = { [0] = 6, 12, 22, 36 }, Lights = { [0] = 0, 2, 4, 6 }, -- soft balls round the lamps; real lights among them
	Fish = { [0] = 24, 60, 110, 170 }, Far = { [0] = 12, 20, 30, 60 }, -- fish in sight; pictures a second for animals beyond Near
	Near = 90, -- studs
	Flash = { 5, 11 }, Day = 0.6, -- how much of a lamp the daylight of a bright place takes: two lights on pale sand burn it white
	Circle = 14, Show = 16, -- a guest's round in studs more than half its length; seconds between its blows
	Guests = 3, Stays = 120, -- animals called by the F2 menu, and for how long
	Mist = { [0] = 1, 2, 4, 6 }, -- soft puffs a second over the ground
}
local GLOW = "rbxasset://textures/particles/smoke_main.dds"

type Fish = { part: BasePart, seed: number }
type Live = {
	place: any, model: Model, spot: { x: number, floor: number, z: number }, wet: Folder, roofs: { BasePart }, under: boolean, animals: { any }, seeds: { number }, shoals: { { data: any, fish: { Fish } } }, tone: Color3, bolts: { BasePart }, flash: PointLight?, nextFlash: number, due: number,
}
local live: { [string]: Live } = {}
local folder: Instance
local asked: number? -- the clock of the last step
local scripted: { id: string, at: number }?
local parts, frames = {} :: { BasePart }, {} :: { CFrame }
local slow = 0
local called = "" -- the menu's last call: kind and number
local guests: { any } = {}

local function hash(a: number, b: number): number
	local v = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - math.floor(v)
end

local function spot(place: any, at: Vector3, holder: Instance): Attachment
	local a = Instance.new("Attachment")
	a.Position = place.cf * at
	a.Parent = holder
	return a
end

---------------------------------------------------------------------- lamps: a soft ball of light round each, a real light on the strongest

local function lamps(place: any, holder: BasePart, level: number)
	for i, l in place.lamps or {} do
		if i > SHOW.Lamps[level] then
			break
		end
		local a = spot(place, l[1], holder)
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.LightEmission, e.LightInfluence, e.LockedToPart = GLOW, 1, 0, true
		e.Color, e.Size = ColorSequence.new(l[2]), NumberSequence.new(l[3] * 1.15)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 1 - 0.34 * l[4]), NumberSequenceKeypoint.new(0.7, 1 - 0.34 * l[4]), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Rate, e.Speed = NumberRange.new(3), 1, NumberRange.new(0)
		e.Parent = a
		if i <= SHOW.Lights[level] and l[3] > 2 then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = l[2], math.clamp(l[3] * 2, 8, 40), 1.6 * l[4] * (1 - SHOW.Day * place.water.light), false
			light.Parent = a
		end
	end
end

---------------------------------------------------------------------- sand that falls over an edge: two soft bands, one in the other, and dust where it lands

local function sand(place: any, holder: BasePart, level: number)
	for i, s in place.sand or {} do
		local from, to = spot(place, s[1], holder), spot(place, s[2], holder)
		for k = 1, if level > 0 then 2 else 1 do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments = from, to, true, 1
			b.Width0, b.Width1 = s[3] * (if k == 1 then 1.7 else 0.8), s[3] * (if k == 1 then 1.0 else 0.35)
			b.Color, b.LightInfluence, b.LightEmission = ColorSequence.new(if k == 1 then s[4] else s[5]), 0.7, 0
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 0.95) })
			b.Parent = holder
		end
		if level > 0 then
			local grains = Instance.new("ParticleEmitter")
			local long = (s[1] - s[2]).Magnitude
			grains.Texture, grains.Color, grains.LightInfluence = GLOW, ColorSequence.new(s[5]), 0.8
			grains.Size, grains.Transparency = NumberSequence.new(s[3] * 0.35, s[3] * 0.8), NumberSequence.new(0.55, 1)
			grains.Speed, grains.Lifetime = NumberRange.new(5, 8), NumberRange.new(math.clamp(long / 7, 1, 6))
			grains.EmissionDirection, grains.SpreadAngle, grains.Rate = Enum.NormalId.Bottom, Vector2.new(4, 4), 1.5 + level + i % 2
			grains.Parent = from
		end
	end
end

-- mist that lies on the ground: a few very soft puffs, seldom renewed
local function mist(place: any, holder: BasePart, level: number)
	local m = place.water.mist
	if not m then
		return
	end
	local bank = Instance.new("Part")
	bank.Name, bank.Anchored, bank.CanCollide, bank.CanTouch, bank.CanQuery, bank.Transparency = "Mist", true, false, false, false, 1
	bank.Size, bank.CFrame = Vector3.new(150, 1, 150), place.cf * CFrame.new(0, m.high * 0.7, 0)
	bank.Parent = holder
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.LightInfluence = GLOW, ColorSequence.new(m.tone), 0.4
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.Size, e.Squash = NumberSequence.new(m.high * 5), NumberSequence.new(-0.6)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1 - 0.4 * m.strong), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Rate, e.Speed = NumberRange.new(9, 13), SHOW.Mist[level], NumberRange.new(0.3)
	e.Parent = bank
end

---------------------------------------------------------------------- fish: one small mesh in two tones per shoal

local kept: { [string]: BasePart } = {} -- one mesh for each pair of tones, made once

local function fishMesh(back: Color3, belly: Color3): BasePart?
	local key = tostring(back) .. "|" .. tostring(belly)
	if kept[key] then
		return kept[key]:Clone()
	end
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local b, w = mesh:AddColor(back, 1), mesh:AddColor(belly, 1)
	local function p(x: number, y: number, z: number): number
		return mesh:AddVertex(Vector3.new(x, y, z))
	end
	local nose, up, down, tail, high, low = p(0, 0, -0.5), p(0, 0.2, -0.08), p(0, -0.2, -0.08), p(0, 0, 0.3), p(0, 0.2, 0.52), p(0, -0.2, 0.52)
	for side = -1, 1, 2 do
		local flank = p(0.09 * side, 0, -0.12)
		for _, f in { { nose, up, flank, b }, { up, tail, flank, b }, { nose, flank, down, w }, { flank, tail, down, w } } do
			local id = if side > 0 then mesh:AddTriangle(f[1], f[2], f[3]) else mesh:AddTriangle(f[1], f[3], f[2])
			mesh:SetFaceColors(id, { f[4], f[4], f[4] })
		end
	end
	mesh:SetFaceColors(mesh:AddTriangle(tail, high, low), { b, b, w })
	-- a finished mesh of fixed size only costs the memory it uses; a growing one reserves the largest size, and others go without
	local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(mesh), { FixedSize = true })
	if slimmed and slim then
		mesh:Destroy()
		mesh = slim
	end
	local ok, made = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("DivePlace: no fish:", made)
		return nil
	end
	local part = made :: MeshPart
	part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow, part.DoubleSided = "Fish", true, false, false, false, false, true
	part.Material = Enum.Material.SmoothPlastic
	kept[key] = part
	return part:Clone()
end

local function shoals(l: Live, level: number)
	local left = SHOW.Fish[level]
	for i, data in l.place.fish or {} do
		local n = math.min(data.n, left)
		left -= n
		local one = if n > 0 then fishMesh(data.back, data.belly) else nil
		if one then
			local fish = {}
			for k = 1, n do
				local p = if k == 1 then one else one:Clone()
				p.Size = p.Size * data.long * (0.8 + 0.5 * hash(k, i))
				p.Parent = l.wet
				fish[k] = { part = p, seed = k + i * 100 }
			end
			table.insert(l.shoals, { data = data, fish = fish })
		end
	end
end

-- A shoal goes round its place slowly; each fish keeps its own spot in it and wanders about that.
-- `with` = the animal it keeps to: then it is swept round that body, closer and further, always a little late on its turns.
local function fishAt(l: Live, data: any, seed: number, t: number, now: number): Vector3
	local place = l.place
	local a, b, c = hash(seed, 1) - 0.5, hash(seed, 2) - 0.5, hash(seed, 3) - 0.5
	local host = data.with and l.animals[data.with]
	if host and host.seen then
		local turn = a * 12.6 + t * (0.32 + 0.16 * b) + math.sin(t * 0.43 + seed) * 0.5
		local out = data.spread.Y + data.spread.Z * (c + 0.5) + math.sin(t * 0.9 + seed * 2) * 0.8
		local along = (b * 2 + 0.25 * math.sin(t * 0.37 + seed)) * data.spread.X
		return host.seen * Vector3.new(along, math.sin(turn) * out, math.cos(turn) * out) + host.going * (t - now)
	end
	local round = t * 0.07 + data.yaw
	local way = Vector3.new(math.cos(round) * 9, math.sin(t * 0.21 + data.yaw) * 1.5, math.sin(round) * 7)
	local own = Vector3.new(a * 3 + math.sin(t * 0.5 + seed) * 0.25, b * 3 + math.sin(t * 0.7 + seed * 2) * 0.2, c * 3 + math.cos(t * 0.4 + seed) * 0.25)
	return place.cf * (data.at + way + own * data.spread)
end

---------------------------------------------------------------------- a place comes and goes

local function bring(place: any)
	local store = ReplicatedStorage:FindFirstChild("DivePlaces")
	local source = store and store:FindFirstChild("Place_" .. place.id)
	if not source or not source:IsA("Model") then
		return
	end
	local level = Quality.GetLevel()
	local model = source:Clone()
	model:PivotTo(place.cf)
	local holder = Instance.new("Part") -- lamps and sand hang on it
	holder.Name, holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.Transparency, holder.Size = "Glows", true, false, false, false, 1, Vector3.one
	holder.CFrame = CFrame.new(0, 0, 0)
	-- the glows, the fish and the ice overhead are there only for an eye under water: from above a place is a shape and no more
	local wet = Instance.new("Folder")
	wet.Name = "Wet"
	holder.Parent = wet
	local l: Live = { place = place, model = model, spot = { x = place.x, floor = place.y, z = place.z }, wet = wet, roofs = {}, under = false, animals = {}, seeds = {}, shoals = {}, tone = (Theme.Dive.Floor[Sea.region(place.x, place.z)] or Theme.Dive.Floor.orchard):Lerp(place.water.tones[1], 0.4), bolts = {}, flash = nil, nextFlash = 0, due = 0 }
	for _, p in model:GetChildren() do
		if p:GetAttribute("Flash") then
			table.insert(l.bolts, p :: BasePart)
		elseif p:GetAttribute("Roof") then
			table.insert(l.roofs, p :: BasePart)
			p.Transparency = 1
		end
	end
	if #l.bolts > 0 then
		local a = Instance.new("Attachment")
		a.Position = l.bolts[1].Position
		a.Parent = holder
		local flash = Instance.new("PointLight")
		flash.Range, flash.Brightness, flash.Shadows, flash.Enabled = 60, 5, false, false
		flash.Parent = a
		l.flash = flash
	end
	lamps(place, holder, level)
	sand(place, holder, level)
	mist(place, holder, level)
	model.Parent = folder
	live[place.id] = l
	for i, data in place.animals do
		local animal = SeaAnimal.new(data.kind, model, data.size)
		if animal then
			local seed = Blows.seed(place, i)
			table.insert(l.animals, { index = i, body = animal, data = data, road = Blows.road(place, i), life = Living.new(data.kind, seed, data.size) })
			table.insert(l.seeds, seed)
		end
	end
	task.spawn(shoals, l, level)
end

local dry: (any) -> ()
local function send(id: string)
	local l = live[id]
	live[id] = nil
	for _, a in l.animals do
		dry(a)
		a.body:destroy()
	end
	l.wet:Destroy()
	l.model:Destroy()
end

local function dip(l: Live, under: boolean)
	l.under = under
	l.wet.Parent = if under then l.model else nil
	for _, p in l.roofs do
		p.Transparency = if under then 0 else 1
	end
end

local function flashes(l: Live, now: number)
	if #l.bolts == 0 then
		return
	end
	if now > l.nextFlash + 0.45 then
		l.nextFlash = now + SHOW.Flash[1] + (SHOW.Flash[2] - SHOW.Flash[1]) * hash(math.floor(now), 3)
	end
	local t = now - l.nextFlash
	if scripted and scripted.id == l.place.id then
		t = (scripted.at + 1) % 4.5 - 1 -- on film it can be counted on
	end
	local on = t > 0 and (t < 0.09 or (t > 0.15 and t < 0.42)) -- a short one, then the long one; never faster, for eyes that can't bear flicker
	for _, b in l.bolts do
		b.Transparency = if on then 0 else 1
	end
	if l.flash then
		l.flash.Enabled = on
	end
end

-- On film an animal goes straight, so that it stands in the middle of the picture at the right second.
local function straight(l: Live, a: any): any
	if not a.film then
		local data = a.data
		local at, drift = l.place.cf * data.at, l.place.cf:VectorToWorldSpace(data.drift)
		local way = if drift.Magnitude > 0.1 then drift.Unit else at.RightVector
		a.film = Living.road({ at.Position - way * 60, at.Position - way * 20, at.Position + way * 20, at.Position + way * 60 }, false)
	end
	return a.film
end

-- The water round the animals that are near: made when one comes near, taken away when it has gone.
local bodies: { { at: Vector3, wide: number } } = {}
local wetted = 0
local probe = RaycastParams.new()
probe.FilterType = Enum.RaycastFilterType.Include
local function water(a: any, model: Instance, floor: number?, tone: Color3?, seed: number, open: boolean?, now: number, act: number?, eye: Vector3, where: CFrame, turns: { { number } })
	local size = a.data and a.data.size or 1
	local far = (where.Position - eye).Magnitude
	if far < 160 then
		table.insert(bodies, { at = where.Position, wide = Moves[a.body.kind].long * 0.3 * size })
	end
	if not a.water then
		if far > Wet.Near or wetted >= Wet.Most[Quality.GetLevel()] then
			return
		end
		a.water = Wet.new(a.body.kind, size, folder)
		wetted += 1
	elseif far > Wet.Gone then
		a.water:destroy()
		a.water = nil
		wetted -= 1
		return
	end
	if floor and now > (a.probed or 0) then
		a.probed = now + 0.3
		probe.FilterDescendantsInstances = { model }
		local p = where.Position
		local found = workspace:Raycast(p, Vector3.new(0, -24, 0), probe)
		a.ground = if found then found.Position.Y else floor
		a.life.ground = a.ground -- legs reach for it
	end
	local char = Players.LocalPlayer.Character
	local lamp = char and char:GetAttribute("DiveLamp")
	a.water:step(a.life, where, turns, now, act, seed, open, a.ground, tone, type(lamp) == "number" and lamp > now, eye)
end

function dry(a: any)
	if a.water then
		a.water:destroy()
		a.water = nil
		wetted -= 1
	end
end

function Place.bodies(): { { at: Vector3, wide: number } }
	return bodies
end

local function animals(l: Live, now: number, eye: Vector3, under: boolean)
	local film = if scripted and scripted.id == l.place.id then scripted.at else nil
	local every = 0
	local far = (Vector3.new(l.place.x, l.place.y, l.place.z) - eye).Magnitude > SHOW.Near + Places.Radius
	if far and not film then
		if now < l.due then
			return
		end
		every = 1 / SHOW.Far[Quality.GetLevel()]
		l.due = now + every
	end
	for i, a in l.animals do
		local data, seed, life = a.data, l.seeds[i], a.life
		local t, act, road = now, nil :: number?, a.road
		if film then
			if not life.towed then
				life:tow(data.drift.Magnitude, 60, Places.Mid)
			end
			t, road = film, straight(l, a)
			act = film - Places.Mid - 1.2 - (i - 1) * 1.7
		else
			if life.towed then
				life:tow()
			end
			act = Blows.act(a.index, seed, now, data.kind)
			life.due = math.max(0, -(act :: number))
		end
		act = if act and act > 0 and act < SeaAnimal.seconds(data.kind) then act else nil
		local where, turns = life:step(road, t, every, if under and not film then eye else nil, act, SeaAnimal)
		a.body:show(where, turns)
		-- what swims with it follows its middle softly: where that is, and how fast it goes
		local seen, since = a.seen, now - (a.seenAt or now)
		a.seenAt = now
		if seen and since >= 0 and since < 0.5 and (seen.Position - where.Position).Magnitude < 25 then
			if since > 0 then
				local after = seen:Lerp(where, 1 - math.exp(-since * 1.6))
				a.going = a.going:Lerp((after.Position - seen.Position) / since, 1 - math.exp(-since * 3))
				a.seen = after
			end
		else
			a.seen, a.going = where, Vector3.zero
		end
		if under or l.place.open then
			water(a, l.model, l.place.y, l.tone, seed, l.place.open and not film, now, act, eye, where, turns)
		else
			dry(a)
		end
	end
end

function Place.standing(id: string): Model?
	return live[id] and live[id].model
end

function Place.all(): { [string]: { model: Model, spot: any } }
	return live :: any
end

function Place.guest(kind: string, at: Vector3)
	while #guests >= SHOW.Guests do
		local old = table.remove(guests, 1) :: any
		dry(old)
		old.body:destroy()
	end
	local body = SeaAnimal.new(kind, folder, 1)
	if body then
		local now = asked or 0
		local round, points = Moves[kind].long * 0.5 + SHOW.Circle, {} -- it swims past the spot it was called to, round a middle beyond it
		for k = 0, 11 do
			local a = k / 12 * 2 * math.pi
			points[k + 1] = at + Vector3.new(math.cos(a) * round * 1.25, math.sin(a + 1) * 2, math.sin(a) * round - round)
		end
		table.insert(guests, { body = body, road = Living.road(points, true), life = Living.new(kind, #kind, 1), from = now, gone = now + SHOW.Stays })
	end
end

local function stepGuests(now: number, eye: Vector3?)
	for i = #guests, 1, -1 do
		local g = guests[i]
		if now > g.gone then
			dry(g)
			g.body:destroy()
			table.remove(guests, i)
		else
			local t = now - g.from
			local act = t % SHOW.Show - SHOW.Show / 2
			local blow = if act > 0 and act < SeaAnimal.seconds(g.body.kind) then act else nil
			local where, turns = g.life:step(g.road, t, 0, eye, blow, SeaAnimal)
			g.body:show(where, turns)
			water(g, folder, nil, nil, #g.body.kind, false, now, blow, eye or where.Position, where, turns)
		end
	end
end

function Place.script(id: string?, at: number?)
	scripted = if id and at then { id = id, at = at } else nil
end

function Place.water(x: number, z: number): (any, number)
	local place = Places.near(x, z, SHOW.Fade)
	if not place or not live[place.id] then
		return nil, 0
	end
	local far = math.sqrt((x - place.x) ^ 2 + (z - place.z) ^ 2)
	return place.water, math.clamp((Places.Radius + SHOW.Fade - far) / SHOW.Fade, 0, 1)
end

function Place.step(dt: number, now: number, eye: Vector3, under: boolean)
	asked = now
	slow -= dt
	if slow <= 0 then
		slow = 0.5
		for _, place in Places.List do
			local reach = Places.Radius + SHOW.Range
			local near = Places.on() and eye.Y < 60 and eye.Y > SHOW.Lowest and (place.x - eye.X) ^ 2 + (place.z - eye.Z) ^ 2 < reach * reach
			if near and not live[place.id] then
				bring(place)
				break -- one in half a second
			elseif not near and live[place.id] then
				send(place.id)
			end
		end
		local call, at = ReplicatedStorage:GetAttribute("DiveAnimal"), ReplicatedStorage:GetAttribute("DiveAnimalAt")
		if type(call) == "string" and typeof(at) == "Vector3" and call ~= called then
			called = call
			Place.guest(call:match("%a+") :: string, at)
		end
	end
	table.clear(parts)
	table.clear(frames)
	table.clear(bodies)
	stepGuests(now, if under then eye else nil)
	for _, l in live do
		if l.under ~= under then
			dip(l, under)
		end
		if not under then
			animals(l, now, eye, false)
			continue
		end
		flashes(l, now)
		animals(l, now, eye, true)
		for _, shoal in l.shoals do
			for _, f in shoal.fish do
				local a, b = fishAt(l, shoal.data, f.seed, now, now), fishAt(l, shoal.data, f.seed, now + 0.3, now)
				table.insert(parts, f.part)
				table.insert(frames, CFrame.lookAt(a, b) * CFrame.Angles(0, math.sin(now * 9 + f.seed) * 0.16, 0))
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Place.count(): number
	return #parts
end

function Place.start(parent: Instance)
	folder = parent
	Quality.OnChanged(function()
		for id in table.clone(live) do
			send(id) -- comes back at the new level within a second
		end
	end)
end

return Place
