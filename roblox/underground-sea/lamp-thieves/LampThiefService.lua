--!strict
-- Purpose: the lamp thieves on the server: who gets a visit, the ship's lamp going dark and coming back, their blows and wounds through CombatServer, what they leave.
-- Dependencies: ReplicatedStorage.LampThieves (Data, Road, Mind and the movement code), Below, ShipService, CompanyService (optional: the lamp in the captain's book), CreatureStrikes.add,
--   CombatServer's hooks CombatNPC and CreatureStruck, hooks GiveItem / SpawnLootBag.
-- Public: LampThiefService.start(), .call(kind, shipId, sure?) -> ok, why; .leave(shipId?) -> number; .count(); .stole (signal: shipId, kind), .gaveBack (signal: shipId, kind); ServerStorage.LampThiefAdmin.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Folder = ReplicatedStorage:WaitForChild("LampThieves")
local Data = require(Folder:WaitForChild("LampThiefData")) :: any
local Road = require(Folder:WaitForChild("LampThiefRoad")) :: any
Road.use(require(ReplicatedStorage:WaitForChild("Ships"):WaitForChild("ShipConfig")))
local Mind = require(Folder:WaitForChild("LampThiefMind")) :: any

local FPS = 60
local IDLE = 1 / 20 -- seconds between two steps of a body that does not strike
local BODY = 1 / 12 -- seconds between two reports of where blades can meet it
local FEET = 3 -- a person's middle over the deck

type Thief = {
	id: number, kind: string, ship: any, mind: any, model: Model, root: BasePart, hum: Humanoid,
	owed: number, bodyAt: number, began: number?, health: number, water: any, foe: Player?, over: boolean, killer: Player?, links: { RBXScriptConnection },
}

local Service = {}
local stole, gaveBack = Instance.new("BindableEvent"), Instance.new("BindableEvent")
Service.stole, Service.gaveBack = stole.Event, gaveBack.Event

local thieves: { [number]: Thief } = {} -- by ship id: never two on one ship
local byModel: { [Model]: Thief } = {}
local dark: { [number]: { untilAt: number, held: boolean } } = {} -- ships whose lamp is gone
local quiet: { [number]: number } = {} -- ship id -> no visit before
local calm: { [number]: number } = {} -- the same for snuffers
local ids = 0
local remote: RemoteEvent
local folder: Folder
local ShipService: any, CompanyService: any
local random = Random.new()

local function combat(action: string, ...: any): any
	local hook = ServerStorage:FindFirstChild("CombatNPC") :: BindableFunction?
	return if hook then hook:Invoke(action, ...) else nil
end
local function say(ship: any, title: string, text: string, warn: boolean?)
	if ShipService.muster.say then ShipService.muster.say(ship, title, text, warn) end
end

---------------------------------------------------------------------- the ship's lamp

local function book(ship: any): any
	return CompanyService and ship.owner and CompanyService.state(ship.owner) or nil
end
local function lit(ship: any): boolean
	return (ship.lit or ship.captain) and not dark[ship.id] and true or false
end
-- While the lamp is gone nobody can light it: the flag for the clients, and the captain's book, which the company reads every second.
local function keepDark(now: number)
	for id, d in dark do
		local ship = ShipService.get(id)
		if not ship then
			dark[id] = nil
		elseif not d.held and now >= d.untilAt then
			dark[id] = nil
			say(ship, "A new lamp is rigged", "The hands have made one of what there was. It can be lit again.")
		else
			ship.lit = nil
			local c = book(ship)
			if c and c.lamp then
				c.lamp = false
				CompanyService.push(ship.owner)
				say(ship, "There is no lamp to light", d.held and "The thief on the stern post still has it." or "The hands are rigging a new one.", true)
			end
		end
	end
end
local function take(t: Thief)
	dark[t.ship.id] = { untilAt = math.huge, held = true }
	t.ship.lit = nil
	local c = book(t.ship)
	if c then
		c.lamp = false
		CompanyService.push(t.ship.owner)
	end
	say(t.ship, "The stern lamp is out", "It did not go out by itself. Something on the post has a light in it.", true)
	remote:FireAllClients("has", t.ship.id, true)
	stole:Fire(t.ship.id, t.kind)
end
local function giveBack(t: Thief)
	local ship = t.ship
	if not dark[ship.id] then return end
	dark[ship.id] = nil
	local c = book(ship)
	if c then
		c.lamp = (c.hold.oil or 0) >= 1
		ship.lit = c.lamp and true or nil
		CompanyService.push(ship.owner)
	else
		ship.lit = true
	end
	say(ship, "It let the lamp go", "Somebody hangs it back on its hook, still burning.")
	gaveBack:Fire(ship.id, t.kind)
end

---------------------------------------------------------------------- what it knows

-- Riders are known in the ship's own space, so no lag of the waves is in it.
local function look(t: Thief): any
	local s = t.ship.state
	t.water = Road.water(s.x, s.z, s.yaw)
	local frame = Road.frame(0, s.y, 0, 0, s.pitch, s.roll)
	local best, far, foe, atLamp = nil :: Player?, math.huge, nil, false
	local from = t.mind.sim.frames.S26 or t.mind.sim.frames.P3
	local middle = from and t.mind:middle() or Road.lamp(t.mind.road, frame)
	for _, player in Players:GetPlayers() do
		local id, at = ShipService.riderAt(player)
		local char = player.Character
		if id == t.ship.id and at and char and char:GetAttribute("CombatState") ~= "downed" then
			local p = Road.at(frame, Road.fromGame(at.X, at.Y + FEET, at.Z))
			local d = vector.magnitude(p - middle)
			if d < far then best, far, foe = player, d, p end
			if at.Z > t.mind.road.line.deck - t.mind.def.near then atLamp = true end
		end
	end
	if t.mind.sim.mode ~= "strike" then t.foe = best elseif t.foe ~= best then -- it keeps to the one it began with
		local id, at = nil, nil
		if t.foe and t.foe.Parent then id, at = ShipService.riderAt(t.foe) end
		if id == t.ship.id and at then foe = Road.at(frame, Road.fromGame(at.X, at.Y + FEET, at.Z)) end
	end
	return { ship = frame, lit = lit(t.ship), foe = foe, foeFar = far, atLamp = atLamp, free = combat("state", t.model) == "idle", frames = t.began and (os.clock() - t.began) * FPS or nil }
end

local function show(t: Thief, name: string, args: any?)
	remote:FireAllClients("order", t.ship.id, name, args and args.to, args and t.foe and t.foe.UserId)
end

---------------------------------------------------------------------- its body for blades, and its blows

local function report(t: Thief)
	local s = t.water
	local x, y, z = Road.back(s, t.mind:middle())
	local at = Vector3.new(x, y, z)
	t.root.CFrame = CFrame.new(at)
	local list, size = {}, 0
	for i, b in t.mind:bodies() do
		local from, to = Vector3.new(Road.back(s, b.a)) - at, Vector3.new(Road.back(s, b.b)) - at
		list[i] = { from = from, to = to, radius = b.r }
		size = math.max(size, from.Magnitude, to.Magnitude)
	end
	-- the hook copies what it is given, so a body that moves is told again; the same call as when it was made
	combat("register", t.model, { creature = t.kind, strikes = t.kind, walkSpeed = 0, bodies = list, size = size, weapon = { Creature = true, Reach = t.mind.def.reach + 6 } })
end

local function boxes(t: Thief) -- F2, Tools, "Hitboxes": only for admins who asked for it
	local trace = t.mind.trace
	local now = trace[#trace]
	if not (now and now.shapes) then return end
	local combatRemote = ReplicatedStorage:FindFirstChild("CombatRemote") :: RemoteEvent?
	for _, player in Players:GetPlayers() do
		if combatRemote and player:GetAttribute("HitboxView") and ShipService.riderAt(player) == t.ship.id then
			for _, rod in now.shapes do
				combatRemote:FireClient(player, "Box", t.model, Vector3.new(Road.back(t.water, rod.a)), Vector3.new(Road.back(t.water, rod.b)), rod.r)
			end
		end
	end
end

-- What CombatServer asks of a creature: the numbers of its blow, and whom it touches. The body is run on to the frame that is asked for.
local function strikesOf(kind: string): any
	local def = Data.Kinds[kind]
	local from, to, ends = def.from * FPS, def.to * FPS, def.to * FPS + 30
	local attack = {
		id = "Strike", kind = def.heavy and "heavy" or "light",
		atk = {
			Damage = def.damage, Poise = def.poise, Cost = 0, Knockback = def.knockback, Lift = 0, Windup = def.from, Active = def.to - def.from, Recovery = 0.5,
			HyperArmor = def.armor, Zone = "mid", Kind = def.heavy and "heavy" or "light", Move = "Strike", Anim = { "Strike" }, Range = def.reach, Cone = 0.35,
		},
		move = { id = "Strike", kind = def.heavy and "heavy" or "light", type = "blunt", armor = def.armor, zone = "mid" },
		clip = { len = ends, startup = from, recovery = 30, marks = { HitStart = from, HitEnd = to, Cancel = ends } },
	}
	return {
		start = function(id: string): any
			return if id == "Strike" then attack else nil
		end,
		touch = function(_id: string, f0: number, f1: number, _root: CFrame, q0: Vector3, q1: Vector3, radius: number, _scale: number?, char: Model): number?
			local t = byModel[char]
			if not t or t.over then return nil end
			t.mind:blowsUntil(f1)
			return t.mind:touch(f0, f1, Road.into(t.water, q0.X, q0.Y, q0.Z), Road.into(t.water, q1.X, q1.Y, q1.Z), radius)
		end,
	}
end

---------------------------------------------------------------------- coming and going

local function leaveLoot(t: Thief)
	local items = {}
	for _, l in t.mind.def.loot do
		local n = random:NextInteger(l.least, l.most)
		if n > 0 then items[l.id] = n end
	end
	if t.ship.owner and ShipService.muster.share then
		ShipService.muster.share(t.ship, items) -- everyone on the roll has a part in it
		return
	end
	local who = t.foe -- a ship without a company: whoever stood nearest. A bag on the deck would stay behind when she sails on.
	local char = who and who.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local give = ServerStorage:FindFirstChild("GiveItem") :: BindableFunction?
	if not (who and root and give) then return end
	local over = {}
	for id, n in items do
		local left = give:Invoke(who, id, n) or 0
		if left > 0 then table.insert(over, { id = id, count = left }) end
	end
	local bag = ServerStorage:FindFirstChild("SpawnLootBag") :: BindableFunction?
	if #over > 0 and bag then bag:Invoke(root.Position, over) end
end

local function remove(t: Thief, withLamp: boolean)
	if thieves[t.ship.id] == t then thieves[t.ship.id] = nil end
	byModel[t.model] = nil
	for _, l in t.links do l:Disconnect() end
	t.model:Destroy()
	remote:FireAllClients("gone", t.ship.id)
	local d = dark[t.ship.id]
	if d and d.held then
		if withLamp then
			d.held, d.untilAt = false, os.clock() + Data.Lamp.Dark
			say(t.ship, "It is gone, and the lamp with it", "The hands look for something that will hold a flame. It will take them a while.", true)
		else
			giveBack(t)
		end
	end
	quiet[t.ship.id] = os.clock() + Data.Visits.Quiet
	if t.kind == "Snuffer" then calm[t.ship.id] = os.clock() + Data.Visits.SnufferQuiet end
end

local function describe(t: Thief): (string, number, string, number, any)
	return "came", t.ship.id, t.kind, t.mind.seed, { hull = t.ship.hull, at = Mind.place(t.kind, t.mind.sim), mode = t.mind.sim.mode, to = t.mind.sim.args.to, has = t.mind.holds }
end

function Service.call(kind: string, shipId: number): (boolean, string?)
	local def, ship = Data.Kinds[kind], ShipService.get(shipId)
	if not def or not ship then return false, "No such ship." end
	if thieves[shipId] then return false, "One is on her already." end
	ids += 1
	local mind = Mind.new(kind, ship.hull, ids % 97 + 1, function() return random:NextNumber() end)
	if not mind then return false, Road.of(ship.hull) and "It finds no post on her that it can wind itself round." or "It cannot climb to her lamp." end
	local model = Instance.new("Model")
	model.Name = def.name
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency, root.Anchored = "HumanoidRootPart", Vector3.new(3, 3, 3), 1, true
	root.CanCollide, root.CanTouch, root.CanQuery, root.CastShadow = false, false, false, false
	root.CFrame = CFrame.new(ship.state.x, ship.state.y - 20, ship.state.z)
	root.Parent = model
	model.PrimaryPart = root
	local hum = Instance.new("Humanoid")
	hum.MaxHealth, hum.Health, hum.DisplayName, hum.NameDisplayDistance, hum.HealthDisplayDistance = def.health, def.health, def.name, 0, 30 -- no name over it: it plays a spar
	hum.RequiresNeck, hum.BreakJointsOnDeath, hum.EvaluateStateMachine = false, false, false
	hum.Parent = model
	model:SetAttribute("Kind", kind)
	model.Parent = folder
	local t: Thief = { id = ids, kind = kind, ship = ship, mind = mind, model = model, root = root, hum = hum, owed = 0, bodyAt = 0, began = nil, health = def.health, water = Road.water(ship.state.x, ship.state.z, ship.state.yaw), foe = nil, over = false, killer = nil, links = {} }
	if not combat("register", model, { creature = kind, strikes = kind, walkSpeed = 0, bodies = {}, size = 20, weapon = { Creature = true, Reach = def.reach + 6 } }) then
		model:Destroy()
		return false, "The combat system does not answer."
	end
	hum.MaxHealth, hum.Health = def.health, def.health
	table.insert(t.links, hum.HealthChanged:Connect(function(health)
		if health < t.health and not t.over then
			t.over = health <= 0
			t.began = if t.mind.sim.mode == "strike" then t.began else nil
			mind:struck(t.over)
			if t.over then leaveLoot(t) end
		end
		t.health = health
	end))
	thieves[shipId], byModel[model] = t, t
	remote:FireAllClients(describe(t))
	return true, nil
end

function Service.leave(shipId: number?): number
	local n = 0
	for id, t in table.clone(thieves) do
		if shipId == nil or shipId == id then
			remove(t, false)
			n += 1
		end
	end
	return n
end
function Service.count(): number
	local n = 0
	for _ in thieves do n += 1 end
	return n
end

---------------------------------------------------------------------- the clock

local function step(dt: number)
	if next(thieves) == nil then return end
	local now = os.clock()
	for _, t in thieves do
		local ship = t.ship
		if ShipService.get(ship.id) ~= ship or ship.damage.sinkingAt then
			remove(t, false)
			continue
		end
		t.owed += dt
		local striking = t.mind.sim.mode == "strike"
		if not striking then t.began = nil end
		if not striking and t.owed < IDLE then continue end
		local passed = math.min(t.owed, 0.2)
		t.owed = 0
		local senses = look(t)
		if striking and combat("state", t.model) == "stunned" then t.mind:parried() end -- somebody broke its poise
		local gone, withLamp = false, false
		for _, e in t.mind:step(passed, senses) do
			if e[1] == "order" then
				show(t, e[2], e[3])
			elseif e[1] == "stole" then
				take(t)
			elseif e[1] == "lost" then
				remote:FireAllClients("has", ship.id, false)
				giveBack(t)
			elseif e[1] == "strike" then
				combat("attack", t.model, "Strike")
				if combat("state", t.model) == "windup" then
					t.began = os.clock()
					t.mind:strike(t.foe and t.foe.UserId) -- its order goes out with the next step
				end
			elseif e[1] == "gone" then
				gone, withLamp = true, e[2]
			end
		end
		if striking then boxes(t) end
		if gone then
			remove(t, withLamp)
		elseif now - t.bodyAt > BODY then
			t.bodyAt = now
			report(t)
		end
	end
end

local function lookRound()
	local V = Data.Visits
	local now = os.clock()
	local world = ShipService.world()
	if not world then return end -- the ships have not started yet
	keepDark(now)
	if Service.count() >= V.Most then return end
	for id, ship in world.ships do
		local s = ship.state
		if s.y < V.Deep and not thieves[id] and lit(ship) and not ship.captain and not ship.damage.sinkingAt and Road.of(ship.hull) and now > (quiet[id] or 0) then
			local crewed = false
			for _, player in Players:GetPlayers() do
				if ShipService.riderAt(player) == id then crewed = true break end
			end
			if crewed and random:NextNumber() < V.Every / V.Mean then
				local kind = "Stalk"
				if Road.of(ship.hull).line.turns and now > (calm[id] or 0) and random:NextNumber() < V.Snuffer then kind = "Snuffer" end
				Service.call(kind, id)
				if Service.count() >= V.Most then return end
			end
		end
	end
end

-- F2, tab Below: LampThiefAdmin:Invoke("Stalk" | "Snuffer" | "next" | "strike" | "leave", player) -> { ok, msg }
local function admin(what: string, player: Player): any
	local id = ShipService.riderAt(player)
	if not id then return { ok = false, msg = "Stand on a ship first (F2, Ships: Sail)." } end
	local t = thieves[id]
	if Data.Kinds[what] then
		local ok, why = Service.call(what, id)
		if ok and not lit(ShipService.get(id)) then -- for a try the lamp burns
			local ship = ShipService.get(id)
			local c = book(ship)
			dark[id], ship.lit = nil, true
			if c then c.lamp = true end
		end
		return { ok = ok, msg = ok and Data.Kinds[what].name .. " comes up the stern post" or why }
	elseif not t then
		return { ok = false, msg = "Nothing is on this ship." }
	elseif what == "next" then
		return { ok = true, msg = "It goes on from: " .. t.mind:hurry() }
	elseif what == "strike" then
		t.mind.angry, t.mind.blows = true, 0
		return { ok = true, msg = "Come within " .. t.mind.def.reach .. " studs of it" }
	elseif what == "leave" then
		Service.leave(id)
		return { ok = true, msg = "It is gone, the lamp is back" }
	end
	return { ok = false, msg = "Unknown." }
end

function Service.start()
	ShipService = require(ServerScriptService:WaitForChild("ShipService"))
	local company = ServerScriptService:FindFirstChild("CompanyService")
	CompanyService = company and require(company) or nil
	local strikes = require(ServerScriptService:WaitForChild("CreatureStrikes")) :: any
	for _, kind in Data.Order do strikes.add(kind, strikesOf(kind)) end
	remote = Instance.new("RemoteEvent")
	remote.Name, remote.Parent = "LampThiefRemote", ReplicatedStorage
	folder = Instance.new("Folder")
	folder.Name, folder.Parent = "LampThiefBodies", workspace
	local struck = ServerStorage:WaitForChild("CreatureStruck") :: BindableEvent
	struck.Event:Connect(function(model: Model, _target: Model, _attack: string, result: string)
		local t = byModel[model]
		if t and not t.over and result == "parried" then t.mind:parried() end
	end)
	remote.OnServerEvent:Connect(function(player: Player, what: any) -- a client that came later asks once
		if what ~= "list" or player:GetAttribute("LampThiefListed") then return end
		player:SetAttribute("LampThiefListed", true)
		for _, t in thieves do remote:FireClient(player, describe(t)) end
	end)
	local hook = Instance.new("BindableFunction")
	hook.Name, hook.OnInvoke, hook.Parent = "LampThiefAdmin", admin, ServerStorage
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			task.wait(Data.Visits.Every)
			local ok, why = pcall(lookRound)
			if not ok then warn("LampThiefService: " .. tostring(why)) end
		end
	end)
end

return Service
