--!strict
-- Purpose: what the server tells of the ships, event by event: shots, hits, masts, whirlpools, lines between ships, refusals.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipGunnery, ShipView, ShipFire, ShipLine, ShipHands, ShipFleet, ShipHelm, ShipFooting), ElysiumUI.
-- Public: ShipEvents.on (name -> function).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipFire = require(Ships:WaitForChild("ShipFire")) :: any
local ShipLine = require(Ships:WaitForChild("ShipLine")) :: any
local ShipHands = require(Ships:WaitForChild("ShipHands")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipHelm = require(Ships:WaitForChild("ShipHelm")) :: any
local ShipFooting = require(Ships:WaitForChild("ShipFooting")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local player = Players.LocalPlayer
local ships = ShipFleet.ships :: { [number]: any }
local aboard = ShipFooting.aboard

local ShipEvents = {}
local on: { [string]: any } = {
	spawned = ShipFleet.add,
	removed = ShipFleet.drop,
	fitted = ShipFleet.fitted,
}
function on.helm(id: number, userId: number)
	local ship = ships[id]
	if ship then
		ship.helm = userId
		if userId == player.UserId then
			ShipHelm.given(id)
		elseif aboard() == id then
			ShipHelm.leave()
		end
	end
end
function on.fired(id: number, b: string, yaw: number, pitch: number, seed: number, weapon: string, packed: { number }, reload: number?)
	local ship = ships[id]
	if not ship then
		return
	end
	local s = ShipSim.new(ship.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, packed)
	ShipView.volley(ShipGunnery.volley(s, b, yaw, pitch, seed, weapon))
	ShipHands.fired(id, b, workspace:GetServerTimeNow())
	ship.crew:fired(b, workspace:GetServerTimeNow())
	if id == aboard() then
		ShipHelm.loads(b, s.t + (reload or ShipConfig.weapon(weapon).reload)) -- her crew and her parts set the pace
	end
end
function on.hit(id: number, _section: string, x: number, y: number, z: number, taken: number, weapon: string, born: number, from: number?)
	local ship = ships[id]
	if ship then
		ShipView.stopBolt(born)
		local wx, wy, wz = ShipSim.toWorld(ship.predict.pose, x, y, z)
		local oil = ShipConfig.weapon(weapon).burn ~= nil
		ShipView.burst(oil and "oil" or "wood", Vector3.new(wx, wy, wz))
		if oil then
			ShipFire.seat(id, x, y, z)
		end
		local now = workspace:GetServerTimeNow()
		ship.crew:alarm(now)
		if id == aboard() and from then
			ShipHelm.fight(now, from)
			ShipHelm.struck(now, x, taken / 60)
		elseif from and from == aboard() then
			ShipHelm.fight(now, id)
		end
	end
end
on.board = ShipFooting.board
function on.boons(id: number, maxHealth: number)
	local ship = ships[id]
	if ship then
		ship.maxHealth = maxHealth
	end
end
-- the sea and the great beasts strike without a bolt: the same short kick, and the picture stays put
function on.wave(id: number, taken: number)
	local ship = ships[id]
	if ship and id == aboard() then
		ShipHelm.struck(workspace:GetServerTimeNow(), -ship.predict.pose.roll, taken / 90)
	end
end
-- the burning sea has reached her: the flames sit where it is hottest
function on.scorched(id: number, x: number, z: number)
	local ship = ships[id]
	if not ship then
		return
	end
	local px, _, pz = ShipSim.toShip(ship.predict.pose, x, ship.predict.pose.y, z)
	local hull = ShipConfig.hull(ship.hull)
	ShipFire.seat(id, math.clamp(px, -hull.beam / 2, hull.beam / 2), hull.deck, math.clamp(pz, -hull.length * 0.45, hull.length * 0.45))
	if id == aboard() then
		UI.toast("Ship", "The sea burns under her", "Steer out of the oil. Brace, and the hands put her out sooner.", "warn", 5)
	end
end
function on.rammed(a: number, b: number, closing: number)
	local mine = aboard()
	local other = a == mine and ships[b] or b == mine and ships[a]
	if other and mine then
		local now = workspace:GetServerTimeNow()
		local p = other.predict.pose
		ShipHelm.fight(now, other.id)
		ShipHelm.struck(now, (ShipSim.toShip(ships[mine].predict.pose, p.x, p.y, p.z)), closing / 40)
	end
end
function on.mast(id: number, side: number, at: number)
	local ship = ships[id]
	if ship then
		ship.view:mastDown(side, at)
		ship.flags, ship.flagsFrom = bit32.bor(ship.flags, 2 + 4 + (side < 0 and 16 or 0)), at
		if id == aboard() then
			UI.toast("Ship", "The main mast is gone", "It drags alongside until the crew has cut it loose.", "warn", 5)
		end
	end
end
function on.mended(id: number, flags: number, at: number)
	local ship = ships[id]
	if ship then
		ship.flagsFrom = at
		ShipFleet.flags(ship, flags, at)
	end
end
-- The harpoon holds: from the bow to the nearest rail of the other ship, or to the part of the beast it struck.
function on.tethered(id: number, target: any, isShip: boolean?)
	local ship = ships[id]
	local fore = ship and ShipConfig.hull(ship.hull).batteries.fore
	if not fore then
		return
	end
	local function world(s: any, x: number, y: number, z: number): Vector3
		return Vector3.new(ShipSim.toWorld(s.predict.pose, x, y, z))
	end
	local function own(): Vector3
		return world(ship, 0, fore.y, fore.from)
	end
	local prey = isShip and ships[target]
	if prey then
		local h = ShipConfig.hull(prey.hull)
		local at = own()
		local x, _, z = ShipSim.toShip(prey.predict.pose, at.X, at.Y, at.Z)
		x, z = math.clamp(x, -h.beam * 0.4, h.beam * 0.4), math.clamp(z, -h.length * 0.42, h.length * 0.42)
		ShipLine.tie(id, own, function(): Vector3?
			return ships[target] and world(prey, x, h.deck + 0.6, z) or nil
		end)
		return
	end
	local best, far = nil :: BasePart?, math.huge
	for _, p in CollectionService:GetTagged("LeviathanZone") do
		local d = p:GetAttribute("LeviathanId") == target and (p.Position - own()).Magnitude or math.huge
		if d < far then
			best, far = p, d
		end
	end
	if best then
		ShipLine.tie(id, own, function(): Vector3?
			return best.Parent and best.Position or nil
		end)
	end
end
function on.untethered(id: number)
	ShipLine.drop(id)
end
-- over the brim of the great whirlpool
function on.taken(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.predict:fall(at)
		if id == aboard() then
			ShipHelm.leave()
			UI.toast("Ship", "The brim takes her", "Hold on to anything.", "warn", 6)
		end
	end
end
function on.wreck(id: number, x: number, z: number)
	if id == aboard() then
		ShipHelm.struck(workspace:GetServerTimeNow(), (ShipSim.toShip(ships[id].predict.pose, x, 0, z)), 0.5)
	end
end
function on.crippled(id: number)
	local ship = ships[id]
	if ship then
		ship.crippled = true
		if id ~= aboard() then
			UI.toast("Ship", "She is crippled", "Come alongside at the same speed and throw the lines.", nil, 5)
		end
	end
end
function on.sinking(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.sinkingAt = at
		if id == aboard() then
			ShipHelm.leave()
			UI.toast("Ship", "She is going down", "Get clear before the masts go under.", "warn", 6)
		end
	end
end
function on.unlashed(a: number, b: number?)
	for _, id in { a, b or a } do
		if ships[id] then
			ships[id].lashed = nil
		end
	end
end
function on.lashed(a: number, b: number)
	if ships[a] and ships[b] then
		ships[a].lashed, ships[b].lashed = b, a
	end
	if a == aboard() or b == aboard() then
		UI.toast("Ship", "The lines hold", "Her crew still stands. Take the deck.", nil, 5)
	end
end
function on.refused(what: string, why: string)
	local mine = aboard()
	local me = mine and ships[mine]
	if what == "helm" and why == "taken" then
		UI.toast("Ship", (me and ShipConfig.helmName(me.hull) or "The wheel") .. (me and ShipConfig.hull(me.hull).rowed and " are taken" or " is taken"), "One captain at a time.", "warn", 3)
	elseif what == "fire" and why == "no oil" then
		UI.toast("Ship", "No oil in the hold", "Bone and iron still fly.", "warn", 3)
	elseif what == "lash" and why ~= "gone" then
		UI.toast("Ship", "The lines fall short", why == "too fast" and "Match her speed." or "Come closer, side to side.", "warn", 3)
	end
end

ShipEvents.on = on

return ShipEvents
