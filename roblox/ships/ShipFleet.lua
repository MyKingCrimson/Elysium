--!strict
-- Purpose: every ship this client knows: what the server says of each, and how she is predicted and drawn. Each part of each ship stands on its own: a fault in one crew stops that crew, nothing else.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipPredict, ShipWhirl, ShipDeck, ShipView, ShipCrew, ShipFire, ShipLine, ShipSpray, ShipLoad), Sea, ElysiumUI.
-- Public: ShipFleet.ships, .Wakes, .sea, .wind(), .init(client, guard), .add(d), .drop(id), .state(...), .flags(ship, flags, at), .frame(now, dt, eye, mine?, sight?), .share() -> how much of the other crews is drawn, .stop().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipPredict = require(Ships:WaitForChild("ShipPredict")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local ShipFire = require(Ships:WaitForChild("ShipFire")) :: any
local ShipLine = require(Ships:WaitForChild("ShipLine")) :: any
local ShipSpray = require(Ships:WaitForChild("ShipSpray")) :: any
local ShipLoad = require(Ships:WaitForChild("ShipLoad")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local Net = ShipConfig.Net
local CFG = {
	FarStep = 900, -- studs beyond which a ship is drawn at a third of the frames
	CrewSees = 200, -- studs within which her hands watch for a sea coming aboard
	Unseen = 6, -- a crew outside the picture moves once in so many frames
	Aside = 1.1, -- how much wider than the picture counts as in it
	Anew = 3, -- faults in a row after which a crew is made anew
	Model = 2, -- seconds between two looks whether the model of a ship drawn as a plain hull has arrived
}

local ShipFleet = {}
local ships: { [number]: any } = {}
local Wakes: { any } = {}
ShipFleet.ships, ShipFleet.Wakes = ships, Wakes

ShipFleet.sea = ShipWaters.upper.hull
local windNow = { x = 0, z = -1, strength = 1 }
local client: any, guard: any
local load = ShipLoad.new(UI.isTouch())
local order: { any } = {} -- mine first, then the others in turn
local frameNo = 0

function ShipFleet.wind(): any
	local a = math.rad(ReplicatedStorage:GetAttribute("W_WindAngle") or 20)
	windNow.x, windNow.z = math.cos(a), math.sin(a)
	return windNow
end
local wind = ShipFleet.wind

---------------------------------------------------------------------- what the server says of a ship

-- What can be seen of the damage (ShipDamage.flags). The events bring the exact moment; this puts right whoever missed them.
local function setFlags(ship: any, flags: number, at: number, new: boolean?)
	if flags == ship.flags or at < (ship.flagsFrom or 0) then
		return
	end
	local now = workspace:GetServerTimeNow()
	local down, wreck = bit32.btest(flags, 2), bit32.btest(flags, 4)
	if down then
		-- a state may overtake the event that says so
		ship.view:mastDown(bit32.btest(flags, 16) and -1 or 1, (new or not wreck) and now - 60 or at)
		if not wreck then
			-- seen to be cut loose just now, or gone before we came by
			ship.view:cutLoose(bit32.btest(ship.flags, 4) and now or now - 60)
		end
	else
		ship.view:mastUp()
	end
	local creaks = bit32.btest(flags, 32)
	if creaks ~= bit32.btest(ship.flags, 32) then
		ship.view:creak(creaks and now or nil)
		if creaks then
			local mast = ShipConfig.hull(ship.hull).mast
			ShipFire.seat(ship.id, mast.x or 0, mast.foot, mast.z) -- if she burns, it is seen to burn at the mast
			if ship.id == client.aboard() then
				UI.toast("Ship", "The main mast is giving way", "Stand clear.", "warn", 2)
			end
		end
	end
	if ship.lit ~= bit32.btest(flags, 64) then
		ship.lit = bit32.btest(flags, 64)
		ship.view:lantern(ship.lit)
	end
	ship.mending = bit32.btest(flags, 128)
	ship.flags = flags
	ship.burning, ship.crippled = bit32.btest(flags, 1), bit32.btest(flags, 8)
end
ShipFleet.flags = setFlags

-- what her sides show: the new planks (from bit 8 of the flags) and a hole for every sixth or so of her hull that is gone
local function sides(ship: any)
	ship.view:planks(bit32.extract(ship.flags, 8, 3), math.max(0, math.ceil((0.9 - ship.health / ship.maxHealth) / 0.15)))
end

-- The hull and the crew as they are to be seen now. Also for a ship that is dressed a second time, when her model or her crew is made anew.
local function dress(ship: any, flags: number, at: number)
	ship.view = ShipView.new(ship.id, ship.hull)
	ship.crew = ShipCrew.new(ship.hull, ship.view.model)
	ship.crew:held(ship.holds)
	ship.flags, ship.lit, ship.burning, ship.crippled, ship.mending = 0, false, false, false, false
	ship.view:fit(ship.fit)
	setFlags(ship, flags, at, true)
	sides(ship)
	if ship.sails then
		ship.view:tear(ship.sails)
	end
end

function ShipFleet.add(d: any)
	if ships[d.id] then
		return
	end
	local s = ShipSim.new(d.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, d.state)
	local hull = ShipConfig.hull(d.hull)
	local fit = d.fit or {}
	local water = ShipWaters.of(s.y) -- the sea she was put into; she stays in it
	local ship = {
		water = water,
		id = d.id, hull = d.hull, owner = d.owner, helm = d.helm, npc = d.npc, health = d.health, maxHealth = d.maxHealth, flags = 0, fit = fit, holds = {},
		sinkingAt = d.sinkingAt, predict = ShipPredict.new(s, water.hull, wind), long = math.sqrt(hull.length ^ 2 + (hull.mast.top or hull.length) ^ 2) / 2, modelAt = 0,
		shed = table.find(fit, "WaveBoard") and 0.5 or 1, -- how much of the sea over her bow stays on deck (DeckWash)
		wake = { x = 0, z = 0, yaw = 0, speed = 0, length = hull.length, beam = hull.beam, slam = 0, dig = 0, leanX = 0, leanZ = 0 },
		keys = { hull = "hull " .. d.id, crew = "crew " .. d.id, fire = "fire " .. d.id },
	}
	dress(ship, d.flags or 0, d.state[1])
	ships[d.id] = ship
	table.insert(order, ship)
end

function ShipFleet.drop(id: number)
	local ship = ships[id]
	if not ship then
		return
	end
	-- out of the lists first: whatever goes wrong below, nobody meets half a ship
	ships[id] = nil
	table.remove(order, table.find(order, ship))
	client.gone(id)
	for _, key in ship.keys do
		guard:forget(key)
	end
	guard:run("putting away", ship.crew.destroy, ship.crew)
	ShipFire.drop(id)
	ShipLine.drop(id)
	ShipSpray.drop(ship)
	ship.view:destroy()
end

-- Other bow wood, another lantern, a part more.
function ShipFleet.fitted(id: number, ids: { string })
	local ship = ships[id]
	if ship then
		ship.fit = ids
		ship.view:fit(ids)
		ship.shed = table.find(ids, "WaveBoard") and 0.5 or 1
	end
end

-- Who stands at which post: one hired hand makes room at each.
function ShipFleet.held(id: number, at: { [string]: number })
	local ship = ships[id]
	if ship then
		ship.holds = at
		ship.crew:held(at)
	end
end

function ShipFleet.state(id: number, packed: { number }, lag: number, health: number, sails: number, openUntil: number, mSails: number, mSpeed: number, mTurn: number, mDrag: number, mList: number, mAccel: number, mSlope: number, mLoad: number, sail: number, rudder: number, brace: boolean, flags: number)
	local ship = ships[id]
	if not ship or packed[1] < (ship.last or 0) then
		return -- unreliable messages may overtake each other
	end
	ship.last = packed[1]
	ship.health, ship.openUntil = health, openUntil
	local steering = client.atHelm() and client.aboard() == id
	local p = ship.predict
	if not steering then
		-- somebody else steers: the same inputs give the same ship here
		p:steer(sail, rudder, brace)
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList, accel = mAccel, slope = mSlope, load = mLoad, held = bit32.btest(flags, 2048) }, steering and lag or 0)
	setFlags(ship, flags, packed[1])
	sides(ship)
	if sails ~= ship.sails then
		ship.sails = sails
		ship.view:tear(sails)
	end
end

---------------------------------------------------------------------- one frame

local function sinkOffset(ship: any, now: number): number
	local k = math.clamp((now - ship.sinkingAt) / ShipConfig.Combat.SinkTime, 0, 1)
	local hull = ShipConfig.hull(ship.hull)
	return (hull.deck + hull.length * 0.75) * k * k
end

-- Where she is and her hull there.
local function hull(ship: any, now: number, dt: number, far: number, mine: boolean, sight: Vector3?)
	local began = os.clock()
	local pose, s = ship.predict:frame(now, dt), ship.predict.sim
	guard:mark(" . where she is", began)
	if ship.sinkingAt then
		pose.y = ship.water.height(pose.x, pose.z, now) - sinkOffset(ship, now)
	end
	if ship.view.standsIn and now > ship.modelAt then -- her model came later than she did
		ship.modelAt = now + CFG.Model
		if ShipView.has(ship.hull) then
			local view, crew = ship.view, ship.crew
			dress(ship, ship.flags, now)
			crew:destroy()
			view:destroy()
		end
	end
	began = os.clock()
	local cf = ship.view:pose(pose, s, now, far)
	guard:mark(" . her hull set there", began)
	ship.pose, ship.cf = pose, cf
	ship.view.sheets = ShipSpray.has(ship)
	ship.view:clear(mine and sight or nil, dt)
	local w = ship.wake
	w.x, w.z, w.yaw, w.speed, w.slam, w.dig = pose.x, pose.z, pose.yaw, s.u, s.slam, s.dig
	local top = cf.UpVector -- how the deck slopes, so that the sea stays under its low side
	w.leanX, w.leanZ = -top.X / math.max(top.Y, 0.2), -top.Z / math.max(top.Y, 0.2)
end

-- Is any of her in the picture?
local function inView(ship: any, lens: Camera): boolean
	local at = lens.CFrame:PointToObjectSpace(ship.cf.Position)
	local size = lens.ViewportSize
	local up = math.rad(lens.FieldOfView) / 2
	local side = math.atan(math.tan(up) * size.X / math.max(size.Y, 1)) * CFG.Aside
	local reach = ship.long
	return -at.Z > -reach and math.abs(at.X) * math.cos(side) + at.Z * math.sin(side) < reach and math.abs(at.Y) * math.cos(up) + at.Z * math.sin(up) < reach
end

local function crew(ship: any, now: number, far: number, mine: boolean, lens: Camera?)
	local c, pose, s = ship.crew, ship.pose, ship.predict.sim
	local brace, sea = ship.predict.input.brace, ship.water.hull
	local r, _, sx, sz = nil, 0, 0, 0
	if sea.whirl then
		r, _, sx, sz = sea.whirl(pose.x, pose.z, now)
	end
	c.peril = ship.predict.gone and 1 or ShipWhirl.peril(r)
	c.hole = r and math.atan2(sz, -sx) - pose.yaw or 0 -- the way to the middle, as somebody aboard turns to it
	c.mine, c.room = mine, mine and 1 or load.share
	if lens and not inView(ship, lens) and (frameNo + ship.id) % CFG.Unseen ~= 0 then
		c:ride(ship.cf)
		return -- where the camera does not look they only ride along
	end
	c.sail, c.rudder = s.sail, s.rudder -- a rower pulls as hard as she is told to go
	if far >= CFG.CrewSees then
		c.looms = 0
	elseif now >= (ship.looked or 0) then
		ship.looked = now + 0.1
		c.looms = ShipSim.looms(s, sea) -- the hands see the wave before it is aboard
	end
	c.wet = math.clamp(math.max(s.dig, s.slam * 0.8), 0, 1)
	local began = os.clock()
	c:pose(ship.cf, brace and not ship.sinkingAt, now, ship.sinkingAt and math.huge or far, ship.mending, client.stage(ship))
	guard:mark(mine and " . my crew" or " . another crew", began)
	if brace and not ship.called and mine then
		c:shout()
	end
	ship.called = brace
end

-- A crew with a fault is put out of sight, so that nobody is left standing in the sea; after a few faults it is made anew.
local function rest(ship: any)
	local c = ship.crew
	c.folder.Parent = nil
	if guard:faults(ship.keys.crew) >= CFG.Anew and not ship.anew then
		ship.anew = true -- once: if the new one fails too, it only rests longer each time
		ship.crew = ShipCrew.new(ship.hull, ship.view.model)
		ship.crew:held(ship.holds)
		guard:run("putting away", c.destroy, c)
	end
end

-- sight: the eye (ship space) of somebody who looks ahead through my ship's sails.
function ShipFleet.frame(now: number, dt: number, eye: Vector3, mine: number?, sight: Vector3?)
	frameNo += 1
	local here = ShipWaters.of(eye.Y)
	table.clear(Wakes)
	local lens = workspace.CurrentCamera
	local first, n = ships[mine or -1], #order
	local crews = 0
	ShipCrew.begin() -- so many hands move their limbs in one frame, over all ships
	for i = first and 0 or 1, n do
		local ship = if i == 0 then first else order[(i + frameNo) % n + 1]
		if i > 0 and ship == first then
			continue
		end
		local id, s = ship.id, ship.predict.sim
		local far = math.sqrt((s.x - eye.X) ^ 2 + (s.z - eye.Z) ^ 2)
		if far >= Net.Interest or ship.water ~= here then -- (or she sails in another sea, over or under this one)
			continue
		end
		if far < CFG.FarStep or (frameNo + id) % 3 == 0 then
			local own = id == mine
			guard:run(ship.keys.hull, hull, ship, now, dt, far, own, sight)
			if ship.cf then
				crews += not own and ship.crew.hands or 0
				guard:run(ship.keys.fire, ShipFire.show, id, ship.hull, ship.cf, ship.burning, ship.crippled, wind(), far)
				if guard:run(ship.keys.crew, crew, ship, now, far, own, lens) then
					ship.anew = nil
				else
					rest(ship)
				end
			end
		end
		if not ship.sinkingAt then
			table.insert(Wakes, ship.wake)
		end
	end
	load:step(dt, crews)
end

function ShipFleet.share(): number
	return load.share
end

function ShipFleet.init(api: any, keeper: any)
	client, guard = api, keeper
end

function ShipFleet.stop()
	for id in table.clone(ships) do
		ShipFleet.drop(id)
	end
end

return ShipFleet
