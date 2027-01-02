--!strict
-- Purpose: the player at the wheel: takes it and gives it back, steers, aims and fires, and looks out over the ship.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipGunnery, ShipDeck, ShipView, ShipCamera, ShipControls, ShipFleet, ShipFooting), Sea.
-- Public: ShipHelm.init(client, input remote), .on() -> boolean, .take(), .given(id), .leave(), .steer(now, dt), .camera(now, dt), .sight() -> Vector3?, .plate(now) -> what ShipHud draws, .loads(battery, at), .readyAt(battery), .struck(now, side, weight), .fight(now, foeId).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipCamera = require(Ships:WaitForChild("ShipCamera")) :: any
local ShipControls = require(Ships:WaitForChild("ShipControls")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipFooting = require(Ships:WaitForChild("ShipFooting")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any

local K = Enum.KeyCode
local ships = ShipFleet.ships :: { [number]: any }

local CFG = {
	Holder = "wheel", -- the name under which ShipControls knows the wheel
	Priority = 3000, -- over walking and fighting: at the wheel these keys belong to the ship
	Ahead = 0.5, -- cosine of how far aside one may look and still have the sails see-through
	Level = 0.17, -- the camera looks down on the sea; level sight is a shot at middle range
	Low = -1.1, High = 1.2, First = -0.2, -- how far the view tips, and how it stands at first
	Fore = math.rad(32), Aft = math.rad(128), -- looking within this of the bow, or beyond it: her chase weapons
	Grace = 1.5, -- seconds a wheel that was given to me waits until I am seen to stand on that ship
}

-- the last three need a company (CompanyClient); the first two of them are in its book too, so touch has only the book
local ACTIONS: { { any } } = {
	{ "ShipSailUp", "Sail +", K.W, K.DPadUp }, { "ShipSailDown", "Sail -", K.S, K.DPadDown },
	{ "ShipLeft", "Port", K.A }, { "ShipRight", "Starb.", K.D },
	{ "ShipBrace", "Brace", K.F, K.ButtonL1 }, { "ShipLeave", "Leave", K.X, K.ButtonB },
	{ "ShipFire", "Fire", Enum.UserInputType.MouseButton1, K.ButtonR2 }, { "ShipAim", "Aim", Enum.UserInputType.MouseButton2, K.ButtonL2 },
	{ "ShipOil", "Oil", K.R, K.ButtonR1 }, { "ShipLash", "Board", K.E, K.ButtonX },
	{ "ShipBook", "Crew", K.C, K.ButtonY }, { "ShipMend", "", K.T, K.DPadLeft }, { "ShipLamp", "", K.L, K.DPadRight },
}

local ShipHelm = {}
local client: any, input: any
local on = false
local want = { sail = 0, rudder = 0, brace = false }
local look = { yaw = 0, pitch = -0.12 } -- the camera, against the ship's own heading
local left, right, aiming = false, false, false
local ready: { [string]: number } = {} -- battery -> when it is loaded
local sendAt = 0
local cam = ShipCamera.new(0, 0)
local points = table.create(64, Vector3.zero)
local foeAt = { x = 0, z = 0 }
local sightFrom: Vector3? = nil -- the captain's eye in ship space while looking ahead
local awaited: { id: number, till: number }? = nil
local seen: any
seen = {
	look = look, water = ShipWaters.upper,
	sea = function(x: number, z: number): number
		return seen.water.height(x, z, workspace:GetServerTimeNow())
	end,
}
local plate: any = {}

local function mine(): any
	local id = ShipFooting.aboard()
	return id and ships[id] or nil
end

-- Which weapon the camera looks along, in ship yaw.
local function battery(ship: any): string?
	local y = (look.yaw + math.pi) % (2 * math.pi) - math.pi
	local side = math.abs(y) < CFG.Fore and "fore" or math.abs(y) > CFG.Aft and "aft" or y > 0 and "port" or "starboard"
	local all = ShipConfig.hull(ship.hull).batteries
	if all[side] then
		return side
	end
	-- a small hull has one rail bow forward instead of broadsides
	return all.swivel and not all.port and math.abs(y) <= math.rad(ShipConfig.weapon(all.swivel.weapon).arc) and "swivel" or nil
end

local function fire(weapon: string?)
	local ship = mine()
	local b = ship and battery(ship)
	if b then
		local yaw, pitch = ShipGunnery.aim(ship.hull, b, look.yaw, look.pitch + CFG.Level)
		client.send("fire", b, yaw, pitch, weapon)
	end
end

local function lash()
	local me = mine()
	if not me then
		return
	end
	local a = me.predict.pose
	for id, s in ships do
		local b = s.predict.pose
		if s ~= me and s.crippled and not s.sinkingAt and math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) < ShipConfig.hull(me.hull).length then
			client.send("lash", id)
			return
		end
	end
end

local held: { [string]: (boolean) -> () } = {
	ShipLeft = function(down)
		left = down
	end,
	ShipRight = function(down)
		right = down
	end,
	ShipBrace = function(down)
		want.brace = down
	end,
	ShipAim = function(down)
		aiming = down
	end,
}
local pressed: { [string]: () -> () } = {
	ShipSailUp = function()
		want.sail = math.min(ShipConfig.MostSail, want.sail + 1)
	end,
	ShipSailDown = function()
		want.sail = math.max(0, want.sail - 1)
	end,
	ShipFire = function()
		fire(nil)
	end,
	ShipOil = function()
		fire("OilBolt")
	end,
	ShipLeave = function()
		ShipHelm.leave()
	end,
	ShipLash = lash,
	ShipBook = function()
		client.book()
	end,
	ShipMend = function()
		client.company.act("mend")
	end,
	ShipLamp = function()
		client.company.act("lamp", {})
	end,
}
local function act(name: string, down: boolean)
	if held[name] then
		held[name](down)
	elseif down then
		pressed[name]()
	end
end

-- Whatever ends it (the key, another captain, a fall overboard, death, the ship gone): all of it ends.
local function lost()
	if not on then
		return
	end
	on, left, right, aiming, want.brace, sightFrom = false, false, false, false, false, nil
	ShipFooting.hold(nil)
	ShipView.hideAim()
	if client.reading() then
		client.company.close()
	end
	client.send("leave")
end

function ShipHelm.on(): boolean
	return on
end

function ShipHelm.take()
	local id = ShipFooting.aboard()
	if id and ShipFooting.alive() then
		client.send("helm", id)
	end
end

local function begin(ship: any)
	local p = ship.predict
	want.sail, want.rudder, want.brace = math.round(p.sim.sail), 0, false
	look.yaw, look.pitch = 0, CFG.First
	cam = ShipCamera.new(p.pose.yaw, p.pose.y)
	ShipControls.claim(CFG.Holder, { actions = ACTIONS, priority = CFG.Priority, view = true, act = act, lost = lost })
	on = true
	local wheel = ShipDeck.wheel(ship.hull)
	ShipFooting.hold(wheel.x, wheel.y, wheel.z, wheel.yaw or 0)
end

-- The server has given me the wheel. I may be seen aboard a moment later than it thinks; and a wheel I can't take is given back, so that nobody finds it taken by nobody.
function ShipHelm.given(id: number)
	if on then
		return
	end
	local ship = mine()
	if ship and ship.id == id and ShipFooting.alive() then
		awaited = nil
		begin(ship)
	else
		awaited = awaited or { id = id, till = workspace:GetServerTimeNow() + CFG.Grace }
	end
end

function ShipHelm.leave()
	ShipControls.release(CFG.Holder)
end

function ShipHelm.steer(now: number, dt: number)
	local wait = awaited
	if wait then
		if now > wait.till then
			awaited = nil
			client.send("leave")
		else
			ShipHelm.given(wait.id)
		end
	end
	local ship = mine()
	if not on or not ship then
		return
	end
	local yaw, pitch, stick, moved = ShipControls.turn(dt)
	if moved then
		ShipCamera.touched(cam, now)
	end
	look.yaw += yaw
	look.pitch = math.clamp(look.pitch + pitch, CFG.Low, CFG.High)
	want.rudder = math.clamp(stick + (right and 1 or 0) - (left and 1 or 0), -1, 1)
	ship.predict:steer(want.sail, want.rudder, want.brace)
	if now > sendAt then
		sendAt = now + 1 / ShipConfig.Net.InputHz
		input:FireServer(want.sail, want.rudder, want.brace, now)
	end
	local b = battery(ship)
	if b and not want.brace then
		local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, look.pitch + CFG.Level, ship.water.height, points, Vector3.new)
		ShipView.aim(points, n, now >= (ready[b] or 0))
	else
		ShipView.hideAim()
	end
end

function ShipHelm.camera(now: number, dt: number)
	sightFrom = nil
	local ship, lens = mine(), workspace.CurrentCamera
	if not on or not ship or not lens then
		return
	end
	local foeId = ShipCamera.foe(cam, now)
	local foe = foeId and ships[foeId]
	if foe then
		foeAt.x, foeAt.z = foe.predict.pose.x, foe.predict.pose.z
	end
	seen.pose, seen.hull, seen.sail, seen.aiming = ship.predict.pose, ship.hull, ship.predict.sim.sail, aiming
	seen.foe = foe and foeAt or nil
	seen.aspect = lens.ViewportSize.X / math.max(lens.ViewportSize.Y, 1)
	seen.water = ship.water
	local whirl = ship.water.hull.whirl
	seen.whirl = whirl and whirl(seen.pose.x, seen.pose.z, now) or nil
	local x, y, z, yaw, pitch, roll, fov = ShipCamera.frame(cam, now, dt, seen)
	ShipControls.show(CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll), fov)
	if not aiming and math.cos(look.yaw) > CFG.Ahead then
		sightFrom = Vector3.new(ShipSim.toShip(seen.pose, x, y, z))
	end
end

function ShipHelm.sight(): Vector3?
	return sightFrom
end

function ShipHelm.plate(): (any, any)
	local ship = mine()
	if not on or not ship then
		return nil, nil
	end
	local b = battery(ship)
	plate.sail, plate.battery, plate.readyAt, plate.aiming, plate.facing = want.sail, b, b and ready[b] or 0, aiming, cam.yaw + look.yaw
	return ship, plate
end

function ShipHelm.loads(b: string, at: number)
	ready[b] = at
end

function ShipHelm.readyAt(b: string): number
	return ready[b] or 0
end

function ShipHelm.struck(now: number, side: number, weight: number)
	ShipCamera.struck(cam, now, side, weight)
end

function ShipHelm.fight(now: number, foeId: number)
	ShipCamera.fight(cam, now, foeId)
end

function ShipHelm.init(api: any, remote: any)
	client, input = api, remote
end

return ShipHelm
