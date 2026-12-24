--!strict
-- Purpose: the small things around daily life on this client: tools in hands, sparks and straw, smoke from the chimneys and
--   the flicker of the hearth. All of it near the camera only and thinner on the lower quality levels.
-- Dependencies: LifeProps, LifeActs, LifeMaps, LoreUiConfig beside it; QualityService; ReplicatedStorage.LifePropModels (models, optional).
-- Public API: haul(net, hands, hour, t, eye): a full net on a rope between many hands (LifeData haul), its way up the sand by the hour;
--   hold(model, tool?, set?, more?): what somebody has in hand and in front of them, more = a list of further things (attribute Slot = which one it is);
--   along(model, other?, walked, stride): a load shared with somebody in line with them, a tub that sways, a barrel turned by the studs walked; burst(kind, cf): sparks or straw once;
--   loose(name), plain(name, size, color), seat(name, scale), sizeOf(name): things LifeWork moves; inHand(model): what M.hold gave them;
--   fetch(model, days): a tiny copy of everything somebody has in hand on those days, hidden in their chest: the engine loads a picture only
--     once it is drawn, so without it a tool is grey for its first second (PreloadAsync does not help, tried Dec 24);
--   across(model): a pole between two hands; shutters(hour, now, eye, whereIs): the shop shutters of a street (tag LifeShutter), open by day;
--   town(id): a town whose life has begun; freed(on): the chimneys of the people who are back; step(dt, eye, hourNow).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Props = require(script.Parent:WaitForChild("LifeProps")) :: any
local Acts = require(script.Parent:WaitForChild("LifeActs")) :: any
local Maps = require(script.Parent:WaitForChild("LifeMaps")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local M = {}

type Held = { tool: string?, set: string?, more: { string }?, made: { BasePart } }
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
		p.Material = def.box.glow and Enum.Material.Neon or def.box.wood and Enum.Material.WoodPlanks or Enum.Material.SmoothPlastic
	end
	p.Name = "LifeProp"
	p:SetAttribute("Prop", name)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = on, p
	weld.C0 = CFrame.new(table.unpack(def.at)) * CFrame.Angles(math.rad(def.turn[1]), math.rad(def.turn[2]), math.rad(def.turn[3]))
	if def.stands then
		local hum = model:FindFirstChildOfClass("Humanoid")
		weld.C0 += Vector3.new(0, def.stands - on.Size.Y / 2 - (hum and hum.HipHeight or 2), 0)
	end
	weld.Parent = p
	p.Parent = model
	return p
end

function M.hold(model: Model, tool: string?, set: string?, more: { string }?)
	local h = held[model]
	if h and h.tool == tool and h.set == set and h.more == more or not h and not tool and not set then
		return
	end
	if h then
		for _, p in ipairs(h.made) do
			p:Destroy()
		end
	end
	local made = {}
	local names = { tool or "", set or "" }
	for _, name in ipairs(more or {}) do
		table.insert(names, name)
	end
	for i, name in ipairs(names) do
		local p = name ~= "" and make(name, model)
		if p then
			p:SetAttribute("Slot", i)
			table.insert(made, p)
		end
	end
	held[model] = if tool or set then { tool = tool, set = set, more = more, made = made } else nil :: any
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

local NEAR = 0.05 -- size of the hidden copies
local asked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
function M.fetch(model: Model, days: { any })
	local chest = model:FindFirstChild("UpperTorso") :: BasePart?
	local folder = ReplicatedStorage:FindFirstChild("LifePropModels")
	if asked[model] or not chest or not folder then
		return
	end
	asked[model] = true
	local has: { [string]: boolean } = {}
	local function want(name: string?)
		local def = name and Props[name]
		local source = def and def.model and not has[def.model] and folder:FindFirstChild(def.model)
		if not source then
			return
		end
		has[def.model] = true
		local p = source:Clone() :: BasePart
		p.Name, p.Size = "LifePropSoon", source.Size * NEAR
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, false, true
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = chest, p
		weld.Parent = p
		p.LocalTransparencyModifier = chest.LocalTransparencyModifier -- somebody indoors stays unseen
		p.Parent = model
	end
	local function act(name: string?)
		local a = name and Acts[name]
		if a then
			want(a.tool)
			want(a.set)
			for _, more in ipairs(a.more or {}) do
				want(more)
			end
		end
	end
	for _, day in ipairs(days) do
		for _, stop in ipairs(day) do
			act(stop.act)
			act(Acts[stop.act] and Acts[stop.act].after)
			act(stop.carry and "carry_" .. stop.carry)
		end
	end
end

-- Every frame near the camera: a pole in both hands lies on the line through them.
function M.across(model: Model)
	local h = held[model]
	for _, one in ipairs(h and h.made or {}) do
		local def = Props[one:GetAttribute("Prop")]
		local weld = def.across and one:FindFirstChildOfClass("Weld")
		local upper = weld and model:FindFirstChild(def.across) :: BasePart?
		local lower = weld and weld.Part0 :: BasePart
		local root = model.PrimaryPart
		if upper and lower and root and (upper.Position - lower.Position).Magnitude > 0.1 then
			local up = (upper.Position - lower.Position).Unit
			local right = root.CFrame.RightVector
			right = (right - up * right:Dot(up)).Unit
			weld.C0 = lower.CFrame:ToObjectSpace(CFrame.fromMatrix(upper.Position + up * def.middle[2], right, up))
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The shutters of a street. The map builds them open and tags them LifeShutter: a part or a model whose pivot lies in the hinge, X along it and -Z out
-- of the wall. Attributes: Open = degrees from closed to open (more than 0 = the lower edge goes out and up, less = the upper edge goes out and
-- down), Opens and Closes = hours (not with a keeper), Keeper = the LifeId of
-- somebody who does it by hand (LifeActs keys with a lid).
---------------------------------------------------------------------------------------------------------------------
type Shutter = { inst: PVInstance, open: CFrame, now: number, late: number }
local shutters: { [Instance]: Shutter } = {}

local function addShutter(inst: Instance)
	if inst:IsA("PVInstance") and not shutters[inst] then
		local cf = inst:GetPivot()
		shutters[inst] = { inst = inst, open = cf, now = inst:GetAttribute("Open") or 0, late = math.noise(cf.X * 0.37, cf.Z * 0.37, 0.5) + 0.5 }
	end
end

-- How far the one pushed by hand stands open, 0 to 1; nil = nobody is at it.
local function byHand(w: any): number?
	local act = w and not w.moving and Acts[w.act]
	local keys = act and act.once and act.keys
	if not keys or not keys[1].lid then
		return nil
	end
	local since, low = w.since or 0, math.min(keys[1].lid, keys[#keys].lid)
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if since < b.at then
			local lid = a.lid + (b.lid - a.lid) * math.clamp((since - a.at) / (b.at - a.at), 0, 1)
			return (lid - low) / math.abs(keys[#keys].lid - keys[1].lid)
		end
	end
	return if keys[#keys].lid > low then 1 else 0
end

-- dt since the last call; whereIs(id) = where a townsman is just now (LifePath), nil without a plan.
function M.shutters(dt: number, hour: number, eye: Vector3, whereIs: (string) -> any)
	for inst, s in pairs(shutters) do
		if (s.open.Position - eye).Magnitude > CFG.FarRange then
			continue
		end
		local full = inst:GetAttribute("Open") or 0
		local w = inst:GetAttribute("Keeper") and whereIs(inst:GetAttribute("Keeper"))
		local hand = byHand(w)
		-- the plan's hours for a keeper lie after the latest they can have come to it
		local hours = if w then CFG.KeeperHours else CFG.ShopHours
		local want = if hand then hand * full elseif hour >= (inst:GetAttribute("Opens") or hours[1]) and hour < (inst:GetAttribute("Closes") or hours[2]) then full else 0
		-- all the street at once, and still every hand a little earlier or later than the next
		local pace = math.abs(full) / CFG.ShutterSeconds * (0.7 + 0.6 * s.late)
		local now = if hand then want else s.now + math.clamp(want - s.now, -pace * dt, pace * dt)
		if math.abs(now - s.now) > 0.01 or now == want and s.now ~= want then
			s.now = now
			inst:PivotTo(s.open * CFrame.Angles(math.rad(now - full), 0, 0))
		end
	end
end

for _, inst in ipairs(CollectionService:GetTagged("LifeShutter")) do
	addShutter(inst)
end
CollectionService:GetInstanceAddedSignal("LifeShutter"):Connect(addShutter)
CollectionService:GetInstanceRemovedSignal("LifeShutter"):Connect(function(inst)
	shutters[inst] = nil
end)

---------------------------------------------------------------------------------------------------------------------
-- A net hauled up the beach: it comes out of the sea while they pull, lies there full for a while and is gone when nobody looks.
-- The rope runs from its knot through every pair of hands to loose loops on the sand; with nobody at it, to a post behind them.
---------------------------------------------------------------------------------------------------------------------
type Haul = { run: number?, pull: number, net: BasePart, rest: Vector3, post: Vector3, track: { BasePart }, ropes: { BasePart }, fish: { BasePart }, slack: boolean, at: number, lookAt: number, floor: number }
local hauled: { [any]: Haul } = {}
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.IgnoreWater = true

local function loose(name: string, parent: Instance): BasePart?
	local folder = ReplicatedStorage:FindFirstChild("LifePropModels")
	local source = folder and folder:FindFirstChild(Props[name].model)
	if not source then
		return nil
	end
	local p = source:Clone() :: BasePart
	p.Name = "LifeHaul"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, name == "haul_net"
	p.Transparency = Props[name].clear or 0
	p.Parent = parent
	return p
end

-- The ground at so many studs from the knot's last place along the rope (minus = out to sea): what is really there, unless that is far
-- from the beach's own slope (a boat, somebody's head, the bottom of the sea).
local function sand(net: any, along: number, ignore: { Instance }): number
	local back = CFrame.Angles(0, math.rad(net.yaw), 0).LookVector * -along
	local guess = net.y + net.slope * along
	ray.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(Vector3.new(net.x + back.X, guess + 4, net.z + back.Z), Vector3.new(0, -8, 0), ray)
	return if hit and math.abs(hit.Position.Y - guess) < 0.7 then hit.Position.Y else guess
end

-- One of the models with its own zero (not its middle) at `at`.
local function put(p: BasePart, name: string, at: CFrame)
	local def = Props[name]
	p.CFrame = at * CFrame.new(table.unpack(def.at)) * CFrame.Angles(math.rad(def.turn[1]), math.rad(def.turn[2]), math.rad(def.turn[3]))
end

-- The same for things other modules move (LifeWork): one of its own in the world, how it sits round its own zero, and its true size.
function M.loose(name: string): BasePart?
	local p = loose(name, workspace)
	if p then
		p.Name = name
	end
	return p
end

function M.seat(name: string, scale: number): CFrame
	local def = Props[name]
	return CFrame.new(def.at[1] * scale, def.at[2] * scale, def.at[3] * scale) * CFrame.Angles(math.rad(def.turn[1]), math.rad(def.turn[2]), math.rad(def.turn[3]))
end

function M.sizeOf(name: string): Vector3
	local folder = ReplicatedStorage:FindFirstChild("LifePropModels")
	local source = folder and folder:FindFirstChild(Props[name].model) :: BasePart?
	return if source then source.Size else Vector3.one
end

function M.plain(name: string, size: Vector3, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = name, size, color, Enum.Material.Wood
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency = true, false, false, false, false, 1
	p.Parent = workspace
	return p
end

-- What somebody holds, for work that says where it goes (LifeActs hands): attribute Slot = 1 tool, 2 set, then more.
function M.inHand(model: Model): { BasePart }
	local h = held[model]
	return h and h.made or {}
end

local function stretch(p: BasePart, a: Vector3, b: Vector3)
	p.Size = Vector3.new(p.Size.X, p.Size.Y, math.max((b - a).Magnitude, 0.05))
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
end

local function drop(net: any)
	local h = hauled[net]
	if h then
		h.net.Parent:Destroy()
		hauled[net] = nil
	end
end

local function seen(at: Vector3): boolean
	local cam = workspace.CurrentCamera
	local _, on = cam:WorldToViewportPoint(at)
	return on
end

function M.haul(net: any, hands: { BasePart }, hour: number, t: number, eye: Vector3)
	local d = (Vector3.new(net.x, net.y, net.z) - eye).Magnitude
	if d > CFG.HaulRange then
		drop(net)
		return
	end
	local want: number?, done = nil, 1
	for i, run in ipairs(net.hours) do
		if hour >= run[1] and hour < run[3] then
			want, done = i, math.min((hour - run[1]) / (run[2] - run[1]), 1)
		end
	end
	local frame = CFrame.Angles(0, math.rad(net.yaw), 0)
	local h = hauled[net]
	if not h then
		local folder = Instance.new("Folder")
		folder.Name = "LifeHaul"
		local bag, coil, post = loose("haul_net", folder), loose("haul_coil", folder), loose("haul_post", folder)
		local track, ropes, fish = {}, {}, {}
		for i = 1, CFG.HaulTrack do
			table.insert(track, loose("haul_track", folder) :: BasePart)
		end
		for i = 1, 5 + #net.people * 2 + math.ceil(net.out / 4) do
			table.insert(ropes, loose("haul_rope", folder) :: BasePart)
		end
		for i = 1, CFG.HaulFish[Quality.GetLevel() + 1] do
			table.insert(fish, loose("haul_fish", folder) :: BasePart)
		end
		if not (bag and coil and post and #track == CFG.HaulTrack and #ropes > 0) then
			folder:Destroy() -- the models are not in the place (yet)
			return
		end
		folder.Parent = workspace
		h = { run = want, pull = 0, net = bag, rest = Vector3.zero, post = Vector3.zero, track = track, ropes = ropes, fish = fish, slack = false, at = t, lookAt = 0, floor = net.y }
		hauled[net] = h
		for i, p in ipairs(track) do -- under the net's tail, then out to sea
			local along = -5.6 - 4 * i + 2
			put(p, "haul_track", CFrame.new(net.x, sand(net, along, {}), net.z) * frame * CFrame.new(0, 0, along) * CFrame.Angles(-math.atan(net.slope), 0, 0))
		end
		local coilAt = CFrame.new(net.x, sand(net, net.coil, {}), net.z) * frame * CFrame.new(0.4, 0, net.coil)
		local postAt = CFrame.new(net.x, sand(net, net.post, {}), net.z) * frame * CFrame.new(0, 0, net.post)
		put(coil, "haul_coil", coilAt)
		put(post, "haul_post", postAt)
		h.rest, h.post = coilAt.Position + Vector3.new(0, 0.07, 0), postAt.Position + Vector3.new(0, 2.05, 0)
	end
	local st = h :: Haul
	if want ~= st.run and (st.run == nil or not seen(st.net.Position)) then
		st.run = want
	end
	if st.run ~= want then
		done = 1 -- yesterday's net is still there: it lies where it came to rest
	end
	local far = d > CFG.Range
	local pulling = #hands > 0
	if far and st.slack == not pulling and t < st.lookAt then
		return
	end
	st.pull += ((if pulling then 1 else 0) - st.pull) * (1 - math.exp(-3 * math.clamp(t - st.at, 0, 1)))
	st.at = t
	local out = -net.out * (1 - done) + CFG.HaulStroke * st.pull * math.sin(t * net.beat * 2 * math.pi)
	if t >= st.lookAt then
		st.lookAt = t + CFG.GroundSeconds
		st.floor = sand(net, out - 3, if pulling then { hands[1].Parent :: Instance } else {}) + net.slope * 3
	end
	local ground = CFrame.new(net.x, st.floor, net.z) * frame * CFrame.new(0, 0, out) * CFrame.Angles(-math.atan(net.slope), 0, 0)
	local knot = ground * CFrame.new(0, net.knot, 0)
	local shown = st.run ~= nil
	st.net.Transparency = if shown then 0 else 1
	put(st.net, "haul_net", knot)
	for i, p in ipairs(st.track) do
		p.Transparency = if shown and out > -4 * i then Props.haul_track.clear else 1
	end
	for i, p in ipairs(st.fish) do -- now and then one leaps
		p.Transparency = if shown and d < CFG.BurstRange and done < 1 then 0 else 1
		if p.Transparency == 0 then
			local at, u = net.leaps[i], (t * 0.55 + i * 0.9) % 2.4
			local up = if u < 0.55 then math.abs(math.sin(u / 0.55 * 3 * math.pi)) else 0
			put(p, "haul_fish", ground * CFrame.new(at[1], at[2] + 0.16 * up, at[3]) * CFrame.Angles(0, i * 2, 0) * CFrame.Angles(math.pi / 2 + 0.5 * up, 0, 0.55 * up))
		end
	end
	-- the rope, piece by piece from the net backwards
	local points: { Vector3 } = {}
	if shown then
		table.insert(points, knot.Position)
	end
	for _, hand in ipairs(hands) do
		table.insert(points, hand.Position)
	end
	if pulling then
		local last = points[#points]
		local sag = math.max(last.Y - st.rest.Y, 0)
		table.insert(points, last:Lerp(st.rest, 0.3) - Vector3.new(0, sag * 0.27, 0))
		table.insert(points, last:Lerp(st.rest, 0.68) - Vector3.new(0, sag * 0.24, 0))
		table.insert(points, st.rest)
	elseif shown then -- made fast to the post
		table.insert(points, st.post)
	end
	st.slack = not pulling
	local used = 0
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local pieces = math.max(1, math.ceil((b - a).Magnitude / 4.5))
		for k = 1, pieces do
			local p = st.ropes[used + 1]
			if p then
				used += 1
				p.Transparency = 0
				stretch(p, a:Lerp(b, (k - 1) / pieces), a:Lerp(b, k / pieces))
			end
		end
	end
	for i = used + 1, #st.ropes do
		st.ropes[i].Transparency = 1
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
