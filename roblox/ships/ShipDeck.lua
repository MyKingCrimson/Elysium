--!strict
-- Purpose: standing on a moving ship: where the decks are, who is aboard, and how a sailor is carried. Pure maths, no instances.
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipDeck.floors(hullId), .aboard(hullId, x, y, z), .carry(old, new, x, y, z, yaw) -> x, y, z, yaw, .wheel(hullId), .side(hullId, side, z) -> x, y, z, .stage(hullId) -> { x, y, z, side, length }?, .felt, .believable(hullId, x, y, z, lastX, lastY, lastZ, dt), .stroke(t, sail, rudder, side, set?) -> sweep, dip, .bankPull(sail), .handles(hullId, t, sail, rudder) -> the two ends a rower holds, .grip(hullId, at, tall, wide, t, sail, rudder) -> { left, right }?, .TillerTurn. .gaps(floors) -> walls that are missing under a higher deck, .within(hullId, x, y, z) -> inside her hull, under her decks.
--
-- Each client carries its own character: whatever the ship did since the last frame,
-- the character did too. Its place is sent in ship space, so everybody sees a sailor
-- on the plank where the sailor stands, however late the ship itself arrives.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")

local REACH = ShipConfig.Net.DeckReach
local HIGH = 100 -- masts are climbed: a sailor aloft still rides the ship
local FASTEST = 60 -- studs/s in ship space: a dash, a rope or a fall, not a teleport

export type Floor = { x0: number, x1: number, z0: number, z1: number, y: number }
export type Wheel = { x: number, y: number, z: number, yaw: number? }
export type Stage = { x: number, y: number, z: number, side: number, length: number }

local ShipDeck = {}

-- Flat pieces to stand on, in ship space. Measured on the models.
local FLOORS: { [string]: { Floor } } = {
	WhiteOak = { { x0 = -16.5, x1 = 16.5, z0 = -31, z1 = 34, y = 11.8 }, { x0 = -9.5, x1 = 9.5, z0 = -56, z1 = -31, y = 20.1 }, { x0 = -12, x1 = 12, z0 = 34, z1 = 59, y = 22.2 } },
	-- under the roof the whole length, a step at the stem to look over it, the captain's deck aft
	Ironside = { { x0 = -15, x1 = 15, z0 = -46, z1 = 39, y = 9.95 }, { x0 = -9, x1 = 9, z0 = -58, z1 = -46, y = 9.95 }, { x0 = -3.5, x1 = 3.5, z0 = -65.4, z1 = -58, y = 13.5 }, { x0 = -8.5, x1 = 8.5, z0 = 39, z1 = 76, y = 26.1 } },
	Jaeger = { { x0 = -17.5, x1 = 17.5, z0 = -46.8, z1 = 39, y = 13.6 }, { x0 = -9.5, x1 = 9.5, z0 = -70, z1 = -46.8, y = 20.9 }, { x0 = -14, x1 = 14, z0 = 39, z1 = 82, y = 26.1 } },
	-- her yard behind the walls, the foredeck over the gate, the deck the keep stands on, the walk inside each wall and the captain's gallery on the keep
	Bulwark = {
		{ x0 = -27.2, x1 = 27.2, z0 = -102, z1 = 59, y = 31.5 }, { x0 = -31, x1 = 31, z0 = -120, z1 = -102, y = 47 }, { x0 = -36, x1 = 36, z0 = 59, z1 = 139, y = 50.2 },
		{ x0 = 27.2, x1 = 38.8, z0 = -93, z1 = 58, y = 44 }, { x0 = -38.8, x1 = -27.2, z0 = -93, z1 = 58, y = 44 }, { x0 = -23, x1 = 23, z0 = 45.5, z1 = 74.4, y = 87.9 },
	},
	Deepmaw = { { x0 = -24, x1 = 24, z0 = -78, z1 = 52, y = 19.9 }, { x0 = -13, x1 = 13, z0 = -110, z1 = -78, y = 32.8 }, { x0 = -21, x1 = 21, z0 = 52, z1 = 134, y = 36.8 } },
	Skiff = { { x0 = -2.6, x1 = 2.6, z0 = -8.5, z1 = 10, y = 1.02 } },
	Coaster = { { x0 = -5.6, x1 = 5.6, z0 = -12.7, z1 = 18, y = 1.9 }, { x0 = -2.4, x1 = 2.4, z0 = -17.2, z1 = -12.7, y = 3.95 } },
	BellTender = { { x0 = -8.2, x1 = 8.2, z0 = -16, z1 = 21.5, y = 2.2 }, { x0 = -5, x1 = 5, z0 = -20, z1 = -16, y = 2.2 } },
	StormCutter = { { x0 = -6, x1 = 6, z0 = -19, z1 = 35, y = 3.51 }, { x0 = -2.6, x1 = 2.6, z0 = -27, z1 = -19, y = 3.51 } },
	-- two hulls and the two platforms that join them; between those lies open water
	Lifter = {
		{ x0 = 11.6, x1 = 20.6, z0 = -17.4, z1 = 16.6, y = 5.67 }, { x0 = -20.6, x1 = -11.6, z0 = -17.4, z1 = 16.6, y = 5.67 },
		{ x0 = -18, x1 = 18, z0 = -31, z1 = -17.4, y = 9.65 }, { x0 = -18, x1 = 18, z0 = 16.6, z1 = 36.2, y = 9.65 },
	},
	Cog = { { x0 = -13, x1 = 13, z0 = -29.5, z1 = 19, y = 8.64 }, { x0 = -5, x1 = 5, z0 = -47, z1 = -29.5, y = 23.4 }, { x0 = -11, x1 = 11, z0 = 19, z1 = 44.4, y = 25.3 } },
	Longship = { { x0 = -7.4, x1 = 7.4, z0 = -31, z1 = 27, y = 2.16 }, { x0 = -3.4, x1 = 3.4, z0 = -43, z1 = -31, y = 2.16 }, { x0 = -5, x1 = 5, z0 = 27, z1 = 40, y = 2.16 } },
}

local WHEEL: { [string]: Wheel } = {
	Bulwark = { x = 0, y = 87.9, z = 55.9 }, Deepmaw = { x = 0, y = 36.8, z = 63.9 },
	WhiteOak = { x = 0, y = 22.2, z = 41.2 }, Ironside = { x = 0, y = 26.1, z = 49.1 }, Jaeger = { x = 0, y = 26.1, z = 49.3 }, Skiff = { x = 0, y = 1.02, z = -0.8, yaw = math.pi }, Coaster = { x = 0, y = 1.9, z = 16 }, BellTender = { x = -1.8, y = 2.2, z = 18.6 },
	StormCutter = { x = 0, y = 3.51, z = 29.3 }, Lifter = { x = 0, y = 9.65, z = 33.8 }, Cog = { x = 0, y = 25.3, z = 42.2 }, Longship = { x = 2.7, y = 2.16, z = 36 },
}

local OARS = ShipConfig.Oars
ShipDeck.TillerTurn = -0.45 -- radians the tiller swings at full rudder, against the way she turns
local TILLER = 5 -- studs from its post to the hand on it

function ShipDeck.floors(hullId: string): { Floor }
	local list = FLOORS[hullId]
	if not list then
		local h = ShipConfig.hull(hullId)
		list = { { x0 = -h.beam * 0.42, x1 = h.beam * 0.42, z0 = -h.length * 0.42, z1 = h.length * 0.42, y = h.deck } }
		FLOORS[hullId] = list
	end
	return list
end

function ShipDeck.wheel(hullId: string): Wheel
	local w = WHEEL[hullId]
	if not w then
		local h = ShipConfig.hull(hullId)
		local made: Wheel = { x = 0, y = h.deck, z = h.length * 0.36 }
		WHEEL[hullId] = made
		return made
	end
	return w
end

-- The plank slung over the side while they mend her: x, y, z = the middle of its top, where two people stand. It stays at one place, or a player there would be
-- carried from side to side with every new board.
function ShipDeck.stage(hullId: string): Stage?
	local spot = (ShipConfig.Planks[hullId] or {})[1]
	if not spot or ShipConfig.hull(hullId).deck < 6 then -- low in the water: they reach the boards from the rail
		return nil
	end
	local side = spot.x < 0 and -1 or 1
	return { x = spot.x + side * 2.5, y = spot.y - 4.9, z = spot.z, side = side, length = 12.5 }
end

-- Where a deck ends under a higher one and nothing closes the way in: whoever walks on there falls through the empty hull. floors: the pieces people stand on,
-- { x0, x1, z0, z1, top, bottom }; what comes back are the walls that are missing, { x0, x1, y0, y1, z0, z1 }.
local HEAD = 0.3 -- studs under a higher deck that need no wall: not even feet go in there
function ShipDeck.gaps(floors: { { x0: number, x1: number, z0: number, z1: number, top: number, bottom: number } }): { { number } }
	local walls = {}
	for _, low in floors do
		for _, high in floors do
			local aft, fore = math.abs(high.z0 - low.z1) < 0.7, math.abs(high.z1 - low.z0) < 0.7
			local x0, x1 = math.max(low.x0, high.x0), math.min(low.x1, high.x1)
			if high.bottom - low.top > HEAD and (aft or fore) and x1 - x0 > 1 then
				local z = if aft then high.z0 else high.z1 - 0.8
				table.insert(walls, { x0, x1, low.top - 0.8, high.bottom + 0.1, z, z + 0.8 })
			end
		end
	end
	return walls
end

-- Has somebody at this place (feet, ship space) got inside her hull, under her decks? Then they fell through her, which nobody should.
function ShipDeck.within(hullId: string, x: number, y: number, z: number): boolean
	local h = ShipConfig.hull(hullId)
	local side = 0 -- how far her side is from the keel here
	for _, part in h.sections do
		if z >= part.min.z and z <= part.max.z then
			side = math.max(side, part.max.x)
		end
	end
	if math.abs(x) > side - 0.5 or y < -h.draft - 6 then
		return false
	end
	local floors, middle, above = ShipDeck.floors(hullId), false, false
	for _, f in floors do
		middle = middle or f.x0 <= 0 and f.x1 >= 0 and z >= f.z0 and z <= f.z1
	end
	local aside = if middle then 9 else 0 -- two hulls side by side have open water between them
	for _, f in floors do
		if x >= f.x0 - aside and x <= f.x1 + aside and z >= f.z0 and z <= f.z1 and y < f.y - 1 then
			above = true
		end
	end
	return above
end

-- The strip along the hull where stages hang.
local function overside(hullId: string, x: number, y: number, z: number): boolean
	local h, plank = ShipConfig.hull(hullId), ShipDeck.stage(hullId)
	-- a high hull's plank hangs far below her deck: whoever stands on it rides too
	if plank and math.abs(x - plank.x) <= 3 and math.abs(z - plank.z) <= plank.length / 2 + 1 and y >= plank.y and y <= h.deck then
		return true
	end
	return plank ~= nil and math.abs(x) <= h.beam / 2 + 4.5 and math.abs(z) <= h.length * 0.42 and y >= h.deck - 3 and y <= h.deck + HIGH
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

-- The lean the feet feel across the deck, in radians, starboard down = positive: on the wall of a whirlpool the pull stands square to the deck,
-- so there the water's own bank does not count. sea: as ShipSim.step takes it.
function ShipDeck.felt(hullId: string, s: ShipSim.State, sea: any): number
	local bank = 0
	if sea.drag then
		local half = ShipConfig.hull(hullId).length * 0.42
		local fx, fz = ShipSim.forward(s.yaw)
		local _, _, _, _, _, _, _, _, hold = sea.drag(s.x, s.z, s.t, fx, fz, 0, half, s.u)
		if hold > 0 then
			bank = hold * math.atan((sea.height(s.x - fz * 8, s.z + fx * 8, s.t) - sea.height(s.x + fz * 8, s.z - fx * 8, s.t)) / 16)
		end
	end
	return bank - s.roll
end

-- One oar at time t. side: 1 starboard, -1 port; the oar on the outside of a turn does the work. sweep: radians the blade stands ahead of its lock, dip: below level.
function ShipDeck.stroke(t: number, sail: number, rudder: number, side: number, set: ShipConfig.Swing?): (number, number)
	local o = set or OARS
	local u = t / OARS.Round % 1
	local a = u < 0.5 and u * 2 or 2 - u * 2 -- 0 at the catch, 1 at the finish
	a = a * a * (3 - 2 * a)
	local wet = math.clamp(u / 0.06, 0, 1) * math.clamp((0.5 - u) / 0.06, 0, 1)
	local pull = math.clamp(sail, 0, 1) * math.clamp(0.7 + 0.1 * sail - 0.7 * rudder * side, 0, 1)
	if sail < 0.5 and math.abs(rudder) > 0.1 then -- no way on: she is turned on the spot by one oar
		pull = math.max(pull, math.clamp(-rudder * side, 0, 1) * 0.7)
	end
	return (o.Ahead - (o.Ahead + o.Astern) * a) * pull, o.Rest + (o.Back + (o.Pull - o.Back) * wet - o.Rest) * pull
end

-- How hard a sailing ship's bank of oars pulls at this sail: under battle sail and close to a quay; with more cloth up they rest above the water.
function ShipDeck.bankPull(sail: number): number
	return 3 * math.clamp((sail - 0.2) / 0.4, 0, 1) * math.clamp((1.7 - sail) / 0.4, 0, 1)
end

-- Where the ends of both oars are, in ship space: starboard x, y, z, then port x, y, z.
function ShipDeck.handles(hullId: string, t: number, sail: number, rudder: number): (number, number, number, number, number, number)
	local lock = ShipConfig.hull(hullId).oarlock :: ShipConfig.Vec
	local function handle(side: number): (number, number, number)
		local sweep, dip = ShipDeck.stroke(t, sail, rudder, side)
		local flat = OARS.Inboard * math.cos(dip)
		return side * (lock.x - flat * math.cos(sweep)), lock.y + OARS.Inboard * math.sin(dip), lock.z + flat * math.sin(sweep)
	end
	local ax, ay, az = handle(1)
	return ax, ay, az, handle(-1)
end

-- The hands of whoever steers, as SailorPose wants them: { left, right } in the space of a figure standing at `at`, in its own heights and widths. Nil at a wheel.
function ShipDeck.grip(hullId: string, at: { x: number, y: number, z: number, yaw: number, oar: number? }, tall: number, wide: number, t: number, sail: number, rudder: number): { { number } }?
	local h = ShipConfig.hull(hullId)
	local cy, sy = math.cos(at.yaw), math.sin(at.yaw)
	local function own(x: number, y: number, z: number): { number }
		x, y, z = x - at.x, y - at.y, z - at.z
		return { (x * cy - z * sy) / wide, y / tall, (x * sy + z * cy) / tall }
	end
	if at.oar and h.bank then -- one of a bank: both hands on one loom
		local bank, side = h.bank, at.x < 0 and -1 or 1
		local lock = bank.locks[at.oar]
		local sweep, dip = ShipDeck.stroke(t, ShipDeck.bankPull(sail), rudder, side, bank)
		local function hand(far: number): { number }
			local flat = far * math.cos(dip)
			return own(side * (lock.x - flat * math.cos(sweep)), lock.y + far * math.sin(dip), lock.z + flat * math.sin(sweep))
		end
		local inner, outer = hand(bank.Inboard), hand(bank.Inboard - 1.1)
		return if side > 0 then { outer, inner } else { inner, outer }
	elseif h.rowed then
		local ax, ay, az, bx, by, bz = ShipDeck.handles(hullId, t, sail, rudder)
		return { own(ax, ay, az), own(bx, by, bz) } -- the rower looks astern: the left hand has the starboard oar
	elseif h.tiller then
		local post, a = h.tiller, ShipDeck.TillerTurn * rudder
		return { { -1.5, 2.9, 0 }, own(post.x + math.sin(a) * TILLER, post.y + 0.4, post.z - math.cos(a) * TILLER) }
	end
	return nil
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
