--!strict
-- Purpose: standing on a moving ship: where the decks are, who is aboard, and how a sailor is carried. Pure maths, no instances.
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipDeck.floors(hullId), .aboard(hullId, x, y, z), .carry(old, new, x, y, z, yaw) -> x, y, z, yaw, .wheel(hullId), .side(hullId, side, z) -> x, y, z, .stage(hullId) -> { x, y, z, side, length }?, .believable(hullId, x, y, z, lastX, lastY, lastZ, dt).
--
-- Each client carries its own character: whatever the ship did since the last frame,
-- the character did too. Its place is sent in ship space, so everybody sees a sailor
-- on the plank where the sailor stands, however late the ship itself arrives.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")

local REACH = ShipConfig.Net.DeckReach
local HIGH = 70 -- masts are climbed: a sailor aloft still rides the ship
local FASTEST = 60 -- studs/s in ship space: a dash, a rope or a fall, not a teleport

export type Floor = { x0: number, x1: number, z0: number, z1: number, y: number }
export type Stage = { x: number, y: number, z: number, side: number, length: number }

local ShipDeck = {}

-- Flat pieces to stand on, in ship space. The Jaeger's match the drawn deck, forecastle and poop.
local FLOORS: { [string]: { Floor } } = {
	Jaeger = {
		{ x0 = -11, x1 = 11, z0 = -27, z1 = 21, y = 8.1 },
		{ x0 = -7.5, x1 = 7.5, z0 = -44, z1 = -27, y = 11.7 },
		{ x0 = -9.5, x1 = 9.5, z0 = 21, z1 = 46, y = 15.4 },
	},
}

local WHEEL: { [string]: { x: number, y: number, z: number } } = { Jaeger = { x = 0, y = 15.4, z = 30.9 } }

function ShipDeck.floors(hullId: string): { Floor }
	local list = FLOORS[hullId]
	if not list then
		local h = ShipConfig.hull(hullId)
		list = { { x0 = -h.beam * 0.42, x1 = h.beam * 0.42, z0 = -h.length * 0.42, z1 = h.length * 0.42, y = h.deck } }
		FLOORS[hullId] = list
	end
	return list
end

function ShipDeck.wheel(hullId: string): { x: number, y: number, z: number }
	local w = WHEEL[hullId]
	if not w then
		local h = ShipConfig.hull(hullId)
		w = { x = 0, y = h.deck, z = h.length * 0.36 }
		WHEEL[hullId] = w
	end
	return w
end

-- The plank slung over the side while they mend her: x, y, z = the middle of its top, where two people stand. It stays at one place, or a player there would be
-- carried from side to side with every new board.
function ShipDeck.stage(hullId: string): Stage?
	local spot = (ShipConfig.Planks[hullId] or {})[1]
	if not spot then
		return nil
	end
	local side = spot.x < 0 and -1 or 1
	return { x = spot.x + side * 2.5, y = spot.y - 4.9, z = spot.z, side = side, length = 12.5 }
end

-- The strip along the hull where stages hang.
local function overside(hullId: string, x: number, y: number, z: number): boolean
	local h = ShipConfig.hull(hullId)
	return ShipConfig.Planks[hullId] ~= nil and math.abs(x) <= h.beam / 2 + 4.5 and math.abs(z) <= h.length * 0.42 and y >= h.deck - 3 and y <= h.deck + HIGH
end

-- A place in ship space: does somebody there move with the ship?
function ShipDeck.aboard(hullId: string, x: number, y: number, z: number): boolean
	for _, f in ShipDeck.floors(hullId) do
		if x >= f.x0 - REACH and x <= f.x1 + REACH and z >= f.z0 - REACH and z <= f.z1 + REACH and y >= f.y - 1 and y <= f.y + HIGH then
			return true
		end
	end
	return overside(hullId, x, y, z)
end

-- Where somebody who climbs over the side at z comes to stand: just inside the rail of the nearest deck.
function ShipDeck.side(hullId: string, side: number, z: number): (number, number, number)
	local best, far = ShipDeck.floors(hullId)[1], math.huge
	for _, f in ShipDeck.floors(hullId) do
		local d = math.max(f.z0 - z, z - f.z1, 0)
		if d < far then
			best, far = f, d
		end
	end
	local x = side < 0 and best.x0 + 2.5 or best.x1 - 2.5
	return x, best.y, math.clamp(z, best.z0 + 2.5, best.z1 - 2.5)
end

-- The same plank, one frame later. Only the turn round the mast goes into the body; nobody leans with the deck.
function ShipDeck.carry(old: ShipSim.State, new: ShipSim.State, x: number, y: number, z: number, yaw: number): (number, number, number, number)
	local px, py, pz = ShipSim.toShip(old, x, y, z)
	local wx, wy, wz = ShipSim.toWorld(new, px, py, pz)
	return wx, wy, wz, yaw + (new.yaw - old.yaw)
end

-- Server side: is the place a client sends for its character possible?
function ShipDeck.believable(hullId: string, x: number, y: number, z: number, lastX: number, lastY: number, lastZ: number, dt: number): boolean
	if x ~= x or y ~= y or z ~= z or not ShipDeck.aboard(hullId, x, y, z) then
		return false
	end
	local dx, dy, dz = x - lastX, y - lastY, z - lastZ
	return math.sqrt(dx * dx + dy * dy + dz * dz) <= FASTEST * math.max(dt, 0.05) + 3
end

return ShipDeck
