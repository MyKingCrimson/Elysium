--!strict
-- Purpose: leviathans in the world: finds captains who sailed too far out, runs each hunt on one clock, moves the hit parts, pays out carcass and favour.
-- Dependencies: ReplicatedStorage.Leviathans (LeviathanHunt, Data, Config, Items, Realms), Sea, SeaService, ShipService, SeaFavourService; optional ReputationService; hook GiveItem.
-- Public: start(), hit(id, zone, amount, kind, shipId?, player?) -> taken, pull(id) -> 0..1, begin(kindId, ship, player?) -> id?, near, lure, guard(kindId, x?, z?, radius?), realm(x, z) -> kindId?, studs inside,
--   signals Ended(kind, how, player, x, z, aboard), Slain(record), Stage(kind, stage, player, shipId, x, z).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local folder = ReplicatedStorage:WaitForChild("Leviathans")
local Config = require(folder:WaitForChild("LeviathanConfig")) :: any
local Data = require(folder:WaitForChild("LeviathanData")) :: any
local Items = require(folder:WaitForChild("LeviathanItems")) :: any
local Hitbox = require(folder:WaitForChild("LeviathanHitbox")) :: any
local Hunt = require(folder:WaitForChild("LeviathanHunt")) :: any
local Realms = require(folder:WaitForChild("LeviathanRealms")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaService = require(ServerScriptService:WaitForChild("SeaService")) :: any
local Ships = require(ServerScriptService:WaitForChild("ShipService")) :: any
local Favour = require(ServerScriptService:WaitForChild("SeaFavourService")) :: any

local EVERYWHERE = 1e6 -- radius that takes in the whole sea
local SEGMENTS = 30 -- stand-in parts at most for one back
local CALL = 0.78 -- share of her warning after which the sky answers
local BOLT = 420 -- borrowed thunder

local Service = {}
local ended, slain, staged = Instance.new("BindableEvent"), Instance.new("BindableEvent"), Instance.new("BindableEvent")
Service.Ended, Service.Slain, Service.Stage = ended.Event, slain.Event, staged.Event

type Live = { id: number, hunt: any, player: Player?, model: Folder, parts: { [string]: BasePart }, back: { BasePart }, helpers: { [Player]: boolean }, prompts: { ProximityPrompt }, climb: boolean, step: number, back0: number }
local live: { [number]: Live } = {}
local nextId = 0
local ships: { [number]: any } = {}
local sunk: { [number]: boolean } = {}
local out: { [Player]: number } = {} -- how far she has come to noticing a captain, 0..1
local quiet: { [number]: number } = {} -- ship id -> unheard until (No echo)
local thunder: { [Player]: number } = {} -- Borrowed thunder until
local asks: { [Player]: { left: number, at: number } } = {}
local event: RemoteEvent
local world: Folder
local guards: { [string]: Vector3 } = {} -- kind -> x, radius, z of the dive site she holds

local function now(): number
	return workspace:GetServerTimeNow()
end

local function captainOf(ship: any): Player?
	local owner = ship.owner
	if owner and owner.Parent then
		return owner -- the captain stays the captain, whoever stands at the wheel
	end
	return ship.helm
end

local function hear(ship: any): any
	return { id = ship.id, x = ship.x, z = ship.z, yaw = ship.yaw, speed = ship.speed, noise = (quiet[ship.id] or 0) > now() and 0 or ship.noise }
end

---------------------------------------------------------------------- telling clients

local function eachNear(l: Live, fn: (Player) -> ())
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and ((root.Position.X - l.hunt.x) ^ 2 + (root.Position.Z - l.hunt.z) ^ 2) < Config.Net.Interest ^ 2 then
			fn(player)
		end
	end
end
local function tell(l: Live, name: string, ...)
	local args = table.pack(...)
	eachNear(l, function(player)
		event:FireClient(player, name, l.id, table.unpack(args, 1, args.n))
	end)
end

---------------------------------------------------------------------- her body as parts

local PALE, HIDE = Color3.fromHex("#86A0AA"), Color3.fromHex("#39422F")
local function part(l: Live, name: string, size: Vector3, zone: string, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name, size, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = true, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	-- with a finished body in place these parts only catch bolts
	p.Transparency = ReplicatedStorage:FindFirstChild("LeviathanMeshes") and 1 or 0
	p:SetAttribute("LeviathanId", l.id)
	p:SetAttribute("Zone", zone)
	p.Parent = l.model
	CollectionService:AddTag(p, "LeviathanZone")
	return p
end

local function build(l: Live)
	local kind = l.hunt.kind
	local alive = Hitbox.Live[kind.id] and (kind.holes or kind.strides)
	for _, z in (alive or kind).zones do
		l.parts[z.id] = part(l, z.id, Vector3.new(z.size[1], z.size[2], z.size[3]), z.id, PALE)
	end
	if kind.girth > 0 then
		local long = alive and alive.long or kind.real or kind.length
		l.back0 = alive and alive.back or 0
		local n = math.clamp(math.floor(long / (kind.girth * 0.5)), 4, SEGMENTS)
		l.step = long / n
		for i = 1, n do
			table.insert(l.back, part(l, "Back" .. i, Vector3.new(kind.girth * 0.8, kind.girth * 0.5, l.step * 1.08), "hide", HIDE))
		end
	end
end

local function move(l: Live)
	l.model:SetAttribute("At", Vector3.new(l.hunt.x, l.hunt.yaw, l.hunt.z)) -- her body on the clients follows this
	l.model:SetAttribute("Prey", Vector3.new(l.hunt.seen.x, 0, l.hunt.seen.z)) -- and looks there
	local list, frames = {}, {}
	for _, z in l.hunt:zones() do
		local p = l.parts[z.id]
		if z.broken then
			p.CanQuery, p.Transparency = false, 1
		end
		p:SetAttribute("Open", z.open)
		table.insert(list, p)
		table.insert(frames, CFrame.new(z.x, z.y, z.z) * CFrame.Angles(0, z.yaw, 0))
	end
	for i, p in l.back do
		local x, y, z, yaw = l.hunt:along(l.back0 + (i - 0.5) * l.step, 0, -0.18 * l.hunt.kind.girth)
		table.insert(list, p)
		table.insert(frames, CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0))
	end
	workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- feet hold on her only while she lies still
	local climb = l.hunt.stage == "slack" or l.hunt.stage == "carcass"
	if climb ~= l.climb then
		l.climb = climb
		for _, p in list do
			(p :: BasePart).CanCollide = climb and (p :: BasePart).CanQuery
		end
	end
end

---------------------------------------------------------------------- favour and standing

local function give(player: Player, id: string, n: number)
	local hook = ServerStorage:FindFirstChild("GiveItem") :: BindableFunction?
	if hook then
		local ok, why = pcall(hook.Invoke, hook, player, id, n)
		if not ok then
			warn("LeviathanService: salvage not given:", why)
		end
	end
end

local function standing(player: Player, faction: string, points: number)
	local m = ServerScriptService:FindFirstChild("ReputationService")
	if m then
		local ok, why = pcall(function()
			(require(m) :: any).add(player, faction, points)
		end)
		if not ok then
			warn("LeviathanService: standing not changed:", why)
		end
	end
end

-- Everyone on the hunted ship and its captain: they share how it ended.
local function aboard(l: Live): { Player }
	local list = {}
	local ship = ships[l.hunt.ship]
	for who in ship and ship.crew or {} do
		table.insert(list, who)
	end
	if l.player and not table.find(list, l.player) then
		table.insert(list, l.player)
	end
	return list
end

-- She circles the place she holds while nobody is hunted by her. Clients draw the shadow from this attribute.
local function showGuard(kindId: string)
	if not world then
		return -- the divers may name their places before this service starts; Service.start shows them
	end
	local at: Vector3? = guards[kindId]
	for _, l in live do
		if l.hunt.kind.id == kindId then
			at = nil
		end
	end
	world:SetAttribute("Guard" .. kindId, at)
end

-- The rite: the master of another house has to see it.
local function witnesses(l: Live): { Player }
	local list = {}
	local mine = l.player and l.player:GetAttribute("House")
	for _, ship in ships do
		local who = captainOf(ship)
		if who and who ~= l.player and not l.helpers[who] and (ship.x - l.hunt.x) ^ 2 + (ship.z - l.hunt.z) ^ 2 < Config.Mark.Reach ^ 2 then
			local house = who:GetAttribute("House")
			if house and house ~= mine then
				table.insert(list, who)
			end
		end
	end
	return list
end

local function close(player: Player?, how: string, region: string)
	local state = player and Favour.state(player)
	if not state then
		return
	end
	if how ~= "lost" then
		state.m = nil
	end
	if how == "letgo" then
		state.s[region] = os.time() + Config.Favour.LetGoPeace
	elseif how == "slain" then
		state.s[region] = os.time() + Config.Favour.SlainPeace
	elseif how == "escaped" or how == "yielded" then
		state.s[region] = os.time() + Config.Shelf.Forget
	end
end

---------------------------------------------------------------------- the carcass

local function near(l: Live, player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local heart = l.parts.heart or l.parts.throat
	return root ~= nil and (root.Position - heart.Position).Magnitude < Config.Carcass.Reach + heart.Size.Magnitude / 2
end

local function prompts(l: Live)
	local heart = l.parts.heart or l.parts.throat
	heart.CanQuery = true
	local function prompt(name: string, key: Enum.KeyCode, pad: Enum.KeyCode, hold: number, row: number, fn: (Player) -> boolean)
		local p = Instance.new("ProximityPrompt")
		p.ActionText, p.ObjectText, p.KeyboardKeyCode, p.GamepadKeyCode, p.HoldDuration = name, l.hunt.kind.name, key, pad, hold
		p.MaxActivationDistance, p.RequiresLineOfSight, p.Exclusivity = Config.Rail.Reach, false, Enum.ProximityPromptExclusivity.AlwaysShow
		p.UIOffset = Vector2.new(0, row * 74)
		p.Parent = heart
		table.insert(l.prompts, p)
		p.Triggered:Connect(function(player)
			if near(l, player) and fn(player) then
				p:Destroy()
			end
		end)
	end
	prompt("Speak the words", Enum.KeyCode.T, Enum.KeyCode.ButtonY, 1.5, -1, function(player)
		if l.hunt:words(player) then
			Favour.deed(player, "words")
			tell(l, "words", player.DisplayName)
		end
		return true
	end)
	prompt("Cut a share", Enum.KeyCode.E, Enum.KeyCode.ButtonX, Config.Rail.Hold, 0, function(player)
		local n, waste = l.hunt:cut(player)
		if n then
			for _, s in Items.share(l.hunt.kind, n) do
				give(player, s.id, s.count)
			end
			if waste then
				Favour.deed(player, "waste")
				Favour.say(player, "That was more than was given.")
			end
		end
		return l.hunt.shares <= 0
	end)
	local function choice(where: string)
		return function(player: Player): boolean
			-- with the captain gone the crew decides, or a heart would lie there for nobody
			if l.player and player ~= l.player or not l.player and not table.find(aboard(l), player) then
				Favour.say(player, "The heart-bone is the captain's to give.")
				return false
			end
			if not l.hunt:heart(where) then
				return true
			end
			local kind = l.hunt.kind
			if where == "sea" then
				Favour.deed(player, "heart")
				local state = Favour.state(player)
				if state then
					state.h[kind.gift] = true
				end
				Favour.say(player, "It sinks without a sound. Follow it down: she wants to see who gave it back.")
			else
				give(player, kind.bone, 1)
				standing(player, "bloc:sirens_end", Config.Standing.heart)
				standing(player, "h_pristane", Config.Standing.pristane)
				Favour.say(player, "Siren's End will hear of this before you are home.")
			end
			tell(l, "heart", where)
			for _, p in l.prompts do
				if string.find(p.ActionText, "Heart-bone", 1, true) then
					p:Destroy() -- one heart, one choice
				end
			end
			return false
		end
	end
	prompt("Heart-bone: give it back to the sea", Enum.KeyCode.Y, Enum.KeyCode.DPadUp, 2.5, 1, choice("sea"))
	prompt("Heart-bone: carry it to Siren's End", Enum.KeyCode.G, Enum.KeyCode.DPadDown, 2.5, 2, choice("house"))
end

---------------------------------------------------------------------- what a hunt tells us

local ctx = {
	realm = Realms.inside, sovereign = Realms.sovereign,
	height = Sea.height, deepness = Sea.deepness,
	tide = function(t: number): string
		local _, _, state = Sea.tide(t)
		return state
	end,
	ship = function(id: number): (any, string?)
		if sunk[id] then
			return nil, "sunk"
		end
		local s = ships[id]
		return s and hear(s) or nil, "gone"
	end,
	near = function(x: number, z: number, r: number): { any }
		return Ships.near(x, z, r)
	end,
	strike = function(id: number, hit: any)
		Ships.damage(id, hit)
	end,
	push = function(id: number, x: number, y: number, z: number)
		Ships.push(id, x, y, z)
	end,
	hold = function(id: number, holder: any, slow: number, seconds: number)
		Ships.hold(id, holder, slow, seconds)
	end,
	disturb = SeaService.disturb, calm = SeaService.calm,
	level = Sea.level,
	-- whoever is in the water near a blow; on a deck the hull takes it
	bodies = function(x: number, z: number, r: number): { any }
		local found = {}
		for _, player in Players:GetPlayers() do
			local body = player.Character
			local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
			local human = body and body:FindFirstChildOfClass("Humanoid")
			if root and human and human.Health > 0 and not Ships.riderAt(player) then
				local p = root.Position
				if (p.X - x) ^ 2 + (p.Z - z) ^ 2 <= r * r then
					table.insert(found, { key = player, x = p.X, y = p.Y, z = p.Z })
				end
			end
		end
		return found
	end,
	wound = function(player: any, amount: number, x: number, y: number, z: number)
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if human then
			if amount > 0 then -- thrown water only shoves
				human:TakeDamage(amount)
			end
			event:FireClient(player, "thrown", 0, x, y, z) -- a body is moved by its own player's machine
		end
	end,
} :: any

-- F2 only: the invisible shapes of a blow, made visible while it lands
local showing = false
local function shapes(l: Live): (({ any }, number) -> ())?
	if not showing then
		return nil
	end
	local shown: { Part } = {}
	return function(caps, still)
		for i = #caps + 1, #shown do
			shown[i]:Destroy()
			shown[i] = nil
		end
		for i, c in caps do
			local p = shown[i]
			if not p then
				p = Instance.new("Part")
				p.Name, p.Shape, p.Material, p.Color, p.Transparency = "Hitbox", Enum.PartType.Cylinder, Enum.Material.Neon, Color3.new(1, 0.25, 0.2), 0.6
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Parent = l.model
				shown[i] = p
			end
			local a, b = Vector3.new(c[1], c[2] + still, c[3]), Vector3.new(c[4], c[5] + still, c[6])
			local axis = (b - a).Magnitude > 0.1 and (b - a).Unit or Vector3.yAxis
			local up = math.abs(axis.Y) > 0.95 and Vector3.xAxis or Vector3.yAxis
			p.Size = Vector3.new(math.min(2048, (b - a).Magnitude + c[7]), c[7] * 2, c[7] * 2)
			p.CFrame = CFrame.lookAt((a + b) / 2, b + axis, up) * CFrame.Angles(0, math.pi / 2, 0)
		end
	end
end

local function lightning(x: number, z: number)
	local remotes = ReplicatedStorage:FindFirstChild("WorldRemotes")
	local sky = remotes and remotes:FindFirstChild("Lightning")
	if sky then
		sky:FireAllClients(Vector3.new(x, Sea.level(x, z, now()), z), math.random(1, 2 ^ 30))
	end
end

local on: { [string]: (Live, ...any) -> () } = {}
function on.stage(l, stage, left)
	local kind = l.hunt.kind
	local text = stage == "measure" and kind.question or stage == "hunt" and kind.title or nil
	tell(l, "stage", stage, kind.id, l.hunt.ship, left, text)
	if stage == "mark" and l.player then
		local state = Favour.state(l.player)
		if state then
			state.m = kind.region
		end
	elseif stage == "carcass" then
		prompts(l)
	end
	staged:Fire(kind.id, stage, l.player, l.hunt.ship, l.hunt.x, l.hunt.z)
end
function on.windup(l, id, x, z, seconds, text, reach, ship, beam)
	tell(l, "windup", id, x, z, seconds, text, reach, ship, beam)
	if id == "bolt" then -- the first lightning goes into her raised hands, the second where she throws it (drawn by WeatherFX)
		task.delay(seconds * CALL, function()
			if not l.hunt.over then
				lightning(l.hunt.x, l.hunt.z)
			end
		end)
	end
end
function on.blow(l, id, x, z)
	if id == "bolt" then
		lightning(x, z)
	end
	tell(l, "blow", id, x, z)
end
function on.broke(l, zone)
	tell(l, "broke", zone)
end
function on.slain(l)
	local seen = witnesses(l)
	local names = {}
	for _, who in seen do
		table.insert(names, who.Name)
	end
	if l.player then
		l.helpers[l.player] = true
	end
	for player in l.helpers do
		Favour.deed(player, "slain")
		Favour.earn(player, l.hunt.kind.id, "slain")
		local state = Favour.state(player)
		if state and #seen > 0 then
			state.r[l.hunt.kind.id] = (state.r[l.hunt.kind.id] or 0) + 1 -- the Rolls of the Cradle
			standing(player, "bloc:sirens_end", Config.Standing.witnessed)
		end
	end
	slain:Fire({ kind = l.hunt.kind.id, captain = l.player, witnesses = seen, at = os.time() })
	tell(l, "slain", #seen > 0 and names or nil)
end
function on.ended(l, how)
	local kind = l.hunt.kind
	if how == "slain" and not l.hunt.spoken and l.player then
		Favour.deed(l.player, "silent")
	elseif how == "letgo" and l.player then
		Favour.deed(l.player, "letgo")
		Favour.earn(l.player, kind.id, "letgo")
	end
	close(l.player, how, kind.region)
	tell(l, "ended", how, kind.id)
	ended:Fire(kind.id, how, l.player, l.hunt.x, l.hunt.z, aboard(l))
	live[l.id] = nil
	showGuard(kind.id)
	l.model:Destroy() -- parts, tags and prompts go with it
end

---------------------------------------------------------------------- for ships and other systems

function Service.begin(kindId: string, ship: any, player: Player?): number?
	if not Data.Kinds[kindId] then
		return nil
	end
	nextId += 1
	local id = nextId
	local model = Instance.new("Folder")
	model.Name = kindId .. id
	model.Parent = world
	local l: any = { id = id, player = player, model = model, parts = {}, back = {}, helpers = {}, prompts = {}, climb = false, step = 0 }
	local c = table.clone(ctx)
	c.emit = function(name: string, hunt: any, ...)
		l.hunt = hunt
		local fn = on[name]
		if fn then
			fn(l, ...)
		end
	end
	c.shapes = shapes(l)
	l.hunt = Hunt.new(c, kindId, hear(ship), now(), math.random(1, 2 ^ 30))
	live[id] = l
	showGuard(kindId)
	build(l)
	move(l)
	return id
end

function Service.hit(id: number, zone: string, amount: number, kind: string, _shipId: number?, player: Player?): number
	local l = live[id]
	if not l or type(amount) ~= "number" then
		return 0
	end
	if player then
		l.helpers[player] = true
		if (thunder[player] or 0) > now() and l.hunt.zone[zone] then
			thunder[player] = nil
			amount += BOLT
			local p = l.parts[zone].Position
			tell(l, "thunder", p.X, p.Y, p.Z)
		end
	end
	local taken, how = l.hunt:hit(zone, amount, kind)
	if live[id] and taken > 0 then
		tell(l, "hit", zone, how)
	end
	return taken
end

local function lureAll(x: number, z: number, seconds: number, reach: number)
	for _, l in live do
		if (l.hunt.x - x) ^ 2 + (l.hunt.z - z) ^ 2 < reach * reach then
			l.hunt:lure(x, z, seconds)
		end
	end
end

-- A light or a sound that draws the hunting beasts within reach (default Config.Lure).
function Service.lure(x: number, z: number, seconds: number, reach: number?)
	lureAll(x, z, seconds, reach or Config.Lure)
end

-- The place a leviathan holds, once per site: her shadow circles there while she hunts nobody. Without a place she leaves it.
function Service.guard(kindId: string, x: number?, z: number?, radius: number?)
	for _, id in Data.Order do -- small letters are welcome: the divers name them so
		if string.lower(id) == string.lower(kindId) then
			if x and z and Realms.sovereign(x, z) > 0 then
				x = nil -- none of them keeps anything in his water
			end
			guards[id] = (x and z) and Vector3.new(x, radius or 900, z) or nil :: any
			showGuard(id)
		end
	end
end

-- Beasts within radius of a place, for a crew's dread and for lookouts. up = she shows above the water.
function Service.near(x: number, z: number, radius: number): { { id: number, kind: string, stage: string, up: boolean, x: number, z: number } }
	local out = {}
	for id, l in live do
		local h = l.hunt
		if (h.x - x) ^ 2 + (h.z - z) ^ 2 <= radius * radius then
			table.insert(out, { id = id, kind = h.kind.id, stage = h.stage, up = h.stage == "measure" or h.stage == "hunt" or h.stage == "slack", x = h.x, z = h.z })
		end
	end
	return out
end

function Service.pull(id: number): number
	local l = live[id]
	return l and l.hunt:pull() or 0
end

---------------------------------------------------------------------- skills that need a leviathan or a ship

local function skills()
	local S = Favour.onSkill
	function S.echo(_player, ship)
		quiet[ship.id] = now() + 12
		return true
	end
	function S.thunder(player)
		thunder[player] = now() + 10
		return true
	end
	function S.harbour(_player, ship)
		lureAll(ship.x + math.sin(ship.yaw) * 160, ship.z + math.cos(ship.yaw) * 160, 20, Config.Net.Interest)
		return true
	end
	function S.reveal(player)
		event:FireClient(player, "reveal", 0, 15)
		return true
	end
	-- the rock is a place ships run onto, not terrain: whoever comes near it is held
	function S.reef(_player, ship)
		local x, z = ship.x + math.sin(ship.yaw) * 90, ship.z + math.cos(ship.yaw) * 90
		event:FireAllClients("reef", 0, x, z, 20)
		task.spawn(function()
			for _ = 1, 20 do
				for _, other in Ships.near(x, z, 45) do
					if other.id ~= ship.id then
						Ships.hold(other.id, S, 0.85, 1.2)
						Ships.damage(other.id, { amount = 14, kind = "ram", x = x, z = z })
					end
				end
				task.wait(1)
			end
		end)
		return true
	end
	function S.carry(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or Ships.riderAt(player) then
			return false
		end
		for _, ship in ships do
			if ship.owner == player or ship.crew[player] then
				local _, y = Ships.pose(ship.id)
				root.CFrame = CFrame.new(ship.x, (y or 0) + 16, ship.z)
				return true
			end
		end
		return false
	end
end

---------------------------------------------------------------------- the clock

local function look()
	table.clear(ships)
	for _, s in Ships.near(0, 0, EVERYWHERE) do
		ships[s.id] = s
	end
end

local function hunted(player: Player): boolean
	for _, l in live do
		if l.player == player then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------- her blessing

-- She shows herself only here. The swimmer hangs still in her keeping; the client darkens the sea and shows her.
local function bless(player: Player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or Favour.blessing[player] then
		return
	end
	local held = root.Anchored
	local shield = Instance.new("ForceField")
	shield.Visible, shield.Parent = false, player.Character
	root.Anchored = true
	Favour.blessing[player] = now() + Config.Bless.Seconds
	Favour.touch(player) -- breath and cold stop now
	event:FireClient(player, "blessing", 0, Config.Bless.Seconds, Favour.preview(player))
	task.delay(Config.Bless.Seconds, function()
		shield:Destroy()
		if root.Parent then
			root.Anchored = held
		end
		if Favour.blessing[player] then -- still here, so it counts
			Favour.blessing[player] = nil
			Favour.bless(player)
			event:FireClient(player, "favour", 0, Favour.describe(player), false)
		end
	end)
end

local function called()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and not Favour.blessing[player] and Favour.owed(player) then
			local p = root.Position
			if Sea.deepness(p.X, p.Z) >= Config.Bless.Deep and p.Y < Sea.height(p.X, p.Z, now()) - Config.Bless.Under and #Service.near(p.X, p.Z, Config.Bless.Clear) == 0 then
				bless(player)
			end
		end
	end
end

-- A captain who lost the line is captain again on return, as long as she still hunts the ship.
local function returned()
	for _, l in live do
		local ship = not l.player and ships[l.hunt.ship]
		local owner = ship and ship.owner
		if owner and owner.Parent then
			l.player = owner
		end
	end
end

-- Whose waters is this? For charts, crews, the sea and the music. "Sovereign" is no leviathan: it is the sea around StormWall.
function Service.realm(x: number, z: number): (string?, number)
	local his = Realms.sovereign(x, z)
	if his > 0 then
		return "Sovereign", his
	end
	return Realms.at(x, z)
end

-- Crossing a border: the sign is told once, and boons that are stronger at home start or stop.
local north: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- who has been told that the sea turns them back
local function borders()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local x, z, was = root.Position.X, root.Position.Z, Favour.realm[player]
			local _, _, push = Realms.passage(x, z)
			if push > 0 and not north[player] then
				north[player] = true
				event:FireClient(player, "passage", 0)
			elseif push == 0 and Realms.inside("Shaqum", x, z) < 0 then
				north[player] = nil
			end
			local out = was and (if was == "Sovereign" then Realms.sovereign(x, z) else Realms.inside(was, x, z)) or -math.huge
			if out < -Config.Realm.Border then
				local is = if Realms.sovereign(x, z) > 0 then "Sovereign" else Realms.at(x, z)
				if is ~= was then
					Favour.realm[player] = is
					Favour.touch(player)
					event:FireClient(player, "realm", 0, is)
				end
			end
		end
	end
end

-- Who has sailed too far out?
local function watch(dt: number)
	local n, taken = 0, {}
	for _, l in live do
		n += 1
		taken[l.hunt.ship] = true
	end
	for _, ship in ships do
		local player = captainOf(ship)
		if player and not taken[ship.id] and not hunted(player) then
			local own, his = Realms.at(ship.x, ship.z), Realms.sovereign(ship.x, ship.z) > 0
			local kind = if his then nil elseif own then Data.Kinds[own] else Data.ofRegion(Sea.region(ship.x, ship.z))
			local region = kind and kind.region or ""
			local state = kind and Favour.state(player)
			if state and Sea.deepness(ship.x, ship.z) >= (own and Config.Mark.Own or Config.Mark.Deep) and (state.s[region] or 0) < os.time() then
				local need = (state.m == region or state.p < 0 or own and Realms.heart(own, ship.x, ship.z)) and Config.Mark.Quick or own and Config.Mark.Need or Config.Mark.Far
				out[player] = (out[player] or 0) + dt / need -- a share, so that crossing a border keeps what she already knows
				if out[player] >= 1 and n < Config.MaxHunts then
					out[player] = nil
					n += 1
					Service.begin(kind.id, ship, player)
				end
			else
				out[player] = nil
			end
		end
	end
end

local sinceTick, sinceWatch = 0, 0
local function beat(dt: number)
	sinceTick += dt
	sinceWatch += dt
	if sinceTick < Config.Tick then
		return
	end
	sinceTick = 0
	local watching = sinceWatch >= 2
	if next(live) or watching then
		look()
	end
	if watching then
		returned()
		borders()
		watch(sinceWatch)
		called()
		sinceWatch = 0
	end
	local t = now()
	for id, l in table.clone(live) do
		l.hunt:step(t)
		if live[id] then
			move(l)
		end
	end
end

---------------------------------------------------------------------- what clients ask

local ask: { [string]: (Player, ...any) -> (boolean, string?) } = {}
function ask.offer(player)
	local ok, why = Favour.offer(player)
	if ok then
		for _, l in live do
			if l.player == player then
				l.hunt:give()
			end
		end
	end
	return ok, why
end
function ask.carry(player, id, on_)
	if type(id) ~= "string" then
		return false, nil
	end
	return Favour.carry(player, id, on_ == true)
end
function ask.use(player, id)
	if type(id) ~= "string" then
		return false, nil
	end
	return Favour.use(player, id)
end
function ask.panel()
	return true, nil
end

local function onAsk(player: Player, what: any, ...)
	local fn = type(what) == "string" and ask[what]
	local b = asks[player] or { left = Config.Net.Asks, at = os.clock() }
	asks[player] = b
	b.left, b.at = math.min(Config.Net.Asks, b.left + (os.clock() - b.at) * 2), os.clock()
	if not fn or b.left < 1 then
		return
	end
	b.left -= 1
	local ok, why = fn(player, ...)
	if not ok and why then
		Favour.say(player, why)
	end
	event:FireClient(player, "favour", 0, Favour.describe(player), what == "panel")
end

---------------------------------------------------------------------- F2

local function admin(op: string, player: Player, args: any): any
	local a = type(args) == "table" and args or {}
	local mine: any
	for _, l in live do
		if l.player == player then
			mine = l
		end
	end
	if op == "favour" then
		return { ok = Favour.setTier(player, a.tier), msg = "The sea has changed its mind about you." }
	elseif op == "gifts" then
		local state = Favour.state(player)
		if not state then
			return { ok = false, msg = "Play a character first." }
		end
		for _, b in require(folder.SeaFavour).List do
			if b.whose and (not a.kind or b.whose == a.kind) then
				state.g[b.id] = true
			end
		end
		Favour.touch(player)
		return { ok = true, msg = a.kind and ("Everything " .. a.kind .. " gives is yours.") or "All that the five give is yours." }
	elseif op == "bless" then
		if not Favour.state(player) then
			return { ok = false, msg = "Play a character first." }
		end
		bless(player)
		return { ok = true, msg = "She has come for you." }
	elseif op == "boxes" then
		showing = not showing
		for _, l in live do
			l.hunt.contact = nil
			for _, p in l.model:GetChildren() do
				if p.Name == "Hitbox" then
					p:Destroy()
				end
			end
			l.hunt.ctx.shapes = shapes(l)
		end
		return { ok = true, msg = showing and "You see what her blows touch." or "The shapes are hidden again." }
	elseif op == "clear" then
		for _, l in table.clone(live) do
			l.hunt:finish("lost")
		end
		return { ok = true, msg = "The sea is empty." }
	elseif op == "call" then
		look()
		local shipId = Ships.riderAt(player)
		local ship = shipId and ships[shipId]
		if not ship then
			return { ok = false, msg = "Stand on a ship first." }
		end
		if mine then
			mine.hunt:finish("lost")
		end
		local id = Service.begin(a.kind, ship, player)
		if id and a.stage then
			live[id].hunt:force(a.stage)
		end
		return { ok = id ~= nil, msg = id and (Data.Kinds[a.kind].name .. " has noticed you.") or "No such leviathan." }
	elseif not mine then
		return { ok = false, msg = "Nothing is hunting you." }
	elseif op == "stage" then
		local order = { "hush", "mark", "shadow", "measure", "hunt", "slack", "carcass" }
		local i = table.find(order, mine.hunt.stage) or 1
		mine.hunt:force(order[math.min(#order, i + 1)])
		return { ok = true, msg = "Now: " .. mine.hunt.stage }
	elseif op == "break" then
		for _, id in mine.hunt.order do
			if mine.hunt:open(id) then
				mine.hunt:hit(id, mine.hunt.zone[id].hp + 1, "bolt")
				return { ok = true, msg = id .. " is broken." }
			end
		end
		return { ok = false, msg = "Nothing is open now." }
	end
	return { ok = false, msg = "Unknown leviathan tool." }
end

function Service.start()
	if world then
		return
	end
	world = Instance.new("Folder")
	world.Name = "Leviathans"
	world.Parent = workspace
	local meshes = ReplicatedStorage:FindFirstChild("LeviathanMeshes")
	for _, kind in meshes and meshes:GetChildren() or {} do
		Hitbox.Live[kind.Name] = kind:GetAttribute("Living") == true -- meshes with the finer skeleton move by LeviathanLiving, and strike so
	end
	for id in guards do
		showGuard(id)
	end
	local remotes = Instance.new("Folder")
	remotes.Name = "LeviathanRemotes"
	event = Instance.new("RemoteEvent")
	event.Name = "Event"
	event.Parent = remotes
	local askRemote = Instance.new("RemoteEvent")
	askRemote.Name = "Ask"
	askRemote.Parent = remotes
	askRemote.OnServerEvent:Connect(onAsk)
	remotes.Parent = ReplicatedStorage
	Ships.Sunk:Connect(function(id)
		sunk[id] = true
		task.delay(60, function()
			sunk[id] = nil -- the ship is long gone from the list by then
		end)
	end)
	Ships.OilDropped:Connect(function(x, z, _depth, seconds)
		lureAll(x, z, seconds, Config.Lure)
	end)
	Players.PlayerRemoving:Connect(function(player)
		out[player], thunder[player], asks[player] = nil, nil, nil
		for _, l in live do
			l.helpers[player] = nil
			if l.player == player then
				l.player = nil -- the mark is saved with the captain; the beast stays with the ship
			end
		end
	end)
	local hook = Instance.new("BindableFunction")
	hook.Name = "LeviathanAdmin"
	hook.OnInvoke = admin
	hook.Parent = ServerStorage
	skills()
	RunService.Heartbeat:Connect(beat)
end

return Service
