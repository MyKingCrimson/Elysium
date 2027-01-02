--!strict
-- Purpose: feet on a deck: which ship is under the player, carries the body with it, holds it at its work or over the side, hands it to the rigging, and draws the other players on their planks.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipDeck, ShipFleet, ShipStation, ShipGuard); DeckStand and Rigging when they are there.
-- Public: ShipFooting.init(client, guard, rider remote), .aboard() -> ship id?, .carry(now, dt), .riders(now), .onRider(...), .board(id, x, y, z), .hold(x?, y, z, yaw, over), .under(char) -> id?, .sight() -> Vector3?, .alive() -> boolean, .forget(id), .stop().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipStation = require(Ships:WaitForChild("ShipStation")) :: any

local player = Players.LocalPlayer
local ships = ShipFleet.ships :: { [number]: any }

local CFG = {
	RiderHz = 15,
	Rail = 4.5, -- studs above her deck at which feet clear the rail
	Climb = 11, -- studs a second over the rail to the plank and back
	Firm = 0.5, -- seconds between two looks whether I stand well: there I come back to if her planks ever let me through
	Forget = 1, -- seconds without a word after which another player is no longer drawn on a deck
	Follow = 14, -- how quickly they follow what is heard of them (1/s)
}

type Pin = { x: number, y: number, z: number, yaw: number, over: boolean?, release: boolean? }

local ShipFooting = {}
local client: any, guard: any, remote: any
local mine: number? = nil -- the ship under my feet
local pin: Pin? = nil -- where my work holds me, in ship space (feet)
local firm: { x: number, y: number, z: number }? = nil -- where on her I last stood well (root, ship space)
local before: any = {} -- the pose my ship had in the last frame
local riderAt = 0
local firmAt = 0
local others: { [number]: any } = {} -- user id -> their place on a deck

local function root(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function ShipFooting.alive(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char ~= nil and not (hum and hum.Health <= 0)
end

-- Modules of other installers: without them nobody slides or climbs. Each is asked for once, in a thread of its own, so a frame never waits.
local guests: { [string]: any } = {}
local function guest(name: string, has: string): any
	if guests[name] == nil then
		local m = ReplicatedStorage:FindFirstChild(name)
		if m then
			guests[name] = false
			task.spawn(function()
				local ok, got = pcall(require :: any, m)
				guests[name] = ok and got[has] and got or false
			end)
		end
	end
	return guests[name] or nil
end

-- Off the deck, for whatever reason: the work is over, and the server hears it once.
local function off()
	if not mine then
		return
	end
	mine, pin = nil, nil
	client.letGo()
	remote:FireServer(nil)
end

-- A step of the body towards the place its work holds it at.
local function toPin(at: Pin, ship: any, r: BasePart, px: number, py: number, pz: number, dt: number): (number, number, number)
	local hull = ShipConfig.hull(ship.hull)
	local dx, dy, dz = at.x - px, at.y + 3 - py, at.z - pz
	if at.over and math.abs(dx) > 1.5 then -- over the rail, not through it
		dy = hull.deck + CFG.Rail + 3 - py
		if dy > 0.5 and math.abs(px) > hull.beam / 2 - 1.5 then
			dx, dz = 0, 0
		end
	end
	local step = math.min(1, CFG.Climb * dt / math.max(math.sqrt(dx * dx + dy * dy + dz * dz), 0.01))
	px, py, pz = px + dx * step, py + dy * step, pz + dz * step
	local pose = ship.predict.pose
	local x, y, z = ShipSim.toWorld(pose, px, py, pz)
	r.CFrame, r.AssemblyLinearVelocity = CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + at.yaw, 0), Vector3.zero
	if at.release and math.abs(at.x - px) + math.abs(at.y + 3 - py) + math.abs(at.z - pz) < 0.6 then
		pin = nil
	end
	return px, py, pz
end

local function step(ship: any, r: BasePart, rig: any, now: number, dt: number)
	local at, pose = r.Position, ship.predict.pose
	local _, ry = r.CFrame:ToOrientation()
	local x, y, z, yaw = ShipDeck.carry(before, pose, at.X, at.Y, at.Z, ry)
	r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
	local px, py, pz = ShipSim.toShip(pose, x, y, z)
	local on, over, way = nil :: CFrame?, nil :: number?, nil :: Vector3? -- hands and feet on the ropes, or on the way over to her
	if rig then
		_, on, over, way = guard:run("rigging", rig.move, ship, dt)
	end
	if on then
		pin = nil
		r.CFrame, r.AssemblyLinearVelocity = on, way or Vector3.zero
		local her = over and ships[over]
		local _, turned = on:ToOrientation()
		if her then -- across: her deck carries me from here on
			mine, before, firm = over, table.clone(her.predict.pose), nil
			px, py, pz = ShipSim.toShip(before, on.X, on.Y, on.Z)
			remote:FireServer(over, px, py, pz, turned - before.yaw)
			return
		end
		px, py, pz = ShipSim.toShip(pose, on.X, on.Y, on.Z)
		yaw = turned
	end
	if pin then -- at work over the side: the plank holds me, my feet have no say
		yaw = pose.yaw + (pin :: Pin).yaw
		px, py, pz = toPin(pin :: Pin, ship, r, px, py, pz, dt)
	elseif not on then -- too steep to stand: I slide to the rail (the movement thread's rule)
		local stand = guest("DeckStand", "slip")
		if stand then
			local free = not client.atHelm() and ShipStation.post() == nil
			local ok, dx, dz = guard:run("sliding", stand.slip, r.Parent, free, ShipDeck.floors(ship.hull), dt)
			if ok and (dx ~= 0 or dz ~= 0) then
				px, pz = px + dx, pz + dz
				r.CFrame = CFrame.new(ShipSim.toWorld(pose, px, py, pz)) * r.CFrame.Rotation
			end
		end
	end
	if not (on and rig.busy()) and not ShipDeck.aboard(ship.hull, px, py - 3, pz) then
		if not ShipDeck.within(ship.hull, px, py - 3, pz) then
			off()
			return
		end
		-- through her planks and into the empty hull, however that came about: back to where I stood
		local wheel = ShipDeck.wheel(ship.hull)
		local back = firm or { x = wheel.x, y = wheel.y + 3, z = wheel.z + 1.4 }
		px, py, pz = back.x, back.y + 0.5, back.z
		r.CFrame, r.AssemblyLinearVelocity = CFrame.new(ShipSim.toWorld(pose, px, py, pz)) * CFrame.Angles(0, yaw, 0), Vector3.zero
	elseif not on and not pin and now > firmAt then
		firmAt = now + CFG.Firm
		local hum = (r.Parent :: Instance):FindFirstChildOfClass("Humanoid")
		local stands = hum ~= nil and hum.FloorMaterial ~= Enum.Material.Air -- a fall is never remembered as firm ground
		for _, f in stands and ShipDeck.floors(ship.hull) or {} do
			if px > f.x0 + 1 and px < f.x1 - 1 and pz > f.z0 + 1 and pz < f.z1 - 1 and math.abs(py - 3 - f.y) < 1 then
				firm = { x = px, y = py, z = pz }
				break
			end
		end
	end
	for k in before do
		before[k] = pose[k]
	end
	if now > riderAt and not (rig and rig.busy() == "board") then
		riderAt = now + 1 / CFG.RiderHz
		remote:FireServer(ship.id, px, py, pz, yaw - pose.yaw)
	end
end

function ShipFooting.carry(now: number, dt: number)
	local r = root()
	if not r or (r.Parent :: Instance):GetAttribute("SeaSwim") == true then
		pin = nil
		off() -- dead and gone, overboard, or still on the way up the side: the deck has let go
		return
	end
	if mine and not ShipFooting.alive() then
		client.letGo() -- the dead hold no wheel and no post; the deck still carries them
	end
	local ship = mine and ships[mine]
	local rig = guest("Rigging", "move")
	if rig then
		local lens = workspace.CurrentCamera
		guard:run("rigging", rig.aboard, ship, lens and lens.CFrame.Position or r.Position)
	end
	if ship then
		step(ship, r, rig, now, dt)
		return
	end
	mine = nil
	local at = r.Position
	for id, s in ships do
		local pose = s.predict.pose
		local px, py, pz = ShipSim.toShip(pose, at.X, at.Y, at.Z)
		if ShipDeck.aboard(s.hull, px, py - 3, pz) then
			mine, before, riderAt, firm = id, table.clone(pose), 0, nil -- the server hears it at once
			return
		end
	end
end

-- Others on a deck: drawn on their plank of the ship as I see it, whatever their body's own late position says.
function ShipFooting.riders(now: number)
	for userId, a in others do
		local other = Players:GetPlayerByUserId(userId)
		local ship = ships[a.ship]
		local char = other and other.Character
		local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r or not ship or now - a.at > CFG.Forget then
			others[userId] = nil
		elseif (char :: Model):GetAttribute("Traverse") ~= "board" then -- between two ships the body says itself where it is
			local k = 1 - math.exp(-CFG.Follow * (now - (a.drawn or now)))
			a.drawn = now
			a.sx += (a.x - a.sx) * k
			a.sy += (a.y - a.sy) * k
			a.sz += (a.z - a.sz) * k
			local pose = ship.predict.pose
			local x, y, z = ShipSim.toWorld(pose, a.sx, a.sy, a.sz)
			r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + a.yaw, 0)
		end
	end
end

function ShipFooting.onRider(userId: number, id: number, x: number, y: number, z: number, yaw: number)
	local a = others[userId]
	local now = workspace:GetServerTimeNow()
	if not a or a.ship ~= id then
		others[userId] = { ship = id, x = x, y = y, z = z, yaw = yaw, sx = x, sy = y, sz = z, at = now }
		return
	end
	a.x, a.y, a.z, a.yaw, a.at = x, y, z, yaw, now
end

-- The server has let me climb aboard (ShipService.board).
function ShipFooting.board(id: number, x: number, y: number, z: number)
	local ship, r = ships[id], root()
	if ship and r then
		local pose = ship.predict.pose
		local wx, wy, wz = ShipSim.toWorld(pose, x, y + 3, z)
		r.CFrame = CFrame.new(wx, wy, wz) * CFrame.Angles(0, pose.yaw, 0)
		r.AssemblyLinearVelocity = Vector3.zero
	end
end

-- Holds my character at a place on the ship (feet, ship space); nil lets go: back over the rail if I hang outside it.
function ShipFooting.hold(x: number?, y: number?, z: number?, yaw: number?, over: boolean?)
	local ship = mine and ships[mine]
	if x then
		pin = { x = x, y = y :: number, z = z :: number, yaw = yaw or 0, over = over }
	elseif not pin or not pin.over or not ship then
		pin = nil
	elseif not pin.release then
		local bx, by, bz = ShipDeck.side(ship.hull, pin.x, pin.z)
		pin = { x = bx, y = by, z = bz, yaw = pin.yaw, over = true, release = true }
	end
end

function ShipFooting.aboard(): number?
	return mine
end

-- The ship under somebody's feet.
function ShipFooting.under(char: Model): number?
	if char == player.Character then
		return mine
	end
	local who = Players:GetPlayerFromCharacter(char)
	local a = who and others[who.UserId]
	return a and a.ship
end

-- Where a climber looks from, so that the sails before them are see-through.
function ShipFooting.sight(): Vector3?
	local rig = guests.Rigging
	if not rig or not rig.sight then
		return nil
	end
	local _, eye = guard:run("rigging", rig.sight)
	return eye
end

-- A ship is gone.
function ShipFooting.forget(id: number)
	if mine == id then
		mine, pin = nil, nil
		client.letGo()
	end
	for userId, a in others do
		if a.ship == id then
			others[userId] = nil
		end
	end
end

function ShipFooting.init(api: any, keeper: any, rider: any)
	client, guard, remote = api, keeper, rider
end

function ShipFooting.stop()
	off()
	table.clear(others)
end

return ShipFooting
