--!strict
-- Purpose: owns every swimmer on the server: breath, cold, pressure, harm, the finds of the dive sites, diver's kit, lift bladders, eels, names given back, places a leviathan holds.
-- Dependencies: Sea, SeaClock, SeaService (SeaServer), GameServer's hooks; ShipService, SeaFavourService and LeviathanService when present.
-- Public: init({ current, notify, carry }), start(), handles(def), use(player, list, index) (GameServer.useItem), state(player), sink(position) (LootService),
--   admin(op, player, arg) -> { ok, msg }. Character attributes: SeaSwim, Swim ("top" | "under"), SeaDive (went in with a leap), CarryShare, DiveLamp (server time it goes out), DiveStone. Player attribute DivePass_<Leviathan>,
--   ReplicatedStorage attribute DiveOpen_<Leviathan>: server time until which she leaves that player alone in her place, or for everybody.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local set = ReplicatedStorage:WaitForChild("Diving")
local Config = require(set:WaitForChild("DiveConfig")) :: any
local Ground = require(set:WaitForChild("DiveGround")) :: any
local Rules = require(set:WaitForChild("DiveRules")) :: any
local Sites = require(set:WaitForChild("DiveSites")) :: any
local Places = require(set:WaitForChild("DivePlaces")) :: any
local Moves = require(set:WaitForChild("SeaAnimalMoves")) :: any
local Blows = require(set:WaitForChild("SeaAnimalBlows")) :: any
local Items = require(set:WaitForChild("DiveItems")) :: any
local job = game:GetService("ServerScriptService"):FindFirstChild("SailingJob") -- [ElysiumJobPerks]
local SAILING = if job then require(job) :: any else setmetatable({}, { __index = function() return function() return nil end end }) :: any
local Sea = require(set:WaitForChild("InnerWater")) :: any -- the sea, one of the seas under the ground, or the water inside a mine
local SeaClock = require(ReplicatedStorage:WaitForChild("SeaClock")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local NET, MOVE, LIFT, EEL, GUARD = Config.Net, Config.Move, Config.Lift, Config.Eel, Config.Guard
local Limbs = require(ServerScriptService:WaitForChild("LimbService")) :: any -- [ElysiumLimbWounds]

local Service = {}

type Host = { current: (Player) -> any, notify: (Player, string) -> (), carry: (any) -> (number, number) }
type Diver = {
	char: Model, root: BasePart, human: Humanoid, rules: any, env: any,
	pool: boolean, -- in the water of a mine, or of a sea under the ground: no sunken places, no eels, no lifts there
	under: boolean, wet: boolean, depth: number, region: string,
	stone: boolean, lamp: number, taken: number, dry: number, packAt: number, tellAt: number, lureAt: number, leapt: number,
	last: Vector3, tokens: number, holding: { [any]: number },
	heed: number, blow: { at: number, spot: Vector3?, site: any }?, -- what the leviathan of the place has heard; her blow on its way
	spared: number?, -- while a film is made (F2) the water does no harm until then
}
type Eel = { x: number, y: number, z: number, part: BasePart, at: number, ready: number, aim: Vector3, reach: number }
type Awake = { site: any, seen: number, finds: { [number]: Model }, eels: { Eel } }
type Lift = { part: BasePart, x: number, z: number, y0: number, t0: number, id: string, count: number }

local host: Host?
local remote: RemoteEvent?
local folder: Folder
local divers: { [Player]: Diver } = {}
local awake: { [string]: Awake } = {}
local spent: { [string]: number } = {} -- "site:index" -> low waters left until it is there again
local lifts: { Lift } = {}
Service.spent = spent -- [ElysiumJobPerks] what the wrecks still hold
local raise: (Diver, string, number) -> ()
local rng = Random.new()
local owed = 0
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

---------------------------------------------------------------------- neighbours that may be missing

local cache: { [string]: any } = {}
local function neighbour(name: string): any
	local found = cache[name]
	if not found then -- asked again: its owner may start later
		local m = ServerScriptService:FindFirstChild(name)
		found = m and (require :: any)(m) or false
		cache[name] = found
	end
	return found or nil
end

local function neighbourShared(name: string): any
	local found = cache[name]
	if found == nil then
		local m = ReplicatedStorage:FindFirstChild(name)
		if not m then
			return nil
		end
		found = (require :: any)(m)
		cache[name] = found
	end
	return found
end

local function say(player: Player, text: string)
	if host then
		host.notify(player, text)
	end
end

local function hook(name: string, ...: any): any
	local fn = ServerStorage:FindFirstChild(name)
	if not fn then
		return nil
	end
	local ok, got = pcall((fn :: any).Invoke, fn, ...)
	if not ok then
		warn("DiveService: " .. name .. " failed: " .. tostring(got))
		return nil
	end
	return got
end

local function deed(player: Player, name: string): number
	local favour = neighbour("SeaFavourService")
	return if favour then favour.deed(player, name) else 0
end

local function boons(player: Player): { [string]: number }
	local favour = neighbour("SeaFavourService")
	return if favour then favour.get(player) else {}
end

local function isNight(): boolean
	local hour = game:GetService("Lighting").ClockTime
	return hour < 6 or hour > 18.5
end

local function floorAt(x: number, z: number): number
	return if Sea.pool() or Sea.below() then Sea.bed(x, z) else Sites.ground(x, z, Sea.bed(x, z))
end

-- What the heights of a site are counted from, there.
local function baseOf(site: any, x: number, z: number): number
	return if site.laid then site.floor else floorAt(x, z)
end

---------------------------------------------------------------------- one swimmer

-- a pass that was saved with the character
local function readPasses(player: Player)
	local favour = neighbour("SeaFavourService")
	if not favour or not favour.pass then
		return
	end
	for _, site in Sites.Sites do
		if site.guard then
			local left = favour.pass(player, site.guard)
			if type(left) == "number" and left > 0 then
				player:SetAttribute("DivePass_" .. site.guard, SeaClock.now() + left)
			end
		end
	end
end

local function follow(player: Player): Diver?
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not human or not root or human.Health <= 0 then
		divers[player] = nil
		return nil
	end
	local d = divers[player]
	if d and d.char == char then
		return d
	end
	local c = host and host.current(player)
	if not c then
		return nil
	end
	local vigor = c.attributes and tonumber(c.attributes.Vigor) or 0
	local made: Diver = {
		char = char, root = root :: BasePart, human = human, rules = Rules.new(vigor),
		env = { under = false, wet = false, depth = 0, effort = 0, region = "", night = false, byShip = false, kit = Rules.kit(function() return false end), breath = 1, cold = 1, press = 1, extra = 0 },
		pool = false, under = false, wet = false, depth = 0, region = "", stone = false, lamp = 0, taken = 0, dry = 0, packAt = 0, tellAt = 0, lureAt = 0, leapt = -math.huge,
		last = (root :: BasePart).Position, tokens = NET.Burst, holding = {}, heed = 0,
	}
	made.rules.hardy = char:GetAttribute("ColdMul") -- [ElysiumCards]
	made.rules.lungs = char:GetAttribute("LungsMul") -- [ElysiumAbilities]
	made.rules.still = SAILING.still(player) -- [ElysiumJobPerks]
	made.rules.breath = Rules.full(made.rules)
	divers[player] = made
	readPasses(player)
	return made
end

local function lookInPack(player: Player, d: Diver)
	local c = host and host.current(player)
	if not c or not host then
		return
	end
	local has: { [string]: boolean } = {}
	for _, list in { c.inv.bag, c.inv.bar } do
		for _, slot in list do
			if slot then
				has[slot.id] = true
			end
		end
	end
	d.env.kit = Rules.kit(function(id) return has[id] == true end)
	local gives = boons(player)
	d.env.breath, d.env.cold, d.env.press = gives.breath or 1, gives.cold or 1, (gives.press or 1) * (SAILING.depth(player) or 1) -- [ElysiumJobPerks]
	d.rules.still = SAILING.still(player)
	SAILING.atSea(player, d.root.Position.X, d.root.Position.Z)
	local load, capacity = host.carry(c)
	local share = math.floor(load / math.max(capacity, 1) * 20 + 0.5) / 20
	if d.char:GetAttribute("CarryShare") ~= share then
		d.char:SetAttribute("CarryShare", share)
	end
end

local function extra(d: Diver): number
	return math.max(0, d.taken - Config.Given.Finds)
end

local function tell(player: Player, d: Diver)
	d.tellAt = os.clock() + NET.Tell
	if remote then
		d.rules.hardy = d.char:GetAttribute("ColdMul") -- [ElysiumCards]
		local s = d.rules
		s.lungs = d.char:GetAttribute("LungsMul") -- [ElysiumAbilities]
		remote:FireClient(player, "state", {
			lungs = s.lungs, still = s.still,
			hardy = s.hardy, -- [ElysiumCards]
			breath = s.breath, cold = s.cold, greased = s.greased, wort = s.wort, vigor = s.vigor,
			kit = d.env.kit, boons = { d.env.breath, d.env.cold, d.env.press }, taken = d.taken, byShip = d.env.byShip, heed = d.heed,
		})
	end
end

local function attribute(char: Model, name: string, value: any)
	if char:GetAttribute(name) ~= value then
		char:SetAttribute(name, value)
	end
end

local function leaveWater(d: Diver)
	attribute(d.char, "SeaSwim", nil)
	attribute(d.char, "SeaDive", nil)
	attribute(d.char, "Swim", nil)
	d.stone = false
	attribute(d.char, "DiveStone", nil)
end

local function lampOf(d: Diver, now: number)
	if d.lamp > 0 and now >= d.lamp then
		d.lamp = 0
		attribute(d.char, "DiveLamp", nil)
	end
	-- what lives in the deep sees a red light from far off
	if d.lamp > 0 and d.under and not d.pool and d.depth > Config.Bands[2].from and now >= d.lureAt then
		d.lureAt = now + 10
		local beasts = neighbour("LeviathanService")
		if beasts and beasts.lure then
			beasts.lure(d.root.Position.X, d.root.Position.Z, 12, Config.Lamp.Seen)
		end
	end
end

local function swim(player: Player, dt: number, now: number)
	local d = follow(player)
	if not d then
		return
	end
	d.tokens = math.min(NET.Burst, d.tokens + NET.PerSecond * dt)
	local p = d.root.Position
	local moved = (p - d.last).Magnitude / dt
	if math.max(d.root.AssemblyLinearVelocity.Y, (p.Y - d.last.Y) / dt) > NET.LeapSpeed then
		d.leapt = now -- a leap is shorter than two looks here, so the way it climbed counts too
	end
	d.last = p
	local surface = -math.huge
	Sea.into(player, p)
	local pool = Sea.pool() -- [ElysiumMines]
	local below = Sea.below() ~= nil -- [ElysiumBelow]
	d.pool = pool ~= nil or below
	if pool and not d.human.Sit then
		surface = pool
	elseif not d.human.Sit and p.Y < SeaConfig.Look.Reach and Sea.covers(p.X, p.Z) then -- [ElysiumBelow] false in a dry mine
		surface = Sea.height(p.X, p.Z, now)
	end
	local feet = p.Y - d.root.Size.Y / 2 - d.human.HipHeight
	local deep = surface - feet
	-- lying in the water the feet are not under the middle: the depth of the middle counts once afloat
	local afloat = deep > MOVE.Enter
	if d.wet or not afloat and p.Y < surface + 0.5 then -- whoever dropped in upright rides at the surface before the next look, and is never seen this deep
		rays.FilterDescendantsInstances = { d.char }
		local ground = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
		local floor = math.max(floorAt(p.X, p.Z), if ground then ground.Position.Y else -math.huge)
		afloat = p.Y < surface + 3 and surface - floor > (if d.wet then MOVE.Leave else MOVE.Enter)
	end
	local ships = neighbour("ShipService")
	if afloat and ships and ships.riderAt(player) then
		afloat = false
	end
	-- wading: the deeper, the slower (CombatServer reads WadeMul); in steps, so that a wave does not send a word every look
	local cost = ReplicatedStorage:GetAttribute("WadeSlow")
	local edge = neighbourShared("WaterEdge") -- comes with the movement installer
	local left = if edge and not afloat and not d.human.Sit and feet < surface and not (ships and ships.riderAt(player)) then edge.wade(deep, if type(cost) == "number" then cost else nil).slow else 1
	attribute(d.char, "WadeMul", if left < 0.975 then math.round(left * 20) / 20 else nil)

	local s, env = d.rules, d.env
	if not afloat then
		if d.wet then
			d.wet, d.under = false, false
			leaveWater(d)
			tell(player, d)
		end
		d.dry += dt
		if d.dry > NET.Ashore then
			d.taken = 0
		end
		if s.cold > 0 or s.breath < Rules.full(s) then
			env.under, env.wet, env.depth, env.byShip = false, false, 0, false
			Rules.step(s, env, dt)
			if os.clock() >= d.tellAt then
				tell(player, d)
			end
		end
		lampOf(d, now)
		return
	end

	if not d.wet then
		d.wet, d.packAt = true, 0
		attribute(d.char, "SeaDive", if now - d.leapt < NET.Leapt then true else nil) -- first, so that a crew hears of a dive and not of a man overboard
		attribute(d.char, "SeaSwim", true)
		attribute(d.char, "Sprinting", false)
	end
	d.dry = 0
	if os.clock() >= d.packAt then
		d.packAt = os.clock() + NET.Pack
		lookInPack(player, d)
	end
	local mouth = p + d.root.CFrame.UpVector * MOVE.Head
	local site = if d.pool then nil else Sites.near(p.X, p.Z, 0) -- a mine may lie under a sunken place
	d.under = mouth.Y < surface - MOVE.Gulp and not (site and Sites.air(site, mouth.X, mouth.Y, mouth.Z))
	d.depth = math.max(0, Sea.level(p.X, p.Z, now) - p.Y)
	d.region = Sea.region(p.X, p.Z)
	env.under, env.wet, env.depth, env.region = d.under, true, d.depth, d.region
	env.night, env.extra = isNight() and not below, extra(d)
	env.byShip = not d.under and ships ~= nil and #ships.near(p.X, p.Z, NET.NearShip, p.Y) > 0
	env.effort = if moved > (MOVE.Under + MOVE.Strong) / 2 and not d.stone then 2 elseif moved > 4 then 1 else 0
	attribute(d.char, "Swim", if d.under then "under" else "top")
	if d.stone and (d.depth < 3 and not d.under or p.Y - floorAt(p.X, p.Z) < 4) then
		d.stone = false -- it stays on the floor
		attribute(d.char, "DiveStone", nil)
	end
	local harm = Rules.step(s, env, dt)
	if harm > 0 and os.clock() > (d.spared or 0) then
		d.human.Health -= harm * d.human.MaxHealth
	end
	lampOf(d, now)
	if os.clock() >= d.tellAt then
		tell(player, d)
	end
end

---------------------------------------------------------------------- finds, and who keeps them

-- Is she still there for them? Not for a crew she let go, and for nobody once she is slain.
local function held(player: Player?, site: any): boolean
	if not site.guard then
		return false
	end
	local now = SeaClock.now()
	local all, mine = ReplicatedStorage:GetAttribute("DiveOpen_" .. site.guard), player and player:GetAttribute("DivePass_" .. site.guard)
	return not (type(all) == "number" and all > now) and not (type(mine) == "number" and mine > now)
end

local function siteOf(kindId: string): any
	for _, site in Sites.Sites do
		if site.guard and site.guard:lower() == tostring(kindId):lower() then
			return site
		end
	end
	return nil
end

local function letPass(player: Player, kindId: string, seconds: number)
	local favour = neighbour("SeaFavourService")
	if favour and favour.pass then
		favour.pass(player, kindId, seconds) -- kept with the character
	end
	player:SetAttribute("DivePass_" .. kindId, SeaClock.now() + seconds)
end

-- She circles her place while nothing hunts her (the leviathans draw that); gone while it stands open.
local function circle(site: any, on: boolean)
	local beasts = neighbour("LeviathanService")
	if beasts and beasts.guard then
		if on then
			beasts.guard(site.guard, site.x, site.z, site.radius)
		else
			beasts.guard(site.guard)
		end
	end
end

local function onSlain(record: any)
	local site = siteOf(record.kind)
	if site then
		ReplicatedStorage:SetAttribute("DiveOpen_" .. site.guard, SeaClock.now() + Config.Guard.Open)
		circle(site, false)
		task.delay(Config.Guard.Open, function()
			if held(nil, site) then -- not slain a second time meanwhile
				circle(site, true)
			end
		end)
		for _, player in Players:GetPlayers() do
			say(player, ("%s is dead. Nothing listens at %s any more."):format(record.kind, site.name))
		end
	end
end

local function onEnded(kindId: string, how: string, player: Player?, _: number?, _: number?, aboard: { Player }?)
	local site = siteOf(kindId)
	if how ~= "letgo" or not site then
		return
	end
	local crew = aboard or {}
	if player and not table.find(crew, player) then
		crew = table.clone(crew)
		table.insert(crew, player)
	end
	for _, who in crew do
		letPass(who, site.guard, Config.Guard.Pass)
		say(who, ("%s lets you be at %s."):format(kindId, site.name))
	end
end

-- She hears whoever swims, takes and carries a light in her place, and forgets whoever lies still. When she has heard enough she comes: a warning, a spot she has chosen, the blow.
local function listen(player: Player, d: Diver, dt: number, now: number)
	local p = d.root.Position
	local site = d.wet and not d.pool and Sites.near(p.X, p.Z, 0) or nil
	local beasts = neighbour("LeviathanService")
	local there = site ~= nil and site.guard ~= nil and beasts ~= nil and Sites.inside(site, p.X, p.Z) and held(player, site) and os.clock() > (d.spared or 0)
	local mouth = p + d.root.CFrame.UpVector * MOVE.Head
	local safe = site ~= nil and Sites.air(site, mouth.X, mouth.Y, mouth.Z)
	local full = d.heed >= 1 -- a find just taken may have been the last straw
	d.heed = Rules.heard(d.heed, there, safe, d.env.effort, d.lamp > 0, dt)
	local b = d.blow
	if not b then
		if there and not safe and (full or d.heed >= 1) then
			d.blow = { at = now + GUARD.Warns, site = site }
			if remote then
				remote:FireClient(player, "comes", (site :: any).guard, GUARD.Warns)
			end
			if beasts.strike then -- the leviathans draw her on her way
				beasts.strike((site :: any).guard, p, now + GUARD.Warns)
			end
		end
		return
	end
	if not b.spot and now >= b.at - GUARD.Aims then
		b.spot = p
	end
	if now < b.at then
		return
	end
	d.blow, d.heed = nil, GUARD.After
	local spot = b.spot or p
	for who, o in divers do
		local at = o.root.Position
		local head = at + o.root.CFrame.UpVector * MOVE.Head
		if o.wet and (at - spot).Magnitude < GUARD.Wide and os.clock() > (o.spared or 0) and held(who, b.site) and not Sites.air(b.site, head.X, head.Y, head.Z) then
			o.human.Health -= GUARD.Bite * o.human.MaxHealth
			Rules.struck(o.rules)
			tell(who, o)
			if remote then
				remote:FireClient(who, "thrown", b.site.x, b.site.z)
			end
		end
	end
end

local LOOKS: { [string]: { { any } } } = {
	-- size, offset, colour key, shape; the first carries the prompt. Meshes of the same name in ReplicatedStorage.DiveMeshes replace them.
	amphorae = { { Vector3.new(3.4, 1.5, 1.5), Vector3.new(0, 0.6, 0), "Clay", "Cylinder" }, { Vector3.new(3, 1.3, 1.3), Vector3.new(0.6, 0.5, 1.7), "Clay", "Cylinder" } },
	iron = { { Vector3.new(3.2, 0.5, 0.5), Vector3.new(0, 0.3, 0), "Rust", "Block" }, { Vector3.new(0.5, 0.5, 2.4), Vector3.new(0.6, 0.6, 0.4), "Rust", "Block" } },
	oak = { { Vector3.new(6, 0.8, 1), Vector3.new(0, 0.4, 0), "Oak", "Block" }, { Vector3.new(4.5, 0.7, 0.9), Vector3.new(0.4, 0.9, 0.9), "Oak", "Block" } },
	copper = { { Vector3.new(2.6, 0.2, 2), Vector3.new(0, 0.3, 0), "Copper", "Block" }, { Vector3.new(2.2, 0.2, 1.8), Vector3.new(0.5, 0.6, 0.3), "Copper", "Block" } },
	cask = { { Vector3.new(2.8, 2.1, 2.1), Vector3.new(0, 0.8, 0), "Oak", "Cylinder" } },
	bell = { { Vector3.new(1.9, 1.9, 1.9), Vector3.new(0, 1, 0), "Bronze", "Ball" } },
	chest = { { Vector3.new(3.4, 1.8, 2.1), Vector3.new(0, 0.7, 0), "Oak", "Block" }, { Vector3.new(0.4, 1.9, 2.2), Vector3.new(0.9, 0.7, 0), "Rust", "Block" } },
	silver = { { Vector3.new(1.4, 0.3, 1.2), Vector3.new(0, 0.2, 0), "Silver", "Block" } },
	red = { { Vector3.new(0.5, 3, 0.5), Vector3.new(0, 1.4, 0), "Red", "Block" }, { Vector3.new(0.4, 2.2, 0.4), Vector3.new(0.8, 1.1, 0.2), "Red", "Block" }, { Vector3.new(0.4, 1.8, 0.4), Vector3.new(-0.7, 0.9, 0.4), "Red", "Block" } },
	clam = { { Vector3.new(4, 1.2, 3), Vector3.new(0, 0.5, 0), "Shell", "Block" }, { Vector3.new(4, 0.9, 3), Vector3.new(0, 1.6, -0.7), "Shell", "Block" } },
	dark_clam = { { Vector3.new(4.6, 1.4, 3.4), Vector3.new(0, 0.6, 0), "DarkShell", "Block" }, { Vector3.new(4.6, 1, 3.4), Vector3.new(0, 1.8, -0.7), "DarkShell", "Block" } },
	glass = { { Vector3.new(0.5, 3.6, 0.5), Vector3.new(0, 1.6, 0), "Glass", "Block" }, { Vector3.new(0.4, 2.2, 0.4), Vector3.new(0.6, 1, 0.3), "Glass", "Block" } },
	toll = { { Vector3.new(2.4, 0.5, 2.4), Vector3.new(0, 0.2, 0), "Silver", "Block" } },
	idol = { { Vector3.new(1, 2.6, 0.9), Vector3.new(0, 1.3, 0), "Lapis", "Block" } },
	hoard = { { Vector3.new(4.4, 1.6, 3.6), Vector3.new(0, 0.5, 0), "Silver", "Block" }, { Vector3.new(3, 1.7, 2), Vector3.new(0.8, 1, -0.6), "Oak", "Block" } },
	name = { { Vector3.new(0.7, 0.15, 1.1), Vector3.new(0, 0.15, 0), "Bone", "Block" } },
}

local function plain(size: Vector3, at: CFrame, color: Color3, shape: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, at, color, Enum.Material.Slate
	p.Shape = (Enum.PartType :: any)[shape]
	p.Parent = parent
	return p
end

local function look(kindId: string, at: CFrame): Model
	local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
	local made = meshes and meshes:FindFirstChild(kindId)
	if made and made:IsA("Model") and made.PrimaryPart then
		local copy = made:Clone()
		copy:PivotTo(at)
		return copy
	end
	local model = Instance.new("Model")
	for i, spec in LOOKS[kindId] do
		local p = plain(spec[1], at * CFrame.new(spec[2]), Theme.Dive.Finds[spec[3]], spec[4], model)
		if i == 1 then
			model.PrimaryPart = p
		end
	end
	return model
end

-- true when at least one thing went into the pack
local function hand(player: Player, items: { { any } }, all: boolean?): boolean
	local took = false
	for _, item in items do
		if all or rng:NextNumber() <= (item[4] or 1) then
			local count = rng:NextInteger(item[2], item[3])
			if count > 0 then
				local left = hook("GiveItem", player, item[1], count)
				took = took or (type(left) == "number" and left < count)
			end
		end
	end
	return took
end

local function take(player: Player, a: Awake, index: number, kindId: string)
	local d, model = divers[player], a.finds[index]
	if not d or not model or d.human.Health <= 0 then
		return
	end
	local kind = Sites.Kinds[kindId]
	if (d.root.Position - model:GetPivot().Position).Magnitude > Config.Finds.Reach + Config.Finds.Slack then
		return
	end
	local need = kind.hold * (if kind.sealed then d.env.kit.pry else 1)
	local began = d.holding[model]
	d.holding[model] = nil
	if not began or os.clock() - began < need * 0.8 - 0.1 then
		return
	end
	a.finds[index] = nil -- claimed before anything can yield: nobody gets it twice
	-- [ElysiumJobPerks] Lift Bag: what is heavy goes up by itself, the rest into the pack
	local sent = #lifts < LIFT.Most and d.under and SAILING.bag(player, kind, d.char:GetAttribute("CarryShare"))
	if sent then
		for _, item in kind.items do
			if rng:NextNumber() <= (item[4] or 1) then
				local count = rng:NextInteger(item[2], item[3])
				if count > 0 and Items.Finds[item[1]] and #lifts < LIFT.Most then
					raise(d, item[1], count)
				elseif count > 0 then
					hand(player, { { item[1], count, count, 1 } })
				end
			end
		end
	end
	local pearls = SAILING.pearls(player, kindId)
	if not sent and not hand(player, kind.items) then
		a.finds[index] = model
		say(player, "Your pack is full. A lift bladder would take something up.")
		return
	end
	if pearls then hand(player, pearls) end
	SAILING.found(player, a.site) -- [ElysiumJobPerks]
	model:Destroy()
	spent[a.site.id .. ":" .. index] = Config.Finds.Tides
	if a.site.guard and held(player, a.site) then
		d.heed = math.min(1, d.heed + (if kindId == "hoard" then GUARD.Hoard else GUARD.Take))
	end
	if kind.robbed then
		deed(player, "offering_robbed")
		say(player, "The water goes still.")
	end
	if not kind.given then
		d.taken += 1
		if extra(d) == 1 then
			say(player, "More than is given. The sea has begun to count.")
		end
	end
	tell(player, d)
end

local function lay(a: Awake, index: number, find: any)
	local site = a.site
	local x, z = Sites.place(site, find.x, find.z)
	local at = CFrame.new(x, baseOf(site, x, z) + find.y, z) * CFrame.Angles(0.08, site.yaw + index * 2.1, 0.12)
	local model = look(find.kind, at)
	local kind = Sites.Kinds[find.kind]
	model.Name = kind.name
	model:SetAttribute("DiveFind", find.kind)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if kind.sealed then "Pry loose" elseif kind.robbed then "Take what was given" else "Take"
	prompt.ObjectText = kind.name
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = kind.hold, Config.Finds.Reach, false
	prompt.Parent = model.PrimaryPart
	prompt.PromptButtonHoldBegan:Connect(function(player) -- both go with the model
		local d = divers[player]
		if d then
			d.holding[model] = os.clock()
		end
	end)
	prompt.Triggered:Connect(function(player)
		take(player, a, index, find.kind)
	end)
	a.finds[index] = model
	model.Parent = folder
end

---------------------------------------------------------------------- eels

local function lampAt(hole: Vector3): boolean
	for _, d in divers do
		if d.lamp > 0 and (d.root.Position - hole).Magnitude < EEL.Sees then
			return true
		end
	end
	return false
end

local function eelStep(a: Awake, eel: Eel, now: number)
	local hole = Vector3.new(eel.x, eel.y, eel.z)
	if eel.at > 0 then
		if now < eel.at then -- at = the moment its mouth arrives
			return
		end
		eel.at = 0
		eel.ready = now + EEL.Again
		if lampAt(hole) then
			return -- the light drove it in while it still warned
		end
		-- whoever is on the line of its strike when the mouth arrives
		for player, d in divers do
			local to = d.root.Position - hole
			local along = math.clamp(to:Dot(eel.aim), 0, eel.reach + 1)
			if d.wet and (to - eel.aim * along).Magnitude < EEL.Wide then
				d.human.Health -= EEL.Bite * d.human.MaxHealth
				Limbs.hit(d.char, nil, { Damage = EEL.Bite * 100, Wound = "bite" }) -- [ElysiumLimbWounds] the teeth show, nothing more
				Rules.struck(d.rules)
				tell(player, d)
				if remote then
					remote:FireClient(player, "bite", eel.x, eel.y, eel.z)
				end
			end
		end
		return
	end
	if now < eel.ready then
		return
	end
	if lampAt(hole) then
		return
	end
	for _, d in divers do
		local to = d.root.Position - hole
		local far = to.Magnitude
		if d.wet and far < EEL.Sees and far > 0.5 then
			eel.at, eel.aim, eel.reach = now + EEL.Shows + EEL.Arrives, to.Unit, math.clamp(far, EEL.Least, EEL.Reach)
			eel.part:SetAttribute("Aim", eel.aim)
			eel.part:SetAttribute("Reach", eel.reach)
			eel.part:SetAttribute("Warned", now) -- clients draw warning, strike and sliding back from this moment
			return
		end
	end
end

local function burrow(a: Awake, x: number, z: number, out: Vector3, up: number)
	local y = baseOf(a.site, x, z) + up
	local part = plain(Vector3.one, CFrame.new(x, y, z), Theme.Dive.Finds.DarkShell, "Block", folder)
	part.Name, part.Transparency = "DiveEel", 1
	table.insert(a.eels, { x = x, y = y, z = z, part = part, at = 0, ready = 0, aim = out, reach = EEL.Least })
end

local function wake(site: any): Awake
	local a: Awake = { site = site, seen = os.clock(), finds = {}, eels = {} }
	awake[site.id] = a
	for index, find in site.finds do
		if not spent[site.id .. ":" .. index] then
			lay(a, index, find)
		end
	end
	for _, spot in site.eels do
		local x, z = Sites.place(site, spot.x, spot.z)
		burrow(a, x, z, CFrame.Angles(0, site.yaw + spot.yaw, 0).LookVector, spot.y)
	end
	return a
end

local function sleep(a: Awake)
	awake[a.site.id] = nil
	for _, model in a.finds do
		model:Destroy()
	end
	for _, eel in a.eels do
		eel.part:Destroy()
	end
end

-- The sea animals of the sunken places strike by the clock. Whoever is where the limb goes in that moment is struck, once a blow.
local struck: { [string]: { [Player]: boolean } } = {}
local looked: number? -- when blows were last looked at
local function blows(now: number)
	local before = math.max(looked or now, now - 1)
	looked = now
	if not Places.on() or now <= before then
		return
	end
	local near: { [any]: { Player } } = {}
	for player, d in divers do
		local p = d.root.Position
		local place = d.wet and not d.pool and d.human.Health > 0 and Places.near(p.X, p.Z, 0)
		if place then
			near[place] = near[place] or {}
			table.insert(near[place], player)
		end
	end
	for place, who in near do
		for i, data in place.animals do
			local bodies = {}
			for n, player in who do
				local root = (divers[player] :: any).root
				bodies[n] = { at = root.Position, up = root.CFrame.UpVector }
			end
			local touched = Blows.touch(place, i, before, now, bodies)
			local key = place.id .. i
			if not touched then
				struck[key] = nil
				continue
			end
			local once = struck[key] or {}
			struck[key] = once
			for _, n in touched do
				local player = who[n]
				local d = divers[player]
				if d and not once[player] then
					once[player] = true
					local hit = Blows.Kinds[data.kind]
					d.human.Health -= hit.harm * d.human.MaxHealth
					Limbs.hit(d.char, nil, { Damage = hit.harm * 100, Wound = hit.wound })
					Rules.struck(d.rules)
					tell(player, d)
					if remote then
						local p = d.root.Position
						remote:FireClient(player, "bite", p.X, p.Y, p.Z)
					end
				end
			end
		end
	end
end

local function sites(now: number)
	for _, d in divers do
		if d.wet or d.root.Position.Y < SeaConfig.Look.Reach then
			local site = Sites.near(d.root.Position.X, d.root.Position.Z, Config.Awake.Reach)
			if site then
				(awake[site.id] or wake(site)).seen = os.clock()
			end
		end
	end
	for _, a in awake do
		if os.clock() - a.seen > Config.Awake.Quiet then
			sleep(a)
		else
			for _, eel in a.eels do
				eelStep(a, eel, now)
			end
		end
	end
end

-- The tide lays new things where the old ones were taken, never before somebody's eyes.
local function turn(state: string)
	if state ~= "low" then
		return
	end
	for key, left in spent do
		if left > 1 then
			spent[key] = left - 1
		elseif not awake[key:match("^[^:]+") :: string] then
			spent[key] = nil
		end
	end
end

---------------------------------------------------------------------- lift bladders

local function liftY(l: Lift, now: number): number
	return math.min(Sea.height(l.x, l.z, now), l.y0 + (now - l.t0) * LIFT.Rise)
end

local function endLift(l: Lift)
	local i = table.find(lifts, l)
	if i then
		table.remove(lifts, i)
	end
	l.part:Destroy()
end

-- [ElysiumJobPerks] ties a bladder to something and lets go
function raise(d: Diver, id: string, count: number)
	local p, now = d.root.Position, SeaClock.now()
	local part = plain(Vector3.new(2.4, 2.4, 2.4), CFrame.new(p), Theme.Dive.Bladder, "Ball", folder)
	part.Name = "DiveLift"
	local l: Lift = { part = part, x = p.X, z = p.Z, y0 = p.Y, t0 = now, id = id, count = count }
	part:SetAttribute("Y0", p.Y)
	part:SetAttribute("T0", now)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Take", ("%s x%d"):format(Items.Items[id].name, count)
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Config.Finds.Hold, LIFT.Reach, false
	prompt.Parent = part
	prompt.Triggered:Connect(function(who) -- goes with the part
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if l.count <= 0 or not root or ((root :: BasePart).Position - part.Position).Magnitude > LIFT.Reach + 8 then
			return
		end
		local had = l.count
		l.count = 0
		local left = hook("GiveItem", who, id, had)
		l.count = if type(left) == "number" then left else had
		if l.count <= 0 then
			endLift(l)
		end
	end)
	table.insert(lifts, l)
end

local function liftUp(player: Player, d: Diver): (boolean, string?)
	local c = host and host.current(player)
	if not c or not d.under then
		return false, "It needs water to rise through."
	end
	if #lifts >= LIFT.Most then
		return false, "The sea carries enough already."
	end
	local best, worth = nil, 0
	for _, slot in c.inv.bag do
		if slot and Items.Finds[slot.id] then
			local v = (Items.Items[slot.id].weight or 0) * slot.count
			if v > worth then
				best, worth = slot, v
			end
		end
	end
	if not best then
		return false, "You carry nothing the sea gave you."
	end
	local id, count = best.id, best.count
	count = hook("TakeItem", player, id, count) or 0
	if count <= 0 then
		return false, "You carry nothing the sea gave you."
	end
	raise(d, id, count)
	return true, nil
end

local function liftsStep(now: number)
	for i = #lifts, 1, -1 do
		local l = lifts[i]
		if now - l.t0 > LIFT.Stays then
			endLift(l)
		else
			l.part.CFrame = CFrame.new(l.x, liftY(l, now), l.z)
		end
	end
end

---------------------------------------------------------------------- the diver's kit

type Use = (Player, Diver) -> (boolean, string?) -- true = one is used up
local USES: { [string]: Use } = {}

function USES.DivingStone(_, d)
	if not d.wet or d.depth > Config.Bands[2].from then
		return false, "Take it in your arms at the surface."
	end
	d.stone = true
	attribute(d.char, "DiveStone", true)
	return true, nil
end

function USES.DiversLamp(player, d)
	if d.lamp > 0 then
		d.lamp = 0
		attribute(d.char, "DiveLamp", nil)
		return false, "You close the lamp. The rest of the oil is lost."
	end
	if (hook("TakeItem", player, "WhaleOil", 1) or 0) < 1 then
		return false, "The lamp is dry. It burns dwarf whale oil."
	end
	d.lamp = SeaClock.now() + Config.Lamp.Oil
	attribute(d.char, "DiveLamp", d.lamp)
	return false, nil
end

function USES.GooseGrease(_, d)
	d.rules.greased = Config.Use.GooseGrease.seconds
	return true, "You smell like a holiday."
end

function USES.Lungwort(_, d)
	d.rules.wort = Config.Use.Lungwort.seconds
	return true, nil
end

function USES.AirBladder(_, d)
	if not d.under then
		return false, "Keep it for when you need it."
	end
	d.rules.breath = math.min(Rules.full(d.rules), d.rules.breath + Config.Use.AirBladder.gives)
	return true, nil
end

function USES.LiftBladder(player, d)
	return liftUp(player, d)
end

function USES.Name(player, d)
	local p = d.root.Position
	if d.pool or not Sea.covers(p.X, p.Z) or Sea.depth(p.X, p.Z, SeaClock.now()) < Config.Names.Depth then
		return false, "Not here. Deep water, and the proper words."
	end
	local got = deed(player, "name_returned")
	return true, if got > 0 then "I return your dead to your waters. The water takes the name, gently." else "The water takes the name. She has heard you enough for now."
end

function Service.handles(def: any): boolean
	return type(def) == "table" and type(def.dive) == "string"
end

function Service.use(player: Player, list: any, index: number)
	local d, slot = follow(player), list[index]
	local def = slot and Items.Items[slot.id]
	if not d or not def then
		return
	end
	local id = slot.id
	if def.dive == "Open" then
		if d.wet then
			say(player, "Open it on dry ground.")
		elseif (hook("TakeItem", player, id, 1) or 0) == 1 and not hand(player, Items.Opens[id], true) then
			say(player, if id == "DrownedAmphora" then "Sea water, and one disappointed crab." else "Your pack is full.")
			if id == "SealedCask" then
				hook("GiveItem", player, id, 1)
			end
		end
		return
	end
	local used, why = USES[def.dive](player, d)
	if used then
		hook("TakeItem", player, id, 1)
	end
	if why then
		say(player, why)
	end
	tell(player, d)
end

---------------------------------------------------------------------- what a client may ask

local ASKS: { [string]: (Player, Diver) -> () } = {}

function ASKS.kick(player, d)
	if d.under and not Rules.kick(d.rules) then
		tell(player, d)
	end
end

function ASKS.tumble(player, d)
	local p = d.root.Position
	if d.wet and Sea.height(p.X, p.Z, SeaClock.now()) - Sea.level(p.X, p.Z, SeaClock.now()) > Config.Wave.Height * 0.5 then
		Rules.tumbled(d.rules)
		tell(player, d)
	end
end

function ASKS.stone(_, d) -- let go of it
	d.stone = false
	attribute(d.char, "DiveStone", nil)
end

function ASKS.filmed(_, d)
	d.spared = nil
end
function ASKS.board(player, d)
	local ships = neighbour("ShipService")
	if not ships or not ships.board then
		return
	end
	local p = d.root.Position
	local best, near = nil, 90
	for _, s in ships.near(p.X, p.Z, 160, p.Y) do
		local _, _, z = ships.toShip(s.id, p.X, p.Y, p.Z)
		local x = ships.toShip(s.id, p.X, p.Y, p.Z)
		local far = math.abs(x) + math.abs(z) * 0.2
		if far < near then
			best, near = { id = s.id, side = if x < 0 then -1 else 1 }, far
		end
	end
	if best then
		local ok, why = ships.board(player, best.id, best.side)
		if not ok then
			say(player, if why == "too fast" then "She is moving too fast to catch." else "Swim closer to her side.")
		end
	end
end

local function asked(player: Player, what: unknown)
	local d = divers[player]
	local fn = type(what) == "string" and ASKS[what :: string]
	if d and fn and d.tokens >= 1 then
		d.tokens -= 1
		fn(player, d)
	end
end

---------------------------------------------------------------------- others

function Service.state(player: Player): Diver?
	return divers[player]
end

-- Where a drowned pack comes to rest (LootService finds no floor under open water).
function Service.sink(position: Vector3): Vector3
	Sea.into(nil, position)
	local open = Sea.covers(position.X, position.Z)
	local floor = if open then floorAt(position.X, position.Z) else 0
	Sea.into()
	if not open then
		return position
	end
	local y = math.max(floor + 1, position.Y - Config.Loot.Sinks)
	return Vector3.new(position.X, math.min(y, position.Y), position.Z)
end

local ADMIN: { [string]: (Player, Diver, any) -> string } = {}
function ADMIN.site(_, d, id)
	local site = Sites.ById[id]
	if not site then
		return "No such place."
	end
	d.char:PivotTo(CFrame.new(site.x, Sea.height(site.x, site.z, SeaClock.now()) - 1, site.z))
	return site.name .. " lies below you."
end
function ADMIN.floor(_, d, id)
	local site = Sites.ById[id]
	if not site then
		return "No such place."
	end
	local x, z = Sites.place(site, 0, site.radius * 0.5)
	d.char:PivotTo(CFrame.new(x, site.floor + 10, z))
	d.rules.breath = Rules.full(d.rules)
	d.tellAt = 0
	return if -site.floor > Rules.limit(d.env.kit, d.env.press) + Config.Pressure.Breath then ("%s is %d studs down. Bare lungs last seconds here: take the Diver's kit first."):format(site.name, -site.floor) else "You stand before " .. site.name .. "."
end
function ADMIN.finds()
	table.clear(spent)
	for _, a in awake do
		sleep(a)
	end
	return "Every find lies in its place again."
end
function ADMIN.find(_, d, kindId)
	if not Sites.Kinds[kindId] then
		return "No such find."
	end
	local a: Awake = awake.admin or { site = { id = "admin", yaw = 0 }, seen = 0, finds = {}, eels = {} }
	awake.admin = a
	a.seen = os.clock() + 600
	local p = d.root.Position + d.root.CFrame.LookVector * 7
	local index = #a.finds + 1
	lay({ site = { id = "admin", x = p.X, z = p.Z, yaw = 0 }, seen = 0, finds = a.finds, eels = {} }, index, { kind = kindId, x = 0, y = p.Y - floorAt(p.X, p.Z) - 2, z = 0 })
	return Sites.Kinds[kindId].name .. " lies ahead of you."
end
function ADMIN.eel(_, d)
	local a: Awake = awake.admin or { site = { id = "admin", yaw = 0 }, seen = 0, finds = {}, eels = {} }
	awake.admin = a
	a.seen = os.clock() + 600
	local p = d.root.Position + d.root.CFrame.LookVector * 11
	burrow(a, p.X, p.Z, -d.root.CFrame.LookVector, 0.2)
	return "An eel has its burrow ahead of you."
end
function ADMIN.life(_, d)
	ReplicatedStorage:SetAttribute("DiveLifeAt", d.root.Position + d.root.CFrame.LookVector * 26)
	return "A school and three jellyfish live ahead of you."
end
function ADMIN.beast(_, d, kind)
	if type(kind) ~= "string" or not Config.Beasts.Kinds[kind] then
		return "No such animal."
	end
	ReplicatedStorage:SetAttribute("DiveBeast", kind)
	ReplicatedStorage:SetAttribute("DiveBeastAt", d.root.Position + d.root.CFrame.LookVector * 30)
	return "It goes round ahead of you, if its model is in the game."
end
function ADMIN.place(_, d, id)
	local place = Places.ById[id]
	if not place then
		return "No such place."
	end
	d.char:PivotTo(CFrame.new(place.cf * (place.film.swim + Vector3.new(0, 6, 0))))
	d.rules.breath = Rules.full(d.rules)
	d.tellAt = 0
	return if Places.on() then ("%s, %d studs down."):format(place.name, -place.y) else place.name .. ": its model is not in the game yet."
end
local calls = 0
function ADMIN.sea(_, d, region)
	local half = Config.Floor.Lot
	for _ = 1, 4000 do -- any spot of that sea with water to dive in; no list, no favourites
		local x, z = (math.random() * 2 - 1) * half[1], (math.random() * 2 - 1) * half[2]
		if Sea.covers(x, z) and Sea.region(x, z) == region and not Sites.kept(x, z, 12) then
			local floor = Sites.floor(x, z, Sea.bed(x, z))
			if floor < -40 then
				d.char:PivotTo(CFrame.new(x, floor + 12, z))
				d.rules.breath = Rules.full(d.rules)
				d.tellAt = 0
				local name = region
				for _, r in SeaConfig.Regions do
					name = if r.id == region then r.name else name
				end
				return ("%s, a spot by lot: %d, %d. %d studs down."):format(name, x, z, -floor)
			end
		end
	end
	return "No such sea."
end
function ADMIN.piece(_, d, kind)
	if type(kind) ~= "string" or not Ground.Wide[kind] then
		return "No such piece."
	end
	calls += 1
	ReplicatedStorage:SetAttribute("DiveSeaPieceAt", d.root.Position + d.root.CFrame.LookVector * (Ground.Wide[kind] + 12))
	ReplicatedStorage:SetAttribute("DiveSeaPiece", kind .. ":" .. calls)
	return "It stands on the ground ahead of you, if its model is in the game."
end
function ADMIN.animal(_, d, kind)
	if type(kind) ~= "string" or not Moves[kind] then
		return "No such animal."
	end
	calls += 1
	ReplicatedStorage:SetAttribute("DiveAnimalAt", d.root.Position + d.root.CFrame.LookVector * 32)
	ReplicatedStorage:SetAttribute("DiveAnimal", kind .. calls)
	return "It swims ahead of you for two minutes and strikes now and then, if its model is in the game."
end
function ADMIN.film(player, d, which)
	if which ~= "all" and not Places.ById[which] then
		return "No such place."
	end
	d.spared = os.clock() + 60 + #Places.List * (Places.Film + 20)
	if remote then
		remote:FireClient(player, "film", which)
	end
	return "Filming. Backspace breaks it off; the frame rates stand in the output."
end
function ADMIN.guard(player, _, args)
	local kind = type(args) == "table" and args.kind
	if type(kind) ~= "string" or not siteOf(kind) then
		return "No such guard."
	end
	if args.how == "slain" then
		onSlain({ kind = kind })
	elseif args.how == "letgo" then
		onEnded(kind, "letgo", player)
	else
		ReplicatedStorage:SetAttribute("DiveOpen_" .. kind, nil)
		circle(siteOf(kind), true)
		player:SetAttribute("DivePass_" .. kind, nil)
		return kind .. " listens at her place again."
	end
	return siteOf(kind).name .. " is quiet."
end
function ADMIN.heed(player, d, share)
	local site = Sites.near(d.root.Position.X, d.root.Position.Z, 0)
	if not site or not site.guard or not held(player, site) then
		return "No leviathan listens here."
	end
	d.heed = math.clamp(tonumber(share) or 1, 0, 1)
	return if d.heed >= 1 then site.guard .. " comes for you." else "She has heard half of you."
end
function ADMIN.breath(_, d, share)
	d.rules.breath = Rules.full(d.rules) * math.clamp(tonumber(share) or 1, 0, 1)
	return "Breath set."
end
function ADMIN.cold(_, d, share)
	d.rules.cold = math.clamp(tonumber(share) or 0, 0, 1)
	return "Cold set."
end
function ADMIN.kit(player)
	for _, item in { { "DiversLamp", 1 }, { "WhaleOil", 6 }, { "DiversHook", 1 }, { "SaltDrakeSkins", 1 }, { "DivingStone", 5 }, { "LiftBladder", 5 }, { "AirBladder", 3 }, { "GooseGrease", 3 }, { "Lungwort", 3 } } do
		hook("GiveItem", player, item[1], item[2])
	end
	return "Diver's kit in your pack."
end

function Service.admin(op: string, player: Player, arg: any): any
	local d, run = follow(player), ADMIN[op]
	if not d or not run then
		return { ok = false, msg = if run then "You have no character." else "Unknown diving tool." }
	end
	local msg = run(player, d, arg)
	tell(player, d)
	return { ok = true, msg = msg }
end

function Service.init(h: Host)
	host = h
end

function Service.start()
	folder = Instance.new("Folder")
	folder.Name = "DiveFinds"
	folder.Parent = workspace
	local r = Instance.new("RemoteEvent")
	r.Name = "DiveRemote"
	r.Parent = ReplicatedStorage
	remote = r
	r.OnServerEvent:Connect(asked)
	local admin = Instance.new("BindableFunction")
	admin.Name = "DiveAdmin"
	admin.OnInvoke = Service.admin
	admin.Parent = ServerStorage
	Players.PlayerRemoving:Connect(function(player)
		divers[player] = nil
	end)
	local tides = neighbour("SeaService")
	if tides then
		tides.DryChanged:Connect(turn)
	end
	local beasts = neighbour("LeviathanService")
	if beasts then
		beasts.Ended:Connect(onEnded)
		beasts.Slain:Connect(onSlain)
		for _, site in Sites.Sites do
			if site.guard then
				circle(site, true)
			end
		end
	end
	RunService.Heartbeat:Connect(function(dt) -- smooth: ok runs as long as the server
		owed += dt
		if owed < NET.Step then
			return
		end
		local step = math.min(owed, 1)
		owed = 0
		local now = SeaClock.now()
		for _, player in Players:GetPlayers() do
			swim(player, step, now)
			Sea.into() -- what follows asks for the sea
			local d = divers[player]
			if d then
				listen(player, d, step, now)
			end
		end
		sites(now)
		blows(now)
		liftsStep(now)
	end)
end

return Service
