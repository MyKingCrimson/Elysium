--!strict
-- Purpose: draws a creature's breath (client): the stream from its mouth, what it does to the ground, ice that grows there.
-- Dependencies: StrikeSchools (lends its particles, beams, lights, quality level and loop: start StrikeFX first), BreathData, ObjectPool, WorldTouch (optional).
-- Public: start(), stop(), stats(). Looks only: who is hurt, where and when is the server's.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DATA = require(ReplicatedStorage:WaitForChild("BreathData")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local StrikeSchools = require(ReplicatedStorage:WaitForChild("StrikeSchools")) :: any

local BreathFX = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MAX_DT = 1 / 15
local NAMES = DATA.Attributes

type Patch = { at: Vector3, away: Vector3, born: number, stain: any }
type Point = { part: BasePart, foot: Vector3, turn: CFrame, size: Vector3, born: number, stay: number }

local kit: any = nil
local touchModule: any = nil
local watched: { [Model]: RBXScriptConnection } = {}
local connections: { RBXScriptConnection } = {}
local playing: { [Model]: number } = {}
local breaths, points = 0, 0
local icePool: any = nil

local function lerp(a: number, b: number, t: number): number return a + (b - a) * t end
local function between(range: { number }): number return lerp(range[1], range[2], math.random()) end
local function flat(v: Vector3, other: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 1e-3 then f.Unit else other
end

local function numberOf(model: Model, name: string, default: number): number
	local value = model:GetAttribute(name)
	return if type(value) == "number" and value == value then value else default
end

local function touch(kind: string, at: Vector3, options: any)
	if not touchModule then
		local found = ReplicatedStorage:FindFirstChild("WorldTouch")
		if not found then return end
		touchModule = require(found) :: any
	end
	touchModule.send(kind, at, options)
end

---------------------------------------------------------------------------
-- Ice
---------------------------------------------------------------------------
local function newPoint(): Instance
	local part = Instance.new("CornerWedgePart")
	part.Name = "BreathIce"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function growIce(row: any, list: { Point }, at: Vector3, normal: Vector3, away: Vector3, radius: number, now: number)
	local ice = row.Ice
	local level = kit.host.level()
	for _ = 1, ice.Per[level] do
		if points >= ice.Count[level] then return end
		points += 1
		local high = between(if math.random() < ice.LargeShare then ice.Large else ice.Small)
		local a, d = math.random() * 2 * math.pi, radius * math.sqrt(math.random())
		local x, z = at.X + math.cos(a) * d, at.Z + math.sin(a) * d
		local foot = Vector3.new(x, at.Y - ((x - at.X) * normal.X + (z - at.Z) * normal.Z) / normal.Y, z)
		-- its own axis, tipped away from the breath and a little to one side
		local tilt = math.rad(between(ice.Lean))
		local way = flat(away + away:Cross(UP) * (math.random() - 0.5), away)
		local axis = (UP * math.cos(tilt) + way * math.sin(tilt)).Unit
		local side = axis:Cross(way).Unit
		local turn = CFrame.fromMatrix(Vector3.zero, side, axis)
		local part = icePool:take() :: BasePart
		part.Color = ice.Colors[1]:Lerp(ice.Colors[2], math.random())
		part.Material = ice.Material
		part.Transparency = 1
		part.Parent = kit.host.folder()
		local thick = high * between(ice.Slim)
		table.insert(list, { part = part, foot = foot, turn = turn, size = Vector3.new(thick, high, thick), born = now + math.random() * ice.Wait, stay = between(ice.Stay) })
	end
end

-- Moves only what grows or sinks; a point that stands costs nothing. Returns whether any is left.
local function keepIce(row: any, list: { Point }, now: number): boolean
	local ice = row.Ice
	for i = #list, 1, -1 do
		local p = list[i]
		local t = now - p.born
		if t < 0 then continue end
		if t > p.stay + ice.Sink then
			icePool:give(p.part)
			points -= 1
			table.remove(list, i)
		elseif t < ice.Grow + 0.1 or t > p.stay then
			local up = math.clamp(t / ice.Grow, 0, 1)
			up = 1 - (1 - up) ^ 3
			local down = math.clamp((t - p.stay) / ice.Sink, 0, 1)
			local size = Vector3.new(p.size.X * (0.5 + 0.5 * up), math.max(0.05, p.size.Y * up), p.size.Z * (0.5 + 0.5 * up))
			p.part.Size = size
			p.part.CFrame = p.turn + p.foot + p.turn.UpVector * (size.Y * (0.46 - down))
			p.part.Transparency = lerp(ice.Clear, 1, down)
		end
	end
	return #list > 0
end

local function giveStain(link: any)
	link.beam.LightInfluence = 0 -- as the strikes expect it
	kit.giveAll({ link })
end

---------------------------------------------------------------------------
-- One breath
---------------------------------------------------------------------------
local function play(model: Model)
	local mouth = model:FindFirstChild(DATA.Mouth, true)
	local row = DATA.Rows[model:GetAttribute(NAMES.Kind)]
	local camera = workspace.CurrentCamera
	if not (row and mouth and mouth:IsA("Attachment") and camera) then return end
	if (camera.CFrame.Position - mouth.WorldPosition).Magnitude > DATA.Far then return end
	if breaths >= DATA.Breaths[kit.host.level()] then return end
	local first = numberOf(model, NAMES.Start, 0)
	if workspace:GetServerTimeNow() >= numberOf(model, NAMES.End, 0) then return end
	breaths += 1
	playing[model] = first
	local reach, width = numberOf(model, NAMES.Reach, DATA.Reach), numberOf(model, NAMES.Width, DATA.Width)
	local t0 = os.clock()
	local blowing = true
	local patches: { Patch } = {}
	local ice: { Point } = {}
	local iceLit = false
	local looked, streamed, rolled, smoked, flamed, rimed = 0, 0, 0, 0, 0, 0
	local from, way = mouth.WorldPosition, mouth.WorldCFrame.LookVector
	local landing, normal, long = from + way * reach, UP, reach
	local landedAt: number? = nil
	local ignore: { Instance } = { model, kit.host.folder() }

	kit.shine(row, function(): Vector3?
		return if blowing then from:Lerp(landing, 0.6) + UP * 2 else nil
	end, true)

	local function patch(at: Vector3, now: number)
		for _, other in patches do
			if ((other.at - at) * FLAT).Magnitude < width * row.Step then return end
		end
		local hit = kit.host.ray(at + UP * 8, -UP * 20, table.clone(ignore))
		if not hit then return end
		local away = flat(way, Vector3.xAxis)
		local up = if hit.Normal.Y > 0.4 then hit.Normal else UP
		local stain = kit.takeLink(kit.image("StrikeGlow"), row.Stain, 0, 0, 1)
		table.insert(patches, { at = hit.Position, away = away, born = now, stain = stain })
		-- a soft round patch that lies on the slope
		local along = (away - up * away:Dot(up)).Unit
		local across = along:Cross(up)
		local half = width * row.Step * 1.4
		local base = hit.Position + up * 0.07
		stain.a0.WorldCFrame = CFrame.fromMatrix(base - along * half, along, across)
		stain.a1.WorldCFrame = CFrame.fromMatrix(base + along * half, along, across)
		stain.beam.FaceCamera = false
		stain.beam.LightInfluence = row.StainLit -- lies on the ground, so it is as dark as the ground at night
		stain.beam.Width0, stain.beam.Width1 = half * 2, half * 2
		stain.beam.Transparency = NumberSequence.new(1)
		stain.beam.Enabled = true
		touch(row.Touch, hit.Position, { Size = half, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
		if row.Ice then
			growIce(row, ice, hit.Position, up, away, half * 0.85, now)
			if #ice > 0 and not iceLit then -- a faint light among the points, or they are black shapes at night
				iceLit = true
				kit.shine(row.Ice, function(): Vector3? return if #ice > 0 and os.clock() < t0 + row.Ice.Stay[1] then patches[1] and patches[1].at + UP * 3.5 else nil end, true)
			end
		end
	end

	-- what the breath passes over: the ground under its low part, and around the place where it lands
	local function look(now: number)
		local t = now - t0
		local hit = kit.host.ray(from, way * reach, table.clone(ignore))
		long = if hit then (hit.Position - from).Magnitude else reach
		landing = from + way * long
		normal = if hit and hit.Normal.Y > 0.4 then hit.Normal else UP
		local front = math.min(long, row.Speed * t)
		if front >= long and not landedAt then landedAt = now end
		local floor = kit.host.ray(from, -UP * 60, table.clone(ignore))
		local under = if floor then floor.Position.Y else landing.Y
		local d = width * 0.8
		while d <= front do
			local p = from + way * d
			if p.Y - lerp(under, if hit then hit.Position.Y else under, d / long) < row.Low * (0.3 + 0.7 * d / long) then patch(p, now) end -- it widens on its way
			d += width * 0.85
		end
		local landed = landedAt
		if landed and hit then
			patch(landing, now)
			local far = width * math.min(0.95, row.Spread * (now - landed))
			if far > width * 0.3 then
				for _ = 1, 5 do
					local a = math.random() * 2 * math.pi
					patch(landing + Vector3.new(math.cos(a), 0, math.sin(a)) * (far * math.sqrt(math.random())) + flat(way, Vector3.xAxis) * (far * 0.4), now)
				end
			end
		end
	end

	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			local level = kit.host.level()
			if blowing and (not mouth:IsDescendantOf(workspace) or now - t0 > DATA.Longest or workspace:GetServerTimeNow() >= numberOf(model, NAMES.End, 0)) then
				blowing = false
				if playing[model] == first then playing[model] = nil end
			end
			if blowing then
				from, way = mouth.WorldPosition, mouth.WorldCFrame.LookVector
				if now - looked >= DATA.Look then
					looked = now
					look(now)
				end
				local thin = lerp(0.25, 1, math.clamp((numberOf(model, NAMES.End, 0) - workspace:GetServerTimeNow()) / DATA.Tail, 0, 1))
				streamed += row.Rate[level] * dt
				while streamed >= 1 do
					streamed -= 1
					kit.burst(row, row.Stream, from + way * (math.random() * 1.5 - row.Behind), way, Vector3.zero, 1, thin)
				end
				rolled += row.RollRate[level] * dt
				while rolled >= 1 do
					rolled -= 1
					if #patches == 0 then continue end
					-- the newest ground is where the breath is now
					local p = patches[math.max(1, #patches - math.floor(math.random() ^ 2 * 7))]
					local a = (math.random() - 0.5) * 2 * (if row.Spread > 0 then math.pi * 0.8 else 0.5)
					local go = p.away * math.cos(a) + p.away:Cross(UP) * math.sin(a)
					local names = row.Roll[math.random(#row.Roll)]
					local puff = row.Puffs[names[1]]
					kit.burst(row, names, p.at + go * (width * 0.5 * math.random()) + UP * (puff.Size[2] * row.Lift), (go + UP * 0.12).Unit, Vector3.zero, 1, 1)
				end
				smoked += row.SmokeRate[level] * dt
				while smoked >= 1 do
					smoked -= 1
					kit.burst(row, row.Smoke, from:Lerp(landing, 0.35 + 0.65 * math.random()) + UP * 3, UP, Vector3.zero, 1, 1)
				end
			end
			-- burning ground, shared out over all spots that still burn
			if row.Flames then
				local burning = 0
				for _, p in patches do if now - p.born < row.Burn then burning += 1 end end
				flamed += row.FlameRate[level] * dt * math.min(1, burning / 8)
				while flamed >= 1 do
					flamed -= 1
					local p = patches[math.random(math.max(1, #patches - burning + 1), math.max(1, #patches))]
					if not p then break end
					local old = (now - p.born) / row.Burn
					local a, d = math.random() * 2 * math.pi, width * math.sqrt(math.random())
					local names = row.Flames[if blowing and old < 0.5 and math.random() < 0.5 then 2 else 1] -- the tall ones end with the breath
					kit.burst(row, names, p.at + Vector3.new(math.cos(a) * d, row.Puffs[names[1]].Size[2] * row.Lift, math.sin(a) * d), UP, Vector3.zero, 1, 1)
				end
			end
			for i = #patches, 1, -1 do
				local p = patches[i]
				local t = now - p.born
				if t > row.StainStay + row.StainOut then
					giveStain(p.stain)
					table.remove(patches, i)
				elseif t < 0.5 or t > row.StainStay then
					local shown = math.clamp(t / 0.4, 0, 1) * (1 - math.clamp((t - row.StainStay) / row.StainOut, 0, 1))
					p.stain.beam.Transparency = NumberSequence.new(1 - (1 - row.StainAlpha) * shown)
				end
			end
			if row.Ice and #ice > 0 and not (landedAt and now - landedAt > row.Ice.Stay[1] + 1) then
				rimed += row.Ice.RimeRate[level] * dt * math.min(1, #ice / row.Ice.Count[level] * 1.5)
				while rimed >= 1 do
					rimed -= 1
					local p = ice[math.random(#ice)]
					local middle = patches[1] and patches[1].at or p.foot
					kit.burst(row, row.Ice.Rime, p.foot:Lerp(middle, 0.15) + UP * (1.2 + math.random() * 1.2), UP, Vector3.zero, 1, 1)
				end
			end
			local standing = row.Ice ~= nil and keepIce(row, ice, now)
			return blowing or standing or #patches > 0
		end,
		done = function()
			blowing = false
			for _, p in patches do giveStain(p.stain) end
			table.clear(patches)
			for _, p in ice do
				icePool:give(p.part)
				points -= 1
			end
			table.clear(ice)
			if playing[model] == first then playing[model] = nil end
			breaths -= 1
		end,
	})
end

local function watch(inst: Instance)
	if not inst:IsA("Model") or watched[inst] then return end
	local function begin()
		if playing[inst] ~= numberOf(inst, NAMES.Start, 0) then play(inst) end
	end
	watched[inst] = inst:GetAttributeChangedSignal(NAMES.Start):Connect(begin)
	begin() -- it may be in the middle of one when it comes into sight
end

function BreathFX.start()
	if kit then return end
	kit = StrikeSchools.lend()
	icePool = ObjectPool.new(newPoint, 96)
	table.insert(connections, CollectionService:GetInstanceAddedSignal(DATA.Tag):Connect(watch))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(DATA.Tag):Connect(function(inst: Instance)
		local c = watched[inst :: Model]
		if c then c:Disconnect() end
		watched[inst :: Model] = nil
		playing[inst :: Model] = nil
	end))
	for _, inst in CollectionService:GetTagged(DATA.Tag) do watch(inst) end
end

-- After StrikeFX.stop(), which has ended the breaths that were being drawn.
function BreathFX.stop()
	for _, c in connections do c:Disconnect() end
	table.clear(connections)
	for _, c in watched do c:Disconnect() end
	table.clear(watched)
	table.clear(playing)
	if icePool then icePool:destroy() end
	icePool, kit = nil, nil
	breaths, points = 0, 0
end

function BreathFX.stats(): { breaths: number, ice: number }
	return { breaths = breaths, ice = points }
end

return BreathFX
