--!strict
-- Purpose: the small things around daily life on this client: tools in hands, sparks and straw, smoke from the chimneys and
--   the flicker of the hearth. All of it near the camera only and thinner on the lower quality levels.
-- Dependencies: LifeProps, LifeMaps, LoreUiConfig beside it; QualityService; ReplicatedStorage.LifePropModels (models, optional).
-- Public API: hold(model, tool?, set?): what somebody has in hand and in front of them;
--   along(model, other?, walked, stride): a load shared with somebody in line with them, a tub that sways, a barrel turned by the studs walked; burst(kind, cf): sparks or straw once;
--   town(id): a town whose life has begun; freed(on): the chimneys of the people who are back; step(dt, eye, hourNow).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Props = require(script.Parent:WaitForChild("LifeProps")) :: any
local Maps = require(script.Parent:WaitForChild("LifeMaps")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local M = {}

type Held = { tool: string?, set: string?, made: { BasePart } }
local held: { [Model]: Held } = setmetatable({}, { __mode = "k" }) :: any

local function make(name: string, model: Model): BasePart?
	local def = Props[name]
	local on = model:FindFirstChild(def.part) :: BasePart?
	local folder = ReplicatedStorage:FindFirstChild("LifePropModels")
	local source = def.model and folder and folder:FindFirstChild(def.model)
	if not on or not (source or def.box) then
		return nil
	end
	local p: BasePart
	if source then
		p = source:Clone() :: BasePart
	else
		p = Instance.new("Part")
		p.Size = Vector3.new(table.unpack(def.box.size))
		p.Color = Color3.fromHex(def.box.color)
		p.Material = def.box.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	end
	p.Name = "LifeProp"
	p:SetAttribute("Prop", name)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = on, p
	weld.C0 = CFrame.new(table.unpack(def.at)) * CFrame.Angles(math.rad(def.turn[1]), math.rad(def.turn[2]), math.rad(def.turn[3]))
	weld.Parent = p
	p.Parent = model
	return p
end

function M.hold(model: Model, tool: string?, set: string?)
	local h = held[model]
	if h and h.tool == tool and h.set == set or not h and not tool and not set then
		return
	end
	if h then
		for _, p in ipairs(h.made) do
			p:Destroy()
		end
	end
	local made = {}
	for _, name in ipairs({ tool or "", set or "" }) do
		local p = name ~= "" and make(name, model)
		if p then
			table.insert(made, p)
		end
	end
	held[model] = if tool or set then { tool = tool, set = set, made = made } else nil :: any
end

-- Every frame near the camera, for the loads that do not sit still on the body. walked = studs since they first carried
-- something, stride = where the walk is in its two steps, in radians.
function M.along(model: Model, other: Model?, walked: number, stride: number)
	local h = held[model]
	for _, one in ipairs(h and h.made or {}) do
		local def = Props[one:GetAttribute("Prop")]
		local weld = (def.partner or def.roll) and one:FindFirstChildOfClass("Weld")
		if not weld then
			continue
		end
		local on = weld.Part0 :: BasePart
		if def.roll then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local floor = -on.Size.Y / 2 - (hum and hum.HipHeight or 2)
			weld.C0 = CFrame.new(def.at[1], floor + def.roll, def.at[3]) * CFrame.Angles(-walked / def.roll, 0, 0)
			continue
		end
		local rear = other and other:FindFirstChild(def.part) :: BasePart?
		if rear then
			local at, middle = Vector3.new(table.unpack(def.at)), def.middle
			local a, b = on.CFrame:PointToWorldSpace(at), rear.CFrame:PointToWorldSpace(at)
			local line = CFrame.lookAt(a, a * 2 - b) * CFrame.new(0, 0, middle[3])
			if def.sway then
				line *= CFrame.Angles(math.rad(def.sway[1]) * math.sin(stride * 2), 0, math.rad(def.sway[2]) * math.sin(stride))
			end
			weld.C0 = on.CFrame:ToObjectSpace(line * CFrame.new(middle[1], middle[2], 0))
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Emitters: one per kind for bursts, a few for the chimneys nearest the camera. They sit on an invisible anchored part.
---------------------------------------------------------------------------------------------------------------------
local anchor: Part? = nil
local function attach(name: string): Attachment
	local a = anchor
	if not a then
		a = Instance.new("Part")
		a.Name, a.Anchored, a.Transparency, a.Size = "LifeFx", true, 1, Vector3.one
		a.CanCollide, a.CanTouch, a.CanQuery, a.CastShadow = false, false, false, false
		a.CFrame = CFrame.identity
		a.Parent = workspace
		anchor = a
	end
	local at = Instance.new("Attachment")
	at.Name = name
	at.Parent = a
	return at
end

local function emitter(def: any, parent: Attachment): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = def.Texture
	e.Color = ColorSequence.new(def.Color, def.ColorEnd or def.Color)
	e.Size = NumberSequence.new(def.Size, def.SizeEnd)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, def.Clear), NumberSequenceKeypoint.new(0.6, def.Clear + (1 - def.Clear) * 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(def.Life[1], def.Life[2])
	e.Speed = NumberRange.new(def.Speed[1], def.Speed[2])
	e.SpreadAngle = Vector2.new(def.Spread, def.Spread)
	e.Acceleration = def.Pull
	e.LightEmission, e.LightInfluence = def.Light, 1 - def.Light
	e.Rotation = NumberRange.new(0, 360)
	e.Rate, e.Enabled = 0, false
	e.Parent = parent
	return e
end

local bursts: { [string]: { at: Attachment, e: ParticleEmitter } } = {}
function M.burst(kind: string, cf: CFrame)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - cf.Position).Magnitude > CFG.BurstRange then
		return
	end
	local b = bursts[kind]
	if not b then
		local at = attach(kind)
		b = { at = at, e = emitter(CFG.Bursts[kind], at) }
		bursts[kind] = b
	end
	b.at.WorldCFrame = cf
	b.e:Emit(CFG.Bursts[kind].Count[Quality.GetLevel() + 1])
end

type Chimney = { at: Vector3, size: number, freed: boolean, hours: { number } }
local chimneys: { Chimney } = {}
local fires: { any } = {}
type Plume = { at: Attachment, e: ParticleEmitter, of: Chimney? }
local plumes: { Plume } = {}
local light: { at: Attachment, l: PointLight, of: any }? = nil
local isFreed = false
local lookAt, flickerAt, clock = 0, 0, 0
local rng = Random.new()

function M.town(id: string)
	local map = Maps[id]
	for _, c in ipairs(map.smoke) do
		table.insert(chimneys, { at = Vector3.new(c.x, c.y, c.z), size = c.size, freed = c.freed, hours = c.hours })
	end
	if map.fire then
		table.insert(fires, map.fire)
	end
	lookAt = 0
end

function M.freed(on: boolean)
	isFreed = on
	lookAt = 0
end

local function burning(c: Chimney, hour: number): boolean
	if c.freed and not isFreed then
		return false
	end
	for i = 1, #c.hours, 2 do
		if hour >= c.hours[i] and hour < c.hours[i + 1] then
			return true
		end
	end
	return false
end

-- Which chimneys smoke: the nearest that burn. One that is already smoking keeps its plume, so none jumps to another roof.
local function smoke(eye: Vector3, hour: number)
	local near: { { c: Chimney, d: number } } = {}
	for _, c in ipairs(chimneys) do
		local d = (c.at - eye).Magnitude
		if d < CFG.SmokeRange and burning(c, hour) then
			table.insert(near, { c = c, d = d })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local level = Quality.GetLevel() + 1
	local want: { [Chimney]: boolean } = {}
	for i = 1, math.min(#near, CFG.SmokeMax[level]) do
		want[near[i].c] = true
	end
	for _, p in ipairs(plumes) do
		if p.of and want[p.of] then
			want[p.of] = nil
			p.e.Rate = CFG.Smoke.Rate[level] * p.of.size
		elseif p.of then
			p.of, p.e.Enabled = nil, false
		end
	end
	for c in pairs(want) do
		local free: Plume? = nil
		for _, p in ipairs(plumes) do
			free = free or (not p.of and p or nil)
		end
		if not free then
			local at = attach("Smoke")
			local made: Plume = { at = at, e = emitter(CFG.Smoke, at), of = nil }
			table.insert(plumes, made)
			free = made
		end
		free.of = c
		free.at.WorldCFrame = CFrame.new(c.at)
		free.e.Rate, free.e.Enabled = CFG.Smoke.Rate[level] * c.size, true
	end
end

local function hearth(eye: Vector3)
	for _, f in ipairs(fires) do
		local p = Vector3.new(f.x, f.y, f.z)
		if (p - eye).Magnitude < CFG.SmokeRange then
			local l = light
			if not l then
				local at = attach("Hearth")
				local made = Instance.new("PointLight")
				made.Shadows = false
				made.Parent = at
				l = { at = at, l = made, of = nil }
				light = l
			end
			if l and l.of ~= f then
				l.of = f
				l.at.WorldCFrame = CFrame.new(p)
				l.l.Color, l.l.Range = Color3.fromHex(f.color), f.range
			end
			return
		end
	end
	if light then
		light.at:Destroy()
		light = nil
	end
end

function M.step(dt: number, eye: Vector3, hourNow: () -> number)
	if #chimneys == 0 and #fires == 0 then
		return
	end
	clock += dt
	if clock >= lookAt then
		lookAt = clock + CFG.SmokeSeconds
		smoke(eye, hourNow())
		hearth(eye)
	end
	if light and clock >= flickerAt then
		local f = light.of
		flickerAt = clock + rng:NextNumber(f.flicker[1], f.flicker[2])
		light.l.Brightness = rng:NextNumber(f.brightness[1], f.brightness[2])
	end
end

return M
